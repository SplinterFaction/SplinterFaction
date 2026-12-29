--------------------------------------------------------------------------------
-- Lancer: floating anti-air platform, built only on water. It is the Javelin's.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	buildAngle                    = 2048,
	buildCostEnergy               = 0,
	buildCostMetal                = 2000,
	builder                       = false,
	BuildingGroundDecalDecaySpeed = 0.9,
	BuildingGroundDecalSizeX      = 6,
	BuildingGroundDecalSizeY      = 6,
	BuildingGroundDecalType       = "factorygroundplate.dds",
	buildTime                     = 5,
	canAttack                     = true,
	canstop                       = "1",
	category                      = "BUILDING",
	collisionVolumeTest           = "1",
	description                   = "Floating Anti-Air Platform",
	energyStorage                 = 0,
	energyUse                     = 0,
	explodeAs                     = "mediumBuildingExplosionGeneric",
	floater                       = true,
	footprintX                    = 5,
	footprintZ                    = 5,
	iconType                      = "seaaat2",
	idleAutoHeal                  = 0.5,
	idleTime                      = 2200,
	maxDamage                     = 750,
	maxSlope                      = 60,
	maxWaterDepth                 = 5000,
	metalStorage                  = 0,
	minWaterDepth                 = 20,
	name                          = humanName,
	objectName                    = objectName,
	radarDistance                 = 0,
	repairable                    = false,
	script                        = script,
	selfDestructAs                = "mediumBuildingExplosionGeneric",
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
			def                = "rockets",
			onlyTargetCategory = "AIR",
		},
	},

	customParams = {
		ai_ignore             = 1, -- keeps it out of Survival and Warpath. The skirmish AI does build it, from a builder that is over water
		buildmenucategory     = "Naval",
		buildtimemultiplier   = 0.75,
		corpse                = "fedlancer_dead",
		death_sounds          = "generic",
		factionname           = "Federation of Kala",
		floatbase             = 7,
		normaltex             = "unittextures/fedlancer_normal.dds",
		RequireTech           = tech,
		sightdistanceoverride = true,
		unitguide             = [[The Lancer is the Federation's Tier 2 floating anti-air platform, built only on water. It fires the Javelin's long range missiles from a ship-style mount and covers a wide area of sea against bombers and torpedo aircraft. It can only fire at aircraft.]],
		unitrole              = "Floating Anti-Air",
		unitrole_sound        = "turret",
		unittype              = "building",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	rockets = {
		areaofeffect            = 200,
		avoidFeature            = false,
		avoidFriendly           = false,
		burnblow                = false,
		burst                   = 2,
		burstrate               = 0.5,
		canAttackGround         = false,
		cegTag                  = "gunshiptrail-optimized-longlasting",
		collideFeature          = false,
		collideFriendly         = false,
		dance                   = 150,
		energypershot           = 0,
		explosionGenerator      = [[custom:genericshellexplosion-large-purple]],
		fireStarter             = 70,
		flightTime              = 1,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		model                   = "neutralmissilex2.s3o",
		name                    = "Rockets",
		range                   = 1650,
		reloadtime              = 2,
		smokeTrail              = false,
		soundHit                = "explode5",
		soundStart              = "sabotlaunch",
		startVelocity           = 100,
		tolerance               = 8000,
		tracks                  = true,
		turnrate                = 100000,
		turret                  = true,
		weaponAcceleration      = 2000,
		weaponType              = "MissileLauncher",
		weaponVelocity          = 2000,
		damage = {
			default = 475,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = mediumExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = largeExplosion,
			weaponguide        = [[A very fast guided anti-air rocket that closes on aerial targets with little time for evasive action. The combination of high speed and reliable tracking makes it extremely difficult for aircraft to outrun or outmaneuver.]],
		},
	},
}
