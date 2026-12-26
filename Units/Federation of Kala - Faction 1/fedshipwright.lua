-- UNITDEF -- fedshipwright --
--------------------------------------------------------------------------------

unitName = "fedshipwright"

--------------------------------------------------------------------------------

humanName = [[Shipwright]]

objectName = "fedshipwright.s3o"
script = "fedshipwright_lus.lua"

tech = [[tech1]]

explodeAs = [[mediumexplosiongeneric]]

VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/fedshipwright_basedef.lua")

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
