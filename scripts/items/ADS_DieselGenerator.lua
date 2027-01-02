-- ==========================================================
--                    DG7500 DIESEL GENERATOR
-- ==========================================================
-- The native push motor only moves the wheels. The server runs the diesel
-- independently, even on a sleeping cart. Native fill unit 1 owns the fuel
-- (including persistence and replication). Flush its pending level when the
-- visible readings or start eligibility change. Socket connections outlive power.
-- ADS_PushCart owns engine and switch samples. The two-socket reading
-- drives the native info box, exhaust and sound. Fuel accounts for heater
-- duty cycles over monotonic game time, including sleep and month length changes.
-- Both sockets share the instant the tank runs dry, even when a charger or
-- block heater settles its interval before the next scheduled fuel reading.
-- Split fuel use when a charger fills up or a block heater starts holding
-- temperature. Neither change alters the instantaneous overload reading.
-- Before native tank serialization, apply the same fuel limit a connected
-- block heater would request when its tractor is saved. Pump trolleys also
-- keep their charging clocks aligned with the fuel reading, so the next
-- pump discharge cannot reopen an interval that has already been billed.
-- Replicate watts once per change. Clients derive the sound and smoke steps
-- and estimate game time remaining from the synchronized tank. The diesel loop
-- dips briefly when a load comes on, then settles as the governor catches up.
-- Sustained overload stops the diesel and both outlets. The server times
-- it in real seconds and sends a one-shot warning, never replayed on join.
-- The client keeps only firing engines and their last drifting puffs.
-- The starter marker shows phase progress without making the switch actionable.
-- A peer joining mid-transition has no start time and shows a rotating arc until the next phase.

ADS_DieselGenerator = ADS_DieselGenerator or {}
local M = ADS_DieselGenerator
local SAVE_KEY = "." .. g_currentModName .. ".adsDieselGenerator"
local SPEC = "spec_" .. g_currentModName .. ".adsDieselGenerator"
local DIRECTORY = g_currentModDirectory
local OFF, STARTING, RUNNING, STOPPING = 0, 1, 2, 3
local WATTS_BITS = 17 -- Two M60s can briefly request 120 kW before the overload trip.
local MAX_WATTS = 2 ^ WATTS_BITS - 1
local MAX_LOAD_STEP = 31
local active = {}
local clientEngines = {}

--- Demand in kW, including any excess over the continuous rating.
--- For a fuel reading, return the starting demand and up to two load
--- changes (hours from the last reading, kW removed) in time order.
function M.getLoadKW(firstOutlet, secondOutlet, hours, previous)
    local load, initial, cut, drop = ADS_PowerOutlet.getLoadKW(firstOutlet, hours, previous)
    initial = initial or load
    if secondOutlet ~= nil and secondOutlet ~= firstOutlet then
        local other, mean, cut2, drop2 = ADS_PowerOutlet.getLoadKW(secondOutlet, hours, previous)
        initial = initial + (mean or other)
        load = load + other
        if cut2 then
            if not cut or cut2 < cut then return load, initial, cut2, drop2, cut, drop end
            return load, initial, cut, drop, cut2, drop2
        end
    end
    if hours then return load, initial, cut, drop end
    return load
end

--- Fixed running losses plus the load-dependent part of the fuel curve.
--- Consumption stays at the rated rate during short overloads.
function M.getFuelRateLph(running, loadKW)
    if not running then return 0 end
    local C = ADS_Config.DIESEL_GENERATOR
    local fraction = math.clamp(loadKW / C.RATED_KW, 0, 1)
    return C.IDLE_L_PER_HOUR + fraction * (C.RATED_L_PER_HOUR - C.IDLE_L_PER_HOUR)
end

--- Litres for one interval of constant demand.
function M.getFuelUseLiters(running, loadKW, gameHours)
    return M.getFuelRateLph(running, loadKW) * math.max(gameHours, 0)
end

local function remainingMinutes(liters, rate)
    if rate <= 0 then return nil end
    local remaining = liters * 60 / rate
    return remaining < 1 and 0 or math.floor(remaining + 0.5)
end

local function centiliters(liters)
    return math.floor(liters * 100 + 0.5)
end

-- FillUnit filters small changes even with full-precision packets. Keep its
-- normal threshold between display changes and use its own dirty flag only.
local function syncFuelReading(vehicle, spec)
    if not spec.multiplayerServer then return end
    local fill = vehicle.spec_fillUnit
    local unit = fill.fillUnits[1]
    local level, sent = unit.fillLevel, unit.fillLevelSent
    if sent == nil or level == sent then return end
    local current, previous = ADS_Utils.toFloat32(level), ADS_Utils.toFloat32(sent)
    if (level > 0) == (sent > 0) and centiliters(current) == centiliters(previous) then
        local rate = M.getFuelRateLph(spec.phase == RUNNING or spec.phase == STARTING, spec.loadWatts / 1000)
        if remainingMinutes(current, rate) == remainingMinutes(previous, rate) then return end
    end
    unit.fillLevelSent = level
    vehicle:raiseDirtyFlags(fill.dirtyFlag)
end

function M:onFillUnitFillLevelChanged(index)
    local spec = self[SPEC]
    if index == 1 and spec ~= nil and spec.multiplayerServer then syncFuelReading(self, spec) end
end

-- ----------------------------------------------------------
--                     WORLD CONTROLS
-- ----------------------------------------------------------

local function getSpec(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.markedForDeletion or vehicle.isDeleting then return nil end
    return vehicle[SPEC]
end

function M.getFuelFiller(vehicle)
    local spec = getSpec(vehicle)
    return spec ~= nil and spec.cap or nil
end

function M.getStarter(vehicle)
    local spec = getSpec(vehicle)
    return spec ~= nil and spec.key or nil
end

local function inReach(vehicle, player, node, tolerance)
    return vehicle:getIsSynchronized() and ADS_PowerOutlet.isInReach(vehicle, player, node,
        ADS_Config.HAND_TOOLS.GRIP_MARKER_DISTANCE + (tolerance or 0))
end

function M.canReachFuelFiller(vehicle, player, tolerance)
    local spec = getSpec(vehicle)
    return spec ~= nil and spec.phase == OFF and inReach(vehicle, player, spec.cap, tolerance)
end

function M.getFuelRoom(vehicle, fillType)
    if fillType ~= FillType.DIESEL then return 0, true end
    local spec = getSpec(vehicle)
    if spec == nil or spec.phase ~= OFF then return 0, false end
    return math.max(vehicle:getFillUnitCapacity(1) - vehicle:getFillUnitFillLevel(1), 0), false
end

local function setCapOpen(vehicle, spec, open)
    if spec.capOpen == open then return end
    spec.capOpen = open
    if spec.presentation then setVisibility(spec.cap, not open) end
    if vehicle.isServer then
        vehicle:raiseActive()
        vehicle:raiseDirtyFlags(spec.dirtyFlag)
    end
end

-- Each accepted pour owns one claim. Closing the first of two cans must
-- not permit a start while the second player is still pouring.
function M.setFuelCapOpenServer(vehicle, open)
    local spec = getSpec(vehicle)
    if spec == nil or not vehicle.isServer then return end
    spec.pours = math.max(0, spec.pours + (open and 1 or -1))
    setCapOpen(vehicle, spec, spec.pours > 0)
end

-- Only the first return value is actionable. A moving starter instead returns
-- a caption and progress (false when the initial snapshot has no elapsed time).
function M.getControlKey(vehicle, player)
    local spec = getSpec(vehicle)
    if spec == nil or spec.capOpen or not inReach(vehicle, player, spec.key)
        or player:getHeldHandTool() ~= nil or player:getAreHandsHoldingObject()
        or ADS_MainsCord.getHeld(player) ~= nil or ADS_PowerOutlet.getHeldOutlet(player) ~= nil then return end
    if spec.phase == RUNNING then return "ads_generator_stop" end
    if spec.phase == STARTING or spec.phase == STOPPING then
        local starting = spec.phase == STARTING
        local cfg = ADS_Config.DIESEL_GENERATOR
        local duration = starting and cfg.START_MS or cfg.STOP_MS
        local elapsed = vehicle.isServer and spec.elapsed or spec.phaseStartedAt and g_time - spec.phaseStartedAt
        return nil, starting and "ads_generator_starting" or "ads_generator_stopping",
            elapsed and math.clamp(elapsed / duration, 0, 1) or false
    end
    if vehicle:getFillUnitFillLevel(1) <= 0 then return "ads_generator_empty" end
    return "ads_generator_start"
end

-- ----------------------------------------------------------
--                  ENGINE AND ELECTRICITY
-- ----------------------------------------------------------

local function warnEmpty()
    ADS_Utils.showWarningKey("ads_generator_empty", 2500)
end

local function canWarnOperator(vehicle, key, farmWide)
    if not AdvancedDamageSystem.getWarningMessagesEnabled() or g_localPlayer == nil or g_localPlayer.rootNode == nil
        or g_currentMission.accessHandler == nil
        or not g_currentMission.accessHandler:canPlayerAccess(vehicle, g_localPlayer) then return false end
    if farmWide and g_localPlayer.farmId == vehicle:getOwnerFarmId() then return true end
    local x, y, z = getWorldTranslation(key)
    local px, py, pz = getWorldTranslation(g_localPlayer.rootNode)
    return (x - px)^2 + (y - py)^2 + (z - pz)^2 <= ADS_Config.DIESEL_GENERATOR.EMPTY_WARNING_DISTANCE_M^2
end

-- A driver starting a machine on the charger may be away from the panel.
function M.notifyOverload(vehicle)
    local spec = getSpec(vehicle)
    if spec ~= nil and spec.presentation and canWarnOperator(vehicle, spec.key, true) then
        local text = g_i18n:getText("ads_generator_overload")
        if ADS_Hud ~= nil and ADS_Hud.showSideNotice ~= nil
            and ADS_Hud.showSideNotice("DG7500", text, "critical", "power") then
            return
        end
        g_currentMission:addIngameNotification(FSBaseMission.INGAME_NOTIFICATION_CRITICAL, text)
    end
end

-- Keep the measured load above the continuous rating for the info box. Only
-- the effects saturate here. Actual fuel use still takes unrounded demand.
local function setLoadWatts(spec, watts)
    if spec.loadWatts == watts then return false end
    spec.loadWatts = watts
    local fraction = math.min(watts / (1000 * ADS_Config.DIESEL_GENERATOR.RATED_KW), 1)
    spec.loadStep = math.floor(math.sqrt(fraction) * MAX_LOAD_STEP + 0.5)
    return true
end

local function toWatts(loadKW)
    return math.clamp(math.floor(loadKW * 1000 + 0.5), 0, MAX_WATTS)
end

-- Start timing at the first measured excess. A return to rated power
-- clears it even when the rounded watt reading would not change.
local function sampleServerLoad(spec, loadKW)
    local config = ADS_Config.DIESEL_GENERATOR
    if config.OVERLOAD_DELAY_MS > 0 and loadKW > config.RATED_KW then
        spec.overloadMs = spec.overloadMs or 0
    else
        spec.overloadMs = nil
    end
    return setLoadWatts(spec, toWatts(loadKW))
end

local function gameTimeMs()
    local env = g_currentMission.environment
    return (env.currentMonotonicDay or env.currentDay) * 86400000 + env.dayTime
end

-- Change the playing sample in place. The faster response follows electrical
-- demand, the slower one models the governor. A late join starts settled.
local function updateRunSound(vehicle, spec, dt)
    local sound = spec.runSound
    local target = spec.loadStep / MAX_LOAD_STEP
    if sound.load == target and sound.governor == target then return end
    local cfg = ADS_Config.DIESEL_GENERATOR.SOUND
    if sound.load == nil then
        sound.load, sound.governor = target, target
    else
        sound.load = target + (sound.load - target) * math.exp(-dt / cfg.RESPONSE_MS)
        sound.governor = target + (sound.governor - target) * math.exp(-dt / cfg.GOVERNOR_MS)
        if math.abs(sound.load - target) < 0.002 then sound.load = target end
        if math.abs(sound.governor - target) < 0.002 then sound.governor = target end
    end
    local change = sound.load - sound.governor
    sound.pitch = -cfg.PITCH_DROP * sound.load - change * (change > 0 and cfg.DIP or cfg.REBOUND)
    sound.volumeScale = 1 + cfg.VOLUME_GAIN * sound.load
    ADS_Audio.updateLoop(vehicle, "tool.dieselGenerator.run", sound)
end

local function setPhase(vehicle, spec, phase, initial, dry)
    if spec.phase == phase then return end
    local wasRunning = spec.phase == RUNNING
    spec.phase = phase
    local powered = phase == RUNNING
    if phase == STOPPING and vehicle.isServer then dry = vehicle:getFillUnitFillLevel(1) <= 0 end
    spec.dry = dry == true
    if not powered then setLoadWatts(spec, 0) end
    for _, socket in ipairs(spec.sockets) do ADS_PowerOutlet.setPowered(socket, powered) end
    if vehicle.isServer then
        spec.depletedAtMs = nil
        spec.overloadMs = nil
        if powered then sampleServerLoad(spec, M.getLoadKW(spec.sockets[1], spec.sockets[2])) end
        if powered or phase == STARTING then syncFuelReading(vehicle, spec) end
        active[vehicle] = phase ~= OFF and spec or nil
        spec.elapsed = 0
        spec.lastTime = (powered or phase == STARTING) and gameTimeMs() or nil
        if not initial then
            vehicle:raiseActive()
            vehicle:raiseDirtyFlags(spec.dirtyFlag)
        end
    end
    if not spec.presentation then return end
    -- Derive the remote animation from the phase edge. Only the server changes
    -- the phase, even if its completion packet arrives after the local animation.
    spec.phaseStartedAt = not vehicle.isServer and not initial and (phase == STARTING or phase == STOPPING)
        and g_time or nil
    spec.ignitionMs = not initial and phase == STARTING and 0 or nil
    if powered or spec.ignitionMs ~= nil or spec.smoke ~= nil then
        clientEngines[vehicle] = spec
    end
    -- A suspended client can receive OFF directly, skipping STOPPING.
    if wasRunning then
        ADS_Audio.resetLoop(vehicle, "tool.dieselGenerator.run")
        spec.runSound = nil
    end
    setRotation(spec.key, 0, 0, phase == STARTING and math.rad(-42) or powered and 0 or spec.restAngle)
    -- Restoring a running save or joining mid-session never replays ignition.
    if powered then
        spec.runSound = {}
        updateRunSound(vehicle, spec, 0)
    elseif not initial and phase == STARTING then
        ADS_Audio.play(vehicle, "tool.dieselGenerator.switchOn")
        ADS_Audio.play(vehicle, "tool.dieselGenerator.start")
    elseif not initial and phase == STOPPING then
        if spec.dry then
            if canWarnOperator(vehicle, spec.key, false) then warnEmpty() end
        else
            ADS_Audio.play(vehicle, "tool.dieselGenerator.switchOff")
        end
        ADS_Audio.play(vehicle, "tool.dieselGenerator.stop")
    end
end

-- Sleeping push carts do not receive continuous vehicle updates. Only this
-- client list needs frame timing for brief sound transitions and moving smoke.
function M.updateClient(dt)
    if dt <= 0 or next(clientEngines) == nil then return end
    local cfg = ADS_Config.DIESEL_GENERATOR.EXHAUST
    for vehicle, spec in pairs(clientEngines) do
        local demand
        if spec.phase == RUNNING then
            updateRunSound(vehicle, spec, dt)
            demand = cfg.RATED_DEMAND * spec.loadStep / MAX_LOAD_STEP
        elseif spec.ignitionMs ~= nil then
            spec.ignitionMs = spec.ignitionMs + dt
            local age = spec.ignitionMs - cfg.FIRE_DELAY_MS
            if age >= 0 then
                demand = cfg.BURST_DEMAND * math.max(0, 1 - age / cfg.BURST_FADE_MS)^2
            end
        end
        if spec.pipe ~= nil and spec.pipe ~= 0 then
            spec.smoke = ADS_ExhaustPuffs.updateAuxiliaryExhaust(vehicle, spec, spec.smoke, spec.pipe, cfg, dt, demand)
        end
        if spec.smoke == nil and spec.ignitionMs == nil and spec.phase ~= RUNNING then
            clientEngines[vehicle] = nil
        end
    end
end

-- Only when demand changes. Invert the same segments on depletion
-- using the actual tank withdrawal, with the rated cap applied per segment.
local function splitFuel(hours, load, cut, drop, cut2, drop2, available)
    local start, total = 0, 0
    while true do
        local rate = M.getFuelRateLph(true, load)
        local liters = rate * ((cut or hours) - start)
        if available and rate > 0 and total + liters >= available then
            return start + (available - total) / rate
        end
        total = total + liters
        if not cut then return available and hours or total end
        start, load = cut, load - drop
        cut, drop, cut2, drop2 = cut2, drop2, nil, nil
    end
end

local function consumeFuel(vehicle, spec, now)
    if spec.depletedAtMs then return false end
    now = now or gameTimeMs()
    local previous = spec.lastTime
    local hours = (now - previous) / 3600000
    spec.lastTime = now
    local level = vehicle:getFillUnitFillLevel(1)
    if level <= 0 then
        spec.depletedAtMs = previous
        return false
    end
    local load, initial, cut, drop, cut2, drop2 = 0, 0
    if spec.phase == RUNNING then
        load, initial, cut, drop, cut2, drop2 = M.getLoadKW(spec.sockets[1], spec.sockets[2], hours, previous)
    end
    if hours <= 0 then return true, load end
    local liters = cut and splitFuel(hours, initial, cut, drop, cut2, drop2) or M.getFuelUseLiters(true, initial, hours)
    local delta = vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), 1, -liters, FillType.DIESEL, ToolType.UNDEFINED)
    if delta >= 0 or vehicle:getFillUnitFillLevel(1) <= 0 then
        local fraction = delta < 0 and math.min(-delta / liters, 1) or 0
        if cut and fraction > 0 and fraction < 1 then
            fraction = splitFuel(hours, initial, cut, drop, cut2, drop2, -delta) / hours
        end
        spec.depletedAtMs = previous + (now - previous) * fraction
    end
    if spec.phase == RUNNING then
        local poweredUntil = spec.depletedAtMs or now
        ADS_MainsCord.applyGeneratorCharge(spec.sockets[1], now, poweredUntil)
        ADS_MainsCord.applyGeneratorCharge(spec.sockets[2], now, poweredUntil)
    end
    return spec.depletedAtMs == nil, load
end

-- Settle both sockets early if fuel could run out or a consumer must
-- close its load history (e.g. FD-200 charger restart or save).
-- The normal timer still owns overload protection and the shutdown sequence.
function M.settlePowerUntil(outlet, now, loadChanging, settleElapsed)
    local state = outlet.adsPowerOutlet
    local vehicle = state and state.generator
    local spec = vehicle and active[vehicle]
    if not spec then return now end
    now = now or gameTimeMs()
    if spec.phase == RUNNING and not spec.depletedAtMs and spec.lastTime and now > spec.lastTime then
        local config = ADS_Config.DIESEL_GENERATOR
        local interval = now - spec.lastTime
        if loadChanging then
            -- A new load must not use up the last fuel retroactively. Look
            -- ahead to the next reading only to decide whether to split;
            -- consumeFuel always bills just the elapsed mission time.
            local info = g_currentMission.missionInfo
            interval = interval + math.max(config.FUEL_INTERVAL_MS - spec.elapsed, 0) * (info and info.timeScale or 1)
        end
        if settleElapsed or interval * config.RATED_L_PER_HOUR / 3600000 >= vehicle:getFillUnitFillLevel(1) then
            consumeFuel(vehicle, spec, now)
        end
    end
    return spec.depletedAtMs and math.min(now, spec.depletedAtMs) or now
end

-- FillUnit may save the generator before the tractor settles its parked heat.
-- One heater check covers both sockets and leaves the normal fuel timer intact.
function M.prepareSave()
    if next(active) == nil or not ADS_Config.ENGINE_BLOCK_HEATER.ENABLED then return end
    local now = gameTimeMs()
    for _, spec in pairs(active) do
        if spec.phase == RUNNING then
            for _, socket in ipairs(spec.sockets) do
                local tractor = socket.adsPowerOutlet.vehicle
                local state = tractor and tractor.spec_AdvancedDamageSystem
                -- Saving defers parked heat until the initial room scan finishes.
                if state and not state.pendingRoomLoad and not tractor.isDeleted
                    and state.parkedThermalMs and state.parkedThermalMs < now
                    and ADS_Thermal.getEngineBlockHeaterSource(tractor) == socket
                    and ADS_Thermal.isParked(tractor) and not tractor:getIsADSExcluded() then
                    M.settlePowerUntil(socket, now)
                    break
                end
            end
        end
    end
end

-- Real time for starting, overload protection and shutdown. Use game time for fuel,
-- including midnight, sleep and changes of simulation speed within a tick.
function M.updateServer(dt)
    if next(active) == nil then return end
    local config = ADS_Config.DIESEL_GENERATOR
    for vehicle, spec in pairs(active) do
        spec.elapsed = spec.elapsed + dt
        if spec.phase == RUNNING then
            if spec.overloadMs ~= nil then spec.overloadMs = spec.overloadMs + dt end
            if spec.elapsed >= config.FUEL_INTERVAL_MS then
                spec.elapsed = spec.elapsed % config.FUEL_INTERVAL_MS
                local fueled, load = consumeFuel(vehicle, spec)
                if not fueled then
                    setPhase(vehicle, spec, STOPPING)
                else
                    local changed = sampleServerLoad(spec, load)
                    if spec.overloadMs ~= nil and spec.overloadMs >= config.OVERLOAD_DELAY_MS then
                        setPhase(vehicle, spec, STOPPING)
                        ADS_DieselGeneratorEvent.sendOverload(vehicle)
                    elseif changed then
                        syncFuelReading(vehicle, spec)
                        vehicle:raiseActive()
                        vehicle:raiseDirtyFlags(spec.dirtyFlag)
                    end
                end
            end
        elseif spec.phase == STARTING and spec.elapsed >= config.START_MS then
            setPhase(vehicle, spec, consumeFuel(vehicle, spec) and RUNNING or STOPPING)
        elseif spec.phase == STOPPING and spec.elapsed >= config.STOP_MS then
            setPhase(vehicle, spec, OFF)
        end
    end
end

function M.requestServer(vehicle, player, start)
    local spec = getSpec(vehicle)
    if spec == nil or not vehicle.isServer or player == nil then return end
    local expected = start and "ads_generator_start" or "ads_generator_stop"
    if M.getControlKey(vehicle, player) ~= expected then return end
    if not start then consumeFuel(vehicle, spec) end
    setPhase(vehicle, spec, start and STARTING or STOPPING)
end

function M.request(vehicle, player, label)
    if label == "ads_generator_empty" then
        local spec = getSpec(vehicle)
        if spec ~= nil and spec.presentation and player == g_localPlayer and M.getControlKey(vehicle, player) == label then
            ADS_Audio.play(vehicle, "tool.dieselGenerator.switchOn")
            warnEmpty()
        end
        return
    end
    if label ~= "ads_generator_start" and label ~= "ads_generator_stop" then return end
    local start = label == "ads_generator_start"
    if vehicle.isServer then
        M.requestServer(vehicle, player, start)
    else
        ADS_DieselGeneratorEvent.sendRequest(vehicle, start)
    end
end

-- ----------------------------------------------------------
--                  VEHICLE INFO PANEL
-- ----------------------------------------------------------

local function formatRuntime(minutes)
    if minutes == nil then return g_i18n:getText("ads_hud_fuel_unavailable") end
    local minuteUnit = g_i18n:getText("ads_ws_minutes_unit")
    if minutes == 0 then return "< 1 " .. minuteUnit end
    if minutes < 60 then return string.format("~ %d %s", minutes, minuteUnit) end
    local hours = math.floor(minutes / 60)
    local hourUnit = g_i18n:getText("ads_ws_hours_unit")
    if minutes % 60 == 0 then return string.format("~ %d %s", hours, hourUnit) end
    return string.format("~ %d %s %02d %s", hours, hourUnit, minutes % 60, minuteUnit)
end

-- Use the same float32 volume for the diesel row and the estimate on all
-- peers. Never round the tank itself or poll appliances from the HUD.
function M:showInfo(superFunc, box)
    superFunc(self, box)
    local spec = getSpec(self)
    if spec == nil or not spec.presentation then return end
    local info = spec.info
    if info == nil then
        info = {fuelTitle = g_fillTypeManager:getFillTypeByIndex(FillType.DIESEL).title}
        spec.info = info
    end
    local burning = spec.phase == RUNNING or spec.phase == STARTING
    local ratedKW = ADS_Config.DIESEL_GENERATOR.RATED_KW
    local unitSystem = ADS_Units.getSystem()
    local unitsChanged = info.unitSystem ~= unitSystem
    info.unitSystem = unitSystem
    if unitsChanged or info.watts ~= spec.loadWatts or info.burning ~= burning or info.ratedKW ~= ratedKW then
        info.watts, info.burning, info.ratedKW = spec.loadWatts, burning, ratedKW
        local loadKW = spec.loadWatts / 1000
        info.rate = M.getFuelRateLph(burning, loadKW)
        local power = string.format("%.2f / %.2f", loadKW, ratedKW):gsub("%.", g_i18n.decimalSeparator or ".")
        info.loadText = power .. " " .. g_i18n:getText("ads_unit_kilowatt")
        local rateUnit = g_i18n:getText("ads_hud_fuel_unit_hour")
        info.rateText = ADS_Units.isMetric() and (g_i18n:formatNumber(info.rate, 2) .. " " .. rateUnit)
            or ADS_Units.format(info.rate, "l/h", rateUnit, 2)
    end
    local liters = self:getFillUnitFillLevel(1)
    if unitsChanged or info.liters ~= liters then
        info.liters, info.networkLiters = liters, ADS_Utils.toFloat32(liters)
        local amount = centiliters(info.networkLiters)
        if unitsChanged or info.amount ~= amount then
            info.amount = amount
            info.fuelText = ADS_Units.format(amount / 100, "l", g_i18n:getText("unit_literShort"), 2)
        end
    end
    local minutes = remainingMinutes(info.networkLiters, info.rate)
    if info.minutes ~= minutes or info.timeText == nil then
        info.minutes, info.timeText = minutes, formatRuntime(minutes)
    end
    if liters > 0 then box:addLine(info.fuelTitle, info.fuelText) end
    box:addLine(g_i18n:getText("ads_generator_load"), info.loadText)
    box:addLine(g_i18n:getText("ads_report_system_condition_consumption"), info.rateText)
    box:addLine(g_i18n:getText("ads_generator_runtime"), info.timeText)
end

-- ----------------------------------------------------------
--                   VEHICLE LIFECYCLE
-- ----------------------------------------------------------

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", M.showInfo)
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)" .. SAVE_KEY
    local schema = Vehicle.xmlSchemaSavegame
    schema:register(XMLValueType.BOOL, key .. "#running", "Diesel generator switched on", false)
    for i = 1, 2 do
        ADS_PowerOutlet.registerSocketSavegameXMLPaths(schema, key .. ".socket" .. i)
    end
end

function M.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onPostLoad", "onRegistered", "onDelete", "saveToXMLFile", "onFillUnitFillLevelChanged",
        "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
end

function M:onLoad()
    local spec = self[SPEC]
    local function node(id)
        return I3DUtil.indexToObject(self.components, id, self.i3dMappings)
    end
    spec.dirtyFlag = self:getNextDirtyFlag()
    spec.cap, spec.key = node("fuelCap"), node("starterKey")
    spec.phase, spec.pours, spec.capOpen = OFF, 0, false
    setLoadWatts(spec, 0)
    local missionInfo = g_currentMission.missionDynamicInfo
    spec.multiplayerServer = self.isServer and missionInfo ~= nil and missionInfo.isMultiplayer
    spec.presentation = self.isClient and not ADS_Utils.isHeadlessServer()
    if spec.presentation then
        spec.restAngle = select(3, getRotation(spec.key))
        spec.pipe = node("exhaustOutlet")
    end
    spec.sockets = {
        ADS_PowerOutlet.mountOnGenerator(self, 1, node("plugMount"), node("outletLid"), DIRECTORY),
        ADS_PowerOutlet.mountOnGenerator(self, 2, node("plugMount_2"), node("outletLid_2"), DIRECTORY)
    }
end

function M:onPostLoad(savegame)
    if not self.isServer or savegame == nil or savegame.resetVehicles then return end
    local spec, key = self[SPEC], savegame.key .. SAVE_KEY
    spec.resume = savegame.xmlFile:getValue(key .. "#running", false)
    for i, socket in ipairs(spec.sockets) do
        ADS_PowerOutlet.loadFromXMLFile(socket, savegame.xmlFile, key .. ".socket" .. i, false)
    end
end

function M:onRegistered()
    if self.propertyState == VehiclePropertyState.SHOP_CONFIG then return end
    local spec = self[SPEC]
    if spec.resume and self:getFillUnitFillLevel(1) > 0 then setPhase(self, spec, RUNNING, true) end
    for _, socket in ipairs(spec.sockets) do ADS_PowerOutlet.onFinalizePlacement(socket) end
end

function M:saveToXMLFile(xmlFile, key)
    local spec = self[SPEC]
    xmlFile:setValue(key .. "#running", spec.phase == RUNNING or spec.phase == STARTING)
    for i, socket in ipairs(spec.sockets) do
        ADS_PowerOutlet.saveToXMLFile(socket, xmlFile, key .. ".socket" .. i)
    end
end

function M:onDelete()
    active[self], clientEngines[self] = nil, nil
    local spec = self[SPEC]
    if spec ~= nil and spec.smoke ~= nil then
        ADS_ExhaustPuffs.releasePuffLayer(spec.smoke)
        spec.smoke = nil
    end
    if spec ~= nil and spec.sockets ~= nil then
        for _, socket in ipairs(spec.sockets) do ADS_PowerOutlet.onDelete(socket) end
    end
end

local function writeState(spec, streamId)
    streamWriteUIntN(streamId, spec.phase, 2)
    if spec.phase == RUNNING then streamWriteUIntN(streamId, spec.loadWatts, WATTS_BITS)
    elseif spec.phase == STOPPING then streamWriteBool(streamId, spec.dry) end
    streamWriteBool(streamId, spec.capOpen)
end

local function readState(vehicle, spec, streamId, initial)
    local phase = streamReadUIntN(streamId, 2)
    if phase == RUNNING then setLoadWatts(spec, streamReadUIntN(streamId, WATTS_BITS)) end
    local dry = phase == STOPPING and streamReadBool(streamId)
    setPhase(vehicle, spec, phase, initial, dry)
    setCapOpen(vehicle, spec, streamReadBool(streamId))
end

function M:onWriteStream(streamId, connection)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    writeState(spec, streamId)
    for _, socket in ipairs(spec.sockets) do ADS_PowerOutlet.onWriteStream(socket, streamId) end
end

function M:onReadStream(streamId, connection)
    if not connection:getIsServer() then return end
    local spec = self[SPEC]
    readState(self, spec, streamId, true)
    for _, socket in ipairs(spec.sockets) do ADS_PowerOutlet.onReadStream(socket, streamId) end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then writeState(spec, streamId) end
    for _, socket in ipairs(spec.sockets) do ADS_PowerOutlet.onWriteUpdateStream(socket, streamId, connection, dirtyMask) end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamReadBool(streamId) then readState(self, spec, streamId, false) end
    for _, socket in ipairs(spec.sockets) do ADS_PowerOutlet.onReadUpdateStream(socket, streamId, timestamp, connection) end
end
