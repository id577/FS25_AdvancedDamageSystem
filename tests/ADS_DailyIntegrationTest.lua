-- Move only the retired prototypes to the integrated truck at load time.
g_currentModName, g_currentModDirectory = "FS25_AdvancedDamageSystem", "/ads/"
g_modIsLoaded = {}
local spec = "spec_" .. g_currentModName .. ".adsDailyShutters"
local function noop() end
local function no() return false end
Event, Class, InitEventClass, addModEventListener = {}, noop, noop, noop
XMLValueType = {BOOL = 1}
Vehicle = {xmlSchemaSavegame = {register = noop}}
VehicleSystem = {loadVehicleFromXML = function(_, xml, key, reset)
    return xml:getValue(key .. "#filename"), reset
end}
Utils = {prependedFunction = function(original, before)
    return function(...)
        before(...)
        return original(...)
    end
end}
local available = true
g_storeManager = {getItemByXMLFilename = function(_, file)
    assert(file == "/ads/objects/ivecoDaily/daily.xml")
    if available then return {} end
end}
dofile("scripts/items/ADS_DailyShutters.lua")
local M = ADS_DailyShutters
M.initSpecialization()

local key = "vehicles.vehicle(0)"
local xml = {
    getValue = function(self, field, fallback)
        if self[field] == nil then return fallback end
        return self[field]
    end,
    setValue = function(self, field, value) self[field] = value end,
    hasProperty = function(self, path) return self[path .. "#ShutterAir"] ~= nil end
}
local function load(name, file)
    xml[key .. "#modName"] = name
    xml[key .. "#filename"] = "$moddir$" .. name .. "/" .. file
    local path, reset = VehicleSystem:loadVehicleFromXML(xml, key, true)
    assert(reset and path == xml[key .. "#filename"])
    return path
end
for _, old in ipairs({"FS25_IVECO_Daily_4x4", "FS25_ADSDailyTest"}) do
    g_modIsLoaded[old] = true
    assert(load(old, "daily.xml") == "$moddir$" .. old .. "/daily.xml")
    g_modIsLoaded[old] = false
    available = false
    assert(load(old, "daily.xml") == "$moddir$" .. old .. "/daily.xml")
    available = true
    assert(load(old, "other.xml") == "$moddir$" .. old .. "/other.xml")
    assert(load(old, "daily.xml") == "$moddir$FS25_AdvancedDamageSystem/objects/ivecoDaily/daily.xml")
    assert(xml[key .. "#modName"] == g_currentModName)
end
assert(load("AnotherMod", "daily.xml") == "$moddir$AnotherMod/daily.xml")

I3DUtil = {indexToObject = noop}
local function truck()
    local t = {[spec] = {}, isServer = true, getNextDirtyFlag = noop, setAnimationTime = function(self, name, value)
        self[name] = value
    end}
    M.onLoad(t)
    return t
end
local v = truck()
local legacy = key .. ".FS25_IVECO_Daily_4x4.dailyShutters"
xml[legacy .. "#ShutterAir"] = true
M.onPostLoad(v, {key = key, xmlFile = xml})
assert(v.ShutterAir == 1 and v.ShutterTools == nil)
M.saveToXMLFile(v, xml, key .. "." .. g_currentModName .. ".adsDailyShutters")
xml[legacy .. "#ShutterAir"] = false
local reload = truck()
M.onPostLoad(reload, {key = key, xmlFile = xml})
assert(reload.ShutterAir == 1 and reload.ShutterTools == nil)

local stream = {}
function streamWriteBool(s, v) table.insert(s, v) end
function streamReadBool(s) return table.remove(s, 1) end
streamWriteUIntN, streamReadUIntN = streamWriteBool, streamReadBool
v.getAnimationTime = function(self, name) return self[name] or 0 end
M.onWriteStream(v, stream, {getIsServer = no})
assert(#stream == 10)
local client = truck()
client.isServer = false
M.onReadStream(client, stream, {getIsServer = function() return true end})
assert(#stream == 0 and client.ShutterAir == 1 and client.ShutterCharge == 0)
