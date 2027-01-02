ADS_Utils = {}

-- isClient alone is not reliable on a dedicated host. Remote clients can
-- have server information too, so never use that table alone as a signal.
function ADS_Utils.isHeadlessServer()
    return g_dedicatedServer ~= nil or g_isDedicatedServer == true
        or (g_dedicatedServerInfo ~= nil and g_server ~= nil and g_client == nil)
end

-- ADS producers can also run before the client HUD has been installed.
-- Leave the mission's warning method untouched for the game and other mods.
function ADS_Utils.showWarning(text, durationMs, key)
    if ADS_Utils.isHeadlessServer() or not text or text == "" then return end
    local hud = ADS_Main and ADS_Main.hud
    if hud and hud.addWarning then
        hud:addWarning(text, durationMs, key)
    elseif g_currentMission and g_currentMission.showBlinkingWarning then
        local id = key == "ads_battery_terminals_disconnected_warning" and "ADS_BatteryTerminalsDisconnected" or nil
        g_currentMission:showBlinkingWarning(text, durationMs, id)
    end
end

function ADS_Utils.showWarningKey(key, durationMs, group)
    if ADS_Utils.isHeadlessServer() then return end
    if group and AdvancedDamageSystem and AdvancedDamageSystem.getWarningMessagesEnabled
        and not AdvancedDamageSystem.getWarningMessagesEnabled(group) then return end
    ADS_Utils.showWarning(g_i18n:getText(key), durationMs, key)
end

-- ==========================================================
--                   NUMBER SERIALIZATION
-- ==========================================================

--- Match native float32 serialization before pricing/signing replicated values.
function ADS_Utils.toFloat32(value)
    if value == 0 or value ~= value then return value end
    local sign = value < 0 and -1 or 1
    local magnitude = math.abs(value)
    if magnitude >= 2 ^ 128 - 2 ^ 103 then return sign * math.huge end
    local step = math.max(2 ^ (math.floor(math.log(magnitude) / math.log(2)) - 23), 2 ^ -149)
    local scaled = magnitude / step
    local whole = math.floor(scaled)
    local fraction = scaled - whole
    if fraction > 0.5 or (fraction == 0.5 and whole % 2 ~= 0) then whole = whole + 1 end
    return sign * whole * step
end

-- ==========================================================
--                VEHICLE UPDATE STREAMS
-- ==========================================================

-- A dirty flag requests a write but can be shared by several specializations.
-- Track delivery attempts by logical group, separately for every connection.
-- Unacknowledged updates repeat at growing intervals, then every five minutes.
local SYNC_REPEAT_DELAYS_MS = { 1500, 5000, 20000, 60000, 300000 }

function ADS_Utils.getSyncRecords(spec, connection, groups)
    spec.adsSyncRecords = spec.adsSyncRecords or setmetatable({}, { __mode = "k" })
    local records = spec.adsSyncRecords[connection]
    if records == nil then
        records = {}
        for _, group in ipairs(groups) do
            records[group] = {revision = -1}
        end
        spec.adsSyncRecords[connection] = records
    end
    return records
end

function ADS_Utils.markFullStateSent(spec, connection, groups)
    for group, record in pairs(ADS_Utils.getSyncRecords(spec, connection, groups)) do
        record.revision = spec["adsSyncRevision_" .. group] or 0
        record.repeatAt = nil
        record.repeatRaised = nil
    end
end

local function syncFlag(spec, group)
    if group == "odometer" then return spec.adsDirtyFlag_vehicleState end
    if group == "exclusion" then return spec.dirtyFlag end
    if group == "inspection" then return spec.adsDirtyFlag_maintenance end
    return spec["adsDirtyFlag_" .. group]
end

-- Before an implement has a join baseline, only seed groups selected by the
-- engine. Motor vehicles have always sent all groups in this fallback case.
function ADS_Utils.getSyncMask(spec, records, group, initialMask)
    local record = records[group]
    local revision = spec["adsSyncRevision_" .. group] or 0
    local now = g_time or 0
    if record.revision < revision then
        if record.revision == -1 and initialMask ~= nil then
            local flag = syncFlag(spec, group)
            if flag == nil or bitAND(initialMask, flag) == 0 then return 0 end
        end
        record.revision = revision
        record.repeatIndex = 1
    elseif record.repeatAt ~= nil and now >= record.repeatAt then
        record.repeatIndex = math.min(record.repeatIndex + 1, #SYNC_REPEAT_DELAYS_MS)
    else
        return 0
    end
    record.repeatAt = now + SYNC_REPEAT_DELAYS_MS[record.repeatIndex]
    record.repeatRaised = nil
    if spec.adsNextRepeatAt == nil or record.repeatAt < spec.adsNextRepeatAt then
        spec.adsNextRepeatAt = record.repeatAt
    end
    return syncFlag(spec, group)
end

-- Only scan connections at a deadline. An earlier deadline left behind by a
-- newer change or a rejoin is harmless. Request each retry once until written.
function ADS_Utils.raiseDueRepeats(vehicle, spec)
    if spec.adsNextRepeatAt == nil or g_time == nil or g_time < spec.adsNextRepeatAt then return end
    spec.adsNextRepeatAt = nil
    local raised = 0
    for _, records in pairs(spec.adsSyncRecords) do
        for group, record in pairs(records) do
            local due = record.repeatAt
            if due ~= nil and not record.repeatRaised then
                if g_time >= due then
                    record.repeatRaised = true
                    -- All recipients share the engine's object mask.
                    local flag = syncFlag(spec, group)
                    if bitAND(raised, flag) == 0 then
                        raised = raised + flag
                        vehicle:raiseDirtyFlags(flag)
                    end
                elseif spec.adsNextRepeatAt == nil or due < spec.adsNextRepeatAt then
                    spec.adsNextRepeatAt = due
                end
            end
        end
    end
end

-- ==========================================================
--                        NETWORK ACCESS
-- ==========================================================

local function getConnectionUserId(connection)
    local users = g_currentMission ~= nil and g_currentMission.userManager or nil
    if connection == nil or users == nil then
        return nil
    end
    return users:getUserIdByConnection(connection)
end

function ADS_Utils.getConnectionUser(connection)
    local userId = getConnectionUserId(connection)
    if userId == nil then
        return nil
    end
    return g_currentMission.userManager:getUserByUserId(userId), userId
end

-- Network ownership may come from the towing vehicle. Match the user of
-- this cab instead, including for releases from a former driver.
function ADS_Utils.connectionDrivesVehicle(connection, vehicle)
    local cab = vehicle and vehicle.spec_enterable
    if cab == nil or not vehicle.isServer or connection == nil or connection:getIsServer()
        or vehicle.getIsControlled == nil or not vehicle:getIsControlled() then
        return false
    end
    local userId = getConnectionUserId(connection)
    return userId ~= nil and userId == cab.controllerUserId
end

-- Active input can extend to another cab in the chain, and passengers may
-- have control bindings. Enterable.isEntered belongs to the local driver only.
function ADS_Utils.isLocalVehicleDriver(vehicle)
    local cab = vehicle and vehicle.spec_enterable
    return cab ~= nil and cab.isEntered == true and cab.isControlled == true
        and vehicle.isClient and not ADS_Utils.isHeadlessServer()
        and g_localPlayer ~= nil and g_localPlayer.userId ~= nil and cab.controllerUserId == g_localPlayer.userId
end

function ADS_Utils.connectionOwnsVehicle(connection, vehicle)
    if connection == nil or vehicle == nil or connection:getIsServer() then
        return false
    end
    local userId = getConnectionUserId(connection)
    if userId == nil or g_farmManager == nil then
        return false
    end
    local farm = g_farmManager:getFarmByUserId(userId)
    return farm ~= nil and vehicle:getOwnerFarmId() == farm.farmId
end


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

function ADS_Utils.serializeBreakdowns(breakdownsTable, preservePrecision)
    local parts = {}
    for id, breakdown in pairs(breakdownsTable) do
        local visible = breakdown.isVisible and 1 or 0
        local selected = breakdown.isSelectedForRepair and 1 or 0
        local componentId = ADS_Utils.encodeDelimitedString(breakdown.componentId or "")
        local breakdownProgress = math.clamp(tonumber(breakdown.breakdownProgress) or 0.0, 0.0, 1.0)
        -- Rounding to 1 would disable repair before the failure is terminal.
        local nearTerminal = componentId ~= "" and breakdownProgress >= 0.99995 and breakdownProgress < 1
        -- Four decimals can round a running engine up to the shutdown threshold.
        local exact = preservePrecision or nearTerminal
        if id == "OVERHEAT_PROTECTION" then
            local stop = ADS_Config.RUNTIME_STATES.OVERHEAT_PROTECTION.ENGINE_STOP_PROGRESS
            exact = exact or (breakdownProgress >= stop - 0.00005 and breakdownProgress < stop)
        elseif ADS_Config and ADS_Config.HARVEST_PROCESSING_BY_FAULT and ADS_Config.HARVEST_PROCESSING_BY_FAULT[id] then
            -- Saving just under a lamp threshold must not advance the warning on reload.
            local unit = ADS_Config.COMPONENTS.HARVEST.THRESHING
            exact = exact or (breakdownProgress >= unit.WARNING_PROGRESS - 0.00005 and breakdownProgress < unit.WARNING_PROGRESS)
                or (breakdownProgress >= unit.CRITICAL_PROGRESS - 0.00005 and breakdownProgress < unit.CRITICAL_PROGRESS)
        elseif id == "HARVEST_DRIVE_FAILURE" then
            local warning = ADS_Config.COMPONENTS.HARVEST.DRIVE.LAMP_PROGRESS
            exact = exact or (breakdownProgress >= warning - 0.00005 and breakdownProgress < warning)
        end
        local format = exact and "v4,%s,%d,%d,%s,%.17g" or "v4,%s,%d,%d,%s,%.4f"
        local system = string.format(format, id, visible, selected, componentId, breakdownProgress)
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
    if breakdownString == nil or breakdownString == "" then
        return breakdowns
    end
    
    for part in string.gmatch(breakdownString, "([^;]+)") do
        local version, id, isVisible, isSelected, componentId, storedValue = string.match(
            part, "^(v[34]),([^,]+),([^,]+),([^,]+),([^,]*),([^,]+)$"
        )
        if version ~= nil then
            local breakdownProgress = tonumber(storedValue)
            if version == "v3" then
                breakdownProgress = 1.0 - (breakdownProgress or 1.0)
            end
            breakdowns[id] = {
                breakdownProgress = math.clamp(breakdownProgress or 0.0, 0.0, 1.0),
                isVisible = tonumber(isVisible) == 1,
                isSelectedForRepair = tonumber(isSelected) == 1,
                componentId = ADS_Utils.decodeDelimitedString(componentId or "")
            }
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
    
    local totalMinutes = math.floor(finishTime * 60 + 0.5)
    daysToAdd = (daysToAdd or 0) + math.floor(totalMinutes / (24 * 60))
    local finishTimeHours = math.floor(totalMinutes / 60) % 24
    local finishTimeMinutes = totalMinutes % 60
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

-- Compact duration for layouts with a fixed narrow slot, such as the inspection
-- cards: hours and minutes as H:MM, which stays understandable next to the
-- duration icon without the long localized wording.
function ADS_Utils.formatDurationShort(duration)
    if duration == nil then
        return ""
    end
    local durationHours, durationMinutes = ADS_Utils.convertHoursToHoursAndMinutes(duration)
    if durationMinutes >= 60 then
        durationHours = durationHours + 1
        durationMinutes = 0
    end

    return string.format("%d:%02d", durationHours, durationMinutes)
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

function ADS_Utils.formatVehicleDate(date) -- expects a table with day, month and year fields, returns a localized date like "15 Mar 2027"
    if type(date) ~= "table" or not date.year or not date.month then
        return g_i18n:getText('ads_spec_never')
    end

    local month = math.floor(tonumber(date.month) or 1)
    local monthName = g_i18n ~= nil and g_i18n:formatPeriod(month, true) or tostring(month)
    return string.format("%02d %s %d",
        math.floor(tonumber(date.day) or 1),
        monthName,
        math.floor(tonumber(date.year) or 0))
end

-- temperature -------------------------------------------------------

--- Converts Celsius to the unit in the local player's game settings.
--- For presentation only: simulation, saves and streams stay in Celsius.
function ADS_Utils.getDisplayTemperature(celsius)
    if g_gameSettings:getValue(GameSettings.SETTING.USE_FAHRENHEIT) then
        return celsius * 9 / 5 + 32, "F"
    end
    return celsius, "C"
end

-- operating hours ---------------------------------------------------

-- GIANTS getXMLFloat wraps the integer part at 2^32 even though the XML
-- text still contains the full value. Keep the existing FLOAT save schema.
function ADS_Utils.readXMLMilliseconds(xmlFile, path, fallback)
    if xmlFile.handle ~= nil and getXMLString ~= nil then
        local raw = getXMLString(xmlFile.handle, path)
        if raw ~= nil then return tonumber(raw) or fallback end
    end
    local value = xmlFile:getValue(path)
    return tonumber(value) or fallback
end

local XML_WRAP_MS = 4294967296

-- onPostLoad precedes the native meter restore. Compare both saved values,
-- never a live meter or the current time scale. IOT meters diverge by design.
function ADS_Utils.readRealOperatingTime(vehicle, xmlFile, key)
    local ms = ADS_Utils.readXMLMilliseconds(xmlFile, key .. "#realOperatingTime")
    if not vehicle.isServer or ms == nil or ms < 0 or ms >= XML_WRAP_MS
        or g_modIsLoaded == nil or g_modIsLoaded["FS25_ingameTimeOperatingHours"] then
        return ms
    end
    local vehicleKey = key:match("^(.*)%.[^.]+$")
    local seconds = vehicleKey and xmlFile:getValue(vehicleKey .. "#operatingTime")
    if not (seconds and seconds > 0 and seconds < math.huge) then return ms end
    local nativeMs = seconds * 1000
    local gap = nativeMs - ms
    local offset = math.floor(gap / XML_WRAP_MS + 0.5) * XML_WRAP_MS
    -- Both meters round independently to Float32, one in seconds and one
    -- in milliseconds. Require a whole wrap within their rounding error.
    if offset > 0 and math.abs(gap - offset) <= nativeMs * 2^-23 then
        return ms + offset, offset
    end
    return ms
end

function ADS_Utils.getOperatingHours(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local operatingTime = spec ~= nil and tonumber(spec.realOperatingTime) or nil
    if (operatingTime == nil or operatingTime <= 0) and vehicle ~= nil and vehicle.getOperatingTime ~= nil then
        operatingTime = tonumber(vehicle:getOperatingTime())
    end
    if (operatingTime == nil or operatingTime <= 0) and vehicle ~= nil then
        operatingTime = tonumber(vehicle.operatingTime)
    end

    return math.max(operatingTime or 0, 0) / (60 * 60 * 1000)
end

-- Only Enterable vehicles expose the game's formatter.
function ADS_Utils.formatVehicleOperatingHours(vehicle)
    local formatted = vehicle ~= nil and vehicle.getFormattedOperatingTime ~= nil
        and vehicle:getFormattedOperatingTime() or nil
    return formatted or string.format("%.1f", ADS_Utils.getOperatingHours(vehicle))
end

function ADS_Utils.formatOperatingHours(currentHours, intervalHours)
    return string.format("%.1f / %.1f %s", currentHours, intervalHours, g_i18n:getText('ads_spec_op_hours_short'))
end

-- IOT changes presentation only; service settings and counters use real hours.
function ADS_Utils.getServiceIntervalDisplayScale()
    if g_modIsLoaded == nil or not g_modIsLoaded["FS25_ingameTimeOperatingHours"] then
        return 1
    end
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local timeScale = missionInfo ~= nil and tonumber(missionInfo.timeScale) or nil
    return timeScale ~= nil and timeScale > 0 and timeScale < math.huge and timeScale or 1
end

-- Inspection and workshop show the same live counter, independent of condition reports.
function ADS_Utils.formatConsumableReplacementHours(vehicle, consumable)
    local replacementHours = tonumber(consumable ~= nil and consumable.lastReplacementOperatingHours)
    if replacementHours == nil or consumable.installed == false then
        return "-"
    end

    local elapsedHours = math.max(ADS_Utils.getOperatingHours(vehicle) - replacementHours, 0)
    return string.format("%.1f %s", elapsedHours * ADS_Utils.getServiceIntervalDisplayScale(),
        g_i18n:getText("ads_ws_hours_unit"))
end

function ADS_Utils.getServiceIntervalDisplayHours(vehicle)
    local elapsed = vehicle ~= nil and vehicle.getServiceIntervalElapsedHours ~= nil
        and (tonumber(vehicle:getServiceIntervalElapsedHours()) or 0) or 0
    local interval = vehicle ~= nil and vehicle.getServiceInterval ~= nil
        and (tonumber(vehicle:getServiceInterval()) or 0)
        or ADS_Config.getConsumablesWearIntervalHours()
    local scale = ADS_Utils.getServiceIntervalDisplayScale()
    return elapsed * scale, interval * scale
end

function ADS_Utils.formatServiceInterval(vehicle)
    return ADS_Utils.formatOperatingHours(ADS_Utils.getServiceIntervalDisplayHours(vehicle))
end


local SERVICE_INTERVAL_NORMAL_COLOR = {1, 1, 1, 1}

-- Shared reminder colors for the dashboard and fleet table.
function ADS_Utils.getServiceIntervalColor(elapsedHours, intervalHours)
    local colors = ADS_VehiclePerformance.COLORS
    if intervalHours <= 0 then
        return SERVICE_INTERVAL_NORMAL_COLOR
    end

    local progress = elapsedHours / intervalHours
    if progress > 1 then
        return colors.CRITICAL
    elseif progress >= ADS_Config.MAINTENANCE.SERVICE_INTERVAL_WARNING_FRACTION then
        return colors.WARNING
    end
    return SERVICE_INTERVAL_NORMAL_COLOR
end

-- reliabolity and maintenability ------------------------------------

function ADS_Utils.formatReliability(value)
    if value < 1.0 then return g_i18n:getText('ads_spec_state_budget')
    elseif value < 1.1 then return g_i18n:getText('ads_spec_state_standart')
    elseif value < 1.2 then return g_i18n:getText('ads_spec_state_premium')
    else return g_i18n:getText('ads_spec_state_legendary') end        
end


function ADS_Utils.formatMaintainability(value)
    return g_i18n:getText(ADS_Utils.getMaintainabilityLocalizationKey(value))
end

--- Localization key for a maintainability value or minimum threshold. Rules
--- pass this key through reasonArgs so every UI formats the same level name.
function ADS_Utils.getMaintainabilityLocalizationKey(value)
    value = tonumber(value) or 1
    if value < 1.0 then return 'ads_spec_state_low'
    elseif value < 1.1 then return 'ads_spec_state_average'
    elseif value < 1.2 then return 'ads_spec_state_high'
    else return 'ads_spec_state_workhorse' end
end

-- ==========================================================
--                   COLORS FORMATTING
-- ==========================================================

local COLOR_IDEAL  = {0.12, 0.88, 0.0, 1.0}  -- super green
local COLOR_GREEN  = {0.3, 0.7, 0.0, 1.0}    -- green
local COLOR_YELLOW = {0.85, 0.78, 0.2, 1.0}  -- yellow
local COLOR_ORANGE = {0.85, 0.5, 0.15, 1.0}  -- orange
local COLOR_RED    = {0.8, 0.2, 0.2, 1.0}    -- red

-- Shared warning orange for GUI rows and cards that need to distinguish a
-- workshop rule block from an ordinary unavailable procedure.
ADS_Utils.COLOR_ORANGE = COLOR_ORANGE
ADS_Utils.COLOR_GREEN = COLOR_GREEN
-- The green of the dealer workshop type; positive workshop messages (the
-- warranty) use it so they match the workshop window.
ADS_Utils.COLOR_WORKSHOP_POSITIVE = {0.482, 0.726, 0.098, 1}
ADS_Utils.COLOR_YELLOW = COLOR_YELLOW
ADS_Utils.COLOR_RED = COLOR_RED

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

-- ==========================================================
--                  GENERIC HELPERS
-- ==========================================================

local SAVEGAME_OPTIONAL_FLOAT_SENTINEL = -1

---Deletes every audio source below a cloned node. Other mods may link looping
---samples to an item's root. The sound manager only controls the original:
---a clone of such a source has no owner that could keep it silent or stop it.
function ADS_Utils.removeClonedAudio(node)
    -- Backwards, because deleting a child shifts the indices after it.
    for index = getNumOfChildren(node) - 1, 0, -1 do
        local child = getChildAt(node, index)
        if getHasClassId(child, ClassIds.AUDIO_SOURCE) then
            delete(child)
        else
            ADS_Utils.removeClonedAudio(child)
        end
    end
end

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

-- Numeric metadata that recorded readings need beside the effect value, in
-- their saved order. Fields may only be appended. The seed fields appear where
-- sowing or material delivery can fail apart from the soil tools. A header adds
-- what reaches its drive and cylinders and what leaks from its own tank.
local EFFECT_SNAPSHOT_METADATA = {
    TRANSMISSION_RATIO_MODIFIER = {"maxSpeed", "maxSpeedLimit"},
    IMPLEMENT_WORK_AREA_SKIP = {"mode", "period", "duration",
        "seedValue", "seedMode", "seedPeriod", "seedDuration"},
    IMPLEMENT_HYDRAULIC_SPEED_MODIFIER = {"driveValue", "cylinderValue"},
    IMPLEMENT_HYDRAULIC_LEAK_RATE = {"ownRate"}
}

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

            local entry = string.format("%s|%s", key, tostring(encodedValue))
            local fields = EFFECT_SNAPSHOT_METADATA[key]
            if fields ~= nil and type(effectData) == "table" then
                local metadata = type(effectData.metadata) == "table" and effectData.metadata or {}
                local hasMetadata, encoded = false, ""
                for _, field in ipairs(fields) do
                    local value = tonumber(metadata[field])
                    hasMetadata = hasMetadata or value ~= nil
                    encoded = encoded .. "|" .. (value ~= nil and string.format("%.6f", value) or "")
                end
                if hasMetadata then entry = entry .. encoded end
            end

            table.insert(entries, entry)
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
        local effectId, rawValue, rawMetadata = string.match(entry .. "||", "^([^|]+)|([^|]*)|(.*)$")
        if effectId ~= nil and effectId ~= "" then
            local value = tonumber(rawValue)
            local metadata = nil
            local fields, index = EFFECT_SNAPSHOT_METADATA[effectId] or {}, 0
            for rawField in string.gmatch(rawMetadata, "([^|]*)|") do
                index = index + 1
                local number = fields[index] ~= nil and tonumber(rawField) or nil
                if number ~= nil then
                    metadata = metadata or {}
                    metadata[fields[index]] = number
                end
            end
            if value ~= nil or metadata ~= nil then
                result[effectId] = {id = effectId, value = value, metadata = metadata}
            else
                result[effectId] = true
            end
        end
    end

    return result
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
            -- Snapshots are numeric only, so the tier string is persisted as
            -- its index. Legacy entries without it simply show no badge.
            local tierIndex = ADS_Consumables ~= nil
                and ADS_Consumables.getTierIndex ~= nil
                and ADS_Consumables.getTierIndex(state.tier) or nil
            if tierIndex ~= nil then
                stateSnapshot.tierIndex = tierIndex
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
        -- Legacy inspection snapshots can still contain the retired meter reading.
        if consumableKey ~= nil and stateKey ~= nil and consumableKey ~= "seedMeterCleanliness" then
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
                "v2",
                ADS_Utils.encodeDelimitedString(componentId),
                string.format("%.6f", tonumber(state.resource) or 1),
                string.format("%.6f", tonumber(state.breakdownProgress) or 0),
                string.format("%.6f", tonumber(state.stress) or 0),
                string.format("%.6f", tonumber(state.efficiency) or 1),
                ADS_Utils.encodeDelimitedString(state.partType or ""),
                ADS_Utils.encodeDelimitedString(state.resourceState or "")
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

        local isCurrentVersion = #fields == 8 and fields[1] == "v2"
        local isLegacyVersion = #fields == 7
        if isCurrentVersion or isLegacyVersion then
            local offset = isCurrentVersion and 1 or 0
            local componentId = ADS_Utils.decodeDelimitedString(fields[1 + offset])
            if componentId ~= "" then
                local storedProgress = tonumber(fields[3 + offset])
                if isLegacyVersion then
                    storedProgress = 1.0 - (storedProgress or 1.0)
                end
                local resourceState = ADS_Utils.decodeDelimitedString(fields[7 + offset])
                result[componentId] = {
                    resource = tonumber(fields[2 + offset]) or 1,
                    breakdownProgress = math.clamp(storedProgress or 0, 0, 1),
                    stress = tonumber(fields[4 + offset]) or 0,
                    efficiency = tonumber(fields[5 + offset]) or 1,
                    partType = ADS_Utils.decodeDelimitedString(fields[6 + offset]),
                    resourceState = resourceState
                }
            end
        end
    end

    return result
end

-- ==========================================================
--           MAINTENANCE LOG STREAM SERIALIZATION
-- ==========================================================

-- Quote adjustment lines (a warranty discount, a night surcharge) stored in
-- procedure records and maintenance log entries: id, labelKey, kind and
-- amount per line, with the optional requestedAmount of a trimmed discount
-- line. The fields are joined with "~" and the lines with ";". Field values
-- go through encodeDelimitedString, which does not escape "~", so it becomes
-- %7E afterwards (decodeDelimitedString already reverses that). Lines saved
-- before this escaping carry no "~" in their fields and parse unchanged.
local function encodePriceLineField(value)
    return (ADS_Utils.encodeDelimitedString(value):gsub("~", "%%7E"))
end

function ADS_Utils.serializePriceLines(lines)
    local entries = {}
    for _, line in ipairs(lines or {}) do
        local fields = {
            encodePriceLineField(line.id or ""),
            encodePriceLineField(line.labelKey or ""),
            encodePriceLineField(line.kind or ""),
            string.format("%.6f", tonumber(line.amount) or 0)
        }
        if line.requestedAmount ~= nil then
            fields[5] = string.format("%.6f", tonumber(line.requestedAmount) or 0)
        end
        entries[#entries + 1] = table.concat(fields, "~")
    end
    return table.concat(entries, ";")
end

function ADS_Utils.deserializePriceLines(serialized)
    if serialized == nil or serialized == "" then
        return nil
    end
    local lines = {}
    for entry in string.gmatch(serialized, "([^;]+)") do
        local fields = {}
        for field in string.gmatch(entry .. "~", "(.-)~") do
            fields[#fields + 1] = field
        end
        if #fields == 4 or #fields == 5 then
            local line = {
                id = ADS_Utils.decodeDelimitedString(fields[1]),
                labelKey = ADS_Utils.decodeDelimitedString(fields[2]),
                kind = ADS_Utils.decodeDelimitedString(fields[3]),
                amount = tonumber(fields[4]) or 0
            }
            if #fields == 5 then
                line.requestedAmount = tonumber(fields[5]) or 0
            end
            lines[#lines + 1] = line
        end
    end
    return #lines > 0 and lines or nil
end

-- Money amount with an explicit sign for the quote adjustment lines.
function ADS_Utils.formatSignedMoney(amount)
    amount = tonumber(amount) or 0
    return (amount < 0 and "-" or "+")
        .. g_i18n:formatMoney(math.abs(amount), 0, true, false)
end

local MAINTENANCE_LOG_CODECS = {
    number = {
        encode = function(value, defaultValue) return tostring(value or defaultValue) end,
        decode = function(value, defaultValue) return tonumber(value) or defaultValue end
    },
    string = {
        encode = function(value, defaultValue) return tostring(value or defaultValue) end,
        decode = function(value, defaultValue) return value ~= nil and value ~= "" and value or defaultValue end
    },
    nullableString = {
        encode = function(value) return tostring(value or "") end,
        decode = function(value) return value ~= nil and value ~= "" and value or nil end
    },
    rawBoolean = {
        encode = function(value, defaultValue) return tostring(value or defaultValue) end,
        decode = function(value, defaultValue)
            return ADS_Utils.normalizeBoolValue(value, defaultValue)
        end
    },
    boolean = {
        encode = function(value, defaultValue)
            return tostring(ADS_Utils.normalizeBoolValue(value, defaultValue))
        end,
        decode = function(value, defaultValue)
            return ADS_Utils.normalizeBoolValue(value, defaultValue)
        end
    },
    date = {
        encode = function(value) return ADS_Utils.serializeDate(value) end,
        decode = function(value) return ADS_Utils.deserializeDate(value) end
    },
    optionalFloat = {
        encode = function(value) return tostring(ADS_Utils.encodeOptionalFloat(value)) end,
        decode = function(value) return ADS_Utils.decodeOptionalFloat(value) end
    },
    encodedString = {
        encode = function(value, defaultValue)
            return ADS_Utils.encodeDelimitedString(value or defaultValue)
        end,
        decode = function(value)
            return ADS_Utils.decodeDelimitedString(value or "")
        end
    },
    components = {
        encode = function(value)
            return ADS_Utils.encodeDelimitedString(ADS_Utils.serializeComponentSnapshot(value))
        end,
        decode = function(value)
            return ADS_Utils.deserializeComponentSnapshot(ADS_Utils.decodeDelimitedString(value or ""))
        end
    },
    effects = {
        encode = function(value)
            return ADS_Utils.encodeDelimitedString(ADS_Utils.serializeEffectSnapshot(value))
        end,
        decode = function(value)
            return ADS_Utils.deserializeEffectSnapshot(ADS_Utils.decodeDelimitedString(value or ""))
        end
    },
    breakdowns = {
        encode = function(value)
            return ADS_Utils.encodeDelimitedString(ADS_Utils.serializeBreakdowns(value or {}))
        end,
        decode = function(value)
            return ADS_Utils.deserializeBreakdowns(ADS_Utils.decodeDelimitedString(value or ""))
        end
    },
    list = {
        encode = function(value)
            return ADS_Utils.encodeDelimitedString(table.concat(value or {}, ","))
        end,
        decode = function(value)
            return ADS_Utils.parseCsvList(ADS_Utils.decodeDelimitedString(value or ""))
        end
    },
    indicators = {
        encode = function(value)
            local activeIds = {}
            for indicatorId, isActive in pairs(value or {}) do
                if isActive then
                    activeIds[#activeIds + 1] = tostring(indicatorId)
                end
            end
            table.sort(activeIds)
            return ADS_Utils.encodeDelimitedString(table.concat(activeIds, ","))
        end,
        decode = function(value)
            local activeIndicators = {}
            local decoded = ADS_Utils.decodeDelimitedString(value or "")
            for _, indicatorId in ipairs(ADS_Utils.parseCsvList(decoded)) do
                if indicatorId ~= "" then
                    activeIndicators[indicatorId] = true
                end
            end
            return activeIndicators
        end
    },
    consumables = {
        encode = function(value)
            return ADS_Utils.encodeDelimitedString(ADS_Utils.serializeConsumablesSnapshot(value))
        end,
        decode = function(value)
            return ADS_Utils.deserializeConsumablesSnapshot(ADS_Utils.decodeDelimitedString(value or ""))
        end
    },
    priceLines = {
        encode = function(value)
            return ADS_Utils.encodeDelimitedString(ADS_Utils.serializePriceLines(value))
        end,
        decode = function(value)
            return ADS_Utils.deserializePriceLines(ADS_Utils.decodeDelimitedString(value or ""))
        end
    }
}

local MAINTENANCE_LOG_SCHEMA = {
    { "entry", "id", "number", 0 },
    { "entry", "type", "nullableString" },
    { "entry", "price", "number", 0 },
    { "entry", "date", "date" },
    { "entry", "location", "string", "UNKNOWN" },
    { "entry", "optionOne", "string", "NONE" },
    { "entry", "optionTwo", "string", "NONE" },
    { "entry", "optionThree", "rawBoolean", false },
    { "entry", "isVisible", "boolean", true },
    { "entry", "isCompleted", "boolean", true },
    { "entry", "isLegacyEntry", "boolean", false },
    { "condition", "year", "number", 0 },
    { "condition", "operatingHours", "number", 0 },
    { "condition", "age", "number", 0 },
    { "condition", "condition", "optionalFloat" },
    { "condition", "service", "optionalFloat" },
    { "condition", "reliability", "number", 1 },
    { "condition", "maintainability", "number", 1 },
    { "condition", "components", "components" },
    { "condition", "batterySoc", "number", 1 },
    { "condition", "activeEffects", "effects" },
    { "condition", "activeBreakdowns", "breakdowns" },
    { "condition", "selectedBreakdowns", "list" },
    { "condition", "activeIndicators", "indicators" },
    { "condition", "batteryHealth", "number", 1 },
    { "condition", "consumables", "consumables" },
    { "entry", "procedureType", "encodedString", "" },
    { "entry", "targetId", "encodedString", "" },
    { "entry", "breakdownId", "encodedString", "" },
    { "entry", "workOrderId", "number", 0 },
    { "entry", "inspectionLevel", "number", 0 },
    { "entry", "inspectionSnapshot", "encodedString", "" },
    -- Append optional fields so older saves and serialized entries retain
    -- their field positions and decode with safe defaults.
    { "entry", "priceLines", "priceLines" },
    { "entry", "isManualService", "boolean", false },
    { "entry", "liters", "number", 0 },
    { "entry", "operatingHours", "optionalFloat" },
    { "entry", "unknownHistory", "boolean", false },
    { "entry", "servicedConsumables", "consumables" },
    { "entry", "attachmentId", "encodedString" },
    { "entry", "attachmentInspection", "encodedString" }
}
local LAST_REQUIRED_LOG_FIELD = #MAINTENANCE_LOG_SCHEMA - 2

function ADS_Utils.serializeMaintenanceLogEntry(entry)
    if entry == nil then return "" end

    local cd = entry.conditionData or {}
    local parts = {}
    for index, definition in ipairs(MAINTENANCE_LOG_SCHEMA) do
        local source = definition[1] == "condition" and cd or entry
        local codec = MAINTENANCE_LOG_CODECS[definition[3]]
        if entry.isManualService == true and (definition[1] == "condition"
            or definition[2] == "inspectionLevel" or definition[2] == "inspectionSnapshot") then
            -- Keep the established field positions without transmitting a snapshot.
            parts[index] = ""
        else
            local value = source[definition[2]]
            if entry.isManualService == true and definition[2] == "operatingHours" then
                value = value or cd.operatingHours
            end
            parts[index] = codec.encode(value, definition[4])
        end
    end
    -- The trailing attachment fields are only present where they are used.
    for index = #MAINTENANCE_LOG_SCHEMA, LAST_REQUIRED_LOG_FIELD + 1, -1 do
        if parts[index] ~= "" then break end
        parts[index] = nil
    end
    return table.concat(parts, "|")
end

function ADS_Utils.deserializeMaintenanceLogEntry(serialized)
    if serialized == nil or serialized == "" then return nil end

    local parts = {}
    for part in string.gmatch(serialized .. "|", "(.-)|") do
        parts[#parts + 1] = part
    end
    if #parts < 11 then return nil end

    local result = {
        conditionData = { systems = {} }
    }

    for index, definition in ipairs(MAINTENANCE_LOG_SCHEMA) do
        local target = definition[1] == "condition" and result.conditionData or result
        local codec = MAINTENANCE_LOG_CODECS[definition[3]]
        target[definition[2]] = codec.decode(parts[index], definition[4])
    end
    if result.attachmentId == "" then result.attachmentId = nil end
    if result.attachmentInspection == "" then result.attachmentInspection = nil end
    if result.isManualService == true then
        result.operatingHours = result.operatingHours or result.conditionData.operatingHours
        result.conditionData = nil
        result.inspectionLevel = nil
        result.inspectionSnapshot = nil
    end
    return result
end

-- ==========================================================
--                     TIER BADGES
-- ==========================================================

-- Solid rounded chip shown after a part or consumable name. Component tiers
-- reuse the consumable palette: aftermarket green, OEM blue, premium purple.
-- Values are linear (the renderer converts them to sRGB), so they are picked
-- to read as muted UI colors: forest green, steel blue, violet and slate grey.
ADS_Utils.TIER_BADGES = {
    consumable = {
        LIZARD = {
            textKey = "ads_ws_quality_lizard",
            fallback = "Lizard",
            color = {0.08, 0.20, 0.05, 1}
        },
        ORIGINAL = {
            textKey = "ads_ws_quality_original",
            fallback = "Original",
            color = {0.07, 0.16, 0.34, 1}
        },
        PREMIUM = {
            textKey = "ads_ws_quality_premium",
            fallback = "Premium",
            color = {0.20, 0.11, 0.37, 1}
        }
    },
    -- Lubrication points: the cartridge slots carry grease types, so the
    -- chip names the type (CONSUMABLES.GREASE_TYPES) in the color of its label band.
    grease = {
        LIZARD = {
            textKey = "ads_grease_badge_lizard",
            fallback = "Universal",
            color = {0.08, 0.20, 0.05, 1}
        },
        ORIGINAL = {
            textKey = "ads_grease_badge_original",
            fallback = "Heavy-duty",
            color = {0.11, 0.11, 0.12, 1}
        },
        PREMIUM = {
            textKey = "ads_grease_badge_premium",
            fallback = "Bearing",
            color = {0.03, 0.12, 0.36, 1}
        }
    },
    component = {
        USED = {
            textKey = "ads_spec_part_types_used",
            fallback = "Used",
            color = {0.13, 0.13, 0.15, 1}
        },
        AFTERMARKET = {
            textKey = "ads_spec_part_types_aftermarket",
            fallback = "Aftermarket",
            color = {0.08, 0.20, 0.05, 1}
        },
        OEM = {
            textKey = "ads_spec_part_types_oem",
            fallback = "OEM",
            color = {0.07, 0.16, 0.34, 1}
        },
        PREMIUM = {
            textKey = "ads_spec_part_types_premium",
            fallback = "Premium",
            color = {0.20, 0.11, 0.37, 1}
        }
    }
}

local function getTierBadgeKey(tierKind, tier)
    local badges = ADS_Utils.TIER_BADGES[tierKind]
    if badges == nil or tier == nil then
        return nil
    end
    local requested = string.upper(tostring(tier))
    if badges[requested] ~= nil then
        return requested
    end
    -- Component states store the localization key of the part type.
    if tierKind == "component"
        and AdvancedDamageSystem ~= nil
        and AdvancedDamageSystem.PART_TYPES ~= nil then
        local partTypeKey = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, tier)
        if partTypeKey ~= nil and badges[partTypeKey] ~= nil then
            return partTypeKey
        end
    end
    return nil
end

--- consumableKey (optional): a lubrication point shows the grease type
--- instead of the consumable tier.
function ADS_Utils.getTierBadge(tierKind, tier, consumableKey)
    if tierKind == "consumable" and consumableKey ~= nil and ADS_Consumables ~= nil
        and ADS_Consumables.LUBRICATION_KEYS ~= nil and ADS_Consumables.LUBRICATION_KEYS[consumableKey] == true then
        tierKind = "grease"
    end
    local badgeKey = getTierBadgeKey(tierKind, tier)
    local presentation = badgeKey ~= nil
        and ADS_Utils.TIER_BADGES[tierKind][badgeKey] or nil
    if presentation == nil then
        return nil
    end

    local text = g_i18n:getText(presentation.textKey)
    if text == nil or text == "" or text == presentation.textKey then
        text = presentation.fallback
    end
    return {text = text, color = presentation.color}
end

-- A component under warranty at the dealer carries this chip after its tier.
-- Emerald keeps it apart from the forest green of the aftermarket tier.
ADS_Utils.WARRANTY_BADGE = {
    textKey = "ads_ws_badge_part_warranty",
    fallback = "Warranty",
    color = {0.02, 0.17, 0.11, 1}
}

function ADS_Utils.getWarrantyBadge()
    local presentation = ADS_Utils.WARRANTY_BADGE
    local text = g_i18n:getText(presentation.textKey)
    if text == nil or text == "" or text == presentation.textKey then
        text = presentation.fallback
    end
    return {text = text, color = presentation.color}
end

-- Fixed-size parts (air filter, battery) are sold in size grades, so their rows
-- carry the grade next to the name. One hue with a lightness step per grade
-- keeps a size from reading as a quality tier: the size says what fits the
-- vehicle, the tier how good the part is. The label is the grade letter, which
-- is written the same in every language.
ADS_Utils.CONSUMABLE_SIZE_BADGES = {
    S = {color = {0.05, 0.14, 0.17, 1}},
    M = {color = {0.05, 0.19, 0.23, 1}},
    L = {color = {0.05, 0.25, 0.30, 1}}
}

---Size chip (S, M or L) for a size grade letter, or nil.
function ADS_Utils.getSizeBadge(grade)
    if grade == nil then
        return nil
    end
    local normalized = string.upper(tostring(grade))
    local presentation = ADS_Utils.CONSUMABLE_SIZE_BADGES[normalized]
    if presentation == nil then
        return nil
    end
    return {text = normalized, color = presentation.color}
end

function ADS_Utils.getVehicleNameBadge(vehicle, modelOnly)
    local name
    if modelOnly and vehicle.getName ~= nil then
        name = vehicle:getName()
    end
    if name == nil or name == "" then
        name = (vehicle.getFullName ~= nil and vehicle:getFullName())
            or (vehicle.getName ~= nil and vehicle:getName()) or nil
    end
    if name == nil or name == "" then return nil end
    return {text = name, color = ADS_Utils.CONSUMABLE_SIZE_BADGES.M.color}
end

---Size chip (S, M or L) of a graded consumable, or nil for a part without a
---size grade. The grade comes from the vehicle profile, so every dialog shows
---the letter of the part the vehicle actually takes.
function ADS_Utils.getConsumableSizeBadge(vehicle, consumableKey)
    local profile = ADS_VehicleProfile
    if profile == nil or profile.getConsumableGrade == nil then
        return nil
    end
    return ADS_Utils.getSizeBadge(profile.getConsumableGrade(vehicle, consumableKey))
end

-- Name columns differ per dialog: the workshop/log rows reserve 360px for the
-- name, while the pre-shift inspection title column ends at the condition cell.
ADS_Utils.TIER_BADGE_LAYOUTS = {
    DEFAULT = {
        NAME_X = 47,
        MAX_RIGHT = 402,
        HEIGHT = 12,
        PADDING = 4,
        GAP = 6,
        MIN_WIDTH = 18
    },
    INSPECTION = {
        NAME_X = 55,
        MAX_RIGHT = 250,
        HEIGHT = 12,
        PADDING = 4,
        GAP = 6,
        MIN_WIDTH = 18
    }
}

local function getBadgePixelWidth()
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    local pixelWidth = pixel ~= nil and pixel[1] or nil
    if pixelWidth == nil or pixelWidth <= 0 or pixelWidth >= 0.1 then
        return nil
    end
    return pixelWidth
end

local function measureBadgeWidth(badgeTextElement, badge, layout, pixelWidth)
    badgeTextElement:setText(badge.text)
    local textWidth = badgeTextElement:getTextWidth(false) / pixelWidth
    return math.max(math.ceil(textWidth + 2 * layout.PADDING), layout.MIN_WIDTH)
end

local function applyBadgeBox(badgeElement, badgeTextElement, badge, badgeX, badgeWidth, layout)
    local position = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx 0px", badgeX)
    )
    local size = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx %dpx", badgeWidth, layout.HEIGHT)
    )
    if type(position) ~= "table" or type(size) ~= "table" then
        return
    end

    local color = {
        badge.color[1],
        badge.color[2],
        badge.color[3],
        badge.color[4]
    }
    badgeElement.color = color
    badgeElement.colorDisabled = color
    badgeElement.colorFocused = color
    badgeElement.colorHighlighted = color
    badgeElement.colorSelected = color
    badgeElement.colorPressed = color
    badgeElement:setPosition(position[1], badgeElement.position[2])
    badgeElement:setSize(size[1], size[2])
    badgeElement:setVisible(true)

    badgeTextElement:setPosition(position[1], badgeTextElement.position[2])
    badgeTextElement:setSize(size[1], size[2])
    badgeTextElement:setVisible(true)
end

-- Hide first: a row without a chip must never leave the default-sized badge
-- of the previous row on screen.
local function hideBadge(badgeElement, badgeTextElement)
    if badgeElement == nil or badgeTextElement == nil then
        return false
    end
    badgeElement:setVisible(false)
    badgeTextElement:setVisible(false)
    return true
end

-- A chip owns the two elements that draw it and the badge data they show.
-- Callers list the chips in reading order: the first one sits closest to the
-- name, so a fixed-size part reads name, size grade, quality tier.
local function hideBadges(chips)
    for _, chip in ipairs(chips or {}) do
        hideBadge(chip.element, chip.textElement)
    end
end

local function collectBadges(chips, layout, pixelWidth)
    local visible = {}
    local groupWidth = 0
    for _, chip in ipairs(chips) do
        if chip.badge ~= nil and chip.element ~= nil and chip.textElement ~= nil then
            local width = measureBadgeWidth(
                chip.textElement,
                chip.badge,
                layout,
                pixelWidth
            )
            if chip.maxWidth ~= nil then width = math.min(width, chip.maxWidth) end
            visible[#visible + 1] = {chip = chip, width = width}
            groupWidth = groupWidth + width + layout.GAP
        end
    end
    return visible, math.max(groupWidth - layout.GAP, 0)
end

local function placeBadges(visible, layout, startX)
    local x = startX
    for _, entry in ipairs(visible) do
        applyBadgeBox(
            entry.chip.element,
            entry.chip.textElement,
            entry.chip.badge,
            math.floor(x + 0.5),
            entry.width,
            layout
        )
        x = x + entry.width + layout.GAP
    end
end

-- Positions the chips right after the name text and sizes each to its label.
-- The row templates keep the vertical position, so collapsed and expanded
-- rows share the same code. The whole group stays inside the name column, so
-- a long name can never push the tier chip past its cell.
function ADS_Utils.applyNameBadges(nameElement, chips, layout)
    hideBadges(chips)
    if nameElement == nil or chips == nil then
        return
    end

    layout = layout or ADS_Utils.TIER_BADGE_LAYOUTS.DEFAULT
    local pixelWidth = getBadgePixelWidth()
    if pixelWidth == nil then
        return
    end

    local visible, groupWidth = collectBadges(chips, layout, pixelWidth)
    if #visible == 0 then
        return
    end

    local nameWidth = nameElement:getTextWidth(false) / pixelWidth
    local groupX = layout.NAME_X + nameWidth + layout.GAP
    groupX = math.min(groupX, layout.MAX_RIGHT - groupWidth)
    groupX = math.max(groupX, layout.NAME_X)
    placeBadges(visible, layout, groupX)
end

-- Centers the chips as one group inside a fixed-width slot. Used by the
-- quality selectors: the chips replace the option text while the arrows keep
-- switching the tier.
function ADS_Utils.centerBadges(chips, slotX, slotWidth, layout)
    hideBadges(chips)
    if chips == nil then
        return
    end

    layout = layout or ADS_Utils.TIER_BADGE_LAYOUTS.DEFAULT
    local pixelWidth = getBadgePixelWidth()
    if pixelWidth == nil then
        return
    end

    local visible, groupWidth = collectBadges(chips, layout, pixelWidth)
    if #visible == 0 then
        return
    end

    local groupX = slotX + math.max((slotWidth - groupWidth) * 0.5, 0)
    placeBadges(visible, layout, groupX)
end

-- Crisp chip colors for the vehicle info badges. The tonality mirrors the
-- component and consumable tier chips: deep, muted fills with a white label.
ADS_Utils.VALUE_BADGE_COLORS = {
    ideal = {0.06, 0.20, 0.06, 1},
    green = {0.12, 0.20, 0.04, 1},
    blue = {0.07, 0.16, 0.34, 1},
    yellow = {0.24, 0.18, 0.03, 1},
    orange = {0.26, 0.12, 0.02, 1},
    red = {0.24, 0.05, 0.04, 1}
}

-- Same threshold bands as getValueColor, but returns a flat badge color.
function ADS_Utils.getValueBadgeColor(value, ideal, high, mid, low)
    local colors = ADS_Utils.VALUE_BADGE_COLORS
    if value == nil then
        return colors.red
    elseif value >= ideal then
        return colors.ideal
    elseif value >= high then
        return colors.green
    elseif value >= mid then
        return colors.yellow
    elseif value >= low then
        return colors.orange
    end
    return colors.red
end

-- Value chip for the vehicle info block. The chip is sized to its label, the
-- fill is a solid status color and the label is always white.
function ADS_Utils.applyValueBadge(badgeElement, badgeTextElement, text, color, x, y, height)
    if not hideBadge(badgeElement, badgeTextElement) then
        return false
    end
    if text == nil or text == "" or color == nil then
        return false
    end
    local pixelWidth = getBadgePixelWidth()
    if pixelWidth == nil then
        return false
    end

    -- Measure on a wide element: a previously narrow badge would wrap the
    -- label and report a too-small width.
    local wideSize = GuiUtils.getNormalizedScreenValues("1000px 100px")
    if type(wideSize) == "table" then
        badgeTextElement:setSize(wideSize[1], wideSize[2])
    end
    badgeTextElement:setText(text)
    local textWidth = badgeTextElement:getTextWidth(false) / pixelWidth
    -- Generous side padding: the measured width can be a little tighter than
    -- the rendered bold label, which used to clip the last glyphs.
    local badgeWidth = math.max(math.ceil(textWidth + 24), 44)
    local position = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx %dpx", x, y)
    )
    local size = GuiUtils.getNormalizedScreenValues(
        string.format("%dpx %dpx", badgeWidth, height)
    )
    if type(position) ~= "table" or type(size) ~= "table" then
        return false
    end

    local fill = {color[1], color[2], color[3], 1}
    badgeElement.color = fill
    badgeElement.colorDisabled = fill
    badgeElement.colorFocused = fill
    badgeElement.colorHighlighted = fill
    badgeElement.colorSelected = fill
    badgeElement.colorPressed = fill
    badgeElement:setPosition(position[1], position[2])
    badgeElement:setSize(size[1], size[2])
    badgeElement:setVisible(true)

    badgeTextElement:setPosition(position[1], position[2])
    badgeTextElement:setSize(size[1], size[2])
    badgeTextElement:setTextColor(1, 1, 1, 1)
    badgeTextElement:setVisible(true)
    return true, badgeWidth
end

-- Centered variant for table cells: the caller names the column and the chip
-- grows from its middle, so a table keeps its alignment whatever the label
-- width turns out to be.
function ADS_Utils.applyValueBadgeCentered(badgeElement, badgeTextElement, text, color, centerX, y, height)
    local applied, badgeWidth = ADS_Utils.applyValueBadge(
        badgeElement,
        badgeTextElement,
        text,
        color,
        centerX,
        y,
        height
    )
    if not applied then
        return false
    end

    local pixelWidth = getBadgePixelWidth()
    if pixelWidth ~= nil then
        local x = math.floor(centerX - badgeWidth * 0.5 + 0.5)
        local position = GuiUtils.getNormalizedScreenValues(
            string.format("%dpx %dpx", x, y)
        )
        if type(position) == "table" then
            badgeElement:setPosition(position[1], position[2])
            badgeTextElement:setPosition(position[1], position[2])
        end
    end

    return true, badgeWidth
end

-- Vehicle-summary headers share the same value-chip style as condition.
-- Lay out warranty and leasing independently, reserving their combined width.
-- Keep the public entry point and its warranty return value for integrations.
-- Presentation never initializes or modifies either gameplay record.
function ADS_Utils.applyVehicleWarrantyBadge(vehicle, nameElement, badgeElement, badgeTextElement,
    leasingElement, leasingTextElement)
    hideBadge(badgeElement, badgeTextElement)
    hideBadge(leasingElement, leasingTextElement)
    if nameElement == nil then return false end
    nameElement.adsWarrantyFullWidth = nameElement.adsWarrantyFullWidth or nameElement.size[1]
    nameElement:setSize(nameElement.adsWarrantyFullWidth, nil)
    local pixelWidth = getBadgePixelWidth()
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    if pixelWidth == nil or pixel == nil or pixel[2] == nil or pixel[2] <= 0 then return false end
    local badges, reserved = {}, 0
    local function addBadge(active, element, textElement, textKey, color)
        if not active then return false end
        local applied, width = ADS_Utils.applyValueBadge(element, textElement,
            g_i18n:getText(textKey), color, 0, 0, 16)
        if applied then
            local gap = #badges == 0 and 12 or 8
            reserved = reserved + width + gap
            badges[#badges + 1] = {element = element, text = textElement, width = width, gap = gap}
        end
        return applied
    end
    local warranty = addBadge(ADS_Warranty ~= nil and ADS_Warranty.isFactoryWarrantyActive(vehicle),
        badgeElement, badgeTextElement, "ads_ws_vehicle_under_warranty", ADS_Utils.VALUE_BADGE_COLORS.ideal)
    addBadge(leasingElement ~= nil and leasingTextElement ~= nil and ADS_Leasing ~= nil
        and ADS_Leasing.isLeasedVehicle ~= nil and ADS_Leasing.isLeasedVehicle(vehicle), leasingElement, leasingTextElement,
        "ads_ws_vehicle_leased", ADS_Utils.VALUE_BADGE_COLORS.blue)
    if #badges == 0 then return false end
    local available = math.max(nameElement.adsWarrantyFullWidth / pixelWidth - reserved, 0)
    local nameWidth = math.min(nameElement:getTextWidth(false) / pixelWidth, available)
    nameElement:setSize(available * pixelWidth, nil)
    local x = nameElement.position[1] / pixelWidth + nameWidth
    local y = math.floor((nameElement.position[2] + nameElement.size[2] * 0.5) / pixel[2] - 8 + 0.5)
    for _, badge in ipairs(badges) do
        x = x + badge.gap
        local position = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", math.floor(x + 0.5), y))
        badge.element:setPosition(position[1], position[2])
        badge.text:setPosition(position[1], position[2])
        x = x + badge.width
    end
    return warranty
end

---Lets a list mix sections with and without a header. SmoothList can choose
---index 0 when only the trailing gap of a headerless section is visible.
---Exclude that gap from its visible range, keeping row offsets and spacing.
---Done before every view update, because buildSectionInfo restores the gap and
---can update the view itself. The end lies two epsilons above the last row's,
---since the list skips a row that is visible by less than one.
function ADS_Utils.trimHeaderlessListSections(list)
    list.updateView = Utils.prependedFunction(list.updateView, function(element)
        for sectionIndex, section in ipairs(element.sections) do
            if section.itemOffsets[0] == nil and section.numItems > 0 then
                local lastIndex = section.numItems
                section.endOffset = section.itemOffsets[lastIndex]
                    + element:getLengthOfItemFast(sectionIndex, lastIndex)
                    - 2 * SmoothListElement.CHECK_OFFSET_EPSILON
            end
        end
    end)
end

-- ==========================================================
--                     ITEM DELIVERY
-- ==========================================================

---Puts a VehicleLoadingData on a free shop delivery place, as the game does
---for any bought item. Returns false when the places are full or unknown, so
---the caller sets a position of its own.
function ADS_Utils.setStoreDeliveryPlace(data)
    local mission = g_currentMission
    if mission == nil or mission.storeSpawnPlaces == nil or data.setLoadingPlace == nil then
        return false
    end
    mission.usedStorePlaces = mission.usedStorePlaces or {}
    if data:setLoadingPlace(mission.storeSpawnPlaces, mission.usedStorePlaces, nil, true) == true then
        return true
    end
    -- FS25's setLoadingPlace sets validLocation = false when no place fits, and
    -- setPosition leaves validLocation false, causing applyPositionData to fail.
    data.validLocation = true
    return false
end

---Reserves shop delivery places for every item in specs ({filename,
---configurations}) on a temporary copy of mission.usedStorePlaces. When
---deferCommit is true, returns spots, commit without mutating
---mission.usedStorePlaces until commit() is called; otherwise commits
---immediately and returns spots. Returns nil when any item does not fit.
function ADS_Utils.reserveStoreDeliveryPlaces(specs, deferCommit)
    if type(specs) ~= "table" or #specs == 0 then
        if deferCommit == true then
            return {}, function() end
        end
        return {}
    end
    local mission = g_currentMission
    if mission == nil or mission.storeSpawnPlaces == nil or VehicleLoadingData == nil then
        return nil
    end
    mission.usedStorePlaces = mission.usedStorePlaces or {}
    local workingUsedPlaces = {}
    for place, width in pairs(mission.usedStorePlaces) do
        workingUsedPlaces[place] = width
    end

    local spots = {}
    for index, spec in ipairs(specs) do
        if type(spec) ~= "table" or type(spec.filename) ~= "string" or spec.filename == "" then
            return nil
        end
        local probe = VehicleLoadingData.new()
        probe:setFilename(spec.filename)
        if probe.isValid == false then
            return nil
        end
        if spec.configurations ~= nil and probe.setConfigurations ~= nil then
            probe:setConfigurations(spec.configurations)
        end
        if probe.setLoadingPlace == nil
            or probe:setLoadingPlace(mission.storeSpawnPlaces, workingUsedPlaces, nil, true) ~= true then
            return nil
        end
        spots[index] = {
            probe.position[1],
            probe.position[2],
            probe.position[3],
            probe.rotation ~= nil and probe.rotation[2] or 0
        }
    end

    local function commit()
        for place, width in pairs(workingUsedPlaces) do
            mission.usedStorePlaces[place] = width
        end
    end
    if deferCommit == true then
        return spots, commit
    end
    commit()
    return spots
end

---Ground point beside a vehicle (right side, offset along it), the fallback
---drop point of an item delivered for that vehicle.
function ADS_Utils.getDropPositionBesideVehicle(vehicle, offset)
    local root = vehicle.components[1].node
    local halfWidth = vehicle.size ~= nil and (vehicle.size.width or 4) * 0.5 or 2
    local x, _, z = localToWorld(root, halfWidth + 1.5, 0, offset or 0)
    return x, getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z) + 0.15, z
end

---Ground point on the first shop delivery place, where an item bought in the
---shop goes when every place is taken; nil without delivery places.
function ADS_Utils.getStoreDeliveryFallbackPosition()
    local mission = g_currentMission
    local place = mission ~= nil and mission.storeSpawnPlaces ~= nil and mission.storeSpawnPlaces[1] or nil
    if place == nil or place.startX == nil or place.startZ == nil then
        return nil
    end
    local x, z = place.startX, place.startZ
    return x, getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z) + 0.15, z
end

-- ==========================================================
--                     VEHICLE GEOMETRY
-- ==========================================================

---Distance to the vehicle size box including root offsets. Horizontal by
---default for interaction reach, or three-dimensional for a service area.
function ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z, includeHeight)
    local rootNode = vehicle ~= nil and vehicle.rootNode or nil
    if rootNode == nil or x == nil or z == nil then
        return nil
    end
    local lx, ly, lz = worldToLocal(rootNode, x, y or 0, z)
    local size = vehicle.size or {}
    lx = lx - (tonumber(size.widthOffset) or 0)
    lz = lz - (tonumber(size.lengthOffset) or 0)
    local dx = math.max(math.abs(lx) - (tonumber(size.width) or 0) * 0.5, 0)
    local dz = math.max(math.abs(lz) - (tonumber(size.length) or 0) * 0.5, 0)
    if includeHeight then
        local fromBottom = ly - (tonumber(size.heightOffset) or 0)
        local dy = math.max(-fromBottom, fromBottom - (tonumber(size.height) or 0), 0)
        return math.sqrt(dx * dx + dy * dy + dz * dz)
    end
    return math.sqrt(dx * dx + dz * dz)
end
