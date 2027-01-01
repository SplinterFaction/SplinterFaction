--------------------------------------------------------------------------------

unitName = "lozhoverplant"

--------------------------------------------------------------------------------

buildCostMetal = 100

humanName = [[Loz Hover Factory]]

objectName = "lozhoverplant.s3o"
script = "lozhoverplant_lus.lua"

tech = [[tech1]]

buildlist = Shared.buildListLozHoverPlant

explodeAs = [[largebuildingexplosiongeneric]]

workertime = 1 -- Baseline because this gets multiplied in the tech based factory buildspeed gadget

faction = [[Loz Alliance]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/hoverplant_basedef.lua")

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]      = unitDef })

--------------------------------------------------------------------------------
