-- IOT must scale presentation only, including after resets, saves and clock changes.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ServiceIntervalIOTTest.lua")
local function near(actual, expected)
    assert(math.abs(actual - expected) < 0.00001, tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value) or fallback or 0
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end
}
MotorState = {ON = 1, OFF = 0}
g_modIsLoaded = {FS25_ingameTimeOperatingHours = true}
g_currentMission = {missionInfo = {timeScale = 5}, getIsServer = function() return true end}
g_i18n = {getText = function(_, key)
    if key == "ads_service_interval_iot_hint" then return "* IOT: x%g" end
    if key == "ads_spec_service_interval_format" then return "Every %s h" end
    return "h"
end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_VehicleState.lua")
local M = ADS_Maintenance
local hour = 3600000

local function vehicle(realHours, displayedHours)
    local v = {isServer = true, operatingTime = displayedHours * hour, motorState = MotorState.ON,
        spec_AdvancedDamageSystem = {realOperatingTime = realHours * hour, adsDirtyFlag_maintenance = 1}}
    function v:getOperatingTime() return self.operatingTime end
    function v:setOperatingTime(value) self.operatingTime = value end
    function v:getMotorState() return self.motorState end
    function v:raiseDirtyFlags() end
    function v:getServiceInterval() return M.getServiceInterval(self) end
    function v:getServiceIntervalElapsedHours() return M.getServiceIntervalElapsedHours(self) end
    M.initializeState(v)
    return v
end

local v = vehicle(0, 0)
ADS_VehicleState.updateOperatingTime(v, hour)
near(v.operatingTime / hour, 5)
near(v.spec_AdvancedDamageSystem.realOperatingTime / hour, 1)
near(v:getServiceIntervalElapsedHours(), 1)
near(v:getServiceInterval(), 5)
assert(ADS_Utils.formatServiceInterval(v) == "5.0 / 25.0 h")
assert(ADS_Utils.getFormattedServiceIntervalText(v) == "Every 25 h")

-- Changing acceleration must neither rewrite elapsed real hours nor the limit.
g_currentMission.missionInfo.timeScale = 10
near(v:getServiceIntervalElapsedHours(), 1)
assert(ADS_Utils.formatServiceInterval(v) == "10.0 / 50.0 h")
ADS_VehicleState.updateOperatingTime(v, hour)
near(v.operatingTime / hour, 15)
near(v:getServiceIntervalElapsedHours(), 2)
assert(ADS_Utils.formatServiceInterval(v) == "20.0 / 50.0 h")
v.motorState = MotorState.OFF
ADS_VehicleState.updateOperatingTime(v, hour)
near(v:getServiceIntervalElapsedHours(), 2)
v.motorState = MotorState.ON

M.updateServiceInterval(v, 8, true, true)
near(v.spec_AdvancedDamageSystem.serviceIntervalResetOperatingHours, 2)
near(v:getServiceIntervalElapsedHours(), 0)
ADS_VehicleState.updateOperatingTime(v, hour / 2)
near(v:getServiceIntervalElapsedHours(), 0.5)
assert(ADS_Utils.formatServiceInterval(v) == "5.0 / 80.0 h")

-- Fleet scaling uses real hours too and retains the elapsed fraction.
ADS_Main = {vehicles = {v}}
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 0.5
assert(M.rescaleServiceIntervals() == 1)
near(v:getServiceInterval(), 16)
near(v:getServiceIntervalElapsedHours(), 1)
near(v.spec_AdvancedDamageSystem.realOperatingTime / hour, 2.5)

local values = {}
local xml = {
    setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key, fallback) if values[key] == nil then return fallback end return values[key] end
}
M.saveState(v, xml, "v")
assert(values["v#serviceIntervalUsesRealHours"] == true)
g_currentMission.missionInfo.timeScale = 30
local loaded = vehicle(2.5, 20)
M.loadState(loaded, xml, "v")
near(loaded:getServiceIntervalElapsedHours(), 1)
near(loaded:getServiceInterval(), 16)
assert(ADS_Utils.formatServiceInterval(loaded) == "30.0 / 480.0 h")

-- Initial and dirty streams send real hours/origins, never scaled presentation.
local stream, cursor = {}, 1
for _, kind in ipairs({"String", "Bool", "Float32", "Int32"}) do
    local streamKind = kind
    _G["streamWrite" .. kind] = function(_, value)
        stream[#stream + 1] = {kind = streamKind, value = value}
        return value
    end
    _G["streamRead" .. kind] = function()
        local entry = stream[cursor]
        assert(entry.kind == streamKind, "Stream type/order mismatch")
        cursor = cursor + 1
        return entry.value
    end
end
bitAND = function(a, b) return a == b and a or 0 end
v.spec_AdvancedDamageSystem.adsDirtyFlag_vehicleState = 1
for _, update in ipairs({false, true}) do
    stream, cursor = {}, 1
    local client = vehicle(0, 0)
    client.isServer = false
    if update then
        ADS_VehicleState.writeUpdateStream(v, 1, 1)
        M.writeUpdateStream(v, 1, 1)
        ADS_VehicleState.readUpdateStream(client, 1)
        M.readUpdateStream(client, 1)
    else
        ADS_VehicleState.writeStream(v, 1)
        M.writeStream(v, 1)
        ADS_VehicleState.readStream(client, 1)
        M.readStream(client, 1)
    end
    assert(cursor == #stream + 1)
    near(client:getServiceIntervalElapsedHours(), 1)
    near(client.spec_AdvancedDamageSystem.realOperatingTime / hour, 2.5)
    assert(ADS_Utils.formatServiceInterval(client) == "30.0 / 480.0 h")
end

-- Migrate older odometer origins once; later clock changes cannot reconvert them.
values["v#serviceIntervalUsesRealHours"] = nil
values["v#serviceIntervalResetOperatingHours"] = 15
g_currentMission.missionInfo.timeScale = 5
M.loadState(loaded, xml, "v")
near(loaded:getServiceIntervalElapsedHours(), 1)
M.saveState(loaded, xml, "v")
g_currentMission.missionInfo.timeScale = 10
M.loadState(loaded, xml, "v")
near(loaded:getServiceIntervalElapsedHours(), 1)
values["v#serviceIntervalResetOperatingHours"] = nil
values["v#lastMaintenanceOperatingHours"] = 0.5
M.loadState(loaded, xml, "v")
near(loaded:getServiceIntervalElapsedHours(), 2)

-- No IOT and invalid/missing clock values keep unscaled, finite output.
g_modIsLoaded = {}
assert(ADS_Utils.formatServiceInterval(v) == "1.0 / 16.0 h")
g_modIsLoaded.FS25_ingameTimeOperatingHours = true
for _, scale in ipairs({0, -1, math.huge, "invalid"}) do
    g_currentMission.missionInfo.timeScale = scale
    near(ADS_Utils.getServiceIntervalDisplayScale(), 1)
end
g_currentMission.missionInfo = nil
near(ADS_Utils.getServiceIntervalDisplayScale(), 1)
g_currentMission.missionInfo = {timeScale = 5}

-- Dialog values and outgoing requests stay real. The orange hint shares the
-- black block, and repeatedly opening/refreshing never accumulates its height.
Class = function(class) return {__index = class} end
MessageDialog = {}
g_currentModDirectory = ""
dofile("gui/dialogs/ADS_ServiceIntervalDialog.lua")
local function element(y, height)
    return {
        position = {0, y or 0}, size = {600, height or 22},
        setPosition = function(self, x, value) self.position[2] = value end,
        setSize = function(self, width, value) self.size[2] = value end,
        setText = function(self, text) self.text = text end,
        setVisible = function(self, visible) self.visible = visible end
    }
end
local dialog = setmetatable({vehicle = v, intervalValues = {5, 16},
    dialogElement = element(0, 516), headerIcon = element(352), titleText = element(377),
    vehicleNameText = element(353), counterSection = element(236), intervalSection = element(106),
    hintBox = element(20, 62), hintSurface = element(0, 62), hintText = element(8, 46),
    iotHintText = element(8, 46), counterValueText = element(),
    intervalOption = {
        setTexts = function(self, texts) self.texts = texts end,
        setState = function(self, state) self.state = state end
    }}, {__index = ADS_ServiceIntervalDialog})
dialog:updateContent()
assert(dialog.iotHintText.visible and dialog.iotHintText.text == "* IOT: x5")
assert(dialog.counterValueText.text == "1.0 h")
assert(dialog.intervalOption.texts[2] == "16.0 h" and dialog.selectedInterval == 16)
near(dialog.dialogElement.size[2], 578)
near(dialog.hintBox.size[2], 124)
near(dialog.hintSurface.size[2], 124)
near(dialog.hintBox.position[2], 20)
near(dialog.hintText.position[2], 70)
dialog:updateContent()
near(dialog.dialogElement.size[2], 578)
near(dialog.hintBox.size[2], 124)
local sent
ADS_ServiceIntervalRequestEvent = {send = function(...) sent = {...} end}
dialog:onClickApply()
assert(sent[1] == v and sent[2] == 16 and sent[3] == true and sent[4] == false)
dialog:onClickReset()
assert(sent[1] == v and sent[2] == 0 and sent[3] == false and sent[4] == true)
g_modIsLoaded = {}
dialog:updateContent()
assert(not dialog.iotHintText.visible)
near(dialog.dialogElement.size[2], 516)
near(dialog.counterSection.position[2], 236)
near(dialog.hintBox.size[2], 62)
near(dialog.hintSurface.size[2], 62)
near(dialog.hintText.position[2], 8)

print("ADS service interval IOT tests passed")
