dofile("scripts/ADS_Units.lua")
-- Exercises settings UI callbacks, save/load, network symmetry and every
-- supported combination of main and passive intervals in the real scheduler.
local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function noop() end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = noop
streamWriteBool = function(stream, value) stream[#stream + 1] = {"bool", value} end
streamWriteFloat32 = function(stream, value) stream[#stream + 1] = {"float", value} end
local function read(stream, kind)
    stream.index = (stream.index or 0) + 1
    equal(stream[stream.index][1], kind, "settings stream type symmetry")
    return stream[stream.index][2]
end
streamReadBool = function(stream) return read(stream, "bool") end
streamReadFloat32 = function(stream) return read(stream, "float") end
local files = {}
getUserProfileAppPath = function() return "profile/" end
createFolder, delete = noop, noop
fileExists = function(path) return files[path] ~= nil end
createXMLFile = function(_, path) return {path = path, values = {}} end
loadXMLFile = function(_, path) return files[path] end
saveXMLFile = function(doc) files[doc.path] = doc end
setXMLFloat = function(doc, path, value) doc.values[path] = value end
setXMLBool = setXMLFloat
getXMLFloat = function(doc, path) return doc.values[path] end
getXMLBool = getXMLFloat
local server = true
g_currentMission = {
    time = 0, missionInfo = {savegameDirectory = "testSave"},
    missionDynamicInfo = {isMultiplayer = false}, isMasterUser = true,
    getIsServer = function() return server end, getIsClient = function() return true end
}
g_i18n = {
    getText = function(_, key)
        if key == "ads_updateDelay_milliseconds" then return "%d ms" end
        if key == "ads_updateDelay_seconds" then return "%d s" end
        return key
    end,
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end
}
ADS_Main = {forceWorkshopUpdate = noop}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
dofile("gui/pages/ADS_SettingsPage.lua")
ADS_Config.DEBUG = false
local defaults = ADS_SettingsSyncEvent.captureDefaultConfig()
equal(defaults.mainUpdateDelay, 250, "main default retained")
equal(defaults.inactiveUpdateDelay, 2000, "passive default retained")
ADS_SettingsPage:generateAllSteps()
local mainSteps, passiveSteps = ADS_SettingsPage.steps.mainUpdateDelay, ADS_SettingsPage.steps.inactiveUpdateDelay
equal(#mainSteps.values, 19, "19 main choices")
equal(#passiveSteps.values, 11, "off and ten passive choices")
for index, value in ipairs(mainSteps.values) do
    equal(value, 100 + (index - 1) * 50, "exact main grid")
    equal(mainSteps.texts[index], tostring(value) .. " ms", "main units")
end
for index, value in ipairs(passiveSteps.values) do
    equal(value, (index - 1) * 1000, "exact passive grid")
    equal(passiveSteps.texts[index], index == 1 and "ads_updateDelay_disabled"
        or tostring(index - 1) .. " s", "passive units and off label")
end
for _, sample in ipairs({
    {"UPDATE_DELAY", -1, 100}, {"UPDATE_DELAY", 99999, 1000}, {"UPDATE_DELAY", 176, 200},
    {"UPDATE_DELAY", 0/0, 250}, {"UPDATE_DELAY", math.huge, 250},
    {"INACTIVE_UPDATE_DELAY", -1, 0}, {"INACTIVE_UPDATE_DELAY", 99999, 10000},
    {"INACTIVE_UPDATE_DELAY", 1600, 2000}, {"INACTIVE_UPDATE_DELAY", "bad", 2000}
}) do
    equal(ADS_Config.normalizeSimulationUpdateDelay(sample[1], sample[2]), sample[3], "safe interval normalization")
end

-- Only presentation elements are mocked; page construction and access rules run.
local function option()
    return {
        setTexts = function(self, texts) self.texts = texts end,
        setState = function(self, value) self.state = value end,
        setIsChecked = function(self, value) self.checked = value end,
        setDisabled = function(self, value) self.disabled = value end
    }
end
ADS_SettingsPage.addSectionHeader = noop
ADS_SettingsPage.addMultiTextOption = option
ADS_SettingsPage.addBinaryOption = option
ADS_SettingsPage.addButtonOption = option
local page = {getDescendantById = function() end,
    settingsLayout = {getDescendantById = function() end, invalidateLayout = noop}}
ADS_SettingsPage:initializeSettingsPageControls(page)
ADS_SettingsPage.beginSettingsSession()
ADS_SettingsPage:updateADSSettings(page)
equal(page.ads_mainUpdateDelay.state, 4, "default main selection")
equal(page.ads_inactiveUpdateDelay.state, 3, "default passive selection")
g_currentMission.missionDynamicInfo.isMultiplayer = true
server, g_currentMission.isMasterUser = false, false
ADS_SettingsPage:updateADSSettings(page)
equal(page.ads_mainUpdateDelay.disabled, true, "client main control locked")
equal(page.ads_inactiveUpdateDelay.disabled, true, "client passive control locked")
g_currentMission.isMasterUser = true
ADS_SettingsPage:updateADSSettings(page)
equal(page.ads_mainUpdateDelay.disabled, false, "admin main control unlocked")
equal(page.ads_inactiveUpdateDelay.disabled, false, "admin passive control unlocked")
ADS_SettingsPage:onMainUpdateDelayChanged(19)
ADS_SettingsPage:onInactiveUpdateDelayChanged(1)
equal(ADS_Config.MAIN.UPDATE_DELAY, 250, "editing does not apply before confirmation")
equal(ADS_SettingsPage.pendingConfig.mainUpdateDelay, 1000, "main callback")
equal(ADS_SettingsPage.pendingConfig.inactiveUpdateDelay, 0, "off callback")
ADS_SettingsSyncEvent.applyConfigValues(ADS_SettingsPage.pendingConfig)
local stream = {}
ADS_SettingsSyncEvent.new():writeStream(stream)
ADS_SettingsSyncEvent.applyConfigValues(defaults)
ADS_SettingsSyncEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
equal(stream.index, #stream, "network consumes complete settings")
equal(ADS_Config.MAIN.UPDATE_DELAY, 1000, "network main value")
equal(ADS_Config.MAIN.INACTIVE_UPDATE_DELAY, 0, "network off value")
server = true
ADS_Config.saveTutorialSettings = noop
equal(ADS_Config.saveToXMLFile(), true, "settings save succeeds")
ADS_Config = nil
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
ADS_Config.loadFromXMLFile()
equal(ADS_Config.MAIN.UPDATE_DELAY, 1000, "main interval reloads")
equal(ADS_Config.MAIN.INACTIVE_UPDATE_DELAY, 0, "disabled passive mode reloads")
local doc = files["testSave/advancedDamageSystem.xml"]
doc.values["advancedDamageSystem.MAIN_UPDATE_DELAY"] = nil
doc.values["advancedDamageSystem.INACTIVE_UPDATE_DELAY"] = nil
ADS_Config = nil
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
ADS_Config.loadFromXMLFile()
equal(ADS_Config.MAIN.UPDATE_DELAY, 250, "old settings keep main default")
equal(ADS_Config.MAIN.INACTIVE_UPDATE_DELAY, 2000, "old settings keep passive default")

-- Subsystem models have separate tests; record every interval dispatched by
-- the actual motor-vehicle scheduler and flush the pending passive time.
AdvancedDamageSystem = {}
ADS_Thermal = {flushParked = function() end}
ADS_VehicleState = {getIsSimulationInactive = function(vehicle) return vehicle.inactive end}
local file = assert(io.open("scripts/core/ADS_Specialization.lua", "r"))
local text = file:read("*a")
file:close()
local start = assert(text:find("local function getSimulationTime()", 1, true))
local finish = assert(text:find("--                      CONSOLE COMMANDS", start, true))
assert(loadstring(text:sub(start, finish - 1), "performance scheduler"))()
local function makeVehicle()
    return {
        isServer = true, inactive = true, total = 0, calls = 0,
        spec_AdvancedDamageSystem = {isUnderRoof = true},
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function(self) return not self.inactive end,
        adsUpdate = function(self, dt, options)
            self.total, self.calls = self.total + dt, self.calls + 1
            self.lastInactive = options ~= nil and options.inactive == true
        end
    }
end
for _, main in ipairs(mainSteps.values) do
    for _, passive in ipairs(passiveSteps.values) do
        ADS_Config.MAIN.UPDATE_DELAY, ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = main, passive
        g_currentMission.time = 0
        local vehicle = makeVehicle()
        AdvancedDamageSystem.updateScheduledSimulation(vehicle, main)
        local samples = math.floor(60000 / main)
        for _ = 1, samples do
            g_currentMission.time = g_currentMission.time + main
            AdvancedDamageSystem.updateScheduledSimulation(vehicle, main)
        end
        local shouldSlow = passive > main
        equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, shouldSlow, "correct scheduling mode")
        AdvancedDamageSystem.flushInactiveSimulation(vehicle, true)
        equal(vehicle.total, samples * main + main, "all elapsed time accounted exactly once")
        if not shouldSlow then equal(vehicle.calls, samples + 1, "off keeps every main tick") end
        g_currentMission.time = g_currentMission.time + main
        ADS_Config.MAIN.UPDATE_DELAY, ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = 1000, 0
        AdvancedDamageSystem.updateScheduledSimulation(vehicle, 1000)
        equal(vehicle.total, (samples + 1) * main + main, "runtime change retains pending time")
        equal(vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule.slow, false, "runtime off returns to main cycle")
        vehicle.inactive = false
        g_currentMission.time = g_currentMission.time + 1000
        AdvancedDamageSystem.updateScheduledSimulation(vehicle, 1000)
        equal(vehicle.lastInactive, false, "active dispatch after wake")
    end
end
print("ADS_PerformanceSettingsTest: PASS (" .. checks .. " checks)")
