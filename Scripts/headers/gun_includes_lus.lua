--------------------------------------------------------------------------------
-- Guns that aim on their own, for units built from turretN / barrelN pieces.
-- walker_includes and ship_includes both use this.
--
--   turret1 barrel1               gun 1: the turret turns sideways, the barrel
--                                 inside it up and down
--   flare1, or flare1_1 flare1_2  gun 1's muzzle(s), used in turn
--   spin1, or spin1_1 spin1_2     rotating barrels: one set, or one per muzzle
--   slide1, or slide1_1 slide1_2  the part that recoils, likewise
--
-- SetUpGuns(root, config):
--   weapons[i] = {
--     turrets  = {1, 2}   turrets this weapon aims together; default {i}
--     fixed    = true     nothing to aim (vertical launchers, torpedo tubes)
--     drop     = 15       for depth charges: while the unit is on water the muzzles
--                         sit this far lower, so that the charge starts below the
--                         hull and runs under it, not through it
--     noflash  = true     no muzzle effect
--     delay    = 300      milliseconds to hold back, so that guns fire in turn
--     pitch    = {-5, 25} the barrel never points lower or higher, degrees; the
--                         weapon still fires at targets beyond that
--     rear     = {130, 0} facing further back than 130 degrees off the bow, the
--                         barrel never points lower than 0
--   }
--   aimspeed = 5          radians per second
--   recoil   = 2          how far a slide jumps back, elmos
--------------------------------------------------------------------------------

local pieceMap = Spring.GetUnitPieceMap(unitID)

function FindPiece(name)
	return pieceMap[name] and piece(name) or nil
end
local P = FindPiece

local weapons = {}
local root
local aimSpeed, recoil = 5, 0

local function Flares(list, n)
	local function Add(suffix)
		list[#list + 1] = {
			piece = P("flare" .. n .. suffix),
			spin = P("spin" .. n .. suffix) or P("spin" .. n),
			slide = P("slide" .. n .. suffix) or P("slide" .. n),
		}
	end
	if P("flare" .. n) then Add("") end
	local i = 1
	while P("flare" .. n .. "_" .. i) do
		Add("_" .. i)
		i = i + 1
	end
end

local function AddWeapon(i, cfg)
	local w = { signal = {}, turrets = {}, barrels = {}, flares = {}, next = 1, fixed = cfg.fixed, noflash = cfg.noflash, delay = cfg.delay, pitch = cfg.pitch, rear = cfg.rear }
	local perTurret, most = {}, 0
	for k, n in ipairs(cfg.turrets or { i }) do
		w.turrets[#w.turrets + 1] = P("turret" .. n)
		w.barrels[#w.barrels + 1] = P("barrel" .. n)
		perTurret[k] = {}
		Flares(perTurret[k], n)
		most = math.max(most, #perTurret[k])
	end
	for m = 1, most do -- left, right, left, right
		for k = 1, #perTurret do
			w.flares[#w.flares + 1] = perTurret[k][m]
		end
	end
	w.drop = cfg.drop
	weapons[i] = w
end

-- Runs under the weapon's own aim signal, so aiming again cancels it.
local function RestoreAfterDelay(w)
	Sleep(3000)
	for i = 1, #w.turrets do Turn(w.turrets[i], y_axis, 0, aimSpeed * 0.4) end
	for i = 1, #w.barrels do Turn(w.barrels[i], x_axis, 0, aimSpeed * 0.4) end
end

local spinSignals = {}

local function SpinDown(s)
	spinSignals[s] = spinSignals[s] or {}
	Signal(spinSignals[s])
	SetSignalMask(spinSignals[s])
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
	return w and (w.turrets[1] or (w.flares[1] and w.flares[1].piece)) or root
end

function script.QueryWeapon(i)
	local w = weapons[i]
	return w and w.flares[w.next] and w.flares[w.next].piece or root
end

local function LimitPitch(w, heading, pitch)
	if w.rear and math.cos(heading) < math.cos(math.rad(w.rear[1])) then pitch = math.max(pitch, math.rad(w.rear[2])) end
	if w.pitch then pitch = math.min(math.max(pitch, math.rad(w.pitch[1])), math.rad(w.pitch[2])) end
	return pitch
end

function script.AimWeapon(i, heading, pitch)
	local w = weapons[i]
	if not w then return false end
	if w.drop then
		local x, _, z = Spring.GetUnitPosition(unitID)
		local y = Spring.GetGroundHeight(x, z) < -w.drop and -w.drop or 0
		for k = 1, #w.flares do Move(w.flares[k].piece, y_axis, y) end
	end
	if w.fixed then return true end
	if w.delay then Sleep(w.delay) end
	if w.pitch or w.rear then pitch = LimitPitch(w, heading, pitch) end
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
	if not w.noflash then EmitSfx(f.piece, 1024) end
	if f.spin then
		Spin(f.spin, z_axis, 14, 1)
		StartThread(SpinDown, f.spin)
	end
	if f.slide and recoil > 0 then StartThread(Kick, f.slide) end
end

function SetUpGuns(rootPiece, cfg)
	root = rootPiece
	aimSpeed = cfg.aimspeed or aimSpeed
	recoil = cfg.recoil or recoil
	for n, w in pairs(cfg.weapons or {}) do AddWeapon(n, w) end
end

-- What flies off when the unit dies, and what smokes while it is damaged.
local EMPTY = { "^flare", "^nanopoint", "^wake", "^dirt$", "^sfxpoint", "^pad$" }

function DebrisAndSmoke(rootPiece)
	local debris, smoke = {}, { rootPiece }
	local names = {}
	for name in pairs(pieceMap) do names[#names + 1] = name end
	table.sort(names) -- same order on every machine
	for _, name in ipairs(names) do
		local solid = true
		for _, pattern in ipairs(EMPTY) do
			if name:find(pattern) then solid = false end
		end
		if solid then debris[#debris + 1] = P(name) end
		if name:find("^turret") then smoke[#smoke + 1] = P(name) end
	end
	return debris, smoke
end
