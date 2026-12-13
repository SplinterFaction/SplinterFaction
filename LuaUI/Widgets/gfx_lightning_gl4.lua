--------------------------------------------------------------------------------
-- Lightning GL4
--
-- Draws every LightningCannon bolt. The engine bolt (ten fixed points wiggled
-- along a textured line for beamTTL frames) is hidden in alldefs_post.lua by
-- setting thickness to 0; this widget replaces it with instanced ribbons whose
-- shape is computed in the vertex shader:
--
--   * a jagged path from muzzle to hit point, displaced on two axes so it
--     reads from the steep gameplay camera as well as from the side
--   * re-strikes: over its life the bolt snaps to a new path several times,
--     each one flashing and decaying (this is what the old burst was faking)
--   * forks that peel off the main path and die in mid-air
--   * chain arcs that hop from the hit point to nearby enemies of the shooter.
--     These are visual only and do no damage.
--   * a beam light along the bolt and a small flash at each chain target,
--     through WG.lightsgl4 when the deferred lights widget is running
--
-- Data flow:
--   LuaRules/Gadgets/gfx_explosion_lights.lua  gadget:Explosion -> "lightning_bolt"
--     -> Script.LuaUI.GadgetLightningBolt(sx,sy,sz, ex,ey,ez, weaponDefID,
--          ownerID, ownerAllyTeam, vx,vy,vz, hideStart)
--
-- Per-weapon look. Defaults scale with damage; any of these weapon
-- customparams overrides its default:
--   bolt_color       = "r g b"   tint (default: the weapon's rgbColor)
--   bolt_width       = number    core thickness (default: the authored thickness)
--   bolt_life        = frames    how long the bolt lingers
--   bolt_strikes     = count     re-strikes over that life
--   bolt_jitter      = number    multiplier on how far the path wanders (1 = default)
--   bolt_forks       = count     mid-air forks per bolt
--   bolt_chain       = count     chain hops from the hit point (0 = none)
--   bolt_chain_range = elmos     maximum length of one hop
--
-- Global knobs are in the `tuning` table below.
--------------------------------------------------------------------------------

local widget = widget ---@type Widget

function widget:GetInfo()
	return {
		name    = "Lightning GL4",
		desc    = "Instanced lightning bolts with re-strikes, forks and chain arcs",
		author  = "SplinterFaction",
		date    = "2026-12-03",
		license = "GNU GPL v2",
		layer   = -1,
		enabled = true,
	}
end

--------------------------------------------------------------------------------
-- Tuning
--------------------------------------------------------------------------------

local tuning = {
	powerDamage      = 3000, -- damage at which the "power" factor reaches 1 (sqrt curve)

	widthBase        = 2.2,  -- ribbon half-width = bolt_width * (widthBase + widthPerPower * power)
	widthPerPower    = 4.5,
	lifeBase         = 18,    -- frames
	lifePerPower     = 18,
	framesPerStrike  = 6,    -- default strikes = life / framesPerStrike
	forksBase        = 1,
	forksPerPower    = 2,
	chainBase        = 1,
	chainPerPower    = 2,
	chainRangeBase   = 140,  -- elmos
	chainRangePerPower = 160,

	jitterPerLength  = 0.06,  -- path wander as a fraction of bolt length...
	jitterMin        = 8,     -- ...clamped to this range (elmos)
	jitterMaxBase    = 24,
	jitterMaxPerPower = 40,

	forkWidth        = 0.5,   -- relative to the main bolt
	forkBrightness   = 0.7,
	chainWidth       = 0.65,
	chainBrightness  = 0.85,
	chainLife        = 0.6,   -- relative to the main bolt's life
	chainHopDelay    = 2,     -- frames between successive hops
	chainHitSlack    = 15,    -- elmos added to a unit's radius when deciding it was the unit hit

	hiddenStartFade  = 260,   -- elmos of bolt shown when the shooter is out of sight

	lightRadiusBase  = 45,
	lightRadiusPerPower = 70,
	lightAlphaBase   = 0.25,
	lightAlphaPerPower = 0.35,
	chainLightRadius = 60,

	maxBolts         = 2048,  -- hard cap on live instances (main + forks + chains)
}

local SEGMENTS = 64 -- ribbon segments per bolt

--------------------------------------------------------------------------------
-- Locals
--------------------------------------------------------------------------------

local spEcho               = Spring.Echo
local spGetGameFrame       = Spring.GetGameFrame
local spGetSpectatingState = Spring.GetSpectatingState
local spGetUnitsInSphere   = Spring.GetUnitsInSphere
local spGetUnitAllyTeam    = Spring.GetUnitAllyTeam
local spGetUnitPosition    = Spring.GetUnitPosition
local spGetUnitVelocity    = Spring.GetUnitVelocity
local spGetUnitRadius      = Spring.GetUnitRadius
local spGetUnitIsCloaked   = Spring.GetUnitIsCloaked
local spGetUnitIsDead      = Spring.GetUnitIsDead
local spIsUnitInLos        = Spring.IsUnitInLos

local mathSqrt   = math.sqrt
local mathFloor  = math.floor
local mathMin    = math.min
local mathMax    = math.max
local mathRandom = math.random

local glBlending  = gl.Blending
local glCulling   = gl.Culling
local glDepthMask = gl.DepthMask
local glDepthTest = gl.DepthTest

local LuaShader, InstanceVBOTable
local pushElementInstance, popElementInstance, drawInstanceVBO

local boltVBO        -- instance table
local ribbonVBO      -- shared ribbon vertices
local boltShader
local reflectionPassLocation = -1
local lastReflectionPass = false
local glReady = false
local glFailed = false

local gameFrame = 0
local myAllyTeamID = Spring.GetLocalAllyTeamID and Spring.GetLocalAllyTeamID() or Spring.GetMyAllyTeamID()
local fullview = select(2, spGetSpectatingState()) and true or false

--------------------------------------------------------------------------------
-- Per-weapon bolt definitions
--------------------------------------------------------------------------------

local boltDefs = {} -- weaponDefID -> def, or false when the weapon has none

local function round(x) return mathFloor(x + 0.5) end

local function parseColor(str)
	if type(str) ~= "string" then return nil end
	local r, g, b = str:match("^%s*([%d%.]+)[%s,]+([%d%.]+)[%s,]+([%d%.]+)")
	r, g, b = tonumber(r), tonumber(g), tonumber(b)
	if r and g and b then return r, g, b end
	return nil
end

local function BuildBoltDef(weaponDefID)
	local wd = WeaponDefs[weaponDefID]
	if not wd or wd.type ~= "LightningCannon" then
		boltDefs[weaponDefID] = false
		return false
	end
	local cp = wd.customParams or {}
	local t = tuning

	local damage = (wd.damages and wd.damages[0]) or 0
	local power = mathMin(1, mathSqrt(mathMax(0, damage) / t.powerDamage))

	local r, g, b = parseColor(cp.bolt_color)
	if not r then
		local v = wd.visuals
		r, g, b = (v and v.colorR) or 0.5, (v and v.colorG) or 0.7, (v and v.colorB) or 1
	end

	local life = mathMax(3, tonumber(cp.bolt_life) or round(t.lifeBase + t.lifePerPower * power))
	local def = {
		power      = power,
		r = r, g = g, b = b,
		width      = (tonumber(cp.bolt_width) or 1.5) * (t.widthBase + t.widthPerPower * power),
		life       = life,
		strikes    = mathMax(1, tonumber(cp.bolt_strikes) or round(life / t.framesPerStrike)),
		jitter     = tonumber(cp.bolt_jitter) or 1,
		jitterMax  = t.jitterMaxBase + t.jitterMaxPerPower * power,
		forks      = mathMax(0, tonumber(cp.bolt_forks) or round(t.forksBase + t.forksPerPower * power)),
		chain      = mathMax(0, tonumber(cp.bolt_chain) or round(t.chainBase + t.chainPerPower * power)),
		chainRange = tonumber(cp.bolt_chain_range) or (t.chainRangeBase + t.chainRangePerPower * power),
		lightRadius = t.lightRadiusBase + t.lightRadiusPerPower * power,
		lightAlpha  = t.lightAlphaBase + t.lightAlphaPerPower * power,
	}
	boltDefs[weaponDefID] = def
	return def
end

--------------------------------------------------------------------------------
-- Shaders
--------------------------------------------------------------------------------

local vsSrc = [[#version 420
#extension GL_ARB_uniform_buffer_object : require
#extension GL_ARB_shading_language_420pack: require
#line 10000
uniform int reflectionPass = 0;

layout (location = 0) in vec2 tside;        // x: 0..1 along the bolt, y: -1/+1 across it

layout (location = 1) in vec4 startBirth;   // muzzle xyz, birth frame
layout (location = 2) in vec4 endLife;      // hit point xyz, lifetime in frames
layout (location = 3) in vec4 colorWidth;   // tint rgb, ribbon half-width in elmos
layout (location = 4) in vec4 boltParams;   // seed, jitter amplitude (elmos), strike count, hidden-start fade distance (0 = off)
layout (location = 5) in vec4 startVel;     // muzzle velocity (elmos/frame) xyz, brightness
layout (location = 6) in vec4 endVel;       // hit point velocity xyz, unused
layout (location = 7) in vec4 forkParams;   // branch point t0 (< 0 = main bolt), length as a fraction of the parent, fork seed, sideways spread (elmos)

//__DEFINES__
//__ENGINEUNIFORMBUFFERDEFS__

out DataVS {
	vec4 boltColor;   // rgb tint, a = intensity
	vec2 sideT;       // across (-1..1), along (0..1)
};

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

// Piecewise-linear value noise: straight runs between random kinks, which is
// what makes the path read as a bolt and not as a wobbling rope.
float kink(float x, float seed) {
	float i = floor(x);
	float a = hash11(i + seed * 17.13);
	float b = hash11(i + 1.0 + seed * 17.13);
	return mix(a, b, fract(x)) * 2.0 - 1.0;
}

// a long sweep, the main kinks and a fine crackle on top
float jag(float x, float seed) {
	return 0.50 * kink(x * 0.3 + 5.0, seed + 1.7)
	     + 0.36 * kink(x, seed)
	     + 0.20 * kink(x * 2.6 + 11.0, seed + 3.1);
}

// per-instance values shared by every evaluation of the path
vec3 S, E, axisA, axisB, boltDir;
float boltLen, kinks, seed, amp;

vec3 mainPath(float t) {
	float env = smoothstep(0.0, 0.06, t) * smoothstep(0.0, 0.10, 1.0 - t); // pinned at both ends
	vec2 d = vec2(jag(t * kinks, seed), jag(t * kinks + 31.7, seed + 5.3));
	return mix(S, E, t) + (axisA * d.x + axisB * d.y) * (amp * env);
}

float forkT0, forkLen, forkSeed, forkSpread;
vec3 forkDir;

vec3 forkPath(float u) {
	float tp = min(forkT0 + u * forkLen, 1.0);
	vec2 d = vec2(jag(u * 6.0, forkSeed + 2.0), jag(u * 6.0 + 9.0, forkSeed + 4.0));
	return mainPath(tp) + forkDir * (forkSpread * u) + (axisA * d.x + axisB * d.y) * (amp * 0.5 * u);
}

#line 10100
void main()
{
	float age  = (timeInfo.x + timeInfo.w) - startBirth.w;
	float life = max(endLife.w, 1.0);

	if (age < 0.0 || age >= life) { // not struck yet (delayed chain hop) or spent
		gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
		boltColor = vec4(0.0);
		sideT = vec2(0.0);
		return;
	}

	// re-strikes: a new path per strike, each one flashing and then decaying
	float strikes = max(boltParams.z, 1.0);
	float strikePos = age / life * strikes;
	float strikeIdx = floor(strikePos);
	float flash = exp(-fract(strikePos) * 3.0);
	float remaining = 1.0 - age / life;
	float intensity = flash * (0.25 + 0.75 * pow(remaining, 1.2)) * startVel.w;

	S = startBirth.xyz + startVel.xyz * age;
	E = endLife.xyz + endVel.xyz * age;
	vec3 d = E - S;
	boltLen = max(length(d), 1.0);
	boltDir = d / boltLen;
	vec3 up = (abs(boltDir.y) > 0.95) ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	axisA = normalize(cross(boltDir, up));
	axisB = cross(boltDir, axisA);

	seed  = boltParams.x + strikeIdx * 7.31;
	amp   = boltParams.y;
	kinks = clamp(boltLen / 45.0, 6.0, 20.0);

	float t = tside.x;
	float halfWidth = colorWidth.w * (0.55 + 0.45 * flash);
	float parentT = t;
	vec3 P, tangent;

	if (forkParams.x < 0.0) {
		P = mainPath(t);
		tangent = mainPath(min(t + 0.01, 1.0)) - mainPath(max(t - 0.01, 0.0));
	} else {
		forkSeed = forkParams.z + strikeIdx * 3.7;
		forkT0 = 0.15 + 0.65 * fract(forkParams.x + strikeIdx * 0.371); // each strike forks somewhere else
		forkLen = forkParams.y;
		forkSpread = forkParams.w;
		vec3 fd = axisA * (hash11(forkSeed) * 2.0 - 1.0) + axisB * (hash11(forkSeed + 1.7) * 2.0 - 1.0);
		float fdLen = length(fd);
		forkDir = (fdLen > 1e-3) ? fd / fdLen : axisA;

		P = forkPath(t);
		tangent = forkPath(min(t + 0.02, 1.0)) - forkPath(max(t - 0.02, 0.0));
		parentT = min(forkT0 + t * forkLen, 1.0);
		intensity *= pow(1.0 - t, 1.5);  // forks die out toward their tip
		halfWidth *= 1.0 - 0.6 * t;
	}

	// shooter out of sight: only the last stretch before the hit point is shown
	if (boltParams.w > 0.0) {
		intensity *= clamp(1.0 - (1.0 - parentT) * boltLen / boltParams.w, 0.0, 1.0);
	}

	vec3 camPos = cameraViewInv[3].xyz;
	vec3 toCam = camPos - P;
	float camDist = length(toCam);
	halfWidth = max(halfWidth, camDist * 0.003); // keep a few pixels wide when zoomed out

	vec3 widthAxis = cross(toCam, tangent);
	float wl = length(widthAxis);
	widthAxis = (wl > 1e-5) ? widthAxis / wl : axisA;

	vec3 worldPos = P + widthAxis * (halfWidth * tside.y);

	if (reflectionPass > 0 && worldPos.y < 0.0) intensity = 0.0; // nothing underwater in the reflection

	mat4 VP = (reflectionPass == 0) ? cameraViewProj : reflectionViewProj;
	gl_Position = VP * vec4(worldPos, 1.0);
	if (intensity <= 0.001) gl_Position = vec4(2.0, 2.0, 2.0, 1.0);

	boltColor = vec4(colorWidth.rgb, intensity);
	sideT = vec2(tside.y, t);
}
]]

local fsSrc = [[#version 420
#extension GL_ARB_uniform_buffer_object : require
#extension GL_ARB_shading_language_420pack: require
#line 20000

//__DEFINES__
//__ENGINEUNIFORMBUFFERDEFS__

in DataVS {
	vec4 boltColor;
	vec2 sideT;
};

out vec4 fragColor;

void main(void)
{
	float v = abs(sideT.x);
	float v2 = v * v;
	float core = exp(-v2 * 30.0);              // white-hot center
	float glow = exp(-v2 * 5.0) * (1.0 - v2);  // tinted halo, zero at the ribbon edge

	vec3 c = boltColor.rgb * (glow * 0.9 + core * 0.8) + vec3(core * core);
	fragColor = vec4(c * boltColor.a, 1.0);    // drawn additively
}
]]

local shaderSourceCache = {
	vsSrc = vsSrc,
	fsSrc = fsSrc,
	shaderName = "Lightning GL4",
	uniformInt = {},
	uniformFloat = {},
	shaderConfig = {},
	forceupdate = true,
}

--------------------------------------------------------------------------------
-- GL setup (lazy: GL calls are only legal inside draw call-ins)
--------------------------------------------------------------------------------

local function InitGL4()
	boltShader = LuaShader.CheckShaderUpdates(shaderSourceCache)
	if not boltShader then
		spEcho("[LightningGL4] failed to compile the bolt shader")
		return false
	end
	reflectionPassLocation = gl.GetUniformLocation(boltShader.shaderObj, "reflectionPass")
	lastReflectionPass = false

	-- one triangle strip: (t, -1), (t, +1) for t = 0 .. 1
	local verts = {}
	for i = 0, SEGMENTS do
		local t = i / SEGMENTS
		verts[#verts + 1] = t
		verts[#verts + 1] = -1
		verts[#verts + 1] = t
		verts[#verts + 1] = 1
	end
	ribbonVBO = gl.GetVBO(GL.ARRAY_BUFFER, false)
	if not ribbonVBO then
		spEcho("[LightningGL4] failed to create the ribbon VBO")
		return false
	end
	ribbonVBO:Define((SEGMENTS + 1) * 2, { { id = 0, name = "tside", size = 2 } })
	ribbonVBO:Upload(verts)

	local layout = {
		{ id = 1, name = "startBirth", size = 4 },
		{ id = 2, name = "endLife",    size = 4 },
		{ id = 3, name = "colorWidth", size = 4 },
		{ id = 4, name = "boltParams", size = 4 },
		{ id = 5, name = "startVel",   size = 4 },
		{ id = 6, name = "endVel",     size = 4 },
		{ id = 7, name = "forkParams", size = 4 },
	}
	boltVBO = InstanceVBOTable.makeInstanceVBOTable(layout, 128, "lightningBoltVBO")
	if not boltVBO then
		spEcho("[LightningGL4] failed to create the bolt instance VBO")
		return false
	end
	boltVBO.numVertices = (SEGMENTS + 1) * 2
	boltVBO.vertexVBO = ribbonVBO
	boltVBO.VAO = InstanceVBOTable.makeVAOandAttach(ribbonVBO, boltVBO.instanceVBO)
	boltVBO.primitiveType = GL.TRIANGLE_STRIP
	return true
end

--------------------------------------------------------------------------------
-- Bolt bookkeeping
--------------------------------------------------------------------------------

-- Bolts are queued as plain Lua records and pushed to the VBO from the draw
-- call-in, so nothing here touches GL outside a draw.
local pending = {}      -- array of instance arrays waiting for upload
local pendingDeath = {} -- matching expiry frames
local pendingCount = 0

local liveKeys = {}     -- parallel arrays of uploaded instances
local liveDeath = {}
local liveCount = 0
local nextKey = 0

local recordPool = {}
local recordPoolCount = 0

local function NewRecord()
	if recordPoolCount > 0 then
		local rec = recordPool[recordPoolCount]
		recordPool[recordPoolCount] = nil
		recordPoolCount = recordPoolCount - 1
		return rec
	end
	return {}
end

-- Queue one ribbon. forkT0 < 0 marks a main bolt or chain arc.
local function QueueRibbon(sx, sy, sz, ex, ey, ez, birth, life, r, g, b, width, seed, amp, strikes, fadeDist,
                           svx, svy, svz, brightness, evx, evy, evz, forkT0, forkLen, forkSeed, forkSpread)
	if liveCount + pendingCount >= tuning.maxBolts then return false end
	local rec = NewRecord()
	rec[1], rec[2], rec[3], rec[4] = sx, sy, sz, birth
	rec[5], rec[6], rec[7], rec[8] = ex, ey, ez, life
	rec[9], rec[10], rec[11], rec[12] = r, g, b, width
	rec[13], rec[14], rec[15], rec[16] = seed, amp, strikes, fadeDist
	rec[17], rec[18], rec[19], rec[20] = svx, svy, svz, brightness
	rec[21], rec[22], rec[23], rec[24] = evx, evy, evz, 0
	rec[25], rec[26], rec[27], rec[28] = forkT0, forkLen, forkSeed, forkSpread
	pendingCount = pendingCount + 1
	pending[pendingCount] = rec
	pendingDeath[pendingCount] = birth + life
	return true
end

local function FlushPending()
	if pendingCount == 0 then return end
	for i = 1, pendingCount do
		local rec = pending[i]
		if pendingDeath[i] > gameFrame then
			nextKey = nextKey + 1
			pushElementInstance(boltVBO, rec, nextKey, true, true)
			liveCount = liveCount + 1
			liveKeys[liveCount] = nextKey
			liveDeath[liveCount] = pendingDeath[i]
		end
		recordPoolCount = recordPoolCount + 1
		recordPool[recordPoolCount] = rec
		pending[i] = nil
	end
	pendingCount = 0
	InstanceVBOTable.uploadAllElements(boltVBO)
end

local function ExpireBolts()
	if liveCount == 0 then return end
	local i = 1
	local removed = false
	while i <= liveCount do
		if liveDeath[i] <= gameFrame then
			if boltVBO.instanceIDtoIndex[liveKeys[i]] then
				popElementInstance(boltVBO, liveKeys[i], true)
				removed = true
			end
			liveKeys[i] = liveKeys[liveCount]
			liveDeath[i] = liveDeath[liveCount]
			liveKeys[liveCount] = nil
			liveDeath[liveCount] = nil
			liveCount = liveCount - 1
		else
			i = i + 1
		end
	end
	if removed then InstanceVBOTable.uploadAllElements(boltVBO) end
end

--------------------------------------------------------------------------------
-- Chain arcs
--------------------------------------------------------------------------------

local chainCandidates = {} -- reused: flat array of {unitID, x, y, z} quads
local chainResult = {}     -- reused: array of hop tables

-- Picks up to `hops` enemies of the shooter to arc to, starting at the hit
-- point and always jumping to the nearest unvisited one within `range`.
-- Only units this player can see are considered, so an arc never points at
-- something hidden. Returns the hop count and the velocity of the unit that
-- was hit (zeros when the bolt hit ground or a shield).
local function FindChain(ex, ey, ez, ownerID, ownerAllyTeam, hops, range)
	local hitVx, hitVy, hitVz = 0, 0, 0
	local hitUnit, hitDistSq
	local n = 0

	local units = spGetUnitsInSphere(ex, ey, ez, range * mathMax(1, mathMin(hops, 2)))
	if units then
		for i = 1, #units do
			local unitID = units[i]
			if unitID ~= ownerID and not spGetUnitIsDead(unitID) then
				local ally = spGetUnitAllyTeam(unitID)
				if ally and ally ~= ownerAllyTeam and not spGetUnitIsCloaked(unitID)
					and (fullview or ally == myAllyTeamID or spIsUnitInLos(unitID, myAllyTeamID)) then
					local _, _, _, mx, my, mz = spGetUnitPosition(unitID, true)
					if mx then
						local dx, dy, dz = mx - ex, my - ey, mz - ez
						local distSq = dx * dx + dy * dy + dz * dz
						local hitRadius = (spGetUnitRadius(unitID) or 20) + tuning.chainHitSlack
						if distSq <= hitRadius * hitRadius and (not hitUnit or distSq < hitDistSq) then
							hitUnit, hitDistSq = unitID, distSq
						end
						chainCandidates[n + 1] = unitID
						chainCandidates[n + 2] = mx
						chainCandidates[n + 3] = my
						chainCandidates[n + 4] = mz
						n = n + 4
					end
				end
			end
		end
	end

	if hitUnit then
		local vx, vy, vz = spGetUnitVelocity(hitUnit)
		if vx then hitVx, hitVy, hitVz = vx, vy, vz end
	end

	local count = 0
	local cx, cy, cz = ex, ey, ez
	local rangeSq = range * range
	while count < hops do
		local best, bestDistSq
		for i = 1, n, 4 do
			local unitID = chainCandidates[i]
			if unitID and unitID ~= hitUnit then
				local dx, dy, dz = chainCandidates[i + 1] - cx, chainCandidates[i + 2] - cy, chainCandidates[i + 3] - cz
				local distSq = dx * dx + dy * dy + dz * dz
				if distSq <= rangeSq and (not best or distSq < bestDistSq) then
					best, bestDistSq = i, distSq
				end
			end
		end
		if not best then break end
		count = count + 1
		local hop = chainResult[count]
		if not hop then
			hop = {}
			chainResult[count] = hop
		end
		local unitID = chainCandidates[best]
		hop.unitID = unitID
		hop.x, hop.y, hop.z = chainCandidates[best + 1], chainCandidates[best + 2], chainCandidates[best + 3]
		local vx, vy, vz = spGetUnitVelocity(unitID)
		hop.vx, hop.vy, hop.vz = vx or 0, vy or 0, vz or 0
		cx, cy, cz = hop.x, hop.y, hop.z
		chainCandidates[best] = false -- visited
	end

	for i = 1, n do chainCandidates[i] = nil end
	return count, hitVx, hitVy, hitVz
end

--------------------------------------------------------------------------------
-- Spawning
--------------------------------------------------------------------------------

local function JitterFor(def, length)
	local t = tuning
	return def.jitter * mathMax(t.jitterMin, mathMin(def.jitterMax, length * t.jitterPerLength))
end

local function SpawnBolt(sx, sy, sz, ex, ey, ez, weaponDefID, ownerID, ownerAllyTeam, vx, vy, vz, hideStart)
	local def = boltDefs[weaponDefID]
	if def == nil then def = BuildBoltDef(weaponDefID) end
	if not def then return end

	local t = tuning
	local frame = spGetGameFrame()
	gameFrame = frame
	local dx, dy, dz = ex - sx, ey - sy, ez - sz
	local length = mathSqrt(dx * dx + dy * dy + dz * dz)
	if length < 1 then return end

	local fadeDist = hideStart and t.hiddenStartFade or 0
	local seed = mathRandom() * 900
	local amp = JitterFor(def, length)

	-- chain search first: it also tells us how the struck unit is moving
	local hops, hitVx, hitVy, hitVz = 0, 0, 0, 0
	if spGetUnitsInSphere then
		hops, hitVx, hitVy, hitVz = FindChain(ex, ey, ez, ownerID, ownerAllyTeam, def.chain, def.chainRange)
	end

	-- main bolt
	if not QueueRibbon(sx, sy, sz, ex, ey, ez, frame, def.life, def.r, def.g, def.b, def.width, seed, amp,
		def.strikes, fadeDist, vx or 0, vy or 0, vz or 0, 1, hitVx, hitVy, hitVz, -1, 0, 0, 0) then
		return
	end

	-- forks: same path as the main bolt (same seed), each with its own branch
	for i = 1, def.forks do
		local forkWorldLen = mathMin(length * 0.3, 80 + mathRandom() * 140)
		QueueRibbon(sx, sy, sz, ex, ey, ez, frame, def.life, def.r, def.g, def.b, def.width * t.forkWidth, seed, amp,
			def.strikes, fadeDist, vx or 0, vy or 0, vz or 0, t.forkBrightness, hitVx, hitVy, hitVz,
			mathRandom(), forkWorldLen / length, mathRandom() * 900, forkWorldLen * (0.35 + 0.45 * mathRandom()))
	end

	-- chain arcs
	local lights = WG.lightsgl4
	local px, py, pz, pvx, pvy, pvz = ex, ey, ez, hitVx, hitVy, hitVz
	local chainLife = mathMax(4, round(def.life * t.chainLife))
	for i = 1, hops do
		local hop = chainResult[i]
		local hx, hy, hz = hop.x - px, hop.y - py, hop.z - pz
		local hopLen = mathSqrt(hx * hx + hy * hy + hz * hz)
		if hopLen >= 1 then
			local birth = frame + i * t.chainHopDelay
			QueueRibbon(px, py, pz, hop.x, hop.y, hop.z, birth, chainLife, def.r, def.g, def.b,
				def.width * t.chainWidth, mathRandom() * 900, JitterFor(def, hopLen) * 1.3,
				mathMax(1, round(chainLife / t.framesPerStrike)), 0,
				pvx, pvy, pvz, t.chainBrightness, hop.vx, hop.vy, hop.vz, -1, 0, 0, 0)
			if lights and lights.AddPointLight then
				-- spawned now (a light cannot be scheduled), so it leads the arc by the hop delay
				lights.AddPointLight(nil, nil, nil, nil, hop.x, hop.y, hop.z, t.chainLightRadius,
					def.r, def.g, def.b, def.lightAlpha, def.r, def.g, def.b, 1,
					1, 1, 1, 0, frame, chainLife + i * t.chainHopDelay, 2, 0)
			end
		end
		px, py, pz, pvx, pvy, pvz = hop.x, hop.y, hop.z, hop.vx, hop.vy, hop.vz
	end

	-- beam light along the bolt
	if lights and lights.AddBeamLight then
		local lsx, lsy, lsz = sx, sy, sz
		if hideStart and length > t.hiddenStartFade then
			local k = t.hiddenStartFade / length
			lsx, lsy, lsz = ex - dx * k, ey - dy * k, ez - dz * k
		end
		lights.AddBeamLight(nil, nil, nil, nil, lsx, lsy, lsz, def.lightRadius,
			def.r, def.g, def.b, def.lightAlpha, ex, ey, ez, nil, 1,
			1, 0.5, 1.5, 0, frame, def.life, 2, 0)
	end
end

--------------------------------------------------------------------------------
-- Draw
--------------------------------------------------------------------------------

local GL_ONE = GL.ONE
local GL_SRC_ALPHA = GL.SRC_ALPHA
local GL_ONE_MINUS_SRC_ALPHA = GL.ONE_MINUS_SRC_ALPHA

local function EnsureGL()
	if glReady then return true end
	if glFailed then return false end
	if InitGL4() then
		glReady = true
		return true
	end
	glFailed = true
	spEcho("[LightningGL4] setup failed, removing widget (lightning bolts will not be drawn)")
	widgetHandler:RemoveWidget()
	return false
end

local function DrawBolts(isReflection)
	if not EnsureGL() then return end
	if not isReflection then
		gameFrame = spGetGameFrame()
		ExpireBolts()
		FlushPending()
	end
	if boltVBO.usedElements == 0 then return end

	glCulling(false)
	glDepthMask(false)
	glDepthTest(true)
	glBlending(GL_ONE, GL_ONE)

	boltShader:Activate()
	if isReflection ~= lastReflectionPass then
		lastReflectionPass = isReflection
		gl.UniformInt(reflectionPassLocation, isReflection and 1 or 0)
	end
	drawInstanceVBO(boltVBO)
	boltShader:Deactivate()

	glBlending(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)
	glDepthTest(false)
end

function widget:DrawWorld()
	DrawBolts(false)
end

function widget:DrawWorldReflection()
	DrawBolts(true)
end

--------------------------------------------------------------------------------
-- Callins
--------------------------------------------------------------------------------

function widget:PlayerChanged()
	myAllyTeamID = Spring.GetLocalAllyTeamID and Spring.GetLocalAllyTeamID() or Spring.GetMyAllyTeamID()
	fullview = select(2, spGetSpectatingState()) and true or false
end

function widget:Initialize()
	if not gl.CreateShader or not gl.GetVBO or not gl.GetVAO then
		spEcho("[LightningGL4] GL4 VBO API unavailable, removing widget (lightning bolts will not be drawn)")
		widgetHandler:RemoveWidget()
		return
	end
	LuaShader = VFS.Include("modules/graphics/LuaShader.lua")
	InstanceVBOTable = VFS.Include("modules/graphics/instancevbotable.lua")
	pushElementInstance = InstanceVBOTable.pushElementInstance
	popElementInstance = InstanceVBOTable.popElementInstance
	drawInstanceVBO = InstanceVBOTable.drawInstanceVBO

	gameFrame = spGetGameFrame()
	widgetHandler:RegisterGlobal("GadgetLightningBolt", SpawnBolt)

	WG.lightning = {
		-- WG.lightning.AddBolt(sx,sy,sz, ex,ey,ez, weaponDefID [, ownerID, ownerAllyTeam, vx,vy,vz, hideStart])
		AddBolt = SpawnBolt,
		-- re-read weapon customparams after a /luarules reload or a tuning edit
		Reload = function() boltDefs = {} end,
		tuning = tuning,
	}
end

function widget:Shutdown()
	widgetHandler:DeregisterGlobal("GadgetLightningBolt")
	WG.lightning = nil
	if boltVBO then
		boltVBO:Delete()
		boltVBO = nil
	end
	if ribbonVBO then
		ribbonVBO:Delete()
		ribbonVBO = nil
	end
	if boltShader then
		boltShader:Finalize()
		boltShader = nil
	end
	glReady = false
end
