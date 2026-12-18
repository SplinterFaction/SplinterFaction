-- The Loz geometalmaker: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/geometalmaker_shared_basedef.lua")["geometalmaker"]

unitDef.unitname = "lozgeometalmaker"
unitDef.customparams.factionname = "Loz Alliance"
unitDef.objectname = "lozgeometalmaker.s3o"
unitDef.script = "lozgeometalmaker_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozgeometalmaker_normal.dds"
unitDef.customparams.buckettex = nil

return { lozgeometalmaker = unitDef }
