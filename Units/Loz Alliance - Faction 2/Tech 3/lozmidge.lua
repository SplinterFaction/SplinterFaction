--------------------------------------------------------------------------------
-- Midge: the Broodmother's drone. Built on the Wasp's definition, with the changes below.
-- It is in no build list: carriers make their own (LuaRules/Gadgets/unit_drone_carrier.lua).
--------------------------------------------------------------------------------

unitName = "lozmidge"

--------------------------------------------------------------------------------

humanName = [[Midge]]

objectName = "lozmidge.s3o"
script = "lozmidge_lus.lua"

tech = [[tech3]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("Units-Configs-Basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozwasp_basedef.lua")

unitDef.description      = [[Carrier Drone]]
unitDef.buildCostMetal   = 100
unitDef.buildpic         = "lozmidge.png"
unitDef.maxVelocity      = 8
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

-- the interceptor's gun, lighter, and it fires at everything it can see
local gun = weaponDefs[unitDef.weapons[1].def]
gun.name                = "Drone Sting Laser"
gun.range               = 420
gun.reloadtime          = 0.9
gun.damage.default      = 140
gun.canattackground     = true
gun.customparams = gun.customparams or {}
gun.customparams.weaponguide = [[A light sting laser. One drone is a nuisance; a full brood of eight strips the escorts off a fleet.]]
unitDef.weapons = { [1] = { def = unitDef.weapons[1].def, onlyTargetCategory = "AIR SHIP GROUND BUILDING", mainDir = "0 0 1", maxAngleDif = 200 } }

local cp = unitDef.customParams
cp.unitguide         = [[The Midge is the Broodmother's drone, a tiny unmanned flier. It launches by itself when an enemy comes inside the carrier's engagement range, attacks ships, aircraft, buildings and land units, and returns to its cell when nothing is left to shoot at. It takes no orders, is regrown for free aboard the carrier, leaves no wreck and is worth no Research Points to whoever shoots it down.]]
cp.unitrole          = "Drone"
cp.hpoverride        = 450 -- hull points, set here directly because a drone has no real price
cp.supply_cost       = nil
cp.no_kill_reward    = 1   -- game_researchpoints_ledger.lua
cp.trail_pieces      = nil
cp.normaltex         = "unittextures/lozmidge_normal.dds"
cp.ai_ignore         = 1

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName] = unitDef })

--------------------------------------------------------------------------------
