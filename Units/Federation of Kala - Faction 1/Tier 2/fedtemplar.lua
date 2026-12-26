--------------------------------------------------------------------------------
-- Templar: anti-air escort. Built on the Crusader's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "fedtemplar"

--------------------------------------------------------------------------------

humanName = [[Templar]]

objectName = "fedtemplar.s3o"
script = "fedtemplar_lus.lua"

tech = [[tech2]]

explodeAs = [[mediumexplosiongeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedcrusader_basedef.lua")

unitDef.description      = [[Anti-Air Escort]]
unitDef.buildCostMetal   = 1800
unitDef.buildpic         = "fedtemplar.png"
unitDef.footprintX       = 5
unitDef.footprintZ       = 5
unitDef.iconType         = "shipaat2"
unitDef.maxVelocity      = 3.2
unitDef.turnrate         = 400
unitDef.movementClass    = "SHIP5"
unitDef.sightDistance    = 900

-- the beam cannon goes; both box launchers fire the frigate's anti-air rockets, heavier and longer ranged
weaponDefs.particlebeamcannon = nil
local rocket = weaponDefs.rockets
rocket.name               = "Anti-Air Missiles"
rocket.range              = 950
rocket.reloadtime         = 0.5
rocket.damage.default     = 200
rocket.customparams = rocket.customparams or {}
rocket.customparams.weaponguide = [[Homing anti-air missiles from two box launchers. Each launcher picks its own target, so the Templar can hold off attacks from two sides at once.]]
unitDef.weapons = {
	[1] = { def = "rockets", onlyTargetCategory = "AIR" },
	[2] = { def = "rockets", onlyTargetCategory = "AIR" },
}

local cp = unitDef.customParams
cp.unitguide         = [[The Templar is the Federation's Tier 2 anti-air escort. Its two box launchers fill the sky with homing missiles at long range, which makes it the fleet's shield against bombers and torpedo bombers. It cannot fire at ships, submarines or anything on land, so it needs the fleet as much as the fleet needs it. It is fast enough to keep up with corvettes and submarines on a raid.]]
cp.unitrole          = "Anti-Air Escort"
cp.buildmenucategory = "Support"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/fedtemplar_normal.dds"
cp.corpse            = "fedtemplar_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
