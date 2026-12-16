--------------------------------------------------------------------------------
-- Everything a walker's script needs: walking on any number of legs, guns that
-- aim on their own, and nano arms. A unit's script is then just
--
--     include("headers/walker_includes_lus.lua")
--     Walker({ weapons = { [1] = {}, [2] = {} } })
--
-- It finds the model's pieces by name:
--
--   pelvis                        root; bobs while walking. The hull hangs on it
--                                 and never turns, so nothing fights the walk.
--   lthigh lleg lfoot, r...       two legs, or
--   hip1 knee1 foot1, hip2 ...    any number: front left, front right, next pair
--   turret1 barrel1               gun 1: the turret turns sideways, the barrel
--                                 inside it up and down
--   flare1, or flare1_1 flare1_2  gun 1's muzzle(s), used in turn
--   spin1                         gun 1's rotating barrels, if any
--   slide1                        the part of barrel 1 that recoils, if any
--   nanoturret                    turns to the build site, if there is one
--   nanoarm1 nanopoint1 ...       nano arms and their tips
--
-- Walker(config):
--   weapons[i] = {
--     turrets  = {1, 2}   turrets this weapon aims together; default {i}
--     fixed    = true     nothing to aim (vertical launchers, dummies)
--     noflash  = true     no muzzle effect
--   }
--   aimspeed = 5          radians per second
--   recoil   = 2          how far slideN jumps back, elmos
--   stride   = 0.9        longest step, as a part of the leg's height
--------------------------------------------------------------------------------

common = include("headers/common_includes_lus.lua")

local spGetUnitVelocity = Spring.GetUnitVelocity
local sqrt, sin, cos, atan2, acos, abs, pi = math.sqrt, math.sin, math.cos, math.atan2, math.acos, math.abs, math.pi
local min, max, floor = math.min, math.max, math.floor

local pieceMap = Spring.GetUnitPieceMap(unitID)

local function P(name)
	return pieceMap[name] and piece(name) or nil
end

local function Offset(p)
	local o = Spring.GetUnitPieceInfo(unitID, p).offset
	return o[1], o[2], o[3]
end

--------------------------------------------------------------------------------
-- Legs
--------------------------------------------------------------------------------

local MIN_CYCLE = 0.3       -- seconds; small fast walkers would blur otherwise
local WALK, RUN = 0.56, 0.38 -- part of the cycle a foot spends on the ground

local legs = {}
local legHeight = 0

-- One leg: two bones moving in the vertical plane that points along (dx, dz).
local function AddLeg(hip, knee, foot, phase, sideways)
	local kx, ky, kz = Offset(knee)
	local ax, ay, az = Offset(foot)
	local dx, dz = 0, 1
	if sideways then
		dx, dz = kx + ax, kz + az
		local l = sqrt(dx * dx + dz * dz)
		dx, dz = dx / l, dz / l
	end
	local leg = { hip = hip, knee = knee, foot = foot, phase = phase, sideways = sideways, dx = dx, dz = dz, angles = {} }
	local kr, ar = kx * dx + kz * dz, ax * dx + az * dz
	leg.upper, leg.lower = sqrt(kr * kr + ky * ky), sqrt(ar * ar + ay * ay)
	leg.upperRest, leg.lowerRest = atan2(ky, kr), atan2(ay, ar)
	leg.restR, leg.restY = kr + ar, ky + ay
	leg.bend = (leg.restR * ky - leg.restY * kr) >= 0 and 1 or -1
	legs[#legs + 1] = leg
	legHeight = max(legHeight, -leg.restY)
end

-- Turn a piece by angle a, lifting the leg's outward direction upwards, plus a
-- yaw. The engine applies y, then x, then z, so the tilt is split that way.
local function TiltPiece(leg, p, a, yaw, time, dx, dz)
	local nx, nz = -(dz or leg.dz), dx or leg.dx
	local c, s = cos(a), sin(a)
	local k = 1 - c
	local r02, r12, r22 = nx * nz * k, -nx * s, c + nz * nz * k
	local r10, r11 = nz * s, c
	local x = -math.asin(max(-1, min(1, r12)))
	local y = atan2(r02, r22) + yaw
	local z = atan2(r10, r11)
	local old = leg.angles[p]
	if not old then
		old = { 0, 0, 0 }
		leg.angles[p] = old
	end
	Turn(p, x_axis, x, abs(x - old[1]) / time + 0.001)
	Turn(p, y_axis, y, abs(y - old[2]) / time + 0.001)
	Turn(p, z_axis, z, abs(z - old[3]) / time + 0.001)
	old[1], old[2], old[3] = x, y, z
end

-- Put the foot `along` elmos ahead of where it rests and `lift` above it.
local function PlaceFoot(leg, along, lift, toe, time)
	local r, yaw = leg.restR + along, 0
	if leg.sideways then
		local fx, fz = leg.dx * leg.restR, leg.dz * leg.restR + along
		r = sqrt(fx * fx + fz * fz)
		yaw = atan2(fx, fz) - atan2(leg.dx, leg.dz)
		if yaw > pi then yaw = yaw - 2 * pi elseif yaw < -pi then yaw = yaw + 2 * pi end
	end
	local y = leg.restY + lift
	local l1, l2 = leg.upper, leg.lower
	local d = sqrt(r * r + y * y)
	local reach = max(abs(l1 - l2) * 1.02, min((l1 + l2) * 0.995, d))
	local dir = atan2(y, r)
	local upper = dir + leg.bend * acos(max(-1, min(1, (l1 * l1 + reach * reach - l2 * l2) / (2 * l1 * reach))))
	local kr, ky = l1 * cos(upper), l1 * sin(upper)
	local lower = atan2(reach * sin(dir) - ky, reach * cos(dir) - kr)
	local a1 = upper - leg.upperRest
	local a2 = lower - leg.lowerRest - a1
	TiltPiece(leg, leg.hip, a1, yaw, time)
	TiltPiece(leg, leg.knee, a2, 0, time)
	if leg.foot then
		-- The foot undoes the yaw of the leg too, so it does not twist on the ground.
		local c, s = cos(yaw), sin(yaw)
		TiltPiece(leg, leg.foot, toe - a1 - a2, -yaw, time, leg.dx * c + leg.dz * s, leg.dz * c - leg.dx * s)
	end
end

local SIG_WALK = {}
local walking = false
local phase = 0
local strideFactor = 0.9
local topSpeed = max(1, UnitDefs[Spring.GetUnitDefID(unitID)].speed)

local function Walk()
	Signal(SIG_WALK)
	SetSignalMask(SIG_WALK)
	while true do
		-- Cycle length and step follow the real speed, so feet do not skate.
		local _, _, _, v = spGetUnitVelocity(unitID)
		v = max((v or 0) * 30, topSpeed * 0.35)
		-- When the legs cannot step any quicker the walk turns into a run.
		local longest = legHeight * strideFactor
		local duty = max(RUN, min(WALK, longest / (MIN_CYCLE * v)))
		local cycle = max(MIN_CYCLE, min(2.4, longest / (duty * v)))
		local frames = cycle < 0.45 and 1 or cycle < 1 and 2 or 3 -- between poses
		local time = frames / 30
		local step = min(longest, v * cycle * duty)
		phase = (phase + time / cycle) % 1
		local bob = #legs == 2 and -legHeight * 0.035 * (1 + cos(4 * pi * phase)) or -legHeight * 0.012 * (1 + cos(4 * pi * phase))
		Move(pelvis, y_axis, bob, legHeight * 0.6 / cycle)
		for i = 1, #legs do
			local leg = legs[i]
			local p = (phase + leg.phase) % 1
			if p < duty then
				PlaceFoot(leg, step * (0.5 - p / duty), -bob, 0, time)
			else
				local q = (p - duty) / (1 - duty)
				PlaceFoot(leg, step * (q - 0.5), -bob + sin(pi * q) * (0.10 * legHeight + 0.14 * step), leg.sideways and 0 or -0.35 * sin(pi * q) * (1 - q), time)
			end
		end
		Sleep(33 * frames)
	end
end

local function StandStill()
	Signal(SIG_WALK)
	SetSignalMask(SIG_WALK)
	Move(pelvis, y_axis, 0, legHeight * 0.3)
	for i = 1, #legs do
		PlaceFoot(legs[i], 0, 0, 0, 0.3)
	end
end

--------------------------------------------------------------------------------
-- Guns
--------------------------------------------------------------------------------

local weapons = {}
local aimSpeed, recoil = 5, 0

local function Flares(list, n)
	if P("flare" .. n) then list[#list + 1] = { P("flare" .. n), n } end
	local i = 1
	while P("flare" .. n .. "_" .. i) do
		list[#list + 1] = { P("flare" .. n .. "_" .. i), n }
		i = i + 1
	end
end

local function AddWeapon(i, cfg)
	local w = { signal = {}, spinSignal = {}, turrets = {}, barrels = {}, flares = {}, next = 1, fixed = cfg.fixed, noflash = cfg.noflash }
	local perTurret, most = {}, 0
	for k, n in ipairs(cfg.turrets or { i }) do
		w.turrets[#w.turrets + 1] = P("turret" .. n)
		w.barrels[#w.barrels + 1] = P("barrel" .. n)
		perTurret[k] = {}
		Flares(perTurret[k], n)
		most = max(most, #perTurret[k])
	end
	for m = 1, most do -- left, right, left, right
		for k = 1, #perTurret do
			w.flares[#w.flares + 1] = perTurret[k][m]
		end
	end
	weapons[i] = w
end

-- Runs under the weapon's own aim signal, so aiming again cancels it.
local function RestoreAfterDelay(w)
	Sleep(3000)
	for i = 1, #w.turrets do Turn(w.turrets[i], y_axis, 0, aimSpeed * 0.4) end
	for i = 1, #w.barrels do Turn(w.barrels[i], x_axis, 0, aimSpeed * 0.4) end
end

local function SpinDown(w, s)
	Signal(w.spinSignal)
	SetSignalMask(w.spinSignal)
	Sleep(900)
	StopSpin(s, z_axis, 0.3)
end

local function Kick(s)
	Move(s, z_axis, -recoil, recoil * 25)
	Sleep(70)
	Move(s, z_axis, 0, recoil * 3)
end

function script.AimFromWeapon(i)
	local w = weapons[i]
	return w and (w.turrets[1] or (w.flares[1] and w.flares[1][1])) or pelvis
end

function script.QueryWeapon(i)
	local w = weapons[i]
	return w and w.flares[w.next] and w.flares[w.next][1] or pelvis
end

function script.AimWeapon(i, heading, pitch)
	local w = weapons[i]
	if not w then return false end
	if w.fixed then return true end
	Signal(w.signal)
	SetSignalMask(w.signal)
	for k = 1, #w.turrets do Turn(w.turrets[k], y_axis, heading, aimSpeed) end
	for k = 1, #w.barrels do Turn(w.barrels[k], x_axis, -pitch, aimSpeed) end
	for k = 1, #w.turrets do WaitForTurn(w.turrets[k], y_axis) end
	for k = 1, #w.barrels do WaitForTurn(w.barrels[k], x_axis) end
	StartThread(RestoreAfterDelay, w)
	return true
end

-- Called for every shot, bursts included.
function script.Shot(i)
	local w = weapons[i]
	if not w or #w.flares == 0 then return end
	w.next = w.next % #w.flares + 1 -- first, because the engine asks for the muzzle after this
	local f = w.flares[w.next]
	if not w.noflash then EmitSfx(f[1], 1024) end
	local s = P("spin" .. f[2])
	if s then
		Spin(s, z_axis, 14, 1)
		StartThread(SpinDown, w, s)
	end
	s = recoil > 0 and P("slide" .. f[2])
	if s then StartThread(Kick, s) end
end

--------------------------------------------------------------------------------
-- Nano arms
--------------------------------------------------------------------------------

local nanoArms, nanoPieces = {}, {}
local nextNano = 0
local SIG_BUILD = {}
local nanoturret
local ARM_LIFT = math.rad(-14)

local function BuildFX()
	Signal(SIG_BUILD)
	SetSignalMask(SIG_BUILD)
	while true do
		for i = 1, #nanoPieces do EmitSfx(nanoPieces[i], "nano-animated") end
		Sleep(425)
	end
end

local function RestoreNano()
	Signal(SIG_BUILD)
	SetSignalMask(SIG_BUILD)
	Sleep(2000)
	if nanoturret then Turn(nanoturret, y_axis, 0, 2) end
	for i = 1, #nanoArms do Turn(nanoArms[i], x_axis, 0, 1) end
end

local function SetUpNano()
	script.StartBuilding = function(heading, pitch)
		SetUnitValue(COB.INBUILDSTANCE, 1)
		if nanoturret then Turn(nanoturret, y_axis, heading, 6) end
		for i = 1, #nanoArms do Turn(nanoArms[i], x_axis, ARM_LIFT, 2) end
		StartThread(BuildFX)
	end
	script.StopBuilding = function()
		SetUnitValue(COB.INBUILDSTANCE, 0)
		StartThread(RestoreNano)
	end
	script.QueryNanoPiece = function() -- each arm in turn
		nextNano = nextNano % #nanoPieces + 1
		return nanoPieces[nextNano]
	end
end

--------------------------------------------------------------------------------

function Walker(cfg)
	cfg = cfg or {}
	pelvis = piece("pelvis")
	aimSpeed = cfg.aimspeed or aimSpeed
	recoil = cfg.recoil or recoil
	strideFactor = cfg.stride or strideFactor

	if P("lthigh") then
		AddLeg(P("lthigh"), P("lleg"), P("lfoot"), 0, false)
		AddLeg(P("rthigh"), P("rleg"), P("rfoot"), 0.5, false)
	end
	local i = 1
	while P("hip" .. i) do -- neighbours step in turn: a trot on four, tripods on six
		local row, side = floor((i - 1) / 2), (i - 1) % 2
		AddLeg(P("hip" .. i), P("knee" .. i), P("foot" .. i), ((row + side) % 2) * 0.5, true)
		i = i + 1
	end

	for n, w in pairs(cfg.weapons or {}) do AddWeapon(n, w) end

	nanoturret = P("nanoturret")
	while P("nanopoint" .. (#nanoPieces + 1)) do
		local n = #nanoPieces + 1
		nanoPieces[n] = P("nanopoint" .. n)
		nanoArms[#nanoArms + 1] = P("nanoarm" .. n)
	end
	if #nanoPieces > 0 then SetUpNano() end

	local debris, smoke = {}, { pelvis }
	local names = {}
	for name in pairs(pieceMap) do names[#names + 1] = name end
	table.sort(names) -- same order on every machine
	for _, name in ipairs(names) do
		if not name:find("^flare") and not name:find("^nanopoint") and name ~= "dirt" then debris[#debris + 1] = P(name) end
		if name:find("^turret") then smoke[#smoke + 1] = P(name) end
	end

	function script.Create()
		StartThread(common.SmokeUnit, smoke)
		if #nanoPieces > 0 then Spring.SetUnitNanoPieces(unitID, nanoPieces) end
	end

	function script.StartMoving()
		if not walking then
			walking = true
			StartThread(Walk)
		end
	end

	function script.StopMoving()
		walking = false
		StartThread(StandStill)
	end

	function script.Killed()
		common.ExplodePieces(debris)
		return 1 -- leave the wreck
	end
end
