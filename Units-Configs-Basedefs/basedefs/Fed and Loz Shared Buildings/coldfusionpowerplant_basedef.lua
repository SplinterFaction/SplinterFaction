-- Stats shared by the Federation and the Loz building (fedcoldfusionpowerplant, lozcoldfusionpowerplant). Not a unit by itself: both unit files set their own model, script and textures.
--------------------------------------------------------------------------------

local unitName                    = "coldfusionpowerplant"

--------------------------------------------------------------------------------

local armortype					 = [[building]]
local techrequired				 = [[tech3]]
local energyproduced			 = [[2700]]

local buildCostMetal 			  = 8000
local maxDamage					  = buildCostMetal * 12.5

local unitDef                     = {
	activateWhenBuilt             = true,
	buildAngle                    = 2500,
	buildCostEnergy               = 0,
	buildCostMetal                = buildCostMetal,
	builder                       = false,
	buildTime                     = 5,
	canAttack			          = false,
	category                      = "BUILDING",
	description                   = [[Produces +]] .. energyproduced .. [[ Energy]],
	energyStorage                 = 0,
	energyMake                    = energyproduced,
	explodeAs                     = "hugeBuildingExplosionGenericBlueEMP",
	footprintX                    = 17,
	footprintZ                    = 17,
	iconType                      = "structureenergygeneratort3",
	idleAutoHeal                  = .5,
	idleTime                      = 2200,
	maxDamage                     = maxDamage,
	maxSlope                      = 60,
	maxWaterDepth                 = 5000,
	floater                       = true, -- stands on water on its float base
	waterline                     = 1,
	metalStorage                  = 0,
	name                          = "Cold Fusion Energy Generator",
	objectName                    = "coldfusionpowerplant2.s3o",
	script						  = "coldfusionpowerplant_lus.lua",
	onoffable 		              = false,
	radarDistance                 = 0,
	repairable		              = false,
	selfDestructAs                = "hugeBuildingExplosionGenericBlueEMP",
	side                          = "ARM",
	sightDistance                 = 367,
	smoothAnim                    = true,
	unitname                      = unitName,
	yardMap                       = "oooooooooooo oooooooooooo oooooooooooo oooooooooooo oooooooooooo oooooooooooo oooooooooooo oooooooooooo oooooooooooo oooooooooooo oooooooooooo oooooooooooo",

	sfxtypes                      = { 
		pieceExplosionGenerators  = { 
			"deathceg3", 
			"deathceg4", 
		}, 

		explosiongenerators       = {
			"custom:blacksmoke",
			"custom:empty",
			"custom:skyhatelasert3",
		},
	},
	sounds                        = {
		underattack               = "unitsunderattack1",
		select                    = {
			"gdenergy.wav",
		},
	},
	weapons                       = {
	},
	customParams                  = {
		floatbase                     = 34, -- on water the script lifts the building this far, onto its float base
		unitguide = [[The Cold Fusion Energy Generator is the Tier 3 power plant, producing 2700 energy from a large footprint installation. It sits between the Fusion Generator and the Black Hole Facility in both cost and output, filling the Tier 3 energy gap for commanders who need substantial power before reaching the game's final tier. Its explosion is spectacular — build it somewhere defensible.]],
		unittype				  = "building",
		unitrole				  = "Economy",
		-- Build time is cost divided by a tier factor (alldefs_post), which makes a
		-- building this expensive go up in seconds and drain the whole economy
		-- while it does. This stretches the build without touching the cost.
		buildtimemultiplier       = 4,
		buildmenucategory		  = "Economy",
		simpleaiunittype          = "energygenerator",
		buildcostenergyoverride   = 24000,
		iseco                     = 1,
		needed_cover              = 5,
		death_sounds              = "generic",
		RequireTech				 = techrequired,
		armortype                 = armortype,
		noenergycost			  = false,
--		supply_granted            = supplygranted,
		factionname	              = "Neutral",
		
--		groundtexselectimg        = ":nc:bitmaps/power/power.png",
--		groundtexselectimg1       = ":nc:bitmaps/power/power1.png",
--		groundtexselectimg2       = ":nc:bitmaps/power/power2.png",
--		groundtexselectimg3       = ":nc:bitmaps/power/power3.png",
--		groundtexselectimg4       = ":nc:bitmaps/power/power4.png",
--		groundtexselectimg5       = ":nc:bitmaps/power/power5.png",
--		groundtexselectimg6       = ":nc:bitmaps/power/power6.png",
--		groundtexselectxsize      = 800, -- optional
--		groundtexselectzsize      = 800, -- optional
		helptext                  = [[]],
	},
	useGroundDecal                = true,
	BuildingGroundDecalType       = "factorygroundplate.dds",
	BuildingGroundDecalSizeX      = 14,
	BuildingGroundDecalSizeY      = 14,
	BuildingGroundDecalDecaySpeed = 0.9,
}

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]     = unitDef })

--------------------------------------------------------------------------------
