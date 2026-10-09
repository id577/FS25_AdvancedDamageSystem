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
-- total it shows. The server charges the farm and delivers the parts to the
-- shop.
--
-- The catalog row picks a quality with a switch (colored quality chip, as in
-- the workshop cart) and puts the part in the order with Add; an ordered row
-- turns towards the selection green and shows the quantity switch and the
-- remove button instead. The order table below lists the chosen parts.

local WORKSHOP_ICON_DIRECTORY = "images/icons/workshop/"
local HEADER_ICON = "badge_spare_parts.dds"
local REMOVE_ICON = "workshop_cart.dds"
local EMPTY_ORDER_ICON = "workshop_cart_empty.dds"
local SUMMARY_ICONS = {
    unitsIcon = "workshop_part_replacement.dds",
    totalIcon = "workshop_total_cost.dds"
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

-- Balance of the farm that pays: the vehicle owner, or the player's farm
-- when buying from the vehicle shop.
local function getFarmBalance(vehicle, isShop)
    local farmId = nil
    if isShop then
        farmId = g_currentMission ~= nil and g_currentMission:getFarmId() or nil
    elseif vehicle ~= nil then
        farmId = vehicle:getOwnerFarmId()
    end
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
            dialog[id]:setImageFilename(modDirectory .. WORKSHOP_ICON_DIRECTORY .. filename)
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

local function open(vehicle, shopTarget, name, requestedParts)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil or ADS_PartsShop == nil then
        return
    end
    if getInstance() == nil then
        ADS_PartsDialog.register()
    end
    local dialog = getInstance()
    dialog.vehicle = vehicle
    dialog.shopTarget = shopTarget
    dialog.catalog = ADS_PartsShop.getCatalog(vehicle, shopTarget)
    dialog.order = {}
    dialog.selectedTier = {}
    dialog.requestPending = false
    dialog:prefillOrder(requestedParts)
    dialog.vehicleNameText:setText(name)
    dialog.catalogList:setDataSource(dialog)
    dialog.catalogList:setDelegate(dialog)
    dialog.orderList:setDataSource(dialog)
    dialog.orderList:setDelegate(dialog)
    dialog:refresh()
    g_gui:showDialog("ADS_PartsDialog")
end

--- Parts menu of a vehicle (pre-shift inspection).
function ADS_PartsDialog.show(vehicle, requestedParts)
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
    local units = 0
    for partId, line in pairs(self.order) do
        if partId ~= exceptPartId then
            units = units + line.count
        end
    end
    return units
end

--- Largest count a part may take without passing the order limit.
function ADS_PartsDialog:getMaxCount(partId)
    return math.max(ADS_PartsShop.getMaxOrderUnits() - self:getOrderUnits(partId), 1)
end

local function findEntry(self, partId)
    for _, entry in ipairs(self.catalog) do
        if entry.componentId == partId then
            return entry
        end
    end
    return nil
end

--- Optional wishlist from self-service. It only selects purchase lines;
--- normal catalog validation, order limits and buy confirmation still apply.
function ADS_PartsDialog:prefillOrder(items)
    for _, item in ipairs(items or {}) do
        local entry = findEntry(self, item.componentId)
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
    self.catalogList:reloadData()
    self.orderList:reloadData()
    self.orderList:setVisible(#self.orderLines > 0)
    self.emptyOrderText:setVisible(#self.orderLines == 0)
    self.emptyOrderIcon:setVisible(#self.orderLines == 0)
    self:updateSummary()
end

function ADS_PartsDialog:updateSummary()
    local units = self:getOrderUnits()
    local total = 0
    if units > 0 then
        total = ADS_PartsShop.quoteOrder(self.vehicle, self:getOrderItems(), self.shopTarget)
    end
    local balance = getFarmBalance(self.vehicle, self.shopTarget ~= nil)
    self.unitsText:setText(string.format(getText("ads_parts_units"), units))
    self.totalText:setText(formatMoney(total or 0))
    local affordable = balance == nil or (total or 0) <= balance
    self.totalText:setTextColor(unpack(affordable and TEXT_COLOR or NEGATIVE_COLOR))
    self.buyButton:setDisabled(units == 0 or total == nil or not affordable or self.requestPending)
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
    local entry = findEntry(self, option ~= nil and option.adsPartId or nil)
    if entry == nil then
        return
    end
    local tiers = getEntryTiers(entry)
    self.selectedTier[entry.componentId] = tiers[math.floor(tonumber(state) or 1)] or tiers[1]
    self.catalogList:reloadData()
end

--- Add puts one part of the quality the switch shows in the order.
function ADS_PartsDialog:onClickAdd(button)
    local entry = findEntry(self, button ~= nil and button.adsPartId or nil)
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
    local total = ADS_PartsShop.quoteOrder(self.vehicle, items, self.shopTarget)
    if total == nil or self.requestPending then
        return
    end
    YesNoDialog.show(function(target, yes)
        if not yes or target.vehicle == nil then
            return
        end
        target.requestPending = true
        target:updateSummary()
        -- A shop order names the model only: the preview vehicle is local.
        local shopTarget = target.shopTarget
        ADS_PartsPurchaseEvent.send(shopTarget == nil and target.vehicle or nil, items, total, shopTarget)
    end, self, string.format(getText("ads_parts_confirm"), self:getOrderUnits(), formatMoney(total)),
        getText("ads_parts_title"))
end

function ADS_PartsDialog:onClickBack()
    self:close()
end

function ADS_PartsDialog:onClose()
    self.vehicle = nil
    self.shopTarget = nil
    self.catalog = {}
    self.order = {}
    self.orderLines = {}
    self.selectedTier = {}
    self.requestPending = false
    ADS_PartsDialog:superClass().onClose(self)
end

--- Result of ADS_PartsPurchaseEvent for this client: a successful order
--- closes the menu and names the delivery place; an error keeps it open.
function ADS_PartsDialog.onPurchaseResult(success, errorCode, units)
    local dialog = getInstance()
    if dialog ~= nil then
        dialog.requestPending = false
        if success then
            dialog.order = {}
            if dialog.vehicle ~= nil then
                dialog:close()
            end
        elseif dialog.vehicle ~= nil then
            dialog:refresh()
        end
    end
    if success then
        InfoDialog.show(string.format(getText("ads_parts_delivered"), units))
    else
        InfoDialog.show(string.format(getText("ads_parts_error_" .. tostring(errorCode), errorCode),
            ADS_PartsShop.getMaxOrderUnits()))
    end
end
