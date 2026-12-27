include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
	},
})

-- The carrier's one weapon is its drone control: it gives the Attack order and never fires.
function script.AimFromWeapon() return piece("base") end
function script.QueryWeapon() return piece("base") end
function script.AimWeapon() return false end
