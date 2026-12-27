--------------------------------------------------------------------------------
-- Lancer: floating anti-air platform, built only on water. It is the Javelin's.
--------------------------------------------------------------------------------

unitName = "fedlancer"

--------------------------------------------------------------------------------

humanName = [[Lancer]]

objectName = "fedlancer.s3o"
script = "fedlancer_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Buildings/fedlancer_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
