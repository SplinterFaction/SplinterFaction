-- Stats shared by the Federation and the Loz building (fedsupplydepot, lozsupplydepot). Not a unit by itself: both unit files set their own model, script and textures.
--------------------------------------------------------------------------------

local unitName                    = "supplydepot"

--------------------------------------------------------------------------------

local armortype					  = [[building]]
local storage					  = 0
local supplygranted				  = 20

local buildCostMetal 			  = 100
local maxDamage					  = buildCostMetal * 12.5

local unitDef                     = {
	activateWhenBuilt             = true,
	buildAngle                    = 8196,
	buildCostEnergy               = 0,
	buildCostMetal                = buildCostMetal,
	builder                       = false,
	buildTime                     = 5,
	canAttack			          = false,
	category                      = "BUILDING",

	description                   = [[Provides +]] .. supplygranted .. [[ Supply]],
	energyStorage                 = storage,
	metalStorage                  = storage,
	energyUse                     = 0,
	explodeAs                     = "smallBuildingExplosionGenericPurple",
	footprintX                    = 6,
	footprintZ                    = 6,
	idleAutoHeal                  = .5,
	idleTime                      = 2200,
	icontype                      = "structuresupplyt0",
	maxDamage                     = maxDamage,
	maxSlope                      = 50,
	maxWaterDepth                 = 5000,
	floater                       = true, -- stands on water on its float base
	waterline                     = 1,
	--metalStorage                  = storage,
	name                          = "Basic Supply/Storage Depot",
	objectName                    = "supplydepot.s3o",
	script			              = "supplydepot_lus.lua",
	radarDistance                 = 0,
	repairable		              = false,
	selfDestructAs                = "smallBuildingExplosionGenericPurple",
	side                          = "CORE",
	sightDistance                 = 100,
	smoothAnim                    = true,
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
			"custom:skyhatelasert0",
		},
	},

	sounds                        = {
		underattack               = "unitsunderattack1",
		select                    = {
			"gdenergy",
		},
	},
	weapons                       = {
	},
	customParams                  = {
		floatbase                     = 7, -- on water the script lifts the building this far, onto its float base
		unitguide = [[The Basic Supply Depot is the foundational supply structure available from Tier 0, providing 20 additional unit supply capacity for a minimal metal investment. It has a small footprint and builds quickly — the first structure any commander should place when army size starts bumping against the default supply limit.]],
		unittype				  = "building",
		unitrole				  = "Economy",
		buildmenucategory		  = "Economy",
		simpleaiunittype          = "supplydepot",
		iseco                     = 1,
		needed_cover              = 2,
		supply_granted            = supplygranted,
		RequireTech				 = "tech0",
		death_sounds              = "generic",
		armortype                 = "building", 
		noenergycost			  = false,
		factionname	              = "Neutral",
		helptext                  = [[]],
		
	},
	useGroundDecal                = true,
	BuildingGroundDecalType       = "factorygroundplate.dds",
	BuildingGroundDecalSizeX      = 4,
	BuildingGroundDecalSizeY      = 6,
	BuildingGroundDecalDecaySpeed = 0.9,
}

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]     = unitDef })

--------------------------------------------------------------------------------
