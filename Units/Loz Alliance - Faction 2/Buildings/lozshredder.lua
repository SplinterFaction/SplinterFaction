--------------------------------------------------------------------------------
-- Shredder: floating anti-air platform, built only on water. It is the Rattlesnake's
-- definition with the changes below, so the two keep the same weapon.
--------------------------------------------------------------------------------

unitName = [[lozshredder]]

--------------------------------------------------------------------------------

humanName = [[Shredder]]

buildtimemultiplier = 0.75

objectName = [[lozshredder.s3o]]
script = [[lozshredder_lus.lua]]

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/buildings/lozrattlesnake_basedef.lua")

unitDef.description      = [[Floating Anti-Air Platform]]
unitDef.buildCostMetal   = 2000
unitDef.footprintX       = 5
unitDef.footprintZ       = 5
unitDef.yardMap          = "ooooo ooooo ooooo ooooo ooooo"
unitDef.iconType         = "seaaat2"

-- on water only, riding on its float base (see Scripts/headers/building_includes_lus.lua)
unitDef.floater          = true
unitDef.waterline        = 1
unitDef.minWaterDepth    = 20
unitDef.maxWaterDepth    = 5000
unitDef.useGroundDecal   = false


local cp = unitDef.customParams
cp.unitguide         = [[The Shredder is the Loz Alliance's Tier 2 floating anti-air platform, built only on water. It fires the Rattlesnake's high explosive flak from an armoured tub and covers a wide area of sea against bombers and torpedo aircraft. It can only fire at aircraft.]]
cp.unitrole          = "Floating Anti-Air"
cp.buildmenucategory = "Naval"
cp.floatbase         = 7
cp.ai_ignore         = 1 -- the skirmish AIs do not know where to put it
cp.normaltex         = "unittextures/lozshredder_normal.dds"
cp.corpse            = "lozshredder_dead"

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
