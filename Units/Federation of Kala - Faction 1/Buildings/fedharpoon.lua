--------------------------------------------------------------------------------
-- Harpoon: floating torpedo launcher, built only on water. It is the Menlo's.
--------------------------------------------------------------------------------

unitName = "fedharpoon"

--------------------------------------------------------------------------------

humanName = [[Harpoon]]

objectName = "fedharpoon.s3o"
script = "fedharpoon_lus.lua"

tech = [[tech1]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Buildings/fedharpoon_basedef.lua")

unitDef.weaponDefs = weaponDefs

--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
