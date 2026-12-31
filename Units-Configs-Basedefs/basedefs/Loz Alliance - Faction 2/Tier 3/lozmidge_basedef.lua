--------------------------------------------------------------------------------
-- Midge: the Broodmother's drone.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration      = 0.45,
	airStrafe         = false,
	brakeRate         = 0.1,
	buildCostEnergy   = 0,
	buildCostMetal    = 100,
	builder           = false,
	buildpic          = "lozmidge.png",
	buildTime         = 2.5,
	canAttack         = true,
	canFly            = true,
	canGuard          = true,
	canLoopbackAttack = true,
	canMove           = true,
	canPatrol         = true,
	canstop           = true,
	category          = "AIR",
	collide           = false,
	crashDrag         = 0.005,
	cruiseAlt         = 90,
	description       = "Carrier Drone",
	energyMake        = 0,
	energyStorage     = 0,
	energyUse         = 0,
	explodeAs         = "smallExplosionGenericRed",
	floater           = true,
	footprintX        = 1,
	footprintZ        = 1,
	hoverAttack       = false,
	iconType          = "airaat1",
	idleAutoHeal      = 0.5,
	idleTime          = 2200,
	maxAcc            = 2,
	maxAileron        = 0.05, -- tight turning: a drone stays over its target instead of swinging wide like a fighter
	maxBank           = 0.9, -- tight turning: a drone stays over its target instead of swinging wide like a fighter
	maxDamage         = 670,
	maxElevator       = 0.045, -- tight turning: a drone stays over its target instead of swinging wide like a fighter
	maxPitch          = 0.7, -- tight turning: a drone stays over its target instead of swinging wide like a fighter
	maxRudder         = 0.012, -- tight turning: a drone stays over its target instead of swinging wide like a fighter
	maxSlope          = 90,
	maxVelocity       = 8,
	maxWaterDepth     = 0,
	metalStorage      = 0,
	name              = humanName,
	objectName        = objectName,
	repairable        = false,
	script            = script,
	selfDestructAs    = "smallExplosionGenericRed",
	side              = "CORE",
	sightDistance     = 500,
	smoothAnim        = true,
	stealth           = false,
	transportbyenemy  = false,
	turnRadius        = 20, -- tight turning: a drone stays over its target instead of swinging wide like a fighter
	turnRate          = 5,
	unitname          = unitName,
	upright           = true,
	useSmoothMesh     = true,
	verticalSpeed     = 3.8,
	wingAngle         = 0.075,
	wingDrag          = 0.062,
	workerTime        = 0,

	sfxtypes = {
		explosiongenerators = { "custom:jetstrail", "custom:blacksmoke" },
		pieceExplosionGenerators = { "deathceg3", "deathceg4" },
	},

	sounds = {
		underattack = "units_under_attack",
		ok          = { "ack" },
		select      = { "unitselect" },
	},

	weapons = {
		[1] = {
			def                = "laser",
			mainDir            = "0 0 1",
			maxAngleDif        = 200,
			onlyTargetCategory = "AIR SHIP GROUND BUILDING HOVER",
		},
	},

	customParams = {
		ai_ignore         = 1,
		buildmenucategory = "Skirmish",
		death_sounds      = "generic",
		factionname       = "Loz Alliance",
		hpoverride        = 450, -- hull points, set here directly because a drone has no real price
		no_kill_reward    = 1, -- game_researchpoints_ledger.lua
		nofriendlyfire    = "1",
		normaltex         = "unittextures/lozmidge_normal.dds",
		RequireTech       = tech,
		trail_width       = "3.5",
		unitguide         = [[The Midge is the Broodmother's drone, a tiny unmanned flier. It launches by itself when an enemy comes inside the carrier's engagement range, attacks ships, aircraft, buildings and land units, and returns to its cell when nothing is left to shoot at. It takes no orders, is regrown for free aboard the carrier, leaves no wreck and is worth no Research Points to whoever shoots it down.]],
		unitrole          = "Drone",
		unittype          = "air",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	laser = {
		avoidFeature            = false,
		avoidFriendly           = false,
		canAttackGround         = true,
		cegTag                  = "railgun",
		collideFeature          = false,
		collideFriendly         = false,
		coreThickness           = 0.25,
		duration                = 0.1,
		edgeEffectiveness       = 1,
		energypershot           = 0,
		explosionGenerator      = [[custom:genericshellexplosion-small-orange]],
		fallOffRate             = 0,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		name                    = "Drone Sting Laser",
		range                   = 420,
		reloadtime              = 0.9,
		rgbColor                = "1 0 0",
		rgbColor2               = "1 1 1",
		soundStart              = "Sci Fi Blaster 1",
		texture1                = "megaparticle",
		texture2                = "empty",
		thickness               = 8,
		tolerance               = 10000,
		turret                  = true,
		weaponTimer             = 1,
		weaponType              = "LaserCannon",
		weaponVelocity          = 3000,
		damage = {
			default = 140,
		},
		customparams = {
			expl_light_color   = red,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[A light sting laser. One drone is a nuisance; a full brood of eight strips the escorts off a fleet.]],
		},
	},

	railgun = {
		avoidFeature            = false,
		avoidFriendly           = false,
		canAttackGround         = false,
		cegTag                  = "railgun",
		collideFeature          = false,
		collideFriendly         = false,
		coreThickness           = 0.2,
		duration                = 0.25,
		energypershot           = 0,
		explosionGenerator      = "custom:genericshellexplosion-medium",
		fallOffRate             = 0,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		name                    = "Railgun",
		range                   = 800,
		reloadtime              = 3,
		rgbColor                = "0.133 0 0.4",
		rgbColor2               = "0.75 0.75 0.75",
		soundStart              = "roachrailgun",
		texture1                = "shot",
		texture2                = "empty",
		thickness               = 6,
		tolerance               = 10000,
		turret                  = true,
		weaponTimer             = 1,
		weaponType              = "LaserCannon",
		weaponVelocity          = 2000,
		damage = {
			default = 30,
		},
		customparams = {
			expl_light_color   = blue,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
		},
	},
}
