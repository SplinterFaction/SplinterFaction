--------------------------------------------------------------------------------
-- Thresher: hover sub hunter.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.4,
	brakeRate             = 0.2,
	buildCostEnergy       = 0,
	buildCostMetal        = 1900,
	builder               = false,
	buildpic              = "fedthresher.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	canPatrol             = true,
	canstop               = "1",
	cantBeTransported     = true,
	category              = "HOVER",
	description           = "Hover Submarine Hunter",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongeneric",
	footprintX            = 4,
	footprintZ            = 4,
	iconType              = "hoverhuntert2",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 28,
	maxVelocity           = 3.7,
	metalStorage          = 0,
	movementClass         = "HOVER4",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND HOVER",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "mediumexplosiongeneric",
	side                  = "CORE",
	sightDistance         = 830,
	smoothAnim            = true,
	sonarDistance         = 600,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 45,
	turninplacespeedlimit = 10,
	turnrate              = 450,
	unitname              = unitName,
	workerTime            = 0,

	sfxtypes = {
		explosiongenerators = { "custom:gdhcannon", "custom:emptydirt", "custom:blacksmoke" },
		pieceExplosionGenerators = { "deathceg3", "deathceg4" },
	},

	sounds = {
		underattack = "units_under_attack",
		ok          = { "ack" },
		select      = { "unitselect" },
	},

	weapons = {
		[1] = {
			badTargetCategory  = "SHIP BUILDING",
			def                = "torpedo",
			onlyTargetCategory = "SUBMARINE SHIP BUILDING",
		},
		[2] = {
			badTargetCategory  = "SHIP BUILDING",
			def                = "torpedo",
			onlyTargetCategory = "SUBMARINE SHIP BUILDING",
		},
	},

	customParams = {
		ai_ignore         = 1, -- keeps it out of Survival's land waves; the skirmish AI does not use hovers yet
		buildmenucategory = "Support",
		death_sounds      = "generic",
		factionname       = "Federation of Kala",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/fedthresher_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Thresher is the Federation's Tier 2 hover sub hunter. Its two twin mounts of homing torpedoes out-range every attack submarine, and since torpedoes are never aimed at a hover, submarines have no answer to it at all. It has no gun, so anything that carries one can kill it in safety: frigates, destroyers, other hovers and every land unit. Send it in to clear the water of submarines, with an escort.]],
		unitrole          = "Hover Sub Hunter",
		unittype          = "hover",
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
		name                    = "Homing Torpedo",
		range                   = 800,
		reloadtime              = 1.2,
		smokeTrail              = false,
		soundHit                = "subhitbomb",
		soundStart              = "torpedolaunch",
		startVelocity           = 100,
		tolerance               = 8000,
		tracks                  = true,
		turnrate                = 20000,
		turret                  = true,
		waterweapon             = true,
		weaponAcceleration      = 25,
		weaponType              = "TorpedoLauncher",
		weaponVelocity          = 320,
		damage = {
			default = 390,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[A homing torpedo from a trainable twin mount. It reaches farther than any Tier 2 submarine can shoot and follows a boat that turns away. It cannot be aimed at hovers or at anything on land.]],
		},
	},
}
