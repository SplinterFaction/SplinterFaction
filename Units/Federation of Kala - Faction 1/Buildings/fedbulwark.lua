--------------------------------------------------------------------------------
-- Bulwark: floating gun turret, built only on water. It is the Menlo's
-- definition with the changes below, so the two keep the same weapon.
--------------------------------------------------------------------------------

unitName = [[fedbulwark]]

--------------------------------------------------------------------------------

humanName = [[Bulwark]]

buildtimemultiplier = 0.75

objectName = [[fedbulwark.s3o]]
script = [[fedbulwark_lus.lua]]

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/buildings/fedmenlo_basedef.lua")

unitDef.description      = [[Floating Gun Turret]]
unitDef.buildCostMetal   = 400
unitDef.footprintX       = 3
unitDef.footprintZ       = 3
unitDef.yardMap          = "ooo ooo ooo"
unitDef.iconType         = "seadefenset1"

-- on water only, riding on its float base (see Scripts/headers/building_includes_lus.lua)
unitDef.floater          = true
unitDef.waterline        = 1
unitDef.minWaterDepth    = 20
unitDef.maxWaterDepth    = 5000
unitDef.useGroundDecal   = false

unitDef.weapons = {
	[1] = {
		def                = "particlebeamcannon",
		badTargetCategory  = "BUILDING",
		onlyTargetCategory = "GROUND BUILDING SHIP",
	},
}

local cp = unitDef.customParams
cp.unitguide         = [[The Bulwark is the Federation's Tier 1 floating gun turret. It carries the Menlo's rapid particle beam on a pontoon platform and is built only on water. It cuts down corvettes and anything else on the surface that comes into its short range, and it also fires at units and buildings on a nearby shore. It cannot touch submarines or aircraft, so pair it with a Harpoon and anti-air.]]
cp.unitrole          = "Floating Gun Turret"
cp.buildmenucategory = "Naval"
cp.floatbase         = 7
cp.ai_ignore         = 1 -- the skirmish AIs do not know where to put it
cp.normaltex         = "unittextures/fedbulwark_normal.dds"
cp.corpse            = "fedbulwark_dead"

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
