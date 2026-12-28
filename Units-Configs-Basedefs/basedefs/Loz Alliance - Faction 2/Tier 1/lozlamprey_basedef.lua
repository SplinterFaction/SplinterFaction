--------------------------------------------------------------------------------
-- Lamprey: light submarine.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 250,
	builder               = false,
	buildpic              = "lozlamprey.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	-- a box around the hull alone (not the sail): the default sphere reached above the water
	collisionVolumeOffsets = [[0 -0.9 0.5]],
	collisionVolumeScales  = [[22 10 47]],
	collisionVolumeType    = "box",
	canPatrol             = true,
	canstop               = "1",
	category              = "SUBMARINE",
	description           = "Light Submarine",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongenericgreen",
	floater               = false,
	footprintX            = 3,
	footprintZ            = 3,
	iconType              = "subt1",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 2.8,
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
	selfDestructAs        = "mediumexplosiongenericgreen",
	side                  = "CORE",
	sightDistance         = 550, -- a little more than its torpedo range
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
		corpse            = "lozlamprey_dead",
		death_sounds      = "generic",
		factionname       = "Loz Alliance",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/lozlamprey_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Lamprey is the Loz Alliance's Tier 1 light submarine. It is slower than its Federation rival and fires one large torpedo at a time, but each hit is heavy and its personal shield soaks up the first return fire. It runs fully under water, where guns, lasers and missiles cannot reach it. Only torpedoes can. Use it to ambush corvettes, construction ships and anything on the seabed.]],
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
		explosionGenerator      = "custom:genericshellexplosion-small",
		flightTime              = 10,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		model                   = "neutralmissilex1.s3o",
		name                    = "Heavy Torpedo",
		range                   = 500,
		reloadtime              = 4,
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
		weaponVelocity          = 240,
		damage = {
			default = 700,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[One large unguided torpedo from the single bow tube. It hits far harder than a corvette torpedo but takes four seconds to reload.]],
		},
	},
}
