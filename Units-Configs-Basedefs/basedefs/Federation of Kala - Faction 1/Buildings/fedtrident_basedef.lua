--------------------------------------------------------------------------------
-- Trident: floating anti-ship battery, built only on water. It is the Guardian's.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	buildAngle                    = 8192,
	buildCostEnergy               = 0,
	buildCostMetal                = 15000,
	builder                       = false,
	BuildingGroundDecalDecaySpeed = 0.9,
	BuildingGroundDecalSizeX      = 8,
	BuildingGroundDecalSizeY      = 8,
	BuildingGroundDecalType       = "factorygroundplate.dds",
	buildpic                      = "eheavyturret2.png",
	buildTime                     = 5,
	canAttack                     = true,
	canstop                       = "1",
	category                      = "BUILDING",
	description                   = "Floating Anti-Ship Battery",
	energyStorage                 = 0,
	energyUse                     = 0,
	explodeAs                     = "hugeBuildingExplosionGenericRed",
	floater                       = true,
	footprintX                    = 7,
	footprintZ                    = 7,
	iconType                      = "seadefenset3",
	idleAutoHeal                  = 0.5,
	idleTime                      = 2200,
	maxDamage                     = 1200,
	maxSlope                      = 60,
	maxWaterDepth                 = 5000,
	metalStorage                  = 0,
	minWaterDepth                 = 20,
	name                          = humanName,
	objectName                    = objectName,
	radarDistance                 = 0,
	repairable                    = false,
	script                        = script,
	selfDestructAs                = "hugeBuildingExplosionGenericRed",
	side                          = "CORE",
	sightDistance                 = 1000,
	smoothAnim                    = true,
	unitname                      = unitName,
	useGroundDecal                = false,
	waterline                     = 1,
	workerTime                    = 0,
	yardMap                       = [[ooooooo ooooooo ooooooo ooooooo ooooooo ooooooo ooooooo]],

	sfxtypes = {
		explosiongenerators = { "custom:gdhcannon", "custom:needspower", "custom:burnblack" },
		pieceExplosionGenerators = { "deathceg3", "deathceg4" },
	},

	sounds = {
		underattack = "units_under_attack",
		select      = { "other/turretselect" },
	},

	weapons = {
		[1] = {
			def                = "plasmacannon",
			onlyTargetCategory = "SHIP",
		},
	},

	customParams = {
		ai_ignore         = 1, -- keeps it out of Survival and Warpath. The skirmish AI does build it, from a builder that is over water
		buildmenucategory = "Naval",
		corpse            = "fedtrident_dead",
		death_sounds      = "generic",
		factionname       = "Federation of Kala",
		floatbase         = 9,
		needed_cover      = 5,
		normaltex         = "unittextures/fedtrident_normal.dds",
		RequireTech       = tech,
		ring_alwaysshow   = "false",
		ring_color        = "1,0,0,0.5",
		ring_divs         = "128",
		ring_linewidth    = "1",
		ring_radius       = "1200",
		unitguide         = [[The Trident is the Federation's Tier 3 floating anti-ship battery, built only on water. Its twin heavy plasma cannons fire only at surface ships: never at land units, buildings, submarines or aircraft. It makes a stretch of sea very costly for a fleet to enter, but cruisers and the Leviathan out-range it, and so does the Kraken's siege torpedo.]],
		unitrole          = "Floating Anti-Ship Battery",
		unitrole_sound    = "turret",
		unittype          = "building",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	plasmacannon = {
		AreaOfEffect            = 250,
		avoidFeature            = false,
		avoidFriendly           = false,
		collideFeature          = false,
		collideFriendly         = false,
		edgeEffectiveness       = 0.1,
		energypershot           = 0,
		explosionGenerator      = [[custom:genericshellexplosion-large-orange]],
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		model                   = "projectile/projectileorange1-5x.s3o",
		name                    = "Plasma Cannon",
		projectiles             = 1,
		range                   = 1200,
		reloadtime              = 8,
		size                    = 16,
		soundHit                = "mediumcannonhit",
		soundStart              = "guardian-single-shot",
		soundTrigger            = true,
		tolerance               = 8000,
		turret                  = true,
		weaponTimer             = 1,
		weaponType              = "Cannon",
		weaponVelocity          = 400,
		damage = {
			default = 3500,
		},
		customparams = {
			expl_light_color   = orange,
			expl_light_life    = hugeExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = hugeExplosion,
			weaponguide        = [[A high-damage plasma cannon designed to deny and control areas of the battlefield rather than pick off individual targets. The devastating blast radius more than justifies the lengthy reload time between shots.]],
		},
	},
}
