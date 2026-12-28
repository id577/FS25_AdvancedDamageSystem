-- Multiplayer sync throttling, serialization memoization, server debug gating,
-- AI/blinking fast-paths, and single-pass workshop reconciliation tests.
-- Run: python tests/run_tests.py ADS_MultiplayerSyncPerformanceTest.lua

local checks = 0
local function check(condition, message)
    checks = checks + 1
    if not condition then
        error(message or "assertion failed", 2)
    end
end

local function equal(actual, expected, message)
    check(actual == expected, string.format("%s: expected %s, got %s", tostring(message), tostring(expected), tostring(actual)))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

Logging = {
    warning = function() end,
    error = function() end,
    info = function() end
}
addModEventListener = function() end
SpecializationUtil = {
    registerFunction = function() end,
    registerEventListener = function() end
}
AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 1,
    JOINTTYPE_TRAILER = 2,
    JOINTTYPE_TRAILERLOW = 3,
    JOINTTYPE_TRAILERCAR = 4
}
MotorState = { OFF = 0, ON = 1, STARTING = 2 }
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
g_time = 1000
g_i18n = { getText = function(_, key) return key end }

local currentIsServer = true
local farm1 = { farmId = 1, money = 100000 }
local farm2 = { farmId = 2, money = 100000 }
g_farmManager = {
    getFarms = function() return { farm1, farm2 } end,
    getFarmById = function(_, id) return id == 1 and farm1 or (id == 2 and farm2 or nil) end
}
g_currentMission = {
    isMissionStarted = true,
    missionInfo = { timeScale = 1, savegameDirectory = "testSavegame" },
    environment = {
        currentDay = 10,
        currentMonotonicDay = 10,
        dayTime = 3600000,
        daysPerPeriod = 8,
        currentYear = 1,
        currentPeriod = 12,
        weather = { getIsRaining = function() return false end }
    },
    getIsServer = function() return currentIsServer end
}

local streamBuffer = {}
local streamPos = 1
local function resetStream()
    streamBuffer = {}
    streamPos = 1
end
function streamWriteBool(_, value)
    streamBuffer[#streamBuffer + 1] = value == true
    return value == true
end
function streamReadBool()
    local val = streamBuffer[streamPos]
    streamPos = streamPos + 1
    return val == true
end
function streamWriteUInt8(_, value)
    streamBuffer[#streamBuffer + 1] = value
end
function streamReadUInt8()
    local val = streamBuffer[streamPos]
    streamPos = streamPos + 1
    return val
end
function streamWriteInt32(_, value)
    streamBuffer[#streamBuffer + 1] = value
end
function streamReadInt32()
    local val = streamBuffer[streamPos]
    streamPos = streamPos + 1
    return val
end
function streamWriteFloat32(_, value)
    streamBuffer[#streamBuffer + 1] = value
end
function streamReadFloat32()
    local val = streamBuffer[streamPos]
    streamPos = streamPos + 1
    return val
end
function streamWriteString(_, value)
    streamBuffer[#streamBuffer + 1] = tostring(value or "")
end
function streamReadString()
    local val = streamBuffer[streamPos]
    streamPos = streamPos + 1
    return val
end
function bitAND(a, b)
    local result, bit = 0, 1
    while a > 0 and b > 0 do
        if (a % 2 == 1) and (b % 2 == 1) then
            result = result + bit
        end
        a = math.floor(a / 2)
        b = math.floor(b / 2)
        bit = bit * 2
    end
    return result
end

AdvancedDamageSystem = {
    PART_TYPES = { OEM = "OEM", USED = "USED", PREMIUM = "PREMIUM" },
    TRANSMISSION_TYPES = { MANUAL = 1, POWERSHIFT = 2, CVT = 3 },
    getVehicleCapability = function(vehicle, name)
        if name == "hasWheels" then return true end
        if name == "hasCrawlerTracks" then return false end
        if name == "hydraulicsEnabled" then return true end
        return false
    end,
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value)
        if result == nil or result ~= result or result == math.huge or result == -math.huge then
            result = tonumber(fallback) or 0
        end
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end,
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end,
    isGearboxSynchronized = function() return true end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleState.lua")

ADS_Thermal = {
    getCoolingFanSpeed = function() return 0 end,
    getEngineTemperature = function() return 80 end,
    getTransmissionTemperature = function() return 60 end,
    getHydraulicOilTemperature = function() return 45 end
}
dofile("scripts/core/ADS_Factors.lua")

local crossThresholdFlag = false
local realResolveEffect = nil
ADS_VehiclePerformance = nil
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_Hydraulic.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")

-- 1. ADS_Components: quantized markDirty, immediate effect-threshold dirty, memoization, debug skip
do
    -- Both slots belong to the same system, regardless of iteration order.
    local v = {spec_AdvancedDamageSystem = {components = {
        engineOilPump = {installed = false}, injectorSet = {installed = false}
    }}}
    local definitions, reads = ADS_Components.COMPONENTS_BY_ID, 0
    ADS_Components.COMPONENTS_BY_ID = setmetatable({}, {__index = function(_, id)
        reads = reads + 1
        return definitions[id]
    end})
    equal(ADS_Components.hasComponentSystem(v, "engine"), true, "removed parts still identify their system")
    equal(reads, 1, "presence check stops at the first match")
    equal(ADS_Components.getSystemComponentCount(v, "engine"), 2, "explicit count includes both slots")
    equal(ADS_Components.hasComponentSystem(v, "transmission"), false, "absent system remains absent")
    ADS_Components.COMPONENTS_BY_ID = definitions
end

do
    local compMod = ADS_Components
    local perfMod = ADS_VehiclePerformance
    local origDidCross = perfMod.didCrossEffectThreshold
    local origDidBucket = perfMod.didResolvedEffectBucketChange
    perfMod.didCrossEffectThreshold = function() return crossThresholdFlag end
    perfMod.didResolvedEffectBucketChange = function() return false end

    ADS_Config.COMPONENTS.DEFAULT_VEHICLE_LIFESPAN = 100
    ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 100
    compMod.COMPONENTS_BY_ID.alternator = {
        id = "alternator",
        nominalLife = 1,
        stressMultiplier = 10,
        activityMode = compMod.ACTIVITY_MODES.ALWAYS,
        idleMode = false,
        wearFactors = { engineLoad = 1 },
        wearEffects = { { id = "ENGINE_TORQUE_MODIFIER", minProgress = 0.0, maxProgress = 1.0, minValue = 0.0, maxValue = 0.5 } },
        failureModes = {},
        workshop = { repairAllowed = true }
    }

    local v = {
        isServer = true,
        dirtyCount = 0,
        lifecycleCount = 0,
        spec_AdvancedDamageSystem = {
            components = {
                alternator = { resource = 1.0, stress = 0.0, totalStress = 0.0, partType = "OEM" }
            },
            reliability = 1.0,
            activeBreakdowns = {},
            adsDirtyFlag_components = 4
        },
        getIsADSExcluded = function() return false end,
        isUnderService = function() return false end,
        getIsMotorStarted = function() return true end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end,
        reconcileEffectLifecycle = function(self) self.lifecycleCount = self.lifecycleCount + 1 end
    }
    compMod.initializeSyncState(v)

    -- Sub-epsilon wear within the same band does not trigger dirty (delta <= 0.005)
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.997
    equal(compMod.markDirty(v), false, "sub-epsilon component changes stay clean")
    equal(v.dirtyCount, 0, "dirtyCount unchanged for sub-epsilon wear")

    -- Cumulative sub-epsilon delta > 0.005 raises dirty relative to last synced snapshot
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.994
    equal(compMod.markDirty(v), true, "cumulative wear delta > 0.005 raises dirty")
    equal(v.dirtyCount, 1, "dirtyCount incremented once")

    -- Crossing COMPONENT_MIN_REPAIR_RESOURCE (0.40) by < 0.005 raises dirty immediately
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.401
    compMod.initializeSyncState(v)
    local dirtyBeforeRepairThreshold = v.dirtyCount
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.399
    equal(compMod.markDirty(v), true, "crossing min repair resource (0.401 -> 0.399) raises dirty immediately")
    equal(v.dirtyCount, dirtyBeforeRepairThreshold + 1, "dirtyCount incremented on min repair threshold crossing")

    -- Crossing requiresRepair threshold (maintenanceStress 0.099 -> 0.101) raises dirty immediately
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.500
    v.spec_AdvancedDamageSystem.components.alternator.totalStress = 0.200
    v.spec_AdvancedDamageSystem.components.alternator.maintenanceStress = 0.099
    v.spec_AdvancedDamageSystem.components.alternator.stressBaseline = 0
    v.spec_AdvancedDamageSystem.components.alternator.maintenanceStressBaseline = 0
    compMod.initializeSyncState(v)
    equal(compMod.getComponentMaintenanceAssessment(v, "alternator").requiresRepair, false,
        "pre-threshold maintenance assessment does not require repair")
    local dirtyBeforeAssess = v.dirtyCount
    v.spec_AdvancedDamageSystem.components.alternator.maintenanceStress = 0.101
    equal(compMod.getComponentMaintenanceAssessment(v, "alternator").requiresRepair, true,
        "post-threshold maintenance assessment requires repair")
    equal(compMod.markDirty(v), true, "crossing requiresRepair threshold raises dirty immediately")
    equal(v.dirtyCount, dirtyBeforeAssess + 1, "dirtyCount incremented on requiresRepair transition")

    -- Crossing wear state band (0.801 -> 0.799) raises dirty immediately
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.801
    compMod.initializeSyncState(v)
    local dirtyBeforeBand = v.dirtyCount
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.799
    equal(compMod.markDirty(v), true, "crossing resource wear band (0.801 -> 0.799) raises dirty immediately")
    equal(v.dirtyCount, dirtyBeforeBand + 1, "dirtyCount incremented on wear band transition")

    -- Zero transition on stress (0.002 -> 0) raises dirty immediately
    v.spec_AdvancedDamageSystem.components.alternator.stress = 0.002
    compMod.initializeSyncState(v)
    local dirtyBeforeZero = v.dirtyCount
    v.spec_AdvancedDamageSystem.components.alternator.stress = 0
    equal(compMod.markDirty(v), true, "zero transition on stress raises dirty immediately")
    equal(v.dirtyCount, dirtyBeforeZero + 1, "dirtyCount incremented on stress zero transition")

    -- SYNC_MAX_STALE_MS flushes sub-epsilon drift after 60s, while identical state never syncs
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.750
    v.spec_AdvancedDamageSystem.components.alternator.stress = 0.010
    v.spec_AdvancedDamageSystem.components.alternator.totalStress = 0.050
    v.spec_AdvancedDamageSystem.components.alternator.maintenanceStress = 0.010
    compMod.initializeSyncState(v)
    local dirtyBeforeStale = v.dirtyCount
    g_time = 100000
    equal(compMod.markDirty(v), false, "identical state stays clean at t=100s")
    g_time = 200000
    equal(compMod.markDirty(v), false, "identical state stays clean even after 100s")
    v.spec_AdvancedDamageSystem.components.alternator.resource = 0.749
    g_time = 210000
    equal(compMod.markDirty(v), false, "first sub-epsilon drift starts staleness timer without syncing")
    g_time = 210000 + compMod.SYNC_MAX_STALE_MS
    equal(compMod.markDirty(v), true, "sub-epsilon drift flushes after SYNC_MAX_STALE_MS")
    equal(v.dirtyCount, dirtyBeforeStale + 1, "staleness flush incremented dirtyCount once")

    -- Tyre wear crossing min repair resource / wear band raises dirty immediately
    v.spec_AdvancedDamageSystem.tyres = {
        records = { "wheel1" },
        byRecord = {
            wheel1 = { id = "wheel1", state = { resource = 0.401 } }
        }
    }
    equal(compMod.hasComponentSystem(v, "tyres"), true, "tyre presence uses vehicle-local records")
    compMod.initializeSyncState(v)
    local dirtyBeforeTyre = v.dirtyCount
    v.spec_AdvancedDamageSystem.tyres.byRecord.wheel1.state.resource = 0.399
    equal(compMod.markDirty(v), true, "tyre crossing min repair resource raises dirty immediately")
    equal(v.dirtyCount, dirtyBeforeTyre + 1, "tyre threshold crossing incremented dirtyCount")
    v.spec_AdvancedDamageSystem.tyres = nil
    compMod.initializeSyncState(v)
    v.dirtyCount = 1

    -- Dedicated server skips componentDebug unless ADS_Config.DEBUG == true
    local prevDed = g_dedicatedServer
    local prevDebug = ADS_Config.DEBUG
    g_dedicatedServer = {}
    ADS_Config.DEBUG = false
    v.factors = { engineLoad = 0.5 }
    local origGet = ADS_Factors.get
    local origConsume = ADS_Factors.consumeEventImpact
    ADS_Factors.get = function(_, id) return id == "engineLoad" and 0.5 or 0 end
    ADS_Factors.consumeEventImpact = function() return 0 end

    -- First update seeds stressHistory.engineLoad (new key syncs once); subsequent 500ms tick stays clean
    compMod.update(v, 500, { dtHours = 0.001 })
    local dirtyBeforeSmallStep = v.dirtyCount
    compMod.update(v, 500, { dtHours = 0.001 })
    equal(v.spec_AdvancedDamageSystem.componentDebug, nil, "server skips componentDebug when DEBUG=false")
    equal(v.dirtyCount, dirtyBeforeSmallStep, "small M.update step without effect crossing does not raise dirty immediately")

    -- Effect threshold crossing inside M.update raises dirty immediately
    crossThresholdFlag = true
    compMod.update(v, 500, { dtHours = 0.001 })
    equal(v.dirtyCount, dirtyBeforeSmallStep + 1, "crossing effect threshold inside M.update raises dirty immediately")
    crossThresholdFlag = false

    ADS_Config.DEBUG = true
    compMod.update(v, 500, { dtHours = 0.001 })
    local detail = v.spec_AdvancedDamageSystem.componentDebug.alternator
    equal(detail.dominantFactorId, "engineLoad", "enabling debug restores factor attribution")
    check(detail.baseResourceLossPerHour > 0 and detail.factorResourceLoss > 0 and detail.resourceLossRateRatio > 1,
        "debug compares actual wear with baseline wear")
    check(detail.breakdownConditionRateMultiplier > 1, "debug shows progression scale before a failure")

    ADS_Factors.get = origGet
    ADS_Factors.consumeEventImpact = origConsume
    g_dedicatedServer = prevDed
    ADS_Config.DEBUG = prevDebug

    -- writeStream memoization at same g_time + invalidation on raiseDirty + readUpdateStream bool
    g_time = 25000
    resetStream()
    compMod.writeUpdateStream(v, streamBuffer, 4)
    local cachedStr = v.spec_AdvancedDamageSystem._cachedSerializedComponents
    equal(v.spec_AdvancedDamageSystem._cachedSerializedComponentsTime, 25000, "writeStream caches payload timestamp")
    check(type(cachedStr) == "string" and #cachedStr > 0, "writeStream stores serialized string")

    -- Sentinel confirms second write at identical g_time reuses memoized payload
    v.spec_AdvancedDamageSystem._cachedSerializedComponents = "MEMO_HIT_SENTINEL"
    resetStream()
    compMod.writeStream(v, streamBuffer)
    equal(streamBuffer[2], "MEMO_HIT_SENTINEL", "same g_time writeStream reuses cached payload")

    compMod.raiseDirty(v)
    equal(v.spec_AdvancedDamageSystem._cachedSerializedComponents, nil, "raiseDirty invalidates stream cache")

    -- raiseDirty invalidates cache even when adsDirtyFlag_components == nil
    resetStream()
    compMod.writeStream(v, streamBuffer)
    check(v.spec_AdvancedDamageSystem._cachedSerializedComponents ~= nil, "cache populated before flagless raiseDirty")
    local savedDirtyFlag = v.spec_AdvancedDamageSystem.adsDirtyFlag_components
    v.spec_AdvancedDamageSystem.adsDirtyFlag_components = nil
    equal(compMod.raiseDirty(v), false, "raiseDirty returns false without dirty flag")
    equal(v.spec_AdvancedDamageSystem._cachedSerializedComponents, nil, "raiseDirty still clears stream cache without dirty flag")
    v.spec_AdvancedDamageSystem.adsDirtyFlag_components = savedDirtyFlag

    -- writeStream with g_time == nil still serializes non-empty valid payload
    local prevTime = g_time
    g_time = nil
    resetStream()
    compMod.writeStream(v, streamBuffer)
    check(type(streamBuffer[2]) == "string" and #streamBuffer[2] > 0, "writeStream with g_time == nil produces valid string")
    equal(v.spec_AdvancedDamageSystem._cachedSerializedComponents, nil, "writeStream with g_time == nil does not cache stale payload")
    g_time = prevTime

    resetStream()
    compMod.writeUpdateStream(v, streamBuffer, 4)
    streamPos = 1
    equal(compMod.readUpdateStream(v, streamBuffer), true, "readUpdateStream returns true when data bit set")
    resetStream()
    streamWriteBool(streamBuffer, false)
    streamPos = 1
    equal(compMod.readUpdateStream(v, streamBuffer), false, "readUpdateStream returns false when data bit clear")

    perfMod.didCrossEffectThreshold = origDidCross
    perfMod.didResolvedEffectBucketChange = origDidBucket
end

-- 2. ADS_VehicleState.markDirty: 15s operatingTime epsilon & controlled-only load/fuel
do
    local VS = ADS_VehicleState
    local controlled = false
    local v = {
        isServer = true,
        dirtyCount = 0,
        operatingTime = 100000,
        spec_motorized = { motorLoad = 0.2 },
        spec_AdvancedDamageSystem = {
            adsDirtyFlag_vehicleState = 1,
            realOperatingTime = 100000,
            _fuelUsageRaw = 5.0,
            dynamicMotorLoad = 0.2,
            motorLoad = 0.2
        },
        getIsControlled = function() return controlled end,
        getMotorLoadPercentage = function(self) return self.spec_motorized.motorLoad end,
        getTotalMass = function() return 10 end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end
    }
    VS.initializeSyncState(v)

    -- Unoccupied vehicle: 5s operating time + big load/fuel swings do not mark dirty
    v.operatingTime = 105000
    v.spec_AdvancedDamageSystem.realOperatingTime = 105000
    v.spec_motorized.motorLoad = 0.9
    v.spec_AdvancedDamageSystem.motorLoad = 0.9
    v.spec_AdvancedDamageSystem.dynamicMotorLoad = 0.9
    v.spec_AdvancedDamageSystem._fuelUsageRaw = 25.0
    equal(VS.markDirty(v), false, "unoccupied vehicle skips load/fuel and <15s time sync")
    equal(v.dirtyCount, 0, "unoccupied vehicle dirtyCount remains 0")

    -- >= 15s operating time still syncs even when unoccupied
    v.operatingTime = 115500
    equal(VS.markDirty(v), true, ">= 15s operatingTime raises dirty on unoccupied vehicle")
    equal(v.dirtyCount, 1, "operatingTime delta triggers one sync")

    -- Controlled vehicle syncs load/fuel deltas
    controlled = true
    VS.initializeSyncState(v)
    v.spec_motorized.motorLoad = 0.95
    v.spec_AdvancedDamageSystem.motorLoad = 0.95
    equal(VS.markDirty(v), true, "controlled vehicle raises dirty on >= 0.02 motorLoad delta")
    equal(v.dirtyCount, 2, "controlled load delta increments dirtyCount")
end

-- 3. ADS_Hydraulic: unoccupied ignores small jitter, syncs warning/zero transitions; controlled syncs >=5 flow
do
    local H = ADS_Hydraulic
    local controlled = false
    local v = {
        isServer = true,
        dirtyCount = 0,
        adsHydraulic = nil,
        rootNode = {},
        spec_motorized = {
            isMotorStarted = true,
            motor = {
                lastModulatedMotorRpm = 1200,
                maxRpm = 2200,
                minRpm = 800,
                peakMotorPower = 60,
                getLastModulatedMotorRpm = function(self) return self.lastModulatedMotorRpm end
            }
        },
        spec_AdvancedDamageSystem = {
            adsDirtyFlag_vehicleState = 2,
            hydraulicTemperature = 50,
            transmissionTemperature = 50,
            implements = {},
            components = { mainHydraulicPump = { resource = 1.0, stress = 0.0 } },
            adsVehicleCapabilities = { hasWheels = true, hydraulicsEnabled = true }
        },
        getMotor = function(self) return self.spec_motorized.motor end,
        getTotalMass = function() return 8 end,
        getIsControlled = function() return controlled end,
        getIsMotorStarted = function() return true end,
        getIsADSExcluded = function() return false end,
        getOwnerFarmId = function() return 1 end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end
    }
    -- Configure mock hydraulic pump via init
    H.update(v, 200)
    equal(v.dirtyCount, 1, "first hydraulic reading update raises dirty")
    local readings = H.getReadings(v)
    check(readings ~= nil, "hydraulicReadings populated")

    -- Unoccupied tiny load within active regime does not raise dirty
    v.spec_motorized.motor.lastModulatedMotorRpm = 1250
    v.spec_motorized.motor.getLastModulatedMotorRpm = function() return 1250 end
    H.update(v, 200)
    equal(v.dirtyCount, 1, "unoccupied hydraulic jitter does not raise dirty")

    -- Controlled vehicle with large RPM/flow shift raises dirty
    controlled = true
    v.spec_motorized.motor.lastModulatedMotorRpm = 2200
    v.spec_motorized.motor.getLastModulatedMotorRpm = function() return 2200 end
    H.update(v, 200)
    equal(v.dirtyCount, 2, "controlled hydraulic flow change >= 5 raises dirty")

    -- Stopping motor -> zero transition raises dirty even when unoccupied
    controlled = false
    v.spec_motorized.isMotorStarted = false
    v.getIsMotorStarted = function() return false end
    H.update(v, 200)
    equal(v.dirtyCount, 3, "zero/stop transition raises dirty even on unoccupied vehicle")

    -- Hydraulic sync baseline stays unified with ADS_VehicleState.raiseDirty (onEnterVehicle scenario)
    v.spec_motorized.isMotorStarted = true
    v.getIsMotorStarted = function() return true end
    v.spec_motorized.motor.lastModulatedMotorRpm = 2200
    v.spec_motorized.motor.getLastModulatedMotorRpm = function() return 2200 end
    controlled = true
    H.update(v, 200)
    local dirtyAtHighRpm = v.dirtyCount
    controlled = false
    -- Drop RPM/flow slightly while unoccupied so H.update updates hydraulicReadings without raising dirty
    v.spec_motorized.motor.lastModulatedMotorRpm = 2000
    v.spec_motorized.motor.getLastModulatedMotorRpm = function() return 2000 end
    H.update(v, 200)
    equal(v.dirtyCount, dirtyAtHighRpm, "unoccupied RPM drop did not raise dirty")
    -- Simulate player entering vehicle: ADS_VehicleState.raiseDirty syncs live readings (2000 RPM) to client
    ADS_VehicleState.raiseDirty(v)
    equal(v.dirtyCount, dirtyAtHighRpm + 1, "onEnterVehicle VehicleState.raiseDirty sends live hydraulic readings")
    -- Now RPM returns to 2200 while player controls vehicle -> must raise dirty relative to 2000 RPM, not old 2200 baseline!
    controlled = true
    v.spec_motorized.motor.lastModulatedMotorRpm = 2200
    v.spec_motorized.motor.getLastModulatedMotorRpm = function() return 2200 end
    H.update(v, 200)
    equal(v.dirtyCount, dirtyAtHighRpm + 2, "returning to pre-exit RPM after forced sync raises dirty")
end

-- 4. ADS_Factors.update: skips diagnostics allocation on dedicated server when DEBUG=false
do
    local prevDed = g_dedicatedServer
    local prevDebug = ADS_Config.DEBUG
    g_dedicatedServer = {}
    ADS_Config.DEBUG = false

    local v = {
        isServer = true,
        spec_motorized = {
            isMotorStarted = true,
            motor = {
                lastModulatedMotorRpm = 1400,
                maxRpm = 2200,
                minRpm = 800,
                getLastModulatedMotorRpm = function() return 1400 end
            }
        },
        spec_AdvancedDamageSystem = {
            motorLoad = 0.6,
            dynamicMotorLoad = 0.6,
            engineTemperature = 85,
            transmissionTemperature = 65,
            hydraulicTemperature = 50
        },
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function() return true end,
        getLastSpeed = function() return 10 end,
        getTotalMass = function() return 8 end
    }

    local frame = ADS_Factors.update(v, 500, false)
    check(frame ~= nil and type(frame.values) == "table", "ADS_Factors produces frame values")
    equal(next(frame.diagnostics), nil, "dedicated server leaves frame.diagnostics empty when DEBUG=false")

    ADS_Config.DEBUG = true
    local debugFrame = ADS_Factors.update(v, 500, false)
    check(next(debugFrame.diagnostics) ~= nil, "DEBUG=true populates frame.diagnostics")

    -- Implement factor diagnostics are also skipped when DEBUG=false on server/live mission
    ADS_Config.DEBUG = false
    local implVehicle = {
        isServer = true,
        spec_AdvancedDamageSystemImplement = {
            implementType = ADS_ImplementState ~= nil and "TOOL" or nil
        },
        getIsADSExcluded = function() return false end,
        getIsADSImplementExcluded = function() return false end,
        getTotalMass = function() return 4 end
    }
    if ADS_Factors.updateImplement ~= nil then
        local implFrame = ADS_Factors.updateImplement(implVehicle, 500, false)
        if implFrame ~= nil then
            equal(next(implFrame.diagnostics), nil, "dedicated server leaves implement diagnostics empty when DEBUG=false")
        end
    end

    g_dedicatedServer = prevDed
    ADS_Config.DEBUG = prevDebug
end

-- Crossing the shutdown threshold inside one sync bucket must reach existing
-- clients. A full stream must also preserve the same engine permission on join.
do
    local P = ADS_VehiclePerformance
    local stop = P.ConditionRegistry.OVERHEAT_PROTECTION.effects[2].activationProgress
    local function replica(server)
        return {
            isServer = server, dirty = 0,
            spec_AdvancedDamageSystem = {
                activeBreakdowns = {}, components = {}, debugEffects = {}, adsDirtyFlag_breakdowns = 4
            },
            raiseDirtyFlags = function(self, flag) self.dirty = flag end,
            getIsADSExcluded = function() return false end,
            isUnderService = function() return false end,
            reconcileEffectLifecycle = function() end
        }
    end
    local function canRun(v)
        return P.getCanMotorRun(v, function() return true end)
    end
    local host, client = replica(true), replica(false)
    host.spec_AdvancedDamageSystem.activeBreakdowns.OVERHEAT_PROTECTION = {breakdownProgress = stop - 0.0004}
    P.initializeSyncState(host)
    local function join(peer)
        resetStream()
        P.writeStream(host, streamBuffer)
        P.readStream(peer, streamBuffer)
        equal(canRun(peer), canRun(host), "joining client sees the same overheat protection")
    end
    local function update(progress, expectedUpdate)
        host.dirty = 0
        P.setBreakdownProgress(host, "OVERHEAT_PROTECTION", progress)
        P.markDirty(host)
        resetStream()
        P.writeUpdateStream(host, streamBuffer, host.dirty)
        equal(#streamBuffer, expectedUpdate and 2 or 1, "overheat update fields at " .. progress)
        P.readUpdateStream(client, streamBuffer)
        equal(canRun(host), progress < stop, "server engine permission at " .. progress)
        equal(canRun(client), canRun(host), "client engine permission at " .. progress)
    end
    join(client)
    update(stop - 0.0003, false)
    update(stop + 0.0004, true)
    update(stop + 0.0002, false)
    update(stop - 0.00001, true)
    join(replica(false))
    update(stop, true)
    join(replica(false))
    update(stop - 0.0004, true)
    update(stop - 0.0004, false)
end

-- 5. ADS_VehiclePerformance: syncDisableAiWorkers & recalculateAndApplyIndicators fast-paths
do
    local P = ADS_VehiclePerformance
    local resolveCalls = 0
    local origResolve = P.resolveEffect
    P.resolveEffect = function(vehicle, effectId)
        resolveCalls = resolveCalls + 1
        return origResolve(vehicle, effectId)
    end

    local idleVeh = {
        isServer = true,
        spec_AdvancedDamageSystem = { activeBreakdowns = {}, activeIndicators = {} },
        getIsADSExcluded = function() return false end,
        getActiveBreakdowns = function(self) return self.spec_AdvancedDamageSystem.activeBreakdowns end,
        getIsAIActive = function() return false end
    }
    P.syncDisableAiWorkers(idleVeh)
    equal(resolveCalls, 0, "syncDisableAiWorkers exits before EffectRegistry loop when AI & AutoDrive inactive")

    local indicatorsRef = idleVeh.spec_AdvancedDamageSystem.activeIndicators
    P.recalculateAndApplyIndicators(idleVeh)
    equal(idleVeh.spec_AdvancedDamageSystem.activeIndicators, indicatorsRef,
        "recalculateAndApplyIndicators keeps empty table reference without re-allocating")

    P.resolveEffect = origResolve
end

-- 6. ADS_OwnWorkshop.processServer: multi-farm single-pass reconciliation (stale cleanup + active guest/hold order)
do
    local O = ADS_OwnWorkshop
    ADS_Config.MAINTENANCE.OWN_WORKSHOP.SALARY_MULTIPLIER = 0
    currentIsServer = true

    local origWorkOrderStatus = ADS_Maintenance and ADS_Maintenance.WORK_ORDER_STATUS or nil
    local origResolveContext = ADS_Workshop.resolveContext
    local buildingCtx = { features = { [O.UPGRADES_FEATURE] = true, [O.BUILDING_FEATURE] = true } }
    local v1 = { uniqueId = "veh1", ownerFarmId = 1, getOwnerFarmId = function() return 1 end }
    -- v2 belongs to farm 2, but farm 1 is servicing it as a guest work order on hold
    local v2 = {
        uniqueId = "veh2",
        ownerFarmId = 2,
        getOwnerFarmId = function() return 2 end,
        mockCtx = buildingCtx,
        spec_AdvancedDamageSystem = {
            workOrder = {
                status = "running",
                workshopType = "OWN",
                guestProviderFarmId = 1,
                hold = "waitingParts"
            }
        }
    }
    ADS_Main = { vehicles = { v1, v2 } }

    ADS_Maintenance = ADS_Maintenance or {}
    ADS_Maintenance.WORK_ORDER_STATUS = ADS_Maintenance.WORK_ORDER_STATUS or { RUNNING = "running" }
    local runningStatus = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
    v2.spec_AdvancedDamageSystem.workOrder.status = runningStatus
    ADS_Maintenance.getVehicleSpec = ADS_Maintenance.getVehicleSpec or function(vehicle)
        return vehicle and vehicle.spec_AdvancedDamageSystem or nil
    end
    ADS_Maintenance.getVehicleFarmId = ADS_Maintenance.getVehicleFarmId or function(vehicle)
        return vehicle and vehicle.ownerFarmId or nil
    end
    ADS_Workshop.resolveContext = function(_, vehicle)
        return vehicle and vehicle.mockCtx or nil
    end

    ADS_WorkshopState.update(O.STATE_MODULE, 1, function(data)
        data.orderParts = { staleVeh = { oem = 1 }, veh2 = { oem = 2 } }
        data.bays = { "staleVeh", "veh2" }
        data.crew = { mechanic = "building" }
    end)
    ADS_WorkshopState.update(O.STATE_MODULE, 2, function(data)
        data.orderParts = { veh2 = { oem = 1 } }
        data.bays = { "veh2" }
        data.crew = { mechanic = "building" }
    end)

    O.processServer()
    local rec1 = O.getRecord(1)
    local rec2 = O.getRecord(2)
    equal(rec1.orderParts.staleVeh, nil, "farm 1 stale orderParts cleared")
    check(rec1.orderParts.veh2 ~= nil, "farm 1 active guest order on hold keeps orderParts")
    equal(#rec1.bays, 1, "farm 1 keeps 1 active bay")
    equal(rec1.bays[1], "veh2", "farm 1 bay keeps guest vehicle")
    equal(rec1.crew.mechanic, nil, "farm 1 hold order releases crew")
    equal(rec2.orderParts.veh2, nil, "farm 2 without active order clears stale orderParts")
    equal(#rec2.bays, 0, "farm 2 without running order clears bay")
    equal(rec2.crew.mechanic, nil, "farm 2 without active staff order clears crew")

    ADS_Workshop.resolveContext = origResolveContext
    if origWorkOrderStatus ~= nil then
        ADS_Maintenance.WORK_ORDER_STATUS = origWorkOrderStatus
    end
end

-- Metadata can change the resolved value without restarting handlers on the client.
do
    local perf = ADS_VehiclePerformance
    local v = {spec_AdvancedDamageSystem = {}}
    local heat = perf.ConditionRegistry.OVERHEAT_PROTECTION
    local function heatChange(from, to, restart)
        local changed, lifecycle = perf.getEffectChangeFlags(v,
            {OVERHEAT_PROTECTION = {breakdownProgress = from}},
            {OVERHEAT_PROTECTION = {breakdownProgress = to}})
        check(changed, "overheat value refreshes at " .. to)
        equal(lifecycle, restart, "overheat lifecycle at " .. to)
    end
    local metadata = heat.effects[1].metadataProgress
    local stop = heat.effects[2].activationProgress
    heatChange(metadata - 1e-9, metadata, false)
    heatChange(metadata, metadata - 1e-9, false)
    heatChange(stop - 1e-9, stop, true)
    heatChange(stop, stop - 1e-9, true)

    local reads = 0
    local effect = {
        id = "ENGINE_TORQUE_MODIFIER", startProgress = 0, activationProgress = 0.25,
        metadataProgress = 0.5, isApplicable = function(vehicle)
            reads = reads + 1
            return vehicle.enabled
        end
    }
    local component = {wearEffects = {effect}}
    local changed, discrete = perf.didResolvedEffectBucketChange(v, component, 0.24, 0.25)
    check(not changed and not discrete, "inapplicable effects stay inactive")
    equal(reads, 1, "check applicability once for both progress values")
    check(perf.didCrossEffectThreshold(component, 0.24, 0.25), "lifecycle thresholds remain independent of applicability")
    v.enabled = true
    changed, discrete = perf.didResolvedEffectBucketChange(v, component, 0.24, 0.25)
    check(changed and discrete, "activation after a configuration change requires immediate sync")
    equal(reads, 2, "applicability is read again on the next comparison")
    check(perf.didCrossEffectThreshold(component, 0.5, 0.49), "metadata after activation remains a lifecycle threshold")
    check(not perf.didCrossEffectThreshold(component, 0.51, 0.5), "the upper band includes its lower bound")
    check(perf.didCrossEffectThreshold({indicators = {{startProgress = 0.4}}}, 0.39, 0.4), "indicator-only threshold")
end

-- Worn engines smoke gradually: density follows every step without component packets.
do
    local compMod, perfMod = ADS_Components, ADS_VehiclePerformance
    local originalFactor, originalConsume = ADS_Factors.get, ADS_Factors.consumeEventImpact
    local startResource = 1 - ADS_Config.COMPONENTS.CYLINDER_PISTON_CRANKTRAIN.EXHAUST_WEAR_EFFECT.START_PROGRESS
    local pistonId = "cylinderPistonCranktrain"
    local spec = {
        components = { [pistonId] = { resource = startResource - 0.05, stress = 0, totalStress = 0, partType = "OEM" } },
        reliability = 1,
        activeBreakdowns = {},
        debugEffects = {},
        adsDirtyFlag_components = 4
    }
    local sends = 0
    local v = {
        isServer = true,
        configFileName = "data/vehicles/test.xml",
        spec_motorized = { motor = { peakMotorPower = 100 } },
        spec_AdvancedDamageSystem = spec,
        getIsADSExcluded = function() return false end,
        isUnderService = function() return false end,
        getIsMotorStarted = function() return true end,
        getIsOperating = function() return true end,
        raiseDirtyFlags = function(_, flag) if flag == 4 then sends = sends + 1 end end,
        reconcileEffectLifecycle = function() end
    }
    ADS_Factors.get = function() return 0.2 end
    ADS_Factors.consumeEventImpact = function() return 0 end

    g_time = 1000000
    compMod.update(v, 250)
    compMod.initializeSyncState(v)
    local revision, before = spec.effectRevision or 0, spec.components[pistonId].resource
    local previousSmoke = perfMod.resolveEffect(v, "EXHAUST_SMOKE_EFFECT").value
    sends = 0
    for _ = 1, 100 do
        g_time = g_time + 250
        compMod.update(v, 250)
        local smoke = perfMod.resolveEffect(v, "EXHAUST_SMOKE_EFFECT").value
        check(smoke > previousSmoke, "smoke density follows every wear step")
        previousSmoke = smoke
    end
    local wear = before - spec.components[pistonId].resource
    check(wear > 0, "the piston keeps wearing")
    check(sends <= math.ceil(wear / compMod.SYNC_RESOURCE_EPSILON) + 2,
        "gradual smoke sends components only at the regular thresholds, got " .. sends)
    equal(spec.effectRevision or 0, revision, "gradual smoke keeps the other resolved effects cached")

    spec.components[pistonId].resource = startResource + 0.000000001
    compMod.initializeSyncState(v)
    perfMod.invalidateResolvedEffects(v)
    sends, revision = 0, spec.effectRevision
    compMod.update(v, 250)
    equal(sends, 1, "the first smoke syncs at once")
    check(spec.effectRevision > revision, "the first smoke refreshes resolved effects")

    local originalBucket, originalCross = perfMod.didResolvedEffectBucketChange, perfMod.didCrossEffectThreshold
    local comparisons = 0
    perfMod.didResolvedEffectBucketChange = function(...)
        comparisons = comparisons + 1
        return originalBucket(...)
    end
    perfMod.didCrossEffectThreshold = function(...)
        comparisons = comparisons + 1
        return originalCross(...)
    end
    local shelteredResource = spec.components[pistonId].resource
    compMod.update(v, 2000, {inactive = true, isUnderRoof = true})
    equal(spec.components[pistonId].resource, shelteredResource, "sheltered piston has no new wear")
    equal(comparisons, 0, "unchanged wear skips both comparisons")
    compMod.update(v, 250)
    equal(comparisons, 2, "even a small wear change checks resolution and lifecycle")
    perfMod.didResolvedEffectBucketChange, perfMod.didCrossEffectThreshold = originalBucket, originalCross

    -- Bucketed effects stay immediate, other gradual effects only refresh.
    local bucketed = { effects = {{ id = "ENGINE_TORQUE_MODIFIER", startProgress = 0, curve = "linear" }} }
    local gradual = { effects = {{ id = "ENGINE_TORQUE_MODIFIER", startProgress = 0, curve = "linear", continuous = true }} }
    local changed, discrete = perfMod.didResolvedEffectBucketChange(v, bucketed, 0.1, 0.9)
    check(changed and discrete, "a new severity bucket is a discrete change")
    changed, discrete = perfMod.didResolvedEffectBucketChange(v, gradual, 0.1, 0.1001)
    check(changed and not discrete, "gradual severity refreshes effects without a forced sync")

    -- Weathering of a parked machine accumulates until it matters.
    compMod.initializeSyncState(v)
    sends = 0
    local parked = spec.components[pistonId]
    local synced = parked.resource
    for i = 1, 120 do
        g_time = g_time + compMod.SYNC_MAX_STALE_MS
        parked.resource = synced - i * 0.000001
        compMod.markDirty(v)
    end
    equal(sends, 1, "two hours of parked wear send one packet instead of one per minute")

    ADS_Factors.get, ADS_Factors.consumeEventImpact = originalFactor, originalConsume
end

-- Work progress alone is sent on a real-time interval, everything else at once.
do
    AdvancedDamageSystem.STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken" }
    dofile("scripts/core/ADS_Maintenance.lua")
    local maintenance = ADS_Maintenance
    local config = ADS_Config.MAINTENANCE
    local sends = 0
    local spec = {
        adsDirtyFlag_maintenance = 8,
        currentState = "repair",
        maintenanceTimer = 3600000,
        pendingProgressElapsedTime = 0,
        pendingProgressTotalTime = 3600000,
        workOrder = { id = 1, status = "running", completedProcedures = {}, options = {},
            procedures = {{ id = 1, type = "test", status = "running" }} }
    }
    local v = {
        isServer = true,
        spec_AdvancedDamageSystem = spec,
        raiseDirtyFlags = function() sends = sends + 1 end
    }
    local function run(interval)
        maintenance.raiseDirty(v)
        sends = 0
        for _ = 1, 40 do
            g_time = g_time + 250
            spec.maintenanceTimer = spec.maintenanceTimer - 15000
            spec.pendingProgressElapsedTime = spec.pendingProgressElapsedTime + 15000
            maintenance.markDirty(v, interval)
        end
        return sends
    end
    equal(run(), 10000 / config.PROGRESS_SYNC_INTERVAL_MS, "staff progress interval")
    equal(run(config.PLAYER_PROGRESS_SYNC_INTERVAL_MS), 10000 / config.PLAYER_PROGRESS_SYNC_INTERVAL_MS,
        "the player's own progress interval")

    maintenance.raiseDirty(v)
    sends = 0
    spec.workOrder.hold = { labelKey = "test" }
    equal(maintenance.markDirty(v), true, "a pause is sent at once")
    spec.workOrder.procedures[1].status = "completed"
    equal(maintenance.markDirty(v), true, "a finished operation is sent at once")
    spec.currentState = "ready"
    equal(maintenance.markDirty(v), true, "a new vehicle state is sent at once")
    equal(maintenance.markDirty(v), false, "an unchanged order stays clean")
    spec.maintenanceTimer = spec.maintenanceTimer - 15000
    equal(maintenance.markDirty(v), false, "fresh progress waits for its interval")
    g_time = g_time - 5000
    equal(maintenance.markDirty(v), true, "a clock restart does not block progress")
end

-- Frequent scans read stored workshop data without building defaults.
do
    local built = 0
    ADS_WorkshopState.registerModule("syncTestPeek", {
        scope = ADS_WorkshopState.SCOPES.VEHICLE,
        version = 1,
        createDefault = function()
            built = built + 1
            return {}
        end
    })
    built = 0
    equal(ADS_WorkshopState.peek("syncTestPeek", "vehicle1"), nil, "nothing stored yet")
    equal(ADS_WorkshopState.peek("unknownModule", "vehicle1"), nil, "unknown module")
    equal(built, 0, "peek builds no default record")
    ADS_WorkshopState.update("syncTestPeek", "vehicle1", function(data) data.value = 5 end)
    equal(ADS_WorkshopState.peek("syncTestPeek", "vehicle1").value, 5, "peek returns stored data")
    equal(ADS_WorkshopState.peek("syncTestPeek", "vehicle2"), nil, "other vehicles stay empty")
end

print(string.format("ADS_MultiplayerSyncPerformanceTest: all %d checks passed", checks))
