-- The Federation mediumstorage: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/mediumstorage_basedef.lua")["mediumstorage"]

unitDef.unitname = "fedmediumstorage"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedmediumstorage.s3o"
unitDef.script = "fedmediumstorage_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedmediumstorage_normal.dds"
unitDef.customparams.buckettex = nil

return { fedmediumstorage = unitDef }
