dofile("scripts/ADS_Units.lua")
-- Smoke dialog controls, pending-session integration, defaults and safe bounds.
local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
Class = function(class, super)
    class.superClass = function() return super end
    if super ~= nil then setmetatable(class, {__index = super}) end
    return {__index = class}
end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
MessageDialog = {
    new = function(_, mt) return setmetatable({}, mt) end,
    onOpen = function() end,
    onClose = function() end,
    close = function(self) self:onClose() end
}
-- Native dialogs expose a singleton on their class. A lazy subclass must not
-- mistake that inherited instance for its own registered controller.
MessageDialog.INSTANCE = {name = "MessageDialog"}
g_currentModDirectory, g_currentModName = "mod/", "ADS"
g_i18n = {getText = function(_, key)
    return key == "ads_smokeSettings_seconds" and "%.1f s" or key
end, formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end}
local shown, registrations = 0, 0
local function option()
    return {
        setTexts = function(self, texts) self.texts = texts end,
        setState = function(self, state) self.state = state end
    }
end
g_gui = {
    loadGui = function(_, path, name, dialog)
        equal(path, "mod/gui/dialogs/ADS_SmokeSettingsDialog.xml", "dialog XML path")
        equal(name, "ADS_SmokeSettingsDialog", "dialog registration name")
        dialog.lifespanOption, dialog.sizeOption, dialog.rateOption = option(), option(), option()
        registrations = registrations + 1
    end,
    showDialog = function(_, name)
        equal(name, "ADS_SmokeSettingsDialog", "opens registered dialog")
        shown = shown + 1
    end
}
g_currentMission = {
    getIsClient = function() return true end,
    getIsServer = function() return true end,
    missionDynamicInfo = {isMultiplayer = false}
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
dofile("gui/pages/ADS_SettingsPage.lua")
dofile("gui/dialogs/ADS_SmokeSettingsDialog.lua")
local config = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE
local saves, syncs = 0, 0
ADS_Config.saveToXMLFile = function() saves = saves + 1 end
ADS_SettingsSyncEvent.synchronize = function() syncs = syncs + 1 end

ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage:onSmokeSettingsClicked()
local dialog = ADS_SmokeSettingsDialog.INSTANCE
equal(dialog == MessageDialog.INSTANCE, false, "smoke settings use their own controller")
equal(#dialog.lifespanOption.texts, 51, "lifespan has 1.0 through 6.0 in tenths")
equal(dialog.lifespanOption.texts[1], "1.0 s", "minimum lifespan display")
equal(dialog.lifespanOption.texts[51], "6.0 s", "maximum lifespan display")
equal(#dialog.sizeOption.texts, 16, "size has 50 through 200 percent")
equal(dialog.sizeOption.texts[1], "50%", "minimum size display")
equal(dialog.sizeOption.texts[16], "200%", "maximum size display")
equal(#dialog.rateOption.texts, 16, "rate has 50 through 200 percent")
equal(dialog.sizeOption.texts[dialog.sizeOption.state], "120%", "default size display")
equal(dialog.lifespanOption.texts[dialog.lifespanOption.state], "3.5 s", "default lifespan display")
equal(dialog.rateOption.texts[dialog.rateOption.state], "100%", "default rate display")
dialog:onClickLifespan(1)
dialog:onClickSize(16)
dialog:onClickRate(16)
dialog:onClickBack()
equal(ADS_SettingsPage.pendingConfig.exhaustSmokeLifespan, 3.5, "Back discards lifespan edits")
equal(ADS_SettingsPage.ads_hasPendingSettingsChange, false, "Back leaves session clean")

ADS_SettingsPage:onSmokeSettingsClicked()
dialog:onClickLifespan(51)
dialog:onClickSize(1)
dialog:onClickRate(16)
dialog:onClickLifespan(52)
dialog:onClickSize(0)
dialog:onClickRate(1.5)
dialog:onClickApply()
equal(ADS_SettingsPage.pendingConfig.exhaustSmokeLifespan, 6, "Apply records lifespan")
equal(ADS_SettingsPage.pendingConfig.exhaustSmokeSize, 0.5, "Apply records size")
equal(ADS_SettingsPage.pendingConfig.exhaustSmokeRate, 2, "Apply records rate")
equal(config.LIFESPAN, 3.5, "dialog edits stay in parent settings session")
ADS_SettingsPage:onFrameClose()
equal(config.LIFESPAN, 6, "parent close applies lifespan")
equal(config.SIZE, 0.5, "parent close applies size")
equal(config.RATE, 2, "parent close applies rate")
equal(saves, 1, "three controls persist together")
equal(syncs, 1, "three controls synchronize together")

ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage:onSmokeSettingsClicked()
dialog:onClickReset()
equal(dialog.values.LIFESPAN, 3.5, "Reset restores lifespan")
equal(dialog.values.SIZE, 1.2, "Reset restores 120 percent size")
equal(dialog.values.RATE, 1, "Reset restores 100 percent rate")
equal(config.SIZE, 0.5, "Reset waits for Apply")
dialog:onClickApply()
ADS_SettingsPage:onFrameClose()
equal(config.LIFESPAN, 3.5, "reset lifespan applies")
equal(config.SIZE, 1.2, "reset size applies")
equal(config.RATE, 1, "reset rate applies")
equal(registrations, 1, "dialog registers once")

-- A server update can arrive while a different smoke control is being edited.
ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage:onSmokeSettingsClicked()
dialog:onClickSize(16)
local incoming = ADS_SettingsSyncEvent.new()
incoming.exhaustSmokeRate = 1.5
incoming:run({getIsServer = function() return true end})
dialog:onClickApply()
equal(ADS_SettingsPage.pendingConfig.exhaustSmokeRate, 1.5, "Apply keeps the other admin's rate")
equal(ADS_SettingsPage.pendingConfig.exhaustSmokeSize, 2, "Apply keeps the local size")
ADS_SettingsPage:onFrameClose()
equal(config.RATE, 1.5, "closing the page preserves the received rate")
equal(config.SIZE, 2, "closing the page commits the local size")

-- Recheck authority in the callback, including role/mission changes while open.
ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage:onSmokeSettingsClicked()
dialog:onClickSize(1)
g_currentMission.missionDynamicInfo.isMultiplayer = true
g_currentMission.getIsServer = function() return false end
g_currentMission.isMasterUser = false
dialog:onClickApply()
equal(ADS_SettingsPage.pendingConfig.exhaustSmokeSize, 2, "revoked permission rejects changes")
local beforeShown = shown
ADS_SettingsPage:onSmokeSettingsClicked()
equal(shown, beforeShown, "non-admin cannot open editor")
g_currentMission.isMasterUser = true
ADS_SettingsPage.pendingConfig.exhaustSmokeEnabled = false
ADS_SettingsPage:onSmokeSettingsClicked()
equal(shown, beforeShown, "disabled smoke cannot open editor")

for _, sample in ipairs({
    {"LIFESPAN", -20, 1}, {"LIFESPAN", 99, 6}, {"LIFESPAN", 2.36, 2.4},
    {"SIZE", -1, 0.5}, {"SIZE", 99, 2}, {"SIZE", 0/0, 1.2},
    {"RATE", 0, 0.5}, {"RATE", 99, 2}, {"RATE", "bad", 1}
}) do
    equal(ADS_Config.normalizeExhaustSmokeSetting(sample[1], sample[2]), sample[3], "normalization enforces safe values")
end
local received = ADS_SettingsSyncEvent.captureConfig()
received.exhaustSmokeLifespan, received.exhaustSmokeSize, received.exhaustSmokeRate = -100, 0/0, 20
ADS_SettingsSyncEvent.applyConfigValues(received)
equal(config.LIFESPAN, 1, "network apply clamps lifespan")
equal(config.SIZE, 1.2, "network apply rejects NaN size")
equal(config.RATE, 2, "network apply clamps rate")

-- The retained dialog and settings protocol remain compatible, but neither
-- smoke control is constructed on the settings page during preset tuning.
ADS_SettingsPage.addBinaryOption = function() return {} end
ADS_SettingsPage.addMultiTextOption = function() return {} end
ADS_SettingsPage.addButtonOption = function() return {} end
ADS_SettingsPage.addSectionHeader = function() end
local page = {
    getDescendantById = function() return nil end,
    settingsLayout = {
        getDescendantById = function() return nil end,
        invalidateLayout = function() end
    }
}
ADS_SettingsPage:initializeSettingsPageControls(page)
equal(page.ads_exhaustSmoke, nil, "settings page omits the suspended smoke toggle")
equal(page.ads_smokeSettings, nil, "settings page omits the suspended smoke editor")
equal(type(page.ads_usedFluids), "table", "neighboring gameplay settings are still constructed")
print(string.format("ADS_SmokeSettingsTest: %d checks passed", checks))
