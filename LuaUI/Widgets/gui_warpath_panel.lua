--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
--
--  WARPATH game mode: its panel, in the RmlUi HUD (Bastion).
--
--  The countdown to the next wave, the wave number, who your waves march on,
--  your roster (a row for each kind of unit, with how many of it), what the
--  roster is worth and how many of your wave units are alive. Everything is
--  read from the rules params the Warpath gadget publishes
--  (LuaRules/Gadgets/warpath/main.lua); in any other game the widget removes
--  itself.
--
--  The panel stands under the ranks panel, as far below it as that panel is
--  below the menu button, and grows downwards with the roster. Drag it to
--  move it.
--
--  The lane on the ground and the build placement hints are gui_warpath.lua.
--
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

function widget:GetInfo()
	return {
		name    = "Warpath Panel",
		desc    = "Warpath mode: wave countdown, opponent and roster. Drag to move. (RmlUi)",
		author  = "SplinterFaction Team",
		date    = "2026-12-24",
		license = "GNU GPL, v2 or later",
		layer   = 1000,
		enabled = true,
	}
end

--------------------------------------------------------------------------------
-- config
--------------------------------------------------------------------------------

local DOCUMENT_PATH   = "LuaUI/rml/warpath.rml"
local UPDATE_INTERVAL = 0.1
local POLL_INTERVAL   = 0.25
local GAME_SPEED      = 30
local MAX_ROWS        = 12   -- kinds of unit shown before "+N more"

-- must match warpath.rml (all in dp)
local PANEL_WIDTH = 250
local CHROME      = 18  -- borders and padding, top and bottom
local TITLE       = 20
local COUNTDOWN   = 34
local BAR         = 10  -- the bar and the gap under it
local LINE        = 18
local RULE        = 9   -- a rule and the gaps around it
local ROW         = 22

-- under the ranks panel (gui_bastion_ranks.lua); these are that widget's own
-- figures, used as they are when it is not on screen
local RANKS_LAYOUT       = "ranks"
local MENU_BUTTON_MARGIN = 10
local MENU_BUTTON_HEIGHT = 30
local PANEL_GAP          = 8   -- between the menu button and the ranks panel, and so here

local LAYOUT_NAME = "warpathpanel"

--------------------------------------------------------------------------------
-- locals
--------------------------------------------------------------------------------

local spGetGameRulesParam  = Spring.GetGameRulesParam
local spGetTeamRulesParam  = Spring.GetTeamRulesParam
local spGetTeamRulesParams = Spring.GetTeamRulesParams
local spGetGameFrame       = Spring.GetGameFrame
local spGetMouseState      = Spring.GetMouseState

local floor, max, min = math.floor, math.max, math.min

local hud
local document
local view
local lastUpdate, lastPoll

-- what the gadget last said
local state       = 0     -- 0 setup, 1 running, 2 over
local waveFrames  = 0
local nextWave
local waveNumber  = 0
local targetTeam
local roster      = {}    -- array of {defID, count}
local rosterValue = 0
local alive       = 0

local rosterMarkup
local opponentText, opponentColor
local shownHeight
local ranksBottom         -- the ranks panel's lower edge as last seen, in pixels
local panelRect           -- {x, y, w, h} in screen pixels, y up
local drag                -- {dx, dy} while the panel is being dragged
local draggedTo           -- where it was dropped, when there is no layout module to remember it

--------------------------------------------------------------------------------
-- placement: the panel is as tall as its roster, and its top edge stays put
--------------------------------------------------------------------------------

local function ModeActive()
	if spGetGameRulesParam("warpath_active") == 1 then return true end
	local mo = Spring.GetModOptions and Spring.GetModOptions() or {}
	return mo.warpath == "1" or mo.warpath == 1 or mo.warpath == true
end

local function RosterRows()
	return max(1, min(#roster, MAX_ROWS) + ((#roster > MAX_ROWS) and 1 or 0))
end

local function PanelHeight()
	if state == 0 then
		return CHROME + TITLE + LINE
	end
	return CHROME + TITLE + COUNTDOWN + BAR + LINE * 5 + RULE * 2 + ROW * RosterRows()
end

local function RanksBottom()
	local layout = WG.StaticLayout
	if layout and layout.GetRect then
		local _, y1 = layout.GetRect(RANKS_LAYOUT)
		return y1
	end
end

local function DefaultOrigin(vsx, vsy, w, h, scale)
	if draggedTo then
		return draggedTo[1], draggedTo[2]
	end
	local top = ranksBottom or (vsy - (MENU_BUTTON_MARGIN + MENU_BUTTON_HEIGHT) * scale)
	top = top - PANEL_GAP * scale
	return vsx - MENU_BUTTON_MARGIN * scale - w, max(0, top - h)
end

local function Place()
	local height = PanelHeight()
	if height ~= shownHeight then
		shownHeight = height
		view.Element("warpath").style["height"] = height .. "dp"
	end
	ranksBottom = RanksBottom()
	local x, y, w, h = hud.PlacePanel(view.Element("warpath"), LAYOUT_NAME, PANEL_WIDTH, height, DefaultOrigin)
	panelRect = x and {x, y, w, h}
end

--------------------------------------------------------------------------------
-- refreshing
--------------------------------------------------------------------------------

local function FormatTime(seconds)
	seconds = max(0, floor(seconds + 0.5))
	return string.format("%d:%02d", floor(seconds / 60), seconds % 60)
end

local function RosterRML()
	if #roster == 0 then
		return '<div class="row"><div class="note">Empty: buy units at your Spawner</div></div>'
	end
	local parts = {}
	for i = 1, min(#roster, MAX_ROWS) do
		local defID, count = roster[i][1], roster[i][2]
		local def = UnitDefs[defID]
		parts[#parts + 1] = string.format(
			'<div class="row">%s<div class="name">%s</div><div class="count">x%d</div></div>',
			hud.UnitPictureRML(defID, "pic"), hud.Escape(def.humanName or def.name or "?"), count)
	end
	if #roster > MAX_ROWS then
		parts[#parts + 1] = string.format('<div class="row"><div class="note">+%d more</div></div>', #roster - MAX_ROWS)
	end
	return table.concat(parts)
end

local function Refresh()
	view.SetClass("warpath", "hidden", false)
	view.SetClass("setup", "hidden", state ~= 0)
	view.SetClass("running", "hidden", state == 0)
	if state == 0 then
		return
	end

	-- countdown and its bar
	local seconds = (state == 1 and nextWave) and ((nextWave - spGetGameFrame()) / GAME_SPEED) or nil
	view.SetText("count-label", (state == 2) and "Game over" or "Next wave")
	view.SetText("count", seconds and FormatTime(seconds) or "--:--")
	view.SetClass("count", "none", not seconds)
	view.SetClass("count", "urgent", seconds ~= nil and seconds <= 5)
	local fraction = 0
	if seconds and waveFrames > 0 then
		fraction = 1 - max(0, min(1, seconds * GAME_SPEED / waveFrames))
	end
	view.SetStyle("wave-fill", "width", string.format("%d%%", floor(fraction * 100 + 0.5)))

	view.SetText("wave-number", tostring(waveNumber))
	view.SetText("opponent", opponentText or "none")
	view.SetClass("opponent", "off", not opponentText)
	view.SetStyle("opponent", "color", opponentColor or "#5c6875")

	local units = 0
	for i = 1, #roster do units = units + roster[i][2] end
	view.SetText("roster-size", tostring(units))
	view.SetClass("roster-size", "off", units == 0)

	local markup = RosterRML()
	if markup ~= rosterMarkup then
		rosterMarkup = markup
		view.Element("roster").inner_rml = markup
	end

	view.SetText("value", floor(rosterValue + 0.5) .. " metal")
	view.SetText("alive", tostring(floor(alive)))
end

--------------------------------------------------------------------------------
-- reading the gadget
--------------------------------------------------------------------------------

local function ReadRoster(team)
	local list = {}
	local params = spGetTeamRulesParams and spGetTeamRulesParams(team)
	if type(params) == "table" then
		for name, value in pairs(params) do
			local id = type(name) == "string" and tonumber(name:match("^warpath_roster_(%d+)$"))
			if id and UnitDefs[id] and tonumber(value) and tonumber(value) > 0 then
				list[#list + 1] = { id, tonumber(value) }
			end
		end
	end
	table.sort(list, function(a, b)
		local ca, cb = UnitDefs[a[1]].metalCost or 0, UnitDefs[b[1]].metalCost or 0
		if ca ~= cb then return ca < cb end
		return a[1] < b[1]
	end)
	return list
end

local function ReadOpponent(team)
	if not team or team < 0 then
		return nil, nil
	end
	local _, leader, _, isAI = Spring.GetTeamInfo(team, false)
	local name
	if isAI then
		local _, aiName = Spring.GetAIInfo(team)
		name = aiName or "AI"
	else
		name = (leader and Spring.GetPlayerInfo(leader, false)) or ("Team " .. team)
	end
	local r, g, b = Spring.GetTeamColor(team)
	return hud.Escape(name), hud.ReadableColor(r or 1, g or 1, b or 1)
end

local function Poll()
	state      = spGetGameRulesParam("warpath_state") or 0
	waveFrames = spGetGameRulesParam("warpath_wave_frames") or 0
	nextWave   = spGetGameRulesParam("warpath_next_wave")
	waveNumber = spGetGameRulesParam("warpath_wave_number") or 0

	local myTeam = Spring.GetMyTeamID()
	if myTeam then
		targetTeam  = spGetTeamRulesParam(myTeam, "warpath_target")
		rosterValue = spGetTeamRulesParam(myTeam, "warpath_roster_value") or 0
		alive       = spGetTeamRulesParam(myTeam, "warpath_alive") or 0
		roster      = ReadRoster(myTeam)
	end
	opponentText, opponentColor = ReadOpponent(targetTeam)

	-- taller or shorter than it is shown, or the ranks panel has moved
	if PanelHeight() ~= shownHeight or RanksBottom() ~= ranksBottom then
		Place()
	end
end

--------------------------------------------------------------------------------
-- dragging
--------------------------------------------------------------------------------

local function MoveToMouse()
	local mx, my = spGetMouseState()
	local vsx, vsy = Spring.GetViewGeometry()
	local x = max(0, min(mx - drag.dx, vsx - panelRect[3]))
	local y = max(0, min(my - drag.dy, vsy - panelRect[4]))
	panelRect[1], panelRect[2] = x, y
	local element = view.Element("warpath")
	element.style["left"] = string.format("%dpx", x)
	element.style["top"] = string.format("%dpx", vsy - (y + panelRect[4]))
	return x, y
end

-- the button came back up (see hud.OnDrag): the panel stays where it is now
local function Drop()
	if not drag then
		return
	end
	local x, y = MoveToMouse()
	drag = nil
	local layout = WG.StaticLayout
	if layout and layout.Set then
		layout.Set(LAYOUT_NAME, x, y)
	else
		draggedTo = {x, y}
	end
	Place()
end

--------------------------------------------------------------------------------
-- widget api
--------------------------------------------------------------------------------

function widget:Initialize()
	if not ModeActive() then
		widgetHandler:RemoveWidget()
		return
	end
	local helpers = include("rml/hud.lua")
	local result, reason = helpers.LoadDocument(DOCUMENT_PATH, widget)
	if not result then
		Spring.Echo("[Warpath Panel] " .. tostring(reason))
		widgetHandler:RemoveWidget()
		return
	end
	hud = helpers
	document = result

	view = hud.NewView(document)
	view.Assume("warpath", "hidden", true) -- set in the markup
	view.Assume("setup", "hidden", true)

	hud.OnDrag(view, "warpath", function()
		if panelRect then
			local mx, my = spGetMouseState()
			drag = {dx = mx - panelRect[1], dy = my - panelRect[2]}
		end
	end, Drop)

	hud.RegisterPanel(LAYOUT_NAME, "Warpath", Place)
	Place()
	Poll()
	Refresh()
	hud.ShowPassive(document)
	lastUpdate = Spring.GetTimer()
	lastPoll = lastUpdate
end

function widget:Shutdown()
	if hud then
		hud.UnregisterPanel(LAYOUT_NAME)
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
	end
end

function widget:PlayerChanged()
	if document then
		Poll()   -- a spectator switched team, or a player became a spectator
	end
end

function widget:Update()
	if not document then
		return
	end
	if hud.FollowGuiHidden(document) then
		drag = nil
		return -- hidden with the rest of the GUI (F5)
	end
	if drag then
		MoveToMouse()
		return
	end
	local now = Spring.GetTimer()
	if Spring.DiffTimers(now, lastPoll) >= POLL_INTERVAL then
		lastPoll = now
		Poll()
	end
	if Spring.DiffTimers(now, lastUpdate) >= UPDATE_INTERVAL then
		lastUpdate = now
		Refresh()
	end
end
