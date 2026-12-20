function widget:GetInfo()
	return {
		name    = "Carpet Bomb",
		desc    = "Drag a line with the Carpet Bomb command: bombers lay their whole load along it. Several bombers fly side by side.",
		author  = "Claude",
		date    = "2026-12-20",
		license = "GNU GPL, v2 or later",
		layer   = -10, -- before other widgets that take the left mouse button
		enabled = true,
	}
end

--------------------------------------------------------------------------------
-- Goes with LuaRules/Gadgets/unit_lua_bombs.lua. While Carpet Bomb is the active command, press the left
-- mouse button where the bombs should start, drag, and let go where they should end. A click without a
-- drag bombs across that point. With several bombers selected, each gets its own line next to the others.
--------------------------------------------------------------------------------

VFS.Include("LuaRules/Configs/customcmds.h.lua")

local MIN_DRAG = 30       -- elmos; shorter than this is a click on a point
local LANE_SPACING = 0.6  -- gap between side-by-side bombers, in bomb blast diameters

local sqrt, min, max, floor = math.sqrt, math.min, math.max, math.floor

local spGetActiveCommand  = Spring.GetActiveCommand
local spTraceScreenRay    = Spring.TraceScreenRay
local spGetGroundHeight   = Spring.GetGroundHeight
local spGetSelectedUnits  = Spring.GetSelectedUnits
local spGetUnitDefID      = Spring.GetUnitDefID
local spGetUnitPosition   = Spring.GetUnitPosition
local spGiveOrderToUnit   = Spring.GiveOrderToUnit

local bomberDefs = {} -- unitDefID = {count, spacing, maxLine, aoe}; same rules as the gadget
for unitDefID, ud in pairs(UnitDefs) do
	if ud.canFly then
		for _, w in ipairs(ud.weapons or {}) do
			local wd = WeaponDefs[w.weaponDef]
			local cp = wd and wd.customParams
			if cp and cp.luabomb then
				local aoe = wd.damageAreaOfEffect or 100
				local count = max(1, floor(tonumber(cp.luabomb_count) or wd.salvoSize or 1))
				bomberDefs[unitDefID] = {
					count   = count,
					spacing = tonumber(cp.luabomb_spacing) or aoe * 0.15,
					maxLine = tonumber(cp.luabomb_maxline) or count * aoe * 0.6,
					aoe     = aoe,
				}
				break
			end
		end
	end
end

local dragStart, dragEnd -- {x, y, z} while the button is held
local queuing = false    -- a line was ordered with shift held: the command stays picked until shift is let go

local function SelectedBombers()
	local list = {}
	for _, unitID in ipairs(spGetSelectedUnits()) do
		local def = bomberDefs[spGetUnitDefID(unitID)]
		if def then
			list[#list + 1] = {unitID = unitID, def = def}
		end
	end
	return list
end

-- One line per bomber: {unitID, def, x1, z1, x2, z2}, or {unitID, def, x1, z1} for a click on a point.
-- The lines lie side by side, and each bomber gets the one on its own side so their paths don't cross.
local function PlanLines(list, sx, sz, ex, ez)
	local dx, dz = ex - sx, ez - sz
	local len = sqrt(dx * dx + dz * dz)
	local plan = {}
	if len < MIN_DRAG then
		for i, b in ipairs(list) do
			plan[i] = {unitID = b.unitID, def = b.def, x1 = sx, z1 = sz}
		end
		return plan
	end
	dx, dz = dx / len, dz / len
	local px, pz = dz, -dx -- sideways
	for _, b in ipairs(list) do
		local x, _, z = spGetUnitPosition(b.unitID)
		b.side = x and ((x - sx) * px + (z - sz) * pz) or 0
	end
	table.sort(list, function(a, b) return a.side < b.side end)
	local n = #list
	for i, b in ipairs(list) do
		local off = (i - (n + 1) / 2) * b.def.aoe * LANE_SPACING
		local l = min(len, b.def.maxLine)
		local x1, z1 = sx + px * off, sz + pz * off
		plan[i] = {unitID = b.unitID, def = b.def, x1 = x1, z1 = z1, x2 = x1 + dx * l, z2 = z1 + dz * l}
	end
	return plan
end

local function IssueOrders(sx, sz, ex, ez, shift)
	local plan = PlanLines(SelectedBombers(), sx, sz, ex, ez)
	local opts = shift and CMD.OPT_SHIFT or 0
	for _, p in ipairs(plan) do
		local y1 = spGetGroundHeight(p.x1, p.z1) or 0
		if p.x2 then
			spGiveOrderToUnit(p.unitID, CMD_CARPET_BOMB, {p.x1, y1, p.z1, p.x2, spGetGroundHeight(p.x2, p.z2) or 0, p.z2}, opts)
		else
			spGiveOrderToUnit(p.unitID, CMD_CARPET_BOMB, {p.x1, y1, p.z1}, opts)
		end
	end
	return #plan
end
WG.CarpetBomb = {IssueOrders = IssueOrders, widget = widget} -- so it can be driven from elsewhere (tests, other widgets)

--------------------------------------------------------------------------------
-- Mouse
--------------------------------------------------------------------------------

local function GroundAt(mx, my)
	local _, pos = spTraceScreenRay(mx, my, true)
	return pos
end

function widget:MousePress(mx, my, button)
	local _, cmdID = spGetActiveCommand()
	if cmdID ~= CMD_CARPET_BOMB then
		return false
	end
	if button ~= 1 then
		dragStart, dragEnd = nil, nil
		return false -- the right button cancels the command as usual
	end
	if Spring.IsAboveMiniMap(mx, my) then
		return false -- a minimap click gives a point order
	end
	local pos = GroundAt(mx, my)
	if not pos then
		return false
	end
	dragStart, dragEnd = pos, pos
	return true
end

function widget:MouseMove(mx, my, dx, dy, button)
	if dragStart then
		dragEnd = GroundAt(mx, my) or dragEnd
	end
end

function widget:MouseRelease(mx, my, button)
	if not dragStart then
		return false
	end
	dragEnd = GroundAt(mx, my) or dragEnd
	local _, _, _, shift = Spring.GetModKeyState()
	IssueOrders(dragStart[1], dragStart[3], dragEnd[1], dragEnd[3], shift)
	dragStart, dragEnd = nil, nil
	if shift then
		queuing = true
	else
		Spring.SetActiveCommand(0)
	end
	return true
end

-- Letting go of shift after queuing lines puts the command away, like the engine does for its own commands.
-- Otherwise the next click would give one more carpet order without shift and wipe the queue.
function widget:Update()
	if not queuing or dragStart then
		return
	end
	local _, cmdID = spGetActiveCommand()
	if cmdID ~= CMD_CARPET_BOMB then
		queuing = false
	elseif not select(4, Spring.GetModKeyState()) then
		queuing = false
		Spring.SetActiveCommand(0)
	end
end

--------------------------------------------------------------------------------
-- Drawing: the line being dragged, and the carpet lines already ordered for the selected bombers
--------------------------------------------------------------------------------

local queued = {}       -- lines from the selected bombers' order queues
local queuedFrame = -100

local function DrawLine(x1, z1, x2, z2, def, alpha)
	local y1, y2 = spGetGroundHeight(x1, z1) or 0, spGetGroundHeight(x2, z2) or 0
	gl.Color(1, 0.25, 0.1, alpha)
	gl.LineWidth(2)
	gl.BeginEnd(GL.LINES, function()
		gl.Vertex(x1, y1 + 5, z1)
		gl.Vertex(x2, y2 + 5, z2)
	end)
	if def then
		gl.LineWidth(1)
		gl.Color(1, 0.5, 0.1, alpha * 0.6)
		local n = def.count
		for i = 0, n - 1 do
			local f = (n > 1) and (i / (n - 1)) or 0.5
			local x, z = x1 + (x2 - x1) * f, z1 + (z2 - z1) * f
			gl.DrawGroundCircle(x, spGetGroundHeight(x, z) or 0, z, def.aoe * 0.5, 16)
		end
	end
end

local function UpdateQueued()
	queued = {}
	for _, b in ipairs(SelectedBombers()) do
		local cmds = Spring.GetUnitCommands(b.unitID, 12) or {}
		for _, c in ipairs(cmds) do
			if c.id == CMD_CARPET_BOMB and c.params[6] then
				local p = c.params
				local dx, dz = p[4] - p[1], p[6] - p[3]
				local len = sqrt(dx * dx + dz * dz)
				local l = (len > 0) and min(len, b.def.maxLine) / len or 0
				queued[#queued + 1] = {p[1], p[3], p[1] + dx * l, p[3] + dz * l}
			end
		end
		if #queued > 40 then break end
	end
end

function widget:DrawWorldPreUnit()
	local frame = Spring.GetGameFrame()
	if frame - queuedFrame >= 10 or frame < queuedFrame then
		queuedFrame = frame
		UpdateQueued()
	end
	if not dragStart and #queued == 0 then
		return
	end
	for _, q in ipairs(queued) do
		DrawLine(q[1], q[2], q[3], q[4], nil, 0.5)
	end
	if dragStart then
		local plan = PlanLines(SelectedBombers(), dragStart[1], dragStart[3], dragEnd[1], dragEnd[3])
		for _, p in ipairs(plan) do
			if p.x2 then
				DrawLine(p.x1, p.z1, p.x2, p.z2, p.def, 0.9)
			end
		end
	end
	gl.LineWidth(1)
	gl.Color(1, 1, 1, 1)
end

function widget:SelectionChanged()
	queuedFrame = -100
end

function widget:Initialize()
	if not next(bomberDefs) then
		widgetHandler:RemoveWidget(self)
		return
	end
	-- how the order shows in a unit's queue: like an attack
	Spring.SetCustomCommandDrawData(CMD_CARPET_BOMB, CMD.ATTACK, {1, 0.25, 0.1, 0.7}, false)
end

function widget:Shutdown()
	WG.CarpetBomb = nil
end
