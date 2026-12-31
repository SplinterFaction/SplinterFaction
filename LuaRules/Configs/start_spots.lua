--------------------------------------------------------------------------------
-- Start spot settings for single maps
--
-- game_start_spots.lua works out where a map is divided and where players may
-- start.  A map it gets wrong can be given its own settings here, keyed by the
-- map's name in lower case.  Every field is optional:
--
--   divide = "lr"      two sides are split left / right
--            "tb"      top / bottom
--            "d1"      along the diagonal from top left to bottom right
--            "d2"      along the diagonal from top right to bottom left
--   spots  = { {x = 1000, z = 2000}, ... }
--                      used in place of the start positions in the map's mapinfo
--   extras = false     no spots are invented beyond one per player
--
-- Example:
--   ["some map v2"] = { divide = "tb" },
--------------------------------------------------------------------------------

return {
}
