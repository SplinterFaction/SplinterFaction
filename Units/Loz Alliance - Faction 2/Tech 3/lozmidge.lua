--------------------------------------------------------------------------------
-- Midge: the Broodmother's drone.
-- It is in no build list: carriers make their own (LuaRules/Gadgets/unit_drone_carrier.lua).
--------------------------------------------------------------------------------

unitName = "lozmidge"

--------------------------------------------------------------------------------

humanName = [[Midge]]

objectName = "lozmidge.s3o"
script = "lozmidge_lus.lua"

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 3/lozmidge_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
