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
--           Not done here: construction ships, floating defenses and
--           floating economy, torpedo bombers (all still customParams
--           ai_ignore for this AI).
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
		RETARGET     = 300,      -- frames between looks for a better target while out
		REINFORCE    = 0.6,      -- gathered ships join a fleet that still has this share of its value

		RETREAT_ENTER   = 0.50,  -- as b_combat: effective hp that sends a ship home
		RETREAT_EXIT    = 0.75,
		RETREAT_TIMEOUT = 750,
	}

	local IsNaval      = ctx.IsNaval
	local IsCommander  = ctx.IsCommander
	local ShieldMax    = ctx.ShieldMax
	local Retreating   = ctx.retreat
	local gaiaTeamID   = cfg.gaiaTeamID

	local seaFactoryDef = {}   -- [defID] = true
	for defID, ud in pairs(UnitDefs) do
		if cfg.SEA_FACTORY_NAMES[ud.name] then seaFactoryDef[defID] = true end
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
			gathered = {},     -- scratch: ready ships at the gathering point this tick
		}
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
		if not T.sea then return end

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
			if Alive(t.uid) then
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
		if not T.sea or not T.wanted then return 0 end
		if (ctx.counters.landFactories[teamID] or 0) < NAV.LAND_FIRST then return 0 end
		if (ctx.counters.factories[teamID] or 0) >= NAV.SECOND_AT
				and (#T.targets >= NAV.SECOND_NEED or T.enemyNavy >= NAV.SECOND_NAVY) then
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
		if leash and (site.x - leashX) ^ 2 + (site.z - leashZ) ^ 2 > leash * leash then return nil end
		return defID, site.x, site.y, site.z, site.facing
	end
	function Navy.FactoryOrdered(teamID, now)
		local T = team[teamID]
		if T then
			T.orderedAt = now
			Log(teamID, "factory ordered")
		end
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
		return IsNaval[unitDefID] == true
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
		local units = tick.units

		-- ---- census: Sea Factories and ships ----
		local facs, firstFac = 0, nil
		local facPos = T.facPos
		local wave = T.wave
		local seen = wave and {} or nil
		local waveValue, waveCount, wx, wz = 0, 0, 0, 0
		local ships, gathered, gatheredValue = 0, 0, 0
		local muster = T.muster
		for k = 1, #units do
			local uid = units[k]
			local d   = Spring.GetUnitDefID(uid)
			if d and seaFactoryDef[d] then
				facs = facs + 1
				local x, _, z = Spring.GetUnitPosition(uid)
				local p = facPos[facs]
				if not p then p = {}; facPos[facs] = p end
				p.x, p.z = x, z
				if not firstFac or uid < firstFac then firstFac = uid end
			elseif d and IsNaval[d] then
				ships = ships + 1
				local value = UnitDefs[d].metalCost or 0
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
		T.seaFacs = facs
		if wave then
			for uid in pairs(wave.members) do
				if not seen[uid] then wave.members[uid] = nil end
			end
		end

		-- A team with no sea, no Sea Factory and no ships has nothing more to do here.
		if T.sea == false and facs == 0 and ships == 0 then return end

		if n - T.assessedAt >= NAV.ASSESS then Assess(T, teamID, tick) end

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
					local pick = PickTarget(T, cx, cz)
					if not pick then
						why = "done"
					elseif pick.uid ~= t.uid then
						wave.target = pick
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
