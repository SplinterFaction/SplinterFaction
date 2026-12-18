-- The Federation mediumsupplydepot: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/mediumsupplydepot_basedef.lua")["mediumsupplydepot"]

unitDef.unitname = "fedmediumsupplydepot"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedmediumsupplydepot.s3o"
unitDef.script = "fedmediumsupplydepot_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedmediumsupplydepot_normal.dds"
unitDef.customparams.buckettex = nil

return { fedmediumsupplydepot = unitDef }
