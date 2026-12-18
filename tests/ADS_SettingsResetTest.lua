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
modified.mainUpdateDelay = 1000
modified.inactiveUpdateDelay = 0
ADS_SettingsSyncEvent.applyConfigValues(modified)
ADS_Config.TUTORIAL.MODE = not tutorialDefault
ADS_Config.TUTORIAL.MESSAGES.ENGINE_OVERLOAD = true
ADS_Config.HUD.BACKGROUND_OPACITY_BOOST = 3
ADS_Config.HUD.HIDE_ENGINE_LOAD = true
ADS_Config.HUD.FUEL_UNIT = 3
ADS_Config.HUD.SHOW_LIGHT_SYMBOLS = true
ADS_Config.HUD.OPERATION_SOUND_VOLUME = 0.6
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
assertConfig(lastEvent, defaults, "admin sends complete default settings")
assertEqual(ADS_Config.TUTORIAL.MODE, tutorialDefault, "multiplayer reset restores personal tutorial default")
assertEqual(tutorialSaves, tutorialSavesBeforeReset + 1, "multiplayer reset saves personal mode locally")
assertEqual(lastEvent.tutorialMode, nil, "reset event omits personal mode")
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
ADS_SettingsSyncEvent.emptyNew():readStream(stream, clientConnection)
assertConfig(ADS_SettingsSyncEvent.captureConfig(), modified, "server rejects unauthorized reset")
assertEqual(stream.index, #stream, "stream read consumes every written field")
stream.index = 0
isMasterUser = true
ADS_SettingsSyncEvent.emptyNew():readStream(stream, clientConnection)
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
assertEqual(#ADS_SettingsPage.steps.hudFuelUnit, 4, "settings offer all four fuel units")
assertEqual(ADS_SettingsPage.steps.hudFuelUnit[2], "ads_hud_fuel_unit_mpg_imp", "settings identify the imperial gallon")
assertEqual(ADS_SettingsPage.steps.hudFuelUnit[3], "ads_hud_fuel_unit_mpg_us", "settings identify the US gallon")
local previousBroadcasts = broadcasts
ADS_SettingsPage:onHudFuelUnitChanged(4)
assertEqual(ADS_Config.HUD.FUEL_UNIT, 4, "fuel unit applies immediately")
assertEqual(hudDocument["adsHudSettings.fuelUnit"], 4, "fuel unit writes to local HUD profile")
assertEqual(broadcasts, previousBroadcasts, "fuel unit never broadcasts shared settings")
ADS_Config.HUD.FUEL_UNIT = 1
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.FUEL_UNIT, 4, "fuel unit survives reloading the HUD profile")
hudDocument["adsHudSettings.fuelUnit"] = 2.5
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.FUEL_UNIT, 1, "unknown unit falls back to litres per hour")
hudDocument["adsHudSettings.fuelUnit"] = nil
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.FUEL_UNIT, 1, "old HUD profiles default to litres per hour")

local volumeSteps = ADS_SettingsPage.steps.operationSoundVolume
assertEqual(volumeSteps.texts[1], "0%", "equipment sounds can be muted")
assertEqual(volumeSteps.texts[#volumeSteps.texts], "100%", "equipment sounds offer full volume")
assertEqual(ADS_Config.HUD.OPERATION_SOUND_VOLUME, 1, "old profiles default equipment sounds to full volume")
local volumeKey = "adsHudSettings.operationSoundVolume"
ADS_SettingsPage:onOperationSoundVolumeChanged(9)
assertEqual(ADS_Config.HUD.OPERATION_SOUND_VOLUME, 0.4, "equipment volume takes effect immediately")
assertEqual(hudDocument[volumeKey], 0.4, "equipment volume is saved locally")
ADS_SettingsPage:onOperationSoundVolumeChanged(1)
assertEqual(hudDocument[volumeKey], 0, "mute is saved locally")
ADS_Config.HUD.OPERATION_SOUND_VOLUME = 1
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.OPERATION_SOUND_VOLUME, 0, "mute survives reloading the profile")
hudDocument[volumeKey] = 2
ADS_Config.loadHudSettings()
assertEqual(ADS_Config.HUD.OPERATION_SOUND_VOLUME, 1, "invalid equipment volume falls back to default")
assertEqual(broadcasts, previousBroadcasts, "equipment volume never broadcasts shared settings")

print("ADS_SettingsResetTest: PASS")
