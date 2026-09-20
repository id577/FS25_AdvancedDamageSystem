ADS_ReportDialog = {}
ADS_ReportDialog.INSTANCE = nil

local ADS_ReportDialog_mt = Class(ADS_ReportDialog, MessageDialog)
local modDirectory = g_currentModDirectory
local REPORT_TABLE_MIN_ROWS_MAIN = 10
local REPORT_TABLE_MIN_ROWS_BOTTOM = 4
local formatRecommendationText
local RECOMMENDATION_RULES = {
    {
        l10nKey = "ads_report_recommendation_service_due",
        severity = "recommended",
        check = function(vehicle, reportEntry, metrics)
            if reportEntry == nil or reportEntry.conditionData == nil then
                return false
            end
            local service = reportEntry.conditionData.service
            return type(service) == "number" and service > 0.45 and service < 0.65
        end
    },
    {
        l10nKey = "ads_report_recommendation_service_urgent",
        severity = "critical",
        check = function(vehicle, reportEntry, metrics)
            if reportEntry == nil or reportEntry.conditionData == nil then
                return false
            end
            local service = reportEntry.conditionData.service
            return type(service) == "number" and service < 0.45
        end
    },
    {
        l10nKey = "ads_report_recommendation_operating_conditions",
        severity = "recommended",
        check = function(vehicle, reportEntry, metrics)
            if metrics == nil or not metrics.isCompleteInspection then
                return false
            end
            local wearRate = metrics.wearRate
            local nominalWearRate = metrics.nominalWearRate
            if type(wearRate) ~= "number" or type(nominalWearRate) ~= "number" or nominalWearRate <= 0 then
                return false
            end
            return (wearRate / nominalWearRate) > 1.3
        end
    }
}

local function log_dbg(...)
    if ADS_Config and ADS_Config.DEBUG then
        local args = {...}
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_REPORT_DIALOG] " .. table.concat(args, " "))
    end
end

local function getTextOrFallback(key, fallback)
    local text = g_i18n:getText(key)
    if text == nil or text == "" or text == key then
        return fallback
    end
    return text
end

function formatRecommendationText(l10nKey, params, fallback)
    local template = getTextOrFallback(l10nKey, fallback or l10nKey)
    if type(params) == "table" and #params > 0 then
        local ok, formattedText = pcall(string.format, template, table.unpack(params))
        if ok and formattedText ~= nil and formattedText ~= "" then
            return formattedText
        end
    end

    return template
end

local function getEffectValue(activeEffects, effectId)
    local effect = activeEffects[effectId]
    if type(effect) == "table" and type(effect.value) == "number" then
        return effect.value
    end
    return nil
end

local function getStressLabel(stress, condition)
    local safeCondition = math.max(tonumber(condition) or 0, 0.001)
    local normalizedStress = math.max(math.min((tonumber(stress) or 0.0) / safeCondition, 1.0), 0.0)

    if normalizedStress < ADS_Config.BREAKDOWNS.BREAKDOWN_PROBABILITIES.STRESS_THRESHOLD then
        return getTextOrFallback("ads_report_stress_absent", "Absent")
    elseif normalizedStress < 0.4 then
        return getTextOrFallback("ads_report_stress_low", "Low")
    elseif normalizedStress < 0.6 then
        return getTextOrFallback("ads_report_stress_moderate", "Moderate")
    elseif normalizedStress < 0.8 then
        return getTextOrFallback("ads_report_stress_elevated", "Elevated")
    else
        return getTextOrFallback("ads_report_stress_high", "High")
    end
end

local function clampUnitRatio(value)
    return math.max(math.min(tonumber(value) or 0, 1), 0)
end

local function getTransmissionEffectValue(activeEffects, effectId)
    local effect = activeEffects ~= nil and activeEffects[effectId] or nil
    if type(effect) == "table" and type(effect.value) == "number" then
        return effect.value
    end
    return nil
end

local function padRowsToCount(rows, minRows, makePaddingRow)
    while #rows < minRows do
        table.insert(rows, makePaddingRow())
    end
end

local function buildRecommendationsData(vehicle, reportEntry, metrics)
    local recommendations = {}
    local recommendationItems = {}

    for _, rule in ipairs(RECOMMENDATION_RULES) do
        if type(rule.check) == "function" then
            local ok, result = pcall(rule.check, vehicle, reportEntry, metrics)
            if ok and result then
                local recommendationText = nil

                if result == true then
                    recommendationText = formatRecommendationText(rule.l10nKey)
                elseif type(result) == "table" then
                    recommendationText = formatRecommendationText(
                        result.l10nKey or rule.l10nKey,
                        result.params,
                        result.fallback
                    )
                end

                if recommendationText ~= nil and recommendationText ~= "" then
                    table.insert(recommendations, "- " .. recommendationText)
                    table.insert(recommendationItems, {
                        kind = "recommendation",
                        severity = rule.severity or "recommended",
                        text = recommendationText
                    })
                end
            end
        end
    end

    if #recommendations == 0 then
        local allOkText = formatRecommendationText("ads_report_recommendation_all_ok")
        table.insert(recommendations, "- " .. allOkText)
        table.insert(recommendationItems, {
            kind = "recommendation",
            severity = "normal",
            text = allOkText
        })
    end

    return recommendations, recommendationItems
end

function ADS_ReportDialog.resolveHistoricalEntry(vehicle, logEntry)
    if logEntry == nil then
        return nil
    end

    local reportEntry = ADS_Utils.deepCopy(logEntry)
    if reportEntry.inspectionSnapshot ~= nil and reportEntry.inspectionSnapshot ~= "" then
        local snapshot = vehicle ~= nil and vehicle.getInspectionSnapshotFromLogEntry ~= nil
            and vehicle:getInspectionSnapshotFromLogEntry(reportEntry) or nil
        if snapshot ~= nil then
            reportEntry.conditionData = reportEntry.conditionData or {}
            reportEntry.conditionData.condition = snapshot.condition
            reportEntry.conditionData.service = snapshot.service
                or reportEntry.conditionData.service
            reportEntry.conditionData.activeBreakdowns = snapshot.breakdowns or {}
            reportEntry.conditionData.consumables = snapshot.consumables
            reportEntry.conditionData.components = snapshot.components
            local inspectedBattery = snapshot.consumables ~= nil
                and snapshot.consumables.battery or nil
            reportEntry.conditionData.batterySoc = inspectedBattery ~= nil
                and (tonumber(inspectedBattery.charge)
                    or reportEntry.conditionData.batterySoc) or nil
            reportEntry.conditionData.batteryHealth = inspectedBattery ~= nil
                and (tonumber(inspectedBattery.health)
                    or reportEntry.conditionData.batteryHealth) or nil
        end
    end
    reportEntry.conditionData = reportEntry.conditionData or {}
    return reportEntry
end

function ADS_ReportDialog.buildHistoricalFindings(vehicle, reportEntry, metrics)
    local findings = {}
    local conditionData = reportEntry ~= nil and reportEntry.conditionData or {}
    for breakdownId, breakdown in pairs(conditionData.activeBreakdowns or {}) do
        local definition = ADS_VehiclePerformance.ConditionRegistry[breakdownId]
        local componentId = type(breakdown) == "table" and breakdown.componentId
            or (definition ~= nil and definition.componentId or nil)
        local component = ADS_Components.getComponentDefinition(componentId)
        findings[#findings + 1] = {
            kind = "breakdown",
            severity = "critical",
            id = breakdownId,
            componentId = componentId,
            text = component ~= nil and getTextOrFallback(component.name, tostring(breakdownId))
                or tostring(breakdownId)
        }
    end
    local _, recommendationItems = buildRecommendationsData(vehicle, reportEntry, metrics or {
        isCompleteInspection = ADS_Maintenance.getIsCompleteReport(reportEntry)
    })
    if #findings > 0 and #recommendationItems == 1
        and recommendationItems[1].severity == "normal" then
        recommendationItems = {}
    end
    for _, item in ipairs(recommendationItems) do findings[#findings + 1] = item end
    return findings
end

-- Shared presentation of the performance snapshot entries. The maintenance
-- log and the workshop overview both read the same labels, descriptions and
-- icons from here.
ADS_ReportDialog.VEHICLE_SPEC_PRESENTATIONS = {
    ads_report_system_condition_power = {
        labelKey = "ads_log_spec_title_power",
        descriptionKey = "ads_log_spec_desc_power",
        icon = "workshop_performance_engine_power.dds"
    },
    ads_report_system_condition_brakes = {
        descriptionKey = "ads_log_spec_desc_brakes",
        icon = "workshop_performance_brakes.dds"
    },
    ads_report_system_condition_steering = {
        descriptionKey = "ads_log_spec_desc_steering",
        icon = "workshop_performance_steering.dds"
    },
    ads_report_system_condition_transmission = {
        descriptionKey = "ads_log_spec_desc_transmission",
        icon = "workshop_performance_transmission.dds"
    },
    ads_report_system_condition_harvest = {
        descriptionKey = "ads_log_spec_desc_harvest",
        icon = "workshop_performance_harvest.dds"
    },
    ads_report_system_condition_cooling = {
        descriptionKey = "ads_log_spec_desc_cooling",
        icon = "workshop_performance_cooling.dds"
    },
    ads_report_system_condition_consumption = {
        descriptionKey = "ads_log_spec_desc_consumption",
        icon = "workshop_performance_fuel_consumption.dds"
    },
    ads_report_system_condition_hydraulic = {
        descriptionKey = "ads_log_spec_desc_hydraulic",
        icon = "workshop_performance_hydraulics.dds"
    },
    ads_report_vehicle_spec_max_alternator_current = {
        descriptionKey = "ads_log_spec_desc_alternator",
        icon = "workshop_performance_alternator_current.dds"
    },
    ads_report_vehicle_spec_battery_charge = {
        descriptionKey = "ads_log_spec_desc_battery_charge",
        icon = "workshop_performance_battery_charge.dds"
    },
    ads_report_vehicle_spec_battery_capacity = {
        descriptionKey = "ads_log_spec_desc_battery_health",
        icon = "workshop_performance_battery_capacity.dds"
    }
}

function ADS_ReportDialog.getVehicleSpecPresentation(specKey)
    return ADS_ReportDialog.VEHICLE_SPEC_PRESENTATIONS[specKey] or {}
end

function ADS_ReportDialog.buildHistoricalVehicleSpecs(vehicle, reportEntry, strictHistorical)
    local data = {}
    local conditionData = reportEntry ~= nil and reportEntry.conditionData or {}
    local activeEffects = conditionData.activeEffects or {}
    local hasEffectSnapshot = conditionData.activeEffects ~= nil
    local reportComponents = conditionData.components or {}
    local function getComponentEfficiency(componentId)
        local state = reportComponents[componentId]
        if state == nil and strictHistorical then return nil end
        return math.clamp(tonumber(state ~= nil and state.efficiency) or 1, 0, 1)
    end
    local function add(spec) data[#data + 1] = spec end
    local function effectRatio(effectId)
        local value = getEffectValue(activeEffects, effectId)
        if value == nil and strictHistorical and not hasEffectSnapshot then return nil end
        return 1 + (value or 0)
    end
    local function addTransmission(textKey, ratio)
        add({key = "ads_report_system_condition_transmission", kind = "text",
            textKey = textKey, ratio = ratio ~= nil and clampUnitRatio(ratio) or nil,
            stdVisible = false})
    end

    if AdvancedDamageSystem.getVehicleCapability(vehicle, "hasHarvestProcessingSystem") then
        add({key = "ads_report_system_condition_harvest", kind = "ratio",
            value = effectRatio("YIELD_REDUCTION_MODIFIER"), stdVisible = true})
    end
    local motor = vehicle:getMotor()
    local peakPowerHp = ((motor ~= nil and motor.peakMotorPower) or 0) * 1.36
    local powerRatio = effectRatio("ENGINE_TORQUE_MODIFIER")
    add({key = "ads_report_system_condition_power", kind = "pair",
        currentValue = powerRatio ~= nil and math.max(peakPowerHp * powerRatio, 0) or nil,
        nominalValue = peakPowerHp, ratio = powerRatio, unit = "hp", stdVisible = true})
    add({key = "ads_report_system_condition_brakes", kind = "ratio",
        value = effectRatio("BRAKE_FORCE_MODIFIER"), stdVisible = true})
    local steeringSensitivity = getEffectValue(activeEffects, "STEERING_SENSITIVITY_MODIFIER")
    local steeringBias = getEffectValue(activeEffects, "STEERING_STATIC_BIAS_EFFECT")
    local steeringPrecision = nil
    if steeringSensitivity ~= nil or steeringBias ~= nil then
        steeringPrecision = 1 - math.max(
            math.abs(tonumber(steeringSensitivity) or 0),
            math.abs(tonumber(steeringBias) or 0)
        )
    elseif not strictHistorical or hasEffectSnapshot then
        steeringPrecision = 1
    end
    add({key = "ads_report_system_condition_steering", kind = "ratio",
        value = steeringPrecision, stdVisible = true})

    local batterySoc = conditionData.batterySoc
    add({key = "ads_report_vehicle_spec_battery_charge", kind = "ratio",
        value = batterySoc ~= nil and clampUnitRatio(batterySoc)
            or (strictHistorical and nil or 1), stdVisible = true})

    local transmissionEffects = {
        {"CLUTCH_SLIP_EFFECT", "ads_report_transmission_slipping", function(value) return 1 - value end, 1.0},
        {"GEAR_SHIFT_FAILURE_CHANCE", "ads_report_transmission_shifting_impaired", function(value) return 1 - value end, 1.0},
        {"GEAR_REJECTION_CHANCE", "ads_report_transmission_gear_rejection", function(value) return value / 20 end, 3.0},
        {"TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT", "ads_report_transmission_shift_delay", function(value) return 1 - value end, 1.0},
        {"CVT_SLIP_EFFECT", "ads_report_transmission_cvt_slipping", function(value) return 1 - value end, 1.0},
        {"CVT_MAX_RATIO_MODIFIER", "ads_report_transmission_cvt_ratio_limited", function(value) return 1 - value end, 0.8},
        {"CVT_PRESSURE_DROP_CHANCE", "ads_report_transmission_cvt_pressure_instability", function(value) return value / 2 end, 0.1}
    }
    local hasTransmissionIssue = false
    for _, effect in ipairs(transmissionEffects) do
        local value = getTransmissionEffectValue(activeEffects, effect[1])
        if value ~= nil then
            local usesMinimumThreshold = effect[1] == "GEAR_REJECTION_CHANCE"
                or effect[1] == "CVT_PRESSURE_DROP_CHANCE"
            local failed = usesMinimumThreshold and value <= effect[4]
                or not usesMinimumThreshold and value >= effect[4]
            addTransmission(failed and "ads_report_transmission_failed" or effect[2], effect[3](value))
            hasTransmissionIssue = true
            break
        end
    end
    if not hasTransmissionIssue then
        addTransmission("ads_report_state_optimal", strictHistorical and not hasEffectSnapshot and nil or 1)
    end

    local cooling = nil
    for _, componentId in ipairs({"thermostat", "radiator", "coolingFanDrive", "coolantPump"}) do
        local value = getComponentEfficiency(componentId)
        if value ~= nil then cooling = cooling == nil and value or math.min(cooling, value) end
    end
    add({key = "ads_report_system_condition_cooling", kind = "ratio", value = cooling, stdVisible = false})
    add({key = "ads_report_system_condition_consumption", kind = "ratio",
        value = effectRatio("FUEL_CONSUMPTION_MODIFIER"), stdVisible = false,
        inverted = true, ideal = 100, low = 105, mid = 110, high = 130})
    if ADS_Components.hasComponent(vehicle, "mainHydraulicPump") then
        add({key = "ads_report_system_condition_hydraulic", kind = "ratio",
            value = effectRatio("HYDRAULIC_SPEED_MODIFIER"), stdVisible = false})
    end

    local nominalAlternatorCurrent = ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT or 0
    local alternatorEfficiency = getComponentEfficiency("alternator")
    add({key = "ads_report_vehicle_spec_max_alternator_current", kind = "pair",
        currentValue = alternatorEfficiency ~= nil and nominalAlternatorCurrent * alternatorEfficiency or nil,
        nominalValue = nominalAlternatorCurrent, ratio = alternatorEfficiency, unit = "A", stdVisible = false})
    local nominalBatteryCapacityAh = ADS_Config.ELECTRICAL.BATTERY_NOMINAL_CAPACITY or 0
    local batteryHealth = conditionData.batteryHealth ~= nil and clampUnitRatio(conditionData.batteryHealth)
        or (strictHistorical and nil or 1)
    add({key = "ads_report_vehicle_spec_battery_capacity", kind = "pair",
        currentValue = batteryHealth ~= nil and nominalBatteryCapacityAh * batteryHealth or nil,
        nominalValue = nominalBatteryCapacityAh, ratio = batteryHealth, unit = "Ah", stdVisible = false})
    return data
end

function ADS_ReportDialog.register()
    local dialog = ADS_ReportDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_ReportDialog.xml", "ADS_ReportDialog", dialog)
    local workshopIconDirectory = modDirectory .. "images/icons/workshop/"
    if dialog.reportVehicleAgeIcon ~= nil then
        dialog.reportVehicleAgeIcon:setImageFilename(workshopIconDirectory .. "workshop_log_date.dds")
    end
    if dialog.reportOperatingHoursIcon ~= nil then
        dialog.reportOperatingHoursIcon:setImageFilename(workshopIconDirectory .. "workshop_log_hours.dds")
    end
    ADS_ReportDialog.INSTANCE = dialog
end

function ADS_ReportDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_ReportDialog_mt)
    dialog.vehicle = nil
    return dialog
end

function ADS_ReportDialog.show(vehicle, logEntry)

    if logEntry == nil or not ADS_Maintenance.getIsLogEntryHasReport(logEntry) then
        log_dbg("Invalid log entry")
        return
    end

    if ADS_ReportDialog.INSTANCE == nil then ADS_ReportDialog.register() end
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then return end
    
    local dialog = ADS_ReportDialog.INSTANCE
    local spec = vehicle.spec_AdvancedDamageSystem
    local reportEntry = ADS_ReportDialog.resolveHistoricalEntry(vehicle, logEntry)

    dialog.maintenanceLog = spec.maintenanceLog or {}
    dialog.vehicle = vehicle
    dialog.lastReport = reportEntry
    dialog.isCompleteInspection = ADS_Maintenance.getIsCompleteReport(reportEntry)

    dialog.overallAssessmentData = {}
    dialog.systemConditionData = {}
    dialog.vehicleSpecData = {}
    dialog.breakdownsData = {}
    dialog.recommendationsData = {}
    
    dialog:updateScreen()
    g_gui:showDialog("ADS_ReportDialog")
end

function ADS_ReportDialog:updateScreen()
    if self.vehicle == nil then return end
    log_dbg("Updating log Screen...")
    local spec = self.vehicle.spec_AdvancedDamageSystem

    self.overallAssessmentData = {}
    self.systemConditionData = {}
    self.vehicleSpecData = {}
    self.breakdownsData = {}
    self.recommendationsData = {}

    -- Work-order inspections already persist the domain-limited snapshot in
    -- conditionData. Report rendering must use it instead of current vehicle
    -- component values, otherwise a historical report changes over time.
    local reportConditionData = self.lastReport.conditionData or {}
    local reportComponents = reportConditionData.components or {}

    local balanceText = g_i18n:formatMoney(g_currentMission:getMoney(), 0, true)
    self.balanceElement:setText(balanceText)
    ADS_Utils.updateMoneyBoxLayout(
        self.balanceTitleElement,
        self.balanceElement,
        self.moneyBox,
        self.moneyBoxBg,
        g_i18n:getText("ui_balance"),
        balanceText
    )

-- ==========================================================
--                          HEADER  
-- ==========================================================
    -- title
    self.reportTitle:setText(string.format(
        "%s #%d",
        g_i18n:getText("ads_report_header_title"),
        math.max(math.floor(tonumber(self.lastReport.id) or 1) - 1, 0)
    ))

    -- name
    self.vehicleNameValue:setText(self.vehicle:getFullName())

    local yearStr = "00"
    if self.lastReport.date and self.lastReport.date.year then
        if self.lastReport.date.year >= 10 then
            yearStr = tostring(self.lastReport.date.year)
        else
            yearStr = "0" .. tostring(self.lastReport.date.year)
        end
    end
    local dDay = (self.lastReport.date and self.lastReport.date.day) or 1
    local dMonth = (self.lastReport.date and self.lastReport.date.month) or 1
    local dateStr = string.format("%s %s. '%s", dDay, g_i18n:formatPeriod(dMonth, true), yearStr)
    
    self.reportDateValue:setText(dateStr)
    self.vehicleAgeValue:setText(tostring(self.lastReport.conditionData.age or 0) .. " " .. g_i18n:getText("ads_ws_age_unit"))
    self.vehicleOperatingHoursValue:setText(string.format("%.1f", self.lastReport.conditionData.operatingHours or 0) .. " " .. g_i18n:getText("ads_ws_hours_unit"))
        

    self.inspectionTypeValue:setText(g_i18n:getText(self.lastReport.type) .. " (" .. g_i18n:getText(self.lastReport.optionOne) .. ")")

    self.inspectionLocationValue:setText(g_i18n:getText(self.lastReport.location) or "UNKNOWN")

-- ==========================================================
--                   OVERALL ASSESSMENT   
-- ==========================================================

    -- condition and service
    local condition = self.lastReport.conditionData.condition or 1.0
    local service = self.lastReport.conditionData.service or 1.0
    local serviceIntervalRemaining = ADS_Utils.getServiceIntervalRemainingRatio(service)
    table.insert(self.overallAssessmentData, {'ads_report_overall_assessment_condition', condition})
    table.insert(self.overallAssessmentData, {'ads_report_overall_assessment_service', serviceIntervalRemaining, service})

    -- TODO(component report): calculate MTBF and critical risk from component states.
    local currentCondition = condition
    local minMTBF = ADS_Config.BREAKDOWNS.BREAKDOWN_PROBABILITIES.MAX_MTBF / 60
    table.insert(self.overallAssessmentData, {'ads_report_overall_assessment_mtbf', minMTBF})

    -- current crit failure risk
    local critFailureRisk = ADS_Config.BREAKDOWNS.BREAKDOWN_PROBABILITIES.CRITICAL_MIN
    table.insert(self.overallAssessmentData, {'ads_report_overall_assessment_crit_fail_risk', critFailureRisk})
    
    -- wear rate
    local reportReliability = math.max(tonumber(self.lastReport.conditionData.reliability or spec.reliability) or 1.0, 0.001)
    local vehicleLifespan = math.max(tonumber(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN) or 100, 0.000001)
    local nominalWearRate = 1.0 / vehicleLifespan / reportReliability
    local wearRate = nominalWearRate
    -- TODO(component report): calculate observed wear from component snapshots.

    table.insert(self.overallAssessmentData, {'ads_report_overall_assessment_wear_rate',  wearRate})

    -- nominalWearRate
    table.insert(self.overallAssessmentData, {'ads_report_overall_assessment_nominal_wear_rate', nominalWearRate})

    -- expected residual life
    local effectiveWearRate = wearRate > 0 and wearRate or nominalWearRate
    local rul = effectiveWearRate > 0 and (math.max(currentCondition, 0.0) / effectiveWearRate) or 0

    table.insert(self.overallAssessmentData, {'ads_report_overall_assessment_rul', rul})

-- ==========================================================
--                   SYSTEM CONDITION   
-- ==========================================================

    local systemTotals = {}
    for _, definition in ipairs(ADS_Components.getApplicableComponents(self.vehicle)) do
        local state = reportComponents[definition.id]
        if state ~= nil then
            local systemData = systemTotals[definition.systemId]
            if systemData == nil then
                local systemDefinition = ADS_Components.SYSTEMS_BY_ID[definition.systemId]
                systemData = {
                    nameKey = systemDefinition ~= nil and systemDefinition.name
                        or definition.systemId,
                    resource = 0,
                    stress = 0,
                    count = 0
                }
                systemTotals[definition.systemId] = systemData
            end
            systemData.resource = systemData.resource
                + math.clamp(tonumber(state.resource) or 1, 0, 1)
            systemData.stress = systemData.stress
                + math.max(tonumber(state.stress) or 0, 0)
            systemData.count = systemData.count + 1
        end
    end
    local orderedSystemIds = {}
    for systemId in pairs(systemTotals) do
        orderedSystemIds[#orderedSystemIds + 1] = systemId
    end
    table.sort(orderedSystemIds)
    for _, systemId in ipairs(orderedSystemIds) do
        local data = systemTotals[systemId]
        table.insert(self.systemConditionData, {
            data.nameKey,
            data.resource / math.max(data.count, 1),
            data.stress / math.max(data.count, 1)
        })
    end

-- ==========================================================
--                      VEHICLE SPECS
-- ==========================================================

    self.vehicleSpecData = ADS_ReportDialog.buildHistoricalVehicleSpecs(
        self.vehicle,
        self.lastReport,
        false
    )
--             BREAKDOWNS and RECCOMENDATIONS 
-- ==========================================================

    local reportMetrics = {
        wearRate = wearRate,
        nominalWearRate = nominalWearRate,
        isCompleteInspection = self.isCompleteInspection == true
    }
    local findings = ADS_ReportDialog.buildHistoricalFindings(self.vehicle, self.lastReport, reportMetrics)
    for _, finding in ipairs(findings) do
        if finding.kind == "breakdown" then
            table.insert(self.breakdownsData, "- " .. finding.text)
        elseif finding.kind == "recommendation" then
            table.insert(self.recommendationsData, "- " .. finding.text)
        end
    end
    if #self.breakdownsData == 0 then table.insert(self.breakdownsData, "—") end

    padRowsToCount(self.overallAssessmentData, REPORT_TABLE_MIN_ROWS_MAIN, function()
        return {isPadding = true}
    end)
    padRowsToCount(self.systemConditionData, REPORT_TABLE_MIN_ROWS_MAIN, function()
        return {isPadding = true}
    end)
    padRowsToCount(self.vehicleSpecData, REPORT_TABLE_MIN_ROWS_MAIN, function()
        return {isPadding = true}
    end)
    padRowsToCount(self.breakdownsData, REPORT_TABLE_MIN_ROWS_BOTTOM, function()
        return ""
    end)
    padRowsToCount(self.recommendationsData, REPORT_TABLE_MIN_ROWS_BOTTOM, function()
        return ""
    end)

    self.overallAssessmentTable:setDataSource(self)
    self.systemConditionTable:setDataSource(self)
    self.vehicleSpecTable:setDataSource(self)
    self.breakdownsTable:setDataSource(self)
    self.recommendationsTable:setDataSource(self)
    self.overallAssessmentTable:reloadData()
    self.systemConditionTable:reloadData()
    self.vehicleSpecTable:reloadData()
    self.breakdownsTable:reloadData()
    self.recommendationsTable:reloadData()
end

function ADS_ReportDialog:getNumberOfItemsInSection(list, section)
    if list == self.overallAssessmentTable then
        return #self.overallAssessmentData
    elseif list == self.systemConditionTable then
        return #self.systemConditionData
    elseif list == self.vehicleSpecTable then
        return #self.vehicleSpecData
    elseif list == self.breakdownsTable then
        return #self.breakdownsData
    elseif list == self.recommendationsTable then
        return #self.recommendationsData
    end
end

function ADS_ReportDialog:populateCellForItemInSection(list, section, index, cell)
    if list == self.overallAssessmentTable then
        self:populateOverallAssessmentCell(index, cell)
    elseif list == self.systemConditionTable then
        self:populateSystemConditionCell(index, cell)
    elseif list == self.vehicleSpecTable then
        self:populateVehicleSpecCell(index, cell)
    elseif list == self.breakdownsTable then
        self:populateBreakdownsCell(index, cell)
    elseif list == self.recommendationsTable then
        self:populateRecommendationsCell(index, cell)
    end
end

function ADS_ReportDialog:populateOverallAssessmentCell(index, cell)
    local data = self.overallAssessmentData[index]
    if not data then return end

    if data.isPadding then
        local titleElement = cell:getAttribute("reportTableOverallAssessmentTitle")
        local valueElement = cell:getAttribute("reportTableOverallAssessmentValue")
        titleElement:setText("")
        valueElement:setText("")
        titleElement:setTextColor(1.0, 1.0, 1.0, 1.0)
        valueElement:setTextColor(1.0, 1.0, 1.0, 1.0)
        return
    end

    local spec = self.vehicle.spec_AdvancedDamageSystem
    local maxMtbf = ADS_Config.BREAKDOWNS.BREAKDOWN_PROBABILITIES.MAX_MTBF / 60
    local minMtbf = ADS_Config.BREAKDOWNS.BREAKDOWN_PROBABILITIES.MIN_MTBF / 60
    local diffMtbf = maxMtbf - minMtbf
    local minCrit = ADS_Config.BREAKDOWNS.BREAKDOWN_PROBABILITIES.CRITICAL_MIN
    local maxCrit = ADS_Config.BREAKDOWNS.BREAKDOWN_PROBABILITIES.CRITICAL_MAX
    local critDiff = maxCrit - minCrit
    local reportReliability = math.max(tonumber(self.lastReport.conditionData.reliability or spec.reliability) or 1.0, 0.001)
    local vehicleLifespan = math.max(tonumber(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN) or 100, 0.000001)
    local nominalWearRate = 1.0 / vehicleLifespan / reportReliability
    local rel = 1.0 / nominalWearRate

    local assessmentConfig = {
        ads_report_overall_assessment_condition =  {inverted = false, ideal = 0.8, high = 0.6, mid = 0.4, low = 0.2, stdVisible = true, isPercent = true},
        ads_report_overall_assessment_service = {inverted = false, ideal = 0.9, high = 0.5, mid = 0.2, low = 0.001, stdVisible = true, isPercent = true},
        ads_report_overall_assessment_mtbf = {inverted = false, ideal = maxMtbf, high = diffMtbf * 0.66, mid = diffMtbf * 0.33, low = minMtbf, stdVisible = false, isPercent = false},
        ads_report_overall_assessment_rul = {inverted = false, ideal = rel, high = rel * 0.66, mid = rel * 0.33, low = rel * 0.1, stdVisible = false, isPercent = false},
        ads_report_overall_assessment_wear_rate = {inverted = true, ideal = nominalWearRate, high = nominalWearRate * 1.1, mid = nominalWearRate * 1.2, low = nominalWearRate * 1.3, stdVisible = false, isPercent = true},
        ads_report_overall_assessment_nominal_wear_rate = {inverted = true, ideal = nominalWearRate, high = nominalWearRate * 1.1, mid = nominalWearRate * 1.2, low = nominalWearRate * 1.3, stdVisible = false, isPercent = true},
        ads_report_overall_assessment_crit_fail_risk = {inverted = true, ideal = minCrit, high = critDiff * 0.33, mid = critDiff * 0.66, low = maxCrit * 1.3, stdVisible = false, isPercent = true},
    }
    local defaultConfig = {inverted = false, ideal = 100, high = 95, mid = 90, low = 70, stdVisible = false, isPercent = true}

    local key = data[1]
    local cfg = assessmentConfig[key] or defaultConfig
    local val = data[2]
    local rawVal = data[3] or val

    local function getColor(smooth)
        if not cfg.stdVisible and not self.isCompleteInspection then
            return 0.5, 0.5, 0.5, 1.0
        end
        if cfg.inverted then
            return ADS_Utils.getValueColorInverted(val, cfg.ideal, cfg.low, cfg.mid, cfg.high, smooth)
        else
            return ADS_Utils.getValueColor(val, cfg.ideal, cfg.high, cfg.mid, cfg.low, smooth)
        end
    end
    
    cell:getAttribute("reportTableOverallAssessmentTitle"):setText(g_i18n:getText(key))
    local valueElement = cell:getAttribute("reportTableOverallAssessmentValue")

    if self.isCompleteInspection then
        cell:getAttribute("reportTableOverallAssessmentTitle"):setTextColor(1.0, 1.0, 1.0, 1.0)
        if cfg.isPercent then
            valueElement:setText(string.format("%.2f %%", val * 100))
        else
            valueElement:setText(string.format("%.1f", val))
        end
        valueElement:setTextColor(getColor(true))
    else
        if not cfg.stdVisible then cell:getAttribute("reportTableOverallAssessmentTitle"):setTextColor(0.5, 0.5, 0.5, 1.0) end
        local conditionStateTexts = {
            g_i18n:getText("ads_spec_state_excellent"),
            g_i18n:getText("ads_spec_state_good"),
            g_i18n:getText("ads_spec_state_normal"),
            g_i18n:getText("ads_spec_state_bad"),
            g_i18n:getText("ads_spec_state_terrible")
        }

        if cfg.stdVisible then
            if key == 'ads_report_overall_assessment_condition' then
                valueElement:setText(ADS_Utils.getValueLabel(val, cfg.ideal, cfg.high, cfg.mid, cfg.low, table.unpack(conditionStateTexts)))
            elseif key == 'ads_report_overall_assessment_service' then
                 valueElement:setText(ADS_Utils.formatService(rawVal, false))
            end
        else
            valueElement:setText(g_i18n:getText('ads_report_state_not_available'))
        end
        valueElement:setTextColor(getColor(false))
    end

end

function ADS_ReportDialog:populateSystemConditionCell(index, cell)
    local data = self.systemConditionData[index]
    if not data then return end

    if data.isPadding then
        local titleElement = cell:getAttribute("reportTableSystemConditionTitle")
        local valueElement = cell:getAttribute("reportTableSystemConditionValue")
        local riskElement = cell:getAttribute("reportTableSystemRiskValue")
        titleElement:setText("")
        valueElement:setText("")
        riskElement:setText("")
        titleElement:setTextColor(1.0, 1.0, 1.0, 1.0)
        valueElement:setTextColor(1.0, 1.0, 1.0, 1.0)
        riskElement:setTextColor(1.0, 1.0, 1.0, 1.0)
        return
    end

    local key = data[1]
    local condition = tonumber(data[2]) or 0
    local val = condition * 100
    local stress = data[3] or 0
    local safeCondition = math.max(condition, 0.001)
    local normalizedRisk = math.max(math.min((tonumber(stress) or 0) / safeCondition, 1.0), 0.0)
    local riskValue = normalizedRisk * 100
    local stressLabel = getStressLabel(stress, condition)

    local function getConditionColor(smooth)
        return ADS_Utils.getValueColor(val, 95, 80, 60, 40, smooth)
    end

    local function getRiskColor(smooth)
        return ADS_Utils.getValueColorInverted(riskValue, 20, 40, 60, 80, smooth)
    end

    cell:getAttribute("reportTableSystemConditionTitle"):setText(g_i18n:getText(key))
    

    local valueElement = cell:getAttribute("reportTableSystemConditionValue")
    local riskElement = cell:getAttribute("reportTableSystemRiskValue")

    if self.isCompleteInspection then
        cell:getAttribute("reportTableSystemConditionTitle"):setTextColor(1.0, 1.0, 1.0, 1.0)
        valueElement:setText(string.format("%.1f %%", val))
        riskElement:setText(stressLabel)
        valueElement:setTextColor(getConditionColor(true))
        riskElement:setTextColor(getRiskColor(true))
    else
        local stateTexts = {
            g_i18n:getText("ads_spec_state_excellent"),
            g_i18n:getText("ads_spec_state_good"),
            g_i18n:getText("ads_spec_state_normal"),
            g_i18n:getText("ads_spec_state_bad"),
            g_i18n:getText("ads_spec_state_terrible")
        }

        cell:getAttribute("reportTableSystemConditionTitle"):setTextColor(1.0, 1.0, 1.0, 1.0)
        valueElement:setText(ADS_Utils.getValueLabel(val, 80, 60, 40, 20, table.unpack(stateTexts)))
        riskElement:setText(g_i18n:getText("ads_report_state_not_available"))
        valueElement:setTextColor(getConditionColor(false))
        riskElement:setTextColor(0.5, 0.5, 0.5, 1.0)
    end
end

function ADS_ReportDialog:populateVehicleSpecCell(index, cell)
    local data = self.vehicleSpecData[index]
    if not data then return end

    if data.isPadding then
        local titleElement = cell:getAttribute("reportTableVehicleSpecTitle")
        local valueElement = cell:getAttribute("reportTableVehicleSpecValue")
        titleElement:setText("")
        valueElement:setText("")
        titleElement:setTextColor(1.0, 1.0, 1.0, 1.0)
        valueElement:setTextColor(1.0, 1.0, 1.0, 1.0)
        return
    end

    local key = data.key or data[1]
    local kind = data.kind or "ratio"
    local ratioValue = clampUnitRatio(data.ratio or data.value or data[2] or 0)
    local val = ratioValue * 100
    local cfg = {
        inverted = data.inverted == true,
        ideal = data.ideal or 99,
        high = data.high or 90,
        mid = data.mid or 70,
        low = data.low or 30,
        stdVisible = data.stdVisible ~= false
    }

    local function getColor(smooth)
        if not cfg.stdVisible and not self.isCompleteInspection then
            return 0.5, 0.5, 0.5, 1.0
        end
        if cfg.inverted then
            return ADS_Utils.getValueColorInverted(val, cfg.ideal, cfg.low, cfg.mid, cfg.high, smooth)
        else
            return ADS_Utils.getValueColor(val, cfg.ideal, cfg.high, cfg.mid, cfg.low, smooth)
        end
    end

    cell:getAttribute("reportTableVehicleSpecTitle"):setText(g_i18n:getText(key))
    local valueElement = cell:getAttribute("reportTableVehicleSpecValue")

    local displayText
    if self.isCompleteInspection then
        cell:getAttribute("reportTableVehicleSpecTitle"):setTextColor(1.0, 1.0, 1.0, 1.0)
    else
        if not cfg.stdVisible then
            cell:getAttribute("reportTableVehicleSpecTitle"):setTextColor(0.5, 0.5, 0.5, 1.0)
        else
            cell:getAttribute("reportTableVehicleSpecTitle"):setTextColor(1.0, 1.0, 1.0, 1.0)
        end

        local stateTexts = {
            g_i18n:getText("ads_report_state_optimal"),
            g_i18n:getText("ads_report_state_normal"),
            g_i18n:getText("ads_report_state_degraded"),
            g_i18n:getText("ads_report_state_impaired"),
            g_i18n:getText("ads_report_state_critical")
        }

        if cfg.stdVisible then
            if kind == "text" then
                displayText = g_i18n:getText(data.textKey or "")
            elseif kind == "pair" then
                displayText = ADS_Utils.getValueLabel(
                    val,
                    cfg.ideal,
                    cfg.high,
                    cfg.mid,
                    cfg.low,
                    table.unpack(stateTexts)
                )
            elseif cfg.inverted then
                displayText = ADS_Utils.getValueLabelInverted(val, cfg.ideal, cfg.low, cfg.mid, cfg.high, table.unpack(stateTexts))
            else
                displayText = ADS_Utils.getValueLabel(val, cfg.ideal, cfg.high, cfg.mid, cfg.low, table.unpack(stateTexts))
            end
        else
            displayText = g_i18n:getText("ads_report_state_not_available")
        end
    end

    if self.isCompleteInspection then
        if kind == "text" then
            displayText = g_i18n:getText(data.textKey or "")
        elseif kind == "pair" then
            displayText = string.format("%.1f | %.1f %s", data.currentValue or 0, data.nominalValue or 0, data.unit or "")
        else
            displayText = string.format("%.1f %%", val)
        end
    end

    valueElement:setText(displayText or "")
    valueElement:setTextColor(getColor(self.isCompleteInspection))
end

function ADS_ReportDialog:populateBreakdownsCell(index, cell)
    local data = self.breakdownsData[index]
    cell:getAttribute("reportBreakdownsRow"):setText(data or "")
end

function ADS_ReportDialog:populateRecommendationsCell(index, cell)
    local data = self.recommendationsData[index]
    cell:getAttribute("reportRecRow"):setText(data or "")
end

-- ====================================================================
-- CALLBACKS & EVENTS
-- ====================================================================

function ADS_ReportDialog:onClickBack()
    self:close()
end

function ADS_ReportDialog:onOpen(superFunc)
    g_messageCenter:subscribe(MessageType.MONEY_CHANGED, self.updateScreen, self)
end

function ADS_ReportDialog:onClose(superFunc)
    self.vehicle = nil
    g_messageCenter:unsubscribeAll(self)
end
