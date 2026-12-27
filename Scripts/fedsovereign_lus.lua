include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
	},
})

-- the radar turns for as long as the ship lives
local shipCreate = script.Create
function script.Create()
	shipCreate()
	Spin(piece("ring1"), y_axis, 1.5)
end

-- The carrier's one weapon is its drone control: it gives the Attack order and never fires.
function script.AimFromWeapon() return piece("base") end
function script.QueryWeapon() return piece("base") end
function script.AimWeapon() return false end
