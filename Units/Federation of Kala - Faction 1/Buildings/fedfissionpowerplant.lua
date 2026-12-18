-- The Federation fissionpowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/fissionpowerplant_basedef.lua")["fissionpowerplant"]

unitDef.unitname = "fedfissionpowerplant"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedfissionpowerplant.s3o"
unitDef.script = "fedfissionpowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedfissionpowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { fedfissionpowerplant = unitDef }
