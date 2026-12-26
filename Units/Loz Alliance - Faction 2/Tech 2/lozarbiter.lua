--------------------------------------------------------------------------------
-- Arbiter: anti-air escort. Built on the Enforcer's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "lozarbiter"

--------------------------------------------------------------------------------

humanName = [[Arbiter]]

objectName = "lozarbiter.s3o"
script = "lozarbiter_lus.lua"

tech = [[tech2]]

explodeAs = [[mediumexplosiongenericgreen]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozenforcer_basedef.lua")

unitDef.description      = [[Anti-Air Escort]]
unitDef.buildCostMetal   = 1800
unitDef.buildpic         = "lozarbiter.png"
unitDef.footprintX       = 5
unitDef.footprintZ       = 5
unitDef.iconType         = "shipaat2"
unitDef.maxVelocity      = 2.6
unitDef.turnrate         = 350
unitDef.movementClass    = "SHIP5"
unitDef.sightDistance    = 900

-- the railgun goes; both storm crowns carry the frigate's lightning cannon, stronger and longer ranged
weaponDefs.railgun = nil
local bolt = weaponDefs.lightningcannon
bolt.name               = "Storm Crown"
bolt.range              = 950
bolt.reloadtime         = 0.8
bolt.damage.default     = 320
bolt.customparams.weaponguide = [[A storm crown lashes aircraft with lightning that cannot miss. Each of the Arbiter's two crowns fires on its own, so it can hold off attacks from two sides at once.]]
unitDef.weapons = {
	[1] = { def = "lightningcannon", onlyTargetCategory = "AIR" },
	[2] = { def = "lightningcannon", onlyTargetCategory = "AIR" },
}

local cp = unitDef.customParams
cp.unitguide         = [[The Arbiter is the Loz Alliance's Tier 2 anti-air escort. Its two storm crowns strike aircraft with lightning at long range and never miss, which makes it the fleet's shield against bombers and torpedo bombers. It cannot fire at ships, submarines or anything on land, so it needs the fleet as much as the fleet needs it. Keep it in the middle of the formation, where enemy guns reach it last.]]
cp.unitrole          = "Anti-Air Escort"
cp.buildmenucategory = "Support"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/lozarbiter_normal.dds"
cp.corpse            = "lozarbiter_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
