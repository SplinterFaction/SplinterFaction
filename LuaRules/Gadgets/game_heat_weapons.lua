function gadget:GetInfo()
	return {
		name    = "Heat Weapons",
		desc    = "Converts damage from marked weapons into heat buildup; heat dissipates; at 100% unit explodes",
		author  = "",
		date    = "2026-02-22",
		license = "GNU GPL, v2 or later",
		layer   = 0,
		enabled = true
	}
end

--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
if not gadgetHandler:IsSyncedCode() then
	return
end
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- CUSTOM PARAMS REFERENCE
--------------------------------------------------------------------------------
-- All customParams values are strings in the defs, even numeric ones.
-- Anything not listed here is ignored by this gadget.
--
-- WEAPON DEF customParams (weapondefs / alldefs_post)
--
--   heatweapon = "1"
--       REQUIRED to make a weapon a heat weapon. Any value other than the
--       exact string "1" means the weapon is treated as a normal weapon and
--       this gadget never touches it.
--       A heat weapon deals NO hit point damage -- 100% of its damage value
--       is converted into heat energy instead.
--
--   heatmult = "<number>"          default: 1.0
--       Heat energy generated per point of weapon damage.
--       heatEnergy += damage * heatmult
--       Use this to make a weapon "hot" without inflating its damage value
--       (e.g. a low-damage flamer with heatmult = "3").
--
--
-- UNIT DEF customParams (unitdefs / alldefs_post)
--
--   heat_capacity_mult = "<number>"   default: 1.0
--       Multiplies the unit's heat capacity.
--       capacity = metalCost * HEAT_CAPACITY_PER_METAL * heat_capacity_mult
--       Higher = takes more heat energy to reach 100%, i.e. more heat resistant.
--       Note capacity already scales with metal cost, so this is a per-unit
--       tuning knob on top of that, not the primary scaling.
--
--   heat_cooling_mult = "<number>"    default: 1.0
--       Multiplies the unit's cooling rate.
--       coolingPower = (capacity / HEAT_FULL_COOL_SECONDS) * heat_cooling_mult
--       Cooling is capacity-relative, so by default EVERY unit sheds a full
--       heat bar in HEAT_FULL_COOL_SECONDS regardless of size. This param is
--       therefore a straight time knob:
--           time to cool from 100% = HEAT_FULL_COOL_SECONDS / heat_cooling_mult
--           "2.0" = cools in half the time    "0.5" = takes twice as long
--       "0" = never cools (heat is permanent until death).
--       Note heat_capacity_mult does NOT change cooling time -- it changes how
--       much heat damage is needed to fill the bar. The two knobs are
--       independent: capacity = toughness, cooling = recovery speed.
--
--   heat_immune = "1"                 default: absent (not immune)
--       Unit is completely unaffected by heat weapons: it accumulates no heat,
--       never gets the heat slow, never explodes from heat, and takes no hit
--       point damage from heat weapons either (their damage value is calibrated
--       as heat energy, not HP, so passing it through would be meaningless).
--       Accepted truthy values: "1", "true", "yes".
--       Evaluated once per unitDefID at gadget load -- this is a static
--       property of the unit type, not a runtime toggle.
--
--
-- UNIT RULES PARAMS PUBLISHED BY THIS GADGET (read by widgets / other gadgets)
--
--   "heat"           number 0..100, inlos    current heat percentage
--   "killedByHeat"   1 when the unit died from reaching 100% heat
--   "heatKiller"     unitID of the attacker credited with the heat kill
--   "heatWeaponDef"  weaponDefID of the shot that pushed the unit to 100%
--------------------------------------------------------------------------------

local IN_LOS = { inlos = true }

local IterableMap = VFS.Include("LuaRules/Gadgets/Include/IterableMap.lua")
local heatedUnits = IterableMap.New()

-- Update frequency (frames). 10 = ~3 updates/sec at 30fps sim.
local UPDATE_PERIOD = 10 -- 3 times a second instead of 6. Trying to squeeze a little performance back

local HEAT_DEATH_FLAG   = "killedByHeat"   -- numeric: 1 = heat, nil/0 otherwise
local HEAT_DEATH_KILLER = "heatKiller"     -- optional: attacker unitID
local HEAT_DEATH_WDID   = "heatWeaponDef"  -- optional: weaponDefID

local spGetUnitPosition = Spring.GetUnitPosition
local spSpawnCEG        = Spring.SpawnCEG

--------------------------------------------------------------------------------
-- Heat slow tuning
--------------------------------------------------------------------------------
-- These lopsided values are so that if for whatever reason a unit or units continually go above/below the threshold, it isn't triggering a million calls.
local HEAT_SLOW_ON  = 55 --Percent
local HEAT_SLOW_OFF = 45 --Percent

local HEAT_SLOW_MAXSPEED_MULT = 0.70
local HEAT_SLOW_ACCRATE_MULT  = 0.75
local HEAT_SLOW_TURNRATE_MULT = 0.85

local MoveCtrl = Spring.MoveCtrl
local SetGroundMoveTypeData = MoveCtrl and MoveCtrl.SetGroundMoveTypeData
local GetGroundMoveTypeData = MoveCtrl and MoveCtrl.GetGroundMoveTypeData -- if available in your build

local HEAT_RULES_UPDATE_THRESHOLD = 1  -- percent difference required to update

--------------------------------------------------------------------------------
-- Tuning (global defaults)
--------------------------------------------------------------------------------

-- Heat "energy" capacity scales with target metal cost:
-- capacity = metalCost * HEAT_CAPACITY_PER_METAL
-- Bigger units => more capacity => require more heat damage to reach 100%.
local HEAT_CAPACITY_PER_METAL = 10

-- Cooling is capacity-relative: a unit sheds its OWN full capacity over this
-- many seconds, so time-to-cool is constant across the roster regardless of
-- unit size. A 100-metal scout and a 5000-metal titan both go 100% -> 0% in
-- HEAT_FULL_COOL_SECONDS.
--   coolingPower = capacity / HEAT_FULL_COOL_SECONDS * heat_cooling_mult
-- Cooling is linear (a flat energy/sec derived from capacity), not exponential,
-- so partial heat clears proportionally: 50% heat clears in half this time.
local HEAT_FULL_COOL_SECONDS = 15

-- Optional: small delay (frames) after last heat hit before cooling starts.
local COOLING_DELAY_FRAMES = 0

-- Clamp displayed heat % to [0..100]
local function clamp01(x)
	if x < 0 then return 0 end
	if x > 1 then return 1 end
	return x
end

local function GetUnitMetalCost(unitDefID)
	local ud = UnitDefs[unitDefID]
	if not ud then return 0 end
	return (ud.metalCost or ud.metal or 0)
end


--------------------------------------------------------------------------------
-- Visuals
--------------------------------------------------------------------------------

local HEAT_CEG_INTERVAL = 2 * 30 -- 60 frames

local pieceCache = {}

local function GetRandomPiece(unitID, unitDefID)

	local cache = pieceCache[unitDefID]

	if not cache then
		local pieces = Spring.GetUnitPieceList(unitID)
		local pieceMap = Spring.GetUnitPieceMap(unitID)

		if not pieces or not pieceMap then return end

		cache = {}
		for i=1,#pieces do
			cache[i] = pieceMap[pieces[i]]
		end

		pieceCache[unitDefID] = cache
	end

	return cache[math.random(1,#cache)]
end

local function SpawnCEG(unitID, unitDefID, cegName)

	local pieceIndex = GetRandomPiece(unitID, unitDefID)
	if not pieceIndex then return end

	local px, py, pz = Spring.GetUnitPiecePosDir(unitID, pieceIndex)
	if not px then return end

	Spring.SpawnCEG(cegName, px, py, pz, 0,1,0)
end

--------------------------------------------------------------------------------
-- Debug
--------------------------------------------------------------------------------

local DEBUG_HEAT = false
local DEBUG_ECHO_INTERVAL = 15  -- frames between echo updates per unit

--------------------------------------------------------------------------------
-- Heat slow helpers
--------------------------------------------------------------------------------

local function CacheBaseMoveData(unitID, unitDefID, data)
	-- This only matters for ground movers. If the call fails, we just skip slow.
	data.baseMove = data.baseMove or {}

	-- Prefer engine-provided move data if available.
	if GetGroundMoveTypeData then
		local ok, mtd = pcall(GetGroundMoveTypeData, unitID)
		if ok and mtd then
			data.baseMove.maxSpeed = mtd.maxSpeed
			data.baseMove.accRate  = mtd.accRate
			data.baseMove.turnRate = mtd.turnRate
			return
		end
	end

	-- Fallback: we can at least get a baseline maxSpeed from UnitDef.
	-- (acc/turn might not be present here, so they may remain nil.)
	local ud = UnitDefs[unitDefID]
	if ud then
		data.baseMove.maxSpeed = data.baseMove.maxSpeed or ud.speed
		data.baseMove.turnRate = data.baseMove.turnRate or ud.turnRate
		data.baseMove.accRate  = data.baseMove.accRate  or ud.accel
	end
end

local function ApplyHeatSlow(unitID, data)
	if not SetGroundMoveTypeData then return end
	if not data or data.slowApplied then return end
	if not Spring.ValidUnitID(unitID) or Spring.GetUnitIsDead(unitID) then return end

	CacheBaseMoveData(unitID, data.unitDefID, data)

	local bm = data.baseMove
	if not bm or not bm.maxSpeed then
		-- No baseline -> don’t apply.
		return
	end

	local values = {
		maxSpeed = bm.maxSpeed * HEAT_SLOW_MAXSPEED_MULT,
	}

	-- Only set keys we successfully cached (avoid stomping nil/unknown)
	if bm.accRate then
		values.accRate = bm.accRate * HEAT_SLOW_ACCRATE_MULT
	end
	if bm.turnRate then
		values.turnRate = bm.turnRate * HEAT_SLOW_TURNRATE_MULT
	end

	pcall(SetGroundMoveTypeData, unitID, values)
	data.slowApplied = true
end

local function ClearHeatSlow(unitID, data)
	if not SetGroundMoveTypeData then return end
	if not data or not data.slowApplied then return end
	if not Spring.ValidUnitID(unitID) then return end

	local bm = data.baseMove
	if not bm or not bm.maxSpeed then
		data.slowApplied = false
		return
	end

	local values = {
		maxSpeed = bm.maxSpeed,
	}
	if bm.accRate then
		values.accRate = bm.accRate
	end
	if bm.turnRate then
		values.turnRate = bm.turnRate
	end

	pcall(SetGroundMoveTypeData, unitID, values)
	data.slowApplied = false
end

local function UpdateSlowState(unitID, data, pct)
	if (not data.slowApplied) and pct > HEAT_SLOW_ON then
		ApplyHeatSlow(unitID, data)
	elseif data.slowApplied and pct < HEAT_SLOW_OFF then
		ClearHeatSlow(unitID, data)
	end
end

--------------------------------------------------------------------------------
-- Cache weapon heat params
--------------------------------------------------------------------------------

local weaponHeat = {}

do
	local wds = WeaponDefs
	for weaponDefID = 1, #wds do
		local wd = wds[weaponDefID]
		local cp = wd and wd.customParams
		if cp and cp.heatweapon == "1" then
			weaponHeat[weaponDefID] = {
				mult = tonumber(cp.heatmult) or 1.0,
			}
		end
	end
end

--------------------------------------------------------------------------------
-- Cache unit heat immunity
--------------------------------------------------------------------------------
-- Immunity is a static property of the unit type, so resolve it once at load
-- rather than reading customParams on every damage event.

local heatImmune = {}

do
	local function IsTruthy(v)
		return v == "1" or v == 1 or v == "true" or v == "yes"
	end

	for unitDefID = 1, #UnitDefs do
		local ud = UnitDefs[unitDefID]
		local cp = ud and ud.customParams
		if cp and IsTruthy(cp.heat_immune) then
			heatImmune[unitDefID] = true
		end
	end
end

--------------------------------------------------------------------------------
-- Per-unit init
--------------------------------------------------------------------------------

local function initHeatedUnit(unitID, unitDefID)
	local metalCost = GetUnitMetalCost(unitDefID)
	if metalCost <= 0 then
		metalCost = 1
	end

	local ud = UnitDefs[unitDefID]
	local ucp = ud and ud.customParams or {}
	local capacityMult = tonumber(ucp.heat_capacity_mult) or 1.0
	local coolingMult  = tonumber(ucp.heat_cooling_mult)  or 1.0

	local capacity = math.max(1, metalCost * HEAT_CAPACITY_PER_METAL * capacityMult)
	-- Capacity-relative: shed a full tank in HEAT_FULL_COOL_SECONDS, whatever
	-- the tank size. capacityMult is already baked into capacity, so a unit
	-- with double capacity also cools twice as fast in absolute terms and
	-- still takes the same wall-clock time to go from 100% to 0%.
	local coolSeconds  = math.max(0.01, HEAT_FULL_COOL_SECONDS)
	local coolingPower = math.max(0, (capacity / coolSeconds) * coolingMult)

	local data = {
		unitID          = unitID,
		unitDefID       = unitDefID,
		metalCost       = metalCost,
		heatEnergy      = 0,
		heatCapacity    = capacity,
		coolingPower    = coolingPower,
		lastFrameHeated = -100000,

		-- debug throttle
		lastEchoFrame   = -100000,
		lastEchoValue   = -1,

		-- slow state
		slowApplied     = false,
		baseMove        = {},  -- cached maxSpeed/accRate/turnRate

		lastHeatPercent = -1,

		-- visual throttle
		lastCEGFrame    = -100000,
	}

	IterableMap.Add(heatedUnits, unitID, data)
	Spring.SetUnitRulesParam(unitID, "heat", 0, IN_LOS)
	return data
end

local function setHeatRulesParam(unitID, heatEnergy, heatCapacity, data)
	local pct = 100 * clamp01(heatEnergy / heatCapacity)

	-- Only update rulesparam if change exceeds threshold
	if data then
		local last = data.lastHeatPercent or -1
		if math.abs(pct - last) >= HEAT_RULES_UPDATE_THRESHOLD then
			Spring.SetUnitRulesParam(unitID, "heat", pct, IN_LOS)
			data.lastHeatPercent = pct
		end
	else
		-- fallback safety
		Spring.SetUnitRulesParam(unitID, "heat", pct, IN_LOS)
	end

	-- Debug output (unchanged)
	if DEBUG_HEAT and data then
		local frame = Spring.GetGameFrame()
		if math.abs(pct - (data.lastEchoValue or -1)) >= 0.5 then
			if frame - (data.lastEchoFrame or 0) >= DEBUG_ECHO_INTERVAL then
				local unitName = UnitDefs[data.unitDefID].name
				Spring.Echo(string.format("[HEAT DEBUG] %s (ID %d): %.1f%%", unitName, unitID, pct))
				data.lastEchoFrame = frame
				data.lastEchoValue = pct
			end
		end
	end

	-- Update slow state whenever heat changes
	if data then
		UpdateSlowState(unitID, data, pct)
	end

	return pct
end

--------------------------------------------------------------------------------
-- Cooling / ticking
--------------------------------------------------------------------------------

local function DestroyUnitSafe(unitID, attackerID)
	-- aircraft fall out of the sky first (unit_crashing_aircraft.lua)
	if GG.CrashAircraft and GG.CrashAircraft(unitID, (attackerID or 0) > 0 and attackerID or nil) then return end
	if attackerID and attackerID > 0 then
		local ok = pcall(Spring.DestroyUnit, unitID, false, false, attackerID)
		if ok then return end
	end
	pcall(Spring.DestroyUnit, unitID, false, false)
end

local function UpdateHeatedUnit(unitID, data, index, frame)
	if not Spring.ValidUnitID(unitID) then
		return true
	end

	local heatPct = 100 * clamp01(data.heatEnergy / data.heatCapacity)
	if heatPct >= 25 and frame - (data.lastCEGFrame or -100000) >= HEAT_CEG_INTERVAL then
		SpawnCEG(unitID, data.unitDefID, "flamepoof")
		data.lastCEGFrame = frame
	end

	if Spring.GetUnitIsDead(unitID) then
		-- best effort restore (in case it matters for death pipeline)
		if data.slowApplied then
			ClearHeatSlow(unitID, data)
		end
		return true
	end

	if data.heatEnergy <= 0 then
		-- cooled out
		Spring.SetUnitRulesParam(unitID, "heat", 0, IN_LOS)
		if data.slowApplied then
			ClearHeatSlow(unitID, data)
		end
		return true
	end

	local framesSinceHeat = frame - (data.lastFrameHeated or -100000)
	if framesSinceHeat <= COOLING_DELAY_FRAMES then
		return
	end

	local dt = UPDATE_PERIOD / 30
	local cool = data.coolingPower * dt
	if cool > 0 then
		data.heatEnergy = data.heatEnergy - cool
		if data.heatEnergy < 0 then data.heatEnergy = 0 end
	end

	setHeatRulesParam(unitID, data.heatEnergy, data.heatCapacity, data)

	if data.heatEnergy <= 0 then
		Spring.SetUnitRulesParam(unitID, "heat", 0, IN_LOS)
		if data.slowApplied then
			ClearHeatSlow(unitID, data)
		end
		return true
	end
end

function gadget:GameFrame(frame)
	IterableMap.ApplyFraction(heatedUnits, UPDATE_PERIOD, frame % UPDATE_PERIOD, UpdateHeatedUnit, frame)
end

--------------------------------------------------------------------------------
-- Core: convert damage -> heat
--------------------------------------------------------------------------------

function gadget:UnitPreDamaged(unitID, unitDefID, unitTeam, damage, paralyzer,
                               weaponDefID, projectileID, attackerID, attackerDefID, attackerTeam)

	local wh = weaponHeat[weaponDefID]
	if not wh then
		return damage
	end

	-- heat_immune = "1": no heat, no slow, no death, and no hit point damage.
	-- Heat weapon damage values are calibrated as heat energy rather than HP,
	-- so letting them through as normal damage would not be meaningful.
	-- (If immune units should instead take the raw damage, change this to
	--  "return damage".)
	if heatImmune[unitDefID] then
		return 0
	end

	if damage <= 0 then
		return 0
	end

	local data = IterableMap.Get(heatedUnits, unitID)
	if not data then
		data = initHeatedUnit(unitID, unitDefID)
	end

	local frame = Spring.GetGameFrame()
	data.lastFrameHeated = frame

	data.heatEnergy = data.heatEnergy + (damage * wh.mult)

	local pct = setHeatRulesParam(unitID, data.heatEnergy, data.heatCapacity, data)

	if pct >= 100 then
		-- Mark death reason for other gadgets
		Spring.SetUnitRulesParam(unitID, HEAT_DEATH_FLAG, 1)
		if attackerID and attackerID > 0 then
			Spring.SetUnitRulesParam(unitID, HEAT_DEATH_KILLER, attackerID)
		end
		if weaponDefID then
			Spring.SetUnitRulesParam(unitID, HEAT_DEATH_WDID, weaponDefID)
		end

		-- Best effort: restore move values (doesn't really matter, but keeps state clean)
		if data.slowApplied then
			ClearHeatSlow(unitID, data)
		end

		DestroyUnitSafe(unitID, attackerID)
		return 0
	end

	return 0
end
