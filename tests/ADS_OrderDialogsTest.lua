-- Layout of the work confirmation, inspection setup and return dialogs, using their real XML.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local contents = file:read("*a")
    file:close()
    return contents
end
local function pair(value)
    local x, y = value:match("^(%-?[%d.]+)px (%-?[%d.]+)px$")
    return {tonumber(x), tonumber(y)}
end
GuiUtils = {getNormalizedScreenValues = pair}
g_currentModDirectory = ""
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end, onOpen = function() end, onClose = function() end}
function Class(class, base)
    class.superClass = function() return base end
    return {__index = class}
end
g_i18n = {getText = function(_, key) return key end, hasText = function() return true end,
    formatMoney = function(_, value) return tostring(value) end}
math.clamp = math.clamp or function(value, low, high) return math.max(low, math.min(high, value)) end
ADS_Utils = {COLOR_ORANGE = {1, 0.5, 0, 1}}
ADS_Workshop = {getContext = function() return {} end}
ADS_PlayerWorkshop = {isSelfService = function() return true end}

local function load(path, dialog)
    local xml = read(path)
    local profiles = {}
    for name, body in xml:gmatch('<Profile name="([^"]+)"([^\n]*)') do
        local base = profiles[body:match('extends="([^"]+)"')] or {}
        profiles[name] = {position = body:match('<position value="([^"]+)"') or base.position,
            size = body:match('<size value="([^"]+)"') or base.size}
    end
    for tag in xml:gmatch('<%u%w+ profile=[^>]+>') do
        local id = tag:match(' id="([^"]+)"')
        if id ~= nil then
            assert(dialog[id] == nil, id)
            local profile = profiles[tag:match('profile="([^"]+)"')] or {}
            dialog[id] = {
                position = pair(tag:match(' position="([^"]+)"') or profile.position or "0px 0px"),
                size = pair(tag:match(' size="([^"]+)"') or profile.size or "0px 0px"),
                visible = not tag:find('visible="false"'),
                setPosition = function(self, x, y) self.position = {x, y} end,
                setSize = function(self, x, y) self.size = {x, y} end,
                setVisible = function(self, visible) self.visible = visible end,
                setText = function(self, text) self.text = text end,
                setTexts = function() end, setState = function() end, setSelected = function() end,
                setTextColor = function() end, setDisabled = function() end, setIsChecked = function() end,
                setDataSource = function() end, setDelegate = function() end, reloadData = function() end,
                setImageFilename = function(self, file) assert(#read(file) > 0) self.file = file end
            }
        end
    end
end
g_gui = {loadGui = function(_, path, _, dialog) load(path, dialog) end, showDialog = function() end}

-- Blocks from the bottom to the top must not overlap and must fit the dialog.
local function checkStack(blocks, dialog, frame)
    local top = 0
    for i, block in ipairs(blocks) do
        assert(block.position[2] >= top, "block " .. i .. " overlaps the one below")
        top = block.position[2] + block.size[2]
    end
    assert(top <= dialog.dialogElement.size[2] - frame, "content must fit the dialog")
end

dofile("gui/dialogs/workshop/ADS_WorkOrderConfirmationDialog.lua")
local M = ADS_WorkOrderConfirmationDialog
local function rows(count)
    local result = {}
    for i = 1, count do result[i] = {name = "work " .. i, refund = "0"} end
    return result
end
for _, count in ipairs({1, 5, 9}) do
    M.show({procedures = rows(count), workshopType = "mobile", summary = {wait = "1 h"},
        options = {{id = "a"}, {id = "b"}}})
    local d = M.INSTANCE
    checkStack({d.orderOptionRow2, d.orderOptionRow1, d.resetServiceIntervalRow, d.startSelfServiceHintSurface,
        d.startSummarySurface, d.startPanel, d.startQuestionText, d.startTitleElement}, d, 94)
    assert(d.startSliderBox.visible == (count > 5))
    assert(d.startProcedureList.size[1] == (count > 5 and 508 or 524))
    local panelTop = d.startPanel.position[2] + d.startPanel.size[2]
    checkStack({d.startPanel}, d, 94)
    assert(d.startSectionTitle.position[2] + d.startSectionTitle.size[2] == panelTop)
    assert(d.startProcedureList.position[2] + d.startProcedureList.size[2] == d.startSectionTitle.position[2])

    M.show({mode = "cancel", procedures = rows(count), completedProcedures = rows(count - 1)})
    assert(d.completedPanel.visible == (count > 1) and d.cancelCompletedTitle.visible == (count > 1))
    checkStack(count > 1 and {d.cancelFinanceSurface, d.pendingPanel, d.completedPanel, d.cancelQuestionText, d.cancelTitleElement}
        or {d.cancelFinanceSurface, d.pendingPanel, d.cancelQuestionText, d.cancelTitleElement}, d, 94)
    if DUMP ~= nil then DUMP(count, d) end
end

-- Inspection setup: the area below the cards follows the available options.
do
    local selfService, forSale = false, false
    ADS_PlayerWorkshop.isSelfService = function() return selfService end
    ADS_UsedVehicles = {isVehicleForSale = function() return forSale end}
    ADS_Workshop.getQuoteEpoch = function() return 0 end
    ADS_Workshop.getContextSignature = function() return "" end
    AdvancedDamageSystem = {INSPECTION_TYPES = {}, WORKSHOP = {DEALER = "dealer"}}
    ADS_Maintenance = {INSPECTION_LEVELS = {}, PROCEDURE_TYPES = {},
        quoteProcedure = function() return {allowed = true, price = 1} end,
        supportsServicePackages = function(vehicle) return vehicle.motorized end}
    dofile("gui/dialogs/workshop/ADS_InspectionSetupDialog.lua")
    -- Screen units as in the game, so a pixel value used as a position fails.
    local px = 1 / 1024
    local loadGui = g_gui.loadGui
    g_gui.loadGui = function(gui, path, name, dialog)
        loadGui(gui, path, name, dialog)
        for _, element in pairs(dialog) do
            if type(element) == "table" and element.position ~= nil then
                for i = 1, 2 do
                    element.position[i], element.size[i] = element.position[i] * px, element.size[i] * px
                end
            end
        end
    end

    local function open(motorized)
        ADS_InspectionSetupDialog.show({motorized = motorized})
        local d = ADS_InspectionSetupDialog.INSTANCE
        local bottom = d.selfServiceHint.visible and d.selfServiceHint or d.followupSection
        checkStack({bottom, d.typeSection, d.subtitleText, d.titleText}, d, 94 * px)
        assert(d.typeSection.position[2] - bottom.position[2] - bottom.size[2] == 10 * px)
        assert(d.dialogElement.size[2] - d.titleText.position[2] == (595 - 456) * px)
        assert(d.followupSection.size[2] - d.followupSurface.size[2] == 4 * px)
        return d
    end
    local function checkRepairRow(d)
        assert(d.followupSection.visible and d.repairOption.visible)
        assert(d.repairOption.position[2] >= 0)
        assert(d.repairOption.position[2] + d.repairOption.size[2] <= d.followupTitle.position[2])
        assert(d.followupTitle.position[2] + d.followupTitle.size[2] <= d.followupSection.size[2])
    end

    local full = open(true)
    checkRepairRow(full)
    assert(full.maintenanceOption.visible and full.dialogElement.size[2] == 595 * px)
    local implement = open(false)
    checkRepairRow(implement)
    assert(not implement.maintenanceOption.visible and not implement.maintenanceOptionLabel.visible)
    assert(implement.followupSection.size[2] == (125 - 36) * px
        and implement.dialogElement.size[2] == (595 - 36) * px)
    selfService = true
    assert(not open(false).followupSection.visible)
    selfService = false
    full = open(true)
    checkRepairRow(full)
    assert(full.dialogElement.size[2] == 595 * px and full.followupSection.size[2] == 125 * px)
    g_gui.loadGui = loadGui
end

dofile("gui/dialogs/ADS_SellItemDialog.lua")
for _, count in ipairs({3, 8}) do
    ADS_Leasing = {getReturnBreakdown = function()
        local result = {rows = {}, display = {total = -500}}
        for i = 1, count do result.rows[i] = {label = "row" .. i, value = -i} end
        return result
    end}
    local name = "Machine"
    ADS_SellItemDialog.show({getFullName = function() return name end},
        {imageFilename = "gui/dialogs/ADS_SellItemDialog.xml", name = "x"})
    local d = ADS_SellItemDialog.INSTANCE
    checkStack({d.costPanel, d.vehicleCard, d.dialogTitleElement}, d, 94)
    assert(d.costPanel.size[2] == count * 40 - 3 + 20 and d.costList.size[2] == count * 40 - 3)
    assert(d.vehicleNameElement.text == "Machine" and d.totalAmountElement.text == "-500")
end
