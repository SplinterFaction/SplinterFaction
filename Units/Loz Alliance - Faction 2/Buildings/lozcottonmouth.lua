--------------------------------------------------------------------------------
-- Cottonmouth: floating torpedo launcher, built only on water. It is the Jericho's.
--------------------------------------------------------------------------------

unitName = "lozcottonmouth"

--------------------------------------------------------------------------------

humanName = [[Cottonmouth]]

objectName = "lozcottonmouth.s3o"
script = "lozcottonmouth_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Buildings/lozcottonmouth_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
