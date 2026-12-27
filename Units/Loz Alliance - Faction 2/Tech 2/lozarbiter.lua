--------------------------------------------------------------------------------
-- Arbiter: anti-air escort.
--------------------------------------------------------------------------------

unitName = "lozarbiter"

--------------------------------------------------------------------------------

humanName = [[Arbiter]]

objectName = "lozarbiter.s3o"
script = "lozarbiter_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 2/lozarbiter_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
