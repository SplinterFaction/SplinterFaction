--------------------------------------------------------------------------------
-- Everything a ship's script needs. A unit's script is then just
--
--     include("headers/ship_includes_lus.lua")
--     Ship({ weapons = { [1] = {}, [2] = {} }, recoil = 2 })
--
-- It finds the model's pieces by name:
--
--   base                          root, the hull
--   turretN barrelN slideN spinN flareN   guns, see gun_includes_lus.lua
--   wake, wake1, wake2 ...        where bubbles rise while the ship moves
--
-- Ship(config) takes the options of SetUpGuns in gun_includes_lus.lua.
--------------------------------------------------------------------------------

common = include("headers/common_includes_lus.lua")
include("headers/gun_includes_lus.lua")

local wakes = {}
local SIG_WAKE = {}

local function Bubbles()
	Signal(SIG_WAKE)
	SetSignalMask(SIG_WAKE)
	while true do
		for i = 1, #wakes do common.CustomEmitter(wakes[i], "bubbles") end
		Sleep(100)
	end
end

function Ship(cfg)
	cfg = cfg or {}
	local base = piece("base")
	SetUpGuns(base, cfg)

	wakes[1] = FindPiece("wake")
	local i = 1
	while FindPiece("wake" .. i) do
		wakes[#wakes + 1] = FindPiece("wake" .. i)
		i = i + 1
	end

	local debris, smoke = DebrisAndSmoke(base)
	if #debris > 1 then -- the hull itself stays behind as the wreck
		for k = #debris, 1, -1 do
			if debris[k] == base then table.remove(debris, k) end
		end
	end

	function script.Create()
		StartThread(common.SmokeUnit, smoke)
	end

	function script.StartMoving()
		StartThread(Bubbles)
	end

	function script.StopMoving()
		Signal(SIG_WAKE)
	end

	function script.Killed()
		common.ExplodePieces(debris)
		return 1 -- leave the wreck
	end
end
