-- Architect: wheels1..3, and two nano booms on a turntable (nanoturret) that
-- swings towards the building site while the hull stays where it is.

base, wheels1, wheels2, wheels3, dirt, nanoturret, nanoarm1, nanoarm2, nanopoint1, nanopoint2 = piece('base', 'wheels1', 'wheels2', 'wheels3', 'dirt', 'nanoturret', 'nanoarm1', 'nanoarm2', 'nanopoint1', 'nanopoint2')

local deathPieces = {
	base, wheels1, wheels2, wheels3, nanoturret, nanoarm1, nanoarm2,
}

common = include("headers/common_includes_lus.lua")

local wheels = { wheels1, wheels2, wheels3 }
local nanoArms = { nanoarm1, nanoarm2 }
local nanoPieces = { nanopoint1, nanopoint2 }
local nextNano = 0
local SIG_BUILD = {}

local ARM_LIFT = math.rad(-20) -- the arms swing up this far to work
local WHEEL_SPIN = UnitDefs[Spring.GetUnitDefID(unitID)].speed / 3.6 -- 3.6 = wheel radius

function script.Create()
	StartThread(common.SmokeUnit, {base, nanoturret})
	Spring.SetUnitNanoPieces(unitID, nanoPieces)
end

function script.StartMoving()
	for i = 1, #wheels do Spin(wheels[i], x_axis, WHEEL_SPIN, 1) end
end

function script.StopMoving()
	for i = 1, #wheels do StopSpin(wheels[i], x_axis, 1) end
end

-- BuildFX and RestoreAfterDelay share a signal, so starting one ends the other.
local function BuildFX()
	Signal(SIG_BUILD)
	SetSignalMask(SIG_BUILD)
	while true do
		for i = 1, #nanoPieces do EmitSfx(nanoPieces[i], "nano-animated") end
		Sleep(425)
	end
end

local function RestoreAfterDelay()
	Signal(SIG_BUILD)
	SetSignalMask(SIG_BUILD)
	Sleep(2000)
	Turn(nanoturret, y_axis, 0, 2)
	WaitForTurn(nanoturret, y_axis)
	for i = 1, #nanoArms do Turn(nanoArms[i], x_axis, 0, 1) end
end

function script.StartBuilding(heading, pitch)
	SetUnitValue(COB.INBUILDSTANCE, 1)
	Turn(nanoturret, y_axis, heading, 6)
	for i = 1, #nanoArms do Turn(nanoArms[i], x_axis, ARM_LIFT, 4) end
	StartThread(BuildFX)
end

function script.StopBuilding()
	SetUnitValue(COB.INBUILDSTANCE, 0)
	StartThread(RestoreAfterDelay)
end

-- The spray comes from each arm in turn.
function script.QueryNanoPiece()
	nextNano = nextNano % #nanoPieces + 1
	return nanoPieces[nextNano]
end

function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1 -- leave the wreck
end
