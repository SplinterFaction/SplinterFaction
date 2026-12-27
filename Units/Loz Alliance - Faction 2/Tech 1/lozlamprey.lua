--------------------------------------------------------------------------------
-- Lamprey: light submarine.
--------------------------------------------------------------------------------

unitName = "lozlamprey"

--------------------------------------------------------------------------------

humanName = [[Lamprey]]

objectName = "lozlamprey.s3o"
script = "lozlamprey_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozlamprey_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
