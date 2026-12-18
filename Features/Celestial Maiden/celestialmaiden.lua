-- Wreckage of the Celestial Maiden, for dressing the crash sites (written by sfkit/maidenship.py).
-- Place with Spring.CreateFeature("maiden_hull1", x, y, z, heading) or in a map's feature list; turn them freely.
-- They can't be reclaimed or destroyed. The big pieces block movement over about the middle half of their size;
-- set the last value to false for a piece that units should walk through.
-- name = { description, width, height, length (elmos), blocks movement }
local pieces = {
	maiden_hull1     = { "Hull section", 396, 70, 384, true },
	maiden_hull2     = { "Hull section", 393, 95, 333, true },
	maiden_engine    = { "Engine block", 306, 90, 274, true },
	maiden_bow       = { "Prow", 223, 90, 295, true },
	maiden_bridge    = { "Observation deck", 249, 43, 157, true },
	maiden_spine     = { "Keel truss", 107, 45, 374, true },
	maiden_tank      = { "Reaction mass tanks", 238, 50, 225, true },
	maiden_array     = { "Antenna array", 301, 53, 149, false },
	maiden_scrap1    = { "Scattered wreckage", 193, 18, 181, false },
	maiden_scrap2    = { "Scattered wreckage", 180, 18, 174, false },
	maiden_scrap3    = { "Scattered wreckage", 210, 17, 192, false },
	maiden_recorder  = { "Flight recorder", 36, 27, 65, false },
}

local defs = {}
for name, p in pairs(pieces) do
	local desc, w, h, l, blocking = p[1], p[2], p[3], p[4], p[5]
	local k = blocking and 0.5 or 1          -- the torn outline is mostly gaps: block only the middle
	defs[name] = {
		name             = name,
		description      = "Wreckage of the Celestial Maiden: " .. desc,
		category         = "celestialmaiden",
		object           = name .. ".s3o",
		blocking         = blocking,
		upright          = false,
		floating         = false,
		footprintx       = math.max(1, math.floor(w * k / 16 + 0.5)),
		footprintz       = math.max(1, math.floor(l * k / 16 + 0.5)),
		height           = h,
		hitdensity       = 0,
		collisionvolumetype   = "box",
		collisionvolumescales = w * 0.7 .. " " .. math.max(h, 6) .. " " .. l * 0.7,
		collisionvolumeoffsets = "0 " .. h * 0.5 .. " 0",
		damage           = 100000,
		metal            = 0,
		energy           = 0,
		reclaimable      = false,
		autoreclaimable  = false,
		indestructible   = true,
		smoketime        = 0,
		customparams     = {
			provide_cover = "0",
			normaltex     = "unittextures/" .. name .. "_normal.dds",
		},
	}
end
return lowerkeys(defs)
