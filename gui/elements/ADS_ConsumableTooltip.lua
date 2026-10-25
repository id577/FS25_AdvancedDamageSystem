-- Shared consumable help for pre-shift inspection, Maintenance and Overview.
-- Both dialogs use the same localized content, configured service intervals,
-- colored names and bold hour spans. Callers supply their lists/hover targets;
-- each dialog supplies its existing status palette for its own state help.
ADS_ConsumableTooltip = ADS_ConsumableTooltip or {}
local M = ADS_ConsumableTooltip

-- ====================================================================
-- PRESENTATION AND CONTENT
-- ====================================================================

local BAR_COLOR_OK = {0.4878, 0.7893, 0.0564, 1.0}
local BAR_COLOR_WARN = {0.96, 0.68, 0.16, 1.0}
local BAR_COLOR_SEVERE = {0.95, 0.43, 0.10, 1.0}
local BAR_COLOR_CRITICAL = {0.88, 0.18, 0.10, 1.0}
local BAR_COLOR_DISABLED = {0.20, 0.20, 0.20, 1.0}
local TEXT_COLOR = {0.8513, 0.8513, 0.8513, 1.0}
local MUTED_TEXT_COLOR = {0.40, 0.40, 0.40, 1.0}
M.COLORS = {
    OK = BAR_COLOR_OK, WARN = BAR_COLOR_WARN, SEVERE = BAR_COLOR_SEVERE,
    CRITICAL = BAR_COLOR_CRITICAL, DISABLED = BAR_COLOR_DISABLED,
    TEXT = TEXT_COLOR, MUTED = MUTED_TEXT_COLOR
}

local FLUID_TOOLTIP_KEYS = {
    ads_inspection_status_serviceable = "ads_inspection_tip_fluid_serviceable",
    ads_inspection_status_near_minimum = "ads_inspection_tip_fluid_near_minimum",
    ads_inspection_status_below_minimum = "ads_inspection_tip_fluid_below_minimum",
    ads_inspection_status_absent = "ads_inspection_tip_fluid_absent",
    ads_inspection_status_oil_darkened = "ads_inspection_tip_oil_darkened",
    ads_inspection_status_oil_degraded = "ads_inspection_tip_oil_degraded",
    ads_inspection_status_hydraulic_fluid_cloudy = "ads_inspection_tip_fluid_cloudy",
    ads_inspection_status_hydraulic_fluid_contaminated = "ads_inspection_tip_fluid_contaminated",
    ads_inspection_status_coolant_inhibitors_low = "ads_inspection_tip_coolant_inhibitors_low",
    ads_inspection_status_coolant_depleted = "ads_inspection_tip_coolant_depleted"
}
local FLUID_TOOLTIP_LINE_COUNT = 24
-- Reserve inline runs for bold intervals and colored grease names in prose.
local FLUID_TOOLTIP_INLINE_COUNT = 12
local FLUID_TOOLTIP_WIDTH = 600
local FLUID_TOOLTIP_TIERS = {"LIZARD", "ORIGINAL", "PREMIUM"}
local FLUID_TOOLTIP_LEVEL_STATES = {
    {key = "ads_inspection_tip_level_green", color = BAR_COLOR_OK},
    {key = "ads_inspection_tip_level_yellow", color = BAR_COLOR_WARN},
    {key = "ads_inspection_tip_level_red", color = BAR_COLOR_CRITICAL}
}
local FLUID_TOOLTIP_TITLE_KEYS = {
    info = "ads_inspection_tip_title_info",
    states = "ads_inspection_tip_title_states",
    maintenanceStates = "ads_inspection_tip_title_states",
    maintenanceQuality = "ads_ws_detail_quality",
    maintenanceLevel = "ads_inspection_tip_title_level",
    topUp = "ads_ws_tip_title_top_up",
    replaceFluid = "ads_ws_tip_title_replace_fluid",
    tiers = "ads_inspection_tip_title_tiers",
    hours = "ads_inspection_tip_title_hours",
    level = "ads_inspection_tip_title_level",
    volume = "ads_inspection_tip_title_volume",
    findings = "ads_inspection_tip_title_findings"
}
local FLUID_TOOLTIP_TARGETS = {
    {"tierBadgeText", "tiers"}, {"tierBadge", "tiers"},
    {"inspectionCondition", "states"},
    {"inspectionReplacementText", "hours"}, {"inspectionReplacement", "hours"},
    {"inspectionHoursAction", "hours"},
    {"inspectionLevelContainer", "level"},
    {"inspectionCapacityText", "volume"}, {"inspectionCapacity", "volume"},
    {"inspectionIcon", "info"}, {"inspectionTitle", "info"}
}
local FINDING_TOOLTIP_TARGETS = {{"findingIcon", "findings"}, {"findingText", "findings"}}
local FLUID_QUALITY_STATUSES = {
    motorOil = {"ads_inspection_status_oil_darkened", "ads_inspection_status_oil_degraded"},
    transmissionHydraulicOil = {"ads_inspection_status_hydraulic_fluid_cloudy", "ads_inspection_status_hydraulic_fluid_contaminated"},
    coolant = {"ads_inspection_status_coolant_inhibitors_low", "ads_inspection_status_coolant_depleted"}
}
local MAINTENANCE_FLUID_STATUSES = {"normal", "attention", "topUp", "replace", "unknown"}
local MAINTENANCE_FILTER_STATUSES = {"normal", "attention", "replace", "dismantled", "unknown"}
local MAINTENANCE_TOOLTIP_KINDS = {
    maintenanceStates = true, maintenanceQuality = true, maintenanceLevel = true,
    topUp = true, replaceFluid = true
}
local AIR_FILTER_TOOLTIP = {
    stateIntro = "ads_inspection_tip_intro_airFilter_states",
    tierIntro = "ads_inspection_tip_intro_airFilter_tiers",
    tierType = "airFilter",
    serviceKey = "ads_inspection_tip_service_airFilter",
    noteKey = "ads_inspection_tip_consumable_note",
    states = {
        {"ads_inspection_status_clean", "ads_inspection_tip_airFilter_clean"},
        {"ads_inspection_status_filter_loading", "ads_inspection_tip_airFilter_loading"},
        {"ads_inspection_status_filter_restricted", "ads_inspection_tip_airFilter_restricted"},
        {"ads_inspection_status_dismantled", "ads_inspection_tip_airFilter_dismantled"}
    }
}
local INTERNAL_FILTER_TOOLTIP = {
    stateIntro = "ads_inspection_tip_intro_internalFilter_states",
    tierIntro = "ads_inspection_tip_intro_internalFilter_tiers",
    tierType = "internalFilter",
    serviceKey = "ads_inspection_tip_service_internalFilter",
    noteKey = "ads_inspection_tip_internalFilter_note",
    states = {{"ads_inspection_status_requires_disassembly", "ads_inspection_tip_filter_disassembly"}}
}
local BATTERY_TOOLTIP = {
    stateIntro = "ads_inspection_tip_intro_battery_states",
    tierIntro = "ads_inspection_tip_intro_battery_tiers",
    tierType = "battery",
    serviceKey = "ads_inspection_tip_service_internalFilter",
    noteKey = "ads_inspection_tip_consumable_note",
    states = {
        {"ads_inspection_status_serviceable", "ads_inspection_tip_battery_serviceable"},
        {"ads_inspection_status_battery_oxidation", "ads_inspection_tip_battery_oxidation"},
        {"ads_inspection_status_battery_corrosion", "ads_inspection_tip_battery_corrosion"},
        {"ads_inspection_status_dismantled", "ads_inspection_tip_battery_dismantled"}
    }
}
local PART_TOOLTIPS = {
    airFilter = AIR_FILTER_TOOLTIP,
    fuelFilter = INTERNAL_FILTER_TOOLTIP,
    oilFilter = INTERNAL_FILTER_TOOLTIP,
    transmissionHydraulicOilFilter = INTERNAL_FILTER_TOOLTIP,
    battery = BATTERY_TOOLTIP
}
local EXTERNAL_TOOLTIP_STATUSES = {"clean", "slightly_dirty", "dirty", "critically_clogged"}
local EXTERNAL_TOOLTIP_TARGETS = {radiator = true, airIntake = true}
local GREASE_TOOLTIP_TARGETS = {
    workUnitLubrication = true, chassisLubrication = true, loaderLubrication = true, hitchLubrication = true
}
local GREASE_TOOLTIP_STATUSES = {"lubricated", "lubricant_low", "lubrication_required"}
function M.isConsumable(consumableKey)
    return FLUID_QUALITY_STATUSES[consumableKey] ~= nil or PART_TOOLTIPS[consumableKey] ~= nil
        or GREASE_TOOLTIP_TARGETS[consumableKey] == true
end

function M.getType(vehicle, consumableKey)
    local fluidType = consumableKey
    if fluidType == "transmissionHydraulicOil" then
        local nameKey = ADS_Consumables.getConsumableNameKey(vehicle,
            fluidType, "ads_inspection_hydraulic_fluid")
        fluidType = nameKey == "ads_inspection_transmission_fluid" and "transmissionOil" or "hydraulicOil"
    elseif fluidType == "transmissionHydraulicOilFilter" then
        local nameKey = ADS_Consumables.getConsumableNameKey(vehicle,
            fluidType, "ads_ws_consumable_transmission_hydraulic_filter")
        fluidType = nameKey == "ads_ws_consumable_transmission_filter" and "transmissionOilFilter" or "hydraulicOilFilter"
    end
    return fluidType
end

function M.hide(self)
    self.hoveredFluidConditionElement = nil
    self.hoveredFluidConditionKey = nil
    self.hoveredFluidConditionRow = nil
    self.fluidConditionTooltipElapsed = 0
    if self.fluidConditionTooltipBox ~= nil then
        self.fluidConditionTooltipBox:setVisible(false)
    end
end

local function isMouseOverFluidElement(element)
    return element ~= nil and element:getIsVisible()
        and GuiUtils.checkOverlayOverlap(g_lastMousePosX, g_lastMousePosY,
            element.absPosition[1], element.absPosition[2], element.absSize[1], element.absSize[2])
end

local function getHoveredFluidTooltip(cell, targets)
    if cell == nil or cell.adsFluidTooltipRow == nil then
        return nil
    end
    targets = targets or (cell.adsFluidTooltipType == "findings" and FINDING_TOOLTIP_TARGETS or FLUID_TOOLTIP_TARGETS)
    for _, entry in ipairs(targets) do
        local element = cell:getAttribute(entry[1])
        local kind = entry[2]
        if type(kind) == "function" then kind = kind(cell, element, entry[3]) end
        local applicable = not MAINTENANCE_TOOLTIP_KINDS[kind]
            or FLUID_QUALITY_STATUSES[cell.adsFluidTooltipRow.consumableKey] ~= nil
            or (kind == "maintenanceStates" and PART_TOOLTIPS[cell.adsFluidTooltipRow.consumableKey] ~= nil
                and PART_TOOLTIPS[cell.adsFluidTooltipRow.consumableKey] ~= BATTERY_TOOLTIP)
        if kind ~= nil and applicable and isMouseOverFluidElement(element) then
            return element, kind
        end
    end
    return nil
end

local function formatConsumableServiceHours(consumableKey)
    local hours = ADS_Maintenance.getRecommendedConsumableReplacementIntervalHours(consumableKey)
    if hours == nil then
        return nil
    end
    return string.format("%.1f", hours * ADS_Utils.getServiceIntervalDisplayScale())
end

local function getFluidServiceRecommendation(row)
    local fluidHours = formatConsumableServiceHours(row.consumableKey)
    if fluidHours == nil then
        return g_i18n:getText("ads_inspection_tip_service_unconfigured")
    end
    if row.consumableKey == "coolant" then
        return string.format(g_i18n:getText("ads_inspection_tip_service_coolant"), fluidHours)
    end
    local isMotorOil = row.consumableKey == "motorOil"
    local filterHours = formatConsumableServiceHours(isMotorOil and "oilFilter" or "transmissionHydraulicOilFilter")
    if filterHours == nil then
        return string.format(g_i18n:getText("ads_inspection_tip_service_fluid_only"), fluidHours)
    end
    local textKey = isMotorOil and "ads_inspection_tip_service_motorOil"
        or "ads_inspection_tip_service_transmissionHydraulicOil"
    return string.format(g_i18n:getText(textKey), fluidHours, filterHours)
end

local function getPartServiceRecommendation(row, definition)
    local hours = formatConsumableServiceHours(row.consumableKey)
    if hours == nil then
        local textKey = row.consumableKey == "battery" and "ads_inspection_tip_service_battery"
            or "ads_inspection_tip_service_consumable_unconfigured"
        return g_i18n:getText(textKey)
    end
    local textKey = row.consumableKey == "oilFilter" and "ads_inspection_tip_service_oilFilter" or definition.serviceKey
    return string.format(g_i18n:getText(textKey), hours)
end

local function getGreaseTooltipColor(tier)
    -- Tooltip names use the requested green/blue/violet palette, independently
    -- of the grease cartridge label bands used by the existing chips.
    local badge = ADS_Utils.getTierBadge("consumable", tier)
    return badge ~= nil and badge.color or TEXT_COLOR
end

local function getFluidTooltipParagraphs(row, fluidType, kind, getStatusColor)
    local paragraphs = {}
    local paragraphLabels = {}
    local paragraphColors = {}
    local part = PART_TOOLTIPS[row.consumableKey]
    local external = EXTERNAL_TOOLTIP_TARGETS[row.target] == true
    local grease = GREASE_TOOLTIP_TARGETS[row.consumableKey] == true
    if kind == "findings" then
        local textKey = row.hasSuspiciousSymptoms and "ads_inspection_tip_findings_suspicious"
            or "ads_inspection_tip_findings_none"
        for paragraph in g_i18n:getText(textKey):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
    elseif row.supported == false then
        table.insert(paragraphs, g_i18n:getText(grease and "ads_inspection_tip_grease_not_applicable"
            or external and "ads_inspection_tip_external_not_applicable" or part ~= nil
            and "ads_inspection_tip_consumable_not_applicable" or "ads_inspection_tip_fluid_not_applicable"))
    elseif kind == "maintenanceQuality" or kind == "maintenanceLevel" then
        local parameter = kind == "maintenanceQuality" and "quality" or "level"
        for paragraph in g_i18n:getText("ads_ws_tip_fluid_" .. parameter):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        table.insert(paragraphs, "")
        local fluid = row.consumableKey == "coolant" and "coolant" or "oil"
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_" .. fluid .. "_" .. parameter .. "_effect"))
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_reading_note"))
    elseif kind == "topUp" or kind == "replaceFluid" then
        local action = kind == "topUp" and "top_up" or "replace"
        for paragraph in g_i18n:getText("ads_ws_tip_fluid_" .. action):gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_action_note"))
    elseif kind == "maintenanceStates" and part ~= nil then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_filter_states_intro"))
        table.insert(paragraphs, "")
        for _, statusKind in ipairs(MAINTENANCE_FILTER_STATUSES) do
            if statusKind ~= "dismantled" or part == AIR_FILTER_TOOLTIP then
                local color, label = getStatusColor(statusKind)
                table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_ws_tip_filter_state_" .. statusKind))
                paragraphLabels[#paragraphs] = {text = label, color = color}
            end
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_filter_effect_" .. row.consumableKey))
        if part == AIR_FILTER_TOOLTIP then
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_ws_tip_filter_airFilter_cleaning"))
        end
    elseif kind == "maintenanceStates" then
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_states_intro"))
        table.insert(paragraphs, "")
        for _, statusKind in ipairs(MAINTENANCE_FLUID_STATUSES) do
            local color, label = getStatusColor(statusKind)
            local text = g_i18n:getText("ads_ws_tip_fluid_state_" .. statusKind)
            if statusKind == "topUp" or statusKind == "replace" then
                text = text .. " " .. g_i18n:getText("ads_ws_tip_" .. fluidType .. "_" .. statusKind)
            end
            table.insert(paragraphs, label .. " — " .. text)
            paragraphLabels[#paragraphs] = {text = label, color = color}
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_ws_tip_fluid_states_note"))
    elseif grease then
        if kind == "states" then
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_intro_grease_states"))
            table.insert(paragraphs, "")
            for _, status in ipairs(GREASE_TOOLTIP_STATUSES) do
                local statusKey = "ads_inspection_status_" .. status
                local label = g_i18n:getText(statusKey)
                table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_inspection_tip_grease_" .. status))
                paragraphLabels[#paragraphs] = {text = label, color = getStatusColor(statusKey)}
            end
        elseif kind == "tiers" then
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_intro_grease_types"))
            table.insert(paragraphs, "")
            for _, tier in ipairs(FLUID_TOOLTIP_TIERS) do
                local suffix = string.lower(tier)
                local label = g_i18n:getText("ads_inspection_tip_grease_name_" .. suffix)
                table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_inspection_tip_grease_type_" .. suffix))
                paragraphLabels[#paragraphs] = {text = label, color = getGreaseTooltipColor(tier)}
            end
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_grease_mixing"))
        else
            for paragraph in g_i18n:getText("ads_inspection_tip_" .. fluidType .. "_info"):gmatch("[^\r\n]+") do
                table.insert(paragraphs, paragraph)
            end
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_grease_wear"))
        end
    elseif kind == "hours" or kind == "volume" then
        local textKey = kind == "hours" and part ~= nil and "ads_inspection_tip_consumable_hours"
            or "ads_inspection_tip_" .. kind
        local text = g_i18n:getText(textKey)
        for paragraph in text:gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
        end
    elseif kind == "level" then
        table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_level_intro"))
        table.insert(paragraphs, "")
        for _, state in ipairs(FLUID_TOOLTIP_LEVEL_STATES) do
            local text = g_i18n:getText(state.key)
            table.insert(paragraphs, text)
            local label = text:match("^(.-) — ")
            if label ~= nil then
                paragraphLabels[#paragraphs] = {text = label, color = state.color}
            end
        end
        table.insert(paragraphs, "")
        table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_level_maximum"))
    elseif kind == "states" and external then
        table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_intro_" .. fluidType .. "_states"))
        table.insert(paragraphs, "")
        for _, status in ipairs(EXTERNAL_TOOLTIP_STATUSES) do
            local statusKey = "ads_inspection_status_" .. status
            local label = g_i18n:getText(statusKey)
            table.insert(paragraphs, label .. " — " .. g_i18n:getText("ads_inspection_tip_" .. fluidType .. "_" .. status))
            paragraphLabels[#paragraphs] = {text = label, color = getStatusColor(statusKey)}
        end
    elseif kind == "states" and part ~= nil then
        table.insert(paragraphs, g_i18n:getText(part.stateIntro))
        table.insert(paragraphs, "")
        for _, state in ipairs(part.states) do
            local label = g_i18n:getText(state[1])
            table.insert(paragraphs, label .. " — " .. g_i18n:getText(state[2]))
            paragraphLabels[#paragraphs] = {text = label, color = getStatusColor(state[1])}
        end
    elseif kind == "states" then
        local introKey = row.consumableKey == "coolant"
            and "ads_inspection_tip_intro_coolant_states" or "ads_inspection_tip_intro_oil_states"
        table.insert(paragraphs, g_i18n:getText(introKey))
        table.insert(paragraphs, "")
        local qualityStatuses = FLUID_QUALITY_STATUSES[row.consumableKey]
        -- Keep the shared row colors together: normal, warnings, then critical states.
        local statuses = {
            "ads_inspection_status_serviceable",
            qualityStatuses[1], "ads_inspection_status_near_minimum",
            qualityStatuses[2], "ads_inspection_status_below_minimum", "ads_inspection_status_absent"
        }
        for _, status in ipairs(statuses) do
            local textKey = FLUID_TOOLTIP_KEYS[status]
            if row.consumableKey == "coolant" and status == "ads_inspection_status_below_minimum" then
                textKey = "ads_inspection_tip_coolant_below_minimum"
            end
            table.insert(paragraphs, g_i18n:getText(status) .. " — " .. g_i18n:getText(textKey))
            paragraphLabels[#paragraphs] = {text = g_i18n:getText(status), color = getStatusColor(status)}
        end
    else
        if kind == "tiers" then
            table.insert(paragraphs, g_i18n:getText(part ~= nil and part.tierIntro or "ads_inspection_tip_intro_tiers"))
            table.insert(paragraphs, "")
        end
        local textType = kind == "tiers" and part ~= nil and part.tierType or fluidType
        local text = g_i18n:getText("ads_inspection_tip_" .. textType .. "_" .. kind)
        local tierIndex = 0
        -- Translation paragraphs are separated explicitly, including the three tier descriptions.
        for paragraph in text:gmatch("[^\r\n]+") do
            table.insert(paragraphs, paragraph)
            if kind == "tiers" then
                tierIndex = tierIndex + 1
                local label = paragraph:match("^(.-) — ")
                local badge = ADS_Utils.getTierBadge("consumable", FLUID_TOOLTIP_TIERS[tierIndex], row.consumableKey)
                if label ~= nil and badge ~= nil then
                    paragraphLabels[#paragraphs] = {text = label, color = badge.color}
                end
            end
        end
        if kind == "info" and external then
            table.insert(paragraphs, "")
            table.insert(paragraphs, string.format(g_i18n:getText("ads_inspection_tip_cleanfix_install"),
                g_i18n:getText("ads_ws_additional_title"), g_i18n:getText("ads_ws_additional_section_upgrades"),
                g_i18n:getText("ads_ws_additional_reversible_cooling_fan_name")))
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText("ads_inspection_tip_cleanfix_use"))
        elseif kind == "info" then
            table.insert(paragraphs, "")
            table.insert(paragraphs, part ~= nil and getPartServiceRecommendation(row, part) or getFluidServiceRecommendation(row))
            table.insert(paragraphs, "")
            table.insert(paragraphs, g_i18n:getText(part ~= nil and part.noteKey or "ads_inspection_tip_service_note"))
            paragraphColors[#paragraphs] = ADS_Utils.COLOR_ORANGE
        end
    end
    return paragraphs, paragraphLabels, paragraphColors
end

-- Intervals and colored grease names stay together as styled spans.
-- Measure each styled run once when opening the popup, with the real GUI font.
local function wrapFluidTooltipEmphasis(text, width, measure)
    local wrapped = {{}}
    local lineWidth = 0
    local pendingSpace = false
    local function measureRun(value, bold)
        measure.textBold = bold
        measure:setText(value)
        return measure:getTextWidth()
    end
    local function appendToken(value, bold, spaceBefore, reservedWidth, color)
        local runs = wrapped[#wrapped]
        local prefix = #runs > 0 and spaceBefore and " " or ""
        local previous = runs[#runs]
        local merge = previous ~= nil and previous.bold == bold and previous.color == color
        local candidate = (merge and previous.text or "") .. prefix .. value
        local candidateWidth = measureRun(candidate, bold)
        local nextWidth = lineWidth - (merge and previous.width or 0) + candidateWidth
        if #runs > 0 and nextWidth + (reservedWidth or 0) > width then
            runs = {}
            wrapped[#wrapped + 1] = runs
            lineWidth = 0
            merge = false
            candidate = value
            candidateWidth = measureRun(candidate, bold)
            nextWidth = candidateWidth
        end
        if merge then
            previous.text, previous.width = candidate, candidateWidth
        else
            runs[#runs + 1] = {text = candidate, bold = bold, color = color, width = candidateWidth}
        end
        lineWidth = nextWidth
        pendingSpace = false
    end
    local function appendPlain(value)
        for whitespace, word in value:gmatch("([ \t\r\n]*)([^ \t\r\n]+)") do
            appendToken(word, false, pendingSpace or whitespace ~= "")
        end
        if value:find("[ \t\r\n]$") ~= nil then
            pendingSpace = true
        end
    end
    local position = 1
    while true do
        local opening = text:find("[b]", position, true)
        local greaseOpening, greaseEnd, tier = text:find("%[g=(%u+)%]", position)
        local color = nil
        local contentStart = opening ~= nil and opening + 3 or nil
        local closingTag = "[/b]"
        if greaseOpening ~= nil and (opening == nil or greaseOpening < opening) then
            opening, contentStart, closingTag = greaseOpening, greaseEnd + 1, "[/g]"
            color = getGreaseTooltipColor(tier)
        end
        if opening == nil then
            appendPlain(text:sub(position))
            break
        end
        local closing = text:find(closingTag, contentStart, true)
        if closing == nil then
            appendPlain(text:sub(position))
            break
        end
        appendPlain(text:sub(position, opening - 1))
        -- A trailing comma or full stop must stay on the same line as the interval.
        local punctuation = text:sub(closing + #closingTag):match("^[,.;:!?]+")
        local reservedWidth = punctuation ~= nil and measureRun(punctuation, false) or 0
        appendToken(text:sub(contentStart, closing - 1), closingTag == "[/b]", pendingSpace, reservedWidth, color)
        position = closing + #closingTag
    end
    measure.textBold = false
    return wrapped
end

function M.update(self, dt, lists, targets, getStatusColor)
    local popup = self.fluidConditionTooltipBox
    if not self.isDialogOpen or popup == nil
        or not g_inputBinding:getShowMouseCursor()
        or g_gui.currentListener == nil or g_gui.currentListener.target ~= self
        or g_lastMousePosX == nil or g_lastMousePosY == nil then
        M.hide(self)
        return
    end
    local cell
    for _, list in ipairs(lists) do
        if isMouseOverFluidElement(list) then
            cell = list:getElementAtScreenPosition(g_lastMousePosX, g_lastMousePosY)
            break
        end
    end
    local element, kind = getHoveredFluidTooltip(cell, targets)
    if element == nil or (MAINTENANCE_TOOLTIP_KINDS[kind] and self.workInProgress == true) then
        M.hide(self)
        return
    end
    local row = cell.adsFluidTooltipRow
    local signature = cell.adsFluidTooltipType .. ":" .. kind .. ":" .. tostring(row.supported)
        .. ":" .. tostring(row.hasSuspiciousSymptoms)
    if self.hoveredFluidConditionElement ~= element or self.hoveredFluidConditionKey ~= signature
        or self.hoveredFluidConditionRow ~= row then
        M.hide(self)
        self.hoveredFluidConditionElement = element
        self.hoveredFluidConditionKey = signature
        self.hoveredFluidConditionRow = row
        return
    end
    self.fluidConditionTooltipElapsed = self.fluidConditionTooltipElapsed + dt
    if self.fluidConditionTooltipElapsed < ADS_Config.MAINTENANCE.WORKSHOP.EQUIPMENT_TOOLTIP_DELAY
        or popup:getIsVisible() then
        return
    end

    local measure = self.fluidConditionTooltipLine1
    local width = getNormalizedScreenValues(FLUID_TOOLTIP_WIDTH, 0)
    local padding = GuiUtils.getNormalizedScreenValues("20px 16px")
    local lines = {}
    local lineOffsets = {}
    local lineColors = {}
    local inlineLines = {}
    local coloredLabels = {}
    local paragraphs, paragraphLabels, paragraphColors = getFluidTooltipParagraphs(row, cell.adsFluidTooltipType, kind, getStatusColor)
    -- Wrap once when the tooltip opens; measuring text does not belong in the hover loop.
    for paragraphIndex, paragraph in ipairs(paragraphs) do
        local firstLine = #lines + 1
        if paragraph:find("[b]", 1, true) ~= nil or paragraph:find("[g=", 1, true) ~= nil then
            for _, runs in ipairs(wrapFluidTooltipEmphasis(paragraph, width, measure)) do
                local text = {}
                for _, run in ipairs(runs) do text[#text + 1] = run.text end
                lines[#lines + 1] = table.concat(text)
                inlineLines[#lines] = runs
            end
        else
            local line = ""
            measure.textBold = false
            -- Explicit whitespace preserves UTF-8 bytes under Windows character locales.
            for word in paragraph:gmatch("[^ \t\r\n]+") do
                local candidate = line == "" and word or line .. " " .. word
                measure:setText(candidate)
                if line ~= "" and measure:getTextWidth() > width then
                    table.insert(lines, line)
                    line = word
                else
                    line = candidate
                end
            end
            table.insert(lines, line)
        end
        if paragraphColors[paragraphIndex] ~= nil then
            for lineIndex = firstLine, #lines do
                lineColors[lineIndex] = paragraphColors[paragraphIndex]
            end
        end
        local label = paragraphLabels[paragraphIndex]
        if label ~= nil then
            -- Color only status/tier names; explanations and continuation lines stay white.
            measure:setText(label.text)
            lineOffsets[firstLine] = measure:getTextWidth()
            lines[firstLine] = lines[firstLine]:sub(#label.text + 1)
            table.insert(coloredLabels, {text = label.text, color = label.color, line = firstLine})
        end
    end
    local lineHeight = measure.absSize[2]
    -- Header: title row, spacing, two-pixel divider and a gap above the body.
    local _, headerSize = getNormalizedScreenValues(0, 50)
    local popupWidth = width + 2 * padding[1]
    local popupHeight = #lines * lineHeight + 2 * padding[2] + headerSize
    popup:setSize(popupWidth, popupHeight)
    local inset = GuiUtils.getNormalizedScreenValues("2px 2px")
    self.fluidConditionTooltipSurface:setSize(popupWidth - 2 * inset[1], popupHeight - 2 * inset[2])
    local iconSize = GuiUtils.getNormalizedScreenValues("24px 24px")
    local titleSize = GuiUtils.getNormalizedScreenValues("0px 28px")
    local titleGap = getNormalizedScreenValues(12, 0)
    local grease = GREASE_TOOLTIP_TARGETS[row.consumableKey] == true
    local titleKey = kind == "maintenanceStates" and PART_TOOLTIPS[row.consumableKey] ~= nil
        and "ads_ws_tip_title_filter_states"
        or grease and kind == "states" and "ads_inspection_tip_title_grease_states"
        or grease and kind == "tiers" and "ads_inspection_tip_title_grease_types"
        or kind == "states" and EXTERNAL_TOOLTIP_TARGETS[row.target] == true
        and "ads_inspection_tip_title_clogging" or kind == "states" and PART_TOOLTIPS[row.consumableKey] ~= nil
        and "ads_inspection_tip_title_consumable_states" or FLUID_TOOLTIP_TITLE_KEYS[kind]
    self.fluidConditionTooltipTitle:setText(g_i18n:getText(titleKey))
    self.fluidConditionTooltipTitle:setSize(width - iconSize[1] - titleGap, titleSize[2])
    self.fluidConditionTooltipTitle:setPosition(padding[1], popupHeight - padding[2] - titleSize[2])
    self.fluidConditionTooltipInfo:setPosition(popupWidth - padding[1] - iconSize[1],
        popupHeight - padding[2] - iconSize[2])
    local _, dividerGap = getNormalizedScreenValues(0, 12)
    self.fluidConditionTooltipDivider:setSize(width, nil)
    self.fluidConditionTooltipDivider:setPosition(padding[1],
        popupHeight - padding[2] - titleSize[2] - dividerGap)
    local inlineRuns = {}
    for index = 1, FLUID_TOOLTIP_LINE_COUNT do
        local textElement = self["fluidConditionTooltipLine" .. index]
        textElement:setVisible(lines[index] ~= nil)
        if lines[index] ~= nil then
            local offset = lineOffsets[index] or 0
            local runs = inlineLines[index]
            local firstRun = runs ~= nil and runs[1] or nil
            textElement.textBold = firstRun ~= nil and firstRun.bold or false
            textElement:setText(firstRun ~= nil and firstRun.text or lines[index])
            local color = firstRun ~= nil and firstRun.color or lineColors[index]
            if color ~= nil then
                textElement:setTextColor(unpack(color))
            else
                textElement:setTextColor(1, 1, 1, 1)
            end
            textElement:setSize(firstRun ~= nil and firstRun.width or width - offset, nil)
            textElement:setPosition(padding[1] + offset, padding[2] + (#lines - index) * lineHeight)
            if runs ~= nil then
                local x = padding[1] + firstRun.width
                for runIndex = 2, #runs do
                    local run = runs[runIndex]
                    inlineRuns[#inlineRuns + 1] = {text = run.text, bold = run.bold,
                        color = run.color, width = run.width, x = x, y = textElement.position[2]}
                    x = x + run.width
                end
            end
        end
    end
    for index = 1, FLUID_TOOLTIP_INLINE_COUNT do
        local textElement = self["fluidConditionTooltipInline" .. index]
        if textElement == nil then
            -- Inline runs are derived from the loaded line template, without XML IDs.
            -- Create once on first use, including dialogs already loaded before a reload.
            textElement = measure:clone(popup, false, true)
            self["fluidConditionTooltipInline" .. index] = textElement
        end
        local run = inlineRuns[index]
        textElement:setVisible(run ~= nil)
        if run ~= nil then
            textElement.textBold = run.bold
            textElement:setText(run.text)
            textElement:setTextColor(unpack(run.color or TEXT_COLOR))
            textElement:setSize(run.width, nil)
            textElement:setPosition(run.x, run.y)
        end
    end
    for index = 1, 6 do
        local textElement = self["fluidConditionTooltipStatus" .. index]
        local label = coloredLabels[index]
        textElement:setVisible(label ~= nil)
        if label ~= nil then
            textElement:setText(label.text)
            textElement:setTextColor(unpack(label.color))
            textElement:setSize(lineOffsets[label.line], nil)
            textElement:setPosition(padding[1], padding[2] + (#lines - label.line) * lineHeight)
        end
    end
    local gap = GuiUtils.getNormalizedScreenValues("0px 6px")[2]
    popup:setAbsolutePosition(math.max(0, math.min(element.absPosition[1], 1 - popup.absSize[1])),
        math.max(0, math.min(element.absPosition[2] + element.absSize[2] + gap, 1 - popup.absSize[2])))
    popup:setVisible(true)
end

