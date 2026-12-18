-- The Loz blackholepowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/blackholepowerplant_basedef.lua")["blackholepowerplant"]

unitDef.unitname = "lozblackholepowerplant"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozblackholepowerplant.s3o"
unitDef.script = "lozblackholepowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozblackholepowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { lozblackholepowerplant = unitDef }
