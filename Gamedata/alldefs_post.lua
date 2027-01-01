--------------------------
-- DOCUMENTATION
-------------------------

-- SplinterFaction contains weapondefs in its unitdef files
-- Standalone weapondefs are only loaded by Spring after unitdefs are loaded
-- So, if we want to do post processing and include all the unit+weapon defs, and have the ability to bake these changes into files, we must do it after both have been loaded
-- That means, ALL UNIT AND WEAPON DEF POST PROCESSING IS DONE HERE

-- What happens:
-- unitdefs_post.lua calls the _Post functions for unitDefs and any weaponDefs that are contained in the unitdef files
-- unitdefs_post.lua writes the corresponding unitDefs to customparams (if wanted)
-- weapondefs_post.lua fetches any weapondefs from the unitdefs,
-- weapondefs_post.lua fetches the standlaone weapondefs, calls the _post functions for them, writes them to customparams (if wanted)
-- strictly speaking, alldefs.lua is a misnomer since this file does not handle armordefs, featuredefs or movedefs

-- Switch for when we want to save defs into customparams as strings (so as a widget can then write them to file)
-- The widget to do so can be found in 'etc/Lua/bake_unitdefs_post'
SaveDefsToCustomParams = false

-------------------------
-- Process relevant modoptions and gamewide features first
-------------------------

local unitHealthModifier = 100
if (Spring.GetModOptions) then
	local modOptions = Spring.GetModOptions()
	if modOptions.unithealthmodifier ~= nil then
		unitHealthModifier = tonumber(modOptions.unithealthmodifier)
	end
end

unitHealthModifier = unitHealthModifier * 0.01

local canFactoriesBeAssisted = true
local canBuildersBeAssisted = true
local canAnyUnitsReclaim = true
local useDefaultNanospray = true

-------------------------
-- DEFS POST PROCESSING
-------------------------

function tobool(val)
	local t = type(val)
	if (t == 'nil') then
		return false
	elseif (t == 'boolean') then
		return val
	elseif (t == 'number') then
		return (val ~= 0)
	elseif (t == 'string') then
		return ((val ~= '0') and (val ~= 'false'))
	end
	return false
end

-- process unitdef
-- the E->M converters' multipliers: the same table the output gadget works from
local metalMakerMultipliers = VFS.Include("gamedata/configs/metal_makers.lua").multipliers

function UnitDef_Post(name, uDef)

	-- A unit a map brings along (or any def written without customParams) has
	-- no customparams table. Everything below, and ModOptions_Post, reads it
	-- freely, so every def gets one: empty means "not one of this game's units".
	uDef.customparams = uDef.customparams or {}
	uDef.unitname = uDef.unitname or name   -- same reason: a def without one is known by its key

	-- Transports carry by slots and tech level (LuaRules/Gadgets/unit_transport_slots.lua).
	-- The engine's own limits are set out of the way so they never get a say.
	if tonumber(uDef.transportcapacity or 0) > 0 then
		uDef.transportcapacity = 1000
		uDef.transportsize     = 1000
		uDef.transportmass     = 100000000
		uDef.mintransportsize  = 0
		uDef.mintransportmass  = 0
	end

	-- An E->M converter's description says how much it multiplies the map's metal spot value by
	local makerMultiplier = metalMakerMultipliers[name] or metalMakerMultipliers[uDef.unitname or ""]
	if makerMultiplier then
		-- (this function is run more than once over a definition: add it only once)
		local note = string.format(" (x%g extraction)", makerMultiplier)
		local description = uDef.description or ""
		if description:sub(-#note) ~= note then
			uDef.description = description .. note
		end
	end

	--------------------------------------------------------------------------------
	--------------------------------------------------------------------------------
	--Set format for Buildpics
	local buildpicfilename = uDef.unitname .. ".png"
	uDef.buildpic = tostring(buildpicfilename)
	--Spring.Echo (buildpicfilename .. " <-> " .. uDef.buildpicname)


	local function disableunits(unitlist)
		for name, ud in pairs(UnitDefs) do
			if (ud.buildoptions) then
				for _, toremovename in ipairs(unitlist) do
					for index, unitname in pairs(ud.buildoptions) do
						if (unitname == toremovename) then
							table.remove(ud.buildoptions, index)
						end
					end
				end
			end
		end
	end

	-- Allow all unit to see planes high above
	-- This ties in with the global Cylinder Targetting
	-- Default airsightdistance is sightdistance * 1.5
	--uDef.airsightdistance = uDef.sightdistance * 2 --No longer needed
	--Spring.Echo(uDef.name)
	--Spring.Echo(uDef.sightdistance)
	if uDef.sightdistance and uDef.airsightdistance == uDef.sightdistance * 1.5 then
		uDef.airsightdistance = uDef.sightdistance
	end

	--------------------------------------------------------------------------------
	----- Set building Mask 0 for all mobile units and hovers
	--------------------------------------------------------------------------------
	--
	if uDef.customparams and (uDef.customparams.unittype == "mobile" or uDef.customparams.unittype == "hover") then
		uDef.buildingmask = 0
	end

	--------------------------------------------------------------------------------
	----- 3dbuildrange for all non plane builders
	--------------------------------------------------------------------------------
	--
	--[[
	for name, ud in pairs(UnitDefs) do
	  if (tobool(ud.isBuilder) and not tobool(ud.canfly)) then
		ud.buildrange3d = true
	  end
	end
	--]]

	--------------------------------------------------------------------------------
	----- turn off unit collision check for planes
	--------------------------------------------------------------------------------
	--
	if uDef.canfly then
		uDef.collide = false
	end

	--------------------------------------------------------------------------------
	----- Calculate mincloakdistance based on unit footprint size
	--------------------------------------------------------------------------------
	--
	--[[
	local sqrt = math.sqrt

	local fx = uDef.footprintx and tonumber(uDef.footprintx) or 1
	local fz = uDef.footprintz and tonumber(uDef.footprintz) or 1
	local radius = 8 * sqrt((fx * fx) + (fz * fz))
	if uDef.customparams and uDef.customparams.decloakradiusmodifier then
		uDef.mincloakdistance = (radius * uDef.customparams.decloakradiusmodifier)
	elseif uDef.customparams and uDef.customparams.decloakradiushalved then
		uDef.mincloakdistance = (radius * 1.5)
	else
		uDef.mincloakdistance = (radius * 2)
	end
	]]--

	--------------------------------------------------------------------------------
	----- Engine Kludge Removal
	--------------------------------------------------------------------------------
	--
	uDef.activateWhenBuilt  = true

	--------------------------------------------------------------------------------
	--------------------------------------------------------------------------------
	if uDef.maxreversevelocity then
		if uDef.customparams and uDef.customparams.factionname == "Neutral" then
			uDef.maxreversevelocity = uDef.maxvelocity * 0.85
		end
		if uDef.customparams and uDef.customparams.factionname == "Federation of Kala" then
			uDef.maxreversevelocity = uDef.maxvelocity * 0
		end
		if uDef.customparams and uDef.customparams.factionname == "Loz Alliance" then
			uDef.maxreversevelocity = uDef.maxvelocity * 0.25
		end
	end

	--------------------------------------------------------------------------------
	-----Override groundplate used
	--------------------------------------------------------------------------------
	if uDef.usegrounddecal == true then
		uDef.usegrounddecal = false
	end
	if uDef.usegrounddecal == true and uDef.customparams and uDef.customparams.customgrounddecal ~= true then
		if uDef.customparams and uDef.customparams.factionname == "Neutral" or
				uDef.customparams and uDef.customparams.factionname == "Federation of Kala" or
				uDef.customparams and uDef.customparams.factionname == "Loz Alliance" then
			uDef.buildinggrounddecaltype = "groundplate.dds"
			--Make decals sizing easy
			if uDef.footprintx ~= nil and uDef.footprintz ~= nil then
				uDef.buildinggrounddecalsizex = uDef.footprintx + 2
				uDef.buildinggrounddecalsizey = uDef.footprintz + 2
				uDef.buildinggrounddecaldecayspeed = 0.9
			else
				Spring.Echo("[AllDefsPost] " .. uDef.name .. " Does not have it's footprint defined")
			end
		end
		if uDef.customparams and uDef.customparams.factionname == "zaal" then
			uDef.buildinggrounddecaltype = "zgroundtexture2.dds"
		end
		if uDef.customparams and uDef.customparams.factionname == "pattern" then
			uDef.buildinggrounddecaltype = "groundplate.dds"
		end
	end

	--------------------------------------------------------------------------------
	----- Turn on/off nanospray globally
	--------------------------------------------------------------------------------
	if useDefaultNanospray == true then
		if uDef.shownanospray == nil or uDef.shownanospray == false then
			uDef.shownanospray = true
		end
	else
		if uDef.shownanospray == nil or uDef.shownanospray == true then
			uDef.shownanospray = false
		end
	end

	if uDef.customparams and uDef.customparams.corpse	== nil then
		uDef.customparams.corpse = uDef.unitname .. "_dead"
	end

	--------------------------------------------------------------------------------
	----- Disable Engine Autoheal
	--------------------------------------------------------------------------------
	uDef.autoheal = 0
	uDef.idletime = 0
	uDef.idleautoheal = 0


	--------------------------------------------------------------------------------
	----- Can units be repaired via nanolathe?
	--------------------------------------------------------------------------------
	uDef.repairable = false

	--------------------------------------------------------------------------------
	----- Use per piece collision volumes
	----- !Potentially very expensive!
	--------------------------------------------------------------------------------

	uDef.usePieceCollisionVolumes = false

	if uDef.turnrate ~= nil and uDef.canfly ~= true then

	elseif uDef.canfly == true and uDef.hoverattack == true then
		uDef.turnrate = 250
	end

	--[[
		if uDef.name == "Crane" then
			Spring.Echo(uDef.name)

			Spring.Echo("AirHoverfactor " .. tostring(uDef.airhoverfactor))
			Spring.Echo("BankingAllowed " .. tostring(uDef.bankingallowed))
			Spring.Echo("WingDrag " .. tostring(uDef.wingdrag))
			Spring.Echo("WingAngle " .. tostring(uDef.wingangle))
			Spring.Echo("FrontToSpeed " .. tostring(uDef.fronttospeed))
			Spring.Echo("SpeedToFront " .. tostring(uDef.speedtofront))
			Spring.Echo("CrashDrag " .. tostring(uDef.crashdrag))
			Spring.Echo("MaxBank " .. tostring(uDef.maxbank))
			Spring.Echo("MaxPitch " .. tostring(uDef.maxpitch))
			Spring.Echo("TurnRadius " .. tostring(uDef.turnradius))
			Spring.Echo("VerticalSpeed " .. tostring(uDef.verticalspeed))
			Spring.Echo("MaxAileron " .. tostring(uDef.maxaileron))
			Spring.Echo("MaxElevator " .. tostring(uDef.maxelevator))
			Spring.Echo("MaxRudder " .. tostring(uDef.maxrudder))
			Spring.Echo("MaxACC " .. tostring(uDef.maxacc))
			Spring.Echo("AttackSafetyDistance " .. tostring(uDef.attacksafetydistance))
			Spring.Echo("TurnRate " .. tostring(uDef.turnrate))
		end
	]]--
	if uDef.name == nil then
		uDef.name = uDef.unitname
		Spring.Echo("[AllDefs Post] Unit " .. uDef.name .. " Does not have a human name defined")
	end

	--------------------------------------------------------------------------------
	----- Limit Commander units to one per team
	--------------------------------------------------------------------------------
	--if uDef.customparams and uDef.customparams.unitrole and uDef.customparams.unitrole == "Commander" then
	--	uDef.unitrestricted = 1
	--end

	--------------------------------------------------------------------------------
	----- Set building start sound for all builders (This is no longer needed due to implementation of Damgam's sound gadget
	--------------------------------------------------------------------------------
	--

	--if uDef.builder == true and uDef.sounds then
	--	uDef.sounds.build = "miscfx/Health Pickup 3.wav"
	--end

	--------------------------------------------------------------------------------
	----- Turn off unit sounds so that they don't conflict with the unit sounds gadget
	--------------------------------------------------------------------------------

	if uDef.sounds then
		if uDef.sounds.ok then
			uDef.sounds.ok = nil
		end
	end

	if uDef.sounds then
		if uDef.sounds.select then
			uDef.sounds.select = nil
		end
	end

	if uDef.sounds then
		if uDef.sounds.activate then
			uDef.sounds.activate = nil
		end
		if uDef.sounds.deactivate then
			uDef.sounds.deactivate = nil
		end
		if uDef.sounds.build then
			uDef.sounds.build = nil
		end
	end

end

--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
-- process weapondef
function WeaponDef_Post(name, wDef)

	-- Cylinder Targeting and infinite vertical range for everything
	--wDef.cylindertargeting = 128
	--wDef.heightmod = 1

	--[[
	if wDef.weapontype then
		if wDef.areaofeffect then
			if wDef.name == nil then
				wDef.name = wDef.weapontype
				Spring.Echo(wDef.name .. " " .. wDef.areaofeffect)
			else
				Spring.Echo(wDef.name .. " " .. wDef.areaofeffect)
			end
		end
	end
	]]--

	--Use targetborderoverride in weapondef customparams to override this global setting
	--Controls whether the weapon aims for the center or the edge of its target's collision volume. Clamped between -1.0 - target the far border, and 1.0 - target the near border.
	if wDef.customparams and wDef.customparams.targetborderoverride == nil then
		wDef.targetborder = 0.75 --Aim for just inside the hitsphere
	elseif wDef.customparams and wDef.customparams.targetborderoverride ~= nil then
		wDef.targetborder = tonumber(wDef.customparams.targetborderoverride)
	end

	if (tobool(wDef.ballistic) or tobool(wDef.dropped)) then
		wDef.gravityaffected = true
	end

	--Potentially fix times when weapons explode without doing damage
	if tonumber(wDef.areaofeffect) ~= nil and tonumber(wDef.areaofeffect) <= 10 then
		if wDef.customparams and wDef.customparams.aoeoverride == true then
			wDef.areaofeffect = wDef.areaofeffect
		else
			wDef.areaofeffect = 10
		end
	end
	if tonumber(wDef.areaofeffect) ~= nil and tonumber(wDef.areaofeffect) <= 10 then
		if wDef.customparams and wDef.customparams.edgeeffectiveness == true then
			wDef.edgeeffectiveness = wDef.edgeeffectiveness
		else
			wDef.edgeeffectiveness = 1
		end
	end

	--------------------------------------------------------------------------------
	---Turn off waterweapons
	--------------------------------------------------------------------------------
	--[[
	if wDef.waterweapon then
		wDef.waterweapon = false
	end
	]]--
	--------------------------------------------------------------------------------
	----- Disable Friendly Fire Completely
	--------------------------------------------------------------------------------
	if wDef.customparams and wDef.customparams.friendlyfireexception == nil then
		wDef.customparams.nofriendlyfire = true
	end

	if wDef.weapontype == "Cannon" then
		if wDef.cegtag == nil then
			wDef.cegTag = "plasmacannontrail"
		end
		if wDef.stages == nil then
			wDef.stages = 20
			wDef.alphadecay = 1 - ((1/wDef.stages)/1.5)
			wDef.sizedecay = 0.4 / wDef.stages
			wDef.separation = 1
		end
	end

	if wDef.name == nil then
		wDef.name = wDef.weapontype .. [[ <-- Weapontype - Damage --> ]] .. wDef.damage.default
	end

	--------------------------------------------------------------------------------
	----- Lightning bolts are drawn by LuaUI (gfx_lightning_gl4.lua)
	--------------------------------------------------------------------------------
	-- The engine builds the bolt quads as (displacement +/- thickness), so a
	-- thickness of 0 collapses them to nothing while the minimap line, the
	-- impact CEG and all gameplay stay untouched. The authored thickness is
	-- kept in customparams.bolt_width for the widget; rgbColor stays the bolt
	-- tint. Optional per-weapon customparams (all read by the widget):
	--   bolt_color = "r g b", bolt_width, bolt_life (frames), bolt_strikes,
	--   bolt_jitter, bolt_forks, bolt_chain (hops), bolt_chain_range (elmos)
	-- Set customparams.bolt_engine = true to keep the engine bolt for a weapon.
	if wDef.weapontype == "LightningCannon" then
		wDef.customparams = wDef.customparams or {}
		if not wDef.customparams.bolt_engine and wDef.customparams.bolt_width == nil then
			wDef.customparams.bolt_width = tonumber(wDef.thickness) or 2
			wDef.thickness = 0
		end
	end

	-- True will prevent a unit's own weapon from hurting itself
	if wDef.noselfdamage == nil then
		wDef.noselfdamage = true
	end

	wDef.soundhit = "impact-29439"
	wDef.soundhitwet = "subhitbomb"

	--------------------------------------------------------------------------------
	----- Sanitize weapon timing to 30Hz frame boundaries
	--------------------------------------------------------------------------------
	if Game.gameSpeed == 30 then
		local function round_to_frames(key)
			local v = wDef[key]
			if not v then return end
			local frames = math.max(1, math.floor((v + 1E-3) * Game.gameSpeed))
			local sanitized = frames / Game.gameSpeed + 1E-5
			if math.abs(v - sanitized) > 1E-3 then
				Spring.Echo("[AllDefsPost] " .. key .. " auto-sanitized: " .. name .. " " .. v .. " -> " .. sanitized)
			end
			wDef[key] = sanitized
		end
		round_to_frames("reloadtime")
		round_to_frames("burstrate")

		if wDef.weapontype == "LaserCannon" and wDef.range and wDef.weaponvelocity and wDef.range > 1 then
			local range = wDef.range
			local frames = math.max(1, math.round and math.round(range * Game.gameSpeed / wDef.weaponvelocity) or math.floor(range * Game.gameSpeed / wDef.weaponvelocity + 0.5))
			local sanitized_velocity = (range * Game.gameSpeed) / frames
			if math.abs(wDef.weaponvelocity - sanitized_velocity) > 1 then
				Spring.Echo("[AllDefsPost] LaserCannon velocity auto-sanitized: " .. name .. " vel " .. wDef.weaponvelocity .. " -> " .. math.floor(sanitized_velocity + 0.5) .. " (to preserve range " .. range .. ")")
			end
			wDef.weaponvelocity = sanitized_velocity + 1E-5
		end
	end
end


--------------------------
-- MODOPTIONS
-------------------------
--[[
Sprung — 2/20/2023 at 5:27 PM PST
Balance? It's simple really.
unit cost = (pwn - fail) * baw
]]--

-- process modoptions (last, because they should not get baked)
function ModOptions_Post (UnitDefs, WeaponDefs)
	if (Spring.GetModOptions) then
		local modOptions = Spring.GetModOptions()

		for id,unitDef in pairs(UnitDefs) do
			unitDef.customparams = unitDef.customparams or {}   -- see UnitDef_Post

			--Shield handling
			if unitDef.weapondefs then
				for _, weaponDef in pairs(unitDef.weapondefs) do
					if weaponDef.weapontype == "Shield" then
						unitDef.customparams.shield_radius = weaponDef.shieldradius
						unitDef.customparams.shield_power = weaponDef.shieldpower
						unitDef.customparams.shield_rate = (weaponDef.customparams or {}).shield_rate or weaponDef.shieldpowerregen
						break
					end
				end
			end
		end

		-- Make sure that land based defense weapons and turrets are scaled up to match
		-- for id,wDef in pairs(WeaponDefs) do
		-- if wDef.customparams and wDef.customparams.effectedbyunithealthmodifier == true then
		-- if wDef.damage.default then
		-- wDef.damage.default = wDef.damage.default * (unitHealthModifier * 0.33)
		-- end
		-- --Spring.Echo(wDef.damage.default)
		-- end
		-- end

		--------------------------------------------------------------------------------
		-- Process Upgrades --
		--------------------------------------------------------------------------------
		--
		-- for id,uDef in pairs(UnitDefs) do
		-- 	-- Handle upgraded units HP and Max Speed
		-- 	if uDef.customparams and uDef.customparams.isupgraded == "1" then
		-- 		uDef.maxdamage = uDef.maxdamage * 1.20
		-- 		if uDef.maxvelocity then
		-- 			uDef.maxvelocity = uDef.maxvelocity * 0.95
		-- 		end
		-- 	end
		-- 	if uDef.customparams and uDef.customparams.isupgraded == "2" then
		-- 		uDef.maxdamage = uDef.maxdamage * 1.35
		-- 		if uDef.maxvelocity then
		-- 			uDef.maxvelocity = uDef.maxvelocity * 0.90
		-- 		end
		-- 	end
		-- 	if uDef.customparams and uDef.customparams.isupgraded == "3" then
		-- 		uDef.maxdamage = uDef.maxdamage * 1.50
		-- 		if uDef.maxvelocity then
		-- 			uDef.maxvelocity = uDef.maxvelocity * 0.85
		-- 		end
		-- 	end
		-- 	if uDef.customparams and uDef.customparams.isupgraded == "boss" then
		-- 		uDef.maxdamage = uDef.maxdamage * 2.50
		-- 		if uDef.maxvelocity then
		-- 			uDef.maxvelocity = uDef.maxvelocity * 0.75
		-- 		end
		-- 	end
		-- end
		--
		for id,wDef in pairs(WeaponDefs) do
			-- 	-- Handle upgraded units weapon reload times
			-- 	if wDef.customparams and wDef.customparams.isupgraded == "1" then
			-- 		if wDef.reloadtime then
			-- 			wDef.reloadtime = wDef.reloadtime * 0.85
			-- 		end
			-- 		wDef.damage.default = wDef.damage.default * 1.20
			-- 		if wDef.exteriorshield == true and wDef.shieldpower < 0 then
			-- 			wDef.shieldpower = wDef.shieldpower * 1.20
			-- 		end
			-- 	end
			-- 	if wDef.customparams and wDef.customparams.isupgraded == "2" then
			-- 		if wDef.reloadtime then
			-- 			wDef.reloadtime = wDef.reloadtime * 0.70
			-- 		end
			-- 		wDef.damage.default = wDef.damage.default * 1.35
			-- 		if wDef.exteriorshield == true and wDef.shieldpower < 0 then
			-- 			wDef.shieldpower = wDef.shieldpower * 1.35
			-- 		end
			-- 	end
			-- 	if wDef.customparams and wDef.customparams.isupgraded == "3" then
			-- 		if wDef.reloadtime then
			-- 			wDef.reloadtime = wDef.reloadtime * 0.65
			-- 		end
			-- 		wDef.damage.default = wDef.damage.default * 1.50
			-- 		if wDef.exteriorshield == true and wDef.shieldpower < 0 then
			-- 			wDef.shieldpower = wDef.shieldpower * 1.50
			-- 		end
			-- 	end
			-- 	if wDef.customparams and wDef.customparams.isupgraded == "boss" then
			-- 		if wDef.reloadtime then
			-- 			wDef.reloadtime = wDef.reloadtime * 0.5
			-- 		end
			-- 		wDef.damage.default = wDef.damage.default * 10
			-- 		if wDef.exteriorshield == true and wDef.shieldpower < 0 then
			-- 			wDef.shieldpower = wDef.shieldpower * 2.50
			-- 		end
			-- 	end
			--
			-- 	--Handle Shields
			-- 	if wDef.customparams and wDef.customparams.isshieldupgraded == "1" then
			-- 		if wDef.exteriorshield == true then
			-- 			wDef.shieldpower = wDef.shieldpower * 1.20
			-- 		end
			-- 	end
			-- 	if wDef.customparams and wDef.customparams.isshieldupgraded == "2" then
			-- 		if wDef.exteriorshield == true then
			-- 			wDef.shieldpower = wDef.shieldpower * 1.35
			-- 		end
			-- 	end
			-- 	if wDef.customparams and wDef.customparams.isshieldupgraded == "3" then
			-- 		if wDef.exteriorshield == true then
			-- 			wDef.shieldpower = wDef.shieldpower * 1.50
			-- 		end
			-- 	end
			-- 	if wDef.customparams and wDef.customparams.isshieldupgraded == "boss" then
			-- 		if wDef.exteriorshield == true then
			-- 			wDef.shieldpower = wDef.shieldpower * 2.50
			-- 		end
			-- 	end

			--------------------------------------------------------------------------------
			--------------------------------------------------------------------------------

			--------------------------------------------------------------------------------
			-- Process Armortypes --
			--------------------------------------------------------------------------------

			local damageClasses		= VFS.Include("gamedata/configs/damageTypes.lua")
			local damageTypes		= damageClasses.damageTypes
			local defaultClass		= damageClasses.default

			weapondamage = tonumber(wDef.damage.default)
			if (weapondamage > 0) then
				if (wDef.customparams) then
					local damagetypelower
					if wDef.customparams.damagetype ~=nil then
						damagetypelower = string.lower(wDef.customparams.damagetype)
					end
					if damagetypelower == '' or damagetypelower == nil then
						damagetypelower = defaultClass
					end
					--Spring.Echo(damagetypelower)
					--Spring.Echo(" ")
					if damageTypes[damagetypelower]	then
						for armorClass, armorMultiplier in pairs(damageTypes[damagetypelower]) do
							--Spring.Echo(wd.name, armorClass, weapondamage*armorMultiplier )
							wDef.damage[armorClass] = weapondamage*armorMultiplier
						end
					else
						Spring.Echo("!!WARNING!! Invalid damagetype: " .. damagetypelower)
					end
				end
			end

			--------------------------------------------------------------------------------
			--------------------------------------------------------------------------------
			-- Set energy cost to fire automatically
			-- There are 2 weapondef customparams used to control this
			-- oldcosttofireformula = true, will result in the original formula that did not account for weapon range to be used
			-- nocosttofire == true, will result in cost to fire being set at 0
			-- local weaponDefaultDamage = wDef.damage.default
			-- local weaponAreaOfEffect = wDef.areaofeffect or 0
			-- local weaponRange = wDef.range or 0
			-- local weaponProjectiles = wDef.projectiles or 1
			-- local weaponBurst = wDef.burst or 1
			-- if wDef.customparams and wDef.customparams.nocosttofire == true then
			-- 	wDef.energypershot = 0
			-- else
			-- 	wDef.energypershot = 0
			-- end

			--Here is the rest of the function for units using energy to fire their weapons
			--[[			elseif wDef.customparams and wDef.customparams.oldcosttofireforumula == true then
                            local energycosttofire = math.floor(weaponDefaultDamage * 0.1 * weaponProjectiles * ((weaponAreaOfEffect * 0.001) + 1)*10 + 0.5)*0.1
                            wDef.energypershot = energycosttofire * weaponBurst
                        else
                        --energycosttofire = weaponDefaultDamage * 0.05 * weaponProjectiles * ((weaponAreaOfEffect * 0.001)  + 1) * weaponRange^0.5 * 0.1
                            local energycosttofire = math.floor(weaponDefaultDamage * 0.05 * weaponProjectiles * ((weaponAreaOfEffect * 0.001)  + 1) * weaponRange^0.25 * 0.5*10 + 0.5)*0.1
                            wDef.energypershot = energycosttofire * weaponBurst
                        end
            ]]--
			--Set shield energy cost to recharge
			--[[			if wDef.exteriorshield == true then
                            if wDef.customparams and wDef.customparams.nocosttofire == true then
                                wDef.shieldpowerregenenergy = 0
                            else
                                --wDef.shieldpowerregenenergy = math.floor(wDef.shieldpowerregen * 0.05 * wDef.shieldradius^0.25 * 0.5 * 10 + 0.5) * 0.1
                                --Spring.Echo("Energy usage is " .. wDef.shieldpowerregenenergy)
                                wDef.shieldpowerregenenergy = wDef.shieldpowerregen / 10
                            end
                        end
            ]]--
		end

		--------------------------------------------------------------------------------
		-- Gameplay Costs --
		--------------------------------------------------------------------------------

		for id,unitDef in pairs(UnitDefs) do
			unitDef.customparams = unitDef.customparams or {}   -- see UnitDef_Post

			-------------------------------
			-- Set Buildtime and Costs
			-------------------------------

			if unitDef.customparams and unitDef.customparams.unitdefbuildtime == nil then
				-- Set Rules for Neutral race
				if unitDef.customparams and unitDef.customparams.factionname == "Neutral"
						or unitDef.customparams and unitDef.customparams.factionname == "Federation of Kala"
						or unitDef.customparams and unitDef.customparams.factionname == "Loz Alliance" then

					if unitDef.customparams then

						if unitDef.customparams and unitDef.customparams.requiretech == "tech0" or unitDef.customparams and unitDef.customparams.techlevel == "tech0" then
							if unitDef.customparams.unittype == "mobile" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 1.5
							end

							if unitDef.customparams.unittype == "air" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 3
							end

							if unitDef.customparams.unittype == "ship" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 1.5
							end

							if unitDef.customparams.unittype == "hover" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 1.5
							end

							if unitDef.customparams.unittype == "building" then
								if unitDef.customparams.unitrole == "Factory" then
									if unitDef.unitname == "fedairplant" or unitDef.unitname == "lozairplant" then
										unitDef.buildcostenergy = unitDef.buildcostmetal * 3
									else
										unitDef.buildcostenergy = unitDef.buildcostmetal * 1.5
									end

								end
							end
						end

						if unitDef.customparams and unitDef.customparams.requiretech == "tech1" or unitDef.customparams and unitDef.customparams.techlevel == "tech1" then
							if unitDef.customparams.unittype == "mobile" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 3
							end

							if unitDef.customparams.unittype == "air" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 6
							end

							if unitDef.customparams.unittype == "ship" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 3
							end

							if unitDef.customparams.unittype == "hover" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 3
							end

							if unitDef.customparams.unittype == "building" then
								if unitDef.customparams.unitrole == "Factory" then
									if unitDef.unitname == "fedairplant" or unitDef.unitname == "lozairplant" then
										unitDef.buildcostenergy = unitDef.buildcostmetal * 6
									else
										unitDef.buildcostenergy = unitDef.buildcostmetal * 3
									end
								else
									-- Every other tech1 building: resource, defense, support
									unitDef.buildcostenergy = unitDef.buildcostmetal * 3
								end
							end
						end

						if unitDef.customparams and unitDef.customparams.requiretech == "tech2" or unitDef.customparams and unitDef.customparams.techlevel == "tech2" then
							if unitDef.customparams.unittype == "mobile" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 6
							end

							if unitDef.customparams.unittype == "air" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 12
							end

							if unitDef.customparams.unittype == "ship" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 6
							end

							if unitDef.customparams.unittype == "hover" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 6
							end

							if unitDef.customparams.unittype == "building" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 6
							end
						end

						if unitDef.customparams and unitDef.customparams.requiretech == "tech3" or unitDef.customparams and unitDef.customparams.techlevel == "tech3" then
							if unitDef.customparams.unittype == "mobile" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 12
							end

							if unitDef.customparams.unittype == "air" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 24
							end

							if unitDef.customparams.unittype == "ship" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 12
							end

							if unitDef.customparams.unittype == "hover" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 12
							end

							if unitDef.customparams.unittype == "building" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 12
							end
						end

						if unitDef.customparams and unitDef.customparams.requiretech == "tech4" or unitDef.customparams and unitDef.customparams.techlevel == "tech4" then
							if unitDef.customparams.unittype == "mobile" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 15
							end

							if unitDef.customparams.unittype == "air" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 30
							end

							if unitDef.customparams.unittype == "ship" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 15
							end

							if unitDef.customparams.unittype == "hover" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 15
							end

							if unitDef.customparams.unittype == "building" then
								unitDef.buildcostenergy = unitDef.buildcostmetal * 15
							end
						end

						if unitDef.customparams and unitDef.customparams.noenergycost == true then
							unitDef.buildcostenergy = 0
						end
						if unitDef.customparams and unitDef.customparams.nometalcost == true then
							unitDef.buildcostmetal = 0
						end
						if unitDef.customparams and unitDef.customparams.buildcostenergyoverride ~= nil then
							unitDef.buildcostenergy = unitDef.customparams.buildcostenergyoverride
						end
						if unitDef.customparams and unitDef.customparams.buildcostmetaloverride ~= nil then
							unitDef.buildcostmetal = unitDef.customparams.buildcostmetaloverride
						end

					end
				end

				-- This is a catchall for units that don't have a factionname declared
				if unitDef.customparams and unitDef.customparams.factionname == nil then
					unitDef.buildcostmetal  = 518181518
					unitDef.buildcostenergy = 518181518
				end

				-- Lets remove any funky decimal values
				if unitDef.buildcostmetal == nil then
					Spring.Echo("[Alldefs Post] " .. unitDef.unitname .. "'s Metal Cost is nil. Mitigating")
					unitDef.buildcostmetal = 0
				end
				if unitDef.buildcostenergy == nil then
					Spring.Echo("[Alldefs Post] " .. unitDef.unitname .. "'s Energy Cost is nil. Mitigating")
					unitDef.buildcostenergy = 0
				end
				unitDef.buildcostmetal  = math.floor(unitDef.buildcostmetal + 0.5)
				unitDef.buildcostenergy = math.floor(unitDef.buildcostenergy + 0.5)

			end


			-- Set reclaimspeed to be a multiple of workertime. This relies on max defaults set in featuredefs post. Without some max defaults there, this will be a funny result.
			-- unitDef.reclaimspeed = unitDef.workertime

			if canAnyUnitsReclaim == false then
				if unitDef.canreclaim == true then
					unitDef.canreclaim = false
				end
			else
				if unitDef.canreclaim == false then
					unitDef.canreclaim = true
				end
			end

			if unitDef.customparams and unitDef.customparams.unitrole == "Factory" then
				if canFactoriesBeAssisted == false then
					unitDef.canbeassisted = false
				else
					unitDef.canbeassisted = true
				end
			end

			if unitDef.customparams and unitDef.customparams.unitrole == "Builder" or unitDef.customparams and unitDef.customparams.unitrole == "Commander" then
				if canBuildersBeAssisted == false then
					unitDef.canbeassisted = false
				else
					unitDef.canbeassisted = true
				end
			end

			--[[
			--------------------------------------------------------------------------------
			-- Radar Negation and Sight Distance Maximums -- !!!! THIS SECTION IS VERY IMPORTANT !!!!
			--------------------------------------------------------------------------------

			if unitDef.customparams and unitDef.sightdistance then
				-- Maximum Sightdistance for all units barring exceptions
				if unitDef.sightdistance >= 500 and unitDef.customparams.sightdistanceoverride ~= true then
					unitDef.sightdistance = 500
				end

				-- Minimum Sightdistance for buildings
				if unitDef.sightdistance >= 350 and unitDef.customparams.unittype == "building" and unitDef.customparams.sightdistanceoverride ~= true then
					unitDef.sightdistance = 350
				end
			end

			if unitDef.customparams and unitDef.sonardistance then
				if unitDef.sonardistance >= 1 and  unitDef.customparams.sonardistanceoverride ~= true then
					unitDef.sonardistance = 0
				end
			end

			if unitDef.customparams and unitDef.radardistance then
				if unitDef.radardistance >= 1 and  unitDef.customparams.radardistanceoverride ~= true then
					unitDef.radardistance = 0
				end
			end
			]]--

			--------------------------------------------------------------------------------
			-- Raise emitheight for all ground units and add seismic sensors to everything
			--------------------------------------------------------------------------------

			if unitDef.customparams.unittype == "mobile" or unitDef.customparams.unittype == "ship" or unitDef.customparams.unittype == "hover" then
				unitDef.losemitheight = 50
				unitDef.seismicsignature = 1
				unitDef.seismicdistance = 1
				if unitDef.sightdistance <= 850 then
					unitDef.seismicdistance = unitDef.sightdistance + 150
				end
				if unitDef.seismicdistance > 1000 then
					unitDef.seismicdistance = 1000
				end
			end


			--------------------------------------------------------------------------------
			-- Metal and Role Based Finalized HP -- !!!! THIS SECTION IS VERY IMPORTANT !!!!
			--------------------------------------------------------------------------------

			-- Set Base Unit Hitpoints

			if unitDef.customparams and unitDef.customparams.factionname == "Neutral" then
				if unitDef.customparams then
					if unitDef.customparams.unittype == "mobile" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.5
					end
					--[[ Air hitpoints per metal go DOWN as tech level goes up. This is
					     deliberate, and it is the opposite of how ground works.

					     Ground uses a flat 2.5 at every tech level. If air did the same,
					     a tech3 aircraft would end up with so many hitpoints that tech1
					     and tech2 anti-air could never meaningfully hurt it, and the only
					     answer to air would be same-tech anti-air. Flattening the ladder
					     here is what keeps a Stinger a real threat to a Hawk.

					     LOWER number = more fragile aircraft = anti-air matters more.
					     Raise these if aircraft are dying too easily. ]]
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech0" then
						unitDef.maxdamage = unitDef.buildcostmetal * 3.125
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech1" then
						unitDef.maxdamage = unitDef.buildcostmetal * 3.125
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech2" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.5
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech3" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.2
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech4" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.2
					end
					if unitDef.customparams.unittype == "ship" then
						unitDef.maxdamage = unitDef.buildcostmetal * 4
					end
					if unitDef.customparams.unittype == "hover" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2
					end
					if unitDef.customparams.unittype == "building" then
						unitDef.maxdamage = unitDef.buildcostmetal * 5
					end
				end
			end

			if unitDef.customparams and unitDef.customparams.factionname == "Federation of Kala" then
				if unitDef.customparams then
					if unitDef.customparams.unittype == "mobile" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.5
					end
					--[[ Air hitpoints per metal go DOWN as tech level goes up. This is
					     deliberate, and it is the opposite of how ground works.

					     Ground uses a flat 2.5 at every tech level. If air did the same,
					     a tech3 aircraft would end up with so many hitpoints that tech1
					     and tech2 anti-air could never meaningfully hurt it, and the only
					     answer to air would be same-tech anti-air. Flattening the ladder
					     here is what keeps a Stinger a real threat to a Hawk.

					     LOWER number = more fragile aircraft = anti-air matters more.
					     Raise these if aircraft are dying too easily. ]]
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech0" then
						unitDef.maxdamage = unitDef.buildcostmetal * 3.125
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech1" then
						unitDef.maxdamage = unitDef.buildcostmetal * 3.125
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech2" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.5
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech3" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.2
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech4" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.2
					end
					if unitDef.customparams.unittype == "ship" then
						unitDef.maxdamage = unitDef.buildcostmetal * 4
					end
					if unitDef.customparams.unittype == "hover" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2
					end
					if unitDef.customparams.unittype == "building" then
						unitDef.maxdamage = unitDef.buildcostmetal * 5
					end
				end
			end

			if unitDef.customparams and unitDef.customparams.factionname == "Loz Alliance" then
				if unitDef.customparams then
					if unitDef.customparams.unittype == "mobile" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.5
					end
					--[[ Air hitpoints per metal go DOWN as tech level goes up. This is
					     deliberate, and it is the opposite of how ground works.

					     Ground uses a flat 2.5 at every tech level. If air did the same,
					     a tech3 aircraft would end up with so many hitpoints that tech1
					     and tech2 anti-air could never meaningfully hurt it, and the only
					     answer to air would be same-tech anti-air. Flattening the ladder
					     here is what keeps a Stinger a real threat to a Hawk.

					     LOWER number = more fragile aircraft = anti-air matters more.
					     Raise these if aircraft are dying too easily. ]]
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech0" then
						unitDef.maxdamage = unitDef.buildcostmetal * 3.125
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech1" then
						unitDef.maxdamage = unitDef.buildcostmetal * 3.125
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech2" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.5
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech3" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.2
					end
					if unitDef.customparams.unittype == "air" and unitDef.customparams.requiretech == "tech4" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2.2
					end
					if unitDef.customparams.unittype == "ship" then
						unitDef.maxdamage = unitDef.buildcostmetal * 4
					end
					if unitDef.customparams.unittype == "hover" then
						unitDef.maxdamage = unitDef.buildcostmetal * 2
					end
					if unitDef.customparams.unittype == "building" then
						unitDef.maxdamage = unitDef.buildcostmetal * 5
					end
				end
			end

			-- Add a modifier for unit HP based upon role
			-- Mobile Ground Units
			if unitDef.customparams.unitrole == "Factory" then
				unitDef.maxdamage = unitDef.maxdamage * 5
			end
			if unitDef.customparams.unitrole == "Construction Stub" then
				unitDef.maxdamage = unitDef.maxdamage * 5
			end
			if unitDef.customparams.unitrole == "Builder" then
				unitDef.maxdamage = unitDef.maxdamage * 1.5
			end
			if unitDef.customparams.unitrole == "Air Builder" then
				unitDef.maxdamage = unitDef.maxdamage * 1.5
			end
			if unitDef.customparams.unitrole == "Heatray Tank" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Heatray Tank - Tech 2" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Main Battle Tank" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Main Battle Tank - Tech 2" then
				unitDef.maxdamage = unitDef.maxdamage * 2
			end
			if unitDef.customparams.unitrole == "Main Battle Tank - Tech 3" then
				unitDef.maxdamage = unitDef.maxdamage * 1.4
			end
			if unitDef.customparams.unitrole == "Main Battle Tank - Tech 4" then
				unitDef.maxdamage = unitDef.maxdamage * 1.4
			end
			if unitDef.customparams.unitrole == "Scout" then
				unitDef.maxdamage = unitDef.maxdamage * 0.4
			end
			if unitDef.customparams.unitrole == "Artillery" then
				unitDef.maxdamage = unitDef.maxdamage * 0.3
			end
			if unitDef.customparams.unitrole == "Artillery - Tech 2" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Anti-Air" then
				unitDef.maxdamage = unitDef.maxdamage * 0.5
			end
			if unitDef.customparams.unitrole == "Anti-Air - Tech 2" then
				unitDef.maxdamage = unitDef.maxdamage * 1.2
			end
			if unitDef.customparams.unitrole == "Short Range Anti-Air" then
				unitDef.maxdamage = unitDef.maxdamage * 0.7
			end
			if unitDef.customparams.unitrole == "Medium Range Anti-Air" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Direct Fire Support" then
				unitDef.maxdamage = unitDef.maxdamage * 0.5
			end
			if unitDef.customparams.unitrole == "Direct Fire Support - Tech 2" then
				unitDef.maxdamage = unitDef.maxdamage * 1.2
			end
			if unitDef.customparams.unitrole == "Support" then
				unitDef.maxdamage = unitDef.maxdamage * 0.7
			end
			if unitDef.customparams.unitrole == "Indirect Fire Support" then
				unitDef.maxdamage = unitDef.maxdamage * 0.6
			end
			if unitDef.customparams.unitrole == "Assault" then
				unitDef.maxdamage = unitDef.maxdamage * 2
			end
			if unitDef.customparams.unitrole == "Assault - Tech 2" then
				unitDef.maxdamage = unitDef.maxdamage * 2
			end

			-- Aircraft
			if unitDef.customparams.unitrole == "Air Scout" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Interceptor" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Assault Bomber" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Strike Fighter" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			-- Transports were repriced when they went over to slots (they carry
			-- far less than they used to). Hitpoints follow cost, so these went
			-- up to keep the Dragonfly, Condor and Crane as tough as they were;
			-- the Eagle and Titan came down to about a strategic bomber's worth.
			if unitDef.customparams.unitrole == "Basic Transport" then
				unitDef.maxdamage = unitDef.maxdamage * 1.0
			end
			if unitDef.customparams.unitrole == "Combat Transport" then
				unitDef.maxdamage = unitDef.maxdamage * 1.05
			end
			if unitDef.customparams.unitrole == "Massive Transport" then
				unitDef.maxdamage = unitDef.maxdamage * 1.25
			end
			if unitDef.customparams.unitrole == "Heavy Bomber" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Strategic Bomber" then
				unitDef.maxdamage = unitDef.maxdamage * 0.7
			end


			--Naval Units
			if unitDef.customparams.unitrole == "Submarine" then
				unitDef.maxdamage = unitDef.maxdamage * 0.3
			end
			if unitDef.customparams.unitrole == "Corvette" then
				unitDef.maxdamage = unitDef.maxdamage * 0.6
			end
			if unitDef.customparams.unitrole == "Frigate" then
				unitDef.maxdamage = unitDef.maxdamage * 1.1
			end
			if unitDef.customparams.unitrole == "Destroyer" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Light Cruiser" then
				unitDef.maxdamage = unitDef.maxdamage * 0.6
			end
			if unitDef.customparams.unitrole == "Heavy Cruiser" then
				unitDef.maxdamage = unitDef.maxdamage * 0.9
			end
			if unitDef.customparams.unitrole == "Battlecruiser" then
				unitDef.maxdamage = unitDef.maxdamage * 0.6
			end
			if unitDef.customparams.unitrole == "Battleship" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			-- Naval expansion
			if unitDef.customparams.unitrole == "Sub Hunter" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Anti-Air Escort" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Support Ship" then
				unitDef.maxdamage = unitDef.maxdamage * 0.9
			end
			if unitDef.customparams.unitrole == "Drone Carrier" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Flagship" then
				unitDef.maxdamage = unitDef.maxdamage * 1.0
			end

			--Hovers
			if unitDef.customparams.unitrole == "Hover Raider" then
				unitDef.maxdamage = unitDef.maxdamage * 0.6
			end
			if unitDef.customparams.unitrole == "Hover Sub Chaser" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Hover Sub Hunter" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Hover Ship Killer" then
				unitDef.maxdamage = unitDef.maxdamage * 0.6
			end
			if unitDef.customparams.unitrole == "Hover Anti-Air" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Hover Assault" then
				unitDef.maxdamage = unitDef.maxdamage * 1.6
			end

			-- Turrets
			if unitDef.customparams.unitrole == "Light Turret" then
				unitDef.maxdamage = unitDef.maxdamage * 0.7
			end
			if unitDef.customparams.unitrole == "Medium Turret" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Heavy Turret" then
				unitDef.maxdamage = unitDef.maxdamage * 1.2
			end
			if unitDef.customparams.unitrole == "Artillery Turret" then
				unitDef.maxdamage = unitDef.maxdamage * 0.1
			end
			if unitDef.customparams.unitrole == "Special Turret" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Mine" then
				unitDef.maxdamage = unitDef.maxdamage * 0.1
			end
			if unitDef.customparams.unitrole == "Shield" then
				unitDef.maxdamage = unitDef.maxdamage * 0.2
			end
			if unitDef.customparams.unitrole == "Support Building" then
				unitDef.maxdamage = unitDef.maxdamage * 0.2
			end
			if unitDef.customparams.unitrole == "Anti-Swarm Turret" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Single-Target Turret" then
				unitDef.maxdamage = unitDef.maxdamage * 0.8
			end
			if unitDef.customparams.unitrole == "Weapon of Mass Destruction" then
				unitDef.maxdamage = unitDef.maxdamage * 1
			end
			if unitDef.customparams.unitrole == "Commander" then
				if unitDef.customparams.techlevel == "tech0" then
					unitDef.maxdamage = unitDef.maxdamage * 15
				end
				if unitDef.customparams.techlevel == "tech1" then
					unitDef.maxdamage = unitDef.maxdamage * 15
				end
				if unitDef.customparams.techlevel == "tech2" then
					unitDef.maxdamage = unitDef.maxdamage * 7.5
				end
				if unitDef.customparams.techlevel == "tech3" then
					unitDef.maxdamage = unitDef.maxdamage * 5
				end
				if unitDef.customparams.techlevel == "tech4" then
					unitDef.maxdamage = unitDef.maxdamage * 2.5
				end
			end

			if unitDef.customparams and unitDef.customparams.hpmodifieroverridepercentage then
				unitDef.maxdamage = unitDef.maxdamage * unitDef.customparams.hpmodifieroverridepercentage
			elseif unitDef.customparams and unitDef.customparams.hpoverride then
				unitDef.maxdamage = unitDef.customparams.hpoverride
			end

			-- Lets get rid of any funky decimal places
			unitDef.maxdamage = math.floor(unitDef.maxdamage + 0.5)

			--- Heat Weapons
			if unitDef.customparams.unittype == "building" then
				unitDef.customparams.heat_cooling_mult = 50
				unitDef.customparams.heat_capacity_mult = 50
			end

			if unitDef.customparams.unitrole == "Commander" then
				unitDef.customparams.heat_cooling_mult = 50
				unitDef.customparams.heat_capacity_mult = 50
			end

			--- Disruption Weapons
			if unitDef.customparams.unittype == "building" then
				unitDef.customparams.disruptionrecovery = 50
				unitDef.customparams.disruptioncapacitymult = 50
			end

			if unitDef.customparams.unitrole == "Commander" then
				unitDef.customparams.disruptionrecovery = 50
				unitDef.customparams.disruptioncapacitymult = 50
			end


			--------------------------------------------------------------------------------
			-- Automatically Calculating Buildtime -- !!!! THIS SECTION IS VERY IMPORTANT !!!!
			--------------------------------------------------------------------------------
			--[[
			--CALCULATE BUILDTIME--
			The point of this is to take energy cost into account when calculating buildtime. This essentially controls how fast energy will be spent, because energy is almost always higher than metal.

			Here is an example:

			Example 1:
			energyMetalWorth = 100
			Unit cost = 100m / 1000e
			1000 / 100 = 10
			100 + 10 = 110 total buildtime


			Example 2:
			energyMetalWorth = 50
			Unit cost = 100m / 1000e
			1000 / 50 = 20
			100 + 20 = 120 total buildtime


			Example 3:
			energyMetalWorth = 10
			Unit cost = 100m / 1000e
			1000 / 10 = 100
			100 + 100 = 200 total buildtime

			As you can see, energyMetalWorth has a very pronounced effect not only on buildtimes, but by extension, outflow of resources.
			]]--
			local totalValueInMetal
			local energyMetalWorth = 10
			if unitDef.buildcostenergy == nil or unitDef.buildcostenergy < energyMetalWorth then
				totalValueInMetal = unitDef.buildcostmetal
			else
				totalValueInMetal = unitDef.buildcostmetal + (unitDef.buildcostenergy / energyMetalWorth)
			end
			unitDef.buildtime = math.floor(totalValueInMetal + 0.5)

			if unitDef.customparams then
				if unitDef.customparams.buildtimemultiplier then
					unitDef.buildtime = unitDef.buildtime * tonumber(unitDef.customparams.buildtimemultiplier)
				end
			end


			-- Set global Buildspeed
			if unitDef.customparams then
				if unitDef.customparams.unitrole == "Builder" or unitDef.customparams.unitrole == "Air Builder" or unitDef.customparams.unitrole == "Factory" or unitDef.customparams.unitrole == "Commander" then
					unitDef.workertime = 8
				end
			end
			-- Set Global Capturespeed
			if unitDef.customparams then
				if unitDef.customparams.unitrole == "Builder" or unitDef.customparams.unitrole == "Air Builder" or unitDef.customparams.unitrole == "Commander" then
					unitDef.capturespeed = unitDef.workertime * 0.25
				end
			end
			-- Set Global Repairspeed
			if unitDef.customparams then
				if unitDef.customparams.unitrole == "Builder" or unitDef.customparams.unitrole == "Air Builder" or unitDef.customparams.unitrole == "Commander" then
					unitDef.repairspeed = unitDef.workertime
				end
			end

			-- Tier Based Buildtimes
			--if unitDef.customparams and unitDef.customparams.requiretech == "tech0" then -- This broke the game, there is a reason stuff at this stage take a long time to build. Trust the process.
			--	unitDef.buildtime = unitDef.buildtime * 0.5
			--end

			if unitDef.customparams and unitDef.customparams.requiretech == "tech1" then
				unitDef.buildtime = unitDef.buildtime * (1/2)
			end

			if unitDef.customparams and unitDef.customparams.requiretech == "tech2" then
				unitDef.buildtime = unitDef.buildtime * (1/8)
			end

			if unitDef.customparams and unitDef.customparams.requiretech == "tech3" then
				unitDef.buildtime = unitDef.buildtime * (1/48)
			end

			if unitDef.customparams and unitDef.customparams.requiretech == "tech4" then
				unitDef.buildtime = unitDef.buildtime * (1/96)
			end

			-- Aircraft have no buildtime multiplier of their own: the air plant uses the
			-- same tier divisors as the land and sea factories, just above.

			-- Set Supply Costs
			if unitDef.customparams and unitDef.customparams.requiretech == "tech1" then
				if unitDef.customparams and unitDef.customparams.supply_cost then
					local supplycost = totalValueInMetal * 0.01
					unitDef.customparams.supply_cost = math.floor(supplycost + 0.5)
				end
			end
			if unitDef.customparams and unitDef.customparams.requiretech == "tech2" then
				if unitDef.customparams and unitDef.customparams.supply_cost then
					local supplycost = totalValueInMetal * 0.01
					unitDef.customparams.supply_cost = math.floor(supplycost + 0.5)
				end
			end
			if unitDef.customparams and unitDef.customparams.requiretech == "tech3" then
				if unitDef.customparams and unitDef.customparams.supply_cost then
					local supplycost = totalValueInMetal * 0.0065
					unitDef.customparams.supply_cost = math.floor(supplycost + 0.5)
				end
			end
			if unitDef.customparams and unitDef.customparams.requiretech == "tech4" then
				if unitDef.customparams and unitDef.customparams.supply_cost then
					local supplycost = totalValueInMetal * 0.005
					unitDef.customparams.supply_cost = math.floor(supplycost + 0.5)
				end
			end

			-----Set Unit Mass
			unitDef.mass = totalValueInMetal
			-- Spring.Echo("[[AllDefsPost]] " .. unitDef.unitname .. " total mass is ".. unitDef.mass)

			----- Gadgetized HP Regen
			if unitDef.customparams and unitDef.customparams.factionname == "Federation of Kala" then
				unitDef.customparams.health_regen_delay = 5  -- Time in seconds the unit needs to be undamaged before regeneration starts

				if unitDef.customparams.requiretech == "tech0" or unitDef.unitname == "fedcommander" then
					unitDef.customparams.health_regen_rate = 15  -- Health regenerated per second
				end
				if unitDef.customparams.requiretech == "tech1" or unitDef.unitname == "fedcommander_up1" then
					unitDef.customparams.health_regen_rate = 30  -- Health regenerated per second
				end
				if unitDef.customparams.requiretech == "tech2" or unitDef.unitname == "fedcommander_up2" then
					unitDef.customparams.health_regen_rate = 60  -- Health regenerated per second
				end
				if unitDef.customparams.requiretech == "tech3" or unitDef.unitname == "fedcommander_up3" then
					unitDef.customparams.health_regen_rate = 120  -- Health regenerated per second
				end
				if unitDef.customparams.requiretech == "tech4" or unitDef.unitname == "fedcommander_up4" then
					unitDef.customparams.health_regen_rate = 240  -- Health regenerated per second
				end

			end

			-- Protoss Style Shields
			if unitDef.customparams.hasovershield ~= "false" then
				if unitDef.customparams.factionname == "Loz Alliance" then
					--[[
						unitDef.customparams.isshieldedunit = "1",
						unitDef.customparams.shield_init_strength = 10000,
						unitDef.customparams.shield_max_strength = 10000,
						unitDef.customparams.shield_regeneration_rate = 250,
						unitDef.customparams.shield_regeneration_delay = 10,
					]]--

					local reducedMaxdamage = unitDef.maxdamage * 0.5
					local maximumShieldStrength = unitDef.maxdamage * 0.5
					local regenerationRate

					unitDef.customparams.isshieldedunit = "1"
					unitDef.maxdamage = reducedMaxdamage
					unitDef.customparams.shield_max_strength = maximumShieldStrength

					-- Set Regeration Rate Based upon tech level
					if unitDef.customparams.requiretech == "tech0" or unitDef.unitname == "lozcommander" then
						regenerationRate = maximumShieldStrength * (1/7.5) --This is how many seconds it will take to go from 0% - 100%
						unitDef.customparams.shield_regeneration_rate = regenerationRate
					end
					if unitDef.customparams.requiretech == "tech1" or unitDef.unitname == "lozcommander_up1" then
						regenerationRate = maximumShieldStrength * (1/15) --This is how many seconds it will take to go from 0% - 100%
						unitDef.customparams.shield_regeneration_rate = regenerationRate
					end
					if unitDef.customparams.requiretech == "tech2" or unitDef.unitname == "lozcommander_up2" then
						regenerationRate = maximumShieldStrength * (1/30) --This is how many seconds it will take to go from 0% - 100%
						unitDef.customparams.shield_regeneration_rate = regenerationRate
					end
					if unitDef.customparams.requiretech == "tech3" or unitDef.unitname == "lozcommander_up3" then
						regenerationRate = maximumShieldStrength * (1/45) --This is how many seconds it will take to go from 0% - 100%
						unitDef.customparams.shield_regeneration_rate = regenerationRate
					end
					if unitDef.customparams.requiretech == "tech4" or unitDef.unitname == "lozcommander_up4" then
						regenerationRate = maximumShieldStrength * (1/60) --This is how many seconds it will take to go from 0% - 100%
						unitDef.customparams.shield_regeneration_rate = regenerationRate
					end

					unitDef.customparams.shield_regeneration_delay = 15 --How many seconds it takes for the shield to begin regenerating
				end
			end

			-- Allow Hitpoints to be globally Controlled via Modotions
			if unitDef.maxdamage then
				--Spring.Echo(uDef.name)
				--Spring.Echo(uDef.maxdamage)
				unitDef.maxdamage = unitDef.maxdamage * unitHealthModifier --Look in the top of this file for default health modifier
				--Spring.Echo(uDef.name)
				--Spring.Echo(uDef.maxdamage)
			end

			for id,wDef in pairs(WeaponDefs) do
				--------------------------------------------------------------------------------
				----- Sanitize weapon timing to 30Hz frame boundaries
				--------------------------------------------------------------------------------
				if Game.gameSpeed == 30 then
					local function round_to_frames(key)
						local v = wDef[key]
						if not v then return end
						local frames = math.max(1, math.floor((v + 1E-3) * Game.gameSpeed))
						local sanitized = frames / Game.gameSpeed + 1E-5
						if math.abs(v - sanitized) > 1E-3 then
							Spring.Echo("[AllDefsPost] " .. key .. " auto-sanitized: " .. name .. " " .. v .. " -> " .. sanitized)
						end
						wDef[key] = sanitized
					end
					round_to_frames("reloadtime")
					round_to_frames("burstrate")

					if wDef.weapontype == "LaserCannon" and wDef.range and wDef.weaponvelocity and wDef.range > 1 then
						local range = wDef.range
						local frames = math.max(1, math.round and math.round(range * Game.gameSpeed / wDef.weaponvelocity) or math.floor(range * Game.gameSpeed / wDef.weaponvelocity + 0.5))
						local sanitized_velocity = (range * Game.gameSpeed) / frames
						if math.abs(wDef.weaponvelocity - sanitized_velocity) > 1 then
							Spring.Echo("[AllDefsPost] LaserCannon velocity auto-sanitized: " .. name .. " vel " .. wDef.weaponvelocity .. " -> " .. math.floor(sanitized_velocity + 0.5) .. " (to preserve range " .. range .. ")")
						end
						wDef.weaponvelocity = sanitized_velocity + 1E-5
					end
				end
			end
		end
	end
end

return function(unitDefs, weaponDefs, modOptions)
	-- store into globals
	UnitDefs = unitDefs
	WeaponDefs = weaponDefs

	-- run post-processors
	for name, ud in pairs(unitDefs) do
		UnitDef_Post(name, ud)
		if ud.weapondefs then
			for wname, wd in pairs(ud.weapondefs) do
				WeaponDef_Post(wname, wd)
			end
		end
	end

	for name, wd in pairs(weaponDefs) do
		WeaponDef_Post(name, wd)
	end

	ModOptions_Post(unitDefs, weaponDefs)
end