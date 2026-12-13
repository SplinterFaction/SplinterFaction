base, wheels1, wheels2, wheels3, wheels4, laserturret1, laserturret2, railgunturret1, laserbarrel1, laserbarrel2, railgunbarrel1, laserfirepoint1, laserfirepoint2, railgunfirepoint1= piece('base', 'wheels1', 'wheels2', 'wheels3', 'wheels4', 'laserturret1', 'laserturret2', 'railgunturret1', 'laserbarrel1', 'laserbarrel2', 'railgunbarrel1', 'laserfirepoint1', 'laserfirepoint2', 'railgunfirepoint1')

local deathPieces = {
	base, wheels1, wheels2, wheels3, wheels4, laserturret1, laserturret2, railgunturret1, laserbarrel1, laserbarrel2, railgunbarrel1, laserfirepoint1, laserfirepoint2, railgunfirepoint1,
}

local SIG_AIM = {}
local SIG_AIM2 = {}
local SIG_AIM3 = {}

-- state variables
isMoving = "isMoving"
terrainType = "terrainType"

function script.Create()
	StartThread(common.SmokeUnit, {base, wheels1, wheels2, wheels3, wheels4, laserturret1, laserturret2, railgunturret1, laserbarrel1, laserbarrel2, railgunbarrel1, laserfirepoint1, laserfirepoint2, railgunfirepoint1})
end

common = include("headers/common_includes_lus.lua")

function script.StartMoving()
   isMoving = true
	common.WheelStartSpin4()
end

function script.StopMoving()
   isMoving = false
	common.WheelStopSpin4()
end

-- Each weapon has its own turret and its own signal, so each side laser can
-- shoot at something else than the main gun, and than the other laser:
--   1  main gun      railgunturret1
--   2  pulse laser   laserturret1
--   3  pulse laser   laserturret2
local weaponParts = {
	[1] = { signal = SIG_AIM,  turrets = {railgunturret1}, barrels = {railgunbarrel1}, firepoint = railgunfirepoint1 },
	[2] = { signal = SIG_AIM2, turrets = {laserturret1},   barrels = {laserbarrel1},   firepoint = laserfirepoint1 },
	[3] = { signal = SIG_AIM3, turrets = {laserturret2},   barrels = {laserbarrel2},   firepoint = laserfirepoint2 },
}

-- Runs under the weapon's own aim signal, so aiming again cancels it.
local function RestoreAfterDelay(parts)
	Sleep(2000)
	for i = 1, #parts.turrets do
		Turn(parts.turrets[i], y_axis, 0, 1)
		Turn(parts.barrels[i], x_axis, 0, 1)
	end
end

function script.AimFromWeapon(WeaponID)
	return weaponParts[WeaponID].turrets[1]
end

function script.QueryWeapon(WeaponID)
	return weaponParts[WeaponID].firepoint
end

function script.FireWeapon(WeaponID)
	EmitSfx(weaponParts[WeaponID].firepoint, 1024)
end

function script.AimWeapon(WeaponID, heading, pitch)
	-- Spring.SetUnitWeaponState(unitID, WeaponID, {reaimTime = 5}) -- Only use this if the turret is glitchy
	local parts = weaponParts[WeaponID]
	Signal(parts.signal)
	SetSignalMask(parts.signal)

	for i = 1, #parts.turrets do
		Turn(parts.turrets[i], y_axis, heading, 5)
		Turn(parts.barrels[i], x_axis, -pitch, 5)
	end
	for i = 1, #parts.turrets do
		WaitForTurn(parts.turrets[i], y_axis)
		WaitForTurn(parts.barrels[i], x_axis)
	end

	StartThread(RestoreAfterDelay, parts)
	return true
end

function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end