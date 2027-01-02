local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function assertConfig(actual, expected, message)
    for key, value in pairs(expected) do
        assertEqual(actual[key], value, message .. "." .. key)
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
Class = function(class) return { __index = class } end
Event = { new = function(mt) return setmetatable({}, mt) end }
InitEventClass = function() end
streamWriteBool = function(stream, value)
    table.insert(stream, { valueType = "bool", value = value })
end
streamWriteFloat32 = function(stream, value)
    table.insert(stream, { valueType = "float", value = value })
end
local function readStreamValue(stream, valueType)
    stream.index = (stream.index or 0) + 1
    assertEqual(stream[stream.index].valueType, valueType, "stream read/write types match")
    return stream[stream.index].value
end
streamReadBool = function(stream) return readStreamValue(stream, "bool") end
streamReadFloat32 = function(stream) return readStreamValue(stream, "float") end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
dofile("gui/pages/ADS_SettingsPage.lua")
local defaults = ADS_SettingsSyncEvent.captureConfig()
local saveHudSettings = ADS_Config.saveHudSettings
assertEqual(defaults.lubricationDryingSpeed, 1, "grease drying participates in 100 percent defaults")
assertEqual(defaults.exhaustSmokeEnabled, true, "smoke toggle participates in enabled defaults")
assertEqual(defaults.exhaustSmokeSize, 1.2, "smoke size participates in 120 percent defaults")
assertEqual(defaults.manualDrainEnabled, true, "manual draining participates in enabled defaults")
local tutorialDefault = ADS_Config.TUTORIAL.MODE
local tutorialSaves = 0
ADS_Config.saveTutorialSettings = function() tutorialSaves = tutorialSaves + 1; return true end
local configSaves, hudSaves, broadcasts, batteryRescales, hudRefreshes = 0, 0, 0, 0, 0
local savedConfig, savedHud, lastEvent, confirmation
local isServer, isMasterUser = true, true
g_currentMission = {
    missionDynamicInfo = { isMultiplayer = false },
    getIsClient = function() return true end,
    getIsServer = function() return isServer end,
    isMasterUser = true,
    userManager = {
        getUserIdByConnection = function() return 1 end,
        getUserByUserId = function()
            return { getIsMasterUser = function() return isMasterUser end }
        end
    }
}
g_i18n = {
    getText = function(_, key) return key end,
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end
}
YesNoDialog = { show = function(callback) confirmation = callback end }
AdvancedDamageSystem = { STATUS = { READY = 1, BROKEN = 2, INSPECTION = 3 } }
ADS_Main = {
    vehicles = {{
        spec_AdvancedDamageSystem = { currentState = 1 },
        getIsADSExcluded = function() return false end
    }},
    forceWorkshopUpdate = function() end,
    hud = { storeScaledValues = function() hudRefreshes = hudRefreshes + 1 end }
}
ADS_Electrical = {
    rescaleBatteryChargeFromSoc = function() batteryRescales = batteryRescales + 1 end,
    markDirty = function() end
}
ADS_Config.saveToXMLFile = function()
    configSaves = configSaves + 1
    savedConfig = ADS_SettingsSyncEvent.captureConfig()
end
ADS_Config.saveHudSettings = function()
    hudSaves = hudSaves + 1
    savedHud = {}
    for key, value in pairs(ADS_Config.HUD) do savedHud[key] = value end
end
g_server = { broadcastEvent = function(_, event)
    broadcasts = broadcasts + 1
    lastEvent = event
end }
g_client = { getServerConnection = function()
    return { sendEvent = function(_, event) lastEvent = event end }
end }

local modified = {}
for key, value in pairs(defaults) do
    if type(value) == "boolean" then modified[key] = not value else modified[key] = value + 1 end
end
modified.exhaustSmokeSize = 2
modified.temperatureChangeSpeed = 2
modified.roomHeatLoss = 150
modified.mainUpdateDelay = 1000
modified.inactiveUpdateDelay = 0
ADS_SettingsSyncEvent.applyConfigValues(modified)
ADS_Config.TUTORIAL.MODE = not tutorialDefault
ADS_Config.TUTORIAL.MESSAGES.ENGINE_OVERLOAD = true
ADS_Config.HUD.BACKGROUND_OPACITY_BOOST = 3
ADS_Config.HUD.FUEL_MODE = 2
ADS_Config.HUD.DASHBOARD = 12
ADS_Config.HUD.CUSTOM_SPEED_METER = false
ADS_Config.HUD.SHOW_ODOMETER = false
ADS_Config.HUD.UNIT_SYSTEM = 3
ADS_Config.HUD.SHOW_LIGHT_SYMBOLS = false
ADS_Config.HUD.SOFT_FOCUS_CONE = false
ADS_Config.HUD.SPEED_METER_STYLE = 9
ADS_Config.HUD.LIGHT_SYMBOL_STYLE = 7
ADS_Config.HUD.READINGS_REPLACE_UNLIT_LAMPS = true
assertConfig(ADS_SettingsSyncEvent.captureDefaultConfig(), defaults, "defaults survive live changes")
local copy = ADS_SettingsSyncEvent.captureDefaultConfig()
copy.vehicleLifespan = -1
assertConfig(ADS_SettingsSyncEvent.captureDefaultConfig(), defaults, "default result is independent")

ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage.pendingConfig.vehicleLifespan = 999
ADS_SettingsPage.ads_hasPendingSettingsChange = true
ADS_SettingsPage:onResetSettingsClicked()
confirmation(false)
assertConfig(ADS_SettingsSyncEvent.captureConfig(), modified, "cancel preserves live settings")
assertEqual(ADS_SettingsPage.pendingConfig.vehicleLifespan, 999, "cancel preserves pending settings")
assertEqual(hudSaves, 0, "cancel does not save HUD")
ADS_SettingsPage:onResetSettingsClicked()
confirmation(true)
assertConfig(ADS_SettingsSyncEvent.captureConfig(), defaults, "reset restores all shared settings")
assertConfig(ADS_SettingsPage.pendingConfig, defaults, "reset replaces pending edits")
assertConfig(savedConfig, defaults, "reset persists shared settings")
assertConfig(savedHud, ADS_Config.HUD_DEFAULTS, "reset persists local HUD defaults")
assertEqual(ADS_Config.TUTORIAL.MODE, tutorialDefault, "singleplayer restores tutorial setting")
assertEqual(tutorialSaves, 1, "singleplayer reset persists personal mode once")
assertEqual(ADS_Config.TUTORIAL.MESSAGES.ENGINE_OVERLOAD, true, "reset preserves tutorial history")
assertEqual(ADS_SettingsPage.ads_hasPendingSettingsChange, false, "reset leaves clean session")
assertEqual(configSaves, 1, "reset saves once")
assertEqual(broadcasts, 1, "server broadcasts reset")
assertEqual(batteryRescales, 1, "battery capacity reset updates charge")
assertEqual(hudRefreshes, 1, "reset refreshes local HUD")
ADS_SettingsPage:onFrameClose()
assertEqual(configSaves, 1, "closing clean reset session does not save twice")

g_currentMission.missionDynamicInfo.isMultiplayer = true
isServer = false
g_currentMission.isMasterUser = false
confirmation = nil
ADS_SettingsPage:onResetSettingsClicked()
assertEqual(confirmation, nil, "non-admin cannot request reset")
g_currentMission.isMasterUser = true
ADS_SettingsPage:onResetSettingsClicked()
g_currentMission.isMasterUser = false
confirmation(true)
assertEqual(hudSaves, 1, "permission revocation prevents confirmed reset")

g_currentMission.isMasterUser = true
modified.exhaustSmokeSize = 2
ADS_SettingsSyncEvent.applyConfigValues(modified)
ADS_Config.setTutorialMode(false)
local tutorialSavesBeforeReset = tutorialSaves
ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage:onResetSettingsClicked()
confirmation(true)
assertConfig(lastEvent.changes, defaults, "admin sends complete default settings")
assertConfig(ADS_SettingsSyncEvent.captureConfig(), modified, "client awaits the server before applying the reset")
assertEqual(ADS_Config.TUTORIAL.MODE, tutorialDefault, "multiplayer reset restores personal tutorial default")
assertEqual(tutorialSaves, tutorialSavesBeforeReset + 1, "multiplayer reset saves personal mode locally")
assertEqual(lastEvent.changes.tutorialMode, nil, "reset event omits personal mode")
assertEqual(configSaves, 1, "client does not save server settings")

local stream = {}
ADS_Config.setTutorialMode(false)
local tutorialSavesBeforeStream = tutorialSaves
lastEvent:writeStream(stream, nil)
modified.exhaustSmokeSize = 2
ADS_SettingsSyncEvent.applyConfigValues(modified)
isServer = true
isMasterUser = false
local clientConnection = { getIsServer = function() return false end }
ADS_SettingsChangeEvent.emptyNew():readStream(stream, clientConnection)
assertConfig(ADS_SettingsSyncEvent.captureConfig(), modified, "server rejects unauthorized reset")
assertEqual(stream.index, #stream, "stream read consumes every written field")
stream.index = 0
isMasterUser = true
ADS_SettingsChangeEvent.emptyNew():readStream(stream, clientConnection)
assertConfig(ADS_SettingsSyncEvent.captureConfig(), defaults, "server accepts admin reset")
assertConfig(savedConfig, defaults, "server persists received reset")
assertEqual(configSaves, 2, "server saves received reset once")
assertEqual(broadcasts, 2, "server synchronizes received reset")
assertEqual(hudSaves, 2, "server event leaves personal HUD preferences local")
assertEqual(ADS_Config.TUTORIAL.MODE, false, "received shared reset preserves personal tutorial mode")
assertEqual(tutorialSaves, tutorialSavesBeforeStream, "shared reset event writes no tutorial profile")

BinaryOptionElement = { STATE_RIGHT = 2 }
ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage:onExhaustSmokeChanged(1)
assertEqual(ADS_SettingsPage.pendingConfig.exhaustSmokeEnabled, false, "smoke callback records disabled setting")
ADS_SettingsPage:onFrameClose()
assertEqual(ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.ENABLED, false, "closing settings applies smoke toggle")
assertEqual(savedConfig.exhaustSmokeEnabled, false, "smoke callback persists disabled setting")
assertEqual(lastEvent.exhaustSmokeEnabled, false, "smoke callback synchronizes disabled setting")

ADS_SettingsPage.steps = {}
ADS_SettingsPage:generateAllSteps()
local dryingSteps = ADS_SettingsPage.steps.lubricationDryingSpeed
assertEqual(#dryingSteps.values, 30, "grease drying offers 30 steps")
assertEqual(dryingSteps.texts[1], "10%", "grease drying starts at 10 percent")
assertEqual(dryingSteps.texts[10], "100%", "grease drying includes the default")
assertEqual(dryingSteps.texts[30], "300%", "grease drying ends at 300 percent")
assertEqual(ADS_SettingsPage.steps.seedMeterDirtMultiplier, nil, "obsolete settings control is absent")
ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage:onLubricationDryingSpeedChanged(20)
assertEqual(ADS_SettingsPage.pendingConfig.lubricationDryingSpeed, 2, "grease callback records 200 percent")
ADS_SettingsPage:onFrameClose()
assertEqual(ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED, 2, "closing settings applies grease drying speed")
assertEqual(savedConfig.lubricationDryingSpeed, 2, "grease callback persists drying speed")
assertEqual(lastEvent.lubricationDryingSpeed, 2, "grease callback synchronizes drying speed")
local dryingStream = {}
lastEvent:writeStream(dryingStream, nil)
local receivedDrying = ADS_SettingsSyncEvent.emptyNew()
receivedDrying:readStream(dryingStream, nil)
assertEqual(dryingStream.index, #dryingStream, "grease settings stream consumes every field")
assertEqual(receivedDrying.lubricationDryingSpeed, 2, "non-default grease speed survives the stream")

assertEqual(savedConfig.seedMeterDirtMultiplier, nil, "obsolete setting is not persisted")
assertEqual(receivedDrying.seedMeterDirtMultiplier, nil, "obsolete setting is not replicated")

local hudDocument = {}
getUserProfileAppPath = function() return "profile/" end
createFolder = function() end
createXMLFile = function() return hudDocument end
fileExists = function() return true end
loadXMLFile = function() return hudDocument end
saveXMLFile = function() end
delete = function() end
setXMLBool = function(document, key, value) document[key] = value end
setXMLFloat = setXMLBool
getXMLBool = function(document, key) return document[key] end
getXMLFloat = getXMLBool
ADS_Config.saveHudSettings = saveHudSettings
assertEqual(#ADS_SettingsPage.steps.hudUnitSystem, 3, "settings offer three measurement systems")
local previousBroadcasts = broadcasts
assertEqual(#ADS_SettingsPage.steps.hudDashboard, 23, "automatic, twelve era styles and ten branded dashboards")
assertEqual(#ADS_SettingsPage.steps.hudSpeedMeter, 24, "stock, automatic, twelve era styles and ten branded dials")
assertEqual(#ADS_SettingsPage.steps.hudLightSymbols, 23, "off, automatic, eleven era styles and ten branded light plates")
assertEqual(ADS_SettingsPage.steps.hudLightSymbols[2], ADS_SettingsPage.steps.hudDashboard[1], "automatic light label")
assertEqual(ADS_SettingsPage.steps.hudSpeedMeter[2], ADS_SettingsPage.steps.hudDashboard[1], "automatic dial label")
for _, option in ipairs({"hudDashboard", "hudSpeedMeter", "hudLightSymbols"}) do
    local labels = ADS_SettingsPage.steps[option]
    assertEqual(labels[#labels - 5], "ads_dash_newHolland", "New Holland label in " .. option)
    assertEqual(labels[#labels - 4], "ads_dash_masseyFerguson", "Massey Ferguson label in " .. option)
    assertEqual(labels[#labels - 3], "ads_dash_valtra", "Valtra label in " .. option)
    assertEqual(labels[#labels - 2], "ads_dash_deutzFahr", "Deutz-Fahr label in " .. option)
    assertEqual(labels[#labels - 1], "ads_dash_kubota", "Kubota label in " .. option)
    assertEqual(labels[#labels], "ads_dash_jcb", "JCB label in " .. option)
end
ADS_SettingsPage:onHudDashboardChanged(8)
assertEqual(hudDocument["adsHudSettings.dashboard"], 8, "dashboard saved locally")
ADS_SettingsPage:onHudSpeedMeterChanged(1)
assertEqual(hudDocument["adsHudSettings.customSpeedMeter"], false, "vanilla speedometer saved locally")
ADS_SettingsPage:onHudShowOdometerChanged(1)
assertEqual(hudDocument["adsHudSettings.showOdometer"], false, "mileage hidden locally")
ADS_SettingsPage:onHudSoftFocusConeChanged(1)
ADS_SettingsPage:onHudFaultWarningsChanged(1)
assertEqual(hudDocument["adsHudSettings.softFocusCone"], false, "soft focus cone saved locally")
local opacitySteps = ADS_SettingsPage.steps.hudBackgroundOpacity.values
local opacityLabels = ADS_SettingsPage.steps.hudBackgroundOpacity.texts
assertEqual(#opacityLabels, 9, "HUD transparency has nine steps")
for i = 1, 9 do
    local percent = (i - 1) * 5
    assertEqual(opacityLabels[i], percent .. "%", "HUD transparency label")
    assertEqual(opacitySteps[i], ADS_Config.getHudOpacityBoost((100 - percent) / 100), "transparency maps to saved opacity")
end
assertEqual(ADS_Config.HUD_DEFAULTS.BACKGROUND_OPACITY_BOOST, opacitySteps[3], "HUD transparency defaults to 10%")
ADS_SettingsPage:onHudBackgroundOpacityChanged(2)
assertEqual(hudDocument["adsHudSettings.backgroundOpacityBoost"], opacitySteps[2], "HUD opacity saved locally")
assertEqual(hudDocument["adsHudSettings.speedMeterOpacityBoost"], nil, "only the shared opacity is saved")
ADS_SettingsPage:onHudUnitSystemChanged(3)
ADS_SettingsPage:onHudFuelUnitChanged(2)
assertEqual(hudDocument["adsHudSettings.unitSystem"], 3, "system saved locally")
assertEqual(hudDocument["adsHudSettings.fuelMode"], 2, "mode saved locally")
assertEqual(broadcasts, previousBroadcasts, "unit settings never broadcast")
ADS_Config.HUD.UNIT_SYSTEM, ADS_Config.HUD.FUEL_MODE, ADS_Config.HUD.DASHBOARD = 1, 1, 1
ADS_Config.HUD.SHOW_ODOMETER = true
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.SHOW_ODOMETER, false, "hidden mileage survives restart")
assertEqual(ADS_Config.HUD.FAULT_WARNINGS, false, "disabled faults survive restart")
assertEqual(ADS_Config.HUD.OPERATION_WARNINGS, true, "operation stays independent")
assertEqual(ADS_Config.HUD.RESTRICTION_WARNINGS, true, "restrictions stay independent")
assertEqual(ADS_Config.HUD.SOFT_FOCUS_CONE, false, "disabled soft focus cone survives restart")
assertEqual(ADS_Config.HUD.UNIT_SYSTEM, 3, "system survives restart")
assertEqual(ADS_Config.HUD.FUEL_MODE, 2, "distance mode survives restart")
assertEqual(ADS_Config.HUD.DASHBOARD, 8, "dashboard survives restart")
assertEqual(ADS_Config.HUD.CUSTOM_SPEED_METER, false, "vanilla speedometer survives restart")
assertEqual(ADS_Config.HUD.BACKGROUND_OPACITY_BOOST, opacitySteps[2], "HUD opacity survives restart")
ADS_SettingsPage:onHudShowLightSymbolsChanged(10)
ADS_SettingsPage:onHudSpeedMeterChanged(14)
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.SPEED_METER_STYLE, ADS_Config.DASHBOARD_INDEX.modern, "fixed dial survives restart")
assertEqual(ADS_Config.HUD_LIGHT_STYLES[ADS_Config.HUD.LIGHT_SYMBOL_STYLE], ADS_Config.DASHBOARD_INDEX.color,
    "fixed light style survives restart")
assertEqual(ADS_Config.HUD.DASHBOARD, 8, "style picks preserve the dashboard")
ADS_SettingsPage:onHudShowLightSymbolsChanged(1)
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.SHOW_LIGHT_SYMBOLS, false, "light strip can be disabled")
assertEqual(ADS_Config.HUD.CUSTOM_SPEED_METER, true, "disabling lights leaves the selected dial on")
assertEqual(broadcasts, previousBroadcasts, "style changes remain local")
local previousInfo, loaded, enabled = g_currentMission.missionDynamicInfo, ADS_Config._loaded, ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES
ADS_Config._loaded, ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES = true, false
g_currentMission.missionDynamicInfo = {isMultiplayer = true}
hudDocument = {}
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.FAULT_WARNINGS, true, "server preference does not silence player's warnings")
g_currentMission.missionDynamicInfo.isMultiplayer = false
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.OPERATION_WARNINGS, false, "old single-player opt-out retained")
assertEqual(ADS_Config.HUD.FAULT_WARNINGS, false, "old opt-out covers faults")
assertEqual(ADS_Config.HUD.RESTRICTION_WARNINGS, false, "old opt-out covers restrictions")
ADS_SettingsPage:onHudOperationWarningsChanged(2)
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.OPERATION_WARNINGS, true, "explicit preference overrides old opt-out")
g_currentMission.missionDynamicInfo, ADS_Config._loaded, ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES = previousInfo, loaded, enabled
hudDocument = {["adsHudSettings.customSpeedMeter"] = false, ["adsHudSettings.showLightSymbols"] = false}
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.CUSTOM_SPEED_METER, false, "legacy vanilla preference retained")
assertEqual(ADS_Config.HUD.SHOW_LIGHT_SYMBOLS, false, "legacy disabled strip retained")
assertEqual(ADS_Config.HUD.BRANDED_DASHBOARDS, true, "old profiles enable automatic branded styles")
assertEqual(ADS_Config.HUD.SOFT_FOCUS_CONE, true, "old profiles enable the soft focus cone")
local styles = ADS_Config.DASHBOARD_INDEX
ADS_Config.HUD.BRANDED_DASHBOARDS = false
ADS_SettingsPage:onHudDashboardChanged(styles.johnDeere)
ADS_SettingsPage:onHudSpeedMeterChanged(styles.fendt + 1)
ADS_SettingsPage:onHudShowLightSymbolsChanged(styles.johnDeere)
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.BRANDED_DASHBOARDS, false, "automatic branded style preference survives restart")
assertEqual(ADS_Config.HUD.DASHBOARD, styles.johnDeere, "manual branded dashboard survives restart")
assertEqual(ADS_Config.HUD.SPEED_METER_STYLE, styles.fendt, "manual branded dial survives restart")
assertEqual(ADS_Config.HUD_LIGHT_STYLES[ADS_Config.HUD.LIGHT_SYMBOL_STYLE], styles.johnDeere,
    "manual branded light style survives restart")
for _, id in ipairs({"caseIH", "newHolland", "masseyFerguson", "valtra", "deutzFahr", "kubota", "jcb"}) do
    local index = styles[id]
    ADS_SettingsPage:onHudDashboardChanged(index)
    ADS_SettingsPage:onHudSpeedMeterChanged(index + 1)
    ADS_SettingsPage:onHudShowLightSymbolsChanged(index)
    ADS_Config.HUD.DASHBOARD, ADS_Config.HUD.SPEED_METER_STYLE, ADS_Config.HUD.LIGHT_SYMBOL_STYLE = 1, 1, 1
    ADS_Config.loadHudSettings()
    assertEqual(ADS_Config.HUD.DASHBOARD, index, "manual " .. id .. " dashboard survives restart")
    assertEqual(ADS_Config.HUD.SPEED_METER_STYLE, index, "manual " .. id .. " dial survives restart")
    assertEqual(ADS_Config.HUD_LIGHT_STYLES[ADS_Config.HUD.LIGHT_SYMBOL_STYLE], index,
        "manual " .. id .. " light style survives restart")
end
hudDocument = {["adsHudSettings.dashboard"] = 16, ["adsHudSettings.speedMeterStyle"] = 16,
    ["adsHudSettings.lightSymbolStyle"] = 15}
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.DASHBOARD, styles.claas, "old CLAAS dashboard index is preserved")
assertEqual(ADS_Config.HUD.SPEED_METER_STYLE, styles.claas, "old CLAAS dial index is preserved")
assertEqual(ADS_Config.HUD_LIGHT_STYLES[ADS_Config.HUD.LIGHT_SYMBOL_STYLE], styles.claas,
    "old CLAAS light style index is preserved")
hudDocument = {["adsHudSettings.speedMeterStyle"] = #ADS_Config.HUD_DASHBOARDS + 1, ["adsHudSettings.lightSymbolStyle"] = 1.5}
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.SPEED_METER_STYLE, 1, "invalid dial uses model year")
assertEqual(ADS_Config.HUD.LIGHT_SYMBOL_STYLE, 1, "invalid light style uses model year")
assertEqual(ADS_Config.HUD.SHOW_LIGHT_SYMBOLS, true, "lights enabled by default")
assertEqual(ADS_Config.HUD.SHOW_ODOMETER, true, "old profiles show mileage by default")
hudDocument = {["adsHudSettings.backgroundOpacityBoost"] = 0}
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.BACKGROUND_OPACITY_BOOST, 0, "old gauge panel opacity is retained")
hudDocument = {["adsHudSettings.backgroundOpacityBoost"] = 0, ["adsHudSettings.speedMeterOpacityBoost"] = opacitySteps[8]}
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.BACKGROUND_OPACITY_BOOST, 0, "the old gauge panel opacity takes precedence when both exist")
hudDocument = {["adsHudSettings.speedMeterOpacityBoost"] = opacitySteps[8]}
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.BACKGROUND_OPACITY_BOOST, opacitySteps[8], "migrate legacy speedometer-only opacity")
hudDocument = {["adsHudSettings.dashboard"] = #ADS_Config.HUD_DASHBOARDS + 1, ["adsHudSettings.unitSystem"] = 1.5, ["adsHudSettings.fuelMode"] = 4}
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.DASHBOARD, 1, "invalid dashboard falls back to automatic")
assertEqual(ADS_Config.HUD.CUSTOM_SPEED_METER, true, "old profile uses the default speedometer preference")
assertEqual(ADS_Config.HUD.BACKGROUND_OPACITY_BOOST, ADS_Config.HUD_DEFAULTS.BACKGROUND_OPACITY_BOOST,
    "profile without opacity settings uses the shared default")
assertEqual(ADS_Config.HUD.UNIT_SYSTEM, 1, "invalid system falls back to metric")
assertEqual(ADS_Config.HUD.FUEL_MODE, 1, "invalid mode falls back to hourly")
for _, legacy in ipairs({{1,1,1}, {2,3,2}, {3,2,2}, {4,1,2}, {2.5,1,1}, {nil,1,1}}) do
    hudDocument = {["adsHudSettings.fuelUnit"] = legacy[1]}
    ADS_Config.loadHudSettings()
    assertEqual(ADS_Config.HUD.UNIT_SYSTEM, legacy[2], "old gallon size retained")
    assertEqual(ADS_Config.HUD.FUEL_MODE, legacy[3], "old fuel reading retained")
end

print("ADS_SettingsResetTest: PASS")
