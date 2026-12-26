--------------------------------------------------------------------------------
-- Ravager: floating gun turret, built only on water. It is the Jericho's
-- definition with the changes below, so the two keep the same weapon.
--------------------------------------------------------------------------------

unitName = [[lozravager]]

--------------------------------------------------------------------------------

humanName = [[Ravager]]

buildtimemultiplier = 0.75

objectName = [[lozravager.s3o]]
script = [[lozravager_lus.lua]]

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/buildings/lozjericho_basedef.lua")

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
		def                = "flamethrower",
		badTargetCategory  = "BUILDING",
		onlyTargetCategory = "GROUND BUILDING SHIP",
	},
}

local cp = unitDef.customParams
cp.unitguide         = [[The Ravager is the Loz Alliance's Tier 1 floating gun turret. It carries the Jericho's gamma ray beam on an armoured caisson and is built only on water. It burns down corvettes and anything else on the surface that comes into its short range, and it also fires at units and buildings on a nearby shore. It cannot touch submarines or aircraft, so pair it with a Cottonmouth and anti-air.]]
cp.unitrole          = "Floating Gun Turret"
cp.buildmenucategory = "Naval"
cp.floatbase         = 7
cp.ai_ignore         = 1 -- the skirmish AIs do not know where to put it
cp.normaltex         = "unittextures/lozravager_normal.dds"
cp.corpse            = "lozravager_dead"

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
