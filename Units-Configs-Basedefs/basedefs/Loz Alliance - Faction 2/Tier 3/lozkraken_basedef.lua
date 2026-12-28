--------------------------------------------------------------------------------
-- Kraken: bombardment submarine.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 7000,
	builder               = false,
	buildpic              = "lozkraken.png",
	buildTime             = 5,
	canAttack             = true,
	canGuard              = true,
	canMove               = true,
	-- a box around the hull alone (not the sail): the default sphere reached above the water
	collisionVolumeOffsets = [[0 -2 0]],
	collisionVolumeScales  = [[63 20 125]],
	collisionVolumeType    = "box",
	canPatrol             = true,
	canstop               = "1",
	category              = "SUBMARINE",
	description           = "Bombardment Submarine",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "hugeExplosionGeneric",
	floater               = false,
	footprintX            = 8,
	footprintZ            = 8,
	iconType              = "subt3",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 1.6,
	maxWaterDepth         = 5000,
	metalStorage          = 0,
	minWaterDepth         = 30,
	movementClass         = "SUB8",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "hugeExplosionGeneric",
	side                  = "CORE",
	sightDistance         = 700,
	smoothAnim            = true,
	sonarDistance         = 500,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 90,
	turninplacespeedlimit = 1,
	turnrate              = 200,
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
			badTargetCategory  = "SHIP",
			def                = "torpedo",
			onlyTargetCategory = "SHIP BUILDING",
		},
	},

	customParams = {
		ai_ignore         = 1, -- keeps it out of Survival's land waves. The skirmish AI does use it, as every armed ship (b_navy.lua)
		buildmenucategory = "Artillery",
		corpse            = "lozkraken_dead",
		death_sounds      = "generic",
		factionname       = "Loz Alliance",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/lozkraken_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Kraken is the Loz Alliance's Tier 3 bombardment submarine. It stays under water, out of reach of everything but torpedoes, and fires one enormous siege torpedo at buildings in the water and at capital ships from beyond the range of any floating battery. It is the tool for breaking a fortified harbor: batteries, floating power plants and sea factories cannot shoot back at it. It cannot hit anything on land, it is very slow, and its torpedo is too clumsy to catch corvettes and submarines, so it needs escorts against anything that comes hunting for it. It needs other units to spot targets at its full range.]],
		unitrole          = "Bombardment Submarine",
		unittype          = "ship",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	torpedo = {
		areaOfEffect            = 90,
		avoidFeature            = false,
		avoidFriendly           = false,
		collideFeature          = false,
		collideFriendly         = false,
		energypershot           = 0,
		explosionGenerator      = "custom:genericshellexplosion-small",
		flightTime              = 12,
		impulseFactor           = 0,
		interceptedByShieldType = 4,
		model                   = "neutralmissilex1.s3o",
		name                    = "Siege Torpedo",
		range                   = 1500, -- more than any floating battery (1200)
		reloadtime              = 9,
		smokeTrail              = false,
		soundHit                = "subhitbomb",
		soundStart              = "torpedolaunch",
		startVelocity           = 100,
		tolerance               = 8000,
		tracks                  = true, -- it steers a little, enough to hit a capital ship under way
		turnrate                = 3000,
		turret                  = true,
		waterweapon             = true,
		weaponAcceleration      = 25,
		weaponType              = "TorpedoLauncher",
		weaponVelocity          = 220,
		damage = {
			default = 4500,
		},
		customparams = {
			expl_light_color   = purple,
			expl_light_life    = smallExplosionTTL,
			expl_light_opacity = 0.25,
			expl_light_radius  = smallExplosion,
			weaponguide        = [[One enormous torpedo with a longer reach than any floating battery. It is slow and steers only a little, so it is a weapon against buildings in the water and capital ships; small ships simply get out of its way.]],
		},
	},
}
