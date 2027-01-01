include("headers/building_includes_lus.lua")

Building({
	factory = true,
	spin = { fan1 = -90, fan2 = -120, fan3 = 120 }, -- lift fans: the big one at the back, left and right at the front
	sway = {
		arm1 = { axis = "y", turn = 14, time = 1.6 },
		arm2 = { axis = "y", turn = -14, time = 1.6 },
		arm3 = { axis = "y", turn = -14, time = 1.9 },
		arm4 = { axis = "y", turn = 14, time = 1.9 },
		arm5 = { axis = "y", turn = 14, time = 1.75 },
		arm6 = { axis = "y", turn = -14, time = 1.75 },
	},
})
