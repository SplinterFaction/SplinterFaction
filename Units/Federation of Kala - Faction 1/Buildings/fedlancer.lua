--------------------------------------------------------------------------------
-- Lancer: floating anti-air platform, built only on water. It is the Javelin's
-- definition with the changes below, so the two keep the same weapon.
--------------------------------------------------------------------------------

unitName = [[fedlancer]]

--------------------------------------------------------------------------------

humanName = [[Lancer]]

buildtimemultiplier = 0.75

objectName = [[fedlancer.s3o]]
script = [[fedlancer_lus.lua]]

tech = [[tech2]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/buildings/fedjavelin_basedef.lua")

unitDef.description      = [[Floating Anti-Air Platform]]
unitDef.buildCostMetal   = 2000
unitDef.footprintX       = 5
unitDef.footprintZ       = 5
unitDef.yardMap          = "ooooo ooooo ooooo ooooo ooooo"
unitDef.iconType         = "seaaat2"

-- on water only, riding on its float base (see Scripts/headers/building_includes_lus.lua)
unitDef.floater          = true
unitDef.waterline        = 1
unitDef.minWaterDepth    = 20
unitDef.maxWaterDepth    = 5000
unitDef.useGroundDecal   = false

unitDef.weapons = {
	[1] = {
		def                = "rockets",
		onlyTargetCategory = "AIR",
	},
}

local cp = unitDef.customParams
cp.unitguide         = [[The Lancer is the Federation's Tier 2 floating anti-air platform, built only on water. It fires the Javelin's long range missiles from a ship-style mount and covers a wide area of sea against bombers and torpedo aircraft. It can only fire at aircraft.]]
cp.unitrole          = "Floating Anti-Air"
cp.buildmenucategory = "Naval"
cp.floatbase         = 7
cp.ai_ignore         = 1 -- the skirmish AIs do not know where to put it
cp.normaltex         = "unittextures/fedlancer_normal.dds"
cp.corpse            = "fedlancer_dead"

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
