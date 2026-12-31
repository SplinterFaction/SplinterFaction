--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
--
--  Start placement of the RmlUi HUD: after the faction choice, each player
--  picks a start spot and confirms it.
--
--  The map's spots are shown as numbered markers over the ground and again on
--  the minimap; both can be clicked. A panel at the bottom says what to do,
--  counts down, and holds the confirm button. The markers over the ground and
--  the panel are RmlUi; the minimap markers are drawn with gl inside the
--  engine's minimap, where RmlUi cannot draw.
--
--  Each spot is the middle of a zone. Once a spot is selected its zone is
--  ringed on the ground and on the minimap, and a click inside it picks where
--  in the zone the commander starts (the spot itself, if none is picked). In
--  a free-for-all the game hands the spots out: the player's own is already
--  selected and only the position inside its zone is theirs to pick. See
--  "start zones" below.
--
--  This widget also hides the rest of the interface for the whole pregame flow
--  (the faction phase included); see "pregame UI hiding" below.
--
--  When the lobby set start boxes ("choose in game") there are no spots to
--  pick from: each allyteam's box is drawn on the ground and on the minimap,
--  and a click anywhere inside the player's own box, on either, picks that
--  position. See "start boxes" below.
--
--  One more case: start boxes from the lobby with placement skipped (the
--  "Skip Start Placement" modoption, or a Coilbox mission). Then the engine
--  asks for the position itself, before the game begins, and draws nothing to
--  go by: the boxes and the positions picked so far are shown here, while
--  that lasts. See "the engine's own step" below.
--
--  Phase protocol (game rules params written by game_spawn.lua):
--    "phase"                  "faction" | "placement" | "done"
--    "placementMode"          "spots" | "boxes"
--    "placementDeadlineFrame"  frame number of the placement deadline
--    "spotCount"               total number of spots
--    "isFFA"                   1 = all spots open to all, 0 = sided
--    "spot_N_x"                world X for spot N (1-based)
--    "spot_N_z"                world Z for spot N
--    "spot_N_at"               allyteam owner (-1 = all in FFA)
--    "spot_N_r"                radius of spot N's zone
--    "spotsAssigned"           1 = the game handed the spots out (free-for-all)
--    "startVoidWater"          1 = voidwater map (for the zone test)
--    "spotclaim_N"             teamID that claimed spot N, or -1
--
--  Team rules params (allied-only, as the spot claims are), in "boxes" mode
--  and for a position picked inside a spot's zone:
--    "placeX", "placeZ"        the position the team picked (-1 = none)
--    "placeConfirmed"          1 once it confirmed
--
--  Messages sent to the game_spawn gadget with SendLuaRulesMsg:
--    "\139" .. spotIdx         tentative spot selection
--    "\141" .. x .. " " .. z   tentative position, in the start box or in the selected spot's zone
--    "\140"                    confirm placement
--
--  Replaces gui_static_placement.lua (kept in Widgets/disabled/). The reading
--  of the game's state and the minimap picking are carried over unchanged.
--
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

function widget:GetInfo()
	return {
		name    = "Bastion Start Placement",
		previousNames = {"Start Placement"},
		desc    = "Pregame start position choice (RmlUi)",
		author  = "SplinterFaction Team",
		date    = "2026-10-13",
		license = "GNU GPL, v2 or later",
		layer   = 1900, -- below the faction chooser (2000), above everything else
		enabled = true,
	}
end

--------------------------------------------------------------------------------
-- config
--------------------------------------------------------------------------------

local DOCUMENT_PATH = "LuaUI/rml/placement.rml"

-- must match game_spawn.lua
local SELECT_BYTE  = "\139"
local CONFIRM_BYTE = "\140"
local BOX_BYTE     = "\141"

-- must match #placement in placement.rml
local PANEL_WIDTH  = 560
local PANEL_HEIGHT = 96
local PANEL_BOTTOM = 28 -- gap to the bottom of the screen

-- how far a marker reaches from its spot, in dp (the panel stands above the
-- pin); a spot this far off screen still has its marker shown
local MARKER_REACH = 160

local MMARK_SIZE     = 11   -- half-size of a minimap marker, in dp
local MMARK_PICK_PAD = 1.75 -- click and hover reach on the minimap, as a multiple of that

local COUNTDOWN_BEEP_AT = 10
local PLACEMENT_SECONDS = 30 -- seconds the full bar stands for

local LAYOUT_ID = "placement" -- same as the old widget, so a saved position carries over

--------------------------------------------------------------------------------
-- Pregame UI hiding
--
-- While the pregame flow runs (phase "faction" or "placement") every other
-- widget's draw + mouse callins are stashed and stripped, leaving only the
-- faction chooser, this widget, the api/service widgets and the engine
-- minimap on screen.  Everything is restored the moment the phase ends, and
-- again from Shutdown as a safety net.
--
-- Callin-stripping is used instead of widgetHandler:DisableWidget on purpose:
-- Disable/Enable persists to the widget order config, so a crash mid-pregame
-- would leave the whole UI disabled on the next launch.  Stripped callins
-- live only in this widget's memory and reset with any luaui reload.
--
-- That covers what is drawn with gl. The RmlUi panels are not drawn from a
-- call-in, so they are told through WG.HudPregame instead: each hides its
-- document while that is set (hud.FollowGuiHidden). The windows a player
-- opens on purpose (game menu, options, keybinds, widget list) stay usable.
--------------------------------------------------------------------------------

local HIDE_REST_OF_UI  = true
local KEEP_LAYER_ABOVE = 1800   -- keeps the faction chooser (2000) and this (1900)

-- Widgets whose name matches any of these Lua patterns are never hidden.
local KEEP_NAME_PATTERNS = {
	"^API", "^api",                -- api_* service widgets (shapes, layout, trackers)
	"GUI Shader", "[Gg]uishader",  -- panel blur must keep running
	"[Cc]hat", "[Cc]onsole",       -- pregame chat still matters in multiplayer
	"[Ff]action",                  -- faction chooser, whatever its exact name
}

-- Callins removed from hidden widgets.  The draw set makes them invisible;
-- the mouse/IsAbove/GetTooltip set stops invisible panels from eating clicks.
local STRIP_CALLINS = {
	"DrawScreen", "DrawScreenEffects", "DrawScreenPost",
	"DrawWorld", "DrawWorldPreUnit", "DrawInMiniMap", "DrawInMiniMapBackground",
	"MousePress", "MouseMove", "MouseWheel", "IsAbove", "GetTooltip",
}

--------------------------------------------------------------------------------
-- minimap marker colors, by the same states as the markers over the ground
--------------------------------------------------------------------------------

-- Each minimap marker is the ground marker's panel in small: a dark square
-- with a 1px border, ember corner brackets, a coloured line along its foot
-- and the spot's number. Colours are the Bastion palette, as in placement.rml:
--   bracket  the corner brackets       accent  the line (the status colour)
--   border   the square's edge         fill    the square
--   alpha    the whole marker's opacity (the other side's spots are faded)
local function Hex(hex, a)
	return {
		tonumber(hex:sub(2, 3), 16) / 255,
		tonumber(hex:sub(4, 5), 16) / 255,
		tonumber(hex:sub(6, 7), 16) / 255,
		a or 1,
	}
end

local MM_FILL       = Hex("#0b0e12", 0.88)
local MM_FILL_HOT   = Hex("#1a222b", 0.94)
local MM_BORDER     = Hex("#232d38")
local MM_NUMBER     = Hex("#f0f4f8")

local MINIMAP_STYLE = {
	free = {bracket = Hex("#ff9b21"), accent = Hex("#6fdc8c")},
	mate = {bracket = Hex("#8593a1"), accent = Hex("#8593a1")},
	mine = {bracket = Hex("#5fd0e8"), accent = Hex("#5fd0e8")},
	done = {bracket = Hex("#6fdc8c"), accent = Hex("#6fdc8c"), border = Hex("#2c5a3b"), thick = true},
	foe  = {bracket = Hex("#ff5a4f"), accent = Hex("#ff5a4f"), alpha = 0.6},
	hot  = {bracket = Hex("#ffb04d"), accent = Hex("#ff9b21"), border = Hex("#ff9b21"), fill = MM_FILL_HOT, thick = true},
}

--------------------------------------------------------------------------------
-- speedups and state
--------------------------------------------------------------------------------

local spGetViewGeometry   = Spring.GetViewGeometry
local spGetMouseState     = Spring.GetMouseState
local spPlaySoundFile     = Spring.PlaySoundFile
local spSendLuaRulesMsg   = Spring.SendLuaRulesMsg
local spGetGameRulesParam = Spring.GetGameRulesParam
local spGetTeamRulesParam = Spring.GetTeamRulesParam
local spWorldToScreenCoords = Spring.WorldToScreenCoords
local spGetGroundHeight   = Spring.GetGroundHeight
local spTraceScreenRay    = Spring.TraceScreenRay
local spIsAboveMiniMap     = Spring.IsAboveMiniMap
local spGetMiniMapGeometry = Spring.GetMiniMapGeometry
local spGetMiniMapRotation = Spring.GetMiniMapRotation   -- nil on older engines

local mapSizeX = Game.mapSizeX
local mapSizeZ = Game.mapSizeZ

local hud
local document
local view

local vsx, vsy    = spGetViewGeometry()
local widgetScale = 1             -- pixels per dp
local active      = false         -- true once the placement phase has begun
local gameStarted = false

local myTeamID     = Spring.GetMyTeamID()
local myAllyTeamID = Spring.GetMyAllyTeamID()
local isSpectator  = false
local isFFA        = false

local spots     = {}   -- i -> {x, z, allyteam}
local spotCount = 0

local claimCount   = {}   -- i -> number of allied teams claiming spot i (0/nil = none visible)
local claimMine    = {}   -- i -> true if my own team claims spot i
local spotNames    = {}   -- i -> RML of the names of the teams that picked spot i (nil = none visible)
local pickCount    = {}   -- i -> number of teams seen picking spot i (allies, or all for a spectator)
local spotNameCount = {}  -- i -> number of names listed on spot i's marker (nil = none)
local hoveredSpot  = nil  -- index or nil; under the mouse over the ground or on the minimap
local markerHover  = nil  -- index of the ground marker under the mouse (told by RmlUi)
local lastHoveredSpot = nil
local mySelected   = nil  -- server-acknowledged selected spot index
local myConfirmed  = nil  -- server-acknowledged confirmed spot index
local localPending = nil  -- local pending index (waiting for server ack)
local shareMode    = false -- true when no free same-side spots remain (overflow)
local confirmed    = false -- the player has confirmed a spot
local spotsAssigned = false -- free-for-all: the game handed the spots out
local voidWater    = false -- voidwater map (for the zone test)
local zonePicks    = {}    -- teamID -> {x, z, r, g, b}: positions picked inside zones that can be seen
local ZoneOK       = VFS.Include("LuaRules/Configs/start_zone.lua")

-- "boxes" mode (the lobby set start boxes)
local mode      = "spots" -- "spots" | "boxes", from the game rules param "placementMode"
local boxes     = {}      -- list of {allyteam, x1, z1, x2, z2, mine, color = {r, g, b}}
local myBox     = nil     -- the player's own, or nil (none set: the whole map)
local picks     = {}      -- teamID -> {x, z, confirmed, name, color}: positions that can be seen
local pickOrder = {}      -- the teamIDs in picks, sorted
local pickSignature = ""  -- the teams the markers were made for
local engineStep = false  -- showing the boxes for the engine's own step, before the game begins

local secondsLeft    = PLACEMENT_SECONDS
local lastBeepSecond = nil

-- a plain gl font for the numbers on the minimap markers
local minimapFont

local function PlayHoverSound()  spPlaySoundFile("hover",     1.0, "ui") end
local function PlayClickSound()  spPlaySoundFile("leftclick", 1.0, "ui") end

--------------------------------------------------------------------------------
-- the game's state (carried over)
--------------------------------------------------------------------------------

local function LoadSpots()
	spotCount = math.floor(spGetGameRulesParam("spotCount") or 0)
	isFFA     = (spGetGameRulesParam("isFFA") or 0) == 1

	spots = {}
	for i = 1, spotCount do
		local x  = spGetGameRulesParam("spot_" .. i .. "_x")
		local z  = spGetGameRulesParam("spot_" .. i .. "_z")
		local at = spGetGameRulesParam("spot_" .. i .. "_at")
		if x and z then
			spots[i] = { x = x, z = z, allyteam = at or -1, r = spGetGameRulesParam("spot_" .. i .. "_r") or 0 }
		end
	end
	spotsAssigned = (spGetGameRulesParam("spotsAssigned") or 0) == 1
	voidWater     = (spGetGameRulesParam("startVoidWater") or 0) == 1

	Spring.Echo("[Placement] Loaded " .. spotCount .. " spots  isFFA=" .. tostring(isFFA))
end

local function UpdateClaimCache()
	-- Only read claims for teams on our own side.  Claim params are allied-only
	-- (SetTeamRulesParam with {allied=true}), so enemy claims are invisible here,
	-- which is the desired behaviour.  Spectators see all teams' params regardless.
	-- Because all sharers of a same-side spot are allied, the counts we build here
	-- are the true occupancy of every spot we care about.
	claimCount = {}
	claimMine  = {}
	local allyTeams = Spring.GetTeamList(myAllyTeamID) or {}
	for _, tID in ipairs(allyTeams) do
		local claimed = spGetTeamRulesParam(tID, "claimedSpot")
		if claimed and claimed ~= -1 then
			local si = math.floor(claimed)
			claimCount[si] = (claimCount[si] or 0) + 1
			if tID == myTeamID then claimMine[si] = true end
		end
	end

	-- Sharing becomes available once no same-side spot is free.  Spectators never
	-- place, so shareMode is irrelevant for them.
	if isSpectator then
		shareMode = false
	else
		local free = 0
		for i, spot in pairs(spots) do
			if (isFFA or spot.allyteam == myAllyTeamID) and not claimCount[i] then
				free = free + 1
			end
		end
		shareMode = (free == 0)
	end
end

-- The name shown for a team: its leader's, or the AI's for an AI team.
local function TeamName(teamID)
	local _, leader, _, isAI = Spring.GetTeamInfo(teamID, false)
	if isAI then
		local _, aiName, _, shortName = Spring.GetAIInfo(teamID)
		return aiName or shortName or "AI"
	end
	if leader and leader >= 0 then
		return (Spring.GetPlayerInfo(leader, false))
	end
	return nil
end

-- Who picked each spot, as RML ready for the marker: one name a line in the
-- team's color. A player sees allies' picks only (the claim params are
-- allied-only, so enemy picks could not be read anyway); a spectator sees
-- every team's.
local NAME_MAX_CHARS = 20 -- longer names are cut so the marker keeps its width

local function UpdateSpotNames()
	spotNames = {}
	pickCount = {}
	local teams = isSpectator and Spring.GetTeamList() or Spring.GetTeamList(myAllyTeamID) or {}
	local gaia = Spring.GetGaiaTeamID()
	local lines = {}
	for _, tID in ipairs(teams) do
		if tID ~= gaia then
			local claimed = spGetTeamRulesParam(tID, "claimedSpot")
			if claimed and claimed ~= -1 then
				local si = math.floor(claimed)
				pickCount[si] = (pickCount[si] or 0) + 1
				local name = TeamName(tID)
				if name then
					if #name > NAME_MAX_CHARS then
						name = name:sub(1, NAME_MAX_CHARS - 2) .. ".."
					end
					local r, g, b = Spring.GetTeamColor(tID)
					lines[si] = lines[si] or {}
					lines[si][#lines[si] + 1] = string.format('<div class="who" style="color: %s;">%s</div>',
						hud.ReadableColor(r, g, b), hud.Escape(name))
				end
			end
		end
	end
	spotNameCount = {}
	for si, list in pairs(lines) do
		spotNames[si] = table.concat(list)
		spotNameCount[si] = #list
	end
end

local function UpdateServerState()
	mySelected  = spGetTeamRulesParam(myTeamID, "selectedSpot")
	myConfirmed = spGetTeamRulesParam(myTeamID, "confirmedSpot")
	if myConfirmed then
		confirmed = true
	end
end

local function SpotOnMySide(i)
	local spot = spots[i]
	if spotsAssigned then
		-- the game handed the spots out: only the player's own is theirs
		return spot ~= nil and mySelected == i
	end
	return spot ~= nil and (isFFA or spot.allyteam == myAllyTeamID)
end

local function SpotSelectable(i)
	if not SpotOnMySide(i) then return false end
	-- Selectable when: unclaimed, already mine, or (share mode) any same-side
	-- spot even if a teammate holds it.
	local occupied = (claimCount[i] or 0) > 0
	return (not occupied) or claimMine[i] or shareMode
end

local function TrySelectSpot(i)
	if spotsAssigned then return end   -- nothing to choose between
	if SpotSelectable(i) then
		PlayClickSound()
		localPending = i
		spSendLuaRulesMsg(SELECT_BYTE .. i)
	end
end

--------------------------------------------------------------------------------
-- minimap (carried over)
--------------------------------------------------------------------------------

-- World (x,z) -> minimap pixel coords (origin bottom-left) for use inside
-- DrawInMiniMap, whose default transform is minimap pixels.  Handles engine
-- minimap rotation when the query API exists: exact for 0 and 180 degrees;
-- 90/270 use the same rotate-around-center math and are best-effort until
-- verified in-game (clicks are unaffected either way, see MinimapPickSpot).
local function WorldToMinimapPx(wx, wz, sx, sy)
	local u = wx / mapSizeX
	local v = wz / mapSizeZ
	local rot = spGetMiniMapRotation and spGetMiniMapRotation() or 0
	if rot ~= 0 then
		local cu, cv = u - 0.5, v - 0.5
		local c, s   = math.cos(rot), math.sin(rot)
		u = 0.5 + c * cu - s * cv
		v = 0.5 + s * cu + c * cv
	end
	return math.floor(u * sx), math.floor(sy - v * sy)
end

-- Screen (x,y) -> nearest spot index when the mouse is over the minimap and
-- within pick range of a spot, else nil.  TraceScreenRay(useMinimap=true)
-- lets the engine do the minimap->world mapping, so rotation and dual-screen
-- minimap layouts are handled by the engine for the click path.
local function MinimapPickSpot(x, y)
	if not (spIsAboveMiniMap and spIsAboveMiniMap(x, y)) then return nil end
	local _, coords = spTraceScreenRay(x, y, true, true)
	if type(coords) ~= "table" then return nil end
	local wx, wz = coords[1], coords[3]

	-- Pick radius: the marker's on-minimap pixel size converted to world units.
	local _, _, mmW, mmH = spGetMiniMapGeometry()
	if not mmW or mmW <= 0 or not mmH or mmH <= 0 then return nil end
	local worldPerPx = math.max(mapSizeX / mmW, mapSizeZ / mmH)
	local radius     = math.floor(MMARK_SIZE * widgetScale) * MMARK_PICK_PAD * worldPerPx

	local best, bestD2 = nil, radius * radius
	for i, spot in pairs(spots) do
		local dx, dz = spot.x - wx, spot.z - wz
		local d2 = dx * dx + dz * dz
		if d2 <= bestD2 then best, bestD2 = i, d2 end
	end
	return best
end

--------------------------------------------------------------------------------
-- start boxes
--
-- The lobby's boxes come from the engine (Spring.GetAllyTeamStartBox), the
-- positions picked in them from team rules params. A player sees their
-- allies' picks only; a spectator sees every team's.
--------------------------------------------------------------------------------

local BOX_OWN   = {0.435, 0.863, 0.549} -- #6fdc8c, as an open spot
local BOX_OTHER = {1.000, 0.353, 0.310} -- #ff5a4f, as the other side's spots
local BOX_EDGE  = 14                    -- width of a box's edge on the ground, in elmos

local function LoadBoxes()
	boxes, myBox = {}, nil
	local gaiaAlly = select(6, Spring.GetTeamInfo(Spring.GetGaiaTeamID(), false))
	for _, allyID in ipairs(Spring.GetAllyTeamList()) do
		local teams = Spring.GetTeamList(allyID) or {}
		local x1, z1, x2, z2 = Spring.GetAllyTeamStartBox(allyID)
		if allyID ~= gaiaAlly and #teams > 0 and x1 and x2 > x1 and z2 > z1
				and not (x1 <= 0 and z1 <= 0 and x2 >= mapSizeX and z2 >= mapSizeZ) then
			local box = {allyteam = allyID, x1 = x1, z1 = z1, x2 = x2, z2 = z2}
			box.mine = not isSpectator and allyID == myAllyTeamID
			if isSpectator then
				-- a spectator has no side: each box in its first team's color
				local r, g, b = Spring.GetTeamColor(teams[1])
				box.color = {r, g, b}
			else
				box.color = box.mine and BOX_OWN or BOX_OTHER
			end
			boxes[#boxes + 1] = box
			if box.mine then
				myBox = box
			end
		end
	end
	Spring.Echo("[Placement] Start boxes: " .. #boxes)
end

-- whether the player may start at (x, z): inside their box, or anywhere on
-- the map when their side has none
local function InMyBox(x, z)
	if myBox then
		return x >= myBox.x1 and x <= myBox.x2 and z >= myBox.z1 and z <= myBox.z2
	end
	return x >= 0 and x <= mapSizeX and z >= 0 and z <= mapSizeZ
end

-- The point of the map under a screen position, on the ground or through the
-- minimap, or nil.
local function WorldAt(x, y)
	local onMinimap = spIsAboveMiniMap and spIsAboveMiniMap(x, y)
	local _, coords = spTraceScreenRay(x, y, true, onMinimap and true or false)
	if type(coords) ~= "table" then
		return nil
	end
	return coords[1], coords[3]
end

local function UpdatePicks()
	picks, pickOrder = {}, {}
	local teams = isSpectator and Spring.GetTeamList() or Spring.GetTeamList(myAllyTeamID) or {}
	local gaia = Spring.GetGaiaTeamID()
	for _, tID in ipairs(teams) do
		local x, z
		if tID == gaia then
			-- none
		elseif engineStep then
			-- the engine's own step: the position it holds for the team, once
			-- one was clicked (until then it is off the map)
			local ex, ey, ez = Spring.GetTeamStartPosition(tID)
			if ex and ex > 0 and ez > 0 and ey > -500 then
				x, z = ex, ez
			end
		else
			x = spGetTeamRulesParam(tID, "placeX")
			z = x and spGetTeamRulesParam(tID, "placeZ")
		end
		if x and z then
			local name = TeamName(tID) or ("Team " .. tID)
			if #name > NAME_MAX_CHARS then
				name = name:sub(1, NAME_MAX_CHARS - 2) .. ".."
			end
			local r, g, b = Spring.GetTeamColor(tID)
			picks[tID] = {
				x = x, z = z,
				confirmed = not engineStep and spGetTeamRulesParam(tID, "placeConfirmed") == 1,
				name = name,
				color = hud.ReadableColor(r, g, b),
			}
			pickOrder[#pickOrder + 1] = tID
		end
	end
	table.sort(pickOrder)

	if engineStep then
		return
	end
	local mine = not isSpectator and picks[myTeamID]
	mySelected = mine and true or nil
	if mine and mine.confirmed then
		confirmed = true
	end
end

-- What a pick is to the local player, in the states of the spot markers.
local function PickState(tID)
	local pick = picks[tID]
	if engineStep then
		return (tID == myTeamID and not isSpectator) and "mine" or "mate"
	end
	if tID == myTeamID and not isSpectator then
		return (pick.confirmed or confirmed) and "done" or "mine"
	end
	return "mate"
end

local function PickStatus(tID)
	local pick = picks[tID]
	if engineStep then
		return (tID == myTeamID and not isSpectator) and "Your pick" or "Picked"
	end
	if tID == myTeamID and not isSpectator then
		return (pick.confirmed or confirmed) and "Confirmed" or "Your pick"
	end
	return pick.confirmed and "Ready" or "Choosing"
end

-- One marker for each pick, as the spot markers but with the name of who
-- picked there in place of a number. They never take the mouse: a click on
-- one is a click on the ground behind it.
local function PicksRML()
	local parts = {}
	for _, tID in ipairs(pickOrder) do
		local pick = picks[tID]
		parts[#parts + 1] = string.format(
			'<div id="p%d" class="spot pick hidden">' ..
				'<div class="card">' ..
					'<div class="bracket tl"/><div class="bracket br"/>' ..
					'<div class="head"><div id="p%d-status" class="status"/></div>' ..
					'<div class="rule"/>' ..
					'<div class="names"><div class="who" style="color: %s;">%s</div></div>' ..
				'</div>' ..
				'<div class="stem"/><div class="pin"/>' ..
			'</div>',
			tID, tID, pick.color, hud.Escape(pick.name))
	end
	return table.concat(parts)
end

--------------------------------------------------------------------------------
-- start zones
--
-- The zone of the spot the player has selected, and the positions picked
-- inside zones (the player's own and their allies'; a spectator sees all).
--------------------------------------------------------------------------------

local ZONE_MINE  = {0.373, 0.816, 0.910} -- #5fd0e8, as the player's own spot
local ZONE_DONE  = {0.435, 0.863, 0.549} -- #6fdc8c, as a confirmed spot
local ZONE_OPEN  = {0.435, 0.863, 0.549} -- the zones of the other spots that could be selected
local PICK_RING  = 40                     -- elmos; the ring drawn around a picked position

-- The spot whose zone the player may pick a position in, or nil.
local function MyZoneSpot()
	if isSpectator or mode ~= "spots" then return nil end
	local i = mySelected
	return i and spots[i] and spots[i].r > 0 and spots[i] or nil
end

-- May the player start at (x, z)?  Inside their selected spot's zone, on
-- ground that will do (the same test the game makes).
local function InMyZone(x, z)
	local spot = MyZoneSpot()
	return spot ~= nil and x ~= nil and ZoneOK(spot.x, spot.z, spot.r, x, z, voidWater)
end

local function UpdateZonePicks()
	zonePicks = {}
	local teams = isSpectator and Spring.GetTeamList() or Spring.GetTeamList(myAllyTeamID) or {}
	for _, tID in ipairs(teams) do
		local x = spGetTeamRulesParam(tID, "placeX")
		local z = x and spGetTeamRulesParam(tID, "placeZ")
		if x and z and x >= 0 and z >= 0 then
			local r, g, b = Spring.GetTeamColor(tID)
			zonePicks[tID] = { x = x, z = z, r = r, g = g, b = b }
		end
	end
end

--------------------------------------------------------------------------------
-- pregame UI hiding (carried over, plus the WG.HudPregame flag)
--------------------------------------------------------------------------------

local uiHidden       = false
local stashedCallins = {}   -- widget object -> { callinName -> fn }

local function ShouldKeepWidget(w)
	if w == widget then return true end
	local info  = w.whInfo or {}
	local name  = info.name or ""
	local layer = info.layer or 0
	if layer >= KEEP_LAYER_ABOVE then return true end
	for _, pat in ipairs(KEEP_NAME_PATTERNS) do
		if name:find(pat) then return true end
	end
	return false
end

local function SetUIHidden(hide)
	if not HIDE_REST_OF_UI or hide == uiHidden then return end
	-- the RmlUi panels have no draw call-in to strip: they hide themselves
	-- while this is set (hud.FollowGuiHidden)
	WG.HudPregame = hide or nil
	if not (widgetHandler.UpdateWidgetCallIn and widgetHandler.widgets) then
		-- Handler variant without per-callin control; leave the UI alone rather
		-- than touching persistent widget enabled state.
		return
	end
	uiHidden = hide

	if hide then
		for _, w in ipairs(widgetHandler.widgets) do
			if not ShouldKeepWidget(w) then
				local stash = nil
				for _, cname in ipairs(STRIP_CALLINS) do
					if w[cname] then
						stash = stash or {}
						stash[cname] = w[cname]
						w[cname] = nil
						widgetHandler:UpdateWidgetCallIn(cname, w)
					end
				end
				if stash then stashedCallins[w] = stash end
			end
		end
	else
		-- Only re-register callins for widgets that still exist; re-adding a
		-- callin for a widget that was removed while hidden would leave a
		-- zombie entry in the handler's callin lists.
		local present = {}
		for _, w in ipairs(widgetHandler.widgets) do present[w] = true end
		for w, stash in pairs(stashedCallins) do
			for cname, fn in pairs(stash) do
				-- Skip if the widget reassigned this callin itself meanwhile.
				if w[cname] == nil then
					w[cname] = fn
					if present[w] then
						widgetHandler:UpdateWidgetCallIn(cname, w)
					end
				end
			end
		end
		stashedCallins = {}
	end
end

--------------------------------------------------------------------------------
-- showing
--------------------------------------------------------------------------------

-- What a spot is to the local player: "done", "mine", "mate", "free" or
-- "foe", and whether it is lit by the mouse. Shared by the markers over the
-- ground and the ones on the minimap.
local function SpotState(i)
	if isSpectator then
		-- a spectator has no side: a spot is just open or taken
		return ((pickCount[i] or 0) > 0) and "mate" or "free", false
	end
	local spot   = spots[i]
	local count  = claimCount[i] or 0
	local mySide = SpotOnMySide(i)
	local hot    = (hoveredSpot == i) and not spotsAssigned
	if myConfirmed and myConfirmed == i then
		return "done", false
	elseif claimMine[i] then
		return "mine", false
	elseif count > 0 then
		-- Taken by a teammate. In share mode it is still a valid target
		-- (overflow players may stack onto it), so it lights up.
		return "mate", hot and mySide and shareMode
	elseif mySide then
		return "free", hot
	end
	-- the other side's: shown for reference, no claim state revealed
	return "foe", false
end

local STATES = {"done", "mine", "mate", "free", "foe"}

-- The small capitals on a marker's head, by state. A spot that is lit can be
-- clicked, so it says what a click does.
local function SpotStatus(state, hot)
	if state == "done" then return "Confirmed"
	elseif state == "mine" then return "Your pick"
	elseif state == "mate" then return hot and "Share" or "Taken"
	elseif state == "free" then return hot and "Select" or "Open"
	end
	return isFFA and "Other" or "Enemy"
end

-- Each marker: a pin on the ground, a stem, and above them a small panel with
-- the spot's number, its status and the names of whoever picked it.
local function SpotsRML()
	local parts = {}
	for i = 1, spotCount do
		if spots[i] then
			parts[#parts + 1] = string.format(
				'<div id="s%d" class="spot hidden" data-spot="%d">' ..
					'<div class="card">' ..
						'<div class="bracket tl"/><div class="bracket br"/>' ..
						'<div class="head"><div class="num">%d</div><div id="s%d-status" class="status"/></div>' ..
						'<div class="rule"/>' ..
						'<div id="s%d-names" class="names hidden"/>' ..
					'</div>' ..
					'<div class="stem"/><div class="pin"/>' ..
				'</div>',
				i, i, i, i, i)
		end
	end
	return table.concat(parts)
end

-- The marker's box on screen, in dp from its pin (must follow .card, .pin and
-- .who in placement.rml): the panel is CARD_HALF_W either side of the pin and
-- stands CARD_LIFT above it; its height is CARD_BASE_H plus CARD_NAMES_H and
-- NAME_LINE_H a name when it lists names.
local CARD_HALF_W  = 75
local CARD_LIFT    = 20
local CARD_BASE_H  = 39
local CARD_NAMES_H = 4
local NAME_LINE_H  = 17
local PIN_HALF     = 6
local MINIMAP_PAD  = 6  -- keep this clear around the minimap too (its frame)

-- The engine minimap's rectangle in top-down screen pixels, or nil when it is
-- not shown. (GetMiniMapGeometry measures y from the bottom of the screen.)
local function MinimapRect()
	if not spGetMiniMapGeometry then return nil end
	local x, y, w, h, minimized = spGetMiniMapGeometry()
	if not x or minimized or w <= 0 or h <= 0 then return nil end
	local pad = MINIMAP_PAD * widgetScale
	return x - pad, vsy - (y + h) - pad, x + w + pad, vsy - y + pad
end

-- True when the marker of spot i, with its pin at (px, py) top-down, would
-- cover any part of the minimap. RmlUi draws over the engine minimap, so such
-- a marker is hidden; the spot is still shown on the minimap itself.
local function MarkerOverMinimap(nameCount, px, py, mm)
	if not mm then return false end
	local s = widgetScale
	local height = CARD_BASE_H
	if nameCount then
		height = height + CARD_NAMES_H + NAME_LINE_H * nameCount
	end
	local left   = px - CARD_HALF_W * s
	local right  = px + CARD_HALF_W * s
	local top    = py - (CARD_LIFT + height) * s
	local bottom = py + PIN_HALF * s
	return right > mm[1] and left < mm[3] and bottom > mm[2] and top < mm[4]
end

local function RefreshSpots()
	local canPick = not confirmed and not isSpectator
	local margin = MARKER_REACH * widgetScale
	local mmLeft, mmTop, mmRight, mmBottom = MinimapRect()
	local mm = mmLeft and {mmLeft, mmTop, mmRight, mmBottom} or nil
	for i, spot in pairs(spots) do
		local id = "s" .. i
		local gy = spGetGroundHeight(spot.x, spot.z) or 0
		local sx, sy = spWorldToScreenCoords(spot.x, gy, spot.z)
		local visible = sx and sx > -margin and sx < vsx + margin and sy > -margin and sy < vsy + margin
			and not MarkerOverMinimap(spotNameCount[i], sx, vsy - sy, mm)
		view.SetClass(id, "hidden", not visible)
		if visible then
			view.SetStyle(id, "left", math.floor(sx) .. "px")
			view.SetStyle(id, "top", math.floor(vsy - sy) .. "px")
			local state, hot = SpotState(i)
			for _, name in ipairs(STATES) do
				view.SetClass(id, name, state == name)
			end
			view.SetClass(id, "hot", hot)
			view.SetClass(id, "can", canPick and SpotSelectable(i))
			view.SetText(id .. "-status", SpotStatus(state, hot))
			local names = spotNames[i]
			view.SetClass(id .. "-names", "hidden", names == nil)
			if names then
				view.SetText(id .. "-names", names)
			end
		end
	end
end

-- "boxes" mode: the markers of the picks that can be seen
local function RefreshPicks()
	local signature = table.concat(pickOrder, ",")
	for _, tID in ipairs(pickOrder) do
		signature = signature .. "|" .. picks[tID].name .. picks[tID].color
	end
	if signature ~= pickSignature then
		pickSignature = signature
		view.Element("spots").inner_rml = PicksRML()
		view.Forget()
	end
	local margin = MARKER_REACH * widgetScale
	local mmLeft, mmTop, mmRight, mmBottom = MinimapRect()
	local mm = mmLeft and {mmLeft, mmTop, mmRight, mmBottom} or nil
	for _, tID in ipairs(pickOrder) do
		local pick = picks[tID]
		local id = "p" .. tID
		local gy = spGetGroundHeight(pick.x, pick.z) or 0
		local sx, sy = spWorldToScreenCoords(pick.x, gy, pick.z)
		local visible = sx and sx > -margin and sx < vsx + margin and sy > -margin and sy < vsy + margin
			and not MarkerOverMinimap(1, sx, vsy - sy, mm)
		view.SetClass(id, "hidden", not visible)
		if visible then
			view.SetStyle(id, "left", math.floor(sx) .. "px")
			view.SetStyle(id, "top", math.floor(vsy - sy) .. "px")
			local state = PickState(tID)
			for _, name in ipairs(STATES) do
				view.SetClass(id, name, state == name)
			end
			view.SetText(id .. "-status", PickStatus(tID))
		end
	end
end

local function RefreshPanel()
	local title, quiet
	if isSpectator then
		title = "Players are choosing start positions"
	elseif confirmed then
		title = "Waiting for others..."
	elseif mode == "boxes" then
		if mySelected then
			title = "Start position picked. Confirm, or click to move it."
		elseif myBox then
			title, quiet = "Click inside your start box to pick a start position", true
		else
			title, quiet = "Click on the map to pick a start position", true
		end
	elseif mySelected and MyZoneSpot() then
		if zonePicks[myTeamID] then
			title = "Start position picked in spot " .. mySelected .. ". Confirm, or click to move it."
		elseif spotsAssigned then
			title = "Spot " .. mySelected .. " is yours. Click inside its ring to choose where to start, or confirm."
		else
			title = "Spot " .. mySelected .. " selected. Click inside its ring to choose where to start, or confirm."
		end
	elseif mySelected then
		title = "Spot " .. mySelected .. " selected. Confirm when ready."
	elseif shareMode then
		-- more players than spots on this side: all are taken, so one may
		-- be shared
		title = "All spots on your side are taken. Click one to share it."
	else
		title, quiet = "Click a highlighted spot to select it", true
	end
	view.SetText("title", title)
	view.SetClass("title", "quiet", quiet)

	local urgent = secondsLeft <= COUNTDOWN_BEEP_AT
	view.SetText("timer", secondsLeft .. "s")
	view.SetClass("timer", "urgent", urgent)
	view.SetClass("timer-fill", "urgent", urgent)
	local fraction = math.max(0, math.min(1, secondsLeft / PLACEMENT_SECONDS))
	view.SetStyle("timer-fill", "width", string.format("%.1f%%", fraction * 100))

	view.SetClass("confirm", "hidden", isSpectator)
	view.SetClass("confirm", "done", confirmed)
	view.SetClass("confirm", "disabled", not confirmed and not mySelected)
	view.SetText("confirm", confirmed and "Confirmed" or "Confirm")
end

local function Refresh()
	view.SetClass("root", "hidden", not (active or engineStep))
	-- the panel belongs to the placement phase: the engine's own step has the
	-- engine's prompt and Ready button
	view.SetClass("placement", "hidden", engineStep)
	if engineStep then
		RefreshPicks()
	elseif active then
		if mode == "boxes" then
			RefreshPicks()
		else
			RefreshSpots()
		end
		RefreshPanel()
	end
end

--------------------------------------------------------------------------------
-- widget api
--------------------------------------------------------------------------------

local function DefaultOrigin(sizeX, sizeY, w, h, scale)
	return (sizeX - w) * 0.5, PANEL_BOTTOM * scale
end

-- While the panel is on screen the chat stands above it (gui_bastion_chat.lua
-- reads this): the panel's top edge, in pixels from the bottom of the screen.
local panelTop
local function PublishTop()
	WG.HudPlacementTop = active and panelTop or nil
end

local function Place()
	vsx, vsy = spGetViewGeometry()
	widgetScale = hud.GetScale()
	local _, y, _, h = hud.PlacePanel(view.Element("placement"), LAYOUT_ID, PANEL_WIDTH, PANEL_HEIGHT, DefaultOrigin)
	panelTop = y and (y + h)
	PublishTop()
end

local function LoadMinimapFont()
	if minimapFont then
		gl.DeleteFont(minimapFont)
	end
	local file = LUAUI_DIRNAME .. "fonts/" .. Spring.GetConfigString("ui_font", "Saira_SemiCondensed-SemiBold.ttf")
	local scale = 0.5 + (vsx * vsy / 5700000)
	minimapFont = gl.LoadFont(file, 25 * scale, 4.5 * scale, 1.8)
end

function widget:Initialize()
	local helpers = include("rml/hud.lua")
	local result, reason = helpers.LoadDocument(DOCUMENT_PATH, widget)
	if not result then
		Spring.Echo("[Start Placement] " .. tostring(reason))
		widgetHandler:RemoveWidget(self)
		return
	end
	hud = helpers
	document = result

	isSpectator  = Spring.GetSpectatingState()
	myTeamID     = Spring.GetMyTeamID()
	myAllyTeamID = Spring.GetMyAllyTeamID()

	view = hud.NewView(document)
	view.Assume("root", "hidden", true) -- set in the markup

	-- the markers over the ground
	local container = view.Element("spots")
	container:AddEventListener("mousedown", function(event)
		local i = hud.EventAttribute(event, "data-spot")
		if i and active and not confirmed and not isSpectator
			and event.parameters and event.parameters.button == 0 then
			TrySelectSpot(i)
		end
	end)
	hud.TrackHover(container, "data-spot", function(index)
		markerHover = index
	end)

	hud.OnClick(view, "confirm", function()
		if active and not isSpectator and not confirmed and mySelected then
			PlayClickSound()
			spSendLuaRulesMsg(CONFIRM_BYTE)
			confirmed = true
			Refresh()
		end
	end)

	hud.RegisterPanel(LAYOUT_ID, "Placement Panel", Place, function() return active end)
	Place()
	LoadMinimapFont()
	hud.ShowPassive(document)
end

function widget:Shutdown()
	-- Safety net: whatever path removes this widget (phase end, deadline,
	-- luaui reload, manual disable), the rest of the UI must come back.
	SetUIHidden(false)
	WG.HudPregame = nil
	WG.HudPlacementTop = nil
	if hud then
		hud.UnregisterPanel(LAYOUT_ID)
	end
	if minimapFont then
		gl.DeleteFont(minimapFont)
		minimapFont = nil
	end
	if document then
		document:Close()
		document = nil
	end
end

function widget:ViewResize()
	if hud and document then
		hud.UpdateScale()
		Place()
		LoadMinimapFont()
		view.ForgetStyles()
	end
end

function widget:GameStart()
	isSpectator = Spring.GetSpectatingState()
end

-- With "choose in game" the engine has its own step before the game begins:
-- it asks each player to click a start position and press Ready. The
-- placement phase does that job once the game runs, so the engine's step is
-- answered for the player: taking this call-in hides the engine's prompt, and
-- the second value returned says the player is ready.
-- Not when placement is skipped (by the modoption, or in a Coilbox mission):
-- then the position clicked in the engine's step is where the team starts.
local function PlacementSkipped()
	local options = Spring.GetModOptions() or {}
	local skip = options.skipplacement
	if skip == true or skip == 1 or skip == "1" or skip == "true" then
		return true
	end
	local mission = options.coilbox_mission
	return type(mission) == "string" and mission:match("%S") ~= nil
end

local answerEngineSetup = (Game.startPosType == 2) and not PlacementSkipped()

-- The engine's own step, when it is left to the engine (placement skipped):
-- the boxes and the picks are shown for it until the game begins.
local showEngineStep = (Game.startPosType == 2) and PlacementSkipped()

local function EndEngineStep()
	if engineStep then
		engineStep = false
		boxes, myBox = {}, nil
		picks, pickOrder, pickSignature = {}, {}, ""
		view.Element("spots").inner_rml = ""
		view.Forget()
		Refresh()
	end
end

function widget:GameSetup(state, ready, playerStates)
	if not answerEngineSetup then
		return false
	end
	return true, true
end

function widget:Update()
	if not document then
		return
	end
	if not gameStarted then
		if Spring.GetGameFrame() > 0 then
			gameStarted = true
			EndEngineStep()
		elseif showEngineStep then
			isSpectator  = Spring.GetSpectatingState()
			myTeamID     = Spring.GetMyTeamID()
			myAllyTeamID = Spring.GetMyAllyTeamID()
			if not engineStep then
				engineStep = true
				LoadBoxes()
			end
			UpdatePicks()
			Refresh()
		end
		return
	end

	-- player or spectator, as of now (this widget only lives until the start
	-- units are spawned, so this is asked for the first moments of a match only)
	isSpectator = Spring.GetSpectatingState()

	local newPhase = spGetGameRulesParam("phase")
	if newPhase == nil then return end  -- gadget not initialised yet

	-- Keep the rest of the UI hidden for the whole pregame flow (faction pick
	-- included) and bring it back the moment the flow is over.  This runs
	-- before the early-outs below so the "faction" phase is covered too.
	SetUIHidden(newPhase == "faction" or newPhase == "placement")

	if newPhase ~= "placement" then
		-- once the placement phase has ended, this widget is done
		if active then
			widgetHandler:RemoveWidget(self)
		end
		return
	end

	-- first frame of the placement phase: load the spots and make a marker each
	if not active then
		active = true
		PublishTop()
		mode = (spGetGameRulesParam("placementMode") == "boxes") and "boxes" or "spots"
		if mode == "boxes" then
			LoadBoxes()
		else
			LoadSpots()
			view.Element("spots").inner_rml = SpotsRML()
			view.Forget()
		end
		Place()
	end

	-- deadline (may shrink when all confirm)
	local deadlineFrame = spGetGameRulesParam("placementDeadlineFrame") or 0
	local frame         = Spring.GetGameFrame()
	local framesLeft    = math.max(0, deadlineFrame - frame)
	local gameSpeed     = Spring.GetGameSpeed() or 1
	secondsLeft         = math.ceil(framesLeft / (30 * gameSpeed))

	if secondsLeft <= COUNTDOWN_BEEP_AT and secondsLeft ~= lastBeepSecond and secondsLeft > 0 then
		spPlaySoundFile("hover", 0.6, "ui")
		lastBeepSecond = secondsLeft
	end

	if mode == "boxes" then
		-- the game acknowledges our pick; allies' picks change too
		UpdatePicks()
		if framesLeft == 0 then
			widgetHandler:RemoveWidget(self)
			return
		end
		Refresh()
		return
	end

	-- the server acknowledges our selection; allies' claims change too
	UpdateServerState()
	UpdateClaimCache()
	UpdateSpotNames()
	UpdateZonePicks()

	-- The spot under the mouse: a marker over the ground (RmlUi says which),
	-- or else one on the minimap. Either lights up both.
	-- (a marker that stops taking the mouse while under it, because an ally
	-- claimed it or the player confirmed, sends no "mouseout")
	if markerHover and (confirmed or isSpectator or not spots[markerHover] or not SpotSelectable(markerHover)) then
		markerHover = nil
	end
	hoveredSpot = markerHover
	if not hoveredSpot then
		local mx, my = spGetMouseState()
		hoveredSpot = MinimapPickSpot(mx, my)
	end
	if hoveredSpot ~= lastHoveredSpot then
		if hoveredSpot then PlayHoverSound() end
		lastHoveredSpot = hoveredSpot
	end

	if framesLeft == 0 then
		widgetHandler:RemoveWidget(self)
		return
	end

	Refresh()
end

--------------------------------------------------------------------------------
-- input on the minimap. (Clicks on the markers over the ground and on the
-- panel go to RmlUi and are handled in Initialize.)
--------------------------------------------------------------------------------

-- Take the press on a minimap marker, so the minimap does not also treat it
-- as a camera move. Clicks elsewhere on the minimap fall through and pan the
-- camera as usual.
function widget:MousePress(x, y, button)
	if not active or not gameStarted then return false end
	if button ~= 1 or confirmed or isSpectator then return false end
	if mode == "boxes" then
		-- a press inside the box, on the ground or on the minimap, is ours; one
		-- outside it is left to the camera and the minimap
		local wx, wz = WorldAt(x, y)
		return (wx and InMyBox(wx, wz)) and true or false
	end
	local mmSpot = MinimapPickSpot(x, y)
	if mmSpot and SpotOnMySide(mmSpot) and not spotsAssigned then return true end
	-- a press inside the selected spot's zone, on the ground or on the
	-- minimap, picks a position there
	local wx, wz = WorldAt(x, y)
	return InMyZone(wx, wz)
end

function widget:MouseRelease(x, y, button)
	if not active or not gameStarted then return false end
	if button ~= 1 or confirmed or isSpectator then return false end
	if mode == "boxes" then
		local wx, wz = WorldAt(x, y)
		if wx and InMyBox(wx, wz) then
			PlayClickSound()
			spSendLuaRulesMsg(BOX_BYTE .. string.format("%d %d", wx, wz))
			return true
		end
		return false
	end
	local mmSpot = MinimapPickSpot(x, y)
	if mmSpot and SpotOnMySide(mmSpot) and not spotsAssigned then
		TrySelectSpot(mmSpot)
		return true
	end
	local wx, wz = WorldAt(x, y)
	if InMyZone(wx, wz) then
		PlayClickSound()
		spSendLuaRulesMsg(BOX_BYTE .. string.format("%d %d", wx, wz))
		return true
	end
	return false
end

--------------------------------------------------------------------------------
-- minimap markers
--
-- Plain gl, inside the engine's minimap: RmlUi cannot draw there. A dozen
-- quads a frame for the half minute this lasts.
--------------------------------------------------------------------------------

-- "spots" mode, on the ground: a ring around the zone of the player's spot
-- (and a fainter one around each other spot they could take), and a small
-- ring at each picked position.
local function DrawZonesOnGround()
	gl.DepthTest(false)
	local mine = MyZoneSpot()
	if not isSpectator and not confirmed and not spotsAssigned then
		gl.LineWidth(1.5)
		gl.Color(ZONE_OPEN[1], ZONE_OPEN[2], ZONE_OPEN[3], 0.35)
		for i, spot in pairs(spots) do
			if spot ~= mine and spot.r > 0 and SpotSelectable(i) then
				gl.DrawGroundCircle(spot.x, 0, spot.z, spot.r, 64)
			end
		end
	end
	if mine then
		local c = confirmed and ZONE_DONE or ZONE_MINE
		gl.LineWidth(3)
		gl.Color(c[1], c[2], c[3], 0.9)
		gl.DrawGroundCircle(mine.x, 0, mine.z, mine.r, 96)
		gl.LineWidth(1)
		gl.Color(c[1], c[2], c[3], 0.45)
		gl.DrawGroundCircle(mine.x, 0, mine.z, mine.r - 12, 96)
	end
	gl.LineWidth(3)
	for _, pick in pairs(zonePicks) do
		gl.Color(pick.r, pick.g, pick.b, 0.95)
		gl.DrawGroundCircle(pick.x, 0, pick.z, PICK_RING, 24)
		gl.DrawGroundCircle(pick.x, 0, pick.z, PICK_RING * 0.35, 12)
	end
	gl.LineWidth(1)
	gl.Color(1, 1, 1, 1)
	gl.DepthTest(true)
end

-- "boxes" mode, on the ground: each box as a tint with a brighter edge.
function widget:DrawWorldPreUnit()
	if active and gameStarted and mode == "spots" and not engineStep then
		DrawZonesOnGround()
		return
	end
	if not engineStep and (not active or not gameStarted or mode ~= "boxes") then return end
	gl.DepthTest(false)
	for _, box in ipairs(boxes) do
		local c = box.color
		local x1, z1, x2, z2 = box.x1, box.z1, box.x2, box.z2
		gl.Color(c[1], c[2], c[3], box.mine and 0.10 or 0.07)
		gl.DrawGroundQuad(x1, z1, x2, z2)
		gl.Color(c[1], c[2], c[3], box.mine and 0.85 or 0.5)
		local e = BOX_EDGE
		gl.DrawGroundQuad(x1, z1, x2, z1 + e)
		gl.DrawGroundQuad(x1, z2 - e, x2, z2)
		gl.DrawGroundQuad(x1, z1 + e, x1 + e, z2 - e)
		gl.DrawGroundQuad(x2 - e, z1 + e, x2, z2 - e)
	end
	gl.Color(1, 1, 1, 1)
	gl.DepthTest(true)
end

-- "boxes" mode, on the minimap: the boxes, and a small square in the team's
-- place for each pick that can be seen.
local function DrawBoxesInMiniMap(sx, sy)
	for _, box in ipairs(boxes) do
		local c = box.color
		local ax, ay = WorldToMinimapPx(box.x1, box.z1, sx, sy)
		local bx, by = WorldToMinimapPx(box.x2, box.z2, sx, sy)
		local x0, x1 = math.min(ax, bx), math.max(ax, bx)
		local y0, y1 = math.min(ay, by), math.max(ay, by)
		gl.Color(c[1], c[2], c[3], box.mine and 0.16 or 0.10)
		gl.Rect(x0, y0, x1, y1)
		gl.Color(c[1], c[2], c[3], box.mine and 0.95 or 0.6)
		local t = box.mine and 2 or 1
		gl.Rect(x0, y0, x1, y0 + t)
		gl.Rect(x0, y1 - t, x1, y1)
		gl.Rect(x0, y0 + t, x0 + t, y1 - t)
		gl.Rect(x1 - t, y0 + t, x1, y1 - t)
	end
	local ms = math.max(3, math.floor(MMARK_SIZE * widgetScale * 0.5))
	for _, tID in ipairs(pickOrder) do
		local pick = picks[tID]
		local st = MINIMAP_STYLE[PickState(tID)]
		local px, py = WorldToMinimapPx(pick.x, pick.z, sx, sy)
		local bc = st.bracket
		gl.Color(bc[1], bc[2], bc[3], 1)
		gl.Rect(px - ms - 1, py - ms - 1, px + ms + 1, py + ms + 1)
		local r, g, b = Spring.GetTeamColor(tID)
		gl.Color(r, g, b, 1)
		gl.Rect(px - ms + 1, py - ms + 1, px + ms - 1, py + ms - 1)
	end
	gl.Color(1, 1, 1, 1)
end

function widget:DrawInMiniMap(sx, sy)
	if engineStep then
		DrawBoxesInMiniMap(sx, sy)
		return
	end
	if not active or not gameStarted then return end
	if mode == "boxes" then
		DrawBoxesInMiniMap(sx, sy)
		return
	end

	local ms = math.max(4, math.floor(MMARK_SIZE * widgetScale))
	local bt = math.max(1, math.floor(ms * 0.2))      -- bracket thickness
	local bl = math.max(3, math.floor(ms * 0.75))     -- bracket arm length
	local rh = math.max(1, math.floor(ms * 0.2))      -- the foot line's height
	local markers = {} -- what the numbers need, in the same order
	for i, spot in pairs(spots) do
		local px, py = WorldToMinimapPx(spot.x, spot.z, sx, sy)
		local state, hot = SpotState(i)
		local st = MINIMAP_STYLE[hot and "hot" or state]
		local a = st.alpha or 1
		local x0, y0, x1, y1 = px - ms, py - ms, px + ms, py + ms

		-- the square: border, then fill inside it
		local border = st.border or MM_BORDER
		gl.Color(border[1], border[2], border[3], border[4] * a)
		gl.Rect(x0, y0, x1, y1)
		local fill = st.fill or MM_FILL
		gl.Color(fill[1], fill[2], fill[3], fill[4] * a)
		gl.Rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1)

		-- the foot line (minimap y runs up, so the foot is at y0)
		local lh = st.thick and rh * 2 or rh
		local ac = st.accent
		gl.Color(ac[1], ac[2], ac[3], ac[4] * a)
		gl.Rect(x0 + 2, y0 + 2, x1 - 2, y0 + 2 + lh)

		-- corner brackets, top left and bottom right, 1px outside the square
		local bc = st.bracket
		gl.Color(bc[1], bc[2], bc[3], bc[4] * a)
		gl.Rect(x0 - 1, y1 + 1 - bt, x0 - 1 + bl, y1 + 1)
		gl.Rect(x0 - 1, y1 + 1 - bl, x0 - 1 + bt, y1 + 1)
		gl.Rect(x1 + 1 - bl, y0 - 1, x1 + 1, y0 - 1 + bt)
		gl.Rect(x1 + 1 - bt, y0 - 1, x1 + 1, y0 - 1 + bl)

		markers[#markers + 1] = {i, px, py + math.floor(lh * 0.5), a}
	end
	-- the zone of the player's spot, and the positions picked inside zones
	local mine = MyZoneSpot()
	if mine then
		local c = confirmed and ZONE_DONE or ZONE_MINE
		gl.Color(c[1], c[2], c[3], 0.9)
		gl.LineWidth(1.5)
		gl.BeginEnd(GL.LINE_LOOP, function()
			for k = 0, 47 do
				local a = k / 48 * 2 * math.pi
				local vx, vy = WorldToMinimapPx(mine.x + math.cos(a) * mine.r, mine.z + math.sin(a) * mine.r, sx, sy)
				gl.Vertex(vx, vy)
			end
		end)
		gl.LineWidth(1)
	end
	local ps = math.max(2, math.floor(ms * 0.3))
	for _, pick in pairs(zonePicks) do
		local px, py = WorldToMinimapPx(pick.x, pick.z, sx, sy)
		gl.Color(0, 0, 0, 1)
		gl.Rect(px - ps - 1, py - ps - 1, px + ps + 1, py + ps + 1)
		gl.Color(pick.r, pick.g, pick.b, 1)
		gl.Rect(px - ps, py - ps, px + ps, py + ps)
	end
	gl.Color(1, 1, 1, 1)

	-- the numbers, so "Spot 3 selected" in the panel can be found here too
	if minimapFont and ms >= 7 then
		local lsz = math.floor(ms * 1.15)
		minimapFont:Begin()
		for _, m in ipairs(markers) do
			minimapFont:SetTextColor(MM_NUMBER[1], MM_NUMBER[2], MM_NUMBER[3], m[4])
			minimapFont:Print(tostring(m[1]), m[2], m[3] - math.floor(lsz * 0.35), lsz, "con")
		end
		minimapFont:End()
	end
end
