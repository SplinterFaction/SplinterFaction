--------------------------------------------------------------------------------
-- Inquisitor: submarine hunter. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "fedinquisitor"

--------------------------------------------------------------------------------

humanName = [[Inquisitor]]

objectName = "fedinquisitor.s3o"
script = "fedinquisitor_lus.lua"

tech = [[tech2]]

explodeAs = [[mediumexplosiongeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedpiranha_basedef.lua")

unitDef.description      = [[Submarine Hunter]]
unitDef.buildCostMetal   = 2200
unitDef.buildpic         = "fedinquisitor.png"
unitDef.footprintX       = 5
unitDef.footprintZ       = 5
unitDef.iconType         = "shiphuntert2"
unitDef.maxVelocity      = 3.4
unitDef.turnrate         = 400
unitDef.movementClass    = "SHIP5"
unitDef.sightDistance    = 650

local torpedo = weaponDefs.torpedo
torpedo.name               = "Homing Torpedo"
torpedo.range              = 750
torpedo.reloadtime         = 1.2
torpedo.weaponVelocity     = 320
torpedo.tracks             = true
torpedo.damage.default     = 500
torpedo.turnrate           = 20000
torpedo.customparams.weaponguide = [[A homing torpedo from a trainable twin mount. It follows its target, so a submarine cannot simply turn away from it.]]

-- two twin mounts; both prefer submarines over everything else
unitDef.weapons = {
	[1] = {
		def                = "torpedo",
		badTargetCategory  = "SHIP BUILDING GROUND",
		onlyTargetCategory = "SUBMARINE SHIP BUILDING GROUND",
	},
	[2] = {
		def                = "torpedo",
		badTargetCategory  = "SHIP BUILDING GROUND",
		onlyTargetCategory = "SUBMARINE SHIP BUILDING GROUND",
	},
}

local cp = unitDef.customParams
cp.unitguide         = [[The Inquisitor is the Federation's Tier 2 submarine hunter, a fast surface ship with two trainable twin mounts of homing torpedoes. It fires at submarines before anything else, and its torpedoes follow a boat that tries to turn away. It also hits ships, buildings on the seabed and land units crossing the bottom, though ship for ship a cruiser out-guns it. Keep one or two with any fleet that expects Lampreys or Stingrays. It cannot fire at aircraft.]]
cp.unitrole          = "Sub Hunter"
cp.buildmenucategory = "Support"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/fedinquisitor_normal.dds"
cp.corpse            = "fedinquisitor_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
