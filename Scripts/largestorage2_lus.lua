
base, topspin, sfxpoint1 = piece('base', 'topspin', 'sfxpoint1')

local deathPieces = {
	base, topspin, sfxpoint1,
}

common = include("headers/common_includes_lus.lua")

-- state variables
terrainType = "terrainType"

function script.Create()
	StartThread(common.SmokeUnit, {base, topspin, sfxpoint1})
	UnitScript.Spin(topspin,y_axis,math.rad(10))

end

function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end