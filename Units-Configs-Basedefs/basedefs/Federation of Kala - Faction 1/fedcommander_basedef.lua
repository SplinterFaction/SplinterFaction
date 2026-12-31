unitDef                    = {

	--mobileunit 
	transportbyenemy             = false; 
	--**
	buildCostEnergy              = 500,
	buildCostMetal               = buildcostmetal,
	buildDistance                = builddistance,
	builder                      = true,
	buildTime                    = 2.5,
	buildpic					 = buildpicture,
	capturable		             = false,
	CanAttack			         = true,
	CanAssist			         = true,
	canBeAssisted                = true,
	CanCapture                   = true,
	CanRepair			         = true,
	canRestore					 = true,

	cantBeTransported            = true,
	
	canGuard                     = true,
	canMove                      = true,
	canPatrol                    = true,
	canreclaim		             = true,
	canstop                      = true,
	category                     = "GROUND",
	description                  = [[Builds Units]],
	energyMake                   = 0,
	energyStorage                = 0,
	energyUse                    = 0,
	explodeAs                    = explodeas,
	footprintX                   = footprintx,
	footprintZ                   = footprintz,
	
	iconType                     = "commander",
	idleAutoHeal                 = .5,
	idleTime                     = 2200,
	autoHeal                     = 0,
	levelground                  = true,
	maxDamage                    = 1,
	maxSlope                     = 180,
	maxVelocity                  = maxvelocity,
	maxReverseVelocity           = 1,
	maxWaterDepth                = 5000,
	metalmake                    = 0,
	metalStorage                 = 0,
	movementClass                = movementclass,
	moveState			         = "0",
	name                         = humanname,
	noChaseCategories	         = "NOTAIR SUPPORT VTOL AMPHIB",
	objectName                   = objectname,
	script			             = script,
	radarDistance                = 0,
	repairable		             = false,
	selfDestructAs               = selfdestructas,
	selfDestructCountdown         = 15,
	showPlayerName	             = true,
	showNanoSpray                = true,
	sightDistance                = 500,
	smoothAnim                   = true,
	stealth			             = true,
	seismicSignature             = 2,
	unitname                     = unitName,
	upright                      = false,
	workerTime                   = workertime,
	TerraformSpeed               = 2147000,
	--------------
	-- Movement --
	--------------
	acceleration 				 = 2,
	brakeRate                    = 0.1,
	turninplace 				 = true,
	turninplacespeedlimit 		 = 10,
	turnInPlaceAngleLimit		 = 45,
	turnrate 				 	 = 750,
	--------------
	--------------


	sfxtypes                     = {
		pieceExplosionGenerators = { 
			"deathceg3", 
			"deathceg4", 
		}, 
		
		explosiongenerators      = {
			"custom:nanoorb",
			"custom:emptydirt",
			"custom:blacksmoke",
			"custom:gdhcannon",
		},
	},
	buildoptions                 = buildlist,
	sounds                       = {
		build					 = "miscfx/buildstart",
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
			def                  = weapon1,
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP HOVER",
		},
		-- The two light guns: one weapon each, so each aims and fires on its own.
		[2]                      = {
			def                  = weapon2,
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP HOVER",
		},
		[3]                      = {
			def                  = weapon2,
			badTargetCategory     = "BUILDING",
			onlyTargetCategory    = "GROUND BUILDING SHIP HOVER",
		},
	},
	customParams                 = {
		unitguide = [[The Federation Commander is the player's starting unit and the foundation of every match. It builds all structures, repairs friendly units, reclaims wreckage, and captures enemy buildings, while its EMG Disruption Cannon provides a meaningful self-defense option that stacks impairment on anything it hits. Two light particle cannons pick their own targets and cover it between shots. The Commander upgrades through four tiers alongside overall tech progression, gaining range and dramatically increased weapon damage at each step — by Tier 4 a single hit from its cannon is a serious statement. Losing the Commander ends the game; protecting it while using it aggressively is the central tension of every match.]],
		unittype				 = "mobile",
		unitrole 				 = "Commander",
		area_mex_def			 = areamexdef,
		ProvideTech              = techprovided,
		RequireTech				 = techrequired,
		disruptionimmune         = 1,
		heat_immune              = 1,
		stockpileLimit           = 5,
		techlevel                = techlevel,
		iscommander              = true,
		needed_cover             = 2,
		death_sounds             = "commander",
		factionname	             = "Federation of Kala",
		--removeattack             = "true",
		--removerepair             = "true",
		--hpoverride               = hp,
		buildcostenergyoverride  = buildCostEnergy,
		nofriendlyfire	         = "1",
		normaltex               = "unittextures/" .. unitName .. "_normal.dds",
	},
}

--------------------------------------------------------------------------------

-- The Bear's particle cannon, much weaker. Same range as the tier's disruption cannon.
local function commlightcannon(range, damage, thickness)
	return {
		avoidFeature             = false,
		avoidFriendly            = false,
		collideFeature           = false,
		collideFriendly          = false,
		explosionGenerator       = "custom:burnblacksmall",
		coreThickness            = 0.1,
		duration                 = 0.4,
		energypershot            = 0,
		fallOffRate              = 0.1,
		interceptedByShieldType  = 4,
		soundstart               = "fedbear-particlecannon2",
		minintensity             = 1,
		impulseFactor            = 0,
		name                     = "Light Particle Cannon",
		range                    = range,
		reloadtime               = 1,
		WeaponType               = [[LaserCannon]],
		rgbColor                 = "1 0.5 0",
		rgbColor2                = "1 1 1",
		thickness                = thickness,
		tolerance                = 1000,
		turret                   = true,
		texture1                 = "shot",
		texture2                 = "empty",
		weaponVelocity           = 2000,
		customparams             = {
			light_targeting = "1", -- picks its own targets, light units first
			weaponguide = [[A light particle cannon on each side. The two aim and fire independently, finishing off light units while the disruption cannon recharges.]],
			expl_light_color	= orange, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
		},
		damage                   = {
			default              = damage, -- the Bear's does 50, twice as often
		},
	}
end

weaponDefs                 = {
	commlightcannon           = commlightcannon(550, 10, 4),
	commlightcannon_up1       = commlightcannon(600, 15, 5),
	commlightcannon_up2       = commlightcannon(650, 25, 6),
	commlightcannon_up3       = commlightcannon(700, 35, 7),
	commlightcannon_up4       = commlightcannon(750, 45, 8),

	particlebeamcannon                 = {
		areaofeffect           = 50,
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		cegTag                 = "railgun",
		rgbColor               = "1 0 0",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-medium-sparks-burn",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.25,
		impulseFactor          = 0,
		--interceptedByShieldType  = 4,
		name                   = "E.M.G. Disruption Cannon",
		range                  = 550,
		reloadtime             = 1,
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "disruption-laser",
		texture1               = "shot",
		texture2               = "empty",
		coreThickness          = 0.6,
		thickness              = 6,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 1500,
		customparams             = {
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
			single_hit          = "true",
			disruptionweapon    = 1,
			weaponguide = [[Disruption weapons don't damage hulls, they damage systems. Every hit builds a target's disruption meter instead of draining health, and as it climbs the target's onboard systems fail in stages: at 50% its sensors drop out and its line of sight collapses to almost nothing, at 75% its weapons lose lock and their range collapses so it can no longer engage at range, and at 100% its engines die, immobilizing it completely for 10 seconds while it discharges an overload nova that arcs a portion of its own disruption charge to nearby allied units, so a tightly clumped formation can chain shutdowns across several units from a single overloaded target. Left alone, disruption bleeds off over time, faster at low charge and slower near the top, and after a full shutdown ends the unit doesn't reset to zero but comes back online at partial charge, sensors still down, weapons and engines restored, leaving a window of vulnerability even after the lockout ends. Disruption resistance and recovery rate vary by hull, so know which units shrug it off and which don't before you commit.]],
		},
		damage                   = {
			default              = 70,
		},
	},

	particlebeamcannon_up1                 = {
		areaofeffect           = 50,
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		cegTag                 = "railgun",
		rgbColor               = "1 0 0",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-medium-sparks-burn",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.25,
		impulseFactor          = 0,
		--interceptedByShieldType  = 4,
		name                   = "E.M.G. Disruption Cannon",
		range                  = 600,
		reloadtime             = 1,
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "disruption-laser",
		texture1               = "shot",
		texture2               = "empty",
		coreThickness          = 0.6,
		thickness              = 6,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 1500,
		customparams             = {
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= smallExplosion, -- In Elmos
			expl_light_life		= smallExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
			single_hit          = "true",
			disruptionweapon    = 1,
			weaponguide = [[Disruption weapons don't damage hulls, they damage systems. Every hit builds a target's disruption meter instead of draining health, and as it climbs the target's onboard systems fail in stages: at 50% its sensors drop out and its line of sight collapses to almost nothing, at 75% its weapons lose lock and their range collapses so it can no longer engage at range, and at 100% its engines die, immobilizing it completely for 10 seconds while it discharges an overload nova that arcs a portion of its own disruption charge to nearby allied units, so a tightly clumped formation can chain shutdowns across several units from a single overloaded target. Left alone, disruption bleeds off over time, faster at low charge and slower near the top, and after a full shutdown ends the unit doesn't reset to zero but comes back online at partial charge, sensors still down, weapons and engines restored, leaving a window of vulnerability even after the lockout ends. Disruption resistance and recovery rate vary by hull, so know which units shrug it off and which don't before you commit.]],
		},
		damage                   = {
			default              = 600,
		},
	},

	particlebeamcannon_up2                 = {
		areaofeffect           = 50,
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		cegTag                 = "railgun",
		rgbColor               = "1 0 0",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-medium-sparks-burn",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.25,
		impulseFactor          = 0,
		--interceptedByShieldType  = 4,
		name                   = "E.M.G. Disruption Cannon",
		range                  = 650,
		reloadtime             = 1,
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "disruption-laser",
		texture1               = "shot",
		texture2               = "empty",
		coreThickness          = 0.6,
		thickness              = 6,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 1500,
		customparams             = {
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= mediumExplosion, -- In Elmos
			expl_light_life		= mediumExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
			single_hit          = "true",
			disruptionweapon    = 1,
			weaponguide = [[Disruption weapons don't damage hulls, they damage systems. Every hit builds a target's disruption meter instead of draining health, and as it climbs the target's onboard systems fail in stages: at 50% its sensors drop out and its line of sight collapses to almost nothing, at 75% its weapons lose lock and their range collapses so it can no longer engage at range, and at 100% its engines die, immobilizing it completely for 10 seconds while it discharges an overload nova that arcs a portion of its own disruption charge to nearby allied units, so a tightly clumped formation can chain shutdowns across several units from a single overloaded target. Left alone, disruption bleeds off over time, faster at low charge and slower near the top, and after a full shutdown ends the unit doesn't reset to zero but comes back online at partial charge, sensors still down, weapons and engines restored, leaving a window of vulnerability even after the lockout ends. Disruption resistance and recovery rate vary by hull, so know which units shrug it off and which don't before you commit.]],
		},
		damage                   = {
			default              = 5400,
		},
	},

	particlebeamcannon_up3                 = {
		areaofeffect           = 50,
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		cegTag                 = "railgun",
		rgbColor               = "1 0 0",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-medium-sparks-burn",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.25,
		impulseFactor          = 0,
		--interceptedByShieldType  = 4,
		name                   = "E.M.G. Disruption Cannon",
		range                  = 700,
		reloadtime             = 1,
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "disruption-laser",
		texture1               = "shot",
		texture2               = "empty",
		coreThickness          = 0.6,
		thickness              = 6,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 1500,
		customparams             = {
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= largeExplosion, -- In Elmos
			expl_light_life		= largeExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
			single_hit          = "true",
			disruptionweapon    = 1,
			weaponguide = [[Disruption weapons don't damage hulls, they damage systems. Every hit builds a target's disruption meter instead of draining health, and as it climbs the target's onboard systems fail in stages: at 50% its sensors drop out and its line of sight collapses to almost nothing, at 75% its weapons lose lock and their range collapses so it can no longer engage at range, and at 100% its engines die, immobilizing it completely for 10 seconds while it discharges an overload nova that arcs a portion of its own disruption charge to nearby allied units, so a tightly clumped formation can chain shutdowns across several units from a single overloaded target. Left alone, disruption bleeds off over time, faster at low charge and slower near the top, and after a full shutdown ends the unit doesn't reset to zero but comes back online at partial charge, sensors still down, weapons and engines restored, leaving a window of vulnerability even after the lockout ends. Disruption resistance and recovery rate vary by hull, so know which units shrug it off and which don't before you commit.]],
		},
		damage                   = {
			default              = 40000,
		},
	},

	particlebeamcannon_up4                 = {
		areaofeffect           = 50,
		avoidFriendly          = false,
		avoidFeature 		   = false,
		collideFriendly        = false,
		collideFeature         = false,
		cegTag                 = "railgun",
		rgbColor               = "1 0 0",
		rgbColor2              = "1 1 1",
		explosionGenerator     = "custom:genericshellexplosion-medium-sparks-burn",
		edgeEffectiveness	   = 1,
		energypershot          = 0,
		fallOffRate            = 0,
		duration			   = 0.25,
		impulseFactor          = 0,
		--interceptedByShieldType  = 4,
		name                   = "E.M.G. Disruption Cannon",
		range                  = 750,
		reloadtime             = 1,
		--projectiles			   = 5,
		weaponType		       = "LaserCannon",
		soundStart             = "disruption-laser",
		texture1               = "shot",
		texture2               = "empty",
		coreThickness          = 0.6,
		thickness              = 6,
		tolerance              = 10000,
		turret                 = true,
		weaponTimer            = 1,
		weaponVelocity         = 1500,
		customparams             = {
			expl_light_color	= red, -- As a string, RGB
			expl_light_radius	= hugeExplosion, -- In Elmos
			expl_light_life		= hugeExplosionTTL, -- In frames I.E. 30 frames = 1 second
			expl_light_opacity  = 0.25, -- Use this sparingly
			single_hit          = "true",
			disruptionweapon    = 1,
			weaponguide = [[Disruption weapons don't damage hulls, they damage systems. Every hit builds a target's disruption meter instead of draining health, and as it climbs the target's onboard systems fail in stages: at 50% its sensors drop out and its line of sight collapses to almost nothing, at 75% its weapons lose lock and their range collapses so it can no longer engage at range, and at 100% its engines die, immobilizing it completely for 10 seconds while it discharges an overload nova that arcs a portion of its own disruption charge to nearby allied units, so a tightly clumped formation can chain shutdowns across several units from a single overloaded target. Left alone, disruption bleeds off over time, faster at low charge and slower near the top, and after a full shutdown ends the unit doesn't reset to zero but comes back online at partial charge, sensors still down, weapons and engines restored, leaving a window of vulnerability even after the lockout ends. Disruption resistance and recovery rate vary by hull, so know which units shrug it off and which don't before you commit.]],
		},
		damage                   = {
			default              = 150000,
		},
	},
}
