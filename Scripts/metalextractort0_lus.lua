
base, pivotpoint, armleft, armright, armrear, armfront, sfxpoint1, ball, tech1ring, tech2ring, tech3ring, bottom1, topspin1, sfxpointt1, techball1, bottom2, topspin2, sfxpointt2, techball2, bottom3, topspin3, sfxpointt3, techball3, bottom4, topspin4, sfxpointt4, techball4 = piece('base', 'pivotpoint', 'armleft', 'armright', 'armrear', 'armfront', 'sfxpoint1', 'ball', 'tech1ring', 'tech2ring', 'tech3ring', 'bottom1', 'topspin1', 'sfxpointt1', 'techball1', 'bottom2', 'topspin2', 'sfxpointt2', 'techball2', 'bottom3', 'topspin3', 'sfxpointt3', 'techball3', 'bottom4', 'topspin4', 'sfxpointt4', 'techball4')

local deathPieces = {
	base, pivotpoint, armleft, armright, armrear, armfront, sfxpoint1, ball, tech1ring, tech2ring, tech3ring, bottom1, topspin1, sfxpointt1, techball1, bottom2, topspin2, sfxpointt2, techball2, bottom3, topspin3, sfxpointt3, techball3, bottom4, topspin4, sfxpointt4, techball4,
}

common = include("headers/common_includes_lus.lua")

-- state variables
terrainType = "terrainType"

function script.Create()
	StartThread(common.SmokeUnit, {base, pivotpoint, armleft, armright, armrear, armfront, sfxpoint1, ball, tech1ring, tech2ring, tech3ring, bottom1, topspin1, sfxpointt1, techball1, bottom2, topspin2, sfxpointt2, techball2, bottom3, topspin3, sfxpointt3, techball3, bottom4, topspin4, sfxpointt4, techball4})
	StartThread(common.techRingsSpin)

	mexSpinSpeed = math.random(20,100)
	UnitScript.Spin(pivotpoint,y_axis,math.rad(mexSpinSpeed))

	UnitScript.Spin(topspin1,y_axis,math.rad(mexSpinSpeed * 0.25))
	UnitScript.Spin(topspin2,y_axis,math.rad(-mexSpinSpeed * 0.50))
	UnitScript.Spin(topspin3,y_axis,math.rad(mexSpinSpeed * 0.75))
	UnitScript.Spin(topspin4,y_axis,math.rad(-mexSpinSpeed))

	UnitScript.Spin(techball1,y_axis,math.rad(75))
	UnitScript.Spin(techball1,x_axis,math.rad(20))
	UnitScript.Spin(techball1,z_axis,math.rad(35))

	UnitScript.Spin(techball2,y_axis,math.rad(75))
	UnitScript.Spin(techball2,x_axis,math.rad(20))
	UnitScript.Spin(techball2,z_axis,math.rad(35))

	UnitScript.Spin(techball3,y_axis,math.rad(75))
	UnitScript.Spin(techball3,x_axis,math.rad(20))
	UnitScript.Spin(techball3,z_axis,math.rad(35))

	UnitScript.Spin(techball4,y_axis,math.rad(75))
	UnitScript.Spin(techball4,x_axis,math.rad(20))
	UnitScript.Spin(techball4,z_axis,math.rad(35))


end


function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end