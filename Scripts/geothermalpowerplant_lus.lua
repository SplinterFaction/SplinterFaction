
base, top1, top2, top3, sfxpoint1 = piece('base', 'top1', 'top2', 'top3', 'sfxpoint1')

local deathPieces = {
	base, top1, top2, top3, sfxpoint1,
}

common = include("headers/common_includes_lus.lua")

-- state variables
terrainType = "terrainType"

function script.Create()
	StartThread(common.SmokeUnit, {base, sfxpoint1})


end

function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end