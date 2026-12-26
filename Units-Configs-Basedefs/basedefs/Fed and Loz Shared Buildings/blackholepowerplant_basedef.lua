-- Stats shared by the Federation and the Loz building (fedblackholepowerplant, lozblackholepowerplant). Not a unit by itself: both unit files set their own model, script and textures.
--------------------------------------------------------------------------------

local unitName                    = "blackholepowerplant"

--------------------------------------------------------------------------------

local armortype					 = [[building]]
local energyproduced			 = [[20000]]
local techrequired				 = [[tech4]]

local buildCostMetal 			  = 54000
local maxDamage					  = buildCostMetal * 12.5

local unitDef                     = {
	activateWhenBuilt             = true,
	buildAngle                    = 2048,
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
	footprintX                    = 16,
	footprintZ                    = 16,
	icontype                      = "structureenergygeneratort4",
	idleAutoHeal                  = .5,
	idleTime                      = 2200,
	maxDamage                     = maxDamage,
	maxSlope                      = 60,
	maxWaterDepth                 = 5000,
	floater                       = true, -- stands on water on its float base
	waterline                     = 1,
	metalStorage                  = 0,
	name                          = [[Black Hole Power Facility]],
	objectName                    = "powerplant16x16.s3o",
	script						  = "blackholepowerplant.cob",
	onoffable                     = false,
	radarDistance                 = 0,
	repairable		              = false,
	selfDestructAs                = "hugeBuildingExplosionGenericBlueEMP",
	side                          = "CORE",
	sightDistance                 = 367,
	smoothAnim                    = true,
	unitname                      = unitName,
	yardMap                       = "oooooooooooooooo",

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
			"gdenergy",
		},
	},
	weapons                       = {
	},
	customParams                  = {
		floatbase                     = 34, -- on water the script lifts the building this far, onto its float base
		unitguide = [[The Black Hole Power Facility is the apex energy generator available to both factions, harnessing singularity-based power conversion to produce 20000 energy — more than any other structure in the game. Its enormous footprint, extreme cost, and Tier 4 requirement make it a late-game commitment, but a single facility can sustain an energy economy that nothing else can match at comparable size. Protect it accordingly.]],
		unittype				  = "building",
		unitrole				  = "Economy",
		-- Build time is cost divided by a tier factor (alldefs_post), which makes a
		-- building this expensive go up in seconds and drain the whole economy
		-- while it does. This stretches the build without touching the cost.
		buildtimemultiplier       = 4,
		buildmenucategory		  = "Economy",
		simpleaiunittype          = "energygenerator",
		buildcostenergyoverride   = 162000,
		iseco                     = 1,
		needed_cover              = 2,
		death_sounds              = "generic",
--		ProvideTech               = powerprovided,
--		ProvideTechRange          = powerradius,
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
--		groundtexselectxsize      = 400, -- optional
--		groundtexselectzsize      = 400, -- optional
		helptext                  = [[]],
	},
	useGroundDecal                = true,
	BuildingGroundDecalType       = "factorygroundplate.dds",
	BuildingGroundDecalSizeX      = 5,
	BuildingGroundDecalSizeY      = 5,
	BuildingGroundDecalDecaySpeed = 0.9,
}
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]     = unitDef })

--------------------------------------------------------------------------------
