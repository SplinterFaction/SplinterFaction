--------------------------------------------------------------------------------
-- Broodmother: drone carrier.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 9000,
	builder               = false,
	buildpic              = "lozbroodmother.png",
	buildTime             = 5,
	canAttack             = false,
	canGuard              = true,
	canMove               = true,
	canPatrol             = true,
	canstop               = "1",
	category              = "SHIP",
	description           = "Drone Carrier",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "hugeExplosionGeneric",
	floater               = true,
	footprintX            = 9,
	footprintZ            = 9,
	iconType              = "shipcarriert3",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 1.3,
	maxWaterDepth         = 5000,
	metalStorage          = 0,
	minWaterDepth         = 25,
	movementClass         = "SHIP9",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "hugeExplosionGeneric",
	side                  = "CORE",
	sightDistance         = 1000,
	smoothAnim            = true,
	sonarDistance         = 500,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 90,
	turninplacespeedlimit = 1,
	turnrate              = 160,
	unitname              = unitName,
	waterline             = 2,
	workerTime            = 0,

	sfxtypes = {
		explosiongenerators = { "custom:factorysparks", "custom:emptydirt", "custom:blacksmoke" },
		pieceExplosionGenerators = { "deathceg3", "deathceg4" },
	},

	sounds = {
		underattack = "units_under_attack",
		ok          = { "ack" },
		select      = { "unitselect" },
	},

	weapons = {
	},

	customParams = {
		ai_ignore         = 1, -- the skirmish AIs do not know how to use it
		buildmenucategory = "Support",
		corpse            = "lozbroodmother_dead",
		death_sounds      = "generic",
		drone_count       = 8,
		drone_range       = 1100, -- enemies this close to the carrier are attacked
		drone_rebuild     = 40, -- seconds to rebuild one lost drone (one at a time)
		drone_unit        = "lozmidge",
		factionname       = "Loz Alliance",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/lozbroodmother_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Broodmother is the Loz Alliance's Tier 3 drone carrier. It has no guns. Its hive holds eight Midge drones that launch by themselves at any enemy on or above the water or on the shore within its engagement range, and fly home to their cells when the fight is over. Lost drones are regrown aboard for free, one at a time, but slowly: a carrier that has lost its whole brood needs minutes to recover. The drones cannot be given orders and they die with the carrier, so the answer to a Broodmother is to shoot down its drones with anti-air and then sink it. Drones cannot reach submarines. It is slower than its Federation rival and carries the Loz personal shield.]],
		unitrole          = "Drone Carrier",
		unittype          = "ship",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {
}
