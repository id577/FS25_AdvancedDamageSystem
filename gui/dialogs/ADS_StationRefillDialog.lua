-- Workshop restocking for both service stations. The server re-quotes the
-- confirmed order and owns the fill units, material cost and farm debit.
-- At a dealer a separate section shows what each waste tank holds and empties
-- them one at a time. An own workshop shows the restocking part only.
ADS_StationRefillDialog = {}
local M = ADS_StationRefillDialog
local dialogMt = Class(M, MessageDialog)
local icons = g_currentModDirectory .. "images/icons/"
local directory = g_currentModDirectory
local fluids = {"consumables/motorOil", "consumables/transmissionHydraulicOil",
    "consumables/hydraulicOil", "consumables/coolant", "fieldServiceSkid/dieselGun"}

local WASTE_REFRESH_MS = 250

local function text(key)
    return g_i18n:getText("ads_station_refill_" .. key)
end

local function money(value)
    return g_i18n:formatMoney(value, 2, true, true)
end

local function formatLevel(row)
    return string.format("%s / %s", ADS_Units.number(row.level, "l", 1),
        ADS_Units.format(row.capacity, "l", g_i18n:getText("unit_literShort"), 0))
end

function M.register()
    M.pending = false
    local dialog = MessageDialog.new(nil, dialogMt)
    g_gui:loadGui(directory .. "gui/dialogs/ADS_StationRefillDialog.xml", "ADS_StationRefillDialog", dialog)
    dialog.volumeIcon:setImageFilename(icons .. "workshop/summary/workshop_work_top_up.dds")
    dialog.totalIcon:setImageFilename(icons .. "workshop/summary/workshop_total_cost.dds")
    for slot, name in ipairs(fluids) do
        dialog["icon" .. slot]:setImageFilename(icons .. "service/" .. name .. ".dds")
    end
    for tank = 1, 2 do
        dialog["wasteIcon" .. tank]:setImageFilename(icons .. "inventory/usedFluids.dds")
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
    local isMetric = ADS_Units.isMetric()
    local unit = ADS_Units.label("l", g_i18n:getText("ads_ws_liters_unit"))
    local rateTitle = string.format(text("rate"), unit)
    dialog.rateTitle:setText(rateTitle)
    dialog.wasteRateTitle:setText(rateTitle)
    dialog.addTitle:setText(string.format(text("add"), unit))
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
            local decimals = isMetric and (n > row.room and 2 or 0) or 3
            amounts[n + 1] = ADS_Units.number(math.min(n, row.room), "l", decimals, not isMetric)
        end
        quantity:setTexts(amounts)
        quantity:setState(1)
        quantity:setDisabled(row.max == 0)
        dialog["level" .. slot]:setText(formatLevel(row))
    end
    dialog.settingOptions = false
    dialog:onSelectionChanged()
    dialog:layoutWaste(dialog:updateWaste())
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
        self["rate" .. slot]:setText(option and money(ADS_Units.convert(option.price, "price/l")) or "-")
        self["cost" .. slot]:setText(money(price))
        total = total + price
        volume = volume + delivered
    end
    self.order, self.quotedTotal = order, total
    self.total:setText(money(total))
    self.volumeText:setText(ADS_Units.format(volume, "l", g_i18n:getText("unit_literShort"), 2, true))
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

--- The XML holds the dealer layout. Without the waste section everything above
--- it moves down and the window gets shorter.
function M:layoutWaste(visible)
    if self.baseLayout == nil then
        local positions = {}
        for _, element in ipairs({self.titleText, self.stationName, self.refillSection, self.hint,
                self.summarySurface}) do
            positions[element] = element.position[2]
        end
        self.baseLayout = {height = self.dialogElement.size[2], positions = positions,
            wasteHeight = self.summarySurface.position[2] - self.wasteSection.position[2]}
    end
    local offset = visible and 0 or -self.baseLayout.wasteHeight
    for element, y in pairs(self.baseLayout.positions) do element:setPosition(nil, y + offset) end
    self.dialogElement:setSize(nil, self.baseLayout.height + offset)
    self.wasteSection:setVisible(visible)
end

--- Returns false where no dealer takes the waste.
function M:updateWaste()
    self.nextWasteUpdate = g_time + WASTE_REFRESH_MS
    local rows = ADS_FieldServiceSkid.getWasteRows(self.station, g_localPlayer)
    for tank = 1, 2 do
        local row = rows ~= nil and rows[tank] or {level = 0, capacity = 0}
        local contents, rate, settlement = "-", "-", "-"
        if row.quote ~= nil then contents, rate, settlement = ADS_UsedFluids.getStationQuoteLabels(row.quote) end
        self["wasteContents" .. tank]:setText(contents)
        self["wasteRate" .. tank]:setText(rate)
        self["wasteLevel" .. tank]:setText(formatLevel(row))
        self["wasteSettlement" .. tank]:setText(settlement)
        self["wasteButton" .. tank]:setDisabled(row.quote == nil or M.pending == true)
    end
    return rows ~= nil
end

-- The menu stays open after a tank is emptied, and a client's levels can
-- arrive after the server's answer.
function M:update(dt)
    M:superClass().update(self, dt)
    if self.station ~= nil and g_time >= (self.nextWasteUpdate or 0) then self:updateWaste() end
end

function M:onClickEmptyLower()
    self:emptyWasteTank(1)
end

function M:onClickEmptyUpper()
    self:emptyWasteTank(2)
end

function M:emptyWasteTank(tank)
    if M.pending or self.station == nil then return end
    local station = self.station
    local quote = ADS_FieldServiceSkid.getWasteQuote(station, g_localPlayer, tank)
    if quote == nil then
        InfoDialog.show(ADS_UsedFluids.getStationResultText(false))
        return
    end
    local signature = ADS_UsedFluids.getQuoteSignature(quote)
    YesNoDialog.show(function(target, yes)
        if not yes or M.pending or target.station ~= station then return end
        M.pending = true
        ADS_StationWasteEvent.send(station, tank, signature)
    end, self, ADS_UsedFluids.getStationQuoteText(quote), g_i18n:getText("ads_station_waste_empty"))
end

function M.onWasteResult(success, total)
    if not M.pending then return end
    M.pending = false
    local dialog = M.INSTANCE
    if dialog ~= nil and dialog.station ~= nil then
        dialog:updateWaste()
        dialog:onSelectionChanged()
    end
    InfoDialog.show(ADS_UsedFluids.getStationResultText(success, total))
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
