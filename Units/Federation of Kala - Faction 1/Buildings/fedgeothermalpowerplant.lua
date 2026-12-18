-- The Federation geothermalpowerplant: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/geothermalpowerplant_basedef.lua")["geothermalpowerplant"]

unitDef.unitname = "fedgeothermalpowerplant"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedgeothermalpowerplant.s3o"
unitDef.script = "fedgeothermalpowerplant_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedgeothermalpowerplant_normal.dds"
unitDef.customparams.buckettex = nil

return { fedgeothermalpowerplant = unitDef }
