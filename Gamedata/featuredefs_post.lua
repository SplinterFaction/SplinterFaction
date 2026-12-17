--------------------------------------------------------------------------------
-- featuredefs_post.lua
-- Makes the wreck features of all units, then checks all features
--------------------------------------------------------------------------------

return function(featureDefs, unitDefs)

	-- STEP 1: a wreck for every unit that has a wreck model (Objects3D/<unit>_dead.s3o, listed in gamedata/wrecks.lua)
	-- The engine places it when the unit dies. Wrecks never block movement, shots or building.
	local wrecks = VFS.Include("gamedata/wrecks.lua")

	-- Share of the unit's cost that is left in its wreck. Every death leaves one now, so the cheap tiers leave less:
	-- it adds up to what the old "1 in 4 / 1 in 2 / always" chance of a 75% part gave on average.
	local valueShare = { tech0 = 0.1875, tech1 = 0.375, tech2 = 0.75, tech3 = 0.75, tech4 = 0.75 }

	for unitName, ud in pairs(unitDefs) do
		local model = wrecks.alias[unitName] or unitName
		local size  = wrecks.size[model]
		if size then
			local cp         = ud.customparams or {}
			local share      = valueShare[cp.requiretech or ""] or 0
			local corpseName = unitName .. "_dead"

			featureDefs[corpseName] = {
				description      = (ud.name or unitName) .. " Wreckage",
				category         = "corpses",
				object           = model .. "_dead.s3o",
				blocking         = false,
				upright          = false,
				floating         = false,
				footprintx       = math.max(1, math.floor(size[1] / 16 + 0.5)),
				footprintz       = math.max(1, math.floor(size[3] / 16 + 0.5)),
				height           = size[2],
				hitdensity       = 0,
				collisionvolumetype   = "box",
				collisionvolumescales = size[1] * 0.8 .. " " .. math.max(size[2], 6) .. " " .. size[3] * 0.8,
				damage           = math.max(1, math.floor((tonumber(ud.maxdamage) or 1000) * 0.5)),
				metal            = math.floor((tonumber(ud.buildcostmetal) or 0) * share),
				energy           = math.floor((tonumber(ud.buildcostenergy) or 0) * share),
				smoketime        = 300,
				reclaimable      = true,
				indestructible   = true,
				customparams     = {
					wreck         = "1",
					provide_cover = "0",
					normaltex     = "unittextures/" .. model .. "_dead_normal.dds",
				},
			}
			ud.corpse = corpseName
			cp.corpse = corpseName
			ud.customparams = cp
		else
			ud.corpse = nil
			if ud.customparams then ud.customparams.corpse = nil end
		end
	end

	-- STEP 2: Additional post-processing for *all* features
	local function isbool(x)   return (type(x) == 'boolean') end
	local function istable(x)  return (type(x) == 'table')   end
	local function isnumber(x) return (type(x) == 'number')  end
	local function isstring(x) return (type(x) == 'string')  end

	for name, fd in pairs(featureDefs) do

		--Cascading statements to catch any screwups
		if fd.metal then
			fd.mass = fd.metal
			if fd.energy then
				local totalFeatureValueInMetal
				local energyMetalWorth = 10
				totalFeatureValueInMetal = fd.metal + (fd.energy / energyMetalWorth)
				fd.mass = totalFeatureValueInMetal
			end
		end

		-- Ensure footprints are sane
		if fd.footprintZ == 0 or fd.footprintZ == nil then
			fd.footprintZ = 1
		end
		if fd.footprintX == 0 or fd.footprintX == nil then
			fd.footprintX = 1
		end

		-- Auto-unblock small features and vegetation
		if tonumber(fd.footprintX) <= 8 or tonumber(fd.footprintZ) <= 8 then
			local cat = string.lower(fd.category or "")
			if cat == "vegitation" or cat == "vegetation" then
				fd.blocking = false
				fd.customParams = fd.customParams or {}
				-- Optionally: fd.customParams.provide_cover = 1
			end
		end

		-- Default reclaim values if missing
		fd.metal  = tonumber(fd.metal)  or 1
		fd.energy = tonumber(fd.energy) or 1

		if fd.metal >= fd.energy or (fd.customparams and fd.customparams.wreck) then   -- wrecks: by metal only, like the old wreck parts
			fd.reclaimTime = fd.metal * 0.25
		else
			fd.reclaimTime = fd.energy * 0.25
		end

		-- Make the engine not crash if a model that the map references is missing
		local function isModelOK(fd)
			local specifiesModel = fd.object and (fd.object ~= "")

			-- explicitly modelless (geo etc)
			if fd.drawtype == -1 and not specifiesModel then
				return true
			end

			-- implicitly modelless
			if not fd.drawtype and not specifiesModel then
				return true
			end

			-- explicitly specified to use a model, but doesn't provide one (gigachad.jpg)
			if fd.drawtype == 0
					and not specifiesModel then
				return false
			end

			-- old tree renderer removed from engine
			if tonumber(fd.drawtype or 0) > 0 then
				return false
			end

			local modelPath = "objects3d/" .. fd.object
			return VFS.FileExists(modelPath          , VFS.ZIP)
					or VFS.FileExists(modelPath .. ".3do", VFS.ZIP)
		end

		for name, def in pairs(featureDefs) do
			if not isModelOK(def) then
				Spring.Log("featuredefs_post.lua", LOG.WARNING, "Removing feature def", name, "for having invalid model that would crash the engine", def.object)
				featureDefs[name] = nil
			end
		end

	end
end