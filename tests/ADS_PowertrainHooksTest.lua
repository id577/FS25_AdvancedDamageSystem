-- Exercises the production engine/PTO wrappers and their native call chain.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
ADS_Config = { VEHICLE_PERFORMANCE = { MOTOR_SCALE_MIN = 0.2, MOTOR_SCALE_MAX = 1.25 } }
local engineCalls, loggedErrors, resolutions = 0, 0, 0
local failResolution = false
local M = { EffectRegistry = { ENGINE_TORQUE_MODIFIER = {}, PTO_TORQUE_TRANSFER_MODIFIER = {} } }
M.resolveEffect = function(vehicle, effectId)
    resolutions = resolutions + 1
    if failResolution then error("effect lookup failed") end
    return vehicle ~= nil and vehicle.effects ~= nil and vehicle.effects[effectId] or nil
end
ADS_VehiclePerformance = M
Utils = { overwrittenFunction = function(previous, overwrite)
    return function(self, ...) return overwrite(self, previous, ...) end
end }
VehicleMotor = { getTorqueCurveValue = function(motor, rpm)
    engineCalls = engineCalls + 1
    equal(rpm, 1800, "RPM forwarded")
    return motor.baseTorque
end }
local excluded = {}
PowerConsumer = { getTotalConsumedPtoTorque = function(consumer, exclude, expected, ignorePeak)
    equal(exclude, excluded, "excluded vehicle forwarded")
    equal(expected, true, "expected flag forwarded")
    equal(ignorePeak, false, "peak flag forwarded")
    if consumer.fail then error("native demand failed") end
    local demand = consumer.demand
    for _, child in ipairs(consumer.children or {}) do
        demand = demand + PowerConsumer.getTotalConsumedPtoTorque(child, exclude, expected, ignorePeak)
    end
    return demand, consumer.multiplier
end }

local file = assert(io.open("scripts/core/ADS_VehiclePerformance.lua", "r"))
local source = file:read("*a"):gsub("\r\n", "\n")
file:close()
local scaleStart = assert(source:find("local function getMotorPerformanceScale(", 1, true))
local scaleEnd = assert(source:find("function M.didCrossEffectThreshold(", scaleStart, true))
local hooksStart = assert(source:find("M.EffectRegistry.ENGINE_TORQUE_MODIFIER.handler =", 1, true))
local hooksEnd = assert(source:find("--               FUEL_CONSUMPTION_MODIFIER", hooksStart, true))
local chunk = "local M = ADS_VehiclePerformance\nlocal function log_dbg(...) hookErrorLogged() end\n"
    .. source:sub(scaleStart, scaleEnd - 1) .. source:sub(hooksStart, hooksEnd - 1)
hookErrorLogged = function() loggedErrors = loggedErrors + 1 end
assert(loadstring(chunk, "ADS powertrain hooks"))()

local engineVehicle = { spec_AdvancedDamageSystem = {}, effects = {} }
local motor = { vehicle = engineVehicle, baseTorque = 100 }
equal(VehicleMotor.getTorqueCurveValue(motor, 1800), 100, "healthy engine")
for _, sample in ipairs({{-0.5, 50}, {-2, 20}, {1, 125}, {"-0.25", 75}}) do
    engineVehicle.effects.ENGINE_TORQUE_MODIFIER = {value = sample[1]}
    equal(VehicleMotor.getTorqueCurveValue(motor, 1800), sample[2], "engine effect and scale bounds")
end
motor.vehicle = {}
equal(VehicleMotor.getTorqueCurveValue(motor, 1800), 100, "non-ADS engine passes through")
motor.vehicle = nil
equal(VehicleMotor.getTorqueCurveValue(motor, 1800), 100, "unattached motor passes through")
equal(engineCalls, 7, "native engine called once per query")

local root = { effects = { PTO_TORQUE_TRANSFER_MODIFIER = {value = 0.5} } }
local leaf = { demand = 10, multiplier = 7, getRootVehicle = function() return root end }
local branch = { demand = 20, multiplier = 4, children = {leaf}, getRootVehicle = function() return root end }
local consumer = { demand = 30, multiplier = 3, children = {branch}, getRootVehicle = function() return root end }
local function query(object) return PowerConsumer.getTotalConsumedPtoTorque(object, excluded, true, false) end
local before = resolutions
local demand, multiplier = query(consumer)
equal(demand, 90, "three-level demand is scaled once")
equal(multiplier, 3, "native virtual multiplier preserved")
equal(resolutions - before, 1, "only aggregate resolves the effect")
root.effects.PTO_TORQUE_TRANSFER_MODIFIER.value = -2
equal(query(consumer), 0, "PTO scale cannot become negative")
root.effects.PTO_TORQUE_TRANSFER_MODIFIER.value = "0.25"
equal(query(consumer), 75, "numeric PTO effect")
root.effects = {}
equal(query(consumer), 60, "no PTO effect passes through")
local ordinary = { demand = 12, multiplier = 9 }
demand, multiplier = query(ordinary)
equal(demand, 12, "consumer without root method")
equal(multiplier, 9, "ordinary multiplier")

consumer.fail = true
demand, multiplier = query(consumer)
equal(demand, 0, "native failure fallback demand")
equal(multiplier, 1, "native failure fallback multiplier")
consumer.fail = false
root.effects.PTO_TORQUE_TRANSFER_MODIFIER = {value = 0.5}
equal(query(consumer), 90, "native failure does not poison later calls")
branch.fail = true
equal(query(consumer), 45, "nested native failure retains outer demand and modifier")
branch.fail = false
equal(query(consumer), 90, "nested failure context restored")
equal(loggedErrors, 2, "native failures logged")

-- A failure in ADS resolution must also release the aggregation context.
failResolution = true
local ok, message = pcall(query, consumer)
equal(ok, false, "ADS errors remain visible to caller")
assert(tostring(message):find("effect lookup failed", 1, true))
failResolution = false
equal(query(consumer), 90, "ADS failure does not suppress the next modifier")
consumer.getRootVehicle = function() error("root lookup failed") end
equal(pcall(query, consumer), false, "root lookup errors remain visible")
consumer.getRootVehicle = function() return root end
equal(query(consumer), 90, "root lookup failure context restored")

VehicleMotor.getTorqueCurveValue = Utils.overwrittenFunction(VehicleMotor.getTorqueCurveValue, function(self, nextTorque, rpm)
    return nextTorque(self, rpm) + 10
end)
motor.vehicle = engineVehicle
engineVehicle.effects.ENGINE_TORQUE_MODIFIER = {value = -0.5}
equal(VehicleMotor.getTorqueCurveValue(motor, 1800), 60, "another engine wrapper composes with ADS")
PowerConsumer.getTotalConsumedPtoTorque = Utils.overwrittenFunction(PowerConsumer.getTotalConsumedPtoTorque, function(self, nextDemand, ...)
    local value, virtualMultiplier = nextDemand(self, ...)
    return value + 2, virtualMultiplier
end)
demand, multiplier = query(consumer)
equal(demand, 98, "another PTO wrapper composes at every aggregation level")
equal(multiplier, 3, "chained wrapper retains virtual multiplier")

-- Scripted map objects may have Motorized and a motor without a physics node.
-- These shapes reproduce Hof Bergmann's relaxing station and silo conveyor.
local refreshCalls = 0
local mapObject = {spec_AdvancedDamageSystem = {}, effects = {}}
mapObject.updateMotorProperties = function(self)
    assert(self.spec_motorized.motorizedNode ~= nil and self.spec_motorized.motorizedNode ~= 0,
        "native motor refresh needs a physics node")
    refreshCalls = refreshCalls + 1
end
equal(M.refreshMotorPerformance(nil, true), false, "missing vehicle is safe")
equal(M.refreshMotorPerformance(mapObject, false), false, "missing Motorized state is safe")
mapObject.spec_motorized = {motorizedNode = 123}
equal(M.refreshMotorPerformance(mapObject, true), false, "missing motor is safe even with force")
mapObject.spec_motorized = {motor = {}}
for _, force in ipairs({false, true}) do
    equal(M.refreshMotorPerformance(mapObject, force), false, "scripted motor without node is safe")
end
mapObject.spec_motorized.motorizedNode = 0
equal(M.refreshMotorPerformance(mapObject, true), false, "zero node is safe")
equal(mapObject.spec_AdvancedDamageSystem.lastAppliedMotorPerformanceScale, nil, "skips leave scale uncached")
equal(refreshCalls, 0, "unsupported objects never reach native physics")
mapObject.spec_motorized.motorizedNode = 123
equal(M.refreshMotorPerformance(mapObject, false), true, "later node permits the initial refresh")
equal(mapObject.spec_AdvancedDamageSystem.lastAppliedMotorPerformanceScale, 1, "successful scale is cached")
equal(M.refreshMotorPerformance(mapObject, false), false, "unchanged scale skips physics")
mapObject.effects.ENGINE_TORQUE_MODIFIER = {value = -0.5}
equal(M.refreshMotorPerformance(mapObject, false), true, "changed torque refreshes physics")
equal(M.refreshMotorPerformance(mapObject, true), true, "force refreshes an unchanged valid motor")
equal(refreshCalls, 3, "only valid required refreshes reach native physics")
local nativeRefresh = mapObject.updateMotorProperties
mapObject.updateMotorProperties = function() error("native motor refresh failed") end
mapObject.effects.ENGINE_TORQUE_MODIFIER.value = -0.25
equal(pcall(M.refreshMotorPerformance, mapObject, false), false, "native failures stay visible")
equal(mapObject.spec_AdvancedDamageSystem.lastAppliedMotorPerformanceScale, 0.5, "failed refresh preserves old scale")
mapObject.updateMotorProperties = nativeRefresh
equal(M.refreshMotorPerformance(mapObject, false), true, "failed refresh can retry the same target scale")
equal(mapObject.spec_AdvancedDamageSystem.lastAppliedMotorPerformanceScale, 0.75, "retry caches successful scale")

VehicleMotor, PowerConsumer = nil, nil
assert(loadstring(chunk, "ADS powertrain hooks without native classes"))()
print("ADS powertrain hook tests passed: " .. assertions .. " assertions")
