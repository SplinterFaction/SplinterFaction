-- Stats shared by the Federation and the Loz building (fedfusionpowerplant, lozfusionpowerplant). Not a unit by itself: both unit files set their own model, script and textures.
--------------------------------------------------------------------------------

local unitName                    = "fusionpowerplant"

--------------------------------------------------------------------------------

local armortype					 = [[building]]
local techrequired				 = [[tech2]]
local energyproduced			 = [[450]]

local buildCostMetal 			  = 1600
local maxDamage					  = buildCostMetal * 12.5

local unitDef                     = {
	activateWhenBuilt             = true,
	buildAngle                    = 2048,
	buildCostEnergy               = 0,
	buildCostMetal                = buildCostMetal,
	buildingMask				  = 0,
	builder                       = false,
	buildTime                     = 5,
	canAttack			          = false,
	category                      = "BUILDING",
	description                   = [[Produces +]] .. energyproduced .. [[ Energy]],
	energyMake                    = energyproduced,
	energyStorage                 = 0,
	explodeAs                     = "largeBuildingExplosionGenericBlueEMP",
	footprintX                    = 9,
	footprintZ                    = 9,
	iconType                      = "structureenergygeneratort2",
	idleAutoHeal                  = .5,
	idleTime                      = 2200,
	maxDamage                     = maxDamage,
	maxSlope                      = 60,
	maxWaterDepth                 = 5000,
	floater                       = true, -- stands on water on its float base
	waterline                     = 1,
	metalStorage                  = 0,
	name                          = "Fusion Energy Generator",
	objectName                    = "fusionpowerplant2.s3o",
	script						  = "fusionpowerplant_lus.lua",
	onoffable			          = false,
	radarDistance                 = 0,
	repairable		              = false,
	selfDestructAs                = "largeBuildingExplosionGenericBlueEMP",
	side                          = "ARM",
	sightDistance                 = 367,
	smoothAnim                    = true,
	unitname                      = unitName,
	workerTime                    = 0,
	yardMap                       = "oooooooo oooooooo oooooooo oooooooo oooooooo oooooooo oooooooo oooooooo",

	sfxtypes                      = {
		pieceExplosionGenerators  = {
			"deathceg3",
			"deathceg4",
		},
		explosiongenerators       = {
			"custom:blacksmoke",
			"custom:empty",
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
		unitguide = [[The Fusion Energy Generator is the Tier 2 power plant, producing 450 energy from a medium-sized installation. It represents a meaningful step up from the Fission Generator and provides a stable energy foundation for mid-game economies without requiring the investment of higher-tier structures. Build several to sustain the energy demands that Tier 2 units and upgrades introduce.]],
		unittype				  = "building",
		unitrole				  = "Economy",
		-- Build time is cost divided by a tier factor (alldefs_post), which makes a
		-- building this expensive go up in seconds and drain the whole economy
		-- while it does. This stretches the build without touching the cost.
		buildtimemultiplier       = 2,
		buildmenucategory		  = "Economy",
		simpleaiunittype          = "energygenerator",
		buildcostenergyoverride   = 4800,
		iseco                     = 1,
		needed_cover              = 2,
		death_sounds              = "generic",
		RequireTech				 = techrequired,
--		ProvideTech               = techprovided,
--		ProvideTechRange          = powerradius,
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
--		groundtexselectxsize      = 600, -- optional
--		groundtexselectzsize      = 600, -- optional
		helptext                  = [[]],
	},
	useGroundDecal                = true,
	BuildingGroundDecalType       = "factorygroundplate.dds",
	BuildingGroundDecalSizeX      = 10,
	BuildingGroundDecalSizeY      = 10,
	BuildingGroundDecalDecaySpeed = 0.9,
}


--------------------------------------------------------------------------------

return lowerkeys({ [unitName]     = unitDef })

--------------------------------------------------------------------------------
