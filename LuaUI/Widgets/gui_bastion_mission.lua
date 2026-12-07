--------------------------------------------------------------------------------
--  Bastion Mission
--
--  The panels of a Coilbox mission in the Bastion look (RmlUi): the objectives,
--  one line of dialogue at a time with its speaker, portrait and voice clip,
--  the debrief once the mission is over, and the name over a named actor.
--
--  Coilbox vendors a widget of its own for this, LuaUI/Widgets/
--  coilbox_mission_ui.lua, and writes it again on every runtime update, so it
--  is left untouched: this widget takes its place while it runs (see
--  StandDownCoilbox) and the stock one comes back by itself if this one is
--  switched off or cannot load.
--
--  Everything that is not drawing is still Coilbox's: which objectives show
--  and in what order, the dialogue queue and its timing, and the outcome all
--  come from LuaUI/mission_ui/coilbox_panel_model.lua, and the few words the
--  panels say themselves from its strings.lua. The mission's state arrives as
--  game rules params; a line of dialogue arrives through the global the
--  runtime's unsynced half calls.
--
--  A portrait is an ordinary image file beside the compiled mission. One with
--  transparency must be saved premultiplied (see LuaUI/rml/theme.rcss).
--------------------------------------------------------------------------------

function widget:GetInfo()
	return {
		name    = "Bastion Mission",
		desc    = "Objectives, dialogue and debrief of a Coilbox mission (RmlUi)",
		author  = "SplinterFaction Team",
		date    = "2026-12-06",
		license = "GNU GPL, v2 or later",
		layer   = 1, -- after the stock Coilbox mission UI (layer 0), which it replaces
		enabled = true,
		handler = true, -- to stand the stock Coilbox mission UI down
	}
end

--------------------------------------------------------------------------------
-- config
--------------------------------------------------------------------------------

local DOCUMENT_PATH   = "LuaUI/rml/mission.rml"
local UPDATE_INTERVAL = 0.1

-- the stock widget this one replaces, and the global the runtime says a line
-- of dialogue through (both are Coilbox's names)
local COILBOX_WIDGET  = "Coilbox mission UI"
local DIALOGUE_GLOBAL = "CoilboxMissionDialogue"

local MODEL_PATH   = "luaui/mission_ui/coilbox_panel_model.lua"
local I18N_PATH    = "luaui/mission_ui/coilbox_i18n.lua"
local STRINGS_PATH = "luaui/mission_ui/strings.lua"

-- must match the widths in mission.rml
local OBJECTIVES_WIDTH = 300
local DIALOGUE_WIDTH   = 720
local DEBRIEF_WIDTH    = 560

-- default places, in dp
local EDGE_MARGIN     = 10  -- the menu button's own margin
-- Objectives start under the achievements strip (gui_bastion_ranks.lua), which
-- hangs under the menu button: margin 10 + button 30 + gap 8 + strip 160 + gap 8.
local RANKS_CLEARANCE = 216
local CHAT_BOTTOM     = 0.10 -- the chat box: this far up the screen...
local CHAT_CLEARANCE  = 212 -- ...and this tall, with a gap; dialogue sits on it
local DEBRIEF_CENTER  = 0.62 -- up the screen, clear of the end-of-game graph

-- names over named actors
local LABEL_FONT   = "Saira_SemiCondensed-SemiBold.ttf"
local LABEL_SIZE   = 15
local LABEL_COLOR  = {1.0, 0.61, 0.13, 1.0} -- ember

--------------------------------------------------------------------------------
-- state
--------------------------------------------------------------------------------

local hud, document, view
local MODEL, TEXT, MISSION, MISSION_DIR

local queue
-- Dialogue time, in frames: one for each game frame, and wall time through a
-- pause while a held line is stuck behind another (as the stock widget does).
local clock = 0
local debrief
local debriefDismissed = false
local myAllyTeam = 0
local registered = false
local lastUpdate
local lastStandDownCheck = 0
local labelFont

-- what each panel last showed, so it is only rebuilt when that changes
local shownObjectives, shownLine, shownDebrief

local function Read(name)
	return Spring.GetGameRulesParam(name)
end

--------------------------------------------------------------------------------
-- loading
--------------------------------------------------------------------------------

-- Reads a Lua table out of the game archive. env is an empty table for data
-- (the compiled mission, the strings), nil for code.
local function IncludeTable(path, env)
	if not VFS.FileExists(path, VFS.ZIP) then
		return nil, path .. " is missing"
	end
	local ok, value = pcall(VFS.Include, path, env, VFS.ZIP)
	if not ok then
		return nil, path .. " failed to load: " .. tostring(value)
	end
	if type(value) ~= "table" then
		return nil, path .. " did not return a table"
	end
	return value
end

local function MediaPath(file)
	return MISSION_DIR .. file
end

--------------------------------------------------------------------------------
-- the stock Coilbox mission UI
--------------------------------------------------------------------------------

-- Takes the stock widget off the screen for this session. Nothing is saved:
-- it loads again next time and is stood down again, so it is still there the
-- day this widget is not. Returns true when it removed it.
local function StandDownCoilbox()
	local known = widgetHandler.knownWidgets and widgetHandler.knownWidgets[COILBOX_WIDGET]
	if not (known and known.active) then
		return false
	end
	local stock = widgetHandler:FindWidget(COILBOX_WIDGET)
	if not stock then
		return false
	end
	widgetHandler:RemoveWidget(stock) -- its Shutdown gives the dialogue global back
	return true
end

local function OnDialogue(lineId, hold)
	-- A spectator has nothing to dismiss a line for, so a held line is an
	-- ordinary one to them.
	if queue then
		queue.push(lineId, hold == true and not Spring.GetSpectatingState())
	end
end

local function ClaimDialogue()
	if not registered then
		registered = widgetHandler:RegisterGlobal(widget, DIALOGUE_GLOBAL, OnDialogue) and true or false
	end
	return registered
end

--------------------------------------------------------------------------------
-- placement
--
-- A panel's height follows its text, so it is read back from RmlUi once the
-- panel has been laid out, and the panel is placed (or placed again) with it.
-- Until its first measurement a panel is laid out but not drawn.
--------------------------------------------------------------------------------

local panels = {
	objectives = {
		id = "objectives", layout = "mission_objectives", label = "Mission Objectives",
		width = OBJECTIVES_WIDTH,
		origin = function(vsx, vsy, w, h, scale)
			return vsx - w - EDGE_MARGIN * scale, vsy - RANKS_CLEARANCE * scale - h
		end,
	},
	dialogue = {
		id = "dialogue", layout = "mission_dialogue", label = "Mission Dialogue",
		width = DIALOGUE_WIDTH,
		origin = function(vsx, vsy, w, h, scale)
			return (vsx - w) * 0.5, vsy * CHAT_BOTTOM + CHAT_CLEARANCE * scale
		end,
	},
	debrief = {
		id = "debrief", layout = "mission_debrief", label = "Mission Debrief",
		width = DEBRIEF_WIDTH,
		origin = function(vsx, vsy, w, h, scale)
			return (vsx - w) * 0.5, vsy * DEBRIEF_CENTER - h * 0.5
		end,
	},
}

local function PlacePanel(panel)
	local element = view.Element(panel.id)
	if not element or not panel.heightPx then
		return
	end
	local scale = hud.GetScale()
	hud.PlacePanel(element, panel.layout, panel.width, math.max(1, panel.heightPx / scale), panel.origin)
end

-- How many Updates to let pass before a changed panel is measured: RmlUi lays
-- a document out between them, so the height read in the Update that changed
-- the text is still the old one.
local SETTLE_UPDATES = 2

-- Call when a panel's text has changed, or it has come back on screen: it is
-- not drawn again until its new height is known and it has been placed.
local function Invalidate(panel)
	panel.heightPx = nil
	panel.settle = SETTLE_UPDATES
	view.SetStyle(panel.id, "visibility", "hidden")
end

local function SetShown(panel, shown)
	shown = shown and true or false
	if panel.shown == shown then
		return
	end
	panel.shown = shown
	view.SetClass(panel.id, "hidden", not shown)
	if shown then
		Invalidate(panel)
	end
end

-- Reads the height RmlUi gave each visible panel that is waiting for one,
-- places it and lets it be drawn. Called on every Update.
local function MeasurePanels()
	for _, panel in pairs(panels) do
		if panel.shown and not panel.heightPx then
			if (panel.settle or 0) > 0 then
				panel.settle = panel.settle - 1
			else
				local element = view.Element(panel.id)
				local height = element and element.offset_height or 0
				if height > 0 then
					panel.heightPx = height
					PlacePanel(panel)
					view.SetStyle(panel.id, "visibility", "visible")
				end
			end
		end
	end
end

local function PlaceAll()
	for _, panel in pairs(panels) do
		PlacePanel(panel)
	end
end

--------------------------------------------------------------------------------
-- content
--------------------------------------------------------------------------------

-- the author's words, safe for inner_rml, with their line breaks kept
local function Rml(text)
	return (hud.Escape(text):gsub("\r?\n", "<br/>"))
end

local function ObjectivesRML(entries)
	local out = {}
	local secondaries = false
	for _, entry in ipairs(entries) do
		if entry.kind == "secondary" and not secondaries then
			secondaries = true
			out[#out + 1] = '<div class="label obj-section">' .. Rml(TEXT.secondary) .. '</div>'
		end
		out[#out + 1] = string.format(
			'<div class="obj %s"><div class="mark"/><div class="obj-text">%s</div></div>',
			entry.state, Rml(entry.text))
	end
	return table.concat(out)
end

local function ObjectivesKey(entries)
	local parts = {}
	for _, entry in ipairs(entries) do
		parts[#parts + 1] = tostring(entry.id) .. "=" .. entry.state
	end
	return table.concat(parts, "|")
end

local function RefreshObjectives()
	local entries = MODEL.objectives(MISSION, Read)
	local key = ObjectivesKey(entries)
	if key ~= shownObjectives then
		shownObjectives = key
		view.Element("obj-list").inner_rml = ObjectivesRML(entries)
		Invalidate(panels.objectives)
	end
	SetShown(panels.objectives, #entries > 0)
end

local function RefreshDialogue()
	local line = queue.current()
	local hold = queue.holding()
	local key = line and (tostring(line.id) .. (hold and "|hold" or "")) or ""
	if key ~= shownLine then
		shownLine = key
		if line then
			local speaker = tostring(line.speaker or "")
			view.SetText("dlg-speaker", Rml(speaker))
			view.SetClass("dlg-speaker", "hidden", speaker == "")
			view.SetText("dlg-text", Rml(line.text or ""))

			local portrait = line.portrait and line.portrait ~= "" and MediaPath(line.portrait)
			if portrait and not VFS.FileExists(portrait) then
				Spring.Echo("[Mission] could not find dialogue portrait " .. portrait)
				portrait = nil
			end
			-- the leading slash makes the path absolute instead of relative to the document
			view.SetText("dlg-portrait", portrait and ('<img src="/' .. hud.Escape(portrait) .. '"/>') or "")
			view.SetClass("dlg-portrait", "hidden", not portrait)

			view.SetClass("dlg-hint", "hidden", not hold)
			view.SetClass("dialogue", "held", hold)
			Invalidate(panels.dialogue)
		end
	end
	SetShown(panels.dialogue, line ~= nil and not debrief)
end

local function RefreshDebrief()
	local key = debrief and debrief.outcome or ""
	if key ~= shownDebrief then
		shownDebrief = key
		if debrief then
			view.SetText("deb-outcome", Rml(TEXT[debrief.outcome] or debrief.outcome))
			view.SetClass("deb-outcome", "victory", debrief.outcome == "victory")
			view.SetClass("deb-outcome", "defeat", debrief.outcome == "defeat")
			view.Element("deb-list").inner_rml = ObjectivesRML(debrief.objectives)
			Invalidate(panels.debrief)
		end
	end
	SetShown(panels.debrief, debrief ~= nil)
end

local function Refresh()
	RefreshObjectives()
	RefreshDialogue()
	RefreshDebrief()
end

--------------------------------------------------------------------------------
-- dialogue and debrief
--------------------------------------------------------------------------------

-- Moves the conversation on to the clock, and starts the clip of a line that
-- has just taken the panel.
local function Advance()
	local started = queue.update(clock)
	if started and started.audio and started.audio ~= "" then
		Spring.PlaySoundFile(MediaPath(started.audio), 1)
	end
end

-- Builds the debrief from the mirrored outcome, once.
local function BuildDebrief()
	if debrief or debriefDismissed then
		return
	end
	local built = MODEL.debrief(MISSION, Read, myAllyTeam)
	if not built then
		return
	end
	debrief = built
	queue.clear()
	Refresh()
end

-- A click on a line the mission is holding: the game is told, because a
-- trigger may be waiting on it, and the next line takes the panel at once
-- rather than on the next game frame, which a paused game would never send.
local function DismissLine()
	if debrief or not queue.holding() then
		return
	end
	local line = queue.dismiss()
	if line then
		Spring.PlaySoundFile("leftclick", 1.0, "ui")
		Spring.SendLuaRulesMsg(MODEL.DISMISSED_MESSAGE .. line.id)
		Advance()
		Refresh()
	end
end

local function DismissDebrief()
	if debrief then
		debrief = nil
		debriefDismissed = true
		Refresh()
	end
end

--------------------------------------------------------------------------------
-- widget api
--------------------------------------------------------------------------------

function widget:Initialize()
	local model, modelError = IncludeTable(MODEL_PATH)
	if not model then
		-- no Coilbox runtime in this game at all
		widgetHandler:RemoveWidget(widget)
		return
	end
	MODEL = model

	local id = MODEL.missionId((Spring.GetModOptions() or {}).coilbox_mission)
	if not id then
		widgetHandler:RemoveWidget(widget) -- a normal game
		return
	end

	local i18n, i18nError = IncludeTable(I18N_PATH)
	local strings, stringsError = IncludeTable(STRINGS_PATH, {})
	MISSION_DIR = "missions/" .. id .. "/"
	local mission, missionError = IncludeTable(MISSION_DIR .. "mission.lua", {})
	if not (i18n and strings and mission) then
		Spring.Echo("[Mission] " .. tostring(i18nError or stringsError or missionError))
		widgetHandler:RemoveWidget(widget) -- the stock widget is left to report it
		return
	end
	TEXT = i18n.pick(strings, Spring.GetModOptions(), i18n.config(Spring))
	MISSION = mission

	local helpers = include("rml/hud.lua")
	local result, reason = helpers.LoadDocument(DOCUMENT_PATH, widget)
	if not result then
		Spring.Echo("[Mission] " .. tostring(reason))
		widgetHandler:RemoveWidget(widget) -- the stock widget draws the mission instead
		return
	end
	hud = helpers
	document = result

	view = hud.NewView(document)
	for _, panel in pairs(panels) do
		view.Assume(panel.id, "hidden", true) -- set in the markup
		panel.shown = false
	end
	view.Assume("dlg-portrait", "hidden", true)
	view.Assume("dlg-hint", "hidden", true)
	view.SetText("obj-head", Rml(TEXT.objectives))
	view.SetText("dlg-hint", Rml(TEXT.holdHint))

	local lines = {}
	for _, line in ipairs(MISSION.dialogue or {}) do
		lines[line.id] = line
	end
	queue = MODEL.newQueue({ lines = lines, gameSpeed = Game.gameSpeed })
	myAllyTeam = Spring.GetMyAllyTeamID()

	-- from here on this widget draws the mission
	StandDownCoilbox()
	if not ClaimDialogue() then
		Spring.Echo("[Mission] " .. DIALOGUE_GLOBAL .. " is taken; trying again")
	end

	hud.OnClick(view, "dialogue", DismissLine)
	hud.OnClick(view, "debrief", DismissDebrief)

	for _, panel in pairs(panels) do
		local this = panel
		hud.RegisterPanel(this.layout, this.label, function() PlacePanel(this) end,
			function() return this.shown end)
	end

	local file = LUAUI_DIRNAME .. "fonts/" .. Spring.GetConfigString("ui_font", LABEL_FONT)
	labelFont = gl.LoadFont(file, 32, 6, 1.6)

	Refresh()
	hud.ShowPassive(document)
	lastUpdate = Spring.GetTimer()
end

function widget:Shutdown()
	if registered then
		widgetHandler:DeregisterGlobal(widget, DIALOGUE_GLOBAL)
		registered = false
	end
	if hud then
		for _, panel in pairs(panels) do
			hud.UnregisterPanel(panel.layout)
		end
	end
	if labelFont then
		gl.DeleteFont(labelFont)
		labelFont = nil
	end
	if document then
		document:Close()
		document = nil
	end
end

function widget:PlayerChanged()
	myAllyTeam = Spring.GetMyAllyTeamID()
end

function widget:ViewResize()
	if hud and document then
		hud.UpdateScale()
		-- every size changed with the scale: measure and place again
		for _, panel in pairs(panels) do
			Invalidate(panel)
		end
	end
end

-- Dialogue runs on game time rather than on wall time, so a paused game does
-- not run through a conversation while nobody is watching.
function widget:GameFrame()
	if not document then
		return
	end
	clock = clock + 1
	Advance()
	if not debrief and Read(MODEL.OVER_PARAM) == 1 then
		BuildDebrief()
	end
end

-- The engine hands the winning ally teams to this callin and the widget
-- handler drops them on the way, so the outcome is read from the mirror.
function widget:GameOver()
	if document then
		BuildDebrief()
	end
end

function widget:Update()
	if not document then
		return
	end

	-- The one thing dialogue does while the game is paused: a waiting line
	-- takes an empty panel, and the clock runs on wall time for as long as a
	-- held line is stuck behind one that is counting down. (A paused game
	-- sends no game frames, so a lesson that pauses and then says a line
	-- would otherwise never show it.)
	if not debrief then
		local _, _, paused = Spring.GetGameSpeed()
		if paused then
			if queue.blocked() then
				clock = clock + (Spring.GetLastUpdateSeconds() or 0) * Game.gameSpeed
			end
			Advance()
		end
	end

	MeasurePanels()

	local now = Spring.GetTimer()
	if Spring.DiffTimers(now, lastUpdate) < UPDATE_INTERVAL then
		return
	end
	lastUpdate = now

	-- the stock widget loaded after this one, or was switched back on
	lastStandDownCheck = lastStandDownCheck + 1
	if lastStandDownCheck >= 10 or not registered then
		lastStandDownCheck = 0
		StandDownCoilbox()
		ClaimDialogue()
	end

	if hud.FollowGuiHidden(document) then
		return -- hidden with the rest of the GUI (F5)
	end
	Refresh()
end

-- The name over an actor the author named. GetUnitViewPosition answers
-- nothing for a unit this player cannot see, so a name never gives away where
-- a hidden character is standing.
function widget:DrawScreen()
	if not document or not labelFont or Spring.IsGUIHidden() then
		return
	end
	local labels = MODEL.labels(MISSION, Read)
	if #labels == 0 then
		return
	end
	local size = LABEL_SIZE * hud.GetScale()
	labelFont:Begin()
	labelFont:SetTextColor(LABEL_COLOR[1], LABEL_COLOR[2], LABEL_COLOR[3], LABEL_COLOR[4])
	labelFont:SetOutlineColor(0, 0, 0, 1)
	for _, label in ipairs(labels) do
		local x, y, z = Spring.GetUnitViewPosition(label.unitID)
		if x then
			local sx, sy, sz = Spring.WorldToScreenCoords(x, y + MODEL.LABEL_HEIGHT, z)
			-- past the far plane is behind the camera, where the projection
			-- puts the point back on screen mirrored through the middle
			if sz and sz <= 1 then
				labelFont:Print(label.name, sx, sy, size, "co")
			end
		end
	end
	labelFont:End()
end
