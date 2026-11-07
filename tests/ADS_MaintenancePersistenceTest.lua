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
    guestCustomerFarmId = 2, guestProviderFarmId = 1, guestSiteKey = "workshop.xml:0.0:1.0:2.0"
}
M.saveState(original, xml, "vehicle")
restored = vehicle()
M.loadState(restored, xml, "vehicle")
equal(restored.spec_AdvancedDamageSystem.workOrder.id, 7, "active order identity")
equal(restored.spec_AdvancedDamageSystem.currentState, "inspection", "active order restores state")
equal(restored.spec_AdvancedDamageSystem.maintenanceTimer, 45000, "active order remaining duration")
equal(restored.spec_AdvancedDamageSystem.workOrder.hold.explicit, true, "active order hold retained")
equal(restored.spec_AdvancedDamageSystem.workOrder.guestCustomerFarmId, 2, "guest payer survives XML")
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
g_currentMission = {getIsServer = function() return true end}
ADS_Components = {raiseDirty = function() return false end}
ADS_VehiclePerformance = {raiseDirty = function() return false end}
restored.isServer = true
restored.getOwnerFarmId = function() return 3 end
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
print("ADS maintenance persistence tests passed")
