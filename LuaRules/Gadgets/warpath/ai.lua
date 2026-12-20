--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
--
--  file:    LuaRules/Gadgets/warpath/ai.lua
--  brief:   WARPATH game mode: how a team run by an AI plays. Included by
--           main.lua, which hands over what it needs in `ctx` and calls the
--           functions returned at the end of this file.
--
--           What a unit is worth to the AI is one number: the metal value of
--           enemy it destroys for each metal spent on it.
--
--           READING THE FIELD. Before anything has fought, that number is
--           worked out from the unit defs: the unit's damage against what the
--           enemy actually has (the rosters of the sides it faces, their
--           turrets, their spawner), armor classes and target categories
--           included, times how long it lives under the enemy's fire, for its
--           price. Enemy units the AI's own roster can hardly hurt count for
--           more, so it buys what it lacks: something that can shoot at
--           aircraft once the enemy fields them, and so on.
--
--           WHAT WORKS. Every bit of damage a wave unit does is booked to its
--           type, as the value it destroyed. The worked-out number is a
--           starting guess only: as a type gets fielded, what it really did
--           takes over. Old results fade, so the AI follows the enemy's
--           changes. A type that keeps doing badly is sold out of the roster.
--
--           It saves for a clearly better unit that it can afford soon, has
--           its commander take every tech upgrade (they are paid in research
--           points, not metal), keeps the commander in front of its spawner,
--           and puts up turrets when the enemy reaches its base.
--
--  author:  SF
--  license: GNU GPL, v2 or later
--
--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

return function(ctx)

local cfg, Lane, Log = ctx.cfg, ctx.Lane, ctx.Log
local sides, sideOfTeam = ctx.sides, ctx.sideOfTeam
local price, metalCost = ctx.price, ctx.metalCost
local isBuilderDef, isSpawnerDef = ctx.isBuilderDef, ctx.isSpawnerDef
local isCommander, allowedStruct = ctx.isCommander, ctx.allowedStruct
local tune = cfg.ai

local floor, sqrt, min, max, random = math.floor, math.sqrt, math.min, math.max, math.random
local spGetUnitPosition = Spring.GetUnitPosition
local spGiveOrder = Spring.GiveOrderToUnit
local CMD_FIGHT, CMD_MOVE = CMD.FIGHT, CMD.MOVE
local CMD_MORPH, CMD_MORPH_END = 31410, 31410 + 512   -- unit_morph.lua

local AI = {}
local brains = {}     -- side -> brain (see AddSide)
local brainSides = {} -- the sides that have one, in the order they were added
local count = 0

--------------------------------------------------------------------------------
-- What the unit defs say
--------------------------------------------------------------------------------

-- [unitDefID] = { { damages, rate, range, aoe, only }, ... }
local weaponsOf = {}
local rangeOf = {}
for udid, ud in pairs(UnitDefs) do
	local list, far = {}, 0
	for _, w in ipairs(ud.weapons or {}) do
		local wd = WeaponDefs[w.weaponDef]
		if wd and wd.type ~= "Shield" and not wd.paralyzer and wd.damages and (wd.range or 0) > 0 then
			local shots = (wd.salvoSize or 1) * (wd.projectiles or 1)
			local only = w.onlyTargets
			if only and not next(only) then only = nil end
			list[#list + 1] = {
				damages = wd.damages,
				rate    = shots / max(0.05, wd.reload or 1),
				range   = wd.range,
				aoe     = wd.damageAreaOfEffect or 0,
				only    = only,
			}
			if wd.range > far then far = wd.range end
		end
	end
	weaponsOf[udid] = list
	rangeOf[udid] = far
end

-- damage per second of one `u` shooting at an `e`; 0 when it cannot target it
local dpsCache = {}
local function Dps(u, e)
	local row = dpsCache[u]
	if not row then row = {}; dpsCache[u] = row end
	local v = row[e]
	if v then return v end
	v = 0
	local eud = UnitDefs[e]
	local cats, armor = eud.modCategories or {}, eud.armorType or 0
	for _, w in ipairs(weaponsOf[u]) do
		local can = true
		if w.only then
			can = false
			for cat in pairs(w.only) do
				if cats[cat] then can = true; break end
			end
		end
		if can then
			local dmg = w.damages[armor] or w.damages[0] or 0
			if dmg > 0 then
				-- splash is worth something against a crowd
				v = v + dmg * w.rate * (1 + min(w.aoe, 200) / 400)
			end
		end
	end
	row[e] = v
	return v
end

local function Health(udid) return max(1, UnitDefs[udid].health or 1) end

--------------------------------------------------------------------------------
-- Reading the field
--------------------------------------------------------------------------------

local function IsAITeam(teamID)
	local _, _, _, isAI = Spring.GetTeamInfo(teamID, false)
	if isAI then return true end
	local luaAI = Spring.GetTeamLuaAI(teamID)
	return luaAI ~= nil and luaAI ~= ""
end

-- The sides this one fights: its opponent, and whoever marches on it.
local function Enemies(side)
	local list = {}
	if side.target and not side.target.out then list[1] = side.target end
	for _, other in ipairs(sides) do
		if not other.out and other.target == side and other ~= side.target then list[#list + 1] = other end
	end
	return list
end

-- What the enemy has: [unitDefID] = how many. Their rosters (one of each per
-- wave), their turrets twice over (they are there every wave), their spawner.
local function EnemyMix(side)
	local mix, any = {}, false
	for _, enemy in ipairs(Enemies(side)) do
		for udid, n in pairs(enemy.roster) do
			if n > 0 and not isBuilderDef[udid] then
				mix[udid] = (mix[udid] or 0) + n
				any = true
			end
		end
		for _, unitID in ipairs(Spring.GetTeamUnits(enemy.teamID)) do
			local udid = Spring.GetUnitDefID(unitID)
			local ud = udid and UnitDefs[udid]
			if ud and ud.isImmobile and not isSpawnerDef[udid] and #weaponsOf[udid] > 0 then
				mix[udid] = (mix[udid] or 0) + 2
			end
		end
	end
	if not any then
		-- nothing bought yet: expect the cheap end of what they can buy
		for _, enemy in ipairs(Enemies(side)) do
			local options = enemy.spawner and isSpawnerDef[Spring.GetUnitDefID(enemy.spawner) or -1]
			for udid in pairs(options or {}) do
				if not isBuilderDef[udid] and ctx.TechAllows(udid, enemy.teamID) then
					mix[udid] = (mix[udid] or 0) + 1
				end
			end
		end
	end
	return mix
end

-- Scores every unit this side could buy against that mix.
-- returns  theory[unitDefID] = value destroyed per metal spent (a guess from the defs)
local function Theory(side, brain, candidates, mix)
	-- shares of the enemy by value and by head count
	local totalValue, totalCount = 0, 0
	for e, n in pairs(mix) do
		totalValue = totalValue + n * metalCost[e]
		totalCount = totalCount + n
	end
	if totalCount == 0 then totalValue, totalCount = 1, 1 end

	-- how well the roster as it stands deals with each enemy type: the share
	-- of that type's health the roster's wave shoots away in ten seconds
	local need = {}
	for e, n in pairs(mix) do
		local fire = 0
		for m, k in pairs(side.roster) do
			if k > 0 then fire = fire + k * Dps(m, e) end
		end
		local cover = fire * 10 / (n * Health(e))
		need[e] = 1 / (0.3 + min(cover, 3))
	end
	-- the spawner has to be brought down too
	local spawnerDef
	for _, enemy in ipairs(Enemies(side)) do
		spawnerDef = enemy.spawner and Spring.GetUnitDefID(enemy.spawner) or spawnerDef
	end

	local theory = {}
	for i = 1, #candidates do
		local u = candidates[i]
		-- value destroyed per second, shooting at the enemy as it comes
		local rate = 0
		for e, n in pairs(mix) do
			local share = n * metalCost[e] / totalValue
			rate = rate + share * need[e] * Dps(u, e) * metalCost[e] / Health(e)
		end
		if spawnerDef then
			rate = rate + tune.spawnerWeight * Dps(u, spawnerDef) * metalCost[spawnerDef] / Health(spawnerDef)
		end
		-- seconds it lasts with a few of them shooting at it
		local fire = 0
		for e, n in pairs(mix) do
			fire = fire + (n / totalCount) * Dps(e, u)
		end
		local life = min(tune.maxLife, Health(u) / (tune.focus * fire + 1))
		-- reach: the longer arm shoots first
		local reach = max(0.7, min(1.5, 0.6 + rangeOf[u] / 1000))
		theory[u] = rate * life * reach / max(1, price[u])
	end
	-- a guess far above the rest is a quirk of the numbers more often than a
	-- wonder weapon: none counts for more than a few times the middle one
	local sorted = {}
	for i = 1, #candidates do sorted[i] = theory[candidates[i]] end
	table.sort(sorted)
	local cap = tune.guessCap * (sorted[floor((#sorted + 1) / 2)] or 0)
	if cap > 0 then
		for i = 1, #candidates do
			local u = candidates[i]
			if theory[u] > cap then theory[u] = cap end
		end
	end
	return theory
end

-- What a unit is taken to be worth: the guess, giving way to what it really did.
local function Estimates(side, brain, candidates, theory)
	-- bring the guesses to the scale of what was seen
	local seenDone, seenSpent, guessed = 0, 0, 0
	for u, spent in pairs(brain.spent) do
		if spent > 0 and theory[u] then
			seenDone = seenDone + (brain.done[u] or 0)
			seenSpent = seenSpent + spent
			guessed = guessed + theory[u] * spent
		end
	end
	local scale = 1
	if seenSpent > 0 and guessed > 0 and seenDone > 0 then
		scale = max(0.2, min(5, seenDone / guessed))
	end
	local est = {}
	for i = 1, #candidates do
		local u = candidates[i]
		local prior = tune.priorUnits * price[u]
		local spent = brain.spent[u] or 0
		est[u] = ((brain.done[u] or 0) + prior * theory[u] * scale) / (spent + prior)
		-- a type hardly tried yet gets the benefit of the doubt, so that it is
		-- tried: the guess could be selling it short
		est[u] = est[u] * (1 + tune.curiosity / sqrt(1 + spent / max(1, price[u])))
	end
	-- no roster of one thing: what a type did, it did with the rest of the
	-- wave around it, so the more of the roster it already is, the less
	-- another one is worth
	local total = 0
	for u, n in pairs(side.roster) do
		if not isBuilderDef[u] then total = total + n * price[u] end
	end
	if total > 0 then
		for i = 1, #candidates do
			local u = candidates[i]
			local share = (side.roster[u] or 0) * price[u] / total
			est[u] = est[u] / (1 + (share / tune.fullShare) ^ 3)
		end
	end
	return est
end

--------------------------------------------------------------------------------
-- The roster
--------------------------------------------------------------------------------

local function Candidates(side)
	local options = side.spawner and isSpawnerDef[Spring.GetUnitDefID(side.spawner) or -1]
	local list = {}
	for udid in pairs(options or {}) do
		if not isBuilderDef[udid] and ctx.TechAllows(udid, side.teamID) then list[#list + 1] = udid end
	end
	table.sort(list)
	return list
end

local function Shop(side, brain, waveNumber)
	local teamID = side.teamID
	local candidates = Candidates(side)
	if #candidates == 0 then return end

	local metal = Spring.GetTeamResources(teamID, "metal")
	-- what a wave's worth of time brings in, from what the last one brought
	if brain.metalAfter then
		brain.income = max(0, metal - brain.metalAfter)
	end

	local mix = EnemyMix(side)
	local theory = Theory(side, brain, candidates, mix)
	local est = Estimates(side, brain, candidates, theory)

	-- builders: wrecks along the lane are worth about as much as the bounty
	-- for making them, so a roster of some size carries one, later two
	local reserve = 0
	local wanted = (side.value >= tune.builderAt and 1 or 0) + (side.value >= tune.secondBuilderAt and 1 or 0)
	if wanted > 0 then
		local have, cheapest = 0, nil
		local options = isSpawnerDef[Spring.GetUnitDefID(side.spawner) or -1] or {}
		for udid in pairs(options) do
			if isBuilderDef[udid] and not UnitDefs[udid].canFly then
				have = have + (side.roster[udid] or 0)
				if ctx.TechAllows(udid, teamID) and (not cheapest or udid < cheapest) then cheapest = udid end
			end
		end
		if have < wanted and cheapest then
			if price[cheapest] <= metal then
				ctx.Buy(side, cheapest, 1)
				metal = Spring.GetTeamResources(teamID, "metal")
			else
				-- half of what there is stays in the bank until it can be paid for
				reserve = metal * tune.builderSaving
			end
		end
	end

	-- out with what keeps failing: a type that was fielded often enough and
	-- did far less for its metal than the roster does on the whole
	local sold
	if waveNumber > tune.sellAfterWave then
		local allDone, allSpent = 0, 0
		for u, spent in pairs(brain.spent) do
			allDone = allDone + (brain.done[u] or 0)
			allSpent = allSpent + spent
		end
		local average = (allSpent > 0) and allDone / allSpent or 0
		local worst, worstRate
		for u, n in pairs(side.roster) do
			local spent = brain.spent[u] or 0
			if n > 0 and est[u] and spent >= tune.sellSample * price[u] then
				local rate = (brain.done[u] or 0) / spent
				if rate < tune.sellBelow * average and (not worst or rate < worstRate) then
					worst, worstRate = u, rate
				end
			end
		end
		if worst then
			local n = max(1, floor((side.roster[worst] + 1) / 2))
			ctx.Sell(side, worst, n)
			sold = ("sold %d %s"):format(n, UnitDefs[worst].name)
			metal = Spring.GetTeamResources(teamID, "metal")
		end
	end

	local bought, saving = {}, nil
	for _ = 1, 60 do
		metal = Spring.GetTeamResources(teamID, "metal") - reserve
		local top, topAffordable
		local ranked = {}
		for i = 1, #candidates do
			local u = candidates[i]
			if not top or est[u] > est[top] then top = u end
			if price[u] <= metal then
				ranked[#ranked + 1] = u
				if not topAffordable or est[u] > est[topAffordable] then topAffordable = u end
			end
		end
		if not topAffordable then break end
		-- hold the metal for something clearly better that is within reach
		if price[top] > metal and est[top] > tune.saveRatio * est[topAffordable]
				and price[top] <= metal + tune.saveWaves * (brain.income or 0) then
			saving = top
			break
		end
		-- one of the best few, the better the likelier
		table.sort(ranked, function(a, b)
			if est[a] ~= est[b] then return est[a] > est[b] end
			return a < b
		end)
		local pick, total = ranked[1], 0
		local weights = {}
		for i = 1, min(3, #ranked) do
			weights[i] = (est[ranked[i]] / max(1e-9, est[ranked[1]])) ^ tune.sharpness
			total = total + weights[i]
		end
		local roll = random() * total
		for i = 1, #weights do
			roll = roll - weights[i]
			if roll <= 0 then pick = ranked[i]; break end
		end
		if ctx.Buy(side, pick, 1) < 1 then break end
		bought[pick] = (bought[pick] or 0) + 1
		-- the roster changed, and with it what is still lacking
		theory = Theory(side, brain, candidates, mix)
		est = Estimates(side, brain, candidates, theory)
	end
	brain.metalAfter = Spring.GetTeamResources(teamID, "metal")

	if cfg.logAI then
		local parts = {}
		for u, n in pairs(bought) do parts[#parts + 1] = n .. " " .. UnitDefs[u].name end
		table.sort(parts)
		local rank = {}
		for i = 1, #candidates do rank[i] = candidates[i] end
		table.sort(rank, function(a, b) return est[a] > est[b] end)
		local tops = {}
		for i = 1, min(4, #rank) do
			local u = rank[i]
			tops[i] = ("%s %.2f (seen %.2f over %d)"):format(UnitDefs[u].name, est[u],
				(brain.done[u] or 0) / max(1, brain.spent[u] or 0), floor(brain.spent[u] or 0))
		end
		Log(("ai team %d: bought %s%s%s | rates: %s | research %d (next tech %d), weapons %d, armor %d"):format(teamID,
			(#parts > 0) and table.concat(parts, ", ") or "nothing",
			sold and ("; " .. sold) or "",
			(saving and ("; saving for " .. UnitDefs[saving].name) or "") .. ((reserve > 0) and "; saving for a builder" or ""),
			table.concat(tops, ", "),
			GG.Research and GG.Research.Get(teamID) or 0, brain.techReserve or 0,
			GG.TeamUpgrades and GG.TeamUpgrades.GetLevel(teamID, "weapons") or 0,
			GG.TeamUpgrades and GG.TeamUpgrades.GetLevel(teamID, "armor") or 0))
	end

	-- what was seen fades, so that the picture follows the enemy
	for u, v in pairs(brain.spent) do brain.spent[u] = v * tune.memory end
	for u, v in pairs(brain.done) do brain.done[u] = v * tune.memory end
end

--------------------------------------------------------------------------------
-- The commander
--------------------------------------------------------------------------------

local function Turrets(side)
	local n = 0
	for _, unitID in ipairs(Spring.GetTeamUnits(side.teamID)) do
		local udid = Spring.GetUnitDefID(unitID)
		if udid and UnitDefs[udid].isImmobile and not isSpawnerDef[udid] then n = n + 1 end
	end
	return n
end

-- A free spot for a structure beside the route, near the side's own end.
local function FindSpot(side, udid)
	local rec = side.lane
	if not rec then return end
	local spine, ud = rec.spine, UnitDefs[udid]
	local half = max(ud.xsize, ud.zsize) * 4
	local L = spine.length
	for s = cfg.exitDist + 80, min(L * cfg.ownFraction - half, cfg.exitDist + 1100), 110 do
		local at = side.fwd and s or (L - s)
		local i = Lane.IndexAt(spine, at)
		local j = max(1, min(spine.n, i + 1))
		if j == i then i = i - 1 end
		local dx, dz = spine.x[j] - spine.x[i], spine.z[j] - spine.z[i]
		local len = sqrt(dx * dx + dz * dz)
		if len > 0 then
			dx, dz = dx / len, dz / len
			local first = (random() < 0.5) and 1 or -1
			for _, off in ipairs({ cfg.coreHalf + half + 40, cfg.coreHalf + half + 150 }) do
				for _, sign in ipairs({ first, -first }) do
					local x = 16 * floor((spine.x[i] - dz * off * sign) / 16 + 0.5)
					local z = 16 * floor((spine.z[i] + dx * off * sign) / 16 + 0.5)
					local y = Spring.GetGroundHeight(x, z)
					if ctx.BuildAllowed(side.teamID, udid, x, z, 0)
							and Spring.TestBuildOrder(udid, x, y, z, 0) == 2
							and #Spring.GetUnitsInCylinder(x, z, half + 48) == 0 then
						return x, y, z
					end
				end
			end
		end
	end
end

-- research points one commander type needs for its next tech upgrade
local techCost = {}
do
	local ok, morphDefs = pcall(VFS.Include, "gamedata/morph_defs.lua")
	if ok and type(morphDefs) == "table" then
		for name, list in pairs(morphDefs) do
			local ud = UnitDefNames[name]
			local first = type(list) == "table" and (list[1] or list)
			if ud and isCommander[ud.id] and type(first) == "table" and tonumber(first.research) then
				techCost[ud.id] = tonumber(first.research)
			end
		end
	end
end

-- Weapon and armor upgrades for the whole team (game_team_upgrades.lua), paid
-- in research points like the commander's tech upgrades. Tech comes first:
-- the points for the next tech level are never spent on these.
local function Upgrades(side, brain)
	local TU, R = GG.TeamUpgrades, GG.Research
	if not (tune.upgrades and TU and R) then return end
	local teamID = side.teamID
	local track, cost
	for _, name in ipairs({ "weapons", "armor" }) do
		local c = TU.GetNextCost(teamID, name)
		-- the cheaper next step first; weapons before armor when they cost the same
		if c and (not cost or c < cost) then track, cost = name, c end
	end
	if not track then return end
	if R.Get(teamID) >= cost + (brain.techReserve or 0) then
		if TU.Purchase(teamID, track) and cfg.logAI then
			Log(("ai team %d: %s upgrade, level %d"):format(teamID, track, TU.GetLevel(teamID, track)))
		end
	end
end

local function Command(side, brain, frame)
	local teamID = side.teamID
	local comID = ctx.AnyCommander(teamID)
	if comID then
		brain.techReserve = techCost[Spring.GetUnitDefID(comID)] or 0
	end
	Upgrades(side, brain)
	if not comID or not side.spawner then return end
	local comDef = Spring.GetUnitDefID(comID)

	-- every tech upgrade, as soon as it is there to take (unit_morph.lua holds
	-- the order until the research points are there)
	if brain.morphAsked ~= comID then
		for _, cd in ipairs(Spring.GetUnitCmdDescs(comID) or {}) do
			if cd.id >= CMD_MORPH and cd.id < CMD_MORPH_END and not cd.disabled then
				spGiveOrder(comID, cd.id, {}, 0)
				brain.morphAsked = comID
				break
			end
		end
	end

	local health, maxHealth = Spring.GetUnitHealth(comID)
	local ex, ez, dx, dz = ctx.ExitOf(side)
	local sx, _, sz = spGetUnitPosition(side.spawner)
	local busy = Spring.GetUnitCommands(comID, 2)
	local building = false
	for _, c in ipairs(busy or {}) do
		if c.id < 0 then building = true end
	end

	-- hurt: back behind the spawner
	if health and health < maxHealth * tune.retreatHealth then
		if not brain.retreating then
			brain.retreating = true
			spGiveOrder(comID, CMD_MOVE, { sx - dx * 260, Spring.GetGroundHeight(sx - dx * 260, sz - dz * 260), sz - dz * 260 }, 0)
		end
		return
	end
	if brain.retreating and health and health > maxHealth * 0.7 then brain.retreating = false end
	if brain.retreating or building then return end

	-- the enemy at the gates: a turret
	local hp, maxHp = Spring.GetUnitHealth(side.spawner)
	local threat = 0
	for _, unitID in ipairs(Spring.GetUnitsInCylinder(sx, sz, tune.threatRadius)) do
		if not Spring.AreTeamsAllied(Spring.GetUnitTeam(unitID), teamID) then threat = threat + 1 end
	end
	if frame >= (brain.nextTurret or 0) and (threat >= tune.threatUnits or (hp and hp < maxHp * 0.85)) then
		local limit = min(tune.maxTurrets, 1 + floor(frame / (30 * tune.turretEverySeconds)))
		if Turrets(side) < limit then
			local metal = Spring.GetTeamResources(teamID, "metal")
			local mix = EnemyMix(side)
			local options = {}
			for _, optID in ipairs(UnitDefs[comDef].buildOptions or {}) do
				if allowedStruct[optID] and #weaponsOf[optID] > 0 and price[optID] <= metal
						and ctx.TechAllows(optID, teamID) then
					options[#options + 1] = optID
				end
			end
			if #options > 0 then
				local theory = Theory(side, brain, options, mix)
				local pick = options[1]
				for i = 2, #options do
					if theory[options[i]] > theory[pick] then pick = options[i] end
				end
				local x, y, z = FindSpot(side, pick)
				if x then
					spGiveOrder(comID, -pick, { x, y, z, 0 }, 0)
					brain.nextTurret = frame + 30 * 20
					if cfg.logAI then Log(("ai team %d: turret %s"):format(teamID, UnitDefs[pick].name)) end
					return
				end
			end
		end
	end

	-- otherwise it stands guard in front of its spawner
	if not busy or #busy == 0 then
		local gx, gz = ex + dx * tune.guardAhead, ez + dz * tune.guardAhead
		local cx, _, cz = spGetUnitPosition(comID)
		if (cx - gx) ^ 2 + (cz - gz) ^ 2 > 200 ^ 2 then
			spGiveOrder(comID, CMD_FIGHT, { gx, Spring.GetGroundHeight(gx, gz), gz }, 0)
		end
	end
end

--------------------------------------------------------------------------------
-- What main.lua calls
--------------------------------------------------------------------------------

AI.IsAITeam = IsAITeam

function AI.Any() return count > 0 end

function AI.AddSide(side)
	brains[side] = {
		spent = {},   -- [unitDefID] = metal value of that type sent into the field
		done  = {},   -- [unitDefID] = metal value of enemy that type destroyed
	}
	count = count + 1
	brainSides[count] = side
	Log(("team %d is played by the Warpath AI"):format(side.teamID))
end

function AI.UnitSpawned(unitID, unitDefID, side)
	local brain = brains[side]
	if brain then
		brain.spent[unitDefID] = (brain.spent[unitDefID] or 0) + price[unitDefID]
	end
end

function AI.UnitDamaged(unitID, unitDefID, teamID, damage, attackerDefID, attackerTeam)
	local side = sideOfTeam[attackerTeam]
	local brain = side and brains[side]
	if not brain or not attackerDefID or isCommander[attackerDefID] then return end
	if UnitDefs[attackerDefID].isImmobile or Spring.AreTeamsAllied(attackerTeam, teamID) then return end
	-- only the health the hit really took away counts: a shell that does ten
	-- times a small unit's health has destroyed one small unit, not ten
	local left = Spring.GetUnitHealth(unitID)
	if left then
		local had = left + damage
		if had <= 0 then return end
		if damage > had then damage = had end
	end
	local worth = damage / Health(unitDefID) * metalCost[unitDefID]
	if isSpawnerDef[unitDefID] then worth = worth * tune.spawnerBonus end
	brain.done[attackerDefID] = (brain.done[attackerDefID] or 0) + worth
end

function AI.UnitDestroyed() end

function AI.BeforeWave(side, waveNumber)
	local brain = brains[side]
	if brain then Shop(side, brain, waveNumber) end
end

function AI.Second(frame)
	local second = floor(frame / 30)
	for i = 1, count do
		local side = brainSides[i]
		local brain = brains[side]
		if not side.out and (second + side.id) % tune.commandEvery == 0 then
			Command(side, brain, frame)
		end
	end
end

return AI

end
