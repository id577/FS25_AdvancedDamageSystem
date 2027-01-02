dofile("scripts/ADS_Units.lua")
-- Exercises production profile persistence and tutorial callbacks with an
-- in-memory XML filesystem. No game launch or multiplayer connection needed.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function copy(values)
    local result = {}
    for key, value in pairs(values or {}) do result[key] = value end
    return result
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
local files, failures, handles = {}, {}, {}
local profile, writes, warnings, opens, profileAccesses = "profileA/", 0, 0, 0, 0
local localPath = "profileA/modSettings/FS25_AdvancedDamageSystem/tutorialSettings.xml"
local legacyPath = "mapA/advancedDamageSystem.xml"
local root = "adsTutorialSettings"
Logging = {warning = function() warnings = warnings + 1 end}
local function fail(operation)
    if failures[operation] == "throw" then error("simulated " .. operation .. " failure") end
    return failures[operation]
end
getUserProfileAppPath = function() profileAccesses = profileAccesses + 1; fail("profile"); return profile end
createFolder = function() fail("folder") end
fileExists = function(path) fail("exists"); return files[path] ~= nil end
local function newHandle(path, data)
    local handle = {path = path, data = copy(data)}
    handles[#handles + 1] = handle
    return handle
end
loadXMLFile = function(_, path)
    opens = opens + 1
    if fail("load") == "zero" or files[path] == nil or files[path].invalid then return 0 end
    return newHandle(path, files[path])
end
createXMLFile = function(_, path)
    if fail("create") == "zero" then return 0 end
    return newHandle(path)
end
getXMLBool = function(handle, key)
    fail("read")
    local value = handle.data[key]
    if type(value) == "boolean" then return value end
end
getXMLFloat = function(handle, key)
    fail("read")
    local value = handle.data[key]
    if type(value) == "number" then return value end
end
setXMLBool = function(handle, key, value) fail("set"); handle.data[key] = value end
setXMLFloat = setXMLBool
saveXMLFile = function(handle)
    if fail("save") == "false" then return false end
    files[handle.path] = copy(handle.data)
    writes = writes + 1
    -- The game's legacy XML API can return no value on success.
end
delete = function(handle) handle.closed = true end

local function mission(multiplayer, client, directory)
    g_currentMission = {
        hud = {isVisible = true},
        missionDynamicInfo = {isMultiplayer = multiplayer},
        missionInfo = {savegameDirectory = directory or "mapA"},
        getIsClient = function() return client end,
        getIsServer = function() return not multiplayer or not client end
    }
end
local function fresh(multiplayer, client)
    files, failures, handles = {}, {}, {}
    profile, writes, warnings, opens, profileAccesses = "profileA/", 0, 0, 0, 0
    mission(multiplayer == true, client ~= false)
    dofile("scripts/ADS_Config.lua")
end
local function value(messageId) return files[localPath][root .. ".messages." .. messageId] end

-- Migrate only the first local singleplayer save, including a false mode.
fresh()
files[legacyPath] = {
    ["advancedDamageSystem.VER"] = 137,
    ["advancedDamageSystem.TUTORIAL_MODE"] = false,
    ["advancedDamageSystem.tutorialMessages.WELCOME"] = true,
    ["advancedDamageSystem.tutorialMessages.LUGGING"] = true
}
equal(ADS_Config.loadTutorialSettings(), true, "load migrated settings")
equal(ADS_Config.TUTORIAL.MODE, false, "migrate disabled mode")
equal(value("WELCOME"), true, "migrate welcome")
equal(value("LUGGING"), true, "migrate last message")
equal(value("LOW_FUEL"), false, "missing legacy message uses default")
equal(ADS_Config.getDefaultSettingValue("TUTORIAL.MODE"), true, "retain shipped mode for reset")
local firstWrites, firstOpens = writes, opens
ADS_Config.loadTutorialSettings()
ADS_Config.saveTutorialSettings()
equal(writes, firstWrites, "no repeated write without changes")
equal(opens, firstOpens, "load once per session")

-- Every registered bool round-trips, and public table identity remains stable.
local expected, index = {}, 0
local messages = ADS_Config.TUTORIAL.MESSAGES
for messageId in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do
    index = index + 1
    expected[messageId] = index % 2 == 0
    messages[messageId] = expected[messageId]
end
equal(index, 75, "all current messages covered")
equal(ADS_Config.saveTutorialSettings(), true, "save all message values")
ADS_Config.unloadTutorialSettings()
mission(false, true, "mapB")
files["mapB/advancedDamageSystem.xml"] = {
    ["advancedDamageSystem.VER"] = 137,
    ["advancedDamageSystem.TUTORIAL_MODE"] = true,
    ["advancedDamageSystem.tutorialMessages.WELCOME"] = false
}
ADS_Config.loadTutorialSettings()
equal(ADS_Config.TUTORIAL.MESSAGES, messages, "preserve public message table")
for messageId, shown in pairs(expected) do equal(messages[messageId], shown, "round-trip " .. messageId) end
equal(ADS_Config.TUTORIAL.MODE, false, "local mode wins on another map")
ADS_Config.loadFromXMLFile()
equal(ADS_Config.TUTORIAL.MODE, false, "general settings cannot overwrite local mode")
for messageId, shown in pairs(expected) do equal(messages[messageId], shown, "general reload preserves " .. messageId) end

-- A dedicated server never accesses a personal profile. MP never imports a save.
fresh(true, false)
equal(ADS_Config.loadTutorialSettings(), false, "dedicated server skips load")
equal(ADS_Config.saveTutorialSettings(), false, "dedicated server skips save")
equal(profileAccesses, 0, "no server profile access")
equal(writes, 0, "no dedicated server write")
fresh(true)
files[legacyPath] = {["advancedDamageSystem.VER"] = 137, ["advancedDamageSystem.TUTORIAL_MODE"] = false}
ADS_Config.loadTutorialSettings()
equal(ADS_Config.TUTORIAL.MODE, true, "MP uses local defaults instead of server history")
equal(opens, 0, "MP does not read savegame for tutorial")
ADS_Config.setTutorialMode(false)
ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL = true
ADS_Config.saveTutorialSettings()
ADS_Config.unloadTutorialSettings()
profile = "profileB/"
ADS_Config.loadTutorialSettings()
equal(ADS_Config.TUTORIAL.MODE, true, "second client has independent mode")
equal(ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL, false, "second client has independent history")
ADS_Config.unloadTutorialSettings()
profile = "profileA/"
ADS_Config.loadTutorialSettings()
equal(ADS_Config.TUTORIAL.MODE, false, "first client retains mode")
equal(ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL, true, "first client retains history")

-- Wait for singleplayer mission information before creating the profile file.
fresh()
g_currentMission.missionInfo = {}
equal(ADS_Config.loadTutorialSettings(), false, "defer missing savegame path")
equal(writes, 0, "do not write provisional defaults")
g_currentMission.missionInfo.savegameDirectory = "mapA"
g_currentMission.missionDynamicInfo.isMultiplayer = nil
equal(ADS_Config.loadTutorialSettings(), false, "wait until mission mode is known")
equal(writes, 0, "unknown mission mode cannot import or save history")
g_currentMission.missionDynamicInfo.isMultiplayer = false
equal(ADS_Config.loadTutorialSettings(), true, "retry after mission info arrives")

-- Malformed files and missing/unknown fields cannot import another map's progress.
for _, document in ipairs({
    {invalid = true}, {}, {[root .. ".version"] = 99},
    {[root .. ".version"] = 1, [root .. ".mode"] = "invalid", [root .. ".messages.LOW_FUEL"] = "invalid"}
}) do
    fresh()
    files[localPath] = document
    files[legacyPath] = {["advancedDamageSystem.VER"] = 137, ["advancedDamageSystem.TUTORIAL_MODE"] = false}
    equal(ADS_Config.loadTutorialSettings(), true, "invalid local file still permits play")
    equal(ADS_Config.TUTORIAL.MODE, true, "invalid local mode defaults")
    equal(ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL, false, "invalid message defaults")
end
fresh()
files[localPath] = {[root .. ".version"] = 1, [root .. ".mode"] = false,
    [root .. ".messages.WELCOME"] = true, [root .. ".messages.REMOVED_TIP"] = true}
ADS_Config.loadTutorialSettings()
equal(ADS_Config.TUTORIAL.MODE, false, "partial file preserves explicit false")
equal(ADS_Config.TUTORIAL.MESSAGES.WELCOME, true, "partial file preserves known message")
equal(ADS_Config.TUTORIAL.MESSAGES.LUGGING, false, "new/missing tip defaults")
equal(ADS_Config.TUTORIAL.MESSAGES.EQUIPMENT_MOUNTING, false, "existing profiles get the new wrench tip")
equal(ADS_Config.TUTORIAL.MESSAGES.REMOVED_TIP, nil, "ignore unknown message")
ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL = true
ADS_Config.TUTORIAL.MESSAGES.EQUIPMENT_MOUNTING = true
ADS_Config.saveTutorialSettings()
equal(value("EQUIPMENT_MOUNTING"), true, "learned wrench tip saved locally")
ADS_Config.resetTutorialMessages()
equal(value("EQUIPMENT_MOUNTING"), false, "reset includes the wrench tip")
equal(value("LOW_FUEL"), false, "reset saved immediately")
equal(value("WELCOME"), true, "reset preserves welcome")

-- Profiles with either former hint learned do not get a duplicate.
for _, id in ipairs({"EQUIPMENT_INSTALLATION", "EQUIPMENT_DISMANTLING"}) do
    fresh()
    files[localPath] = {[root .. ".version"] = 1, [root .. ".messages." .. id] = true}
    ADS_Config.loadTutorialSettings()
    equal(ADS_Config.TUTORIAL.MESSAGES.EQUIPMENT_MOUNTING, true, "carry over " .. id)
    ADS_Config.resetTutorialMessages()
    equal(value("EQUIPMENT_MOUNTING"), false, "shared hint reset")
    equal(value(id), nil, "retired key removed on save")
    ADS_Config.unloadTutorialSettings()
    ADS_Config.loadTutorialSettings()
    equal(ADS_Config.TUTORIAL.MESSAGES.EQUIPMENT_MOUNTING, false, "reset survives reload")
end

-- Read/write errors are isolated; failed writes remain retryable and log once.
for _, operation in ipairs({"load", "read", "exists", "profile"}) do
    fresh()
    files[localPath] = {[root .. ".version"] = 1, [root .. ".mode"] = false}
    failures[operation] = "throw"
    equal(ADS_Config.loadTutorialSettings(), true, "read error permits play: " .. operation)
    equal(ADS_Config.TUTORIAL.MODE, true, "read error uses defaults: " .. operation)
    equal(warnings, 1, "read error logged once: " .. operation)
end
for _, scenario in ipairs({{"folder", "throw"}, {"create", "zero"}, {"create", "throw"},
    {"set", "throw"}, {"save", "false"}, {"save", "throw"}, {"exists", "throw"}}) do
    fresh()
    ADS_Config.loadTutorialSettings()
    failures[scenario[1]] = scenario[2]
    equal(ADS_Config.setTutorialMode(false), false, "write failure reported: " .. scenario[1])
    equal(ADS_Config.TUTORIAL.MODE, false, "write failure keeps preference in memory")
    equal(ADS_Config.saveTutorialSettings(), false, "write failure still retryable")
    equal(warnings, 1, "write errors logged once")
    failures = {}
    equal(ADS_Config.saveTutorialSettings(), true, "later event can retry")
    equal(files[localPath][root .. ".mode"], false, "retry preserves preference")
    for _, handle in ipairs(handles) do equal(handle.closed, true, "XML handle released") end
end

-- Tutorial display/disable callbacks persist without waiting for a savegame save.
fresh()
ADS_Config.loadTutorialSettings()
addModEventListener = function() end
g_gui = {getIsGuiVisible = function() return false end}
g_i18n = {getText = function(_, key) return key end,
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end}
g_localPlayer = {getCurrentVehicle = function() return nil end}
local welcomeCallback, callbackTarget
ADS_WelcomeDialog = {show = function(callback, target) welcomeCallback, callbackTarget = callback, target; return true end}
ADS_Main = {hud = {notificationPanel = {}, setNotification = function() return true end}}
ADS_Hud = {showNotification = function() return true end}
dofile("scripts/ADS_Tutorial.lua")
ADS_Tutorial:loadMap()
ADS_Tutorial:update(1000)
equal(value("WELCOME"), true, "welcome persisted on display")
welcomeCallback(callbackTarget, true)
equal(files[localPath][root .. ".mode"], false, "welcome disable persisted")
ADS_Config.setTutorialMode(true)
for key in pairs(ADS_Config.TUTORIAL.MESSAGES) do ADS_Config.TUTORIAL.MESSAGES[key] = true end
ADS_Config.TUTORIAL.MESSAGES.PART_TIERS = false
equal(ADS_Tutorial:showByTheWayTip(), false, "direct tip cannot bypass startup delay")
ADS_Tutorial.messageDowntime = 0
equal(ADS_Tutorial:showByTheWayTip(), true, "show sole unlearned general tip")
equal(value("PART_TIERS"), true, "general tip persisted on display")
local shownWrites = writes
ADS_Tutorial:update(1000)
ADS_Tutorial:update(1000)
equal(writes, shownWrites, "updates do not write every frame")

-- Exercise the real settings schema and page with mock widgets/transports.
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
streamWriteBool = function(stream, v) stream[#stream + 1] = {kind = "bool", value = v} end
streamWriteFloat32 = function(stream, v) stream[#stream + 1] = {kind = "float", value = v} end
local function readStreamValue(stream, kind)
    stream.index = (stream.index or 0) + 1
    equal(stream[stream.index].kind, kind, "settings stream type symmetry")
    return stream[stream.index].value
end
streamReadBool = function(stream) return readStreamValue(stream, "bool") end
streamReadFloat32 = function(stream) return readStreamValue(stream, "float") end
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
dofile("gui/pages/ADS_SettingsPage.lua")
local pageModule = ADS_SettingsPage
ADS_InGameMenuFrame = {SUB_CATEGORY = {SETTINGS = 1}}
BinaryOptionElement = {STATE_RIGHT = 2}
local function widget()
    return {
        visible = true, disabled = false,
        setVisible = function(self, v) self.visible = v end,
        setDisabled = function(self, v) self.disabled = v end,
        setIsChecked = function(self, v) self.checked = v end,
        getIsChecked = function(self) return self.checked end,
        setTexts = function(self, texts) self.texts = texts end,
        setState = function(self, v) self.state = v end,
        getDescendantById = function() return nil end,
        invalidateLayout = function() end
    }
end
local sectionTitles, sectionStyles = {}, {}
local function sectionWidget(style)
    local control = widget()
    control.section = sectionTitles[#sectionTitles]
    control.style = style
    return control
end
pageModule.addBinaryOption = function(_, _, _, _, _, style) return sectionWidget(style) end
pageModule.addMultiTextOption = function(_, _, _, _, _, _, style) return sectionWidget(style) end
pageModule.addButtonOption = function(_, _, _, _, _, _, style) return sectionWidget(style) end
pageModule.addSectionHeader = function(_, _, title, style)
    sectionTitles[#sectionTitles + 1] = title
    sectionStyles[title] = style
end
local settingsSends, lastEvent, hudSaves = 0, nil, 0
g_client = {getServerConnection = function()
    return {sendEvent = function(_, event) settingsSends = settingsSends + 1; lastEvent = event end}
end}
g_server = {broadcastEvent = function(_, event) settingsSends = settingsSends + 1; lastEvent = event end}
ADS_Config.saveHudSettings = function() hudSaves = hudSaves + 1 end
local confirmation
YesNoDialog = {show = function(callback) confirmation = callback end}
local function openPage(multiplayer, client, server, admin)
    sectionTitles, sectionStyles = {}, {}
    mission(multiplayer, client)
    g_currentMission.getIsServer = function() return server end
    g_currentMission.isMasterUser = admin
    pageModule.reset()
    local page = {
        settingsLayout = widget(), settingsSliderBox = widget(),
        settingsTooltipSeparator = widget(), noPermissionText = widget(),
        getCurrentSubCategory = function() return 1 end
    }
    pageModule:activateEmbeddedSettingsPage(page)
    return page
end
local personalControls = {
    ads_tutorialMode = true, ads_tutorialResetTips = true,
    ads_hudBrandedDashboards = true, ads_hudDashboard = true, ads_hudSpeedMeter = true, ads_hudBackgroundOpacity = true,
    ads_hudFuelUnit = true, ads_hudShowOdometer = true,
    ads_hudUnitSystem = true, ads_hudShowLightSymbols = true, ads_hudSoftFocusCone = true,
    ads_hudOperationWarnings = true, ads_hudFaultWarnings = true, ads_hudRestrictionWarnings = true
}
for _, role in ipairs({
    {"singleplayer", false, true, true, false, true},
    {"MP host", true, true, true, false, true},
    {"MP admin", true, true, false, true, true},
    {"MP player", true, true, false, false, false}
}) do
    local name = role[1]
    ADS_Config.setTutorialMode(true)
    local page = openPage(role[2], role[3], role[4], role[5])
    equal(page.ads_initSettingsMenuDone, true, name .. " initializes controls")
    equal(page.settingsLayout.visible, true, name .. " sees settings")
    equal(page.settingsSliderBox.visible, true, name .. " sees scrolling")
    equal(page.noPermissionText.visible, false, name .. " no permission overlay hidden")
    equal(page.ads_tutorialMode.checked, true, name .. " retains preference on opening")
    equal(page.ads_hudSpeedMeterOpacity, nil, name .. " uses a single HUD opacity control")
    equal(page.ads_hudSoftFocusCone.checked, true, name .. " enables soft focus by default")
    equal(page.ads_exhaustSmoke, nil, name .. " hides the suspended smoke toggle")
    equal(page.ads_smokeSettings, nil, name .. " hides the suspended smoke editor")
    equal(sectionTitles[1], "ads_settings_section_notifications", "tips and notifications come first")
    equal(#sectionTitles, 11, "settings sections")
    equal(sectionTitles[2], "ads_settings_section_hud", "personal HUD follows notifications")
    equal(next(sectionStyles), nil, "section titles have no icons")
    for _, key in ipairs({"ads_tutorialMode", "ads_tutorialResetTips", "ads_hudOperationWarnings",
        "ads_hudFaultWarnings", "ads_hudRestrictionWarnings", "ads_warningMessages"}) do
        equal(page[key].section, sectionTitles[1], name .. " groups " .. key)
        equal(page[key].style, personalControls[key] and "personal" or nil, name .. " icon for " .. key)
    end
    equal(page.ads_equipmentPower.section, "ads_settings_section_battery_alternator", "power with electricity")
    equal(page.ads_selfRepairDuration.section, "ads_settings_section_gameplay", "manual work with gameplay")
    equal(page.ads_ownWorkshopManagement.section, "ads_settings_section_own_workshop", "workshop management")
    equal(page.ads_debugMode.section, "ads_settings_section_performance", "debug with performance")
    equal(sectionTitles[11], "ads_settings_section_system", "system actions come last")
    for _, key in ipairs({"ads_resetSettings", "ads_reinitializeVehicles"}) do
        equal(page[key].section, sectionTitles[11], "system action " .. key)
        equal(page[key].style, "system", "distinct system button " .. key)
    end
    equal(page.ads_hudSoftFocusCone.section, "ads_settings_section_hud", "marker visibility stays with HUD")
    for key in pairs(personalControls) do
        local control = assert(page[key], "missing personal control: " .. key)
        equal(control.style, "personal", name .. " personal icon for " .. key)
        equal(control.visible, true, name .. " personal control visible: " .. key)
        equal(control.disabled, false, name .. " personal control enabled: " .. key)
    end
    if not role[6] then
        for key, control in pairs(page) do
            if key:match("^ads_") and type(control) == "table" and not personalControls[key] then
                equal(control.disabled, true, name .. " locks shared control: " .. key)
            end
        end
    else
        equal(page.ads_resetSettings.disabled, false, name .. " retains shared reset access")
        equal(page.ads_consumablesWear.disabled, false, name .. " retains shared edit access")
    end
    local sendsBefore, writesBefore = settingsSends, writes
    page.ads_tutorialMode.checked = false
    pageModule:onTutorialModeChanged(1, page.ads_tutorialMode)
    equal(ADS_Config.TUTORIAL.MODE, false, name .. " immediate local toggle")
    equal(files[localPath][root .. ".mode"], false, name .. " toggle saved to profile")
    equal(pageModule.pendingConfig.tutorialMode, false, name .. " pending mode stays current")
    equal(pageModule.ads_hasPendingSettingsChange, false, name .. " toggle leaves shared session clean")
    equal(writes, writesBefore + 1, name .. " only one profile write")
    pageModule:onFrameClose()
    equal(settingsSends, sendsBefore, name .. " close sends no shared event")
    equal(writes, writesBefore + 1, name .. " close saves no general settings")
end

local page = openPage(true, true, false, false)
ADS_Config.TUTORIAL.MESSAGES.WELCOME = true
ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL = true
ADS_Config.saveTutorialSettings()
local modeBefore, sendsBefore = ADS_Config.TUTORIAL.MODE, settingsSends
pageModule:onResetTutorialTipsClicked()
confirmation(false)
equal(value("LOW_FUEL"), true, "cancel leaves own tip history intact")
pageModule:onResetTutorialTipsClicked()
confirmation(true)
equal(value("LOW_FUEL"), false, "ordinary MP player resets own history immediately")
equal(value("WELCOME"), true, "reset preserves welcome history")
equal(ADS_Config.TUTORIAL.MODE, modeBefore, "history reset preserves mode")
equal(settingsSends, sendsBefore, "history reset sends no event")
equal(pageModule.ads_hasPendingSettingsChange, false, "history reset leaves shared session clean")
confirmation = nil
pageModule:onResetSettingsClicked()
equal(confirmation, nil, "ordinary player cannot open shared reset")
local caseIH = ADS_Config.DASHBOARD_INDEX.caseIH
local newHolland = ADS_Config.DASHBOARD_INDEX.newHolland
pageModule:onHudDashboardChanged(newHolland)
equal(hudSaves, 1, "ordinary MP player can choose a local dashboard")
pageModule:onHudBrandedDashboardsChanged(1)
equal(ADS_Config.HUD.BRANDED_DASHBOARDS, false, "ordinary MP player can disable local brand matching")
equal(hudSaves, 2, "brand selection saves only in the HUD profile")
pageModule:onHudSpeedMeterChanged(1)
equal(ADS_Config.HUD.CUSTOM_SPEED_METER, false, "speedometer can be disabled independently")
equal(ADS_Config.HUD.DASHBOARD, newHolland, "switching speedometer preserves the New Holland dashboard")
pageModule:onHudShowOdometerChanged(1)
equal(ADS_Config.HUD.SHOW_ODOMETER, false, "ordinary MP player can hide mileage locally")
pageModule:onHudSoftFocusConeChanged(1)
pageModule:onHudOperationWarningsChanged(1)
pageModule:onHudFaultWarningsChanged(2)
pageModule:onHudRestrictionWarningsChanged(1)
equal(ADS_Config.HUD.SOFT_FOCUS_CONE, false, "ordinary MP player can disable soft focus locally")
local valtraLights = ADS_Config.DASHBOARD_INDEX.valtra
pageModule:onHudShowLightSymbolsChanged(valtraLights)
pageModule:onHudSpeedMeterChanged(caseIH + 1)
pageModule:onHudBackgroundOpacityChanged(7)
pageModule:onHudFuelUnitChanged(2)
pageModule:onHudUnitSystemChanged(2)
equal(page.ads_hudFuelUnit.texts[1], "ads_unit_gal_hour", "hourly choice follows gallons")
equal(page.ads_hudFuelUnit.texts[2], "ads_hud_fuel_unit_mpg", "distance choice follows gallons")
equal(page.ads_hudDashboard.state, newHolland, "HUD refresh retains the New Holland dashboard")
equal(page.ads_hudSpeedMeter.state, caseIH + 1, "HUD refresh retains the Case IH dial")
equal(page.ads_hudShowOdometer.checked, false, "switching units keeps the odometer hidden")
equal(page.ads_hudSoftFocusCone.checked, false, "HUD refresh retains the disabled soft focus cone")
equal(page.ads_hudOperationWarnings.checked, false, "operation warnings disabled locally")
equal(page.ads_hudFaultWarnings.checked, true, "fault warnings remain enabled")
equal(page.ads_hudRestrictionWarnings.checked, false, "restriction warnings disabled locally")
equal(page.ads_hudShowLightSymbols.state, valtraLights, "HUD refresh retains the Valtra light strip")
equal(ADS_Config.HUD_LIGHT_STYLES[ADS_Config.HUD.LIGHT_SYMBOL_STYLE], ADS_Config.DASHBOARD_INDEX.valtra,
    "Valtra light strip is selected independently")
equal(page.ads_hudBackgroundOpacity.state, 7, "HUD refresh retains 30% transparency")
equal(page.ads_hudFuelUnit.state, 2, "system change retains distance mode")
pageModule:onHudUnitSystemChanged(1)
equal(page.ads_hudFuelUnit.texts[2], "ads_hud_fuel_unit_km_per_100l", "switching back restores metric")
equal(settingsSends, sendsBefore, "HUD preferences send no shared event")
equal(pageModule.ads_hasPendingSettingsChange, false, "local units leave the shared session clean")

-- A personal edit must not overwrite a server update received while the page is open.
openPage(true, true, false, true)
local newerWear = ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER + 0.25
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = newerWear
pageModule:onTutorialModeChanged(2, {getIsChecked = function() return true end})
pageModule:onFrameClose()
equal(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, newerWear, "personal toggle preserves incoming shared update")
equal(settingsSends, sendsBefore, "personal toggle with newer server config sends no event")

-- Only the server's reply applies shared edits. Personal values remain local.
openPage(true, true, false, true)
pageModule:onConsumablesWearChanged(1)
local selectedWear = pageModule.steps.consumablesWear.values[1]
equal(pageModule.ads_hasPendingSettingsChange, true, "shared change marks session dirty")
pageModule:onTutorialModeChanged(1, {getIsChecked = function() return false end})
equal(pageModule.ads_hasPendingSettingsChange, true, "personal toggle retains pending shared edit")
pageModule:onFrameClose()
equal(settingsSends, sendsBefore + 1, "admin shared edit sends one settings event")
equal(lastEvent.changes.consumablesWearMultiplier, selectedWear, "requested wear value")
equal(lastEvent.changes.tutorialMode, nil, "event carries no personal mode")
equal(lastEvent.changes.tutorialMessages, nil, "event carries no personal history")
equal(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, newerWear, "client waits for authoritative wear")
local accepted = ADS_SettingsSyncEvent.new()
accepted.consumablesWearMultiplier = selectedWear
accepted:run({getIsServer = function() return true end})
equal(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, selectedWear, "server-confirmed wear applied")
local currentWear = ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER
openPage(true, true, false, true)
pageModule:onConsumablesWearChanged(2)
g_currentMission.isMasterUser = false
pageModule:onFrameClose()
equal(settingsSends, sendsBefore + 1, "revoked admin cannot send pending shared edit")
equal(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, currentWear, "revoked admin cannot apply shared edit")

-- The existing admin reset also restores local preferences, without clearing tips.
openPage(true, true, false, true)
ADS_Config.setTutorialMode(false)
ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL = true
ADS_Config.saveTutorialSettings()
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = newerWear
pageModule:onResetSettingsClicked()
confirmation(false)
equal(ADS_Config.TUTORIAL.MODE, false, "cancel settings reset retains local mode")
pageModule:onResetSettingsClicked()
confirmation(true)
equal(ADS_Config.TUTORIAL.MODE, true, "admin settings reset restores personal default mode in MP")
equal(files[localPath][root .. ".mode"], true, "admin reset persists personal mode")
equal(value("LOW_FUEL"), true, "settings reset preserves learned tips")
equal(lastEvent.changes.consumablesWearMultiplier,
    ADS_Config.getDefaultSettingValue("MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER"), "admin reset requests shared default")
equal(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, newerWear, "shared reset awaits confirmation")
equal(settingsSends, sendsBefore + 2, "admin reset sends one shared event")
pageModule:onFrameClose()
equal(settingsSends, sendsBefore + 2, "closing after reset sends no duplicate event")
openPage(true, true, false, true)
pageModule:onResetSettingsClicked()
g_currentMission.isMasterUser = false
confirmation(true)
equal(settingsSends, sendsBefore + 2, "revoked admin cannot confirm settings reset")

-- A profile save error must not escape the UI callback or trigger a network write.
openPage(true, true, false, false)
failures.save = "throw"
pageModule:onTutorialModeChanged(1, {getIsChecked = function() return false end})
equal(ADS_Config.TUTORIAL.MODE, false, "UI save failure retains chosen mode in memory")
equal(settingsSends, sendsBefore + 2, "UI save failure sends no event")
failures = {}
equal(ADS_Config.saveTutorialSettings(), true, "UI save failure can be retried")
equal(files[localPath][root .. ".mode"], false, "UI retry persists chosen mode")

-- No profile/UI activity on a dedicated server or a delayed confirmation after unload.
local profileReadsBefore = profileAccesses
page = openPage(true, false, true, false)
equal(page.ads_initSettingsMenuDone, nil, "dedicated server skips controls")
equal(page.settingsLayout.visible, false, "dedicated server hides settings")
pageModule:onTutorialModeChanged(2)
pageModule:onResetTutorialTipsClicked()
equal(profileAccesses, profileReadsBefore, "dedicated callbacks never access profile")
openPage(true, true, false, false)
ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL = true
ADS_Config.saveTutorialSettings()
pageModule:onResetTutorialTipsClicked()
g_currentMission = nil
confirmation(true)
equal(value("LOW_FUEL"), true, "late reset after unload does nothing")
openPage(true, true, false, false)
pageModule:onResetTutorialTipsClicked()
mission(true, true)
confirmation(true)
equal(value("LOW_FUEL"), true, "old tip reset cannot affect another mission")
openPage(true, true, false, true)
ADS_Config.setTutorialMode(false)
pageModule:onResetSettingsClicked()
mission(true, true)
g_currentMission.isMasterUser = true
local sendsBeforeMapChange = settingsSends
confirmation(true)
equal(ADS_Config.TUTORIAL.MODE, false, "old settings reset cannot change new mission preference")
equal(settingsSends, sendsBeforeMapChange, "old settings reset sends no new mission event")

-- Applying/streaming general settings never overwrites local mode/history.
mission(false, true)
ADS_Config.setTutorialMode(false)
local config = ADS_SettingsSyncEvent.captureConfig()
config.tutorialMode = true
ADS_SettingsSyncEvent.applyConfigValues(config)
equal(ADS_Config.TUTORIAL.MODE, false, "schema apply ignores personal mode")
equal(ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL, true, "schema apply ignores personal history")
local event, stream = ADS_SettingsSyncEvent.new(), {}
event:writeStream(stream)
local decoded = ADS_SettingsSyncEvent.emptyNew()
decoded.run = function() end
decoded:readStream(stream)
equal(stream.index, #stream, "settings stream consumes exactly its written fields")
for key, v in pairs(ADS_SettingsSyncEvent.captureConfig()) do
    equal(decoded[key], v, "settings stream round-trip: " .. key)
end
equal(decoded.tutorialMode, nil, "stream excludes personal mode")
ADS_Config.saveToXMLFile()
for _, path in ipairs({legacyPath, ADS_Config.getSharedSettingsFilePath()}) do
    equal(files[path]["advancedDamageSystem.TUTORIAL_MODE"], nil, "general file omits mode")
    for messageId in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do
        equal(files[path]["advancedDamageSystem.tutorialMessages." .. messageId], nil,
            "general file omits message " .. messageId)
    end
end

print(string.format("ADS tutorial settings: %d assertions passed", assertions))
