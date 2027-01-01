--------------------------------------------------------------------------------
-- Thresher: hover sub hunter.
--------------------------------------------------------------------------------

unitName = "fedthresher"

--------------------------------------------------------------------------------

humanName = [[Thresher]]

objectName = "fedthresher.s3o"
script = "fedthresher_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 2/fedthresher_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
