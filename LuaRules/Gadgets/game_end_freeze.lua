function gadget:GetInfo()
	return {
		name    = "Game End Freeze",
		desc    = "Freezes the battlefield once the game is over: no orders, no construction, nothing moves.",
		author  = "",
		date    = "2026",
		license = "GNU GPL, v2 or later",
		layer   = 1000000, -- asked first (the handler goes from the highest layer down), so nothing else acts on a refused order
		enabled = true,
	}
end

if not gadgetHandler:IsSyncedCode() then
	return
end

--------------------------------------------------------------------------------
-- The engine keeps simulating after the game is declared over: factories keep
-- producing, units keep walking and shooting, and orders are still accepted.
-- An autohost quits at once so nobody sees it there, but in a locally hosted
-- game the battle carries on behind the end screen.
--
-- When the game ends this gadget:
--   * tells every unit to stop and hold fire,
--   * pins every mobile unit where it is (aircraft included, so nothing lands
--     or circles), and tells its script that it has stopped moving, so walk
--     cycles, tracks and the like wind down,
--   * refuses every further order, build step, capture step and new unit.
-- Shots already in the air still land, and animations and effects carry on,
-- so the scene settles rather than snapping to a still picture.
--------------------------------------------------------------------------------

local frozen = false

local CMD_STOP       = CMD.STOP
local CMD_FIRE_STATE = CMD.FIRE_STATE

-- A pinned unit never comes to rest as far as the engine is concerned (its
-- move type is swapped out from under the stop order), so the engine never
-- calls the script's StopMoving and a walker would stride on the spot for
-- good. The call is made here instead.
local function StopMovingAnimation(unitID)
	local env = Spring.UnitScript.GetScriptEnv(unitID)
	if env then
		local StopMoving = env.script and env.script.StopMoving
		if StopMoving then
			Spring.UnitScript.CallAsUnit(unitID, StopMoving)
		end
	elseif Spring.GetCOBScriptID(unitID, "StopMoving") then
		Spring.CallCOBScript(unitID, "StopMoving", 0)
	end
end

local function FreezeUnit(unitID)
	Spring.GiveOrderToUnit(unitID, CMD_FIRE_STATE, {0}, 0)
	Spring.GiveOrderToUnit(unitID, CMD_STOP, {}, 0)

	local unitDefID = Spring.GetUnitDefID(unitID)
	local ud = unitDefID and UnitDefs[unitDefID]
	if ud and ud.canMove and not ud.isImmobile
			and not Spring.GetUnitIsBeingBuilt(unitID)
			and not Spring.GetUnitTransporter(unitID) then
		Spring.MoveCtrl.Enable(unitID)
		Spring.MoveCtrl.SetVelocity(unitID, 0, 0, 0)
		Spring.MoveCtrl.SetRotationVelocity(unitID, 0, 0, 0)
		pcall(StopMovingAnimation, unitID) -- a broken unit script must not leave the rest unfrozen
	end
end

local function Freeze()
	if frozen then
		return
	end
	-- the orders above have to get past our own AllowCommand, so the flag
	-- goes up only after they are given
	local units = Spring.GetAllUnits()
	for i = 1, #units do
		FreezeUnit(units[i])
	end
	frozen = true
end

function gadget:GameOver()
	Freeze()
end

function gadget:GameFrame(n)
	-- the callin is not delivered in every situation; the poll is the backstop
	if not frozen and n % 15 == 0 and Spring.IsGameOver() then
		Freeze()
	end
end

function gadget:AllowCommand()
	return not frozen
end

function gadget:AllowUnitCreation()
	return not frozen
end

function gadget:AllowUnitBuildStep()
	return not frozen
end

function gadget:AllowFeatureBuildStep()
	return not frozen
end

function gadget:AllowUnitCaptureStep()
	return not frozen
end

function gadget:AllowUnitTransfer()
	return not frozen
end
