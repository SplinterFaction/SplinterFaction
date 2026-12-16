include("headers/building_includes_lus.lua")

Building({
	factory = true,
	sway = {
		crane1 = { axis = "y", turn = 10, time = 1.6 },
		crane2 = { axis = "y", turn = -10, time = 1.6 },
		crane3 = { axis = "y", turn = -8, time = 1.3 },
		crane4 = { axis = "y", turn = 8, time = 1.3 },
		crane5 = { axis = "y", turn = 8, time = 1.4 },
		crane6 = { axis = "y", turn = -8, time = 1.4 },
	},
})
