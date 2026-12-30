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

-- A diesel running up on combustion keeps the engine in its start cycle.
do
    local v = makeVehicle({motorStarted = false, componentIds = {"starterMotor"}, factors = {cranking = 1}})
    local spec = v.spec_AdvancedDamageSystem
    spec.isCranking = true
    equal(M.isComponentActive(v, "starterMotor"), true, "starter active before takeover")
    M.update(v, 250)
    assertTrue(spec.componentDebug.starterMotor.factorWearRate > 0, "starter wears while cranking")

    spec.physicalStarterReleased = true
    equal(M.isComponentActive(v, "starterMotor"), false, "starter released during diesel run-up")
    M.update(v, 250)
    equal(spec.componentDebug.starterMotor.factorWearRate, 0, "starter cranking wear stops at takeover")
end

-- 2. Hitch and PTO do NOT take factor wear or stress when idle (even with zero grease/oil).
do
    local v = makeVehicle({
        componentIds = {"threePointHitch", "hitchLiftCylinders", "ptoDriveShaft", "ptoClutch"},
        factors = {
            hitchGreaseDeficit = 1.0,
            ptoGreaseDeficit = 1.0,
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
        isPtoActive = true, speed = 10,
        implements = {
            {isHead = false, jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isLowered = false, isMoving = false}
        },
        factors = {
            hitchGreaseDeficit = 1.0,
            ptoGreaseDeficit = 1.0,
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

-- Drive both mechanisms but give just one point a deficit.
for _, key in ipairs({"hitchGreaseDeficit", "ptoGreaseDeficit"}) do
    local v = makeVehicle({componentIds = {"threePointHitch", "ptoDriveShaft", "ptoClutch", "hitchLiftCylinders"},
        speed = 10, isPtoActive = true, implements = {{jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT}},
        factors = {[key] = 1}})
    local spec = v.spec_AdvancedDamageSystem
    spec.adsVehicleCapabilities.ptoLubricationEnabled, spec.isPtoShaftActive = true, true
    M.update(v, 10000)
    local affected = key == "hitchGreaseDeficit" and "threePointHitch" or "ptoDriveShaft"
    for id, state in pairs(spec.components) do
        equal(spec.componentDebug[id].factorWearRate > 0, id == affected, key .. " wear on " .. id)
        equal(state.stress > 0, id == affected, key .. " stress on " .. id)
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
    equal(M.isComponentActive(loweredRoad, "threePointHitch"), true, "motion with a lowered implement still works its linkage")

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

    -- A stationary load works the cylinders but does not rub the pins.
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
    equal(M.isComponentActive(ownHitch, "threePointHitch"), false, "stationary lift pins")
    equal(M.isComponentActive(ownHitch, "hitchLiftCylinders"), true, "cylinders hold the load")
    ownHitch.speed = 8
    equal(M.isComponentActive(ownHitch, "threePointHitch"), true, "transport works the linkage")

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
        if s.consumables.harvestDriveLubrication then s.consumables.harvestDriveLubrication.level = greaseLevels.workUnit or 1.0 end
        s.consumables.chassisLubrication.level = greaseLevels.chassis or 1.0
        return v
    end

    -- Neither a dry hitch nor a dry shaft counts against the other one.
    local hitchV = makeMaintVehicle(
        {hydraulicsEnabled = true, hasThreePointHitch = true, hitchLubricationEnabled = true, ptoLubricationEnabled = true},
        {hitch = 0.1},
        {componentIds = {"threePointHitch", "ptoDriveShaft"}, hasPto = true}
    )
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), false,
        "low hitch grease in idle triggers no maintenance violation")
    local hs = hitchV.spec_AdvancedDamageSystem
    hs.isPtoActive, hs.isPtoShaftActive = true, true
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), false, "working shaft ignores dry hitch")
    hs.consumables.ptoLubrication.level = 0.1
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), true, "working dry shaft")
    hs.isPtoShaftActive = false
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), false, "internal PTO alone cannot work a dry shaft")
    hs.implements = {{jointTypeId = AttacherJoints.JOINTTYPE_IMPLEMENT, isMoving = true, isFrontHitch = true}}
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), false, "front lift ignores rear linkage grease")
    hs.implements[1].isFrontHitch = nil
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), true, "working dry rear lift")
    hs.consumables.hitchLubrication.level = 1
    equal(ADS_Consumables.hasMaintenanceViolation(hitchV), false, "working rear lift ignores dry shaft")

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

-- 8. Implement components: applyFactorsInIdle = false, only implementVibration stays active in TRANSPORT idle,
--    dry grease does NOT damage idle bearings/cylinders/frame, and frame entryShock stress is rebalanced.
do
    for _, id in ipairs({
        "plowShares", "subsoilerShanks", "cultivatorTines", "harrowDiscs", "rollerDrums",
        "implementToolBearings", "implementHydraulicCylinders", "implementHydraulicHoses", "implementFrame"
    }) do
        local def = M.getComponentDefinition(id)
        assertTrue(def ~= nil, id .. " definition exists")
        equal(def.applyFactorsInIdle, false, id .. " has applyFactorsInIdle = false")
        assertTrue(def.idleWearFactors ~= nil and def.idleWearFactors.implementVibration == true,
            id .. " allows implementVibration in idle")
    end

    equal(ADS_Config.COMPONENTS.IMPLEMENT_FRAME.EVENT_WEAR_FACTORS.implementEntryShock.stress, 0.0012,
        "implementFrame entryShock stress raised durability to 0.0012")
    equal(ADS_Config.COMPONENTS.IMPLEMENT_FRAME.EVENT_WEAR_FACTORS.implementEntryShock.resourceLoss, 0.00010,
        "implementFrame entryShock resourceLoss set to 0.00010")
    equal(M.getComponentDefinition("implementHydraulicCylinders").wearFactors.implementVibration, 1.5,
        "implementHydraulicCylinders vibration factor softened to 1.5")
    equal(M.getComponentDefinition("implementHydraulicHoses").wearFactors.implementVibration, 2.0,
        "implementHydraulicHoses vibration factor softened to 2.0")

    local function makeImplementVehicle(operatingMode, factors, greaseLevels)
        local impl = {
            isServer = true,
            spec_plow = {},
            spec_cultivator = {},
            spec_AdvancedDamageSystemImplement = {
                reliability = 1.0,
                maintainability = 1.0,
                operatingState = {
                    operatingMode = operatingMode,
                    componentWearMode = operatingMode == "STATIC" and "passive" or "idle",
                    hasWorkContact = operatingMode == "WORK_CONTACT",
                    hasHardSurfaceContact = false,
                    hasHydraulicMotion = operatingMode == "HYDRAULIC_MOTION"
                },
                implementCapabilities = {
                    tillageProfile = "discHarrow",
                    hasRotatingSoilBearings = true,
                    hasHydraulics = true,
                    hasHydraulicCylinders = true,
                    jointLubricationEnabled = true,
                    bearingLubricationEnabled = true
                },
                components = {
                    implementToolBearings = { resource = 1.0, stress = 0.0 },
                    implementHydraulicCylinders = { resource = 1.0, stress = 0.0 },
                    implementHydraulicHoses = { resource = 1.0, stress = 0.0 },
                    implementFrame = { resource = 1.0, stress = 0.0 }
                },
                componentDebug = {},
                consumables = {
                    implementJointLubrication = { level = greaseLevels and greaseLevels.joint or 0.0 },
                    implementBearingLubrication = { level = greaseLevels and greaseLevels.bearing or 0.0 }
                }
            },
            factors = factors or {},
            getIsADSExcluded = function() return false end,
            getLastSpeed = function() return 15 end
        }
        impl.getRootVehicle = function() return impl end
        return impl
    end

    -- 8a) TRANSPORT (idle) with dry grease ONLY (vibration = 0): zero factor wear & zero maintenance violation.
    local dryTransport = makeImplementVehicle("TRANSPORT", {
        implementBearingGreaseDeficit = 1.0,
        implementJointGreaseDeficit = 1.0,
        implementVibration = 0.0
    })
    equal(M.doesComponentApplyFactors(dryTransport, "implementToolBearings", "implementBearingGreaseDeficit"), false,
        "bearings do not apply grease deficit in TRANSPORT idle")
    equal(M.doesComponentApplyFactors(dryTransport, "implementHydraulicCylinders", "implementJointGreaseDeficit"), false,
        "cylinders do not apply grease deficit in TRANSPORT idle")
    equal(M.doesComponentApplyFactors(dryTransport, "implementToolBearings", "implementVibration"), true,
        "bearings still allow implementVibration in TRANSPORT idle")
    equal(M.update(dryTransport, 10000), true, "dry TRANSPORT implement update succeeds")
    for _, id in ipairs({ "implementToolBearings", "implementHydraulicCylinders", "implementFrame" }) do
        equal(dryTransport.spec_AdvancedDamageSystemImplement.componentDebug[id].factorWearRate, 0,
            id .. " takes zero factorWearRate from dry grease while in TRANSPORT idle")
        equal(dryTransport.spec_AdvancedDamageSystemImplement.components[id].stress, 0,
            id .. " takes zero stress from dry grease while in TRANSPORT idle")
    end
    equal(M.doesComponentApplyFactors(dryTransport, "implementHydraulicHoses", "implementVibration"), true,
        "hoses still allow implementVibration in TRANSPORT idle")

    -- 8b) TRANSPORT (idle) with vibration > 0: implementVibration DOES apply in idle.
    local vibTransport = makeImplementVehicle("TRANSPORT", {
        implementVibration = 1.0
    }, { joint = 1.0, bearing = 1.0 })
    equal(M.update(vibTransport, 10000), true, "vibration TRANSPORT implement update succeeds")
    for _, id in ipairs({
        "implementToolBearings", "implementHydraulicCylinders", "implementHydraulicHoses", "implementFrame"
    }) do
        assertTrue(vibTransport.spec_AdvancedDamageSystemImplement.componentDebug[id].factorWearRate > 0,
            id .. " still receives implementVibration wear in TRANSPORT idle")
    end

    -- 8c) Active hydraulic motion -> cylinders apply implementJointGreaseDeficit and trigger violation;
    --     active soil work -> bearings apply implementBearingGreaseDeficit and trigger violation.
    local activeHyd = makeImplementVehicle("HYDRAULIC_MOTION", {
        implementJointGreaseDeficit = 1.0
    }, { joint = 0.0, bearing = 1.0 })
    activeHyd.spec_AdvancedDamageSystemImplement.operatingState.componentWearMode = "active"
    equal(M.update(activeHyd, 10000), true, "active hydraulic motion update succeeds")
    assertTrue(activeHyd.spec_AdvancedDamageSystemImplement.componentDebug.implementHydraulicCylinders.factorWearRate > 0,
        "active cylinders take joint grease deficit wear")
    assertTrue(activeHyd.spec_AdvancedDamageSystemImplement.components.implementHydraulicCylinders.stress > 0,
        "active cylinders accumulate grease deficit stress")
    equal(M.doesComponentApplyFactors(activeHyd, "implementHydraulicCylinders", "implementJointGreaseDeficit"), true,
        "doesComponentApplyFactors enables joint grease deficit during hydraulic motion")

    local activeWork = makeImplementVehicle("WORK_CONTACT", {
        implementBearingGreaseDeficit = 1.0
    }, { joint = 1.0, bearing = 0.0 })
    activeWork.spec_AdvancedDamageSystemImplement.operatingState.componentWearMode = "active"
    equal(M.update(activeWork, 10000), true, "active soil work update succeeds")
    assertTrue(activeWork.spec_AdvancedDamageSystemImplement.componentDebug.implementToolBearings.factorWearRate > 0,
        "active bearings take bearing grease deficit wear")
    assertTrue(activeWork.spec_AdvancedDamageSystemImplement.components.implementToolBearings.stress > 0,
        "active bearings accumulate grease deficit stress")
    equal(M.doesComponentApplyFactors(activeWork, "implementToolBearings", "implementBearingGreaseDeficit"), true,
        "doesComponentApplyFactors enables bearing grease deficit during soil work")
end

print("ADS_IdleFactorWearTest: " .. checks .. " checks passed")
