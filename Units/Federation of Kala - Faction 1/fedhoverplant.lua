--------------------------------------------------------------------------------

unitName = "fedhoverplant"

--------------------------------------------------------------------------------

buildCostMetal = 100

humanName = [[Federation Hover Factory]]

objectName = "fedhoverplant.s3o"
script = "fedhoverplant_lus.lua"

tech = [[tech1]]

buildlist = Shared.buildListFedHoverPlant

explodeAs = [[largebuildingexplosiongeneric]]

workertime = 1 -- Baseline because this gets multiplied in the tech based factory buildspeed gadget

faction = [[Federation of Kala]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/hoverplant_basedef.lua")

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]      = unitDef })

--------------------------------------------------------------------------------
