function gadget:GetInfo()
	return {
		name    = "Light Target Weapons",
		desc    = "Weapons marked for it pick their own targets: light units first, and not the one a twin gun already has",
		author  = "SplinterFaction Team",
		date    = "2026-12-13",
		license = "GNU GPL, v2 or later",
		layer   = 0,
		enabled = true,
	}
end

--------------------------------------------------------------------------------
--
--  The engine gives every weapon on a unit the same idea of the best target,
--  so a tank's small guns end up shooting whatever its main gun shoots. A
--  weapon with
--
--      customparams = { light_targeting = "1" }
--
--  chooses for itself instead (the Mammoth's lightning cannons):
--
--    * a target one shot would kill is the first choice; the more shots a
--      target would take, the further down the list it goes
--    * a target that another weapon of the same kind on the same unit is
--      already shooting at goes down the list as well, so twin guns spread
--      their fire
--
--  Nothing is ever refused: with one enemy in range every gun shoots at it.
--  Hold fire, return fire, an attack order from the player and Set Target all
--  override this: the guns then do what the rest of the unit does.
--
--  The engine's priority is "lower is better", and it favours expensive
--  targets strongly, so its value is not scaled here but replaced: the number
--  of shots decides, and the engine's value only breaks ties. The gadget
--  handler keeps the highest value any gadget returns, and what is returned
--  here is always above the engine's own.
--
--------------------------------------------------------------------------------

if not gadgetHandler:IsSyncedCode() then
	return false
end

local MAX_SHOTS_COUNTED = 1000 -- a target worth more shots than this is no worse than one worth this many
local SHOT_STEP = 100000       -- one shot more outweighs anything the engine's own value says
local SHARED_TARGET_MULT = 5  -- how much worse a target is when a twin gun already has it

local spGetUnitHealth       = Spring.GetUnitHealth
local spGetUnitRulesParam   = Spring.GetUnitRulesParam
local spGetUnitDefID        = Spring.GetUnitDefID
local spGetUnitWeaponTarget = Spring.GetUnitWeaponTarget
local spValidUnitID         = Spring.ValidUnitID
local spGetUnitCurrentCommand = Spring.GetUnitCurrentCommand
local spGetUnitStates       = Spring.GetUnitStates

local CMD_ATTACK   = CMD.ATTACK
local OPT_INTERNAL = CMD.OPT_INTERNAL

local lightWeapon = {} -- weaponDefID -> damage of one shot
for weaponDefID, wd in pairs(WeaponDefs) do
	if wd.customParams and wd.customParams.light_targeting then
		lightWeapon[weaponDefID] = math.max(1, (wd.damages and wd.damages[0]) or 1)
		if Script.SetWatchAllowTarget then
			Script.SetWatchAllowTarget(weaponDefID, true)
		elseif Script.SetWatchWeapon then
			Script.SetWatchWeapon(weaponDefID, true)
		end
	end
end

-- unitDefID -> { [weaponNum] = { the other weapon numbers with the same def } }
local twins = {}
for unitDefID, ud in pairs(UnitDefs) do
	local byDef = {}
	for num, w in ipairs(ud.weapons) do
		if lightWeapon[w.weaponDef] then
			byDef[w.weaponDef] = byDef[w.weaponDef] or {}
			table.insert(byDef[w.weaponDef], num)
		end
	end
	for _, nums in pairs(byDef) do
		twins[unitDefID] = twins[unitDefID] or {}
		for _, num in ipairs(nums) do
			local others = {}
			for _, other in ipairs(nums) do
				if other ~= num then
					others[#others + 1] = other
				end
			end
			twins[unitDefID][num] = others
		end
	end
end

function gadget:Initialize()
	if not next(lightWeapon) then
		gadgetHandler:RemoveGadget(self)
	end
end

-- The unit itself locks on to one enemy and hands it to every weapon. Saying
-- "check" here makes the engine look for a target for this weapon anyway.
--
-- That answer replaces the engine's own rule, which is also what keeps a
-- weapon quiet on hold fire and on the target a player gave it. So the
-- engine's rule is left in place (the second value) whenever the player has
-- a say: the unit is not on fire at will, it has an attack order of the
-- player's, or it has a Set Target.
local FIRE_AT_WILL = 2

local function PlayerChoseTarget(unitID)
	local cmdID, options = spGetUnitCurrentCommand(unitID)
	if cmdID == CMD_ATTACK and (options or 0) % (2 * OPT_INTERNAL) < OPT_INTERNAL then
		return true
	end
	-- Set Target (unit_target_on_the_move.lua) keeps these; -1 or unset is "none".
	-- Its GG.GetUnitTarget is not used: it reports a target for a unit that
	-- never had one.
	local targetID = spGetUnitRulesParam(unitID, "targetID")
	if targetID and targetID >= 0 then
		return true
	end
	local x = spGetUnitRulesParam(unitID, "targetCoordX")
	return (x and x >= 0) or false
end

function gadget:AllowWeaponTargetCheck(attackerID, attackerWeaponNum, attackerWeaponDefID)
	if lightWeapon[attackerWeaponDefID or -1]
			and spGetUnitStates(attackerID, false) == FIRE_AT_WILL
			and not PlayerChoseTarget(attackerID) then
		return true, false
	end
	return false, true
end

function gadget:AllowWeaponTarget(attackerID, targetID, attackerWeaponNum, attackerWeaponDefID, defPriority)
	local shotDamage = lightWeapon[attackerWeaponDefID or -1]
	if not shotDamage or not defPriority or not targetID or not spValidUnitID(targetID) then
		return true
	end

	local health = spGetUnitHealth(targetID) or 0
	local shield = spGetUnitRulesParam(targetID, "personalShield") or 0
	local shots = math.max(1, math.min(MAX_SHOTS_COUNTED, math.ceil((health + shield) / shotDamage)))

	local others = (twins[spGetUnitDefID(attackerID) or -1] or {})[attackerWeaponNum]
	if others then
		for i = 1, #others do
			local targetType, _, otherTarget = spGetUnitWeaponTarget(attackerID, others[i])
			if targetType == 1 and otherTarget == targetID then
				shots = shots * SHARED_TARGET_MULT
				break
			end
		end
	end

	-- The shots decide; the engine's own value (nearer and easier to turn to
	-- is better) only settles ties between targets worth the same shots.
	return true, shots * SHOT_STEP + math.min(defPriority, SHOT_STEP - 1)
end
