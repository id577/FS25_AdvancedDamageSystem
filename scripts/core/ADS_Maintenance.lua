ADS_Maintenance = ADS_Maintenance or {}

local M = ADS_Maintenance

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    CURRENT_STATE = AdvancedDamageSystem.STATUS.READY,
    PLANNED_STATE = AdvancedDamageSystem.STATUS.READY,
    WORKSHOP_TYPE = AdvancedDamageSystem.WORKSHOP.DEALER,
    MAINTENANCE_TIMER = 0,
    PROGRESS_STEP_INDEX = 0,
    PROGRESS_TOTAL_TIME = 0,
    PROGRESS_ELAPSED_TIME = 0
}

M.SYNC_EPSILON = {
    TIMER = 1.0,
    PROGRESS = 500.0
}

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function log_dbg(...)
    if ADS_Config ~= nil and ADS_Config.DEBUG then
        local args = { ... }
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_MAINTENANCE] " .. table.concat(args, " "))
    end
end

local function getSafeMissionTimeScale()
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local timeScale = missionInfo ~= nil and missionInfo.timeScale or 1
    if timeScale <= 0 then
        timeScale = 1
    end
    return timeScale
end

local function canRaiseDirtyFlag(vehicle, spec, flag)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and flag ~= nil
end

local function syncFloatChanged(a, b, epsilon)
    local valueA = AdvancedDamageSystem.sanitizeNumber(a, 0)
    local valueB = AdvancedDamageSystem.sanitizeNumber(b, 0)
    return math.abs(valueA - valueB) > (epsilon or 0)
end

local function parseCsv(value)
    if value == nil or value == "" then
        return {}
    end

    local result = {}
    for item in string.gmatch(value, "([^,]+)") do
        table.insert(result, item)
    end
    return result
end

local function parseArguments(argString, ...)
    local args = {}

    local function appendToken(token)
        if token == nil then
            return
        end

        token = tostring(token)
        if token == "" then
            return
        end

        for splitToken in string.gmatch(token, "[^%s]+") do
            table.insert(args, splitToken)
        end
    end

    appendToken(argString)
    for _, extraArg in ipairs({ ... }) do
        appendToken(extraArg)
    end

    return args
end

local function isBreakdownSelectedForPlayerRepair(breakdownId, breakdown, optionOne)
    local breakdownDef = ADS_Breakdowns.BreakdownRegistry[breakdownId]
    if breakdownDef == nil or breakdownDef.isSelectable ~= true then
        return false
    end

    local isSelectedForQuickFix = breakdown.isSelectedForRepair
        and breakdown.isVisible
        and optionOne == AdvancedDamageSystem.REPAIR_TYPES.LOW
        and breakdown.isActive
    local isSelectedForStandardRepair = breakdown.isSelectedForRepair
        and breakdown.isVisible
        and (optionOne == AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
            or optionOne == AdvancedDamageSystem.REPAIR_TYPES.HIGH)
    return isSelectedForStandardRepair or isSelectedForQuickFix
end

local function getIsSelectableBreakdown(breakdownId)
    local breakdownDef = ADS_Breakdowns.BreakdownRegistry[breakdownId]
    return breakdownDef ~= nil and breakdownDef.isSelectable == true
end

local function resetVehicleRepaintWear(vehicle)
    if vehicle == nil or vehicle.spec_wearable == nil then
        return
    end

    local wearableNodes = vehicle.spec_wearable.wearableNodes
    if wearableNodes == nil then
        return
    end

    for _, nodeData in ipairs(wearableNodes) do
        vehicle:setNodeWearAmount(nodeData, 0, true)
    end
end

local function applyPendingSystemStressInterpolation(spec, startMap, targetMap, ratio)
    if spec == nil or spec.systems == nil or startMap == nil or targetMap == nil then
        return
    end

    for systemKey, startStress in pairs(startMap) do
        local systemData = spec.systems[systemKey]
        local targetStress = targetMap[systemKey]
        if systemData ~= nil and targetStress ~= nil then
            local interpolatedStress = startStress + (targetStress - startStress) * ratio
            systemData.stress = math.max(interpolatedStress, 0)
        end
    end
end

local function applyPendingPreventiveStressInterpolation(spec, ratio)
    applyPendingSystemStressInterpolation(
        spec,
        spec.pendingPreventiveSystemStressStart,
        spec.pendingPreventiveSystemStressTarget,
        ratio
    )
end

local function applyPendingOverhaulStressInterpolation(spec, ratio)
    applyPendingSystemStressInterpolation(
        spec,
        spec.pendingOverhaulSystemStressStart,
        spec.pendingOverhaulSystemStressTarget,
        ratio
    )
end

local function markRepairStressReduction(spec, systemKey, optionOne)
    if spec == nil or spec.systems == nil or systemKey == nil or systemKey == "" then
        return
    end

    local systemData = spec.systems[systemKey]
    if systemData == nil then
        return
    end

    local optionOneKey = ADS_Utils.getNameByValue(AdvancedDamageSystem.REPAIR_TYPES, optionOne)
    spec.pendingRepairSystemStressStart = spec.pendingRepairSystemStressStart or {}
    spec.pendingRepairSystemStressTarget = spec.pendingRepairSystemStressTarget or {}
    spec.pendingRepairSystemStressStartRatio = spec.pendingRepairSystemStressStartRatio or {}

    if spec.pendingRepairSystemStressTarget[systemKey] == nil then
        spec.pendingRepairSystemStressStart[systemKey] = math.max(tonumber(systemData.stress) or 0, 0)
        spec.pendingRepairSystemStressTarget[systemKey] = math.max(
            ADS_Config.MAINTENANCE.REPAIR_REMAINING_STRESS_RATIO[optionOneKey]
                * systemData.stress
                * (0.9 + math.random() * 0.2),
            0
        )
        local totalTime = math.max(tonumber(spec.pendingProgressTotalTime) or 0, 0.0001)
        spec.pendingRepairSystemStressStartRatio[systemKey] = math.min(
            math.max((tonumber(spec.pendingProgressElapsedTime) or 0) / totalTime, 0),
            1
        )
    end
end

local function applyPendingRepairStressInterpolation(spec, ratio)
    if spec == nil
        or spec.systems == nil
        or spec.pendingRepairSystemStressStart == nil
        or spec.pendingRepairSystemStressTarget == nil
        or spec.pendingRepairSystemStressStartRatio == nil then
        return
    end

    for systemKey, startStress in pairs(spec.pendingRepairSystemStressStart) do
        local systemData = spec.systems[systemKey]
        local targetStress = spec.pendingRepairSystemStressTarget[systemKey]
        local startRatio = tonumber(spec.pendingRepairSystemStressStartRatio[systemKey]) or 0
        if systemData ~= nil and targetStress ~= nil then
            local localRatio = 1
            if startRatio < 1 then
                localRatio = math.min(math.max((ratio - startRatio) / (1 - startRatio), 0), 1)
            end
            local interpolatedStress = startStress + (targetStress - startStress) * localRatio
            systemData.stress = math.max(interpolatedStress, 0)
        end
    end
end

local function collectPreventiveMaintenanceStressTargets(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or type(spec.systems) ~= "table" then
        return {}, {}
    end

    local config = ADS_Config.MAINTENANCE or {}
    local systemsCount = math.max(math.floor(tonumber(config.MAINTENANCE_PREVENTIVE_SYSTEMS_COUNT) or 0), 0)
    if systemsCount <= 0 then
        return {}, {}
    end

    local targetMultiplier = math.clamp(
        tonumber(config.MAINTENANCE_PREVENTIVE_STRESS_REMOVE_MULTIPLIER) or 0,
        0,
        1
    )
    local candidates = {}

    for systemKey, systemData in pairs(spec.systems) do
        if type(systemData) == "table" and systemData.enabled ~= false then
            local condition = math.clamp(
                tonumber(systemData.condition) or spec.conditionLevel or 1,
                0.001,
                1
            )
            local currentStress = math.max(tonumber(systemData.stress) or 0, 0)
            local targetStress = math.min(currentStress, condition * targetMultiplier)
            local removableStress = currentStress - targetStress
            if removableStress > 0.0001 then
                table.insert(candidates, {
                    systemKey = systemKey,
                    startStress = currentStress,
                    targetStress = targetStress,
                    mtbf = ADS_Utils.getEstimatedMTBF(condition, currentStress),
                    removableStress = removableStress
                })
            end
        end
    end

    table.sort(candidates, function(a, b)
        if a.mtbf ~= b.mtbf then
            return a.mtbf < b.mtbf
        end
        if a.removableStress ~= b.removableStress then
            return a.removableStress > b.removableStress
        end
        return tostring(a.systemKey) < tostring(b.systemKey)
    end)

    local startMap = {}
    local targetMap = {}
    local selectedCount = math.min(systemsCount, #candidates)
    for i = 1, selectedCount do
        local candidate = candidates[i]
        startMap[candidate.systemKey] = candidate.startStress
        targetMap[candidate.systemKey] = candidate.targetStress
    end

    return startMap, targetMap
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

function M.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#state", "Current State")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#plannedState", "Planned State")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#maintenanceTimer", "Maintenance Timer")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#lastInspPwr", "Last Inspected Power")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#lastInspBrk", "Last Inspected Brake")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#lastInspYld", "Last Inspected Yield Reduction")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#serviceOptionOne", "Current Service Option One")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#serviceOptionTwo", "Current Service Option Two")
    schemaSavegame:register(XMLValueType.BOOL, baseKey .. "#serviceOptionThree", "Current Service Option Three")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#workshopType", "Workshop Type")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingSelectedBreakdowns", "Pending Selected Breakdowns")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#pendingServicePrice", "Pending Service Price")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingInspectionQueue", "Pending Inspection Queue")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingRepairQueue", "Pending Repair Queue")
    schemaSavegame:register(XMLValueType.INT, baseKey .. "#pendingProgressStepIndex", "Pending Progress Step Index")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#pendingProgressTotalTime", "Pending Progress Total Time")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#pendingProgressElapsedTime", "Pending Progress Elapsed Time")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#pendingMaintenanceServiceStart", "Pending Maintenance Service Start")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#pendingMaintenanceServiceTarget", "Pending Maintenance Service Target")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingPreventiveSystemStressStart", "Pending preventive per-system stress start values")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingPreventiveSystemStressTarget", "Pending preventive per-system stress target values")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingOverhaulSystemStart", "Pending overhaul per-system start values")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingOverhaulSystemTarget", "Pending overhaul per-system target values")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingOverhaulSystemStressStart", "Pending overhaul per-system stress start values")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingOverhaulSystemStressTarget", "Pending overhaul per-system stress target values")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingRepairSystemStressStart", "Pending repair per-system stress start values")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingRepairSystemStressTarget", "Pending repair per-system stress target values")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#pendingRepairSystemStressStartRatio", "Pending repair per-system stress start ratios")

    local logKey = baseKey .. ".maintenanceLog.entry(?)"
    schemaSavegame:register(XMLValueType.INT, logKey .. "#id", "Entry ID")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#type", "Maintenance Type")
    schemaSavegame:register(XMLValueType.FLOAT, logKey .. "#price", "Price")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#date", "Date")
    schemaSavegame:register(XMLValueType.FLOAT, logKey .. "#hours", "Operating Hours (OLD)")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#aftermarket", "Is Aftermarket Parts (OLD)")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#breakdowns", "Selected Breakdowns List (OLD)")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#info", "Additional Info (OLD)")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#location", "Workshop Location")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#optionOne", "Option One")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#optionTwo", "Option Two")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#optionThree", "Option Three")
    schemaSavegame:register(XMLValueType.STRING, logKey .. "#isVisible", "is Visible in Log")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#isCompleted", "Is Completed")
    schemaSavegame:register(XMLValueType.BOOL, logKey .. "#isLegacyEntry", "Legacy Migrated Entry Flag")

    local conditionKey = logKey .. ".conditionData"
    schemaSavegame:register(XMLValueType.INT, conditionKey .. "#year", "Vehicle Year")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#operatingHours", "Operating Hours")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#age", "Vehicle Age")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#condition", "Condition Level")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#service", "Service Level")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#activeBreakdowns", "Active Breakdowns")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#selectedBreakdowns", "Selected Breakdowns")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#activeEffects", "Active Effects")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#activeIndicators", "Active Indicators")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#reliability", "Reliability")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#maintainability", "Maintainability")
    schemaSavegame:register(XMLValueType.STRING, conditionKey .. "#systems", "Per-system snapshot")
    schemaSavegame:register(XMLValueType.FLOAT, conditionKey .. "#batterySoc", "Battery State Of Charge")
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.resetPendingState(spec)
    spec.pendingSelectedBreakdowns = {}
    spec.pendingServicePrice = nil
    spec.pendingInspectionQueue = {}
    spec.pendingRepairQueue = {}
    spec.pendingProgressStepIndex = M.DEFAULTS.PROGRESS_STEP_INDEX
    spec.pendingProgressTotalTime = M.DEFAULTS.PROGRESS_TOTAL_TIME
    spec.pendingProgressElapsedTime = M.DEFAULTS.PROGRESS_ELAPSED_TIME
    spec.pendingMaintenanceServiceStart = nil
    spec.pendingMaintenanceServiceTarget = nil
    spec.pendingPreventiveSystemStressStart = {}
    spec.pendingPreventiveSystemStressTarget = {}
    spec.pendingOverhaulSystemStart = {}
    spec.pendingOverhaulSystemTarget = {}
    spec.pendingOverhaulSystemStressStart = {}
    spec.pendingOverhaulSystemStressTarget = {}
    spec.pendingRepairSystemStressStart = {}
    spec.pendingRepairSystemStressTarget = {}
    spec.pendingRepairSystemStressStartRatio = {}
end

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.maintenanceLog = {}
    spec.lastLogEntry = nil
    spec.lastInspectedPower = 1
    spec.lastInspectedBrake = 1
    spec.lastInspectedYieldReduction = 1
    M.resetServiceState(vehicle)
end

function M.resetServiceState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.maintenanceTimer = M.DEFAULTS.MAINTENANCE_TIMER
    spec.currentState = M.DEFAULTS.CURRENT_STATE
    spec.plannedState = M.DEFAULTS.PLANNED_STATE
    spec.workshopType = M.DEFAULTS.WORKSHOP_TYPE
    spec.serviceOptionOne = nil
    spec.serviceOptionTwo = nil
    spec.serviceOptionThree = false
    M.resetPendingState(spec)
end

function M.normalizeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.maintenanceLog = spec.maintenanceLog or {}
    spec.maintenanceTimer = AdvancedDamageSystem.sanitizeNumber(
        spec.maintenanceTimer,
        M.DEFAULTS.MAINTENANCE_TIMER,
        0
    )
    spec.currentState = spec.currentState or M.DEFAULTS.CURRENT_STATE
    spec.plannedState = spec.plannedState or M.DEFAULTS.PLANNED_STATE
    spec.workshopType = spec.workshopType or M.DEFAULTS.WORKSHOP_TYPE
    if spec.serviceOptionOne == "" then spec.serviceOptionOne = nil end
    if spec.serviceOptionTwo == "" then spec.serviceOptionTwo = nil end
    if spec.serviceOptionThree == nil then spec.serviceOptionThree = false end
    spec.pendingSelectedBreakdowns = spec.pendingSelectedBreakdowns or {}
    spec.pendingInspectionQueue = spec.pendingInspectionQueue or {}
    spec.pendingRepairQueue = spec.pendingRepairQueue or {}
    spec.pendingProgressStepIndex = math.max(math.floor(tonumber(spec.pendingProgressStepIndex) or 0), 0)
    spec.pendingProgressTotalTime = AdvancedDamageSystem.sanitizeNumber(spec.pendingProgressTotalTime, 0, 0)
    spec.pendingProgressElapsedTime = AdvancedDamageSystem.sanitizeNumber(spec.pendingProgressElapsedTime, 0, 0)
    spec.pendingPreventiveSystemStressStart = spec.pendingPreventiveSystemStressStart or {}
    spec.pendingPreventiveSystemStressTarget = spec.pendingPreventiveSystemStressTarget or {}
    spec.pendingOverhaulSystemStart = spec.pendingOverhaulSystemStart or {}
    spec.pendingOverhaulSystemTarget = spec.pendingOverhaulSystemTarget or {}
    spec.pendingOverhaulSystemStressStart = spec.pendingOverhaulSystemStressStart or {}
    spec.pendingOverhaulSystemStressTarget = spec.pendingOverhaulSystemStressTarget or {}
    spec.pendingRepairSystemStressStart = spec.pendingRepairSystemStressStart or {}
    spec.pendingRepairSystemStressTarget = spec.pendingRepairSystemStressTarget or {}
    spec.pendingRepairSystemStressStartRatio = spec.pendingRepairSystemStressStartRatio or {}
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

-- ----------------------------------------------------------
--                           STATE
-- ----------------------------------------------------------

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    xmlFile:setValue(key .. "#state", spec.currentState or M.DEFAULTS.CURRENT_STATE)
    xmlFile:setValue(key .. "#plannedState", spec.plannedState or M.DEFAULTS.PLANNED_STATE)
    xmlFile:setValue(key .. "#maintenanceTimer", AdvancedDamageSystem.sanitizeNumber(spec.maintenanceTimer, 0, 0))
    xmlFile:setValue(key .. "#lastInspPwr", spec.lastInspectedPower or 1)
    xmlFile:setValue(key .. "#lastInspBrk", spec.lastInspectedBrake or 1)
    xmlFile:setValue(key .. "#lastInspYld", spec.lastInspectedYieldReduction or 1)
    xmlFile:setValue(key .. "#serviceOptionOne", spec.serviceOptionOne or "")
    xmlFile:setValue(key .. "#serviceOptionTwo", spec.serviceOptionTwo or "")
    xmlFile:setValue(key .. "#serviceOptionThree", spec.serviceOptionThree or false)
    xmlFile:setValue(key .. "#workshopType", spec.workshopType or "")
    xmlFile:setValue(key .. "#pendingSelectedBreakdowns", table.concat(spec.pendingSelectedBreakdowns or {}, ","))
    xmlFile:setValue(key .. "#pendingServicePrice", ADS_Utils.encodeOptionalFloat(spec.pendingServicePrice))
    xmlFile:setValue(key .. "#pendingInspectionQueue", table.concat(spec.pendingInspectionQueue or {}, ","))
    xmlFile:setValue(key .. "#pendingRepairQueue", table.concat(spec.pendingRepairQueue or {}, ","))
    xmlFile:setValue(key .. "#pendingProgressStepIndex", spec.pendingProgressStepIndex or 0)
    xmlFile:setValue(key .. "#pendingProgressTotalTime", spec.pendingProgressTotalTime or 0)
    xmlFile:setValue(key .. "#pendingProgressElapsedTime", spec.pendingProgressElapsedTime or 0)
    xmlFile:setValue(key .. "#pendingMaintenanceServiceStart", ADS_Utils.encodeOptionalFloat(spec.pendingMaintenanceServiceStart))
    xmlFile:setValue(key .. "#pendingMaintenanceServiceTarget", ADS_Utils.encodeOptionalFloat(spec.pendingMaintenanceServiceTarget))
    xmlFile:setValue(key .. "#pendingPreventiveSystemStressStart", ADS_Utils.serializeNumericMap(spec.pendingPreventiveSystemStressStart))
    xmlFile:setValue(key .. "#pendingPreventiveSystemStressTarget", ADS_Utils.serializeNumericMap(spec.pendingPreventiveSystemStressTarget))
    xmlFile:setValue(key .. "#pendingOverhaulSystemStart", ADS_Utils.serializeNumericMap(spec.pendingOverhaulSystemStart))
    xmlFile:setValue(key .. "#pendingOverhaulSystemTarget", ADS_Utils.serializeNumericMap(spec.pendingOverhaulSystemTarget))
    xmlFile:setValue(key .. "#pendingOverhaulSystemStressStart", ADS_Utils.serializeNumericMap(spec.pendingOverhaulSystemStressStart))
    xmlFile:setValue(key .. "#pendingOverhaulSystemStressTarget", ADS_Utils.serializeNumericMap(spec.pendingOverhaulSystemStressTarget))
    xmlFile:setValue(key .. "#pendingRepairSystemStressStart", ADS_Utils.serializeNumericMap(spec.pendingRepairSystemStressStart))
    xmlFile:setValue(key .. "#pendingRepairSystemStressTarget", ADS_Utils.serializeNumericMap(spec.pendingRepairSystemStressTarget))
    xmlFile:setValue(key .. "#pendingRepairSystemStressStartRatio", ADS_Utils.serializeNumericMap(spec.pendingRepairSystemStressStartRatio))
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.currentState = xmlFile:getValue(key .. "#state", spec.currentState)
    spec.plannedState = xmlFile:getValue(key .. "#plannedState", spec.plannedState)
    spec.maintenanceTimer = AdvancedDamageSystem.sanitizeNumber(
        xmlFile:getValue(key .. "#maintenanceTimer", spec.maintenanceTimer),
        spec.maintenanceTimer or 0,
        0
    )
    spec.lastInspectedPower = xmlFile:getValue(key .. "#lastInspPwr", spec.lastInspectedPower)
    spec.lastInspectedBrake = xmlFile:getValue(key .. "#lastInspBrk", spec.lastInspectedBrake)
    spec.lastInspectedYieldReduction = xmlFile:getValue(key .. "#lastInspYld", spec.lastInspectedYieldReduction)
    spec.serviceOptionOne = xmlFile:getValue(key .. "#serviceOptionOne", spec.serviceOptionOne)
    spec.serviceOptionTwo = xmlFile:getValue(key .. "#serviceOptionTwo", spec.serviceOptionTwo)
    spec.serviceOptionThree = xmlFile:getValue(key .. "#serviceOptionThree", spec.serviceOptionThree)
    local loadedWorkshopType = xmlFile:getValue(key .. "#workshopType", "")
    if loadedWorkshopType ~= nil and loadedWorkshopType ~= "" then
        spec.workshopType = loadedWorkshopType
    end
    spec.pendingServicePrice = ADS_Utils.decodeOptionalFloat(
        xmlFile:getValue(key .. "#pendingServicePrice", spec.pendingServicePrice)
    )
    spec.pendingSelectedBreakdowns = parseCsv(xmlFile:getValue(key .. "#pendingSelectedBreakdowns", ""))
    spec.pendingInspectionQueue = parseCsv(xmlFile:getValue(key .. "#pendingInspectionQueue", ""))
    spec.pendingRepairQueue = parseCsv(xmlFile:getValue(key .. "#pendingRepairQueue", ""))
    spec.pendingProgressStepIndex = xmlFile:getValue(key .. "#pendingProgressStepIndex", spec.pendingProgressStepIndex)
    spec.pendingProgressTotalTime = xmlFile:getValue(key .. "#pendingProgressTotalTime", spec.pendingProgressTotalTime)
    spec.pendingProgressElapsedTime = xmlFile:getValue(key .. "#pendingProgressElapsedTime", spec.pendingProgressElapsedTime)
    spec.pendingMaintenanceServiceStart = ADS_Utils.decodeOptionalFloat(
        xmlFile:getValue(key .. "#pendingMaintenanceServiceStart", spec.pendingMaintenanceServiceStart)
    )
    spec.pendingMaintenanceServiceTarget = ADS_Utils.decodeOptionalFloat(
        xmlFile:getValue(key .. "#pendingMaintenanceServiceTarget", spec.pendingMaintenanceServiceTarget)
    )
    spec.pendingPreventiveSystemStressStart = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingPreventiveSystemStressStart", "")
    )
    spec.pendingPreventiveSystemStressTarget = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingPreventiveSystemStressTarget", "")
    )
    spec.pendingOverhaulSystemStart = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingOverhaulSystemStart", "")
    )
    spec.pendingOverhaulSystemTarget = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingOverhaulSystemTarget", "")
    )
    spec.pendingOverhaulSystemStressStart = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingOverhaulSystemStressStart", "")
    )
    spec.pendingOverhaulSystemStressTarget = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingOverhaulSystemStressTarget", "")
    )
    spec.pendingRepairSystemStressStart = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingRepairSystemStressStart", "")
    )
    spec.pendingRepairSystemStressTarget = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingRepairSystemStressTarget", "")
    )
    spec.pendingRepairSystemStressStartRatio = ADS_Utils.deserializeNumericMap(
        xmlFile:getValue(key .. "#pendingRepairSystemStressStartRatio", "")
    )
    M.normalizeState(vehicle)
end

-- ----------------------------------------------------------
--                      MAINTENANCE LOG
-- ----------------------------------------------------------

function M.saveLog(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    for i, entry in ipairs(spec.maintenanceLog or {}) do
        local entryKey = string.format("%s.maintenanceLog.entry(%d)", key, i - 1)
        xmlFile:setValue(entryKey .. "#id", entry.id or 0)
        xmlFile:setValue(entryKey .. "#type", entry.type or "")
        xmlFile:setValue(entryKey .. "#price", entry.price or 0)
        xmlFile:setValue(entryKey .. "#date", ADS_Utils.serializeDate(entry.date))
        xmlFile:setValue(entryKey .. "#location", entry.location or "UNKNOWN")
        xmlFile:setValue(entryKey .. "#optionOne", entry.optionOne or "NONE")
        xmlFile:setValue(entryKey .. "#optionTwo", entry.optionTwo or "NONE")
        xmlFile:setValue(entryKey .. "#optionThree", entry.optionThree or false)
        xmlFile:setValue(entryKey .. "#isVisible", tostring(ADS_Utils.normalizeBoolValue(entry.isVisible, true)))
        xmlFile:setValue(entryKey .. "#isCompleted", ADS_Utils.normalizeBoolValue(entry.isCompleted, true))
        xmlFile:setValue(entryKey .. "#isLegacyEntry", ADS_Utils.normalizeBoolValue(entry.isLegacyEntry, false))

        if entry.conditionData ~= nil then
            local conditionKey = entryKey .. ".conditionData"
            xmlFile:setValue(conditionKey .. "#year", entry.conditionData.year or 0)
            xmlFile:setValue(conditionKey .. "#operatingHours", entry.conditionData.operatingHours or 0)
            xmlFile:setValue(conditionKey .. "#age", entry.conditionData.age or 0)
            xmlFile:setValue(conditionKey .. "#condition", entry.conditionData.condition or 1)
            xmlFile:setValue(conditionKey .. "#service", entry.conditionData.service or 1)
            xmlFile:setValue(conditionKey .. "#reliability", entry.conditionData.reliability or 1)
            xmlFile:setValue(conditionKey .. "#maintainability", entry.conditionData.maintainability or 1)
            xmlFile:setValue(
                conditionKey .. "#systems",
                ADS_Utils.serializeSystemsState(ADS_Utils.createSystemsSnapshot(entry.conditionData.systems))
            )
            xmlFile:setValue(conditionKey .. "#batterySoc", entry.conditionData.batterySoc or 1)

            if entry.conditionData.activeBreakdowns ~= nil then
                xmlFile:setValue(
                    conditionKey .. "#activeBreakdowns",
                    ADS_Utils.serializeBreakdowns(entry.conditionData.activeBreakdowns)
                )
            end

            if entry.conditionData.selectedBreakdowns ~= nil and #entry.conditionData.selectedBreakdowns > 0 then
                xmlFile:setValue(
                    conditionKey .. "#selectedBreakdowns",
                    table.concat(entry.conditionData.selectedBreakdowns, ",")
                )
            end

            if entry.conditionData.activeEffects ~= nil then
                xmlFile:setValue(
                    conditionKey .. "#activeEffects",
                    ADS_Utils.serializeEffectSnapshot(entry.conditionData.activeEffects)
                )
            end

            if entry.conditionData.activeIndicators ~= nil then
                local indicatorIds = {}
                for indicatorId, _ in pairs(entry.conditionData.activeIndicators) do
                    table.insert(indicatorIds, tostring(indicatorId))
                end
                xmlFile:setValue(conditionKey .. "#activeIndicators", table.concat(indicatorIds, ","))
            end
        end
    end
end

function M.loadLog(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.maintenanceLog = {}
    local index = 0

    while true do
        local entryKey = string.format("%s.maintenanceLog.entry(%d)", key, index)
        if not xmlFile:hasProperty(entryKey) then
            break
        end

        local entry = {
            id = xmlFile:getValue(entryKey .. "#id"),
            type = xmlFile:getValue(entryKey .. "#type"),
            price = xmlFile:getValue(entryKey .. "#price"),
            date = ADS_Utils.deserializeDate(xmlFile:getValue(entryKey .. "#date")),
            conditionData = {}
        }
        local conditionKey = entryKey .. ".conditionData"

        if xmlFile:hasProperty(conditionKey) then
            entry.location = xmlFile:getValue(entryKey .. "#location", "UNKNOWN")
            entry.optionOne = xmlFile:getValue(entryKey .. "#optionOne", "NONE")
            entry.optionTwo = xmlFile:getValue(entryKey .. "#optionTwo", "NONE")
            entry.optionThree = xmlFile:getValue(entryKey .. "#optionThree", false)
            entry.isVisible = ADS_Utils.normalizeBoolValue(xmlFile:getValue(entryKey .. "#isVisible", true), true)
            entry.isCompleted = ADS_Utils.normalizeBoolValue(xmlFile:getValue(entryKey .. "#isCompleted", true), true)
            entry.isLegacyEntry = ADS_Utils.normalizeBoolValue(xmlFile:getValue(entryKey .. "#isLegacyEntry", false), false)
            entry.conditionData.year = xmlFile:getValue(conditionKey .. "#year", 0)
            entry.conditionData.operatingHours = xmlFile:getValue(conditionKey .. "#operatingHours", 0)
            entry.conditionData.age = xmlFile:getValue(conditionKey .. "#age", 0)
            entry.conditionData.condition = xmlFile:getValue(conditionKey .. "#condition", 1)
            entry.conditionData.service = xmlFile:getValue(conditionKey .. "#service", 1)
            entry.conditionData.reliability = xmlFile:getValue(conditionKey .. "#reliability", 1)
            entry.conditionData.maintainability = xmlFile:getValue(conditionKey .. "#maintainability", 1)
            entry.conditionData.systems = ADS_Utils.createSystemsSnapshot(
                ADS_Utils.deserializeSystemsState(xmlFile:getValue(conditionKey .. "#systems", ""))
            )
            entry.conditionData.batterySoc = xmlFile:getValue(conditionKey .. "#batterySoc", 1)
            entry.conditionData.activeBreakdowns = ADS_Utils.deserializeBreakdowns(
                xmlFile:getValue(conditionKey .. "#activeBreakdowns", "")
            ) or {}
            entry.conditionData.selectedBreakdowns = ADS_Utils.parseCsvList(
                xmlFile:getValue(conditionKey .. "#selectedBreakdowns", "")
            )
            entry.conditionData.activeEffects = ADS_Utils.deserializeEffectSnapshot(
                xmlFile:getValue(conditionKey .. "#activeEffects", "")
            )
            entry.conditionData.activeIndicators = {}
            for _, indicatorId in ipairs(ADS_Utils.parseCsvList(
                xmlFile:getValue(conditionKey .. "#activeIndicators", "")
            )) do
                entry.conditionData.activeIndicators[indicatorId] = true
            end
        else
            local legacyAftermarket = ADS_Utils.normalizeBoolValue(
                xmlFile:getValue(entryKey .. "#aftermarket", false),
                false
            )
            local legacyOperatingHours = ADS_Utils.normalizeNumberValue(
                xmlFile:getValue(entryKey .. "#hours", 0),
                0
            )
            local legacyBreakdowns = ADS_Utils.parseCsvList(
                xmlFile:getValue(entryKey .. "#breakdowns", "")
            )
            local optionOne = "NONE"
            local optionTwo = legacyAftermarket
                and AdvancedDamageSystem.PART_TYPES.AFTERMARKET
                or AdvancedDamageSystem.PART_TYPES.OEM

            if entry.type == AdvancedDamageSystem.STATUS.INSPECTION then
                optionOne = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD
                optionTwo = "NONE"
            elseif entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE then
                optionOne = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD
            elseif entry.type == AdvancedDamageSystem.STATUS.REPAIR then
                optionOne = AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
            elseif entry.type == AdvancedDamageSystem.STATUS.OVERHAUL then
                optionOne = AdvancedDamageSystem.OVERHAUL_TYPES.STANDARD
            else
                optionTwo = "NONE"
            end

            entry.location = "UNKNOWN"
            entry.optionOne = optionOne
            entry.optionTwo = optionTwo
            entry.optionThree = false
            entry.isVisible = true
            entry.isCompleted = true
            entry.isLegacyEntry = true
            entry.conditionData.year = spec.year or 0
            entry.conditionData.operatingHours = legacyOperatingHours
            entry.conditionData.age = vehicle.age or 0
            entry.conditionData.condition = 1
            entry.conditionData.service = 1
            entry.conditionData.systems = {}
            entry.conditionData.batterySoc = 1
            entry.conditionData.activeBreakdowns = {}
            entry.conditionData.selectedBreakdowns = legacyBreakdowns
            entry.conditionData.activeEffects = {}
            entry.conditionData.activeIndicators = {}
            entry.conditionData.reliability = spec.reliability or 1
            entry.conditionData.maintainability = spec.maintainability or 1
        end

        table.insert(spec.maintenanceLog, entry)
        index = index + 1
    end
end

function M.resetLog(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.maintenanceLog = {}
    spec.lastLogEntry = nil
end

function M.addBaselineLogEntry(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    vehicle:addEntryToMaintenanceLog(
        AdvancedDamageSystem.STATUS.INSPECTION,
        AdvancedDamageSystem.INSPECTION_TYPES.STANDARD,
        "NONE",
        false,
        0
    )

    local entry = spec.maintenanceLog[#spec.maintenanceLog]
    if entry ~= nil then
        entry.isVisible = false
        entry.isCompleted = true
        spec.lastLogEntry = entry
    end
    return entry
end

function M.resetLogWithBaseline(vehicle)
    M.resetLog(vehicle)
    return M.addBaselineLogEntry(vehicle)
end

function M.ensureBaselineLogEntry(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return M.addBaselineLogEntry(vehicle)
    end
    return spec.maintenanceLog[1]
end

function M.resetLogCondition(vehicle, operatingHours)
    local spec = vehicle.spec_AdvancedDamageSystem
    for i = #(spec.maintenanceLog or {}), 1, -1 do
        local entry = spec.maintenanceLog[i]
        if entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE or entry.id == 1 then
            entry.conditionData.operatingHours = operatingHours
            entry.conditionData.condition = 1
            entry.conditionData.service = 1
            return entry, false
        end
    end

    local entry = M.addBaselineLogEntry(vehicle)
    if entry ~= nil then
        entry.conditionData.operatingHours = operatingHours
        entry.conditionData.condition = 1
        entry.conditionData.service = 1
    end
    return entry, true
end

-- ==========================================================
--                   NETWORK SYNCHRONIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                       INITIAL STREAM
-- ----------------------------------------------------------

function M.writeStateStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteString(streamId, spec.currentState or "")
    streamWriteString(streamId, spec.plannedState or "")
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.maintenanceTimer, 0, 0))
end

function M.readStateStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.currentState = streamReadString(streamId)
    spec.plannedState = streamReadString(streamId)
    spec.maintenanceTimer = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0)
end

function M.writeContextStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteString(streamId, spec.serviceOptionOne or "")
    streamWriteString(streamId, spec.serviceOptionTwo or "")
    streamWriteBool(streamId, spec.serviceOptionThree or false)
    streamWriteString(streamId, spec.workshopType or "")
end

function M.readContextStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.serviceOptionOne = streamReadString(streamId)
    spec.serviceOptionTwo = streamReadString(streamId)
    spec.serviceOptionThree = streamReadBool(streamId)
    spec.workshopType = streamReadString(streamId)
    if spec.serviceOptionOne == "" then spec.serviceOptionOne = nil end
    if spec.serviceOptionTwo == "" then spec.serviceOptionTwo = nil end
    if spec.workshopType == "" then spec.workshopType = nil end
end

function M.writeProgressStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteInt32(streamId, spec.pendingProgressStepIndex or 0)
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.pendingProgressTotalTime, 0, 0))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.pendingProgressElapsedTime, 0, 0))
end

function M.readProgressStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.pendingProgressStepIndex = streamReadInt32(streamId)
    spec.pendingProgressTotalTime = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0)
    spec.pendingProgressElapsedTime = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0)
end

function M.writeLogStream(vehicle, streamId)
    local maintenanceLog = vehicle.spec_AdvancedDamageSystem.maintenanceLog or {}
    streamWriteUInt16(streamId, #maintenanceLog)
    for _, entry in ipairs(maintenanceLog) do
        streamWriteString(streamId, ADS_Utils.serializeMaintenanceLogEntry(entry))
    end
end

function M.readLogStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local logCount = streamReadUInt16(streamId)
    spec.maintenanceLog = {}
    for _ = 1, logCount do
        local entry = ADS_Utils.deserializeMaintenanceLogEntry(streamReadString(streamId))
        if entry ~= nil then
            table.insert(spec.maintenanceLog, entry)
        end
    end
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeStateUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_state) ~= 0) then
        M.writeStateStream(vehicle, streamId)
    end
end

function M.readStateUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readStateStream(vehicle, streamId)
    end
end

function M.writeContextUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_serviceContext) ~= 0) then
        M.writeContextStream(vehicle, streamId)
    end
end

function M.readContextUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readContextStream(vehicle, streamId)
    end
end

function M.writeProgressUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_serviceProgress) ~= 0) then
        M.writeProgressStream(vehicle, streamId)
    end
end

function M.readProgressUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readProgressStream(vehicle, streamId)
    end
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec._lastSyncState_currentState = spec.currentState
    spec._lastSyncState_plannedState = spec.plannedState
    spec._lastSyncState_maintenanceTimer = spec.maintenanceTimer
    spec._lastSyncServiceContext_optionOne = spec.serviceOptionOne
    spec._lastSyncServiceContext_optionTwo = spec.serviceOptionTwo
    spec._lastSyncServiceContext_optionThree = spec.serviceOptionThree
    spec._lastSyncServiceContext_workshopType = spec.workshopType
    spec._lastSyncServiceProgress_elapsed = spec.pendingProgressElapsedTime
    spec._lastSyncServiceProgress_step = spec.pendingProgressStepIndex
    spec._lastSyncServiceProgress_total = spec.pendingProgressTotalTime
end

function M.markStateDirty(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not canRaiseDirtyFlag(vehicle, spec, spec.adsDirtyFlag_state) then
        return false
    end

    if spec._lastSyncState_currentState ~= spec.currentState
        or spec._lastSyncState_plannedState ~= spec.plannedState
        or syncFloatChanged(
            spec._lastSyncState_maintenanceTimer,
            spec.maintenanceTimer,
            M.SYNC_EPSILON.TIMER
        ) then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_state)
        spec._lastSyncState_currentState = spec.currentState
        spec._lastSyncState_plannedState = spec.plannedState
        spec._lastSyncState_maintenanceTimer = spec.maintenanceTimer
        return true
    end

    return false
end

function M.markContextDirty(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not canRaiseDirtyFlag(vehicle, spec, spec.adsDirtyFlag_serviceContext) then
        return false
    end

    if spec._lastSyncServiceContext_optionOne ~= spec.serviceOptionOne
        or spec._lastSyncServiceContext_optionTwo ~= spec.serviceOptionTwo
        or spec._lastSyncServiceContext_optionThree ~= spec.serviceOptionThree
        or spec._lastSyncServiceContext_workshopType ~= spec.workshopType then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_serviceContext)
        spec._lastSyncServiceContext_optionOne = spec.serviceOptionOne
        spec._lastSyncServiceContext_optionTwo = spec.serviceOptionTwo
        spec._lastSyncServiceContext_optionThree = spec.serviceOptionThree
        spec._lastSyncServiceContext_workshopType = spec.workshopType
        return true
    end

    return false
end

function M.markProgressDirty(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not canRaiseDirtyFlag(vehicle, spec, spec.adsDirtyFlag_serviceProgress) then
        return false
    end

    if syncFloatChanged(
            spec._lastSyncServiceProgress_elapsed,
            spec.pendingProgressElapsedTime,
            M.SYNC_EPSILON.PROGRESS
        )
        or spec._lastSyncServiceProgress_step ~= spec.pendingProgressStepIndex
        or syncFloatChanged(
            spec._lastSyncServiceProgress_total,
            spec.pendingProgressTotalTime,
            M.SYNC_EPSILON.PROGRESS
        ) then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_serviceProgress)
        spec._lastSyncServiceProgress_elapsed = spec.pendingProgressElapsedTime
        spec._lastSyncServiceProgress_step = spec.pendingProgressStepIndex
        spec._lastSyncServiceProgress_total = spec.pendingProgressTotalTime
        return true
    end

    return false
end

function M.raiseLifecycleDirtyFlags(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil or not vehicle.isServer then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local flags = {
        spec.adsDirtyFlag_state,
        spec.adsDirtyFlag_serviceContext,
        spec.adsDirtyFlag_serviceProgress,
        spec.adsDirtyFlag_wear
    }
    local raised = false

    for _, flag in ipairs(flags) do
        if flag ~= nil then
            vehicle:raiseDirtyFlags(flag)
            raised = true
        end
    end

    raised = ADS_Breakdowns.raiseDirty(vehicle) or raised
    M.initializeSyncState(vehicle)
    return raised
end

-- ==========================================================
--                    SERVICE CALCULATIONS
-- ==========================================================

-- ----------------------------------------------------------
--                         WARRANTY
-- ----------------------------------------------------------

function M.isWarrantyRepairCovered(vehicle, repairType, partType)
    local config = ADS_Config.MAINTENANCE
    if config == nil or not config.WARRANTY_ENABLED then
        return false
    end

    if vehicle.propertyState ~= 2 then
        return false
    end

    local resolvedPartType = partType or AdvancedDamageSystem.PART_TYPES.OEM
    local resolvedRepairType = repairType or AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
    if resolvedPartType ~= AdvancedDamageSystem.PART_TYPES.OEM
        or resolvedRepairType ~= AdvancedDamageSystem.REPAIR_TYPES.MEDIUM then
        return false
    end

    local operatingHours = vehicle.getFormattedOperatingTime ~= nil
        and tonumber(vehicle:getFormattedOperatingTime())
        or 0
    local ageMonths = tonumber(vehicle.age) or 0
    local lifespanScale = ADS_Config.CORE.DEFAULT_SYSTEM_WEAR / ADS_Config.CORE.BASE_SYSTEMS_WEAR

    if operatingHours >= ((config.WARRANTY_MAX_OPERATING_HOURS * lifespanScale) or 20)
        or ageMonths >= (config.WARRANTY_MAX_AGE_MONTHS or 12) then
        return false
    end

    return true
end

-- ----------------------------------------------------------
--                          PRICING
-- ----------------------------------------------------------

function M.getServicePrice(vehicle, serviceType, optionOne, optionTwo, optionThree, workshopTypeOverride, allBreakdowns)
    local price = vehicle:getPrice()
    local spec = vehicle.spec_AdvancedDamageSystem
    local ageFactor = math.min(math.max(math.log10(vehicle.age), 1), 2)
    local config = ADS_Config.MAINTENANCE

    serviceType = serviceType or spec.currentState
    if serviceType == AdvancedDamageSystem.STATUS.READY then
        return 0
    end

    local workshopType = workshopTypeOverride or spec.workshopType
    local workshopKey = ADS_Utils.getNameByValue(AdvancedDamageSystem.WORKSHOP, workshopType)
    local workshopMultiplier = ADS_Config.WORKSHOP.PRICE_MULTIPLIERS[workshopKey] or 1

    if serviceType == AdvancedDamageSystem.STATUS.INSPECTION then
        local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.INSPECTION_TYPES, optionOne)
        local inspectionPrice = math.ceil(math.max(
            (config.GLOBAL_SERVICE_PRICE_MULTIPLIER
                * config.INSPECTION_PRICE_MULTIPLIERS[key]
                * price
                * 0.001
                * workshopMultiplier
                / 10)
                / spec.maintainability,
            2
        )) * 10
        local limits = config.INSPECTION_PRICE_LIMITS ~= nil
            and config.INSPECTION_PRICE_LIMITS[key]
            or nil
        if limits ~= nil then
            inspectionPrice = math.clamp(
                inspectionPrice,
                limits.min or inspectionPrice,
                limits.max or inspectionPrice
            )
        end
        return inspectionPrice
    end

    if serviceType == AdvancedDamageSystem.STATUS.MAINTENANCE then
        local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.MAINTENANCE_TYPES, optionOne)
        local partKey = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, optionTwo)
            or AdvancedDamageSystem.PART_TYPES.OEM
        return math.ceil(math.max(
            (config.GLOBAL_SERVICE_PRICE_MULTIPLIER
                * config.MAINTENANCE_PRICE_MULTIPLIERS[key]
                * config.PARTS_PRICE_MULTIPLIERS[partKey]
                * workshopMultiplier
                * price
                * ageFactor
                * 0.01
                / 10)
                / spec.maintainability,
            2
        )) * 10
    end

    if serviceType == AdvancedDamageSystem.STATUS.OVERHAUL then
        local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.OVERHAUL_TYPES, optionOne)
        local overhaulPrice

        if optionOne == AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL then
            local systemWeight = ADS_Utils.getEffectiveSystemWeight(
                vehicle,
                optionTwo,
                AdvancedDamageSystem.SYSTEMS
            )
            if systemWeight <= 0 then
                return 0
            end
            overhaulPrice = price
                * config.OVERHAUL_PRICE_MULTIPLIERS[key]
                * config.GLOBAL_SERVICE_PRICE_MULTIPLIER
                * systemWeight
                * workshopMultiplier
                / spec.maintainability
        else
            overhaulPrice = price
                * config.OVERHAUL_PRICE_MULTIPLIERS[key]
                * config.GLOBAL_SERVICE_PRICE_MULTIPLIER
                * workshopMultiplier
                / spec.maintainability
        end

        if optionThree then
            overhaulPrice = overhaulPrice
                + Wearable.calculateRepaintPrice(vehicle:getSellPrice(), vehicle:getWearTotalAmount()) * 0.25
        end

        overhaulPrice = math.max(overhaulPrice, 100)
        return math.min(overhaulPrice, price * (config.OVERHAUL_MAX_PRICE_RATIO or 1))
    end

    if serviceType == AdvancedDamageSystem.STATUS.REPAIR then
        if vehicle:isWarrantyRepairCovered(optionOne, optionTwo) then
            return 0
        end

        local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.REPAIR_TYPES, optionOne)
        local partKey = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, optionTwo)
            or AdvancedDamageSystem.PART_TYPES.OEM
        local repairPrice = 0

        for id, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if isBreakdownSelectedForPlayerRepair(id, breakdown, optionOne)
                or (allBreakdowns and getIsSelectableBreakdown(id)) then
                local registryEntry = ADS_Breakdowns.BreakdownRegistry[id]
                if registryEntry ~= nil then
                    repairPrice = repairPrice
                        + registryEntry.stages[breakdown.stage].repairPrice
                        * config.GLOBAL_SERVICE_PRICE_MULTIPLIER
                        * config.PARTS_PRICE_MULTIPLIERS[partKey]
                        * config.REPAIR_PRICE_MULTIPLIERS[key]
                        * workshopMultiplier
                        * (price / 100)
                        * ageFactor
                end
            end
        end

        return repairPrice / spec.maintainability
    end

    return 0
end

function M.getBreakdownRepairPrice(vehicle, breakdownId, breakdownStage, partType)
    local config = ADS_Config.MAINTENANCE
    local spec = vehicle.spec_AdvancedDamageSystem
    local registryEntry = ADS_Breakdowns.BreakdownRegistry[breakdownId]
    if registryEntry == nil then
        return 0
    end

    local stageData = registryEntry.stages[breakdownStage]
    if stageData == nil then
        return 0
    end

    if vehicle:isWarrantyRepairCovered(AdvancedDamageSystem.REPAIR_TYPES.MEDIUM, partType) then
        return 0
    end

    local price = stageData.repairPrice or 0
    local vehiclePrice = vehicle:getPrice()
    local ageFactor = math.min(math.max(math.log10(vehicle.age), 1), 2)
    local workshopKey = ADS_Utils.getNameByValue(AdvancedDamageSystem.WORKSHOP, spec.workshopType)
    local workshopMultiplier = ADS_Config.WORKSHOP.PRICE_MULTIPLIERS[workshopKey] or 1

    return price
        * config.GLOBAL_SERVICE_PRICE_MULTIPLIER
        * (vehiclePrice / 100)
        * ageFactor
        * workshopMultiplier
        / spec.maintainability
end

-- ----------------------------------------------------------
--                         SCHEDULING
-- ----------------------------------------------------------

function M.getServiceDuration(vehicle, serviceType, optionOne, optionTwo, optionThree, workshopTypeOverride)
    local spec = vehicle.spec_AdvancedDamageSystem
    local config = ADS_Config.MAINTENANCE
    local workshopType = workshopTypeOverride or spec.workshopType
    serviceType = serviceType or spec.currentState

    if serviceType == AdvancedDamageSystem.STATUS.READY then
        return 0
    end

    local workDurationHours = 0
    if spec.currentState ~= AdvancedDamageSystem.STATUS.READY
        and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN then
        workDurationHours = spec.maintenanceTimer / 3600000
    else
        local totalDurationMs = 0

        if serviceType == AdvancedDamageSystem.STATUS.INSPECTION then
            if config.INSTANT_INSPECTION
                and optionOne == AdvancedDamageSystem.INSPECTION_TYPES.VISUAL then
                optionOne = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD
            end
            local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.INSPECTION_TYPES, optionOne)
            if config.INSTANT_INSPECTION then
                totalDurationMs = 1000
            else
                totalDurationMs = config.INSPECTION_TIME
                    * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                    * config.INSPECTION_TIME_MULTIPLIERS[key]
                    / spec.maintainability
            end
        elseif serviceType == AdvancedDamageSystem.STATUS.MAINTENANCE then
            local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.MAINTENANCE_TYPES, optionOne)
            totalDurationMs = config.MAINTENANCE_TIME
                * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                * config.MAINTENANCE_TIME_MULTIPLIERS[key]
                / spec.maintainability
        elseif serviceType == AdvancedDamageSystem.STATUS.OVERHAUL then
            local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.OVERHAUL_TYPES, optionOne)
            totalDurationMs = config.OVERHAUL_TIME
                * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                * config.OVERHAUL_TIME_MULTIPLIERS[key]
                / spec.maintainability

            if optionOne == AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL then
                local systemWeight = ADS_Utils.getEffectiveSystemWeight(
                    vehicle,
                    optionTwo,
                    AdvancedDamageSystem.SYSTEMS
                )
                if systemWeight <= 0 then
                    return 0
                end
                totalDurationMs = totalDurationMs * systemWeight
            end

            if optionThree then
                totalDurationMs = totalDurationMs + config.REPAINT_TIME
            end
        elseif serviceType == AdvancedDamageSystem.STATUS.REPAIR then
            local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.REPAIR_TYPES, optionOne)
            local repairCount = 0
            for id, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
                if isBreakdownSelectedForPlayerRepair(id, breakdown, optionOne) then
                    repairCount = repairCount + 1
                end
            end
            totalDurationMs = config.REPAIR_TIME
                * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                * config.REPAIR_TIME_MULTIPLIERS[key]
                * repairCount
                / spec.maintainability
        end

        workDurationHours = totalDurationMs / 3600000
    end

    if workDurationHours <= 0 then
        return 0
    end

    if ADS_Main ~= nil
        and ADS_Main.isWorkshopTypeAlwaysAvailable ~= nil
        and ADS_Main:isWorkshopTypeAlwaysAvailable(workshopType) then
        return workDurationHours
    end

    local workshopHours = ADS_Config.WORKSHOP
    local currentHour = (g_currentMission.environment.dayTime / 3600000) % 24
    local totalElapsedHours = 0
    local timeRemaining = workDurationHours
    local workStartTimeToday = math.max(currentHour, workshopHours.OPEN_HOUR)

    if workStartTimeToday >= workshopHours.CLOSE_HOUR then
        totalElapsedHours = totalElapsedHours + (24 - currentHour) + workshopHours.OPEN_HOUR
        currentHour = workshopHours.OPEN_HOUR
    elseif currentHour < workshopHours.OPEN_HOUR then
        totalElapsedHours = totalElapsedHours + workshopHours.OPEN_HOUR - currentHour
        currentHour = workshopHours.OPEN_HOUR
    end

    while timeRemaining > 0 do
        local remainingWorkHoursToday = workshopHours.CLOSE_HOUR - currentHour
        if timeRemaining <= remainingWorkHoursToday then
            totalElapsedHours = totalElapsedHours + timeRemaining
            timeRemaining = 0
        else
            totalElapsedHours = totalElapsedHours + remainingWorkHoursToday
            timeRemaining = timeRemaining - remainingWorkHoursToday
            totalElapsedHours = totalElapsedHours
                + (24 - workshopHours.CLOSE_HOUR)
                + workshopHours.OPEN_HOUR
            currentHour = workshopHours.OPEN_HOUR
        end
    end

    return totalElapsedHours
end

function M.getServiceFinishTime(vehicle, serviceType, optionOne, optionTwo, optionThree, workshopTypeOverride)
    local spec = vehicle.spec_AdvancedDamageSystem
    serviceType = serviceType or spec.currentState

    local savedOptionOne, savedOptionTwo, savedOptionThree = vehicle:getLastServiceOptions()
    optionOne = optionOne or savedOptionOne
    optionTwo = optionTwo or savedOptionTwo
    if not optionThree then optionThree = savedOptionThree end

    if serviceType == AdvancedDamageSystem.STATUS.READY then
        return 0
    end

    local totalCalendarDuration = M.getServiceDuration(
        vehicle,
        serviceType,
        optionOne,
        optionTwo,
        optionThree,
        workshopTypeOverride
    )

    if totalCalendarDuration <= 0 then
        local currentTime = (g_currentMission.environment.dayTime / 3600000) % 24
        return currentTime, 0
    end

    local currentDayTime = g_currentMission.environment.dayTime / 3600000
    local finishDayTimeAbsolute = currentDayTime + totalCalendarDuration
    local currentDay = math.floor(currentDayTime / 24)
    local finishDay = math.floor(finishDayTimeAbsolute / 24)
    return finishDayTimeAbsolute % 24, finishDay - currentDay
end

-- ==========================================================
--                    SERVICE LIFECYCLE
-- ==========================================================

-- ----------------------------------------------------------
--                     FORCE COMPLETION
-- ----------------------------------------------------------

function M.forceFinishService(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil or not vehicle.isServer then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.currentState == AdvancedDamageSystem.STATUS.READY then
        return false
    end

    local remainingMs = math.max(spec.maintenanceTimer or 0, 0)
    local forceDt = math.max(math.ceil(remainingMs / getSafeMissionTimeScale()) + 1, 1)
    local previousWorkshopOpen = nil

    if ADS_Main ~= nil then
        previousWorkshopOpen = ADS_Main.isWorkshopOpen
        ADS_Main.isWorkshopOpen = true
    end

    local ok, err = pcall(function()
        vehicle:processService(forceDt)
    end)

    if ADS_Main ~= nil and previousWorkshopOpen ~= nil then
        ADS_Main.isWorkshopOpen = previousWorkshopOpen
    end

    if not ok then
        log_dbg(string.format(
            "Failed to force-finish service for '%s': %s",
            vehicle:getFullName(),
            tostring(err)
        ))
        return false
    end

    if spec.currentState ~= AdvancedDamageSystem.STATUS.READY then
        spec.pendingProgressElapsedTime = spec.pendingProgressTotalTime or 0
        spec.maintenanceTimer = 0
        vehicle:completeService()
    end

    return true
end

-- ----------------------------------------------------------
--                       SERVICE START
-- ----------------------------------------------------------

function M.initService(vehicle, serviceType, workshopType, optionOne, optionTwo, optionThree)
    local spec = vehicle.spec_AdvancedDamageSystem
    local states = AdvancedDamageSystem.STATUS
    local config = ADS_Config.MAINTENANCE
    local selectedBreakdowns = {}
    local totalTimeMs = 0
    local repairPrice = nil

    if vehicle:getCurrentStatus() ~= states.READY or (spec.maintenanceTimer or 0) ~= 0 then
        return
    end

    if ADS_Main ~= nil
        and ADS_Main.isWorkshopTypeOpen ~= nil
        and not ADS_Main:isWorkshopTypeOpen(workshopType) then
        return
    end

    if vehicle.spec_enterable ~= nil
        and vehicle.spec_enterable.setIsTabbable ~= nil
        and config.PARK_VEHICLE then
        vehicle.spec_enterable:setIsTabbable(false)
    end

    if serviceType == states.OVERHAUL
        and optionOne == AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL
        and ADS_Utils.getEffectiveSystemWeight(vehicle, optionTwo, AdvancedDamageSystem.SYSTEMS) <= 0 then
        log_dbg(string.format(
            "Skipping partial overhaul for %s: invalid or disabled target system '%s'",
            vehicle:getFullName(),
            tostring(optionTwo)
        ))
        return
    end

    if vehicle:getIsOperating() then
        vehicle:stopMotor()
    end

    spec.currentState = serviceType
    spec.plannedState = states.READY
    spec.workshopType = workshopType
    spec.serviceOptionOne = optionOne
    spec.serviceOptionTwo = optionTwo
    spec.serviceOptionThree = optionThree
    M.resetPendingState(spec)

    if serviceType == states.INSPECTION or serviceType == states.MAINTENANCE then
        if serviceType == states.INSPECTION then
            if config.INSTANT_INSPECTION
                and optionOne == AdvancedDamageSystem.INSPECTION_TYPES.VISUAL then
                optionOne = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD
                spec.serviceOptionOne = optionOne
            end

            local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.INSPECTION_TYPES, optionOne)
            if config.INSTANT_INSPECTION then
                totalTimeMs = 1000
            else
                totalTimeMs = config.INSPECTION_TIME
                    * config.GLOBAL_SERVICE_TIME_MULTIPLIER
                    * config.INSPECTION_TIME_MULTIPLIERS[key]
            end
        end

        for id, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if breakdown ~= nil and not breakdown.isVisible then
                table.insert(spec.pendingInspectionQueue, id)
            end
        end
    end

    if serviceType == states.MAINTENANCE then
        local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.MAINTENANCE_TYPES, optionOne)
        totalTimeMs = config.MAINTENANCE_TIME
            * config.GLOBAL_SERVICE_TIME_MULTIPLIER
            * config.MAINTENANCE_TIME_MULTIPLIERS[key]
        spec.pendingMaintenanceServiceStart = spec.serviceLevel
        spec.pendingMaintenanceServiceTarget = math.max(
            spec.pendingMaintenanceServiceStart,
            config.MAINTENANCE_SERVICE_RESTORE_MULTIPLIERS[key]
        )

        if key == "PREVENTIVE" then
            spec.pendingPreventiveSystemStressStart,
                spec.pendingPreventiveSystemStressTarget = collectPreventiveMaintenanceStressTargets(vehicle)
        end

        if vehicle:hasBreakdown("MAINTENANCE_WITH_POOR_QUALITY_CONSUMABLES") then
            vehicle:removeBreakdown("MAINTENANCE_WITH_POOR_QUALITY_CONSUMABLES")
        end
    elseif serviceType == states.REPAIR then
        local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.REPAIR_TYPES, optionOne)
        local idsToRepair = {}
        for id, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if isBreakdownSelectedForPlayerRepair(id, breakdown, optionOne) then
                table.insert(idsToRepair, id)
            end
        end

        selectedBreakdowns = idsToRepair
        spec.pendingRepairQueue = ADS_Utils.shallowCopy(idsToRepair)
        totalTimeMs = config.REPAIR_TIME
            * config.GLOBAL_SERVICE_TIME_MULTIPLIER
            * config.REPAIR_TIME_MULTIPLIERS[key]
            * #idsToRepair
        repairPrice = vehicle:getServicePrice(serviceType, optionOne, optionTwo, optionThree)
    elseif serviceType == states.OVERHAUL then
        local key = ADS_Utils.getNameByValue(AdvancedDamageSystem.OVERHAUL_TYPES, optionOne)
        totalTimeMs = config.OVERHAUL_TIME
            * config.GLOBAL_SERVICE_TIME_MULTIPLIER
            * config.OVERHAUL_TIME_MULTIPLIERS[key]
        local targetOverhaulSystemKey = nil

        if optionOne == AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL then
            local systemWeight = ADS_Utils.getEffectiveSystemWeight(
                vehicle,
                optionTwo,
                AdvancedDamageSystem.SYSTEMS
            )
            totalTimeMs = totalTimeMs * systemWeight
            targetOverhaulSystemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, optionTwo)
            if (targetOverhaulSystemKey == nil or targetOverhaulSystemKey == "")
                and type(optionTwo) == "string" then
                targetOverhaulSystemKey = string.lower(optionTwo)
            end
        end

        if next(spec.activeBreakdowns) ~= nil then
            local idsToRepair = {}
            for id, _ in pairs(spec.activeBreakdowns) do
                local definition = ADS_Breakdowns.BreakdownRegistry[id]
                if definition ~= nil and definition.isSelectable then
                    local breakdownSystemKey = ADS_Utils.getSystemKey(
                        AdvancedDamageSystem.SYSTEMS,
                        definition.system
                    )
                    if optionOne ~= AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL
                        or targetOverhaulSystemKey == breakdownSystemKey then
                        table.insert(idsToRepair, id)
                    end
                end
            end
            selectedBreakdowns = idsToRepair
        end

        local overhaulPerformedCount = vehicle:getOverhaulPerformedCount()
        local minRestore = config.OVERHAUL_MIN_CONDITION_RESTORE_MULTIPLIERS[key]
            - config.OVERHAUL_MIN_CONDITION_RESTORE_MULTIPLIERS[key]
            * config.RE_OVERHAUL_FACTOR
            * overhaulPerformedCount
        local maxRestore = config.OVERHAUL_MAX_CONDITION_RESTORE_MULTIPLIERS[key]
            - config.OVERHAUL_MAX_CONDITION_RESTORE_MULTIPLIERS[key]
            * config.RE_OVERHAUL_FACTOR
            * overhaulPerformedCount

        for systemKey, systemData in pairs(spec.systems) do
            if optionOne ~= AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL
                or systemKey == targetOverhaulSystemKey
                or optionTwo == systemData.name then
                local startCondition = math.clamp(
                    tonumber(systemData.condition) or spec.conditionLevel or 1,
                    0.001,
                    1
                )
                local startStress = math.max(tonumber(systemData.stress) or 0, 0)
                local restoreAmount = math.min(
                    (minRestore + math.random() * (maxRestore - minRestore)) * spec.maintainability,
                    spec.baseConditionLevel
                )
                local desiredTarget = math.max(
                    restoreAmount,
                    config.OVERHAUL_MIN_CONDITION_RESTORE_MULTIPLIERS[key]
                )
                spec.pendingOverhaulSystemStart[systemKey] = startCondition
                spec.pendingOverhaulSystemTarget[systemKey] = math.max(startCondition, desiredTarget)
                spec.pendingOverhaulSystemStressStart[systemKey] = startStress
                spec.pendingOverhaulSystemStressTarget[systemKey] = 0
            end
        end

        if optionOne == AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL
            and next(spec.pendingOverhaulSystemTarget) == nil then
            log_dbg(string.format(
                "Skipping partial overhaul for %s: no valid system targets resolved for '%s'",
                vehicle:getFullName(),
                tostring(optionTwo)
            ))
            spec.currentState = states.READY
            spec.plannedState = states.READY
            spec.workshopType = workshopType
            spec.serviceOptionOne = nil
            spec.serviceOptionTwo = nil
            spec.serviceOptionThree = false
            M.resetPendingState(spec)
            if vehicle.spec_enterable ~= nil
                and vehicle.spec_enterable.setIsTabbable ~= nil
                and config.PARK_VEHICLE then
                vehicle.spec_enterable:setIsTabbable(true)
            end
            return
        end

        vehicle:updateConditionLevel()
    end

    spec.pendingSelectedBreakdowns = {}
    spec.pendingServicePrice = repairPrice

    if totalTimeMs > 0 then
        local adjustedTotalTimeMs = totalTimeMs / spec.maintainability
        spec.maintenanceTimer = adjustedTotalTimeMs
        spec.pendingProgressTotalTime = adjustedTotalTimeMs
        spec.pendingProgressElapsedTime = 0
        spec.pendingProgressStepIndex = 0
        log_dbg(string.format(
            "%s initiated for %s, will take %.2f seconds. Next planned state: %s",
            spec.currentState,
            vehicle:getFullName(),
            spec.maintenanceTimer / 1000,
            spec.plannedState
        ))
    else
        spec.currentState = states.READY
        M.resetPendingState(spec)
    end

    if vehicle.isServer and spec.adsDirtyFlag_state ~= nil then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_state)
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_serviceProgress)
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_serviceContext)
    end
end

-- ----------------------------------------------------------
--                    SERVICE PROCESSING
-- ----------------------------------------------------------

function M.processService(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    local states = AdvancedDamageSystem.STATUS
    local vehicleState = vehicle:getCurrentStatus()
    local config = ADS_Config.MAINTENANCE

    if vehicleState == states.READY
        or (ADS_Main ~= nil
            and ADS_Main.isWorkshopTypeOpen ~= nil
            and not ADS_Main:isWorkshopTypeOpen(spec.workshopType)) then
        return
    end

    local timeScale = getSafeMissionTimeScale()
    local previousTimer = spec.maintenanceTimer or 0
    spec.maintenanceTimer = previousTimer - dt * timeScale
    local progressed = math.max(previousTimer - math.max(spec.maintenanceTimer, 0), 0)

    if spec.pendingProgressTotalTime > 0 then
        spec.pendingProgressElapsedTime = math.min(
            (spec.pendingProgressElapsedTime or 0) + progressed,
            spec.pendingProgressTotalTime
        )
    end

    local serviceType = spec.currentState
    local optionOne = spec.serviceOptionOne
    local optionTwo = spec.serviceOptionTwo
    local optionTwoKey = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, optionTwo)
        or AdvancedDamageSystem.PART_TYPES.OEM

    if serviceType == states.INSPECTION or serviceType == states.MAINTENANCE then
        local steps = #spec.pendingInspectionQueue
        local breakdownsRevealed = false

        if steps > 0 and spec.pendingProgressTotalTime > 0 then
            local targetStep = math.min(
                steps,
                math.floor((spec.pendingProgressElapsedTime / spec.pendingProgressTotalTime) * steps)
            )
            while spec.pendingProgressStepIndex < targetStep do
                spec.pendingProgressStepIndex = spec.pendingProgressStepIndex + 1
                local breakdownId = spec.pendingInspectionQueue[spec.pendingProgressStepIndex]
                local breakdown = vehicle:getActiveBreakdowns()[breakdownId]

                if breakdown ~= nil and not breakdown.isVisible then
                    local definition = ADS_Breakdowns.BreakdownRegistry[breakdownId]
                    if definition ~= nil
                        and definition.stages ~= nil
                        and definition.stages[breakdown.stage] ~= nil then
                        local detectionMultiplier = 1
                        if serviceType == states.INSPECTION then
                            local inspectionKey = ADS_Utils.getNameByValue(
                                AdvancedDamageSystem.INSPECTION_TYPES,
                                optionOne
                            )
                            detectionMultiplier = config.INSPECTION_DETECTION_CHANCE_MULTIPLIERS[inspectionKey] or 1
                        end
                        local chance = definition.stages[breakdown.stage].detectionChance
                            * detectionMultiplier
                        if math.random() < chance
                            and (breakdown.isActive
                                or optionOne == AdvancedDamageSystem.INSPECTION_TYPES.COMPLETE) then
                            vehicle:setBreakdownVisible(breakdownId, true)
                            breakdownsRevealed = true
                            table.insert(spec.pendingSelectedBreakdowns, breakdownId)
                        end
                    end
                end
            end
        end

    elseif serviceType == states.REPAIR then
        local steps = #spec.pendingRepairQueue
        if steps > 0 and spec.pendingProgressTotalTime > 0 then
            local targetStep = math.min(
                steps,
                math.floor((spec.pendingProgressElapsedTime / spec.pendingProgressTotalTime) * steps)
            )
            while spec.pendingProgressStepIndex < targetStep do
                spec.pendingProgressStepIndex = spec.pendingProgressStepIndex + 1
                local breakdownId = spec.pendingRepairQueue[spec.pendingProgressStepIndex]
                if breakdownId ~= nil and vehicle:getActiveBreakdowns()[breakdownId] ~= nil then
                    table.insert(spec.pendingSelectedBreakdowns, breakdownId)
                    local definition = ADS_Breakdowns.BreakdownRegistry[breakdownId]
                    local systemName = definition ~= nil and definition.system or nil
                    local systemKey = ADS_Utils.getSystemKey(AdvancedDamageSystem.SYSTEMS, systemName)
                    local systemData = systemKey ~= nil
                        and systemKey ~= ""
                        and spec.systems ~= nil
                        and spec.systems[systemKey]
                        or nil

                    if optionOne == AdvancedDamageSystem.REPAIR_TYPES.LOW then
                        local serviceScale = ADS_Config.CORE.DEFAULT_SERVICE_WEAR
                            / ADS_Config.CORE.BASE_SERVICE_WEAR
                        vehicle:suspendBreakdown(
                            breakdownId,
                            ADS_Config.CORE.REPEAT_BREAKDOWN_TIME
                                * serviceScale
                                * (math.random() + 0.5)
                        )
                    else
                        local stage = vehicle:getActiveBreakdowns()[breakdownId].stage
                        vehicle:removeBreakdown(breakdownId)
                        if systemData ~= nil then
                            markRepairStressReduction(spec, systemKey, optionOne)
                        else
                            log_dbg(string.format(
                                "Repair effect skipped: missing system mapping for breakdown '%s' (system='%s')",
                                tostring(breakdownId),
                                tostring(systemName)
                            ))
                        end

                        if optionTwo ~= AdvancedDamageSystem.PART_TYPES.PREMIUM then
                            local defectChance = config.PARTS_BREAKDOWN_CHANCES[optionTwoKey]
                            if math.random() < defectChance then
                                local serviceScale = ADS_Config.CORE.DEFAULT_SERVICE_WEAR
                                    / ADS_Config.CORE.BASE_SERVICE_WEAR
                                vehicle:addBreakdown(breakdownId, {
                                    stage = stage,
                                    isVisible = false,
                                    isSelectedForRepair = true,
                                    isActive = false,
                                    resumeTimer = ADS_Config.CORE.REPEAT_BREAKDOWN_TIME
                                        * serviceScale
                                        * (math.random() + 0.5),
                                    progressTimer = 0,
                                    source = ADS_Breakdowns.SOURCES.POOR_PARTS
                                })
                            end
                        end
                    end
                end
            end
        end

        if spec.pendingProgressTotalTime > 0 then
            local ratio = math.min(
                math.max(spec.pendingProgressElapsedTime / spec.pendingProgressTotalTime, 0),
                1
            )
            applyPendingRepairStressInterpolation(spec, ratio)
        end
        vehicle:updateConditionLevel()
    end

    if serviceType == states.MAINTENANCE
        and spec.pendingMaintenanceServiceStart ~= nil
        and spec.pendingMaintenanceServiceTarget ~= nil
        and spec.pendingProgressTotalTime > 0 then
        local ratio = math.min(
            math.max(spec.pendingProgressElapsedTime / spec.pendingProgressTotalTime, 0),
            1
        )
        local interpolatedService = spec.pendingMaintenanceServiceStart
            + (spec.pendingMaintenanceServiceTarget - spec.pendingMaintenanceServiceStart) * ratio
        spec.serviceLevel = math.max(spec.pendingMaintenanceServiceStart, interpolatedService)
        applyPendingPreventiveStressInterpolation(spec, ratio)
    elseif serviceType == states.OVERHAUL and spec.pendingProgressTotalTime > 0 then
        local ratio = math.min(
            math.max(spec.pendingProgressElapsedTime / spec.pendingProgressTotalTime, 0),
            1
        )
        local hasTargets = spec.pendingOverhaulSystemStart ~= nil
            and next(spec.pendingOverhaulSystemStart) ~= nil
            and spec.pendingOverhaulSystemTarget ~= nil
            and next(spec.pendingOverhaulSystemTarget) ~= nil

        if hasTargets then
            for systemKey, startCondition in pairs(spec.pendingOverhaulSystemStart) do
                local systemData = spec.systems[systemKey]
                local targetCondition = spec.pendingOverhaulSystemTarget[systemKey]
                if systemData ~= nil and targetCondition ~= nil then
                    local interpolatedCondition = startCondition
                        + (targetCondition - startCondition) * ratio
                    systemData.condition = math.max(startCondition, interpolatedCondition)
                end
            end
            applyPendingOverhaulStressInterpolation(spec, ratio)
            vehicle:updateConditionLevel()
        end
    end

    if (spec.maintenanceTimer or 0) <= 0 then
        spec.maintenanceTimer = 0
        if serviceType == states.MAINTENANCE
            and math.random() < config.PARTS_BREAKDOWN_CHANCES[optionTwoKey] then
            vehicle:addBreakdown("MAINTENANCE_WITH_POOR_QUALITY_CONSUMABLES", 1)
        end
        vehicle:completeService()
    end
end

-- ----------------------------------------------------------
--                    SERVICE COMPLETION
-- ----------------------------------------------------------

function M.completeService(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local states = AdvancedDamageSystem.STATUS
    local serviceType = spec.currentState
    local optionOne = spec.serviceOptionOne
    local optionTwo = spec.serviceOptionTwo
    local optionThree = spec.serviceOptionThree
    local isMobileWorkshop = spec.workshopType == AdvancedDamageSystem.WORKSHOP.MOBILE
    local selectedBreakdowns = ADS_Utils.shallowCopy(spec.pendingSelectedBreakdowns or {})
    local plannedRepairCandidateIds = {}

    if serviceType ~= states.INSPECTION then
        ADS_Electrical.rechargeBattery(vehicle)
    end

    if serviceType == states.MAINTENANCE and spec.pendingMaintenanceServiceTarget ~= nil then
        local maintenanceStart = spec.pendingMaintenanceServiceStart or spec.serviceLevel
        spec.serviceLevel = math.max(maintenanceStart, spec.pendingMaintenanceServiceTarget)
        for systemKey, targetStress in pairs(spec.pendingPreventiveSystemStressTarget or {}) do
            local systemData = spec.systems[systemKey]
            if systemData ~= nil then
                systemData.stress = math.max(tonumber(targetStress) or 0, 0)
            end
        end
    end

    if serviceType == states.OVERHAUL then
        local hasTargets = spec.pendingOverhaulSystemTarget ~= nil
            and next(spec.pendingOverhaulSystemTarget) ~= nil
        if hasTargets then
            for systemKey, targetCondition in pairs(spec.pendingOverhaulSystemTarget) do
                local systemData = spec.systems[systemKey]
                if systemData ~= nil then
                    systemData.condition = math.clamp(
                        tonumber(targetCondition) or systemData.condition or 1,
                        0.001,
                        1
                    )
                    systemData.stress = 0
                end
            end
            vehicle:updateConditionLevel()
        end

        if optionOne ~= AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL then
            spec.serviceLevel = 1
        end

        local idsToRepair = {}
        for id, _ in pairs(spec.activeBreakdowns) do
            local definition = ADS_Breakdowns.BreakdownRegistry[id]
            if definition ~= nil
                and definition.isSelectable
                and (optionOne ~= AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL
                    or optionTwo == definition.system) then
                table.insert(idsToRepair, id)
            end
        end

        selectedBreakdowns = idsToRepair
        if #idsToRepair > 0 then
            vehicle:removeBreakdown(table.unpack(idsToRepair))
        end
    elseif serviceType == states.REPAIR then
        for systemKey, targetStress in pairs(spec.pendingRepairSystemStressTarget or {}) do
            local systemData = spec.systems[systemKey]
            if systemData ~= nil then
                systemData.stress = math.max(tonumber(targetStress) or 0, 0)
            end
        end
        vehicle:updateConditionLevel()

        if optionThree == true then
            spec.plannedState = states.MAINTENANCE
        end
    end

    if serviceType == states.INSPECTION or serviceType == states.MAINTENANCE then
        local needRepair = #selectedBreakdowns > 0
        for _, breakdownId in ipairs(selectedBreakdowns) do
            table.insert(plannedRepairCandidateIds, breakdownId)
        end

        for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if breakdown.isVisible and breakdown.isSelectedForRepair then
                needRepair = true
                table.insert(plannedRepairCandidateIds, breakdownId)
            end
        end

        if optionThree and needRepair then
            for _, breakdownId in ipairs(plannedRepairCandidateIds) do
                local breakdown = vehicle:getActiveBreakdowns()[breakdownId]
                if breakdown ~= nil and breakdown.isVisible then
                    vehicle:setBreakdownSelectedForRepair(breakdownId, true)
                end
            end
            spec.plannedState = states.REPAIR
        end
    end

    spec.pendingSelectedBreakdowns = selectedBreakdowns
    vehicle:recalculateAndApplyEffects()
    vehicle:addEntryToMaintenanceLog(
        serviceType,
        optionOne,
        optionTwo,
        optionThree,
        spec.pendingServicePrice,
        true
    )

    local lastEntry = spec.maintenanceLog ~= nil and spec.maintenanceLog[#spec.maintenanceLog] or nil
    if lastEntry ~= nil then
        lastEntry.isVisible = true
    end

    if vehicle.spec_enterable ~= nil and vehicle.spec_enterable.setIsTabbable ~= nil then
        vehicle.spec_enterable:setIsTabbable(true)
    end

    if serviceType ~= states.INSPECTION then
        if not isMobileWorkshop then
            vehicle:setDirtAmount(0)
        end
        ADS_Consumptables.restoreAfterService(vehicle)
    end

    if serviceType == states.OVERHAUL and optionThree == true then
        resetVehicleRepaintWear(vehicle)
    end

    if serviceType == states.REPAIR
        or (serviceType == states.OVERHAUL
            and spec.pendingSelectedBreakdowns.CVT_ADDON_MALFUNCTION ~= nil) then
        local transmission = spec.systems.transmission
        if transmission.stress > 0.25 then
            transmission.stress = 0.25
        end
    end

    local completionText = vehicle:getFullName()
        .. ": "
        .. g_i18n:getText(serviceType)
        .. " "
        .. g_i18n:getText("ads_spec_maintenance_complete_notification")

    if serviceType == states.INSPECTION or serviceType == states.MAINTENANCE then
        local visibleBreakdownCount = 0
        for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            if breakdown.isVisible then
                visibleBreakdownCount = visibleBreakdownCount + 1
            end
        end

        if visibleBreakdownCount == 0 then
            completionText = completionText
                .. ". "
                .. g_i18n:getText("ads_spec_inspection_no_issues_detected_notification")
        else
            completionText = completionText
                .. ". "
                .. string.format(
                    g_i18n:getText("ads_spec_inspection_issues_detected_notification"),
                    visibleBreakdownCount
                )
        end
    end

    if g_currentMission.hud ~= nil
        and g_currentMission.hud.addSideNotification ~= nil
        and vehicle:getOwnerFarmId() == g_currentMission:getFarmId() then
        g_currentMission.hud:addSideNotification({ 1, 1, 1, 1 }, completionText)
    end

    if g_currentMission:getFarmId() == vehicle.ownerFarmId
        and ADS_Main.samples ~= nil
        and ADS_Main.samples.maintenanceCompleted2D ~= nil then
        g_soundManager:playSample(ADS_Main.samples.maintenanceCompleted2D)
    end

    if vehicle.isServer and lastEntry ~= nil then
        ADS_LogEntrySyncEvent.sendToClients(vehicle, lastEntry)
    end

    spec.maintenanceTimer = 0
    M.resetPendingState(spec)
    spec.serviceOptionOne = nil
    spec.serviceOptionTwo = nil
    spec.serviceOptionThree = false

    if vehicle.isServer and spec.adsDirtyFlag_state ~= nil then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_state)
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_serviceProgress)
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_serviceContext)
    end

    if spec.plannedState ~= states.READY then
        local nextServiceType = spec.plannedState
        spec.plannedState = states.READY
        spec.currentState = states.READY
        local nextOptionOne
        local nextOptionTwo

        if nextServiceType == states.REPAIR then
            nextOptionOne = AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
            nextOptionTwo = AdvancedDamageSystem.PART_TYPES.OEM
        elseif nextServiceType == states.MAINTENANCE then
            nextOptionOne = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD
            nextOptionTwo = AdvancedDamageSystem.PART_TYPES.OEM
        end

        if nextServiceType == states.REPAIR then
            local repairQueueCount = 0
            for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns()) do
                if isBreakdownSelectedForPlayerRepair(
                    breakdownId,
                    breakdown,
                    AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
                ) then
                    repairQueueCount = repairQueueCount + 1
                end
            end

            if repairQueueCount == 0 then
                ADS_VehicleChangeStatusEvent.send(vehicle, completionText)
                return
            end
        end

        local nextPrice = vehicle:getServicePrice(
            nextServiceType,
            nextOptionOne,
            nextOptionTwo,
            false
        )

        if g_currentMission:getMoney() >= nextPrice then
            vehicle:initService(
                nextServiceType,
                spec.workshopType,
                nextOptionOne,
                nextOptionTwo,
                false
            )
            local started = spec.currentState == nextServiceType
                and (spec.maintenanceTimer or 0) > 0

            if started then
                if nextPrice > 0 then
                    g_currentMission:addMoney(
                        -nextPrice,
                        vehicle:getOwnerFarmId(),
                        MoneyType.VEHICLE_RUNNING_COSTS,
                        true,
                        true
                    )
                end
                local nextServiceText = string.format(
                    "%s: %s",
                    vehicle:getFullName(),
                    string.format(
                        g_i18n:getText("ads_spec_next_planned_service_notification"),
                        g_i18n:getText(nextServiceType)
                    )
                )
                if g_currentMission.hud ~= nil
                    and g_currentMission.hud.addSideNotification ~= nil
                    and vehicle:getOwnerFarmId() == g_currentMission:getFarmId() then
                    g_currentMission.hud:addSideNotification({ 1, 1, 1, 1 }, nextServiceText)
                end
            end
            ADS_VehicleChangeStatusEvent.send(vehicle, completionText)
        else
            local notEnoughMoneyText = string.format(
                "%s: %s",
                vehicle:getFullName(),
                string.format(
                    g_i18n:getText("ads_spec_next_planned_service_not_enouth_money_notification"),
                    g_i18n:getText(nextServiceType)
                )
            )
            if g_currentMission.hud ~= nil
                and g_currentMission.hud.addSideNotification ~= nil
                and vehicle:getOwnerFarmId() == g_currentMission:getFarmId() then
                g_currentMission.hud:addSideNotification({ 1, 1, 1, 1 }, notEnoughMoneyText)
            end
            ADS_VehicleChangeStatusEvent.send(vehicle, completionText)
        end
    else
        spec.currentState = states.READY
        ADS_VehicleChangeStatusEvent.send(vehicle, completionText)
    end
end

-- ----------------------------------------------------------
--                   SERVICE CANCELLATION
-- ----------------------------------------------------------

function M.cancelService(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local states = AdvancedDamageSystem.STATUS
    local serviceType = spec.currentState
    if serviceType == states.READY then
        return
    end

    local optionOne = spec.serviceOptionOne
    local optionTwo = spec.serviceOptionTwo
    local optionThree = spec.serviceOptionThree
    spec.pendingSelectedBreakdowns = ADS_Utils.shallowCopy(spec.pendingSelectedBreakdowns or {})
    vehicle:recalculateAndApplyEffects()
    vehicle:addEntryToMaintenanceLog(
        serviceType,
        optionOne,
        optionTwo,
        optionThree,
        spec.pendingServicePrice,
        false
    )

    local lastEntry = spec.maintenanceLog ~= nil and spec.maintenanceLog[#spec.maintenanceLog] or nil
    if lastEntry ~= nil then
        lastEntry.isVisible = true
    end

    if vehicle.spec_enterable ~= nil and vehicle.spec_enterable.setIsTabbable ~= nil then
        vehicle.spec_enterable:setIsTabbable(true)
    end

    local cancelText = string.format(
        "%s: %s %s",
        vehicle:getFullName(),
        g_i18n:getText(serviceType),
        g_i18n:getText("ads_spec_maintenance_cancelled_notification")
    )

    if g_currentMission.hud ~= nil
        and g_currentMission.hud.addSideNotification ~= nil
        and vehicle:getOwnerFarmId() == g_currentMission:getFarmId() then
        g_currentMission.hud:addSideNotification({ 1, 1, 1, 1 }, cancelText)
    end

    if vehicle.isServer and lastEntry ~= nil then
        ADS_LogEntrySyncEvent.sendToClients(vehicle, lastEntry)
    end

    spec.maintenanceTimer = 0
    spec.plannedState = states.READY
    spec.currentState = states.READY
    M.resetPendingState(spec)
    spec.serviceOptionOne = nil
    spec.serviceOptionTwo = nil
    spec.serviceOptionThree = false

    if vehicle.isServer and spec.adsDirtyFlag_state ~= nil then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_state)
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_serviceProgress)
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_serviceContext)
    end

    ADS_VehicleChangeStatusEvent.send(vehicle, cancelText)
end

-- ==========================================================
--                      MAINTENANCE LOG
-- ==========================================================

-- ----------------------------------------------------------
--                      ADDING ENTRIES
-- ----------------------------------------------------------

function M.addEntryToMaintenanceLog(vehicle, serviceType, optionOne, optionTwo, optionThree, price, isCompleted)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local environment = g_currentMission.environment
    local realHours = (spec.realOperatingTime or 0) / (60 * 60 * 1000)
    if realHours <= 0 then
        realHours = vehicle:getFormattedOperatingTime() or 0
    end

    local entry = {
        id = #(spec.maintenanceLog or {}) + 1,
        type = serviceType,
        price = price ~= nil
            and price
            or vehicle:getServicePrice(serviceType, optionOne, optionTwo, optionThree),
        location = spec.workshopType,
        date = {
            day = environment.currentDayInPeriod or 1,
            month = environment.currentPeriod,
            year = environment.currentYear
        },
        optionOne = optionOne,
        optionTwo = optionTwo or "NONE",
        optionThree = optionThree,
        isVisible = false,
        isCompleted = isCompleted ~= false,
        isLegacyEntry = false,
        conditionData = {
            year = spec.year,
            operatingHours = realHours,
            age = vehicle.age or 0,
            condition = vehicle:getConditionLevel(),
            service = vehicle:getServiceLevel(),
            systems = ADS_Utils.createSystemsSnapshot(spec.systems),
            batterySoc = tonumber(spec.batterySoc) or 1,
            activeBreakdowns = ADS_Utils.deepCopy(vehicle:getActiveBreakdowns()),
            selectedBreakdowns = ADS_Utils.shallowCopy(spec.pendingSelectedBreakdowns or {}),
            activeEffects = ADS_Utils.shallowCopy(spec.activeEffects),
            activeIndicators = ADS_Utils.shallowCopy(spec.activeIndicators),
            reliability = spec.reliability,
            maintainability = spec.maintainability
        }
    }

    table.insert(spec.maintenanceLog, entry)
    spec.lastLogEntry = entry
end

-- ==========================================================
--                         QUERIES
-- ==========================================================

-- ----------------------------------------------------------
--                       SERVICE STATE
-- ----------------------------------------------------------

function M.isUnderService(vehicle)
    return vehicle.spec_AdvancedDamageSystem.currentState ~= AdvancedDamageSystem.STATUS.READY
end

function M.getCurrentStatus(vehicle)
    return vehicle.spec_AdvancedDamageSystem.currentState
end

function M.setNewStatus(vehicle, status)
    vehicle.spec_AdvancedDamageSystem.currentState = status
    ADS_VehicleChangeStatusEvent.send(vehicle)
end

-- ----------------------------------------------------------
--                        REPORT DATA
-- ----------------------------------------------------------

function M.getIsLogEntryHasReport(entry)
    local isVisible = ADS_Utils.normalizeBoolValue(entry.isVisible, true)
    local isCompleted = ADS_Utils.normalizeBoolValue(entry.isCompleted, true)
    local isLegacyEntry = ADS_Utils.normalizeBoolValue(entry.isLegacyEntry, false)
    return entry.type ~= AdvancedDamageSystem.STATUS.REPAIR
        and entry.optionOne ~= AdvancedDamageSystem.INSPECTION_TYPES.VISUAL
        and entry.optionOne ~= "NONE"
        and isCompleted
        and not isLegacyEntry
end

function M.getIsCompleteReport(entry)
    return entry.optionOne == AdvancedDamageSystem.INSPECTION_TYPES.COMPLETE
        or entry.type == AdvancedDamageSystem.STATUS.OVERHAUL
end

-- ----------------------------------------------------------
--                       SERVICE HISTORY
-- ----------------------------------------------------------

function M.getLastInspectedCondition(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local maintenanceLog = spec.maintenanceLog
    for i = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[i]
        if M.getIsLogEntryHasReport(entry) then
            return entry.conditionData.condition, M.getIsCompleteReport(entry)
        end
    end
    return 1
end

function M.getLastInspectedService(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local maintenanceLog = spec.maintenanceLog
    for i = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[i]
        if M.getIsLogEntryHasReport(entry) then
            return entry.conditionData.service, M.getIsCompleteReport(entry)
        end
    end
    return 1
end

function M.getLastInspectionDate(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local maintenanceLog = spec.maintenanceLog
    for i = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[i]
        if M.getIsLogEntryHasReport(entry) then
            return entry.date
        end
    end
end

function M.getLastMaintenanceDate(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local maintenanceLog = spec.maintenanceLog
    for i = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[i]
        if entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE
            or entry.type == AdvancedDamageSystem.STATUS.OVERHAUL then
            return entry.date
        end
    end
end

function M.getLastInspectionOperatingHours(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local maintenanceLog = spec.maintenanceLog
    for i = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[i]
        if M.getIsLogEntryHasReport(entry) then
            return entry.conditionData.operatingHours
        end
    end
    return 0
end

function M.getLastMaintenanceOperatingHours(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local maintenanceLog = spec.maintenanceLog
    for i = #maintenanceLog, 1, -1 do
        local entry = maintenanceLog[i]
        if entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE
            or entry.type == AdvancedDamageSystem.STATUS.OVERHAUL then
            return entry.conditionData.operatingHours
        end
    end
    return 0
end

function M.getMaintenanceInterval(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return 0
    end
    local lastMaintenanceType = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD

    for i = #(spec.maintenanceLog or {}), 1, -1 do
        local entry = spec.maintenanceLog[i]
        if entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE then
            lastMaintenanceType = entry.optionOne
            break
        end
    end

    local maintenanceKey = ADS_Utils.getNameByValue(
        AdvancedDamageSystem.MAINTENANCE_TYPES,
        lastMaintenanceType
    )
    local restoreCoefficient = ADS_Config.MAINTENANCE.MAINTENANCE_SERVICE_RESTORE_MULTIPLIERS[maintenanceKey]
    local gameTimeCoefficient = 1
    if g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ingameTimeOperatingHours"] then
        gameTimeCoefficient = getSafeMissionTimeScale()
    end

    return spec.baseServiceLevel
        * restoreCoefficient
        / ADS_Config.CORE.BASE_SERVICE_WEAR
        / 2
        * spec.reliability
        * gameTimeCoefficient
end

function M.getHoursSinceLastMaintenance(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return 0
    end
    local gameTimeCoefficient = 1
    if g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ingameTimeOperatingHours"] then
        gameTimeCoefficient = getSafeMissionTimeScale()
    end

    for i = #(spec.maintenanceLog or {}), 1, -1 do
        local entry = spec.maintenanceLog[i]
        local isMaintenance = entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE
        local isFullOverhaul = entry.type == AdvancedDamageSystem.STATUS.OVERHAUL
            and entry.optionOne ~= AdvancedDamageSystem.OVERHAUL_TYPES.PARTIAL

        if isMaintenance or isFullOverhaul then
            return math.max(
                ((spec.realOperatingTime / (60 * 60 * 1000))
                    - (entry.conditionData.operatingHours or 0))
                    * gameTimeCoefficient,
                0
            )
        elseif entry.id == 1 then
            local serviceLevelAtStart = entry.conditionData.service or 0
            local serviceHoursAtInspection = entry.conditionData.operatingHours or 0
            local maintenanceStartRealHours = serviceHoursAtInspection
                - (spec.baseServiceLevel - serviceLevelAtStart)
                / (ADS_Config.CORE.BASE_SERVICE_WEAR / spec.reliability)
            local currentRealHours = (spec.realOperatingTime or 0) / (60 * 60 * 1000)
            return math.max(
                (currentRealHours - maintenanceStartRealHours) * gameTimeCoefficient,
                0
            )
        end
    end

    return 0
end

function M.getLastServiceOptions(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return AdvancedDamageSystem.INSPECTION_TYPES.STANDARD, "NONE", false
    end

    local maintenanceLog = spec.maintenanceLog
    local lastEntry = maintenanceLog[#maintenanceLog]
    return lastEntry.optionOne, lastEntry.optionTwo, lastEntry.optionThree
end

function M.getOverhaulPerformedCount(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.maintenanceLog == nil or #spec.maintenanceLog == 0 then
        return 0
    end
    local count = 0
    for _, entry in ipairs(spec.maintenanceLog) do
        if entry.type == AdvancedDamageSystem.STATUS.OVERHAUL then
            count = count + 1
        end
    end
    return count
end

-- ==========================================================
--                      CONSOLE COMMANDS
-- ==========================================================

function M.consoleSetService(commands, rawArgs)
    if not g_currentMission:getIsServer() then
        local vehicle = commands:getTargetVehicle()
        if vehicle ~= nil then
            ADS_ConsoleCommandEvent.sendToServer("setService", rawArgs, nil, vehicle)
        end
        return
    end

    local args = parseArguments(rawArgs)
    local vehicle = commands:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local value = 1
    if args[1] ~= nil then
        value = tonumber(args[1])
        if value == nil or value < 0 or value > 1 then
            print("ADS Error: Invalid value. Please provide a number between 0.0 and 1.0.")
            return
        end
    end

    spec.serviceLevel = value
    local interval = vehicle:getMaintenanceInterval()
    local currentHours = spec.realOperatingTime / (60 * 60 * 1000)
        or vehicle:getFormattedOperatingTime()
        or 0
    local expiredThreshold = math.clamp(
        tonumber(ADS_Config.CORE.SERVICE_EXPIRED_THRESHOLD) or 0.5,
        0,
        0.9999
    )
    local activeServiceRange = math.max(1 - expiredThreshold, 0.0001)
    local hoursSinceService = ((1 - value) / activeServiceRange) * interval
    local targetOperatingHours = currentHours - hoursSinceService
    local found = false

    for i = #spec.maintenanceLog, 1, -1 do
        local entry = spec.maintenanceLog[i]
        if entry.type == AdvancedDamageSystem.STATUS.MAINTENANCE or entry.id == 1 then
            entry.conditionData.operatingHours = targetOperatingHours
            entry.conditionData.service = value
            if vehicle.isServer then
                ADS_LogEntrySyncEvent.sendToClients(vehicle, entry)
            end
            found = true
            break
        end
    end

    if not found and vehicle.isServer then
        vehicle:addEntryToMaintenanceLog(
            AdvancedDamageSystem.STATUS.INSPECTION,
            AdvancedDamageSystem.INSPECTION_TYPES.STANDARD,
            "NONE",
            false,
            0
        )
        local entry = spec.maintenanceLog[#spec.maintenanceLog]
        if entry ~= nil then
            entry.conditionData.operatingHours = targetOperatingHours
            entry.conditionData.service = value
            entry.isVisible = false
        end
    end

    print(string.format(
        "ADS: Set Service level for '%s' to %.2f.",
        vehicle:getFullName(),
        value
    ))
end

function M.consoleStartService(commands, rawArgs, rawArgTwo)
    if not g_currentMission:getIsServer() then
        local vehicle = commands:getTargetVehicle()
        if vehicle ~= nil then
            ADS_ConsoleCommandEvent.sendToServer("startMaintance", rawArgs, rawArgTwo, vehicle)
        end
        return
    end

    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = commands:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.currentState ~= AdvancedDamageSystem.STATUS.READY then
        print(string.format(
            "ADS Error: Vehicle '%s' is already under service (%s).",
            vehicle:getFullName(),
            spec.currentState
        ))
        return
    end

    if args[1] == nil then
        print("ADS Error: Missing argument. Usage: ads_startService <type> [count]")
        print("Available types: inspection, maintenance, repair, overhaul")
        return
    end

    local serviceType = string.lower(args[1])
    local isValidType = false
    for stateName, state in pairs(AdvancedDamageSystem.STATUS) do
        if string.lower(stateName) == serviceType then
            isValidType = true
            serviceType = state
            break
        end
    end

    if not isValidType or serviceType == AdvancedDamageSystem.STATUS.READY then
        print("ADS Error: Invalid maintenance type '" .. serviceType .. "'")
        print("Available types: inspection, maintenance, repair, overhaul")
        return
    end

    local breakdownCount = tonumber(args[2]) or 1
    local optionOne
    local optionTwo

    if serviceType == AdvancedDamageSystem.STATUS.INSPECTION then
        optionOne = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD
        optionTwo = "NONE"
    elseif serviceType == AdvancedDamageSystem.STATUS.MAINTENANCE then
        optionOne = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD
        optionTwo = AdvancedDamageSystem.PART_TYPES.OEM
    elseif serviceType == AdvancedDamageSystem.STATUS.REPAIR then
        optionOne = AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
        optionTwo = AdvancedDamageSystem.PART_TYPES.OEM
        local visibleRepairableCount = 0
        local selectedCount = 0

        for _, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            local isRepairable = breakdown ~= nil and breakdown.isVisible == true
            if isRepairable then
                visibleRepairableCount = visibleRepairableCount + 1
            end

            if selectedCount < breakdownCount and isRepairable then
                vehicle:setBreakdownSelectedForRepair(breakdownId, true)
                selectedCount = selectedCount + 1
            else
                vehicle:setBreakdownSelectedForRepair(breakdownId, false)
            end
        end

        if visibleRepairableCount == 0 then
            print(string.format(
                "ADS Error: Vehicle '%s' has no visible breakdowns for repair.",
                vehicle:getFullName()
            ))
            return
        end

        if selectedCount == 0 then
            print(string.format(
                "ADS Error: No breakdowns selected for repair on '%s'.",
                vehicle:getFullName()
            ))
            return
        end
    elseif serviceType == AdvancedDamageSystem.STATUS.OVERHAUL then
        optionOne = AdvancedDamageSystem.OVERHAUL_TYPES.STANDARD
        optionTwo = "NONE"
    end

    vehicle:initService(
        serviceType,
        AdvancedDamageSystem.WORKSHOP.OWN,
        optionOne,
        optionTwo,
        false
    )

    if spec.currentState == serviceType and (spec.maintenanceTimer or 0) > 0 then
        local finishTime, days = vehicle:getServiceFinishTime()
        print(string.format(
            "ADS: Started '%s' for '%s'. Remaining time: %.1f sec. Finishes in %d day(s) at %.2f.",
            serviceType,
            vehicle:getFullName(),
            spec.maintenanceTimer / 1000,
            days or 0,
            finishTime or 0
        ))
    else
        print(string.format(
            "ADS Error: Failed to start '%s' for '%s'.",
            serviceType,
            vehicle:getFullName()
        ))
    end
end

function M.consoleFinishService(commands)
    if not g_currentMission:getIsServer() then
        local vehicle = commands:getTargetVehicle()
        if vehicle ~= nil then
            ADS_ConsoleCommandEvent.sendToServer("finishMaintance", nil, nil, vehicle)
        end
        return
    end

    local vehicle = commands:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local currentState = vehicle.spec_AdvancedDamageSystem.currentState
    if currentState == AdvancedDamageSystem.STATUS.READY then
        print(string.format(
            "ADS: Vehicle '%s' is not under service.",
            vehicle:getFullName()
        ))
        return
    end

    if not M.forceFinishService(vehicle) then
        print(string.format(
            "ADS Error: Failed to force-finish service for '%s'.",
            vehicle:getFullName()
        ))
        return
    end

    print(string.format(
        "ADS: Service '%s' force-finished for '%s'.",
        currentState,
        vehicle:getFullName()
    ))
end

function M.consoleGetServiceState(commands)
    local vehicle = commands:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local progressPercent = 0
    if (spec.pendingProgressTotalTime or 0) > 0 then
        progressPercent = math.floor(math.clamp(
            (spec.pendingProgressElapsedTime or 0) / spec.pendingProgressTotalTime,
            0,
            1
        ) * 100)
    end

    local selectedForRepairCount = 0
    local activeBreakdownCount = 0
    for _, breakdown in pairs(spec.activeBreakdowns or {}) do
        activeBreakdownCount = activeBreakdownCount + 1
        if breakdown ~= nil and breakdown.isSelectedForRepair then
            selectedForRepairCount = selectedForRepairCount + 1
        end
    end

    local overhaulSystemCount = 0
    for _, _ in pairs(spec.pendingOverhaulSystemTarget or {}) do
        overhaulSystemCount = overhaulSystemCount + 1
    end

    print("--- ADS Service State ---")
    print(string.format("Vehicle: %s", vehicle:getFullName()))
    print(string.format(
        "State: current=%s planned=%s workshop=%s",
        tostring(spec.currentState),
        tostring(spec.plannedState),
        tostring(spec.workshopType)
    ))
    print(string.format(
        "Timer: maintenanceTimer=%.0fms elapsed=%.0fms total=%.0fms progress=%d%% stepIndex=%d",
        spec.maintenanceTimer or 0,
        spec.pendingProgressElapsedTime or 0,
        spec.pendingProgressTotalTime or 0,
        progressPercent,
        spec.pendingProgressStepIndex or 0
    ))
    print(string.format(
        "Options: optionOne=%s optionTwo=%s optionThree=%s price=%s",
        tostring(spec.serviceOptionOne),
        tostring(spec.serviceOptionTwo),
        tostring(spec.serviceOptionThree),
        tostring(spec.pendingServicePrice)
    ))
    print(string.format(
        "Targets: serviceStart=%s serviceTarget=%s overhaulSystems=%d",
        tostring(spec.pendingMaintenanceServiceStart),
        tostring(spec.pendingMaintenanceServiceTarget),
        overhaulSystemCount
    ))
    print(string.format(
        "Levels: service=%.4f condition=%.4f",
        spec.serviceLevel or 0,
        spec.conditionLevel or 0
    ))
    print(string.format(
        "Queues: selected=%d inspection=%d repair=%d",
        #(spec.pendingSelectedBreakdowns or {}),
        #(spec.pendingInspectionQueue or {}),
        #(spec.pendingRepairQueue or {})
    ))
    print(string.format(
        "Breakdowns: active=%d selectedForRepair=%d",
        activeBreakdownCount,
        selectedForRepairCount
    ))

    if #(spec.pendingSelectedBreakdowns or {}) > 0 then
        print("pendingSelectedBreakdowns: " .. table.concat(spec.pendingSelectedBreakdowns, ", "))
    end
    if #(spec.pendingInspectionQueue or {}) > 0 then
        print("pendingInspectionQueue: " .. table.concat(spec.pendingInspectionQueue, ", "))
    end
    if #(spec.pendingRepairQueue or {}) > 0 then
        print("pendingRepairQueue: " .. table.concat(spec.pendingRepairQueue, ", "))
    end
end

function M.consoleShowServiceLog(commands, rawArgs)
    local vehicle = commands:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local maintenanceLog = vehicle.spec_AdvancedDamageSystem.maintenanceLog or {}
    local args = parseArguments(rawArgs)
    if #maintenanceLog == 0 then
        print("ADS: Service log is empty.")
        return
    end

    local function formatDate(date)
        if date == nil then
            return "n/a"
        end
        return string.format("%02d/%02d/%04d", date.day or 0, date.month or 0, date.year or 0)
    end

    local function formatList(value)
        if value == nil or #value == 0 then
            return "-"
        end
        return table.concat(value, ", ")
    end

    local function printLogEntry(index, entry, verbose)
        local condition = entry.conditionData or {}
        local selectedBreakdowns = condition.selectedBreakdowns or {}
        local activeBreakdownCount = 0
        for _, _ in pairs(condition.activeBreakdowns or {}) do
            activeBreakdownCount = activeBreakdownCount + 1
        end

        print(string.format(
            "[%d] id=%s type=%s date=%s price=%s visible=%s completed=%s",
            index,
            tostring(entry.id),
            tostring(entry.type),
            formatDate(entry.date),
            tostring(entry.price),
            tostring(entry.isVisible),
            tostring(entry.isCompleted ~= false)
        ))
        print(string.format(
            "    options: one=%s two=%s three=%s location=%s",
            tostring(entry.optionOne),
            tostring(entry.optionTwo),
            tostring(entry.optionThree),
            tostring(entry.location)
        ))

        if verbose then
            print(string.format(
                "    conditionData: year=%s opHours=%s age=%s condition=%s service=%s reliability=%s maintainability=%s",
                tostring(condition.year),
                tostring(condition.operatingHours),
                tostring(condition.age),
                tostring(condition.condition),
                tostring(condition.service),
                tostring(condition.reliability),
                tostring(condition.maintainability)
            ))
            local systemsCount = 0
            for _, _ in pairs(condition.systems or {}) do
                systemsCount = systemsCount + 1
            end
            print(string.format(
                "    conditionData: batterySoc=%s systems=%d",
                tostring(condition.batterySoc),
                systemsCount
            ))
            print(string.format(
                "    conditionData: activeBreakdowns=%d selectedBreakdowns=%d",
                activeBreakdownCount,
                #selectedBreakdowns
            ))
            print("    selectedBreakdowns: " .. formatList(selectedBreakdowns))
        end
    end

    if args[1] ~= nil then
        local index = tonumber(args[1])
        if index == nil or index < 1 or index > #maintenanceLog then
            print(string.format(
                "ADS Error: Invalid log index '%s'. Valid range: 1..%d",
                tostring(args[1]),
                #maintenanceLog
            ))
            return
        end

        print(string.format(
            "--- ADS Service Log Entry %d/%d ---",
            index,
            #maintenanceLog
        ))
        printLogEntry(index, maintenanceLog[index], true)
        return
    end

    print(string.format("--- ADS Service Log (%d entries) ---", #maintenanceLog))
    for index, entry in ipairs(maintenanceLog) do
        printLogEntry(index, entry, false)
    end
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                    VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "initService", M.initService)
    SpecializationUtil.registerFunction(vehicleType, "processService", M.processService)
    SpecializationUtil.registerFunction(vehicleType, "completeService", M.completeService)
    SpecializationUtil.registerFunction(vehicleType, "cancelService", M.cancelService)
    SpecializationUtil.registerFunction(vehicleType, "isUnderService", M.isUnderService)
    SpecializationUtil.registerFunction(vehicleType, "getCurrentStatus", M.getCurrentStatus)
    SpecializationUtil.registerFunction(vehicleType, "isWarrantyRepairCovered", M.isWarrantyRepairCovered)
    SpecializationUtil.registerFunction(vehicleType, "getServicePrice", M.getServicePrice)
    SpecializationUtil.registerFunction(vehicleType, "getServiceDuration", M.getServiceDuration)
    SpecializationUtil.registerFunction(vehicleType, "getServiceFinishTime", M.getServiceFinishTime)
    SpecializationUtil.registerFunction(vehicleType, "getBreakdownRepairPrice", M.getBreakdownRepairPrice)
    SpecializationUtil.registerFunction(vehicleType, "addEntryToMaintenanceLog", M.addEntryToMaintenanceLog)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectedCondition", M.getLastInspectedCondition)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectedService", M.getLastInspectedService)
    SpecializationUtil.registerFunction(vehicleType, "getLastInspectionDate", M.getLastInspectionDate)
    SpecializationUtil.registerFunction(vehicleType, "getLastMaintenanceDate", M.getLastMaintenanceDate)
    SpecializationUtil.registerFunction(vehicleType, "getMaintenanceInterval", M.getMaintenanceInterval)
    SpecializationUtil.registerFunction(vehicleType, "getHoursSinceLastMaintenance", M.getHoursSinceLastMaintenance)
    SpecializationUtil.registerFunction(vehicleType, "getLastServiceOptions", M.getLastServiceOptions)
    SpecializationUtil.registerFunction(vehicleType, "getOverhaulPerformedCount", M.getOverhaulPerformedCount)
end

-- ----------------------------------------------------------
--                    CONSOLE COMMANDS
-- ----------------------------------------------------------

function M.registerConsoleCommands(commands)
    commands.setService = M.consoleSetService
    commands.startMaintance = M.consoleStartService
    commands.finishMaintance = M.consoleFinishService
    commands.getServiceState = M.consoleGetServiceState
    commands.showServiceLog = M.consoleShowServiceLog

    addConsoleCommand(
        "ads_setService",
        "Sets vehicle service. Usage: ads_setService [0.0-1.0]",
        "setService",
        commands
    )
    addConsoleCommand(
        "ads_startService",
        "Starts service. Usage: ads_startService <type> [count]",
        "startMaintance",
        commands
    )
    addConsoleCommand(
        "ads_finishService",
        "Instantly finishes current service.",
        "finishMaintance",
        commands
    )
    addConsoleCommand(
        "ads_getServiceState",
        "Prints current service/workshop state variables.",
        "getServiceState",
        commands
    )
    addConsoleCommand(
        "ads_showServiceLog",
        "Shows service log. Usage: ads_showServiceLog [index]",
        "showServiceLog",
        commands
    )
end

-- ----------------------------------------------------------
--                  COMPATIBILITY ALIASES
-- ----------------------------------------------------------

function M.installCompatibilityAliases()
    AdvancedDamageSystem.initService = M.initService
    AdvancedDamageSystem.processService = M.processService
    AdvancedDamageSystem.completeService = M.completeService
    AdvancedDamageSystem.cancelService = M.cancelService
    AdvancedDamageSystem.isUnderService = M.isUnderService
    AdvancedDamageSystem.getCurrentStatus = M.getCurrentStatus
    AdvancedDamageSystem.raiseServiceLifecycleDirtyFlags = M.raiseLifecycleDirtyFlags
    AdvancedDamageSystem.forceFinishService = M.forceFinishService
    AdvancedDamageSystem.setNewStatus = M.setNewStatus
    AdvancedDamageSystem.getIsLogEntryHasReport = M.getIsLogEntryHasReport
    AdvancedDamageSystem.getIsCompleteReport = M.getIsCompleteReport
    AdvancedDamageSystem.addEntryToMaintenanceLog = M.addEntryToMaintenanceLog
    AdvancedDamageSystem.getLastInspectedCondition = M.getLastInspectedCondition
    AdvancedDamageSystem.getLastInspectedService = M.getLastInspectedService
    AdvancedDamageSystem.getLastInspectionDate = M.getLastInspectionDate
    AdvancedDamageSystem.getLastMaintenanceDate = M.getLastMaintenanceDate
    AdvancedDamageSystem.getLastInspectionOperatingHours = M.getLastInspectionOperatingHours
    AdvancedDamageSystem.getLastMaintenanceOperatingHours = M.getLastMaintenanceOperatingHours
    AdvancedDamageSystem.getMaintenanceInterval = M.getMaintenanceInterval
    AdvancedDamageSystem.getHoursSinceLastMaintenance = M.getHoursSinceLastMaintenance
    AdvancedDamageSystem.getLastServiceOptions = M.getLastServiceOptions
    AdvancedDamageSystem.getOverhaulPerformedCount = M.getOverhaulPerformedCount
    AdvancedDamageSystem.isWarrantyRepairCovered = M.isWarrantyRepairCovered
    AdvancedDamageSystem.getServicePrice = M.getServicePrice
    AdvancedDamageSystem.getBreakdownRepairPrice = M.getBreakdownRepairPrice
    AdvancedDamageSystem.getServiceDuration = M.getServiceDuration
    AdvancedDamageSystem.getServiceFinishTime = M.getServiceFinishTime
end
