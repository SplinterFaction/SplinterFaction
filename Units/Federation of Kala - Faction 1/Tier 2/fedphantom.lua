--------------------------------------------------------------------------------
-- Phantom: cloaking support ship. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "fedphantom"

--------------------------------------------------------------------------------

humanName = [[Phantom]]

objectName = "fedphantom.s3o"
script = "fedphantom_lus.lua"

tech = [[tech2]]

explodeAs = [[mediumexplosiongeneric]]

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Federation of Kala - Faction 1/Tier 1/fedpiranha_basedef.lua")

unitDef.description      = [[Area Cloak Support Ship]]
unitDef.buildCostMetal   = 2500
unitDef.buildpic         = "fedphantom.png"
unitDef.footprintX       = 5
unitDef.footprintZ       = 5
unitDef.iconType         = "shipsupportt2"
unitDef.maxVelocity      = 2.8
unitDef.turnrate         = 350
unitDef.movementClass    = "SHIP5"
unitDef.sightDistance    = 600

-- unarmed
weaponDefs = {}
unitDef.weapons = {}
unitDef.canAttack = false

-- Cloaking: the ship's own cloak (engine tags), as on the Deleter
unitDef.cancloak         = true
unitDef.cloakCost        = 0
unitDef.cloakCostMoving  = 0
unitDef.minCloakDistance = 50
unitDef.decloakOnFire    = false
unitDef.decloakSpherical = true
unitDef.initCloaked      = true

local cp = unitDef.customParams
cp.unitguide         = [[The Phantom is the Federation's Tier 2 support ship. It carries no weapons. It projects a cloaking field that hides itself and every friendly unit near it, ships and submarines alike, until an enemy comes close enough to see through it. A fleet under a Phantom cannot be targeted from range, and submarines under one are hidden even from units that could otherwise fire at them. The field does nothing against an enemy that sails right up to it, and the Phantom itself is fragile: lose it and the whole fleet is in plain view.]]
cp.unitrole          = "Support Ship"
cp.buildmenucategory = "Support"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/fedphantom_normal.dds"
cp.corpse            = "fedphantom_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

-- the projected cloaking field, same levers as the Deleter
cp.area_cloak = 1                        -- can this unit emit a cloaking field?
cp.area_cloak_upkeep = 0                 -- energy cost of keeping the field up
cp.area_cloak_radius = 350               -- size of the field
cp.area_cloak_grow_rate = 200            -- how fast the field grows when turned on
cp.area_cloak_shrink_rate = 200          -- how fast it shrinks when turned off
cp.area_cloak_decloak_distance = 50      -- how close an enemy must come to decloak a unit in the field
cp.area_cloak_init = true                -- field is on the moment the ship is built
cp.area_cloak_draw = true
cp.area_cloak_self = true                -- the field cloaks the Phantom too

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
