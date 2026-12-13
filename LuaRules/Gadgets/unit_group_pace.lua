function gadget:GetInfo()
	return {
		name    = "Group Pace",
		desc    = "Units ordered together with Ctrl held (move, fight, patrol, attack) keep to the pace of the slowest of them",
		author  = "SplinterFaction Team",
		date    = "2026-11-23",
		license = "GNU GPL, v2 or later",
		layer   = 0,
		enabled = true,
	}
end

--------------------------------------------------------------------------------
--
--  A player who holds Ctrl while ordering units to move, fight, patrol or
--  attack gets them all held to the top speed of the slowest one. It makes no
--  difference how the order was given: a plain right click, a drawn formation
--  (cmd_customformations2.lua) or a spread line (cmd_line_move_spread.lua) all
--  reach the units as orders with the Ctrl option set, and that is what is
--  read here. Units ordered by the same player at the same moment are one
--  group.
--
--  A unit gets its own speed back when it is given its next order that is not
--  queued, or has nothing left to do.
--
--  Fixed-wing aircraft are left out: they cannot fly at a tank's pace.
--
--------------------------------------------------------------------------------

if not gadgetHandler:IsSyncedCode() then
	return false
end

local MAX_UNITS = 500

-- the orders Ctrl sets the pace for
local PACED_CMD = {
	[CMD.MOVE]   = true,
	[CMD.FIGHT]  = true,
	[CMD.PATROL] = true,
	[CMD.ATTACK] = true,
}

local CMD_INSERT   = CMD.INSERT
local CMD_OPT_CTRL = CMD.OPT_CTRL

-- One player's orders for one group can arrive over more than one frame, so a
-- group is closed only once no order has been added to it for this long.
local GROUP_WAIT_FRAMES = 2

local spGetUnitDefID        = Spring.GetUnitDefID
local spValidUnitID         = Spring.ValidUnitID
local spGetUnitMoveTypeData = Spring.GetUnitMoveTypeData

local MoveCtrl = Spring.MoveCtrl

-- how each unit type's speed is set, or nil for those left alone
local setter = {}
for unitDefID, ud in pairs(UnitDefs) do
	if (ud.speed or 0) > 0 and not ud.isFactory then
		if ud.canFly then
			if ud.isHoveringAirUnit or ud.hoverAttack then
				setter[unitDefID] = MoveCtrl.SetGunshipMoveTypeData
			end
		else
			setter[unitDefID] = MoveCtrl.SetGroundMoveTypeData
		end
	end
end

local paced = {} -- unitID -> its own top speed, for the units being held back

local function SetSpeed(unitID, speed)
	local set = setter[spGetUnitDefID(unitID) or 0]
	if set then
		pcall(set, unitID, "maxWantedSpeed", speed)
	end
end

local function Release(unitID)
	local own = paced[unitID]
	if own then
		paced[unitID] = nil
		if spValidUnitID(unitID) then
			SetSpeed(unitID, own)
		end
	end
end

local forming = {} -- playerID -> { units = {unitID, ...}, has = {[unitID] = true}, frame = last order }
local formingCount = 0

local function SetPace(unitIDs)
	local units, slowest = {}, nil
	for i = 1, #unitIDs do
		local unitID = unitIDs[i]
		if spValidUnitID(unitID) then
			local own = paced[unitID]
			if not own then
				local data = spGetUnitMoveTypeData(unitID)
				own = data and data.maxSpeed
			end
			if own and own > 0 then
				units[#units + 1] = { unitID, own }
				if not slowest or own < slowest then
					slowest = own
				end
			end
		end
	end
	if #units < 2 then
		return
	end
	for i = 1, #units do
		local unitID, own = units[i][1], units[i][2]
		paced[unitID] = own
		SetSpeed(unitID, slowest)
	end
end

local function HasCtrl(coded)
	return coded and (coded % (2 * CMD_OPT_CTRL)) >= CMD_OPT_CTRL
end

function gadget:AllowCommand(unitID, unitDefID, teamID, cmdID, cmdParams, cmdOptions, cmdTag, playerID, fromSynced, fromLua)
	local wantPace
	if cmdID == CMD_INSERT then
		-- params: position in the queue, the order, its options, then its own params
		wantPace = PACED_CMD[cmdParams[2] or 0] and HasCtrl(cmdParams[3])
	else
		-- the next order that is not queued behind the others ends the old pace
		if paced[unitID] and not cmdOptions.shift then
			Release(unitID)
		end
		wantPace = PACED_CMD[cmdID] and cmdOptions.ctrl
	end

	-- only a player's own orders: the ones gadgets give come with fromLua set
	if wantPace and playerID and playerID >= 0 and not fromLua and setter[unitDefID] then
		local group = forming[playerID]
		if not group then
			group = { units = {}, has = {} }
			forming[playerID] = group
			formingCount = formingCount + 1
		end
		group.frame = Spring.GetGameFrame()
		if not group.has[unitID] and #group.units < MAX_UNITS then
			group.has[unitID] = true
			group.units[#group.units + 1] = unitID
		end
	end
	return true
end

function gadget:GameFrame(frame)
	if formingCount == 0 then
		return
	end
	for playerID, group in pairs(forming) do
		if frame >= group.frame + GROUP_WAIT_FRAMES then
			forming[playerID] = nil
			formingCount = formingCount - 1
			SetPace(group.units)
		end
	end
end

function gadget:UnitIdle(unitID)
	if paced[unitID] then
		Release(unitID)
	end
end

function gadget:UnitDestroyed(unitID)
	paced[unitID] = nil
end
