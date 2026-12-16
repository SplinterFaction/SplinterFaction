include("headers/walker_includes_lus.lua")

Walker({
	weapons = {
		[1] = {}, -- sniper laser on turret1 (left shoulder tower)
		[2] = {}, -- sniper laser on turret2 (right shoulder tower)
		[3] = {}, -- burst plasma cannon on turret3 (front left bastion)
		[4] = {}, -- burst plasma cannon on turret4 (front right bastion)
	},
	aimspeed = 3,
	recoil = 3,
	stride = 0.8,
})
