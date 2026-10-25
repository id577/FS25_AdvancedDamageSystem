-- Equipment and type-detail tooltips: hover delay, layout and dynamic badges.
-- Run: python tests/run_tests.py ADS_WorkshopEquipmentTooltipTest.lua
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

Class = function(class) return {__index = class} end
MessageDialog = {}
g_currentModDirectory = ""
g_i18n = {getText = function(_, key) return key end}
GuiUtils = {
    -- GuiUtils returns one array, not two Lua return values.
    getNormalizedScreenValues = function(value)
        local x, y = value:match("([%d.]+)px ([%d.]+)px")
        return {tonumber(x) / 1920, tonumber(y) / 1080}
    end,
    checkOverlayOverlap = function(x, y, left, bottom, width, height)
        return x >= left and x <= left + width and y >= bottom and y <= bottom + height
    end
}
g_inputBinding = {getShowMouseCursor = function() return true end}
g_gui = {}
dofile("scripts/ADS_Config.lua")
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")

local function element(x, width)
    return {
        visible = true,
        position = {8 / 1920, 4 / 1080},
        absPosition = {x, 0.2}, absSize = {width, 0.016},
        getIsVisible = function(self) return self.visible end,
        setVisible = function(self, visible) self.visible = visible end,
        setAbsolutePosition = function(self, xPos, yPos) self.absPosition = {xPos, yPos} end,
        setText = function(self, text) self.text = text end,
        setTextColor = function(self, r, g, b, a) self.textColor = {r, g, b, a} end,
        setPosition = function(self, x, y) self.position = {x, y} end,
        getTextWidth = function(self) return #self.text * 7 / 1920 end,
        setSize = function(self, width, height)
            self.absSize = {width or self.absSize[1], height or self.absSize[2]}
        end
    }
end
local dialog = setmetatable({isDialogOpen = true}, {__index = ADS_WorkshopDialog})
dialog.workshopEquipmentRow = element(0.1, 0.176)
dialog.workshopEquipmentTooltipBox = element(0, 0.32)
dialog.workshopEquipmentTooltipBox.absSize[2] = 0.032
dialog.workshopEquipmentTooltipText = element(0, 0.304)
dialog.workshopEquipmentTooltipText2 = element(0, 0.304)
dialog.workshopEquipmentTooltipText3 = element(0, 0.304)
g_gui.currentListener = {target = dialog}
for index = 1, 9 do
    dialog["workshopEquipmentIcon" .. index] = element(0.1 + (index - 1) * 0.02, 0.016)
end
local names = {"ads_ws_tool_jack", "ads_ws_tool_lift", "ads_ws_tool_lightCrane",
    "ads_ws_tool_heavyCrane", "ads_ws_tool_scanner", "ads_ws_tool_bench",
    "ads_ws_tool_machining", "ads_ws_tool_welding", "ads_own_equipment_paintBooth"}
local delay = ADS_Config.MAINTENANCE.WORKSHOP.EQUIPMENT_TOOLTIP_DELAY
equal(delay, 500, "equipment hover delay is half a second")
local popup = dialog.workshopEquipmentTooltipBox
dialog:hideWorkshopEquipmentTooltip()
for index, name in ipairs(names) do
    g_lastMousePosX, g_lastMousePosY = 0.108 + (index - 1) * 0.02, 0.208
    dialog:updateWorkshopEquipmentTooltip(16)
    equal(popup.visible, false, "switching icons hides the old popup")
    dialog:updateWorkshopEquipmentTooltip(delay - 1)
    equal(popup.visible, false, "delay has not elapsed")
    -- This used to fail with arithmetic on nil once the hover delay elapsed.
    dialog:updateWorkshopEquipmentTooltip(1)
    equal(popup.visible, true, "popup appears after the delay")
    equal(dialog.workshopEquipmentTooltipText.text, name, "equipment name")
    equal(popup.absSize[1], #name * 7 / 1920 + 16 / 1920, "popup fits text and side padding")
    equal(math.abs(popup.absPosition[2] - (0.216 + 6 / 1080)) < 0.000001,
        true, "popup sits above the hovered icon")
end
g_lastMousePosX = 0.118
dialog:updateWorkshopEquipmentTooltip(16)
equal(popup.visible, false, "gap between icons hides the popup")
equal(dialog.hoveredEquipmentIcon, nil, "gap resets the hover delay")
g_lastMousePosX = 0.108
dialog:updateWorkshopEquipmentTooltip(16)
dialog:updateWorkshopEquipmentTooltip(delay)
equal(popup.visible, true, "returning to an icon shows the popup")
g_gui.currentListener.target = {}
dialog:updateWorkshopEquipmentTooltip(16)
equal(popup.visible, false, "another dialog hides the popup")
g_gui.currentListener.target = dialog

-- Expanded action cards use the same popup, including when SmoothList reuses
-- an icon for a different tool or scrolls it outside the visible list bounds.
local repairTool = element(0.5, 0.016)
repairTool.adsToolId = "bench"
local replaceTool = element(0.6, 0.016)
replaceTool.adsToolId = "scanner"
local attributes = {primaryActionToolIcon1 = repairTool, secondaryActionToolIcon1 = replaceTool}
local cell = {getAttribute = function(_, name) return attributes[name] end}
local list = element(0.35, 0.4)
list.getElementAtScreenPosition = function() return cell end
dialog.repairList, dialog.overviewList = list, list
for _, page in ipairs({"repair", "overview"}) do
    dialog.activePage = page
    g_lastMousePosX = 0.508
    dialog:updateWorkshopEquipmentTooltip(16)
    equal(popup.visible, false, "card tool uses the hover delay")
    dialog:updateWorkshopEquipmentTooltip(delay)
    equal(popup.visible, true, "card tool shows a popup on " .. page)
    equal(dialog.workshopEquipmentTooltipText.text, "ads_ws_tool_bench", "repair requirement name")
    g_lastMousePosX = 0.608
    dialog:updateWorkshopEquipmentTooltip(16)
    equal(popup.visible, false, "switching cards resets the delay")
    dialog:updateWorkshopEquipmentTooltip(delay)
    equal(dialog.workshopEquipmentTooltipText.text, "ads_ws_tool_scanner", "replacement requirement name")
end
replaceTool.adsToolId = "jack"
dialog:updateWorkshopEquipmentTooltip(16)
equal(popup.visible, false, "recycled icon with a different tool resets the delay")
dialog:updateWorkshopEquipmentTooltip(delay)
equal(dialog.workshopEquipmentTooltipText.text, "ads_ws_tool_jack", "recycled icon has current name")
replaceTool.visible = false
dialog:updateWorkshopEquipmentTooltip(16)
equal(popup.visible, false, "hidden card icon has no tooltip")
replaceTool.visible = true
list.absSize[1] = 0.2
dialog:updateWorkshopEquipmentTooltip(delay)
equal(popup.visible, false, "card icon clipped by list has no tooltip")
list.absSize[1] = 0.4
cell = nil
dialog:updateWorkshopEquipmentTooltip(delay)
equal(popup.visible, false, "cached row outside the active list has no tooltip")

-- Type icon and both labels restore the original dynamic badge providers.
utf8ToUpper = string.upper
local badges = {
    {text = "Location: in the field", tone = "neutral"},
    {text = "Worker: you", tone = "positive"}
}
local collections = 0
ADS_Workshop = {
    BADGE_TONES = {NEUTRAL = "neutral", POSITIVE = "positive", NOTICE = "notice",
        WARNING = "warning", CRITICAL = "critical"},
    getType = function() return nil end,
    collectBadges = function(ctx, vehicle)
        equal(ctx, dialog.workshopContext, "badges use the current workshop context")
        equal(vehicle, dialog.vehicle, "badges use the current vehicle")
        collections = collections + 1
        return badges
    end
}
ADS_Utils = {COLOR_WORKSHOP_POSITIVE = {0.4, 0.6, 0.1, 1}, COLOR_YELLOW = {1, 1, 0, 1},
    COLOR_ORANGE = {1, 0.5, 0, 1}, COLOR_RED = {1, 0, 0, 1}}
dialog.workshopType, dialog.workshopContextType, dialog.workshopContext = "PLAYER", "PLAYER", {}
dialog.updateWorkshopEquipment = function() end
dialog.workshopTypeIcon = element(0.80, 0.016)
dialog.workshopTypeOverline = element(0.83, 0.04)
dialog.workshopTypeText = element(0.88, 0.08)
dialog:setWorkshopTypePlate("PLAYER")
equal(collections, 1, "badge cache refreshes in the header cycle")
for _, target in ipairs({dialog.workshopTypeIcon, dialog.workshopTypeOverline, dialog.workshopTypeText}) do
    dialog:hideWorkshopEquipmentTooltip()
    g_lastMousePosX = target.absPosition[1] + 0.004
    dialog:updateWorkshopEquipmentTooltip(16)
    dialog:updateWorkshopEquipmentTooltip(delay - 1)
    equal(popup.visible, false, "type details wait half a second")
    dialog:updateWorkshopEquipmentTooltip(1)
    equal(popup.visible, true, "type icon and both labels show details")
    equal(dialog.workshopEquipmentTooltipText.text, "- Location: in the field", "first badge bullet")
    equal(dialog.workshopEquipmentTooltipText2.text, "- Worker: you", "second badge bullet")
    equal(dialog.workshopEquipmentTooltipText3.visible, false, "unused third line is hidden")
    equal(dialog.workshopEquipmentTooltipText2.textColor[2], 0.6, "original badge tone is preserved")
    equal(popup.absSize[2], 2 * 0.016 + 8 / 1080, "popup fits both lines and padding")
end
equal(collections, 1, "hovering does not collect badges every frame")
g_lastMousePosX = 0.804
dialog:updateWorkshopEquipmentTooltip(16)
equal(popup.visible, true, "moving between type labels and icon keeps the same popup")
badges = {
    {text = "Warranty active", tone = "positive"},
    {text = "Parts warranty", tone = "neutral"},
    {text = "Queue: two hours", tone = "notice"}
}
dialog:setWorkshopTypePlate("PLAYER")
dialog:updateWorkshopEquipmentTooltip(16)
dialog:updateWorkshopEquipmentTooltip(delay)
equal(dialog.workshopEquipmentTooltipText3.visible, true, "all three former badge rows fit")
equal(dialog.workshopEquipmentTooltipText3.text, "- Queue: two hours", "third badge text")
equal(popup.absSize[2], 3 * 0.016 + 8 / 1080, "popup grows to fit three badge lines")
equal(dialog.workshopEquipmentTooltipText.position[2]
    > dialog.workshopEquipmentTooltipText2.position[2], true, "first badge is above the second")
equal(dialog.workshopEquipmentTooltipText2.position[2]
    > dialog.workshopEquipmentTooltipText3.position[2], true, "second badge is above the third")
badges = {{text = "Worker: you", tone = "warning"}}
dialog:setWorkshopTypePlate("PLAYER")
dialog:updateWorkshopEquipmentTooltip(16)
equal(popup.visible, false, "changed workshop details reset the tooltip")
dialog:updateWorkshopEquipmentTooltip(delay)
equal(dialog.workshopEquipmentTooltipText2.visible, false, "shorter badge list hides the old line")
g_lastMousePosX = 0.108
dialog:updateWorkshopEquipmentTooltip(16)
dialog:updateWorkshopEquipmentTooltip(delay)
equal(dialog.workshopEquipmentTooltipText.text, names[1], "equipment names still use one line")
equal(dialog.workshopEquipmentTooltipText.textColor[1], 1, "equipment restores white text")
equal(popup.absSize[2], 0.016 + 8 / 1080, "equipment restores single-line popup height")
badges = {}
dialog:setWorkshopTypePlate("PLAYER")
g_lastMousePosX = 0.804
dialog:updateWorkshopEquipmentTooltip(delay)
equal(popup.visible, false, "empty badge list has no empty popup")
-- Shared vehicle-header chip: a long scrolling name must never overlap it,
-- and a reused header must recover its full width when coverage expires.
dofile("scripts/ADS_Utils.lua")
g_i18n.getText = function(_, key)
    return key == "ads_ws_vehicle_under_warranty" and "Under warranty" or key
end
ADS_Warranty = {isFactoryWarrantyActive = function(v) return v ~= nil and v.factoryActive == true end}
local function sizedElement(text, x, y, width, height)
    local result = element(0, width / 1920)
    result.text, result.position = text, {x / 1920, y / 1080}
    result.size = {width / 1920, height / 1080}
    function result:setSize(w, h)
        self.size = {w or self.size[1], h or self.size[2]}
        self.absSize = self.size
    end
    return result
end
local name = sizedElement("Fendt 720 Vario", 390, 180, 940, 30)
local chip, chipText = sizedElement("", 0, 0, 100, 16), sizedElement("", 0, 0, 100, 16)
local headerVehicle = {factoryActive = true}
equal(ADS_Utils.applyVehicleWarrantyBadge(headerVehicle, name, chip, chipText), true, "factory header shows chip")
equal(chipText.text, "Under warranty", "header uses the whole-vehicle label")
equal(chip.position[1] > name.position[1] + #name.text * 7 / 1920, true, "chip follows a short name")
equal(math.abs(chip.position[2] + chip.size[2] / 2
    - name.position[2] - name.size[2] / 2) < 1e-8, true, "chip is vertically centered")
name.text = string.rep("Long vehicle name ", 40)
ADS_Utils.applyVehicleWarrantyBadge(headerVehicle, name, chip, chipText)
equal(name.position[1] + name.size[1] < chip.position[1], true, "long name leaves a gap before chip")
equal(chip.position[1] + chip.size[1] <= (390 + 940) / 1920 + 1e-8, true, "chip stays in header")
headerVehicle.factoryActive = false
ADS_Utils.applyVehicleWarrantyBadge(headerVehicle, name, chip, chipText)
equal(chip.visible, false, "expired warranty hides background")
equal(chipText.visible, false, "expired warranty hides text")
equal(name.size[1], 940 / 1920, "expired warranty restores full name width")

-- Expanded cells are recycled between components and inspection states.
-- The orange explanation stays between the finding and source footer.
local function upvalue(fn, wanted)
    for i = 1, 100 do
        local key, value = debug.getupvalue(fn, i)
        if key == wanted then return value end
        if key == nil then break end
    end
    error("Missing upvalue: " .. wanted)
end
local populate = upvalue(ADS_WorkshopDialog.populateCellForItemInSection, "populateServiceDetails")
local orderItems = upvalue(populate, "ORDER_ITEM_BY_ID")
orderItems.warrantyLayoutFixture = {id = "warrantyLayoutFixture"}
local attributes = {}
for _, id in ipairs({"currentConditionTitle", "availableActionsTitle", "conditionDescription",
    "warrantyDenialDescription", "detailFooterValue", "tertiaryActionSurface"}) do
    attributes[id] = sizedElement("", 0, 0, 306, 22)
end
local cell = {getAttribute = function(_, key) return attributes[key] end}
local row = {detailMetrics = {{}, {}, {}}, detailDescription = "Inspection found an active fault.",
    warrantyDenialDescription = "Owner pays for this maintenance-related failure."}
for _, narrow in ipairs({false, true}) do
    row.tertiaryId = narrow and "warrantyLayoutFixture" or nil
    populate(dialog, cell, row, false)
    local finding, reason, footer = attributes.conditionDescription,
        attributes.warrantyDenialDescription, attributes.detailFooterValue
    equal(reason.visible, true, "declined claim has an explanation")
    equal(reason.position[2] + reason.size[2] < finding.position[2], true, "explanation is below finding")
    equal(footer.position[2] + footer.size[2] < reason.position[2], true, "source footer stays below explanation")
    equal(reason.size[1], (narrow and 262 or 306) / 1920, "explanation follows action-card column width")
    populate(dialog, cell, row, true)
    equal(reason.visible, false, "inspection mask hides claim explanation")
    row.warrantyDenialDescription = nil
    populate(dialog, cell, row, false)
    equal(reason.visible, false, "reused normal component hides old explanation")
    equal(finding.size[2], 39 / 1080, "normal component restores description height")
    equal(footer.position[2], 12 / 1080, "normal component restores footer")
    row.warrantyDenialDescription = "Owner pays for this maintenance-related failure."
end
print(string.format("ADS_WorkshopEquipmentTooltipTest: %d checks passed", checks))
