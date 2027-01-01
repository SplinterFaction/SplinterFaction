--------------------------------------------------------------------------------
-- Manta: hover ship killer.
--------------------------------------------------------------------------------

unitName = "fedmanta"

--------------------------------------------------------------------------------

humanName = [[Manta]]

objectName = "fedmanta.s3o"
script = "fedmanta_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 2/fedmanta_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
