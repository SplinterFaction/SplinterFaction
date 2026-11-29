function gadget:GetInfo()
	return {
		name    = "Metal Maker Income Scaler",
		desc    = "Sets metal maker output from metalSpot_value via SetUnitResourcing (cmm + energy use)",
		author  = "",
		date    = "2026-02-21",
		license = "GPLv2",
		layer   = 5,
		enabled = true,
	}
end

if not gadgetHandler:IsSyncedCode() then
	return
end

local SetUnitResourcing = Spring.SetUnitResourcing
local GetGameRulesParam = Spring.GetGameRulesParam
local GetAllUnits       = Spring.GetAllUnits
local GetUnitDefID      = Spring.GetUnitDefID
local GetUnitIsDead     = Spring.GetUnitIsDead
local Echo              = Spring.Echo
local SetUnitRulesParam = Spring.SetUnitRulesParam

local function round(x)
	return math.floor(x + 0.5)
end

-- ------------------------------------------------------------
-- Channels / tuning
-- ------------------------------------------------------------

-- Metal output channel:
-- "cmm" = conditional metal maker (stops when toggled off / no energy, etc. depending on engine behavior)
local METAL_CHANNEL = "cmm"

-- Energy consumption channel:
-- Typically "cue" is the conditional energy use channel.
local ENERGY_USE_CHANNEL = "cue"

-- IMPORTANT: In many setups, resource "use" is represented as NEGATIVE.
-- If you find energy isn't being drained, flip this to -1.
local ENERGY_SIGN = 1

-- The original balance numbers were tuned around metalSpot_value = 3.
local BASE_SPOT_VALUE = 3

-- ------------------------------------------------------------
-- Tier multipliers / base energy
-- ------------------------------------------------------------

-- The numbers are in gamedata/configs/metal_makers.lua, which the unit
-- definitions read too (a converter's description quotes its multiplier).
local makerConfig = VFS.Include("gamedata/configs/metal_makers.lua")

-- Tier multipliers (metalSpot_value * multiplier)
local multipliersByName = makerConfig.multipliers

-- Base energy upkeep by tier (these are the numbers for metalSpot_value == 3)
local energyBaseByName = makerConfig.energyBase

-- ------------------------------------------------------------
-- Precompute unitDefID -> config (store ONLY base values here)
-- ------------------------------------------------------------

local byDefID = {}
for unitDefID, ud in pairs(UnitDefs) do
	local name = ud and ud.name
	local mult = name and multipliersByName[name]
	if mult then
		byDefID[unitDefID] = {
			name       = name,
			mult       = mult,
			energyBase = energyBaseByName[name] or 0,
		}
	end
end

-- ------------------------------------------------------------
-- Runtime state
-- ------------------------------------------------------------

local metalSpotValue = nil
local appliedValue   = nil

local function GetScaledEnergy(energyBase)
	-- Scale linearly vs BASE_SPOT_VALUE to preserve your original balance curve.
	-- Keep as float; SetUnitResourcing accepts floats.
	return energyBase * (metalSpotValue / BASE_SPOT_VALUE)
end

-- ------------------------------------------------------------
-- Energy throttle (modoption "converterthrottle", on by default)
-- ------------------------------------------------------------
--
-- Without it a converter is all or nothing: it gets its whole upkeep or it
-- makes no metal. With it the converters are last in line for energy: once a
-- second each team's converters split whatever energy nothing else used, and
-- each makes metal in proportion to the share of its upkeep it received.
--
-- The engine cannot order who draws energy first, so the gadget does the sums:
-- it reads what the team produced and what everything else spent, and sets
-- each converter's metal and energy on the unconditional channels.

local modOptions = Spring.GetModOptions() or {}
local function IsTruthy(v)
	return v == true or v == 1 or v == "1" or v == "true"
end
-- On unless the modoption turns it off. A script that does not mention the
-- option leaves it nil, and the option's default is on.
local THROTTLE = (modOptions.converterthrottle == nil) or IsTruthy(modOptions.converterthrottle)

local THROTTLE_TUNE = {
	period       = 30,   -- frames between updates (the engine's team totals are per second)
	reserve      = 0.5,  -- converters leave this fraction of energy storage alone
	drawRate     = 0.5,  -- share of the energy above the reserve they may take per second
	refillShare  = 0.25, -- below the reserve, up to this share of spare income refills storage
	refillBand   = 0.1,  -- ...reaching that share this far (fraction of storage) under the reserve
	smoothing    = 0.6,  -- weight of the newest second in the spending averages
	riseRate     = 0.5,  -- how fast the share climbs back per update (it drops at once)
	floorMult    = 0.5,  -- every running converter makes at least metalSpot_value times this
	metalFull    = 0.98, -- metal storage fraction at which the converters idle
	emptyBelow   = 0.02, -- storage fraction under which other consumers count as starved
}

local GetTeamResources  = Spring.GetTeamResources
local GetUnitIsStunned  = Spring.GetUnitIsStunned
local GetUnitIsActive   = Spring.GetUnitIsActive
local GetUnitTeam       = Spring.GetUnitTeam
local SetTeamRulesParam = Spring.SetTeamRulesParam

local teamConverters = {} -- teamID -> { unitID -> cfg }
local teamState      = {} -- teamID -> { share = 0..1, used = energy set last update }
local unitApplied    = {} -- unitID -> { metal, energy } last set, to skip no-change calls

local function ThrottleRemove(unitID)
	for _, units in pairs(teamConverters) do
		units[unitID] = nil
	end
	unitApplied[unitID] = nil
end

local function ThrottleSetUnit(unitID, metal, energy, share)
	local was = unitApplied[unitID]
	if was and math.abs(was[1] - metal) < 0.005 and math.abs(was[2] - energy) < 0.05 then
		return
	end
	unitApplied[unitID] = {metal, energy}
	SetUnitResourcing(unitID, "umm", metal)
	SetUnitResourcing(unitID, "uue", energy)
	SetUnitRulesParam(unitID, "maker_metal", metal, {public = true})
	SetUnitRulesParam(unitID, "maker_energy", energy, {public = true})
	SetUnitRulesParam(unitID, "maker_share", share, {public = true})
end

local function ThrottleAdd(unitID, cfg)
	local team = GetUnitTeam(unitID)
	if not team then return end
	ThrottleRemove(unitID)
	teamConverters[team] = teamConverters[team] or {}
	teamConverters[team][unitID] = cfg
	-- the conditional channels are not used in this mode
	SetUnitResourcing(unitID, METAL_CHANNEL, 0)
	SetUnitResourcing(unitID, ENERGY_USE_CHANNEL, 0)
	-- it joins at the team's current share; the next update corrects it
	local share = (teamState[team] and teamState[team].share) or 0
	local full = metalSpotValue * cfg.mult
	local floorMetal = math.min(full, metalSpotValue * THROTTLE_TUNE.floorMult)
	ThrottleSetUnit(unitID, math.max(full * share, floorMetal),
		cfg.energyBase * (metalSpotValue / BASE_SPOT_VALUE) * share, share)
end

local running = {}

local function ThrottleUpdateTeam(team, units)
	local T = THROTTLE_TUNE
	local scale = metalSpotValue / BASE_SPOT_VALUE

	-- which converters are running, and what they would use flat out
	local count, total, demand, fullMetal = 0, 0, 0, 0
	for unitID, cfg in pairs(units) do
		total = total + 1
		local stunned = GetUnitIsStunned(unitID)
		if (not stunned) and GetUnitIsActive(unitID) then
			count = count + 1
			running[count] = unitID
			demand = demand + cfg.energyBase * scale
			fullMetal = fullMetal + metalSpotValue * cfg.mult
		else
			ThrottleSetUnit(unitID, 0, 0, 0)
		end
	end

	local state = teamState[team]
	if not state then
		state = {used = 0}
		teamState[team] = state
	end

	if total == 0 then
		if state.published then
			SetTeamRulesParam(team, "converter_share", nil)
			SetTeamRulesParam(team, "converter_budget", nil)
			SetTeamRulesParam(team, "converter_demand", nil)
			SetTeamRulesParam(team, "converter_full", nil)
			state.published = nil
		end
		state.used = 0
		return
	end

	local current, storage, pull, income, expense = GetTeamResources(team, "energy")
	current, storage = current or 0, storage or 0
	pull, income, expense = pull or 0, income or 0, expense or 0

	-- What everything else spent: the team's spending minus the converters'
	-- own. Both are averaged over a few seconds, because the engine's totals
	-- lag the values set here and a raw difference makes the share swing.
	local a = T.smoothing
	state.expense = state.expense and (state.expense + (expense - state.expense) * a) or expense
	state.pull    = state.pull and (state.pull + (pull - state.pull) * a) or pull
	state.usedAvg = state.usedAvg and (state.usedAvg + (state.used - state.usedAvg) * a) or state.used

	-- When storage is empty the others are being starved, so what they asked
	-- for counts, not just what they got. (Asking is not used otherwise: a
	-- builder waiting on metal still asks for energy.)
	local others = math.max(0, state.expense - state.usedAvg)
	if current < T.emptyBelow * storage or current < 1 then
		others = math.max(others, state.pull - state.usedAvg)
	end

	-- Above the reserve the converters may also draw storage down towards it;
	-- below it they give up part of the spare income so storage refills. The
	-- storage term also corrects any error in the estimate above.
	local spare = income - others
	local reserve = T.reserve * storage
	local budget
	if current >= reserve then
		budget = spare + (current - reserve) * T.drawRate
	else
		local depth = math.min(1, (reserve - current) / math.max(1, T.refillBand * storage))
		budget = spare * (1 - T.refillShare * depth)
	end
	if budget < 0 then budget = 0 end

	local target = 1
	if demand > 0 then
		target = math.min(1, budget / demand)
	end

	-- Metal storage is full: more metal would be thrown away, so the
	-- converters idle and the energy stays in the bank. (Metal only gets
	-- this high once any sharing to allies has nowhere left to go.)
	local metal, metalStorage = GetTeamResources(team, "metal")
	local metalFull = metal and metalStorage and metal >= metalStorage * T.metalFull
	if metalFull then
		target = 0
	end

	local share = state.share
	if (not share) or target < share then
		share = target
	else
		share = share + (target - share) * T.riseRate
		if target - share < 0.01 then share = target end
	end
	state.share = share

	local used = 0
	local floorBase = metalFull and 0 or (metalSpotValue * T.floorMult)
	for i = 1, count do
		local unitID = running[i]
		local cfg = units[unitID]
		local full = metalSpotValue * cfg.mult
		local energy = cfg.energyBase * scale * share
		ThrottleSetUnit(unitID, math.max(full * share, math.min(full, floorBase)), energy, share)
		used = used + energy
		running[i] = nil
	end
	state.used = used

	-- For the UI: the share, plus what it takes to work out what one more
	-- upgrade would do (energy on offer, energy wanted, metal at full power).
	-- The energy on offer is the spare income only: what storage adds on top
	-- does not last, so an upgrade should not be judged on it.
	SetTeamRulesParam(team, "converter_share", share, {allied = true})
	SetTeamRulesParam(team, "converter_budget", math.max(0, spare), {allied = true})
	SetTeamRulesParam(team, "converter_demand", demand, {allied = true})
	SetTeamRulesParam(team, "converter_full", fullMetal, {allied = true})
	state.published = true
end

local function ThrottleUpdate()
	for team, units in pairs(teamConverters) do
		ThrottleUpdateTeam(team, units)
	end
end

GG.converterThrottle = THROTTLE and {tune = THROTTLE_TUNE} or nil

local function ApplyToUnit(unitID)
	local udid = GetUnitDefID(unitID)
	if not udid then return end

	local cfg = byDefID[udid]
	if not cfg then
		-- Clear params for units that are not managed by this gadget
		SetUnitRulesParam(unitID, "maker_metal", nil, {public = true})
		SetUnitRulesParam(unitID, "maker_energy", nil, {public = true})
		return
	end
	if not metalSpotValue then return end

	if THROTTLE then
		local _, _, inBuild = GetUnitIsStunned(unitID)
		if inBuild then
			ThrottleRemove(unitID)
		else
			ThrottleAdd(unitID, cfg)
		end
		return
	end

	-- Metal production
	local makes = metalSpotValue * cfg.mult
	if makes < 0 then makes = 0 end
	SetUnitResourcing(unitID, METAL_CHANNEL, makes)

	-- Energy drain (scaled)
	local scaledEnergy = GetScaledEnergy(cfg.energyBase)
	local appliedEnergy = ENERGY_SIGN * scaledEnergy
	SetUnitResourcing(unitID, ENERGY_USE_CHANNEL, appliedEnergy)

	-- Publish exact values for widgets/UI
	-- Store metal as positive production
	-- Store energy as positive drain for easier display
	SetUnitRulesParam(unitID, "maker_metal", makes, {public = true})
	SetUnitRulesParam(unitID, "maker_energy", math.abs(appliedEnergy), {public = true})
end

local function ApplyToAllExisting()
	local units = GetAllUnits()
	for i = 1, #units do
		local unitID = units[i]
		if not GetUnitIsDead(unitID) then
			ApplyToUnit(unitID)
		end
	end
end

-- ------------------------------------------------------------
-- Events
-- ------------------------------------------------------------

function gadget:GameFrame(n)
	-- Wait until metalSpot_value exists
	if not metalSpotValue then
		local v = GetGameRulesParam("metalSpot_value")
		if type(v) == "number" then
			metalSpotValue = v
			appliedValue   = v
			Echo(string.format(
					"[MetalMakerScaler] metalSpot_value=%.3f (metal=%s, energy=%s sign=%d), applying maker outputs",
					metalSpotValue, METAL_CHANNEL, ENERGY_USE_CHANNEL, ENERGY_SIGN
			))
			ApplyToAllExisting()
		end
		return
	end

	-- If it changes mid-game, reapply (because energy is computed live from current metalSpotValue)
	local v = GetGameRulesParam("metalSpot_value")
	if type(v) == "number" and v ~= appliedValue then
		metalSpotValue = v
		appliedValue   = v
		Echo(string.format("[MetalMakerScaler] metalSpot_value changed to %.3f, reapplying maker outputs", v))
		ApplyToAllExisting()
	end

	if THROTTLE and n % THROTTLE_TUNE.period == 0 then
		ThrottleUpdate()
	end
end

function gadget:UnitFinished(unitID, unitDefID, unitTeam)
	ApplyToUnit(unitID)
end

function gadget:UnitGiven(unitID, unitDefID, newTeam, oldTeam)
	ApplyToUnit(unitID)
end

function gadget:UnitTaken(unitID, unitDefID, oldTeam, newTeam)
	ApplyToUnit(unitID)
end

function gadget:UnitDestroyed(unitID)
	if THROTTLE then
		ThrottleRemove(unitID)
	end
	SetUnitRulesParam(unitID, "maker_metal", nil, {public = true})
	SetUnitRulesParam(unitID, "maker_energy", nil, {public = true})
end
