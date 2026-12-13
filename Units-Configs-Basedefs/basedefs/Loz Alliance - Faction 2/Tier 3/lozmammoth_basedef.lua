unitDef                    = {
	buildCostEnergy              = 0,
	buildCostMetal               = 10600,
	builder                      = false,
	buildTime                    = 5,
	buildpic					 = "lozmammoth.png",
	canAttack                    = true,
	canGuard                     = true,
	canMove                      = true,
	canPatrol                    = true,
	canstop                      = "1",
	category                     = "GROUND MASSIVE",
	description                  = [[Main Battle Tank]],
	energyMake                   = 0,
	energyStorage                = 0,
	energyUse                    = 0,
	explodeAs                    = explodeAs,
	footprintX                   = 7,
	footprintZ                   = 7,
	iconType                     = "tankassaultt3",
	idleAutoHeal                 = .5,
	idleTime                     = 2200,
	leaveTracks                  = false,
	maxDamage                    = 375,
	maxSlope                     = 26,
	maxVelocity                  = 1.95,
	maxReverseVelocity           = 1,
	maxWaterDepth                = 10,
	metalStorage                 = 0,
	movementClass                = "WHEELEDTANK7",
	name                         = humanName,
	noChaseCategory              = "VTOL",
	objectName                   = objectName,
	script			             = script,
	radarDistance                = 0,
	repairable		             = false,
	selfDestructAs               = explodeAs,
	side                         = "CORE",
	sightDistance                = 800,
	smoothAnim                   = true,
	stealth			             = true,
	seismicSignature             = 2,
	transportbyenemy             = false;
	unitname                     = unitName,
	upright                      = false,
	workerTime                   = 0,
	--------------
	-- Movement --
	--------------
	acceleration 				 = 2,
	brakeRate                    = 0.1,
	turninplace 				 = true,
	turninplacespeedlimit 		 = 10,
	turnInPlaceAngleLimit		 = 45,
	turnrate 				 	 = 300,
	--------------
	--------------
	sfxtypes                     = { 
		pieceExplosionGenerators = { 
			"deathceg3", 
			"deathceg4", 
		}, 

		explosiongenerators      = {
			"custom:gdhcannon",
			"custom:emptydirt",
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
			def                  = "railgun",
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP",
		},
		-- The two front pulse lasers: one weapon each, so each aims and fires on its own.
		[2]                      = {
			def                  = "lasercannon",
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP",
		},
		[3]                      = {
			def                  = "lasercannon",
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP",
		},
		-- The two side guns: one weapon each, so each picks its own target.
		-- No category limits: they shoot at whatever is in range.
		[4]                      = {
			def                  = "lightningcannon",
		},
		[5]                      = {
			def                  = "lightningcannon",
		},
	},
	customParams                 = {
		unitguide = [[The Mammoth is the Loz Alliance's Tier 3 main battle tank, bringing three weapon systems to bear: a heavy beam railgun for long-range precision damage, a rapid-fire electromagnetic pulse laser for sustained suppression, and a pair of lightning cannons on its flanks. Each lightning cannon picks its own target and fires quickly, so light units that try to swarm it are burned down one bolt at a time, while against a single heavy target both guns add their fire to the railgun. It is slow and massive, but it fights like three units at once.]],
		unittype				 = "mobile",
		unitrole				 = "Main Battle Tank - Tech 3",
		buildmenucategory        = "Skirmish",
		canbetransported 		 = "true",
		needed_cover             = 3,
		death_sounds             = "generic",
		RequireTech              = tech,
		nofriendlyfire	         = "1",
		supply_cost              = 1,
		normaltex                = "unittextures/lego2skin_explorernormal.dds", 
		buckettex                = "unittextures/lego2skin_explorerbucket.dds",
		factionname	             = "Loz Alliance",
		
	}
}

weaponDefs                 = {
	railgun_old               = {
		areaofeffect		   = 15,
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		--cegTag                 = "railgun",
		rgbColor               = "0.2 0 1",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-medium",
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.25,
		impulseFactor          = 0,
		interceptedByShieldType  = 4,
		name                   = "Railgun",
		range                  = 800,
		reloadtime             = 4,
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "lozmammoth-maingun",
		texture1               = "shot",
		texture2               = "empty",
		coreThickness          = 0.4,
		thickness              = 18,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 2000,
		customparams             = {
			--single_hit		 	 = true,
			expl_light_color	= blue, -- As a string, RGB
			expl_light_radius	= largeExplosion, -- In Elmos
			expl_light_life		= largeExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 1500,
		},
	},

	railgun           = {
		areaofeffect		      = 15,
		avoidFeature              = false,
		avoidFriendly             = false,
		collideFeature            = false,
		collideFriendly           = false,
		coreThickness             = 0.5,
		-- cegtag					  = "burnblack",
		beamtime				  = 0.5,
		beamttl                   = 4,
		largebeamlaser			  = true,
		duration                  = 0.8,
		energypershot             = 0,
		edgeeffectiveness		  = 0,
		explosionGenerator        = "custom:burnblacksmall",
		fallOffRate               = 0.1,
		fireStarter               = 100,
		impulseFactor             = 0,
		interceptedByShieldType   = 4,
		minintensity              = 1,
		name                      = "Beam",
		range                     = 800,
		reloadtime                = 4,
		WeaponType                = "BeamLaser",
		rgbColor                  = "0.1 0.1 0.5",
		rgbColor2                 = "1 1 1",
		soundTrigger              = true,
		soundstart                = "lozmammoth-maingun2",
		-- soundHit                  = "explode5",
		-- sprayangle				  = 500,
		texture1                  = "flashside3",
		texture2                  = "empty",
		thickness                 = 5,
		tolerance                 = 1000,
		turret                    = true,
		weaponVelocity            = 750,
		waterweapon				 = false,
		customparams              = {
			weaponguide = [[A heavy beam railgun delivering high sustained damage to a single target at long range. The sustained beam punishes anything unable to disengage before absorbing the full duration.]],
			--single_hit		 	 = true,
			expl_light_color	= blue, -- As a string, RGB
			expl_light_radius	= largeExplosion, -- In Elmos
			expl_light_life		= largeExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                    = {
			default               = 1500,
		},
	},

	lasercannon                = {
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		--cegTag                 = "railgun",
		rgbColor               = "1 0 0",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-small-red",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.1,
		impulseFactor          = 0,
		interceptedByShieldType  = 4,
		name                   = "Electromagnetic Pulse Laser",
		range                  = 800,
		reloadtime             = 1, -- was 0.5 as one weapon firing from both barrels in turn; two weapons at 1 is the same damage
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "lozmammoth-sideguns",
		texture1               = "megaparticle",
		texture2               = "empty",
		coreThickness          = 0.3,
		thickness              = 10,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 800,
		customparams             = {
			light_targeting = "1", -- picks its own targets, light units first
			weaponguide = [[A rapid-fire electromagnetic pulse laser that maintains constant suppression fire at range. Low individual damage accumulates quickly under a sustained cadence that leaves targets little breathing room.]],
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 50,
		},
	},
	flamethrower           = {
		avoidFeature              = false,
		avoidFriendly             = false,
		collideFeature            = false,
		collideFriendly           = false,
		coreThickness             = 0.5,
		-- cegtag					  = "burnblack",
		beamtime				  = 0.25,
		beamttl                   = 4,
		largebeamlaser			  = true,
		duration                  = 0.8,
		energypershot             = 0,
		edgeeffectiveness		  = 0,
		explosionGenerator        = "custom:burnblacksmall",
		fallOffRate               = 0.1,
		fireStarter               = 100,
		impulseFactor             = 0,
		interceptedByShieldType   = 4,
		minintensity              = 1,
		name                      = "Beam",
		range                     = 800,
		reloadtime                = 0.25,
		WeaponType                = "BeamLaser",
		rgbColor                  = "0 0.1 0",
		rgbColor2                 = "0.25 0.25 0.25",
		soundTrigger              = true,
		soundstart                = "lozmammoth-sidebeams",
		-- soundHit                  = "explode5",
		-- sprayangle				  = 500,
		texture1                  = "flashside3",
		texture2                  = "empty",
		thickness                 = 3,
		tolerance                 = 1000,
		turret                    = true,
		weaponVelocity            = 750,
		waterweapon				 = false,
		customparams              = {
			expl_light_color	= yellow, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                    = {
			default               = 37.5,
		},
	},
	-- The side guns. 350 a bolt kills any Federation tech 1 ground unit in one
	-- hit; two guns at 0.8 s is 875 damage a second between them. With the
	-- railgun and pulse laser that is about 1350 for the Mammoth against the
	-- Goliath's 1560: less damage, made up for by more hull and shield.
	lightningcannon   	             = {
		avoidFriendly            = false,
		avoidFeature             = false,
		collideFriendly          = false,
		collideFeature           = false,
		craterBoost              = 0,
		craterMult               = 0,
		beamTTL					 = 1,
		duration                 = 1,
		explosionGenerator       = "custom:genericshellexplosion-electric-small",
		energypershot            = 0,
		edgeeffectiveness		 = 1,
		impulseBoost             = 0,
		impulseFactor            = 0,
		interceptedByShieldType  = 4,
		intensity                = 24,
		laserFlareSize           = 1,

		name			         = "Lightning Cannon",
		noSelfDamage             = true,
		range                    = 800,
		reloadtime               = 0.8,
		WeaponType               = "LightningCannon",
		rgbColor                 = "0.65 0.2 1",
		rgbColor2                = "1 1 1",
		soundStart               = "lozpulverizer-lightning",
		soundtrigger             = true,

		texture1                 = "lightning",
		thickness                = 1.5,
		tolerance                = 1000,
		turret                   = true,
		weaponVelocity           = 400,
		customparams             = {
			light_targeting = "1", -- picks its own targets, light units first (unit_light_target_weapons.lua)
			weaponguide = [[A fast-firing lightning cannon mounted on each flank. The two guns aim and fire independently, each bolt strong enough to destroy a light unit outright, and they will engage anything in range.]],
			expl_light_color	= purple, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 350,
		},
	},
	heatray           = {
		edgeeffectiveness        = 0.1,
		hardstop                  = true,
		avoidGround               = false,
		avoidFeature              = false,
		avoidFriendly             = false,
		collideFeature            = false,
		collideFriendly           = false,
		coreThickness             = 0.3,
		duration                  = 0.1,
		burst                     = 15,
		burstrate                 = 0.1,
		energypershot             = 50,
		edgeeffectiveness		  = 0,
		explosionGenerator        = "custom:genericshellexplosion-small",
		fallOffRate               = 0.1,
		fireStarter               = 100,
		impulseFactor             = 0,
		interceptedByShieldType   = 4,
		minintensity              = 0.1,
		name                      = "High Intensity WaveLaser",
		range                     = 800,
		reloadtime                = 5,
		WeaponType                = "LaserCannon",
		rgbColor                  = orange,
		rgbColor2                 = "1 1 1",
		soundTrigger              = true,
		soundstart                = "flashpointheatray",
		soundHit                  = "phasegun1hit.wav",
		-- sprayangle				  = 500,
		texture1                 = "wave",
		texture2                 = "empty",
		thickness                 = 10,
		tolerance                 = 1000,
		turret                    = true,
		weaponVelocity            = 2000,
		waterweapon				 = false,
		noexplode                 = true,
		customparams              = {
			weaponguide = [[A heat-accumulating wave laser that stacks thermal stress with every burst. Targets that cannot disengage eventually malfunction entirely from accumulated heat, regardless of remaining health.]],
			expl_light_color	= orange, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
			single_hit            = "true",
			heatweapon = "1",
			heatmult   = "1.0", -- optional; higher = heats faster per damage
		},
		damage                    = {
			default               = 100,
		},
	},
}
