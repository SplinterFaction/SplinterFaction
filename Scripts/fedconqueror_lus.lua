include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = { turrets = { 2, 1, 3, 4 } }, -- one weapon, four plasma cannon turrets firing in turn
	},
	aimspeed = 5,
	recoil = 2,
})
