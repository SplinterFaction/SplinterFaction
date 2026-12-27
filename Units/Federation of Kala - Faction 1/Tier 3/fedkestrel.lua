--------------------------------------------------------------------------------
-- Kestrel: the Sovereign's drone. Built on the Sparrow's definition, with the changes below.
-- It is in no build list: carriers make their own (LuaRules/Gadgets/unit_drone_carrier.lua).
--------------------------------------------------------------------------------

unitName = "fedkestrel"

--------------------------------------------------------------------------------

humanName = [[Kestrel]]

objectName = "fedkestrel.s3o"
script = "fedkestrel_lus.lua"

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedsparrow_basedef.lua")

unitDef.description      = [[Carrier Drone]]
unitDef.buildCostMetal   = 100
unitDef.buildpic         = "fedkestrel.png"
unitDef.maxVelocity      = 9
unitDef.cruiseAlt        = 90
unitDef.sightDistance    = 500
unitDef.footprintX       = 1
unitDef.footprintZ       = 1

-- flight: a drone turns far tighter than a fighter, so a wing stays over its target instead of swinging wide
unitDef.turnRadius       = 20
unitDef.maxBank          = 0.9
unitDef.maxPitch         = 0.7
unitDef.maxAileron       = 0.05
unitDef.maxElevator      = 0.045
unitDef.maxRudder        = 0.012
unitDef.maxAcc           = 2

-- the interceptor's beam, lighter, and it fires at everything it can see
local gun = weaponDefs.particlebeamcannon
gun.name                = "Drone Pulse Gun"
gun.range               = 420
gun.reloadtime          = 0.7
gun.damage.default      = 110
gun.canattackground     = true
gun.customparams.weaponguide = [[A light pulse gun. One drone is a nuisance; a full wing of eight strips the escorts off a fleet.]]
unitDef.weapons[1].onlyTargetCategory = "AIR SHIP GROUND BUILDING"

local cp = unitDef.customParams
cp.unitguide         = [[The Kestrel is the Sovereign's drone, a tiny unmanned fighter. It launches by itself when an enemy comes inside the carrier's engagement range, attacks ships, aircraft, buildings and land units, and returns to its pad when nothing is left to shoot at. It takes no orders, is rebuilt for free aboard the carrier, leaves no wreck and is worth no Research Points to whoever shoots it down.]]
cp.unitrole          = "Drone"
cp.hpoverride        = 450 -- hull points, set here directly because a drone has no real price
cp.supply_cost       = nil
cp.no_kill_reward    = 1   -- game_researchpoints_ledger.lua
cp.trail_pieces      = nil
cp.normaltex         = "unittextures/fedkestrel_normal.dds"
cp.ai_ignore         = 1

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
