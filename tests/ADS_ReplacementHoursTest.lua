-- Replacement-hours record tests: recording the replacement stamp of a
-- consumable by hand, the network request that carries it and the spinner
-- logic of the dialog that asks for it.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ReplacementHoursTest.lua")

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format(
            "%s: expected %s, got %s",
            message,
            tostring(expected),
            tostring(actual)
        ))
    end
end

local function assertNear(actual, expected, tolerance, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
        error(string.format(
            "%s: expected %s, got %s",
            message,
            tostring(expected),
            tostring(actual)
        ))
    end
end

unpack = unpack or table.unpack

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        local result = tonumber(value)
        if result == nil then
            result = tonumber(fallback) or 0
        end
        if minValue ~= nil then
            result = math.max(result, minValue)
        end
        if maxValue ~= nil then
            result = math.min(result, maxValue)
        end
        return result
    end,
    getVehicleCapability = function()
        return false
    end
}

ADS_Components = {
    hasComponentSystem = function()
        return true
    end,
    getComponentSystemResource = function()
        return 1.0
    end
}

ADS_VehicleProfile = {
    getFluidCapacity = function()
        return 100
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")

local M = ADS_Consumables

local function makeVehicle(options)
    local vehicle = {
        isServer = options.isServer ~= false,
        spec_AdvancedDamageSystem = {
            realOperatingTime = options.operatingHours * 60 * 60 * 1000,
            consumables = {
                motorOil = {
                    level = 1.0,
                    quality = 1.0,
                    tier = "ORIGINAL",
                    lastReplacementOperatingHours = options.recordedHours
                },
                airFilter = {
                    clogging = 0.0,
                    tier = "ORIGINAL",
                    installed = true,
                    lastReplacementOperatingHours = options.recordedHours
                }
            }
        }
    }

    function vehicle:getIsSynchronized()
        return true
    end
    function vehicle:getOwnerFarmId()
        return 1
    end

    return vehicle
end

local function getRecordedHours(vehicle, consumableKey)
    return vehicle.spec_AdvancedDamageSystem.consumables[consumableKey]
        .lastReplacementOperatingHours
end

-- ==========================================================
--                     RECORDING THE STAMP
-- ==========================================================

local vehicle = makeVehicle({operatingHours = 300.2, recordedHours = 120.5})
assertEqual(M.setReplacementHours(vehicle, "motorOil", 250.7), true,
    "a replacement stamp inside the operating history is accepted")
assertNear(getRecordedHours(vehicle, "motorOil"), 250.7, 0.0001,
    "the accepted stamp is stored as given")

assertEqual(M.setReplacementHours(vehicle, "motorOil", 400.0), true,
    "a stamp above the current reading is still accepted")
assertNear(getRecordedHours(vehicle, "motorOil"), 300.2, 0.0001,
    "a replacement cannot be recorded in the future")

assertEqual(M.setReplacementHours(vehicle, "motorOil", -12.0), true,
    "a negative stamp is still accepted")
assertEqual(getRecordedHours(vehicle, "motorOil"), 0,
    "a replacement cannot be recorded before the first operating hour")

assertEqual(M.setReplacementHours(vehicle, "radiator", 100.0), false,
    "a consumable without a replacement counter is rejected")
assertEqual(M.setReplacementHours(vehicle, "motorOil", nil), false,
    "a missing value is rejected")
assertEqual(M.setReplacementHours(vehicle, "motorOil", "later"), false,
    "a non-numeric value is rejected")
assertEqual(M.setReplacementHours(nil, "motorOil", 10.0), false,
    "a missing vehicle is rejected")
assertEqual(getRecordedHours(vehicle, "motorOil"), 0,
    "rejected values leave the stored stamp untouched")

local freshVehicle = makeVehicle({operatingHours = 10.0})
assertEqual(M.setReplacementHours(freshVehicle, "airFilter", 9.5), true,
    "a part that was never recorded accepts a stamp")
assertNear(getRecordedHours(freshVehicle, "airFilter"), 9.5, 0.0001,
    "the first stamp of a part is stored")

-- ==========================================================
--                    NETWORK REQUEST
-- ==========================================================

-- The engine builds a metatable that resolves methods from the class table.
Class = function(class, base)
    return {__index = class}
end

Event = {}
function Event.new(mt)
    return setmetatable({}, mt)
end
function InitEventClass()
end

g_currentModDirectory = ""
g_gui = {
    showDialog = function()
    end
}

g_i18n = {
    getText = function(_, key)
        if key == "ads_ws_hours_unit" then
            return "h"
        end
        if key == "ads_replacement_hours_elapsed" then
            return "elapsed %s"
        end
        return key
    end
}

local writtenStrings = {}
local writtenFloats = {}

function streamWriteString(_, value)
    table.insert(writtenStrings, value)
end
function streamReadString()
    return table.remove(writtenStrings, 1)
end
function streamWriteFloat32(_, value)
    table.insert(writtenFloats, value)
end
function streamReadFloat32()
    return table.remove(writtenFloats, 1)
end

NetworkUtil = {
    writeNodeObject = function()
    end,
    readNodeObject = function()
        return nil
    end
}

local broadcastEvent = nil
g_server = {
    broadcastEvent = function(_, event)
        broadcastEvent = event
    end
}
g_client = nil

dofile("scripts/events/ADS_ConsumableActionEvent.lua")
dofile("gui/dialogs/ADS_ReplacementHoursDialog.lua")

local hostVehicle = makeVehicle({operatingHours = 300.2, recordedHours = 120.5})
assertEqual(ADS_ConsumableActionRequestEvent.send(
    hostVehicle,
    "motorOil",
    "setReplacementHours",
    320.0
), true, "the server applies a replacement-hours request")
assertNear(getRecordedHours(hostVehicle, "motorOil"), 300.2, 0.0001,
    "the server clamps the requested stamp")
assertEqual(broadcastEvent.operation, "setReplacementHours",
    "the applied request is broadcast as a replacement-hours action")
assertNear(broadcastEvent.value, 300.2, 0.0001,
    "the broadcast carries the clamped stamp")

local clientVehicle = makeVehicle({operatingHours = 300.2, recordedHours = 120.5, isServer = false})
NetworkUtil.readNodeObject = function()
    return clientVehicle
end
broadcastEvent:writeStream(1, nil)
local clientEvent = ADS_ConsumableActionSyncEvent.emptyNew()
clientEvent:readStream(1, {getIsServer = function()
    return true
end})
assertNear(getRecordedHours(clientVehicle, "motorOil"), 300.2, 0.0001,
    "a client receives the synchronized stamp")

-- ==========================================================
--                      DIALOG SWITCHER
-- ==========================================================

local function assertTrue(value, message)
    if value ~= true then
        error(message)
    end
end

MessageDialog = {
    new = function(target, customMt)
        return setmetatable({}, customMt or {})
    end,
    onClose = function()
    end
}

local function makeTextStub()
    return {
        setText = function(self, text)
            self.text = text
        end
    }
end

local function makeOptionStub()
    return {
        texts = {},
        state = 0,
        setTexts = function(self, texts)
            self.texts = texts
        end,
        setState = function(self, state)
            self.state = state
        end,
        getState = function(self)
            return self.state
        end
    }
end

local function makeDialog(recordedHours, operatingHours)
    local dialog = ADS_ReplacementHoursDialog.new(nil, nil)
    dialog.vehicle = makeVehicle({
        operatingHours = operatingHours or 300.2,
        recordedHours = recordedHours
    })
    dialog.consumableKey = "motorOil"
    dialog.consumableTitle = "Motor oil"
    dialog.closed = false
    dialog.close = function(self)
        self.closed = true
    end

    dialog.vehicleNameText = makeTextStub()
    dialog.consumableTitleText = makeTextStub()
    dialog.recordedValueText = makeTextStub()
    dialog.elapsedText = makeTextStub()
    dialog.hourOption = makeOptionStub()

    dialog:updateContent()
    return dialog
end

local recordedDialog = makeDialog(120.5)
assertNear(recordedDialog.selectedHours, 120.5, 0.0001,
    "the dialog opens on the recorded replacement hours")
assertNear(recordedDialog.hourValues[recordedDialog.hourOption.state], 120.5, 0.0001,
    "the switcher stands on the recorded value")
assertEqual(recordedDialog.elapsedText.text, "elapsed 179.7 h",
    "the dialog shows the operating time since the edited replacement")

local unrecordedDialog = makeDialog(nil)
assertNear(unrecordedDialog.selectedHours, 300.2, 0.0001,
    "a consumable without a record opens on the current operating hours")
assertEqual(unrecordedDialog.hourOption.state, #unrecordedDialog.hourValues,
    "the switcher stands on the current reading without a record")
assertEqual(unrecordedDialog.recordedValueText.text, "ads_replacement_hours_no_record",
    "the record section reports the missing record")

local values = unrecordedDialog.hourValues
assertEqual(values[1], 0, "the switcher starts at the first operating hour")
assertEqual(values[2], 0.1, "the switcher steps in tenths of an hour")
assertNear(values[#values], 300.2, 0.0001, "the switcher ends on the current reading")
for index = 2, #values do
    assertTrue(values[index] > values[index - 1],
        "the switcher values ascend without duplicates")
end

-- A record between two grid points keeps its exact reading, so opening the
-- dialog never silently moves a replacement that the player recorded.
local offGridDialog = makeDialog(120.4567)
local exactRecord = false
for _, value in ipairs(offGridDialog.hourValues) do
    if math.abs(value - 120.4567) < 1e-9 then
        exactRecord = true
        break
    end
end
assertTrue(exactRecord, "an off-grid record stays selectable")
assertNear(offGridDialog.selectedHours, 120.4567, 1e-9,
    "the dialog keeps the exact recorded reading")

local steppedDialog = makeDialog(120.5)
-- The widget moves its own state before it reports the click.
steppedDialog.hourOption:setState(steppedDialog.hourOption.state + 10)
steppedDialog:onClickHoursOption(steppedDialog.hourOption:getState())
assertNear(steppedDialog.selectedHours,
    steppedDialog.hourValues[steppedDialog.hourOption.state], 0.0001,
    "picking a switcher entry selects that reading")
assertEqual(steppedDialog.selectedHours, 121.5,
    "ten switcher steps move the reading by exactly one hour")
assertEqual(steppedDialog.elapsedText.text, "elapsed 178.7 h",
    "the elapsed readout follows the selected reading")

local nowDialog = makeDialog(120.5)
nowDialog:onClickNow()
assertNear(nowDialog.selectedHours, 300.2, 0.0001,
    "the Now button records the replacement at the current reading")
assertEqual(nowDialog.hourOption.state, #nowDialog.hourValues,
    "the Now button selects the last switcher entry")
assertEqual(nowDialog.elapsedText.text, "elapsed 0.0 h",
    "a replacement recorded as done now shows no elapsed time")

-- A very long operating history coarsens the grid instead of listing ten
-- thousand options.
local longHistoryDialog = makeDialog(nil, 2000.0)
assertEqual(longHistoryDialog.hourValues[2], 0.5,
    "a long operating history coarsens the switcher step")
assertNear(longHistoryDialog.hourValues[#longHistoryDialog.hourValues], 2000.0, 0.0001,
    "the coarsened switcher still ends on the current reading")

-- A record above the reachable range (a stale savegame) opens on the closest
-- reading the vehicle has actually shown.
local staleDialog = makeDialog(400.0)
assertNear(staleDialog.selectedHours, 300.2, 0.0001,
    "a record beyond the current reading opens on the current reading")
assertEqual(staleDialog.hourOption.state, #staleDialog.hourValues,
    "the stale record falls back to the last switcher entry")

local applyVehicle = makeVehicle({operatingHours = 300.2, recordedHours = 120.5})
local sentRequest = nil
ADS_ConsumableActionRequestEvent = {
    send = function(sentVehicle, consumableKey, operation, hours)
        sentRequest = {
            vehicle = sentVehicle,
            consumableKey = consumableKey,
            operation = operation,
            hours = hours
        }
        return true
    end
}

local applyDialog = makeDialog(120.5)
applyDialog.vehicle = applyVehicle
applyDialog.hourOption:setState(applyDialog.hourOption.state + 10)
applyDialog:onClickHoursOption(applyDialog.hourOption:getState())
applyDialog:onClickApply()
assertEqual(sentRequest.operation, "setReplacementHours",
    "applying the dialog sends a replacement-hours request")
assertEqual(sentRequest.consumableKey, "motorOil", "the request names the consumable")
assertEqual(sentRequest.vehicle, applyVehicle, "the request targets the inspected vehicle")
assertNear(sentRequest.hours, 121.5, 0.0001, "the request carries the selected reading")
assertEqual(applyDialog.closed, true, "applying the dialog closes it")

print("ADS_ReplacementHoursTest: PASS")

