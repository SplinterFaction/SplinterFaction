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
	respawnSeconds     = 20,
	-- Menu categories (customParams.buildmenucategory, lower case) of the
	-- structures a commander may build. Everything else is refused.
	allowedCategories  = { combat = true, utility = true },
	allowNames         = { healstation = true },   -- allowed whatever their category
	denyNames          = {},                       -- refused whatever their category

	-- Roster ------------------------------------------------------------------
	-- Units never offered by the spawner (matched as a plain substring).
	rosterExclude      = {},
	airInRoster        = true,  -- the spawner also offers the air plant's units

	-- A builder on the spawner's menu is a roster unit like any other: it walks
	-- the lane with the wave, and on the way it reclaims the wrecks it passes
	-- and repairs what it can, on its own.

	-- Teams run by an AI buy for their roster on their own, so that a match
	-- can be watched or run headless. This is a test aid, not an opponent.
	aiAutoBuy          = true,

	-- One line per side in the game log at every wave.
	logWaves           = true,
}

return cfg
