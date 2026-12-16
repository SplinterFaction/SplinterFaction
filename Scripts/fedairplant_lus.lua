include("headers/building_includes_lus.lua")

Building({
	factory = true,
	spin = { ring1 = 40 },
	sway = {
		wing1 = { axis = "z", turn = 5, time = 1.8 },
		wing2 = { axis = "z", turn = -5, time = 1.8 },
	},
})
