--------------------------------------------------------------------------------
-- Firefly: hover anti-air.
--------------------------------------------------------------------------------

unitName = "lozfirefly"

--------------------------------------------------------------------------------

humanName = [[Firefly]]

objectName = "lozfirefly.s3o"
script = "lozfirefly_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 2/lozfirefly_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
