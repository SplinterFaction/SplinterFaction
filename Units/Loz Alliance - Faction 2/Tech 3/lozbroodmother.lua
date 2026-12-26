--------------------------------------------------------------------------------
-- Broodmother: drone carrier. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "lozbroodmother"

--------------------------------------------------------------------------------

humanName = [[Broodmother]]

objectName = "lozbroodmother.s3o"
script = "lozbroodmother_lus.lua"

tech = [[tech3]]

explodeAs = [[hugeExplosionGeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozsnake_basedef.lua")

unitDef.description      = [[Drone Carrier]]
unitDef.buildCostMetal   = 9000
unitDef.buildpic         = "lozbroodmother.png"
unitDef.footprintX       = 9
unitDef.footprintZ       = 9
unitDef.iconType         = "shipcarriert3"
unitDef.maxVelocity      = 1.3
unitDef.turnrate         = 160
unitDef.movementClass    = "SHIP9"
unitDef.sightDistance    = 1000

-- no weapons of its own: it fights with its drones (LuaRules/Gadgets/unit_drone_carrier.lua)
weaponDefs = {}
unitDef.weapons = {}
unitDef.canAttack = false

local cp = unitDef.customParams
cp.unitguide         = [[The Broodmother is the Loz Alliance's Tier 3 drone carrier. It has no guns. Its hive holds eight Midge drones that launch by themselves at any enemy on or above the water or on the shore within its engagement range, and fly home to their cells when the fight is over. Lost drones are regrown aboard for free, one at a time, but slowly: a carrier that has lost its whole brood needs minutes to recover. The drones cannot be given orders and they die with the carrier, so the answer to a Broodmother is to shoot down its drones with anti-air and then sink it. Drones cannot reach submarines. It is slower than its Federation rival and carries the Loz personal shield.]]
cp.unitrole          = "Drone Carrier"
cp.buildmenucategory = "Support"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/lozbroodmother_normal.dds"
cp.corpse            = "lozbroodmother_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

-- the drone brood; every number the carrier gadget uses is here
cp.drone_unit    = "lozmidge"
cp.drone_count   = 8
cp.drone_range   = 1100 -- enemies this close to the carrier are attacked
cp.drone_rebuild = 40   -- seconds to rebuild one lost drone (one at a time)

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
