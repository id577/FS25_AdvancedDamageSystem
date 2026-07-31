-- ==========================================================
--                  ADVANCED DAMAGE SYSTEM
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
    DEALER  = "ads_spec_workshop_dealer",
    MOBILE  = "ads_spec_workshop_mobile",
    OWN     = "ads_spec_workshop_own",
    [1] = "ads_spec_workshop_dealer",
    [2] = "ads_spec_workshop_mobile",
    [3] = "ads_spec_workshop_own",
    },

    PART_TYPES = {
    OEM         = "ads_spec_part_types_oem",
    USED        = "ads_spec_part_types_used",
    AFTERMARKET = "ads_spec_part_types_aftermarket",
    PREMIUM     = "ads_spec_part_types_premium",
    [1] = "ads_spec_part_types_oem",
    [2] = "ads_spec_part_types_used",
    [3] = "ads_spec_part_types_aftermarket",
    [4] = "ads_spec_part_types_premium",
    },

    INSPECTION_TYPES = {
    STANDARD = "ads_spec_inspection_standard",
    VISUAL   = "ads_spec_inspection_visual",
    COMPLETE = "ads_spec_inspection_complete",
    [1] = "ads_spec_inspection_standard",
    [2] = "ads_spec_inspection_visual",
    [3] = "ads_spec_inspection_complete",
    },

    MAINTENANCE_TYPES = {
    STANDARD = "ads_spec_maintenance_standard",
    MINIMAL  = "ads_spec_maintenance_minimal",
    EXTENDED = "ads_spec_maintenance_extended",
    PREVENTIVE = "ads_spec_maintenance_preventive",
    [1] = "ads_spec_maintenance_standard",
    [2] = "ads_spec_maintenance_minimal",
    [3] = "ads_spec_maintenance_extended",
    [4] = "ads_spec_maintenance_preventive",
    },

    REPAIR_TYPES = {
    LOW    = "ads_spec_repair_type_fix",
    MEDIUM = "ads_spec_repair_type_replacement",
    HIGH = "ads_spec_repair_type_advanced",
    [1] = "ads_spec_repair_type_fix",
    [2] = "ads_spec_repair_type_replacement",
    [3] = "ads_spec_repair_type_advanced",
    },

    OVERHAUL_TYPES = {
    STANDARD = "ads_spec_overhaul_standard",
    PARTIAL  = "ads_spec_overhaul_partial",
    FULL     = "ads_spec_overhaul_full",
    [1] = "ads_spec_overhaul_standard",
    [2] = "ads_spec_overhaul_partial",
    [3] = "ads_spec_overhaul_full",
    },

    TRANSMISSION_TYPES = {
    MANUAL      = "manual",
    MANUAL_POWERSHIFT = "manual_powershift",
    AUTOMATIC   = "automatic",
    POWERSHIFT  = "powershift",
    VARIABLE    = "variable",
    CVT         = "variable",
    UNKNOWN     = "unknown",
    [1] = "manual",
    [2] = "manual_powershift",
    [3] = "automatic",
    [4] = "powershift",
    [5] = "variable",
    [6] = "unknown",
    },
}

AdvancedDamageSystem.modDirectory = g_currentModDirectory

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

source(g_currentModDirectory .. "scripts/core/mechanics/ADS_Thermal.lua")
source(g_currentModDirectory .. "scripts/core/mechanics/ADS_Electrical.lua")
source(g_currentModDirectory .. "scripts/core/mechanics/ADS_Breakdowns.lua")
source(g_currentModDirectory .. "scripts/core/mechanics/ADS_Consumptables.lua")
source(g_currentModDirectory .. "scripts/core/mechanics/ADS_Maintenance.lua")

AdvancedDamageSystem.FACTOR_STATS_ALIASES = {
    expiredServiceFactor = "sf",
    -- engine
    motorLubricationFactor = "molf",
    motorLoadFactor = "mlf",
    airSupplyFactor = "asf",
    coldMotorFactor = "cmf",
    hotMotorFactor = "hmf",
    -- transmission
    pullOverloadFactor = "pof",
    heavyTrailerFactor = "htf",
    luggingFactor = "lf",
    wheelSlipFactor = "wsf",
    coldTransFactor = "ctf",
    hotTransFactor = "hotf",
    -- hydraulic
    heavyLiftFactor = "hlf",
    operatingFactor = "of",
    coldOilFactor = "cof",
    sharpAngleFactor = "saf",
    -- cooling
    highCoolingFactor = "hcf",
    overheatFactor = "ohf",
    coldShockFactor = "csf",

    -- electrical
    weatherExposureFactor = "wef",
    lightsFactor = "ltf",
    crankingStressFactor = "crf",

    -- chassis
    vibFactor = "vf",
    steerLoadFactor = "slf",
    brakeMassFactor = "bmf",

    --fuel
    lowFuelStarvationFactor = "lff",
    coldFuelFactor = "cff",
    idleDepositFactor = "idf",
    highPressureFactor = "hpf",
    wetCropFactor = "wcf",
    lubricationFactor = "lubf",
    instantDamageFactor = "idfg"
}

-- ==========================================================
--                          HELPER FUNCTIONS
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

local PTO_SHARP_ANGLE_EXCLUDED_TYPES = {
    combineDrivable = true,
    combineCutter = true,
    combineCutterFruitPreparer = true,
    cottonHarvester = true,
    riceHarvester = true,
    vineHarvester = true,
    balerDrivable = true,
    selfPropelledMower = true,
    woodHarvester = true,
    ricePlanter = true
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

local function resetFactorStatsForVehicle(vehicle)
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

local function hasCVTTransmission(vehicle)
    if vehicle == nil or vehicle.getMotor == nil then
        return false
    end

    local motor = vehicle:getMotor()
    return motor ~= nil and motor.minForwardGearRatio ~= nil
end

local function getTransmissionNameFromXML(vehicle)
    if vehicle == nil then
        return nil
    end

    local motorConfigIndex = 1
    if vehicle.configurations ~= nil and vehicle.configurations.motor ~= nil then
        motorConfigIndex = math.max(tonumber(vehicle.configurations.motor) or 1, 1)
    end

    if vehicle.xmlFile ~= nil and vehicle.xmlFile.getValue ~= nil then
        local key = string.format("vehicle.motorized.motorConfigurations.motorConfiguration(%d).transmission#name", motorConfigIndex - 1)
        local name = vehicle.xmlFile:getValue(key)
        if name ~= nil then
            return tostring(name)
        end
    end

    local storeItem = g_storeManager ~= nil and vehicle.configFileName ~= nil and g_storeManager:getItemByXMLFilename(vehicle.configFileName) or nil
    if storeItem ~= nil and storeItem.specs ~= nil and type(storeItem.specs.transmission) == "table" then
        return storeItem.specs.transmission[motorConfigIndex] or storeItem.specs.transmission[1]
    end

    return nil
end

local function getTransmissionType(vehicle)
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES
    if vehicle == nil or vehicle.getMotor == nil then
        return transmissionTypes.UNKNOWN
    end

    local motor = vehicle:getMotor()
    if motor == nil then
        return transmissionTypes.UNKNOWN
    end

    local transmissionName = getTransmissionNameFromXML(vehicle)
    if transmissionName ~= nil then
        local normalizedName = string.lower(tostring(transmissionName))
        if string.find(normalizedName, "manual", 1, true) ~= nil
            and (string.find(normalizedName, "powershift", 1, true) ~= nil
            or string.find(normalizedName, "power shift", 1, true) ~= nil) then
            return transmissionTypes.MANUAL_POWERSHIFT
        elseif string.find(normalizedName, "powershift", 1, true) ~= nil
            or string.find(normalizedName, "power shift", 1, true) ~= nil then
            return transmissionTypes.POWERSHIFT
        elseif string.find(normalizedName, "variable", 1, true) ~= nil
            or string.find(normalizedName, "cvt", 1, true) ~= nil then
            return transmissionTypes.VARIABLE
        elseif string.find(normalizedName, "automatic", 1, true) ~= nil
            or string.find(normalizedName, "auto", 1, true) ~= nil then
            return transmissionTypes.AUTOMATIC
        elseif string.find(normalizedName, "manual", 1, true) ~= nil then
            return transmissionTypes.MANUAL
        end
    end

    if motor.gearType == VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT
        or motor.groupType == VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT then
        if motor.forwardGears ~= nil or motor.backwardGears ~= nil then
            return transmissionTypes.MANUAL_POWERSHIFT
        end

        return transmissionTypes.POWERSHIFT
    end

    if motor.minForwardGearRatio ~= nil then
        return transmissionTypes.VARIABLE
    end

    if motor.forwardGears ~= nil or motor.backwardGears ~= nil then
        return transmissionTypes.MANUAL
    end

    return transmissionTypes.UNKNOWN
end

AdvancedDamageSystem.getTransmissionType = getTransmissionType
AdvancedDamageSystem.getTransmissionNameFromXML = getTransmissionNameFromXML

local function hasCVTAddon(vehicle)
    local spec_CVTaddon = vehicle.spec_CVTaddon
    local cvtAddonConfig = spec_CVTaddon ~= nil and (tonumber(spec_CVTaddon.CVTconfig) or 0) or 0
    local hasActiveCVTAddon = spec_CVTaddon ~= nil
        and spec_CVTaddon.CVTcfgExists
        and cvtAddonConfig ~= 0
        and cvtAddonConfig ~= 8
    return hasActiveCVTAddon
end

local function getIsElectricVehicle(vehicle)
    if vehicle.spec_motorized and vehicle.spec_motorized.consumers then
        for _, consumer in pairs(vehicle.spec_motorized.consumers) do
            if consumer.fillType == FillType.ELECTRICCHARGE then
                return true
            end
        end
    end
    return false
end

local function getIsVehicleExcludedByDefault(vehicle)
    local vehicleName = vehicle:getFullName()
    if getIsElectricVehicle(vehicle) or
            vehicleName == 'Lizard Old Bike' or
            vehicleName == 'Lizard Mountain Bike' or
            vehicleName == 'Lizard Motorized Bike' then
        return true
    end
    return false
end

function AdvancedDamageSystem.getUEYItem(vehicle)
    local ueyEnvironment = type(FS25_UsedEquipmentYards) == "table" and FS25_UsedEquipmentYards or nil
    local uey = ueyEnvironment ~= nil and ueyEnvironment.UsedEquipmentYards or nil
    if vehicle == nil
            or g_modIsLoaded == nil
            or g_modIsLoaded["FS25_UsedEquipmentYards"] ~= true
            or type(uey) ~= "table"
            or type(uey.findItemForVehicle) ~= "function" then
        return nil
    end

    return uey.findItemForVehicle(vehicle)
end

function AdvancedDamageSystem.getRedTapeScheme(vehicle)
    if vehicle == nil
            or g_modIsLoaded == nil
            or g_modIsLoaded["FS25_RedTape"] ~= true
            or g_currentMission == nil
            or type(g_currentMission.RedTape) ~= "table" then
        return nil
    end

    local schemeSystem = g_currentMission.RedTape.SchemeSystem
    if type(schemeSystem) ~= "table" or type(schemeSystem.activeSchemesByFarm) ~= "table" then
        return nil
    end

    local farmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or vehicle.ownerFarmId
    if farmId == nil then
        return nil
    end

    local activeSchemes = schemeSystem.activeSchemesByFarm[farmId]
    for _, scheme in pairs(activeSchemes or {}) do
        if type(scheme) == "table"
                and type(scheme.isSchemeVehicle) == "function"
                and scheme:isSchemeVehicle(vehicle) then
            return scheme
        end
    end

    return nil
end

function AdvancedDamageSystem:getIsADSExcluded()
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return true
    end

    if spec.isExcludedByPlayer == true then
        return true
    end

    if AdvancedDamageSystem.getUEYItem(self) ~= nil then
        return false
    end

    return spec.isExcludedByDefault == true
end

local function raiseAllADSDirtyFlags(vehicle, spec)
    if not vehicle.isServer then
        return
    end

    local dirtyFlags = {
        spec.adsDirtyFlag_state,
        spec.adsDirtyFlag_serviceContext,
        spec.adsDirtyFlag_telemetry,
        spec.adsDirtyFlag_thermal,
        spec.adsDirtyFlag_electrical,
        spec.adsDirtyFlag_fieldcare,
        spec.adsDirtyFlag_wear,
        spec.adsDirtyFlag_serviceProgress
    }

    for _, dirtyFlag in ipairs(dirtyFlags) do
        if dirtyFlag ~= nil then
            vehicle:raiseDirtyFlags(dirtyFlag)
        end
    end
    ADS_Breakdowns.raiseDirty(vehicle)
end

function AdvancedDamageSystem:setADSPlayerExcluded(isExcluded, noEventSend)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return false, "unsupported"
    end

    if spec.isExcludedByDefault and AdvancedDamageSystem.getUEYItem(self) == nil then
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
    raiseAllADSDirtyFlags(self, spec)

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

local function getIsTruck(vehicle)
    if vehicle == nil or g_storeManager == nil or vehicle.configFileName == nil then
        return false
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local categoryName = storeItem ~= nil and tostring(storeItem.categoryName or "") or ""
    return string.upper(categoryName) == "TRUCKS"
end

local function computeSystemSyncHash(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0
    end

    local systemHash = 0

    local sortedKeys = {}
    for sysKey, _ in pairs(spec.systems) do
        table.insert(sortedKeys, sysKey)
    end
    table.sort(sortedKeys)
    for i, sysKey in ipairs(sortedKeys) do
        local sysData = spec.systems[sysKey]
            local c = sysData.condition or 0
            local s = sysData.stress    or 0
            local e = sysData.enabled ~= false and 1 or 0
            systemHash = systemHash + (c + s * 0.001 + e * 0.0001) * i
    end
    return systemHash
end

local function getSafeMissionTimeScale()
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local timeScale = (missionInfo and missionInfo.timeScale) or 1
    if timeScale <= 0 then
        timeScale = 1
    end
    return timeScale
end

-- ==========================================================
--                         DIRTY FLAGS HELPERS
-- ==========================================================

local function canRaiseDirtyFlag(vehicle, spec, flag)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and flag ~= nil
end

local function getSyncOperatingTime(vehicle)
    if vehicle == nil then
        return 0
    end

    if vehicle.getOperatingTime ~= nil then
        return tonumber(vehicle:getOperatingTime()) or 0
    end

    return tonumber(vehicle.operatingTime) or 0
end

local function getSyncMotorLoad(vehicle)
    if vehicle == nil or vehicle.getMotorLoadPercentage == nil then
        return 0
    end

    return tonumber(vehicle:getMotorLoadPercentage()) or 0
end

local function syncFloatChanged(a, b, epsilon)
    local valueA = AdvancedDamageSystem.sanitizeNumber(a, 0)
    local valueB = AdvancedDamageSystem.sanitizeNumber(b, 0)
    return math.abs(valueA - valueB) > (epsilon or 0)
end

local function markTelemetryDirty(vehicle, spec)
    if not canRaiseDirtyFlag(vehicle, spec, spec.adsDirtyFlag_telemetry) then
        return false
    end

    local operatingTime = getSyncOperatingTime(vehicle)
    local realOperatingTime = spec.realOperatingTime or 0
    local motorLoad = getSyncMotorLoad(vehicle)
    local dynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or 0

    if syncFloatChanged(spec._lastSyncTelemetry_operatingTime, operatingTime, 1.0) or
       syncFloatChanged(spec._lastSyncTelemetry_realOperatingTime, realOperatingTime, 1.0) or
       syncFloatChanged(spec._lastSyncTelemetry_fuelUsageRaw, spec._fuelUsageRaw, 0.3) or
       syncFloatChanged(spec._lastSyncTelemetry_motorLoad, motorLoad, 0.01) or
       syncFloatChanged(spec._lastSyncTelemetry_dynamicMotorLoad, dynamicMotorLoad, 0.01) then
            vehicle:raiseDirtyFlags(spec.adsDirtyFlag_telemetry)
            spec._lastSyncTelemetry_operatingTime = operatingTime
            spec._lastSyncTelemetry_realOperatingTime = realOperatingTime
            spec._lastSyncTelemetry_fuelUsageRaw = spec._fuelUsageRaw
            spec._lastSyncTelemetry_motorLoad = motorLoad
            spec._lastSyncTelemetry_dynamicMotorLoad = dynamicMotorLoad
            return true
    end

    return false
end

local function markWearDirty(vehicle, spec)
    if not canRaiseDirtyFlag(vehicle, spec, spec.adsDirtyFlag_wear) then
        return false
    end

    local systemsHash = computeSystemSyncHash(vehicle)

    if syncFloatChanged(spec._lastSyncWear_serviceLevel, spec.serviceLevel, 0.001) or
       syncFloatChanged(spec._lastSyncWear_conditionLevel, spec.conditionLevel, 0.001) or
       spec._lastSyncWear_systemsHash ~= systemsHash then
            vehicle:raiseDirtyFlags(spec.adsDirtyFlag_wear)
            spec._lastSyncWear_serviceLevel = spec.serviceLevel
            spec._lastSyncWear_conditionLevel = spec.conditionLevel
            spec._lastSyncWear_systemsHash = systemsHash
            return true
    end

    return false
end

-- ==========================================================
--                          REGISTRATION
-- ==========================================================

function AdvancedDamageSystem.initSpecialization()
    log_dbg("initSpecialization called.")
    ADS_Breakdowns.installCompatibilityAliases()
    ADS_Thermal.installCompatibilityAliases()
    ADS_Consumptables.installCompatibilityAliases()
    ADS_Maintenance.installCompatibilityAliases()
    local schema = Vehicle.xmlSchema
    local schemaSavegame = Vehicle.xmlSchemaSavegame

    schema:setXMLSpecializationType("AdvancedDamageSystem")

    local baseKey = "vehicles.vehicle(?).AdvancedDamageSystem"
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#isExcludedByPlayer", "Player-controlled ADS exclusion flag")
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#isExcludedByUser", "Legacy player-controlled ADS exclusion flag")
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#UEYItem", "UEY generated-item initialization flag")
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#ueyReferenceOperatingTime", "UEY operating time before ADS lifespan scaling")
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#ueyLifespanScale", "ADS lifespan scale applied to the UEY item")
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#ueyInitialRepairPrice", "Original vanilla UEY repair-price deduction")
    schemaSavegame:register(XMLValueType.INT,    baseKey .. "#ueyServiceBaselineVersion", "UEY service-interval baseline format version")
    schemaSavegame:register(XMLValueType.BOOL,   baseKey .. "#redTapeInitialized", "RedTape scheme-vehicle initialization flag")
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#redTapeReferenceOperatingTime", "RedTape operating time before ADS lifespan scaling")
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#redTapeLifespanScale", "ADS lifespan scale applied to the RedTape vehicle")
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#service", "Service Level")
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#condition", "Condition Level")
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#acceleratorPedalLimit", "Driver accelerator pedal limit")
    ADS_Breakdowns.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.FLOAT,  baseKey .. "#realOperatingTime", "Real Operating Time")
    ADS_Electrical.registerSavegameSchema(schemaSavegame, baseKey)
    ADS_Consumptables.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#systemsState", "Systems state snapshot")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#factorStats", "Per-system accumulated factor stats")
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
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateDamageAmount", AdvancedDamageSystem.updateDamageAmount)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSellPrice", AdvancedDamageSystem.getSellPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "setOperatingTime", AdvancedDamageSystem.setOperatingTime)
    ADS_Thermal.registerOverwrittenFunctions(vehicleType)
end

function AdvancedDamageSystem.registerFunctions(vehicleType)
    log_dbg("registerFunctions called for vehicleType:", vehicleType.name)
    SpecializationUtil.registerFunction(vehicleType, "adsUpdate", AdvancedDamageSystem.adsUpdate)
    SpecializationUtil.registerFunction(vehicleType, "updateVehicleStateSnapshot", AdvancedDamageSystem.updateVehicleStateSnapshot)
    SpecializationUtil.registerFunction(vehicleType, "setADSPlayerExcluded", AdvancedDamageSystem.setADSPlayerExcluded)
    SpecializationUtil.registerFunction(vehicleType, "getIsADSExcluded", AdvancedDamageSystem.getIsADSExcluded)
    
    ADS_Breakdowns.registerFunctions(vehicleType)
    
    SpecializationUtil.registerFunction(vehicleType, "getServiceLevel", AdvancedDamageSystem.getServiceLevel)
    SpecializationUtil.registerFunction(vehicleType, "getConditionLevel", AdvancedDamageSystem.getConditionLevel)
    SpecializationUtil.registerFunction(vehicleType, "getSystemConditionLevel", AdvancedDamageSystem.getSystemConditionLevel)
    SpecializationUtil.registerFunction(vehicleType, "getSystemStressLevel", AdvancedDamageSystem.getSystemStressLevel)
    SpecializationUtil.registerFunction(vehicleType, "updateServiceLevel", AdvancedDamageSystem.updateServiceLevel)
    SpecializationUtil.registerFunction(vehicleType, "updateConditionLevel", AdvancedDamageSystem.updateConditionLevel)

    SpecializationUtil.registerFunction(vehicleType, "updateSystemConditionAndStress", AdvancedDamageSystem.updateSystemConditionAndStress)
    SpecializationUtil.registerFunction(vehicleType, "updateEngineSystem", AdvancedDamageSystem.updateEngineSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateTransmissionSystem", AdvancedDamageSystem.updateTransmissionSystem)
    SpecializationUtil.registerFunction(vehicleType, "getTransmissionType", AdvancedDamageSystem.getTransmissionType)
    SpecializationUtil.registerFunction(vehicleType, "updateHydraulicsSystem", AdvancedDamageSystem.updateHydraulicsSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateCoolingSystem", AdvancedDamageSystem.updateCoolingSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateElectricalSystem", AdvancedDamageSystem.updateElectricalSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateChassisSystem", AdvancedDamageSystem.updateChassisSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateFuelSystem", AdvancedDamageSystem.updateFuelSystem)
    SpecializationUtil.registerFunction(vehicleType, "updateWorkProcessSystem", AdvancedDamageSystem.updateWorkProcessSystem)
    SpecializationUtil.registerFunction(vehicleType, "applyInstantDamageToSystem", AdvancedDamageSystem.applyInstantDamageToSystem)
    
    SpecializationUtil.registerFunction(vehicleType, "isUnderRoof", AdvancedDamageSystem.isUnderRoof)
    SpecializationUtil.registerFunction(vehicleType, "isUnderRoofRaycastCallback", AdvancedDamageSystem.isUnderRoofRaycastCallback)
    
    ADS_Thermal.registerFunctions(vehicleType)
     
    ADS_Electrical.registerFunctions(vehicleType)
    
    ADS_Consumptables.registerFunctions(vehicleType)

    SpecializationUtil.registerFunction(vehicleType, "resetAiWorkerCruiseControlState", AdvancedDamageSystem.resetAiWorkerCruiseControlState)
    SpecializationUtil.registerFunction(vehicleType, "getAiWorkerImplementSpeedLimit", AdvancedDamageSystem.getAiWorkerImplementSpeedLimit)
    SpecializationUtil.registerFunction(vehicleType, "updateAiWorkerCruiseControl", AdvancedDamageSystem.updateAiWorkerCruiseControl)
    ADS_Maintenance.registerFunctions(vehicleType)
    
end

-- ============================================================
--                         NETWORK STREAMS
-- ============================================================

function AdvancedDamageSystem:onWriteStream(streamId, connection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then return end

    streamWriteBool(streamId, spec.isExcludedByPlayer == true)
    if self:getIsADSExcluded() then return end

    ADS_Maintenance.writeStateStream(self, streamId)
    ADS_Maintenance.writeContextStream(self, streamId)

    -- [Group 3] Telemetry
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(getSyncOperatingTime(self), 0, 0))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.realOperatingTime, getSyncOperatingTime(self), 0))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec._fuelUsageRaw, 0, 0, 10000))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(self:getMotorLoadPercentage(), 0, 0, 1.5))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.dynamicMotorLoad, 0, 0, 1.5))

    ADS_Thermal.writeStream(self, streamId)

    ADS_Electrical.writeStream(self, streamId)

    ADS_Consumptables.writeStream(self, streamId)

    -- [Group 7] Wear
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.serviceLevel, 1.0, 0.001))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.conditionLevel, 1.0, 0.001, 1.0))
    streamWriteString(streamId, ADS_Utils.serializeSystemsState(spec.systems))

    ADS_Breakdowns.writeStream(self, streamId)

    ADS_Maintenance.writeProgressStream(self, streamId)
    ADS_Maintenance.writeLogStream(self, streamId)

    -- [Group 11] Driver controls
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.acceleratorPedalLimit, 1.0, 0.0, 1.0))
end

function AdvancedDamageSystem:onReadStream(streamId, connection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then return end

    spec.isExcludedByPlayer = streamReadBool(streamId)
    if self:getIsADSExcluded() then return end
    local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0

    ADS_Maintenance.readStateStream(self, streamId)
    ADS_Maintenance.readContextStream(self, streamId)

    -- [Group 3] Telemetry
    self:setOperatingTime(AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), currentOperatingTime, 0), true)
    spec.realOperatingTime = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), currentOperatingTime, 0)
    if (spec.realOperatingTime == nil or spec.realOperatingTime <= 0) and currentOperatingTime > 0 then
        spec.realOperatingTime = currentOperatingTime
    end
    local syncFuelRaw = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0, 10000)
    spec._fuelUsageRaw = syncFuelRaw
    spec.fuelUsage = syncFuelRaw
    spec._netMotorLoad = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1.5)
    spec._netDynamicMotorLoad = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), spec._netMotorLoad, 0, 1.5)
    spec.dynamicMotorLoad = spec._netDynamicMotorLoad
    if not self.isServer and self.spec_motorized ~= nil then
        self.spec_motorized.lastFuelUsage = syncFuelRaw
    end

    ADS_Thermal.readStream(self, streamId, true)

    ADS_Electrical.readStream(self, streamId)

    ADS_Consumptables.readStream(self, streamId)

    -- [Group 7] Wear
    spec.serviceLevel = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.001)
    spec.conditionLevel = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.001, 1.0)
    local loadedSystems = ADS_Utils.deserializeSystemsState(streamReadString(streamId))
    for sysKey, sysData in pairs(loadedSystems) do
        if spec.systems[sysKey] ~= nil then
            spec.systems[sysKey].condition = sysData.condition
            spec.systems[sysKey].stress = sysData.stress
            spec.systems[sysKey].enabled = sysData.enabled
        end
    end

    ADS_Breakdowns.readStream(self, streamId)

    ADS_Maintenance.readProgressStream(self, streamId)
    ADS_Maintenance.readLogStream(self, streamId)

    -- [Group 11] Driver controls
    spec.acceleratorPedalLimit = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)

    self:recalculateAndApplyEffects()
    self:recalculateAndApplyIndicators()
end

function AdvancedDamageSystem:onWriteUpdateStream(streamId, connection, dirtyMask)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or self:getIsADSExcluded() then return end

    if not connection:getIsServer() then
        ADS_Maintenance.writeStateUpdateStream(self, streamId, dirtyMask)
        ADS_Maintenance.writeContextUpdateStream(self, streamId, dirtyMask)

        -- [3] Telemetry
        if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_telemetry) ~= 0) then
            streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(getSyncOperatingTime(self), 0, 0))
            streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.realOperatingTime, 0, 0))
            streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec._fuelUsageRaw, 0, 0, 10000))
            streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(self:getMotorLoadPercentage(), 0, 0, 1.5))
            streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.dynamicMotorLoad, 0, 0, 1.5))
        end

        ADS_Thermal.writeUpdateStream(self, streamId, dirtyMask)

        ADS_Electrical.writeUpdateStream(self, streamId, dirtyMask)

        ADS_Consumptables.writeUpdateStream(self, streamId, dirtyMask)

        -- [7] Wear
        if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_wear) ~= 0) then
            streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.serviceLevel, 1.0, 0.001))
            streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.conditionLevel, 1.0, 0.001, 1.0))
            streamWriteString(streamId, ADS_Utils.serializeSystemsState(spec.systems))
        end

        ADS_Breakdowns.writeUpdateStream(self, streamId, dirtyMask)

        ADS_Maintenance.writeProgressUpdateStream(self, streamId, dirtyMask)
    end
end

function AdvancedDamageSystem:onReadUpdateStream(streamId, timestamp, connection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or self:getIsADSExcluded() then return end
    local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0

    if connection:getIsServer() then
        ADS_Maintenance.readStateUpdateStream(self, streamId)
        ADS_Maintenance.readContextUpdateStream(self, streamId)

        -- [3] Telemetry
        if streamReadBool(streamId) then
            self:setOperatingTime(AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), currentOperatingTime, 0), true)
            spec.realOperatingTime = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), currentOperatingTime, 0)
            if (spec.realOperatingTime == nil or spec.realOperatingTime <= 0) and currentOperatingTime > 0 then
                spec.realOperatingTime = currentOperatingTime
            end
            spec._fuelUsageRaw = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0, 10000)
            spec._netMotorLoad = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1.5)
            spec._netDynamicMotorLoad = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), spec._netMotorLoad, 0, 1.5)
            spec.dynamicMotorLoad = spec._netDynamicMotorLoad
        end

        ADS_Thermal.readUpdateStream(self, streamId)

        ADS_Electrical.readUpdateStream(self, streamId)

        ADS_Consumptables.readUpdateStream(self, streamId)

        -- [7] Wear
        if streamReadBool(streamId) then
            spec.serviceLevel = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.001)
            spec.conditionLevel = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.001, 1.0)
            local loadedSystems = ADS_Utils.deserializeSystemsState(streamReadString(streamId))
            for sysKey, sysData in pairs(loadedSystems) do
                if spec.systems[sysKey] ~= nil then
                    spec.systems[sysKey].condition = sysData.condition
                    spec.systems[sysKey].stress = sysData.stress
                    spec.systems[sysKey].enabled = sysData.enabled
                end
            end
        end

        ADS_Breakdowns.readUpdateStream(self, streamId)

        ADS_Maintenance.readProgressUpdateStream(self, streamId)
    end
end
-- ============================================================
--                       SAVE & LOAD
-- ============================================================

function AdvancedDamageSystem:saveToXMLFile(xmlFile, key, usedModNames)
    log_dbg("saveToXMLFile called for vehicle:", self:getFullName(), "with key:", key)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and (not spec.isExcludedByDefault or spec.UEYItem == true) then
        xmlFile:setValue(key .. "#isExcludedByPlayer", spec.isExcludedByPlayer == true)
        xmlFile:setValue(key .. "#UEYItem", spec.UEYItem == true)
        if spec.UEYItem == true then
            xmlFile:setValue(key .. "#ueyReferenceOperatingTime", math.max(tonumber(spec.ueyReferenceOperatingTime) or 0, 0))
            xmlFile:setValue(key .. "#ueyLifespanScale", math.max(tonumber(spec.ueyLifespanScale) or 1, 0.000001))
            xmlFile:setValue(key .. "#ueyInitialRepairPrice", math.max(tonumber(spec.ueyInitialRepairPrice) or 0, 0))
            xmlFile:setValue(key .. "#ueyServiceBaselineVersion", math.max(math.floor(tonumber(spec.ueyServiceBaselineVersion) or 0), 0))
        end
        xmlFile:setValue(key .. "#redTapeInitialized", spec.redTapeInitialized == true)
        if spec.redTapeInitialized == true then
            xmlFile:setValue(
                key .. "#redTapeReferenceOperatingTime",
                math.max(tonumber(spec.redTapeReferenceOperatingTime) or 0, 0)
            )
            xmlFile:setValue(
                key .. "#redTapeLifespanScale",
                math.max(tonumber(spec.redTapeLifespanScale) or 1, 0.000001)
            )
        end
        local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0
        local realOperatingTime = spec.realOperatingTime
        if (realOperatingTime == nil or realOperatingTime <= 0) and currentOperatingTime > 0 then
            realOperatingTime = currentOperatingTime
            spec.realOperatingTime = realOperatingTime
        end
        xmlFile:setValue(key .. "#service", spec.serviceLevel or 1.0)
        xmlFile:setValue(key .. "#condition", spec.conditionLevel or 1.0)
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
        ADS_Consumptables.saveState(self, xmlFile, key)
        xmlFile:setValue(key .. "#systemsState", ADS_Utils.serializeSystemsState(spec.systems))
        xmlFile:setValue(key .. "#factorStats", ADS_Utils.serializeNumericMap(flattenFactorStats(spec.factorStats)))
        ADS_Maintenance.saveState(self, xmlFile, key)

        ADS_Maintenance.saveLog(self, xmlFile, key)
        
        log_dbg("Saved service:", spec.serviceLevel, "condition:", spec.conditionLevel)
    end
end

function AdvancedDamageSystem:onLoad(savegame)
    log_dbg("onLoad called for vehicle:", self:getFullName())
    
    self.spec_AdvancedDamageSystem.isExcludedByDefault = false
    self.spec_AdvancedDamageSystem.isExcludedByPlayer = false
    self.spec_AdvancedDamageSystem.isElectricVehicle = false
    self.spec_AdvancedDamageSystem.isTruck = getIsTruck(self)

    self.spec_AdvancedDamageSystem.baseServiceLevel = 1.0
    self.spec_AdvancedDamageSystem.baseConditionLevel = 1.0
    self.spec_AdvancedDamageSystem.serviceLevel = self.spec_AdvancedDamageSystem.baseServiceLevel
    self.spec_AdvancedDamageSystem.conditionLevel = self.spec_AdvancedDamageSystem.baseConditionLevel
    self.spec_AdvancedDamageSystem.acceleratorPedalLimit = 1.0
    self.spec_AdvancedDamageSystem.UEYItem = false
    self.spec_AdvancedDamageSystem.ueyReferenceOperatingTime = 0
    self.spec_AdvancedDamageSystem.ueyLifespanScale = 1
    self.spec_AdvancedDamageSystem.ueyInitialRepairPrice = 0
    self.spec_AdvancedDamageSystem.ueyServiceBaselineVersion = 0
    self.spec_AdvancedDamageSystem.redTapeInitialized = false
    self.spec_AdvancedDamageSystem.redTapeReferenceOperatingTime = 0
    self.spec_AdvancedDamageSystem.redTapeLifespanScale = 1
    self.spec_AdvancedDamageSystem._hasLoadedADSState = false

    local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0
    local existingRealOperatingTime = tonumber(self.spec_AdvancedDamageSystem.realOperatingTime) or 0
    self.spec_AdvancedDamageSystem.realOperatingTime = math.max(existingRealOperatingTime, currentOperatingTime)
    self.spec_AdvancedDamageSystem._prevConditionLevel = 0
    self.spec_AdvancedDamageSystem._allowAdsOperatingTimeWrite = false

    self.spec_AdvancedDamageSystem.systems = {
        engine = { name = AdvancedDamageSystem.SYSTEMS.ENGINE, condition = 1.0, stress = 0.0, enabled = true },
        transmission = { name = AdvancedDamageSystem.SYSTEMS.TRANSMISSION, condition = 1.0, stress = 0.0, enabled = true },
        hydraulics = { name = AdvancedDamageSystem.SYSTEMS.HYDRAULICS, condition = 1.0, stress = 0.0, enabled = true },
        cooling = { name = AdvancedDamageSystem.SYSTEMS.COOLING, condition = 1.0, stress = 0.0, enabled = true },
        electrical = { name = AdvancedDamageSystem.SYSTEMS.ELECTRICAL, condition = 1.0, stress = 0.0, enabled = true },
        chassis = { name = AdvancedDamageSystem.SYSTEMS.CHASSIS, condition = 1.0, stress = 0.0, enabled = true },
        workprocess = { name = AdvancedDamageSystem.SYSTEMS.WORKPROCESS, condition = 1.0, stress = 0.0, enabled = true },
        fuel = { name = AdvancedDamageSystem.SYSTEMS.FUEL, condition = 1.0, stress = 0.0, enabled = true }
    }
    self.spec_AdvancedDamageSystem.factorStats = createEmptyFactorStats(self.spec_AdvancedDamageSystem.systems)
    ensureFactorStats(self.spec_AdvancedDamageSystem, self)

    self.spec_AdvancedDamageSystem.extraConditionWear = 0
    self.spec_AdvancedDamageSystem.extraServiceWear = 0
    self.spec_AdvancedDamageSystem.reliability = 1.0
    self.spec_AdvancedDamageSystem.maintainability = 1.0
    self.spec_AdvancedDamageSystem.year = 2000

    ADS_Breakdowns.initializeState(self)

    self.spec_AdvancedDamageSystem.fuelUsage    = 0
    self.spec_AdvancedDamageSystem._fuelUsageRaw  = 0
    self.spec_AdvancedDamageSystem.lastBlinkingWarningMessage = ""
    self.spec_AdvancedDamageSystem.blinkingWarningTimer = 0
    self.spec_AdvancedDamageSystem.startButtonActionEvents = {}
    self.spec_AdvancedDamageSystem.startButtonDown = false
    self.spec_AdvancedDamageSystem.startButtonHeld = false
    self.spec_AdvancedDamageSystem.startButtonUp = false
    self.spec_AdvancedDamageSystem.throttleControlActionEvents = {}
    self.spec_AdvancedDamageSystem.fullThrottleOverridePressed = false
    self.spec_AdvancedDamageSystem.throttleAdjustmentPressed = false
    self.spec_AdvancedDamageSystem.throttleAdjustmentModeActive = false

    self.spec_AdvancedDamageSystem._smoothedMotorLoad = 0
    self.spec_AdvancedDamageSystem._netMotorLoad = 0
    self.spec_AdvancedDamageSystem._netDynamicMotorLoad = 0
    self.spec_AdvancedDamageSystem.aiWorkerPid = {
        integral = 0,
        lastError = 0,
        filteredStress = 0,
        currentReduction = 0,
        baseCruiseSpeed = nil,
        applyTimer = 0,
        lastAppliedSpeed = nil
    }

    self.spec_AdvancedDamageSystem.debugData = {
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
            expiredServiceFactor = 0,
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
            expiredServiceFactor = 0,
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
            expiredServiceFactor = 0,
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
            expiredServiceFactor = 0,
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
            expiredServiceFactor = 0,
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
            expiredServiceFactor = 0,
            lowFuelStarvationFactor = 0,
            coldFuelFactor = 0,
            idleDepositFactor = 0,
            highPressureFactor = 0,
            idleTimer = 0,
            fuelLevel = 0,
            fuelTemperature = 0,
            breakdownProbability = 0,
            critBreakdownProbability = 0
        },

        aiWorker = {
            stress = 0,
            filteredStress = 0,
            error = 0,
            integral = 0,
            derivative = 0,
            reduction = 0,
            targetSpeed = 0,
            appliedSpeed = 0,
            baseCruiseSpeed = 0,
            loadStress = 0,
            engineStress = 0,
            transStress = 0
        }
    }
    ADS_Thermal.initializeState(self)
    ADS_Electrical.initializeState(self)
    ADS_Consumptables.initializeState(self)

    self.spec_AdvancedDamageSystem.isExcludedFromPTOSharpAngleFactor = false
    self.spec_AdvancedDamageSystem.isUnderRoof = true
    self.spec_AdvancedDamageSystem.roofRaycastHit = false
    self.spec_AdvancedDamageSystem.roofRaycastResult = nil
    self.spec_AdvancedDamageSystem.roofLastRaycastTime = nil
    self.spec_AdvancedDamageSystem.roofWasStationary = false
    self.spec_AdvancedDamageSystem.dynamicMotorLoad = 0
    self.spec_AdvancedDamageSystem.avgDynamicMotorLoad = 0
    self.spec_AdvancedDamageSystem.avgSpeed = 0
    self.spec_AdvancedDamageSystem.activeDraftMaxForce = 0
    self.spec_AdvancedDamageSystem.activeDraftEffectiveForceCap = 0
    self.spec_AdvancedDamageSystem.isCranking = false
    self.spec_AdvancedDamageSystem.wheelSlipIntensity = 0
    self.spec_AdvancedDamageSystem.wheelSlipTutorialTimer = 0
    self.spec_AdvancedDamageSystem.luggingTutorialTimer = 0
    self.spec_AdvancedDamageSystem.avgTireGroundFrictionCoeff = 0
    self.spec_AdvancedDamageSystem.implements = {}
    self.spec_AdvancedDamageSystem.isImplementLifted = false
    self.spec_AdvancedDamageSystem.isImplementLowered = false
    self.spec_AdvancedDamageSystem.isImplementOperating = false
    self.spec_AdvancedDamageSystem.liftedMass = 0
    self.spec_AdvancedDamageSystem.operatingMass = 0
    self.spec_AdvancedDamageSystem.isPtoActive = false
    self.spec_AdvancedDamageSystem.maxConnectedPtoAngleDeg = 0
    self.spec_AdvancedDamageSystem.hasConnectedPto = false
    self.spec_AdvancedDamageSystem.hydraulicsMoveAlphaCache = {}
    self.spec_AdvancedDamageSystem.chassisVibState = {
        prevSuspension = {},
        smoothed = 0,
        raw = 0,
        signal = 0,
        wheelCount = 0,
        speedFactor = 0,
        avgDensityType = 0,
        fieldMultiplier = 1
    }
    self.spec_AdvancedDamageSystem.chassisSteerState = {
        prevPosition = nil,
        position = 0,
        deltaRate = 0,
        rateFactor = 0,
        groundContact = 0,
        isLowSpeedActive = false,
        isMoving = false
    }
    self.spec_AdvancedDamageSystem.chassisBrakeState = {
        pedal = 0,
        massRatio = 0,
        trailerMass = 0,
        totalMass = 0,
        hpMassRatio = 1000,
        hpTrailerMassRatio = 1000,
        hpGrossMassRatio = 1000,
        isBraking = false,
        isBrakingByAxis = false
    }
    self.spec_AdvancedDamageSystem.fuelState = {
        level = 0,
        currentUsageRatio = 0,
        temperature = 0,
        idleTimer = 0
    }
    self.spec_AdvancedDamageSystem.isHarvesting = false

    self.spec_AdvancedDamageSystem.onUpdateTimer = ADS_Config.ON_UPDATE_DELAY
    self.spec_AdvancedDamageSystem.updateVehicleStateTimerOne = ADS_Config.UPDATE_VEHICLE_STATE_DELAY_ONE
    self.spec_AdvancedDamageSystem.updateVehicleStateTimerTwo = ADS_Config.UPDATE_VEHICLE_STATE_DELAY_TWO
    self.spec_AdvancedDamageSystem.updateVehicleStateTimerThree = ADS_Config.UPDATE_VEHICLE_STATE_DELAY_THREE
    self.spec_AdvancedDamageSystem.metaUpdateTimer = math.random() * ADS_Config.META_UPDATE_DELAY
    ADS_Maintenance.initializeState(self)


    -- Dirty flags for network differential sync
    if self.isServer then
        self.spec_AdvancedDamageSystem.adsDirtyFlag_state = self:getNextDirtyFlag()             -- [1] currentState, plannedState, maintenanceTimer
        self.spec_AdvancedDamageSystem.adsDirtyFlag_serviceContext = self:getNextDirtyFlag()    -- [2] serviceOptionOne, serviceOptionTwo, serviceOptionThree, workshopType
        self.spec_AdvancedDamageSystem.adsDirtyFlag_telemetry = self:getNextDirtyFlag()         -- [3] operatingTime, _fuelUsageRaw, _netMotorLoad, dynamicMotorLoad -- [5] telemetry
        self.spec_AdvancedDamageSystem.adsDirtyFlag_thermal = self:getNextDirtyFlag()           -- [4] rawEngineTemperature, rawTransmissionTemperature, thermostatState, oilCoolerFlow
        self.spec_AdvancedDamageSystem.adsDirtyFlag_electrical = self:getNextDirtyFlag()        -- [5] batterySoc, batteryChargeAh, batteryTerminalVoltageV, systemVoltageV
        self.spec_AdvancedDamageSystem.adsDirtyFlag_fieldcare = self:getNextDirtyFlag()         -- [6] radiatorClogging, airIntakeClogging, lubricationLevel, motorOil, oilFilterClogging, airFilterClogging, engineAirSupplyLevel
        self.spec_AdvancedDamageSystem.adsDirtyFlag_wear = self:getNextDirtyFlag()              -- [7] serviceLevel, conditionLevel, systems[...].condition, systems[...].stress
        self.spec_AdvancedDamageSystem.adsDirtyFlag_breakdowns = self:getNextDirtyFlag()        -- [8] activeBreakdowns
        self.spec_AdvancedDamageSystem.adsDirtyFlag_serviceProgress = self:getNextDirtyFlag()   -- [9] pendingProgressElapsedTime, pendingProgressTotalTime, pendingProgressStepIndex
    end
end

function AdvancedDamageSystem:onPostLoad(savegame)
    log_dbg("onPostLoad called for vehicle:", self:getFullName())
    local spec = self.spec_AdvancedDamageSystem
    local currentOperatingTime = self.getOperatingTime ~= nil and self:getOperatingTime() or self.operatingTime or 0
    local restoreBatteryChargeFromSoc = false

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
        spec._hasLoadedADSState = savegame.xmlFile:hasProperty(adsKey)
        spec.UEYItem = ADS_Utils.normalizeBoolValue(savegame.xmlFile:getValue(adsKey .. "#UEYItem", false), false)
        spec.ueyReferenceOperatingTime = math.max(
            tonumber(savegame.xmlFile:getValue(adsKey .. "#ueyReferenceOperatingTime", 0)) or 0,
            0
        )
        spec.ueyLifespanScale = math.max(
            tonumber(savegame.xmlFile:getValue(adsKey .. "#ueyLifespanScale", 1)) or 1,
            0.000001
        )
        spec.ueyInitialRepairPrice = math.max(
            tonumber(savegame.xmlFile:getValue(adsKey .. "#ueyInitialRepairPrice", 0)) or 0,
            0
        )
        spec.ueyServiceBaselineVersion = math.max(
            math.floor(tonumber(savegame.xmlFile:getValue(adsKey .. "#ueyServiceBaselineVersion", 0)) or 0),
            0
        )
        spec.redTapeInitialized = ADS_Utils.normalizeBoolValue(
            savegame.xmlFile:getValue(adsKey .. "#redTapeInitialized", false),
            false
        )
        spec.redTapeReferenceOperatingTime = math.max(
            tonumber(savegame.xmlFile:getValue(adsKey .. "#redTapeReferenceOperatingTime", 0)) or 0,
            0
        )
        spec.redTapeLifespanScale = math.max(
            tonumber(savegame.xmlFile:getValue(adsKey .. "#redTapeLifespanScale", 1)) or 1,
            0.000001
        )
    end
    if spec.isExcludedByDefault and not spec.UEYItem and AdvancedDamageSystem.getUEYItem(self) == nil then
        return
    end

    if spec ~= nil and savegame ~= nil then
        local key = savegame.key .. ".AdvancedDamageSystem"

        log_dbg("Attempting to load from key:", key)

        spec.serviceLevel = AdvancedDamageSystem.sanitizeNumber(savegame.xmlFile:getValue(key .. "#service", spec.serviceLevel), spec.serviceLevel or 1.0, 0.001)
        spec.conditionLevel = AdvancedDamageSystem.sanitizeNumber(savegame.xmlFile:getValue(key .. "#condition", spec.conditionLevel), spec.conditionLevel or 1.0, 0.001, 1.0)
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

        -- Load Simple Variables
        ADS_Thermal.loadState(self, savegame.xmlFile, key)
        restoreBatteryChargeFromSoc = ADS_Electrical.loadState(self, savegame.xmlFile, key)
        ADS_Consumptables.loadState(self, savegame.xmlFile, key)
        ADS_Maintenance.loadState(self, savegame.xmlFile, key)
        local loadedFactorStatsFlat = ADS_Utils.deserializeNumericMap(savegame.xmlFile:getValue(key .. "#factorStats", ""))

        local loadedSystemsStateRaw = ADS_Utils.deserializeSystemsState(savegame.xmlFile:getValue(key .. "#systemsState", ""))
        local loadedSystemsState = {}
        for loadedKey, loadedData in pairs(loadedSystemsStateRaw) do
            loadedSystemsState[string.lower(tostring(loadedKey))] = loadedData
        end
        local hasSerializedSystemsState = next(loadedSystemsState) ~= nil

        if spec.systems == nil then
            spec.systems = {}
        end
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
            else
                if not hasSerializedSystemsState and spec.conditionLevel ~= nil then
                    systemData.condition = math.clamp(tonumber(spec.conditionLevel) or systemData.condition or 1.0, 0.001, 1.0)
                else
                    systemData.condition = math.clamp(tonumber(systemData.condition) or 1.0, 0.001, 1.0)
                end
                systemData.stress = math.max(tonumber(systemData.stress) or 0.0, 0.0)
                systemData.enabled = ADS_Utils.normalizeBoolValue(systemData.enabled, true)
            end

            systemData.name = ADS_Utils.getSystemNameByKey(AdvancedDamageSystem.SYSTEMS, systemKey)
        end
        ensureFactorStats(spec, self)
        applyFlattenedFactorStats(spec, loadedFactorStatsFlat)
        ensureFactorStats(spec, self)

        ADS_Maintenance.loadLog(self, savegame.xmlFile, key)

        -- Fill defaults
        if spec.serviceLevel == nil then spec.serviceLevel = spec.baseServiceLevel end
        if spec.conditionLevel == nil then spec.conditionLevel = spec.baseConditionLevel end
        ADS_Maintenance.normalizeState(self)
        if spec.aiWorkerPid == nil then
            spec.aiWorkerPid = {
                integral = 0,
                lastError = 0,
                filteredStress = 0,
                currentReduction = 0,
                baseCruiseSpeed = nil,
                applyTimer = 0,
                lastAppliedSpeed = nil
            }
        end
        self:updateConditionLevel()
    else
        spec.realOperatingTime = currentOperatingTime
    end

    if (spec.realOperatingTime == nil or spec.realOperatingTime <= 0) and currentOperatingTime > 0 then
        spec.realOperatingTime = currentOperatingTime
    end

    spec.isUnderRoof = self:isUnderRoof()

    -- Sounds Loading
    local xmlSoundFile = loadXMLFile("ads_sounds", AdvancedDamageSystem.modDirectory .. "sounds/ads_sounds.xml")
    if spec.samples == nil then
        spec.samples = {}
    end
    
    if xmlSoundFile ~= nil then
        local soundManager = g_soundManager
        local modDir = AdvancedDamageSystem.modDirectory
        local root = self.rootNode
        local i3d = self.i3dMappings
        
        spec.samples.starter = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "starter", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.starterCranking = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "starterCranking", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.starterCrankingEnd = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "starterCrankingEnd", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.alarm = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "alarm", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.warning = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "warning", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.transmissionShiftFailed1 = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "transmissionShiftFailed1", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.transmissionShiftFailed2 = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "transmissionShiftFailed2", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.transmissionShiftFailed3 = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "transmissionShiftFailed3", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.brakes1 = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "brakes1", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.brakes2 = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "brakes2", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.brakes3 = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "brakes3", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.turboWhistle = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "turboWhistle", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.fanNoice = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "fanNoice", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.wheelHubBearingNoise = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "wheelHubBearingNoise", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.vibrationNoice = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "vibrationNoice", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.wheelSeizureGrind = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "wheelSeizureGrind", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.gearDisengage1 = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "gearDisengage1", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.engineKnocking = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "engineKnocking", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.valveTrainNoise = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "valveTrainNoise", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        spec.samples.inspection = soundManager:loadSampleFromXML(xmlSoundFile, "sounds", "inspection", modDir, root, 1, AudioGroup.VEHICLE, i3d, self)
        delete(xmlSoundFile)
    else
        log_dbg("ERROR: AdvancedDamageSystem - Could not load ads_sounds.xml")
    end

    ADS_Thermal.finalizeLoadedState(self)

    spec.isElectricVehicle = getIsElectricVehicle(self)
    spec.hydraulicsMoveAlphaCache = {}

    local function resetIsMovingRecursive(vehicleObj, visited)
        if vehicleObj == nil or visited[vehicleObj] then
            return
        end
        visited[vehicleObj] = true

        if vehicleObj.spec_attacherJoints ~= nil then
            if vehicleObj.spec_attacherJoints.attacherJoints ~= nil then
                for _, jointDesc in pairs(vehicleObj.spec_attacherJoints.attacherJoints) do
                    if jointDesc ~= nil then
                        jointDesc.isMoving = false
                    end
                end
            end

            if vehicleObj.spec_attacherJoints.attachedImplements ~= nil then
                for _, implementData in pairs(vehicleObj.spec_attacherJoints.attachedImplements) do
                    if implementData ~= nil and implementData.object ~= nil then
                        resetIsMovingRecursive(implementData.object, visited)
                    end
                end
            end
        end
    end

    local function enableOrDisableSystems(vehicle)
        local spec = vehicle.spec_AdvancedDamageSystem
        for _, systemData in pairs(spec.systems) do
            -- disable engine for electric vehicles
            if systemData.name == AdvancedDamageSystem.SYSTEMS.ENGINE then
                if spec.isElectricVehicle then
                    systemData.enabled = false
                end
            -- disable transsmision for electric vehicles
            elseif systemData.name == AdvancedDamageSystem.SYSTEMS.TRANSMISSION then
                if spec.isElectricVehicle then
                    systemData.enabled = false
                end
            -- disable hydralic for trucks, cars, motorbikes
            elseif systemData.name == AdvancedDamageSystem.SYSTEMS.HYDRAULICS then
                local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
                local vtype = vehicle.type.name
                if storeItem.categoryName == "TRUCKS" or vtype == "car" or vtype == "carFillable" or vtype == "motorbike" then
                    systemData.enabled = false
                end
            -- disable cooling for trucks, cars, motorbikes
            elseif systemData.name == AdvancedDamageSystem.SYSTEMS.COOLING then
                if spec.isElectricVehicle then
                    systemData.enabled = false
                end
            -- electrical is  applicable for all vehicles
            elseif systemData.name == AdvancedDamageSystem.SYSTEMS.ELECTRICAL then
            -- chassis is applicable for all vehicles
            elseif systemData.name == AdvancedDamageSystem.SYSTEMS.CHASSIS  then
            --- disable fuel system for electric vehicles
            elseif systemData.name == AdvancedDamageSystem.SYSTEMS.FUEL then
                if spec.isElectricVehicle then
                    systemData.enabled = false
                end
            --- disables workprocess systems for tractors, cars etc.
            elseif systemData.name == AdvancedDamageSystem.SYSTEMS.WORKPROCESS then
                local vtype = vehicle.type.name
                if  vtype ~= 'combineDrivable' and
                    vtype ~= 'combineCutter' and 
                    vtype ~= 'combineCutterFruitPreparer' and -- add to yield sensor breakdown and test
                    vtype ~= 'cottonHarvester' and -- add to yield sensor breakdown and test
                    vtype ~= 'riceHarvester' and -- add to yield sensor breakdown and test
                    vtype ~= 'vineHarvester' then -- add to yield sensor breakdown and test

                        systemData.enabled = false
                        -- ricePlanter
                        -- balerDrivable
                        -- selfPropelledMower
                        -- woodHarvester
                end
            else
                systemData.enabled = true
            end
        end
    end

    local vtype = self.type.name
    spec.isExcludedFromPTOSharpAngleFactor = PTO_SHARP_ANGLE_EXCLUDED_TYPES[vtype] == true
    enableOrDisableSystems(self)
    ADS_Consumptables.finalizeLoadedState(self)
    resetIsMovingRecursive(self, {})

    --- for deneral wear and tear calculations
    spec._prevConditionLevel = self:getConditionLevel()

    --- for dirty-flag comparison
    --- [3] telemetry
    spec._lastSyncTelemetry_operatingTime = getSyncOperatingTime(self)
    spec._lastSyncTelemetry_realOperatingTime = spec.realOperatingTime
    spec._lastSyncTelemetry_fuelUsageRaw = spec._fuelUsageRaw
    spec._lastSyncTelemetry_motorLoad  = getSyncMotorLoad(self)
    spec._lastSyncTelemetry_dynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or 0
    ADS_Thermal.initializeSyncState(self)
    ADS_Electrical.initializeSyncState(self)
    ADS_Consumptables.initializeSyncState(self)
    --- [7] wear
    spec._lastSyncWear_serviceLevel = spec.serviceLevel
    spec._lastSyncWear_conditionLevel = spec.conditionLevel
    spec._lastSyncWear_systemsHash = computeSystemSyncHash(self)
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
--                        EVENTS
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

    -- ADS controls must never replace a conflicting base-game action event.
    -- This also protects clutch input for profiles that still bind full throttle to Left Shift.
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

        -- One composite event owns both the vanilla action and the ADS held-state tracking.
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
--                        UPDATE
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
    local defaultSystemWear = tonumber(ADS_Config.CORE.DEFAULT_SYSTEM_WEAR) or 0.01
    local configuredSystemWear = tonumber(ADS_Config.CORE.BASE_SYSTEMS_WEAR)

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


local function initializeVehicleConditionFromVanillaPrice(vehicle, resetBreakdowns)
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
            local defaultSystemWear = math.max(tonumber(ADS_Config.CORE.DEFAULT_SYSTEM_WEAR) or 0.01, 0.000001)
            local configuredSystemWear = math.max(tonumber(ADS_Config.CORE.BASE_SYSTEMS_WEAR) or defaultSystemWear, 0.000001)
            local lifespanRatio = defaultSystemWear / configuredSystemWear
            ADS_Breakdowns.resetInitialUsedVehicleBreakdowns(vehicle, operatingHours / lifespanRatio)
        else
            vehicle:removeBreakdown()
        end
    end

    return true, targetCondition
end

local UEY_PRICE_RANDOM_MIN = 0.88
local UEY_PRICE_RANDOM_MAX = 1.12
local UEY_BARTER_FACTOR_MIN = 0.70
local UEY_BARTER_FACTOR_MAX = 0.95
local UEY_SERVICE_BASELINE_VERSION = 1
local UEY_AGE_RELATED_QUALITY = "AGE_RELATED_ADS"
local UEY_AGE_REFERENCE_YEAR = 2025
local UEY_AGE_MAX_YEARS = 75
local UEY_AGE_MIN_HOURS_PER_YEAR = 0.5
local UEY_AGE_MAX_HOURS_PER_YEAR = 4.5
local UEY_AGE_MAX_REFERENCE_HOURS = 400
local UEY_AGE_CURRENT_YEAR_MIN_HOURS = 0.2
local UEY_AGE_CURRENT_YEAR_MAX_HOURS = 1.0
local UEY_HOURS_CONDITION_MIN = 0.15
local UEY_HOURS_CONDITION_MAX_REFERENCE_HOURS = 300
local UEY_HOURS_CONDITION_CURVE = 0.01137721391157685
local UEY_HOURS_CONDITION_END_VALUE = math.exp(
    -UEY_HOURS_CONDITION_CURVE * UEY_HOURS_CONDITION_MAX_REFERENCE_HOURS
)
local RED_TAPE_BASE_MIN_HOURS = 5
local RED_TAPE_BASE_MAX_HOURS = 15
local RED_TAPE_REFERENCE_LIFESPAN = 100

local function getUEYCenteredRandom(amplitude)
    local triangularRandom = (math.random() + math.random()) * 0.5
    return (triangularRandom - 0.5) * 2 * amplitude
end

local function getUEYConditionFromReferenceHours(referenceHours)
    local hours = math.max(tonumber(referenceHours) or 0, 0)
    if hours >= UEY_HOURS_CONDITION_MAX_REFERENCE_HOURS then
        return UEY_HOURS_CONDITION_MIN
    end

    local normalizedExponential = (
        math.exp(-UEY_HOURS_CONDITION_CURVE * hours)
        - UEY_HOURS_CONDITION_END_VALUE
    ) / (1 - UEY_HOURS_CONDITION_END_VALUE)

    return math.clamp(
        UEY_HOURS_CONDITION_MIN
            + (1 - UEY_HOURS_CONDITION_MIN) * normalizedExponential,
        UEY_HOURS_CONDITION_MIN,
        1
    )
end

local function getADSLifespanScale()
    local defaultSystemWear = math.max(
        tonumber(ADS_Config.CORE.DEFAULT_SYSTEM_WEAR) or 0.01,
        0.000001
    )
    local configuredSystemWear = math.max(
        tonumber(ADS_Config.CORE.BASE_SYSTEMS_WEAR) or defaultSystemWear,
        0.000001
    )
    return defaultSystemWear / configuredSystemWear
end

local function initializeSystemsFromReferenceHours(vehicle, referenceHours)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return nil
    end

    local targetCondition = getUEYConditionFromReferenceHours(referenceHours)
    for _, systemData in pairs(spec.systems or {}) do
        if type(systemData) == "table" then
            local randomFactor = math.random() * 0.2 + 0.9
            systemData.condition = math.clamp(
                UEY_HOURS_CONDITION_MIN
                    + (targetCondition - UEY_HOURS_CONDITION_MIN) * randomFactor,
                UEY_HOURS_CONDITION_MIN,
                1
            )
            systemData.stress = 0
            systemData.persistentWearRateState = 0
        end
    end

    vehicle:updateConditionLevel()
    return targetCondition
end

local function getUEYModelAgeMonths(storeItem)
    if storeItem == nil then
        return nil, nil
    end

    pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
    local modelYear = storeItem.specs ~= nil and tonumber(storeItem.specs.year) or nil
    if modelYear == nil or modelYear ~= modelYear or modelYear < 1800 or modelYear > 3000 then
        return nil, nil
    end

    modelYear = math.floor(modelYear + 0.5)
    local ageYears = math.clamp(UEY_AGE_REFERENCE_YEAR - modelYear, 0, UEY_AGE_MAX_YEARS)
    return math.floor(ageYears * 12), modelYear
end

local function applyUEYModelAgeToVehicle(vehicle, item, storeItem)
    if vehicle == nil or item == nil then
        return false, false
    end

    storeItem = storeItem or (
        g_storeManager ~= nil
        and g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        or nil
    )
    local modelAgeMonths, modelYear = getUEYModelAgeMonths(storeItem)
    if modelAgeMonths == nil then
        return false, false
    end

    local itemAge = math.max(math.floor(tonumber(item.age) or 0), 0)
    local currentVehicleAge = math.max(math.floor(tonumber(vehicle.age) or 0), 0)
    local isLegacyUnappliedAge = itemAge == modelAgeMonths and currentVehicleAge == 0
    local isAgeRelatedItem = item.adsAgeRelatedProfile == true or isLegacyUnappliedAge
    if not isAgeRelatedItem then
        return false, false
    end

    local ageChanged = itemAge ~= modelAgeMonths or currentVehicleAge ~= modelAgeMonths
    item.adsAgeRelatedProfile = true
    item.age = modelAgeMonths
    vehicle.age = modelAgeMonths

    if ageChanged then
        log_dbg(string.format(
            "[UEY][%s] Applied model age to '%s': modelYear=%d vehicleAgeMonths=%d priceAgeMonths=0",
            UEY_AGE_RELATED_QUALITY,
            vehicle:getFullName(),
            modelYear,
            modelAgeMonths
        ))
    end
    return true, ageChanged
end

--- Apply the ADS age-related quality profile to a freshly generated UEY item.
--- UEY first creates a valid MEDIUM item. This function only replaces its age,
--- hours, condition and price when Vehicle Years supplied a usable model year.
function AdvancedDamageSystem.applyUEYAgeRelatedProfile(inventory, item)
    if item == nil
            or inventory == nil
            or inventory.config == nil
            or inventory.config.quality ~= UEY_AGE_RELATED_QUALITY
            or g_storeManager == nil then
        return false
    end

    local storeItem = g_storeManager:getItemByXMLFilename(item.xmlFilename)
    if storeItem == nil then
        log_dbg(string.format(
            "[UEY][%s] Keeping MEDIUM fallback for '%s': store item was not found",
            UEY_AGE_RELATED_QUALITY,
            tostring(item.xmlFilename)
        ))
        return false
    end

    pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
    local modelYear = storeItem.specs ~= nil and tonumber(storeItem.specs.year) or nil
    if modelYear == nil or modelYear ~= modelYear or modelYear < 1800 or modelYear > 3000 then
        log_dbg(string.format(
            "[UEY][%s] Keeping MEDIUM fallback for '%s': Vehicle Years model year is unavailable or invalid (%s)",
            UEY_AGE_RELATED_QUALITY,
            tostring(storeItem.name or item.xmlFilename),
            tostring(modelYear)
        ))
        return false
    end
    modelYear = math.floor(modelYear + 0.5)

    local configurations = item.configurations or {}
    local configuredPrice = tonumber(StoreItemUtil.getDefaultPrice(storeItem, configurations))
        or tonumber(storeItem.price)
        or 0
    if configuredPrice <= 0 then
        log_dbg(string.format(
            "[UEY][%s] Keeping MEDIUM fallback for '%s': configured price is invalid",
            UEY_AGE_RELATED_QUALITY,
            tostring(storeItem.name or item.xmlFilename)
        ))
        return false
    end

    local oldAge = math.max(tonumber(item.age) or 1, 1)
    local oldOperatingTime = math.max(tonumber(item.operatingTime) or 0, 0)
    local oldHours = oldOperatingTime / (60 * 60 * 1000)
    local oldDamage = math.clamp(tonumber(item.damage) or 0, 0, 1)
    local oldWear = math.clamp(tonumber(item.wear) or 0, 0, 1)
    local oldPrice = math.max(tonumber(item.price) or 1, 1)
    local oldMinPrice = math.clamp(tonumber(item.minPrice) or oldPrice, 1, oldPrice)

    local oldRepairPrice = 0
    local oldRepaintPrice = 0
    if Wearable ~= nil then
        oldRepairPrice = math.max(tonumber(Wearable.calculateRepairPrice(configuredPrice, oldDamage)) or 0, 0)
        oldRepaintPrice = math.max(tonumber(Wearable.calculateRepaintPrice(configuredPrice, oldWear)) or 0, 0)
    end

    local oldBasePrice = configuredPrice
    if Vehicle ~= nil and Vehicle.calculateSellPrice ~= nil then
        oldBasePrice = Vehicle.calculateSellPrice(
            storeItem,
            0,
            oldOperatingTime,
            configuredPrice,
            oldRepairPrice,
            oldRepaintPrice
        )
    end
    oldBasePrice = math.max(tonumber(oldBasePrice) or configuredPrice, 1)

    -- Keep exactly the random market variation and barter range already rolled
    -- by UEY. Only the deterministic base value is replaced.
    local priceRandomFactor = math.clamp(
        oldPrice / oldBasePrice,
        UEY_PRICE_RANDOM_MIN,
        UEY_PRICE_RANDOM_MAX
    )
    local barterFactor = math.clamp(
        oldMinPrice / oldPrice,
        UEY_BARTER_FACTOR_MIN,
        UEY_BARTER_FACTOR_MAX
    )

    local ageYears = math.clamp(UEY_AGE_REFERENCE_YEAR - modelYear, 0, UEY_AGE_MAX_YEARS)
    local centeredRoll = (math.random() + math.random()) * 0.5
    local hoursPerYear = UEY_AGE_MIN_HOURS_PER_YEAR
        + centeredRoll * (UEY_AGE_MAX_HOURS_PER_YEAR - UEY_AGE_MIN_HOURS_PER_YEAR)

    local referenceHours
    if ageYears <= 0 then
        referenceHours = UEY_AGE_CURRENT_YEAR_MIN_HOURS
            + math.random() * (UEY_AGE_CURRENT_YEAR_MAX_HOURS - UEY_AGE_CURRENT_YEAR_MIN_HOURS)
    else
        referenceHours = math.min(ageYears * hoursPerYear, UEY_AGE_MAX_REFERENCE_HOURS)
    end

    local usageRatio = math.clamp(referenceHours / UEY_AGE_MAX_REFERENCE_HOURS, 0, 1)
    local ageRatio = math.clamp(ageYears / UEY_AGE_MAX_YEARS, 0, 1)
    local damage = math.clamp(
        0.015 + usageRatio * 0.50 + ageRatio * 0.12 + getUEYCenteredRandom(0.08),
        0,
        0.75
    )
    local wear = math.clamp(
        0.01 + usageRatio * 0.68 + ageRatio * 0.18 + getUEYCenteredRandom(0.12),
        0,
        1
    )

    local age = math.floor(ageYears * 12)
    local operatingTime = referenceHours * 60 * 60 * 1000
    local numOwners = math.max(1, math.floor(referenceHours / 25) + math.random(-1, 1))

    local repairPrice = 0
    local repaintPrice = 0
    if Wearable ~= nil then
        repairPrice = math.max(tonumber(Wearable.calculateRepairPrice(configuredPrice, damage)) or 0, 0)
        repaintPrice = math.max(tonumber(Wearable.calculateRepaintPrice(configuredPrice, wear)) or 0, 0)
    end

    local newBasePrice = configuredPrice
    if Vehicle ~= nil and Vehicle.calculateSellPrice ~= nil then
        newBasePrice = Vehicle.calculateSellPrice(
            storeItem,
            0,
            operatingTime,
            configuredPrice,
            repairPrice,
            repaintPrice
        )
    end
    newBasePrice = math.max(tonumber(newBasePrice) or configuredPrice, 1)

    local newPrice = math.max(1, math.floor(newBasePrice * priceRandomFactor))
    local newMinPrice = math.max(1, math.floor(newPrice * barterFactor))

    item.age = age
    item.operatingTime = operatingTime
    item.damage = damage
    item.wear = wear
    item.numOwners = numOwners
    item.price = newPrice
    item.minPrice = math.min(newMinPrice, newPrice)
    item.adsAgeRelatedProfile = true

    log_dbg(string.format(
        "[UEY][%s] '%s': modelYear=%d ageYears=%.2f centeredRoll=%.4f hoursPerYear=%.3f referenceHours=%.3f damage=%.4f wear=%.4f owners=%d",
        UEY_AGE_RELATED_QUALITY,
        tostring(storeItem.name or item.xmlFilename),
        modelYear,
        ageYears,
        centeredRoll,
        hoursPerYear,
        referenceHours,
        damage,
        wear,
        numOwners
    ))
    log_dbg(string.format(
        "[UEY][%s] Price '%s': configured=%.2f oldItemAge=%d priceAge=0 oldHours=%.3f oldBase=%.2f oldPrice=%.2f oldMin=%.2f priceFactor=%.6f barterFactor=%.6f vehicleAge=%d newHours=%.3f repair=%.2f repaint=%.2f newBase=%.2f newPrice=%d newMin=%d",
        UEY_AGE_RELATED_QUALITY,
        tostring(storeItem.name or item.xmlFilename),
        configuredPrice,
        oldAge,
        oldHours,
        oldBasePrice,
        oldPrice,
        oldMinPrice,
        priceRandomFactor,
        barterFactor,
        age,
        referenceHours,
        repairPrice,
        repaintPrice,
        newBasePrice,
        newPrice,
        item.minPrice
    ))
    return true
end

local function setUEYBatteryFullyCharged(vehicle, reason)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or spec == nil or not vehicle.isServer then
        return false
    end

    local success, effectiveCapacityAh, batteryHealth = ADS_Electrical.setFullyCharged(vehicle)
    if not success then
        return false
    end

    log_dbg(string.format(
        "[UEY] Battery charged '%s': reason=%s soc=%.4f chargeAh=%.4f effectiveCapacityAh=%.4f health=%.4f",
        vehicle:getFullName(),
        tostring(reason or "INITIALIZATION"),
        spec.batterySoc,
        spec.batteryChargeAh,
        effectiveCapacityAh,
        batteryHealth
    ))
    return true
end

local function resetUEYServiceBaseline(vehicle, reason)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or spec == nil or not vehicle.isServer then
        return false
    end

    local initialEntry = ADS_Maintenance.resetLogWithBaseline(vehicle)
    if initialEntry == nil then
        return false
    end

    spec.ueyServiceBaselineVersion = UEY_SERVICE_BASELINE_VERSION

    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)
    ADS_LogEntrySyncEvent.replaceOnClients(vehicle, initialEntry)

    local hoursSinceMaintenance = vehicle:getHoursSinceLastMaintenance()
    local maintenanceInterval = vehicle:getMaintenanceInterval()
    local intervalRatio = maintenanceInterval > 0 and hoursSinceMaintenance / maintenanceInterval or 0
    log_dbg(string.format(
        "[UEY] Service baseline '%s': reason=%s service=%.4f operatingHours=%.3f hoursSinceMaintenance=%.3f interval=%.3f ratio=%.4f version=%d",
        vehicle:getFullName(),
        tostring(reason or "INITIALIZATION"),
        tonumber(spec.serviceLevel) or 1,
        (tonumber(spec.realOperatingTime) or 0) / (60 * 60 * 1000),
        hoursSinceMaintenance,
        maintenanceInterval,
        intervalRatio,
        spec.ueyServiceBaselineVersion
    ))
    return true
end

local function resetRedTapeServiceBaseline(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or spec == nil or not vehicle.isServer then
        return false
    end

    local initialEntry = ADS_Maintenance.resetLogWithBaseline(vehicle)
    if initialEntry == nil then
        return false
    end

    if vehicle.getIsSynchronized ~= nil and vehicle:getIsSynchronized() then
        ADS_LogEntrySyncEvent.replaceOnClients(vehicle, initialEntry)
    end
    return true
end

local function getRedTapeOperatingHoursRange(lifespanScale)
    local scale = math.max(tonumber(lifespanScale) or 1, 0.000001)
    local minHours = RED_TAPE_BASE_MIN_HOURS * scale
        + RED_TAPE_BASE_MIN_HOURS * math.max(scale - 1, 0)
    local maxHours = RED_TAPE_BASE_MAX_HOURS * scale
    return math.min(minHours, maxHours), math.max(minHours, maxHours)
end

local function hasInitializedADSCondition(spec)
    local baseCondition = tonumber(spec.baseConditionLevel) or 1
    if math.abs((tonumber(spec.conditionLevel) or baseCondition) - baseCondition) > 0.0001 then
        return true
    end

    for _, systemData in pairs(spec.systems or {}) do
        if type(systemData) == "table"
                and math.abs((tonumber(systemData.condition) or 1) - 1) > 0.0001 then
            return true
        end
    end
    return false
end

--- Initialize one temporary vehicle supplied by a RedTape scheme.
--- Randomness and all authoritative state changes are server-only.
function AdvancedDamageSystem.initializeRedTapeVehicle(vehicle, scheme, allowLoadedStateMigration)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil
            or spec == nil
            or spec.redTapeInitialized == true
            or not vehicle.isServer
            or vehicle:getIsADSExcluded() then
        return false
    end

    local activeScheme = scheme or AdvancedDamageSystem.getRedTapeScheme(vehicle)
    if activeScheme == nil then
        return false
    end
    if type(activeScheme.isSchemeVehicle) == "function"
            and not activeScheme:isSchemeVehicle(vehicle) then
        return false
    end

    local lifespanScale = getADSLifespanScale()
    local currentOperatingTime = math.max(tonumber(
        vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or vehicle.operatingTime
    ) or 0, 0)

    -- Do not overwrite a meaningful ADS history from an ongoing legacy scheme.
    -- The metadata is still recorded so the vehicle will not be reconsidered.
    if allowLoadedStateMigration == true
            and spec._hasLoadedADSState == true
            and hasInitializedADSCondition(spec) then
        spec.redTapeInitialized = true
        spec.redTapeReferenceOperatingTime = currentOperatingTime / lifespanScale
        spec.redTapeLifespanScale = lifespanScale
        log_dbg(string.format(
            "[RedTape] Preserved loaded ADS state for '%s': actualHours=%.3f referenceHours=%.3f lifespanScale=%.4f.",
            vehicle:getFullName(),
            currentOperatingTime / (60 * 60 * 1000),
            spec.redTapeReferenceOperatingTime / (60 * 60 * 1000),
            lifespanScale
        ))
        return false
    end

    local minHours, maxHours = getRedTapeOperatingHoursRange(lifespanScale)
    local actualOperatingHours
    if allowLoadedStateMigration == true and currentOperatingTime > 1000 then
        actualOperatingHours = currentOperatingTime / (60 * 60 * 1000)
    else
        actualOperatingHours = minHours + math.random() * (maxHours - minHours)
    end

    local actualOperatingTime = actualOperatingHours * 60 * 60 * 1000
    local referenceOperatingTime = actualOperatingTime / lifespanScale
    local referenceOperatingHours = referenceOperatingTime / (60 * 60 * 1000)

    local previousOperatingTimeWritePermission = spec._allowAdsOperatingTimeWrite
    spec._allowAdsOperatingTimeWrite = true
    vehicle:setOperatingTime(actualOperatingTime, false)
    spec._allowAdsOperatingTimeWrite = previousOperatingTimeWritePermission
    spec.realOperatingTime = actualOperatingTime

    spec.redTapeInitialized = true
    spec.redTapeReferenceOperatingTime = referenceOperatingTime
    spec.redTapeLifespanScale = lifespanScale
    spec.reliability, spec.maintainability = AdvancedDamageSystem.getBrandReliability(vehicle)

    local targetCondition = initializeSystemsFromReferenceHours(vehicle, referenceOperatingHours)
    vehicle:setDamageAmount(0.0, true)
    spec._prevConditionLevel = spec.conditionLevel
    vehicle:recalculateAndApplyEffects()
    vehicle:recalculateAndApplyIndicators()
    resetRedTapeServiceBaseline(vehicle)

    markTelemetryDirty(vehicle, spec)
    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)

    log_dbg(string.format(
        "[RedTape] Initialized '%s': scheme=%s lifespan=%.1fh range=%.3f-%.3fh actualHours=%.3f referenceHours=%.3f targetCondition=%.4f actualCondition=%.4f.",
        vehicle:getFullName(),
        tostring(activeScheme.schemeIndex or activeScheme.id or "unknown"),
        RED_TAPE_REFERENCE_LIFESPAN * lifespanScale,
        minHours,
        maxHours,
        actualOperatingHours,
        referenceOperatingHours,
        tonumber(targetCondition) or 1,
        tonumber(spec.conditionLevel) or 1
    ))
    return true, targetCondition
end

local function initializeUEYVehicle(vehicle, item)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or spec == nil or item == nil or spec.UEYItem == true or not vehicle.isServer then
        return false
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        log_dbg("[UEY] Initialization skipped: store item not found for", vehicle:getFullName())
        return false
    end

    pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
    if storeItem.specs ~= nil and storeItem.specs.year ~= nil and tonumber(storeItem.specs.year) ~= nil then
        spec.year = tonumber(storeItem.specs.year)
    end
    spec.reliability, spec.maintainability = AdvancedDamageSystem.getBrandReliability(vehicle)

    local configurations = item.configurations or vehicle.configurations or {}
    local configuredPrice = tonumber(StoreItemUtil.getDefaultPrice(storeItem, configurations))
    if configuredPrice == nil or configuredPrice <= 0 then
        configuredPrice = tonumber(vehicle:getPrice()) or tonumber(storeItem.price) or 0
    end
    if configuredPrice <= 0 then
        log_dbg("[UEY] Initialization skipped: configured price is invalid for", vehicle:getFullName())
        return false
    end

    applyUEYModelAgeToVehicle(vehicle, item, storeItem)
    local referenceOperatingTime = math.max(tonumber(item.operatingTime) or 0, 0)
    local referenceOperatingHours = referenceOperatingTime / (60 * 60 * 1000)
    local vehicleAge = math.max(tonumber(vehicle.age) or tonumber(item.age) or 0, 0)
    local priceAge = 0
    local damage = math.clamp(tonumber(item.damage) or 0, 0, 1)
    local wear = math.clamp(tonumber(item.wear) or 0, 0, 1)
    local originalPrice = math.max(tonumber(item.price) or 1, 1)
    local originalMinPrice = math.clamp(tonumber(item.minPrice) or originalPrice, 1, originalPrice)

    local repairPrice = 0
    local repaintPrice = 0
    if Wearable ~= nil then
        repairPrice = math.max(tonumber(Wearable.calculateRepairPrice(configuredPrice, damage)) or 0, 0)
        repaintPrice = math.max(tonumber(Wearable.calculateRepaintPrice(configuredPrice, wear)) or 0, 0)
    end

    local ueyBasePrice = configuredPrice
    if Vehicle ~= nil and Vehicle.calculateSellPrice ~= nil then
        ueyBasePrice = Vehicle.calculateSellPrice(
            storeItem,
            priceAge,
            referenceOperatingTime,
            configuredPrice,
            repairPrice,
            repaintPrice
        )
    end
    ueyBasePrice = math.max(tonumber(ueyBasePrice) or configuredPrice, 1)

    local rawPriceRandomFactor = originalPrice / ueyBasePrice
    local priceRandomFactor = math.clamp(rawPriceRandomFactor, UEY_PRICE_RANDOM_MIN, UEY_PRICE_RANDOM_MAX)
    local rawBarterFactor = originalMinPrice / originalPrice
    local barterFactor = math.clamp(rawBarterFactor, UEY_BARTER_FACTOR_MIN, UEY_BARTER_FACTOR_MAX)

    local lifespanScale = getADSLifespanScale()
    local scaledOperatingTime = referenceOperatingTime * lifespanScale

    spec.UEYItem = true
    spec.ueyReferenceOperatingTime = referenceOperatingTime
    spec.ueyLifespanScale = lifespanScale
    spec.ueyInitialRepairPrice = repairPrice

    item.operatingTime = scaledOperatingTime
    local previousOperatingTimeWritePermission = spec._allowAdsOperatingTimeWrite
    spec._allowAdsOperatingTimeWrite = true
    vehicle:setOperatingTime(scaledOperatingTime, false)
    spec._allowAdsOperatingTimeWrite = previousOperatingTimeWritePermission
    spec.realOperatingTime = scaledOperatingTime

    local targetCondition = initializeSystemsFromReferenceHours(vehicle, referenceOperatingHours)
    spec.serviceLevel = math.clamp(1 - damage, 0.001, 1.0)
    vehicle:setDamageAmount(0.0, true)
    local breakdownChance = ADS_Breakdowns.resetInitialUsedVehicleBreakdowns(vehicle, referenceOperatingHours)
    setUEYBatteryFullyCharged(vehicle, "INITIALIZATION")
    resetUEYServiceBaseline(vehicle, "INITIALIZATION")

    local adsBasePrice = math.max(tonumber(vehicle:getSellPrice()) or 1, 1)
    local adsRepairPrice = 0
    local breakdownSummary = "none"
    if ADS_Config.DEBUG then
        adsRepairPrice = math.max(tonumber(vehicle:getServicePrice(
            AdvancedDamageSystem.STATUS.REPAIR,
            AdvancedDamageSystem.REPAIR_TYPES.MEDIUM,
            AdvancedDamageSystem.PART_TYPES.OEM,
            false,
            AdvancedDamageSystem.WORKSHOP.DEALER,
            true
        )) or 0, 0)

        local breakdownIds = {}
        for breakdownId, _ in pairs(spec.activeBreakdowns or {}) do
            breakdownIds[#breakdownIds + 1] = tostring(breakdownId)
        end
        table.sort(breakdownIds)
        if #breakdownIds > 0 then
            breakdownSummary = table.concat(breakdownIds, ",")
        end
    end

    local rawADSPrice = math.max(math.floor(adsBasePrice * priceRandomFactor), 1)
    local rawADSMinPrice = math.max(math.floor(adsBasePrice * priceRandomFactor * barterFactor), 1)

    local directSellMultiplier = 1
    if EconomyManager ~= nil then
        directSellMultiplier = math.max(tonumber(EconomyManager.DIRECT_SELL_MULTIPLIER) or 1, 0)
    end
    local actualVehiclePrice = math.max(tonumber(vehicle:getPrice()) or configuredPrice, 1)
    local immediateShopPrice = math.min(
        math.floor(adsBasePrice * directSellMultiplier),
        math.floor(actualVehiclePrice)
    )
    immediateShopPrice = math.max(immediateShopPrice, 1)

    -- Preserve UEY's original pricing behaviour. UEY deliberately bases its
    -- asking and barter prices on the regular sell price, while a subsequent
    -- direct shop sale receives the vanilla 1.1 multiplier. ADS therefore does
    -- not raise the lot price to prevent immediate resale profit.
    local newPrice = math.max(rawADSPrice, 1)
    local newMinPrice = math.clamp(rawADSMinPrice, 1, newPrice)
    local immediateResaleDifference = immediateShopPrice - newMinPrice

    item.price = newPrice
    item.minPrice = newMinPrice

    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)
    ADS_UEYItemSyncEvent.sendToClients(vehicle, item)

    log_dbg(string.format(
        "[UEY] Initialized '%s': referenceHours=%.3f scaledHours=%.3f lifespanScale=%.4f vehicleAge=%.2f priceAge=%d damage=%.4f wear=%.4f",
        vehicle:getFullName(),
        referenceOperatingHours,
        scaledOperatingTime / (60 * 60 * 1000),
        lifespanScale,
        vehicleAge,
        priceAge,
        damage,
        wear
    ))
    log_dbg(string.format(
        "[UEY] Vanilla pricing: configured=%.2f repair=%.2f repaint=%.2f base=%.2f originalPrice=%.2f originalMin=%.2f priceFactor=%.6f(raw %.6f) barterFactor=%.6f(raw %.6f)",
        configuredPrice,
        repairPrice,
        repaintPrice,
        ueyBasePrice,
        originalPrice,
        originalMinPrice,
        priceRandomFactor,
        rawPriceRandomFactor,
        barterFactor,
        rawBarterFactor
    ))
    log_dbg(string.format(
        "[UEY] ADS pricing: conditionSourceHours=%.3f targetCondition=%.4f actualCondition=%.4f breakdownChance=%.4f breakdowns=%s adsRepair=%.2f adsBase=%.2f directSell=%.2f rawPrice=%d rawMin=%d finalPrice=%d finalMin=%d immediateResaleDifference=%.2f immediateResaleProfitPossible=%s",
        referenceOperatingHours,
        targetCondition,
        tonumber(spec.conditionLevel) or 0,
        breakdownChance,
        breakdownSummary,
        adsRepairPrice,
        adsBasePrice,
        immediateShopPrice,
        rawADSPrice,
        rawADSMinPrice,
        newPrice,
        newMinPrice,
        immediateResaleDifference,
        tostring(immediateResaleDifference > 0)
    ))

    return true, targetCondition
end

--- Initialize a generated UEY lot after UEY has attached its vehicle-to-item marker.
--- A loaded ADS state means this can be a player-sold vehicle or a legacy lot, so
--- it is deliberately left untouched unless the UEY initialization flag is present.
function AdvancedDamageSystem.initializeUEYItem(vehicle, item)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or spec == nil or item == nil or not vehicle.isServer then
        return false
    end

    if spec.UEYItem == true then
        local _, ageChanged = applyUEYModelAgeToVehicle(vehicle, item)
        setUEYBatteryFullyCharged(vehicle, "LOT_LOAD")
        if ageChanged then
            ADS_UEYItemSyncEvent.sendToClients(vehicle, item)
        end
        if (tonumber(spec.ueyServiceBaselineVersion) or 0) < UEY_SERVICE_BASELINE_VERSION then
            return resetUEYServiceBaseline(vehicle, "LEGACY_MIGRATION")
        end
        return false
    end

    local itemOperatingTime = math.max(tonumber(item.operatingTime) or 0, 0)
    local vehicleOperatingTime = math.max(tonumber(
        vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or vehicle.operatingTime
    ) or 0, 0)
    local hasBlockedLegacyUEYHours = spec._hasLoadedADSState
        and itemOperatingTime > 1000
        and vehicleOperatingTime <= 1000
        and math.abs((tonumber(spec.conditionLevel) or 1) - (tonumber(spec.baseConditionLevel) or 1)) < 0.0001
    local hasLegacyGeneratedUEYState = spec._hasLoadedADSState
        and spec.isExcludedByDefault ~= true
        and itemOperatingTime > 1000
        and math.max(tonumber(item.damage) or 0, 0) > 0.000001
        and (tonumber(spec.serviceLevel) or 1) > 0.95

    if spec._hasLoadedADSState and not hasBlockedLegacyUEYHours and not hasLegacyGeneratedUEYState then
        log_dbg(string.format(
            "[UEY] Skipped special initialization for '%s': existing ADS state was loaded (player-sold or legacy yard vehicle).",
            vehicle:getFullName()
        ))
        return false
    end

    if hasBlockedLegacyUEYHours then
        log_dbg(string.format(
            "[UEY] Recovering previously blocked UEY hours for '%s': vehicle=%.3fh item=%.3fh.",
            vehicle:getFullName(),
            vehicleOperatingTime / (60 * 60 * 1000),
            itemOperatingTime / (60 * 60 * 1000)
        ))
    elseif hasLegacyGeneratedUEYState then
        log_dbg(string.format(
            "[UEY] Migrating legacy generated lot '%s': referenceHours=%.3f damage=%.4f savedService=%.4f.",
            vehicle:getFullName(),
            itemOperatingTime / (60 * 60 * 1000),
            math.max(tonumber(item.damage) or 0, 0),
            tonumber(spec.serviceLevel) or 1
        ))
    end

    return initializeUEYVehicle(vehicle, item)
end

local function registerVehicle(vehicle)
    if ADS_Main and ADS_Main.vehicles and ADS_Main.vehicles[vehicle.uniqueId] == nil then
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

        if (hasSupportedPropertyState and hasSupportedFarmOwner) or isShopConfigVehicle then

            local spec = vehicle.spec_AdvancedDamageSystem
            if spec == nil then return end

            log_dbg(" -> Registering vehicle in ADS_Main.vehicles list. ID:", vehicle.uniqueId)
            --- Registration in ADS_Main.vehicles
            ADS_Main.vehicles[vehicle.uniqueId] = vehicle
            ADS_Main.numVehicles = ADS_Main.numVehicles + 1

            --- Updating vehicle's year from Vehicle Years mod before used-item initialization.
            local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
            if storeItem ~= nil and storeItem.specs ~= nil and storeItem.specs.year ~= nil and tonumber(storeItem.specs.year) ~= nil then
                spec.year = tonumber(storeItem.specs.year)
            end

            --- Reliability affects ADS repair prices, so it must be known before UEY repricing.
            spec.reliability, spec.maintainability = AdvancedDamageSystem.getBrandReliability(vehicle)
    
            --- if first mod load or used vehicle
            if vehicle.isServer then
                    local redTapeScheme = nil
                    if VehiclePropertyState.MISSION ~= nil
                            and propertyState == VehiclePropertyState.MISSION then
                        redTapeScheme = AdvancedDamageSystem.getRedTapeScheme(vehicle)
                    end
                    local wasRedTapeInitialized = false
                    if redTapeScheme ~= nil and not spec.redTapeInitialized then
                        wasRedTapeInitialized = AdvancedDamageSystem.initializeRedTapeVehicle(
                            vehicle,
                            redTapeScheme,
                            true
                        )
                    end

                    local ueyItem = AdvancedDamageSystem.getUEYItem(vehicle)
                    local wasUEYInitialized = false
                    if ueyItem ~= nil and not spec.UEYItem then
                        wasUEYInitialized = AdvancedDamageSystem.initializeUEYItem(vehicle, ueyItem)
                    end

                    if not wasUEYInitialized
                            and not wasRedTapeInitialized
                            and redTapeScheme == nil
                            and not spec._hasLoadedADSState
                            and vehicle:getFormattedOperatingTime() > 0.01
                            and spec.conditionLevel == spec.baseConditionLevel then
                        -- Used vehicle logic
                        initializeVehicleConditionFromVanillaPrice(vehicle, true)
                    end

                    --- if first mod load and vehicle has no maintenance log, add initial entry with current condition and service levels
                    ADS_Maintenance.ensureBaselineLogEntry(vehicle)
            end

            local factorStats = ensureFactorStats(spec, vehicle)
            local currentOperatingHours = getVehicleOperatingHours(vehicle)
            for _, systemStats in pairs(factorStats) do
                if type(systemStats) == "table" then
                    local operatingHours = tonumber(systemStats.operatingHours)
                    if operatingHours == nil or operatingHours < 0 then
                        systemStats.operatingHours = currentOperatingHours
                    end
                end
            end
        end
    end
end





local function syncBlinkingWarning(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isClient then return end

    if ADS_Config.CORE ~= nil and ADS_Config.CORE.ENABLE_WARNING_MESSAGES == false then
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
                if spec.engineTemperature <= ADS_Config.CORE.ENGINE_FACTOR_DATA.COLD_MOTOR_TEMP_THRESHOLD and rpmLoad > 0.75 then
                    candidateMessage = 'ads_spec_cold_engine_message'
                elseif spec.engineTemperature >= ADS_Config.CORE.ENGINE_FACTOR_DATA.OVERHEAT_MOTOR_THRESHOLD + 5 and motorLoad > 0.3 then
                    candidateMessage = 'ads_spec_overheat_engine_message'
                end
            end

            if candidateMessage == nil and hasCVTTransmission(vehicle) then
                local transmissionTemperature = AdvancedDamageSystem.sanitizeNumber(spec.transmissionTemperature, 20, -80, 180)
                if transmissionTemperature >= ADS_Config.CORE.TRANSMISSION_FACTOR_DATA.OVERHEAT_TRANSMISSION_THRESHOLD + 5 and rpmLoad > 0.75 then
                    candidateMessage = 'ads_spec_overheat_transmission_message'
                end
            end
        end
    end

    --- Messages from breakdowns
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
    if spec == nil then return end

    -- Fuel consumption sync (same approach as DashboardLive):
    -- Server: capture raw lastFuelUsage every frame for dirty-flag network sync.
    if vehicle.isServer and vehicle.spec_motorized ~= nil then
        if vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() then
            spec._fuelUsageRaw = AdvancedDamageSystem.sanitizeNumber(vehicle.spec_motorized.lastFuelUsage, 0, 0, 10000)
        else
            spec._fuelUsageRaw = 0
        end
    end
    -- Dedicated client: inject synced raw value into spec_motorized.lastFuelUsage
    -- so Motorized's own fuelUsageBuffer picks it up every frame (identical to DashboardLive).
    if vehicle.isClient and not vehicle.isServer and vehicle.spec_motorized ~= nil then
        vehicle.spec_motorized.lastFuelUsage = AdvancedDamageSystem.sanitizeNumber(spec._fuelUsageRaw, 0, 0, 10000)
    end
    -- Display: always read Motorized's own smoothed value (identical to dashboard gauge).
    if vehicle.isClient and vehicle.spec_motorized ~= nil then
        spec.fuelUsage = AdvancedDamageSystem.sanitizeNumber(vehicle.spec_motorized.lastFuelUsageDisplay, 0, 0, 10000)
    end
end



local function syncTutorialMessages(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isClient or not ADS_Config.TUTORIAL_ENABLED then return end
    local messageData = ADS_Config.TUTORIAL_MESSAGES or {}
    --- hard start
    if spec.activeEffects ~= nil and spec.activeEffects.ENGINE_HARD_START_MODIFIER ~= nil then
        if vehicle:getIsMotorStarted() and not messageData.HARD_START then
            messageData.HARD_START = true
        end
    end

end

local function getSmoothedMotorLoad(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return end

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

function AdvancedDamageSystem:onUpdate(dt, ...)
    local spec = self.spec_AdvancedDamageSystem
    if self:getIsADSExcluded() then return end

    self:updateVehicleStateSnapshot(dt)
    AdvancedDamageSystem.updateStartButtonActionEvents(self)
    ADS_ThrottleControl.update(self)

    local updateDelay = ADS_Config.ON_UPDATE_DELAY
    spec.onUpdateTimer = spec.onUpdateTimer + dt

    if spec.onUpdateTimer < updateDelay then
        return
    end

    -- State-based callbacks must only evaluate the current state once. Discard
    -- missed sampling intervals instead of replaying them with stale data.
    spec.onUpdateTimer = spec.onUpdateTimer % updateDelay
    local updateDt = updateDelay

    --- Registration in ADS_Main.vehicles and first load checks.
    registerVehicle(self)

    --- Temperature smoothing
    self:getSmoothedTemperature(updateDt)

    --- Fuel consumption
    syncFuelConsumption(self)

    --- smoothedMotorLoad
    getSmoothedMotorLoad(self, updateDt)

    --- Checking for cold engine effect
    ADS_Breakdowns.syncColdEngineEffect(self)

    --- Checking for dead alternator or dead battery
    self:syncVoltageSagEffect(updateDt)

    --- Checking for airintake clogging
    ADS_Breakdowns.syncInsufficientAirSupplyEffect(self)

    --- Checking for dead battery if motor is off
    self:syncDeadBatteryEffect()
    
    --- Overheat protection for vehcile > 2000 year and engine failure from overheating for < 2000
    ADS_Breakdowns.syncOverheatProtection(self, updateDt)

    --- CVT addon breakdown sync
    ADS_Breakdowns.syncCVTaddonBreakdown(self)
    
    --- Blinking warning for currently controlled vehicle
    syncBlinkingWarning(self, updateDt)

    --- Side notifications for vehicles without players at the moment of the effect event
    ADS_Breakdowns.syncSideNotifications(self)

    --- Disable AI workers for critical effects
    ADS_Breakdowns.syncDisableAiWorkers(self)

    --- syncing tutorial messages
    syncTutorialMessages(self, updateDt)
    
    --- just in case, reset damage amount to 0 if it's not
    if self.isServer and self.getDamageAmount ~= nil and self:getDamageAmount() ~= 0 then self:setDamageAmount(0.0, true) end
    
    --- AI worker overload, temp control
    if ADS_Config.CORE.AI_OVERLOAD_AND_OVERHEAT_CONTROL then
        self:updateAiWorkerCruiseControl(updateDt)
    end

    --- Enables the thermal model for neutral vehicles on the map, should the player happen to use them
    if self.isServer and ADS_Main and ADS_Main.vehicles and ADS_Main.vehicles[self.uniqueId] == nil and self:getIsControlled() then
        self:updateThermalSystems(updateDt)
    end

    ADS_Breakdowns.updateActiveFunctions(self, updateDt)
end

function AdvancedDamageSystem:adsUpdate(dt, isWorkshopOpen)
    local spec = self.spec_AdvancedDamageSystem
    if self:getIsADSExcluded() then return end

    -- OP Time update for ADS vehicles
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

    if self:isUnderService() then
        self:processService(dt)
    else
        if self:getIsOperating() and self.propertyState ~= 4 then
            self:updateRadiatorClogging(dt)

            self:processBreakdowns(dt)
            self:tryTriggerBreakdown(dt)
        end

        -- consumpables
        self:updateEngineConsumables(dt)
        self:updateTransmissionHydraulicConsumables(dt)
        -- service
        self:updateServiceLevel(dt)
        -- systems
        self:updateEngineSystem(dt)
        self:updateTransmissionSystem(dt)
        self:updateHydraulicsSystem(dt)
        self:updateCoolingSystem(dt)
        self:updateElectricalSystem(dt)
        self:updateChassisSystem(dt)
        self:updateFuelSystem(dt)
        self:updateWorkProcessSystem(dt)
        -- condtition
        self:updateConditionLevel()
        -- general wear
        self:processGeneralWearBreakdown()
        -- lubtication level
        self:updateLubricationLevel(dt)
        --- Overload warnings / rolling avg stress
        ADS_Breakdowns.syncOverloadWarning(self, dt)
    end

    -- Raise dirty flags for changed data
    if self.isServer then
        ADS_Maintenance.markStateDirty(self)
        ADS_Maintenance.markContextDirty(self)
        markTelemetryDirty(self, spec)
        ADS_Thermal.markDirty(self)
        ADS_Electrical.markDirty(self)
        ADS_Consumptables.markDirty(self)
        markWearDirty(self, spec)
        ADS_Breakdowns.markDirty(self)
        ADS_Maintenance.markProgressDirty(self)
    end
end

-- ==========================================================
--                      VEHICLE STATE
-- ==========================================================

local function updateActiveDraftStats(vehicle)  -- calculates the current active draft demand from attached implements
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0, 0
    end

    local result = {
        maxForce = 0,
        effectiveForceCap = 0,
        count = 0
    }
    local visited = {}

    local function collectDraftStats(rootVehicle)
        if rootVehicle == nil or visited[rootVehicle] then
            return
        end

        visited[rootVehicle] = true

        local attachedImplements = rootVehicle.getAttachedImplements ~= nil and rootVehicle:getAttachedImplements() or nil
        if attachedImplements == nil then
            return
        end

        for _, implement in pairs(attachedImplements) do
            local object = implement ~= nil and implement.object or nil
            if object ~= nil and not visited[object] then
                local powerConsumer = object.spec_powerConsumer
                if powerConsumer ~= nil then
                    local maxForce = tonumber(powerConsumer.maxForce) or 0
                    local multiplier = object.getPowerMultiplier ~= nil and (tonumber(object:getPowerMultiplier()) or 0) or 1
                    local speed = math.abs(tonumber(object.lastSpeedReal) or 0)
                    local movingDirection = tonumber(object.movingDirection) or 0
                    local forceDir = tonumber(powerConsumer.forceDir) or 0

                    local isActiveDraft = maxForce > 0
                        and multiplier > 0.001
                        and powerConsumer.forceNode ~= nil
                        and movingDirection == forceDir
                        and speed > 0.0001

                    if isActiveDraft then
                        result.maxForce = result.maxForce + maxForce
                        result.effectiveForceCap = result.effectiveForceCap + maxForce * multiplier
                        result.count = result.count + 1
                    end
                end

                collectDraftStats(object)
            end
        end
    end

    collectDraftStats(vehicle)

    spec.activeDraftMaxForce = result.maxForce 
    spec.activeDraftEffectiveForceCap = result.effectiveForceCap
end

local function updateAvgDynamicMotorLoadWindow(spec, dynamicMotorLoad, dt)
    if spec == nil then
        return 0
    end

    if not ADS_Config.DEBUG then
        spec._avgDynamicMotorLoadSamples = nil
        spec.avgDynamicMotorLoad = 0
        return 0
    end

    local durationMs = math.max(tonumber(dt) or 0, 1)
    local value = math.max(tonumber(dynamicMotorLoad) or 0, 0)
    local periodMs = 10000

    if type(spec._avgDynamicMotorLoadSamples) ~= "table" then
        spec._avgDynamicMotorLoadSamples = {}
    end

    local samples = spec._avgDynamicMotorLoadSamples
    table.insert(samples, {
        durationMs = durationMs,
        value = value
    })

    local totalDurationMs = 0
    local weightedSum = 0
    for _, sample in ipairs(samples) do
        local sampleDurationMs = math.max(tonumber(sample.durationMs) or 0, 0)
        local sampleValue = math.max(tonumber(sample.value) or 0, 0)
        totalDurationMs = totalDurationMs + sampleDurationMs
        weightedSum = weightedSum + sampleValue * sampleDurationMs
    end

    while #samples > 0 and totalDurationMs > periodMs do
        local oldest = samples[1]
        local oldestDurationMs = math.max(tonumber(oldest.durationMs) or 0, 0)
        local overflowMs = totalDurationMs - periodMs

        if oldestDurationMs <= overflowMs then
            totalDurationMs = totalDurationMs - oldestDurationMs
            weightedSum = weightedSum - (math.max(tonumber(oldest.value) or 0, 0) * oldestDurationMs)
            table.remove(samples, 1)
        else
            oldest.durationMs = oldestDurationMs - overflowMs
            totalDurationMs = totalDurationMs - overflowMs
            weightedSum = weightedSum - (math.max(tonumber(oldest.value) or 0, 0) * overflowMs)
        end
    end

    local avgValue = totalDurationMs > 0 and math.max(weightedSum / totalDurationMs, 0) or 0
    spec.avgDynamicMotorLoad = avgValue

    return avgValue
end

local function updateAvgSpeedWindow(spec, speed, dt)
    if spec == nil then
        return 0
    end

    if not ADS_Config.DEBUG then
        spec._avgSpeedSamples = nil
        spec.avgSpeed = 0
        return 0
    end

    local durationMs = math.max(tonumber(dt) or 0, 1)
    local value = math.max(tonumber(speed) or 0, 0)
    local periodMs = 10000

    if type(spec._avgSpeedSamples) ~= "table" then
        spec._avgSpeedSamples = {}
    end

    local samples = spec._avgSpeedSamples
    table.insert(samples, {
        durationMs = durationMs,
        value = value
    })

    local totalDurationMs = 0
    local weightedSum = 0
    for _, sample in ipairs(samples) do
        local sampleDurationMs = math.max(tonumber(sample.durationMs) or 0, 0)
        local sampleValue = math.max(tonumber(sample.value) or 0, 0)
        totalDurationMs = totalDurationMs + sampleDurationMs
        weightedSum = weightedSum + sampleValue * sampleDurationMs
    end

    while #samples > 0 and totalDurationMs > periodMs do
        local oldest = samples[1]
        local oldestDurationMs = math.max(tonumber(oldest.durationMs) or 0, 0)
        local overflowMs = totalDurationMs - periodMs

        if oldestDurationMs <= overflowMs then
            totalDurationMs = totalDurationMs - oldestDurationMs
            weightedSum = weightedSum - (math.max(tonumber(oldest.value) or 0, 0) * oldestDurationMs)
            table.remove(samples, 1)
        else
            oldest.durationMs = oldestDurationMs - overflowMs
            totalDurationMs = totalDurationMs - overflowMs
            weightedSum = weightedSum - (math.max(tonumber(oldest.value) or 0, 0) * overflowMs)
        end
    end

    local avgValue = totalDurationMs > 0 and math.max(weightedSum / totalDurationMs, 0) or 0
    spec.avgSpeed = avgValue

    return avgValue
end

local function updateDynamicMotorLoad(vehicle, dt) -- adjusts motor load with driveline vibration under active field work
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0
    end

    local motorLoad = AdvancedDamageSystem.sanitizeNumber(vehicle:getMotorLoadPercentage(), 0, 0, 1.5)
    local hasMoreRealistic = g_modIsLoaded ~= nil and g_modIsLoaded["MoreRealistic"] == true

    if hasMoreRealistic then
        spec.dynamicMotorLoad = motorLoad
        updateAvgDynamicMotorLoadWindow(spec, motorLoad, dt)
        updateAvgSpeedWindow(spec, vehicle:getLastSpeed(), dt)
        return
    end

    local dynamicMotorLoad = motorLoad

    if vehicle:getIsOnField() then
        local isWorking = false
        if vehicle.spec_attacherJoints and vehicle.spec_attacherJoints.attachedImplements and next(vehicle.spec_attacherJoints.attachedImplements) ~= nil then
            for _, implementData in pairs(vehicle.spec_attacherJoints.attachedImplements) do
                if implementData.object ~= nil then
                    local implement = implementData.object
                    if implement:getIsLowered() then
                        isWorking = true
                    end
                end
            end
        end

        if isWorking then
            local motor = vehicle:getMotor()
            local peakPowerHp = AdvancedDamageSystem.sanitizeNumber((motor.peakMotorPower or 0) * 1.36, 0, 0)
            local avgAbsDiffAcc = AdvancedDamageSystem.sanitizeNumber(spec.avgAbsDiffAcc, 0, 0, 100)
            if peakPowerHp > 0.001 then
                local activeDraftEffectiveForceCap = AdvancedDamageSystem.sanitizeNumber(spec.activeDraftEffectiveForceCap, 0, 0, 1000000)
                dynamicMotorLoad = math.min(motorLoad + math.min(avgAbsDiffAcc / 3, 0.15) * ((activeDraftEffectiveForceCap / peakPowerHp) / 0.15) ^ 2, 1.15)
            end
        end
    end

    spec.dynamicMotorLoad = AdvancedDamageSystem.sanitizeNumber(dynamicMotorLoad, motorLoad, 0, 1.5)

    updateAvgDynamicMotorLoadWindow(spec, spec.dynamicMotorLoad or motorLoad, dt)
    updateAvgSpeedWindow(spec, vehicle:getLastSpeed(), dt)
end

local function updateAvgAbsDiffAccWindow(spec, motor, dt) -- Tracks the rolling average absolute differential acceleration over the last 500 ms
    if spec == nil or motor == nil then
        if spec ~= nil then
            spec.avgAbsDiffAcc = 0
        end
        return 0
    end

    local windowDurationMs = 500
    local diffAcc = math.abs(tonumber(motor.differentialRotAccelerationSmoothed) or 0)

    if spec._avgAbsDiffAccSamples == nil then
        spec._avgAbsDiffAccSamples = {}
    end

    local samples = spec._avgAbsDiffAccSamples

    for i = #samples, 1, -1 do
        local sample = samples[i]
        sample.ageMs = (tonumber(sample.ageMs) or 0) + (tonumber(dt) or 0)

        if sample.ageMs > windowDurationMs then
            table.remove(samples, i)
        end
    end

    table.insert(samples, {
        ageMs = 0,
        value = diffAcc
    })

    if #samples == 0 then
        spec.avgAbsDiffAcc = 0
        return 0
    end

    local sum = 0
    for i = 1, #samples do
        sum = sum + (tonumber(samples[i].value) or 0)
    end

    local avg = sum / #samples
    spec.avgAbsDiffAcc = avg
end

local function updateStarterState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return false
    end

    local engineHardStartEffect = spec.activeEffects ~= nil and spec.activeEffects.ENGINE_HARD_START_MODIFIER or nil
    local engineFailedEffect = spec.activeEffects ~= nil and spec.activeEffects.ENGINE_FAILURE or nil

    local isCranking = vehicle:getMotorState() == 3 or 
        (engineHardStartEffect ~= nil and engineHardStartEffect.extraData ~= nil and engineHardStartEffect.extraData.status ~= nil and (engineHardStartEffect.extraData.status == "CRANKING" or engineHardStartEffect.extraData.status == "PASSED")) or 
        (engineFailedEffect ~= nil and engineFailedEffect.extraData ~= nil and engineFailedEffect.extraData.status ~= nil and engineFailedEffect.extraData.status == "CRANKING")

    spec.isCranking = isCranking
end

--- transmission
local function updateWheelSlip(vehicle)
    local spec_wheels = vehicle.spec_wheels
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or spec_wheels == nil then
        return 0
    end

    local wheelSlipIntensity = 0

    if spec_wheels ~= nil and spec_wheels.wheels ~= nil then
        local drivenWheels = {}
        local drivenWheelCount = 0
        local differentials = vehicle.spec_motorized ~= nil and vehicle.spec_motorized.differentials or nil

        if differentials ~= nil and next(differentials) ~= nil then
            local visitedDifferentials = {}
            local function collectDifferential(diffIndex)
                local runtimeIndex = (tonumber(diffIndex) or -1) + 1
                if runtimeIndex < 1 or visitedDifferentials[runtimeIndex] then
                    return
                end

                local differential = differentials[runtimeIndex]
                if differential == nil then
                    return
                end

                visitedDifferentials[runtimeIndex] = true

                if differential.diffIndex1IsWheel then
                    local wheelIndex = tonumber(differential.diffIndex1)
                    if wheelIndex ~= nil and drivenWheels[wheelIndex] ~= true then
                        drivenWheels[wheelIndex] = true
                        drivenWheelCount = drivenWheelCount + 1
                    end
                else
                    collectDifferential(differential.diffIndex1)
                end

                if differential.diffIndex2IsWheel then
                    local wheelIndex = tonumber(differential.diffIndex2)
                    if wheelIndex ~= nil and drivenWheels[wheelIndex] ~= true then
                        drivenWheels[wheelIndex] = true
                        drivenWheelCount = drivenWheelCount + 1
                    end
                else
                    collectDifferential(differential.diffIndex2)
                end
            end

            for differentialIndex, _ in ipairs(differentials) do
                collectDifferential(differentialIndex - 1)
            end
        end

        if drivenWheelCount == 0 then
            for wheelIndex, wheel in ipairs(spec_wheels.wheels) do
                local physicsWheel = wheel.physics
                if physicsWheel ~= nil and (tonumber(physicsWheel.driveMode) or 0) ~= 0 then
                    drivenWheels[wheelIndex] = true
                    drivenWheelCount = drivenWheelCount + 1
                end
            end
        end

        local slipValues = {}

        for wheelIndex, wheel in ipairs(spec_wheels.wheels) do
            local physicsWheel = wheel.physics
            if drivenWheels[wheelIndex] == true and physicsWheel ~= nil and physicsWheel.netInfo ~= nil and physicsWheel.hasGroundContact then
                local vanillaSlip = math.max(tonumber(physicsWheel.netInfo.slip) or 0, 0)
                table.insert(slipValues, vanillaSlip)
            end
        end

        table.sort(slipValues, function(a, b)
            return a > b
        end)

        local topCount = math.min(#slipValues, 2)
        if topCount > 0 then
            local topSlipSum = 0
            for i = 1, topCount do
                topSlipSum = topSlipSum + slipValues[i]
            end
            wheelSlipIntensity = topSlipSum / topCount
        end
    end

    if wheelSlipIntensity < 0.01 then
        wheelSlipIntensity = 0
    end

    spec.wheelSlipIntensity = wheelSlipIntensity
end

local function updateAverageTireGroundFrictionCoeff(vehicle)
    local spec_wheels = vehicle.spec_wheels
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or spec_wheels == nil then
        return 0
    end 

    local sum = 0
    local count = 0
    for _, wheel in ipairs(spec_wheels.wheels) do
        local physics = wheel ~= nil and wheel.physics or nil
        local coeff = physics ~= nil and tonumber(physics.tireGroundFrictionCoeff) or nil
        if coeff ~= nil and coeff > 0 then
            sum = sum + coeff
            count = count + 1
        end
    end

    if count == 0 then
        return 0
    end

    spec.avgTireGroundFrictionCoeff = sum / count
end

--- hydraulic
local function getSupportWheelCount(vehicle)
    local supportWheelCount = 0
    if vehicle ~= nil and vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels ~= nil then
        for _, wheel in ipairs(vehicle.spec_wheels.wheels) do
            if wheel ~= nil then
                local hasGroundContact = false
                if wheel.physics ~= nil then
                    hasGroundContact = wheel.physics.hasGroundContact == true
                elseif wheel.hasGroundContact ~= nil then
                    hasGroundContact = wheel.hasGroundContact == true
                end
                if hasGroundContact then
                    supportWheelCount = supportWheelCount + 1
                end
            end
        end
    end
    return supportWheelCount
end

local function getMoveState(vehicle, moveKey, jointDesc, nextMoveAlphaCache)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return false
    end
    local moveAlpha = jointDesc ~= nil and (jointDesc.moveAlpha or 0) or 0
    local prevMoveAlphaCache = spec.hydraulicsMoveAlphaCache or {}
    
    local prevMoveAlpha = prevMoveAlphaCache[moveKey]
    nextMoveAlphaCache[moveKey] = moveAlpha

    if prevMoveAlpha ~= nil then
        return math.abs(moveAlpha - prevMoveAlpha) > 0.05
    end

    local isMovingRaw = jointDesc ~= nil and jointDesc.isMoving == true
    return isMovingRaw and moveAlpha > 0.001 and moveAlpha < 0.999
end

local function getToolMotionFlags(vehicle)
    local isFoldMoving = false
    local isPlowRotationMoving = false
    local isCylinderedMoving = false

    if vehicle ~= nil and vehicle.spec_foldable ~= nil then
        isFoldMoving = math.abs(vehicle.spec_foldable.foldMoveDirection or 0) > 0.0001
    end

    if vehicle ~= nil and vehicle.spec_plow ~= nil and vehicle.spec_plow.rotationPart ~= nil and vehicle.spec_plow.rotationPart.turnAnimation ~= nil and vehicle.getIsAnimationPlaying ~= nil then
        isPlowRotationMoving = vehicle:getIsAnimationPlaying(vehicle.spec_plow.rotationPart.turnAnimation)
    end    

    if vehicle ~= nil and vehicle.spec_cylindered ~= nil then
        isCylinderedMoving = vehicle.spec_cylindered.movingToolNeedsSound == true
    end

    return isFoldMoving, isPlowRotationMoving, isCylinderedMoving
end

local function getDefaultNode(vehicle)
    if vehicle == nil then
        return nil
    end
    if vehicle.steeringAxleNode ~= nil then
        return vehicle.steeringAxleNode
    end
    if vehicle.components ~= nil and vehicle.components[1] ~= nil then
        return vehicle.components[1].node
    end
    return nil
end

local function updateImplementChainState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0
    end

    spec.liftedMass = 0
    spec.operatingMass = 0
    spec.isImplementLifted = false
    spec.isImplementOperating = false
    spec.isImplementLowered = false

    local nextMoveAlphaCache = {}
    local implements = {}
    local visited = {}
    local maxConnectedPtoAngleDeg = 0
    local hasConnectedPto = false
    local isPtoActive = false
    local maxCutterArea = 0

    local function updatePtoActivityState(vehicleObj)
        local ptoActive = vehicleObj.getIsPowerTakeOffActive ~= nil and vehicleObj:getIsPowerTakeOffActive() or false
        local ptoConsuming = vehicleObj.getDoConsumePtoPower ~= nil and vehicleObj:getDoConsumePtoPower() or false
        local ptoRpm = vehicleObj.getPtoRpm ~= nil and (tonumber(vehicleObj:getPtoRpm()) or 0) or 0

        local ptoTorque = 0
        if PowerConsumer ~= nil and PowerConsumer.getTotalConsumedPtoTorque ~= nil then
            local ok, torqueValue = pcall(PowerConsumer.getTotalConsumedPtoTorque, vehicleObj, nil, nil, true)
            if ok then
                ptoTorque = tonumber(torqueValue) or 0
            end
        end

        if ptoActive or ptoConsuming or ptoRpm > 10 or ptoTorque > 0.001 then
            isPtoActive = true
        end
    end

    local function updateConnectedPtoState(parentObj, childObj, jointDescIndex)
        if parentObj ~= nil and parentObj.getOutputPowerTakeOffsByJointDescIndex ~= nil and jointDescIndex ~= nil then
            local outputs = parentObj:getOutputPowerTakeOffsByJointDescIndex(jointDescIndex) or {}
            for _, output in ipairs(outputs) do
                if output ~= nil and output.connectedInput ~= nil then
                    hasConnectedPto = true

                    local inputPto = output.connectedInput
                    local outputNode = output.outputNode
                    local inputNode = inputPto ~= nil and inputPto.inputNode or nil

                    if outputNode ~= nil and inputNode ~= nil then
                        local outDirX, outDirY, outDirZ = localDirectionToWorld(outputNode, 0, 0, 1)
                        local inDirX, inDirY, inDirZ = localDirectionToWorld(inputNode, 0, 0, 1)
                        local angleDeg = nil

                        outDirX, outDirY, outDirZ = MathUtil.vector3Normalize(outDirX, outDirY, outDirZ)
                        inDirX, inDirY, inDirZ = MathUtil.vector3Normalize(inDirX, inDirY, inDirZ)

                        local outLen = MathUtil.vector3Length(outDirX, outDirY, outDirZ)
                        local inLen = MathUtil.vector3Length(inDirX, inDirY, inDirZ)
                        if outLen > 0.0001 and inLen > 0.0001 then
                            local cosine = MathUtil.dotProduct(outDirX, outDirY, outDirZ, inDirX, inDirY, inDirZ)
                            angleDeg = math.deg(math.acos(math.abs(math.clamp(cosine, -1.0, 1.0))))
                        end

                        if angleDeg == nil then
                            local x1, y1, z1 = getWorldTranslation(outputNode)
                            local x2, y2, z2 = getWorldTranslation(inputNode)
                            local dx, dy, dz = x1 - x2, y1 - y2, z1 - z2
                            local length = MathUtil.vector3Length(dx, dy, dz)
                            if length > 0.0001 then
                                local length2D = MathUtil.vector2Length(dx, dz)
                                local cosine = math.clamp(length2D / length, -1.0, 1.0)
                                angleDeg = math.deg(math.acos(cosine))
                            end
                        end

                        if angleDeg ~= nil then
                            maxConnectedPtoAngleDeg = math.max(maxConnectedPtoAngleDeg, angleDeg)
                        end
                    end
                end
            end
        end
    end

    local function collectImplementState(vehicleObj, parentObj, jointDesc, jointDescIndex, isHead)
        if vehicleObj == nil or visited[vehicleObj] then
            return
        end

        visited[vehicleObj] = true
        updatePtoActivityState(vehicleObj)

        local isMoving = false
        if isHead then
            if vehicleObj.spec_attacherJoints ~= nil and vehicleObj.spec_attacherJoints.attacherJoints ~= nil then
                for index, headJointDesc in pairs(vehicleObj.spec_attacherJoints.attacherJoints) do
                    isMoving = isMoving or getMoveState(vehicleObj, "__head:" .. tostring(index), headJointDesc, nextMoveAlphaCache)
                end
            end
        else
            local moveKey = string.format("%s:%s", tostring(vehicleObj), tostring(jointDescIndex or -1))
            isMoving = getMoveState(vehicle, moveKey, jointDesc, nextMoveAlphaCache)
            updateConnectedPtoState(parentObj, vehicleObj, jointDescIndex)
        end

        local isFoldMoving, isPlowRotationMoving, isCylinderedMoving = getToolMotionFlags(vehicleObj)
        local isLowered = false

        if vehicleObj.getIsLowered ~= nil then
            isLowered = vehicleObj:getIsLowered(false)
        elseif jointDesc ~= nil then
            isLowered = jointDesc.moveDown == true
        end

        if vehicleObj.spec_cutter ~= nil and vehicleObj.spec_cutter.workAreaParameters ~= nil then
            maxCutterArea = math.max(maxCutterArea, tonumber(vehicleObj.spec_cutter.workAreaParameters.lastArea) or 0)
        end

        table.insert(implements, {
            name = vehicleObj.getFullName ~= nil and vehicleObj:getFullName() or tostring(vehicleObj.configFileName or vehicleObj.customEnvironment or "implement"),
            mass = vehicleObj.getTotalMass ~= nil and (vehicleObj:getTotalMass(true) or 0) or 0,
            jointTypeId = isHead and 0 or (jointDesc ~= nil and jointDesc.jointType or nil),
            isLowered = isLowered,
            supportWheelCount = getSupportWheelCount(vehicleObj),
            isMoving = isMoving,
            isFoldMoving = isFoldMoving,
            isPlowRotationMoving = isPlowRotationMoving,
            isCylinderedMoving = isCylinderedMoving,
            isHead = isHead == true
        })

        local attachedImplements = vehicleObj.getAttachedImplements ~= nil and vehicleObj:getAttachedImplements() or nil
        if attachedImplements ~= nil then
            for _, implementData in pairs(attachedImplements) do
                local childObj = implementData ~= nil and implementData.object or nil
                if childObj ~= nil then
                    local childJointDesc = nil
                    if vehicleObj.spec_attacherJoints ~= nil and vehicleObj.spec_attacherJoints.attacherJoints ~= nil then
                        childJointDesc = vehicleObj.spec_attacherJoints.attacherJoints[implementData.jointDescIndex]
                    end
                    collectImplementState(childObj, vehicleObj, childJointDesc, implementData.jointDescIndex, false)
                end
            end
        end
    end

    collectImplementState(vehicle, nil, nil, nil, true)
    
    for _, impl in ipairs(implements) do
        if impl.isLowered then
            spec.isImplementLowered = true
        end
        if impl.jointTypeId ~= 0 and impl.jointTypeId ~= 3 and not impl.isLowered and (impl.supportWheelCount or 0) == 0 then
            spec.liftedMass = spec.liftedMass + (impl.mass or 0)
            spec.isImplementLifted = true
        end
        if (impl.isMoving and impl.jointTypeId ~= 0) or impl.isFoldMoving or impl.isPlowRotationMoving or (impl.isCylinderedMoving and not impl.isHead) then
            spec.isImplementOperating  = true
            local impMass = impl.supportWheelCount == 0 and impl.mass or impl.mass / 2
            if not impl.isHead then spec.operatingMass = spec.operatingMass + (impMass or 0) end
        end
    end

    local isOnField = vehicle.getIsOnField ~= nil and vehicle:getIsOnField() or false
    local lastSpeed = vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() or 0
    local isTurnedOn = vehicle.getIsTurnedOn == nil or vehicle:getIsTurnedOn()

    spec.hydraulicsMoveAlphaCache = nextMoveAlphaCache
    spec.maxConnectedPtoAngleDeg = maxConnectedPtoAngleDeg
    spec.hasConnectedPto = hasConnectedPto
    spec.isPtoActive = isPtoActive
    spec.implements = implements
    spec.isHarvesting = maxCutterArea > 0 and isOnField and lastSpeed >= 0.5 and isTurnedOn
end

--- chassis

local function updateChassisVibState(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local vibState = spec.chassisVibState
    if vibState == nil then
        vibState = {
            prevSuspension = {},
            smoothed = 0,
            raw = 0,
            signal = 0,
            wheelCount = 0,
            speedFactor = 0,
            avgDensityType = 0,
            fieldMultiplier = 1
        }
        spec.chassisVibState = vibState
    end

    local prevSuspension = vibState.prevSuspension or {}
    vibState.prevSuspension = prevSuspension

    local speed = tonumber(vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() or 0) or 0
    local vibRaw = 0
    local vibWheelCount = 0
    local vibAvgDensityType = 0
    local vibSpeedFactor = 0
    local vibFieldMultiplier = 1

    if speed > 0.003 and vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels ~= nil then
        local sumSuspNorm = 0
        local countSuspNorm = 0
        local sumDensityType = 0
        local countDensityType = 0

        for wheelIndex, wheel in ipairs(vehicle.spec_wheels.wheels) do
            local runtimeWheel = wheel.physics or wheel
            local netInfo = runtimeWheel.netInfo or wheel.netInfo
            local suspTravel = tonumber(runtimeWheel.suspTravel or wheel.suspTravel) or 0
            local suspLength = tonumber((netInfo and netInfo.suspensionLength) or runtimeWheel.suspensionLength or wheel.suspensionLength) or 0
            local prevSuspLength = tonumber(prevSuspension[wheelIndex]) or suspLength
            local suspDelta = math.abs(suspLength - prevSuspLength)
            prevSuspension[wheelIndex] = suspLength

            local suspNorm = 0
            if suspTravel > 0.0001 then
                suspNorm = math.min(suspDelta / suspTravel, 3.0)
            end

            local hasGroundContact = false
            if wheel.physics ~= nil and wheel.physics.hasGroundContact ~= nil then
                hasGroundContact = wheel.physics.hasGroundContact == true
            elseif runtimeWheel.hasGroundContact ~= nil then
                hasGroundContact = runtimeWheel.hasGroundContact == true
            elseif wheel.hasGroundContact ~= nil then
                hasGroundContact = wheel.hasGroundContact == true
            end

            local densityType = tonumber(runtimeWheel.densityType or wheel.densityType) or -1

            if hasGroundContact then
                sumSuspNorm = sumSuspNorm + suspNorm
                countSuspNorm = countSuspNorm + 1
                if densityType >= 0 then
                    sumDensityType = sumDensityType + densityType
                    countDensityType = countDensityType + 1
                end
            end
        end

        vibRaw = countSuspNorm > 0 and (sumSuspNorm / countSuspNorm) or 0
        vibWheelCount = countSuspNorm
        vibAvgDensityType = countDensityType > 0 and (sumDensityType / countDensityType) or 0
        vibSpeedFactor = math.clamp(speed, 0.0, 50.0) / 50.0
        if vehicle.getIsOnField ~= nil and vehicle:getIsOnField() then
            vibFieldMultiplier = tonumber(ADS_Config.CORE.CHASSIS_FACTOR_DATA.VIB_FIELD_MULTIPLIER) or 1.3
        end
    end

    local vibSignal = vibRaw * vibSpeedFactor
    local alpha = dt / (300 + dt)

    vibState.raw = vibRaw
    vibState.signal = vibSignal
    vibState.wheelCount = vibWheelCount
    vibState.speedFactor = vibSpeedFactor
    vibState.avgDensityType = vibAvgDensityType
    vibState.fieldMultiplier = vibFieldMultiplier
    vibState.smoothed = vibState.smoothed + (vibSignal - vibState.smoothed) * alpha
end

local function updateChassisSteeringState(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local steerState = spec.chassisSteerState
    if steerState == nil then
        steerState = {
            prevPosition = nil,
            position = 0,
            deltaRate = 0,
            rateFactor = 0,
            groundContact = 0,
            isLowSpeedActive = false,
            isMoving = false
        }
        spec.chassisSteerState = steerState
    end

    local speed = tonumber(vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() or 0) or 0
    local C = ADS_Config.CORE.CHASSIS_FACTOR_DATA
    local steerSpeedThreshold = tonumber(C.STEER_LOAD_SPEED_THRESHOLD) or 4.0
    local steeringPosition = 0

    if vehicle.spec_wheels ~= nil and vehicle.spec_wheels.rotatedTime ~= nil then
        steeringPosition = tonumber(vehicle.spec_wheels.rotatedTime) or 0
    elseif vehicle.getSteeringDirection ~= nil then
        steeringPosition = tonumber(vehicle:getSteeringDirection()) or 0
    end

    local prevSteeringPosition = tonumber(steerState.prevPosition)
    local steerDeltaRate = 0
    local steerRateFactor = 0
    if prevSteeringPosition ~= nil then
        local dtSeconds = math.max((tonumber(dt) or 0) / 1000, 0.001)
        local steerDelta = math.abs(steeringPosition - prevSteeringPosition)
        steerDeltaRate = steerDelta / dtSeconds

        local rateDeadzone = math.max(tonumber(C.STEER_LOAD_RATE_DEADZONE) or 0.02, 0)
        local fullRate = math.max(tonumber(C.STEER_LOAD_RATE_FULL) or 0.60, rateDeadzone + 0.0001)
        local normalizedRate = math.clamp((steerDeltaRate - rateDeadzone) / math.max(fullRate - rateDeadzone, 0.0001), 0, 1)
        steerRateFactor = normalizedRate * normalizedRate
    end
    steerState.prevPosition = steeringPosition
    steerState.position = steeringPosition
    steerState.deltaRate = steerDeltaRate
    steerState.rateFactor = steerRateFactor

    local steerGroundContact = 0
    if vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels ~= nil then
        for _, wheel in ipairs(vehicle.spec_wheels.wheels) do
            local hasGroundContact = false
            if wheel.physics ~= nil and wheel.physics.hasGroundContact ~= nil then
                hasGroundContact = wheel.physics.hasGroundContact == true
            elseif wheel.hasGroundContact ~= nil then
                hasGroundContact = wheel.hasGroundContact == true
            end

            if hasGroundContact then
                steerGroundContact = 1
                break
            end
        end
    end

    steerState.groundContact = steerGroundContact
    steerState.isLowSpeedActive = steerSpeedThreshold > 0 and speed <= steerSpeedThreshold
    steerState.isMoving = steerRateFactor > 0
end

local function updateChassisBrakingState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local brakeState = spec.chassisBrakeState
    if brakeState == nil then
        brakeState = {
            pedal = 0,
            massRatio = 0,
            isBraking = false,
            isBrakingByAxis = false
        }
        spec.chassisBrakeState = brakeState
    end

    brakeState.pedal = 0
    brakeState.massRatio = 0
    brakeState.trailerMass = 0
    brakeState.totalMass = 0
    brakeState.hpMassRatio = 1000
    brakeState.hpTrailerMassRatio = 1000
    brakeState.hpGrossMassRatio = 1000
    brakeState.isBraking = false
    brakeState.isBrakingByAxis = false

    local totalMass = tonumber(vehicle.getTotalMass ~= nil and vehicle:getTotalMass() or 0) or 0
    local selfMass = tonumber(vehicle.getTotalMass ~= nil and vehicle:getTotalMass(true) or 0) or 0
    local trailerMass = math.max(totalMass - selfMass, 0)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local horsepower = math.max(((motor ~= nil and motor.peakMotorPower) or 0) * 1.36, 0.001)
    brakeState.trailerMass = trailerMass
    brakeState.totalMass = totalMass
    brakeState.hpTrailerMassRatio = horsepower / math.max(trailerMass, 0.01)
    brakeState.hpGrossMassRatio = horsepower / math.max(totalMass, 0.01)
    -- Keep the legacy field for chassis braking and third-party integrations.
    brakeState.hpMassRatio = brakeState.hpTrailerMassRatio

    local drivable = vehicle.spec_drivable
    if drivable == nil or vehicle.spec_wheels == nil then
        return
    end

    -- This is the effective brake pedal after the game has already processed
    -- updateVehiclePhysics / wheel physics, so brake breakdown modifiers are reflected here.
    local brakePedalRaw = tonumber(vehicle.spec_wheels.brakePedal) or 0
    local axisForward = tonumber(drivable.axisForward or drivable.axisForwardSend or (drivable.lastInputValues and drivable.lastInputValues.axisForward) or 0) or 0
    local movingDirection = tonumber(vehicle.movingDirection) or 0
    local directionMode = vehicle.getDirectionChangeMode ~= nil and vehicle:getDirectionChangeMode() or 1
    local isBrakingByAxis = false

    if directionMode == 2 then
        isBrakingByAxis = axisForward < -0.01
    else
        isBrakingByAxis = movingDirection ~= 0 and axisForward ~= 0 and math.sign(movingDirection) ~= math.sign(axisForward)
    end

    local brakePedalThreshold = tonumber(ADS_Config.CORE.CHASSIS_FACTOR_DATA.BRAKE_PEDAL_THRESHOLD) or 0.15
    local brakePedal = math.clamp(brakePedalRaw, 0, 1)
    local isBraking = isBrakingByAxis or brakePedal > brakePedalThreshold

    local ownMass = tonumber(vehicle.getTotalMass ~= nil and vehicle:getTotalMass(true) or 0) or 0
    local totalMass = tonumber(vehicle.getTotalMass ~= nil and vehicle:getTotalMass() or 0) or 0
    local brakeMassRatio = ownMass > 0 and math.max(totalMass / ownMass, 0) or 0

    brakeState.pedal = brakePedal
    brakeState.massRatio = brakeMassRatio
    brakeState.isBraking = isBraking
    brakeState.isBrakingByAxis = isBrakingByAxis
end

local function updateFuelState(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local fuelState = spec.fuelState
    if fuelState == nil then
        fuelState = {
            level = 0,
            currentUsageRatio = 0,
            temperature = 0,
            idleTimer = 0
        }
        spec.fuelState = fuelState
    end

    local function resolveFuelLevel()
        local fuelFillUnit = nil
        if vehicle.getConsumerFillUnitIndex ~= nil and FillType ~= nil and FillType.DIESEL ~= nil then
            fuelFillUnit = vehicle:getConsumerFillUnitIndex(FillType.DIESEL)
        end

        if type(fuelFillUnit) == "table" then
            fuelFillUnit = tonumber(fuelFillUnit.fillUnitIndex or fuelFillUnit.index or fuelFillUnit[1])
        end

        local dieselType = FillType ~= nil and FillType.DIESEL or nil
        local methaneType = FillType ~= nil and FillType.METHANE or nil
        local electricType = FillType ~= nil and FillType.ELECTRICCHARGE or nil

        if fuelFillUnit == nil and vehicle.spec_motorized ~= nil and vehicle.spec_motorized.consumers ~= nil then
            for _, consumer in pairs(vehicle.spec_motorized.consumers) do
                if consumer ~= nil and consumer.fillUnitIndex ~= nil then
                    local fillType = consumer.fillType
                    if fillType == dieselType or fillType == methaneType or fillType == electricType then
                        fuelFillUnit = consumer.fillUnitIndex
                        break
                    end
                end
            end
        end

        if fuelFillUnit ~= nil then
            local fuelLiters = tonumber(vehicle:getFillUnitFillLevel(fuelFillUnit)) or 0
            local fuelCapacity = tonumber(vehicle:getFillUnitCapacity(fuelFillUnit)) or 0
            return fuelCapacity > 0 and (fuelLiters / fuelCapacity) or 0
        end

        return 0
    end

    local function resolveFuelUsageRatio()
        local motorizedSpec = vehicle.spec_motorized
        if motorizedSpec == nil then
            return 0
        end

        local fuelConsumer = nil

        if motorizedSpec.consumersByFillTypeName ~= nil then
            fuelConsumer = motorizedSpec.consumersByFillTypeName["DIESEL"]
                or motorizedSpec.consumersByFillTypeName["METHANE"]
                or motorizedSpec.consumersByFillTypeName["ELECTRICCHARGE"]
        end

        if fuelConsumer == nil and motorizedSpec.consumers ~= nil then
            for _, consumer in pairs(motorizedSpec.consumers) do
                if consumer ~= nil and consumer.fillType ~= nil then
                    if consumer.fillType == FillType.DIESEL
                    or consumer.fillType == FillType.METHANE
                    or consumer.fillType == FillType.ELECTRICCHARGE then
                        fuelConsumer = consumer
                        break
                    end
                end
            end
        end

        local baseFuelUsageLh = 0
        if fuelConsumer ~= nil and fuelConsumer.usage ~= nil then
            if fuelConsumer.permanentConsumption then
                baseFuelUsageLh = (fuelConsumer.usage or 0) * 60 * 60 * 1000
            else
                baseFuelUsageLh = fuelConsumer.usage or 0
            end
        end

        local currentFuelUsageLh = AdvancedDamageSystem.sanitizeNumber(motorizedSpec.lastFuelUsage, 0, 0, 10000)

        local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
        local usageFactor = 1.5
        if missionInfo ~= nil then
            if missionInfo.fuelUsage == 1 then
                usageFactor = 1.0
            elseif missionInfo.fuelUsage == 3 then
                usageFactor = 2.5
            end
        end

        local damageFactor = 1.0
        if vehicle.getVehicleDamage ~= nil and Motorized ~= nil and Motorized.DAMAGED_USAGE_INCREASE ~= nil then
            local vehicleDamage = vehicle:getVehicleDamage() or 0
            if vehicleDamage > 0 then
                damageFactor = damageFactor * (1 + vehicleDamage * Motorized.DAMAGED_USAGE_INCREASE)
            end
        end

        local maxFuelUsageLh = baseFuelUsageLh * usageFactor * damageFactor
        if maxFuelUsageLh > 0 then
            return currentFuelUsageLh / maxFuelUsageLh
        end

        return 0
    end

    fuelState.level = resolveFuelLevel()

    if vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() and not spec.isElectricVehicle then
        fuelState.currentUsageRatio = resolveFuelUsageRatio()

        local environmentTemp = 20
        if g_currentMission ~= nil and g_currentMission.environment ~= nil and g_currentMission.environment.weather ~= nil and g_currentMission.environment.weather.forecast ~= nil then
            local weather = g_currentMission.environment.weather.forecast:getCurrentWeather()
            if weather ~= nil and weather.temperature ~= nil then
                environmentTemp = weather.temperature
            end
        end

        fuelState.temperature = math.max(AdvancedDamageSystem.sanitizeNumber(spec.engineTemperature, environmentTemp, -80, 160) / 3.6, environmentTemp)

        local idleSpeedThreshold = tonumber(ADS_Config.CORE.FUEL_FACTOR_DATA.IDLE_DEPOSIT_SPEED_THRESHOLD) or 0.5
        local idleLoadThreshold = tonumber(ADS_Config.CORE.FUEL_FACTOR_DATA.IDLE_DEPOSIT_LOAD_THRESHOLD) or 0.3
        local motorLoad = vehicle.getMotorLoadPercentage ~= nil and (vehicle:getMotorLoadPercentage() or 0) or 0
        local idleTimer = math.max(tonumber(fuelState.idleTimer) or 0, 0)
        local isIdle = (vehicle:getLastSpeed() or 0) <= idleSpeedThreshold and motorLoad <= idleLoadThreshold

        if isIdle then
            idleTimer = math.min(idleTimer + (dt / 1000), ADS_Config.CORE.FUEL_FACTOR_DATA.IDLE_DEPOSIT_FACTOR_MAX_TIMER)
        else
            idleTimer = 0
        end

        fuelState.idleTimer = idleTimer
    else
        fuelState.currentUsageRatio = 0
        fuelState.temperature = 0
    end
end

--- update state
function AdvancedDamageSystem:updateVehicleStateSnapshot(dt)
    local spec = self.spec_AdvancedDamageSystem
    if not self.isServer or spec == nil or self:getIsADSExcluded() then return end

    local delayOne = ADS_Config.UPDATE_VEHICLE_STATE_DELAY_ONE
    local delayTwo = ADS_Config.UPDATE_VEHICLE_STATE_DELAY_TWO
    local delayThree = ADS_Config.UPDATE_VEHICLE_STATE_DELAY_THREE

    spec.updateVehicleStateTimerOne = spec.updateVehicleStateTimerOne + dt
    spec.updateVehicleStateTimerTwo = spec.updateVehicleStateTimerTwo + dt
    spec.updateVehicleStateTimerThree = spec.updateVehicleStateTimerThree + dt

    --- GROUP 1 ---
    if spec.updateVehicleStateTimerOne >= delayOne then
        spec.updateVehicleStateTimerOne = spec.updateVehicleStateTimerOne % delayOne
        --- avgAbsDiffAcc for dynamic motorLoad calculations
        updateAvgAbsDiffAccWindow(spec, self:getMotor(), delayOne)
        --- dynamic motorLoad
        updateDynamicMotorLoad(self, delayOne)
    end

    --- GROUP 2 ---
    if spec.updateVehicleStateTimerTwo >= delayTwo then
        spec.updateVehicleStateTimerTwo = spec.updateVehicleStateTimerTwo % delayTwo
        --- isCranking
        updateStarterState(self)
        --- whee slip
        updateWheelSlip(self)
        --- chassis vibration
        updateChassisVibState(self, delayTwo)
        --- low speed steering
        updateChassisSteeringState(self, delayTwo)
        --- braking under mass
        updateChassisBrakingState(self)
    end
    
    --- GROUP 3 ---
    if spec.updateVehicleStateTimerThree >= delayThree then
        spec.updateVehicleStateTimerThree = spec.updateVehicleStateTimerThree % delayThree
        --- max friction force
        updateActiveDraftStats(self)
        --- average tire friction coefficient
        updateAverageTireGroundFrictionCoeff(self)
        --- implement chain state
        updateImplementChainState(self)
        --- fuel state
        updateFuelState(self, delayThree)
        --- is vehicle under roof
        spec.isUnderRoof = self:isUnderRoof()
    end
end

-- ==========================================================
--                        AI WORKER
-- ==========================================================

local function getIsSoilSamplingActive(vehicle)
    local visited = {}

    local function visit(object)
        if object == nil or visited[object] then
            return false
        end
        visited[object] = true

        local soilSamplerSpec = object["spec_FS25_precisionFarming.soilSampler"]
        if soilSamplerSpec ~= nil and soilSamplerSpec.isSampling then
            return true
        end

        local attacherJoints = object.spec_attacherJoints
        local attachedImplements = attacherJoints ~= nil and attacherJoints.attachedImplements or nil
        if attachedImplements ~= nil then
            for _, implementData in pairs(attachedImplements) do
                if visit(implementData.object) then
                    return true
                end
            end
        end

        return false
    end

    return visit(vehicle)
end

function AdvancedDamageSystem:resetAiWorkerCruiseControlState(restoreCruiseSpeed)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then return end

    local state = spec.aiWorkerPid
    if state == nil then return end

    if restoreCruiseSpeed ~= false and state.baseCruiseSpeed ~= nil and state.baseCruiseSpeed > 0 then
        local motor = self:getMotor()
        self:setCruiseControlMaxSpeed(motor:getMaximumForwardSpeed() * 3.6, nil)
    end

    state.integral = 0
    state.lastError = 0
    state.filteredStress = 0
    state.currentReduction = 0
    state.baseCruiseSpeed = nil
    state.applyTimer = 0
    state.lastAppliedSpeed = nil

    if ADS_Config.DEBUG and spec.debugData and spec.debugData.aiWorker then
        local dbg = spec.debugData.aiWorker
        dbg.stress = 0
        dbg.filteredStress = 0
        dbg.error = 0
        dbg.integral = 0
        dbg.derivative = 0
        dbg.reduction = 0
        dbg.targetSpeed = 0
        dbg.appliedSpeed = 0
        dbg.baseCruiseSpeed = 0
        dbg.loadStress = 0
        dbg.engineStress = 0
        dbg.transStress = 0
    end
end

function AdvancedDamageSystem:getAiWorkerImplementSpeedLimit()
    local speedLimit = math.huge

    if self.spec_attacherJoints and self.spec_attacherJoints.attachedImplements and next(self.spec_attacherJoints.attachedImplements) ~= nil then
        for _, implementData in pairs(self.spec_attacherJoints.attachedImplements) do
            if implementData.object ~= nil then
                local implement = implementData.object
                local currentSpeedLimit = implement.speedLimit
                if currentSpeedLimit ~= nil and implement.getIsLowered ~= nil and implement:getIsLowered() then
                    speedLimit = math.min(speedLimit, currentSpeedLimit)
                end
            end
        end
    end

    return speedLimit
end

function AdvancedDamageSystem:updateAiWorkerCruiseControl(dt)
    if not self.isServer then return end
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then return end

    if self.propertyState == 4 and not ADS_Config.CORE.CONTRACT_VEHICLE_PROTECTION then
        self:resetAiWorkerCruiseControlState()
        return
    end

    local config = ADS_Config.CORE and ADS_Config.CORE.AI_WORKER_PID
    if config == nil then return end

    if spec.aiWorkerPid == nil then
        spec.aiWorkerPid = {
            integral = 0,
            lastError = 0,
            filteredStress = 0,
            currentReduction = 0,
            baseCruiseSpeed = nil,
            applyTimer = 0,
            lastAppliedSpeed = nil
        }
    end

    if not self:getIsAIActive() or not self:getIsMotorStarted() then
        self:resetAiWorkerCruiseControlState()
        return
    end

    -- Courseplay deliberately requests a full stop while a Precision Farming
    -- soil sample is being taken. Do not let the ADS load controller override
    -- that stop or retain load stress from the stationary sampling operation.
    if getIsSoilSamplingActive(self) then
        self:resetAiWorkerCruiseControlState(false)
        return
    end

    local cruiseSpeed = self:getCruiseControlSpeed() or 0
    if cruiseSpeed <= 0 then
        self:resetAiWorkerCruiseControlState()
        return
    end

    local state = spec.aiWorkerPid
    local dtMs = math.max(dt or ADS_Config.ON_UPDATE_DELAY, 1)
    local dtSeconds = math.max(dtMs / 1000, 0.05)

    local function normalizeToUnit(value, startValue, fullValue)
        local denominator = math.max(fullValue - startValue, 0.0001)
        return math.clamp((value - startValue) / denominator, 0.0, 1.0)
    end

    local motorLoad = math.max(spec.dynamicMotorLoad or self:getMotorLoadPercentage() or 0, 0)
    local rawEngineTemperature = AdvancedDamageSystem.sanitizeNumber(spec.rawEngineTemperature or spec.engineTemperature, 20, -80, 160)
    local vehicleHaveCVT = hasCVTTransmission(self)
    local rawTransmissionTemperature = vehicleHaveCVT
        and AdvancedDamageSystem.sanitizeNumber(spec.rawTransmissionTemperature or spec.transmissionTemperature, 20, -80, 180)
        or nil

    local loadStress = normalizeToUnit(motorLoad, config.LOAD_START, config.LOAD_FULL)
    local engineStress = normalizeToUnit(rawEngineTemperature, config.ENGINE_TEMP_START, config.ENGINE_TEMP_FULL)
    local transStress = rawTransmissionTemperature ~= nil
        and normalizeToUnit(rawTransmissionTemperature, config.TRANS_TEMP_START, config.TRANS_TEMP_FULL)
        or 0

    local stress = loadStress * config.WEIGHT_LOAD + engineStress * config.WEIGHT_ENGINE_TEMP + transStress * config.WEIGHT_TRANS_TEMP
    stress = math.clamp(stress, 0.0, 1.0)

    local filterTau = math.max(config.FILTER_TAU or 0.7, 0.05)
    local filterAlpha = dtSeconds / (filterTau + dtSeconds)
    state.filteredStress = state.filteredStress + (stress - state.filteredStress) * filterAlpha

    local error = state.filteredStress - config.TARGET_STRESS
    if math.abs(error) < config.DEADBAND then
        error = 0
    end

    local lastError = state.lastError or 0
    local derivative = (error - lastError) / math.max(dtSeconds, 0.001)

    local maxReduction = math.max(config.MAX_REDUCTION or 16, 0)
    local maxIntegral = math.max(config.MAX_INTEGRAL or 3, 0.001)

    local integrate = true
    if (state.currentReduction <= 0 and error < 0) or (state.currentReduction >= maxReduction and error > 0) then
        integrate = false
    end
    if integrate then
        state.integral = math.clamp((state.integral or 0) + error * dtSeconds, -maxIntegral, maxIntegral)
    end

    local rateCommand = config.KP * error + config.KI * state.integral + config.KD * derivative
    local reductionRate = math.max(config.REDUCTION_RATE_DOWN or 8.0, 0.1)
    local recoveryRate = math.max(config.RECOVERY_RATE_UP or 2.5, 0.1)
    rateCommand = math.clamp(rateCommand, -recoveryRate, reductionRate)
    state.currentReduction = math.clamp(state.currentReduction + rateCommand * dtSeconds, 0, maxReduction)

    local emergency = rawEngineTemperature >= (config.EMERGENCY_ENGINE_TEMP or 112)
        or (rawTransmissionTemperature ~= nil and rawTransmissionTemperature >= (config.EMERGENCY_TRANS_TEMP or 112))
    if emergency then
        state.currentReduction = maxReduction
        state.integral = math.max(state.integral, 0)
    end

    local minSpeed = math.max(config.MIN_SPEED or 5.0, 0)
    local estimatedBaseCruiseSpeed = math.max(cruiseSpeed + state.currentReduction, minSpeed)
    if state.baseCruiseSpeed == nil then
        state.baseCruiseSpeed = estimatedBaseCruiseSpeed
    end

    if estimatedBaseCruiseSpeed > state.baseCruiseSpeed then
        state.baseCruiseSpeed = estimatedBaseCruiseSpeed
    elseif state.currentReduction < 0.25 then
        local syncDownRate = math.max(config.BASE_SYNC_DOWN_RATE or 1.8, 0.1)
        local syncBlend = math.min(dtSeconds * syncDownRate, 1.0)
        state.baseCruiseSpeed = state.baseCruiseSpeed + (estimatedBaseCruiseSpeed - state.baseCruiseSpeed) * syncBlend
    end

    local baseSpeedLimit = state.baseCruiseSpeed
    local implementSpeedLimit = self:getAiWorkerImplementSpeedLimit()
    if implementSpeedLimit ~= math.huge then
        baseSpeedLimit = math.min(baseSpeedLimit, implementSpeedLimit)
    end

    local targetSpeed = math.max(minSpeed, baseSpeedLimit - state.currentReduction)
    local maxUpStep = recoveryRate * dtSeconds
    local maxDownStep = reductionRate * dtSeconds
    if targetSpeed > cruiseSpeed then
        targetSpeed = math.min(targetSpeed, cruiseSpeed + maxUpStep)
    elseif targetSpeed < cruiseSpeed then
        targetSpeed = math.max(targetSpeed, cruiseSpeed - maxDownStep)
    end
    targetSpeed = math.floor(targetSpeed * 10 + 0.5) / 10

    state.applyTimer = (state.applyTimer or 0) + dtMs
    local applyInterval = math.max(config.APPLY_INTERVAL_MS or 180, 50)
    local minApplyDelta = math.max(config.MIN_APPLY_DELTA or 0.2, 0.01)

    local shouldApply = emergency
    if not shouldApply and state.applyTimer >= applyInterval then
        local lastAppliedSpeed = state.lastAppliedSpeed or cruiseSpeed
        if math.abs(targetSpeed - lastAppliedSpeed) >= minApplyDelta or math.abs(targetSpeed - cruiseSpeed) >= minApplyDelta then
            shouldApply = true
        end
    end

    if shouldApply then
        self:setCruiseControlMaxSpeed(targetSpeed, nil)
        state.lastAppliedSpeed = targetSpeed
        state.applyTimer = 0
    end

    state.lastError = error

    if ADS_Config.DEBUG and spec.debugData and spec.debugData.aiWorker then
        local dbg = spec.debugData.aiWorker
        dbg.stress = stress
        dbg.filteredStress = state.filteredStress
        dbg.error = error
        dbg.integral = state.integral
        dbg.derivative = derivative
        dbg.reduction = state.currentReduction
        dbg.targetSpeed = targetSpeed
        dbg.appliedSpeed = state.lastAppliedSpeed or cruiseSpeed
        dbg.baseCruiseSpeed = state.baseCruiseSpeed or 0
        dbg.loadStress = loadStress
        dbg.engineStress = engineStress
        dbg.transStress = transStress
    end
end

-- =========================================================
--                   CORE WEAR FUNCTIONS
-- =========================================================

local function resolveSystemKey(spec, systemName)
    if spec == nil or spec.systems == nil or type(systemName) ~= "string" then
        return systemName
    end

    if spec.systems[systemName] ~= nil then
        return systemName
    end

    local loweredSystemName = string.lower(systemName)
    local weights = ADS_Config ~= nil and ADS_Config.CORE ~= nil and ADS_Config.CORE.SYSTEM_WEIGHTS or nil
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

    if serviceLevel < ADS_Config.CORE.SERVICE_EXPIRED_THRESHOLD then
        local severity = math.clamp(
            (ADS_Config.CORE.SERVICE_EXPIRED_THRESHOLD - serviceLevel) / ADS_Config.CORE.SERVICE_EXPIRED_THRESHOLD,
            0.0,
            1.0
        )
        local serviceExpireWear = severity * (serviceMultiplier or 0)
        return serviceExpireWear
    end

    return 0.0
end

function AdvancedDamageSystem:updateServiceLevel(dt)
    local spec = self.spec_AdvancedDamageSystem
    local wearRate = ADS_Config.CORE.BASE_SERVICE_WEAR

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() then
        wearRate = wearRate * (1 + spec.extraServiceWear) 
    else
        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER
        end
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

function AdvancedDamageSystem:updateConditionLevel()
    local spec = self.spec_AdvancedDamageSystem
    local weightedCondition = 0
    local totalEnabledWeight = 0
    local systemWeights = ADS_Config.CORE.SYSTEM_WEIGHTS or {}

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

function AdvancedDamageSystem:updateSystemConditionAndStress(dt, systemName, wearRate, debugFactors)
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

    local stressMultipliers = ADS_Config.CORE.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS or {}
    local systemStressMultiplier = stressMultipliers[systemName] or 1.0
    local globalStressMultiplier = math.max(tonumber(ADS_Config.CORE.SYSTEM_STRESS_GLOBAL_MULTIPLIER) or 1.0, 0.0)
    local dtMultiplier = ADS_Config.CORE.BASE_SYSTEMS_WEAR / (60 * 60 * 1000) * dt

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
                local alias = AdvancedDamageSystem.FACTOR_STATS_ALIASES[tostring(key)]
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

function AdvancedDamageSystem:applyInstantDamageToSystem(system, damageAmount)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, system)
    systemKey = resolveSystemKey(spec, systemKey)

    if systemKey == nil or systemKey == "" or spec.systems[systemKey] == nil then
        return
    end

    local dmg = math.max(tonumber(damageAmount) or 0, 0)
    spec.systems[systemKey].condition = math.clamp((spec.systems[systemKey].condition or 1.0) - dmg, 0.001, 1.0)
    local stressToAdd = dmg * (ADS_Config.CORE.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS[systemKey] or 1)
    local stressCap = math.max(spec.systems[systemKey].condition or 0, ADS_Config.CORE.CONDITION_EFFECTIVE_FLOOR or 0)
    spec.systems[systemKey].stress = math.clamp((spec.systems[systemKey].stress or 0) + stressToAdd, 0, stressCap)

    local factorStats = ensureFactorStats(spec, self)
    local systemStats = factorStats[systemKey]
    if type(systemStats) == "table" then
        systemStats.total = (tonumber(systemStats.total) or 0) + dmg
        systemStats.stress = (tonumber(systemStats.stress) or 0) + stressToAdd
    end
end

-- systems
function AdvancedDamageSystem:updateEngineSystem(dt)
    local spec = self.spec_AdvancedDamageSystem
    local spec_motorized = self.spec_motorized
    local C = ADS_Config.CORE.ENGINE_FACTOR_DATA
    local motorLoadFactor, luggingFactor, motorLubricationFactor, coldMotorFactor, hotMotorFactor, airSupplyFactor = 0, 0, 0, 0, 0, 0
    local baseWearRate = 1.0
    local wearRate = baseWearRate
    local currentDynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or 0
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.engine.name)
    local systemData = spec.systems.engine

    if not systemData.enabled then
        return
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() and not spec.isElectricVehicle then
        local motorLoad = self:getMotorLoadPercentage()
        local dynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or motorLoad or 0
        currentDynamicMotorLoad = dynamicMotorLoad
        local engineLubricationLevel = math.clamp(tonumber(spec.engineLubricationLevel) or 1.0, 0.0, 1.0)
        local lastRpm = spec_motorized.motor:getLastModulatedMotorRpm()
        local maxRpm = spec_motorized.motor.maxRpm
        local rpmLoad = lastRpm / maxRpm

        -- motor oil lubrication factor
        if engineLubricationLevel < C.MOTOR_LUBRICATION_THRESHOLD then
            motorLubricationFactor = ADS_Utils.calculateQuadraticMultiplier(engineLubricationLevel, C.MOTOR_LUBRICATION_THRESHOLD, true)
            motorLubricationFactor = dynamicMotorLoad * motorLubricationFactor * (C.MOTOR_LUBRICATION_MULTIPLIER or 0)
            wearRate = wearRate + motorLubricationFactor
        end

        -- overload factor
        if dynamicMotorLoad > C.MOTOR_OVERLOADED_THRESHOLD then
            motorLoadFactor = ADS_Utils.calculateQuadraticMultiplier(dynamicMotorLoad, C.MOTOR_OVERLOADED_THRESHOLD, false, C.MOTOR_OVERLOADED_MAX_EFFECT)
            motorLoadFactor = motorLoadFactor * (C.MOTOR_OVERLOADED_MULTIPLIER or 0)
            wearRate = wearRate + motorLoadFactor
        end

        -- lugging factor
        if dynamicMotorLoad > C.LUGGING_MOTORLOAD_THRESHOLD and rpmLoad < C.LUGGING_RPM_THRESHOLD and self:getLastSpeed() > 0.5 then
            local maxDiff = 0.6
            local minDiff = math.clamp(C.LUGGING_MOTORLOAD_THRESHOLD - C.LUGGING_RPM_THRESHOLD, 0, maxDiff)
            local currentDiff = math.clamp(dynamicMotorLoad - rpmLoad, 0.0, 1.0)
            luggingFactor = ADS_Utils.calculateQuadraticMultiplier(currentDiff, minDiff, false, maxDiff)
            local aiMultiplier = self:getIsAIActive() and 0.5 or 1.0
            luggingFactor = luggingFactor * (C.LUGGING_MULTIPLIER or 0) * aiMultiplier
            wearRate = wearRate + luggingFactor
        end

        -- insufficient engine air supply factor
        local engineAirSupplyLevel = math.clamp(tonumber(spec.engineAirSupplyLevel) or 1.0, 0.0, 1.0)
        if engineAirSupplyLevel < C.AIR_SUPPLY_THRESHOLD then
            airSupplyFactor = ADS_Utils.calculateQuadraticMultiplier(engineAirSupplyLevel, C.AIR_SUPPLY_THRESHOLD, true)
            airSupplyFactor = dynamicMotorLoad * airSupplyFactor * (C.AIR_SUPPLY_MULTIPLIER or 0)
            wearRate = wearRate + airSupplyFactor
        end

        -- cold engine factor
        if (spec.engineTemperature or -99) < C.COLD_MOTOR_TEMP_THRESHOLD and rpmLoad > C.COLD_MOTOR_RPM_THRESHOLD and not spec.isElectricVehicle and not self:getIsAIActive() then
            coldMotorFactor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.COLD_MOTOR_TEMP_THRESHOLD, true)
            local motorLoadInf = ADS_Utils.calculateQuadraticMultiplier(rpmLoad, C.COLD_MOTOR_RPM_THRESHOLD, false)
            coldMotorFactor = coldMotorFactor * (C.COLD_MOTOR_MULTIPLIER or 0) * motorLoadInf
            coldMotorFactor = math.min(coldMotorFactor, C.COLD_MOTOR_MULTIPLIER or coldMotorFactor)
            wearRate = wearRate + coldMotorFactor

        -- overheating engine factor
        elseif (spec.engineTemperature or -99) > C.OVERHEAT_MOTOR_THRESHOLD and motorLoad > 0.3 and not spec.isElectricVehicle then
            hotMotorFactor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.OVERHEAT_MOTOR_THRESHOLD, false, 120)
            local motorLoadInf = ADS_Utils.calculateQuadraticMultiplier(motorLoad, 0.3, false)
            hotMotorFactor = hotMotorFactor * (C.OVERHEAT_MOTOR_MULTIPLIER or C.OVERHEAT_MOTOR_MULTIPLIER or 0) * motorLoadInf
            hotMotorFactor = math.min(hotMotorFactor, C.OVERHEAT_MOTOR_MULTIPLIER or hotMotorFactor)
            wearRate = wearRate + hotMotorFactor
        end

        -- idling
        if motorLoad < C.MOTOR_IDLING_THRESHOLD and self:getLastSpeed() < 0.003 then
            wearRate = wearRate * C.MOTOR_IDLING_MULTIPLIER
        end

    else
        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER
        end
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
        airFilterClogging = spec.airFilterClogging
    })
end

function AdvancedDamageSystem:updateTransmissionSystem(dt)
    local spec = self.spec_AdvancedDamageSystem
    local spec_motorized = self.spec_motorized
    local spec_wheels = self.spec_wheels
    local C = ADS_Config.CORE.TRANSMISSION_FACTOR_DATA
    local systemData = spec.systems.transmission
    systemData.pullOverloadTimer = tonumber(systemData.pullOverloadTimer) or 0
    local vehicleHaveCVT = hasCVTTransmission(self)
    local expiredServiceFactor, pullOverloadFactor, luggingFactor, heavyTrailerFactor, wheelSlipFactor,  coldTransFactor, hotTransFactor = 0, 0, 0, 0, 0, 0, 0
    local wearRate = 1.0
    local brakeState = spec.chassisBrakeState or {}
    local isTruck = spec.isTruck == true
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

    if hasCVTAddon(self) and self.getIsMotorStarted ~= nil and self:getIsMotorStarted() then
        local spec_CVTaddon = self.spec_CVTaddon

        if self.spec_RealisticDamageSystem == nil then
            self.spec_RealisticDamageSystem = {}
        end

        local currentCVTdamage = math.clamp(tonumber(spec_CVTaddon.CVTdamage) or 0, 0, 100)
        local prevCVTdamage = math.clamp(tonumber(spec._prevCVTdamage) or currentCVTdamage, 0, 100)
        local prevStress = math.max(tonumber(spec._prevStress) or 0, 0)

        local cvtDamageDelta = math.max(currentCVTdamage - prevCVTdamage, 0)
        local normalizedCVTdamage = currentCVTdamage / 100
        local normalizedDelta = cvtDamageDelta / 100

        local systemStressMultiplier = ADS_Config.CORE.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS[systemKey] or 1.0
        local globalStressMultiplier = math.max(tonumber(ADS_Config.CORE.SYSTEM_STRESS_GLOBAL_MULTIPLIER) or 1.0, 0.001)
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

        local factorStats = ensureFactorStats(spec, self)
        local systemStats = factorStats[systemKey]
        if type(systemStats) == "table" then
            systemStats.total = (tonumber(systemStats.total) or 0) + conditionToRemove
            systemStats.stress = (tonumber(systemStats.stress) or 0) + math.max(newStress - previousStress, 0)
        end

        local motorLoad = self:getMotorLoadPercentage()
        local speed = self:getLastSpeed()
        if motorLoad < ADS_Config.CORE.ENGINE_FACTOR_DATA.MOTOR_IDLING_THRESHOLD and speed < 0.003 then
            wearRate = wearRate * C.TRANSMISSION_IDLING_MULTIPLIER
        end

    elseif self.getIsMotorStarted ~= nil and self:getIsMotorStarted() and not spec.isElectricVehicle then
        local motorLoad = self:getMotorLoadPercentage()
        local dynamicMotorLoad = spec.dynamicMotorLoad
        local lastRpm = spec_motorized.motor:getLastModulatedMotorRpm()
        local maxRpm = spec_motorized.motor.maxRpm
        local rpmLoad = lastRpm / maxRpm
        local speed = self:getLastSpeed()
        
        -- pull overload
        local pullOverloadTargetTimer = 0
        if dynamicMotorLoad >= C.PULL_OVERLOAD_THRESHOLD then
            local timerMax = tonumber(C.PULL_OVERLOAD_TIMER_MAX_EFFECT) or 90
            local timerMid = tonumber(C.PULL_OVERLOAD_TIMER_THRESHOLD) or 60
            local timerMin = math.max(timerMid - (timerMax - timerMid), 0)
            local loadMaxForTimer = 1.15
            local loadRange = math.max(loadMaxForTimer - C.PULL_OVERLOAD_THRESHOLD, 0.001)
            local loadRatio = math.clamp((dynamicMotorLoad - C.PULL_OVERLOAD_THRESHOLD) / loadRange, 0.0, 1.0)
            pullOverloadTargetTimer = timerMin + (timerMax - timerMin) * loadRatio
        end

        systemData.pullOverloadTimerMax = pullOverloadTargetTimer
        systemData.pullOverloadTimerMin = dynamicMotorLoad < C.PULL_OVERLOAD_THRESHOLD and 0 or pullOverloadTargetTimer

        if systemData.pullOverloadTimer < pullOverloadTargetTimer then
            systemData.pullOverloadTimer = math.min(systemData.pullOverloadTimer + dt / 1000, pullOverloadTargetTimer)
        elseif systemData.pullOverloadTimer > pullOverloadTargetTimer then
            systemData.pullOverloadTimer = math.max(systemData.pullOverloadTimer - dt / 1000, pullOverloadTargetTimer)
        end

        if speed > 0.5 and systemData.pullOverloadTimer > 0 then
            pullOverloadFactor = ADS_Utils.calculateQuadraticMultiplier(systemData.pullOverloadTimer, 0, false, C.PULL_OVERLOAD_TIMER_MAX_EFFECT)
            pullOverloadFactor = math.clamp(pullOverloadFactor * dynamicMotorLoad * C.PULL_OVERLOAD_MULTIPLIER, 0, C.PULL_OVERLOAD_MULTIPLIER * 5)
            wearRate = wearRate + pullOverloadFactor
        end
 
        -- lugging factor
        if dynamicMotorLoad > C.LUGGING_MOTORLOAD_THRESHOLD and rpmLoad < C.LUGGING_RPM_THRESHOLD and speed > 0.5 then
            local maxDiff = 0.6
            local minDiff = math.clamp(C.LUGGING_MOTORLOAD_THRESHOLD - C.LUGGING_RPM_THRESHOLD, 0, maxDiff)
            local currentDiff = math.clamp(dynamicMotorLoad - rpmLoad, 0.0, 1.0)
            luggingFactor = ADS_Utils.calculateQuadraticMultiplier(currentDiff, minDiff, false, maxDiff)
            local aiMultiplier = self:getIsAIActive() and 0.5 or 1.0
            luggingFactor = luggingFactor * C.LUGGING_MULTIPLIER * aiMultiplier
            wearRate = wearRate + luggingFactor
            --- tutorial timer
            spec.luggingTutorialTimer = math.min((spec.luggingTutorialTimer or 0) + dt, 5000)
        else
             spec.luggingTutorialTimer = math.max((spec.luggingTutorialTimer or 0) - dt, 0)
        end

        -- heavy trailer factor
        if trailerMass > 0.1 and hpMassRatio < heavyTrailerRatioThreshold and motorLoad > C.HEAVY_TRAILER_MOTORLOAD_THRESHOLD and speed > 0.5 then
            heavyTrailerFactor = ADS_Utils.calculateQuadraticMultiplier(hpMassRatio, heavyTrailerRatioThreshold, true, heavyTrailerFullEffectRatio)
            local loadRange = math.max(1.0 - C.HEAVY_TRAILER_MOTORLOAD_THRESHOLD, 0.001)
            local loadRatio = math.clamp((motorLoad - C.HEAVY_TRAILER_MOTORLOAD_THRESHOLD) / loadRange, 0, 1.0)
            heavyTrailerFactor = math.max(heavyTrailerFactor * C.HEAVY_TRAILER_MULTIPLIER * loadRatio, 0)
            heavyTrailerFactor = math.min(heavyTrailerFactor, C.HEAVY_TRAILER_MULTIPLIER or heavyTrailerFactor)
            wearRate = wearRate + heavyTrailerFactor
        end

        -- wheel slip factor
        if spec.wheelSlipIntensity > C.WHEEL_SLIP_THRESHOLD and speed < 20 and motorLoad > 0.5 then
            local groundFrictionCoef = spec.avgTireGroundFrictionCoeff
            wheelSlipFactor = ADS_Utils.calculateQuadraticMultiplier(spec.wheelSlipIntensity, C.WHEEL_SLIP_THRESHOLD, false)
            wheelSlipFactor = math.max(wheelSlipFactor * (C.WHEEL_SLIP_MULTIPLIER or 0) * (groundFrictionCoef ^ 2) * motorLoad, 0)
            wearRate = wearRate + wheelSlipFactor
            --- tutorial timer
            spec.wheelSlipTutorialTimer = math.min((spec.wheelSlipTutorialTimer or 0) + dt, 3000)
        else
             spec.wheelSlipTutorialTimer = math.max((spec.wheelSlipTutorialTimer or 0) - dt, 0)
        end

        if vehicleHaveCVT then
            local transmissionTemperature = AdvancedDamageSystem.sanitizeNumber(spec.transmissionTemperature, 20, -80, 180)
            -- cold CVT factor
            if transmissionTemperature < C.COLD_TRANSMISSION_THRESHOLD and rpmLoad > 0.75 and not spec.isElectricVehicle and not self:getIsAIActive() then
                coldTransFactor = ADS_Utils.calculateQuadraticMultiplier(transmissionTemperature, C.COLD_TRANSMISSION_THRESHOLD, true)
                local motorLoadInf = ADS_Utils.calculateQuadraticMultiplier(rpmLoad, 0.5, false)
                coldTransFactor = coldTransFactor * C.COLD_TRANSMISSION_MULTIPLIER * motorLoadInf
                coldTransFactor = math.min(coldTransFactor, C.COLD_TRANSMISSION_MULTIPLIER or coldTransFactor)
                wearRate = wearRate + coldTransFactor

            -- overheating CVT factor
            elseif transmissionTemperature > C.OVERHEAT_TRANSMISSION_THRESHOLD and motorLoad > 0.3 and not spec.isElectricVehicle then
                hotTransFactor = ADS_Utils.calculateQuadraticMultiplier(transmissionTemperature, C.OVERHEAT_TRANSMISSION_THRESHOLD, false, 120)
                local motorLoadInf = ADS_Utils.calculateQuadraticMultiplier(rpmLoad, 0.5, false)
                hotTransFactor = hotTransFactor * C.OVERHEAT_TRANSMISSION_MAX_MULTIPLIER * motorLoadInf
                hotTransFactor = math.min(hotTransFactor, C.OVERHEAT_TRANSMISSION_MAX_MULTIPLIER or hotTransFactor)
                wearRate = wearRate + hotTransFactor
            end
        end

        -- idling
        if motorLoad < ADS_Config.CORE.ENGINE_FACTOR_DATA.MOTOR_IDLING_THRESHOLD and speed < 0.003 then
            wearRate = wearRate * C.TRANSMISSION_IDLING_MULTIPLIER
        end

        -- service
        expiredServiceFactor = getExpiredServiceFactor(spec.serviceLevel, C.SERVICE_EXPIRED_MULTIPLIER or ADS_Config.CORE.ENGINE_FACTOR_DATA.SERVICE_EXPIRED_MULTIPLIER)
        wearRate = wearRate + expiredServiceFactor
    else
        if hasCVTAddon(self) then
            local spec_CVTaddon = self.spec_CVTaddon
            spec_CVTaddon.CVTdamage = systemData.stress / math.max(systemData.condition, 0.001) * 100
        end

        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER
        end
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        expiredServiceFactor = expiredServiceFactor,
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

function AdvancedDamageSystem:updateHydraulicsSystem(dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.hydraulics.name)
    local systemData = spec.systems.hydraulics
    local expiredServiceFactor = 0
    local C = ADS_Config.CORE.HYDRAULICS_FACTOR_DATA
    local heavyLiftFactor, operatingFactor, coldOilFactor, sharpAngleFactor, vibFactor = 0, 0, 0, 0, 0
    local ptoSharpAngleDeg = tonumber(spec.maxConnectedPtoAngleDeg or 0) or 0
    local vibState = spec.chassisVibState or {}
    local vibSignal = tonumber(vibState.signal or 0) or 0
    local vibRaw = tonumber(vibState.raw or 0) or 0
    local vibFieldMultiplier = tonumber(vibState.fieldMultiplier or 1) or 1
    local wearRate = 1.0
    local vehicleMass = self.getTotalMass ~= nil and (self:getTotalMass(true) or 0) or 0
    local heavyLiftMassRatio, operatingMassRatio = 0, 0
    
    systemData.operatingTimer = tonumber(systemData.operatingTimer) or 0

    if not systemData.enabled then
        return
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() then
        if spec.isImplementLifted or spec.isImplementOperating or spec.isPtoActive then
            -- operating and cold oil
            if spec.isImplementOperating then
                systemData.operatingTimer = math.min(systemData.operatingTimer + dt, 30000)
                operatingMassRatio = vehicleMass > 0 and (spec.operatingMass / vehicleMass) or 0
                if operatingMassRatio > C.OPERATING_FACTOR_THRESHOLD then
                    operatingFactor = ADS_Utils.calculateQuadraticMultiplier(operatingMassRatio, C.OPERATING_FACTOR_THRESHOLD, false)
                    operatingFactor = math.min(operatingFactor * (C.OPERATING_FACTOR_MULTIPLIER or 0), C.OPERATING_FACTOR_MULTIPLIER) * math.max(systemData.operatingTimer / 10000, 1)
                    wearRate = wearRate + operatingFactor
                end
                -- cold oil
                if (spec.engineTemperature or 0) < C.COLD_OIL_THRESHOLD then
                    coldOilFactor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.COLD_OIL_THRESHOLD, true)
                    coldOilFactor = coldOilFactor * (C.COLD_OIL_MULTIPLIER or 0) * (1 + ADS_Utils.calculateQuadraticMultiplier(operatingMassRatio, 0, false))
                    coldOilFactor = math.min(coldOilFactor, (C.COLD_OIL_MULTIPLIER or 0) * 2)
                    wearRate = wearRate + coldOilFactor
                end
            end

            -- heavy lift
            heavyLiftMassRatio = vehicleMass > 0 and (spec.liftedMass / vehicleMass) or 0
            if heavyLiftMassRatio > (C.HEAVY_LIFT_FACTOR_THRESHOLD or 0) then
                heavyLiftFactor = ADS_Utils.calculateQuadraticMultiplier(heavyLiftMassRatio, C.HEAVY_LIFT_FACTOR_THRESHOLD, false)
                heavyLiftFactor = heavyLiftFactor * (C.HEAVY_LIFT_FACTOR_MULTIPLIER or 0)
                heavyLiftFactor = math.min(heavyLiftFactor, C.HEAVY_LIFT_FACTOR_MULTIPLIER or heavyLiftFactor)
                wearRate = wearRate + heavyLiftFactor
            end

            -- vibration factor
            local vibThreshold = tonumber(C.VIB_FACTOR_THRESHOLD) or 0.12
            if spec.isImplementLifted and (tonumber(vibState.smoothed or 0) or 0) > vibThreshold then
                local vibMaxSignal = tonumber(C.VIB_FACTOR_MAX_SIGNAL) or 0.22
                local vibMaxForCurve = math.max(vibMaxSignal, vibThreshold + 0.001)
                local liftRatioPivot = tonumber(C.HEAVY_LIFT_FACTOR_THRESHOLD) or 0.6
                local liftRatioInfluence = 1.0
                if heavyLiftMassRatio > liftRatioPivot then
                    liftRatioInfluence = 1.0 + ADS_Utils.calculateQuadraticMultiplier(heavyLiftMassRatio, liftRatioPivot, false, 1.0)
                elseif heavyLiftMassRatio < liftRatioPivot then
                    liftRatioInfluence = 1.0 - 0.5 * ADS_Utils.calculateQuadraticMultiplier(heavyLiftMassRatio, liftRatioPivot, true, 0.0)
                end
                local vibMultiplier = (tonumber(C.VIB_FACTOR_MULTIPLIER) or 4.0) * vibFieldMultiplier * liftRatioInfluence
                vibFactor = ADS_Utils.calculateQuadraticMultiplier(tonumber(vibState.smoothed or 0) or 0, vibThreshold, false, vibMaxForCurve)
                vibFactor = vibFactor * vibMultiplier
                vibFactor = math.min(vibFactor, vibMultiplier)
                wearRate = wearRate + vibFactor
            end

            if spec.isPtoActive then
                -- pto sharp angle factor
                local ptoAngleDeg = tonumber(spec.maxConnectedPtoAngleDeg or 0) or 0
                local hasConnectedPto = spec.hasConnectedPto == true
                ptoSharpAngleDeg = ptoAngleDeg
                local sharpAngleThreshold = C.PTO_SHARP_ANGLE_FACTOR_THRESHOLD or 30
                if sharpAngleThreshold <= (2 * math.pi + 0.001) then
                    sharpAngleThreshold = math.deg(sharpAngleThreshold)
                end

                if hasConnectedPto and ptoAngleDeg > sharpAngleThreshold and not spec.isExcludedFromPTOSharpAngleFactor then
                    sharpAngleFactor = ADS_Utils.calculateQuadraticMultiplier(ptoAngleDeg, sharpAngleThreshold, false, 50)
                    sharpAngleFactor = sharpAngleFactor * (C.PTO_SHARP_ANGLE_FACTOR_MULTIPLIER or 0)
                    sharpAngleFactor = math.min(sharpAngleFactor, C.PTO_SHARP_ANGLE_FACTOR_MULTIPLIER or sharpAngleFactor)
                    wearRate = wearRate + sharpAngleFactor
                end
            end

        else
            --idling
            wearRate = wearRate * C.HYDRAULICS_IDLING_MULTIPLIER
        end

        -- service factor
        expiredServiceFactor = getExpiredServiceFactor(spec.serviceLevel, C.SERVICE_EXPIRED_MULTIPLIER)
        wearRate = wearRate + expiredServiceFactor

    else
        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER
        end
    end

    if not spec.isImplementOperating then
        systemData.operatingTimer = math.max(systemData.operatingTimer - dt / 3, 0)
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        expiredServiceFactor = expiredServiceFactor,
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

function AdvancedDamageSystem:updateCoolingSystem(dt)
    local spec = self.spec_AdvancedDamageSystem
    local spec_motorized = self.spec_motorized
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.cooling.name)
    local systemData = spec.systems.cooling
    local expiredServiceFactor = 0
    local C = ADS_Config.CORE.COOLING_FACTOR_DATA
    local highCoolingFactor, overheatFactor, coldShockFactor = 0, 0, 0
    local wearRate = 1.0

    if not systemData.enabled then
        return
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() and not spec.isElectricVehicle then
        local lastRpm = spec_motorized.motor:getLastModulatedMotorRpm()
        local maxRpm = spec_motorized.motor.maxRpm
        local rpmLoad = lastRpm / maxRpm

        -- high cooling
        if spec.thermostatState > 0.0 then
            if spec.thermostatState > C.HIGH_COOLING_FACTOR_THRESHOLD then
                highCoolingFactor = ADS_Utils.calculateQuadraticMultiplier(spec.thermostatState, C.HIGH_COOLING_FACTOR_THRESHOLD, false)
                highCoolingFactor = highCoolingFactor * (C.HIGH_COOLING_FACTOR_MULTIPLIER or 0)
                highCoolingFactor = math.min(highCoolingFactor, C.HIGH_COOLING_FACTOR_MULTIPLIER or highCoolingFactor)
                wearRate = wearRate + highCoolingFactor
            end
        end

        -- overheat
        if (spec.engineTemperature or -99) > C.OVERHEAT_FACTOR_THRESHOLD then
            overheatFactor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.OVERHEAT_FACTOR_THRESHOLD, false, 120)
            overheatFactor = overheatFactor * (C.OVERHEAT_FACTOR_MULTIPLIER or 0)
            overheatFactor = math.min(overheatFactor, C.OVERHEAT_FACTOR_MULTIPLIER or overheatFactor)
            wearRate = wearRate + overheatFactor
        end

        -- cold shock
        if (spec.engineTemperature or -99) < C.COLD_SHOCK_FACTOR_THRESHOLD and rpmLoad > 0.75 and not self:getIsAIActive() then
            coldShockFactor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.COLD_SHOCK_FACTOR_THRESHOLD, true)
            local motorLoadInf = ADS_Utils.calculateQuadraticMultiplier(rpmLoad, 0.75, false)
            coldShockFactor = coldShockFactor * (C.COLD_SHOCK_FACTOR_MULTIPLIER or 0) * motorLoadInf
            coldShockFactor = math.min(coldShockFactor, C.COLD_SHOCK_FACTOR_MULTIPLIER or coldShockFactor)
            wearRate = wearRate + coldShockFactor
        end

        -- idling
        if spec.thermostatState == 0 and overheatFactor == 0 and coldShockFactor == 0 then
            wearRate = wearRate * C.COOLING_IDLING_MULTIPLIER
        end

        -- service factor
        expiredServiceFactor = getExpiredServiceFactor(spec.serviceLevel, C.SERVICE_EXPIRED_MULTIPLIER)
        wearRate = wearRate + expiredServiceFactor
    else
        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER
        end
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        expiredServiceFactor = expiredServiceFactor,
        highCoolingFactor = highCoolingFactor,
        overheatFactor = overheatFactor,
        coldShockFactor = coldShockFactor
    })
end

function AdvancedDamageSystem:updateElectricalSystem(dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.electrical.name)
    local systemData = spec.systems.electrical
    if systemData == nil then return end
    local vibState = spec.chassisVibState or {}
    local vibSignal = tonumber(vibState.signal or 0) or 0
    local vibRaw = tonumber(vibState.raw or 0) or 0
    local vibFieldMultiplier = tonumber(vibState.fieldMultiplier or 1) or 1
    local expiredServiceFactor, weatherExposureFactor, lightsFactor, overheatFactor, crankingStressFactor, vibFactor = 0, 0, 0, 0, 0, 0
    local C = ADS_Config.CORE.ELECTRICAL_FACTOR_DATA
    local wearRate = 1.0

    if not systemData.enabled then
        return
    end

    local isOutdoor = not spec.isUnderRoof

    -- lights factor
    if self.spec_lights ~= nil and self.getLightsTypesMask ~= nil then
        local lightsSpec = self.spec_lights
        local lightsMask = tonumber(self:getLightsTypesMask()) or 0
        local maxLightStateMask = tonumber(lightsSpec.maxLightStateMask) or 0
        local activeMainLightsMask = lightsMask

        if maxLightStateMask > 0 and bitAND ~= nil then
            activeMainLightsMask = bitAND(lightsMask, maxLightStateMask)
        end

        if activeMainLightsMask > 0 then
            lightsFactor = C.LIGHTS_FACTOR_MULTIPLIER or 0
            wearRate = wearRate + lightsFactor
        end
    end

    -- weather factor
    if isOutdoor then
        local weatherType = ADS_Main.currentWeather
        if weatherType == WeatherType.RAIN then
            weatherExposureFactor = C.RAIN_FACTOR_MULTIPLIER or 0
        elseif weatherType == WeatherType.SNOW then
            weatherExposureFactor = C.SNOW_FACTOR_MULTIPLIER or 0
        elseif weatherType == WeatherType.HAIL then
            weatherExposureFactor = C.HAIL_FACTOR_MULTIPLIER or C.HALL_FACTOR_MULTIPLIER or 0
        end
        wearRate = wearRate + weatherExposureFactor
    end

    -- cranking factor
    systemData.crankingTimer = systemData.crankingTimer or 0
    if not spec.isElectricVehicle and spec.isCranking then
        systemData.crankingTimer = math.min(systemData.crankingTimer + dt, 10000)
        if systemData.crankingTimer > 3500 then
            crankingStressFactor = C.CRANKING_STRESS_MULTIPLIER
            wearRate = wearRate + crankingStressFactor
        end
    else
        systemData.crankingTimer = math.max(systemData.crankingTimer - dt / 100, 0)
    end

    if self:getIsMotorStarted() and not spec.isElectricVehicle then
        -- service factor
        expiredServiceFactor = getExpiredServiceFactor(spec.serviceLevel, C.SERVICE_EXPIRED_MULTIPLIER)
        wearRate = wearRate + expiredServiceFactor

        -- overheating engine compartment
        if (spec.engineTemperature or -99) > C.OVERHEAT_FACTOR_THRESHOLD then
            overheatFactor = ADS_Utils.calculateQuadraticMultiplier(spec.engineTemperature, C.OVERHEAT_FACTOR_THRESHOLD, false, 120)
            overheatFactor = overheatFactor * (C.OVERHEAT_FACTOR_MULTIPLIER or 0)
            overheatFactor = math.min(overheatFactor, C.OVERHEAT_FACTOR_MULTIPLIER or overheatFactor)
            wearRate = wearRate + overheatFactor
        end

        -- vibration factor
        local vibThreshold = tonumber(C.VIB_FACTOR_THRESHOLD) or 0.12
        if (tonumber(vibState.smoothed or 0) or 0) > vibThreshold then
            local vibMaxSignal = tonumber(C.VIB_FACTOR_MAX_SIGNAL) or 0.22
            local vibMaxForCurve = math.max(vibMaxSignal, vibThreshold + 0.001)
            local vibMultiplier = (tonumber(C.VIB_FACTOR_MULTIPLIER) or 4.0) * vibFieldMultiplier
            vibFactor = ADS_Utils.calculateQuadraticMultiplier(tonumber(vibState.smoothed or 0) or 0, vibThreshold, false, vibMaxForCurve)
            vibFactor = vibFactor * vibMultiplier
            vibFactor = math.min(vibFactor, vibMultiplier)
            wearRate = wearRate + vibFactor
        end

    elseif lightsFactor == 0 and crankingStressFactor == 0 then 
        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER 
        end
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        expiredServiceFactor = expiredServiceFactor,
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

function AdvancedDamageSystem:updateChassisSystem(dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.chassis.name)
    local systemData = spec.systems.chassis
    local expiredServiceFactor, vibFactor, steerLoadFactor = 0, 0, 0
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
    local isTruck = spec.isTruck == true
    local trailerMass = math.max(tonumber(brakeState.trailerMass or 0) or 0, 0)
    local hpBrakeMassRatio = isTruck
        and (tonumber(brakeState.hpGrossMassRatio or 100) or 100)
        or (tonumber(brakeState.hpTrailerMassRatio or brakeState.hpMassRatio or 100) or 100)
    local brakePedal = tonumber(brakeState.pedal or 0) or 0
    local C = ADS_Config.CORE.CHASSIS_FACTOR_DATA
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
            -- vibration
            local vibThreshold = tonumber(C.VIB_FACTOR_THRESHOLD) or 0.12
            if (tonumber(vibState.smoothed or 0) or 0) > vibThreshold then
                local vibMaxSignal = tonumber(C.VIB_FACTOR_MAX_SIGNAL) or 0.22
                local vibMaxForCurve = math.max(vibMaxSignal, vibThreshold + 0.001)
                local vibMultiplier = (tonumber(C.VIB_FACTOR_MULTIPLIER) or 4.0) * vibFieldMultiplier
                vibFactor = ADS_Utils.calculateQuadraticMultiplier(tonumber(vibState.smoothed or 0) or 0, vibThreshold, false, vibMaxForCurve)
                vibFactor = vibFactor * vibMultiplier
                vibFactor = math.min(vibFactor, vibMultiplier)
                wearRate = wearRate + vibFactor
            end

            -- braking under mass
            if trailerMass > 0.1 and brakeState.isBraking and speed > (tonumber(C.BRAKE_MASS_SPEED_THRESHOLD) or 2.0) then
                if hpBrakeMassRatio < brakeMassRatioThreshold then
                    local ratioFactor = ADS_Utils.calculateQuadraticMultiplier(hpBrakeMassRatio, brakeMassRatioThreshold, true, brakeMassFullEffectRatio)
                    local brakeInputFactor = brakePedal
                    brakeMassFactor = ratioFactor * brakeInputFactor * (tonumber(C.BRAKE_MASS_FACTOR_MULTIPLIER) or 6.0)
                    brakeMassFactor = math.min(brakeMassFactor, tonumber(C.BRAKE_MASS_FACTOR_MULTIPLIER) or brakeMassFactor)
                    wearRate = wearRate + brakeMassFactor
                end
            end

        else
            wearRate = wearRate * C.CHASSIS_IDLING_MULTIPLIER    
        end

        -- steering load at standstill / low speed
        local steerSpeedThreshold = tonumber(C.STEER_LOAD_SPEED_THRESHOLD) or 4.0
        if steerSpeedThreshold > 0 and steerState.isLowSpeedActive and steerGroundContact > 0 and steerMoving then
            steerLowSpeedFactor = ADS_Utils.calculateQuadraticMultiplier(math.clamp(speed, 0, steerSpeedThreshold), steerSpeedThreshold, true)
            if steerLowSpeedFactor > 0 then
                steerLoadFactor = steerLowSpeedFactor * steerRateFactor * (tonumber(C.STEER_LOAD_FACTOR_MULTIPLIER) or 5.0) * steerGroundFrictionFactor
                wearRate = wearRate + steerLoadFactor
            end
        end

        -- service
        if not spec.isElectricVehicle then
            expiredServiceFactor = getExpiredServiceFactor(spec.serviceLevel, C.SERVICE_EXPIRED_MULTIPLIER)
            wearRate = wearRate + expiredServiceFactor
        end
    else
        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER 
        end
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        expiredServiceFactor = expiredServiceFactor,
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

function AdvancedDamageSystem:updateFuelSystem(dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.fuel.name)
    local systemData = spec.systems.fuel
    if systemData == nil then return end
    local lowFuelStarvationFactor, coldFuelFactor = 0, 0
    local expiredServiceFactor, fuelLevel, fuelTemperature, idleDepositFactor, highPressureFactor = 0, 0, 0, 0, 0
    local currentFuelUsageRatio = 0
    local C = ADS_Config.CORE.FUEL_FACTOR_DATA
    local wearRate = 1.0
    local fuelState = spec.fuelState or {}

    if not systemData.enabled then
        return
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() and not spec.isElectricVehicle then
        local motorLoad = self:getMotorLoadPercentage()
        fuelLevel = tonumber(fuelState.level or 0) or 0
        currentFuelUsageRatio = tonumber(fuelState.currentUsageRatio or 0) or 0

        -- low fuel
        if fuelLevel < C.LOW_FUEL_THRESHOLD then
            lowFuelStarvationFactor = ADS_Utils.calculateQuadraticMultiplier(fuelLevel, C.LOW_FUEL_THRESHOLD, true)
            local motorLoadInf = 1 + ADS_Utils.calculateQuadraticMultiplier(motorLoad, 0.70, false)
            lowFuelStarvationFactor = lowFuelStarvationFactor * motorLoadInf * C.LOW_FUEL_FACTOR_MULTIPLIER
            wearRate = wearRate + lowFuelStarvationFactor
        end

        -- cold fuel factor
        fuelTemperature = tonumber(fuelState.temperature or 0) or 0
        if fuelTemperature < C.COLD_FUEL_THRESHOLD and motorLoad > 0.5 then
            coldFuelFactor = ADS_Utils.calculateQuadraticMultiplier(fuelTemperature, C.COLD_FUEL_THRESHOLD, true)
            local motorLoadInf = ADS_Utils.calculateQuadraticMultiplier(motorLoad, 0.50, false)
            coldFuelFactor = coldFuelFactor * motorLoadInf * C.COLD_FUEL_FACTOR_MULTIPLIER
            coldFuelFactor = math.min(coldFuelFactor, C.COLD_FUEL_FACTOR_MULTIPLIER or coldFuelFactor)
            wearRate = wearRate + coldFuelFactor
        end

        -- idle deposit
        local idleTimer = math.max(tonumber(fuelState.idleTimer) or 0, 0)
        if idleTimer >= C.IDLE_DEPOSIT_FACTOR_TIMER_THRESHOLD then
            idleDepositFactor = ADS_Utils.calculateQuadraticMultiplier(
                idleTimer,
                C.IDLE_DEPOSIT_FACTOR_TIMER_THRESHOLD,
                false,
                C.IDLE_DEPOSIT_FACTOR_MAX_TIMER
            )
            idleDepositFactor = idleDepositFactor * C.IDLE_DEPOSIT_FACTOR_MULTIPLIER
            wearRate = wearRate + idleDepositFactor
        end

        -- high pressure factor
        local highPressureThreshold = tonumber(C.HIGH_PRESSURE_FACTOR_THRESHOLD) or 0.8
        if currentFuelUsageRatio > highPressureThreshold then
            highPressureFactor = ADS_Utils.calculateQuadraticMultiplier(currentFuelUsageRatio, highPressureThreshold, false)
            highPressureFactor = math.min(highPressureFactor * C.HIGH_PRESSURE_FACTOR_MULTIPLIER, C.HIGH_PRESSURE_FACTOR_MULTIPLIER)
            wearRate = wearRate + highPressureFactor
        end

        -- service
        expiredServiceFactor = getExpiredServiceFactor(spec.serviceLevel, C.SERVICE_EXPIRED_MULTIPLIER)
        wearRate = wearRate + expiredServiceFactor
    else
        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER
        end
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        expiredServiceFactor = expiredServiceFactor,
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

function AdvancedDamageSystem:updateWorkProcessSystem(dt)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, spec.systems.workprocess.name)
    local systemData = ensureSystemData(spec, systemKey)
    local expiredServiceFactor = 0
    local wetCropFactor, lubricationFactor = 0, 0
    local C = ADS_Config.CORE.WORKPROCESS_FACTOR_DATA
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

    if isMotorStarted and not spec.isElectricVehicle then
        if not isTurnedOn then
            wearRate = wearRate * C.WORKPROCESSS_IDLING_MULTIPLIER
        end

        -- wetCrop
        if isTurnedOn and isWetWeather and isHarvestingInProcess then
            wetCropFactor = C.WET_CROP_FACTOR_MULTIPLIER
            wearRate = wearRate + wetCropFactor
        end

        -- lubrication
        if isTurnedOn and spec.isVehicleNeedLubricate then
            local lubricationLevel = math.clamp(tonumber(spec.lubricationLevel) or 1.0, 0.0, 1.0)
            lubricationFactor = ADS_Utils.calculateQuadraticMultiplier(lubricationLevel, 1.0, true, 0.0)
            lubricationFactor = lubricationFactor * (C.LUBRICATION_FACTOR_MULTIPLIER or 0)
            wearRate = wearRate + lubricationFactor
        end

        -- service
        expiredServiceFactor = getExpiredServiceFactor(spec.serviceLevel, C.SERVICE_EXPIRED_MULTIPLIER)
        wearRate = wearRate + expiredServiceFactor
    else
        if spec.isUnderRoof then 
            wearRate = wearRate * ADS_Config.CORE.UNDER_ROOF_DOWNTIME_MULTIPLIER 
        else
            wearRate = wearRate * ADS_Config.CORE.DOWNTIME_MULTIPLIER 
        end
    end

    self:updateSystemConditionAndStress(dt, systemKey, wearRate, {
        expiredServiceFactor = expiredServiceFactor,
        wetCropFactor = wetCropFactor,
        lubricationFactor = lubricationFactor
    })
end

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


--- Safely rebuild one registered vehicle's ADS technical history from vanilla
--- resale-price data. Operating time, age, battery charge, fuel, dirt and
--- player exclusion are deliberately preserved.
function AdvancedDamageSystem.reinitializeVehicle(vehicle)
    local blockReason = getVehicleReinitializationBlockReason(vehicle)
    if blockReason ~= nil then
        return false, nil, blockReason
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local ok, targetCondition = initializeVehicleConditionFromVanillaPrice(vehicle, true)
    if not ok then
        return false, nil, "INITIALIZATION_FAILED"
    end

    ADS_Maintenance.resetServiceState(vehicle)
    resetFactorStatsForVehicle(vehicle)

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


--- Reinitialize every currently registered, non-excluded ADS vehicle.
--- Busy vehicles are intentionally skipped instead of cancelling paid work.
function AdvancedDamageSystem.reinitializeAllVehicles()
    if g_currentMission == nil or not g_currentMission:getIsServer()
        or ADS_Main == nil or ADS_Main.vehicles == nil then
        return 0, 0, 0
    end

    local reinitializedCount = 0
    local busyCount = 0
    local skippedCount = 0

    for _, vehicle in pairs(ADS_Main.vehicles) do
        local callOk, wasReinitialized, _, reason = pcall(AdvancedDamageSystem.reinitializeVehicle, vehicle)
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
--                OVERWRITTEN FUNCTIONS
-- ==========================================================

function AdvancedDamageSystem.updateDamageAmount(wearable, superFunc, dt)
	if wearable.spec_AdvancedDamageSystem ~= nil and not wearable:getIsADSExcluded() then
		return 0
	else
		return superFunc(wearable, dt)
	end
end

function AdvancedDamageSystem.setOperatingTime(self, superFunc, operatingTime, isLoading)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and not self:getIsADSExcluded() and not isLoading and not spec._allowAdsOperatingTimeWrite then
        return
    end

    superFunc(self, operatingTime, isLoading)
end

function AdvancedDamageSystem.getSellPrice(self, superFunc)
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

function AdvancedDamageSystem:getServiceLevel()
    return self.spec_AdvancedDamageSystem.serviceLevel
end

function AdvancedDamageSystem:getConditionLevel()
    return self.spec_AdvancedDamageSystem.conditionLevel
end

function AdvancedDamageSystem:getSystemConditionLevel(systemName)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, systemName)
    return spec.systems[systemKey].condition
end

function AdvancedDamageSystem:getSystemStressLevel(systemName)
    local spec = self.spec_AdvancedDamageSystem
    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, systemName)
    return spec.systems[systemKey].stress
end

function AdvancedDamageSystem:isUnderRoofRaycastCallback()
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil then
        spec.roofRaycastHit = true
    end
end

function AdvancedDamageSystem:isUnderRoof()
    local spec = self.spec_AdvancedDamageSystem
    local node = self.rootNode
    if (node == nil or node == 0) and self.components ~= nil and self.components[1] ~= nil then
        node = self.components[1].node
    end

    if node == nil or node == 0 then
        return false
    end

    local x, y, z = getWorldTranslation(node)
    local mission = g_currentMission
    local isIndoorMask = false

    if mission ~= nil and mission.indoorMask ~= nil then
        if mission.indoorMask.getIsIndoorAtWorldPosition ~= nil then
            isIndoorMask = mission.indoorMask:getIsIndoorAtWorldPosition(x, z) == true
        else
            local handle, firstChannel, numChannels = mission.indoorMask:getDensityMapData()
            if handle ~= nil and handle ~= 0 and mission.terrainSize ~= nil and mission.terrainSize > 0 then
                local maskSize = getBitVectorMapSize(handle)
                if maskSize ~= nil and maskSize > 0 then
                    local terrainHalfSize = mission.terrainSize * 0.5
                    local worldToDensityMap = maskSize / mission.terrainSize
                    local xI = math.floor((x + terrainHalfSize) * worldToDensityMap)
                    local zI = math.floor((z + terrainHalfSize) * worldToDensityMap)

                    if xI >= 0 and xI < maskSize and zI >= 0 and zI < maskSize then
                        local maskValue = getBitVectorMapPoint(handle, xI, zI, firstChannel, numChannels)
                        local indoorValue = IndoorMask ~= nil and IndoorMask.INDOOR or 1
                        isIndoorMask = maskValue == indoorValue
                    end
                end
            end
        end
    end

    local movementVehicle = self.rootVehicle or self
    local speed = movementVehicle.getLastSpeed ~= nil and math.abs(tonumber(movementVehicle:getLastSpeed(true)) or 0) or 0
    local stationarySpeedLimit = tonumber(ADS_Config.ROOF_STATIONARY_SPEED_LIMIT) or 0.5
    local isStationary = speed <= stationarySpeedLimit

    if not isStationary then
        if spec ~= nil then
            spec.roofWasStationary = false
            spec.roofLastRaycastTime = nil
            spec.roofRaycastResult = nil
        end
        return isIndoorMask
    end

    if spec == nil then
        return isIndoorMask
    end

    local now = (mission ~= nil and mission.time) or g_time or 0
    local raycastInterval = tonumber(ADS_Config.ROOF_RAYCAST_INTERVAL) or 5000
    local lastRaycastTime = tonumber(spec.roofLastRaycastTime)
    local needsRaycast = spec.roofWasStationary ~= true
        or lastRaycastTime == nil
        or now < lastRaycastTime
        or now - lastRaycastTime >= raycastInterval

    spec.roofWasStationary = true

    if needsRaycast and raycastClosest ~= nil and CollisionFlag ~= nil then
        spec.roofLastRaycastTime = now
        spec.roofRaycastHit = false

        local roofMask = CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING
        raycastClosest(
            x,
            y + (tonumber(ADS_Config.ROOF_RAYCAST_START_OFFSET) or 1),
            z,
            0,
            1,
            0,
            tonumber(ADS_Config.ROOF_RAYCAST_DISTANCE) or 40,
            "isUnderRoofRaycastCallback",
            self,
            roofMask
        )

        spec.roofRaycastResult = spec.roofRaycastHit == true
    end

    if spec.roofRaycastResult ~= nil then
        return spec.roofRaycastResult == true
    end

    return isIndoorMask
end


function AdvancedDamageSystem.getBrandReliability(vehicle, storeItem)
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
    if year < ADS_Config.CORE.RELIABILITY_YEAR_FACTOR_THRESHOLD then
        yearFactor = math.max(ADS_Config.CORE.RELIABILITY_YEAR_FACTOR_THRESHOLD - year, 0) * ADS_Config.CORE.RELIABILITY_YEAR_FACTOR
    end

    local modelData = ADS_Config.BRANDS[name]

    if modelData ~= nil then
        return modelData[1], modelData[2]
    end

    local brandData = ADS_Config.BRANDS[brandName]

    if brandData ~= nil then
        return brandData[1], brandData[2] + yearFactor
    else
        return 1.0, 1.0
    end
end

-- ==========================================================
--                      CONSOLE COMMANDS
-- ==========================================================

AdvancedDamageSystem.ConsoleCommands = {}

function AdvancedDamageSystem.ConsoleCommands:getTargetVehicle()
    if AdvancedDamageSystem.ConsoleCommands._overrideVehicle ~= nil then
        local v = AdvancedDamageSystem.ConsoleCommands._overrideVehicle
        if v.spec_AdvancedDamageSystem ~= nil then
            return v
        end
        print("ADS Error: Override vehicle does not have AdvancedDamageSystem support.")
        return nil
    end
    local vehicle = g_localPlayer ~= nil
        and g_localPlayer.getCurrentVehicle ~= nil
        and g_localPlayer:getCurrentVehicle()
        or nil
    if not vehicle or not vehicle.spec_AdvancedDamageSystem then
        print("ADS Error: You must be in a vehicle with AdvancedDamageSystem support.")
        return nil
    end
    return vehicle
end

local function parseArguments(argString, ...)
    local extraArgs = { ... }
    local hasExtraArgs = #extraArgs > 0

    if hasExtraArgs then
        local args = {}

        local function appendToken(token)
            if token == nil then
                return
            end
            token = tostring(token)
            if token == "" then
                return
            end

            if string.find(token, "%s") then
                for splitToken in string.gmatch(token, "[^%s]+") do
                    table.insert(args, splitToken)
                end
            else
                table.insert(args, token)
            end
        end

        appendToken(argString)
        for _, extraArg in ipairs(extraArgs) do
            appendToken(extraArg)
        end

    return args
end

local function recalculateMotorPowerFromTorqueCurve(motor)
    if motor == nil or motor.torqueCurve == nil or motor.torqueCurve.keyframes == nil then
        return false
    end

    motor.peakMotorTorque = motor.torqueCurve:getMaximum()
    motor.peakMotorPower = 0
    motor.peakMotorPowerRotSpeed = 0

    local numKeyFrames = #motor.torqueCurve.keyframes
    if numKeyFrames >= 2 then
        for i = 2, numKeyFrames do
            local v0 = motor.torqueCurve.keyframes[i - 1]
            local v1 = motor.torqueCurve.keyframes[i]
            local torque0 = motor.torqueCurve:getFromKeyframes(v0, v0, i - 1, i - 1, 0)
            local torque1 = motor.torqueCurve:getFromKeyframes(v1, v1, i, i, 0)
            local rpm
            local torque

            if math.abs(torque0 - torque1) > 0.0001 then
                rpm = (v1.time * torque0 - v0.time * torque1) / (2.0 * (torque0 - torque1))
                rpm = math.min(math.max(rpm, v0.time), v1.time)
                torque = motor.torqueCurve:getFromKeyframes(v0, v1, i - 1, i, (v1.time - rpm) / (v1.time - v0.time))
            else
                rpm = v0.time
                torque = torque0
            end

            local power = torque * rpm
            if power > motor.peakMotorPower then
                motor.peakMotorPower = power
                motor.peakMotorPowerRotSpeed = rpm
            end
        end

        motor.peakMotorPower = motor.peakMotorPower * math.pi / 30
        motor.peakMotorPowerRotSpeed = motor.peakMotorPowerRotSpeed * math.pi / 30
    elseif numKeyFrames == 1 then
        local v = motor.torqueCurve.keyframes[1]
        local rotSpeed = v.time * math.pi / 30
        local torque = motor.torqueCurve:getFromKeyframes(v, v, 1, 1, 0)
        motor.peakMotorPower = rotSpeed * torque
        motor.peakMotorPowerRotSpeed = rotSpeed
    end

    return true
end

local function refreshAttachedImplementSourceMotorPeakPower(rootVehicle)
    if rootVehicle == nil or rootVehicle.getAttachedImplements == nil then
        return
    end

    local rootMotor = rootVehicle.getMotor ~= nil and rootVehicle:getMotor() or nil
    local rootPeakMotorPower = rootMotor ~= nil and rootMotor.peakMotorPower or math.huge

    for _, implement in pairs(rootVehicle:getAttachedImplements()) do
        local object = implement ~= nil and implement.object or nil
        if object ~= nil then
            if object.spec_powerConsumer ~= nil then
                object.spec_powerConsumer.sourceMotorPeakPower = rootPeakMotorPower
            end
            refreshAttachedImplementSourceMotorPeakPower(object)
        end
    end
end

local function getAttachedPlowLikeImplement(vehicle)
    if vehicle == nil then
        return nil
    end

    local selectedImplement = vehicle.getSelectedImplement ~= nil and vehicle:getSelectedImplement() or nil
    local selectedObject = selectedImplement ~= nil and selectedImplement.object or nil
    if selectedObject ~= nil and selectedObject.spec_powerConsumer ~= nil then
        return selectedObject
    end

    local attachedImplements = vehicle.getAttachedImplements ~= nil and vehicle:getAttachedImplements() or nil
    if attachedImplements == nil then
        return nil
    end

    for _, implement in pairs(attachedImplements) do
        local object = implement ~= nil and implement.object or nil
        if object ~= nil then
            if object.spec_plow ~= nil and object.spec_powerConsumer ~= nil then
                return object
            end
        end
    end

    for _, implement in pairs(attachedImplements) do
        local object = implement ~= nil and implement.object or nil
        if object ~= nil and object.spec_powerConsumer ~= nil then
            return object
        end
    end

    return nil
end

    if argString == nil or type(argString) ~= 'string' or argString == '' then
        return {}
    end

    local args = {}
    for arg in string.gmatch(argString, "[^%s]+") do
        table.insert(args, arg)
    end
    return args
end

local function parsePathTokens(path)
    local tokens = {}
    if type(path) ~= "string" or path == "" then
        return tokens
    end

    for token in string.gmatch(path, "[^%.]+") do
        local numberToken = tonumber(token)
        if numberToken ~= nil then
            table.insert(tokens, numberToken)
        else
            table.insert(tokens, token)
        end
    end

    return tokens
end

local function parseConsoleValue(rawValue)
    if rawValue == nil then
        return nil, false
    end

    local lowerValue = string.lower(tostring(rawValue))
    if lowerValue == "true" then
        return true, true
    end
    if lowerValue == "false" then
        return false, true
    end
    if lowerValue == "nil" then
        return nil, true
    end

    local numberValue = tonumber(rawValue)
    if numberValue ~= nil then
        return numberValue, true
    end

    return rawValue, true
end

local function resolvePathParent(rootTable, fullPath)
    if type(rootTable) ~= "table" then
        return nil, nil, nil, "Root is not a table."
    end

    local tokens = parsePathTokens(fullPath)
    if #tokens == 0 then
        return nil, nil, nil, "Path is empty."
    end

    local current = rootTable
    for i = 1, #tokens - 1 do
        local key = tokens[i]
        if type(current) ~= "table" then
            return nil, nil, nil, string.format("Path segment '%s' is not a table.", tostring(key))
        end

        current = current[key]
        if current == nil then
            return nil, nil, nil, string.format("Path segment '%s' does not exist.", tostring(key))
        end
    end

    return current, tokens[#tokens], tokens
end

local function getPrimaryFuelConsumerInfo(vehicle)
    if vehicle == nil or vehicle.spec_motorized == nil or vehicle.spec_motorized.consumers == nil then
        return nil, nil
    end

    local preferredTypes = {}
    if FillType ~= nil then
        if FillType.DIESEL ~= nil then table.insert(preferredTypes, FillType.DIESEL) end
        if FillType.METHANE ~= nil then table.insert(preferredTypes, FillType.METHANE) end
        if FillType.ELECTRICCHARGE ~= nil then table.insert(preferredTypes, FillType.ELECTRICCHARGE) end
    end

    local function isPreferred(fillType)
        for _, preferredType in ipairs(preferredTypes) do
            if fillType == preferredType then
                return true
            end
        end
        return false
    end

    local fallbackConsumer = nil
    local defFillType = FillType ~= nil and FillType.DEF or nil
    for _, consumer in pairs(vehicle.spec_motorized.consumers) do
        if consumer ~= nil and consumer.fillUnitIndex ~= nil and consumer.fillType ~= nil then
            if isPreferred(consumer.fillType) then
                return consumer.fillUnitIndex, consumer.fillType
            end

            if fallbackConsumer == nil and (defFillType == nil or consumer.fillType ~= defFillType) then
                fallbackConsumer = consumer
            end
        end
    end

    if fallbackConsumer ~= nil then
        return fallbackConsumer.fillUnitIndex, fallbackConsumer.fillType
    end

    return nil, nil
end

local function syncConsoleCloggingState(vehicle, spec, parent, key)
    if vehicle == nil or spec == nil or parent ~= spec then
        return false
    end

    if key ~= "radiatorClogging" and key ~= "airIntakeClogging" then
        return false
    end

    ADS_Consumptables.normalizeCloggingState(vehicle)
    return true
end

local function printSpecValueRecursive(prefix, value, visited, depth)
    visited = visited or {}
    depth = depth or 0

    if type(value) ~= "table" then
        print(string.format("%s = %s", prefix, tostring(value)))
        return
    end

    if visited[value] then
        print(string.format("%s = <recursive>", prefix))
        return
    end

    visited[value] = true
    print(string.format("%s = {", prefix))

    local keys = {}
    for key, _ in pairs(value) do
        table.insert(keys, key)
    end

    table.sort(keys, function(a, b)
        if type(a) == type(b) then
            if type(a) == "number" or type(a) == "string" then
                return a < b
            end
        end
        return tostring(a) < tostring(b)
    end)

    local indent = string.rep("  ", depth + 1)
    for _, key in ipairs(keys) do
        local childPrefix = string.format("%s[%s]", prefix, tostring(key))
        local childValue = value[key]
        if type(childValue) == "table" then
            print(string.format("%s[%s] = {", indent, tostring(key)))
            printSpecValueRecursive(indent .. "  ", childValue, visited, depth + 1)
            print(string.format("%s}", indent))
        else
            print(string.format("%s[%s] = %s", indent, tostring(key), tostring(childValue)))
        end
    end

    print(string.format("%s}", string.rep("  ", depth)))
end

function AdvancedDamageSystem.ConsoleCommands:setConfigVar(rawArgs, rawValue)
    if not g_currentMission:getIsServer() then
        ADS_ConsoleCommandEvent.sendToServer("setConfigVar", rawArgs, rawValue, nil)
        return
    end
    local path = nil
    local valueToken = nil

    if rawValue ~= nil then
        path = tostring(rawArgs)
        valueToken = tostring(rawValue)
    else
        local args = parseArguments(rawArgs)
        path = args and args[1] or nil
        valueToken = args and args[2] or nil
    end

    if path == nil or valueToken == nil then
        print("ADS Error: Usage: ads_setConfigVar <path> <value>")
        print("Example: ads_setConfigVar CORE.BASE_SYSTEMS_WEAR 0.02")
        return
    end

    local value, valueParsed = parseConsoleValue(valueToken)
    if not valueParsed then
        print("ADS Error: Failed to parse value.")
        return
    end

    local parent, key, _, err = resolvePathParent(ADS_Config, path)
    if parent == nil then
        print(string.format("ADS Error: Invalid ADS_Config path '%s': %s", path, tostring(err)))
        return
    end

    local oldValue = parent[key]
    parent[key] = value

    print(string.format("ADS: ADS_Config.%s changed: %s -> %s", path, tostring(oldValue), tostring(value)))
end

function AdvancedDamageSystem.ConsoleCommands:setSpecVar(rawArgs, rawValue)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setSpecVar", rawArgs, rawValue, vehicle) end
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local path = nil
    local valueToken = nil

    if rawValue ~= nil then
        path = tostring(rawArgs)
        valueToken = tostring(rawValue)
    else
        local args = parseArguments(rawArgs)
        path = args and args[1] or nil
        valueToken = args and args[2] or nil
    end

    if path == nil or valueToken == nil then
        print("ADS Error: Usage: ads_setSpecVar <path> <value>")
        print("Example: ads_setSpecVar systems.engine.condition 0.85")
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local value, valueParsed = parseConsoleValue(valueToken)
    if not valueParsed then
        print("ADS Error: Failed to parse value.")
        return
    end

    local parent, key, _, err = resolvePathParent(spec, path)
    if parent == nil then
        print(string.format("ADS Error: Invalid ADS spec path '%s': %s", path, tostring(err)))
        return
    end

    local oldValue = parent[key]
    parent[key] = value

    local syncedCloggingState = syncConsoleCloggingState(vehicle, spec, parent, key)

    print(string.format("ADS: spec_AdvancedDamageSystem.%s changed on '%s': %s -> %s", path, vehicle:getFullName(), tostring(oldValue), tostring(value)))
    if syncedCloggingState then
        print(string.format(
            "ADS: clogging state synced on '%s' (dirt=%.2f, radiator=%.2f, airIntake=%.2f).",
            vehicle:getFullName(),
            tonumber(vehicle.getDirtAmount ~= nil and vehicle:getDirtAmount() or 0) or 0,
            tonumber(spec.radiatorClogging) or 0,
            tonumber(spec.airIntakeClogging) or 0
        ))
    end
end

function AdvancedDamageSystem.ConsoleCommands:printSpecVar(rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("printSpecVar", rawArgs, nil, vehicle) end
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local args = parseArguments(rawArgs)
    local path = args and args[1] or nil
    if path == nil then
        print("ADS Error: Usage: ads_printSpecVar <path>")
        print("Example: ads_printSpecVar systems.engine")
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local parent, key, _, err = resolvePathParent(spec, path)
    if parent == nil then
        print(string.format("ADS Error: Invalid ADS spec path '%s': %s", path, tostring(err)))
        return
    end

    local value = parent[key]
    if value == nil then
        print(string.format("ADS: spec_AdvancedDamageSystem.%s = nil", path))
        return
    end

    if type(value) == "table" then
        print(string.format("ADS: spec_AdvancedDamageSystem.%s on '%s':", path, vehicle:getFullName()))
        printSpecValueRecursive("spec_AdvancedDamageSystem." .. path, value, {}, 0)
    else
        print(string.format(
            "ADS: spec_AdvancedDamageSystem.%s on '%s' = %s",
            path,
            vehicle:getFullName(),
            tostring(value)
        ))
    end
end





function AdvancedDamageSystem.ConsoleCommands:setSystemCondition(rawArgs, rawArgTwo)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setSystemCondition", rawArgs, rawArgTwo, vehicle) end
        return
    end
    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    
    local spec = vehicle.spec_AdvancedDamageSystem

    local function resolveSystemKey(rawSystem)
        if rawSystem == nil or rawSystem == "" then
            return nil
        end

        local normalized = string.lower(rawSystem)
        for key, _ in pairs(spec.systems or {}) do
            if string.lower(tostring(key)) == normalized then
                return key
            end
        end

        return false
    end

    local requestedSystem = args and args[1] or nil
    if requestedSystem == nil then
        print("ADS Error: Missing system. Usage: ads_setSystemCondition [system] [0.0-1.0]")
        return
    end

    local systemKey = resolveSystemKey(requestedSystem)

    if systemKey == false then
        local availableSystems = {}
        for key, _ in pairs(spec.systems or {}) do
            table.insert(availableSystems, tostring(key))
        end
        table.sort(availableSystems)
        print(string.format("ADS Error: Unknown system '%s'. Available systems: %s", tostring(requestedSystem), table.concat(availableSystems, ", ")))
        return
    end

    local value = tonumber(args and args[2] or nil)
    if value == nil or value < 0 or value > 1 then
        print("ADS Error: Invalid value. Please provide a number between 0.0 and 1.0.")
        return
    end

    local systemData = spec.systems[systemKey]
    if type(systemData) == "table" then
        systemData.condition = value
    else
        spec.systems[systemKey] = value
    end
    print(string.format("ADS: Set condition for system '%s' on '%s' to %.2f.", tostring(systemKey), vehicle:getFullName(), value))

    vehicle:updateConditionLevel()
end

function AdvancedDamageSystem.ConsoleCommands:setCondition(rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setCondition", rawArgs, nil, vehicle) end
        return
    end

    local args = parseArguments(rawArgs)
    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local targetCondition = tonumber(args and args[1] or nil)
    if targetCondition == nil or targetCondition < 0 or targetCondition > 1 then
        print("ADS Error: Invalid value. Please provide a number between 0.0 and 1.0.")
        return
    end

    local changedSystems = 0

    for _, systemData in pairs(spec.systems or {}) do
        if type(systemData) == "table" and systemData.enabled ~= false then
            systemData.condition = targetCondition
            changedSystems = changedSystems + 1
        end
    end

    if changedSystems == 0 then
        print("ADS Error: No enabled systems were found on the current vehicle.")
        return
    end

    vehicle:updateConditionLevel()
    print(string.format("ADS: Set condition for %d enabled systems on '%s' to %.3f. Final overall condition: %.3f.",
        changedSystems, vehicle:getFullName(), targetCondition, vehicle.spec_AdvancedDamageSystem.conditionLevel or 0))
end

function AdvancedDamageSystem.ConsoleCommands:setSystemStress(rawArgs, rawArgTwo)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setSystemStress", rawArgs, rawArgTwo, vehicle) end
        return
    end
    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local spec = vehicle.spec_AdvancedDamageSystem

    local function resolveSystemKey(rawSystem)
        if rawSystem == nil or rawSystem == "" then
            return nil
        end

        local normalized = string.lower(rawSystem)
        for key, _ in pairs(spec.systems or {}) do
            if string.lower(tostring(key)) == normalized then
                return key
            end
        end

        return false
    end

    local requestedSystem = args and args[1] or nil
    if requestedSystem == nil then
        print("ADS Error: Missing system. Usage: ads_setSystemStress [system] [>=0.0]")
        return
    end

    local systemKey = resolveSystemKey(requestedSystem)

    if systemKey == false then
        local availableSystems = {}
        for key, _ in pairs(spec.systems or {}) do
            table.insert(availableSystems, tostring(key))
        end
        table.sort(availableSystems)
        print(string.format("ADS Error: Unknown system '%s'. Available systems: %s", tostring(requestedSystem), table.concat(availableSystems, ", ")))
        return
    end

    local value = tonumber(args and args[2] or nil)
    if value == nil or value < 0 then
        print("ADS Error: Invalid value. Please provide a number >= 0.0.")
        return
    end

    local systemData = spec.systems[systemKey]
    if type(systemData) == "table" then
        systemData.stress = value
    else
        spec.systems[systemKey] = { condition = systemData or 1.0, stress = value }
    end
    print(string.format("ADS: Set stress for system '%s' on '%s' to %.4f.", tostring(systemKey), vehicle:getFullName(), value))
end

function AdvancedDamageSystem.ConsoleCommands:setSystemStressMultiplier(rawArgs, rawArgTwo)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setSystemStressMultiplier", rawArgs, rawArgTwo, vehicle) end
        return
    end
    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local multipliers = ADS_Config.CORE.SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS

    if multipliers == nil then
        print("ADS Error: SYSTEM_STRESS_ACCUMULATION_MULTIPLIERS is missing in config.")
        return
    end

    local value = 1.0
    if args and args[1] then
        local parsedValue = tonumber(args[1])
        if parsedValue == nil or parsedValue < 0 then
            print("ADS Error: Invalid value. Please provide a number >= 0.0.")
            return
        end
        value = parsedValue
    end

    local function resolveSystemKey(rawSystem)
        if rawSystem == nil or rawSystem == "" then
            return nil
        end

        local normalized = string.lower(rawSystem)
        for key, _ in pairs(spec.systems or {}) do
            if string.lower(tostring(key)) == normalized then
                return key
            end
        end

        return false
    end

    local requestedSystem = args and args[2] or nil
    local systemKey = resolveSystemKey(requestedSystem)

    if systemKey == false then
        local availableSystems = {}
        for key, _ in pairs(spec.systems or {}) do
            table.insert(availableSystems, tostring(key))
        end
        table.sort(availableSystems)
        print(string.format("ADS Error: Unknown system '%s'. Available systems: %s", tostring(requestedSystem), table.concat(availableSystems, ", ")))
        return
    end

    if systemKey == nil then
        for key, _ in pairs(multipliers) do
            if type(key) == "string" then
                multipliers[key] = value
            end
        end
        print(string.format("ADS: Set stress accumulation multiplier for all systems to %.4f.", value))
    else
        multipliers[systemKey] = value
        print(string.format("ADS: Set stress accumulation multiplier for system '%s' to %.4f.", tostring(systemKey), value))
    end
end


function AdvancedDamageSystem.ConsoleCommands:resetVehicle()
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("resetVehicle", nil, nil, vehicle) end
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.conditionLevel = 1.0
    spec.serviceLevel = 1.0
    vehicle:removeBreakdown()

    local currentHours = vehicle:getFormattedOperatingTime()
    local entry, wasCreated = ADS_Maintenance.resetLogCondition(vehicle, currentHours)
    if vehicle.isServer and entry ~= nil and not wasCreated then
        ADS_LogEntrySyncEvent.sendToClients(vehicle, entry)
    end

    print(string.format("ADS: Fully reset state for '%s'.", vehicle:getFullName()))
end

function AdvancedDamageSystem.ConsoleCommands:reinitializeVehicle()
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("reinitializeVehicle", nil, nil, vehicle) end
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local ok, targetCondition, reason = AdvancedDamageSystem.reinitializeVehicle(vehicle)
    if not ok then
        if reason == "BUSY" then
            print(string.format(
                "ADS Error: Cannot reinitialize '%s' while ADS service or inspection is active.",
                vehicle:getFullName()
            ))
        elseif reason == "EXCLUDED" then
            print(string.format("ADS Error: Vehicle '%s' is excluded from ADS.", vehicle:getFullName()))
        else
            print(string.format(
                "ADS Error: Failed to reinitialize '%s' (%s).",
                vehicle:getFullName(),
                tostring(reason or "UNKNOWN")
            ))
        end
        return
    end

    print(string.format(
        "ADS: Reinitialized '%s' from vanilla resale price. Target condition: %.3f, final overall condition: %.3f.",
        vehicle:getFullName(),
        targetCondition or 0,
        vehicle.spec_AdvancedDamageSystem.conditionLevel or 0
    ))
end


function AdvancedDamageSystem.ConsoleCommands:getDebugVehicleInfo(rawArgs)
    local args = parseArguments(rawArgs)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    
    local spec = vehicle.spec_AdvancedDamageSystem
    local motor = vehicle:getMotor()

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    print("--- Vehicle Debug Info ---")
    print(string.format("RawBrand: %s", g_brandManager:getBrandByIndex(vehicle:getBrand()).name))
    print(string.format("Name: %s", vehicle:getFullName()))
    print(string.format("Type/Category: %s/%s", vehicle.type.name, storeItem.categoryName))
    print(string.format("Property state: %s", vehicle.propertyState))
    print(string.format("Transmission: %s, %s, %s", motor.minForwardGearRatio, motor.gearType, motor.groupType))
    print(string.format("ADS transmission type: %s", tostring(vehicle:getTransmissionType())))
    print(string.format("XML/shop transmission name: %s", tostring(AdvancedDamageSystem.getTransmissionNameFromXML(vehicle))))

    local hasTurboBaseSound = false
    local hasTurboCurrentConfigSound = false
    local hasTurboAnyConfigSound = false
    local hasTurboLoadedSample = false
    local turboMotorConfigKey = "-"
    local turboConfigIndices = {}
    local motorConfigCount = 0

    if vehicle.xmlFile ~= nil and vehicle.xmlFile.hasProperty ~= nil then
        hasTurboBaseSound = vehicle.xmlFile:hasProperty("vehicle.motorized.sounds.blowOffValve")

        local motorConfigIndex = 1
        if vehicle.configurations ~= nil and vehicle.configurations.motor ~= nil then
            motorConfigIndex = math.max(tonumber(vehicle.configurations.motor) or 1, 1)
        end

        turboMotorConfigKey = string.format("vehicle.motorized.motorConfigurations.motorConfiguration(%d)", motorConfigIndex - 1)
        hasTurboCurrentConfigSound = vehicle.xmlFile:hasProperty(turboMotorConfigKey .. ".sounds.blowOffValve")

        local maxScanCount = 64
        for idx = 0, maxScanCount - 1 do
            local cfgKey = string.format("vehicle.motorized.motorConfigurations.motorConfiguration(%d)", idx)
            if not vehicle.xmlFile:hasProperty(cfgKey) then
                break
            end

            motorConfigCount = motorConfigCount + 1
            if vehicle.xmlFile:hasProperty(cfgKey .. ".sounds.blowOffValve") then
                hasTurboAnyConfigSound = true
                table.insert(turboConfigIndices, tostring(idx + 1))
            end
        end
    end

    local spec_motorized = vehicle.spec_motorized
    if spec_motorized ~= nil and spec_motorized.samples ~= nil then
        hasTurboLoadedSample = spec_motorized.samples.blowOffValve ~= nil
    end

    local turboConfigList = (#turboConfigIndices > 0) and table.concat(turboConfigIndices, ",") or "-"
    local hasTurbo = hasTurboBaseSound or hasTurboCurrentConfigSound or hasTurboAnyConfigSound or hasTurboLoadedSample
    print(string.format(
        "Turbo detect: %s | base=%s | cfgCurrent=%s | cfgAny=%s (%s/%d) | sample=%s | motorCfgKey=%s",
        tostring(hasTurbo),
        tostring(hasTurboBaseSound),
        tostring(hasTurboCurrentConfigSound),
        tostring(hasTurboAnyConfigSound),
        turboConfigList,
        motorConfigCount,
        tostring(hasTurboLoadedSample),
        tostring(turboMotorConfigKey)
    ))

    for _, entry in ipairs(spec.maintenanceLog) do
        for _, breakdown in pairs(entry.conditionData.selectedBreakdowns) do
            print(breakdown)
        end
    end

    if vehicle.spec_attacherJoints and vehicle.spec_attacherJoints.attachedImplements then
        for _, v in pairs(vehicle.spec_attacherJoints.attachedImplements) do
            if v.object.speedLimit ~= nil then
                print(v.object:getFullName() .. " " .. v.object.speedLimit)
            end
	    end
    end

    if args and args[1] then
        print("--------------------------")

        if vehicle.type and vehicle.type.specializationNames then
            local specNamesCopy = {}
            for _, specName in ipairs(vehicle.type.specializationNames) do
                table.insert(specNamesCopy, specName)
            end
            
            table.sort(specNamesCopy)
            
            print("Attached Specializations (" .. #specNamesCopy .. " total):")
            for i, specName in ipairs(specNamesCopy) do
                print(string.format("  %d. %s", i, specName))
            end
        else
            print("No specializations found for this vehicle type.")
        end
        
        print("--------------------------")
    end
end

function AdvancedDamageSystem.ConsoleCommands:setDirtAmount(rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setDirtAmount", rawArgs, nil, vehicle) end
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then
        print("ADS Error: No target vehicle found. Please enter a vehicle.")
        return 
    end

    if vehicle.spec_washable == nil then
        print(string.format("ADS Error: Vehicle '%s' is not washable.", vehicle:getFullName()))
        return
    end

    local args = parseArguments(rawArgs)
    
    if not args or not args[1] then
        print("ADS Error: Missing argument. Usage: ads_setDirtAmount <amount>")
        print("Please provide a dirt amount between 0.0 (clean) and 1.0 (fully dirty).")
        return
    end

    local value = tonumber(args[1])
    if value == nil or value < 0 or value > 1 then
        print("ADS Error: Invalid value. Please provide a number between 0.0 and 1.0.")
        return
    end
    
    vehicle:setDirtAmount(value)
    
    print(string.format("ADS: Set Dirt amount for '%s' to %.2f.", vehicle:getFullName(), value))
end

function AdvancedDamageSystem.ConsoleCommands:setFuelLevel(rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setFuelLevel", rawArgs, nil, vehicle) end
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local args = parseArguments(rawArgs)
    if not args or not args[1] then
        print("ADS Error: Usage: ads_setFuelLevel <value>")
        print("Value: 0.0..1.0 or 0..100 (percent)")
        print("Example: ads_setFuelLevel 0.25")
        print("Example: ads_setFuelLevel 25")
        return
    end

    local inputValue = tonumber(args[1])
    if inputValue == nil then
        print("ADS Error: Invalid value. Expected number.")
        return
    end

    if inputValue > 1 then
        if inputValue <= 100 then
            inputValue = inputValue / 100
        else
            print("ADS Error: Value must be 0.0..1.0 or 0..100.")
            return
        end
    end

    if inputValue < 0 or inputValue > 1 then
        print("ADS Error: Value must be between 0.0 and 1.0 (or 0..100%).")
        return
    end

    local fillUnitIndex, fillType = getPrimaryFuelConsumerInfo(vehicle)
    if fillUnitIndex == nil or fillType == nil then
        print(string.format("ADS Error: Fuel consumer not found for '%s'.", vehicle:getFullName()))
        return
    end

    local capacity = tonumber(vehicle:getFillUnitCapacity(fillUnitIndex)) or 0
    if capacity <= 0 then
        print(string.format("ADS Error: Invalid fuel capacity for '%s' (fillUnit %s).", vehicle:getFullName(), tostring(fillUnitIndex)))
        return
    end

    local currentLevel = tonumber(vehicle:getFillUnitFillLevel(fillUnitIndex)) or 0
    local targetLevel = math.clamp(capacity * inputValue, 0, capacity)
    local delta = targetLevel - currentLevel

    if math.abs(delta) > 0.0001 then
        vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), fillUnitIndex, delta, fillType, ToolType.UNDEFINED)
    end

    local resultLevel = tonumber(vehicle:getFillUnitFillLevel(fillUnitIndex)) or targetLevel
    local resultRatio = resultLevel / math.max(capacity, 0.0001)
    print(string.format(
        "ADS: Fuel level set on '%s' -> %.1f / %.1f L (%.1f%%), fillType=%s, fillUnit=%s",
        vehicle:getFullName(),
        resultLevel,
        capacity,
        resultRatio * 100,
        tostring(fillType),
        tostring(fillUnitIndex)
    ))
end

function AdvancedDamageSystem.ConsoleCommands:setHorsePower(rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setHorsePower", rawArgs, nil, vehicle) end
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local args = parseArguments(rawArgs)
    if not args or not args[1] then
        print("ADS Error: Usage: ads_setHorsePower <hp>")
        return
    end

    local targetHp = tonumber(args[1])
    if targetHp == nil or targetHp <= 0 then
        print("ADS Error: Horsepower must be a positive number.")
        return
    end

    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if motor == nil or motor.torqueCurve == nil or motor.torqueCurve.keyframes == nil then
        print(string.format("ADS Error: Vehicle '%s' has no editable motor torque curve.", vehicle:getFullName()))
        return
    end

    local currentPeakKw = tonumber(motor.peakMotorPower) or 0
    if currentPeakKw <= 0 then
        print(string.format("ADS Error: Vehicle '%s' has invalid peak motor power.", vehicle:getFullName()))
        return
    end

    local targetPeakKw = targetHp / 1.36
    local scale = targetPeakKw / currentPeakKw
    local scaledKeys = 0

    for _, keyframe in ipairs(motor.torqueCurve.keyframes) do
        if type(keyframe) == "table" then
            if keyframe[1] ~= nil then
                keyframe[1] = keyframe[1] * scale
                scaledKeys = scaledKeys + 1
            elseif keyframe.value ~= nil then
                keyframe.value = keyframe.value * scale
                scaledKeys = scaledKeys + 1
            end
        end
    end

    if scaledKeys == 0 then
        print(string.format("ADS Error: Failed to scale torque curve for '%s'.", vehicle:getFullName()))
        return
    end

    motor.peakMotorTorque = motor.torqueCurve:getMaximum()
    motor.peakMotorPower = 0
    motor.peakMotorPowerRotSpeed = 0

    local numKeyFrames = #motor.torqueCurve.keyframes
    if numKeyFrames >= 2 then
        for i = 2, numKeyFrames do
            local v0 = motor.torqueCurve.keyframes[i - 1]
            local v1 = motor.torqueCurve.keyframes[i]
            local torque0 = motor.torqueCurve:getFromKeyframes(v0, v0, i - 1, i - 1, 0)
            local torque1 = motor.torqueCurve:getFromKeyframes(v1, v1, i, i, 0)
            local rpm
            local torque

            if math.abs(torque0 - torque1) > 0.0001 then
                rpm = (v1.time * torque0 - v0.time * torque1) / (2.0 * (torque0 - torque1))
                rpm = math.min(math.max(rpm, v0.time), v1.time)
                torque = motor.torqueCurve:getFromKeyframes(v0, v1, i - 1, i, (v1.time - rpm) / (v1.time - v0.time))
            else
                rpm = v0.time
                torque = torque0
            end

            local power = torque * rpm
            if power > motor.peakMotorPower then
                motor.peakMotorPower = power
                motor.peakMotorPowerRotSpeed = rpm
            end
        end

        motor.peakMotorPower = motor.peakMotorPower * math.pi / 30
        motor.peakMotorPowerRotSpeed = motor.peakMotorPowerRotSpeed * math.pi / 30
    elseif numKeyFrames == 1 then
        local v = motor.torqueCurve.keyframes[1]
        local rotSpeed = v.time * math.pi / 30
        local torque = motor.torqueCurve:getFromKeyframes(v, v, 1, 1, 0)
        motor.peakMotorPower = rotSpeed * torque
        motor.peakMotorPowerRotSpeed = rotSpeed
    end

    if vehicle.updateMotorProperties ~= nil then
        vehicle:updateMotorProperties()
    end

    local function refreshAttachedPeakPower(rootVehicle)
        if rootVehicle == nil or rootVehicle.getAttachedImplements == nil then
            return
        end

        local rootPeakMotorPower = rootVehicle.getMotor ~= nil and rootVehicle:getMotor().peakMotorPower or math.huge
        for _, implement in pairs(rootVehicle:getAttachedImplements()) do
            local object = implement ~= nil and implement.object or nil
            if object ~= nil then
                if object.spec_powerConsumer ~= nil then
                    object.spec_powerConsumer.sourceMotorPeakPower = rootPeakMotorPower
                end
                refreshAttachedPeakPower(object)
            end
        end
    end

    refreshAttachedPeakPower(vehicle)

    local specMotorized = vehicle.spec_motorized
    if specMotorized ~= nil and specMotorized.motorizedNode ~= nil and I3DUtil ~= nil and I3DUtil.wakeUpObject ~= nil then
        I3DUtil.wakeUpObject(specMotorized.motorizedNode)
    end

    print(string.format(
        "ADS: Set horsepower for '%s' to %.1f hp (was %.1f hp).",
        vehicle:getFullName(),
        (tonumber(motor.peakMotorPower) or 0) * 1.36,
        currentPeakKw * 1.36
    ))
end

function AdvancedDamageSystem.ConsoleCommands:setOperatingTime(rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setOperatingTime", rawArgs, nil, vehicle) end
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local args = parseArguments(rawArgs)
    if not args or not args[1] then
        print("ADS Error: Usage: ads_setOperatingTime <hours>")
        print("Example: ads_setOperatingTime 22.1")
        return
    end

    local hours = tonumber(args[1])
    if hours == nil or hours < 0 then
        print("ADS Error: Operating time must be a number >= 0.")
        return
    end

    local operatingTimeMs = hours * 60 * 60 * 1000
    local previousOperatingTimeMs = getSyncOperatingTime(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem

    spec._allowAdsOperatingTimeWrite = true
    vehicle:setOperatingTime(operatingTimeMs, false)
    spec._allowAdsOperatingTimeWrite = false
    spec.realOperatingTime = operatingTimeMs

    if vehicle.isServer and spec.adsDirtyFlag_telemetry ~= nil then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_telemetry)
    end

    print(string.format(
        "ADS: Operating time for '%s' changed: %.2f h -> %.2f h (%.0f ms).",
        vehicle:getFullName(),
        previousOperatingTimeMs / (60 * 60 * 1000),
        operatingTimeMs / (60 * 60 * 1000),
        operatingTimeMs
    ))
end

function AdvancedDamageSystem.ConsoleCommands:setPlowMaxForce(rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setPlowMaxForce", rawArgs, nil, vehicle) end
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local args = parseArguments(rawArgs)
    if not args or not args[1] then
        print("ADS Error: Usage: ads_setPlowMaxForce <kN>")
        return
    end

    local targetMaxForce = tonumber(args[1])
    if targetMaxForce == nil or targetMaxForce < 0 then
        print("ADS Error: Max force must be a number >= 0.")
        return
    end

    local implement = nil
    if vehicle.getSelectedImplement ~= nil then
        local selectedImplement = vehicle:getSelectedImplement()
        local selectedObject = selectedImplement ~= nil and selectedImplement.object or nil
        if selectedObject ~= nil and selectedObject.spec_powerConsumer ~= nil then
            implement = selectedObject
        end
    end

    if implement == nil and vehicle.getAttachedImplements ~= nil then
        for _, attachedImplement in pairs(vehicle:getAttachedImplements()) do
            local object = attachedImplement ~= nil and attachedImplement.object or nil
            if object ~= nil and object.spec_plow ~= nil and object.spec_powerConsumer ~= nil then
                implement = object
                break
            end
        end
    end

    if implement == nil and vehicle.getAttachedImplements ~= nil then
        for _, attachedImplement in pairs(vehicle:getAttachedImplements()) do
            local object = attachedImplement ~= nil and attachedImplement.object or nil
            if object ~= nil and object.spec_powerConsumer ~= nil then
                implement = object
                break
            end
        end
    end

    if implement == nil or implement.spec_powerConsumer == nil then
        print(string.format("ADS Error: No attached plow/implement with powerConsumer found for '%s'.", vehicle:getFullName()))
        return
    end

    local specPowerConsumer = implement.spec_powerConsumer
    local previousMaxForce = tonumber(specPowerConsumer.maxForce) or 0
    specPowerConsumer.maxForce = targetMaxForce
    if specPowerConsumer.maxForceOrig ~= nil then
        specPowerConsumer.maxForceOrig = targetMaxForce
    end

    print(string.format(
        "ADS: Set maxForce for '%s' to %.2f kN (was %.2f kN).",
        implement.getFullName ~= nil and implement:getFullName() or tostring(implement.configFileName or "implement"),
        specPowerConsumer.maxForce,
        previousMaxForce
    ))
end

function AdvancedDamageSystem.ConsoleCommands:resetFactorStats()
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("resetFactorStats", nil, nil, vehicle) end
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    resetFactorStatsForVehicle(vehicle)

    print(string.format("ADS: Factor stats reset for '%s'.", vehicle:getFullName()))
end

function AdvancedDamageSystem.ConsoleCommands:toggleHudDebugView(rawArgs)
    local args = parseArguments(rawArgs)
    local requestedMode = args and args[1] and string.lower(tostring(args[1])) or nil
    local currentMode = tostring((ADS_Hud ~= nil and ADS_Hud.debugViewMode) or "default")
    local nextMode = "default"

    if requestedMode == nil or requestedMode == "" or requestedMode == "toggle" then
        if currentMode == "factorStats" then
            nextMode = "default"
        else
            nextMode = "factorStats"
        end
    elseif requestedMode == "default" or requestedMode == "normal" then
        nextMode = "default"
    elseif requestedMode == "stats" or requestedMode == "stat" or requestedMode == "factorstats" or requestedMode == "factor_stats" then
        nextMode = "factorStats"
    else
        print("ADS Error: Usage: ads_toggleHudDebugView [default|stats|toggle]")
        return
    end

    if ADS_Hud ~= nil then
        ADS_Hud.debugViewMode = nextMode
    end

    print(string.format("ADS: HUD debug view mode = %s", nextMode))
end

function AdvancedDamageSystem.ConsoleCommands:setExcluded(rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = self:getTargetVehicle()
        if vehicle then ADS_ConsoleCommandEvent.sendToServer("setExcluded", rawArgs, nil, vehicle) end
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local args = parseArguments(rawArgs)
    local rawValue = args and args[1] and string.lower(tostring(args[1])) or nil

    if rawValue == nil then
        print(string.format(
            "ADS: '%s' exclusion state: player=%s, default=%s, effective=%s. Usage: ads_setExcluded <true|false>",
            vehicle:getFullName(),
            tostring(spec.isExcludedByPlayer == true),
            tostring(spec.isExcludedByDefault == true),
            tostring(vehicle:getIsADSExcluded())
        ))
        return
    end

    local isExcluded
    if rawValue == "true" or rawValue == "1" or rawValue == "on" or rawValue == "yes" then
        isExcluded = true
    elseif rawValue == "false" or rawValue == "0" or rawValue == "off" or rawValue == "no" then
        isExcluded = false
    else
        print("ADS Error: Usage: ads_setExcluded <true|false>")
        return
    end

    local changed, reason = vehicle:setADSPlayerExcluded(isExcluded)
    if reason == "default" then
        print(string.format("ADS: '%s' is excluded automatically and cannot be changed by this command.", vehicle:getFullName()))
        return
    end

    if not changed then
        print(string.format("ADS: '%s' is already %s by the user flag.", vehicle:getFullName(), isExcluded and "excluded" or "included"))
        return
    end

    print(string.format("ADS: '%s' is now %s.", vehicle:getFullName(), isExcluded and "excluded from ADS" or "managed by ADS"))
end

function AdvancedDamageSystem.ConsoleCommands:debug()
    if not g_currentMission:getIsServer() then
        ADS_ConsoleCommandEvent.sendToServer("debug", nil, nil, nil)
        return
    end
    if ADS_Config.DEBUG then
        ADS_Config.DEBUG = false
    else
        ADS_Config.DEBUG = true
    end
end

ADS_Breakdowns.registerConsoleCommands(AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setCondition", "Sets condition for all enabled systems. Usage: ads_setCondition [0.0-1.0]", "setCondition", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setSystemCondition", "Sets system condition. Usage: ads_setSystemCondition [system] [0.0-1.0]", "setSystemCondition", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setSystemStress", "Sets system stress. Usage: ads_setSystemStress [system] [>=0.0]", "setSystemStress", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setSystemStressMultiplier", "Sets stress accumulation multiplier. Usage: ads_setSystemStressMultiplier [>=0.0] [system]", "setSystemStressMultiplier", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_resetVehicle", "Resets vehicle state.", "resetVehicle", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_reinitializeVehicle", "Reinitializes ADS condition, breakdowns and maintenance log from vanilla resale price logic.", "reinitializeVehicle", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_getDebugVehicleInfo", "Vehicle debug info", "getDebugVehicleInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setDirtAmount", "Sets vehicle dirt amount. Usage: ads_setDirtAmount [0.0-1.0]", "setDirtAmount", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setFuelLevel", "Sets vehicle fuel level. Usage: ads_setFuelLevel [0.0-1.0 or 0..100]", "setFuelLevel", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setHorsePower", "Sets horsepower on current vehicle. Usage: ads_setHorsePower [hp]", "setHorsePower", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setOperatingTime", "Sets operating time on current vehicle. Usage: ads_setOperatingTime [hours]", "setOperatingTime", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setPlowMaxForce", "Sets maxForce on selected/attached plow. Usage: ads_setPlowMaxForce [kN]", "setPlowMaxForce", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_resetFactorStats", "Resets accumulated factor stats for current vehicle.", "resetFactorStats", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_toggleHudDebugView", "Switch debug HUD view. Usage: ads_toggleHudDebugView [default|stats|toggle]", "toggleHudDebugView", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setExcluded", "Excludes or includes the current vehicle in ADS. Usage: ads_setExcluded <true|false>", "setExcluded", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_debug", "Enbales/disabled ADS debug", "debug", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setConfigVar", "Sets ADS_Config variable. Usage: ads_setConfigVar <path> <value>", "setConfigVar", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setSpecVar", "Sets ADS specialization variable on current vehicle. Usage: ads_setSpecVar <path> <value>", "setSpecVar", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_printSpecVar", "Prints ADS specialization variable on current vehicle. Usage: ads_printSpecVar <path>", "printSpecVar", AdvancedDamageSystem.ConsoleCommands)
ADS_Maintenance.registerConsoleCommands(AdvancedDamageSystem.ConsoleCommands)







