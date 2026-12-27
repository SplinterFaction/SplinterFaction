--------------------------------------------------------------------------------
-- Trident: floating anti-ship battery, built only on water. It is the Guardian's.
--------------------------------------------------------------------------------

unitName = "fedtrident"

--------------------------------------------------------------------------------

humanName = [[Trident]]

objectName = "fedtrident.s3o"
script = "fedtrident_lus.lua"

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Buildings/fedtrident_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
