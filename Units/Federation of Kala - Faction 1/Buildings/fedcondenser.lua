-- The Federation condenser: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/condenser_basedef.lua")["condenser"]

unitDef.unitname = "fedcondenser"
unitDef.customparams.factionname = "Federation of Kala"
unitDef.objectname = "fedcondenser.s3o"
unitDef.script = "fedcondenser_lus.lua"
unitDef.customparams.normaltex = "unittextures/fedcondenser_normal.dds"
unitDef.customparams.buckettex = nil

return { fedcondenser = unitDef }
