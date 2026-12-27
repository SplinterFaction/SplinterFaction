--------------------------------------------------------------------------------
-- Kestrel: the Sovereign's drone.
-- It is in no build list: carriers make their own (LuaRules/Gadgets/unit_drone_carrier.lua).
--------------------------------------------------------------------------------

unitName = "fedkestrel"

--------------------------------------------------------------------------------

humanName = [[Kestrel]]

objectName = "fedkestrel.s3o"
script = "fedkestrel_lus.lua"

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 3/fedkestrel_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
