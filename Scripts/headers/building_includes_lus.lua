--------------------------------------------------------------------------------
-- Everything a building's script needs. A unit's script is then just
--
--     include("headers/building_includes_lus.lua")
--     Building({ effect = "some-ceg", spin = { ring1 = 20 } })
--
-- It finds the model's pieces by name:
--
--   base                            root
--   sfxpoint1, sfxpoint2 ...        where the effect appears
--   turretN barrelN slideN spinN flareN   guns, see gun_includes_lus.lua
--   tier1, tier2, tier2b ...        parts added by each upgrade
--   pad, nanopoint1, nanopoint2 ... a factory's build pad and nano nozzles
--   float                           the float base of a building that can stand on
--                                   water: hidden on land, and on water the
--                                   building bobs gently on it
--
-- Building(config):
--   effect   = "ceg"                appears at every sfxpoint ...
--   every    = 1000                 ... this often, in milliseconds
--   spin     = { piece = 20 }       degrees per second around y; spinx and
--                                   spinz likewise around x and z
--   sway     = { piece = { axis = "z", move = 10, time = 4 } }
--                                   goes back and forth between -move and move
--                                   elmos (or turn = degrees), time = seconds
--                                   for one way
--   onoff    = true                 effect, spin and sway only while switched on
--   factory  = true                 opens and closes the yard, builds on the
--                                   pad; effect, spin and sway only while it
--                                   builds something
--   tier     = 2                    hides tier3 and above
--   shield   = "ball"               the piece a shield weapon sits on
--   weapons, aimspeed, recoil       see SetUpGuns in gun_includes_lus.lua
--------------------------------------------------------------------------------

common = include("headers/common_includes_lus.lua")
include("headers/gun_includes_lus.lua")

local AXES = { spin = y_axis, spinx = x_axis, spinz = z_axis }
local AXIS = { x = x_axis, y = y_axis, z = z_axis }

local config
local points = {}
local SIG_WORK = {}

local function Sway(p, s)
	SetSignalMask(SIG_WORK)
	local axis, side = AXIS[s.axis or "y"], 1
	while true do
		if s.move then
			Move(p, axis, s.move * side, 2 * s.move / s.time)
		else
			Turn(p, axis, math.rad(s.turn * side), math.rad(2 * s.turn / s.time))
		end
		Sleep(s.time * 1000)
		side = -side
	end
end

local function Effects()
	SetSignalMask(SIG_WORK)
	while true do
		for i = 1, #points do common.CustomEmitter(points[i], config.effect) end
		Sleep(config.every or 1000)
	end
end

local function StartWork()
	Signal(SIG_WORK)
	for key, axis in pairs(AXES) do
		for name, speed in pairs(config[key] or {}) do
			Spin(piece(name), axis, math.rad(speed), math.rad(math.abs(speed) / 30))
		end
	end
	for name, s in pairs(config.sway or {}) do StartThread(Sway, piece(name), s) end
	if config.effect and #points > 0 then StartThread(Effects) end
end

local function StopWork()
	Signal(SIG_WORK)
	for key, axis in pairs(AXES) do
		for name, speed in pairs(config[key] or {}) do
			StopSpin(piece(name), axis, math.rad(math.abs(speed) / 30))
		end
	end
end

-- A building on water rides on its float base and bobs a little; on land the base is hidden.
local function Afloat(base, float)
	local x, _, z = Spring.GetUnitPosition(unitID)
	if Spring.GetGroundHeight(x, z) >= 0 then
		Hide(float)
		return
	end
	-- the unit itself sits at the waterline; the model is lifted onto the float
	-- base, and the point enemies aim at goes up with it
	local lift = (tonumber(UnitDefs[unitDefID].customParams.floatbase) or 0) + 1 -- + 1: the unit sits 1 below the surface
	Move(base, y_axis, lift)
	local mx, my, mz, ax, ay, az = Spring.GetUnitPosition(unitID, true, true)
	local ux, uy, uz = Spring.GetUnitPosition(unitID)
	Spring.SetUnitMidAndAimPos(unitID, mx - ux, my - uy + lift, mz - uz, ax - ux, ay - uy + lift, az - uz, true)
	local side = 1
	Sleep(math.random(0, 3000)) -- neighbours do not bob in step
	while true do
		Move(base, y_axis, lift + 0.6 * side, 0.3)
		Turn(base, x_axis, math.rad(0.5 * side), math.rad(0.25))
		Sleep(4000)
		side = -side
	end
end

local function WorkWhenFinished()
	while GetUnitValue(COB.BUILD_PERCENT_LEFT) > 0 do Sleep(400) end
	StartWork()
end

--------------------------------------------------------------------------------
-- Factories
--------------------------------------------------------------------------------

local SIG_YARD, SIG_NANO = {}, {}
local nanoPieces = {}
local nextNano = 0

local function SetYard(open)
	Signal(SIG_YARD)
	SetSignalMask(SIG_YARD)
	if open == 0 then SetUnitValue(COB.INBUILDSTANCE, 0) end
	SetUnitValue(COB.YARD_OPEN, open)
	while GetUnitValue(COB.YARD_OPEN) ~= open do
		SetUnitValue(COB.BUGGER_OFF, 1)
		Sleep(1500)
		SetUnitValue(COB.YARD_OPEN, open)
	end
	SetUnitValue(COB.BUGGER_OFF, 0)
	if open == 1 then SetUnitValue(COB.INBUILDSTANCE, 1) end
end

local function NanoEffects()
	SetSignalMask(SIG_NANO)
	while true do
		for i = 1, #nanoPieces do EmitSfx(nanoPieces[i], 1024) end
		Sleep(425)
	end
end

local function SetUpFactory()
	local pad = piece("pad")
	while FindPiece("nanopoint" .. (#nanoPieces + 1)) do
		nanoPieces[#nanoPieces + 1] = FindPiece("nanopoint" .. (#nanoPieces + 1))
	end
	function script.Activate() StartThread(SetYard, 1) end
	function script.Deactivate() StartThread(SetYard, 0) end
	function script.QueryBuildInfo() return pad end
	function script.QueryNanoPiece() -- each nozzle in turn
		nextNano = nextNano % #nanoPieces + 1
		return nanoPieces[nextNano]
	end
	function script.StartBuilding()
		Signal(SIG_NANO)
		StartThread(NanoEffects)
		StartWork()
	end
	function script.StopBuilding()
		Signal(SIG_NANO)
		StopWork()
	end
end

--------------------------------------------------------------------------------

function Building(cfg)
	config = cfg or {}
	local base = piece("base")
	while FindPiece("sfxpoint" .. (#points + 1)) do
		points[#points + 1] = FindPiece("sfxpoint" .. (#points + 1))
	end

	if config.weapons then SetUpGuns(base, config) end
	if config.shield then
		local p = piece(config.shield)
		function script.AimFromWeapon() return p end
		function script.QueryWeapon() return p end
		function script.AimWeapon() return false end
	end
	if config.factory then SetUpFactory() end
	if config.onoff then
		script.Activate = StartWork
		script.Deactivate = StopWork
	end

	local debris, smoke = DebrisAndSmoke(base)

	local later = {} -- parts of upgrades still to come
	if config.tier then
		for name, p in pairs(Spring.GetUnitPieceMap(unitID)) do
			local level = tonumber(name:match("^tier(%d+)"))
			if level and level > config.tier then later[p] = true end
		end
		for k = #debris, 1, -1 do
			if later[debris[k]] then table.remove(debris, k) end
		end
	end

	local float = FindPiece("float")

	function script.Create()
		for p in pairs(later) do Hide(p) end
		if float then StartThread(Afloat, base, float) end
		StartThread(common.SmokeUnit, smoke)
		if #nanoPieces > 0 then Spring.SetUnitNanoPieces(unitID, nanoPieces) end
		if not config.onoff and not config.factory then StartThread(WorkWhenFinished) end
	end

	function script.Killed()
		common.ExplodePieces(debris)
		return 1 -- leave the wreck
	end
end
