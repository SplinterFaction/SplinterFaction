--------------------------------------------------------------------------------
-- Trident: floating anti-ship battery, built only on water. It is the Guardian's
-- definition with the changes below, so the two keep the same weapon.
--------------------------------------------------------------------------------

unitName = [[fedtrident]]

--------------------------------------------------------------------------------

humanName = [[Trident]]

buildtimemultiplier = 0.75

objectName = [[fedtrident.s3o]]
script = [[fedtrident_lus.lua]]

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/buildings/fedguardian_basedef.lua")

unitDef.description      = [[Floating Anti-Ship Battery]]
unitDef.buildCostMetal   = 15000
unitDef.footprintX       = 7
unitDef.footprintZ       = 7
unitDef.yardMap          = "ooooooo ooooooo ooooooo ooooooo ooooooo ooooooo ooooooo"
unitDef.iconType         = "seadefenset3"

-- on water only, riding on its float base (see Scripts/headers/building_includes_lus.lua)
unitDef.floater          = true
unitDef.waterline        = 1
unitDef.minWaterDepth    = 20
unitDef.maxWaterDepth    = 5000
unitDef.useGroundDecal   = false

unitDef.weapons = {
	[1] = {
		def                = "plasmacannon",
		onlyTargetCategory = "SHIP",
	},
}

local cp = unitDef.customParams
cp.unitguide         = [[The Trident is the Federation's Tier 3 floating anti-ship battery, built only on water. Its twin heavy plasma cannons fire only at surface ships: never at land units, buildings, submarines or aircraft. It makes a stretch of sea very costly for a fleet to enter, but cruisers and the Leviathan out-range it, and so does the Kraken's siege torpedo.]]
cp.unitrole          = "Floating Anti-Ship Battery"
cp.buildmenucategory = "Naval"
cp.floatbase         = 9
cp.ai_ignore         = 1 -- the skirmish AIs do not know where to put it
cp.normaltex         = "unittextures/fedtrident_normal.dds"
cp.corpse            = "fedtrident_dead"

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
