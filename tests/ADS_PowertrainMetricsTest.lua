-- Fuel capture/replication, unchanged metric slots, load fallback and dirty flags.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value)
        if value == nil or value ~= value or value == math.huge or value == -math.huge then
            value = tonumber(fallback) or 0
        end
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end
}
MotorState = { ON = 1, STARTING = 2, OFF = 0 }
dofile("scripts/core/ADS_VehicleState.lua")
local M = ADS_VehicleState
local function vehicle(server, client)
    local result = {
        isServer = server, isClient = client, started = true, motorState = MotorState.ON,
        operatingTime = 1000, motorLoad = 0.8, dirtyCalls = 0,
        spec_motorized = { lastFuelUsage = 42, lastFuelUsageDisplay = 999 },
        spec_AdvancedDamageSystem = { _fuelUsageRaw = 12.5, dynamicMotorLoad = 0.6,
            realOperatingTime = 600, adsDirtyFlag_vehicleState = 1 }
    }
    function result:getIsMotorStarted() return self.started end
    function result:getMotorState() return self.motorState end
    function result:getMotorLoadPercentage() return self.motorLoad end
    function result:getOperatingTime() return self.operatingTime end
    function result:setOperatingTime(value, loading)
        equal(loading, true, "network sets loading flag")
        self.operatingTime = value
    end
    function result:raiseDirtyFlags(flag)
        equal(flag, 1, "vehicle state dirty flag")
        self.dirtyCalls = self.dirtyCalls + 1
    end
    return result
end
local server = vehicle(true, false)
M.updateFuelConsumption(server)
equal(server.spec_AdvancedDamageSystem._fuelUsageRaw, 42, "server captures native consumption")
server.started = false
M.updateFuelConsumption(server)
equal(server.spec_AdvancedDamageSystem._fuelUsageRaw, 0, "stopped engine sends zero")
equal(server.spec_motorized.lastFuelUsage, 42, "server does not overwrite native data")
local host = vehicle(true, true)
M.updateFuelConsumption(host)
equal(host.spec_AdvancedDamageSystem._fuelUsageRaw, 42, "host captures authoritative data")
local client = vehicle(false, true)
M.updateFuelConsumption(client)
equal(client.spec_motorized.lastFuelUsage, 12.5, "client applies replicated consumption")
equal(client.spec_motorized.lastFuelUsageDisplay, 999, "native display remains owned by game")
client.spec_motorized = nil
M.updateFuelConsumption(client)
equal(client.spec_AdvancedDamageSystem._fuelUsageRaw, 12.5, "non-motorized vehicle is unchanged")

local stream, cursor = {}, 1
function streamWriteFloat32(_, value) stream[#stream + 1] = { "float", value } end
function streamWriteBool(_, value)
    stream[#stream + 1] = { "bool", value }
    return value
end
local function read(kind)
    local token = stream[cursor]
    equal(token[1], kind, "wire type/order")
    cursor = cursor + 1
    return token[2]
end
function streamReadFloat32() return read("float") end
function streamReadBool() return read("bool") end
function bitAND(first, second) return first == second and first or 0 end
server = vehicle(true, false)
local packets = {}
for _, isUpdate in ipairs({ false, true }) do
    stream, cursor = {}, 1
    client = vehicle(false, true)
    if isUpdate then
        M.writeUpdateStream(server, 1, 1)
        M.readUpdateStream(client, 1)
    else
        M.writeStream(server, 1)
        M.readStream(client, 1)
    end
    packets[#packets + 1] = stream
    equal(#stream, isUpdate and 6 or 5, "packet field count")
    equal(cursor, #stream + 1, "packet fully consumed")
    equal(stream[isUpdate and 4 or 3][2], 12.5, "fuel wire slot")
    equal(stream[isUpdate and 5 or 4][2], 0.8, "vanilla load wire slot")
    equal(client.spec_AdvancedDamageSystem.dynamicMotorLoad, 0.6, "dynamic load drives client state")
    equal(client.spec_motorized.lastFuelUsage, isUpdate and 42 or 12.5, "initial versus periodic fuel application")
    M.updateFuelConsumption(client)
    equal(client.spec_motorized.lastFuelUsage, 12.5, "periodic replica application")
end
stream, cursor = { { "float", 1000 }, { "float", 600 }, { "float", 12.5 },
    { "float", 0.8 }, { "float", 0 / 0 } }, 1
client = vehicle(false, true)
M.readStream(client, 1)
equal(client.spec_AdvancedDamageSystem.dynamicMotorLoad, 0.8, "invalid dynamic load falls back to vanilla wire slot")
stream, cursor = {}, 1
M.writeUpdateStream(server, 1, 0)
equal(#stream, 1, "clean update carries only dirty marker")
M.readUpdateStream(client, 1)
equal(client.spec_AdvancedDamageSystem.dynamicMotorLoad, 0.8, "clean update does not change metrics")

M.initializeSyncState(server)
server.spec_AdvancedDamageSystem._fuelUsageRaw = 12.6
equal(M.markDirty(server), false, "small fuel change below threshold")
server.spec_AdvancedDamageSystem._fuelUsageRaw = 12.9
equal(M.markDirty(server), true, "fuel change raises dirty flag")
equal(M.markDirty(server), false, "sent fuel baseline avoids repeat dirty")
server.motorState = MotorState.OFF
stream = {}
M.writeStream(server, 1)
equal(stream[4][2], 0, "stopped motor sends zero vanilla load")
print("ADS powertrain metrics tests passed")
