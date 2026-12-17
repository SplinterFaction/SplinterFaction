function gadget:GetInfo()
	return {
		name    = "Crashing Aircraft",
		desc    = "Aircraft that are shot down fall to the ground and leave their wreck where they hit",
		author  = "",
		date    = "2026-12-17",
		license = "Public domain",
		layer   = 1000,     -- after every other gadget that changes damage
		enabled = true
	}
end

if not gadgetHandler:IsSyncedCode() then return end

local MIN_HEIGHT = 25        -- lower than this above the ground: just blow up
local MAX_FRAMES = 30 * 12   -- never fall longer than this

local spGetGroundHeight = Spring.GetGroundHeight
local spGetUnitPosition = Spring.GetUnitPosition
local spGetUnitHealth   = Spring.GetUnitHealth

local canCrash = {}
local radius   = {}
local gravity  = {}          -- elmos per frame per frame, large aircraft fall a little slower
local MoveCtrl = Spring.MoveCtrl
local mapX, mapZ = Game.mapSizeX, Game.mapSizeZ
for unitDefID, ud in pairs(UnitDefs) do
	if ud.canFly and (ud.corpse or "") ~= "" and not (ud.customParams and ud.customParams.nocrash) then
		canCrash[unitDefID] = true
		radius[unitDefID]   = math.min(ud.radius or 20, 40)
		gravity[unitDefID]  = 0.15 - 0.07 * math.min((ud.radius or 20) / 100, 1)
	end
end

local falling = {}   -- unitID -> { def, attacker, last frame }

-- returns true if the unit is now falling (or already was), false if it should die the normal way
local function StartCrash(unitID, attackerID)
	if falling[unitID] then return true end
	local unitDefID = Spring.GetUnitDefID(unitID)
	if not canCrash[unitDefID] or Spring.GetUnitIsDead(unitID) or Spring.GetUnitIsBeingBuilt(unitID) or Spring.GetUnitTransporter(unitID) then return false end
	local x, y, z = spGetUnitPosition(unitID)
	if y - math.max(0, spGetGroundHeight(x, z)) < MIN_HEIGHT + radius[unitDefID] then return false end

	local vx, vy, vz = Spring.GetUnitVelocity(unitID)
	local pitch, yaw, roll = Spring.GetUnitRotation(unitID)
	falling[unitID] = { attacker = attackerID, stop = Spring.GetGameFrame() + MAX_FRAMES, g = gravity[unitDefID], vx = vx, vy = math.min(vy, 1), vz = vz }
	Spring.SetUnitHealth(unitID, 1)                 -- the unit script smokes the more, the less health is left
	Spring.SetUnitNeutral(unitID, true)             -- nobody should waste shots on it
	Spring.SetUnitNoSelect(unitID, true)
	Spring.SetUnitNoMinimap(unitID, true)
	Spring.SetUnitSensorRadius(unitID, "los", 0)
	Spring.SetUnitSensorRadius(unitID, "airLos", 0)
	Spring.SetUnitSensorRadius(unitID, "radar", 0)
	for weaponNum = 1, #UnitDefs[unitDefID].weapons do
		Spring.SetUnitWeaponState(unitID, weaponNum, { reloadState = Spring.GetGameFrame() + 30 * 60, range = 0 })
	end
	Spring.SetUnitCrashing(unitID, true)            -- for the engine: no more damage, not a target any more
	-- the fall itself is done here: the engine's own crash leaves hovering aircraft in the air and lets planes glide on for a long time
	MoveCtrl.Enable(unitID)
	MoveCtrl.SetRotation(unitID, pitch, yaw, roll)
	local side = math.random() < 0.5 and -1 or 1
	MoveCtrl.SetRotationVelocity(unitID, 0.006 + 0.006 * math.random(), side * 0.015 * math.random(), side * (0.02 + 0.03 * math.random()))
	return true
end

GG.CrashAircraft = StartCrash

function gadget:Shutdown() GG.CrashAircraft = nil end

function gadget:UnitPreDamaged(unitID, unitDefID, unitTeam, damage, paralyzer, weaponDefID, projectileID, attackerID)
	if falling[unitID] then return 0, 0 end
	if paralyzer or not canCrash[unitDefID] then return end
	local health = spGetUnitHealth(unitID)
	if health and damage >= health and StartCrash(unitID, attackerID) then return 0, 0 end
end

function gadget:AllowCommand(unitID)
	return not falling[unitID]
end

function gadget:GameFrame(n)
	for unitID, f in pairs(falling) do
		local x, y, z = spGetUnitPosition(unitID)
		if not x then
			falling[unitID] = nil
		else
			f.vy = f.vy - f.g
			if x + f.vx < 8 or x + f.vx > mapX - 8 then f.vx = 0 end   -- the wreck has to lie on the map
			if z + f.vz < 8 or z + f.vz > mapZ - 8 then f.vz = 0 end
			f.vx, f.vz = f.vx * 0.985, f.vz * 0.985
			MoveCtrl.SetVelocity(unitID, f.vx, f.vy, f.vz)
			if n > f.stop or y + f.vy < math.max(0, spGetGroundHeight(x, z)) + 6 then
				falling[unitID] = nil
				MoveCtrl.SetVelocity(unitID, 0, 0, 0)
				MoveCtrl.SetPosition(unitID, x, math.max(0, spGetGroundHeight(x, z)), z)   -- the wreck lies exactly where it hit
				local killer = f.attacker and Spring.ValidUnitID(f.attacker) and f.attacker
				if killer then Spring.DestroyUnit(unitID, false, false, killer) else Spring.DestroyUnit(unitID, false, false) end
			end
		end
	end
end

function gadget:UnitDestroyed(unitID)
	falling[unitID] = nil
end
