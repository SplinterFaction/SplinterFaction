--------------------------------------------------------------------------------
-- Firefly: hover anti-air.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.4,
	brakeRate             = 0.2,
	buildCostEnergy       = 0,
	buildCostMetal        = 1600,
	builder               = false,
	buildpic              = "lozfirefly.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	canPatrol             = true,
	canstop               = "1",
	cantBeTransported     = true,
	category              = "HOVER",
	description           = "Hover Anti-Air",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongenericgreen",
	footprintX            = 4,
	footprintZ            = 4,
	iconType              = "hoveraat2",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 28,
	maxVelocity           = 3.2,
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
	sightDistance         = 900,
	smoothAnim            = true,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 45,
	turninplacespeedlimit = 10,
	turnrate              = 390,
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
			def                = "lightningcannon",
			onlyTargetCategory = "AIR",
		},
	},

	customParams = {
		ai_ignore         = 1, -- keeps it out of Survival's land waves; the skirmish AI does not use hovers yet
		buildmenucategory = "Support",
		death_sounds      = "generic",
		factionname       = "Loz Alliance",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/lozfirefly_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Firefly is the Loz Alliance's Tier 2 hover anti-air escort. Land-based anti-air has to stop at the shore, so a group of hovers brings its own. Its lightning is as good for the price as the Arbiter's and never misses, but the hull is much thinner. It cannot fire at anything that is not in the air. Keep it in the middle of the group.]],
		unitrole          = "Hover Anti-Air",
		unittype          = "hover",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	lightningcannon = {
		avoidFeature            = false,
		avoidFriendly           = false,
		beamTTL                 = 1,
		collideFeature          = false,
		collideFriendly         = false,
		duration                = 1,
		edgeeffectiveness       = 1,
		energypershot           = 0,
		explosionGenerator      = [[custom:genericshellexplosion-electric-small]],
		impulseBoost            = 0,
		impulseFactor           = 0,
		intensity               = 24,
		interceptedByShieldType = 4,
		laserFlareSize          = 1,
		name                    = "Electrical Strike Cannon",
		noSelfDamage            = true,
		range                   = 900,
		reloadtime              = 0.66667,
		rgbColor                = "0.65 0.2 1",
		rgbColor2               = "1 1 1",
		soundStart              = "lozscorpion-maingun",
		soundtrigger            = true,
		texture1                = "lightning",
		thickness               = 1.5,
		turret                  = true,
		WeaponType              = "LightningCannon",
		weaponVelocity          = 400,
		damage = {
			default = 470,
		},
		customparams = {
			expl_light_color   = orange,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[A storm emitter that lashes aircraft with lightning. It cannot miss, and each strike lands its full charge at once.]],
		},
	},
}
