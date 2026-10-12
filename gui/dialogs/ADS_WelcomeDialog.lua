ADS_WelcomeDialog = {}
ADS_WelcomeDialog.INSTANCE = nil

local ADS_WelcomeDialog_mt = Class(ADS_WelcomeDialog, MessageDialog)
local modDirectory = g_currentModDirectory

local HEADER_ICON = "images/icons/mod/badge_ads_logo.dds"

function ADS_WelcomeDialog.register()
    local dialog = ADS_WelcomeDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_WelcomeDialog.xml", "ADS_WelcomeDialog", dialog)
    if dialog.headerIcon ~= nil then
        dialog.headerIcon:setImageFilename(modDirectory .. HEADER_ICON)
    end
    ADS_WelcomeDialog.INSTANCE = dialog
end

function ADS_WelcomeDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_WelcomeDialog_mt)
    dialog.callback = nil
    dialog.callbackTarget = nil
    dialog.disableTutorial = false
    return dialog
end

-- A missing/rejected GUI must not consume the local welcome tip.
function ADS_WelcomeDialog.show(callback, callbackTarget)
    if g_gui == nil or g_gui.showDialog == nil then return false end
    if ADS_WelcomeDialog.INSTANCE == nil then
        ADS_WelcomeDialog.register()
    end

    local dialog = ADS_WelcomeDialog.INSTANCE
    dialog.callback = callback
    dialog.callbackTarget = callbackTarget
    dialog.disableTutorial = false

    local dialogElement = g_gui:showDialog("ADS_WelcomeDialog")
    return dialogElement ~= nil and dialogElement ~= false
end

function ADS_WelcomeDialog:onClickDisableTips()
    self.disableTutorial = true
    self:close()
end

function ADS_WelcomeDialog:onClickEnableTips()
    self.disableTutorial = false
    self:close()
end

function ADS_WelcomeDialog:onClose()
    ADS_WelcomeDialog:superClass().onClose(self)

    if self.callback ~= nil then
        if self.callbackTarget ~= nil then
            self.callback(self.callbackTarget, self.disableTutorial)
        else
            self.callback(self.disableTutorial)
        end
    end

    self.callback = nil
    self.callbackTarget = nil
    self.disableTutorial = false
end
