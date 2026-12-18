
base, beams, firepoint1 = piece('base', 'beams', 'firepoint1')

local deathPieces = {
	base, beams, firepoint1
}

common = include("headers/common_includes_lus.lua")

-- state variables
terrainType = "terrainType"
isOn = false

function script.Create()
	StartThread(common.SmokeUnit, {base, beams, firepoint1})
end

function script.Activate()
	isOn = true
end

function script.Deactivate()
	isOn = false
end


function script.Killed()
	common.ExplodePieces(deathPieces)
	return 1   -- spawn ARMSTUMP_DEAD corpse / This is the equivalent of corpsetype = 1; in bos
end