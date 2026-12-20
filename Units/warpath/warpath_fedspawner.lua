-- UNITDEF -- warpath_fedspawner -- (WARPATH game mode: the Federation spawner)
--------------------------------------------------------------------------------

unitName = "warpath_fedspawner"

--------------------------------------------------------------------------------

-- A stand-in: it borrows the Federation Land Factory's model, script and def.
buildCostMetal = 5000

humanName = [[Federation Spawner]]

objectName = "f1landfac.s3o"
script = "f1landfac_lus.lua"
buildPicture = "f1landfac.png"

tech = [[tech0]]

F1LandFacBuildList = Shared.buildListf1landfac
rosterSource = Shared.buildListf1landfac
rosterAir = Shared.buildListFedAirPlant

explodeAs = [[largebuildingexplosiongeneric]]

workertime = 1

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/f1landfac_basedef.lua")
VFS.Include("units-configs-basedefs/basedefs/warpath/warpath_spawner_basedef.lua")

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]      = unitDef })

--------------------------------------------------------------------------------
