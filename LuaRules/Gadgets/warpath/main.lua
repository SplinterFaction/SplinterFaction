--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
--
--  file:    LuaRules/Gadgets/warpath/main.lua
--  brief:   WARPATH game mode (lane waves). Off unless the "warpath" mod
--           option is set; when off this gadget removes itself at once.
--
--           Each side has one spawner (Units/warpath). The spawner's build
--           buttons do not build anything: a click pays the unit's metal cost
--           and adds that unit to the side's ROSTER for good. Every wave, each
--           spawner sends one of every unit in its roster down the lane to the
--           enemy spawner. Wave units take no orders from players. A side
--           loses when its spawner dies.
--
--           A builder in the roster walks the lane with the wave like the
--           rest; on the way it reclaims the wrecks it passes, on its own.
--
--           The commander goes where it likes and builds turrets and support
--           structures, but only inside the lane (see lane.lua). A dead
--           commander comes back at its spawner after a delay.
--
--           Everything of this mode is in folders and files named "warpath":
--             LuaRules/Gadgets/warpath/   this gadget, lane.lua, config.lua
--             LuaRules/Gadgets/game_warpath.lua   one-line loader for this file
--             Units/warpath/              the spawners
--             LuaUI/Widgets/gui_warpath.lua (+ LuaUI/Widgets/warpath/)
--           Shared gadgets that step aside for it are marked "-- WARPATH".
--
--           Published for the widget (all public):
--             game:  warpath_active, warpath_state (0 setup, 1 running, 2 over),
--                    warpath_spine_n, warpath_spine_x_<i>, warpath_spine_z_<i>,
--                    warpath_test_def_n, warpath_test_def_<i>,
--                    warpath_wave_frames, warpath_next_wave,
--                    warpath_wave_number
--             team:  warpath_side (0 | 1), warpath_spawner (unitID),
--                    warpath_roster_<unitDefID>, warpath_roster_value,
--                    warpath_alive
--
--  author:  SF
--  license: GNU GPL, v2 or later
--
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

function gadget:GetInfo()
	return {
		name    = "Warpath",
		desc    = "Warpath game mode: rosters, waves and the lane",
		author  = "SF",
		date    = "2026",
		license = "GNU GPL, v2 or later",
		layer   = 20,
		enabled = true,
	}
end

if not gadgetHandler:IsSyncedCode() then
	return false
end

local modOptions = Spring.GetModOptions() or {}
do
	local on = tostring(modOptions.warpath or "0"):lower()
	if not (on == "1" or on == "true" or on == "enabled") then
		return false
	end
end

local DIR  = "LuaRules/Gadgets/warpath/"
local cfg  = VFS.Include(DIR .. "config.lua")
local Lane = VFS.Include(DIR .. "lane.lua")

if tonumber(modOptions.warpath_wave) then cfg.waveSeconds = tonumber(modOptions.warpath_wave) end
if tonumber(modOptions.warpath_income) then cfg.metalPerSecond = tonumber(modOptions.warpath_income) end

--------------------------------------------------------------------------------
-- Locals
--------------------------------------------------------------------------------

local spEcho            = Spring.Echo
local spGetGameFrame    = Spring.GetGameFrame
local spGetGroundHeight = Spring.GetGroundHeight
local spGetUnitPosition = Spring.GetUnitPosition
local spGiveOrder       = Spring.GiveOrderToUnit
local spCreateUnit      = Spring.CreateUnit
local spSetGameParam    = Spring.SetGameRulesParam
local spSetTeamParam    = Spring.SetTeamRulesParam
local spValidUnitID     = Spring.ValidUnitID

local PUBLIC = { public = true }
local CMD_FIGHT, CMD_INSERT, CMD_MOVE_STATE = CMD.FIGHT, CMD.INSERT, CMD.MOVE_STATE
local OPT_SHIFT = CMD.OPT_SHIFT
local floor, sqrt, abs, min, max = math.floor, math.sqrt, math.abs, math.min, math.max

local gaiaTeamID = Spring.GetGaiaTeamID()

local function Log(...) spEcho("[Warpath]", ...) end

--------------------------------------------------------------------------------
-- Unit def tables
--------------------------------------------------------------------------------

local isCommander   = {}   -- unitDefID -> true
local isSpawnerDef  = {}   -- unitDefID -> { [rosterUnitDefID] = true }
local allowedStruct = {}   -- unitDefID -> true: a commander may build it
local isBuilderDef  = {}   -- unitDefID -> true: a mobile builder that is not a commander
                           -- (walks with the wave, but does not decide the route)
local metalCost     = {}   -- unitDefID -> the unit's real cost (bounty, wreck, roster value)
local price         = {}   -- unitDefID -> what a place in the roster costs

for udid, ud in pairs(UnitDefs) do
	local cp = ud.customParams or {}
	price[udid] = ud.metalCost or 0
	-- Gamedata/warpath_defs_post.lua raises a builder's cost and keeps the old one
	metalCost[udid] = tonumber(cp.warpath_real_cost) or price[udid]
	if cp.iscommander then
		isCommander[udid] = true
	elseif not ud.isImmobile and (ud.isBuilder or ud.canReclaim) then
		isBuilderDef[udid] = true
	end
	if cp.warpath_spawner then
		local options = {}
		for _, optID in ipairs(ud.buildOptions or {}) do options[optID] = true end
		isSpawnerDef[udid] = options
	end
	if ud.isImmobile and not cp.warpath_spawner then
		local category = (cp.buildmenucategory or ""):lower()
		if (cfg.allowedCategories[category] or cfg.allowNames[ud.name]) and not cfg.denyNames[ud.name] then
			allowedStruct[udid] = true
		end
	end
end

local function SpawnerNameFor(commanderDefID)
	local name = UnitDefs[commanderDefID].name
	local wanted = "warpath_" .. name:sub(1, 3) .. "spawner"
	if UnitDefNames[wanted] then return wanted end
	for udid in pairs(isSpawnerDef) do return UnitDefs[udid].name end
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

local state        = 0        -- 0 setting up, 1 running, 2 over
local sides        = {}       -- [0], [1] -> side table (see NewSide)
local sideOfTeam   = {}       -- teamID -> side table
local commanders   = {}       -- teamID -> { [unitID] = unitDefID }
local lastComDef   = {}       -- teamID -> unitDefID of the newest commander
local lastComFrame = -1000    -- frame a commander was last created
local respawnAt    = {}       -- teamID -> frame

local lane, spine             -- once the lane exists
local testDefs                -- units whose kinds of movement define the lane

local waveUnits    = {}       -- unitID -> side table
local adoptQueue   = {}       -- units created this frame, given orders next frame
local idleQueue    = {}       -- wave units that ran out of orders
local nextWave     = nil
local waveNumber   = 0
local issuing      = false    -- true while this gadget gives a wave unit orders
local lastMsg      = {}       -- teamID -> frame of the last refusal message

local function NewSide(id, teamID, allyTeamID)
	return {
		id = id, teamID = teamID, allyTeamID = allyTeamID,
		roster = {},        -- unitDefID -> count
		order  = {},        -- unitDefIDs in the order they were first bought
		value  = 0,
		alive  = 0,
		pending = {},       -- unitDefIDs still to appear this wave
		slot   = 0,
		waypoints = {},     -- { {x, y, z, s}, ... } in marching order
	}
end

local function Tell(teamID, text)
	local f = spGetGameFrame()
	if (lastMsg[teamID] or -100) + 30 > f then return end
	lastMsg[teamID] = f
	Spring.SendMessageToTeam(teamID, "Warpath: " .. text)
end

--------------------------------------------------------------------------------
-- Reclaim
--------------------------------------------------------------------------------

-- What a feature is worth in this mode: a wreck holds a set share of its
-- unit's cost, and (unless the config says otherwise) nothing else holds metal.
local wreckMetal = {}    -- featureDefID -> metal, for wrecks
for fdid, fd in pairs(FeatureDefs) do
	if fd.customParams and fd.customParams.wreck then
		local unit = UnitDefNames[(fd.name or ""):gsub("_dead$", "")]
		local real = unit and (tonumber(unit.customParams.warpath_real_cost) or unit.metalCost or 0)
		wreckMetal[fdid] = unit and floor(real * cfg.wreckFraction)
				or floor((fd.metal or 0) * cfg.wreckFraction)
	end
end

local function SetFeatureWorth(featureID)
	local fdid = Spring.GetFeatureDefID(featureID)
	local metal = wreckMetal[fdid]
	if not metal then
		if cfg.mapFeatureMetal then return end
		metal = 0
	end
	local have, _, energy = Spring.GetFeatureResources(featureID)
	if have == metal then return end
	if wreckMetal[fdid] then
		Spring.SetFeatureResources(featureID, metal, energy or 0, max(1, metal * 0.25))
	else
		Spring.SetFeatureResources(featureID, metal, energy or 0)
	end
end

function gadget:FeatureCreated(featureID)
	SetFeatureWorth(featureID)
end

--------------------------------------------------------------------------------
-- Setup: sides, route, spawners, lane
--------------------------------------------------------------------------------

local function AnyCommander(teamID)
	for unitID in pairs(commanders[teamID] or {}) do
		if spValidUnitID(unitID) then return unitID end
	end
end

-- One team with a commander per ally team; the first two ally teams play.
local function FindSides()
	local found = {}
	for _, allyTeamID in ipairs(Spring.GetAllyTeamList()) do
		for _, teamID in ipairs(Spring.GetTeamList(allyTeamID)) do
			if teamID ~= gaiaTeamID and AnyCommander(teamID) then
				found[#found + 1] = { teamID = teamID, allyTeamID = allyTeamID }
				break
			end
		end
	end
	return found
end

-- One roster unit for each kind of movement in the rosters of the two sides
-- playing. The lane must be passable for all of them (the biggest of each
-- kind, as the hardest to fit).
local function PickTestDefs()
	local byMove = {}
	for i = 0, 1 do
		local spawnerDef = UnitDefNames[SpawnerNameFor(lastComDef[sides[i].teamID])]
		for udid in pairs(isSpawnerDef[spawnerDef.id]) do
			local ud = UnitDefs[udid]
			if ud.moveDef and ud.moveDef.name and not ud.canFly and not isBuilderDef[udid] then
				local name = ud.moveDef.name
				local have = byMove[name]
				if not have or (ud.xsize or 0) > (UnitDefs[have].xsize or 0) then
					byMove[name] = udid
				end
			end
		end
	end
	local list = {}
	for _, udid in pairs(byMove) do list[#list + 1] = udid end
	table.sort(list)
	return list
end

local function StartRoute()
	local found = FindSides()
	if #found < 2 then return false end
	if #found > 2 then
		Log("this prototype is 1v1: only the first two ally teams take part")
	end
	for i = 0, 1 do
		local f = found[i + 1]
		local side = NewSide(i, f.teamID, f.allyTeamID)
		local x, _, z = spGetUnitPosition(AnyCommander(f.teamID))
		side.baseX = 16 * floor((x + 8) / 16)
		side.baseZ = 16 * floor((z + 8) / 16)
		sides[i] = side
		sideOfTeam[f.teamID] = side
	end

	testDefs = PickTestDefs()
	return true
end

-- The way the waves walk, from one base to the other.
local function FindRoute()
	local a, b = sides[0], sides[1]
	local points = Lane.FindRoute(a.baseX, a.baseZ, b.baseX, b.baseZ, testDefs, cfg.routeCell)
	if not points then
		-- leave out the kinds of unit that cannot cross this map at all
		local kept, lost = {}, {}
		for _, udid in ipairs(testDefs) do
			if Lane.FindRoute(a.baseX, a.baseZ, b.baseX, b.baseZ, { udid }, cfg.routeCell) then
				kept[#kept + 1] = udid
			else
				lost[#lost + 1] = UnitDefs[udid].humanName
			end
		end
		if #kept > 0 and #lost > 0 then
			points = Lane.FindRoute(a.baseX, a.baseZ, b.baseX, b.baseZ, kept, cfg.routeCell)
		end
		if points then
			testDefs = kept
			Log("no way by land for units that move like: " .. table.concat(lost, ", ") .. "; the route ignores them")
			Spring.SendMessage("Warpath: on this map units that move like " .. table.concat(lost, ", ") .. " cannot cross by land. The lane is laid out for the others.")
		end
	end
	if not points then
		Log("no way by land between the two bases: the lane is a straight line")
		Spring.SendMessage("Warpath: on this map some units of these two sides cannot cross by land from one base to the other. The lane is a straight line and some units may not get through.")
		return { { a.baseX, a.baseZ }, { b.baseX, b.baseZ } }
	end
	-- round off the corners of the grid route
	local rough = Lane.Resample(points, cfg.spineStep)
	return Lane.Smooth(rough, cfg.routeSmooth, 2)
end

local function FacingTowards(dx, dz)
	if abs(dx) > abs(dz) then return (dx > 0) and 1 or 3 end
	return (dz > 0) and 0 or 2
end

-- Where a side's waves appear, and the direction they march in.
local function ExitOf(side)
	local s = (side.id == 0) and cfg.exitDist or (spine.length - cfg.exitDist)
	local i = Lane.IndexAt(spine, max(0, min(spine.length, s)))
	local j = max(1, min(spine.n, i + ((side.id == 0) and 1 or -1)))
	local dx, dz = spine.x[j] - spine.x[i], spine.z[j] - spine.z[i]
	local len = sqrt(dx * dx + dz * dz)
	if len < 1 then dx, dz, len = 1, 0, 1 end
	return spine.x[i], spine.z[i], dx / len, dz / len
end

local function BuildWaypoints(side)
	local enemy = sides[1 - side.id]
	local wps = {}
	local L = spine.length
	local from, to = cfg.exitDist + cfg.waypointSpacing, L - cfg.exitDist
	local s = from
	while s < to do
		local at = (side.id == 0) and s or (L - s)
		local i = Lane.IndexAt(spine, at)
		local x, z = spine.x[i], spine.z[i]
		wps[#wps + 1] = { x, spGetGroundHeight(x, z), z, at }
		s = s + cfg.waypointSpacing
	end
	wps[#wps + 1] = { enemy.baseX, spGetGroundHeight(enemy.baseX, enemy.baseZ), enemy.baseZ,
		(side.id == 0) and L or 0 }
	side.waypoints = wps
end


local function FinishSetup(points)
	-- whole numbers, so the widget rebuilds exactly this spine from the
	-- published points
	local even, whole = Lane.Resample(points, cfg.spineStep), {}
	for i = 1, even.n do
		whole[i] = { floor(even.x[i] + 0.5), floor(even.z[i] + 0.5) }
	end
	spine = Lane.FromPoints(whole)

	for i = 0, 1 do
		local side = sides[i]
		local teamID = side.teamID
		local ex, ez, dx, dz = ExitOf(side)

		local comID = AnyCommander(teamID)
		local name = SpawnerNameFor(lastComDef[teamID])
		local y = spGetGroundHeight(side.baseX, side.baseZ)
		side.spawner = spCreateUnit(name, side.baseX, y, side.baseZ, FacingTowards(dx, dz), teamID)
		if not side.spawner then
			Log("could not create the spawner for team " .. teamID)
		end
		-- the commander was standing where the spawner now is
		if comID then
			local cx, cz = ex - dz * 140, ez + dx * 140
			Spring.SetUnitPosition(comID, cx, cz)
		end

		BuildWaypoints(side)
		Spring.SetTeamResource(teamID, "ms", cfg.storage)
		Spring.SetTeamResource(teamID, "es", cfg.storage)
		spSetTeamParam(teamID, "warpath_side", i, PUBLIC)
		spSetTeamParam(teamID, "warpath_spawner", side.spawner or -1, PUBLIC)
		spSetTeamParam(teamID, "warpath_roster_value", 0, PUBLIC)
		spSetTeamParam(teamID, "warpath_alive", 0, PUBLIC)
	end

	-- here and not at load: the game sets up the map's features in its first frames
	for _, featureID in ipairs(Spring.GetAllFeatures()) do
		SetFeatureWorth(featureID)
	end

	-- after the spawners: a building levels the ground it stands on
	lane = Lane.Build(spine, cfg, testDefs)
	Log(("lane ready: %d elmos long, %d cells of %d in the open band"):format(floor(spine.length), lane.count, lane.band or 0))
	if lane.dropped then
		local names = {}
		for i, udid in ipairs(lane.dropped) do names[i] = UnitDefs[udid].name end
		Log(("the lane was only %d cells: %s; left out of the ground test: %s"):format(lane.narrow,
			lane.open and "now the whole band around the route" or "rebuilt", table.concat(names, " ")))
		Spring.SendMessage("Warpath: some units can hardly move on this map, so the lane ignores them. They may get stuck on the way.")
	end

	for i = 1, spine.n do
		spSetGameParam("warpath_spine_x_" .. i, spine.x[i])
		spSetGameParam("warpath_spine_z_" .. i, spine.z[i])
	end
	spSetGameParam("warpath_spine_n", spine.n)
	for i = 1, #testDefs do
		spSetGameParam("warpath_test_def_" .. i, testDefs[i])
	end
	spSetGameParam("warpath_test_def_n", #testDefs)

	local frame = spGetGameFrame()
	nextWave = frame + cfg.firstWaveSeconds * 30
	spSetGameParam("warpath_wave_frames", cfg.waveSeconds * 30)
	spSetGameParam("warpath_next_wave", nextWave)
	spSetGameParam("warpath_wave_number", 0)
	state = 1
	spSetGameParam("warpath_state", 1)
end

--------------------------------------------------------------------------------
-- Roster
--------------------------------------------------------------------------------

local function PublishRoster(side, udid)
	spSetTeamParam(side.teamID, "warpath_roster_" .. udid, side.roster[udid] or 0, PUBLIC)
	spSetTeamParam(side.teamID, "warpath_roster_value", side.value, PUBLIC)
end

local function TechAllows(udid, teamID)
	if GG.TechCheckCommand then
		return GG.TechCheckCommand(-udid, teamID) and true or false
	end
	return true
end

-- Adds up to `count` of a unit to the roster, as many as the team can pay for.
local function Buy(side, udid, count)
	local teamID = side.teamID
	if not TechAllows(udid, teamID) then
		Tell(teamID, UnitDefs[udid].humanName .. " needs a higher tech level")
		return 0
	end
	local cost, bought = price[udid], 0
	for _ = 1, count do
		if not Spring.UseTeamResource(teamID, "metal", cost) then break end
		bought = bought + 1
	end
	if bought == 0 then
		Tell(teamID, ("not enough metal for %s (%d)"):format(UnitDefs[udid].humanName, cost))
		return 0
	end
	if not side.roster[udid] then side.order[#side.order + 1] = udid end
	side.roster[udid] = (side.roster[udid] or 0) + bought
	side.value = side.value + bought * metalCost[udid]
	PublishRoster(side, udid)
	return bought
end

-- Takes up to `count` of a unit out of the roster for part of its price.
local function Sell(side, udid, count)
	local have = side.roster[udid] or 0
	local n = min(have, count)
	if n <= 0 then return end
	side.roster[udid] = have - n
	side.value = side.value - n * metalCost[udid]
	Spring.AddTeamResource(side.teamID, "metal", n * price[udid] * cfg.refundFraction)
	PublishRoster(side, udid)
end

local function IsAITeam(teamID)
	local _, _, _, isAI = Spring.GetTeamInfo(teamID, false)
	if isAI then return true end
	local luaAI = Spring.GetTeamLuaAI(teamID)
	return luaAI ~= nil and luaAI ~= ""
end

-- Test aid: an AI team spends what it has on units it is allowed to buy.
local function AutoBuy(side)
	local options = side.spawner and isSpawnerDef[Spring.GetUnitDefID(side.spawner) or -1]
	if not options then return end
	local list = {}
	for udid in pairs(options) do
		if not isBuilderDef[udid] and TechAllows(udid, side.teamID) then list[#list + 1] = udid end
	end
	if #list == 0 then return end
	table.sort(list)
	for _ = 1, 8 do
		local metal = Spring.GetTeamResources(side.teamID, "metal")
		local affordable = {}
		for i = 1, #list do
			if price[list[i]] <= metal then affordable[#affordable + 1] = list[i] end
		end
		if #affordable == 0 then return end
		Buy(side, affordable[math.random(1, #affordable)], 1)
	end
end

--------------------------------------------------------------------------------
-- Waves
--------------------------------------------------------------------------------

-- Fight orders from wherever the unit is to the enemy spawner.
local function March(unitID, side)
	local x, _, z = spGetUnitPosition(unitID)
	if not x then return end
	local i = Lane.NearestIndex(spine, x, z)
	local here = spine.s[i]
	local forward = (side.id == 0) and 1 or -1
	local first = true
	issuing = true
	spGiveOrder(unitID, CMD_MOVE_STATE, { 1 }, 0)
	local wps = side.waypoints
	for k = 1, #wps do
		local wp = wps[k]
		if k == #wps or (wp[4] - here) * forward > 120 then
			spGiveOrder(unitID, CMD_FIGHT, { wp[1], wp[2], wp[3] }, first and 0 or OPT_SHIFT)
			first = false
		end
	end
	issuing = false
end

local function StartWave(frame)
	waveNumber = waveNumber + 1
	for i = 0, 1 do
		local side = sides[i]
		if side.spawner then
			if cfg.aiAutoBuy and IsAITeam(side.teamID) then AutoBuy(side) end
			if side.alive >= cfg.fieldCap then
				Tell(side.teamID, "too many units in the field: this wave is held back")
			else
				local pending = side.pending
				for _, udid in ipairs(side.order) do
					for _ = 1, side.roster[udid] or 0 do
						pending[#pending + 1] = udid
					end
				end
				side.slot = 0
			end
		end
	end
	nextWave = frame + cfg.waveSeconds * 30
	spSetGameParam("warpath_next_wave", nextWave)
	spSetGameParam("warpath_wave_number", waveNumber)
	if cfg.logWaves then
		for i = 0, 1 do
			local side = sides[i]
			local hp = side.spawner and Spring.GetUnitHealth(side.spawner) or 0
			Log(("wave %d  side %d: sending %d, alive %d, roster value %d, spawner hp %d"):format(
				waveNumber, i, #side.pending, side.alive, side.value, hp))
		end
	end
end

local function SpawnPending(side)
	local pending = side.pending
	if #pending == 0 then return end
	local ex, ez, dx, dz = ExitOf(side)
	local facing = FacingTowards(dx, dz)
	for _ = 1, cfg.spawnPerFrame do
		local udid = table.remove(pending)
		if not udid then break end
		if side.alive >= cfg.fieldCap then
			side.pending = {}
			break
		end
		local slot = side.slot
		side.slot = slot + 1
		local col, row = (slot % 5) - 2, floor(slot / 5) % 4
		local x = ex - dz * col * 64 - dx * row * 64
		local z = ez + dx * col * 64 - dz * row * 64
		x = max(32, min(Game.mapSizeX - 32, x))
		z = max(32, min(Game.mapSizeZ - 32, z))
		-- UnitCreated adopts it as a wave unit
		spCreateUnit(udid, x, spGetGroundHeight(x, z), z, facing, side.teamID)
	end
end

--------------------------------------------------------------------------------
-- Commanders
--------------------------------------------------------------------------------

local function RespawnCommander(side)
	local teamID = side.teamID
	if AnyCommander(teamID) or not side.spawner or not lastComDef[teamID] then return end
	local ex, ez, dx, dz = ExitOf(side)
	local x, z = ex - dz * 140, ez + dx * 140
	spCreateUnit(lastComDef[teamID], x, spGetGroundHeight(x, z), z, FacingTowards(dx, dz), teamID)
	Tell(teamID, "your commander is back")
end

--------------------------------------------------------------------------------
-- End of the game
--------------------------------------------------------------------------------

local function SpawnerLost(side)
	if state ~= 1 then return end
	state = 2
	spSetGameParam("warpath_state", 2)
	side.spawner = nil
	spSetTeamParam(side.teamID, "warpath_spawner", -1, PUBLIC)
	local winner = sides[1 - side.id]
	Log(("team %d lost its spawner: ally team %d wins"):format(side.teamID, winner.allyTeamID))
	for _, teamID in ipairs(Spring.GetTeamList(side.allyTeamID)) do
		local _, _, isDead = Spring.GetTeamInfo(teamID, false)
		if not isDead then Spring.KillTeam(teamID) end
	end
	Spring.GameOver({ winner.allyTeamID })
end

--------------------------------------------------------------------------------
-- Build rules
--------------------------------------------------------------------------------

-- May this team's builder put unitDefID at x, z?  returns ok, reason text
local function BuildAllowed(teamID, unitDefID, x, z, facing)
	local side = sideOfTeam[teamID]
	if not side then return true end
	if not allowedStruct[unitDefID] then
		return false, UnitDefs[unitDefID].humanName .. " is not available in Warpath"
	end
	if not lane then
		return false, "the lane is not ready yet"
	end
	if not x then return true end
	local ud = UnitDefs[unitDefID]
	local halfX, halfZ = ud.xsize * 4, ud.zsize * 4
	if facing == 1 or facing == 3 then halfX, halfZ = halfZ, halfX end
	local ok, reason = Lane.CanBuild(lane, x, z, halfX, halfZ, side.id)
	if ok then return true end
	return false, Lane.reasonText[reason]
end

function gadget:AllowCommand(unitID, unitDefID, teamID, cmdID, cmdParams, cmdOpts, cmdTag, playerID, fromSynced, fromLua)
	if waveUnits[unitID] then
		return issuing
	end

	if cmdID == CMD_INSERT and cmdParams[2] then
		-- look at the order being inserted
		local inner = {}
		for i = 4, #cmdParams do inner[#inner + 1] = cmdParams[i] end
		cmdID, cmdParams = cmdParams[2], inner
	end
	if cmdID >= 0 then return true end
	local buildDefID = -cmdID

	-- a spawner's build buttons change the roster
	local options = isSpawnerDef[unitDefID]
	if options then
		local side = sideOfTeam[teamID]
		if side and options[buildDefID] and state == 1 then
			local count = 1
			if cmdOpts.shift then count = count * 5 end
			if cmdOpts.ctrl then count = count * 20 end
			if cmdOpts.right then
				Sell(side, buildDefID, count)
			else
				Buy(side, buildDefID, count)
			end
		end
		return false
	end

	-- everything else that builds: commanders
	if sideOfTeam[teamID] or state == 0 then
		local ok, reason = BuildAllowed(teamID, buildDefID, cmdParams[1], cmdParams[3], cmdParams[4])
		if state == 0 and not sideOfTeam[teamID] then
			ok, reason = false, "the lane is not ready yet"
		end
		if not ok then
			Tell(teamID, reason)
			return false
		end
	end
	return true
end

function gadget:AllowUnitCreation(unitDefID, builderID, builderTeam, x, y, z, facing)
	if not builderID or not sideOfTeam[builderTeam] then return true end
	local ok, reason = BuildAllowed(builderTeam, unitDefID, x, z, facing)
	if not ok then
		Tell(builderTeam, reason)
		return false, true
	end
	return true, true
end

function gadget:AllowUnitTransfer(unitID, unitDefID, oldTeam, newTeam, capture)
	return not (waveUnits[unitID] or isSpawnerDef[unitDefID])
end

--------------------------------------------------------------------------------
-- Unit events
--------------------------------------------------------------------------------

function gadget:UnitCreated(unitID, unitDefID, teamID)
	if teamID == gaiaTeamID then return end
	if isCommander[unitDefID] then
		commanders[teamID] = commanders[teamID] or {}
		commanders[teamID][unitID] = unitDefID
		lastComDef[teamID] = unitDefID
		lastComFrame = spGetGameFrame()
		return
	end
	local side = sideOfTeam[teamID]
	-- in this mode every other mobile unit of a side is a wave unit
	if side and state == 1 and not UnitDefs[unitDefID].isImmobile then
		waveUnits[unitID] = side
		side.alive = side.alive + 1
		spSetTeamParam(teamID, "warpath_alive", side.alive, PUBLIC)
		Spring.SetUnitNoSelect(unitID, true)
		adoptQueue[#adoptQueue + 1] = unitID
	end
end

function gadget:UnitDestroyed(unitID, unitDefID, teamID, attackerID, attackerDefID, attackerTeam)
	local side = waveUnits[unitID]
	if side then
		waveUnits[unitID] = nil
		side.alive = max(0, side.alive - 1)
		spSetTeamParam(side.teamID, "warpath_alive", side.alive, PUBLIC)
	end

	if attackerTeam and attackerTeam ~= teamID and sideOfTeam[attackerTeam]
			and not Spring.AreTeamsAllied(attackerTeam, teamID) then
		local bounty = metalCost[unitDefID] * cfg.bountyFraction
		if bounty > 0 then Spring.AddTeamResource(attackerTeam, "metal", bounty) end
	end

	if isCommander[unitDefID] and commanders[teamID] then
		commanders[teamID][unitID] = nil
		if sideOfTeam[teamID] and state == 1 then
			respawnAt[teamID] = spGetGameFrame() + cfg.respawnSeconds * 30
		end
	end

	local owner = sideOfTeam[teamID]
	if owner and owner.spawner == unitID then
		SpawnerLost(owner)
	end
end

function gadget:UnitIdle(unitID, unitDefID, teamID)
	if waveUnits[unitID] then
		idleQueue[unitID] = true
	end
end

--------------------------------------------------------------------------------
-- Frame
--------------------------------------------------------------------------------

function gadget:GameFrame(frame)
	if state == 0 then
		-- wait until the start units have been standing for a moment
		if frame - lastComFrame >= 15 and StartRoute() then
			FinishSetup(FindRoute())
		end
		return
	end
	if state ~= 1 then return end

	if #adoptQueue > 0 then
		for i = 1, #adoptQueue do
			local unitID = adoptQueue[i]
			local side = waveUnits[unitID]
			if side then March(unitID, side) end
		end
		adoptQueue = {}
	end

	-- Energy is kept full: it is not part of this mode's economy, and a
	-- builder in a wave only stops for wrecks (metal) while energy is full;
	-- otherwise it would reclaim every tree along the lane for its energy.
	Spring.SetTeamResource(sides[0].teamID, "e", cfg.storage)
	Spring.SetTeamResource(sides[1].teamID, "e", cfg.storage)

	if frame >= nextWave then StartWave(frame) end
	SpawnPending(sides[0])
	SpawnPending(sides[1])

	if frame % 30 == 7 then
		for i = 0, 1 do
			local teamID = sides[i].teamID
			Spring.AddTeamResource(teamID, "metal", cfg.metalPerSecond)
		end
		for unitID in pairs(idleQueue) do
			local side = waveUnits[unitID]
			if side then March(unitID, side) end
		end
		idleQueue = {}
		for teamID, at in pairs(respawnAt) do
			if frame >= at then
				respawnAt[teamID] = nil
				RespawnCommander(sideOfTeam[teamID])
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

function gadget:Initialize()
	GG.Warpath = { active = true }
	spSetGameParam("warpath_active", 1)
	spSetGameParam("warpath_state", 0)
	if not next(isSpawnerDef) then
		Log("no spawner unit defs found (Units/warpath): the mode cannot run")
		gadgetHandler:RemoveGadget(self)
		return
	end
	-- the supply gadget stands down in this mode; widgets still read its values
	for _, teamID in ipairs(Spring.GetTeamList()) do
		spSetTeamParam(teamID, "supplyUsed", 0, { private = true })
		spSetTeamParam(teamID, "supplyMax", 0, { private = true })
	end
	for _, unitID in ipairs(Spring.GetAllUnits()) do
		gadget:UnitCreated(unitID, Spring.GetUnitDefID(unitID), Spring.GetUnitTeam(unitID))
	end
	Log("mode on")
end
