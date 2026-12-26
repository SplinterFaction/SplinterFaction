-- Stats shared by the Federation and the Loz building (fedgeothermalpowerplant, lozgeothermalpowerplant). Not a unit by itself: both unit files set their own model, script and textures.
--------------------------------------------------------------------------------

local unitName                    = "geothermalpowerplant"

--------------------------------------------------------------------------------

local techrequired				 = [[tech1]]
local energyproduced			 = [[350]]

local buildCostMetal 			  = 650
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
	maxWaterDepth                 = 5000, -- also stands on a vent on the seabed
	metalStorage                  = 0,
	name                          = "Geothermal Energy Generator",
	objectName                    = "geothermalpowerplant.s3o",
	script						  = "geothermalpowerplant_lus.lua",
	onoffable			          = false,
	radarDistance                 = 0,
	repairable		              = false,
	selfDestructAs                = "largeBuildingExplosionGenericBlueEMP",
	side                          = "ARM",
	sightDistance                 = 367,
	smoothAnim                    = true,
	unitname                      = unitName,
	workerTime                    = 0,
	yardMap                       = "oooogoooo oooogoooo oooogoooo oooogoooo oooogoooo oooogoooo oooogoooo oooogoooo oooogoooo",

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
		unitguide = [[The Geothermal Energy Generator taps into natural thermal vents to produce 350 energy at Tier 1, giving most of a Fusion Generator's output a tier earlier and at well under half the cost. It must be placed on geothermal vent terrain. If your map has accessible vents, this is one of the most efficient early energy investments available to either faction.]],
		unittype				  = "building",
		unitrole				  = "Economy",
		buildmenucategory         = "Geothermal",
		simpleaiunittype          = "energygenerator",
		iseco                     = 1,
		needed_cover              = 2,
		death_sounds              = "generic",
		RequireTech				 = techrequired,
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
