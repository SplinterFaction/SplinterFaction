include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- main plasma cannon
		[2] = {}, -- twin plasma cannons: right front, right rear
		[3] = {},
		[4] = {}, -- left front, left rear
		[5] = {},
		[6] = { fixed = true, noflash = true }, -- vertical launchers
		[7] = {}, -- two particle beam gatlings on one mount
	},
	aimspeed = 6,
	recoil = 2,
})
