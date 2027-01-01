include("headers/building_includes_lus.lua")

Building({
	factory = true,
	sway = {
		arm1 = { axis = "y", move = 3, time = 0.9 },
		arm2 = { axis = "y", move = -3, time = 0.9 },
		arm3 = { axis = "y", move = -3, time = 1.1 },
		arm4 = { axis = "y", move = 3, time = 1.1 },
		arm5 = { axis = "y", move = 3, time = 1.0 },
		arm6 = { axis = "y", move = -3, time = 1.0 },
	},
})
