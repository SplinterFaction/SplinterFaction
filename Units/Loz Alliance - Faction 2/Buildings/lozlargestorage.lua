-- The Loz largestorage: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/largestorage_basedef.lua")["largestorage"]

unitDef.unitname = "lozlargestorage"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozlargestorage.s3o"
unitDef.script = "lozlargestorage_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozlargestorage_normal.dds"
unitDef.customparams.buckettex = nil

return { lozlargestorage = unitDef }
