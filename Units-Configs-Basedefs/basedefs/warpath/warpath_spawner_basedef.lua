--------------------------------------------------------------------------------
--  WARPATH game mode: what makes a land factory def into a spawner.
--
--  Included by Units/warpath/*.lua after the faction's own land factory
--  basedef has filled in `unitDef`, so the spawner looks and animates like
--  that factory. `rosterSource` is the factory's build list, `rosterAir` the air plant's.
--------------------------------------------------------------------------------

-- the roster: what the factory builds, minus what config.lua leaves out
local warpathCfg = VFS.Include("LuaRules/Gadgets/warpath/config.lua")
local roster, listed = {}, {}
local source = {}
for _, name in ipairs(rosterSource) do source[#source + 1] = name end
if warpathCfg.airInRoster and rosterAir then
	for _, name in ipairs(rosterAir) do source[#source + 1] = name end
end
for _, name in ipairs(source) do
	local keep = not listed[name]
	listed[name] = true
	for _, pattern in ipairs(warpathCfg.rosterExclude) do
		if name:find(pattern, 1, true) then keep = false end
	end
	if keep then roster[#roster + 1] = name end
end

unitDef.buildoptions    = roster
unitDef.buildPic        = buildPicture
unitDef.description     = [[Sends a wave of every unit in its roster. Lose it and you lose the game.]]
unitDef.maxDamage       = 40000
unitDef.buildCostMetal  = 5000
unitDef.idleAutoHeal    = 0
unitDef.autoHeal        = 0
unitDef.canBeAssisted   = false
unitDef.reclaimable     = false
unitDef.capturable      = false
unitDef.sightDistance   = 900

local cp = unitDef.customParams
cp.warpath_spawner   = "1"
cp.RequireTech       = nil
cp.unitrole          = "Warpath Spawner"
cp.buildmenucategory = "Production"
cp.unitguide         = "The Spawner is the heart of your side in Warpath. Its buttons do not build units: each click pays for a unit once and adds it to your roster, and every wave the Spawner sends one of each unit in the roster down the lane. Right click a button to take a unit back out for part of its price. A builder in the roster walks with the wave and reclaims the wrecks it passes, at a steep price. If the Spawner is destroyed, you lose."
