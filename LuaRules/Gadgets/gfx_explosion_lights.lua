
function gadget:GetInfo()
    return {
        name      = "Explosion_lights",
        desc      = "",
        author    = "Floris",
        date      = "April 2017",
        license   = "GNU GPL, v2 or later",
        layer     = 0,
        enabled   = true
    }
end

if gadgetHandler:IsSyncedCode() then

    -- SF: every weapon explosion is relayed. The lights/distortion configs
    -- (DeferredLightsGL4WeaponsConfig / DistortionGL4WeaponsConfig) decide
    -- per weapon what, if anything, to show; the old per-type watch list here
    -- silently dropped StarburstLauncher, AircraftBomb, TorpedoLauncher,
    -- LightningCannon and DGun explosions before they ever reached a widget.
    local cannonWeapons = {}   -- weapons that get a barrelfire (muzzle) event
    local watchedProjectiles = {}

    -- SF: LightningCannon bolts are drawn by LuaUI (gfx_lightning_gl4.lua); the
    -- engine bolt is hidden in alldefs_post. The engine creates the bolt
    -- projectile and then raises the explosion with that projectile's ID, so
    -- Explosion alone yields both ends: the projectile position is the muzzle
    -- and the explosion position is the true hit point (unit, ground, water
    -- surface or shield).
    local lightningWeapons = {}
    local spGetProjectilePosition = Spring.GetProjectilePosition
    local spGetUnitPosition = Spring.GetUnitPosition
    local spGetUnitVelocity = Spring.GetUnitVelocity
    local spGetUnitAllyTeam = Spring.GetUnitAllyTeam

    function gadget:Initialize()
        for wdid, wd in pairs(WeaponDefs) do
            Script.SetWatchExplosion(wdid, true)
            local wtype = wd.type
            if wtype == "LightningCannon" and not (wd.customParams and wd.customParams.bolt_engine) then
                lightningWeapons[wdid] = true
            end
            if wtype == "Cannon" or wtype == "LaserCannon" or wtype == "DGun" then
                local minDamage = (wtype == "LaserCannon") and 10 or 20
                if (wd.damages[0] or 0) >= minDamage then
                    cannonWeapons[wdid] = true
                    watchedProjectiles[wdid] = true
                    Script.SetWatchProjectile(wdid, true)
                end
            end
        end
    end
    function gadget:Shutdown()
        for wdid in pairs(WeaponDefs) do
            Script.SetWatchExplosion(wdid, false)
        end
        for wdid in pairs(watchedProjectiles) do
            Script.SetWatchProjectile(wdid, false)
        end
    end

    function gadget:Explosion(weaponID, px, py, pz, ownerID, projectileID)
        SendToUnsynced("explosion_light", px, py, pz, weaponID, ownerID)
        if lightningWeapons[weaponID] then
            local sx, sy, sz
            if projectileID and projectileID >= 0 then
                sx, sy, sz = spGetProjectilePosition(projectileID)
            end
            local vx, vy, vz, allyTeam = 0, 0, 0, -1
            if ownerID then
                if not sx then
                    -- no projectile to read (should not happen): fall back to the unit midpoint
                    local _, _, _, mx, my, mz = spGetUnitPosition(ownerID, true)
                    sx, sy, sz = mx, my, mz
                end
                local ux, uy, uz = spGetUnitVelocity(ownerID)
                if ux then vx, vy, vz = ux, uy, uz end
                allyTeam = spGetUnitAllyTeam(ownerID) or -1
            end
            if sx then
                SendToUnsynced("lightning_bolt", sx, sy, sz, px, py, pz, weaponID, ownerID or -1, allyTeam, vx, vy, vz)
            end
        end
    end

    function gadget:ProjectileCreated(projectileID, ownerID, weaponID)		-- needs: Script.SetWatchProjectile(weaponDefID, true)
		if cannonWeapons[weaponID] then	-- optionally disable this to pass through missiles too
			local px, py, pz = Spring.GetProjectilePosition(projectileID)
			SendToUnsynced("barrelfire_light", px, py, pz, weaponID, ownerID)
		end
    end

else

-------------------------------------------------------------------------------
-- Unsynced
-------------------------------------------------------------------------------

    local myAllyID = Spring.GetMyAllyTeamID()
    local spGetUnitAllyTeam = Spring.GetUnitAllyTeam
	local spIsPosInLos = Spring.IsPosInLos
	local spGetSpectatingState = Spring.GetSpectatingState

    function gadget:PlayerChanged(playerID)
        if playerID == Spring.GetMyPlayerID() then
            myAllyID = Spring.GetMyAllyTeamID()
        end
    end

    local function SpawnExplosion(_,px,py,pz, weaponID, ownerID)
        if Script.LuaUI("GadgetWeaponExplosion") or Script.LuaUI("GadgetWeaponExplosionGrass") then
            if ownerID ~= nil then
                if spGetUnitAllyTeam(ownerID) == myAllyID or spIsPosInLos(px, py, pz, myAllyID) or select(2, spGetSpectatingState()) then
					if Script.LuaUI("GadgetWeaponExplosion") then
						Script.LuaUI.GadgetWeaponExplosion(px, py, pz, weaponID, ownerID)
					end
					if Script.LuaUI("GadgetWeaponExplosionGrass") then
						Script.LuaUI.GadgetWeaponExplosionGrass(px, py, pz, weaponID, ownerID)
					end
                end
            elseif Script.LuaUI("GadgetWeaponExplosion") then
                -- dont know when this happens and if we should show the explosion...
                Script.LuaUI.GadgetWeaponExplosion(px, py, pz, weaponID)
            end
        end
    end

    local function SpawnBarrelfire(_,px,py,pz, weaponID, ownerID)
        if Script.LuaUI("GadgetWeaponBarrelfire") then
            if ownerID ~= nil then
                if spGetUnitAllyTeam(ownerID) == myAllyID or spIsPosInLos(px, py, pz, myAllyID) then
                    Script.LuaUI.GadgetWeaponBarrelfire(px, py, pz, weaponID, ownerID)
                end
            else
                -- dont know when this happens and if we should show the explosion...
                Script.LuaUI.GadgetWeaponBarrelfire(px, py, pz, weaponID)
            end
        end
    end

    -- SF: lightning bolts. Shown in full when the shooter is allied, the
    -- muzzle is in LOS or the viewer has full view. When only the hit point is
    -- in LOS the bolt is still sent, flagged so the widget fades it out toward
    -- the unseen shooter instead of drawing a line back to its position.
    local function SpawnLightningBolt(_, sx, sy, sz, ex, ey, ez, weaponID, ownerID, ownerAllyTeam, vx, vy, vz)
        if not Script.LuaUI("GadgetLightningBolt") then return end
        local _, fullview = spGetSpectatingState()
        local startVisible = fullview or ownerAllyTeam == myAllyID or spIsPosInLos(sx, sy, sz, myAllyID)
        if startVisible then
            Script.LuaUI.GadgetLightningBolt(sx, sy, sz, ex, ey, ez, weaponID, ownerID, ownerAllyTeam, vx, vy, vz, false)
        elseif spIsPosInLos(ex, ey, ez, myAllyID) then
            Script.LuaUI.GadgetLightningBolt(sx, sy, sz, ex, ey, ez, weaponID, ownerID, ownerAllyTeam, 0, 0, 0, true)
        end
    end

    function gadget:Initialize()
        gadgetHandler:AddSyncAction("explosion_light", SpawnExplosion)
        gadgetHandler:AddSyncAction("barrelfire_light", SpawnBarrelfire)
        gadgetHandler:AddSyncAction("lightning_bolt", SpawnLightningBolt)
    end

    function gadget:Shutdown()
        gadgetHandler.RemoveSyncAction("explosion_light")
        gadgetHandler.RemoveSyncAction("barrelfire_light")
        gadgetHandler.RemoveSyncAction("lightning_bolt")
    end
end
