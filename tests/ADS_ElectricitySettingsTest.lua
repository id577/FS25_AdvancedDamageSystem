dofile("scripts/ADS_Units.lua")
-- Exercise the tariff settings through UI, XML, and the shared admin events.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function noop() end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = noop
BinaryOptionElement = {STATE_LEFT = 1, STATE_RIGHT = 2}
streamWriteBool = function(stream, value) stream[#stream + 1] = {"bool", value} end
streamWriteFloat32 = function(stream, value) stream[#stream + 1] = {"float", value} end
local function read(stream, kind)
    stream.index = (stream.index or 0) + 1
    equal(stream[stream.index][1], kind, "stream field type")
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

local server, admin = true, true
local broadcast, confirmation
local host = {broadcastEvent = function(_, event) broadcast = event end}
g_server = host
g_currentMission = {
    missionInfo = {savegameDirectory = "tariffSave"},
    missionDynamicInfo = {isMultiplayer = true},
    getIsServer = function() return server end,
    getIsClient = function() return true end
}
g_i18n = {
    decimalSeparator = ",",
    getText = function(_, key)
        if key == "ads_updateDelay_milliseconds" then return "%d ms" end
        if key == "ads_updateDelay_seconds" then return "%d s" end
        return key
    end,
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end
}
ADS_Utils = {getConnectionUser = function() return {getIsMasterUser = function() return admin end} end}
YesNoDialog = {show = function(callback) confirmation = callback end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
dofile("gui/pages/ADS_SettingsPage.lua")

local page = ADS_SettingsPage
local tariffs = ADS_Config.ELECTRICITY
local defaults = ADS_SettingsSyncEvent.captureDefaultConfig()
equal(defaults.electricityEnabled, true, "cost calculation enabled by default")
equal(defaults.electricityDualRate, true, "two rates enabled by default")
equal(defaults.electricityDayPrice, 0.20, "default day price")
equal(defaults.electricityNightPrice, 0.10, "default night price")
equal(tariffs.DAY_START_HOUR, 7, "day starts at 07:00")
equal(tariffs.NIGHT_START_HOUR, 21, "night starts at 21:00")

local function option()
    return {
        setTexts = function(self, texts) self.texts = texts end,
        setState = function(self, value) self.state = value end,
        setIsChecked = function(self, value) self.checked = value end,
        setDisabled = function(self, value) self.disabled = value end
    }
end
page.addSectionHeader = noop
page.addMultiTextOption, page.addBinaryOption, page.addButtonOption = option, option, option
ADS_InGameMenuFrame = {SUB_CATEGORY = {SETTINGS = 1}}
local view = {getDescendantById = noop, getCurrentSubCategory = function() return 1 end,
    settingsLayout = {getDescendantById = noop, invalidateLayout = noop}}
page.embeddedPage = view
page:initializeSettingsPageControls(view)
page.beginSettingsSession()
page:updateADSSettings(view)
local steps = page.steps.electricityPrice
equal(#steps.values, 201, "zero through two in cents")
equal(steps.texts[1], "0,00", "zero keeps two decimal places")
equal(steps.texts[21], "0,20", "default day price uses the local decimal separator")
equal(steps.texts[201], "2,00", "upper bound keeps two decimal places")
equal(view.ads_electricityNightPrice.state, 11, "default night price selected")
page:onElectricityNightPriceChanged(35)
equal(page.pendingConfig.electricityNightPrice, 0.34, "night price selection updates the draft")
page:onElectricityDualRateChanged(BinaryOptionElement.STATE_LEFT)
equal(view.ads_electricityDayPrice.disabled, false, "day rate available in single-rate mode")
equal(view.ads_electricityNightPrice.disabled, true, "night rate is disabled in single-rate mode")
page:onElectricityDayPriceChanged(1)
page:onElectricityEnabledChanged(BinaryOptionElement.STATE_LEFT)
equal(view.ads_electricityDayPrice.disabled, true, "day rate disabled when pricing is off")
equal(view.ads_electricityNightPrice.disabled, true, "night rate disabled when pricing is off")
equal(tariffs.DAY_PRICE, 0.20, "pending edits have no immediate effect")

local flushes = {}
ADS_Electricity = {flushAll = function()
    table.insert(flushes, {tariffs.ENABLED, tariffs.DUAL_RATE, tariffs.DAY_PRICE, tariffs.NIGHT_PRICE,
        ADS_Config.ELECTRICAL.MOBILE_CHARGER_BATTERY_AH, ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER,
        ADS_Config.ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR})
end}
page:onFrameClose()
equal(#flushes, 1, "host settles once for the four fields changed together")
equal(flushes[1][1], true, "flush sees old enabled flag")
equal(flushes[1][2], true, "flush sees old tariff mode")
equal(flushes[1][3], 0.20, "flush sees old day rate")
equal(flushes[1][4], 0.10, "flush sees old night rate")
equal(tariffs.DAY_PRICE, 0, "host accepts zero price")
equal(tariffs.NIGHT_PRICE, 0.34, "host retains the selected night price in single-rate mode")
equal(broadcast.electricityEnabled, false, "host broadcasts off flag")

local remote = {getIsServer = function() return false end}
local requestStream = {}
ADS_SettingsChangeEvent.new({electricityEnabled = true, electricityDualRate = false,
    electricityDayPrice = 0.216, electricityNightPrice = 10,
    mobileChargerBattery = 150, equipmentNeedsPower = false, batteryUsableCapacityFactor = 0.6}):writeStream(requestStream)
admin = false
ADS_SettingsChangeEvent.emptyNew():readStream(requestStream, remote)
equal(#flushes, 1, "unauthorized edits never settle or mutate settings")
equal(tariffs.ENABLED, false, "unauthorized edits leave cost calculation off")
admin = true
requestStream.index = nil
ADS_SettingsChangeEvent.emptyNew():readStream(requestStream, remote)
equal(requestStream.index, #requestStream, "request stream consumes all fields")
equal(#flushes, 2, "admin prices and toggle settle once")
equal(flushes[2][5], defaults.mobileChargerBattery, "flush precedes the charger capacity change")
equal(flushes[2][6], defaults.equipmentNeedsPower, "flush precedes the equipment power change")
equal(flushes[2][7], defaults.batteryUsableCapacityFactor, "the target battery still has its old capacity during settlement")
equal(tariffs.DAY_PRICE, 0.22, "server rounds price to cents")
equal(tariffs.NIGHT_PRICE, 2, "server clamps upper bound")
equal(broadcast.electricityDualRate, false, "broadcast retains false")
equal(broadcast.electricityDayPrice, 0.22, "broadcast uses normalized price")
equal(ADS_SettingsSyncEvent.applyConfigValues({electricityDayPrice = 0.219}), false, "normalized unchanged setting")
equal(#flushes, 2, "normalized unchanged setting does not settle")

local snapshot = {}
broadcast:writeStream(snapshot)
server, g_server, g_currentMission.isMasterUser = false, nil, false
ADS_SettingsSyncEvent.applyConfigValues(defaults)
ADS_SettingsSyncEvent.emptyNew():readStream(snapshot, {getIsServer = function() return true end})
equal(snapshot.index, #snapshot, "snapshot stream consumes all fields")
equal(tariffs.DAY_PRICE, 0.22, "client receives updated tariff")
equal(#flushes, 2, "client replication never settles electricity")
page:updateADSSettings(view)
equal(view.ads_electricityEnabled.disabled, true, "non-admin cannot change electricity costs")
equal(view.ads_electricityDualRate.disabled, true, "non-admin cannot change tariff mode")
equal(view.ads_electricityDayPrice.disabled, true, "non-admin cannot change day price")
equal(view.ads_electricityNightPrice.disabled, true, "non-admin cannot change night price")

server, g_server = true, host
local xml = files["tariffSave/advancedDamageSystem.xml"].values
local xmlRoot = "advancedDamageSystem.ELECTRICITY_"
equal(xml[xmlRoot .. "DUAL_RATE"], false, "XML retains false after an admin edit")
equal(xml[xmlRoot .. "DAY_PRICE"], 0.22, "XML stores normalized price")
equal(xml[xmlRoot .. "DAY_START_HOUR"], nil, "start hour is not user-configurable")
xml[xmlRoot .. "DAY_PRICE"] = -0.5
xml[xmlRoot .. "NIGHT_PRICE"] = 0/0
ADS_Config._loaded = nil
ADS_Config.loadFromXMLFile()
equal(tariffs.DAY_PRICE, 0, "XML clamps lower bound")
equal(tariffs.NIGHT_PRICE, 0.10, "XML falls back on invalid price")
equal(#flushes, 2, "startup XML load does not settle electricity")

page:onResetSettingsClicked()
confirmation(true)
equal(#flushes, 3, "reset settles once before restoring tariffs")
equal(flushes[3][2], false, "reset settles in previous tariff mode")
equal(flushes[3][3], 0, "reset settles at previous price")
equal(flushes[3][5], 150, "reset settles before restoring charger capacity")
equal(flushes[3][6], false, "reset settles before restoring equipment power")
equal(tariffs.ENABLED, true, "reset restores default cost toggle")
equal(tariffs.DUAL_RATE, true, "reset restores default tariff mode")
equal(tariffs.DAY_PRICE, 0.20, "reset restores day price")
equal(tariffs.NIGHT_PRICE, 0.10, "reset restores night price")

local defaultFile = files["tariffSave/advancedDamageSystem.xml"].values
for _, key in ipairs({"ENABLED", "DUAL_RATE", "DAY_PRICE", "NIGHT_PRICE"}) do
    defaultFile[xmlRoot .. key] = nil
end
dofile("scripts/ADS_Config.lua")
ADS_Config.loadFromXMLFile()
equal(ADS_Config.ELECTRICITY.ENABLED, true, "legacy save uses the default cost toggle")
equal(ADS_Config.ELECTRICITY.DUAL_RATE, true, "legacy save uses the default tariff mode")
equal(ADS_Config.ELECTRICITY.DAY_PRICE, 0.20, "legacy save uses the default day price")
equal(ADS_Config.ELECTRICITY.NIGHT_PRICE, 0.10, "legacy save uses the default night price")
equal(#flushes, 3, "legacy startup never settles electricity")

print("ADS_ElectricitySettingsTest: PASS")
