-- Cancellation must match the order displayed by the workshop or wrench,
-- even when an order is replaced before confirmation or network delivery.
local function noop() end
Class = function(t) return {__index = t} end
Event, InitEventClass, MessageDialog = {new = function(mt) return setmetatable({}, mt) end}, noop, {}
math.clamp = function(n, lo, hi) return math.min(hi, math.max(n, lo)) end
g_currentModDirectory = ""
g_i18n = {getText = function(_, key) return "localized " .. key end, formatMoney = function(_, n) return tostring(n) end}
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(v, fallback, lo, hi)
        return math.clamp(tonumber(v) or fallback, lo or -math.huge, hi or math.huge)
    end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/events/ADS_WorkOrderRequestEvent.lua")
dofile("scripts/events/ADS_WorkOrderCancelEvent.lua")
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")

local M, dialog = ADS_Maintenance, ADS_WorkshopDialog
local spec = {}
local vehicle = {
    spec_AdvancedDamageSystem = spec, isServer = true,
    getIsSynchronized = function() return true end, getOwnerFarmId = function() return 1 end,
    getOperatingTime = function() return 0 end,
    getWorkOrder = M.getWorkOrder, cancelWorkOrder = M.cancelWorkOrder
}
M.initializeState(vehicle)
local farmId, balance, releases, refreshes = 1, 0, 0, 0
FarmManager = {SPECTATOR_FARM_ID = 0}
g_currentMission = {
    getFarmId = function() return farmId end, getIsServer = function() return true end,
    userManager = {getUserIdByConnection = function() return 3 end}
}
g_farmManager = {
    getFarmByUserId = function() return {farmId = farmId} end,
    getFarmById = function() return {changeBalance = function(_, n) balance = balance + n end} end
}
ADS_PlayerWorkshop = {releaseOrderParts = function() releases = releases + 1 end}
M.raiseDirty = function(target) assert(target == vehicle) refreshes = refreshes + 1 end
M.raiseLifecycleDirtyFlags = noop
local confirm, pending, message, sent, reply
InfoDialog = {show = function(text) message = text end}
ADS_WorkOrderConfirmationDialog = {show = function(options) confirm = options.callback end}
local fromClient = {getIsServer = function() return false end, sendEvent = function(_, e) reply = e end}
local fromServer = {getIsServer = function() return true end, sendEvent = function(_, e) sent = e end}
g_client = {getServerConnection = function() return fromServer end}
local function newOrder(id)
    return {
        id = id, status = M.WORK_ORDER_STATUS.RUNNING, workshopType = M.DEFAULTS.WORKSHOP_TYPE,
        procedures = {}, completedProcedures = {}, paidAmount = 80,
        orderLines = {{id = "test", amount = 80, refundable = true}}
    }
end
local function open(id)
    spec.workOrder = newOrder(id)
    confirm, pending, message, sent, reply = nil, nil, nil, nil, nil
    assert(dialog.requestCancelWorkOrder(vehicle, {onRequested = function(value) pending = value end}))
    assert(confirm ~= nil)
end
local function untouched(id)
    assert(spec.workOrder.id == id and spec.workOrder.status == M.WORK_ORDER_STATUS.RUNNING)
    assert(spec.workOrder.paidAmount == 80 and balance == 0 and releases == 0)
    assert(#spec.workshopSettlements == 0)
end

-- Real event serialization, including the field immediately after the vehicle.
NetworkUtil = {
    writeNodeObject = function(s, v) s[1] = v end,
    readNodeObject = function(s) return s[1] end
}
function streamWriteInt32(s, id) assert(s[1] == vehicle) s[2] = id end
function streamReadInt32(s) return assert(s[2]) end
local function deliver(event, id)
    local stream = {}
    event:writeStream(stream, fromServer)
    assert(stream[1] == vehicle and stream[2] == id)
    reply = nil
    ADS_WorkOrderCancelEvent.emptyNew():readStream(stream, fromClient)
    return assert(reply)
end

-- The host can keep the confirmation open while another player starts work.
g_server = {}
open(9)
spec.workOrder.id = 10
confirm()
assert(message == "localized ads_ws_error_workOrderNotCancellable" and pending == false and sent == nil)
untouched(10)
assert(not dialog.cancelWorkOrderNow(vehicle, nil, 9))
farmId = 2
assert(not dialog.cancelWorkOrderNow(vehicle, nil, 10) and message == "localized ads_ws_error_permissionDenied")
farmId = 1
untouched(10)

-- A client may already see a new order on confirmation, or only the server
-- may see it when the old packet arrives. Both timings must be safe.
g_server = nil
open(9)
spec.workOrder.id = 10
confirm()
assert(pending and deliver(sent, 9).errorCode == "workOrderNotCancellable")
untouched(10)
open(9)
confirm()
spec.workOrder = newOrder(10)
assert(deliver(sent, 9).errorCode == "workOrderNotCancellable")
assert(deliver(ADS_WorkOrderCancelEvent.new(vehicle), 0).errorCode == "workOrderNotCancellable")
assert(refreshes == 3)
untouched(10)

-- A current request is still subject to permissions and settles only once.
assert(dialog.cancelWorkOrderNow(vehicle, nil, 10))
farmId = 2
assert(deliver(sent, 10).errorCode == "permissionDenied" and refreshes == 3)
untouched(10)
farmId = 1
assert(deliver(sent, 10).success)
assert(spec.workOrder.status == M.WORK_ORDER_STATUS.CANCELLED)
assert(deliver(sent, 10).errorCode == "workOrderNotCancellable" and refreshes == 4)
assert(balance == 80 and releases == 1 and #spec.workshopSettlements == 1)

g_server = {}
open(11)
spec.workOrder = nil
confirm()
assert(pending == false and message == "localized ads_ws_error_workOrderNotCancellable")
open(12)
confirm()
assert(pending == false and message == nil and spec.workOrder.status == M.WORK_ORDER_STATUS.CANCELLED)
assert(balance == 160 and releases == 2 and #spec.workshopSettlements == 2)
print("Work order cancellation on client and host passed")
