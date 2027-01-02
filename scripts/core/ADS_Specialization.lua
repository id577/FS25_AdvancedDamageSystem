-- ==========================================================
--                  ADVANCED DAMAGE SYSTEM
-- ==========================================================
-- Maintenance and inspection results share a dirty flag, with independent
-- per-connection revisions and retries so progress cannot restart inspection retries.
-- The odometer shares the vehicle state flag but has its own update cadence.
-- Held cab input selects glow plugs on a stopped diesel and fan reversal while running.
-- Local center warnings are filtered before priority selection. The original
-- shared switch still controls farm fault notices and generator alerts.
-- Active starter audio follows voltage, mechanical resistance and firing cues.
-- Only the local driver keeps an eligible diesel's silent start loop in the cab.
-- Leaving the cab or saving ends any temporary physical start scenario.
-- The diesel run-up voice survives the brief handoff to native engine audio.
-- Keep physical starts awake on the server even without a cab occupant.
-- With optional stabilization the server calculates missed strokes on the
-- effects interval before handing idle back to normal effects. Listeners
-- interpolate the brief RPM and engine sound response on presentation frames.
-- Leaving the cab releases temporary starter tests and local SOC auditions.
-- Cold diesel firing cues drive pitch and white exhaust on the same frame.
-- Parked lubrication and battery storage share the same fractional calendar.
-- Diesel tank changes are forwarded to the fuel thermal model on delivery.
-- Player exclusion closes the current power interval before releasing native controls.
-- Vehicle removal settles a connected block heater while its motor and room are still available.
-- Electric vehicles stay outside ADS, including used stock and legacy UEY purchases.
-- The server frames both ADS streams independently of client-side exclusion checks.
-- Joining clients resolve wear effects from the received components before finalizing lubrication.
-- Engine oil pressure follows the existing runtime sample on server and clients.
-- Loader instruments use the machine's own coupling, type or shop category.
-- Forestry machines share the loader dashboard without changing their equipment profiles.
-- Only self-propelled field sprayers carry the dedicated spray-line gauge.
-- Cab changes release temporary driver inputs on the server. The pedal limit stays with the vehicle.
-- Periodic effects consume the elapsed time since the last observation once,
-- even when a frame crosses several update intervals.

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

AdvancedDamageSystem = {
    STATUS = {
        READY = 'ads_spec_state_ready',
        INSPECTION = 'ads_spec_state_inspection',
        MAINTENANCE = 'ads_spec_state_maintenance',
        REPAIR = 'ads_spec_state_repair',
        BROKEN = 'ads_spec_state_broken'
    },

    STATES = {
        EXCELLENT = 'ads_spec_state_excellent',
        GOOD = 'ads_spec_state_good',
        NORMAL = 'ads_spec_state_normal',
        BAD = 'ads_spec_state_bad',
        TERRIBLE = 'ads_spec_state_terrible',
        UNKNOWN = 'ads_spec_state_unknown'
    },

    INSPECTION_TYPES = {
        STANDARD = "ads_spec_inspection_standard",
        VISUAL = "ads_spec_inspection_visual",
        COMPLETE = "ads_spec_inspection_complete"
    },

    MAINTENANCE_TYPES = {
        STANDARD = "ads_spec_maintenance_standard"
    },

    REPAIR_TYPES = {
        MEDIUM = "ads_spec_repair_type_replacement",
        HIGH = "ads_spec_repair_type_advanced"
    },

    TRANSMISSION_TYPES = {
        MANUAL = "manual",
        MANUAL_POWERSHIFT = "manual_powershift",
        AUTOMATIC = "automatic",
        POWERSHIFT = "powershift",
        VARIABLE = "variable",
        CVT = "variable",
        UNKNOWN = "unknown"
    }
}

AdvancedDamageSystem.modDirectory = g_currentModDirectory

local DEFAULT_EXCLUDED_VEHICLE_NAMES = {
    ["Lizard Old Bike"] = true,
    ["Lizard Mountain Bike"] = true,
    ["Lizard Motorized Bike"] = true
}

-- ==========================================================
--                     SHARED HELPERS
-- ==========================================================

local warningPreferences = {
    operation = "OPERATION_WARNINGS",
    fault = "FAULT_WARNINGS",
    restriction = "RESTRICTION_WARNINGS"
}

function AdvancedDamageSystem.getWarningMessagesEnabled(group)
    if group ~= nil then
        local hud = ADS_Config and ADS_Config.HUD
        return hud == nil or hud[warningPreferences[group]] ~= false
    end
    return ADS_Config == nil
        or ADS_Config.SPECIALIZATION == nil
        or ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES ~= false
end

function AdvancedDamageSystem.isFiniteNumber(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function AdvancedDamageSystem.sanitizeNumber(value, fallback, minValue, maxValue)
    local sanitized = tonumber(value)
    local safeFallback = tonumber(fallback)

    if not AdvancedDamageSystem.isFiniteNumber(safeFallback) then
        safeFallback = 0
    end

    if not AdvancedDamageSystem.isFiniteNumber(sanitized) then
        sanitized = safeFallback
    end

    if minValue ~= nil then
        local minNumber = tonumber(minValue)
        if AdvancedDamageSystem.isFiniteNumber(minNumber) and sanitized < minNumber then
            sanitized = minNumber
        end
    end

    if maxValue ~= nil then
        local maxNumber = tonumber(maxValue)
        if AdvancedDamageSystem.isFiniteNumber(maxNumber) and sanitized > maxNumber then
            sanitized = maxNumber
        end
    end

    return sanitized
end

-- ==========================================================
--                  VEHICLE CAPABILITIES
-- ==========================================================

function AdvancedDamageSystem.getStoreCategoryNames(vehicle)
    if vehicle == nil or vehicle.configFileName == nil
        or g_storeManager == nil or g_storeManager.getItemByXMLFilename == nil then
        return {}
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        return {}
    end

    local storeCategoryNames = {}
    local addedStoreCategories = {}
    local function addStoreCategory(categoryName)
        if type(categoryName) ~= "string" or categoryName == "" then
            return
        end

        local normalizedCategoryName = string.upper(categoryName)
        if not addedStoreCategories[normalizedCategoryName] then
            table.insert(storeCategoryNames, categoryName)
            addedStoreCategories[normalizedCategoryName] = true
        end
    end

    addStoreCategory(storeItem.categoryName)
    if type(storeItem.categoryNames) == "table" then
        for categoryKey, categoryValue in pairs(storeItem.categoryNames) do
            if type(categoryValue) == "string" then
                addStoreCategory(categoryValue)
            elseif categoryValue == true and type(categoryKey) == "string" then
                addStoreCategory(categoryKey)
            end
        end
    end

    return storeCategoryNames
end

function AdvancedDamageSystem.hasStoreCategory(capabilities, ...)
    if capabilities == nil then
        return false
    end

    for _, actualCategoryName in ipairs(capabilities.storeCategories or {}) do
        local normalizedActualCategory = string.upper(actualCategoryName)
        for index = 1, select("#", ...) do
            local expectedCategoryName = select(index, ...)
            if normalizedActualCategory == string.upper(tostring(expectedCategoryName or "")) then
                return true
            end
        end
    end

    return false
end

local function collectVehicleTypeHierarchy(vehicle)
    local hierarchy = {}
    local current = vehicle ~= nil and vehicle.type or nil
    local types = g_vehicleTypeManager ~= nil and g_vehicleTypeManager.types or nil
    local depth = 0
    while current ~= nil and depth < 16 do
        depth = depth + 1
        local name = type(current) == "table" and current.name or current
        if type(name) ~= "string" or name == "" or hierarchy[name] then
            break
        end
        hierarchy[name] = true
        local parent = type(current) == "table" and current.parent or nil
        if type(parent) == "string" and parent ~= "" then
            if g_vehicleTypeManager ~= nil and g_vehicleTypeManager.getTypeByName ~= nil then
                current = g_vehicleTypeManager:getTypeByName(parent) or parent
            elseif types ~= nil and types[parent] ~= nil then
                current = types[parent]
            else
                current = parent
            end
        elseif type(parent) == "table" then
            current = parent
        else
            break
        end
    end
    return hierarchy
end

function AdvancedDamageSystem.matchesVehicleType(capabilities, expectedVehicleType)
    if capabilities == nil or expectedVehicleType == nil then
        return false
    end
    if capabilities.baseVehicleType == expectedVehicleType then
        return true
    end
    local hierarchy = capabilities.vehicleTypeHierarchy
    return hierarchy ~= nil and hierarchy[expectedVehicleType] == true
end

function AdvancedDamageSystem.matchesVehicleTypeAndCategory(capabilities, expectedVehicleType, ...)
    return capabilities ~= nil
        and AdvancedDamageSystem.matchesVehicleType(capabilities, expectedVehicleType)
        and AdvancedDamageSystem.hasStoreCategory(capabilities, ...)
end

function AdvancedDamageSystem.getHasCrawlerTracks(vehicle)
    local crawlerSpec = vehicle ~= nil and vehicle.spec_crawlers or nil
    local crawlerUnits = crawlerSpec ~= nil and crawlerSpec.crawlers or nil
    if type(crawlerUnits) == "table" and next(crawlerUnits) ~= nil then
        return true
    end

    -- Crawler models load asynchronously and may still be missing at onPostLoad.
    -- Resolve the selected hardware before saved components are reconciled, using
    -- the same wheel configuration and default as Crawlers:onLoad.
    local xmlFile = vehicle ~= nil and vehicle.xmlFile or nil
    if xmlFile == nil or xmlFile.hasProperty == nil then
        return false
    end
    local wheelConfigId = vehicle.configurations ~= nil and vehicle.configurations.wheel or 1
    local crawlerKey = string.format(
        "vehicle.wheels.wheelConfigurations.wheelConfiguration(%d).crawlers.crawler(0)",
        wheelConfigId - 1
    )
    return xmlFile:hasProperty(crawlerKey)
end

function AdvancedDamageSystem.getHasWheels(vehicle)
    local wheelSpec = vehicle ~= nil and vehicle.spec_wheels or nil
    local wheelUnits = wheelSpec ~= nil and wheelSpec.wheels or nil
    return type(wheelUnits) == "table" and next(wheelUnits) ~= nil
end

local function detectIsElectricVehicle(vehicle)
    local motorizedSpec = vehicle ~= nil and vehicle.spec_motorized or nil
    for _, consumer in pairs(motorizedSpec ~= nil and motorizedSpec.consumers or {}) do
        if consumer.fillType == FillType.ELECTRICCHARGE then
            return true
        end
    end
    return false
end

local function detectHasCVTTransmission(vehicle)
    local motor = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    return motor ~= nil and motor.minForwardGearRatio ~= nil
end

function AdvancedDamageSystem.createDefaultVehicleCapabilities(vehicle)
    local baseVehicleType = vehicle ~= nil and vehicle.type ~= nil and vehicle.type.name or nil
    local storeCategories = AdvancedDamageSystem.getStoreCategoryNames(vehicle)

    return {
        resolvedVehicleType = tostring(baseVehicleType or "unknown"),
        baseVehicleType = tostring(baseVehicleType or "unknown"),
        vehicleTypeHierarchy = collectVehicleTypeHierarchy(vehicle),
        primaryStoreCategory = storeCategories[1],
        storeCategories = storeCategories,

        hasCrawlerTracks = AdvancedDamageSystem.getHasCrawlerTracks(vehicle),
        hasWheels = AdvancedDamageSystem.getHasWheels(vehicle),
        isElectricVehicle = detectIsElectricVehicle(vehicle),
        hasCVTTransmission = detectHasCVTTransmission(vehicle),
        hasCVTAddon = false,
        isExcludedByDefault = false,
        isADSExcluded = false,

        requiresBlowOut = true,
        requiresLubrication = false,
        workUnitLubricationEnabled = false,
        frontAxleSteeringLubricationEnabled = false,
        loaderEquipmentLubricationEnabled = false,
        hasWorkEquipment = false,
        hasThreePointHitch = false,
        hitchLubricationEnabled = false,
        ptoLubricationEnabled = false,
        hydraulicsEnabled = true,
        workProcessEnabled = false,
        ptoSharpAngleWearEnabled = true,
        usesTruckMassModel = false,
        hasHarvestProcessingSystem = false,
        hasUnloadingAuger = false,
        harvestProfile = nil,
        brakeBreakdowns = false,
        wheelBearingBreakdowns = false,
        steeringLinkageBreakdowns = false,
        trackBreakdowns = false
    }
end

function AdvancedDamageSystem.fillResolvedVehicleType(capabilities)
    -- Modded road vehicles can register their own engine type; store categories
    -- still select the ordinary truck/car rules, including disabled hydraulics.
    if AdvancedDamageSystem.hasStoreCategory(capabilities, "trucks") then
        capabilities.resolvedVehicleType = "truck"
    elseif AdvancedDamageSystem.hasStoreCategory(capabilities, "cars") then
        capabilities.resolvedVehicleType = "car"
    end
end

function AdvancedDamageSystem.fillGeneralMechanicCapabilities(capabilities)
    local resolvedVehicleType = capabilities.resolvedVehicleType
    capabilities.isSelfPropelledSprayer = AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities, "selfPropelledSprayer", "sprayers")

    if resolvedVehicleType == "truck" then
        capabilities.requiresBlowOut = false
        capabilities.hydraulicsEnabled = false
        capabilities.usesTruckMassModel = true
    elseif resolvedVehicleType == "car"
        or resolvedVehicleType == "carFillable"
        or resolvedVehicleType == "motorbike" then
        capabilities.requiresBlowOut = false
        capabilities.hydraulicsEnabled = false
    end

    local harvestProfile = capabilities.harvestProfile
    if harvestProfile ~= nil then
        capabilities.requiresLubrication = true
        capabilities.workProcessEnabled = true
        capabilities.ptoSharpAngleWearEnabled = false
        capabilities.hasHarvestProcessingSystem = harvestProfile.processing ~= "unknown"
    end

    capabilities.hasUnloadingAuger = harvestProfile ~= nil and harvestProfile.unloading == "auger"

    if resolvedVehicleType == "balerDrivable"
        or resolvedVehicleType == "selfPropelledMower"
        or resolvedVehicleType == "woodHarvester"
        or resolvedVehicleType == "ricePlanter" then
        capabilities.ptoSharpAngleWearEnabled = false
    end
end

function AdvancedDamageSystem.enableWorkUnitLubrication(capabilities)
    capabilities.workUnitLubricationEnabled = true
    capabilities.requiresLubrication = true
end

function AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
    capabilities.frontAxleSteeringLubricationEnabled = true
    capabilities.requiresLubrication = true
end

function AdvancedDamageSystem.enableLoaderEquipmentLubrication(capabilities)
    capabilities.loaderEquipmentLubricationEnabled = true
    capabilities.requiresLubrication = true
end

function AdvancedDamageSystem.enableHitchLubrication(capabilities)
    capabilities.hitchLubricationEnabled = true
    capabilities.requiresLubrication = true
end

function AdvancedDamageSystem.getIsExcludedFromLubricationCapabilities(capabilities)
    if AdvancedDamageSystem.matchesVehicleType(capabilities, "car")
        or AdvancedDamageSystem.matchesVehicleType(capabilities, "carFillable")
        or AdvancedDamageSystem.matchesVehicleType(capabilities, "woodTruck") then
        return true
    end

    return AdvancedDamageSystem.matchesVehicleType(capabilities, "tractor")
        and AdvancedDamageSystem.hasStoreCategory(capabilities, "trucks")
end

function AdvancedDamageSystem.fillLubricationCapabilities(capabilities)
    if capabilities.hasThreePointHitch == true then
        AdvancedDamageSystem.enableHitchLubrication(capabilities)
    end

    if AdvancedDamageSystem.getIsExcludedFromLubricationCapabilities(capabilities) then
        return
    end

    local baseVehicleType = capabilities.baseVehicleType

    -- The work-unit flag is also the master switch for split harvester
    -- points. Unknown harvesters retain the legacy point if no split applies.
    if capabilities.harvestProfile ~= nil then
        AdvancedDamageSystem.enableWorkUnitLubrication(capabilities)
        AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
    end

    local requiresWorkUnitAndSteeringLubrication = AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "balerDrivable",
        "balersRound"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "selfPropelledMower",
        "mowers"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "selfPropelledSowingMachineConsumable",
        "ricePlanters"
    ) or baseVehicleType == "vineHarvesterOverloading"

    if requiresWorkUnitAndSteeringLubrication then
        AdvancedDamageSystem.enableWorkUnitLubrication(capabilities)
        AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
    end

    local requiresWorkUnitSteeringAndLoaderLubrication = AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "forestryExcavator",
        "forestryExcavators"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "selfPropelledFellerBuncher",
        "forestryHarvesters"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "woodHarvester",
        "forestryHarvesters"
    ) or baseVehicleType == "forestryExcavatorHarvester"
        or baseVehicleType == "forestryExcavatorHarvesterGrapple"

    if requiresWorkUnitSteeringAndLoaderLubrication then
        AdvancedDamageSystem.enableWorkUnitLubrication(capabilities)
        AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
        AdvancedDamageSystem.enableLoaderEquipmentLubrication(capabilities)
    end

    -- Forwarders and grapple excavators: the crane and the grapple are the
    -- loader point, there is no work unit of bearings and chains.
    local requiresForestryCraneLubrication = AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "forestryExcavatorGrapple",
        "forestryMisc"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "forwarder",
        "forestryForwarders",
        "forestryMisc"
    )

    if requiresForestryCraneLubrication then
        AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
        AdvancedDamageSystem.enableLoaderEquipmentLubrication(capabilities)
    end

    local requiresSteeringLubricationOnly = AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "drivableMixerWagon",
        "forageMixers"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "selfPropelledLeveler",
        "miscDrivables"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "selfPropelledManureBarrel",
        "slurryTanks"
    ) or capabilities.isSelfPropelledSprayer or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "seedTreater",
        "belts"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "woodCrusherDrivable",
        "woodChippers"
    )

    if requiresSteeringLubricationOnly then
        AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
    end

    local requiresSteeringAndLoaderLubrication = AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "loaderVehicle",
        "beetLoading",
        "miscDrivables"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "teleHandler",
        "forklifts",
        "skidSteerVehicles",
        "teleLoaderVehicles"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "tractor",
        "frontLoaderVehicles",
        "teleLoaderVehicles",
        "wheelLoaderVehicles"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "tractorReverseDriving",
        "wheelLoaderVehicles"
    )

    if requiresSteeringAndLoaderLubrication then
        AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
        AdvancedDamageSystem.enableLoaderEquipmentLubrication(capabilities)
    end

    local requiresTractorSteeringLubrication = AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "tractor",
        "tractorsS",
        "tractorsM",
        "tractorsL"
    ) or AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "tractorReverseDriving",
        "tractorsS",
        "tractorsM",
        "tractorsL"
    ) or AdvancedDamageSystem.hasStoreCategory(
        capabilities,
        "tractorsS",
        "tractorsM",
        "tractorsL"
    )

    if requiresTractorSteeringLubrication then
        AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
    end

    if AdvancedDamageSystem.matchesVehicleTypeAndCategory(
        capabilities,
        "tractorForestry",
        "forestryMisc"
    ) then
        AdvancedDamageSystem.enableFrontAxleSteeringLubrication(capabilities)
        AdvancedDamageSystem.enableLoaderEquipmentLubrication(capabilities)
    end
end

function AdvancedDamageSystem.fillConstructionCapabilities(capabilities)
    local hasWheelRunningGear = capabilities.hasWheels and not capabilities.hasCrawlerTracks
    capabilities.brakeBreakdowns = hasWheelRunningGear
    capabilities.wheelBearingBreakdowns = hasWheelRunningGear
    capabilities.steeringLinkageBreakdowns = hasWheelRunningGear
    capabilities.trackBreakdowns = capabilities.hasCrawlerTracks

    if capabilities.hasCrawlerTracks then
        capabilities.frontAxleSteeringLubricationEnabled = false
    end
end

function AdvancedDamageSystem.fillExclusionCapabilities(vehicle, capabilities)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if capabilities == nil then
        return nil
    end

    local vehicleName = vehicle ~= nil and vehicle.getFullName ~= nil and vehicle:getFullName() or nil
    capabilities.isExcludedByDefault = capabilities.isElectricVehicle == true
        or (vehicleName ~= nil and DEFAULT_EXCLUDED_VEHICLE_NAMES[vehicleName] == true)

    -- Only name-based exclusions can be lifted by UEY. A joining client may
    -- not have the live listing yet, and a purchase removes it altogether.
    local locked = capabilities.isExcludedByDefault
    if spec ~= nil and not capabilities.isElectricVehicle then
        if spec.serverExclusionLocked ~= nil then
            locked = spec.serverExclusionLocked
        elseif locked then
            locked = spec.UEYItem ~= true and ADS_UsedVehicles.getUEYItem(vehicle) == nil
        end
    end

    capabilities.isExclusionLocked = locked
    capabilities.isADSExcluded = spec == nil or locked or spec.isExcludedByPlayer == true
    return capabilities.isADSExcluded
end

-- Dashboard family only. A chipper can share the hydraulic instruments
-- without acquiring a loader boom, and a timber truck keeps its road panel.
local FORESTRY_LOADER_DASHBOARDS = {
    woodHarvester = true, forwarder = true, selfPropelledFellerBuncher = true,
    forestryExcavator = true, forestryExcavatorGrapple = true,
    forestryExcavatorHarvester = true, forestryExcavatorHarvesterGrapple = true,
    tractorForestry = true, woodCrusherDrivable = true
}

function AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return nil
    end

    ADS_VehicleProfile.refreshCatalog(vehicle)
    local capabilities = AdvancedDamageSystem.createDefaultVehicleCapabilities(vehicle)
    AdvancedDamageSystem.fillExclusionCapabilities(vehicle, capabilities)
    if capabilities.isElectricVehicle then
        spec.adsVehicleCapabilities = capabilities
        return capabilities
    end
    AdvancedDamageSystem.fillResolvedVehicleType(capabilities)
    -- Fluid capacity families also cover forestry machines and excavators.
    -- A tractor's bracket for a detachable front loader is not a tool coupling.
    local kind = string.lower(capabilities.resolvedVehicleType)
    capabilities.isSelfPropelledLoader = ADS_Hydraulic.getBoomCoupling(vehicle) ~= false
        or AdvancedDamageSystem.hasStoreCategory(capabilities, "wheelLoaderVehicles", "frontLoaderVehicles",
            "teleLoaderVehicles", "skidSteerVehicles", "forklifts")
        or kind == "wheelloader" or kind == "loader" or kind == "telehandler" or kind == "teleloader"
        or kind == "skidsteer" or kind == "forklift"
    capabilities.usesLoaderDashboard = capabilities.isSelfPropelledLoader
    for typeName in pairs(capabilities.vehicleTypeHierarchy) do
        if FORESTRY_LOADER_DASHBOARDS[typeName] then
            capabilities.usesLoaderDashboard = true
            break
        end
    end
    capabilities.harvestProfile = ADS_VehicleProfile.detectHarvestProfile(vehicle, capabilities)
    if vehicle.spec_mower ~= nil then
        capabilities.mower = ADS_VehicleProfile.detectMowerProfile(vehicle)
        if capabilities.mower ~= nil then AdvancedDamageSystem.enableWorkUnitLubrication(capabilities) end
    end

    -- Horsepower and vehicle type are the only aspiration evidence FS25 provides.
    local hasTurbocharger, turbochargerSource = ADS_VehicleProfile.detectHasTurbocharger(vehicle, capabilities)
    capabilities.hasTurbocharger = hasTurbocharger == true
    capabilities.hasTurbochargerSource = turbochargerSource

    capabilities.hasThreePointHitch = ADS_VehicleProfile.detectHasThreePointHitch(vehicle)
    AdvancedDamageSystem.fillGeneralMechanicCapabilities(capabilities)
    AdvancedDamageSystem.fillLubricationCapabilities(capabilities)
    AdvancedDamageSystem.fillConstructionCapabilities(capabilities)
    local hasWorkEquipment, workEquipmentSource = ADS_VehicleProfile.detectHasWorkEquipment(vehicle, capabilities)
    capabilities.hasWorkEquipment = hasWorkEquipment == true
    capabilities.hasWorkEquipmentSource = workEquipmentSource
    if capabilities.hasWorkEquipment then
        -- Wood trucks skip general grease, but their own crane must have its
        -- loader service point and hydraulic components.
        capabilities.hydraulicsEnabled = true
        AdvancedDamageSystem.enableLoaderEquipmentLubrication(capabilities)
    end
    ADS_VehicleProfile.resolveCapabilityFeatures(vehicle, capabilities)
    capabilities.requiresLubrication = capabilities.workUnitLubricationEnabled == true
        or capabilities.frontAxleSteeringLubricationEnabled == true
        or capabilities.loaderEquipmentLubricationEnabled == true
        or capabilities.hitchLubricationEnabled == true
        or capabilities.ptoLubricationEnabled == true
    spec.adsVehicleCapabilities = capabilities
    return capabilities
end

function AdvancedDamageSystem.getVehicleCapabilities(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.adsVehicleCapabilities or nil
end

function AdvancedDamageSystem.getVehicleCapability(vehicle, capabilityName)
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle)
    return capabilities ~= nil and capabilities[capabilityName] == true
end

local finishVehicleLoad

function AdvancedDamageSystem.refreshVehicleExclusionCapabilities(vehicle)
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle)
    local excluded = AdvancedDamageSystem.fillExclusionCapabilities(vehicle, capabilities)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec ~= nil and spec.adsLoadDeferred and capabilities ~= nil and not capabilities.isExclusionLocked then
        spec.adsLoadDeferred = nil
        finishVehicleLoad(vehicle, nil)
    end
    return excluded
end

function AdvancedDamageSystem.hasCVTTransmission(vehicle)
    return AdvancedDamageSystem.getVehicleCapability(vehicle, "hasCVTTransmission")
end

function AdvancedDamageSystem.hasCVTAddon(vehicle)
    return AdvancedDamageSystem.getVehicleCapability(vehicle, "hasCVTAddon")
end

function AdvancedDamageSystem.getIsElectricVehicle(vehicle)
    return AdvancedDamageSystem.getVehicleCapability(vehicle, "isElectricVehicle")
end

function AdvancedDamageSystem.getIsVehicleExcludedByDefault(vehicle)
    return AdvancedDamageSystem.getVehicleCapability(vehicle, "isExcludedByDefault")
end

function AdvancedDamageSystem.getIsExclusionLockedByDefault(vehicle)
    return AdvancedDamageSystem.getVehicleCapability(vehicle, "isExclusionLocked")
end

function AdvancedDamageSystem:getIsADSExcluded()
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(self)
    return capabilities == nil or capabilities.isADSExcluded == true
end

-- ==========================================================
--                      MODULE LOADING
-- ==========================================================

source(g_currentModDirectory .. "scripts/core/ADS_Thermal.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Electrical.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Headers.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Mowers.lua")
source(g_currentModDirectory .. "scripts/core/ADS_DieselFuel.lua")
source(g_currentModDirectory .. "scripts/core/ADS_DieselStart.lua")
source(g_currentModDirectory .. "scripts/core/ADS_VehiclePerformance.lua")
source(g_currentModDirectory .. "scripts/core/ADS_GlowPlugs.lua")
source(g_currentModDirectory .. "scripts/core/ADS_ExhaustPuffs.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Consumables.lua")
source(g_currentModDirectory .. "scripts/core/ADS_AIWorker.lua")
source(g_currentModDirectory .. "scripts/core/workshop/ADS_Workshop.lua")
source(g_currentModDirectory .. "scripts/core/ADS_ParkedLeaks.lua")
source(g_currentModDirectory .. "scripts/core/workshop/ADS_WorkshopState.lua")
ADS_Consumables.registerMaintenanceState()
source(g_currentModDirectory .. "scripts/core/ADS_Maintenance.lua")
source(g_currentModDirectory .. "scripts/core/ADS_VehicleCatalog.lua")
source(g_currentModDirectory .. "scripts/core/catalog/tractorsS.lua")
source(g_currentModDirectory .. "scripts/core/catalog/tractorsM.lua")
source(g_currentModDirectory .. "scripts/core/catalog/tractorsL.lua")
source(g_currentModDirectory .. "scripts/core/catalog/planters.lua")
source(g_currentModDirectory .. "scripts/core/catalog/loaders.lua")
source(g_currentModDirectory .. "scripts/core/catalog/harvesters.lua")
source(g_currentModDirectory .. "scripts/core/catalog/forestry.lua")
source(g_currentModDirectory .. "scripts/core/catalog/selfPropelled.lua")
source(g_currentModDirectory .. "scripts/core/catalog/trucks.lua")
source(g_currentModDirectory .. "scripts/core/catalog/frontLoaders.lua")
source(g_currentModDirectory .. "scripts/core/catalog/balers.lua")
source(g_currentModDirectory .. "scripts/core/catalog/applicators.lua")
source(g_currentModDirectory .. "scripts/core/catalog/tippers.lua")
source(g_currentModDirectory .. "scripts/core/catalog/seeders.lua")
source(g_currentModDirectory .. "scripts/core/catalog/mowers.lua")
source(g_currentModDirectory .. "scripts/core/catalog/baleHandling.lua")
source(g_currentModDirectory .. "scripts/core/catalog/plows.lua")
source(g_currentModDirectory .. "scripts/core/catalog/tillage.lua")
source(g_currentModDirectory .. "scripts/core/catalog/trailers.lua")
source(g_currentModDirectory .. "scripts/core/catalog/headers.lua")
source(g_currentModDirectory .. "scripts/core/catalog/loaderTools.lua")
source(g_currentModDirectory .. "scripts/core/catalog/forestryTools.lua")
source(g_currentModDirectory .. "scripts/core/catalog/rootCrops.lua")
source(g_currentModDirectory .. "scripts/core/ADS_VehicleProfile.lua")
source(g_currentModDirectory .. "scripts/core/ADS_VehicleState.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Factors.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Hydraulic.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Tyres.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Components.lua")
source(g_currentModDirectory .. "scripts/core/ADS_VehicleSetup.lua")
source(g_currentModDirectory .. "scripts/core/ADS_PartsShop.lua")
source(g_currentModDirectory .. "scripts/core/workshop/ADS_DealerWorkshop.lua")
source(g_currentModDirectory .. "scripts/core/workshop/ADS_MobileWorkshop.lua")
source(g_currentModDirectory .. "scripts/core/workshop/ADS_OwnWorkshop.lua")
source(g_currentModDirectory .. "scripts/core/workshop/ADS_PlayerWorkshop.lua")
source(g_currentModDirectory .. "scripts/ADS_UsedVehicles.lua")
source(g_currentModDirectory .. "scripts/core/workshop/ADS_Evacuation.lua")
source(g_currentModDirectory .. "scripts/core/workshop/ADS_RepairContracts.lua")

-- ==========================================================
--                     GENERAL HELPERS
-- ==========================================================

local function log_dbg(...)
    if ADS_Config and ADS_Config.DEBUG then
        local args = {...}
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_SPEC] " .. table.concat(args, " "))
    end
end

-- ==========================================================
--                    VEHICLE EXCLUSION
-- ==========================================================

function AdvancedDamageSystem.raiseAllADSDirtyFlags(vehicle)
    if vehicle == nil or not vehicle.isServer then
        return false
    end

    local syncModules = {
        ADS_VehicleState,
        ADS_Thermal,
        ADS_Electrical,
        ADS_Consumables,
        ADS_Components,
        ADS_VehiclePerformance
    }

    local raised = false
    for _, syncModule in ipairs(syncModules) do
        raised = syncModule.raiseDirty(vehicle) or raised
    end
    -- A client joining during exclusion received neither inspection data nor a log.
    return ADS_Maintenance.raiseDirty(vehicle, true) or raised
end

function AdvancedDamageSystem:setADSPlayerExcluded(isExcluded, noEventSend)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return false, "unsupported"
    end

    if AdvancedDamageSystem.getIsExclusionLockedByDefault(self) then
        return false, "default"
    end

    local requestedValue = isExcluded == true
    if spec.isExcludedByPlayer == requestedValue then
        return false, "unchanged"
    end

    AdvancedDamageSystem.flushInactiveSimulation(self)
    if requestedValue and self.isServer then
        if ADS_RoomHeating and ADS_RoomHeating.active then ADS_RoomHeating.detach(self) end
        ADS_Electrical.disconnectVehiclePower(self)
    end
    spec.adsUpdateSchedule = nil
    spec.adsUpdateInactiveOnLoad = false
    spec.isExcludedByPlayer = requestedValue
    AdvancedDamageSystem.refreshVehicleExclusionCapabilities(self)
    ADS_Thermal.resetParkedClock(self)
    ADS_Electrical.onExclusionChanged(self, self:getIsADSExcluded())

    if self:getIsADSExcluded() then
        spec.parkedLeaks = nil
        ADS_Consumables.resetEngineOilPressure(spec)
        spec.engineBlockHeater = nil
        if spec.glowPlugCycle ~= nil then ADS_GlowPlugs.reset(self) end
        if spec.radiatorFanReversal ~= nil then
            ADS_Consumables.stopRadiatorFanReversal(self)
        end
        ADS_VehiclePerformance.clearNotifications(self)
    end

    self:reconcileEffectLifecycle()
    AdvancedDamageSystem.raiseAllADSDirtyFlags(self)

    if self.isClient and ADS_Main ~= nil and ADS_Main.hud ~= nil
            and g_localPlayer ~= nil and g_localPlayer.getCurrentVehicle ~= nil
            and g_localPlayer:getCurrentVehicle() == self then
        ADS_Main.hud:setVehicle(self)
        ADS_Main.hud:setVisible(not self:getIsADSExcluded(), true)
    end

    if self.isServer and not noEventSend and ADS_VehicleExclusionEvent ~= nil then
        ADS_VehicleExclusionEvent.sendToClients(self, spec.isExcludedByPlayer)
    end

    return true
end

-- ==========================================================
--                          REGISTRATION
-- ==========================================================

function AdvancedDamageSystem.initSpecialization()
    log_dbg("initSpecialization called.")
    ADS_Thermal.installCompatibilityAliases()
    ADS_Consumables.installCompatibilityAliases()
    ADS_AIWorker.installCompatibilityAliases()
    ADS_Maintenance.installCompatibilityAliases()
    ADS_VehicleProfile.installCompatibilityAliases()
    ADS_VehicleState.installCompatibilityAliases()
    ADS_Factors.installCompatibilityAliases()
    ADS_Components.installCompatibilityAliases()
    ADS_UsedVehicles.installCompatibilityAliases()
    local schema = Vehicle.xmlSchema
    local schemaSavegame = Vehicle.xmlSchemaSavegame

    schema:setXMLSpecializationType("AdvancedDamageSystem")

    ADS_VehicleProfile.registerXMLPaths(schema)

    local baseKey = "vehicles.vehicle(?).AdvancedDamageSystem"
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#isExcludedByPlayer", "Player-controlled ADS exclusion flag")
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#isExcludedByUser", "Legacy player-controlled ADS exclusion flag")
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#isSimulationInactive", "Inactive ADS main simulation mode", false)
    ADS_UsedVehicles.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Factors.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Components.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#acceleratorPedalLimit", "Driver accelerator pedal limit")
    ADS_VehiclePerformance.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_VehicleState.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Electrical.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Consumables.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_ParkedLeaks.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Thermal.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Maintenance.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_VehicleToolBox.registerSavegameSchema(schemaSavegame, baseKey)

    schema:setXMLSpecializationType()
end

-- FS25 validates listener methods before initSpecialization can install aliases.
function AdvancedDamageSystem:onFillUnitFillLevelChanged(...)
    return ADS_VehicleState.onFillUnitFillLevelChanged(self, ...)
end

function AdvancedDamageSystem.registerEventListeners(vehicleType)
    log_dbg("registerEventListeners called for vehicleType:", vehicleType.name)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onPostLoad", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onFillUnitFillLevelChanged", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onPreDelete", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onEnterVehicle", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onLeaveVehicle", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onAIJobStarted", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onAIJobFinished", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onPostUpdate", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteUpdateStream", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onReadUpdateStream", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "saveToXMLFile", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onRegisterActionEvents", AdvancedDamageSystem)
end

function AdvancedDamageSystem.registerOverwrittenFunctions(vehicleType)
    ADS_Evacuation.registerOverwrittenFunctions(vehicleType)
    ADS_Electrical.registerOverwrittenFunctions(vehicleType)
    ADS_VehiclePerformance.registerOverwrittenFunctions(vehicleType)
    ADS_VehicleState.registerOverwrittenFunctions(vehicleType)
    ADS_Components.registerOverwrittenFunctions(vehicleType)
    ADS_Thermal.registerOverwrittenFunctions(vehicleType)
end

function AdvancedDamageSystem.registerFunctions(vehicleType)
    log_dbg("registerFunctions called for vehicleType:", vehicleType.name)
    SpecializationUtil.registerFunction(vehicleType, "adsUpdate", AdvancedDamageSystem.adsUpdate)
    SpecializationUtil.registerFunction(vehicleType, "setADSPlayerExcluded", AdvancedDamageSystem.setADSPlayerExcluded)
    SpecializationUtil.registerFunction(vehicleType, "getIsADSExcluded", AdvancedDamageSystem.getIsADSExcluded)

    ADS_VehiclePerformance.registerFunctions(vehicleType)
    ADS_VehicleProfile.registerFunctions(vehicleType)
    ADS_VehicleState.registerFunctions(vehicleType)
    ADS_Factors.registerFunctions(vehicleType)
    ADS_Components.registerFunctions(vehicleType)
    ADS_Thermal.registerFunctions(vehicleType)
    ADS_Electrical.registerFunctions(vehicleType)
    ADS_Consumables.registerFunctions(vehicleType)
    ADS_AIWorker.registerFunctions(vehicleType)
    ADS_Maintenance.registerFunctions(vehicleType)
end

-- ==========================================================
--                         NETWORK STREAMS
-- ==========================================================

-- With many mods installed a vehicle can hold more specializations than the
-- dirty mask can tell apart. Flags raised by another mod (such as AutoDrive's
-- status) then read as every ADS flag, and all ADS state was resent with each
-- of them. Count our own raises and remember what each connection has received
-- instead of reading the ADS bits from the engine mask.
local SYNC_GROUPS = {
    "vehicleState", "odometer", "thermal", "electrical", "consumables", "components", "breakdowns", "maintenance", "inspection"
}

function AdvancedDamageSystem:onWriteStream(streamId, connection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    -- The server uniqueId first: clients get a local one (see
    -- ADS_WorkshopState.getVehicleKey).
    streamWriteString(streamId, tostring(self.uniqueId or ""))
    streamWriteBool(streamId, spec.isExcludedByPlayer == true)
    streamWriteBool(streamId, spec.UEYItem == true)
    if not streamWriteBool(streamId, not self:getIsADSExcluded()) then
        return
    end

    ADS_VehicleState.writeStream(self, streamId)
    ADS_Thermal.writeStream(self, streamId)
    ADS_Electrical.writeStream(self, streamId)
    ADS_Consumables.writeStream(self, streamId)
    ADS_Components.writeStream(self, streamId)
    ADS_VehiclePerformance.writeStream(self, streamId)
    ADS_Maintenance.writeStream(self, streamId)
    ADS_Maintenance.writeLogStream(self, streamId)
    ADS_Utils.markFullStateSent(spec, connection, SYNC_GROUPS)

    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.acceleratorPedalLimit, 1.0, 0.0, 1.0))
    ADS_VehiclePerformance.writeCruiseControlStream(self, streamId)
end

function AdvancedDamageSystem:onReadStream(streamId, connection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local serverUniqueId = streamReadString(streamId)
    spec.serverUniqueId = serverUniqueId ~= "" and serverUniqueId or nil
    spec.isExcludedByPlayer = streamReadBool(streamId)
    spec.UEYItem = streamReadBool(streamId)
    local hasADSData = streamReadBool(streamId)
    -- Keep the player's switch independent of the server's admission decision.
    spec.serverExclusionLocked = not hasADSData and not spec.isExcludedByPlayer
    AdvancedDamageSystem.refreshVehicleExclusionCapabilities(self)
    if not hasADSData then
        return
    end
    ADS_VehicleState.readStream(self, streamId)
    ADS_Thermal.readStream(self, streamId, true)
    ADS_Electrical.readStream(self, streamId)
    ADS_Consumables.readStream(self, streamId)
    ADS_Components.readStream(self, streamId)
    -- Reading consumables can cache the old pump's effect. Wear alone may
    -- change without any breakdown or debug effect in the following block.
    ADS_VehiclePerformance.invalidateResolvedEffects(self)
    ADS_VehiclePerformance.readStream(self, streamId)
    ADS_Maintenance.readStream(self, streamId)
    ADS_Maintenance.readLogStream(self, streamId)
    ADS_Consumables.refreshDerivedOilState(self)

    spec.acceleratorPedalLimit = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    local cruiseSpeed, cruiseSpeedReverse = ADS_VehiclePerformance.readCruiseControlStream(self, streamId)

    self:reconcileEffectLifecycle()
    ADS_VehiclePerformance.restoreStreamedCruiseControlSpeed(self, cruiseSpeed, cruiseSpeedReverse)
end

function AdvancedDamageSystem:onWriteUpdateStream(streamId, connection, dirtyMask)
    if not connection:getIsServer()
        and streamWriteBool(streamId, self.spec_AdvancedDamageSystem ~= nil and not self:getIsADSExcluded()) then
        local spec = self.spec_AdvancedDamageSystem
        local records = ADS_Utils.getSyncRecords(spec, connection, SYNC_GROUPS)
        local getSyncMask = ADS_Utils.getSyncMask
        ADS_VehicleState.writeUpdateStream(self, streamId, getSyncMask(spec, records, "vehicleState"),
            self.spec_drivable ~= nil and getSyncMask(spec, records, "odometer") ~= 0)
        ADS_Thermal.writeUpdateStream(self, streamId, getSyncMask(spec, records, "thermal"))
        ADS_Electrical.writeUpdateStream(self, streamId, getSyncMask(spec, records, "electrical"))
        ADS_Consumables.writeUpdateStream(self, streamId, getSyncMask(spec, records, "consumables"))
        ADS_Components.writeUpdateStream(self, streamId, getSyncMask(spec, records, "components"))
        ADS_VehiclePerformance.writeUpdateStream(self, streamId, getSyncMask(spec, records, "breakdowns"))
        ADS_Maintenance.writeUpdateStream(self, streamId, getSyncMask(spec, records, "maintenance"),
            getSyncMask(spec, records, "inspection"))
    end
end

function AdvancedDamageSystem:onReadUpdateStream(streamId, timestamp, connection)
    -- Read according to the packet without changing the player's switch.
    if connection:getIsServer() and streamReadBool(streamId) then
        -- New UEY stock may send its first dirty state before the listing
        -- event. Complete deferred setup first so it cannot reset that state.
        local spec = self.spec_AdvancedDamageSystem
        if spec.serverExclusionLocked or spec.adsLoadDeferred then
            spec.serverExclusionLocked = false
            AdvancedDamageSystem.refreshVehicleExclusionCapabilities(self)
        end
        ADS_VehicleState.readUpdateStream(self, streamId)
        ADS_Thermal.readUpdateStream(self, streamId)
        ADS_Electrical.readUpdateStream(self, streamId)
        ADS_Consumables.readUpdateStream(self, streamId)
        local componentsUpdated = ADS_Components.readUpdateStream(self, streamId)
        local performanceUpdated = ADS_VehiclePerformance.readUpdateStream(self, streamId)
        ADS_Maintenance.readUpdateStream(self, streamId)
        -- The consumables reader already calculated lubrication. Only later
        -- component or effect data can change that result.
        if componentsUpdated or performanceUpdated then
            ADS_Consumables.refreshDerivedOilState(self)
        end
    end
end
-- ==========================================================
--                    LIFECYCLE HELPERS
-- ==========================================================

local function initializeDirtyFlags(vehicle)
    if not vehicle.isServer then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    spec.adsDirtyFlag_vehicleState = vehicle:getNextDirtyFlag()
    spec.adsDirtyFlag_thermal = vehicle:getNextDirtyFlag()
    spec.adsDirtyFlag_electrical = vehicle:getNextDirtyFlag()
    spec.adsDirtyFlag_consumables = vehicle:getNextDirtyFlag()
    spec.adsDirtyFlag_components = vehicle:getNextDirtyFlag()
    spec.adsDirtyFlag_breakdowns = vehicle:getNextDirtyFlag()
    spec.adsDirtyFlag_maintenance = vehicle:getNextDirtyFlag()
end

local function loadSoundSamples(vehicle)
    if ADS_Audio ~= nil and ADS_Audio.loadVehicleSamples ~= nil then
        return ADS_Audio.loadVehicleSamples(vehicle)
    end
end

-- ==========================================================
--                         SAVEGAME
-- ==========================================================

function AdvancedDamageSystem:saveToXMLFile(xmlFile, key, usedModNames)
    log_dbg("saveToXMLFile called for vehicle:", self:getFullName(), "with key:", key)
    local spec = self.spec_AdvancedDamageSystem
    -- A save can arrive while cranking. Restore the real bank before any
    -- serializer looks at charge, component wear, faults or in-flight fuel.
    if spec and spec.startSim then ADS_TestLabTools.resetStartSim(self) end
    -- Settle pending passive simulation without changing its scheduling mode.
    AdvancedDamageSystem.flushInactiveSimulation(self, true)
    if spec ~= nil and not AdvancedDamageSystem.getIsExclusionLockedByDefault(self) then
        xmlFile:setValue(key .. "#isExcludedByPlayer", spec.isExcludedByPlayer == true)
        local schedule = spec.adsUpdateSchedule
        local inactiveMode = schedule ~= nil and schedule.slow == true
            or (schedule == nil and spec.adsUpdateInactiveOnLoad == true)
        xmlFile:setValue(key .. "#isSimulationInactive", self.isServer == true and not self:getIsADSExcluded()
            and inactiveMode and ADS_VehicleState.getIsSimulationInactive(self) == true)
        ADS_UsedVehicles.saveState(self, xmlFile, key)
        xmlFile:setValue(
            key .. "#acceleratorPedalLimit",
            AdvancedDamageSystem.sanitizeNumber(spec.acceleratorPedalLimit, 1.0, 0.0, 1.0)
        )
        ADS_VehicleState.saveState(self, xmlFile, key)
        ADS_VehiclePerformance.saveState(self, xmlFile, key)
        ADS_Thermal.saveState(self, xmlFile, key)
        ADS_Electrical.saveState(self, xmlFile, key)
        ADS_Consumables.saveState(self, xmlFile, key)
        if self.isServer then ADS_ParkedLeaks.saveState(self, xmlFile, key) end
        ADS_Components.saveState(self, xmlFile, key)
        ADS_Factors.saveState(self, xmlFile, key)
        ADS_Maintenance.saveState(self, xmlFile, key)

        ADS_Maintenance.saveLog(self, xmlFile, key)

        log_dbg("Saved condition:", spec.conditionLevel)
    end
    if spec ~= nil and self.isServer and (ADS_FieldServiceSkid == nil or not ADS_FieldServiceSkid.isStation(self)) then
        ADS_VehicleToolBox.saveState(self, xmlFile, key)
    end
end

-- ==========================================================
--                    VEHICLE LIFECYCLE
-- ==========================================================

function AdvancedDamageSystem:onLoad(savegame)
    local loadingData = self.vehicleLoadingData
    self.adsPointEditorPreview = loadingData ~= nil and loadingData.getCustomParameter ~= nil
        and loadingData:getCustomParameter("adsPointEditorPreview") == true
    log_dbg("onLoad called for vehicle:", self:getFullName())
    local spec = self.spec_AdvancedDamageSystem

    spec.adsVehicleCapabilities = nil
    spec.isExcludedByPlayer = false
    spec.serverExclusionLocked = nil
    spec.adsLoadDeferred = nil
    spec.acceleratorPedalLimit = 1.0
    ADS_UsedVehicles.initializeState(self)

    ADS_VehicleProfile.initializeState(self)
    ADS_Factors.initializeState(self)
    ADS_Components.initializeState(self)
    ADS_VehiclePerformance.initializeState(self)

    spec.lastBlinkingWarningMessage = ""
    spec.blinkingWarningTimer = 0
    spec.startButtonActionEvents = {}
    spec.startButtonDown = false
    spec.startButtonHeld = false
    spec.startButtonUp = false
    spec.ignitionLockStartHeld = false
    spec.ignitionLockStartTriggered = false
    spec.throttleControlActionEvents = {}
    spec.fanReversalActionEvents = {}
    spec.fanReversalHoldStart = nil
    spec.glowPlugActionEvents = {}
    spec.fullThrottleOverridePressed = false
    spec.throttleAdjustmentPressed = false
    spec.throttleAdjustmentModeActive = false

    ADS_VehicleState.initializeState(self)
    ADS_AIWorker.initializeState(self)
    ADS_Thermal.initializeState(self)
    ADS_Consumables.initializeState(self)
    ADS_Electrical.initializeState(self)

    spec.wheelSlipTutorialTimer = 0
    spec.luggingTutorialTimer = 0

    spec.adsUpdateSchedule = nil
    spec.adsUpdateInactiveOnLoad = false
    spec.onUpdateTimer = ADS_Config.SPECIALIZATION.UPDATE_DELAY
    spec.onUpdateRemainder = spec.onUpdateTimer
    spec.metaUpdateTimer = math.random() * ADS_Config.MAIN.META_UPDATE_DELAY
    ADS_Maintenance.initializeState(self)

    initializeDirtyFlags(self)
end

function AdvancedDamageSystem:onPostLoad(savegame)
    log_dbg("onPostLoad called for vehicle:", self:getFullName())
    local spec = self.spec_AdvancedDamageSystem

    AdvancedDamageSystem.initializeVehicleCapabilities(self)

    -- The locker owns physical items even when this vehicle has no ADS simulation.
    if savegame ~= nil and self.isServer and (ADS_FieldServiceSkid == nil or not ADS_FieldServiceSkid.isStation(self)) then
        ADS_VehicleToolBox.loadState(self, savegame.xmlFile, savegame.key .. ".AdvancedDamageSystem")
    end
    if AdvancedDamageSystem.getIsElectricVehicle(self) then return end

    ADS_VehicleProfile.finalizeLoadedState(self)
    spec.isExcludedByPlayer = false
    if savegame ~= nil then
        local exclusionKey = savegame.key .. ".AdvancedDamageSystem#isExcludedByPlayer"
        local legacyExclusionKey = savegame.key .. ".AdvancedDamageSystem#isExcludedByUser"
        local savedValue = savegame.xmlFile:getValue(exclusionKey)
        if savedValue == nil then
            savedValue = savegame.xmlFile:getValue(legacyExclusionKey, false)
        end
        spec.isExcludedByPlayer = ADS_Utils.normalizeBoolValue(savedValue, false)

        local adsKey = savegame.key .. ".AdvancedDamageSystem"
        ADS_UsedVehicles.loadState(self, savegame.xmlFile, adsKey)
    end
    AdvancedDamageSystem.refreshVehicleExclusionCapabilities(self)
    if AdvancedDamageSystem.getIsExclusionLockedByDefault(self) then
        -- A name-based exception can be resolved later by the join stream or UEY.
        spec.adsLoadDeferred = true
        return
    end
    finishVehicleLoad(self, savegame)
end

finishVehicleLoad = function(self, savegame)
    local spec = self.spec_AdvancedDamageSystem
    local restoreBatteryChargeFromSoc = false
    ADS_Components.initializeTyres(self)
    if spec ~= nil and savegame ~= nil then
        local key = savegame.key .. ".AdvancedDamageSystem"

        log_dbg("Attempting to load from key:", key)
        -- Only the server resumes scheduling. The boolean is savegame state;
        -- timestamps and the distribution phase are recreated at the first visit.
        spec.adsUpdateInactiveOnLoad = self.isServer == true
            and ADS_Utils.normalizeBoolValue(savegame.xmlFile:getValue(key .. "#isSimulationInactive", false), false)

        ADS_Factors.loadState(self, savegame.xmlFile, key)
        ADS_Components.loadState(self, savegame.xmlFile, key)
        local recoveredMs = ADS_VehicleState.loadState(self, savegame.xmlFile, key)
        spec.acceleratorPedalLimit = AdvancedDamageSystem.sanitizeNumber(
            savegame.xmlFile:getValue(key .. "#acceleratorPedalLimit", 1.0),
            1.0,
            0.0,
            1.0
        )
        ADS_VehiclePerformance.loadState(self, savegame.xmlFile, key)

        ADS_Thermal.loadState(self, savegame.xmlFile, key)
        restoreBatteryChargeFromSoc = ADS_Electrical.loadState(self, savegame.xmlFile, key)
        ADS_Consumables.loadState(self, savegame.xmlFile, key)
        if self.isServer then ADS_ParkedLeaks.loadState(self, savegame.xmlFile, key) end
        ADS_Maintenance.loadState(self, savegame.xmlFile, key, recoveredMs)
        ADS_Maintenance.loadLog(self, savegame.xmlFile, key)

        ADS_Maintenance.normalizeState(self)
        ADS_AIWorker.ensureState(self)
        self:updateConditionLevel()
    end

    spec.isUnderRoof = self:isUnderRoof()

    loadSoundSamples(self)

    ADS_Thermal.finalizeLoadedState(self)

    ADS_Components.finalizeLoadedState(self)
    ADS_Consumables.finalizeLoadedState(self)
    ADS_VehicleState.finalizeLoadedState(self)


    ADS_VehicleState.initializeSyncState(self)
    ADS_Thermal.initializeSyncState(self)
    ADS_Consumables.initializeSyncState(self)
    ADS_Components.initializeSyncState(self)
    ADS_VehiclePerformance.initializeSyncState(self)
    ADS_Maintenance.initializeSyncState(self)

    self:reconcileEffectLifecycle()

    ADS_VehiclePerformance.restoreSavedCruiseControlSpeed(self, savegame)

    if ADS_Electrical.finalizeLoadedState(self, restoreBatteryChargeFromSoc) then
        log_dbg(" -> Rebuilt available battery charge from SOC.")
    end
    ADS_Electrical.initializeSyncState(self)

    -- Saved state already has its final baseline. New handovers defer the
    -- record until registration has generated the ownership history, so the
    -- baseline never captures the provisional onPostLoad defaults.
    if self.isServer and spec._hasLoadedADSState then
        ADS_Maintenance.ensureBaselineLogEntry(self)
    end
end

function AdvancedDamageSystem:onPreDelete()
    local spec = self.spec_AdvancedDamageSystem
    if not spec or not spec.engineBlockHeater then return end
    if self.isServer and not g_currentMission.isExitingGame then
        ADS_Thermal.flushParked(self)
    end
    spec.engineBlockHeater = nil
end

function AdvancedDamageSystem:onDelete()
    if AdvancedDamageSystem.starterDebug == self then AdvancedDamageSystem.starterDebug = nil end
    if ADS_RoomHeating and ADS_RoomHeating.active then ADS_RoomHeating.detach(self) end
    log_dbg("onDelete called for vehicle:", self:getFullName(), "ID:", self.uniqueId)
    ADS_ExhaustPuffs.release(self)
    ADS_VehicleToolBox.onVehicleDelete(self)
    ADS_Consumables.releaseRadiatorFanDust(self)
    ADS_Consumables.releaseRadiatorFanAudio(self)
    ADS_Consumables.releaseCoolingFanAudio(self)

    if ADS_Audio ~= nil and ADS_Audio.releaseVehicleSamples ~= nil then
        ADS_Audio.releaseVehicleSamples(self)
    end

    if ADS_Main and ADS_Main.vehicles and self.uniqueId and ADS_Main.vehicles[self.uniqueId] then
        if ADS_Main.previousKey == self.uniqueId then
            ADS_Main.previousKey = nil
        end
        ADS_Main.vehicles[self.uniqueId] = nil
        ADS_Main.numVehicles = ADS_Main.numVehicles - 1
        log_dbg(" -> Removed from ADS_Main.vehicles list.")
    end
end

-- ==========================================================
--                          INPUT
-- ==========================================================

local function resetDriverInput(vehicle, spec)
    spec.startButtonDown = false
    spec.startButtonHeld = false
    spec.startButtonUp = false
    spec.ignitionLockStartHeld = false
    spec.ignitionLockStartTriggered = false
    spec.fullThrottleOverridePressed = false
    spec.throttleAdjustmentPressed = false
    spec.throttleAdjustmentModeActive = false
    ADS_VehiclePerformance.resetStarterAttempt(vehicle)
end

function AdvancedDamageSystem:onEnterVehicle(isControlling)
    local spec = self.spec_AdvancedDamageSystem
    if isControlling and spec and ADS_VehiclePerformance and ADS_VehiclePerformance.primeStarterAudio then
        ADS_VehiclePerformance.primeStarterAudio(self)
    end
    ADS_VehiclePerformance.queueMotorStateConfirmation(self)
    if spec == nil or not self.isServer or self:getIsADSExcluded() then
        return
    end
    spec.initialThermalReadings = nil
    resetDriverInput(self, spec)
    ADS_VehicleState.raiseDirty(self)
end

function AdvancedDamageSystem:onLeaveVehicle(wasEntered)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    ADS_VehiclePerformance.queueMotorStateConfirmation(self)
    if spec.dieselStandby then ADS_Audio.discardDieselStandby(self) end
    -- Enterable already cleared the occupant, including on player deletion.
    -- wasEntered is false on the server when a remote driver leaves.
    resetDriverInput(self, spec)
    if spec.startSim then ADS_TestLabTools.resetStartSim(self) end
    if spec.starterTest or spec.starterPreview then ADS_VehiclePerformance.setStarterTest(self, nil) end
    spec.coldAutoStartDeferred = nil
    spec.lastBlinkingWarningMessage = ""
    spec.blinkingWarningTimer = 0
    spec.fanReversalHoldStart = nil
    spec.glowPlugHoldStart = nil
end

function AdvancedDamageSystem:onAIJobStarted()
    ADS_VehiclePerformance.queueMotorStateConfirmation(self)
end

function AdvancedDamageSystem:onAIJobFinished()
    ADS_VehiclePerformance.queueMotorStateConfirmation(self)
end

function AdvancedDamageSystem.updateStartButtonActionEvents(self)
    if not self.isClient or not self:getIsActiveForInput(true) then
        return
    end

    local spec = self.spec_AdvancedDamageSystem
    local motorizedSpec = self.spec_motorized
    if spec == nil or motorizedSpec == nil or spec.startButtonActionEvents == nil then
        return
    end

    local automaticMotorStartEnabled = g_currentMission ~= nil
        and g_currentMission.missionInfo ~= nil
        and g_currentMission.missionInfo.automaticMotorStartEnabled == true

    for inputAction, actionEvent in pairs(spec.startButtonActionEvents) do
        local actionEventId = actionEvent.actionEventId
        local registeredEvent = actionEventId ~= nil
            and g_inputBinding.events ~= nil
            and g_inputBinding.events[actionEventId]
            or nil

        if registeredEvent ~= nil then
            g_inputBinding:setActionEventActive(actionEventId, true)

            if inputAction == InputAction.TOGGLE_MOTOR_STATE then
                g_inputBinding:setActionEventTextVisibility(actionEventId, not automaticMotorStartEnabled)

                local motorState = self:getMotorState()
                if motorState == MotorState.STARTING or motorState == MotorState.ON then
                    g_inputBinding:setActionEventTextPriority(actionEventId, GS_PRIO_VERY_LOW)
                    g_inputBinding:setActionEventText(actionEventId, motorizedSpec.turnOffText)
                else
                    g_inputBinding:setActionEventTextPriority(actionEventId, GS_PRIO_VERY_HIGH)
                    g_inputBinding:setActionEventText(actionEventId, motorizedSpec.turnOnText)
                end
            else
                g_inputBinding:setActionEventTextVisibility(actionEventId, false)
            end
        end
    end
end

function AdvancedDamageSystem:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    -- Electric vehicles keep the native motor and accelerator bindings.
    if not self.isClient or AdvancedDamageSystem.getIsElectricVehicle(self) then
        return
    end
    local spec = self.spec_AdvancedDamageSystem
    local motorizedSpec = self.spec_motorized
    if spec == nil or motorizedSpec == nil then
        return
    end

    self:clearActionEventsTable(spec.startButtonActionEvents)
    self:clearActionEventsTable(spec.throttleControlActionEvents)
    self:clearActionEventsTable(spec.fanReversalActionEvents)
    self:clearActionEventsTable(spec.glowPlugActionEvents)
    spec.throttleAdjustmentActionEventId = nil
    spec.throttleHelpVisible = nil
    spec.fanReversalHoldStart = nil
    spec.glowPlugHoldStart = nil
    spec.glowPlugActionEventId = nil
    spec.fanReversalActionEventId = nil

    if not isActiveForInputIgnoreSelection then
        if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.syncIgnitionLockInput ~= nil then
            ADS_VehiclePerformance.syncIgnitionLockInput(self, false)
        end
        if spec.fullThrottleOverridePressed and ADS_Utils.isLocalVehicleDriver(self) then
            spec.fullThrottleOverridePressed = false
            ADS_FullThrottleEvent.send(self, false)
        end
        spec.throttleAdjustmentPressed = false
        spec.throttleAdjustmentModeActive = false
        return
    end

    if InputAction.ADS_FULL_THROTTLE ~= nil then
        local _, actionEventId = self:addActionEvent(
            spec.throttleControlActionEvents,
            InputAction.ADS_FULL_THROTTLE,
            self,
            AdvancedDamageSystem.onFullThrottleAction,
            true,
            true,
            false,
            true,
            nil,
            nil,
            true
        )

        if actionEventId ~= nil and actionEventId ~= "" then
            g_inputBinding:setActionEventTextVisibility(actionEventId, false)
        end
    end

    if InputAction.ADS_ADJUST_THROTTLE ~= nil then
        local _, actionEventId = self:addActionEvent(
            spec.throttleControlActionEvents,
            InputAction.ADS_ADJUST_THROTTLE,
            self,
            ADS_ThrottleControl.onAdjustmentAction,
            true,
            true,
            false,
            true,
            nil,
            nil,
            true
        )

        if actionEventId ~= nil and actionEventId ~= "" then
            spec.throttleAdjustmentActionEventId = actionEventId
            g_inputBinding:setActionEventText(actionEventId, g_i18n:getText("ads_throttle_adjust_hint"))
            g_inputBinding:setActionEventTextPriority(actionEventId, GS_PRIO_NORMAL)
            g_inputBinding:setActionEventTextVisibility(actionEventId,
                self.spec_drivable ~= nil and not self:getIsADSExcluded())
        end
    end

    -- Seat ownership and installed parts can arrive after registration.
    -- Keep a dormant event so the local update can enable it without re-entry.
    -- Always register it dormant: the input refuses an active event while a
    -- nearby object holds R, and would leave the whole stay in the cab without it.
    if InputAction.ADS_GLOW_PLUG_PREHEAT ~= nil and ADS_GlowPlugs ~= nil
        and not ADS_Utils.isHeadlessServer() and not self:getIsADSExcluded()
        and self.getIsEnteredForInput ~= nil then
        local available = self:getIsEnteredForInput() and ADS_GlowPlugs.hasInput(self)
        local _, actionEventId = self:addActionEvent(
            spec.glowPlugActionEvents,
            InputAction.ADS_GLOW_PLUG_PREHEAT,
            self,
            AdvancedDamageSystem.onGlowPlugPreheatAction,
            true,
            true,
            true,
            false,
            nil,
            nil,
            true
        )

        if actionEventId ~= nil and actionEventId ~= "" then
            if available then g_inputBinding:setActionEventActive(actionEventId, true) end
            spec.glowPlugActionEventId = actionEventId
            spec.glowPlugActionAvailable = available
            spec.glowPlugHelpVisible = available and not ADS_GlowPlugs.isActive(self) and ADS_GlowPlugs.hasPreheater(self)
            spec.preheatIntakeHint = ADS_GlowPlugs.hasIntakeHeater(self)
            g_inputBinding:setActionEventText(actionEventId, g_i18n:getText(
                spec.preheatIntakeHint and "ads_intake_heater_preheat_hint" or "ads_glow_plug_preheat_hint"))
            g_inputBinding:setActionEventTextPriority(actionEventId, GS_PRIO_VERY_HIGH)
            g_inputBinding:setActionEventTextVisibility(actionEventId, spec.glowPlugHelpVisible)
        end
    end

    -- Only an installed reversible fan claims the key, so it stays free on
    -- other vehicles. Entering the vehicle registers the events again.
    if InputAction.ADS_RADIATOR_FAN_REVERSAL ~= nil and ADS_Consumables.hasReversibleFan(self)
        and not self:getIsADSExcluded() then
        -- Both actions default to R. Preheat owns it while available or active.
        local available = spec.glowPlugActionEventId == nil
            or (self:getIsEnteredForInput() and not (spec.glowPlugActionAvailable or ADS_GlowPlugs.isActive(self)))
        local _, actionEventId = self:addActionEvent(
            spec.fanReversalActionEvents,
            InputAction.ADS_RADIATOR_FAN_REVERSAL,
            self,
            AdvancedDamageSystem.onRadiatorFanReversalAction,
            true,
            true,
            true,
            available,
            nil
        )

        if actionEventId ~= nil and actionEventId ~= "" then
            spec.fanReversalActionEventId = actionEventId
            spec.fanReversalActionAvailable = available
            g_inputBinding:setActionEventText(actionEventId, g_i18n:getText("ads_fan_reversal_hint"))
            g_inputBinding:setActionEventTextPriority(actionEventId, GS_PRIO_NORMAL)
            g_inputBinding:setActionEventTextVisibility(actionEventId, available)
        end
    end

    local startInputActions = {
        InputAction.TOGGLE_MOTOR_STATE,
        InputAction.MOTOR_STATE_ON or "MOTOR_STATE_ON"
    }

    for _, inputAction in ipairs(startInputActions) do
        local motorizedActionEvent = motorizedSpec.actionEvents[inputAction]
        if motorizedActionEvent ~= nil and motorizedActionEvent.actionEventId ~= nil then
            g_inputBinding:removeActionEvent(motorizedActionEvent.actionEventId)
        end
        motorizedSpec.actionEvents[inputAction] = nil

        local _, actionEventId = self:addActionEvent(
            spec.startButtonActionEvents,
            inputAction,
            self,
            ADS_VehiclePerformance.onStartButtonAction,
            true,
            true,
            false,
            true,
            nil,
            nil,
            true
        )

        if actionEventId ~= nil then
            g_inputBinding:setActionEventTextVisibility(actionEventId, false)
            g_inputBinding:setActionEventTextPriority(actionEventId, GS_PRIO_VERY_LOW)
        end
    end

    AdvancedDamageSystem.updateStartButtonActionEvents(self)
end

function AdvancedDamageSystem.onFullThrottleAction(self, actionName, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    local spec = self ~= nil and self.spec_AdvancedDamageSystem or nil
    if spec == nil or not ADS_Utils.isLocalVehicleDriver(self) then
        return
    end

    local value = tonumber(inputValue) or 0
    local isPressed = binding ~= nil and binding.isPressed == true
    local fullThrottleOverridePressed = isPressed or value > 0.5

    if spec.fullThrottleOverridePressed ~= fullThrottleOverridePressed then
        spec.fullThrottleOverridePressed = fullThrottleOverridePressed
        ADS_FullThrottleEvent.send(self, fullThrottleOverridePressed)
    end
end

function AdvancedDamageSystem.onGlowPlugPreheatAction(self, actionName, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    local spec = self.spec_AdvancedDamageSystem
    local pressed = (binding ~= nil and binding.isPressed == true) or (tonumber(inputValue) or 0) > 0.5
    if not pressed or not spec.glowPlugActionAvailable then
        spec.glowPlugHoldStart = nil
        return
    end
    local now = g_time or 0
    if spec.glowPlugHoldStart == nil then
        spec.glowPlugHoldStart = now
        spec.glowPlugHoldSent = ADS_GlowPlugs.isActive(self)
    end
    if not spec.glowPlugHoldSent and now - spec.glowPlugHoldStart >= ADS_Config.COMPONENTS.GLOW_PLUGS.HOLD_DURATION then
        spec.glowPlugHoldSent = true
        if self:getIsEnteredForInput() then ADS_GlowPlugs.request(self) end
    end
end

function AdvancedDamageSystem.updateGlowPlugActionEvents(self, isActiveForInput)
    local spec = self.spec_AdvancedDamageSystem
    local preheatAction = spec.glowPlugActionEventId
    if preheatAction == nil then return end

    local driver = isActiveForInput and self:getIsEnteredForInput()
    local available = driver and ADS_GlowPlugs.hasInput(self)
    local cycling = ADS_GlowPlugs.isActive(self)
    local fanAvailable = driver and not (available or cycling)
    local fanAction = spec.fanReversalActionEventId
    -- Disable the current R owner before enabling the other action, so the
    -- binding manager sees only one active ADS registration for this key.
    if fanAction ~= nil and spec.fanReversalActionAvailable and not fanAvailable then
        g_inputBinding:setActionEventActive(fanAction, false)
        g_inputBinding:setActionEventTextVisibility(fanAction, false)
        spec.fanReversalHoldStart = nil
        spec.fanReversalActionAvailable = false
    end
    if spec.glowPlugActionAvailable ~= available then
        g_inputBinding:setActionEventActive(preheatAction, available)
        spec.glowPlugActionAvailable = available
        spec.glowPlugHoldStart = nil
    end
    -- Still receive key-up during the automatic cycle. A continuous hold
    -- must never launch a second cycle when the lamp goes out.
    local visible = available and not cycling and ADS_GlowPlugs.hasPreheater(self)
    if visible then
        local intake = ADS_GlowPlugs.hasIntakeHeater(self)
        if intake ~= spec.preheatIntakeHint then
            spec.preheatIntakeHint = intake
            g_inputBinding:setActionEventText(preheatAction, g_i18n:getText(
                intake and "ads_intake_heater_preheat_hint" or "ads_glow_plug_preheat_hint"))
        end
    end
    if spec.glowPlugHelpVisible ~= visible then
        g_inputBinding:setActionEventTextVisibility(preheatAction, visible)
        spec.glowPlugHelpVisible = visible
    end
    if fanAction ~= nil and fanAvailable and not spec.fanReversalActionAvailable then
        g_inputBinding:setActionEventActive(fanAction, true)
        g_inputBinding:setActionEventTextVisibility(fanAction, true)
        spec.fanReversalActionAvailable = true
    end
end

-- Hold-to-start radiator blow-out. The event also fires every frame while the
-- key is held (triggerAlways): holding is a real-time input gesture, so it is
-- measured with g_time here, and only one request is sent per hold.
function AdvancedDamageSystem.onRadiatorFanReversalAction(self, actionName, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    local spec = self ~= nil and self.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    local isPressed = (binding ~= nil and binding.isPressed == true) or (tonumber(inputValue) or 0) > 0.5
    if not isPressed then
        spec.fanReversalHoldStart = nil
        return
    end
    local now = g_time or 0
    if spec.fanReversalHoldStart == nil then
        spec.fanReversalHoldStart = now
        spec.fanReversalHoldSent = false
    end
    local holdDuration = tonumber(ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.HOLD_DURATION) or 1000
    if not spec.fanReversalHoldSent and now - spec.fanReversalHoldStart >= holdDuration then
        spec.fanReversalHoldSent = true
        ADS_RadiatorFanReversalEvent.request(self)
    end
end

-- ==========================================================
--                 VEHICLE REGISTRATION
-- ==========================================================

local function registerVehicle(vehicle)
    if ADS_Main == nil
        or ADS_Main.vehicles == nil
        or ADS_Main.vehicles[vehicle.uniqueId] ~= nil then
        return
    end

    local ownerFarmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or vehicle.ownerFarmId
    local propertyState = vehicle.propertyState
    local hasSupportedPropertyState = propertyState ~= nil and (
        (VehiclePropertyState.OWNED ~= nil and propertyState == VehiclePropertyState.OWNED)
        or (VehiclePropertyState.LEASED ~= nil and propertyState == VehiclePropertyState.LEASED)
        or (VehiclePropertyState.MISSION ~= nil and propertyState == VehiclePropertyState.MISSION)
    )
    local shopConfigPropertyState = VehiclePropertyState.SHOP_CONFIG
    local isShopConfigVehicle = propertyState ~= nil and (
        (shopConfigPropertyState ~= nil and propertyState == shopConfigPropertyState)
        or propertyState == "SHOP_CONFIG"
    )
    local hasSupportedFarmOwner = ownerFarmId == 0
        or (ownerFarmId ~= nil
            and ownerFarmId ~= FarmManager.SPECTATOR_FARM_ID
            and g_farmManager ~= nil
            and g_farmManager:getFarmById(ownerFarmId) ~= nil)

    if not ((hasSupportedPropertyState and hasSupportedFarmOwner) or isShopConfigVehicle) then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    log_dbg(" -> Registering vehicle in ADS_Main.vehicles list. ID:", vehicle.uniqueId)
    ADS_Main.vehicles[vehicle.uniqueId] = vehicle
    ADS_Main.numVehicles = ADS_Main.numVehicles + 1

    if vehicle.isServer then
        -- A repair contract vehicle was already generated by its contract.
        local isRepairContract = ADS_RepairContracts ~= nil
            and ADS_RepairContracts.isContractVehicle(vehicle)
        local redTapeScheme = nil
        if not isRepairContract and VehiclePropertyState.MISSION ~= nil
            and propertyState == VehiclePropertyState.MISSION then
            redTapeScheme = ADS_UsedVehicles.getRedTapeScheme(vehicle)
        end

        local wasRedTapeInitialized = false
        if redTapeScheme ~= nil and not spec.redTapeInitialized then
            wasRedTapeInitialized = ADS_UsedVehicles.initializeRedTapeVehicle(vehicle, redTapeScheme, true)
        end
        ADS_UsedVehicles.migrateRedTapeServiceBaseline(vehicle)

        local ueyItem = ADS_UsedVehicles.getUEYItem(vehicle)
        local wasUEYInitialized = false
        if ueyItem ~= nil and not spec.UEYItem and not isRepairContract then
            wasUEYInitialized = ADS_UsedVehicles.initializeUEYItem(vehicle, ueyItem)
        end

        if not wasUEYInitialized
            and not wasRedTapeInitialized
            and redTapeScheme == nil
            and not isRepairContract
            and not spec._hasLoadedADSState then
            ADS_UsedVehicles.initializeVehicleFromHistory(vehicle)
        end

        ADS_Maintenance.ensureBaselineLogEntry(vehicle)
    end

end

-- ==========================================================
--                      UPDATE HELPERS
-- ==========================================================

-- Keep the original effect keys for diagnostics, farm notifications and repeat timers.
-- Only the driver's center warning describes the observable symptom.
local centerSymptoms = {
    ads_breakdowns_ecu_malfunction_stage4_message = "ads_symptom_noStart",
    ads_breakdowns_valve_train_malfunction_stage4_message = "ads_symptom_noStart",
    ads_breakdowns_fuel_filter_clogging_stage4_message = "ads_symptom_noStart",
    ads_breakdowns_fuel_line_air_leak_stage4_message = "ads_symptom_noStart",
    ads_breakdowns_fuel_pump_malfunction_stage4_message = "ads_symptom_noStart",
    ads_breakdowns_fuel_injector_malfunction_stage4_message = "ads_symptom_noStart",
    ads_breakdowns_turbocharger_wear_stage4_description = "ads_symptom_noStart",
    ads_breakdowns_engine_jam_stage1_message = "ads_symptom_noCrank",
    ads_breakdowns_corroded_wiring_stage4_message = "ads_symptom_starter",
    ads_breakdowns_cvt_chain_wear_stage4_message = "ads_symptom_slip",
    ads_breakdowns_hydraulic_control_valve_malfunction_stage4_message = "ads_symptom_hydraulics",
    ads_breakdowns_hydraulic_cylinder_internal_leak_stage4_message = "ads_symptom_lift",
    ads_breakdowns_work_equipment_hydraulic_cylinders_stage4_message = "ads_symptom_lift",
    ads_breakdowns_hydraulic_hose_burst_message = "ads_symptom_pressure",
    ads_breakdowns_bearing_wear_stage4_message = "ads_symptom_wheel",
    ads_breakdowns_track_tensioner_malfunction_stage4_message = "ads_symptom_track",
    ads_breakdowns_work_equipment_pins_bushings_stage4_message = "ads_symptom_boom",
    ads_breakdowns_pto_clutch_slip_stage4_message = "ads_symptom_pto",
    ads_breakdowns_seed_meter_jammed_message = "ads_symptom_sowing",
    ads_breakdowns_seed_mechanical_meter_drive_broken_message = "ads_symptom_sowing",
    ads_breakdowns_seed_electric_meter_drive_failed_message = "ads_symptom_sowing",
    ads_breakdowns_seed_hydraulic_meter_drive_failed_message = "ads_symptom_sowing",
    ads_breakdowns_seed_mechanical_fan_failed_message = "ads_symptom_sowing",
    ads_breakdowns_seed_hydraulic_fan_failed_message = "ads_symptom_sowing",
    ads_breakdowns_seed_distribution_failed_message = "ads_symptom_sowing",
}

local function syncBlinkingWarning(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isClient then
        return
    end

    local restrictions = AdvancedDamageSystem.getWarningMessagesEnabled("restriction")
    if restrictions and g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() == vehicle
        and ADS_Electrical.areBatteryTerminalsDisconnected(vehicle) then
        -- Refresh one warning without restarting its entrance. Its short duration lets it expire when the player leaves.
        ADS_Utils.showWarningKey("ads_battery_terminals_disconnected_warning", dt * 3)
        return
    end

    local repeatDelayMs = 180000

    if spec.blinkingWarningTimer == nil then
        spec.blinkingWarningTimer = 0
    end

    if spec.lastBlinkingWarningMessage == nil then
        spec.lastBlinkingWarningMessage = ""
    end

    if spec.blinkingWarningTimer > 0 then
        spec.blinkingWarningTimer = math.max(spec.blinkingWarningTimer - dt, 0)
    end

    local candidateMessage = nil
    local candidateText = nil
    local isActiveForInput = vehicle:getIsActiveForInput(true)
    local isAiActive = vehicle:getIsAIActive()
    local isUnderService = vehicle:isUnderService()
    if not isActiveForInput or isAiActive or isUnderService then
        return
    end
    local operation = AdvancedDamageSystem.getWarningMessagesEnabled("operation")
    local faults = AdvancedDamageSystem.getWarningMessagesEnabled("fault")
    if not operation and not faults and not restrictions then return end
    local isMotorStarted = vehicle:getIsMotorStarted()

    if operation and isMotorStarted
        and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        local spec_motorized = vehicle.spec_motorized
        local motor = spec_motorized ~= nil and spec_motorized.motor or nil
        if motor ~= nil then
            local lastRpm = tonumber(motor:getLastModulatedMotorRpm()) or 0
            local maxRpm = math.max(tonumber(motor.maxRpm) or 0, 0.0001)
            local rpmLoad = lastRpm / maxRpm

            if spec.engineTemperature > -90 then
                if spec.engineTemperature <= ADS_Config.FACTORS.COLD_ENGINE.TEMPERATURE_THRESHOLD
                    and rpmLoad > ADS_Config.FACTORS.COLD_ENGINE.WARNING_RPM_THRESHOLD then
                    candidateMessage = 'ads_spec_cold_engine_message'
                elseif spec.engineTemperature >= ADS_Config.FACTORS.ENGINE_OVERHEAT.TEMPERATURE_THRESHOLD
                        + ADS_Config.FACTORS.ENGINE_OVERHEAT.WARNING_TEMPERATURE_OFFSET then
                    candidateMessage = 'ads_spec_overheat_engine_message'
                end
            end

            local hasTransmissionTemp = AdvancedDamageSystem.hasCVTTransmission(vehicle)
                or (ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getTransmissionType ~= nil
                    and ADS_VehicleProfile.getTransmissionType(vehicle) ~= AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL)
            if candidateMessage == nil and hasTransmissionTemp then
                local transmissionTemperature = AdvancedDamageSystem.sanitizeNumber(spec.transmissionTemperature, 20, -80, 180)
                if transmissionTemperature >= ADS_Config.FACTORS.TRANSMISSION_OVERHEAT.TEMPERATURE_THRESHOLD + 5
                    and rpmLoad > 0.75 then
                    candidateMessage = 'ads_spec_overheat_transmission_message'
                end
            end
        end
    end

    if operation and candidateMessage == nil and isMotorStarted and ADS_Hydraulic ~= nil then
        candidateMessage = ADS_Hydraulic.getFlowWarning(vehicle)
    end

    if faults and candidateMessage == nil then
        for effectId in pairs(ADS_VehiclePerformance.EffectRegistry or {}) do
            local effectData = ADS_VehiclePerformance.resolveEffect(vehicle, effectId)
            if effectData ~= nil and effectData.metadata ~= nil and effectData.metadata.message ~= nil then
                candidateMessage = effectData.metadata.message
                break
            end
        end
    end

    if (faults or restrictions) and candidateMessage == nil
        and ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.getImplementWarningMessage ~= nil then
        candidateMessage, candidateText = ADS_VehiclePerformance.getImplementWarningMessage(vehicle, faults, restrictions)
    end

    -- A running engine without its air filter: warned like a critical breakdown, after them.
    if operation and candidateMessage == nil and isMotorStarted
        and ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable(vehicle, "airFilter")
        and not ADS_Consumables.isConsumableInstalled(vehicle, "airFilter") then
        candidateMessage = 'ads_spec_air_filter_missing_message'
    end

    if candidateMessage ~= nil
            and isActiveForInput
            and not isAiActive
            and not isUnderService
            and (spec.blinkingWarningTimer == 0 or spec.lastBlinkingWarningMessage ~= candidateMessage) then
        local displayKey = centerSymptoms[candidateMessage] or candidateMessage
        ADS_Utils.showWarning(candidateText or g_i18n:getText(displayKey), 3600, displayKey)
        spec.lastBlinkingWarningMessage = candidateMessage
        spec.blinkingWarningTimer = repeatDelayMs
    end
end

-- ==========================================================
--                          UPDATE
-- ==========================================================

function AdvancedDamageSystem:onUpdate(dt, isActiveForInput, isActiveForInputIgnoreSelection, isSelected)
    if self.adsPointEditorPreview then return end
    local spec = self.spec_AdvancedDamageSystem
    local capabilities = spec and spec.adsVehicleCapabilities
    if spec and spec.motorStateConfirmationPending then ADS_VehiclePerformance.sendMotorStateConfirmation(self) end
    if spec == nil or (capabilities and capabilities.isElectricVehicle) then return end
    ADS_ThrottleControl.update(self)
    if self:getIsADSExcluded() then
        if spec.glowPlugActionEventId ~= nil then AdvancedDamageSystem.updateGlowPlugActionEvents(self, false) end
        if spec.ignitionLockStartHeld == true
            and ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.syncIgnitionLockInput ~= nil then
            ADS_VehiclePerformance.syncIgnitionLockInput(self, false)
        end
        if spec.radiatorFanDust ~= nil then ADS_Consumables.releaseRadiatorFanDust(self) end
        if spec.radiatorFanAudio ~= nil then ADS_Consumables.releaseRadiatorFanAudio(self) end
        if spec.coolingFanAudio ~= nil then ADS_Consumables.releaseCoolingFanAudio(self) end
        if spec.starterPreview then ADS_VehiclePerformance.stopStarterPreview(self) end
        if spec.dieselMiss then ADS_DieselStart.clearMiss(self) end
        if spec.dieselRunSound then ADS_Audio.stopDieselRunSound(self) end
        if spec.dieselStandby then ADS_Audio.discardDieselStandby(self) end
        spec.dieselAfterStart, spec.remoteDieselStart, spec.dieselIdleBlendMs = nil, nil, nil
        spec.starterTail = nil
        if spec.starterVoice ~= nil then
            spec.coldCrankSound, spec.starterVoice = nil, nil
            ADS_Audio.resetLoop(self, "vehicle.starterCranking")
        end
        return
    end

    -- Activity must be renewed every frame, including frames skipped by
    -- the effects timer. Dedicated servers cannot rely on audio or exhaust.
    if self.isServer and self.raiseActive then
        local crank = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
        if spec.dieselAfterStart or (crank and crank.lastDieselTickMs and crank.status ~= "IDLE") then
            self:raiseActive()
        end
    end

    self:updateVehicleStateSnapshot(dt)
    ADS_Thermal.syncVanillaMotorTemperature(self)
    AdvancedDamageSystem.updateStartButtonActionEvents(self)
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.syncIgnitionLockInput ~= nil then
        ADS_VehiclePerformance.syncIgnitionLockInput(self, isActiveForInputIgnoreSelection)
    end

    -- Pitch attacks and exhaust pulses can be shorter than one effects tick.
    if spec.starterVoice or spec.starterPreview or spec.starterTail or spec.dieselRunSound then
        ADS_VehiclePerformance.updateStarterSound(self, dt)
    end
    local updateDelay = ADS_Config.SPECIALIZATION.UPDATE_DELAY
    spec.onUpdateTimer = spec.onUpdateTimer + dt

    if spec.onUpdateTimer < updateDelay then
        return
    end

    -- The previous remainder (or the initial prefill) schedules this call,
    -- but has already been accounted for. Never replay a physics sample.
    local updateDt = spec.onUpdateTimer - (spec.onUpdateRemainder or 0)
    spec.onUpdateTimer = spec.onUpdateTimer % updateDelay
    spec.onUpdateRemainder = spec.onUpdateTimer

    local present = self.isClient and not ADS_Utils.isHeadlessServer()
    if present then
        if spec.glowPlugActionEventId ~= nil then
            AdvancedDamageSystem.updateGlowPlugActionEvents(self, isActiveForInputIgnoreSelection == true)
        end
        if ADS_ServicePointHud ~= nil then
            ADS_ServicePointHud.updatePreShiftInspectionCache(self)
        end
        if spec.radiatorFanDust ~= nil then ADS_Consumables.updateRadiatorFanDust(self) end
        if spec.radiatorFanAudio ~= nil then ADS_Consumables.updateRadiatorFanAudio(self) end
        ADS_Consumables.updateCoolingFanAudio(self, updateDt)
    end

    registerVehicle(self)

    self:getSmoothedTemperature(updateDt)

    ADS_VehicleState.updateFuelConsumption(self)
    ADS_Consumables.updateEngineOilPressure(self, updateDt)

    ADS_VehiclePerformance.syncRuntimeStates(self, updateDt)

    if present then
        syncBlinkingWarning(self, updateDt)
        if ADS_Hydraulic ~= nil then ADS_Hydraulic.updateSound(self, updateDt) end
        ADS_VehiclePerformance.syncSideNotifications(self)
    end

    ADS_VehiclePerformance.syncDisableAiWorkers(self)

    if self.isServer and self.getDamageAmount ~= nil and self:getDamageAmount() ~= 0 then
        self:setDamageAmount(0.0, true)
    end

    if ADS_Config.AI_WORKER.ENABLED then
        self:updateAiWorkerCruiseControl(updateDt)
    end

    if self.isServer and ADS_Main and ADS_Main.vehicles and ADS_Main.vehicles[self.uniqueId] == nil and self:getIsControlled() then
        self:updateThermalSystems(updateDt)
    end

    -- Keep the start model in control for the entire final effects tick.
    -- A fresh catch must not inherit that tick, nor may an independent
    -- shutdown leave a pending stroke to run against a stopped engine.
    local running = self.isServer and spec.dieselAfterStart
    ADS_VehiclePerformance.updateActiveFunctions(self, updateDt)
    if running and spec.dieselAfterStart == running then ADS_DieselStart.updateAfterStart(self, updateDt) end
end

function AdvancedDamageSystem:onPostUpdate(dt)
    local spec = self.spec_AdvancedDamageSystem
    local capabilities = spec and spec.adsVehicleCapabilities
    if not self.isClient or ADS_Utils.isHeadlessServer()
        or (capabilities and capabilities.isElectricVehicle) then return end
    -- Advance after the host has delivered this tick's misses, so a new one
    -- cannot reset the envelope between the motor mix and the exhaust frame.
    if spec and spec.dieselMiss then ADS_DieselStart.updateMiss(self, dt) end
    if ADS_ExhaustPuffs.skipDistantPresentation(self, dt) then return end
    -- Independent puff positions must follow each rendered frame, after all
    -- vehicle specializations finish updating their transforms. Exhaust and
    -- fan dust share this path; controls retain the specialization interval.
    ADS_ExhaustPuffs.update(self, dt)
    ADS_Consumables.updateRadiatorFanDustPresentation(self, dt)
end

-- ==========================================================
--                   MAIN SIMULATION SCHEDULE
-- ==========================================================

local function getSimulationTime()
    return (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
end

-- Fractional periods keep the same loss per month on every days-per-month setting.
function AdvancedDamageSystem.getStorageCalendarTime()
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment == nil or environment.dayTime == nil then return nil end
    local days = math.max(tonumber(environment.daysPerPeriod) or 1, 1)
    local day = (tonumber(environment.currentDayInPeriod) or 1) - 1
    local month = (tonumber(environment.currentYear) or 0) * 12 + (tonumber(environment.currentPeriod) or 1)
    return month + math.clamp((day + environment.dayTime / 86400000) / days, 0, 1)
end

local sampledWeatherSource, sampledWeatherTime, sampledWeatherType
local function getParkedWeather(now)
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    local weather = environment ~= nil and environment.weather or nil
    if weather == nil or weather.getCurrentWeatherType == nil then
        return ADS_Main ~= nil and ADS_Main.currentWeather or nil
    end
    if sampledWeatherSource ~= weather or sampledWeatherTime ~= now then
        sampledWeatherSource, sampledWeatherTime = weather, now
        sampledWeatherType = weather:getCurrentWeatherType()
    end
    return sampledWeatherType
end

local function getInactiveUpdateDelay()
    local config = ADS_Config.MAIN
    return math.max(tonumber(config.INACTIVE_UPDATE_DELAY) or 2000, config.UPDATE_DELAY)
end

local function getSimulationErrorTrace(message)
    if debug ~= nil and type(debug.traceback) == "function" then
        return debug.traceback(tostring(message), 2)
    end
    return tostring(message)
end

local function runScheduledSimulation(vehicle, schedule, elapsed, inactive, calendarTime)
    if elapsed <= 0 then return end
    schedule.updating = true
    local options = inactive and {inactive = true, isUnderRoof = schedule.isUnderRoof, weather = schedule.weather} or nil
    local parked = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() ~= true
    if calendarTime ~= nil and (inactive or parked) then
        options = options or {isUnderRoof = vehicle.spec_AdvancedDamageSystem.isUnderRoof == true,
            weather = getParkedWeather(getSimulationTime())}
        options.parkedMonths = math.max(calendarTime - (schedule.lastUpdateCalendarTime or calendarTime), 0)
        -- A battery transfer or setting change can settle just the battery
        -- between scheduled updates. Leave the lubrication interval intact.
        options.batteryMonths = math.max(calendarTime - (schedule.batterySettledUntil
            or schedule.lastUpdateCalendarTime or calendarTime), 0)
        options.batteryCalendarTime = calendarTime
    end
    if schedule.batterySettledUntil ~= nil and calendarTime ~= nil and calendarTime >= schedule.batterySettledUntil then
        schedule.batterySettledUntil = nil
    end
    schedule.lastUpdateCalendarTime = calendarTime
    local ok, message = xpcall(function()
        vehicle:adsUpdate(elapsed, options)
    end, getSimulationErrorTrace)
    schedule.updating = false
    if not ok then error(message, 0) end
end

-- Called before a state-changing action. Settle the old parked interval before
-- starter demand, lights, a repair or an external source can affect its rates.
function AdvancedDamageSystem.flushInactiveSimulation(vehicle, keepSlow)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local schedule = spec ~= nil and spec.adsUpdateSchedule or nil
    if vehicle == nil or not vehicle.isServer or not spec or (not schedule and not spec.parkedThermalMs)
        or (schedule and schedule.updating) or vehicle:getIsADSExcluded() then return end
    -- Saving can flush the inactive schedule during the initial room scan.
    -- Keep its unresolved thermal interval for the first confirmed air sample.
    if not (keepSlow and spec.pendingRoomLoad) then ADS_Thermal.flushParked(vehicle) end
    if not schedule or not schedule.slow then
        if schedule and ADS_Electrical ~= nil and ADS_Electrical.flushElectricalInterval ~= nil then
            ADS_Electrical.flushElectricalInterval(vehicle)
        end
        return
    end
    local now = getSimulationTime()
    local calendarTime = AdvancedDamageSystem.getStorageCalendarTime()
    runScheduledSimulation(vehicle, schedule, math.max(now - schedule.lastUpdateTime, 0), true, calendarTime)
    schedule.lastUpdateTime, schedule.lastSampleTime = now, now
    schedule.lastSampleCalendarTime = calendarTime
    if not keepSlow then schedule.inactiveSince, schedule.slow = nil, false end
end

function AdvancedDamageSystem.updateScheduledSimulation(vehicle, initialDt)
    local spec = vehicle.spec_AdvancedDamageSystem
    local now = getSimulationTime()
    local calendarTime = AdvancedDamageSystem.getStorageCalendarTime()
    local inactive = ADS_VehicleState.getIsSimulationInactive(vehicle)
    local schedule = spec.adsUpdateSchedule
    if schedule == nil or now < schedule.lastSampleTime then
        local slowDelay = getInactiveUpdateDelay()
        local resumeInactive = schedule == nil and spec.adsUpdateInactiveOnLoad == true
            and inactive and slowDelay > ADS_Config.MAIN.UPDATE_DELAY
        local idleAge = resumeInactive and math.max(tonumber(ADS_Config.MAIN.INACTIVE_AFTER) or 30000, 0) or 0
        schedule = {lastUpdateTime = now, lastSampleTime = now, slow = resumeInactive,
            lastUpdateCalendarTime = calendarTime, lastSampleCalendarTime = calendarTime,
            inactiveSince = inactive and now - idleAge or nil, isUnderRoof = spec.isUnderRoof == true,
            slowDelay = slowDelay, nextInactiveTime = resumeInactive and now + math.random() * slowDelay or nil,
            weather = getParkedWeather(now)}
        spec.adsUpdateSchedule = schedule
        spec.adsUpdateInactiveOnLoad = false
        runScheduledSimulation(vehicle, schedule, initialDt, resumeInactive, calendarTime)
        return
    end
    if schedule.updating or now == schedule.lastSampleTime then return end

    if not inactive then
        if schedule.slow then
            -- A change without a pre-action hook is only known at this sample.
            -- Previously sampled time stays passive; only this final sampling
            -- interval may count as active, as in the original main cycle.
            runScheduledSimulation(vehicle, schedule, schedule.lastSampleTime - schedule.lastUpdateTime, true,
                schedule.lastSampleCalendarTime)
            schedule.lastUpdateTime = schedule.lastSampleTime
        end
        schedule.inactiveSince, schedule.slow = nil, false
        runScheduledSimulation(vehicle, schedule, now - schedule.lastUpdateTime, false, calendarTime)
        schedule.lastUpdateTime = now
    else
        schedule.inactiveSince = schedule.inactiveSince or now
        local weather = getParkedWeather(now)
        if schedule.slow and (schedule.isUnderRoof ~= (spec.isUnderRoof == true) or schedule.weather ~= weather) then
            -- A roof/weather change splits old passive rates at the previous
            -- sample, just like an unhooked wake-up splits passive/active time.
            runScheduledSimulation(vehicle, schedule, schedule.lastSampleTime - schedule.lastUpdateTime, true,
                schedule.lastSampleCalendarTime)
            schedule.lastUpdateTime = schedule.lastSampleTime
        end
        schedule.isUnderRoof, schedule.weather = spec.isUnderRoof == true, weather
        local config = ADS_Config.MAIN
        local slowDelay = getInactiveUpdateDelay()
        local canSlow = slowDelay > config.UPDATE_DELAY
            and now - schedule.inactiveSince >= math.max(tonumber(config.INACTIVE_AFTER) or 30000, 0)
        if not schedule.slow or not canSlow then
            runScheduledSimulation(vehicle, schedule, now - schedule.lastUpdateTime, schedule.slow, calendarTime)
            schedule.lastUpdateTime = now
            if canSlow and not schedule.slow then
                -- Keep parked vehicles spread over the entire slow interval,
                -- rather than grouping the fleet into its former 250 ms phase.
                schedule.nextInactiveTime = now + math.random() * slowDelay
            end
            schedule.slow = canSlow
            schedule.slowDelay = slowDelay
        else
            if schedule.slowDelay ~= slowDelay then
                schedule.nextInactiveTime = schedule.lastUpdateTime + slowDelay
                schedule.slowDelay = slowDelay
            end
            if now >= schedule.nextInactiveTime then
                runScheduledSimulation(vehicle, schedule, now - schedule.lastUpdateTime, true, calendarTime)
                schedule.lastUpdateTime = now
                schedule.nextInactiveTime = now + slowDelay - (now - schedule.nextInactiveTime) % slowDelay
            end
        end
        schedule.isUnderRoof = spec.isUnderRoof == true
    end
    schedule.lastSampleTime = now
    schedule.lastSampleCalendarTime = calendarTime
end

-- Only the inactive mode is saved. Timing and phase are transient server state;
-- remote clients never infer an authoritative mode or receive scheduling fields.
function AdvancedDamageSystem.getSimulationUpdateMode(vehicle)
    local config = ADS_Config.MAIN
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or vehicle:getIsADSExcluded() then return "excluded", 0, 0 end
    if not vehicle.isServer then return "server", 0, 0 end
    local schedule = spec.adsUpdateSchedule
    if schedule == nil then
        if spec.adsUpdateInactiveOnLoad == true and ADS_VehicleState.getIsSimulationInactive(vehicle)
            and getInactiveUpdateDelay() > config.UPDATE_DELAY then
            return "inactive", getInactiveUpdateDelay(), 0
        end
        return "unregistered", 0, 0
    end
    if getInactiveUpdateDelay() <= config.UPDATE_DELAY then
        return "active", config.UPDATE_DELAY, 0
    end
    if schedule.slow then
        return "inactive", getInactiveUpdateDelay(), 0
    end
    if schedule.inactiveSince ~= nil then
        return "waiting", config.UPDATE_DELAY,
            math.max((config.INACTIVE_AFTER or 30000) - (getSimulationTime() - schedule.inactiveSince), 0)
    end
    return "active", config.UPDATE_DELAY, 0
end

function AdvancedDamageSystem:adsUpdate(dt, options)
    local spec = self.spec_AdvancedDamageSystem
    if self:getIsADSExcluded() then
        return
    end

    local inactive = options ~= nil and options.inactive == true
    if not inactive then ADS_VehicleState.updateOperatingTime(self, dt) end

    self:updateThermalSystems(dt, inactive)
    self:updateBatterySystems(dt, inactive, options and options.batteryMonths, options and options.batteryCalendarTime)
    if spec.glowPlugActive then ADS_GlowPlugs.update(self) end

    if spec.radiatorFanReversal ~= nil then
        ADS_Consumables.updateRadiatorFanReversal(self, dt, options)
    end
    if not inactive and (spec.radiatorFanAutoIntervalMinutes or 0) > 0 then
        ADS_Consumables.updateRadiatorFanAutoCycle(self, dt)
    end

    local ptoLoadData
    if inactive then
        -- Open grease points still dry out or lose grease in wet weather.
        self:updateLubricationPoints(dt, options)
        self:updateBreakdownSystems(dt)
    else
        if self:isUnderService() then
            self:processService(dt, options)
        else
            -- Share this step's load with the wear factors. The demand
            -- calculation walks the implement chain and must run only once.
            if spec.isPtoShaftActive and spec.consumables.ptoLubrication then
                ptoLoadData = ADS_VehicleState.getPtoLoadData(self)
            end
            self:updateConsumableSystems(dt, options, ptoLoadData and ptoLoadData.shaftLoad)
            self:updateBreakdownSystems(dt)
        end
    end

    self:updateFactors(dt, inactive, ptoLoadData)
    -- Establish the lease's own period before this step generates stress.
    if self.isServer then ADS_Leasing.refreshService(self) end
    local componentsUpdated = self:updateComponents(dt, options)

    if self.isServer then
        ADS_ParkedLeaks.updateServer(self)
        -- Claim assessments are recorded by the component simulation; no
        -- time-based maintenance debt or automatic warranty cancellation.
        ADS_Warranty.refresh(self)
        -- Hired-worker shift rules; an inactive step only closes the shift.
        ADS_AIWorker.updateShift(self, dt)
        ADS_VehicleState.markDirty(self)
        ADS_Thermal.markDirty(self)
        ADS_Electrical.markDirty(self)
        ADS_Consumables.markDirty(self)
        if not componentsUpdated then
            ADS_Components.markDirty(self)
            ADS_VehiclePerformance.markDirty(self)
        end
        ADS_Maintenance.markDirty(self)
        if spec.adsNextRepeatAt ~= nil then ADS_Utils.raiseDueRepeats(self, spec) end
    end
end
-- ==========================================================
--                      CONSOLE COMMANDS
-- ==========================================================

source(g_currentModDirectory .. "scripts/ADS_ConsoleCommands.lua")
