function gadget:GetInfo()
	return {
		name    = "Transport Slots",
		desc    = "Transports carry by slots and tech level, load everything in reach at once and unload it all in a group",
		author  = "",
		date    = "2026-11-29",
		license = "GPLv2",
		layer   = 0,
		enabled = true,
	}
end

--------------------------------------------------------------------------------
--
--  HOW TRANSPORTS WORK
--
--  Slots. Every transport has a number of slots (5) and a highest tech level
--  it can lift (its own). A passenger takes as many slots as its tech level:
--  Tech 1 one slot, Tech 2 two, Tech 3 three. So a Tech 3 transport lifts a
--  Tech 3 unit and a Tech 2 unit, or five Tech 1 units, and so on. The engine's
--  own limits (mass, footprint, capacity) are not used: the unit definitions
--  set them out of the way (gamedata/alldefs_post.lua).
--
--  Loading. A transport has a loading radius. Anything it is allowed to carry
--  that is inside the radius is picked up at once, several units in the same
--  moment. There are three ways in:
--    * a unit is ordered onto a transport (right click on it): it walks to the
--      transport and is taken aboard when it is in reach
--    * a transport is ordered to load one unit: it flies to it
--    * a transport is ordered to load an area: it flies from unit to unit,
--      taking everything in reach each time, until it is full or none are left
--
--  Unloading. The transport flies to the spot and sets everything down in the
--  same moment, spread around the spot so that no two units overlap.
--
--  Aboard. Passengers are not drawn, cannot be selected, and are hidden from
--  the other side entirely (their line-of-sight state is masked), so an enemy
--  cannot tell a full transport from an empty one. What is aboard is published
--  to allies only, as the unit rules param "transport_cargo": the slot cost of
--  each passenger in loading order, e.g. "3,2".
--
--  Commands. The player uses the engine's Load / Unload buttons, cursors and
--  right click. AllowCommand catches those orders and gives the unit this
--  gadget's own command in their place, because the engine's versions cannot
--  be made to load several units at once or to honour slots.
--
--------------------------------------------------------------------------------

local CMD_SF_LOAD   = 36510 -- transport: load a unit {unitID} or an area {x, y, z, r}
local CMD_SF_UNLOAD = 36511 -- transport: unload everything at {x, y, z}
local CMD_SF_BOARD  = 36512 -- passenger: get aboard transport {unitID}

-- Loading and unloading each have a sound. It is played on this side, and
-- only for the transport's own side (and spectators who see everything), so
-- that an enemy cannot hear what he is not allowed to see.
local SOUND = {
	load   = "sounds/misc/transport_load.wav",
	unload = "sounds/misc/transport_unload.wav",
	volume = 1.0,
}

if not gadgetHandler:IsSyncedCode() then
	local function PlayTransportSound(_, kind, allyTeam, x, y, z)
		local _, fullView = Spring.GetSpectatingState()
		if fullView or allyTeam == Spring.GetLocalAllyTeamID() then
			Spring.PlaySoundFile(SOUND[kind], SOUND.volume, x, y, z, "sfx")
		end
	end

	function gadget:Initialize()
		gadgetHandler:AddSyncAction("sf_transport_sound", PlayTransportSound)
	end

	function gadget:Shutdown()
		gadgetHandler:RemoveSyncAction("sf_transport_sound")
	end
	return
end

local TUNE = {
	slots          = 5,    -- per transport, unless customParams.transportslots says otherwise
	radiusBase     = 170,  -- loading radius of a Tech 1 transport (customParams.transportradius overrides)
	radiusPerTech  = 40,   -- added per tech level above 1
	unloadReach    = 45,   -- a transport this close to the spot (elmos, flat) sets down
	spotStep       = 14,   -- grid the unload spots are searched on
	spotRadius     = 340,  -- how far from the spot a unit may be set down
	spotGap        = 6,    -- clear space kept between two units set down
	shootdownDamage = 0.5, -- share of full health a passenger loses when its transport is destroyed
	soundGap       = 10,   -- frames: several units loading together make one sound, not one each
	tick           = 4,    -- frames between updates of units that are loading or unloading
}

local spGetUnitPosition      = Spring.GetUnitPosition
local spGetUnitDefID         = Spring.GetUnitDefID
local spGetUnitTeam          = Spring.GetUnitTeam
local spGetUnitAllyTeam      = Spring.GetUnitAllyTeam
local spGetUnitTransporter   = Spring.GetUnitTransporter
local spGetUnitIsDead        = Spring.GetUnitIsDead
local spGetUnitIsBeingBuilt  = Spring.GetUnitIsBeingBuilt
local spGetUnitsInCylinder   = Spring.GetUnitsInCylinder
local spGetUnitCurrentCommand= Spring.GetUnitCurrentCommand
local spGetGroundHeight      = Spring.GetGroundHeight
local spValidUnitID          = Spring.ValidUnitID
local spAreTeamsAllied       = Spring.AreTeamsAllied
local spSetUnitMoveGoal      = Spring.SetUnitMoveGoal
local spGiveOrderToUnit      = Spring.GiveOrderToUnit
local spSetUnitRulesParam    = Spring.SetUnitRulesParam
local spTestMoveOrder        = Spring.TestMoveOrder

local CMD_LOAD_UNITS   = CMD.LOAD_UNITS
local CMD_UNLOAD_UNITS = CMD.UNLOAD_UNITS
local CMD_UNLOAD_UNIT  = CMD.UNLOAD_UNIT
local CMD_LOAD_ONTO    = CMD.LOAD_ONTO
local CMD_INSERT       = CMD.INSERT
local CMD_REMOVE       = CMD.REMOVE

local sqrt, max, floor = math.sqrt, math.max, math.floor

--------------------------------------------------------------------------------
-- Unit types
--------------------------------------------------------------------------------

local function TechOf(ud)
	local cp = ud.customParams or {}
	return tonumber(string.match(cp.requiretech or "", "(%d+)")) or 1
end

local transportDefs = {} -- unitDefID -> { slots, maxTech, radius }
local cargoDefs     = {} -- unitDefID -> { cost, tech, radius }

for unitDefID, ud in pairs(UnitDefs) do
	local cp = ud.customParams or {}
	if ud.isTransport and (ud.transportCapacity or 0) > 0 then
		local tech = max(1, TechOf(ud))
		transportDefs[unitDefID] = {
			slots   = tonumber(cp.transportslots) or TUNE.slots,
			maxTech = tonumber(cp.transportmaxtech) or tech,
			radius  = tonumber(cp.transportradius) or (TUNE.radiusBase + TUNE.radiusPerTech * (tech - 1)),
		}
	end
	-- What can ride: anything that moves on land (or hovers) and is not
	-- excluded by its definition. Aircraft, ships and structures cannot.
	local mobile = (ud.speed or 0) > 0 and not ud.canFly and not ud.isBuilding and not ud.isImmobile
	local ship = (ud.minWaterDepth or 0) > 0
	if mobile and not ship and not ud.cantBeTransported then
		local tech = TechOf(ud)
		cargoDefs[unitDefID] = {
			tech   = tech,
			cost   = tonumber(cp.transportslotcost) or max(1, tech),
			-- half the footprint's longer side, in elmos
			radius = max(ud.xsize or 2, ud.zsize or 2) * 4,
		}
	end
end

--------------------------------------------------------------------------------
-- What is aboard
--------------------------------------------------------------------------------

local dying  = {} -- transportID -> true from the moment it is destroyed
local cargo  = {} -- transportID -> { used = slots in use, list = { {id, cost}, ... } }
local riding = {} -- passengerID -> transportID

local lastSound = {} -- transportID -> { load = frame, unload = frame }
local quiet = false  -- true while what is already aboard is read back in

local function PlaySound(transportID, kind)
	if quiet then
		return
	end
	local frame = Spring.GetGameFrame()
	local last = lastSound[transportID]
	if not last then
		last = {}
		lastSound[transportID] = last
	end
	if last[kind] and frame - last[kind] < TUNE.soundGap then
		return
	end
	last[kind] = frame
	local x, y, z = spGetUnitPosition(transportID)
	if x then
		SendToUnsynced("sf_transport_sound", kind, spGetUnitAllyTeam(transportID), x, y, z)
	end
end

local function PublishCargo(transportID)
	local c = cargo[transportID]
	local text = ""
	if c then
		local parts = {}
		for i = 1, #c.list do
			parts[i] = c.list[i][2]
		end
		text = table.concat(parts, ",")
	end
	spSetUnitRulesParam(transportID, "transport_cargo", text, {allied = true})
end

-- True when `transportID` could take `passengerID` aboard right now.
local function CanCarry(transportID, transportDefID, passengerID, passengerDefID)
	local t = transportDefs[transportDefID]
	local p = cargoDefs[passengerDefID]
	if not (t and p) or transportID == passengerID then
		return false
	end
	if p.tech > t.maxTech then
		return false
	end
	local used = cargo[transportID] and cargo[transportID].used or 0
	if used + p.cost > t.slots then
		return false
	end
	if spGetUnitTransporter(passengerID) or spGetUnitIsBeingBuilt(passengerID) then
		return false
	end
	local tTeam, pTeam = spGetUnitTeam(transportID), spGetUnitTeam(passengerID)
	return tTeam ~= nil and pTeam ~= nil and (tTeam == pTeam or spAreTeamsAllied(tTeam, pTeam))
end

-- Hides a passenger from everyone's view and from the other side's knowledge,
-- or brings it back.
local allyTeams = Spring.GetAllyTeamList()
local LOS_ALL = 15 -- in LOS, in radar, was in LOS, continuous radar

local function SetAboard(unitID, aboard)
	Spring.SetUnitNoDraw(unitID, aboard)
	Spring.SetUnitNoSelect(unitID, aboard)
	Spring.SetUnitNoMinimap(unitID, aboard)
	local own = spGetUnitAllyTeam(unitID)
	for i = 1, #allyTeams do
		local allyTeam = allyTeams[i]
		if allyTeam ~= own then
			if aboard then
				-- the gadget now decides what this side knows: nothing
				Spring.SetUnitLosMask(unitID, allyTeam, LOS_ALL)
				Spring.SetUnitLosState(unitID, allyTeam, 0)
			else
				Spring.SetUnitLosMask(unitID, allyTeam, 0)
			end
		end
	end
end

local pieceOf = {} -- transportDefID -> piece passengers are attached to

local function AttachPiece(transportID, transportDefID)
	local piece = pieceOf[transportDefID]
	if not piece then
		local map = Spring.GetUnitPieceMap(transportID) or {}
		piece = map.link or map.base or 1
		pieceOf[transportDefID] = piece
	end
	return piece
end

local function Load(transportID, transportDefID, passengerID)
	Spring.UnitAttach(transportID, passengerID, AttachPiece(transportID, transportDefID))
end

function gadget:UnitLoaded(unitID, unitDefID, unitTeam, transportID, transportTeam)
	local c = cargo[transportID]
	if not c then
		c = {used = 0, list = {}}
		cargo[transportID] = c
	end
	local cost = (cargoDefs[unitDefID] and cargoDefs[unitDefID].cost) or 1
	c.list[#c.list + 1] = {unitID, cost}
	c.used = c.used + cost
	riding[unitID] = transportID
	SetAboard(unitID, true)
	PublishCargo(transportID)
	PlaySound(transportID, "load")
end

local function Forget(passengerID)
	local transportID = riding[passengerID]
	if not transportID then
		return
	end
	riding[passengerID] = nil
	local c = cargo[transportID]
	if not c then
		return
	end
	for i = #c.list, 1, -1 do
		if c.list[i][1] == passengerID then
			c.used = c.used - c.list[i][2]
			table.remove(c.list, i)
		end
	end
	if #c.list == 0 then
		cargo[transportID] = nil
	end
	if spValidUnitID(transportID) then
		PublishCargo(transportID)
	end
end

function gadget:UnitUnloaded(unitID, unitDefID, unitTeam, transportID, transportTeam)
	Forget(unitID)
	SetAboard(unitID, false)
	-- Released because the transport died. Being shot down hurts: each
	-- passenger loses a share of its full health (and dies if it has less
	-- left). The engine lets them all go from the same point, so they are
	-- also pushed apart a little as they fall.
	if transportID and (dying[transportID] or spGetUnitIsDead(transportID) or not spValidUnitID(transportID)) then
		local a = (unitID * 2.399) % 6.283
		Spring.AddUnitImpulse(unitID, math.cos(a) * 1.5, 0, math.sin(a) * 1.5)
		local _, maxHealth = Spring.GetUnitHealth(unitID)
		if maxHealth and TUNE.shootdownDamage > 0 then
			Spring.AddUnitDamage(unitID, maxHealth * TUNE.shootdownDamage)
		end
	elseif transportID then
		PlaySound(transportID, "unload")
	end
end

--------------------------------------------------------------------------------
-- Setting down
--------------------------------------------------------------------------------

-- Spots around the drop point, nearest first.
local spotOffsets = {}
do
	local step, reach = TUNE.spotStep, TUNE.spotRadius
	local n = floor(reach / step)
	for ix = -n, n do
		for iz = -n, n do
			local x, z = ix * step, iz * step
			local d = x * x + z * z
			if d <= reach * reach then
				spotOffsets[#spotOffsets + 1] = {x, z, d}
			end
		end
	end
	table.sort(spotOffsets, function(a, b)
		if a[3] ~= b[3] then return a[3] < b[3] end
		if a[1] ~= b[1] then return a[1] < b[1] end
		return a[2] < b[2]
	end)
end

-- Is the ground at (x, z) free of other units for something of this radius?
local function SpotIsClear(x, z, radius, placed, ignore)
	for i = 1, #placed do
		local p = placed[i]
		local dx, dz = x - p[1], z - p[2]
		local need = radius + p[3] + TUNE.spotGap
		if dx * dx + dz * dz < need * need then
			return false
		end
	end
	local near = spGetUnitsInCylinder(x, z, radius + 48)
	for i = 1, #near do
		local other = near[i]
		if not ignore[other] then
			local od = UnitDefs[spGetUnitDefID(other) or -1]
			if od and not od.canFly then
				local ox, _, oz = spGetUnitPosition(other)
				local need = radius + max(od.xsize or 2, od.zsize or 2) * 4 + TUNE.spotGap
				local dx, dz = x - ox, z - oz
				if dx * dx + dz * dz < need * need then
					return false
				end
			end
		end
	end
	return true
end

-- Sets every passenger down around (cx, cz). A unit with nowhere to stand
-- (water, cliffs, a packed base) stays aboard.
local function UnloadAll(transportID, cx, cz)
	local c = cargo[transportID]
	if not c then
		return
	end
	-- biggest first, so the large ones get the spots nearest the middle
	local list = {}
	local ignore = {[transportID] = true}
	for i = 1, #c.list do
		local unitID = c.list[i][1]
		local defID = spGetUnitDefID(unitID)
		list[#list + 1] = {unitID, defID, (cargoDefs[defID] and cargoDefs[defID].radius) or 16}
		ignore[unitID] = true
	end
	table.sort(list, function(a, b)
		if a[3] ~= b[3] then return a[3] > b[3] end
		return a[1] < b[1]
	end)

	local placed = {}
	for i = 1, #list do
		local unitID, defID, radius = list[i][1], list[i][2], list[i][3]
		for s = 1, #spotOffsets do
			local x, z = cx + spotOffsets[s][1], cz + spotOffsets[s][2]
			local y = spGetGroundHeight(x, z)
			if spTestMoveOrder(defID, x, y, z, 0, 0, 0, true, true, false)
					and SpotIsClear(x, z, radius, placed, ignore) then
				Spring.UnitDetach(unitID)
				Spring.SetUnitPosition(unitID, x, y, z)
				Spring.SetUnitVelocity(unitID, 0, 0, 0)
				placed[#placed + 1] = {x, z, radius}
				break
			end
		end
	end
end

--------------------------------------------------------------------------------
-- The three commands, one step at a time
--------------------------------------------------------------------------------

local function Flat(ax, az, bx, bz)
	local dx, dz = ax - bx, az - bz
	return sqrt(dx * dx + dz * dz)
end

-- Each returns true when the command is finished.

local function BoardStep(unitID, unitDefID, params)
	local transportID = params[1]
	if not (transportID and spValidUnitID(transportID)) or spGetUnitIsDead(transportID) then
		return true
	end
	if spGetUnitTransporter(unitID) then
		return true
	end
	local tDefID = spGetUnitDefID(transportID)
	if not CanCarry(transportID, tDefID, unitID, unitDefID) then
		return true -- full, too high a tech, or no longer a friend
	end
	local radius = transportDefs[tDefID].radius
	local x, _, z = spGetUnitPosition(unitID)
	local tx, _, tz = spGetUnitPosition(transportID)
	if Flat(x, z, tx, tz) <= radius then
		Load(transportID, tDefID, unitID)
		return true
	end
	spSetUnitMoveGoal(unitID, tx, spGetGroundHeight(tx, tz), tz, radius * 0.5)
	return false
end

local function LoadStep(unitID, unitDefID, params)
	local def = transportDefs[unitDefID]
	if not def then
		return true
	end
	local x, _, z = spGetUnitPosition(unitID)

	if #params < 4 then
		-- one unit
		local target = params[1]
		if not (target and spValidUnitID(target)) or spGetUnitIsDead(target) then
			return true
		end
		if not CanCarry(unitID, unitDefID, target, spGetUnitDefID(target)) then
			return true
		end
		local tx, _, tz = spGetUnitPosition(target)
		if Flat(x, z, tx, tz) <= def.radius then
			Load(unitID, unitDefID, target)
			return true
		end
		spSetUnitMoveGoal(unitID, tx, spGetGroundHeight(tx, tz), tz, def.radius * 0.4)
		return false
	end

	-- an area: take everything in reach, then head for the nearest one left
	local team = spGetUnitTeam(unitID)
	local found = spGetUnitsInCylinder(params[1], params[3], params[4], team)
	local nearest, nearestDist, nx, nz
	for i = 1, #found do
		local target = found[i]
		if CanCarry(unitID, unitDefID, target, spGetUnitDefID(target)) then
			local tx, _, tz = spGetUnitPosition(target)
			local d = Flat(x, z, tx, tz)
			if d <= def.radius then
				Load(unitID, unitDefID, target)
			elseif (not nearestDist) or d < nearestDist then
				nearest, nearestDist, nx, nz = target, d, tx, tz
			end
		end
	end
	-- (a unit that no longer fits is not a candidate, so a full transport ends here)
	if not nearest or not CanCarry(unitID, unitDefID, nearest, spGetUnitDefID(nearest)) then
		return true
	end
	spSetUnitMoveGoal(unitID, nx, spGetGroundHeight(nx, nz), nz, def.radius * 0.4)
	return false
end

local function UnloadStep(unitID, unitDefID, params)
	if not cargo[unitID] then
		return true
	end
	local tx, tz = params[1], params[3]
	if not (tx and tz) then
		return true
	end
	local x, _, z = spGetUnitPosition(unitID)
	if Flat(x, z, tx, tz) <= TUNE.unloadReach then
		UnloadAll(unitID, tx, tz)
		return true
	end
	spSetUnitMoveGoal(unitID, tx, spGetGroundHeight(tx, tz), tz, TUNE.unloadReach * 0.4)
	return false
end

local steps = {
	[CMD_SF_LOAD]   = LoadStep,
	[CMD_SF_UNLOAD] = UnloadStep,
	[CMD_SF_BOARD]  = BoardStep,
}

-- CommandFallback is only called a couple of times a second, which makes a
-- pick-up feel late. It registers the unit here and GameFrame runs the same
-- step more often for as long as the command stays at the front of the queue.
local active = {} -- unitID -> { cmdID, tag }

function gadget:CommandFallback(unitID, unitDefID, teamID, cmdID, cmdParams, cmdOptions, cmdTag)
	local step = steps[cmdID]
	if not step then
		return false
	end
	if step(unitID, unitDefID, cmdParams) then
		active[unitID] = nil
		return true, true
	end
	active[unitID] = {cmdID, cmdTag}
	return true, false
end

--------------------------------------------------------------------------------
-- Turning the engine's orders into ours
--------------------------------------------------------------------------------

local pendingDead = {} -- destroyed transports to drop from `dying` next frame
local pending = {} -- orders to give next frame: { unitID, cmdID, params, options }

-- The command to give in place of `cmdID`, or nil to leave the order alone.
local function Translate(unitDefID, cmdID, params, first)
	if cmdID == CMD_LOAD_ONTO then
		return CMD_SF_BOARD, {params[first]}
	end
	if not transportDefs[unitDefID] then
		return nil
	end
	if cmdID == CMD_LOAD_UNITS then
		local out = {}
		for i = first, #params do out[#out + 1] = params[i] end
		return CMD_SF_LOAD, out
	elseif cmdID == CMD_UNLOAD_UNITS or cmdID == CMD_UNLOAD_UNIT then
		return CMD_SF_UNLOAD, {params[first], params[first + 1], params[first + 2]}
	end
	return nil
end

function gadget:AllowCommand(unitID, unitDefID, teamID, cmdID, cmdParams, cmdOptions)
	if cmdID == CMD_INSERT then
		-- params: position in the queue, the command, its options, its params
		local newCmd, newParams = Translate(unitDefID, cmdParams[2], cmdParams, 4)
		if not newCmd then
			return true
		end
		local out = {cmdParams[1], newCmd, cmdParams[3]}
		for i = 1, #newParams do out[#out + 1] = newParams[i] end
		pending[#pending + 1] = {unitID, CMD_INSERT, out, cmdOptions.coded}
		return false
	end
	local newCmd, newParams = Translate(unitDefID, cmdID, cmdParams, 1)
	if not newCmd then
		return true
	end
	pending[#pending + 1] = {unitID, newCmd, newParams, cmdOptions.coded}
	return false
end

-- The engine asks this before it loads anything itself, and when it decides
-- whether the cursor over a transport offers "load". The answer is the slot
-- rule either way.
function gadget:AllowUnitTransport(transportID, transportDefID, transportTeam, passengerID, passengerDefID, passengerTeam)
	return CanCarry(transportID, transportDefID, passengerID, passengerDefID)
end

function gadget:GameFrame(n)
	if #pendingDead > 0 then
		for i = #pendingDead, 1, -1 do
			dying[pendingDead[i]] = nil
			pendingDead[i] = nil
		end
	end
	if #pending > 0 then
		local list = pending
		pending = {}
		for i = 1, #list do
			local o = list[i]
			if spValidUnitID(o[1]) then
				spGiveOrderToUnit(o[1], o[2], o[3], o[4])
			end
		end
	end

	if n % TUNE.tick ~= 0 then
		return
	end
	for unitID, a in pairs(active) do
		local cmdID, _, tag, p1, p2, p3, p4 = spGetUnitCurrentCommand(unitID)
		if cmdID ~= a[1] or tag ~= a[2] then
			active[unitID] = nil
		elseif steps[cmdID](unitID, spGetUnitDefID(unitID), {p1, p2, p3, p4}) then
			active[unitID] = nil
			spGiveOrderToUnit(unitID, CMD_REMOVE, {tag}, 0)
		end
	end
end

--------------------------------------------------------------------------------
-- Units coming and going
--------------------------------------------------------------------------------

local function AddCommands(unitID, unitDefID)
	-- hidden: the player gives these through the engine's own buttons
	if Spring.FindUnitCmdDesc(unitID, CMD_SF_LOAD) or Spring.FindUnitCmdDesc(unitID, CMD_SF_BOARD) then
		return -- already has them (after /luarules reload)
	end
	if transportDefs[unitDefID] then
		Spring.InsertUnitCmdDesc(unitID, {id = CMD_SF_LOAD, type = CMDTYPE.ICON_UNIT_OR_AREA,
			name = "Load", cursor = "Load", action = "sfload", hidden = true})
		Spring.InsertUnitCmdDesc(unitID, {id = CMD_SF_UNLOAD, type = CMDTYPE.ICON_MAP,
			name = "Unload", cursor = "Unload", action = "sfunload", hidden = true})
		spSetUnitRulesParam(unitID, "transport_cargo", "", {allied = true})
	end
	if cargoDefs[unitDefID] then
		Spring.InsertUnitCmdDesc(unitID, {id = CMD_SF_BOARD, type = CMDTYPE.ICON_UNIT,
			name = "Board", cursor = "Load", action = "sfboard", hidden = true})
	end
end

function gadget:UnitCreated(unitID, unitDefID, teamID)
	AddCommands(unitID, unitDefID)
end

function gadget:UnitDestroyed(unitID, unitDefID, teamID)
	active[unitID] = nil
	lastSound[unitID] = nil
	if cargo[unitID] then
		-- its passengers are let go after this; UnitUnloaded looks here
		dying[unitID] = true
		pendingDead[#pendingDead + 1] = unitID
	end
	Forget(unitID)
	cargo[unitID] = nil
end

function gadget:Initialize()
	if gadgetHandler.RegisterCMDID then
		gadgetHandler:RegisterCMDID(CMD_SF_LOAD)
		gadgetHandler:RegisterCMDID(CMD_SF_UNLOAD)
		gadgetHandler:RegisterCMDID(CMD_SF_BOARD)
	end

	GG.transportSlots = {
		tune = TUNE,
		transportDefs = transportDefs,
		cargoDefs = cargoDefs,
	}

	-- after /luarules reload: pick up what exists and what is aboard
	local units = Spring.GetAllUnits()
	for i = 1, #units do
		local unitID = units[i]
		AddCommands(unitID, spGetUnitDefID(unitID))
	end
	quiet = true
	for i = 1, #units do
		local unitID = units[i]
		local transportID = spGetUnitTransporter(unitID)
		if transportID then
			gadget:UnitLoaded(unitID, spGetUnitDefID(unitID), spGetUnitTeam(unitID), transportID, spGetUnitTeam(transportID))
		end
	end
	quiet = false
end
