
base, spinner, sfxpoint, tank_up1, tank_up2, tank_up3, tank_up4 = piece('base', 'spinner', 'sfxpoint', 'tank_up1', 'tank_up2', 'tank_up3', 'tank_up4')

local deathPieces = {
	base, spinner, sfxpoint, tank_up1, tank_up2, tank_up3, tank_up4,
}

common = include("headers/common_includes_lus.lua")

-- state variables
terrainType = "terrainType"
isOn = false

function script.Create()
	Spring.UnitScript.Hide ( tank_up1 )
	Spring.UnitScript.Hide ( tank_up2 )
	Spring.UnitScript.Hide ( tank_up3 )
	Spring.UnitScript.Hide ( tank_up4 )
	StartThread(common.SmokeUnit, {base, spinner, sfxpoint, tank_up1, tank_up2, tank_up3, tank_up4})


	mexSpinSpeed = math.random(20,100)
end

function script.Activate()
	isOn = true
	UnitScript.Spin(spinner,y_axis,math.rad(mexSpinSpeed * 0.25),math.rad(mexSpinSpeed * 0.01))
end

function script.Deactivate()
	isOn = false
	UnitScript.StopSpin(spinner,y_axis,math.rad(mexSpinSpeed * 0.01))
end


function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end