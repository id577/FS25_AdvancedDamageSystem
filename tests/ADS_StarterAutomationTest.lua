-- Automation start requests must not wear the starter by repetition.
-- AutoDrive has no AIJob and calls startMotor() every frame until the motor
-- is ON; Motorized:onAIJobStarted calls it on a running motor. Only a real
-- engagement from OFF may record a starter attempt.
-- Run: python tests/run_tests.py ADS_StarterAutomationTest.lua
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
MotorState = {OFF = 0, STARTING = 3, ON = 4}
dofile("scripts/ADS_Config.lua")
AdvancedDamageSystem = {}
g_currentMission = {time = 0, missionInfo = {automaticMotorStartEnabled = false}}
local attempts, syncs = 0, 0
ADS_Factors = {recordEvent = function(_, id) if id == "starterAttempt" then attempts = attempts + 1 end end}
ADS_EffectSyncEvent = {send = function() syncs = syncs + 1 end}
ADS_VehiclePerformance = {
    EffectRegistry = {ENGINE_HARD_START_MODIFIER = {}},
    STARTER_ENGAGEMENT_FAILURE_CLICK_SHARE = 0.4,
    STARTER_ENGAGEMENT_FAILURE_FREE_SPIN_SHARE = 0.3,
    resolveEffect = function(vehicle, id) return vehicle.resolved[id] end,
    getEffectRuntime = function(vehicle, id)
        return vehicle.effects[id] ~= nil and vehicle.effects[id].extraData or nil
    end
}

-- Production code from the starter attempt limiter through startMotor.
local text = source("scripts/core/ADS_VehiclePerformance.lua")
local start = assert(text:find("do\nlocal function getStarterAttemptTimeMs()", 1, true))
local finish = assert(text:find("--               GEAR_SHIFT_FAILURE_CHANCE", start, true))
assert(loadstring("local M = ADS_VehiclePerformance\n"
    .. "local getEffectState, playBreakdownSound, syncStarterCrankingSample = ...\n"
    .. text:sub(start, finish - 1), "ADS starter"))(
    function(vehicle, id) return vehicle.effects[id] end,
    function(vehicle) vehicle.sounds = vehicle.sounds + 1 end,
    function() end)
local startMotor = ADS_VehiclePerformance.startMotor

local rolls
math.random = function()
    if rolls == nil or #rolls == 0 then return 0.99 end
    return table.remove(rolls, 1)
end

local function nativeStart(vehicle)
    vehicle.nativeCalls = vehicle.nativeCalls + 1
    if vehicle.motorState == MotorState.OFF then
        vehicle.motorState = MotorState.STARTING
        vehicle.startingTimer = 2000
        vehicle.nativeStarts = vehicle.nativeStarts + 1
    end
end

local function makeVehicle(mode, effect)
    local vehicle = {
        isServer = true, motorState = MotorState.OFF, startingTimer = 0,
        nativeCalls = 0, nativeStarts = 0, sounds = 0, crankingFrames = 0,
        effects = {}, resolved = {},
        spec_AdvancedDamageSystem = {startButtonHeld = false, startButtonDown = false},
        getMotorState = function(self) return self.motorState end,
        getIsMotorStarted = function(self) return self.motorState == MotorState.ON end,
        getIsADSExcluded = function() return false end,
        getIsAIActive = function() return mode == "native" or mode == "courseplay" end,
        getIsCpActive = function() return mode == "courseplay" end
    }
    if mode == "autodrive" then
        vehicle.ad = {stateModule = {isActive = function() return true end}}
    end
    if effect == "hardStart" then
        vehicle.effects.ENGINE_HARD_START_MODIFIER = {value = 6, extraData = {status = "IDLE", timer = 0}}
    elseif effect == "engineFailure" then
        vehicle.effects.ENGINE_FAILURE = {value = 1, extraData = {status = "IDLE", starter = true}}
    elseif effect == "engagement" then
        vehicle.resolved.STARTER_ENGAGEMENT_FAILURE_EFFECT = {value = 0.5}
    elseif effect == "fullFailure" then
        vehicle.resolved.STARTER_FULL_FAILURE_EFFECT = {value = true}
        vehicle.resolved.STARTER_ENGAGEMENT_FAILURE_EFFECT = {value = 0.6}
        vehicle.effects.ENGINE_HARD_START_MODIFIER = {value = 15, extraData = {status = "IDLE", timer = 0}}
    end
    return vehicle
end

-- One frame of the game: native STARTING -> ON, the hard-start handler's
-- release check, then the automation's own start request.
local function frame(vehicle, mode, dt)
    g_currentMission.time = g_currentMission.time + dt
    if vehicle.motorState == MotorState.STARTING then
        vehicle.startingTimer = vehicle.startingTimer - dt
        if vehicle.startingTimer <= 0 then vehicle.motorState = MotorState.ON end
    end
    local hardStart = vehicle.effects.ENGINE_HARD_START_MODIFIER
    if hardStart ~= nil and hardStart.extraData.status == "CRANKING" then
        vehicle.crankingFrames = vehicle.crankingFrames + 1
        if not vehicle.spec_AdvancedDamageSystem.startButtonHeld then
            hardStart.extraData.status = "IDLE"
        end
    end
    if mode == "autodrive" then
        -- DrivePathModule: not getIsMotorStarted() -> startMotor(), every frame.
        if vehicle.motorState ~= MotorState.ON then startMotor(vehicle, nativeStart) end
    else
        -- Courseplay MotorController and vanilla automatic start: while OFF.
        if vehicle.motorState == MotorState.OFF then startMotor(vehicle, nativeStart) end
    end
end

local function run(mode, effect, autoStart, seconds)
    attempts, syncs = 0, 0
    g_currentMission.time = 0
    g_currentMission.missionInfo.automaticMotorStartEnabled = autoStart
    local vehicle = makeVehicle(mode, effect)
    for _ = 1, math.floor((seconds or 60) * 1000 / 16) do frame(vehicle, mode, 16) end
    return vehicle
end

for _, mode in ipairs({"native", "courseplay", "autodrive"}) do
    for _, autoStart in ipairs({false, true}) do
        local label = mode .. (autoStart and " auto-start" or " manual-start")

        local vehicle = run(mode, nil, autoStart)
        equal(vehicle.motorState, MotorState.ON, label .. ": healthy motor starts")
        equal(vehicle.nativeStarts, 1, label .. ": one native start")
        equal(attempts, 1, label .. ": one starter attempt through STARTING")

        vehicle = run(mode, "hardStart", autoStart)
        equal(vehicle.motorState, MotorState.ON, label .. ": automation starts a hard-start motor")
        equal(attempts, 1, label .. ": hard start costs one attempt, not one per second")
        equal(vehicle.crankingFrames, 0, label .. ": automation never enters the key-held crank")

        vehicle = run(mode, "engineFailure", autoStart)
        equal(vehicle.motorState, MotorState.OFF, label .. ": failed engine stays off")
        equal(attempts, 0, label .. ": failed engine is not cranked by automation")
        equal(vehicle.effects.ENGINE_FAILURE.extraData.status, "IDLE", label .. ": no automation crank")
        equal(syncs, 0, label .. ": no per-frame effect sync")

        rolls = {0.1, 0.9, 0.2, 0.9, 0.8} -- would fail twice for a player
        vehicle = run(mode, "engagement", autoStart)
        equal(vehicle.motorState, MotorState.ON, label .. ": slipping starter does not stop automation")
        equal(attempts, 1, label .. ": slipping starter costs automation one attempt")
        equal(vehicle.sounds, 0, label .. ": no failed-engagement sound for automation")
        equal(#rolls, 5, label .. ": automation does not roll engagement")

        vehicle = run(mode, "fullFailure", autoStart)
        equal(vehicle.motorState, MotorState.ON, label .. ": dead starter does not stop automation")
        equal(attempts, 1, label .. ": dead starter costs automation one attempt")
        equal(vehicle.sounds, 0, label .. ": no solenoid click for automation")
    end
end

-- Motorized:onAIJobStarted on a running motor: native no-op, no starter use.
for _, mode in ipairs({"native", "courseplay", "autodrive"}) do
    for _, effect in ipairs({"none", "engagement"}) do
        attempts = 0
        rolls = {0.1, 0.9}
        local vehicle = makeVehicle(mode, effect)
        for _, state in ipairs({MotorState.ON, MotorState.STARTING}) do
            vehicle.motorState = state
            startMotor(vehicle, nativeStart, true)
            equal(vehicle.motorState, state, mode .. ": running motor keeps its state")
        end
        equal(vehicle.nativeCalls, 2, mode .. ": native startMotor still receives the call")
        equal(attempts, 0, mode .. " " .. effect .. ": running motor records no starter attempt")
        equal(vehicle.sounds, 0, mode .. " " .. effect .. ": no grind on a running motor")
    end
end

-- Player behaviour is unchanged.
g_currentMission.time = 10000
g_currentMission.missionInfo.automaticMotorStartEnabled = false
attempts = 0
local vehicle = makeVehicle("player", "hardStart")
vehicle.spec_AdvancedDamageSystem.startButtonDown = true
vehicle.spec_AdvancedDamageSystem.startButtonHeld = true
startMotor(vehicle, nativeStart)
equal(attempts, 1, "key press records one attempt")
equal(vehicle.effects.ENGINE_HARD_START_MODIFIER.extraData.status, "CRANKING", "key press cranks hard start")
equal(vehicle.nativeStarts, 0, "hard start waits for the crank")
vehicle.spec_AdvancedDamageSystem.startButtonDown = false
startMotor(vehicle, nativeStart)
equal(attempts, 1, "held key does not repeat the attempt")

-- An AutoDrive vehicle the player starts by key keeps the manual hard start.
attempts = 0
g_currentMission.time = 20000
vehicle = makeVehicle("autodrive", "hardStart")
vehicle.spec_AdvancedDamageSystem.startButtonDown = true
vehicle.spec_AdvancedDamageSystem.startButtonHeld = true
startMotor(vehicle, nativeStart)
equal(vehicle.effects.ENGINE_HARD_START_MODIFIER.extraData.status, "CRANKING", "manual key wins over automation")
equal(attempts, 1, "manual key on an AutoDrive vehicle records one attempt")

-- The player keeps every starter fault: a slipping starter rolls and can fail.
attempts = 0
g_currentMission.time = 30000
g_currentMission.missionInfo.automaticMotorStartEnabled = false
rolls = {0.1, 0.9}
vehicle = makeVehicle("player", "engagement")
vehicle.spec_AdvancedDamageSystem.startButtonDown = true
vehicle.spec_AdvancedDamageSystem.startButtonHeld = true
startMotor(vehicle, nativeStart)
equal(attempts, 1, "player slipping starter records the attempt")
equal(vehicle.sounds, 1, "player hears the failed engagement")
equal(vehicle.nativeStarts, 0, "player failed engagement does not start")

-- A dead starter only clicks for the player and never starts the motor.
attempts = 0
g_currentMission.time = 40000
vehicle = makeVehicle("player", "fullFailure")
vehicle.spec_AdvancedDamageSystem.startButtonDown = true
vehicle.spec_AdvancedDamageSystem.startButtonHeld = true
startMotor(vehicle, nativeStart)
equal(vehicle.sounds, 1, "player dead starter clicks")
equal(vehicle.nativeStarts, 0, "player dead starter does not start")
equal(attempts, 0, "dead starter click is not an engagement")

-- Vanilla automatic start for a player in the cab is still refused by a hard start.
attempts = 0
g_currentMission.missionInfo.automaticMotorStartEnabled = true
vehicle = makeVehicle("player", "hardStart")
for _ = 1, 100 do startMotor(vehicle, nativeStart, true) end
equal(attempts, 0, "blocked player auto-start does not wear starter")
equal(vehicle.nativeStarts, 0, "blocked player auto-start does not start")

print(string.format("ADS_StarterAutomationTest: %d checks passed", checks))
