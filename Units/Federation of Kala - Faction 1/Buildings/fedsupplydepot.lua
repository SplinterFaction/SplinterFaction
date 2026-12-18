-- The Federation supplydepot: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/supplydepot_basedef.lua")["supplydepot"]

unitDef.unitname = "fedsupplydepot"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedsupplydepot.s3o"
unitDef.script = "fedsupplydepot_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedsupplydepot_normal.dds"
unitDef.customparams.buckettex = nil

return { fedsupplydepot = unitDef }
