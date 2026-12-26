include("headers/ship_includes_lus.lua")

Ship({
	weapons = {
		[1] = {}, -- main turrets
		[2] = {},
		[3] = {},
		[4] = {}, -- secondary guns
		[5] = {},
		[6] = {},
		[7] = {},
		[8] = { noflash = true }, -- anti-air missiles
		[9] = { noflash = true },
	},
	aimspeed = 6,
	recoil = 3,
})

-- the radar turns for as long as the ship lives
local shipCreate = script.Create
function script.Create()
	shipCreate()
	Spin(piece("ring1"), y_axis, 1)
end
