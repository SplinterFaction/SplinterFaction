--------------------------------------------------------------------------------
-- Everything a construction ship's script needs. A unit's script is then just
--
--     include("headers/buildship_includes_lus.lua")
--     BuildShip()
--
-- It finds the model's pieces by name:
--
--   base             root, the hull
--   turret1          the crane's turntable, turns towards the building site
--   barrel1          the boom, lifts a little to work (never below level)
--   nano1, nano2 ..  where the build spray comes from
--
-- The wake is drawn by the Ship Wakes GL4 widget, as for every ship.
--------------------------------------------------------------------------------

common = include("headers/common_includes_lus.lua")

-- a piece by name, or nil if the model has none
local function FindPiece(name)
	return Spring.GetUnitPieceMap(unitID)[name]
end

function BuildShip(cfg)
	cfg = cfg or {}
	local base, turret, boom = piece("base", "turret1", "barrel1")
	local nanoPieces = {}
	while FindPiece("nano" .. (#nanoPieces + 1)) do
		nanoPieces[#nanoPieces + 1] = FindPiece("nano" .. (#nanoPieces + 1))
	end
	local nextNano = 0
	local SIG_BUILD = 1
	local BOOM_LIFT = math.rad(-(cfg.lift or 12)) -- the boom swings up this far to work

	function script.Create()
		StartThread(common.SmokeUnit, { base, turret })
		Spring.SetUnitNanoPieces(unitID, nanoPieces)
	end

	-- BuildFX and RestoreAfterDelay share a signal, so starting one ends the other.
	local function BuildFX()
		Signal(SIG_BUILD)
		SetSignalMask(SIG_BUILD)
		while true do
			for i = 1, #nanoPieces do EmitSfx(nanoPieces[i], "nano-animated") end
			Sleep(425)
		end
	end

	local function RestoreAfterDelay()
		Signal(SIG_BUILD)
		SetSignalMask(SIG_BUILD)
		Sleep(2000)
		Turn(turret, y_axis, 0, 2)
		WaitForTurn(turret, y_axis)
		Turn(boom, x_axis, 0, 1)
	end

	function script.StartBuilding(heading, pitch)
		SetUnitValue(COB.INBUILDSTANCE, 1)
		Turn(turret, y_axis, heading, 4)
		Turn(boom, x_axis, BOOM_LIFT, 2)
		StartThread(BuildFX)
	end

	function script.StopBuilding()
		SetUnitValue(COB.INBUILDSTANCE, 0)
		StartThread(RestoreAfterDelay)
	end

	-- The spray comes from each emitter in turn.
	function script.QueryNanoPiece()
		nextNano = nextNano % #nanoPieces + 1
		return nanoPieces[nextNano]
	end

	function script.Killed()
		common.ExplodePieces({ turret, boom })
		return 1 -- leave the wreck
	end
end
