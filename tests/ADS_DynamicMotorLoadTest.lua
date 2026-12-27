-- Vanilla engine load, equipment-gated damping compensation, draft fluctuations,
-- factor routing and unchanged network tests.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_DynamicMotorLoadTest.lua")

local assertionCount = 0
local function assertNear(actual, expected, message)
    assertionCount = assertionCount + 1
    if type(actual) ~= "number" or actual ~= actual or math.abs(actual - expected) > 0.000001 then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function assertTrue(value, message)
    assertionCount = assertionCount + 1
    if not value then error(message) end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value)
        if result == nil or result ~= result or result == math.huge or result == -math.huge then
            result = tonumber(fallback) or 0
        end
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end
}
MotorState = {ON = 1, STARTING = 2, OFF = 0}
g_modIsLoaded = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleState.lua")
ADS_Thermal = {getCoolingFanSpeed = function() return 0 end}
dofile("scripts/core/ADS_Factors.lua")

local function makeVehicle()
    local motor = {
        lastMotorAvailableTorque = 1,
        lastMotorAppliedTorque = 0.5,
        lastMotorExternalTorque = 0.4,
        -- Physics and virtual torque deliberately differ from the vanilla getter.
        motorAvailableTorque = 1,
        motorAppliedTorque = 1,
        motorExternalTorque = 0.9,
        externalTorqueVirtualMultiplicator = 3,
        lastAcceleratorPedal = 0,
        motorRotSpeed = 200,
        dampingRateFullThrottle = 0.00025,
        dampingRateZeroThrottleClutchEngaged = 0.0015,
        dampingRateZeroThrottleClutchDisengaged = 0.0015,
        ptoMotorRpmRatio = 3,
        peakMotorPower = 100 / 1.36,
        maxRpm = 2000,
        getLastModulatedMotorRpm = function() return 800 end
    }
    local vehicle = {
        isServer = true,
        motor = motor,
        motorState = MotorState.ON,
        vanillaLoad = 0.5,
        vanillaLoadReads = 0,
        operatingTime = 0,
        onField = false,
        lowered = true,
        turnedOn = false,
        implementOn = false,
        spec_AdvancedDamageSystem = {},
        getMotor = function(self) return self.motor end,
        getMotorState = function(self) return self.motorState end,
        getIsMotorStarted = function(self) return self.motorState ~= MotorState.OFF end,
        getIsADSExcluded = function() return false end,
        getIsOnField = function(self) return self.onField end,
        getIsTurnedOn = function(self) return self.turnedOn end,
        getLastSpeed = function() return 5 end,
        getMotorLoadPercentage = function(self)
            self.vanillaLoadReads = self.vanillaLoadReads + 1
            return self.vanillaLoad
        end,
        setOperatingTime = function(self, value) self.operatingTime = value end,
        raiseDirtyFlags = function(self) self.dirtyCalls = (self.dirtyCalls or 0) + 1 end
    }
    vehicle.spec_attacherJoints = {attachedImplements = {{object = {
        getIsLowered = function() return vehicle.lowered end,
        getIsTurnedOn = function() return vehicle.implementOn end
    }}}}
    ADS_VehicleState.initializeState(vehicle)
    return vehicle
end

local function tick(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    -- Isolate the 50 ms load snapshot from unrelated chassis/implement scans.
    spec.updateVehicleStateTimerOne = 0
    spec.updateVehicleStateTimerTwo = 0
    spec.updateVehicleStateTimerThree = 0
    ADS_VehicleState.updateVehicleStateSnapshot(vehicle, ADS_Config.VEHICLE_STATE.UPDATE_DELAY_ONE)
    return spec.dynamicMotorLoad
end

-- Compare every snapshot exactly, including the first wrap, shorter steps
-- after wrapping, and several samples expiring on the same update.
do
    local v = makeVehicle()
    local state, history = v.spec_AdvancedDamageSystem, {}
    local previousDelay = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_ONE
    local function step(dt, value)
        ADS_Config.VEHICLE_STATE.UPDATE_DELAY_ONE = dt
        v.motor.differentialRotAccelerationSmoothed = value
        tick(v)
        for i = #history, 1, -1 do
            history[i].age = history[i].age + dt
            if history[i].age > 500 then table.remove(history, i) end
        end
        history[#history + 1] = {age = 0, value = math.abs(value)}
        local sum = 0
        for _, entry in ipairs(history) do sum = sum + entry.value end
        assertTrue(state.avgAbsDiffAcc == sum / #history, "acceleration average must match exactly")
    end
    step(50, 1e16)
    for i = 1, 10 do step(50, -1) end
    assertTrue(state.avgAbsDiffAcc > 1, "the 500 ms sample is still included")
    local slots = {}
    for _, slot in ipairs(state._avgAbsDiffAccSamples) do slots[slot] = true end
    step(50, -1)
    assertTrue(state.avgAbsDiffAcc == 1, "expiring a large sample preserves the small ones")
    for i = 1, 110 do step(50, math.sin(i)) end
    for _, slot in ipairs(state._avgAbsDiffAccSamples) do
        assertTrue(slots[slot], "steady sampling reuses the original slots")
    end
    for _, dt in ipairs({12.5, 10, 0.1, 25, 125, 175, 100, 100, 75, 50}) do step(dt, -dt / 3) end
    ADS_Config.VEHICLE_STATE.UPDATE_DELAY_ONE = previousDelay
    ADS_VehicleState.initializeState(v)
    v.motor.differentialRotAccelerationSmoothed = -0.75
    tick(v)
    assertTrue(state.avgAbsDiffAcc == 0.75, "reinitialization starts with an empty window")
end

-- A long frame contributes one observation. The preceding sample's age is
-- actual elapsed time, including frames that did not cross a timer boundary.
do
    local v = makeVehicle()
    local state = v.spec_AdvancedDamageSystem
    v.onField, state.activeDraftEffectiveForceCap = true, 15
    local function sample(dt, acceleration)
        state.updateVehicleStateTimerTwo, state.updateVehicleStateTimerThree = 0, 0
        v.motor.differentialRotAccelerationSmoothed = acceleration
        ADS_VehicleState.updateVehicleStateSnapshot(v, dt)
    end
    sample(100, 0.45)
    for i = 1, 6 do sample(80, 0) end
    assertTrue(state.avgAbsDiffAcc == 0.45 / 7, "480 ms retains a single old sample")
    sample(20, 0)
    assertTrue(state.avgAbsDiffAcc == 0.45 / 8, "500 ms still includes the boundary")
    sample(50, 0)
    assertTrue(state.avgAbsDiffAcc == 0 and state.dynamicMotorLoad == 0.5,
        "expired acceleration no longer increases motor load")
    assertTrue(v.vanillaLoadReads == 9, "no synthetic duplicate observations")
end

-- ==========================================================
--                VANILLA LOAD AND DRAFT ADDITION
-- ==========================================================

local vehicle = makeVehicle()
assertNear(tick(vehicle), 0.5, "dynamic load uses the vanilla getter")
vehicle.vanillaLoad = 0.1
vehicle.motor.externalTorqueVirtualMultiplicator = 1
vehicle.motor.lastMotorAppliedTorque = 0.9
assertNear(tick(vehicle), 0.1, "dynamic load follows vanilla rather than raw physics torque")
assertNear(vehicle.vanillaLoadReads, 2, "each active snapshot reads vanilla load once")
vehicle.vanillaLoad = 1
assertNear(tick(vehicle), 1, "full vanilla load remains full")
vehicle.vanillaLoad = -0.5
assertNear(tick(vehicle), 0, "negative vanilla load does not generate wear load")
for _, load in ipairs({0 / 0, math.huge}) do
    vehicle.vanillaLoad = load
    assertNear(tick(vehicle), 0, "invalid vanilla load is safe")
end
vehicle.vanillaLoad = nil
assertNear(tick(vehicle), 0, "missing vanilla load is safe")
vehicle.vanillaLoad = 1.8
assertNear(tick(vehicle), 1.5, "the existing vanilla load safety cap remains")

vehicle = makeVehicle()
vehicle.onField = true
vehicle.motor.differentialRotAccelerationSmoothed = 0.3
vehicle.spec_AdvancedDamageSystem.activeDraftEffectiveForceCap = 15
assertNear(tick(vehicle), 0.6, "the existing draft fluctuation addition stays on top of vanilla load")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadFieldAddition, 0.1, "field indicator records the actual addition")
assertNear(tick(vehicle), 0.6, "draft addition does not accumulate across snapshots")
vehicle.lowered = false
assertNear(tick(vehicle), 0.5, "raised tools do not add draft fluctuations")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadFieldAddition, 0, "field indicator clears with raised equipment")
vehicle.lowered = true
vehicle.onField = false
assertNear(tick(vehicle), 0.5, "draft addition remains limited to field work")
vehicle.onField = true
vehicle.vanillaLoad = 1
vehicle.spec_AdvancedDamageSystem.activeDraftEffectiveForceCap = 200
assertNear(tick(vehicle), 1.15, "the existing draft load ceiling remains 115%")
g_modIsLoaded.MoreRealistic = true
vehicle.vanillaLoad = 0.5
assertNear(tick(vehicle), 0.5, "MoreRealistic uses vanilla load without the ADS draft addition")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadFieldAddition, 0, "MoreRealistic has no ADS field indicator")
g_modIsLoaded.MoreRealistic = nil

-- ==========================================================
--                     SNAPSHOTS AND SHUTDOWN
-- ==========================================================

vehicle = makeVehicle()
assertNear(tick(vehicle), 0.5, "vanilla load has no extra ADS smoothing")
vehicle.vanillaLoad = 0.1
assertNear(tick(vehicle), 0.1, "the next snapshot follows a vanilla load decrease")
vehicle.motorState = MotorState.OFF
assertNear(tick(vehicle), 0, "stopping the engine clears load despite stale vanilla load")
vehicle.motorState = MotorState.STARTING
assertNear(tick(vehicle), 0.1, "starting engines use vanilla load")
vehicle.motorState = MotorState.OFF
tick(vehicle)
vehicle.motorState = MotorState.ON
vehicle.motor = nil
assertNear(tick(vehicle), 0.1, "the vanilla base does not require a physics torque sample")
vehicle.isServer = false
vehicle.spec_AdvancedDamageSystem.dynamicMotorLoad = 0.73
assertNear(tick(vehicle), 0.73, "clients retain the synchronized load")

-- ==========================================================
--              RELEASED THROTTLE WITH ACTIVE EQUIPMENT
-- ==========================================================

local compensationConfig = ADS_Config.VEHICLE_STATE.RELEASED_THROTTLE_COMPENSATION
local smoothingMs = compensationConfig.SMOOTHING_TIME_MS
compensationConfig.SMOOTHING_TIME_MS = 0
PowerConsumer = {getTotalConsumedPtoTorque = function(root, _, _, ignoreTurnOnPeak)
    assertTrue(ignoreTurnOnPeak == true, "PTO floor reads real requested torque")
    return root.requestedPtoTorque or 1.2, 3
end}
vehicle = makeVehicle()
vehicle.vanillaLoad = 1
assertNear(tick(vehicle), 1, "ordinary released-throttle idle is unchanged without working equipment")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadDampingCompensation, 0, "inactive equipment has no damping indicator")
vehicle.implementOn = true
assertNear(tick(vehicle), 0.75, "active attached equipment removes excess damping but retains normal losses")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadDampingCompensation, 0.25, "damping indicator records the applied reduction")
assertNear(vehicle:getMotorLoadPercentage(), 1, "compensation does not change the vanilla load")
vehicle.motor.externalTorqueVirtualMultiplicator = 1
assertNear(tick(vehicle), 0.75, "correction does not filter the virtual PTO multiplier")
vehicle.motor.lastAcceleratorPedal = 0.025
assertNear(tick(vehicle), 1 - 0.25 * 0.975 * 0.5, "correction fades near the released-throttle boundary")
vehicle.motor.lastAcceleratorPedal = -0.025
assertNear(tick(vehicle), 1 - 0.25 * 0.975 * 0.5, "reverse pedal uses its absolute position")
vehicle.motor.lastAcceleratorPedal = 0.05
assertNear(tick(vehicle), 1, "pressing accelerator disables compensation")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadDampingCompensation, 0, "pressed accelerator clears the damping indicator")
vehicle.motor.lastAcceleratorPedal = nil
assertNear(tick(vehicle), 1, "unknown pedal does not trigger a wear discount")
vehicle.motor.lastAcceleratorPedal = 0
vehicle.implementOn = false
vehicle.turnedOn = true
assertNear(tick(vehicle), 0.75, "self-propelled turned-on equipment also receives compensation")
vehicle.turnedOn = false
local nestedEquipment = {getDoConsumePtoPower = function() return true end}
vehicle.spec_attacherJoints.attachedImplements = {{object = {
    getAttachedImplements = function() return {{object = nestedEquipment}} end
}}}
assertNear(tick(vehicle), 0.75, "nested consuming PTO equipment is detected")
vehicle.spec_attacherJoints.attachedImplements = {}
assertNear(tick(vehicle), 1, "detaching active equipment clears compensation immediately")
vehicle.turnedOn = true
vehicle.motor.lastMotorExternalTorque = 0.9
assertNear(tick(vehicle), 0.9, "compensation never discounts measured external demand")
vehicle.motor.lastMotorExternalTorque = 0.4
vehicle.requestedPtoTorque = 2.85
assertNear(tick(vehicle), 0.95, "requested PTO torque is protected even before physics reaches it")
vehicle.requestedPtoTorque = 3.6
assertNear(tick(vehicle), 1, "oversized PTO demand does not receive a false discount")
vehicle.requestedPtoTorque = nil
vehicle.motor.dampingRateZeroThrottleClutchDisengaged = nil
assertNear(tick(vehicle), 1, "missing live damping data disables the correction")
vehicle.motor.dampingRateZeroThrottleClutchDisengaged = 0.0015
vehicle.motor.dampingRateZeroThrottleClutchEngaged = 0.0001
vehicle.motor.manualClutchValue = 0
assertNear(tick(vehicle), 1, "there is no correction when zero-throttle resistance is below normal losses")
vehicle.motor.manualClutchValue = 1
assertNear(tick(vehicle), 0.75, "clutch position selects the corresponding resistance")
vehicle.motor.dampingRateZeroThrottleClutchEngaged = 0.0015
vehicle.motor.lastMotorAvailableTorque = 0
assertNear(tick(vehicle), 1, "zero available torque does not produce invalid compensation")
vehicle.motor.lastMotorAvailableTorque = 1
compensationConfig.ENABLED = false
assertNear(tick(vehicle), 1, "config toggle disables compensation")
compensationConfig.ENABLED = true
g_modIsLoaded.MoreRealistic = true
assertNear(tick(vehicle), 1, "MR does not reuse stale vanilla damping parameters")
g_modIsLoaded.MoreRealistic = nil

compensationConfig.SMOOTHING_TIME_MS = smoothingMs
vehicle = makeVehicle()
vehicle.vanillaLoad = 1
vehicle.turnedOn = true
local firstCompensatedLoad = tick(vehicle)
assertTrue(firstCompensatedLoad > 0.75 and firstCompensatedLoad < 1, "compensation starts smoothly")
assertTrue(tick(vehicle) < firstCompensatedLoad, "compensation converges smoothly")
for _ = 1, 120 do tick(vehicle) end
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoad, 0.75, "compensation converges to its physical estimate")
vehicle.requestedPtoTorque = 2.85
assertNear(tick(vehicle), 0.95, "PTO protection bounds the smoothed correction immediately")
vehicle.requestedPtoTorque = nil
vehicle.motorState = MotorState.OFF
assertNear(tick(vehicle), 0, "engine shutdown clears compensated load")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadDampingCompensation, 0, "shutdown clears compensation state")
compensationConfig.SMOOTHING_TIME_MS = 0
vehicle = makeVehicle()
vehicle.vanillaLoad = 1
vehicle.turnedOn = true
vehicle.onField = true
vehicle.motor.differentialRotAccelerationSmoothed = 0.3
vehicle.spec_AdvancedDamageSystem.activeDraftEffectiveForceCap = 15
assertNear(tick(vehicle), 0.85, "field fluctuations are added after the damping correction")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadFieldAddition, 0.1, "field and damping indicators can be active together")
assertNear(vehicle.spec_AdvancedDamageSystem.dynamicMotorLoadDampingCompensation, 0.25, "both corrections retain their separate amounts")
compensationConfig.SMOOTHING_TIME_MS = smoothingMs

-- ==========================================================
--                    LOAD-DEPENDENT FACTORS
-- ==========================================================

vehicle = makeVehicle()
local spec = vehicle.spec_AdvancedDamageSystem
spec.engineTemperature = 120
spec.transmissionTemperature = 120
spec.wheelSlipIntensity = 0.5
spec.avgTireGroundFrictionCoeff = 1
spec.chassisBrakeState = {trailerMass = 20000, hpTrailerMassRatio = 5}
spec.fuelState = {level = 0, temperature = -15}
local factorIds = {"engineOverheat", "heavyTrailer", "wheelSlip", "transmissionOverheat",
    "lowFuelStarvation", "coldFuel"}
vehicle.vanillaLoad = 0.9
tick(vehicle)
local highLoadFrame = ADS_Factors.update(vehicle, 50)
vehicle.vanillaLoad = 0.2
tick(vehicle)
local lowLoadFrame = ADS_Factors.update(vehicle, 50)
for _, factorId in ipairs(factorIds) do
    assertTrue(highLoadFrame.values[factorId] > lowLoadFrame.values[factorId],
        factorId .. " follows vanilla-based dynamic load")
    assertTrue(string.find(lowLoadFrame.diagnostics[factorId], "L0.20", 1, true) ~= nil,
        factorId .. " diagnostics show the load used by its calculation")
end
assertNear(lowLoadFrame.values.heavyTrailer, 0, "false trailer overload disappears below the load threshold")
assertNear(lowLoadFrame.values.wheelSlip, 0, "false slip stress disappears below the load threshold")
assertNear(vehicle.vanillaLoadReads, 2, "factors reuse dynamic load without extra vanilla reads")

local fullCold = lowLoadFrame.values.coldFuel
for _, point in ipairs({{-20, 1}, {-7.5, 0.25}, {0, 0}, {10, 0}}) do
    spec.fuelState.temperature = point[1]
    assertNear(ADS_Factors.update(vehicle, 50).values.coldFuel, fullCold * point[2],
        "cold fuel intensity at " .. point[1] .. " C")
end

-- ==========================================================
--                     NETWORK ROUND TRIPS
-- ==========================================================

local function writeValue(stream, value)
    stream[#stream + 1] = value
    return value
end
local function readValue(stream)
    stream.cursor = (stream.cursor or 0) + 1
    return stream[stream.cursor]
end
streamWriteFloat32 = writeValue
streamReadFloat32 = readValue
streamWriteBool = writeValue
streamReadBool = readValue
bitAND = function(first, second) return first == second and first or 0 end

spec.adsDirtyFlag_vehicleState = 1
vehicle.vanillaLoad = 1
ADS_VehicleState.initializeSyncState(vehicle)
spec.dynamicMotorLoad = 0.6
assertTrue(ADS_VehicleState.markDirty(vehicle), "a corrected load change raises the existing dirty flag")
assertNear(vehicle.dirtyCalls, 1, "load changes raise one dirty notification")
assertTrue(not ADS_VehicleState.markDirty(vehicle), "unchanged corrected load does not raise dirty again")

for _, updateStream in ipairs({false, true}) do
    local stream = {}
    local client = makeVehicle()
    client.isServer = false
    if updateStream then
        ADS_VehicleState.writeUpdateStream(vehicle, stream, 1)
        ADS_VehicleState.readUpdateStream(client, stream)
    else
        ADS_VehicleState.writeStream(vehicle, stream)
        ADS_VehicleState.readStream(client, stream)
    end
    assertNear(#stream, updateStream and 6 or 5, "the existing stream field count stays unchanged")
    assertNear(stream.cursor, #stream, "read/write field order is symmetrical")
    assertNear(stream[updateStream and 5 or 4], 1, "vanilla load keeps its existing wire field")
    assertNear(client.spec_AdvancedDamageSystem.dynamicMotorLoad, 0.6, "corrected dynamic load reaches clients")
    assertNear(tick(client), 0.6, "client physics does not overwrite the received load")
end
print(string.format("ADS_DynamicMotorLoadTest: %d assertions passed", assertionCount))
