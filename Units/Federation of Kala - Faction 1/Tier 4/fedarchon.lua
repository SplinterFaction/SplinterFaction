--------------------------------------------------------------------------------
-- Archon: flagship. Built on the Harbinger's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "fedarchon"

--------------------------------------------------------------------------------

humanName = [[Archon]]

objectName = "fedarchon.s3o"
script = "fedarchon_lus.lua"

tech = [[tech4]]

explodeAs = [[largeexplosiongeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/Tier 3/fedharbinger_basedef.lua")

unitDef.description      = [[Flagship]]
unitDef.buildCostMetal   = 70000
unitDef.buildpic         = "fedarchon.png"
unitDef.footprintX       = 12
unitDef.footprintZ       = 12
unitDef.iconType         = "shipflagshipt4"
unitDef.maxVelocity      = 1.2
unitDef.turnrate         = 90
unitDef.movementClass    = "SHIP12"
unitDef.sightDistance    = 800
unitDef.maxThisUnit      = 1 -- one flagship per player

local function copy(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and copy(v) or v end return c end

-- three twin main turrets: the battlecruiser's main gun, heavier and longer ranged
local main = weaponDefs.mainplasmacannon
main.name               = "Flagship Plasma Cannon"
main.range              = 1700
main.damage.default     = main.damage.default * 2

-- two anti-air mounts: the battlecruiser's missile, made into a homing anti-air missile
local aa = copy(weaponDefs.missile)
aa.name                 = "Anti-Air Missiles"
aa.range                = 1000
aa.reloadtime           = 0.6
aa.tracks               = true
aa.turnrate             = 30000
aa.canattackground      = false
aa.damage               = { default = 250 }
aa.customparams = aa.customparams or {}
aa.customparams.weaponguide = [[Homing anti-air missiles from two mounts high on the bridge tower. Enough to drive off a raid, not enough to stop a massed bomber strike alone.]]
weaponDefs.aamissile = aa

local surface = { badTargetCategory = "BUILDING", onlyTargetCategory = "SHIP BUILDING GROUND" }
local function gun(def, t) local g = { def = def } for k, v in pairs(t) do g[k] = v end return g end
unitDef.weapons = {
	[1] = gun("mainplasmacannon", surface), -- main turrets: two forward, one aft
	[2] = gun("mainplasmacannon", surface),
	[3] = gun("mainplasmacannon", surface),
	[4] = gun("plasmacannon", surface),     -- secondary guns, two a side
	[5] = gun("plasmacannon", surface),
	[6] = gun("plasmacannon", surface),
	[7] = gun("plasmacannon", surface),
	[8] = gun("aamissile", { onlyTargetCategory = "AIR" }),
	[9] = gun("aamissile", { onlyTargetCategory = "AIR" }),
}

local cp = unitDef.customParams
cp.unitguide         = [[The Archon is the Federation's Tier 4 flagship, and a player may have only one. It is the largest and toughest ship afloat: three twin main turrets that out-range every other gun at sea, four secondary guns for whatever gets close, and two anti-air missile mounts. It regenerates its hull like every Federation unit. It is also very slow and enormously expensive, it cannot fire at submarines at all, and a massed torpedo bomber strike will hurt it badly. Build it to end a naval war, and never send it anywhere without sub hunters and anti-air escorts.]]
cp.unitrole          = "Flagship"
cp.buildmenucategory = "Assault"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/fedarchon_normal.dds"
cp.corpse            = "fedarchon_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
