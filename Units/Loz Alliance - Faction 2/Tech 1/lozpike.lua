--------------------------------------------------------------------------------
-- Pike: hover sub chaser.
--------------------------------------------------------------------------------

unitName = "lozpike"

--------------------------------------------------------------------------------

humanName = [[Pike]]

objectName = "lozpike.s3o"
script = "lozpike_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozpike_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
