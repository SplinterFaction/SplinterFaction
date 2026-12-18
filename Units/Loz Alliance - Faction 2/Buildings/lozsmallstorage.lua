-- The Loz smallstorage: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/smallstorage_basedef.lua")["smallstorage"]

unitDef.unitname = "lozsmallstorage"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozsmallstorage.s3o"
unitDef.script = "lozsmallstorage_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozsmallstorage_normal.dds"
unitDef.customparams.buckettex = nil

return { lozsmallstorage = unitDef }
