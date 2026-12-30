-- Collector's Edition USB ignition lock (g_ignitionLockManager) must sync with
-- ADS starter input and route START transitions through ADS_VehiclePerformance.startMotor
-- without bypassing cold/hard start, starter faults, battery/filter checks, or
-- causing an infinite start/stop loop under ENGINE_FAILURE.
-- Run: python tests/run_tests.py ADS_IgnitionLockStarterTest.lua
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function check(value, label)
    checks = checks + 1
    assert(value, label)
end
local function source(path)
    local file = assert(io.open(path, "r"))
    local text = file:read("*a"):gsub("\r\n", "\n")
    file:close()
    return text
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end

MotorState = { OFF = 0, IGNITION = 2, STARTING = 3, ON = 4 }
IgnitionLockState = { OFF = 0, IGNITION = 1, START = 2 }
InputAction = { TOGGLE_MOTOR_STATE = "TOGGLE_MOTOR_STATE", MOTOR_STATE_ON = "MOTOR_STATE_ON" }

dofile("scripts/ADS_Config.lua")
ADS_VehicleProfile = {getEngineFuelType = function() return "diesel" end,
    getDieselInjectionType = function() return "mechanical" end}
dofile("scripts/core/ADS_DieselFuel.lua")

dofile("scripts/core/ADS_Electrical.lua")

local warnings = {}
g_time = 1000
g_client = {}
g_currentMission = {
    time = 1000,
    controlledVehicle = nil,
    missionInfo = { automaticMotorStartEnabled = false },
    showBlinkingWarning = function(_, msg, duration)
        table.insert(warnings, { msg = msg, duration = duration })
    end
}
g_i18n = {
    getText = function(_, key) return key end
}

local attempts = 0
local sentEvents = {}
local missingFilterValue = false
local motorStartTimerMs = 1500

ADS_Factors = {
    recordEvent = function(_, id)
        if id == "starterAttempt" then attempts = attempts + 1 end
    end
}
ADS_StartButtonEvent = {
    send = function(vehicle, isDown, isHeld, isUp)
        table.insert(sentEvents, {
            kind = "startButton",
            vehicle = vehicle,
            isDown = isDown,
            isHeld = isHeld,
            isUp = isUp
        })
    end
}
ADS_EffectSyncEvent = {
    send = function(vehicle, effectId, status, timer, extraInt, extraFloat)
        table.insert(sentEvents, {
            kind = "effectSync",
            vehicle = vehicle,
            effectId = effectId,
            status = status,
            timer = timer,
            extraInt = extraInt,
            extraFloat = extraFloat
        })
    end
}
ADS_FullThrottleEvent = { send = function() end }
ADS_Consumables = {
    getMissingFieldFilter = function() return missingFilterValue end,
    getFieldFilterNameKey = function(_, filter) return "filter_" .. tostring(filter) end
}
ADS_Components = {
    getFirstDismantledComponent = function() return nil end,
    hasDismantledComponent = function() return false end,
    getComponentDefinition = function() return nil end
}
ADS_Audio = {
    play = function(vehicle, soundId)
        vehicle.audioPlays = vehicle.audioPlays + 1
        table.insert(vehicle.playedSounds, soundId)
    end,
    playRandom = function() end,
    updateLoop = function() end,
    isPlaying = function() return false end,
    setVolume = function() end,
    stop = function() end
}
dofile("scripts/ADS_Utils.lua")
g_localPlayer = {userId = 1}
ADS_ExhaustPuffs = { onMotorStateChanged = function(v, previous, current, ms)
    if current == MotorState.STARTING then v.sootMs = ms end
end }
AdvancedDamageSystem = {}
Motorized = {
    actionEventToggleMotorState = function(vehicle)
        vehicle.motorizedActionCalls = vehicle.motorizedActionCalls + 1
        if vehicle:getCanMotorRun() then
            vehicle:startMotor()
        end
    end,
    actionEventSetMotorStateOn = function(vehicle)
        vehicle.motorizedActionCalls = vehicle.motorizedActionCalls + 1
        if vehicle:getCanMotorRun() then
            vehicle:startMotor()
        end
    end
}

local function getEffectState(vehicle, id) return vehicle.effects[id] end
local function playBreakdownSound(vehicle, soundId)
    vehicle.sounds = vehicle.sounds + 1
    table.insert(vehicle.playedSounds, soundId)
end

ADS_VehiclePerformance = {
    STARTER_ENGAGEMENT_FAILURE_CLICK_SHARE = 0.4,
    STARTER_ENGAGEMENT_FAILURE_FREE_SPIN_SHARE = 0.3,
    EffectRegistry = {
        ENGINE_FAILURE = {},
        ENGINE_HARD_START_MODIFIER = {}
    },
    resolveEffect = function(vehicle, id) return vehicle.resolved[id] end,
    getEffectRuntime = function(vehicle, id)
        return vehicle.effects[id] ~= nil and vehicle.effects[id].extraData or nil
    end
}

-- Load production code blocks from ADS_VehiclePerformance.lua.
local vpText = source("scripts/core/ADS_VehiclePerformance.lua")
local coldStart = assert(vpText:find("function M.getColdStartDeficit", 1, true))
local coldEnd = assert(vpText:find("M.ConditionRegistry = {", coldStart, true))
assert(loadstring("local M = ADS_VehiclePerformance\n" .. vpText:sub(coldStart, coldEnd - 1)))()

local setMotorStart = assert(vpText:find("local function setMotorStateWithExhaust", 1, true))
local setMotorEnd = assert(vpText:find("\n-- ----------------------------------------------------------", setMotorStart, true))
local setMotorStateWithExhaust = assert(loadstring(
    vpText:sub(setMotorStart, setMotorEnd - 1) .. "\nreturn setMotorStateWithExhaust",
    "setMotorStateWithExhaust"
))()

local engineFailStart = assert(vpText:find("M.EffectRegistry.ENGINE_FAILURE.handler = {", 1, true))
local engineFailEnd = assert(vpText:find("\n-- ----------------------------------------------------------", engineFailStart, true))
assert(loadstring(
    "local M = ADS_VehiclePerformance\n"
    .. "local getEffectState, syncStarterCrankingSample, addFuncToActive, removeFuncFromActive, log_dbg = ...\n"
    .. vpText:sub(engineFailStart, engineFailEnd - 1),
    "ENGINE_FAILURE"
))(
    getEffectState,
    function() end,
    function(v, name, fn) v.spec_AdvancedDamageSystem.activeFunctions[name] = fn end,
    function(v, name) v.spec_AdvancedDamageSystem.activeFunctions[name] = nil end,
    function() end
)

local starterSectionStart = assert(vpText:find("do\nlocal function getStarterAttemptTimeMs()", 1, true))
local starterSectionEnd = assert(vpText:find("--               GEAR_SHIFT_FAILURE_CHANCE", starterSectionStart, true))
assert(loadstring(
    "local M = ADS_VehiclePerformance\n"
    .. "local getEffectState, playBreakdownSound, syncStarterCrankingSample, playStarterCrankingEndSample, "
    .. "addFuncToActive, removeFuncFromActive, log_dbg = ...\n"
    .. vpText:sub(starterSectionStart, starterSectionEnd - 1),
    "ADS starter + ignition lock"
))(
    getEffectState,
    playBreakdownSound,
    function(v)
        local hard = v.effects.ENGINE_HARD_START_MODIFIER
        if hard ~= nil and hard.extraData.status == "CRANKING" then
            v.crankingLoops = (v.crankingLoops or 0) + 1
        end
    end,
    function(v) v.catchSamples = (v.catchSamples or 0) + 1 end,
    function(v, name, fn) v.spec_AdvancedDamageSystem.activeFunctions[name] = fn end,
    function(v, name) v.spec_AdvancedDamageSystem.activeFunctions[name] = nil end,
    function() end
)

local canRunStart = assert(vpText:find("function ADS_VehiclePerformance.getCanMotorRun", 1, true))
local canRunEnd = assert(vpText:find("function ADS_VehiclePerformance.getMotorNotAllowedWarning", canRunStart, true))
assert(loadstring(
    "local M = ADS_VehiclePerformance\n"
    .. vpText:sub(canRunStart, canRunEnd - 1),
    "getCanMotorRun"
))()

-- Load AdvancedDamageSystem:onLeaveVehicle from ADS_Specialization.lua.
local specText = source("scripts/core/ADS_Specialization.lua")
local leaveStart = assert(specText:find("local function resetDriverInput", 1, true))
local leaveEnd = assert(specText:find("function AdvancedDamageSystem.updateStartButtonActionEvents", leaveStart, true))
assert(loadstring(specText:sub(leaveStart, leaveEnd - 1), "onLeaveVehicle"))()

local rolls
math.random = function()
    if rolls == nil or #rolls == 0 then return 0.99 end
    return table.remove(rolls, 1)
end

local function makeIgnitionLock(available, state)
    return {
        _available = available,
        _state = state,
        getIsAvailable = function(self) return self._available end,
        getState = function(self) return self._state end
    }
end

local function makeVehicle(opts)
    opts = opts or {}
    local vehicle = {
        isServer = opts.isServer ~= false,
        isClient = opts.isClient ~= false,
        spec_enterable = {isEntered = opts.isClient ~= false, isControlled = true, controllerUserId = 1},
        motorState = MotorState.OFF,
        startingTimer = 0,
        nativeSetMotorStateCalls = 0,
        nativeStartingCalls = 0,
        nativeStartMotorCalls = 0,
        stopMotorCalls = 0,
        motorizedActionCalls = 0,
        sounds = 0,
        audioPlays = 0,
        playedSounds = {},
        effects = {},
        resolved = {},
        activeForInput = opts.activeForInput ~= false,
        aiActive = opts.aiActive == true,
        adsExcluded = opts.adsExcluded == true,
        underService = opts.underService == true,
        throwInNativeStart = false,
        spec_AdvancedDamageSystem = {
            startButtonDown = false,
            startButtonHeld = false,
            startButtonUp = false,
            ignitionLockStartHeld = false,
            ignitionLockStartTriggered = false,
            allowNativeMotorStartingDepth = 0,
            starterAttemptInProgress = false,
            starterAttemptNextAllowedTimeMs = 0,
            batteryTerminalsDisconnected = opts.batteryDisconnected == true,
            rawEngineTemperature = 20,
            vehicleProfile = {electronicEngineControl = true},
            activeFunctions = {}
        }
    }

    function vehicle:getMotorState() return self.motorState end
    function vehicle:getIsMotorStarted() return self.motorState == MotorState.ON end
    function vehicle:getIsADSExcluded() return self.adsExcluded end
    function vehicle:getIsAIActive() return self.aiActive end
    function vehicle:getIsActiveForInput(_) return self.activeForInput end
    function vehicle:isUnderService() return self.underService end
    function vehicle:getMotorNotAllowedWarning() return "vanilla_not_allowed" end

    local function nativeSetMotorState(self, state, noEventSend)
        self.nativeSetMotorStateCalls = self.nativeSetMotorStateCalls + 1
        if state == MotorState.STARTING then
            self.nativeStartingCalls = self.nativeStartingCalls + 1
            self.startingTimer = motorStartTimerMs
        end
        self.motorState = state
        return "native_setMotorState"
    end

    function vehicle:setMotorState(motorState, noEventSend)
        return setMotorStateWithExhaust(self, nativeSetMotorState, motorState, noEventSend)
    end

    local function nativeStartMotor(self, noEventSend)
        self.nativeStartMotorCalls = self.nativeStartMotorCalls + 1
        if self.throwInNativeStart then
            error("simulated native start error")
        end
        if self.motorState == MotorState.OFF or self.motorState == MotorState.IGNITION then
            self:setMotorState(MotorState.STARTING, true)
        end
    end

    function vehicle:startMotor(noEventSend, passed, settled)
        return ADS_VehiclePerformance.startMotor(self, nativeStartMotor, noEventSend, passed, settled)
    end

    function vehicle:stopMotor(noEventSend)
        self.stopMotorCalls = self.stopMotorCalls + 1
        if self.motorState == MotorState.ON or self.motorState == MotorState.STARTING then
            self:setMotorState(MotorState.OFF, true)
        end
    end

    function vehicle:getCanMotorRun()
        return ADS_VehiclePerformance.getCanMotorRun(self, function() return true end)
    end

    return vehicle
end

-- Exact mirror of Motorized:onUpdateTick lines 1326-1357 + Motorized:onUpdate STARTING->ON.
local function runMotorizedIgnitionTick(vehicle, dt)
    if vehicle.motorState == MotorState.STARTING and vehicle.isServer then
        vehicle.startingTimer = vehicle.startingTimer - dt
        if vehicle.startingTimer <= 0 then
            vehicle:setMotorState(MotorState.ON)
        end
    end

    if vehicle.isClient and vehicle:getIsActiveForInput(true) then
        if g_ignitionLockManager ~= nil and g_ignitionLockManager:getIsAvailable() then
            if not vehicle:getIsAIActive() then
                local ignitionState = g_ignitionLockManager:getState()
                local motorState = vehicle:getMotorState()

                if ignitionState == IgnitionLockState.OFF then
                    if motorState ~= MotorState.OFF then
                        vehicle:setMotorState(MotorState.OFF)
                    end
                elseif ignitionState == IgnitionLockState.IGNITION then
                    if motorState == MotorState.OFF then
                        vehicle:setMotorState(MotorState.IGNITION)
                    end
                elseif ignitionState == IgnitionLockState.START then
                    if motorState ~= MotorState.STARTING and motorState ~= MotorState.ON then
                        if vehicle:getCanMotorRun() then
                            vehicle:setMotorState(MotorState.STARTING)
                        else
                            local warning = vehicle:getMotorNotAllowedWarning()
                            if warning ~= nil then
                                g_currentMission:showBlinkingWarning(warning, 2000)
                            end
                        end
                    end
                end
            end
        end
    end
end

local function runAdsTick(vehicle, dt)
    if vehicle.isClient and not vehicle:getIsADSExcluded() then
        ADS_VehiclePerformance.syncIgnitionLockInput(vehicle, vehicle:getIsActiveForInput(true))
    end
    for _, fn in pairs(vehicle.spec_AdvancedDamageSystem.activeFunctions) do
        fn(vehicle, dt)
    end
end

local function stepFrame(vehicle, dt, adsFirst)
    g_currentMission.time = g_currentMission.time + dt
    g_time = g_time + dt
    if adsFirst then
        runAdsTick(vehicle, dt)
        runMotorizedIgnitionTick(vehicle, dt)
    else
        runMotorizedIgnitionTick(vehicle, dt)
        runAdsTick(vehicle, dt)
    end
end

local function resetGlobals()
    attempts = 0
    sentEvents = {}
    warnings = {}
    missingFilterValue = false
    rolls = nil
    g_currentMission.time = 1000
    g_time = 1000
    g_currentMission.missionInfo.automaticMotorStartEnabled = false
end

-- 1. Healthy vehicle normal start via OFF -> IGNITION -> START -> IGNITION -> OFF
--    Tested in both frame orders and with automaticMotorStartEnabled = true.
for _, adsFirst in ipairs({ true, false }) do
    for _, autoStart in ipairs({ false, true }) do
        resetGlobals()
        g_currentMission.missionInfo.automaticMotorStartEnabled = autoStart
        g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.OFF)
        local v = makeVehicle()
        g_currentMission.controlledVehicle = v

        stepFrame(v, 16, adsFirst)
        equal(v.motorState, MotorState.OFF, "healthy OFF stays OFF")

        g_ignitionLockManager._state = IgnitionLockState.IGNITION
        stepFrame(v, 16, adsFirst)
        equal(v.motorState, MotorState.IGNITION, "IGNITION transition never blocked")

        g_ignitionLockManager._state = IgnitionLockState.START
        stepFrame(v, 16, adsFirst)
        equal(v.motorState, MotorState.STARTING, "healthy key START enters STARTING")
        equal(v.nativeStartMotorCalls, 1, "healthy key START routes through startMotor")
        equal(attempts, 1, "healthy key START records 1 starterAttempt")
        equal(v.spec_AdvancedDamageSystem.startButtonHeld, true, "key START holds startButtonHeld")

        for _ = 1, 10 do
            stepFrame(v, 16, adsFirst)
        end
        equal(attempts, 1, "holding key in START does not repeat starterAttempt")

        -- Finish native STARTING -> ON and snap key back to IGNITION.
        stepFrame(v, 1500, adsFirst)
        equal(v.motorState, MotorState.ON, "healthy motor reaches ON")
        g_ignitionLockManager._state = IgnitionLockState.IGNITION
        stepFrame(v, 16, adsFirst)
        equal(v.motorState, MotorState.ON, "snapping back to IGNITION keeps motor ON")
        equal(v.spec_AdvancedDamageSystem.startButtonHeld, false, "snapping to IGNITION clears startButtonHeld")

        -- Turn key to OFF.
        g_ignitionLockManager._state = IgnitionLockState.OFF
        stepFrame(v, 16, adsFirst)
        equal(v.motorState, MotorState.OFF, "key OFF stops motor cleanly")
    end
end

-- 2. ENGINE_HARD_START_MODIFIER: cranks while held, starts on PASSED, cancels on release
resetGlobals()
g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
do
    local v = makeVehicle()
    v.motorState = MotorState.IGNITION
    v.effects.ENGINE_HARD_START_MODIFIER = {
        value = 60,
        extraData = { status = "IDLE", timer = 0 }
    }
    ADS_VehiclePerformance.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler.apply(v, v.effects.ENGINE_HARD_START_MODIFIER,
        ADS_VehiclePerformance.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler)

    -- A single sample fixes the countdown even if the resolved effect changes.
    rolls = { 0.75, 0.1 }
    g_ignitionLockManager._state = IgnitionLockState.START
    for _ = 1, 5 do
        stepFrame(v, 16, false)
    end
    equal(v.motorState, MotorState.IGNITION, "hard start key START does not bypass to STARTING")
    equal(v.nativeStartingCalls, 0, "hard start has zero premature STARTING calls")
    equal(v.effects.ENGINE_HARD_START_MODIFIER.extraData.status, "CRANKING", "hard start enters CRANKING")
    equal(attempts, 1, "hard start records exactly 1 starterAttempt while held")

    local hard = v.effects.ENGINE_HARD_START_MODIFIER
    equal(#rolls, 1, "one sample across all crank ticks")
    equal(hard.extraData.timer, 75000 - 80, "elapsed time consumed once")
    hard.value = 2
    stepFrame(v, 120, false)
    equal(hard.extraData.timer, 74800, "changing the effect does not resample a live attempt")

    -- Release key to IGNITION mid-crank: cancels CRANKING -> IDLE.
    g_ignitionLockManager._state = IgnitionLockState.IGNITION
    stepFrame(v, 16, false)
    equal(v.effects.ENGINE_HARD_START_MODIFIER.extraData.status, "IDLE", "releasing key cancels hard-start crank")
    equal(v.spec_AdvancedDamageSystem.startButtonHeld, false, "releasing key clears startButtonHeld")

    equal(hard.extraData.timer, 0, "release discards the previous duration")
    -- A new attempt uses the updated effect and ignores resting voltage.
    v.spec_AdvancedDamageSystem.batteryTerminalVoltageV = 11.7
    rolls = { 0.0 }
    g_ignitionLockManager._state = IgnitionLockState.START
    stepFrame(v, 16, false)
    equal(attempts, 2, "second key turn records a second starterAttempt")
    equal(hard.extraData.timer, 984, "minimum duration is half the new two-second base")
    stepFrame(v, 983, false)
    equal(hard.extraData.status, "CRANKING", "crank waits for its deadline")
    stepFrame(v, 1, false)
    equal(hard.extraData.status, "PASSED", "deadline enters PASSED")
    equal(hard.extraData.timer, 500, "short catch delay")
    stepFrame(v, 500, false)
    equal(v.motorState, MotorState.STARTING, "PASSED completion triggers STARTING")
    stepFrame(v, 1600, false)
    equal(v.motorState, MotorState.ON, "motor reaches ON after PASSED")
end

-- Cold adds time. Warm and hot engines retain the entire underlying delay.
for _, case in ipairs({
    {-40, 0, 72000}, {-30, 0, 72000}, {-27.5, 0, 56000}, {-25, 0, 40000},
    {-22.5, 0, 31000}, {-20, 0, 22000},
    {-20, 10, 32000}, {-15, 0, 15000}, {-12.5, 0, 12000}, {-10, 10, 19000},
    {-5, 0, 4000}, {0, 0, 1000}, {2.5, 0, 500}, {5, 10, 10000}, {30, 10, 10000},
    {60, 10, 10000}, {90, 10, 10000}, {110, 10, 10000}, {-99, 2, 2000}
}) do
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    local v = makeVehicle()
    v.motorState = MotorState.IGNITION
    v.spec_AdvancedDamageSystem.rawEngineTemperature = case[1]
    local hard = {value = case[2], extraData = {status = "IDLE", timer = 0}}
    v.effects.ENGINE_HARD_START_MODIFIER = hard
    local handler = ADS_VehiclePerformance.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler
    handler.apply(v, hard, handler)
    rolls = {0.5}
    stepFrame(v, 100, false)
    equal(hard.extraData.timer, case[3] - 100, "cranking at engine temperature " .. case[1])
end

dofile("scripts/core/ADS_GlowPlugs.lua")
do
    local id = "ENGINE_HARD_START_MODIFIER"
    local handler = ADS_VehiclePerformance.EffectRegistry[id].handler
    local function coldVehicle(base)
        resetGlobals()
        g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
        local v = makeVehicle()
        v.motorState = MotorState.IGNITION
        v.spec_AdvancedDamageSystem.rawEngineTemperature = -30
        local hard = {value = base, extraData = {status = "IDLE", timer = 0}}
        v.effects[id] = hard
        handler.apply(v, hard, handler)
        return v, v.spec_AdvancedDamageSystem, hard.extraData
    end
    local function crank(v, ms)
        rolls = {0.5}
        g_ignitionLockManager._state = IgnitionLockState.START
        stepFrame(v, ms, false)
    end
    local function pause(v, ms)
        g_ignitionLockManager._state = IgnitionLockState.IGNITION
        stepFrame(v, 0, false)
        stepFrame(v, ms, false)
    end

    -- Three 25 s attempts, each followed by a 15 s pause. Only newly
    -- earned progress loses 20% on release. No decay while cranking.
    local v, spec, runtime = coldVehicle(0)
    for _, left in ipairs({47000, 30182, 16040}) do
        crank(v, 100)
        stepFrame(v, 24900, false)
        equal(math.floor(runtime.timer + 0.5), left, "remaining cold crank time")
        pause(v, 15000)
        equal(runtime.status, "IDLE", "release stops the attempt")
    end
    crank(v, 29147)
    equal(runtime.status, "CRANKING", "fourth attempt still needs the last millisecond")
    stepFrame(v, 1, false)
    equal(runtime.status, "PASSED", "fourth attempt catches at 29.148 s")
    equal(spec.pendingCrankMs, 72000, "retained cranks restore the full smoke duration exactly once")
    equal(attempts, 4, "every attempt still costs a starter cycle")
    local release = g_currentMission.time + ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.STARTUP_SOOT.CATCH_AT_MS
        / (1 + runtime.starterPitch)
    stepFrame(v, 500, false)
    equal(spec.starterReleaseMs, release, "cold load ends at the pitched cue measured from PASSED")
    stepFrame(v, 1600, false)
    equal(spec.starterReleaseMs, nil, "ON clears the temporary release time")
    equal(v.motorState, MotorState.ON, "native start completed")
    equal(spec.coldCrankProgress, nil, "running clears retained progress")
    equal(spec.crankSmokeProgress, nil, "running clears smoke history")
    equal(v.sootMs, 72000, "the native catch uses the combined duration")
    equal(spec.rawEngineTemperature, -30, "local heat does not warm coolant")

    v, spec, runtime = coldVehicle(4)
    crank(v, 10000)
    pause(v, 60000)
    crank(v, 1000)
    equal(runtime.timer, 71000, "one minute halves the retained eight seconds")
    pause(v, 0)
    spec.components = {glowPlugSet = {installed = true}}
    spec.rawEngineTemperature = -15
    spec.glowPlugCycle = {heat = 1, stoppedAt = g_currentMission.time,
        readyUntil = g_currentMission.time + 5000, coolUntil = g_currentMission.time + 30000}
    crank(v, 100)
    equal(runtime.timer, 3900, "preheat plus residual heat cannot erase the separate fault delay")
    stepFrame(v, 3900, false)
    equal(spec.pendingCrankMs, 8800, "four seconds retained plus 0.8 s from the retry and four new seconds")

    v, spec, runtime = coldVehicle(8)
    spec.rawEngineTemperature = 85
    crank(v, 5000)
    pause(v, 60000)
    equal(spec.coldCrankProgress, nil, "fault-only cranking earns no heat credit")
    crank(v, 8000)
    equal(runtime.status, "PASSED", "warm fault delay remains unchanged")
    equal(spec.pendingCrankMs, 10000, "warm retry includes two seconds of decayed smoke history")

    v, spec, runtime = coldVehicle(0)
    crank(v, 10000)
    pause(v, 0)
    spec.rawEngineTemperature = -10
    spec.components = {glowPlugSet = {installed = true}}
    spec.glowPlugCycle = {heat = 1, stoppedAt = g_currentMission.time,
        readyUntil = g_currentMission.time + 5000, coolUntil = g_currentMission.time + 30000}
    local oldServer = g_server
    g_server = {}
    crank(v, 0)
    g_server = oldServer
    equal(v.motorState, MotorState.STARTING, "preheat removes the countdown")
    equal(v.sootMs, 8000, "immediate native retry still uses the previous crank")
    local sootEvents = 0
    for _, event in ipairs(sentEvents) do
        if event.effectId == "STARTER_SOOT" then
            sootEvents = sootEvents + 1
            equal(event.extraInt, 8000, "direct retry carries no extra heat credit")
        end
    end
    equal(sootEvents, 1, "direct retry publishes the remaining smoke time once")

    v, spec, runtime = coldVehicle(4)
    spec.vehicleProfile.featureValues = {["engine.fuelType"] = "petrol"}
    crank(v, 4000)
    pause(v, 0)
    crank(v, 100)
    equal(runtime.timer, 13900, "non-diesel cranking does not carry over")
    equal(spec.coldCrankProgress, nil, "no diesel progress on other fuel types")
    equal(spec.crankSmokeProgress, nil, "no diesel smoke history on other fuel types")
end

-- The server captures the aid at engagement. Subsequent cooling must not
-- prolong an ongoing crank or change the delay due to other components.
for _, intake in ipairs({false, true}) do
    resetGlobals()
    local v = makeVehicle()
    local spec = v.spec_AdvancedDamageSystem
    spec.rawEngineTemperature = -10
    spec.components = {[intake and "intakeAirHeater" or "glowPlugSet"] = {installed = true}}
    local t = g_currentMission.time
    local readyUntil = t + (intake and 9000 or 4000)
    spec.glowPlugCycle = {intake = intake, startedAt = t - 9000, durationMs = 8000, sampledAt = t - 1000,
        readyUntil = readyUntil, coolUntil = readyUntil + (intake and 10000 or 25000), heat = 1}
    spec.glowPlugActive, spec.glowPlugReady = true, true
    local transitions = 0
    ADS_GlowPlugEvent = {sync = function() transitions = transitions + 1 end}
    v:startMotor(false)
    equal(v:getMotorState(), MotorState.STARTING, "ready heater permits immediate native engagement")
    equal(spec.glowPlugReady, false, "native start turns off READY")
    equal(spec.glowPlugActive, false, "native start disables preheat")
    equal(spec.glowPlugCycle.stoppedAt, intake and t or t - 1000, "power ends at crank or plug cutoff")
    equal(v.crankingLoops, nil, "no hard start sound when ready")
    v:setMotorState(MotorState.ON, true)
    equal(transitions, 1, "no duplicate shutdown event on running")
    g_currentMission.time = t + 2000
    v:stopMotor()
    equal(transitions, 2, "stopping inside the original ready window restores the lamp")
    equal(spec.glowPlugReady, true, "residual heat remains ready")
    equal(spec.glowPlugCycle.readyUntil, readyUntil, "original expiry survives the stop")
    equal(ADS_GlowPlugs.getStoredEfficiency(v, 15), 1, "the second start still has full assistance")
    v:startMotor(false)
    equal(v.nativeStartingCalls, 2, "rapid restart engages normally")
    equal(transitions, 3, "the second start hides the lamp again")
    v:setMotorState(MotorState.ON, true)
    g_currentMission.time = readyUntil + 1000
    v:stopMotor()
    equal(transitions, 3, "no new readiness after expiry")
    equal(spec.glowPlugReady, false, "running time counts toward cooling")
end
for _, case in ipairs({{-15, 3, 5000}, {-12.5, 0, 1000}, {-10, 0, 0}, {-10, 2, 2000}, {-5, 0, 0}, {0, 0, 0}}) do
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    local v = makeVehicle()
    local spec = v.spec_AdvancedDamageSystem
    v.motorState = MotorState.IGNITION
    spec.rawEngineTemperature = case[1]
    spec.components = {glowPlugSet = {installed = true}}
    spec.glowPlugCycle = {heat = 1, stoppedAt = g_currentMission.time,
        readyUntil = g_currentMission.time + 5000, coolUntil = g_currentMission.time + 30000}
    local hard = {value = case[2], extraData = {status = "IDLE", timer = 0}}
    v.effects.ENGINE_HARD_START_MODIFIER = hard
    local handler = ADS_VehiclePerformance.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler
    handler.apply(v, hard, handler)
    rolls = {0.5}
    stepFrame(v, 100, false)
    if case[3] == 0 then
        equal(v:getMotorState(), MotorState.STARTING, "full preheat goes straight to native start on the first frame")
        equal(v.nativeStartingCalls, 1, "one native start")
        equal(attempts, 1, "native start retains starter wear")
        equal(hard.extraData.status, "IDLE", "zero duration never enters CRANKING or PASSED")
        equal(v.crankingLoops, nil, "no hard start loop")
        equal(v.catchSamples, nil, "no hard start catch sound")
        for _, event in ipairs(sentEvents) do
            check(event.kind ~= "effectSync", "zero duration never announces a hard start")
        end
    else
        equal(math.floor(hard.extraData.timer + 0.5), case[3] - 100, "heated crank at " .. case[1])
        equal(v.crankingLoops, 1, "positive delay keeps the cranking loop")
        spec.glowPlugCycle = nil
        stepFrame(v, 100, false)
        equal(math.floor(hard.extraData.timer + 0.5), case[3] - 200, "crank duration is fixed")
        stepFrame(v, case[3] - 199, false)
        equal(v.catchSamples, 1, "positive delay keeps the catch sound")
        equal(hard.extraData.timer, 500, "positive delay retains the catch interval")
    end
end

-- Cold delay is additive and uses the same sample with its own spread.
do
    local v = makeVehicle()
    local spec = v.spec_AdvancedDamageSystem
    local handler = ADS_VehiclePerformance.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler
    spec.rawEngineTemperature = -15
    spec.components = {cylinderPistonCranktrain = {}}
    local function duration(wear, roll, base, heat)
        spec.components.cylinderPistonCranktrain.resource = 1 - wear
        rolls = {roll, 0.1}
        local ms = handler.getCrankingDurationMs(v, base or 0, heat)
        equal(#rolls, 1, "one duration sample for both penalties")
        return math.floor(ms + 0.5)
    end
    for _, pair in ipairs({{0, 15000}, {0.6, 15000}, {0.7, 15750}, {0.8, 18000}, {0.9, 21750}, {1, 27000}}) do
        equal(duration(pair[1], 0.5), pair[2], "cylinder wear " .. pair[1])
    end
    equal(duration(0, 0), 12000, "minimum cold duration")
    equal(duration(0, 1), 18000, "maximum cold duration")
    equal(duration(0, 0, 4), 14000, "minimum regular delay added in full")
    equal(duration(0.8, 0.5, 3.5), 21500, "worn cold diesel plus electrical and starter penalties")
    equal(duration(0.8, 0.5, 4, 0.5), 13000, "partial aid reduces only the cold share")
    equal(duration(0.8, 0.5, 4, 1), 4000, "full aid leaves regular delay")
    spec.vehicleProfile.electronicEngineControl = false
    equal(duration(0, 0.5, 4), 26500, "mechanical control scales only the diesel cold delay")
    spec.rawEngineTemperature = -30
    equal(duration(0, 0.5), 108000, "mechanical cold delay stays outside the regular effect cap")
    spec.rawEngineTemperature = 5
    equal(duration(1, 0.5, 4), 4000, "wear cannot create cold delay on a warm engine")
    spec.rawEngineTemperature = -20
    for _, fuel in ipairs({"petrol", "methane", "unknown", "electric"}) do
        spec.vehicleProfile = {featureValues = {["engine.fuelType"] = fuel}}
        equal(duration(1, 0.5), fuel == "electric" and 0 or 5000, "non-diesel handling " .. fuel)
    end
end

-- 3. ENGINE_FAILURE with starter = true (ECU): cranks while held, NO start/stop loop, stops on release
resetGlobals()
g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
do
    local v = makeVehicle()
    v.motorState = MotorState.IGNITION
    v.effects.ENGINE_FAILURE = {
        value = 1,
        extraData = { status = "IDLE", starter = true }
    }
    v.resolved.ENGINE_FAILURE = { value = true, metadata = { starter = true } }
    ADS_VehiclePerformance.EffectRegistry.ENGINE_FAILURE.handler.apply(v, v.effects.ENGINE_FAILURE,
        ADS_VehiclePerformance.EffectRegistry.ENGINE_FAILURE.handler)

    equal(v:getCanMotorRun(), true, "ECU ENGINE_FAILURE allows starter cranking via getCanMotorRun")
    g_ignitionLockManager._state = IgnitionLockState.START
    for _ = 1, 20 do
        stepFrame(v, 16, false)
    end
    equal(v.effects.ENGINE_FAILURE.extraData.status, "CRANKING", "ECU failure cranks while key held in START")
    equal(attempts, 1, "ECU failure records 1 starterAttempt per key turn")
    equal(v.nativeStartingCalls, 0, "ECU failure never forces native STARTING")
    equal(v.stopMotorCalls, 0, "ECU failure causes zero start/stop loops")

    g_ignitionLockManager._state = IgnitionLockState.IGNITION
    stepFrame(v, 16, false)
    equal(v.effects.ENGINE_FAILURE.extraData.status, "IDLE", "releasing key to IGNITION stops ECU cranking")
end

-- 4. ENGINE_FAILURE with starter = false (electrical): does not start or crank
resetGlobals()
g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
do
    local v = makeVehicle()
    v.motorState = MotorState.IGNITION
    v.effects.ENGINE_FAILURE = {
        value = 1,
        extraData = { status = "IDLE", starter = false }
    }
    v.resolved.ENGINE_FAILURE = { value = true, metadata = { starter = false } }
    ADS_VehiclePerformance.EffectRegistry.ENGINE_FAILURE.handler.apply(v, v.effects.ENGINE_FAILURE,
        ADS_VehiclePerformance.EffectRegistry.ENGINE_FAILURE.handler)

    equal(v:getCanMotorRun(), false, "non-starter ENGINE_FAILURE blocks getCanMotorRun")
    g_ignitionLockManager._state = IgnitionLockState.START
    for _ = 1, 5 do
        stepFrame(v, 16, false)
    end
    equal(v.motorState, MotorState.IGNITION, "non-starter ENGINE_FAILURE never starts")
    equal(attempts, 0, "non-starter ENGINE_FAILURE records 0 starterAttempts")
    equal(v.effects.ENGINE_FAILURE.extraData.status, "IDLE", "non-starter ENGINE_FAILURE never cranks")
    -- Also verify direct setMotorState(STARTING) cannot bypass ENGINE_FAILURE.
    v:setMotorState(MotorState.STARTING)
    equal(v.motorState, MotorState.IGNITION, "direct setMotorState(STARTING) blocked under non-starter ENGINE_FAILURE")
end

-- 5. STARTER_FULL_FAILURE_EFFECT: blocked, solenoid click once per key turn
resetGlobals()
g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
do
    local v = makeVehicle()
    v.motorState = MotorState.IGNITION
    v.resolved.STARTER_FULL_FAILURE_EFFECT = { value = true }

    g_ignitionLockManager._state = IgnitionLockState.START
    for _ = 1, 10 do
        stepFrame(v, 16, false)
    end
    equal(v.motorState, MotorState.IGNITION, "dead starter blocks ignition lock start")
    equal(v.nativeStartingCalls, 0, "dead starter never enters STARTING")
    equal(v.sounds, 1, "dead starter clicks solenoid once while held")
    equal(v.playedSounds[1], "vehicle.starterSolenoidClick", "dead starter only chatters")
    equal(attempts, 0, "dead starter records 0 starterAttempts")

    g_ignitionLockManager._state = IgnitionLockState.IGNITION
    stepFrame(v, 16, false)
    g_ignitionLockManager._state = IgnitionLockState.START
    stepFrame(v, 16, false)
    equal(v.sounds, 2, "turning key again clicks solenoid one more time")
end

-- 6. STARTER_ENGAGEMENT_FAILURE_EFFECT: fails on bad roll (1 click/grind), passes on next turn
resetGlobals()
g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
do
    local v = makeVehicle()
    v.motorState = MotorState.IGNITION
    v.resolved.STARTER_ENGAGEMENT_FAILURE_EFFECT = { value = 0.5 }
    rolls = { 0.1, 0.9 } -- fails engagement

    g_ignitionLockManager._state = IgnitionLockState.START
    for _ = 1, 10 do
        stepFrame(v, 16, false)
    end
    equal(v.motorState, MotorState.IGNITION, "failed engagement blocks start while held")
    equal(attempts, 1, "failed engagement records 1 attempt")
    equal(v.sounds, 1, "failed engagement plays sound once per key turn")

    g_ignitionLockManager._state = IgnitionLockState.IGNITION
    stepFrame(v, 16, false)
    rolls = { 0.9 } -- passes engagement
    g_ignitionLockManager._state = IgnitionLockState.START
    stepFrame(v, 16, false)
    equal(attempts, 2, "second turn records second attempt")
    equal(v.motorState, MotorState.STARTING, "passing engagement starts motor")
end

-- The dominant cause selects the clip without rerolling a failed attempt.
for _, case in ipairs({
    {1, 0.1, "vehicle.starterSolenoidClick"},
    {2, 0.1, "vehicle.starterStall"},
    {2, 0.5, "vehicle.starterFreeSpin"},
    {1, 0.9, "vehicle.starterGrind"}
}) do
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
    local v = makeVehicle()
    v.motorState = MotorState.IGNITION
    v.resolved.STARTER_ENGAGEMENT_FAILURE_EFFECT = {
        value = 0.5, winnerContributionIndex = case[1],
        contributions = {
            {source = {breakdownId = "STARTER_UNDERVOLTAGE"}},
            {source = {breakdownId = "STARTER_MOTOR_FAILURE"}}
        }
    }
    rolls = {0.1, case[2], 0.99}
    g_ignitionLockManager._state = IgnitionLockState.START
    for i = 1, 80 do stepFrame(v, 16, false) end
    equal(v.playedSounds[1], case[3], "sound follows failed engagement")
    equal(v.sounds, 1, "holding the key cannot repeat the clip")
    equal(#rolls, 1, "no additional random draw")
    equal(attempts, 1, "one failed attempt")
    equal(v.nativeStartingCalls, 0, "sound cannot start the engine")
end

-- 7. Missing field filter & disconnected battery terminals: blocked with 0 attempts
resetGlobals()
g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
do
    local vFilter = makeVehicle()
    vFilter.motorState = MotorState.IGNITION
    g_currentMission.controlledVehicle = vFilter
    missingFilterValue = "motorOilFilter"
    g_ignitionLockManager._state = IgnitionLockState.START
    for _ = 1, 5 do
        stepFrame(vFilter, 16, false)
    end
    equal(vFilter.motorState, MotorState.IGNITION, "missing field filter blocks ignition lock start")
    equal(attempts, 0, "missing field filter records 0 starterAttempts")
    equal(vFilter.nativeStartingCalls, 0, "missing field filter never enters STARTING")
    check(#warnings >= 1, "missing field filter shows warning")

    resetGlobals()
    local vBattery = makeVehicle({ batteryDisconnected = true })
    vBattery.motorState = MotorState.IGNITION
    g_ignitionLockManager._state = IgnitionLockState.START
    for _ = 1, 5 do
        stepFrame(vBattery, 16, false)
    end
    equal(vBattery.motorState, MotorState.IGNITION, "disconnected battery terminals block ignition lock start")
    equal(attempts, 0, "disconnected battery records 0 starterAttempts")
    equal(vBattery.nativeStartingCalls, 0, "disconnected battery never enters STARTING")

    for state = 0, 1 do
        resetGlobals()
        local testVehicle = makeVehicle({batteryDisconnected = state == 0})
        testVehicle.spec_AdvancedDamageSystem.electricalLabOverrides = {terminalsDisconnected = state}
        testVehicle.motorState = MotorState.IGNITION
        g_ignitionLockManager._state = IgnitionLockState.START
        stepFrame(testVehicle, 16, false)
        equal(testVehicle.motorState, state == 1 and MotorState.IGNITION or MotorState.STARTING,
            "Test Lab terminal override takes precedence for ignition")
    end
end

-- 8. Keyboard start unaffected when lock unavailable, and not cancelled when lock is IGNITION
resetGlobals()
g_ignitionLockManager = nil
do
    local v = makeVehicle()
    v.effects.ENGINE_HARD_START_MODIFIER = {
        value = 60,
        extraData = { status = "IDLE", timer = 0 }
    }
    ADS_VehiclePerformance.onStartButtonAction(v, InputAction.TOGGLE_MOTOR_STATE, 1)
    ADS_VehiclePerformance.syncIgnitionLockInput(v, true)
    equal(v.spec_AdvancedDamageSystem.startButtonHeld, true, "keyboard start works with g_ignitionLockManager = nil")
    equal(attempts, 1, "keyboard start records 1 attempt")
    equal(v.effects.ENGINE_HARD_START_MODIFIER.extraData.status, "CRANKING", "keyboard hard start cranks")

    -- Lock available in IGNITION must NOT cancel keyboard hold!
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.IGNITION)
    ADS_VehiclePerformance.syncIgnitionLockInput(v, true)
    equal(v.spec_AdvancedDamageSystem.startButtonHeld, true, "lock in IGNITION does not fight keyboard hold")
end

-- Input can be active on a second cab in the attachment chain. The local
-- key must neither take over that starter nor intercept its native state.
do
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    local v = makeVehicle()
    v.spec_enterable.isEntered = false
    v.spec_enterable.controllerUserId = 2
    equal(ADS_VehiclePerformance.syncIgnitionLockInput(v, true), false, "other cab ignores local key")
    v:setMotorState(MotorState.STARTING)
    equal(v.nativeStartingCalls, 1, "other cab keeps native motor state changes")
    equal(v.nativeStartMotorCalls, 0, "host does not start on behalf of the remote driver")
    equal(v.spec_AdvancedDamageSystem.ignitionLockStartTriggered, false, "no local lock trigger")
    equal(v.spec_AdvancedDamageSystem.startButtonHeld, false, "no local hold")
    equal(#sentEvents, 0, "no key events from the wrong cab")
end

-- 9. Leaving vehicle, losing focus, AI active, lock becoming unavailable reset held state
do
    -- 9a. onLeaveVehicle
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    local v = makeVehicle()
    stepFrame(v, 16, true)
    equal(v.spec_AdvancedDamageSystem.ignitionLockStartHeld, true, "lock held before leaving vehicle")
    sentEvents = {}
    AdvancedDamageSystem.onLeaveVehicle(v, true)
    equal(v.spec_AdvancedDamageSystem.startButtonHeld, false, "onLeaveVehicle clears startButtonHeld")
    equal(v.spec_AdvancedDamageSystem.ignitionLockStartHeld, false, "onLeaveVehicle clears ignitionLockStartHeld")
    equal(v.spec_AdvancedDamageSystem.ignitionLockStartTriggered, false, "onLeaveVehicle clears ignitionLockStartTriggered")
    equal(v.spec_AdvancedDamageSystem.starterAttemptInProgress, false, "onLeaveVehicle resets starterAttemptInProgress")
    equal(#sentEvents, 0, "leave clears the input without a late release from the former driver")

    -- 9b. Losing input focus
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    v = makeVehicle()
    ADS_VehiclePerformance.syncIgnitionLockInput(v, true)
    equal(v.spec_AdvancedDamageSystem.ignitionLockStartHeld, true, "held when focused")
    ADS_VehiclePerformance.syncIgnitionLockInput(v, false)
    equal(v.spec_AdvancedDamageSystem.startButtonHeld, false, "losing focus clears startButtonHeld")
    equal(v.spec_AdvancedDamageSystem.ignitionLockStartHeld, false, "losing focus clears ignitionLockStartHeld")

    -- 9c. AI becoming active
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    v = makeVehicle()
    ADS_VehiclePerformance.syncIgnitionLockInput(v, true)
    v.aiActive = true
    ADS_VehiclePerformance.syncIgnitionLockInput(v, true)
    equal(v.spec_AdvancedDamageSystem.startButtonHeld, false, "AI active clears startButtonHeld")
    equal(v.spec_AdvancedDamageSystem.ignitionLockStartHeld, false, "AI active clears ignitionLockStartHeld")

    -- 9d. Lock becoming unavailable
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    v = makeVehicle()
    ADS_VehiclePerformance.syncIgnitionLockInput(v, true)
    g_ignitionLockManager._available = false
    ADS_VehiclePerformance.syncIgnitionLockInput(v, true)
    equal(v.spec_AdvancedDamageSystem.startButtonHeld, false, "lock unavailable clears startButtonHeld")
    equal(v.spec_AdvancedDamageSystem.ignitionLockStartHeld, false, "lock unavailable clears ignitionLockStartHeld")
end

-- 10. Multiplayer & dedicated-server safety
do
    -- 10a. Client-only server-to-client sync (noEventSend == true) is allowed even while key is in START.
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    local clientV = makeVehicle({ isServer = false, isClient = true })
    clientV.motorState = MotorState.IGNITION
    clientV:setMotorState(MotorState.STARTING, true)
    equal(clientV.motorState, MotorState.STARTING, "server-to-client STARTING sync allowed while key in START")

    -- 10b. Client-only ENGINE_HARD_START_MODIFIER sends StartButtonEvent BEFORE EffectSyncEvent CRANKING.
    resetGlobals()
    g_ignitionLockManager = makeIgnitionLock(true, IgnitionLockState.START)
    clientV = makeVehicle({ isServer = false, isClient = true })
    clientV.motorState = MotorState.IGNITION
    clientV.effects.ENGINE_HARD_START_MODIFIER = {
        value = 6,
        extraData = { status = "IDLE", timer = 0 }
    }
    runMotorizedIgnitionTick(clientV, 16)
    equal(clientV.motorState, MotorState.IGNITION, "client-only hard start does not bypass to STARTING")
    check(#sentEvents >= 2, "client-only hard start sends StartButtonEvent and EffectSyncEvent")
    equal(sentEvents[1].kind, "startButton", "StartButtonEvent sent before EffectSyncEvent")
    equal(sentEvents[1].isHeld, true, "StartButtonEvent marks isHeld = true")
    equal(sentEvents[2].kind, "effectSync", "EffectSyncEvent sent second")
    equal(sentEvents[2].status, "CRANKING", "EffectSyncEvent sends CRANKING")
    local handler = ADS_VehiclePerformance.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler
    local clientHard = clientV.effects.ENGINE_HARD_START_MODIFIER
    handler.apply(clientV, clientHard, handler)
    rolls = {0.5}
    runAdsTick(clientV, 10000)
    equal(#rolls, 1, "remote client never samples the duration")
    equal(clientHard.extraData.status, "CRANKING", "remote client waits for server completion")

    -- Cold-only marker: wait for authoritative heat instead of playing an
    -- optimistic crank. The native start can beat the marker removal packet.
    resetGlobals()
    local remoteCold = makeVehicle({isServer = false})
    remoteCold.motorState = MotorState.IGNITION
    local marker = {value = 0, extraData = {status = "IDLE", timer = 0}}
    remoteCold.effects.ENGINE_HARD_START_MODIFIER = marker
    handler.apply(remoteCold, marker, handler)
    stepFrame(remoteCold, 16, false)
    equal(sentEvents[2].status, "ATTEMPT", "ask server before activating cold-only crank")
    equal(marker.extraData.status, "IDLE", "waiting does not play a crank")
    Utils = {overwrittenFunction = function(original, wrapper)
        return function(event, ...) return wrapper(event, original, ...) end
    end}
    MotorSetTurnedOnEvent = {run = function(event) event.vehicle:startMotor(true) end}
    ADS_VehiclePerformance.installMotorStartEventHook()
    MotorSetTurnedOnEvent.run({vehicle = remoteCold, turnedOn = true}, {getIsServer = function() return true end})
    equal(remoteCold.nativeStartingCalls, 1, "honor native start ahead of effect replication")
    equal(remoteCold.crankingLoops, nil, "remote driver hears no hard crank")
    equal(remoteCold.catchSamples, nil, "remote driver hears no catch")

    -- 10c. Dedicated server (isClient = false, g_ignitionLockManager = nil, IgnitionLockState = nil)
    resetGlobals()
    local savedLockState = IgnitionLockState
    local savedClient = g_client
    g_client = nil
    g_ignitionLockManager = nil
    IgnitionLockState = nil
    local serverV = makeVehicle({ isServer = true, isClient = false })
    equal(ADS_VehiclePerformance.syncIgnitionLockInput(serverV, true), false, "dedicated server sync is safe no-op")
    serverV:startMotor(false)
    equal(serverV.motorState, MotorState.STARTING, "dedicated server startMotor works with nil IgnitionLockState")
    local remote = makeVehicle({isServer = true, isClient = false})
    remote.spec_AdvancedDamageSystem.startButtonHeld = true
    local hard = {value = 2, extraData = {status = "CRANKING", timer = 0}}
    remote.effects.ENGINE_HARD_START_MODIFIER = hard
    handler.apply(remote, hard, handler)
    rolls = {0.5, 0.1}
    runAdsTick(remote, 1200)
    runAdsTick(remote, 800)
    equal(#rolls, 1, "dedicated server samples once for client request")
    equal(hard.extraData.status, "PASSED", "dedicated server finishes the timed crank")
    equal(sentEvents[#sentEvents].status, "PASSED", "server publishes completion")
    IgnitionLockState = savedLockState
    g_client = savedClient

    -- 10d. Error inside native startMotor restores allowNativeMotorStartingDepth to 0
    resetGlobals()
    local errV = makeVehicle()
    errV.throwInNativeStart = true
    local ok = pcall(function() errV:startMotor(false) end)
    equal(ok, false, "native startMotor error still propagates")
    equal(errV.spec_AdvancedDamageSystem.allowNativeMotorStartingDepth, 0,
        "allowNativeMotorStartingDepth restored to 0 on error")
end

print(string.format("ADS_IgnitionLockStarterTest: %d checks passed", checks))
