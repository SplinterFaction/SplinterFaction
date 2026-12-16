--------------------------------------------------------------------------------

unitName = [[lozmetalextractor]]

--------------------------------------------------------------------------------
buildCostMetal = 50

primaryCEG = "custom:fusionreactionnuclear-1color"

humanName = [[Loz E->M Converter (Tech 0)]]
description = [[Converts energy to metal]]

iconType = [[structuremetalgeneratort0]]

explodeAsSelfSAs = [[largeBuildingExplosionGenericBlue]]

objectName = [[lozmetalextractor.s3o]]
script = [[lozmetalextractor_lus.lua]]

tech = [[tech0]]

noenergycost = false

skyhateceg = [[custom:skyhatelasert0]]

faction = [[Loz Alliance]]

VFS.Include("units-configs-basedefs/basedefs/Fed and Loz Shared Buildings/metalextractor_basedef.lua")

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------