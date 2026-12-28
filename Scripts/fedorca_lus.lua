--------------------------------------------------------------------------------
-- Orca: a submarine that comes to the surface to fire its missiles.
--
-- Twice a second it looks for an enemy it could fire at (on land or afloat, in sight, in range),
-- or for an Attack order from the player on a unit or a spot in range.
-- If there is one it switches to a ship's movement class, which brings it to the surface, opens
-- the two hatches and only then lets the weapon fire. When nothing has been in range for
-- DIVE_AFTER seconds it closes up and switches back to its submarine class.
--
-- The engine puts the unit at its new depth in one step, a frame or two after the class changes.
-- So that the boat is seen to rise and sink, the model is moved the other way by the same
-- distance on that frame and then slid back over RISE_TIME (and slid down before the class
-- changes, to dive). The collision box is moved with the model, so that the boat is hit where it
-- is seen.
--------------------------------------------------------------------------------

common = include("headers/common_includes_lus.lua")

local SURFACE_CLASS = "sub7up"   -- movement class names, lowercase
local DIVE_CLASS    = "sub7"
local RISE_TIME     = 4         -- seconds to come up, and to go down
local DIVE_AFTER    = 5         -- seconds without a target before it dives
local HATCH_ANGLE   = math.rad(100)
local HATCH_SPEED   = math.rad(120)

local base, hatch1, hatch2 = piece("base", "hatch1", "hatch2")
local flares = { piece("flare1_1", "flare1_2", "flare1_3", "flare1_4") }
local nextFlare = 1

local surfaced, ready = false, false
local sunk = 0                  -- how far the surface class lifted the unit
local range = WeaponDefs[UnitDefs[unitDefID].weapons[1].weaponDef].range
local myAllyTeam = Spring.GetUnitAllyTeam(unitID)

-- can the missiles be fired at this unit: on land or afloat, not flying, not under water
local function Reachable(u)
	local ud = UnitDefs[Spring.GetUnitDefID(u)]
	local _, y = Spring.GetUnitPosition(u)
	return ud and not ud.canFly and y > -10 and (ud.modCategories.ground or ud.modCategories.building)
end

-- The player's own Attack order counts too: a spot on the map, or a unit the missiles can reach, inside range.
local function OrderedTargetInRange(x, z)
	local cmdID, _, _, p1, p2, p3 = Spring.GetUnitCurrentCommand(unitID)
	if cmdID ~= CMD.ATTACK or not p1 then return false end
	local tx, tz
	if p3 then
		tx, tz = p1, p3
	elseif Spring.ValidUnitID(p1) and not Spring.GetUnitIsDead(p1) and Reachable(p1) then
		tx, _, tz = Spring.GetUnitPosition(p1)
	end
	return tx ~= nil and (tx - x) ^ 2 + (tz - z) ^ 2 <= range * range
end

local function TargetInRange()
	local x, _, z = Spring.GetUnitPosition(unitID)
	if OrderedTargetInRange(x, z) then return true end
	local near = Spring.GetUnitsInCylinder(x, z, range)
	for i = 1, #near do
		local u = near[i]
		if Spring.GetUnitAllyTeam(u) ~= myAllyTeam and not Spring.GetUnitNeutral(u) and not Spring.GetUnitIsDead(u) and Spring.IsUnitInLos(u, myAllyTeam) then
			if Reachable(u) then return true end
		end
	end
	return false
end

-- The collision box as the unit definition has it; HullAt moves it up or down with the model.
local vol = { Spring.GetUnitCollisionVolumeData(unitID) }

local function HullAt(offset)
	Move(base, y_axis, offset)
	Spring.SetUnitCollisionVolumeData(unitID, vol[1], vol[2], vol[3], vol[4], vol[5] + offset, vol[6], vol[7], vol[8], vol[9])
end

-- Slides the model and its collision box from one height to another over RISE_TIME.
local function SlideHull(from, to)
	local frames = math.max(1, math.floor(RISE_TIME * 30))
	for i = 1, frames do
		HullAt(from + (to - from) * i / frames)
		Sleep(1)
	end
end

-- Changes the movement class and returns on the frame the engine has moved the unit to its new
-- depth, with how far up it went.
local function SwitchClass(class)
	local _, from = Spring.GetUnitPosition(unitID)
	Spring.MoveCtrl.SetMoveDef(unitID, class)
	for _ = 1, 10 do
		Sleep(1)
		local _, y = Spring.GetUnitPosition(unitID)
		if math.abs(y - from) > 0.5 then return y - from end
	end
	return 0
end

local function Surface()
	surfaced = true
	sunk = math.max(0, SwitchClass(SURFACE_CLASS))
	if sunk > 0 then
		HullAt(-sunk)
		Sleep(1)
		SlideHull(-sunk, 0)
	end
	Turn(hatch1, z_axis, -HATCH_ANGLE, HATCH_SPEED)
	Turn(hatch2, z_axis, HATCH_ANGLE, HATCH_SPEED)
	WaitForTurn(hatch1, z_axis)
	ready = true
end

local function Dive()
	ready = false
	Turn(hatch1, z_axis, 0, HATCH_SPEED)
	Turn(hatch2, z_axis, 0, HATCH_SPEED)
	WaitForTurn(hatch1, z_axis)
	if sunk > 0 then
		SlideHull(0, -sunk)
	end
	SwitchClass(DIVE_CLASS)
	HullAt(0)
	surfaced = false
end

local function Watch()
	local quiet = 0
	while true do
		if TargetInRange() then
			quiet = 0
			if not surfaced then Surface() end
		else
			quiet = quiet + 0.5
			if surfaced and quiet >= DIVE_AFTER then Dive() end
		end
		Sleep(500)
	end
end

function script.Create()
	StartThread(common.SmokeUnit, { base })
	StartThread(Watch)
end

function script.AimFromWeapon() return flares[nextFlare] end
function script.QueryWeapon() return flares[nextFlare] end
function script.AimWeapon() return ready end
function script.Shot() nextFlare = nextFlare % #flares + 1 end

function script.Killed()
	common.ExplodePieces({ hatch1, hatch2 })
	return 1 -- leave the wreck
end
