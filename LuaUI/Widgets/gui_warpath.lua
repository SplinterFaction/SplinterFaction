--------------------------------------------------------------------------------
--  WARPATH game mode: the player's view of it.
--
--    * the lane drawn on the ground: your own buildable half, the rest of the
--      lane faintly, the clear core strip and the route itself (stronger while
--      a structure is being placed);
--    * why a structure may not stand where the cursor is;
--    * a small panel: countdown to the next wave, wave number, your roster.
--
--  Everything is read from the rules params the Warpath gadget publishes
--  (LuaRules/Gadgets/warpath/main.lua); the lane is rebuilt here from the
--  same spine with the same code (LuaRules/Gadgets/warpath/lane.lua).
--  In any other game the widget removes itself.
--------------------------------------------------------------------------------

function widget:GetInfo()
	return {
		name    = "Warpath",
		desc    = "Warpath mode: lane overlay, build placement hints, wave countdown and roster panel",
		author  = "SplinterFaction Team",
		date    = "2026-12-19",
		license = "GNU GPL, v2 or later",
		layer   = 1000,
		enabled = true,
	}
end

--------------------------------------------------------------------------------
-- config
--------------------------------------------------------------------------------

local LANE_FILE   = "LuaRules/Gadgets/warpath/lane.lua"
local CONFIG_FILE = "LuaRules/Gadgets/warpath/config.lua"
local FONT_FILE   = "fonts/Saira_SemiCondensed-SemiBold.ttf"

local LAYOUT_NAME  = "warpathpanel"
local POLL_SECONDS = 0.25
local GAME_SPEED   = 30
local MAX_ROWS     = 12      -- roster rows shown before "+N more"

-- panel geometry, at 1080p (scaled with the viewport height)
local PANEL_W   = 240
local PAD       = 8
local TITLE_H   = 24
local LINE_H    = 18
local BAR_H     = 4
local ROW_H     = 22
local FONT_BIG  = 17
local FONT      = 13
local EDGE      = 12
local RANKS_LAYOUT = "ranks"   -- the ranks panel's name in the layout (gui_bastion_ranks.lua)

-- overlay alphas: [strong] while placing a structure, [subtle] otherwise
local ALPHA = {
	strong = { own = 0.30, other = 0.07, core = 0.16, line = 0.60 },
	subtle = { own = 0.07, other = 0.025, core = 0.05, line = 0.22 },
}
local CORE_COLOR  = { 1.0, 0.35, 0.25 }
local OTHER_COLOR = { 0.75, 0.75, 0.75 }
local LINE_COLOR  = { 1.0, 0.9, 0.55 }
local LIFT        = 4        -- elmos the overlay floats above the ground

--------------------------------------------------------------------------------
-- locals
--------------------------------------------------------------------------------

local spGetGameRulesParam = Spring.GetGameRulesParam
local spGetTeamRulesParam = Spring.GetTeamRulesParam
local spGetTeamRulesParams = Spring.GetTeamRulesParams
local spGetGameFrame      = Spring.GetGameFrame
local spGetMyTeamID       = Spring.GetMyTeamID
local spGetActiveCommand  = Spring.GetActiveCommand
local spGetMouseState     = Spring.GetMouseState
local spTraceScreenRay    = Spring.TraceScreenRay
local spGetGroundHeight   = Spring.GetGroundHeight
local spGetBuildFacing    = Spring.GetBuildFacing
local spPos2BuildPos      = Spring.Pos2BuildPos
local spGetViewGeometry   = Spring.GetViewGeometry
local spIsGUIHidden       = Spring.IsGUIHidden
local spGetSpectatingState = Spring.GetSpectatingState

local floor, max, min = math.floor, math.max, math.min
local glColor, glRect, glVertex = gl.Color, gl.Rect, gl.Vertex

local Lane, cfg

local vsx, vsy = spGetViewGeometry()
local scale = vsy / 1080
local font, fontSize

-- what the gadget last said
local state        = 0
local waveFrames   = 0
local nextWave
local waveNumber   = 0
local myTeam
local mySide
local roster       = {}     -- array of {defID, count}
local rosterValue  = 0
local alive        = 0

-- the lane
local lane                  -- the lane BuildList is drawing
local built        = {}     -- [lane number] = { mask, lists = { [end] = { strong, subtle } } } or false
local myLanes      = {}     -- lanes shown now: array of { id, mask, side (0 | 1 | nil), lists }
local lanesSignature
local targetTeam            -- the team my waves march on

-- build placement
local placeRefused        -- reason key, while the cursor is somewhere refused
local placeX, placeZ, placeHX, placeHZ

local pollTimer = 0
local panelX, panelY, panelW, panelH

--------------------------------------------------------------------------------
-- helpers
--------------------------------------------------------------------------------

local function ModeActive()
	if spGetGameRulesParam("warpath_active") == 1 then return true end
	local mo = Spring.GetModOptions and Spring.GetModOptions() or {}
	return mo.warpath == "1" or mo.warpath == 1 or mo.warpath == true
end

local function IsStructure(ud)
	if not ud then return false end
	return ud.isImmobile or ud.isBuilding or (ud.speed or 0) == 0
end

local function LoadFont()
	if font and gl.DeleteFont then gl.DeleteFont(font) end
	font = nil
	fontSize = floor(28 * scale + 0.5)
	if gl.LoadFont then
		local ok, f = pcall(gl.LoadFont, FONT_FILE, fontSize, max(1, floor(fontSize * 0.18)), 1.2)
		if ok and f then font = f end
	end
end

local function Text(s, x, y, size, opts, r, g, b, a)
	if font then
		font:SetTextColor(r, g, b, a or 1)
		font:Print(s, x, y, size, opts)
	else
		glColor(r, g, b, a or 1)
		gl.Text(s, x, y, size, opts)
	end
end

local function TextWidth(s, size)
	if font then return font:GetTextWidth(s) * size end
	return gl.GetTextWidth(s) * size
end

local function Fit(s, size, width)
	if TextWidth(s, size) <= width then return s end
	while #s > 1 and TextWidth(s .. "...", size) > width do
		s = s:sub(1, -2)
	end
	return s .. "..."
end

--------------------------------------------------------------------------------
-- the lane on the ground
--------------------------------------------------------------------------------

local function FreeLists()
	for _, entry in pairs(built) do
		if entry then
			for _, lists in pairs(entry.lists) do
				for _, list in pairs(lists) do gl.DeleteList(list) end
			end
			entry.lists = {}
		end
	end
end

-- Reads one lane's spine and builds it the way the gadget did. false: failed.
local function ReadLane(k)
	local pre = "warpath_lane_" .. k
	local n = spGetGameRulesParam(pre .. "_n")
	if not n or n < 2 then return nil end   -- not published yet: try again later
	local points = {}
	for i = 1, n do
		local x = spGetGameRulesParam(pre .. "_x_" .. i)
		local z = spGetGameRulesParam(pre .. "_z_" .. i)
		if not (x and z) then return nil end
		points[i] = { x, z }
	end
	-- the units whose kinds of movement decide what ground is passable
	local testDef = {}
	for i = 1, spGetGameRulesParam(pre .. "_td_n") or 0 do
		local id = spGetGameRulesParam(pre .. "_td_" .. i)
		if id and UnitDefs[id] then testDef[#testDef + 1] = id end
	end
	local spine = Lane.FromPoints(points)   -- the gadget's own spine, point for point
	local ok, mask = pcall(Lane.Build, spine, cfg, testDef)
	if not ok then
		Spring.Echo("[Warpath] could not build lane " .. k .. ": " .. tostring(mask))
		return false
	end
	Spring.Echo(("[Warpath] widget: lane %d drawn from %d cells"):format(k, mask.count))
	return { mask = mask, lists = {} }
end

-- The lanes to show: those in use that end at my spawner, and the one my
-- waves march along (an ally's, when they joined one); all of them for a
-- spectator.
local function RefreshLanes()
	local spec = spGetSpectatingState()
	local marching = myTeam and spGetTeamRulesParam(myTeam, "warpath_lane")
	local marchEnd = myTeam and spGetTeamRulesParam(myTeam, "warpath_lane_end")
	local shown, parts = {}, {}
	for k = 1, spGetGameRulesParam("warpath_lane_n") or 0 do
		if spGetGameRulesParam("warpath_lane_" .. k .. "_on") == 1 then
			local a = spGetGameRulesParam("warpath_lane_" .. k .. "_a")
			local b = spGetGameRulesParam("warpath_lane_" .. k .. "_b")
			local side
			if not spec then
				if a == myTeam then side = 0
				elseif b == myTeam then side = 1
				elseif k == marching then side = marchEnd end
			end
			if spec or side then
				if built[k] == nil then built[k] = ReadLane(k) end
				local entry = built[k]
				if entry then
					shown[#shown + 1] = { id = k, mask = entry.mask, side = side, entry = entry }
					parts[#parts + 1] = k .. ":" .. tostring(side)
				end
			end
		end
	end
	myLanes = shown
	lanesSignature = table.concat(parts, ",")
end

local function GroundY(x, z)
	return max(spGetGroundHeight(x, z) or 0, 0) + LIFT
end

-- One display list per mode: the lane's cells, merged into strips along each
-- row, coloured by kind (own half / core / the rest), plus the route as a line.
local function BuildList(mode, side, teamColor)
	local a = ALPHA[mode]
	local cell, index, dist, spine = lane.cell, lane.index, lane.dist, lane.spine
	local core = lane.coreHalf
	local lo, hi = Lane.OwnRange(lane, side or -1)
	if side == nil then lo, hi = 1, 0 end   -- nothing is "own"

	-- rows of cells by kind
	local rows, minZ, maxZ = {}, math.huge, -math.huge
	for k, i in pairs(index) do
		if i then
			local cz = floor(k / 8192)
			local cx = k - cz * 8192
			local kind
			if (dist[k] or 0) < core then
				kind = "core"
			else
				local s = spine.s[i] or 0
				kind = (s >= lo and s <= hi) and "own" or "other"
			end
			local row = rows[cz]
			if not row then row = {}; rows[cz] = row end
			row[cx] = kind
			if cz < minZ then minZ = cz end
			if cz > maxZ then maxZ = cz end
		end
	end

	local colors = {
		own   = { teamColor[1], teamColor[2], teamColor[3], a.own },
		other = { OTHER_COLOR[1], OTHER_COLOR[2], OTHER_COLOR[3], a.other },
		core  = { CORE_COLOR[1], CORE_COLOR[2], CORE_COLOR[3], a.core },
	}

	local heights = {}
	local function H(cx, cz)
		local k = cz * 8192 + cx
		local h = heights[k]
		if not h then
			h = GroundY(cx * cell, cz * cell)
			heights[k] = h
		end
		return h
	end

	local function Strip(cx0, cx1, cz)
		local z0, z1 = cz * cell, (cz + 1) * cell
		for cx = cx0, cx1 + 1 do
			local x = cx * cell
			glVertex(x, H(cx, cz), z0)
			glVertex(x, H(cx, cz + 1), z1)
		end
	end

	return gl.CreateList(function()
		for cz = minZ, maxZ do
			local row = rows[cz]
			if row then
				local xs = {}
				for cx in pairs(row) do xs[#xs + 1] = cx end
				table.sort(xs)
				local j = 1
				while j <= #xs do
					local start, kind = xs[j], row[xs[j]]
					local stop = start
					while xs[j + 1] == stop + 1 and row[xs[j + 1]] == kind do
						j = j + 1
						stop = xs[j]
					end
					local c = colors[kind]
					glColor(c[1], c[2], c[3], c[4])
					gl.BeginEnd(GL.TRIANGLE_STRIP, Strip, start, stop, cz)
					j = j + 1
				end
			end
		end
		gl.LineWidth(2)
		glColor(LINE_COLOR[1], LINE_COLOR[2], LINE_COLOR[3], a.line)
		gl.BeginEnd(GL.LINE_STRIP, function()
			for i = 1, spine.n do
				local x, z = spine.x[i], spine.z[i]
				glVertex(x, GroundY(x, z) + 2, z)
			end
		end)
		gl.LineWidth(1)
	end)
end

local function EnsureLists()
	for _, shown in ipairs(myLanes) do
		local key = shown.side or -1
		if not shown.entry.lists[key] then
			local r, g, b = 0.3, 0.8, 1.0
			if myTeam then r, g, b = Spring.GetTeamColor(myTeam) end
			local tc = { r or 0.3, g or 0.8, b or 1.0 }
			lane = shown.mask
			shown.entry.lists[key] = {
				strong = BuildList("strong", shown.side, tc),
				subtle = BuildList("subtle", shown.side, tc),
			}
		end
	end
end

--------------------------------------------------------------------------------
-- build placement
--------------------------------------------------------------------------------

local function ActiveStructure()
	local _, cmdID = spGetActiveCommand()
	if not cmdID or cmdID >= 0 then return nil end
	local ud = UnitDefs[-cmdID]
	if not IsStructure(ud) then return nil end
	return -cmdID, ud
end

local function UpdatePlacement()
	placeRefused = nil
	if #myLanes == 0 or mySide == nil then return end
	if spGetSpectatingState() then return end
	local defID, ud = ActiveStructure()
	if not defID then return end
	local mx, my = spGetMouseState()
	local kind, pos = spTraceScreenRay(mx, my, true)
	if kind ~= "ground" or not pos then return end
	local facing = spGetBuildFacing and spGetBuildFacing() or 0
	local x, y, z = pos[1], pos[2], pos[3]
	if spPos2BuildPos then
		local bx, by, bz = spPos2BuildPos(defID, x, y, z, facing)
		if bx then x, z = bx, bz end
	end
	local hx, hz = (ud.xsize or 2) * 4, (ud.zsize or 2) * 4
	if facing == 1 or facing == 3 then hx, hz = hz, hx end
	-- allowed in any of my lanes
	local ok, reason = false, nil
	for _, shown in ipairs(myLanes) do
		if shown.side then
			local fine, why = Lane.CanBuild(shown.mask, x, z, hx, hz, shown.side)
			if fine then ok = true; break end
			if why ~= "outside" or not reason then reason = why end
		end
	end
	if not ok then
		placeRefused = reason or "outside"
		placeX, placeZ, placeHX, placeHZ = x, z, hx, hz
	end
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
	else
		for id in pairs(UnitDefs) do
			local v = spGetTeamRulesParam(team, "warpath_roster_" .. id)
			if v and v > 0 then list[#list + 1] = { id, v } end
		end
	end
	table.sort(list, function(a, b)
		local ca, cb = UnitDefs[a[1]].metalCost or 0, UnitDefs[b[1]].metalCost or 0
		if ca ~= cb then return ca < cb end
		return a[1] < b[1]
	end)
	return list
end

local function Poll()
	state      = spGetGameRulesParam("warpath_state") or 0
	waveFrames = spGetGameRulesParam("warpath_wave_frames") or 0
	nextWave   = spGetGameRulesParam("warpath_next_wave")
	waveNumber = spGetGameRulesParam("warpath_wave_number") or 0

	myTeam = spGetMyTeamID()
	if myTeam then
		mySide      = spGetTeamRulesParam(myTeam, "warpath_side")
		targetTeam  = spGetTeamRulesParam(myTeam, "warpath_target")
		rosterValue = spGetTeamRulesParam(myTeam, "warpath_roster_value") or 0
		alive       = spGetTeamRulesParam(myTeam, "warpath_alive") or 0
		roster      = ReadRoster(myTeam)
	end

	if state >= 1 then RefreshLanes() end
end

--------------------------------------------------------------------------------
-- panel
--------------------------------------------------------------------------------

local function PanelHeight()
	local rows = min(#roster, MAX_ROWS) + ((#roster > MAX_ROWS) and 1 or 0)
	local h = PAD + TITLE_H
	if state == 0 then
		h = h + LINE_H
	else
		h = h + LINE_H + BAR_H + 6 + LINE_H + LINE_H + 6 + LINE_H      -- countdown, bar, wave, opponent, roster header
		h = h + max(rows, 1) * ROW_H + 4 + LINE_H * 2          -- rows, value, alive
	end
	return floor((h + PAD) * scale)
end

local function Place()
	local w, h = floor(PANEL_W * scale), PanelHeight()
	-- right edge: clear of the minimap (top left), resource bar (top centre),
	-- build menu (left), selection (bottom centre) and the players list with
	-- the abilities above it (bottom right). The TOP edge is what stays put,
	-- just under the ranks panel, so a growing roster makes the panel grow
	-- downwards.
	local L = WG.StaticLayout
	local x = vsx - w - floor(EDGE * scale)
	local top = floor(vsy * 0.72)
	if L and L.GetRect then
		local ok, rx1, ry1, rx2 = pcall(L.GetRect, RANKS_LAYOUT)
		if ok and rx1 and rx2 > x and rx1 < x + w and ry1 > vsy * 0.5 then
			top = min(top, floor(ry1 - EDGE * scale))
		end
	end
	local y = max(0, top - h)
	if L and L.Place then
		local ok, px, py = pcall(L.Place, LAYOUT_NAME, x, y, w, h)
		if ok and px and py then x, y = px, py end
	end
	panelX, panelY, panelW, panelH = x, y, w, h
end

local function FormatTime(seconds)
	seconds = max(0, floor(seconds + 0.5))
	return string.format("%d:%02d", floor(seconds / 60), seconds % 60)
end

local function DrawPanel()
	Place()
	local x0, y0, w, h = panelX, panelY, panelW, panelH
	local s = scale
	local pad = PAD * s
	local x1, x2 = x0 + pad, x0 + w - pad

	glColor(0.04, 0.05, 0.07, 0.72)
	glRect(x0, y0, x0 + w, y0 + h)
	glColor(1, 1, 1, 0.12)
	gl.PolygonMode(GL.FRONT_AND_BACK, GL.LINE)
	glRect(x0, y0, x0 + w, y0 + h)
	gl.PolygonMode(GL.FRONT_AND_BACK, GL.FILL)

	local y = y0 + h - pad
	local big, small = FONT_BIG * s, FONT * s

	-- rects first, text after (one font Begin/End)
	local texts = {}
	local function T(str, tx, ty, size, opts, r, g, b, a)
		texts[#texts + 1] = { str, tx, ty, size, opts, r, g, b, a }
	end

	y = y - TITLE_H * s
	T("Warpath", x1, y + 5 * s, big, "o", 1, 0.85, 0.45, 1)

	if state == 0 then
		y = y - LINE_H * s
		T("Preparing the lane...", x1, y + 4 * s, small, "o", 0.85, 0.85, 0.85, 1)
	else
		-- countdown and bar
		y = y - LINE_H * s
		local remaining = nextWave and (nextWave - spGetGameFrame()) / GAME_SPEED or 0
		local label = (state == 2) and "Game over" or ("Next wave  " .. FormatTime(remaining))
		T(label, x1, y + 4 * s, small, "o", 1, 1, 1, 1)
		y = y - (BAR_H + 6) * s
		local frac = 0
		if state == 1 and waveFrames > 0 and nextWave then
			frac = 1 - max(0, min(1, (nextWave - spGetGameFrame()) / waveFrames))
		end
		glColor(1, 1, 1, 0.12)
		glRect(x1, y + 3 * s, x2, y + (3 + BAR_H) * s)
		glColor(1, 0.75, 0.3, 0.9)
		glRect(x1, y + 3 * s, x1 + (x2 - x1) * frac, y + (3 + BAR_H) * s)

		y = y - LINE_H * s
		T("Wave", x1, y + 4 * s, small, "o", 0.75, 0.75, 0.75, 1)
		T(tostring(waveNumber), x2, y + 4 * s, small, "or", 1, 1, 1, 1)

		-- who my waves march on
		y = y - LINE_H * s
		T("Opponent", x1, y + 4 * s, small, "o", 0.75, 0.75, 0.75, 1)
		local who, r, g, b = "none", 0.75, 0.75, 0.75
		if targetTeam and targetTeam >= 0 then
			local _, leader, _, isAI = Spring.GetTeamInfo(targetTeam, false)
			if isAI then
				local _, name = Spring.GetAIInfo(targetTeam)
				who = name or "AI"
			else
				who = (leader and Spring.GetPlayerInfo(leader, false)) or ("team " .. targetTeam)
			end
			r, g, b = Spring.GetTeamColor(targetTeam)
		end
		T(Fit(who, small, (x2 - x1) * 0.62), x2, y + 4 * s, small, "or", r or 1, g or 1, b or 1, 1)

		y = y - 6 * s
		glColor(1, 1, 1, 0.12)
		glRect(x1, y, x2, y + 1)

		y = y - LINE_H * s
		T("Roster", x1, y + 4 * s, small, "o", 0.75, 0.75, 0.75, 1)

		local icon = (ROW_H - 2) * s
		local shown = min(#roster, MAX_ROWS)
		if #roster == 0 then
			y = y - ROW_H * s
			T("empty: buy units at your spawner", x1, y + 6 * s, small * 0.9, "o", 0.6, 0.6, 0.6, 1)
		end
		for r = 1, shown do
			local defID, count = roster[r][1], roster[r][2]
			local ud = UnitDefs[defID]
			y = y - ROW_H * s
			glColor(1, 1, 1, 1)
			gl.Texture("#" .. defID)
			gl.TexRect(x1, y + 1 * s, x1 + icon, y + 1 * s + icon)
			gl.Texture(false)
			local countText = "x" .. count
			local nameW = (x2 - x1) - icon - 6 * s - TextWidth(countText, small) - 6 * s
			T(Fit(ud.humanName or ud.name or "?", small, nameW), x1 + icon + 6 * s, y + 6 * s, small, "o", 1, 1, 1, 1)
			T(countText, x2, y + 6 * s, small, "or", 1, 0.9, 0.6, 1)
		end
		if #roster > MAX_ROWS then
			y = y - ROW_H * s
			T("+" .. (#roster - MAX_ROWS) .. " more", x1 + icon + 6 * s, y + 6 * s, small, "o", 0.7, 0.7, 0.7, 1)
		end

		y = y - 4 * s
		glColor(1, 1, 1, 0.12)
		glRect(x1, y, x2, y + 1)
		y = y - LINE_H * s
		T("Roster value", x1, y + 4 * s, small, "o", 0.75, 0.75, 0.75, 1)
		T(floor(rosterValue + 0.5) .. " metal", x2, y + 4 * s, small, "or", 0.8, 0.9, 1, 1)
		y = y - LINE_H * s
		T("Wave units alive", x1, y + 4 * s, small, "o", 0.75, 0.75, 0.75, 1)
		T(tostring(floor(alive)), x2, y + 4 * s, small, "or", 1, 1, 1, 1)
	end

	if font then font:Begin() end
	for i = 1, #texts do
		local t = texts[i]
		Text(t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9])
	end
	if font then font:End() end
	glColor(1, 1, 1, 1)
end

--------------------------------------------------------------------------------
-- widget api
--------------------------------------------------------------------------------

function widget:Initialize()
	if not ModeActive() then
		widgetHandler:RemoveWidget(self)
		return
	end
	local okL, L = pcall(VFS.Include, LANE_FILE)
	local okC, C = pcall(VFS.Include, CONFIG_FILE)
	if not (okL and type(L) == "table" and okC and type(C) == "table") then
		Spring.Echo("[Warpath] widget: could not load the lane code or config")
		widgetHandler:RemoveWidget(self)
		return
	end
	Lane, cfg = L, C
	widget:ViewResize(spGetViewGeometry())
	if WG.StaticLayout and WG.StaticLayout.Register then
		pcall(WG.StaticLayout.Register, LAYOUT_NAME, { label = "Warpath" })
	end
	Poll()
end

function widget:Shutdown()
	FreeLists()
	if font and gl.DeleteFont then gl.DeleteFont(font) end
	font = nil
	if WG.StaticLayout and WG.StaticLayout.Unregister then
		pcall(WG.StaticLayout.Unregister, LAYOUT_NAME)
	end
end

function widget:ViewResize(nx, ny)
	vsx, vsy = spGetViewGeometry()
	scale = vsy / 1080
	LoadFont()
end

function widget:Update(dt)
	pollTimer = pollTimer + (dt or 0)
	if pollTimer >= POLL_SECONDS then
		pollTimer = 0
		Poll()
	end
	UpdatePlacement()
end

function widget:PlayerChanged()
	Poll()   -- spectator switched team, or a player became a spectator
end

function widget:DrawWorldPreUnit()
	if #myLanes == 0 or spIsGUIHidden() then return end
	EnsureLists()
	local mode = (ActiveStructure() and not spGetSpectatingState()) and "strong" or "subtle"
	gl.DepthTest(true)
	gl.DepthMask(false)
	gl.PolygonOffset(-2, -2)
	gl.Blending(GL.SRC_ALPHA, GL.ONE_MINUS_SRC_ALPHA)
	for _, shown in ipairs(myLanes) do
		local lists = shown.entry.lists[shown.side or -1]
		if lists and lists[mode] then gl.CallList(lists[mode]) end
	end
	gl.PolygonOffset(false)
	gl.DepthMask(false)
	gl.DepthTest(false)
	glColor(1, 1, 1, 1)
end

function widget:DrawWorld()
	if not placeRefused or spIsGUIHidden() then return end
	local x, z, hx, hz = placeX, placeZ, placeHX, placeHZ
	gl.DepthTest(false)
	gl.LineWidth(2.5)
	glColor(1, 0.25, 0.2, 0.9)
	gl.BeginEnd(GL.LINE_LOOP, function()
		glVertex(x - hx, GroundY(x - hx, z - hz), z - hz)
		glVertex(x + hx, GroundY(x + hx, z - hz), z - hz)
		glVertex(x + hx, GroundY(x + hx, z + hz), z + hz)
		glVertex(x - hx, GroundY(x - hx, z + hz), z + hz)
	end)
	gl.LineWidth(1)
	glColor(1, 1, 1, 1)
end

function widget:DrawScreen()
	if spIsGUIHidden() then return end
	DrawPanel()
	if placeRefused then
		local text = (Lane.reasonText and Lane.reasonText[placeRefused]) or "Cannot build here"
		local mx, my = spGetMouseState()
		local size = FONT * 1.15 * scale
		if font then font:Begin() end
		Text(text, mx + 22 * scale, my - 30 * scale, size, "o", 1, 0.45, 0.4, 1)
		if font then font:End() end
		glColor(1, 1, 1, 1)
	end
end
