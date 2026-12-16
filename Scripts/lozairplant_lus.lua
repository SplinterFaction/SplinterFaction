include("headers/building_includes_lus.lua")

Building({
	factory = true,
	sway = {
		arm1 = { axis = "y", turn = -12, time = 1.7 },
		arm2 = { axis = "y", turn = 12, time = 1.7 },
		arm3 = { axis = "y", turn = 12, time = 2.0 },
		arm4 = { axis = "y", turn = -12, time = 2.0 },
	},
})
