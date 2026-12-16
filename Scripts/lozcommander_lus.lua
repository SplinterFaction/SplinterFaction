-- Shared by all five commander tiers (lozcommander, lozcommander_up1 .. _up4).
-- The tiers differ in how many nano arms the model has: 1 on the starting
-- commander, one more with each upgrade. The script counts them itself.

base, wheels1, wheels2, wheels3, wheels4, wheels5, laserturret1, laserbarrel1, laserfirepoint1, laserturret2, laserbarrel2, laserfirepoint2, laserturret3, laserbarrel3, laserfirepoint3, emitter1 = piece('base', 'wheels1', 'wheels2', 'wheels3', 'wheels4', 'wheels5', 'laserturret1', 'laserbarrel1', 'laserfirepoint1', 'laserturret2', 'laserbarrel2', 'laserfirepoint2', 'laserturret3', 'laserbarrel3', 'laserfirepoint3', 'emitter1')

local deathPieces = {
	base, wheels1, wheels2, wheels3, wheels4, wheels5, laserturret1, laserbarrel1, laserturret2, laserbarrel2, laserturret3, laserbarrel3, emitter1,
}

-- nanoarm1, nanoarm2 ... each with its nanopoint at the tip
local nanoArms, nanoPieces = {}, {}
local pieceMap = Spring.GetUnitPieceMap(unitID)
while pieceMap["nanopoint" .. (#nanoPieces + 1)] do
	local i = #nanoPieces + 1
	nanoArms[i] = piece("nanoarm" .. i)
	nanoPieces[i] = piece("nanopoint" .. i)
	deathPieces[#deathPieces + 1] = nanoArms[i]
end
local nextNano = 0

common = include("headers/common_includes_lus.lua")

local SIG_AIM1 = {}
local SIG_AIM2 = {}
local SIG_AIM3 = {}
local SIG_BUILD = {}

local ARM_LIFT = math.rad(-20) -- the arms swing up this far to work

-- state variables
isMoving = "isMoving"
terrainType = "terrainType"

function script.Create()
	StartThread(common.SmokeUnit, {base, laserturret1, laserturret2, laserturret3, emitter1})
	building = false
	Spring.SetUnitNanoPieces(unitID, nanoPieces)
end

function script.StartMoving()
	isMoving = true
	common.WheelStartSpin5()
end

function script.StopMoving()
	isMoving = false
	common.WheelStopSpin5()
end

-- Each weapon has its own turret and its own signal, so each light laser can
-- shoot at something else than the heat gun, and than the other laser:
--   1  heat gun      laserturret1
--   2  light laser   laserturret2
--   3  light laser   laserturret3
local weaponParts = {
	[1] = { signal = SIG_AIM1, turret = laserturret1, barrel = laserbarrel1, firepoint = laserfirepoint1, speed = 50, restore = 10000 },
	[2] = { signal = SIG_AIM2, turret = laserturret2, barrel = laserbarrel2, firepoint = laserfirepoint2, speed = 5, restore = 2000 },
	[3] = { signal = SIG_AIM3, turret = laserturret3, barrel = laserbarrel3, firepoint = laserfirepoint3, speed = 5, restore = 2000 },
}

-- Runs under the weapon's own aim signal, so aiming again cancels it.
local function RestoreAfterDelay(parts)
	Sleep(parts.restore)
	Turn(parts.turret, y_axis, 0, 5)
	Turn(parts.barrel, x_axis, 0, 5)
end

function script.AimFromWeapon(WeaponID)
	return weaponParts[WeaponID].turret
end

function script.QueryWeapon(WeaponID)
	return weaponParts[WeaponID].firepoint
end

function script.FireWeapon(WeaponID)
	EmitSfx(weaponParts[WeaponID].firepoint, 1024)
end

function script.AimWeapon(WeaponID, heading, pitch)
	local parts = weaponParts[WeaponID]
	Signal(parts.signal)
	SetSignalMask(parts.signal)
	Turn(parts.turret, y_axis, heading, parts.speed)
	Turn(parts.barrel, x_axis, -pitch, parts.speed)
	WaitForTurn(parts.turret, y_axis)
	WaitForTurn(parts.barrel, x_axis)
	StartThread(RestoreAfterDelay, parts)
	return true
end

local function BuildFX()
	Signal(SIG_BUILD)
	SetSignalMask(SIG_BUILD)
	while building do
		for i = 1, #nanoPieces do
			EmitSfx(nanoPieces[i], "nano-animated")
		end
		Sleep(425)
	end
end

function script.StartBuilding(heading, pitch)
	SetUnitValue(COB.INBUILDSTANCE, 1)
	building = true
	for i = 1, #nanoArms do
		Turn(nanoArms[i], x_axis, ARM_LIFT, 2)
	end
	StartThread(BuildFX)
end

function script.StopBuilding()
	SetUnitValue(COB.INBUILDSTANCE, 0)
	building = false
	Signal(SIG_BUILD)
	for i = 1, #nanoArms do
		Turn(nanoArms[i], x_axis, 0, 1)
	end
end

-- The spray comes from each arm in turn.
function script.QueryNanoPiece()
	nextNano = nextNano % #nanoPieces + 1
	return nanoPieces[nextNano]
end

function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end
