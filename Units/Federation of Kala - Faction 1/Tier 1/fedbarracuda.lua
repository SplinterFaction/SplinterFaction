--------------------------------------------------------------------------------
-- Barracuda: light submarine.
--------------------------------------------------------------------------------

unitName = "fedbarracuda"

--------------------------------------------------------------------------------

humanName = [[Barracuda]]

objectName = "fedbarracuda.s3o"
script = "fedbarracuda_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedbarracuda_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
