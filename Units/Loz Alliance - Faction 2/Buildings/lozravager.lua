--------------------------------------------------------------------------------
-- Ravager: floating gun turret, built only on water. It is the Jericho's.
--------------------------------------------------------------------------------

unitName = "lozravager"

--------------------------------------------------------------------------------

humanName = [[Ravager]]

objectName = "lozravager.s3o"
script = "lozravager_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Buildings/lozravager_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
