-- Fluid help follows the hovered field, current row and vehicle capabilities.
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
local sourceFile = assert(io.open("gui/dialogs/ADS_InspectionDialog.lua", "r"))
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
for index = 1, 6 do
    check(xmlIds["fluidConditionTooltipStatus" .. index], "saved XML must provide every colored status")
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
g_i18n = {getText = function(_, key) return key end}
local showCursor = true
g_inputBinding = {getShowMouseCursor = function() return showCursor end}
g_gui = {}
ADS_Utils = {applyNameBadges = function() end}
ADS_Consumables = {
    getConsumableNameKey = function(vehicle, _, defaultKey)
        return vehicle.hydraulics == false and "ads_inspection_transmission_fluid" or defaultKey
    end
}
dofile("scripts/ADS_Config.lua")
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
        getTextWidth = function(self) return #self.text * 6 / 1920 end,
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
local cell = {getAttribute = function(_, name) return fields[name] end}
local hoveredCell = cell
dialog.technicalFluidsList.getElementAtScreenPosition = function() return hoveredCell end
g_gui.currentListener = {target = dialog}

local function bind(key, hydraulics, supported)
    dialog.vehicle.hydraulics = hydraulics
    local row = {consumableKey = key, title = key, supported = supported, conditionStatusKey = "ads_inspection_status_serviceable"}
    dialog.technicalFluidsData = {row}
    dialog:populateCellForItemInSection(dialog.technicalFluidsList, 1, 1, cell)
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
            table.insert(lines, prefix .. line.text)
            check(line.textColor[1] == 1 and line.textColor[2] == 1 and line.textColor[3] == 1,
                "explanations and continuation lines stay white")
        end
    end
    return table.concat(lines, " ")
end

local function hover(name)
    local field = fields[name]
    g_lastMousePosX, g_lastMousePosY = field.absPosition[1] + 0.005, 0.21
    dialog:hideFluidConditionTooltip()
    dialog:updateFluidConditionTooltip(16)
    dialog:updateFluidConditionTooltip(499)
    check(not dialog.fluidConditionTooltipBox.visible, "hover delay must elapse")
    dialog:updateFluidConditionTooltip(1)
    check(dialog.fluidConditionTooltipBox.visible, "hover must open the tooltip")
    local popup = dialog.fluidConditionTooltipBox
    local title = dialog.fluidConditionTooltipTitle
    local divider = dialog.fluidConditionTooltipDivider
    check(title.text == dialog.technicalFluidsData[1].title, "header names the fluid")
    check(math.abs(title.position[1] - 20 / 1920) < 0.00001, "horizontal padding is doubled")
    check(math.abs(popup.size[2] - title.position[2] - title.size[2] - 16 / 1080) < 0.00001, "header top padding is doubled")
    check(math.abs(popup.size[1] - dialog.fluidConditionTooltipSurface.size[1] - 4 / 1920) < 0.00001, "surface leaves a two-pixel border")
    check(dialog.fluidConditionTooltipLine1.position[2] + 22 / 1080 < divider.position[2], "divider separates header and body")
    check(divider.position[2] < title.position[2], "divider sits below the title")
    check(dialog.fluidConditionTooltipInfo.position[1] > title.position[1] + title.size[1], "information icon clears the title")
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
        check(hover(field):find("ads_inspection_tip_" .. definition[3] .. "_tiers", 1, true), "badge explains fluid-specific tiers")
    end
    local text = hover("inspectionCondition")
    for index, status in ipairs({"serviceable", definition[4], definition[5], "near_minimum", "below_minimum", "absent"}) do
        check(text:find("ads_inspection_status_" .. status, 1, true), "condition lists every state: " .. status)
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
end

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
check(filterCell.adsFluidTooltipRow == nil, "filter rows do not acquire fluid help")

print("ADS_InspectionFluidTooltipTest: " .. checks .. " checks passed")
