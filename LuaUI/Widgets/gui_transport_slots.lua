function widget:GetInfo()
	return {
		name    = "Transport Slots",
		desc    = "Shows what a transport is carrying as a row of squares under the unit, and its loading radius when selected",
		author  = "",
		date    = "2026-11-29",
		license = "GNU GPL, v2 or later",
		layer   = 49, -- with the other world-anchored HUD pieces
		enabled = true,
	}
end

--------------------------------------------------------------------------------
--
--  A transport has a fixed number of slots; a passenger takes as many as its
--  tech level (see LuaRules/Gadgets/unit_transport_slots.lua). The row shows
--  one square per slot. A passenger that takes several slots is drawn as that
--  many squares joined into one bar, so "3 + 2" reads as a long bar and a
--  shorter one. Empty slots are dim outlines.
--
--  The row sits under the unit and is sized in world units from the health
--  bar's own dimensions (as long as the bar, as thick as the bar), so it grows,
--  shrinks and fades with zoom exactly as the bar does.
--
--  The row is shown for a transport that is carrying something, or that is
--  selected. What is aboard comes from the unit rules param "transport_cargo",
--  which the gadget publishes to allies only: an enemy transport has no row.
--
--------------------------------------------------------------------------------

local TUNE = {
	gap          = 0.18,  -- space between slots, as a fraction of a slot's width
	below        = 0.55,  -- how far under the unit's centre the row sits, in unit radii
	minSquare    = 2.5,   -- px; a row whose slots would be smaller than this is not drawn
	rescanFrames = 6,     -- how often the list of transports on screen is rebuilt
	ringColor    = {1, 1, 1, 0.22},
}

local COL_FULL    = {0.96, 0.97, 1.00, 0.95}
local COL_EMPTY   = {0.05, 0.06, 0.08, 0.55}
local COL_OUTLINE = {0.80, 0.84, 0.90, 0.55}
local COL_SHADOW  = {0.00, 0.00, 0.00, 0.70}

-- what the row is sized from when the health bar widget is not running
local FALLBACK_HALFWIDTH, FALLBACK_HEIGHT, FALLBACK_FADESTART, FALLBACK_FADEEND = 20.5, 7.2, 3200, 3800

local spGetVisibleUnits     = Spring.GetVisibleUnits
local spGetUnitDefID        = Spring.GetUnitDefID
local spGetUnitRulesParam   = Spring.GetUnitRulesParam
local spGetUnitPosition     = Spring.GetUnitPosition
local spWorldToScreenCoords = Spring.WorldToScreenCoords
local spIsUnitSelected      = Spring.IsUnitSelected
local spGetCameraPosition   = Spring.GetCameraPosition
local spGetGroundHeight     = Spring.GetGroundHeight
local spGetSelectedUnits    = Spring.GetSelectedUnits
local spGetCameraVectors    = Spring.GetCameraVectors

local max, min, sqrt = math.max, math.min, math.sqrt

--------------------------------------------------------------------------------
-- Transport types: the same reading of the definitions as the gadget's
--------------------------------------------------------------------------------

local DEFAULT_SLOTS, RADIUS_BASE, RADIUS_PER_TECH = 5, 170, 40

local transportDefs = {} -- unitDefID -> { slots, radius, height }
for unitDefID, ud in pairs(UnitDefs) do
	if ud.isTransport and (ud.transportCapacity or 0) > 0 then
		local cp = ud.customParams or {}
		local tech = max(1, tonumber(string.match(cp.requiretech or "", "(%d+)")) or 1)
		transportDefs[unitDefID] = {
			slots  = tonumber(cp.transportslots) or DEFAULT_SLOTS,
			radius = tonumber(cp.transportradius) or (RADIUS_BASE + RADIUS_PER_TECH * (tech - 1)),
			radius2 = ud.radius or 30, -- model radius, for placing the row under the unit
		}
	end
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

local SG
local vsx, vsy = Spring.GetViewGeometry()
local shown = {}     -- array of { unitID, def, costs = {..} }
local lastScan = -100
local camX, camY, camZ = 0, 0, 0
local camUp, camRight
local colFull, colEmpty, colOutline, colShadow = {}, {}, {}, {}

local function ParseCargo(text)
	local costs = {}
	if text and text ~= "" then
		for n in string.gmatch(text, "%d+") do
			costs[#costs + 1] = tonumber(n)
		end
	end
	return costs
end

local function Rescan()
	local n = 0
	do
		local visible = spGetVisibleUnits(-1, nil, false)
		for i = 1, #visible do
			local unitID = visible[i]
			local def = transportDefs[spGetUnitDefID(unitID) or -1]
			if def then
				-- nil for a transport that is not ours or an ally's
				local text = spGetUnitRulesParam(unitID, "transport_cargo")
				if text and (text ~= "" or spIsUnitSelected(unitID)) then
					n = n + 1
					local e = shown[n] or {}
					e.unitID, e.def, e.costs = unitID, def, ParseCargo(text)
					shown[n] = e
				end
			end
		end
	end
	for i = #shown, n + 1, -1 do
		shown[i] = nil
	end
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

local function Faded(dst, src, alpha)
	dst[1], dst[2], dst[3], dst[4] = src[1], src[2], src[3], src[4] * alpha
	return dst
end

local function DrawRow(e)
	local unitID, def = e.unitID, e.def
	local x, y, z = spGetUnitPosition(unitID)
	if not x then return end

	local halfWidth, height, fadeStart, fadeEnd, rise = FALLBACK_HALFWIDTH, FALLBACK_HEIGHT, FALLBACK_FADESTART, FALLBACK_FADEEND, 80
	local hb = WG.healthbars
	if hb and hb.getBarWorldSize then
		halfWidth, height, fadeStart, fadeEnd, rise = hb.getBarWorldSize(spGetUnitDefID(unitID))
	end

	-- fades out with distance over the same range as the health bar
	local dx, dy, dz = x - camX, y - camY, z - camZ
	local dist = sqrt(dx * dx + dy * dy + dz * dz)
	local alpha = 1 - (dist - fadeStart) / (fadeEnd - fadeStart)
	if alpha <= 0 then return end
	alpha = min(1, alpha)

	-- the top edge of the row, under the unit as the camera sees it
	local drop = def.radius2 * TUNE.below
	local px, py, pz = x - camUp[1] * drop, y - camUp[2] * drop, z - camUp[3] * drop
	local sx, sy, sz = spWorldToScreenCoords(px, py, pz)
	if (sz and sz > 1) or sx < -100 or sx > vsx + 100 or sy < -100 or sy > vsy + 100 then
		return
	end
	-- world size to pixels, measured where the health bar floats so that the
	-- row comes out exactly as long as the bar (the bar is nearer the camera
	-- than the unit's feet, so measuring down here would make the row shorter)
	local by = y + rise
	local bx1 = spWorldToScreenCoords(x, by, z)
	local bx2 = spWorldToScreenCoords(x + camRight[1] * halfWidth, by + camRight[2] * halfWidth, z + camRight[3] * halfWidth)
	local halfPx = bx2 - bx1
	local width = 2 * halfPx
	local sq  = width / (def.slots + (def.slots - 1) * TUNE.gap)
	if sq < TUNE.minSquare then return end
	local gap = sq * TUNE.gap
	local tall = height * halfPx / halfWidth
	local edge = max(0.5, min(1, tall * 0.12))
	local x = sx - halfPx
	local y2 = sy
	local y1 = y2 - tall

	local cFull, cEmpty = Faded(colFull, COL_FULL, alpha), Faded(colEmpty, COL_EMPTY, alpha)
	local cOutline, cShadow = Faded(colOutline, COL_OUTLINE, alpha), Faded(colShadow, COL_SHADOW, alpha)

	local slot = 0
	local function Advance(count, filled)
		local x1 = x + slot * (sq + gap)
		local x2 = x1 + count * sq + (count - 1) * gap
		SG.RoundedRect(x1 - edge, y1 - edge, x2 + edge, y2 + edge, edge, cShadow)
		if filled then
			SG.RoundedRect(x1, y1, x2, y2, edge, cFull)
		else
			SG.RoundedRect(x1, y1, x2, y2, edge, cEmpty)
			SG.RoundedOutline(x1, y1, x2, y2, edge, cOutline, edge)
		end
		slot = slot + count
	end

	for i = 1, #e.costs do
		local count = e.costs[i]
		if slot + count > def.slots then
			count = def.slots - slot
		end
		if count > 0 then
			Advance(count, true)
		end
	end
	while slot < def.slots do
		Advance(1, false)
	end
end

function widget:DrawScreen()
	if Spring.IsGUIHidden() then return end
	SG = SG or WG.StaticGUI
	if not SG then return end

	local frame = Spring.GetDrawFrame()
	if frame - lastScan >= TUNE.rescanFrames then
		lastScan = frame
		Rescan()
	end
	if #shown == 0 then return end

	camX, camY, camZ = spGetCameraPosition()
	local vectors = spGetCameraVectors()
	camUp, camRight = vectors.up, vectors.right

	for i = 1, #shown do
		DrawRow(shown[i])
	end
	SG.Flush()
end

-- The loading radius of each selected transport, on the ground under it.
function widget:DrawWorldPreUnit()
	if Spring.IsGUIHidden() then return end
	local selected = spGetSelectedUnits()
	if #selected == 0 or #selected > 40 then return end
	local drew = false
	for i = 1, #selected do
		local unitID = selected[i]
		local def = transportDefs[spGetUnitDefID(unitID) or -1]
		if def then
			local x, _, z = spGetUnitPosition(unitID)
			if x then
				if not drew then
					drew = true
					gl.LineWidth(1.5)
					gl.Color(TUNE.ringColor)
				end
				gl.DrawGroundCircle(x, spGetGroundHeight(x, z), z, def.radius, 64)
			end
		end
	end
	if drew then
		gl.LineWidth(1)
		gl.Color(1, 1, 1, 1)
	end
end

function widget:SelectionChanged()
	lastScan = -100 -- a selected transport shows its (empty) row at once
end

function widget:ViewResize(nx, ny)
	vsx, vsy = nx, ny
end

function widget:Initialize()
	widget:ViewResize(Spring.GetViewGeometry())
	WG.transportSlots = {tune = TUNE}
end

function widget:Shutdown()
	WG.transportSlots = nil
end
