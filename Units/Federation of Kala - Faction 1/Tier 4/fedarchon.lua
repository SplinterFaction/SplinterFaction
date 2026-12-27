--------------------------------------------------------------------------------
-- Archon: flagship.
--------------------------------------------------------------------------------

unitName = "fedarchon"

--------------------------------------------------------------------------------

humanName = [[Archon]]

objectName = "fedarchon.s3o"
script = "fedarchon_lus.lua"

tech = [[tech4]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 4/fedarchon_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
