-- Draft readings and effect targets are calculated without changing live state.
-- Chain oil previews use only the level deficit, with no cartridge factors.
-- Server-side tools for the console-only ADS Test Lab. Rows and mutations
-- share the same applicability checks and bounds. Consumable edits validate
-- the whole item before applying any field. Snapshots are kept per loaded
-- vehicle. The live Vehicle panel samples only its selected system. Test
-- overrides belong to that machine and are never written to the savegame.
-- The single-player start bench mounts temporary operating state until
-- reset, leaving the cab or saving. It never schedules a successful start.
ADS_TestLabTools = ADS_TestLabTools or {}

local M = ADS_TestLabTools
local modName = g_currentModName
local HOUR_MS = 60 * 60 * 1000
local TORQUE_EFFECT = "ENGINE_TORQUE_MODIFIER"
local DRAFT_EFFECT = "IMPLEMENT_DRAFT_FORCE_MODIFIER"

-- ==========================================================
--                        EDITABLE STATE
-- ==========================================================

local CONSUMABLES = {
    {"motorOil", "ads_ws_consumable_motor_oil"},
    {"gearOil", "ads_ws_consumable_gear_oil"},
    {"engineDeposits", "ads_test_lab_tool_deposits"},
    {"oilFilter", "ads_ws_consumable_oil_filter"},
    {"airFilter", "ads_ws_consumable_air_filter"},
    {"transmissionHydraulicOil", "ads_ws_consumable_transmission_hydraulic_oil"},
    {"transmissionHydraulicOilFilter", "ads_ws_consumable_transmission_hydraulic_filter"},
    {"hydraulicOil", "ads_ws_consumable_hydraulic_oil"},
    {"hydraulicOilFilter", "ads_ws_consumable_hydraulic_filter"},
    {"fuelFilter", "ads_ws_consumable_fuel_filter"},
    {"coolant", "ads_ws_consumable_coolant"},
    {"battery", "ads_ws_consumable_battery"},
    {"workUnitLubrication", "ads_ws_consumable_work_unit_lubrication"},
    {"harvestDriveLubrication", "ads_ws_consumable_harvest_drive_lubrication"},
    {"harvestProcessingLubrication", "ads_ws_consumable_harvest_processing_lubrication"},
    {"harvestUnloadingLubrication", "ads_ws_consumable_harvest_unloading_lubrication"},
    {"chassisLubrication", "ads_ws_consumable_chassis_lubrication"},
    {"loaderLubrication", "ads_ws_consumable_loader_lubrication"},
    {"hitchLubrication", "ads_ws_consumable_hitch_lubrication"},
    {"ptoLubrication", "ads_ws_consumable_pto_lubrication"},
    {"implementJointLubrication", "ads_test_lab_tool_joints"},
    {"implementBearingLubrication", "ads_test_lab_tool_bearings"},
    {"implementChainLubrication", "ads_test_lab_tool_chain"},
    {"implementFasteners", "ads_test_lab_tool_fasteners"}
}

local CONSUMABLE_FIELDS = {
    {"level", "ads_test_lab_tool_level"},
    {"quality", "ads_ws_detail_quality"},
    {"clogging", "ads_test_lab_tool_clogging"},
    {"permanentClogging", "ads_test_lab_tool_permanent_clogging"},
    {"health", "ads_test_lab_tool_health"}
}

local BLOW_OUT_FIELDS = {
    {"radiatorClogging", "ads_inspection_radiator"},
    {"airIntakeClogging", "ads_test_lab_tool_intake"}
}
local CONSUMABLE_NAMES, BLOW_OUT_NAMES = {}, {}
for _, item in ipairs(CONSUMABLES) do CONSUMABLE_NAMES[item[1]] = item[2] end
for _, item in ipairs(BLOW_OUT_FIELDS) do BLOW_OUT_NAMES[item[1]] = item[2] end

local THERMAL_FIELDS = {
    {"rawEngineTemperature", "engineTemperature", "ads_test_lab_tool_engine_temperature", 160},
    {"rawTransmissionTemperature", "transmissionTemperature", "ads_test_lab_tool_transmission_temperature", 180},
    {"rawHydraulicOilTemperature", "hydraulicOilTemperature", "ads_test_lab_tool_hydraulic_temperature", 180}
}

local function isTemperature(id)
    for _, field in ipairs(THERMAL_FIELDS) do
        if id == field[1] then return true end
    end
    return false
end

local SCENARIOS = {
    {"aged", "ads_test_lab_tool_aged", "ads_test_lab_tool_aged_detail"},
    {"neglected", "ads_test_lab_tool_neglected", "ads_test_lab_tool_neglected_detail"},
    {"alternator", "ads_test_lab_tool_alternator", "ads_test_lab_tool_alternator_detail"},
    {"cooling", "ads_test_lab_tool_cooling", "ads_test_lab_tool_cooling_detail"},
    {"multiple", "ads_test_lab_tool_multiple", "ads_test_lab_tool_multiple_detail"}
}

local COMPONENT_SNAPSHOT_FIELDS = {
    "resource", "stress", "defect", "defectRevealed", "failureTotalStress",
    "failureMaintenanceStress", "failureDefect", "failureOperationStress",
    "failureOperationReason", "failureOperationCritical"
}
local FAULT_SNAPSHOT_FIELDS = {"componentId", "breakdownProgress", "isVisible", "isSelectedForRepair"}

local function finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function getSpec(vehicle)
    if vehicle == nil then return nil end
    return vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
end

local function localize(key)
    return ADS_TestLabDialog.t(key)
end

local function getConsumable(vehicle, id)
    local applicability = id == "engineDeposits" and "motorOil" or id
    if ADS_Consumables.isConsumableApplicable(vehicle, applicability) then
        local state = ADS_Consumables.getConsumableState(vehicle, id)
        if state ~= nil and state.installed ~= false then return state end
    end
end

local function getFuelUnit(vehicle)
    if vehicle.getConsumerFillUnitIndex == nil or vehicle.getFillUnitCapacity == nil
        or vehicle.getFillUnitFillLevel == nil or vehicle.addFillUnitFillLevel == nil or FillType == nil then
        return nil
    end
    for _, key in ipairs({"DIESEL", "METHANE", "ELECTRICCHARGE"}) do
        local fillType = FillType[key]
        local index = fillType ~= nil and vehicle:getConsumerFillUnitIndex(fillType) or nil
        local capacity = index ~= nil and vehicle:getFillUnitCapacity(index) or nil
        if finite(capacity) and capacity > 0 then return index, fillType, capacity end
    end
end

local function flush(vehicle)
    local owner = vehicle.spec_AdvancedDamageSystem ~= nil and AdvancedDamageSystem or AdvancedDamageSystemImplement
    if owner ~= nil and owner.flushInactiveSimulation ~= nil then
        owner.flushInactiveSimulation(vehicle)
    end
end

local function refreshConsumables(vehicle, electrical)
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        ADS_Consumables.normalizeState(vehicle)
        if electrical and getConsumable(vehicle, "battery") ~= nil then
            ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
            ADS_Electrical.raiseDirty(vehicle)
        end
    end
    ADS_Consumables.raiseDirty(vehicle)
end

local function setHours(vehicle, value)
    if not ADS_VehicleState.setTrackedOperatingTime(vehicle, value * HOUR_MS, false) then
        return false, "Cannot change operating time"
    end
    ADS_VehicleState.raiseDirty(vehicle)
    return true
end

local function setAdjustment(vehicle, effect, value)
    if value == 0 then
        ADS_VehiclePerformance.removeDebugEffect(vehicle, effect)
        return true
    end
    local ok, reason = ADS_VehiclePerformance.setDebugEffect(vehicle, effect, {value = value})
    if ok or reason == "unchanged" then return true end
    return false, reason
end

local function refreshComponents(vehicle)
    ADS_Components.recalculateSystemResources(vehicle)
    ADS_Components.raiseDirty(vehicle)
    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    if vehicle.reconcileEffectLifecycle ~= nil then vehicle:reconcileEffectLifecycle() end
end

local function addConsumableField(fields, id, label, value, min, max)
    if finite(value) then
        fields[#fields + 1] = {id = id, label = label, value = value, min = min, max = max, step = 0.01, unit = "%"}
    end
end

-- Resolve the same fields for the UI, the report and server validation.
local function getConsumableEditor(vehicle, id)
    local spec = getSpec(vehicle)
    -- The implement getter lazily initializes missing points. Do not initialize
    -- or normalize a partially loaded implement just by opening the editor.
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil
        and (spec.consumables == nil or spec.consumables.implementChainLubrication == nil) then return nil end
    local name = BLOW_OUT_NAMES[id]
    local fields = {}
    if name ~= nil then
        if vehicle.spec_AdvancedDamageSystem ~= nil and AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut") then
            addConsumableField(fields, "clogging", "ads_test_lab_tool_clogging", spec[id], 0, 1)
            if #fields > 0 then return spec, name, fields end
        end
        return nil
    end
    name = CONSUMABLE_NAMES[id]
    if name == nil then return nil end
    if id == "hydraulicOil" or id == "hydraulicOilFilter" then
        local oil, filter = ADS_Consumables.getHydraulicOilKey(vehicle)
        if id ~= oil and id ~= filter then return nil end
    end
    local state = getConsumable(vehicle, id)
    if state == nil then return nil end
    for _, item in ipairs(CONSUMABLE_FIELDS) do
        local field = item[1]
        local min = field == "health" and 0.0001 or 0
        local max = field == "level" and ADS_Consumables.getFluidLevelCeiling(id) or 1
        addConsumableField(fields, field, item[2], state[field], min, max)
    end
    if id == "battery" then
        addConsumableField(fields, "batterySoc", "ads_ws_detail_battery_charge", spec.batterySoc, 0, 1)
    end
    local isGrease = id ~= "implementChainLubrication" and ADS_Consumables.LUBRICATION_KEYS[id] == true
    local tier
    if id ~= "implementChainLubrication" then
        tier = isGrease and ADS_Consumables.getGreaseTier(vehicle, id) or ADS_Consumables.getStateTier(state)
    end
    if #fields == 0 and tier == nil then return nil end
    name = ADS_Consumables.getConsumableNameKey(vehicle, id, name)
    return state, name, fields, tier, isGrease
end

local function eachConsumableEditor(vehicle, emit)
    for _, definitions in ipairs({CONSUMABLES, BLOW_OUT_FIELDS}) do
        for _, definition in ipairs(definitions) do
            local id = definition[1]
            local state, name, fields, tier, isGrease = getConsumableEditor(vehicle, id)
            if state ~= nil then emit(id, name, fields, tier, isGrease) end
        end
    end
end

local function eachVehicleEditor(vehicle, emit)
    local spec = getSpec(vehicle)
    local motorized = vehicle.spec_AdvancedDamageSystem ~= nil
    if motorized and vehicle.setOperatingTime ~= nil then
        emit("hours", "ads_test_lab_tool_hours", ADS_Utils.getOperatingHours(vehicle), 0, 100000, 1, "h",
            "ads_test_lab_tool_hours_detail", function(value) return setHours(vehicle, value) end)
    end
    if vehicle.getDirtAmount ~= nil and vehicle.setDirtAmount ~= nil then
        emit("dirt", "ads_test_lab_tool_dirt", vehicle:getDirtAmount(), 0, 1, 0.01, "%", nil, function(value)
            vehicle:setDirtAmount(value)
            return true
        end)
    end
    local index, fillType, capacity = getFuelUnit(vehicle)
    if index ~= nil and ToolType ~= nil and vehicle.getOwnerFarmId ~= nil then
        emit("fuel", "ads_test_lab_tool_fuel", vehicle:getFillUnitFillLevel(index) / capacity, 0, 1, 0.01, "%",
            nil, function(value)
                local target = value * capacity
                local delta = target - vehicle:getFillUnitFillLevel(index)
                if math.abs(delta) > 0.0001 then
                    vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), index, delta, fillType, ToolType.UNDEFINED)
                end
                if math.abs(vehicle:getFillUnitFillLevel(index) - target) < 0.01 then return true end
                return false, "Fuel system did not accept the requested level"
            end)
    end
    if not motorized and vehicle.spec_powerConsumer ~= nil and (vehicle.spec_powerConsumer.maxForce or 0) > 0 then
        local draft = spec.debugEffects and spec.debugEffects[DRAFT_EFFECT]
        local _, definition = ADS_VehiclePerformance.getEffectDefinition(DRAFT_EFFECT)
        local bounds = definition.valueBounds
        emit("draft", "ads_lab_draft", draft and draft.value or 0, bounds.min, bounds.max, 0.01, "%",
            "ads_lab_draftHint", function(value) return setAdjustment(vehicle, DRAFT_EFFECT, value) end)
    end
    if motorized then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        if motor ~= nil and motor.torqueCurve ~= nil then
            local power = spec.debugEffects ~= nil and spec.debugEffects[TORQUE_EFFECT] or nil
            local max = ADS_Config.VEHICLE_PERFORMANCE.ENGINE_TORQUE_MODIFIER_MAX
            emit("torque", "ads_test_lab_tool_torque", power ~= nil and power.value or 0, -0.95, max, 0.01, "%",
                "ads_test_lab_tool_torque_detail", function(value) return setAdjustment(vehicle, TORQUE_EFFECT, value) end)
        end
        for _, item in ipairs(THERMAL_FIELDS) do
            local raw, smooth, title, max = item[1], item[2], item[3], item[4]
            if finite(spec[raw]) then
                emit(raw, title, spec[raw], -80, max, 1, "°C", "ads_lab_freezeHint", function(value, mode)
                    ADS_Thermal.flushParked(vehicle)
                    if mode == "hold" then value = spec[raw] end
                    if mode ~= nil and mode ~= "" then
                        local frozen = spec.testLabFrozenTemperatures or {}
                        frozen[raw] = mode ~= "resume" or nil
                        spec.testLabFrozenTemperatures = next(frozen) and frozen or nil
                    end
                    spec[raw], spec[smooth] = value, value
                    ADS_Thermal.raiseDirty(vehicle)
                    return true
                end)
            end
        end
    end
end

local function selectVehicleEditor(vehicle, id, value)
    local setter
    eachVehicleEditor(vehicle, function(editorId, _, _, min, max, _, _, _, set)
        if editorId == id and value >= min and value <= max then setter = set end
    end)
    return setter
end

-- The editor and the server share the same allowlist. Limits and actual
-- equipment availability belong to the simulation that owns each setting.
local SYSTEMS = {
    {section = "thermal", fields = {
        {"thermostat", "%"}, {"fan", "%"}, {"transmissionCooler", "%"}, {"hydraulicCooler", "%"}, {"ambient", "°C"}
    }},
    {section = "electrical", fields = {
        {"batteryTempC", "°C"}, {"batteryNominalAh", "Ah"}, {"alternatorRatedA", "A"},
        {"extraLoadA", "A"}, {"crankingA", "A"}, {"terminalsDisconnected", {"connected", "disconnected"}},
        {"freezeCharge", {"off", "on"}}
    }},
    {section = "hydraulics", fields = {
        {"pumpType", {"gearPump", "loadSensing"}}, {"pumpFlowLpm", "L/min"}, {"reliefPressureBar", "bar"},
        {"ratedRpm", "rpm"}, {"autoThrottle", {"off", "proportional", "stepped"}},
        {"separateSteeringPump", {"shared", "separate"}}, {"rearLiftCapacityKg", "kg"},
        {"frontLiftCapacityKg", "kg"}, {"boomLiftCapacityKg", "kg"},
        {"testFlowLpm", "L/min"}, {"testPressureBar", "bar"}
    }}
}

local function systemModel(section)
    if section == "thermal" then return ADS_Thermal end
    if section == "electrical" then return ADS_Electrical end
    if section == "hydraulics" then return ADS_Hydraulic end
end

local function eachSetting(vehicle, visit)
    if vehicle.spec_AdvancedDamageSystem == nil then return end
    for _, system in ipairs(SYSTEMS) do
        local model = systemModel(system.section)
        if model and model.LAB_LIMITS then
            for _, field in ipairs(system.fields) do
                visit(model, system.section, field[1], field[2])
            end
        end
    end
end

local function resetOverrides(vehicle, spec)
    if spec.testLabFrozenTemperatures then
        ADS_Thermal.flushParked(vehicle)
        spec.testLabFrozenTemperatures = nil
        ADS_Thermal.raiseDirty(vehicle)
    end
    if spec.electricalLabOverrides then ADS_Electrical.clearLabOverrides(vehicle) end
    local ok = true
    eachSetting(vehicle, function(model, _, id)
        if model.getLabOverride(vehicle, id) ~= nil and not model.setLabOverride(vehicle, id, nil) then ok = false end
    end)
    return ok
end

local function settingEditor(vehicle, id, raw)
    local setter
    eachSetting(vehicle, function(model, _, key, unit)
        if key ~= id then return end
        local limits = model.LAB_LIMITS[id]
        local value = tonumber(raw)
        if raw ~= "" and (not finite(value) or value < limits[1] or value > limits[2]
            or (type(unit) == "table" and value % 1 ~= 0)) then return end
        if model.getLabReading(vehicle, id) == nil and (raw ~= "" or model.getLabOverride(vehicle, id) == nil) then return end
        setter = function() return model.setLabOverride(vehicle, id, value) end
    end)
    return setter
end

-- Only the open system is sampled. Remote admins receive the same numeric
-- snapshot as the host without adding debug data to the fleet update stream.
function M.telemetry(vehicle, section, id)
    local spec = vehicle.spec_AdvancedDamageSystem
    local model = systemModel(section)
    if not spec or not model or not model.LAB_LIMITS then return nil end
    local data
    if section == "thermal" then
        data = {}
        for _, field in ipairs(THERMAL_FIELDS) do data[field[1]] = spec[field[1]] end
        for key in pairs(model.LAB_LIMITS) do data[key] = model.getLabReading(vehicle, key) end
        local node = (id == "rawTransmissionTemperature" or id == "transmissionCooler") and "transmissionTemp"
            or (id == "rawHydraulicOilTemperature" or id == "hydraulicCooler") and "hydraulicOilTemp" or "engineTemp"
        local debug = spec.debugData and spec.debugData[node]
        if debug then data.heat, data.cooling = debug.totalHeat, debug.totalCooling end
    else
        data = model.getLabTelemetry(vehicle)
        if section == "hydraulics" then data.circuit = model.getLabReading(vehicle, "sharedTransmissionCircuit") end
    end
    if model.LAB_LIMITS[id] then data.current = model.getLabReading(vehicle, id) end
    return data
end

local function historyPatterns()
    local patterns = {"random"}
    for _, pattern in ipairs(ADS_Config.VEHICLE_INITIALIZATION.PATTERNS) do patterns[#patterns + 1] = pattern.id end
    return patterns
end

local function readConsumableChanges(id, rawValue, extra)
    local changes = {}
    if extra ~= nil and extra ~= "" then
        if rawValue ~= nil and rawValue ~= "" then return nil end
        for assignment in extra:gmatch("%S+") do
            local field, value = assignment:match("^([%a][%w]*)=([^=]+)$")
            if field == nil or changes[field] ~= nil then return nil end
            changes[field] = value
        end
        if next(changes) ~= nil then return id, changes end
        return nil
    end

    -- Older callers sent one field as item.field, or a standalone gauge ID.
    if type(rawValue) ~= "string" and type(rawValue) ~= "number" then return nil end
    local item, field = id:match("^([%a][%w]*)%.([%a][%w]*)$")
    if id == "batterySoc" then
        item, field = "battery", "batterySoc"
    elseif BLOW_OUT_NAMES[id] ~= nil then
        item, field = id, "clogging"
    end
    if field == nil or field == "tier" then return nil end
    changes[field] = rawValue
    return item, changes
end

local function getTierOptions(isGrease)
    return isGrease and ADS_Consumables.GREASE_TYPES or ADS_Consumables.OIL_TIERS
end

local function selectConsumableEditor(vehicle, id, changes)
    local state, _, fields, tier, isGrease = getConsumableEditor(vehicle, id)
    if state == nil then return nil, "Consumable is unavailable" end
    local values = {}
    for field, rawValue in pairs(changes) do
        if field == "tier" and tier ~= nil then
            local requestedTier = rawValue:upper()
            for _, allowedTier in ipairs(getTierOptions(isGrease)) do
                if requestedTier == allowedTier then values.tier = allowedTier end
            end
        else
            local value = tonumber(rawValue)
            if finite(value) then
                for _, definition in ipairs(fields) do
                    if field == definition.id and value >= definition.min and value <= definition.max then
                        values[field] = value
                    end
                end
            end
        end
        if values[field] == nil then return nil, "Invalid value or unsupported consumable field: " .. field end
    end
    if id == "airFilter" and values.clogging ~= nil and values.permanentClogging ~= nil
        and values.permanentClogging > values.clogging then
        return nil, "Permanent clogging cannot exceed total clogging"
    end
    return state, values
end

-- ==========================================================
--                  CONSUMABLE EFFECT PREVIEW
-- ==========================================================

-- Oil drafts project pressure independently of film quality and overfill.
-- Only the runtime states driven directly by this item are projected. Their
-- progress callbacks read these scalar inputs, while applicability and effect
-- resolution still use the real machine. No simulation tick or handler runs.
local OIL_READINGS = {
    motorOil = {"engineLubricationLevel", "LOW_ENGINE_LUBRICATION", "engineLoad", "coldEngine"},
    transmissionHydraulicOil = {"transmissionHydraulicLubricationLevel", "LOW_HYDRAULIC_LUBRICATION", "pullOverload", "coldTransmission"},
    hydraulicOil = {"hydraulicLubricationLevel", "LOW_SEPARATE_HYDRAULIC_LUBRICATION", "heavyLift", "coldHydraulicOil"}
}

local function addTick(ticks, field, value)
    local list = ticks[field] or {}
    list[#list + 1] = value
    ticks[field] = list
end

local function stateThresholds(vehicle, id, callback)
    local definition = ADS_VehiclePerformance.ConditionRegistry[id]
    local seen = {}
    for _, effect in ipairs(definition.effects) do
        local threshold = math.max(effect.startProgress or 0, effect.activationProgress or 0)
        if not seen[threshold] and ADS_VehiclePerformance.isEntryApplicable(vehicle, effect) then
            callback(threshold)
            seen[threshold] = true
        end
    end
end

-- Cache the other lubrication sources and the static marks for this selection.
-- Invert the live oil curve on its low side with the other input healthy.
-- The two inputs compete, so either can independently limit the final reading.
function M.consumablePreviewContext(vehicle, id)
    local ctx = {modifier = 0, ticks = {}}
    local impl = vehicle.spec_AdvancedDamageSystemImplement
    local header = impl and impl.implementCapabilities and impl.implementCapabilities.header
    if header ~= nil and (id == "gearOil" or id == "hydraulicOil" or id == "hydraulicOilFilter") then
        -- Autonomous oils have no motorized runtime states, pressure or overfill effects.
        ctx.header = header
        local threshold = ADS_Config.HEADER_SERVICE.OIL_DEFICIT_THRESHOLD
        if id == "gearOil" then
            local level, quality = ADS_Consumables.getOilInputsForLubrication(id, threshold)
            addTick(ctx.ticks, "level", level)
            addTick(ctx.ticks, "quality", quality)
        elseif id == "hydraulicOil" then
            addTick(ctx.ticks, "quality", threshold)
        end
        return ctx
    end
    local oil = OIL_READINGS[id]
    local runtime = ADS_Config.RUNTIME_STATES
    local hydraulicKey, filterKey, hasPump
    if id == "hydraulicOil" or id == "transmissionHydraulicOil"
        or id == "hydraulicOilFilter" or id == "transmissionHydraulicOilFilter" then
        hydraulicKey, filterKey = ADS_Consumables.getHydraulicOilKey(vehicle)
        hasPump = ADS_Hydraulic ~= nil and ADS_Hydraulic.hasWorkHydraulics(vehicle)
    end
    if oil ~= nil then
        if id == "motorOil" then
            ctx.delivery, ctx.modifier = ADS_Consumables.getEngineOilModifiers(vehicle, true)
            ctx.overfill = "MOTOR_OIL_OVERFILL"
        elseif id == "transmissionHydraulicOil" then
            local shared = hydraulicKey == id
            ctx.overfill = shared and "SHARED_OIL_OVERFILL" or "TRANSMISSION_OIL_OVERFILL"
            ctx.shared = shared and hasPump
        end
        ctx.start = (ctx.overfill and runtime[ctx.overfill] or ADS_Config.CONSUMABLES.HVLP_OIL_OVERFILL).START_LEVEL
        addTick(ctx.ticks, "level", ctx.start)
        local threshold = runtime[oil[2]].LUBRICATION_THRESHOLD
        if id == "motorOil" then
            -- Invert the actual pickup curve once per editor selection.
            -- A weak pump can make some marks unreachable at this RPM.
            local c = ADS_Config.CONSUMABLES
            local p = c.MOTOR_OIL_PRESSURE
            addTick(ctx.ticks, "level", c.MOTOR_OIL_LOW_LEVEL_THRESHOLD)
            addTick(ctx.ticks, "quality", c.MOTOR_OIL_BAD_QUALITY_THRESHOLD)
            for _, limit in ipairs({1, p.KNOCK_RATIO, p.CRITICAL_RATIO}) do
                local level = ADS_Consumables.getOilInputsForLubrication(id,
                    c.MOTOR_OIL_BAD_LUBRICATION_THRESHOLD * limit, vehicle, ctx.delivery)
                if level ~= nil then addTick(ctx.ticks, "level", level) end
            end
            return ctx
        end
        stateThresholds(vehicle, oil[2], function(progress)
            local target = threshold * (1 - progress) - ctx.modifier
            if target <= 1 then
                local level, quality = ADS_Consumables.getOilInputsForLubrication(id, target)
                addTick(ctx.ticks, "level", level)
                addTick(ctx.ticks, "quality", quality)
            end
        end)
    elseif id == "airFilter" or id == "airIntakeClogging" or id == "fuelFilter" then
        local air = id ~= "fuelFilter"
        ctx.restriction = air and "INSUFFICIENT_AIR_SUPPLY" or "INSUFFICIENT_FUEL_SUPPLY"
        local start = air and 1 - ADS_Config.FACTORS.AIR_RESTRICTION.AIR_SUPPLY_THRESHOLD
            or ADS_Config.FACTORS.FUEL_FILTER_RESTRICTION.CLOGGING_THRESHOLD
        stateThresholds(vehicle, ctx.restriction, function(progress)
            addTick(ctx.ticks, "clogging", start + (1 - start) * progress)
        end)
        if id == "airFilter" then ctx.ticks.permanentClogging = ctx.ticks.clogging end
    end
    if hasPump and ADS_Config.HYDRAULICS.SIMULATION.ENABLED then
        local C = ADS_Config.HYDRAULICS.SIMULATION.OIL
        if id == hydraulicKey then
            ctx.pumpOil = true
            for _, level in ipairs({C.AERATION.START_LEVEL, C.AERATION.EMPTY_LEVEL, C.AERATION.DRY_LEVEL}) do
                addTick(ctx.ticks, "level", level)
            end
            addTick(ctx.ticks, "quality", C.QUALITY.START_QUALITY)
        elseif id == filterKey then
            ctx.pumpFilter = true
            addTick(ctx.ticks, "clogging", C.FILTER.START_CLOGGING)
        end
    end
    return ctx
end

-- The current column follows actual smoothed progress. The draft shows
-- the target after settling, without running timers or effect handlers.
local function previewProgress(vehicle, id, spec, states, current)
    local active = vehicle.spec_AdvancedDamageSystem.activeBreakdowns
    if current then
        local entry = active and active[id]
        if entry then states[id] = entry.breakdownProgress or ADS_VehiclePerformance.DEFAULTS.BREAKDOWN_PROGRESS end
        return
    end
    local rule = ADS_VehiclePerformance.ConditionRegistry[id].state
    local input = id == "DEAD_BATTERY" and vehicle or {spec_AdvancedDamageSystem = spec}
    local progress = rule.calculateProgress(input, nil, spec.batterySoc)
    local cfg = ADS_Config.RUNTIME_STATES
    local enabled = progress >= cfg.ACTIVATION_THRESHOLD
    if rule.checkActivate ~= nil then enabled = rule.checkActivate(input) end
    if active ~= nil and active[id] ~= nil then enabled = progress > cfg.DEACTIVATION_THRESHOLD end
    if enabled then states[id] = progress end
end

local function previewOil(vehicle, id, state, ctx, result, current)
    local perf = ADS_VehiclePerformance
    local oil, states = OIL_READINGS[id], {}
    local modifier = ctx.modifier
    if ctx.overfill ~= nil then
        previewProgress(vehicle, ctx.overfill, {consumables = {[id] = state}}, states, current)
        if id == "motorOil" and states[ctx.overfill] ~= nil then
            local loss = perf.previewConditionEffects(vehicle, states).ENGINE_LUBRICATION_LEVEL_MODIFIER
            modifier = modifier + (loss and loss.value or 0)
        end
    end
    local ratio
    if id == "motorOil" then
        ratio = ADS_Consumables.previewEngineOilPressure(vehicle, state.level, ctx.delivery)
        if current then
            previewProgress(vehicle, "LOW_ENGINE_OIL_PRESSURE", nil, states, true)
        elseif ratio < 1 then
            states.LOW_ENGINE_OIL_PRESSURE = 1 - ratio
        end
    end
    result.label = ctx.shared and "sharedLubrication" or oil[1]
    result.reading = current and vehicle.spec_AdvancedDamageSystem[oil[1]]
        or ADS_Consumables.calculateOilLubrication(vehicle, id, state, modifier, ratio)
    previewProgress(vehicle, oil[2], {[oil[1]] = result.reading}, states, current)
    result.effects = perf.previewConditionEffects(vehicle, states)
    local scales, aging, worn, fresh = ADS_Consumables.getOilStressProfile(vehicle, id, state)
    if worn ~= nil then result.ticks.quality = {worn, fresh} end
    result.factors.oilLoad = ADS_Consumables.getOilFactorScale(scales, aging, oil[3])
    result.factors.oilCold = ADS_Consumables.getOilFactorScale(scales, aging, oil[4])
    if ctx.pumpOil then
        local overfill = ADS_Consumables.getOverfillProgress(state, id, ctx.start)
        local fill = ADS_Hydraulic.getOilSupplyFill(state.level, 0, 1, 1, overfill)
        result.impacts.pumpFillLoss = 1 - fill
        result.impacts.pumpLeakage = ADS_Hydraulic.getOilLeakageFactor(state.quality) - 1
    end
end

local LAB_LUBRICATION_FACTORS = {
    workUnitLubrication = {"WORK_UNIT_LUBRICATION_DEFICIT", "LEVEL_THRESHOLD", "FULL_EFFECT_LEVEL"},
    harvestDriveLubrication = {"WORK_UNIT_LUBRICATION_DEFICIT", "LEVEL_THRESHOLD", "FULL_EFFECT_LEVEL"},
    harvestProcessingLubrication = {"WORK_UNIT_LUBRICATION_DEFICIT", "LEVEL_THRESHOLD", "FULL_EFFECT_LEVEL"},
    harvestUnloadingLubrication = {"WORK_UNIT_LUBRICATION_DEFICIT", "LEVEL_THRESHOLD", "FULL_EFFECT_LEVEL"},
    chassisLubrication = {"STEERING_AXLE_GREASE_DEFICIT", "LUBRICATION_THRESHOLD", "FULL_EFFECT_LUBRICATION_LEVEL"},
    loaderLubrication = {"LOADER_LUBRICATION_DEFICIT", "LEVEL_THRESHOLD", "FULL_EFFECT_LEVEL"},
    hitchLubrication = {"HITCH_GREASE_DEFICIT", "LUBRICATION_THRESHOLD", "FULL_EFFECT_LUBRICATION_LEVEL"},
    ptoLubrication = {"PTO_GREASE_DEFICIT", "LUBRICATION_THRESHOLD", "FULL_EFFECT_LUBRICATION_LEVEL"},
    implementJointLubrication = {"IMPLEMENT_JOINT_GREASE_DEFICIT", "LUBRICATION_THRESHOLD", "FULL_EFFECT_LUBRICATION_LEVEL"},
    implementBearingLubrication = {"IMPLEMENT_BEARING_GREASE_DEFICIT", "LUBRICATION_THRESHOLD", "FULL_EFFECT_LUBRICATION_LEVEL"},
    implementChainLubrication = {"IMPLEMENT_CHAIN_GREASE_DEFICIT", "LUBRICATION_THRESHOLD", "FULL_EFFECT_LUBRICATION_LEVEL"},
    implementFasteners = {"IMPLEMENT_LOOSE_FASTENERS", "TIGHTNESS_THRESHOLD", "FULL_EFFECT_LEVEL"}
}

local function wearImpacts(vehicle, id, state, result, current)
    local impacts, ticks, factors = result.impacts, result.ticks, result.factors
    if id == "battery" then
        local config = ADS_Config.CONSUMABLES
        local tier = config.BATTERY_TIERS[state.tier or config.BATTERY_DEFAULT_TIER] or {}
        local health = math.clamp(state.health, 0.0001, 1)
        if state.batterySoc ~= nil then
            local ageing, _, threshold = ADS_Consumables.calculateBatteryDeepDischargeMultiplier(
                state.batterySoc, config, tier.DEEP_DISCHARGE_FACTOR)
            impacts.batteryAgeingIncrease = ageing - 1
            local states = {}
            previewProgress(vehicle, "DEAD_BATTERY", state, states, current)
            result.effects = ADS_VehiclePerformance.previewConditionEffects(vehicle, states)
            ticks.batterySoc = {threshold, ADS_VehiclePerformance.ConditionRegistry.DEAD_BATTERY.state.chargeThreshold}
        end
        factors.batteryCapacity = ADS_Electrical.getBatteryCapacityFactor(health) * (tier.CAPACITY_MULTIPLIER or 1)
        factors.batteryResistance = ADS_Electrical.getBatteryResistanceFactor(health) * (tier.INTERNAL_RESISTANCE_MULTIPLIER or 1)
        return
    end

    if id == "engineDeposits" then
        impacts.oilContaminationIncrease = ADS_Consumables.getDepositContaminationIncrease(state.level)
        return
    end

    local factor = LAB_LUBRICATION_FACTORS[id]
    if factor == nil then return end
    local isChain = id == "implementChainLubrication"
    if not isChain and ADS_Consumables.LUBRICATION_KEYS[id] then
        local live = getSpec(vehicle).consumables[id]
        -- A level-only edit keeps the blend. Selecting another type replaces it.
        local grease = live and state.tier == ADS_Consumables.getGreaseTier(vehicle, id) and live or state
        factors.greaseLoad, factors.greaseSpeed, factors.greaseWater = ADS_Consumables.getGreaseTypeFactors(grease)
    end
    if id == "implementJointLubrication" then
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        local capabilities = spec ~= nil and spec.implementCapabilities or nil
        if capabilities ~= nil and capabilities.isTractorFrontLoader == true then
            factor = LAB_LUBRICATION_FACTORS.loaderLubrication
        end
    end
    local config = ADS_Config.FACTORS[factor[1]]
    if isChain and not config.ENABLED then return end

    local threshold = tonumber(config[factor[2]]) or 0.5
    local fullEffect = tonumber(config[factor[3]]) or 0
    local key = id == "implementFasteners" and "looseFastenersFactor" or "greaseWearFactor"
    impacts[key] = ADS_Factors.getDeficitIntensity(state.level, threshold, fullEffect, isChain)
    ticks.level = {threshold, fullEffect}
end

function M.previewConsumable(vehicle, id, state, ctx, current)
    local result = {effects = {}, impacts = {}, ticks = {}, factors = {}}
    local spec = vehicle.spec_AdvancedDamageSystem
    if ctx.header ~= nil and (id == "gearOil" or id == "hydraulicOil") then
        result.label = id == "gearOil" and "gearOilLubrication" or "headerOilQuality"
        result.reading = id == "gearOil" and ADS_Consumables.calculateOilLubrication(vehicle, id, state) or state.quality
        result.impacts.headerOilDeficit = ADS_Factors.getDeficitIntensity(result.reading,
            ADS_Config.HEADER_SERVICE.OIL_DEFICIT_THRESHOLD, 0, false)
        if state.tier ~= nil then
            if id == "gearOil" then
                result.factors.ageingRate = ADS_Config.HEADER_SERVICE.GEAR_OIL_QUALITY_MULTIPLIERS[state.tier]
            else
                local cfg = ADS_Config.CONSUMABLES
                local tiers = ctx.header.hydraulicOilType == "utto" and cfg.HYDRAULIC_OIL_TIERS or cfg.HVLP_OIL_TIERS
                result.factors.ageingRate = (tiers[state.tier] or tiers.ORIGINAL).QUALITY_DEGRADATION_MULTIPLIER
            end
        end
        return result
    elseif OIL_READINGS[id] ~= nil then
        previewOil(vehicle, id, state, ctx, result, current)
    elseif ctx.restriction ~= nil then
        local input, states = {}, {}
        if id == "fuelFilter" then
            input.consumables = {fuelFilter = state}
        else
            local filter = id == "airFilter" and state or (spec.consumables and spec.consumables.airFilter)
            local intake = id == "airIntakeClogging" and state.clogging or spec.airIntakeClogging
            input.engineAirSupplyLevel = ADS_Consumables.calculateAirSupply(filter, intake)
            result.label = "airSupply"
            result.reading = current and spec.engineAirSupplyLevel or input.engineAirSupplyLevel
        end
        previewProgress(vehicle, ctx.restriction, input, states, current)
        result.effects = ADS_VehiclePerformance.previewConditionEffects(vehicle, states)
    elseif id == "oilFilter" or id == "transmissionHydraulicOilFilter" or id == "hydraulicOilFilter" then
        local capture, start, full = ADS_Consumables.getOilFilterCapture(id, state)
        result.label, result.reading = "capture", capture
        result.ticks.clogging = {start, full}
        result.impacts.bypass = 1 - capture
        if ctx.pumpFilter then
            -- Isolate filter restriction at rated speed and reference viscosity.
            local _, fill = ADS_Hydraulic.getOilSupplyFill(1, state.clogging, 1, 1)
            result.impacts.filterFillLoss = 1 - fill
        end
    elseif id == "coolant" then
        local cfg = ADS_Config.THERMAL
        result.label, result.reading = "cooling", ADS_Thermal.getCoolantCoolingMultiplier(state)
        result.impacts.coolingLoss = math.max(0, 1 - result.reading)
        result.ticks.level = {cfg.COOLANT_LOW_LEVEL_THRESHOLD}
        if ADS_Config.CONSUMABLES.COOLANT_OVERFILL ~= nil then
            addTick(result.ticks, "level", 1)
            result.impacts.coolantExcess = math.max(0, state.level - 1)
        end
        result.ticks.quality = {cfg.COOLANT_BAD_QUALITY_THRESHOLD}
    elseif id == "radiatorClogging" then
        result.impacts.radiatorLoss = 1 - ADS_Thermal.getRadiatorCoolingMultiplier(state.clogging)
        result.ticks.clogging = {ADS_Config.THERMAL.DIRT_KNEE_THRESHOLD}
    else
        wearImpacts(vehicle, id, state, result, current)
    end
    if state.tier and not ADS_Consumables.LUBRICATION_KEYS[id] then
        local rate = state.clogging ~= nil and "cloggingRate" or "ageingRate"
        result.factors[rate] = ADS_Consumables.getTierWearRate(id, state.tier)
    end
    return result
end


-- ==========================================================
--                        SNAPSHOTS
-- ==========================================================

local function copyFields(state, fields)
    local copy = {}
    for _, field in ipairs(fields) do copy[field] = state[field] end
    return copy
end

local function restoreFields(target, stored, fields)
    for _, field in ipairs(fields) do target[field] = stored[field] end
end

-- ==========================================================
--                  PHYSICAL DIESEL START BENCH
-- ==========================================================

do
-- Keep original references, including missing fields. Only the test vehicle
-- pays for working copies, once on entry. The normal wear, charge, fuel and
-- thermal solvers then run on them, including between successive attempts.
local working = {
    "components", "consumables", "activeBreakdowns", "runtimeStateTimers",
    "factorRuntime", "operationWarnings", "fuelState", "loadComponentsA", "electricalConsumers",
    "testLabFrozenTemperatures", "testLabThermalOverrides"
}
local readings = {
    "rawEngineTemperature", "engineTemperature", "rawTransmissionTemperature", "transmissionTemperature",
    "rawHydraulicOilTemperature", "hydraulicOilTemperature", "thermostatState", "oilCoolerFlow",
    "hydraulicOilCoolerFlow", "radiatorClogging", "airIntakeClogging",
    "batterySoc", "batteryTempC", "batteryChargeAh", "electricalLabOverrides",
    "rawBatteryTerminalVoltageV", "batteryTerminalVoltageV", "batteryOpenCircuitVoltageV",
    "rawSystemVoltageV", "systemVoltageV", "crankSourceOcvV", "crankSourceRintOhm",
    "iLoads", "iAltRaw", "iAltAvail", "busUnservedA", "busServedRatio", "extraCurrentPeak",
    "componentSimulationTime", "componentSystemResources", "conditionLevel", "factorFrame",
    "starterAttemptNextAllowedTimeMs", "starterDebugLast", "glowPlugCycle", "dieselPrime",
    "coldCrankProgress", "dieselRunningHeat", "crankSmokeProgress", "pendingCrankMs"
}

function M.resetStartSim(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local sim = spec and spec.startSim
    if not sim then return false end
    local performance = ADS_VehiclePerformance
    ADS_Electrical.flushElectricalInterval(vehicle)
    ADS_GlowPlugs.reset(vehicle)
    performance.cancelStarterCranking(vehicle, "ENGINE_HARD_START_MODIFIER", true)
    performance.resetStarterAttempt(vehicle)
    if vehicle:getMotorState() ~= MotorState.STARTING then spec.isCranking = false end
    spec.dieselIdleBlendMs = nil
    if spec.dieselAfterStart then ADS_DieselStart.endAfterStart(vehicle) end
    if spec.dieselMiss then ADS_DieselStart.clearMiss(vehicle) end
    restoreFields(spec, sim.original, working)
    restoreFields(spec, sim.readings, readings)
    spec.startSim = nil
    ADS_Thermal.resetParkedClock(vehicle)
    performance.invalidateResolvedEffects(vehicle)
    performance.reconcileEffectLifecycle(vehicle)
    ADS_Electrical.syncEquipmentPower(vehicle)
    ADS_Components.raiseDirty(vehicle)
    if vehicle.spec_motorized and vehicle.spec_motorized.motorTemperature then
        ADS_Thermal.syncVanillaMotorTemperature(vehicle)
    end
    return true
end

function M.beginStartSim(vehicle, scenario)
    local spec = vehicle.spec_AdvancedDamageSystem
    local performance = ADS_VehiclePerformance
    local mission = g_currentMission
    if not spec or not vehicle.isServer or not mission or not mission.missionDynamicInfo
        or mission.missionDynamicInfo.isMultiplayer ~= false or ADS_Utils.isHeadlessServer() then
        return false, "Use the start bench in single player."
    end
    if not g_localPlayer or not g_localPlayer.getCurrentVehicle or g_localPlayer:getCurrentVehicle() ~= vehicle then
        return false, "Enter the test vehicle first."
    end
    if vehicle:getIsADSExcluded() or not ADS_VehicleProfile.getDieselInjectionType(vehicle) then
        return false, "Select a diesel with ADS enabled."
    end
    local rt = performance.getEffectRuntime(vehicle, "ENGINE_HARD_START_MODIFIER")
    if vehicle:getIsMotorStarted() or vehicle:getMotorState() == MotorState.STARTING
        or (rt and (rt.status == "CRANKING" or rt.status == "PASSED"))
        or spec.isCranking or spec.startButtonHeld or spec.physicalStarterReleased or spec.glowPlugActive
        or vehicle:isUnderService() or performance.isAutomatedDriver(vehicle) then
        return false, "Stop the engine, finish preheating and release the starter before changing conditions."
    end
    if spec.externalPowerConnection or spec.roomProbe or spec.engineBlockHeater then
        return false, "Disconnect external power, block heater or room probe first."
    end
    if not ADS_Consumables.isConsumableInstalled(vehicle, "battery") then return false, "No battery installed." end
    if spec.batteryTerminalsDisconnected then return false, "Reconnect the battery terminals first." end
    -- Reject the whole request before replacing the previous scenario.
    for id in pairs(scenario.faults) do
        local def = performance.ConditionRegistry[id]
        if not def or not performance.isEntryApplicable(vehicle, def)
            or (def.componentId and not ADS_Components.isComponentInstalled(vehicle, def.componentId)) then
            return false, "Not fitted or unavailable on this vehicle: " .. id
        end
    end

    M.resetStartSim(vehicle)
    if spec.starterTest or spec.starterPreview then performance.setStarterTest(vehicle, nil) end
    flush(vehicle)
    ADS_Thermal.flushParked(vehicle)
    ADS_Electrical.flushElectricalInterval(vehicle)
    local sim = {scenario = scenario, original = copyFields(spec, working), readings = copyFields(spec, readings)}
    spec.startSim = sim
    for _, key in ipairs(working) do spec[key] = ADS_Utils.deepCopy(spec[key]) end
    -- A new setup represents a parked machine. Only a new command clears
    -- residual charge heat, priming and exhaust history, never a key release.
    spec.coldCrankProgress, spec.dieselRunningHeat = nil, nil
    spec.dieselPrime, spec.glowPlugCycle = nil, nil
    spec.crankSmokeProgress, spec.pendingCrankMs, spec.starterDebugLast = nil, nil, nil
    spec.starterAttemptNextAllowedTimeMs = 0
    performance.resetStarterAttempt(vehicle)
    if spec.testLabFrozenTemperatures then spec.testLabFrozenTemperatures.rawEngineTemperature = nil end
    spec.electricalLabOverrides = nil
    if scenario.ambient then
        spec.testLabThermalOverrides = spec.testLabThermalOverrides or {}
        spec.testLabThermalOverrides.ambient = scenario.ambient
    end
    if scenario.engine then spec.rawEngineTemperature, spec.engineTemperature = scenario.engine, scenario.engine end
    if scenario.battery then spec.batteryTempC = scenario.battery end
    if scenario.soc then spec.batterySoc = scenario.soc / 100 end
    ADS_Thermal.resetParkedClock(vehicle)
    -- These are pre-existing faults of the test copy. Do not record a
    -- maintenance incident, sound a failure or roll a random breakdown.
    for id, severity in pairs(scenario.faults) do
        spec.activeBreakdowns[id] = severity > 0 and {
            componentId = performance.ConditionRegistry[id].componentId,
            breakdownProgress = severity / 100, isVisible = true, isSelectedForRepair = false
        } or nil
    end
    performance.invalidateResolvedEffects(vehicle)
    ADS_Electrical.refreshStartLabSupply(vehicle)
    performance.syncRuntimeStates(vehicle, 0)
    performance.reconcileEffectLifecycle(vehicle)
    return true
end
end

local function sameGreaseShares(shares, expected)
    if shares == nil or expected == nil then return shares == expected end
    for _, tier in ipairs(ADS_Consumables.GREASE_TYPES) do
        if math.abs((shares[tier] or 0) - (expected[tier] or 0)) > 0.000001 then return false end
    end
    return true
end

local function matchesSnapshotConsumable(current, saved)
    if saved == nil then return current == nil end
    return current ~= nil and current == saved.part and current.tier == saved.expectedTier
        and current.lastReplacementOperatingHours == saved.replaced and current.lastReplacementDate == saved.replacedDate
        and current.manualReplacementPending == saved.manualReplacementPending
        and sameGreaseShares(current.greaseShares, saved.expectedShares)
end

local function applyConsumableChanges(vehicle, spec, id, state, values)
    local saved = spec.testLabSnapshot ~= nil and spec.testLabSnapshot.consumables[id] or nil
    local canRestoreTier = values.tier ~= nil and saved ~= nil and matchesSnapshotConsumable(state, saved)
    for field, value in pairs(values) do
        if field == "batterySoc" then
            spec.batterySoc = value
        elseif state == spec then
            spec[id] = value
        else
            state[field] = value
        end
    end
    if values.tier ~= nil and ADS_Consumables.LUBRICATION_KEYS[id] then
        -- An explicit type edit replaces the entire simulated grease mixture.
        state.greaseShares = {}
        for _, tier in ipairs(ADS_Consumables.GREASE_TYPES) do
            state.greaseShares[tier] = tier == values.tier and 1 or 0
        end
    end
    refreshConsumables(vehicle, id == "battery")
    if canRestoreTier then
        saved.expectedTier = state.tier
        saved.expectedShares = state.greaseShares ~= nil and copyFields(state.greaseShares, ADS_Consumables.GREASE_TYPES) or nil
    end
    return true
end

local function getFaults(spec)
    local faults = {}
    for id, state in pairs(spec.activeBreakdowns or {}) do
        if type(state) == "table" and state.componentId ~= nil and ADS_VehiclePerformance.isComponentBreakdown(id) then
            faults[id] = copyFields(state, FAULT_SNAPSHOT_FIELDS)
        end
    end
    return faults
end

local function captureSnapshot(vehicle, spec)
    local snapshot = {
        consumables = {},
        components = {},
        faults = getFaults(spec),
        effects = {},
        radiatorClogging = spec.radiatorClogging,
        airIntakeClogging = spec.airIntakeClogging,
        batterySoc = spec.batterySoc,
        serviceInterval = spec.serviceIntervalHours,
        serviceReset = spec.serviceIntervalResetOperatingHours,
        temperatures = {},
        frozenTemperatures = {},
        operatingTime = spec.realOperatingTime,
        displayedOperatingTime = vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or nil,
        maintenanceLog = spec.maintenanceLog,
        maintenanceLogSize = type(spec.maintenanceLog) == "table" and #spec.maintenanceLog or 0
    }
    for _, item in ipairs(CONSUMABLES) do
        local id = item[1]
        local state = getConsumable(vehicle, id)
        if state ~= nil then
            local shares = state.greaseShares ~= nil and copyFields(state.greaseShares, ADS_Consumables.GREASE_TYPES) or nil
            local data = {part = state, tier = state.tier, expectedTier = state.tier,
                shares = shares, expectedShares = shares, replaced = state.lastReplacementOperatingHours,
                replacedDate = state.lastReplacementDate, manualReplacementPending = state.manualReplacementPending}
            for _, field in ipairs(CONSUMABLE_FIELDS) do data[field[1]] = state[field[1]] end
            snapshot.consumables[id] = data
        end
    end
    for id, state in pairs(spec.components or {}) do
        if state.installed ~= false then
            snapshot.components[id] = {
                part = state, partType = state.partType, data = copyFields(state, COMPONENT_SNAPSHOT_FIELDS)
            }
        end
    end
    for id in pairs(spec.tyres ~= nil and spec.tyres.byId or {}) do
        local state = ADS_Components.getComponentState(vehicle, id)
        if state ~= nil then
            snapshot.components[id] = {
                part = state, partType = state.partType, data = copyFields(state, COMPONENT_SNAPSHOT_FIELDS)
            }
        end
    end
    for id, effect in pairs(spec.debugEffects or {}) do
        local parameters = {}
        for key, value in pairs(effect) do parameters[key] = value end
        snapshot.effects[id] = parameters
    end
    for _, fields in ipairs(THERMAL_FIELDS) do
        local raw, smooth = fields[1], fields[2]
        snapshot.temperatures[raw], snapshot.temperatures[smooth] = spec[raw], spec[smooth]
        if spec.testLabFrozenTemperatures and spec.testLabFrozenTemperatures[raw] then
            snapshot.frozenTemperatures[raw] = true
        end
    end
    spec.testLabSnapshot = snapshot
    return true
end

local function restoreSnapshot(vehicle, spec)
    local snapshot = spec.testLabSnapshot
    if snapshot == nil then return false, "No snapshot for this vehicle" end
    local log = spec.maintenanceLog
    if log ~= snapshot.maintenanceLog or (type(log) == "table" and #log ~= snapshot.maintenanceLogSize) then
        return false, "Service records changed after the snapshot"
    end
    for _, item in ipairs(CONSUMABLES) do
        local id = item[1]
        local saved = snapshot.consumables[id]
        local current = getConsumable(vehicle, id)
        if not matchesSnapshotConsumable(current, saved) then
            return false, "A consumable changed after the snapshot"
        end
    end
    for id, saved in pairs(snapshot.components) do
        local current = ADS_Components.getComponentState(vehicle, id)
        if current == nil or current ~= saved.part or current.installed == false or current.partType ~= saved.partType then
            return false, "A component changed after the snapshot"
        end
    end
    for _, saved in pairs(snapshot.consumables) do
        for _, field in ipairs(CONSUMABLE_FIELDS) do saved.part[field[1]] = saved[field[1]] end
        saved.part.tier = saved.tier
        saved.part.greaseShares = saved.shares ~= nil and copyFields(saved.shares, ADS_Consumables.GREASE_TYPES) or nil
        saved.expectedTier, saved.expectedShares = saved.tier, saved.shares
    end
    for _, saved in pairs(snapshot.components) do
        restoreFields(saved.part, saved.data, COMPONENT_SNAPSHOT_FIELDS)
    end
    local currentFaults = getFaults(spec)
    local restoreByComponent = {}
    for id in pairs(currentFaults) do
        if snapshot.faults[id] == nil then ADS_VehiclePerformance.removeBreakdown(vehicle, id) end
    end
    for id, state in pairs(snapshot.faults) do
        restoreByComponent[state.componentId] = restoreByComponent[state.componentId] or {}
        restoreByComponent[state.componentId][id] = copyFields(state, FAULT_SNAPSHOT_FIELDS)
    end
    for componentId, faults in pairs(restoreByComponent) do
        ADS_VehiclePerformance.restoreComponentBreakdowns(vehicle, componentId, faults)
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        spec.radiatorClogging, spec.airIntakeClogging = snapshot.radiatorClogging, snapshot.airIntakeClogging
        spec.batterySoc = snapshot.batterySoc
        ADS_Thermal.resetParkedClock(vehicle)
        for field, temperature in pairs(snapshot.temperatures) do spec[field] = temperature end
        spec.testLabFrozenTemperatures = next(snapshot.frozenTemperatures) and ADS_Utils.deepCopy(snapshot.frozenTemperatures) or nil
        ADS_Thermal.raiseDirty(vehicle)
        if snapshot.displayedOperatingTime ~= nil then
            ADS_VehicleState.setTrackedOperatingTime(vehicle, snapshot.displayedOperatingTime, false)
            spec.realOperatingTime = snapshot.operatingTime
            ADS_VehicleState.raiseDirty(vehicle)
        end
        ADS_Maintenance.applyServiceIntervalState(vehicle, snapshot.serviceInterval, snapshot.serviceReset)
        ADS_Maintenance.raiseDirty(vehicle)
    end
    local removeEffects = {}
    for id in pairs(spec.debugEffects or {}) do
        if snapshot.effects[id] == nil then removeEffects[#removeEffects + 1] = id end
    end
    for _, id in ipairs(removeEffects) do ADS_VehiclePerformance.removeDebugEffect(vehicle, id) end
    for id, parameters in pairs(snapshot.effects) do ADS_VehiclePerformance.setDebugEffect(vehicle, id, parameters) end
    refreshConsumables(vehicle, true)
    refreshComponents(vehicle)
    return true
end

-- ==========================================================
--                        SCENARIOS
-- ==========================================================

local function setConditionFields(vehicle, id, fields)
    local state = getConsumable(vehicle, id)
    if state == nil then return end
    for field, value in pairs(fields) do state[field] = value end
end

local function applyAging(vehicle, spec, neglected)
    local motorized = vehicle.spec_AdvancedDamageSystem ~= nil
    local elapsed
    if motorized then
        elapsed = ADS_Maintenance.getServiceInterval(vehicle) * (neglected and 1.8 or 0.7)
        if ADS_Utils.getOperatingHours(vehicle) < elapsed then
            local ok, reason = setHours(vehicle, elapsed)
            if not ok then return false, reason end
        end
    end
    local changed = motorized
    for _, state in pairs(spec.components or {}) do
        if state.installed ~= false then
            state.resource = math.min(state.resource, neglected and 0.40 or 0.74)
            state.stress = math.max(state.stress, neglected and 0.57 or 0.24)
            changed = true
        end
    end
    if motorized then
        ADS_Maintenance.initializeServiceIntervalFromHistory(vehicle, elapsed)
        setConditionFields(vehicle, "motorOil", {level = neglected and 0.54 or 0.91, quality = neglected and 0.22 or 0.68})
        setConditionFields(vehicle, "airFilter", {clogging = neglected and 0.73 or 0.25, permanentClogging = neglected and 0.35 or 0.12})
        setConditionFields(vehicle, "coolant", {level = neglected and 0.70 or 0.96, quality = neglected and 0.38 or 0.79})
        local oilKey = ADS_Consumables.getHydraulicOilKey(vehicle)
        setConditionFields(vehicle, oilKey, {level = neglected and 0.65 or 0.94, quality = neglected and 0.35 or 0.72})
    end
    if not changed then return false, "No applicable condition fields" end
    for _, item in ipairs(CONSUMABLES) do
        local id = item[1]
        if ADS_Consumables.LUBRICATION_KEYS[id] then
            setConditionFields(vehicle, id, {level = neglected and 0.24 or 0.64})
        end
    end
    refreshConsumables(vehicle, false)
    refreshComponents(vehicle)
    return true
end

local function applyFaults(vehicle, ids)
    local changed, available = 0, 0
    local active = ADS_VehiclePerformance.getActiveBreakdowns(vehicle)
    for _, id in ipairs(ids) do
        if active[id] ~= nil then
            ADS_VehiclePerformance.setBreakdownProgress(vehicle, id, 0.75, true)
            available = available + 1
        elseif ADS_VehiclePerformance.addBreakdown(vehicle, id, {breakdownProgress = 0.75}) then
            changed = changed + 1
            available = available + 1
        end
    end
    if available == 0 then return false, "The vehicle cannot accept these faults" end
    return true, string.format("Scenario faults applied: %d/%d (%d new)", available, #ids, changed)
end

local function writeReport(vehicle, spec)
    local mod = modName ~= nil and g_modManager ~= nil and g_modManager:getModByName(modName) or nil
    local version = mod ~= nil and mod.version or nil
    print(string.format("ADS Test Lab%s / %s / %.2f h / %s", version ~= nil and " v" .. tostring(version) or "",
        vehicle:getFullName(), ADS_Utils.getOperatingHours(vehicle), tostring(spec.currentState)))
    local profile = spec.vehicleProfile
    print(string.format("  Vehicle XML: %s / Catalog: %s", tostring(vehicle.configFileName),
        tostring(profile ~= nil and profile.catalogKey or nil)))
    eachVehicleEditor(vehicle, function(id, _, value)
        if finite(value) then print(string.format("  %s = %.5g", id, value)) end
    end)
    eachConsumableEditor(vehicle, function(id, _, fields, tier)
        for _, field in ipairs(fields) do
            local key = id .. "." .. field.id
            if BLOW_OUT_NAMES[id] ~= nil then key = id end
            if field.id == "batterySoc" then key = field.id end
            print(string.format("  %s = %.5g", key, field.value))
        end
        if tier ~= nil then print(string.format("  %s.tier = %s", id, tier)) end
    end)
    local lines = {}
    for id, state in pairs(spec.components or {}) do
        lines[#lines + 1] = string.format("  %s / installed=%s / resource=%s / stress=%s / defect=%s",
            id, tostring(state.installed ~= false), tostring(state.resource), tostring(state.stress), tostring(state.defect))
    end
    for id, state in pairs(spec.activeBreakdowns or {}) do
        lines[#lines + 1] = string.format("  %s / progress=%s / visible=%s", id,
            tostring(state.breakdownProgress), tostring(state.isVisible))
    end
    for id, parameters in pairs(spec.debugEffects or {}) do
        local values = {}
        for key, value in pairs(parameters) do values[#values + 1] = key .. "=" .. tostring(value) end
        table.sort(values)
        lines[#lines + 1] = "  Debug effect " .. id .. " / " .. table.concat(values, ", ")
    end
    table.sort(lines)
    for _, line in ipairs(lines) do print(line) end
    print("ADS Test Lab / end")
    return true
end

-- ==========================================================
--                      PUBLIC INTERFACE
-- ==========================================================

function M.rows(vehicle, tab)
    local rows = {}
    local spec = getSpec(vehicle)
    if spec == nil then return rows end
    local function add(action, id, title, detail, confirm)
        rows[#rows + 1] = {action = action, id = id, name = localize(title),
            detail = detail ~= nil and localize(detail) or nil, confirm = confirm}
    end
    if tab == "service" then
        if ADS_Maintenance.isUnderService(vehicle) then
            add(tab, "finish", "ads_test_lab_tool_finish", "ads_test_lab_tool_finish_detail", true)
        elseif vehicle.spec_AdvancedDamageSystem ~= nil then
            add(tab, "inspection", "ads_test_lab_tool_inspection", "ads_test_lab_tool_inspection_detail", true)
            add(tab, "resetInterval", "ads_test_lab_tool_reset_interval", "ads_service_interval_hint", true)
        end
    elseif tab == "scenarios" then
        for _, scenario in ipairs(SCENARIOS) do
            if scenario[1] == "aged" or scenario[1] == "neglected" or vehicle.spec_AdvancedDamageSystem ~= nil then
                add("scenario", scenario[1], scenario[2], scenario[3], true)
            end
        end
        add("scenario", "snapshot", "ads_test_lab_tool_snapshot", "ads_test_lab_tool_snapshot_detail", false)
        add("scenario", "restore", "ads_test_lab_tool_restore", "ads_test_lab_tool_restore_detail", true)
        add("scenario", "report", "ads_test_lab_tool_report", "ads_test_lab_tool_report_detail", false)
    elseif tab == "consumables" then
        eachConsumableEditor(vehicle, function(id, title, fields, tier, isGrease)
            for _, field in ipairs(fields) do
                field.name, field.label = localize(field.label), nil
            end
            add(tab, id, title, nil, false)
            local row = rows[#rows]
            row.fields, row.tier, row.isGrease = fields, tier, isGrease
            -- Snapshot the same applied reading as the editor's Now column.
            -- List scrolling must not run a full effect preview.
            local oil = OIL_READINGS[id]
            if oil ~= nil then
                row.lubrication = spec[oil[1]]
                if row.lubrication == nil then
                    local state = spec.consumables[id]
                    row.lubrication = M.previewConsumable(vehicle, id, state, M.consumablePreviewContext(vehicle, id), true).reading
                end
            end
            if tier ~= nil then
                row.tiers = {}
                for index, option in ipairs(getTierOptions(isGrease)) do row.tiers[index] = option end
            end
        end)
    elseif tab == "vehicle" then
        add("reinitialize", "reinitialize", "ads_lab_reinitialize", "ads_lab_reinitializeHint", true)
        rows[1].section, rows[1].options = "general", historyPatterns()
        eachVehicleEditor(vehicle, function(id, title, value, min, max, step, unit, detail)
            if not finite(value) then return end
            add(tab, id, title, detail, false)
            local row = rows[#rows]
            row.value, row.min, row.max, row.step, row.unit = value, min, max, step, unit
            row.section = isTemperature(id) and "thermal" or "general"
            if isTemperature(id) then
                row.frozen = spec.testLabFrozenTemperatures ~= nil and spec.testLabFrozenTemperatures[id] == true
            end
        end)
        eachSetting(vehicle, function(model, section, id, unit)
            local current, manual = model.getLabReading(vehicle, id), model.getLabOverride(vehicle, id)
            if not finite(current) then return end
            add("override", id, "ads_lab_" .. id)
            local row, limits = rows[#rows], model.LAB_LIMITS[id]
            row.section, row.manual, row.value = section, manual ~= nil, manual or current
            row.min, row.max = limits[1], limits[2]
            if type(unit) == "table" then
                row.options = unit
            else
                row.unit, row.step = unit, unit == "%" and 0.01 or 1
            end
        end)
    end
    return rows
end

function M.apply(vehicle, action, id, rawValue, extra)
    local spec = getSpec(vehicle)
    if spec == nil or not vehicle.isServer then return false, "Server vehicle required" end
    if spec.startSim then return false, "Use ads_startSim reset before editing this vehicle." end
    if type(action) ~= "string" or type(id) ~= "string" or #id > 80
        or (extra ~= nil and (type(extra) ~= "string" or #extra > 512))
        or (action ~= "consumables" and extra ~= nil and extra ~= ""
            and not (action == "vehicle" and isTemperature(id)
                and (extra == "freeze" or extra == "hold" or extra == "resume"))) then
        return false, "Invalid action arguments"
    end
    if vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()
        or vehicle.getIsADSImplementExcluded ~= nil and vehicle:getIsADSImplementExcluded() then
        return false, "ADS is disabled for this vehicle"
    end
    if action == "telemetry" then
        local data = M.telemetry(vehicle, id, rawValue)
        if not data then return false end
        local fields = {}
        for key, reading in pairs(data) do
            if finite(reading) then fields[#fields + 1] = key .. "=" .. string.format("%.7g", reading) end
        end
        return true, table.concat(fields, " ")
    end
    local value, item, changes, setter
    if action == "override" then
        setter = settingEditor(vehicle, id, rawValue)
        if not setter then return false, "Invalid override" end
    elseif action == "reinitialize" then
        if id ~= "reinitialize" then return false, "Invalid history request" end
        for _, pattern in ipairs(historyPatterns()) do
            if pattern == rawValue then value = pattern end
        end
        if not value then return false, "Invalid history pattern" end
    elseif action == "consumables" then
        item, changes = readConsumableChanges(id, rawValue, extra)
        if item == nil then return false, "Invalid consumable changes" end
        local state, reason = selectConsumableEditor(vehicle, item, changes)
        if state == nil then return false, reason end
    elseif action == "vehicle" then
        if type(rawValue) ~= "number" and type(rawValue) ~= "string" then return false, "Invalid value" end
        value = tonumber(rawValue)
        if not finite(value) or selectVehicleEditor(vehicle, id, value) == nil then
            return false, "Invalid value or unsupported editor"
        end
    elseif rawValue ~= nil and rawValue ~= "" then
        return false, "This action has no value argument"
    end
    if action == "scenario" and id == "report" then return writeReport(vehicle, spec) end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return false, "Vehicle listed for sale"
    end
    if action == "service" and id == "finish" then
        return ADS_Maintenance.forceFinishService(vehicle)
    end
    if ADS_Maintenance.isVehicleSaleBlocked(vehicle) then return false, "Vehicle has active service or inspection" end
    if action == "reinitialize" then
        flush(vehicle)
        local ok, _, reason = ADS_UsedVehicles.reinitializeVehicle(vehicle, {pattern = value})
        return ok, reason
    elseif action == "resetOverrides" and id == "resetOverrides" and vehicle.spec_AdvancedDamageSystem then
        flush(vehicle)
        return resetOverrides(vehicle, spec)
    elseif action == "override" then
        flush(vehicle)
        return setter()
    elseif action == "consumables" then
        flush(vehicle)
        local state, values = selectConsumableEditor(vehicle, item, changes)
        if state == nil then return false, values end
        return applyConsumableChanges(vehicle, spec, item, state, values)
    elseif action == "vehicle" then
        flush(vehicle)
        local setter = selectVehicleEditor(vehicle, id, value)
        if setter == nil then return false, "Editor no longer available" end
        return setter(value, extra)
    elseif action == "service" and vehicle.spec_AdvancedDamageSystem ~= nil then
        if id == "resetInterval" then return ADS_Maintenance.updateServiceInterval(vehicle, nil, false, true) end
        if id == "inspection" then
            local ads = AdvancedDamageSystem
            ADS_Maintenance.initService(vehicle, ads.STATUS.INSPECTION, ads.WORKSHOP.OWN,
                ads.INSPECTION_TYPES.STANDARD, "NONE", false)
            return spec.currentState == ads.STATUS.INSPECTION
        end
    elseif action == "scenario" then
        if id == "snapshot" then
            flush(vehicle)
            return captureSnapshot(vehicle, spec)
        elseif id == "restore" then
            flush(vehicle)
            return restoreSnapshot(vehicle, spec)
        elseif id == "aged" or id == "neglected" then
            flush(vehicle)
            return applyAging(vehicle, spec, id == "neglected")
        end
        if vehicle.spec_AdvancedDamageSystem ~= nil then
            if id == "alternator" then
                return applyFaults(vehicle, {"ALTERNATOR_FAILURE"})
            elseif id == "cooling" then
                return applyFaults(vehicle, {"RADIATOR_FAILURE", "COOLING_FAN_DRIVE_FAILURE"})
            elseif id == "multiple" then
                return applyFaults(vehicle, {"ALTERNATOR_FAILURE", "RADIATOR_FAILURE", "HIGH_PRESSURE_FUEL_PUMP_FAILURE"})
            end
        end
    end
    return false, "Unknown or unsupported test action"
end
