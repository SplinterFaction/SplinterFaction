-- UNITDEF -- lozengineer_up1 --
--------------------------------------------------------------------------------

unitName = "lozengineer_up1"

--------------------------------------------------------------------------------

buildCostMetal = 75
buildDistance = 350

buildpic = [[lozengineer_up1.png]]

maxDamage = 1000

lozt1buildlist = Shared.buildListLozUniversalBuilder

workertime = 1 -- Baseline because this gets multiplied in the tech based factory buildspeed gadget

humanName = [[Architect]]

footprintx = 3
footprintz = 3
movementclass = "WHEELEDTANK3"

objectName = [[lozengineer_up1.s3o]]
script = [[lozengineer_up1_lus.lua]]

areamexdef = [[lozmetalextractor]]
requiretech = [[tech0]]

explodeAs = [[mediumexplosiongenericgreen]]

VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/lozengineer_basedef.lua")

unitDef.customParams.normaltex = "unittextures/lozengineer_up1_normal.dds"
unitDef.customParams.buckettex = nil

--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
