
base, topspin, sfxpoint1, ball, tech1ring, tech2ring, tech3ring = piece('base', 'topspin', 'sfxpoint1', 'ball', 'tech1ring', 'tech2ring', 'tech3ring')

local deathPieces = {
	base, topspin, sfxpoint1, ball, tech1ring, tech2ring, tech3ring,
}

local SIG_AIM = {}

common = include("headers/common_includes_lus.lua")

-- state variables
terrainType = "terrainType"

function script.Create()
	StartThread(common.SmokeUnit, {base, topspin, sfxpoint1, ball, tech1ring, tech2ring, tech3ring})
	StartThread(common.techRingsSpin)
	UnitScript.Spin(topspin,y_axis,math.rad(10))
end

function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end