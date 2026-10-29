-- Localized workshop notification routing tests.
-- Run with Lua 5.1: dofile("tests/ADS_WorkshopNotificationEventTest.lua")

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, expected, actual))
    end
end

function Class(class)
    return {__index = class}
end

Event = {}
function Event.new(mt)
    return setmetatable({}, mt)
end

MessageType = {}
function nextMessageTypeId()
    return 1
end
function InitEventClass()
end

local vehicle = {isServer = true}
function vehicle:getIsSynchronized()
    return true
end
function vehicle:getOwnerFarmId()
    return 4
end
function vehicle:reconcileEffectLifecycle()
end
vehicle.spec_AdvancedDamageSystem = {}
-- The served farm of a vehicle without a listed-vehicle customer is its owner.
ADS_Workshop = {getServiceFarmId = function(target) return target:getOwnerFarmId() end}

local notifications = {}
local currentFarmId = 4
g_currentMission = {
    getFarmId = function()
        return currentFarmId
    end,
    hud = {
        addSideNotification = function(_, _, text)
            notifications[#notifications + 1] = text
        end
    }
}

local translations = {}
g_i18n = {
    getText = function(_, key)
        return translations[key] or key
    end
}

local broadcastEvent = nil
g_server = {
    broadcastEvent = function(_, event)
        broadcastEvent = event
    end
}

g_messageCenter = {publish = function()
end}
g_farmManager = {}

dofile("scripts/events/ADS_VehicleChangeStatusEvent.lua")

translations = {
    result = "%s: Осмотр завершён. Начинаются работы: %s.",
    action = "ремонт",
    target = "радиатор"
}
ADS_VehicleChangeStatusEvent.sendLocalized(
    vehicle,
    "result",
    {"Трактор: 9", "$l10n_action — $l10n_target"}
)
local localizedEvent = broadcastEvent
assertEqual(#notifications, 1, "the listen-server owner receives one notification")
assertEqual(notifications[1],
    "Трактор: 9: Осмотр завершён. Начинаются работы: ремонт — радиатор.",
    "the host localizes the structured payload")

notifications = {}
translations = {
    result = "%s: Inspection complete. Work starting: %s.",
    action = "repair",
    target = "radiator"
}
local serverConnection = {getIsServer = function()
    return true
end}
broadcastEvent:run(serverConnection)
assertEqual(notifications[1],
    "Трактор: 9: Inspection complete. Work starting: repair — radiator.",
    "the receiving client uses its own localization")

local writtenVehicle = nil
local writtenText = nil
NetworkUtil = {
    writeNodeObject = function(_, value)
        writtenVehicle = value
    end,
    readNodeObject = function()
        return writtenVehicle
    end
}
function streamWriteString(_, value)
    writtenText = value
end
function streamReadString()
    return writtenText
end
broadcastEvent:writeStream(1, serverConnection)
notifications = {}
ADS_VehicleChangeStatusEvent.emptyNew():readStream(1, serverConnection)
assertEqual(notifications[1],
    "Трактор: 9: Inspection complete. Work starting: repair — radiator.",
    "the existing vehicle/string stream pair round-trips the payload")

notifications = {}
ADS_VehicleChangeStatusEvent.new(vehicle, "Legacy message"):run(serverConnection)
assertEqual(notifications[1], "Legacy message", "legacy plain strings remain compatible")

notifications = {}
ADS_VehicleChangeStatusEvent.new(vehicle, "ADS_L10N_V1:bad"):run(serverConnection)
assertEqual(#notifications, 0, "a malformed tagged payload is discarded safely")

currentFarmId = 7
ADS_VehicleChangeStatusEvent.sendLocalized(vehicle, "result", {"Vehicle", "Work"})
assertEqual(#notifications, 0, "another farm never receives the notification")

broadcastEvent = nil
localizedEvent:run({getIsServer = function()
    return false
end})
assertEqual(broadcastEvent, nil,
    "a client cannot relay a server-authoritative localized notification")

print("ADS_WorkshopNotificationEventTest: PASS")
