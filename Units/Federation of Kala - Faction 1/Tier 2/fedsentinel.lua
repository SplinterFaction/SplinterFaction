--------------------------------------------------------------------------------
-- Sentinel: hover anti-air.
--------------------------------------------------------------------------------

unitName = "fedsentinel"

--------------------------------------------------------------------------------

humanName = [[Sentinel]]

objectName = "fedsentinel.s3o"
script = "fedsentinel_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 2/fedsentinel_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
