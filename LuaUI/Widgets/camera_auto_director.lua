function widget:GetInfo()
	return {
		name      = "Auto Director",
		desc      = "Spectator cameraman: finds the fights, big moments and build-ups and frames them. /autocam toggles it.",
		author    = "SplinterFaction",
		date      = "December 2026",
		license   = "GNU GPL, v2 or later",
		layer     = 0,
		enabled   = true,
	}
end

--------------------------------------------------------------------------------
-- How it works
--
--   1. Interest map.  The map is a coarse grid.  Damage and deaths add "heat"
--      to a cell, weighted by the metal value hurt, and the heat fades in a few
--      seconds.  Once a second a census of every unit also finds "tension":
--      places where one side's army stands close to another side's units, so
--      the camera can be there before the first shot.
--   2. Director.  Picks what to show.  Scripted beats (a commander in danger
--      or dying, a huge unit finishing, a tech level reached) go first.  Then
--      the hottest place, with a minimum hold, a margin a rival has to win by,
--      and a penalty for staying too long.  When nothing is going on it tours
--      armies on the move, big construction and the side seen least.
--   3. Operator.  Moves the camera: a glide to a nearby target, a cut to a far
--      one, zoom to fit the fight, a slow push-in while a shot is held.
--
-- Shot timing uses real time, heat uses game time, so it behaves at any game
-- speed.  Moving the camera yourself pauses it; it resumes after RESUME_DELAY.
--------------------------------------------------------------------------------

local CFG = {
	cell           = 512,   -- grid cell size in elmos (grows on huge maps)
	maxGrid        = 32,    -- most cells along one side

	heatHalfLife   = 4.0,   -- seconds of game time
	killBonus      = 0.5,   -- extra heat for a kill, as a share of the unit's value
	paralyzeScale  = 0.3,
	tensionWeight  = 0.08,  -- army value standing near the enemy, against value being destroyed

	minHold        = 4.0,   -- a shot lasts at least this long
	lingerHold     = 3.0,   -- ... or this long once its fight has died
	fillerHold     = 10.0,  -- quiet-time shots
	deadLinger     = 6.0,   -- stay this long after a fight goes quiet, in case it flares up again
	reframeAfter   = 20,    -- a long fight gets a new angle this often
	cutawayAfter   = 40,    -- ... and a short look elsewhere after this long
	cutawayHold    = 5.0,
	hysteresis     = 1.4,   -- a rival must beat the current shot by this factor
	staleStart     = 18,    -- the current shot starts losing value after this long
	staleEnd       = 40,
	staleFloor     = 0.5,
	recentPenalty  = 0.6,   -- a place shown in the last recentWindow seconds scores this much
	recentWindow   = 15,
	activeFrac     = 0.003, -- a place is "active" above this share of all unit value alive
	activeMin      = 40,

	resumeDelay    = 10,    -- seconds after the user's last camera move
	majorCost      = 6000,  -- units at least this costly get a "completed" / "lost" beat
	buildShowCost  = 1500,  -- quiet-time: construction at least this costly is worth a look
	comValue       = 1500,  -- commanders count as at least this much metal

	minDist        = 1200,
	maxDist        = 4500,
	yawVariety     = 0.30,  -- radians either side of north a cut may pick; 0 = always north-up
}

--------------------------------------------------------------------------------
-- Speedups
--------------------------------------------------------------------------------

local spGetUnitPosition   = Spring.GetUnitPosition
local spGetUnitHealth     = Spring.GetUnitHealth
local spGetUnitDefID      = Spring.GetUnitDefID
local spGetUnitTeam       = Spring.GetUnitTeam
local spGetUnitAllyTeam   = Spring.GetUnitAllyTeam
local spGetGameFrame      = Spring.GetGameFrame
local spGetCameraState    = Spring.GetCameraState
local spSetCameraState    = Spring.SetCameraState
local spGetGroundHeight   = Spring.GetGroundHeight
local spGetSpectatingState = Spring.GetSpectatingState
local spEcho              = Spring.Echo

local floor, sqrt, abs, min, max, exp, random = math.floor, math.sqrt, math.abs, math.min, math.max, math.exp, math.random

local mapX, mapZ = Game.mapSizeX, Game.mapSizeZ
local gaiaTeam = Spring.GetGaiaTeamID()

--------------------------------------------------------------------------------
-- Unit classification
--------------------------------------------------------------------------------

local defValue, defHealth, defName = {}, {}, {}
local defCom, defArmedMobile, defAir, defMajor = {}, {}, {}, {}

for udid, ud in pairs(UnitDefs) do
	local cp = ud.customParams or {}
	local v = ud.metalCost or 0
	if v > 1000000 then v = 0 end     -- helper units with a nonsense cost
	local isCom = (cp.iscommander ~= nil) and (cp.iscommander ~= "0")
	if isCom then
		v = max(v, CFG.comValue)
		defCom[udid] = true
	end
	defValue[udid]  = v
	defHealth[udid] = max(ud.health or 1, 1)
	defName[udid]   = (ud.translatedHumanName or ud.humanName or ud.name):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	if ud.canFly then
		defAir[udid] = true
	end
	local armed = false
	for _, w in ipairs(ud.weapons or {}) do
		local wd = WeaponDefs[w.weaponDef]
		if wd and wd.type ~= "Shield" and not wd.name:find("dummy", 1, true) then
			armed = true
			break
		end
	end
	if armed and (not ud.canFly) and (not ud.isImmobile) and (ud.speed or 0) > 0 then
		defArmedMobile[udid] = true
	end
	if v >= CFG.majorCost and not isCom then
		defMajor[udid] = true
	end
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

local CELL, GW, GH

local units     = {}   -- [unitID] = {def, team, ally, built, hit, x, z, dangerAt}
local heat      = {}   -- [cell] = {value, value*x, value*z, value*(x^2+z^2)}
local pend      = {}   -- [unitID] = heat waiting for a position lookup
local tension   = {}   -- [cell] = {t, x, z, r, a, b}
local census    = {}   -- [ally] = {m, s, mx, mz, ax, az, aw} each a sparse [cell] table
local moving    = {}   -- [cell] = {v, x, z}
local totalValue = 0
local techSeen  = {}   -- [team] = highest tech level seen
local comBorn   = {}   -- [team] = {frame, x, z} of the last commander created (morphs)
local deferred  = {}   -- commander deaths waiting to be told apart from morphs

local beats     = {}   -- pending scripted moments
local shot      = nil  -- what is on screen
local recent    = {}   -- places shown lately: {x, z, t}
local screenTime = {}  -- [ally] = seconds on screen
local fillerTurn = 0

local caption, captionUntil, captionFrom = nil, 0, 0

local isSpec       = false
local userEnabled  = nil     -- nil = decide from how the game started
local gameOver     = false
local realNow      = 0       -- director clock
local simClock     = false   -- testing: run the director on game time
local logging      = false
local tickAccum    = 0
local overrideUntil = nil
local userSnap     = nil
local lastSet      = nil     -- camera values read back after our last set
local cam          = {valid = false, x = 0, z = 0, dist = 2500, rx = 2.5, ry = 0}
local SPRING_MODE  = 2


--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

local function clamp(v, lo, hi)
	if v < lo then return lo elseif v > hi then return hi end
	return v
end

local function cellOf(x, z)
	local cx = clamp(floor(x / CELL), 0, GW - 1)
	local cz = clamp(floor(z / CELL), 0, GH - 1)
	return cz * GW + cx + 1
end

local function log(...)
	if logging then
		spEcho("[AutoCam] f=" .. spGetGameFrame() .. string.format(" t=%.1f", realNow), ...)
	end
end

local hud, document, view     -- the RmlUi panel; nil when it could not be loaded

local teamNameCache = {}
local function teamName(team)
	local cached = teamNameCache[team]
	if cached then return cached end
	local name
	local _, leader, _, isAI = Spring.GetTeamInfo(team, false)
	if isAI then
		local _, aiName = Spring.GetAIInfo(team)
		name = aiName
	elseif leader then
		name = Spring.GetPlayerInfo(leader, false)
	end
	name = name or ("Team " .. team)
	if hud then
		-- captions are RML: the name in the team's color
		local r, g, b = Spring.GetTeamColor(team)
		name = string.format('<span style="color: %s;">%s</span>', hud.ReadableColor(r, g, b), hud.Escape(name))
	end
	teamNameCache[team] = name
	return name
end

local function setCaption(text, seconds)
	caption = text
	captionFrom = realNow
	captionUntil = realNow + (seconds or 6)
end

--------------------------------------------------------------------------------
-- Interest map: heat
--------------------------------------------------------------------------------

local function addHeat(x, z, v)
	if v <= 0 then return end
	local i = cellOf(x, z)
	local h = heat[i]
	if h then
		h[1] = h[1] + v
		h[2] = h[2] + v * x
		h[3] = h[3] + v * z
		h[4] = h[4] + v * (x * x + z * z)
	else
		heat[i] = {v, v * x, v * z, v * (x * x + z * z)}
	end
end

local function flushPending()
	for id, v in pairs(pend) do
		local x, _, z = spGetUnitPosition(id)
		if x then addHeat(x, z, v) end
		pend[id] = nil
	end
end

local function decayHeat(seconds)
	local f = 0.5 ^ (seconds / CFG.heatHalfLife)
	for i, h in pairs(heat) do
		local v = h[1] * f
		if v < 0.5 then
			heat[i] = nil
		else
			h[1] = v
			h[2] = h[2] * f
			h[3] = h[3] * f
			h[4] = h[4] * f
		end
	end
end

--------------------------------------------------------------------------------
-- Unit registry
--------------------------------------------------------------------------------

local function addUnit(unitID, unitDefID, unitTeam, built)
	if unitTeam == gaiaTeam or not unitDefID then return end
	if (defValue[unitDefID] or 0) <= 0 then return end
	local u = units[unitID]
	if not u then
		u = {}
		units[unitID] = u
	end
	u.def   = unitDefID
	u.team  = unitTeam
	u.ally  = spGetUnitAllyTeam(unitID)
	u.built = built
end

local function pushBeat(b)
	b.born = realNow
	beats[#beats + 1] = b
	log("beat queued", b.kind, "tier", b.tier, b.caption or "")
end

--------------------------------------------------------------------------------
-- Interest map: census (once a second)
--------------------------------------------------------------------------------

local function newAlly()
	return {m = {}, s = {}, mx = {}, mz = {}, ax = {}, az = {}, aw = {}}
end

local function findCommander(team)
	for id, u in pairs(units) do
		if u.team == team and defCom[u.def] and u.x then
			return id, u
		end
	end
end

local function runCensus(frame)
	local per, mov = {}, {}
	local total = 0
	for id, u in pairs(units) do
		local x, _, z = spGetUnitPosition(id)
		if x and u.ally then
			local d = u.def
			local v = defValue[d]
			total = total + v
			if not defAir[d] then
				local i = cellOf(x, z)
				local a = per[u.ally]
				if not a then
					a = newAlly()
					per[u.ally] = a
				end
				if u.built and defArmedMobile[d] then
					a.m[i]  = (a.m[i] or 0) + v
					a.mx[i] = (a.mx[i] or 0) + v * x
					a.mz[i] = (a.mz[i] or 0) + v * z
					if u.x then
						local dx, dz = x - u.x, z - u.z
						if dx * dx + dz * dz > 400 then
							local mv = mov[i]
							if mv then
								mv[1] = mv[1] + v; mv[2] = mv[2] + v * x; mv[3] = mv[3] + v * z
							else
								mov[i] = {v, v * x, v * z}
							end
						end
					end
				else
					a.s[i] = (a.s[i] or 0) + (u.built and v or v * 0.5)
				end
				a.ax[i] = (a.ax[i] or 0) + v * x
				a.az[i] = (a.az[i] or 0) + v * z
				a.aw[i] = (a.aw[i] or 0) + v
			end

			-- a commander that is losing
			if defCom[d] and u.hit and frame - u.hit < 90 and (not u.dangerAt or frame - u.dangerAt > 1200) then
				local hp, maxHp = spGetUnitHealth(id)
				if hp and maxHp and maxHp > 0 and hp / maxHp < 0.5 then
					u.dangerAt = frame
					pushBeat({kind = "comdanger", tier = 2, follow = id, x = x, z = z, r = 300, hold = 5, expire = 8,
						caption = teamName(u.team) .. "'s " .. defName[d] .. " is in danger"})
				end
			end
			u.x, u.z = x, z
		end
	end
	census, moving, totalValue = per, mov, total

	-- tension: an army next to somebody else's units
	local tens = {}
	local done = {}
	for _, A in pairs(per) do
		for i in pairs(A.m) do
			if not done[i] then
				done[i] = true
				local cx = (i - 1) % GW
				local cz = floor((i - 1) / GW)
				local sums = {}
				for dz = -1, 1 do
					local nz = cz + dz
					if nz >= 0 and nz < GH then
						for dx = -1, 1 do
							local nx = cx + dx
							if nx >= 0 and nx < GW then
								local j = nz * GW + nx + 1
								for b, B in pairs(per) do
									local w = B.aw[j]
									if w then
										local s = sums[b]
										if not s then
											s = {0, 0, 0, 0, 0, 0, 0}   -- M, S, MX, MZ, AX, AZ, AW
											sums[b] = s
										end
										local m = B.m[j]
										if m then
											s[1] = s[1] + m; s[3] = s[3] + B.mx[j]; s[4] = s[4] + B.mz[j]
										end
										s[2] = s[2] + (B.s[j] or 0)
										s[5] = s[5] + B.ax[j]; s[6] = s[6] + B.az[j]; s[7] = s[7] + w
									end
								end
							end
						end
					end
				end
				local best, bestA
				for a, s in pairs(sums) do
					if s[1] > 0 then
						local enemy = 0
						for b, e in pairs(sums) do
							if b ~= a then enemy = enemy + e[1] + 0.5 * e[2] end
						end
						local t = min(s[1], enemy)
						if t > 0 and (not best or t > best) then
							best, bestA = t, a
						end
					end
				end
				if best then
					local s = sums[bestA]
					local ax, az = s[3] / s[1], s[4] / s[1]
					local ex, ez, ew, bestB, bestBW = 0, 0, 0, nil, 0
					for b, e in pairs(sums) do
						if b ~= bestA then
							ex = ex + e[5]; ez = ez + e[6]; ew = ew + e[7]
							if e[7] > bestBW then bestB, bestBW = b, e[7] end
						end
					end
					ex, ez = ex / ew, ez / ew
					local half = 0.5 * sqrt((ax - ex) ^ 2 + (az - ez) ^ 2)
					tens[i] = {best, (ax + ex) * 0.5, (az + ez) * 0.5, half + 250, bestA, bestB}
				end
			end
		end
	end
	tension = tens

	-- tech levels
	for _, team in ipairs(Spring.GetTeamList()) do
		if team ~= gaiaTeam then
			local lvl = -1
			for n = 4, 0, -1 do
				local p = Spring.GetTeamRulesParam(team, "technology:tech" .. n)
				if p and p >= 1 then lvl = n; break end
			end
			local seen = techSeen[team]
			if seen and lvl > seen and lvl >= 2 then
				local id, u = findCommander(team)
				local text = teamName(team) .. " reaches Tech " .. lvl
				if id then
					pushBeat({kind = "techup", tier = 1, follow = id, x = u.x, z = u.z, r = 350, hold = 4.5, expire = 12,
						score = 0.03 * total, caption = text})
				else
					setCaption(text)
				end
			end
			if not seen or lvl > seen then techSeen[team] = lvl end
		end
	end
end

--------------------------------------------------------------------------------
-- Hotspots
--------------------------------------------------------------------------------

local function activeThreshold()
	return max(CFG.activeMin, CFG.activeFrac * totalValue)
end

local function buildCandidates()
	local cands = {}
	local centres = {}
	for i in pairs(heat) do centres[i] = true end
	for i in pairs(tension) do centres[i] = true end
	local wT = CFG.tensionWeight
	for i in pairs(centres) do
		local cx = (i - 1) % GW
		local cz = floor((i - 1) / GW)
		local H, X, Z, Q = 0, 0, 0, 0
		for dz = -1, 1 do
			local nz = cz + dz
			if nz >= 0 and nz < GH then
				for dx = -1, 1 do
					local nx = cx + dx
					if nx >= 0 and nx < GW then
						local h = heat[nz * GW + nx + 1]
						if h then
							H = H + h[1]; X = X + h[2]; Z = Z + h[3]; Q = Q + h[4]
						end
					end
				end
			end
		end
		local t = tension[i]
		local wt = t and (wT * t[1]) or 0
		local score = H + wt
		if score > 1 then
			local x, z, r = 0, 0, 0
			if H > 0 then
				local hx, hz = X / H, Z / H
				local var = Q / H - (hx * hx + hz * hz)
				x, z, r = hx * H, hz * H, 1.7 * sqrt(max(var, 0)) * H
			end
			if t then
				x = x + t[2] * wt; z = z + t[3] * wt; r = r + t[4] * wt
			end
			cands[#cands + 1] = {score = score, heat = H, x = x / score, z = z / score, r = r / score,
				a = t and t[5], b = t and t[6]}
		end
	end
	table.sort(cands, function(p, q) return p.score > q.score end)
	-- keep the best of each neighbourhood
	local out = {}
	local sep2 = (1.6 * CELL) ^ 2
	for _, c in ipairs(cands) do
		local ok = true
		for _, o in ipairs(out) do
			if (c.x - o.x) ^ 2 + (c.z - o.z) ^ 2 < sep2 then ok = false; break end
		end
		if ok then
			out[#out + 1] = c
			if #out >= 6 then break end
		end
	end
	return out
end

--------------------------------------------------------------------------------
-- Shots
--------------------------------------------------------------------------------

local function distForRadius(r)
	return clamp(r * 2.4 + 600, CFG.minDist, min(CFG.maxDist, max(mapX, mapZ) * 0.9))
end

local function alliesAt(x, z)
	local i = cellOf(x, z)
	local cx = (i - 1) % GW
	local cz = floor((i - 1) / GW)
	local sums, total = {}, 0
	for dz = -1, 1 do
		for dx = -1, 1 do
			local nx, nz = cx + dx, cz + dz
			if nx >= 0 and nx < GW and nz >= 0 and nz < GH then
				local j = nz * GW + nx + 1
				for a, A in pairs(census) do
					local w = A.aw[j]
					if w then
						sums[a] = (sums[a] or 0) + w
						total = total + w
					end
				end
			end
		end
	end
	local out = {}
	for a, w in pairs(sums) do
		if w > 0.25 * total then out[#out + 1] = a end
	end
	return out
end

local function startShot(s, why)
	local now = realNow
	if shot then
		recent[#recent + 1] = {x = shot.x, z = shot.z, t = now}
		if #recent > 12 then table.remove(recent, 1) end
	end
	s.start  = now
	s.since  = s.since or now
	s.tier   = s.tier or 0
	s.hold   = s.hold or CFG.minHold
	s.r      = s.r or 500
	s.allies = alliesAt(s.x, s.z)
	-- cut or glide
	local d = cam.valid and sqrt((s.x - cam.x) ^ 2 + (s.z - cam.z) ^ 2) or math.huge
	s.cut = d > max(1400, cam.dist * 0.9)
	if s.cut or s.newAngle then
		s.yaw = (CFG.yawVariety > 0) and ((random() * 2 - 1) * CFG.yawVariety) or 0
	else
		s.yaw = clamp(cam.ry, -CFG.yawVariety, CFG.yawVariety)
	end
	s.yawDir = (random() < 0.5) and -1 or 1
	shot = s
	if s.caption then setCaption(s.caption) end
	log(s.cut and "CUT" or "GLIDE", s.kind, why or "", string.format("pos=%d,%d r=%d live=%.0f thr=%.0f", s.x, s.z, s.r, s.live or 0, activeThreshold()), s.caption or "")
end

local function nearRecent(x, z, now)
	local lim2 = (1.5 * CELL) ^ 2
	if shot and (shot.x - x) ^ 2 + (shot.z - z) ^ 2 < lim2 then return true end
	for i = #recent, 1, -1 do
		local p = recent[i]
		if now - p.t > CFG.recentWindow then break end
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < lim2 then return true end
	end
	return false
end

-- quiet-time shots, tried in rotation
local function fillerArmy()
	local best, bv = nil, max(300, 0.02 * totalValue)
	for _, mv in pairs(moving) do
		if mv[1] > bv and not nearRecent(mv[2] / mv[1], mv[3] / mv[1], realNow) then
			best, bv = mv, mv[1]
		end
	end
	if best then
		return {kind = "army", x = best[2] / best[1], z = best[3] / best[1], r = 600, hold = CFG.fillerHold}
	end
end

local function fillerBuild()
	local bestID, bestU, bv = nil, nil, CFG.buildShowCost
	for id, u in pairs(units) do
		if not u.built and u.x and defValue[u.def] >= bv and not nearRecent(u.x, u.z, realNow) then
			bestID, bestU, bv = id, u, defValue[u.def]
		end
	end
	if bestID then
		return {kind = "build", x = bestU.x, z = bestU.z, r = 350, follow = bestID, hold = CFG.fillerHold,
			caption = teamName(bestU.team) .. " is building: " .. defName[bestU.def]}
	end
end

local function fillerBase()
	local order = {}
	for a in pairs(census) do order[#order + 1] = a end
	table.sort(order, function(p, q) return (screenTime[p] or 0) < (screenTime[q] or 0) end)
	for _, a in ipairs(order) do
		local A = census[a]
		local best, bw = nil, 0
		for i, w in pairs(A.aw) do
			if w > bw then
				local x, z = A.ax[i] / w, A.az[i] / w
				if not nearRecent(x, z, realNow) then best, bw = i, w end
			end
		end
		if best then
			return {kind = "base", x = A.ax[best] / bw, z = A.az[best] / bw, r = 700, hold = CFG.fillerHold}
		end
	end
end

local fillers = {fillerArmy, fillerBuild, fillerBase}

local function nextFiller()
	for n = 1, #fillers do
		fillerTurn = fillerTurn % #fillers + 1
		local s = fillers[fillerTurn]()
		if s then
			s.filler = true
			return s
		end
	end
end

--------------------------------------------------------------------------------
-- Director
--------------------------------------------------------------------------------

local function directorTick()
	local now = realNow
	local thr = activeThreshold()
	local cands = buildCandidates()

	-- drop beats nobody got to in time
	for i = #beats, 1, -1 do
		if now - beats[i].born > (beats[i].expire or 10) then table.remove(beats, i) end
	end

	-- what is the current shot worth now?
	local held, curTier = math.huge, 0
	local linked
	if shot then
		held = now - shot.start
		curTier = (held < shot.hold) and shot.tier or 0
		local lim2 = (1.5 * CELL) ^ 2
		local sx, sz = shot.x, shot.z
		if shot.follow then
			local u = units[shot.follow]
			if u and u.x then sx, sz = u.x, u.z end
		end
		for _, c in ipairs(cands) do
			if (c.x - sx) ^ 2 + (c.z - sz) ^ 2 < lim2 then linked = c; break end
		end
		shot.live = linked and linked.score or 0
		if shot.live > thr then
			shot.deadSince = nil
		elseif not shot.deadSince then
			shot.deadSince = now
		end
		if linked and not shot.follow then
			shot.x, shot.z = linked.x, linked.z
			shot.r = max(linked.r, 300)
			if shot.filler and linked.score > thr then
				shot.filler = nil       -- the quiet shot turned into a fight
				shot.kind = "fight"
			end
		end
	end

	-- scripted beats
	local bi, beat
	for i, b in ipairs(beats) do
		if not beat or b.tier > beat.tier or (b.tier == beat.tier and (b.score or 0) > (beat.score or 0)) then
			bi, beat = i, b
		end
	end
	if beat then
		local take = false
		if not shot then
			take = true
		elseif beat.tier >= 3 then
			take = (curTier < 3) and held >= 1.2
		elseif beat.tier == 2 then
			take = (curTier < 2) and held >= CFG.minHold
		else
			take = (curTier == 0) and held >= CFG.minHold and (shot.live or 0) * CFG.hysteresis < (beat.score or thr)
		end
		if take then
			table.remove(beats, bi)
			if beat.follow then
				local u = units[beat.follow]
				if u and u.x then beat.x, beat.z = u.x, u.z else beat.follow = nil end
			end
			startShot(beat, "beat")
			return
		end
	end

	if shot and curTier > 0 then return end    -- a beat is being held

	-- the best place that is not the one on screen
	local best, bestEff
	for _, c in ipairs(cands) do
		if c ~= linked then
			local eff = c.score
			if nearRecent(c.x, c.z, now) then eff = eff * CFG.recentPenalty end
			if not best or eff > bestEff then best, bestEff = c, eff end
		end
	end

	if not shot then
		if best and bestEff > thr then
			startShot({kind = "fight", x = best.x, z = best.z, r = max(best.r, 300), live = best.score}, "first")
		else
			local f = nextFiller()
			if f then startShot(f, "first") end
		end
		return
	end

	local curLive = shot.live or 0
	local stale = 1
	local covered = now - shot.since
	if covered > CFG.staleStart then
		stale = max(CFG.staleFloor, 1 - (1 - CFG.staleFloor) * (covered - CFG.staleStart) / (CFG.staleEnd - CFG.staleStart))
	end
	local curEff = curLive * CFG.hysteresis * stale
	local curActive = curLive > thr

	if best and bestEff > thr and bestEff > curEff then
		local need = curActive and CFG.minHold or CFG.lingerHold
		if shot.filler then need = CFG.minHold end
		if held >= need then
			startShot({kind = "fight", x = best.x, z = best.z, r = max(best.r, 300), live = best.score},
				string.format("score %.0f beats %.0f", bestEff, curEff))
		end
		return
	end

	if not curActive then
		local ready
		if shot.filler then
			ready = held >= shot.hold
		else
			ready = held >= CFG.lingerHold and shot.deadSince and now - shot.deadSince >= CFG.deadLinger
		end
		if ready then
			local f = nextFiller()
			if f then startShot(f, "quiet") end
		end
		return
	end

	-- one long fight and nothing else worth showing: keep it from going static
	if now - shot.since >= CFG.cutawayAfter and held >= CFG.minHold then
		local f = nextFiller()
		if f then
			f.hold = CFG.cutawayHold
			startShot(f, "cutaway")
			return
		end
		shot.since = now
	end
	if held >= CFG.reframeAfter then
		startShot({kind = "fight", x = shot.x, z = shot.z, r = shot.r, live = curLive, since = shot.since,
			follow = shot.follow, newAngle = true}, "new angle")
	end
end

--------------------------------------------------------------------------------
-- Camera operator
--------------------------------------------------------------------------------

local function applyCamera()
	local margin = min(cam.dist * 0.35, mapX * 0.45, mapZ * 0.45)   -- keeps most of the void beyond the map edge out of frame
	local px = clamp(cam.x, margin, mapX - margin)
	local pz = clamp(cam.z, margin, mapZ - margin)
	spSetCameraState({
		name = "spring", mode = SPRING_MODE,
		px = px, py = max(spGetGroundHeight(px, pz) or 0, 0), pz = pz,
		rx = cam.rx, ry = cam.ry, rz = 0, dist = cam.dist,
	}, 0)
	local s = spGetCameraState()
	lastSet = {s.px, s.pz, s.dist, s.rx, s.ry}
end

local function operate(dt)
	if not shot then return end
	if dt > 0.1 then dt = 0.1 end
	local age = realNow - shot.start

	local tx, tz = shot.x, shot.z
	if shot.follow then
		local x, _, z = spGetUnitPosition(shot.follow)
		if x then
			tx, tz = x, z
			shot.x, shot.z = x, z
		else
			shot.follow = nil
		end
	end
	local wantDist = distForRadius(shot.r) * (1.05 - 0.10 * min(age / 25, 1))    -- slow push-in
	local wantRx   = 2.30 + 0.30 * clamp((wantDist - CFG.minDist) / 2400, 0, 1) -- closer shots look lower
	local wantRy   = shot.yaw + shot.yawDir * min(0.006 * age, 0.12)             -- slow drift

	if shot.cut or not cam.valid then
		cam.x, cam.z, cam.dist, cam.rx, cam.ry = tx, tz, wantDist, wantRx, wantRy
		cam.valid = true
		shot.cut = false
	else
		local tauPos  = shot.follow and 0.35 or ((age < 1.5) and 0.4 or 1.0)
		local tauDist = (age < 1.5) and 0.5 or 1.6
		local kp = 1 - exp(-dt / tauPos)
		local kd = 1 - exp(-dt / tauDist)
		local ka = 1 - exp(-dt / 0.8)
		cam.x    = cam.x + (tx - cam.x) * kp
		cam.z    = cam.z + (tz - cam.z) * kp
		cam.dist = cam.dist + (wantDist - cam.dist) * kd
		cam.rx   = cam.rx + (wantRx - cam.rx) * ka
		cam.ry   = cam.ry + (wantRy - cam.ry) * ka
	end
	applyCamera()

	for _, a in ipairs(shot.allies or {}) do
		screenTime[a] = (screenTime[a] or 0) + dt
	end
end

--------------------------------------------------------------------------------
-- On / off
--------------------------------------------------------------------------------

local function lockedToPlayer()
	local api = WG['advplayerlist_api']
	return api and api.GetLockPlayerID and api.GetLockPlayerID() ~= nil
end

local function wantsToRun()
	return isSpec and userEnabled and not gameOver and spGetGameFrame() > 0
end

local function setEnabled(on)
	userEnabled = on
	shot, lastSet, overrideUntil, userSnap = nil, nil, nil, nil
	cam.valid = false
	spEcho("Auto Director: " .. (on and "on" or "off"))
end

local function camChanged(s, ref)
	return abs(s.px - ref[1]) > 3 or abs(s.pz - ref[2]) > 3 or abs((s.dist or 0) - ref[3]) > 3
		or abs((s.rx or 0) - ref[4]) > 0.005 or abs((s.ry or 0) - ref[5]) > 0.005
end

local function step(dt)
	realNow = realNow + dt
	if not wantsToRun() or lockedToPlayer() then
		lastSet = nil
		return
	end

	-- did the user move the camera?
	local s = spGetCameraState()
	if lastSet and (s.mode ~= SPRING_MODE or camChanged(s, lastSet)) then
		overrideUntil = realNow + CFG.resumeDelay
		log("manual camera, pausing", string.format("mode=%s d=(%.1f %.1f %.1f %.4f %.4f)", tostring(s.mode),
			s.px - lastSet[1], s.pz - lastSet[2], (s.dist or 0) - lastSet[3], (s.rx or 0) - lastSet[4], (s.ry or 0) - lastSet[5]))
		lastSet = nil
	end
	if overrideUntil then
		local snap = {s.px or 0, s.pz or 0, s.dist or 0, s.rx or 0, s.ry or 0}
		if userSnap and camChanged(s, userSnap) then
			overrideUntil = realNow + CFG.resumeDelay
		end
		userSnap = snap
		if realNow < overrideUntil then return end
		overrideUntil, userSnap = nil, nil
		if s.mode == SPRING_MODE and s.dist then
			cam.x, cam.z, cam.dist, cam.rx = s.px, s.pz, s.dist, s.rx
			cam.ry = (abs(s.ry) < 1) and s.ry or 0
			cam.valid = true
		else
			cam.valid = false
		end
		shot = nil      -- pick afresh
		log("resuming")
	end

	tickAccum = tickAccum + dt
	if tickAccum >= 0.4 or not shot then
		tickAccum = 0
		directorTick()
	end
	operate(dt)
end

local updatePanel     -- defined with the panel, further down

function widget:Update(dt)
	if not simClock then step(dt) end
	updatePanel(dt)
end

--------------------------------------------------------------------------------
-- Game events
--------------------------------------------------------------------------------

function widget:GameFrame(n)
	if n % 8 == 0 then flushPending() end
	if n % 15 == 7 then decayHeat(0.5) end
	if n % 30 == 11 then runCensus(n) end

	if #deferred > 0 then
		for i = #deferred, 1, -1 do
			local d = deferred[i]
			if n - d.frame >= 3 then
				table.remove(deferred, i)
				local born = comBorn[d.team]
				local morph = born and abs(born.frame - d.frame) <= 3 and (born.x - d.x) ^ 2 + (born.z - d.z) ^ 2 < 200 * 200
				if not morph then
					addHeat(d.x, d.z, d.value * CFG.killBonus)
					pushBeat({kind = "comdeath", tier = 3, x = d.x, z = d.z, r = 450, hold = 5.5, expire = 6,
						caption = teamName(d.team) .. "'s " .. d.name .. " destroyed"})
				end
			end
		end
	end

	if simClock and n % 3 == 0 then step(0.1) end
end

function widget:UnitCreated(unitID, unitDefID, unitTeam)
	addUnit(unitID, unitDefID, unitTeam, false)
	if defCom[unitDefID] then
		local x, _, z = spGetUnitPosition(unitID)
		if x then comBorn[unitTeam] = {frame = spGetGameFrame(), x = x, z = z} end
	end
end

function widget:UnitFinished(unitID, unitDefID, unitTeam)
	addUnit(unitID, unitDefID, unitTeam, true)
	if defMajor[unitDefID] and units[unitID] then
		local x, _, z = spGetUnitPosition(unitID)
		if x then
			pushBeat({kind = "majorbuilt", tier = 1, follow = unitID, x = x, z = z, r = 350, hold = 4.5, expire = 10,
				score = defValue[unitDefID] * 0.25,
				caption = teamName(unitTeam) .. " completes: " .. defName[unitDefID]})
		end
	end
end

function widget:UnitEnteredLos(unitID, unitTeam)
	if not units[unitID] then
		local _, _, _, _, bp = spGetUnitHealth(unitID)
		addUnit(unitID, spGetUnitDefID(unitID), unitTeam, (bp or 1) >= 1)
	end
end

function widget:UnitGiven(unitID, unitDefID, unitTeam)
	local u = units[unitID]
	if u then
		u.team = unitTeam
		u.ally = spGetUnitAllyTeam(unitID)
	end
end
widget.UnitTaken = function(self, unitID, unitDefID, oldTeam, newTeam)
	local u = units[unitID]
	if u and newTeam then
		u.team = newTeam
		u.ally = spGetUnitAllyTeam(unitID)
	end
end

function widget:UnitDamaged(unitID, unitDefID, unitTeam, damage, paralyzer)
	if not damage or damage <= 0 then return end
	local val = defValue[unitDefID]
	if not val or val <= 0 then return end
	local f = damage / defHealth[unitDefID]
	if f > 1 then f = 1 end
	local v = val * f
	if paralyzer then v = v * CFG.paralyzeScale end
	pend[unitID] = (pend[unitID] or 0) + v
	local u = units[unitID]
	if u then u.hit = spGetGameFrame() end
end

function widget:UnitDestroyed(unitID, unitDefID, unitTeam)
	local u = units[unitID]
	units[unitID] = nil
	local p = pend[unitID]
	pend[unitID] = nil
	if shot and shot.follow == unitID then shot.follow = nil end
	if not u then return end

	local frame = spGetGameFrame()
	local x, _, z = spGetUnitPosition(unitID)
	x, z = x or u.x, z or u.z
	if not x then return end
	if p then addHeat(x, z, p) end
	if not (u.hit and frame - u.hit < 150) then return end     -- reclaimed, morphed, self-destructed

	local val = defValue[u.def]
	if not u.built then
		local _, _, _, _, bp = spGetUnitHealth(unitID)
		val = val * (bp or 0.5)
	end
	if defCom[u.def] then
		deferred[#deferred + 1] = {frame = frame, team = u.team, x = x, z = z, value = val, name = defName[u.def]}
		return
	end
	addHeat(x, z, val * CFG.killBonus)
	if defMajor[u.def] and u.built then
		setCaption(teamName(u.team) .. " loses: " .. defName[u.def])
	end
end

function widget:TeamDied(teamID)
	if teamID ~= gaiaTeam then
		setCaption(teamName(teamID) .. " has been eliminated", 8)
	end
end

function widget:GameOver()
	gameOver = true
end

function widget:PlayerChanged(playerID)
	local was = isSpec
	isSpec = spGetSpectatingState()
	if isSpec and not was and userEnabled == nil then
		userEnabled = false     -- became a spectator mid-game: leave it for them to switch on
	end
	teamNameCache = {}
end

--------------------------------------------------------------------------------
-- Panel (RmlUi, Bastion): one row under the chat box, the on/off strip on the
-- left and, right of it, the caption (or why the camera is paused)
--------------------------------------------------------------------------------

local DOCUMENT_PATH  = "LuaUI/rml/autodirector.rml"
local STRIP_LAYOUT   = "autocam"
local CAPTION_LAYOUT = "autocamcaption"

-- must match autodirector.rml (dp)
local STRIP_WIDTH    = 190
local CAPTION_WIDTH  = 452   -- with the strip and the gap, as wide as the chat box
local ROW_HEIGHT     = 34
local PANEL_GAP      = 8

-- The chat box (gui_bastion_chat.lua). Its live position is followed; these
-- are its own figures, for when it is not on screen. The row is low enough
-- to clear the selection strip at the bottom of the screen.
local CHAT_LAYOUT      = "chat"
local CHAT_WIDTH       = 650
local CHAT_BOTTOM_FRAC = 0.10

local chatX, chatY     -- the chat box's lower left corner as last seen, in pixels

local function ChatCorner()
	local layout = WG.StaticLayout
	if layout and layout.GetRect then
		local x1, y1 = layout.GetRect(CHAT_LAYOUT)
		return x1, y1
	end
end

local function rowOrigin(vsx, vsy, h, scale)
	local x = chatX or (vsx - CHAT_WIDTH * scale) * 0.5
	local y = chatY or vsy * CHAT_BOTTOM_FRAC
	return x, max(0, y - PANEL_GAP * scale - h)
end

local function stripOrigin(vsx, vsy, w, h, scale)
	return rowOrigin(vsx, vsy, h, scale)
end

local function captionOrigin(vsx, vsy, w, h, scale)
	local x, y = rowOrigin(vsx, vsy, h, scale)
	return x + (STRIP_WIDTH + PANEL_GAP) * scale, y
end

local function placePanels()
	if not view then return end
	chatX, chatY = ChatCorner()
	hud.PlacePanel(view.Element("autocam"), STRIP_LAYOUT, STRIP_WIDTH, ROW_HEIGHT, stripOrigin)
	hud.PlacePanel(view.Element("autocam-caption"), CAPTION_LAYOUT, CAPTION_WIDTH, ROW_HEIGHT, captionOrigin)
end

local function refreshPanel()
	local show = isSpec and not gameOver and spGetGameFrame() > 0
	view.SetClass("autocam", "hidden", not show)

	local note
	local running = false
	if userEnabled then
		if lockedToPlayer() then
			note = "Following a player's camera"
		elseif overrideUntil then
			note = string.format("Manual camera: resumes in %d s", max(0, math.ceil(overrideUntil - realNow)))
		else
			running = true
		end
	end
	view.SetText("autocam-toggle", userEnabled and "On" or "Off")
	view.SetClass("autocam-toggle", "active", running)
	view.SetClass("autocam-toggle", "waiting", userEnabled and not running)

	local x, y = ChatCorner()
	if x ~= chatX or y ~= chatY then
		placePanels()
	end

	-- the caption, or failing that the reason the camera is not moving
	local text
	if show and userEnabled and caption ~= nil and realNow < captionUntil then
		text = caption
	elseif show then
		text = note
	end
	if text then
		view.SetText("autocam-caption-text", text)
		view.SetClass("autocam-caption-text", "note", text == note)
	end
	view.SetClass("autocam-caption", "hidden", not text)
end

local function loadPanel()
	local helpers = include("rml/hud.lua")
	local result, reason = helpers.LoadDocument(DOCUMENT_PATH, widget)
	if not result then
		spEcho("[Auto Director] no panel: " .. tostring(reason))
		return
	end
	hud = helpers
	document = result
	view = hud.NewView(document)
	view.Assume("autocam", "hidden", true)           -- set in the markup
	view.Assume("autocam-caption", "hidden", true)

	hud.OnClick(view, "autocam-toggle", function()
		Spring.PlaySoundFile("leftclick", 1.0, "ui")
		setEnabled(not userEnabled)
		refreshPanel()
	end)

	hud.RegisterPanel(STRIP_LAYOUT, "Auto Camera", placePanels)
	hud.RegisterPanel(CAPTION_LAYOUT, "Auto Camera Caption", placePanels)
	placePanels()
	refreshPanel()
	hud.ShowPassive(document)
end

function widget:ViewResize()
	if hud and document then
		hud.UpdateScale()
		placePanels()
	end
end

local panelAccum = 0
function updatePanel(dt)
	if not document or hud.FollowGuiHidden(document) then return end
	panelAccum = panelAccum + dt
	if panelAccum >= 0.2 then
		panelAccum = 0
		refreshPanel()
	end
end

--------------------------------------------------------------------------------
-- Setup
--------------------------------------------------------------------------------

local function onCommand(_, _, words)
	local arg = words and words[1]
	if arg == "on" then
		setEnabled(true)
	elseif arg == "off" then
		setEnabled(false)
	elseif arg == "log" then
		logging = not logging
		spEcho("Auto Director: decision log " .. (logging and "on" or "off"))
	elseif arg == "test" then
		-- a sample caption, for placing the panels
		local team = Spring.GetTeamList()[1]
		setCaption(teamName(team) .. " completes: " .. (defName[next(defMajor)] or "a unit"), 12)
	elseif arg == "simclock" then
		simClock = not simClock
		spEcho("Auto Director: running on " .. (simClock and "game" or "real") .. " time")
	else
		setEnabled(not userEnabled)
	end
	return true
end

function widget:Initialize()
	CELL = CFG.cell
	while max(mapX, mapZ) / CELL > CFG.maxGrid do CELL = CELL + 64 end
	GW = max(1, math.ceil(mapX / CELL))
	GH = max(1, math.ceil(mapZ / CELL))

	local names = Spring.GetCameraNames and Spring.GetCameraNames()
	if names and names.spring then SPRING_MODE = names.spring end

	isSpec = spGetSpectatingState()
	if userEnabled == nil and isSpec then userEnabled = true end

	for _, unitID in ipairs(Spring.GetAllUnits()) do
		local _, _, _, _, bp = spGetUnitHealth(unitID)
		addUnit(unitID, spGetUnitDefID(unitID), spGetUnitTeam(unitID), (bp or 1) >= 1)
	end

	loadPanel()
	widgetHandler:AddAction("autocam", onCommand, nil, "t")
	WG.AutoDirector = {
		IsEnabled  = function() return userEnabled and isSpec end,
		SetEnabled = setEnabled,
	}
end

function widget:Shutdown()
	WG.AutoDirector = nil
	if hud then
		hud.UnregisterPanel(STRIP_LAYOUT)
		hud.UnregisterPanel(CAPTION_LAYOUT)
	end
	if document then
		document:Close()
		document = nil
	end
end

function widget:GetConfigData()
	return {enabled = userEnabled}
end

function widget:SetConfigData(data)
	if data and data.enabled ~= nil then userEnabled = data.enabled end
end
