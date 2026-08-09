ADS_Wear = ADS_Wear or {}

local M = ADS_Wear

-- ==========================================================
--                        FACTOR STATISTICS
-- ==========================================================

M.FACTOR_STATS_ALIASES = {
    expiredServiceFactor = "sf",
    motorLubricationFactor = "molf",
    transmissionLubricationFactor = "tlf",
    hydraulicLubricationFactor = "hylf",
    motorLoadFactor = "mlf",
    airSupplyFactor = "asf",
    coldMotorFactor = "cmf",
    hotMotorFactor = "hmf",
    pullOverloadFactor = "pof",
    heavyTrailerFactor = "htf",
    luggingFactor = "lf",
    wheelSlipFactor = "wsf",
    coldTransFactor = "ctf",
    hotTransFactor = "hotf",
    heavyLiftFactor = "hlf",
    operatingFactor = "of",
    coldOilFactor = "cof",
    sharpAngleFactor = "saf",
    highCoolingFactor = "hcf",
    coolantQualityFactor = "cqf",
    overheatFactor = "ohf",
    coldShockFactor = "csf",

    weatherExposureFactor = "wef",
    lightsFactor = "ltf",
    crankingStressFactor = "crf",

    vibFactor = "vf",
    steerLoadFactor = "slf",
    brakeMassFactor = "bmf",

    lowFuelStarvationFactor = "lff",
    coldFuelFactor = "cff",
    idleDepositFactor = "idf",
    highPressureFactor = "hpf",
    fuelFilterFactor = "fff",
    wetCropFactor = "wcf",
    lubricationFactor = "lubf",
    instantDamageFactor = "idfg"
}

local function createEmptyFactorStats(systems)
    local result = {}
    if type(systems) ~= "table" then
        return result
    end

    for systemKey, _ in pairs(systems) do
        result[systemKey] = {
            total = 0,
            stress = 0,
            _prevStress = 0,
            _avgStress = 0,
            operatingHours = -1
        }
    end

    return result
end

local function getVehicleOperatingHours(vehicle)
    if vehicle == nil then
        return 0
    end

    if vehicle.getOperatingTime ~= nil then
        local operatingTime = tonumber(vehicle:getOperatingTime())
        if operatingTime ~= nil then
            return operatingTime / (60 * 60 * 1000)
        end
    end

    if vehicle.getFormattedOperatingTime ~= nil then
        return tonumber(vehicle:getFormattedOperatingTime()) or 0
    end

    return 0
end

local function flattenFactorStats(factorStats)
    local flat = {}
    if type(factorStats) ~= "table" then
        return flat
    end

    for systemKey, stats in pairs(factorStats) do
        if type(stats) == "table" then
            for statKey, statValue in pairs(stats) do
                local numericValue = tonumber(statValue)
                if numericValue ~= nil then
                    flat[string.format("%s.%s", tostring(systemKey), tostring(statKey))] = numericValue
                end
            end
        end
    end

    return flat
end

local function applyFlattenedFactorStats(spec, flattenedMap)
    if spec == nil then
        return
    end

    if type(spec.factorStats) ~= "table" then
        spec.factorStats = {}
    end

    if type(flattenedMap) ~= "table" then
        return
    end

    for flatKey, value in pairs(flattenedMap) do
        local systemKey, statKey = string.match(tostring(flatKey), "([^%.]+)%.(.+)")
        local numericValue = tonumber(value)
        if systemKey ~= nil and statKey ~= nil and numericValue ~= nil then
            if type(spec.factorStats[systemKey]) ~= "table" then
                spec.factorStats[systemKey] = {}
            end
            spec.factorStats[systemKey][statKey] = numericValue
        end
    end
end

local function ensureFactorStats(spec, vehicle)
    if spec == nil then
        return {}
    end

    if type(spec.factorStats) ~= "table" then
        spec.factorStats = {}
    end

    for systemKey, _ in pairs(spec.systems or {}) do
        if type(spec.factorStats[systemKey]) ~= "table" then
            spec.factorStats[systemKey] = {}
        end

        local stats = spec.factorStats[systemKey]
        stats.total = tonumber(stats.total) or 0
        stats.stress = tonumber(stats.stress) or 0
        stats._prevStress = tonumber(stats._prevStress) or 0
        stats._avgStress = tonumber(stats._avgStress) or 0
        stats.operatingHours = tonumber(stats.operatingHours)
        if stats.operatingHours == nil then
            stats.operatingHours = -1
        end
    end

    return spec.factorStats
end

function M.resetFactorStatsForVehicle(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    local factorStats = ensureFactorStats(spec, vehicle)
    for _, systemStats in pairs(factorStats) do
        if type(systemStats) == "table" then
            for key, value in pairs(systemStats) do
                if key ~= "operatingHours" and tonumber(value) ~= nil then
                    systemStats[key] = 0
                end
            end
            systemStats.total = 0
            systemStats.stress = 0
            systemStats.operatingHours = getVehicleOperatingHours(vehicle)
        end
    end
end

local function getTransmissionNameFromXML(vehicle)
    if vehicle == nil then
        return nil
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec ~= nil and spec.isTransmissionNameResolved then
        return spec.cachedTransmissionName
    end

    local motorConfigIndex = 1
    if vehicle.configurations ~= nil and vehicle.configurations.motor ~= nil then
        motorConfigIndex = math.max(tonumber(vehicle.configurations.motor) or 1, 1)
    end

    local name = nil
    local storeItem = g_storeManager ~= nil and vehicle.configFileName ~= nil and g_storeManager:getItemByXMLFilename(vehicle.configFileName) or nil
    if storeItem ~= nil and storeItem.specs ~= nil and type(storeItem.specs.transmission) == "table" then
        name = storeItem.specs.transmission[motorConfigIndex] or storeItem.specs.transmission[1]
    end

    if name == nil and vehicle.xmlFile ~= nil and vehicle.xmlFile.getValue ~= nil and vehicle.xmlFile.hasProperty ~= nil then
        local key = string.format("vehicle.motorized.motorConfigurations.motorConfiguration(%d).transmission#name", motorConfigIndex - 1)
        if vehicle.xmlFile:hasProperty(key) then
            name = vehicle.xmlFile:getValue(key)
        end
    end

    if name ~= nil then
        name = tostring(name)
    end

    if spec ~= nil then
        spec.cachedTransmissionName = name
        spec.isTransmissionNameResolved = true
    end

    return name
end

local function cacheTransmissionType(vehicle, transmissionType)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec ~= nil then
        spec.cachedTransmissionType = transmissionType
    end

    return transmissionType
end

local function getTransmissionType(vehicle)
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES
    if vehicle == nil or vehicle.getMotor == nil then
        return transmissionTypes.UNKNOWN
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec ~= nil and spec.cachedTransmissionType ~= nil then
        return spec.cachedTransmissionType
    end

    local motor = vehicle:getMotor()
    if motor == nil then
        return cacheTransmissionType(vehicle, transmissionTypes.UNKNOWN)
    end

    local transmissionName = getTransmissionNameFromXML(vehicle)
    if transmissionName ~= nil then
        local normalizedName = string.lower(tostring(transmissionName))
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

    if motor.gearType == VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT
        or motor.groupType == VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT then
        if motor.forwardGears ~= nil or motor.backwardGears ~= nil then
            return cacheTransmissionType(vehicle, transmissionTypes.MANUAL_POWERSHIFT)
        end

        return cacheTransmissionType(vehicle, transmissionTypes.POWERSHIFT)
    end

    if AdvancedDamageSystem.hasCVTTransmission(vehicle) then
        return cacheTransmissionType(vehicle, transmissionTypes.VARIABLE)
    end

    if motor.forwardGears ~= nil or motor.backwardGears ~= nil then
        return cacheTransmissionType(vehicle, transmissionTypes.MANUAL)
    end

    return cacheTransmissionType(vehicle, transmissionTypes.UNKNOWN)
end

M.ensureFactorStats = ensureFactorStats
M.getVehicleOperatingHours = getVehicleOperatingHours
M.getTransmissionType = getTransmissionType
M.getTransmissionNameFromXML = getTransmissionNameFromXML

-- ==========================================================
--                        STATE FACTORIES
-- ==========================================================

local function createDefaultSystems()
    return {
        engine = { name = AdvancedDamageSystem.SYSTEMS.ENGINE, condition = 1.0, stress = 0.0, enabled = true },
        transmission = { name = AdvancedDamageSystem.SYSTEMS.TRANSMISSION, condition = 1.0, stress = 0.0, enabled = true },
        hydraulics = { name = AdvancedDamageSystem.SYSTEMS.HYDRAULICS, condition = 1.0, stress = 0.0, enabled = true },
        cooling = { name = AdvancedDamageSystem.SYSTEMS.COOLING, condition = 1.0, stress = 0.0, enabled = true },
        electrical = { name = AdvancedDamageSystem.SYSTEMS.ELECTRICAL, condition = 1.0, stress = 0.0, enabled = true },
        chassis = { name = AdvancedDamageSystem.SYSTEMS.CHASSIS, condition = 1.0, stress = 0.0, enabled = true },
        workprocess = { name = AdvancedDamageSystem.SYSTEMS.WORKPROCESS, condition = 1.0, stress = 0.0, enabled = true },
        fuel = { name = AdvancedDamageSystem.SYSTEMS.FUEL, condition = 1.0, stress = 0.0, enabled = true }
    }
end

local function createDebugData()
    return {
        service = {
            totalWearRate = 0
        },
        condition = 0,
        drivetrain = {
        },

        engine = {
            condition = 0,
            stress = 0,
            totalWearRate = 0,
            expiredServiceFactor = 0,
            motorLoadFactor = 0,
            airSupplyFactor = 0,
            coldMotorFactor = 0,
            hotMotorFactor = 0,
            breakdownProbability = 0,
            critBreakdownProbability = 0
        },

        transmission = {
            condition = 0,
            stress = 0,
            totalWearRate = 0,
            transmissionLubricationFactor = 0,
            pullOverloadFactor = 0,
            heavyTrailerFactor = 0,
            heavyTrailerMassRatio = 0,
            upHillLoadFactor = 0,
            wheelSlipFactor = 0,
            luggingFactor = 0,
            coldMotorFactor = 0,
            breakdownProbability = 0,
            critBreakdownProbability = 0,
            pullOverloadTimer = 0
        },

        hydraulics = {
            condition = 0,
            stress = 0,
            totalWearRate = 0,
            hydraulicLubricationFactor = 0,
            lubricationFactor = 0,
            greaseLubricationLevel = 1,
            heavyLiftFactor = 0,
            heavyLiftMassRatio = 0,
            operatingFactor = 0,
            vibFactor = 0,
            vibSignal = 0,
            vibRaw = 0,
            vibFieldMultiplier = 1,
            coldOilFactor = 0,
            sharpAngleFactor = 0,
            ptoSharpAngleDeg = 0,
            breakdownProbability = 0,
            critBreakdownProbability = 0
        },

        cooling = {
            condition = 0,
            stress = 0,
            totalWearRate = 0,
            coolantQualityFactor = 0,
            coolantQualityCurveFactor = 0,
            coolantQuality = 1,
            highCoolingFactor = 0,
            overheatFactor = 0,
            coldShockFactor = 0,
            breakdownProbability = 0,
            critBreakdownProbability = 0
        },

        electrical = {
            condition = 0,
            stress = 0,
            totalWearRate = 0,
            vibFactor = 0,
            vibSignal = 0,
            vibRaw = 0,
            vibFieldMultiplier = 1,
            lightsFactor = 0,
            crankingStressFactor = 0,
            overheatFactor = 0,
            breakdownProbability = 0,
            critBreakdownProbability = 0
        },

        chassis = {
            condition = 0,
            stress = 0,
            totalWearRate = 0,
            lubricationFactor = 0,
            lubricationLevel = 1,
            vibFactor = 0,
            vibSignal = 0,
            vibRaw = 0,
            vibWheelCount = 0,
            vibSpeedFactor = 0,
            vibSpeedKmh = 0,
            vibAvgDensityType = 0,
            vibFieldMultiplier = 1,
            steerLoadFactor = 0,
            steerLowSpeedFactor = 0,
            steerGroundFrictionCoeff = 0,
            steerGroundFrictionFactor = 0,
            steerGroundContact = 0,
            steerMoving = false,
            brakeMassFactor = 0,
            brakeMassRatio = 0,
            brakePedal = 0,
            parkingBrakeFactor = 0,
            parkingBrakeActive = 0,
            breakdownProbability = 0,
            critBreakdownProbability = 0
        },

        workprocess = {
            condition = 0,
            stress = 0,
            totalWearRate = 0,
            expiredServiceFactor = 0,
            wetCropFactor = 0,
            currentHarvestRatio = 1.0,
            currentHarvestPercent = 100.0,
            lastUnloadOriginalFactor = 1.0,
            lastUnloadFactor = 1.0,
            lastUnloadPercent = 100.0,
            breakdownProbability = 0,
            critBreakdownProbability = 0
        },

        fuel = {
            condition = 0,
            stress = 0,
            totalWearRate = 0,
            fuelFilterFactor = 0,
            fuelFilterCurveFactor = 0,
            fuelFilterClogging = 0,
            lowFuelStarvationFactor = 0,
            coldFuelFactor = 0,
            idleDepositFactor = 0,
            highPressureFactor = 0,
            idleTimer = 0,
            fuelLevel = 0,
            fuelTemperature = 0,
            breakdownProbability = 0,
            critBreakdownProbability = 0
        }
    }
end

-- ==========================================================
--                        STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    spec.baseServiceLevel = 1.0
    spec.baseConditionLevel = 1.0
    spec.serviceLevel = spec.baseServiceLevel
    spec.conditionLevel = spec.baseConditionLevel
    spec._prevConditionLevel = 0
    spec._allowAdsOperatingTimeWrite = false
    spec.cachedTransmissionName = nil
    spec.cachedTransmissionType = nil
    spec.isTransmissionNameResolved = false

    spec.systems = createDefaultSystems()
    spec.factorStats = createEmptyFactorStats(spec.systems)
    ensureFactorStats(spec, vehicle)

    spec.extraConditionWear = 0
    spec.extraServiceWear = 0
    spec.reliability = 1.0
    spec.maintainability = 1.0
    spec.year = 2000
    spec.debugData = createDebugData()
end

-- ==========================================================
--                        CONDITION INITIALIZATION
-- ==========================================================

local function getConditionLevelFromSellPrice(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        return 1.0
    end

    local price = StoreItemUtil.getDefaultPrice(storeItem, vehicle.configurations)
    if price == nil or price <= 0 then
        price = storeItem.price or vehicle:getPrice() or 0
    end

    local repaintPrice = Wearable.calculateRepaintPrice(price, vehicle:getWearTotalAmount())
    local repairPrice = vehicle:getRepairPrice()
    local vanillaSellPrice = Vehicle.calculateSellPrice(storeItem, vehicle.age, vehicle.operatingTime, price, repairPrice, repaintPrice)
    local adsSellPriceForCondition = vanillaSellPrice + repairPrice + (repaintPrice * 0.75)
    local targetCondition = math.clamp(adsSellPriceForCondition / price, 0.01, 1.0)
    return targetCondition
end

local function getUsedVehicleInitializationWearScale()
    local defaultSystemWear = tonumber(ADS_Config.WEAR.DEFAULT_SYSTEM_WEAR) or 0.01
    local configuredSystemWear = tonumber(ADS_Config.WEAR.BASE_SYSTEMS_WEAR)

    if defaultSystemWear <= 0 then
        return 1.0
    end

    if configuredSystemWear == nil then
        configuredSystemWear = defaultSystemWear
    end

    return math.max(configuredSystemWear, 0) / defaultSystemWear
end

local function scaleUsedVehicleCondition(referenceCondition, wearScale)
    local referenceWear = 1 - math.clamp(tonumber(referenceCondition) or 1, 0, 1)
    return math.clamp(1 - referenceWear * wearScale, 0.2, 1.0)
end

function M.initializeVehicleConditionFromVanillaPrice(vehicle, resetBreakdowns)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or spec == nil or vehicle:getIsADSExcluded() then
        return false
    end

    local damageAmount = vehicle.getDamageAmount ~= nil and vehicle:getDamageAmount() or 0
    spec.serviceLevel = math.clamp(1 - (tonumber(damageAmount) or 0), 0.001, 1.0)

    local referenceCondition = getConditionLevelFromSellPrice(vehicle)
    local wearScale = getUsedVehicleInitializationWearScale()
    local targetCondition = scaleUsedVehicleCondition(referenceCondition, wearScale)

    for _, systemData in pairs(spec.systems or {}) do
        if type(systemData) == "table" then
            local randomFactor = math.random() * 0.2 + 0.9
            local referenceSystemCondition = math.clamp(referenceCondition * randomFactor, 0.2, 1.0)
            systemData.condition = scaleUsedVehicleCondition(referenceSystemCondition, wearScale)
            systemData.stress = 0
            systemData.persistentWearRateState = 0
        end
    end

    vehicle:updateConditionLevel()
    vehicle:setDamageAmount(0.0, true)

    if resetBreakdowns then
        local operatingTime = vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or 0
        if operatingTime > 0 then
            local operatingHours = vehicle.getFormattedOperatingTime ~= nil and tonumber(vehicle:getFormattedOperatingTime()) or 0
            local defaultSystemWear = math.max(tonumber(ADS_Config.WEAR.DEFAULT_SYSTEM_WEAR) or 0.01, 0.000001)
            local configuredSystemWear = math.max(tonumber(ADS_Config.WEAR.BASE_SYSTEMS_WEAR) or defaultSystemWear, 0.000001)
            local lifespanRatio = defaultSystemWear / configuredSystemWear
            ADS_Breakdowns.resetInitialUsedVehicleBreakdowns(vehicle, operatingHours / lifespanRatio)
        else
            vehicle:removeBreakdown()
        end
    end

    return true, targetCondition
end

-- ==========================================================
--                        SAVEGAME
-- ==========================================================

function M.registerSavegameSchema(schema, baseKey)
    schema:register(XMLValueType.FLOAT, baseKey .. "#service", "Service Level")
    schema:register(XMLValueType.FLOAT, baseKey .. "#condition", "Condition Level")
    schema:register(XMLValueType.STRING, baseKey .. "#systemsState", "Systems state snapshot")
    schema:register(XMLValueType.STRING, baseKey .. "#factorStats", "Per-system accumulated factor stats")
end

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    xmlFile:setValue(key .. "#service", spec.serviceLevel or 1.0)
    xmlFile:setValue(key .. "#condition", spec.conditionLevel or 1.0)
    xmlFile:setValue(key .. "#systemsState", ADS_Utils.serializeSystemsState(spec.systems))
    xmlFile:setValue(key .. "#factorStats", ADS_Utils.serializeNumericMap(flattenFactorStats(spec.factorStats)))
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.serviceLevel = AdvancedDamageSystem.sanitizeNumber(
        xmlFile:getValue(key .. "#service", spec.serviceLevel),
        spec.serviceLevel or 1.0,
        0.001
    )
    spec.conditionLevel = AdvancedDamageSystem.sanitizeNumber(
        xmlFile:getValue(key .. "#condition", spec.conditionLevel),
        spec.conditionLevel or 1.0,
        0.001,
        1.0
    )
end

function M.loadSystemState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem

    local loadedFactorStats = ADS_Utils.deserializeNumericMap(xmlFile:getValue(key .. "#factorStats", ""))
    local loadedSystemsStateRaw = ADS_Utils.deserializeSystemsState(xmlFile:getValue(key .. "#systemsState", ""))
    local loadedSystemsState = {}

    for loadedKey, loadedData in pairs(loadedSystemsStateRaw) do
        loadedSystemsState[string.lower(tostring(loadedKey))] = loadedData
    end

    local hasSerializedSystemsState = next(loadedSystemsState) ~= nil
    spec.systems = spec.systems or createDefaultSystems()

    for systemKey, systemData in pairs(spec.systems) do
        if type(systemData) ~= "table" then
            systemData = {
                condition = tonumber(systemData) or 1.0,
                stress = 0.0,
                enabled = true
            }
            spec.systems[systemKey] = systemData
        end

        local loadedData = loadedSystemsState[string.lower(tostring(systemKey))]
        if loadedData ~= nil then
            systemData.condition = math.clamp(tonumber(loadedData.condition) or systemData.condition or 1.0, 0.001, 1.0)
            systemData.stress = math.max(tonumber(loadedData.stress) or systemData.stress or 0.0, 0.0)
            systemData.enabled = ADS_Utils.normalizeBoolValue(loadedData.enabled, systemData.enabled ~= false)
        elseif not hasSerializedSystemsState and spec.conditionLevel ~= nil then
            systemData.condition = math.clamp(tonumber(spec.conditionLevel) or systemData.condition or 1.0, 0.001, 1.0)
            systemData.stress = math.max(tonumber(systemData.stress) or 0.0, 0.0)
            systemData.enabled = ADS_Utils.normalizeBoolValue(systemData.enabled, true)
        else
            systemData.condition = math.clamp(tonumber(systemData.condition) or 1.0, 0.001, 1.0)
            systemData.stress = math.max(tonumber(systemData.stress) or 0.0, 0.0)
            systemData.enabled = ADS_Utils.normalizeBoolValue(systemData.enabled, true)
        end

        systemData.name = ADS_Utils.getSystemNameByKey(AdvancedDamageSystem.SYSTEMS, systemKey)
    end

    ensureFactorStats(spec, vehicle)
    applyFlattenedFactorStats(spec, loadedFactorStats)
    ensureFactorStats(spec, vehicle)

    spec.serviceLevel = spec.serviceLevel or spec.baseServiceLevel
    spec.conditionLevel = spec.conditionLevel or spec.baseConditionLevel
end

-- ==========================================================
--                        NETWORK SYNCHRONIZATION
-- ==========================================================

local function computeSystemSyncHash(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.systems == nil then
        return ""
    end

    local parts = {}
    for _, systemKey in ipairs(ADS_Utils.getOrderedSystemKeys(spec.systems)) do
        local systemData = spec.systems[systemKey] or {}
        table.insert(parts, string.format(
            "%s:%.6f:%.6f:%s",
            tostring(systemKey),
            tonumber(systemData.condition) or 0,
            tonumber(systemData.stress) or 0,
            systemData.enabled == false and "0" or "1"
        ))
    end

    return table.concat(parts, "|")
end

local function syncFloatChanged(firstValue, secondValue, epsilon)
    local first = AdvancedDamageSystem.sanitizeNumber(firstValue, 0)
    local second = AdvancedDamageSystem.sanitizeNumber(secondValue, 0)
    return math.abs(first - second) > (epsilon or 0)
end

local function applySystemsNetworkState(vehicle, serializedState)
    local spec = vehicle.spec_AdvancedDamageSystem
    local loadedSystems = ADS_Utils.deserializeSystemsState(serializedState)

    for systemKey, systemData in pairs(loadedSystems) do
        if spec.systems[systemKey] ~= nil then
            spec.systems[systemKey].condition = systemData.condition
            spec.systems[systemKey].stress = systemData.stress
            spec.systems[systemKey].enabled = systemData.enabled
        end
    end
end

function M.initializeSyncState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    spec._lastSyncWear_serviceLevel = spec.serviceLevel
    spec._lastSyncWear_conditionLevel = spec.conditionLevel
    spec._lastSyncWear_systemsHash = computeSystemSyncHash(vehicle)
end

function M.raiseDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or not vehicle.isServer or spec == nil or spec.adsDirtyFlag_wear == nil then
        return false
    end

    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_wear)
    M.initializeSyncState(vehicle)
    return true
end

function M.markDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or not vehicle.isServer or spec == nil or spec.adsDirtyFlag_wear == nil then
        return false
    end

    local systemsHash = computeSystemSyncHash(vehicle)
    if syncFloatChanged(spec._lastSyncWear_serviceLevel, spec.serviceLevel, 0.001)
        or syncFloatChanged(spec._lastSyncWear_conditionLevel, spec.conditionLevel, 0.001)
        or spec._lastSyncWear_systemsHash ~= systemsHash then
        return M.raiseDirty(vehicle)
    end

    return false
end

function M.writeStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.serviceLevel, 1.0, 0.001))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.conditionLevel, 1.0, 0.001, 1.0))
    streamWriteString(streamId, ADS_Utils.serializeSystemsState(spec.systems))
end

function M.readStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.serviceLevel = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.001)
    spec.conditionLevel = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.001, 1.0)
    applySystemsNetworkState(vehicle, streamReadString(streamId))
end

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_wear) ~= 0) then
        M.writeStream(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readStream(vehicle, streamId)
    end
end

-- ==========================================================
--                        CORE WEAR
-- ==========================================================

local function resolveSystemKey(spec, systemName)
    if spec == nil or spec.systems == nil or type(systemName) ~= "string" then
        return systemName
    end

    if spec.systems[systemName] ~= nil then
        return systemName
    end

    local loweredSystemName = string.lower(systemName)
    local weights = ADS_Config ~= nil and ADS_Config.WEAR ~= nil and ADS_Config.WEAR.SYSTEM_WEIGHTS or nil
    if type(weights) == "table" then
        for weightedKey, _ in pairs(weights) do
            if string.lower(tostring(weightedKey)) == loweredSystemName and spec.systems[weightedKey] ~= nil then
                return weightedKey
            end
        end
    end

    for existingKey, _ in pairs(spec.systems) do
        if string.lower(tostring(existingKey)) == loweredSystemName then
            return existingKey
        end
    end

    return systemName
end

local function ensureSystemData(spec, systemName)
    if spec.systems == nil then
        spec.systems = {}
    end

    systemName = resolveSystemKey(spec, systemName)

    local systemData = spec.systems[systemName]
    if type(systemData) ~= "table" then
        systemData = {
            condition = tonumber(systemData) or 1.0,
            stress = 0.0
        }
        spec.systems[systemName] = systemData
    end

    systemData.condition = math.clamp(tonumber(systemData.condition) or 1.0, 0.001, 1.0)
    systemData.stress = math.max(tonumber(systemData.stress) or 0.0, 0.0)

    return systemData
end

local function getExpiredServiceFactor(serviceLevel, serviceMultiplier)
    if serviceLevel == nil then
        return 0.0
    end

    if serviceLevel < ADS_Config.WEAR.SERVICE_EXPIRED_THRESHOLD then
        local severity = math.clamp(
            (ADS_Config.WEAR.SERVICE_EXPIRED_THRESHOLD - serviceLevel) / ADS_Config.WEAR.SERVICE_EXPIRED_THRESHOLD,
            0.0,
            1.0
        )
        local serviceExpireWear = severity * (serviceMultiplier or 0)
        return serviceExpireWear
    end

    return 0.0
end

local function applyDowntimeWearRate(spec, wearRate)
    if spec.isUnderRoof then
        return wearRate * ADS_Config.WEAR.UNDER_ROOF_DOWNTIME_MULTIPLIER
    end

    return wearRate * ADS_Config.WEAR.DOWNTIME_MULTIPLIER
end

function M.updateServiceLevel(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local wearRate = ADS_Config.WEAR.BASE_SERVICE_WEAR

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() then
        wearRate = wearRate * (1 + spec.extraServiceWear)
    else
        wearRate = applyDowntimeWearRate(spec, wearRate)
    end

    wearRate = wearRate / spec.reliability

    local newLevel = spec.serviceLevel -  wearRate / (60 * 60 * 1000) * dt
    spec.serviceLevel = math.max(newLevel, 0)

    if ADS_Config.DEBUG then
        if spec.debugData == nil then
            spec.debugData = {}
        end
        if spec.debugData.service == nil then
            spec.debugData.service = {}
        end

        local dbg = spec.debugData.service
        dbg.totalWearRate = wearRate
    end
end

function M.updateConditionLevel(self)
    local spec = self.spec_AdvancedDamageSystem
    local weightedCondition = 0
    local totalEnabledWeight = 0
    local systemWeights = ADS_Config.WEAR.SYSTEM_WEIGHTS or {}

    for systemName, systemData in pairs(spec.systems) do
        if systemData.enabled ~= false then
            local weight = tonumber(systemWeights[systemName]) or 0
            if weight > 0 then
                local systemCondition = tonumber(systemData.condition) or 1.0
                weightedCondition = weightedCondition + systemCondition * weight
                totalEnabledWeight = totalEnabledWeight + weight
            end
        end
    end

    local condition = 1.0
    if totalEnabledWeight > 0 then
        condition = weightedCondition / totalEnabledWeight
    end

    spec.conditionLevel = math.clamp(condition, 0.001, 1.0)
end

function M.updateSystemConditionAndStress(self, dt, systemName, wearRate, debugFactors)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    systemName = resolveSystemKey(spec, systemName)

    local reliability = math.max(spec.reliability or 1.0, 0.001)
    local baseWearRate = 1.0 / reliability
    local systemData = ensureSystemData(spec, systemName)
    wearRate = tonumber(wearRate) or baseWearRate
    wearRate = wearRate * (1 + spec.extraConditionWear) / reliability

    local stressMultipliers = ADS_Config.WEAR.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS or {}
    local systemStressMultiplier = stressMultipliers[systemName] or 1.0
    local globalStressMultiplier = math.max(tonumber(ADS_Config.WEAR.SYSTEM_STRESS_GLOBAL_MULTIPLIER) or 1.0, 0.0)
    local dtMultiplier = ADS_Config.WEAR.BASE_SYSTEMS_WEAR / (60 * 60 * 1000) * dt

    local conditionToRemove = wearRate * dtMultiplier
    local newCondition = (systemData.condition or 1.0) - conditionToRemove
    systemData.condition = math.clamp(newCondition, 0.001, 1.0)

    local stressToAdd = math.max(wearRate - baseWearRate, 0) * dtMultiplier * systemStressMultiplier * globalStressMultiplier
    systemData.stress = math.max((systemData.stress or 0) + stressToAdd, 0)

    local factorStats = ensureFactorStats(spec, self)
    local systemStats = factorStats[systemName]
    if type(systemStats) == "table" then
        systemStats.total = (tonumber(systemStats.total) or 0) + wearRate * dtMultiplier
        systemStats.stress = (tonumber(systemStats.stress) or 0) + stressToAdd

        if type(debugFactors) == "table" then
            for key, value in pairs(debugFactors) do
                local numericValue = tonumber(value)
                local alias = M.FACTOR_STATS_ALIASES[tostring(key)]
                if numericValue ~= nil and alias ~= nil then
                    local factorDelta = (numericValue / reliability) * dtMultiplier
                    systemStats[alias] = (tonumber(systemStats[alias]) or 0) + factorDelta
                end
            end
        end
    end

    if ADS_Config.DEBUG and systemName ~= nil then
        if spec.debugData == nil then
            spec.debugData = {}
        end
        if spec.debugData[systemName] == nil then
            spec.debugData[systemName] = {}
        end

        local dbg = spec.debugData[systemName]
        dbg.condition = systemData.condition
        dbg.stress = systemData.stress
        dbg.totalWearRate = wearRate
        dbg.instantStressRate = dt > 0 and (stressToAdd * (60 * 60 * 1000) / dt) or 0

        if debugFactors ~= nil then
            for key, value in pairs(debugFactors) do
                dbg[key] = value
            end
        end
    end
end

function M.applyInstantDamageToSystem(self, system, damageAmount)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, system)
    systemKey = resolveSystemKey(spec, systemKey)

    if systemKey == nil or systemKey == "" or spec.systems[systemKey] == nil then
        return
    end

    local dmg = math.max(tonumber(damageAmount) or 0, 0)
    spec.systems[systemKey].condition = math.clamp((spec.systems[systemKey].condition or 1.0) - dmg, 0.001, 1.0)
    local stressToAdd = dmg * (ADS_Config.WEAR.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS[systemKey] or 1)
    local stressCap = math.max(spec.systems[systemKey].condition or 0, ADS_Config.WEAR.CONDITION_EFFECTIVE_FLOOR or 0)
    spec.systems[systemKey].stress = math.clamp((spec.systems[systemKey].stress or 0) + stressToAdd, 0, stressCap)

    local factorStats = ensureFactorStats(spec, self)
    local systemStats = factorStats[systemKey]
    if type(systemStats) == "table" then
        systemStats.total = (tonumber(systemStats.total) or 0) + dmg
        systemStats.stress = (tonumber(systemStats.stress) or 0) + stressToAdd
    end
end

-- ==========================================================
--                        ENGINE WEAR
-- ==========================================================

local function calculateEngineLubricationFactor(dynamicMotorLoad, lubricationLevel, C)
    if lubricationLevel >= C.MOTOR_LUBRICATION_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(lubricationLevel, C.MOTOR_LUBRICATION_THRESHOLD, true)
    return dynamicMotorLoad * factor * (C.MOTOR_LUBRICATION_MULTIPLIER or 0)
end

local function getTransmissionHydraulicLubricationMultiplier(vehicle, C)
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES or {}

    if AdvancedDamageSystem.hasCVTAddon(vehicle) then
        return C.CVT_LUBRICATION_MULTIPLIER or 0
    end

    local transmissionType = getTransmissionType(vehicle)

    if transmissionType == transmissionTypes.MANUAL then
        return C.MANUAL_LUBRICATION_MULTIPLIER or 0
    elseif transmissionType == transmissionTypes.MANUAL_POWERSHIFT then
        return C.MANUAL_POWERSHIFT_LUBRICATION_MULTIPLIER or 0
    elseif transmissionType == transmissionTypes.AUTOMATIC then
        return C.AUTOMATIC_LUBRICATION_MULTIPLIER or 0
    elseif transmissionType == transmissionTypes.POWERSHIFT then
        return C.POWERSHIFT_LUBRICATION_MULTIPLIER or 0
    elseif transmissionType == transmissionTypes.VARIABLE or transmissionType == transmissionTypes.CVT then
        return C.CVT_LUBRICATION_MULTIPLIER or 0
    end

    return C.DEFAULT_LUBRICATION_MULTIPLIER or 0
end

local function calculateTransmissionHydraulicLubricationFactor(vehicle, dynamicMotorLoad, lubricationLevel, C)
    local multiplier = getTransmissionHydraulicLubricationMultiplier(vehicle, C)
    if lubricationLevel >= C.LUBRICATION_THRESHOLD then
        return 0, 0, multiplier
    end

    local curveFactor = ADS_Utils.calculateQuadraticMultiplier(lubricationLevel, C.LUBRICATION_THRESHOLD, true)
    local lubricationFactor = math.max(tonumber(dynamicMotorLoad) or 0, 0) * curveFactor * multiplier
    return lubricationFactor, curveFactor, multiplier
end

local function calculateEngineLoadFactor(dynamicMotorLoad, C)
    if dynamicMotorLoad <= C.MOTOR_OVERLOADED_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(dynamicMotorLoad, C.MOTOR_OVERLOADED_THRESHOLD, false, C.MOTOR_OVERLOADED_MAX_EFFECT)
    return factor * (C.MOTOR_OVERLOADED_MULTIPLIER or 0)
end

local function calculateEngineLuggingFactor(vehicle, dynamicMotorLoad, rpmLoad, C)
    if dynamicMotorLoad <= C.LUGGING_MOTORLOAD_THRESHOLD or rpmLoad >= C.LUGGING_RPM_THRESHOLD or vehicle:getLastSpeed() <= 0.5 then
        return 0
    end

    local maxDiff = 0.6
    local minDiff = math.clamp(C.LUGGING_MOTORLOAD_THRESHOLD - C.LUGGING_RPM_THRESHOLD, 0, maxDiff)
    local currentDiff = math.clamp(dynamicMotorLoad - rpmLoad, 0.0, 1.0)
    local factor = ADS_Utils.calculateQuadraticMultiplier(currentDiff, minDiff, false, maxDiff)
    local aiMultiplier = vehicle:getIsAIActive() and 0.5 or 1.0

    return factor * (C.LUGGING_MULTIPLIER or 0) * aiMultiplier
end

local function calculateEngineAirSupplyFactor(dynamicMotorLoad, airSupplyLevel, C)
    if airSupplyLevel >= C.AIR_SUPPLY_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(airSupplyLevel, C.AIR_SUPPLY_THRESHOLD, true)
    return dynamicMotorLoad * factor * (C.AIR_SUPPLY_MULTIPLIER or 0)
end

local function calculateEngineColdMotorFactor(vehicle, spec, rpmLoad, C)
    local isActive = (spec.engineTemperature or -99) < C.COLD_MOTOR_TEMP_THRESHOLD
        and rpmLoad > C.COLD_MOTOR_RPM_THRESHOLD
        and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
        and not vehicle:getIsAIActive()

    if not isActive then
        return 0, false
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.COLD_MOTOR_TEMP_THRESHOLD, true)
    local motorLoadInfluence = ADS_Utils.calculateQuadraticMultiplier(rpmLoad, C.COLD_MOTOR_RPM_THRESHOLD, false)
    factor = factor * (C.COLD_MOTOR_MULTIPLIER or 0) * motorLoadInfluence

    return math.min(factor, C.COLD_MOTOR_MULTIPLIER or factor), true
end

local function calculateEngineHotMotorFactor(spec, motorLoad, C)
    if (spec.engineTemperature or -99) <= C.OVERHEAT_MOTOR_THRESHOLD or motorLoad <= 0.3
        or (spec.adsVehicleCapabilities ~= nil
            and spec.adsVehicleCapabilities.isElectricVehicle == true) then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.OVERHEAT_MOTOR_THRESHOLD, false, 120)
    local motorLoadInfluence = ADS_Utils.calculateQuadraticMultiplier(motorLoad, 0.3, false)
    factor = factor * (C.OVERHEAT_MOTOR_MULTIPLIER or C.OVERHEAT_MOTOR_MULTIPLIER or 0) * motorLoadInfluence

    return math.min(factor, C.OVERHEAT_MOTOR_MULTIPLIER or factor)
end

local function applyEngineIdlingWearRate(vehicle, motorLoad, wearRate, C)
    if motorLoad < C.MOTOR_IDLING_THRESHOLD and vehicle:getLastSpeed() < 0.003 then
        return wearRate * C.MOTOR_IDLING_MULTIPLIER
    end

    return wearRate
end

function M.updateEngineSystem(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local spec_motorized = self.spec_motorized
    local C = ADS_Config.WEAR.ENGINE_FACTOR_DATA
    local motorLoadFactor, luggingFactor, motorLubricationFactor, coldMotorFactor, hotMotorFactor, airSupplyFactor = 0, 0, 0, 0, 0, 0
    local baseWearRate = 1.0
    local wearRate = baseWearRate
    local currentDynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or 0
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.engine.name)
    local systemData = spec.systems.engine

    if not systemData.enabled then
        return
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted()
        and not AdvancedDamageSystem.getIsElectricVehicle(self) then
        local motorLoad = self:getMotorLoadPercentage()
        local dynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or motorLoad or 0
        currentDynamicMotorLoad = dynamicMotorLoad
        local engineLubricationLevel = math.clamp(tonumber(spec.engineLubricationLevel) or 1.0, 0.0, 1.0)
        local lastRpm = spec_motorized.motor:getLastModulatedMotorRpm()
        local maxRpm = spec_motorized.motor.maxRpm
        local rpmLoad = lastRpm / maxRpm

        local engineAirSupplyLevel = math.clamp(tonumber(spec.engineAirSupplyLevel) or 1.0, 0.0, 1.0)
        motorLubricationFactor = calculateEngineLubricationFactor(dynamicMotorLoad, engineLubricationLevel, C)
        motorLoadFactor = calculateEngineLoadFactor(dynamicMotorLoad, C)
        luggingFactor = calculateEngineLuggingFactor(self, dynamicMotorLoad, rpmLoad, C)
        airSupplyFactor = calculateEngineAirSupplyFactor(dynamicMotorLoad, engineAirSupplyLevel, C)
        local isColdMotorFactorActive
        coldMotorFactor, isColdMotorFactorActive = calculateEngineColdMotorFactor(self, spec, rpmLoad, C)
        if not isColdMotorFactorActive then
            hotMotorFactor = calculateEngineHotMotorFactor(spec, motorLoad, C)
        end

        wearRate = wearRate + motorLubricationFactor + motorLoadFactor + luggingFactor + airSupplyFactor + coldMotorFactor + hotMotorFactor
        wearRate = applyEngineIdlingWearRate(self, motorLoad, wearRate, C)
    else
        wearRate = applyDowntimeWearRate(spec, wearRate)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        motorLoadFactor = motorLoadFactor,
        luggingFactor = luggingFactor,
        dynamicMotorLoad = currentDynamicMotorLoad,
        airSupplyFactor = airSupplyFactor,
        engineAirSupplyLevel = spec.engineAirSupplyLevel,
        motorLubricationFactor = motorLubricationFactor,
        engineLubricationLevel = spec.engineLubricationLevel,
        coldMotorFactor = coldMotorFactor,
        hotMotorFactor = hotMotorFactor,
        airIntakeClogging = spec.airIntakeClogging,
        airFilterClogging = spec.consumables.airFilter.clogging
    })
end

-- ==========================================================
--                        TRANSMISSION WEAR
-- ==========================================================

local function updateCVTAddonTransmissionState(vehicle, spec, systemData, systemKey)
    local spec_CVTaddon = vehicle.spec_CVTaddon

    if vehicle.spec_RealisticDamageSystem == nil then
        vehicle.spec_RealisticDamageSystem = {}
    end

    local currentCVTdamage = math.clamp(tonumber(spec_CVTaddon.CVTdamage) or 0, 0, 100)
    local prevCVTdamage = math.clamp(tonumber(spec._prevCVTdamage) or currentCVTdamage, 0, 100)
    local cvtDamageDelta = math.max(currentCVTdamage - prevCVTdamage, 0)
    local normalizedDelta = cvtDamageDelta / 100
    local systemStressMultiplier = ADS_Config.WEAR.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS[systemKey] or 1.0
    local globalStressMultiplier = math.max(tonumber(ADS_Config.WEAR.SYSTEM_STRESS_GLOBAL_MULTIPLIER) or 1.0, 0.001)
    local divisor = math.max(systemStressMultiplier * globalStressMultiplier, 0.001)
    local currentCondition = math.clamp(tonumber(systemData.condition) or 1.0, 0.001, 1.0)
    local conditionToRemove = normalizedDelta / divisor
    local newCondition = math.clamp(currentCondition - conditionToRemove, 0.001, 1.0)
    local currentStress = systemData.stress or 0
    local newStress = math.clamp(currentStress + normalizedDelta, 0, newCondition)
    local previousStress = math.clamp(tonumber(systemData.stress) or 0, 0, math.max(currentCondition, 0.001))

    systemData.condition = newCondition
    systemData.stress = newStress
    spec_CVTaddon.CVTdamage = newStress / math.max(newCondition, 0.001) * 100
    spec._prevCVTdamage = spec_CVTaddon.CVTdamage
    spec._prevStress = newStress

    local factorStats = ensureFactorStats(spec, vehicle)
    local systemStats = factorStats[systemKey]
    if type(systemStats) == "table" then
        systemStats.total = (tonumber(systemStats.total) or 0) + conditionToRemove
        systemStats.stress = (tonumber(systemStats.stress) or 0) + math.max(newStress - previousStress, 0)
    end
end

local function updateTransmissionPullOverloadTimer(systemData, dynamicMotorLoad, dt, C)
    local targetTimer = 0
    if dynamicMotorLoad >= C.PULL_OVERLOAD_THRESHOLD then
        local timerMax = tonumber(C.PULL_OVERLOAD_TIMER_MAX_EFFECT) or 90
        local timerMid = tonumber(C.PULL_OVERLOAD_TIMER_THRESHOLD) or 60
        local timerMin = math.max(timerMid - (timerMax - timerMid), 0)
        local loadMaxForTimer = 1.15
        local loadRange = math.max(loadMaxForTimer - C.PULL_OVERLOAD_THRESHOLD, 0.001)
        local loadRatio = math.clamp((dynamicMotorLoad - C.PULL_OVERLOAD_THRESHOLD) / loadRange, 0.0, 1.0)
        targetTimer = timerMin + (timerMax - timerMin) * loadRatio
    end

    systemData.pullOverloadTimerMax = targetTimer
    systemData.pullOverloadTimerMin = dynamicMotorLoad < C.PULL_OVERLOAD_THRESHOLD and 0 or targetTimer

    if systemData.pullOverloadTimer < targetTimer then
        systemData.pullOverloadTimer = math.min(systemData.pullOverloadTimer + dt / 1000, targetTimer)
    elseif systemData.pullOverloadTimer > targetTimer then
        systemData.pullOverloadTimer = math.max(systemData.pullOverloadTimer - dt / 1000, targetTimer)
    end
end

local function calculateTransmissionPullOverloadFactor(systemData, dynamicMotorLoad, speed, C)
    if speed <= 0.5 or systemData.pullOverloadTimer <= 0 then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(systemData.pullOverloadTimer, 0, false, C.PULL_OVERLOAD_TIMER_MAX_EFFECT)
    return math.clamp(factor * dynamicMotorLoad * C.PULL_OVERLOAD_MULTIPLIER, 0, C.PULL_OVERLOAD_MULTIPLIER * 5)
end

local function calculateTransmissionLuggingFactor(vehicle, spec, dynamicMotorLoad, rpmLoad, speed, dt, C)
    if dynamicMotorLoad > C.LUGGING_MOTORLOAD_THRESHOLD and rpmLoad < C.LUGGING_RPM_THRESHOLD and speed > 0.5 then
        local maxDiff = 0.6
        local minDiff = math.clamp(C.LUGGING_MOTORLOAD_THRESHOLD - C.LUGGING_RPM_THRESHOLD, 0, maxDiff)
        local currentDiff = math.clamp(dynamicMotorLoad - rpmLoad, 0.0, 1.0)
        local factor = ADS_Utils.calculateQuadraticMultiplier(currentDiff, minDiff, false, maxDiff)
        local aiMultiplier = vehicle:getIsAIActive() and 0.5 or 1.0
        spec.luggingTutorialTimer = math.min((spec.luggingTutorialTimer or 0) + dt, 5000)

        return factor * C.LUGGING_MULTIPLIER * aiMultiplier
    end

    spec.luggingTutorialTimer = math.max((spec.luggingTutorialTimer or 0) - dt, 0)
    return 0
end


local function calculateTransmissionHeavyTrailerFactor(motorLoad, speed, trailerMass, hpMassRatio, ratioThreshold, fullEffectRatio, C)
    if trailerMass <= 0.1 or hpMassRatio >= ratioThreshold or motorLoad <= C.HEAVY_TRAILER_MOTORLOAD_THRESHOLD or speed <= 0.5 then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(hpMassRatio, ratioThreshold, true, fullEffectRatio)
    local loadRange = math.max(1.0 - C.HEAVY_TRAILER_MOTORLOAD_THRESHOLD, 0.001)
    local loadRatio = math.clamp((motorLoad - C.HEAVY_TRAILER_MOTORLOAD_THRESHOLD) / loadRange, 0, 1.0)
    factor = math.max(factor * C.HEAVY_TRAILER_MULTIPLIER * loadRatio, 0)

    return math.min(factor, C.HEAVY_TRAILER_MULTIPLIER or factor)
end

local function calculateTransmissionWheelSlipFactor(spec, motorLoad, speed, dt, C)
    if spec.wheelSlipIntensity > C.WHEEL_SLIP_THRESHOLD and speed < 20 and motorLoad > 0.5 then
        local groundFrictionCoef = spec.avgTireGroundFrictionCoeff
        local factor = ADS_Utils.calculateQuadraticMultiplier(spec.wheelSlipIntensity, C.WHEEL_SLIP_THRESHOLD, false)
        factor = math.max(factor * (C.WHEEL_SLIP_MULTIPLIER or 0) * (groundFrictionCoef ^ 2) * motorLoad, 0)
        spec.wheelSlipTutorialTimer = math.min((spec.wheelSlipTutorialTimer or 0) + dt, 3000)

        return factor
    end

    spec.wheelSlipTutorialTimer = math.max((spec.wheelSlipTutorialTimer or 0) - dt, 0)
    return 0
end

local function calculateColdTransmissionFactor(vehicle, spec, rpmLoad, C)
    local transmissionTemperature = AdvancedDamageSystem.sanitizeNumber(spec.transmissionTemperature, 20, -80, 180)
    local isActive = transmissionTemperature < C.COLD_TRANSMISSION_THRESHOLD
        and rpmLoad > 0.75
        and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
        and not vehicle:getIsAIActive()

    if not isActive then
        return 0, false
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(transmissionTemperature, C.COLD_TRANSMISSION_THRESHOLD, true)
    local motorLoadInfluence = ADS_Utils.calculateQuadraticMultiplier(rpmLoad, 0.5, false)
    factor = factor * C.COLD_TRANSMISSION_MULTIPLIER * motorLoadInfluence

    return math.min(factor, C.COLD_TRANSMISSION_MULTIPLIER or factor), true
end

local function calculateHotTransmissionFactor(spec, motorLoad, rpmLoad, C)
    local transmissionTemperature = AdvancedDamageSystem.sanitizeNumber(spec.transmissionTemperature, 20, -80, 180)
    if transmissionTemperature <= C.OVERHEAT_TRANSMISSION_THRESHOLD or motorLoad <= 0.3
        or (spec.adsVehicleCapabilities ~= nil
            and spec.adsVehicleCapabilities.isElectricVehicle == true) then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(transmissionTemperature, C.OVERHEAT_TRANSMISSION_THRESHOLD, false, 120)
    local motorLoadInfluence = ADS_Utils.calculateQuadraticMultiplier(rpmLoad, 0.5, false)
    factor = factor * C.OVERHEAT_TRANSMISSION_MAX_MULTIPLIER * motorLoadInfluence

    return math.min(factor, C.OVERHEAT_TRANSMISSION_MAX_MULTIPLIER or factor)
end

local function applyTransmissionIdlingWearRate(motorLoad, speed, wearRate, C)
    if motorLoad < ADS_Config.WEAR.ENGINE_FACTOR_DATA.MOTOR_IDLING_THRESHOLD and speed < 0.003 then
        return wearRate * C.TRANSMISSION_IDLING_MULTIPLIER
    end

    return wearRate
end

local function syncCVTAddonTransmissionStress(vehicle, systemData)
    if AdvancedDamageSystem.hasCVTAddon(vehicle) then
        vehicle.spec_CVTaddon.CVTdamage = systemData.stress / math.max(systemData.condition, 0.001) * 100
    end
end

function M.updateTransmissionSystem(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local spec_motorized = self.spec_motorized
    local C = ADS_Config.WEAR.TRANSMISSION_FACTOR_DATA
    local systemData = spec.systems.transmission
    systemData.pullOverloadTimer = tonumber(systemData.pullOverloadTimer) or 0
    local vehicleHaveCVT = AdvancedDamageSystem.hasCVTTransmission(self)
    local transmissionLubricationFactor, lubricationCurveFactor, lubricationMultiplier = 0, 0, 0
    local pullOverloadFactor, luggingFactor, heavyTrailerFactor, wheelSlipFactor, coldTransFactor, hotTransFactor = 0, 0, 0, 0, 0, 0
    local wearRate = 1.0
    local currentDynamicMotorLoad = math.max(tonumber(spec.dynamicMotorLoad) or 0, 0)
    local lubricationLevel = math.clamp(tonumber(spec.transmissionHydraulicLubricationLevel) or 1.0, 0.0, 1.0)
    local brakeState = spec.chassisBrakeState or {}
    local isTruck = AdvancedDamageSystem.getVehicleCapability(self, "usesTruckMassModel")
    local trailerMass = math.max(tonumber(brakeState.trailerMass or 0) or 0, 0)
    local hpMassRatio = isTruck
        and (tonumber(brakeState.hpGrossMassRatio or 100) or 100)
        or (tonumber(brakeState.hpTrailerMassRatio or brakeState.hpMassRatio or 100) or 100)
    local heavyTrailerRatioThreshold = isTruck
        and (tonumber(C.HEAVY_TRAILER_TRUCK_MASS_RATIO_THRESHOLD) or 6.0)
        or (tonumber(C.HEAVY_TRAILER_MASS_RATIO_THRESHOLD) or 10.0)
    local heavyTrailerFullEffectRatio = isTruck
        and (tonumber(C.HEAVY_TRAILER_TRUCK_MASS_RATIO_FULL_EFFECT) or 3.0)
        or (tonumber(C.HEAVY_TRAILER_MASS_RATIO_FULL_EFFECT) or 5.0)
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.transmission.name)

    if not systemData.enabled then
        return
    end

    if AdvancedDamageSystem.hasCVTAddon(self)
            and self.getIsMotorStarted ~= nil and self:getIsMotorStarted() then
        updateCVTAddonTransmissionState(self, spec, systemData, systemKey)
        local motorLoad = self:getMotorLoadPercentage()
        currentDynamicMotorLoad = math.max(tonumber(spec.dynamicMotorLoad) or motorLoad or 0, 0)
        local speed = self:getLastSpeed()
        wearRate = applyTransmissionIdlingWearRate(motorLoad, speed, wearRate, C)
        transmissionLubricationFactor, lubricationCurveFactor, lubricationMultiplier = calculateTransmissionHydraulicLubricationFactor(
            self,
            currentDynamicMotorLoad,
            lubricationLevel,
            C
        )
        wearRate = wearRate + transmissionLubricationFactor

    elseif self.getIsMotorStarted ~= nil and self:getIsMotorStarted()
        and not AdvancedDamageSystem.getIsElectricVehicle(self) then
        local motorLoad = self:getMotorLoadPercentage()
        local dynamicMotorLoad = math.max(tonumber(spec.dynamicMotorLoad) or motorLoad or 0, 0)
        currentDynamicMotorLoad = dynamicMotorLoad
        local lastRpm = spec_motorized.motor:getLastModulatedMotorRpm()
        local maxRpm = spec_motorized.motor.maxRpm
        local rpmLoad = lastRpm / maxRpm
        local speed = self:getLastSpeed()

        updateTransmissionPullOverloadTimer(systemData, dynamicMotorLoad, dt, C)
        pullOverloadFactor = calculateTransmissionPullOverloadFactor(systemData, dynamicMotorLoad, speed, C)
        luggingFactor = calculateTransmissionLuggingFactor(self, spec, dynamicMotorLoad, rpmLoad, speed, dt, C)
        heavyTrailerFactor = calculateTransmissionHeavyTrailerFactor(motorLoad, speed, trailerMass, hpMassRatio, heavyTrailerRatioThreshold, heavyTrailerFullEffectRatio, C)
        wheelSlipFactor = calculateTransmissionWheelSlipFactor(spec, motorLoad, speed, dt, C)

        if vehicleHaveCVT then
            local isColdTransmissionFactorActive
            coldTransFactor, isColdTransmissionFactorActive = calculateColdTransmissionFactor(self, spec, rpmLoad, C)
            if not isColdTransmissionFactorActive then
                hotTransFactor = calculateHotTransmissionFactor(spec, motorLoad, rpmLoad, C)
            end
        end

        wearRate = wearRate + pullOverloadFactor + luggingFactor + heavyTrailerFactor + wheelSlipFactor + coldTransFactor + hotTransFactor
        wearRate = applyTransmissionIdlingWearRate(motorLoad, speed, wearRate, C)
        transmissionLubricationFactor, lubricationCurveFactor, lubricationMultiplier = calculateTransmissionHydraulicLubricationFactor(
            self,
            dynamicMotorLoad,
            lubricationLevel,
            C
        )
        wearRate = wearRate + transmissionLubricationFactor
    else
        lubricationMultiplier = getTransmissionHydraulicLubricationMultiplier(self, C)
        syncCVTAddonTransmissionStress(self, systemData)
        wearRate = applyDowntimeWearRate(spec, wearRate)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        transmissionLubricationFactor = transmissionLubricationFactor,
        transmissionHydraulicLubricationLevel = lubricationLevel,
        lubricationCurveFactor = lubricationCurveFactor,
        lubricationMultiplier = lubricationMultiplier,
        dynamicMotorLoad = currentDynamicMotorLoad,
        pullOverloadFactor = pullOverloadFactor,
        pullOverloadTimer = systemData.pullOverloadTimer,
        pullOverloadTimerMin = systemData.pullOverloadTimerMin,
        pullOverloadTimerMax = systemData.pullOverloadTimerMax,
        heavyTrailerFactor = heavyTrailerFactor,
        heavyTrailerMassRatio = hpMassRatio,
        heavyTrailerMassBasis = isTruck and "gcw" or "trailer",
        luggingFactor = luggingFactor,
        wheelSlipFactor = wheelSlipFactor,
        coldTransFactor = coldTransFactor,
        coldMotorFactor = coldTransFactor,
        hotTransFactor = hotTransFactor
    })
end

-- ==========================================================
--                        HYDRAULICS WEAR
-- ==========================================================

local function updateHydraulicsOperatingTimer(systemData, isMotorStarted, isImplementOperating, dt)
    if isMotorStarted and isImplementOperating then
        systemData.operatingTimer = math.min(systemData.operatingTimer + dt, 30000)
    elseif not isImplementOperating then
        systemData.operatingTimer = math.max(systemData.operatingTimer - dt / 3, 0)
    end
end

local function calculateHydraulicsOperatingFactor(spec, systemData, vehicleMass, C)
    if not spec.isImplementOperating then
        return 0, 0
    end

    local massRatio = vehicleMass > 0 and (spec.operatingMass / vehicleMass) or 0
    if massRatio <= C.OPERATING_FACTOR_THRESHOLD then
        return 0, massRatio
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(massRatio, C.OPERATING_FACTOR_THRESHOLD, false)
    factor = math.min(factor * (C.OPERATING_FACTOR_MULTIPLIER or 0), C.OPERATING_FACTOR_MULTIPLIER)
    factor = factor * math.max(systemData.operatingTimer / 10000, 1)

    return factor, massRatio
end

local function calculateHydraulicsColdOilFactor(spec, operatingMassRatio, C)
    if not spec.isImplementOperating or (spec.engineTemperature or 0) >= C.COLD_OIL_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.COLD_OIL_THRESHOLD, true)
    factor = factor * (C.COLD_OIL_MULTIPLIER or 0) * (1 + ADS_Utils.calculateQuadraticMultiplier(operatingMassRatio, 0, false))

    return math.min(factor, (C.COLD_OIL_MULTIPLIER or 0) * 2)
end

local function calculateHydraulicsHeavyLiftFactor(spec, vehicleMass, C)
    local massRatio = vehicleMass > 0 and (spec.liftedMass / vehicleMass) or 0
    if massRatio <= (C.HEAVY_LIFT_FACTOR_THRESHOLD or 0) then
        return 0, massRatio
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(massRatio, C.HEAVY_LIFT_FACTOR_THRESHOLD, false)
    factor = factor * (C.HEAVY_LIFT_FACTOR_MULTIPLIER or 0)

    return math.min(factor, C.HEAVY_LIFT_FACTOR_MULTIPLIER or factor), massRatio
end

local function calculateHydraulicsVibrationFactor(spec, vibState, heavyLiftMassRatio, C)
    local vibThreshold = tonumber(C.VIB_FACTOR_THRESHOLD) or 0.12
    if not spec.isImplementLifted or (tonumber(vibState.smoothed or 0) or 0) <= vibThreshold then
        return 0
    end

    local vibMaxSignal = tonumber(C.VIB_FACTOR_MAX_SIGNAL) or 0.22
    local vibMaxForCurve = math.max(vibMaxSignal, vibThreshold + 0.001)
    local liftRatioPivot = tonumber(C.HEAVY_LIFT_FACTOR_THRESHOLD) or 0.6
    local liftRatioInfluence = 1.0
    if heavyLiftMassRatio > liftRatioPivot then
        liftRatioInfluence = 1.0 + ADS_Utils.calculateQuadraticMultiplier(heavyLiftMassRatio, liftRatioPivot, false, 1.0)
    elseif heavyLiftMassRatio < liftRatioPivot then
        liftRatioInfluence = 1.0 - 0.5 * ADS_Utils.calculateQuadraticMultiplier(heavyLiftMassRatio, liftRatioPivot, true, 0.0)
    end

    local vibFieldMultiplier = tonumber(vibState.fieldMultiplier or 1) or 1
    local vibMultiplier = (tonumber(C.VIB_FACTOR_MULTIPLIER) or 4.0) * vibFieldMultiplier * liftRatioInfluence
    local factor = ADS_Utils.calculateQuadraticMultiplier(tonumber(vibState.smoothed or 0) or 0, vibThreshold, false, vibMaxForCurve)
    factor = factor * vibMultiplier

    return math.min(factor, vibMultiplier)
end

local function calculateHydraulicsPTOSharpAngleFactor(spec, C)
    local ptoAngleDeg = tonumber(spec.maxConnectedPtoAngleDeg or 0) or 0
    if not spec.isPtoActive then
        return 0, ptoAngleDeg
    end

    local sharpAngleThreshold = C.PTO_SHARP_ANGLE_FACTOR_THRESHOLD or 30
    if sharpAngleThreshold <= (2 * math.pi + 0.001) then
        sharpAngleThreshold = math.deg(sharpAngleThreshold)
    end

    if spec.hasConnectedPto ~= true
        or ptoAngleDeg <= sharpAngleThreshold
        or not (spec.adsVehicleCapabilities ~= nil
            and spec.adsVehicleCapabilities.ptoSharpAngleWearEnabled == true) then
        return 0, ptoAngleDeg
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(ptoAngleDeg, sharpAngleThreshold, false, 50)
    factor = factor * (C.PTO_SHARP_ANGLE_FACTOR_MULTIPLIER or 0)

    return math.min(factor, C.PTO_SHARP_ANGLE_FACTOR_MULTIPLIER or factor), ptoAngleDeg
end

local function applyHydraulicsIdlingWearRate(wearRate, C)
    return wearRate * C.HYDRAULICS_IDLING_MULTIPLIER
end

local function calculateHydraulicsGreaseLubricationFactor(spec, C)
    local capabilities = spec.adsVehicleCapabilities or {}
    local lubricationLevel = 1.0
    local hasLubricationPoint = false

    if capabilities.loaderEquipmentLubricationEnabled == true then
        lubricationLevel = math.min(
            lubricationLevel,
            math.clamp(tonumber(spec.consumables.loaderLubrication.level) or 1.0, 0.0, 1.0)
        )
        hasLubricationPoint = true
    end
    if capabilities.hitchLubricationEnabled == true then
        lubricationLevel = math.min(
            lubricationLevel,
            math.clamp(tonumber(spec.consumables.hitchLubrication.level) or 1.0, 0.0, 1.0)
        )
        hasLubricationPoint = true
    end

    if not hasLubricationPoint or lubricationLevel >= 0.5 then
        return 0, lubricationLevel
    end

    local curve = ADS_Utils.calculateQuadraticMultiplier(lubricationLevel, 0.5, true, 0.0)
    return curve * (tonumber(C.GREASE_LUBRICATION_FACTOR_MULTIPLIER) or 5.0), lubricationLevel
end

function M.updateHydraulicsSystem(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.hydraulics.name)
    local systemData = spec.systems.hydraulics
    local C = ADS_Config.WEAR.HYDRAULICS_FACTOR_DATA
    local heavyLiftFactor, operatingFactor, coldOilFactor, sharpAngleFactor, vibFactor = 0, 0, 0, 0, 0
    local hydraulicLubricationFactor, lubricationCurveFactor, lubricationMultiplier = 0, 0, 0
    local lubricationFactor, greaseLubricationLevel = 0, 1.0
    local ptoSharpAngleDeg = tonumber(spec.maxConnectedPtoAngleDeg or 0) or 0
    local vibState = spec.chassisVibState or {}
    local vibSignal = tonumber(vibState.signal or 0) or 0
    local vibRaw = tonumber(vibState.raw or 0) or 0
    local vibFieldMultiplier = tonumber(vibState.fieldMultiplier or 1) or 1
    local wearRate = 1.0
    local currentDynamicMotorLoad = math.max(tonumber(spec.dynamicMotorLoad) or 0, 0)
    local lubricationLevel = math.clamp(tonumber(spec.transmissionHydraulicLubricationLevel) or 1.0, 0.0, 1.0)
    local vehicleMass = self.getTotalMass ~= nil and (self:getTotalMass(true) or 0) or 0
    local heavyLiftMassRatio, operatingMassRatio = 0, 0

    systemData.operatingTimer = tonumber(systemData.operatingTimer) or 0

    if not systemData.enabled then
        return
    end

    local isMotorStarted = self.getIsMotorStarted ~= nil and self:getIsMotorStarted()
    updateHydraulicsOperatingTimer(systemData, isMotorStarted, spec.isImplementOperating, dt)

    if isMotorStarted then
        local motorLoad = self.getMotorLoadPercentage ~= nil and self:getMotorLoadPercentage() or 0
        currentDynamicMotorLoad = math.max(tonumber(spec.dynamicMotorLoad) or motorLoad or 0, 0)
        local hasHydraulicsActivity = spec.isImplementLifted or spec.isImplementOperating or spec.isPtoActive
        if hasHydraulicsActivity then
            operatingFactor, operatingMassRatio = calculateHydraulicsOperatingFactor(spec, systemData, vehicleMass, C)
            coldOilFactor = calculateHydraulicsColdOilFactor(spec, operatingMassRatio, C)
            heavyLiftFactor, heavyLiftMassRatio = calculateHydraulicsHeavyLiftFactor(spec, vehicleMass, C)
            vibFactor = calculateHydraulicsVibrationFactor(spec, vibState, heavyLiftMassRatio, C)
            sharpAngleFactor, ptoSharpAngleDeg = calculateHydraulicsPTOSharpAngleFactor(spec, C)
            wearRate = wearRate + operatingFactor + coldOilFactor + heavyLiftFactor + vibFactor + sharpAngleFactor
        else
            wearRate = applyHydraulicsIdlingWearRate(wearRate, C)
        end

        hydraulicLubricationFactor, lubricationCurveFactor, lubricationMultiplier = calculateTransmissionHydraulicLubricationFactor(
            self,
            currentDynamicMotorLoad,
            lubricationLevel,
            C
        )
        lubricationFactor, greaseLubricationLevel = calculateHydraulicsGreaseLubricationFactor(spec, C)
        wearRate = wearRate + hydraulicLubricationFactor + lubricationFactor
    else
        lubricationMultiplier = getTransmissionHydraulicLubricationMultiplier(self, C)
        wearRate = applyDowntimeWearRate(spec, wearRate)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        hydraulicLubricationFactor = hydraulicLubricationFactor,
        lubricationFactor = lubricationFactor,
        greaseLubricationLevel = greaseLubricationLevel,
        transmissionHydraulicLubricationLevel = lubricationLevel,
        lubricationCurveFactor = lubricationCurveFactor,
        lubricationMultiplier = lubricationMultiplier,
        dynamicMotorLoad = currentDynamicMotorLoad,
        heavyLiftFactor = heavyLiftFactor,
        heavyLiftMassRatio = heavyLiftMassRatio,
        operatingFactor = operatingFactor,
        operatingMassRatio = operatingMassRatio,
        operatingTimer = systemData.operatingTimer or 0,
        vibFactor = vibFactor,
        vibSignal = vibSignal,
        vibRaw = vibRaw,
        vibFieldMultiplier = vibFieldMultiplier,
        coldOilFactor = coldOilFactor,
        sharpAngleFactor = sharpAngleFactor,
        ptoSharpAngleDeg = ptoSharpAngleDeg
    })
end

-- ==========================================================
--                        COOLING WEAR
-- ==========================================================

local function calculateHighCoolingFactor(spec, C)
    if spec.thermostatState <= 0.0 or spec.thermostatState <= C.HIGH_COOLING_FACTOR_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(spec.thermostatState, C.HIGH_COOLING_FACTOR_THRESHOLD, false)
    factor = factor * (C.HIGH_COOLING_FACTOR_MULTIPLIER or 0)

    return math.min(factor, C.HIGH_COOLING_FACTOR_MULTIPLIER or factor)
end

local function calculateCoolingOverheatFactor(spec, C)
    if (spec.engineTemperature or -99) <= C.OVERHEAT_FACTOR_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.OVERHEAT_FACTOR_THRESHOLD, false, 120)
    factor = factor * (C.OVERHEAT_FACTOR_MULTIPLIER or 0)

    return math.min(factor, C.OVERHEAT_FACTOR_MULTIPLIER or factor)
end

local function calculateCoolingColdShockFactor(vehicle, spec, rpmLoad, C)
    if (spec.engineTemperature or -99) >= C.COLD_SHOCK_FACTOR_THRESHOLD or rpmLoad <= 0.75 or vehicle:getIsAIActive() then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.COLD_SHOCK_FACTOR_THRESHOLD, true)
    local motorLoadInfluence = ADS_Utils.calculateQuadraticMultiplier(rpmLoad, 0.75, false)
    factor = factor * (C.COLD_SHOCK_FACTOR_MULTIPLIER or 0) * motorLoadInfluence

    return math.min(factor, C.COLD_SHOCK_FACTOR_MULTIPLIER or factor)
end

local function applyCoolingIdlingWearRate(spec, wearRate, overheatFactor, coldShockFactor, C)
    if spec.thermostatState == 0 and overheatFactor == 0 and coldShockFactor == 0 then
        return wearRate * C.COOLING_IDLING_MULTIPLIER
    end

    return wearRate
end

local function calculateCoolantQualityFactor(coolantQuality, C)
    local threshold = tonumber(C.COOLANT_QUALITY_FACTOR_THRESHOLD) or 0.5
    local multiplier = math.max(tonumber(C.COOLANT_QUALITY_FACTOR_MULTIPLIER) or 0, 0)
    local quality = math.clamp(tonumber(coolantQuality) or 1.0, 0.0, 1.0)
    local curveFactor = ADS_Utils.calculateQuadraticMultiplier(quality, threshold, true, 0.0)
    return math.min(curveFactor * multiplier, multiplier), curveFactor
end

function M.updateCoolingSystem(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local spec_motorized = self.spec_motorized
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.cooling.name)
    local systemData = spec.systems.cooling
    local C = ADS_Config.WEAR.COOLING_FACTOR_DATA
    local highCoolingFactor, overheatFactor, coldShockFactor = 0, 0, 0
    local coolantQualityFactor, coolantQualityCurveFactor = 0, 0
    local coolantQuality = math.clamp(
        tonumber(spec.consumables.coolant.quality) or 1.0,
        0.0,
        1.0
    )
    local wearRate = 1.0

    if not systemData.enabled then
        return
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted()
        and not AdvancedDamageSystem.getIsElectricVehicle(self) then
        local lastRpm = spec_motorized.motor:getLastModulatedMotorRpm()
        local maxRpm = spec_motorized.motor.maxRpm
        local rpmLoad = lastRpm / maxRpm

        highCoolingFactor = calculateHighCoolingFactor(spec, C)
        overheatFactor = calculateCoolingOverheatFactor(spec, C)
        coldShockFactor = calculateCoolingColdShockFactor(self, spec, rpmLoad, C)
        coolantQualityFactor, coolantQualityCurveFactor = calculateCoolantQualityFactor(
            coolantQuality,
            C
        )
        wearRate = wearRate + highCoolingFactor + overheatFactor + coldShockFactor
        wearRate = applyCoolingIdlingWearRate(spec, wearRate, overheatFactor, coldShockFactor, C)
        wearRate = wearRate + coolantQualityFactor
    else
        wearRate = applyDowntimeWearRate(spec, wearRate)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        coolantQualityFactor = coolantQualityFactor,
        coolantQualityCurveFactor = coolantQualityCurveFactor,
        coolantQuality = coolantQuality,
        highCoolingFactor = highCoolingFactor,
        overheatFactor = overheatFactor,
        coldShockFactor = coldShockFactor
    })
end

-- ==========================================================
--                        ELECTRICAL WEAR
-- ==========================================================

local function calculateElectricalLightsFactor(vehicle, C)
    if vehicle.spec_lights == nil or vehicle.getLightsTypesMask == nil then
        return 0
    end

    local lightsSpec = vehicle.spec_lights
    local lightsMask = tonumber(vehicle:getLightsTypesMask()) or 0
    local maxLightStateMask = tonumber(lightsSpec.maxLightStateMask) or 0
    local activeMainLightsMask = lightsMask

    if maxLightStateMask > 0 and bitAND ~= nil then
        activeMainLightsMask = bitAND(lightsMask, maxLightStateMask)
    end

    return activeMainLightsMask > 0 and (C.LIGHTS_FACTOR_MULTIPLIER or 0) or 0
end

local function calculateElectricalWeatherExposureFactor(spec, C)
    if spec.isUnderRoof then
        return 0
    end

    local weatherType = ADS_Main.currentWeather
    if weatherType == WeatherType.RAIN then
        return C.RAIN_FACTOR_MULTIPLIER or 0
    elseif weatherType == WeatherType.SNOW then
        return C.SNOW_FACTOR_MULTIPLIER or 0
    elseif weatherType == WeatherType.HAIL then
        return C.HAIL_FACTOR_MULTIPLIER or C.HALL_FACTOR_MULTIPLIER or 0
    end

    return 0
end

local function updateElectricalCrankingFactor(spec, systemData, dt, C)
    systemData.crankingTimer = systemData.crankingTimer or 0
    if not (spec.adsVehicleCapabilities ~= nil
            and spec.adsVehicleCapabilities.isElectricVehicle == true)
        and spec.isCranking then
        systemData.crankingTimer = math.min(systemData.crankingTimer + dt, 10000)
        if systemData.crankingTimer > 3500 then
            return C.CRANKING_STRESS_MULTIPLIER
        end
    else
        systemData.crankingTimer = math.max(systemData.crankingTimer - dt / 100, 0)
    end

    return 0
end

local function calculateElectricalOverheatFactor(spec, C)
    if (spec.engineTemperature or -99) <= C.OVERHEAT_FACTOR_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.OVERHEAT_FACTOR_THRESHOLD, false, 120)
    factor = factor * (C.OVERHEAT_FACTOR_MULTIPLIER or 0)

    return math.min(factor, C.OVERHEAT_FACTOR_MULTIPLIER or factor)
end

local function calculateElectricalVibrationFactor(vibState, C)
    local vibThreshold = tonumber(C.VIB_FACTOR_THRESHOLD) or 0.12
    if (tonumber(vibState.smoothed or 0) or 0) <= vibThreshold then
        return 0
    end

    local vibMaxSignal = tonumber(C.VIB_FACTOR_MAX_SIGNAL) or 0.22
    local vibMaxForCurve = math.max(vibMaxSignal, vibThreshold + 0.001)
    local vibFieldMultiplier = tonumber(vibState.fieldMultiplier or 1) or 1
    local vibMultiplier = (tonumber(C.VIB_FACTOR_MULTIPLIER) or 4.0) * vibFieldMultiplier
    local factor = ADS_Utils.calculateQuadraticMultiplier(tonumber(vibState.smoothed or 0) or 0, vibThreshold, false, vibMaxForCurve)
    factor = factor * vibMultiplier

    return math.min(factor, vibMultiplier)
end

local function applyElectricalDowntimeWearRate(spec, wearRate, lightsFactor, crankingStressFactor)
    if lightsFactor == 0 and crankingStressFactor == 0 then
        return applyDowntimeWearRate(spec, wearRate)
    end

    return wearRate
end

function M.updateElectricalSystem(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.electrical.name)
    local systemData = spec.systems.electrical
    if systemData == nil then return end
    local vibState = spec.chassisVibState or {}
    local vibSignal = tonumber(vibState.signal or 0) or 0
    local vibRaw = tonumber(vibState.raw or 0) or 0
    local vibFieldMultiplier = tonumber(vibState.fieldMultiplier or 1) or 1
    local weatherExposureFactor, lightsFactor, overheatFactor, crankingStressFactor, vibFactor = 0, 0, 0, 0, 0
    local C = ADS_Config.WEAR.ELECTRICAL_FACTOR_DATA
    local wearRate = 1.0

    if not systemData.enabled then
        return
    end

    lightsFactor = calculateElectricalLightsFactor(self, C)
    weatherExposureFactor = calculateElectricalWeatherExposureFactor(spec, C)
    crankingStressFactor = updateElectricalCrankingFactor(spec, systemData, dt, C)
    wearRate = wearRate + lightsFactor + weatherExposureFactor + crankingStressFactor

    if self:getIsMotorStarted()
        and not AdvancedDamageSystem.getIsElectricVehicle(self) then
        overheatFactor = calculateElectricalOverheatFactor(spec, C)
        vibFactor = calculateElectricalVibrationFactor(vibState, C)
        wearRate = wearRate + overheatFactor + vibFactor
    else
        wearRate = applyElectricalDowntimeWearRate(spec, wearRate, lightsFactor, crankingStressFactor)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        crankingStressFactor = crankingStressFactor,
        crankingTimer = systemData.crankingTimer or 0,
        weatherExposureFactor = weatherExposureFactor,
        lightsFactor = lightsFactor,
        overheatFactor = overheatFactor,
        vibFactor = vibFactor,
        vibSignal = vibSignal,
        vibRaw = vibRaw,
        vibFieldMultiplier = vibFieldMultiplier
    })
end

-- ==========================================================
--                        CHASSIS WEAR
-- ==========================================================

local function calculateChassisVibrationFactor(vibState, C)
    local vibThreshold = tonumber(C.VIB_FACTOR_THRESHOLD) or 0.12
    if (tonumber(vibState.smoothed or 0) or 0) <= vibThreshold then
        return 0
    end

    local vibMaxSignal = tonumber(C.VIB_FACTOR_MAX_SIGNAL) or 0.22
    local vibMaxForCurve = math.max(vibMaxSignal, vibThreshold + 0.001)
    local vibFieldMultiplier = tonumber(vibState.fieldMultiplier or 1) or 1
    local vibMultiplier = (tonumber(C.VIB_FACTOR_MULTIPLIER) or 4.0) * vibFieldMultiplier
    local factor = ADS_Utils.calculateQuadraticMultiplier(tonumber(vibState.smoothed or 0) or 0, vibThreshold, false, vibMaxForCurve)
    factor = factor * vibMultiplier

    return math.min(factor, vibMultiplier)
end

local function calculateChassisBrakeMassFactor(brakeState, speed, trailerMass, hpBrakeMassRatio, ratioThreshold, fullEffectRatio, brakePedal, C)
    local speedThreshold = tonumber(C.BRAKE_MASS_SPEED_THRESHOLD) or 2.0
    if trailerMass <= 0.1 or not brakeState.isBraking or speed <= speedThreshold or hpBrakeMassRatio >= ratioThreshold then
        return 0
    end

    local ratioFactor = ADS_Utils.calculateQuadraticMultiplier(hpBrakeMassRatio, ratioThreshold, true, fullEffectRatio)
    local multiplier = tonumber(C.BRAKE_MASS_FACTOR_MULTIPLIER) or 6.0
    local factor = ratioFactor * brakePedal * multiplier

    return math.min(factor, tonumber(C.BRAKE_MASS_FACTOR_MULTIPLIER) or factor)
end

local function calculateChassisSteerLoadFactor(steerState, speed, groundContact, isMoving, steerRateFactor, groundFrictionFactor, C)
    local speedThreshold = tonumber(C.STEER_LOAD_SPEED_THRESHOLD) or 4.0
    if speedThreshold <= 0 or not steerState.isLowSpeedActive or groundContact <= 0 or not isMoving then
        return 0, 0
    end

    local lowSpeedFactor = ADS_Utils.calculateQuadraticMultiplier(math.clamp(speed, 0, speedThreshold), speedThreshold, true)
    if lowSpeedFactor <= 0 then
        return 0, lowSpeedFactor
    end

    local factor = lowSpeedFactor * steerRateFactor * (tonumber(C.STEER_LOAD_FACTOR_MULTIPLIER) or 5.0) * groundFrictionFactor
    return factor, lowSpeedFactor
end

local function applyChassisIdlingWearRate(wearRate, C)
    return wearRate * C.CHASSIS_IDLING_MULTIPLIER
end

local function calculateChassisLubricationFactor(spec, C)
    if not (spec.adsVehicleCapabilities ~= nil
            and spec.adsVehicleCapabilities.frontAxleSteeringLubricationEnabled == true) then
        return 0, 1.0
    end

    local lubricationLevel = math.clamp(tonumber(spec.consumables.chassisLubrication.level) or 1.0, 0.0, 1.0)
    local curve = ADS_Utils.calculateQuadraticMultiplier(lubricationLevel, 0.5, true, 0.0)
    return curve * (tonumber(C.LUBRICATION_FACTOR_MULTIPLIER) or 5.0), lubricationLevel
end

function M.updateChassisSystem(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.chassis.name)
    local systemData = spec.systems.chassis
    local lubricationFactor, lubricationLevel, vibFactor, steerLoadFactor = 0, 1.0, 0, 0
    local vibState = spec.chassisVibState or {}
    local steerState = spec.chassisSteerState or {}
    local brakeState = spec.chassisBrakeState or {}
    local vibSignal = tonumber(vibState.signal or 0) or 0
    local vibRaw = tonumber(vibState.raw or 0) or 0
    local vibWheelCount = tonumber(vibState.wheelCount or 0) or 0
    local vibSpeedFactor = tonumber(vibState.speedFactor or 0) or 0
    local vibAvgDensityType = tonumber(vibState.avgDensityType or 0) or 0
    local vibFieldMultiplier = tonumber(vibState.fieldMultiplier or 1) or 1
    local steerLowSpeedFactor = 0
    local steerGroundFrictionCoeff = math.max(tonumber(spec.avgTireGroundFrictionCoeff) or 0, 0)
    local steerGroundFrictionFactor = steerGroundFrictionCoeff ^ 2
    local steerGroundContact = tonumber(steerState.groundContact or 0) or 0
    local steerRateFactor = tonumber(steerState.rateFactor or 0) or 0
    local steerDeltaRate = tonumber(steerState.deltaRate or 0) or 0
    local steerMoving = steerState.isMoving == true
    local brakeMassFactor = 0
    local isTruck = AdvancedDamageSystem.getVehicleCapability(self, "usesTruckMassModel")
    local trailerMass = math.max(tonumber(brakeState.trailerMass or 0) or 0, 0)
    local hpBrakeMassRatio = isTruck
        and (tonumber(brakeState.hpGrossMassRatio or 100) or 100)
        or (tonumber(brakeState.hpTrailerMassRatio or brakeState.hpMassRatio or 100) or 100)
    local brakePedal = tonumber(brakeState.pedal or 0) or 0
    local C = ADS_Config.WEAR.CHASSIS_FACTOR_DATA
    local brakeMassRatioThreshold = isTruck
        and (tonumber(C.BRAKE_MASS_TRUCK_RATIO_THRESHOLD) or 6.0)
        or (tonumber(C.BRAKE_MASS_RATIO_THRESHOLD) or 10.0)
    local brakeMassFullEffectRatio = isTruck
        and (tonumber(C.BRAKE_MASS_TRUCK_RATIO_FULL_EFFECT) or 3.0)
        or (tonumber(C.BRAKE_MASS_RATIO_FULL_EFFECT) or 5.0)
    local wearRate = 1.0

    if not systemData.enabled then
        return
    end

    local speed = tonumber(self.getLastSpeed ~= nil and self:getLastSpeed() or 0) or 0

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() then
        if speed > 0.003 then
            vibFactor = calculateChassisVibrationFactor(vibState, C)
            brakeMassFactor = calculateChassisBrakeMassFactor(brakeState, speed, trailerMass, hpBrakeMassRatio, brakeMassRatioThreshold, brakeMassFullEffectRatio, brakePedal, C)
            wearRate = wearRate + vibFactor + brakeMassFactor
        else
            wearRate = applyChassisIdlingWearRate(wearRate, C)
        end

        steerLoadFactor, steerLowSpeedFactor = calculateChassisSteerLoadFactor(steerState, speed, steerGroundContact, steerMoving, steerRateFactor, steerGroundFrictionFactor, C)
        wearRate = wearRate + steerLoadFactor

        lubricationFactor, lubricationLevel = calculateChassisLubricationFactor(spec, C)
        wearRate = wearRate + lubricationFactor
    else
        wearRate = applyDowntimeWearRate(spec, wearRate)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        lubricationFactor = lubricationFactor,
        lubricationLevel = lubricationLevel,
        vibFactor = vibFactor,
        vibSignal = vibSignal,
        vibRaw = vibRaw,
        vibWheelCount = vibWheelCount,
        vibSpeedFactor = vibSpeedFactor,
        vibSpeedKmh = speed,
        vibAvgDensityType = vibAvgDensityType,
        vibFieldMultiplier = vibFieldMultiplier,
        steerLoadFactor = steerLoadFactor,
        steerLowSpeedFactor = steerLowSpeedFactor,
        steerGroundFrictionCoeff = steerGroundFrictionCoeff,
        steerGroundFrictionFactor = steerGroundFrictionFactor,
        steerRateFactor = steerRateFactor,
        steerDeltaRate = steerDeltaRate,
        steerGroundContact = steerGroundContact,
        steerMoving = steerMoving,
        brakeMassFactor = brakeMassFactor,
        brakeMassRatio = hpBrakeMassRatio,
        brakeMassBasis = isTruck and "gcw" or "trailer",
        brakePedal = brakePedal
    })
end

-- ==========================================================
--                        FUEL SYSTEM WEAR
-- ==========================================================

local function calculateLowFuelStarvationFactor(fuelLevel, motorLoad, C)
    if fuelLevel >= C.LOW_FUEL_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(fuelLevel, C.LOW_FUEL_THRESHOLD, true)
    local motorLoadInfluence = 1 + ADS_Utils.calculateQuadraticMultiplier(motorLoad, 0.70, false)

    return factor * motorLoadInfluence * C.LOW_FUEL_FACTOR_MULTIPLIER
end

local function calculateColdFuelFactor(fuelTemperature, motorLoad, C)
    if fuelTemperature >= C.COLD_FUEL_THRESHOLD or motorLoad <= 0.5 then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(fuelTemperature, C.COLD_FUEL_THRESHOLD, true)
    local motorLoadInfluence = ADS_Utils.calculateQuadraticMultiplier(motorLoad, 0.50, false)
    factor = factor * motorLoadInfluence * C.COLD_FUEL_FACTOR_MULTIPLIER

    return math.min(factor, C.COLD_FUEL_FACTOR_MULTIPLIER or factor)
end

local function calculateIdleDepositFactor(fuelState, C)
    local idleTimer = math.max(tonumber(fuelState.idleTimer) or 0, 0)
    if idleTimer < C.IDLE_DEPOSIT_FACTOR_TIMER_THRESHOLD then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(
        idleTimer,
        C.IDLE_DEPOSIT_FACTOR_TIMER_THRESHOLD,
        false,
        C.IDLE_DEPOSIT_FACTOR_MAX_TIMER
    )

    return factor * C.IDLE_DEPOSIT_FACTOR_MULTIPLIER
end

local function calculateHighPressureFactor(currentFuelUsageRatio, C)
    local threshold = tonumber(C.HIGH_PRESSURE_FACTOR_THRESHOLD) or 0.8
    if currentFuelUsageRatio <= threshold then
        return 0
    end

    local factor = ADS_Utils.calculateQuadraticMultiplier(currentFuelUsageRatio, threshold, false)
    return math.min(factor * C.HIGH_PRESSURE_FACTOR_MULTIPLIER, C.HIGH_PRESSURE_FACTOR_MULTIPLIER)
end

local function calculateFuelFilterFactor(fuelFilterClogging, C)
    local threshold = tonumber(C.FUEL_FILTER_FACTOR_THRESHOLD) or 0.5
    local multiplier = math.max(tonumber(C.FUEL_FILTER_FACTOR_MULTIPLIER) or 0, 0)
    local clogging = math.clamp(tonumber(fuelFilterClogging) or 0, 0.0, 1.0)
    local curveFactor = ADS_Utils.calculateQuadraticMultiplier(clogging, threshold, false, 1.0)
    return math.min(curveFactor * multiplier, multiplier), curveFactor
end

function M.updateFuelSystem(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.fuel.name)
    local systemData = spec.systems.fuel
    if systemData == nil then return end
    local lowFuelStarvationFactor, coldFuelFactor = 0, 0
    local fuelFilterFactor, fuelFilterCurveFactor = 0, 0
    local fuelLevel, fuelTemperature, idleDepositFactor, highPressureFactor = 0, 0, 0, 0
    local fuelFilterClogging = math.clamp(tonumber(spec.consumables.fuelFilter.clogging) or 0, 0.0, 1.0)
    local currentFuelUsageRatio = 0
    local C = ADS_Config.WEAR.FUEL_FACTOR_DATA
    local wearRate = 1.0
    local fuelState = spec.fuelState or {}

    if not systemData.enabled then
        return
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted()
        and not AdvancedDamageSystem.getIsElectricVehicle(self) then
        local motorLoad = self:getMotorLoadPercentage()
        fuelLevel = tonumber(fuelState.level or 0) or 0
        currentFuelUsageRatio = tonumber(fuelState.currentUsageRatio or 0) or 0
        fuelTemperature = tonumber(fuelState.temperature or 0) or 0
        lowFuelStarvationFactor = calculateLowFuelStarvationFactor(fuelLevel, motorLoad, C)
        coldFuelFactor = calculateColdFuelFactor(fuelTemperature, motorLoad, C)
        idleDepositFactor = calculateIdleDepositFactor(fuelState, C)
        highPressureFactor = calculateHighPressureFactor(currentFuelUsageRatio, C)
        fuelFilterFactor, fuelFilterCurveFactor = calculateFuelFilterFactor(fuelFilterClogging, C)
        wearRate = wearRate
            + lowFuelStarvationFactor
            + coldFuelFactor
            + idleDepositFactor
            + highPressureFactor
            + fuelFilterFactor
    else
        wearRate = applyDowntimeWearRate(spec, wearRate)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        fuelFilterFactor = fuelFilterFactor,
        fuelFilterCurveFactor = fuelFilterCurveFactor,
        fuelFilterClogging = fuelFilterClogging,
        lowFuelStarvationFactor = lowFuelStarvationFactor,
        coldFuelFactor = coldFuelFactor,
        idleDepositFactor = idleDepositFactor,
        highPressureFactor = highPressureFactor,
        currentFuelUsageRatio = currentFuelUsageRatio,
        idleTimer = tonumber(fuelState.idleTimer or 0) or 0,
        fuelLevel = fuelLevel,
        fuelTemperature = fuelTemperature
    })
end

-- ==========================================================
--                        WORK PROCESS WEAR
-- ==========================================================

local function applyWorkProcessIdlingWearRate(isTurnedOn, wearRate, C)
    if not isTurnedOn then
        return wearRate * C.WORKPROCESSS_IDLING_MULTIPLIER
    end

    return wearRate
end

local function calculateWetCropFactor(isTurnedOn, isWetWeather, isHarvestingInProcess, C)
    if isTurnedOn and isWetWeather and isHarvestingInProcess then
        return C.WET_CROP_FACTOR_MULTIPLIER
    end

    return 0
end

local function calculateWorkProcessLubricationFactor(spec, isTurnedOn, C)
    if not isTurnedOn
        or not (spec.adsVehicleCapabilities ~= nil
            and spec.adsVehicleCapabilities.workUnitLubricationEnabled == true) then
        return 0
    end

    local lubricationLevel = math.clamp(tonumber(spec.consumables.workUnitLubrication.level) or 1.0, 0.0, 1.0)
    local factor = ADS_Utils.calculateQuadraticMultiplier(lubricationLevel, 0.5, true, 0.0)

    return factor * (C.LUBRICATION_FACTOR_MULTIPLIER or 0)
end

function M.updateWorkProcessSystem(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.workprocess.name)
    local systemData = ensureSystemData(spec, systemKey)
    local expiredServiceFactor = 0
    local wetCropFactor, lubricationFactor = 0, 0
    local C = ADS_Config.WEAR.WORKPROCESS_FACTOR_DATA
    local wearRate = 1.0

    if not systemData.enabled then
        return
    end

    local isMotorStarted = self.getIsMotorStarted ~= nil and self:getIsMotorStarted()
    local isTurnedOn = self.getIsTurnedOn ~= nil and self:getIsTurnedOn()

    local currentWeather = ADS_Main.currentWeather
    local isHail = (WeatherType.HAIL ~= nil and currentWeather == WeatherType.HAIL) or (WeatherType.HALL ~= nil and currentWeather == WeatherType.HALL)
    local isWetWeather = currentWeather == WeatherType.RAIN or currentWeather == WeatherType.SNOW or isHail
    local isHarvestingInProcess = spec.isHarvesting == true

    if isMotorStarted
        and not AdvancedDamageSystem.getIsElectricVehicle(self) then
        wearRate = applyWorkProcessIdlingWearRate(isTurnedOn, wearRate, C)
        wetCropFactor = calculateWetCropFactor(isTurnedOn, isWetWeather, isHarvestingInProcess, C)
        lubricationFactor = calculateWorkProcessLubricationFactor(spec, isTurnedOn, C)
        expiredServiceFactor = getExpiredServiceFactor(spec.serviceLevel, C.SERVICE_EXPIRED_MULTIPLIER)
        wearRate = wearRate + wetCropFactor + lubricationFactor + expiredServiceFactor
    else
        wearRate = applyDowntimeWearRate(spec, wearRate)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        expiredServiceFactor = expiredServiceFactor,
        wetCropFactor = wetCropFactor,
        lubricationFactor = lubricationFactor,
        lubricationLevel = math.clamp(tonumber(spec.consumables.workUnitLubrication.level) or 1.0, 0.0, 1.0)
    })
end

-- ==========================================================
--                        REINITIALIZATION
-- ==========================================================

local function getVehicleReinitializationBlockReason(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or spec == nil or vehicle.isDeleted == true then
        return "INVALID"
    end
    if not vehicle.isServer then
        return "SERVER_ONLY"
    end
    if vehicle.getIsADSExcluded == nil or vehicle:getIsADSExcluded() then
        return "EXCLUDED"
    end

    local shopConfigPropertyState = VehiclePropertyState ~= nil and VehiclePropertyState.SHOP_CONFIG or nil
    if vehicle.propertyState == "SHOP_CONFIG"
        or (shopConfigPropertyState ~= nil and vehicle.propertyState == shopConfigPropertyState) then
        return "SHOP_CONFIG"
    end

    local isServiceActive = spec.currentState ~= AdvancedDamageSystem.STATUS.READY
        and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN
    if isServiceActive
        or spec.plannedState ~= AdvancedDamageSystem.STATUS.READY
        or (tonumber(spec.maintenanceTimer) or 0) > 0 then
        return "BUSY"
    end

    if spec.fieldInspection ~= nil and spec.fieldInspection.isActive == true then
        return "BUSY"
    end

    return nil
end

function M.reinitializeVehicle(vehicle)
    local blockReason = getVehicleReinitializationBlockReason(vehicle)
    if blockReason ~= nil then
        return false, nil, blockReason
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local ok, targetCondition = M.initializeVehicleConditionFromVanillaPrice(vehicle, true)
    if not ok then
        return false, nil, "INITIALIZATION_FAILED"
    end

    ADS_Maintenance.resetServiceState(vehicle)
    M.resetFactorStatsForVehicle(vehicle)

    if vehicle.spec_enterable ~= nil and vehicle.spec_enterable.setIsTabbable ~= nil then
        vehicle.spec_enterable:setIsTabbable(true)
    end

    local initialEntry = ADS_Maintenance.resetLogWithBaseline(vehicle)

    vehicle:updateConditionLevel()
    spec._prevConditionLevel = spec.conditionLevel
    vehicle:recalculateAndApplyEffects()
    vehicle:recalculateAndApplyIndicators()
    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)

    if initialEntry ~= nil then
        ADS_LogEntrySyncEvent.replaceOnClients(vehicle, initialEntry)
    end

    return true, targetCondition, nil
end

function M.reinitializeAllVehicles()
    if g_currentMission == nil or not g_currentMission:getIsServer()
        or ADS_Main == nil or ADS_Main.vehicles == nil then
        return 0, 0, 0
    end

    local reinitializedCount = 0
    local busyCount = 0
    local skippedCount = 0

    for _, vehicle in pairs(ADS_Main.vehicles) do
        local callOk, wasReinitialized, _, reason = pcall(M.reinitializeVehicle, vehicle)
        if callOk and wasReinitialized then
            reinitializedCount = reinitializedCount + 1
        elseif callOk and reason == "BUSY" then
            busyCount = busyCount + 1
        else
            skippedCount = skippedCount + 1
            if not callOk then
                print(string.format(
                    "ADS Error: Failed to reinitialize a fleet vehicle: %s",
                    tostring(wasReinitialized)
                ))
            end
        end
    end

    return reinitializedCount, busyCount, skippedCount
end

-- ==========================================================
--                        OVERWRITTEN FUNCTIONS
-- ==========================================================

function M.updateDamageAmount(wearable, superFunc, dt)
	if wearable.spec_AdvancedDamageSystem ~= nil and not wearable:getIsADSExcluded() then
		return 0
	else
		return superFunc(wearable, dt)
	end
end

function M.setOperatingTime(self, superFunc, operatingTime, isLoading)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and not self:getIsADSExcluded() and not isLoading and not spec._allowAdsOperatingTimeWrite then
        return
    end

    superFunc(self, operatingTime, isLoading)
end

function M.getSellPrice(self, superFunc)
	if self.spec_AdvancedDamageSystem ~= nil and not self:getIsADSExcluded() then
		local overallCondition = self:getConditionLevel() or 1.0
        local price = self:getPrice() or 0
        local repaintPrice = Wearable.calculateRepaintPrice(price, self:getWearTotalAmount()) * 0.25
        local repairPrice = self:getServicePrice(
            AdvancedDamageSystem.STATUS.REPAIR,
            AdvancedDamageSystem.REPAIR_TYPES.MEDIUM,
            AdvancedDamageSystem.PART_TYPES.OEM, false, AdvancedDamageSystem.WORKSHOP.DEALER, true)
        return math.clamp(price * overallCondition - repaintPrice - repairPrice, price * 0.03, price * 0.8)
	else
		return superFunc(self)
	end
end

-- ==========================================================
--                        GETTERS
-- ==========================================================

function M.getServiceLevel(self)
    return self.spec_AdvancedDamageSystem.serviceLevel
end

function M.getConditionLevel(self)
    return self.spec_AdvancedDamageSystem.conditionLevel
end

function M.getSystemConditionLevel(self, systemName)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, systemName)
    return spec.systems[systemKey].condition
end

function M.getSystemStressLevel(self, systemName)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, systemName)
    return spec.systems[systemKey].stress
end
function M.getBrandReliability(vehicle, storeItem)
    local year = 2005
    local brandName = 'LIZARD'
    local name = 'LIZARD'

    if vehicle ~= nil then
        name = vehicle:getName()
        local brand = g_brandManager:getBrandByIndex(vehicle:getBrand())
        if not brand then
            return 1.0, 1.0
        end

        local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        if storeItem.specs ~= nil and storeItem.specs.year ~= nil then
            local newYear =  tonumber(storeItem.specs.year)
            if newYear ~= nil then
                year = newYear
            end
        end
        brandName = brand.name

    elseif storeItem ~= nil then
        name = storeItem.name
        brandName = storeItem.brandNameRaw
        if storeItem.specs ~= nil and storeItem.specs.year ~= nil then
            local newYear =  tonumber(storeItem.specs.year)
            if newYear ~= nil then
                year = newYear
            end
        end
    end

    local yearFactor = 0
    if year < ADS_Config.WEAR.RELIABILITY_YEAR_FACTOR_THRESHOLD then
        yearFactor = math.max(ADS_Config.WEAR.RELIABILITY_YEAR_FACTOR_THRESHOLD - year, 0) * ADS_Config.WEAR.RELIABILITY_YEAR_FACTOR
    end

    local modelData = ADS_Config.WEAR.BRANDS[name]

    if modelData ~= nil then
        return modelData[1], modelData[2]
    end

    local brandData = ADS_Config.WEAR.BRANDS[brandName]

    if brandData ~= nil then
        return brandData[1], brandData[2] + yearFactor
    else
        return 1.0, 1.0
    end
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "getServiceLevel", M.getServiceLevel)
    SpecializationUtil.registerFunction(vehicleType, "getConditionLevel", M.getConditionLevel)
    SpecializationUtil.registerFunction(vehicleType, "getSystemConditionLevel", M.getSystemConditionLevel)
    SpecializationUtil.registerFunction(vehicleType, "getSystemStressLevel", M.getSystemStressLevel)
    SpecializationUtil.registerFunction(vehicleType, "updateServiceLevel", M.updateServiceLevel)
    SpecializationUtil.registerFunction(vehicleType, "updateConditionLevel", M.updateConditionLevel)
    SpecializationUtil.registerFunction(vehicleType, "updateSystemConditionAndStress", M.updateSystemConditionAndStress)
    SpecializationUtil.registerFunction(vehicleType, "updateEngineSystem", M.updateEngineSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateTransmissionSystem", M.updateTransmissionSystem)
    SpecializationUtil.registerFunction(vehicleType, "getTransmissionType", getTransmissionType)
    SpecializationUtil.registerFunction(vehicleType, "updateHydraulicsSystem", M.updateHydraulicsSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateCoolingSystem", M.updateCoolingSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateElectricalSystem", M.updateElectricalSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateChassisSystem", M.updateChassisSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateFuelSystem", M.updateFuelSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateWorkProcessSystem", M.updateWorkProcessSystem)
    SpecializationUtil.registerFunction(vehicleType, "applyInstantDamageToSystem", M.applyInstantDamageToSystem)
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateDamageAmount", M.updateDamageAmount)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSellPrice", M.getSellPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "setOperatingTime", M.setOperatingTime)
end

function M.installCompatibilityAliases()
    AdvancedDamageSystem.FACTOR_STATS_ALIASES = M.FACTOR_STATS_ALIASES
    AdvancedDamageSystem.resetFactorStatsForVehicle = M.resetFactorStatsForVehicle
    AdvancedDamageSystem.getTransmissionType = getTransmissionType
    AdvancedDamageSystem.getTransmissionNameFromXML = getTransmissionNameFromXML
    AdvancedDamageSystem.initializeVehicleConditionFromVanillaPrice = M.initializeVehicleConditionFromVanillaPrice
    AdvancedDamageSystem.reinitializeVehicle = M.reinitializeVehicle
    AdvancedDamageSystem.reinitializeAllVehicles = M.reinitializeAllVehicles
    AdvancedDamageSystem.getBrandReliability = M.getBrandReliability
    AdvancedDamageSystem.getServiceLevel = M.getServiceLevel
    AdvancedDamageSystem.getConditionLevel = M.getConditionLevel
    AdvancedDamageSystem.getSystemConditionLevel = M.getSystemConditionLevel
    AdvancedDamageSystem.getSystemStressLevel = M.getSystemStressLevel
    AdvancedDamageSystem.updateServiceLevel = M.updateServiceLevel
    AdvancedDamageSystem.updateConditionLevel = M.updateConditionLevel
    AdvancedDamageSystem.updateSystemConditionAndStress = M.updateSystemConditionAndStress
    AdvancedDamageSystem.updateEngineSystem = M.updateEngineSystem
    AdvancedDamageSystem.updateTransmissionSystem = M.updateTransmissionSystem
    AdvancedDamageSystem.updateHydraulicsSystem = M.updateHydraulicsSystem
    AdvancedDamageSystem.updateCoolingSystem = M.updateCoolingSystem
    AdvancedDamageSystem.updateElectricalSystem = M.updateElectricalSystem
    AdvancedDamageSystem.updateChassisSystem = M.updateChassisSystem
    AdvancedDamageSystem.updateFuelSystem = M.updateFuelSystem
    AdvancedDamageSystem.updateWorkProcessSystem = M.updateWorkProcessSystem
    AdvancedDamageSystem.applyInstantDamageToSystem = M.applyInstantDamageToSystem
    AdvancedDamageSystem.updateDamageAmount = M.updateDamageAmount
    AdvancedDamageSystem.setOperatingTime = M.setOperatingTime
    AdvancedDamageSystem.getSellPrice = M.getSellPrice
end
