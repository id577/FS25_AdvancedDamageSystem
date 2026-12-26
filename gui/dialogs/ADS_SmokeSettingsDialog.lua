-- ==========================================================
--                      SMOKE SETTINGS DIALOG
-- ==========================================================
-- Edits the three shared smoke controls as one settings-page change. Closing
-- without Apply discards edits; Reset restores only these smoke parameters.
-- Apply returns only edited controls so an incoming server update survives.
ADS_SmokeSettingsDialog = ADS_SmokeSettingsDialog or {}
local M = ADS_SmokeSettingsDialog
local dialogMt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory

local SETTING_KEYS = {"LIFESPAN", "SIZE", "RATE"}
local OPTION_IDS = {LIFESPAN = "lifespanOption", SIZE = "sizeOption", RATE = "rateOption"}

-- ==========================================================
--                         LIFECYCLE
-- ==========================================================

function M.new(target, customMt)
    local self = MessageDialog.new(target, customMt or dialogMt)
    self.values = {}
    return self
end

function M.register()
    local dialog = M.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_SmokeSettingsDialog.xml", "ADS_SmokeSettingsDialog", dialog)
    M.INSTANCE = dialog
end

function M.show(values, callback)
    -- MessageDialog.INSTANCE is inherited; only our own controller can expose
    -- the smoke controls and edit state created by this dialog's constructor.
    if rawget(M, "INSTANCE") == nil then M.register() end
    local dialog = M.INSTANCE
    dialog.callback = callback
    dialog.initialValues = {}
    for _, key in ipairs(SETTING_KEYS) do
        dialog.values[key] = ADS_Config.normalizeExhaustSmokeSetting(key, values[key])
        dialog.initialValues[key] = dialog.values[key]
    end
    dialog:updateContent()
    g_gui:showDialog("ADS_SmokeSettingsDialog")
end

function M:onOpen()
    M:superClass().onOpen(self)
end

function M:onClose()
    self.callback = nil
    self.initialValues = nil
    self.values = {}
    M:superClass().onClose(self)
end

-- ==========================================================
--                         PRESENTATION
-- ==========================================================

function M:updateContent()
    local definitions = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.TUNING
    for _, key in ipairs(SETTING_KEYS) do
        local definition = definitions[key]
        local count = math.floor((definition.max - definition.min) / definition.step + 0.5)
        local texts = {}
        for index = 0, count do
            local value = ADS_Config.normalizeExhaustSmokeSetting(key, definition.min + index * definition.step)
            texts[index + 1] = key == "LIFESPAN"
                and string.format(g_i18n:getText("ads_smokeSettings_seconds"), value)
                or string.format("%.0f%%", value * 100)
        end
        local option = self[OPTION_IDS[key]]
        option:setTexts(texts)
        option:setState(math.floor((self.values[key] - definition.min) / definition.step + 0.5) + 1)
    end
end

local function setOption(self, key, state)
    local definition = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.TUNING[key]
    if type(state) ~= "number" or state % 1 ~= 0 then return end
    local count = math.floor((definition.max - definition.min) / definition.step + 0.5) + 1
    if state < 1 or state > count then return end
    self.values[key] = ADS_Config.normalizeExhaustSmokeSetting(key, definition.min + (state - 1) * definition.step)
end

-- ==========================================================
--                         CALLBACKS
-- ==========================================================

function M:onClickLifespan(state)
    setOption(self, "LIFESPAN", state)
end

function M:onClickSize(state)
    setOption(self, "SIZE", state)
end

function M:onClickRate(state)
    setOption(self, "RATE", state)
end

function M:onClickReset()
    self.initialValues = {}
    for _, key in ipairs(SETTING_KEYS) do
        self.values[key] = ADS_Config.getDefaultSettingValue("VEHICLE_PERFORMANCE.EXHAUST_SMOKE." .. key)
    end
    self:updateContent()
end

function M:onClickApply()
    if self.callback ~= nil then
        local changes = {}
        for _, key in ipairs(SETTING_KEYS) do
            if self.values[key] ~= self.initialValues[key] then changes[key] = self.values[key] end
        end
        if next(changes) ~= nil then self.callback(changes) end
    end
    self:close()
end

function M:onClickBack()
    self:close()
end
