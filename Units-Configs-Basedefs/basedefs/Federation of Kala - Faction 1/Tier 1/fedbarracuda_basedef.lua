--------------------------------------------------------------------------------
-- Barracuda: light submarine.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 250,
	builder               = false,
	buildpic              = "fedbarracuda.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	-- a box around the hull alone (not the sail): the default sphere reached above the water
	collisionVolumeOffsets = [[0 -1.8 -0.3]],
	collisionVolumeScales  = [[18 7 47]],
	collisionVolumeType    = "box",
	canPatrol             = true,
	canstop               = "1",
	category              = "SUBMARINE",
	description           = "Light Submarine",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongeneric",
	floater               = false,
	footprintX            = 3,
	footprintZ            = 3,
	iconType              = "subt1",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 3.6,
	maxWaterDepth         = 5000,
	metalStorage          = 0,
	minWaterDepth         = 30,
	movementClass         = "SUB3",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "mediumexplosiongeneric",
	side                  = "CORE",
	sightDistance         = 550, -- a little more than its torpedo range
	smoothAnim            = true,
	sonarDistance         = 500,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 90,
	turninplacespeedlimit = 1,
	turnrate              = 500,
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
		corpse            = "fedbarracuda_dead",
		death_sounds      = "generic",
		factionname       = "Federation of Kala",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/fedbarracuda_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Barracuda is the Federation's Tier 1 light submarine: cheap, quick and armed only with torpedoes. It runs fully under water, where guns, lasers and missiles cannot reach it. Only torpedoes can. It is built to hunt in packs, picking off corvettes, construction ships and anything on the seabed, then leaving before torpedo boats arrive. Its hull is thin, so a Snake or a Cottonmouth kills it quickly.]],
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
		name                    = "Light Torpedo",
		range                   = 500,
		reloadtime              = 1.5,
		smokeTrail              = false,
		soundHit                = "subhitbomb",
		soundStart              = "torpedolaunch",
		startVelocity           = 100,
		tolerance               = 8000,
		tracks                  = false,
		turnrate                = 30000,
		turret                  = true,
		waterweapon             = true,
		weaponAcceleration      = 25,
		weaponType              = "TorpedoLauncher",
		weaponVelocity          = 260,
		damage = {
			default = 300,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[A light unguided torpedo with a quick reload. One does little to a frigate; a pack of Barracudas firing together is another matter.]],
		},
	},
}
