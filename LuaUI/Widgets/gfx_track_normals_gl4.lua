function widget:GetInfo()
	return {
		name      = "Track Normals GL4",
		desc      = "Ground tracks that only bend the terrain's lighting: ruts and footprints pressed into the map instead of painted on it.",
		author    = "SplinterFaction",
		date      = "2026-12-20",
		license   = "GNU GPL, v2 or later",
		layer     = -5,
		enabled   = true,
	}
end

--------------------------------------------------------------------------------
-- Which units leave tracks
--
--   Every ground unit does, with a pattern picked from its move class:
--   WHEELED* leaves tyre ruts, WALKER* leaves footprints, anything else leaves
--   tank treads. Ships, hovers and aircraft leave nothing.
--   A walker on more than two legs (model pieces foot1, foot2, foot3, ...)
--   leaves plain round pads, in the lines its feet really walk.
--   Optional unitdef overrides:
--
--   customparams = {
--       track_type  = "tread",   -- tread | tyre | feet | pads | none
--       track_width = "22",      -- half width of the whole track, in elmos
--   }
--
-- How it works
--   * Each unit lays a ribbon behind it, one segment per stretch travelled.
--     A segment is written to the GPU once and expires in the shader.
--   * The ribbon carries no colour. The fragment shader builds a height
--     profile for the pattern (two ruts with lugs, or alternating footprints),
--     turns its slope into a normal on top of the map's own normal, and
--     outputs the ratio of sun lighting with that normal to sun lighting
--     without it. Drawn with a multiply blend, that ratio relights whatever
--     the map already drew there, so the map texture shows through unchanged.
--   * A little darkening in the pressed-in parts keeps tracks readable when
--     the sun is overhead or the camera is far away.
--   * The same segments are also drawn top-down into a small map-sized mask
--     (WG.TrackNormals.maskTex). The grass widget reads it and lays its blades
--     flat where something drove, so tracks are not hidden under the grass;
--     the grass stands back up as the track fades.
--------------------------------------------------------------------------------

local cfg = {
	life        = 75,     -- seconds a track lasts
	fadeFrom    = 0.55,   -- fraction of its life after which it starts to fill in
	depth       = 1.4,    -- elmos pressed into the ground by a unit 16 elmos half-wide
	occlusion   = 0.22,   -- darkening at the bottom of a rut (0 = lighting only)
	minSpacing  = 8,      -- elmos between stored points while turning
	maxSpacing  = 40,     -- elmos between stored points on a straight run
	turnDot     = 0.9962, -- heading change (cosine) that forces a new point
	maxAir      = 6,      -- unit origin further than this above the ground: no track
	maxWade     = 3,      -- ground deeper than this under water: no track
	jump        = 160,    -- a move longer than this in one sample starts a new run
	lift        = 0.35,   -- elmos above the heightmap
	maskTexel   = 4,      -- elmos per texel of the grass mask
	maskMaxSize = 4096,
	maskEvery   = 8,      -- game frames between mask redraws
	grassPress  = { 1.0, 1.0, 0.8 }, -- how flat tread, tyre and feet lay the grass
	ringSegments = 32768,
	maxLive     = 1024,   -- live segments (one per moving unit)
}

--------------------------------------------------------------------------------

local spGetUnitPosition    = Spring.GetUnitPosition
local spGetUnitDirection   = Spring.GetUnitDirection
local spGetUnitDefID       = Spring.GetUnitDefID
local spGetUnitAllyTeam    = Spring.GetUnitAllyTeam
local spGetMyAllyTeamID    = Spring.GetMyAllyTeamID
local spGetSpectatingState = Spring.GetSpectatingState
local spGetAllUnits        = Spring.GetAllUnits
local spGetGameFrame       = Spring.GetGameFrame
local spGetFrameTimeOffset = Spring.GetFrameTimeOffset or function() return 0 end
local spGetGroundHeight    = Spring.GetGroundHeight
local spEcho               = Spring.Echo

local sqrt, min, max = math.sqrt, math.min, math.max

local GAME_SPEED = Game.gameSpeed or 30
local FLOATS_PER_INSTANCE = 16
local RING       = cfg.ringSegments
local MAX_LIVE   = cfg.maxLive
local EXPIRED_T  = -1e9
local KIND = { tread = 0, tyre = 1, feet = 2, pads = 3 }
local PAD_RADIUS = 0.23 -- pad radius as a part of the track's half width (the shader uses the same number)
local GRID_ALONG, GRID_ACROSS = 4, 4 -- quads per segment, so it follows the ground

local defCache = {}   -- unitDefID -> info, or false
local units    = {}   -- unitID -> emitter

local myAllyTeamID, fullView = nil, false
local now, lastFrame = 0, -1

local ringCursor, ringWritten = 0, 0
local ringScratch, ringBatch, ringFloats = {}, 0, 0
local liveScratch, liveCount, livePrev = {}, 0, 0

local shader, maskShader, vao, vertVBO, indexVBO, instVBO
local maskTex, maskW, maskH
local maskDirty, maskFrame = false, -1000
local glReady, glFailed = false, false
local numIndices = 0
local debugMode = 0
local statSegments = 0

--------------------------------------------------------------------------------
-- Unitdefs
--------------------------------------------------------------------------------

local function PatternForDef(ud)
	if ud.canFly or ud.isBuilding or (ud.speed or 0) <= 0 then return nil end
	local md = ud.moveDef
	if not md or not md.name then return nil end
	local family = md.family
	if family == "ship" or family == "boat" or family == "hover" then return nil end
	local classes = Game.speedModClasses
	if classes and md.smClass ~= nil and (md.smClass == classes.Ship or md.smClass == classes.Hover) then
		return nil
	end
	local name = md.name:lower()
	if name:find("ship", 1, true) or name:find("boat", 1, true) or name:find("hover", 1, true) then return nil end
	if name:find("wheel", 1, true) then return KIND.tyre end
	if name:find("walker", 1, true) or name:find("bot", 1, true) or family == "kbot" then return KIND.feet end
	return KIND.tread
end

local function GetDefInfo(unitDefID)
	local info = defCache[unitDefID]
	if info ~= nil then return info end
	info = false

	local ud = UnitDefs[unitDefID]
	if ud then
		local cp = ud.customParams or {}
		local kind
		if cp.track_type then
			kind = KIND[cp.track_type:lower()] -- "none" and anything unknown switch tracks off
		else
			kind = PatternForDef(ud)
		end
		if kind then
			local halfW = tonumber(cp.track_width)
			if not halfW then
				local m = ud.model or {}
				local foot = (ud.xsize or 4) * 4
				halfW = (m.maxx and m.minx) and max(m.maxx, -m.minx) * 0.8 or foot * 0.8
				halfW = min(halfW, foot) -- arms and guns should not widen the track
			end
			info = { kind = kind, halfW = max(halfW, 5), fixed = (cp.track_type or cp.track_width) and true or false }
		end
	end
	defCache[unitDefID] = info
	return info
end

--------------------------------------------------------------------------------
-- GPU ring
--------------------------------------------------------------------------------

local function WriteInstance(d, n, x0, z0, nx0, nz0, x1, z1, nx1, nz1, t0, t1, i0, i1, v0, v1, halfW, kind)
	d[n + 1],  d[n + 2],  d[n + 3],  d[n + 4]  = x0, z0, nx0, nz0
	d[n + 5],  d[n + 6],  d[n + 7],  d[n + 8]  = x1, z1, nx1, nz1
	d[n + 9],  d[n + 10], d[n + 11], d[n + 12] = t0, t1, i0, i1
	d[n + 13], d[n + 14], d[n + 15], d[n + 16] = v0, v1, halfW, kind
	return n + FLOATS_PER_INSTANCE
end

local function FlushRing()
	if ringBatch <= 0 then return end
	if instVBO then
		instVBO:Upload(ringScratch, -1, MAX_LIVE + ringCursor, 1, ringFloats)
	end
	ringCursor = ringCursor + ringBatch
	if ringCursor >= RING then ringCursor = ringCursor - RING end
	ringWritten = ringWritten + ringBatch
	ringBatch, ringFloats = 0, 0
end

-- stores the segment from the emitter's last point to (x, z)
local function Append(e, x, z, nx, nz, v, inten)
	if ringBatch >= RING - ringCursor then FlushRing() end -- one upload never crosses the ring end
	ringFloats = WriteInstance(ringScratch, ringFloats,
		e.px, e.pz, e.pnx, e.pnz, x, z, nx, nz, e.pt, now, e.pi, inten, e.pv, v, e.halfW, e.kind)
	ringBatch = ringBatch + 1
	statSegments = statSegments + 1
end

local function SetPrev(e, x, z, nx, nz, v, inten)
	e.hasPrev = true
	e.px, e.pz, e.pnx, e.pnz, e.pt, e.pv, e.pi = x, z, nx, nz, now, v, inten
end

-- ends the run: what was the live segment becomes a stored one
local function Close(e)
	if e.hasPrev and e.hasLive then
		local t = now
		now = e.lt -- laid when the unit last moved, not when the run ended
		Append(e, e.lx, e.lz, e.lnx, e.lnz, e.lv, 1)
		now = t
	end
	e.hasPrev, e.hasLive = false, false
end

--------------------------------------------------------------------------------
-- Units
--------------------------------------------------------------------------------

-- A walker's feet, read once per unitdef from the first unit of it we see: one with more than
-- two feet gets the pad pattern, as wide as the lines its feet walk in.
local function ResolveFeet(unitID, info)
	info.feetKnown = true
	if info.fixed or info.kind ~= KIND.feet then return end
	local pieces = Spring.GetUnitPieceMap and Spring.GetUnitPieceMap(unitID)
	if not pieces or not Spring.GetUnitPiecePosition then
		info.feetKnown = false -- not readable now, try the next unit
		return
	end
	local count, sumX, sumR, sized = 0, 0, 0, 0
	for i = 1, 16 do
		local piece = pieces["foot" .. i]
		if not piece then break end
		local x = Spring.GetUnitPiecePosition(unitID, piece)
		if x then
			count, sumX = count + 1, sumX + math.abs(x)
			local pi = Spring.GetUnitPieceInfo and Spring.GetUnitPieceInfo(unitID, piece)
			if pi and pi.min and pi.max then
				sumR, sized = sumR + (pi.max[1] - pi.min[1]) * 0.5, sized + 1
			end
		end
	end
	if count < 3 then return end
	local footX = sumX / count
	local radius = (sized > 0) and (sumR / sized) or footX * 0.3
	info.kind = KIND.pads
	-- the shader puts the pads at (1 - PAD_RADIUS) of the half width
	info.halfW = max(footX / (1 - PAD_RADIUS), radius / PAD_RADIUS * 0.8, 5)
end

local function AddUnit(unitID, unitDefID)
	if units[unitID] then return end
	local info = GetDefInfo(unitDefID)
	if not info then return end
	if not info.feetKnown then ResolveFeet(unitID, info) end
	units[unitID] = {
		kind = info.kind, halfW = info.halfW, hasPrev = false, hasLive = false,
		-- every unit starts its pattern somewhere else, so a column does not step in unison
		v0 = ((unitID * 0.61803398875) % 1.0) * 97,
		px = 0, pz = 0, pnx = 0, pnz = 0, pt = 0, pv = 0, pi = 0,
		lx = 0, lz = 0, lnx = 0, lnz = 0, lv = 0, lt = 0,
	}
end

local function RemoveUnit(unitID)
	local e = units[unitID]
	if e then
		Close(e)
		units[unitID] = nil
	end
end

local function IsOwnSide(unitID)
	if fullView then return true end
	local at = spGetUnitAllyTeam(unitID)
	return at ~= nil and at == myAllyTeamID
end

local function SeedUnits()
	-- GetAllUnits only lists what this player can see
	for _, unitID in ipairs(spGetAllUnits()) do
		local udid = spGetUnitDefID(unitID)
		if udid then AddUnit(unitID, udid) end
	end
end

local function SampleUnit(unitID, e)
	local x, y, z = spGetUnitPosition(unitID)
	if not x then Close(e) return end
	local gy = spGetGroundHeight(x, z)
	if y - gy > cfg.maxAir or gy < -cfg.maxWade then Close(e) return end
	local fx, _, fz = spGetUnitDirection(unitID)
	if not fx then Close(e) return end
	local fl = sqrt(fx * fx + fz * fz)
	if fl < 1e-4 then Close(e) return end
	local nx, nz = fz / fl, -fx / fl -- sideways

	if not e.hasPrev then
		SetPrev(e, x, z, nx, nz, e.v0, 0) -- a run fades in from its first point
		e.first = true
		e.hasLive = false
		return
	end

	local dx, dz = x - e.px, z - e.pz
	local dist = sqrt(dx * dx + dz * dz)
	if dist > cfg.jump then
		Close(e)
		return
	end
	if dist < 0.5 then
		-- standing still: keep whatever live segment there is
		return
	end
	local v = e.pv + dist
	e.hasLive = true
	e.lx, e.lz, e.lnx, e.lnz, e.lv, e.lt = x, z, nx, nz, v, now

	local turned = (nx * e.pnx + nz * e.pnz) < cfg.turnDot
	local need = e.first and cfg.minSpacing or ((turned and cfg.minSpacing) or cfg.maxSpacing)
	if dist >= need then
		Append(e, x, z, nx, nz, v, 1)
		SetPrev(e, x, z, nx, nz, v, 1)
		e.first = false
		e.hasLive = false
	end
end

local function SampleAll()
	local d, nfl, count = liveScratch, 0, 0
	for unitID, e in pairs(units) do
		SampleUnit(unitID, e)
		if e.hasLive and e.hasPrev and count < MAX_LIVE then
			nfl = WriteInstance(d, nfl, e.px, e.pz, e.pnx, e.pnz, e.lx, e.lz, e.lnx, e.lnz,
				e.pt, e.lt, e.pi, 1, e.pv, e.lv, e.halfW, e.kind)
			count = count + 1
		end
	end
	-- expire slots that were live last time but not this time
	for _ = count + 1, livePrev do
		nfl = WriteInstance(d, nfl, 0, 0, 0, 0, 0, 0, 0, 0, EXPIRED_T, EXPIRED_T, 0, 0, 0, 0, 0, 0)
	end
	local total = max(count, livePrev)
	livePrev, liveCount = count, count
	if total > 0 and instVBO then
		instVBO:Upload(d, -1, 0, 1, nfl)
	end
end

--------------------------------------------------------------------------------
-- Shaders
--------------------------------------------------------------------------------

local vsSrc = [[
#version 420
#extension GL_ARB_uniform_buffer_object : require
#extension GL_ARB_shading_language_420pack : require
#line 10000

layout (location = 0) in vec2 uv;      // x: 0..1 along the segment, y: -1..1 across
layout (location = 1) in vec4 p0n0;    // xy: start on the ground (world xz), zw: sideways unit vector
layout (location = 2) in vec4 p1n1;    // the same for the end
layout (location = 3) in vec4 times;   // x,y: birth time of start and end, z,w: strength
layout (location = 4) in vec4 misc;    // x,y: distance travelled at start and end, z: half width, w: pattern

uniform sampler2D heightmapTex;
uniform float gameTime;
uniform vec2 lifeFade;   // lifetime, fraction of it after which the track fades
uniform float lift;
uniform float maskPass;  // 1: draw top-down into the grass mask

//__ENGINEUNIFORMBUFFERDEFS__

out DataVS {
	vec3 world;
	vec2 q;          // x: elmos across from the centre line, y: elmos travelled
	vec2 side;       // sideways unit vector (world xz)
	flat vec2 fwd;   // direction of travel (world xz)
	flat float halfW;
	flat float kind;
	float strength;
} vs;

vec2 HeightmapUV(vec2 xz) {
	// texel centres sit on the heightmap corners
	xz += vec2(-8.0) * (xz / mapSize.xy) + vec2(4.0);
	xz = clamp(xz, vec2(8.0), mapSize.xy - vec2(8.0));
	return xz / mapSize.xy;
}

void main() {
	float age1 = gameTime - times.y;
	if (age1 >= lifeFade.x || max(times.z, times.w) <= 0.0 || misc.z <= 0.0) {
		gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
		vs.world = vec3(0.0); vs.q = vec2(0.0); vs.side = vec2(1.0, 0.0); vs.fwd = vec2(0.0, 1.0);
		vs.halfW = 1.0; vs.kind = 0.0; vs.strength = 0.0;
		return;
	}

	vec2 centre = mix(p0n0.xy, p1n1.xy, uv.x);
	vec2 n = mix(p0n0.zw, p1n1.zw, uv.x);
	float nl = length(n);
	n = (nl > 1e-4) ? n / nl : vec2(1.0, 0.0);

	// a hair wider than the pattern, so its soft outer edge is not cut off
	float halfW = misc.z;
	float reach = halfW + 2.5;
	vec2 xz = centre + n * (uv.y * reach);
	float y = textureLod(heightmapTex, HeightmapUV(xz), 0.0).x + lift;
	vec3 pos = vec3(xz.x, y, xz.y);

	vec2 travel = p1n1.xy - p0n0.xy;
	float tl = length(travel);

	float age = max(gameTime - mix(times.x, times.y, uv.x), 0.0);
	float fade = 1.0 - smoothstep(lifeFade.y, 1.0, age / lifeFade.x);

	vs.world    = pos;
	vs.q        = vec2(uv.y * reach, mix(misc.x, misc.y, uv.x));
	vs.side     = n;
	vs.fwd      = (tl > 1e-3) ? travel / tl : vec2(-n.y, n.x);
	vs.halfW    = halfW;
	vs.kind     = misc.w;
	vs.strength = mix(times.z, times.w, uv.x) * fade * smoothstep(-3.0, 0.0, y);

	if (maskPass > 0.5) {
		gl_Position = vec4(xz / mapSize.xy * 2.0 - 1.0, 0.0, 1.0);
	} else {
		gl_Position = cameraViewProj * vec4(pos, 1.0);
	}
}
]]

local fsSrc = [[
#version 420
#extension GL_ARB_uniform_buffer_object : require
#extension GL_ARB_shading_language_420pack : require
#line 20000

uniform sampler2D normalsTex;
uniform sampler2DShadow shadowTex;
uniform float useShadow;
uniform float depthScale;   // elmos pressed in by a unit 16 elmos half-wide
uniform float occlusion;
uniform float debugMode;

//__ENGINEUNIFORMBUFFERDEFS__

in DataVS {
	vec3 world;
	vec2 q;
	vec2 side;
	flat vec2 fwd;
	flat float halfW;
	flat float kind;
	float strength;
} vs;

out vec4 fragColor;

float sdRoundBox(vec2 p, vec2 b, float r) {
	vec2 d = abs(p) - b + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

// Height of the pressed ground in units of the rut depth: -1 at the bottom of a rut,
// a little above 0 on the lip pushed up beside it. px is the size of a pixel in elmos.
float Profile(vec2 q, float halfW, float kind, float px) {
	if (kind < 1.5) {
		// two ruts with lugs across them; tyres get chevrons, treads get straight bars
		float c  = halfW * 0.66;
		float bw = max(halfW * 0.27, 1.6);
		float ad = abs(abs(q.x) - c);
		float soft = min(1.1, bw * 0.55) + px;
		float inside = 1.0 - smoothstep(bw - soft, bw, ad);
		float lip = 0.16 * exp(-pow((ad - bw - 0.6) / 0.9, 2.0)) * (1.0 - inside);

		float period = max(bw * 1.1, 3.2);
		float chevron = (kind > 0.5) ? 0.8 : 0.0;
		float tw = abs(fract(q.y / period + chevron * ad / period) - 0.5) * 2.0;
		float aa = clamp(px / period * 2.0, 0.0, 0.5);
		float lug = smoothstep(0.38 - aa, 0.62 + aa, tw);
		lug = mix(lug, 0.5, clamp(px / period * 2.5 - 0.5, 0.0, 1.0)); // too small to see: flat

		return lip - inside * (0.58 + 0.42 * lug);
	}

	if (kind > 2.5) {
		// many-legged walkers: a plain round pad, left and right lines out of step
		// (no toes: they would point the wrong way whenever the unit backs up)
		float r = max(halfW * 0.23, 2.0);
		float gap = r * 3.6;
		float phase = q.y / gap + ((q.x > 0.0) ? 0.5 : 0.0);
		vec2 l = vec2(abs(q.x) - (halfW - r), (fract(phase) - 0.5) * gap);
		float pad = r * 0.9;
		float sd = length(l) - pad;
		float soft = min(1.0, pad * 0.3) + px;
		float inside = 1.0 - smoothstep(-soft, 0.0, sd);
		float lip = 0.14 * exp(-pow((sd - 0.6) / 0.9, 2.0)) * (1.0 - inside);
		// a shallow dish: deepest in the middle of the pad
		float dish = smoothstep(pad, 0.0, length(l));
		return lip - inside * (0.8 + 0.2 * dish);
	}

	// footprints, left and right alternating
	float stride = halfW * 2.4;
	float phase = q.y / stride + ((q.x > 0.0) ? 0.5 : 0.0);
	vec2 l = vec2(abs(q.x) - halfW * 0.58, (fract(phase) - 0.5) * stride);
	vec2 foot = vec2(max(halfW * 0.27, 1.6), max(halfW * 0.40, 2.2));
	float sd = sdRoundBox(l, foot, foot.x * 0.6);
	float soft = min(1.0, foot.x * 0.5) + px;
	float inside = 1.0 - smoothstep(-soft, 0.0, sd);
	float lip = 0.14 * exp(-pow((sd - 0.6) / 0.9, 2.0)) * (1.0 - inside);
	// the heel digs in a little deeper than the toe
	return lip - inside * (0.78 + 0.22 * smoothstep(foot.y, -foot.y, l.y));
}

void main() {
	float strength = clamp(vs.strength, 0.0, 1.0);
	if (strength < 0.004) discard;

	float px = max(fwidth(vs.q.x), fwidth(vs.q.y));
	float e  = max(0.2, px * 0.75);
	float h0 = Profile(vs.q, vs.halfW, vs.kind, px);
	float hx = Profile(vs.q + vec2(e, 0.0), vs.halfW, vs.kind, px);
	float hy = Profile(vs.q + vec2(0.0, e), vs.halfW, vs.kind, px);
	if (abs(h0) + abs(hx - h0) + abs(hy - h0) < 0.002) discard; // untouched ground between the ruts

	float depth = depthScale * clamp(vs.halfW / 16.0, 0.6, 1.7) * strength;
	vec2 slope = vec2(hx - h0, hy - h0) / e * depth;

	// the map's own normal here, and the track's frame on top of it
	vec3 N;
	N.xz = texture(normalsTex, vs.world.xz / mapSize.xy).ra;
	N.y  = sqrt(max(1.0 - dot(N.xz, N.xz), 0.0));
	vec3 T = vec3(vs.side.x, 0.0, vs.side.y);
	vec3 B = vec3(vs.fwd.x, 0.0, vs.fwd.y);
	T = normalize(T - N * dot(T, N));
	B = normalize(B - N * dot(B, N));
	vec3 Nt = normalize(N - slope.x * T - slope.y * B);

	vec3 L = normalize(sunDir.xyz);
	float shadow = 1.0;
	if (useShadow > 0.5) {
		vec4 sp = shadowView * vec4(vs.world, 1.0);
		sp.xy += vec2(0.5);
		shadow = mix(1.0, textureProj(shadowTex, sp), shadowDensity.x);
	}
	vec3 sun  = sunDiffuseMap.rgb * shadow;
	vec3 lit0 = sunAmbientMap.rgb + sun * max(dot(N,  L), 0.0);
	vec3 lit1 = sunAmbientMap.rgb + sun * max(dot(Nt, L), 0.0);
	vec3 ratio = lit1 / max(lit0, vec3(0.02));

	// pressed-in ground sees less of the sky
	ratio *= 1.0 - occlusion * strength * clamp(-h0, 0.0, 1.0);

	if (debugMode > 1.5) {
		fragColor = vec4(Nt * 0.25 + 0.25, 1.0);          // the bent normal
	} else if (debugMode > 0.5) {
		fragColor = vec4(vec3(0.5 + 0.5 * h0), 1.0) * 0.5; // the height profile
	} else {
		// multiply blend: 0.5 leaves the map as it is
		fragColor = vec4(clamp(ratio, 0.0, 2.0) * 0.5, 1.0);
	}
}
]]

-- how flat the grass lies: the whole width of the unit, not only its ruts
local maskFsSrc = [[
#version 420
#line 30000

uniform vec3 press;   // per pattern

in DataVS {
	vec3 world;
	vec2 q;
	vec2 side;
	flat vec2 fwd;
	flat float halfW;
	flat float kind;
	float strength;
} vs;

out vec4 fragColor;

void main() {
	float band = 1.0 - smoothstep(vs.halfW * 0.7, vs.halfW + 2.0, abs(vs.q.x));
	float p = (vs.kind < 0.5) ? press.x : ((vs.kind < 1.5) ? press.y : press.z);
	fragColor = vec4(clamp(vs.strength, 0.0, 1.0) * band * p);
}
]]

--------------------------------------------------------------------------------
-- GL setup (only legal inside draw callins)
--------------------------------------------------------------------------------

local function ZeroInstanceBuffer()
	local CHUNK = 1024
	local zeros = {}
	for i = 1, CHUNK * FLOATS_PER_INSTANCE do zeros[i] = 0 end
	local total, off = MAX_LIVE + RING, 0
	while off < total do
		local n = min(CHUNK, total - off)
		instVBO:Upload(zeros, -1, off, 1, n * FLOATS_PER_INSTANCE)
		off = off + n
	end
end

local function InitGL()
	local ok, LuaShader = pcall(VFS.Include, "LuaUI/Widgets/Include/LuaShader.lua")
	if not ok or not LuaShader then
		spEcho("[TrackNormals] LuaShader.lua not found, widget disabled")
		return false
	end
	local defs = LuaShader.GetEngineUniformBufferDefs()
	shader = LuaShader({
		vertex   = (vsSrc:gsub("//__ENGINEUNIFORMBUFFERDEFS__", defs)),
		fragment = (fsSrc:gsub("//__ENGINEUNIFORMBUFFERDEFS__", defs)),
		uniformInt = {
			heightmapTex = 0,
			normalsTex   = 1,
			shadowTex    = 2,
		},
		uniformFloat = {
			gameTime   = 0,
			lifeFade   = { cfg.life, cfg.fadeFrom },
			lift       = cfg.lift,
			maskPass   = 0,
			useShadow  = 0,
			depthScale = cfg.depth,
			occlusion  = cfg.occlusion,
			debugMode  = 0,
		},
	}, "TrackNormalsGL4")
	if not shader:Initialize() then
		spEcho("[TrackNormals] shader failed to compile, widget disabled")
		return false
	end

	-- the grass mask is optional: without it tracks still draw, the grass just does not lie down
	maskShader = LuaShader({
		vertex   = (vsSrc:gsub("//__ENGINEUNIFORMBUFFERDEFS__", defs)),
		fragment = maskFsSrc,
		uniformInt = { heightmapTex = 0 },
		uniformFloat = {
			gameTime = 0,
			lifeFade = { cfg.life, cfg.fadeFrom },
			lift     = 0,
			maskPass = 1,
			press    = cfg.grassPress,
		},
	}, "TrackNormalsMaskGL4")
	if maskShader:Initialize() then
		maskW = min(cfg.maskMaxSize, math.ceil(Game.mapSizeX / cfg.maskTexel))
		maskH = min(cfg.maskMaxSize, math.ceil(Game.mapSizeZ / cfg.maskTexel))
		maskTex = gl.CreateTexture(maskW, maskH, {
			format = 0x8229, -- GL_R8
			min_filter = GL.LINEAR, mag_filter = GL.LINEAR,
			wrap_s = GL.CLAMP_TO_EDGE, wrap_t = GL.CLAMP_TO_EDGE,
			fbo = true,
		})
	end
	if maskTex then
		gl.RenderToTexture(maskTex, gl.Clear, GL.COLOR_BUFFER_BIT, 0, 0, 0, 0)
		WG.TrackNormals = { maskTex = maskTex }
	else
		spEcho("[TrackNormals] no grass mask, grass will not lie down along tracks")
		if maskShader then maskShader:Finalize() end
		maskShader = nil
	end

	-- a small grid per segment, so a long segment still follows the ground
	local verts, nv = {}, 0
	for i = 0, GRID_ALONG do
		for j = 0, GRID_ACROSS do
			verts[nv + 1], verts[nv + 2] = i / GRID_ALONG, j / GRID_ACROSS * 2 - 1
			nv = nv + 2
		end
	end
	local idx, ni = {}, 0
	local row = GRID_ACROSS + 1
	for i = 0, GRID_ALONG - 1 do
		for j = 0, GRID_ACROSS - 1 do
			local a = i * row + j
			local b, c, d = a + 1, a + row, a + row + 1
			idx[ni + 1], idx[ni + 2], idx[ni + 3] = a, c, d
			idx[ni + 4], idx[ni + 5], idx[ni + 6] = a, d, b
			ni = ni + 6
		end
	end
	numIndices = ni

	vertVBO = gl.GetVBO(GL.ARRAY_BUFFER, false)
	vertVBO:Define(nv / 2, { { id = 0, name = "uv", size = 2 } })
	vertVBO:Upload(verts)

	indexVBO = gl.GetVBO(GL.ELEMENT_ARRAY_BUFFER, false)
	indexVBO:Define(ni)
	indexVBO:Upload(idx)

	instVBO = gl.GetVBO(GL.ARRAY_BUFFER, true)
	instVBO:Define(MAX_LIVE + RING, {
		{ id = 1, name = "p0n0",  size = 4 },
		{ id = 2, name = "p1n1",  size = 4 },
		{ id = 3, name = "times", size = 4 },
		{ id = 4, name = "misc",  size = 4 },
	})
	ZeroInstanceBuffer()

	vao = gl.GetVAO()
	vao:AttachVertexBuffer(vertVBO)
	vao:AttachIndexBuffer(indexVBO)
	vao:AttachInstanceBuffer(instVBO)
	return true
end

local function ShutdownGL()
	if shader then shader:Finalize() end
	if maskShader then maskShader:Finalize() end
	if maskTex then gl.DeleteTexture(maskTex) end
	maskShader, maskTex = nil, nil
	WG.TrackNormals = nil
	if vao then vao:Delete() end
	if vertVBO then vertVBO:Delete() end
	if indexVBO then indexVBO:Delete() end
	if instVBO then instVBO:Delete() end
	shader, vao, vertVBO, indexVBO, instVBO = nil, nil, nil, nil, nil
	glReady = false
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

local function MaskPass(count, gameTime)
	gl.Clear(GL.COLOR_BUFFER_BIT, 0, 0, 0, 0)
	if count <= 0 then return end
	gl.Blending(GL.ONE, GL.ONE_MINUS_SRC_COLOR) -- overlapping tracks saturate instead of adding up
	gl.DepthTest(false)
	gl.DepthMask(false)
	gl.Culling(false)
	gl.Texture(0, "$heightmap")
	maskShader:Activate()
	maskShader:SetUniformFloat("gameTime", gameTime)
	vao:DrawElements(GL.TRIANGLES, numIndices, 0, count, 0)
	maskShader:Deactivate()
	gl.Texture(0, false)
	gl.Blending(GL.SRC_ALPHA, GL.ONE_MINUS_SRC_ALPHA)
end

local function UpdateMask()
	if not maskTex then return end
	local frame = spGetGameFrame()
	-- redrawn while tracks are being laid, and now and then so old ones fade
	local due = maskDirty and cfg.maskEvery or cfg.maskEvery * 8
	if frame - maskFrame < due and frame >= maskFrame then return end
	maskFrame, maskDirty = frame, false
	local ringUsed = min(ringWritten, RING)
	gl.RenderToTexture(maskTex, MaskPass, (ringUsed > 0 or liveCount > 0) and MAX_LIVE + ringUsed or 0, frame / GAME_SPEED)
end

local function Draw()
	UpdateMask()
	local ringUsed = min(ringWritten, RING)
	if liveCount == 0 and ringUsed == 0 then return end

	local haveShadows = Spring.HaveShadows and Spring.HaveShadows()

	if debugMode > 0 then
		gl.Blending(GL.ONE, GL.ZERO)
	else
		gl.Blending(GL.DST_COLOR, GL.SRC_COLOR) -- 2 * map * track
	end
	gl.DepthTest(GL.LEQUAL)
	gl.DepthMask(false)
	gl.Culling(false)
	gl.PolygonOffset(-2, -2)
	gl.Texture(0, "$heightmap")
	gl.Texture(1, "$normals")
	if haveShadows then gl.Texture(2, "$shadow") end

	shader:Activate()
	shader:SetUniformFloat("gameTime", (spGetGameFrame() + (spGetFrameTimeOffset() or 0)) / GAME_SPEED)
	shader:SetUniformFloat("useShadow", haveShadows and 1 or 0)
	shader:SetUniformFloat("debugMode", debugMode)
	vao:DrawElements(GL.TRIANGLES, numIndices, 0, MAX_LIVE + ringUsed, 0)
	shader:Deactivate()

	gl.Texture(0, false)
	gl.Texture(1, false)
	gl.Texture(2, false)
	gl.PolygonOffset(false)
	gl.DepthMask(true)
	gl.DepthTest(false)
	gl.Blending(GL.SRC_ALPHA, GL.ONE_MINUS_SRC_ALPHA)
end

--------------------------------------------------------------------------------
-- Callins
--------------------------------------------------------------------------------

local function RefreshViewState()
	myAllyTeamID = spGetMyAllyTeamID()
	local spec, fv = spGetSpectatingState()
	fullView = (spec and fv) or false
end

function widget:Initialize()
	if not gl.GetVBO or not gl.GetVAO then
		spEcho("[TrackNormals] GL4 VBO/VAO support missing, widget disabled")
		widgetHandler:RemoveWidget(self)
		return
	end
	RefreshViewState()
	SeedUnits()
end

function widget:Shutdown()
	ShutdownGL()
end

function widget:PlayerChanged()
	RefreshViewState()
	for unitID in pairs(units) do
		if not IsOwnSide(unitID) then RemoveUnit(unitID) end
	end
	SeedUnits()
end

function widget:UnitCreated(unitID, unitDefID)
	if IsOwnSide(unitID) then AddUnit(unitID, unitDefID) end
end

function widget:UnitEnteredLos(unitID, unitTeam, allyTeam, unitDefID)
	AddUnit(unitID, unitDefID or spGetUnitDefID(unitID))
end

function widget:UnitLeftLos(unitID)
	if not IsOwnSide(unitID) then RemoveUnit(unitID) end
end

function widget:UnitDestroyed(unitID)
	RemoveUnit(unitID)
end

function widget:UnitTaken(unitID)
	RemoveUnit(unitID)
end

function widget:UnitGiven(unitID, unitDefID)
	RemoveUnit(unitID)
	if IsOwnSide(unitID) then AddUnit(unitID, unitDefID) end
end

function widget:Update()
	if not glReady then return end
	local frame = spGetGameFrame()
	if frame == lastFrame then return end
	lastFrame = frame
	now = frame / GAME_SPEED
	SampleAll()
	if ringBatch > 0 or liveCount > 0 then maskDirty = true end
	FlushRing()
end

function widget:DrawWorldPreUnit()
	if glFailed then return end
	if not glReady then
		if not InitGL() then
			glFailed = true
			widgetHandler:RemoveWidget(self)
			return
		end
		glReady = true
	end
	Draw()
end

function widget:TextCommand(command)
	if command == "tracknormals_info" then
		local n = 0
		for _ in pairs(units) do n = n + 1 end
		spEcho(string.format("[TrackNormals] units=%d live=%d ring=%d/%d segments=%d",
			n, liveCount, min(ringWritten, RING), RING, statSegments))
		return true
	end
	local mode = command:match("^tracknormals_debug%s*(%d*)$")
	if mode then
		-- 0: off, 1: height profile, 2: bent normal
		debugMode = tonumber(mode) or ((debugMode + 1) % 3)
		spEcho("[TrackNormals] debug view " .. debugMode)
		return true
	end
end
