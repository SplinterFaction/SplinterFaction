-- The Loz blackholepowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units/Fed and Loz Shared Buildings/blackholepowerplant.lua")["blackholepowerplant"]

unitDef.unitname = "lozblackholepowerplant"
unitDef.objectname = "lozblackholepowerplant.s3o"
unitDef.script = "lozblackholepowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozblackholepowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { lozblackholepowerplant = unitDef }
