--------------------------------------------------------------------------------
-- Osprey: torpedo bomber.
--------------------------------------------------------------------------------

unitName = "fedosprey"

--------------------------------------------------------------------------------

humanName = [[Osprey]]

objectName = "fedosprey.s3o"
script = "fedosprey_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 2/fedosprey_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
