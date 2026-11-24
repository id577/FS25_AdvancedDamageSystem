-- Wear factors apply only while a component is active, or while idle when
-- applyFactorsInIdle is explicitly enabled. Also verifies refined HITCH_ACTIVE,
-- HYDRAULICS_ACTIVE, and VEHICLE_MOVING_OR_STEERING activity rules.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_IdleFactorWearTest.lua")

local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)), 2)
    end
end

local function assertTrue(condition, message)
    checks = checks + 1
    if not condition then
        error(message, 2)
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 1,
    JOINTTYPE_TRAILER = 2,
    JOINTTYPE_TRAILERLOW = 3,
    JOINTTYPE_TRAILERCAR = 4
}

SpecializationUtil = {
    registerFunction = function() end,
    registerEventListener = function() end
}
g_currentMission = {
    missionInfo = {timeScale = 1},
    environment = {weather = {getIsRaining = function() return false end}},
    getIsServer = function() return true end
}
g_time = 1000

AdvancedDamageSystem = {
    getVehicleCapability = function(vehicle, key)
        local caps = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil
            and vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities or nil
        return caps ~= nil and caps[key] == true
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleState.lua")

ADS_Factors = {
    get = function(vehicle, factorId)
        return vehicle.factors ~= nil and vehicle.factors[factorId] or 0
    end,
    getEventCount = function() return 0 end
}

ADS_VehiclePerformance = {
    ConditionRegistry = {},
    CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end,
    endEffectUpdateBatch = function() end,
    resolveEffectForComponent = function() return 1 end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end,
    raiseDirty = function() end,
    markDirty = function() end
}

ADS_Consumables = {
    isLoaderEquipmentActive = function(vehicle)
        return vehicle ~= nil and vehicle.loaderActive == true
    end,
    getOilStressProfile = function() return nil, 1.0 end
}

dofile("scripts/core/ADS_Components.lua")

local M = ADS_Components

-- 1. Verify applyFactorsInIdle configuration across component categories.
for _, id in ipairs({
    "cylinderPistonCranktrain", "cylinderHeadValveTrain", "turbocharger",
    "engineOilPump", "highPressureFuelPump", "injectorSet", "radiator",
    "thermostat", "powershiftClutchPack", "torqueConverter", "cvtVariator",
    "transmissionHydraulicControl", "hydraulicValveBlock"
}) do
    local def = M.getComponentDefinition(id)
    assertTrue(def ~= nil, id .. " definition exists")
    equal(def.applyFactorsInIdle, true, id .. " applies factors in idle")
end

for _, id in ipairs({
    "threePointHitch", "hitchLiftCylinders", "ptoDriveShaft", "ptoClutch",
    "workEquipmentHydraulicCylinders", "workEquipmentPinsBushings", "hydraulicHoses",
    "brakeMechanisms", "steeringMechanism", "frontDriveAxle", "trackTensioner",
    "dryClutchPack", "manualGearSet", "powershiftGearSet", "automaticGearSet",
    "differentialFinalDrive", "finalReductionSet"
}) do
    local def = M.getComponentDefinition(id)
    assertTrue(def ~= nil, id .. " definition exists")
    equal(def.applyFactorsInIdle, false, id .. " does not apply factors in idle")
end

-- Helper to construct a minimal vehicle for component wear & activity tests.
local function makeVehicle(opts)
    opts = opts or {}
    local components = {}
    for _, id in ipairs(opts.componentIds or {}) do
        components[id] = {resource = 1.0, stress = 0.0}
    end
    local vehicle = {
        isServer = true,
        motorStarted = opts.motorStarted ~= false,
        speed = opts.speed or 0,
        onField = opts.onField == true,
        loaderActive = opts.loaderActive == true,
        attachedImplements = opts.attachedImplements or {},
        factors = opts.factors or {},
        spec_motorized = {
            motor = {
                getSmoothLoadPercentage = function() return opts.motorLoad or 0.05 end
            }
        },
        spec_AdvancedDamageSystem = {
            reliability = 1.0,
            isUnderRoof = true,
            componentSimulationTime = 1.0,
            adsDirtyFlag_components = 4,
            activeBreakdowns = {},
            components = components,
            implements = opts.implements or {},
            isPtoActive = opts.isPtoActive == true,
            rawEngineTemperature = opts.engineTemp or 50,
            thermostatState = opts.thermostatState or 0,
            chassisSteerState = {isMoving = opts.steeringMoving == true},
            adsVehicleCapabilities = {
                hasThreePointHitch = true,
                hitchLubricationEnabled = true
            }
        },
        getIsMotorStarted = function(self) return self.motorStarted end,
        getIsOperating = function(self) return self.motorStarted end,
        getLastSpeed = function(self) return self.speed end,
        getIsOnField = function(self) return self.onField end,
        getAttachedImplements = function(self) return self.attachedImplements end,
        getIsADSExcluded = function() return false end,
        isUnderService = function() return false end,
        hasBreakdown = function() return false end,
        addBreakdown = function() return false end,
        raiseDirtyFlags = function() end
    }
    M.initializeSyncState(vehicle)
    return vehicle
end

-- 2. Hitch and PTO do NOT take factor wear or stress when idle (even with zero grease/oil).
do
    local v = makeVehicle({
        componentIds = {"threePointHitch", "hitchLiftCylinders", "ptoDriveShaft", "ptoClutch"},
        factors = {
            hitchGreaseDeficit = 1.0,
            transmissionLubricationStress = 1.0,
            hydraulicLubricationDeficit = 1.0,
            vibration = 1.0
        }
    })
    equal(M.update(v, 10000), true, "idle hitch/PTO update succeeds")
    for _, id in ipairs({"threePointHitch", "hitchLiftCylinders", "ptoDriveShaft", "ptoClutch"}) do
        local dbg = v.spec_AdvancedDamageSystem.componentDebug[id]
        local st = v.spec_AdvancedDamageSystem.components[id]
        equal(M.isComponentActive(v, id), false, id .. " is not active when idle")
        equal(M.isComponentIdle(v, id), true, id .. " is idle while engine runs")
        equal(M.doesComponentApplyFactors(v, id), false, id .. " does not apply factors in idle")
        equal(dbg.factorWearRate, 0, id .. " has zero factorWearRate in idle")
        equal(st.stress, 0, id .. " accumulates zero stress in idle")
    end
end

-- 3. Hitch and PTO DO take factor wear and stress when active.
do
    local v = makeVehicle({
        componentIds = {"threePointHitch", "hitchLiftCylinders", "ptoDriveShaft", "ptoClutch"},
        isPtoActive = true,
        implements = {
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = false, isMoving = false}
        },
        factors = {
            hitchGreaseDeficit = 1.0,
            transmissionLubricationStress = 1.0,
            hydraulicLubricationDeficit = 1.0
        }
    })
    equal(M.update(v, 10000), true, "active hitch/PTO update succeeds")
    for _, id in ipairs({"threePointHitch", "hitchLiftCylinders", "ptoDriveShaft", "ptoClutch"}) do
        local dbg = v.spec_AdvancedDamageSystem.componentDebug[id]
        local st = v.spec_AdvancedDamageSystem.components[id]
        equal(M.isComponentActive(v, id), true, id .. " is active")
        equal(M.doesComponentApplyFactors(v, id), true, id .. " applies factors when active")
        assertTrue(dbg.factorWearRate > 0, id .. " has positive factorWearRate when active")
        assertTrue(st.stress > 0, id .. " accumulates stress when active")
    end
end

-- 4. Engine, thermostat, hydraulic transmission, and valve block STILL apply factors in idle.
do
    local v = makeVehicle({
        componentIds = {
            "cylinderPistonCranktrain", "radiator", "thermostat",
            "torqueConverter", "hydraulicValveBlock"
        },
        motorLoad = 0.05,
        speed = 0,
        engineTemp = 60,
        thermostatState = 0,
        factors = {
            engineOverheat = 1.0,
            coolantQualityDeficit = 1.0,
            transmissionLubricationStress = 1.0,
            hydraulicOverheat = 1.0
        }
    })
    equal(M.update(v, 10000), true, "idle engine/hydraulic update succeeds")
    for _, id in ipairs({
        "cylinderPistonCranktrain", "radiator", "thermostat",
        "torqueConverter", "hydraulicValveBlock"
    }) do
        local dbg = v.spec_AdvancedDamageSystem.componentDebug[id]
        local st = v.spec_AdvancedDamageSystem.components[id]
        equal(M.isComponentActive(v, id), false, id .. " is not active in idle")
        equal(M.isComponentIdle(v, id), true, id .. " is idle")
        equal(M.doesComponentApplyFactors(v, id), true, id .. " applies factors in idle")
        assertTrue(dbg.factorWearRate > 0, id .. " keeps factorWearRate in idle")
        assertTrue(st.stress > 0, id .. " accumulates stress in idle")
    end
end

-- 5. HITCH_ACTIVE ignores trailers and responds only to three-point implements.
do
    local trailer = makeVehicle({
        speed = 10,
        onField = true,
        implements = {
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_TRAILER, isLowered = true, isMoving = true}
        }
    })
    equal(M.isComponentActive(trailer, "threePointHitch"), false, "trailer does not activate threePointHitch")
    equal(M.isComponentActive(trailer, "hitchLiftCylinders"), false, "trailer does not activate hitchLiftCylinders")

    local loweredStationary = makeVehicle({
        speed = 0,
        onField = true,
        implements = {
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = true, isMoving = false}
        }
    })
    equal(M.isComponentActive(loweredStationary, "threePointHitch"), false, "lowered stationary implement is idle")

    local loweredRoad = makeVehicle({
        speed = 10,
        onField = false,
        implements = {
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = true, isMoving = false}
        }
    })
    equal(M.isComponentActive(loweredRoad, "threePointHitch"), false, "lowered implement off field is idle")

    local loweredField = makeVehicle({
        speed = 10,
        onField = true,
        implements = {
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = true, isMoving = false}
        }
    })
    equal(M.isComponentActive(loweredField, "threePointHitch"), true, "lowered implement moving on field is active")

    local lifting = makeVehicle({
        speed = 0,
        onField = false,
        implements = {
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = true, isMoving = true}
        }
    })
    equal(M.isComponentActive(lifting, "threePointHitch"), true, "moving three-point hitch is active")

    -- Implement attached to a trailer's three-point hitch must NOT activate the tractor's hitch.
    local trailerObj = {name = "dolly"}
    local trailerChain = makeVehicle({
        speed = 10,
        onField = true,
        implements = {
            {isHead = true, jointTypeId = 0, isLowered = false, isMoving = false},
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_TRAILER, isLowered = false, isMoving = false},
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = false, isMoving = true}
        }
    })
    trailerChain.spec_AdvancedDamageSystem.implementParents = {nil, trailerChain, trailerObj}
    equal(M.isComponentActive(trailerChain, "threePointHitch"), false,
        "trailer-mounted three-point implement does not activate tractor hitch")
    equal(M.isComponentActive(trailerChain, "hitchLiftCylinders"), false,
        "trailer-mounted three-point implement does not activate tractor hitch cylinders")

    -- Direct front/rear three-point implement owned by the tractor itself activates it.
    local ownHitch = makeVehicle({
        speed = 0,
        onField = false,
        implements = {
            {isHead = true, jointTypeId = 0, isLowered = false, isMoving = false},
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = false, isMoving = false,
                supportWheelCount = 0}
        }
    })
    ownHitch.spec_AdvancedDamageSystem.implementParents = {nil, ownHitch}
    equal(M.isComponentActive(ownHitch, "threePointHitch"), true,
        "own raised three-point implement activates tractor hitch")

    -- Semi-mounted implement resting on its own support wheels does not count as raised load on standstill.
    local semiMounted = makeVehicle({
        speed = 0,
        onField = false,
        implements = {
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = false, isMoving = false,
                supportWheelCount = 2}
        }
    })
    semiMounted.spec_AdvancedDamageSystem.implementParents = {semiMounted}
    equal(M.isComponentActive(semiMounted, "threePointHitch"), false,
        "semi-mounted implement on support wheels is idle when stationary")

    -- Missing implement snapshot stays safely inactive even if legacy flags are set.
    local noSnapshot = makeVehicle({speed = 10, onField = true})
    noSnapshot.spec_AdvancedDamageSystem.implements = nil
    noSnapshot.spec_AdvancedDamageSystem.isImplementOperating = true
    noSnapshot.spec_AdvancedDamageSystem.isImplementLifted = true
    equal(M.isComponentActive(noSnapshot, "threePointHitch"), false,
        "missing implement snapshot keeps HITCH_ACTIVE safely false")
end

-- 6. Steering and frontDriveAxle activate on standstill steering or movement, not while resting.
do
    local resting = makeVehicle({
        componentIds = {"steeringMechanism", "frontDriveAxle"},
        speed = 0,
        steeringMoving = false,
        factors = {steeringAxleGreaseDeficit = 1.0, steeringLoad = 1.0}
    })
    M.update(resting, 10000)
    equal(M.isComponentActive(resting, "steeringMechanism"), false, "resting steering is idle")
    equal(resting.spec_AdvancedDamageSystem.componentDebug.steeringMechanism.factorWearRate, 0,
        "resting steering gets no grease deficit wear")
    equal(resting.spec_AdvancedDamageSystem.componentDebug.frontDriveAxle.factorWearRate, 0,
        "resting frontDriveAxle gets no grease deficit wear")

    local steeringAtStandstill = makeVehicle({
        componentIds = {"steeringMechanism", "frontDriveAxle"},
        speed = 0,
        steeringMoving = true,
        factors = {steeringAxleGreaseDeficit = 1.0, steeringLoad = 1.0}
    })
    M.update(steeringAtStandstill, 10000)
    equal(M.isComponentActive(steeringAtStandstill, "steeringMechanism"), true, "standstill steering is active")
    equal(M.isComponentActive(steeringAtStandstill, "frontDriveAxle"), true, "standstill steering activates frontDriveAxle")
    assertTrue(steeringAtStandstill.spec_AdvancedDamageSystem.componentDebug.steeringMechanism.factorWearRate > 0,
        "standstill steering applies steeringLoad and grease deficit")
    assertTrue(steeringAtStandstill.spec_AdvancedDamageSystem.componentDebug.frontDriveAxle.factorWearRate > 0,
        "standstill steering applies factors to frontDriveAxle")
end

-- 7. HYDRAULICS_ACTIVE follows real hydraulic demand/pressure/held load, not mere attachment.
do
    local mockState = nil
    local mockWorkPressure = 0
    local mockHeldLoad = 0
    ADS_Hydraulic = {
        getState = function() return mockState end,
        getWorkPressureRatio = function() return mockWorkPressure end,
        getHeldLoadRatio = function() return mockHeldLoad end
    }

    local trailerIdle = makeVehicle({attachedImplements = {{object = {name = "trailer"}}}})
    mockState = {isRunning = true, demandFlow = 0}
    mockWorkPressure, mockHeldLoad = 0, 0
    equal(M.isComponentActive(trailerIdle, "hydraulicHoses"), false,
        "attached trailer with idle hydraulics does not activate hydraulicHoses")

    mockState = {isRunning = true, demandFlow = 25}
    equal(M.isComponentActive(trailerIdle, "hydraulicHoses"), true,
        "active hydraulic demandFlow activates hydraulicHoses")

    mockState = {isRunning = true, demandFlow = 0}
    mockHeldLoad = 0.4
    equal(M.isComponentActive(trailerIdle, "hydraulicHoses"), true,
        "held hydraulic load activates hydraulicHoses")

    mockHeldLoad = 0
    mockWorkPressure = 0.5
    equal(M.isComponentActive(trailerIdle, "hydraulicHoses"), true,
        "active hydraulic work pressure activates hydraulicHoses")

    ADS_Hydraulic = nil
end

-- 8. Real ADS_Consumables.hasMaintenanceViolation respects idle vs active for all grease points.
do
    WeatherType = {SUN = 1, RAIN = 2, SNOW = 3}
    ADS_Main = {currentWeather = WeatherType.SUN}
    ADS_VehicleProfile = {
        getCapabilities = function(v)
            return v ~= nil and v.spec_AdvancedDamageSystem ~= nil
                and v.spec_AdvancedDamageSystem.adsVehicleCapabilities or {}
        end,
        getTransmissionType = function() return "MANUAL" end
    }
    AdvancedDamageSystem.TRANSMISSION_TYPES = {
        MANUAL = "MANUAL", MANUAL_POWERSHIFT = "MANUAL_POWERSHIFT",
        POWERSHIFT = "POWERSHIFT", AUTOMATIC = "AUTOMATIC", VARIABLE = "VARIABLE"
    }
    AdvancedDamageSystem.getIsElectricVehicle = function() return false end
    AdvancedDamageSystem.getIsHydraulicSupported = function() return true end
    AdvancedDamageSystem.getHasCrawlerTracks = function() return false end
    AdvancedDamageSystem.sanitizeNumber = function(v, fallback, minV, maxV)
        local n = tonumber(v)
        if n == nil or n ~= n then n = tonumber(fallback) or 0 end
        if minV ~= nil then n = math.max(n, minV) end
        if maxV ~= nil then n = math.min(n, maxV) end
        return n
    end
    dofile("scripts/core/ADS_Consumables.lua")

    local function makeMaintVehicle(caps, greaseLevels, opts)
        opts = opts or {}
        local v = makeVehicle(opts)
        local s = v.spec_AdvancedDamageSystem
        s.adsVehicleCapabilities = caps
        s.harvestState = opts.harvestState or {isDriveActive = false, isUnloadingActive = false}
        s.loaderSinceBoomMovedSeconds = opts.loaderSinceBoomMovedSeconds or 999
        if opts.hasPto then
            v.spec_powerTakeOffs = {outputPowerTakeOffs = {{}}}
        end
        v.getMotor = function(self) return self.spec_motorized.motor end
        ADS_Consumables.initializeState(v)
        s.batteryHealth = 1.0
        s.batteryCharge = 1.0
        s.batteryRemoved = false
        s.consumables.hitchLubrication.level = greaseLevels.hitch or 1.0
        s.consumables.loaderLubrication.level = greaseLevels.loader or 1.0
        s.consumables.workUnitLubrication.level = greaseLevels.workUnit or 1.0
        s.consumables.chassisLubrication.level = greaseLevels.chassis or 1.0
        return v
    end

    -- Hitch grease: low level while idle -> no violation; with raised 3-pt implement or PTO -> violation.
    local hitchV = makeMaintVehicle(
        {hydraulicsEnabled = true, hasThreePointHitch = true, hitchLubricationEnabled = true},
        {hitch = 0.1},
        {componentIds = {"threePointHitch", "ptoDriveShaft"}, hasPto = true}
    )
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), false,
        "low hitch grease in idle triggers no maintenance violation")
    hitchV.spec_AdvancedDamageSystem.isPtoActive = true
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), true,
        "low hitch grease with active PTO triggers maintenance violation")

    -- Loader grease: low level while idle -> no violation; while loader active -> violation.
    local loaderV = makeMaintVehicle(
        {hydraulicsEnabled = true, hasWorkEquipment = true, loaderEquipmentLubricationEnabled = true},
        {loader = 0.1},
        {componentIds = {"workEquipmentPinsBushings"}, loaderSinceBoomMovedSeconds = 999}
    )
    equal(ADS_Consumables.hasMaintenanceViolation(loaderV), false,
        "low loader grease in idle triggers no maintenance violation")
    loaderV.spec_AdvancedDamageSystem.loaderSinceBoomMovedSeconds = 5
    equal(ADS_Consumables.hasMaintenanceViolation(loaderV), true,
        "low loader grease while loader is active triggers maintenance violation")

    -- Work unit grease: low level while harvest drive off -> no violation; when drive on -> violation.
    local harvestV = makeMaintVehicle(
        {
            workUnitLubricationEnabled = true,
            harvestProfile = {id = "grain", components = {harvestDrive = true}}
        },
        {workUnit = 0.1},
        {componentIds = {"harvestDrive"}}
    )
    equal(ADS_Consumables.hasMaintenanceViolation(harvestV), false,
        "low work unit grease with harvest drive off triggers no maintenance violation")
    harvestV.spec_AdvancedDamageSystem.harvestState.isDriveActive = true
    equal(ADS_Consumables.hasMaintenanceViolation(harvestV), true,
        "low work unit grease with harvest drive on triggers maintenance violation")
end

print("ADS_IdleFactorWearTest: " .. checks .. " checks passed")
