include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- long range plasma cannons: middle, rear, front
		[2] = { delay = 300 },
		[3] = { delay = 600 },
		[4] = { noflash = true }, -- lightning cannons, also against aircraft
		[5] = { delay = 400, noflash = true },
	},
	aimspeed = 5,
	recoil = 2.5,
})
