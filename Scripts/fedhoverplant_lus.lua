include("headers/building_includes_lus.lua")

Building({
	factory = true,
	spin = { fan1 = -90, fan2 = 90 }, -- lift fans
	sway = {
		arm1 = { axis = "y", move = 3, time = 0.9 },
		arm2 = { axis = "y", move = -3, time = 0.9 },
		arm3 = { axis = "y", move = -3, time = 1.1 },
		arm4 = { axis = "y", move = 3, time = 1.1 },
		arm5 = { axis = "y", move = 3, time = 1.0 },
		arm6 = { axis = "y", move = -3, time = 1.0 },
	},
})
