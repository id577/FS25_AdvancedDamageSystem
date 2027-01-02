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

local reconcileCalls = 0
local vehicle = {isServer = true}
function vehicle:getIsSynchronized()
    return true
end
function vehicle:getOwnerFarmId()
    return 4
end
function vehicle:reconcileEffectLifecycle()
    reconcileCalls = reconcileCalls + 1
end
vehicle.spec_AdvancedDamageSystem = {}

local invalidatedVehicles = {}
ADS_VehiclePerformance = {
    invalidateResolvedEffects = function(target)
        invalidatedVehicles[#invalidatedVehicles + 1] = target
    end
}
ADS_Maintenance = {
    getVehicleSpec = function(target)
        if target == nil then return nil end
        if target.spec_AdvancedDamageSystem ~= nil then return target.spec_AdvancedDamageSystem end
        local spec = target.spec_AdvancedDamageSystemImplement
        if spec ~= nil and spec.implementCapabilities ~= nil
            and spec.implementCapabilities.tillageProfile ~= nil
            and spec.implementCapabilities.tillageProfile ~= "none" then
            return spec
        end
        return nil
    end
}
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

local publishedEvents = {}
g_messageCenter = {publish = function(_, messageType, arg)
    publishedEvents[#publishedEvents + 1] = {messageType = messageType, vehicle = arg}
end}
g_farmManager = {}

dofile("scripts/ADS_Utils.lua")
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

local cards = {}
ADS_Hud = {showSideNotice = function(title, body, kind, icon)
    cards[#cards + 1] = {title = title, body = body, kind = kind, icon = icon}
    return true
end}
translations.ads_ws_notification_work_completed = "%s : Tous les travaux sont terminés."
ADS_VehicleChangeStatusEvent.sendLocalized(vehicle,
    "ads_ws_notification_work_completed", {"Tracteur : 9"})
assertEqual(#notifications, 1, "the native notification is skipped when the card consumes the notice")
assertEqual(#cards, 1, "the host receives one card")
assertEqual(cards[1].title, "Tracteur : 9", "the complete subject is shown as the title")
assertEqual(cards[1].body, "Tous les travaux sont terminés.", "the body omits the repeated subject")
assertEqual(cards[1].kind, "success", "work completion uses the success accent")
assertEqual(cards[1].icon, "done", "work completion uses the completion icon")

local workCompletedEvent = broadcastEvent
g_dedicatedServer = {}
workCompletedEvent:run(serverConnection)
g_dedicatedServer = nil
currentFarmId = 7
workCompletedEvent:run(serverConnection)
assertEqual(#cards, 1, "a headless server and unrelated farm do not receive the card")
currentFarmId = 4
ADS_Hud = nil
broadcastEvent = localizedEvent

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

-- Tillage implement without reconcileEffectLifecycle must not crash on MP clients
-- and must invalidate resolved effects, notify owner, and publish status message.
local implement = {
    isServer = true,
    spec_AdvancedDamageSystemImplement = {
        implementCapabilities = {tillageProfile = "plow"}
    }
}
function implement:getIsSynchronized()
    return true
end
function implement:getOwnerFarmId()
    return 4
end

local expectedImplementReconcileCalls = reconcileCalls
currentFarmId = 4
notifications = {}
invalidatedVehicles = {}
publishedEvents = {}
broadcastEvent = nil
translations = {
    result = "%s: Inspection complete. Work starting: %s.",
    action = "repair",
    target = "plow shares"
}
ADS_VehicleChangeStatusEvent.sendLocalized(
    implement,
    "result",
    {"Плуг", "$l10n_action — $l10n_target"}
)
assertEqual(notifications[1],
    "Плуг: Inspection complete. Work starting: repair — plow shares.",
    "listen-server host receives implement status notification")

notifications = {}
invalidatedVehicles = {}
publishedEvents = {}
broadcastEvent:writeStream(1, serverConnection)
ADS_VehicleChangeStatusEvent.emptyNew():readStream(1, serverConnection)
assertEqual(#invalidatedVehicles, 1,
    "client invalidates implement resolved effects when reconcileEffectLifecycle is absent")
assertEqual(invalidatedVehicles[1], implement,
    "client invalidates effects for the target implement")
assertEqual(notifications[1],
    "Плуг: Inspection complete. Work starting: repair — plow shares.",
    "client receives implement status notification after stream round-trip")
assertEqual(#publishedEvents, 1,
    "client publishes status change message for implement")
assertEqual(publishedEvents[1].messageType, MessageType.ADS_VEHICLE_CHANGE_STATUS,
    "published message type matches ADS_VEHICLE_CHANGE_STATUS")
assertEqual(publishedEvents[1].vehicle, implement,
    "published message targets the implement")
assertEqual(reconcileCalls, expectedImplementReconcileCalls,
    "implement path does not invoke motorized reconcileEffectLifecycle")

-- Motorized vehicle uses reconcileEffectLifecycle and skips implement-only fallback.
reconcileCalls = 0
invalidatedVehicles = {}
ADS_VehicleChangeStatusEvent.new(vehicle, "Motorized notice"):run(serverConnection)
assertEqual(reconcileCalls, 1, "motorized vehicle calls reconcileEffectLifecycle")
assertEqual(#invalidatedVehicles, 0, "motorized vehicle does not use fallback invalidation")

-- A client may still show an order that the server has already closed.
dofile("scripts/events/ADS_WorkOrderRequestEvent.lua")
dofile("scripts/events/ADS_WorkOrderCancelEvent.lua")

local cancellationMessageKey = "ads_ws_error_workOrderNotCancellable"
local resyncCount, cancellationCount = 0, 0
local requestFarmId = vehicle:getOwnerFarmId()
g_currentMission.userManager = {getUserIdByConnection = function() return 1 end}
g_farmManager.getFarmByUserId = function() return {farmId = requestFarmId} end
FarmManager = {SPECTATOR_FARM_ID = 0}
ADS_Maintenance.raiseDirty = function(target)
    assertEqual(target, vehicle, "resync targets the vehicle whose order was shown")
    resyncCount = resyncCount + 1
end
local cancelSuccess, cancelResult = false, "workOrderNotCancellable"
function vehicle:cancelWorkOrder(workOrderId)
    assertEqual(workOrderId, 9, "cancellation identifies the order displayed to the player")
    cancellationCount = cancellationCount + 1
    return cancelSuccess, cancelResult
end
local reply
local clientConnection = {
    getIsServer = function() return false end,
    sendEvent = function(_, event) reply = event end
}
local cancelEvent = ADS_WorkOrderCancelEvent.new(vehicle, 9)

cancelEvent:run(clientConnection)
assertEqual(resyncCount, 1, "an already closed order triggers an authoritative refresh")
assertEqual(reply.errorCode, "workOrderNotCancellable", "stale cancellation retains the server reason")

local locale = assert(io.open("translations/l10n_it.xml", "r"))
local italianText = locale:read("*a"):match('name="' .. cancellationMessageKey .. '" text="([^"]+)"')
locale:close()
assert(italianText ~= nil, "the cancellation error is translated in Italian")
translations[cancellationMessageKey] = italianText
local displayedMessage
InfoDialog = {show = function(message) displayedMessage = message end}
reply:run(serverConnection)
assertEqual(displayedMessage, italianText, "client shows the localized cancellation error")

cancelResult = "refundFailed"
cancelEvent:run(clientConnection)
assertEqual(resyncCount, 1, "another cancellation error does not request a refresh")
assertEqual(reply.errorCode, "refundFailed", "another cancellation error is passed through")

cancelSuccess, cancelResult = true, 0
cancelEvent:run(clientConnection)
assertEqual(resyncCount, 1, "successful cancellation uses its normal lifecycle update")
assertEqual(reply.success, true, "successful cancellation is acknowledged")

requestFarmId = 7
cancelEvent:run(clientConnection)
assertEqual(cancellationCount, 3, "a different farm cannot cancel the order")
assertEqual(resyncCount, 1, "a rejected permission check does not trigger a refresh")
assertEqual(reply.errorCode, "permissionDenied", "access rules still apply")

print("ADS_WorkshopNotificationEventTest: PASS")
