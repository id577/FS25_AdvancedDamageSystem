ADS_VehicleProfile = ADS_VehicleProfile or {}

local M = ADS_VehicleProfile

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getProfile(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return nil
    end

    spec.vehicleProfile = spec.vehicleProfile or {}
    return spec.vehicleProfile
end

local function cacheTransmissionType(vehicle, transmissionType)
    local profile = getProfile(vehicle)
    if profile ~= nil then
        profile.transmissionType = transmissionType
    end

    return transmissionType
end

local function resolveVehicleYear(vehicle)
    local year = 2000
    local storeItem = g_storeManager ~= nil and vehicle ~= nil and vehicle.configFileName ~= nil
        and g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        or nil

    if storeItem ~= nil and storeItem.specs ~= nil and tonumber(storeItem.specs.year) ~= nil then
        year = tonumber(storeItem.specs.year)
    end

    return year
end

-- ==========================================================
--                    RELIABILITY PROFILE
-- ==========================================================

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
    if year < ADS_Config.VEHICLE_PROFILE.RELIABILITY_YEAR_FACTOR_THRESHOLD then
        yearFactor = math.max(ADS_Config.VEHICLE_PROFILE.RELIABILITY_YEAR_FACTOR_THRESHOLD - year, 0)
            * ADS_Config.VEHICLE_PROFILE.RELIABILITY_YEAR_FACTOR
    end

    local modelData = ADS_Config.VEHICLE_PROFILE.BRANDS[name]

    if modelData ~= nil then
        return modelData[1], modelData[2]
    end

    local brandData = ADS_Config.VEHICLE_PROFILE.BRANDS[brandName]

    if brandData ~= nil then
        return brandData[1], brandData[2] + yearFactor
    else
        return 1.0, 1.0
    end
end

-- ==========================================================
--                       TRANSMISSION
-- ==========================================================

function M.getTransmissionNameFromXML(vehicle)
    if vehicle == nil then
        return nil
    end

    local profile = getProfile(vehicle)
    if profile ~= nil and profile.isTransmissionNameResolved then
        return profile.transmissionName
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

    if profile ~= nil then
        profile.transmissionName = name
        profile.isTransmissionNameResolved = true
    end

    return name
end

function M.getTransmissionType(vehicle)
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES
    if vehicle == nil or vehicle.getMotor == nil then
        return transmissionTypes.UNKNOWN
    end

    local profile = getProfile(vehicle)
    if profile ~= nil and profile.transmissionType ~= nil then
        return profile.transmissionType
    end

    local motor = vehicle:getMotor()
    if motor == nil then
        return cacheTransmissionType(vehicle, transmissionTypes.UNKNOWN)
    end

    local transmissionName = M.getTransmissionNameFromXML(vehicle)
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

-- ==========================================================
--                     STATE INITIALIZATION
-- ==========================================================

function M.refresh(vehicle, resolveTransmission)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local profile = getProfile(vehicle)
    if spec == nil or profile == nil then
        return
    end

    profile.year = resolveVehicleYear(vehicle)
    profile.reliability, profile.maintainability = M.getBrandReliability(vehicle)
    profile.transmissionName = nil
    profile.transmissionType = nil
    profile.isTransmissionNameResolved = false

    spec.year = profile.year
    spec.reliability = profile.reliability
    spec.maintainability = profile.maintainability
    if resolveTransmission == true then
        M.getTransmissionType(vehicle)
    end
end

function M.initializeState(vehicle)
    M.refresh(vehicle, false)
end

function M.finalizeLoadedState(vehicle)
    M.refresh(vehicle, true)
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "getTransmissionType", M.getTransmissionType)
end

function M.installCompatibilityAliases()
    AdvancedDamageSystem.getBrandReliability = M.getBrandReliability
    AdvancedDamageSystem.getTransmissionType = M.getTransmissionType
    AdvancedDamageSystem.getTransmissionNameFromXML = M.getTransmissionNameFromXML
    AdvancedDamageSystem.initializeVehicleProfile = M.initializeState
    AdvancedDamageSystem.refreshVehicleProfile = M.refresh
end
