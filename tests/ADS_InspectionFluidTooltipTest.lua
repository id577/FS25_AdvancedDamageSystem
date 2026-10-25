-- Consumable help follows the hovered field, current row and vehicle capabilities.
-- Run: python tests/run_tests.py ADS_InspectionFluidTooltipTest.lua
local checks = 0
local function check(value, message)
    checks = checks + 1
    assert(value, message)
end

-- Exercise the saved XML contract before constructing the GUI doubles below.
-- A complete mock must not conceal missing elements in the actual dialog.
local xmlFile = assert(io.open("gui/dialogs/ADS_InspectionDialog.xml", "r"))
local xml = xmlFile:read("*a")
xmlFile:close()
local sourceFile = assert(io.open("gui/elements/ADS_ConsumableTooltip.lua", "r"))
local source = sourceFile:read("*a")
sourceFile:close()
local xmlIds = {}
for id in xml:gmatch('id="([^"]+)"') do
    check(xmlIds[id] == nil, "GUI id must be unique: " .. id)
    xmlIds[id] = true
end
for id in source:gmatch("self%.(fluidConditionTooltip[%w_]+):") do
    check(xmlIds[id], "saved XML must provide the tooltip element used by Lua: " .. id)
end
local lineCount = assert(tonumber(source:match("local FLUID_TOOLTIP_LINE_COUNT = (%d+)")))
for index = 1, lineCount do
    check(xmlIds["fluidConditionTooltipLine" .. index], "saved XML must provide every tooltip line")
end
local inlineCount = assert(tonumber(source:match("local FLUID_TOOLTIP_INLINE_COUNT = (%d+)")))
-- Inline fragments are cloned from the saved line template on first use.
for index = 1, 6 do
    check(xmlIds["fluidConditionTooltipStatus" .. index], "saved XML must provide every colored status")
end
for _, name in ipairs({"inspectionReplacementText", "inspectionReplacement", "inspectionHoursAction",
    "inspectionLevelContainer", "inspectionCapacityText", "inspectionCapacity"}) do
    check(xml:find('name="' .. name .. '"', 1, true), "saved XML must provide the reading hover target: " .. name)
end
check(not xml:find('name="inspectionConditionHelp"', 1, true), "obsolete question mark must not remain in fluid rows")

Class = function(class) return {__index = class} end
MessageDialog = {}
g_currentModDirectory = ""
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
getNormalizedScreenValues = function(x, y) return x / 1920, y / 1080 end
GuiUtils = {
    getNormalizedScreenValues = function(value)
        local x, y = value:match("([%d.]+)px ([%d.]+)px")
        return {tonumber(x) / 1920, tonumber(y) / 1080}
    end,
    checkOverlayOverlap = function(x, y, left, bottom, width, height)
        return x >= left and x <= left + width and y >= bottom and y <= bottom + height
    end
}
g_i18n = {getText = function(_, key)
    local workshopStatuses = {
        ads_ws_component_status_normal = "No action required", ads_ws_component_status_attention = "Monitor",
        ads_state_fluid_overall_top_up_required = "Top-up required",
        ads_ws_component_status_replacement = "Replacement required", ads_spec_state_unknown = "Unknown",
        ads_ws_component_status_dismantled = "Dismantled"
    }
    if workshopStatuses[key] ~= nil then return workshopStatuses[key] end
    if key:match("^ads_inspection_tip_%a+Lubrication_info$") then
        return key .. " [g=PREMIUM]Bearing grease[/g], [g=ORIGINAL]heavy-duty MoS2 grease[/g] and [g=LIZARD]universal grease[/g]."
    end
    if key == "ads_inspection_tip_cleanfix_install" then return key .. " %s / %s / %s" end
    local levelColors = {ads_inspection_tip_level_green = "Green", ads_inspection_tip_level_yellow = "Yellow",
        ads_inspection_tip_level_red = "Red"}
    if levelColors[key] ~= nil then return levelColors[key] .. " — " .. key end
    if key == "ads_inspection_tip_service_motorOil" or key == "ads_inspection_tip_service_transmissionHydraulicOil" then
        return key .. " [b]%s operating hours[/b] / [b]%s operating hours[/b]"
    elseif key == "ads_inspection_tip_service_coolant" or key == "ads_inspection_tip_service_fluid_only" then
        return key .. " [b]%s operating hours[/b]"
    elseif key == "ads_inspection_tip_service_airFilter" or key == "ads_inspection_tip_service_oilFilter"
        or key == "ads_inspection_tip_service_internalFilter" then
        return key .. " [b]%s operating hours[/b]"
    end
    if key:match("^ads_inspection_tip_.*_tiers$") and not key:find("_intro_", 1, true)
        and not key:find("_title_", 1, true) then
        return "Lizard — " .. key .. "_lizard\nOriginal — " .. key .. "_original\nPremium — " .. key .. "_premium"
    end
    return key
end}
local showCursor = true
g_inputBinding = {getShowMouseCursor = function() return showCursor end}
g_gui = {}
local tierColors = {LIZARD = {0.08, 0.20, 0.05, 1}, ORIGINAL = {0.07, 0.16, 0.34, 1}, PREMIUM = {0.20, 0.11, 0.37, 1}}
local displayScale = 1
local replacementIntervals = {motorOil = 5, oilFilter = 5, transmissionHydraulicOil = 20,
    transmissionHydraulicOilFilter = 10, coolant = 20, airFilter = 5, fuelFilter = 10}
ADS_Maintenance = {getRecommendedConsumableReplacementIntervalHours = function(key) return replacementIntervals[key] end}
ADS_Utils = {
    COLOR_ORANGE = {0.85, 0.5, 0.15, 1},
    getServiceIntervalDisplayScale = function() return displayScale end,
    applyNameBadges = function() end,
    getTierBadge = function(_, tier) return tierColors[tier] ~= nil and {color = tierColors[tier]} or nil end
}
ADS_Consumables = {
    getConsumableNameKey = function(vehicle, key, defaultKey)
        if vehicle.hydraulics == false then
            return key == "transmissionHydraulicOilFilter" and "ads_ws_consumable_transmission_filter"
                or "ads_inspection_transmission_fluid"
        end
        return defaultKey
    end
}
dofile("scripts/ADS_Config.lua")
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/ADS_InspectionDialog.lua")

local function element(x, width)
    return {
        visible = true, text = "", position = {x, 0.2}, size = {width, 22 / 1080},
        absPosition = {x, 0.2}, absSize = {width, 22 / 1080},
        getIsVisible = function(self) return self.visible end,
        setVisible = function(self, value) self.visible = value end,
        setText = function(self, value) self.text = value end,
        setTextColor = function(self, r, g, b, a) self.textColor = {r, g, b, a} end,
        setImageFilename = function() end,
        setImageColor = function() end,
        getTextWidth = function(self) return #self.text * 6 * (self.textBold and 1.1 or 1) / 1920 end,
        clone = function(self, parent, includeId, suppressOnCreate)
            check(includeId == false and suppressOnCreate == true, "inline clones do not duplicate XML IDs or callbacks")
            local cloned = element(self.position[1], self.size[1])
            cloned.parent = parent
            parent.createdInlineElements = parent.createdInlineElements or {}
            table.insert(parent.createdInlineElements, cloned)
            return cloned
        end,
        setPosition = function(self, xPos, yPos)
            self.position = {xPos or self.position[1], yPos or self.position[2]}
        end,
        setAbsolutePosition = function(self, xPos, yPos) self.absPosition = {xPos, yPos} end,
        setSize = function(self, widthValue, heightValue)
            self.size = {widthValue or self.size[1], heightValue or self.size[2]}
            self.absSize = {widthValue or self.absSize[1], heightValue or self.absSize[2]}
        end
    }
end

local dialog = setmetatable({isDialogOpen = true, vehicle = {}}, {__index = ADS_InspectionDialog})
dialog.technicalFluidsList = element(0, 0.9)
dialog.filtersList = element(0, 0.9)
dialog.coolingAndAirList = element(0, 0.9)
dialog.lubricationList = element(0, 0.9)
dialog.findingsList = element(0, 0.9)
dialog.fluidConditionTooltipBox = element(0, 620 / 1920)
dialog.fluidConditionTooltipSurface = element(2 / 1920, 636 / 1920)
dialog.fluidConditionTooltipTitle = element(0, 564 / 1920)
dialog.fluidConditionTooltipDivider = element(0, 600 / 1920)
dialog.fluidConditionTooltipInfo = element(0, 24 / 1920)
for index = 1, 24 do dialog["fluidConditionTooltipLine" .. index] = element(0, 600 / 1920) end
for index = 1, 6 do dialog["fluidConditionTooltipStatus" .. index] = element(0, 600 / 1920) end
local fields = {
    inspectionIcon = element(0.01, 0.02), inspectionTitle = element(0.04, 0.10),
    tierBadge = element(0.15, 0.02), tierBadgeText = element(0.15, 0.02),
    inspectionCondition = element(0.20, 140 / 1920)
}
fields.inspectionReplacementText = element(0.30, 0.03)
fields.inspectionReplacement = element(0.30, 0.03)
fields.inspectionHoursAction = element(0.35, 0.03)
fields.inspectionLevelContainer = element(0.40, 0.20)
fields.inspectionCapacityText = element(0.65, 0.08)
fields.inspectionCapacity = element(0.65, 0.08)
fields.findingIcon = element(0.01, 0.02)
fields.findingText = element(0.04, 0.66)
local cell = {getAttribute = function(_, name) return fields[name] end}
local hoveredCell = cell
dialog.technicalFluidsList.getElementAtScreenPosition = function() return hoveredCell end
dialog.filtersList.getElementAtScreenPosition = function() return hoveredCell end
dialog.coolingAndAirList.getElementAtScreenPosition = function() return hoveredCell end
dialog.lubricationList.getElementAtScreenPosition = function() return hoveredCell end
dialog.findingsList.getElementAtScreenPosition = function() return hoveredCell end
g_gui.currentListener = {target = dialog}

local greaseKeys = {workUnitLubrication = true, chassisLubrication = true, loaderLubrication = true, hitchLubrication = true}
local filterKeys = {airFilter = true, oilFilter = true, fuelFilter = true, transmissionHydraulicOilFilter = true}
local buildFindings
for index = 1, 50 do
    local name, value = debug.getupvalue(ADS_InspectionDialog.updateScreen, index)
    if name == nil then break end
    if name == "buildFindingsData" then buildFindings = value end
end
check(buildFindings ~= nil, "exercise the actual finding row builder")
local function bind(key, hydraulics, supported)
    dialog.vehicle.hydraulics = hydraulics
    local row = {consumableKey = key, title = key, supported = supported, showBar = true,
        conditionStatusKey = "ads_inspection_status_serviceable"}
    local isExternal = key == "radiator" or key == "airIntake"
    local isGrease = greaseKeys[key] == true
    local isFinding = key == "findingsNone" or key == "findingsSuspicious"
    if isFinding then row = buildFindings(key == "findingsSuspicious" and {"observed symptom"} or {})[1] end
    if isExternal then row.consumableKey, row.target = nil, key end
    local isPart = not isExternal and not isGrease and not isFinding and key ~= "motorOil" and key ~= "transmissionHydraulicOil" and key ~= "coolant"
    dialog.technicalFluidsList:setVisible(not isPart and not isExternal and not isGrease and not isFinding)
    dialog.filtersList:setVisible(isPart)
    dialog.coolingAndAirList:setVisible(isExternal)
    dialog.lubricationList:setVisible(isGrease)
    dialog.findingsList:setVisible(isFinding)
    local list = isFinding and dialog.findingsList or isGrease and dialog.lubricationList or isExternal and dialog.coolingAndAirList
        or isPart and dialog.filtersList or dialog.technicalFluidsList
    if isFinding then dialog.findingsData = {row}
    elseif isGrease then dialog.lubricationData = {row}
    elseif isExternal then dialog.coolingAndAirData = {row}
    elseif isPart then dialog.filtersData = {row} else dialog.technicalFluidsData = {row} end
    for _, name in ipairs({"tierBadge", "tierBadgeText", "inspectionReplacement", "inspectionReplacementText",
        "inspectionHoursAction", "inspectionLevelContainer", "inspectionCapacity", "inspectionCapacityText"}) do
        fields[name]:setVisible(not isExternal)
    end
    dialog.activeTooltipRow = row
    dialog:populateCellForItemInSection(list, 1, 1, cell)
    return row
end

local function popupText()
    local lines = {}
    for index = 1, 24 do
        local line = dialog["fluidConditionTooltipLine" .. index]
        if line.visible then
            local prefix = ""
            for statusIndex = 1, 6 do
                local label = dialog["fluidConditionTooltipStatus" .. statusIndex]
                if label.visible and label.position[2] == line.position[2] then
                    prefix = label.text
                    check(math.abs(label.position[1] + label.size[1] - line.position[1]) < 0.00001,
                        "colored status meets its white explanation without overlap")
                end
            end
            local fragments = {}
            for inlineIndex = 1, inlineCount do
                local fragment = dialog["fluidConditionTooltipInline" .. inlineIndex]
                if fragment.visible and fragment.position[2] == line.position[2] then
                    fragments[#fragments + 1] = fragment
                end
            end
            table.sort(fragments, function(left, right) return left.position[1] < right.position[1] end)
            local text = prefix .. line.text
            local rightEdge = line.position[1] + line.size[1]
            for _, fragment in ipairs(fragments) do
                check(math.abs(fragment.position[1] - rightEdge) < 0.00001, "inline font runs meet without overlap")
                text = text .. fragment.text
                rightEdge = fragment.position[1] + fragment.size[1]
            end
            table.insert(lines, text)
            local isWhite = line.textColor[1] == 1 and line.textColor[2] == 1 and line.textColor[3] == 1
            local isOrange = line.textColor[1] == ADS_Utils.COLOR_ORANGE[1]
                and line.textColor[2] == ADS_Utils.COLOR_ORANGE[2] and line.textColor[3] == ADS_Utils.COLOR_ORANGE[3]
            local isGreaseColor = false
            if greaseKeys[dialog.activeTooltipRow.consumableKey] then
                for _, color in pairs(tierColors) do
                    if line.textColor[1] == color[1] and line.textColor[2] == color[2] and line.textColor[3] == color[3] then
                        isGreaseColor = true
                    end
                end
            end
            check(isWhite or isOrange or isGreaseColor, "body uses only white, service orange or grease type colors")
        end
    end
    return table.concat(lines, " ")
end

local function hover(name, expectedKind)
    local field = fields[name]
    g_lastMousePosX, g_lastMousePosY = field.absPosition[1] + 0.005, field.absPosition[2] + 0.01
    dialog:hideFluidConditionTooltip()
    dialog:updateFluidConditionTooltip(16)
    dialog:updateFluidConditionTooltip(499)
    check(not dialog.fluidConditionTooltipBox.visible, "hover delay must elapse")
    dialog:updateFluidConditionTooltip(1)
    check(dialog.fluidConditionTooltipBox.visible, "hover must open the tooltip")
    local popup = dialog.fluidConditionTooltipBox
    local title = dialog.fluidConditionTooltipTitle
    local divider = dialog.fluidConditionTooltipDivider
    local kind = expectedKind or (name == "findingIcon" or name == "findingText") and "findings"
        or (name == "partStatus" or name == "statusIcon") and "maintenanceStates"
        or name == "inspectionCondition" and "states"
        or (name == "tierBadge" or name == "tierBadgeText") and "tiers"
        or (name:find("Replacement") or name:find("Hours")) and "hours"
        or name:find("Level") and "level"
        or name:find("Capacity") and "volume" or "info"
    local row = dialog.activeTooltipRow
    local isExternal = row.target == "radiator" or row.target == "airIntake"
    local isGrease = greaseKeys[row.consumableKey] == true
    local isPart = row.consumableKey ~= "motorOil" and row.consumableKey ~= "transmissionHydraulicOil" and row.consumableKey ~= "coolant"
    local titleKey = isGrease and kind == "states" and "ads_inspection_tip_title_grease_states"
        or kind == "maintenanceQuality" and "ads_ws_detail_quality"
        or kind == "maintenanceLevel" and "ads_inspection_tip_title_level"
        or kind == "topUp" and "ads_ws_tip_title_top_up"
        or kind == "replaceFluid" and "ads_ws_tip_title_replace_fluid"
        or kind == "maintenanceStates" and filterKeys[row.consumableKey] and "ads_ws_tip_title_filter_states"
        or kind == "maintenanceStates" and "ads_inspection_tip_title_states"
        or isGrease and kind == "tiers" and "ads_inspection_tip_title_grease_types"
        or kind == "states" and isExternal and "ads_inspection_tip_title_clogging"
        or kind == "states" and isPart and "ads_inspection_tip_title_consumable_states"
        or "ads_inspection_tip_title_" .. kind
    check(title.text == g_i18n:getText(titleKey), "header names the hovered parameter")
    check(math.abs(title.position[1] - 20 / 1920) < 0.00001, "horizontal padding is doubled")
    check(math.abs(popup.size[2] - title.position[2] - title.size[2] - 16 / 1080) < 0.00001, "header top padding is doubled")
    check(math.abs(popup.size[1] - dialog.fluidConditionTooltipSurface.size[1] - 4 / 1920) < 0.00001, "surface leaves a two-pixel border")
    check(dialog.fluidConditionTooltipLine1.position[2] + 22 / 1080 < divider.position[2], "divider separates header and body")
    check(divider.position[2] < title.position[2], "divider sits below the title")
    check(dialog.fluidConditionTooltipInfo.position[1] > title.position[1] + title.size[1], "information icon clears the title")
    local lastVisibleLine = nil
    for index = 1, 24 do
        local line = dialog["fluidConditionTooltipLine" .. index]
        if line.visible then
            lastVisibleLine = line
            if kind ~= "info" or row.supported == false or isExternal then
                check(not line.textBold, "bold service hours never leak to another tooltip")
                check(line.textColor[1] == 1 and line.textColor[2] == 1 and line.textColor[3] == 1,
                    "orange service note never leaks to another tooltip")
            end
        end
    end
    if kind == "info" and row.supported ~= false and not isExternal and not isGrease then
        local boldCount = 0
        for _, group in ipairs({{"fluidConditionTooltipLine", 24}, {"fluidConditionTooltipInline", inlineCount}}) do
            for index = 1, group[2] do
                local fragment = dialog[group[1] .. index]
                if fragment.visible and fragment.textBold then
                    boldCount = boldCount + 1
                    check(fragment.text:find("operating hours", 1, true), "bold span includes the value and its unit")
                    check(not fragment.text:find("[b]", 1, true), "formatting markup never reaches the GUI")
                end
            end
        end
        local expectedCount = replacementIntervals[row.consumableKey] == nil and 0
            or (isPart or row.consumableKey == "coolant") and 1
            or replacementIntervals[row.consumableKey == "motorOil" and "oilFilter" or "transmissionHydraulicOilFilter"] == nil and 1 or 2
        check(boldCount == expectedCount, "all recommended intervals are bold")
        for channel = 1, 4 do
            check(lastVisibleLine.textColor[channel] == ADS_Utils.COLOR_ORANGE[channel], "service note is orange at the bottom")
        end
    end
    return popupText()
end

for _, definition in ipairs({
    {"motorOil", true, "motorOil", "oil_darkened", "oil_degraded"},
    {"transmissionHydraulicOil", true, "hydraulicOil", "hydraulic_fluid_cloudy", "hydraulic_fluid_contaminated"},
    {"transmissionHydraulicOil", false, "transmissionOil", "hydraulic_fluid_cloudy", "hydraulic_fluid_contaminated"},
    {"coolant", true, "coolant", "coolant_inhibitors_low", "coolant_depleted"}
}) do
    local row = bind(definition[1], definition[2], true)
    check(fields.inspectionCondition.size[1] == 140 / 1920, "condition keeps its full width")
    for _, field in ipairs({"inspectionIcon", "inspectionTitle"}) do
        check(hover(field):find("ads_inspection_tip_" .. definition[3] .. "_info", 1, true), "name and icon explain the fluid")
    end
    for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
        local tierText = hover(field)
        local introPosition = tierText:find("ads_inspection_tip_intro_tiers", 1, true)
        local variantsPosition = tierText:find("ads_inspection_tip_" .. definition[3] .. "_tiers", 1, true)
        check(introPosition ~= nil and variantsPosition ~= nil and introPosition < variantsPosition,
            "class explanation precedes fluid-specific variants")
        for index, tier in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
            local label = dialog["fluidConditionTooltipStatus" .. index]
            check(label.visible, "tier name is a separate colored prefix")
            for channel = 1, 4 do
                check(label.textColor[channel] == tierColors[tier][channel], "tier name uses its badge palette")
            end
        end
        check(not dialog.fluidConditionTooltipStatus4.visible, "unused status prefixes are cleared for tier help")
    end
    local text = hover("inspectionCondition")
    local introKey = definition[1] == "coolant" and "ads_inspection_tip_intro_coolant_states"
        or "ads_inspection_tip_intro_oil_states"
    local previousPosition = assert(text:find(introKey, 1, true))
    for index, status in ipairs({"serviceable", definition[4], "near_minimum", definition[5], "below_minimum", "absent"}) do
        local position = text:find("ads_inspection_status_" .. status, 1, true)
        check(position ~= nil and position > previousPosition, "states follow the explanation in color groups: " .. status)
        previousPosition = position
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.technicalFluidsList, 1, 1, cell)
        local label = dialog["fluidConditionTooltipStatus" .. index]
        for channel = 1, 4 do
            check(label.textColor[channel] == fields.inspectionCondition.textColor[channel],
                "tooltip status matches the inspection color")
        end
    end
    if definition[1] == "coolant" then
        check(text:find("ads_inspection_tip_coolant_below_minimum", 1, true), "coolant shortage explains cooling")
    end
    for _, field in ipairs({"inspectionReplacementText", "inspectionReplacement", "inspectionHoursAction"}) do
        check(hover(field):find("ads_inspection_tip_hours", 1, true), "counter and pencil explain replacement hours")
    end
    for _, field in ipairs({"inspectionCapacityText", "inspectionCapacity"}) do
        check(hover(field):find("ads_inspection_tip_volume", 1, true), "volume value and pill explain the capacity")
    end
    local levelText = hover("inspectionLevelContainer")
    local previousPosition = assert(levelText:find("ads_inspection_tip_level_intro", 1, true))
    for index, color in ipairs({"green", "yellow", "red"}) do
        local position = levelText:find("ads_inspection_tip_level_" .. color, 1, true)
        check(position ~= nil and position > previousPosition, "level explanation follows the color order")
        previousPosition = position
        local status = ({"serviceable", "near_minimum", "below_minimum"})[index]
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.technicalFluidsList, 1, 1, cell)
        for channel = 1, 4 do
            check(dialog["fluidConditionTooltipStatus" .. index].textColor[channel]
                == fields.inspectionCondition.textColor[channel], "level color words use the inspection palette")
        end
    end
    check(levelText:find("ads_inspection_tip_level_maximum", 1, true), "level help explains MAX")
    check(not dialog.fluidConditionTooltipStatus4.visible, "level help clears unused colored labels")
end

-- The second list shares the popup, but must use its own row and descriptions.
for _, definition in ipairs({
    {"airFilter", true, "airFilter", "airFilter", {"clean", "filter_loading", "filter_restricted", "dismantled"}},
    {"oilFilter", true, "oilFilter", "internalFilter", {"requires_disassembly"}},
    {"fuelFilter", true, "fuelFilter", "internalFilter", {"requires_disassembly"}},
    {"transmissionHydraulicOilFilter", true, "hydraulicOilFilter", "internalFilter", {"requires_disassembly"}},
    {"transmissionHydraulicOilFilter", false, "transmissionOilFilter", "internalFilter", {"requires_disassembly"}},
    {"battery", true, "battery", "battery", {"serviceable", "battery_oxidation", "battery_corrosion", "dismantled"}}
}) do
    local row = bind(definition[1], definition[2], true)
    check(cell.adsFluidTooltipRow == row, "filter list uses the current part, never stale fluid data")
    check(cell.adsFluidTooltipType == definition[3], "part name matches the vehicle capability")
    for _, field in ipairs({"inspectionIcon", "inspectionTitle"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_" .. definition[3] .. "_info", 1, true), "name and icon explain this part")
        local note = definition[4] == "internalFilter" and "ads_inspection_tip_internalFilter_note"
            or "ads_inspection_tip_consumable_note"
        check(text:find(note, 1, true), "part gets the appropriate maintenance disclaimer")
        if definition[1] == "battery" then
            check(text:find("ads_inspection_tip_service_battery", 1, true), "battery replacement follows condition")
            check(not text:find("operating hours", 1, true), "battery has no invented fixed service interval")
        elseif definition[1] == "oilFilter" then
            check(text:find("ads_inspection_tip_service_oilFilter 5.0 operating hours", 1, true), "oil filter uses its configured plan")
        end
    end
    local text = hover("inspectionCondition")
    local previous = assert(text:find("ads_inspection_tip_intro_" .. definition[4] .. "_states", 1, true))
    for index, status in ipairs(definition[5]) do
        local position = text:find("ads_inspection_status_" .. status, 1, true)
        check(position ~= nil and position > previous, "available part states follow their introduction")
        previous = position
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.filtersList, 1, 1, cell)
        local label = dialog["fluidConditionTooltipStatus" .. index]
        check(label.visible, "part state is a colored prefix")
        for channel = 1, 4 do
            check(label.textColor[channel] == fields.inspectionCondition.textColor[channel],
                "part state matches its inspection row color")
        end
    end
    check(not dialog["fluidConditionTooltipStatus" .. (#definition[5] + 1)].visible,
        "part tooltip clears unused fluid state labels")
    if definition[4] == "internalFilter" then
        check(text:find("ads_inspection_tip_filter_disassembly", 1, true), "internal filter explains removal")
        check(not text:find("ads_inspection_status_clean", 1, true), "internal filter does not expose hidden condition states")
    end
    for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
        local text = hover(field)
        local intro = assert(text:find("ads_inspection_tip_intro_" .. definition[4] .. "_tiers", 1, true))
        check(assert(text:find("ads_inspection_tip_" .. definition[4] .. "_tiers", 1, true)) > intro,
            "part-specific class introduction precedes its use cases")
        for index, tier in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
            local label = dialog["fluidConditionTooltipStatus" .. index]
            for channel = 1, 4 do
                check(label.textColor[channel] == tierColors[tier][channel], "part tiers use the badge colors")
            end
        end
    end
    for _, field in ipairs({"inspectionReplacementText", "inspectionReplacement", "inspectionHoursAction"}) do
        check(hover(field):find("ads_inspection_tip_consumable_hours", 1, true), "part counter and pencil explain recorded replacement")
    end
end

bind("airFilter", true, true)
replacementIntervals.airFilter = 2.5
displayScale = 12
check(hover("inspectionTitle"):find("30.0 operating hours", 1, true), "part service hours read the current settings and display scale")
replacementIntervals.airFilter = nil
check(hover("inspectionTitle"):find("ads_inspection_tip_service_consumable_unconfigured", 1, true), "missing part plan uses no hardcoded interval")
replacementIntervals.airFilter, displayScale = 5, 1
bind("fuelFilter", true, false)
check(hover("inspectionCondition"):find("ads_inspection_tip_consumable_not_applicable", 1, true), "unsupported part explains N/A")

-- With both lists visible, the cursor must select the part list's own cell.
bind("airFilter", true, true)
dialog.technicalFluidsList:setVisible(true)
dialog.technicalFluidsList.absPosition[2] = 0.5
check(hover("inspectionTitle"):find("ads_inspection_tip_airFilter_info", 1, true), "visible fluid list does not steal hover from filters")
dialog.technicalFluidsList.absPosition[2] = 0.2

for _, key in ipairs({"radiator", "airIntake"}) do
    local row = bind(key, true, true)
    check(cell.adsFluidTooltipRow == row and cell.adsFluidTooltipType == key,
        "cooling list binds its own external target without a consumable key")
    for _, field in ipairs({"inspectionIcon", "inspectionTitle"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_" .. key .. "_info", 1, true), "external name and icon explain the correct target")
        check(text:find("ads_inspection_tip_cleanfix_install", 1, true), "external purpose explains how to obtain CleanFix")
        check(text:find("ads_ws_additional_title / ads_ws_additional_section_upgrades / ads_ws_additional_reversible_cooling_fan_name", 1, true),
            "CleanFix instructions use the current localized workshop names")
        check(text:find("ads_inspection_tip_cleanfix_use", 1, true), "external purpose explains fan cleaning")
        check(not text:find("ads_inspection_tip_service_", 1, true), "external cleaning has no replacement schedule")
    end
    local text = hover("inspectionCondition")
    local previous = assert(text:find("ads_inspection_tip_intro_" .. key .. "_states", 1, true))
    for index, status in ipairs({"clean", "slightly_dirty", "dirty", "critically_clogged"}) do
        local position = text:find("ads_inspection_status_" .. status, 1, true)
        check(position ~= nil and position > previous, "external states follow their introduction in severity order")
        previous = position
        check(text:find("ads_inspection_tip_" .. key .. "_" .. status, 1, true), "external state explanation matches the target")
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.coolingAndAirList, 1, 1, cell)
        local label = dialog["fluidConditionTooltipStatus" .. index]
        check(label.visible, "external state label is visible")
        for channel = 1, 4 do
            check(label.textColor[channel] == fields.inspectionCondition.textColor[channel],
                "external state label matches the row palette")
        end
    end
    check(not dialog.fluidConditionTooltipStatus5.visible and not dialog.fluidConditionTooltipStatus6.visible,
        "external state help clears old fluid labels")
    bind(key, true, false)
    check(hover("inspectionCondition"):find("ads_inspection_tip_external_not_applicable", 1, true), "unsupported external target explains N/A")
end

bind("radiator", true, true)
dialog.technicalFluidsList:setVisible(true)
dialog.filtersList:setVisible(true)
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2] = 0.5, 0.4
check(hover("inspectionTitle"):find("ads_inspection_tip_radiator_info", 1, true), "other visible lists do not steal radiator hover")
bind("airIntake", true, true)
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "rebound cooling row resets help")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_airIntake_info", 1, true), "rebound cooling row explains the new target")
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2] = 0.2, 0.2

for _, key in ipairs({"workUnitLubrication", "chassisLubrication", "loaderLubrication", "hitchLubrication"}) do
    local row = bind(key, true, true)
    check(cell.adsFluidTooltipRow == row and cell.adsFluidTooltipType == key, "lubrication rows bind their current point")
    for _, field in ipairs({"inspectionIcon", "inspectionTitle"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_" .. key .. "_info", 1, true), "grease purpose matches the point")
        check(text:find("ads_inspection_tip_grease_wear", 1, true), "grease purpose explains when extra wear appears")
        check(not text:find("[g=", 1, true) and not text:find("[/g]", 1, true), "grease color markup never reaches the GUI")
        for tier, name in pairs({PREMIUM = "Bearing grease", ORIGINAL = "heavy-duty MoS2 grease", LIZARD = "universal grease"}) do
            local found = false
            for _, group in ipairs({{"fluidConditionTooltipLine", 24}, {"fluidConditionTooltipInline", inlineCount}}) do
                for index = 1, group[2] do
                    local fragment = dialog[group[1] .. index]
                    if fragment.visible and fragment.text:find(name, 1, true) then
                        found = true
                        check(not fragment.textBold, "grease coloring does not inherit bold service hours")
                        for channel = 1, 4 do
                            check(fragment.textColor[channel] == tierColors[tier][channel],
                                "grease prose uses green universal, blue heavy-duty and violet bearing")
                        end
                    end
                end
            end
            check(found, "all three grease names render as complete colored spans")
        end
    end
    local text = hover("inspectionCondition")
    local previous = assert(text:find("ads_inspection_tip_intro_grease_states", 1, true))
    for index, status in ipairs({"lubricated", "lubricant_low", "lubrication_required"}) do
        local position = text:find("ads_inspection_status_" .. status, 1, true)
        check(position ~= nil and position > previous, "grease states follow their introduction in severity order")
        previous = position
        row.conditionStatusKey = "ads_inspection_status_" .. status
        dialog:populateCellForItemInSection(dialog.lubricationList, 1, 1, cell)
        local label = dialog["fluidConditionTooltipStatus" .. index]
        for channel = 1, 4 do
            check(label.textColor[channel] == fields.inspectionCondition.textColor[channel], "grease states match row colors")
        end
    end
    check(not dialog.fluidConditionTooltipStatus4.visible, "grease states clear old external labels")
    for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_intro_grease_types", 1, true), "grease badge explains types instead of fluid grades")
        check(text:find("ads_inspection_tip_grease_mixing", 1, true), "grease badge explains mixtures and purging")
        for index, tier in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
            for channel = 1, 4 do
                check(dialog["fluidConditionTooltipStatus" .. index].textColor[channel] == tierColors[tier][channel],
                    "grease type descriptions use the requested palette")
            end
        end
    end
end

-- Other lists stay visible in the real dialog; they must not steal the final panel's hover.
bind("chassisLubrication", true, true)
dialog.technicalFluidsList:setVisible(true)
dialog.filtersList:setVisible(true)
dialog.coolingAndAirList:setVisible(true)
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2], dialog.coolingAndAirList.absPosition[2] = 0.5, 0.4, 0.3
hover("inspectionTitle")
bind("hitchLubrication", true, true)
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "rebound grease row resets help")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_hitchLubrication_info", 1, true), "rebound grease row explains the new point")
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2], dialog.coolingAndAirList.absPosition[2] = 0.2, 0.2, 0.2

for _, definition in ipairs({{"findingsNone", false, "none"}, {"findingsSuspicious", true, "suspicious"}}) do
    local row = bind(definition[1], true, true)
    check(row.hasSuspiciousSymptoms == definition[2], "finding builder records whether an external symptom exists")
    check(cell.adsFluidTooltipRow == row and cell.adsFluidTooltipType == "findings", "finding row binds its result to the popup")
    for _, field in ipairs({"findingIcon", "findingText"}) do
        local text = hover(field)
        check(text:find("ads_inspection_tip_findings_" .. definition[3], 1, true), "finding icon and text explain their actual result")
        check(not text:find("ads_inspection_tip_findings_" .. (definition[2] and "none" or "suspicious"), 1, true),
            "finding explanation does not mix clean and suspicious outcomes")
        for index = 1, 6 do
            check(not dialog["fluidConditionTooltipStatus" .. index].visible, "finding help clears old colored state prefixes")
        end
        for index = 1, inlineCount do
            check(not dialog["fluidConditionTooltipInline" .. index].visible, "finding help clears old styled inline runs")
        end
    end
end

bind("findingsNone", true, true)
dialog.technicalFluidsList:setVisible(true)
dialog.filtersList:setVisible(true)
dialog.coolingAndAirList:setVisible(true)
dialog.lubricationList:setVisible(true)
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2] = 0.6, 0.5
dialog.coolingAndAirList.absPosition[2], dialog.lubricationList.absPosition[2] = 0.4, 0.3
hover("findingText")
bind("findingsSuspicious", true, true)
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "rebound finding row resets help")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_findings_suspicious", 1, true), "rebound finding row shows the detected-sign explanation")
dialog.activeTooltipRow.hasSuspiciousSymptoms = false
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "changed finding result resets help even on the same row")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_findings_none", 1, true), "changed finding result does not retain an old warning")
dialog.technicalFluidsList.absPosition[2], dialog.filtersList.absPosition[2] = 0.2, 0.2
dialog.coolingAndAirList.absPosition[2], dialog.lubricationList.absPosition[2] = 0.2, 0.2

check(#dialog.fluidConditionTooltipBox.createdInlineElements == inlineCount,
    "missing inline elements are created once and reused by every tooltip")
for index = 1, inlineCount do
    check(dialog["fluidConditionTooltipInline" .. index].parent == dialog.fluidConditionTooltipBox,
        "inline fragments belong to the popup")
end

-- Display scaling applies to the recommendation, never the underlying interval.
bind("motorOil", true, true)
check(hover("inspectionTitle"):find("5.0 operating hours / 5.0 operating hours", 1, true), "oil and filter recommendation use the plan")
displayScale = 12
check(hover("inspectionTitle"):find("60.0 operating hours / 60.0 operating hours", 1, true), "IOT display scale matches the hour counter")
check(replacementIntervals.motorOil == 5, "IOT leaves real service hours untouched")
displayScale = 1
replacementIntervals.motorOil = 2.5
check(hover("inspectionTitle"):find("2.5 operating hours / 5.0 operating hours", 1, true), "reopened help reads updated recommendations")
replacementIntervals.oilFilter = nil
check(hover("inspectionTitle"):find("ads_inspection_tip_service_fluid_only 2.5 operating hours", 1, true), "missing filter plan uses fluid-only guidance")
replacementIntervals.motorOil = nil
check(hover("inspectionTitle"):find("ads_inspection_tip_service_unconfigured", 1, true), "missing fluid plan has no hardcoded interval")
replacementIntervals.motorOil, replacementIntervals.oilFilter = 5, 5

-- A list may rebind the same elements while the cursor stays still.
bind("motorOil", true, true)
hover("inspectionTitle")
bind("coolant", true, true)
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "recycled row resets the popup")
dialog:updateFluidConditionTooltip(500)
check(popupText():find("ads_inspection_tip_coolant_info", 1, true), "recycled row explains its new fluid")

bind("motorOil", true, false)
check(hover("inspectionCondition"):find("ads_inspection_tip_fluid_not_applicable", 1, true), "unsupported fluid explains N/A")
fields.tierBadge:setVisible(false)
fields.tierBadgeText:setVisible(false)
g_lastMousePosX = 0.155
dialog:updateFluidConditionTooltip(500)
check(not dialog.fluidConditionTooltipBox.visible, "hidden badges have no hover target")

bind("motorOil", true, true)
hover("inspectionTitle")
g_gui.currentListener = {target = {}}
dialog:updateFluidConditionTooltip(16)
check(not dialog.fluidConditionTooltipBox.visible, "modal window hides help")
g_gui.currentListener = {target = dialog}
hover("inspectionIcon")
showCursor = false
dialog:updateFluidConditionTooltip(16)
check(not dialog.fluidConditionTooltipBox.visible, "hidden cursor hides help")
showCursor = true
hover("inspectionIcon")
hoveredCell = nil
dialog:updateFluidConditionTooltip(16)
check(not dialog.fluidConditionTooltipBox.visible, "empty list space hides help")
hoveredCell = cell
hover("inspectionIcon")
g_lastMousePosX = 0.95
dialog:updateFluidConditionTooltip(16)
check(not dialog.fluidConditionTooltipBox.visible, "outside visible list hides help")

dialog.filtersData = {{consumableKey = "airFilter", title = "filter"}}
local filterCell = {getAttribute = function() return nil end}
dialog:populateCellForItemInSection(dialog.filtersList, 1, 1, filterCell)
check(filterCell.adsFluidTooltipRow == dialog.filtersData[1], "filter rows bind their own tooltip data")

-- Workshop Maintenance uses the same content and renderer with its own field names.
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")
local inspection = dialog
local workshop = setmetatable({vehicle = inspection.vehicle, isDialogOpen = true, activePage = "maintenance",
    expandedServiceRows = {}, orderSelection = {}, orderQualityById = {}, orderList = {}, orderListItems = {},
    isManageList = function() return false end}, {__index = ADS_WorkshopDialog})
for name, value in pairs(inspection) do
    if name:find("fluidConditionTooltip", 1, true) == 1 then workshop[name] = value end
end
workshop.maintenanceList = element(0, 0.9)
workshop.maintenanceList.getElementAtScreenPosition = function() return hoveredCell end
workshop.overviewList = element(0, 0.9)
workshop.overviewList.getElementAtScreenPosition = function() return hoveredCell end
fields.partIcon, fields.partName = fields.inspectionIcon, fields.inspectionTitle
fields.replacementHours, fields.replacementHoursSurface = fields.inspectionReplacementText, fields.inspectionReplacement
fields.statusIcon, fields.partStatus = element(0.78, 0.02), element(0.81, 0.08)
-- The existing geometry assertions exercise the real workshop hover adapter.
workshop.updateFluidConditionTooltip = ADS_WorkshopDialog.updateConsumableTooltip
workshop.hideFluidConditionTooltip = ADS_ConsumableTooltip.hide
dialog = workshop
g_gui.currentListener = {target = workshop}
local cloneOverviewRow
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_WorkshopDialog.buildServiceData, index)
    if name == "cloneServiceRow" then cloneOverviewRow = value end
    if name == nil then break end
end
check(cloneOverviewRow ~= nil, "exercise the actual Overview row clone")
local function bindWorkshop(key, hydraulics, expanded, page)
    workshop.vehicle.hydraulics = hydraulics
    workshop.activePage = page or "maintenance"
    local row = {consumableKey = key, name = key, icon = "consumables/" .. key .. ".dds",
        expansionKey = "consumable:" .. key, replacementHours = not greaseKeys[key] and "2.0 h" or nil,
        status = "normal", statusIcon = "workshop_status_normal.dds"}
    workshop.maintenanceSections = {{items = {row}}}
    local list = workshop.maintenanceList
    if workshop.activePage == "overview" then
        row = cloneOverviewRow(row)
        workshop.overviewSections = {{items = {row}}}
        list = workshop.overviewList
    end
    workshop.activeTooltipRow = row
    workshop.expandedServiceRows = {[row.expansionKey] = expanded == true}
    workshop:populateCellForItemInSection(list, 1, 1, cell)
    return row
end
for _, definition in ipairs({
    {"motorOil", true, "motorOil"}, {"transmissionHydraulicOil", true, "hydraulicOil"},
    {"transmissionHydraulicOil", false, "transmissionOil"}, {"coolant", true, "coolant"},
    {"airFilter", true, "airFilter"}, {"oilFilter", true, "oilFilter"}, {"fuelFilter", true, "fuelFilter"},
    {"transmissionHydraulicOilFilter", true, "hydraulicOilFilter"},
    {"transmissionHydraulicOilFilter", false, "transmissionOilFilter"}, {"battery", true, "battery"},
    {"workUnitLubrication", true, "workUnitLubrication"}, {"chassisLubrication", true, "chassisLubrication"},
    {"loaderLubrication", true, "loaderLubrication"}, {"hitchLubrication", true, "hitchLubrication"}
}) do
    for _, expanded in ipairs({false, true}) do
        for _, page in ipairs({"maintenance", "overview"}) do
            local row = bindWorkshop(definition[1], definition[2], expanded, page)
            check(cell.adsFluidTooltipRow == row and cell.adsFluidTooltipType == definition[3], "maintenance cell binds its consumable")
            for _, field in ipairs({"partIcon", "partName"}) do
                check(hover(field):find("ads_inspection_tip_" .. definition[3] .. "_info", 1, true), "workshop icon/name reuses inspection purpose")
            end
            local typeKey = greaseKeys[definition[1]] and "ads_inspection_tip_intro_grease_types"
                or definition[1] == "airFilter" and "ads_inspection_tip_intro_airFilter_tiers"
                or definition[1] == "battery" and "ads_inspection_tip_intro_battery_tiers"
                or definition[1]:find("Filter") and "ads_inspection_tip_intro_internalFilter_tiers" or "ads_inspection_tip_intro_tiers"
            for _, field in ipairs({"tierBadge", "tierBadgeText"}) do
                check(hover(field):find(typeKey, 1, true), "workshop type badge reuses the consumable-specific explanation")
            end
            if not greaseKeys[definition[1]] then
                local key = (definition[1] == "motorOil" or definition[1] == "transmissionHydraulicOil" or definition[1] == "coolant")
                    and "ads_inspection_tip_hours" or "ads_inspection_tip_consumable_hours"
                for _, field in ipairs({"replacementHours", "replacementHoursSurface"}) do
                    check(hover(field):find(key, 1, true), "workshop counter and surface reuse replacement-hour help")
                end
            end
            local fluid = definition[1] == "motorOil" or definition[1] == "transmissionHydraulicOil" or definition[1] == "coolant"
            for _, field in ipairs({"statusIcon", "partStatus"}) do
                if fluid then
                    local text = hover(field)
                    check(text:find("ads_ws_tip_fluid_states_intro", 1, true), "fluid status starts with the confirmed-data explanation")
                    check(text:find("ads_ws_tip_fluid_states_note", 1, true), "fluid status ends with replacement priority and both readings")
                    check(text:find("ads_ws_tip_" .. definition[3] .. "_topUp", 1, true), "low-level consequences match the fluid")
                    check(text:find("ads_ws_tip_" .. definition[3] .. "_replace", 1, true), "quality consequences match the fluid")
                    local previous = 0
                    for statusIndex, status in ipairs({
                        {"normal", "ads_ws_component_status_normal", {0.455, 0.565, 0.115, 1}},
                        {"attention", "ads_ws_component_status_attention", {0.95, 0.78, 0.02, 1}},
                        {"topUp", "ads_state_fluid_overall_top_up_required", {0.9, 0.16, 0.12, 1}},
                        {"replace", "ads_ws_component_status_replacement", {0.9, 0.16, 0.12, 1}},
                        {"unknown", "ads_spec_state_unknown", {0.65, 0.65, 0.65, 1}}
                    }) do
                        local position = text:find("ads_ws_tip_fluid_state_" .. status[1], 1, true)
                        check(position ~= nil and position > previous, "service states remain grouped by color")
                        previous = position
                        local label = workshop["fluidConditionTooltipStatus" .. statusIndex]
                        check(label.visible and label.text == g_i18n:getText(status[2]), "status labels match the workshop row")
                        for channel = 1, 4 do
                            check(label.textColor[channel] == status[3][channel], "status labels use the workshop palette")
                        end
                    end
                    check(not workshop.fluidConditionTooltipStatus6.visible, "fluid service help clears unused status labels")
                elseif filterKeys[definition[1]] then
                    local text = hover(field)
                    check(text:find("ads_ws_tip_filter_states_intro", 1, true), "filter status explains confirmed data and ageing")
                    check(text:find("ads_ws_tip_filter_effect_" .. definition[1], 1, true), "filter status uses its own contamination effects")
                    local statuses = {
                        {"normal", "ads_ws_component_status_normal", {0.455, 0.565, 0.115, 1}},
                        {"attention", "ads_ws_component_status_attention", {0.95, 0.78, 0.02, 1}},
                        {"replace", "ads_ws_component_status_replacement", {0.9, 0.16, 0.12, 1}}
                    }
                    if definition[1] == "airFilter" then
                        statuses[#statuses + 1] = {"dismantled", "ads_ws_component_status_dismantled", {0.9, 0.16, 0.12, 1}}
                        check(text:find("ads_ws_tip_filter_airFilter_cleaning", 1, true), "air filter help explains blowing out and periodic replacement")
                    else
                        check(not text:find("ads_ws_tip_filter_state_dismantled", 1, true), "internal filters do not claim to be removable by hand")
                        check(not text:find("ads_ws_tip_filter_airFilter_cleaning", 1, true), "internal filters do not offer air-filter cleaning")
                    end
                    statuses[#statuses + 1] = {"unknown", "ads_spec_state_unknown", {0.65, 0.65, 0.65, 1}}
                    local previous = 0
                    for statusIndex, status in ipairs(statuses) do
                        local position = text:find("ads_ws_tip_filter_state_" .. status[1], 1, true)
                        check(position ~= nil and position > previous, "filter states remain grouped by color")
                        previous = position
                        local label = workshop["fluidConditionTooltipStatus" .. statusIndex]
                        check(label.visible and label.text == g_i18n:getText(status[2]), "filter status labels match the workshop row")
                        for channel = 1, 4 do
                            check(label.textColor[channel] == status[3][channel], "filter statuses use the workshop palette")
                        end
                    end
                    check(not workshop["fluidConditionTooltipStatus" .. (#statuses + 1)].visible, "unused filter status prefixes are cleared")
                    check(not text:find("ads_ws_tip_fluid_state_", 1, true), "fluid recommendations never leak into filter help")
                else
                    g_lastMousePosX, g_lastMousePosY = fields[field].absPosition[1] + 0.005, 0.21
                    workshop:updateConsumableTooltip(500)
                    workshop:updateConsumableTooltip(500)
                    check(not workshop.fluidConditionTooltipBox.visible, "filter and fluid service help is not shown for battery or grease")
                end
            end
        end
    end
end
-- Expanded metric labels, bars and values share help; an action surface covers
-- every child, so moving between the title, price and button keeps one popup.
workshop.maintenanceList.absSize[2] = 0.7
workshop.overviewList.absSize[2] = 0.7
local fluidHelpFields = {"metricOneLabel", "metricOneBarTrack", "metricOneValue",
    "metricTwoLabel", "metricTwoBarTrack", "metricTwoValue", "primaryActionSurface", "secondaryActionSurface"}
for index, name in ipairs(fluidHelpFields) do
    local x = index <= 6 and ({0.01, 0.12, 0.29})[(index - 1) % 3 + 1] or index == 7 and 0.38 or 0.62
    fields[name] = element(x, index <= 6 and 0.08 or 0.22)
    fields[name].absPosition[2] = index <= 3 and 0.3 or index <= 6 and 0.4 or 0.3
    if index > 6 then fields[name].absSize[2] = 0.18 end
end
fields.primaryAction, fields.secondaryAction = element(0.40, 0.18), element(0.64, 0.18)
fields.primaryAction.absPosition[2], fields.secondaryAction.absPosition[2] = 0.32, 0.32
fields.primaryActionCartSurface, fields.secondaryActionCartSurface = element(0.4, 0.18), element(0.64, 0.18)
local function bindFluidHelp(key, hydraulics, expanded, page)
    local row = bindWorkshop(key, hydraulics, expanded, page)
    row.primaryActionKind, row.secondaryActionKind = "topUp", "replaceFluid"
    for _, name in ipairs(fluidHelpFields) do fields[name]:setVisible(expanded) end
    fields.primaryAction:setVisible(true)
    fields.secondaryAction:setVisible(true)
    fields.primaryActionCartSurface:setVisible(false)
    fields.secondaryActionCartSurface:setVisible(false)
    return row
end
for _, definition in ipairs({{"motorOil", true}, {"transmissionHydraulicOil", true},
    {"transmissionHydraulicOil", false}, {"coolant", true}}) do
    for _, expanded in ipairs({false, true}) do
        for _, page in ipairs({"maintenance", "overview"}) do
            bindFluidHelp(definition[1], definition[2], expanded, page)
            local topUp = hover("primaryAction", "topUp")
            local replace = hover("secondaryAction", "replaceFluid")
            check(topUp:find("ads_ws_tip_fluid_top_up", 1, true), "compact top-up uses the agreed explanation")
            check(replace:find("ads_ws_tip_fluid_replace", 1, true), "compact replacement uses the agreed explanation")
            check(topUp:find("ads_ws_tip_fluid_action_note", 1, true) and replace:find("ads_ws_tip_fluid_action_note", 1, true),
                "both actions explain order planning and required materials")
            if expanded then
                check(hover("primaryActionSurface", "topUp") == topUp, "the entire top-up card and button share the same help")
                check(hover("secondaryActionSurface", "replaceFluid") == replace, "the entire replacement card and button share the same help")
                hover("primaryActionSurface", "topUp")
                for _, point in ipairs({{0.4, 0.46}, {0.45, 0.38}, {0.5, 0.31}, {0.59, 0.35}}) do
                    g_lastMousePosX, g_lastMousePosY = point[1], point[2]
                    workshop:updateConsumableTooltip(16)
                    check(workshop.fluidConditionTooltipBox.visible, "moving within the card keeps its tooltip open")
                end
                local effect = definition[1] == "coolant" and "coolant" or "oil"
                for _, name in ipairs({"metricOneLabel", "metricOneBarTrack", "metricOneValue"}) do
                    local text = hover(name, "maintenanceLevel")
                    check(text:find("ads_ws_tip_fluid_level", 1, true), "level label, bar and value explain the level")
                    check(text:find("ads_ws_tip_" .. effect .. "_level_effect", 1, true), "low-level consequences match the fluid")
                    check(text:find("ads_ws_tip_fluid_reading_note", 1, true), "level help explains the age of confirmed data")
                end
                for _, name in ipairs({"metricTwoLabel", "metricTwoBarTrack", "metricTwoValue"}) do
                    local text = hover(name, "maintenanceQuality")
                    check(text:find("ads_ws_tip_fluid_quality", 1, true), "quality label, bar and value explain measurement precision")
                    check(text:find("ads_ws_tip_" .. effect .. "_quality_effect", 1, true), "quality consequences match the fluid")
                    check(text:find("ads_ws_tip_fluid_reading_note", 1, true), "quality help explains the age of confirmed data")
                    check(not workshop.fluidConditionTooltipStatus1.visible, "colored state prefixes do not leak into metric help")
                end
            end
        end
    end
end
bindFluidHelp("motorOil", true, false)
fields.primaryAction.disabled = true
check(hover("primaryAction", "topUp"):find("ads_ws_tip_fluid_top_up", 1, true), "disabled top-up still explains the procedure")
fields.secondaryActionCartSurface:setVisible(true)
g_lastMousePosX, g_lastMousePosY = 0.645, 0.33
workshop:updateConsumableTooltip(500)
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "a compact remove-from-order cart does not show add-work help")
for _, key in ipairs({"airFilter", "battery", "chassisLubrication"}) do
    bindFluidHelp(key, true, true)
    for _, name in ipairs(fluidHelpFields) do
        g_lastMousePosX, g_lastMousePosY = fields[name].absPosition[1] + 0.005, fields[name].absPosition[2] + 0.01
        workshop:updateConsumableTooltip(500)
        workshop:updateConsumableTooltip(500)
        check(not workshop.fluidConditionTooltipBox.visible, "fluid metric/action help is not shown for other consumables")
    end
end
for _, name in ipairs(fluidHelpFields) do fields[name]:setVisible(false) end
fields.primaryAction:setVisible(false)
fields.secondaryAction:setVisible(false)

bindWorkshop("motorOil", true, false)
hover("partStatus")
workshop.workInProgress = true
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "masked fluid readings do not show an old status tooltip")
workshop.workInProgress = false
hover("partName")
bindWorkshop("coolant", true, true)
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "recycled maintenance row clears the old popup")
workshop:updateConsumableTooltip(500)
check(popupText():find("ads_inspection_tip_coolant_info", 1, true), "recycled expanded row explains its new consumable")
workshop.activePage = "repair"
workshop:updateConsumableTooltip(16)
check(not workshop.fluidConditionTooltipBox.visible, "leaving Maintenance hides consumable help")
bindWorkshop("battery", true, false)
hover("partName")
workshop:populateCellForItemInSection(workshop.orderList, 1, 1, cell)
check(cell.adsFluidTooltipRow == nil and cell.adsFluidTooltipType == nil, "reusing a cell outside Maintenance clears hover metadata")
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "a cleared maintenance cell cannot open stale help")

bindWorkshop("airFilter", true, true, "overview")
local maintenanceGetter = workshop.maintenanceList.getElementAtScreenPosition
workshop.maintenanceList.getElementAtScreenPosition = function() error("Overview must not read a hidden Maintenance list") end
check(hover("partStatus"):find("ads_ws_tip_filter_airFilter_cleaning", 1, true), "Overview uses only its own visible list")
workshop.maintenanceList.getElementAtScreenPosition = maintenanceGetter
workshop.managementOnly = true
workshop:updateConsumableTooltip(16)
check(not workshop.fluidConditionTooltipBox.visible, "workshop management hides consumable help")
workshop.managementOnly = false
hover("partStatus")
workshop.overviewSections = {{items = {{name = "radiator", icon = "radiator.dds", expansionKey = "component:radiator"}}}}
workshop:populateCellForItemInSection(workshop.overviewList, 1, 1, cell)
check(cell.adsFluidTooltipRow == nil and cell.adsFluidTooltipType == nil, "an Overview component clears recycled consumable metadata")
workshop:updateConsumableTooltip(500)
check(not workshop.fluidConditionTooltipBox.visible, "Overview components never inherit filter help")

print("ADS_InspectionFluidTooltipTest: " .. checks .. " checks passed")
