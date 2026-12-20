-- UNITDEF -- warpath_lozspawner -- (WARPATH game mode: the Loz spawner)
--------------------------------------------------------------------------------

unitName = "warpath_lozspawner"

--------------------------------------------------------------------------------

-- A stand-in: it borrows the Loz Land Factory's model, script and def.
buildCostMetal = 5000

humanName = [[Loz Spawner]]

objectName = "f2landfac.s3o"
script = "f2landfac_lus.lua"
buildPicture = "f2landfac.png"

tech = [[tech0]]

hoverFactoryBuildList = Shared.buildListf2landfac
rosterSource = Shared.buildListf2landfac
rosterAir = Shared.buildListLozAirPlant

explodeAs = [[largebuildingexplosiongeneric]]

workertime = 1

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/f2landfac_basedef.lua")
VFS.Include("units-configs-basedefs/basedefs/warpath/warpath_spawner_basedef.lua")

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]     = unitDef })

--------------------------------------------------------------------------------
