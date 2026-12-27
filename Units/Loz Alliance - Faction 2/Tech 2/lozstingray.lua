--------------------------------------------------------------------------------
-- Stingray: attack submarine.
--------------------------------------------------------------------------------

unitName = "lozstingray"

--------------------------------------------------------------------------------

humanName = [[Stingray]]

objectName = "lozstingray.s3o"
script = "lozstingray_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 2/lozstingray_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
