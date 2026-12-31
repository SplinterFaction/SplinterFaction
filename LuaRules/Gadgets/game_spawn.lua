--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
--
--  file:    game_spawn.lua
--  brief:   pre-game phase manager: faction choice → start position placement → spawn
--  author:  Tobi Vollebregt (original); extended for placement phase
--
--  Copyright (C) 2010.
--  Licensed under the terms of the GNU GPL, v2 or later.
--
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

function gadget:GetInfo()
	return {
		name      = "Spawn",
		desc      = "Pre-game faction + placement phases, then spawns start units",
		author    = "Tobi Vollebregt",
		date      = "January, 2010",
		license   = "GNU GPL, v2 or later",
		layer     = 0,
		enabled   = true
	}
end

--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

if (not gadgetHandler:IsSyncedCode()) then
	return false
end

--------------------------------------------------------------------------------
-- Faction data (unchanged)
--------------------------------------------------------------------------------

local aiStartUnits = {
	["fedcommander"] = {
		"fedcommander",
	},
	["lozcommander"] = {
		"lozcommander",
	},
}

local factionDefComms = {
	[0] = "fedcommander",
	[1] = "lozcommander",
}

local validStartComm = {
	[UnitDefNames["fedcommander"].id] = true,
	[UnitDefNames["lozcommander"].id] = true,
}

local ACCESS_LEVEL = {
	private = true,
}

-- Spot selection / confirmation is visible to teammates and spectators only.
local ALLIED = {
	allied = true,
}

--------------------------------------------------------------------------------
-- Phase constants
--------------------------------------------------------------------------------

-- Frames to wait per phase (30 fps × 30 s = 900)
local CHOICE_TIMEOUT_FRAMES    = 900
local PLACEMENT_TIMEOUT_FRAMES = 900

-- 3-second advance when all players confirm (30 fps × 3 s = 90)
local ADVANCE_FRAMES = 90

-- Message bytes: \138 = faction choice (existing), \139 = spot select, \140 = confirm,
-- \141 = position select ("\141" .. x .. " " .. z): in a start box, or in the zone of the selected spot
local FACTION_BYTE  = "\138"
local SELECT_BYTE   = "\139"
local CONFIRM_BYTE  = "\140"
local BOX_BYTE      = "\141"

--------------------------------------------------------------------------------
-- Phase state
--------------------------------------------------------------------------------

local phase             = "faction"   -- "faction" | "placement" | "done"
local factionDeadline   = CHOICE_TIMEOUT_FRAMES
local placementDeadline = 0

local humanTeams      = {}   -- teams with at least one human player
local allNonGaiaTeams = {}   -- every non-gaia team

local factionChosen         = {}    -- teamID → true once faction is locked
local pendingFactionAdvance = false -- set when all humans chose faction

local placementConfirmed      = {}    -- teamID → true once spot confirmed
local pendingPlacementAdvance = false -- set when all humans confirmed placement

-- claimedSpots is spotIdx → { [teamID]=true, ... } (a set of claiming teams).
-- Normally each spot has at most one claimer (first-claim-wins).  When a side
-- has more players than spots, overflow players are allowed to *share* an
-- already-claimed same-side spot, so a spot may hold more than one team.
-- The key is removed entirely when the last claim is released, so a nil value
-- still means "unclaimed".
local claimedSpots  = {}   -- spotIdx → set of teamIDs
local selectedSpots = {}   -- teamID → spotIdx (this team's one tentative selection)
local confirmedSpots = {}  -- teamID → spotIdx (this team's one confirmed selection)

local mapSpots     = {}    -- spotIdx (1-based) → {x, z, allyteam}  (from GG.StartSpots)
local usePlacement = false -- true when there is a placement phase
local isFFA        = false

-- How the placement phase works, decided in GameStart from what the lobby set:
--   "spots"  the lobby gave fixed or random positions: each team picks one of
--            the map's start spots (everything above), and may then pick
--            where inside that spot's zone it starts.  In a free-for-all the
--            spots are handed out by the game (spotsAssigned), and only the
--            position inside the zone is the player's to pick.
--   "boxes"  the lobby gave start boxes ("choose in game"): each team picks any
--            position inside its allyteam's box
-- Published as the game rules param "placementMode".
local placementMode = "spots"
local startBoxes    = {}   -- allyTeamID → {x1, z1, x2, z2}, for allyteams the lobby gave a box
local boxPos        = {}   -- teamID → {x, z}: the position picked, in its box or in its spot's zone
local spotsAssigned = false -- free-for-all: the game gave each team its spot

-- Commanders picked closer together than this (two allies clicking the same
-- place) are moved apart when they spawn.
local BOX_MIN_SEPARATION = 96

-- ── Claim-set helpers ────────────────────────────────────────────────────────

local function ClaimAdd(spotIdx, teamID)
	local c = claimedSpots[spotIdx]
	if not c then c = {}; claimedSpots[spotIdx] = c end
	c[teamID] = true
end

local function ClaimRemove(spotIdx, teamID)
	local c = claimedSpots[spotIdx]
	if c then
		c[teamID] = nil
		if next(c) == nil then claimedSpots[spotIdx] = nil end
	end
end

local function ClaimHas(spotIdx, teamID)
	local c = claimedSpots[spotIdx]
	return c ~= nil and c[teamID] == true
end

local function ClaimCount(spotIdx)
	local c = claimedSpots[spotIdx]
	if not c then return 0 end
	local n = 0
	for _ in pairs(c) do n = n + 1 end
	return n
end

-- Count same-side spots that this team could take without sharing: either
-- genuinely unclaimed, or claimed only by this team itself.  Used to decide
-- whether the sharing fallback is allowed (it is only when this returns 0).
local function FreeSameSideSpots(allyID, forTeamID)
	local n = 0
	for i, spot in pairs(mapSpots) do
		if isFFA or spot.allyteam == allyID then
			local c = claimedSpots[i]
			if not c or (c[forTeamID] and ClaimCount(i) == 1) then
				n = n + 1
			end
		end
	end
	return n
end

--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

local modOptions = Spring.GetModOptions()

-- Bool modoptions arrive as "1"/"0" from most lobbies, but not from all.
local function IsTruthy(v)
	return v == true or v == 1 or v == "1" or v == "true"
end

-- "skipfactionchooser": no faction phase; each team plays the side set in the lobby.
-- "skipplacement":      no placement phase; each team spawns at the start
--                       position the engine got from the lobby.
local skipFaction   = IsTruthy(modOptions.skipfactionchooser)
local skipPlacement = IsTruthy(modOptions.skipplacement)

-- A Coilbox scenario: Coilbox writes the scenario id into the start script as
-- the modoption "coilbox_mission".  The mission decides sides and positions,
-- so both phases are skipped, as if the two modoptions above were set.
local isMission = type(modOptions.coilbox_mission) == "string" and modOptions.coilbox_mission:match("%S") ~= nil
if isMission then
	skipFaction   = true
	skipPlacement = true
end

-- Whether the mission places this team's opening units itself ("no commander"
-- in the scenario), so the game must not spawn any.  GG.CoilboxMission is
-- Coilbox's published contract; its runtime gadget (layer 1000) sets it in
-- Initialize, after this gadget's, so it is read when the spawn happens.
-- (Start resources are still set: the runtime overwrites the bank of every
-- mission team itself, and the storage set here is what lets that bank fit.)
local function MissionSuppressesStart(teamID)
	local m = GG.CoilboxMission
	return isMission and m and m.suppressesStart and m.suppressesStart(teamID) == true
end

local function IsTeamAI(teamID)
	local players = Spring.GetPlayerList(teamID, true)
	return not players or #players == 0
end

-- Survival AI teams get a beacon instead of a commander (matches the
-- "SurvivalAI" entries in LuaAI.lua / ai_survival.lua by prefix).
local function IsSurvivalTeam(teamID)
	local luaAI = Spring.GetTeamLuaAI(teamID)
	return (luaAI ~= nil) and (luaAI ~= "") and (string.sub(luaAI, 1, 10) == "SurvivalAI")
end

--------------------------------------------------------------------------------
-- Spot selection helpers
--------------------------------------------------------------------------------

-- Pick the best unclaimed spot for a team: for sided games, the spot on their
-- side farthest from any enemy-side spot.  For FFA, farthest from any claimed spot.
local function AutoSelectSpot(teamID)
	local _, _, _, _, _, allyID = Spring.GetTeamInfo(teamID)
	local bestSpot, bestScore = nil, -1

	for i, spot in pairs(mapSpots) do
		local available = isFFA or (spot.allyteam == allyID)
		if available and not claimedSpots[i] then
			local score

			if isFFA then
				-- Score: min distance to any claimed spot (maximize separation)
				local minDist = math.huge
				local anyClaimed = false
				for j in pairs(claimedSpots) do
					anyClaimed = true
					local es = mapSpots[j]
					if es then
						local dx = spot.x - es.x
						local dz = spot.z - es.z
						local d  = dx * dx + dz * dz
						if d < minDist then minDist = d end
					end
				end
				score = anyClaimed and minDist or 0
			else
				-- Score: min squared distance to any enemy-side spot (maximize)
				local minDist = math.huge
				for j, eSpot in pairs(mapSpots) do
					if eSpot.allyteam ~= allyID then
						local dx = spot.x - eSpot.x
						local dz = spot.z - eSpot.z
						local d  = dx * dx + dz * dz
						if d < minDist then minDist = d end
					end
				end
				score = (minDist == math.huge) and 0 or minDist
			end

			if score > bestScore then
				bestScore = score
				bestSpot  = i
			end
		end
	end

	if bestSpot then return bestSpot end

	-- ── Sharing fallback ──────────────────────────────────────────────────────
	-- No unclaimed same-side spot remains (more players than spots on this side).
	-- Share the least-crowded same-side spot so this team still lands on its own
	-- side rather than at an arbitrary engine position.  Tie-break by fewest
	-- current claimants.
	local fewest = math.huge
	for i, spot in pairs(mapSpots) do
		local available = isFFA or (spot.allyteam == allyID)
		if available then
			local n = ClaimCount(i)
			if n < fewest then
				fewest   = n
				bestSpot = i
			end
		end
	end

	return bestSpot
end

-- Claim and confirm a spot for a team, updating all relevant state.
-- Visibility: selectedSpot / confirmedSpot / claimedSpot are allied-only so
-- opposing teams cannot read where their enemies are placing.
local function AssignSpot(teamID, spotIdx)
	-- Release any previous tentative claim by this team
	local prev = selectedSpots[teamID]
	if prev and ClaimHas(prev, teamID) then
		ClaimRemove(prev, teamID)
	end

	ClaimAdd(spotIdx, teamID)
	selectedSpots[teamID]  = spotIdx
	confirmedSpots[teamID] = spotIdx

	Spring.SetTeamRulesParam(teamID, "claimedSpot",   spotIdx, ALLIED)
	Spring.SetTeamRulesParam(teamID, "selectedSpot",  spotIdx, ALLIED)
	Spring.SetTeamRulesParam(teamID, "confirmedSpot", spotIdx, ALLIED)

	Spring.Echo("[Game Spawn] Assigned spot " .. spotIdx .. " to team " .. teamID ..
		" (now " .. ClaimCount(spotIdx) .. " claim(s))")
end

-- Give a team a spot without confirming it: the player may still pick where
-- in the spot's zone to start, and confirms it themselves.
local function GiveSpot(teamID, spotIdx)
	local prev = selectedSpots[teamID]
	if prev and ClaimHas(prev, teamID) then
		ClaimRemove(prev, teamID)
	end
	ClaimAdd(spotIdx, teamID)
	selectedSpots[teamID] = spotIdx
	Spring.SetTeamRulesParam(teamID, "claimedSpot",  spotIdx, ALLIED)
	Spring.SetTeamRulesParam(teamID, "selectedSpot", spotIdx, ALLIED)
end

--------------------------------------------------------------------------------
-- Start boxes ("boxes" placement mode)
--------------------------------------------------------------------------------

-- Reads the lobby's start boxes for the allyteams that are playing.  An
-- allyteam the lobby gave no box has the whole map, which is no box at all.
-- Returns true when at least one allyteam has a box.
local function ReadStartBoxes()
	local found = false
	local seen = {}
	for _, teamID in ipairs(allNonGaiaTeams) do
		local allyID = select(6, Spring.GetTeamInfo(teamID))
		if allyID and not seen[allyID] then
			seen[allyID] = true
			local x1, z1, x2, z2 = Spring.GetAllyTeamStartBox(allyID)
			if x1 and x2 > x1 and z2 > z1
					and not (x1 <= 0 and z1 <= 0 and x2 >= Game.mapSizeX and z2 >= Game.mapSizeZ) then
				startBoxes[allyID] = { x1, z1, x2, z2 }
				found = true
			end
		end
	end
	return found
end

local function TeamStartBox(teamID)
	return startBoxes[select(6, Spring.GetTeamInfo(teamID))]
end

-- Whether a team may start at (x, z): inside its allyteam's box, or anywhere
-- on the map when it has none.
local function InTeamStartBox(teamID, x, z)
	local box = TeamStartBox(teamID)
	if box then
		return x >= box[1] and x <= box[3] and z >= box[2] and z <= box[4]
	end
	return x >= 0 and x <= Game.mapSizeX and z >= 0 and z <= Game.mapSizeZ
end

-- Allied-only, like the spot claims: the other side cannot read where a team
-- is going to start.
local function SetBoxPos(teamID, x, z)
	boxPos[teamID] = { x, z }
	Spring.SetTeamRulesParam(teamID, "placeX", x, ALLIED)
	Spring.SetTeamRulesParam(teamID, "placeZ", z, ALLIED)
end

-- Forget a team's picked position (it moved to another spot).
local function ClearBoxPos(teamID)
	if boxPos[teamID] then
		boxPos[teamID] = nil
		Spring.SetTeamRulesParam(teamID, "placeX", -1, ALLIED)
		Spring.SetTeamRulesParam(teamID, "placeZ", -1, ALLIED)
	end
end

local function ConfirmBoxPos(teamID)
	placementConfirmed[teamID] = true
	Spring.SetTeamRulesParam(teamID, "placeConfirmed", 1, ALLIED)
end

-- A position for a team that picks none itself (an AI, or a player who ran
-- out of time): a random one inside its box, on dry land when a few tries
-- find some.  Without a box, nil: the team starts where the engine put it.
local function RandomBoxPos(teamID)
	local box = TeamStartBox(teamID)
	if not box then
		return nil
	end
	-- stay off the very edge of the box
	local padX = math.min(96, (box[3] - box[1]) / 4)
	local padZ = math.min(96, (box[4] - box[2]) / 4)
	local x, z
	for _ = 1, 24 do
		x = box[1] + padX + math.random() * (box[3] - box[1] - 2 * padX)
		z = box[2] + padZ + math.random() * (box[4] - box[2] - 2 * padZ)
		if Spring.GetGroundHeight(x, z) > 0 then
			break
		end
	end
	return x, z
end

-- (x, z) moved away from every position in `placed` it is too close to.
local function SeparateFrom(x, z, placed)
	for attempt = 1, 12 do
		local clash
		for _, p in ipairs(placed) do
			local dx, dz = x - p[1], z - p[2]
			if dx * dx + dz * dz < BOX_MIN_SEPARATION * BOX_MIN_SEPARATION then
				clash = p
				break
			end
		end
		if not clash then
			break
		end
		local ang = attempt * 2.4
		x = clash[1] + (BOX_MIN_SEPARATION + 8) * math.cos(ang)
		z = clash[2] + (BOX_MIN_SEPARATION + 8) * math.sin(ang)
	end
	return x, z
end

--------------------------------------------------------------------------------
-- Convenience checkers
--------------------------------------------------------------------------------

local function CheckAllFactionChosen()
	for _, tID in ipairs(humanTeams) do
		if not factionChosen[tID] then return false end
	end
	return true
end

local function CheckAllPlacementConfirmed()
	for _, tID in ipairs(humanTeams) do
		if not placementConfirmed[tID] then return false end
	end
	return true
end

--------------------------------------------------------------------------------
-- Start unit resolution (unchanged logic)
--------------------------------------------------------------------------------

local function GetStartUnit(teamID)
	-- Survival AI: always a beacon, regardless of any startUnit rules param the
	-- faction-timeout loop may have force-assigned.
	if IsSurvivalTeam(teamID) then
		return "beacon"
	end

	local reqStartUnit = Spring.GetTeamRulesParam(teamID, "startUnit")
	if reqStartUnit then
		return UnitDefs[reqStartUnit].name
	end

	local side = select(5, Spring.GetTeamInfo(teamID))

	if IsTeamAI(teamID) then
		Spring.Echo("[Game Spawn] AI team — picking random faction")
		math.random(); math.random(); math.random()
		local sidedata = factionDefComms[math.random(0, 1)]
		Spring.Echo("[Game Spawn] AI Faction: " .. tostring(sidedata))
		local aiCommData = aiStartUnits[sidedata] or {}
		return aiCommData[math.random(1, #aiCommData)]
	else
		if side ~= "" then
			return Spring.GetSideData(side)
		else
			Spring.Echo("[Game Spawn] No faction choice for team " .. teamID .. " — picking randomly")
			return factionDefComms[math.random(0, 1)]
		end
	end
end

-- The commander of the side a team was given in the lobby, or nil when the
-- lobby set no side or one this game does not have.
local function LobbyStartUnit(teamID)
	local side = select(5, Spring.GetTeamInfo(teamID))
	if not side or side == "" then return nil end
	local startUnit = Spring.GetSideData(side)
	local def = startUnit and UnitDefNames[startUnit]
	if def and validStartComm[def.id] then
		return startUnit
	end
	return nil
end

--------------------------------------------------------------------------------
-- Unit spawning
--   spawnX, spawnZ: confirmed placement coordinates, or nil to fall back to
--   engine-assigned position (used when usePlacement == false).
--------------------------------------------------------------------------------

local function SpawnStartUnit(teamID, spawnX, spawnZ)
	local startUnit = GetStartUnit(teamID)
	if not startUnit or startUnit == "" then return end

	-- Resolve faction label and store it
	local playerFaction
	if startUnit == "fedcommander" then
		playerFaction = "Federation of Kala"
	elseif startUnit == "lozcommander" then
		playerFaction = "Loz Alliance"
	elseif startUnit == "beacon" then
		playerFaction = "Survival"
	else
		playerFaction = startUnit
		Spring.Echo("[Game Spawn] Unrecognised start unit: " .. tostring(startUnit))
	end
	Spring.Echo("[Game Spawn] TeamID " .. teamID .. " faction: " .. playerFaction)
	Spring.SetTeamRulesParam(teamID, "faction", playerFaction)

	-- Resolve t1 commander
	local newStartUnit
	if startUnit == "fedcommander" then
		newStartUnit = "fedcommander_up1"
	elseif startUnit == "lozcommander" then
		newStartUnit = "lozcommander_up1"
	else
		newStartUnit = startUnit
	end

	-- Determine spawn position
	local x, z
	if spawnX and spawnZ then
		-- Placement-chosen position
		x, z = spawnX, spawnZ
	else
		-- Fallback: engine-assigned position (also used for AI when usePlacement is false)
		local ex, _, ez = Spring.GetTeamStartPosition(teamID)
		x, z = ex, ez

		-- An AI cannot click a position in the start box, so it gets a random
		-- one inside it.  When placement is skipped in favour of the lobby's,
		-- that only applies to "choose in game" (2): a fixed or random position
		-- from the lobby is used as it is.
		if IsTeamAI(teamID) and (not skipPlacement or Game.startPosType == 2) then
			local _, _, _, _, _, allyID = Spring.GetTeamInfo(teamID)
			local bxMin, bzMin, bxMax, bzMax = Spring.GetAllyTeamStartBox(allyID)
			local mx, mz = Game.mapSizeX, Game.mapSizeZ
			if not (bxMin == 0 and bzMin == 0 and bxMax == mx and bzMax == mz) then
				math.random(); math.random(); math.random()
				x = math.random(bxMin, bxMax)
				z = math.random(bzMin, bzMax)
			end
		end
	end

	-- Voidwater maps: never spawn in empty space.  Engine-assigned fallback
	-- positions and shared-spot ring offsets are not validated anywhere else.
	if GG.StartSpots and GG.StartSpots.SafeSpawnPos then
		x, z = GG.StartSpots.SafeSpawnPos(x, z)
	end

	-- Snap to 16×16 grid
	x = 16 * math.floor((x + 8) / 16)
	z = 16 * math.floor((z + 8) / 16)
	local y = Spring.GetGroundHeight(x, z)

	-- Face toward map centre
	local facing = math.abs(Game.mapSizeX / 2 - x) > math.abs(Game.mapSizeZ / 2 - z)
			and ((x > Game.mapSizeX / 2) and "west" or "east")
			or  ((z > Game.mapSizeZ / 2) and "north" or "south")

	if MissionSuppressesStart(teamID) then
		-- the scenario places this team's units; the faction is set above
		Spring.Echo("[Game Spawn] TeamID " .. teamID .. ": start units placed by the Coilbox mission")
		return
	end

	Spring.CreateUnit(newStartUnit, x, y, z, facing, teamID)
end

--------------------------------------------------------------------------------
-- Start resources (unchanged)
--------------------------------------------------------------------------------

local function SetStartResources(teamID)
	local teamOptions = select(8, Spring.GetTeamInfo(teamID))
	local m = teamOptions.startmetal  or modOptions.startmetal  or 1000
	local e = teamOptions.startenergy or modOptions.startenergy or 1000

	if m and tonumber(m) ~= 0 then
		Spring.SetTeamResource(teamID, "ms", tonumber(m))
		Spring.SetTeamResource(teamID, "m",  0)
		Spring.AddTeamResource(teamID, "m",  tonumber(m))
	end
	if e and tonumber(e) ~= 0 then
		Spring.SetTeamResource(teamID, "es", tonumber(e))
		Spring.SetTeamResource(teamID, "e",  0)
		Spring.AddTeamResource(teamID, "e",  tonumber(e))
	end
end

--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

function gadget:GameStart()
	if #Spring.GetAllUnits() > 0 then return end

	local gaiaTeamID = Spring.GetGaiaTeamID()
	local teams      = Spring.GetTeamList()

	for i = 1, #teams do
		local teamID = teams[i]
		if teamID ~= gaiaTeamID then
			allNonGaiaTeams[#allNonGaiaTeams + 1] = teamID
			if IsTeamAI(teamID) then
				-- AI doesn't send a message so mark as chosen immediately so it
				-- doesn't block the early-advance check.
				factionChosen[teamID] = true
			else
				humanTeams[#humanTeams + 1] = teamID
			end
			SetStartResources(teamID)
		end
	end

	-- Fetch the (already loaded, validated and partitioned) start spots from
	-- game_start_spots.lua before broadcasting phase, so the game rules params
	-- are ready when widgets first read them.
	if GG.StartSpots then
		local spots, ffa = GG.StartSpots.Get()
		if spots and #spots > 0 then
			mapSpots     = spots
			isFFA        = ffa
			usePlacement = not skipPlacement
		end
	else
		Spring.Echo("[Game Spawn] GG.StartSpots missing (game_start_spots.lua not loaded?) — skipping placement phase")
	end

	-- The lobby set start boxes ("choose in game"): the placement phase has
	-- each team pick a position inside its box instead of one of the spots.
	-- With fixed or random positions from the lobby, the spots are used.
	if not skipPlacement and Game.startPosType == 2 and ReadStartBoxes() then
		placementMode = "boxes"
		usePlacement  = true
	end
	Spring.SetGameRulesParam("placementMode", placementMode)

	-- Faction chooser skipped: lock in the lobby's side for every team (AI
	-- included) and let the faction phase end on the first game frame.  A team
	-- with no usable lobby side is left unset and gets a random faction there.
	if skipFaction then
		for _, teamID in ipairs(allNonGaiaTeams) do
			local startUnit = LobbyStartUnit(teamID)
			if startUnit then
				Spring.SetTeamRulesParam(teamID, "startUnit", UnitDefNames[startUnit].id, ACCESS_LEVEL)
			else
				Spring.Echo("[Game Spawn] Team " .. teamID .. " has no lobby faction — will be random")
			end
			factionChosen[teamID] = true
		end
	end

	-- Broadcast initial phase state
	factionDeadline = skipFaction and 0 or CHOICE_TIMEOUT_FRAMES
	Spring.SetGameRulesParam("phase",               "faction")
	Spring.SetGameRulesParam("factionDeadlineFrame", factionDeadline)
	Spring.SetGameRulesParam("placementDeadlineFrame", 0)

	Spring.Echo("[Game Spawn] Phase: faction  deadline=" .. factionDeadline)
	Spring.Echo("[Game Spawn] Human teams=" .. #humanTeams ..
			            "  AI teams=" .. (#allNonGaiaTeams - #humanTeams) ..
			            "  usePlacement=" .. tostring(usePlacement) ..
			            "  placementMode=" .. placementMode ..
			            "  skipFaction=" .. tostring(skipFaction) ..
			            "  skipPlacement=" .. tostring(skipPlacement) ..
			            (isMission and ("  Coilbox mission=" .. modOptions.coilbox_mission) or ""))

	-- Edge case: all-AI game, advance faction immediately
	if #humanTeams == 0 then
		pendingFactionAdvance = true
	end
end

--------------------------------------------------------------------------------

-- The team a message speaks for: the sender's, unless the sender is a
-- spectator. (A spectator has a team number too, usually 0, so without this a
-- spectator's message would be taken as that team's choice.)
local function SenderTeam(playerID)
	local _, _, spectator, teamID = Spring.GetPlayerInfo(playerID, false)
	if spectator or not teamID then
		return nil
	end
	return teamID
end

function gadget:RecvLuaMsg(msg, playerID)
	local firstByte = msg:sub(1, 1)

	-- ── Faction choice ────────────────────────────────────────────────────────
	if firstByte == FACTION_BYTE then
		if phase ~= "faction" or skipFaction then return end

		local commDefID = tonumber(msg:sub(2) or "-1")
		if not validStartComm[commDefID] then return end

		local teamID = SenderTeam(playerID)
		if not teamID then return end   -- a spectator has no say
		Spring.SetTeamRulesParam(teamID, "startUnit", commDefID, ACCESS_LEVEL)
		factionChosen[teamID] = true
		Spring.Echo("[Game Spawn] Stored faction for team " .. teamID .. ": defID " .. commDefID)

		if CheckAllFactionChosen() then
			pendingFactionAdvance = true
		end

		-- ── Position in a start box (tentative) ──────────────────────────────────
	elseif firstByte == BOX_BYTE then
		if phase ~= "placement" then return end

		local sx, sz = msg:match("^.(%-?%d+%.?%d*) (%-?%d+%.?%d*)$")
		local x, z = tonumber(sx), tonumber(sz)
		if not x or not z then return end

		local teamID = SenderTeam(playerID)
		if not teamID then return end   -- a spectator has no say
		if placementConfirmed[teamID] then return end   -- already locked
		if placementMode == "boxes" then
			if not InTeamStartBox(teamID, x, z) then return end
		else
			-- inside the zone of the spot the team has selected
			local spotIdx = selectedSpots[teamID]
			if not spotIdx or not GG.StartSpots or not GG.StartSpots.InZone(spotIdx, x, z) then return end
		end

		SetBoxPos(teamID, x, z)

		-- ── Spot selection (tentative) ────────────────────────────────────────────
	elseif firstByte == SELECT_BYTE then
		if phase ~= "placement" or placementMode ~= "spots" then return end
		if spotsAssigned then return end   -- free-for-all: the game hands the spots out

		local spotIdx = tonumber(msg:sub(2) or "0")
		if not spotIdx or not mapSpots[spotIdx] then return end

		local teamID = SenderTeam(playerID)
		if not teamID then return end   -- a spectator has no say
		if placementConfirmed[teamID] then return end   -- already locked

		local _, _, _, _, _, allyID = Spring.GetTeamInfo(teamID)
		local spot = mapSpots[spotIdx]

		-- Validate side (no crossing into enemy territory)
		if not isFFA and spot.allyteam ~= allyID then return end

		-- Claim rules:
		--   • A free spot can always be claimed.
		--   • A spot already claimed by this team is a no-op re-select (allowed).
		--   • A spot claimed by *another* team is normally rejected (first-claim
		--     wins) — UNLESS this team has no free same-side spot left, in which
		--     case sharing is permitted so overflow players aren't stranded.
		if not ClaimHas(spotIdx, teamID) and ClaimCount(spotIdx) > 0 then
			if FreeSameSideSpots(allyID, teamID) > 0 then return end
			-- else: sharing fallback — allow the claim to stack
		end

		-- Release previous tentative claim
		local prev = selectedSpots[teamID]
		if prev and ClaimHas(prev, teamID) then
			ClaimRemove(prev, teamID)
			Spring.SetTeamRulesParam(teamID, "claimedSpot", -1, ALLIED)
		end

		if prev ~= spotIdx then
			ClearBoxPos(teamID)   -- a position picked in the old spot's zone
		end
		ClaimAdd(spotIdx, teamID)
		selectedSpots[teamID] = spotIdx
		Spring.SetTeamRulesParam(teamID, "claimedSpot",  spotIdx, ALLIED)
		Spring.SetTeamRulesParam(teamID, "selectedSpot", spotIdx, ALLIED)

		-- ── Placement confirm ─────────────────────────────────────────────────────
	elseif firstByte == CONFIRM_BYTE then
		if phase ~= "placement" then return end

		local teamID = SenderTeam(playerID)
		if not teamID then return end   -- a spectator has no say
		if placementConfirmed[teamID] then return end

		if placementMode == "boxes" then
			if not boxPos[teamID] then return end   -- must pick before confirming
			ConfirmBoxPos(teamID)
			Spring.Echo("[Game Spawn] Team " .. teamID .. " confirmed its start position")
			if CheckAllPlacementConfirmed() then
				pendingPlacementAdvance = true
			end
			return
		end

		local spotIdx = selectedSpots[teamID]
		if not spotIdx then return end   -- must select before confirming

		confirmedSpots[teamID] = spotIdx
		placementConfirmed[teamID] = true
		Spring.SetTeamRulesParam(teamID, "confirmedSpot", spotIdx, ALLIED)
		Spring.Echo("[Game Spawn] Team " .. teamID .. " confirmed spot " .. spotIdx)

		if CheckAllPlacementConfirmed() then
			pendingPlacementAdvance = true
		end
	end
end

--------------------------------------------------------------------------------

function gadget:GameFrame(n)
	-- ── Faction phase ─────────────────────────────────────────────────────────
	if phase == "faction" then

		-- All humans chose: collapse deadline to n + 3 s
		if pendingFactionAdvance then
			pendingFactionAdvance = false
			local target = n + ADVANCE_FRAMES
			if target < factionDeadline then
				factionDeadline = target
				Spring.SetGameRulesParam("factionDeadlineFrame", factionDeadline)
				Spring.Echo("[Game Spawn] All factions chosen — new deadline: frame " .. factionDeadline)
			end
		end

		if n >= factionDeadline then
			-- Force random for any team that never chose
			for _, teamID in ipairs(allNonGaiaTeams) do
				if not Spring.GetTeamRulesParam(teamID, "startUnit") then
					Spring.Echo("[Game Spawn] Team " .. teamID .. " timed out — forcing random faction")
					local forced = factionDefComms[math.random(0, 1)]
					Spring.SetTeamRulesParam(teamID, "startUnit", UnitDefNames[forced].id, ACCESS_LEVEL)
				end
			end

			if usePlacement then
				-- Advance to placement phase
				phase           = "placement"
				placementDeadline = n + PLACEMENT_TIMEOUT_FRAMES
				Spring.SetGameRulesParam("phase",                "placement")
				Spring.SetGameRulesParam("placementDeadlineFrame", placementDeadline)
				Spring.Echo("[Game Spawn] Phase: placement  deadline=" .. placementDeadline)

				if placementMode == "boxes" then
					for _, teamID in ipairs(allNonGaiaTeams) do
						if IsTeamAI(teamID) then
							-- an AI cannot click: a random position in its box, at once
							local x, z = RandomBoxPos(teamID)
							if x then
								SetBoxPos(teamID, x, z)
							end
							ConfirmBoxPos(teamID)
						end
					end
				end

				-- Free-for-all: the game hands the spots out, spread as evenly
				-- over the map as they allow.  A player only picks where in
				-- the spot's zone to start.
				if placementMode == "spots" and isFFA and GG.StartSpots and GG.StartSpots.AssignFFA then
					local given = GG.StartSpots.AssignFFA(allNonGaiaTeams)
					spotsAssigned = true
					Spring.SetGameRulesParam("spotsAssigned", 1)
					for _, teamID in ipairs(allNonGaiaTeams) do
						local spotIdx = given[teamID]
						if spotIdx then
							if IsTeamAI(teamID) then
								AssignSpot(teamID, spotIdx)
								placementConfirmed[teamID] = true
							else
								GiveSpot(teamID, spotIdx)
								Spring.Echo("[Game Spawn] Gave spot " .. spotIdx .. " to team " .. teamID)
							end
						end
					end
				end

				-- AI teams: auto-place and confirm immediately
				for _, teamID in ipairs(allNonGaiaTeams) do
					if placementMode == "spots" and IsTeamAI(teamID) and not placementConfirmed[teamID] then
						local spotIdx = AutoSelectSpot(teamID)
						if spotIdx then
							AssignSpot(teamID, spotIdx)
						end
						placementConfirmed[teamID] = true
					end
				end

				-- Edge case: no human teams (or all confirmed somehow)
				if CheckAllPlacementConfirmed() then
					pendingPlacementAdvance = true
				end
			else
				-- No map spots, or placement skipped by modoption — spawn at
				-- engine-assigned positions immediately
				for _, teamID in ipairs(allNonGaiaTeams) do
					SpawnStartUnit(teamID, nil, nil)
				end
				phase = "done"
				Spring.SetGameRulesParam("phase", "done")
			end
		end

		-- ── Placement phase ───────────────────────────────────────────────────────
	elseif phase == "placement" then

		-- All humans confirmed: collapse deadline to n + 3 s
		if pendingPlacementAdvance then
			pendingPlacementAdvance = false
			local target = n + ADVANCE_FRAMES
			if target < placementDeadline then
				placementDeadline = target
				Spring.SetGameRulesParam("placementDeadlineFrame", placementDeadline)
				Spring.Echo("[Game Spawn] All placements confirmed — new deadline: frame " .. placementDeadline)
			end
		end

		if n >= placementDeadline and placementMode == "boxes" then
			-- A player who did not confirm starts at the position they picked;
			-- one who picked none gets a random one in the box.
			for _, teamID in ipairs(humanTeams) do
				if not placementConfirmed[teamID] then
					if not boxPos[teamID] then
						Spring.Echo("[Game Spawn] Team " .. teamID .. " placement timed out — auto-placing")
						local x, z = RandomBoxPos(teamID)
						if x then
							SetBoxPos(teamID, x, z)
						end
					end
					ConfirmBoxPos(teamID)
				end
			end

			-- A team without a position (no box, and none picked) starts where
			-- the engine put it.
			local placed = {}
			for _, teamID in ipairs(allNonGaiaTeams) do
				local pos = boxPos[teamID]
				if pos then
					local x, z = SeparateFrom(pos[1], pos[2], placed)
					placed[#placed + 1] = { x, z }
					SpawnStartUnit(teamID, x, z)
				else
					SpawnStartUnit(teamID, nil, nil)
				end
			end

			phase = "done"
			Spring.SetGameRulesParam("phase", "done")

		elseif n >= placementDeadline then
			-- Auto-place any human team that hasn't confirmed
			for _, teamID in ipairs(humanTeams) do
				if not placementConfirmed[teamID] then
					Spring.Echo("[Game Spawn] Team " .. teamID .. " placement timed out — auto-placing")
					-- the spot it had selected (or was given) stands, and so
					-- does a position it picked there; otherwise the best
					-- spot left
					local spotIdx = selectedSpots[teamID] or AutoSelectSpot(teamID)
					if spotIdx then
						AssignSpot(teamID, spotIdx)
					end
					placementConfirmed[teamID] = true
				end
			end

			-- Group teams by their confirmed spot so shared spots can be spread out.
			local spotTeams  = {}   -- spotIdx → { teamID, ... }
			local noSpotTeams = {}  -- teams with no placement (engine fallback)
			for _, teamID in ipairs(allNonGaiaTeams) do
				local spotIdx = confirmedSpots[teamID]
				if spotIdx and mapSpots[spotIdx] then
					local list = spotTeams[spotIdx]
					if not list then list = {}; spotTeams[spotIdx] = list end
					list[#list + 1] = teamID
				else
					noSpotTeams[#noSpotTeams + 1] = teamID
				end
			end

			-- Spawn placed teams.  A team that picked a position inside its
			-- spot's zone starts there.  Otherwise a single occupant starts at
			-- the spot centre, and those sharing a spot are spread evenly around
			-- a small ring so the commanders don't stack on top of each other.
			local SHARE_RADIUS = 96   -- elmos between ring centre and each commander
			local spotOrder = {}
			for spotIdx in pairs(spotTeams) do spotOrder[#spotOrder + 1] = spotIdx end
			table.sort(spotOrder)
			for _, spotIdx in ipairs(spotOrder) do
				local teamList = spotTeams[spotIdx]
				local spot = mapSpots[spotIdx]
				local placed = {}
				local r = SHARE_RADIUS + 24 * (#teamList - 2)   -- widen slightly for 3+
				for k, teamID in ipairs(teamList) do
					local x, z
					local pos = boxPos[teamID]
					if pos and GG.StartSpots and GG.StartSpots.InZone(spotIdx, pos[1], pos[2]) then
						x, z = pos[1], pos[2]
					elseif #teamList == 1 then
						x, z = spot.x, spot.z
					else
						local ang = (k - 1) / #teamList * 2 * math.pi
						x, z = spot.x + r * math.cos(ang), spot.z + r * math.sin(ang)
					end
					x, z = SeparateFrom(x, z, placed)
					placed[#placed + 1] = { x, z }
					SpawnStartUnit(teamID, x, z)
				end
			end

			-- Any team without a placement falls back to its engine start position.
			for _, teamID in ipairs(noSpotTeams) do
				SpawnStartUnit(teamID, nil, nil)
			end

			phase = "done"
			Spring.SetGameRulesParam("phase", "done")
		end
	end
end