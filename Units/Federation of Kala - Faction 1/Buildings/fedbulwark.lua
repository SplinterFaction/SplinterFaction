--------------------------------------------------------------------------------
-- Bulwark: floating gun turret, built only on water. It is the Menlo's.
--------------------------------------------------------------------------------

unitName = "fedbulwark"

--------------------------------------------------------------------------------

humanName = [[Bulwark]]

objectName = "fedbulwark.s3o"
script = "fedbulwark_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Buildings/fedbulwark_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
