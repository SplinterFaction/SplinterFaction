-- The Loz mediumsupplydepot: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/mediumsupplydepot_basedef.lua")["mediumsupplydepot"]

unitDef.unitname = "lozmediumsupplydepot"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozmediumsupplydepot.s3o"
unitDef.script = "lozmediumsupplydepot_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozmediumsupplydepot_normal.dds"
unitDef.customparams.buckettex = nil

return { lozmediumsupplydepot = unitDef }
