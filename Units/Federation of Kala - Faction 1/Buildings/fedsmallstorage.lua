-- The Federation smallstorage: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/smallstorage_basedef.lua")["smallstorage"]

unitDef.unitname = "fedsmallstorage"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedsmallstorage.s3o"
unitDef.script = "fedsmallstorage_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedsmallstorage_normal.dds"
unitDef.customparams.buckettex = nil

return { fedsmallstorage = unitDef }
