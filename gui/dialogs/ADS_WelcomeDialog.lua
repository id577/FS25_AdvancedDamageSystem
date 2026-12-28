-- ==========================================================
--                        WELCOME DIALOG
-- ==========================================================
-- Collects wear, breakdown frequency, optional manual start and tutorial preferences.
-- First setup starts on Standard. The caller keeps the actual loaded settings
-- for comparison on confirmation. Personal greetings show the current values.
-- Dedicated admin offers explain the shared scope and keep an ID for revocation.
-- Back navigates out of the guide and manual settings, then confirms on the main page.
ADS_WelcomeDialog = ADS_WelcomeDialog or {}
local M = ADS_WelcomeDialog
local dialogMt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory

local DIALOG_NAME = "ADS_WelcomeDialog"
local ICON_DIRECTORY = "images/icons/mod/welcome_"
local PRESET_ICONS = {"slow", "standard", "fast"}
local FREQUENCY_LABELS = {"frequency_minimal", "frequency_rare", "frequency_normal", "frequency_frequent"}
local STATIC_ICONS = {
    guideButtonIcon = "book",
    guideIcon = "book",
    initializeIcon = "clock",
    lifespanIcon = "gear",
    consumablesIcon = "oil",
    stressIcon = "wrench",
    tipsCheck = "check",
    guideInspectIcon = "eye",
    guideLoadIcon = "gear",
    guideOilIcon = "oil",
    guideFieldIcon = "wrench",
    guideWorkshopIcon = "workshop"
}
local GUIDE_ACTIONS = {
    {action = "ADS_FIELD_INSPECTION", textId = "guideInspectText", glyphId = "guideInspectGlyph",
        textKey = "guide_inspect_text"},
    {action = "ADS_TOGGLE_SERVICE_POINTS", textId = "guideFieldText", glyphId = "guideFieldGlyph",
        textKey = "guide_field_text"}
}

local ACCENT = {0.411, 0.610, 0.036, 1}
local FOREGROUND = {0.942, 0.942, 0.924, 1}
local PRESET_BORDER = {0.082, 0.083, 0.079, 1}

-- ==========================================================
--                           FORMATS
-- ==========================================================

local function text(key)
    return g_i18n:getText("ads_welcome_" .. key)
end

local function decimalPlaces(value)
    if math.abs(value - math.floor(value + 0.5)) < 0.0001 then return 0 end
    local tenths = value * 10
    return math.abs(tenths - math.floor(tenths + 0.5)) < 0.0001 and 1 or 2
end

local function formatHours(value)
    local decimals = decimalPlaces(value)
    return g_i18n:formatNumber(value, decimals) .. " " .. g_i18n:getText("ads_ws_hours_unit")
end

local function formatWear(value)
    local percentage = value * 100
    return g_i18n:formatNumber(percentage, decimalPlaces(percentage)) .. " %"
end

local function formatServiceHours(multiplier)
    return formatHours(ADS_Config.getConsumablesWearIntervalHours(multiplier))
end

local function findValueIndex(values, target)
    for index, value in ipairs(values) do
        if math.abs(value - target) < 0.000001 then
            return index
        end
    end
    return nil
end

local function formatFrequency(value)
    local index = findValueIndex(ADS_Config.WELCOME.STRESS_MULTIPLIERS, value)
    return text(FREQUENCY_LABELS[index] or "frequency_custom")
end

local function getSelectedPreset(self)
    for index, preset in ipairs(ADS_Config.WELCOME.PRESETS) do
        if self.vehicleLifespan == preset.vehicleLifespan
            and self.consumablesWearMultiplier == preset.consumablesWearMultiplier then
            return index
        end
    end
    return nil
end

local function setOptionValues(option, sourceValues, currentValue, formatValue)
    local values = {}
    local texts = {}
    for index, value in ipairs(sourceValues) do
        values[index] = value
    end

    -- Keep imported or host-provided values visible even between menu steps.
    local state = findValueIndex(values, currentValue)
    if state == nil then
        state = #values + 1
        for index, value in ipairs(values) do
            if value > currentValue then
                state = index
                break
            end
        end
        table.insert(values, state, currentValue)
    end

    for index, value in ipairs(values) do
        texts[index] = formatValue(value)
    end
    option:setTexts(texts)
    return values
end

-- ==========================================================
--                          LIFECYCLE
-- ==========================================================

function M.new(target, customMt)
    local self = MessageDialog.new(target, customMt or dialogMt)
    self.disableOpenSound = true
    return self
end

function M.register()
    local dialog = M.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_WelcomeDialog.xml", DIALOG_NAME, dialog)
    M.INSTANCE = dialog
end

-- An unavailable GUI must not consume the local welcome tip.
function M.show(callback, callbackTarget, options)
    if g_gui == nil or g_gui.showDialog == nil then return false end

    -- MessageDialog.INSTANCE can be inherited before ADS registers its GUI.
    if rawget(M, "INSTANCE") == nil then M.register() end
    local dialog = M.INSTANCE
    if dialog.isOpen then return false end

    options = options or {}
    dialog.callback = callback
    dialog.callbackTarget = callbackTarget
    dialog.canConfigure = options.canConfigure == true
    dialog.adminOfferId = options.adminOfferId
    local wear = dialog.canConfigure and ADS_Config.WELCOME.PRESETS[ADS_Config.WELCOME.DEFAULT_PRESET_INDEX] or options
    dialog.vehicleLifespan = wear.vehicleLifespan or ADS_Config.COMPONENTS.VEHICLE_LIFESPAN
    dialog.consumablesWearMultiplier = wear.consumablesWearMultiplier or ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER
    dialog.systemStressGlobalMultiplier = options.systemStressGlobalMultiplier or ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER
    dialog.offerManualStart = dialog.canConfigure and options.offerManualStart == true
    dialog.disableAutostart = false
    dialog.initialTipsEnabled = options.tipsEnabled ~= false
    dialog.tipsEnabled = dialog.initialTipsEnabled
    dialog.confirmedSettings = nil
    dialog.isGuideOpen = false
    dialog.isManualOpen = false

    local dialogElement = g_gui:showDialog(DIALOG_NAME)
    local shown = dialogElement ~= nil and dialogElement ~= false
    if not shown then
        dialog.callback = nil
        dialog.callbackTarget = nil
    end
    return shown
end

-- Keep the compact layout when manual starting is already enabled. The
-- footer stays fixed and both pages share one height while the dialog is open.
function M:updateLayout()
    if self.baseLayout == nil then
        self.baseLayout = {
            height = self.dialogElement.size[2],
            frame = self.dialogFrame.size[2],
            surface = self.dialogSurface.size[2],
            guideY = self.guidePane.position[2]
        }
    end
    local base = self.baseLayout
    local extra = self.offerManualStart and self.autostartPane.size[2] or 0
    self.dialogElement:setSize(nil, base.height + extra)
    self.dialogFrame:setSize(nil, base.frame + extra)
    self.dialogSurface:setSize(nil, base.surface + extra)
    self.settingsPane:setPosition(nil, extra)
    self.guidePane:setPosition(nil, base.guideY + extra * 0.5)
end

function M:onOpen()
    M:superClass().onOpen(self)
    self:updateLayout()
    if not self.texturesLoaded then
        self.headerImage:setImageFilename(modDirectory .. "images/pictures/backgrounds/ads_welcome.dds")
        for id, filename in pairs(STATIC_ICONS) do
            self[id]:setImageFilename(modDirectory .. ICON_DIRECTORY .. filename .. ".dds")
        end
        for index, filename in ipairs(PRESET_ICONS) do
            self["presetIcon" .. index]:setImageFilename(modDirectory .. ICON_DIRECTORY .. filename .. ".dds")
            self["presetCheck" .. index]:setImageFilename(modDirectory .. ICON_DIRECTORY .. "check.dds")
        end
        self.manualButton:setImageFilename(nil, modDirectory .. ICON_DIRECTORY .. "sliders.dds")
        self.guideButtonIcon:setImageColor(nil, unpack(ACCENT))
        self.guideIcon:setImageColor(nil, unpack(ACCENT))
        self.texturesLoaded = true
    end

    if self.canConfigure then
        self.initializeNote:setText(self.adminOfferId ~= nil
            and string.format(text("initialize_admin"), ADS_Config.WELCOME.RUNTIME_GRACE_MINUTES) or text("initialize"))
        ADS_SettingsPage:generateAllSteps()
        local steps = ADS_SettingsPage.steps
        self.lifespanValues = setOptionValues(self.lifespanOption, steps.vehicleLifespan.values,
            self.vehicleLifespan, formatHours)
        self.wearValues = setOptionValues(self.consumablesOption, steps.consumablesWear.values,
            self.consumablesWearMultiplier, formatWear)
        self.stressValues = setOptionValues(self.stressOption, ADS_Config.WELCOME.STRESS_MULTIPLIERS,
            self.systemStressGlobalMultiplier, formatFrequency)
        if self.offerManualStart then
            self.autostartOption:setTexts({g_i18n:getText("ads_ws_option_no"), g_i18n:getText("ads_ws_option_yes")})
            self.autostartOption:setState(1)
        end

        for index, preset in ipairs(ADS_Config.WELCOME.PRESETS) do
            self["presetService" .. index]:setText(string.format(text("service"),
                formatServiceHours(preset.consumablesWearMultiplier)))
            self["presetLifespan" .. index]:setText(string.format(text("lifespan"), formatHours(preset.vehicleLifespan)))
        end
    end

    self:updateView()
    FocusManager:setFocus(self.startButton)
    g_messageCenter:subscribe(MessageType.INPUT_MODE_CHANGED, self.onInputModeChanged, self)
end

function M:onClose()
    local callback, callbackTarget = self.callback, self.callbackTarget
    local settings = self.confirmedSettings
    local tipsEnabled = self.initialTipsEnabled
    if settings ~= nil then
        tipsEnabled = self.tipsEnabled
    end

    self.callback = nil
    self.callbackTarget = nil
    self.confirmedSettings = nil
    self.lifespanValues = nil
    self.wearValues = nil
    self.stressValues = nil
    if g_messageCenter ~= nil and MessageType ~= nil then
        g_messageCenter:unsubscribe(MessageType.INPUT_MODE_CHANGED, self)
    end
    M:superClass().onClose(self)

    if callback ~= nil then
        if callbackTarget ~= nil then
            callback(callbackTarget, not tipsEnabled, settings)
        else
            callback(not tipsEnabled, settings)
        end
    end
end

-- ==========================================================
--                         PRESENTATION
-- ==========================================================

function M:updateValues()
    if self.canConfigure then
        local selectedIndex = getSelectedPreset(self)
        for index in ipairs(ADS_Config.WELCOME.PRESETS) do
            local selected = selectedIndex == index
            local color = selected and ACCENT or FOREGROUND
            self["preset" .. index]:setSelected(selected, true)
            self["presetBorder" .. index].color = selected and ACCENT or PRESET_BORDER
            self["presetSurface" .. index]:setSelected(selected)
            self["presetTitle" .. index]:setTextColor(unpack(color))
            self["presetIcon" .. index]:setImageColor(nil, unpack(color))
            self["presetCheck" .. index]:setVisible(selected)
        end

        self.lifespanOption:setState(findValueIndex(self.lifespanValues, self.vehicleLifespan))
        self.consumablesOption:setState(findValueIndex(self.wearValues, self.consumablesWearMultiplier))
        self.stressOption:setState(findValueIndex(self.stressValues, self.systemStressGlobalMultiplier))
    else
        self.lifespanCurrent:setText(formatHours(self.vehicleLifespan))
        self.consumablesCurrent:setText(formatWear(self.consumablesWearMultiplier))
        self.stressCurrent:setText(formatFrequency(self.systemStressGlobalMultiplier))
    end

    local serviceHours = formatServiceHours(self.consumablesWearMultiplier)
    self.consumablesDetail:setText(string.format(text("service_detail"), serviceHours))
    self.guideOilText:setText(string.format(text("guide_oil_text"), serviceHours))
end

function M:updateView()
    local showPresets = self.canConfigure and not self.isManualOpen
    self.settingsPane:setVisible(not self.isGuideOpen)
    self.autostartPane:setVisible(self.offerManualStart and not self.isGuideOpen)
    self.guidePane:setVisible(self.isGuideOpen)
    self.presetPane:setVisible(showPresets)
    self.manualPane:setVisible(not showPresets)
    self.initializeNote:setVisible(self.canConfigure)
    self.manualButton:setVisible(self.canConfigure)
    self.lifespanOption:setVisible(self.canConfigure)
    self.consumablesOption:setVisible(self.canConfigure)
    self.stressOption:setVisible(self.canConfigure)
    self.lifespanCurrent:setVisible(not self.canConfigure)
    self.consumablesCurrent:setVisible(not self.canConfigure)
    self.stressCurrent:setVisible(not self.canConfigure)
    self.tipsButton:setVisible(not self.isGuideOpen)
    self.returnButton:setVisible(self.isGuideOpen)
    self:updateTips()

    local caption = self.canConfigure and (self.isManualOpen and "manual_title" or "wear_title") or "current_title"
    self.settingsCaption:setText(text(caption))
    self.manualButton:setText(text(self.isManualOpen and "presets" or "manual"))
    self:updateValues()
end

function M:updateTips()
    self.tipsButton:setSelected(self.tipsEnabled)
    self.tipsCheck:setVisible(self.tipsEnabled)
end

function M:onInputModeChanged()
    if not self.isGuideOpen then return end
    for _, entry in ipairs(GUIDE_ACTIONS) do
        local binding = g_inputDisplayManager ~= nil
            and g_inputDisplayManager:getControllerSymbolOverlays(entry.action, nil, "")
        local label = g_i18n:getText("input_" .. entry.action)
        local glyph = self[entry.glyphId]
        local keys = binding and binding.keys
        local hasKeys = keys and #keys > 0
        if hasKeys then
            label = table.concat(keys, " + ")
        end
        if glyph ~= nil then
            local showGlyph = not hasKeys and binding and binding.buttons ~= nil and #binding.buttons > 0
            if showGlyph then glyph:setActions({entry.action}) end
            glyph:setVisible(showGlyph == true)
        end
        self[entry.textId]:setText(string.format(text(entry.textKey), label))
    end
end

-- ==========================================================
--                          CALLBACKS
-- ==========================================================

function M:onClickGuide()
    self.isGuideOpen = true
    self:updateView()
    self:onInputModeChanged()
    FocusManager:setFocus(self.returnButton)
end

function M:onClickReturn()
    self.isGuideOpen = false
    self:updateView()
    FocusManager:setFocus(self.guideButton)
end

function M:onClickManual()
    if not self.canConfigure then return end
    self.isManualOpen = not self.isManualOpen
    self:updateView()
end

function M:onClickPreset(element)
    if not self.canConfigure then return end
    local preset = ADS_Config.WELCOME.PRESETS[tonumber(element.name)]
    if preset == nil then return end
    self.vehicleLifespan = preset.vehicleLifespan
    self.consumablesWearMultiplier = preset.consumablesWearMultiplier
    self:updateValues()
end

function M:onClickLifespan(state)
    if not self.canConfigure then return end
    local value = self.lifespanValues[state]
    if value == nil then return end
    self.vehicleLifespan = value
    self:updateValues()
end

function M:onClickConsumables(state)
    if not self.canConfigure then return end
    local value = self.wearValues[state]
    if value == nil then return end
    self.consumablesWearMultiplier = value
    self:updateValues()
end

function M:onClickStress(state)
    if not self.canConfigure then return end
    local value = self.stressValues[state]
    if value ~= nil then self.systemStressGlobalMultiplier = value end
end

function M:onClickAutostart(state)
    self.disableAutostart = self.offerManualStart and state == 2
end

function M:onClickTips()
    self.tipsEnabled = not self.tipsEnabled
    self:updateTips()
end

function M:onClickStart()
    self.confirmedSettings = {
        vehicleLifespan = self.vehicleLifespan,
        consumablesWearMultiplier = self.consumablesWearMultiplier,
        systemStressGlobalMultiplier = self.systemStressGlobalMultiplier,
        disableAutostart = self.disableAutostart
    }
    self:close()
end

function M:onClickBack(forceBack, usedMenuButton)
    if self.isGuideOpen then
        self:onClickReturn()
        return false
    end
    if self.isManualOpen then
        self:onClickManual()
        FocusManager:setFocus(self.manualButton)
        return false
    end
    -- Keep engine-driven dismissal separate from the player's Back action.
    if forceBack or usedMenuButton or self.isCloseAllowed == false then
        return M:superClass().onClickBack(self, forceBack, usedMenuButton)
    end
    self:onClickStart()
    return false
end
