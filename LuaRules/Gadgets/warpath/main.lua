--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
--
--  file:    LuaRules/Gadgets/warpath/main.lua
--  brief:   WARPATH game mode (lane waves). Off unless the "warpath" mod
--           option is set; when off this gadget removes itself at once.
--
--           Every player (team) with a commander is a SIDE and has one
--           spawner (Units/warpath). The spawner's build buttons do not build
--           anything: a click pays the unit's metal cost and adds that unit to
--           the side's ROSTER for good. Every wave, each spawner sends one of
--           every unit in its roster down a lane to the spawner of the side's
--           OPPONENT, an enemy side picked for it. Wave units take no orders
--           from players. A side is out when its spawner dies; whoever was
--           marching on it is given the next opponent and a new lane. The
--           last ally team with a spawner wins.
--
--           Any number of sides per ally team, even or not (3v2): opponents
--           are paired off nearest first, and a side left over marches on
--           the nearest enemy. No side is marched on along two lanes: a
--           second attacker joins the lane of the ally already marching on
--           that opponent, and its waves appear where that ally's do.
--           Every ally team draws the same income from the mode, shared
--           among the sides it has left.
--
--           Teams run by an AI play through ai.lua.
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
--                    warpath_wave_frames, warpath_next_wave, warpath_wave_number,
--                    warpath_lane_n, and for lane <k> = 1 .. n:
--                      warpath_lane_<k>_a, _b    teamIDs at its two ends
--                      warpath_lane_<k>_on       1 while a side marches along it
--                      warpath_lane_<k>_n, _x_<i>, _z_<i>     its spine, a to b
--                      warpath_lane_<k>_td_n, _td_<i>         its ground test units
--             team:  warpath_side (1 for a side), warpath_spawner (unitID),
--                    warpath_out (1 once its spawner is lost),
--                    warpath_target (teamID of its opponent, -1 none),
--                    warpath_lane (<k> of the lane it marches along, 0 none),
--                    warpath_lane_end (0 | 1: the end of that lane its waves start from),
--                    warpath_income (metal a second from the mode),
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
local sides        = {}       -- array of side tables (see NewSide), one per playing team
local sideOfTeam   = {}       -- teamID -> side table
local commanders   = {}       -- teamID -> { [unitID] = unitDefID }
local lastComDef   = {}       -- teamID -> unitDefID of the newest commander
local lastComFrame = -1000    -- frame a commander was last created
local respawnAt    = {}       -- teamID -> frame

local lanes        = {}       -- array of lane records (see GetLane)
local laneOfPair   = {}       -- a.id * 256 + b.id (a.id < b.id) -> lane record
local testDefs                -- units whose kinds of movement define the lanes
local outQueue     = {}       -- sides that lost their spawner, dealt with next frame
local AI                      -- ai.lua, once set up

local waveUnits    = {}       -- unitID -> side table
local adoptQueue   = {}       -- units created this frame, given orders next frame
local idleQueue    = {}       -- wave units that ran out of orders
local waveFile     = {}       -- [unitID] = its file: elmos to the side of the route (see Shifted)
local spawnFile                -- the file of the wave unit being created right now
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
		out    = false,     -- true once its spawner is lost
		target = nil,       -- the side it marches on
		lane   = nil,       -- lane record it marches along
		fwd    = true,      -- true: from the lane's a end to its b end
		lead   = nil,       -- the side whose lane it marches along: itself, or an
		                    -- ally already marching on the same opponent
		rank   = 0,         -- 0 for a lead, 1, 2, ... for those that joined it
		income = 0,         -- metal per second from the mode
		deaths = 0,         -- how often its commander has died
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

-- Every team with a commander plays.
local function FindSides()
	local found, allies = {}, 0
	for _, allyTeamID in ipairs(Spring.GetAllyTeamList()) do
		local any = false
		for _, teamID in ipairs(Spring.GetTeamList(allyTeamID)) do
			if teamID ~= gaiaTeamID and AnyCommander(teamID) then
				found[#found + 1] = { teamID = teamID, allyTeamID = allyTeamID }
				any = true
			end
		end
		if any then allies = allies + 1 end
	end
	return found, allies
end

local function TeamName(teamID)
	local _, leader, _, isAI = Spring.GetTeamInfo(teamID, false)
	if isAI then
		local _, name = Spring.GetAIInfo(teamID)
		return (name or "AI") .. " (team " .. teamID .. ")"
	end
	local name = leader and Spring.GetPlayerInfo(leader, false)
	return name or ("team " .. teamID)
end

-- One roster unit for each kind of movement in the rosters of the sides
-- playing. A lane must be passable for all of them (the biggest of each
-- kind, as the hardest to fit).
local function PickTestDefs()
	local byMove = {}
	for _, side in ipairs(sides) do
		local spawnerDef = UnitDefNames[SpawnerNameFor(lastComDef[side.teamID])]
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

local function StartSides()
	local found, allies = FindSides()
	if allies < 2 then return false end
	for i, f in ipairs(found) do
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

-- The way waves walk between two bases: points, and the test units it holds for.
local function FindRoute(a, b)
	local defs = testDefs
	local points = Lane.FindRoute(a.baseX, a.baseZ, b.baseX, b.baseZ, defs, cfg.routeCell)
	if not points then
		-- leave out the kinds of unit that cannot cross this map at all
		local kept, lost = {}, {}
		for _, udid in ipairs(defs) do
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
			defs = kept
			Log("no way by land for units that move like: " .. table.concat(lost, ", ") .. "; the route ignores them")
			Spring.SendMessage("Warpath: on this map units that move like " .. table.concat(lost, ", ") .. " cannot cross by land. The lane is laid out for the others.")
		end
	end
	if not points then
		Log("no way by land between two bases: the lane is a straight line")
		Spring.SendMessage("Warpath: on this map there is no way by land from one base to another. That lane is a straight line and some units may not get through.")
		return { { a.baseX, a.baseZ }, { b.baseX, b.baseZ } }, defs
	end
	-- round off the corners of the grid route
	local rough = Lane.Resample(points, cfg.spineStep)
	return Lane.Smooth(rough, cfg.routeSmooth, 2), defs
end

-- The lane between two sides, made the first time it is asked for:
--   { id, a = side, b = side (a.id < b.id), spine (from a to b), mask (what
--     lane.lua calls a lane), testDefs, on }
local function GetLane(s1, s2)
	local a, b = s1, s2
	if a.id > b.id then a, b = b, a end
	local key = a.id * 256 + b.id
	local rec = laneOfPair[key]
	if rec then return rec end

	local points, defs = FindRoute(a, b)
	-- whole numbers, so the widget rebuilds exactly this spine from the
	-- published points
	local even, whole = Lane.Resample(points, cfg.spineStep), {}
	for i = 1, even.n do
		whole[i] = { floor(even.x[i] + 0.5), floor(even.z[i] + 0.5) }
	end
	local spine = Lane.FromPoints(whole)
	local mask = Lane.Build(spine, cfg, defs)

	rec = { id = #lanes + 1, a = a, b = b, spine = spine, mask = mask, testDefs = defs, on = false }
	lanes[rec.id] = rec
	laneOfPair[key] = rec

	Log(("lane %d (team %d to team %d): %d elmos long, %d cells of %d in the open band"):format(
		rec.id, a.teamID, b.teamID, floor(spine.length), mask.count, mask.band or 0))
	if mask.dropped then
		local names = {}
		for i, udid in ipairs(mask.dropped) do names[i] = UnitDefs[udid].name end
		Log(("the lane was only %d cells: %s; left out of the ground test: %s"):format(mask.narrow,
			mask.open and "now the whole band around the route" or "rebuilt", table.concat(names, " ")))
		Spring.SendMessage("Warpath: some units can hardly move on this map, so the lane ignores them. They may get stuck on the way.")
	end

	local pre = "warpath_lane_" .. rec.id
	for i = 1, spine.n do
		spSetGameParam(pre .. "_x_" .. i, spine.x[i])
		spSetGameParam(pre .. "_z_" .. i, spine.z[i])
	end
	for i = 1, #defs do
		spSetGameParam(pre .. "_td_" .. i, defs[i])
	end
	spSetGameParam(pre .. "_td_n", #defs)
	spSetGameParam(pre .. "_a", a.teamID)
	spSetGameParam(pre .. "_b", b.teamID)
	spSetGameParam(pre .. "_on", 0)
	spSetGameParam(pre .. "_n", spine.n)
	spSetGameParam("warpath_lane_n", #lanes)
	return rec
end

local function FacingTowards(dx, dz)
	if abs(dx) > abs(dz) then return (dx > 0) and 1 or 3 end
	return (dz > 0) and 0 or 2
end

-- Where a side's waves appear, and the direction they march in.
local function ExitOf(side)
	local rec = side.lane
	if not rec then return side.baseX, side.baseZ, 1, 0 end
	local spine = rec.spine
	local s = side.fwd and cfg.exitDist or (spine.length - cfg.exitDist)
	local i = Lane.IndexAt(spine, max(0, min(spine.length, s)))
	local j = max(1, min(spine.n, i + (side.fwd and 1 or -1)))
	local dx, dz = spine.x[j] - spine.x[i], spine.z[j] - spine.z[i]
	local len = sqrt(dx * dx + dz * dz)
	if len < 1 then dx, dz, len = 1, 0, 1 end
	return spine.x[i], spine.z[i], dx / len, dz / len
end

local function BuildWaypoints(side)
	local enemy, spine = side.target, side.lane.spine
	local wps = {}
	local L = spine.length
	local from, to = cfg.exitDist + cfg.waypointSpacing, L - cfg.exitDist
	local s = from
	while s < to do
		local at = side.fwd and s or (L - s)
		local i = Lane.IndexAt(spine, at)
		local x, z = spine.x[i], spine.z[i]
		wps[#wps + 1] = { x, spGetGroundHeight(x, z), z, at, i }
		s = s + cfg.waypointSpacing
	end
	wps[#wps + 1] = { enemy.baseX, spGetGroundHeight(enemy.baseX, enemy.baseZ), enemy.baseZ,
		side.fwd and L or 0 }
	side.waypoints = wps
	side.fileWaypoints = {}
end

-- The point `off` elmos to the side of the route at spine point i (positive:
-- to the right of the direction the spine runs in). Where the lane is too
-- narrow for that the point moves in towards the route.
local function Shifted(rec, i, off)
	local spine = rec.spine
	local sx, sz = spine.x[i], spine.z[i]
	if off == 0 then return sx, sz end
	local a, b = max(1, i - 1), min(spine.n, i + 1)
	local dx, dz = spine.x[b] - spine.x[a], spine.z[b] - spine.z[a]
	local len = sqrt(dx * dx + dz * dz)
	if len < 1 then return sx, sz end
	local px, pz = -dz / len, dx / len
	for _ = 1, 5 do
		local x, z = sx + px * off, sz + pz * off
		if x > 32 and z > 32 and x < Game.mapSizeX - 32 and z < Game.mapSizeZ - 32
				and Lane.Query(rec.mask, x, z) then
			return x, z
		end
		off = off * 0.7
	end
	return sx, sz
end

-- A side's waypoints for one file. The last one, the enemy spawner, is the
-- same for every file.
local function FileWaypoints(side, off)
	if off == 0 then return side.waypoints end
	local wps = side.fileWaypoints[off]
	if wps then return wps end
	wps = {}
	local base = side.waypoints
	for k = 1, #base do
		local wp = base[k]
		if wp[5] then
			local x, z = Shifted(side.lane, wp[5], off)
			wps[k] = { x, spGetGroundHeight(x, z), z, wp[4] }
		else
			wps[k] = wp
		end
	end
	side.fileWaypoints[off] = wps
	return wps
end

--------------------------------------------------------------------------------
-- Opponents
--------------------------------------------------------------------------------

-- Gives an opponent to every side that has none (or whose opponent is out).
-- Pairs are taken nearest first, and a side first looks for an enemy that
-- none of its allies is marching on yet; a side left without one takes the
-- nearest enemy all the same. Returns the sides whose opponent changed.
local function AssignTargets()
	local need = {}
	for _, side in ipairs(sides) do
		if not side.out and (not side.target or side.target.out) then
			side.target = nil
			need[#need + 1] = side
		end
	end
	if #need == 0 then return need end

	local list = {}
	for _, side in ipairs(need) do
		for _, enemy in ipairs(sides) do
			if not enemy.out and enemy.allyTeamID ~= side.allyTeamID then
				local dx, dz = side.baseX - enemy.baseX, side.baseZ - enemy.baseZ
				list[#list + 1] = { side, enemy, dx * dx + dz * dz }
			end
		end
	end
	table.sort(list, function(p, q)
		if p[3] ~= q[3] then return p[3] < q[3] end
		if p[1].id ~= q[1].id then return p[1].id < q[1].id end
		return p[2].id < q[2].id
	end)

	local function MarchedOnBy(enemy, allyTeamID)
		for _, other in ipairs(sides) do
			if not other.out and other.allyTeamID == allyTeamID and other.target == enemy then return true end
		end
		return false
	end
	for i = 1, #list do
		local side, enemy = list[i][1], list[i][2]
		if not side.target and not MarchedOnBy(enemy, side.allyTeamID) then side.target = enemy end
	end
	for i = 1, #list do
		local side, enemy = list[i][1], list[i][2]
		if not side.target then side.target = enemy end
	end

	local changed = {}
	for _, side in ipairs(need) do
		if side.target then changed[#changed + 1] = side end
	end
	return changed
end

local function PublishLaneFlags()
	for _, rec in ipairs(lanes) do
		local on = false
		for _, side in ipairs(sides) do
			if not side.out and side.lane == rec then on = true end
		end
		if on ~= rec.on then
			rec.on = on
			spSetGameParam("warpath_lane_" .. rec.id .. "_on", on and 1 or 0)
		end
	end
end

local March   -- defined with the waves

-- Points a side at its opponent: lane, waypoints, and its units in the field.
-- The lane is the one between its lead and the opponent.
local function TakeLane(side)
	local rec = GetLane(side.lead, side.target)
	side.lane = rec
	side.fwd = (rec.a == side.lead)
	BuildWaypoints(side)
	spSetTeamParam(side.teamID, "warpath_target", side.target.teamID, PUBLIC)
	spSetTeamParam(side.teamID, "warpath_lane", rec.id, PUBLIC)
	spSetTeamParam(side.teamID, "warpath_lane_end", side.fwd and 0 or 1, PUBLIC)
	for unitID, owner in pairs(waveUnits) do
		if owner == side then March(unitID, side) end
	end
end

-- Two allies never march on one opponent along two lanes: that opponent
-- could not fight on both. The first of them is the LEAD (the one the
-- opponent itself marches on, else the nearest) and the others join its lane:
-- their waves appear where the lead's do. Returns the sides whose lane changed.
local function UpdateLanes()
	local changed = {}
	for _, side in ipairs(sides) do
		if not side.out and side.target then
			local target = side.target
			local lead, leadD
			local followers = 0
			for _, other in ipairs(sides) do
				if not other.out and other.allyTeamID == side.allyTeamID and other.target == target then
					local d = -1
					if target.target ~= other then
						local dx, dz = other.baseX - target.baseX, other.baseZ - target.baseZ
						d = dx * dx + dz * dz
					end
					if not lead or d < leadD then lead, leadD = other, d end
					if other.id < side.id then followers = followers + 1 end
				end
			end
			local rank = 0
			if lead ~= side then
				-- its place among those that joined: by id, the lead not counted
				rank = followers + ((lead.id < side.id) and 0 or 1)
			end
			side.rank = rank
			if side.lead ~= lead or side.marchingOn ~= target then
				side.lead, side.marchingOn = lead, target
				TakeLane(side)
				changed[#changed + 1] = side
			end
		end
	end
	return changed
end

-- Where a side's commander stands (and comes back): by where its waves
-- appear, or beside its own spawner when its waves appear at an ally's.
local function HomeOf(side)
	if side.lead == side or not side.lead or not side.target then
		local ex, ez, dx, dz = ExitOf(side)
		return ex - dz * 140, ez + dx * 140, dx, dz
	end
	local dx, dz = side.target.baseX - side.baseX, side.target.baseZ - side.baseZ
	local len = sqrt(dx * dx + dz * dz)
	if len < 1 then dx, dz, len = 1, 0, 1 end
	dx, dz = dx / len, dz / len
	return side.baseX + dx * cfg.exitDist - dz * 140, side.baseZ + dz * cfg.exitDist + dx * 140, dx, dz
end

-- Every ally team draws the same income from the mode, however many of its
-- sides are (still) playing: what a full team would get, shared among those
-- left. A smaller team is not poorer, and a side that is out leaves its
-- share to its allies.
local maxTeamSize = 1
local function UpdateIncome(tell)
	local alive = {}
	for _, side in ipairs(sides) do
		if not side.out then alive[side.allyTeamID] = (alive[side.allyTeamID] or 0) + 1 end
	end
	for _, side in ipairs(sides) do
		if not side.out then
			local income = cfg.metalPerSecond * maxTeamSize / alive[side.allyTeamID]
			if tell and income ~= side.income then
				Tell(side.teamID, ("your income is now %.1f metal a second"):format(income))
			end
			side.income = income
			spSetTeamParam(side.teamID, "warpath_income", income, PUBLIC)
		end
	end
end

local function FinishSetup()
	AssignTargets()

	for _, side in ipairs(sides) do
		local teamID = side.teamID
		local name = SpawnerNameFor(lastComDef[teamID])
		local y = spGetGroundHeight(side.baseX, side.baseZ)
		local dx, dz = side.target.baseX - side.baseX, side.target.baseZ - side.baseZ
		side.spawner = spCreateUnit(name, side.baseX, y, side.baseZ, FacingTowards(dx, dz), teamID)
		if not side.spawner then
			Log("could not create the spawner for team " .. teamID)
		end
		Spring.SetTeamResource(teamID, "ms", cfg.storage)
		Spring.SetTeamResource(teamID, "es", cfg.storage)
		spSetTeamParam(teamID, "warpath_side", 1, PUBLIC)
		spSetTeamParam(teamID, "warpath_out", 0, PUBLIC)
		spSetTeamParam(teamID, "warpath_spawner", side.spawner or -1, PUBLIC)
		spSetTeamParam(teamID, "warpath_roster_value", 0, PUBLIC)
		spSetTeamParam(teamID, "warpath_alive", 0, PUBLIC)
	end

	-- here and not at load: the game sets up the map's features in its first frames
	for _, featureID in ipairs(Spring.GetAllFeatures()) do
		SetFeatureWorth(featureID)
	end

	-- the lanes come after the spawners: a building levels the ground it stands on
	UpdateLanes()
	for _, side in ipairs(sides) do
		-- the commander was standing where the spawner now is
		local comID = AnyCommander(side.teamID)
		if comID then
			local x, z = HomeOf(side)
			Spring.SetUnitPosition(comID, x, z)
		end
		Log(("team %d (%s) marches on team %d%s"):format(side.teamID, TeamName(side.teamID), side.target.teamID,
			(side.lead ~= side) and (", along the lane of team " .. side.lead.teamID) or ""))
	end
	PublishLaneFlags()

	-- even teams out: the same income for each ally team, and for a smaller
	-- team the starting metal its missing sides would have had
	local size = {}
	for _, side in ipairs(sides) do
		size[side.allyTeamID] = (size[side.allyTeamID] or 0) + 1
		if size[side.allyTeamID] > maxTeamSize then maxTeamSize = size[side.allyTeamID] end
	end
	for _, side in ipairs(sides) do
		local missing = maxTeamSize - size[side.allyTeamID]
		if missing > 0 then
			local metal = Spring.GetTeamResources(side.teamID, "metal") or 0
			Spring.AddTeamResource(side.teamID, "metal", metal * missing / size[side.allyTeamID])
		end
	end
	UpdateIncome(false)

	local frame = spGetGameFrame()
	nextWave = frame + cfg.firstWaveSeconds * 30
	spSetGameParam("warpath_wave_frames", cfg.waveSeconds * 30)
	spSetGameParam("warpath_next_wave", nextWave)
	spSetGameParam("warpath_wave_number", 0)
	state = 1
	spSetGameParam("warpath_state", 1)

	for _, side in ipairs(sides) do
		if AI and AI.IsAITeam(side.teamID) then AI.AddSide(side) end
	end
	if not (AI and AI.Any()) then
		gadgetHandler:RemoveCallIn("UnitDamaged")
	end
end

--------------------------------------------------------------------------------
-- Roster
--------------------------------------------------------------------------------

local function PublishRoster(side, udid)
	spSetTeamParam(side.teamID, "warpath_roster_" .. udid, side.roster[udid] or 0, PUBLIC)
	spSetTeamParam(side.teamID, "warpath_roster_value", side.value, PUBLIC)
	-- the count on the spawner's button, where a factory shows its queue
	if side.spawner then
		local idx = Spring.FindUnitCmdDesc(side.spawner, -udid)
		if idx then
			local n = side.roster[udid] or 0
			Spring.EditUnitCmdDesc(side.spawner, idx, { params = (n > 0) and { tostring(n) } or {} })
		end
	end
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

--------------------------------------------------------------------------------
-- Waves
--------------------------------------------------------------------------------

-- Fight orders from wherever the unit is to the enemy spawner.
function March(unitID, side)
	local x, _, z = spGetUnitPosition(unitID)
	if not x or not side.lane then return end
	local spine = side.lane.spine
	local i = Lane.NearestIndex(spine, x, z)
	local here = spine.s[i]
	local forward = side.fwd and 1 or -1
	local first = true
	issuing = true
	spGiveOrder(unitID, CMD_MOVE_STATE, { 1 }, 0)
	local wps = FileWaypoints(side, waveFile[unitID] or 0)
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
	for _, side in ipairs(sides) do
		if side.spawner and not side.out then
			if AI then AI.BeforeWave(side, waveNumber) end
			if side.alive >= cfg.fieldCap then
				Tell(side.teamID, "too many units in the field: this wave is held back")
			else
				-- the last of the list appears first, in the front rank: builders
				-- to the rear, then the longest ranges, the shortest in front
				local wave = {}
				for _, udid in ipairs(side.order) do
					for _ = 1, side.roster[udid] or 0 do
						wave[#wave + 1] = udid
					end
				end
				table.sort(wave, function(a, b)
					if isBuilderDef[a] ~= isBuilderDef[b] then return isBuilderDef[a] and true or false end
					local ra, rb = UnitDefs[a].maxWeaponRange or 0, UnitDefs[b].maxWeaponRange or 0
					if ra ~= rb then return ra > rb end
					return a < b
				end)
				local pending = side.pending
				for i = 1, #wave do pending[#pending + 1] = wave[i] end
				side.slot = 0
			end
		end
	end
	nextWave = frame + cfg.waveSeconds * 30
	spSetGameParam("warpath_next_wave", nextWave)
	spSetGameParam("warpath_wave_number", waveNumber)
	if cfg.logWaves then
		for _, side in ipairs(sides) do
			if not side.out then
				local hp = side.spawner and Spring.GetUnitHealth(side.spawner) or 0
				Log(("wave %d  team %d: sending %d, alive %d, roster value %d, spawner hp %d"):format(
					waveNumber, side.teamID, #side.pending, side.alive, side.value, hp))
			end
		end
	end
end

local function SpawnPending(side)
	local pending = side.pending
	if #pending == 0 then return end
	if side.out or not side.lane then side.pending = {}; return end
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
		-- a side that joined an ally's lane forms up behind the lead's units
		local files = max(1, cfg.abreast or 1)
		local off = ((slot % files) - (files - 1) / 2) * cfg.fileSpacing
		local back = (floor(slot / files) % 4 + side.rank * 4) * cfg.rankSpacing
		local x, z
		local side_ = off
		for _ = 1, 5 do
			x = ex - dz * side_ - dx * back
			z = ez + dx * side_ - dz * back
			if Lane.Query(side.lane.mask, x, z) then break end
			side_ = side_ * 0.7
		end
		x = max(32, min(Game.mapSizeX - 32, x))
		z = max(32, min(Game.mapSizeZ - 32, z))
		-- UnitCreated adopts it as a wave unit and notes its file: `off` is to
		-- the right of the way it marches, Shifted wants it along the spine
		spawnFile = side.fwd and off or -off
		spCreateUnit(udid, x, spGetGroundHeight(x, z), z, facing, side.teamID)
		spawnFile = nil
	end
end

--------------------------------------------------------------------------------
-- Commanders
--------------------------------------------------------------------------------

local function RespawnCommander(side)
	local teamID = side.teamID
	if side.out or AnyCommander(teamID) or not side.spawner or not lastComDef[teamID] then return end
	local x, z, dx, dz = HomeOf(side)
	spCreateUnit(lastComDef[teamID], x, spGetGroundHeight(x, z), z, FacingTowards(dx, dz), teamID)
	Tell(teamID, "your commander is back")
end

--------------------------------------------------------------------------------
-- End of the game
--------------------------------------------------------------------------------

-- A side's spawner is gone: the side is out. The rest (its units, its team,
-- new opponents for those who marched on it, the end of the game) is done
-- from GameFrame, not from inside the unit's own death.
local function SpawnerLost(side)
	if side.out then return end
	side.out = true
	side.spawner = nil
	side.pending = {}
	spSetTeamParam(side.teamID, "warpath_spawner", -1, PUBLIC)
	spSetTeamParam(side.teamID, "warpath_out", 1, PUBLIC)
	spSetTeamParam(side.teamID, "warpath_target", -1, PUBLIC)
	spSetTeamParam(side.teamID, "warpath_lane", 0, PUBLIC)
	respawnAt[side.teamID] = nil
	outQueue[#outQueue + 1] = side
end

local function SideOut(side)
	local teamID = side.teamID
	Log(("team %d lost its spawner and is out"):format(teamID))
	Spring.SendMessage("Warpath: " .. TeamName(teamID) .. " lost their spawner and is out")
	for _, unitID in ipairs(Spring.GetTeamUnits(teamID)) do
		Spring.DestroyUnit(unitID, false, false)
	end
	local _, _, isDead = Spring.GetTeamInfo(teamID, false)
	if not isDead then Spring.KillTeam(teamID) end
	side.lane, side.target = nil, nil

	-- who is left?
	local left, count = {}, 0
	for _, other in ipairs(sides) do
		if not other.out and not left[other.allyTeamID] then
			left[other.allyTeamID] = true
			count = count + 1
		end
	end
	if count <= 1 then
		state = 2
		spSetGameParam("warpath_state", 2)
		local winners = {}
		for allyTeamID in pairs(left) do winners[#winners + 1] = allyTeamID end
		Log("the game is over: ally team " .. tostring(winners[1]) .. " wins")
		Spring.GameOver(winners)
		return
	end

	AssignTargets()
	for _, other in ipairs(UpdateLanes()) do
		local with = (other.lead ~= other) and (", along the lane of team " .. other.lead.teamID) or ""
		Log(("team %d now marches on team %d%s"):format(other.teamID, other.target.teamID, with))
		Tell(other.teamID, "your waves now march on " .. TeamName(other.target.teamID)
			.. ((other.lead ~= other) and (", together with " .. TeamName(other.lead.teamID)) or ""))
	end
	PublishLaneFlags()
	UpdateIncome(true)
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
	if state == 0 then
		return false, "the lane is not ready yet"
	end
	if not x then return true end
	local ud = UnitDefs[unitDefID]
	local halfX, halfZ = ud.xsize * 4, ud.zsize * 4
	if facing == 1 or facing == 3 then halfX, halfZ = halfZ, halfX end
	-- any lane in use that ends at this side's spawner will do, and the lane
	-- its own waves march along (an ally's, when it joined one)
	local why
	for _, rec in ipairs(lanes) do
		local index
		if rec.a == side then index = 0
		elseif rec.b == side then index = 1
		elseif side.lane == rec then index = side.fwd and 0 or 1 end
		if rec.on and index then
			local ok, reason = Lane.CanBuild(rec.mask, x, z, halfX, halfZ, index)
			if ok then return true end
			if reason ~= "outside" or not why then why = reason end
		end
	end
	return false, Lane.reasonText[why or "outside"]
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
		waveFile[unitID] = spawnFile
		side.alive = side.alive + 1
		spSetTeamParam(teamID, "warpath_alive", side.alive, PUBLIC)
		Spring.SetUnitNoSelect(unitID, true)
		adoptQueue[#adoptQueue + 1] = unitID
		if AI then AI.UnitSpawned(unitID, unitDefID, side) end
	end
end

function gadget:UnitDestroyed(unitID, unitDefID, teamID, attackerID, attackerDefID, attackerTeam)
	local side = waveUnits[unitID]
	if side then
		waveUnits[unitID] = nil
		waveFile[unitID] = nil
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
		-- (a commander that upgrades is replaced by a new one: not a death)
		local side = sideOfTeam[teamID]
		if side and not side.out and state == 1 and not AnyCommander(teamID) then
			-- every death costs more time than the last
			local wait = cfg.respawnSeconds * cfg.respawnGrowth ^ side.deaths
			if cfg.respawnMax and wait > cfg.respawnMax then wait = cfg.respawnMax end
			side.deaths = side.deaths + 1
			respawnAt[teamID] = spGetGameFrame() + floor(wait * 30)
			spSetTeamParam(teamID, "warpath_respawn", respawnAt[teamID], PUBLIC)
			lastMsg[teamID] = nil
			Tell(teamID, ("your commander is down: back in %d seconds"):format(floor(wait + 0.5)))
		end
	end

	local owner = sideOfTeam[teamID]
	if owner and owner.spawner == unitID then
		SpawnerLost(owner)
	end
	if AI then AI.UnitDestroyed(unitID, unitDefID, teamID, attackerID, attackerDefID, attackerTeam) end
end

function gadget:UnitDamaged(unitID, unitDefID, teamID, damage, paralyzer, weaponDefID, projectileID, attackerID, attackerDefID, attackerTeam)
	if AI and attackerTeam and not paralyzer then
		AI.UnitDamaged(unitID, unitDefID, teamID, damage, attackerDefID, attackerTeam)
	end
end

-- a team that dies some other way (its player resigns) loses its spawner
function gadget:TeamDied(teamID)
	local side = sideOfTeam[teamID]
	if side and not side.out and state == 1 and side.spawner then
		Spring.DestroyUnit(side.spawner, false, false)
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
		if frame - lastComFrame >= 15 and StartSides() then
			FinishSetup()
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
	if #outQueue > 0 then
		local queue = outQueue
		outQueue = {}
		for i = 1, #queue do
			if state == 1 then SideOut(queue[i]) end
		end
		if state ~= 1 then return end
	end

	for _, side in ipairs(sides) do
		if not side.out then
			Spring.SetTeamResource(side.teamID, "e", cfg.storage)
			SpawnPending(side)
		end
	end
	if frame >= nextWave then StartWave(frame) end

	if frame % 30 == 7 then
		for _, side in ipairs(sides) do
			if not side.out then
				Spring.AddTeamResource(side.teamID, "metal", side.income)
			end
		end
		if AI then AI.Second(frame) end
		for unitID in pairs(idleQueue) do
			local side = waveUnits[unitID]
			if side then March(unitID, side) end
		end
		idleQueue = {}
		for teamID, at in pairs(respawnAt) do
			if frame >= at then
				respawnAt[teamID] = nil
				if sideOfTeam[teamID] then RespawnCommander(sideOfTeam[teamID]) end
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
	if cfg.ai then
		AI = VFS.Include(DIR .. "ai.lua")({
			cfg = cfg, Lane = Lane, Log = Log,
			sides = sides, sideOfTeam = sideOfTeam, lanes = lanes, waveUnits = waveUnits,
			price = price, metalCost = metalCost,
			isBuilderDef = isBuilderDef, isSpawnerDef = isSpawnerDef,
			isCommander = isCommander, allowedStruct = allowedStruct,
			Buy = Buy, Sell = Sell, TechAllows = TechAllows,
			BuildAllowed = BuildAllowed, AnyCommander = AnyCommander, ExitOf = ExitOf,
		})
	end
	Log("mode on")
end
