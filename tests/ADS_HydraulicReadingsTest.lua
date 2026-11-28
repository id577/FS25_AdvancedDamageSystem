-- Instrument readings follow the server simulation, not nominal pump capacity.
-- Typed streams cover absence, zero, maximum readings and remote clients.
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
AdvancedDamageSystem = {getVehicleCapability = function() return true end}
ADS_Components = {hasComponent = function() return true end}
dofile("scripts/core/ADS_Hydraulic.lua")
local H = ADS_Hydraulic
local motor = {peakMotorPower = 100, maxRpm = 2200,
    getLastModulatedMotorRpm = function() return 1800 end}
local dirty = 0
local server = {isServer = true, motorStarted = true,
    spec_AdvancedDamageSystem = {transmissionTemperature = 55, hydraulicOilTemperature = 32,
        adsDirtyFlag_vehicleState = 8, implements = {}},
    getMotor = function() return motor end, getTotalMass = function() return 5 end,
    getIsMotorStarted = function(self) return self.motorStarted end,
    raiseDirtyFlags = function(_, flag) assert(flag == 8); dirty = dirty + 1 end}
H.setOverride(server, "pumpType", "gear")
H.setOverride(server, "pumpFlowLpm", 100)
server.adsSeparateHydraulicCircuit = true
assert(H.getReadings(server) == nil, "no invented values before the first sample")
H.update(server, 200)
local temperature, flow, pressure = H.getReadings(server)
local state = H.getState(server)
assert(temperature == 32, "separate circuit uses its own oil temperature")
assert(math.abs(flow - state.pumpFlow) <= 0.05 and flow < 100,
    "instrument reads actual delivery at current RPM, not nameplate flow")
assert(math.abs(pressure - state.pressure) <= 0.5, "whole-bar reading follows pump outlet pressure")
local lastDirty = dirty
H.update(server, 200)
assert(dirty == lastDirty, "identical samples do not raise dirty flags")
server.adsSeparateHydraulicCircuit = false
assert(H.getReadings(server) == 55, "shared circuit uses transmission oil temperature")

local function warnings()
    local _, _, _, hot, flowHigh, pressureHigh, temperatureState = H.getReadings(server)
    return hot, flowHigh, pressureHigh, temperatureState
end
for _, separate in ipairs({false, true}) do
    server.adsSeparateHydraulicCircuit = separate
    local limits = separate and ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.SEPARATE
        or ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.SHARED
    local field = separate and "hydraulicOilTemperature" or "transmissionTemperature"
    for _, row in ipairs({
        {29.9, false, "COOL"}, {30, false}, {limits.TEMPERATURE_THRESHOLD - 0.1, false},
        {limits.TEMPERATURE_THRESHOLD, true, "WARNING"}, {99.9, true, "WARNING"}, {100, true, "CRITICAL"}
    }) do
        server.spec_AdvancedDamageSystem[field] = row[1]
        local hot, _, _, temperatureState = warnings()
        assert(hot == row[2] and temperatureState == row[3], "temperature state at " .. row[1] .. " C")
    end
end
server.adsSeparateHydraulicCircuit = false
server.spec_AdvancedDamageSystem.transmissionTemperature = 55
server.spec_AdvancedDamageSystem.hydraulicOilTemperature = 32

-- Supply controlled operating points to the instrument sampler while keeping
-- the regular update, dirty-flag handling and pump data resolution in use.
local solve = H.solve
local sampleFlow, samplePressure = 85, 170
H.solve = function(...)
    local result = solve(...)
    result.pumpFlow, result.pressure = sampleFlow, samplePressure
    return result
end
H.setOverride(server, "reliefPressureBar", 200)
H.setOverride(server, "pumpType", "loadSensing")
H.update(server, 200)
local _, flowHigh, pressureHigh = warnings()
assert(not flowHigh and not pressureHigh, "exactly 85 percent does not warn")
sampleFlow, samplePressure = 85.1, 171
H.update(server, 200)
local _, flowHigh, pressureHigh = warnings()
assert(flowHigh and pressureHigh, "readings strictly above 85 percent warn")
H.setOverride(server, "pumpType", "gear")
H.update(server, 200)
local _, flowHigh, pressureHigh = warnings()
assert(not flowHigh and pressureHigh, "open-centre flow stays white while high pressure still warns")
H.setOverride(server, "pumpType", "loadSensing")
H.update(server, 200)
local _, flowHigh, pressureHigh = warnings()
assert(flowHigh and pressureHigh, "switching back to load-sensing restores the flow warning")
local highDirty = dirty
H.setOverride(server, "pumpFlowLpm", 200)
H.setOverride(server, "reliefPressureBar", 250)
H.update(server, 200)
local _, flowHigh, pressureHigh = warnings()
assert(not flowHigh and not pressureHigh and dirty > highDirty,
    "changed limits synchronize new warning colours even when numbers stay the same")
H.solve = solve
H.setOverride(server, "pumpType", "gear")
H.setOverride(server, "pumpFlowLpm", 100)
H.setOverride(server, "reliefPressureBar", nil)
H.update(server, 200)
_, flow, pressure = H.getReadings(server)
lastDirty = dirty

local function stream()
    return {items = {}, position = 0}
end
streamWriteBool = function(s, value)
    assert(type(value) == "boolean")
    s.items[#s.items + 1] = {"bool", value}
    return value
end
streamWriteUIntN = function(s, value, bits)
    assert(value >= 0 and value < 2 ^ bits and value == math.floor(value))
    s.items[#s.items + 1] = {bits, value}
end
local function read(s, kind)
    s.position = s.position + 1
    local item = assert(s.items[s.position], "read beyond stream")
    assert(item[1] == kind, "stream types and bit widths match")
    return item[2]
end
streamReadBool = function(s) return read(s, "bool") end
streamReadUIntN = function(s, bits) return read(s, bits) end
local client = {isServer = false, adsSeparateHydraulicCircuit = false,
    spec_AdvancedDamageSystem = {transmissionTemperature = 55}}
local function roundTrip()
    local s = stream()
    H.writeReadings(server, s)
    H.readReadings(client, s)
    assert(s.position == #s.items, "stream consumes exactly the written data")
end
roundTrip()
local clientTemp, clientFlow, clientPressure = H.getReadings(client)
assert(clientTemp == 55 and clientFlow == flow and clientPressure == pressure,
    "remote client gets the same readings without running physics")
assert(H.getDemandReading(server) ~= nil and H.getDemandReading(client) == H.getDemandReading(server),
    "the demanded flow reaches remote clients")
server.motorStarted = false
H.update(server, 200)
roundTrip()
local _, stoppedFlow, stoppedPressure = H.getReadings(client)
assert(stoppedFlow == 0 and stoppedPressure == 0, "engine off clears live flow and supply pressure")
assert(H.getDemandReading(client) == 0, "engine off clears the demand reading")
assert(dirty > lastDirty, "stopping the pump synchronizes zero readings")
server.spec_AdvancedDamageSystem.hydraulicReadings = {flow = 65535, pressure = 65535,
    flowWarning = true, pressureWarning = true}
roundTrip()
local _, maxFlow, maxPressure = H.getReadings(client)
assert(maxFlow == 6553.5 and maxPressure == 65535, "stream bounds retain instrument precision")
local _, _, _, _, clientFlowWarning, clientPressureWarning = H.getReadings(client)
assert(clientFlowWarning and clientPressureWarning, "server warning flags reach remote clients")
ADS_Config.HYDRAULICS.SIMULATION.ENABLED = false
H.update(server, 200)
roundTrip()
assert(H.getReadings(client) == nil, "disabled simulation clears stale remote readings")
assert(H.getReadings({}) == nil and H.getReadings(nil) == nil, "non-ADS objects have no readings")

-- Exercise both actual owning serializers, including the following field, so
-- an asymmetrical insertion cannot quietly consume another subsystem's data.
AdvancedDamageSystem.sanitizeNumber = function(value, fallback, minimum, maximum)
    value = tonumber(value) or fallback or 0
    if minimum ~= nil then value = math.max(value, minimum) end
    if maximum ~= nil then value = math.min(value, maximum) end
    return value
end
dofile("scripts/core/ADS_VehicleState.lua")
server.getOperatingTime = function() return 1000 end
client.getOperatingTime = function() return 0 end
client.setOperatingTime = function(_, value, loading) assert(value == 1000 and loading == true) end
function bitAND(first, second) return first == second and first or 0 end
streamWriteFloat32 = function(s, value) s.items[#s.items + 1] = {"float", value} end
streamReadFloat32 = function(s) return read(s, "float") end
for _, present in ipairs({true, false}) do
    server.spec_AdvancedDamageSystem.hydraulicReadings = present and {flow = 1524, pressure = 210,
        flowWarning = true, pressureWarning = true} or nil
    for _, update in ipairs({false, true}) do
        local s = stream()
        if update then
            ADS_VehicleState.writeUpdateStream(server, s, 8)
        else
            ADS_VehicleState.writeStream(server, s)
        end
        streamWriteUIntN(s, 311, 9)
        if update then
            ADS_VehicleState.readUpdateStream(client, s)
        else
            ADS_VehicleState.readStream(client, s)
        end
        assert(streamReadUIntN(s, 9) == 311 and s.position == #s.items,
            "initial/update payload preserves the next field and consumes the same types")
        local _, receivedFlow, receivedPressure = H.getReadings(client)
        assert((present and receivedFlow == 152.4 and receivedPressure == 210)
            or (not present and client.spec_AdvancedDamageSystem.hydraulicReadings == nil),
            "both owning streams publish or clear the remote instruments")
        if present then
            local _, _, _, _, flowWarning, pressureWarning = H.getReadings(client)
            assert(flowWarning and pressureWarning, "initial/update streams preserve both warning flags")
        end
    end
end
local clean = stream()
ADS_VehicleState.writeUpdateStream(server, clean, 0)
ADS_VehicleState.readUpdateStream(client, clean)
assert(#clean.items == 1 and clean.position == 1, "clean update sends no hydraulic payload")
print("ADS hydraulic readings tests passed")
