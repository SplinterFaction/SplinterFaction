--------------------------------------------------------------------------------
-- Behemoth: hover assault.
--------------------------------------------------------------------------------

unitName = "lozbehemoth"

--------------------------------------------------------------------------------

humanName = [[Behemoth]]

objectName = "lozbehemoth.s3o"
script = "lozbehemoth_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 2/lozbehemoth_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
