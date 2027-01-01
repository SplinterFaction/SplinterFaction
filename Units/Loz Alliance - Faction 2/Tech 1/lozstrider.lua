--------------------------------------------------------------------------------
-- Strider: hover raider.
--------------------------------------------------------------------------------

unitName = "lozstrider"

--------------------------------------------------------------------------------

humanName = [[Strider]]

objectName = "lozstrider.s3o"
script = "lozstrider_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozstrider_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
