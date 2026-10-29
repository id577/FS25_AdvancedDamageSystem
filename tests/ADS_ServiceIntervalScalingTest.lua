-- Fleet scaling, virtual origins, persistence and admin request regression tests.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ServiceIntervalScalingTest.lua")

local function near(actual, expected)
    assert(math.abs(actual - expected) < 0.00001, tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value) or fallback or 0
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
local M = ADS_Maintenance
local server = true
g_currentMission = {getIsServer = function() return server end}

local function vehicle(hours, interval, elapsed)
    local v = {isServer = true, dirtyCount = 0, spec_AdvancedDamageSystem = {adsDirtyFlag_maintenance = 1}}
    function v:getOperatingTime() return hours * 3600000 end
    function v:raiseDirtyFlags() self.dirtyCount = self.dirtyCount + 1 end
    M.initializeState(v)
    v.spec_AdvancedDamageSystem.serviceIntervalHours = interval
    v.spec_AdvancedDamageSystem.serviceIntervalResetOperatingHours = hours - elapsed
    return v
end

ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1
local young = vehicle(2, 5, 2)
local custom = vehicle(20, 8, 3)
local overdue = vehicle(20, 5, 7)
ADS_Main = {vehicles = {young, custom, overdue, {}}}
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 0.5
assert(M.rescaleServiceIntervals() == 3)
near(M.getServiceInterval(young), 10)
near(M.getServiceIntervalElapsedHours(young), 4)
near(young:getOperatingTime(), 2 * 3600000)
near(young.spec_AdvancedDamageSystem.serviceIntervalResetOperatingHours, -2)
near(M.getServiceInterval(custom), 16)
near(M.getServiceIntervalElapsedHours(custom), 6)
near(M.getServiceIntervalElapsedHours(overdue), 14)
assert(young.dirtyCount == 1)
assert(M.rescaleServiceIntervals() == 0)
assert(young.dirtyCount == 1)

local values = {}
local xml = {
    setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key, fallback) if values[key] == nil then return fallback end return values[key] end
}
M.saveState(young, xml, "vehicle")
local loaded = vehicle(2, 5, 0)
M.loadState(loaded, xml, "vehicle")
near(M.getServiceIntervalElapsedHours(loaded), 4)
near(loaded.spec_AdvancedDamageSystem.serviceIntervalWearMultiplier, 0.5)
M.normalizeState(loaded)
near(M.getServiceIntervalElapsedHours(loaded), 4)
ADS_Main.vehicles = {loaded}
assert(M.rescaleServiceIntervals() == 0)
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1
assert(M.rescaleServiceIntervals() == 1)
near(M.getServiceInterval(loaded), 5)
near(M.getServiceIntervalElapsedHours(loaded), 2)

-- Old saves adopt the rate active at load; manually selected intervals do too.
values["vehicle#serviceIntervalWearMultiplier"] = nil
M.loadState(loaded, xml, "vehicle")
near(loaded.spec_AdvancedDamageSystem.serviceIntervalWearMultiplier, 1)
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 0.5
M.updateServiceInterval(loaded, 8, true, false)
assert(M.rescaleServiceIntervals() == 0)
M.updateServiceInterval(loaded, 0, false, true)
near(M.getServiceIntervalElapsedHours(loaded), 0)

-- Keep the progress fraction when existing interval bounds clamp scaling.
local bounded = vehicle(10, 900, 450)
ADS_Main.vehicles = {bounded}
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 0.25
assert(M.rescaleServiceIntervals() == 1)
near(M.getServiceInterval(bounded), 1000)
near(M.getServiceIntervalElapsedHours(bounded), 500)
server = false
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1
assert(M.rescaleServiceIntervals() == 0)
server = true

-- Initial and update streams retain negative origins and their field order/types.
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
M.writeStream(young, 1)
local client = vehicle(2, 5, 0)
client.isServer = false
M.readStream(client, 1)
assert(cursor == #stream + 1)
near(M.getServiceIntervalElapsedHours(client), 4)
stream, cursor = {}, 1
bitAND = function(a, b) return a == b and a or 0 end
M.writeUpdateStream(young, 1, 1)
M.readUpdateStream(client, 1)
assert(cursor == #stream + 1)
near(M.getServiceIntervalElapsedHours(client), 4)

-- Requests require an admin; only the server may return a result to the GUI.
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_ServiceIntervalEvent.lua")
local isAdmin, responses, results, calls = false, 0, 0, 0
g_currentMission.userManager = {
    getUserIdByConnection = function() return 1 end,
    getUserByUserId = function() return {getIsMasterUser = function() return isAdmin end} end
}
local connection = {
    getIsServer = function() return false end,
    sendEvent = function(_, event) assert(event.isResponse); responses = responses + 1 end
}
M.rescaleServiceIntervals = function() calls = calls + 1; return 3 end
ADS_SettingsPage = {showRescaleServiceIntervalsResult = function(count) assert(count == 3); results = results + 1 end}
ADS_ServiceIntervalRescaleEvent.new(false, 999):run(connection)
assert(calls == 0 and responses == 0)
isAdmin = true
ADS_ServiceIntervalRescaleEvent.new(false, 999):run(connection)
assert(calls == 1 and responses == 1)
ADS_ServiceIntervalRescaleEvent.new(true, 3):run(connection)
assert(calls == 1 and results == 0)
stream, cursor = {}, 1
ADS_ServiceIntervalRescaleEvent.new(true, 3):writeStream(1)
ADS_ServiceIntervalRescaleEvent.emptyNew():readStream(1, {getIsServer = function() return true end})
assert(results == 1 and cursor == #stream + 1)

-- Used vehicles: vanilla damage sets the elapsed part; without damage the
-- vehicle is handed over freshly serviced instead of overdue by its odometer.
local damaged = vehicle(7.5, 5, 0)
damaged.spec_AdvancedDamageSystem.serviceIntervalResetOperatingHours = 0
assert(M.initializeServiceIntervalFromDamage(damaged, 0.4))
near(M.getServiceIntervalElapsedHours(damaged), 2)
local undamaged = vehicle(7.5, 5, 0)
undamaged.spec_AdvancedDamageSystem.serviceIntervalResetOperatingHours = 0
assert(M.initializeServiceIntervalFromDamage(undamaged, 0))
near(M.getServiceIntervalElapsedHours(undamaged), 0)

-- RedTape saves with a zero origin move it to the delivery hours once; an
-- origin set by a later service is kept.
dofile("scripts/ADS_UsedVehicles.lua")
local function redTapeVehicle(hours, deliveryHours, origin)
    local v = vehicle(hours, 7.142857, 0)
    function v:getFullName() return "RedTape test" end
    local spec = v.spec_AdvancedDamageSystem
    ADS_UsedVehicles.initializeState(v)
    spec.redTapeInitialized = true
    spec.redTapeReferenceOperatingTime = deliveryHours * 3600000
    spec.serviceIntervalResetOperatingHours = origin
    return v
end
local demo = redTapeVehicle(7.607, 7.538, 0)
assert(ADS_UsedVehicles.migrateRedTapeServiceBaseline(demo))
near(M.getServiceIntervalElapsedHours(demo), 7.607 - 7.538)
assert(demo.spec_AdvancedDamageSystem.redTapeServiceBaselineVersion == 1)
assert(not ADS_UsedVehicles.migrateRedTapeServiceBaseline(demo))
local serviced = redTapeVehicle(12, 7.538, 10)
assert(not ADS_UsedVehicles.migrateRedTapeServiceBaseline(serviced))
near(M.getServiceIntervalElapsedHours(serviced), 2)
assert(serviced.spec_AdvancedDamageSystem.redTapeServiceBaselineVersion == 1)
values = {}
xml.hasProperty = function() return true end
ADS_UsedVehicles.saveState(demo, xml, "vehicle")
local reloaded = redTapeVehicle(7.607, 7.538, 0)
ADS_UsedVehicles.loadState(reloaded, xml, "vehicle")
assert(reloaded.spec_AdvancedDamageSystem.redTapeServiceBaselineVersion == 1)
assert(not ADS_UsedVehicles.migrateRedTapeServiceBaseline(reloaded))
print("ADS service interval scaling tests passed")
