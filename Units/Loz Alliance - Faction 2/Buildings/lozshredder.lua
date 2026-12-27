--------------------------------------------------------------------------------
-- Shredder: floating anti-air platform, built only on water. It is the Rattlesnake's.
--------------------------------------------------------------------------------

unitName = "lozshredder"

--------------------------------------------------------------------------------

humanName = [[Shredder]]

objectName = "lozshredder.s3o"
script = "lozshredder_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Buildings/lozshredder_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
