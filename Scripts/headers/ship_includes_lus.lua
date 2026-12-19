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
--
-- The wake is not drawn here: the Ship Wakes GL4 widget lays foam behind every
-- unit with a ship move class, sized from its model.
--
-- Ship(config) takes the options of SetUpGuns in gun_includes_lus.lua.
--------------------------------------------------------------------------------

common = include("headers/common_includes_lus.lua")
include("headers/gun_includes_lus.lua")

function Ship(cfg)
	cfg = cfg or {}
	local base = piece("base")
	SetUpGuns(base, cfg)

	local debris, smoke = DebrisAndSmoke(base)
	if #debris > 1 then -- the hull itself stays behind as the wreck
		for k = #debris, 1, -1 do
			if debris[k] == base then table.remove(debris, k) end
		end
	end

	function script.Create()
		StartThread(common.SmokeUnit, smoke)
	end

	function script.Killed()
		common.ExplodePieces(debris)
		return 1 -- leave the wreck
	end
end
