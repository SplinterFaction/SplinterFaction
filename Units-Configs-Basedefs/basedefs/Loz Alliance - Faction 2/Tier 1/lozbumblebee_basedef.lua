unitDef                    = {
	acceleration                 = 0.1,
	airStrafe                    = false,
	brakeRate                    = 0.1,
	buildCostEnergy              = 0,
	buildCostMetal               = 440,
	builder                      = false,
	buildTime                    = 2.5,
	canAttack                    = true,
	canFly                       = true,

--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
-- Fix Spring's Awful Defaults for Planes
-- Flight Characteristics Settings

	maxVelocity        = 9,
	acceleration       = 0.25,
	maxAcc             = 1.2,

	turnRadius         = 120,

	wingDrag           = 0.07,
	wingAngle          = 0.07,

	crashDrag          = 0.005,

	maxBank            = 0.65,
	maxPitch           = 0.4,

	verticalSpeed      = 2.5,

	maxAileron         = 0.014,
	maxElevator        = 0.010,
	maxRudder          = 0.0045,

	useSmoothMesh		= true,

	--------------------------------------------------------------------------------
	--------------------------------------------------------------------------------
	
	canGuard                     = true,
	canMove                      = true,
	canPatrol                    = true,
	canstop                      = true,
	category                     = "AIR",
	nochasecategory              = "AIR",
	collide                      = false,
	cruiseAlt                    = 100,
	description                  = [[Bomber]],
	energyMake                   = 0,
	energyStorage                = 0,
	energyUse                    = 0,
	explodeAs                    = "smallExplosionGenericRed",
	footprintX                   = 3,
	footprintZ                   = 3,
	floater                      = true,
	hoverAttack                  = false,
	iconType                     = "airbombert1",
	idleAutoHeal                 = .5,
	idleTime                     = 2200,
	canLoopbackAttack            = false,
	maxDamage                    = 670,
	maxSlope                     = 90,
	maxWaterDepth                = 0,
	metalStorage                 = 0,
	name                         = humanName,
	objectName                   = objectName,
	script			             = script,
	repairable		             = false,
	selfDestructAs               = "smallExplosionGenericRed",
	side                         = "CORE",
	sightDistance                = 800,
	smoothAnim                   = true,
	stealth                      = false,
	transportbyenemy             = false;
	turnRate                     = 1,
	unitname                     = unitName,
	upright						 = true,
	workerTime                   = 0,
	sfxtypes                     = { 
		pieceExplosionGenerators = { 
			"deathceg3", 
			"deathceg4", 
		}, 

		explosiongenerators      = {
			"custom:jetstrail",
			"custom:blacksmoke",
		},
	},
	sounds                       = {
		underattack              = "units_under_attack",
		ok                       = {
			"ack",
		},
		select                   = {
			"unitselect",
		},
	},

	weapons                      = {
		[1]                      = {
			def                  = "bomb", -- dropped by LuaRules/Gadgets/unit_lua_bombs.lua, never by the engine
			badTargetCategory    = "GROUND",
			onlyTargetCategory   = "GROUND BUILDING SHIP SUBMARINE HOVER",
		},
		[2]                      = {
			def                  = "laser",
			onlyTargetCategory	 = "AIR",
			mainDir = "0 0 -1",
			maxAngleDif = 135,
		},
		--[[
			float mainDir default: {0.0, 0.0, 1.0} i.e. forwards
				A vector representing the firing direction of this weapon if it has a limited firing arc. Used in conjunction with maxAngleDif (See Gamedev:WeaponMainDir).

			float maxAngleDif default: 360.0
				How wide this weapons limited firing arc is in degrees. Symmetrical about mainDir i.e. 180.0 is 90 degree freedom either way (See Gamedev:WeaponMainDir).

			Example:
			weapons = {
			  {
				def = "weapon1",
				mainDir = "0 0 1", -- x:0 y:0 z:1 => that's forward!
				maxAngleDif = 90, -- 90° from side to side, or 45° from centre to each direction
			  },
			}
		]]--
	},


	customParams                 = {
		unitguide = [[The Bumblebee is the Loz Alliance's Tier 1 assault bomber, laying a stick of high explosive bombs across its target, or along a line you draw with the Carpet Bomb order. A rear-facing high-velocity cannon provides limited self-defense against pursuing interceptors, though the Bumblebee should never be flying unescorted. Its slow bomb reload demands careful target selection — commit it to something worth the wait.]],
		unittype				 = "air",
		unitrole				 = "Assault Bomber",
		buildmenucategory        = "Support",
		death_sounds             = "generic",
		attacksafetydistance     = "300",
		nofriendlyfire           = "1",
		RequireTech              = tech,
		nofriendlyfire	         = "1",
		supply_cost              = 1,
		trail_pieces             = "wingtipl,wingtipr",
		trail_width              = "3.5",  -- optional
		normaltex                = "unittextures/lozbumblebee_normal.dds", 
		factionname	             = "Loz Alliance",
		
	},
}

weaponDefs                 = {
	laser                = {
		accuracy               = 5000,
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		canAttackGround		   = false,
		cegTag                 = "railgun",
		rgbColor               = "1 0 0",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-bomb",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.1,
		impulseFactor          = 0,
		interceptedByShieldType  = 4,
		name                   = "High Velocity Anti-Air Cannon",
		range                  = 800,
		reloadtime             = 0.2,
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "Sci Fi Blaster 1",
		texture1               = "shot",
		texture2               = "empty",
		coreThickness          = 0.5,
		thickness              = 5,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 2000,
		customparams             = {
			weaponguide = [[A rapid-fire high-velocity cannon mounted to defend against pursuing aircraft. Its damage per shot is negligible, but the sheer rate of fire makes it a deterrent against anything chasing the bomber through a turn.]],
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 5,
		}, 
	},

	bomb  	             = {
		AreaOfEffect             = 250,
		burst                    = 16, -- bombs in one load (unit_lua_bombs.lua drops them; the engine never fires this weapon)
		burstrate                = 0.05,
		avoidFeature             = false,
		avoidFriendly            = false,
		collideFeature           = false,
		collideFriendly          = false,

		edgeeffectiveness		 = 0.5,
		energypershot            = 0,
		cegTag                   = "bombertrail-optimized",
		explosionGenerator       = "custom:genericshellexplosion-bomb",
		fireStarter              = 50,
		impulseFactor            = 0,
		interceptedByShieldType  = 4,
		mygravity                = 0.8,
		name                     = "High Explosive Bomb",
		range                    = 1200,
		reloadtime               = 15,
		WeaponType               = "AircraftBomb",
		soundTrigger             = true,
		turret                   = true,
		tolerance                = 5000,
		model                    = "neutralmissilex2.s3o",
		soundstart               = "bombdrop",
		soundHit                 = "Explosion Fireworks_01",
		soundHitWet				 = "subhitbomb",

		customparams             = {
			luabomb             = 1,    -- see LuaRules/Gadgets/unit_lua_bombs.lua
			luabomb_spacing     = 30,   -- elmos between bombs on an attack order
			luabomb_sound       = "bombdrop",
			weaponguide = [[A stick of high explosive bombs laid in a line across the target, or along a Carpet Bomb line. Devastating against grouped units or unprotected structures caught in its path.]],
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= largeExplosion, -- In Elmos
			expl_light_life		= mediumExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 55,
		},
	},

	air2groundmissile               = {
		avoidFriendly            = false,
		avoidFeature             = false,
		collideFriendly          = false,
		collideFeature           = false,
		--cegTag                   = "emissiletanktrail-optimized",

		cylinderTargeting        = 100,

		explosionGenerator       = "custom:genericshellexplosion-bomb",
		energypershot            = 0,
		fireStarter              = 70,
		impulseFactor            = 0,
		interceptedByShieldType  = 4,
		model                    = "neutralmissilex1.s3o",
		name                     = "High Explosive Bomb",
		range                    = 800,
		reloadtime               = 15,
		weaponType		         = "MissileLauncher",
		smokeTrail               = false,
		soundstart               = "bombdrop",
		soundHit                 = "Explosion Fireworks_01",
		soundHitWet				 = "subhitbomb",
		tolerance                = 100,
		turnrate                 = 10,
		turret                   = true,
		tracks                   = false,
		startVelocity            = 150,
		weaponAcceleration       = -50,
		flightTime               = 10,
		weaponVelocity           = 0,

		customparams             = {
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= largeExplosion, -- In Elmos
			expl_light_life		= mediumExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly

			areadamage_ceg          = "napalm",
			areadamage_damageceg    = "blacksmokesmall",
			areadamage_time         = 5,
			areadamage_damage       = 100,
			areadamage_range        = 200,
			-- areadamage_reistance = ,
		},
		damage                   = {
			default              = 600,
		},
	},
	air2groundmissile2              = {
		AreaOfEffect             = 250,
		accuracy                 = 500,
		avoidFriendly            = false,
		avoidFeature             = false,
		collideFriendly          = false,
		collideFeature           = false,
		--cegTag                   = "emissiletanktrail-optimized",

		cylinderTargeting        = 100,
		edgeeffectiveness		 = 0.5,

		explosionGenerator       = "custom:genericshellexplosion-bomb",
		energypershot            = 0,
		fireStarter              = 70,
		impulseFactor            = 0,
		interceptedByShieldType  = 4,
		model                    = "neutralmissilex1.s3o",
		name                     = "High Explosive Bomb",
		range                    = 300,
		reloadtime               = 15,
		weaponType		         = "MissileLauncher",
		smokeTrail               = false,
		soundstart               = "bombdrop",
		soundHit                 = "Explosion Grenade_02",
		soundHitWet				 = "subhitbomb",
		tolerance                = 100,
		turret                   = true,
		weaponVelocity           = 175,
		startVelocity            = 175,

		customparams             = {
			weaponguide = [[A napalm-laden air-to-ground missile that detonates on impact and leaves a burning zone that continues dealing damage to anything caught in the area. The persistent fire effect turns a single strike into a prolonged hazard.]],
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= largeExplosion, -- In Elmos
			expl_light_life		= mediumExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly

			areadamage_ceg          = "napalm",
			areadamage_damageceg    = "blacksmokesmall",
			areadamage_time         = 5,
			areadamage_damage       = 50,
			areadamage_range        = 200,
			-- areadamage_reistance = ,
		},
		damage                   = {
			default              = 300,
		},
	}
}
