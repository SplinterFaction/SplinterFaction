function widget:GetInfo()
	return {
		name    = "Tech Upgrade Button",
		desc    = "World-anchored upgrade button on your EM converters and commander. Mirrors the order-panel Upgrade command from unit_morph.lua; click to start the morph.",
		author  = "Scary le Poo",
		date    = "2026-08-24",
		license = "GNU GPL, v2 or later",
		layer   = 50,          -- above healthbars, below panels
		enabled = true,
	}
end

--------------------------------------------------------------------------------
--
-- HOW IT WORKS
--
-- unit_morph.lua inserts a real command description on every unit that has a
-- morphdef. The command id is assigned at gadget load (CMD_MORPH + n, n being
-- the global morphdef index), so this widget never hard-codes an id. Instead
-- it scans each extractor's cmdDescs for the first id inside the morph range
-- and mirrors it: same disabled state, same tooltip, same order.
--
-- The button is drawn in DrawScreen through the Static GUI shapes module
-- (WG.StaticGUI). Each extractor's anchor point is projected with
-- Spring.WorldToScreenCoords every frame; the resulting rects are cached so
-- MousePress can hit-test them. A click issues GiveOrderToUnit with the
-- mirrored cmdID. The gadget's AllowCommand / CommandFallback / StartMorph do
-- the real work (tech check, RP spend, team message when short), so nothing
-- here is authoritative.
--
-- Progress: while a morph runs the gadget broadcasts Script.LuaUI.MorphUpdate
-- every frame with {progress, into} per morphing unit. The button stays on
-- screen during the morph with a progress ring around the icon and a
-- percentage in place of the cost; clicks on it are consumed but do nothing.
--
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- Tunables
--------------------------------------------------------------------------------

-- Morph command range, mirrored from unit_morph.lua:
--   CMD_MORPH = 31410 (+n per morphdef), CMD_MORPH_STOP = 32410 (+n),
--   CMD_MORPH_PAUSE = 33410, CMD_MORPH_QUEUE = 34410.
-- STOP begins 1000 above MORPH, so the morph range is [31410, 32410).
local CMD_MORPH_FIRST = 31410
local CMD_MORPH_LAST  = 32409
local CMD_MORPH_QUEUE = 34410
local CMD_MORPH_STOP  = 32410   -- also takes a waiting unit out of the queue

local RP_RULES_PARAM  = "researchPoints"   -- game_researchpoints_ledger.lua

local RESCAN_FRAMES   = 15       -- how often the visible-mex set and RP are refreshed
local MAX_CAM_HEIGHT  = 2600     -- hide all buttons when the camera is higher than this above ground
local ANCHOR_LIFT     = 22       -- elmos above the unit's top to place the button

-- Pixel sizes, authored for a 1080-pixel-tall view. ApplyScale derives the
-- working values below from these, so the button keeps the same share of
-- the screen at any resolution (about twice the pixels on a 4K display).
local BASE = {
	BAR_STACK_GAP = 3,    -- px between the healthbar's top edge and the button's bottom
	BTN_W         = 96,   -- button size (tall enough for the ring)
	BTN_H         = 34,
	ICON_SIZE     = 24,   -- unit picture inside the button
	PAD           = 5,
	RADIUS        = 5,
	BORDER        = 1.5,
	FONT_SIZE     = 14,   -- atlas size; the two label lines are drawn smaller
	CAPTION_SIZE  = 9,    -- "UPGRADE" / "UPGRADING" caption
	COST_SIZE     = 13,   -- "100 RP" / "63%" line
	LINE_GAP      = 1,    -- px between the two lines
	BTN_W_YIELD   = 112,  -- a converter's button is wider and has a third line:
	YIELD_H       = 15,   -- ...what the upgrade would give ("+9.8 M  -54 E")
	YIELD_SIZE    = 11,
	RING_WIDTH    = 2.5,
	RING_PAD      = 3,    -- gap between icon edge and ring
}
local SCALE_REF_VSY   = 1080     -- view height the BASE sizes were authored at
local SCALE_MIN       = 0.75     -- below this the caption stops being legible
local SCALE_MAX       = 4.0

local FONT_FILE       = "fonts/Saira_SemiCondensed-SemiBold.ttf"

-- Colours (r, g, b, a)
local COL_BG          = { 0.06, 0.07, 0.09, 0.88 }
local COL_BG_HOVER    = { 0.12, 0.14, 0.18, 0.94 }
local COL_BORDER      = { 0.55, 0.60, 0.68, 0.90 }
local COL_BORDER_HOT  = { 1.00, 1.00, 1.00, 1.00 }
local COL_BORDER_GREY = { 0.35, 0.35, 0.38, 0.70 }
local COL_ICON        = { 1, 1, 1, 1 }
local COL_ICON_GREY   = { 0.5, 0.5, 0.5, 0.6 }
local COL_RP          = { 190/255, 120/255, 1, 1 }   -- violet, matches ResearchStr in unit_morph.lua
local COL_RP_GREY     = { 190/255, 120/255, 1, 0.45 }
local COL_CAPTION     = { 0.78, 0.80, 0.84, 0.95 }
local COL_CAPTION_GREY= { 0.78, 0.80, 0.84, 0.45 }
-- the yield line: plain (no verdict), worth it, partly powered, a net loss
local COL_YIELD       = { 0.86, 0.88, 0.92, 0.95 }
local COL_YIELD_GOOD  = { 0.44, 0.86, 0.55, 1 }
local COL_YIELD_WARN  = { 1.00, 0.61, 0.13, 1 }
local COL_YIELD_BAD   = { 1.00, 0.35, 0.31, 1 }
local COL_YIELD_RULE  = { 0.55, 0.60, 0.68, 0.30 }
local COL_RING_BG     = { 0.30, 0.32, 0.36, 0.80 }
local COL_RING        = { 190/255, 120/255, 1, 1 }
local RING_SEGMENTS   = 32       -- segments for a full circle

--------------------------------------------------------------------------------
-- Engine locals
--------------------------------------------------------------------------------

local spGetVisibleUnits       = Spring.GetVisibleUnits
local spGetUnitDefID          = Spring.GetUnitDefID
local spGetUnitPosition       = Spring.GetUnitPosition
local spGetUnitCmdDescs       = Spring.GetUnitCmdDescs
local spGetUnitIsBeingBuilt   = Spring.GetUnitIsBeingBuilt
local spWorldToScreenCoords   = Spring.WorldToScreenCoords
local spGiveOrderToUnit       = Spring.GiveOrderToUnit
local spGiveOrderToUnitArray  = Spring.GiveOrderToUnitArray
local spGetMyTeamID           = Spring.GetMyTeamID
local spGetSpectatingState    = Spring.GetSpectatingState
local spGetTeamRulesParam     = Spring.GetTeamRulesParam
local spGetUnitRulesParam     = Spring.GetUnitRulesParam
local spGetCameraPosition     = Spring.GetCameraPosition
local spGetGroundHeight       = Spring.GetGroundHeight
local spGetGameFrame          = Spring.GetGameFrame
local spGetModKeyState        = Spring.GetModKeyState
local spGetViewGeometry       = Spring.GetViewGeometry
local spGetConfigFloat        = Spring.GetConfigFloat
local spEcho                  = Spring.Echo

local glLoadFont              = gl.LoadFont
local glDeleteFont            = gl.DeleteFont

local mathFloor               = math.floor
local mathMax                 = math.max
local mathSin                 = math.sin
local mathCos                 = math.cos
local mathPi                  = math.pi
local tableSort               = table.sort
local strMatch                = string.match
local strFormat               = string.format

--------------------------------------------------------------------------------
-- State. Kept in a handful of tables so the file stays well under the Lua 5.1
-- 200-local limit no matter how it grows.
--------------------------------------------------------------------------------

local SG            = nil            -- WG.StaticGUI, resolved lazily
local font          = nil            -- SG-wrapped font
local vsx, vsy      = 1, 1

-- Working pixel sizes, derived from BASE by ApplyScale. The draw code reads
-- these directly, so it never has to know about scaling.
local uiScale       = 1
local BAR_STACK_GAP, BTN_W, BTN_H, ICON_SIZE, PAD, RADIUS, BORDER
local FONT_SIZE, CAPTION_SIZE, COST_SIZE, LINE_GAP, RING_WIDTH, RING_PAD
local BTN_W_YIELD, YIELD_H, YIELD_SIZE

-- View height relative to 1080p, times the player's ui_scale setting
-- (defaults to 1 when unset), clamped.
local function ComputeScale(viewY)
	local user = spGetConfigFloat and spGetConfigFloat("ui_scale", 1) or 1
	local s = ((viewY or SCALE_REF_VSY) / SCALE_REF_VSY) * (user or 1)
	if s < SCALE_MIN then s = SCALE_MIN end
	if s > SCALE_MAX then s = SCALE_MAX end
	return s
end

-- Integer sizes are rounded so rect edges stay on pixel boundaries; the
-- stroke widths and text sizes stay fractional. FONT_SIZE is the atlas
-- size, and BindSG rebuilds the font whenever it changes.
local function ApplyScale(s)
	uiScale = s
	local function px(v) return mathMax(1, mathFloor(v * s + 0.5)) end
	BAR_STACK_GAP = px(BASE.BAR_STACK_GAP)
	BTN_W         = px(BASE.BTN_W)
	BTN_H         = px(BASE.BTN_H)
	ICON_SIZE     = px(BASE.ICON_SIZE)
	PAD           = px(BASE.PAD)
	RADIUS        = px(BASE.RADIUS)
	LINE_GAP      = px(BASE.LINE_GAP)
	RING_PAD      = px(BASE.RING_PAD)
	FONT_SIZE     = px(BASE.FONT_SIZE)
	BORDER        = BASE.BORDER * s
	RING_WIDTH    = BASE.RING_WIDTH * s
	CAPTION_SIZE  = BASE.CAPTION_SIZE * s
	COST_SIZE     = BASE.COST_SIZE * s
	BTN_W_YIELD   = px(BASE.BTN_W_YIELD)
	YIELD_H       = px(BASE.YIELD_H)
	YIELD_SIZE    = BASE.YIELD_SIZE * s
end
ApplyScale(1)

local myTeamID      = 0
local isSpec        = false
local rpBalance     = 0
local camTooHigh    = false
local lastRescan    = -1

-- morphing[unitID] = progress (0..1), fed by MorphStart / MorphUpdate,
-- cleared by MorphStop / MorphFinished / UnitDestroyed.
local morphing      = {}

-- mexes[unitID] = { cmdID, rp, tex, tooltip, lift, hidden, morphing }
--   cmdID   : morph command id mirrored from the unit's cmdDescs
--   rp      : research cost (number, may be 0)
--   tex     : texture name for the icon ("#<unitDefID>" of the morph target)
--   tooltip : gadget-authored tooltip, forwarded to widget:GetTooltip
--   lift    : world-space Y offset above the unit's position
--   hidden  : true after a click, until the gadget confirms via MorphStart
--   morphing: true while the gadget reports the unit mid-morph
local mexes         = {}
local mexList       = {}             -- array of unitIDs for deterministic iteration

-- rects[unitID] = { x1, y1, x2, y2, affordable } rebuilt every DrawScreen
local rects         = {}
local rectList      = {}
local hoverID       = nil

-- Per-unitDefID info cache: { isMex, rp, tex, lift }
local defInfo       = {}

--------------------------------------------------------------------------------
-- Static data
--------------------------------------------------------------------------------

local function Flag(v)
	return (v == true) or (v == "true") or (v == "1") or (v == 1)
end

-- Everything this widget needs to know about a unit type. `rp` and `tex`
-- come from the customParams unit_morph.lua reads (morphdef__research,
-- morphdef__into); if a unit uses gamedata/morph_defs.lua instead, the
-- tooltip parse in ScanUnit fills them in.
local function GetDefInfo(unitDefID)
	local info = defInfo[unitDefID]
	if info then return info end

	local ud = UnitDefs[unitDefID]
	info = { isMex = false, rp = nil, tex = nil, lift = 0 }
	if ud then
		info.name = ud.name
		local cp = ud.customParams or {}
		-- Which units get a button. customParams arrive as strings at runtime
		-- ("true" / "1"), so compare loosely.
		--   metal_extractor : SF's EM Converters (they don't extractsMetal)
		--   iscommander     : commander tech morphs (T1 -> T2 -> T3 -> T4)
		--   func == "tech"  : same test unit_morph.lua uses for tech units
		--   upgrade_button  : explicit opt-in for anything else
		info.isMex = Flag(cp.metal_extractor) or Flag(cp.iscommander)
		              or (cp.func == "tech") or Flag(cp.upgrade_button)
		              or ((ud.extractsMetal or 0) > 0)
		info.rp = tonumber(cp.morphdef__research)
		if cp.morphdef__into then
			local into = UnitDefNames[cp.morphdef__into]
			if into then
				info.tex = "#" .. into.id
				info.into = into.name
			end
		end
		-- Sit the button above the model: height is authored per unitdef,
		-- radius is a fallback for models without a sensible height.
		info.lift = mathMax(ud.height or 0, (ud.radius or 0) * 0.8) + ANCHOR_LIFT
	end
	defInfo[unitDefID] = info
	return info
end

--------------------------------------------------------------------------------
-- Scanning
--------------------------------------------------------------------------------

-- Parses the RP cost out of a gadget tooltip ("research: 400"). Colour codes
-- precede the label, so match on the label alone.
local function ParseTooltipRP(tooltip)
	if not tooltip then return nil end
	local n = strMatch(tooltip, "research:%s*(%d+)")
	return n and tonumber(n) or nil
end

-- Resolves the icon texture from the morph cmdDesc if customParams didn't.
-- unit_morph sets texture = "#<into name>"; gl.Texture wants "#<unitDefID>".
local function ResolveTexture(cmdTex)
	if not cmdTex then return nil end
	local name = strMatch(cmdTex, "^#(.+)$")
	if name then
		local ud = UnitDefNames[name]
		if ud then return "#" .. ud.id end
		if tonumber(name) then return cmdTex end
		return nil
	end
	return cmdTex   -- a real image path from morphdef.texture
end

--------------------------------------------------------------------------------
-- What an upgrade would give (converters only)
--------------------------------------------------------------------------------

-- The converters' numbers: the same file the gadget sets their output from.
local makerConfig = VFS.Include("gamedata/configs/metal_makers.lua")
local BASE_SPOT_VALUE = 3   -- the energy numbers are for metalSpot_value == 3

-- Team figures for the yield line, read once per rescan.
local yieldTeam = { spot = nil, budget = nil, demand = nil, full = nil }

local function RefreshYieldTeam()
	yieldTeam.spot   = Spring.GetGameRulesParam("metalSpot_value")
	-- only there with the "converterthrottle" modoption
	yieldTeam.budget = spGetTeamRulesParam(myTeamID, "converter_budget")
	yieldTeam.demand = spGetTeamRulesParam(myTeamID, "converter_demand")
	yieldTeam.full   = spGetTeamRulesParam(myTeamID, "converter_full")
end

local function FormatMetal(v)
	v = mathFloor(v * 10 + 0.5) / 10
	if v >= 0 then return strFormat("+%.1f M", v) end
	return strFormat("%.1f M", v)
end

-- Returns the line's text and colour for upgrading `fromName` to `intoName`,
-- or nil when either is not a converter.
--
-- Without the throttle it is the plain difference: more metal, more upkeep.
-- With it the converters share whatever energy is left over, so the line
-- shows what the team's metal would really do:
--   green   the energy is there, with room to spare
--   orange  the energy is there but the upgrade takes most of what is spare
--           (more than YIELD_TIGHT of it), or it is not all there and the
--           team still comes out ahead
--   red     the team gains nothing or loses metal: a higher tier makes less
--           metal per energy and takes its share from the others
-- "need N E" is the energy income still missing.
local YIELD_TIGHT = 0.5
local function YieldLine(fromName, intoName)
	local mult = makerConfig.multipliers
	local upkeep = makerConfig.energyBase
	local spot = yieldTeam.spot
	if not (spot and fromName and intoName and mult[fromName] and mult[intoName]) then
		return nil
	end
	local dMetal  = spot * (mult[intoName] - mult[fromName])
	local dEnergy = ((upkeep[intoName] or 0) - (upkeep[fromName] or 0)) * (spot / BASE_SPOT_VALUE)

	local budget, demand, full = yieldTeam.budget, yieldTeam.demand, yieldTeam.full
	if not (budget and demand and full) then
		return strFormat("%s  -%d E", FormatMetal(dMetal), mathFloor(dEnergy + 0.5)), COL_YIELD
	end

	local newDemand = demand + dEnergy
	if newDemand <= budget + 0.5 then
		-- affordable; orange when it eats most of the energy still to spare
		local spare = budget - demand
		local tight = dEnergy > spare * YIELD_TIGHT
		return strFormat("%s  -%d E", FormatMetal(dMetal), mathFloor(dEnergy + 0.5)),
		       tight and COL_YIELD_WARN or COL_YIELD_GOOD
	end
	local shareNow = (demand > 0) and math.min(1, budget / demand) or 1
	local gain = (budget / newDemand) * (full + dMetal) - shareNow * full
	local need = mathMax(1, mathFloor(newDemand - budget + 0.5))
	return strFormat("%s  need %d E", FormatMetal(gain), need),
	       (gain > 0.05) and COL_YIELD_WARN or COL_YIELD_BAD
end

-- Returns an entry table for a unit that currently has an enabled morph
-- command, or nil.
local function ScanUnit(unitID, unitDefID)
	local info = GetDefInfo(unitDefID)
	if not info.isMex then return nil end
	if spGetUnitIsBeingBuilt(unitID) then return nil end

	local descs = spGetUnitCmdDescs(unitID)
	if not descs then return nil end
	for i = 1, #descs do
		local d = descs[i]
		local id = d.id
		if id and id >= CMD_MORPH_FIRST and id <= CMD_MORPH_LAST then
			local inMorph = morphing[unitID] ~= nil
			-- An upgrade a Coilbox mission forbids (unit_morph.lua says so in
			-- the tooltip) has no button at all: there is nothing to work toward.
			if d.disabled and not inMorph and d.tooltip
					and string.find(d.tooltip, "Not available in this mission", 1, true) then
				return nil
			end
			-- A unit that can still be upgraded always has its button. When
			-- the upgrade is locked (tech level or another requirement, which
			-- the gadget's tooltip spells out after "Requires:") the button
			-- is greyed and its caption says what is missing.
			local locked
			if d.disabled and not inMorph and d.tooltip and strMatch(d.tooltip, "Requires:") then
				-- the gadget lists what is missing: "level: N" or tech names
				-- such as "tech2"; with several, the highest is the one to show
				local req = string.lower(strMatch(d.tooltip, "Requires:(.*)") or "")
				local level = tonumber(strMatch(req, "level:%s*(%d+)"))
				for n in string.gmatch(req, "tech%s*(%d+)") do
					n = tonumber(n)
					if n and ((not level) or n > level) then level = n end
				end
				locked = level and ("NEEDS TECH " .. level) or "LOCKED"
			end
			local rp = info.rp or ParseTooltipRP(d.tooltip) or 0
			local tex = info.tex or ResolveTexture(d.texture)
			-- the target's name, for the yield line (converters only)
			local into = info.into
			if not into and d.texture then
				local n = strMatch(d.texture, "^#(.+)$")
				local ud = n and (UnitDefNames[n] or UnitDefs[tonumber(n) or -1])
				into = ud and ud.name
			end
			local yieldText, yieldColor
			if not inMorph then
				yieldText, yieldColor = YieldLine(info.name, into)
			end
			-- place in the team's upgrade queue, published by the gadget
			local queued = Spring.GetUnitRulesParam(unitID, "morph_queue")
			queued = tonumber(queued) or 0
			return {
				queued     = (queued > 0) and queued or nil,
				locked     = locked,
				yieldText  = yieldText,
				yieldColor = yieldColor,
				cmdID   = id,
				rp      = rp,
				tex     = tex,
				tooltip = d.tooltip or "Upgrade",
				lift    = info.lift,
				hidden  = false,
				morphing = inMorph,
			}
		end
	end
	return nil
end

local function RebuildList()
	local n = 0
	for unitID in pairs(mexes) do
		n = n + 1
		mexList[n] = unitID
	end
	for i = #mexList, n + 1, -1 do
		mexList[i] = nil
	end
	tableSort(mexList)
end

local function Rescan()
	rpBalance = tonumber(spGetTeamRulesParam(myTeamID, RP_RULES_PARAM)) or 0

	-- Camera height cull: no buttons when zoomed out to strategic view.
	local cx, cy, cz = spGetCameraPosition()
	local ground = spGetGroundHeight(cx, cz) or 0
	camTooHigh = (cy - ground) > MAX_CAM_HEIGHT

	for k in pairs(mexes) do mexes[k] = nil end
	RefreshYieldTeam()

	if isSpec or camTooHigh then
		RebuildList()
		return
	end

	-- Only units this player owns; allies get nothing (you can't order them).
	local visible = spGetVisibleUnits(myTeamID, nil, false)
	if visible then
		for i = 1, #visible do
			local unitID = visible[i]
			local unitDefID = spGetUnitDefID(unitID)
			if unitDefID then
				local entry = ScanUnit(unitID, unitDefID)
				if entry then
					mexes[unitID] = entry
				end
			end
		end
	end
	RebuildList()
end

local function Forget(unitID)
	if mexes[unitID] then
		mexes[unitID] = nil
		RebuildList()
	end
	rects[unitID] = nil
	if hoverID == unitID then hoverID = nil end
end

--------------------------------------------------------------------------------
-- Orders
--------------------------------------------------------------------------------

local function IssueUpgrade(unitID, queue)
	local entry = mexes[unitID]
	if not entry or entry.morphing then return false end
	if queue then
		-- Shift-click toggles: a unit already waiting is taken out again.
		-- The button stays up either way; the next rescan shows its place.
		spGiveOrderToUnit(unitID, entry.queued and CMD_MORPH_STOP or CMD_MORPH_QUEUE, {}, 0)
		return true
	end
	spGiveOrderToUnit(unitID, entry.cmdID, {}, 0)
	-- Optimistic removal; the next rescan re-adds it if the gadget refused.
	entry.hidden = true
	return true
end

-- Ctrl-click: upgrade every visible affordable mex, cheapest first, without
-- overspending the current balance.
local function IssueUpgradeAll()
	local budget = rpBalance
	local ordered = {}
	for i = 1, #mexList do
		local unitID = mexList[i]
		local e = mexes[unitID]
		if e and not e.hidden and not e.morphing and not e.locked then
			ordered[#ordered + 1] = unitID
		end
	end
	tableSort(ordered, function(a, b)
		local ra, rb = mexes[a].rp, mexes[b].rp
		if ra ~= rb then return ra < rb end
		return a < b
	end)
	local issued = 0
	for i = 1, #ordered do
		local unitID = ordered[i]
		local e = mexes[unitID]
		if e.rp <= budget then
			budget = budget - e.rp
			IssueUpgrade(unitID, false)
			issued = issued + 1
		end
	end
	return issued
end

--------------------------------------------------------------------------------
-- Hit testing
--------------------------------------------------------------------------------

local function HitTest(mx, my)
	-- Later-drawn buttons are on top, so test in reverse draw order.
	for i = #rectList, 1, -1 do
		local unitID = rectList[i]
		local r = rects[unitID]
		if r and mx >= r[1] and mx <= r[3] and my >= r[2] and my <= r[4] then
			return unitID, r
		end
	end
	return nil
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

-- The end-game graph is a full-screen modal; nothing world-anchored should
-- draw or take clicks while it is open.
local function ModalOpen()
	local eg = WG.StaticEndGraph
	return eg ~= nil and eg.IsOpen ~= nil and eg.IsOpen() == true
end

-- Atlas size the current font was built at. A resize that changes
-- FONT_SIZE triggers a rebuild here (in a draw callin, where GL is allowed),
-- so text is rasterized at its drawn size instead of stretched.
local fontAtlas = 0

local function BindSG()
	if not SG then
		SG = WG.StaticGUI
		if not SG then return false end
	end
	if fontAtlas == FONT_SIZE then return font ~= nil end
	fontAtlas = FONT_SIZE   -- set first: a failed load is not retried every frame
	local outline = mathMax(1, mathFloor(uiScale + 0.5))
	local raw = glLoadFont(FONT_FILE, FONT_SIZE, outline, 1.0)
	if not raw then
		spEcho("[TechUpgradeButton] failed to load " .. FONT_FILE .. " at size " .. FONT_SIZE)
		return font ~= nil      -- keep drawing with the previous atlas if there is one
	end
	if font then SG.DeleteFont(font) end
	font = SG.WrapFont(raw)
	return true
end

-- Arc from 12 o'clock clockwise, `frac` of a full turn. Screen Y is up.
local arcPts = {}
local function DrawRing(cx, cy, radius, frac, width, color)
	local segs = mathMax(2, mathFloor(RING_SEGMENTS * frac + 0.5))
	if frac >= 1 then segs = RING_SEGMENTS end
	local n = 0
	for i = 0, segs do
		local t = (i / segs) * frac
		local ang = mathPi * 0.5 - t * 2 * mathPi
		n = n + 1; arcPts[n] = cx + mathCos(ang) * radius
		n = n + 1; arcPts[n] = cy + mathSin(ang) * radius
	end
	for i = #arcPts, n + 1, -1 do arcPts[i] = nil end
	SG.LineStrip(arcPts, width, color)
	return n / 2
end

local function DrawButton(unitID, e, sx, sy, affordable, hovered)
	-- a converter's button has the yield line as an extra row at the bottom
	local yieldH = e.yieldText and YIELD_H or 0
	local width = e.yieldText and BTN_W_YIELD or BTN_W
	local x1 = mathFloor(sx - width * 0.5)
	local y1 = mathFloor(sy)
	local x2 = x1 + width
	local y2 = y1 + BTN_H + yieldH

	local inMorph = e.morphing
	local bg     = (hovered and not inMorph) and COL_BG_HOVER or COL_BG
	local border = (inMorph or not affordable) and COL_BORDER_GREY
	              or (hovered and COL_BORDER_HOT or COL_BORDER)

	SG.RoundedRect(x1, y1, x2, y2, RADIUS, bg)
	SG.RoundedOutline(x1, y1, x2, y2, RADIUS, border, BORDER)

	local ix1 = x1 + PAD
	local iy1 = y1 + yieldH + (BTN_H - ICON_SIZE) * 0.5
	if yieldH > 0 then
		SG.RoundedRect(x1 + PAD, y1 + yieldH - 1, x2 - PAD, y1 + yieldH, 0, COL_YIELD_RULE)
	end
	if e.tex then
		SG.Icon(ix1, iy1, ix1 + ICON_SIZE, iy1 + ICON_SIZE, e.tex,
		        (affordable and not inMorph) and COL_ICON or COL_ICON_GREY)
	end
	if inMorph then
		local cx, cy = ix1 + ICON_SIZE * 0.5, iy1 + ICON_SIZE * 0.5
		local radius = ICON_SIZE * 0.5 + RING_PAD
		DrawRing(cx, cy, radius, 1, RING_WIDTH, COL_RING_BG)
		local p = morphing[unitID] or 0
		if p > 0.01 then
			DrawRing(cx, cy, radius, p, RING_WIDTH, COL_RING)
		end
	end

	rects[unitID] = { x1, y1, x2, y2, affordable and not inMorph, yieldH }
	rectList[#rectList + 1] = unitID
end

local function DrawLabels()
	font:Begin()
	for i = 1, #rectList do
		local unitID = rectList[i]
		local r = rects[unitID]
		local e = mexes[unitID]
		if r and e then
			local active = r[5] or e.morphing
			local tx = r[1] + PAD + ICON_SIZE + PAD * 2
			-- Two lines stacked and centred on the button's mid-height:
			-- caption on top, cost / progress below.
			local cy = r[2] + (r[6] or 0) + BTN_H * 0.5
			local total = CAPTION_SIZE + LINE_GAP + COST_SIZE
			local capY  = cy + total * 0.5 - CAPTION_SIZE * 0.5
			local costY = cy - total * 0.5 + COST_SIZE * 0.5

			-- font:Print ignores gl.Color; the text colour must be set per call.
			local cc = active and COL_CAPTION or COL_CAPTION_GREY
			font:SetTextColor(cc[1], cc[2], cc[3], cc[4])
			if e.locked and not e.morphing then
				font:SetTextColor(COL_YIELD_BAD[1], COL_YIELD_BAD[2], COL_YIELD_BAD[3], 0.85)
			end
			font:Print(e.morphing and "UPGRADING" or e.locked
			           or (e.queued and ("QUEUED #" .. e.queued)) or "UPGRADE", tx, capY, CAPTION_SIZE, "vo")

			local c = active and COL_RP or COL_RP_GREY
			font:SetTextColor(c[1], c[2], c[3], c[4])
			if e.morphing then
				font:Print(strFormat("%d%%", mathFloor((morphing[unitID] or 0) * 100 + 0.5)), tx, costY, COST_SIZE, "vo")
			elseif e.rp > 0 then
				font:Print(strFormat("%d RP", e.rp), tx, costY, COST_SIZE, "vo")
			else
				font:Print("free", tx, costY, COST_SIZE, "vo")
			end

			if e.yieldText and (r[6] or 0) > 0 then
				local yc = e.yieldColor
				local alpha = active and yc[4] or yc[4] * 0.6
				font:SetTextColor(yc[1], yc[2], yc[3], alpha)
				font:Print(e.yieldText, (r[1] + r[3]) * 0.5, r[2] + r[6] * 0.5 + 1, YIELD_SIZE, "cvo")
			end
		end
	end
	font:End()
end

function widget:DrawScreen()
	if not BindSG() then return end
	if isSpec or camTooHigh or #mexList == 0 or ModalOpen() then
		for i = #rectList, 1, -1 do rectList[i] = nil end
		for k in pairs(rects) do rects[k] = nil end
		return
	end

	for i = #rectList, 1, -1 do rectList[i] = nil end
	for k in pairs(rects) do rects[k] = nil end

	for i = 1, #mexList do
		local unitID = mexList[i]
		local e = mexes[unitID]
		if e and not e.hidden then
			local ux, uy, uz = spGetUnitPosition(unitID)
			if ux then
				local sx, sy, sz = spWorldToScreenCoords(ux, uy + e.lift, uz)
				-- Stack above the healthbar rows when the unit has any: the bar
				-- is world-sized and the button is pixel-sized, so neither a
				-- fixed world nor a fixed pixel lift keeps them apart at every
				-- zoom. Taking the higher of the two anchors does.
				local hb = WG.healthbars
				if hb and hb.getBarTopScreenPos then
					local _, barTop = hb.getBarTopScreenPos(unitID)
					if barTop and barTop + BAR_STACK_GAP > sy then
						sy = barTop + BAR_STACK_GAP
					end
				end
				-- sz > 1 means the point is behind the camera plane.
				if sz and sz <= 1 and sx > -BTN_W_YIELD and sx < vsx + BTN_W_YIELD
				   and sy > -(BTN_H + YIELD_H) and sy < vsy + BTN_H then
					DrawButton(unitID, e, sx, sy, e.rp <= rpBalance and not e.locked, unitID == hoverID)
				end
			end
		end
	end

	if #rectList > 0 then
		DrawLabels()
	end
	SG.Flush()
end

--------------------------------------------------------------------------------
-- Input
--------------------------------------------------------------------------------

function widget:IsAbove(mx, my)
	local id = HitTest(mx, my)
	hoverID = id
	return id ~= nil
end

function widget:GetTooltip(mx, my)
	local id = HitTest(mx, my)
	local e = id and mexes[id]
	if e then return e.tooltip end
	return nil
end

function widget:MousePress(mx, my, button)
	local id, r = HitTest(mx, my)
	if not id then return false end
	if button ~= 1 then return true end        -- swallow right/middle over a button

	local alt, ctrl, meta, shift = spGetModKeyState()
	if ctrl then
		IssueUpgradeAll()
	elseif shift then
		IssueUpgrade(id, true)                  -- queue, waits for RP in the gadget
	elseif r[5] then
		IssueUpgrade(id, false)
	end
	-- Always consume: a greyed button must not fall through and deselect units.
	return true
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

-- /techbtn: dumps every gate a unit passes through on its way to the screen.
-- Kept as a permanent diagnostic.
local function DebugDump()
	local cx, cy, cz = spGetCameraPosition()
	local ground = spGetGroundHeight(cx, cz) or 0
	spEcho(strFormat("[TechBtn] SG=%s font=%s team=%d spec=%s rp=%s camH=%.0f cull=%s list=%d rects=%d",
		tostring(WG.StaticGUI ~= nil), tostring(font ~= nil), myTeamID, tostring(isSpec),
		tostring(rpBalance), cy - ground, tostring(camTooHigh), #mexList, #rectList))
	local visible = spGetVisibleUnits(myTeamID, nil, false) or {}
	spEcho("[TechBtn] visible own units: " .. #visible)
	local shown = 0
	for i = 1, #visible do
		local unitID = visible[i]
		local unitDefID = spGetUnitDefID(unitID)
		local info = unitDefID and GetDefInfo(unitDefID)
		if info and info.isMex and shown < 6 then
			shown = shown + 1
			local descs = spGetUnitCmdDescs(unitID) or {}
			local ids = {}
			local morphLine = "none"
			for j = 1, #descs do
				local d = descs[j]
				ids[#ids + 1] = tostring(d.id)
				if d.id and d.id >= CMD_MORPH_FIRST and d.id <= CMD_MORPH_LAST then
					morphLine = strFormat("id=%d disabled=%s tex=%s tip=%s", d.id,
						tostring(d.disabled), tostring(d.texture),
						tostring(d.tooltip and d.tooltip:gsub("\n", " | ") or nil))
				end
			end
			local e = mexes[unitID]
			spEcho(strFormat("[TechBtn] unit %d def=%s beingBuilt=%s cmds=[%s] morph: %s entry=%s",
				unitID, UnitDefs[unitDefID].name, tostring(spGetUnitIsBeingBuilt(unitID)),
				table.concat(ids, ","), morphLine,
				e and strFormat("cmd=%d rp=%d tex=%s hidden=%s", e.cmdID, e.rp, tostring(e.tex), tostring(e.hidden)) or "nil"))
			local ux, uy, uz = spGetUnitPosition(unitID)
			if ux then
				local sx, sy, sz = spWorldToScreenCoords(ux, uy + info.lift, uz)
				spEcho(strFormat("[TechBtn]   screen %.0f,%.0f z=%.3f (view %dx%d)", sx or -1, sy or -1, sz or -1, vsx, vsy))
			end
		end
	end
	if shown == 0 then
		spEcho("[TechBtn] no eligible unit found among own units (metal_extractor / iscommander / func=tech / upgrade_button)")
	end
	return true
end


local function RefreshTeam()
	myTeamID = spGetMyTeamID()
	isSpec = spGetSpectatingState()
	lastRescan = -1
end


function widget:PlayerChanged(playerID)
	RefreshTeam()
end

function widget:UnitDestroyed(unitID)
	morphing[unitID] = nil
	Forget(unitID)
end

function widget:UnitTaken(unitID, unitDefID, oldTeam, newTeam)
	if oldTeam == myTeamID then Forget(unitID) end
end

function widget:UnitGiven(unitID, unitDefID, newTeam, oldTeam)
	if oldTeam == myTeamID then Forget(unitID) end
	lastRescan = -1
end

-- Script.LuaUI globals from unit_morph.lua's unsynced half. MorphUpdate must
-- exist for the gadget to consider LuaUI a listener at all (it gates
-- MorphStart/MorphStop/MorphFinished on `useLuaUI`).
local function OnMorphStart(unitID, morphDef)
	morphing[unitID] = 0
	local e = mexes[unitID]
	if e then e.hidden = false; e.morphing = true end
	lastRescan = -1
end

local function OnMorphStop(unitID)
	morphing[unitID] = nil
	lastRescan = -1                             -- cmdDesc re-enabled; rescan restores the button
end

local function OnMorphFinished(oldID, newID)
	morphing[oldID] = nil
	Forget(oldID)
	lastRescan = -1                             -- pick up newID's next tier promptly
end

-- Per-frame progress feed. Also the only signal after a widget reload
-- mid-morph, so it (re)populates `morphing` on its own.
local function OnMorphUpdate(morphTable)
	for unitID, data in pairs(morphTable) do
		morphing[unitID] = data.progress or 0
		local e = mexes[unitID]
		if e and not e.morphing then e.morphing = true; e.hidden = false end
	end
	for unitID in pairs(morphing) do
		if not morphTable[unitID] then
			morphing[unitID] = nil
			lastRescan = -1
		end
	end
end

-- The morph gadget only calls a LuaUI global if it exists, and only one
-- widget can own each name. gui_healthbars_gl4 owns them (it draws morph
-- progress in the bar) and relays every event through
-- WG.healthbars.addMorphListener. Subscribe there when it exists; fall back
-- to owning the globals ourselves if it doesn't (healthbars disabled).
local morphSource = nil          -- "relay" | "globals" | nil
local SubscribeMorphEvents

local MORPH_HANDLERS = {
	MorphStart    = function(...) return OnMorphStart(...) end,
	MorphStop     = function(...) return OnMorphStop(...) end,
	MorphFinished = function(...) return OnMorphFinished(...) end,
	MorphUpdate   = function(...) return OnMorphUpdate(...) end,
}

SubscribeMorphEvents = function()
	if morphSource then return true end
	local hb = WG.healthbars
	if hb and hb.addMorphListener then
		hb.addMorphListener("TechUpgradeButton", MORPH_HANDLERS)
		morphSource = "relay"
		return true
	end
	local ok = widgetHandler:RegisterGlobal("MorphUpdate", MORPH_HANDLERS.MorphUpdate)
	if ok then
		widgetHandler:RegisterGlobal("MorphStart",    MORPH_HANDLERS.MorphStart)
		widgetHandler:RegisterGlobal("MorphStop",     MORPH_HANDLERS.MorphStop)
		widgetHandler:RegisterGlobal("MorphFinished", MORPH_HANDLERS.MorphFinished)
		morphSource = "globals"
		return true
	end
	return false   -- globals taken and relay not up yet: retry from Update
end

local function UnsubscribeMorphEvents()
	if morphSource == "relay" then
		local hb = WG.healthbars
		if hb and hb.removeMorphListener then hb.removeMorphListener("TechUpgradeButton") end
	elseif morphSource == "globals" then
		widgetHandler:DeregisterGlobal("MorphStart")
		widgetHandler:DeregisterGlobal("MorphStop")
		widgetHandler:DeregisterGlobal("MorphFinished")
		widgetHandler:DeregisterGlobal("MorphUpdate")
	end
	morphSource = nil
end

function widget:Update()
	local frame = spGetGameFrame()
	if not morphSource and frame % 30 == 0 then
		SubscribeMorphEvents()
	end
	if frame - lastRescan >= RESCAN_FRAMES or lastRescan < 0 then
		lastRescan = frame
		Rescan()
	end
end

function widget:Initialize()
	vsx, vsy = spGetViewGeometry()
	ApplyScale(ComputeScale(vsy))
	RefreshTeam()
	SubscribeMorphEvents()
	if widgetHandler.AddAction then
		widgetHandler:AddAction("techbtn", function() DebugDump() return true end, nil, "t")
	end

	-- Lets other world-anchored widgets (gui_world_labels.lua) stack above the
	-- button instead of colliding with it. Rects are rebuilt every DrawScreen;
	-- a reader running earlier in the frame sees last frame's rect, which is
	-- indistinguishable on screen.
	WG.TechUpgradeButton = {
		getRect = function(unitID) return rects[unitID] end,   -- {x1,y1,x2,y2,affordable} or nil
	}
end

function widget:ViewResize(nx, ny)
	vsx, vsy = nx, ny
	ApplyScale(ComputeScale(vsy))
end


function widget:Shutdown()
	if widgetHandler.RemoveAction then
		widgetHandler:RemoveAction("techbtn")
	end
	UnsubscribeMorphEvents()
	if font and SG then
		SG.DeleteFont(font)
	end
	WG.TechUpgradeButton = nil
end

--------------------------------------------------------------------------------
-- Test hook. Exposes internals when loaded outside the engine (no widgetHandler).
--------------------------------------------------------------------------------

if not widgetHandler then
	return {
		Rescan          = Rescan,
		ScanUnit        = ScanUnit,
		ParseTooltipRP  = ParseTooltipRP,
		ResolveTexture  = ResolveTexture,
		HitTest         = HitTest,
		IssueUpgrade    = IssueUpgrade,
		IssueUpgradeAll = IssueUpgradeAll,
		Forget          = Forget,
		OnMorphStart    = OnMorphStart,
		OnMorphStop     = OnMorphStop,
		OnMorphFinished = OnMorphFinished,
		OnMorphUpdate   = OnMorphUpdate,
		DrawRing        = DrawRing,
		ComputeScale    = ComputeScale,
		ApplyScale      = ApplyScale,
		BindSG          = BindSG,
		sizes = function()
			return { BTN_W = BTN_W, BTN_H = BTN_H, ICON_SIZE = ICON_SIZE, PAD = PAD,
			         FONT_SIZE = FONT_SIZE, CAPTION_SIZE = CAPTION_SIZE, COST_SIZE = COST_SIZE,
			         BORDER = BORDER, RING_WIDTH = RING_WIDTH, BAR_STACK_GAP = BAR_STACK_GAP,
			         uiScale = uiScale, fontAtlas = fontAtlas, font = font }
		end,
		state = function()
			return { mexes = mexes, mexList = mexList, rects = rects, rectList = rectList,
			         rpBalance = rpBalance, camTooHigh = camTooHigh, morphing = morphing }
		end,
		setRects = function(id, r)
			rects[id] = r
			rectList[#rectList + 1] = id
		end,
		setRP = function(v) rpBalance = v end,
	}
end
