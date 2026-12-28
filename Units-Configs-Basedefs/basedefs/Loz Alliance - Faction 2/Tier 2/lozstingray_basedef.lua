--------------------------------------------------------------------------------
-- Stingray: attack submarine.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 2000,
	builder               = false,
	buildpic              = "lozstingray.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	-- a box around the hull alone (not the sail): the default sphere reached above the water
	collisionVolumeOffsets = [[0 -2.5 0]],
	collisionVolumeScales  = [[58 11 80]],
	collisionVolumeType    = "box",
	canPatrol             = true,
	canstop               = "1",
	category              = "SUBMARINE",
	description           = "Attack Submarine",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongenericgreen",
	floater               = false,
	footprintX            = 6,
	footprintZ            = 6,
	iconType              = "subt2",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 1.8,
	maxWaterDepth         = 5000,
	metalStorage          = 0,
	minWaterDepth         = 30,
	movementClass         = "SUB6",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "mediumexplosiongenericgreen",
	side                  = "CORE",
	sightDistance         = 780, -- a little more than its torpedo range
	smoothAnim            = true,
	sonarDistance         = 500,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 90,
	turninplacespeedlimit = 1,
	turnrate              = 300,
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
		corpse            = "lozstingray_dead",
		death_sounds      = "generic",
		factionname       = "Loz Alliance",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/lozstingray_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Stingray is the Loz Alliance's Tier 2 attack submarine. It is slow, but it opens a fight with a spread of six heavy torpedoes that can cripple a cruiser before it answers, and then needs eight seconds to reload. It runs fully under water, out of reach of every weapon except torpedoes, and carries the Loz personal shield. Strike, then pull back behind the fleet while the tubes reload.]],
		unitrole          = "Submarine",
		unittype          = "ship",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	torpedo = {
		avoidFeature            = false,
		avoidFriendly           = false,
		burst                   = 6,
		burstrate               = 0.15,
		collideFeature          = false,
		collideFriendly         = false,
		energypershot           = 0,
		explosionGenerator      = "custom:genericshellexplosion-small",
		flightTime              = 10,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		model                   = "neutralmissilex1.s3o",
		name                    = "Salvo Torpedo",
		range                   = 750,
		reloadtime              = 8,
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
		weaponVelocity          = 280,
		damage = {
			default = 900,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[Six heavy homing torpedoes loosed in one spread from the wing tubes, then a long reload. Most of the Stingray's worth is in that first salvo.]],
		},
	},
}
