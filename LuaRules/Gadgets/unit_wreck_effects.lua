function gadget:GetInfo()
	return {
		name    = "Wreck Effects",
		desc    = "Fire for units that died of heat, bubbles for sinking ships and hovers. The wrecks themselves are made by the engine (see Gamedata/featuredefs_post.lua)",
		author  = "",
		date    = "2026-12-17",
		license = "Public domain",
		layer   = 0,
		enabled = true
	}
end

if not gadgetHandler:IsSyncedCode() then return end

-- A unit that burnt out leaves all of its value, not just the share set in featuredefs_post.lua
local HEAT_VALUE = 1

local BUBBLE_PERIOD = 30

local heatSize = { tech0 = "small", tech1 = "small", tech2 = "medium", tech3 = "large", tech4 = "huge" }
local heatFire = { tech0 = "t1",    tech1 = "t1",    tech2 = "t2",     tech3 = "t3",    tech4 = "t4" }

local canSink     = {}   -- featureDefID -> true: wrecks of ships and hovers
local corpseOf    = {}   -- unitDefID -> featureDefID
local sinking     = {}   -- featureID -> last height
local burnt       = {}   -- wrecks to come: { def, x, z, metal, energy, frame }

function gadget:Initialize()
	for unitDefID, ud in pairs(UnitDefs) do
		local fd = ud.corpse and FeatureDefNames[ud.corpse:lower()]
		if fd then
			corpseOf[unitDefID] = fd.id
			local unittype = ud.customParams.unittype
			if unittype == "ship" or unittype == "hover" then canSink[fd.id] = true end
		end
	end
end

function gadget:UnitDestroyed(unitID, unitDefID)
	if Spring.GetUnitRulesParam(unitID, "killedByHeat") ~= 1 then return end
	if Spring.GetUnitIsBeingBuilt(unitID) then return end

	local ud = UnitDefs[unitDefID]
	local x, y, z = Spring.GetUnitPosition(unitID)
	local tech = ud.customParams.requiretech
	if heatSize[tech] then
		Spring.SpawnCEG("genericunitexplosion-heatdeath-" .. heatSize[tech], x, y, z, 0, 0, 0)
		Spring.SpawnCEG("heatdeath-fire-" .. heatFire[tech], x, y + 10, z, 0, 0, 0)
	end
	if corpseOf[unitDefID] then
		burnt[#burnt + 1] = { def = corpseOf[unitDefID], x = x, z = z, metal = ud.metalCost * HEAT_VALUE, energy = ud.energyCost * HEAT_VALUE, frame = Spring.GetGameFrame() }
	end
end

function gadget:FeatureCreated(featureID)
	local defID = Spring.GetFeatureDefID(featureID)
	local x, _, z = Spring.GetFeaturePosition(featureID)
	if canSink[defID] and Spring.GetGroundHeight(x, z) < 0 then sinking[featureID] = math.huge end -- a hover that died on land just lies there
	if #burnt == 0 then return end
	for i = #burnt, 1, -1 do
		local b = burnt[i]
		if b.def == defID and math.abs(b.x - x) < 40 and math.abs(b.z - z) < 40 then
			Spring.SetFeatureResources(featureID, b.metal, b.energy, math.max(1, b.metal * 0.25), 1, b.metal, b.energy)
			table.remove(burnt, i)
			return
		end
	end
end

function gadget:FeatureDestroyed(featureID)
	sinking[featureID] = nil
end

function gadget:GameFrame(n)
	if n % BUBBLE_PERIOD ~= 0 then return end
	for featureID, last in pairs(sinking) do
		local x, y, z = Spring.GetFeaturePosition(featureID)
		if not y or last - y < 0.5 and y < 0 then
			sinking[featureID] = nil      -- gone, or lying on the sea floor
		else
			sinking[featureID] = y
			if y < 0 then Spring.SpawnCEG("bubblesunderwater", x, y, z, 0, 1, 0) end
		end
	end
	for i = #burnt, 1, -1 do
		if burnt[i].frame < n - 90 then table.remove(burnt, i) end
	end
end
