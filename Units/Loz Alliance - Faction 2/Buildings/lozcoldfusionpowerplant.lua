-- The Loz coldfusionpowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/coldfusionpowerplant_basedef.lua")["coldfusionpowerplant"]

unitDef.unitname = "lozcoldfusionpowerplant"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozcoldfusionpowerplant.s3o"
unitDef.script = "lozcoldfusionpowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozcoldfusionpowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { lozcoldfusionpowerplant = unitDef }
