-- The Loz supplydepot: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units/Fed and Loz Shared Buildings/supplydepot.lua")["supplydepot"]

unitDef.unitname = "lozsupplydepot"
unitDef.objectname = "lozsupplydepot.s3o"
unitDef.script = "lozsupplydepot_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozsupplydepot_normal.dds"
unitDef.customparams.buckettex = nil

return { lozsupplydepot = unitDef }
