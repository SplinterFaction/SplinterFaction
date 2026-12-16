include("headers/walker_includes_lus.lua")

Walker({
	weapons = {
		[1] = {}, -- gatling laser on turret1 (right shoulder), spin1 turns the barrels
		[2] = {}, -- plasma cannon on turret2 (left shoulder)
	},
	aimspeed = 4,
	recoil = 3,
	stride = 0.9,
})
