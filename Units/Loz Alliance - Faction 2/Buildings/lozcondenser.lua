-- The Loz condenser: own model, everything else comes from the shared unit,
-- so costs and stats are set there for both sides.
local unitDef = VFS.Include("units/Fed and Loz Shared Buildings/condenser.lua")["condenser"]

unitDef.unitname = "lozcondenser"
unitDef.objectname = "lozcondenser.s3o"
unitDef.script = "lozcondenser_lus.lua"
unitDef.customparams.normaltex = "unittextures/lozcondenser_normal.dds"
unitDef.customparams.buckettex = nil

return { lozcondenser = unitDef }
