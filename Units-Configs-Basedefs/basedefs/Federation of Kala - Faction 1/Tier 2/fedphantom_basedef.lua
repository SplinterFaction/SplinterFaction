--------------------------------------------------------------------------------
-- Phantom: cloaking support ship.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 2500,
	builder               = false,
	buildpic              = "fedphantom.png",
	buildTime             = 5,
	canAttack             = false,
	cancloak              = true,
	canGuard              = true,
	canMove               = true,
	canPatrol             = true,
	canstop               = "1",
	category              = "SHIP",
	cloakCost             = 0,
	cloakCostMoving       = 0,
	decloakOnFire         = false,
	decloakSpherical      = true,
	description           = "Area Cloak Support Ship",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongeneric",
	floater               = true,
	footprintX            = 5,
	footprintZ            = 5,
	iconType              = "shipsupportt2",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	initCloaked           = true,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 2.8,
	maxWaterDepth         = 5000,
	metalStorage          = 0,
	minCloakDistance      = 50,
	minWaterDepth         = 25,
	movementClass         = "SHIP5",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "mediumexplosiongeneric",
	side                  = "CORE",
	sightDistance         = 600,
	smoothAnim            = true,
	sonarDistance         = 500,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 90,
	turninplacespeedlimit = 1,
	turnrate              = 350,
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
		ai_ignore                   = 1, -- keeps it out of Survival's land waves. The skirmish AI does use it, as every armed ship (b_navy.lua)
		area_cloak                  = 1, -- can this unit emit a cloaking field?
		area_cloak_decloak_distance = 50, -- how close an enemy must come to decloak a unit in the field
		area_cloak_draw             = true,
		area_cloak_grow_rate        = 200, -- how fast the field grows when turned on
		area_cloak_init             = true, -- field is on the moment the ship is built
		area_cloak_radius           = 350, -- size of the field
		area_cloak_self             = true, -- the field cloaks the Phantom too
		area_cloak_shrink_rate      = 200, -- how fast it shrinks when turned off
		area_cloak_upkeep           = 0, -- energy cost of keeping the field up
		buildmenucategory           = "Support",
		corpse                      = "fedphantom_dead",
		death_sounds                = "generic",
		factionname                 = "Federation of Kala",
		needed_cover                = 2,
		nofriendlyfire              = "1",
		normaltex                   = "unittextures/fedphantom_normal.dds",
		RequireTech                 = tech,
		supply_cost                 = 1,
		unitguide                   = [[The Phantom is the Federation's Tier 2 support ship. It carries no weapons. It projects a cloaking field that hides itself and every friendly unit near it, ships and submarines alike, until an enemy comes close enough to see through it. A fleet under a Phantom cannot be targeted from range, and submarines under one are hidden even from units that could otherwise fire at them. The field does nothing against an enemy that sails right up to it, and the Phantom itself is fragile: lose it and the whole fleet is in plain view.]],
		unitrole                    = "Support Ship",
		unittype                    = "ship",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {
}
