--------------------------------------------------------------------------------
--  WARPATH game mode: changes to unit defs, made only when the mode is on.
--
--  Included from the end of unitdefs_post.lua. Keys are lower case here.
--
--  A builder in a spawner's roster is given the price from the mode's config
--  as its real metal cost, so the build menu and every tooltip show what the
--  player pays. Its normal cost is kept in customparams.warpath_real_cost for
--  the mode's bounty and wreck sums.
--------------------------------------------------------------------------------

local modOptions = Spring.GetModOptions and Spring.GetModOptions() or {}
local on = modOptions.warpath
if not (on == "1" or on == 1 or on == true or on == "true" or on == "enabled") then
	return
end

local cfg = VFS.Include("LuaRules/Gadgets/warpath/config.lua")
if not cfg.builderPrice then return end

for _, spawner in pairs(UnitDefs) do
	if spawner.customparams and spawner.customparams.warpath_spawner then
		for _, name in pairs(spawner.buildoptions or {}) do
			local ud = UnitDefs[name]
			if ud and ud.builder and not (ud.customparams and ud.customparams.iscommander)
					and not (ud.customparams and ud.customparams.warpath_real_cost) then
				ud.customparams = ud.customparams or {}
				ud.customparams.warpath_real_cost = ud.buildcostmetal or 0
				ud.buildcostmetal = cfg.builderPrice
			end
		end
	end
end
