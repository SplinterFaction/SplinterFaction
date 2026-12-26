--------------------------------------------------------------------------------
-- Lamprey: light submarine. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "lozlamprey"

--------------------------------------------------------------------------------

humanName = [[Lamprey]]

objectName = "lozlamprey.s3o"
script = "lozlamprey_lus.lua"

tech = [[tech1]]

explodeAs = [[mediumexplosiongenericgreen]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozsnake_basedef.lua")

unitDef.description      = [[Light Submarine]]
unitDef.buildCostMetal   = 250
unitDef.buildpic         = "lozlamprey.png"
unitDef.footprintX       = 3
unitDef.footprintZ       = 3
unitDef.iconType         = "subt1"
unitDef.maxVelocity      = 2.8
unitDef.turnrate         = 400

-- A submarine: only weapons that list SUBMARINE can be aimed at it, and under water only
-- torpedoes reach it. Its depth is set in its movement class (Gamedata/movedefs_classes.lua).
unitDef.category         = "SUBMARINE"
unitDef.movementClass    = "SUB3"
unitDef.minWaterDepth    = 30
unitDef.waterline        = nil
unitDef.floater          = false
unitDef.sightDistance    = 550 -- a little more than its torpedo range

local torpedo = weaponDefs.torpedo
torpedo.name               = "Heavy Torpedo"
torpedo.range              = 500
torpedo.reloadtime         = 4
torpedo.weaponVelocity     = 240
torpedo.tracks             = false
torpedo.damage.default     = 700
torpedo.customparams.weaponguide = [[One large unguided torpedo from the single bow tube. It hits far harder than a corvette torpedo but takes four seconds to reload.]]

local cp = unitDef.customParams
cp.unitguide         = [[The Lamprey is the Loz Alliance's Tier 1 light submarine. It is slower than its Federation rival and fires one large torpedo at a time, but each hit is heavy and its personal shield soaks up the first return fire. It runs fully under water, where guns, lasers and missiles cannot reach it. Only torpedoes can. Use it to ambush corvettes, construction ships and anything on the seabed.]]
cp.unitrole          = "Submarine"
cp.buildmenucategory = "Skirmish"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/lozlamprey_normal.dds"
cp.corpse            = "lozlamprey_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
