include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- beam cannons: left rear, left front
		[2] = {},
		[3] = {}, -- right rear, right front
		[4] = {},
		[5] = {}, -- torpedo mortar on the bow
	},
	aimspeed = 6,
	recoil = 1.5,
})
