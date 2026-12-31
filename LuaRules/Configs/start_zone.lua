--------------------------------------------------------------------------------
-- Start zones
--
-- A start spot is the middle of a zone: a player who has the spot may start
-- anywhere inside it.  This is the one test of whether a position will do,
-- used by the game (game_start_spots.lua) and by the placement screen
-- (gui_bastion_placement.lua), so both always agree.
--
--   ok = ZoneOK(spotX, spotZ, radius, x, z, voidWater)
--
-- A position will do when it is inside the zone, on the map, not too steep to
-- stand on, and on dry land (unless the spot itself is in the water, as on a
-- sea map).  On a voidwater map the ground around it must be solid as well.
--------------------------------------------------------------------------------

local MAX_SLOPE      = 0.12   -- 1 - normal.y; steeper than this is a cliff face
local EDGE           = 64     -- elmos kept clear of the map edge
local VOID_CLEARANCE = 48     -- elmos of solid ground needed around a start on a voidwater map

local function ZoneOK(spotX, spotZ, radius, x, z, voidWater)
	local dx, dz = x - spotX, z - spotZ
	if dx * dx + dz * dz > radius * radius then return false end
	if x < EDGE or z < EDGE or x > Game.mapSizeX - EDGE or z > Game.mapSizeZ - EDGE then return false end

	local h = Spring.GetGroundHeight(x, z)
	if voidWater then
		if h <= 0 then return false end
		for i = 0, 7 do
			local a = i / 8 * 2 * math.pi
			if Spring.GetGroundHeight(x + math.cos(a) * VOID_CLEARANCE, z + math.sin(a) * VOID_CLEARANCE) <= 0 then
				return false
			end
		end
	elseif h <= 0 and Spring.GetGroundHeight(spotX, spotZ) > 0 then
		return false
	end

	local _, ny = Spring.GetGroundNormal(x, z)
	if ny and 1 - ny > MAX_SLOPE then return false end
	return true
end

return ZoneOK
