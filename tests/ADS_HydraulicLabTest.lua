-- Test Lab overrides drive the regular solver and stay separate from console
-- settings, factory capabilities and the persistent oil architecture.
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
AdvancedDamageSystem = {
    getVehicleCapability = function(vehicle, id)
        if id == "hydraulicsEnabled" then return not vehicle.noHydraulics end
        return false
    end
}
ADS_Components = {hasComponent = function() return true end}
dofile("scripts/core/ADS_Hydraulic.lua")
local H = ADS_Hydraulic

local dirty = 0
local motor = {peakMotorPower = 100, maxRpm = 2200,
    getLastModulatedMotorRpm = function() return 1800 end}
local function machine(isServer)
    return {
        isServer = isServer, motorStarted = true,
        spec_AdvancedDamageSystem = {transmissionTemperature = 55, year = 2020,
            adsDirtyFlag_vehicleState = 8, implements = {}},
        spec_attacherJoints = {attacherJoints = {{allowsLowering = true}}},
        getMotor = function() return motor end,
        getTotalMass = function() return 5 end,
        getIsMotorStarted = function(self) return self.motorStarted end,
        raiseDirtyFlags = function(_, flag) assert(flag == 8); dirty = dirty + 1 end
    }
end
local server, client, other = machine(true), machine(false), machine(true)
local circuit = H.getLabReading(server, "sharedTransmissionCircuit")
assert(circuit == 0 or circuit == 1, "oil architecture remains visible")
assert(not H.setLabOverride(server, "sharedTransmissionCircuit", 1 - circuit),
    "the lab cannot change persistent oil architecture")
assert(not H.setLabOverride(client, "pumpType", 1), "only the server can set overrides")
assert(not H.setLabOverride(server, "pumpType", 1.5), "fractional enum selections are invalid")
assert(not H.setLabOverride(server, "testFlowLpm", math.huge), "infinite flow is invalid")
assert(not H.setLabOverride(server, "testPressureBar", 601), "unsafe input bounds are enforced")
assert(not H.setLabOverride(server, "frontLiftCapacityKg", 3000), "there is no front hitch to tune")
assert(not H.setLabOverride(server, "boomLiftCapacityKg", 3000), "there is no onboard boom to tune")
assert(not H.setLabOverride(server, "unrelated", 1), "unrecognized inputs are rejected")
assert(dirty == 0, "rejected requests do not synchronize")
other.noHydraulics = true
assert(not H.setLabOverride(other, "pumpFlowLpm", 100), "work hydraulics are required")
assert(H.getLabReading(other, "pumpFlowLpm") == nil and next(H.getLabTelemetry(other)) == nil)
other.noHydraulics = nil

assert(H.setOverride(server, "pumpFlowLpm", 95))
assert(H.setOverride(server, "separateSteeringPump", true))
assert(H.setLabOverride(server, "pumpType", 2))
assert(H.setLabOverride(server, "pumpFlowLpm", 120))
assert(H.setLabOverride(server, "reliefPressureBar", 200))
assert(H.setLabOverride(server, "ratedRpm", 1800))
assert(H.setLabOverride(server, "autoThrottle", 0))
assert(H.setLabOverride(server, "separateSteeringPump", 0))
assert(H.setLabOverride(server, "rearLiftCapacityKg", 5000))
assert(H.setLabOverride(server, "testFlowLpm", 70))
assert(H.setLabOverride(server, "testPressureBar", 150))
assert(dirty == 9, "each meaningful change raises the existing synchronization flag")
assert(H.setLabOverride(server, "autoThrottle", 0) and dirty == 9, "unchanged override is a no-op")
assert(H.getLabOverride(other, "pumpFlowLpm") == nil, "overrides are per-machine")
local pump = H.resolvePump(server)
assert(pump.type == "loadSensing" and pump.maxFlow == 120 and pump.relief == 200 and pump.ratedRpm == 1800)
assert(pump.rearLift == 5000 and not pump.separateSteeringPump, "the native solver sees the typed overrides")
assert(H.getDataValue(server, "pumpFlowLpm", true) == nil, "nominal data ignores all transient overrides")
server.hasBreakdown = function() return true end
assert(H.getEffectiveAutoThrottleMode(server, pump) == "none", "an explicit off overrides retrofit auto-throttle")
server.hasBreakdown = nil

H.update(server, 200)
local state, readings = H.getState(server), H.getLabTelemetry(server)
assert(#state.consumers == 1 and state.consumers[1].functionId == "labWorkload")
assert(readings.demandLpm == 70 and readings.deliveredFlowLpm == 70 and readings.availableFlowLpm > 70)
assert(readings.pressureBar > 150 and readings.pressureBar < 200 and readings.reliefPressureBar == 200)
assert(readings.pumpPowerKw == readings.flowLpm * readings.pressureBar / 600)
assert(readings.loadPercent == readings.pressureBar / 200 * 100 and readings.flowLoadPercent < 100)

assert(H.setLabOverride(server, "testPressureBar", 225))
H.update(server, 200)
state, readings = H.getState(server), H.getLabTelemetry(server)
assert(state.isReliefOpen and state.isOverloaded and readings.deliveredFlowLpm == 0)
assert(readings.pressureBar == 200 and readings.loadPercent == 100)

local function write(s, kind, value)
    s[#s + 1] = {kind, value}
    return value
end
local function read(s, kind)
    s.position = s.position + 1
    assert(s[s.position][1] == kind, "wire format mismatch")
    return s[s.position][2]
end
function streamWriteBool(s, value) return write(s, "bool", value) end
function streamReadBool(s) return read(s, "bool") end
function streamWriteUIntN(s, value, bits) write(s, bits, value) end
function streamReadUIntN(s, bits) return read(s, bits) end
function streamWriteFloat32(s, value) write(s, "float", value) end
function streamReadFloat32(s) return read(s, "float") end
local function roundTrip()
    local stream = {position = 0}
    H.writeReadings(server, stream)
    H.readReadings(client, stream)
    assert(stream.position == #stream)
end
roundTrip()
assert(H.getLabOverride(client, "autoThrottle") == 0 and H.getLabReading(client, "autoThrottle") == 0)
assert(H.getLabOverride(client, "pumpType") == 2 and H.getLabReading(client, "pumpFlowLpm") == 120)
assert(H.getLabReading(client, "testPressureBar") == 225 and H.getLabTelemetry(client).demandLpm == 70)
assert(H.getLabTelemetry(client).availableFlowLpm == nil, "clients use the authoritative extended telemetry sample")

server.motorStarted = false
H.update(server, 200)
readings = H.getLabTelemetry(server)
assert(readings.flowLpm == 0 and readings.demandLpm == 0 and readings.pressureBar == 0)
assert(H.getLabOverride(server, "testFlowLpm") == 70, "the test resumes only if the engine runs")
server.motorStarted = true
for id in pairs(H.LAB_LIMITS) do assert(H.setLabOverride(server, id, nil) or H.getLabReading(server, id) == nil) end
assert(H.getLabOverride(server, "pumpFlowLpm") == nil and H.getLabReading(server, "pumpFlowLpm") == 95)
assert(H.getLabReading(server, "separateSteeringPump") == 1, "Auto restores console precedence")
assert(H.getLabReading(server, "sharedTransmissionCircuit") == circuit, "circuit untouched")
H.update(server, 200)
assert(H.getLabTelemetry(server).demandLpm == 0, "removing the test flow unloads the circuit")
roundTrip()
assert(client.adsHydraulicLabOverrides == nil and H.getLabReading(client, "testPressureBar") == 0)
print("ADS Hydraulic Lab tests passed")
