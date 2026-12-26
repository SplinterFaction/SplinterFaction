--------------------------------------------------------------------------------
-- Barracuda: light submarine. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "fedbarracuda"

--------------------------------------------------------------------------------

humanName = [[Barracuda]]

objectName = "fedbarracuda.s3o"
script = "fedbarracuda_lus.lua"

tech = [[tech1]]

explodeAs = [[mediumexplosiongeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedpiranha_basedef.lua")

unitDef.description      = [[Light Submarine]]
unitDef.buildCostMetal   = 250
unitDef.buildpic         = "fedbarracuda.png"
unitDef.footprintX       = 3
unitDef.footprintZ       = 3
unitDef.iconType         = "subt1"
unitDef.maxVelocity      = 3.6
unitDef.turnrate         = 500

-- A submarine: only weapons that list SUBMARINE can be aimed at it, and under water only
-- torpedoes reach it. Its depth is set in its movement class (Gamedata/movedefs_classes.lua).
unitDef.category         = "SUBMARINE"
unitDef.movementClass    = "SUB3"
unitDef.minWaterDepth    = 30
unitDef.waterline        = nil
unitDef.floater          = false
unitDef.sightDistance    = 550 -- a little more than its torpedo range

local torpedo = weaponDefs.torpedo
torpedo.name               = "Light Torpedo"
torpedo.range              = 500
torpedo.reloadtime         = 1.5
torpedo.weaponVelocity     = 260
torpedo.tracks             = false
torpedo.damage.default     = 300
torpedo.customparams.weaponguide = [[A light unguided torpedo with a quick reload. One does little to a frigate; a pack of Barracudas firing together is another matter.]]

local cp = unitDef.customParams
cp.unitguide         = [[The Barracuda is the Federation's Tier 1 light submarine: cheap, quick and armed only with torpedoes. It runs fully under water, where guns, lasers and missiles cannot reach it. Only torpedoes can. It is built to hunt in packs, picking off corvettes, construction ships and anything on the seabed, then leaving before torpedo boats arrive. Its hull is thin, so a Snake or a Cottonmouth kills it quickly.]]
cp.unitrole          = "Submarine"
cp.buildmenucategory = "Skirmish"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/fedbarracuda_normal.dds"
cp.corpse            = "fedbarracuda_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
