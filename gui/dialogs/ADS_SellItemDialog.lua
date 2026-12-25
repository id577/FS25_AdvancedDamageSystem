ADS_SellItemDialog = {}
ADS_SellItemDialog.INSTANCE = nil

local ADS_SellItemDialog_mt = Class(ADS_SellItemDialog, MessageDialog)
local modDirectory = g_currentModDirectory

-- Pixels of ADS_SellItemDialog.xml. The cost panel is as high as its rows and
-- the vehicle card, the title and the dialog follow it.
local ROW_STEP = 40
local ROW_SPACING = 3
local COST_PANEL_Y = 74
local COST_PANEL_PADDING = 10
local BLOCK_GAP = 10
local VEHICLE_CARD_HEIGHT = 104
local TITLE_GAP = 8
-- Title, its gap to the frame and the button bar.
local TITLE_FRAME_HEIGHT = 135

local function formatSignedMoney(value)
    local amount = tonumber(value) or 0
    local sign = amount > 0 and "+" or amount < 0 and "-" or ""
    return string.format("%s%s", sign, g_i18n:formatMoney(math.abs(amount), 0, true))
end

local function applyMoneyColor(element, value)
    if element == nil then
        return
    end

    local amount = tonumber(value) or 0
    if amount > 0 then
        element:setTextColor(0.455, 0.565, 0.115, 1)
    elseif amount < 0 then
        element:setTextColor(0.88, 0.12, 0, 1)
    else
        element:setTextColor(0.42, 0.42, 0.42, 1)
    end
end

function ADS_SellItemDialog.register()
    local dialog = ADS_SellItemDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_SellItemDialog.xml", "ADS_SellItemDialog", dialog)
    dialog.totalIcon:setImageFilename(modDirectory .. "images/icons/workshop/summary/workshop_total_cost.dds")
    ADS_SellItemDialog.INSTANCE = dialog
end

function ADS_SellItemDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_SellItemDialog_mt)
    dialog.vehicle = nil
    dialog.callback = nil
    dialog.callbackTarget = nil
    dialog.callbackArgs = nil
    dialog.costRows = {}
    return dialog
end

function ADS_SellItemDialog.show(vehicle, storeItem, callback, target, args)
    if ADS_SellItemDialog.INSTANCE == nil then
        ADS_SellItemDialog.register()
    end

    if vehicle == nil then
        return
    end

    local dialog = ADS_SellItemDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog.storeItem = storeItem or g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    dialog.callback = callback
    dialog.callbackTarget = target
    dialog.callbackArgs = args

    dialog:updateScreen()
    g_gui:showDialog("ADS_SellItemDialog")
end

function ADS_SellItemDialog:updateScreen()
    if self.vehicle == nil then
        return
    end

    local storeItem = self.storeItem
    local imageFilename = "dataS/menu/blank.png"
    local name = "unknown"

    if storeItem ~= nil then
        imageFilename = storeItem.imageFilename
        name = storeItem.name
    end

    if self.vehicle.getFullName ~= nil then
        name = self.vehicle:getFullName()
    elseif self.vehicle.getName ~= nil then
        name = self.vehicle:getName()
    end

    if self.vehicle.getImageFilename ~= nil then
        local vehicleImageFilename = self.vehicle:getImageFilename()
        if vehicleImageFilename ~= nil and vehicleImageFilename ~= "" then
            imageFilename = vehicleImageFilename
        end
    end

    if self.dialogTitleElement ~= nil then
        self.dialogTitleElement:setText(g_i18n:getText("button_return"))
    end

    if self.vehicleImageElement ~= nil then
        self.vehicleImageElement:setImageFilename(imageFilename)
    end

    if self.vehicleNameElement ~= nil then
        self.vehicleNameElement:setText(name)
    end


    local returnBreakdown = ADS_Leasing.getReturnBreakdown(self.vehicle)
    self.returnBreakdown = returnBreakdown

    self.costRows = {
    }

    for _, row in ipairs(returnBreakdown.rows or {}) do
        local label = g_i18n:getText(row.label)
        if row.labelArgs ~= nil then
            label = string.format(label, unpack(row.labelArgs))
        end
        table.insert(self.costRows, {
            label = label,
            key = row.key,
            value = row.value
        })
    end

    if self.totalAmountElement ~= nil then
        self.totalAmountElement:setText(formatSignedMoney(returnBreakdown.display.total))
        applyMoneyColor(self.totalAmountElement, returnBreakdown.display.total)
    end

    self:layout()
    if self.costList ~= nil then
        self.costList:setDataSource(self)
        self.costList:setDelegate(self)
        self.costList:reloadData()
    end
end

function ADS_SellItemDialog:layout()
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")[2]
    local function setHeight(element, height)
        element:setSize(element.size[1], height * pixel)
    end
    local function setY(element, y)
        element:setPosition(element.position[1], y * pixel)
    end
    local listHeight = math.max(#self.costRows, 1) * ROW_STEP - ROW_SPACING
    local panelHeight = listHeight + 2 * COST_PANEL_PADDING
    setHeight(self.costList, listHeight)
    setHeight(self.costPanel, panelHeight)
    setHeight(self.costPanelSurface, panelHeight - 4)
    local cardY = COST_PANEL_Y + panelHeight + BLOCK_GAP
    setY(self.vehicleCard, cardY)
    local titleY = cardY + VEHICLE_CARD_HEIGHT + TITLE_GAP
    setY(self.dialogTitleElement, titleY)
    setHeight(self.dialogElement, titleY + TITLE_FRAME_HEIGHT)
end

function ADS_SellItemDialog:getNumberOfItemsInSection(list, section)
    if list == self.costList then
        return #self.costRows
    end

    return 0
end

function ADS_SellItemDialog:populateCellForItemInSection(list, section, index, cell)
    if list ~= self.costList then
        return
    end

    local row = self.costRows[index]
    if row == nil then
        return
    end

    local labelElement = cell:getAttribute("costLabel")
    local valueElement = cell:getAttribute("costValue")

    if labelElement ~= nil then
        labelElement:setText(row.label or "")
    end

    if valueElement ~= nil then
        valueElement:setText(formatSignedMoney(row.value))
        applyMoneyColor(valueElement, row.value)
    end
end

function ADS_SellItemDialog:sendCallback(value)
    if self.callback ~= nil then
        if self.callbackArgs ~= nil then
            self.callback(self.callbackTarget, value, unpack(self.callbackArgs))
        else
            self.callback(self.callbackTarget, value)
        end
    end
end

function ADS_SellItemDialog:onClickYes()
    self:sendCallback(true)
    self:close()
end

function ADS_SellItemDialog:onClickNo()
    self:sendCallback(false)
    self:close()
end

function ADS_SellItemDialog:onOpen()
    ADS_SellItemDialog:superClass().onOpen(self)
end

function ADS_SellItemDialog:onClose()
    self.vehicle = nil
    self.storeItem = nil
    self.returnBreakdown = nil
    self.callback = nil
    self.callbackTarget = nil
    self.callbackArgs = nil
    ADS_SellItemDialog:superClass().onClose(self)
end
