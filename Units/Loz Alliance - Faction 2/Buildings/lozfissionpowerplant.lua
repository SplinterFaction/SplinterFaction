-- The Loz fissionpowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units/Fed and Loz Shared Buildings/fissionpowerplant.lua")["fissionpowerplant"]

unitDef.unitname = "lozfissionpowerplant"
unitDef.objectname = "lozfissionpowerplant.s3o"
unitDef.script = "lozfissionpowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozfissionpowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { lozfissionpowerplant = unitDef }
