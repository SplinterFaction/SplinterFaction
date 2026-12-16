include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- heavy lightning cannons: front, rear
		[2] = {},
		[3] = { noflash = true }, -- laser cannons on the right barge: front, rear
		[4] = { noflash = true },
		[5] = { noflash = true }, -- on the left barge: front, rear
		[6] = { noflash = true },
	},
	aimspeed = 4,
	recoil = 3,
})
