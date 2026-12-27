--------------------------------------------------------------------------------
-- Mantis: torpedo bomber.
--------------------------------------------------------------------------------

unitName = "lozmantis"

--------------------------------------------------------------------------------

humanName = [[Mantis]]

objectName = "lozmantis.s3o"
script = "lozmantis_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 2/lozmantis_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
