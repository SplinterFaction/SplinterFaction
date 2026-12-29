--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
--
--  file:    luarules/configs/simpleai/behaviors/b_navy.lua
--  brief:   Navy behavior for the SimpleAI gadget. Owns the team's ships and
--           submarines (ctx.IsNaval) and everything about having them:
--
--           SEA       Whether the team has a sea at all: open water (lib.SEA,
--                     deep enough for every ship) of some size within
--                     NAV.PORT_RANGE of home. Looked up once.
--           TARGETS   What ships could do there, recounted every NAV.ASSESS
--                     frames: enemy ships and submarines on that water, and
--                     enemy buildings and commanders on it or within
--                     NAV.STRIKE of it. A team with a sea and nothing to
--                     shoot at from it builds no navy.
--           FACTORY   services.Navy.FactorySite: the construction behavior
--                     asks it whenever it is about to add a factory, and
--                     builds a Sea Factory at the site returned instead. The
--                     site is open water near home with a clear run in front
--                     of the yard. (Sea Factories are never picked by the
--                     ordinary factory rungs, which put them anywhere the
--                     engine allowed and then marched the ships to the land
--                     army's staging point.)
--           FLEET     Ships gather on the water in front of the Sea Factory.
--                     When enough have gathered to face the enemy's navy they
--                     set out together at the nearest target, move on to the
--                     next when it is gone, and come home when the fleet is
--                     broken or there is nothing left. Enemy ships that come
--                     near the port are met by whatever is gathered. Hurt
--                     ships pull back to the port (same rule as the army).
--
--           What ships a Sea Factory trains is decided where every factory's
--           queue is (b_construction): the team's combat list, by weight.
--
--           REBUILD   A team that loses its last Sea Factory builds another
--                     at once (construction rung 5n), outside the ordinary
--                     limits on adding factories.
--           SEA LOST  ...unless the enemy's navy holds the water: the team
--                     has no Sea Factory and the enemy's ships on its sea are
--                     worth NAV.LOST_NAVY or more (and NAV.LOST_RATIO x its
--                     own). A yard laid down under their guns is thrown away,
--                     so the team answers from the air instead: it gets an
--                     Air Plant if it has none, its Air Plants train bombers
--                     and torpedo bombers (lib.SeaStrikeWeight), and those
--                     go for the enemy's ships. When the enemy's navy is
--                     down to NAV.REGAIN of that, the sea is the team's to
--                     take again and the Sea Factory is rebuilt.
--                     Torpedo bombers are this behavior's units; bombers
--                     stay b_combat's, which asks Navy.StrikeTarget.
--
--           WATER START  A team that starts mostly surrounded by water
--                     (NAV.WATER_START of the ground within NAV.WATER_R of
--                     home), or on a map that is mostly water (NAV.WATER_MAP),
--                     or whose army cannot walk to the enemy's base,
--                     needs ships whatever the targets look like: its navy
--                     is wanted at once and its first Sea Factory follows
--                     its first land factory (rung 5n), a second one sooner.
--
--           PLAN      Navy.Plan: which kind of factory comes first, and
--                     whether land factories are any use. Read once, when the
--                     map survey is done and an enemy has been seen:
--                       the army can walk (or wade) to the enemy: land first,
--                         unless NAV.WATER_FIRST of the ground near home is
--                         water, then a Sea Factory first;
--                       it cannot: no land factories at all. A Sea Factory
--                         first if the team has a sea, otherwise an Air Plant.
--                     The first factory's builders are then construction
--                     ships or air engineers (b_construction uses both).
--                     Whatever kind comes first, one that finds no site
--                     (NAV.FIRST_TRIES) gives way to the next kind in turn.
--
--  license: GNU GPL, v2 or later
--
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

return function(ctx, lib, cfg, services)

	local NAV = {
		PORT_RANGE   = 2600,     -- open water this close to home counts as the team's sea
		MIN_AREA     = 3000000,  -- ...if it is at least this big (square elmos; about 1700 x 1700)
		STRIKE       = 600,      -- enemy buildings within this of the water are targets
		ASSESS       = 600,      -- frames between recounts of the targets (~20s)
		MAX_TARGETS  = 120,
		WANT_TARGETS = 3,        -- a navy is worth having with this many targets (or any enemy ship)
		PROSPECT     = 1500,     -- ...or with the enemy's base this close to the water

		WATER_R      = 2000,     -- the ground this close to home decides a water start
		WATER_START  = 0.33,     -- ...when this share of it is under water
		WATER_FIRST  = 0.50,     -- ...and a Sea Factory comes FIRST when this share is
		PLAN_WAIT    = 450,      -- frames the first factory waits for the plan (~15s)
		FIRST_TRIES  = 3,        -- failed tries at the first factory's kind before the next kind gets its turn...
		FIRST_GIVE_UP = 600,     -- ...and frames since the first of them (~20s)
		WATER_MAP    = 0.50,     -- ...or when this share of the whole map is
		URGENT_LAND_FIRST = 1,   -- as LAND_FIRST and SECOND_AT, for a team that needs ships (see WATER START)
		URGENT_SECOND_AT  = 3,
		LAND_FIRST   = 2,        -- land factories a team has before its first Sea Factory
		SECOND_AT    = 5,        -- factories (all kinds) a team has before a second Sea Factory
		SECOND_NEED  = 12,       -- ...which also takes this many targets, or an enemy navy worth SECOND_NAVY
		SECOND_NAVY  = 3000,
		ORDER_HOLD   = 1200,     -- frames after ordering a Sea Factory before another may be ordered (~40s)
		SITE_RANGE   = 1400,     -- sites are looked for this far around the water nearest home
		SITE_STEP    = 96,
		SITE_MARGIN  = 48,       -- open water this far beyond the yard's edges
		SITE_RUN     = 320,      -- ...and this far in front of it
		SITE_APART   = 520,      -- between two Sea Factories
		SITE_RETRY   = 900,      -- frames between searches that found nothing

		MUSTER_OUT   = 430,      -- the fleet gathers this far in front of the Sea Factory
		MUSTER_R     = 750,      -- a ship this close to the gathering point has gathered
		DEFEND_R     = 1800,     -- enemy ships this close to it are met at once
		LAUNCH_COUNT = 4,        -- ships that must have gathered (adaptive: the muster size knob)
		LAUNCH_RATIO = 0.8,      -- ...worth this x the enemy's navy
		PATIENCE     = 5400,     -- frames (~3 min) a smaller fleet waits before going anyway
		PATIENCE_MIN = 2,        -- ...with at least this many ships
		PATIENCE_RATIO = 0.5,    -- ...worth this x the enemy's navy
		REGROUP      = 600,      -- frames after a fleet comes home before the next sets out
		BREAK        = 0.35,     -- a fleet down to this share of what it set out with comes home
		STALL        = 900,      -- frames a fleet may sit at a target without hurting it (~30s)...
		STALL_NEAR   = 700,      -- ...counted while it is this close to where it fights from
		SKIP_FOR     = 5400,     -- ...after which that target is left alone this long (~3 min)
		RETARGET     = 300,      -- frames between looks for a better target while out
		REINFORCE    = 0.6,      -- gathered ships join a fleet that still has this share of its value

		LOST_NAVY    = 2500,     -- with no Sea Factory, an enemy navy worth this on the team's sea holds it...
		LOST_RATIO   = 2.0,      -- ...if it is also worth this x the team's own ships
		REGAIN       = 0.5,      -- the sea is the team's to take again when their navy is down to this share of that
		AIR_HOLD     = 1800,     -- frames after ordering an Air Plant before another may be ordered (~1 min)
		STRIKE_HOME  = 900,      -- torpedo bombers with nothing to sink wait this close to home

		RETREAT_ENTER   = 0.50,  -- as b_combat: effective hp that sends a ship home
		RETREAT_EXIT    = 0.75,
		RETREAT_TIMEOUT = 750,
	}

	local IsNaval      = ctx.IsNaval
	local IsTorpBomber = ctx.IsTorpBomber or {}
	local IsCommander  = ctx.IsCommander
	local ShieldMax    = ctx.ShieldMax
	local Retreating   = ctx.retreat
	local gaiaTeamID   = cfg.gaiaTeamID

	local seaFactoryDef = {}   -- [defID] = true
	for defID, ud in pairs(UnitDefs) do
		if cfg.SEA_FACTORY_NAMES[ud.name] then seaFactoryDef[defID] = true end
		if cfg.AIR_FACTORY_NAMES[ud.name] then seaFactoryDef[defID] = false end   -- false: an Air Plant (counted for the air answer)
	end

	-- build facing -> the direction a factory's yard opens to
	local FACING = { [0] = { 0, 1 }, [1] = { 1, 0 }, [2] = { 0, -1 }, [3] = { -1, 0 } }

	local team = {}   -- [teamID] = the team's naval state (see NewTeam)
	local function NewTeam()
		return {
			sea      = nil,    -- body of water (lib.SEA), false = none, nil = not looked up yet
			port     = nil,    -- { x, z } open water nearest home
			targets  = {},     -- { uid, x, z, wx, wz, d, naval, value } what ships can get at
			enemyNavy = 0,     -- metal value of the enemy's ships on this sea
			wanted   = false,  -- is a navy worth having (sticks once true)
			assessedAt = -1e9,
			seaFacs  = 0,      -- Sea Factories the team has (building ones included)
			facPos   = {},     -- their positions { x, z }
			site     = nil,    -- { x, y, z, facing } where the next one goes
			siteRetry = 0,
			orderedAt = -1e9,
			muster   = nil,    -- { x, y, z } where the fleet gathers
			musterFac = nil,   -- the factory it was worked out from
			wave     = nil,    -- { members = {[uid]=true}, start =, target =, scan = } the fleet that is out
			endedAt  = -1e9,
			waitSince = nil,   -- frame ships began waiting at the gathering point
			defend   = nil,    -- an enemy ship near the port
			skip     = {},     -- [uid] = frame until which a target the fleet could not hurt is passed over
			now      = 0,
			gathered = {},     -- scratch: ready ships at the gathering point this tick
			plan     = nil,    -- "land" | "sea" | "air": the first factory (nil = not read yet)
			firstIdx = 1,      -- which kind of FIRST_ORDER[plan] is being tried for the first factory
			firstFails = 0,
			firstFailAt = nil,
			landUseless = false, -- the army cannot walk to the enemy
			urgent   = false,  -- water start, or the enemy cannot be walked to: ships come first
			waterShare = nil,  -- share of the ground near home that is under water
			hadFac   = false,  -- has the team ever had a Sea Factory
			lost     = false,  -- the enemy's navy holds the team's sea (see SEA LOST above)
			shipValue = 0,     -- metal value of the team's own ships
			airFacs  = 0,      -- Air Plants the team has (building ones included)
			airOrderedAt = -1e9,
		}
	end

	-- The first factory: the kinds in the order they are tried, by plan.
	local FIRST_ORDER = { land = { "land", "sea", "air" }, sea = { "sea", "air", "land" }, air = { "air", "sea", "land" } }
	local function FirstKind(T)
		local order = FIRST_ORDER[T.plan or "land"]
		for step = 0, 2 do
			local kind = order[(T.firstIdx - 1 + step) % 3 + 1]
			if not ((kind == "land" and T.landUseless) or (kind == "sea" and not T.sea)) then return kind end
		end
		return "air"
	end

	local function Log(teamID, text)
		if GG.Recorder and GG.Recorder.Log then GG.Recorder.Log(teamID, "navy", text) end
		Spring.Echo(("[SimpleAI] navy: team %d %s"):format(teamID, text))
	end

	local function Alive(uid)
		return uid and Spring.ValidUnitID(uid) and not Spring.GetUnitIsDead(uid)
	end

	--------------------------------------------------------------------------
	-- SEA and TARGETS
	--------------------------------------------------------------------------
	-- ---- PLAN: which factory first, and are land factories any use ----
	local function ReadPlan(T, teamID, tick, home)
		if T.plan or not (lib.REACH and lib.REACH.ready) then return end
		-- the nearest enemy commander or building, and one of our own walkers
		local ex, ez, ed, walker
		local all = tick.allUnits
		for i = 1, #all do
			local uid = all[i]
			local ut  = Spring.GetUnitTeam(uid)
			local d   = Spring.GetUnitDefID(uid)
			local ud  = d and UnitDefs[d]
			if ud and ut == teamID then
				if IsCommander[d] and not walker then walker = d end
			elseif ud and ut and ut ~= gaiaTeamID and not Spring.AreTeamsAllied(teamID, ut) and (ud.isBuilding or IsCommander[d]) then
				local x, _, z = Spring.GetUnitPosition(uid)
				local dd = (x - home.x) ^ 2 + (z - home.z) ^ 2
				if not ed or dd < ed then ex, ez, ed = x, z, dd end
			end
		end
		if ex and walker then
			local canWalk = lib.Reachable(teamID, walker, ex, ez, 400)
			if not canWalk then
				T.landUseless, T.urgent, T.wanted = true, true, true
				T.plan = "sea"
			elseif (T.waterShare or 0) >= NAV.WATER_FIRST then
				T.plan = "sea"
			else
				T.plan = "land"
			end
			T.planAt = tick.frame
			Log(teamID, ("plan=%s;walk=%s;watershare=%d%%"):format(T.plan, tostring(canWalk), (T.waterShare or 0) * 100))
		end
	end

	local function Assess(T, teamID, tick)
		local home = ctx.home[teamID]
		if not home or not lib.SeaReady() then return end
		T.assessedAt = tick.frame
		if T.sea == nil then
			local body, d, x, z = lib.SeaNear(home.x, home.z, NAV.PORT_RANGE, nil, NAV.MIN_AREA)
			T.sea = body or false
			if body then
				T.port = { x = x, z = z }
				Log(teamID, ("sea=%d;area=%d;fromhome=%d"):format(body, lib.SeaArea(body), d))
			else
				Log(teamID, "sea=none")
			end
		end
		if not T.sea then
			ReadPlan(T, teamID, tick, home)   -- no sea: still, can the army walk to the enemy
			return
		end

		-- ---- does the team need ships whatever there is to shoot at ----
		if T.waterShare == nil then
			local wet, all = 0, 0
			for dz = -NAV.WATER_R, NAV.WATER_R, 160 do
				for dx = -NAV.WATER_R, NAV.WATER_R, 160 do
					local x, z = home.x + dx, home.z + dz
					if dx * dx + dz * dz <= NAV.WATER_R * NAV.WATER_R and x > 0 and z > 0 and x < Game.mapSizeX and z < Game.mapSizeZ then
						all = all + 1
						if Spring.GetGroundHeight(x, z) < -20 then wet = wet + 1 end
					end
				end
			end
			T.waterShare = all > 0 and wet / all or 0
			if not NAV.mapShare then
				local mw, ma = 0, 0
				for z = 128, Game.mapSizeZ - 1, 256 do
					for x = 128, Game.mapSizeX - 1, 256 do
						ma = ma + 1
						if Spring.GetGroundHeight(x, z) < -20 then mw = mw + 1 end
					end
				end
				NAV.mapShare = ma > 0 and mw / ma or 0
			end
			Log(teamID, ("watershare=%d%%;map=%d%%"):format(T.waterShare * 100, NAV.mapShare * 100))
			if T.waterShare >= NAV.WATER_START or NAV.mapShare >= NAV.WATER_MAP then
				T.urgent, T.wanted = true, true
				Log(teamID, "urgent;why=" .. (T.waterShare >= NAV.WATER_START and "water start" or "water map"))
			end
		end
		if not T.urgent then
			local base = ctx.intel.enemyBase[teamID]
			if base and lib.ArmyReachable and not lib.ArmyReachable(teamID, base.x, base.z) then
				T.urgent, T.wanted = true, true
				Log(teamID, "urgent;why=enemy across water")
			end
		end

		local targets, enemyNavy = {}, 0
		local all = tick.allUnits
		for i = 1, #all do
			local uid = all[i]
			local ut  = Spring.GetUnitTeam(uid)
			if ut and ut ~= teamID and ut ~= gaiaTeamID and not Spring.AreTeamsAllied(teamID, ut) then
				local d  = Spring.GetUnitDefID(uid)
				local ud = d and UnitDefs[d]
				if ud and (IsNaval[d] or ud.isBuilding or IsCommander[d]) then
					local x, _, z = Spring.GetUnitPosition(uid)
					local dist, wx, wz = lib.SeaProbe(x, z, NAV.STRIKE, T.sea)
					if dist then
						if IsNaval[d] then enemyNavy = enemyNavy + (ud.metalCost or 0) end
						if #targets < NAV.MAX_TARGETS then
							targets[#targets + 1] = { uid = uid, x = x, z = z, wx = wx, wz = wz, d = dist,
							                          naval = IsNaval[d] or false, value = ud.metalCost or 0 }
						end
					end
				end
			end
		end
		T.targets, T.enemyNavy = targets, enemyNavy

		ReadPlan(T, teamID, tick, home)

		if not T.wanted then
			local why
			if enemyNavy > 0 then why = "enemy navy"
			elseif #targets >= NAV.WANT_TARGETS then why = "targets"
			else
				local base = ctx.intel.enemyBase[teamID]
				if base and lib.SeaProbe(base.x, base.z, NAV.PROSPECT, T.sea, 250) then why = "enemy base by the sea" end
			end
			if why then
				T.wanted = true
				Log(teamID, ("wanted;why=%s;targets=%d;enemynavy=%d"):format(why, #targets, enemyNavy))
			end
		end
	end

	-- The best target for ships at (fromX, fromZ): near, and preferably a
	-- ship or something standing in the water itself (torpedoes cannot leave
	-- it, and guns reach further at a target on the shoreline than inland).
	local function PickTarget(T, fromX, fromZ)
		local best, bestScore
		for i = 1, #T.targets do
			local t = T.targets[i]
			if Alive(t.uid) and (T.skip[t.uid] or 0) <= T.now then
				local dx, dz = t.wx - fromX, t.wz - fromZ
				local score = math.sqrt(dx * dx + dz * dz) + 200
				if t.naval then score = score * 0.6 end
				if t.d > 0 then score = score * (1 + t.d / NAV.STRIKE) else score = score * 0.8 end
				if not best or score < bestScore then best, bestScore = t, score end
			end
		end
		return best
	end

	--------------------------------------------------------------------------
	-- FACTORY
	--------------------------------------------------------------------------
	local function WantedFactories(T, teamID)
		if not T.sea or T.lost then return 0 end
		-- the team's first factory, when a Sea Factory is its turn (wanted or not: it is that or nothing)
		if T.plan and FirstKind(T) == "sea" and (ctx.counters.factories[teamID] or 0) == 0 then return 1 end
		if not T.wanted then return 0 end
		if T.hadFac and T.seaFacs == 0 then return 1 end   -- the one it lost
		if T.landUseless then
			-- ships and aircraft are all there is: a Sea Factory first, then one for every two factories
			return math.min(3, 1 + math.floor((ctx.counters.factories[teamID] or 0) / 2))
		end
		if T.urgent then
			if (ctx.counters.factories[teamID] or 0) < NAV.URGENT_LAND_FIRST then return 0 end
		elseif (ctx.counters.landFactories[teamID] or 0) < NAV.LAND_FIRST then
			return 0
		end
		if (ctx.counters.factories[teamID] or 0) >= (T.urgent and NAV.URGENT_SECOND_AT or NAV.SECOND_AT)
				and (T.urgent or #T.targets >= NAV.SECOND_NEED or T.enemyNavy >= NAV.SECOND_NAVY) then
			return 2
		end
		return 1
	end

	-- Open water near home where a Sea Factory fits, with a clear run in
	-- front of its yard: the candidate nearest home that the engine accepts.
	local function FindSite(T, teamID, defID, builderDefID)
		local home, port, sea = ctx.home[teamID], T.port, T.sea
		local ud   = UnitDefs[defID]
		local half = math.max(ud.xsize or 8, ud.zsize or 8) * 4          -- footprint squares are 8 elmos
		local edge = half + NAV.SITE_MARGIN
		local range2 = NAV.SITE_RANGE * NAV.SITE_RANGE
		local apart2 = NAV.SITE_APART * NAV.SITE_APART
		local best, bestScore
		for dz = -NAV.SITE_RANGE, NAV.SITE_RANGE, NAV.SITE_STEP do
			for dx = -NAV.SITE_RANGE, NAV.SITE_RANGE, NAV.SITE_STEP do
				if dx * dx + dz * dz <= range2 then
					local x = math.floor((port.x + dx) / 16 + 0.5) * 16
					local z = math.floor((port.z + dz) / 16 + 0.5) * 16
					local score = (x - home.x) ^ 2 + (z - home.z) ^ 2
					if (not best or score < bestScore)
							and lib.SeaAt(x, z) == sea
							and lib.SeaAt(x - edge, z - edge) == sea and lib.SeaAt(x + edge, z - edge) == sea
							and lib.SeaAt(x - edge, z + edge) == sea and lib.SeaAt(x + edge, z + edge) == sea then
						local clear = true
						for i = 1, #T.facPos do
							local f = T.facPos[i]
							if (f.x - x) ^ 2 + (f.z - z) ^ 2 < apart2 then clear = false; break end
						end
						-- the yard opens to the side with the longest run of open water
						local facing, run = nil, 0
						if clear then
							for f = 0, 3 do
								local dir, r = FACING[f], 0
								for out = half + 80, half + 880, 80 do
									if lib.SeaAt(x + dir[1] * out, z + dir[2] * out) ~= sea then break end
									r = out - half
								end
								if r > run then facing, run = f, r end
							end
						end
						if facing and run >= NAV.SITE_RUN then
							local y = Spring.GetGroundHeight(x, z)
							if Spring.TestBuildOrder(defID, x, y, z, facing) == 2
									and (not lib.Reachable or lib.Reachable(teamID, builderDefID, x, z, 300)) then
								best, bestScore = { x = x, y = y, z = z, facing = facing }, score
							end
						end
					end
				end
			end
		end
		return best
	end

	-- services.Navy: what the construction behavior asks before it adds a
	-- factory. Returns defID, x, y, z, facing when this builder should build
	-- a Sea Factory now, nil otherwise. (leashX, leashZ, leash: a commander's
	-- leash, when the builder is one.)
	local Navy = {}
	function Navy.FactorySite(teamID, builderID, buildOptions, now, leashX, leashZ, leash)
		local T = team[teamID]
		if not T or not T.sea then return nil end
		if T.seaFacs >= WantedFactories(T, teamID) then return nil end
		if now - T.orderedAt < NAV.ORDER_HOLD then return nil end
		-- the Sea Factory this builder can make, if the team's tech allows it yet
		local defID
		local allowed = lib.GetBuildable(teamID, "factory")
		for i = 1, #buildOptions do
			if seaFactoryDef[buildOptions[i]] then
				for k = 1, #allowed do
					if allowed[k] == buildOptions[i] then defID = allowed[k]; break end
				end
				if defID then break end
			end
		end
		if not defID then return nil end

		local site = T.site
		if site and Spring.TestBuildOrder(defID, site.x, site.y, site.z, site.facing) == 0 then site = nil end
		if not site then
			if now < T.siteRetry then return nil end
			site = FindSite(T, teamID, defID, Spring.GetUnitDefID(builderID))
			T.site = site
			if not site then
				T.siteRetry = now + NAV.SITE_RETRY
				Log(teamID, "site=none")
				return nil
			end
			Log(teamID, ("site=%d,%d;facing=%d"):format(site.x, site.z, site.facing))
		end
		-- (the planned FIRST factory is worth the commander's walk: no leash)
		local first = T.plan and FirstKind(T) == "sea" and (ctx.counters.factories[teamID] or 0) == 0
		if leash and not first and (site.x - leashX) ^ 2 + (site.z - leashZ) ^ 2 > leash * leash then return nil end
		return defID, site.x, site.y, site.z, site.facing
	end
	function Navy.FactoryOrdered(teamID, now)
		local T = team[teamID]
		if T then
			T.orderedAt = now
			Log(teamID, "factory ordered")
		end
	end
	-- What the navy needs built ahead of ordinary factory expansion (rung 5n):
	-- "sea" a Sea Factory to replace the last one lost, "air" an Air Plant
	-- because the enemy's navy holds the water and the team has none.
	function Navy.Need(teamID, now)
		local T = team[teamID]
		if not T or not T.sea or not T.wanted then return nil end
		if T.lost then
			if T.airFacs == 0 and now - T.airOrderedAt >= NAV.AIR_HOLD then return "air" end
		elseif T.hadFac and T.seaFacs == 0 and now - T.orderedAt >= NAV.ORDER_HOLD then
			return "sea"
		elseif T.urgent and T.seaFacs == 0 and now - T.orderedAt >= NAV.ORDER_HOLD
				and (ctx.counters.factories[teamID] or 0) >= NAV.URGENT_LAND_FIRST then
			return "sea"   -- a water start: the first Sea Factory does not wait for a surplus
		end
		return nil
	end
	-- The first factory's kind, and whether land factories are no use. "wait"
	-- while the map is still being read. The kinds are tried in the plan's
	-- order (FIRST_ORDER); one that finds no site gives way to the next:
	-- a cramped island start has no room for a land factory, a commander
	-- may have no water within reach for a Sea Factory.
	function Navy.Plan(teamID, now)
		local T = team[teamID]
		if not T then return "land", false end
		if not T.plan then
			if now < NAV.PLAN_WAIT then return "wait", false end
			return "land", false
		end
		return FirstKind(T), T.landUseless
	end
	-- The construction behavior tried the first factory of `kind` and no site took it.
	function Navy.FirstFailed(teamID, now, kind)
		local T = team[teamID]
		if not T or not T.plan or kind ~= FirstKind(T) then return end
		T.firstFails  = T.firstFails + 1
		T.firstFailAt = T.firstFailAt or now
		if T.firstFails >= NAV.FIRST_TRIES and now - T.firstFailAt >= NAV.FIRST_GIVE_UP then
			T.firstIdx, T.firstFails, T.firstFailAt = T.firstIdx + 1, 0, nil
			Log(teamID, ("first factory;no site for=%s;next=%s"):format(kind, FirstKind(T)))
		end
	end
	function Navy.AirOrdered(teamID, now)
		local T = team[teamID]
		if T then
			T.airOrderedAt = now
			Log(teamID, "air plant ordered")
		end
	end
	function Navy.SeaLost(teamID)
		local T = team[teamID]
		return (T and T.lost) and true or false
	end
	-- Where an aircraft at (x, z) should strike: the nearest enemy ship (for a
	-- torpedo bomber, failing that, the nearest enemy building standing in the
	-- water). Bombers are sent only while the sea is lost; torpedo bombers
	-- have nothing else they can hit. Returns x, z or nil.
	function Navy.StrikeTarget(teamID, x, z, torpedo)
		local T = team[teamID]
		if not T or not (torpedo or T.lost) then return nil end
		local bx, bz, bd, wet
		for i = 1, #T.targets do
			local t = T.targets[i]
			if (t.naval or (torpedo and t.d <= 0)) and Alive(t.uid) then
				local tx, _, tz = Spring.GetUnitPosition(t.uid)
				local d = (tx - x) ^ 2 + (tz - z) ^ 2
				if not t.naval then d = d * 4 + 1e7 end
				if not bd or d < bd then bx, bz, bd = tx, tz, d end
			end
		end
		return bx, bz
	end
	services.Navy = Navy

	--------------------------------------------------------------------------
	-- FLEET
	--------------------------------------------------------------------------
	local B = { name = "navy", order = 45 }

	function B.TeamInit(teamID)
		team[teamID] = NewTeam()
	end

	function B.unitFilter(unitDefID)
		return IsNaval[unitDefID] == true or IsTorpBomber[unitDefID] == true
	end

	-- An order to go somewhere fighting, a little spread out, kept on the water.
	local function FightTo(T, uid, x, z, spread)
		local tx, tz = x + math.random(-spread, spread), z + math.random(-spread, spread)
		if T.sea and lib.SeaAt(tx, tz) ~= T.sea then tx, tz = x, z end
		Spring.GiveOrderToUnit(uid, CMD.FIGHT, { tx, Spring.GetGroundHeight(tx, tz), tz }, 0)
	end

	local function SendHome(T, members)
		local m = T.muster
		if not m then return end
		for uid in pairs(members) do
			if Alive(uid) then
				Spring.GiveOrderToUnit(uid, CMD.MOVE, { m.x + math.random(-150, 150), m.y, m.z + math.random(-150, 150) }, 0)
			end
		end
	end

	function B.TeamTick(tick)
		local n, teamID = tick.frame, tick.teamID
		local T = team[teamID]
		if not T then T = NewTeam(); team[teamID] = T end
		T.now = n
		local units = tick.units

		-- ---- census: Sea Factories and ships ----
		local facs, firstFac = 0, nil
		local facPos = T.facPos
		local wave = T.wave
		local seen = wave and {} or nil
		local waveValue, waveCount, wx, wz = 0, 0, 0, 0
		local ships, gathered, gatheredValue = 0, 0, 0
		local shipValue, airFacs = 0, 0
		local muster = T.muster
		for k = 1, #units do
			local uid = units[k]
			local d   = Spring.GetUnitDefID(uid)
			if d and seaFactoryDef[d] == false then
				airFacs = airFacs + 1
			elseif d and seaFactoryDef[d] then
				facs = facs + 1
				local x, _, z = Spring.GetUnitPosition(uid)
				local p = facPos[facs]
				if not p then p = {}; facPos[facs] = p end
				p.x, p.z = x, z
				if not firstFac or uid < firstFac then firstFac = uid end
			elseif d and IsNaval[d] then
				ships = ships + 1
				local value = UnitDefs[d].metalCost or 0
				shipValue = shipValue + value
				if wave and wave.members[uid] then
					seen[uid] = true
					local x, _, z = Spring.GetUnitPosition(uid)
					waveValue, waveCount = waveValue + value, waveCount + 1
					wx, wz = wx + x, wz + z
				elseif not Retreating[uid] and muster then
					local x, _, z = Spring.GetUnitPosition(uid)
					if (x - muster.x) ^ 2 + (z - muster.z) ^ 2 <= NAV.MUSTER_R * NAV.MUSTER_R then
						gathered = gathered + 1
						gatheredValue = gatheredValue + value
						T.gathered[gathered] = uid
					end
				end
			end
		end
		for i = facs + 1, #facPos do facPos[i] = nil end
		for i = gathered + 1, #T.gathered do T.gathered[i] = nil end
		if facs > 0 then
			T.hadFac = true
		elseif T.seaFacs > 0 then
			-- the last Sea Factory is gone: nothing holds its replacement back
			T.orderedAt, T.site, T.siteRetry = -1e9, nil, 0
			Log(teamID, "factory lost")
		end
		T.seaFacs, T.shipValue, T.airFacs = facs, shipValue, airFacs
		if wave then
			for uid in pairs(wave.members) do
				if not seen[uid] then wave.members[uid] = nil end
			end
		end

		-- A team with no sea, no Sea Factory and no ships has nothing more to do here.
		if T.sea == false and facs == 0 and ships == 0 and T.plan then return end

		if n - T.assessedAt >= NAV.ASSESS then Assess(T, teamID, tick) end

		-- ---- does the enemy's navy hold the team's sea ----
		if T.sea and T.wanted then
			local bar = math.max(NAV.LOST_NAVY, shipValue * NAV.LOST_RATIO)
			if T.lost then
				if facs > 0 or T.enemyNavy < bar * NAV.REGAIN then
					T.lost = false
					Log(teamID, ("sea regained;enemynavy=%d;own=%d"):format(T.enemyNavy, shipValue))
				end
			elseif facs == 0 and T.enemyNavy >= bar then
				T.lost = true
				Log(teamID, ("sea lost;enemynavy=%d;own=%d;airplants=%d"):format(T.enemyNavy, shipValue, airFacs))
			end
		end

		-- ---- where the fleet gathers: on the water in front of the Sea Factory ----
		if firstFac ~= T.musterFac or (not T.muster and T.port) then
			T.musterFac = firstFac
			local mx, mz
			if firstFac then
				local fx, _, fz = Spring.GetUnitPosition(firstFac)
				local dir = FACING[Spring.GetUnitBuildFacing(firstFac) or 0] or FACING[0]
				mx, mz = fx + dir[1] * NAV.MUSTER_OUT, fz + dir[2] * NAV.MUSTER_OUT
				if T.sea and lib.SeaAt(mx, mz) ~= T.sea then
					local _, _, sx, sz = lib.SeaNear(mx, mz, 800, T.sea)
					if sx then mx, mz = sx, sz end
				end
			elseif T.port then
				mx, mz = T.port.x, T.port.z
			end
			T.muster = mx and { x = mx, y = Spring.GetGroundHeight(mx, mz), z = mz } or nil
			muster = T.muster
		end
		if not muster then return end

		local K = tick.knobs
		if wave then
			-- ---- a fleet is out ----
			local why
			if waveCount == 0 then
				why = "wiped"
			elseif waveValue < wave.start * NAV.BREAK then
				why = "broken"
			else
				local cx, cz = wx / waveCount, wz / waveCount
				local t = wave.target
				if not Alive(t.uid) or n - wave.scan >= NAV.RETARGET then
					wave.scan = n
					-- A target the fleet has sat beside without hurting (torpedo boats
					-- at something up the beach, guns out of reach) is given up on.
					if Alive(t.uid) then
						local hp = (Spring.GetUnitHealth(t.uid) or 0) + (Spring.GetUnitRulesParam(t.uid, "personalShield") or 0)
						local near = (cx - t.wx) ^ 2 + (cz - t.wz) ^ 2 <= NAV.STALL_NEAR * NAV.STALL_NEAR
						if not near or not wave.nearHp or hp < wave.nearHp - 1 then
							wave.nearSince, wave.nearHp = n, near and hp or nil
						elseif n - wave.nearSince >= NAV.STALL then
							T.skip[t.uid] = n + NAV.SKIP_FOR
							Log(teamID, ("cannot hurt;target=%s;inland=%d"):format(UnitDefs[Spring.GetUnitDefID(t.uid)].name, t.d))
						end
					end
					local pick = PickTarget(T, cx, cz)
					if not pick then
						why = "done"
					elseif pick.uid ~= t.uid then
						wave.target = pick
						wave.nearSince, wave.nearHp = n, nil
						for uid in pairs(wave.members) do FightTo(T, uid, pick.wx, pick.wz, 120) end
					end
				end
				-- ships gathered since it left go after it while it is still a fleet
				if not why and gathered >= 2 and waveValue >= wave.start * NAV.REINFORCE then
					for i = 1, gathered do
						local uid = T.gathered[i]
						wave.members[uid] = true
						FightTo(T, uid, wave.target.wx, wave.target.wz, 120)
					end
					wave.start = wave.start + gatheredValue
					Log(teamID, ("reinforce;ships=%d;value=%d"):format(gathered, gatheredValue))
				end
			end
			if why then
				Log(teamID, ("fleetend;why=%s;left=%d;value=%d;of=%d"):format(why, waveCount, waveValue, wave.start))
				SendHome(T, wave.members)
				T.wave, T.endedAt, T.waitSince = nil, n, nil
			end
		else
			-- ---- gathering ----
			-- an enemy ship near the port is met by whatever has gathered
			local defend, defendD = nil, NAV.DEFEND_R * NAV.DEFEND_R
			for i = 1, #T.targets do
				local t = T.targets[i]
				if t.naval and Alive(t.uid) then
					local x, _, z = Spring.GetUnitPosition(t.uid)
					local d2 = (x - muster.x) ^ 2 + (z - muster.z) ^ 2
					if d2 < defendD then defend, defendD = t, d2 end
				end
			end
			if defend and (not T.defend or T.defend.uid ~= defend.uid) then
				local x, _, z = Spring.GetUnitPosition(defend.uid)
				for i = 1, gathered do FightTo(T, T.gathered[i], x, z, 100) end
			end
			T.defend = defend

			if gathered > 0 then T.waitSince = T.waitSince or n else T.waitSince = nil end
			if gathered > 0 and not defend and n - T.endedAt >= NAV.REGROUP then
				local need = K and K.musterSize or NAV.LAUNCH_COUNT
				local why
				if gathered >= need and gatheredValue >= T.enemyNavy * NAV.LAUNCH_RATIO then
					why = "strength"
				elseif n - T.waitSince >= NAV.PATIENCE and gathered >= NAV.PATIENCE_MIN
						and gatheredValue >= T.enemyNavy * NAV.PATIENCE_RATIO then
					why = "patience"
				end
				local target = why and PickTarget(T, muster.x, muster.z)
				if target then
					local members = {}
					for i = 1, gathered do
						local uid = T.gathered[i]
						members[uid] = true
						FightTo(T, uid, target.wx, target.wz, 120)
					end
					T.wave = { members = members, start = gatheredValue, target = target, scan = n }
					Log(teamID, ("fleet;why=%s;ships=%d;value=%d;enemynavy=%d;target=%s;inland=%d"):format(
						why, gathered, gatheredValue, T.enemyNavy, UnitDefs[Spring.GetUnitDefID(target.uid)].name, target.d))
				end
			end
		end
	end

	--------------------------------------------------------------------------
	-- Per-ship orders.
	--------------------------------------------------------------------------
	function B.UnitTick(tick, unitID, unitDefID, hpRatio, ux, uy, uz, unitCmds)
		local n = tick.frame
		local T = team[tick.teamID]
		-- a torpedo bomber: at the nearest enemy ship, or waiting near home
		if IsTorpBomber[unitDefID] then
			if unitCmds == 0 then
				local sx, sz = Navy.StrikeTarget(tick.teamID, ux, uz, true)
				local home = ctx.home[tick.teamID]
				if sx then
					Spring.GiveOrderToUnit(unitID, CMD.FIGHT, { sx + math.random(-80, 80), Spring.GetGroundHeight(sx, sz), sz + math.random(-80, 80) }, 0)
				elseif home and (ux - home.x) ^ 2 + (uz - home.z) ^ 2 > NAV.STRIKE_HOME * NAV.STRIKE_HOME then
					local hx, hz = home.x + math.random(-300, 300), home.z + math.random(-300, 300)
					Spring.GiveOrderToUnit(unitID, CMD.MOVE, { hx, Spring.GetGroundHeight(hx, hz), hz }, 0)
				end
			end
			return
		end
		local muster = T and T.muster
		if not muster then return end
		local K = tick.knobs

		-- ---- retreat (as b_combat: enter low, leave when recovered, shield full, or after a while) ----
		local since = Retreating[unitID]
		if since then
			local out = hpRatio >= NAV.RETREAT_EXIT or (n - since) >= NAV.RETREAT_TIMEOUT
			if not out then
				local smax = ShieldMax[unitDefID]
				if smax and (Spring.GetUnitRulesParam(unitID, "personalShield") or 0) >= smax then out = true end
			end
			if out then
				Retreating[unitID] = nil
				since = nil
			end
		elseif hpRatio < (K and K.retreatEnter or NAV.RETREAT_ENTER) then
			Retreating[unitID] = n
			since = n
			if T.wave then T.wave.members[unitID] = nil end
			Spring.GiveOrderToUnit(unitID, CMD.MOVE, { muster.x + math.random(-100, 100), muster.y, muster.z + math.random(-100, 100) }, 0)
		end

		local far = (ux - muster.x) ^ 2 + (uz - muster.z) ^ 2 > (NAV.MUSTER_R * 0.6) ^ 2
		if since then
			if unitCmds == 0 and since ~= n and far then
				Spring.GiveOrderToUnit(unitID, CMD.MOVE, { muster.x + math.random(-100, 100), muster.y, muster.z + math.random(-100, 100) }, 0)
			end
		elseif T.wave and T.wave.members[unitID] then
			if unitCmds == 0 then
				local t = T.wave.target
				FightTo(T, unitID, t.wx, t.wz, 120)
			end
		elseif unitCmds == 0 then
			local d = T.defend
			if d and Alive(d.uid) then
				local x, _, z = Spring.GetUnitPosition(d.uid)
				FightTo(T, unitID, x, z, 100)
			elseif far then
				FightTo(T, unitID, muster.x, muster.z, 200)
			end
		end
	end

	return B
end
