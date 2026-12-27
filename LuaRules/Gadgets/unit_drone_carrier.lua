function gadget:GetInfo()
	return {
		name      = "Drone Carrier",
		desc      = "Carriers hold a complement of drones that launch at enemies in range, come back to dock, and are rebuilt for free on a timer",
		author    = "Claude",
		date      = "2026-12-27",
		license   = "GNU GPL, v2 or later",
		layer     = 0,
		enabled   = true,
	}
end

if not gadgetHandler:IsSyncedCode() then
	return false
end

--------------------------------------------------------------------------------
-- A carrier is any unit whose unitDef has these customParams (all numbers live in the unit file):
--   drone_unit     unit name of its drones
--   drone_count    how many it holds                                   (default 8)
--   drone_range    enemies this close to the carrier are attacked      (default 900)
--   drone_rebuild  seconds to rebuild ONE lost drone, one at a time    (default 30)
--   drone_leash    drones farther than this from the carrier come back (default 1.4 x drone_range)
-- The model has empty pieces pad1, pad2 ... where docked drones sit; with fewer pads than drones the
-- pads are shared.
--
-- A drone is an ordinary flying unit that is in no build list. The carrier's drones are created with it,
-- docked on the pads (held there by this gadget, neutral and immune to damage while docked). When an enemy the
-- team can see comes inside drone_range they launch and fight it; when nothing is left in range they fly
-- home and dock. A drone that dies is rebuilt on its pad after drone_rebuild seconds, at no cost. Drones
-- cannot be selected or ordered, and they die with their carrier.
--
-- Orders go to the carrier. It carries a weapon that never fires (its range is drone_range), which gives it
-- the Attack order and the fire state button:
--   Attack a unit    the whole wing attacks that unit and nothing else, for as long as the order stands
--   Attack ground    the wing fights at that spot
--   Hold Fire        the drones stay docked unless the carrier is given an Attack order
-- The rebuild timer is published in the carrier's rules params drone_build_start and drone_build_end
-- (game frames, both 0 when nothing is being rebuilt); gui_healthbars_gl4.lua draws the bar from them.
--------------------------------------------------------------------------------

local CFG = {
	thinkEvery  = 15,   -- frames between a carrier's decisions
	launchEvery = 6,    -- frames between two drones leaving the deck
	dockDist    = 70,   -- a returning drone this close to its pad docks
	quietTime   = 90,   -- frames without a target before the drones are called home
	reorder     = 60,   -- frames between fresh attack orders to drones in the air
}

local spGetUnitPosition     = Spring.GetUnitPosition
local spGetUnitNearestEnemy = Spring.GetUnitNearestEnemy
local spGiveOrderToUnit     = Spring.GiveOrderToUnit
local spValidUnitID         = Spring.ValidUnitID
local spGetUnitIsDead       = Spring.GetUnitIsDead
local spGetUnitPiecePosDir  = Spring.GetUnitPiecePosDir
local spGetUnitSeparation   = Spring.GetUnitSeparation
local CMD_FIGHT, CMD_MOVE, CMD_ATTACK, CMD_STOP = CMD.FIGHT, CMD.MOVE, CMD.ATTACK, CMD.STOP

local carrierDefs = {}   -- [unitDefID] = { drone = defID, count, range, rebuild (frames), leash }
for id, ud in pairs(UnitDefs) do
	local cp = ud.customParams
	if cp.drone_unit and UnitDefNames[cp.drone_unit] then
		local range = tonumber(cp.drone_range) or 900
		carrierDefs[id] = {
			drone   = UnitDefNames[cp.drone_unit].id,
			count   = tonumber(cp.drone_count) or 8,
			range   = range,
			rebuild = math.floor((tonumber(cp.drone_rebuild) or 30) * 30),
			leash   = tonumber(cp.drone_leash) or range * 1.4,
		}
	end
end

local carriers = {}   -- [carrierID] = { def, team, pads = {piece...}, slots = { [i] = { drone = unitID or nil, state = "docked"|"out"|"home" } }, nextBuild, quiet, lastLaunch, lastOrder }
local droneOf  = {}   -- [droneID] = { carrier = id, slot = i }
local alive    = false

-- start (frame given) or clear (nil) the rebuild timer, and publish it for the bar
local function SetBuild(carrierID, c, readyFrame)
	c.nextBuild = readyFrame
	Spring.SetUnitRulesParam(carrierID, "drone_build_start", readyFrame and Spring.GetGameFrame() or 0, { inlos = true })
	Spring.SetUnitRulesParam(carrierID, "drone_build_end", readyFrame or 0, { inlos = true })
end

local function Pads(unitID)
	local map, pads = Spring.GetUnitPieceMap(unitID), {}
	while map["pad" .. (#pads + 1)] do pads[#pads + 1] = map["pad" .. (#pads + 1)] end
	return pads
end

local function PadPos(c, carrierID, i)
	local piece = c.pads[(i - 1) % math.max(1, #c.pads) + 1]
	if piece then
		local x, y, z = spGetUnitPiecePosDir(carrierID, piece)
		if x then return x, y, z, piece end
	end
	local x, y, z = spGetUnitPosition(carrierID)
	return x, y + 20, z, nil
end

-- A docked drone is held on its pad by the gadget (see GameFrame) and is neutral, so nothing fires at it.
local function Dock(c, carrierID, i, droneID)
	spGiveOrderToUnit(droneID, CMD_STOP, {}, 0)
	Spring.MoveCtrl.Enable(droneID)
	Spring.SetUnitNeutral(droneID, true)
	c.slots[i].state = "docked"
end

local function Launch(c, i, droneID)
	Spring.MoveCtrl.Disable(droneID)
	Spring.SetUnitNeutral(droneID, false)
	c.slots[i].state = "out"
end

local function HoldDocked(carrierID, c)
	local heading = Spring.GetUnitHeading(carrierID)
	for i = 1, #c.slots do
		local s = c.slots[i]
		if s.state == "docked" and s.drone then
			local x, y, z = PadPos(c, carrierID, i)
			Spring.MoveCtrl.SetPosition(s.drone, x, y, z)
			Spring.MoveCtrl.SetHeading(s.drone, heading)
			Spring.MoveCtrl.SetVelocity(s.drone, 0, 0, 0)
		end
	end
end

local function MakeDrone(c, carrierID, i)
	local x, y, z = PadPos(c, carrierID, i)
	local droneID = Spring.CreateUnit(c.def.drone, x, y, z, 0, c.team)
	if not droneID then return end
	Spring.SetUnitNoSelect(droneID, true)
	Spring.SetUnitRulesParam(droneID, "drone_carrier", carrierID)
	c.slots[i].drone = droneID
	droneOf[droneID] = { carrier = carrierID, slot = i }
	Dock(c, carrierID, i, droneID)
end

local function AddCarrier(unitID, unitDefID, teamID)
	local def = carrierDefs[unitDefID]
	local c = { def = def, team = teamID, pads = Pads(unitID), slots = {}, quiet = 0, lastLaunch = 0, lastOrder = 0 }
	for i = 1, def.count do c.slots[i] = { state = "none" } end
	carriers[unitID] = c
	alive = true
	for i = 1, def.count do MakeDrone(c, unitID, i) end
end

function gadget:UnitFinished(unitID, unitDefID, teamID)
	if carrierDefs[unitDefID] and not carriers[unitID] then AddCarrier(unitID, unitDefID, teamID) end
end

function gadget:UnitGiven(unitID, unitDefID, newTeam)
	local c = carriers[unitID]
	if c then
		c.team = newTeam
		for i = 1, #c.slots do
			local d = c.slots[i].drone
			if d and spValidUnitID(d) then Spring.TransferUnit(d, newTeam, false) end
		end
	end
end

function gadget:UnitDestroyed(unitID, unitDefID)
	local c = carriers[unitID]
	if c then
		carriers[unitID] = nil
		for i = 1, #c.slots do
			local d = c.slots[i].drone
			if d then
				droneOf[d] = nil
				if spValidUnitID(d) and not spGetUnitIsDead(d) then Spring.DestroyUnit(d, true, false) end
			end
		end
		return
	end
	local info = droneOf[unitID]
	if info then
		droneOf[unitID] = nil
		local owner = carriers[info.carrier]
		if owner then
			owner.slots[info.slot].drone = nil
			owner.slots[info.slot].state = "none"
			if not owner.nextBuild then SetBuild(info.carrier, owner, Spring.GetGameFrame() + owner.def.rebuild) end
		end
	end
end

-- A docked drone cannot be hurt: to kill it, sink the carrier.
function gadget:UnitPreDamaged(unitID, unitDefID, unitTeam, damage)
	local info = droneOf[unitID]
	if info then
		local c = carriers[info.carrier]
		if c and c.slots[info.slot].state == "docked" then return 0, 0 end
	end
	return damage
end

-- Drones take no orders from players.
function gadget:AllowCommand(unitID, unitDefID, teamID, cmdID, cmdParams, cmdOptions, cmdTag, playerID, fromSynced, fromLua)
	if droneOf[unitID] and not fromLua and playerID and playerID >= 0 then return false end
	return true
end

-- nearest enemy the team can see that a drone can reach: not one under water
local function FindTarget(carrierID, c)
	local x, _, z = spGetUnitPosition(carrierID)
	local allyTeam = Spring.GetUnitAllyTeam(carrierID)
	local near = Spring.GetUnitsInCylinder(x, z, c.def.range)
	local best, bestD
	for i = 1, #near do
		local u = near[i]
		if Spring.GetUnitAllyTeam(u) ~= allyTeam and not Spring.GetUnitNeutral(u) and Spring.IsUnitInLos(u, allyTeam) then
			local ux, uy, uz = spGetUnitPosition(u)
			if uy > -10 then
				local d = (ux - x) ^ 2 + (uz - z) ^ 2
				if not bestD or d < bestD then best, bestD = u, d end
			end
		end
	end
	return best
end

-- What the player told the carrier to attack, if anything the drones can reach.
-- Returns unitID (attack that unit), or nil, x, y, z (fight at that spot).
local function OrderedTarget(carrierID, c)
	local cmdID, _, _, p1, p2, p3 = Spring.GetUnitCurrentCommand(carrierID)
	if cmdID ~= CMD_ATTACK or not p1 then return end
	local cx, _, cz = spGetUnitPosition(carrierID)
	if p3 then
		if (p1 - cx) ^ 2 + (p3 - cz) ^ 2 <= c.def.leash ^ 2 then return nil, p1, p2, p3 end
		return
	end
	if spValidUnitID(p1) and not spGetUnitIsDead(p1) then
		local _, uy = spGetUnitPosition(p1)
		if uy and uy > -10 and (spGetUnitSeparation(p1, carrierID, true) or 1e9) <= c.def.leash then return p1 end
	end
end

local function Think(carrierID, c, f)
	local def = c.def
	-- rebuild one lost drone at a time
	if c.nextBuild and f >= c.nextBuild then
		local made, more = false, false
		for i = 1, #c.slots do
			if c.slots[i].state == "none" then
				if not made then MakeDrone(c, carrierID, i); made = true else more = true end
			end
		end
		SetBuild(carrierID, c, more and (f + def.rebuild) or nil)
	end

	-- the player's Attack order comes first; without one the drones pick the nearest enemy, unless on Hold Fire
	local focus, gx, gy, gz = OrderedTarget(carrierID, c)
	local target = focus
	if not focus and not gx then
		local states = Spring.GetUnitStates(carrierID)
		if not states or states.firestate ~= 0 then target = FindTarget(carrierID, c) end
	end
	local engaged = target or gx
	if engaged then c.quiet = 0 else c.quiet = c.quiet + CFG.thinkEvery end

	local key = focus and ("u" .. focus) or (gx and ("g" .. gx .. "," .. gz)) or nil
	local changed = key ~= c.orderKey  -- a new order goes out to the drones at once
	c.orderKey = key
	local reorder = engaged and (changed or f - c.lastOrder >= CFG.reorder)
	if reorder then c.lastOrder = f end

	-- one order for every drone in the air: attack the chosen unit, or fight at a spot
	local function Send(d)
		if focus then
			spGiveOrderToUnit(d, CMD_ATTACK, { focus }, 0)
		elseif gx then
			spGiveOrderToUnit(d, CMD_FIGHT, { gx, gy, gz }, 0)
		else
			local tx, ty, tz = spGetUnitPosition(target)
			spGiveOrderToUnit(d, CMD_FIGHT, { tx, ty, tz }, 0)
		end
	end

	for i = 1, #c.slots do
		local s = c.slots[i]
		local d = s.drone
		if d and spValidUnitID(d) then
			if s.state == "docked" then
				if engaged and f - c.lastLaunch >= CFG.launchEvery then
					c.lastLaunch = f
					Launch(c, i, d)
					Send(d)
				end
			elseif s.state == "out" then
				local far = (spGetUnitSeparation(d, carrierID, true) or 0) > def.leash
				if c.quiet >= CFG.quietTime or far then
					s.state = "home"
				elseif reorder then
					Send(d)
				end
			end
			if s.state == "home" then
				if engaged and (spGetUnitSeparation(d, carrierID, true) or 0) < def.range then
					s.state = "out" -- something new turned up on the way back
					Send(d)
				else
					local px, py, pz = PadPos(c, carrierID, i)
					local dx, dy, dz = spGetUnitPosition(d)
					local dist2 = (dx - px) ^ 2 + (dz - pz) ^ 2
					if dist2 < CFG.dockDist ^ 2 then
						Dock(c, carrierID, i, d)
					else
						spGiveOrderToUnit(d, CMD_MOVE, { px, py, pz }, 0)
					end
				end
			end
		end
	end
end

function gadget:GameFrame(f)
	if not alive then return end
	local any = false
	for carrierID, c in pairs(carriers) do
		any = true
		if (f + carrierID) % CFG.thinkEvery == 0 then Think(carrierID, c, f) end
		HoldDocked(carrierID, c)
	end
	alive = any
end

function gadget:Initialize()
	for _, unitID in ipairs(Spring.GetAllUnits()) do
		local unitDefID = Spring.GetUnitDefID(unitID)
		local _, _, _, _, bp = Spring.GetUnitHealth(unitID)
		if carrierDefs[unitDefID] and bp and bp >= 1 then
			AddCarrier(unitID, unitDefID, Spring.GetUnitTeam(unitID))
		end
	end
end
