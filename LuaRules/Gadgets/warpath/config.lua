--------------------------------------------------------------------------------
--  WARPATH game mode: tunables.
--
--  Shared by the gadget (LuaRules/Gadgets/warpath/main.lua) and the widget
--  (LuaUI/Widgets/gui_warpath.lua). Everything Warpath lives in folders or
--  files named "warpath"; the mode is switched on by the "warpath" mod option.
--------------------------------------------------------------------------------

local cfg = {
	-- Waves -------------------------------------------------------------------
	firstWaveSeconds   = 20,    -- delay before the first wave, once the lane exists
	waveSeconds        = 30,    -- time between waves (mod option warpath_wave overrides)
	spawnPerFrame      = 3,     -- wave units created per team per frame (spreads the cost)
	fieldCap           = 120,   -- a team with this many wave units alive skips spawning
	waypointSpacing    = 480,   -- elmos between the fight orders a wave unit is given
	-- A wave marches in files side by side, not in one line down the middle:
	-- each unit keeps its own file (its distance to the side of the route)
	-- all the way to the enemy spawner. Where the lane is narrow the files
	-- close up. Short-ranged units form the front ranks, long-ranged ones the
	-- rear, builders last.
	abreast            = 8,     -- files side by side (1: everything down the middle)
	fileSpacing        = 72,    -- elmos between two files
	rankSpacing        = 64,    -- elmos between two ranks where a wave appears

	-- Lane --------------------------------------------------------------------
	routeCell          = 64,    -- grid the route search runs on, elmos
	routeSmooth        = 5,     -- how many points either side a corner is rounded over
	spineStep          = 64,    -- the route is resampled to a point every this many elmos
	cell               = 32,    -- size of a lane mask cell, elmos
	laneHalf           = 520,   -- how far from the route a structure may stand
	coreHalf           = 90,    -- strip down the middle of the route that stays clear
	minLaneShare       = 0.15,  -- a lane smaller than this share of the open band around the
	                            -- route is rebuilt without the units that cannot use the map
	ownFraction        = 0.5,   -- share of the route's length a side may build along
	exitDist           = 380,   -- how far down the route from the spawner a wave appears

	-- Economy -----------------------------------------------------------------
	metalPerSecond     = 8,     -- on top of the game's own base income (mod option warpath_income)
	storage            = 100000,-- metal and energy storage; energy is always kept full
	bountyFraction     = 0.15,  -- metal to the killer's team, as a share of the victim's cost
	refundFraction     = 0.5,   -- metal returned when a unit is removed from the roster

	-- Reclaim: what the builders in a wave bring in.
	builderPrice       = 2500,  -- what a builder costs in the roster, whatever its real cost:
	                            -- a real sacrifice of wave strength. nil: its normal cost
	wreckFraction      = 0.10,  -- metal in a wreck, as a share of the dead unit's cost
	                            -- (the normal game leaves 37.5% to 75%)
	mapFeatureMetal    = false, -- false: rocks and other map features hold no metal here,
	                            -- so builders only stop for wrecks

	-- Commander ---------------------------------------------------------------
	respawnSeconds     = 30,    -- how long a dead commander stays away the first time
	respawnGrowth      = 2,     -- ... times this for every death after it: 30, 60, 120, 240 ...
	respawnMax         = nil,   -- seconds: no wait is longer than this (nil: no limit)
	-- Menu categories (customParams.buildmenucategory, lower case) of the
	-- structures a commander may build. Everything else is refused.
	allowedCategories  = { combat = true, utility = true },
	allowNames         = { healstation = true },   -- allowed whatever their category
	denyNames          = {},                       -- refused whatever their category

	-- Roster ------------------------------------------------------------------
	-- Units never offered by the spawner (matched as a plain substring).
	rosterExclude      = { "fedosprey", "lozmantis" }, -- torpedo bombers: nothing to hit on land
	airInRoster        = true,  -- the spawner also offers the air plant's units

	-- A builder on the spawner's menu is a roster unit like any other: it walks
	-- the lane with the wave, and on the way it reclaims the wrecks it passes
	-- and repairs what it can, on its own.

	-- Teams run by an AI play through ai.lua (false: they do nothing).
	ai = {
		priorUnits      = 4,     -- a guess from the unit defs weighs as much as this many units' results
		memory          = 0.88,  -- share of what was seen that is kept from one wave to the next
		spawnerWeight   = 0.2,   -- how much damage to the enemy spawner counts in the guess
		spawnerBonus    = 3,     -- damage done to a spawner is booked this many times over
		focus           = 3,     -- how many enemies are taken to shoot at one unit
		maxLife         = 40,    -- seconds: no unit is taken to live longer under fire
		sharpness       = 4,     -- higher: buys the best unit more often than the next best
		fullShare       = 0.3,   -- a type at this share of the roster's value is worth half as much again
		builderAt       = 6000,  -- roster value at which it buys a builder for the wrecks
		secondBuilderAt = 25000, -- ... and a second one
		builderSaving   = 0.5,   -- share of its metal kept back each wave until the builder is paid for
		curiosity       = 0.6,   -- bonus for a type not tried yet, fading as it is fielded
		-- A roster unit comes back every wave, so metal held back is waves lost:
		saveRatio       = 1.6,   -- saves only for a unit this much better than what it can pay for now
		saveWaves       = 0.6,   -- ... and only if it is within this many waves of income
		sellAfterWave   = 4,     -- no selling before this wave
		sellSample      = 6,     -- a type must have been fielded this many times to be sold
		sellBelow       = 0.25,  -- sold when it does this share of the roster's average rate or less
		guessCap        = 3,     -- no guess counts for more than this many times the middle guess
		upgrades        = true,  -- buys the team's weapon and armor upgrades with research points
		commandEvery    = 3,     -- seconds between looks at the commander
		retreatHealth   = 0.35,  -- commander health below which it falls back
		guardAhead      = 250,   -- where the commander stands, ahead of where its waves appear
		threatRadius    = 1300,  -- enemy this close to the spawner calls for a turret
		threatUnits     = 4,
		maxTurrets      = 6,
		turretEverySeconds = 120, -- one more turret allowed for each of these
	},
	logAI              = true,  -- one line per AI team at every wave: what it bought and why

	-- One line per side in the game log at every wave.
	logWaves           = true,
}

return cfg
