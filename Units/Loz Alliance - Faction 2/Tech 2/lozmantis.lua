--------------------------------------------------------------------------------
-- Mantis: torpedo bomber. Built on the Bumblebee's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "lozmantis"

--------------------------------------------------------------------------------

humanName = [[Mantis]]

objectName = "lozmantis.s3o"
script = "lozmantis_lus.lua"

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozbumblebee_basedef.lua")

unitDef.description      = [[Torpedo Bomber]]
unitDef.buildCostMetal   = 1500
unitDef.buildpic         = "lozmantis.png"
unitDef.iconType         = "airtorpedot2"
unitDef.cruiseAlt        = 60 -- low: see the torpedo's range
unitDef.maxVelocity      = 7.5

-- the bomb gives way to one heavy air-dropped torpedo, fired by the engine (not by the Lua bomb gadget)
weaponDefs.bomb = nil
weaponDefs.airtorpedo = {
	name                     = "Air-dropped Torpedo",
	weaponType               = "TorpedoLauncher",
	waterweapon              = true,
	model                    = "neutralmissilex1.s3o",
	range                    = 300, -- it must be released low and close, or it dives into the seabed
	reloadtime               = 10,
	tolerance                = 8000,
	turret                   = true,
	tracks                   = true,
	turnrate                 = 20000,
	flightTime               = 10,
	startVelocity            = 100,
	weaponAcceleration       = 25,
	weaponVelocity           = 250,
	areaOfEffect             = 60,
	avoidFriendly            = false,
	avoidFeature             = false,
	collideFriendly          = false,
	collideFeature           = false,
	impulseFactor            = 0,
	interceptedByShieldType  = 4,
	smokeTrail               = false,
	soundStart               = "torpedolaunch",
	soundHit                 = "subhitbomb",
	explosionGenerator       = "custom:genericshellexplosion-small-orange",
	customparams             = {
		expl_light_color    = purple,
		expl_light_radius   = smallExplosion,
		expl_light_life     = smallExplosionTTL,
		expl_light_opacity  = 0.25,
		weaponguide = [[One heavy homing torpedo, dropped from low over the water. It hits ships, submarines, buildings on the seabed and anything walking the bottom, and takes ten seconds to reload.]],
	},
	damage                   = {
		default              = 3000,
	},
}
unitDef.weapons[1] = {
	def                = "airtorpedo",
	badTargetCategory  = "BUILDING GROUND",
	onlyTargetCategory = "SUBMARINE SHIP BUILDING GROUND",
}

local cp = unitDef.customParams
cp.unitguide         = [[The Mantis is the Loz Alliance's Tier 2 torpedo bomber. It flies low over the water and drops one heavy homing torpedo that hits ships, submarines, buildings on the seabed and land units crossing the bottom. It is the Loz answer to submarines that hide beyond the reach of torpedo boats, and a flight of them can cripple a capital ship in one pass. The torpedo only works in water, so the Mantis is useless over land, and it has to come in low and close, where anti-air escorts and floating flak are waiting. Its turret fires at aircraft.]]
cp.unitrole          = "Torpedo Bomber"
cp.buildmenucategory = "Support"
cp.normaltex         = "unittextures/lozmantis_normal.dds"
cp.corpse            = "lozmantis_dead"
cp.ai_ignore         = 1 -- kept out of the skirmish AIs, Survival waves and the Warpath roster: it cannot hit anything on land

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
