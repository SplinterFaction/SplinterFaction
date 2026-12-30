--------------------------------------------------------------------------------
--
--  What the map says about its weather, for the weather widgets
--  (gfx_timecyclesweathereffects_*.lua, gfx_snow.lua).
--
--  Map authors set it in mapinfo.lua. Every key is optional:
--
--    custom = {
--        weather = {
--            enabled = false,  -- no weather: the map keeps its own sun, light and fog
--            sun     = false,  -- the map keeps its own sun, light and sky, so it has
--                              -- no night. Rain and ground fog still come and go
--        },
--    },
--
--    local MW = VFS.Include("LuaUI/Widgets/Include/map_weather.lua")
--
--    MW.enabled, MW.sun         true unless the map says false
--
--------------------------------------------------------------------------------

local MW = {}

local ok, mapinfo = pcall(VFS.Include, "mapinfo.lua", nil, VFS.MAP)
local custom  = ok and type(mapinfo) == "table" and mapinfo.custom
local weather = type(custom) == "table" and custom.weather
if type(weather) ~= "table" then
	weather = {}
end

MW.enabled = weather.enabled ~= false
MW.sun     = weather.sun ~= false

return MW
