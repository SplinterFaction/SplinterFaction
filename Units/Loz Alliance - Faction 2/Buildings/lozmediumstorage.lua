-- The Loz mediumstorage: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/mediumstorage_basedef.lua")["mediumstorage"]

unitDef.unitname = "lozmediumstorage"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozmediumstorage.s3o"
unitDef.script = "lozmediumstorage_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozmediumstorage_normal.dds"
unitDef.customparams.buckettex = nil

return { lozmediumstorage = unitDef }
