--------------------------------------------------------------------------------

unitName = "fedswift"

--------------------------------------------------------------------------------

humanName = [[Swift]]

objectName = "fedswift.s3o"
script = "fedswift_lus.lua"


tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedswift_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
