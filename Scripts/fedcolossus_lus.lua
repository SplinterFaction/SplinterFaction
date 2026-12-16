include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- plasma cannon, left
		[2] = {}, -- plasma cannon, middle
		[3] = {}, -- plasma cannon, right
		[4] = { noflash = true }, -- cluster rockets
		[5] = { noflash = true }, -- cluster rockets
		[6] = {}, -- anti-air phalanx, four barrels
	},
	aimspeed = 6,
	recoil = 2,
})
