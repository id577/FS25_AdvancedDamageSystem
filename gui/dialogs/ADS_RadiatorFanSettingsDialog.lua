ADS_RadiatorFanSettingsDialog = {}
local M = ADS_RadiatorFanSettingsDialog
local dialogMt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory

function M.register()
    local dialog = MessageDialog.new(nil, dialogMt)
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_RadiatorFanSettingsDialog.xml", "ADS_RadiatorFanSettingsDialog", dialog)
    dialog.headerIcon:setImageFilename(modDirectory .. "images/icons/workshop/workshop_reversible_fan_settings.dds")
    M.INSTANCE = dialog
end

function M.show(vehicle)
    if vehicle == nil then return end
    if M.INSTANCE == nil then M.register() end

    local dialog = M.INSTANCE
    dialog.vehicle = vehicle
    dialog.vehicleNameText:setText(vehicle.getFullName ~= nil and vehicle:getFullName() or vehicle:getName())
    dialog:updateContent()
    g_gui:showDialog("ADS_RadiatorFanSettingsDialog")
end

function M:updateContent()
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL
    local texts = {g_i18n:getText("ads_fan_reversal_settings_off")}
    local unit = g_i18n:getText("ads_ws_minutes_unit")
    for minutes = config.AUTO_INTERVAL_STEP_MINUTES, config.AUTO_INTERVAL_MAX_MINUTES, config.AUTO_INTERVAL_STEP_MINUTES do
        texts[#texts + 1] = string.format("%d %s", minutes, unit)
    end

    local reason = ADS_RadiatorFanSettingsEvent.getLocalBlockReason(self.vehicle)
    local enabled = reason == nil
    local spec = self.vehicle.spec_AdvancedDamageSystem
    local interval = spec ~= nil and spec.radiatorFanAutoIntervalMinutes or 0
    self.intervalOption:setTexts(texts)
    self.intervalOption:setState(interval / config.AUTO_INTERVAL_STEP_MINUTES + 1)
    self.intervalOption:setVisible(enabled)
    self.intervalOption:setDisabled(not enabled)
    self.applyButton:setVisible(enabled)
    self.applyButton:setDisabled(not enabled)
    self.hintText:setVisible(enabled)
    self.warningText:setVisible(not enabled)
    self.warningText:setText(enabled and "" or g_i18n:getText("ads_fan_reversal_" .. reason))
end

function M:onClickApply()
    if ADS_RadiatorFanSettingsEvent.getLocalBlockReason(self.vehicle) ~= nil then
        self:updateContent()
        return
    end

    local step = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUTO_INTERVAL_STEP_MINUTES
    local minutes = (self.intervalOption:getState() - 1) * step
    ADS_RadiatorFanSettingsEvent.send(self.vehicle, minutes)
end

function M:onClickBack()
    self:close()
end

function M:onClose()
    self.vehicle = nil
    M:superClass().onClose(self)
end
