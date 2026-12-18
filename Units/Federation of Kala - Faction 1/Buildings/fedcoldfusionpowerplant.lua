-- The Federation coldfusionpowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/coldfusionpowerplant_basedef.lua")["coldfusionpowerplant"]

unitDef.unitname = "fedcoldfusionpowerplant"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedcoldfusionpowerplant.s3o"
unitDef.script = "fedcoldfusionpowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedcoldfusionpowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { fedcoldfusionpowerplant = unitDef }
