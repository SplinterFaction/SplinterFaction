--------------------------------------------------------------------------------
-- Orca: bombardment submarine. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "fedorca"

--------------------------------------------------------------------------------

humanName = [[Orca]]

objectName = "fedorca.s3o"
script = "fedorca_lus.lua"

tech = [[tech3]]

explodeAs = [[largeexplosiongeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedpiranha_basedef.lua")

unitDef.description      = [[Bombardment Submarine]]
unitDef.buildCostMetal   = 7000
unitDef.buildpic         = "fedorca.png"
unitDef.footprintX       = 7
unitDef.footprintZ       = 7
unitDef.iconType         = "subt3"
unitDef.maxVelocity      = 2.2
unitDef.turnrate         = 250

-- A submarine: only weapons that list SUBMARINE can be aimed at it, and under water only
-- torpedoes reach it. Its depth is set in its movement class (Gamedata/movedefs_classes.lua).
unitDef.category         = "SUBMARINE"
unitDef.movementClass    = "SUB7"
unitDef.minWaterDepth    = 30
unitDef.waterline        = nil
unitDef.floater          = false

-- It surfaces to fire (Scripts/fedorca_lus.lua). On the surface it sits this deep in the water and
-- can be shot like any ship, so it is both SHIP and SUBMARINE.
unitDef.category         = "SHIP SUBMARINE"
unitDef.waterline        = 8
unitDef.sightDistance    = 700

weaponDefs = {
	missile = {
		name                     = "Shore Bombardment Missile",
		weaponType               = "MissileLauncher",
		fireSubmersed            = true, -- the script holds fire until it has surfaced
		model                    = "neutralmissilex1.s3o",
		cegTag                   = "emissiletanktrail-optimized",
		explosionGenerator       = "custom:genericshellexplosion-medium",
		range                    = 1500,
		reloadtime               = 14,
		burst                    = 4,
		burstrate                = 0.4,
		areaOfEffect             = 150,
		edgeEffectiveness        = 0.5,
		flightTime               = 9,
		startVelocity            = 150,
		weaponAcceleration       = 100,
		weaponVelocity           = 700,
		trajectoryHeight         = 1.2,
		tracks                   = false,
		turret                   = true,
		tolerance                = 9000,
		smokeTrail               = false,
		avoidFriendly            = false,
		avoidFeature             = false,
		collideFriendly          = false,
		collideFeature           = false,
		craterBoost              = 0,
		craterMult               = 0,
		impulseFactor            = 0,
		interceptedByShieldType  = 4,
		soundStart               = "missile_launch1",
		soundHit                 = "mediumcannonhit",
		customparams             = {
			expl_light_color    = orange,
			expl_light_radius   = mediumExplosion,
			expl_light_life     = mediumExplosionTTL,
			expl_light_opacity  = 0.25,
			weaponguide = [[Four heavy missiles launched from the silos in the Orca's back, at targets on land or floating on the water. The Orca has to surface and open its hatches to fire them, and reloading takes fourteen seconds.]],
		},
		damage                   = {
			default              = 1500,
		},
	},
}
unitDef.weapons = {
	[1] = {
		def                = "missile",
		badTargetCategory  = "GROUND",
		onlyTargetCategory = "GROUND BUILDING",
	},
}

local cp = unitDef.customParams
cp.unitguide         = [[The Orca is the Federation's Tier 3 bombardment submarine. It travels under water, out of reach of everything but torpedoes, and carries four heavy missiles for targets on land and for floating buildings. To fire it must come to the surface and open its hatches, and for as long as it stays up it can be shot like any ship. It surfaces by itself when a target is in range and dives again a few seconds after the last one is gone. It has no torpedoes and no defense against ships or aircraft: bring escorts, strike a shore position, and leave.]]
cp.unitrole          = "Bombardment Submarine"
cp.buildmenucategory = "Artillery"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/fedorca_normal.dds"
cp.corpse            = "fedorca_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
