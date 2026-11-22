ADS_EvacuationDialog = {}
local M = ADS_EvacuationDialog
local dialogMt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory

function M.register()
    local dialog = MessageDialog.new(nil, dialogMt)
    g_gui:loadGui(modDirectory .. "gui/dialogs/workshop/ADS_EvacuationDialog.xml", "ADS_EvacuationDialog", dialog)
    dialog.headerIcon:setImageFilename(modDirectory .. "images/icons/workshop/workshop_evacuation.dds")
    dialog.durationIcon:setImageFilename(modDirectory .. "images/icons/workshop/workshop_work_time.dds")
    dialog.costIcon:setImageFilename(modDirectory .. "images/icons/workshop/workshop_total_cost.dds")
    M.INSTANCE = dialog
end

function M.show(vehicle)
    if M.INSTANCE == nil then M.register() end
    local dialog = M.INSTANCE
    dialog.vehicle = vehicle
    dialog.vehicleNameText:setText(vehicle.getFullName ~= nil and vehicle:getFullName() or vehicle:getName())
    dialog:refreshDestinations()
    g_gui:showDialog("ADS_EvacuationDialog")
end

function M:refreshDestinations(previous, reason)
    self.destinations = ADS_Evacuation.getDestinations(self.vehicle, g_currentMission:getFarmId())
    local names, selected = {}, 1
    for index, destination in ipairs(self.destinations) do
        names[index] = destination.name
        if previous ~= nil and previous.placeable == destination.placeable then selected = index end
    end
    if #names == 0 then names[1] = "-" end
    self.destinationOption:setTexts(names)
    self.destinationOption:setState(selected)
    self:updateQuote(reason)
end

function M:updateQuote(reason)
    local farmId = g_currentMission:getFarmId()
    local destination = self.destinations[self.destinationOption:getState()]
    self.price = ADS_Evacuation.getPrice(self.vehicle, destination)
    local block = ADS_Evacuation.getBlockReason(self.vehicle, g_localPlayer, farmId)
    local farm = g_farmManager:getFarmById(farmId)
    if self.price == nil then
        block = block or "destinationUnavailable"
    elseif farm == nil or farm:getBalance() < self.price then
        block = block or "insufficientFunds"
    elseif ADS_Evacuation.isAtDestination(self.vehicle, destination) then
        block = block or "alreadyThere"
    end

    local pending = self.pendingId ~= nil
    local config = ADS_Config.MAINTENANCE.EVACUATION
    self.instant = config.INSTANT == true
    local duration = self.instant and g_i18n:getText("ads_evacuation_instant")
        or string.format(g_i18n:getText("ads_evacuation_delayed"), config.DELAY_HOURS)
    self.durationText:setText(duration)
    self.costText:setText(self.price ~= nil and g_i18n:formatMoney(self.price, 0, true, true) or "–")
    self.destinationOption:setDisabled(pending or #self.destinations <= 1)
    self.evacuateButton:setDisabled(pending or block ~= nil)
    self.backButton:setDisabled(pending)
    local status = reason or block or (pending and "pending" or nil)
    self:applyStatus(status)
end

function M:applyStatus(status)
    if self.baseLayout == nil then
        local positions = {}
        for _, element in ipairs({self.headerIcon, self.titleText, self.vehicleNameText, self.destinationPanel}) do
            positions[element] = element.position[2]
        end
        self.baseLayout = {height = self.dialogElement.size[2], positions = positions}
    end
    local offset = status ~= nil and self.statusText.size[2] or 0
    for element, y in pairs(self.baseLayout.positions) do element:setPosition(nil, y + offset) end
    self.dialogElement:setSize(nil, self.baseLayout.height + offset)
    self.statusText:setVisible(status ~= nil)
    self.statusText:setText(status ~= nil and g_i18n:getText("ads_evacuation_" .. status) or "")
end

function M:onClickDestination()
    self:updateQuote()
end

function M:onClickEvacuate()
    local destination = self.destinations[self.destinationOption:getState()]
    if destination == nil or self.price == nil or self.pendingId ~= nil then return end

    local displayedPrice, displayedInstant = self.price, self.instant
    self.requestId = ((self.requestId or 0) + 1) % 65536
    self.pendingId = self.requestId
    self:updateQuote()
    ADS_EvacuationEvent.send(self.vehicle, destination.placeable, displayedPrice, self.pendingId, displayedInstant)
end

function M.onResult(requestId, reason)
    local dialog = M.INSTANCE
    if dialog == nil or dialog.pendingId ~= requestId then return end
    local previous = dialog.destinations[dialog.destinationOption:getState()]
    dialog.pendingId = nil
    if reason == nil or reason == "scheduled" then
        dialog:close()
        InfoDialog.show(g_i18n:getText(reason == nil and "ads_evacuation_complete" or "ads_evacuation_scheduled"))
    else
        dialog:refreshDestinations(previous, reason)
    end
end

function M:onClickBack()
    if self.pendingId == nil then self:close() end
end

function M:onClose()
    self.vehicle, self.destinations, self.price, self.pendingId = nil, nil, nil, nil
    M:superClass().onClose(self)
end
