base, sfxpoint1, ball, tech1ring, tech2ring, tech3ring = piece('base', 'sfxpoint1', 'ball', 'tech1ring', 'tech2ring', 'tech3ring')

local deathPieces = {
	base, sfxpoint1, ball, tech1ring, tech2ring, tech3ring,
}

common = include("headers/common_includes_lus.lua")

-- state variables
terrainType = "terrainType"

function script.Create()
	StartThread(common.SmokeUnit, {base, sfxpoint1, ball, tech1ring, tech2ring, tech3ring})
	StartThread(common.techRingsSpin)
end

function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end