include("headers/building_includes_lus.lua")

Building({
	factory = true,
	sway = {
		arm1 = { axis = "y", turn = 14, time = 1.8 },
		arm2 = { axis = "y", turn = -14, time = 1.8 },
		arm3 = { axis = "y", turn = -14, time = 2.1 },
		arm4 = { axis = "y", turn = 14, time = 2.1 },
	},
})
