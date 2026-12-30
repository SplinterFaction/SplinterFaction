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
--            mask    = "maps/weather_mask.png",
--                              -- a picture of the whole map, north at the top:
--                              -- weather where it is white, none where it is black
--        },
--    },
--
--    local MW = VFS.Include("LuaUI/Widgets/Include/map_weather.lua")
--
--    MW.enabled, MW.sun         true unless the map says false
--    MW.mask                    the mask as a texture name, or nil
--    MW.glsl                    WeatherAt(xz) and WeatherBehind(clip position) for a
--                               compatibility profile shader: 1 = weather, 0 = none
--    MW.ndcZ                    GLSL for the clip space z of a depth value called z
--    MW.BindMask(), MW.UnbindMask()
--                               around drawing with WeatherBehind, in DrawWorld
--    MW.uniformInt              the texture units of MW.glsl, for gl.CreateShader
--    MW.Shutdown()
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

if type(weather.mask) == "string" then
	if VFS.FileExists(weather.mask, VFS.MAP) then
		MW.mask = ":lc:" .. weather.mask -- linear, clamped
	else
		Spring.Echo("[Map Weather] mask not found in the map: " .. weather.mask)
	end
end

local MASK_UNIT, DEPTH_UNIT = 1, 2
MW.uniformInt = { weatherMask = MASK_UNIT, sceneDepth = DEPTH_UNIT }

-- the engine uses a 0..1 clip-space depth where the driver allows it
MW.ndcZ = (Platform and Platform.glSupportClipSpaceControl) and "z" or "(z * 2.0 - 1.0)"

if MW.mask then
	-- WeatherBehind looks up the spot of the map that is seen behind a particle,
	-- not the one under it: from up high most of the rain in front of a roofed
	-- area falls beside it
	MW.glsl = string.format([[
uniform sampler2D weatherMask;
uniform sampler2D sceneDepth;

float WeatherAt(vec2 xz)
{
	return texture2D(weatherMask, xz / vec2(%.1f, %.1f)).r;
}

float WeatherBehind(vec4 clip)
{
	if (clip.w <= 0.0) return 1.0;
	vec2  ndc = clip.xy / clip.w;
	float z   = texture2D(sceneDepth, ndc * 0.5 + 0.5).r;
	vec4  p   = gl_ModelViewProjectionMatrixInverse * vec4(ndc, %s, 1.0);
	return WeatherAt(p.xz / p.w);
}
]], Game.mapSizeX, Game.mapSizeZ, MW.ndcZ)
else
	MW.glsl = [[
float WeatherAt(vec2 xz) { return 1.0; }
float WeatherBehind(vec4 clip) { return 1.0; }
]]
end

local GL_DEPTH_COMPONENT24 = 0x81A6
local depthTexture
local width, height

function MW.BindMask()
	if not MW.mask then return end
	local vsx, vsy, vpx, vpy = Spring.GetViewGeometry()
	if vsx ~= width or vsy ~= height then
		MW.Shutdown()
		width, height = vsx, vsy
		depthTexture = gl.CreateTexture(vsx, vsy, {
			format     = GL_DEPTH_COMPONENT24,
			min_filter = GL.NEAREST,
			mag_filter = GL.NEAREST,
			wrap_s     = GL.CLAMP_TO_EDGE,
			wrap_t     = GL.CLAMP_TO_EDGE,
		})
	end
	if not depthTexture then return end
	gl.CopyToTexture(depthTexture, 0, 0, vpx, vpy, vsx, vsy)
	gl.Texture(0, false)
	gl.Texture(MASK_UNIT, MW.mask)
	gl.Texture(DEPTH_UNIT, depthTexture)
end

function MW.UnbindMask()
	if not MW.mask then return end
	gl.Texture(MASK_UNIT, false)
	gl.Texture(DEPTH_UNIT, false)
end

function MW.Shutdown()
	if depthTexture then
		gl.DeleteTexture(depthTexture)
		depthTexture = nil
	end
end

return MW
