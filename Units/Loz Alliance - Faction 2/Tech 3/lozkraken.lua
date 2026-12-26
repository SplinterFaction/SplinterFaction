--------------------------------------------------------------------------------
-- Kraken: bombardment submarine. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "lozkraken"

--------------------------------------------------------------------------------

humanName = [[Kraken]]

objectName = "lozkraken.s3o"
script = "lozkraken_lus.lua"

tech = [[tech3]]

explodeAs = [[hugeExplosionGeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozsnake_basedef.lua")

unitDef.description      = [[Bombardment Submarine]]
unitDef.buildCostMetal   = 7000
unitDef.buildpic         = "lozkraken.png"
unitDef.footprintX       = 8
unitDef.footprintZ       = 8
unitDef.iconType         = "subt3"
unitDef.maxVelocity      = 1.6
unitDef.turnrate         = 200

-- A submarine: only weapons that list SUBMARINE can be aimed at it, and under water only
-- torpedoes reach it. Its depth is set in its movement class (Gamedata/movedefs_classes.lua).
unitDef.category         = "SUBMARINE"
unitDef.movementClass    = "SUB8"
unitDef.minWaterDepth    = 30
unitDef.waterline        = nil
unitDef.floater          = false
unitDef.sightDistance    = 700

local torpedo = weaponDefs.torpedo
torpedo.name               = "Siege Torpedo"
torpedo.range              = 1500 -- more than any floating battery (1200)
torpedo.reloadtime         = 9
torpedo.weaponVelocity     = 220
torpedo.flightTime         = 12
torpedo.tracks             = true -- it steers a little, enough to hit a capital ship under way
torpedo.turnrate           = 3000
torpedo.areaOfEffect       = 90
torpedo.damage.default     = 4500
torpedo.customparams.weaponguide = [[One enormous torpedo with a longer reach than any floating battery. It is slow and steers only a little, so it is a weapon against buildings in the water and capital ships; small ships simply get out of its way.]]

unitDef.weapons = {
	[1] = {
		def                = "torpedo",
		badTargetCategory  = "SHIP",
		onlyTargetCategory = "SHIP BUILDING",
	},
}

local cp = unitDef.customParams
cp.unitguide         = [[The Kraken is the Loz Alliance's Tier 3 bombardment submarine. It stays under water, out of reach of everything but torpedoes, and fires one enormous siege torpedo at buildings in the water and at capital ships from beyond the range of any floating battery. It is the tool for breaking a fortified harbor: batteries, floating power plants and sea factories cannot shoot back at it. It cannot hit anything on land, it is very slow, and its torpedo is too clumsy to catch corvettes and submarines, so it needs escorts against anything that comes hunting for it. It needs other units to spot targets at its full range.]]
cp.unitrole          = "Bombardment Submarine"
cp.buildmenucategory = "Artillery"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/lozkraken_normal.dds"
cp.corpse            = "lozkraken_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
