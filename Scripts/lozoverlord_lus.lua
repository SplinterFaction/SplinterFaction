include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- main turrets
		[2] = {},
		[3] = { noflash = true }, -- secondary twin lasers
		[4] = { noflash = true },
		[5] = { noflash = true },
		[6] = { noflash = true },
		[7] = { noflash = true }, -- anti-air storm emitters
		[8] = { noflash = true },
	},
	aimspeed = 6,
	recoil = 3,
})

-- the radar turns for as long as the ship lives
local shipCreate = script.Create
function script.Create()
	shipCreate()
	Spin(piece("ring1"), y_axis, 0.6)
end
