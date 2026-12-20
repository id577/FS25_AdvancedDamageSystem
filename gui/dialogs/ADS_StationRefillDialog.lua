-- Workshop restocking for both service stations. The server re-quotes the
-- confirmed order and owns the fill units, material cost and farm debit.
ADS_StationRefillDialog = {}
local M = ADS_StationRefillDialog
local dialogMt = Class(M, MessageDialog)
local icons = g_currentModDirectory .. "images/icons/"
local directory = g_currentModDirectory
local fluids = {"consumables/motorOil", "consumables/transmissionHydraulicOil",
    "consumables/hydraulicOil", "consumables/coolant", "fieldServiceSkid/dieselGun"}

local function text(key)
    return g_i18n:getText("ads_station_refill_" .. key)
end

local function money(value)
    return g_i18n:formatMoney(value, 2, true, true)
end

function M.register()
    M.pending = false
    local dialog = MessageDialog.new(nil, dialogMt)
    g_gui:loadGui(directory .. "gui/dialogs/ADS_StationRefillDialog.xml", "ADS_StationRefillDialog", dialog)
    dialog.headerIcon:setImageFilename(icons .. "inspection/badge_fluids.dds")
    dialog.volumeIcon:setImageFilename(icons .. "workshop/workshop_fluid_top_up.dds")
    dialog.totalIcon:setImageFilename(icons .. "workshop/workshop_total_cost.dds")
    for slot, name in ipairs(fluids) do
        dialog["icon" .. slot]:setImageFilename(icons .. "service/" .. name .. ".dds")
    end
    M.INSTANCE = dialog
end

function M.show(station)
    if M.pending or not ADS_FieldServiceSkid.canShopRefill(station, g_localPlayer) then return end
    local rows = ADS_FieldServiceSkid.getRefillRows(station)
    if rows == nil then return end
    local dialog = M.INSTANCE
    dialog.station, dialog.rows = station, rows
    dialog.stationName:setText(station:getFullName())
    dialog.hint:setText(string.format(text("hint"), math.floor(ADS_Config.FIELD_SERVICE_SKID.REFILL_MARKUP * 100 + 0.5)))
    dialog.settingOptions = true
    for slot, row in ipairs(rows) do
        local labels = {}
        for i, option in ipairs(row.options) do
            labels[i] = option.grade and g_i18n:getText("ads_ws_quality_" .. option.grade)
                or g_fillTypeManager:getFillTypeTitleByIndex(option.fillType)
        end
        local grade, quantity = dialog["grade" .. slot], dialog["quantity" .. slot]
        grade:setTexts(#labels > 0 and labels or {"-"})
        grade:setState(1)
        grade:setDisabled(#labels < 2)
        row.room = math.max(0, row.capacity - row.level)
        row.max = #labels > 0 and math.ceil(row.room) or 0
        local amounts = {"0"}
        for n = 1, row.max do
            amounts[n + 1] = n > row.room and string.format("%.2f", row.room) or tostring(n)
        end
        quantity:setTexts(amounts)
        quantity:setState(1)
        quantity:setDisabled(row.max == 0)
        dialog["level" .. slot]:setText(string.format("%.1f / %d %s", row.level, row.capacity, g_i18n:getText("unit_literShort")))
    end
    dialog.settingOptions = false
    dialog:onSelectionChanged()
    g_gui:showDialog("ADS_StationRefillDialog")
end

-- Same consumable chip and 110 px slot between arrows as the parts catalog.
-- Fuel types have no quality tier, so retain their native display names.
local function showGrade(control, option)
    local badge = option and ADS_Utils.getTierBadge("consumable", option.grade)
    local chip = control:getDescendantByName("qualityBadge")
    local label = control:getDescendantByName("qualityBadgeText")
    ADS_Utils.centerBadges({{element = chip, textElement = label, badge = badge}}, 30, 110)
    if control.textElement ~= nil then control.textElement:setVisible(badge == nil) end
end

function M:onSelectionChanged()
    if self.settingOptions or self.rows == nil then return end
    local order, total, volume = {}, 0, 0
    for slot, row in ipairs(self.rows) do
        local grade = self["grade" .. slot]
        local option = row.options[grade:getState()]
        if (option or false) ~= row.displayedOption then
            showGrade(grade, option)
            row.displayedOption = option or false
        end
        local liters = option ~= nil and self["quantity" .. slot]:getState() - 1 or 0
        local delivered = math.min(liters, row.room)
        local price = option ~= nil and delivered * option.price or 0
        order[slot] = {fillType = option and option.fillType or FillType.UNKNOWN, liters = liters}
        self["rate" .. slot]:setText(option and money(option.price) or "-")
        self["cost" .. slot]:setText(money(price))
        total = total + price
        volume = volume + delivered
    end
    self.order, self.quotedTotal = order, total
    self.total:setText(money(total))
    self.volumeText:setText(g_i18n:formatVolume(volume, 2))
    self.buyButton:setDisabled(total <= 0 or M.pending == true)
end

function M:onClickFillAll()
    self.settingOptions = true
    for slot, row in ipairs(self.rows) do
        self["quantity" .. slot]:setState(row.max + 1)
    end
    self.settingOptions = false
    self:onSelectionChanged()
end

function M:onClickBuy()
    if M.pending or self.station == nil or self.quotedTotal <= 0 then return end
    local station, order, total = self.station, self.order, self.quotedTotal
    YesNoDialog.show(function(target, yes)
        if not yes or M.pending or target.station ~= station then return end
        if not ADS_FieldServiceSkid.canShopRefill(station, g_localPlayer) then
            target:close()
            InfoDialog.show(text("failed"))
            return
        end
        M.pending = true
        target:close()
        ADS_StationRefillEvent.send(station, order, total)
    end, self, string.format(text("confirm"), money(total)), text("title"))
end

function M.onResult(success, cost)
    if not M.pending then return end
    M.pending = false
    InfoDialog.show(success and string.format(text("done"), money(cost)) or text("failed"))
end

function M:onOpen()
    M:superClass().onOpen(self)
end

function M:onClickBack()
    self:close()
end

function M:onClose()
    self.station, self.rows, self.order = nil, nil, nil
    M:superClass().onClose(self)
end
