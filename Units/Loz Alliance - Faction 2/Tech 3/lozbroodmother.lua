--------------------------------------------------------------------------------
-- Broodmother: drone carrier.
--------------------------------------------------------------------------------

unitName = "lozbroodmother"

--------------------------------------------------------------------------------

humanName = [[Broodmother]]

objectName = "lozbroodmother.s3o"
script = "lozbroodmother_lus.lua"

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 3/lozbroodmother_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
