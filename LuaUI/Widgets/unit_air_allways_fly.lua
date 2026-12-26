--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
function widget:GetInfo()
    return {
        name      = "Aircraft on Always Fly Mode",
        desc      = "Setting aircraft on Fly mode",
        author    = "[teh]decay",
        date      = "29 sept 2013",
        license   = "GNU GPL, v2 or later",
        version   = 1,
        layer     = 5,
        enabled   = true  --  loaded by default?
    }
end

-------------------------------

local spGiveOrderToUnit = Spring.GiveOrderToUnit
local spGetMyTeamId = Spring.GetMyTeamID
local spGetTeamUnits = Spring.GetTeamUnits
local spGetUnitDefID = Spring.GetUnitDefID
--------------------------------------------------------------------------------


function widget:Update()

end

function widget:UnitCreated(unitID, unitDefID, teamID, builderID)
    if(teamID == spGetMyTeamId()) then
        switchAircraftToFlyMode(unitID, unitDefID)
    end
end

function widget:UnitTaken(unitID, unitDefID, unitTeam, newTeam)
    if(newTeam == spGetMyTeamId()) then
        switchAircraftToFlyMode(unitID, unitDefID)
    end
end


function widget:UnitGiven(unitID, unitDefID, unitTeam, oldTeam)
    if(unitTeam == spGetMyTeamId()) then
        switchAircraftToFlyMode(unitID, unitDefID)
    end
end


function switchAircraftToFlyMode(unitID, unitDefID)
     if (unitDefID == UnitDefNames["fedairplant"].id or
         unitDefID == UnitDefNames["fedairengineer"].id or
         unitDefID == UnitDefNames["fedsparrow"].id or
         unitDefID == UnitDefNames["fedcrow"].id or
         unitDefID == UnitDefNames["fedosprey"].id or
         unitDefID == UnitDefNames["fedhawk"].id or
         unitDefID == UnitDefNames["fedcondor"].id or
         unitDefID == UnitDefNames["fedeagle"].id or
         unitDefID == UnitDefNames["fedfalcon"].id or
         unitDefID == UnitDefNames["lozairplant"].id or
         unitDefID == UnitDefNames["lozairengineer"].id or
         unitDefID == UnitDefNames["lozwasp"].id or
         unitDefID == UnitDefNames["lozbumblebee"].id or
         unitDefID == UnitDefNames["lozmantis"].id or
         unitDefID == UnitDefNames["lozdragonfly"].id or
         unitDefID == UnitDefNames["lozhornet"].id or
         unitDefID == UnitDefNames["lozcrane"].id or
         unitDefID == UnitDefNames["lozlocust"].id or
         unitDefID == UnitDefNames["loztitan"].id) then
         spGiveOrderToUnit(unitID, CMD.IDLEMODE, { 0 }, {})
     end
end

function widget:PlayerChanged(playerID)
    local _, _, spec = Spring.GetPlayerInfo(Spring.GetMyPlayerID())
    if spec then
        widgetHandler:RemoveWidget()
        return false
    end
end


function widget:Initialize()
    local _, _, spec, teamId = Spring.GetPlayerInfo(Spring.GetMyPlayerID())
    if spec then
        widgetHandler:RemoveWidget()
        return false
    end

    for _, unitID in ipairs(spGetTeamUnits(teamId)) do  -- init existing labs
        switchAircraftToFlyMode(unitID, spGetUnitDefID(unitID))
    end

    return true
end


--------------------------------------------------------------------------------
--------------------------------------------------------------------------------

