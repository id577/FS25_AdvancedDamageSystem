ADS_Factors = ADS_Factors or {}

local M = ADS_Factors

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.FRAME_VERSION = 1
M.MAX_INTENSITY = 8.0

M.DEFINITIONS = {
    { id = "engineLubricationDeficit",              abbreviation = "eLub",    group = "engine" },
    { id = "engineLoad",                            abbreviation = "eLoad",   group = "engine" },
    { id = "lugging",                               abbreviation = "lug",     group = "drivetrain" },
    { id = "airRestriction",                        abbreviation = "air",     group = "engine" },
    { id = "coldEngine",                            abbreviation = "eCold",   group = "engine" },
    { id = "engineOverheat",                        abbreviation = "eHot",    group = "thermal" },
    { id = "transmissionHydraulicLubricationDeficit", abbreviation = "thLub", group = "drivetrain" },
    { id = "pullOverload",                          abbreviation = "pull",    group = "drivetrain" },
    { id = "heavyTrailer",                          abbreviation = "trail",   group = "drivetrain" },
    { id = "wheelSlip",                             abbreviation = "slip",    group = "drivetrain" },
    { id = "coldTransmission",                      abbreviation = "tCold",   group = "drivetrain" },
    { id = "transmissionOverheat",                  abbreviation = "tHot",    group = "drivetrain" },
    { id = "hydraulicOperating",                    abbreviation = "hAct",    group = "hydraulics" },
    { id = "coldHydraulicOil",                      abbreviation = "hCold",   group = "hydraulics" },
    { id = "heavyLift",                             abbreviation = "lift",    group = "hydraulics" },
    { id = "vibration",                             abbreviation = "vib",     group = "chassis" },
    { id = "ptoSharpAngle",                         abbreviation = "ptoAng",  group = "drivetrain" },
    { id = "hydraulicGreaseDeficit",                abbreviation = "hGrs",    group = "hydraulics" },
    { id = "coolingDemand",                         abbreviation = "cool",    group = "cooling" },
    { id = "coolantQualityDeficit",                 abbreviation = "coolQ",   group = "cooling" },
    { id = "coldShock",                             abbreviation = "cShock",  group = "thermal" },
    { id = "electricalLoad",                        abbreviation = "elec",    group = "electrical" },
    { id = "weatherExposure",                       abbreviation = "weath",   group = "environment" },
    { id = "cranking",                              abbreviation = "crank",   group = "electrical" },
    { id = "brakeLoad",                             abbreviation = "brake",   group = "chassis" },
    { id = "steeringLoad",                          abbreviation = "steer",   group = "chassis" },
    { id = "chassisLubricationDeficit",             abbreviation = "cGrs",    group = "chassis" },
    { id = "lowFuelStarvation",                     abbreviation = "fuelLo",  group = "fuel" },
    { id = "coldFuel",                              abbreviation = "fCold",   group = "fuel" },
    { id = "idleDeposit",                           abbreviation = "idle",    group = "fuel" },
    { id = "highFuelDemand",                        abbreviation = "fuelHi",  group = "fuel" },
    { id = "fuelFilterRestriction",                 abbreviation = "fFilt",   group = "fuel" },
    { id = "wetCrop",                               abbreviation = "wet",     group = "workprocess" },
    { id = "workUnitLubricationDeficit",            abbreviation = "wGrs",    group = "workprocess" }
}

M.DEFINITIONS_BY_ID = {}
for index, definition in ipairs(M.DEFINITIONS) do
    definition.order = index
    M.DEFINITIONS_BY_ID[definition.id] = definition
end

-- ==========================================================
--                           HELPERS
-- ==========================================================

local function sanitizeNumber(value, defaultValue, minimum, maximum)
    if AdvancedDamageSystem ~= nil and AdvancedDamageSystem.sanitizeNumber ~= nil then
        return AdvancedDamageSystem.sanitizeNumber(value, defaultValue, minimum, maximum)
    end

    local result = tonumber(value)
    if result == nil or result ~= result or result == math.huge or result == -math.huge then
        result = tonumber(defaultValue) or 0
    end
    if minimum ~= nil then
        result = math.max(result, minimum)
    end
    if maximum ~= nil then
        result = math.min(result, maximum)
    end
    return result
end

local function getNestedNumber(root, firstKey, secondKey, fieldKey, defaultValue)
    local first = type(root) == "table" and root[firstKey] or nil
    local second = type(first) == "table" and first[secondKey] or nil
    local value = type(second) == "table" and second[fieldKey] or nil
    return sanitizeNumber(value, defaultValue)
end

local function quadraticAbove(value, threshold, referenceValue)
    value = sanitizeNumber(value, 0)
    threshold = sanitizeNumber(threshold, 0)
    referenceValue = sanitizeNumber(referenceValue, threshold + 1)
    if value <= threshold then
        return 0
    end

    local span = math.max(referenceValue - threshold, 0.0001)
    local ratio = (value - threshold) / span
    return ratio * ratio
end

local function quadraticBelow(value, threshold, referenceValue)
    value = sanitizeNumber(value, threshold)
    threshold = sanitizeNumber(threshold, 0)
    referenceValue = sanitizeNumber(referenceValue, threshold - 1)
    if value >= threshold then
        return 0
    end

    local span = math.max(threshold - referenceValue, 0.0001)
    local ratio = (threshold - value) / span
    return ratio * ratio
end

local function approach(currentValue, targetValue, delta)
    currentValue = sanitizeNumber(currentValue, 0, 0)
    targetValue = sanitizeNumber(targetValue, 0, 0)
    delta = sanitizeNumber(delta, 0, 0)

    if currentValue < targetValue then
        return math.min(currentValue + delta, targetValue)
    end
    return math.max(currentValue - delta, targetValue)
end

local function setFactor(frame, factorId, value)
    frame.values[factorId] = math.clamp(
        sanitizeNumber(value, 0, 0),
        0,
        M.MAX_INTENSITY
    )
end

local function cacheTransmissionType(vehicle, transmissionType)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec ~= nil then
        spec.cachedTransmissionType = transmissionType
    end
    return transmissionType
end

local function getTransmissionName(vehicle)
    if vehicle == nil then
        return nil
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec ~= nil and spec.isTransmissionNameResolved then
        return spec.cachedTransmissionName
    end

    local motorConfigIndex = vehicle.configurations ~= nil
        and math.max(sanitizeNumber(vehicle.configurations.motor, 1, 1), 1)
        or 1
    local storeItem = g_storeManager ~= nil and vehicle.configFileName ~= nil
        and g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        or nil
    local transmissionName = storeItem ~= nil and storeItem.specs ~= nil
        and type(storeItem.specs.transmission) == "table"
        and (storeItem.specs.transmission[motorConfigIndex] or storeItem.specs.transmission[1])
        or nil

    if transmissionName == nil and vehicle.xmlFile ~= nil
        and vehicle.xmlFile.getValue ~= nil and vehicle.xmlFile.hasProperty ~= nil then
        local key = string.format(
            "vehicle.motorized.motorConfigurations.motorConfiguration(%d).transmission#name",
            motorConfigIndex - 1
        )
        if vehicle.xmlFile:hasProperty(key) then
            transmissionName = vehicle.xmlFile:getValue(key)
        end
    end

    if transmissionName ~= nil then
        transmissionName = tostring(transmissionName)
    end
    if spec ~= nil then
        spec.cachedTransmissionName = transmissionName
        spec.isTransmissionNameResolved = true
    end
    return transmissionName
end

local function getTransmissionType(vehicle)
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES or {}
    if vehicle == nil or vehicle.getMotor == nil then
        return transmissionTypes.UNKNOWN or "unknown"
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec ~= nil and spec.cachedTransmissionType ~= nil then
        return spec.cachedTransmissionType
    end

    local motor = vehicle:getMotor()
    if motor == nil then
        return cacheTransmissionType(vehicle, transmissionTypes.UNKNOWN or "unknown")
    end

    local transmissionName = getTransmissionName(vehicle)
    if transmissionName ~= nil then
        local normalizedName = string.lower(transmissionName)
        if string.find(normalizedName, "manual", 1, true) ~= nil
            and (string.find(normalizedName, "powershift", 1, true) ~= nil
                or string.find(normalizedName, "power shift", 1, true) ~= nil) then
            return cacheTransmissionType(vehicle, transmissionTypes.MANUAL_POWERSHIFT)
        elseif string.find(normalizedName, "powershift", 1, true) ~= nil
            or string.find(normalizedName, "power shift", 1, true) ~= nil then
            return cacheTransmissionType(vehicle, transmissionTypes.POWERSHIFT)
        elseif string.find(normalizedName, "variable", 1, true) ~= nil
            or string.find(normalizedName, "cvt", 1, true) ~= nil then
            return cacheTransmissionType(vehicle, transmissionTypes.VARIABLE)
        elseif string.find(normalizedName, "automatic", 1, true) ~= nil
            or string.find(normalizedName, "auto", 1, true) ~= nil then
            return cacheTransmissionType(vehicle, transmissionTypes.AUTOMATIC)
        elseif string.find(normalizedName, "manual", 1, true) ~= nil then
            return cacheTransmissionType(vehicle, transmissionTypes.MANUAL)
        end
    end

    local transmissionTypeEnum = VehicleMotor ~= nil and VehicleMotor.TRANSMISSION_TYPE or nil
    if transmissionTypeEnum ~= nil and (
            motor.gearType == transmissionTypeEnum.POWERSHIFT
            or motor.groupType == transmissionTypeEnum.POWERSHIFT
        ) then
        if motor.forwardGears ~= nil or motor.backwardGears ~= nil then
            return cacheTransmissionType(vehicle, transmissionTypes.MANUAL_POWERSHIFT)
        end
        return cacheTransmissionType(vehicle, transmissionTypes.POWERSHIFT)
    end

    if AdvancedDamageSystem.hasCVTTransmission ~= nil
        and AdvancedDamageSystem.hasCVTTransmission(vehicle) then
        return cacheTransmissionType(vehicle, transmissionTypes.VARIABLE)
    end
    if motor.forwardGears ~= nil or motor.backwardGears ~= nil then
        return cacheTransmissionType(vehicle, transmissionTypes.MANUAL)
    end
    return cacheTransmissionType(vehicle, transmissionTypes.UNKNOWN or "unknown")
end

local function getTransmissionLubricationReference(vehicle)
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES or {}
    local transmissionType = getTransmissionType(vehicle)

    if transmissionType == transmissionTypes.MANUAL then
        return 1.00
    elseif transmissionType == transmissionTypes.MANUAL_POWERSHIFT then
        return 1.15
    elseif transmissionType == transmissionTypes.AUTOMATIC then
        return 1.25
    elseif transmissionType == transmissionTypes.POWERSHIFT then
        return 1.35
    elseif transmissionType == transmissionTypes.VARIABLE or transmissionType == transmissionTypes.CVT then
        return 1.50
    end

    return 1.15
end

local function getWeatherIntensity(spec)
    if spec.isUnderRoof == true or ADS_Main == nil then
        return 0
    end

    local weatherType = ADS_Main.currentWeather
    if WeatherType ~= nil and weatherType == WeatherType.RAIN then
        return 1.0
    elseif WeatherType ~= nil and weatherType == WeatherType.SNOW then
        return 0.75
    elseif WeatherType ~= nil and (
            (WeatherType.HAIL ~= nil and weatherType == WeatherType.HAIL)
            or (WeatherType.HALL ~= nil and weatherType == WeatherType.HALL)
        ) then
        return 1.25
    end

    return 0
end

local function getElectricalLoad(vehicle)
    if vehicle == nil or vehicle.spec_lights == nil or vehicle.getLightsTypesMask == nil then
        return 0
    end

    local lightsSpec = vehicle.spec_lights
    local lightsMask = sanitizeNumber(vehicle:getLightsTypesMask(), 0, 0)
    local maxLightStateMask = sanitizeNumber(lightsSpec.maxLightStateMask, 0, 0)
    local activeMainLightsMask = lightsMask

    if maxLightStateMask > 0 and bitAND ~= nil then
        activeMainLightsMask = bitAND(lightsMask, maxLightStateMask)
    end

    return activeMainLightsMask > 0 and 1.0 or 0
end

local function createEmptyValues()
    local values = {}
    for _, definition in ipairs(M.DEFINITIONS) do
        values[definition.id] = 0
    end
    return values
end

local function createRuntimeState()
    return {
        pullOverloadTimer = 0,
        hydraulicOperatingTimer = 0,
        crankingTimer = 0
    }
end

local function ensureRuntimeState(spec)
    if type(spec.factorRuntime) ~= "table" then
        spec.factorRuntime = createRuntimeState()
    end

    spec.factorRuntime.pullOverloadTimer = sanitizeNumber(spec.factorRuntime.pullOverloadTimer, 0, 0, 3600)
    spec.factorRuntime.hydraulicOperatingTimer = sanitizeNumber(spec.factorRuntime.hydraulicOperatingTimer, 0, 0, 3600)
    spec.factorRuntime.crankingTimer = sanitizeNumber(spec.factorRuntime.crankingTimer, 0, 0, 60)
    return spec.factorRuntime
end

local function buildContext(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local motorLoad = vehicle.getMotorLoadPercentage ~= nil and sanitizeNumber(vehicle:getMotorLoadPercentage(), 0, 0, 2) or 0
    local dynamicMotorLoad = sanitizeNumber(spec.dynamicMotorLoad, motorLoad, 0, 2)
    local lastRpm = motor ~= nil and motor.getLastModulatedMotorRpm ~= nil
        and sanitizeNumber(motor:getLastModulatedMotorRpm(), 0, 0)
        or 0
    local maxRpm = motor ~= nil and sanitizeNumber(motor.maxRpm, 0, 0) or 0
    local rpmRatio = maxRpm > 0 and lastRpm / maxRpm or 0
    local brakeState = spec.chassisBrakeState or {}
    local fuelState = spec.fuelState or {}
    local vibState = spec.chassisVibState or {}
    local steerState = spec.chassisSteerState or {}
    local capabilities = spec.adsVehicleCapabilities or {}
    local isTruck = AdvancedDamageSystem.getVehicleCapability ~= nil
        and AdvancedDamageSystem.getVehicleCapability(vehicle, "usesTruckMassModel") == true
    local trailerMass = sanitizeNumber(brakeState.trailerMass, 0, 0)
    local hpTrailerMassRatio = sanitizeNumber(brakeState.hpTrailerMassRatio or brakeState.hpMassRatio, 100, 0)
    local hpGrossMassRatio = sanitizeNumber(brakeState.hpGrossMassRatio, 100, 0)

    return {
        dtSeconds = sanitizeNumber(dt, 0, 0) / 1000,
        isMotorStarted = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true,
        isElectric = capabilities.isElectricVehicle == true,
        isAIActive = vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true,
        isTruck = isTruck,
        motorLoad = motorLoad,
        dynamicMotorLoad = dynamicMotorLoad,
        rpmRatio = rpmRatio,
        speed = vehicle.getLastSpeed ~= nil and sanitizeNumber(vehicle:getLastSpeed(), 0, 0) or 0,
        totalMass = vehicle.getTotalMass ~= nil and sanitizeNumber(vehicle:getTotalMass(true), 0, 0) or 0,
        trailerMass = trailerMass,
        hpMassRatio = isTruck and hpGrossMassRatio or hpTrailerMassRatio,
        engineTemperature = sanitizeNumber(spec.engineTemperature, 20, -100, 250),
        transmissionTemperature = sanitizeNumber(spec.transmissionTemperature, 20, -100, 250),
        thermostatState = sanitizeNumber(spec.thermostatState, 0, 0, 2),
        engineLubricationLevel = sanitizeNumber(spec.engineLubricationLevel, 1, 0, 1),
        transmissionHydraulicLubricationLevel = sanitizeNumber(spec.transmissionHydraulicLubricationLevel, 1, 0, 1),
        engineAirSupplyLevel = sanitizeNumber(spec.engineAirSupplyLevel, 1, 0, 1),
        coolantQuality = getNestedNumber(spec, "consumables", "coolant", "quality", 1),
        fuelFilterClogging = getNestedNumber(spec, "consumables", "fuelFilter", "clogging", 0),
        loaderLubricationLevel = getNestedNumber(spec, "consumables", "loaderLubrication", "level", 1),
        hitchLubricationLevel = getNestedNumber(spec, "consumables", "hitchLubrication", "level", 1),
        chassisLubricationLevel = getNestedNumber(spec, "consumables", "chassisLubrication", "level", 1),
        workUnitLubricationLevel = getNestedNumber(spec, "consumables", "workUnitLubrication", "level", 1),
        wheelSlipIntensity = sanitizeNumber(spec.wheelSlipIntensity, 0, 0),
        groundFrictionCoefficient = sanitizeNumber(spec.avgTireGroundFrictionCoeff, 0, 0),
        isImplementOperating = spec.isImplementOperating == true,
        isImplementLifted = spec.isImplementLifted == true,
        liftedMass = sanitizeNumber(spec.liftedMass, 0, 0),
        operatingMass = sanitizeNumber(spec.operatingMass, 0, 0),
        isPtoActive = spec.isPtoActive == true,
        hasConnectedPto = spec.hasConnectedPto == true,
        ptoAngleDeg = sanitizeNumber(spec.maxConnectedPtoAngleDeg, 0, 0),
        isCranking = spec.isCranking == true,
        vibration = sanitizeNumber(vibState.smoothed, 0, 0),
        vibrationFieldMultiplier = sanitizeNumber(vibState.fieldMultiplier, 1, 0),
        brakePedal = sanitizeNumber(brakeState.pedal, 0, 0, 1),
        isBraking = brakeState.isBraking == true,
        steeringLowSpeedActive = steerState.isLowSpeedActive == true,
        steeringGroundContact = sanitizeNumber(steerState.groundContact, 0, 0),
        steeringMoving = steerState.isMoving == true,
        steeringRateFactor = sanitizeNumber(steerState.rateFactor, 0, 0),
        fuelLevel = sanitizeNumber(fuelState.level, 0, 0, 1),
        fuelUsageRatio = sanitizeNumber(fuelState.currentUsageRatio, 0, 0),
        fuelTemperature = sanitizeNumber(fuelState.temperature, 20, -100, 150),
        fuelIdleTimer = sanitizeNumber(fuelState.idleTimer, 0, 0),
        isTurnedOn = vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn() == true,
        isHarvesting = spec.isHarvesting == true,
        weatherIntensity = getWeatherIntensity(spec),
        electricalLoad = getElectricalLoad(vehicle),
        capabilities = capabilities
    }
end

-- ==========================================================
--                       STATE LIFECYCLE
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    spec.factorRuntime = createRuntimeState()
    spec.factorFrame = {
        version = M.FRAME_VERSION,
        generation = 0,
        dt = 0,
        values = createEmptyValues()
    }
end

function M.registerSavegameSchema(schema, baseKey)
    schema:register(XMLValueType.STRING, baseKey .. "#factorRuntime", "Persistent runtime state of operating factors")
end

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    xmlFile:setValue(key .. "#factorRuntime", ADS_Utils.serializeNumericMap(ensureRuntimeState(spec)))
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    local loaded = ADS_Utils.deserializeNumericMap(xmlFile:getValue(key .. "#factorRuntime", ""))
    local runtime = ensureRuntimeState(spec)
    for runtimeKey, value in pairs(loaded) do
        if runtime[runtimeKey] ~= nil then
            runtime[runtimeKey] = sanitizeNumber(value, runtime[runtimeKey], 0)
        end
    end
    ensureRuntimeState(spec)
end

-- ==========================================================
--                      RUNTIME FACTORS
-- ==========================================================

local function updatePullOverloadRuntime(runtime, context, C)
    local targetTimer = 0
    local threshold = sanitizeNumber(C.PULL_OVERLOAD_THRESHOLD, 0.85)
    if context.isMotorStarted and not context.isElectric
        and context.speed > 0.5 and context.dynamicMotorLoad >= threshold then
        local timerMax = sanitizeNumber(C.PULL_OVERLOAD_TIMER_MAX_EFFECT, 90, 1)
        local timerMid = sanitizeNumber(C.PULL_OVERLOAD_TIMER_THRESHOLD, 60, 0, timerMax)
        local timerMin = math.max(timerMid - (timerMax - timerMid), 0)
        local loadRatio = math.clamp((context.dynamicMotorLoad - threshold) / math.max(1.15 - threshold, 0.001), 0, 1)
        targetTimer = timerMin + (timerMax - timerMin) * loadRatio
    end

    runtime.pullOverloadTimer = approach(runtime.pullOverloadTimer, targetTimer, context.dtSeconds)
end

local function updateHydraulicOperatingRuntime(runtime, context)
    if context.isMotorStarted and context.isImplementOperating then
        runtime.hydraulicOperatingTimer = math.min(runtime.hydraulicOperatingTimer + context.dtSeconds, 30)
    elseif not context.isImplementOperating then
        runtime.hydraulicOperatingTimer = math.max(runtime.hydraulicOperatingTimer - context.dtSeconds / 3, 0)
    end
end

local function updateCrankingRuntime(runtime, context)
    if not context.isElectric and context.isCranking then
        runtime.crankingTimer = math.min(runtime.crankingTimer + context.dtSeconds, 10)
    else
        runtime.crankingTimer = math.max(runtime.crankingTimer - context.dtSeconds / 100, 0)
    end
end

-- ==========================================================
--                       ENGINE FACTORS
-- ==========================================================

local function evaluateEngineFactors(frame, context)
    local C = ADS_Config.WEAR.ENGINE_FACTOR_DATA
    if not context.isMotorStarted or context.isElectric then
        return
    end

    local lubricationDeficit = quadraticBelow(
        context.engineLubricationLevel,
        sanitizeNumber(C.MOTOR_LUBRICATION_THRESHOLD, 0.5),
        0
    )
    setFactor(frame, "engineLubricationDeficit", lubricationDeficit * context.dynamicMotorLoad)

    setFactor(frame, "engineLoad", quadraticAbove(
        context.dynamicMotorLoad,
        sanitizeNumber(C.MOTOR_OVERLOADED_THRESHOLD, 0.85),
        sanitizeNumber(C.MOTOR_OVERLOADED_MAX_EFFECT, 1.05)
    ))

    if context.speed > 0.5
        and context.dynamicMotorLoad > sanitizeNumber(C.LUGGING_MOTORLOAD_THRESHOLD, 0.8)
        and context.rpmRatio < sanitizeNumber(C.LUGGING_RPM_THRESHOLD, 0.6) then
        local minDiff = math.clamp(
            sanitizeNumber(C.LUGGING_MOTORLOAD_THRESHOLD, 0.8) - sanitizeNumber(C.LUGGING_RPM_THRESHOLD, 0.6),
            0,
            0.6
        )
        local currentDiff = math.clamp(context.dynamicMotorLoad - context.rpmRatio, 0, 1)
        local aiMultiplier = context.isAIActive and 0.5 or 1.0
        setFactor(frame, "lugging", quadraticAbove(currentDiff, minDiff, 0.6) * aiMultiplier)
    end

    local airDeficit = quadraticBelow(
        context.engineAirSupplyLevel,
        sanitizeNumber(C.AIR_SUPPLY_THRESHOLD, 0.5),
        0
    )
    setFactor(frame, "airRestriction", airDeficit * context.dynamicMotorLoad)

    if not context.isAIActive and context.rpmRatio > sanitizeNumber(C.COLD_MOTOR_RPM_THRESHOLD, 0.5) then
        local coldSeverity = quadraticBelow(
            context.engineTemperature,
            sanitizeNumber(C.COLD_MOTOR_TEMP_THRESHOLD, 50),
            -20
        )
        local rpmInfluence = quadraticAbove(
            context.rpmRatio,
            sanitizeNumber(C.COLD_MOTOR_RPM_THRESHOLD, 0.5),
            1.0
        )
        setFactor(frame, "coldEngine", coldSeverity * rpmInfluence)
    end

    if context.motorLoad > 0.3 then
        local heatSeverity = quadraticAbove(
            context.engineTemperature,
            sanitizeNumber(C.OVERHEAT_MOTOR_THRESHOLD, 95),
            120
        )
        local loadInfluence = quadraticAbove(context.motorLoad, 0.3, 1.0)
        setFactor(frame, "engineOverheat", heatSeverity * loadInfluence)
    end
end

-- ==========================================================
--                    TRANSMISSION FACTORS
-- ==========================================================

local function evaluateTransmissionFactors(frame, context, runtime, vehicle)
    local C = ADS_Config.WEAR.TRANSMISSION_FACTOR_DATA
    if not context.isMotorStarted or context.isElectric then
        return
    end

    local lubricationDeficit = quadraticBelow(
        context.transmissionHydraulicLubricationLevel,
        sanitizeNumber(C.LUBRICATION_THRESHOLD, 0.75),
        0
    )
    setFactor(
        frame,
        "transmissionHydraulicLubricationDeficit",
        lubricationDeficit * context.dynamicMotorLoad * getTransmissionLubricationReference(vehicle)
    )

    local timerMax = sanitizeNumber(C.PULL_OVERLOAD_TIMER_MAX_EFFECT, 90, 1)
    local timerSeverity = runtime.pullOverloadTimer / timerMax
    setFactor(frame, "pullOverload", timerSeverity * context.dynamicMotorLoad)

    local massThreshold = context.isTruck
        and sanitizeNumber(C.HEAVY_TRAILER_TRUCK_MASS_RATIO_THRESHOLD, 6)
        or sanitizeNumber(C.HEAVY_TRAILER_MASS_RATIO_THRESHOLD, 10)
    local massReference = context.isTruck
        and sanitizeNumber(C.HEAVY_TRAILER_TRUCK_MASS_RATIO_FULL_EFFECT, 3)
        or sanitizeNumber(C.HEAVY_TRAILER_MASS_RATIO_FULL_EFFECT, 5)
    local loadThreshold = sanitizeNumber(C.HEAVY_TRAILER_MOTORLOAD_THRESHOLD, 0.7)
    if context.trailerMass > 0.1 and context.speed > 0.5
        and context.hpMassRatio < massThreshold and context.motorLoad > loadThreshold then
        local massSeverity = quadraticBelow(context.hpMassRatio, massThreshold, massReference)
        local loadSeverity = quadraticAbove(context.motorLoad, loadThreshold, 1.0)
        setFactor(frame, "heavyTrailer", massSeverity * loadSeverity)
    end

    if context.speed < 20 and context.motorLoad > 0.5 then
        local slipSeverity = quadraticAbove(
            context.wheelSlipIntensity,
            sanitizeNumber(C.WHEEL_SLIP_THRESHOLD, 0.05),
            0.35
        )
        setFactor(
            frame,
            "wheelSlip",
            slipSeverity * context.groundFrictionCoefficient * context.groundFrictionCoefficient * context.motorLoad
        )
    end

    if not context.isAIActive and context.rpmRatio > 0.75 then
        local coldSeverity = quadraticBelow(
            context.transmissionTemperature,
            sanitizeNumber(C.COLD_TRANSMISSION_THRESHOLD, 45),
            -20
        )
        local rpmInfluence = quadraticAbove(context.rpmRatio, 0.5, 1.0)
        setFactor(frame, "coldTransmission", coldSeverity * rpmInfluence)
    end

    if context.motorLoad > 0.3 then
        local heatSeverity = quadraticAbove(
            context.transmissionTemperature,
            sanitizeNumber(C.OVERHEAT_TRANSMISSION_THRESHOLD, 95),
            120
        )
        local rpmInfluence = quadraticAbove(context.rpmRatio, 0.5, 1.0)
        setFactor(frame, "transmissionOverheat", heatSeverity * rpmInfluence)
    end
end

-- ==========================================================
--                      HYDRAULIC FACTORS
-- ==========================================================

local function evaluateHydraulicFactors(frame, context, runtime)
    local C = ADS_Config.WEAR.HYDRAULICS_FACTOR_DATA
    if not context.isMotorStarted then
        return
    end

    local operatingMassRatio = context.totalMass > 0 and context.operatingMass / context.totalMass or 0
    local liftedMassRatio = context.totalMass > 0 and context.liftedMass / context.totalMass or 0

    if context.isImplementOperating then
        local operatingSeverity = quadraticAbove(
            operatingMassRatio,
            sanitizeNumber(C.OPERATING_FACTOR_THRESHOLD, 0.3),
            1.0
        )
        local durationInfluence = 0.5 + 0.5 * math.clamp(runtime.hydraulicOperatingTimer / 10, 0, 1)
        setFactor(frame, "hydraulicOperating", operatingSeverity * durationInfluence)

        local coldSeverity = quadraticBelow(
            context.engineTemperature,
            sanitizeNumber(C.COLD_OIL_THRESHOLD, 30),
            -20
        )
        setFactor(frame, "coldHydraulicOil", coldSeverity * (1 + math.min(operatingMassRatio, 1)))
    end

    setFactor(frame, "heavyLift", quadraticAbove(
        liftedMassRatio,
        sanitizeNumber(C.HEAVY_LIFT_FACTOR_THRESHOLD, 0.6),
        1.2
    ))

    if context.isPtoActive and context.hasConnectedPto
        and context.capabilities.ptoSharpAngleWearEnabled == true then
        local angleThreshold = sanitizeNumber(C.PTO_SHARP_ANGLE_FACTOR_THRESHOLD, 30)
        if angleThreshold <= (2 * math.pi + 0.001) then
            angleThreshold = math.deg(angleThreshold)
        end
        setFactor(frame, "ptoSharpAngle", quadraticAbove(context.ptoAngleDeg, angleThreshold, 50))
    end

    local lubricationLevel = 1
    local hasLubricationPoint = false
    if context.capabilities.loaderEquipmentLubricationEnabled == true then
        lubricationLevel = math.min(lubricationLevel, context.loaderLubricationLevel)
        hasLubricationPoint = true
    end
    if context.capabilities.hitchLubricationEnabled == true then
        lubricationLevel = math.min(lubricationLevel, context.hitchLubricationLevel)
        hasLubricationPoint = true
    end
    if hasLubricationPoint then
        setFactor(frame, "hydraulicGreaseDeficit", quadraticBelow(lubricationLevel, 0.5, 0))
    end
end

-- ==========================================================
--                 COOLING AND ELECTRICAL FACTORS
-- ==========================================================

local function evaluateCoolingFactors(frame, context)
    local C = ADS_Config.WEAR.COOLING_FACTOR_DATA
    if context.isMotorStarted and not context.isElectric then
        setFactor(frame, "coolingDemand", quadraticAbove(
            context.thermostatState,
            sanitizeNumber(C.HIGH_COOLING_FACTOR_THRESHOLD, 0.85),
            1.0
        ))

        setFactor(frame, "coolantQualityDeficit", quadraticBelow(
            context.coolantQuality,
            sanitizeNumber(C.COOLANT_QUALITY_FACTOR_THRESHOLD, 0.5),
            0
        ))

        if not context.isAIActive and context.rpmRatio > 0.75 then
            local coldSeverity = quadraticBelow(
                context.engineTemperature,
                sanitizeNumber(C.COLD_SHOCK_FACTOR_THRESHOLD, 50),
                -20
            )
            local rpmInfluence = quadraticAbove(context.rpmRatio, 0.75, 1.0)
            setFactor(frame, "coldShock", coldSeverity * rpmInfluence)
        end
    end
end

local function evaluateElectricalFactors(frame, context, runtime)
    setFactor(frame, "electricalLoad", context.electricalLoad)
    setFactor(frame, "weatherExposure", context.weatherIntensity)

    if context.isCranking and runtime.crankingTimer > 0 then
        local durationRatio = runtime.crankingTimer / 3.5
        setFactor(frame, "cranking", durationRatio * durationRatio)
    end
end

-- ==========================================================
--                       CHASSIS FACTORS
-- ==========================================================

local function evaluateChassisFactors(frame, context)
    local C = ADS_Config.WEAR.CHASSIS_FACTOR_DATA
    if not context.isMotorStarted then
        return
    end

    local vibrationThreshold = sanitizeNumber(C.VIB_FACTOR_THRESHOLD, 0.08)
    local vibrationReference = math.max(sanitizeNumber(C.VIB_FACTOR_MAX_SIGNAL, 0.36), vibrationThreshold + 0.001)
    setFactor(
        frame,
        "vibration",
        quadraticAbove(context.vibration, vibrationThreshold, vibrationReference) * context.vibrationFieldMultiplier
    )

    local massThreshold = context.isTruck
        and sanitizeNumber(C.BRAKE_MASS_TRUCK_RATIO_THRESHOLD, 6)
        or sanitizeNumber(C.BRAKE_MASS_RATIO_THRESHOLD, 10)
    local massReference = context.isTruck
        and sanitizeNumber(C.BRAKE_MASS_TRUCK_RATIO_FULL_EFFECT, 3)
        or sanitizeNumber(C.BRAKE_MASS_RATIO_FULL_EFFECT, 5)
    if context.trailerMass > 0.1 and context.isBraking
        and context.speed > sanitizeNumber(C.BRAKE_MASS_SPEED_THRESHOLD, 2)
        and context.hpMassRatio < massThreshold then
        local massSeverity = quadraticBelow(context.hpMassRatio, massThreshold, massReference)
        setFactor(frame, "brakeLoad", massSeverity * context.brakePedal)
    end

    local steeringSpeedThreshold = sanitizeNumber(C.STEER_LOAD_SPEED_THRESHOLD, 4, 0)
    if steeringSpeedThreshold > 0 and context.steeringLowSpeedActive
        and context.steeringGroundContact > 0 and context.steeringMoving then
        local lowSpeedSeverity = quadraticBelow(context.speed, steeringSpeedThreshold, 0)
        setFactor(
            frame,
            "steeringLoad",
            lowSpeedSeverity
                * context.steeringRateFactor
                * context.groundFrictionCoefficient
                * context.groundFrictionCoefficient
        )
    end

    if context.capabilities.frontAxleSteeringLubricationEnabled == true then
        setFactor(frame, "chassisLubricationDeficit", quadraticBelow(context.chassisLubricationLevel, 0.5, 0))
    end
end

-- ==========================================================
--                         FUEL FACTORS
-- ==========================================================

local function evaluateFuelFactors(frame, context)
    local C = ADS_Config.WEAR.FUEL_FACTOR_DATA
    if not context.isMotorStarted or context.isElectric then
        return
    end

    local lowFuelSeverity = quadraticBelow(
        context.fuelLevel,
        sanitizeNumber(C.LOW_FUEL_THRESHOLD, 0.2),
        0
    )
    local lowFuelLoadInfluence = 1 + quadraticAbove(context.motorLoad, 0.7, 1.0)
    setFactor(frame, "lowFuelStarvation", lowFuelSeverity * lowFuelLoadInfluence)

    if context.motorLoad > 0.5 then
        local coldFuelSeverity = quadraticBelow(
            context.fuelTemperature,
            sanitizeNumber(C.COLD_FUEL_THRESHOLD, 20),
            -30
        )
        local loadInfluence = quadraticAbove(context.motorLoad, 0.5, 1.0)
        setFactor(frame, "coldFuel", coldFuelSeverity * loadInfluence)
    end

    setFactor(frame, "idleDeposit", quadraticAbove(
        context.fuelIdleTimer,
        sanitizeNumber(C.IDLE_DEPOSIT_FACTOR_TIMER_THRESHOLD, 60),
        sanitizeNumber(C.IDLE_DEPOSIT_FACTOR_MAX_TIMER, 360)
    ))

    setFactor(frame, "highFuelDemand", quadraticAbove(
        context.fuelUsageRatio,
        sanitizeNumber(C.HIGH_PRESSURE_FACTOR_THRESHOLD, 0.8),
        1.0
    ))

    setFactor(frame, "fuelFilterRestriction", quadraticAbove(
        context.fuelFilterClogging,
        sanitizeNumber(C.FUEL_FILTER_FACTOR_THRESHOLD, 0.5),
        1.0
    ))
end

-- ==========================================================
--                    WORK PROCESS FACTORS
-- ==========================================================

local function evaluateWorkProcessFactors(frame, context)
    if not context.isMotorStarted or context.isElectric or not context.isTurnedOn then
        return
    end

    if context.isHarvesting and context.weatherIntensity > 0 then
        setFactor(frame, "wetCrop", context.weatherIntensity)
    end

    if context.capabilities.workUnitLubricationEnabled == true then
        setFactor(frame, "workUnitLubricationDeficit", quadraticBelow(context.workUnitLubricationLevel, 0.5, 0))
    end
end

-- ==========================================================
--                           UPDATE
-- ==========================================================

function M.update(vehicle, dt)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isServer or vehicle:getIsADSExcluded() then
        return spec ~= nil and spec.factorFrame or nil
    end

    local runtime = ensureRuntimeState(spec)
    local context = buildContext(vehicle, dt)
    local frame = {
        version = M.FRAME_VERSION,
        generation = sanitizeNumber(spec.factorFrame ~= nil and spec.factorFrame.generation or 0, 0, 0) + 1,
        dt = sanitizeNumber(dt, 0, 0),
        values = createEmptyValues()
    }

    updatePullOverloadRuntime(runtime, context, ADS_Config.WEAR.TRANSMISSION_FACTOR_DATA)
    updateHydraulicOperatingRuntime(runtime, context)
    updateCrankingRuntime(runtime, context)

    evaluateEngineFactors(frame, context)
    evaluateTransmissionFactors(frame, context, runtime, vehicle)
    evaluateHydraulicFactors(frame, context, runtime)
    evaluateCoolingFactors(frame, context)
    evaluateElectricalFactors(frame, context, runtime)
    evaluateChassisFactors(frame, context)
    evaluateFuelFactors(frame, context)
    evaluateWorkProcessFactors(frame, context)

    spec.factorFrame = frame
    return frame
end

-- ==========================================================
--                           GETTERS
-- ==========================================================

function M.getFrame(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.factorFrame or nil
end

function M.get(vehicle, factorId)
    local frame = M.getFrame(vehicle)
    return frame ~= nil and frame.values ~= nil and sanitizeNumber(frame.values[factorId], 0, 0) or 0
end

function M.getDisplayEntries(vehicle)
    local frame = M.getFrame(vehicle)
    local entries = {}
    for _, definition in ipairs(M.DEFINITIONS) do
        table.insert(entries, {
            id = definition.id,
            abbreviation = definition.abbreviation,
            group = definition.group,
            intensity = frame ~= nil and frame.values ~= nil
                and sanitizeNumber(frame.values[definition.id], 0, 0)
                or 0
        })
    end
    return entries
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "updateFactors", M.update)
    SpecializationUtil.registerFunction(vehicleType, "getFactorIntensity", M.get)
    SpecializationUtil.registerFunction(vehicleType, "getFactorFrame", M.getFrame)
end

function M.installCompatibilityAliases()
    AdvancedDamageSystem.FACTORS = M.DEFINITIONS_BY_ID
    AdvancedDamageSystem.FACTOR_DEFINITIONS = M.DEFINITIONS
    AdvancedDamageSystem.updateFactors = M.update
    AdvancedDamageSystem.getFactorIntensity = M.get
    AdvancedDamageSystem.getFactorFrame = M.getFrame
end
