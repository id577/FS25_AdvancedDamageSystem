ADS_VehicleProfile = ADS_VehicleProfile or {}

local M = ADS_VehicleProfile

M.FLUID_CAPACITY_XML_KEY = "vehicle.advancedDamageSystem.fluidCapacities"
M.TURBOCHARGER_XML_KEY = "vehicle.advancedDamageSystem.turbocharger#value"
M.CONSUMABLE_GRADE_XML_KEY = "vehicle.advancedDamageSystem.consumableGrades"
M.COTTON_SPINDLE_XML_KEY = "vehicle.advancedDamageSystem.harvest#spindlePicker"
M.HARVEST_CONVEYOR_XML_KEY = "vehicle.advancedDamageSystem.harvest#unloadingConveyor"
M.HARVEST_INSPECTION_XML_KEY = "vehicle.advancedDamageSystem.harvestInspectionAccess"

local HARVEST_INSPECTION_COMPONENTS = {
    "unloadingAuger", "forageChoppingUnit", "forageDischargeUnit", "rootCropCleaningUnit", "unloadingConveyor",
    "sugarcaneChoppingUnit", "vineShakingUnit", "cottonPickingUnit"
}

-- Consumables sold as fixed-size parts; see ADS_Config.VEHICLE_PROFILE.CONSUMABLE_GRADES.
-- Harvest profiles describe this machine's processing, discharge and routine
-- inspection access, never attached tools. Derived at post-load on every peer.
-- Selected crop-hopper tip animations and confirmed stoppage monitors are derived
-- here as well; no extra persistent or networked fields describe this hardware.
M.GRADED_CONSUMABLES = {"airFilter", "battery"}

-- Calibrated against manufacturer service/refill data across compact and row-crop
-- tractors, articulated/track tractors, combines, trucks, telehandlers and wheel
-- loaders. The formulas intentionally estimate service-fill quantities, not the
-- geometrical volume of every hose and cooler in a hydraulic circuit.
M.FLUID_CAPACITY_LIMITS = {
    light = {
        motorOil = {3.5, 15}, transmissionHydraulicOil = {4, 25}, coolant = {6, 25}
    },
    truck = {
        motorOil = {18, 60}, transmissionHydraulicOil = {12, 65}, coolant = {25, 90}
    },
    tractor = {
        motorOil = {5, 40}, transmissionHydraulicOil = {20, 150}, coolant = {7, 60}
    },
    heavyTractor = {
        motorOil = {25, 90}, transmissionHydraulicOil = {150, 450}, coolant = {35, 150}
    },
    harvester = {
        motorOil = {12, 65}, transmissionHydraulicOil = {50, 200}, coolant = {25, 110}
    },
    compactLoader = {
        motorOil = {6, 20}, transmissionHydraulicOil = {20, 85}, coolant = {10, 40}
    },
    skidSteer = {
        motorOil = {6, 18}, transmissionHydraulicOil = {18, 55}, coolant = {9, 35}
    },
    telehandler = {
        motorOil = {7, 25}, transmissionHydraulicOil = {50, 160}, coolant = {12, 55}
    },
    loader = {
        motorOil = {8, 140}, transmissionHydraulicOil = {35, 900}, coolant = {12, 260}
    },
    agricultural = {
        motorOil = {7, 60}, transmissionHydraulicOil = {30, 220}, coolant = {15, 110}
    }
}

M.TRANSMISSION_CAPACITY_FACTORS = {
    manual = 0.92,
    manual_powershift = 1.00,
    automatic = 1.05,
    powershift = 1.02,
    variable = 1.10,
    unknown = 1.00
}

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

-- Store item of the vehicle with its specs (year, power, transmission...).
-- The game loads store specs lazily, normally when the shop shows the item,
-- so after a savegame load they are still missing and must be loaded here.
local function getVehicleStoreItem(vehicle)
    if g_storeManager == nil or vehicle == nil or vehicle.configFileName == nil then
        return nil
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem ~= nil and storeItem.specs == nil
        and StoreItemUtil ~= nil and StoreItemUtil.loadSpecsFromXML ~= nil then
        pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
    end

    return storeItem
end

-- Production year of a store item, or nil. The "year" spec comes from the
-- FS25_Vehicle_Years mod as a value getter only: it fills specs.year when the
-- shop shows the item or after the mission finished loading, i.e. after the
-- savegame vehicles were loaded. Ask the getter directly when it is missing.
local function getStoreItemYear(storeItem)
    if storeItem == nil or storeItem.specs == nil then
        return nil
    end

    if storeItem.specs.year == nil and g_storeManager ~= nil and g_storeManager.getSpecTypeByName ~= nil then
        local yearSpec = g_storeManager:getSpecTypeByName("year")
        if yearSpec ~= nil and yearSpec.getValueFunc ~= nil then
            pcall(yearSpec.getValueFunc, storeItem, nil)
        end
    end

    return tonumber(storeItem.specs.year)
end

local function resolveVehicleYear(vehicle)
    local year = 2000
    local storeYear = getStoreItemYear(getVehicleStoreItem(vehicle))
    if storeYear ~= nil then
        year = storeYear
    end

    return year
end

local function sanitizePositiveNumber(value)
    local number = tonumber(value)
    if type(number) ~= "number" or number ~= number
        or number == math.huge or number == -math.huge or number <= 0 then
        return nil
    end
    return number
end

local function getSelectedConfigurationValue(value, configurationIndex)
    if type(value) ~= "table" then
        return sanitizePositiveNumber(value)
    end

    local selectedValue = value[configurationIndex] or value[1]
    if type(selectedValue) == "table" then
        selectedValue = selectedValue.value or selectedValue.power or selectedValue[1]
    end
    return sanitizePositiveNumber(selectedValue)
end

local function resolveHorsepower(vehicle)
    local motor = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local motorPowerKw = sanitizePositiveNumber(motor ~= nil and motor.peakMotorPower or nil)
    if motorPowerKw ~= nil then
        return motorPowerKw * 1.36, "motor"
    end

    local motorConfigIndex = math.max(
        tonumber(vehicle ~= nil and vehicle.configurations ~= nil and vehicle.configurations.motor) or 1,
        1
    )
    local storeItem = getVehicleStoreItem(vehicle)
    local storePower = getSelectedConfigurationValue(
        storeItem ~= nil and storeItem.specs ~= nil and storeItem.specs.power or nil,
        motorConfigIndex
    )
    if storePower ~= nil then
        return storePower, "store"
    end

    return nil, "massFallback"
end

local function resolveOwnMassTons(vehicle)
    local storeItem = getVehicleStoreItem(vehicle)
    local storeWeight = getSelectedConfigurationValue(
        storeItem ~= nil and storeItem.specs ~= nil and storeItem.specs.weight or nil,
        1
    )
    if storeWeight ~= nil then
        -- Store weights are normally kilograms. Unlike the live physics mass,
        -- this value is not inflated by fuel, grain or other current fill levels.
        return storeWeight > 100 and storeWeight / 1000 or storeWeight
    end

    local massTons = sanitizePositiveNumber(
        vehicle ~= nil and vehicle.getTotalMass ~= nil and vehicle:getTotalMass(true) or nil
    )
    return massTons or 1.0
end

local function containsAny(value, fragments)
    local normalized = string.lower(tostring(value or ""))
    for _, fragment in ipairs(fragments) do
        if string.find(normalized, fragment, 1, true) ~= nil then
            return true
        end
    end
    return false
end

local function hasStoreCategory(capabilities, fragments)
    for _, categoryName in ipairs(capabilities ~= nil and capabilities.storeCategories or {}) do
        if containsAny(categoryName, fragments) then
            return true
        end
    end
    return false
end

local function resolveFluidCapacityFamily(vehicle, horsepower, massTons)
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle) or {}
    local vehicleType = capabilities.resolvedVehicleType or capabilities.baseVehicleType or ""

    if vehicleType == "truck" or containsAny(vehicleType, {"truck", "lorry"})
        or hasStoreCategory(capabilities, {"trucks"}) then
        return "truck"
    end
    if containsAny(vehicleType, {"car", "pickup", "motorbike", "motorcycle"}) then
        return "light"
    end
    if containsAny(vehicleType, {"telehandler", "tele_handler", "teleloader"})
        or hasStoreCategory(capabilities, {"teleload", "telehandler"}) then
        return "telehandler"
    end
    if containsAny(vehicleType, {"skidsteer", "skid_steer"})
        or hasStoreCategory(capabilities, {"skidsteer"}) then
        return "skidSteer"
    end
    if containsAny(vehicleType, {"loader", "excavator", "forwarder", "feller", "woodharvester"})
        or hasStoreCategory(capabilities, {"wheelloader", "frontloadervehicle", "forestryforwarder", "forestryexcavator"}) then
        return massTons < 8 and "compactLoader" or "loader"
    end
    if containsAny(vehicleType, {"combine", "harvester", "balerdrivable", "selfpropelledmower", "woodcrusher"})
        or capabilities.hasHarvestProcessingSystem == true
        or hasStoreCategory(capabilities, {"harvester", "combine", "forageharvester", "cottonharvester"}) then
        return "harvester"
    end
    if containsAny(vehicleType, {"tractor"}) then
        local isHeavy = horsepower >= 350 or massTons >= 14
            or (capabilities.hasCrawlerTracks == true and (horsepower >= 250 or massTons >= 10))
        return isHeavy and "heavyTractor" or "tractor"
    end

    return "agricultural"
end

local function resolveFallbackHorsepower(family, massTons)
    local hpPerTon = {
        light = 70,
        truck = 35,
        tractor = 22,
        heavyTractor = 22,
        harvester = 22,
        compactLoader = 18,
        skidSteer = 24,
        telehandler = 15,
        loader = 14,
        agricultural = 20
    }
    return math.max(massTons * (hpPerTon[family] or 20), 20)
end

local function adaptiveRoundCapacity(value)
    local step = 10
    if value < 50 then
        step = 0.5
    elseif value < 150 then
        step = 1
    elseif value < 300 then
        step = 5
    end
    return math.floor(value / step + 0.5) * step
end

local function finalizeCalculatedCapacity(value, limits)
    return adaptiveRoundCapacity(math.clamp(value, limits[1], limits[2]))
end

local function finalizeOverrideCapacity(value)
    local capacity = sanitizePositiveNumber(value)
    if capacity == nil then
        return nil
    end
    return math.floor(math.clamp(capacity, 0.1, 2000) * 10 + 0.5) / 10
end

local function getFluidCapacityOverrides(vehicle)
    local xmlFile = vehicle ~= nil and vehicle.xmlFile or nil
    if xmlFile == nil or xmlFile.getValue == nil then
        return {}
    end

    local key = M.FLUID_CAPACITY_XML_KEY
    return {
        motorOilLiters = finalizeOverrideCapacity(xmlFile:getValue(key .. "#motorOil")),
        transmissionHydraulicOilLiters = finalizeOverrideCapacity(
            xmlFile:getValue(key .. "#transmissionHydraulicOil")
        ),
        coolantLiters = finalizeOverrideCapacity(xmlFile:getValue(key .. "#coolant"))
    }
end

local function calculateRawFluidCapacities(family, horsepower, massTons, transmissionType)
    local motorOil = 0
    local transmissionHydraulicOil = 0
    local coolant = 0
    local transmissionFactor = M.TRANSMISSION_CAPACITY_FACTORS[transmissionType]
        or M.TRANSMISSION_CAPACITY_FACTORS.unknown

    if family == "light" then
        motorOil = 2.5 + horsepower * 0.012 + massTons * 0.15
        transmissionHydraulicOil = (4 + horsepower * 0.018 + massTons * 0.20) * transmissionFactor
        coolant = 5 + horsepower * 0.020 + massTons * 0.20
    elseif family == "truck" then
        motorOil = 12 + horsepower * 0.050 + massTons * 0.10
        transmissionHydraulicOil = (8 + horsepower * 0.035 + massTons * 0.25) * transmissionFactor
        coolant = 18 + horsepower * 0.040 + massTons * 0.15
            + math.max(horsepower - 550, 0) * 0.080
    elseif family == "tractor" then
        motorOil = 2 + horsepower * 0.090 + massTons * 0.10
            + math.max(horsepower - 130, 0) * 0.045
            - math.max(80 - horsepower, 0) * 0.035
        transmissionHydraulicOil = (16 + horsepower * 0.160 + massTons * 3.0) * transmissionFactor
        coolant = 3 + horsepower * 0.110 + massTons * 0.20
            + math.max(math.min(horsepower - 100, 30), 0) * 0.060
            - math.max(70 - horsepower, 0) * 0.050
    elseif family == "heavyTractor" then
        motorOil = 8 + horsepower * 0.045 + massTons * 0.10
            + math.max(horsepower - 550, 0) * 0.100
        transmissionHydraulicOil = (50 + horsepower * 0.210 + massTons * 2.8) * transmissionFactor
        coolant = 6 + horsepower * 0.070 + massTons * 0.45
            + math.max(horsepower - 650, 0) * 0.180
    elseif family == "harvester" then
        motorOil = 5 + horsepower * 0.060 + massTons * 0.10
            + math.max(horsepower - 400, 0) * 0.040
        transmissionHydraulicOil = (15 + horsepower * 0.090 + massTons * 1.8) * transmissionFactor
        coolant = 12 + horsepower * 0.110 + massTons * 0.15
    elseif family == "compactLoader" then
        motorOil = 4 + horsepower * 0.040 + massTons * 0.25
        transmissionHydraulicOil = 18 + horsepower * 0.080 + massTons * 4.0
        coolant = 4 + horsepower * 0.050 + massTons * 0.70
    elseif family == "skidSteer" then
        motorOil = 4 + horsepower * 0.040 + massTons * 0.25
        transmissionHydraulicOil = 12 + horsepower * 0.080 + massTons * 2.0
        coolant = 5 + horsepower * 0.060 + massTons * 0.80
    elseif family == "telehandler" then
        motorOil = 4 + horsepower * 0.045 + massTons * 0.25
        transmissionHydraulicOil = 30 + horsepower * 0.100 + massTons * 8.5
        coolant = 6 + horsepower * 0.070 + massTons * 0.70
    elseif family == "loader" then
        local extraHeavyMass = math.max(massTons - 40, 0)
        motorOil = 4 + horsepower * 0.040 + massTons * 0.25
            + math.max(massTons - 20, 0) * 0.45
            - math.max(massTons - 50, 0) * 0.30
        transmissionHydraulicOil = 25 + horsepower * 0.100 + massTons * 5.5
            - math.max(massTons - 50, 0) * 1.20
        coolant = 35 + horsepower * 0.040 + massTons * 0.30
            + math.max(massTons - 50, 0) * 3.5
    else
        motorOil = 4 + horsepower * 0.080 + massTons * 0.15
        transmissionHydraulicOil = (18 + horsepower * 0.130 + massTons * 3.5) * transmissionFactor
        coolant = 7 + horsepower * 0.090 + massTons * 0.30
    end

    return motorOil, transmissionHydraulicOil, coolant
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

        local newYear = getStoreItemYear(getVehicleStoreItem(vehicle))
        if newYear ~= nil then
            year = newYear
        end
        brandName = brand.name

    elseif storeItem ~= nil then
        name = storeItem.name
        brandName = storeItem.brandNameRaw
        local newYear = getStoreItemYear(storeItem)
        if newYear ~= nil then
            year = newYear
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
    local storeItem = getVehicleStoreItem(vehicle)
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
--                    FLUID CAPACITY PROFILE
-- ==========================================================

function M.registerXMLPaths(schema)
    local key = M.FLUID_CAPACITY_XML_KEY
    schema:register(XMLValueType.FLOAT, key .. "#motorOil", "Motor oil service-fill capacity in litres")
    schema:register(
        XMLValueType.FLOAT,
        key .. "#transmissionHydraulicOil",
        "Combined transmission and hydraulic service-fill capacity in litres"
    )
    schema:register(XMLValueType.FLOAT, key .. "#coolant", "Cooling-system capacity in litres")
    schema:register(
        XMLValueType.BOOL,
        M.TURBOCHARGER_XML_KEY,
        "Force turbocharger applicability: true installs the component, false removes it"
    )
    schema:register(XMLValueType.BOOL, M.COTTON_SPINDLE_XML_KEY,
        "Confirm spindle picking apparatus on a custom cotton harvester")
    schema:register(XMLValueType.BOOL, M.HARVEST_CONVEYOR_XML_KEY,
        "Confirm a vine harvester unloading conveyor without the ConveyorBelt specialization")
    for _, componentId in ipairs(HARVEST_INSPECTION_COMPONENTS) do
        schema:register(
            XMLValueType.BOOL,
            M.HARVEST_INSPECTION_XML_KEY .. "#" .. componentId,
            "Visible through routine service access without dismantling; false suppresses the pre-shift finding"
        )
    end
    for _, consumableKey in ipairs(M.GRADED_CONSUMABLES) do
        schema:register(
            XMLValueType.STRING,
            M.CONSUMABLE_GRADE_XML_KEY .. "#" .. consumableKey,
            "Size grade (S, M or L) of the " .. consumableKey .. " part"
        )
    end
end

function M.resolveFluidCapacities(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local profile = getProfile(vehicle)
    if spec == nil or profile == nil then
        return nil
    end

    local massTons = math.clamp(resolveOwnMassTons(vehicle), 0.1, 250)
    local horsepower, horsepowerSource = resolveHorsepower(vehicle)
    local provisionalHorsepower = horsepower or math.max(massTons * 20, 20)
    local family = resolveFluidCapacityFamily(vehicle, provisionalHorsepower, massTons)
    if horsepower == nil then
        horsepower = resolveFallbackHorsepower(family, massTons)
    end
    horsepower = math.clamp(horsepower, 1, 2500)

    -- Re-evaluate after the family-specific power fallback; this matters for a
    -- malformed heavy vehicle whose motor does not expose peakMotorPower.
    family = resolveFluidCapacityFamily(vehicle, horsepower, massTons)
    local transmissionType = M.getTransmissionType(vehicle)
    local motorOil, transmissionHydraulicOil, coolant = calculateRawFluidCapacities(
        family,
        horsepower,
        massTons,
        transmissionType
    )
    local limits = M.FLUID_CAPACITY_LIMITS[family] or M.FLUID_CAPACITY_LIMITS.agricultural
    local overrides = getFluidCapacityOverrides(vehicle)
    local isElectric = AdvancedDamageSystem.getIsElectricVehicle(vehicle)

    local calculatedCapacities = {
        motorOilLiters = isElectric and 0
            or finalizeCalculatedCapacity(motorOil, limits.motorOil),
        transmissionHydraulicOilLiters = finalizeCalculatedCapacity(
            transmissionHydraulicOil,
            limits.transmissionHydraulicOil
        ),
        coolantLiters = isElectric and 0
            or finalizeCalculatedCapacity(coolant, limits.coolant)
    }

    spec.fluidCapacities = {
        motorOilLiters = overrides.motorOilLiters or calculatedCapacities.motorOilLiters,
        transmissionHydraulicOilLiters = overrides.transmissionHydraulicOilLiters
            or calculatedCapacities.transmissionHydraulicOilLiters,
        coolantLiters = overrides.coolantLiters or calculatedCapacities.coolantLiters
    }
    profile.fluidCapacities = spec.fluidCapacities
    profile.fluidCapacityCalculation = {
        family = family,
        horsepower = horsepower,
        horsepowerSource = horsepowerSource,
        ownMassTons = massTons,
        transmissionType = transmissionType,
        motorOilSource = overrides.motorOilLiters ~= nil and "xml" or "calculated",
        transmissionHydraulicOilSource = overrides.transmissionHydraulicOilLiters ~= nil
            and "xml" or "calculated",
        coolantSource = overrides.coolantLiters ~= nil and "xml" or "calculated"
    }

    return spec.fluidCapacities
end

--- Own mass of the machine in tons (store weight, without fill), the same
--- size measure the fluid capacities use. Also sizes the grease points.
function M.getOwnMassTons(vehicle)
    return resolveOwnMassTons(vehicle)
end


function M.getFluidCapacity(vehicle, fluidKey)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capacities = spec ~= nil and spec.fluidCapacities or nil
    if capacities == nil then
        return 0
    end

    local aliases = {
        motorOil = "motorOilLiters",
        transmissionHydraulicOil = "transmissionHydraulicOilLiters",
        coolant = "coolantLiters"
    }
    local capacityKey = aliases[fluidKey] or fluidKey
    return math.max(tonumber(capacities[capacityKey]) or 0, 0)
end

-- ==========================================================
--                  CONSUMABLE GRADE PROFILE
-- ==========================================================

-- The air filter and the battery are bought as fixed-size parts, so every
-- vehicle takes one size grade (S/M/L). The grade is derived only from static
-- vehicle data (XML, store item, vehicle type, engine power), so server and
-- clients resolve the same value and it needs no save or network state.

local function getConsumableGradeConfig()
    return ADS_Config.VEHICLE_PROFILE.CONSUMABLE_GRADES or {}
end

local function isGradedConsumable(consumableKey)
    for _, gradedKey in ipairs(M.GRADED_CONSUMABLES) do
        if gradedKey == consumableKey then
            return true
        end
    end
    return false
end

function M.normalizeConsumableGrade(grade)
    if grade == nil then
        return nil
    end
    local normalized = string.upper(tostring(grade))
    for _, knownGrade in ipairs(getConsumableGradeConfig().GRADES or {}) do
        if knownGrade == normalized then
            return normalized
        end
    end
    return nil
end

local function getDefaultConsumableGrade()
    return M.normalizeConsumableGrade(getConsumableGradeConfig().DEFAULT_GRADE) or "S"
end

local function getConsumableGradeOverride(vehicle, consumableKey)
    local xmlFile = vehicle ~= nil and vehicle.xmlFile or nil
    if xmlFile == nil or xmlFile.getValue == nil then
        return nil
    end
    return M.normalizeConsumableGrade(
        xmlFile:getValue(M.CONSUMABLE_GRADE_XML_KEY .. "#" .. consumableKey)
    )
end

local function resolveGradeFromStoreCategories(capabilities, config)
    local gradeByCategory = {}
    for categoryName, grade in pairs(config.STORE_CATEGORIES or {}) do
        gradeByCategory[string.upper(categoryName)] = grade
    end
    for _, categoryName in ipairs(capabilities.storeCategories or {}) do
        local grade = M.normalizeConsumableGrade(gradeByCategory[string.upper(categoryName)])
        if grade ~= nil then
            return grade
        end
    end
    return nil
end

local function resolveTractorGradeByPower(vehicle, config)
    local horsepower = resolveHorsepower(vehicle)
    if horsepower == nil then
        return nil
    end
    if horsepower >= (tonumber(config.TRACTOR_L_MIN_HP) or math.huge) then
        return "L"
    elseif horsepower >= (tonumber(config.TRACTOR_M_MIN_HP) or math.huge) then
        return "M"
    end
    return "S"
end

---Resolves the size grade shared by the vehicle's graded consumables.
-- @return string grade
-- @return string detection source, reported by diagnostics
local function resolveVehicleConsumableGrade(vehicle)
    local config = getConsumableGradeConfig()
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle) or {}

    local grade = resolveGradeFromStoreCategories(capabilities, config)
    if grade ~= nil then
        return grade, "storeCategory"
    end

    local resolvedType = capabilities.resolvedVehicleType
    local baseType = capabilities.baseVehicleType
    local vehicleTypes = config.VEHICLE_TYPES or {}
    grade = M.normalizeConsumableGrade(vehicleTypes[resolvedType] or vehicleTypes[baseType])
    if grade ~= nil then
        return grade, "vehicleType"
    end

    local tractorTypes = config.TRACTOR_TYPES or {}
    if tractorTypes[resolvedType] == true or tractorTypes[baseType] == true then
        grade = resolveTractorGradeByPower(vehicle, config)
        if grade ~= nil then
            return grade, "tractorPower"
        end
    end

    return getDefaultConsumableGrade(), "default"
end

function M.getBatteryGradeCapacityAh(grade)
    local electricalConfig = ADS_Config.ELECTRICAL or {}
    local capacities = electricalConfig.BATTERY_GRADE_CAPACITY_AH or {}
    return sanitizePositiveNumber(capacities[M.normalizeConsumableGrade(grade) or ""])
        or sanitizePositiveNumber(electricalConfig.BATTERY_NOMINAL_CAPACITY)
        or 1
end

function M.resolveConsumableGrades(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local profile = getProfile(vehicle)
    if spec == nil or profile == nil then
        return nil
    end

    local vehicleGrade, gradeSource = resolveVehicleConsumableGrade(vehicle)
    local grades = {}
    local sources = {}
    for _, consumableKey in ipairs(M.GRADED_CONSUMABLES) do
        local override = getConsumableGradeOverride(vehicle, consumableKey)
        grades[consumableKey] = override or vehicleGrade
        sources[consumableKey] = override ~= nil and "xml" or gradeSource
    end

    spec.consumableGrades = grades
    -- The electrical model owns the battery state; the profile only supplies
    -- the nominal capacity of the grade the vehicle is built for.
    spec.batteryCapacityAh = M.getBatteryGradeCapacityAh(grades.battery)
    profile.consumableGrades = grades
    profile.consumableGradeSources = sources

    return grades
end

---Returns the size grade of a graded consumable, or nil for any other consumable.
function M.getConsumableGrade(vehicle, consumableKey)
    if not isGradedConsumable(consumableKey) then
        return nil
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local grades = spec ~= nil and spec.consumableGrades or nil
    return M.normalizeConsumableGrade(grades ~= nil and grades[consumableKey])
        or getDefaultConsumableGrade()
end

function M.isGradedConsumable(consumableKey)
    return isGradedConsumable(consumableKey)
end

-- ==========================================================
--                  TURBOCHARGER PROFILE
-- ==========================================================

-- FS25 stores no engine aspiration data: the game simulates a turbocharger for
-- every combustion engine and only plays a blow-off valve sample when an author
-- provided one. The component is therefore installed from vehicle type, peak
-- engine power and explicit declarations instead of from engine internals.

local function getDeclaredTurbocharger(vehicle)
    local xmlFile = vehicle ~= nil and vehicle.xmlFile or nil
    if xmlFile == nil or xmlFile.hasProperty == nil or xmlFile.getValue == nil then
        return nil
    end
    if not xmlFile:hasProperty(M.TURBOCHARGER_XML_KEY) then
        return nil
    end

    local value = xmlFile:getValue(M.TURBOCHARGER_XML_KEY)
    if type(value) == "boolean" then
        return value
    end
    if type(value) == "string" then
        return string.lower(value) == "true"
    end

    return nil
end

---Resolves whether the vehicle carries a turbocharger.
-- @param table vehicle vehicle instance
-- @param table capabilities capabilities table currently being initialized
-- @return boolean isTurbocharged
-- @return string detection source, reported by diagnostics
function M.detectHasTurbocharger(vehicle, capabilities)
    local config = ADS_Config.COMPONENTS.TURBOCHARGER
    if config == nil or config.ENABLED ~= true then
        return false, "disabled"
    end

    local declared = getDeclaredTurbocharger(vehicle)
    if declared ~= nil then
        return declared, "declared"
    end

    if vehicle == nil or vehicle.getMotor == nil or vehicle:getMotor() == nil then
        return false, "noCombustionEngine"
    end
    if capabilities ~= nil and capabilities.isElectricVehicle == true then
        return false, "electric"
    end

    -- An authored blow-off valve sample is positive evidence; the game never
    -- defines one for a naturally aspirated engine.
    local motorizedSpec = vehicle.spec_motorized
    if motorizedSpec ~= nil and motorizedSpec.samples ~= nil
            and motorizedSpec.samples.blowOffValve ~= nil then
        return true, "blowOffValveSample"
    end

    local vehicleType = capabilities ~= nil
        and (capabilities.resolvedVehicleType or capabilities.baseVehicleType) or ""
    local allowedTypes = config.VEHICLE_TYPES or {}
    if allowedTypes[vehicleType] ~= true then
        return false, "vehicleType"
    end

    local horsepower = resolveHorsepower(vehicle)
    if horsepower == nil or horsepower < (tonumber(config.MIN_ENGINE_POWER_HP) or 0) then
        return false, "power"
    end

    return true, "typeAndPower"
end

-- ==========================================================
--                     HARVEST PROFILE
-- ==========================================================

local HARVEST_PROFILES = {
    {id = "cotton", categories = {"cottonHarvesters"}, processing = "cottonPicking", unloading = "module"},
    {id = "vine", categories = {"grapeHarvesters", "oliveHarvesters"}, processing = "vineShaking", unloading = "unknown"},
    {id = "rice", categories = {"riceHarvesters"}, processing = "threshingSeparation", unloading = "auger"},
    {id = "forage", categories = {"forageHarvesters"}, processing = "forageChopping", unloading = "blower"},
    {id = "rootCrop", categories = {"beetHarvesters", "potatoHarvesting"}, processing = "rootCropCleaning", unloading = "conveyor"},
    {id = "vegetable", categories = {"greenBeanHarvesters", "peaHarvesters", "spinachHarvesters", "vegetableHarvesters"},
        processing = "vegetableHarvesting", unloading = "conveyor"},
    {id = "sugarcane", categories = {"sugarcaneHarvesters"}, processing = "sugarcaneChopping", unloading = "conveyor"},
    {id = "grain", categories = {"harvesters"}, processing = "threshingSeparation", unloading = "auger"}
}

local function getHarvestDefinition(profileId)
    for _, definition in ipairs(HARVEST_PROFILES) do
        if definition.id == profileId then return definition end
    end
    return nil
end

-- Purpose profiles assume conventional service openings for these mechanisms.
-- Their covers need not have a playable animation. Authors can explicitly disable
-- access when a specific machine requires dismantling; generic machines default off.
local function resolveHarvestInspectionAccess(vehicle, processing, unloading, spindlePicker)
    local access = {
        unloadingAuger = unloading == "auger",
        forageChoppingUnit = processing == "forageChopping",
        forageDischargeUnit = processing == "forageChopping" and unloading == "blower",
        rootCropCleaningUnit = processing == "rootCropCleaning",
        sugarcaneChoppingUnit = processing == "sugarcaneChopping",
        vineShakingUnit = processing == "vineShaking",
        cottonPickingUnit = processing == "cottonPicking" and spindlePicker == true,
        unloadingConveyor = unloading == "conveyor"
            and (processing == "rootCropCleaning" or processing == "vegetableHarvesting" or processing == "sugarcaneChopping" or processing == "vineShaking")
    }
    local xmlFile = vehicle.xmlFile
    if xmlFile ~= nil and xmlFile.hasProperty ~= nil and xmlFile.getValue ~= nil then
        for _, componentId in ipairs(HARVEST_INSPECTION_COMPONENTS) do
            local key = M.HARVEST_INSPECTION_XML_KEY .. "#" .. componentId
            if xmlFile:hasProperty(key) then
                local value = xmlFile:getValue(key)
                if type(value) == "string" then
                    local lowered = string.lower(value)
                    if lowered == "true" then value = true
                    elseif lowered == "false" then value = false end
                end
                if type(value) == "boolean" then
                    access[componentId] = access[componentId] and value
                end
            end
        end
    end
    return access
end

-- Selected Trailer tip sides describe real hopper motion; doors alone do not.
-- Cache only animations whose discharge node belongs to the main crop hopper.
local function resolveHarvestTipperAnimations(vehicle)
    local animations = {}
    local trailer, dischargeable = vehicle.spec_trailer, vehicle.spec_dischargeable
    local fillUnitIndex = vehicle.spec_combine.fillUnitIndex
    for _, side in ipairs(trailer ~= nil and trailer.tipSides or {}) do
        local node = dischargeable ~= nil and (dischargeable.dischargeNodes or {})[side.dischargeNodeIndex] or nil
        local name = side.animation ~= nil and side.animation.name or nil
        if name ~= nil and node ~= nil and fillUnitIndex ~= nil and node.fillUnitIndex == fillUnitIndex then
            animations[name] = true
        end
    end
    return animations
end

local function resolveCottonModuleProfile(vehicle)
    local baler = vehicle.spec_baler
    local profile = {unloadingAnimations = {}, formingAnimations = {}}
    if baler == nil then return profile end
    for _, baleType in ipairs(baler.baleTypes or {}) do
        local name = baleType.animations ~= nil and baleType.animations.unloading or nil
        if name ~= nil then profile.unloadingAnimations[name] = true end
    end
    for _, name in pairs({baler.baleCloseAnimationName, baler.platformAnimation}) do
        profile.unloadingAnimations[name] = true
    end
    for _, name in pairs({baler.compactingAnimation, baler.buffer ~= nil and baler.buffer.overloadAnimation or nil}) do
        profile.formingAnimations[name] = true
    end
    return profile
end

-- Combine alone also describes forage and root-crop machines. Only positive
-- purpose evidence selects a specific mechanism; unknown modded combines keep
-- a generic profile rather than receiving a fictional drum or unloading auger.
function M.detectHarvestProfile(vehicle, capabilities)
    if vehicle == nil or vehicle.spec_motorized == nil or vehicle.spec_combine == nil then
        return nil
    end

    capabilities = capabilities or {}
    local definition, source
    if vehicle.spec_vineCutter ~= nil then
        definition, source = getHarvestDefinition("vine"), "vineCutter"
    elseif vehicle.spec_baler ~= nil and vehicle.spec_cutter ~= nil then
        definition, source = getHarvestDefinition("cotton"), "cutterAndBaler"
    else
        for _, candidate in ipairs(HARVEST_PROFILES) do
            for _, category in ipairs(candidate.categories) do
                if AdvancedDamageSystem.hasStoreCategory(capabilities, category) then
                    definition, source = candidate, "storeCategory"
                    break
                end
            end
            if definition ~= nil then break end
        end
    end

    if definition == nil then
        local vehicleType = capabilities.resolvedVehicleType or capabilities.baseVehicleType
        local profileId = ({riceHarvester = "rice", cottonHarvester = "cotton", vineHarvester = "vine"})[vehicleType]
        definition = getHarvestDefinition(profileId)
        source = definition ~= nil and "vehicleType" or "combine"
    end

    local dischargeable = vehicle.spec_dischargeable
    local hasDischarge = dischargeable ~= nil and next(dischargeable.dischargeNodes or {}) ~= nil
    local unloading = "none"
    if definition ~= nil and definition.unloading == "module" then
        if vehicle.spec_baler ~= nil then unloading = "module" end
    elseif hasDischarge then
        unloading = definition ~= nil and definition.unloading or "unknown"
    end

    local tipperAnimations = definition ~= nil and definition.id == "vine"
        and resolveHarvestTipperAnimations(vehicle) or {}
    if hasDischarge and next(tipperAnimations) ~= nil then
        unloading = "tipper"
    elseif hasDischarge and definition ~= nil and definition.id == "vine" then
        -- A discharge node alone also represents a gravity outlet. Custom machines
        -- without ConveyorBelt can positively declare their actual conveyor in XML.
        local xmlFile = vehicle.xmlFile
        local confirmed = xmlFile ~= nil and xmlFile.getValue ~= nil
            and xmlFile:getValue(M.HARVEST_CONVEYOR_XML_KEY) or false
        if vehicle.spec_conveyorBelt ~= nil or confirmed == true or confirmed == "true" then
            unloading = "conveyor"
        end
    end

    -- Native capacity is available after all onLoad handlers. Use the main crop
    -- fill unit, not auxiliary processing/fuel units; buffer combines use infinity.
    local combine = vehicle.spec_combine
    local capacity = vehicle.getFillUnitCapacity ~= nil and combine.fillUnitIndex ~= nil
        and vehicle:getFillUnitCapacity(combine.fillUnitIndex) or nil
    local isDirectDischarge = capacity == math.huge
        or (capacity == nil and combine.isBufferCombine == true)
    local hasFiniteHopper = type(capacity) == "number" and capacity > 0 and capacity < math.huge
        or (capacity == nil and combine.isBufferCombine == false)

    local path = string.lower(tostring(vehicle.configFileName or "")):gsub("\\", "/")
    local isCotton = definition ~= nil and definition.id == "cotton"
    local isCP690 = isCotton and path:match("/johndeere/cp690/cp690%.xml$") ~= nil
    local declaredSpindle = vehicle.xmlFile ~= nil and vehicle.xmlFile.getValue ~= nil
        and vehicle.xmlFile:getValue(M.COTTON_SPINDLE_XML_KEY) or false
    local spindlePicker = isCotton and (isCP690
        or path:match("/caseih/moduleexpress635/moduleexpress635%.xml$") ~= nil
        or declaredSpindle == true or declaredSpindle == "true")
    return {
        id = definition ~= nil and definition.id or "generic",
        source = source,
        processing = definition ~= nil and definition.processing or "unknown",
        unloading = unloading,
        isDirectDischarge = isDirectDischarge,
        hasFiniteHopper = hasFiniteHopper,
        tipperAnimations = tipperAnimations,
        cottonModule = isCotton and resolveCottonModuleProfile(vehicle) or nil,
        hasCottonFeedMonitor = isCP690,
        isSpindlePicker = spindlePicker,
        -- Only confirmed factory picking-unit monitoring enables this warning.
        hasStoppageMonitor = definition ~= nil and definition.id == "vine"
            and string.lower(tostring(vehicle.configFileName or "")):gsub("\\", "/")
                :match("/ero/grapeliner7000/grapeliner7000%.xml$") ~= nil,
        hasIntegratedHeader = vehicle.spec_cutter ~= nil or vehicle.spec_vineCutter ~= nil,
        inspectionAccess = resolveHarvestInspectionAccess(vehicle,
            definition ~= nil and definition.processing or "unknown", unloading, spindlePicker)
    }
end

-- ==========================================================
--                  THREE-POINT HITCH PROFILE
-- ==========================================================

-- Resolve at onPostLoad from the live output joints: the game has already
-- added joints from selected configurations and normalized omitted XML
-- jointType values to JOINTTYPE_IMPLEMENT. Input joints and attached tools
-- do not describe a hitch installed on this machine.
function M.detectHasThreePointHitch(vehicle)
    local attacherSpec = vehicle ~= nil and vehicle.spec_attacherJoints or nil
    local joints = attacherSpec ~= nil and attacherSpec.attacherJoints or nil
    local implementType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT or nil
    if type(joints) ~= "table" or implementType == nil then
        return false
    end

    for _, joint in ipairs(joints) do
        if joint.jointType == implementType then
            return true
        end
    end
    return false
end

-- ==========================================================
--                  WORK EQUIPMENT PROFILE
-- ==========================================================

-- A derived profile, not saved state: server and clients use the same exact
-- type/category rules. Attachment capabilities never install these parts.
function M.detectHasWorkEquipment(vehicle, capabilities)
    if vehicle == nil or vehicle.spec_motorized == nil then
        return false, "notMotorized"
    end
    local cylindered = vehicle.spec_cylindered
    if cylindered == nil or next(cylindered.movingTools or {}) == nil then
        return false, "noMovingTools"
    end

    capabilities = capabilities or {}
    if AdvancedDamageSystem.hasStoreCategory(capabilities, "forklifts") then
        return false, "forkliftMast"
    end

    local config = ADS_Config.COMPONENTS.WORK_EQUIPMENT
    local vehicleType = capabilities.resolvedVehicleType or capabilities.baseVehicleType or ""
    if config.VEHICLE_TYPES[vehicleType] == true then
        return true, "vehicleType"
    end
    for _, category in ipairs(config.VEHICLE_TYPE_CATEGORIES[vehicleType] or {}) do
        if AdvancedDamageSystem.hasStoreCategory(capabilities, category) then
            return true, "typeAndCategory"
        end
    end
    return false, "outsideScope"
end

-- Derived tool roles for local hydraulic effects. Actual IMPLEMENT hitch nodes
-- take precedence over control icons (PmTrac uses crane icons for hitch shifts).
-- Dependency links also cover unbound telescopic stages such as Merlo's arm03.
local EMPTY_HYDRAULIC_JOINTS = {}

function M.getHydraulicToolScopes(vehicle)
    local cylindered = vehicle ~= nil and vehicle.spec_cylindered or nil
    if cylindered == nil then
        return {}
    end
    local tools = cylindered.movingTools or {}
    local joints = vehicle.spec_attacherJoints ~= nil
        and vehicle.spec_attacherJoints.attacherJoints or EMPTY_HYDRAULIC_JOINTS
    local ads = vehicle.spec_AdvancedDamageSystem
    local capabilities = ads ~= nil and ads.adsVehicleCapabilities or nil
    local hasWorkEquipment = capabilities ~= nil and capabilities.hasWorkEquipment == true
    local cache = cylindered.adsHydraulicToolScopes
    if cache ~= nil and cache.movingTools == tools and cache.attacherJoints == joints
        and cache.toolCount == #tools and cache.jointCount == #joints
        and cache.hasWorkEquipment == hasWorkEquipment then
        return cache.scopes
    end

    local scopes, hitchNodes, excluded, icons = {}, {}, {}, {}
    local implementType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT or nil
    local function addHitchNode(node)
        if node ~= nil and node ~= 0 then
            hitchNodes[node] = true
        end
    end
    for _, joint in ipairs(joints) do
        if implementType ~= nil and joint.jointType == implementType then
            addHitchNode(joint.rotationNode)
            addHitchNode(joint.rotationNode2)
            addHitchNode(joint.transNode)
            addHitchNode(joint.jointTransform)
            if joint.bottomArm ~= nil then
                addHitchNode(joint.bottomArm.rotationNode)
                addHitchNode(joint.bottomArm.translationNode)
                addHitchNode(joint.bottomArm.jointPositionNode)
            end
        end
    end

    local config = ADS_Config.HYDRAULICS
    for _, tool in ipairs(tools) do
        if hitchNodes[tool.node] then
            scopes[tool] = "hitch"
        elseif hasWorkEquipment then
            local icon, nodeName, groupName = tool.axisActionIcon, nil, nil
            if vehicle.xmlFile ~= nil and tool.key ~= nil then
                -- Read authored strings: getValue resolves NODE_INDEX/L10N_STRING
                -- through the schema, losing the node name or raw group key.
                local readString = vehicle.xmlFile.getString or vehicle.xmlFile.getValue
                icon = readString(vehicle.xmlFile, tool.key .. ".controls#iconName", icon)
                nodeName = readString(vehicle.xmlFile, tool.key .. "#node")
                local groupIndex = tonumber(tool.controlGroupIndex) or 0
                local baseKey = string.match(tool.key, "^(.*)%.movingTool%(%d+%)$")
                if groupIndex > 0 and baseKey ~= nil then
                    groupName = readString(vehicle.xmlFile, string.format(
                        "%s.controlGroups.controlGroup(%d)#name", baseKey, groupIndex - 1))
                end
            end
            excluded[tool] = (config.WORK_EQUIPMENT_EXCLUDED_TOOL_NODES or {})[nodeName] == true
                or (groupName ~= nil and (config.WORK_EQUIPMENT_CONTROL_GROUPS or {})[groupName] ~= true)
            icons[tool] = icon
            if not excluded[tool] and (config.WORK_EQUIPMENT_CONTROL_ICONS or {})[icon] == true then
                scopes[tool] = "workEquipment"
            end
        end
    end

    -- Only speed-driven children inherit a role; limit-only links can connect
    -- otherwise independent controls and must not expand the affected equipment.
    local changed = true
    while changed do
        changed = false
        for _, tool in ipairs(tools) do
            if scopes[tool] ~= nil then
                for _, dependent in pairs(tool.dependentMovingTools or {}) do
                    local child = dependent.movingTool
                    if dependent.speedScale ~= nil and child ~= nil
                        and scopes[child] == nil and not excluded[child] then
                        scopes[child] = scopes[tool]
                        changed = true
                    end
                end
            end
        end
    end
    local liftTools, contactTools = {}, {}
    local liftIcons = (config.WORK_EQUIPMENT_HOLD_DRIFT or {}).LIFT_CONTROL_ICONS or {}
    local contactIcons = (config.WORK_EQUIPMENT_HOLD_DRIFT or {}).GROUND_CONTROL_ICONS or {}
    for _, tool in ipairs(tools) do
        if scopes[tool] == "workEquipment" and liftIcons[icons[tool]] == true
            and tool.rotSpeed ~= nil and tool.isEasyControlTarget ~= true then
            table.insert(liftTools, tool)
        end
        if scopes[tool] == "workEquipment" and contactIcons[icons[tool]] == true then
            table.insert(contactTools, tool)
        end
    end
    cylindered.adsHydraulicToolScopes = {
        movingTools = tools, attacherJoints = joints,
        toolCount = #tools, jointCount = #joints,
        hasWorkEquipment = hasWorkEquipment, scopes = scopes,
        liftTools = liftTools, contactTools = contactTools
    }
    return scopes
end

function M.getWorkEquipmentLiftTools(vehicle)
    M.getHydraulicToolScopes(vehicle)
    local cylindered = vehicle ~= nil and vehicle.spec_cylindered or nil
    local cache = cylindered ~= nil and cylindered.adsHydraulicToolScopes or nil
    return cache ~= nil and cache.liftTools or {}
end

function M.getWorkEquipmentContactTools(vehicle)
    M.getHydraulicToolScopes(vehicle)
    local cylindered = vehicle ~= nil and vehicle.spec_cylindered or nil
    local cache = cylindered ~= nil and cylindered.adsHydraulicToolScopes or nil
    return cache ~= nil and cache.contactTools or {}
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
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec ~= nil then
        spec.fluidCapacities = {
            motorOilLiters = 0,
            transmissionHydraulicOilLiters = 0,
            coolantLiters = 0
        }
        spec.consumableGrades = {}
        for _, consumableKey in ipairs(M.GRADED_CONSUMABLES) do
            spec.consumableGrades[consumableKey] = getDefaultConsumableGrade()
        end
    end
    M.refresh(vehicle, false)
end

-- Requires the vehicle capabilities (store categories, vehicle type).
function M.finalizeLoadedState(vehicle)
    M.refresh(vehicle, true)
    M.resolveFluidCapacities(vehicle)
    M.resolveConsumableGrades(vehicle)
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "getTransmissionType", M.getTransmissionType)
    SpecializationUtil.registerFunction(vehicleType, "getADSFluidCapacity", M.getFluidCapacity)
    SpecializationUtil.registerFunction(vehicleType, "getADSConsumableGrade", M.getConsumableGrade)
end

-- Peak engine power in hp. Shared by the turbocharger detector and diagnostics.
M.resolveHorsepower = resolveHorsepower

function M.installCompatibilityAliases()
    AdvancedDamageSystem.getBrandReliability = M.getBrandReliability
    AdvancedDamageSystem.getTransmissionType = M.getTransmissionType
    AdvancedDamageSystem.getTransmissionNameFromXML = M.getTransmissionNameFromXML
    AdvancedDamageSystem.initializeVehicleProfile = M.initializeState
    AdvancedDamageSystem.refreshVehicleProfile = M.refresh
    AdvancedDamageSystem.resolveFluidCapacities = M.resolveFluidCapacities
    AdvancedDamageSystem.getFluidCapacity = M.getFluidCapacity
    AdvancedDamageSystem.getConsumableGrade = M.getConsumableGrade
end
