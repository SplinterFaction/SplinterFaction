-- The Federation geometalmaker: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/geometalmaker_shared_basedef.lua")["geometalmaker"]

unitDef.unitname = "fedgeometalmaker"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedgeometalmaker.s3o"
unitDef.script = "fedgeometalmaker_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedgeometalmaker_normal.dds"
unitDef.customparams.buckettex = nil

return { fedgeometalmaker = unitDef }
