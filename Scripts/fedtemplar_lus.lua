include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = { noflash = true }, -- forward launcher
		[2] = { noflash = true }, -- aft launcher
	},
	aimspeed = 6,
})
