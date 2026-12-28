-- Another mod's dirty flag can overlap ours on vehicles with many
-- specializations, so an update may arrive with every ADS bit set. Such an
-- update must not resend unchanged state, and real changes must still arrive.
-- Run: python tests/run_tests.py ADS_DirtyFlagOverlapTest.lua
local function noop() end
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
source, addModEventListener, addConsoleCommand = dofile, noop, noop
g_currentModDirectory, g_currentModName, g_time = "", "ADS", 0
g_modsDirectory, g_baseDirectory = "C:/Mods/", "C:/Game/"
g_currentMission = {
    environment = {currentDay = 1, dayTime = 1, currentMonotonicDay = 1, daysPerPeriod = 1},
    getIsServer = function() return true end
}
g_modIsLoaded = {FS25_UsedEquipmentYards = true}
FS25_UsedEquipmentYards = {UsedEquipmentYards = {findItemForVehicle = function(v) return v.listing end}}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_TRAILER = 2, JOINTTYPE_TRAILERLOW = 3}
FillType = {ELECTRICCHARGE = 1, DIESEL = 2}
Event, Class, InitEventClass = {}, function(t) return {__index = t} end, noop
Logging = {warning = noop}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/events/ADS_VehicleExclusionEvent.lua")
dofile("scripts/events/ADS_LogEntrySyncEvent.lua")
dofile("scripts/events/ADS_AcceleratorPedalLimitEvent.lua")
dofile("scripts/input/ADS_ThrottleControl.lua")
dofile("scripts/events/ADS_UEYItemSyncEvent.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
ADS_UsedVehicles.installCompatibilityAliases()
local A = AdvancedDamageSystem

local function vehicle(server, fuel, name, savegame)
    local flag = 0.5
    local v = setmetatable({
        isServer = server, isClient = not server, uniqueId = server and "server" or "local",
        type = {name = "tractor"}, configFileName = "sample.xml",
        spec_AdvancedDamageSystem = {}, spec_motorized = {consumers = {{fillType = fuel}}},
        getNextDirtyFlag = function() flag = flag * 2 return flag end, raiseDirtyFlags = noop,
        getOperatingTime = function() return 3600000 end, setOperatingTime = noop,
        getTotalMass = function() return 6 end, getName = function() return "Loader" end,
        getBrand = function() return 1 end, getPrice = function() return 50000 end,
        getFullName = function() return name or "Loader" end,
        getIsMotorStarted = function() return false end, isUnderRoof = function() return false end,
        reconcileEffectLifecycle = noop
    }, {__index = A})
    v:onLoad(savegame)
    v:onPostLoad(savegame)
    return v, v.spec_AdvancedDamageSystem
end

local toClient = {getIsServer = function() return false end}
local fromServer = {getIsServer = function() return true end}
function bitAND(mask, flag) return mask % (2 * flag) >= flag and flag or 0 end
for _, kind in ipairs({"Bool", "String", "Float32", "UIntN", "UInt8", "UInt16", "Int32"}) do
    _G["streamWrite" .. kind] = function(stream, value, bits)
        stream[#stream + 1] = {kind, value, bits}
        return value
    end
    _G["streamRead" .. kind] = function(stream, bits)
        stream.index = stream.index + 1
        local token = assert(stream[stream.index], "read past the end")
        assert(token[1] == kind and token[3] == bits, "unexpected field " .. stream.index)
        return token[2]
    end
end

local server, state = vehicle(true, FillType.DIESEL)
local client, received = vehicle(false, FillType.DIESEL)
local other = vehicle(false, FillType.DIESEL)
local toOther = {getIsServer = function() return false end}
local raised = 0
server.raiseDirtyFlags = function() raised = raised + 1 end
local ALL = 127

local function join(connection, target)
    local stream = {index = 0}
    server:onWriteStream(stream, connection)
    target:onReadStream(stream, fromServer)
    assert(stream.index == #stream)
end
local function update(connection, target)
    local stream = {index = 0}
    server:onWriteUpdateStream(stream, connection, ALL)
    if target ~= nil then
        target:onReadUpdateStream(stream, 0, fromServer)
        assert(stream.index == #stream)
    end
    return #stream
end

local IDLE = 8 -- presence marker and one unset bit for each group
join(toClient, client)
for _ = 1, 30 do
    assert(update(toClient, client) == IDLE, "foreign flags resend no ADS state")
end

-- One change is sent at once. Overlapping flags do not bring it forward again.
state.serviceIntervalHours = 77
ADS_Maintenance.raiseDirty(server)
assert(raised == 1 and update(toClient, client) > IDLE and received.serviceIntervalHours == 77)
for _ = 1, 30 do assert(update(toClient, client) == IDLE) end

-- Repeats slow down, so an unchanged vehicle costs very little.
local repeats = 0
for _ = 1, 3600 do
    g_time = g_time + 1000
    if update(toClient, client) > IDLE then repeats = repeats + 1 end
end
assert(repeats > 4 and repeats <= 20, "unexpected repeats in an hour: " .. repeats)

-- A client that misses several packets in a row recovers without another
-- change or a new connection, while the other client is up to date at once.
join(toOther, other)
state.serviceIntervalHours = 88
ADS_Maintenance.raiseDirty(server)
local lost = 0
local recoveredAfter
for second = 0, 600 do
    update(toOther, other)
    assert(other.spec_AdvancedDamageSystem.serviceIntervalHours == 88)
    if lost < 3 then
        if update(toClient, nil) > IDLE then lost = lost + 1 end
        assert(received.serviceIntervalHours == 77)
    else
        update(toClient, client)
        if received.serviceIntervalHours == 88 then recoveredAfter = second break end
    end
    g_time = g_time + 1000
end
assert(lost == 3 and recoveredAfter ~= nil and recoveredAfter <= 60,
    "client did not recover from three lost packets")

-- The server asks for the repeat itself; no other mod has to raise a flag.
state.serviceIntervalHours = 99
ADS_Maintenance.raiseDirty(server)
update(toClient, nil)
update(toOther, other)
raised, g_time = 0, g_time + 1500
for _, name in ipairs({"updateThermalSystems", "updateBatterySystems", "updateLubricationPoints",
    "updateBreakdownSystems", "updateFactors", "updateComponents"}) do
    server[name] = noop -- the simulation itself is not under test
end
for _, module in ipairs({ADS_VehicleState, ADS_Thermal, ADS_Electrical, ADS_Consumables,
    ADS_Components, ADS_VehiclePerformance, ADS_Maintenance}) do
    module.markDirty = noop
end
ADS_Leasing, ADS_ParkedLeaks = {refreshService = noop}, {updateServer = noop}
ADS_Warranty, ADS_AIWorker = {refresh = noop}, {updateShift = noop}
server:adsUpdate(250, {inactive = true})
local afterFirst = raised
server:adsUpdate(250, {inactive = true})
assert(afterFirst > 0 and raised == afterFirst, "a due repeat is requested once")
update(toClient, client)
assert(received.serviceIntervalHours == 99)

-- Without a join record a connection receives every group.
toOther = {getIsServer = function() return false end}
assert(update(toOther, other) > IDLE and other.spec_AdvancedDamageSystem.serviceIntervalHours == 99)
join(toOther, other)
assert(update(toOther, other) == IDLE)
print("ADS dirty flag overlap: idle, change, repeats, lost packets and second client passed")
