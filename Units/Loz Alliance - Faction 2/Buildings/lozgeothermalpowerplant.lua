-- The Loz geothermalpowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/geothermalpowerplant_basedef.lua")["geothermalpowerplant"]

unitDef.unitname = "lozgeothermalpowerplant"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozgeothermalpowerplant.s3o"
unitDef.script = "lozgeothermalpowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozgeothermalpowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { lozgeothermalpowerplant = unitDef }
