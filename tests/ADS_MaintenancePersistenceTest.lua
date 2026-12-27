-- Service XML, active orders and initial state/history stream compatibility.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken" },
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
local M = ADS_Maintenance
local function vehicle()
    local result = { spec_AdvancedDamageSystem = {}, getOperatingTime = function() return 36000000 end }
    M.initializeState(result)
    return result
end

local values = {}
local xml = {
    setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key, fallback)
        if values[key] == nil then return fallback end
        return values[key]
    end,
    hasProperty = function(_, key)
        for path in pairs(values) do
            if path:sub(1, #key) == key then return true end
        end
        return false
    end,
    removeProperty = function(_, key)
        for path in pairs(values) do
            if path:sub(1, #key) == key then values[path] = nil end
        end
    end
}
XMLValueType = { STRING = "string", BOOL = "bool", FLOAT = "float", INT = "int" }
local registered = {}
M.registerSavegameSchema({ register = function(_, kind, key) registered[key] = kind end }, "vehicle")
equal(registered["vehicle#workshopType"], "string", "workshop registered")
equal(registered["vehicle.maintenanceLog.entry(?)#id"], "int", "log header registered")
equal(registered["vehicle#nextWorkshopReceiptSequence"], "int", "receipt cursor registered")
equal(registered["vehicle.maintenanceLog.entry(?)#stockCost"], "float", "recorded stock cost registered")
equal(registered["vehicle.workshopSettlements.entry(?)#refundAmount"], "float", "refund registered")
equal(registered["vehicle.maintenanceLog.entry(?)#servicedConsumables"], "string", "manual result registered")

local original = vehicle()
local spec = original.spec_AdvancedDamageSystem
spec.currentState = "repair"
spec.serviceOptionOne = "medium"
spec.serviceOptionTwo = "oem"
spec.serviceOptionThree = false
spec.workshopType = "third_party_workshop"
spec.maintenanceTimer = 1250
spec.pendingSelectedBreakdowns = { "a", "b" }
spec.pendingServicePrice = 0
spec.pendingProgressStepIndex = 2
spec.pendingProgressTotalTime = 2000
spec.pendingProgressElapsedTime = 750
M.saveState(original, xml, "vehicle")
local restored = vehicle()
M.loadState(restored, xml, "vehicle")
for _, name in ipairs({ "currentState", "serviceOptionOne", "serviceOptionTwo", "serviceOptionThree", "workshopType", "maintenanceTimer", "pendingServicePrice", "pendingProgressStepIndex", "pendingProgressTotalTime", "pendingProgressElapsedTime" }) do
    equal(restored.spec_AdvancedDamageSystem[name], spec[name], "XML field " .. name)
end
equal(restored.spec_AdvancedDamageSystem.pendingSelectedBreakdowns[2], "b", "XML queue retained")
values["vehicle#workshopType"] = ""
restored = vehicle()
M.loadState(restored, xml, "vehicle")
equal(restored.spec_AdvancedDamageSystem.workshopType, M.DEFAULTS.WORKSHOP_TYPE, "empty workshop preserves default")
values["vehicle#workshopType"] = nil
M.loadState(restored, xml, "vehicle")
equal(restored.spec_AdvancedDamageSystem.workshopType, M.DEFAULTS.WORKSHOP_TYPE, "old save without workshop")

spec.workOrder = {
    id = 7, status = M.WORK_ORDER_STATUS.RUNNING, workshopType = M.DEFAULTS.WORKSHOP_TYPE,
    procedures = {{ id = 1, type = M.PROCEDURE_TYPES.INSPECTION, price = 100,
        duration = 90000, remainingTime = 45000, status = M.PROCEDURE_STATUS.RUNNING }},
    completedProcedures = {}, paidAmount = 100, hold = { labelKey = "hold", untilHours = 20, explicit = true },
    guestCustomerFarmId = 2, guestProviderFarmId = 1, guestSiteKey = "workshop.xml:0.0:1.0:2.0",
    receiptPayerFarmId = 2
}
M.saveState(original, xml, "vehicle")
restored = vehicle()
M.loadState(restored, xml, "vehicle")
equal(restored.spec_AdvancedDamageSystem.workOrder.id, 7, "active order identity")
equal(restored.spec_AdvancedDamageSystem.currentState, "inspection", "active order restores state")
equal(restored.spec_AdvancedDamageSystem.maintenanceTimer, 45000, "active order remaining duration")
equal(restored.spec_AdvancedDamageSystem.workOrder.hold.explicit, true, "active order hold retained")
equal(restored.spec_AdvancedDamageSystem.workOrder.guestCustomerFarmId, 2, "guest payer survives XML")
equal(restored.spec_AdvancedDamageSystem.workOrder.receiptPayerFarmId, 2, "receipt payer survives XML")
equal(restored.spec_AdvancedDamageSystem.workOrder.guestProviderFarmId, 1, "guest provider survives XML")
equal(restored.spec_AdvancedDamageSystem.workOrder.guestSiteKey, spec.workOrder.guestSiteKey, "guest workshop survives XML")

local tokens, cursor = {}, 1
local function writer(kind)
    return function(_, value) tokens[#tokens + 1] = { kind, value } end
end
local function reader(kind)
    return function()
        local token = tokens[cursor]
        assert(token ~= nil, "incomplete packet")
        equal(token[1], kind, "stream type")
        cursor = cursor + 1
        return token[2]
    end
end
streamWriteString, streamReadString = writer("string"), reader("string")
streamWriteBool, streamReadBool = writer("bool"), reader("bool")
streamWriteFloat32, streamReadFloat32 = writer("float"), reader("float")
streamWriteInt32, streamReadInt32 = writer("int"), reader("int")
streamWriteUInt16, streamReadUInt16 = writer("uint16"), reader("uint16")
M.writeStream(original, 1)
local stateTokens = tokens
M.readStream(restored, 1)
equal(cursor, #tokens + 1, "whole state packet consumed")
equal(restored.spec_AdvancedDamageSystem.workOrder.id, 7, "network active order")
equal(restored.spec_AdvancedDamageSystem.workOrder.guestCustomerFarmId, 2, "guest payer sent to client")
equal(restored.spec_AdvancedDamageSystem.workOrder.guestProviderFarmId, 1, "guest provider sent to client")
equal(restored.spec_AdvancedDamageSystem.workOrder.guestSiteKey, spec.workOrder.guestSiteKey, "guest workshop sent to client")
equal(restored.spec_AdvancedDamageSystem.serviceOptionThree, false, "network false option")
equal(restored.spec_AdvancedDamageSystem.workshopType, "third_party_workshop", "network unknown workshop retained")

-- A procedure carries the same progress through save/load, join and dirty
-- streams. An old short record stays short when read and written again.
do
    local server, client, loaded = vehicle(), vehicle(), vehicle()
    local state = server.spec_AdvancedDamageSystem
    local order = M.deserializeWorkOrder(values["vehicle#workOrder"])
    local procedure = order.procedures[1]
    equal(procedure.miniGameHits, 0, "legacy order starts without confirmed hits")
    equal(procedure.autoDismantle, false, "legacy order has no automatic flag")
    equal(M.serializeWorkOrder(order), values["vehicle#workOrder"], "short order layout remains unchanged")
    state.workOrder, state.adsDirtyFlag_maintenance = order, 4
    server.isServer = true
    local dirty = 0
    function server:raiseDirtyFlags(flag)
        equal(flag, 4, "only maintenance is dirty")
        dirty = dirty + 1
    end
    local oldBitAND, oldWriteBool = bitAND, streamWriteBool
    bitAND = function(mask, flag) return mask == flag and flag or 0 end
    streamWriteBool = function(stream, value) oldWriteBool(stream, value) return value end
    local function verify(target, hits, automatic)
        local p = target.spec_AdvancedDamageSystem.workOrder.procedures[1]
        equal(p.miniGameHits, hits, "confirmed steps survive")
        equal(p.autoDismantle, automatic, "automatic mode survives")
        equal(p.remainingTime, procedure.remainingTime, "progress does not consume time twice")
        equal(p.partBoxId, procedure.partBoxId, "parts box preserved")
        equal(p.attachmentId, procedure.attachmentId, "attachment preserved")
        equal(p.stockCost, nil, "empty padding is not stock")
        equal(p.miniGameLastHitAt, nil, "local clock is not restored")
        equal(p.miniGamePenaltyUntil, nil, "penalty deadline is not restored")
    end
    procedure.type = M.PROCEDURE_TYPES.DISMANTLE_COMPONENT
    procedure.miniGameLastHitAt, procedure.miniGamePenaltyUntil = 5000, 6200
    M.initializeSyncState(server)
    procedure.miniGameHits = 3
    equal(M.markDirty(server), true, "new hit replicates even at the same timer value")
    equal(M.markDirty(server), false, "unchanged count stays clean")
    M.saveState(server, xml, "manual")
    M.loadState(loaded, xml, "manual")
    verify(loaded, 3, false)
    tokens, cursor = {}, 1
    M.writeStream(loaded, 1)
    M.readStream(client, 1)
    equal(cursor, #tokens + 1, "initial progress stream consumed")
    verify(client, 3, false)

    procedure.partBoxId, procedure.attachmentId = "box,17", "attachment|4"
    procedure.miniGameHits = 0
    M.initializeSyncState(server)
    procedure.autoDismantle = true
    equal(M.markDirty(server), true, "automatic switch alone marks maintenance dirty")
    equal(M.markDirty(server), false, "unchanged mode stays clean")
    equal(dirty, 2, "one dirty flag for each change")
    tokens, cursor = {}, 1
    M.writeUpdateStream(server, 1, 4)
    M.readUpdateStream(client, 1)
    equal(cursor, #tokens + 1, "automatic mode stream consumed")
    verify(client, 0, true)
    M.saveState(server, xml, "automatic")
    M.loadState(loaded, xml, "automatic")
    verify(loaded, 0, true)
    bitAND, streamWriteBool = oldBitAND, oldWriteBool
end

-- Older saves expressed deadlines in calendar hours. Start with a nonzero
-- offset, then cross a season boundary in either direction during the wait.
do
    local oldMission, oldBitAND, oldWriteBool = g_currentMission, bitAND, streamWriteBool
    local ctx = {values = {}, features = {roundTheClock = true}, modifiers = {}}
    bitAND = function(mask, flag) return mask == flag and flag or 0 end
    streamWriteBool = function(stream, value) oldWriteBool(stream, value) return value end
    local function legacyOrder(version, hold)
        local order = M.deserializeWorkOrder(values["vehicle#workOrder"])
        order.version = version
        local fields = {}
        for field in (M.serializeWorkOrder(order) .. "|"):gmatch("(.-)|") do
            fields[#fields + 1] = field
        end
        fields[17] = ADS_Utils.encodeDelimitedString(hold)
        return table.concat(fields, "|")
    end
    for _, case in ipairs({
        {version = 5, months = 18, days = 1, nextDays = 3, elapsedDay = 24},
        {version = 7, months = 12, days = 3, nextDays = 1, elapsedDay = 24, shortage = "oil,unused|2%"}
    }) do
        local env = {currentDay = case.months * case.days, currentMonotonicDay = case.elapsedDay,
            daysPerPeriod = case.days, dayTime = 23.5 * 3600000}
        g_currentMission = {environment = env}
        local deadline = (case.elapsedDay + 1) * 24 + 0.5
        local suffix = case.shortage and "," .. ADS_Utils.encodeDelimitedString(case.shortage) or ""
        values["legacy#workOrder"] = legacyOrder(case.version,
            "arrival," .. (env.currentDay * 24 + 24.5) .. ",1" .. suffix)
        local server, client, loaded = vehicle(), vehicle(), vehicle()
        M.loadState(server, xml, "legacy")
        local state = server.spec_AdvancedDamageSystem
        equal(state.workOrder.hold.untilHours, deadline, "one hour remains on the original hold")
        equal(ADS_Workshop.canProgressWorkOrder(ctx, server, state.workOrder), false, "still waiting")
        M.saveState(server, xml, "converted")
        env.currentDay, env.currentMonotonicDay = case.months * case.nextDays + 1, case.elapsedDay + 1
        env.daysPerPeriod, env.dayTime = case.nextDays, 0
        M.loadState(loaded, xml, "converted")
        local order = loaded.spec_AdvancedDamageSystem.workOrder
        equal(order.hold.untilHours - ADS_Workshop.getAbsoluteHours(), 0.5, "midnight keeps half an hour")
        equal(order.hold.shortage, case.shortage, "optional shortage survives the clock marker")
        M.saveState(loaded, xml, "repeated")
        equal(values["repeated#workOrder"], values["converted#workOrder"], "deadline converted only once")
        tokens, cursor = {}, 1
        M.writeStream(loaded, 1)
        M.readStream(client, 1)
        equal(client.spec_AdvancedDamageSystem.workOrder.hold.untilHours, deadline, "join keeps deadline")
        state.adsDirtyFlag_maintenance = 4
        tokens, cursor = {}, 1
        M.writeUpdateStream(server, 1, 4)
        M.readUpdateStream(client, 1)
        local synced = client.spec_AdvancedDamageSystem.workOrder
        equal(synced.hold.untilHours, deadline, "dirty stream keeps deadline")
        equal(synced.hold.shortage, case.shortage, "dirty stream keeps shortage")
        equal(ADS_Workshop.canProgressWorkOrder(ctx, client, synced), false, "no early release")
        env.dayTime = 0.5 * 3600000
        equal(ADS_Workshop.canProgressWorkOrder(ctx, client, synced), true, "released at the deadline")
        local rule = M.deserializeWorkOrder(legacyOrder(5, "waiting," .. (env.currentDay * 24))).hold
        equal(rule.explicit, false, "two-field legacy hold remains a rule hold")
        equal(rule.untilHours, env.currentMonotonicDay * 24, "expired rule deadline remains expired")
    end
    local indefinite = M.deserializeWorkOrder(legacyOrder(6, "waiting,,1,stock")).hold
    equal(indefinite.untilHours, nil, "indefinite hold has no deadline")
    equal(indefinite.shortage, "stock", "untimed shortage retains its field")
    g_currentMission, bitAND, streamWriteBool = oldMission, oldBitAND, oldWriteBool
end

spec.maintenanceLog = {
    { id = 1, type = "inspection", price = 0, date = { day = 1, month = 2, year = 2026 },
        optionThree = false, conditionData = { year = 2020, operatingHours = 10 } },
    { id = 2, type = "maintenance", price = 12.5, isManualService = true, liters = 2,
        operatingHours = 10, date = { day = 2, month = 2, year = 2026 },
        procedureType = M.PROCEDURE_TYPES.TOP_UP_FLUID, targetId = "motorOil",
        servicedConsumables = {motorOil = {level = 0.95}} }
}
M.saveLog(original, xml, "vehicle")
M.loadLog(restored, xml, "vehicle")
equal(#restored.spec_AdvancedDamageSystem.maintenanceLog, 2, "XML history length")
equal(restored.spec_AdvancedDamageSystem.maintenanceLog[1].price, 0, "XML zero price")
equal(restored.spec_AdvancedDamageSystem.maintenanceLog[2].conditionData, nil, "manual receipt has no snapshot")
equal(restored.spec_AdvancedDamageSystem.maintenanceLog[2].servicedConsumables.motorOil.level, 0.95,
    "manual result survives XML")
tokens, cursor = {}, 1
M.writeLogStream(original, 1)
equal(tokens[1][1], "uint16", "history count type")
equal(tokens[1][2], 2, "history count")
M.readLogStream(restored, 1)
equal(#restored.spec_AdvancedDamageSystem.maintenanceLog, 2, "network history length")
equal(restored.spec_AdvancedDamageSystem.maintenanceLog[2].isManualService, true, "network manual receipt")
equal(restored.spec_AdvancedDamageSystem.maintenanceLog[2].servicedConsumables.motorOil.level, 0.95,
    "manual result survives initial history stream")
equal(cursor, #tokens + 1, "whole history packet consumed")
local oldPayload = ADS_Utils.serializeMaintenanceLogEntry(spec.maintenanceLog[2]):match("^(.*)|[^|]*$")
equal(next(ADS_Utils.deserializeMaintenanceLogEntry(oldPayload).servicedConsumables), nil,
    "old payload without manual result has no confirmation")
tokens, cursor = { { "uint16", 2 }, { "string", "invalid" }, { "string", ADS_Utils.serializeMaintenanceLogEntry(spec.maintenanceLog[1]) } }, 1
M.readLogStream(restored, 1)
equal(#restored.spec_AdvancedDamageSystem.maintenanceLog, 1, "invalid record skipped")
tokens, cursor = { { "uint16", 0 } }, 1
M.readLogStream(restored, 1)
equal(#restored.spec_AdvancedDamageSystem.maintenanceLog, 0, "empty history replaces old history")

-- Failed packets must not replace the previous history with a partial result.
local previousLog = { { id = 99 } }
restored.spec_AdvancedDamageSystem.maintenanceLog = previousLog
tokens, cursor = { { "uint16", 2 }, { "string", ADS_Utils.serializeMaintenanceLogEntry(spec.maintenanceLog[1]) } }, 1
equal(pcall(M.readLogStream, restored, 1), false, "truncated packet rejected")
equal(restored.spec_AdvancedDamageSystem.maintenanceLog, previousLog, "truncated packet preserves previous history")
-- Guest settlement uses the saved customer and provider, even if the
-- vehicle now belongs to another farm. An unfinished procedure is refunded.
local balances = {[1] = 0, [2] = 0, [3] = 0}
FarmManager = {SPECTATOR_FARM_ID = 0}
g_farmManager = {getFarmById = function(_, id)
    return {changeBalance = function(_, amount) balances[id] = balances[id] + amount end}
end}
g_currentMission = {
    getIsServer = function() return true end,
    environment = {currentDayInPeriod = 2, currentPeriod = 3, currentYear = 4}
}
ADS_Components = {raiseDirty = function() return false end}
ADS_VehiclePerformance = {raiseDirty = function() return false end}
restored.isServer = true
restored.getOwnerFarmId = function() return 3 end
-- Receipt evidence is server save data, so restore it through XML after the stream tests.
M.loadState(restored, xml, "vehicle")
local order = restored.spec_AdvancedDamageSystem.workOrder
order.procedures[1].price = 40
order.procedures[1].paid = true
order.completedProcedures = {{price = 60, laborPrice = 35}}
local cancelled, refund = M.cancelWorkOrder(restored)
equal(cancelled, true, "guest cancellation succeeds")
equal(refund, 40, "remaining work is refunded")
equal(balances[1], 35, "provider receives the earned amount after catalog costs")
equal(balances[2], 40, "refund reaches original customer")
equal(balances[3], 0, "new owner has no claim to old prepayment")
equal(M.cancelWorkOrder(restored), false, "settled order cannot be cancelled again")
equal(balances[1], 35, "no double payment")
local receipts, recent = M.getWorkshopReceipts(restored, 0)
equal(#receipts, 1, "only the final settlement was recorded")
equal(receipts[1].kind, "settlement", "order settlement kind")
equal(receipts[1].status, M.WORK_ORDER_STATUS.CANCELLED, "recorded outcome")
equal(receipts[1].payerFarmId, 2, "original customer is recorded")
equal(receipts[1].netCashAmount, 60, "customer cash retained")
equal(receipts[1].refundAmount, 40, "actual refund recorded")
equal(receipts[1].orderChargeAmount, 0, "settlement exists without a separate charge row")
equal(recent, 1, "cursor reflects the settlement")
equal(#M.getWorkshopReceipts(restored, recent), 0, "same cursor never replays a settlement")
equal(M.getWorkshopReceipts(restored, "bad"), nil, "invalid cursor rejected")

local restoredSpec = restored.spec_AdvancedDamageSystem
restoredSpec.maintenanceLog = {
    {id = 1, type = "inspection", procedureType = "inspection", workOrderId = 8,
        price = 0, isCompleted = true, conditionData = {},
        inspectionSnapshot = "2|3|-1|-1|||"},
    {id = 2, type = "repair", procedureType = "replaceComponent", workOrderId = 8,
        receiptSequence = 2, targetId = "a", optionTwo = "OEM",
        price = 12, cashAmount = 0, stockCost = 12, isCompleted = true, conditionData = {}}
}
restoredSpec.nextWorkshopReceiptSequence = 3
restoredSpec.workOrder = nil -- Only history may carry the closed order now.
values = {}
M.saveState(restored, xml, "vehicle")
M.saveLog(restored, xml, "vehicle")
local reloaded = vehicle()
M.loadState(reloaded, xml, "vehicle")
M.loadLog(reloaded, xml, "vehicle")
equal(M.getWorkshopReceipts(reloaded), nil, "client cannot access the server receipt history")
reloaded.isServer = true
local history, latest = M.getWorkshopReceipts(reloaded)
equal(#history, 3, "legacy and new evidence survive XML")
equal(history[1].sequence, nil, "legacy receipt has no durable sequence")
equal(history[1].cashAmount, nil, "legacy missing cash stays unknown")
equal(history[1].inspection.level, 3, "persisted inspection is decoded")
equal(history[1].inspection.components, nil, "unmeasured components stay unknown")
equal(history[2].workOrderId, 7, "old settlement survives order replacement")
equal(history[2].date.month, 3, "settlement can be attributed to its original farm period")
equal(history[3].cashAmount, 0, "zero cash amount survives XML")
equal(history[3].stockCost, 12, "stock cost is distinct")
equal(history[3].targetId, "a", "repair target survives XML")
equal(latest, 2, "receipt cursor survives XML")
history[3].stockCost = 999
equal(M.getWorkshopReceipts(reloaded, 1)[1].stockCost, 12, "records are detached")
M.resetLog(reloaded)
local emptyHistory, afterReset = M.getWorkshopReceipts(reloaded)
equal(#emptyHistory, 0, "reset drops historical evidence")
equal(afterReset, latest, "log reset preserves the receipt cursor")

do
    dofile("scripts/core/ADS_ImplementState.lua")
    local function implement(profile)
        local result = {
            spec_AdvancedDamageSystemImplement = {
                implementCapabilities = {
                    tillageProfile = profile or ADS_ImplementState.TILLAGE_PROFILES.PLOW
                }
            },
            getOperatingTime = function() return 36000000 end
        }
        if M.getVehicleSpec(result) ~= nil then
            M.initializeState(result)
        end
        return result
    end

    local unsupported = implement(ADS_ImplementState.TILLAGE_PROFILES.NONE)
    unsupported.isServer = true
    equal(M.getVehicleSpec(unsupported), nil, "unsupported implement has no shared workshop spec")
    local unsupportedReceipts, unsupportedReason = M.getWorkshopReceipts(unsupported)
    equal(unsupportedReceipts, nil, "unsupported implement has no receipt history")
    equal(unsupportedReason, "unavailable", "unsupported implement returns unavailable")

    -- Legacy implement save without receipt sequence, payer, or settlements loads cleanly.
    values = {}
    values["implement#currentState"] = "ready"
    values["implement#workshopType"] = M.DEFAULTS.WORKSHOP_TYPE
    values["implement.maintenanceLog.entry(0)#id"] = 1
    values["implement.maintenanceLog.entry(0)#type"] = "inspection"
    values["implement.maintenanceLog.entry(0)#procedureType"] = "inspection"
    values["implement.maintenanceLog.entry(0)#workOrderId"] = 2
    values["implement.maintenanceLog.entry(0)#price"] = 25
    values["implement.maintenanceLog.entry(0)#isCompleted"] = true
    values["implement.maintenanceLog.entry(0)#inspectionSnapshot"] = "2|3|-1|-1|||"
    values["implement.maintenanceLog.entry(0).conditionData#year"] = 2025
    values["implement.maintenanceLog.entry(0).conditionData#operatingHours"] = 5
    local legacyImpl = implement()
    legacyImpl.isServer = true
    M.loadState(legacyImpl, xml, "implement")
    M.loadLog(legacyImpl, xml, "implement")
    local legacySpec = M.getVehicleSpec(legacyImpl)
    equal(legacySpec.nextWorkshopReceiptSequence, 1, "legacy implement initializes receipt cursor")
    equal(#legacySpec.workshopSettlements, 0, "legacy implement starts with empty settlements")
    local legacyReceipts, legacyCursor = M.getWorkshopReceipts(legacyImpl)
    equal(#legacyReceipts, 1, "legacy implement log loads as receipt")
    equal(legacyReceipts[1].sequence, nil, "legacy implement receipt has no sequence")
    equal(legacyReceipts[1].cashAmount, nil, "legacy implement missing cash stays unknown")
    equal(legacyCursor, 0, "legacy implement cursor starts at zero")

    -- Supported implement active order XML persistence and stream symmetry.
    values = {}
    local origImpl = implement()
    local origImplSpec = M.getVehicleSpec(origImpl)
    origImplSpec.workOrder = {
        id = 7, status = M.WORK_ORDER_STATUS.RUNNING, workshopType = M.DEFAULTS.WORKSHOP_TYPE,
        procedures = {{ id = 1, type = M.PROCEDURE_TYPES.INSPECTION, price = 100,
            duration = 90000, remainingTime = 45000, status = M.PROCEDURE_STATUS.RUNNING }},
        completedProcedures = {}, paidAmount = 100, hold = { labelKey = "hold", untilHours = 20, explicit = true },
        guestCustomerFarmId = 2, guestProviderFarmId = 1, guestSiteKey = "workshop.xml:0.0:1.0:2.0",
        receiptPayerFarmId = 2
    }
    origImplSpec.maintenanceLog = {
        { id = 1, type = "inspection", price = 0, date = { day = 1, month = 2, year = 2026 },
            optionThree = false, conditionData = { year = 2020, operatingHours = 10 } }
    }
    M.saveState(origImpl, xml, "implement")
    M.saveLog(origImpl, xml, "implement")

    local restoredImpl = implement()
    M.loadState(restoredImpl, xml, "implement")
    local restoredImplSpec = M.getVehicleSpec(restoredImpl)
    equal(restoredImplSpec.workOrder.id, 7, "implement active order identity")
    equal(restoredImplSpec.workOrder.receiptPayerFarmId, 2, "implement receipt payer survives XML")
    equal(restoredImplSpec.workOrder.guestCustomerFarmId, 2, "implement guest payer survives XML")
    equal(restoredImplSpec.workOrder.guestProviderFarmId, 1, "implement guest provider survives XML")
    equal(restoredImplSpec.workOrder.guestSiteKey, origImplSpec.workOrder.guestSiteKey, "implement guest site survives XML")

    tokens, cursor = {}, 1
    M.writeStream(origImpl, 1)
    M.readStream(restoredImpl, 1)
    equal(cursor, #tokens + 1, "implement state packet consumed")
    equal(restoredImplSpec.workOrder.id, 7, "implement network active order")

    tokens, cursor = {}, 1
    M.writeLogStream(origImpl, 1)
    M.readLogStream(restoredImpl, 1)
    equal(cursor, #tokens + 1, "implement history packet consumed")
    equal(#restoredImplSpec.maintenanceLog, 1, "implement network history length")
    equal(M.getWorkshopReceipts(restoredImpl), nil, "implement client cannot access receipt history")

    -- Server cancellation, refund, settlement, reload, and resetLog on implement.
    balances[1], balances[2], balances[3] = 0, 0, 0
    restoredImpl.isServer = true
    restoredImpl.getOwnerFarmId = function() return 3 end
    M.loadState(restoredImpl, xml, "implement")
    local implOrder = restoredImplSpec.workOrder
    implOrder.procedures[1].price = 40
    implOrder.procedures[1].paid = true
    implOrder.completedProcedures = {{price = 60, laborPrice = 35}}
    local implCancelled, implRefund = M.cancelWorkOrder(restoredImpl)
    equal(implCancelled, true, "implement guest cancellation succeeds")
    equal(implRefund, 40, "implement remaining work is refunded")
    equal(balances[1], 35, "implement provider receives earned net labor")
    equal(balances[2], 40, "implement refund reaches original customer")
    equal(balances[3], 0, "implement new owner has no claim to old prepayment")
    equal(M.cancelWorkOrder(restoredImpl), false, "settled implement order cannot be cancelled again")
    local implReceipts, implRecent = M.getWorkshopReceipts(restoredImpl, 0)
    equal(#implReceipts, 1, "implement records final settlement")
    equal(implReceipts[1].kind, "settlement", "implement settlement kind")
    equal(implReceipts[1].status, M.WORK_ORDER_STATUS.CANCELLED, "implement settlement status")
    equal(implReceipts[1].payerFarmId, 2, "implement original customer recorded")
    equal(implReceipts[1].netCashAmount, 60, "implement customer cash retained")
    equal(implReceipts[1].refundAmount, 40, "implement refund recorded")
    equal(implRecent, 1, "implement cursor reflects settlement")

    restoredImplSpec.maintenanceLog = {
        {id = 1, type = "inspection", procedureType = "inspection", workOrderId = 8,
            price = 0, isCompleted = true, conditionData = {},
            inspectionSnapshot = "2|3|-1|-1|||"},
        {id = 2, type = "repair", procedureType = "replaceComponent", workOrderId = 8,
            receiptSequence = 2, targetId = "plowShares", optionTwo = "OEM",
            price = 12, cashAmount = 0, stockCost = 12, isCompleted = true, conditionData = {}}
    }
    restoredImplSpec.nextWorkshopReceiptSequence = 3
    restoredImplSpec.workOrder = nil
    values = {}
    M.saveState(restoredImpl, xml, "implement")
    M.saveLog(restoredImpl, xml, "implement")
    local reloadedImpl = implement()
    M.loadState(reloadedImpl, xml, "implement")
    M.loadLog(reloadedImpl, xml, "implement")
    reloadedImpl.isServer = true
    local implHistory, implLatest = M.getWorkshopReceipts(reloadedImpl)
    equal(#implHistory, 3, "implement legacy and new evidence survive XML")
    equal(implHistory[1].sequence, nil, "implement legacy receipt has no durable sequence")
    equal(implHistory[2].workOrderId, 7, "implement settlement survives reload")
    equal(implHistory[3].cashAmount, 0, "implement zero cash survives XML")
    equal(implHistory[3].stockCost, 12, "implement stock cost survives XML")
    equal(implHistory[3].targetId, "plowShares", "implement repair target survives XML")
    equal(implLatest, 2, "implement receipt cursor survives XML")
    implHistory[3].stockCost = 999
    equal(M.getWorkshopReceipts(reloadedImpl, 1)[1].stockCost, 12, "implement records are detached")
    M.resetLog(reloadedImpl)
    local implEmpty, implAfterReset = M.getWorkshopReceipts(reloadedImpl)
    equal(#implEmpty, 0, "implement reset drops historical evidence")
    equal(implAfterReset, implLatest, "implement log reset preserves receipt cursor")

    -- Baseline entry created after Vehicle:register() syncs to connected MP clients
    -- for both newly bought implements (id=1) and migrated legacy implements (id=0).
    local savedClass, savedEvent, savedInitEvent = Class, Event, InitEventClass
    local savedNetworkUtil, savedServer, savedComponents = NetworkUtil, g_server, ADS_Components
    local savedInspectionTypes = AdvancedDamageSystem.INSPECTION_TYPES
    local savedCreateEffectSnapshot = ADS_VehiclePerformance.createEffectSnapshot
    AdvancedDamageSystem.INSPECTION_TYPES = savedInspectionTypes or {STANDARD = "standard"}
    ADS_VehiclePerformance.createEffectSnapshot = savedCreateEffectSnapshot or function() return {} end
    Class = function(members) return {__index = members} end
    Event = {new = function(mt) return setmetatable({}, mt) end}
    InitEventClass = function() end
    ADS_Components.createComponentSnapshot = function() return {plowShares = {resource = 1.0}} end
    local streamedVehicle = nil
    NetworkUtil = {
        writeNodeObject = function(_, v) streamedVehicle = v end,
        readNodeObject = function() return streamedVehicle end
    }
    local clientFromServer = {getIsServer = function() return true end}
    local broadcastedEvents = {}
    g_server = {
        broadcastEvent = function(_, event)
            broadcastedEvents[#broadcastedEvents + 1] = event
        end
    }
    dofile("scripts/events/ADS_LogEntrySyncEvent.lua")

    local function makeNetImpl(isServer)
        local impl = implement()
        impl.isServer = isServer
        impl.isRegistered = true
        impl.getIsSynchronized = function() return true end
        impl.getConditionLevel = function() return 1.0 end
        impl.getActiveBreakdowns = function() return {} end
        impl.addEntryToMaintenanceLog = M.addEntryToMaintenanceLog
        impl.getServicePrice = function() return 0 end
        return impl
    end

    local serverBought = makeNetImpl(true)
    local clientBought = makeNetImpl(false)
    local baselineEntry = M.ensureBaselineLogEntry(serverBought)
    assert(baselineEntry ~= nil, "server creates baseline entry on newly registered implement")
    equal(#broadcastedEvents, 1, "ensureBaselineLogEntry broadcasts baseline for new implement")

    tokens, cursor = {}, 1
    broadcastedEvents[1]:writeStream(1, clientFromServer)
    local origVehicle = broadcastedEvents[1].vehicle
    streamedVehicle = clientBought
    ADS_LogEntrySyncEvent.emptyNew():readStream(1, clientFromServer)
    equal(cursor, #tokens + 1, "baseline log sync packet consumed")
    equal(#clientBought.spec_AdvancedDamageSystemImplement.maintenanceLog, 1,
        "MP client receives baseline entry for newly bought implement")
    equal(clientBought.spec_AdvancedDamageSystemImplement.maintenanceLog[1].id, 1,
        "MP client baseline entry preserves id=1")

    -- Migrated legacy implement with existing history inserts id=0 at index 1 without losing lastLogEntry.
    broadcastedEvents = {}
    local serverLegacy = makeNetImpl(true)
    local clientLegacy = makeNetImpl(false)
    local existingServer = {id = 1, type = "repair", price = 50, isCompleted = true, date = {day = 1, month = 1, year = 4}, conditionData = {}}
    local existingClient = {id = 1, type = "repair", price = 50, isCompleted = true, date = {day = 1, month = 1, year = 4}, conditionData = {}}
    serverLegacy.spec_AdvancedDamageSystemImplement.maintenanceLog = {existingServer}
    serverLegacy.spec_AdvancedDamageSystemImplement.lastLogEntry = existingServer
    clientLegacy.spec_AdvancedDamageSystemImplement.maintenanceLog = {existingClient}
    clientLegacy.spec_AdvancedDamageSystemImplement.lastLogEntry = existingClient

    local reservedBaseline = M.ensureBaselineLogEntry(serverLegacy)
    equal(reservedBaseline.id, 0, "legacy implement inserts reserved baseline id=0")
    equal(#broadcastedEvents, 1, "ensureBaselineLogEntry broadcasts reserved baseline for legacy implement")

    tokens, cursor = {}, 1
    broadcastedEvents[1]:writeStream(1, clientFromServer)
    streamedVehicle = clientLegacy
    ADS_LogEntrySyncEvent.emptyNew():readStream(1, clientFromServer)
    equal(#clientLegacy.spec_AdvancedDamageSystemImplement.maintenanceLog, 2,
        "MP client prepends reserved baseline to legacy history")
    equal(clientLegacy.spec_AdvancedDamageSystemImplement.maintenanceLog[1].id, 0,
        "MP client places reserved baseline id=0 at index 1")
    equal(clientLegacy.spec_AdvancedDamageSystemImplement.maintenanceLog[2].id, 1,
        "MP client retains existing legacy entry")
    equal(clientLegacy.spec_AdvancedDamageSystemImplement.lastLogEntry, existingClient,
        "MP client preserves lastLogEntry when prepending reserved baseline")

    Class, Event, InitEventClass = savedClass, savedEvent, savedInitEvent
    NetworkUtil, g_server, ADS_Components = savedNetworkUtil, savedServer, savedComponents
    AdvancedDamageSystem.INSPECTION_TYPES = savedInspectionTypes
    ADS_VehiclePerformance.createEffectSnapshot = savedCreateEffectSnapshot
    local _ = origVehicle
end

print("ADS maintenance persistence tests passed")
