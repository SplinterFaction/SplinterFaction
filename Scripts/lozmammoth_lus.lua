

wheels1, wheels2, wheels3, wheels4, wheels5, wheels6, railturret1, railbarrel1, railfirepoint1, burstturret1, burstbarrel1, burstfirepoint1, burstturret2, burstbarrel2, burstfirepoint2, missileturret1, missilebarrel1, missilefirepoint1, missileturret2, missilebarrel2, missilefirepoint2 = piece('wheels1', 'wheels2', 'wheels3', 'wheels4', 'wheels5', 'wheels6', 'railturret1', 'railbarrel1', 'railfirepoint1', 'burstturret1', 'burstbarrel1', 'burstfirepoint1', 'burstturret2', 'burstbarrel2', 'burstfirepoint2', 'missileturret1', 'missilebarrel1', 'missilefirepoint1', 'missileturret2', 'missilebarrel2', 'missilefirepoint2')

local deathPieces = {
	wheels1, wheels2, wheels3, wheels4, wheels5, wheels6, railturret1, railbarrel1, railfirepoint1, burstturret1, burstbarrel1, burstfirepoint1, burstturret2, burstbarrel2, burstfirepoint2, missileturret1, missilebarrel1, missilefirepoint1, missileturret2, missilebarrel2, missilefirepoint2,
}

local SIG_AIM = {}
local SIG_AIM2 = {}
local SIG_AIM3 = {}
local SIG_AIM4 = {}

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

-- Each weapon has its own turret(s) and its own signal, so one weapon taking
-- aim never interrupts or turns another:
--   1  railgun            railturret1
--   2  pulse lasers       burstturret1 + burstturret2 (one weapon, alternating barrels)
--   3  lightning cannon   missileturret1
--   4  lightning cannon   missileturret2
local weaponParts = {
	[1] = { signal = SIG_AIM,  turrets = {railturret1},                barrels = {railbarrel1},                turnSpeed = 2, pitchSpeed = 10 },
	[2] = { signal = SIG_AIM2, turrets = {burstturret1, burstturret2}, barrels = {burstbarrel1, burstbarrel2}, turnSpeed = 2, pitchSpeed = 10 },
	[3] = { signal = SIG_AIM3, turrets = {missileturret1},             barrels = {missilebarrel1},             turnSpeed = 6, pitchSpeed = 10 },
	[4] = { signal = SIG_AIM4, turrets = {missileturret2},             barrels = {missilebarrel2},             turnSpeed = 6, pitchSpeed = 10 },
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

local firepoints1 = {burstfirepoint1, burstfirepoint2}
local currentFirepoint1 = 1
local totalNumberofFirepoints1 = 2

function script.QueryWeapon(WeaponID)
	if WeaponID == 1 then
		return railfirepoint1
	elseif WeaponID == 2 then
		return firepoints1[currentFirepoint1]
	elseif WeaponID == 3 then
		return missilefirepoint1
	elseif WeaponID == 4 then
		return missilefirepoint2
	end
end

function script.FireWeapon(WeaponID)
	if WeaponID == 1 then
		EmitSfx (railfirepoint1, 1024)
	elseif WeaponID == 2 then
		currentFirepoint1 = currentFirepoint1 + 1
		if currentFirepoint1 == (totalNumberofFirepoints1 + 1) then -- when currentFirepoint gets to one more than the total number of firepoints, reset it to 1
			currentFirepoint1 = 1
		end
		-- Spring.Echo(currentFirepoint)
		EmitSfx (firepoints1[currentFirepoint1], 1024)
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