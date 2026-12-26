--------------------------------------------------------------------------------
-- Orca: a submarine that comes to the surface to fire its missiles.
--
-- Twice a second it looks for an enemy it could fire at (on land or afloat, in sight, in range).
-- If there is one it switches to a ship's movement class, which brings it to the surface, opens
-- the two hatches and only then lets the weapon fire. When nothing has been in range for
-- DIVE_AFTER seconds it closes up and switches back to its submarine class.
--------------------------------------------------------------------------------

common = include("headers/common_includes_lus.lua")

local SURFACE_CLASS = "sub7up"   -- movement class names, lowercase
local DIVE_CLASS    = "sub7"
local RISE_TIME     = 1500      -- ms to come up before the hatches open
local DIVE_AFTER    = 5         -- seconds without a target before it dives
local HATCH_ANGLE   = math.rad(100)
local HATCH_SPEED   = math.rad(120)

local base, hatch1, hatch2 = piece("base", "hatch1", "hatch2")
local flares = { piece("flare1_1", "flare1_2", "flare1_3", "flare1_4") }
local nextFlare = 1

local surfaced, ready = false, false
local range = WeaponDefs[UnitDefs[unitDefID].weapons[1].weaponDef].range
local myAllyTeam = Spring.GetUnitAllyTeam(unitID)

local function TargetInRange()
	local x, _, z = Spring.GetUnitPosition(unitID)
	local near = Spring.GetUnitsInCylinder(x, z, range)
	for i = 1, #near do
		local u = near[i]
		if Spring.GetUnitAllyTeam(u) ~= myAllyTeam and not Spring.GetUnitNeutral(u) and not Spring.GetUnitIsDead(u) and Spring.IsUnitInLos(u, myAllyTeam) then
			local ud = UnitDefs[Spring.GetUnitDefID(u)]
			local _, y = Spring.GetUnitPosition(u)
			if not ud.canFly and y > -10 and (ud.modCategories.ground or ud.modCategories.building) then
				return true
			end
		end
	end
	return false
end

local function Surface()
	surfaced = true
	Spring.MoveCtrl.SetMoveDef(unitID, SURFACE_CLASS)
	Sleep(RISE_TIME)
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
	Spring.MoveCtrl.SetMoveDef(unitID, DIVE_CLASS)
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
