--------------------------------------------------------------------------------
-- Templar: anti-air escort.
--------------------------------------------------------------------------------

unitName = "fedtemplar"

--------------------------------------------------------------------------------

humanName = [[Templar]]

objectName = "fedtemplar.s3o"
script = "fedtemplar_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 2/fedtemplar_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
