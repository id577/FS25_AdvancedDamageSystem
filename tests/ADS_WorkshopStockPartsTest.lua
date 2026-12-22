-- Exercise the real workshop completion handler and the manual install guards.
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
MotorState = {OFF = 1, IGNITION = 2, STARTING = 3, ON = 4}
g_i18n = {getText = function(_, key) return key end}
g_currentMission = {
    time = 0,
    missionInfo = {timeScale = 1},
    environment = {dayTime = 43200000, currentPeriod = 1, currentDay = 1, daysPerPeriod = 1}
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local A, C, E, M = AdvancedDamageSystem, ADS_Consumables, ADS_Electrical, ADS_Maintenance
local replace = M.getProcedureTypeHandler(M.PROCEDURE_TYPES.REPLACE_CONSUMABLE).apply

local function close(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 1e-8,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

local function makeOrder(targetId, partState)
    local procedure = {
        id = 1,
        type = M.PROCEDURE_TYPES.REPLACE_CONSUMABLE,
        targetId = targetId,
        consumableQuality = "ORIGINAL",
        status = M.PROCEDURE_STATUS.RUNNING,
        duration = 336,
        remainingTime = 0,
        stockCost = partState ~= nil and 0 or nil,
        stockPartState = partState
    }
    return {
        id = 1,
        status = M.WORK_ORDER_STATUS.RUNNING,
        workshopType = A.WORKSHOP.OWN,
        paidAmount = 0,
        procedures = {procedure},
        completedProcedures = {}
    }
end

local function makeVehicle(order)
    local spec = {
        workOrder = order,
        adsVehicleCapabilities = {},
        consumableGrades = {battery = "M", airFilter = "M"},
        components = {alternator = {resource = 1}, cylinderPistonCranktrain = {resource = 1}},
        vehicleProfile = {electronicEngineControl = false, hasCabTerminal = false}
    }
    local vehicle = {
        isServer = true,
        uniqueId = "stockPartsTestTractor",
        configFileName = "tractor.xml",
        spec_AdvancedDamageSystem = spec,
        getOwnerFarmId = function() return 1 end,
        getIsMotorStarted = function() return false end,
        getMotorState = function() return MotorState.OFF end,
        replaceADSConsumable = C.replaceConsumable
    }
    C.initializeState(vehicle)
    E.initializeState(vehicle)
    spec.consumables.battery.health = 0.4
    spec.consumables.airFilter.clogging = 0.8
    spec.consumables.airFilter.permanentClogging = 0.45
    E.rechargeBattery(vehicle, 0.5)
    return vehicle, spec
end

local function complete(vehicle, order)
    local ctx = ADS_Workshop.resolveContext(order.workshopType, vehicle)
    return replace(vehicle, order, order.procedures[1], ctx, vehicle)
end

local function assertManualWorkBlocked(vehicle, id, partState)
    local ok, reason = C.installPart(vehicle, id, partState, nil)
    assert(ok == false and reason == C.PART_BLOCK_REASONS.UNDER_SERVICE,
        "manual installation must be blocked by the running order")
    assert(C.getPartRemoveBlockReason(vehicle, id, nil) == C.PART_BLOCK_REASONS.UNDER_SERVICE,
        "manual removal must be blocked by the running order")
end

E.setStorageExposure(0.1)
local battery = {grade = "M", quality = "PREMIUM", health = 0.7, soc = 0.25, batteryStorageExposure = 0.1}
local order = makeOrder("battery", battery)
local vehicle, spec = makeVehicle(order)
assertManualWorkBlocked(vehicle, "battery", battery)
order.procedures[1].remainingTime = 1
assert(not complete(vehicle, order), "a running job cannot install stock early")
order.procedures[1].remainingTime = 0
assert(not C.installWorkshopPart(vehicle, order, makeOrder("battery", battery).procedures[1]),
    "another procedure cannot install a part")
assert(complete(vehicle, order), "own workshop installs the reserved battery")
close(spec.consumables.battery.health, 0.7, "stock battery health")
close(spec.batterySoc, 0.25, "stock battery SOC")
assert(spec.consumables.battery.tier == "PREMIUM", "stock battery keeps its actual quality")
assertManualWorkBlocked(vehicle, "battery", battery)

local filter = {grade = "M", quality = "LIZARD", clogging = 0.6, permanentClogging = 0.3}
order = makeOrder("airFilter", filter)
vehicle, spec = makeVehicle(order)
assert(C.isConsumableInstalled(vehicle, "airFilter"), "the old filter occupies the slot")
assertManualWorkBlocked(vehicle, "airFilter", filter)
assert(complete(vehicle, order), "own workshop replaces an installed filter with the stock filter")
assert(C.isConsumableInstalled(vehicle, "airFilter"), "the replacement occupies the filter slot")
close(spec.consumables.airFilter.clogging, 0.6, "stock filter clogging")
close(spec.consumables.airFilter.permanentClogging, 0.3, "stock filter permanent clogging")
assert(spec.consumables.airFilter.tier == "LIZARD", "stock filter keeps its actual quality")
assertManualWorkBlocked(vehicle, "airFilter", filter)

order = makeOrder("battery", {grade = "L", quality = "PREMIUM", health = 0.7, soc = 0.25})
vehicle, spec = makeVehicle(order)
assert(not complete(vehicle, order), "a mismatched grade fails the stock replacement")
close(spec.consumables.battery.health, 0.4, "bad grade preserves the old battery")
close(spec.batterySoc, 0.5, "bad grade preserves the old battery charge")
assert(spec.consumables.battery.tier == "ORIGINAL", "bad grade preserves the old battery tier")

order = makeOrder("battery", nil)
vehicle, spec = makeVehicle(order)
assert(complete(vehicle, order), "own workshop still installs a purchased battery")
close(spec.consumables.battery.health, 1, "purchased battery health")
close(spec.batterySoc, E.DEFAULTS.BATTERY_SOC, "purchased battery default SOC")
assert(spec.consumables.battery.tier == "ORIGINAL", "purchased battery takes the quoted quality")

local encoded = M.serializeWorkOrder(makeOrder("battery", battery))
order = M.deserializeWorkOrder(encoded)
assert(order.procedures[1].stockCost == 0, "zero-cost stock part survives the order round trip")
close(order.procedures[1].stockPartState.batteryStorageExposure, 0.1, "stock exposure survives the order round trip")
assert(M.serializeWorkOrder(order) == encoded, "workshop order serialization remains symmetrical")
E.setStorageExposure(0.3)
vehicle, spec = makeVehicle(order)
assert(complete(vehicle, order), "workshop installs the reserved battery after restoring its order")
close(spec.consumables.battery.health, 0.7, "calendar exposure leaves stock battery health intact")
close(spec.batterySoc, E.getExposedBatterySoc(0.25, 0.7, 0.2), "calendar exposure while the battery waits in the order")

-- A legacy order stores only six fields and has no calendar timestamp.
local function encodeState(value)
    local encode = ADS_Utils.encodeDelimitedString
    return encode(encode(encode(value)))
end
local start, finish = assert(encoded:find(encodeState("M:PREMIUM:0.7:0.25:::0.1:::"), 1, true))
local legacy = encoded:sub(1, start - 1) .. encodeState("M:PREMIUM:0.7:0.25::") .. encoded:sub(finish + 1)
g_currentMission.adsSavedStorageExposure = 0.2
vehicle, spec = makeVehicle(nil)
M.loadState(vehicle, {getValue = function(_, key, default)
    if key == "ads#workOrder" then return legacy end
    return default
end}, "ads")
order = spec.workOrder
assert(complete(vehicle, order))
close(spec.batterySoc, E.getExposedBatterySoc(0.25, 0.7, 0.1), "legacy stock has no pre-save discharge")

-- Only the FS loader is asynchronous. Keep the actual order, refund, retry
-- and workshop persistence paths running while controlling its callbacks.
local P, WS = ADS_PlayerWorkshop, ADS_WorkshopState
ADS_OwnWorkshop.getStaffLevel = function() return 5 end
g_currentMission.getIsServer = function() return true end
local function checkSync(_, moduleId)
    assert(moduleId ~= "unfittedStockReturns", "server-only returns must not be replicated")
end
g_server = {broadcastEvent = checkSync}
ADS_WorkshopStateSyncEvent = {new = function(moduleId) return moduleId end}
local deliveries = {}
ADS_ConsumablePack = {
    spawnNewPartServer = function(key, grade, quality, options)
        options.key, options.grade, options.quality = key, grade, quality
        deliveries[#deliveries + 1] = options
        return true
    end,
    setPartState = function(part, state, cost)
        part.state, part.cost = state, cost
        return true
    end
}
local function pending()
    return WS.get("unfittedStockReturns")
end
local function received()
    return {delete = function(self) self.isDeleted = true end}
end
local issued = {targetId = "battery", grade = "L", quality = "PREMIUM", health = 0.7,
    soc = 0.25, sourceFarmId = 7, batteryStorageExposure = 0.1}
order = makeOrder("battery", issued)
order.procedures[1].stockCost = 128
order.procedures[1].stockPartPosition = {5, 6, 7}
order = M.deserializeWorkOrder(M.serializeWorkOrder(order))
vehicle, spec = makeVehicle(order)
local ok, reason = M.processWorkOrder(vehicle, 1)
assert(not ok and reason == "procedureFailed", "incompatible stock must cancel the order")
close(spec.batterySoc, 0.5, "a failed replacement keeps the old battery")
assert(#deliveries == 1 and #pending() == 1 and not M.cancelWorkOrder(vehicle))
assert(deliveries[1].farmId == 7 and deliveries[1].position[3] == 7 and deliveries[1].cost == 128)
P.updateServer(30000)
assert(#deliveries == 1, "an outstanding load must not be retried")
deliveries[1].callback(nil)
assert(#pending() == 1, "a failed delivery must remain recoverable")
local saved = {}
local function write(_, key, value) saved[key] = value end
local function read(_, key, fallback) return saved[key] or fallback end
local xml = {
    setString = write, setInt = write, getString = read, getInt = read,
    hasProperty = function(_, key) return saved[key] ~= nil or saved[key .. "#id"] ~= nil end,
    save = function() end, delete = function() end
}
g_currentMission.missionInfo.savegameDirectory = "test"
fileExists = function() return true end
XMLFile = {create = function() return xml end, loadIfExists = function() return xml end}
WS.flushPendingSync()
assert(WS.saveToXMLFile())
WS.reset()
assert(WS.loadFromXMLFile() and #pending() == 1)
WS.synchronize({sendEvent = checkSync})
P.updateServer(30000)
assert(#deliveries == 2 and deliveries[2].grade == "L" and deliveries[2].quality == "PREMIUM")
E.setStorageExposure(0.5)
local returned = received()
deliveries[2].callback(returned)
assert(not returned.isDeleted and returned.cost == 128 and #pending() == 0)
close(returned.state.soc, E.getExposedBatterySoc(0.25, 0.7, 0.4), "return includes storage until delivery once")
P.updateServer(30000)
assert(#deliveries == 2, "a successful return consumes its claim")

order = makeOrder("airFilter", filter)
order.procedures[1].stockPartPosition = {1, 2, 3}
order.completedProcedures[1] = makeOrder("battery", issued).procedures[1]
order.completedProcedures[1].status = M.PROCEDURE_STATUS.COMPLETED
vehicle, spec = makeVehicle(order)
assert(M.cancelWorkOrder(vehicle))
assert(#deliveries == 3 and deliveries[3].unboxed and deliveries[3].farmId == 1)
returned = received()
deliveries[3].callback(returned)
close(returned.state.clogging, 0.6, "returned filter clogging")
close(returned.state.permanentClogging, 0.3, "returned filter permanent clogging")
close(spec.consumables.airFilter.clogging, 0.8, "cancel keeps installed filter")
assert(#pending() == 0 and not M.cancelWorkOrder(vehicle) and #deliveries == 3)

order = makeOrder("airFilter", {grade = "M", quality = "PREMIUM", clogging = 0, permanentClogging = 0})
order.paidAmount = 20
local procedure = order.procedures[1]
procedure.stockPartPosition, procedure.paid, procedure.price = {1, 2, 3}, true, 20
vehicle, spec = makeVehicle(order)
ADS_Workshop.changeFarmBalance = function() return false end
assert(not M.cancelWorkOrder(vehicle) and #pending() == 0 and #deliveries == 3)
assert(procedure.stockPartState and procedure.paid and order.status == M.WORK_ORDER_STATUS.RUNNING)
ADS_Workshop.changeFarmBalance = function(_, amount) return amount == 20 end
assert(M.cancelWorkOrder(vehicle) and #deliveries == 4 and not deliveries[4].unboxed)
deliveries[4].callback(received())
assert(#pending() == 0)

-- A completed replacement returns only the previous part. A flat battery
-- must not acquire either a charge or voltage, even for one server tick.
local removed = {}
ADS_ConsumablePack.spawnRemovedPartServer = function(_, key, state)
    assert(key == "battery")
    removed[#removed + 1] = state
end
order = makeOrder("battery", {targetId = "battery", grade = "M", quality = "PREMIUM", health = 0.55, soc = 0})
order.procedures[1].stockPartPosition = {1, 2, 3}
vehicle, spec = makeVehicle(order)
vehicle.updateConditionLevel = function() end
vehicle.getConditionLevel = function() return 1 end
vehicle.getActiveBreakdowns = function() return {} end
spec.maintenanceLog, spec.activeIndicators = {}, {}
assert(M.processWorkOrder(vehicle, 1) and order.status == M.WORK_ORDER_STATUS.COMPLETED)
assert(#removed == 1 and removed[1].soc == 0.5 and removed[1].health == 0.4)
assert(spec.batterySoc == 0 and spec.batteryChargeAh == 0 and spec.systemVoltageV == 0)
assert(spec.lastLogEntry.conditionData.batterySoc == 0 and spec.lastLogEntry.conditionData.batteryHealth == 0.55)
assert(not M.cancelWorkOrder(vehicle) and #deliveries == 4 and #pending() == 0)

print("ADS_WorkshopStockPartsTest passed")
