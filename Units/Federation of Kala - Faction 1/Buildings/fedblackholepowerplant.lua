-- The Federation blackholepowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/blackholepowerplant_basedef.lua")["blackholepowerplant"]

unitDef.unitname = "fedblackholepowerplant"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedblackholepowerplant.s3o"
unitDef.script = "fedblackholepowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedblackholepowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { fedblackholepowerplant = unitDef }
