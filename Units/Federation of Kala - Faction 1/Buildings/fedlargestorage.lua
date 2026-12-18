-- The Federation largestorage: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/largestorage_basedef.lua")["largestorage"]

unitDef.unitname = "fedlargestorage"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedlargestorage.s3o"
unitDef.script = "fedlargestorage_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedlargestorage_normal.dds"
unitDef.customparams.buckettex = nil

return { fedlargestorage = unitDef }
