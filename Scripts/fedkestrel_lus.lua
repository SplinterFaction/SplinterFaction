-- Kestrel carrier drone: one fixed gun in the nose, no moving parts
common = include("headers/common_includes_lus.lua")

local base, flare1, engine1 = piece("base", "flare1", "engine1")

function script.Create()
	StartThread(common.SmokeUnit, { base })
end

function script.AimFromWeapon() return base end
function script.QueryWeapon() return flare1 end
function script.AimWeapon() return true end
function script.FireWeapon() end

function script.Killed()
	return 0 -- no wreck
end
