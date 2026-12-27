--------------------------------------------------------------------------------
-- Inquisitor: submarine hunter.
--------------------------------------------------------------------------------

unitName = "fedinquisitor"

--------------------------------------------------------------------------------

humanName = [[Inquisitor]]

objectName = "fedinquisitor.s3o"
script = "fedinquisitor_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 2/fedinquisitor_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
