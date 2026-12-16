include("headers/walker_includes_lus.lua")

Walker({
	weapons = {
		[1] = {}, -- particle gatling on the main turret (spin1 turns)
		[2] = {}, -- plasma cannon on turret2 (front left bastion)
		[3] = {}, -- plasma cannon on turret3 (front right bastion)
		[4] = {}, -- rocket box on turret4 (rear left), flare4_1..8 in turn
		[5] = {}, -- rocket box on turret5 (rear right), flare5_1..8 in turn
		[6] = { fixed = true }, -- vertical missiles from the two silo cells, flare6_1 flare6_2
	},
	aimspeed = 2.5,
	recoil = 3,
	stride = 0.75,
})
