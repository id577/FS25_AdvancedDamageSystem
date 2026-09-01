ADS_Utils = {}

function ADS_Utils.getChancePerFrameFromMeanTime(dt, meanTimeInMinutes)
    if meanTimeInMinutes <= 0 then
        return 1.0
    end
    local meanTimeInMs = meanTimeInMinutes * 60 * 1000
    return dt / meanTimeInMs
end

function ADS_Utils.calculateQuadraticMultiplier(level, threshold, lessIsWorse, customMax)
    if (lessIsWorse and level >= threshold) or (not lessIsWorse and level <= threshold) then
        return 0.0
    end
    if lessIsWorse then
        local lowerBound = tonumber(customMax)
        local denominator = threshold

        if lowerBound ~= nil and lowerBound < threshold then
            denominator = math.max(threshold - lowerBound, 0.0001)
            level = math.max(level, lowerBound)
        else
            denominator = math.max(threshold, 0.0001)
        end

        local normalizedValue = (threshold - level) / denominator
        return normalizedValue * normalizedValue
    else
        local normalizedValue = (level - threshold) / ((customMax or 1) - threshold)
        return normalizedValue * normalizedValue
    end
end

function ADS_Utils.convertHoursToHoursAndMinutes(totalHours)
    if totalHours == nil then
        return 0, 0
    end
    local hours, fraction = math.modf(totalHours)
    local minutes = math.floor((fraction * 60) + 0.5)
    
    return hours, minutes
end

function ADS_Utils.updateMoneyBoxLayout(labelElement, valueElement, boxElement, bgElement, labelText, valueText)
    if labelElement == nil or valueElement == nil or boxElement == nil or bgElement == nil then
        return
    end

    if labelElement.setText ~= nil then
        labelElement:setText(tostring(labelText or ""))
    end
    if valueElement.setText ~= nil then
        valueElement:setText(tostring(valueText or ""))
    end

    if boxElement.invalidateLayout ~= nil then
        boxElement:invalidateLayout()
    end

    local targetWidth = nil
    if boxElement.flowSizes ~= nil then
        targetWidth = boxElement.flowSizes[1]
    end

    if targetWidth == nil or targetWidth <= 0 then
        return
    end

    local horizontalPadding = 50 * (g_pixelSizeScaledX or 0)
    local bgHeight = (bgElement.size ~= nil and bgElement.size[2]) or ((boxElement.size ~= nil and boxElement.size[2]) or 0.03)
    targetWidth = targetWidth + horizontalPadding

    if bgElement.setSize ~= nil then
        bgElement:setSize(targetWidth, bgHeight)
    end

    if bgElement.invalidateLayout ~= nil then
        bgElement:invalidateLayout()
    end
end

function ADS_Utils.tableToString(tbl)
    if not tbl or next(tbl) == nil then
        return "{}" 
    end
    
    local parts = {}
    for k, v in pairs(tbl) do
        local valueStr
        if type(v) == 'table' then
            valueStr = ADS_Utils.tableToString(v)
        else
            valueStr = tostring(v)
        end
        table.insert(parts, string.format("%s = %s", tostring(k), valueStr))
    end
    return "{ " .. table.concat(parts, ", ") .. " }"
end

function ADS_Utils.getKeyByValue(tbl, value)
    for key, val in pairs(tbl) do
        if val == value then
            return key
        end
    end
    return nil
end

-- number key
function ADS_Utils.getIndexByValue(tbl, value)
    for key, val in pairs(tbl) do
        if val == value and type(key) == "number" then
            return key
        end
    end
    return nil
end

-- string key
function ADS_Utils.getNameByValue(tbl, value)
    for key, val in pairs(tbl) do
        if val == value and type(key) == "string" then
            return key
        end
    end
    return nil
end

-- ==========================================================
--                          SERIALIZATION   
-- ==========================================================

function ADS_Utils.serializeBreakdowns(breakdownsTable)
    local parts = {}
    for id, breakdown in pairs(breakdownsTable) do
        local visible = breakdown.isVisible and 1 or 0
        local selected = breakdown.isSelectedForRepair and 1 or 0
        local active = breakdown.isActive ~= false and 1 or 0
        local resumeTimer = math.max(tonumber(breakdown.resumeTimer) or 0, 0)
        local source = math.max(math.floor(tonumber(breakdown.source) or 0), 0)

        local componentId = ADS_Utils.encodeDelimitedString(breakdown.componentId or "")
        local condition = math.clamp(tonumber(breakdown.condition) or 1.0, 0.0, 1.0)
        local system = string.format("v2,%s,%d,%d,%d,%.2f,%d,%s,%.4f", id, visible, selected, active, resumeTimer, source, componentId, condition)
        table.insert(parts, system)
    end
    return table.concat(parts, ";")
end

function ADS_Utils.serializeDate(dateTable)
    if dateTable == nil or dateTable.day == nil then
        return ""
    end
    return string.format("%d,%d,%d", dateTable.day, dateTable.month, dateTable.year)
end

function ADS_Utils.encodeDelimitedString(value)
    if value == nil then
        return ""
    end

    return (tostring(value):gsub("([^%w%-%._~])", function(char)
        return string.format("%%%02X", string.byte(char))
    end))
end

function ADS_Utils.decodeDelimitedString(value)
    if value == nil or value == "" then
        return ""
    end

    return (tostring(value):gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

function ADS_Utils.deserializeDate(dateString)
    if dateString == nil or dateString == "" then
        return {}
    end
    
    local day, month, year = string.match(dateString, "([^,]+),([^,]+),([^,]+)")
    if day and month and year then
        return {
            day = tonumber(day),
            month = tonumber(month),
            year = tonumber(year)
        }
    end
    return {}
end

function ADS_Utils.deserializeBreakdowns(breakdownString)
    local breakdowns = {}
    local randomSource = ADS_Breakdowns ~= nil and ADS_Breakdowns.SOURCES ~= nil
        and ADS_Breakdowns.SOURCES.RANDOM
        or 1
    if breakdownString == nil or breakdownString == "" then
        return breakdowns
    end
    
    for part in string.gmatch(breakdownString, "([^;]+)") do
        local version, newId, newVisible, newSelected, newActive, newResumeTimer, newSource, newComponentId, newCondition = string.match(
            part, "^(v2),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]*),([^,]+)$"
        )
        if version ~= nil then
            breakdowns[newId] = {
                condition = tonumber(newCondition) or 1.0,
                isVisible = tonumber(newVisible) == 1,
                isSelectedForRepair = tonumber(newSelected) == 1,
                isActive = tonumber(newActive) == 1,
                resumeTimer = math.max(tonumber(newResumeTimer) or 0, 0),
                source = tonumber(newSource) or randomSource,
                componentId = ADS_Utils.decodeDelimitedString(newComponentId or "")
            }
        else
        local id, stage, isVisible, isSelected, isActive, resumeTimer, source, componentId, condition = string.match(
            part, "([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]*),([^,]+)"
        )
        if id then
            breakdowns[id] = { 
                condition = tonumber(condition) or 1.0,
                isVisible = (tonumber(isVisible) == 1),
                isSelectedForRepair = (tonumber(isSelected) == 1),
                isActive = (tonumber(isActive) == 1),
                resumeTimer = math.max(tonumber(resumeTimer) or 0, 0),
                source = tonumber(source) or randomSource,
                componentId = ADS_Utils.decodeDelimitedString(componentId or "")
            }
        else
            id, stage, isVisible, isSelected, isActive, resumeTimer, source, componentId = string.match(part, "([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]*)")
            if id then
                breakdowns[id] = {
                    condition = math.clamp(1.0 - (math.max(tonumber(stage) or 1, 1) - 1) / 3, 0, 1),
                    isVisible = (tonumber(isVisible) == 1),
                    isSelectedForRepair = (tonumber(isSelected) == 1),
                    isActive = (tonumber(isActive) == 1),
                    resumeTimer = math.max(tonumber(resumeTimer) or 0, 0),
                    source = tonumber(source) or randomSource,
                    componentId = ADS_Utils.decodeDelimitedString(componentId or "")
                }
            else
                id, stage, isVisible, isSelected = string.match(part, "([^,]+),([^,]+),([^,]+),([^,]+)")
                if id then
                    breakdowns[id] = {
                        condition = math.clamp(1.0 - (math.max(tonumber(stage) or 1, 1) - 1) / 3, 0, 1),
                        isVisible = (tonumber(isVisible) == 1),
                        isSelectedForRepair = (tonumber(isSelected) == 1),
                        isActive = true,
                        resumeTimer = 0,
                        source = randomSource
                    }
                else
                    id, stage = string.match(part, "([^,]+),([^,]+)")
                    if id then
                        breakdowns[id] = {
                            condition = math.clamp(1.0 - (math.max(tonumber(stage) or 1, 1) - 1) / 3, 0, 1),
                            isVisible = false,
                            isSelectedForRepair = true,
                            isActive = true,
                            resumeTimer = 0,
                            source = randomSource
                        }
                    end
                end
            end
        end
        end
    end
    return breakdowns
end

-- ==========================================================
--                   STRING FORMATTING
-- ==========================================================

-- service --------------------------------------------------

function ADS_Utils.formatFinishTime(finishTime, daysToAdd)
   if finishTime == nil then
        return ""
    end
    
    local finishTimeHours, finishTimeMinutes = ADS_Utils.convertHoursToHoursAndMinutes(finishTime)
    local daysText = ""

    if daysToAdd == 1 then
        daysText = g_i18n:getText('ads_spec_tomorrow_at')
    elseif daysToAdd == 2 then
        daysText =  g_i18n:getText('ads_spec_day_after_tommorow_at')
    elseif daysToAdd > 2 then
        daysText = g_i18n:getText('ads_spec_in_days_at')
        daysText = string.gsub(daysText, "{days}", daysToAdd)
    end

    return string.format("%s%02d:%02d", daysText, finishTimeHours, finishTimeMinutes)
end

function ADS_Utils.formatDuration(duration)
    if duration == nil then
        return ""
    end
    local durationHours, durationMinutes = ADS_Utils.convertHoursToHoursAndMinutes(duration)
    local days = math.floor(durationHours / 24)
    local daysText = ""
    if days > 0 then
        durationHours = durationHours - days * 24
        daysText = string.format("%s %s ", days, g_i18n:getText('ads_spec_day_s'))
    end

    local durationText = ""
    if durationHours == 0 and durationMinutes > 0 then
        durationText = string.format(g_i18n:getText('ads_spec_duration_format_minutes'), durationMinutes, g_i18n:getText('ads_spec_minute_s'))
    elseif durationHours > 0 and durationMinutes == 0 then
        durationText = string.format(g_i18n:getText('ads_spec_duration_format_hours'), durationHours, g_i18n:getText('ads_spec_hour_s'))
    elseif durationHours > 0 and durationMinutes > 0 then
        local hoursText = string.format(g_i18n:getText('ads_spec_duration_format_hours'), durationHours, g_i18n:getText('ads_spec_hour_s'))
        local minutesText = string.format(g_i18n:getText('ads_spec_duration_format_minutes'), durationMinutes, g_i18n:getText('ads_spec_minute_s'))
        durationText = string.format(g_i18n:getText('ads_spec_duration_format_combined'), hoursText, minutesText)
    end

    return string.format("%s%s", daysText, durationText)
end

-- condition and service levels -----------------------------

function ADS_Utils.formatCondition(condition, isCompleteInspection)
    condition = tonumber(condition)
    if condition == nil then
        return g_i18n:getText("ads_spec_state_unknown")
    end
    condition = math.clamp(condition, 0, 1)
    if isCompleteInspection then
        return string.format("%.0f%%", condition * 100)
    end
    local damage = 1.0 - condition
    local STATES = AdvancedDamageSystem.STATES
    if damage > 0.8 then
        return g_i18n:getText(STATES.TERRIBLE)
    elseif damage > 0.6 then
        return g_i18n:getText(STATES.BAD)
    elseif damage > 0.4 then
        return g_i18n:getText(STATES.NORMAL)
    elseif damage > 0.2 then
        return g_i18n:getText(STATES.GOOD)
    else
        return g_i18n:getText(STATES.EXCELLENT)
    end
end

function ADS_Utils.getServiceIntervalRemainingRatio(service)
    local threshold = math.clamp(tonumber(ADS_Config.MAINTENANCE.SERVICE_EXPIRED_THRESHOLD) or 0.5, 0.0, 0.9999)
    local activeRange = math.max(1.0 - threshold, 0.0001)
    return math.clamp(((tonumber(service) or 0.0) - threshold) / activeRange, 0.0, 1.0)
end

function ADS_Utils.formatService(service, isCompleteInspection)
    service = tonumber(service)
    if service == nil then
        return g_i18n:getText("ads_spec_state_unknown")
    end
    if isCompleteInspection then
        return string.format("%.0f%%", ADS_Utils.getServiceIntervalRemainingRatio(service) * 100)
    end
    local STATES = AdvancedDamageSystem.STATES
    if service >= 0.9 then
        return g_i18n:getText(STATES.OPTIMAL)
    elseif service >= 0.7 then
        return g_i18n:getText(STATES.GOOD)
    elseif service >= 0.6 then
        return g_i18n:getText(STATES.RECOMMENDED)
    elseif service >= 0.5 then
        return g_i18n:getText(STATES.REQUIRED)
    else
        return g_i18n:getText(STATES.OVERDUE)
    end
end

-- time -----------------------------------------------------

function ADS_Utils.formatTimeAgo(pastDate) -- expects a table with year and month fields, returns a localized string like "5 months ago" or "This month"
    if type(pastDate) ~= "table" or not pastDate.year or not pastDate.month then
        return g_i18n:getText('ads_spec_never')
    end

    local env = g_currentMission and g_currentMission.environment
    if not env then
        return ""
    end

    local currentMonthsTotal = env.currentYear * 12 + env.currentPeriod
    local pastMonthsTotal = pastDate.year * 12 + pastDate.month

    local monthsAgo = math.max(0, currentMonthsTotal - pastMonthsTotal)

    if monthsAgo == 0 then
        return g_i18n:getText('ads_spec_this_month')
    else
        return string.format(
            g_i18n:getText('ads_spec_months_ago_format'), 
            monthsAgo, 
            g_i18n:getText('ads_spec_months_ago_unit')
        )
    end
end

-- operating hours ---------------------------------------------------

function ADS_Utils.formatOperatingHours(currentHours, intervalHours)
    return string.format("%.1f / %.1f %s", currentHours, intervalHours, g_i18n:getText('ads_spec_op_hours_short'))
end


function ADS_Utils.getFormattedServiceIntervalText(vehicle)
    local interval = vehicle ~= nil and vehicle.getServiceInterval ~= nil
        and vehicle:getServiceInterval()
        or ADS_Config.MAINTENANCE.INTERVAL
    local roundedInterval = math.floor(interval * 2 + 0.5) / 2
    if roundedInterval % 1 == 0 then
        return string.format(g_i18n:getText('ads_spec_service_interval_format'), string.format("%.0f", roundedInterval))
    end
    return string.format(g_i18n:getText('ads_spec_service_interval_format'), string.format("%.1f", roundedInterval))
end

-- others ---------------------------------------------------------------

function ADS_Utils.getValueLabel(value, ideal, high, mid, low, ...)
-- getValueLabel(63, 90, 75, 50, 25, "Excellent", "Good", "Average", "Poor", "Critical")
    local labels = {...}
    if value >= ideal then
        return labels[1]
    elseif value >= high then
        return labels[2]
    elseif value >= mid then
        return labels[3]
    elseif value >= low then
        return labels[4]
    else
        return labels[5]
    end
end

function ADS_Utils.getValueLabelInverted(value, ideal, low, mid, high, ...)
-- getValueLabelInverted(63, 10, 25, 50, 75, "Excellent", "Good", "Average", "Poor", "Critical")
    local labels = {...}
    if value <= ideal then
        return labels[1]
    elseif value <= low then
        return labels[2]
    elseif value <= mid then
        return labels[3]
    elseif value <= high then
        return labels[4]
    else
        return labels[5]
    end
end

-- reliabolity and maintenability ------------------------------------

function ADS_Utils.formatReliability(value)
    if value < 1.0 then return g_i18n:getText('ads_spec_state_budget')
    elseif value < 1.1 then return g_i18n:getText('ads_spec_state_standart')
    elseif value < 1.2 then return g_i18n:getText('ads_spec_state_premium')
    else return g_i18n:getText('ads_spec_state_legendary') end        
end


function ADS_Utils.formatMaintainability(value)
    if value < 1.0 then return g_i18n:getText('ads_spec_state_low')
    elseif value < 1.1 then return g_i18n:getText('ads_spec_state_average')
    elseif value < 1.2 then return g_i18n:getText('ads_spec_state_high')
    else return g_i18n:getText('ads_spec_state_workhorse') end        
end

-- ==========================================================
--                   COLORS FORMATTING
-- ==========================================================

local COLOR_IDEAL  = {0.12, 0.88, 0.0, 1.0}  -- super green
local COLOR_GREEN  = {0.3, 0.7, 0.0, 1.0}    -- green
local COLOR_YELLOW = {0.85, 0.78, 0.2, 1.0}  -- yellow
local COLOR_ORANGE = {0.85, 0.5, 0.15, 1.0}  -- orange
local COLOR_RED    = {0.8, 0.2, 0.2, 1.0}    -- red

local DEFAULT_COLOR_LEVELS = {0.8, 0.6, 0.4, 0.2}

local function lerpColor(a, b, t)
    return {
        a[1] + (b[1] - a[1]) * t,
        a[2] + (b[2] - a[2]) * t,
        a[3] + (b[3] - a[3]) * t,
        a[4] + (b[4] - a[4]) * t,
    }
end

function ADS_Utils.getValueColor(value, ideal, high, mid, low, smooth)
    local c

    if smooth then
        if value >= ideal then
            c = COLOR_IDEAL
        elseif value >= high then
            local t = 1.0 - (value - high) / (ideal - high)
            c = lerpColor(COLOR_IDEAL, COLOR_GREEN, t)
        elseif value >= mid then
            local t = 1.0 - (value - mid) / (high - mid)
            c = lerpColor(COLOR_GREEN, COLOR_YELLOW, t)
        elseif value >= low then
            local t = 1.0 - (value - low) / (mid - low)
            c = lerpColor(COLOR_YELLOW, COLOR_ORANGE, t)
        else
            local t = math.min(1.0, (low - value) / low)
            c = lerpColor(COLOR_ORANGE, COLOR_RED, t)
        end
    else
        if value >= ideal then
            c = COLOR_IDEAL
        elseif value >= high then
            c = COLOR_GREEN
        elseif value >= mid then
            c = COLOR_YELLOW
        elseif value >= low then
            c = COLOR_ORANGE
        else
            c = COLOR_RED
        end
    end

    return c[1], c[2], c[3], c[4]
end

function ADS_Utils.getValueColorInverted(value, ideal, low, mid, high, smooth)
    local c

    if smooth then
        if value <= ideal then
            c = COLOR_IDEAL
        elseif value <= low then
            local t = (value - ideal) / (low - ideal)
            c = lerpColor(COLOR_IDEAL, COLOR_GREEN, t)
        elseif value <= mid then
            local t = (value - low) / (mid - low)
            c = lerpColor(COLOR_GREEN, COLOR_YELLOW, t)
        elseif value <= high then
            local t = (value - mid) / (high - mid)
            c = lerpColor(COLOR_YELLOW, COLOR_ORANGE, t)
        else
            local t = math.min(1.0, (value - high) / high)
            c = lerpColor(COLOR_ORANGE, COLOR_RED, t)
        end
    else
        if value <= ideal then
            c = COLOR_IDEAL
        elseif value <= low then
            c = COLOR_GREEN
        elseif value <= mid then
            c = COLOR_YELLOW
        elseif value <= high then
            c = COLOR_ORANGE
        else
            c = COLOR_RED
        end
    end

    return c[1], c[2], c[3], c[4]
end

-- ==========================================================
--                  STATE TEXT FORMATTING
-- ==========================================================
-- Each public formatter returns displayText, colorTable.
-- Pass showPercent=true to return a percentage instead of the localized state name.

local function getLocalizedStateText(key, fallback)
    local text = g_i18n ~= nil and g_i18n:getText(key) or nil
    if text == nil or text == "" or text == key then
        return fallback or key or "-"
    end
    return text
end

local function copyStateColor(color)
    return {color[1], color[2], color[3], color[4]}
end

local function formatStatePercent(value)
    return string.format("%d%%", math.floor(math.clamp(value, 0, 1) * 100 + 0.5))
end

local function getConditionStateColor(value)
    local normalized = tonumber(value)
    if normalized == nil then
        return nil
    end

    normalized = math.clamp(normalized, 0, 1)
    return {ADS_Utils.getValueColor(normalized, 1.0, 0.8, 0.6, 0.4, true)}
end

function ADS_Utils.formatComponentWearState(resource, showPercent)
    local normalized = tonumber(resource)
    if normalized == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local wear = 1 - normalized
    local textKey
    local fallback
    if wear <= 0.01 then
        textKey, fallback = "ads_state_component_wear_none", "None"
    elseif wear < 0.20 then
        textKey, fallback = "ads_state_component_wear_insignificant", "Insignificant"
    elseif wear < 0.40 then
        textKey, fallback = "ads_state_component_wear_low", "Low"
    elseif wear < 0.60 then
        textKey, fallback = "ads_state_component_wear_moderate", "Moderate"
    elseif wear < 0.80 then
        textKey, fallback = "ads_state_component_wear_high", "High"
    elseif wear < 1 then
        textKey, fallback = "ads_state_component_wear_critical", "Critical"
    else
        textKey, fallback = "ads_state_component_wear_complete", "Complete"
    end

    local text = showPercent == true
        and formatStatePercent(wear)
        or getLocalizedStateText(textKey, fallback)
    return text, getConditionStateColor(normalized)
end

function ADS_Utils.formatComponentEfficiencyState(efficiency, showPercent)
    local normalized = tonumber(efficiency)
    if normalized == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local textKey
    local fallback
    if normalized >= 1 then
        textKey, fallback = "ads_state_component_efficiency_nominal", "Nominal"
    elseif normalized >= 0.80 then
        textKey, fallback = "ads_state_component_efficiency_reduced", "Reduced"
    elseif normalized >= 0.60 then
        textKey, fallback = "ads_state_component_efficiency_insufficient", "Insufficient"
    elseif normalized >= 0.40 then
        textKey, fallback = "ads_state_component_efficiency_unsatisfactory", "Unsatisfactory"
    elseif normalized >= 0.20 then
        textKey, fallback = "ads_state_component_efficiency_critical", "Critical"
    else
        textKey, fallback = "ads_state_component_efficiency_inoperable", "Inoperable"
    end

    local text = showPercent == true
        and formatStatePercent(normalized)
        or getLocalizedStateText(textKey, fallback)
    return text, getConditionStateColor(normalized)
end

function ADS_Utils.formatComponentOverallState(resource, isBroken, showPercent)
    local normalized = tonumber(resource)
    if normalized == nil then
        if isBroken == true then
            return getLocalizedStateText("ads_state_component_overall_broken", "Faulty"), copyStateColor(COLOR_RED)
        end
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local textKey
    local fallback
    local color
    if isBroken == true then
        textKey, fallback = "ads_state_component_overall_broken", "Faulty"
        color = COLOR_RED
    elseif normalized >= 0.99 then
        textKey, fallback = "ads_state_component_overall_full_resource", "Full service life"
        color = COLOR_IDEAL
    elseif normalized > 0.80 then
        textKey, fallback = "ads_state_component_overall_high_resource", "High service life"
        color = COLOR_GREEN
    elseif normalized > 0.60 then
        textKey, fallback = "ads_state_component_overall_good_resource", "Good service life"
        color = COLOR_GREEN
    elseif normalized > 0.40 then
        textKey, fallback = "ads_state_component_overall_average_resource", "Average service life"
        color = COLOR_YELLOW
    elseif normalized > 0.20 then
        textKey, fallback = "ads_state_component_overall_low_resource", "Low service life"
        color = COLOR_ORANGE
    elseif normalized > 0 then
        textKey, fallback = "ads_state_component_overall_critical_resource", "Critical service life"
        color = COLOR_RED
    else
        textKey, fallback = "ads_state_component_overall_resource_exhausted", "Service life exhausted"
        color = COLOR_RED
    end

    local text = showPercent == true
        and formatStatePercent(normalized)
        or getLocalizedStateText(textKey, fallback)
    return text, copyStateColor(color)
end

function ADS_Utils.formatFluidQualityState(quality, showPercent)
    local normalized = tonumber(quality)
    if normalized == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local textKey
    local fallback
    local color
    if normalized >= 0.80 then
        textKey, fallback = "ads_state_fluid_quality_excellent", "Excellent"
        color = COLOR_IDEAL
    elseif normalized >= 0.65 then
        textKey, fallback = "ads_state_fluid_quality_good", "Good"
        color = COLOR_GREEN
    elseif normalized >= 0.50 then
        textKey, fallback = "ads_state_fluid_quality_satisfactory", "Satisfactory"
        color = COLOR_YELLOW
    elseif normalized >= 0.25 then
        textKey, fallback = "ads_state_fluid_quality_critical", "Critical"
        color = COLOR_ORANGE
    else
        textKey, fallback = "ads_state_fluid_quality_unacceptable", "Unacceptable"
        color = COLOR_RED
    end

    local text = showPercent == true
        and formatStatePercent(normalized)
        or getLocalizedStateText(textKey, fallback)
    return text, copyStateColor(color)
end

function ADS_Utils.formatFluidLevelState(level, showPercent)
    local normalized = tonumber(level)
    if normalized == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local textKey
    local fallback
    local color
    if normalized >= 0.85 then
        textKey, fallback = "ads_state_fluid_level_normal", "Normal"
        color = COLOR_GREEN
    elseif normalized >= 0.80 then
        textKey, fallback = "ads_state_fluid_level_near_minimum", "Near minimum"
        color = COLOR_YELLOW
    else
        textKey, fallback = "ads_state_fluid_level_below_normal", "Below normal"
        color = COLOR_RED
    end

    local text = showPercent == true
        and formatStatePercent(normalized)
        or getLocalizedStateText(textKey, fallback)
    return text, copyStateColor(color)
end

function ADS_Utils.formatFluidOverallState(level, quality, showPercent, rawLubricationThreshold)
    local normalizedLevel = tonumber(level)
    local normalizedQuality = tonumber(quality)
    if normalizedLevel ~= nil then
        normalizedLevel = math.clamp(normalizedLevel, 0, 1)
    end
    if normalizedQuality ~= nil then
        normalizedQuality = math.clamp(normalizedQuality, 0, 1)
    end

    local textKey
    local fallback
    local color
    local percentValue
    local harmfulRawLubrication = normalizedLevel ~= nil
        and normalizedQuality ~= nil
        and rawLubricationThreshold ~= nil
        and math.min(normalizedLevel, normalizedQuality) < rawLubricationThreshold
    if harmfulRawLubrication
        or (normalizedQuality ~= nil and normalizedQuality < 0.50) then
        textKey, fallback = "ads_state_fluid_overall_replace_required", "Replacement required"
        color = COLOR_RED
        percentValue = normalizedQuality or 1
    elseif normalizedLevel ~= nil and normalizedLevel < 0.80 then
        textKey, fallback = "ads_state_fluid_overall_top_up_required", "Top-up required"
        color = COLOR_RED
        percentValue = normalizedLevel
    elseif normalizedQuality ~= nil and normalizedQuality < 0.65 then
        textKey, fallback = "ads_state_fluid_overall_replacement_soon", "Replace soon"
        color = COLOR_ORANGE
        percentValue = normalizedQuality
    elseif normalizedLevel ~= nil and normalizedLevel < 0.85 then
        textKey, fallback = "ads_state_fluid_overall_near_minimum", "Near minimum"
        color = COLOR_YELLOW
        percentValue = normalizedLevel
    elseif normalizedLevel == nil or normalizedQuality == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    else
        textKey, fallback = "ads_state_fluid_overall_normal", "Normal"
        color = COLOR_GREEN
        percentValue = math.min(
            normalizedLevel,
            normalizedQuality
        )
    end

    local text = showPercent == true
        and formatStatePercent(percentValue)
        or getLocalizedStateText(textKey, fallback)
    return text, copyStateColor(color)
end

function ADS_Utils.formatFilterCloggingState(clogging, showPercent)
    local normalized = tonumber(clogging)
    if normalized == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local textKey
    local fallback
    local color
    if normalized <= 0.01 then
        textKey, fallback = "ads_state_filter_contamination_none", "None"
        color = COLOR_IDEAL
    elseif normalized < 0.35 then
        textKey, fallback = "ads_state_filter_contamination_insignificant", "Insignificant"
        color = COLOR_GREEN
    elseif normalized < 0.50 then
        textKey, fallback = "ads_state_filter_contamination_moderate", "Moderate"
        color = COLOR_YELLOW
    elseif normalized < 0.65 then
        textKey, fallback = "ads_state_filter_contamination_high", "High"
        color = COLOR_ORANGE
    else
        textKey, fallback = "ads_state_filter_contamination_critical", "Critical"
        color = COLOR_RED
    end

    local text = showPercent == true
        and formatStatePercent(normalized)
        or getLocalizedStateText(textKey, fallback)
    return text, copyStateColor(color)
end

function ADS_Utils.formatBatteryHealthState(health, showPercent)
    local normalized = tonumber(health)
    if normalized == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local textKey
    local fallback
    local color
    if normalized <= 0.35 then
        textKey, fallback = "ads_state_battery_health_worn", "Worn out"
        color = COLOR_RED
    elseif normalized <= 0.50 then
        textKey, fallback = "ads_state_battery_health_near_worn", "Near end of life"
        color = COLOR_YELLOW
    else
        textKey, fallback = "ads_state_battery_health_normal", "Normal"
        color = COLOR_GREEN
    end

    local text = showPercent == true
        and formatStatePercent(normalized)
        or getLocalizedStateText(textKey, fallback)
    return text, copyStateColor(color)
end

function ADS_Utils.formatBatteryChargeState(charge, showPercent)
    local normalized = tonumber(charge)
    if normalized == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local textKey
    local fallback
    local color
    if normalized <= 0.20 then
        textKey, fallback = "ads_state_battery_charge_critical", "Critically discharged"
        color = COLOR_RED
    elseif normalized <= 0.50 then
        textKey, fallback = "ads_state_battery_charge_low", "Low charge"
        color = COLOR_YELLOW
    else
        textKey, fallback = "ads_state_battery_charge_normal", "Charged"
        color = COLOR_GREEN
    end

    local text = showPercent == true
        and formatStatePercent(normalized)
        or getLocalizedStateText(textKey, fallback)
    return text, copyStateColor(color)
end

function ADS_Utils.formatLubricationLevelState(level, showPercent)
    local normalized = tonumber(level)
    if normalized == nil then
        return getLocalizedStateText("ads_spec_state_unknown", "Unknown"), nil
    end

    normalized = math.clamp(normalized, 0, 1)
    local textKey
    local fallback
    local color
    if normalized < 0.50 then
        textKey, fallback = "ads_state_lubrication_level_required", "Lubrication required"
        color = COLOR_RED
    elseif normalized < 0.65 then
        textKey, fallback = "ads_state_lubrication_level_soon", "Lubrication required soon"
        color = COLOR_YELLOW
    else
        textKey, fallback = "ads_state_lubrication_level_normal", "Normal"
        color = COLOR_GREEN
    end

    local text = showPercent == true
        and formatStatePercent(normalized)
        or getLocalizedStateText(textKey, fallback)
    return text, copyStateColor(color)
end

-- ==========================================================
--                  GENERIC HELPERS
-- ==========================================================

local SAVEGAME_OPTIONAL_FLOAT_SENTINEL = -1

function ADS_Utils.normalizeBoolValue(value, defaultValue)
    if value == nil then
        return defaultValue == true
    end

    if type(value) == "boolean" then
        return value
    end

    if type(value) == "number" then
        return value ~= 0
    end

    if type(value) == "string" then
        local v = string.lower(value)
        if v == "false" or v == "0" or v == "off" or v == "no" then
            return false
        end
        if v == "true" or v == "1" or v == "on" or v == "yes" then
            return true
        end
    end

    return value and true or false
end

function ADS_Utils.normalizeNumberValue(value, defaultValue)
    if value == nil then
        return defaultValue
    end

    local num = tonumber(value)
    if num == nil then
        return defaultValue
    end

    return num
end

function ADS_Utils.encodeOptionalFloat(value)
    if value == nil then
        return SAVEGAME_OPTIONAL_FLOAT_SENTINEL
    end

    local num = tonumber(value)
    if num == nil then
        return SAVEGAME_OPTIONAL_FLOAT_SENTINEL
    end

    return num
end

function ADS_Utils.decodeOptionalFloat(value)
    local num = tonumber(value)
    if num == nil or num < 0 then
        return nil
    end

    return num
end

function ADS_Utils.parseCsvList(csvString)
    local result = {}
    if csvString == nil or csvString == "" then
        return result
    end

    for item in string.gmatch(csvString, "([^,]+)") do
        local trimmed = tostring(item):gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed ~= "" then
            table.insert(result, trimmed)
        end
    end

    return result
end

function ADS_Utils.serializeEffectSnapshot(effects)
    local entries = {}
    if effects == nil then
        return ""
    end

    for effectId, effectData in pairs(effects) do
        local key = tostring(effectId or "")
        if key ~= "" then
            local encodedValue = ""

            if type(effectData) == "table" then
                local numericValue = tonumber(effectData.value)
                if numericValue ~= nil then
                    encodedValue = string.format("%.6f", numericValue)
                end
            elseif type(effectData) == "number" then
                encodedValue = string.format("%.6f", effectData)
            end

            table.insert(entries, string.format("%s|%s", key, tostring(encodedValue)))
        end
    end

    table.sort(entries)
    return table.concat(entries, ";")
end

function ADS_Utils.deserializeEffectSnapshot(serialized)
    local result = {}
    if serialized == nil or serialized == "" then
        return result
    end

    if not string.find(serialized, "|") then
        for _, effectId in ipairs(ADS_Utils.parseCsvList(serialized)) do
            result[effectId] = true
        end
        return result
    end

    for entry in string.gmatch(serialized, "([^;]+)") do
        local effectId, rawValue = string.match(entry, "([^|]+)|([^|]*)")
        if effectId ~= nil and effectId ~= "" then
            local value = tonumber(rawValue)
            if value ~= nil then
                result[effectId] = {
                    id = effectId,
                    value = value
                }
            else
                result[effectId] = true
            end
        end
    end

    return result
end

function ADS_Utils.getSystemNameByKey(systems, systemKey)
    if systems == nil then
        return tostring(systemKey)
    end

    local normalized = string.lower(tostring(systemKey))
    for enumKey, systemName in pairs(systems) do
        if string.lower(tostring(enumKey)) == normalized then
            return systemName
        end
    end

    return tostring(systemKey)
end

function ADS_Utils.serializeNumericMap(valueMap)
    local entries = {}
    if valueMap == nil then
        return ""
    end

    for key, value in pairs(valueMap) do
        local numericValue = tonumber(value)
        if numericValue ~= nil then
            table.insert(entries, string.format("%s|%.6f", tostring(key), numericValue))
        end
    end

    table.sort(entries)
    return table.concat(entries, ";")
end

function ADS_Utils.deserializeNumericMap(serialized)
    local result = {}
    if serialized == nil or serialized == "" then
        return result
    end

    local separator = ";"
    if not string.find(serialized, ";") then
        separator = ","
    end
    local pattern = "([^" .. separator .. "]+)"

    for entry in string.gmatch(serialized, pattern) do
        local key, valueStr = string.match(entry, "([^|]+)|([^|]+)")
        if key ~= nil then
            local numericValue = tonumber(valueStr)
            if numericValue ~= nil then
                result[key] = numericValue
            end
        end
    end

    return result
end

function ADS_Utils.getSystemKey(systems, systemName)
    if systems == nil then
        return ""
    end
    return string.lower(ADS_Utils.getNameByValue(systems, systemName) or "")
end

function ADS_Utils.shallowCopy(original)
    local result = {}
    if type(original) ~= "table" then
        return result
    end
    for key, value in pairs(original) do
        result[key] = value
    end
    return result
end

function ADS_Utils.deepCopy(original, seen)
    if type(original) ~= "table" then
        return original
    end

    seen = seen or {}
    if seen[original] ~= nil then
        return seen[original]
    end

    local result = {}
    seen[original] = result

    for key, value in pairs(original) do
        local copiedKey = ADS_Utils.deepCopy(key, seen)
        result[copiedKey] = ADS_Utils.deepCopy(value, seen)
    end

    return result
end

function ADS_Utils.createConsumablesSnapshot(consumables)
    local snapshot = {}

    for consumableKey, state in pairs(consumables or {}) do
        if type(state) == "table" then
            local stateSnapshot = {}
            for stateKey, value in pairs(state) do
                local numericValue = tonumber(value)
                if numericValue ~= nil then
                    stateSnapshot[stateKey] = numericValue
                end
            end
            snapshot[consumableKey] = stateSnapshot
        end
    end

    return snapshot
end

function ADS_Utils.serializeConsumablesSnapshot(consumables)
    local flattened = {}

    for consumableKey, state in pairs(ADS_Utils.createConsumablesSnapshot(consumables)) do
        for stateKey, value in pairs(state) do
            flattened[string.format("%s.%s", tostring(consumableKey), tostring(stateKey))] = value
        end
    end

    return ADS_Utils.serializeNumericMap(flattened)
end

function ADS_Utils.deserializeConsumablesSnapshot(serialized)
    local snapshot = {}

    for flattenedKey, value in pairs(ADS_Utils.deserializeNumericMap(serialized)) do
        local consumableKey, stateKey = string.match(flattenedKey, "^([^.]+)%.(.+)$")
        if consumableKey ~= nil and stateKey ~= nil then
            snapshot[consumableKey] = snapshot[consumableKey] or {}
            snapshot[consumableKey][stateKey] = value
        end
    end

    return snapshot
end

function ADS_Utils.serializeComponentSnapshot(components)
    local entries = {}

    for componentId, state in pairs(components or {}) do
        if type(state) == "table" then
            entries[#entries + 1] = table.concat({
                ADS_Utils.encodeDelimitedString(componentId),
                string.format("%.6f", tonumber(state.resource) or 1),
                string.format("%.6f", tonumber(state.condition) or 1),
                string.format("%.6f", tonumber(state.stress) or 0),
                string.format("%.6f", tonumber(state.efficiency) or 1),
                ADS_Utils.encodeDelimitedString(state.partType or ""),
                ADS_Utils.encodeDelimitedString(state.resourceState or state.conditionState or "")
            }, ",")
        end
    end

    table.sort(entries)
    return table.concat(entries, ";")
end

function ADS_Utils.deserializeComponentSnapshot(serialized)
    local result = {}

    for entry in string.gmatch(tostring(serialized or ""), "([^;]+)") do
        local fields = {}
        for field in string.gmatch(entry .. ",", "(.-),") do
            fields[#fields + 1] = field
        end

        if #fields == 7 then
            local componentId = ADS_Utils.decodeDelimitedString(fields[1])
            if componentId ~= "" then
                local resourceState = ADS_Utils.decodeDelimitedString(fields[7])
                result[componentId] = {
                    resource = tonumber(fields[2]) or 1,
                    condition = tonumber(fields[3]) or 1,
                    stress = tonumber(fields[4]) or 0,
                    efficiency = tonumber(fields[5]) or 1,
                    partType = ADS_Utils.decodeDelimitedString(fields[6]),
                    resourceState = resourceState,
                    conditionState = resourceState
                }
            end
        end
    end

    return result
end

-- ==========================================================
--           MAINTENANCE LOG STREAM SERIALIZATION
-- ==========================================================

function ADS_Utils.serializeMaintenanceLogEntry(entry)
    if entry == nil then return "" end
    local cd = entry.conditionData or {}
    local serializedComponents = ADS_Utils.encodeDelimitedString(
        ADS_Utils.serializeComponentSnapshot(cd.components)
    )
    local serializedBreakdowns = ADS_Utils.encodeDelimitedString(ADS_Utils.serializeBreakdowns(cd.activeBreakdowns or {}))
    local serializedSelectedBreakdowns = ADS_Utils.encodeDelimitedString(table.concat(cd.selectedBreakdowns or {}, ","))
    local serializedEffects = ADS_Utils.encodeDelimitedString(ADS_Utils.serializeEffectSnapshot(cd.activeEffects))
    local activeIndicatorIds = {}
    for indicatorId, isActive in pairs(cd.activeIndicators or {}) do
        if isActive then
            table.insert(activeIndicatorIds, tostring(indicatorId))
        end
    end
    table.sort(activeIndicatorIds)
    local serializedIndicators = ADS_Utils.encodeDelimitedString(table.concat(activeIndicatorIds, ","))
    local serializedConsumables = ADS_Utils.encodeDelimitedString(
        ADS_Utils.serializeConsumablesSnapshot(cd.consumables)
    )
    local parts = {
        tostring(entry.id or 0),
        tostring(entry.type or ""),
        tostring(entry.price or 0),
        ADS_Utils.serializeDate(entry.date),
        tostring(entry.location or "UNKNOWN"),
        tostring(entry.optionOne or "NONE"),
        tostring(entry.optionTwo or "NONE"),
        tostring(entry.optionThree or false),
        tostring(ADS_Utils.normalizeBoolValue(entry.isVisible, true)),
        tostring(ADS_Utils.normalizeBoolValue(entry.isCompleted, true)),
        tostring(ADS_Utils.normalizeBoolValue(entry.isLegacyEntry, false)),
        tostring(cd.year or 0),
        tostring(cd.operatingHours or 0),
        tostring(cd.age or 0),
        tostring(ADS_Utils.encodeOptionalFloat(cd.condition)),
        tostring(ADS_Utils.encodeOptionalFloat(cd.service)),
        tostring(cd.reliability or 1),
        tostring(cd.maintainability or 1),
        serializedComponents,
        tostring(cd.batterySoc or 1),
        serializedEffects,
        serializedBreakdowns,
        serializedSelectedBreakdowns,
        serializedIndicators,
        tostring(cd.batteryHealth or 1),
        serializedConsumables,
        ADS_Utils.encodeDelimitedString(entry.procedureType or ""),
        ADS_Utils.encodeDelimitedString(entry.targetId or ""),
        ADS_Utils.encodeDelimitedString(entry.breakdownId or ""),
        tostring(entry.workOrderId or 0),
        tostring(entry.inspectionLevel or 0),
        ADS_Utils.encodeDelimitedString(entry.inspectionSnapshot or "")
    }
    return table.concat(parts, "|")
end

function ADS_Utils.deserializeMaintenanceLogEntry(serialized)
    if serialized == nil or serialized == "" then return nil end
    local parts = {}
    for part in string.gmatch(serialized .. "|", "(.-)|") do
        table.insert(parts, part)
    end
    if #parts < 11 then return nil end

    local result = {
        id = tonumber(parts[1]) or 0,
        type = parts[2] ~= "" and parts[2] or nil,
        price = tonumber(parts[3]) or 0,
        date = ADS_Utils.deserializeDate(parts[4]),
        location = parts[5] ~= "" and parts[5] or "UNKNOWN",
        optionOne = parts[6] ~= "" and parts[6] or "NONE",
        optionTwo = parts[7] ~= "" and parts[7] or "NONE",
        optionThree = ADS_Utils.normalizeBoolValue(parts[8], false),
        isVisible = ADS_Utils.normalizeBoolValue(parts[9], true),
        isCompleted = ADS_Utils.normalizeBoolValue(parts[10], true),
        isLegacyEntry = ADS_Utils.normalizeBoolValue(parts[11], false),
        conditionData = {
            year = tonumber(parts[12]) or 0,
            operatingHours = tonumber(parts[13]) or 0,
            age = tonumber(parts[14]) or 0,
            condition = ADS_Utils.decodeOptionalFloat(parts[15]),
            service = ADS_Utils.decodeOptionalFloat(parts[16]),
            reliability = tonumber(parts[17]) or 1,
            maintainability = tonumber(parts[18]) or 1,
            components = ADS_Utils.deserializeComponentSnapshot(
                ADS_Utils.decodeDelimitedString(parts[19] or "")
            ),
            systems = {},
            batterySoc = tonumber(parts[20]) or 1,
            batteryHealth = tonumber(parts[25]) or 1,
            consumables = ADS_Utils.deserializeConsumablesSnapshot(
                ADS_Utils.decodeDelimitedString(parts[26] or "")
            ),
            activeBreakdowns = ADS_Utils.deserializeBreakdowns(ADS_Utils.decodeDelimitedString(parts[22] or "")),
            selectedBreakdowns = ADS_Utils.parseCsvList(ADS_Utils.decodeDelimitedString(parts[23] or "")),
            activeEffects = ADS_Utils.deserializeEffectSnapshot(ADS_Utils.decodeDelimitedString(parts[21] or "")),
            activeIndicators = {}
        },
        procedureType = ADS_Utils.decodeDelimitedString(parts[27] or ""),
        targetId = ADS_Utils.decodeDelimitedString(parts[28] or ""),
        breakdownId = ADS_Utils.decodeDelimitedString(parts[29] or ""),
        workOrderId = tonumber(parts[30]) or 0,
        inspectionLevel = tonumber(parts[31]) or 0,
        inspectionSnapshot = ADS_Utils.decodeDelimitedString(parts[32] or "")
    }
    for _, indicatorId in ipairs(ADS_Utils.parseCsvList(ADS_Utils.decodeDelimitedString(parts[24] or ""))) do
        if indicatorId ~= nil and indicatorId ~= "" then
            result.conditionData.activeIndicators[indicatorId] = true
        end
    end
    return result
end
