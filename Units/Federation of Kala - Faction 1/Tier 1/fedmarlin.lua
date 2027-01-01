--------------------------------------------------------------------------------
-- Marlin: hover raider.
--------------------------------------------------------------------------------

unitName = "fedmarlin"

--------------------------------------------------------------------------------

humanName = [[Marlin]]

objectName = "fedmarlin.s3o"
script = "fedmarlin_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedmarlin_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
