-- The Loz researchcenter: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/researchcenter_basedef.lua")["researchcenter"]

unitDef.unitname = "lozresearchcenter"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozresearchcenter.s3o"
unitDef.script = "lozresearchcenter_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozresearchcenter_normal.dds"
unitDef.customparams.buckettex = nil

return { lozresearchcenter = unitDef }
