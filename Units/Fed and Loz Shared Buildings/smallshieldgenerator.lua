--------------------------------------------------------------------------------

local unitName                    = "smallshieldgenerator"

--------------------------------------------------------------------------------

local armortype					 = [[building]]

local techrequired				 = [[tech2]]

local shield1Power               = 1200
local shield1PowerRegen          = 25
local shield1PowerRegenEnergy    = 0
local buildCostMetal 			  = 700
local maxDamage					  = buildCostMetal * 12.5
local shieldRechargeDelay		 = 8

local unitDef                     = {
	activateWhenBuilt             = true,
	buildAngle                    = 4096,
	buildCostEnergy               = 0,
	buildCostMetal                = buildCostMetal,
	builder                       = false,
	buildTime                     = 1,
	canAttack                     = false,
	canstop                       = "1",
	category                      = "BUILDING",
	damageModifier                = 0.2,
	description                   = [[Protective Shield]],
	energyStorage                 = 0,
	energyUse                     = 0,
	explodeAs                     = "mediumBuildingExplosionGenericBlue",
	footprintX                    = 2,
	footprintZ                    = 2,
	iconType                      = "structureshieldt2",
	idleAutoHeal                  = .5,
	idleTime                      = 2200,
	maxDamage                     = maxDamage,
	maxSlope                      = 60,
	maxWaterDepth                 = 5000,
	floater                       = true, -- stands on water on its float base
	waterline                     = 1,
	mass				          = 1000,
	metalStorage                  = 0,
	name                          = "Small Shield Generator",
	onOffable					  = true,
	objectName                    = "smallshieldgenerator.s3o",
	script			              = "smallshieldgenerator_lus.lua",
	repairable		              = false,
	selfDestructAs                = "mediumBuildingExplosionGenericBlue",
	selfDestructCountdown         = 0,
	side                          = "ARM",
	sightDistance                 = 0,
	smoothAnim                    = true,
	TEDClass                      = "FORT",
	unitname                      = unitName,
	workerTime                    = 0,
	yardMap                       = "ooo ooo ooo",

	sfxtypes                      = {
		pieceExplosionGenerators  = {
			"deathceg3",
			"deathceg4",
		},
		
		explosiongenerators       = {
			"custom:blacksmoke",
		},
	},

	sounds                        = {
		underattack               = "unitsunderattack1",
		select                    = {
			"turretselect",
		},
	},

	weapons                       = {
		[1]                       = {
			def                   = "shield",
		},
	},

	customParams                  = {
		floatbase                     = 7, -- on water the script lifts the building this far, onto its float base
		unitguide = [[The Small Shield Generator projects a 250-radius protective bubble that intercepts incoming fire for anything underneath it. With 1200 shield power and modest regeneration it is not designed to weather sustained fire, but it provides meaningful protection against lighter attacks and buys time for units to reposition when under pressure. The Loz Alliance's entry-level area shield at Tier 2.]],
		RequireTech				 = techrequired,
		unittype				  = "building",
		unitrole 				  = "Support Building",
		buildmenucategory		  = "Utility",
		needed_cover              = 1,
		death_sounds              = "generic",
		shield_power			  = shield1Power,
		normaltex                = "unittextures/smallshieldgenerator_normal.dds", 
		factionname	              = "Loz Alliance",
	},
	useGroundDecal                = true,
	BuildingGroundDecalType       = "factorygroundplate.dds",
	BuildingGroundDecalSizeX      = 5,
	BuildingGroundDecalSizeY      = 5,
	BuildingGroundDecalDecaySpeed = 0.9,
}


--------------------------------------------------------------------------------

local weaponDefs                  = {
	shield                        = {
		
		Smartshield               = true,
		Exteriorshield            = true,
		Visibleshield             = false,
		Visibleshieldrepulse      = false,
		ShieldStartingPower       = shield1Power,
		Shieldenergyuse           = 0,
		Shieldradius              = 250,
		Shieldpower               = shield1Power,
		Shieldpowerregen          = shield1PowerRegen,
		Shieldpowerregenenergy    = shield1PowerRegenEnergy,
		rechargeDelay		  	  = shieldRechargeDelay,
		Shieldintercepttype       = 4,
		Shieldgoodcolor           = "0.0 0.2 1.0",
		Shieldbadcolor            = "1.0 0 0",
		Shieldalpha              = 0.2,
		
		texture1		          = "shield4",
		
		visibleShieldHitFrames    = 1,
		weaponType                = [[Shield]],
		damage                    = {
			default               = 1,
		},
	},
}
unitDef.weaponDefs                = weaponDefs


--------------------------------------------------------------------------------

return lowerkeys({ [unitName]     = unitDef })

--------------------------------------------------------------------------------
