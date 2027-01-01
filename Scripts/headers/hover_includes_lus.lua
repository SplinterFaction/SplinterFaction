--------------------------------------------------------------------------------
-- Everything a hover's script needs. A unit's script is then just
--
--     include("headers/hover_includes_lus.lua")
--     Hover({ weapons = { [1] = {}, [2] = {} }, aimspeed = 6 })
--
-- It finds the model's pieces by name. All but the base may be missing:
--
--   base                          root, the hull
--   fan1, fan2 ...                lift fans, turn about their own y all the time
--   prop1, prop2 ...              thrust props, turn about their own z: fast
--                                 while moving, idling when stopped
--   wake1, wake2 ...              the skirt corners, throw spray on water and
--                                 dust on land while moving
--   turretN barrelN slideN spinN flareN   guns, see gun_includes_lus.lua
--
-- The foam wake on water is not drawn here: the Ship Wakes GL4 widget lays it.
--
-- Hover(config) takes the options of SetUpGuns in gun_includes_lus.lua.
--------------------------------------------------------------------------------

common = include("headers/common_includes_lus.lua")
include("headers/gun_includes_lus.lua")

-- All rotors of a kind have the same blades, so they all turn the same way: with these signs the fans
-- push air down and the props push it astern. Much faster and the blades seem to turn backwards.
local FAN_SPEED  = math.rad(-600) -- per second
local PROP_IDLE  = math.rad(120)
local PROP_FULL  = math.rad(780)
local PROP_ACCEL = math.rad(20)   -- per frame
local SPRAY_EVERY = 33            -- milliseconds, one corner at a time
local SPRAY_WATER = "hoverspray"  -- Gamedata/explosions/hover.lua
local SPRAY_LAND  = "hoverdust"

local spGetGroundHeight = Spring.GetGroundHeight
local spGetUnitPosition = Spring.GetUnitPosition
local spGetUnitPiecePosDir = Spring.GetUnitPiecePosDir
local spSpawnCEG = Spring.SpawnCEG

-- name1, name2 ... as far as the model has them (a gap in the numbers is fine)
local function Pieces(name)
	local list = {}
	for i = 1, 4 do list[#list + 1] = FindPiece(name .. i) end
	return list
end

function Hover(cfg)
	cfg = cfg or {}
	local base = piece("base")
	SetUpGuns(base, cfg)

	local fans, props, wakes = Pieces("fan"), Pieces("prop"), Pieces("wake")
	local SIG_SPRAY = {}

	local debris, smoke = DebrisAndSmoke(base)
	if #debris > 1 then -- the hull itself stays behind as the wreck
		for k = #debris, 1, -1 do
			if debris[k] == base then table.remove(debris, k) end
		end
	end

	local function SpinProps(speed)
		for i = 1, #props do Spin(props[i], z_axis, speed, PROP_ACCEL) end
	end

	local function Spray()
		Signal(SIG_SPRAY)
		SetSignalMask(SIG_SPRAY)
		local i = 0
		while true do
			i = i % #wakes + 1
			local x, y, z = spGetUnitPiecePosDir(unitID, wakes[i])
			local ux, _, uz = spGetUnitPosition(unitID)
			local dx, dz = x - ux, z - uz -- blown outwards
			local len = math.max(math.sqrt(dx * dx + dz * dz), 1)
			dx, dz = dx / len, dz / len
			if spGetGroundHeight(x, z) < 0 then
				spSpawnCEG(SPRAY_WATER, x, 1, z, dx, 0.3, dz)
			else
				spSpawnCEG(SPRAY_LAND, x, y + 1, z, dx, 0.2, dz)
			end
			Sleep(SPRAY_EVERY)
		end
	end

	function script.Create()
		for i = 1, #fans do Spin(fans[i], y_axis, FAN_SPEED) end
		SpinProps(PROP_IDLE)
		StartThread(common.SmokeUnit, smoke)
	end

	function script.StartMoving()
		SpinProps(PROP_FULL)
		if #wakes > 0 then StartThread(Spray) end
	end

	function script.StopMoving()
		SpinProps(PROP_IDLE)
		Signal(SIG_SPRAY)
	end

	function script.Killed()
		common.ExplodePieces(debris)
		return 1 -- leave the wreck
	end
end
