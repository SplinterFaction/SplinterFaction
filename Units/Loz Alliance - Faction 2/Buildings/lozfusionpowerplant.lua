-- The Loz fusionpowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/fusionpowerplant_basedef.lua")["fusionpowerplant"]

unitDef.unitname = "lozfusionpowerplant"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozfusionpowerplant.s3o"
unitDef.script = "lozfusionpowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozfusionpowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { lozfusionpowerplant = unitDef }
