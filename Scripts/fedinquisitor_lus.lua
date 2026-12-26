include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = { noflash = true }, -- twin torpedo mount, fore
		[2] = { noflash = true }, -- twin torpedo mount, aft
	},
	aimspeed = 4,
})
