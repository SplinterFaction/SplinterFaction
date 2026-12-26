-- UNITDEF -- lozdredger --
--------------------------------------------------------------------------------

unitName = "lozdredger"

--------------------------------------------------------------------------------

humanName = [[Dredger]]

objectName = "lozdredger.s3o"
script = "lozdredger_lus.lua"

tech = [[tech1]]

explodeAs = [[mediumexplosiongenericgreen]]

VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/lozdredger_basedef.lua")

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
