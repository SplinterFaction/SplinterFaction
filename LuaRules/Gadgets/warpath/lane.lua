--------------------------------------------------------------------------------
--  WARPATH game mode: the lane.
--
--  The lane is built from a "spine": the route the waves walk from one spawner
--  to the other. Around the spine it grows a band of ground that a wave can
--  walk to, which is where structures may stand:
--
--    * flood-filled outwards from the spine over passable ground only, so a
--      cliff top next to the route is not part of the lane;
--    * never further than cfg.laneHalf from the spine in a straight line;
--    * a core strip (cfg.coreHalf) down the middle stays clear, so the route
--      cannot be walled off;
--    * each side may build only along its own share of the route.
--
--  This file only reads the map, so the gadget and the widget both include it
--  and get the same lane from the same spine.
--
--    local Lane = VFS.Include("LuaRules/Gadgets/warpath/lane.lua")
--    local points = Lane.FindRoute(ax, az, bx, bz, testDefs, cfg.routeCell)
--    local spine = Lane.Resample(points, cfg.spineStep)   -- points: {{x,z},...}
--    (the widget: Lane.FromPoints(points) on the points the gadget publishes)
--    local lane  = Lane.Build(spine, cfg, testDefs)   -- testDefs: unitDefIDs
--    local ok, reason = Lane.CanBuild(lane, x, z, halfX, halfZ, side)
--------------------------------------------------------------------------------

local Lane = {}

local sqrt, floor, min, max, huge, abs = math.sqrt, math.floor, math.min, math.max, math.huge, math.abs

local KEY_W = 8192
local function Key(cx, cz) return cz * KEY_W + cx end
Lane.Key = Key

--------------------------------------------------------------------------------
-- Spine
--------------------------------------------------------------------------------

-- points: array of {x, z} (or {x, y, z}); returns a spine with a point every
-- `step` elmos:  { n, x = {}, z = {}, s = {}, length }   (s = distance along it)
function Lane.Resample(points, step)
	local px, pz = {}, {}
	for i = 1, #points do
		local p = points[i]
		local x, z = p[1], p[3] or p[2]
		local n = #px
		if n == 0 or (x - px[n]) ^ 2 + (z - pz[n]) ^ 2 > 1 then
			px[n + 1], pz[n + 1] = x, z
		end
	end

	local spine = { n = 0, x = {}, z = {}, s = {}, length = 0 }
	local function add(x, z, s)
		local n = spine.n + 1
		spine.n, spine.x[n], spine.z[n], spine.s[n] = n, x, z, s
	end
	if #px == 0 then return spine end

	add(px[1], pz[1], 0)
	local travelled, nextAt = 0, step
	for i = 2, #px do
		local ax, az, bx, bz = px[i - 1], pz[i - 1], px[i], pz[i]
		local seg = sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		while nextAt <= travelled + seg do
			local t = (nextAt - travelled) / seg
			add(ax + (bx - ax) * t, az + (bz - az) * t, nextAt)
			nextAt = nextAt + step
		end
		travelled = travelled + seg
	end
	local n = #px
	if travelled - spine.s[spine.n] > step * 0.25 then
		add(px[n], pz[n], travelled)
	end
	spine.length = spine.s[spine.n]
	return spine
end

-- A spine through exactly these points ({x, z} each), as published by the
-- gadget. The widget uses this so that both work from the very same spine.
function Lane.FromPoints(points)
	local spine = { n = #points, x = {}, z = {}, s = {}, length = 0 }
	local travelled = 0
	for i = 1, #points do
		local x, z = points[i][1], points[i][2]
		if i > 1 then
			travelled = travelled + sqrt((x - spine.x[i - 1]) ^ 2 + (z - spine.z[i - 1]) ^ 2)
		end
		spine.x[i], spine.z[i], spine.s[i] = x, z, travelled
	end
	spine.length = travelled
	return spine
end

-- Index of the spine point nearest to distance s along the spine.
function Lane.IndexAt(spine, s)
	if spine.n < 2 then return 1 end
	local step = spine.s[2] - spine.s[1]
	local i = floor(s / step + 0.5) + 1
	return max(1, min(spine.n, i))
end

-- Nearest spine point to (x, z), looking only at indices lo..hi.
local function Nearest(spine, x, z, lo, hi)
	local sx, sz = spine.x, spine.z
	local best, bestD = lo, huge
	for i = lo, hi do
		local d = (sx[i] - x) ^ 2 + (sz[i] - z) ^ 2
		if d < bestD then best, bestD = i, d end
	end
	return best, sqrt(bestD)
end

-- Nearest spine point to anywhere on the map (slow: looks at every point).
function Lane.NearestIndex(spine, x, z)
	return Nearest(spine, x, z, 1, spine.n)
end

--------------------------------------------------------------------------------
-- Passable ground
--------------------------------------------------------------------------------

-- testDefs: a unitDefID, or a list of them (one for each kind of movement in
-- the rosters). Ground is passable when every one of them can stand on it,
-- so the lane is a way through for the whole wave, not just for some of it.
local function PassTest(testDefs)
	local TestMove = Spring.TestMoveOrder
	local GetY     = Spring.GetGroundHeight
	if type(testDefs) == "number" then testDefs = { testDefs } end
	local n = testDefs and #testDefs or 0
	return function(x, z)
		local y = GetY(x, z)
		for i = 1, n do
			if not TestMove(testDefs[i], x, y, z, 0, 0, 0, true, false, true) then return false end
		end
		return true
	end
end

--------------------------------------------------------------------------------
-- Route
--------------------------------------------------------------------------------

-- Finds a way over passable ground from (ax, az) to (bx, bz) for the movement
-- types of testDefs. Returns an array of {x, z}, or nil when there is no way.
-- This is the mode's own search (A* over a coarse grid) and does not use the
-- engine's pathfinder. Ground next to impassable ground costs more, so the
-- route keeps to the middle of a passage where it can.
function Lane.FindRoute(ax, az, bx, bz, testDefs, cell)
	local w, h = floor(Game.mapSizeX / cell), floor(Game.mapSizeZ / cell)

	local passCache = {}
	local Open = PassTest(testDefs)
	local function Passable(cx, cz)
		if cx < 0 or cz < 0 or cx >= w or cz >= h then return false end
		local k = Key(cx, cz)
		local v = passCache[k]
		if v == nil then
			v = Open((cx + 0.5) * cell, (cz + 0.5) * cell)
			passCache[k] = v
		end
		return v
	end

	local sx, sz = max(0, min(w - 1, floor(ax / cell))), max(0, min(h - 1, floor(az / cell)))
	local gx, gz = max(0, min(w - 1, floor(bx / cell))), max(0, min(h - 1, floor(bz / cell)))
	local startKey, goalKey = Key(sx, sz), Key(gx, gz)
	passCache[startKey], passCache[goalKey] = true, true

	-- binary heap of keys ordered by f
	local heap, heapN, fScore = {}, 0, {}
	local function Push(k)
		heapN = heapN + 1
		local i = heapN
		heap[i] = k
		while i > 1 do
			local parent = floor(i / 2)
			if fScore[heap[parent]] <= fScore[heap[i]] then break end
			heap[parent], heap[i] = heap[i], heap[parent]
			i = parent
		end
	end
	local function Pop()
		local top = heap[1]
		heap[1] = heap[heapN]
		heap[heapN] = nil
		heapN = heapN - 1
		local i = 1
		while true do
			local l, r, small = i * 2, i * 2 + 1, i
			if l <= heapN and fScore[heap[l]] < fScore[heap[small]] then small = l end
			if r <= heapN and fScore[heap[r]] < fScore[heap[small]] then small = r end
			if small == i then break end
			heap[small], heap[i] = heap[i], heap[small]
			i = small
		end
		return top
	end

	local function Heuristic(cx, cz)
		local dx, dz = abs(cx - gx), abs(cz - gz)
		return (dx + dz) + (1.4142 - 2) * min(dx, dz)
	end

	local DX = { 1, -1, 0, 0, 1, 1, -1, -1 }
	local DZ = { 0, 0, 1, -1, 1, -1, 1, -1 }
	local gScore, cameFrom, closed = { [startKey] = 0 }, {}, {}
	fScore[startKey] = Heuristic(sx, sz)
	Push(startKey)

	local found = false
	while heapN > 0 do
		local k = Pop()
		if k == goalKey then found = true break end
		if not closed[k] then
			closed[k] = true
			local cx, cz = k % KEY_W, floor(k / KEY_W)
			local g = gScore[k]
			for d = 1, 8 do
				local nx, nz = cx + DX[d], cz + DZ[d]
				local nk = Key(nx, nz)
				if not closed[nk] and Passable(nx, nz)
						and (d <= 4 or (Passable(cx, nz) and Passable(nx, cz))) then
					-- ground with impassable neighbours costs more
					local crowd = 0
					for e = 1, 8 do
						if not Passable(nx + DX[e], nz + DZ[e]) then crowd = crowd + 1 end
					end
					local ng = g + ((d <= 4) and 1 or 1.4142) * (1 + crowd * 0.35)
					if not gScore[nk] or ng < gScore[nk] then
						gScore[nk], cameFrom[nk] = ng, k
						fScore[nk] = ng + Heuristic(nx, nz)
						Push(nk)
					end
				end
			end
		end
	end
	if not found then return nil end

	local back, k = {}, goalKey
	while k do
		back[#back + 1] = { (k % KEY_W + 0.5) * cell, (floor(k / KEY_W) + 0.5) * cell }
		k = cameFrom[k]
	end
	local points = { { ax, az } }
	for i = #back - 1, 2, -1 do points[#points + 1] = back[i] end
	points[#points + 1] = { bx, bz }
	return points
end

-- Rounds the corners of a resampled spine (its two ends stay where they are).
function Lane.Smooth(spine, radius, passes)
	local n = spine.n
	for _ = 1, passes or 1 do
		local nx, nz = {}, {}
		for i = 1, n do
			local r = min(radius, i - 1, n - i)
			local sx, sz = 0, 0
			for j = i - r, i + r do sx, sz = sx + spine.x[j], sz + spine.z[j] end
			nx[i], nz[i] = sx / (2 * r + 1), sz / (2 * r + 1)
		end
		spine.x, spine.z = nx, nz
	end
	local points = {}
	for i = 1, n do points[i] = { spine.x[i], spine.z[i] } end
	return points
end

--------------------------------------------------------------------------------
-- Mask
--------------------------------------------------------------------------------

-- Returns the lane:
--   { spine, cfg values..., index = {[key] = spine index}, dist = {[key] = elmos
--     from the spine}, count }
-- testDefs: the unitDefID(s) whose movement decides what ground is passable.
local function BuildMask(spine, cfg, testDefs)
	local cell     = cfg.cell
	local laneHalf = cfg.laneHalf
	local Open     = PassTest(testDefs)
	local mapX, mapZ = Game.mapSizeX, Game.mapSizeZ

	local lane = {
		spine    = spine,
		cell     = cell,
		laneHalf = laneHalf,
		coreHalf = cfg.coreHalf,
		ownFraction = cfg.ownFraction,
		index    = {},
		dist     = {},
		count    = 0,
	}
	local index, dist = lane.index, lane.dist
	if spine.n == 0 then return lane end

	local window = floor(laneHalf / max(1, spine.s[2] or laneHalf)) + 4

	local function Passable(cx, cz)
		local x, z = (cx + 0.5) * cell, (cz + 0.5) * cell
		if x < 0 or z < 0 or x > mapX or z > mapZ then return false end
		return Open(x, z)
	end

	-- breadth-first from every spine cell at once
	local qx, qz, head, tail = {}, {}, 1, 0
	for i = 1, spine.n do
		local cx, cz = floor(spine.x[i] / cell), floor(spine.z[i] / cell)
		local k = Key(cx, cz)
		if not index[k] then
			index[k], dist[k] = i, 0
			lane.count = lane.count + 1
			tail = tail + 1
			qx[tail], qz[tail] = cx, cz
		end
	end

	local nx = { 1, -1, 0, 0 }
	local nz = { 0, 0, 1, -1 }
	while head <= tail do
		local cx, cz = qx[head], qz[head]
		head = head + 1
		local from = index[Key(cx, cz)]
		for d = 1, 4 do
			local ax, az = cx + nx[d], cz + nz[d]
			local k = Key(ax, az)
			if index[k] == nil then
				local x, z = (ax + 0.5) * cell, (az + 0.5) * cell
				local i, straight = Nearest(spine, x, z, max(1, from - window), min(spine.n, from + window))
				if straight <= laneHalf and Passable(ax, az) then
					index[k], dist[k] = i, straight
					lane.count = lane.count + 1
					tail = tail + 1
					qx[tail], qz[tail] = ax, az
				else
					index[k] = false     -- looked at, not in the lane
				end
			end
		end
	end
	return lane
end

-- The lane, as BuildMask makes it, with a guard against a lane that is hardly
-- wider than its route. That happens when one of the test units can stand
-- almost nowhere on this map: the ground it cannot use would otherwise be
-- shut to building for everyone. Such units are left out of the test (their
-- unitDefIDs are in lane.dropped), and if that is not enough the lane is the
-- whole band around the route (lane.open). lane.band is the size of that band,
-- lane.narrow the size the lane had before the guard stepped in.
function Lane.Build(spine, cfg, testDefs)
	if type(testDefs) == "number" then testDefs = { testDefs } end
	testDefs = testDefs or {}
	local lane = BuildMask(spine, cfg, testDefs)
	local band = BuildMask(spine, cfg, {})
	lane.band = band.count
	local least = band.count * (cfg.minLaneShare or 0.15)
	if lane.count >= least then return lane end

	local kept, dropped = {}, {}
	for i = 1, #testDefs do
		local one = BuildMask(spine, cfg, { testDefs[i] })
		if one.count >= least then
			kept[#kept + 1] = testDefs[i]
		else
			dropped[#dropped + 1] = testDefs[i]
		end
	end
	local again = (#kept > 0) and BuildMask(spine, cfg, kept) or band
	if again.count < least then
		again = band
		again.open = true
		dropped = {}
		for i = 1, #testDefs do dropped[i] = testDefs[i] end
	end
	again.band, again.dropped, again.narrow = band.count, dropped, lane.count
	return again
end

-- Is (x, z) in the lane?  returns  inLane, distance along the spine, distance from it
function Lane.Query(lane, x, z)
	local cell = lane.cell
	local k = Key(floor(x / cell), floor(z / cell))
	local i = lane.index[k]
	if not i then return false end
	local spine = lane.spine
	local j, straight = Nearest(spine, x, z, max(1, i - 3), min(spine.n, i + 3))
	return true, spine.s[j], straight
end

-- The stretch of the spine (distance along it) a side may build along.
-- side 0 starts at the beginning of the spine, side 1 at its end.
function Lane.OwnRange(lane, side)
	local L = lane.spine.length
	if side == 0 then return 0, L * lane.ownFraction end
	return L * (1 - lane.ownFraction), L
end

-- May `side` put a structure with half extents halfX, halfZ at (x, z)?
-- returns  true   or   false, "outside" | "core" | "half"
function Lane.CanBuild(lane, x, z, halfX, halfZ, side)
	local lo, hi = Lane.OwnRange(lane, side)
	local core = lane.coreHalf
	for ix = -1, 1 do
		for iz = -1, 1 do
			local inLane, s, straight = Lane.Query(lane, x + ix * halfX, z + iz * halfZ)
			if not inLane then return false, "outside" end
			if straight < core then return false, "core" end
			if s < lo or s > hi then return false, "half" end
		end
	end
	return true
end

Lane.reasonText = {
	outside = "Structures can only be built in the lane",
	core    = "Too close to the middle of the lane: the route must stay clear",
	half    = "You can only build along your own half of the lane",
}

return Lane
