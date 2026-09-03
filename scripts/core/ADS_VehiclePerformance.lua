ADS_VehiclePerformance = ADS_VehiclePerformance or {}

local M = ADS_VehiclePerformance

local function log_dbg(...)
    if ADS_Config and ADS_Config.DEBUG then
        local args = {...}
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_VEHICLE_PERFORMANCE] " .. table.concat(args, " "))
    end
end

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    CONDITION = 1.0,
    IS_VISIBLE = false,
    IS_SELECTED_FOR_REPAIR = false
}

M.CONDITION_KINDS = {
    STATE = "STATE",
    COMPONENT = "COMPONENT"
}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function canRaiseDirtyFlag(vehicle, spec)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and spec.adsDirtyFlag_breakdowns ~= nil
end

local function serializeForDirtyCheck(breakdowns)
    local parts = {}
    local syncStep = math.max(
        tonumber(ADS_Config.BREAKDOWNS.CONDITION_SYNC_STEP) or 0.0025,
        0.000001
    )

    for id, breakdown in pairs(breakdowns or {}) do
        local condition = math.clamp(tonumber(breakdown.condition) or 1.0, 0.0, 1.0)
        condition = math.floor(condition / syncStep + 0.5) * syncStep
        local visible = breakdown.isVisible and 1 or 0
        local selected = breakdown.isSelectedForRepair and 1 or 0
        table.insert(parts, string.format(
            "%s,%.4f,%d,%d,%s",
            id,
            condition,
            visible,
            selected,
            tostring(breakdown.componentId or "")
        ))
    end

    table.sort(parts)
    return table.concat(parts, ";")
end

local function hasEnteredPlayerInVehicleChain(rootVehicle)
    if rootVehicle == nil then
        return false
    end

    if rootVehicle.getIsEntered ~= nil and rootVehicle:getIsEntered() then
        return true
    end

    if rootVehicle.getChildVehicles ~= nil then
        for _, vehicle in ipairs(rootVehicle:getChildVehicles()) do
            if vehicle ~= nil and vehicle.getIsEntered ~= nil and vehicle:getIsEntered() then
                return true
            end
        end
    end

    return false
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

function M.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#breakdowns", "Active Breakdowns")
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.debugData = {}
    spec.activeBreakdowns = {}
    spec.activeEffects = {}
    spec.effectRevision = 0
    spec.resolvedEffectCache = {}
    spec.activeIndicators = {}
    spec.activeFunctions = {}
    spec.originalFunctions = {}
    spec.extraBreakdownProbability = 0
    spec.pendingSideNotifications = {}
    spec.wheelSeizureTargetIndex = nil
    spec.pendingConditionEffectRecalculation = false
    spec.conditionEffectRecalculationTimer = 0
    spec.lastAppliedBreakdownConditions = {}
end

function M.invalidateResolvedEffects(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return 0
    end

    spec.effectRevision = math.max(math.floor(tonumber(spec.effectRevision) or 0), 0) + 1
    spec.resolvedEffectCache = type(spec.resolvedEffectCache) == "table"
        and spec.resolvedEffectCache
        or {}
    return spec.effectRevision
end

function M.normalizeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.activeBreakdowns = type(spec.activeBreakdowns) == "table" and spec.activeBreakdowns or {}
    spec.activeEffects = type(spec.activeEffects) == "table" and spec.activeEffects or {}
    spec.effectRevision = math.max(math.floor(tonumber(spec.effectRevision) or 0), 0)
    spec.resolvedEffectCache = type(spec.resolvedEffectCache) == "table"
        and spec.resolvedEffectCache
        or {}
    spec.activeIndicators = type(spec.activeIndicators) == "table" and spec.activeIndicators or {}
    spec.activeFunctions = type(spec.activeFunctions) == "table" and spec.activeFunctions or {}
    spec.originalFunctions = type(spec.originalFunctions) == "table" and spec.originalFunctions or {}
    spec.extraBreakdownProbability = tonumber(spec.extraBreakdownProbability) or 0
    spec.pendingSideNotifications = type(spec.pendingSideNotifications) == "table"
        and spec.pendingSideNotifications
        or {}

    for id, breakdown in pairs(spec.activeBreakdowns) do
        if type(breakdown) ~= "table" then
            spec.activeBreakdowns[id] = nil
        else
            breakdown.condition = math.clamp(tonumber(breakdown.condition) or M.DEFAULTS.CONDITION, 0.0, 1.0)
            breakdown.isVisible = breakdown.isVisible == true
            breakdown.isSelectedForRepair = breakdown.isSelectedForRepair == true
        end
    end

    M.invalidateResolvedEffects(vehicle)
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

function M.setBreakdownVisible(vehicle, breakdownId, isVisible)
    local breakdown = M.getActiveBreakdowns(vehicle)[breakdownId]
    if breakdown == nil or breakdown.isVisible == (isVisible == true) then
        return false
    end

    breakdown.isVisible = isVisible == true
    M.raiseDirty(vehicle)
    return true
end

function M.clearNotifications(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec ~= nil then
        spec.pendingSideNotifications = {}
    end
end

function M.setBreakdownSelectedForRepair(vehicle, breakdownId, isSelected)
    local breakdown = M.getActiveBreakdowns(vehicle)[breakdownId]
    if breakdown == nil or breakdown.isSelectedForRepair == (isSelected == true) then
        return false
    end

    breakdown.isSelectedForRepair = isSelected == true
    M.raiseDirty(vehicle)
    return true
end

function M.getActiveBreakdowns(vehicle)
    return vehicle.spec_AdvancedDamageSystem.activeBreakdowns
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    xmlFile:setValue(key .. "#breakdowns", ADS_Utils.serializeBreakdowns(spec.activeBreakdowns or {}))
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local serialized = xmlFile:getValue(key .. "#breakdowns", "")
    spec.activeBreakdowns = serialized ~= nil and serialized ~= ""
        and ADS_Utils.deserializeBreakdowns(serialized)
        or {}
    M.normalizeState(vehicle)
end

-- ==========================================================
--                   NETWORK SYNCHRONIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                       INITIAL STREAM
-- ----------------------------------------------------------

function M.writeStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteString(streamId, ADS_Utils.serializeBreakdowns(spec.activeBreakdowns or {}))
end

function M.readStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.activeBreakdowns = ADS_Utils.deserializeBreakdowns(streamReadString(streamId))
    M.normalizeState(vehicle)
    for _, breakdown in pairs(spec.activeBreakdowns or {}) do
        if type(breakdown) == "table" and breakdown.componentId ~= nil
            and ADS_Components ~= nil and ADS_Components.getComponentCondition ~= nil then
            local componentCondition = ADS_Components.getComponentCondition(vehicle, breakdown.componentId)
            if componentCondition ~= nil then
                breakdown.condition = componentCondition
            end
        end
    end
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_breakdowns) ~= 0) then
        M.writeStream(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readStream(vehicle, streamId)
        vehicle:recalculateAndApplyEffects()
        vehicle:recalculateAndApplyIndicators()
    end
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec._lastSyncBreakdowns_serialized = serializeForDirtyCheck(spec.activeBreakdowns)
end

function M.raiseDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_breakdowns)
    M.initializeSyncState(vehicle)
    return true
end

function M.markDirty(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    local serialized = serializeForDirtyCheck(spec.activeBreakdowns)
    if spec._lastSyncBreakdowns_serialized ~= serialized then
        return M.raiseDirty(vehicle)
    end

    return false
end

function M.updateActiveFunctions(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    for _, func in pairs(spec.activeFunctions or {}) do
        func(vehicle, dt)
    end
end


M.DASHBOARD = {
    ENGINE = "engine",
    WARNING = "warning",
    TRANSMISSION = "transmission",
    BRAKES = "brakes",
    BATTERY = "battery",
    COOLANT = "coolant",
    OIL = "oil"
}

M.COLORS = {
    DEFAULT = {1, 1, 1, 0.03},
    COOL = { 0.0097, 0.4287, 0.6445, 1 },
    WARNING  = { 1, 0.4287, 0.0006, 1 },
    CRITICAL = {0.8069, 0.0097, 0.0097, 1}
}

local color = ADS_VehiclePerformance.COLORS
local db = ADS_VehiclePerformance.DASHBOARD

ADS_VehiclePerformance.COLOR_PRIORITY = {
    [color.CRITICAL] = 3,
    [color.WARNING]  = 2,
    [color.COOL]     = 1,
    [color.DEFAULT]  = 0
}

-- ==========================================================
--                  PERFORMANCE REGISTRIES
-- ==========================================================

local function getTransmissionType(vehicle)
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getTransmissionType ~= nil then
        return ADS_VehicleProfile.getTransmissionType(vehicle)
    end
    return AdvancedDamageSystem.TRANSMISSION_TYPES.UNKNOWN
end

local function isPowershiftTransmission(vehicle)
    local transmissionType = getTransmissionType(vehicle)
    return transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
        or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
        or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
end

local function isVariableTransmission(vehicle)
    return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
end

function M.isEntryApplicable(vehicle, entry)
    if type(entry) ~= "table" or entry.isApplicable == nil then
        return true
    end
    if type(entry.isApplicable) == "function" then
        return entry.isApplicable(vehicle) == true
    end
    return entry.isApplicable == true
end

local function createEmptyComponentFailure(componentId)
    return {
        kind = M.CONDITION_KINDS.COMPONENT,
        componentId = componentId,
        description = "ads_log_repair_desc_generic",
        effects = {},
        indicators = {},
        inspection = {}
    }
end

-- ==========================================================
--                     EFFECT REGISTRY
-- ==========================================================

M.EFFECT_DELIVERY = {
    VALUE = "VALUE",
    HANDLER = "HANDLER",
    VALUE_AND_HANDLER = "VALUE_AND_HANDLER"
}

local valueDelivery = M.EFFECT_DELIVERY.VALUE
local handledValueDelivery = M.EFFECT_DELIVERY.VALUE_AND_HANDLER

M.EffectRegistry = {
    ALTERNATOR_HEALTH_MODIFIER = { aggregation = "min", delivery = valueDelivery },
    BRAKE_FORCE_MODIFIER = { aggregation = "min", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, soundPlayed = false } },
    BREAKDOWN_PROBABILITIES_MODIFIER = { aggregation = "sum", delivery = handledValueDelivery },
    CVT_MAX_RATIO_MODIFIER = { aggregation = "max", delivery = handledValueDelivery },
    CVT_PRESSURE_DROP_CHANCE = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, status = "IDLE" } },
    CVT_SLIP_EFFECT = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { accumulatedMod = 0.0 } },
    DARK_EXHAUST_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    ELECTRICAL_CONTACT_RESISTANCE_EFFECT = { aggregation = "min", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, status = "IDLE" } },
    EMPTY_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    ENGINE_FAILURE = { aggregation = "boolean_or", delivery = handledValueDelivery },
    ENGINE_HARD_START_MODIFIER = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, status = "IDLE", count = 0 } },
    ENGINE_HEAT_MODIFIER = { aggregation = "sum", delivery = handledValueDelivery },
    ENGINE_HESITATION_CHANCE = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, status = "IDLE", cruiseState = 0 } },
    ENGINE_KNOCKING_NOISE_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    ENGINE_LIMP_EFFECT = { aggregation = "min", delivery = handledValueDelivery },
    ENGINE_STALLS_CHANCE = { aggregation = "min", delivery = handledValueDelivery },
    ENGINE_TORQUE_MODIFIER = { aggregation = "sum", delivery = handledValueDelivery },
    FAN_CLUTCH_MODIFIER = { aggregation = "min", delivery = valueDelivery },
    FAN_CLUTCH_NOISE_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    FUEL_CONSUMPTION_MODIFIER = { aggregation = "sum", delivery = handledValueDelivery },
    GEAR_REJECTION_CHANCE = { aggregation = "min", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, status = "IDLE" } },
    GEAR_SHIFT_FAILURE_CHANCE = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, status = "IDLE" } },
    HYDRAULIC_HOLD_DRIFT_EFFECT = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { status = "IDLE", timer = 0 } },
    HYDRAULIC_SPEED_MODIFIER = { aggregation = "min", delivery = handledValueDelivery },
    IDLE_HUNTING_EFFECT = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, rpmBackup = 0 } },
    LIGHTS_FAILURE = { aggregation = "boolean_or", delivery = handledValueDelivery },
    LIGHTS_FLICKER_CHANCE = { aggregation = "min", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, status = "IDLE", maskBackup = 0 } },
    MAX_SPEED_MODIFIER = { aggregation = "max", delivery = handledValueDelivery },
    POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { timer = 0, status = "IDLE", backup = 0 } },
    PTO_AUTO_DISENGAGE_CHANCE = { aggregation = "min", delivery = handledValueDelivery, runtimeDefaults = { status = "IDLE" } },
    PTO_FAILURE = { aggregation = "max", delivery = handledValueDelivery },
    PTO_TORQUE_TRANSFER_MODIFIER = { aggregation = "max", delivery = handledValueDelivery },
    RADIATOR_HEALTH_MODIFIER = { aggregation = "min", delivery = valueDelivery },
    STEERING_SENSITIVITY_MODIFIER = { aggregation = "max", delivery = handledValueDelivery },
    STEERING_STATIC_BIAS_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    THERMOSTAT_HEALTH_MODIFIER = { aggregation = "min", delivery = valueDelivery },
    THERMOSTAT_STUCK_EFFECT = { aggregation = "min", delivery = handledValueDelivery },
    TRANASMISSION_HEAT_MODIFIER = { aggregation = "sum", delivery = handledValueDelivery },
    TRANSMISSION_SLIP_EFFECT = { aggregation = "max", delivery = handledValueDelivery, runtimeDefaults = { accumulatedMod = 0.0 } },
    TURBO_WHISTLE_NOISE_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    UNLOADING_AUGER_FAILURE = { aggregation = "boolean_or", delivery = handledValueDelivery },
    UNLOADING_SPEED_MODIFIER = { aggregation = "min", delivery = handledValueDelivery },
    VALVE_TRAIN_NOISE_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    VIBRATION_NOISE_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    WHEEL_HUB_BEARING_NOISE_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    WHEEL_SEIZURE_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    WHEEL_SEIZURE_GRIND_NOISE_EFFECT = { aggregation = "max", delivery = handledValueDelivery },
    YIELD_REDUCTION_MODIFIER = { aggregation = "sum", delivery = handledValueDelivery }
}

for _, effectDefinition in pairs(M.EffectRegistry) do
    effectDefinition.runtimeDefaults = effectDefinition.runtimeDefaults or {}
end

-- ==========================================================
--                    CONDITION REGISTRY
-- ==========================================================

M.ConditionRegistry = {


-- ----------------------------------------------------------
--                      RUNTIME STATES
-- ----------------------------------------------------------

    COLD_ENGINE ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0, max = 0 },
            },
        },
        },
        indicators = {

        },
        inspection = {

        }
    },

    DEAD_BATTERY ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_FAILURE",
            startCondition = 1.00,
            activationCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = false,
                message = "ads_breakdowns_dead_battery_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        {
            id = "LIGHTS_FAILURE",
            startCondition = 1.00,
            activationCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 1.00 }
        },
        inspection = {

        }
    },

    VOLTAGE_SAG ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "LIGHTS_FLICKER_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.1, max = 0.1 },
                duration = { min = 200, max = 200 },
            },
        },
        {
            id = "PTO_AUTO_DISENGAGE_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1, max = 1 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 10.0, max = 10.0 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 3, max = 3 },
            },
            metadata = {
                message = "ads_breakdowns_voltage_sag_message",
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 1.00 }
        },
        inspection = {

        }
    },

    INSUFFICIENT_AIR_SUPPLY ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.03, max = -0.10 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.06, max = 0.18 },
            },
        },
        {
            id = "ENGINE_HEAT_MODIFIER",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.05 },
            },
        },
        },
        indicators = {

        },
        inspection = {

        }
    },

    INSUFFICIENT_FUEL_SUPPLY ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.06, max = -0.24 },
            },
        },
        {
            id = "IDLE_HUNTING_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.10 },
                period = { min = 1800, max = 1500 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 10.0, max = 10.0 },
            },
        },
        },
        indicators = {

        },
        inspection = {

        }
    },

    OVERHEAT_PROTECTION ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_LIMP_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.2, max = -0.8 },
            },
            metadata = {
                reason = "OVERHEAT",
                message = "ads_breakdowns_overheat_protection_stage3_message",
                disableAi = true,
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = false,
                message = "ads_breakdowns_overheat_protection_stage4_message",
                reason = "OVERHEAT",
                disableAi = true,
            },
        },
        },
        indicators = {
        {
        id = db.WARNING,
        color = color.CRITICAL,
        switchOn = true,
        switchOff = false, startCondition = 1.00 }
        },
        inspection = {

        }
    },

    CYLINDER_PISTON_CRANKTRAIN_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.04, max = -0.30 },
            },
        },
        {
            id = "ENGINE_KNOCKING_NOISE_EFFECT",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.10, max = 0.85 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.03, max = 0.15 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 1.5, max = 4.0 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 0.15 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 1.0 },
                motorLoad = { min = 0.8, max = 0.5 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.00,
            activationCondition = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_engine_jam_stage1_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        {
        id = db.ENGINE,
        color = color.WARNING,
        switchOn = true,
        switchOff = false, startCondition = 0.75 },
        {
        id = db.ENGINE,
        color = color.CRITICAL,
        switchOn = true,
        switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },



-- ----------------------------------------------------------
--                 SELECTABLE: ELECTRICAL
-- ----------------------------------------------------------

    ENGINE_CONTROL_UNIT_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.10, max = -0.35 },
            },
        },
        {
            id = "DARK_EXHAUST_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.40, max = 1.0 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.2, max = 0.5 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 10.0, max = 10.0 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 2, max = 2 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_ecu_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        {
        id = db.ENGINE,
        color = color.WARNING,
        switchOn = function(vehicle)
        if vehicle.spec_motorized and vehicle:getIsMotorStarted() and vehicle:getMotorLoadPercentage() > 0.95 then
        return true
        end
        return false
        end,
        switchOff = function(vehicle)
        if vehicle.spec_motorized and vehicle:getIsMotorStarted() and vehicle:getMotorLoadPercentage() <= 0.50 then
        return true
        end
        return false
        end, startCondition = 1.00 },
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

    ENGINE_WIRING_HARNESS_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "LIGHTS_FLICKER_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 0.33 },
                duration = { min = 200, max = 300 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 3, max = 8 },
            },
        },
        {
            id = "ELECTRICAL_CONTACT_RESISTANCE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 0.1 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 30.0, max = 20.0 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = -0.10, max = -0.10 },
            },
        },
        {
            id = "LIGHTS_FAILURE",
            startCondition = 0.50,
            activationCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = false,
                message = "ads_breakdowns_corroded_wiring_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {
        { additional = "ads_inspection_hint_corroded_wiring_stage2", startCondition = 0.75 },
        { additional = "ads_inspection_hint_corroded_wiring_stage3", startCondition = 0.50 },
        { additional = "ads_inspection_hint_corroded_wiring_stage4", startCondition = 0.25 }
        }
    },

    ALTERNATOR_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ALTERNATOR_HEALTH_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.2, max = -1.0 },
            },
        },
        {
            id = "ELECTRICAL_CONTACT_RESISTANCE_EFFECT",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 2.0, max = 0.3 },
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {
        { additional = "ads_inspection_hint_alternator_regulator_failure_stage3", startCondition = 0.50 },
        { additional = "ads_inspection_hint_alternator_regulator_failure_stage4", startCondition = 0.25 }
        }
    },

-- ----------------------------------------------------------
--                         ENGINE
-- ----------------------------------------------------------

    COOLANT_PUMP_FAILURE = createEmptyComponentFailure("coolantPump"),

    STARTER_MOTOR_FAILURE = createEmptyComponentFailure("starterMotor"),

    TURBOCHARGER_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.10, max = -0.50 },
            },
        },
        {
            id = "TURBO_WHISTLE_NOISE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.25, max = 0.6 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.20, max = 0.60 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 10.0, max = 10.0 },
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {
        { additional = "ads_inspection_hint_turbocharger_malfunction_stage3", startCondition = 0.50 }
        }
    },

    ENGINE_OIL_PUMP_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.05, max = -0.45 },
            },
        },
        {
            id = "ENGINE_KNOCKING_NOISE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.30, max = 0.8 },
            },
        },
        {
            id = "ENGINE_HEAT_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.35 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 10.0, max = 10.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_oil_pump_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {
        { target = "engineOil", status = "ads_inspection_status_slightly_darkened", additional = "ads_inspection_hint_oil_pump_malfunction_stage1", startCondition = 1.00 },
        { target = "engineOil", status = "ads_inspection_status_darkened", additional = "ads_inspection_hint_oil_pump_malfunction_stage2", startCondition = 0.75 },
        { target = "engineOil", status = "ads_inspection_status_critical_condition", additional = "ads_inspection_hint_oil_pump_malfunction_stage4", startCondition = 0.50 }
        }
    },

    CYLINDER_HEAD_VALVE_TRAIN_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.04, max = -0.25 },
            },
        },
        {
            id = "VALVE_TRAIN_NOISE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.5, max = 1.0 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.20 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 0.15 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 1.0 },
                motorLoad = { min = 0.8, max = 0.5 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 10.0, max = 10.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_valve_train_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

-- ----------------------------------------------------------
--                      TRANSMISSION
-- ----------------------------------------------------------

    DRY_CLUTCH_PACK_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "TRANSMISSION_SLIP_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.20, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_transmission_slip_stage4_message",
                disableAi = true,
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.20, max = 0.50 },
            },
        },
        },
        indicators = {

        },
        inspection = {

        }
    },

    MANUAL_GEAR_SET_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "GEAR_SHIFT_FAILURE_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.10, max = 1.00 },
                duration = { min = 1500, max = 2200 },
            },
            metadata = {
                message = "ads_breakdowns_transmission_synchronizer_malfunction_stage4_message",
                disableAi = true,
            },
        },
        {
            id = "GEAR_REJECTION_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 20.0, max = 3.0 },
                duration = { min = 2000, max = 2000 },
            },
        },
        },
        indicators = {

        },
        inspection = {

        }
    },

    TRANSMISSION_HYDRAULIC_CONTROL_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.2, max = 1.0 },
                duration = { min = 700, max = 0 },
            },
            metadata = {
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {
        { additional = "ads_inspection_hint_powershift_hydraulic_pump_malfunction_stage3", startCondition = 0.50 },
        { additional = "ads_inspection_hint_powershift_hydraulic_pump_malfunction_stage4", startCondition = 0.25 }
        }
    },

    CVT_VARIATOR_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "CVT_SLIP_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.1, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_cvt_chain_wear_stage4_message",
                disableAi = true,
            },
        },
        {
            id = "TRANASMISSION_HEAT_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.15 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.20, max = 0.25 },
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

    TRANSMISSION_HYDRAULIC_CONTROL_CVT_VARIANT ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "CVT_PRESSURE_DROP_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 2.0, max = 0.1 },
                duration = { min = 200, max = 300 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.05, max = -0.3 },
            },
        },
        {
            id = "CVT_MAX_RATIO_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 0.8 },
            },
        },
        {
            id = "TRANASMISSION_HEAT_MODIFIER",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.15 },
            },
        },
        {
            id = "ENGINE_LIMP_EFFECT",
            startCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = -0.2, max = -0.2 },
            },
            metadata = {
                reason = "BREAKDOWN",
                message = "ads_breakdowns_hydraulic_control_valve_malfunction_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {
        { additional = "ads_inspection_hint_cvt_hydraulic_control_valve_malfunction_stage3", startCondition = 0.50 },
        { additional = "ads_inspection_hint_cvt_hydraulic_control_valve_malfunction_stage4", startCondition = 0.25 }
        }
    },

    POWERSHIFT_CLUTCH_PACK_FAILURE = createEmptyComponentFailure("powershiftClutchPack"),

    TORQUE_CONVERTER_FAILURE = createEmptyComponentFailure("torqueConverter"),

    POWERSHIFT_GEAR_SET_FAILURE = createEmptyComponentFailure("powershiftGearSet"),

    AUTOMATIC_GEAR_SET_FAILURE = createEmptyComponentFailure("automaticGearSet"),

    DIFFERENTIAL_FINAL_DRIVE_FAILURE = createEmptyComponentFailure("differentialFinalDrive"),

    FINAL_REDUCTION_SET_FAILURE = createEmptyComponentFailure("finalReductionSet"),

    PTO_DRIVE_SHAFT_FAILURE = createEmptyComponentFailure("ptoDriveShaft"),

    CVT_ADDON_MALFUNCTION ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "CVT_SLIP_EFFECT",
            startCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_cvt_addon_malfunction_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

-- ----------------------------------------------------------
--                       HYDRAULICS
-- ----------------------------------------------------------

    MAIN_HYDRAULIC_PUMP_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "HYDRAULIC_SPEED_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.20, max = -1.0 },
            },
            metadata = {
                message = 'ads_breakdowns_hydraulic_pump_malfunction_stage4_message',
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

    HITCH_LIFT_CYLINDERS_FAILURE  ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "HYDRAULIC_SPEED_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.10, max = -7.0 },
            },
            metadata = {
                message = 'ads_breakdowns_hydraulic_cylinder_internal_leak_stage4_message',
                disableAi = true,
            },
        },
        {
            id = "HYDRAULIC_HOLD_DRIFT_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.01, max = 1.0 },
                massRatio = { min = 0.5, max = 0.0 },
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {
        { target = "hydraulicFluid", status = "ads_inspection_status_slight_moisture", additional = "ads_inspection_hint_hydraulic_cylinder_internal_leak_stage1", startCondition = 1.00 },
        { target = "hydraulicFluid", status = "ads_inspection_status_seepage", additional = "ads_inspection_hint_hydraulic_cylinder_internal_leak_stage2", startCondition = 0.75 },
        { target = "hydraulicFluid", status = "ads_inspection_status_active_leak", additional = "ads_inspection_hint_hydraulic_cylinder_internal_leak_stage3", startCondition = 0.50 },
        { target = "hydraulicFluid", status = "ads_inspection_status_severe_leak", additional = "ads_inspection_hint_hydraulic_cylinder_internal_leak_stage4", startCondition = 0.25 }
        }
    },

    HYDRAULIC_VALVE_BLOCK_FAILURE = createEmptyComponentFailure("hydraulicValveBlock"),

    THREE_POINT_HITCH_FAILURE = createEmptyComponentFailure("threePointHitch"),

    PTO_CLUTCH_FAILURE   ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "PTO_TORQUE_TRANSFER_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.2, max = 0.6 },
            },
        },
        {
            id = "PTO_AUTO_DISENGAGE_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 24, max = 6.0 },
            },
        },
        {
            id = "PTO_FAILURE",
            startCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_pto_clutch_slip_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

-- ----------------------------------------------------------
--                        CHASSIS
-- ----------------------------------------------------------

    BRAKE_MECHANISMS_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "BRAKE_FORCE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.30, max = -1.0 },
            },
            metadata = {
                message = "ads_breakdowns_brake_malfunction_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.BRAKES, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.BRAKES, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

    BEARING_WEAR ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "WHEEL_HUB_BEARING_NOISE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 2.0 },
            },
        },
        {
            id = "VIBRATION_NOISE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 2.0 },
            },
        },
        {
            id = "MAX_SPEED_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.20 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.03, max = -0.07 },
            },
        },
        {
            id = "WHEEL_SEIZURE_GRIND_NOISE_EFFECT",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 2.5 },
            },
        },
        {
            id = "WHEEL_SEIZURE_EFFECT",
            startCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_bearing_wear_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.BRAKES, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.25 }
        },
        inspection = {

        }
    },

    FRONT_DRIVE_AXLE_FAILURE = createEmptyComponentFailure("frontDriveAxle"),

    STEERING_MECHANISM_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "STEERING_STATIC_BIAS_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.003, max = 0.03 },
            },
        },
        {
            id = "STEERING_SENSITIVITY_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.10, max = 0.99 },
            },
            metadata = {
                message = "ads_breakdowns_steering_linkage_wear_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.BRAKES, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.50 },
        { id = db.BRAKES, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.25 }
        },
        inspection = {

        }
    },

    TRACK_TENSIONER_MALFUNCTION ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "STEERING_STATIC_BIAS_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.003, max = 0.05 },
            },
        },
        {
            id = "VIBRATION_NOISE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 2.0 },
            },
        },
        {
            id = "WHEEL_SEIZURE_GRIND_NOISE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.5, max = 2.5 },
            },
        },
        {
            id = "MAX_SPEED_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.03, max = 0.15 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 0.1 },
                duration = { min = 400, max = 500 },
                amplitude = { min = 0.6, max = 0.6 },
                motorLoad = { min = 0.2, max = 0.2 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = -0.05, max = -0.1 },
            },
        },
        {
            id = "WHEEL_SEIZURE_EFFECT",
            startCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_track_tensioner_malfunction_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.BRAKES, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.50 },
        { id = db.BRAKES, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.25 }
        },
        inspection = {
        { additional = "ads_inspection_hint_track_tensioner_malfunction_stage2", startCondition = 0.75 },
        { additional = "ads_inspection_hint_track_tensioner_malfunction_stage3", startCondition = 0.50 },
        { additional = "ads_inspection_hint_track_tensioner_malfunction_stage4", startCondition = 0.25 }
        }
    },

-- ----------------------------------------------------------
--                        COOLING
-- ----------------------------------------------------------

    THERMOSTAT_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "THERMOSTAT_HEALTH_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.3, max = -0.8 },
            },
        },
        {
            id = "THERMOSTAT_STUCK_EFFECT",
            startCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = -1.0, max = -1.0 },
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.COOLANT, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.50 },
        { id = db.COOLANT, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.25 }
        },
        inspection = {

        }
    },

    RADIATOR_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "RADIATOR_HEALTH_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.1, max = -0.6 },
            },
        },
        },
        indicators = {
        { id = db.COOLANT, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.50 },
        { id = db.COOLANT, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.25 }
        },
        inspection = {
        { target = "coolant", status = "ads_inspection_status_slightly_low", additional = "ads_inspection_hint_coolant_leak_stage1", startCondition = 1.00 },
        { target = "coolant", status = "ads_inspection_status_low", additional = "ads_inspection_hint_coolant_leak_stage2", startCondition = 0.75 },
        { target = "coolant", status = "ads_inspection_status_very_low", additional = "ads_inspection_hint_coolant_leak_stage3", startCondition = 0.50 },
        { target = "coolant", status = "ads_inspection_status_critically_low", additional = "ads_inspection_hint_coolant_leak_stage4", startCondition = 0.25 }
        }
    },

    COOLING_FAN_DRIVE_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "FAN_CLUTCH_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.1, max = -0.5 },
            },
        },
        {
            id = "FAN_CLUTCH_NOISE_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.6, max = 1.0 },
            },
        },
        },
        indicators = {
        { id = db.COOLANT, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.COOLANT, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.25 }
        },
        inspection = {

        }
    },

-- ----------------------------------------------------------
--                      FUEL SYSTEM
-- ----------------------------------------------------------

    HIGH_PRESSURE_FUEL_PUMP_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "IDLE_HUNTING_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.10 },
                period = { min = 1800, max = 1500 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.05, max = -0.25 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.15, max = 1.0 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 2, max = 6 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 0.15 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 1.0 },
                motorLoad = { min = 0.8, max = 0.5 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 20.0, max = 10.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_fuel_pump_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        {
        id = db.ENGINE,
        color = color.WARNING,
        switchOn = function(vehicle)
        if vehicle.spec_motorized and vehicle:getIsMotorStarted() and vehicle:getMotorLoadPercentage() > 0.95 then
        return true
        end
        return false
        end,
        switchOff = false, startCondition = 0.75 },
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.50 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.25 }
        },
        inspection = {

        }
    },

    INJECTOR_SET_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "IDLE_HUNTING_EFFECT",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.10 },
                period = { min = 1800, max = 1800 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.08, max = -0.35 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.10, max = 0.50 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.4, max = 0.2 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 1.0 },
                motorLoad = { min = 0.9, max = 0.7 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 30.0, max = 30.0 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startCondition = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 6, max = 6 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_fuel_injector_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

    FUEL_FILTER_CLOGGING ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_HESITATION_CHANCE",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.4, max = 0.2 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 0.7 },
                motorLoad = { min = 0.9, max = 0.9 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.03, max = -0.1 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 30.0, max = 20.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_fuel_filter_clogging_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {

        },
        inspection = {

        }
    },

    FUEL_LINE_AIR_LEAK ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1, max = 3 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 0.2 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 0.7 },
                motorLoad = { min = 0.5, max = 0.5 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startCondition = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 20.0, max = 10.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_fuel_line_air_leak_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {

        },
        inspection = {

        }
    },

-- ----------------------------------------------------------
--                      WORK PROCESS
-- ----------------------------------------------------------

    HARVEST_PROCESSING_SYSTEM_WEAR  ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "YIELD_REDUCTION_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.05, max = -0.4 },
            },
            metadata = {
                message = 'ads_breakdowns_harvest_processing_system_wear_stage4_message',
                disableAi = true,
            },
        },
        },
        indicators = {
        {  id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.75 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.50 }
        },
        inspection = {

        }
    },

    UNLOADING_AUGER_MALFUNCTION ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "UNLOADING_SPEED_MODIFIER",
            startCondition = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.50, max = -0.90 },
            },
        },
        {
            id = "UNLOADING_AUGER_FAILURE",
            startCondition = 0.25,
            activationCondition = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_unloading_auger_malfunction_stage4_message",
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startCondition = 0.50 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startCondition = 0.25 }
        },
        inspection = {

        }
    },


}

local COMPONENT_FAILURE_IDS = {
    CYLINDER_PISTON_CRANKTRAIN_FAILURE = "cylinderPistonCranktrain",
    CYLINDER_HEAD_VALVE_TRAIN_FAILURE = "cylinderHeadValveTrain",
    TURBOCHARGER_FAILURE = "turbocharger",
    ENGINE_OIL_PUMP_FAILURE = "engineOilPump",
    HIGH_PRESSURE_FUEL_PUMP_FAILURE = "highPressureFuelPump",
    INJECTOR_SET_FAILURE = "injectorSet",
    RADIATOR_FAILURE = "radiator",
    COOLANT_PUMP_FAILURE = "coolantPump",
    THERMOSTAT_FAILURE = "thermostat",
    COOLING_FAN_DRIVE_FAILURE = "coolingFanDrive",
    ALTERNATOR_FAILURE = "alternator",
    STARTER_MOTOR_FAILURE = "starterMotor",
    ENGINE_CONTROL_UNIT_FAILURE = "engineControlUnit",
    ENGINE_WIRING_HARNESS_FAILURE = "engineWiringHarness",
    DRY_CLUTCH_PACK_FAILURE = "dryClutchPack",
    POWERSHIFT_CLUTCH_PACK_FAILURE = "powershiftClutchPack",
    TORQUE_CONVERTER_FAILURE = "torqueConverter",
    CVT_VARIATOR_FAILURE = "cvtVariator",
    MANUAL_GEAR_SET_FAILURE = "manualGearSet",
    POWERSHIFT_GEAR_SET_FAILURE = "powershiftGearSet",
    AUTOMATIC_GEAR_SET_FAILURE = "automaticGearSet",
    TRANSMISSION_HYDRAULIC_CONTROL_FAILURE = "transmissionHydraulicControl",
    DIFFERENTIAL_FINAL_DRIVE_FAILURE = "differentialFinalDrive",
    FINAL_REDUCTION_SET_FAILURE = "finalReductionSet",
    PTO_CLUTCH_FAILURE = "ptoClutch",
    PTO_DRIVE_SHAFT_FAILURE = "ptoDriveShaft",
    MAIN_HYDRAULIC_PUMP_FAILURE = "mainHydraulicPump",
    HYDRAULIC_VALVE_BLOCK_FAILURE = "hydraulicValveBlock",
    HITCH_LIFT_CYLINDERS_FAILURE = "hitchLiftCylinders",
    THREE_POINT_HITCH_FAILURE = "threePointHitch",
    BRAKE_MECHANISMS_FAILURE = "brakeMechanisms",
    STEERING_MECHANISM_FAILURE = "steeringMechanism",
    FRONT_DRIVE_AXLE_FAILURE = "frontDriveAxle"
}

local function markEffectsApplicable(effects, applicability)
    for _, effect in ipairs(effects or {}) do
        effect.isApplicable = applicability
    end
end

local function appendApplicableEntries(target, source, applicability)
    target = target or {}
    for _, entry in ipairs(source or {}) do
        local copy = ADS_Utils.deepCopy(entry)
        copy.isApplicable = applicability
        table.insert(target, copy)
    end
    return target
end

local function mergeTransmissionHydraulicFailure()
    local registry = M.ConditionRegistry
    local definition = registry.TRANSMISSION_HYDRAULIC_CONTROL_FAILURE
    local cvtDefinition = registry.TRANSMISSION_HYDRAULIC_CONTROL_CVT_VARIANT
    if definition == nil or cvtDefinition == nil then
        return
    end

    markEffectsApplicable(definition.effects, isPowershiftTransmission)
    for _, finding in ipairs(definition.inspection or {}) do
        finding.isApplicable = isPowershiftTransmission
    end

    definition.effects = appendApplicableEntries(
        definition.effects,
        cvtDefinition.effects,
        isVariableTransmission
    )
    definition.inspection = appendApplicableEntries(
        definition.inspection,
        cvtDefinition.inspection,
        isVariableTransmission
    )

    registry.TRANSMISSION_HYDRAULIC_CONTROL_CVT_VARIANT = nil
end

local function initializeConditionDefinitions()
    mergeTransmissionHydraulicFailure()

    for _, definition in pairs(M.ConditionRegistry) do
        definition.kind = definition.kind or M.CONDITION_KINDS.COMPONENT
        definition.description = definition.description or "ads_log_repair_desc_generic"
        definition.effects = definition.effects or {}
        definition.indicators = definition.indicators or {}
        definition.inspection = definition.inspection or {}
        for _, effect in ipairs(definition.effects) do
            if M.EffectRegistry[effect.id] == nil then
                print(string.format(
                    "[ADS_VEHICLE_PERFORMANCE] Missing effect definition '%s'",
                    tostring(effect.id)
                ))
            end
            local message = effect.metadata ~= nil and effect.metadata.message or nil
            local messageStage = tonumber(message ~= nil and string.match(message, "_stage(%d+)_") or nil)
            if message ~= nil then
                effect.metadataCondition = tonumber(effect.metadataCondition)
                    or (messageStage ~= nil and math.clamp(1 - (messageStage - 1) / 4, 0, 1))
                    or effect.startCondition
            end
        end
    end

    for failureId, componentId in pairs(COMPONENT_FAILURE_IDS) do
        local definition = M.ConditionRegistry[failureId]
        if definition == nil then
            print(string.format(
                "[ADS_VEHICLE_PERFORMANCE] Missing component failure '%s' for component '%s'",
                failureId,
                componentId
            ))
        else
            definition.kind = M.CONDITION_KINDS.COMPONENT
            definition.componentId = componentId
            definition.progressMultiplier = 1.0
        end
    end
end

initializeConditionDefinitions()

-- ==========================================================
--               STATE BREAKDOWN SYNCHRONIZATION
-- ==========================================================

function M.syncColdEngineEffect(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return end

    if vehicle.isServer then
        local engTemp = AdvancedDamageSystem.sanitizeNumber(spec.rawEngineTemperature or spec.engineTemperature, -99, -99, 160)
        local breakdownId = 'COLD_ENGINE'

        if engTemp <= -10 then
            local condition = math.clamp((engTemp + 30) / 20, 0, 1)
            if not vehicle:hasBreakdown(breakdownId) then
                vehicle:addBreakdown(breakdownId, { condition = condition })
            else
                vehicle:setBreakdownCondition(breakdownId, condition)
            end
        elseif engTemp > -10 and vehicle:hasBreakdown(breakdownId) then
            vehicle:removeBreakdown(breakdownId)
        end
    end
end

function M.syncOverheatProtection(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return end
    local rawEngineTemp = AdvancedDamageSystem.sanitizeNumber(spec.rawEngineTemperature or spec.engineTemperature, 20, -80, 160)
    local rawTransmissionTemp = nil
    if AdvancedDamageSystem.hasCVTTransmission(vehicle)
            and not AdvancedDamageSystem.hasCVTAddon(vehicle) then
        rawTransmissionTemp = AdvancedDamageSystem.sanitizeNumber(spec.rawTransmissionTemperature or spec.transmissionTemperature, 20, -80, 180)
    end

    local hottestTemperature = math.max(rawEngineTemp, rawTransmissionTemp or -80)

    if vehicle.isServer and spec.year >= 2000 then
        local overheatProtectionId = 'OVERHEAT_PROTECTION'
        local overheatProtection = vehicle:getActiveBreakdowns()[overheatProtectionId]
        if overheatProtection and hottestTemperature < 100 then
            vehicle:removeBreakdown(overheatProtectionId)
        end
        if vehicle:getIsMotorStarted() then
            if hottestTemperature > 105 and not overheatProtection then
                vehicle:addBreakdown(overheatProtectionId, {
                    condition = math.clamp(1 - (hottestTemperature - 105) / 25, 0, 1)
                })
                if vehicle.getIsControlled ~= nil and vehicle:getIsControlled() then
                    g_soundManager:playSample(spec.samples.alarm)
                end
            elseif overheatProtection then
                if vehicle:getCruiseControlState() ~= 0 then
                    vehicle:setCruiseControlState(0, true)
                end
                local condition = math.clamp(1 - (hottestTemperature - 105) / 25, 0, 1)
                vehicle:setBreakdownCondition(overheatProtectionId, condition)
            end
        end
    else
        if vehicle.isServer then
            local engineFailedEffect = spec.activeEffects.ENGINE_FAILURE
            if rawEngineTemp > 125 and not engineFailedEffect then
                if math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, 3) then
                    vehicle:addBreakdown('CYLINDER_PISTON_CRANKTRAIN_FAILURE')
                end
            end
        end
    end
end

function M.syncInsufficientAirSupplyEffect(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then return end

    local breakdownId = 'INSUFFICIENT_AIR_SUPPLY'
    local threshold = ADS_Config.FACTORS.AIR_RESTRICTION.AIR_SUPPLY_THRESHOLD

    local engineAirSupplyLevel = math.clamp(tonumber(spec.engineAirSupplyLevel) or 1.0, 0.0, 1.0)
    if engineAirSupplyLevel < threshold then
        local condition = math.clamp(engineAirSupplyLevel / threshold, 0, 1)
        if not vehicle:hasBreakdown(breakdownId) then
            vehicle:addBreakdown(breakdownId, { condition = condition })
        else
            vehicle:setBreakdownCondition(breakdownId, condition)
        end
    else
        if vehicle:hasBreakdown(breakdownId) then
            vehicle:removeBreakdown(breakdownId)
        end
    end
end

function M.syncInsufficientFuelSupplyEffect(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then return end

    local breakdownId = "INSUFFICIENT_FUEL_SUPPLY"
    local threshold = math.clamp(
        tonumber(ADS_Config.FACTORS.FUEL_FILTER_RESTRICTION.CLOGGING_THRESHOLD) or 0.5,
        0.0,
        1.0
    )
    local fuelFilterClogging = math.clamp(tonumber(spec.consumables.fuelFilter.clogging) or 0, 0.0, 1.0)
    if fuelFilterClogging < threshold then
        if vehicle:hasBreakdown(breakdownId) then
            vehicle:removeBreakdown(breakdownId)
        end
        return
    end

    local condition = math.clamp(1 - (fuelFilterClogging - threshold) / math.max(1 - threshold, 0.000001), 0, 1)
    if not vehicle:hasBreakdown(breakdownId) then
        vehicle:addBreakdown(breakdownId, { condition = condition })
    else
        vehicle:setBreakdownCondition(breakdownId, condition)
    end
end

function M.syncCVTaddonBreakdown(vehicle)
    if not AdvancedDamageSystem.hasCVTAddon(vehicle) then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then return end

    local breakdownId = 'CVT_ADDON_MALFUNCTION'
    local spec_CVTaddon = vehicle.spec_CVTaddon
    if spec_CVTaddon ~= nil then
        local shouldHaveBreakdown = spec_CVTaddon.CVTdamage > 60.0
        local condition = math.clamp(1 - (spec_CVTaddon.CVTdamage - 60) / 40, 0, 1)

        if shouldHaveBreakdown and not vehicle:hasBreakdown(breakdownId) then
            vehicle:addBreakdown(breakdownId, { condition = condition })
        elseif not shouldHaveBreakdown and vehicle:hasBreakdown(breakdownId) then
            vehicle:removeBreakdown(breakdownId)
        elseif shouldHaveBreakdown and vehicle:hasBreakdown(breakdownId) then
            vehicle:setBreakdownCondition(breakdownId, condition)
        end
    else
        if vehicle:hasBreakdown(breakdownId) then
            vehicle:removeBreakdown(breakdownId)
        end
    end
end

-- ==========================================================
--                    BREAKDOWN LIFECYCLE
-- ==========================================================

local function getConditionDefinition(conditionId)
    return M.ConditionRegistry[conditionId]
end

M.getConditionDefinition = getConditionDefinition

function M.isComponentBreakdown(breakdownId)
    local definition = getConditionDefinition(breakdownId)
    return definition ~= nil and definition.kind == M.CONDITION_KINDS.COMPONENT
end

function M.addBreakdown(self, breakdownId, options)
    local spec = self.spec_AdvancedDamageSystem
    if not spec then return end

    options = type(options) == "table" and options or {}

    local activeBreakdowns = self:getActiveBreakdowns()
    local activeBreakdownsCount = 0
    for activeId, breakdownData in pairs(activeBreakdowns) do
        if type(breakdownData) == "table" and M.isComponentBreakdown(activeId) then
            activeBreakdownsCount = activeBreakdownsCount + 1
        end
    end

    local registryEntry = getConditionDefinition(breakdownId)
    if registryEntry == nil then
        log_dbg("addBreakdown skipped: unknown breakdown id:", tostring(breakdownId))
        return
    end

    local isComponentBreakdown = registryEntry.kind == M.CONDITION_KINDS.COMPONENT
    if activeBreakdownsCount >= ADS_Config.BREAKDOWNS.CONCURRENT_BREAKDOWN_LIMIT_PER_VEHICLE
        and isComponentBreakdown then
        return nil
    end

    if self:hasBreakdown(breakdownId) then
        return
    end

    spec.activeBreakdowns[breakdownId] = {
        condition = math.clamp(tonumber(options.condition) or 1.0, 0.0, 1.0),
        isVisible = ADS_Utils.normalizeBoolValue(options.isVisible, false),
        isSelectedForRepair = ADS_Utils.normalizeBoolValue(options.isSelectedForRepair, true),
        componentId = options.componentId or registryEntry.componentId
    }

    M.invalidateResolvedEffects(self)
    self:recalculateAndApplyEffects()

    M.raiseDirty(self)
    return true
end

function M.removeBreakdown(self, ...)
    local spec = self.spec_AdvancedDamageSystem
    if not spec or not spec.activeBreakdowns or next(spec.activeBreakdowns) == nil then
        return
    end

    local idsToRemove = {...}

    if #idsToRemove == 0 then
        spec.activeBreakdowns = {}
        M.invalidateResolvedEffects(self)
        self:recalculateAndApplyEffects()
        M.raiseDirty(self)
        return
    end

    local removedCount = 0
    for _, id in ipairs(idsToRemove) do
        if spec.activeBreakdowns[id] then
            spec.activeBreakdowns[id] = nil
            removedCount = removedCount + 1
        end
    end

    if removedCount > 0 then
        M.invalidateResolvedEffects(self)
        self:recalculateAndApplyEffects()
        M.raiseDirty(self)
    else
    end
end

function M.hasBreakdown(self, breakdownId)
    local spec = self.spec_AdvancedDamageSystem
    if not spec or not spec.activeBreakdowns or next(spec.activeBreakdowns) == nil then
        return false
    end

    if breakdownId == nil then
        for activeBreakdownId, _ in pairs(spec.activeBreakdowns) do
            if M.isComponentBreakdown(activeBreakdownId) then
                return true
            end
        end

        return false
    end

    return spec.activeBreakdowns[breakdownId] ~= nil
end

function M.hasEffect(self, effectId)
    local spec = self.spec_AdvancedDamageSystem
    if not spec or not spec.activeEffects or next(spec.activeEffects) == nil then
        return false
    end

    if effectId == nil then
        return next(spec.activeEffects) ~= nil
    end

    return spec.activeEffects[effectId] ~= nil
end

function M.setBreakdownCondition(self, breakdownId, condition, immediate)
    local breakdown = self:getActiveBreakdowns()[breakdownId]
    if breakdown == nil or not self.isServer then
        return false
    end

    local newCondition = math.clamp(tonumber(condition) or breakdown.condition or 1.0, 0.0, 1.0)
    local oldCondition = math.clamp(tonumber(breakdown.condition) or 1.0, 0.0, 1.0)
    if math.abs(newCondition - oldCondition) < 0.000001 then
        return false
    end

    breakdown.condition = newCondition
    M.invalidateResolvedEffects(self)
    local definition = getConditionDefinition(breakdownId)
    local crossedThreshold = M.didCrossEffectThreshold(definition, oldCondition, newCondition)
    M.requestEffectsRecalculation(self, immediate == true or crossedThreshold)
    M.markDirty(self)
    return true
end

local function applyCurve(progress, curve)
    progress = math.clamp(tonumber(progress) or 0, 0, 1)
    if curve == "quadratic" then
        return progress * progress
    end
    return progress
end

local function getSeverity(condition, startCondition, curve)
    startCondition = math.clamp(tonumber(startCondition) or 1.0, 0.000001, 1.0)
    condition = math.clamp(tonumber(condition) or 1.0, 0.0, 1.0)
    if condition > startCondition then
        return nil
    end
    return applyCurve((startCondition - condition) / startCondition, curve)
end

local function interpolateParameter(parameter, progress)
    if type(parameter) ~= "table" then
        return parameter
    end
    local minimum = tonumber(parameter.min)
    local maximum = tonumber(parameter.max)
    if minimum == nil or maximum == nil then
        return parameter.min
    end
    return minimum + (maximum - minimum) * progress
end

local function createCalculatedEffect(vehicle, effectDefinition, condition)
    if not M.isEntryApplicable(vehicle, effectDefinition) then
        return nil
    end

    local effectRule = M.EffectRegistry[effectDefinition.id]
    if effectRule == nil then
        return nil
    end

    local activationCondition = effectDefinition.activationCondition
    if activationCondition ~= nil and condition > activationCondition then
        return nil
    end

    local progress = getSeverity(condition, effectDefinition.startCondition, effectDefinition.curve)
    if progress == nil then
        return nil
    end

    local effect = {
        id = effectDefinition.id,
        extraData = {},
        calculatedExtraDataKeys = {},
        runtimeDefaults = ADS_Utils.deepCopy(effectRule.runtimeDefaults),
        severity = progress
    }
    local metadataCondition = tonumber(effectDefinition.metadataCondition)
    if metadataCondition == nil or condition <= metadataCondition then
        effect.extraData = ADS_Utils.deepCopy(effectDefinition.metadata or {})
        for key, _ in pairs(effectDefinition.metadata or {}) do
            effect.calculatedExtraDataKeys[key] = true
        end
    end
    for key, value in pairs(effect.runtimeDefaults) do
        if effect.extraData[key] == nil then
            effect.extraData[key] = ADS_Utils.deepCopy(value)
        end
    end
    for key, parameter in pairs(effectDefinition.parameters or {}) do
        local value = interpolateParameter(parameter, progress)
        if key == "value" then
            effect.value = value
        else
            effect.extraData[key] = value
            effect.calculatedExtraDataKeys[key] = true
        end
    end
    effect.value = effect.value or 0
    return effect
end

local function copyCalculatedEffect(target, source)
    local runtime = target.extraData or {}
    for key, _ in pairs(target.calculatedExtraDataKeys or {}) do
        if source.calculatedExtraDataKeys[key] ~= true then
            runtime[key] = nil
        end
    end
    for key, value in pairs(source.runtimeDefaults or {}) do
        if runtime[key] == nil then
            runtime[key] = ADS_Utils.deepCopy(value)
        end
    end
    for key, _ in pairs(source.calculatedExtraDataKeys or {}) do
        local value = source.extraData ~= nil and source.extraData[key] or nil
        runtime[key] = ADS_Utils.deepCopy(value)
    end
    target.id = source.id
    target.value = source.value
    target.severity = source.severity
    target.calculatedExtraDataKeys = source.calculatedExtraDataKeys
    target.runtimeDefaults = source.runtimeDefaults
    target.extraData = runtime
    return target
end

local function aggregateEffect(aggregatedEffects, candidate)
    local effectId = candidate.id
    local effectRule = M.EffectRegistry[effectId]
    if effectRule == nil then
        return
    end

    local existing = aggregatedEffects[effectId]
    if existing == nil then
        aggregatedEffects[effectId] = candidate
        return
    end

    local strategy = effectRule.aggregation
    local function adoptExtraData()
        existing.extraData = candidate.extraData
        existing.calculatedExtraDataKeys = candidate.calculatedExtraDataKeys
        existing.runtimeDefaults = candidate.runtimeDefaults
        existing.severity = candidate.severity
    end
    if strategy == "sum" then
        if math.abs(candidate.value) > math.abs(existing.value) then
            adoptExtraData()
        end
        existing.value = existing.value + candidate.value
    elseif strategy == "multiply" then
        if math.abs(candidate.value - 1) > math.abs(existing.value - 1) then
            adoptExtraData()
        end
        existing.value = existing.value * candidate.value
    elseif strategy == "min" then
        if candidate.value < existing.value then
            aggregatedEffects[effectId] = candidate
        end
    elseif strategy == "max" then
        if candidate.value > existing.value then
            aggregatedEffects[effectId] = candidate
        end
    elseif strategy == "boolean_or" then
        local existingActive = existing.value ~= false and existing.value ~= 0
        local candidateActive = candidate.value ~= false and candidate.value ~= 0
        existing.value = existingActive or candidateActive
        if candidateActive and not existingActive then
            adoptExtraData()
        elseif candidateActive and effectId == "ENGINE_FAILURE" then
            local existingStarter = existing.extraData ~= nil and existing.extraData.starter == true
            local candidateStarter = candidate.extraData ~= nil and candidate.extraData.starter == true
            if existingStarter and not candidateStarter then
                adoptExtraData()
            elseif existing.extraData ~= nil and candidate.extraData ~= nil then
                existing.extraData.starter = existingStarter or candidateStarter
                existing.extraData.disableAi = existing.extraData.disableAi == true
                    or candidate.extraData.disableAi == true
            end
        end
    end
end

local function calculateResolvedEffect(vehicle, effectId)
    local aggregatedEffects = {}
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or effectId == nil then
        return nil
    end

    for breakdownId, breakdown in pairs(spec.activeBreakdowns or {}) do
        if type(breakdown) == "table" then
            local definition = getConditionDefinition(breakdownId)
            if definition ~= nil then
                local condition = math.clamp(
                    tonumber(breakdown.condition) or M.DEFAULTS.CONDITION,
                    0.0,
                    1.0
                )
                for _, effectDefinition in ipairs(definition.effects or {}) do
                    if effectDefinition.id == effectId then
                        local candidate = createCalculatedEffect(vehicle, effectDefinition, condition)
                        if candidate ~= nil then
                            aggregateEffect(aggregatedEffects, candidate)
                        end
                    end
                end
            end
        end
    end

    return aggregatedEffects[effectId]
end

function M.resolveEffect(vehicle, effectId)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or effectId == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        return nil
    end

    spec.effectRevision = math.max(math.floor(tonumber(spec.effectRevision) or 0), 0)
    spec.resolvedEffectCache = type(spec.resolvedEffectCache) == "table"
        and spec.resolvedEffectCache
        or {}

    local cached = spec.resolvedEffectCache[effectId]
    if cached ~= nil and cached.revision == spec.effectRevision then
        return cached.effect ~= false and cached.effect or nil
    end

    -- Resolved effects are derived, read-only values. Runtime timers and status
    -- remain owned by the existing activeEffects system until its later migration.
    local effect = calculateResolvedEffect(vehicle, effectId)
    spec.resolvedEffectCache[effectId] = {
        revision = spec.effectRevision,
        effect = effect or false
    }
    return effect
end

function M.getPerformanceScale(vehicle, options)
    options = type(options) == "table" and options or {}

    local minimumScale = math.clamp(tonumber(options.minimumScale) or 0.0, 0.0, 1.0)
    local maximumScale = math.clamp(tonumber(options.maximumScale) or 1.0, minimumScale, 1.0)
    local performanceScale = maximumScale

    local function applyIds(ids, callback)
        if type(ids) == "string" then
            performanceScale = math.min(performanceScale, callback(ids))
        elseif type(ids) == "table" then
            for _, id in ipairs(ids) do
                performanceScale = math.min(performanceScale, callback(id))
            end
        end
    end

    applyIds(options.componentIds or options.componentId, function(componentId)
        if ADS_Components == nil or ADS_Components.getComponentEfficiency == nil then
            return 1.0
        end
        return math.clamp(
            tonumber(ADS_Components.getComponentEfficiency(vehicle, componentId)) or 1.0,
            0.0,
            1.0
        )
    end)

    applyIds(options.effectIds or options.effectId, function(effectId)
        local effect = M.resolveEffect(vehicle, effectId)
        if effect == nil then
            return 1.0
        end
        -- Performance effects store an additive modifier relative to 1.0.
        return math.clamp(1.0 + (tonumber(effect.value) or 0.0), 0.0, 1.0)
    end)

    return math.clamp(performanceScale, minimumScale, maximumScale)
end

function M.didCrossEffectThreshold(definition, oldCondition, newCondition)
    for _, effect in ipairs(definition ~= nil and definition.effects or {}) do
        for _, threshold in ipairs({
            effect.startCondition,
            effect.activationCondition,
            effect.metadataCondition
        }) do
            threshold = tonumber(threshold)
            if threshold ~= nil
                and ((oldCondition > threshold and newCondition <= threshold)
                    or (oldCondition <= threshold and newCondition > threshold)) then
                return true
            end
        end
    end
    for _, indicator in ipairs(definition ~= nil and definition.indicators or {}) do
        local threshold = tonumber(indicator.startCondition)
        if threshold ~= nil
            and ((oldCondition > threshold and newCondition <= threshold)
                or (oldCondition <= threshold and newCondition > threshold)) then
            return true
        end
    end
    return false
end

function M.requestEffectsRecalculation(vehicle, immediate)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end
    spec.pendingConditionEffectRecalculation = true
    if immediate then
        spec.conditionEffectRecalculationTimer = 0
        vehicle:recalculateAndApplyEffects()
    end
end

local function getEffectHandler(effectDefinition)
    if effectDefinition == nil
        or (effectDefinition.delivery ~= M.EFFECT_DELIVERY.HANDLER
            and effectDefinition.delivery ~= M.EFFECT_DELIVERY.VALUE_AND_HANDLER) then
        return nil
    end
    return effectDefinition.handler
end

function M.recalculateAndApplyEffects(self)
    local spec = self.spec_AdvancedDamageSystem
    if not spec then return end

    if self:getIsADSExcluded() then
        local previouslyActiveEffects = spec.activeEffects or {}
        spec.activeEffects = {}

        for effectId, effectDefinition in pairs(M.EffectRegistry) do
            local handler = getEffectHandler(effectDefinition)
            if previouslyActiveEffects[effectId] ~= nil and handler ~= nil and handler.remove then
                handler.remove(self, handler)
            end
        end

        self:recalculateAndApplyIndicators()
        return
    end

    local previouslyActiveEffects = spec.activeEffects or {}
    local aggregatedEffects = {}
    local unknownBreakdownIds = {}

    for id, breakdown in pairs(self:getActiveBreakdowns()) do
        local registryEntry = getConditionDefinition(id)

        if registryEntry == nil then
            table.insert(unknownBreakdownIds, id)
        else
            local condition = math.clamp(tonumber(breakdown.condition) or 1.0, 0.0, 1.0)
            for _, effectDefinition in ipairs(registryEntry.effects or {}) do
                local candidate = createCalculatedEffect(self, effectDefinition, condition)
                if candidate ~= nil then
                    aggregateEffect(aggregatedEffects, candidate)
                end
            end
        end
    end

    if #unknownBreakdownIds > 0 then
        for _, unknownId in ipairs(unknownBreakdownIds) do
            spec.activeBreakdowns[unknownId] = nil
        end
        M.invalidateResolvedEffects(self)
        M.raiseDirty(self)
    end

    for effectId, effect in pairs(aggregatedEffects) do
        if previouslyActiveEffects[effectId] ~= nil then
            aggregatedEffects[effectId] = copyCalculatedEffect(previouslyActiveEffects[effectId], effect)
        end
    end
    spec.activeEffects = aggregatedEffects
    spec.pendingConditionEffectRecalculation = false
    spec.conditionEffectRecalculationTimer = 0

    for effectId, effectDefinition in pairs(M.EffectRegistry) do
        local handler = getEffectHandler(effectDefinition)
        local isCurrentlyActive = spec.activeEffects[effectId] ~= nil
        local wasPreviouslyActive = previouslyActiveEffects[effectId] ~= nil

        if isCurrentlyActive then
            if not wasPreviouslyActive and handler ~= nil and handler.apply then
                handler.apply(self, spec.activeEffects[effectId], handler)
            end

            if self.isClient and not wasPreviouslyActive then
                local currentEffect = spec.activeEffects[effectId]
                local rootVehicle = self.rootVehicle or self
                local hasEnteredPlayer = hasEnteredPlayerInVehicleChain(rootVehicle)

                if currentEffect ~= nil
                        and currentEffect.extraData ~= nil
                        and currentEffect.extraData.message ~= nil
                        and not hasEnteredPlayer then
                    spec.pendingSideNotifications = spec.pendingSideNotifications or {}
                    table.insert(spec.pendingSideNotifications, g_i18n:getText(currentEffect.extraData.message))
                end
            end
        elseif wasPreviouslyActive then
            if handler ~= nil and handler.remove then
                handler.remove(self, handler)
            end
        end
    end

    self:recalculateAndApplyIndicators()
end

function M.recalculateAndApplyIndicators(self)
    local spec = self.spec_AdvancedDamageSystem
    if not spec then return end

    spec.activeIndicators = {}
    if self:getIsADSExcluded() then return end
    local aggregatedIndicatorData = {}

    for id, breakdown in pairs(self:getActiveBreakdowns()) do
        local registryEntry = getConditionDefinition(id)
        if registryEntry then
            local condition = math.clamp(tonumber(breakdown.condition) or 1.0, 0.0, 1.0)

            if registryEntry.indicators then
                for _, indicatorDef in ipairs(registryEntry.indicators) do
                    local isThresholdActive = condition <= (tonumber(indicatorDef.startCondition) or 1.0)
                    if isThresholdActive and M.isEntryApplicable(self, indicatorDef) then
                    local id = indicatorDef.id

                    if aggregatedIndicatorData[id] == nil then
                        aggregatedIndicatorData[id] = {
                            color = indicatorDef.color,
                            switchOnConditions = {},
                            switchOffConditions = {}
                        }
                    end

                    local currentData = aggregatedIndicatorData[id]

                    local newPriority = ADS_VehiclePerformance.COLOR_PRIORITY[indicatorDef.color] or 0
                    local existingPriority = ADS_VehiclePerformance.COLOR_PRIORITY[currentData.color] or 0

                    if newPriority > existingPriority then
                        currentData.color = indicatorDef.color
                    end

                    if indicatorDef.switchOn then
                        table.insert(currentData.switchOnConditions, indicatorDef.switchOn)
                    end
                    if indicatorDef.switchOff then
                        table.insert(currentData.switchOffConditions, indicatorDef.switchOff)
                    end
                    end
                end
            end
        end
    end

    for id, data in pairs(aggregatedIndicatorData) do
        local finalIndicator = {
            color = data.color,
            isActive = false,
        }

        finalIndicator.switchOn = function(vehicle)
            for _, condition in ipairs(data.switchOnConditions) do
                local result = false
                if type(condition) == 'function' then
                    result = condition(vehicle)
                elseif type(condition) == 'boolean' then
                    result = condition
                end

                if result then
                    return true
                end
            end
            return false
        end

        finalIndicator.switchOff = function(vehicle)
            for _, condition in ipairs(data.switchOffConditions) do
                local result = false
                if type(condition) == 'function' then
                    result = condition(vehicle)
                elseif type(condition) == 'boolean' then
                    result = condition
                end

                if result then
                    return true
                end
            end
            return false
        end

        spec.activeIndicators[id] = finalIndicator
    end
end

function M.updateBreakdownSystems(self, dt)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and spec.pendingConditionEffectRecalculation then
        spec.conditionEffectRecalculationTimer = math.max(
            tonumber(spec.conditionEffectRecalculationTimer) or 0,
            0
        ) + math.max(tonumber(dt) or 0, 0)
        local interval = math.max(
            tonumber(ADS_Config.BREAKDOWNS.EFFECT_RECALCULATION_INTERVAL) or 750,
            0
        )
        if spec.conditionEffectRecalculationTimer >= interval then
            self:recalculateAndApplyEffects()
        end
    end

    self:updateConditionLevel()
end

-- ==========================================================
--              EFFECT RESPONSES AND NOTIFICATIONS
-- ==========================================================

function M.syncDisableAiWorkers(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then
        return
    end

    if spec.activeEffects ~= nil and next(spec.activeEffects) ~= nil then
        for _, effectData in pairs(spec.activeEffects) do
            if effectData ~= nil and effectData.extraData ~= nil and effectData.extraData.disableAi then
                local autoDriveActive = vehicle.ad ~= nil
                    and vehicle.ad.stateModule ~= nil
                    and vehicle.ad.stateModule.isActive ~= nil
                    and vehicle.ad.stateModule:isActive()

                if autoDriveActive and vehicle.stopAutoDrive ~= nil then
                    vehicle.ad.isStoppingWithError = true

                    if vehicle.ad.stateModule.setLoopsDone ~= nil then
                        vehicle.ad.stateModule:setLoopsDone(0)
                    end

                    vehicle:stopAutoDrive()
                end

                if vehicle:getIsAIActive() and vehicle.stopCurrentAIJob ~= nil then
                    vehicle:stopCurrentAIJob(AIMessageErrorVehicleBroken.new())
                end

                return
            end
        end
    end
end

function M.syncSideNotifications(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isClient then
        return
    end

    if ADS_Config.SPECIALIZATION ~= nil and ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES == false then
        return
    end

    if spec.pendingSideNotifications == nil or next(spec.pendingSideNotifications) == nil then
        return
    end

    if vehicle:getOwnerFarmId() ~= g_currentMission:getFarmId()
            or g_currentMission.hud == nil
            or g_currentMission.hud.addSideNotification == nil then
        return
    end

    for _, notificationText in ipairs(spec.pendingSideNotifications) do
        g_currentMission.hud:addSideNotification(ADS_VehiclePerformance.COLORS.WARNING, vehicle:getFullName() .. ": " .. notificationText)
    end

    spec.pendingSideNotifications = {}
end

-- ==========================================================
--                       EFFECT HANDLERS
-- ==========================================================

local function addFuncToActive(v, effectName, func)
    if v.spec_AdvancedDamageSystem.activeFunctions[effectName] == nil then
        v.spec_AdvancedDamageSystem.activeFunctions[effectName] = func
    end
end

local function removeFuncFromActive(v, effectName)
    if v.spec_AdvancedDamageSystem.activeFunctions[effectName] ~= nil then
        v.spec_AdvancedDamageSystem.activeFunctions[effectName] = nil
    end
end

local function getStarterCrankingPitchOffset(preCrankVoltageV)
    local resolvedVoltage = preCrankVoltageV or 12.2
    local t = math.clamp((12.2 - resolvedVoltage) / 0.5, 0, 1)
    return -0.25 * (t * t)
end

local function getActiveStarterCrankingEffect(spec)
    if spec == nil or spec.activeEffects == nil then
        return nil
    end

    local engineFailure = spec.activeEffects.ENGINE_FAILURE
    if engineFailure ~= nil and engineFailure.extraData ~= nil and engineFailure.extraData.status == "CRANKING" then
        return engineFailure
    end

    local engineHardStart = spec.activeEffects.ENGINE_HARD_START_MODIFIER
    if engineHardStart ~= nil and engineHardStart.extraData ~= nil and engineHardStart.extraData.status == "CRANKING" then
        return engineHardStart
    end

    return nil
end

local function syncStarterCrankingSample(vehicle)
    if vehicle == nil or not vehicle.isClient then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local starterCrankingSample = spec ~= nil and spec.samples ~= nil and spec.samples.starterCranking or nil
    if starterCrankingSample == nil then
        return
    end

    local activeEffect = getActiveStarterCrankingEffect(spec)
    local shouldPlay = activeEffect ~= nil and spec.startButtonHeld == true and not vehicle:getIsMotorStarted()

    if shouldPlay then
        local pitchOffset = getStarterCrankingPitchOffset(activeEffect.extraData.preCrankVoltageV)
        g_soundManager:setSamplePitchOffset(starterCrankingSample, pitchOffset)
        if not g_soundManager:getIsSamplePlaying(starterCrankingSample) then
            g_soundManager:playSample(starterCrankingSample)
        end
    else
        if g_soundManager:getIsSamplePlaying(starterCrankingSample) then
            g_soundManager:stopSample(starterCrankingSample, 0, 0)
        end
        g_soundManager:setSamplePitchOffset(starterCrankingSample, 0)
    end
end

local function playStarterCrankingEndSample(spec, pitchOffset)
    local starterCrankingEndSample = spec ~= nil and spec.samples ~= nil and spec.samples.starterCrankingEnd or nil
    if starterCrankingEndSample == nil then
        return
    end

    g_soundManager:setSampleVolumeOffset(starterCrankingEndSample, 0)
    if not g_soundManager:getIsSamplePlaying(starterCrankingEndSample) then
        g_soundManager:setSamplePitchOffset(starterCrankingEndSample, pitchOffset or 0)
        g_soundManager:playSample(starterCrankingEndSample)
    end
end

-- ==========================================================
--                DISCRETE FAILURE BEHAVIOR
-- ==========================================================

-- ----------------------------------------------------------
--                     ENGINE_FAILURE
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_FAILURE.handler = {
    getEffectName = function()
        return "ENGINE_FAILURE"
    end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_FAILURE effect.")
        local effectName = handler.getEffectName()
        local spec = vehicle.spec_AdvancedDamageSystem
        local activeFunc = function(v, dt)
            local currentEffect = v.spec_AdvancedDamageSystem.activeEffects ~= nil and v.spec_AdvancedDamageSystem.activeEffects[effectName] or nil
            if currentEffect == nil or currentEffect.extraData == nil then
                return
            end

            if currentEffect.extraData.status ~= nil and currentEffect.extraData.status == 'CRANKING' then
                if currentEffect.extraData.preCrankVoltageV == nil then
                    currentEffect.extraData.preCrankVoltageV = spec.batteryTerminalVoltageV or spec.batteryOpenCircuitVoltageV or 12.2
                end
            end

            if v:getIsMotorStarted() then
                v:stopMotor()
            end
            if currentEffect.extraData.status ~= nil and currentEffect.extraData.status == 'CRANKING' then
                if not spec.startButtonHeld then
                    currentEffect.extraData.status = 'IDLE'
                    currentEffect.extraData.preCrankVoltageV = nil
                    ADS_EffectSyncEvent.send(v, effectName, "IDLE", 0, 0, 0)
                end
            end

            syncStarterCrankingSample(v)
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_FAILURE effect.")
        syncStarterCrankingSample(vehicle)
        removeFuncFromActive(vehicle, handler.getEffectName())
    end,
}

-- ----------------------------------------------------------
--                     LIGHTS_FAILURE
-- ----------------------------------------------------------

M.EffectRegistry.LIGHTS_FAILURE.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying LIGHTS_FAILURE effect")
        local currentLightMask = vehicle:getLightsTypesMask()
        if currentLightMask ~= 0 then
            vehicle:setLightsTypesMask(0, true, true)
        end
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing LIGHTS_FAILURE effect")
    end
}

function ADS_VehiclePerformance.setLightsTypesMask(self, superFunc, lightsTypesMask, force, noEventSend)
    local rootVehicle = self:getRootVehicle()
    local lightsFailure = rootVehicle.spec_AdvancedDamageSystem and rootVehicle.spec_AdvancedDamageSystem.activeEffects.LIGHTS_FAILURE
    if lightsFailure == nil then
        superFunc(self, lightsTypesMask, force, noEventSend)
    else
        local currentLightMask = self:getLightsTypesMask()
        if currentLightMask ~= 0 then
            superFunc(self, 0, force, noEventSend)
        end
        return
    end
end

-- ----------------------------------------------------------
--                UNLOADING_AUGER_FAILURE
-- ----------------------------------------------------------

M.EffectRegistry.UNLOADING_AUGER_FAILURE.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying UNLOADING_AUGER_FAILURE:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing UNLOADING_AUGER_FAILURE effect.")
    end
}

function ADS_VehiclePerformance.getIsDischargeNodeActiveOverwrite(vehicle, superFunc, dischargeNode, ...)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    if spec_ads ~= nil and spec_ads.activeEffects ~= nil then
        local effect = spec_ads.activeEffects.UNLOADING_AUGER_FAILURE
        if effect ~= nil then
            return false
        end
    end
    return superFunc(vehicle, dischargeNode, ...)
end

-- ----------------------------------------------------------
--                      PTO_FAILURE
-- ----------------------------------------------------------

M.EffectRegistry.PTO_FAILURE.handler = {
    getEffectName = function() return "PTO_FAILURE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying PTO_FAILURE effect.")
        local effectName = handler.getEffectName()

        local function forceDisablePtoConsumers(rootVehicle)
            local turnedOff = false
            local visited = {}

            local function walk(vehicleObj)
                if vehicleObj == nil or visited[vehicleObj] then
                    return
                end
                visited[vehicleObj] = true

                local ptoCapable = vehicleObj.getDoConsumePtoPower ~= nil
                    or vehicleObj.getIsPowerTakeOffActive ~= nil
                    or vehicleObj.getPtoRpm ~= nil

                local isTurnedOn = vehicleObj.getIsTurnedOn ~= nil and vehicleObj:getIsTurnedOn() or false
                if ptoCapable and isTurnedOn and vehicleObj.setIsTurnedOn ~= nil then
                    vehicleObj:setIsTurnedOn(false)
                    turnedOff = true
                end

                if vehicleObj.getAttachedImplements ~= nil then
                    local implements = vehicleObj:getAttachedImplements() or {}
                    for _, implement in pairs(implements) do
                        if implement ~= nil and implement.object ~= nil then
                            walk(implement.object)
                        end
                    end
                end
            end

            walk(rootVehicle)
            return turnedOff
        end

        local activeFunc = function(v, dt)
            local effect = v.spec_AdvancedDamageSystem.activeEffects[effectName]
            if effect == nil or (tonumber(effect.value) or 0) <= 0 then
                return
            end
            effect.extraData = effect.extraData or {}
            forceDisablePtoConsumers(v)
        end

        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing PTO_FAILURE effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                     WHEEL EFFECTS
-- ----------------------------------------------------------

local function getWheelSeizureTargetWheel(vehicle)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    local spec_wheels = vehicle.spec_wheels
    if spec_ads == nil or spec_wheels == nil or spec_wheels.wheels == nil then
        return nil
    end

    local wheels = spec_wheels.wheels

    local function resolveWheelRuntime(wheel)
        local runtimeWheel = (wheel ~= nil and wheel.physics ~= nil) and wheel.physics or wheel
        if runtimeWheel == nil then
            return nil
        end

        local data = {
            wheel = wheel,
            runtime = runtimeWheel
        }

        data.node = runtimeWheel.node or (wheel and wheel.node) or nil
        data.wheelShape = runtimeWheel.wheelShape or (wheel and wheel.wheelShape) or nil
        data.wheelShapeCreated = (runtimeWheel.wheelShapeCreated == true) or (wheel and wheel.wheelShapeCreated == true) or false
        data.isLeft = runtimeWheel.isLeft
        if data.isLeft == nil and wheel ~= nil then
            data.isLeft = wheel.isLeft
        end
        data.brakeFactor = tonumber(runtimeWheel.brakeFactor) or tonumber(wheel and wheel.brakeFactor) or 0
        data.driveNode = runtimeWheel.driveNode or (wheel and wheel.driveNode) or data.node
        data.positionX = tonumber(runtimeWheel.positionX) or tonumber(wheel and wheel.positionX) or 0
        data.positionZ = tonumber(runtimeWheel.positionZ) or tonumber(wheel and wheel.positionZ) or 0
        data.steeringAngle = tonumber(runtimeWheel.steeringAngle) or tonumber(wheel and wheel.steeringAngle) or 0
        data.rotationDamping = tonumber(runtimeWheel.rotationDamping) or tonumber(wheel and wheel.rotationDamping) or 0
        data.torqueTarget = runtimeWheel

        return data
    end

    local function isValidWheelData(wd)
        return wd ~= nil
            and wd.node ~= nil and wd.node ~= 0
            and wd.wheelShape ~= nil and wd.wheelShape ~= 0
    end
    local cachedIndex = spec_ads.wheelSeizureTargetIndex
    if cachedIndex ~= nil then
        local cachedWheel = wheels[cachedIndex]
        local cachedData = resolveWheelRuntime(cachedWheel)
        if isValidWheelData(cachedData) then
            return cachedData
        end
    end

    local rootNode = vehicle.components and vehicle.components[1] and vehicle.components[1].node
    local function getWheelLocalPos(wheelData)
        if rootNode ~= nil and wheelData ~= nil then
            local sampleNode = wheelData.driveNode or wheelData.node
            if sampleNode ~= nil then
                local x, _, z = localToLocal(sampleNode, rootNode, 0, 0, 0)
                return x or 0, z or 0
            end
        end
        return wheelData and wheelData.positionX or 0, wheelData and wheelData.positionZ or 0
    end

    local function pickBest(predicate)
        local bestIndex = nil
        local bestZ = -math.huge
        for i, wheel in ipairs(wheels) do
            local wheelData = resolveWheelRuntime(wheel)
            if isValidWheelData(wheelData) and predicate(wheelData) then
                local _, z = getWheelLocalPos(wheelData)
                if bestIndex == nil or z > bestZ then
                    bestIndex = i
                    bestZ = z
                end
            end
        end
        return bestIndex
    end

    local bestIndex = pickBest(function(wheelData)
        local x = getWheelLocalPos(wheelData)
        return (wheelData.isLeft == false or x > 0) and wheelData.brakeFactor > 0
    end)

    if bestIndex == nil then
        bestIndex = pickBest(function(wheelData)
            local x = getWheelLocalPos(wheelData)
            return (wheelData.isLeft == false or x > 0)
        end)
    end

    if bestIndex == nil then
        bestIndex = pickBest(function(wheelData)
            return wheelData.brakeFactor > 0
        end)
    end

    if bestIndex == nil then
        bestIndex = pickBest(function(_)
            return true
        end)
    end

    spec_ads.wheelSeizureTargetIndex = bestIndex
    if bestIndex ~= nil then
        return resolveWheelRuntime(wheels[bestIndex])
    end
    return nil
end

-- ==========================================================
--                   DRIVING PERFORMANCE
-- ==========================================================

-- ----------------------------------------------------------
--                   ENGINE_LIMP_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_LIMP_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_LIMP_EFFECT:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_LIMP_EFFECT effect.")
    end
}

-- ----------------------------------------------------------
--                  BRAKE_FORCE_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.BRAKE_FORCE_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying BRAKE_FORCE_MODIFIER:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing BRAKE_FORCE_MODIFIER effect.")
    end
}

-- ----------------------------------------------------------
--              STEERING_STATIC_BIAS_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.STEERING_STATIC_BIAS_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
    end,
    remove = function(vehicle, handler)
    end
}

-- ----------------------------------------------------------
--             STEERING_SENSITIVITY_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.STEERING_SENSITIVITY_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
    end,
    remove = function(vehicle, handler)
    end
}

-- ----------------------------------------------------------
--                  WHEEL_SEIZURE_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.WHEEL_SEIZURE_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
    end,
    remove = function(vehicle, handler)
        if vehicle.spec_AdvancedDamageSystem ~= nil then
            vehicle.spec_AdvancedDamageSystem.wheelSeizureTargetIndex = nil
        end
    end
}

-- ----------------------------------------------------------
--                ENGINE_HESITATION_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_HESITATION_CHANCE.handler = {
    getEffectName = function() return "ENGINE_HESITATION_CHANCE" end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_HESITATION_CHANCE effect")

        local effectName = handler.getEffectName()
        local activeFunc = function(v, dt)
            local extra = effectData.extraData

            if extra.status == "CHOKING" then
                extra.timer = extra.timer + dt
                if extra.timer > extra.duration then
                    if extra.cruiseState ~= 0 then
                        vehicle:setCruiseControlState(extra.cruiseState, true)
                    end
                    extra.status = "IDLE"
                    extra.timer = 0
                end
            elseif vehicle:getMotorLoadPercentage() > extra.motorLoad then
                if vehicle.isServer and effectData.value > 0 and math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effectData.value) and extra.status == "IDLE" then

                    local cruiseState = vehicle:getCruiseControlState()
                    if cruiseState ~= 0 then
                        extra.cruiseState = cruiseState
                        vehicle:setCruiseControlState(0, true)
                    end
                    extra.status = "CHOKING"
                    ADS_EffectSyncEvent.send(vehicle, "ENGINE_HESITATION_CHANCE", "CHOKING", 0)

                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_HESITATION_CHANCE")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

function ADS_VehiclePerformance.getMaxAllowedAcceleration(vehicle, allowFullThrottleOverride)
    local spec_ads = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec_ads == nil then
        return 1.0
    end

    local useFullThrottle = allowFullThrottleOverride == true and spec_ads.fullThrottleOverridePressed == true
    local maxAllowedAcceleration = useFullThrottle
        and 1.0
        or math.clamp(tonumber(spec_ads.acceleratorPedalLimit) or 1.0, 0.0, 1.0)

    local limpEffect = spec_ads.activeEffects ~= nil and spec_ads.activeEffects.ENGINE_LIMP_EFFECT or nil
    if limpEffect ~= nil and limpEffect.value ~= nil then
        maxAllowedAcceleration = math.min(maxAllowedAcceleration, math.max(1 + limpEffect.value, 0.2))
    end

    return maxAllowedAcceleration
end

function ADS_VehiclePerformance.updateVehiclePhysics(vehicle, superFunc, axisForward, axisSide, doHandbrake, dt)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    if spec_ads == nil then
        return superFunc(vehicle, axisForward, axisSide, doHandbrake, dt)
    end

    local drivableSpec = vehicle.spec_drivable
    local cruiseControl = drivableSpec ~= nil and drivableSpec.cruiseControl or nil
    local cruiseControlState = cruiseControl ~= nil and cruiseControl.state or nil
    local isCruiseControlActive = cruiseControlState ~= nil
        and cruiseControlState ~= Drivable.CRUISECONTROL_STATE_OFF
    local useLimitedCruiseAcceleration = isCruiseControlActive and axisForward == 0

    if useLimitedCruiseAcceleration then
        axisForward = ADS_VehiclePerformance.getMaxAllowedAcceleration(vehicle, false)
    end

    local brakeEffect = spec_ads and spec_ads.activeEffects.BRAKE_FORCE_MODIFIER
    local hesitationEffect = spec_ads and spec_ads.activeEffects.ENGINE_HESITATION_CHANCE
    local steeringStaticBiasEffect = spec_ads and spec_ads.activeEffects.STEERING_STATIC_BIAS_EFFECT
    local steeringSensitivityEffect = spec_ads and spec_ads.activeEffects.STEERING_SENSITIVITY_MODIFIER
    local wheelSeizureEffect = spec_ads and spec_ads.activeEffects.WHEEL_SEIZURE_EFFECT
    local isBraking = false
    local drivingMode = vehicle:getDirectionChangeMode()

    if hesitationEffect and hesitationEffect.extraData and hesitationEffect.extraData.status == "CHOKING" then
        axisForward = axisForward * math.max(1 - hesitationEffect.extraData.amplitude, 0)
    end

    if steeringSensitivityEffect ~= nil and steeringSensitivityEffect.value ~= nil then
        local value = math.max(tonumber(steeringSensitivityEffect.value) or 0, 0)
        local sensitivity = math.clamp(1 - value, 0.05, 1.0)
        axisSide = axisSide * sensitivity
    end

    if steeringStaticBiasEffect ~= nil and steeringStaticBiasEffect.value ~= nil then
        local value = math.abs(tonumber(steeringStaticBiasEffect.value) or 0)
        local leftBias = -math.clamp(value, 0, 1.0)
        local x = math.clamp(axisSide, -1.0, 1.0)

        if x < 0 then
            axisSide = (1 + leftBias) * x + leftBias
        else
            axisSide = (1 - leftBias) * x + leftBias
        end
        axisSide = math.clamp(axisSide, -1.0, 1.0)
    end

    local maxAllowedAcceleration = ADS_VehiclePerformance.getMaxAllowedAcceleration(vehicle, true)

    if math.abs(axisForward) > maxAllowedAcceleration then
        if drivingMode == 2 then
            if axisForward > maxAllowedAcceleration then
                axisForward = maxAllowedAcceleration
            end
        else
            if math.sign(vehicle.movingDirection) == math.sign(axisForward) then
                if axisForward > 0 then
                    axisForward = maxAllowedAcceleration
                else
                    axisForward = -1 * maxAllowedAcceleration
                end
            end
        end
    end

    if brakeEffect and brakeEffect.value ~= 0 then
        if drivingMode == 2 then
            isBraking = axisForward < -0.01
        else
            isBraking = vehicle.movingDirection ~= 0 and axisForward ~= 0 and math.sign(vehicle.movingDirection) ~= math.sign(axisForward)
        end

        if isBraking then
            local modifier = math.max(0.01, 1 + brakeEffect.value)
            local origAxisForward = axisForward
            axisForward = axisForward * modifier
            if brakeEffect.extraData ~= nil and vehicle:getLastSpeed() < 15 then
                if not brakeEffect.extraData.soundPlayed and math.abs(origAxisForward) > 0.999 then
                    if math.random() < brakeEffect.value then
                        g_soundManager:playSample(spec_ads.samples['brakes' .. math.random(3)])
                    end
                    brakeEffect.extraData.soundPlayed = true
                    brakeEffect.extraData.timer = 1500
                end
            end
        end

        if brakeEffect.extraData ~= nil and brakeEffect.extraData.timer > 0 then
            brakeEffect.extraData.timer = brakeEffect.extraData.timer - dt
        elseif brakeEffect.extraData ~= nil and brakeEffect.extraData.soundPlayed == true then
            brakeEffect.extraData.soundPlayed = false
            brakeEffect.extraData.timer = 0
        end
    end

    if useLimitedCruiseAcceleration then
        cruiseControl.state = Drivable.CRUISECONTROL_STATE_OFF
    end

    local result = superFunc(vehicle, axisForward, axisSide, doHandbrake, dt)

    if useLimitedCruiseAcceleration then
        cruiseControl.state = cruiseControlState
    end

    if wheelSeizureEffect ~= nil and (tonumber(wheelSeizureEffect.value) or 0) > 0 and vehicle.isAddedToPhysics then
        local wheelData = getWheelSeizureTargetWheel(vehicle)
        if wheelData ~= nil and wheelData.node ~= nil and wheelData.node ~= 0 and wheelData.wheelShape ~= nil and wheelData.wheelShape ~= 0 then
            local intensity = math.clamp(tonumber(wheelSeizureEffect.value) or 1.0, 0, 1.0)
            local baseBrakeForce = 0
            if vehicle.getBrakeForce ~= nil then
                baseBrakeForce = tonumber(vehicle:getBrakeForce()) or 0
            end
            if baseBrakeForce <= 0 and vehicle.spec_motorized ~= nil and vehicle.spec_motorized.motor ~= nil and vehicle.spec_motorized.motor.getBrakeForce ~= nil then
                baseBrakeForce = tonumber(vehicle.spec_motorized.motor:getBrakeForce()) or 0
            end
            baseBrakeForce = math.max(baseBrakeForce, 100)

            local lockBrakeForce = math.max(baseBrakeForce * intensity, 100)
            local lockDamping = math.max((tonumber(wheelData.rotationDamping) or 0) * (3 + 4 * intensity), 5)

            if wheelData.torqueTarget ~= nil then
                wheelData.torqueTarget.torque = 0
            end
            if wheelData.wheel ~= nil and wheelData.wheel ~= wheelData.torqueTarget then
                wheelData.wheel.torque = 0
            end
            setWheelShapeProps(
                wheelData.node,
                wheelData.wheelShape,
                0,
                lockBrakeForce,
                wheelData.steeringAngle or 0,
                lockDamping
            )
        end
    end

    return result
end

-- ==========================================================
--                  POWERTRAIN PERFORMANCE
-- ==========================================================

-- ----------------------------------------------------------
--                 ENGINE_TORQUE_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_TORQUE_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_TORQUE_MODIFIER:", effectData.value)
        vehicle:updateMotorProperties()
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_TORQUE_MODIFIER effect.")
        vehicle:updateMotorProperties()
    end
}

if VehicleMotor ~= nil and VehicleMotor.getTorqueCurveValue ~= nil then
    VehicleMotor.getTorqueCurveValue = Utils.overwrittenFunction(VehicleMotor.getTorqueCurveValue, function(self, superFunc, rpm)
        local torque = superFunc(self, rpm)
        local vehicle = self.vehicle
        if vehicle ~= nil then
            local spec_ads = vehicle.spec_AdvancedDamageSystem
            if spec_ads ~= nil then
                torque = torque * M.getPerformanceScale(vehicle, {
                    componentIds = "cylinderPistonCranktrain",
                    effectIds = "ENGINE_TORQUE_MODIFIER",
                    minimumScale = 0.2
                })
            end
        end
        return torque
    end)
end

-- ----------------------------------------------------------
--              PTO_TORQUE_TRANSFER_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.PTO_TORQUE_TRANSFER_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying PTO_TORQUE_TRANSFER_MODIFIER:", effectData.value)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing PTO_TORQUE_TRANSFER_MODIFIER effect.")
    end
}

if PowerConsumer ~= nil and PowerConsumer.getTotalConsumedPtoTorque ~= nil then
    local adsPtoCallDepth = 0
    PowerConsumer.getTotalConsumedPtoTorque = Utils.overwrittenFunction(PowerConsumer.getTotalConsumedPtoTorque, function(self, superFunc, excludeVehicle, expected, ignoreTurnOnPeak)
        adsPtoCallDepth = adsPtoCallDepth + 1
        local callDepth = adsPtoCallDepth

        local ok, torque, virtualMultiplicator = pcall(superFunc, self, excludeVehicle, expected, ignoreTurnOnPeak)
        if not ok then
            adsPtoCallDepth = math.max(adsPtoCallDepth - 1, 0)
            log_dbg("ERROR in PowerConsumer.getTotalConsumedPtoTorque hook:", tostring(torque))
            return 0, 1
        end

        if callDepth == 1 then
            local rootVehicle = self
            if rootVehicle ~= nil and rootVehicle.getRootVehicle ~= nil then
                rootVehicle = rootVehicle:getRootVehicle()
            end

            local spec = rootVehicle ~= nil and rootVehicle.spec_AdvancedDamageSystem or nil
            local effect = spec ~= nil and spec.activeEffects ~= nil and spec.activeEffects.PTO_TORQUE_TRANSFER_MODIFIER or nil
            if effect ~= nil then
                local effectValue = tonumber(effect.value) or 0
                local transferScale = math.max(0, 1 + effectValue)
                local modifiedTorque = torque * transferScale

                torque = modifiedTorque
            end
        end

        adsPtoCallDepth = math.max(adsPtoCallDepth - 1, 0)
        return torque, virtualMultiplicator
    end)
end

-- ----------------------------------------------------------
--               FUEL_CONSUMPTION_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.FUEL_CONSUMPTION_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying FUEL_CONSUMPTION_MODIFIER:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing FUEL_CONSUMPTION_MODIFIER effect.")
    end
}

function ADS_VehiclePerformance.updateConsumers(vehicle, dt, accInput)
	local spec = vehicle.spec_motorized
	local idleFactor = 0.5
	local rpmPercentage = (spec.motor.lastMotorRpm - spec.motor.minRpm) / (spec.motor.maxRpm - spec.motor.minRpm)
	local rpmFactor = idleFactor + rpmPercentage * (1 - idleFactor)
	local loadFactor = math.max(spec.smoothedLoadPercentage * rpmPercentage, 0)
	local motorFactor = 0.5 * (0.2 * rpmFactor + 1.8 * loadFactor)
    local timeScale = 1

    if g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ingameTimeOperatingHours"] then
        local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
        timeScale = (missionInfo and missionInfo.timeScale) or 1
        if timeScale <= 0 then
            timeScale = 1
        end
    end

    local fuelUsageFactors = {
        [1] = 1.0,
        [2] = 1.5,
        [3] = 2.5
    }

    local fuelSetting = g_currentMission.missionInfo.fuelUsage

    local usageFactor = fuelUsageFactors[fuelSetting] or 1.5

	local damage = vehicle:getVehicleDamage()

	if damage > 0 then
		usageFactor = usageFactor * (1 + damage * Motorized.DAMAGED_USAGE_INCREASE)
	end

    if vehicle.spec_AdvancedDamageSystem ~= nil then
        local fuelEffect = vehicle.spec_AdvancedDamageSystem.activeEffects.FUEL_CONSUMPTION_MODIFIER
        local adsFuelModifier = (fuelEffect and fuelEffect.value) or 0
        usageFactor = usageFactor * (1 + adsFuelModifier)
    end

	for _, consumer in pairs(spec.consumers) do
		if consumer.permanentConsumption and consumer.usage > 0 then
			local used = usageFactor * motorFactor * consumer.usage * dt * timeScale

			if used ~= 0 then
				consumer.fillLevelToChange = consumer.fillLevelToChange + used

				if math.abs(consumer.fillLevelToChange) > 1 then
					used = consumer.fillLevelToChange
					consumer.fillLevelToChange = 0
					local fillType = vehicle:getFillUnitLastValidFillType(consumer.fillUnitIndex)
					local stats = g_currentMission:farmStats(vehicle:getOwnerFarmId())

					stats:updateStats("fuelUsage", used)

					if vehicle:getIsAIActive() and (fillType == FillType.DIESEL or fillType == FillType.DEF) and g_currentMission.missionInfo.helperBuyFuel then
						if fillType == FillType.DIESEL then
							local price = used * g_currentMission.economyManager:getCostPerLiter(fillType) * 1.5

							stats:updateStats("expenses", price)
							g_currentMission:addMoney(-price, vehicle:getOwnerFarmId(), MoneyType.PURCHASE_FUEL, true)
						end

						used = 0
					end

					if fillType == consumer.fillType then
						vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), consumer.fillUnitIndex, -used, fillType, ToolType.UNDEFINED)
					end
				end

				local usage = used / dt * 1000 * 60 * 60
                if timeScale ~= 0 then
                    usage = usage / timeScale
                end

				if consumer.fillType == FillType.DIESEL or consumer.fillType == FillType.ELECTRICCHARGE or consumer.fillType == FillType.METHANE then
					spec.lastFuelUsage = usage
				elseif consumer.fillType == FillType.DEF then
					spec.lastDefUsage = usage
				end
			end
		end
	end

	if spec.consumersByFillTypeName.AIR ~= nil then
		local consumer = spec.consumersByFillTypeName.AIR
		local fillType = vehicle:getFillUnitLastValidFillType(consumer.fillUnitIndex)

		if fillType == consumer.fillType then
			local usage = 0
			local direction = vehicle.movingDirection * vehicle:getReverserDirection()
			local forwardBrake = direction > 0 and accInput < 0
			local backwardBrake = direction < 0 and accInput > 0
			local brakeIsPressed = vehicle:getLastSpeed() > 1 and (forwardBrake or backwardBrake)

			if brakeIsPressed then
				local delta = math.abs(accInput) * dt * vehicle:getAirConsumerUsage() / 1000

				vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), consumer.fillUnitIndex, -delta, consumer.fillType, ToolType.UNDEFINED)

				usage = delta / dt * 1000
			end

			local fillLevelPercentage = vehicle:getFillUnitFillLevelPercentage(consumer.fillUnitIndex)

			if fillLevelPercentage < consumer.refillCapacityPercentage then
				consumer.doRefill = true
			elseif fillLevelPercentage == 1 then
				consumer.doRefill = false
			end

			if consumer.doRefill then
				local delta = consumer.refillLitersPerSecond / 1000 * dt

				vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), consumer.fillUnitIndex, delta, consumer.fillType, ToolType.UNDEFINED)

				usage = -delta / dt * 1000
			end

			spec.lastAirUsage = usage
		end
	end
end

function ADS_VehiclePerformance.updateConsumersOverwrite(vehicle, superFunc, dt, accInput)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    if spec_ads ~= nil and spec_ads.activeEffects ~= nil then
        local effect = spec_ads.activeEffects.FUEL_CONSUMPTION_MODIFIER
        if effect ~= nil and effect.value ~= nil then
            return ADS_VehiclePerformance.updateConsumers(vehicle, dt, accInput)
        end
    end
    return superFunc(vehicle, dt, accInput)
end

-- ==========================================================
--                 TRANSMISSION PERFORMANCE
-- ==========================================================

-- ----------------------------------------------------------
--                TRANSMISSION_SLIP_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.TRANSMISSION_SLIP_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying TRANSMISSION_SLIP_EFFECT:", effectData.value)
        local motor = vehicle:getMotor()
        if motor == nil then return end

        local spec_ads = vehicle.spec_AdvancedDamageSystem
        if spec_ads._origClutchSlippingTime == nil then
            spec_ads._origClutchSlippingTime = motor.clutchSlippingTime
        end
        motor.clutchSlippingTime = spec_ads._origClutchSlippingTime * (1 + effectData.value) ^ 3
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing TRANSMISSION_SLIP_EFFECT effect.")
        local motor = vehicle:getMotor()
        if motor == nil then return end

        local spec_ads = vehicle.spec_AdvancedDamageSystem
        if spec_ads._origClutchSlippingTime ~= nil then
            motor.clutchSlippingTime = spec_ads._origClutchSlippingTime
            spec_ads._origClutchSlippingTime = nil
        end
    end
}

-- ----------------------------------------------------------
--                    CVT_SLIP_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.CVT_SLIP_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying CVT_SLIP_EFFECT:", effectData.value)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing CVT_SLIP_EFFECT effect.")
        local motor = vehicle:getMotor()
        if motor ~= nil then
            motor:setExternalTorqueVirtualMultiplicator(1)
        end
    end
}

-- ----------------------------------------------------------
--                 CVT_MAX_RATIO_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.CVT_MAX_RATIO_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying CVT_MAX_RATIO_MODIFIER:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing CVT_MAX_RATIO_MODIFIER effect.")
    end
}

if VehicleMotor ~= nil and VehicleMotor.getMinMaxGearRatio ~= nil then
    VehicleMotor.getMinMaxGearRatio = Utils.overwrittenFunction(VehicleMotor.getMinMaxGearRatio, function(self, superFunc)
        local minRatio, maxRatio = superFunc(self)
        local vehicle = self.vehicle
        if vehicle == nil then return minRatio, maxRatio end

        local spec_ads = vehicle.spec_AdvancedDamageSystem
        if spec_ads == nil or spec_ads.activeEffects == nil then return minRatio, maxRatio end

        local slipEffect = spec_ads.activeEffects.TRANSMISSION_SLIP_EFFECT
        if slipEffect ~= nil and slipEffect.value ~= nil then
            local modifier = tonumber(slipEffect.value) or 0

            if modifier >= 1 then
                return minRatio * 100, maxRatio * 100
            end

            local speedFactor = math.min(self.vehicle:getLastSpeed() / (self:getMaximumForwardSpeed() * 3.6), 1.0)

            if modifier > 0 and minRatio ~= 0 and speedFactor > 0.5 then
                local motorAccel = self.motorRotAccelerationSmoothed
                local accelerationFactor = math.min(math.max(0, motorAccel / self.motorRotationAccelerationLimit * 5), 1.0)

                slipEffect.extraData = slipEffect.extraData or {}
                slipEffect.extraData.accumulatedMod = slipEffect.extraData.accumulatedMod or 0
                if slipEffect.extraData.accumulatedMod < accelerationFactor then
                    slipEffect.extraData.accumulatedMod = math.min(slipEffect.extraData.accumulatedMod + 0.01 * (1 - math.min(speedFactor, 0.9)), 1.0)
                else
                    slipEffect.extraData.accumulatedMod = math.max(slipEffect.extraData.accumulatedMod - 0.01 * (1 - math.min(speedFactor, 0.9)), 0.0)
                end

                local dynamicModifier = modifier * slipEffect.extraData.accumulatedMod
                minRatio = minRatio * (1 + dynamicModifier)
                maxRatio = maxRatio * (1 + dynamicModifier)
            end
        end

        local cvtSlipEffect = spec_ads.activeEffects.CVT_SLIP_EFFECT
        local isSliping = false
        if cvtSlipEffect ~= nil and cvtSlipEffect.value ~= nil and self.minForwardGearRatio ~= nil then
            local modifier = tonumber(cvtSlipEffect.value) or 0

            if modifier >= 1 then
                return minRatio * 100, maxRatio * 100
            end

            cvtSlipEffect.extraData = cvtSlipEffect.extraData or {}
            local nowMs = (g_currentMission and g_currentMission.time) or 0
            local lastUpdateMs = tonumber(cvtSlipEffect.extraData.lastUpdateMs) or nowMs
            local dtSec = math.max((nowMs - lastUpdateMs) / 1000, 0)
            if dtSec > 1 then dtSec = 1 end
            cvtSlipEffect.extraData.lastUpdateMs = nowMs

            local lastAccelerationFactor = tonumber(cvtSlipEffect.extraData.lastAccelerationFactor) or 0
            local speedFactor = math.min(self.vehicle:getLastSpeed() / (self:getMaximumForwardSpeed() * 3.6 / 2), 1.0)
            local loadFactor = vehicle:getMotorLoadPercentage() + 0.2
            local massFactor = vehicle:getTotalMass() / vehicle:getTotalMass(true)

            if modifier > 0 and minRatio ~= 0 and maxRatio ~= 0 and speedFactor < 0.5 then
                local decatPerSecond = 0.01 / modifier * math.max(speedFactor, 0.1) * 1 / loadFactor * 1 / massFactor
                local motorAccel = self.motorRotAccelerationSmoothed
                local accelLimit = math.max(tonumber(self.motorRotationAccelerationLimit) or 0, 0.000001)
                local accelerationFactor = math.clamp(motorAccel / accelLimit, 0, 1)
                if accelerationFactor < lastAccelerationFactor then
                    accelerationFactor = math.clamp(lastAccelerationFactor - decatPerSecond * dtSec, 0, 1)
                end
                cvtSlipEffect.extraData.lastAccelerationFactor = accelerationFactor
                isSliping = accelerationFactor >= 0.98 and speedFactor < 0.8

                local clampMin = math.min(minRatio, minRatio * 10)
                local clampMax = math.max(minRatio, minRatio * 10)
                minRatio = math.clamp(self.gearRatio * accelerationFactor, clampMin, clampMax)
            end
        end

        local cvtMaxEffect = spec_ads.activeEffects.CVT_MAX_RATIO_MODIFIER
        local speedFactor = math.min(self.vehicle:getLastSpeed() / (self:getMaximumForwardSpeed() * 3.6 / 2), 1.0)
        if cvtMaxEffect ~= nil and cvtMaxEffect.value ~= nil and self.minForwardGearRatio ~= nil and not isSliping and speedFactor > 0.5 then
            local value = tonumber(cvtMaxEffect.value) or 0
            minRatio = minRatio + minRatio * value * speedFactor
        end

        local pressureDropEffect = spec_ads.activeEffects.CVT_PRESSURE_DROP_CHANCE
        if pressureDropEffect ~= nil and pressureDropEffect.extraData ~= nil
            and pressureDropEffect.extraData.status == "PROGRESS"
            and (pressureDropEffect.extraData.timer or 0) > 0 then
            minRatio = minRatio * 1.5
        end

        return minRatio, maxRatio
    end)
end

-- ----------------------------------------------------------
--       POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT.handler = {
    getEffectName = function()
        return "POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT:", effectData.value)

        local effectName = handler.getEffectName()

        if vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] == nil then
            vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] = function(v, dt)

                if v:getIsMotorStarted() then
                    local spec = v.spec_AdvancedDamageSystem
                    local effect = spec.activeEffects.POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT
                    if effect and effect.value > 0 and effect.extraData.status ~= "IDLE" then
                        local motor = v:getMotor()
                        effect.extraData.timer = effect.extraData.timer + dt

                        if effect.extraData.timer > effect.value * 1000 and effect.extraData.status == "DELAYED" then
                            effect.extraData.timer = 0
                            effect.extraData.status = "PASSED"
                            if effect.extraData.backup then
                                effect.extraData.backup = motor.minGearRatio
                                motor.minGearRatio = 999.9
                            end
                            motor:applyTargetGear()
                        elseif effect.extraData.timer > effect.extraData.duration and effect.extraData.status == "PASSED" then
                            if effect.extraData.backup then
                                motor.minGearRatio = effect.extraData.backup
                            end
                            effect.extraData.status = "IDLE"
                        end
                    end
                end
            end
        end
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT effect.")

        local effectName = handler.getEffectName()
        if vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] ~= nil then
            vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] = nil
        end
    end
}

if VehicleMotor ~= nil and VehicleMotor.applyTargetGear ~= nil then
    VehicleMotor.applyTargetGear = Utils.overwrittenFunction(VehicleMotor.applyTargetGear, function(self, superFunc)
        local vehicle = self.vehicle
        if vehicle ~= nil then
            local spec_ads = vehicle.spec_AdvancedDamageSystem
            if spec_ads ~= nil and spec_ads.activeEffects ~= nil then
                local effect = spec_ads.activeEffects.POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT
                if effect ~= nil and effect.value ~= nil and effect.extraData.status == "IDLE" then
                    if effect.value >= 1.0 then
                        self.targetGear = self.previousGear
                        return superFunc(self)
                    end
                    effect.extraData.status = "DELAYED"
                    effect.extraData.timer = 0
                    return
                end
            end
        end
        return superFunc(self)
    end)
end


-- ==========================================================
--                  HYDRAULIC PERFORMANCE
-- ==========================================================

local function isHydraulicHoldDriftBlockedByFold(implement)
    if implement == nil then
        return false
    end

    if implement.getIsUnfolded ~= nil then
        local isUnfolded = implement:getIsUnfolded()
        if isUnfolded ~= nil then
            return not isUnfolded
        end
    end

    if implement.getFoldAnimTime ~= nil then
        local foldAnimTime = implement:getFoldAnimTime()
        if foldAnimTime ~= nil then
            return foldAnimTime < 0.99
        end
    end

    return false
end

local function setHydraulicHoldDriftSpeedLimitBypass(implement, enabled)
    if implement == nil or implement.doCheckSpeedLimit == nil then
        return
    end

    if implement.ads_holdDriftOrigDoCheckSpeedLimit == nil then
        implement.ads_holdDriftOrigDoCheckSpeedLimit = implement.doCheckSpeedLimit
        implement.doCheckSpeedLimit = function(obj, ...)
            if obj.ads_holdDriftBypassSpeedLimit == true then
                local attacherVehicle = obj.getAttacherVehicle ~= nil and obj:getAttacherVehicle() or nil
                if attacherVehicle ~= nil then
                    return false
                end
                obj.ads_holdDriftBypassSpeedLimit = false
            end

            local origFunc = obj.ads_holdDriftOrigDoCheckSpeedLimit
            if origFunc ~= nil then
                return origFunc(obj, ...)
            end

            return false
        end
    end

    implement.ads_holdDriftBypassSpeedLimit = enabled == true
end

local function restoreHydraulicHoldDriftSpeedLimitBypass(implement)
    if implement == nil then
        return
    end

    if implement.ads_holdDriftOrigDoCheckSpeedLimit ~= nil then
        implement.doCheckSpeedLimit = implement.ads_holdDriftOrigDoCheckSpeedLimit
        implement.ads_holdDriftOrigDoCheckSpeedLimit = nil
    end

    implement.ads_holdDriftBypassSpeedLimit = nil
end

-- ----------------------------------------------------------
--                HYDRAULIC_SPEED_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.HYDRAULIC_SPEED_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying HYDRAULIC_SPEED_MODIFIER effect")
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing HYDRAULIC_SPEED_MODIFIER effect.")
    end
}

-- ----------------------------------------------------------
--              HYDRAULIC_HOLD_DRIFT_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.HYDRAULIC_HOLD_DRIFT_EFFECT.handler = {
    getEffectName = function()
        return "HYDRAULIC_HOLD_DRIFT_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying HYDRAULIC_HOLD_DRIFT_EFFECT:", effectData.value)
        local activeFunc = function(v, dt)
            if v.spec_attacherJoints and v.spec_attacherJoints.attachedImplements and next(v.spec_attacherJoints.attachedImplements) ~= nil then
                for _, implementData in pairs(v.spec_attacherJoints.attachedImplements) do
                    if implementData.object ~= nil then
                        local implement = implementData.object
                        local jointDescIndex = implementData.jointDescIndex
                        local jointDesc = v.spec_attacherJoints.attacherJoints[jointDescIndex]
                        local jointTypeId = jointDesc ~= nil and jointDesc.jointType or nil
                        if jointDesc ~= nil then
                            local driftBlockedByFold = isHydraulicHoldDriftBlockedByFold(implement)
                            local isLowered = implement:getIsLowered()
                            if jointDesc.ads_holdDriftForced == true then
                                if driftBlockedByFold or (isLowered and not jointDesc.isMoving) or jointDesc.moveDown == false then
                                    jointDesc.ads_holdDriftForced = false
                                end
                            end

                            if not driftBlockedByFold and not isLowered and not jointDesc.isMoving and jointDesc.moveDown == false and jointTypeId == 1 then
                                jointDesc.ads_holdDriftForced = true
                                v:setJointMoveDown(jointDescIndex, true, false)
                            end

                            local bypassWorkSpeedLimit = jointDesc.ads_holdDriftForced == true and jointDesc.moveDown == true and jointDesc.isMoving == true and not driftBlockedByFold
                            if bypassWorkSpeedLimit then
                                setHydraulicHoldDriftSpeedLimitBypass(implement, true)
                            else
                                restoreHydraulicHoldDriftSpeedLimitBypass(implement)
                            end
                        end
                    end
                end
            end
        end
        addFuncToActive(vehicle, handler.getEffectName(), activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing HYDRAULIC_HOLD_DRIFT_EFFECT effect.")
        if vehicle.spec_attacherJoints ~= nil and vehicle.spec_attacherJoints.attachedImplements ~= nil then
            for _, implementData in pairs(vehicle.spec_attacherJoints.attachedImplements) do
                if implementData.object ~= nil then
                    restoreHydraulicHoldDriftSpeedLimitBypass(implementData.object)
                end

                local jointDesc = vehicle.spec_attacherJoints.attacherJoints[implementData.jointDescIndex]
                if jointDesc ~= nil then
                    jointDesc.ads_holdDriftForced = false
                end
            end
        end

        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

function ADS_VehiclePerformance.applyHydraulicDamageToAttacher(self, superFunc, dt, ...)
    local rootVehicle = self:getRootVehicle()
    local spec = self.spec_attacherJoints

    local hydraulicEffect = rootVehicle.spec_AdvancedDamageSystem and rootVehicle.spec_AdvancedDamageSystem.activeEffects.HYDRAULIC_SPEED_MODIFIER
    local hydraulicHoldEffect = rootVehicle.spec_AdvancedDamageSystem and rootVehicle.spec_AdvancedDamageSystem.activeEffects.HYDRAULIC_HOLD_DRIFT_EFFECT
    local hydraulicModifier = (hydraulicEffect and hydraulicEffect.value) or 0
    local hydraulicHoldModifier = (hydraulicHoldEffect and hydraulicHoldEffect.value) or 0

    if hydraulicModifier == 0 and hydraulicHoldModifier == 0 then
        return superFunc(self, dt, ...)
    end

    local raisePerformance = math.max(0.05, 1.0 + hydraulicModifier)
    local holdDriftPerformance = math.max(tonumber(hydraulicHoldModifier) or 0, 0.01)

    for _, implement in ipairs(spec.attachedImplements) do
        if implement.object ~= nil then
            local jointDesc = spec.attacherJoints[implement.jointDescIndex]

            if jointDesc.ads_originalMoveDefaultTime == nil then
                jointDesc.ads_originalMoveDefaultTime = jointDesc.moveDefaultTime
            end

            if jointDesc.ads_holdDriftForced == true and jointDesc.moveDown == false then
                jointDesc.ads_holdDriftForced = false
            end

            if jointDesc.moveDown == false and hydraulicModifier ~= 0 then
                jointDesc.moveDefaultTime = jointDesc.ads_originalMoveDefaultTime / raisePerformance
            elseif jointDesc.moveDown == true and jointDesc.ads_holdDriftForced == true and hydraulicHoldModifier > 0 then
                jointDesc.moveDefaultTime = jointDesc.ads_originalMoveDefaultTime / holdDriftPerformance
            else
                jointDesc.moveDefaultTime = jointDesc.ads_originalMoveDefaultTime
            end
        end
    end

    local success, result = pcall(superFunc, self, dt, ...)

    for _, implement in ipairs(spec.attachedImplements) do
        if implement.object ~= nil then
            local jointDesc = spec.attacherJoints[implement.jointDescIndex]

            if jointDesc.ads_originalMoveDefaultTime ~= nil then
                jointDesc.moveDefaultTime = jointDesc.ads_originalMoveDefaultTime
            end
        end
    end

    if not success then
        print("ERROR in original AttacherJoints.onUpdateTick: " .. tostring(result))
    end

    return result
end


function ADS_VehiclePerformance.applyHydraulicDamageToCylindered(self, superFunc, dt, ...)
    local rootVehicle = self:getRootVehicle()
    local spec = self.spec_cylindered

    local hydraulicEffect = rootVehicle.spec_AdvancedDamageSystem and rootVehicle.spec_AdvancedDamageSystem.activeEffects.HYDRAULIC_SPEED_MODIFIER
    local hydraulicModifier = (hydraulicEffect and hydraulicEffect.value) or 0
    if hydraulicModifier == 0 then
        return superFunc(self, dt, ...)
    end

    local performance = math.max(0.05, 1.0 + hydraulicModifier)

    for _, tool in ipairs(spec.movingTools) do
        if tool.ads_originalSpeeds == nil then
            tool.ads_originalSpeeds = {
                rotSpeed = tool.rotSpeed,
                transSpeed = tool.transSpeed,
                animSpeed = tool.animSpeed
            }
        end

        if tool.rotSpeed ~= nil then
            tool.rotSpeed = tool.ads_originalSpeeds.rotSpeed * performance
        end
        if tool.transSpeed ~= nil then
            tool.transSpeed = tool.ads_originalSpeeds.transSpeed * performance
        end
        if tool.animSpeed ~= nil then
            tool.animSpeed = tool.ads_originalSpeeds.animSpeed * performance
        end
    end

    local success, result = pcall(superFunc, self, dt, ...)

    for _, tool in ipairs(spec.movingTools) do
        if tool.ads_originalSpeeds ~= nil then
            if tool.rotSpeed ~= nil then
                tool.rotSpeed = tool.ads_originalSpeeds.rotSpeed
            end
            if tool.transSpeed ~= nil then
                tool.transSpeed = tool.ads_originalSpeeds.transSpeed
            end
            if tool.animSpeed ~= nil then
                tool.animSpeed = tool.ads_originalSpeeds.animSpeed
            end
        end
    end

    if not success then
        log_dbg("ERROR in original Cylindered.onUpdate: " .. tostring(result))
    end

    return result
end


function ADS_VehiclePerformance.applyHydraulicDamageToFoldable(self, superFunc, direction, moveToMiddle, noEventSend)
    local rootVehicle = self:getRootVehicle()
    local spec = self.spec_foldable

    local hydraulicEffect = rootVehicle.spec_AdvancedDamageSystem and rootVehicle.spec_AdvancedDamageSystem.activeEffects.HYDRAULIC_SPEED_MODIFIER
    local hydraulicModifier = (hydraulicEffect and hydraulicEffect.value) or 0
    if hydraulicModifier == 0 then
        return superFunc(self, direction, moveToMiddle, noEventSend)
    end

    local performance = math.max(0.05, 1.0 + hydraulicModifier)

    for _, foldingPart in ipairs(spec.foldingParts) do
        if foldingPart.ads_originalSpeedScale == nil then
            foldingPart.ads_originalSpeedScale = foldingPart.speedScale
        end

        foldingPart.speedScale = foldingPart.ads_originalSpeedScale * performance
    end


    local success, result = pcall(superFunc, self, direction, moveToMiddle, noEventSend)

    for _, foldingPart in ipairs(spec.foldingParts) do
        if foldingPart.ads_originalSpeedScale ~= nil then
            foldingPart.speedScale = foldingPart.ads_originalSpeedScale
        end
    end

    if not success then
        log_dbg("ERROR in original Foldable.setFoldState: " .. tostring(result))
    end

    return result
end


function ADS_VehiclePerformance.applyHydraulicDamageToPlowRotation(self, superFunc, rotationMax, noEventSend, turnAnimationTime)
    local rootVehicle = self:getRootVehicle()
    local hydraulicEffect = rootVehicle.spec_AdvancedDamageSystem and rootVehicle.spec_AdvancedDamageSystem.activeEffects.HYDRAULIC_SPEED_MODIFIER
    local hydraulicModifier = (hydraulicEffect and hydraulicEffect.value) or 0

    local result = superFunc(self, rotationMax, noEventSend, turnAnimationTime)

    if hydraulicModifier ~= 0 and turnAnimationTime == nil then
        local performance = math.max(0.05, 1.0 + hydraulicModifier)
        local spec = self.spec_plow
        local turnAnimation = spec.rotationPart.turnAnimation

        if turnAnimation ~= nil then
            local direction = rotationMax and 1 or -1
            self:setAnimationSpeed(turnAnimation, direction * performance)
        end
    end

    return result
end


function ADS_VehiclePerformance.applyHydraulicDamageToPlowCenterRotation(self, superFunc, noEventSend)
    local rootVehicle = self:getRootVehicle()
    local hydraulicEffect = rootVehicle.spec_AdvancedDamageSystem and rootVehicle.spec_AdvancedDamageSystem.activeEffects.HYDRAULIC_SPEED_MODIFIER
    local hydraulicModifier = (hydraulicEffect and hydraulicEffect.value) or 0

    local result = superFunc(self, noEventSend)

    if hydraulicModifier ~= 0 then
        local performance = math.max(0.05, 1.0 + hydraulicModifier)
        local spec = self.spec_plow
        local turnAnimation = spec.rotationPart.turnAnimation

        if turnAnimation ~= nil then
            local centerPosition = spec.ai.centerPosition
            local animTime = self:getAnimationTime(turnAnimation)

            if animTime ~= centerPosition then
                if animTime < centerPosition then
                    self:setAnimationSpeed(turnAnimation, performance)
                else
                    self:setAnimationSpeed(turnAnimation, -performance)
                end
            end
        end
    end

    return result
end

do
    if not ADS_VehiclePerformance._hydraulicSpeedHooksInstalled then
        local hydraulicSpeedHookDefs = {
            { objectName = "Plow", field = "setRotationMax", wrapperName = "applyHydraulicDamageToPlowRotation" },
            { objectName = "Plow", field = "setRotationCenter", wrapperName = "applyHydraulicDamageToPlowCenterRotation" },
            { objectName = "AttacherJoints", field = "onUpdateTick", wrapperName = "applyHydraulicDamageToAttacher" },
            { objectName = "Cylindered", field = "onUpdate", wrapperName = "applyHydraulicDamageToCylindered" },
            { objectName = "Foldable", field = "setFoldState", wrapperName = "applyHydraulicDamageToFoldable" }
        }

        for _, def in ipairs(hydraulicSpeedHookDefs) do
            local targetObject = _G[def.objectName]
            local wrapperFunc = ADS_VehiclePerformance[def.wrapperName]
            if targetObject ~= nil and targetObject[def.field] ~= nil and wrapperFunc ~= nil then
                targetObject[def.field] = Utils.overwrittenFunction(targetObject[def.field], wrapperFunc)
                log_dbg("HYDRAULIC hook installed:", string.format("%s.%s", def.objectName, def.field))
            else
                log_dbg("HYDRAULIC hook skipped:", string.format("%s.%s", def.objectName, def.field))
            end
        end

        ADS_VehiclePerformance._hydraulicSpeedHooksInstalled = true
    end
end

-- ==========================================================
--               VEHICLE AND WORK PERFORMANCE
-- ==========================================================

-- ----------------------------------------------------------
--                   MAX_SPEED_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.MAX_SPEED_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying MAX_SPEED_MODIFIER effect")
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing MAX_SPEED_MODIFIER effect.")
    end
}

function ADS_VehiclePerformance.getSpeedLimitOverwrite(vehicle, superFunc, onlyIfWorking)
    local speedLimit, doCheckSpeedLimit = superFunc(vehicle, onlyIfWorking)

    local spec_ads = vehicle.spec_AdvancedDamageSystem
    if spec_ads == nil or spec_ads.activeEffects == nil then
        return speedLimit, doCheckSpeedLimit
    end

    local effect = spec_ads.activeEffects.MAX_SPEED_MODIFIER
    if effect == nil or effect.value == nil then
        return speedLimit, doCheckSpeedLimit
    end

    local reduction = math.clamp(tonumber(effect.value) or 0, 0, 0.99)
    if reduction <= 0 then
        return speedLimit, doCheckSpeedLimit
    end

    local motor = vehicle:getMotor()

    if speedLimit == nil or speedLimit >= math.huge then
        local baseMaxMps = nil
        if motor ~= nil then
            baseMaxMps = tonumber(motor.maxForwardSpeedOrigin)
                or tonumber(motor.maxForwardSpeed)
                or (motor.getMaximumForwardSpeed ~= nil and tonumber(motor:getMaximumForwardSpeed()) or nil)
        end
        if baseMaxMps ~= nil then
            speedLimit = baseMaxMps * 3.6
        end
    end

    if speedLimit ~= nil and speedLimit < math.huge then
        speedLimit = speedLimit - speedLimit * reduction
    end

    return speedLimit or math.huge, doCheckSpeedLimit
end

-- ----------------------------------------------------------
--                YIELD_REDUCTION_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.YIELD_REDUCTION_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying YIELD_REDUCTION_MODIFIER effect")
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing YIELD_REDUCTION_MODIFIER effect.")
    end
}

function ADS_VehiclePerformance.addCutterAreaOverwrite(vehicle, superFunc, area, realArea, ...)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    local workprocessDbg = spec_ads ~= nil and spec_ads.debugData ~= nil and spec_ads.debugData.workprocess or nil
    if workprocessDbg ~= nil then
        workprocessDbg.currentHarvestRatio = 1.0
        workprocessDbg.currentHarvestPercent = 100.0
    end

    if spec_ads ~= nil and spec_ads.activeEffects ~= nil then
        local effect = spec_ads.activeEffects.YIELD_REDUCTION_MODIFIER
        if effect ~= nil and effect.value ~= nil then
            local spec_combine = vehicle.spec_combine
            if spec_combine ~= nil then
                local originalScale = spec_combine.threshingScale
                local currentHarvestRatio = math.max(1 + effect.value, 0)
                if workprocessDbg ~= nil then
                    workprocessDbg.currentHarvestRatio = currentHarvestRatio
                    workprocessDbg.currentHarvestPercent = currentHarvestRatio * 100
                end
                spec_combine.threshingScale = math.max(originalScale * currentHarvestRatio, 0)
                local result = superFunc(vehicle, area, realArea, ...)
                spec_combine.threshingScale = originalScale
                return result
            end
        end
    end
    return superFunc(vehicle, area, realArea, ...)
end

-- ----------------------------------------------------------
--                UNLOADING_SPEED_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.UNLOADING_SPEED_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying UNLOADING_SPEED_MODIFIER effect")
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing UNLOADING_SPEED_MODIFIER effect.")
    end
}

function ADS_VehiclePerformance.getDischargeNodeEmptyFactorOverwrite(vehicle, superFunc, dischargeNode, ...)
    local originalFactor = superFunc(vehicle, dischargeNode, ...)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    local workprocessDbg = spec_ads ~= nil and spec_ads.debugData ~= nil and spec_ads.debugData.workprocess or nil
    local currentFactor = originalFactor

    if spec_ads ~= nil and spec_ads.activeEffects ~= nil then
        local effect = spec_ads.activeEffects.UNLOADING_SPEED_MODIFIER
        if effect ~= nil and effect.value ~= nil then
            currentFactor = originalFactor * (1 + effect.value)
        end
    end

    if workprocessDbg ~= nil then
        workprocessDbg.lastUnloadOriginalFactor = originalFactor
        workprocessDbg.lastUnloadFactor = currentFactor
        workprocessDbg.lastUnloadPercent = originalFactor > 0 and (currentFactor / originalFactor) * 100 or 100
    end

    return currentFactor
end

-- ==========================================================
--                  SYSTEM HEALTH MODIFIERS
-- ==========================================================

-- ----------------------------------------------------------
--            BREAKDOWN_PROBABILITIES_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.BREAKDOWN_PROBABILITIES_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying BREAKDOWN_PROBABILITIES_MODIFIER:", effectData.value)
        local spec = vehicle.spec_AdvancedDamageSystem
        spec.extraBreakdownProbability = effectData.value
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing BREAKDOWN_PROBABILITIES_MODIFIER effect.")
        local spec = vehicle.spec_AdvancedDamageSystem
        spec.extraBreakdownProbability = 0
    end
}

-- ----------------------------------------------------------
--                  ENGINE_HEAT_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_HEAT_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_HEAT_MODIFIER:", effectData.value)
        ADS_Thermal.setExtraEngineHeat(vehicle, effectData.value)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_HEAT_MODIFIER effect.")
        ADS_Thermal.setExtraEngineHeat(vehicle, 0)
    end
}

-- ----------------------------------------------------------
--              TRANASMISSION_HEAT_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.TRANASMISSION_HEAT_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying TRANASMISSION_HEAT_MODIFIER:", effectData.value)
        ADS_Thermal.setExtraTransmissionHeat(vehicle, effectData.value)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing TRANASMISSION_HEAT_MODIFIER effect.")
        ADS_Thermal.setExtraTransmissionHeat(vehicle, 0)
    end
}

-- ==========================================================
--              STATEFUL VISUAL AND AUDIO EFFECTS
-- ==========================================================

-- ----------------------------------------------------------
--                THERMOSTAT_STUCK_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.THERMOSTAT_STUCK_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying THERMOSTAT_STUCK_EFFECT")
        local spec = vehicle.spec_AdvancedDamageSystem


        if spec.thermostatStuckedPosition == nil or spec.thermostatStuckedPosition < 0 then
            ADS_Thermal.setThermostatStuckPosition(vehicle, spec.thermostatState)
        end
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing THERMOSTAT_STUCK_EFFECT")
        ADS_Thermal.setThermostatStuckPosition(vehicle, nil)
    end
}

-- ----------------------------------------------------------
--                  IDLE_HUNTING_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.IDLE_HUNTING_EFFECT.handler = {
    getEffectName = function()
        return "IDLE_HUNTING_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying IDLE_HUNTING_EFFECT effect")

        local effectName = handler.getEffectName()
        local motor = vehicle:getMotor()
        effectData.extraData.rpmBackup = motor.minRpm

        local activeFunc = function(v, dt)
            if v:getIsMotorStarted() and v:getLastSpeed() < 0.01 then
                if effectData.extraData.rpmBackup == 0 then
                    effectData.extraData.rpmBackup = motor.minRpm
                end
                effectData.extraData.timer = effectData.extraData.timer + dt
                motor.minRpm = effectData.extraData.rpmBackup * (1 + effectData.value * math.sin(2 * math.pi * effectData.extraData.timer / effectData.extraData.period))
            else
                if effectData.extraData.rpmBackup ~= 0 and  effectData.extraData.rpmBackup ~= motor.minRpm then
                    motor.minRpm = effectData.extraData.rpmBackup
                    effectData.extraData.timer = 0
                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing IDLE_HUNTING_EFFECT effect")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                  DARK_EXHAUST_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.DARK_EXHAUST_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying DARK_EXHAUST_EFFECT effect")
        local originalMinRpmColorName = "exhaustEffectsMinRpmColor"
        local originalMaxRpmColorName = "exhaustEffectsMaxRpmColor"
        local effect = vehicle.spec_motorized.exhaustEffects[#vehicle.spec_motorized.exhaustEffects]

        if effect == nil or effect.minRpmColor == nil or effect.maxRpmColor == nil then
            return
        end

        if vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMinRpmColorName] == nil then
            vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMinRpmColorName] = {
                effect.minRpmColor[1],
                effect.minRpmColor[2],
                effect.minRpmColor[3],
                effect.minRpmColor[4]
            }
        end
        if vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMaxRpmColorName] == nil then
            vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMaxRpmColorName] = {
                effect.maxRpmColor[1],
                effect.maxRpmColor[2],
                effect.maxRpmColor[3],
                effect.maxRpmColor[4]
            }
        end

        local originalMinRpmColorValue = vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMinRpmColorName]
        local originalMaxRpmColorValue = vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMaxRpmColorName]

	    if effect ~= nil then
		    effect.minRpmColor = {0.015, 0.015, 0.02, originalMinRpmColorValue[4] * effectData.value * 6}
		    effect.maxRpmColor = {0.015, 0.015, 0.02, originalMaxRpmColorValue[4] * effectData.value * 12}
	    end

    end,

    remove = function(vehicle, handler)
        log_dbg("Removing DARK_EXHAUST_EFFECT effect")
        local originalMinRpmColorName = "exhaustEffectsMinRpmColor"
        local originalMaxRpmColorName = "exhaustEffectsMaxRpmColor"
        local originalMinRpmColorValue = vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMinRpmColorName]
        local originalMaxRpmColorValue = vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMaxRpmColorName]
        local effect = vehicle.spec_motorized.exhaustEffects[#vehicle.spec_motorized.exhaustEffects]
        if originalMinRpmColorValue ~= nil then
            effect.minRpmColor[1] = originalMinRpmColorValue[1]
            effect.minRpmColor[2] = originalMinRpmColorValue[2]
            effect.minRpmColor[3] = originalMinRpmColorValue[3]
            effect.minRpmColor[4] = originalMinRpmColorValue[4]
            vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMinRpmColorName] = nil
        end
        if originalMaxRpmColorValue ~= nil then
            effect.maxRpmColor[1] = originalMaxRpmColorValue[1]
            effect.maxRpmColor[2] = originalMaxRpmColorValue[2]
            effect.maxRpmColor[3] = originalMaxRpmColorValue[3]
            effect.maxRpmColor[4] = originalMaxRpmColorValue[4]
            vehicle.spec_AdvancedDamageSystem.originalFunctions[originalMaxRpmColorName] = nil
        end
    end
}

-- ----------------------------------------------------------
--          ELECTRICAL_CONTACT_RESISTANCE_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.ELECTRICAL_CONTACT_RESISTANCE_EFFECT.handler = {
    getEffectName = function()
        return "ELECTRICAL_CONTACT_RESISTANCE_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ELECTRICAL_CONTACT_RESISTANCE_EFFECT effect")

        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)
                local spec = v.spec_AdvancedDamageSystem
                local effect = spec.activeEffects.ELECTRICAL_CONTACT_RESISTANCE_EFFECT
                if v.isServer and v:getIsMotorStarted() then
                    if effect and effect.value > 0 then
                        if effect.extraData.status == "IDLE" then
                            local chance = ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value)
                            if math.random() < chance then
                                effect.extraData.status = "SHORTC"
                                effect.extraData.timer = 1000
                                ADS_Electrical.setExtraCurrentPeak(v, 1000)
                            end
                        elseif effect.extraData.status == "SHORTC" then
                            effect.extraData.timer = math.max(effect.extraData.timer - dt, 0)
                            if effect.extraData.timer <= 0 then
                                effect.extraData.status = "IDLE"
                                effect.extraData.timer = 0
                                ADS_Electrical.setExtraCurrentPeak(v, 0)
                            end
                        end
                    end
                else
                    ADS_Electrical.setExtraCurrentPeak(v, 0)
                end
            end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing ELECTRICAL_CONTACT_RESISTANCE_EFFECT effect")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                     SOUND EFFECTS
-- ----------------------------------------------------------

local function adsStopAndResetNoiseSample(sample)
    if sample == nil then return end
    if g_soundManager:getIsSamplePlaying(sample) then
        g_soundManager:stopSample(sample, 0, 0)
    end
    g_soundManager:setSampleVolumeOffset(sample, 0)
    g_soundManager:setSamplePitchOffset(sample, 0)
    if sample.adsOriginalLoops ~= nil then
        sample.loops = sample.adsOriginalLoops
    end
    if sample.adsOriginalVolumeScale ~= nil then
        sample.volumeScale = sample.adsOriginalVolumeScale
    end
end

local function adsUpdateNoiseGate(spec, effectName, targetGate, dt)
    spec.__adsNoiseGates = spec.__adsNoiseGates or {}
    local previousGate = math.clamp(tonumber(spec.__adsNoiseGates[effectName]) or 0, 0, 1)
    local attackMs = 220
    local releaseMs = 520
    local responseMs = targetGate > previousGate and attackMs or releaseMs
    local alpha = math.min((tonumber(dt) or 0) / math.max(responseMs, 1), 1)
    local gate = previousGate + (targetGate - previousGate) * alpha
    gate = math.clamp(gate, 0, 1)
    spec.__adsNoiseGates[effectName] = gate
    return gate
end

local function createEngineNoiseEffectApplicator(effectName, sampleName, gateMode)
    return {
        getEffectName = function()
            return effectName
        end,

        apply = function(vehicle, effectData, handler)
            log_dbg(string.format("Applying %s effect", effectName))
            local activeFunc = function(v, dt)
                local spec_ads = v.spec_AdvancedDamageSystem
                if spec_ads == nil or spec_ads.samples == nil then return end
                local motor = v:getMotor()
                if motor == nil then return end

                local sample = spec_ads.samples[sampleName]
                if sample == nil then return end

                local currentEffect = spec_ads.activeEffects and spec_ads.activeEffects[effectName]
                local baseVolumeScale = math.clamp(tonumber(currentEffect and currentEffect.value) or tonumber(effectData.value) or 1, 0, 2)

                if not v:getIsMotorStarted() then
                    adsStopAndResetNoiseSample(sample)
                    if spec_ads.__adsNoiseGates ~= nil then
                        spec_ads.__adsNoiseGates[effectName] = nil
                    end
                    return
                end

                local minRpm = tonumber(motor.minRpm) or 800
                local maxRpm = math.max(tonumber(motor.maxRpm) or (minRpm + 1), minRpm + 1)
                local lastRpm = (motor.getLastModulatedMotorRpm ~= nil and tonumber(motor:getLastModulatedMotorRpm())) or tonumber(motor.lastMotorRpm) or minRpm
                local rpmN = math.clamp((lastRpm - minRpm) / (maxRpm - minRpm), 0, 1)
                local loadN = math.clamp(tonumber(v:getMotorLoadPercentage()) or 0, 0, 1)
                local accelN = math.clamp(math.abs(tonumber(motor.lastAcceleratorPedal) or 0), 0, 1)
                local hotN = math.clamp(((tonumber(spec_ads.engineTemperature) or 0) - 70) / 40, 0, 1)
                local speedMps = tonumber(v:getLastSpeed()) or 0

                local dynamicIntensity =
                    (0.30 + 0.70 * rpmN)
                    * (0.65 + 0.35 * loadN)
                    * (0.70 + 0.30 * hotN)
                dynamicIntensity = math.clamp(dynamicIntensity, 0, 1.6)

                local gate = 1
                if gateMode == "accel" then
                    local accelThreshold = 0.02
                    local targetGate = math.clamp((accelN - accelThreshold) / (1 - accelThreshold), 0, 1)
                    gate = adsUpdateNoiseGate(spec_ads, effectName, targetGate, dt)
                    baseVolumeScale = baseVolumeScale * gate
                elseif gateMode == "speed" then
                    local speedThresholdMps = 0.20
                    local fullSpeedMps = 2.00
                    local targetGate = math.clamp((speedMps - speedThresholdMps) / (fullSpeedMps - speedThresholdMps), 0, 1)
                    gate = adsUpdateNoiseGate(spec_ads, effectName, targetGate, dt)
                    baseVolumeScale = baseVolumeScale * gate
                end

                if baseVolumeScale <= 0.02 then
                    if (gateMode == "accel" or gateMode == "speed") and gate > 0.001 then
                        baseVolumeScale = 0.02
                    else
                        adsStopAndResetNoiseSample(sample)
                        if spec_ads.__adsNoiseGates ~= nil then
                            spec_ads.__adsNoiseGates[effectName] = nil
                        end
                        return
                    end
                end

                if sample.adsOriginalLoops == nil then
                    sample.adsOriginalLoops = sample.loops
                end
                if sample.adsOriginalVolumeScale == nil then
                    sample.adsOriginalVolumeScale = sample.volumeScale
                end
                sample.loops = 0
                sample.volumeScale = sample.adsOriginalVolumeScale * baseVolumeScale

                if not g_soundManager:getIsSamplePlaying(sample) then
                    g_soundManager:playSample(sample)
                end

                g_soundManager:setSampleVolumeOffset(sample, 0)
                local pitchOffset
                if sampleName == "turboWhistle" then
                    local accelThreshold = 0.02
                    local accelGate = math.clamp((accelN - accelThreshold) / (1 - accelThreshold), 0, 1)
                    pitchOffset = (0.20 * accelGate + 0.16 * (rpmN ^ 1.20) * accelGate + 0.03 * loadN * accelGate) * gate
                elseif sampleName == "fanNoice" then
                    pitchOffset = 0
                elseif sampleName == "wheelHubBearingNoise" then
                    local speedN = math.clamp(speedMps / 15.0, 0, 1)
                    pitchOffset = (0.12 * (speedN ^ 1.10) + 0.03 * loadN * speedN) * gate
                elseif sampleName == "wheelSeizureGrind" then
                    local speedN = math.clamp(speedMps / 12.0, 0, 1)
                    pitchOffset = (0.06 * (speedN ^ 1.05) + 0.05 * loadN * speedN) * gate
                elseif sampleName == "vibrationNoice" then
                    local speedN = math.clamp(speedMps / 15.0, 0, 1)
                    pitchOffset = (0.08 * (speedN ^ 1.05) + 0.02 * loadN * speedN) * gate
                else
                    pitchOffset = 0.24 * (rpmN ^ 1.35) + 0.04 * dynamicIntensity * rpmN
                end
                g_soundManager:setSamplePitchOffset(sample, pitchOffset)
            end

            addFuncToActive(vehicle, effectName, activeFunc)
        end,

        remove = function(vehicle, handler)
            log_dbg(string.format("Removing %s effect", effectName))
            local spec_ads = vehicle.spec_AdvancedDamageSystem
            if spec_ads ~= nil and spec_ads.samples ~= nil then
                adsStopAndResetNoiseSample(spec_ads.samples[sampleName])
                if spec_ads.__adsNoiseGates ~= nil then
                    spec_ads.__adsNoiseGates[effectName] = nil
                end
            end
            removeFuncFromActive(vehicle, handler.getEffectName())
        end
    }
end

M.EffectRegistry.ENGINE_KNOCKING_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("ENGINE_KNOCKING_NOISE_EFFECT", "engineKnocking", nil)
M.EffectRegistry.VALVE_TRAIN_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("VALVE_TRAIN_NOISE_EFFECT", "valveTrainNoise", nil)
M.EffectRegistry.TURBO_WHISTLE_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("TURBO_WHISTLE_NOISE_EFFECT", "turboWhistle", "accel")
M.EffectRegistry.FAN_CLUTCH_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("FAN_CLUTCH_NOISE_EFFECT", "fanNoice", nil)
M.EffectRegistry.VIBRATION_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("VIBRATION_NOISE_EFFECT", "vibrationNoice", "speed")
M.EffectRegistry.WHEEL_HUB_BEARING_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("WHEEL_HUB_BEARING_NOISE_EFFECT", "wheelHubBearingNoise", "speed")
M.EffectRegistry.WHEEL_SEIZURE_GRIND_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("WHEEL_SEIZURE_GRIND_NOISE_EFFECT", "wheelSeizureGrind", "speed")


-- ==========================================================
--                  INTERMITTENT FAILURES
-- ==========================================================

-- ----------------------------------------------------------
--                CVT_PRESSURE_DROP_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.CVT_PRESSURE_DROP_CHANCE.handler = {
    getEffectName = function()
        return "CVT_PRESSURE_DROP_CHANCE"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying CVT_PRESSURE_DROP_CHANCE:", effectData.value)
        local motor = vehicle:getMotor()
        if motor == nil then return end
        if motor.minForwardGearRatio == nil then return end
        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)

            if v:getIsMotorStarted() and v:getLastSpeed() > 1 then
                local effect = v.spec_AdvancedDamageSystem.activeEffects.CVT_PRESSURE_DROP_CHANCE
                if effect == nil then
                    return
                end
                effect.extraData = effect.extraData or {}
                effect.extraData.status = tostring(effect.extraData.status or "IDLE")
                effect.extraData.timer = tonumber(effect.extraData.timer) or 0
                effect.extraData.duration = tonumber(effect.extraData.duration) or 200

                if v.isServer and effect.extraData.status == 'IDLE' and math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                    effect.extraData.status = 'DROP'
                    effect.extraData.timer = effect.extraData.duration

                    ADS_EffectSyncEvent.send(v, handler.getEffectName(), "DROP", effect.extraData.timer, 0, 0)
                end
                if effect.extraData.status == 'DROP' and effect.extraData.timer > 0 then
                    effect.extraData.status = 'PROGRESS'
                end
                if effect.extraData.status == 'PROGRESS' then
                    effect.extraData.timer = effect.extraData.timer - dt
                end
                if effect.extraData.timer <= 0 then
                    effect.extraData.timer = 0
                    effect.extraData.status = 'IDLE'
                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                  ENGINE_STALLS_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_STALLS_CHANCE.handler = {
    getEffectName = function() return "ENGINE_STALLS_CHANCE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_STALLS_CHANCE effect.")
        local effectName = handler.getEffectName()
        local activeFunc = function(v, dt)

            if not v.isServer then return end

            if v:getIsMotorStarted() and not v:getIsAIActive() then
                local effect = v.spec_AdvancedDamageSystem.activeEffects.ENGINE_STALLS_CHANCE
                if effect and effect.value > 0 then
                    if math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                        if v.stopMotor then
                            v:stopMotor()

                            ADS_EffectSyncEvent.send(v, "ENGINE_STALLS_CHANCE", "STALLED")

                            if v:getIsActiveForInput(true) then
                                g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_engine_stalled_message"), 5000)
                            end
                        end
                    end
                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_STALLS_CHANCE effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end,
}

-- ----------------------------------------------------------
--               PTO_AUTO_DISENGAGE_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.PTO_AUTO_DISENGAGE_CHANCE.handler = {
    getEffectName = function() return "PTO_AUTO_DISENGAGE_CHANCE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying PTO_AUTO_DISENGAGE_CHANCE effect.")
        local effectName = handler.getEffectName()

        local function hasActivePtoLoad(rootVehicle)
            if rootVehicle == nil then
                return false
            end

            local ptoActive = rootVehicle.getIsPowerTakeOffActive ~= nil and rootVehicle:getIsPowerTakeOffActive() or false
            local ptoConsuming = rootVehicle.getDoConsumePtoPower ~= nil and rootVehicle:getDoConsumePtoPower() or false
            local ptoRpm = rootVehicle.getPtoRpm ~= nil and (tonumber(rootVehicle:getPtoRpm()) or 0) or 0
            local ptoTorque = 0

            if PowerConsumer ~= nil and PowerConsumer.getTotalConsumedPtoTorque ~= nil then
                local ok, torqueValue = pcall(PowerConsumer.getTotalConsumedPtoTorque, rootVehicle, nil, nil, true)
                if ok then
                    ptoTorque = tonumber(torqueValue) or 0
                end
            end

            return ptoActive or ptoConsuming or ptoRpm > 10 or ptoTorque > 0.001
        end

        local function disengagePtoConsumers(rootVehicle)
            local turnedOff = false
            local visited = {}

            local function walk(vehicleObj)
                if vehicleObj == nil or visited[vehicleObj] then
                    return
                end
                visited[vehicleObj] = true

                local isTurnedOn = vehicleObj.getIsTurnedOn ~= nil and vehicleObj:getIsTurnedOn() or false
                if isTurnedOn and vehicleObj.setIsTurnedOn ~= nil then
                    vehicleObj:setIsTurnedOn(false)
                    turnedOff = true
                end

                if vehicleObj.getAttachedImplements ~= nil then
                    local implements = vehicleObj:getAttachedImplements() or {}
                    for _, implement in pairs(implements) do
                        if implement ~= nil and implement.object ~= nil then
                            walk(implement.object)
                        end
                    end
                end
            end

            walk(rootVehicle)
            return turnedOff
        end

        local activeFunc = function(v, dt)

            local effect = v.spec_AdvancedDamageSystem.activeEffects[effectName]
            if effect == nil or (tonumber(effect.value) or 0) <= 0 then
                return
            end

            effect.extraData = effect.extraData or {}
            if effect.extraData.status == nil then
                effect.extraData.status = "IDLE"
            end

            if effect.extraData.status == "DISENGAGED" then
                if disengagePtoConsumers(v) then
                    if v:getIsActiveForInput(true) then
                        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_pto_auto_disengage_message"), 4000)
                    end
                end
                effect.extraData.status = "IDLE"
                return
            end

            if not v.isServer then
                return
            end

            if not hasActivePtoLoad(v) then
                return
            end

            if effect.extraData.status == "IDLE" and math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                effect.extraData.status = "DISENGAGED"
                ADS_EffectSyncEvent.send(v, effectName, "DISENGAGED", 0, 0, 0)
            end
        end

        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing PTO_AUTO_DISENGAGE_CHANCE effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                    STARTER EFFECTS
-- ----------------------------------------------------------

local function tryStartMotor(dt, value, engTemp, batV)
    local tempFactor = 0
    local batFactor = 1
    local modValue = value
    if engTemp <= -10 then
        tempFactor = math.max((-10 - engTemp) / 2, 0)
        modValue = modValue + tempFactor
    elseif engTemp >= 30 then
        local hotT = math.clamp((engTemp - 30) / 60, 0, 1)
        local hotFactor = 1.0 - 0.3 * hotT
        modValue = modValue * hotFactor
    end

    if batV ~= nil then
        local t = math.clamp((12.2 - batV) / 0.5, 0, 1)
        batFactor = 1 + (t * t)
        modValue = modValue * batFactor
    end
    local mtbfInMinutes = modValue / 60
    local chance = ADS_Utils.getChancePerFrameFromMeanTime(dt, mtbfInMinutes)
    local random = math.random()
    if random < chance then return true end
    return false
end

-- ----------------------------------------------------------
--               ENGINE_HARD_START_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler = {
    getEffectName = function() return "ENGINE_HARD_START_MODIFIER" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_HARD_START_MODIFIER effect")
        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)
            local spec = v.spec_AdvancedDamageSystem
            if spec == nil then return end
            local effect = spec.activeEffects ~= nil and spec.activeEffects[effectName] or nil
            if effect == nil or effect.extraData == nil then
                return
            end

            local motorStartDelay = 1500
            local startFadeMs = 0
            local endFadeMs = -1500
            local crankingPitchOffset = 0

            if effect.extraData.status == 'CRANKING' then
                if effect.extraData.preCrankVoltageV == nil then
                    effect.extraData.preCrankVoltageV = spec.batteryTerminalVoltageV or spec.batteryOpenCircuitVoltageV or 12.2
                end

                crankingPitchOffset = getStarterCrankingPitchOffset(effect.extraData.preCrankVoltageV)
            elseif effect.extraData.preCrankVoltageV ~= nil then
                crankingPitchOffset = getStarterCrankingPitchOffset(effect.extraData.preCrankVoltageV)
            end

            effect.extraData.timer = math.max((effect.extraData.timer or 0) - dt, endFadeMs)

            if v.isClient and effect.extraData.status == 'PASSED' then
                playStarterCrankingEndSample(spec, crankingPitchOffset)
            end

            if effect.extraData.timer <= startFadeMs and effect.extraData.timer >= endFadeMs then
                local starterCrankingEndSample = spec.samples ~= nil and spec.samples.starterCrankingEnd or nil
                if starterCrankingEndSample ~= nil then
                    local currentVolume = starterCrankingEndSample.current ~= nil
                        and starterCrankingEndSample.current.volume
                        or nil
                    local baseVolume = tonumber(currentVolume) or 2.0
                    local t = math.clamp(math.abs(effect.extraData.timer / endFadeMs), 0, 1)
                    local easedT = t * t
                    local offset = math.max(-(baseVolume * easedT), -0.65)

                    if g_soundManager:getIsSamplePlaying(starterCrankingEndSample) then
                        g_soundManager:setSampleVolumeOffset(starterCrankingEndSample, offset)
                    end
                end
            end

            if effect.extraData.timer <= 0 and effect.extraData.status == 'PASSED' then
                v:startMotor(false, true)
                effect.extraData.status = 'IDLE'
                effect.extraData.preCrankVoltageV = nil
            end

            if not v:getIsMotorStarted() and spec.startButtonHeld and effect.extraData.status == 'CRANKING' then
                local rawEngineTemp = spec.rawEngineTemperature or spec.engineTemperature or -99
                if v.isServer and tryStartMotor(dt, effect.value, rawEngineTemp, effect.extraData.preCrankVoltageV) then
                    effect.extraData.timer = motorStartDelay
                    effect.extraData.status = 'PASSED'
                    if v.isClient then
                        playStarterCrankingEndSample(spec, crankingPitchOffset)
                    end
                    ADS_EffectSyncEvent.send(vehicle, handler.getEffectName(), "PASSED", motorStartDelay, 0, 0)
                end

            elseif not spec.startButtonHeld and effect.extraData.status == 'CRANKING' then
                if effect.extraData.status == 'CRANKING' then
                    effect.extraData.status = 'IDLE'
                    effect.extraData.preCrankVoltageV = nil
                end
            end

            syncStarterCrankingSample(v)
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_HARD_START_MODIFIER effect.")
        local effect = vehicle.spec_AdvancedDamageSystem
            and vehicle.spec_AdvancedDamageSystem.activeEffects
            and vehicle.spec_AdvancedDamageSystem.activeEffects.ENGINE_HARD_START_MODIFIER
            or nil
        local starterSample = (vehicle.spec_AdvancedDamageSystem
            and vehicle.spec_AdvancedDamageSystem.samples
            and vehicle.spec_AdvancedDamageSystem.samples.starter)
            or nil

        if effect ~= nil and effect.extraData ~= nil then
            local extra = effect.extraData
            if starterSample ~= nil and extra.soundPlaying == true then
                g_soundManager:stopSample(starterSample, 0, 0)
            end
            if starterSample ~= nil and extra.originalLoops ~= nil then
                starterSample.loops = extra.originalLoops
            end
            extra.soundPlaying = false
            extra.status = "IDLE"
            extra.timer = 0
            extra.preCrankVoltageV = nil
        end
        syncStarterCrankingSample(vehicle)
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

function ADS_VehiclePerformance.onStartButtonAction(self, actionName, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    local spec = self ~= nil and self.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    local value = tonumber(inputValue) or 0
    local isPressed = binding ~= nil and binding.isPressed == true
    local currentlyHeld = isPressed or value > 0.5
    local wasHeld = spec.startButtonHeld == true

    local _prevStartButtonDown = spec.startButtonDown
    local _prevStartButtonUp = spec.startButtonUp
    local _prevStartButtonHeld = spec.startButtonHeld

    spec.startButtonDown = currentlyHeld and not wasHeld
    spec.startButtonUp = not currentlyHeld and wasHeld
    spec.startButtonHeld = currentlyHeld

    if _prevStartButtonDown ~= spec.startButtonDown or _prevStartButtonUp ~= spec.startButtonUp or _prevStartButtonHeld ~= spec.startButtonHeld then
        ADS_StartButtonEvent.send(self, spec.startButtonDown, spec.startButtonHeld, spec.startButtonUp)
    end

    if spec.startButtonDown then
        local automaticMotorStartEnabled = g_currentMission ~= nil
            and g_currentMission.missionInfo ~= nil
            and g_currentMission.missionInfo.automaticMotorStartEnabled == true

        if not automaticMotorStartEnabled then
            if actionName == InputAction.TOGGLE_MOTOR_STATE then
                Motorized.actionEventToggleMotorState(self, actionName, inputValue, callbackState, isAnalog)
            elseif actionName == InputAction.MOTOR_STATE_ON then
                Motorized.actionEventSetMotorStateOn(self, actionName, inputValue, callbackState, isAnalog)
            end
        end
    end
end

function ADS_VehiclePerformance.startMotor(self, superFunc, noEventSend, passed)
    local spec = self.spec_AdvancedDamageSystem
    local engineFailure = spec and spec.activeEffects.ENGINE_FAILURE
    local engineHardStart = spec and spec.activeEffects.ENGINE_HARD_START_MODIFIER
    local automaticMotorStartEnabled = g_currentMission ~= nil
        and g_currentMission.missionInfo ~= nil
        and g_currentMission.missionInfo.automaticMotorStartEnabled == true
    local hasManualStartInput = spec ~= nil and (spec.startButtonHeld == true or spec.startButtonDown == true)
    local isAutomaticStartAttempt = automaticMotorStartEnabled and not hasManualStartInput


    if self.spec_AdvancedDamageSystem == nil or (engineFailure == nil and engineHardStart == nil) or passed then
        superFunc(self, noEventSend)
        return
    end

    if self:getIsAIActive() and not engineFailure then
        superFunc(self, noEventSend)
        return
    end

    if engineFailure then
        if engineFailure.extraData.starter then
            if isAutomaticStartAttempt then
                return
            end
            engineFailure.extraData.status = 'CRANKING'
            ADS_EffectSyncEvent.send(self, 'ENGINE_FAILURE', "CRANKING", 0, 0, 0)
        end
        return
    end

    if engineHardStart and engineHardStart.extraData.status == 'IDLE' then
        if isAutomaticStartAttempt then
            return
        end
        engineHardStart.extraData.status = 'CRANKING'
        ADS_EffectSyncEvent.send(self, 'ENGINE_HARD_START_MODIFIER', "CRANKING", 0, 0, 0)
        return
    end
end

-- ----------------------------------------------------------
--               GEAR_SHIFT_FAILURE_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.GEAR_SHIFT_FAILURE_CHANCE.handler = {
    getEffectName = function()
        return "GEAR_SHIFT_FAILURE_CHANCE"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying GEAR_SHIFT_FAILURE_CHANCE:", effectData.value)

        local effectName = handler.getEffectName()

        if vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] == nil then
            vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] = function(v, dt)

                if v:getIsMotorStarted() then
                    local spec = v.spec_AdvancedDamageSystem
                    local effect = spec.activeEffects.GEAR_SHIFT_FAILURE_CHANCE
                    if effect and effect.value > 0 and effect.extraData.status == "FAILED" then
                        effect.extraData.timer = effect.extraData.timer + dt
                        if effect.extraData.timer > effect.extraData.duration then
                            effect.extraData.timer = 0
                            effect.extraData.status = "IDLE"
                        end
                    end
                end
            end
        end
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing GEAR_SHIFT_FAILURE_CHANCE effect.")

        local effectName = handler.getEffectName()
        if vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] ~= nil then
            vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] = nil
        end
    end
}

if VehicleMotor ~= nil and VehicleMotor.shiftGear ~= nil then
    VehicleMotor.shiftGear = Utils.overwrittenFunction(VehicleMotor.shiftGear, function(self, superFunc, up)
        local vehicle = self.vehicle
        if vehicle ~= nil then
            local spec_ads = vehicle.spec_AdvancedDamageSystem
            if spec_ads ~= nil and spec_ads.activeEffects ~= nil then
                local effect = spec_ads.activeEffects.GEAR_SHIFT_FAILURE_CHANCE
                if effect ~= nil and effect.value ~= nil then
                    if effect.extraData.status == "FAILED" then return end
                    if vehicle.isServer and math.random() < effect.value then
                        effect.extraData.status = "FAILED"
                        ADS_EffectSyncEvent.send(vehicle, "GEAR_SHIFT_FAILURE_CHANCE", "FAILED", 0, 0, 0)
                        if spec_ads and effect.value < 1.0 then
                            g_soundManager:playSample(spec_ads.samples['transmissionShiftFailed' .. math.random(3)])
                        end
                        return
                    end
                end
            end
        end
        return superFunc(self, up)
    end)
end

if VehicleMotor ~= nil and VehicleMotor.selectGear ~= nil then
    VehicleMotor.selectGear = Utils.overwrittenFunction(VehicleMotor.selectGear, function(self, superFunc, gearIndex, activation)
        local vehicle = self.vehicle
        if vehicle ~= nil then
            local spec_ads = vehicle.spec_AdvancedDamageSystem
            if spec_ads ~= nil and spec_ads.activeEffects ~= nil then
                local effect = spec_ads.activeEffects.GEAR_SHIFT_FAILURE_CHANCE
                if effect ~= nil and effect.value ~= nil then
                    if effect.extraData.status == "FAILED" then return end
                    if activation then
                        if vehicle.isServer and math.random() < effect.value then
                            effect.extraData.status = "FAILED"
                            ADS_EffectSyncEvent.send(vehicle, "GEAR_SHIFT_FAILURE_CHANCE", "FAILED", 0, 0, 0)
                            if spec_ads and effect.value < 1.0 then
                                g_soundManager:playSample(spec_ads.samples['transmissionShiftFailed' .. math.random(3)])
                            end
                            return
                        end
                    end
                end
            end
        end
        return superFunc(self, gearIndex, activation)
    end)
end

if VehicleMotor ~= nil and VehicleMotor.updateGear ~= nil then
    VehicleMotor.updateGear = Utils.overwrittenFunction(VehicleMotor.updateGear, function(self, superFunc, acceleratorPedal, brakePedal, dt)
        local vehicle = self.vehicle
        local wasShifting = (self.gear == 0 and self.gearChangeTimer > 0)
        local adjAcceleratorPedal, adjBrakePedal = superFunc(self, acceleratorPedal, brakePedal, dt)
        local isShifting = (self.gear == 0 and self.gearChangeTimer > 0)

        if vehicle ~= nil and isShifting and not wasShifting then
            local spec_ads = vehicle.spec_AdvancedDamageSystem
            if spec_ads ~= nil and spec_ads.activeEffects ~= nil then
                local effect = spec_ads.activeEffects.GEAR_SHIFT_FAILURE_CHANCE
                if effect ~= nil and effect.value ~= nil then
                    if vehicle.isServer and math.random() < effect.value then
                        effect.extraData.status = "FAILED"
                        effect.extraData.timer = 0

                        self.gearChangeTimer = effect.extraData.duration
                        self.autoGearChangeTimer = effect.extraData.duration

                        ADS_EffectSyncEvent.send(vehicle, "GEAR_SHIFT_FAILURE_CHANCE", "FAILED", 0, 0, effect.extraData.duration)

                        if spec_ads and effect.value < 1.0 then
                            g_soundManager:playSample(spec_ads.samples['transmissionShiftFailed' .. math.random(3)])
                        end
                    end
                    if effect.value >= 1.0 then
                        self.targetGear = self.previousGear
                    end
                end
            end
        end

        return adjAcceleratorPedal, adjBrakePedal
    end)
end

-- ----------------------------------------------------------
--                 GEAR_REJECTION_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.GEAR_REJECTION_CHANCE.handler = {
    getEffectName = function() return "GEAR_REJECTION_CHANCE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying GEAR_REJECTION_CHANCE effect")
        local effectName = handler.getEffectName()
        local activeFunc = function(v, dt)
            if v:getIsMotorStarted() then
                local effect = v.spec_AdvancedDamageSystem.activeEffects.GEAR_REJECTION_CHANCE
                if effect and effect.value > 0 then
                    local motor = v:getMotor()
                    if effect.extraData.status == 'REJECTED' then
                        motor.targetGear = 0
                        effect.extraData.timer = effect.extraData.timer + dt
                        if effect.extraData.timer >= effect.extraData.duration then
                            effect.extraData.status = 'IDLE'
                            g_soundManager:playSample(vehicle.spec_AdvancedDamageSystem.samples['transmissionShiftFailed' .. math.random(3)])
                        end

                    elseif v.isServer and v:getMotorLoadPercentage() > 0.8 and effect.extraData.status == 'IDLE' then
                        if math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                            effect.extraData.status = 'REJECTED'
                            effect.extraData.timer = 0
                            if motor and motor.setGear then
                                motor:setGear(0, false)

                                ADS_EffectSyncEvent.send(v, "GEAR_REJECTION_CHANCE", "REJECTED", 0)

                                g_soundManager:playSample(v.spec_AdvancedDamageSystem.samples.gearDisengage1)
                                if v:getIsActiveForInput(true) then
                                    g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_gear_disengage_message", 3000))
                                end
                            end
                        end
                    end
                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing GEAR_REJECTION_CHANCE effect")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                 LIGHTS_FLICKER_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.LIGHTS_FLICKER_CHANCE.handler = {
    getEffectName = function()
        return "LIGHTS_FLICKER_CHANCE"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying LIGHTS_FLICKER_CHANCE effect")

        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)
                if v:getIsMotorStarted() then
                    local spec = v.spec_AdvancedDamageSystem
                    local effect = spec.activeEffects.LIGHTS_FLICKER_CHANCE
                    if effect and effect.value > 0 then
                        if v.spec_lights == nil then return end

                        if effect.extraData.status == 'FLICKING' and effect.extraData.timer < effect.extraData.duration then
                            effect.extraData.timer = effect.extraData.timer + dt
                            local maxMask = v.spec_lights.maxLightStateMask
                            local randomMask = math.random(0, maxMask)
                            v:setLightsTypesMask(randomMask, true, true)

                        elseif effect.extraData.status == 'FLICKING' and effect.extraData.timer > effect.extraData.duration then
                            effect.extraData.status = 'IDLE'
                            effect.extraData.timer = 0
                            v:setLightsTypesMask(effect.extraData.maskBackup, true, true)

                        elseif v.isServer and effect.extraData.status == 'IDLE' then
                            if math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                                effect.extraData.maskBackup = v:getLightsTypesMask()
                                if effect.extraData.maskBackup == 0 then return end
                                effect.extraData.status = 'FLICKING'

                                ADS_EffectSyncEvent.send(v, "LIGHTS_FLICKER_CHANCE", "FLICKING", 0, effect.extraData.maskBackup)

                            end
                        end
                    end
                end
            end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing LIGHTS_FLICKER_CHANCE effect")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                      EMPTY_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.EMPTY_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying EMPTY_EFFECT effect")
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing EMPTY_EFFECT effect.")
    end
}

-- ----------------------------------------------------------
--                   MOTOR AVAILABILITY
-- ----------------------------------------------------------

function ADS_VehiclePerformance.getCanMotorRun(self, superFunc)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or self:getIsADSExcluded() then
        return superFunc(self)
    end

    if (spec and spec.activeEffects.ENGINE_FAILURE) then
        if spec.activeEffects.ENGINE_FAILURE.extraData.starter  then
            return superFunc(self)
        else
            return false
        end
    elseif self:isUnderService() then
        if self:getIsActiveForInput(true) then
            g_currentMission:showBlinkingWarning(g_i18n:getText(self:getCurrentStatus()) .. " " .. g_i18n:getText("ads_breakdown_at_progress_message", 100))
        end
        return false
    end
    return superFunc(self)
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                 PUBLIC VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "updateBreakdownSystems", M.updateBreakdownSystems)
    SpecializationUtil.registerFunction(vehicleType, "recalculateAndApplyEffects", M.recalculateAndApplyEffects)
    SpecializationUtil.registerFunction(vehicleType, "recalculateAndApplyIndicators", M.recalculateAndApplyIndicators)
    SpecializationUtil.registerFunction(vehicleType, "addBreakdown", M.addBreakdown)
    SpecializationUtil.registerFunction(vehicleType, "removeBreakdown", M.removeBreakdown)
    SpecializationUtil.registerFunction(vehicleType, "hasBreakdown", M.hasBreakdown)
    SpecializationUtil.registerFunction(vehicleType, "setBreakdownCondition", M.setBreakdownCondition)
    SpecializationUtil.registerFunction(vehicleType, "getActiveBreakdowns", M.getActiveBreakdowns)
    SpecializationUtil.registerFunction(vehicleType, "hasEffect", M.hasEffect)
    SpecializationUtil.registerFunction(vehicleType, "getPerformanceScale", M.getPerformanceScale)
    SpecializationUtil.registerFunction(vehicleType, "setBreakdownVisible", M.setBreakdownVisible)
    SpecializationUtil.registerFunction(vehicleType, "setBreakdownSelectedForRepair", M.setBreakdownSelectedForRepair)
end

-- ----------------------------------------------------------
--                VANILLA FUNCTION OVERRIDES
-- ----------------------------------------------------------

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanMotorRun", M.getCanMotorRun)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "startMotor", M.startMotor)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "setLightsTypesMask", M.setLightsTypesMask)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSpeedLimit", M.getSpeedLimitOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateVehiclePhysics", M.updateVehiclePhysics)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsDischargeNodeActive", M.getIsDischargeNodeActiveOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateConsumers", M.updateConsumersOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "addCutterArea", M.addCutterAreaOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getDischargeNodeEmptyFactor", M.getDischargeNodeEmptyFactorOverwrite)
end

