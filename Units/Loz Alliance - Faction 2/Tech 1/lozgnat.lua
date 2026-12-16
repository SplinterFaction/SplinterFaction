--------------------------------------------------------------------------------

unitName = "lozgnat"

--------------------------------------------------------------------------------

humanName = [[Gnat]]

objectName = "lozgnat.s3o"
script = "lozgnat_lus.lua"


tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozgnat_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
