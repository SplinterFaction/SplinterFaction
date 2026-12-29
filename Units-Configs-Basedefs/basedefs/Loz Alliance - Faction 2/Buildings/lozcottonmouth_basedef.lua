--------------------------------------------------------------------------------
-- Cottonmouth: floating torpedo launcher, built only on water. It is the Jericho's.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	buildAngle                    = 2048,
	buildCostEnergy               = 0,
	buildCostMetal                = 450,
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
	description                   = "Floating Torpedo Launcher",
	energyStorage                 = 0,
	energyUse                     = 0,
	explodeAs                     = "mediumBuildingExplosionGeneric",
	floater                       = true,
	footprintX                    = 3,
	footprintZ                    = 3,
	iconType                      = "seatorpedot1",
	idleAutoHeal                  = 0.5,
	idleTime                      = 2200,
	maxDamage                     = 630,
	maxSlope                      = 60,
	maxWaterDepth                 = 5000,
	metalStorage                  = 0,
	minWaterDepth                 = 20,
	name                          = humanName,
	objectName                    = objectName,
	onlytargetcategory2           = "NOTAIR",
	onlytargetcategory3           = "NOTAIR",
	onlytargetcategory4           = "NOTAIR",
	onlytargetcategory5           = "NOTAIR",
	onlytargetcategory6           = "NOTAIR",
	radarDistance                 = 0,
	repairable                    = false,
	script                        = script,
	selfDestructAs                = "mediumBuildingExplosionGeneric",
	side                          = "CORE",
	sightDistance                 = 630,
	smoothAnim                    = true,
	unitname                      = unitName,
	useGroundDecal                = false,
	waterline                     = 1,
	workerTime                    = 0,
	yardMap                       = "ooo ooo ooo",

	sfxtypes = {
		explosiongenerators = { "custom:gdhcannon", "custom:needspower", "custom:blacksmoke" },
		pieceExplosionGenerators = { "deathceg3", "deathceg4" },
	},

	sounds = {
		underattack = "units_under_attack",
		select      = { "other/turretselect" },
	},

	weapons = {
		[1] = {
			badTargetCategory  = "BUILDING",
			def                = "torpedo",
			onlyTargetCategory = "SUBMARINE SHIP BUILDING GROUND",
		},
	},

	customParams = {
		ai_ignore             = 1, -- keeps it out of Survival and Warpath. The skirmish AI does build it, from a builder that is over water
		buildmenucategory     = "Naval",
		buildtimemultiplier   = 0.75,
		corpse                = "lozcottonmouth_dead",
		death_sounds          = "generic",
		factionname           = "Loz Alliance",
		floatbase             = 7,
		normaltex             = "unittextures/lozcottonmouth_normal.dds",
		RequireTech           = tech,
		ring_alwaysshow       = "false",
		ring_color            = "1,0,0,0.5",
		ring_divs             = "128",
		ring_linewidth        = "1",
		ring_radius           = "700",
		sightdistanceoverride = true,
		unitguide             = [[The Cottonmouth is the Loz Alliance's Tier 1 floating torpedo launcher, built only on water. Its torpedoes hit ships, submarines, buildings on the seabed and land units that try to walk across the bottom. It is the basic answer to submarines for a base on the water. Torpedoes cannot leave the water, so it does nothing against aircraft or targets on dry land.]],
		unitrole              = "Floating Torpedo Launcher",
		unitrole_sound        = "turret",
		unittype              = "building",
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
		name                    = "Torpedo",
		range                   = 700, -- a fixed launcher out-ranges the corvettes a little
		reloadtime              = 1,
		smokeTrail              = false,
		soundHit                = "subhitbomb",
		soundStart              = "torpedolaunch",
		startVelocity           = 100,
		tolerance               = 8000,
		tracks                  = true, -- it drops from the deck into the water, then homes; unguided it would dive past its target
		turnrate                = 20000,
		turret                  = true,
		waterweapon             = true,
		weaponAcceleration      = 25,
		weaponType              = "TorpedoLauncher",
		weaponVelocity          = 250,
		damage = {
			default = 250,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[A fast unguided torpedo that relies on its speed alone to intercept moving targets. The damage per hit is substantial and the reload is quick — sustained fire keeps the pressure on before the target can disengage.]],
		},
	},
}
