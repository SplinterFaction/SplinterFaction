--------------------------------------------------------------------------------
-- Aegis: shield support ship. Built on the corvette's definition, with the changes below.
--------------------------------------------------------------------------------

unitName = "lozaegis"

--------------------------------------------------------------------------------

humanName = [[Aegis]]

objectName = "lozaegis.s3o"
script = "lozaegis_lus.lua"

tech = [[tech2]]

explodeAs = [[mediumexplosiongenericgreen]]

-- strength of the projected shield
shieldRadius               = 350
shieldPower                = 6000
shieldStartingPower        = 6000
shieldPowerRegen           = 80   -- per second
shieldRechargeDelay        = 50

VFS.Include("units-configs-basedefs/configs/explosion_lighting_configs.lua")
VFS.Include("units-configs-basedefs/basedefs/Loz Alliance - Faction 2/Tier 1/lozsnake_basedef.lua")

unitDef.description      = [[Shield Support Ship]]
unitDef.buildCostMetal   = 2500
unitDef.buildpic         = "lozaegis.png"
unitDef.footprintX       = 5
unitDef.footprintZ       = 5
unitDef.iconType         = "shipsupportt2"
unitDef.maxVelocity      = 2.2
unitDef.turnrate         = 300
unitDef.movementClass    = "SHIP5"
unitDef.sightDistance    = 600
unitDef.canAttack        = false

-- unarmed; its one "weapon" is the projected shield, the same kind the Protector carries
weaponDefs = {
	shield = {
		weaponType                = [[Shield]],
		Smartshield               = true,
		Exteriorshield            = true,
		Visibleshield             = false,
		Visibleshieldrepulse      = false,
		ShieldStartingPower       = shieldStartingPower,
		Shieldenergyuse           = 0,
		Shieldradius              = shieldRadius,
		Shieldpower               = shieldPower,
		Shieldpowerregen          = shieldPowerRegen,
		Shieldpowerregenenergy    = 0,
		rechargeDelay             = shieldRechargeDelay,
		Shieldintercepttype       = 4,
		Shieldgoodcolor           = "0.0 0.2 1.0",
		Shieldbadcolor            = "1.0 0 0",
		Shieldalpha               = 0.2,
		texture1                  = "shield4",
		visibleShieldHitFrames    = 1,
		damage                    = {
			default               = 1,
		},
	},
}
unitDef.weapons = {
	[1] = { def = "shield" },
}

local cp = unitDef.customParams
cp.unitguide         = [[The Aegis is the Loz Alliance's Tier 2 support ship. It carries no weapons. It projects a wide shield bubble over itself and every friendly ship near it, which absorbs incoming fire until its power runs out and then recharges when the shooting stops. A fleet under an Aegis wins the opening exchange of almost any gun duel. The bubble does not stop what is already inside it, so the answer is to close in, or to break the shield with concentrated fire and sink the Aegis before it recovers.]]
cp.unitrole          = "Support Ship"
cp.buildmenucategory = "Support"
cp.canbetransported  = nil
cp.normaltex         = "unittextures/lozaegis_normal.dds"
cp.corpse            = "lozaegis_dead"
cp.ai_ignore         = 1 -- the skirmish AIs do not know how to use it

unitDef.weaponDefs = weaponDefs
--------------------------------------------------------------------------------

return lowerkeys({ [unitName]    = unitDef })

--------------------------------------------------------------------------------
