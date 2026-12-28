--------------------------------------------------------------------------------
-- Hammerhead: attack submarine.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 2000,
	builder               = false,
	buildpic              = "fedhammerhead.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	-- a box around the hull alone (not the sail): the default sphere reached above the water
	collisionVolumeOffsets = [[0 -2.5 0]],
	collisionVolumeScales  = [[35 12 86]],
	collisionVolumeType    = "box",
	canPatrol             = true,
	canstop               = "1",
	category              = "SUBMARINE",
	description           = "Attack Submarine",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongeneric",
	floater               = false,
	footprintX            = 5,
	footprintZ            = 5,
	iconType              = "subt2",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 3,
	maxWaterDepth         = 5000,
	metalStorage          = 0,
	minWaterDepth         = 30,
	movementClass         = "SUB5",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "mediumexplosiongeneric",
	side                  = "CORE",
	sightDistance         = 750, -- a little more than its torpedo range
	smoothAnim            = true,
	sonarDistance         = 500,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 90,
	turninplacespeedlimit = 1,
	turnrate              = 400,
	unitname              = unitName,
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
		[1] = {
			badTargetCategory  = "BUILDING",
			def                = "torpedo",
			onlyTargetCategory = "SUBMARINE SHIP BUILDING GROUND",
		},
	},

	customParams = {
		ai_ignore         = 1, -- keeps it out of Survival's land waves. The skirmish AI does use it, as every armed ship (b_navy.lua)
		buildmenucategory = "Skirmish",
		corpse            = "fedhammerhead_dead",
		death_sounds      = "generic",
		factionname       = "Federation of Kala",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/fedhammerhead_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Hammerhead is the Federation's Tier 2 attack submarine, a fast ship killer with four bow tubes that fire in quick rotation. It runs fully under water, out of reach of every weapon except torpedoes. It is at its best running down cruisers and battleships that have outrun their torpedo escorts. It has no answer to aircraft torpedoes or to a screen of corvettes, so do not send it in alone against a mixed fleet.]],
		unitrole          = "Submarine",
		unittype          = "ship",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	torpedo = {
		avoidFeature            = false,
		avoidFriendly           = false,
		collideFeature          = false,
		collideFriendly         = false,
		energypershot           = 0,
		explosionGenerator      = [[custom:genericshellexplosion-small-orange]],
		flightTime              = 10,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		model                   = "neutralmissilex1.s3o",
		name                    = "Heavy Torpedo",
		range                   = 700,
		reloadtime              = 0.6,
		smokeTrail              = false,
		soundHit                = "subhitbomb",
		soundStart              = "torpedolaunch",
		startVelocity           = 100,
		tolerance               = 8000,
		tracks                  = true, -- it runs deep, so its torpedoes steer up to the target
		turnrate                = 12000,
		turret                  = true,
		waterweapon             = true,
		weaponAcceleration      = 25,
		weaponType              = "TorpedoLauncher",
		weaponVelocity          = 300,
		damage = {
			default = 600,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[Heavy homing torpedoes fired from four bow tubes in quick rotation. Fast enough to catch cruisers that try to turn away.]],
		},
	},
}
