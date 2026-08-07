-- ==========================================================
--                  ADVANCED DAMAGE SYSTEM
-- ==========================================================

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

AdvancedDamageSystem = {
    STATUS = {
        READY = 'ads_spec_state_ready',
        INSPECTION = 'ads_spec_state_inspection',
        MAINTENANCE = 'ads_spec_state_maintenance',
        REPAIR = 'ads_spec_state_repair',
        OVERHAUL = 'ads_spec_state_overhaul',
        BROKEN = 'ads_spec_state_broken'
    },

    STATES = {
        EXCELLENT = 'ads_spec_state_excellent',
        GOOD = 'ads_spec_state_good',
        NORMAL = 'ads_spec_state_normal',
        BAD = 'ads_spec_state_bad',
        TERRIBLE = 'ads_spec_state_terrible',
        UNKNOWN = 'ads_spec_state_unknown',
        OPTIMAL = "ads_spec_state_optimal",
        RECOMMENDED = "ads_spec_state_recommended",
        REQUIRED = "ads_spec_state_required",
        OVERDUE = "ads_spec_state_overdue",
        LEGENDARY = "ads_spec_state_legendary",
        PREMIUM = "ads_spec_state_premium",
        STANDART = "ads_spec_state_standart",
        BUDGET = "ads_spec_state_budget",
        LOW = "ads_spec_state_low",
        AVERAGE = "ads_spec_state_average",
        HIGH = "ads_spec_state_high",
        WORKHORSE = "ads_spec_state_workhorse"
    },

    SYSTEMS = {
        ENGINE = "ads_spec_system_engine",
        TRANSMISSION = "ads_spec_system_transmission",
        HYDRAULICS = "ads_spec_system_hydraulics",
        COOLING = "ads_spec_system_cooling",
        ELECTRICAL = "ads_spec_system_electrical",
        CHASSIS = "ads_spec_system_chassis",
        WORKPROCESS = "ads_spec_system_workprocess",
        FUEL = "ads_spec_system_fuel",
        [1] = "ads_spec_system_engine",
        [2] = "ads_spec_system_transmission",
        [3] = "ads_spec_system_hydraulics",
        [4] = "ads_spec_system_cooling",
        [5] = "ads_spec_system_electrical",
        [6] = "ads_spec_system_chassis",
        [7] = "ads_spec_system_workprocess",
        [8] = "ads_spec_system_fuel"
    },

    WORKSHOP = {
        DEALER = "ads_spec_workshop_dealer",
        MOBILE = "ads_spec_workshop_mobile",
        OWN = "ads_spec_workshop_own",
        [1] = "ads_spec_workshop_dealer",
        [2] = "ads_spec_workshop_mobile",
        [3] = "ads_spec_workshop_own"
    },

    PART_TYPES = {
        OEM = "ads_spec_part_types_oem",
        USED = "ads_spec_part_types_used",
        AFTERMARKET = "ads_spec_part_types_aftermarket",
        PREMIUM = "ads_spec_part_types_premium",
        [1] = "ads_spec_part_types_oem",
        [2] = "ads_spec_part_types_used",
        [3] = "ads_spec_part_types_aftermarket",
        [4] = "ads_spec_part_types_premium"
    },

    INSPECTION_TYPES = {
        STANDARD = "ads_spec_inspection_standard",
        VISUAL = "ads_spec_inspection_visual",
        COMPLETE = "ads_spec_inspection_complete",
        [1] = "ads_spec_inspection_standard",
        [2] = "ads_spec_inspection_visual",
        [3] = "ads_spec_inspection_complete"
    },

    MAINTENANCE_TYPES = {
        STANDARD = "ads_spec_maintenance_standard",
        MINIMAL = "ads_spec_maintenance_minimal",
        EXTENDED = "ads_spec_maintenance_extended",
        PREVENTIVE = "ads_spec_maintenance_preventive",
        [1] = "ads_spec_maintenance_standard",
        [2] = "ads_spec_maintenance_minimal",
        [3] = "ads_spec_maintenance_extended",
        [4] = "ads_spec_maintenance_preventive"
    },

    REPAIR_TYPES = {
        LOW = "ads_spec_repair_type_fix",
        MEDIUM = "ads_spec_repair_type_replacement",
        HIGH = "ads_spec_repair_type_advanced",
        [1] = "ads_spec_repair_type_fix",
        [2] = "ads_spec_repair_type_replacement",
        [3] = "ads_spec_repair_type_advanced"
    },

    OVERHAUL_TYPES = {
        STANDARD = "ads_spec_overhaul_standard",
        PARTIAL = "ads_spec_overhaul_partial",
        FULL = "ads_spec_overhaul_full",
        [1] = "ads_spec_overhaul_standard",
        [2] = "ads_spec_overhaul_partial",
        [3] = "ads_spec_overhaul_full"
    },

    TRANSMISSION_TYPES = {
        MANUAL = "manual",
        MANUAL_POWERSHIFT = "manual_powershift",
        AUTOMATIC = "automatic",
        POWERSHIFT = "powershift",
        VARIABLE = "variable",
        CVT = "variable",
        UNKNOWN = "unknown",
        [1] = "manual",
        [2] = "manual_powershift",
        [3] = "automatic",
        [4] = "powershift",
        [5] = "variable",
        [6] = "unknown"
    }
}

AdvancedDamageSystem.DEFAULT_VEHICLE_MECHANICS = {
    requiresBlowOut = true,
    requiresLubrication = false,
    hydraulicsEnabled = true,
    workProcessEnabled = false,
    ptoSharpAngleWearEnabled = true,
    usesTruckMassModel = false,
    hasHarvestProcessingSystem = false,
    hasUnloadingAuger = false,
    brakeBreakdowns = false,
    wheelBearingBreakdowns = false,
    steeringLinkageBreakdowns = false,
    trackBreakdowns = false
}

local function createVehicleMechanics(overrides)
    local mechanics = {}
    for name, value in pairs(AdvancedDamageSystem.DEFAULT_VEHICLE_MECHANICS) do
        mechanics[name] = value
    end
    for name, value in pairs(overrides or {}) do
        mechanics[name] = value
    end
    return mechanics
end

AdvancedDamageSystem.VEHICLE_TYPE_MATRIX = {
    unknown = createVehicleMechanics(),
    tractor = createVehicleMechanics(),
    truck = createVehicleMechanics({
        requiresBlowOut = false,
        hydraulicsEnabled = false,
        usesTruckMassModel = true
    }),
    car = createVehicleMechanics({
        requiresBlowOut = false,
        hydraulicsEnabled = false
    }),
    carFillable = createVehicleMechanics({
        requiresBlowOut = false,
        hydraulicsEnabled = false
    }),
    motorbike = createVehicleMechanics({
        requiresBlowOut = false,
        hydraulicsEnabled = false
    }),
    combineDrivable = createVehicleMechanics({
        requiresLubrication = true,
        workProcessEnabled = true,
        ptoSharpAngleWearEnabled = false,
        hasHarvestProcessingSystem = true,
        hasUnloadingAuger = true
    }),
    combineCutter = createVehicleMechanics({
        requiresLubrication = true,
        workProcessEnabled = true,
        ptoSharpAngleWearEnabled = false,
        hasHarvestProcessingSystem = true,
        hasUnloadingAuger = true
    }),
    combineCutterFruitPreparer = createVehicleMechanics({
        requiresLubrication = true,
        workProcessEnabled = true,
        ptoSharpAngleWearEnabled = false,
        hasHarvestProcessingSystem = true
    }),
    cottonHarvester = createVehicleMechanics({
        requiresLubrication = true,
        workProcessEnabled = true,
        ptoSharpAngleWearEnabled = false,
        hasHarvestProcessingSystem = true
    }),
    riceHarvester = createVehicleMechanics({
        requiresLubrication = true,
        workProcessEnabled = true,
        ptoSharpAngleWearEnabled = false,
        hasHarvestProcessingSystem = true
    }),
    vineHarvester = createVehicleMechanics({
        requiresLubrication = true,
        workProcessEnabled = true,
        ptoSharpAngleWearEnabled = false,
        hasHarvestProcessingSystem = true
    }),
    balerDrivable = createVehicleMechanics({
        ptoSharpAngleWearEnabled = false
    }),
    selfPropelledMower = createVehicleMechanics({
        ptoSharpAngleWearEnabled = false
    }),
    woodHarvester = createVehicleMechanics({
        ptoSharpAngleWearEnabled = false
    }),
    ricePlanter = createVehicleMechanics({
        ptoSharpAngleWearEnabled = false
    })
}

AdvancedDamageSystem.TRACTOR_TYPE_OVERRIDES_BY_STORE_CATEGORY = {
    TRUCKS = "truck"
}

AdvancedDamageSystem.modDirectory = g_currentModDirectory

local DEFAULT_EXCLUDED_VEHICLE_NAMES = {
    ["Lizard Old Bike"] = true,
    ["Lizard Mountain Bike"] = true,
    ["Lizard Motorized Bike"] = true
}

local ELECTRIC_DISABLED_SYSTEMS = {
    [AdvancedDamageSystem.SYSTEMS.ENGINE] = true,
    [AdvancedDamageSystem.SYSTEMS.TRANSMISSION] = true,
    [AdvancedDamageSystem.SYSTEMS.COOLING] = true,
    [AdvancedDamageSystem.SYSTEMS.FUEL] = true
}

local SOUND_SAMPLE_NAMES = {
    "starter",
    "starterCranking",
    "starterCrankingEnd",
    "alarm",
    "warning",
    "transmissionShiftFailed1",
    "transmissionShiftFailed2",
    "transmissionShiftFailed3",
    "brakes1",
    "brakes2",
    "brakes3",
    "turboWhistle",
    "fanNoice",
    "wheelHubBearingNoise",
    "vibrationNoice",
    "wheelSeizureGrind",
    "gearDisengage1",
    "engineKnocking",
    "valveTrainNoise",
    "inspection"
}

-- ==========================================================
--                     SHARED HELPERS
-- ==========================================================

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

function AdvancedDamageSystem.getStoreCategoryName(vehicle)
    if vehicle == nil or vehicle.configFileName == nil
        or g_storeManager == nil or g_storeManager.getItemByXMLFilename == nil then
        return nil
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        return nil
    end

    local categoryName = storeItem.categoryName
    if categoryName == nil and storeItem.categoryNames ~= nil then
        categoryName = storeItem.categoryNames[1]
    end

    if categoryName == nil or tostring(categoryName) == "" then
        return nil
    end

    return tostring(categoryName)
end

function AdvancedDamageSystem.resolveBaseVehicleType(vehicle)
    local vanillaVehicleType = vehicle ~= nil and vehicle.type ~= nil and vehicle.type.name or nil
    vanillaVehicleType = tostring(vanillaVehicleType or "unknown")
    local storeCategoryName = AdvancedDamageSystem.getStoreCategoryName(vehicle)
    local adsVehicleType = vanillaVehicleType

    if vanillaVehicleType == "tractor" and storeCategoryName ~= nil then
        adsVehicleType = AdvancedDamageSystem.TRACTOR_TYPE_OVERRIDES_BY_STORE_CATEGORY[
            string.upper(storeCategoryName)
        ] or vanillaVehicleType
    end

    return adsVehicleType, vanillaVehicleType, storeCategoryName
end

function AdvancedDamageSystem.getVehicleTypeMechanics(adsVehicleType)
    adsVehicleType = tostring(adsVehicleType or "unknown")
    local mechanics = AdvancedDamageSystem.VEHICLE_TYPE_MATRIX[adsVehicleType]
    if mechanics == nil then
        mechanics = createVehicleMechanics()
        AdvancedDamageSystem.VEHICLE_TYPE_MATRIX[adsVehicleType] = mechanics
    end

    return mechanics
end

function AdvancedDamageSystem.getVehicleProfile(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.adsVehicleProfile or nil
end

function AdvancedDamageSystem.getHasCrawlerTracks(vehicle)
    local crawlersSpec = vehicle ~= nil and vehicle.spec_crawlers or nil
    local crawlers = crawlersSpec ~= nil and crawlersSpec.crawlers or nil
    return type(crawlers) == "table" and next(crawlers) ~= nil
end

function AdvancedDamageSystem.getHasWheels(vehicle)
    local wheelsSpec = vehicle ~= nil and vehicle.spec_wheels or nil
    local wheels = wheelsSpec ~= nil and wheelsSpec.wheels or nil
    return type(wheels) == "table" and next(wheels) ~= nil
end

function AdvancedDamageSystem.getIsElectricPowertrain(vehicle)
    local motorizedSpec = vehicle ~= nil and vehicle.spec_motorized or nil
    for _, consumer in pairs(motorizedSpec ~= nil and motorizedSpec.consumers or {}) do
        if consumer.fillType == FillType.ELECTRICCHARGE then
            return true
        end
    end
    return false
end

function AdvancedDamageSystem.getVehicleTrait(vehicle, traitName)
    local profile = AdvancedDamageSystem.getVehicleProfile(vehicle)
    if profile ~= nil and profile.traits ~= nil then
        return profile.traits[traitName] == true
    end

    if traitName == "hasCrawlerTracks" then
        return AdvancedDamageSystem.getHasCrawlerTracks(vehicle)
    elseif traitName == "hasWheels" then
        return AdvancedDamageSystem.getHasWheels(vehicle)
    elseif traitName == "isElectric" then
        return AdvancedDamageSystem.getIsElectricPowertrain(vehicle)
    end

    return false
end

function AdvancedDamageSystem.getVehicleMechanic(vehicle, mechanicName)
    local profile = AdvancedDamageSystem.getVehicleProfile(vehicle)
    if profile ~= nil and profile.mechanics ~= nil then
        return profile.mechanics[mechanicName] == true
    end

    local adsVehicleType = AdvancedDamageSystem.resolveBaseVehicleType(vehicle)
    if mechanicName == "brakeBreakdowns"
        or mechanicName == "wheelBearingBreakdowns"
        or mechanicName == "steeringLinkageBreakdowns" then
        return AdvancedDamageSystem.getHasWheels(vehicle)
            and not AdvancedDamageSystem.getHasCrawlerTracks(vehicle)
    elseif mechanicName == "trackBreakdowns" then
        return AdvancedDamageSystem.getHasCrawlerTracks(vehicle)
    end

    return AdvancedDamageSystem.getVehicleTypeMechanics(adsVehicleType)[mechanicName] == true
end

-- Compatibility aliases for integrations written against the first matrix API.
function AdvancedDamageSystem.getVehicleTypeOptions(vehicleOrType)
    if type(vehicleOrType) == "table" then
        local profile = AdvancedDamageSystem.getVehicleProfile(vehicleOrType)
        if profile ~= nil then
            return profile.mechanics
        end
        vehicleOrType = vehicleOrType.type ~= nil and vehicleOrType.type.name or "unknown"
    end
    return AdvancedDamageSystem.getVehicleTypeMechanics(vehicleOrType)
end

function AdvancedDamageSystem.getVehicleTypeOption(vehicleOrType, optionName)
    if type(vehicleOrType) == "table" then
        return AdvancedDamageSystem.getVehicleMechanic(vehicleOrType, optionName)
    end
    return AdvancedDamageSystem.getVehicleTypeMechanics(vehicleOrType)[optionName] == true
end

function AdvancedDamageSystem.resolveVehicleProfile(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return nil
    end

    local adsVehicleType, vanillaVehicleType, storeCategoryName =
        AdvancedDamageSystem.resolveBaseVehicleType(vehicle)

    local traits = {
        hasCrawlerTracks = AdvancedDamageSystem.getHasCrawlerTracks(vehicle),
        hasWheels = AdvancedDamageSystem.getHasWheels(vehicle),
        isElectric = AdvancedDamageSystem.getIsElectricPowertrain(vehicle)
    }
    local mechanics = createVehicleMechanics(
        AdvancedDamageSystem.getVehicleTypeMechanics(adsVehicleType)
    )

    mechanics.brakeBreakdowns = traits.hasWheels and not traits.hasCrawlerTracks
    mechanics.wheelBearingBreakdowns = traits.hasWheels and not traits.hasCrawlerTracks
    mechanics.steeringLinkageBreakdowns = traits.hasWheels and not traits.hasCrawlerTracks
    mechanics.trackBreakdowns = traits.hasCrawlerTracks

    spec.adsVehicleProfile = {
        type = adsVehicleType,
        vanillaType = vanillaVehicleType,
        storeCategory = storeCategoryName,
        traits = traits,
        mechanics = mechanics
    }

    spec.adsVanillaVehicleType = vanillaVehicleType
    spec.adsStoreCategoryName = storeCategoryName
    spec.adsVehicleType = adsVehicleType

    spec.isTruck = mechanics.usesTruckMassModel == true
    spec.isElectricVehicle = traits.isElectric == true
    spec.isVehicleNeedBlowOut = mechanics.requiresBlowOut == true
    spec.isVehicleNeedLubricate = mechanics.requiresLubrication == true
    spec.isExcludedFromPTOSharpAngleFactor = mechanics.ptoSharpAngleWearEnabled ~= true

    return spec.adsVehicleProfile
end

function AdvancedDamageSystem.resolveVehicleType(vehicle)
    local profile = AdvancedDamageSystem.resolveVehicleProfile(vehicle)
    return profile ~= nil and profile.type or "unknown"
end

-- ==========================================================
--                      MODULE LOADING
-- ==========================================================

source(g_currentModDirectory .. "scripts/core/ADS_Thermal.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Electrical.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Breakdowns.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Consumables.lua")
source(g_currentModDirectory .. "scripts/core/ADS_AIWorker.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Maintenance.lua")
source(g_currentModDirectory .. "scripts/core/ADS_Wear.lua")
source(g_currentModDirectory .. "scripts/core/ADS_VehicleState.lua")
source(g_currentModDirectory .. "scripts/ADS_UsedVehicles.lua")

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

local function hasCVTTransmission(vehicle)
    if vehicle == nil or vehicle.getMotor == nil then
        return false
    end

    local motor = vehicle:getMotor()
    return motor ~= nil and motor.minForwardGearRatio ~= nil
end


local function getIsElectricVehicle(vehicle)
    return AdvancedDamageSystem.getVehicleTrait(vehicle, "isElectric")
end

local function getIsVehicleExcludedByDefault(vehicle)
    return getIsElectricVehicle(vehicle)
        or DEFAULT_EXCLUDED_VEHICLE_NAMES[vehicle:getFullName()] == true
end

-- ==========================================================
--                    VEHICLE EXCLUSION
-- ==========================================================

function AdvancedDamageSystem:getIsADSExcluded()
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return true
    end

    if spec.isExcludedByPlayer == true then
        return true
    end

    if ADS_UsedVehicles.getUEYItem(self) ~= nil then
        return false
    end

    return spec.isExcludedByDefault == true
end

function AdvancedDamageSystem.raiseAllADSDirtyFlags(vehicle)
    if vehicle == nil or not vehicle.isServer then
        return false
    end

    local syncModules = {
        ADS_VehicleState,
        ADS_Thermal,
        ADS_Electrical,
        ADS_Consumables,
        ADS_Wear,
        ADS_Breakdowns,
        ADS_Maintenance
    }

    local raised = false
    for _, syncModule in ipairs(syncModules) do
        raised = syncModule.raiseDirty(vehicle) or raised
    end
    return raised
end

function AdvancedDamageSystem:setADSPlayerExcluded(isExcluded, noEventSend)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return false, "unsupported"
    end

    if spec.isExcludedByDefault and ADS_UsedVehicles.getUEYItem(self) == nil then
        return false, "default"
    end

    local requestedValue = isExcluded == true
    if spec.isExcludedByPlayer == requestedValue then
        return false, "unchanged"
    end

    spec.isExcludedByPlayer = requestedValue

    if self:getIsADSExcluded() then
        ADS_Breakdowns.clearNotifications(self)
    end

    self:recalculateAndApplyEffects()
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
    ADS_Breakdowns.installCompatibilityAliases()
    ADS_Thermal.installCompatibilityAliases()
    ADS_Consumables.installCompatibilityAliases()
    ADS_AIWorker.installCompatibilityAliases()
    ADS_Maintenance.installCompatibilityAliases()
    ADS_VehicleState.installCompatibilityAliases()
    ADS_Wear.installCompatibilityAliases()
    ADS_UsedVehicles.installCompatibilityAliases()
    local schema = Vehicle.xmlSchema
    local schemaSavegame = Vehicle.xmlSchemaSavegame

    schema:setXMLSpecializationType("AdvancedDamageSystem")

    local baseKey = "vehicles.vehicle(?).AdvancedDamageSystem"
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#isExcludedByPlayer", "Player-controlled ADS exclusion flag")
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#isExcludedByUser", "Legacy player-controlled ADS exclusion flag")
    ADS_UsedVehicles.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Wear.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#acceleratorPedalLimit", "Driver accelerator pedal limit")
    ADS_Breakdowns.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#realOperatingTime", "Real Operating Time")
    ADS_Electrical.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Consumables.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Thermal.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Maintenance.registerSavegameSchema(schemaSavegame, baseKey)

    schema:setXMLSpecializationType()
end

function AdvancedDamageSystem.registerEventListeners(vehicleType)
    log_dbg("registerEventListeners called for vehicleType:", vehicleType.name)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onPostLoad", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onLeaveVehicle", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteUpdateStream", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onReadUpdateStream", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "saveToXMLFile", AdvancedDamageSystem)
    SpecializationUtil.registerEventListener(vehicleType, "onRegisterActionEvents", AdvancedDamageSystem)
end

function AdvancedDamageSystem.registerOverwrittenFunctions(vehicleType)
    ADS_Breakdowns.registerOverwrittenFunctions(vehicleType)
    ADS_Wear.registerOverwrittenFunctions(vehicleType)
    ADS_Thermal.registerOverwrittenFunctions(vehicleType)
end

function AdvancedDamageSystem.registerFunctions(vehicleType)
    log_dbg("registerFunctions called for vehicleType:", vehicleType.name)
    SpecializationUtil.registerFunction(vehicleType, "adsUpdate", AdvancedDamageSystem.adsUpdate)
    SpecializationUtil.registerFunction(vehicleType, "setADSPlayerExcluded", AdvancedDamageSystem.setADSPlayerExcluded)
    SpecializationUtil.registerFunction(vehicleType, "getIsADSExcluded", AdvancedDamageSystem.getIsADSExcluded)

    ADS_Breakdowns.registerFunctions(vehicleType)
    ADS_Wear.registerFunctions(vehicleType)
    ADS_VehicleState.registerFunctions(vehicleType)
    ADS_Thermal.registerFunctions(vehicleType)
    ADS_Electrical.registerFunctions(vehicleType)
    ADS_Consumables.registerFunctions(vehicleType)
    ADS_AIWorker.registerFunctions(vehicleType)
    ADS_Maintenance.registerFunctions(vehicleType)
end

-- ==========================================================
--                         NETWORK STREAMS
-- ==========================================================

function AdvancedDamageSystem:onWriteStream(streamId, connection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    streamWriteBool(streamId, spec.isExcludedByPlayer == true)
    if self:getIsADSExcluded() then
        return
    end

    ADS_VehicleState.writeStream(self, streamId)
    ADS_Thermal.writeStream(self, streamId)
    ADS_Electrical.writeStream(self, streamId)
    ADS_Consumables.writeStream(self, streamId)
    ADS_Wear.writeStream(self, streamId)
    ADS_Breakdowns.writeStream(self, streamId)
    ADS_Maintenance.writeStream(self, streamId)
    ADS_Maintenance.writeLogStream(self, streamId)

    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.acceleratorPedalLimit, 1.0, 0.0, 1.0))
end

function AdvancedDamageSystem:onReadStream(streamId, connection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    spec.isExcludedByPlayer = streamReadBool(streamId)
    if self:getIsADSExcluded() then
        return
    end
    ADS_VehicleState.readStream(self, streamId)
    ADS_Thermal.readStream(self, streamId, true)
    ADS_Electrical.readStream(self, streamId)
    ADS_Consumables.readStream(self, streamId)
    ADS_Wear.readStream(self, streamId)
    ADS_Breakdowns.readStream(self, streamId)
    ADS_Maintenance.readStream(self, streamId)
    ADS_Maintenance.readLogStream(self, streamId)

    spec.acceleratorPedalLimit = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)

    self:recalculateAndApplyEffects()
    self:recalculateAndApplyIndicators()
end

function AdvancedDamageSystem:onWriteUpdateStream(streamId, connection, dirtyMask)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or self:getIsADSExcluded() then
        return
    end

    if not connection:getIsServer() then
        ADS_VehicleState.writeUpdateStream(self, streamId, dirtyMask)
        ADS_Thermal.writeUpdateStream(self, streamId, dirtyMask)
        ADS_Electrical.writeUpdateStream(self, streamId, dirtyMask)
        ADS_Consumables.writeUpdateStream(self, streamId, dirtyMask)
        ADS_Wear.writeUpdateStream(self, streamId, dirtyMask)
        ADS_Breakdowns.writeUpdateStream(self, streamId, dirtyMask)
        ADS_Maintenance.writeUpdateStream(self, streamId, dirtyMask)
    end
end

function AdvancedDamageSystem:onReadUpdateStream(streamId, timestamp, connection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or self:getIsADSExcluded() then
        return
    end
    if connection:getIsServer() then
        ADS_VehicleState.readUpdateStream(self, streamId)
        ADS_Thermal.readUpdateStream(self, streamId)
        ADS_Electrical.readUpdateStream(self, streamId)
        ADS_Consumables.readUpdateStream(self, streamId)
        ADS_Wear.readUpdateStream(self, streamId)
        ADS_Breakdowns.readUpdateStream(self, streamId)
        ADS_Maintenance.readUpdateStream(self, streamId)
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
    spec.adsDirtyFlag_wear = vehicle:getNextDirtyFlag()
    spec.adsDirtyFlag_breakdowns = vehicle:getNextDirtyFlag()
    spec.adsDirtyFlag_maintenance = vehicle:getNextDirtyFlag()
end

local function loadSoundSamples(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local xmlSoundFile = loadXMLFile("ads_sounds", AdvancedDamageSystem.modDirectory .. "sounds/ads_sounds.xml")
    spec.samples = spec.samples or {}

    if xmlSoundFile == nil then
        log_dbg("ERROR: AdvancedDamageSystem - Could not load ads_sounds.xml")
        return
    end

    local soundManager = g_soundManager
    local modDirectory = AdvancedDamageSystem.modDirectory
    local rootNode = vehicle.rootNode
    local i3dMappings = vehicle.i3dMappings

    for _, sampleName in ipairs(SOUND_SAMPLE_NAMES) do
        spec.samples[sampleName] = soundManager:loadSampleFromXML(
            xmlSoundFile,
            "sounds",
            sampleName,
            modDirectory,
            rootNode,
            1,
            AudioGroup.VEHICLE,
            i3dMappings,
            vehicle
        )
    end

    delete(xmlSoundFile)
end

local function configureSystemAvailability(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem

    for _, systemData in pairs(spec.systems) do
        if ELECTRIC_DISABLED_SYSTEMS[systemData.name] then
            if AdvancedDamageSystem.getVehicleTrait(vehicle, "isElectric") then
                systemData.enabled = false
            end
        elseif systemData.name == AdvancedDamageSystem.SYSTEMS.HYDRAULICS then
            systemData.enabled = AdvancedDamageSystem.getVehicleMechanic(vehicle, "hydraulicsEnabled")
        elseif systemData.name == AdvancedDamageSystem.SYSTEMS.WORKPROCESS then
            systemData.enabled = AdvancedDamageSystem.getVehicleMechanic(vehicle, "workProcessEnabled")
        elseif systemData.name ~= AdvancedDamageSystem.SYSTEMS.ELECTRICAL
            and systemData.name ~= AdvancedDamageSystem.SYSTEMS.CHASSIS then
            systemData.enabled = true
        end
    end
end

-- ==========================================================
--                         SAVEGAME
-- ==========================================================

function AdvancedDamageSystem:saveToXMLFile(xmlFile, key, usedModNames)
    log_dbg("saveToXMLFile called for vehicle:", self:getFullName(), "with key:", key)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and (not spec.isExcludedByDefault or spec.UEYItem == true) then
        xmlFile:setValue(key .. "#isExcludedByPlayer", spec.isExcludedByPlayer == true)
        ADS_UsedVehicles.saveState(self, xmlFile, key)
        local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0
        local realOperatingTime = spec.realOperatingTime
        if (realOperatingTime == nil or realOperatingTime <= 0) and currentOperatingTime > 0 then
            realOperatingTime = currentOperatingTime
            spec.realOperatingTime = realOperatingTime
        end
        xmlFile:setValue(
            key .. "#acceleratorPedalLimit",
            AdvancedDamageSystem.sanitizeNumber(spec.acceleratorPedalLimit, 1.0, 0.0, 1.0)
        )
        xmlFile:setValue(key .. "#realOperatingTime", realOperatingTime or currentOperatingTime)
        if xmlFile.handle ~= nil then
            setXMLFloat(xmlFile.handle, key .. "#realOperatingTime", tonumber(realOperatingTime or currentOperatingTime) or 0)
        end
        ADS_Breakdowns.saveState(self, xmlFile, key)
        ADS_Thermal.saveState(self, xmlFile, key)
        ADS_Electrical.saveState(self, xmlFile, key)
        ADS_Consumables.saveState(self, xmlFile, key)
        ADS_Wear.saveState(self, xmlFile, key)
        ADS_Maintenance.saveState(self, xmlFile, key)

        ADS_Maintenance.saveLog(self, xmlFile, key)

        log_dbg("Saved service:", spec.serviceLevel, "condition:", spec.conditionLevel)
    end
end

-- ==========================================================
--                    VEHICLE LIFECYCLE
-- ==========================================================

function AdvancedDamageSystem:onLoad(savegame)
    log_dbg("onLoad called for vehicle:", self:getFullName())
    local spec = self.spec_AdvancedDamageSystem

    spec.adsVehicleType = "unknown"
    spec.adsVanillaVehicleType = "unknown"
    spec.adsStoreCategoryName = nil
    spec.adsVehicleProfile = nil
    spec.isExcludedByDefault = false
    spec.isExcludedByPlayer = false
    spec.isElectricVehicle = false

    spec.acceleratorPedalLimit = 1.0
    ADS_UsedVehicles.initializeState(self)

    local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0
    local existingRealOperatingTime = tonumber(spec.realOperatingTime) or 0
    spec.realOperatingTime = math.max(existingRealOperatingTime, currentOperatingTime)

    ADS_Wear.initializeState(self)
    ADS_Breakdowns.initializeState(self)

    spec.lastBlinkingWarningMessage = ""
    spec.blinkingWarningTimer = 0
    spec.startButtonActionEvents = {}
    spec.startButtonDown = false
    spec.startButtonHeld = false
    spec.startButtonUp = false
    spec.throttleControlActionEvents = {}
    spec.fullThrottleOverridePressed = false
    spec.throttleAdjustmentPressed = false
    spec.throttleAdjustmentModeActive = false

    ADS_VehicleState.initializeState(self)
    ADS_AIWorker.initializeState(self)
    ADS_Thermal.initializeState(self)
    ADS_Electrical.initializeState(self)
    ADS_Consumables.initializeState(self)

    spec.isExcludedFromPTOSharpAngleFactor = false
    spec.wheelSlipTutorialTimer = 0
    spec.luggingTutorialTimer = 0

    spec.onUpdateTimer = ADS_Config.SPECIALIZATION.UPDATE_DELAY
    spec.metaUpdateTimer = math.random() * ADS_Config.MAIN.META_UPDATE_DELAY
    ADS_Maintenance.initializeState(self)

    initializeDirtyFlags(self)
end

function AdvancedDamageSystem:onPostLoad(savegame)
    log_dbg("onPostLoad called for vehicle:", self:getFullName())
    local spec = self.spec_AdvancedDamageSystem
    local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0
    local restoreBatteryChargeFromSoc = false

    AdvancedDamageSystem.resolveVehicleProfile(self)

    spec.isExcludedByDefault = getIsVehicleExcludedByDefault(self)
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
    if spec.isExcludedByDefault and not spec.UEYItem and ADS_UsedVehicles.getUEYItem(self) == nil then
        return
    end

    if spec ~= nil and savegame ~= nil then
        local key = savegame.key .. ".AdvancedDamageSystem"

        log_dbg("Attempting to load from key:", key)

        ADS_Wear.loadState(self, savegame.xmlFile, key)
        spec.acceleratorPedalLimit = AdvancedDamageSystem.sanitizeNumber(
            savegame.xmlFile:getValue(key .. "#acceleratorPedalLimit", 1.0),
            1.0,
            0.0,
            1.0
        )
        local loadedRealOperatingTime = nil
        if savegame.xmlFile:hasProperty(key .. "#realOperatingTime") then
            loadedRealOperatingTime = savegame.xmlFile:getValue(key .. "#realOperatingTime")
        end
        if loadedRealOperatingTime == nil and savegame.xmlFile.handle ~= nil then
            loadedRealOperatingTime = getXMLFloat(savegame.xmlFile.handle, key .. "#realOperatingTime")
        end
        if loadedRealOperatingTime ~= nil then
            spec.realOperatingTime = AdvancedDamageSystem.sanitizeNumber(loadedRealOperatingTime, currentOperatingTime, 0)
        else
            spec.realOperatingTime = currentOperatingTime
        end

        ADS_Breakdowns.loadState(self, savegame.xmlFile, key)

        ADS_Thermal.loadState(self, savegame.xmlFile, key)
        restoreBatteryChargeFromSoc = ADS_Electrical.loadState(self, savegame.xmlFile, key)
        ADS_Consumables.loadState(self, savegame.xmlFile, key)
        ADS_Maintenance.loadState(self, savegame.xmlFile, key)
        ADS_Wear.loadSystemState(self, savegame.xmlFile, key)

        ADS_Maintenance.loadLog(self, savegame.xmlFile, key)

        ADS_Maintenance.normalizeState(self)
        ADS_AIWorker.ensureState(self)
        self:updateConditionLevel()
    else
        spec.realOperatingTime = currentOperatingTime
    end

    if (spec.realOperatingTime == nil or spec.realOperatingTime <= 0) and currentOperatingTime > 0 then
        spec.realOperatingTime = currentOperatingTime
    end

    spec.isUnderRoof = self:isUnderRoof()

    loadSoundSamples(self)

    ADS_Thermal.finalizeLoadedState(self)

    spec.isElectricVehicle = AdvancedDamageSystem.getVehicleTrait(self, "isElectric")

    configureSystemAvailability(self)
    ADS_Consumables.finalizeLoadedState(self)
    ADS_VehicleState.finalizeLoadedState(self)

    spec._prevConditionLevel = self:getConditionLevel()

    ADS_VehicleState.initializeSyncState(self)
    ADS_Thermal.initializeSyncState(self)
    ADS_Electrical.initializeSyncState(self)
    ADS_Consumables.initializeSyncState(self)
    ADS_Wear.initializeSyncState(self)
    ADS_Breakdowns.initializeSyncState(self)
    ADS_Maintenance.initializeSyncState(self)

    self:recalculateAndApplyEffects()

    if ADS_Electrical.finalizeLoadedState(self, restoreBatteryChargeFromSoc) then
        log_dbg(" -> Restored inconsistent battery charge from saved SOC.")
    end
end

function AdvancedDamageSystem:onDelete()
    log_dbg("onDelete called for vehicle:", self:getFullName(), "ID:", self.uniqueId)
    local spec = self.spec_AdvancedDamageSystem

    if spec and spec.samples then
        g_soundManager:deleteSamples(spec.samples)
        log_dbg(" -> Sound samples deleted.")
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

function AdvancedDamageSystem:onLeaveVehicle(wasEntered)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    spec.lastBlinkingWarningMessage = ""
    spec.blinkingWarningTimer = 0

    local hadStartInput = spec.startButtonDown or spec.startButtonHeld or spec.startButtonUp
    spec.startButtonDown = false
    spec.startButtonHeld = false
    spec.startButtonUp = false

    if hadStartInput then
        ADS_StartButtonEvent.send(self, false, false, false)
    end

    local hadFullThrottleInput = spec.fullThrottleOverridePressed == true
    spec.fullThrottleOverridePressed = false

    if hadFullThrottleInput then
        ADS_FullThrottleEvent.send(self, false)
    end

    spec.throttleAdjustmentPressed = false
    spec.throttleAdjustmentModeActive = false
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
    if not self.isClient then
        return
    end

    local spec = self.spec_AdvancedDamageSystem
    local motorizedSpec = self.spec_motorized
    if spec == nil or motorizedSpec == nil then
        return
    end

    self:clearActionEventsTable(spec.startButtonActionEvents)
    self:clearActionEventsTable(spec.throttleControlActionEvents)

    if not isActiveForInputIgnoreSelection then
        if spec.fullThrottleOverridePressed then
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
            g_inputBinding:setActionEventTextVisibility(actionEventId, false)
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
            ADS_Breakdowns.onStartButtonAction,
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
    if spec == nil then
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

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem ~= nil
        and storeItem.specs ~= nil
        and tonumber(storeItem.specs.year) ~= nil then
        spec.year = tonumber(storeItem.specs.year)
    end

    spec.reliability, spec.maintainability = AdvancedDamageSystem.getBrandReliability(vehicle)

    if vehicle.isServer then
        local redTapeScheme = nil
        if VehiclePropertyState.MISSION ~= nil
            and propertyState == VehiclePropertyState.MISSION then
            redTapeScheme = ADS_UsedVehicles.getRedTapeScheme(vehicle)
        end

        local wasRedTapeInitialized = false
        if redTapeScheme ~= nil and not spec.redTapeInitialized then
            wasRedTapeInitialized = ADS_UsedVehicles.initializeRedTapeVehicle(vehicle, redTapeScheme, true)
        end

        local ueyItem = ADS_UsedVehicles.getUEYItem(vehicle)
        local wasUEYInitialized = false
        if ueyItem ~= nil and not spec.UEYItem then
            wasUEYInitialized = ADS_UsedVehicles.initializeUEYItem(vehicle, ueyItem)
        end

        if not wasUEYInitialized
            and not wasRedTapeInitialized
            and redTapeScheme == nil
            and not spec._hasLoadedADSState
            and vehicle:getFormattedOperatingTime() > 0.01
            and spec.conditionLevel == spec.baseConditionLevel then
            ADS_Wear.initializeVehicleConditionFromVanillaPrice(vehicle, true)
        end

        ADS_Maintenance.ensureBaselineLogEntry(vehicle)
    end

    local factorStats = ADS_Wear.ensureFactorStats(spec, vehicle)
    local currentOperatingHours = ADS_Wear.getVehicleOperatingHours(vehicle)
    for _, systemStats in pairs(factorStats) do
        if type(systemStats) == "table" then
            local operatingHours = tonumber(systemStats.operatingHours)
            if operatingHours == nil or operatingHours < 0 then
                systemStats.operatingHours = currentOperatingHours
            end
        end
    end
end

-- ==========================================================
--                      UPDATE HELPERS
-- ==========================================================

local function syncBlinkingWarning(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isClient then
        return
    end

    if ADS_Config.SPECIALIZATION ~= nil and ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES == false then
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
    local isActiveForInput = vehicle:getIsActiveForInput(true)
    local isAiActive = vehicle:getIsAIActive()
    local isUnderService = vehicle:isUnderService()
    local isMotorStarted = vehicle:getIsMotorStarted()

    if isMotorStarted and isActiveForInput and not isAiActive and not spec.isElectricVehicle then
        local spec_motorized = vehicle.spec_motorized
        local motor = spec_motorized ~= nil and spec_motorized.motor or nil
        if motor ~= nil then
            local lastRpm = tonumber(motor:getLastModulatedMotorRpm()) or 0
            local maxRpm = math.max(tonumber(motor.maxRpm) or 0, 0.0001)
            local rpmLoad = lastRpm / maxRpm
            local motorLoad = 0

            if vehicle.getMotorLoad ~= nil then
                motorLoad = tonumber(vehicle:getMotorLoad()) or 0
            elseif vehicle.getMotorLoadPercentage ~= nil then
                motorLoad = tonumber(vehicle:getMotorLoadPercentage()) or 0
            end

            if spec.engineTemperature > -90 then
                if spec.engineTemperature <= ADS_Config.WEAR.ENGINE_FACTOR_DATA.COLD_MOTOR_TEMP_THRESHOLD and rpmLoad > 0.75 then
                    candidateMessage = 'ads_spec_cold_engine_message'
                elseif spec.engineTemperature >= ADS_Config.WEAR.ENGINE_FACTOR_DATA.OVERHEAT_MOTOR_THRESHOLD + 5 and motorLoad > 0.3 then
                    candidateMessage = 'ads_spec_overheat_engine_message'
                end
            end

            if candidateMessage == nil and hasCVTTransmission(vehicle) then
                local transmissionTemperature = AdvancedDamageSystem.sanitizeNumber(spec.transmissionTemperature, 20, -80, 180)
                if transmissionTemperature >= ADS_Config.WEAR.TRANSMISSION_FACTOR_DATA.OVERHEAT_TRANSMISSION_THRESHOLD + 5 and rpmLoad > 0.75 then
                    candidateMessage = 'ads_spec_overheat_transmission_message'
                end
            end
        end
    end

    if spec.activeEffects ~= nil and next(spec.activeEffects) ~= nil then
        for _, effectData in pairs(spec.activeEffects) do
            if effectData ~= nil and effectData.extraData ~= nil and effectData.extraData.message ~= nil then
                if candidateMessage == nil and isActiveForInput and not isUnderService then
                    candidateMessage = effectData.extraData.message
                end
            end
        end
    end

    if candidateMessage ~= nil
            and isActiveForInput
            and not isAiActive
            and not isUnderService
            and (spec.blinkingWarningTimer == 0 or spec.lastBlinkingWarningMessage ~= candidateMessage) then
        g_currentMission:showBlinkingWarning(g_i18n:getText(candidateMessage), 3600)
        spec.lastBlinkingWarningMessage = candidateMessage
        spec.blinkingWarningTimer = repeatDelayMs
    end
end

local function syncFuelConsumption(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if vehicle.isServer and vehicle.spec_motorized ~= nil then
        if vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() then
            spec._fuelUsageRaw = AdvancedDamageSystem.sanitizeNumber(vehicle.spec_motorized.lastFuelUsage, 0, 0, 10000)
        else
            spec._fuelUsageRaw = 0
        end
    end
    if vehicle.isClient and not vehicle.isServer and vehicle.spec_motorized ~= nil then
        vehicle.spec_motorized.lastFuelUsage = AdvancedDamageSystem.sanitizeNumber(spec._fuelUsageRaw, 0, 0, 10000)
    end
    if vehicle.isClient and vehicle.spec_motorized ~= nil then
        spec.fuelUsage = AdvancedDamageSystem.sanitizeNumber(vehicle.spec_motorized.lastFuelUsageDisplay, 0, 0, 10000)
    end
end

local function syncTutorialMessages(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isClient or not ADS_Config.TUTORIAL.MODE then
        return
    end
    local messageData = ADS_Config.TUTORIAL.MESSAGES or {}
    if spec.activeEffects ~= nil and spec.activeEffects.ENGINE_HARD_START_MODIFIER ~= nil then
        if vehicle:getIsMotorStarted() and not messageData.HARD_START then
            messageData.HARD_START = true
        end
    end

end

local function getSmoothedMotorLoad(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if vehicle:getIsMotorStarted() then
        local rawLoad
        if vehicle.isServer then
            rawLoad = math.max(vehicle:getMotorLoadPercentage() or 0, 0)
        else
            rawLoad = math.max(spec._netMotorLoad or 0, 0)
        end
        local loadTau = 300
        local loadAlpha = math.min(dt / (loadTau + dt), 1)
        spec._smoothedMotorLoad = (spec._smoothedMotorLoad or 0) + loadAlpha * (rawLoad - (spec._smoothedMotorLoad or 0))
    else
        spec._smoothedMotorLoad = 0
    end
end

-- ==========================================================
--                          UPDATE
-- ==========================================================

function AdvancedDamageSystem:onUpdate(dt, ...)
    local spec = self.spec_AdvancedDamageSystem
    if self:getIsADSExcluded() then
        return
    end

    self:updateVehicleStateSnapshot(dt)
    AdvancedDamageSystem.updateStartButtonActionEvents(self)
    ADS_ThrottleControl.update(self)

    local updateDelay = ADS_Config.SPECIALIZATION.UPDATE_DELAY
    spec.onUpdateTimer = spec.onUpdateTimer + dt

    if spec.onUpdateTimer < updateDelay then
        return
    end

    spec.onUpdateTimer = spec.onUpdateTimer % updateDelay
    local updateDt = updateDelay

    registerVehicle(self)

    self:getSmoothedTemperature(updateDt)

    syncFuelConsumption(self)

    getSmoothedMotorLoad(self, updateDt)

    ADS_Breakdowns.syncColdEngineEffect(self)

    self:syncVoltageSagEffect(updateDt)

    ADS_Breakdowns.syncInsufficientAirSupplyEffect(self)
    ADS_Breakdowns.syncInsufficientFuelSupplyEffect(self)

    self:syncDeadBatteryEffect()

    ADS_Breakdowns.syncOverheatProtection(self, updateDt)

    ADS_Breakdowns.syncCVTaddonBreakdown(self)

    syncBlinkingWarning(self, updateDt)

    ADS_Breakdowns.syncSideNotifications(self)

    ADS_Breakdowns.syncDisableAiWorkers(self)

    syncTutorialMessages(self, updateDt)

    if self.isServer and self.getDamageAmount ~= nil and self:getDamageAmount() ~= 0 then
        self:setDamageAmount(0.0, true)
    end

    if ADS_Config.AI_WORKER.ENABLED then
        self:updateAiWorkerCruiseControl(updateDt)
    end

    if self.isServer and ADS_Main and ADS_Main.vehicles and ADS_Main.vehicles[self.uniqueId] == nil and self:getIsControlled() then
        self:updateThermalSystems(updateDt)
    end

    ADS_Breakdowns.updateActiveFunctions(self, updateDt)
end

function AdvancedDamageSystem:adsUpdate(dt, isWorkshopOpen)
    local spec = self.spec_AdvancedDamageSystem
    if self:getIsADSExcluded() then
        return
    end

    local motorState = self.getMotorState ~= nil and self:getMotorState() or nil
    local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0

    if (spec.realOperatingTime == nil or spec.realOperatingTime <= 0) and currentOperatingTime > 0 then
        spec.realOperatingTime = currentOperatingTime
    end

    if motorState == MotorState.ON then
        local operatingDt = dt or 0
        if g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ingameTimeOperatingHours"] then
            local timeScale = getSafeMissionTimeScale()
            operatingDt = dt * timeScale
        end

        spec.realOperatingTime = (spec.realOperatingTime or 0) + dt
        spec._allowAdsOperatingTimeWrite = true
        self:setOperatingTime(currentOperatingTime + operatingDt, false)
        spec._allowAdsOperatingTimeWrite = false
    end

    self:updateThermalSystems(dt)
    self:updateBatteryChargingModel(dt)
    self:updateBatteryConsumable(dt)

    if self:isUnderService() then
        self:processService(dt)
    else
        if self:getIsOperating() and self.propertyState ~= 4 then
            self:updateRadiatorClogging(dt)

            self:processBreakdowns(dt)
            self:tryTriggerBreakdown(dt)
        end

        self:updateEngineConsumables(dt)
        self:updateTransmissionHydraulicConsumables(dt)
        self:updateFuelFilterConsumable(dt)
        self:updateCoolantConsumable(dt)
        self:updateServiceLevel(dt)
        self:updateEngineSystem(dt)
        self:updateTransmissionSystem(dt)
        self:updateHydraulicsSystem(dt)
        self:updateCoolingSystem(dt)
        self:updateElectricalSystem(dt)
        self:updateChassisSystem(dt)
        self:updateFuelSystem(dt)
        self:updateWorkProcessSystem(dt)
        self:updateConditionLevel()
        self:processGeneralWearBreakdown()
        self:updateLubricationLevel(dt)
        ADS_Breakdowns.syncOverloadWarning(self, dt)
    end

    if self.isServer then
        ADS_VehicleState.markDirty(self)
        ADS_Thermal.markDirty(self)
        ADS_Electrical.markDirty(self)
        ADS_Consumables.markDirty(self)
        ADS_Wear.markDirty(self)
        ADS_Breakdowns.markDirty(self)
        ADS_Maintenance.markDirty(self)
    end
end
-- ==========================================================
--                      CONSOLE COMMANDS
-- ==========================================================

source(g_currentModDirectory .. "scripts/ADS_ConsoleCommands.lua")
