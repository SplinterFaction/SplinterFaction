function widget:GetInfo()
	return {
		name    = "Transport Slots",
		desc    = "Shows what a transport is carrying as a row of squares under its health bar, and its loading radius when selected",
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
--  The row is shown for a transport that is carrying something, or that is
--  selected. What is aboard comes from the unit rules param "transport_cargo",
--  which the gadget publishes to allies only: an enemy transport has no row.
--
--------------------------------------------------------------------------------

local TUNE = {
	square       = 11,    -- px, at 1080p
	gap          = 2,     -- px between slots
	below        = 3,     -- px under the health bar
	maxCamHeight = 4200,  -- no rows when the camera is higher than this above the ground
	rescanFrames = 6,     -- how often the list of transports on screen is rebuilt
	ringColor    = {1, 1, 1, 0.22},
}

local COL_FULL    = {0.96, 0.97, 1.00, 0.95}
local COL_EMPTY   = {0.05, 0.06, 0.08, 0.55}
local COL_OUTLINE = {0.80, 0.84, 0.90, 0.55}
local COL_SHADOW  = {0.00, 0.00, 0.00, 0.70}

local spGetVisibleUnits     = Spring.GetVisibleUnits
local spGetUnitDefID        = Spring.GetUnitDefID
local spGetUnitRulesParam   = Spring.GetUnitRulesParam
local spGetUnitPosition     = Spring.GetUnitPosition
local spWorldToScreenCoords = Spring.WorldToScreenCoords
local spIsUnitSelected      = Spring.IsUnitSelected
local spGetCameraPosition   = Spring.GetCameraPosition
local spGetGroundHeight     = Spring.GetGroundHeight
local spGetSelectedUnits    = Spring.GetSelectedUnits

local floor, max = math.floor, math.max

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
			height = ud.height or 30,
		}
	end
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

local SG
local vsx, vsy = Spring.GetViewGeometry()
local scale = 1
local shown = {}     -- array of { unitID, def, costs = {..} }
local lastScan = -100
local tooHigh = false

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
	local cx, cy, cz = spGetCameraPosition()
	tooHigh = (cy - (spGetGroundHeight(cx, cz) or 0)) > TUNE.maxCamHeight
	local n = 0
	if not tooHigh then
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

local function DrawRow(e)
	local unitID, def = e.unitID, e.def
	local sx, sy, sz
	local hb = WG.healthbars
	if hb and hb.getBarBottomScreenPos then
		sx, sy, sz = hb.getBarBottomScreenPos(unitID)
	end
	if not sx then
		local x, y, z = spGetUnitPosition(unitID)
		if not x then return end
		sx, sy, sz = spWorldToScreenCoords(x, y + def.height + 20, z)
	end
	if (sz and sz > 1) or sx < -100 or sx > vsx + 100 or sy < -100 or sy > vsy + 100 then
		return
	end

	local sq  = max(4, floor(TUNE.square * scale + 0.5))
	local gap = max(1, floor(TUNE.gap * scale + 0.5))
	local width = def.slots * sq + (def.slots - 1) * gap
	local x = floor(sx - width * 0.5)
	local y2 = floor(sy - TUNE.below * scale)
	local y1 = y2 - sq

	local slot = 0
	local function Advance(count, filled)
		local x1 = x + slot * (sq + gap)
		local x2 = x1 + count * sq + (count - 1) * gap
		SG.RoundedRect(x1 - 1, y1 - 1, x2 + 1, y2 + 1, 1, COL_SHADOW)
		if filled then
			SG.RoundedRect(x1, y1, x2, y2, 1, COL_FULL)
		else
			SG.RoundedRect(x1, y1, x2, y2, 1, COL_EMPTY)
			SG.RoundedOutline(x1, y1, x2, y2, 1, COL_OUTLINE, 1)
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
	scale = max(0.75, vsy / 1080)
end

function widget:Initialize()
	widget:ViewResize(Spring.GetViewGeometry())
	WG.transportSlots = {tune = TUNE}
end

function widget:Shutdown()
	WG.transportSlots = nil
end
