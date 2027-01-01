function widget:GetInfo()
	return {
		name      = "Ship Wakes GL4",
		desc      = "Foam wakes behind moving ships: a churned strip astern and two bow arms that spread outward. Append-only GPU ring with shader-side expiry and drift.",
		author    = "SplinterFaction",
		date      = "2026-12-18",
		license   = "GNU GPL, v2 or later",
		layer     = 5,
		enabled   = true,
	}
end

--------------------------------------------------------------------------------
-- Which units get a wake
--
--   Every unit whose move class is a ship gets one, sized from its model.
--   So does every hover, while it is over water.
--   Optional unitdef overrides:
--
--   customparams = {
--       wake_scale = "0",     -- 0 switches the wake off, other values scale it
--       wake_bow   = "40",    -- elmos from the unit origin forward to the bow
--       wake_stern = "38",    -- elmos from the unit origin back to the stern
--       wake_beam  = "14",    -- half width of the hull at the waterline
--   }
--
-- How it works
--   * Each ship has three emitters: the stern (a foam strip that widens and
--     breaks up) and the two bow arms. Every emitter lays down a flat ribbon on
--     the water, one segment per stretch travelled.
--   * A segment is written to the GPU once. The vertex shader moves it from
--     its age: a bow arm drifts outward at a speed fixed when it was laid, so
--     the two arms open into a V that follows the ship through its turns.
--     Segments expire in the shader; nothing is rebuilt per frame.
--   * The live region holds one segment per emitter, from the last stored
--     point to the ship as it is now, so the wake stays attached to the hull.
--   * Foam is procedural (noise thresholded by a density that falls with age),
--     lit by the sun and ambient colour so it darkens at night.
--------------------------------------------------------------------------------

local cfg = {
	-- stern strip
	sternLife     = 5.5,    -- seconds
	sternWidth    = 0.62,   -- half width at birth, in hull half-beams
	sternGrow     = 1.5,    -- extra width fraction at the end of its life
	-- bow arms
	armLife       = 4.5,
	armWidth      = 0.42,   -- half width at birth, in hull half-beams
	armMinWidth   = 4.0,    -- elmos
	armGrow       = 2.2,
	armSpread     = 0.26,   -- outward drift as a fraction of ship speed (0.35 = true Kelvin angle)
	armMaxDrift   = 26,     -- elmo/s
	armIntensity  = 0.8,

	minSpeed      = 6,      -- elmo/s below which there is no wake
	fullSpeed     = 75,     -- elmo/s for a full strength wake
	minIntensity  = 0.04,
	minSpacing    = 8,      -- elmos between stored points
	spacingPerSpeed = 0.12, -- extra spacing per elmo/s, bounds segments per second
	maxWaterGap   = 14,     -- unit origin further than this from the water plane: no wake
	lift          = 0.6,    -- elmos above the water plane
	color         = { 0.93, 0.97, 1.0, 0.8 },

	cullDist      = 9000,   -- camera distance beyond which ships are not sampled
	ringSegments  = 16384,
	maxLive       = 768,    -- live segments (three per moving ship)
}

--------------------------------------------------------------------------------

local spGetUnitPosition    = Spring.GetUnitPosition
local spGetUnitDirection   = Spring.GetUnitDirection
local spGetUnitVelocity    = Spring.GetUnitVelocity
local spGetUnitDefID       = Spring.GetUnitDefID
local spGetUnitAllyTeam    = Spring.GetUnitAllyTeam
local spGetMyAllyTeamID    = Spring.GetMyAllyTeamID
local spGetSpectatingState = Spring.GetSpectatingState
local spGetAllUnits        = Spring.GetAllUnits
local spGetGameFrame       = Spring.GetGameFrame
local spGetFrameTimeOffset = Spring.GetFrameTimeOffset or function() return 0 end
local spGetCameraPosition  = Spring.GetCameraPosition
local spGetGroundHeight    = Spring.GetGroundHeight
local spEcho               = Spring.Echo

local sqrt, min, max, abs = math.sqrt, math.min, math.max, math.abs

local GAME_SPEED = Game.gameSpeed or 30
local FLOATS_PER_INSTANCE = 16
local RING       = cfg.ringSegments
local MAX_LIVE   = cfg.maxLive
local EXPIRED_T  = -1e9
local CULL_SQ    = cfg.cullDist * cfg.cullDist
local KIND_STERN, KIND_ARM = 0, 1

local defCache = {}   -- unitDefID -> info, or false
local ships    = {}   -- unitID -> state

local myAllyTeamID, fullView = nil, false
local now, frameOffset = 0, 0
local waterLevel = 0

local ringCursor, ringWritten = 0, 0
local ringScratch, ringBatch, ringFloats = {}, 0, 0
local liveScratch, liveCount, livePrev = {}, 0, 0

local shader, vao, vertVBO, indexVBO, instVBO
local glReady = false
local preParticles = false   -- the handler passes DrawWorldPreParticles on
local statSegments = 0

--------------------------------------------------------------------------------
-- Unitdefs
--------------------------------------------------------------------------------

local function IsShipDef(ud)
	if ud.canFly or ud.isBuilding or (ud.speed or 0) <= 0 then return false end
	local md = ud.moveDef
	if not md then return false end
	-- submarines run under water and leave no foam on the surface
	if md.isSubmarine or (md.name or ""):lower():find("^sub") then return false end
	if md.family == "ship" or md.family == "boat" then return true end
	local classes = Game.speedModClasses
	if classes and md.smClass ~= nil and md.smClass == classes.Ship then return true end
	local name = md.name and md.name:lower() or ""
	return name:find("ship", 1, true) ~= nil or name:find("boat", 1, true) ~= nil
end

local function IsHoverDef(ud)
	if ud.canFly or ud.isBuilding or (ud.speed or 0) <= 0 then return false end
	local md = ud.moveDef
	if not md then return false end
	local classes = Game.speedModClasses
	if classes and md.smClass ~= nil and md.smClass == classes.Hover then return true end
	return (md.name or ""):lower():find("^hover") ~= nil
end

local function GetDefInfo(unitDefID)
	local info = defCache[unitDefID]
	if info ~= nil then return info end
	info = false

	local ud = UnitDefs[unitDefID]
	local cp = ud and ud.customParams or {}
	local scale = tonumber(cp.wake_scale) or 1
	local hover = ud and IsHoverDef(ud)
	if ud and scale > 0 and (hover or IsShipDef(ud)) then
		local m = ud.model or {}
		local halfX = (ud.xsize or 4) * 4
		local halfZ = (ud.zsize or 4) * 4
		local bow   = tonumber(cp.wake_bow)   or ((m.maxz and m.maxz > 1) and m.maxz * 0.86 or halfZ)
		local stern = tonumber(cp.wake_stern) or ((m.minz and m.minz < -1) and -m.minz * 0.8 or halfZ)
		local beam  = tonumber(cp.wake_beam)
		if not beam then
			beam = (m.maxx and m.minx) and max(m.maxx, -m.minx) * 0.75 or halfX
			beam = min(beam, (bow + stern) * 0.3) -- outriggers and masts should not widen the wake
		end
		beam = max(beam, 4)
		info = {
			bow        = bow,
			stern      = stern,
			bowOffset  = beam * 0.12,
			sternWidth = beam * cfg.sternWidth * scale,
			armWidth   = max(beam * cfg.armWidth, cfg.armMinWidth) * scale,
			scale      = min(scale, 1.5),
			hover      = hover,
		}
	end
	defCache[unitDefID] = info
	return info
end

--------------------------------------------------------------------------------
-- GPU ring
--------------------------------------------------------------------------------

local function WriteInstance(d, n, x0, z0, nx0, nz0, x1, z1, nx1, nz1, t0, t1, i0, i1, d0, d1, width, kindSeed)
	d[n + 1],  d[n + 2],  d[n + 3],  d[n + 4]  = x0, z0, nx0, nz0
	d[n + 5],  d[n + 6],  d[n + 7],  d[n + 8]  = x1, z1, nx1, nz1
	d[n + 9],  d[n + 10], d[n + 11], d[n + 12] = t0, t1, i0, i1
	d[n + 13], d[n + 14], d[n + 15], d[n + 16] = d0, d1, width, kindSeed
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

-- stores the segment from the emitter's last point to (x, z) and makes that the last point
local function Append(e, x, z, nx, nz, inten, drift)
	if ringBatch >= RING - ringCursor then FlushRing() end -- one upload never crosses the ring end
	ringFloats = WriteInstance(ringScratch, ringFloats,
		e.px, e.pz, e.pnx, e.pnz, x, z, nx, nz, e.pt, now, e.pi, inten, e.pd, drift, e.width, e.kindSeed)
	ringBatch = ringBatch + 1
	statSegments = statSegments + 1
end

local function SetPrev(e, x, z, nx, nz, inten, drift)
	e.hasPrev = true
	e.px, e.pz, e.pnx, e.pnz, e.pt, e.pi, e.pd = x, z, nx, nz, now, inten, drift
end

local function Feed(e, x, z, nx, nz, inten, drift, spacing)
	if inten < cfg.minIntensity then
		if e.hasPrev then
			-- close the run with a segment that fades to nothing
			if e.pi > 0 then Append(e, x, z, nx, nz, 0, drift) end
			e.hasPrev = false
		end
		e.hasLive = false
		return
	end
	e.hasLive = true
	e.lx, e.lz, e.lnx, e.lnz, e.li, e.ld = x, z, nx, nz, inten, drift
	if not e.hasPrev then
		SetPrev(e, x, z, nx, nz, 0, drift) -- a run fades in from its first point
		return
	end
	local dx, dz = x - e.px, z - e.pz
	if dx * dx + dz * dz >= spacing * spacing then
		Append(e, x, z, nx, nz, inten, drift)
		SetPrev(e, x, z, nx, nz, inten, drift)
	end
end

--------------------------------------------------------------------------------
-- Ships
--------------------------------------------------------------------------------

local function NewEmitter(kind, width, seed)
	return { kind = kind, width = width, kindSeed = kind + seed * 0.9, hasPrev = false, hasLive = false,
		px = 0, pz = 0, pnx = 0, pnz = 0, pt = 0, pi = 0, pd = 0,
		lx = 0, lz = 0, lnx = 0, lnz = 0, li = 0, ld = 0 }
end

local function AddShip(unitID, unitDefID)
	if ships[unitID] then return end
	local info = GetDefInfo(unitDefID)
	if not info then return end
	local seed = (unitID * 0.61803398875) % 1.0
	ships[unitID] = {
		info  = info,
		stern = NewEmitter(KIND_STERN, info.sternWidth, seed),
		left  = NewEmitter(KIND_ARM, info.armWidth, seed),
		right = NewEmitter(KIND_ARM, info.armWidth, (seed + 0.5) % 1.0),
	}
end

local function QuietShip(s)
	s.stern.hasPrev, s.stern.hasLive = false, false
	s.left.hasPrev,  s.left.hasLive  = false, false
	s.right.hasPrev, s.right.hasLive = false, false
end

local function IsOwnSide(unitID)
	if fullView then return true end
	local at = spGetUnitAllyTeam(unitID)
	return at ~= nil and at == myAllyTeamID
end

local function SeedShips()
	-- GetAllUnits only lists what this player can see
	for _, unitID in ipairs(spGetAllUnits()) do
		local udid = spGetUnitDefID(unitID)
		if udid then AddShip(unitID, udid) end
	end
end

local function SampleShip(unitID, s, camX, camZ)
	local x, y, z = spGetUnitPosition(unitID)
	if not x then QuietShip(s) return end
	local cdx, cdz = x - camX, z - camZ
	if cdx * cdx + cdz * cdz > CULL_SQ or abs(y - waterLevel) > cfg.maxWaterGap
			or (s.info.hover and spGetGroundHeight(x, z) >= waterLevel) then -- a hover on land
		QuietShip(s)
		return
	end
	local fx, _, fz = spGetUnitDirection(unitID)
	local vx, _, vz = spGetUnitVelocity(unitID)
	if not fx or not vx then QuietShip(s) return end
	local fl = sqrt(fx * fx + fz * fz)
	if fl < 1e-4 then QuietShip(s) return end
	fx, fz = fx / fl, fz / fl
	local rx, rz = fz, -fx

	-- where the engine draws the unit this frame
	x, z = x + vx * frameOffset, z + vz * frameOffset
	local speed = (vx * fx + vz * fz) * GAME_SPEED -- forward speed, elmo/s

	local info = s.info
	local inten = (speed - cfg.minSpeed) / (cfg.fullSpeed - cfg.minSpeed)
	inten = (inten < 0 and 0) or (inten > 1 and 1) or inten
	inten = sqrt(inten) * info.scale
	local spacing = cfg.minSpacing + speed * cfg.spacingPerSpeed
	local drift = min(speed * cfg.armSpread, cfg.armMaxDrift)

	Feed(s.stern, x - fx * info.stern, z - fz * info.stern, rx, rz, inten, 0, spacing)
	local bx, bz = x + fx * info.bow, z + fz * info.bow
	local o = info.bowOffset
	local ai = inten * cfg.armIntensity
	Feed(s.left,  bx - rx * o, bz - rz * o, -rx, -rz, ai, drift, spacing)
	Feed(s.right, bx + rx * o, bz + rz * o,  rx,  rz, ai, drift, spacing)
end

local function WriteLive(d, nfl, e)
	return WriteInstance(d, nfl, e.px, e.pz, e.pnx, e.pnz, e.lx, e.lz, e.lnx, e.lnz,
		e.pt, now, e.pi, e.li, e.pd, e.ld, e.width, e.kindSeed)
end

local function SampleAll()
	local camX, _, camZ = spGetCameraPosition()
	if not camX then return end
	local d, nfl, count = liveScratch, 0, 0
	for unitID, s in pairs(ships) do
		SampleShip(unitID, s, camX, camZ)
		if count + 3 <= MAX_LIVE then
			local e = s.stern
			if e.hasLive and e.hasPrev then nfl = WriteLive(d, nfl, e); count = count + 1 end
			e = s.left
			if e.hasLive and e.hasPrev then nfl = WriteLive(d, nfl, e); count = count + 1 end
			e = s.right
			if e.hasLive and e.hasPrev then nfl = WriteLive(d, nfl, e); count = count + 1 end
		end
	end
	-- expire slots that were live last frame but not this one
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
layout (location = 1) in vec4 p0n0;    // xy: start on the water (world xz), zw: sideways unit vector
layout (location = 2) in vec4 p1n1;    // the same for the end
layout (location = 3) in vec4 times;   // x,y: birth time of start and end, z,w: intensity
layout (location = 4) in vec4 misc;    // x,y: outward drift (elmo/s), z: half width, w: kind + seed

uniform float gameTime;
uniform vec4 lifeGrow;   // stern life, stern grow, arm life, arm grow
uniform float waterY;

//__ENGINEUNIFORMBUFFERDEFS__

out DataVS {
	vec2 world;      // where the foam lies now
	vec2 origin;     // where it was laid, for a pattern that travels with it
	float across;
	float life;
	float intensity;
	float kind;
	float seed;
	float fog;
} vs;

void main() {
	float kind = floor(misc.w + 0.001);
	float lifetime = (kind < 0.5) ? lifeGrow.x : lifeGrow.z;
	float grow     = (kind < 0.5) ? lifeGrow.y : lifeGrow.w;

	if (gameTime - times.y >= lifetime || max(times.z, times.w) <= 0.0) {
		gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
		gl_ClipDistance[0] = 1.0;
		vs.world = vec2(0.0); vs.origin = vec2(0.0); vs.across = 0.0; vs.life = 1.0;
		vs.intensity = 0.0; vs.kind = 0.0; vs.seed = 0.0; vs.fog = 0.0;
		return;
	}

	float age  = max(gameTime - mix(times.x, times.y, uv.x), 0.0);
	float life = clamp(age / lifetime, 0.0, 1.0);

	vec2 centre = mix(p0n0.xy, p1n1.xy, uv.x);
	vec2 n = mix(p0n0.zw, p1n1.zw, uv.x);
	float nl = length(n);
	n = (nl > 1e-4) ? n / nl : vec2(1.0, 0.0);

	float drift = mix(misc.x, misc.y, uv.x);
	float halfW = misc.z * (1.0 + grow * pow(life, 0.8));
	// a bow arm starts thin at the hull and fills out in its first moments
	if (kind > 0.5) halfW *= mix(0.45, 1.0, smoothstep(0.0, 0.12, life));

	vec2 xz = centre + n * (drift * age + uv.y * halfW);
	vec3 pos = vec3(xz.x, waterY, xz.y);

	vs.world     = xz;
	vs.origin    = centre + n * (uv.y * misc.z);
	vs.across    = uv.y;
	vs.life      = life;
	vs.intensity = mix(times.z, times.w, uv.x);
	vs.kind      = kind;
	vs.seed      = fract(misc.w) / 0.9;
	float dist   = length(cameraViewInv[3].xyz - pos);
	vs.fog       = clamp((fogParams.y - dist) / (fogParams.y - fogParams.x), 0.0, 1.0);

	gl_Position = cameraViewProj * vec4(pos, 1.0);
	// The engine has its above-water clip plane switched on here. Left unwritten, the clip distance is
	// undefined, and on some drivers the foam then shows only on the upper half of the screen.
	gl_ClipDistance[0] = 1.0;
}
]]

local fsSrc = [[
#version 420
#extension GL_ARB_uniform_buffer_object : require
#extension GL_ARB_shading_language_420pack : require
#line 20000

uniform vec4 foamColor;
uniform vec3 light;
uniform float gameTime;

//__ENGINEUNIFORMBUFFERDEFS__

in DataVS {
	vec2 world;
	vec2 origin;
	float across;
	float life;
	float intensity;
	float kind;
	float seed;
	float fog;
} vs;

out vec4 fragColor;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5, s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return s / 0.9375;
}

void main() {
	float av = abs(vs.across);
	float fade = 1.0 - vs.life;

	// the pattern is laid with the foam and carried by it; a slow churn keeps it alive
	vec2 p = mix(vs.origin, vs.world, 0.5) + vs.seed * 37.0;
	float t = gameTime * 0.35;

	float density, noise, milk;
	if (vs.kind < 0.5) {
		// stern: a churned core that breaks up quickly, between two edge lines that last longer
		float core = smoothstep(1.0, 0.2, av);
		float edge = smoothstep(0.45, 0.78, av) * smoothstep(1.0, 0.86, av);
		density = vs.intensity * (1.1 * core * pow(fade, 2.0) + 0.6 * edge * pow(fade, 1.2));
		noise = fbm(p * 0.12 + vec2(t, -t * 0.7)) * 0.6 + fbm(p * 0.36 - vec2(t * 1.3, t)) * 0.4;
		milk = 0.42 * core * pow(fade, 1.2) * vs.intensity;
	} else {
		// bow arm: a crest with a sharp outer edge and a soft wash behind it
		float profile = smoothstep(1.0, 0.72, vs.across) * smoothstep(-1.0, 0.45, vs.across);
		density = 1.15 * vs.intensity * profile * pow(fade, 1.4);
		noise = fbm(p * 0.19 + vec2(-t, t * 0.8)) * 0.6 + fbm(p * 0.5 + vec2(t, t * 1.1)) * 0.4;
		milk = 0.16 * density;
	}
	density = clamp(density, 0.0, 1.0);

	// foam: noise cut at a level that rises as the foam thins, so it breaks into patches and then flecks
	noise += (vnoise(p * 1.1 + vec2(t * 2.0, -t)) - 0.5) * 0.14; // fine grain, so patches have ragged edges
	noise = clamp((noise - 0.24) / 0.52, 0.0, 1.0);
	float cut = mix(1.0, 0.04, pow(density, 0.85));
	float foam = smoothstep(cut, cut + 0.42, noise) * smoothstep(0.0, 0.12, density);
	// aerated water under and around the foam
	float a = clamp(foam * 0.85 + milk, 0.0, 1.0) * foamColor.a;
	if (a < 0.004) discard;

	vec3 washColor = foamColor.rgb * vec3(0.62, 0.86, 0.90);
	vec3 rgb = mix(washColor, foamColor.rgb, clamp(foam * 1.2, 0.0, 1.0)) * light;
	rgb = mix(fogColor.rgb, rgb, vs.fog);
	fragColor = vec4(rgb, a * vs.fog);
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
		spEcho("[ShipWakes] LuaShader.lua not found, widget disabled")
		return false
	end
	local defs = LuaShader.GetEngineUniformBufferDefs()
	shader = LuaShader({
		vertex   = (vsSrc:gsub("//__ENGINEUNIFORMBUFFERDEFS__", defs)),
		fragment = (fsSrc:gsub("//__ENGINEUNIFORMBUFFERDEFS__", defs)),
		uniformFloat = {
			gameTime  = 0,
			waterY    = 0,
			lifeGrow  = { cfg.sternLife, cfg.sternGrow, cfg.armLife, cfg.armGrow },
			foamColor = cfg.color,
			light     = { 1, 1, 1 },
		},
	}, "ShipWakesGL4")
	if not shader:Initialize() then
		spEcho("[ShipWakes] shader failed to compile, widget disabled")
		return false
	end

	vertVBO = gl.GetVBO(GL.ARRAY_BUFFER, false)
	vertVBO:Define(4, { { id = 0, name = "uv", size = 2 } })
	vertVBO:Upload({ 0, -1,  1, -1,  1, 1,  0, 1 })

	indexVBO = gl.GetVBO(GL.ELEMENT_ARRAY_BUFFER, false)
	indexVBO:Define(6)
	indexVBO:Upload({ 0, 1, 2,  0, 2, 3 })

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

local function Light()
	-- foam is white, so it takes the colour of the light: dark at night, warm at dusk
	local ar, ag, ab = gl.GetSun("ambient")
	local dr, dg, db = gl.GetSun("diffuse")
	if not ar or not dr then return 1, 1, 1 end
	local r, g, b = ar * 0.9 + dr * 0.65, ag * 0.9 + dg * 0.65, ab * 0.9 + db * 0.65
	-- foam scatters the whole sky, so it takes only part of the sun's tint
	local lum = r * 0.3 + g * 0.59 + b * 0.11
	local k = 0.4
	return min(lum + (r - lum) * k, 1), min(lum + (g - lum) * k, 1), min(lum + (b - lum) * k, 1)
end

local function Draw()
	local ringUsed = min(ringWritten, RING)
	if liveCount == 0 and ringUsed == 0 then return end

	gl.Blending(GL.SRC_ALPHA, GL.ONE_MINUS_SRC_ALPHA)
	gl.DepthTest(true)
	gl.DepthMask(false)
	gl.Culling(false)
	shader:Activate()
	shader:SetUniformFloat("gameTime", now)
	shader:SetUniformFloat("waterY", waterLevel + cfg.lift)
	shader:SetUniformFloat("light", Light())
	vao:DrawElements(GL.TRIANGLES, 6, 0, MAX_LIVE + ringUsed, 0)
	shader:Deactivate()
	gl.DepthMask(true)
	gl.DepthTest(false)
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
		spEcho("[ShipWakes] GL4 VBO/VAO support missing, widget disabled")
		widgetHandler:RemoveWidget(self)
		return
	end
	if Game.waterVoid or (Spring.GetGroundExtremes() or 0) >= 0 then
		-- void water, or a map with no water at all
		widgetHandler:RemoveWidget(self)
		return
	end
	RefreshViewState()
	SeedShips()
end

function widget:Shutdown()
	ShutdownGL()
end

function widget:PlayerChanged()
	RefreshViewState()
	for unitID in pairs(ships) do
		if not IsOwnSide(unitID) then ships[unitID] = nil end
	end
	SeedShips()
end

function widget:UnitCreated(unitID, unitDefID)
	if IsOwnSide(unitID) then AddShip(unitID, unitDefID) end
end

function widget:UnitEnteredLos(unitID, unitTeam, allyTeam, unitDefID)
	AddShip(unitID, unitDefID or spGetUnitDefID(unitID))
end

function widget:UnitLeftLos(unitID)
	if not IsOwnSide(unitID) then ships[unitID] = nil end
end

function widget:UnitDestroyed(unitID)
	ships[unitID] = nil
end

function widget:UnitTaken(unitID)
	ships[unitID] = nil
end

function widget:UnitGiven(unitID, unitDefID)
	ships[unitID] = nil
	if IsOwnSide(unitID) then AddShip(unitID, unitDefID) end
end

function widget:Update()
	if not glReady then return end
	frameOffset = spGetFrameTimeOffset() or 0
	local t = (spGetGameFrame() + frameOffset) / GAME_SPEED
	if t < now then return end -- the offset can step back a hair when a sim frame lands late
	now = t
	waterLevel = Spring.GetWaterPlaneLevel and Spring.GetWaterPlaneLevel() or 0
	SampleAll()
	FlushRing()
end

function widget:DrawWorldPreUnit()
	if glReady then return end
	if not InitGL() then
		widgetHandler:RemoveWidget(self)
		return
	end
	glReady = true
end

-- After the water and before particles, so spray, smoke and explosions stay on top of the foam.
function widget:DrawWorldPreParticles(drawAboveWater, drawBelowWater, drawReflection, drawRefraction)
	preParticles = true
	if glReady and drawAboveWater and not drawReflection and not drawRefraction then
		Draw()
		-- The engine sets this state just before this call and draws its own particles straight after it,
		-- without setting it again (ProjectileDrawer::DrawAlpha). Left as Draw() leaves it, lasers, beams
		-- and nano spray vanish: they are additive, with alpha near zero, and need the GL.ONE blend.
		gl.Blending(GL.ONE, GL.ONE_MINUS_SRC_ALPHA)
		gl.DepthTest(true)
		gl.DepthMask(false)
	end
end

-- Only used under a widget handler that does not pass DrawWorldPreParticles on.
function widget:DrawWorld()
	if glReady and not preParticles then
		Draw()
	end
end

function widget:TextCommand(command)
	if command == "shipwakes_debug" then
		local n = 0
		for _ in pairs(ships) do n = n + 1 end
		spEcho(string.format("[ShipWakes] ships=%d live=%d ring=%d/%d segments=%d preParticles=%s water=%.1f",
			n, liveCount, min(ringWritten, RING), RING, statSegments, tostring(preParticles), waterLevel))
		return true
	end
end
