function widget:GetInfo()
	return {
		name    = "Health Bars GL4",
		desc    = "Instanced GL4 healthbars. Port of Beherith's BAR widget, adapted for SplinterFaction (overshields, morphing, self-contained visibility tracking).",
		author  = "Beherith (original), ported for SplinterFaction",
		date    = "2026",
		license = "GNU GPL, v2 or later",
		layer   = -10,
		enabled = true
	}
end

--------------------------------------------------------------------------------
-- How this works, in short:
-- Each visible bar is one instance in an instanced VBO. The vertex/geometry
-- shaders read unit position from the engine matrix SSBO and live values
-- (health, build progress, shield, etc.) from the engine per-unit uniform
-- buffer, so nothing on the CPU runs per bar per frame. The whole set of unit
-- bars is a single draw call; feature bars are three more.
--
-- CPU work is event driven plus a few slow staggered watch loops that only
-- iterate units which actually have a changing value (shielded, EMPd,
-- reloading, morphing, ...). Values are pushed to the GPU with
-- gl.SetUnitBufferUniforms only when they change.
--
-- Per-unit uniform float slots used (userDefined array, 20 floats):
--   0 = build progress, maintained by cus_gl4 (-1 when fully built)
--   2 = shield / reload start frame / stockpile (shared, same as BAR)
--   3 = reload end frame
--   4 = emp / paralyze damage
--   5 = capture progress
--   7 = overshield (personalShield rules param, normalized)
--   8 = morph progress
--   9 = heat (rules param "heat", 0..1)
--  10 = disruption (rules param "disruption", 0..1; +2.0 while the unit is
--       fully disrupted, which the shader strips off and turns into a pulse)
--  13 = drone rebuild progress on a drone carrier (rules params
--       drone_build_start / drone_build_end, set by unit_drone_carrier.lua)
-- Slots 6, 11 and 12 are owned by cus_gl4 (selectedness, height, cloak). Do
-- not write to them from here.
--
-- Split bars: a bar type may carry a second uniform index (uniformindex2), which
-- rides in the previously unused .w of the type_index_ssboloc attribute. The
-- shader then draws the left half of the bar from the first value and the right
-- half from the second. Used for hull + personal overshield on Loz units.
--
-- Vertical bars: bar types flagged bitVertical are not part of the overhead
-- stack. They stand upright beside the unit (heat on the camera-left side,
-- disruption on the camera-right side), fill bottom-up, carry no glyphs or
-- numbers, and are only instanced while their value is non-zero. They replace
-- the old gui_unit_heatbars.lua and gui_unit_disruptionbars.lua widgets.
--------------------------------------------------------------------------------

local mathMin = math.min
local mathMax = math.max

local spGetUnitDefID        = Spring.GetUnitDefID
local spGetUnitHealth       = Spring.GetUnitHealth
local spGetUnitPosition     = Spring.GetUnitPosition
local spGetGameFrame        = Spring.GetGameFrame
local spEcho                = Spring.Echo
local spGetUnitTeam         = Spring.GetUnitTeam
local spGetSpectatingState  = Spring.GetSpectatingState
local spGetFeaturePosition  = Spring.GetFeaturePosition
local spIsPosInLos          = Spring.IsPosInLos
local spGetVisibleUnits     = Spring.GetVisibleUnits
local spGetVisibleFeatures  = Spring.GetVisibleFeatures
local spGetUnitRulesParam   = Spring.GetUnitRulesParam
local spValidUnitID         = Spring.ValidUnitID
local spGetUnitIsDead       = Spring.GetUnitIsDead
local spGetUnitShieldState  = Spring.GetUnitShieldState
local spGetUnitStockpile    = Spring.GetUnitStockpile
local spGetUnitIsStunned    = Spring.GetUnitIsStunned
local spGetUnitWeaponState  = Spring.GetUnitWeaponState
local spGetFeatureDefID     = Spring.GetFeatureDefID
local spGetFeatureHealth    = Spring.GetFeatureHealth
local spGetFeatureResources = Spring.GetFeatureResources

local LuaShader        = VFS.Include("modules/graphics/LuaShader.lua")
local InstanceVBOTable = VFS.Include("modules/graphics/instancevbotable.lua")

local pushElementInstance = InstanceVBOTable.pushElementInstance
local popElementInstance  = InstanceVBOTable.popElementInstance

--------------------------------------------------------------------------------
-- Configurables
--------------------------------------------------------------------------------

local drawWhenGuiHidden = false
local drawEnabled       = true -- toggled by F9

local healthbartexture = "LuaUI/Images/healthbars_gl4_atlas.tga"

local additionalheightaboveunit = 24
local featureHealthDistMult     = 7    -- features must be this much closer for health bars
local featureReclaimDistMult    = 2
local featureResurrectDistMult  = 1
local glphydistmult             = 3.5  -- how much closer than BARFADEEND before numbers/icons draw
local glyphdistmultfeatures     = 1.8

local skipGlyphsNumbers = 0.0 -- 0.0 draws glyphs and numbers, 1.0 numbers only, 2.0 bars only

local minReloadTime = 4 -- weapons reloading slower than this (seconds) get reload bars

local visibleRefreshTime = 0.30 -- seconds between visible unit set refreshes
local featureRefreshTime = 0.50 -- seconds between visible feature reclaim/rez sweeps

local barScale         = 2
local variableBarSizes = true
local barHeight        = 0.9

-- Vertical side bars (heat, disruption)
local verticalBarLength      = 3.6  -- in bar units; the health bar is 5.12 wide
local verticalBarBaseHeight  = 4    -- elmos above the unit's base where the bar's foot sits
local verticalBarRadiusMult  = 1.0  -- how far out to stand, as a multiple of unit radius
local verticalBarPadding     = 2    -- extra elmos beyond that
local heatMinDraw            = 0.5  -- rules param values at or below this draw nothing (0..100)
local disruptionMinDraw      = 0.5

local debugmode = false

--------------------------------------------------------------------------------
-- Bar types
--------------------------------------------------------------------------------

-- bartype bitmask, must match the shaders
local bitUseOverlay    = 1
local bitShowGlyph     = 2
local bitPercentage    = 4
local bitTimeLeft      = 8
local bitIntegerNumber = 16
local bitGetProgress   = 32
local bitFlashBar      = 64
local bitColorCorrect  = 128
local bitSplitBar      = 256
local bitVertical      = 512  -- upright side bar, see the header comment
local bitVerticalRight = 1024 -- camera-right side of the unit instead of camera-left

-- uniformindex is the userDefined float slot the shader reads. Values above 20
-- mean "engine health / maxHealth", which needs no CPU updates at all.
local barTypeMap = {
	health = {
		mincolor     = { 1.0, 0.0, 0.0, 1.0 },
		maxcolor     = { 0.0, 1.0, 0.0, 1.0 },
		bartype      = bitPercentage + bitColorCorrect,
		uniformindex = 32,
		uvoffset     = 0.0625,
	},
	shield = { -- engine shieldWeaponDef shields
		mincolor     = { 0.15, 0.4, 0.4, 1.0 },
		maxcolor     = { 0.3, 0.8, 0.8, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitPercentage,
		uniformindex = 2,
		uvoffset     = 0.3125,
	},
	overshield = { -- SF personalShield rules param (Loz Alliance)
		mincolor     = { 0.25, 0.45, 0.9, 1.0 },
		maxcolor     = { 0.5, 0.75, 1.0, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitPercentage,
		uniformindex = 7,
		uvoffset     = 0.3125, -- same glyph as shield
	},
	health_overshield = {
		-- SF split bar: hull on the left half, personal overshield on the right,
		-- one row instead of two. This is what Loz units get in place of separate
		-- health and overshield bars; the standalone pair above stays as the
		-- fallback for cases where the hull half has to be suppressed.
		--
		-- mincolor/maxcolor are the hull ramp. The overshield ramp is compiled in
		-- as SPLITMINCOLOR/SPLITMAXCOLOR because the vertex layout has no room
		-- for a second colour pair.
		--
		-- bitUseOverlay is deliberately NOT set: the shader's split branch picks
		-- the overlay per half, so the hull side stays a flat fill and the shield
		-- side gets the atlas strip at uvoffset. uvoffset 0.3125 is the shield
		-- row, which supplies both that strip and the shield glyph.
		mincolor      = { 1.0, 0.0, 0.0, 1.0 },
		maxcolor      = { 0.0, 1.0, 0.0, 1.0 },
		bartype       = bitShowGlyph + bitPercentage + bitColorCorrect + bitSplitBar,
		uniformindex  = 32, -- engine health / maxHealth, the left half
		uniformindex2 = 7,  -- overshield, the right half
		uvoffset      = 0.3125,
	},
	capture = {
		mincolor     = { 0.5, 0.25, 0.0, 1.0 },
		maxcolor     = { 1.0, 0.5, 0.0, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitPercentage,
		uniformindex = 5,
		uvoffset     = 0.1875,
	},
	stockpile = {
		mincolor     = { 0.1, 0.1, 0.1, 1.0 },
		maxcolor     = { 0.1, 0.1, 0.1, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitIntegerNumber,
		uniformindex = 2,
		uvoffset     = 0.4375,
	},
	emp_damage = {
		mincolor     = { 0.4, 0.4, 0.8, 1.0 },
		maxcolor     = { 0.6, 0.6, 1.0, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitPercentage,
		uniformindex = 4,
		uvoffset     = 0.5625,
	},
	reload = {
		mincolor     = { 0.03, 0.4, 0.4, 1.0 },
		maxcolor     = { 0.05, 0.6, 0.6, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitGetProgress,
		uniformindex = 2, -- and 3, start and end frames
		uvoffset     = 0.6875,
	},
	building = {
		mincolor     = { 1.0, 1.0, 1.0, 1.0 },
		maxcolor     = { 1.0, 1.0, 1.0, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitPercentage,
		uniformindex = 0, -- maintained by cus_gl4
		uvoffset     = 0.9375,
	},
	morph = { -- SF unit upgrade/morph progress
		mincolor     = { 0.7, 0.9, 0.7, 1.0 },
		maxcolor     = { 0.9, 1.0, 0.9, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitPercentage,
		uniformindex = 8,
		uvoffset     = 0.9375, -- same glyph as building
	},
	dronebuild = { -- SF drone carriers: the next drone being rebuilt aboard
		mincolor     = { 0.9, 0.55, 0.1, 1.0 },
		maxcolor     = { 1.0, 0.8, 0.2, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitPercentage,
		uniformindex = 13,
		uvoffset     = 0.9375, -- same glyph as building
	},
	paralyzed = {
		mincolor     = { 0.6, 0.6, 1.0, 1.0 },
		maxcolor     = { 0.6, 0.6, 1.0, 1.0 },
		bartype      = bitShowGlyph + bitUseOverlay + bitFlashBar + bitTimeLeft,
		uniformindex = 4,
		uvoffset     = 0.8125,
	},
	heat = { -- SF heat rules param: upright bar on the unit's left, green -> yellow -> red
		mincolor     = { 0.0, 1.0, 0.0, 1.0 },
		maxcolor     = { 1.0, 0.0, 0.0, 1.0 },
		bartype      = bitVertical + bitColorCorrect,
		uniformindex = 9,
		uvoffset     = 0.0,
		vertical     = true,
	},
	disruption = { -- SF disruption rules param: upright bar on the unit's right, white -> electric cyan
		mincolor     = { 1.0, 1.0, 1.0, 1.0 },
		maxcolor     = { 0.45, 0.8, 1.0, 1.0 },
		bartype      = bitVertical + bitVerticalRight,
		uniformindex = 10,
		uvoffset     = 0.0,
		vertical     = true,
	},
	featurehealth = {
		mincolor     = { 0.25, 0.25, 0.25, 1.0 },
		maxcolor     = { 0.65, 0.65, 0.65, 1.0 },
		bartype      = bitShowGlyph + bitPercentage,
		uniformindex = 33,
		uvoffset     = 0.125,
	},
	featurereclaim = {
		mincolor     = { 0.00, 1.00, 0.00, 1.0 },
		maxcolor     = { 0.85, 1.00, 0.85, 1.0 },
		bartype      = bitShowGlyph + bitPercentage,
		uniformindex = 2,
		uvoffset     = 0.5,
	},
	featureresurrect = {
		mincolor     = { 0.75, 0.15, 0.75, 1.0 },
		maxcolor     = { 1.0, 0.2, 1.0, 1.0 },
		bartype      = bitShowGlyph + bitPercentage,
		uniformindex = 1,
		uvoffset     = 0.25,
	},
}

for barname, bt in pairs(barTypeMap) do
	local cache = {}
	for i = 1, 20 do cache[i] = 0 end
	-- cache[1] = height offset, filled per unit
	-- cache[2] = effective scale, filled per unit
	cache[4] = bt.uvoffset
	cache[5] = bt.bartype
	-- cache[6] = bar stacking index, filled per unit
	cache[7] = bt.uniformindex
	cache[8] = bt.uniformindex2 or 0 -- split bars only: the right half's uniform slot
	cache[9], cache[10], cache[11], cache[12] = bt.mincolor[1], bt.mincolor[2], bt.mincolor[3], bt.mincolor[4]
	cache[13], cache[14], cache[15], cache[16] = bt.maxcolor[1], bt.maxcolor[2], bt.maxcolor[3], bt.maxcolor[4]
	-- cache[17..20] = instData placeholder, filled by pushElementInstance
	bt.cache = cache
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

local spec, fullview = spGetSpectatingState()
local myAllyTeamID   = Spring.GetMyAllyTeamID()

local chobbyInterface

-- per unitDefID static data
local unitDefIgnore          = {}
local unitDefhasShield       = {} -- engine shield max power
local unitDefOvershieldMax   = {} -- SF personalShield max (customParams.shield_max_strength)
local unitDefCanStockpile    = {}
local unitDefHeights         = {}
local unitDefHideDamage      = {}
local unitDefPrimaryWeapon   = {} -- weapon index for slow-reload weapons
local unitDefReloadFrames    = {} -- reload time in frames for that weapon
local unitDefSizeMultipliers = {}
local unitDefRadius          = {}
local unitDefHeatImmune       = {} -- customParams.heat_immune, same truthy values as game_heat_weapons.lua
local unitDefDisruptionImmune = {} -- customParams.disruptionimmune == 1, as in game_disruption_weapons.lua
local unitDefDroneCarrier     = {} -- customParams.drone_unit, as in unit_drone_carrier.lua

-- per unitID live state
local trackedUnits       = {} -- unitID -> unitDefID, the currently visible set
local unitBars           = {} -- unitID -> bar count
local unitShieldWatch    = {} -- unitID -> last shield value
local unitOvershieldWatch = {} -- unitID -> last personalShield value
local unitCaptureWatch   = {}
local unitEmpDamagedWatch = {}
local unitParalyzedWatch = {}
local unitStockPileWatch = {}
local unitReloadWatch    = {} -- unitID -> last uploaded reloadFrame
local unitHeatWatch       = {} -- unitID -> last uploaded heat, only while the bar exists
local unitDisruptionWatch = {} -- unitID -> last uploaded packed disruption, only while the bar exists
local unitDroneWatch      = {} -- visible drone carrier unitID -> true while its rebuild bar exists, else false

local UnitMorphs = {} -- unitID -> morph table, fed by the morph gadget globals

-- features
local featureDefHeights = {}
local featureDefDrawn   = {} -- has a model, worth barring
local featureBars       = {} -- featureID -> bar count
local featureRezReclaim = {} -- featureID -> {rez, reclaim} last uploaded

local gameFrame = 0

-- morph finished notification (ported from the old widget)
local notificationTimeout = 0
local resourcePrompts     = 1

--------------------------------------------------------------------------------
-- UnitDef / FeatureDef scan
--------------------------------------------------------------------------------

for udefID, unitDef in pairs(UnitDefs) do
	local cp = unitDef.customParams
	if cp and cp.nohealthbars then
		unitDefIgnore[udefID] = true
	end

	local shieldDefID = unitDef.shieldWeaponDef
	local shieldPower = (shieldDefID and WeaponDefs[shieldDefID].shieldPower) or -1
	if shieldPower > 1 then
		unitDefhasShield[udefID] = shieldPower
	end

	if cp then
		local hi = cp.heat_immune
		if hi == "1" or hi == "true" or hi == "yes" then
			unitDefHeatImmune[udefID] = true
		end
		if tonumber(cp.disruptionimmune) == 1 then
			unitDefDisruptionImmune[udefID] = true
		end
		if cp.drone_unit then
			unitDefDroneCarrier[udefID] = true
		end
	end

	if cp and cp.isshieldedunit == "1" then
		unitDefOvershieldMax[udefID] = tonumber(cp.shield_max_strength) or 100
	end

	local reloadTime    = 0
	local primaryWeapon = nil
	local weapons       = unitDef.weapons
	for i = 1, #weapons do
		local wd = WeaponDefs[weapons[i].weaponDef]
		if wd and wd.reload and wd.reload > reloadTime then
			reloadTime    = wd.reload
			primaryWeapon = i
		end
	end
	if primaryWeapon and reloadTime >= minReloadTime then
		unitDefPrimaryWeapon[udefID] = primaryWeapon
		unitDefReloadFrames[udefID]  = reloadTime * 30
	end

	unitDefHeights[udefID] = unitDef.height or 32
	unitDefRadius[udefID]  = unitDef.radius or 20

	local dims   = Spring.GetUnitDefDimensions(udefID)
	local radius = (dims and dims.radius) or 50
	unitDefSizeMultipliers[udefID] = mathMin(1.45, mathMax(0.85, (radius / 150) + mathMin(0.6, (unitDef.power or 1000) / 4000))) + mathMin(0.6, (unitDef.health or 1000) / 22000)

	if unitDef.canStockpile then
		unitDefCanStockpile[udefID] = true
	end
	if unitDef.hideDamage == true then
		unitDefHideDamage[udefID] = true
	end
end

for fdefID, featureDef in pairs(FeatureDefs) do
	featureDefHeights[fdefID] = featureDef.height or 32
	featureDefDrawn[fdefID]   = (featureDef.destructable and featureDef.modelpath ~= nil and featureDef.modelpath ~= '' and featureDef.name ~= 'geovent')
end

--------------------------------------------------------------------------------
-- GL4 backend
--------------------------------------------------------------------------------

local healthBarVBO
local healthBarShader
local featureHealthVBO
local featureResurrectVBO
local featureReclaimVBO
local unitQuadVBO

local useGeometryShader = LuaShader.isGeometryShaderSupported

local shaderConfig = {
	HEIGHTOFFSET           = 3,
	CLIPTOLERANCE          = 1.2,
	MAXVERTICES            = 64,
	BARWIDTH               = 2.56,
	BARHEIGHT              = barHeight,
	BGBOTTOMCOLOR          = "vec4(0.25, 0.25, 0.25, 0.8)",
	BGTOPCOLOR             = "vec4(0.1, 0.1, 0.1, 0.8)",
	BARSCALE               = 4.0,
	PERCENT_VISIBILITY_MAX = 0.99,
	TIMER_VISIBILITY_MIN   = 0.0,
	BARSTEP                = 10,
	BOTTOMDARKENFACTOR     = 0.5,
	BARFADESTART           = 3200,
	BARFADEEND             = 3800,
	ATLASSTEP              = 0.0625,
	MINALPHA               = 0.2,
	-- SF split bars. The right-hand (overshield) half has no room left in the
	-- vertex layout for its own colour pair, so its ramp is compiled in. Keep
	-- these in sync with the standalone overshield bartype below.
	SPLITMINCOLOR          = "vec4(0.25, 0.45, 0.9, 1.0)",
	SPLITMAXCOLOR          = "vec4(0.5, 0.75, 1.0, 1.0)",
	SPLITGAP               = 0.12, -- gutter between the two halves, in bar units
	VBARLENGTH             = verticalBarLength, -- length of the upright side bars, in bar units
}
shaderConfig.BARCORNER     = 0.06 + (shaderConfig.BARHEIGHT / 9)
shaderConfig.SMALLERCORNER = shaderConfig.BARCORNER * 0.6
if debugmode then
	shaderConfig.DEBUGSHOW = 1
end

local shaderSourceCache = {
	vssrcpath  = "LuaUI/shaders/healthbars_gl4.vert.glsl",
	gssrcpath  = "LuaUI/shaders/healthbars_gl4.geom.glsl",
	fssrcpath  = "LuaUI/shaders/healthbars_gl4.frag.glsl",
	shaderName = "Health Bars Shader GL4",
	uniformInt = {
		healthbartexture = 0,
	},
	uniformFloat = {
		iconDistance            = 27,
		cameraDistanceMult      = 1.0,
		cameraDistanceMultGlyph = 4.0,
		skipGlyphsNumbers       = 0.0,
		globalSizeMult          = 1.0,
	},
	shaderConfig = shaderConfig,
}

local fallbackShaderSourceCache = {
	vssrcpath  = "LuaUI/shaders/healthbars_gl4_nogs.vert.glsl",
	fssrcpath  = "LuaUI/shaders/healthbars_gl4_nogs.frag.glsl",
	shaderName = "Health Bars Shader GL4 (NoGS)",
	uniformInt = {
		healthbartexture = 0,
	},
	uniformFloat = {
		iconDistance            = 27,
		cameraDistanceMult      = 1.0,
		cameraDistanceMultGlyph = 4.0,
		skipGlyphsNumbers       = 0.0,
		globalSizeMult          = 1.0,
	},
	shaderConfig = shaderConfig,
}

local function goodbye(reason)
	spEcho("Health Bars GL4 exiting: " .. reason)
	widgetHandler:RemoveWidget()
end

local function initializeInstanceVBOTable(myName, usesFeatures)
	local layout
	local unitIDAttribID
	if useGeometryShader then
		layout = {
			{ id = 0, name = 'height_timers', size = 4 },
			{ id = 1, name = 'type_index_ssboloc', size = 4, type = GL.UNSIGNED_INT },
			{ id = 2, name = 'startcolor', size = 4 },
			{ id = 3, name = 'endcolor', size = 4 },
			{ id = 4, name = 'instData', size = 4, type = GL.UNSIGNED_INT },
		}
		unitIDAttribID = 4
	else
		layout = {
			{ id = 2, name = 'height_timers', size = 4 },
			{ id = 3, name = 'type_index_ssboloc', size = 4, type = GL.UNSIGNED_INT },
			{ id = 4, name = 'startcolor', size = 4 },
			{ id = 5, name = 'endcolor', size = 4 },
			{ id = 6, name = 'instData', size = 4, type = GL.UNSIGNED_INT },
		}
		unitIDAttribID = 6
	end
	local newVBOTable = InstanceVBOTable.makeInstanceVBOTable(layout, 256, myName, unitIDAttribID)
	if newVBOTable == nil then
		goodbye("Failed to create " .. myName)
		return nil
	end

	if useGeometryShader then
		local newVAO = gl.GetVAO()
		newVAO:AttachVertexBuffer(newVBOTable.instanceVBO)
		newVBOTable.VAO = newVAO
	else
		newVBOTable.VAO = InstanceVBOTable.makeVAOandAttach(unitQuadVBO, newVBOTable.instanceVBO)
	end
	if usesFeatures then
		newVBOTable.featureIDs = true
	end
	return newVBOTable
end

local function initGL4()
	-- Prefer the geometry shader path when it compiles, fall back to instanced quads.
	if useGeometryShader then
		healthBarShader = LuaShader.CheckShaderUpdates(shaderSourceCache, 0)
		useGeometryShader = (healthBarShader ~= nil)
	end

	if not useGeometryShader then
		unitQuadVBO = gl.GetVBO(GL.ARRAY_BUFFER, false)
		if unitQuadVBO == nil then
			goodbye("Failed to create quad VBO")
			return false
		end
		unitQuadVBO:Define(4, {
			{ id = 0, name = 'quadPos', size = 2 },
		})
		unitQuadVBO:Upload({
			0.0, 0.0,
			1.0, 0.0,
			0.0, 1.0,
			1.0, 1.0,
		})
		healthBarShader = LuaShader.CheckShaderUpdates(fallbackShaderSourceCache, 0)
	end

	if not healthBarShader then
		goodbye("Failed to compile Health Bars GL4 shader")
		return false
	end

	healthBarVBO        = initializeInstanceVBOTable("healthBarVBO", false)
	featureHealthVBO    = initializeInstanceVBOTable("featureHealthVBO", true)
	featureResurrectVBO = initializeInstanceVBOTable("featureResurrectVBO", true)
	featureReclaimVBO   = initializeInstanceVBOTable("featureReclaimVBO", true)

	if not (healthBarVBO and featureHealthVBO and featureResurrectVBO and featureReclaimVBO) then
		return false
	end
	return true
end

--------------------------------------------------------------------------------
-- Unit bar add/remove
--------------------------------------------------------------------------------

local uniformcache = { 0.0 }

local function addBarForUnit(unitID, unitDefID, barname)
	unitDefID = unitDefID or spGetUnitDefID(unitID)
	if unitDefID == nil or unitDefIgnore[unitDefID] then
		return nil
	end

	local instanceID = unitID .. '_' .. barname
	if healthBarVBO.instanceIDtoIndex[instanceID] then
		return nil -- already have this bar
	end

	if spValidUnitID(unitID) == false or spGetUnitIsDead(unitID) == true then
		return nil
	end

	unitBars[unitID] = (unitBars[unitID] or 0) + 1

	local effectiveScale = ((variableBarSizes and unitDefSizeMultipliers[unitDefID]) or 1.0) * barScale

	local bt    = barTypeMap[barname]
	local cache = bt.cache
	cache[1] = unitDefHeights[unitDefID] + additionalheightaboveunit * effectiveScale
	cache[2] = effectiveScale
	cache[6] = unitBars[unitID] - 1 -- stacking index

	return pushElementInstance(healthBarVBO, cache, instanceID, true, nil, unitID)
end

local function removeBarFromUnit(unitID, barname)
	local instanceKey = unitID .. "_" .. barname
	if healthBarVBO.instanceIDtoIndex[instanceKey] then
		if not barTypeMap[barname].vertical then -- side bars never joined the stack count
			unitBars[unitID] = (unitBars[unitID] or 1) - 1
		end
		popElementInstance(healthBarVBO, instanceKey)
	end
end

-- Upright side bars. These sit outside the overhead stack: they do not touch
-- unitBars (so stacking rows and getBarTopScreenPos are unaffected), and they
-- reuse two instance fields differently from ordinary bars:
--   height_timers.x = height of the bar's foot above the unit's base
--   height_timers.z = sideways distance from the unit's centre, in elmos
local function addVerticalBarForUnit(unitID, unitDefID, barname)
	if unitDefID == nil or unitDefIgnore[unitDefID] then
		return nil
	end
	local instanceID = unitID .. '_' .. barname
	if healthBarVBO.instanceIDtoIndex[instanceID] then
		return nil
	end
	if spValidUnitID(unitID) == false or spGetUnitIsDead(unitID) == true then
		return nil
	end

	local effectiveScale = ((variableBarSizes and unitDefSizeMultipliers[unitDefID]) or 1.0) * barScale
	local halfThickness  = 0.5 * shaderConfig.BARHEIGHT * shaderConfig.BARSCALE * effectiveScale

	local cache = barTypeMap[barname].cache
	cache[1] = verticalBarBaseHeight
	cache[2] = effectiveScale
	cache[3] = (unitDefRadius[unitDefID] or 20) * verticalBarRadiusMult + verticalBarPadding + halfThickness
	cache[6] = 0

	return pushElementInstance(healthBarVBO, cache, instanceID, true, nil, unitID)
end

-- Reads the heat rules param for one tracked unit, adds or removes the bar as
-- the value crosses the draw threshold, and uploads on change.
local function updateHeatBar(unitID, unitDefID)
	if unitDefHeatImmune[unitDefID] then return end
	local heat = spGetUnitRulesParam(unitID, "heat") or 0
	if heat <= heatMinDraw then heat = 0 end
	local last = unitHeatWatch[unitID]
	if heat == (last or 0) then return end
	if heat == 0 then
		unitHeatWatch[unitID] = nil
		removeBarFromUnit(unitID, "heat")
		return
	end
	if last == nil and not addVerticalBarForUnit(unitID, unitDefID, "heat") then
		return
	end
	unitHeatWatch[unitID] = heat
	uniformcache[1] = mathMin(heat * 0.01, 1.0)
	gl.SetUnitBufferUniforms(unitID, uniformcache, 9)
end

-- Same for disruption. The fully-disrupted flag rides in the same float as
-- +2.0, so one slot carries both the fill level and the pulse state.
local function updateDisruptionBar(unitID, unitDefID)
	if unitDefDisruptionImmune[unitDefID] then return end
	local disruption = spGetUnitRulesParam(unitID, "disruption") or 0
	if disruption <= disruptionMinDraw then disruption = 0 end
	local packed = 0
	if disruption > 0 then
		packed = mathMin(disruption * 0.01, 1.0)
		if spGetUnitRulesParam(unitID, "disruption_disrupted") == 1 then
			packed = packed + 2.0
		end
	end
	local last = unitDisruptionWatch[unitID]
	if packed == (last or 0) then return end
	if packed == 0 then
		unitDisruptionWatch[unitID] = nil
		removeBarFromUnit(unitID, "disruption")
		return
	end
	if last == nil and not addVerticalBarForUnit(unitID, unitDefID, "disruption") then
		return
	end
	unitDisruptionWatch[unitID] = packed
	uniformcache[1] = packed
	gl.SetUnitBufferUniforms(unitID, uniformcache, 10)
end

-- Drone carriers rebuild lost drones one at a time on a timer. The bar runs from
-- the frame the timer started to the frame the drone is ready, and is only there
-- while a drone is being rebuilt.
local function updateDroneBar(unitID, unitDefID)
	local ready = spGetUnitRulesParam(unitID, "drone_build_end") or 0
	if ready <= gameFrame then
		if unitDroneWatch[unitID] then
			unitDroneWatch[unitID] = false
			removeBarFromUnit(unitID, "dronebuild")
		end
		return
	end
	if not unitDroneWatch[unitID] then
		addBarForUnit(unitID, unitDefID, "dronebuild")
		unitDroneWatch[unitID] = true
	end
	local start = spGetUnitRulesParam(unitID, "drone_build_start") or 0
	uniformcache[1] = mathMax(0.0, mathMin(1.0, (gameFrame - start) / mathMax(1, ready - start)))
	gl.SetUnitBufferUniforms(unitID, uniformcache, 13)
end

local function updateReloadBar(unitID, unitDefID)
	-- Positional form of GetUnitWeaponState: angleGood, loaded, reloadFrame
	local _, loaded, reloadFrame = spGetUnitWeaponState(unitID, unitDefPrimaryWeapon[unitDefID])
	if loaded == false and reloadFrame and reloadFrame > gameFrame then
		if unitReloadWatch[unitID] ~= reloadFrame then
			unitReloadWatch[unitID] = reloadFrame
			addBarForUnit(unitID, unitDefID, "reload")
			uniformcache[1] = reloadFrame - unitDefReloadFrames[unitDefID]
			gl.SetUnitBufferUniforms(unitID, uniformcache, 2)
			uniformcache[1] = reloadFrame
			gl.SetUnitBufferUniforms(unitID, uniformcache, 3)
		end
	end
end

local function addBarsForUnit(unitID, unitDefID, unitAllyTeam)
	if unitDefID == nil or unitDefIgnore[unitDefID] then
		return
	end
	if spValidUnitID(unitID) == false or spGetUnitIsDead(unitID) == true then
		return
	end

	unitBars[unitID] = unitBars[unitID] or 0
	unitAllyTeam     = unitAllyTeam or Spring.GetUnitAllyTeam(unitID)

	local health, maxHealth, paralyzeDamage, capture, build = spGetUnitHealth(unitID)

	-- Units with a personal overshield get one split bar (hull on the left half,
	-- overshield on the right) instead of two stacked bars. If the hull half has
	-- to be suppressed there is nothing to split against, so those fall back to
	-- the standalone overshield bar.
	local showHealth  = fullview or (unitAllyTeam == myAllyTeamID) or (unitDefHideDamage[unitDefID] == nil)
	local useSplitBar = (unitDefOvershieldMax[unitDefID] ~= nil) and showHealth

	if useSplitBar then
		addBarForUnit(unitID, unitDefID, "health_overshield")
	elseif showHealth then
		addBarForUnit(unitID, unitDefID, "health")
	end

	-- Projected shields keep their own row either way.
	if unitDefhasShield[unitDefID] then
		addBarForUnit(unitID, unitDefID, "shield")
		unitShieldWatch[unitID] = -1.0
	end

	if unitDefOvershieldMax[unitDefID] then
		if not useSplitBar then
			addBarForUnit(unitID, unitDefID, "overshield")
		end
		unitOvershieldWatch[unitID] = -1.0
		local overshield = spGetUnitRulesParam(unitID, "personalShield")
		if overshield then
			uniformcache[1] = overshield / unitDefOvershieldMax[unitDefID]
			gl.SetUnitBufferUniforms(unitID, uniformcache, 7)
			unitOvershieldWatch[unitID] = overshield
		end
	end

	if unitDefPrimaryWeapon[unitDefID] then
		unitReloadWatch[unitID] = unitReloadWatch[unitID] or 0
		updateReloadBar(unitID, unitDefID)
	end

	if health ~= nil then
		if build < 1 then
			addBarForUnit(unitID, unitDefID, "building")
		end

		if unitDefCanStockpile[unitDefID] and ((unitAllyTeam == myAllyTeamID) or fullview) then
			unitStockPileWatch[unitID] = -1.0
			addBarForUnit(unitID, unitDefID, "stockpile")
		end

		if capture and capture > 0 then
			addBarForUnit(unitID, unitDefID, "capture")
			uniformcache[1] = capture
			gl.SetUnitBufferUniforms(unitID, uniformcache, 5)
			unitCaptureWatch[unitID] = capture
		end

		if paralyzeDamage and paralyzeDamage > 0 and maxHealth and maxHealth > 0 then
			if spGetUnitIsStunned(unitID) then
				if unitParalyzedWatch[unitID] == nil then
					unitParalyzedWatch[unitID] = 0.0
					if unitEmpDamagedWatch[unitID] then
						unitEmpDamagedWatch[unitID] = nil
						removeBarFromUnit(unitID, 'emp_damage')
					end
					addBarForUnit(unitID, unitDefID, "paralyzed")
				end
			else
				if unitEmpDamagedWatch[unitID] == nil then
					unitEmpDamagedWatch[unitID] = 0.0
					addBarForUnit(unitID, unitDefID, "emp_damage")
				end
			end
			uniformcache[1] = paralyzeDamage / maxHealth
			gl.SetUnitBufferUniforms(unitID, uniformcache, 4)
		end
	end

	if UnitMorphs[unitID] then
		addBarForUnit(unitID, unitDefID, "morph")
		uniformcache[1] = UnitMorphs[unitID].progress or 0
		gl.SetUnitBufferUniforms(unitID, uniformcache, 8)
	end

	if unitDefDroneCarrier[unitDefID] then
		unitDroneWatch[unitID] = false
		updateDroneBar(unitID, unitDefID)
	end

	-- upright side bars, so a hot or disrupted unit scrolling into view has
	-- them straight away instead of waiting for the next watch tick
	updateHeatBar(unitID, unitDefID)
	updateDisruptionBar(unitID, unitDefID)
end

local function removeBarsFromUnit(unitID)
	for barname in pairs(barTypeMap) do
		removeBarFromUnit(unitID, barname)
	end
	unitShieldWatch[unitID]     = nil
	unitOvershieldWatch[unitID] = nil
	unitCaptureWatch[unitID]    = nil
	unitEmpDamagedWatch[unitID] = nil
	unitParalyzedWatch[unitID]  = nil
	unitStockPileWatch[unitID]  = nil
	unitReloadWatch[unitID]     = nil
	unitHeatWatch[unitID]       = nil
	unitDisruptionWatch[unitID] = nil
	unitDroneWatch[unitID]      = nil
	unitBars[unitID]            = nil
end

--------------------------------------------------------------------------------
-- Feature bar add/remove
--------------------------------------------------------------------------------

local function addBarToFeature(featureID, barname)
	local featureDefID = spGetFeatureDefID(featureID)
	if featureDefID == nil then
		return
	end

	local bt        = barTypeMap[barname]
	local targetVBO = featureHealthVBO
	if barname == 'featurereclaim' then targetVBO = featureReclaimVBO end
	if barname == 'featureresurrect' then targetVBO = featureResurrectVBO end

	if targetVBO.instanceIDtoIndex[featureID] then
		return
	end

	featureBars[featureID] = (featureBars[featureID] or 0) + 1

	pushElementInstance(
		targetVBO,
		{
			featureDefHeights[featureDefID] + additionalheightaboveunit,
			1.0 * barScale,
			0,
			bt.uvoffset,

			bt.bartype,
			featureBars[featureID] - 1,
			bt.uniformindex,
			0,

			bt.mincolor[1], bt.mincolor[2], bt.mincolor[3], bt.mincolor[4],
			bt.maxcolor[1], bt.maxcolor[2], bt.maxcolor[3], bt.maxcolor[4],
			0, 0, 0, 0,
		},
		featureID,
		true,
		nil,
		featureID)
end

local function removeBarFromFeature(featureID, targetVBO)
	if not targetVBO.instanceIDtoIndex[featureID] then
		return
	end
	popElementInstance(targetVBO, featureID)
	local barCount = featureBars[featureID]
	if barCount then
		barCount = barCount - 1
		featureBars[featureID] = (barCount > 0) and barCount or nil
	end
end

local function removeBarsFromFeature(featureID)
	removeBarFromFeature(featureID, featureHealthVBO)
	removeBarFromFeature(featureID, featureReclaimVBO)
	removeBarFromFeature(featureID, featureResurrectVBO)
end

local rezreclaim = { 0.0, 1.0 }

function widget:FeatureCreated(featureID)
	local featureDefID = spGetFeatureDefID(featureID)
	if featureDefID == nil or not featureDefDrawn[featureDefID] then
		return
	end

	local health, maxhealth, rezProgress = spGetFeatureHealth(featureID)
	if health == nil then
		return
	end

	if gameFrame > 0 then
		addBarToFeature(featureID, 'featurehealth')
	elseif health ~= maxhealth then
		addBarToFeature(featureID, 'featurehealth')
	end

	if not fullview then
		local fx, fy, fz = spGetFeaturePosition(featureID)
		if fx and not spIsPosInLos(fx, fy, fz, myAllyTeamID) then
			return
		end
	end

	local _, _, _, _, reclaimLeft = spGetFeatureResources(featureID)
	reclaimLeft = reclaimLeft or 1

	if rezProgress and rezProgress > 0 then
		addBarToFeature(featureID, 'featureresurrect')
	end
	if reclaimLeft < 1.0 then
		addBarToFeature(featureID, 'featurereclaim')
	end

	if (rezProgress and rezProgress > 0) or reclaimLeft < 1 then
		rezreclaim[1] = rezProgress or 0
		rezreclaim[2] = reclaimLeft
		gl.SetFeatureBufferUniforms(featureID, rezreclaim, 1)
		featureRezReclaim[featureID] = { rezProgress or 0, reclaimLeft }
	end
end

function widget:FeatureDestroyed(featureID)
	removeBarsFromFeature(featureID)
	featureBars[featureID]       = nil
	featureRezReclaim[featureID] = nil
end

--------------------------------------------------------------------------------
-- Init / reinit
--------------------------------------------------------------------------------

local function clearAllUnitState()
	InstanceVBOTable.clearInstanceTable(healthBarVBO)
	trackedUnits        = {}
	unitBars            = {}
	unitShieldWatch     = {}
	unitOvershieldWatch = {}
	unitCaptureWatch    = {}
	unitEmpDamagedWatch = {}
	unitParalyzedWatch  = {}
	unitStockPileWatch  = {}
	unitReloadWatch     = {}
	unitHeatWatch       = {}
	unitDisruptionWatch = {}
	unitDroneWatch      = {}
end

local function refreshVisibleUnits()
	local visible = spGetVisibleUnits(-1, nil, false)
	local visibleSet = {}
	for i = 1, #visible do
		local unitID = visible[i]
		visibleSet[unitID] = true
		if trackedUnits[unitID] == nil then
			local unitDefID = spGetUnitDefID(unitID)
			if unitDefID then
				trackedUnits[unitID] = unitDefID
				addBarsForUnit(unitID, unitDefID, nil)
			end
		end
	end
	for unitID in pairs(trackedUnits) do
		if not visibleSet[unitID] then
			trackedUnits[unitID] = nil
			removeBarsFromUnit(unitID)
		end
	end
end

local function init()
	clearAllUnitState()
	spec, fullview = spGetSpectatingState()
	myAllyTeamID   = Spring.GetMyAllyTeamID()
	refreshVisibleUnits()
end

local function initfeaturebars()
	InstanceVBOTable.clearInstanceTable(featureHealthVBO)
	InstanceVBOTable.clearInstanceTable(featureResurrectVBO)
	InstanceVBOTable.clearInstanceTable(featureReclaimVBO)
	featureBars       = {}
	featureRezReclaim = {}
	for _, featureID in ipairs(Spring.GetAllFeatures()) do
		widget:FeatureCreated(featureID)
	end
end

--------------------------------------------------------------------------------
-- Standard callins replacing BAR's custom unit tracker callins
--------------------------------------------------------------------------------

function widget:UnitDestroyed(unitID)
	if trackedUnits[unitID] then
		trackedUnits[unitID] = nil
	end
	removeBarsFromUnit(unitID)
end

function widget:UnitFinished(unitID)
	removeBarFromUnit(unitID, 'building')
end

function widget:UnitTaken(unitID)
	if trackedUnits[unitID] then
		trackedUnits[unitID] = nil
		removeBarsFromUnit(unitID)
	end
end

function widget:UnitGiven(unitID, unitDefID)
	-- picked up again by the next visible refresh; force it now for responsiveness
	if spValidUnitID(unitID) then
		trackedUnits[unitID] = unitDefID
		addBarsForUnit(unitID, unitDefID, nil)
	end
end

function widget:UnitDamaged(unitID, unitDefID, unitTeam, damage, paralyzer)
	if not trackedUnits[unitID] then
		return
	end
	if paralyzer then
		if spGetUnitIsStunned(unitID) then
			if unitParalyzedWatch[unitID] == nil then
				unitParalyzedWatch[unitID] = 0.0
				if unitEmpDamagedWatch[unitID] then
					unitEmpDamagedWatch[unitID] = nil
					removeBarFromUnit(unitID, 'emp_damage')
				end
				addBarForUnit(unitID, unitDefID, "paralyzed")
			end
		else
			if unitEmpDamagedWatch[unitID] == nil then
				unitEmpDamagedWatch[unitID] = 0.0
				addBarForUnit(unitID, unitDefID, "emp_damage")
			end
		end
	end
	-- shield and overshield hits get picked up by the watch loops within 3 frames
end

function widget:PlayerChanged(playerID)
	local currentspec, currentfullview = spGetSpectatingState()
	local currentAllyTeamID = Spring.GetMyAllyTeamID()

	if (currentspec ~= spec)
		or (currentfullview ~= fullview)
		or ((currentAllyTeamID ~= myAllyTeamID) and not currentfullview) then
		spec         = currentspec
		fullview     = currentfullview
		myAllyTeamID = currentAllyTeamID
		init()
		initfeaturebars()
	else
		spec         = currentspec
		fullview     = currentfullview
		myAllyTeamID = currentAllyTeamID
	end
end

--------------------------------------------------------------------------------
-- Update: visibility tracking
--------------------------------------------------------------------------------

local unitRefreshTimer    = 0
local featureRefreshTimer = 0

function widget:Update(dt)
	unitRefreshTimer = unitRefreshTimer + dt
	if unitRefreshTimer > visibleRefreshTime then
		unitRefreshTimer = 0
		refreshVisibleUnits()
	end

	featureRefreshTimer = featureRefreshTimer + dt
	if featureRefreshTimer > featureRefreshTime then
		featureRefreshTimer = 0
		-- sweep visible features for reclaim/resurrect activity
		local visibleFeatures = spGetVisibleFeatures(-1, nil, false, false)
		for i = 1, #visibleFeatures do
			local featureID    = visibleFeatures[i]
			local featureDefID = spGetFeatureDefID(featureID)
			if featureDefID and featureDefDrawn[featureDefID] then
				local _, _, rezProgress = spGetFeatureHealth(featureID)
				local _, _, _, _, reclaimLeft = spGetFeatureResources(featureID)
				rezProgress = rezProgress or 0
				reclaimLeft = reclaimLeft or 1
				local last = featureRezReclaim[featureID]
				if (rezProgress > 0 or reclaimLeft < 1) then
					if last == nil or last[1] ~= rezProgress or last[2] ~= reclaimLeft then
						if rezProgress > 0 then
							addBarToFeature(featureID, 'featureresurrect')
						end
						if reclaimLeft < 1 then
							addBarToFeature(featureID, 'featurereclaim')
						end
						rezreclaim[1] = rezProgress
						rezreclaim[2] = reclaimLeft
						gl.SetFeatureBufferUniforms(featureID, rezreclaim, 1)
						if last == nil then
							featureRezReclaim[featureID] = { rezProgress, reclaimLeft }
						else
							last[1] = rezProgress
							last[2] = reclaimLeft
						end
					end
				end
			end
		end
	end
end

--------------------------------------------------------------------------------
-- GameFrame: staggered watch loops
--------------------------------------------------------------------------------

function widget:GameFrame(n)
	gameFrame = n

	-- engine shields
	if n % 3 == 0 then
		for unitID, oldshieldPower in pairs(unitShieldWatch) do
			local shieldOn, shieldPower = spGetUnitShieldState(unitID)
			if shieldOn == false then shieldPower = 0.0 end
			if oldshieldPower ~= shieldPower then
				if shieldPower == nil then
					removeBarFromUnit(unitID, "shield")
					unitShieldWatch[unitID] = nil
				else
					local udid = spGetUnitDefID(unitID)
					if udid and unitDefhasShield[udid] then
						uniformcache[1] = shieldPower / unitDefhasShield[udid]
						gl.SetUnitBufferUniforms(unitID, uniformcache, 2)
					end
					unitShieldWatch[unitID] = shieldPower
				end
			end
		end

		-- SF overshields (personalShield rules param)
		for unitID, oldOvershield in pairs(unitOvershieldWatch) do
			local overshield = spGetUnitRulesParam(unitID, "personalShield")
			if overshield ~= nil and overshield ~= oldOvershield then
				local udid = spGetUnitDefID(unitID)
				if udid and unitDefOvershieldMax[udid] then
					uniformcache[1] = overshield / unitDefOvershieldMax[udid]
					gl.SetUnitBufferUniforms(unitID, uniformcache, 7)
				end
				unitOvershieldWatch[unitID] = overshield
			end
		end
	end

	-- EMP damaged but not stunned
	if (n + 1) % 3 == 0 then
		for unitID, oldempvalue in pairs(unitEmpDamagedWatch) do
			local _, maxHealth, newparalyzeDamage = spGetUnitHealth(unitID)
			if newparalyzeDamage and oldempvalue ~= newparalyzeDamage then
				if newparalyzeDamage <= 0 then
					unitEmpDamagedWatch[unitID] = nil
					removeBarFromUnit(unitID, "emp_damage")
				else
					uniformcache[1] = newparalyzeDamage / maxHealth
					unitEmpDamagedWatch[unitID] = newparalyzeDamage
					gl.SetUnitBufferUniforms(unitID, uniformcache, 4)
				end
			end
		end
	end

	-- fully stunned
	if (n + 2) % 3 == 0 then
		for unitID in pairs(unitParalyzedWatch) do
			if spGetUnitIsStunned(unitID) then
				local _, maxHealth, paralyzeDamage = spGetUnitHealth(unitID)
				if paralyzeDamage and maxHealth then
					uniformcache[1] = paralyzeDamage / maxHealth
					gl.SetUnitBufferUniforms(unitID, uniformcache, 4)
				end
			else
				unitParalyzedWatch[unitID] = nil
				removeBarFromUnit(unitID, "paralyzed")
				addBarForUnit(unitID, spGetUnitDefID(unitID), "emp_damage")
				unitEmpDamagedWatch[unitID] = 1.0
			end
		end
	end

	-- capture
	if n % 3 == 2 then
		for unitID, captureprogress in pairs(unitCaptureWatch) do
			local capture = select(4, spGetUnitHealth(unitID))
			if capture and capture ~= captureprogress then
				uniformcache[1] = capture
				gl.SetUnitBufferUniforms(unitID, uniformcache, 5)
				unitCaptureWatch[unitID] = capture
			end
			if capture == 0 or capture == nil then
				removeBarFromUnit(unitID, 'capture')
				unitCaptureWatch[unitID] = nil
			end
		end
	end

	-- stockpile
	if n % 5 == 2 then
		for unitID, laststockpile in pairs(unitStockPileWatch) do
			local numStockpiled, numStockpileQued, stockpileBuild = spGetUnitStockpile(unitID)
			if numStockpiled and stockpileBuild then
				local packed = numStockpiled + stockpileBuild
				if packed ~= laststockpile then
					uniformcache[1] = packed
					unitStockPileWatch[unitID] = packed
					gl.SetUnitBufferUniforms(unitID, uniformcache, 2)
				end
			end
		end
	end

	-- drone carriers: rebuild progress
	if n % 5 == 3 then
		for unitID in pairs(unitDroneWatch) do
			updateDroneBar(unitID, trackedUnits[unitID])
		end
	end

	-- reload
	if n % 5 == 4 then
		for unitID in pairs(unitReloadWatch) do
			local udid = spGetUnitDefID(unitID)
			if udid and unitDefPrimaryWeapon[udid] then
				updateReloadBar(unitID, udid)
			end
		end
	end

	-- heat and disruption (upright side bars). Both are applied to the victim
	-- by enemy weapons, so any non-immune unit can pick them up and the sweep
	-- has to cover the visible set; it runs on alternating ticks.
	if n % 4 == 1 then
		for unitID, unitDefID in pairs(trackedUnits) do
			updateHeatBar(unitID, unitDefID)
		end
	elseif n % 4 == 3 then
		for unitID, unitDefID in pairs(trackedUnits) do
			updateDisruptionBar(unitID, unitDefID)
		end
	end

	-- morph finished notification housekeeping (ported from the old widget)
	if n % 30 == 1 then
		notificationTimeout = notificationTimeout - 1
		local spectator = Spring.GetSpectatingState()
		resourcePrompts = Spring.GetConfigInt("evo_resourceprompts", 1)
		if resourcePrompts == nil then
			resourcePrompts = 1
		end
		if spectator then
			resourcePrompts = 0
		end
	end
end

--------------------------------------------------------------------------------
-- Morph gadget globals (same interface the old widget registered)
--------------------------------------------------------------------------------

-- Only one widget can own a LuaUI global, and this one owns the morph set.
-- Other widgets that need morph events (the tech upgrade button's progress
-- ring, for instance) subscribe here instead of contending for the globals;
-- every event is forwarded to each listener after the healthbar work is done.
local morphListeners = {}   -- [id] = { MorphStart=fn, MorphStop=fn, MorphFinished=fn, MorphUpdate=fn }

local function ForwardMorphEvent(event, ...)
	for _, l in pairs(morphListeners) do
		local fn = l[event]
		if fn then fn(...) end
	end
end

local function MorphUpdate(morphTable)
	UnitMorphs = morphTable or {}
	for unitID, morph in pairs(UnitMorphs) do
		if trackedUnits[unitID] then
			addBarForUnit(unitID, trackedUnits[unitID], "morph")
			uniformcache[1] = morph.progress or 0
			gl.SetUnitBufferUniforms(unitID, uniformcache, 8)
		end
	end
	ForwardMorphEvent("MorphUpdate", UnitMorphs)
end

local function MorphStart(unitID, morphDef)
	ForwardMorphEvent("MorphStart", unitID, morphDef)
end

local function MorphStop(unitID)
	UnitMorphs[unitID] = nil
	removeBarFromUnit(unitID, "morph")
	ForwardMorphEvent("MorphStop", unitID)
end

local function MorphFinished(unitID, newUnitID)
	if notificationTimeout <= 0 then
		if Spring.GetUnitTeam(unitID) == Spring.GetMyTeamID() then
			if resourcePrompts == 1 and WG.AddNotification then
				WG.AddNotification("morphFinished")
			end
		end
	end
	notificationTimeout = 10
	UnitMorphs[unitID] = nil
	removeBarFromUnit(unitID, "morph")
	ForwardMorphEvent("MorphFinished", unitID, newUnitID)
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

function widget:RecvLuaMsg(msg, playerID)
	if msg:sub(1, 18) == 'LobbyOverlayActive' then
		chobbyInterface = (msg:sub(1, 19) == 'LobbyOverlayActive1')
	end
end

function widget:DrawScreenEffects()
	-- DrawScreenEffects runs after deferred lighting, distortion and bloom, so
	-- bar colors stay clean. Depth test still occludes against terrain because
	-- the shader does world to clip via the engine camera UBO.
	if not drawEnabled then return end
	if chobbyInterface then return end
	if not drawWhenGuiHidden and Spring.IsGUIHidden() then return end

	if healthBarVBO.usedElements > 0 or featureHealthVBO.usedElements > 0
		or featureResurrectVBO.usedElements > 0 or featureReclaimVBO.usedElements > 0 then

		local disticon = Spring.GetConfigInt("UnitIconDistance", 200) * 27.5
		gl.DepthTest(true)
		gl.DepthMask(true)
		gl.Texture(0, healthbartexture)
		healthBarShader:Activate()
		healthBarShader:SetUniform("iconDistance", disticon)
		if not debugmode then healthBarShader:SetUniform("cameraDistanceMult", 1.0) end
		healthBarShader:SetUniform("cameraDistanceMultGlyph", glphydistmult)
		healthBarShader:SetUniform("skipGlyphsNumbers", skipGlyphsNumbers)

		if healthBarVBO.usedElements > 0 then
			if useGeometryShader then
				healthBarVBO.VAO:DrawArrays(GL.POINTS, healthBarVBO.usedElements)
			else
				healthBarVBO.VAO:DrawArrays(GL.TRIANGLE_STRIP, 4, 0, healthBarVBO.usedElements)
			end
		end

		healthBarShader:SetUniform("cameraDistanceMultGlyph", glyphdistmultfeatures)
		if featureHealthVBO.usedElements > 0 then
			if not debugmode then healthBarShader:SetUniform("cameraDistanceMult", featureHealthDistMult) end
			if useGeometryShader then
				featureHealthVBO.VAO:DrawArrays(GL.POINTS, featureHealthVBO.usedElements)
			else
				featureHealthVBO.VAO:DrawArrays(GL.TRIANGLE_STRIP, 4, 0, featureHealthVBO.usedElements)
			end
		end
		if featureResurrectVBO.usedElements > 0 then
			if not debugmode then healthBarShader:SetUniform("cameraDistanceMult", featureResurrectDistMult) end
			if useGeometryShader then
				featureResurrectVBO.VAO:DrawArrays(GL.POINTS, featureResurrectVBO.usedElements)
			else
				featureResurrectVBO.VAO:DrawArrays(GL.TRIANGLE_STRIP, 4, 0, featureResurrectVBO.usedElements)
			end
		end
		if featureReclaimVBO.usedElements > 0 then
			if not debugmode then healthBarShader:SetUniform("cameraDistanceMult", featureReclaimDistMult) end
			if useGeometryShader then
				featureReclaimVBO.VAO:DrawArrays(GL.POINTS, featureReclaimVBO.usedElements)
			else
				featureReclaimVBO.VAO:DrawArrays(GL.TRIANGLE_STRIP, 4, 0, featureReclaimVBO.usedElements)
			end
		end

		healthBarShader:Deactivate()
		gl.Texture(false)
		gl.DepthTest(false)
		gl.DepthMask(false)
	end
end

--------------------------------------------------------------------------------
-- Actions, config, lifecycle
--------------------------------------------------------------------------------

local function showhealthbars(cmd, line, words)
	if words[1] and words[1] ~= "" then
		drawEnabled = (words[1] == "1")
	else
		drawEnabled = not drawEnabled
	end
end

function widget:TextCommand(command)
	if string.find(command, "debughealthbars", nil, true) == 1 then
		debugmode = not debugmode
		spEcho("Debug mode for Health Bars GL4 set to", debugmode)
		if healthBarVBO then healthBarVBO.debug = debugmode end
	end
end

--------------------------------------------------------------------------------
-- Bar geometry export
--
-- Other world-anchored widgets (tech upgrade button, world labels) stack above
-- the bars, so they need the screen position of the topmost bar's upper edge.
-- This mirrors the shader exactly:
--   center = drawPos + (HEIGHTOFFSET + unitDefHeight + additionalheightaboveunit * effScale) on world Y
--   top    = center + cameraUp * (BARHEIGHT * BARSCALE * effScale)
-- (the geometry shader builds the quad in camera-facing space, so the bar's
-- vertical extent runs along the camera's up vector, not world up). Row 0 is
-- the top row; further rows stack downward, so only row 0 matters here.
--------------------------------------------------------------------------------

local spGetCameraVectors    = Spring.GetCameraVectors
local spWorldToScreenCoords = Spring.WorldToScreenCoords

-- Returns sx, sy of the top edge of the unit's bar stack, or nil if the unit
-- currently has no bars (or bars are hidden via F9).
local function GetBarTopScreenPos(unitID)
	if not drawEnabled then return nil end
	local count = unitBars[unitID]
	if not count or count <= 0 then return nil end
	local unitDefID = trackedUnits[unitID] or spGetUnitDefID(unitID)
	if not unitDefID then return nil end

	local x, y, z = spGetUnitPosition(unitID)
	if not x then return nil end

	local effScale = ((variableBarSizes and unitDefSizeMultipliers[unitDefID]) or 1.0) * barScale
	local centerY  = y + shaderConfig.HEIGHTOFFSET + (unitDefHeights[unitDefID] or 32) + additionalheightaboveunit * effScale
	local extent   = shaderConfig.BARHEIGHT * shaderConfig.BARSCALE * effScale

	local up = spGetCameraVectors().up
	local sx, sy = spWorldToScreenCoords(x + up[1] * extent, centerY + up[2] * extent, z + up[3] * extent)
	return sx, sy
end

-- Returns sx, sy of the bottom edge of the top bar row, whether or not the
-- unit is showing a bar at the moment. Something drawn under the health bar
-- (the transport slot squares) uses this so that it does not jump when the
-- bar appears and disappears.
local function GetBarBottomScreenPos(unitID)
	local unitDefID = trackedUnits[unitID] or spGetUnitDefID(unitID)
	if not unitDefID then return nil end
	local x, y, z = spGetUnitPosition(unitID)
	if not x then return nil end

	local effScale = ((variableBarSizes and unitDefSizeMultipliers[unitDefID]) or 1.0) * barScale
	local centerY  = y + shaderConfig.HEIGHTOFFSET + (unitDefHeights[unitDefID] or 32) + additionalheightaboveunit * effScale
	local extent   = shaderConfig.BARHEIGHT * shaderConfig.BARSCALE * effScale

	local up = spGetCameraVectors().up
	local sx, sy, sz = spWorldToScreenCoords(x - up[1] * extent, centerY - up[2] * extent, z - up[3] * extent)
	return sx, sy, sz
end

-- The size of a unit type's bar in elmos (half its length, its thickness), the
-- camera distances between which bars fade out, and how far above the unit's
-- base the bar floats. Something that has to
-- scale with zoom exactly as the bars do (the transport slot squares) is
-- sized from these.
local function GetBarWorldSize(unitDefID)
	local effScale = ((variableBarSizes and unitDefSizeMultipliers[unitDefID]) or 1.0) * barScale
	local unit = shaderConfig.BARSCALE * effScale
	local rise = shaderConfig.HEIGHTOFFSET + (unitDefHeights[unitDefID] or 32) + additionalheightaboveunit * effScale
	return shaderConfig.BARWIDTH * unit, shaderConfig.BARHEIGHT * unit, shaderConfig.BARFADESTART, shaderConfig.BARFADEEND, rise
end

function widget:Initialize()
	if not gl.CreateShader or not gl.SetUnitBufferUniforms then
		spEcho("Health Bars GL4: engine lacks required GL4 API (gl.SetUnitBufferUniforms), removing widget")
		widgetHandler:RemoveWidget()
		return
	end

	gameFrame = spGetGameFrame()

	-- take over F9 from the engine, like the old widget did
	Spring.SendCommands({ "showhealthbars 0" })
	Spring.SendCommands({ "showrezbars 0" })
	widgetHandler:AddAction("showhealthbars", showhealthbars)
	local function TakeKey()
		Spring.SendCommands({ "unbind f9 showhealthbars" })
		Spring.SendCommands({ "bind f9 luaui showhealthbars" })
	end
	TakeKey()
	if WG.SFKeybindings and WG.SFKeybindings.AddReapplyHook then
		WG.SFKeybindings.AddReapplyHook("Health Bars", TakeKey)
	end

	-- morph gadget hooks, same globals the old widget registered
	widgetHandler:RegisterGlobal('MorphUpdate', MorphUpdate)
	widgetHandler:RegisterGlobal('MorphFinished', MorphFinished)
	widgetHandler:RegisterGlobal('MorphStart', MorphStart)
	widgetHandler:RegisterGlobal('MorphStop', MorphStop)
	widgetHandler:RegisterGlobal('MorphDrawProgress', function()
		return true
	end)

	WG['healthbars'] = {}
	WG['healthbars'].getScale = function()
		return barScale
	end
	WG['healthbars'].setScale = function(value)
		barScale = value
		init()
		initfeaturebars()
	end
	WG['healthbars'].getVariableSizes = function()
		return variableBarSizes
	end
	WG['healthbars'].setVariableSizes = function(value)
		variableBarSizes = value
		init()
		initfeaturebars()
	end
	WG['healthbars'].getDrawWhenGuiHidden = function()
		return drawWhenGuiHidden
	end
	WG['healthbars'].setDrawWhenGuiHidden = function(value)
		drawWhenGuiHidden = value
	end
	WG['healthbars'].getBarTopScreenPos = GetBarTopScreenPos
	WG['healthbars'].getBarBottomScreenPos = GetBarBottomScreenPos
	WG['healthbars'].getBarWorldSize = GetBarWorldSize
	-- Morph event relay (see morphListeners above). `handlers` is a table of
	-- MorphStart / MorphStop / MorphFinished / MorphUpdate functions, any of
	-- which may be omitted. getMorphs returns the live progress table.
	WG['healthbars'].addMorphListener = function(id, handlers)
		morphListeners[id] = handlers
	end
	WG['healthbars'].removeMorphListener = function(id)
		morphListeners[id] = nil
	end
	WG['healthbars'].getMorphs = function()
		return UnitMorphs
	end

	if not initGL4() then
		return
	end

	init()
	initfeaturebars()
end

function widget:Shutdown()
	widgetHandler:RemoveAction("showhealthbars")
	if WG.SFKeybindings and WG.SFKeybindings.RemoveReapplyHook then
		WG.SFKeybindings.RemoveReapplyHook("Health Bars")
	end
	Spring.SendCommands({ "unbind f9 luaui" })
	Spring.SendCommands({ "bind f9 showhealthbars" })

	widgetHandler:DeregisterGlobal('MorphUpdate')
	widgetHandler:DeregisterGlobal('MorphFinished')
	widgetHandler:DeregisterGlobal('MorphStart')
	widgetHandler:DeregisterGlobal('MorphStop')
	widgetHandler:DeregisterGlobal('MorphDrawProgress')

	if healthBarShader then
		healthBarShader:Finalize()
	end
	WG['healthbars'] = nil
end

function widget:GetConfigData(data)
	return {
		barScale          = barScale,
		variableBarSizes  = variableBarSizes,
		drawWhenGuiHidden = drawWhenGuiHidden,
	}
end

function widget:SetConfigData(data)
	--barScale = data.barScale or barScale
	if data.variableBarSizes ~= nil then
		variableBarSizes = data.variableBarSizes
	end
	if data.drawWhenGuiHidden ~= nil then
		drawWhenGuiHidden = data.drawWhenGuiHidden
	end
end
