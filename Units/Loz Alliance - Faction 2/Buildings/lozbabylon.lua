--------------------------------------------------------------------------------
-- Babylon: floating anti-ship battery, built only on water. It is the Annihilator's.
--------------------------------------------------------------------------------

unitName = "lozbabylon"

--------------------------------------------------------------------------------

humanName = [[Babylon]]

objectName = "lozbabylon.s3o"
script = "lozbabylon_lus.lua"

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Buildings/lozbabylon_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
