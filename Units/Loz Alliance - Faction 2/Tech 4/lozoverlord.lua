--------------------------------------------------------------------------------
-- Overlord: flagship. Built on the Leviathan's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "lozoverlord"

--------------------------------------------------------------------------------

humanName = [[Overlord]]

objectName = "lozoverlord.s3o"
script = "lozoverlord_lus.lua"

tech = [[tech4]]

explodeAs = [[hugeExplosionGeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 3/lozleviathan_basedef.lua")

unitDef.description      = [[Flagship]]
unitDef.buildCostMetal   = 70000
unitDef.buildpic         = "lozoverlord.png"
unitDef.footprintX       = 12
unitDef.footprintZ       = 12
unitDef.iconType         = "shipflagshipt4"
unitDef.maxVelocity      = 0.8
unitDef.turnrate         = 70
unitDef.movementClass    = "SHIP12"
unitDef.sightDistance    = 800
unitDef.maxThisUnit      = 1 -- one flagship per player

local function copy(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and copy(v) or v end return c end

-- two anti-air emitters: the Enforcer frigate's anti-air lightning cannon, borrowed from its definition
local flagshipDef, flagshipWeapons = unitDef, weaponDefs
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozenforcer_basedef.lua")
local aa = copy(weaponDefs.lightningcannon)
unitDef, weaponDefs = flagshipDef, flagshipWeapons
aa.name                 = "Storm Emitter"
aa.range                = 1000
aa.reloadtime           = 0.8
aa.damage               = { default = 350 }
aa.customparams.weaponguide = [[Lightning emitters high on the citadel that strike aircraft and never miss. Enough to drive off a raid, not enough to stop a massed bomber strike alone.]]
weaponDefs.aalightning = aa

-- two main beam turrets: the battleship's heavy lightning cannon, heavier still
local main = weaponDefs.lightningcannon
main.name               = "Flagship Lightning Cannon"
main.damage.default     = main.damage.default * 1.6

local surface = { badTargetCategory = "SHIP GROUND", onlyTargetCategory = "SHIP GROUND BUILDING" }
local function gun(def, t) local g = { def = def } for k, v in pairs(t) do g[k] = v end return g end
unitDef.weapons = {
	[1] = gun("lightningcannon", surface), -- main turrets: forward, aft
	[2] = gun("lightningcannon", surface),
	[3] = gun("lasercannon", surface),     -- secondary twin guns, two a side
	[4] = gun("lasercannon", surface),
	[5] = gun("lasercannon", surface),
	[6] = gun("lasercannon", surface),
	[7] = gun("aalightning", { onlyTargetCategory = "AIR" }),
	[8] = gun("aalightning", { onlyTargetCategory = "AIR" }),
}

local cp = unitDef.customParams
cp.unitguide         = [[The Overlord is the Loz Alliance's Tier 4 flagship, and a player may have only one. It is a floating fortress: two main turrets whose lightning out-ranges every other gun at sea, four secondary twin lasers for whatever gets close, two anti-air storm emitters, and the heaviest hull and personal shield of any ship. It is slower than anything else afloat and enormously expensive, it cannot fire at submarines at all, and a massed torpedo bomber strike will hurt it badly. Build it to end a naval war, and never send it anywhere without torpedo boats and anti-air escorts.]]
cp.unitrole          = "Flagship"
cp.buildmenucategory = "Assault"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/lozoverlord_normal.dds"
cp.corpse            = "lozoverlord_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
