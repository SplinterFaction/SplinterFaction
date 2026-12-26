--------------------------------------------------------------------------------
-- Cottonmouth: floating torpedo launcher, built only on water. It is the Jericho's
-- definition with the changes below, so the two keep the same weapon.
--------------------------------------------------------------------------------

unitName = [[lozcottonmouth]]

--------------------------------------------------------------------------------

humanName = [[Cottonmouth]]

buildtimemultiplier = 0.75

objectName = [[lozcottonmouth.s3o]]
script = [[lozcottonmouth_lus.lua]]

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
-- the torpedo is the corvette's, so the two stay in step
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozsnake_basedef.lua")
local torpedo = weaponDefs.torpedo

VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/buildings/lozjericho_basedef.lua")

unitDef.description      = [[Floating Torpedo Launcher]]
unitDef.buildCostMetal   = 450
unitDef.footprintX       = 3
unitDef.footprintZ       = 3
unitDef.yardMap          = "ooo ooo ooo"
unitDef.iconType         = "seatorpedot1"

-- on water only, riding on its float base (see Scripts/headers/building_includes_lus.lua)
unitDef.floater          = true
unitDef.waterline        = 1
unitDef.minWaterDepth    = 20
unitDef.maxWaterDepth    = 5000
unitDef.useGroundDecal   = false

weaponDefs = { torpedo = torpedo }
torpedo.range = 700 -- a fixed launcher out-ranges the corvettes a little
torpedo.tracks = true -- it drops from the deck into the water, then homes; unguided it would dive past its target
torpedo.turnrate = 20000
unitDef.weapons = {
	[1] = {
		def                = "torpedo",
		badTargetCategory  = "BUILDING",
		onlyTargetCategory = "SUBMARINE SHIP BUILDING GROUND",
	},
}

local cp = unitDef.customParams
cp.unitguide         = [[The Cottonmouth is the Loz Alliance's Tier 1 floating torpedo launcher, built only on water. Its torpedoes hit ships, submarines, buildings on the seabed and land units that try to walk across the bottom. It is the basic answer to submarines for a base on the water. Torpedoes cannot leave the water, so it does nothing against aircraft or targets on dry land.]]
cp.unitrole          = "Floating Torpedo Launcher"
cp.buildmenucategory = "Naval"
cp.floatbase         = 7
cp.ring_radius       = "700"
cp.ai_ignore         = 1 -- the skirmish AIs do not know where to put it
cp.normaltex         = "unittextures/lozcottonmouth_normal.dds"
cp.corpse            = "lozcottonmouth_dead"

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
