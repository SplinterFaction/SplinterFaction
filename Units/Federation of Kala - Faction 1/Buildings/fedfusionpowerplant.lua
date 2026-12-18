-- The Federation fusionpowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/fusionpowerplant_basedef.lua")["fusionpowerplant"]

unitDef.unitname = "fedfusionpowerplant"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedfusionpowerplant.s3o"
unitDef.script = "fedfusionpowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedfusionpowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { fedfusionpowerplant = unitDef }
