--------------------------------------------------------------------------------
-- Orca: bombardment submarine.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 7000,
	builder               = false,
	buildpic              = "fedorca.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	-- a box around the hull alone (not the sail): the default sphere reached above the water
	collisionVolumeOffsets = [[0 -4 -1.7]],
	collisionVolumeScales  = [[47 16 121]],
	collisionVolumeType    = "box",
	canPatrol             = true,
	canstop               = "1",
	category              = "SHIP SUBMARINE",
	description           = "Bombardment Submarine",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "largeexplosiongeneric",
	floater               = false,
	footprintX            = 7,
	footprintZ            = 7,
	iconType              = "subt3",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 2.2,
	maxWaterDepth         = 5000,
	metalStorage          = 0,
	minWaterDepth         = 30,
	movementClass         = "SUB7",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "largeexplosiongeneric",
	side                  = "CORE",
	sightDistance         = 700,
	smoothAnim            = true,
	sonarDistance         = 500,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 90,
	turninplacespeedlimit = 1,
	turnrate              = 250,
	unitname              = unitName,
	waterline             = 8,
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
			badTargetCategory  = "GROUND",
			def                = "missile",
			onlyTargetCategory = "GROUND BUILDING HOVER",
		},
	},

	customParams = {
		ai_ignore         = 1, -- keeps it out of Survival's land waves. The skirmish AI does use it, as every armed ship (b_navy.lua)
		buildmenucategory = "Artillery",
		corpse            = "fedorca_dead",
		death_sounds      = "generic",
		factionname       = "Federation of Kala",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/fedorca_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Orca is the Federation's Tier 3 bombardment submarine. It travels under water, out of reach of everything but torpedoes, and carries four heavy missiles for targets on land and for floating buildings. To fire it must come to the surface and open its hatches, and for as long as it stays up it can be shot like any ship. It surfaces by itself when a target is in range and dives again a few seconds after the last one is gone. It has no torpedoes and no defense against ships or aircraft: bring escorts, strike a shore position, and leave.]],
		unitrole          = "Bombardment Submarine",
		unittype          = "ship",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	missile = {
		areaOfEffect            = 150,
		avoidFeature            = false,
		avoidFriendly           = false,
		burst                   = 4,
		burstrate               = 0.4,
		cegTag                  = "emissiletanktrail-optimized",
		collideFeature          = false,
		collideFriendly         = false,
		craterBoost             = 0,
		craterMult              = 0,
		edgeEffectiveness       = 0.5,
		explosionGenerator      = "custom:genericshellexplosion-medium",
		fireSubmersed           = true,
		flightTime              = 9,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		model                   = "neutralmissilex1.s3o",
		name                    = "Shore Bombardment Missile",
		range                   = 1500,
		reloadtime              = 14,
		smokeTrail              = false,
		soundHit                = "mediumcannonhit",
		soundStart              = "missile_launch1",
		startVelocity           = 150,
		tolerance               = 9000,
		tracks                  = true, -- guided: unguided, they flew about 700 past the target
		turnRate                = 30000,
		turret                  = true,
		weaponAcceleration      = 100,
		weaponTimer             = 1.5, -- seconds of straight climb before it turns over
		weaponType              = "StarburstLauncher",
		weaponVelocity          = 700,
		damage = {
			default = 1500,
		},
		customparams = {
			expl_light_color   = orange,
			expl_light_life    = mediumExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = mediumExplosion,
			weaponguide        = [[Four heavy missiles launched from the silos in the Orca's back, at targets on land or floating on the water. The Orca has to surface and open its hatches to fire them, and reloading takes fourteen seconds.]],
		},
	},
}
