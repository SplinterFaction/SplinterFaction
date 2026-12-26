--------------------------------------------------------------------------------
-- Hammerhead: attack submarine. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "fedhammerhead"

--------------------------------------------------------------------------------

humanName = [[Hammerhead]]

objectName = "fedhammerhead.s3o"
script = "fedhammerhead_lus.lua"

tech = [[tech2]]

explodeAs = [[mediumexplosiongeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedpiranha_basedef.lua")

unitDef.description      = [[Attack Submarine]]
unitDef.buildCostMetal   = 2000
unitDef.buildpic         = "fedhammerhead.png"
unitDef.footprintX       = 5
unitDef.footprintZ       = 5
unitDef.iconType         = "subt2"
unitDef.maxVelocity      = 3.0
unitDef.turnrate         = 400

-- A submarine: only weapons that list SUBMARINE can be aimed at it, and under water only
-- torpedoes reach it. Its depth is set in its movement class (Gamedata/movedefs_classes.lua).
unitDef.category         = "SUBMARINE"
unitDef.movementClass    = "SUB5"
unitDef.minWaterDepth    = 30
unitDef.waterline        = nil
unitDef.floater          = false
unitDef.sightDistance    = 750 -- a little more than its torpedo range

local torpedo = weaponDefs.torpedo
torpedo.name               = "Heavy Torpedo"
torpedo.range              = 700
torpedo.reloadtime         = 0.6
torpedo.weaponVelocity     = 300
torpedo.tracks             = true -- it runs deep, so its torpedoes steer up to the target
torpedo.turnrate           = 12000
torpedo.damage.default     = 600
torpedo.customparams.weaponguide = [[Heavy homing torpedoes fired from four bow tubes in quick rotation. Fast enough to catch cruisers that try to turn away.]]

local cp = unitDef.customParams
cp.unitguide         = [[The Hammerhead is the Federation's Tier 2 attack submarine, a fast ship killer with four bow tubes that fire in quick rotation. It runs fully under water, out of reach of every weapon except torpedoes. It is at its best running down cruisers and battleships that have outrun their torpedo escorts. It has no answer to aircraft torpedoes or to a screen of corvettes, so do not send it in alone against a mixed fleet.]]
cp.unitrole          = "Submarine"
cp.buildmenucategory = "Skirmish"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/fedhammerhead_normal.dds"
cp.corpse            = "fedhammerhead_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
