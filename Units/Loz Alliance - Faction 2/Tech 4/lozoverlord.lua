--------------------------------------------------------------------------------
-- Overlord: flagship.
--------------------------------------------------------------------------------

unitName = "lozoverlord"

--------------------------------------------------------------------------------

humanName = [[Overlord]]

objectName = "lozoverlord.s3o"
script = "lozoverlord_lus.lua"

tech = [[tech4]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 4/lozoverlord_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
