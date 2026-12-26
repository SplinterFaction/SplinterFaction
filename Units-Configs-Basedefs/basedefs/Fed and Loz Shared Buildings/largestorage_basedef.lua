-- Stats shared by the Federation and the Loz building (fedlargestorage, lozlargestorage). Not a unit by itself: both unit files set their own model, script and textures.
--------------------------------------------------------------------------------

local unitName                    = "largestorage"

--------------------------------------------------------------------------------

local storage					  = 20000
local supplygranted				  = 500

local buildCostMetal 			  = 6000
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

	description                   = [[Provides +]] .. storage .. [[ Metal/Energy Storage and Provides +]] .. supplygranted .. [[ Supply]],
	energyStorage                 = storage,
	metalStorage                  = storage,
	energyUse                     = 0,
	explodeAs                     = "largeBuildingExplosionGenericPurple",
	footprintX                    = 17,
	footprintZ                    = 17,
	idleAutoHeal                  = .5,
	idleTime                      = 2200,
	icontype                      = "structurestoraget3",
	maxDamage                     = maxDamage,
	maxSlope                      = 50,
	maxWaterDepth                 = 5000,
	floater                       = true, -- stands on water on its float base
	waterline                     = 1,
	--metalStorage                  = storage,
	name                          = "Large Resource Storage Facility and Supply Depot",
	objectName                    = "largestorage3.s3o",
	script			              = "largestorage2_lus.lua",
	radarDistance                 = 0,
	repairable		              = false,
	selfDestructAs                = "largeBuildingExplosionGenericPurple",
	side                          = "CORE",
	sightDistance                 = 367,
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
			"custom:skyhatelasert3",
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
		floatbase                     = 34, -- on water the script lifts the building this far, onto its float base
		unitguide = [[The Large Resource Storage Facility provides 20,000 units each of metal and energy storage alongside 500 supply capacity — the largest storage structure in the game. At Tier 3 it enables the resource reserves needed to sustain prolonged Tier 3 and Tier 4 operations without income fluctuation disrupting critical build queues. The supply grant also contributes meaningfully to fielding larger armies.]],
		unittype				  = "building",
		unitrole				  = "Economy",
		-- Build time is cost divided by a tier factor (alldefs_post), which makes a
		-- building this expensive go up in seconds and drain the whole economy
		-- while it does. This stretches the build without touching the cost.
		buildtimemultiplier       = 6,
		buildmenucategory		  = "Economy",
		simpleaiunittype          = "storage",
		iseco                     = 1,
		RequireTech				  = [[tech3]],
		supply_granted            = supplygranted,
		needed_cover              = 2,
		death_sounds              = "generic",
		noenergycost			  = false,
		factionname	              = "Neutral",
		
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
