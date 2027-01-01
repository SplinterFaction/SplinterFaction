--------------------------------------------------------------------------------
-- Vanguard: hover assault.
--------------------------------------------------------------------------------

unitName = "fedvanguard"

--------------------------------------------------------------------------------

humanName = [[Vanguard]]

objectName = "fedvanguard.s3o"
script = "fedvanguard_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 2/fedvanguard_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
