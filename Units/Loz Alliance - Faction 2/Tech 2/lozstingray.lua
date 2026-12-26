--------------------------------------------------------------------------------
-- Stingray: attack submarine. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "lozstingray"

--------------------------------------------------------------------------------

humanName = [[Stingray]]

objectName = "lozstingray.s3o"
script = "lozstingray_lus.lua"

tech = [[tech2]]

explodeAs = [[mediumexplosiongenericgreen]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozsnake_basedef.lua")

unitDef.description      = [[Attack Submarine]]
unitDef.buildCostMetal   = 2000
unitDef.buildpic         = "lozstingray.png"
unitDef.footprintX       = 6
unitDef.footprintZ       = 6
unitDef.iconType         = "subt2"
unitDef.maxVelocity      = 1.8
unitDef.turnrate         = 300

-- A submarine: only weapons that list SUBMARINE can be aimed at it, and under water only
-- torpedoes reach it. Its depth is set in its movement class (Gamedata/movedefs_classes.lua).
unitDef.category         = "SUBMARINE"
unitDef.movementClass    = "SUB6"
unitDef.minWaterDepth    = 30
unitDef.waterline        = nil
unitDef.floater          = false
unitDef.sightDistance    = 780 -- a little more than its torpedo range

local torpedo = weaponDefs.torpedo
torpedo.name               = "Salvo Torpedo"
torpedo.range              = 750
torpedo.reloadtime         = 8
torpedo.weaponVelocity     = 280
torpedo.tracks             = true -- it runs deep, so its torpedoes steer up to the target
torpedo.turnrate           = 12000
torpedo.damage.default     = 900
torpedo.burst              = 6
torpedo.burstrate          = 0.15
torpedo.customparams.weaponguide = [[Six heavy homing torpedoes loosed in one spread from the wing tubes, then a long reload. Most of the Stingray's worth is in that first salvo.]]

local cp = unitDef.customParams
cp.unitguide         = [[The Stingray is the Loz Alliance's Tier 2 attack submarine. It is slow, but it opens a fight with a spread of six heavy torpedoes that can cripple a cruiser before it answers, and then needs eight seconds to reload. It runs fully under water, out of reach of every weapon except torpedoes, and carries the Loz personal shield. Strike, then pull back behind the fleet while the tubes reload.]]
cp.unitrole          = "Submarine"
cp.buildmenucategory = "Skirmish"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/lozstingray_normal.dds"
cp.corpse            = "lozstingray_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
