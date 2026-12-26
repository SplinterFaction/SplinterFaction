-- Stats shared by the Federation and the Loz building (fedmediumsupplydepot, lozmediumsupplydepot). Not a unit by itself: both unit files set their own model, script and textures.
--------------------------------------------------------------------------------

local unitName                    = "mediumsupplydepot"

--------------------------------------------------------------------------------

local supplygranted				  = 100
local buildCostMetal 			  = 800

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
	energyStorage                 = 0,
	metalStorage                  = 0,
	energyUse                     = 0,
	explodeAs                     = "mediumBuildingExplosionGenericPurple",
	footprintX                    = 9,
	footprintZ                    = 9,
	idleAutoHeal                  = .5,
	idleTime                      = 2200,
	icontype                      = "structuresupplyt2",
	maxDamage                     = 1,
	maxSlope                      = 50,
	maxWaterDepth                 = 5000,
	floater                       = true, -- stands on water on its float base
	waterline                     = 1,
	--metalStorage                  = storage,
	name                          = "Medium Supply Depot",
	objectName                    = "mediumsupplydepot.s3o",
	script			              = "mediumsupplydepot_lus.lua",
	radarDistance                 = 0,
	repairable		              = false,
	selfDestructAs                = "mediumBuildingExplosionGenericPurple",
	sightDistance                 = 100,
	smoothAnim                    = true,
	unitname                      = unitName,
	workerTime                    = 0,
	yardMap                       = "oooo oooo oooo oooo",

	sfxtypes                      = {
		pieceExplosionGenerators  = {
			"deathceg3",
			"deathceg4",
		},
		
		explosiongenerators       = {
			"custom:blacksmoke",
			"custom:skyhatelasert2",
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
		unitguide = [[The Medium Supply Depot provides 100 supply capacity at Tier 2, enabling a meaningfully larger standing army than the basic depot allows. It has no storage or other function — it exists solely to raise your unit ceiling. Build them when your army composition is consistently hitting supply limits before you run out of metal to spend.]],
		unittype				  = "building",
		unitrole				  = "Economy",
		-- Build time is cost divided by a tier factor (alldefs_post), which makes a
		-- building this expensive go up in seconds and drain the whole economy
		-- while it does. This stretches the build without touching the cost.
		buildtimemultiplier       = 2.5,
		buildmenucategory		  = "Economy",
		simpleaiunittype          = "supplydepot",
		iseco                     = 1,
		needed_cover              = 2,
		supply_granted            = supplygranted,
		death_sounds              = "generic",
		armortype                 = "building",
		RequireTech				  = [[tech2]],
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
