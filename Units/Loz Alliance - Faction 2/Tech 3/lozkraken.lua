--------------------------------------------------------------------------------
-- Kraken: bombardment submarine.
--------------------------------------------------------------------------------

unitName = "lozkraken"

--------------------------------------------------------------------------------

humanName = [[Kraken]]

objectName = "lozkraken.s3o"
script = "lozkraken_lus.lua"

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 3/lozkraken_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
