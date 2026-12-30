-- Exercises the production scheduler, passive dispatch and main fleet traversal.
-- No game launch is needed: dofile("tests/ADS_InactiveSimulationTest.lua").
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, tolerance, message)
    assertions = assertions + 1
    assert(math.abs(actual - expected) <= tolerance, message .. ": " .. tostring(actual))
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
ADS_Config = {MAIN = ADS_Config.MAIN, VEHICLE_STATE = ADS_Config.VEHICLE_STATE}
g_currentMission = {time = 0, getIsServer = function() return true end,
    getIsClient = function() return false end}
AdvancedDamageSystem = {}
dofile("scripts/core/ADS_VehicleState.lua")
local text = source("scripts/core/ADS_Specialization.lua")
local start = assert(text:find("local function getSimulationTime()", 1, true))
local finish = assert(text:find("--                      CONSOLE COMMANDS", start, true))
assert(loadstring(text:sub(start, finish - 1), "ADS simulation coordinator"))()

local marks = {markDirty = function() end, flushParked = function(vehicle)
    vehicle.thermalFlushes = (vehicle.thermalFlushes or 0) + 1
end}
ADS_VehicleState.markDirty = marks.markDirty
ADS_VehicleState.updateOperatingTime = function(vehicle, dt)
    if vehicle.motorState == MotorState.ON then vehicle.hours = vehicle.hours + dt end
end
ADS_Thermal, ADS_Electrical, ADS_Components, ADS_VehiclePerformance, ADS_Maintenance = marks, marks, marks, marks, marks
ADS_Consumables = {markDirty = marks.markDirty, updateMaintenanceCondition = function(vehicle, dt)
    vehicle.exposure = vehicle.exposure + dt
    return {}
end}
ADS_Warranty = {getRecord = function() return {initialized = true} end, refresh = function() end}
ADS_Leasing = {refreshService = function() end}
ADS_AIWorker = {updateShift = function() end}
ADS_ParkedLeaks = {
    updateServer = function(vehicle) vehicle.leakChecks = (vehicle.leakChecks or 0) + 1 end,
    registerSavegameSchema = function() end,
    saveState = function() end,
    loadState = function() end
}

local function makeVehicle(id)
    local vehicle = {uniqueId = id, isServer = true, motorState = MotorState.OFF,
        speed = 0, hours = 0, exposure = 0, serviceTime = 0, workingTime = 0,
        totalTime = 0, calls = {}, spec_AdvancedDamageSystem = {isUnderRoof = true, metaUpdateTimer = 0}}
    vehicle.getIsADSExcluded = function(self) return self.excluded == true end
    vehicle.getMotorState = function(self) return self.motorState end
    vehicle.getLastSpeed = function(self) return self.speed end
    vehicle.getIsMotorStarted = function(self) return self.motorState == MotorState.ON end
    vehicle.getIsControlled = function(self) return self.controlled == true end
    vehicle.getIsAIActive = function(self) return self.ai == true end
    vehicle.getIsTurnedOn = function(self) return self.turnedOn == true end
    vehicle.getLightsTypesMask = function(self) return self.lights or 0 end
    vehicle.isUnderService = function(self) return self.service == true end
    vehicle.isUnderRoof = function(self) return self.spec_AdvancedDamageSystem.isUnderRoof end
    vehicle.updateThermalSystems = function(self, dt, inactive) self.thermalInactive = inactive end
    vehicle.updateBatterySystems = function(self, dt, inactive) self.batteryInactive = inactive end
    vehicle.processService = function(self, dt) self.serviceTime = self.serviceTime + dt end
    vehicle.updateConsumableSystems = function(self, dt) self.workingTime = self.workingTime + dt end
    vehicle.updateLubricationPoints = function(self, dt, options)
        equal(options.inactive, true, "grease keeps its passive ageing context")
    end
    vehicle.updateBreakdownSystems = function() end
    vehicle.updateFactors = function(self, dt, inactive) self.factorInactive = inactive end
    vehicle.updateComponents = function(self, dt, options)
        equal(self.thermalInactive, self.batteryInactive, "thermal/battery context agrees")
        equal(self.factorInactive, self.batteryInactive, "factors use the same context")
        if options ~= nil then equal(options.isUnderRoof, true, "old roof snapshot preserved") end
        self.totalTime = self.totalTime + dt
    end
    vehicle.adsUpdate = function(self, dt, options)
        self.calls[#self.calls + 1] = {dt = dt, inactive = options ~= nil and options.inactive == true,
            time = g_currentMission.time, parkedMonths = options ~= nil and options.parkedMonths or nil,
            weather = options ~= nil and options.weather or nil}
        AdvancedDamageSystem.adsUpdate(self, dt, options)
    end
    return vehicle
end
local function tick(vehicle, dt)
    g_currentMission.time = g_currentMission.time + dt
    AdvancedDamageSystem.updateScheduledSimulation(vehicle, 250)
end
local function park(vehicle)
    AdvancedDamageSystem.updateScheduledSimulation(vehicle, 250)
    for _ = 1, 119 do tick(vehicle, 250) end
    equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "not slow before 30 seconds")
    tick(vehicle, 250)
    equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "slow at 30 seconds")
    -- Select a deterministic deadline for transition tests, independently of random spreading.
    vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.nextInactiveTime = g_currentMission.time + 2000
end
local vehicle = makeVehicle(1)
park(vehicle)
equal(AdvancedDamageSystem.getSimulationUpdateMode(vehicle), "inactive", "debug reports actual slow mode")
local before = #vehicle.calls
local leakChecks = vehicle.leakChecks
for _ = 1, 7 do tick(vehicle, 250) end
equal(#vehicle.calls, before, "parked simulation waits while samples continue")
tick(vehicle, 250)
equal(#vehicle.calls, before + 1, "one passive step per slow interval")
equal(vehicle.calls[#vehicle.calls].dt, 2000, "all parked time passed to formulas")
equal(vehicle.leakChecks, leakChecks + 1, "external leaks use the parked simulation step")
equal(vehicle.hours, 0, "parking never advances operating time")

-- A normal hook settles all time up to the action, including a partial sample.
for _ = 1, 4 do tick(vehicle, 250) end
g_currentMission.time = g_currentMission.time + 125
before = #vehicle.calls
AdvancedDamageSystem.flushInactiveSimulation(vehicle)
equal(#vehicle.calls, before + 1, "pre-action flush runs once")
equal(vehicle.calls[#vehicle.calls].dt, 1125, "pre-action flush includes fractional interval")
equal(vehicle.calls[#vehicle.calls].inactive, true, "pre-action time stays passive")
AdvancedDamageSystem.flushInactiveSimulation(vehicle)
equal(#vehicle.calls, before + 1, "repeated/nested action cannot repeat elapsed time")
equal(vehicle.thermalFlushes, 2, "both slow and fast action boundaries settle the thermal clock")
vehicle.motorState = MotorState.ON
tick(vehicle, 125)
equal(vehicle.hours, 125, "only post-action time becomes running time")
equal(AdvancedDamageSystem.getSimulationUpdateMode(vehicle), "active", "wake immediately resets mode")

-- Unhooked movement/start: previously sampled time must not become active.
vehicle = makeVehicle(2)
park(vehicle)
for _ = 1, 4 do tick(vehicle, 250) end
vehicle.motorState = MotorState.ON
vehicle.spec_AdvancedDamageSystem.isUnderRoof = false
tick(vehicle, 250)
equal(vehicle.calls[#vehicle.calls - 1].dt, 1000, "unhooked wake preserves known parked time")
equal(vehicle.calls[#vehicle.calls - 1].inactive, true, "unhooked wake first dispatches passive context")
equal(vehicle.hours, 250, "unhooked wake limits active time to the latest sample")

-- Save flush preserves the mode; settings changes preserve elapsed time.
vehicle = makeVehicle(3)
park(vehicle)
tick(vehicle, 250)
AdvancedDamageSystem.flushInactiveSimulation(vehicle, true)
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "save does not wake vehicle")
do
    local flushes = vehicle.thermalFlushes
    vehicle.spec_AdvancedDamageSystem.pendingRoomLoad = {}
    AdvancedDamageSystem.flushInactiveSimulation(vehicle, true)
    equal(vehicle.thermalFlushes, flushes, "saving during the initial room scan preserves the thermal interval")
    vehicle.spec_AdvancedDamageSystem.pendingRoomLoad = nil
end
ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = 500
tick(vehicle, 250)
tick(vehicle, 250)
equal(vehicle.calls[#vehicle.calls].dt, 500, "runtime interval change preserves pending time")
ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = 250
equal(AdvancedDamageSystem.getSimulationUpdateMode(vehicle), "active", "debug stops reporting a disabled slow mode immediately")
tick(vehicle, 250)
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "equal intervals disable slowing")
equal(AdvancedDamageSystem.getSimulationUpdateMode(vehicle), "active", "disabled slowing never displays waiting zero")
ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = 2000

-- Activity checks use native signals and include the root vehicle.
for _, field in ipairs({"ai", "turnedOn", "service"}) do
    vehicle = makeVehicle(4)
    vehicle[field] = true
    equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, field .. " stays fast")
end
for _, field in ipairs({"startButtonHeld", "isCranking", "glowPlugActive", "isCrawlerMoving", "isPtoActive",
    "isImplementOperating", "externalPowerConnection", "externalLoadA"}) do
    vehicle = makeVehicle(4)
    vehicle.spec_AdvancedDamageSystem[field] = true
    equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, field .. " stays fast")
end
vehicle = makeVehicle(4)
vehicle.spec_AdvancedDamageSystem.factorRuntime = {pendingEvents = {starterAttempt = 1}}
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "pending event forces active consumption")
vehicle.spec_AdvancedDamageSystem.factorRuntime = {pendingEventImpacts = {starterAttempt = 0.1}}
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "an impact alone still wakes the vehicle")
vehicle.spec_AdvancedDamageSystem.factorRuntime = {}
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), true, "uninitialized event lists are empty")
vehicle = makeVehicle(4)
vehicle.motorState = MotorState.STARTING
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "native starter state wakes without cache")
vehicle = makeVehicle(4)
vehicle.spec_lights = {beaconLightsActive = true}
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "beacon alone keeps parked electrical loads active")
vehicle.spec_lights.beaconLightsActive = false
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), true, "beacon off allows passive parking")
vehicle.spec_honk = {isPlaying = true}
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "horn wakes parked vehicle")
vehicle.spec_honk = nil
vehicle.lights = 1
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "lights stay fast")
vehicle = makeVehicle(4)
vehicle.speed = 0.51
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "movement stays fast")
vehicle = makeVehicle(4)
local root = makeVehicle(5)
root.motorState = MotorState.ON
vehicle.getRootVehicle = function() return root end
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "root activity stays fast")
root.motorState = MotorState.OFF
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), true, "both parts of the parked rig are idle")
vehicle.lights = 1
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "idle root does not hide local activity")
vehicle.lights = 0
vehicle.getMotorState = nil
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "unknown engine state stays fast")
vehicle = makeVehicle(4)
vehicle.speed = 0 / 0
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "invalid native speed stays fast")
vehicle = makeVehicle(4)
vehicle.isServer = false
equal(AdvancedDamageSystem.getSimulationUpdateMode(vehicle), "server", "remote debug never invents server state")

-- Repeated Tab visits do not reset a waiting timer or wake a sleeping cab.
vehicle = makeVehicle(9)
AdvancedDamageSystem.updateScheduledSimulation(vehicle, 250)
local idleSince = vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince
for _ = 1, 5 do
    vehicle.controlled = true
    tick(vehicle, 250)
    vehicle.controlled = false
    tick(vehicle, 250)
end
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince, idleSince,
    "Tab leaves original idle countdown intact")
while g_currentMission.time - idleSince < 30000 do tick(vehicle, 250) end
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "Tab does not postpone slow mode")
vehicle.controlled = true
for _ = 1, 12 do tick(vehicle, 250) end
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "sitting in stopped cab stays slow")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince, idleSince, "occupied cab preserves idle history")
local attached = makeVehicle(10)
attached.getRootVehicle = function() return vehicle end
equal(ADS_VehicleState.getIsSimulationInactive(attached), true, "root occupancy alone does not wake linked vehicle")
vehicle.motorState = MotorState.ON
tick(vehicle, 250)
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "actual engine start wakes occupied cab")
equal(ADS_VehicleState.getIsSimulationInactive(attached), false, "working root still wakes linked vehicle")

-- Replay the actual speed spikes from the Tab-only session (2026-10-11).
-- They used to wake stopped vehicles both when entering and when leaving.
local tabSpeedSpikes = {0.056260709702194815, 0.14494519368779582, 0.0933754891642926,
    0.02705158946946391, 0.07430955716819418, 0.03105309174129167, 0.10028378467051868,
    0.08492592207660449, 0.1335427384675879, 0.03451729749335567, 0.11672920428645098,
    0.03585336610021126}
vehicle = makeVehicle(19)
AdvancedDamageSystem.updateScheduledSimulation(vehicle, 250)
local tabIdleSince = vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince
local function replayTabSpikes()
    for index, speed in ipairs(tabSpeedSpikes) do
        vehicle.controlled = index % 2 == 0
        vehicle.speed = index % 2 == 0 and speed or -speed
        tick(vehicle, 250)
        vehicle.speed = 0.0004
        tick(vehicle, 250)
        equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince, tabIdleSince,
            "recorded enter/leave speed spike preserves idle history")
    end
end
replayTabSpikes()
while g_currentMission.time - tabIdleSince < 30000 do tick(vehicle, 250) end
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true,
    "recorded Tab spikes do not delay initial slow mode")
local tabTotalBefore = vehicle.totalTime
local tabTimeBefore = g_currentMission.time
replayTabSpikes()
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true,
    "recorded Tab spikes do not wake parked simulation")
AdvancedDamageSystem.flushInactiveSimulation(vehicle, true)
equal(vehicle.totalTime - tabTotalBefore, g_currentMission.time - tabTimeBefore,
    "ignored physics spikes do not lose simulation time")
for _, speed in ipairs({0.5, -0.5}) do
    vehicle.speed = speed
    equal(ADS_VehicleState.getIsSimulationInactive(vehicle), true, "deadzone boundary stays parked")
end
for _, speed in ipairs({0.501, -0.501}) do
    vehicle.speed = speed
    equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "actual motion wakes in either direction")
end
vehicle.speed = 0.006441268762680932
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), true, "excavator resting speed stays parked")
attached = makeVehicle(20)
attached.getRootVehicle = function() return vehicle end
equal(ADS_VehicleState.getIsSimulationInactive(attached), true, "root physics spikes are ignored too")
vehicle.speed = 0.501
equal(ADS_VehicleState.getIsSimulationInactive(attached), false, "moving root still wakes linked vehicle")
vehicle.speed = 0
vehicle.motorState = MotorState.STARTING
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "starter wakes even at zero speed")

-- Exercise the actual crawler sampler, including its reference-node fallback.
text = source("scripts/core/ADS_VehicleState.lua")
start = assert(text:find("local function updateCrawlerMotion", 1, true))
finish = assert(text:find("function M.updateVehicleStateSnapshot", start, true))
local sampleCrawlers = assert(loadstring(text:sub(start, finish - 1) .. "\nreturn updateCrawlerMotion"))()
vehicle = makeVehicle(21)
local crawlerWheel = {radius = 0.5, netInfo = {xDriveSpeed = 0.08}}
vehicle.spec_crawlers = {crawlers = {{wheels = {{wheel = {physics = crawlerWheel}}}}}}
sampleCrawlers(vehicle)
equal(vehicle.spec_AdvancedDamageSystem.isCrawlerMoving, true, "fine belt motion still available to wear")
near(vehicle.spec_AdvancedDamageSystem.crawlerMotionSpeed, 0.04, 1e-12, "wheel angular speed converted to belt m/s")
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), true, "Tab-sized belt speed does not wake stopped crawler")
park(vehicle)
local crawlerIdleSince = vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince
crawlerWheel.netInfo.xDriveSpeed = -0.08
vehicle.controlled = true
sampleCrawlers(vehicle)
tick(vehicle, 250)
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince, crawlerIdleSince, "belt jitter preserves idle age")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "belt jitter does not reset parked mode")
crawlerWheel.netInfo.xDriveSpeed = 0.3
sampleCrawlers(vehicle)
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "belt speed above 0.5 km/h still wakes crawler")
local savedTranslation, savedDirection = getWorldTranslation, worldDirectionToLocal
getWorldTranslation = function(node) return node[1], node[2], node[3] end
worldDirectionToLocal = function(_, x, y, z) return x, y, z end
local reference = {0, 0, 0}
vehicle = makeVehicle(22)
vehicle.spec_crawlers = {crawlers = {{speedReferenceNode = reference}}}
sampleCrawlers(vehicle)
g_currentMission.time = g_currentMission.time + 200
reference[3] = 0.008
sampleCrawlers(vehicle)
equal(vehicle.spec_AdvancedDamageSystem.isCrawlerMoving, true, "reference motion retains fine wear sensitivity")
near(vehicle.spec_AdvancedDamageSystem.crawlerMotionSpeed, 0.04, 1e-12, "reference speed uses sample duration")
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), true, "reference-node jitter stays below wake deadzone")
g_currentMission.time = g_currentMission.time + 200
reference[3] = 0.038
sampleCrawlers(vehicle)
equal(ADS_VehicleState.getIsSimulationInactive(vehicle), false, "reference speed above wake deadzone activates crawler")
getWorldTranslation, worldDirectionToLocal = savedTranslation, savedDirection

-- Execute the actual schema/save/load callbacks with unrelated subsystems stubbed.
-- Mode is the sole persisted scheduler value; timestamps never survive a load.
local moduleNames = {"ADS_VehicleState", "ADS_VehiclePerformance", "ADS_Thermal", "ADS_Electrical",
    "ADS_Consumables", "ADS_Components", "ADS_Factors", "ADS_Maintenance", "ADS_AIWorker",
    "ADS_VehicleProfile", "ADS_UsedVehicles", "ADS_VehicleToolBox", "ADS_Utils"}
local savedModules = {}
local function noop() end
for _, name in ipairs(moduleNames) do
    savedModules[name] = _G[name]
    _G[name] = setmetatable({}, {__index = function() return noop end})
end
ADS_VehicleState.getIsSimulationInactive = savedModules.ADS_VehicleState.getIsSimulationInactive
ADS_VehicleState.updateOperatingTime = savedModules.ADS_VehicleState.updateOperatingTime
ADS_Utils = {}
text = source("scripts/ADS_Utils.lua")
start = assert(text:find("function ADS_Utils.normalizeBoolValue", 1, true))
finish = assert(text:find("function ADS_Utils.normalizeNumberValue", start, true))
assert(loadstring(text:sub(start, finish - 1)))()
local specText = source("scripts/core/ADS_Specialization.lua")
start = assert(specText:find("function AdvancedDamageSystem:saveToXMLFile", 1, true))
finish = assert(specText:find("function AdvancedDamageSystem:onDelete", start, true))
assert(loadstring("local finishVehicleLoad\nlocal function log_dbg() end\nlocal function initializeDirtyFlags() end\n"
    .. "local function loadSoundSamples() end\n" .. specText:sub(start, finish - 1)))()
start = assert(specText:find("function AdvancedDamageSystem.initSpecialization", 1, true))
finish = assert(specText:find("function AdvancedDamageSystem.registerEventListeners", start, true))
assert(loadstring("local function log_dbg() end\n" .. specText:sub(start, finish - 1)))()
local registrations = {}
local schema = {setXMLSpecializationType = noop,
    register = function(_, valueType, key, description, defaultValue)
        registrations[key] = {valueType = valueType, defaultValue = defaultValue}
    end}
Vehicle = {xmlSchema = schema, xmlSchemaSavegame = schema}
XMLValueType = {BOOL = "bool", FLOAT = "float"}
AdvancedDamageSystem.initSpecialization()
local modeKey = "vehicles.vehicle(?).AdvancedDamageSystem#isSimulationInactive"
equal(registrations[modeKey].valueType, "bool", "scheduler mode registered as boolean")
equal(registrations[modeKey].defaultValue, false, "legacy saves default to fast mode")
AdvancedDamageSystem.getIsExclusionLockedByDefault = function() return false end
AdvancedDamageSystem.getIsElectricVehicle = function() return false end
AdvancedDamageSystem.initializeVehicleCapabilities = noop
AdvancedDamageSystem.refreshVehicleExclusionCapabilities = noop
AdvancedDamageSystem.sanitizeNumber = function(value, defaultValue) return tonumber(value) or defaultValue end
local savedSpecializationConfig = ADS_Config.SPECIALIZATION
ADS_Config.SPECIALIZATION = {UPDATE_DELAY = 100}
local vehicleKey = "vehicles.vehicle(0)"
local adsKey = vehicleKey .. ".AdvancedDamageSystem"
local function xml(values)
    return {setValue = function(_, key, value) values[key] = value end,
        getValue = function(_, key, defaultValue)
            if values[key] == nil then return defaultValue end
            return values[key]
        end}
end
local function loadVehicle(values, server)
    local loaded = makeVehicle(30)
    loaded.isServer = server ~= false
    loaded.getFullName = function() return "Persistence test" end
    loaded.reconcileEffectLifecycle = noop
    loaded.updateConditionLevel = noop
    local savegame = values ~= nil and {xmlFile = xml(values), key = vehicleKey} or nil
    AdvancedDamageSystem.onLoad(loaded, savegame)
    AdvancedDamageSystem.onPostLoad(loaded, savegame)
    return loaded
end
vehicle = makeVehicle(29)
vehicle.getFullName = function() return "Persistence test" end
park(vehicle)
tick(vehicle, 1000)
local beforeSaveTime = vehicle.totalTime
local saved = {}
local serializedTime
ADS_VehicleState.saveState = function(object) serializedTime = object.totalTime end
AdvancedDamageSystem.saveToXMLFile(vehicle, xml(saved), adsKey)
equal(vehicle.totalTime - beforeSaveTime, 1000, "save settles pending passive time")
equal(serializedTime, vehicle.totalTime, "physical state serialized after settlement")
equal(saved[adsKey .. "#isSimulationInactive"], true, "save records parked mode")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "save preserves current mode")
for key in pairs(saved) do
    assert(not key:find("Time", 1, true) and not key:find("Since", 1, true), "scheduler timers are not saved")
end
-- A new mission starts from its own time, never from the old deadline.
local previousMissionTime = g_currentMission.time
g_currentMission.time = 500
local loaded = loadVehicle(saved)
equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule, nil, "load does not restore old timestamps")
equal(AdvancedDamageSystem.getSimulationUpdateMode(loaded), "inactive", "loaded mode visible before first visit")
local immediateSave = {}
AdvancedDamageSystem.saveToXMLFile(loaded, xml(immediateSave), adsKey)
equal(immediateSave[adsKey .. "#isSimulationInactive"], true, "save before first visit preserves loaded mode")
AdvancedDamageSystem.updateScheduledSimulation(loaded, 250)
equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "first visit resumes slow mode")
equal(loaded.calls[1].inactive, true, "first restored step uses passive context")
equal(loaded.calls[1].dt, 250, "time outside the mission is not simulated")
equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.lastUpdateTime, 500, "new mission timestamp used")
equal(loaded.spec_AdvancedDamageSystem.adsUpdateInactiveOnLoad, false, "load hint consumed once")
local deadline = loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.nextInactiveTime
assert(deadline >= 500 and deadline <= 2500, "restored phase lies inside the slow interval")
loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.nextInactiveTime = g_currentMission.time + 2000
before = #loaded.calls
tick(loaded, 250)
equal(#loaded.calls, before, "restored vehicle does not run at active cadence")
loaded.motorState = MotorState.ON
tick(loaded, 250)
equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "restored vehicle still wakes normally")
local activeSave = {}
AdvancedDamageSystem.saveToXMLFile(loaded, xml(activeSave), adsKey)
equal(activeSave[adsKey .. "#isSimulationInactive"], false, "active mode saved explicitly")
for _, values in ipairs({{}, activeSave}) do
    loaded = loadVehicle(values)
    AdvancedDamageSystem.updateScheduledSimulation(loaded, 250)
    equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "legacy/active save starts fast")
    equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince, g_currentMission.time,
        "idle countdown starts anew for a fast parked vehicle")
end
loaded = loadVehicle(nil)
AdvancedDamageSystem.updateScheduledSimulation(loaded, 250)
equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "new vehicle starts fast")
loaded = loadVehicle(saved, false)
equal(loaded.spec_AdvancedDamageSystem.adsUpdateInactiveOnLoad, false, "remote clients do not resume scheduling")
equal(AdvancedDamageSystem.getSimulationUpdateMode(loaded), "server", "remote mode remains unavailable")
for _, field in ipairs({"motorState", "speed", "service", "lights"}) do
    loaded = loadVehicle(saved)
    loaded[field] = field == "motorState" and MotorState.ON or field == "speed" and 1 or field == "lights" and 1 or true
    AdvancedDamageSystem.updateScheduledSimulation(loaded, 250)
    equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, field .. " overrides saved slow mode")
end
loaded = loadVehicle(saved)
ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = ADS_Config.MAIN.UPDATE_DELAY
AdvancedDamageSystem.updateScheduledSimulation(loaded, 250)
equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "disabled slow interval overrides saved mode")
ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = 2000
loaded = loadVehicle(saved)
loaded.excluded = true
local excludedSave = {}
AdvancedDamageSystem.saveToXMLFile(loaded, xml(excludedSave), adsKey)
equal(excludedSave[adsKey .. "#isSimulationInactive"], false, "excluded vehicle does not retain a load hint")
loaded = loadVehicle(saved)
AdvancedDamageSystem.updateScheduledSimulation(loaded, 250)
loaded.motorState = MotorState.ON
local staleModeSave = {}
AdvancedDamageSystem.saveToXMLFile(loaded, xml(staleModeSave), adsKey)
equal(staleModeSave[adsKey .. "#isSimulationInactive"], false,
    "save rejects stale slow mode when activity changed before the next sample")
math.randomseed(519)
local earlyPhase, latePhase = false, false
for index = 1, 40 do
    loaded = loadVehicle(saved)
    loaded.uniqueId = index + 30
    AdvancedDamageSystem.updateScheduledSimulation(loaded, 250)
    equal(loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "fleet member restores its own mode")
    local phase = loaded.spec_AdvancedDamageSystem.adsUpdateSchedule.nextInactiveTime - g_currentMission.time
    earlyPhase = earlyPhase or phase < 500
    latePhase = latePhase or phase > 1500
end
equal(earlyPhase and latePhase, true, "restored fleet spread across the whole slow interval")
for _, name in ipairs(moduleNames) do _G[name] = savedModules[name] end
ADS_Config.SPECIALIZATION = savedSpecializationConfig
g_currentMission.time = previousMissionTime

-- A callback during simulation cannot recursively flush the same interval.
vehicle = makeVehicle(6)
park(vehicle)
vehicle.updateThermalSystems = function(self, dt, inactive)
    self.thermalInactive = inactive
    AdvancedDamageSystem.flushInactiveSimulation(self)
end
tick(vehicle, 1000)
AdvancedDamageSystem.flushInactiveSimulation(vehicle)
equal(vehicle.calls[#vehicle.calls].dt, 1000, "recursive callbacks do not double-account")

-- Errors retain the failing subsystem's traceback and release the flush guard.
vehicle = makeVehicle(23)
park(vehicle)
local function faultingThermalModel() error("thermal diagnostic sentinel") end
vehicle.updateThermalSystems = faultingThermalModel
g_currentMission.time = g_currentMission.time + 1000
local success, failure = pcall(AdvancedDamageSystem.flushInactiveSimulation, vehicle)
equal(success, false, "subsystem failure propagates")
assert(tostring(failure):find("thermal diagnostic sentinel", 1, true), "original error retained")
assert(tostring(failure):find("faultingThermalModel", 1, true)
    or tostring(failure):find("updateThermalSystems", 1, true), "failing subsystem remains in traceback")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.updating, false, "error releases simulation guard")

-- Native motor-state changes and the network start button use real pre-action hooks.
text = source("scripts/core/ADS_VehiclePerformance.lua")
start = assert(text:find("local function setMotorStateWithExhaust", 1, true))
finish = assert(text:find("\n-- ----------------------------------------------------------", start, true))
local motorHook = assert(loadstring(text:sub(start, finish - 1) .. "\nreturn setMotorStateWithExhaust"))()
vehicle = makeVehicle(11)
park(vehicle)
tick(vehicle, 250)
before = #vehicle.calls
motorHook(vehicle, function() return 23 end, MotorState.OFF)
equal(#vehicle.calls, before, "repeated native OFF state does not flush parked time")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "repeated OFF state leaves cab slow")
vehicle = makeVehicle(7)
park(vehicle)
tick(vehicle, 250)
motorHook(vehicle, function(object, state)
    equal(object.calls[#object.calls].inactive, true, "native hook flushes before changing motor state")
    equal(object.motorState, MotorState.OFF, "native engine still stopped during flush")
    object.motorState = state
    return 17
end, MotorState.ON)
tick(vehicle, 250)
equal(vehicle.hours, 250, "native motor hook preserves operating time")
dofile("scripts/ADS_Utils.lua")
g_currentMission.userManager = {getUserIdByConnection = function(_, connection) return connection.userId end}
local driver = {userId = 1, getIsServer = function() return false end}
text = source("scripts/events/ADS_StartButtonEvent.lua")
start = assert(text:find("function ADS_StartButtonEvent:run", 1, true))
finish = assert(text:find("function ADS_StartButtonEvent.send", start, true))
ADS_StartButtonEvent = {}
assert(loadstring(text:sub(start, finish - 1)))()
vehicle = makeVehicle(8)
vehicle.getIsSynchronized = function() return true end
park(vehicle)
tick(vehicle, 250)
vehicle.controlled, vehicle.spec_enterable = true, {controllerUserId = driver.userId}
ADS_StartButtonEvent.run({vehicle = vehicle, isDown = true, isHeld = true, isUp = false}, driver)
equal(vehicle.spec_AdvancedDamageSystem.startButtonHeld, true, "start input applied after old interval")
equal(vehicle.calls[#vehicle.calls].inactive, true, "network input flush uses parked context")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "network input immediately wakes schedule")

vehicle = makeVehicle(12)
vehicle.getIsSynchronized = function() return true end
park(vehicle)
tick(vehicle, 250)
before = #vehicle.calls
vehicle.controlled, vehicle.spec_enterable = true, {controllerUserId = driver.userId}
ADS_StartButtonEvent.run({vehicle = vehicle, isDown = false, isHeld = false, isUp = false}, driver)
equal(#vehicle.calls, before, "neutral network input does not flush parked time")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "neutral input leaves cab slow")

-- Actual lights wrapper distinguishes a state refresh from switching on.
text = source("scripts/core/ADS_VehiclePerformance.lua")
start = assert(text:find("function ADS_VehiclePerformance.setLightsTypesMask", 1, true))
finish = assert(text:find("--                UNLOADING_AUGER_FAILURE", start, true))
ADS_VehiclePerformance.resolveEffect = function() return nil end
local lightsGuardStart = assert(text:find("local function canControlLights", 1, true))
local lightsGuardEnd = assert(text:find("M.EffectRegistry.LIGHTS_FAILURE.handler", lightsGuardStart, true))
assert(loadstring("local M = ADS_VehiclePerformance\n"
    .. text:sub(lightsGuardStart, lightsGuardEnd - 1) .. text:sub(start, finish - 1)))()
vehicle = makeVehicle(13)
vehicle.spec_lights = {}
vehicle.getRootVehicle = function(self) return self end
park(vehicle)
tick(vehicle, 250)
before = #vehicle.calls
local function setLights(object, mask) object.lights = mask end
vehicle.setLightsTypesMask = setLights
ADS_VehiclePerformance.setLightsTypesMask(vehicle, setLights, 0, true, true)
equal(#vehicle.calls, before, "forced refresh of unchanged lights does not flush")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "unchanged lights leave cab slow")
ADS_VehiclePerformance.setLightsTypesMask(vehicle, setLights, 1, true, true)
equal(vehicle.calls[#vehicle.calls].inactive, true, "real light change settles old parked load")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "real light change wakes cab")

-- Refused automatic starts may repeat during Tab selection without waking ADS.
start = assert(text:find("function ADS_VehiclePerformance.startMotor", 1, true))
finish = assert(text:find("\nend\nend", start, true))
local power = assert(text:find("local function usesAuthoritativeCrankPower", 1, true))
local powerEnd = assert(text:find("function M.getNativeCrankMs", power, true))
ADS_VehiclePerformance.getDismantledComponentWarning = function() return nil end
local loadStart = assert(loadstring("local M = ADS_VehiclePerformance\n"
    .. "local hardStart = {extraData={status='IDLE'}}\n"
    .. "local function getEffectState(_, id) if id == 'ENGINE_HARD_START_MODIFIER' then return hardStart end end\n"
    .. text:sub(power, powerEnd - 1) .. text:sub(start, finish + 3)
    .. "\nreturn M.startMotor, function(value) hardStart=value end"))
local startMotor, setHardStart = loadStart()
ADS_VehiclePerformance.beginStarterAttempt = function() return true end
local engagements = 0
ADS_Factors = {recordEvent = function() engagements = engagements + 1 end}
g_currentMission.missionInfo = {automaticMotorStartEnabled = true}
vehicle = makeVehicle(14)
vehicle.controlled = true
park(vehicle)
tick(vehicle, 250)
before = #vehicle.calls
local starts = 0
local function startNative(object) starts = starts + 1; object.motorState = MotorState.ON end
for _ = 1, 100 do startMotor(vehicle, startNative, true) end
equal(#vehicle.calls, before, "blocked automatic requests do not flush parked time")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "blocked automatic requests leave cab slow")
equal(engagements, 0, "blocked automatic requests do not wear starter")
setHardStart(nil)
startMotor(vehicle, startNative, true)
equal(starts, 1, "accepted automatic start calls native engine once")
equal(engagements, 1, "accepted automatic start records one engagement")
equal(vehicle.calls[#vehicle.calls].inactive, true, "accepted start first settles old parked time")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "accepted start wakes cab")

-- Recheck conditions if passive settlement changes a blocking effect.
vehicle = makeVehicle(15)
park(vehicle)
tick(vehicle, 250)
local blockedIdleSince = vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince
vehicle.updateThermalSystems = function(self, _, inactive)
    self.thermalInactive = inactive
    setHardStart({extraData = {status = 'IDLE'}})
end
engagements, starts = 0, 0
startMotor(vehicle, startNative, true)
equal(starts, 0, "new blocking effect prevents native start after settlement")
equal(engagements, 0, "settlement recheck does not record a refused engagement")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, true, "new blocking effect preserves parked mode")
equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.inactiveSince, blockedIdleSince,
    "new blocking effect does not restart thirty seconds of waiting")

-- Verify actual badge/title geometry without recreating its layout algorithm.
text = source("gui/hud/ADS_DebugPanel.lua")
start = assert(text:find("    local headerText = string.upper(vehicle:getFullName())", 1, true))
finish = assert(text:find("    local function drawStateOrTextLines(", start, true))
getTextWidth = function(size, value) return size * #value * 0.5 end
local badgeCommands
g_i18n = {getText = function(_, key)
    if key == "ads_debug_update_interval" then return "%s | %d ms" end
    if key == "ads_debug_update_waiting" then return "ADS: waiting %d seconds" end
    return "ADS: " .. string.rep("a very long localized label ", 20)
end}
local drawHeader = assert(loadstring("return function(vehicle)\n"
    .. "local panel = {x=0.1, width=0.5, padding=0.01}\n"
    .. "local contentWidth = panel.width - 2*panel.padding\n"
    .. "local activeHeaderSize, activeNormalSize, activeLineHeight = 0.025, 0.014, 0.018\n"
    .. "local textStartX, currentY = panel.x+panel.padding, 0.95\n"
    .. "local function queueText(x,y,size,value,color,bold) badgeCommands[#badgeCommands+1] = {x=x,size=size,value=value} end\n"
    .. text:sub(start, finish - 1) .. "\nend"))()
-- The extracted production block writes only queued presentation commands.
badgeCommands = {}
_G.badgeCommands = badgeCommands
vehicle.getFullName = function() return string.rep("Long vehicle name ", 30) end
drawHeader(vehicle)
local badge, title = badgeCommands[1], badgeCommands[2]
near(badge.x + getTextWidth(badge.size, badge.value), 0.59, 1e-10, "badge aligned to right panel padding")
assert(title.x + getTextWidth(title.size, title.value) <= badge.x - 0.01 + 1e-10,
    "long localized badge never overlaps the vehicle title")

-- Exercise the actual distributed main traversal with 291 mixed vehicles.
ADS_Canisters = {updateFillTypeWarning = noop, updatePendingParkStates = noop}
ADS_Cables = {update = noop}
dofile("scripts/items/ADS_DrumPump.lua")
ADS_DrumPlacement = {update = function() end, reset = function() end}
ADS_DrumBung = {update = function() end, reset = function() end}
ADS_VehicleToolBox = {update = noop}
ADS_Compat = {tryInstallAll = function() end}
ADS_WorkshopState = nil
ADS_Main = {vehicles = {}, numVehicles = 291, updateAlphaTimer = 0,
    redTapeCompatibilityInstalled = true, ueyCompatibilityInstalled = true,
    ueyInfoPanelInstalled = true, ueyAgeRelatedProfileUIInstalled = true,
    syncActiveRedTapeVehicles = function() end}
text = source("scripts/ADS_Main.lua")
start = assert(text:find("function M:update(dt)", 1, true))
finish = assert(text:find("--                         MAP LIFECYCLE", start, true))
assert(loadstring("local M = ADS_Main\nlocal function updateWorkshopAvailability() end\n"
    .. "local function updateOpenWorkshopDialog() end\n" .. text:sub(start, finish - 1)))()
g_currentMission.time = 0
math.randomseed(271)
for id = 1, 291 do
    local object = makeVehicle(id)
    if id <= 20 then object.motorState = MotorState.ON end
    ADS_Main.vehicles[id] = object
end
for _ = 1, 1600 do
    g_currentMission.time = g_currentMission.time + 25
    ADS_Main:update(25)
end
local parkedCalls, activeCalls, parkedVehicles = 0, 0, 0
local bins = {}
for id, object in pairs(ADS_Main.vehicles) do
    local count = 0
    for _, call in ipairs(object.calls) do
        if call.time >= 34000 then
            count = count + 1
            if id > 20 then
                local bin = math.floor((call.time - 34000) / 250)
                bins[bin] = (bins[bin] or 0) + 1
                equal(call.inactive, true, "parked fleet uses passive dispatch")
            end
        end
    end
    if id <= 20 then
        activeCalls = activeCalls + count
        assert(count >= 23 and count <= 25, "running vehicle retains its distributed 250 ms cadence")
    else
        parkedVehicles = parkedVehicles + 1
        parkedCalls = parkedCalls + count
        assert(count >= 3 and count <= 4, "parked vehicle uses approximately 2 second cadence")
        AdvancedDamageSystem.flushInactiveSimulation(object, true)
    end
    near(object.totalTime, object.spec_AdvancedDamageSystem.adsUpdateSchedule.lastUpdateTime
        - object.calls[1].time + 250, 1e-7, "fleet accounts for every elapsed interval once")
end
equal(parkedVehicles, 271, "all parked vehicles retained in fleet")
assert(activeCalls / 20 / (parkedCalls / 271) > 6.5, "parked work substantially reduced")
for index = 1, 22 do
    assert((bins[index] or 0) > 0 and (bins[index] or 0) < 80,
        "parked work spread across the entire slow interval")
end
local excluded = ADS_Main.vehicles[291]
excluded.excluded = true
local excludedCalls = #excluded.calls
for _ = 1, 10 do
    g_currentMission.time = g_currentMission.time + 25
    ADS_Main:update(25)
end
equal(#excluded.calls, excludedCalls, "excluded vehicle does not simulate")
local removed = ADS_Main.vehicles[290]
ADS_Main.vehicles[290] = nil
ADS_Main.numVehicles = ADS_Main.numVehicles - 1
ADS_Main.previousKey = nil
local removedCalls = #removed.calls
g_currentMission.time = g_currentMission.time + 5000
ADS_Main:update(5000)
equal(#removed.calls, removedCalls, "deleted vehicle no longer visited")
local sameFrameCalls = #ADS_Main.vehicles[1].calls
ADS_Main:update(250)
equal(#ADS_Main.vehicles[1].calls, sameFrameCalls, "same-time catch-up cannot repeat simulation")

-- Fan reversal belongs to the existing distributed simulation, including the
-- passive/service contexts needed to interrupt a cycle without cleaning.
local fanVehicle = makeVehicle(400)
fanVehicle.spec_AdvancedDamageSystem.radiatorFanReversal = {enabled = true}
local fanDt, fanOptions
ADS_Consumables.updateRadiatorFanReversal = function(target, dt, options)
    equal(target, fanVehicle, "fan update targets the scheduled vehicle")
    fanDt, fanOptions = dt, options
end
AdvancedDamageSystem.adsUpdate(fanVehicle, 375)
equal(fanDt, 375, "fan receives the full distributed active step")
equal(fanOptions, nil, "fan receives active context")
local passiveOptions = {inactive = true, isUnderRoof = true}
AdvancedDamageSystem.adsUpdate(fanVehicle, 2000, passiveOptions)
equal(fanDt, 2000, "fan receives the full passive step")
equal(fanOptions, passiveOptions, "fan receives old passive context")
-- A calendar jump (such as sleep) uses calendar days, including across a
-- length change at the next month. Initialization and repeated saves add zero.
local dayMs = 24 * 3600 * 1000
local environment = {currentYear = 1, currentPeriod = 4, daysPerPeriod = 3,
    currentDayInPeriod = 3, dayTime = 18 * 3600 * 1000}
g_currentMission.environment = environment
local stored = makeVehicle(401)
AdvancedDamageSystem.updateScheduledSimulation(stored, 250)
near(stored.calls[#stored.calls].parkedMonths, 0, 1e-12, "loading does not repeat earlier months")
environment.currentPeriod, environment.currentDayInPeriod, environment.daysPerPeriod = 5, 1, 1
environment.dayTime = dayMs / 4
tick(stored, 250)
near(stored.calls[#stored.calls].parkedMonths, 0.25 + 0.25 / 3, 1e-12,
    "sleep charges the fraction of each of the two months")
while stored.spec_AdvancedDamageSystem.adsUpdateSchedule.slow ~= true do tick(stored, 250) end
environment.dayTime = dayMs / 2
g_currentMission.time = g_currentMission.time + 125
AdvancedDamageSystem.flushInactiveSimulation(stored, true)
near(stored.calls[#stored.calls].parkedMonths, 0.25, 1e-12, "save settles the remaining calendar interval")
local storedCalls = #stored.calls
AdvancedDamageSystem.flushInactiveSimulation(stored, true)
equal(#stored.calls, storedCalls, "same-time save does not settle the calendar twice")
stored.motorState = MotorState.ON
AdvancedDamageSystem.flushInactiveSimulation(stored)
environment.dayTime = dayMs * 0.75
tick(stored, 250)
equal(stored.calls[#stored.calls].parkedMonths, nil, "working hours do not count as storage time")

-- Carry elapsed calendar time through the scheduler's weather split.
local sampledWeather = 1
environment.weather = {getCurrentWeatherType = function() return sampledWeather end}
stored = makeVehicle(402)
park(stored)
environment.dayTime = dayMs * 0.8
tick(stored, 250)
sampledWeather = 2
environment.dayTime = dayMs * 0.85
tick(stored, 250)
near(stored.calls[#stored.calls].parkedMonths, 0.05, 1e-12, "old weather gets the sampled calendar interval")
equal(stored.calls[#stored.calls].weather, 1, "old interval preserves the live weather sample")
environment.dayTime = dayMs * 0.875
g_currentMission.time = g_currentMission.time + 125
AdvancedDamageSystem.flushInactiveSimulation(stored, true)
near(stored.calls[#stored.calls].parkedMonths, 0.075, 1e-12, "new weather gets the rest of the calendar interval")
equal(stored.calls[#stored.calls].weather, 2, "new interval uses the new weather sample")
g_currentMission.environment = nil

print(string.format("ADS_InactiveSimulationTest: PASS (%d assertions; fleet active %.1f, parked %.1f calls)",
    assertions, activeCalls / 20, parkedCalls / 271))
