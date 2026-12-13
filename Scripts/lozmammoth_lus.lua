

wheels1, wheels2, wheels3, wheels4, wheels5, wheels6, railturret1, railbarrel1, railfirepoint1, burstturret1, burstbarrel1, burstfirepoint1, burstturret2, burstbarrel2, burstfirepoint2, missileturret1, missilebarrel1, missilefirepoint1, missileturret2, missilebarrel2, missilefirepoint2 = piece('wheels1', 'wheels2', 'wheels3', 'wheels4', 'wheels5', 'wheels6', 'railturret1', 'railbarrel1', 'railfirepoint1', 'burstturret1', 'burstbarrel1', 'burstfirepoint1', 'burstturret2', 'burstbarrel2', 'burstfirepoint2', 'missileturret1', 'missilebarrel1', 'missilefirepoint1', 'missileturret2', 'missilebarrel2', 'missilefirepoint2')

local deathPieces = {
	wheels1, wheels2, wheels3, wheels4, wheels5, wheels6, railturret1, railbarrel1, railfirepoint1, burstturret1, burstbarrel1, burstfirepoint1, burstturret2, burstbarrel2, burstfirepoint2, missileturret1, missilebarrel1, missilefirepoint1, missileturret2, missilebarrel2, missilefirepoint2,
}

local SIG_AIM = {}
local SIG_AIM2 = {}
local SIG_AIM3 = {}
local SIG_AIM4 = {}
local SIG_AIM5 = {}

-- state variables
isMoving = "isMoving"
terrainType = "terrainType"

common = include("headers/common_includes_lus.lua")


function script.Create()
	StartThread(common.SmokeUnit, {railturret1, railbarrel1, railfirepoint1, burstturret1, burstbarrel1, burstfirepoint1, burstturret2, burstbarrel2, burstfirepoint2, missileturret1, missilebarrel1, missilefirepoint1, missileturret2, missilebarrel2, missilefirepoint2})
end

function script.StartMoving()
	isMoving = true
	-- StartThread(thrust)
	common.WheelStartSpin6()
end

function script.StopMoving()
	isMoving = false
	common.WheelStopSpin6()
end

-- Each weapon has its own turret and its own signal, so one weapon taking
-- aim never interrupts or turns another:
--   1  railgun            railturret1
--   2  pulse laser        burstturret1
--   3  pulse laser        burstturret2
--   4  lightning cannon   missileturret1
--   5  lightning cannon   missileturret2
local weaponParts = {
	[1] = { signal = SIG_AIM,  turrets = {railturret1},    barrels = {railbarrel1},    firepoint = railfirepoint1,    turnSpeed = 2, pitchSpeed = 10, flash = true },
	[2] = { signal = SIG_AIM2, turrets = {burstturret1},   barrels = {burstbarrel1},   firepoint = burstfirepoint1,   turnSpeed = 4, pitchSpeed = 10, flash = true },
	[3] = { signal = SIG_AIM3, turrets = {burstturret2},   barrels = {burstbarrel2},   firepoint = burstfirepoint2,   turnSpeed = 4, pitchSpeed = 10, flash = true },
	[4] = { signal = SIG_AIM4, turrets = {missileturret1}, barrels = {missilebarrel1}, firepoint = missilefirepoint1, turnSpeed = 6, pitchSpeed = 10 },
	[5] = { signal = SIG_AIM5, turrets = {missileturret2}, barrels = {missilebarrel2}, firepoint = missilefirepoint2, turnSpeed = 6, pitchSpeed = 10 },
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
	local parts = weaponParts[WeaponID]
	if parts.flash then
		EmitSfx(parts.firepoint, 1024)
	end
end

function script.AimWeapon(WeaponID, heading, pitch)
	-- Spring.SetUnitWeaponState(unitID, WeaponID, {reaimTime = 5}) -- Only use this if the turret is glitchy
	local parts = weaponParts[WeaponID]
	Signal(parts.signal)
	SetSignalMask(parts.signal)

	for i = 1, #parts.turrets do
		Turn(parts.turrets[i], y_axis, heading, parts.turnSpeed)
		Turn(parts.barrels[i], x_axis, -pitch, parts.pitchSpeed)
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