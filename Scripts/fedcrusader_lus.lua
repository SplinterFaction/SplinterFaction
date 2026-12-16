include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- particle beam gatling
		[2] = { noflash = true }, -- anti-air rockets
	},
	aimspeed = 8,
	recoil = 1.2,
})
