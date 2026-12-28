--------------------------------------------------------------------------------
-- Aegis: shield support ship.
-- Every number for this unit is in this file.
--------------------------------------------------------------------------------

unitDef = {
	acceleration          = 0.075,
	brakeRate             = 0.075,
	buildCostEnergy       = 0,
	buildCostMetal        = 2500,
	builder               = false,
	buildpic              = "lozaegis.png",
	buildTime             = 5,
	canAttack             = false,
	canGuard              = true,
	canMove               = true,
	canPatrol             = true,
	canstop               = "1",
	category              = "SHIP",
	description           = "Shield Support Ship",
	energyMake            = 0,
	energyStorage         = 0,
	energyUse             = 0,
	explodeAs             = "mediumexplosiongenericgreen",
	floater               = true,
	footprintX            = 5,
	footprintZ            = 5,
	iconType              = "shipsupportt2",
	idleAutoHeal          = 0.5,
	idleTime              = 2200,
	leaveTracks           = false,
	maxDamage             = 360,
	maxSlope              = 60,
	maxVelocity           = 2.2,
	maxWaterDepth         = 5000,
	metalStorage          = 0,
	minWaterDepth         = 25,
	movementClass         = "SHIP5",
	name                  = humanName,
	noChaseCategory       = "AIR GROUND",
	objectName            = objectName,
	radarDistance         = 0,
	repairable            = false,
	script                = script,
	seismicSignature      = 2,
	selfDestructAs        = "mediumexplosiongenericgreen",
	side                  = "CORE",
	sightDistance         = 600,
	smoothAnim            = true,
	sonarDistance         = 500,
	stealth               = true,
	transportbyenemy      = false,
	turninplace           = true,
	turnInPlaceAngleLimit = 90,
	turninplacespeedlimit = 1,
	turnrate              = 300,
	unitname              = unitName,
	waterline             = 2,
	workerTime            = 0,

	sfxtypes = {
		explosiongenerators = { "custom:factorysparks", "custom:emptydirt", "custom:blacksmoke" },
		pieceExplosionGenerators = { "deathceg3", "deathceg4" },
	},

	sounds = {
		underattack = "units_under_attack",
		ok          = { "ack" },
		select      = { "unitselect" },
	},

	weapons = {
		[1] = {
			def = "shield",
		},
	},

	customParams = {
		ai_ignore         = 1, -- keeps it out of Survival's land waves. The skirmish AI does use it, as every armed ship (b_navy.lua)
		buildmenucategory = "Support",
		corpse            = "lozaegis_dead",
		death_sounds      = "generic",
		factionname       = "Loz Alliance",
		needed_cover      = 2,
		nofriendlyfire    = "1",
		normaltex         = "unittextures/lozaegis_normal.dds",
		RequireTech       = tech,
		supply_cost       = 1,
		unitguide         = [[The Aegis is the Loz Alliance's Tier 2 support ship. It carries no weapons. It projects a wide shield bubble over itself and every friendly ship near it, which absorbs incoming fire until its power runs out and then recharges when the shooting stops. A fleet under an Aegis wins the opening exchange of almost any gun duel. The bubble does not stop what is already inside it, so the answer is to close in, or to break the shield with concentrated fire and sink the Aegis before it recovers.]],
		unitrole          = "Support Ship",
		unittype          = "ship",
	},
}

--------------------------------------------------------------------------------

weaponDefs = {

	shield = {
		Exteriorshield         = true,
		rechargeDelay          = 50,
		Shieldalpha            = 0.2,
		Shieldbadcolor         = "1.0 0 0",
		Shieldenergyuse        = 0,
		Shieldgoodcolor        = "0.0 0.2 1.0",
		Shieldintercepttype    = 4,
		Shieldpower            = 6000,
		Shieldpowerregen       = 80,
		Shieldpowerregenenergy = 0,
		Shieldradius           = 350,
		ShieldStartingPower    = 6000,
		Smartshield            = true,
		texture1               = "shield4",
		Visibleshield          = false,
		visibleShieldHitFrames = 1,
		Visibleshieldrepulse   = false,
		weaponType             = "Shield",
		damage = {
			default = 1,
		},
	},
}
