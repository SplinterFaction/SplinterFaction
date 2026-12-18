--------------------------------------------------------------------------------

unitName = [[healstation]]

--------------------------------------------------------------------------------

humanName = [[Healstation]]

objectName = [[fedhealstation.s3o]]
script = [[healstation_lus.lua]]

buildCostMetal = 500

workerTime = 1
buildDistance = 350

tech = [[tech2]]

VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/healstation_basedef.lua")

unitDef.weaponDefs = weaponDefs
unitDef.customParams.factionname = "Federation of Kala"
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------