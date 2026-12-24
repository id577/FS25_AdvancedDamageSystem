ADS_PartsDialog = {}
ADS_PartsDialog.INSTANCE = nil

local ADS_PartsDialog_mt = Class(ADS_PartsDialog, MessageDialog)
local modDirectory = g_currentModDirectory

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

-- Parts menu of one vehicle, or of a model in the vehicle shop (the shop's
-- preview vehicle lists the parts). Prices are those of the model in its
-- base configuration (ADS_PartsShop model target). The catalog,
-- the prices and the order total come from ADS_PartsShop only; this dialog
-- keeps the order (one quality and a count per part) and sends it with the
-- total it shows. The server charges the farm and delivers loose or packed parts
-- to the chosen destination.
--
-- The catalog row picks a quality with a switch (colored quality chip, as in
-- the workshop cart) and puts the part in the order with Add; an ordered row
-- turns towards the selection green and shows the quantity switch and the
-- remove button instead. The order table below lists the chosen parts.
-- The wrench's repair cart keeps an unsubmitted order per vehicle on this client.
local repairCarts = setmetatable({}, {__mode = "k"})
-- Parts this client bought for a vehicle and has not seen fitted yet:
-- {[vehicle] = {[partId] = last service log id at the purchase}}. With the
-- cart it marks the ordered components on the wrench's zone markers
-- (getPartOrderState); like the cart it is kept for the session only.
local boughtParts = setmetatable({}, {__mode = "k"})

local WORKSHOP_ICON_DIRECTORY = "images/icons/workshop/"
local HEADER_ICON = "badge_spare_parts.dds"
local REMOVE_ICON = "workshop_cart.dds"
local EMPTY_ORDER_ICON = "workshop_cart_empty.dds"
local SUMMARY_ICONS = {
    unitsIcon = WORKSHOP_ICON_DIRECTORY .. "workshop_part_replacement.dds",
    packagingFeeIcon = "images/icons/service/radial/parts.dds",
    deliveryFeeIcon = WORKSHOP_ICON_DIRECTORY .. "workshop_call_out.dds",
    totalIcon = WORKSHOP_ICON_DIRECTORY .. "workshop_total_cost.dds"
}
local COMPONENT_ICON_DIRECTORY = "images/icons/service/components/"
local CONSUMABLE_ICON_DIRECTORY = "images/icons/service/consumables/"
local TEXT_COLOR = {0.8513, 0.8513, 0.8513, 1.0}
local NEGATIVE_COLOR = {0.88, 0.12, 0, 1}

-- Row colors of the workshop window: the base row and the shift of an
-- ordered row towards the selection green (ADS_WorkshopDialog).
local ROW_COLOR = {0.025, 0.025, 0.025, 0.98}
local SELECTION_ROW_ACCENT = {0.455, 0.565, 0.115}
local SELECTION_ROW_MIX = 0.30

-- The window grows upwards from the button bar: the summary plate (a row
-- more with a delivery fee), then with a part in the order the options and
-- the order block (as high as its lines, up to ORDER_VISIBLE_ROWS), then the
-- catalog of CATALOG_HEIGHT (five rows) and the header above it.
local SUMMARY_Y = 22
local SUMMARY_ROW_STEP = 31
local SUMMARY_ROW_BOTTOM = 4
local SUMMARY_PADDING = 8
local SECTION_GAP = 10
local SECTION_X = 15
local SECTION_WIDTH = 850
local OPTIONS_HEIGHT = 144
local CATALOG_HEIGHT = 272
local HEADER_ICON_ABOVE = 13
local HEADER_ICON_SIZE = 54
local TITLE_ABOVE_ICON = 25
local NAME_ABOVE_ICON = 1
-- Dialog height above the header icon top: the frame and the button bar.
local DIALOG_FRAME_HEIGHT = 110
local ROW_HEIGHT = 40
local ROW_SPACING = 4
local CATALOG_VISIBLE_ROWS = 5
local ORDER_VISIBLE_ROWS = 5
-- Space of a section around its list: 10 below, title and divider above.
local LIST_X = 12
local LIST_WIDTH = 812
local SLIDER_X = 832
local SLIDER_INSET_Y = 4
local LIST_BOTTOM = 10
local LIST_HEADER = 46

-- Chip slot inside the quality switch, between its arrows.
local QUALITY_BADGE_SLOT = {X = 30, WIDTH = 110}

-- Size and quality chips after the part name (TIER_BADGE_LAYOUTS fields).
local NAME_BADGE_LAYOUT = {
    NAME_X = 52,
    MAX_RIGHT = 330,
    HEIGHT = 12,
    PADDING = 4,
    GAP = 6,
    MIN_WIDTH = 18
}

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getInstance()
    -- rawget: the class inherits from MessageDialog, so a plain lookup of an
    -- unset INSTANCE would return a game dialog.
    return rawget(ADS_PartsDialog, "INSTANCE")
end

local function getText(key, fallback)
    local text = g_i18n:getText(key)
    if text == nil or text == "" or text == key then
        return fallback or key
    end
    return text
end

local function formatMoney(value)
    return g_i18n:formatMoney(tonumber(value) or 0, 0, true, true)
end

local function getVehicleName(vehicle)
    if vehicle ~= nil and vehicle.getFullName ~= nil then
        return vehicle:getFullName()
    end
    return "-"
end

local function getBuyerFarmId()
    return g_currentMission ~= nil and g_currentMission:getFarmId() or nil
end

local function getFarmBalance()
    local farmId = getBuyerFarmId()
    local farm = farmId ~= nil and g_farmManager:getFarmById(farmId) or nil
    if farm == nil then
        return nil
    elseif farm.getBalance ~= nil then
        return tonumber(farm:getBalance()) or 0
    end
    return tonumber(farm.money) or 0
end

-- A boxed consumable names its own quality (Lizard, Original, Premium); a
-- component its part tier.
local function getTierText(entry, tier)
    if entry.isConsumable then
        local quality = ADS_PartsShop.getConsumableQuality(tier)
        return getText("ads_ws_quality_" .. string.lower(quality or ""), quality)
    end
    return getText("ads_spec_part_types_" .. string.lower(tier), tier)
end

local function getDeliveryText(option, vehicle)
    local kinds = ADS_PartsShop.DELIVERY
    if option.kind == kinds.VEHICLE then
        return string.format(getText("ads_parts_delivery_vehicle", "To the vehicle: %s"), getVehicleName(vehicle))
    elseif option.kind == kinds.WORKSHOP then
        return string.format(getText("ads_parts_delivery_workshop", "Workshop: %s"), tostring(option.name))
    end
    return getText("ads_parts_delivery_store", "Pickup at the shop")
end

local function getConfirmText(delivery, units, total)
    local kinds = ADS_PartsShop.DELIVERY
    local priceText = formatMoney(total)
    if delivery ~= nil and delivery.kind == kinds.VEHICLE then
        return string.format(getText("ads_parts_confirm_vehicle",
            "Buy %d parts for %s? They will be delivered to the vehicle."), units, priceText)
    elseif delivery ~= nil and delivery.kind == kinds.WORKSHOP then
        return string.format(getText("ads_parts_confirm_workshop",
            "Buy %d parts for %s? They will be delivered to the workshop \"%s\"."), units, priceText, tostring(delivery.name))
    elseif delivery ~= nil and delivery.packaged then
        return string.format(getText("ads_parts_confirm_packaged",
            "Buy %d parts for %s? They will be packed in a tri-wall pallet at the shop."), units, priceText)
    end
    return string.format(getText("ads_parts_confirm",
        "Buy %d parts for %s? They will be delivered to the shop."), units, priceText)
end

local function getTierBadge(entry, tier)
    if entry.isConsumable then
        return ADS_Utils.getTierBadge("consumable", ADS_PartsShop.getConsumableQuality(tier))
    end
    return ADS_Utils.getTierBadge("component", AdvancedDamageSystem.PART_TYPES[tier])
end

local function setIcon(cell, entry)
    local icon = cell:getAttribute("partIcon")
    if icon ~= nil then
        icon:setImageFilename(modDirectory
            .. (entry.isConsumable and CONSUMABLE_ICON_DIRECTORY or COMPONENT_ICON_DIRECTORY)
            .. entry.componentId .. ".dds")
    end
end

-- Name with the size chip of a fixed-size part (the grade the vehicle takes)
-- and, for an ordered part, the chosen quality.
local function setName(cell, entry, tier)
    local name = cell:getAttribute("partName")
    name:setText(getText(entry.nameKey, entry.componentId))
    name:setTextColor(unpack(TEXT_COLOR))
    local sizeColor = entry.grade ~= nil and ADS_Utils.CONSUMABLE_SIZE_BADGES[entry.grade] or nil
    ADS_Utils.applyNameBadges(name, {
        {
            element = cell:getAttribute("sizeBadge"),
            textElement = cell:getAttribute("sizeBadgeText"),
            badge = sizeColor ~= nil and {text = entry.grade, color = sizeColor.color} or nil
        },
        {
            element = cell:getAttribute("tierBadge"),
            textElement = cell:getAttribute("tierBadgeText"),
            badge = tier ~= nil and getTierBadge(entry, tier) or nil
        }
    }, NAME_BADGE_LAYOUT)
end

local function setBoundsPx(element, x, y, width, height)
    if element == nil then
        return
    end
    local position = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", x, y))
    element:setPosition(position[1], position[2])
    if width ~= nil then
        local size = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", width, height))
        element:setSize(size[1], size[2])
    end
end

local function setSliderBoxBoundsPx(sliderBox, slider, x, y, height)
    if sliderBox == nil then
        return
    end
    local position = GuiUtils.getNormalizedScreenValues(string.format("%dpx %dpx", x, y))
    sliderBox:setPosition(position[1], position[2])
    if sliderBox.size ~= nil then
        local size = GuiUtils.getNormalizedScreenValues(string.format("0px %dpx", height))
        sliderBox:setSize(sliderBox.size[1], size[2])
    end
    if sliderBox.updateAbsolutePosition ~= nil then
        sliderBox:updateAbsolutePosition()
    elseif slider ~= nil and slider.updateAbsolutePosition ~= nil then
        slider:updateAbsolutePosition()
    end
end

-- One section block: border, surface, title and divider follow its height,
-- the list and its scrollbar fill it below the divider.
local function layoutSection(section, surface, title, divider, list, sliderBox, slider, showSlider, y, height)
    local listHeight = height - LIST_BOTTOM - LIST_HEADER
    local sliderHeight = math.max(listHeight - SLIDER_INSET_Y * 2, 0)
    setBoundsPx(section, SECTION_X, y, SECTION_WIDTH, height)
    setBoundsPx(surface, 2, 2, SECTION_WIDTH - 4, height - 4)
    setBoundsPx(title, 20, height - 34)
    setBoundsPx(divider, 20, height - 38)
    setBoundsPx(list, LIST_X, LIST_BOTTOM, LIST_WIDTH, listHeight)
    setSliderBoxBoundsPx(sliderBox, slider, SLIDER_X, LIST_BOTTOM + SLIDER_INSET_Y, sliderHeight)
    if sliderBox ~= nil then
        sliderBox:setVisible(showSlider == true)
    end
end

local function getSelectionRowColor()
    local color = {ROW_COLOR[1], ROW_COLOR[2], ROW_COLOR[3], ROW_COLOR[4]}
    for index = 1, 3 do
        color[index] = color[index] + (SELECTION_ROW_ACCENT[index] - color[index]) * SELECTION_ROW_MIX
    end
    return color
end

local SELECTED_ROW_COLOR = getSelectionRowColor()

-- List cells are reused, so every populate sets the row color.
local function setRowColor(cell, isSelected)
    local surface = cell:getAttribute("rowSurface")
    if surface ~= nil then
        local color = isSelected and SELECTED_ROW_COLOR or ROW_COLOR
        surface.color = {color[1], color[2], color[3], color[4]}
    end
end

--- Qualities sold for a catalog entry, in ADS_PartsShop.TIERS order.
local function getEntryTiers(entry)
    local tiers = {}
    for _, tier in ipairs(ADS_PartsShop.TIERS) do
        if entry.prices[tier] ~= nil then
            tiers[#tiers + 1] = tier
        end
    end
    return tiers
end

local function findEntry(catalog, partId)
    for _, entry in ipairs(catalog) do
        if entry.componentId == partId then
            return entry
        end
    end
    return nil
end

local function getOrderUnits(order, exceptPartId)
    local units = 0
    for partId, line in pairs(order) do
        if partId ~= exceptPartId then
            units = units + line.count
        end
    end
    return units
end

local function setRemoveButton(cell, partId)
    local button = cell:getAttribute("removeButton")
    button.adsPartId = partId
    button:setVisible(partId ~= nil)
    local icon = cell:getAttribute("removeIcon")
    if icon ~= nil then
        icon:setImageFilename(modDirectory .. WORKSHOP_ICON_DIRECTORY .. REMOVE_ICON)
    end
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function ADS_PartsDialog.register()
    local dialog = ADS_PartsDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_PartsDialog.xml", "ADS_PartsDialog", dialog)
    if dialog.headerIcon ~= nil then
        dialog.headerIcon:setImageFilename(modDirectory .. WORKSHOP_ICON_DIRECTORY .. HEADER_ICON)
    end
    if dialog.emptyOrderIcon ~= nil then
        dialog.emptyOrderIcon:setImageFilename(modDirectory .. WORKSHOP_ICON_DIRECTORY .. EMPTY_ORDER_ICON)
    end
    for id, filename in pairs(SUMMARY_ICONS) do
        if dialog[id] ~= nil then
            dialog[id]:setImageFilename(modDirectory .. filename)
        end
    end
    rawset(ADS_PartsDialog, "INSTANCE", dialog)
end

function ADS_PartsDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_PartsDialog_mt)
    dialog.vehicle = nil
    dialog.shopTarget = nil
    dialog.catalog = {}
    dialog.order = {}
    dialog.orderLines = {}
    dialog.selectedTier = {}
    dialog.requestPending = false
    return dialog
end

local function open(vehicle, shopTarget, name, requestedParts, repairCart)
    if vehicle == nil or vehicle.isDeleted or ADS_PartsShop == nil or not ADS_PartsShop.supportsVehicle(vehicle) then
        return false
    end
    if getInstance() == nil then
        ADS_PartsDialog.register()
    end
    local dialog = getInstance()
    if dialog.pendingDelivery ~= nil then return false end
    dialog.vehicle = vehicle
    dialog.shopTarget = shopTarget
    dialog.repairCart = repairCart
    dialog.catalog = ADS_PartsShop.getCatalog(vehicle, shopTarget)
    dialog.order = {}
    dialog.selectedTier = {}
    dialog.requestPending = false
    if repairCart ~= nil then
        requestedParts = {}
        for _, entry in ipairs(dialog.catalog) do
            local line = repairCart.order[entry.componentId]
            if line ~= nil then
                requestedParts[#requestedParts + 1] = {componentId = entry.componentId, tier = line.tier, count = line.count}
            end
        end
    end
    dialog:prefillOrder(requestedParts)
    dialog.vehicleNameText:setText(name)
    -- Delivery: pickup at the shop by default, the vehicle, own workshops.
    dialog.deliveryOptions = ADS_PartsShop.getDeliveryOptions(shopTarget == nil and vehicle or nil, getBuyerFarmId())
    dialog.packaged = false
    if dialog.packagingOption ~= nil then
        dialog.packagingOption:setTexts({getText("ads_ws_option_no"), getText("ads_ws_option_yes")})
        dialog.packagingOption:setState(1)
    end
    dialog.deliveryIndex = 1
    if dialog.deliveryOption ~= nil then
        local texts = {}
        for index, option in ipairs(dialog.deliveryOptions) do
            texts[index] = getDeliveryText(option, vehicle)
        end
        dialog.deliveryOption:setTexts(texts)
        dialog.deliveryOption:setState(1)
    end
    dialog.catalogList:setDataSource(dialog)
    dialog.catalogList:setDelegate(dialog)
    dialog.orderList:setDataSource(dialog)
    dialog.orderList:setDelegate(dialog)
    dialog:refresh()
    g_gui:showDialog("ADS_PartsDialog")
    return true
end

--- The vehicle's parts menu also opens a draft built with the impact wrench.
--- Explicit requests from a workshop still open that workshop's order.
function ADS_PartsDialog.show(vehicle, requestedParts)
    local cart = repairCarts[vehicle]
    if requestedParts == nil and cart ~= nil and next(cart.order) ~= nil then
        ADS_PartsDialog.showRepairCart(vehicle)
        return
    end
    open(vehicle, nil, getVehicleName(vehicle), requestedParts)
end

--- Parts menu of a model in the vehicle shop: previewVehicle (the shop's
--- loaded preview) lists the parts, shopTarget (ADS_PartsShop
--- .createModelTarget) prices them and names the model.
function ADS_PartsDialog.showForShop(previewVehicle, shopTarget)
    if shopTarget ~= nil then
        open(previewVehicle, shopTarget, ADS_PartsShop.getShopTargetName(shopTarget))
    end
end

--- Qualities offered by the existing shop for a component in the repair wheel.
function ADS_PartsDialog.getRepairPurchaseOptions(vehicle, partId)
    local options = {}
    local entry = findEntry(ADS_PartsShop.getCatalog(vehicle), partId)
    if entry ~= nil then
        for _, tier in ipairs(getEntryTiers(entry)) do
            options[#options + 1] = {tier = tier, text = getTierText(entry, tier), price = entry.prices[tier]}
        end
    end
    return options
end

--- Returns success, an error message on failure, and whether the tier changed.
function ADS_PartsDialog.addToRepairCart(vehicle, partId, tier)
    local entry = findEntry(ADS_PartsShop.getCatalog(vehicle), partId)
    if entry == nil or entry.prices[tier] == nil then
        return false, getText("ads_parts_error_invalidOrder")
    end
    local cart = repairCarts[vehicle]
    local dialog = getInstance()
    if dialog ~= nil and cart ~= nil and dialog.pendingRepairCart == cart then
        return false, getText("ads_service_point_unavailable")
    end
    if cart == nil then
        cart = {order = {}}
        repairCarts[vehicle] = cart
    end
    local line = cart.order[partId]
    -- The parts dialog holds a single quality per part. Changing quality
    -- updates the line; picking the same quality adds another unit.
    if line ~= nil and line.tier ~= tier then
        line.tier = tier
        return true, nil, true
    end
    local limit = ADS_PartsShop.getMaxOrderUnits()
    if getOrderUnits(cart.order) >= limit then
        return false, string.format(getText("ads_parts_error_orderTooLarge"), limit)
    end
    cart.order[partId] = {tier = tier, count = line ~= nil and line.count + 1 or 1}
    return true, nil, false
end

local function getServiceLog(vehicle)
    local spec = ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(vehicle) or nil
    return spec ~= nil and spec.maintenanceLog or {}
end

local function rememberPurchase(order)
    local log = getServiceLog(order.vehicle)
    local lastEntry = log[#log]
    local lastId = lastEntry ~= nil and tonumber(lastEntry.id) or 0
    local parts = boughtParts[order.vehicle] or {}
    boughtParts[order.vehicle] = parts
    for _, item in ipairs(order.items) do
        parts[item.componentId] = lastId
    end
end

-- The service log reaches every client, so a part fitted by hand, by a
-- workshop or by another player ends the mark alike.
local function isFittedSince(vehicle, partId, lastId)
    local log = getServiceLog(vehicle)
    local types = ADS_Maintenance ~= nil and ADS_Maintenance.PROCEDURE_TYPES or {}
    for index = #log, 1, -1 do
        local entry = log[index]
        if (tonumber(entry.id) or 0) <= lastId then
            return false
        end
        if entry.targetId == partId and entry.attachmentId == nil and entry.procedureType ~= nil
            and (entry.procedureType == types.REPLACE_COMPONENT or entry.procedureType == types.INSTALL_COMPONENT) then
            return true
        end
    end
    return false
end

--- Order state of a vehicle's part on this client: "cart" (chosen, not paid
--- yet), "bought" (paid, not fitted yet) or nil.
function ADS_PartsDialog.getPartOrderState(vehicle, partId)
    local cart = repairCarts[vehicle]
    if cart ~= nil and cart.order[partId] ~= nil then
        return "cart"
    end
    local parts = boughtParts[vehicle]
    if parts == nil or parts[partId] == nil then
        return nil
    end
    if isFittedSince(vehicle, partId, parts[partId]) then
        parts[partId] = nil
        return nil
    end
    return "bought"
end

function ADS_PartsDialog.showRepairCart(vehicle)
    if vehicle == nil then return false end
    local cart = repairCarts[vehicle]
    if cart == nil then
        cart = {order = {}}
        repairCarts[vehicle] = cart
    end
    return open(vehicle, nil, getVehicleName(vehicle), nil, cart)
end

-- ==========================================================
--                          ORDER
-- ==========================================================

--- The order as ADS_PartsShop items, in catalog order.
function ADS_PartsDialog:getOrderItems()
    local items = {}
    for _, entry in ipairs(self.catalog) do
        local line = self.order[entry.componentId]
        if line ~= nil then
            items[#items + 1] = {componentId = entry.componentId, tier = line.tier, count = line.count,
                grade = entry.grade}
        end
    end
    return items
end

function ADS_PartsDialog:getOrderUnits(exceptPartId)
    return getOrderUnits(self.order, exceptPartId)
end

--- Largest count a part may take without passing the order limit.
function ADS_PartsDialog:getMaxCount(partId)
    return math.max(ADS_PartsShop.getMaxOrderUnits() - self:getOrderUnits(partId), 1)
end

--- Optional wishlist from self-service. It only selects purchase lines;
--- normal catalog validation, order limits and buy confirmation still apply.
function ADS_PartsDialog:prefillOrder(items)
    for _, item in ipairs(items or {}) do
        local entry = findEntry(self.catalog, item.componentId)
        local tier = item.tier
        local existing = self.order[item.componentId]
        if entry ~= nil and entry.prices[tier] ~= nil
            and (existing == nil or existing.tier == tier) then
            local count = math.max(math.floor(tonumber(item.count) or 0), 0)
            local room = ADS_PartsShop.getMaxOrderUnits() - self:getOrderUnits()
            count = math.min(count, math.max(room, 0))
            if count > 0 then
                self.order[item.componentId] = {tier = tier, count = count + (existing ~= nil and existing.count or 0)}
                self.selectedTier[item.componentId] = tier
            end
        end
    end
end

-- ==========================================================
--                          CONTENT
-- ==========================================================

function ADS_PartsDialog:refresh()
    self.orderLines = {}
    for _, entry in ipairs(self.catalog) do
        if self.order[entry.componentId] ~= nil then
            self.orderLines[#self.orderLines + 1] = entry
        end
    end
    self:layoutSections()
    self.catalogList:reloadData()
    self.orderList:reloadData()
    self:updateSummary()
end

--- Stacks the blocks: options and order only with a part in the order, the
--- order block sized to its lines, the catalog over the rest.
function ADS_PartsDialog:layoutSections()
    local lines = #(self.orderLines or {})
    local hasOrder = lines > 0

    -- Summary rows from the bottom: total, packaging, delivery, parts count.
    local rows = {self.totalRow}
    local showPackaging = hasOrder and self.packaged == true
    if self.packagingFeeRow ~= nil then
        self.packagingFeeRow:setVisible(showPackaging)
        if showPackaging then
            rows[#rows + 1] = self.packagingFeeRow
        end
    end
    local hasFee = hasOrder and self:getDelivery().kind ~= ADS_PartsShop.DELIVERY.STORE
    if self.deliveryFeeRow ~= nil then
        self.deliveryFeeRow:setVisible(hasFee)
        if hasFee then
            rows[#rows + 1] = self.deliveryFeeRow
        end
    end
    rows[#rows + 1] = self.unitsRow
    for index, row in ipairs(rows) do
        setBoundsPx(row, 0, SUMMARY_ROW_BOTTOM + (index - 1) * SUMMARY_ROW_STEP)
    end
    local summaryHeight = #rows * SUMMARY_ROW_STEP + SUMMARY_PADDING
    setBoundsPx(self.summarySurface, SECTION_X, SUMMARY_Y, SECTION_WIDTH, summaryHeight)
    local y = SUMMARY_Y + summaryHeight + SECTION_GAP

    if self.optionsSection ~= nil then
        self.optionsSection:setVisible(hasOrder)
        if hasOrder then
            setBoundsPx(self.optionsSection, SECTION_X, y)
            y = y + OPTIONS_HEIGHT + SECTION_GAP
        end
    end
    if self.orderSection ~= nil then
        self.orderSection:setVisible(hasOrder)
        if hasOrder then
            local visibleRows = math.min(lines, ORDER_VISIBLE_ROWS)
            local height = visibleRows * ROW_HEIGHT + (visibleRows - 1) * ROW_SPACING
                + LIST_BOTTOM + LIST_HEADER
            layoutSection(self.orderSection, self.orderSurface, self.orderTitle, self.orderDivider,
                self.orderList, self.orderSliderBox, self.orderSlider, lines > ORDER_VISIBLE_ROWS, y, height)
            y = y + height + SECTION_GAP
        end
    end
    setBoundsPx(self.catalogSection, SECTION_X, y)
    if self.catalogSliderBox ~= nil then
        self.catalogSliderBox:setVisible(#(self.catalog or {}) > CATALOG_VISIBLE_ROWS)
    end
    local iconY = y + CATALOG_HEIGHT + HEADER_ICON_ABOVE
    setBoundsPx(self.headerIcon, SECTION_X, iconY)
    setBoundsPx(self.titleText, 81, iconY + TITLE_ABOVE_ICON)
    setBoundsPx(self.vehicleNameText, 81, iconY + NAME_ABOVE_ICON)
    if self.dialogElement ~= nil and self.dialogElement.size ~= nil then
        local size = GuiUtils.getNormalizedScreenValues(string.format("0px %dpx",
            iconY + HEADER_ICON_SIZE + DIALOG_FRAME_HEIGHT))
        self.dialogElement:setSize(self.dialogElement.size[1], size[2])
    end
    self.layoutHeight = iconY + HEADER_ICON_SIZE + DIALOG_FRAME_HEIGHT
end

--- Snapshot both choices for the purchase confirmation.
function ADS_PartsDialog:getDelivery()
    local option = (self.deliveryOptions or {})[self.deliveryIndex or 1]
    return {kind = option and option.kind or ADS_PartsShop.DELIVERY.STORE,
        name = option and option.name, placeable = option and option.placeable, packaged = self.packaged == true}
end

--- Keep the draft intact when changing delivery or switching packing off.
function ADS_PartsDialog:isOverDeliveryLimit(units)
    local limit = ADS_PartsShop.getLooseOrderLimit(self:getDelivery())
    return limit ~= nil and (units or self:getOrderUnits()) > limit, limit
end

function ADS_PartsDialog:updateDeliveryHint(overLimit, limit)
    if self.deliveryHintText == nil then
        return
    end
    if overLimit then
        self.deliveryHintText:setText(string.format(getText("ads_parts_delivery_limit",
            "Up to %d loose parts. Enable packaging to remove this limit."), limit))
        self.deliveryHintText:setTextColor(unpack(NEGATIVE_COLOR))
        return
    end
    self.deliveryHintText:setText("")
end

function ADS_PartsDialog:onClickDelivery(state)
    local count = #(self.deliveryOptions or {})
    self.deliveryIndex = math.max(math.min(math.floor(tonumber(state) or 1), math.max(count, 1)), 1)
    self:layoutSections()
    self:updateSummary()
end

function ADS_PartsDialog:onClickPackaging(state)
    self.packaged = state == 2
    self:layoutSections()
    self:updateSummary()
end

--- Total, parts, courier and packaging charges, or nil for an invalid order.
function ADS_PartsDialog:getOrderTotal(items)
    items = items or self:getOrderItems()
    if #items == 0 then
        return 0, 0, 0, 0
    end
    local partsTotal, _, units = ADS_PartsShop.quoteOrder(self.vehicle, items, self.shopTarget)
    if partsTotal == nil then
        return nil
    end
    local fee, packagingFee = ADS_PartsShop.getOrderFees(self:getDelivery(),
        self.shopTarget == nil and self.vehicle or nil, getBuyerFarmId(), units)
    if fee == nil then
        return nil
    end
    return partsTotal + fee + packagingFee, partsTotal, fee, packagingFee
end

function ADS_PartsDialog:updateSummary()
    local units = self:getOrderUnits()
    local total, _, fee, packagingFee = self:getOrderTotal()
    local balance = getFarmBalance()
    local overLimit, limit = self:isOverDeliveryLimit(units)
    self.unitsText:setText(string.format(getText("ads_parts_units"), units))
    self.unitsText:setTextColor(unpack(overLimit and NEGATIVE_COLOR or TEXT_COLOR))
    if self.deliveryFeeText ~= nil then
        self.deliveryFeeText:setText(formatMoney(fee or 0))
    end
    if self.packagingFeeText ~= nil then
        self.packagingFeeText:setText(formatMoney(packagingFee or 0))
    end
    self:updateDeliveryHint(overLimit, limit)
    self.totalText:setText(formatMoney(total or 0))
    local affordable = balance == nil or (total or 0) <= balance
    self.totalText:setTextColor(unpack(affordable and TEXT_COLOR or NEGATIVE_COLOR))
    self.buyButton:setDisabled(units == 0 or total == nil or not affordable or overLimit
        or self.requestPending)
end

function ADS_PartsDialog:getNumberOfItemsInSection(list, section)
    if list == self.orderList then
        return #self.orderLines
    end
    return #self.catalog
end

function ADS_PartsDialog:populateCellForItemInSection(list, section, index, cell)
    if list == self.orderList then
        self:populateOrderCell(self.orderLines[index], cell)
    else
        self:populateCatalogCell(self.catalog[index], cell)
    end
end

--- Quality the catalog row offers: the switch choice, else the first sold.
function ADS_PartsDialog:getSelectedTier(entry)
    local tiers = getEntryTiers(entry)
    local selected = self.selectedTier[entry.componentId]
    for _, tier in ipairs(tiers) do
        if tier == selected then
            return tier, tiers
        end
    end
    return tiers[1], tiers
end

function ADS_PartsDialog:populateCatalogCell(entry, cell)
    if entry == nil then
        return
    end
    local line = self.order[entry.componentId]
    setRowColor(cell, line ~= nil)
    setIcon(cell, entry)
    setName(cell, entry, line ~= nil and line.tier or nil)

    local qualityOption = cell:getAttribute("qualityOption")
    local countOption = cell:getAttribute("countOption")
    local addButton = cell:getAttribute("addButton")
    local price = cell:getAttribute("partPrice")
    qualityOption:setVisible(line == nil)
    addButton:setVisible(line == nil)
    countOption:setVisible(line ~= nil)

    if line == nil then
        local tier, tiers = self:getSelectedTier(entry)
        local texts, state = {}, 1
        for index, option in ipairs(tiers) do
            texts[index] = getTierText(entry, option)
            if option == tier then
                state = index
            end
        end
        qualityOption.adsPartId = entry.componentId
        qualityOption:setTexts(texts)
        qualityOption:setState(state)
        -- The colored chip replaces the option text, as in the workshop cart.
        if qualityOption.textElement ~= nil then
            qualityOption.textElement:setVisible(false)
        end
        ADS_Utils.centerBadges({
            {
                element = qualityOption:getDescendantByName("qualityBadge"),
                textElement = qualityOption:getDescendantByName("qualityBadgeText"),
                badge = tier ~= nil and getTierBadge(entry, tier) or nil
            }
        }, QUALITY_BADGE_SLOT.X, QUALITY_BADGE_SLOT.WIDTH)
        addButton.adsPartId = entry.componentId
        price:setText(tier ~= nil and formatMoney(entry.prices[tier]) or "-")
    else
        local texts = {}
        for count = 1, math.max(self:getMaxCount(entry.componentId), line.count) do
            texts[count] = tostring(count)
        end
        countOption.adsPartId = entry.componentId
        countOption:setTexts(texts)
        countOption:setState(line.count)
        price:setText(formatMoney((entry.prices[line.tier] or 0) * line.count))
    end
    setRemoveButton(cell, line ~= nil and entry.componentId or nil)
end

function ADS_PartsDialog:populateOrderCell(entry, cell)
    local line = entry ~= nil and self.order[entry.componentId] or nil
    if line == nil then
        return
    end
    local unitPrice = entry.prices[line.tier] or 0
    setRowColor(cell, false)
    setIcon(cell, entry)
    setName(cell, entry, line.tier)
    cell:getAttribute("lineCount"):setText(string.format("× %d", line.count))
    cell:getAttribute("unitPrice"):setText(string.format(getText("ads_parts_unit_price"), formatMoney(unitPrice)))
    cell:getAttribute("partPrice"):setText(formatMoney(unitPrice * line.count))
    setRemoveButton(cell, entry.componentId)
end

-- ==========================================================
--                         CALLBACKS
-- ==========================================================

function ADS_PartsDialog:onClickQuality(state, option)
    local entry = findEntry(self.catalog, option ~= nil and option.adsPartId or nil)
    if entry == nil then
        return
    end
    local tiers = getEntryTiers(entry)
    self.selectedTier[entry.componentId] = tiers[math.floor(tonumber(state) or 1)] or tiers[1]
    self.catalogList:reloadData()
end

--- Add puts one part of the quality the switch shows in the order.
function ADS_PartsDialog:onClickAdd(button)
    local entry = findEntry(self.catalog, button ~= nil and button.adsPartId or nil)
    local tier = entry ~= nil and self:getSelectedTier(entry) or nil
    if entry == nil or tier == nil or self.requestPending then
        return
    end
    if self:getOrderUnits() >= ADS_PartsShop.getMaxOrderUnits() then
        InfoDialog.show(string.format(getText("ads_parts_error_orderTooLarge"), ADS_PartsShop.getMaxOrderUnits()))
        return
    end
    self.order[entry.componentId] = {tier = tier, count = 1}
    self:refresh()
end

function ADS_PartsDialog:onClickCount(state, option)
    local line = option ~= nil and self.order[option.adsPartId] or nil
    if line == nil or self.requestPending then
        return
    end
    line.count = math.max(math.min(math.floor(tonumber(state) or 1), self:getMaxCount(option.adsPartId)), 1)
    self:refresh()
end

function ADS_PartsDialog:onClickRemoveLine(button)
    local partId = button ~= nil and button.adsPartId or nil
    if partId == nil or self.order[partId] == nil or self.requestPending then
        return
    end
    self.order[partId] = nil
    self:refresh()
end

function ADS_PartsDialog:onClickClear()
    if self.requestPending then
        return
    end
    self.order = {}
    self:refresh()
end

function ADS_PartsDialog:onClickBuy()
    local items = self:getOrderItems()
    local total, _, _, packagingFee = self:getOrderTotal(items)
    if total == nil or self.requestPending or self:isOverDeliveryLimit() then
        return
    end
    local delivery = self:getDelivery()
    local confirmation = getConfirmText(delivery, self:getOrderUnits(), total)
    if delivery.packaged and delivery.kind ~= ADS_PartsShop.DELIVERY.STORE then
        confirmation = confirmation .. "\n" .. getText("ads_parts_packaging") .. " +"
            .. formatMoney(packagingFee)
    end
    YesNoDialog.show(function(target, yes)
        if not yes or target.vehicle == nil then
            return
        end
        target.requestPending = true
        target:updateSummary()
        -- A shop order names the model only: the preview vehicle is local.
        local shopTarget = target.shopTarget
        target.pendingDelivery = delivery
        target.pendingRepairCart = target.repairCart
        target.pendingPurchase = shopTarget == nil and {vehicle = target.vehicle, items = items} or nil
        ADS_PartsPurchaseEvent.send(shopTarget == nil and target.vehicle or nil, items, total, shopTarget, delivery)
    end, self, confirmation,
        getText("ads_parts_title"))
end

function ADS_PartsDialog:onClickBack()
    self:close()
end

function ADS_PartsDialog:onClose()
    if self.repairCart ~= nil then
        self.repairCart.order = self.order
        self.repairCart = nil
    end
    self.vehicle = nil
    self.shopTarget = nil
    self.catalog = {}
    self.order = {}
    self.orderLines = {}
    self.selectedTier = {}
    self.requestPending = false
    self.deliveryOptions = nil
    self.deliveryIndex = 1
    ADS_PartsDialog:superClass().onClose(self)
end

--- Result of ADS_PartsPurchaseEvent for this client: a successful order
--- closes the menu and names the delivery place (for a packaged pickup also
--- the parts delivered unpacked or not at all and the refund); an error
--- keeps it open.
function ADS_PartsDialog.onPurchaseResult(success, errorCode, units, failedUnits, refund, unpackedUnits)
    local dialog = getInstance()
    local delivery = dialog ~= nil and dialog.pendingDelivery or nil
    if dialog ~= nil then
        local repairCart = dialog.pendingRepairCart
        local wasPending = dialog.requestPending
        local purchase = dialog.pendingPurchase
        dialog.pendingDelivery, dialog.pendingRepairCart, dialog.pendingPurchase = nil, nil, nil
        dialog.requestPending = false
        if success then
            -- The reply does not name the parts that failed to deliver, so
            -- an incomplete order marks nothing.
            if purchase ~= nil and (tonumber(failedUnits) or 0) == 0 then rememberPurchase(purchase) end
            if repairCart ~= nil then repairCart.order = {} end
            if wasPending and dialog.vehicle ~= nil then
                dialog.order = {}
                dialog:close()
            end
        elseif wasPending and dialog.vehicle ~= nil then
            dialog:refresh()
        end
    end
    if success then
        local kinds = ADS_PartsShop.DELIVERY
        if delivery ~= nil and delivery.packaged and (tonumber(failedUnits) or 0) > 0 then
            InfoDialog.show(string.format(getText("ads_parts_delivered_packaged_failed",
                "%d of %d parts could not be delivered and %s was refunded."),
                failedUnits, units, formatMoney(refund)))
        elseif delivery ~= nil and delivery.kind == kinds.VEHICLE then
            InfoDialog.show(string.format(getText("ads_parts_delivered_vehicle", "%d parts delivered to the vehicle"), units))
        elseif delivery ~= nil and delivery.kind == kinds.WORKSHOP then
            InfoDialog.show(string.format(getText("ads_parts_delivered_workshop", "%d parts delivered to %s"),
                units, tostring(delivery.name)))
        elseif delivery ~= nil and delivery.packaged then
            unpackedUnits = math.min(tonumber(unpackedUnits) or 0, units)
            if unpackedUnits <= 0 then
                InfoDialog.show(string.format(getText("ads_parts_delivered_packaged",
                    "%d parts are waiting at the shop, packed in a tri-wall pallet."), units))
            elseif unpackedUnits >= units then
                InfoDialog.show(string.format(getText("ads_parts_delivered_packaged_loose",
                    "%d parts are waiting at the shop, unpacked: the tri-wall pallet could not be made. The packaging fee of %s was refunded."),
                    units, formatMoney(refund)))
            else
                InfoDialog.show(string.format(getText("ads_parts_delivered_packaged_partial",
                    "%d parts are waiting at the shop: %d packed in tri-wall pallets and %d unpacked. The packaging fee of %s for the pallets that could not be made was refunded."),
                    units, units - unpackedUnits, unpackedUnits, formatMoney(refund)))
            end
        else
            InfoDialog.show(string.format(getText("ads_parts_delivered"), units))
        end
    else
        local limit = errorCode == ADS_PartsShop.ERRORS.DELIVERY_TOO_LARGE
            and ADS_PartsShop.getLooseOrderLimit(delivery) or ADS_PartsShop.getMaxOrderUnits()
        local key = "ads_parts_error_" .. tostring(errorCode)
        -- A packaged pickup cannot shrink to fit: its pallets need whole places.
        if errorCode == ADS_PartsShop.ERRORS.STORE_NO_SPACE and delivery ~= nil
            and delivery.packaged then
            key = "ads_parts_error_storeNoSpacePackaged"
        end
        InfoDialog.show(string.format(getText(key, errorCode), limit))
    end
end
