include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- railgun
		[2] = { noflash = true }, -- anti-air lightning cannon
	},
	aimspeed = 8,
	recoil = 2,
})
