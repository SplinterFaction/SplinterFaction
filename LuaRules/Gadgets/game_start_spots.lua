--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
--
--  file:    game_start_spots.lua
--  brief:   builds the list of start spots used by the placement phase
--
--  Reads the map's start positions (mapinfo.lua, or the .smd file of an older
--  map), moves any that sit in the void on voidwater maps onto nearby land,
--  and throws the set away when the mapper plainly did not place it (spots on
--  top of one another, or all bunched on one part of the map).
--
--  Every spot is the middle of a zone: the player who has the spot may start
--  anywhere inside it (LuaRules/Configs/start_zone.lua).  The map's own spots
--  are used as they are.  Spots are only invented, on level buildable ground,
--  when the map has none worth using or fewer than there are players.
--
--  A two-sided game is split along a line through the middle of the map,
--  chosen from the map's symmetry and its own spots.  In a free-for-all each
--  player is given a spot, spread as evenly over the map as its spots allow.
--  Publishes the result through GG.StartSpots and game rules params.
--
--  A map the rules get wrong can be given its own divide or spots in
--  LuaRules/Configs/start_spots.lua.
--
--  Consumer: game_spawn.lua calls GG.StartSpots.Get() in GameStart.
--
--  Licensed under the terms of the GNU GPL, v2 or later.
--
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

function gadget:GetInfo()
	return {
		name      = "Start Spots",
		desc      = "Loads, validates, synthesises and partitions start positions",
		author    = "SplinterFaction",
		date      = "2026",
		license   = "GNU GPL, v2 or later",
		layer     = -5,          -- before Spawn (layer 0)
		enabled   = true
	}
end

if (not gadgetHandler:IsSyncedCode()) then
	return false
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

local mapSpots = {}     -- spotIdx (1-based) → {x, z, allyteam, synthetic}
local isFFA    = false
local built    = false  -- Build() has run (result may still be empty)
local voidWater = nil   -- map has voidwater (nil = not checked yet)

local function CountNonGaiaTeams()
	local gaia = Spring.GetGaiaTeamID()
	local n = 0
	for _, tID in ipairs(Spring.GetTeamList()) do
		if tID ~= gaia then n = n + 1 end
	end
	return n
end
--------------------------------------------------------------------------------
-- The map's own start positions
--
-- Some maps ship start positions that sit on top of one another.  Spots closer
-- than DUPLICATE_RADIUS are one spot, and a map that has any is taken to have
-- placeholder data: all of its spots are dropped and invented afresh.
--------------------------------------------------------------------------------

local DUPLICATE_RADIUS  = 128   -- elmos; spots closer than this are one spot
local MIN_SPOTS         = 2     -- always keep at least this many usable spots
local LOPSIDED_SHARE    = 0.2   -- spots whose middle is this share of the map from the map's middle were not placed with care

-- The zone around a spot: its radius is a share of the distance to the
-- nearest other spot, so zones never meet, within limits.
local ZONE_SHARE = 0.4
local ZONE_MIN   = 256   -- elmos
local ZONE_MAX   = 768   -- elmos

local ZoneOK = VFS.Include("LuaRules/Configs/start_zone.lua")

-- Voidwater maps (asteroids, floating islands): the engine draws nothing where
-- the ground is at or below the waterline, so that area is empty space and a
-- commander must never start there.
local VOID_CLEARANCE_REAL  = 48    -- elmos of solid ground a mapinfo spot needs around it (commander footprint)
local VOID_CLEARANCE_SYNTH = 160   -- elmos of solid ground an invented spot needs (shared-spot ring + first buildings)
local VOID_CLEARANCE_NUDGE = 96    -- elmos of solid ground a void spot is given when it is moved onto land
local VOID_NUDGE_RADIUS    = 512   -- elmos; a void spot farther than this from land is parked junk and is dropped
local VOID_NUDGE_MIN_GAP   = 256   -- elmos; a moved spot landing closer than this to another spot is dropped
local NUDGE_STEP           = 32    -- elmos; ring spacing when searching for nearby usable ground
local SPAWN_RESCUE_RADIUS  = 1024  -- elmos; how far SafeSpawnPos searches for solid ground

-- Unit circle sample directions shared by the clearance test and nudge search.
local RING_DIRS = {}
for i = 1, 16 do
	local a = (i - 1) / 16 * 2 * math.pi
	RING_DIRS[i] = { math.cos(a), math.sin(a) }
end

-- Does the map set voidwater?  The engine exposes this to unsynced code only
-- (gl.GetMapRendering), so synced reads it from mapinfo.lua.  The engine's own
-- parser is case-insensitive; the raw table from VFS.Include is not, so every
-- spelling of the key is accepted.
local function MapHasVoidWater(mi)
	if type(mi) ~= "table" then return false end
	for k, v in pairs(mi) do
		if type(k) == "string" and string.lower(k) == "voidwater" then
			return v == true or v == 1 or v == "1" or v == "true"
		end
	end
	return false
end

-- True when (x, z) and everything within `clearance` elmos of it is above the
-- waterline.  Samples two rings (full and half radius) of 8 points each.
local function HasSolidGround(x, z, clearance)
	if x < 0 or z < 0 or x > Game.mapSizeX or z > Game.mapSizeZ then return false end
	if Spring.GetGroundHeight(x, z) <= 0 then return false end
	if clearance and clearance > 0 then
		for i = 1, 16, 2 do
			local d = RING_DIRS[i]
			if Spring.GetGroundHeight(x + d[1] * clearance,       z + d[2] * clearance)       <= 0
			or Spring.GetGroundHeight(x + d[1] * clearance * 0.5, z + d[2] * clearance * 0.5) <= 0 then
				return false
			end
		end
	end
	return true
end

-- Walk outward from (x, z) in rings and return the first position that passes
-- `test(px, pz)`, or nil if nothing within maxRadius does.  Deterministic.
local function FindNear(x, z, maxRadius, test)
	for r = NUDGE_STEP, maxRadius, NUDGE_STEP do
		for i = 1, 16 do
			local d = RING_DIRS[i]
			local px, pz = x + d[1] * r, z + d[2] * r
			if test(px, pz) then return px, pz end
		end
	end
	return nil
end

-- Voidwater maps only: repair mapinfo spots that sit in (or hang over) the
-- void.  A spot with land within VOID_NUDGE_RADIUS is moved onto it (the mapper
-- meant that ledge and missed).  A spot with no land in reach is an unused slot
-- parked off the playable area and is dropped.  A moved spot that would land on
-- top of another spot is dropped too, so the overlap test that follows only
-- ever judges the map's own data, never a collision this repair created.
-- Spot order is preserved and indices are re-packed to stay contiguous 1..N.
-- Returns moved, dropped.
local function FixVoidSpots()
	local function Solid(px, pz) return HasSolidGround(px, pz, VOID_CLEARANCE_NUDGE) end
	local gap2 = VOID_NUDGE_MIN_GAP * VOID_NUDGE_MIN_GAP

	-- Pass 1: spots already on solid ground are fixed points.
	local anchors = {}
	local inVoid  = {}
	for i = 1, #mapSpots do
		local s = mapSpots[i]
		if HasSolidGround(s.x, s.z, VOID_CLEARANCE_REAL) then
			anchors[#anchors + 1] = s
		else
			inVoid[i] = true
		end
	end

	-- Pass 2: move or drop the rest, in map order.
	local kept = {}
	local moved, dropped = 0, 0
	for i = 1, #mapSpots do
		local s = mapSpots[i]
		if not inVoid[i] then
			kept[#kept + 1] = s
		else
			local nx, nz = FindNear(s.x, s.z, VOID_NUDGE_RADIUS, Solid)
			local crowded = false
			if nx then
				for _, a in ipairs(anchors) do
					local dx, dz = nx - a.x, nz - a.z
					if dx * dx + dz * dz < gap2 then crowded = true; break end
				end
			end
			if nx and not crowded then
				Spring.Echo(string.format("[Start Spots]   start position (%.0f, %.0f) is in the void, moved to (%.0f, %.0f)",
				                          s.x, s.z, nx, nz))
				s.x, s.z = nx, nz
				s.nudged = true
				kept[#kept + 1] = s
				anchors[#anchors + 1] = s
				moved = moved + 1
			else
				Spring.Echo(string.format("[Start Spots]   dropping start position in the void (%.0f, %.0f): %s",
				                          s.x, s.z, nx and "no room next to an existing spot" or "no land in reach"))
				dropped = dropped + 1
			end
		end
	end
	mapSpots = kept
	return moved, dropped
end

-- Collapse near-duplicate spots in mapSpots (keeps the first of each group and
-- re-packs indices so they stay contiguous 1..N).  Returns the number removed.
local function DedupeMapSpots()
	local kept = {}
	local removed = 0
	local r2 = DUPLICATE_RADIUS * DUPLICATE_RADIUS
	for i = 1, #mapSpots do
		local s = mapSpots[i]
		local dup = false
		for _, k in ipairs(kept) do
			local dx, dz = s.x - k.x, s.z - k.z
			if dx * dx + dz * dz < r2 then dup = true; break end
		end
		if dup then
			removed = removed + 1
			Spring.Echo(string.format("[Start Spots]   dropping duplicate start position (%.0f, %.0f)", s.x, s.z))
		else
			kept[#kept + 1] = s
		end
	end
	mapSpots = kept
	return removed
end

-- Resource locations as a flat list of {x, z}: the spots the metal and geovent
-- gadgets generated for this game (they are placed at Initialize, so they are
-- ready by GameStart), plus any geothermal features the map has.  They are
-- placed at random, so they say nothing about the map's shape: an invented
-- start spot only gets a small bonus for having some nearby.
local function CollectResourcePoints()
	local pts = {}
	for _, key in ipairs({ "metalMakerSpots", "customGeoventSpots" }) do
		local list = GG and GG[key]
		if type(list) == "table" then
			for _, s in ipairs(list) do
				if type(s) == "table" and s.x and s.z then
					pts[#pts + 1] = { x = s.x, z = s.z }
				end
			end
		end
	end
	for _, fID in ipairs(Spring.GetAllFeatures()) do
		local fd = FeatureDefs[Spring.GetFeatureDefID(fID)]
		if fd and fd.geoThermal then
			local fx, _, fz = Spring.GetFeaturePosition(fID)
			if fx then pts[#pts + 1] = { x = fx, z = fz } end
		end
	end
	return pts
end

--------------------------------------------------------------------------------
-- Terrain
--
-- The map is read once into a coarse grid (TERRAIN_CELL elmos per cell).  Each
-- cell is "good" (dry and nearly level: somewhere to build) or not, and
-- "passable" (a ground unit can cross it) or not.  Passable cells are grouped
-- into connected regions, so a level ledge nobody can walk off is told apart
-- from the land the map is played on.
--------------------------------------------------------------------------------

local TERRAIN_CELL    = 64     -- elmos per terrain cell
local SITE_MAX_SLOPE  = 0.04   -- a cell steeper than this (1 - normal.y; about 16 degrees) is not level
local PASS_MAX_SLOPE  = 0.25   -- a cell steeper than this is a cliff
local PASS_MAX_DEPTH  = 15     -- elmos of water a ground unit wades through
local SITE_RADIUS     = 224    -- elmos; the area around a start spot that is judged (commander + first buildings)
local SITE_CORE       = 96     -- elmos; this much around the spot itself must be entirely good
local SITE_MIN_FLAT   = 0.8    -- share of the judged area that must be good
local REGION_MIN_SHARE = 0.08  -- a region with no map spot on it must be this share of the passable map

local terrain = nil            -- built by BuildTerrain()

local function BuildTerrain()
	local C  = TERRAIN_CELL
	local nx = math.max(1, math.floor(Game.mapSizeX / C))
	local nz = math.max(1, math.floor(Game.mapSizeZ / C))
	local good, pass = {}, {}
	local GetH, GetN = Spring.GetGroundHeight, Spring.GetGroundNormal
	local minPassH = voidWater and 0 or -PASS_MAX_DEPTH
	local q = C / 4

	for cz = 1, nz do
		local z = (cz - 0.5) * C
		for cx = 1, nx do
			local x = (cx - 0.5) * C
			-- lowest ground and steepest slope over five points of the cell
			local h = GetH(x, z)
			local _, ny = GetN(x, z)
			local slope = 1 - (ny or 1)
			for k = 1, 4 do
				local px = x + ((k == 1 or k == 2) and -q or q)
				local pz = z + ((k == 1 or k == 3) and -q or q)
				local ph = GetH(px, pz)
				if ph < h then h = ph end
				local _, pny = GetN(px, pz)
				local ps = 1 - (pny or 1)
				if ps > slope then slope = ps end
			end
			local idx = (cz - 1) * nx + cx
			good[idx] = (h > 0 and slope <= SITE_MAX_SLOPE)
			pass[idx] = (h > minPassH and slope <= PASS_MAX_SLOPE)
		end
	end

	-- Connected regions of passable cells (4-neighbour flood fill).
	local region, regionSize = {}, {}
	local passable = 0
	local queue = {}
	for start = 1, nx * nz do
		if pass[start] and not region[start] then
			local id = #regionSize + 1
			local size, head, tail = 0, 1, 1
			queue[1] = start
			region[start] = id
			while head <= tail do
				local idx = queue[head]; head = head + 1
				size = size + 1
				local cx = (idx - 1) % nx + 1
				local n
				if cx > 1  then n = idx - 1;  if pass[n] and not region[n] then region[n] = id; tail = tail + 1; queue[tail] = n end end
				if cx < nx then n = idx + 1;  if pass[n] and not region[n] then region[n] = id; tail = tail + 1; queue[tail] = n end end
				n = idx - nx; if n >= 1       and pass[n] and not region[n] then region[n] = id; tail = tail + 1; queue[tail] = n end
				n = idx + nx; if n <= nx * nz and pass[n] and not region[n] then region[n] = id; tail = tail + 1; queue[tail] = n end
			end
			regionSize[id] = size
			passable = passable + size
		end
	end

	-- Cell offsets of the judged area around a spot.
	local offsets = {}
	local r = SITE_RADIUS / C
	local core = SITE_CORE / C
	local ri = math.ceil(r)
	for dz = -ri, ri do
		for dx = -ri, ri do
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= r then
				offsets[#offsets + 1] = { dx, dz, d <= core }
			end
		end
	end

	terrain = {
		nx = nx, nz = nz, good = good, pass = pass,
		region = region, regionSize = regionSize, passable = passable,
		offsets = offsets, spotRegion = {},
	}
end

local function CellOf(x, z)
	local cx = math.floor(x / TERRAIN_CELL) + 1
	local cz = math.floor(z / TERRAIN_CELL) + 1
	if cx < 1 or cz < 1 or cx > terrain.nx or cz > terrain.nz then return nil end
	return (cz - 1) * terrain.nx + cx, cx, cz
end

-- Is (x, z) somewhere to start?  The ground right around it must be good, and
-- most of the area a first base takes up must be.  Returns ok, share of the
-- area that is good.
local function Site(x, z)
	local _, cx, cz = CellOf(x, z)
	if not cx then return false, 0 end
	local t = terrain
	local goodCount, total = 0, #t.offsets
	local coreOK = true
	for i = 1, total do
		local o = t.offsets[i]
		local ox, oz = cx + o[1], cz + o[2]
		local g = false
		if ox >= 1 and oz >= 1 and ox <= t.nx and oz <= t.nz then
			g = t.good[(oz - 1) * t.nx + ox]
		end
		if g then
			goodCount = goodCount + 1
		elseif o[3] then
			coreOK = false
		end
	end
	local flat = goodCount / total
	return coreOK and flat >= SITE_MIN_FLAT, flat
end

-- Is (x, z) on land the game is played on?  True on a region that already has
-- one of the map's own start spots, or on a large one.
local function OnPlayedLand(x, z)
	local idx = CellOf(x, z)
	local id = idx and terrain.region[idx]
	if not id then return false end
	if terrain.spotRegion[id] then return true end
	return terrain.regionSize[id] >= REGION_MIN_SHARE * terrain.passable
end

-- Record which regions the spots in mapSpots stand on.
local function MarkSpotRegions()
	terrain.spotRegion = {}
	for _, s in ipairs(mapSpots) do
		local idx = CellOf(s.x, s.z)
		local id = idx and terrain.region[idx]
		if id then terrain.spotRegion[id] = true end
	end
end

--------------------------------------------------------------------------------
-- Symmetry and the divide
--
-- A two-sided game is split along a line through the middle of the map:
-- left / right, top / bottom, or one of the two corner-to-corner diagonals.
-- The line is chosen from the map, not from where the engine happened to put
-- the teams:
--   * the heightmap is compared with its own mirror images.  A map that is a
--     left-right mirror image is split left / right, and so on; a split the
--     map is not symmetric about would hand the two sides different ground.
--   * a map symmetric only by half-turn rotation (or not at all) is fair to
--     split anywhere, so the map's own start spots decide (the split they sit
--     evenly and far apart across), a river or cliff line along the split,
--     then the long axis, with left / right and top / bottom preferred over a
--     diagonal.
--------------------------------------------------------------------------------

local SYM_SAMPLES   = 48     -- heightmap is compared on an N x N grid
local SYM_MAX_ERROR = 0.2    -- mean height difference / height deviation below this is a symmetry
local PAIR_MAX_ERROR = 0.3   -- ... and below this is close enough to invent spots in matching pairs
local SQUARE_ASPECT = 1.1    -- diagonal mirrors are only looked for on maps this close to square
local LONG_ASPECT   = 1.15   -- a map longer than this in one direction is split across it

local DIVIDES = { "lr", "tb", "d1", "d2" }
local DIVIDE_NAMES = {
	lr = "left / right", tb = "top / bottom",
	d1 = "diagonal (top right / bottom left)", d2 = "diagonal (top left / bottom right)",
}

-- Signed distance in elmos from (x, z) to the divide: negative on one side,
-- positive on the other.
local function SideDist(divide, x, z)
	local X, Z = Game.mapSizeX, Game.mapSizeZ
	if divide == "lr" then return x - X / 2 end
	if divide == "tb" then return z - Z / 2 end
	local hyp = math.sqrt(X * X + Z * Z)
	if divide == "d1" then return (x * Z - z * X) / hyp end   -- line from top left to bottom right
	return (x * Z + z * X - X * Z) / hyp                       -- line from top right to bottom left
end

-- The widest any point can be from the divide, both sides together.
local function DivideSpan(divide)
	local X, Z = Game.mapSizeX, Game.mapSizeZ
	if divide == "lr" then return X end
	if divide == "tb" then return Z end
	return 2 * X * Z / math.sqrt(X * X + Z * Z)
end

-- The position on the other side that matches (x, z) under a symmetry.
local function Mirror(sym, x, z)
	local X, Z = Game.mapSizeX, Game.mapSizeZ
	if sym == "lr"  then return X - x, z end
	if sym == "tb"  then return x, Z - z end
	if sym == "rot" then return X - x, Z - z end
	if sym == "d1"  then return z / Z * X, x / X * Z end
	return (1 - z / Z) * X, (1 - x / X) * Z
end

-- Compare the heightmap with its mirror images.  Returns symmetric[sym] =
-- true/false and error[sym] for sym in lr, tb, d1, d2, rot.
local function FindSymmetry()
	local N = SYM_SAMPLES
	local X, Z = Game.mapSizeX, Game.mapSizeZ
	local h = {}
	local sum, sum2 = 0, 0
	for j = 1, N do
		for i = 1, N do
			-- depth below the waterline is flattened: the sea floor is not terrain
			local v = math.max(Spring.GetGroundHeight((i - 0.5) / N * X, (j - 0.5) / N * Z), -30)
			h[(j - 1) * N + i] = v
			sum = sum + v; sum2 = sum2 + v * v
		end
	end
	local n = N * N
	local mean = sum / n
	local dev = math.sqrt(math.max(sum2 / n - mean * mean, 0))

	local aspect = math.max(X, Z) / math.min(X, Z)
	local err, symmetric = {}, {}
	local function Compare(sym, map)
		local total = 0
		for j = 1, N do
			for i = 1, N do
				local mi, mj = map(i, j)
				total = total + math.abs(h[(j - 1) * N + i] - h[(mj - 1) * N + mi])
			end
		end
		err[sym] = (dev < 1) and 0 or (total / n) / dev
		symmetric[sym] = err[sym] <= SYM_MAX_ERROR
	end
	Compare("lr",  function(i, j) return N + 1 - i, j end)
	Compare("tb",  function(i, j) return i, N + 1 - j end)
	Compare("rot", function(i, j) return N + 1 - i, N + 1 - j end)
	if aspect <= SQUARE_ASPECT then
		Compare("d1", function(i, j) return j, i end)
		Compare("d2", function(i, j) return N + 1 - j, N + 1 - i end)
	else
		err.d1, err.d2 = 9.99, 9.99   -- not looked for
		symmetric.d1, symmetric.d2 = false, false
	end
	local pairable = {}
	for sym, e in pairs(err) do pairable[sym] = e <= PAIR_MAX_ERROR end
	return symmetric, err, pairable
end

-- How much of the divide is something ground units cannot cross (water,
-- cliffs): 0 to 1.  A river or strait across the middle of the map is where
-- the two sides meet.
local function DivideBlocked(divide)
	local X, Z = Game.mapSizeX, Game.mapSizeZ
	local x1, z1, x2, z2
	if divide == "lr" then x1, z1, x2, z2 = X / 2, 0, X / 2, Z
	elseif divide == "tb" then x1, z1, x2, z2 = 0, Z / 2, X, Z / 2
	elseif divide == "d1" then x1, z1, x2, z2 = 0, 0, X, Z
	else x1, z1, x2, z2 = X, 0, 0, Z end
	local steps = math.max(8, math.floor(math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2) / TERRAIN_CELL))
	local blocked, total = 0, 0
	for i = 0, steps do
		local f = (i + 0.5) / (steps + 1)
		local idx = CellOf(x1 + (x2 - x1) * f, z1 + (z2 - z1) * f)
		if idx then
			total = total + 1
			if not terrain.pass[idx] then blocked = blocked + 1 end
		end
	end
	return (total > 0) and (blocked / total) or 0
end

-- Choose the divide for a two-sided game.  c1 and c2 are where the engine put
-- the two sides (either may be nil); they only break ties.
local function ChooseDivide(symmetric, c1, c2)
	local anyMirror = symmetric.lr or symmetric.tb or symmetric.d1 or symmetric.d2
	local aspect = Game.mapSizeX / Game.mapSizeZ

	local best, bestScore = nil, -math.huge
	local report = {}
	for _, divide in ipairs(DIVIDES) do
		local score = 0

		-- fairness
		if symmetric[divide] then
			score = score + 2
		elseif symmetric.rot then
			score = score + 1
		elseif anyMirror then
			score = score - 1
		end

		-- the map's own spots: evenly split, and far from the line
		local nLow, nHigh, nearest, farthest = 0, 0, math.huge, 0
		for _, s in ipairs(mapSpots) do
			local d = SideDist(divide, s.x, s.z)
			if d < 0 then nLow = nLow + 1 else nHigh = nHigh + 1 end
			d = math.abs(d)
			if d < nearest then nearest = d end
			if d > farthest then farthest = d end
		end
		if #mapSpots >= 2 and farthest > 0 then
			local balance = 1 - math.abs(nLow - nHigh) / #mapSpots
			score = score + balance * (nearest / farthest)
		end

		-- a barrier along the line
		score = score + DivideBlocked(divide)

		-- long axis
		if (divide == "lr" and aspect >= LONG_ASPECT) or (divide == "tb" and aspect <= 1 / LONG_ASPECT) then
			score = score + 0.5
		end

		-- left / right and top / bottom before a diagonal
		if divide == "lr" or divide == "tb" then score = score + 0.3 end

		-- where the engine put the two sides
		if c1 and c2 then
			local dx, dz = c2.x - c1.x, c2.z - c1.z
			local len = math.sqrt(dx * dx + dz * dz)
			if len > 1 then
				local across = math.abs(SideDist(divide, c2.x, c2.z) - SideDist(divide, c1.x, c1.z))
				score = score + 0.25 * math.min(across / len, 1)
			end
		end

		report[#report + 1] = string.format("%s=%.2f", divide, score)
		if score > bestScore then best, bestScore = divide, score end
	end
	return best, table.concat(report, " ")
end

--------------------------------------------------------------------------------
-- Invented start spots
--
-- The map's own spots are kept as they are: the zone around each one is the
-- choice a player gets.  Spots are invented only when a side has fewer than
-- it has players, or when the map has no spots worth using; then each side
-- gets a few to choose from.  An invented spot is on mostly level, dry ground
-- with room to build, on land the game is played on, on its own side and back
-- from the divide, and well apart from every other spot.  On a symmetric map
-- they are invented in matching pairs, one each side, so both sides get the
-- same choices.
--------------------------------------------------------------------------------

local INVENTED_MIN    = 3      -- when every spot is invented, a side gets at least this many
local INVENTED_SPARE  = 1      -- ... and at least this many more than it has players
local CANDIDATE_STEP  = 128    -- elmos between candidate positions
local EDGE_MARGIN     = 384    -- elmos; keep invented spots off the map edge
local MIN_SEPARATION  = 512    -- elmos; invented spots are never closer than this to another spot
local SEPARATION_SHARE = 0.09  -- ... or this share of the map's size, whichever is more
local RESOURCE_RADIUS = 640    -- elmos; resources within this count toward a spot
local IDEAL_RESOURCES = 3      -- this many nearby resources scores full marks
local FRONT_MIN_SHARE = 0.10   -- invented spots stay at least this share of the map back from the divide,
local FRONT_MAX_SHARE = 0.20   -- at most this share (the map's own spots set it in between)
local DEADBAND_SHARE  = 0.03   -- a map spot this close to the divide belongs to neither side
local CENTRE_SHARE    = 0.22   -- with no divide (FFA, 3+ sides), invented spots stay this share of the map from its middle,
                               -- and a free-for-all leaves a map spot that close to the middle empty while it can

local resourcePoints = nil

local function Separation()
	return math.max(MIN_SEPARATION, SEPARATION_SHARE * math.sqrt(Game.mapSizeX * Game.mapSizeZ))
end

local function ResourceQuality(x, z)
	local n = 0
	local r2 = RESOURCE_RADIUS * RESOURCE_RADIUS
	for _, p in ipairs(resourcePoints) do
		local dx, dz = p.x - x, p.z - z
		if dx * dx + dz * dz <= r2 then
			n = n + 1
			if n >= IDEAL_RESOURCES then break end
		end
	end
	return n / IDEAL_RESOURCES
end

local function NearestSpotDist(x, z)
	local best = math.huge
	for _, s in ipairs(mapSpots) do
		local dx, dz = x - s.x, z - s.z
		local d2 = dx * dx + dz * dz
		if d2 < best then best = d2 end
	end
	return math.sqrt(best)
end

-- Every position that would do as a start spot: {x, z, w} with w the weight
-- (level ground and nearby resources) its distance from other spots is
-- multiplied by.
local candidates = nil
local function BuildCandidates()
	candidates = {}
	local X, Z = Game.mapSizeX, Game.mapSizeZ
	for z = EDGE_MARGIN, Z - EDGE_MARGIN, CANDIDATE_STEP do
		for x = EDGE_MARGIN, X - EDGE_MARGIN, CANDIDATE_STEP do
			local ok, flat = Site(x, z)
			if ok and OnPlayedLand(x, z) then
				candidates[#candidates + 1] = {
					x = x, z = z,
					w = 0.5 + 0.25 * (flat - SITE_MIN_FLAT) / (1 - SITE_MIN_FLAT) + 0.25 * ResourceQuality(x, z),
				}
			end
		end
	end
end

local function AddSpot(x, z, allyteam, note)
	mapSpots[#mapSpots + 1] = { x = x, z = z, allyteam = allyteam, synthetic = true }
	Spring.Echo(string.format("[Start Spots]   invented spot %d at (%.0f, %.0f)%s", #mapSpots, x, z, note or ""))
end

-- Pick the candidate that is farthest (weighted) from every spot and passes
-- `accept(c)`.  With `sym`, the matching position on the other side must be a
-- start site too and as far from every spot; returns the candidate and its
-- match.
local function BestCandidate(accept, sym)
	local sep = Separation()
	local best, bestScore, bestMX, bestMZ = nil, 0, nil, nil
	for _, c in ipairs(candidates) do
		if not c.used and accept(c) then
			local d = NearestSpotDist(c.x, c.z)
			if d >= sep and d * c.w > bestScore then
				local ok, mx, mz = true, nil, nil
				if sym then
					mx, mz = Mirror(sym, c.x, c.z)
					ok = false
					if mx >= EDGE_MARGIN and mz >= EDGE_MARGIN and mx <= Game.mapSizeX - EDGE_MARGIN and mz <= Game.mapSizeZ - EDGE_MARGIN
					and Site(mx, mz) and OnPlayedLand(mx, mz) then
						local md = NearestSpotDist(mx, mz)
						if md >= sep then
							ok = true
							if md < d then d = md end
						end
					end
				end
				if ok and d * c.w > bestScore then
					best, bestScore, bestMX, bestMZ = c, d * c.w, mx, mz
				end
			end
		end
	end
	return best, bestMX, bestMZ
end

-- Last resort when a side (or the whole game) has fewer spots than players and
-- nowhere passes as a start site: any dry ground, then anywhere at all.  Spots
-- this poor are only made when a player would otherwise have none.
local function FallbackSpot(accept)
	local X, Z = Game.mapSizeX, Game.mapSizeZ
	for pass = 1, 2 do
		local best, bestD = nil, -1
		for z = EDGE_MARGIN, Z - EDGE_MARGIN, CANDIDATE_STEP * 2 do
			for x = EDGE_MARGIN, X - EDGE_MARGIN, CANDIDATE_STEP * 2 do
				if accept({ x = x, z = z }) then
					local usable
					if pass == 1 then
						usable = voidWater and HasSolidGround(x, z, VOID_CLEARANCE_SYNTH) or (not voidWater and Spring.GetGroundHeight(x, z) > 0)
					else
						usable = true
					end
					if usable then
						local d = NearestSpotDist(x, z)
						if d == math.huge then
							-- no spots at all yet: start away from the middle
							local dx, dz = x - X / 2, z - Z / 2
							d = math.sqrt(dx * dx + dz * dz)
						end
						if d > bestD then best, bestD = { x = x, z = z }, d end
					end
				end
			end
		end
		if best then return best, (pass == 1) and " [any dry ground]" or " [anywhere]" end
	end
	return nil
end

-- Top one group of spots up to `target`, of which `required` are needed (one
-- per player).  `accept(c)` says whether a position belongs to the group and
-- `count()` how many spots it has now.
local function TopUp(count, target, required, accept, allyteam)
	while count() < target do
		local c = BestCandidate(accept, nil)
		if not c then break end
		c.used = true
		AddSpot(c.x, c.z, allyteam)
	end
	while count() < required do
		local c, note = FallbackSpot(accept)
		if not c then break end
		AddSpot(c.x, c.z, allyteam, note)
	end
end

--------------------------------------------------------------------------------
-- Per-map settings (LuaRules/Configs/start_spots.lua)
--------------------------------------------------------------------------------

local function LoadMapConfig()
	local path = "LuaRules/Configs/start_spots.lua"
	if not VFS.FileExists(path) then return nil end
	local ok, cfg = pcall(VFS.Include, path)
	if not ok or type(cfg) ~= "table" then
		Spring.Echo("[Start Spots] " .. path .. " could not be read: " .. tostring(cfg))
		return nil
	end
	local name = string.lower(Game.mapName or "")
	local entry = cfg[name]
	if type(entry) == "table" then
		Spring.Echo("[Start Spots] Using the settings for this map from " .. path)
		return entry
	end
	return nil
end

--------------------------------------------------------------------------------
-- Map spot loading and partition
--------------------------------------------------------------------------------

-- Older maps have no mapinfo.lua: their start positions are in maps/<name>.smd
-- as [TEAMn] { StartPosX=..; StartPosZ=..; } sections.  Returns a list of
-- {x, z} in team order, or nil.
local function ReadSmdSpots()
	local files = VFS.DirList("maps/", "*.smd", VFS.MAP)
	if not files or not files[1] then return nil end
	local text = VFS.LoadFile(files[1], VFS.MAP)
	if not text then return nil end
	local found, highest = {}, -1
	for num, body in string.gmatch(string.lower(text), "%[team(%d+)%]%s*(%b{})") do
		local x = tonumber(string.match(body, "startposx%s*=%s*([%d%.%-]+)"))
		local z = tonumber(string.match(body, "startposz%s*=%s*([%d%.%-]+)"))
		num = tonumber(num)
		if x and z and num then
			found[num] = { x = x, z = z }
			if num > highest then highest = num end
		end
	end
	local list = {}
	for i = 0, highest do
		if found[i] then list[#list + 1] = found[i] end
	end
	return (#list > 0) and list or nil
end

local function Build()
	built = true

	local mapConfig = LoadMapConfig() or {}

	local ok, mi = pcall(VFS.Include, "mapinfo.lua", nil, VFS.MAP)
	if type(mapConfig.spots) == "table" then
		for _, sp in ipairs(mapConfig.spots) do
			if type(sp) == "table" and sp.x and sp.z then
				mapSpots[#mapSpots + 1] = { x = sp.x, z = sp.z, allyteam = -1 }
			end
		end
	elseif ok and type(mi) == "table" and type(mi.teams) == "table" then
		-- Collect spots (mapinfo is 0-indexed; field is `startpos`, lowercase p)
		for i = 0, 999 do
			local t = mi.teams[i]
			if not t then break end
			local sp = t.startpos
			if type(sp) == "table" and sp.x and sp.z then
				mapSpots[#mapSpots + 1] = { x = sp.x, z = sp.z, allyteam = -1 }
			end
		end
	end
	if #mapSpots == 0 then
		local smd = ReadSmdSpots()
		if smd then
			Spring.Echo("[Start Spots] Start positions read from the map's .smd file")
			for _, sp in ipairs(smd) do
				mapSpots[#mapSpots + 1] = { x = sp.x, z = sp.z, allyteam = -1 }
			end
		end
	end
	if #mapSpots == 0 then
		-- Nothing readable from the map: where the engine put the teams is
		-- all that is known of the map's own positions.
		for _, tID in ipairs(Spring.GetTeamList()) do
			if tID ~= Spring.GetGaiaTeamID() then
				local tx, _, tz = Spring.GetTeamStartPosition(tID)
				if tx and tx > 0 and tz > 0 then
					mapSpots[#mapSpots + 1] = { x = tx, z = tz, allyteam = -1 }
				end
			end
		end
		if #mapSpots > 0 then
			Spring.Echo("[Start Spots] No start positions in the map's files — using where the engine put the teams")
		else
			Spring.Echo("[Start Spots] The map has no start positions — will invent them")
		end
	end

	local loaded = #mapSpots

	-- Voidwater maps: spots in the void are repaired first, before the overlap
	-- test, so a pile of unused slots parked off the playable area doesn't
	-- condemn the real spots along with it.
	voidWater = MapHasVoidWater(ok and mi or nil)
	if voidWater then
		local moved, dropped = FixVoidSpots()
		Spring.Echo(string.format("[Start Spots] Voidwater map: %d start position(s) moved out of the void, %d dropped",
		                          moved, dropped))
	end

	local removed = DedupeMapSpots()
	Spring.Echo("[Start Spots] Loaded " .. loaded .. " map spots (" .. removed .. " duplicate(s) dropped)")
	if removed > 0 then
		-- Overlapping starts mean the map's start data is bogus, not merely
		-- short.  Throw the whole set away; every spot is invented below.
		Spring.Echo("[Start Spots] Overlapping start positions — discarding the map's spots, inventing a full set")
		mapSpots = {}
	end
	if #mapSpots >= 2 and not mapConfig.spots then
		-- Spots laid out with any care sit around the middle of the map.  A
		-- set bunched on one part of it is as good as none.
		local cx, cz = 0, 0
		for _, s in ipairs(mapSpots) do cx = cx + s.x; cz = cz + s.z end
		cx, cz = cx / #mapSpots / Game.mapSizeX - 0.5, cz / #mapSpots / Game.mapSizeZ - 0.5
		local off = math.sqrt(cx * cx + cz * cz)
		Spring.Echo(string.format("[Start Spots] The map's spots are centred %.2f of the map from its middle", off))
		if off > LOPSIDED_SHARE then
			Spring.Echo("[Start Spots] Start positions bunched on one part of the map — discarding them, inventing a full set")
			mapSpots = {}
		end
	end
	local allInvented = (#mapSpots == 0)

	BuildTerrain()
	MarkSpotRegions()
	resourcePoints = CollectResourcePoints()
	BuildCandidates()
	Spring.Echo(string.format("[Start Spots] Terrain: %d region(s), %d possible start site(s), %d resource point(s)",
	                          #terrain.regionSize, #candidates, #resourcePoints))

	local extras = (mapConfig.extras ~= false)

	-- Sides: the allyteams that have teams, in a fixed order.
	local gaiaTeamID = Spring.GetGaiaTeamID()
	local allyteamIDs, atTeamCounts = {}, {}
	local teamCount = 0
	for _, atID in ipairs(Spring.GetAllyTeamList()) do
		local count = 0
		for _, tID in ipairs(Spring.GetTeamList(atID)) do
			if tID ~= gaiaTeamID then count = count + 1 end
		end
		if count > 0 then
			atTeamCounts[atID] = count
			allyteamIDs[#allyteamIDs + 1] = atID
			teamCount = teamCount + count
		end
	end
	table.sort(allyteamIDs)
	local numAT = #allyteamIDs

	-- FFA detection: more than 2 allyteams where every allyteam has exactly 1 team.
	-- A 1v1 duel (2 allyteams × 1 player each) is NOT considered FFA.
	local multiAT = 0
	for _, atID in ipairs(allyteamIDs) do
		if atTeamCounts[atID] > 1 then multiAT = multiAT + 1 end
	end
	isFFA = (numAT > 2 and multiAT == 0)

	-- Where the engine put each side: the average of its teams' start positions.
	local centroids = {}
	for _, atID in ipairs(allyteamIDs) do
		local cx, cz, n = 0, 0, 0
		for _, tID in ipairs(Spring.GetTeamList(atID)) do
			if tID ~= gaiaTeamID then
				local tx, _, tz = Spring.GetTeamStartPosition(tID)
				if tx and tx ~= 0 then
					cx = cx + tx; cz = cz + tz; n = n + 1
				end
			end
		end
		if n > 0 then centroids[atID] = { x = cx / n, z = cz / n } end
	end

	local function Anywhere() return true end

	if numAT == 2 then
		----------------------------------------------------------------------
		-- Two sides: split the map along a line through its middle.
		----------------------------------------------------------------------
		local at1, at2 = allyteamIDs[1], allyteamIDs[2]
		local symmetric, err, pairable = FindSymmetry()
		Spring.Echo(string.format("[Start Spots] Symmetry error: lr=%.2f tb=%.2f rot=%.2f d1=%.2f d2=%.2f (a symmetry at %.2f or less)",
		                          err.lr, err.tb, err.rot, err.d1, err.d2, SYM_MAX_ERROR))

		local divide, report
		if mapConfig.divide and DIVIDE_NAMES[mapConfig.divide] then
			divide, report = mapConfig.divide, "set for this map"
		else
			divide, report = ChooseDivide(symmetric, centroids[at1], centroids[at2])
		end
		Spring.Echo("[Start Spots] Divide: " .. DIVIDE_NAMES[divide] .. "  (" .. report .. ")")
		Spring.SetGameRulesParam("startDivide", divide)

		-- Which side of the line is whose: as the engine placed them.
		local lowTeam, highTeam = at1, at2
		local c1, c2 = centroids[at1], centroids[at2]
		if c1 and c2 then
			if SideDist(divide, c1.x, c1.z) > SideDist(divide, c2.x, c2.z) then lowTeam, highTeam = at2, at1 end
		elseif c1 then
			if SideDist(divide, c1.x, c1.z) > 0 then lowTeam, highTeam = at2, at1 end
		elseif c2 then
			if SideDist(divide, c2.x, c2.z) < 0 then lowTeam, highTeam = at2, at1 end
		end

		-- The map's own spots go to the side they are on.  One sitting on the
		-- line itself is nobody's.
		local span = DivideSpan(divide)
		local deadband = DEADBAND_SHARE * span
		local kept = {}
		local frontier = math.huge
		for _, s in ipairs(mapSpots) do
			local d = SideDist(divide, s.x, s.z)
			if math.abs(d) < deadband then
				Spring.Echo(string.format("[Start Spots]   start position (%.0f, %.0f) is on the divide, not used", s.x, s.z))
			else
				s.allyteam = (d < 0) and lowTeam or highTeam
				kept[#kept + 1] = s
				if math.abs(d) < frontier then frontier = math.abs(d) end
			end
		end
		mapSpots = kept

		-- How far back from the line an invented spot has to be: about as far
		-- as the map's own most forward spot, within limits.
		local front = FRONT_MAX_SHARE * span
		if frontier < math.huge then
			front = math.max(FRONT_MIN_SHARE * span, math.min(front, 0.8 * frontier))
		end

		local function CountSide(atID)
			local n = 0
			for _, s in ipairs(mapSpots) do
				if s.allyteam == atID then n = n + 1 end
			end
			return n
		end
		local function OnLow(c)  return SideDist(divide, c.x, c.z) <= -front end
		local function OnHigh(c) return SideDist(divide, c.x, c.z) >=  front end

		-- With the map's own spots, a side only needs one per player.  When
		-- every spot is invented, each side gets a few to choose from.
		local most = math.max(atTeamCounts[lowTeam], atTeamCounts[highTeam])
		local target = most
		if allInvented and extras then
			target = math.max(INVENTED_MIN, most + INVENTED_SPARE)
		end

		-- Matching pairs first, while the two sides are level and both short.
		local sym = pairable[divide] and divide or (pairable.rot and "rot") or nil
		if sym then
			while CountSide(lowTeam) < target and CountSide(lowTeam) == CountSide(highTeam) do
				local c, mx, mz = BestCandidate(OnLow, sym)
				if not c then break end
				c.used = true
				AddSpot(c.x, c.z, lowTeam, " [pair]")
				AddSpot(mx, mz, highTeam, " [pair]")
			end
		end
		-- Then each side on its own (an uneven or unsymmetric map).
		TopUp(function() return CountSide(lowTeam)  end, target, atTeamCounts[lowTeam],  OnLow,  lowTeam)
		TopUp(function() return CountSide(highTeam) end, target, atTeamCounts[highTeam], OnHigh, highTeam)
		-- A side still short of one spot per player may use any ground on its side.
		local function LowAny(c)  return SideDist(divide, c.x, c.z) < 0 end
		local function HighAny(c) return SideDist(divide, c.x, c.z) > 0 end
		TopUp(function() return CountSide(lowTeam)  end, 0, math.min(atTeamCounts[lowTeam],  1), LowAny,  lowTeam)
		TopUp(function() return CountSide(highTeam) end, 0, math.min(atTeamCounts[highTeam], 1), HighAny, highTeam)
	else
		----------------------------------------------------------------------
		-- FFA, three or more sides, or one side alone: top the whole set up,
		-- then (for sides) hand the spots out by distance.
		----------------------------------------------------------------------
		local target = teamCount
		if allInvented and extras then
			target = teamCount + math.max(INVENTED_SPARE, math.ceil(teamCount / 3))
		end
		-- Invented spots keep out of the middle of the map, where everyone meets.
		local midX, midZ = Game.mapSizeX / 2, Game.mapSizeZ / 2
		local midR = CENTRE_SHARE * math.min(Game.mapSizeX, Game.mapSizeZ)
		local function OffCentre(c)
			local dx, dz = c.x - midX, c.z - midZ
			return dx * dx + dz * dz >= midR * midR
		end
		TopUp(function() return #mapSpots end, target, 0, OffCentre, -1)
		TopUp(function() return #mapSpots end, 0, math.max(teamCount, MIN_SPOTS), Anywhere, -1)

		if isFFA then
			Spring.Echo("[Start Spots] FFA detected — all spots open to all players")
			-- all spots remain with allyteam = -1
		elseif numAT == 1 then
			for _, s in ipairs(mapSpots) do s.allyteam = allyteamIDs[1] end
		elseif numAT > 2 then
			-- ── Balanced greedy auction ───────────────────────────────────────
			-- Each side gets an equal share of the spots, the ones nearest to
			-- where the engine put it.
			local spotTotal = #mapSpots
			local base   = math.floor(spotTotal / numAT)
			local spare  = spotTotal - base * numAT   -- first `spare` sides get base+1
			local quota = {}
			for i, atID in ipairs(allyteamIDs) do
				quota[atID] = base + (i <= spare and 1 or 0)
			end

			local bids = {}
			for spotIdx, spot in ipairs(mapSpots) do
				for _, atID in ipairs(allyteamIDs) do
					local c = centroids[atID]
					if c then
						local dx, dz = spot.x - c.x, spot.z - c.z
						bids[#bids + 1] = { s = spotIdx, a = atID, d = dx * dx + dz * dz }
					end
				end
			end
			table.sort(bids, function(a, b)
				if a.d ~= b.d then return a.d < b.d end
				if a.s ~= b.s then return a.s < b.s end
				return a.a < b.a
			end)

			local assigned, sideCounts = {}, {}
			for _, atID in ipairs(allyteamIDs) do sideCounts[atID] = 0 end
			for _, bid in ipairs(bids) do
				if not assigned[bid.s] and sideCounts[bid.a] < quota[bid.a] then
					mapSpots[bid.s].allyteam = bid.a
					assigned[bid.s]          = true
					sideCounts[bid.a]        = sideCounts[bid.a] + 1
				end
			end
			-- Anything left (a side the engine gave no position) goes to the
			-- side with the fewest.
			for spotIdx, spot in ipairs(mapSpots) do
				if not assigned[spotIdx] then
					local fewest = allyteamIDs[1]
					for _, atID in ipairs(allyteamIDs) do
						if sideCounts[atID] < sideCounts[fewest] then fewest = atID end
					end
					spot.allyteam = fewest
					sideCounts[fewest] = sideCounts[fewest] + 1
				end
			end
		end
	end

	-- The terrain grid is only needed while building.
	terrain, candidates, resourcePoints = nil, nil, nil

	-- Each spot's zone.
	for i, spot in ipairs(mapSpots) do
		local nearest = math.huge
		for j, other in ipairs(mapSpots) do
			if j ~= i then
				local dx, dz = spot.x - other.x, spot.z - other.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d < nearest then nearest = d end
			end
		end
		spot.r = math.max(ZONE_MIN, math.min(ZONE_MAX, ZONE_SHARE * nearest))
		if spot.r > ZONE_SHARE * nearest + 1 then
			-- never across a neighbour's zone, however close the two are
			spot.r = math.max(96, 0.5 * nearest - 16)
		end
	end

	if #mapSpots == 0 then
		Spring.Echo("[Start Spots] No usable start positions and none could be invented — skipping placement phase")
		return
	end

	for i, spot in ipairs(mapSpots) do
		Spring.Echo(string.format("[Start Spots]   spot[%d] (%.0f, %.0f) → allyteam %d  zone %.0f%s",
		                          i, spot.x, spot.z, spot.allyteam, spot.r, spot.synthetic and "  (invented)" or ""))
	end

	-- Broadcast spot positions and side assignments for widget display.
	-- Claim state is NOT broadcast globally — each team tracks its own via
	-- team rules params with allied-only visibility (see AssignSpot).
	Spring.SetGameRulesParam("spotCount", #mapSpots)
	Spring.SetGameRulesParam("isFFA", isFFA and 1 or 0)
	Spring.SetGameRulesParam("startVoidWater", voidWater and 1 or 0)
	for i, spot in ipairs(mapSpots) do
		Spring.SetGameRulesParam("spot_" .. i .. "_x",  spot.x)
		Spring.SetGameRulesParam("spot_" .. i .. "_z",  spot.z)
		Spring.SetGameRulesParam("spot_" .. i .. "_at", spot.allyteam)
		Spring.SetGameRulesParam("spot_" .. i .. "_synth", spot.synthetic and 1 or 0)
		Spring.SetGameRulesParam("spot_" .. i .. "_r",  spot.r)
	end
end

--------------------------------------------------------------------------------
-- Public interface
--------------------------------------------------------------------------------

GG.StartSpots = {
	-- Returns spots (array, may be empty) and isFFA.  Builds on first call so
	-- callers don't depend on gadget callin ordering.  Must be called at or
	-- after GameStart: partitioning reads engine-assigned team start positions.
	Get = function()
		if not built then Build() end
		return mapSpots, isFFA
	end,

	-- May the team that has spot `spotIdx` start at (x, z)?
	InZone = function(spotIdx, x, z)
		local spot = mapSpots[spotIdx]
		if not spot or not x or not z then return false end
		return ZoneOK(spot.x, spot.z, spot.r or 0, x, z, voidWater)
	end,

	-- Free-for-all: give each team in `teamIDs` a spot of its own.  The spots
	-- used are the set that keeps the players farthest apart (every other
	-- base of a ring, opposite corners, ...); which player gets which is
	-- random.  Returns teamID → spotIdx; a team is left out when there are
	-- more teams than spots.
	AssignFFA = function(teamIDs)
		if not built then Build() end
		local result = {}

		-- The spots to hand out.  One in the middle of the map (the hill
		-- everyone else fights over) is left empty while there are enough
		-- without it.
		local pool, middle = {}, {}
		local midX, midZ = Game.mapSizeX / 2, Game.mapSizeZ / 2
		local midR = CENTRE_SHARE * math.min(Game.mapSizeX, Game.mapSizeZ)
		for i, spot in ipairs(mapSpots) do
			local dx, dz = spot.x - midX, spot.z - midZ
			if dx * dx + dz * dz < midR * midR then
				middle[#middle + 1] = i
			else
				pool[#pool + 1] = i
			end
		end
		if #pool < #teamIDs then
			for _, i in ipairs(middle) do pool[#pool + 1] = i end
			table.sort(pool)
		end

		local M, N = #pool, math.min(#teamIDs, #pool)
		if N == 0 then return result end

		-- dist[a][b]: between the a-th and b-th spot of the pool
		local dist = {}
		for i = 1, M do
			dist[i] = {}
			for j = 1, M do
				local dx, dz = mapSpots[pool[i]].x - mapSpots[pool[j]].x, mapSpots[pool[i]].z - mapSpots[pool[j]].z
				dist[i][j] = math.sqrt(dx * dx + dz * dz)
			end
		end

		-- Score a set: the closest two of its spots first, then how far each
		-- is from its nearest neighbour on average.
		local function Score(set)
			local closest, total = math.huge, 0
			for a = 1, #set do
				local near = math.huge
				for b = 1, #set do
					if a ~= b then
						local d = dist[set[a]][set[b]]
						if d < near then near = d end
					end
				end
				if near < closest then closest = near end
				if near < math.huge then total = total + near end
			end
			return closest, total
		end

		local best = {}          -- every set that ties for best
		local bestClosest, bestTotal = -1, -1
		local function Consider(set)
			local closest, total = Score(set)
			local tie = math.abs(closest - bestClosest) <= 1 and math.abs(total - bestTotal) <= N
			if tie then
				local copy = {}
				for k = 1, #set do copy[k] = set[k] end
				best[#best + 1] = copy
			elseif closest > bestClosest + 1 or (math.abs(closest - bestClosest) <= 1 and total > bestTotal) then
				local copy = {}
				for k = 1, #set do copy[k] = set[k] end
				best = { copy }
				bestClosest, bestTotal = closest, total
			end
		end

		-- How many sets there are to try: every one when that is few enough,
		-- otherwise one farthest-first set from each starting spot.
		local combos = 1
		for k = 1, N do combos = combos * (M - N + k) / k end
		if combos <= 20000 then
			local set = {}
			local function Choose(from, k)
				if k > N then Consider(set); return end
				for i = from, M - (N - k) do
					set[k] = i
					Choose(i + 1, k + 1)
				end
				set[k] = nil
			end
			Choose(1, 1)
		else
			for start = 1, M do
				local set, used = { start }, { [start] = true }
				while #set < N do
					local pick, pickD = nil, -1
					for i = 1, M do
						if not used[i] then
							local near = math.huge
							for _, j in ipairs(set) do
								if dist[i][j] < near then near = dist[i][j] end
							end
							if near > pickD then pick, pickD = i, near end
						end
					end
					set[#set + 1] = pick
					used[pick] = true
				end
				table.sort(set)
				Consider(set)
			end
		end

		local set = best[math.random(1, #best)]
		-- shuffle which team gets which spot
		for k = #set, 2, -1 do
			local j = math.random(1, k)
			set[k], set[j] = set[j], set[k]
		end
		for k = 1, N do result[teamIDs[k]] = pool[set[k]] end
		return result
	end,

	-- Last line of defense for anything about to be spawned.  On voidwater
	-- maps, returns the nearest position with solid ground under it when
	-- (x, z) is in the void; otherwise returns (x, z) untouched.  Covers
	-- engine-assigned fallback positions and shared-spot ring offsets,
	-- neither of which goes through spot validation.
	SafeSpawnPos = function(x, z)
		if voidWater == nil then
			local ok, mi = pcall(VFS.Include, "mapinfo.lua", nil, VFS.MAP)
			voidWater = MapHasVoidWater(ok and mi or nil)
		end
		if not voidWater or not x or not z then return x, z end
		local function Solid(px, pz) return HasSolidGround(px, pz, VOID_CLEARANCE_REAL) end
		if Solid(x, z) then return x, z end
		local nx, nz = FindNear(x, z, SPAWN_RESCUE_RADIUS, Solid)
		if nx then
			Spring.Echo(string.format("[Start Spots] Spawn position (%.0f, %.0f) is in the void, moved to (%.0f, %.0f)", x, z, nx, nz))
			return nx, nz
		end
		return x, z
	end,
}

function gadget:GameStart()
	if not built then Build() end
end
