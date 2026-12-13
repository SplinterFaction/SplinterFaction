unitDef                    = {
	buildCostEnergy              = 0,
	buildCostMetal               = 1600,
	builder                      = false,
	buildTime                    = 5,
	buildpic					 = "lozreaper.png",
	canAttack                    = true,
	canGuard                     = true,
	canMove                      = true,
	canPatrol                    = true,
	canstop                      = "1",
	category                     = "GROUND",
	description                  = [[Main Battle Tank]],
	energyMake                   = 0,
	energyStorage                = 0,
	energyUse                    = 0,
	explodeAs                    = explodeAs,
	footprintX                   = 4,
	footprintZ                   = 4,
	iconType                     = "tankassaultt2",
	idleAutoHeal                 = .5,
	idleTime                     = 2200,
	leaveTracks                  = false,
	maxDamage                    = 375,
	maxSlope                     = 26,
	maxVelocity                  = 2.16,
	maxReverseVelocity           = 1,
	maxWaterDepth                = 10,
	metalStorage                 = 0,
	movementClass                = "WHEELEDTANK5",
	name                         = humanName,
	noChaseCategory              = "VTOL",
	objectName                   = objectName,
	script			             = script,
	radarDistance                = 0,
	repairable		             = false,
	selfDestructAs               = explodeAs,
	side                         = "CORE",
	sightDistance                = 850,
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
	turnrate 				 	 = 400,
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
			def                  = "maingun",
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP",
		},
		-- The two side lasers: one weapon each, so each aims and fires on its own.
		[2]                      = {
			def                  = "pulselaser",
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP",
		},
		[3]                      = {
			def                  = "pulselaser",
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP",
		},
	},
	customParams                 = {
		unitguide = [[The Reaper is the Loz Alliance's Tier 2 main battle tank, pairing a pulse beam with two rapid-fire pulse lasers, one on each side of the hull. The beam delivers heavy per-shot damage to the main target, while each pulse laser aims on its own and goes for the lightest enemy in range first, so scouts and raiders are picked off without the main gun having to turn. Given an attack order or a Set Target, all three weapons fire at that target.]],
		unittype				 = "mobile",
		unitrole				 = "Main Battle Tank - Tech 2",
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
	maingun               = {
		areaofeffect		   = 25,
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		-- cegTag                 = "railgun",
		edgeEffectiveness	   = 1,
		rgbColor               = "0.2 0 1",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-medium-blue",
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.25,
		impulseFactor          = 0,
		interceptedByShieldType  = 4,
		name                   = "Electromagnetic Pulse",
		range                  = 850,
		reloadtime             = 3,
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "lozreaper-maingun",
		texture1               = "megaparticle",
		texture2               = "empty",
		coreThickness          = 0.4,
		thickness              = 16,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 800,
		customparams             = {
			weaponguide = [[A projectile that delivers high damage to a single target at range.]],
			single_hit		 	 = true,
			expl_light_color	= blue, -- As a string, RGB
			expl_light_radius	= mediumExplosion, -- In Elmos
			expl_light_life		= mediumExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 225,
		},
	},

	railgun           = {
		areaofeffect		      = 25,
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
		range                     = 850,
		reloadtime                = 3,
		WeaponType                = "BeamLaser",
		rgbColor                  = "0.2 0 1",
		rgbColor2                 = "1 1 1",
		soundTrigger              = true,
		soundstart                = "lozreaper-maingun3",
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
			weaponguide = [[A beam railgun that delivers high sustained damage to a single target at range. The continuous beam punishes anything that fails to disengage before it takes the full duration of fire.]],
			--single_hit		 	 = true,
			expl_light_color	= blue, -- As a string, RGB
			expl_light_radius	= mediumExplosion, -- In Elmos
			expl_light_life		= mediumExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                    = {
			default               = 225,
		},
	},

	pulselaser                = {
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		-- cegTag                 = "railgun",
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
		range                  = 850,
		reloadtime             = 1, -- was 0.5 as one weapon firing from both barrels in turn; two weapons at 1 is the same damage
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "lozreaper-sideguns",
		texture1               = "megaparticle",
		texture2               = "empty",
		coreThickness          = 0.3,
		thickness              = 10,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 600,
		customparams             = {
			light_targeting = "1", -- picks its own targets, light units first
			weaponguide = [[A rapid-fire pulse laser that maintains suppression fire between maingun reloads. Low individual damage but consistent enough to chip down targets and deny easy repositioning.]],
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 50,
		},
	},

	pulsecannon                = {
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		cegTag                 = "plasmacannontrail-red",
		explosionGenerator     = "custom:genericshellexplosion-small",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		impulseFactor          = 0,
		highTrajectory         = 0,
		interceptedByShieldType  = 4,
		name                   = "Electromagnetic Pulse Cannon",
		model                  = "projectile/projectilered.s3o",
		range                  = 850,
		reloadtime             = 0.5,
		--projectiles			   = 5,
		weaponType		       = "Cannon",
		soundStart             = "lozreaper-sideguns",
		tolerance              = 10000,
		turret                 = true,
		weaponVelocity         = 600,
		customparams             = {
			light_color		= red, -- Projectile light (modelled shell has no engine glow sprite)
			light_opacity	= 0.2,
			weaponguide = [[A rapid-fire pulse cannon that maintains suppression fire between railgun reloads. Low individual damage but consistent enough to chip down targets and deny easy repositioning.]],
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 50,
		},
	},

	pulsecannonmain                = {
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		cegTag                 = "plasmacannontrail-blue",
		explosionGenerator     = "custom:genericshellexplosion-medium",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		impulseFactor          = 0,
		highTrajectory         = 0,
		interceptedByShieldType  = 4,
		name                   = "Electromagnetic Cannon",
		model                  = "projectile/projectileorange1-5x.s3o",
		range                  = 850,
		reloadtime             = 3,
		--projectiles			   = 5,
		weaponType		       = "Cannon",
		soundStart             = "lozreaper-maingun3",
		tolerance              = 10000,
		turret                 = true,
		weaponVelocity         = 800,
		customparams             = {
			light_color		= orange, -- Projectile light (modelled shell has no engine glow sprite)
			light_opacity	= 0.25,
			weaponguide = [[A projectile that delivers high damage to a single target at range.]],
			expl_light_color	= blue, -- As a string, RGB
			expl_light_radius	= mediumExplosion, -- In Elmos
			expl_light_life		= mediumExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = 255,
		},
	},
}
