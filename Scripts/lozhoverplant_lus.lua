include("headers/building_includes_lus.lua")

Building({
	factory = true,
	sway = {
		arm1 = { axis = "y", turn = 14, time = 1.6 },
		arm2 = { axis = "y", turn = -14, time = 1.6 },
		arm3 = { axis = "y", turn = -14, time = 1.9 },
		arm4 = { axis = "y", turn = 14, time = 1.9 },
		arm5 = { axis = "y", turn = 14, time = 1.75 },
		arm6 = { axis = "y", turn = -14, time = 1.75 },
	},
})
