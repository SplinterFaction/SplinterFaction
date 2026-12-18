-- The Federation researchcenter: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/researchcenter_basedef.lua")["researchcenter"]

unitDef.unitname = "fedresearchcenter"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedresearchcenter.s3o"
unitDef.script = "fedresearchcenter_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedresearchcenter_normal.dds"
unitDef.customparams.buckettex = nil

return { fedresearchcenter = unitDef }
