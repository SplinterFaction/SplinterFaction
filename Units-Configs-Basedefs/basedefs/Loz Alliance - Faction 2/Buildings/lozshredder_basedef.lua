--------------------------------------------------------------------------------
-- Shredder: floating anti-air platform, built only on water. It is the Rattlesnake's.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	buildAngle                    = 8192,
	buildCostEnergy               = 0,
	buildCostMetal                = 2000,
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
	description                   = "Floating Anti-Air Platform",
	energyStorage                 = 0,
	energyUse                     = 0,
	explodeAs                     = "largeBuildingExplosionGenericRed",
	floater                       = true,
	footprintX                    = 5,
	footprintZ                    = 5,
	iconType                      = "seaaat2",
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
	selfDestructAs                = "largeBuildingExplosionGenericRed",
	side                          = "CORE",
	sightDistance                 = 500,
	smoothAnim                    = true,
	unitname                      = unitName,
	useGroundDecal                = false,
	waterline                     = 1,
	workerTime                    = 0,
	yardMap                       = "ooooo ooooo ooooo ooooo ooooo",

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
			def                = "flakcannon",
			onlyTargetCategory = "AIR",
		},
	},

	customParams = {
		ai_ignore           = 1, -- keeps it out of Survival and Warpath. The skirmish AI does build it, from a builder that is over water
		buildmenucategory   = "Naval",
		buildtimemultiplier = 0.75,
		corpse              = "lozshredder_dead",
		death_sounds        = "generic",
		factionname         = "Loz Alliance",
		floatbase           = 7,
		needed_cover        = 5,
		normaltex           = "unittextures/lozshredder_normal.dds",
		RequireTech         = tech,
		unitguide           = [[The Shredder is the Loz Alliance's Tier 2 floating anti-air platform, built only on water. It fires the Rattlesnake's high explosive flak from an armoured tub and covers a wide area of sea against bombers and torpedo aircraft. It can only fire at aircraft.]],
		unitrole            = "Floating Anti-Air",
		unitrole_sound      = "turret",
		unittype            = "building",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	flakcannon = {
		AreaOfEffect       = 200,
		avoidFeature       = false,
		avoidFriendly      = false,
		burnblow           = true,
		canAttackGround    = false,
		collideFeature     = false,
		collideFriendly    = false,
		coreThickness      = 0.5,
		duration           = 0.05,
		edgeEffectiveness  = 1,
		energypershot      = 0,
		explosionGenerator = [[custom:genericshellexplosion-large-purple]],
		fallOffRate        = 1,
		fireStarter        = 50,
		impulseFactor      = 0,
		minintensity       = "1",
		model              = "projectile/projectilepurple.s3o",
		name               = "High Explosive Flak Cannon",
		predictboost       = 0.3,
		range              = 1650,
		reloadtime         = 3,
		rgbColor           = "1 0.5 0",
		rgbColor2          = "1 1 1",
		size               = 6,
		soundhit           = "Explosion Fireworks_01",
		soundstart         = "Assault Rifle Shot_05",
		soundTrigger       = false,
		tolerance          = 7500,
		turret             = true,
		WeaponType         = "Cannon",
		weaponVelocity     = 5000,
		damage = {
			default = 1425,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = mediumExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = largeExplosion,
			weaponguide        = [[A high-explosive flak cannon that fires self-detonating rounds into the airspace, creating a large lethal fragment cloud on detonation. The enormous area of effect and high damage per shot make it one of the most dangerous anti-air emplacements in the game.]],
		},
	},
}
