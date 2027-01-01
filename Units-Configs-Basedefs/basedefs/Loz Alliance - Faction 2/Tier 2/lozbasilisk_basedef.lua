--------------------------------------------------------------------------------
-- Basilisk: hover ship killer.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.4,
	brakeRate             = 0.2,
	buildCostEnergy       = 0,
	buildCostMetal        = 2600,
	builder               = false,
	buildpic              = "lozbasilisk.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	canPatrol             = true,
	canstop               = "1",
	cantBeTransported     = true,
	category              = "HOVER",
	description           = "Hover Ship Killer",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongenericgreen",
	footprintX            = 4,
	footprintZ            = 4,
	iconType              = "hoverartilleryt2",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 28,
	maxVelocity           = 2.85,
	metalStorage          = 0,
	movementClass         = "HOVER4",
	name                  = humanName,
	noChaseCategory       = "AIR",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "mediumexplosiongenericgreen",
	side                  = "CORE",
	sightDistance         = 750,
	smoothAnim            = true,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 45,
	turninplacespeedlimit = 10,
	turnrate              = 360,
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
			badTargetCategory  = "BUILDING GROUND HOVER",
			def                = "lance",
			onlyTargetCategory = "SHIP BUILDING GROUND HOVER",
		},
	},

	customParams = {
		ai_ignore         = 1, -- keeps it out of Survival's land waves; the skirmish AI does not use hovers yet
		buildmenucategory = "Support",
		death_sounds      = "generic",
		factionname       = "Loz Alliance",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/lozbasilisk_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Basilisk is the Loz Alliance's Tier 2 hover ship killer. Its single rail lance hits ships harder than anything else of its size, from beyond the reach of a Colossus. Its hull is very thin for the price, so it wins at a distance and loses as soon as a warship gets close: fire, back away, fire again. It cannot see as far as it shoots, so bring scouts. It fires at land units and buildings too, but cannot touch submarines or aircraft.]],
		unitrole          = "Hover Ship Killer",
		unittype          = "hover",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	lance = {
		avoidFeature            = false,
		avoidFriendly           = false,
		collideFeature          = false,
		collideFriendly         = false,
		coreThickness           = 0.3,
		duration                = 0.25,
		energypershot           = 0,
		explosionGenerator      = "custom:genericshellexplosion-medium-blue",
		fallOffRate             = 0,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		minintensity            = 1,
		name                    = "Rail Lance",
		range                   = 1300,
		reloadtime              = 6.5,
		rgbColor                = "0 0 1",
		rgbColor2               = "1 1 1",
		soundStart              = "lozroach-maingun",
		texture1                = "shot",
		texture2                = "empty",
		thickness               = 16,
		tolerance               = 1000,
		turret                  = true,
		weaponTimer             = 1,
		weaponType              = "LaserCannon",
		weaponVelocity          = 2000,
		damage = {
			default = 3500,
		},
		customparams = {
			expl_light_color   = blue,
			expl_light_life    = mediumExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = mediumExplosion,
			weaponguide        = [[A long railgun that puts everything into one shot, then reloads slowly. It out-ranges the guns of most destroyers. The Basilisk cannot see that far by itself, so it needs another unit to spot for it.]],
		},
	},
}
