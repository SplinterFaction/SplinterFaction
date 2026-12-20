function gadget:GetInfo()
	return {
		name      = "Lua Bombs",
		desc      = "Bombers drop their bombs from Lua instead of the engine's bomb logic, and get a Carpet Bomb line command",
		author    = "Claude",
		date      = "2026-12-20",
		license   = "GNU GPL, v2 or later",
		layer     = 0,
		enabled   = true,
	}
end

if not gadgetHandler:IsSyncedCode() then
	return false
end

--------------------------------------------------------------------------------
-- The engine only releases an AircraftBomb when its own prediction likes the run, which makes bombers
-- circle without dropping and hard to order around. Here the engine weapon is kept only as a placeholder
-- (range ring, target categories, reload bar, and it makes the engine fly the plane level over its target
-- like a bomber). It is never allowed to fire. This gadget decides when to drop and spawns the bombs.
--
-- A bomber is any flying unit with a weapon whose weaponDef has customParams.luabomb. Weapon customParams:
--   luabomb           = 1
--   luabomb_count     bombs in one load                          (default: the weapon's burst; set the burst
--                     rather than this, so the info panel shows the right damage)
--   luabomb_spacing   elmos between bombs on an attack order     (default: 0.15 x areaOfEffect)
--   luabomb_scatter   random miss radius of each bomb, in elmos  (default: 0.1 x areaOfEffect)
--   luabomb_tolerance how far off to the side a pass may be and still drop (default: 0.5 x areaOfEffect)
--   luabomb_maxline   longest carpet line, in elmos              (default: count x 0.6 x areaOfEffect)
--   luabomb_sound     sound played while dropping
-- The load is dropped as one stick and then reloads for the weapon's reloadtime.
--
-- Attack orders (unit or ground, also the ones the engine gives itself on patrol/fight): the stick is laid
-- along the plane's heading, centred on the target, on any pass that goes over it.
-- Carpet Bomb (CMD_CARPET_BOMB): params are a line (x1,y1,z1, x2,y2,z2) or a single point. The gadget
-- flies the plane onto the line from behind its start and lays the whole load evenly from start to end.
--------------------------------------------------------------------------------

include("LuaRules/Configs/customcmds.h.lua")

local CFG = {
	leadIn      = 900,  -- carpet: line up from this far behind the start of the line
	lookahead   = 300,  -- carpet: steer at a point this far ahead on the line
	joinDist    = 280,  -- carpet: turn onto the line when this close to the line-up point
	curveIn     = 0.6,  -- carpet: aim this fraction of the remaining distance further back, so the plane arrives already turning onto the line
	steerEvery  = 4,    -- frames between steering updates
	maxCorrect  = 2.5,  -- elmos per frame a bomb's sideways/forward speed may differ from the plane's, to land on its mark
	maxPasses   = 1,    -- carpet: after this many passes that came in off the line, drop anyway
	maxPerFrame = 3,    -- bombs released in one frame at most
	dropBelow   = 6,    -- bombs appear this far under the plane
}

local DEBUG = (Spring.GetModOptions().luabombs_debug == "1")

local sqrt, abs, min, max, floor, random = math.sqrt, math.abs, math.min, math.max, math.floor, math.random
local sin, cos, pi = math.sin, math.cos, math.pi

local spGetUnitPosition       = Spring.GetUnitPosition
local spGetUnitVelocity       = Spring.GetUnitVelocity
local spGetUnitDefID          = Spring.GetUnitDefID
local spGetUnitTeam           = Spring.GetUnitTeam
local spGetUnitCurrentCommand = Spring.GetUnitCurrentCommand
local spGetUnitIsStunned      = Spring.GetUnitIsStunned
local spGetGroundHeight       = Spring.GetGroundHeight
local spValidUnitID           = Spring.ValidUnitID
local spGetUnitIsDead         = Spring.GetUnitIsDead
local spSetUnitWeaponState    = Spring.SetUnitWeaponState
local spSetUnitMoveGoal       = Spring.SetUnitMoveGoal
local spSpawnProjectile       = Spring.SpawnProjectile
local spGiveOrderToUnit       = Spring.GiveOrderToUnit
local spSetUnitRulesParam     = Spring.SetUnitRulesParam

local CMD_ATTACK = CMD.ATTACK
local CMD_REMOVE = CMD.REMOVE

local carpetCmdDesc = {
	id      = CMD_CARPET_BOMB,
	name    = "Carpet\nBomb",
	action  = "carpetbomb",
	cursor  = "Attack",
	type    = CMDTYPE.ICON_MAP,
	tooltip = "Carpet Bomb: drag a line and the whole bomb load is laid along it, from where you press to where you let go. Click once to bomb across a point.",
}

--------------------------------------------------------------------------------
-- Which units are bombers
--------------------------------------------------------------------------------

local bomberDefs = {} -- unitDefID = settings

for unitDefID, ud in pairs(UnitDefs) do
	if ud.canFly then
		for weaponNum, w in ipairs(ud.weapons or {}) do
			local wd = WeaponDefs[w.weaponDef]
			local cp = wd and wd.customParams
			if cp and cp.luabomb then
				local aoe = wd.damageAreaOfEffect or 100
				local count = max(1, floor(tonumber(cp.luabomb_count) or wd.salvoSize or 1))
				local gravity = wd.myGravity or 0
				if gravity <= 0 then gravity = Game.gravity / (Game.gameSpeed * Game.gameSpeed) end
				bomberDefs[unitDefID] = {
					weaponNum   = weaponNum,
					weaponDefID = w.weaponDef,
					count       = count,
					spacing     = tonumber(cp.luabomb_spacing) or aoe * 0.15,
					scatter     = tonumber(cp.luabomb_scatter) or aoe * 0.1,
					tolerance   = tonumber(cp.luabomb_tolerance) or aoe * 0.5,
					maxLine     = tonumber(cp.luabomb_maxline) or count * aoe * 0.6,
					reload      = max(1, floor((wd.reload or 1) * Game.gameSpeed)),
					gravity     = gravity, -- elmos per frame^2, downwards
					sound       = cp.luabomb_sound,
				}
				break
			end
		end
	end
end

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

local bombers = {} -- unitID = {def, readyFrame, holdUntil, stick, carpet}

-- frames for a bomb let go at height y with vertical speed vy to reach ground height gy
local function FallFrames(y, vy, gy, g)
	local h = y - gy
	if h <= 0 then return 1 end
	return max(1, (vy + sqrt(vy * vy + 2 * g * h)) / g)
end

local function Log(...)
	if DEBUG then Spring.Echo("[LuaBombs]", Spring.GetGameFrame(), ...) end
end

--------------------------------------------------------------------------------
-- Dropping a stick: bombs land evenly along a line from (ax, az) in direction (dx, dz) over length len
--------------------------------------------------------------------------------

local function StartStick(b, ax, az, dx, dz, len, frame)
	b.stick = {ax = ax, az = az, dx = dx, dz = dz, len = len, nextBomb = 0, startFrame = frame}
	b.readyFrame = frame + b.def.reload
	b.holdUntil = 0
end

local function DropBomb(unitID, b, x, y, z, vx, vy, vz, tx, tz)
	local def = b.def
	-- land on the mark (plus scatter): work out the sideways/forward speed that takes it there
	local a, r = random() * 2 * pi, sqrt(random()) * def.scatter
	tx, tz = tx + cos(a) * r, tz + sin(a) * r
	local sy = y - CFG.dropBelow
	local t = FallFrames(sy, vy, max(0, spGetGroundHeight(tx, tz) or 0), def.gravity)
	local cx, cz = (tx - x) / t - vx, (tz - z) / t - vz
	local c = sqrt(cx * cx + cz * cz)
	if c > CFG.maxCorrect then
		cx, cz = cx * CFG.maxCorrect / c, cz * CFG.maxCorrect / c
	end
	spSpawnProjectile(def.weaponDefID, {
		pos     = {x, sy, z},
		speed   = {vx + cx, vy, vz + cz},
		owner   = unitID,
		team    = spGetUnitTeam(unitID),
		gravity = -def.gravity,
		ttl     = floor(t) + 90,
	})
end

-- returns true when the stick is finished
local function UpdateStick(unitID, b, frame, x, y, z, vx, vy, vz)
	local st, def = b.stick, b.def
	local speed = sqrt(vx * vx + vz * vz)
	local along = vx * st.dx + vz * st.dz -- speed along the line
	-- a plane that has turned off the line or taken far too long lets the rest go where it is
	local lost = (along < 0.3 * speed) or (frame - st.startFrame > 600)
	local gy = max(0, spGetGroundHeight(x, z) or 0)
	local t = FallFrames(y - CFG.dropBelow, vy, gy, def.gravity)
	local impS = (x + vx * t - st.ax) * st.dx + (z + vz * t - st.az) * st.dz -- where a bomb let go now lands, along the line
	local released = 0
	while st.nextBomb < def.count and released < CFG.maxPerFrame do
		local s = (def.count > 1) and (st.len * st.nextBomb / (def.count - 1)) or (st.len * 0.5)
		if not lost and impS < s - along * 0.5 then break end
		local tx, tz = st.ax + st.dx * s, st.az + st.dz * s
		if lost then tx, tz = x + vx * t, z + vz * t end
		DropBomb(unitID, b, x, y, z, vx, vy, vz, tx, tz)
		if def.sound and st.nextBomb % 3 == 0 then
			Spring.PlaySoundFile(def.sound, 1, x, y, z, "battle")
		end
		st.nextBomb = st.nextBomb + 1
		released = released + 1
	end
	if st.nextBomb >= def.count then
		b.stick = nil
		Log("stick done", unitID)
		return true
	end
	return false
end

--------------------------------------------------------------------------------
-- Attack orders: drop on any pass that goes over the target
--------------------------------------------------------------------------------

local function UpdateAttack(unitID, b, frame, x, y, z, vx, vy, vz, p1, p2, p3, p4, tag)
	local def = b.def
	local tx, ty, tz, tvx, tvz
	local isGround = (p3 ~= nil)
	if isGround then
		tx, ty, tz, tvx, tvz = p1, p2, p3, 0, 0
	elseif p1 and spValidUnitID(p1) and not spGetUnitIsDead(p1) then
		tx, ty, tz = spGetUnitPosition(p1)
		local ux, _, uz = spGetUnitVelocity(p1)
		tvx, tvz = ux or 0, uz or 0
	end
	if not tx then return end
	local speed = sqrt(vx * vx + vz * vz)
	if speed < 0.5 then return end
	local hx, hz = vx / speed, vz / speed
	local t = FallFrames(y - CFG.dropBelow, vy, max(0, ty), def.gravity)
	-- where the target will be when the bombs arrive, relative to where a bomb let go now lands
	local rx, rz = (tx + tvx * t) - (x + vx * t), (tz + tvz * t) - (z + vz * t)
	local ahead = rx * hx + rz * hz
	local side = rx * hz - rz * hx
	local len = (def.count - 1) * def.spacing
	if ahead <= len * 0.5 and ahead >= -len * 0.5 and abs(side) <= def.tolerance then
		local cx, cz = tx + tvx * t, tz + tvz * t
		StartStick(b, cx - hx * len * 0.5, cz - hz * len * 0.5, hx, hz, len, frame)
		b.stick.removeTag = isGround and not p4 and tag or nil -- a plain attack-ground order is done after one load
		Log("attack stick", unitID, "side", floor(side), "ahead", floor(ahead))
	end
end

--------------------------------------------------------------------------------
-- Carpet Bomb: fly the line and lay the load along it
--------------------------------------------------------------------------------

local function CarpetLine(b, x, z, p1, p2, p3, p4, p5, p6)
	local def = b.def
	local ax, az, dx, dz, len
	if p6 then
		ax, az = p1, p3
		dx, dz = p4 - p1, p6 - p3
		len = sqrt(dx * dx + dz * dz)
	end
	if not len or len < 20 then
		-- a single point: bomb across it, coming from where the plane is now
		dx, dz = p1 - x, p3 - z
		local d = sqrt(dx * dx + dz * dz)
		if d < 1 then dx, dz, d = 0, 1, 1 end
		dx, dz = dx / d, dz / d
		len = (def.count - 1) * def.spacing
		ax, az = p1 - dx * len * 0.5, p3 - dz * len * 0.5
	else
		dx, dz = dx / len, dz / len
		len = min(len, def.maxLine)
	end
	return {ax = ax, az = az, dx = dx, dz = dz, len = len, passes = 0, committed = false}
end

local function UpdateCarpet(unitID, b, frame, x, y, z, vx, vy, vz, p1, p2, p3, p4, p5, p6, tag)
	local def = b.def
	local c = b.carpet
	if not c or c.tag ~= tag then
		c = CarpetLine(b, x, z, p1, p2, p3, p4, p5, p6)
		c.tag = tag
		b.carpet = c
		Log("carpet start", unitID, "len", floor(c.len))
	end
	local s = (x - c.ax) * c.dx + (z - c.az) * c.dz -- how far along the line the plane is (negative: before the start)
	local side = (x - c.ax) * c.dz - (z - c.az) * c.dx -- how far off to the side of it
	local speed = sqrt(vx * vx + vz * vz)
	local heading = (speed > 0.5) and ((vx * c.dx + vz * c.dz) / speed) or 0 -- 1 = flying straight along the line
	local ready = frame >= b.readyFrame
	-- the line-up point, behind the start of the line
	local lx, lz = c.ax - c.dx * CFG.leadIn, c.az - c.dz * CFG.leadIn
	local lineUpDist = sqrt((x - lx) * (x - lx) + (z - lz) * (z - lz))

	if not b.stick then
		if not c.committed then
			-- get behind the start of the line; turn onto it from there once the load is (nearly) ready
			if frame >= b.readyFrame - 60 and (lineUpDist < CFG.joinDist
			or (s < -CFG.leadIn * 0.4 and abs(side) < def.tolerance and heading > 0.85)) then
				c.committed = true
			end
		elseif ready then
			local t = FallFrames(y - CFG.dropBelow, vy, max(0, spGetGroundHeight(c.ax, c.az) or 0), def.gravity)
			local ix, iz = x + vx * t - c.ax, z + vz * t - c.az
			if ix * c.dx + iz * c.dz >= 0 then -- a bomb let go now lands at the start of the line
				local side = abs(ix * c.dz - iz * c.dx)
				if (side <= def.tolerance and heading > 0.75) or c.passes >= CFG.maxPasses then
					StartStick(b, c.ax, c.az, c.dx, c.dz, c.len, frame)
					b.stick.removeTag = tag
					Log("carpet stick", unitID, "side", floor(side), "pass", c.passes + 1)
				else
					c.passes = c.passes + 1
					c.committed = false
					Log("carpet go round", unitID, "side", floor(side), "heading", heading)
				end
			end
		elseif s > 0 then
			c.committed = false -- arrived before the load was ready: go round
		end
	end

	if frame % CFG.steerEvery == 0 then
		local gs
		if c.committed then
			gs = max(s, -CFG.leadIn) + CFG.lookahead
		else
			gs = -CFG.leadIn - CFG.curveIn * lineUpDist
		end
		local gx, gz = c.ax + c.dx * gs, c.az + c.dz * gs
		spSetUnitMoveGoal(unitID, gx, spGetGroundHeight(gx, gz) or 0, gz, 32)
	end
end

--------------------------------------------------------------------------------
-- Callins
--------------------------------------------------------------------------------

function gadget:GameFrame(frame)
	for unitID, b in pairs(bombers) do
		local def = b.def
		-- the engine's own weapon never gets to fire: keep it "reloading" (this also drives the reload bar)
		if b.holdUntil - frame < 8 then
			b.holdUntil = max(b.readyFrame, frame + 16)
			spSetUnitWeaponState(unitID, def.weaponNum, "reloadState", b.holdUntil)
		end

		local x, y, z = spGetUnitPosition(unitID)
		local vx, vy, vz = spGetUnitVelocity(unitID)
		if x and vx and not spGetUnitIsStunned(unitID) then
			local cmdID, _, tag, p1, p2, p3, p4, p5, p6 = spGetUnitCurrentCommand(unitID)
			if cmdID == CMD_CARPET_BOMB then
				UpdateCarpet(unitID, b, frame, x, y, z, vx, vy, vz, p1, p2, p3, p4, p5, p6, tag)
			else
				b.carpet = nil
				if cmdID == CMD_ATTACK and not b.stick and frame >= b.readyFrame then
					UpdateAttack(unitID, b, frame, x, y, z, vx, vy, vz, p1, p2, p3, p4, tag)
				end
			end
			if b.stick then
				local removeTag = b.stick.removeTag
				if UpdateStick(unitID, b, frame, x, y, z, vx, vy, vz) then
					b.carpet = nil
					spSetUnitRulesParam(unitID, "luabomb_ready", b.readyFrame, {inlos = true})
					if removeTag then
						spGiveOrderToUnit(unitID, CMD_REMOVE, {removeTag}, 0)
					end
				end
			end
		end
	end
end

function gadget:CommandFallback(unitID, unitDefID, unitTeam, cmdID, cmdParams, cmdOptions)
	if cmdID ~= CMD_CARPET_BOMB then
		return false
	end
	-- the order stays in the queue while GameFrame flies it; it is removed there when the load is gone
	return true, bombers[unitID] == nil
end

function gadget:AllowCommand(unitID, unitDefID, unitTeam, cmdID, cmdParams, cmdOptions)
	if cmdID == CMD_CARPET_BOMB then
		return bomberDefs[unitDefID] ~= nil and (#cmdParams == 3 or #cmdParams == 6)
	end
	return true
end

function gadget:UnitCreated(unitID, unitDefID)
	local def = bomberDefs[unitDefID]
	if def then
		bombers[unitID] = {def = def, readyFrame = 0, holdUntil = 0}
		Spring.InsertUnitCmdDesc(unitID, carpetCmdDesc)
	end
end

function gadget:UnitDestroyed(unitID)
	bombers[unitID] = nil
end

function gadget:Initialize()
	gadgetHandler:RegisterCMDID(CMD_CARPET_BOMB)
	if not next(bomberDefs) then
		gadgetHandler:RemoveGadget(self)
		return
	end
	for _, unitID in ipairs(Spring.GetAllUnits()) do
		gadget:UnitCreated(unitID, spGetUnitDefID(unitID))
	end
end
