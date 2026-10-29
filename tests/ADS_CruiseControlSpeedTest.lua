-- Cruise ceilings follow production speed-lifting effects, independently of
-- their speed fade. Presets remain user-owned and removal is server-authoritative.
local assertions = 0
local function near(actual, expected, message)
    assertions = assertions + 1
    assert(math.abs(actual - expected) < 0.000001,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
Utils = {overwrittenFunction = function(original, replacement)
    return function(self, ...) return replacement(self, original, ...) end
end}
ADS_Utils = {deepCopy = function(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, entry in pairs(value) do copy[key] = ADS_Utils.deepCopy(entry) end
    return copy
end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
local M = ADS_VehiclePerformance

local broadcasts = {}
SetCruiseControlSpeedEvent = {new = function(vehicle, speed, speedReverse)
    return {vehicle = vehicle, speed = speed, speedReverse = speedReverse}
end}
g_server = {broadcastEvent = function(_, event, _, _, relevantVehicle)
    assert(event.vehicle == relevantVehicle, "cruise event targets the changed vehicle")
    broadcasts[#broadcasts + 1] = event
end}

local function newVehicle(factorySpeed, cruiseCeiling)
    local cruise = {maxSpeed = cruiseCeiling or factorySpeed, minSpeed = 1,
        maxSpeedReverse = 10, speed = cruiseCeiling or factorySpeed, speedReverse = 7,
        transmissionDirection = 1}
    local motor = {maxForwardSpeedOrigin = factorySpeed / 3.6,
        maxBackwardSpeedOrigin = 10 / 3.6, transmissionDirection = 1}
    local vehicle = {isServer = true, currentSpeed = 0,
        spec_drivable = {cruiseControl = cruise},
        spec_AdvancedDamageSystem = {activeBreakdowns = {}, debugEffects = {},
            effectRuntime = {}, activeFunctions = {}}}
    vehicle.getMotor = function() return motor end
    vehicle.getLastSpeed = function(self) return self.currentSpeed end
    vehicle.setCruiseControlMaxSpeed = function(self, speed, speedReverse)
        -- Native Drivable setters clamp against their cached ceiling, which
        -- reproduced the bug despite the higher electronic motor maximum.
        if speed ~= nil then cruise.speed = math.clamp(speed, cruise.minSpeed, cruise.maxSpeed) end
        if speedReverse ~= nil then
            cruise.speedReverse = math.clamp(speedReverse, cruise.minSpeed, cruise.maxSpeedReverse)
        end
        self.setterCalls = (self.setterCalls or 0) + 1
    end
    return vehicle, motor, cruise
end
local function apply(vehicle)
    M.invalidateResolvedEffects(vehicle)
    M.applyElectronicMaxSpeedLimit(vehicle)
end
local function installTransport(vehicle)
    vehicle.spec_AdvancedDamageSystem.activeBreakdowns.TRANSPORT_TRANSMISSION_TUNING = {breakdownProgress = 1}
    apply(vehicle)
end

local vehicle, motor, cruise = newVehicle(50)
installTransport(vehicle)
near(cruise.maxSpeed, 54, "transport tuning exposes full cruise ceiling at rest")
near(motor.maxForwardSpeed * 3.6, 50, "motor retains speed-dependent lift at rest")
near(cruise.speed, 50, "installing tuning preserves the selected preset")
vehicle:setCruiseControlMaxSpeed(54)
near(cruise.speed, 54, "native setter can now select the tuned top speed")
vehicle.currentSpeed = 25
apply(vehicle)
near(motor.maxForwardSpeed * 3.6, 52, "motor lift follows partial fade")
near(cruise.maxSpeed, 54, "selectable ceiling does not fade at partial speed")
near(cruise.speed, 54, "partial fade preserves the higher preset")
vehicle.currentSpeed = 40
apply(vehicle)
near(motor.maxForwardSpeed * 3.6, 54, "motor reaches the same tuned ceiling at full fade")
for _ = 1, 10 do M.applyElectronicMaxSpeedLimit(vehicle) end
near(cruise.maxSpeed, 54, "periodic updates do not accumulate the lift")
vehicle.currentSpeed = 0
apply(vehicle)
near(cruise.speed, 54, "stopping does not discard the higher preset")

vehicle.currentSpeed = 40
vehicle.spec_AdvancedDamageSystem.debugEffects.MAX_SPEED_MODIFIER = {value = 0.2}
apply(vehicle)
near(motor.maxForwardSpeed * 3.6, 43.2, "failures retain their electronic speed restriction")
near(cruise.maxSpeed, 54, "failures retain independent cruise preset semantics")
vehicle.spec_AdvancedDamageSystem.activeBreakdowns = {}
apply(vehicle)
near(cruise.maxSpeed, 50, "removal restores the original cruise ceiling")
near(cruise.speed, 50, "server clamps a preset above the restored ceiling")
near(cruise.speedReverse, 7, "removal preserves the reverse preset")
near(motor.maxForwardSpeed * 3.6, 40, "removal preserves remaining failures")
near(#broadcasts, 1, "server synchronizes the clamped preset once")
near(broadcasts[1].speed, 50, "native event contains the corrected preset")
near(cruise.speedSent, 50, "native sent cache matches the event")
apply(vehicle)
near(#broadcasts, 1, "repeated restoration sends no duplicate event")

local customVehicle, _, customCruise = newVehicle(50, 35)
customCruise.speed = 20
installTransport(customVehicle)
near(customCruise.maxSpeed, 39, "XML/custom cruise ceiling receives only the bonus")
near(customCruise.speed, 20, "lower manual preset is preserved")
customVehicle.spec_AdvancedDamageSystem.activeBreakdowns = {}
apply(customVehicle)
near(customCruise.maxSpeed, 35, "custom ceiling is restored exactly")
near(customCruise.speed, 20, "removal leaves lower presets intact")

local fastVehicle, _, fastCruise = newVehicle(100)
installTransport(fastVehicle)
near(fastCruise.maxSpeed, 105, "cruise bonus uses the same five-km/h cap as the motor")
local fractionalVehicle, fractionalMotor, fractionalCruise = newVehicle(40)
installTransport(fractionalVehicle)
near(fractionalCruise.maxSpeed, 44, "integer cruise ceiling covers the entire fractional bonus")
fractionalVehicle.currentSpeed = 40
apply(fractionalVehicle)
near(fractionalMotor.maxForwardSpeed * 3.6, 43.2, "rounded cruise ceiling does not inflate actual top speed")
local fieldVehicle, fieldMotor, fieldCruise = newVehicle(50)
fieldVehicle.spec_AdvancedDamageSystem.activeBreakdowns.FIELD_TRANSMISSION_TUNING = {breakdownProgress = 1}
apply(fieldVehicle)
near(fieldCruise.maxSpeed, 50, "ratio-only tuning does not add cruise speed")
near(fieldMotor.maxForwardSpeed * 3.6, 48, "field tuning keeps its electronic speed tradeoff")

local debugVehicle, _, debugCruise = newVehicle(50)
debugVehicle.spec_AdvancedDamageSystem.debugEffects.TRANSMISSION_RATIO_MODIFIER = {
    value = -0.1, speed = 20, span = 10, above = 1, maxSpeed = 0.1, maxSpeedLimit = 3}
apply(debugVehicle)
near(debugCruise.maxSpeed, 53, "arbitrary effect parameters lift cruise without a tuning-name check")

local clientVehicle, _, clientCruise = newVehicle(50)
clientVehicle.isServer = false
installTransport(clientVehicle)
near(clientCruise.maxSpeed, 54, "client derives the same ceiling from synchronized effects")
clientCruise.speed = 54
clientVehicle.spec_AdvancedDamageSystem.activeBreakdowns = {}
apply(clientVehicle)
near(clientCruise.maxSpeed, 50, "client restores the ceiling after effect removal")
near(clientCruise.speed, 54, "client awaits the authoritative preset event")
near(#broadcasts, 1, "client sends no preset event while deriving ceilings")
clientVehicle:setCruiseControlMaxSpeed(broadcasts[1].speed, broadcasts[1].speedReverse)
near(clientCruise.speed, 50, "native server event restores the client preset")

-- VehicleMotor changes direction before Drivable swaps the cruise fields.
-- Exercise that native order as well as the following periodic update.
installTransport(vehicle)
vehicle.spec_AdvancedDamageSystem.debugEffects = {}
vehicle:setCruiseControlMaxSpeed(54)
motor.transmissionDirection = -1
apply(vehicle)
cruise.maxSpeed, cruise.maxSpeedReverse = cruise.maxSpeedReverse, cruise.maxSpeed
vehicle:setCruiseControlMaxSpeed(cruise.speedReverse, cruise.speed)
cruise.transmissionDirection = -1
apply(vehicle)
near(cruise.maxSpeed, 10, "reversed orientation keeps its native ceiling")
near(cruise.maxSpeedReverse, 50, "disabled reverse-orientation lift does not leak into the other ceiling")
near(cruise.speed, 7, "reversing preserves the native reverse preset")
motor.transmissionDirection = 1
apply(vehicle)
cruise.maxSpeed, cruise.maxSpeedReverse = cruise.maxSpeedReverse, cruise.maxSpeed
vehicle:setCruiseControlMaxSpeed(cruise.speedReverse, cruise.speed)
cruise.transmissionDirection = 1
apply(vehicle)
near(cruise.maxSpeed, 54, "returning forward restores the lift once")
near(cruise.maxSpeedReverse, 10, "returning forward preserves reverse ceiling")

local noCruiseVehicle = newVehicle(50)
noCruiseVehicle.spec_drivable = nil
installTransport(noCruiseVehicle)
near(noCruiseVehicle:getMotor().maxForwardSpeed * 3.6, 50, "vehicles without cruise keep motor fade")

-- Run the production post-load coordinator and performance save/load, with
-- unrelated subsystem owners stubbed. Native Drivable loads its presets first.
dofile("scripts/ADS_Utils.lua")
local function noop() end
for _, name in ipairs({"ADS_VehicleProfile", "ADS_UsedVehicles", "ADS_Factors", "ADS_Components",
    "ADS_VehicleState", "ADS_Thermal", "ADS_Electrical", "ADS_Consumables", "ADS_Maintenance", "ADS_AIWorker"}) do
    _G[name] = setmetatable({}, {__index = function() return noop end})
end
AdvancedDamageSystem = {
    initializeVehicleCapabilities = noop, refreshVehicleExclusionCapabilities = noop,
    getIsVehicleExcludedByDefault = function() return false end,
    sanitizeNumber = function(value, fallback) return tonumber(value) or fallback end
}
local file = assert(io.open("scripts/core/ADS_Specialization.lua", "r"))
local source = file:read("*a")
file:close()
local first = assert(source:find("function AdvancedDamageSystem:onPostLoad(", 1, true))
local last = assert(source:find("function AdvancedDamageSystem:onDelete(", first, true))
assert(loadstring("local function log_dbg() end\nlocal function loadSoundSamples() end\n"
    .. source:sub(first, last - 1), "ADS cruise post-load"))()

local vehicleKey = "vehicles.vehicle(0)"
local drivableKey = vehicleKey .. ".drivable"
local adsKey = vehicleKey .. ".AdvancedDamageSystem"
local function xml(values)
    return {getValue = function(_, key, fallback)
        if values[key] == nil then return fallback end
        return values[key]
    end, setValue = function(_, key, value) values[key] = value end}
end
local function save(vehicle)
    local values = {}
    local document = xml(values)
    local cruise = vehicle.spec_drivable.cruiseControl
    document:setValue(drivableKey .. "#cruiseControl", cruise.speed)
    document:setValue(drivableKey .. "#cruiseControlReverse", cruise.speedReverse)
    M.saveState(vehicle, document, adsKey)
    return values
end
local function load(values)
    local loaded, _, loadedCruise = newVehicle(40)
    local savegame = {xmlFile = xml(values), key = vehicleKey}
    loaded.getFullName = function() return "Cruise save/load test" end
    loaded.isUnderRoof = function() return true end
    loaded.getIsADSExcluded = function(self) return self.spec_AdvancedDamageSystem.isExcludedByPlayer == true end
    loaded.getActiveBreakdowns = M.getActiveBreakdowns
    loaded.reconcileEffectLifecycle = M.reconcileEffectLifecycle
    loaded.recalculateAndApplyIndicators = M.recalculateAndApplyIndicators
    loaded.updateConditionLevel = noop
    loaded:setCruiseControlMaxSpeed(values[drivableKey .. "#cruiseControl"],
        values[drivableKey .. "#cruiseControlReverse"])
    local provisionalSpeed = loadedCruise.speed
    AdvancedDamageSystem.onPostLoad(loaded, savegame)
    return loaded, loadedCruise, provisionalSpeed
end

local savedVehicle = newVehicle(40)
installTransport(savedVehicle)
savedVehicle:setCruiseControlMaxSpeed(44)
local savedValues = save(savedVehicle)
near(savedValues[drivableKey .. "#cruiseControl"], 44, "native saved preset is the chosen tuned speed")
local restoredVehicle, restoredCruise, provisionalSpeed = load(savedValues)
near(provisionalSpeed, 40, "native early load reproduces factory-cap clamping")
near(restoredCruise.maxSpeed, 44, "post-load applies the saved tuning ceiling")
near(restoredCruise.speed, 44, "post-load restores the saved higher preset")
near(restoredCruise.speedReverse, 7, "post-load preserves the saved reverse preset")
near(restoredCruise.speedSent, 44, "restored preset is the initial authoritative value")
local _, secondCruise = load(save(restoredVehicle))
near(secondCruise.speed, 44, "the higher preset survives consecutive save/load cycles")
near(secondCruise.maxSpeed, 44, "save/load cycles never accumulate the bonus")

savedVehicle:setCruiseControlMaxSpeed(35)
local _, lowerCruise = load(save(savedVehicle))
near(lowerCruise.speed, 35, "a manually lowered saved preset remains 35")
local noTuning = newVehicle(40)
local noTuningValues = save(noTuning)
noTuningValues[drivableKey .. "#cruiseControl"] = 44
local _, noTuningCruise = load(noTuningValues)
near(noTuningCruise.speed, 40, "a preset above the cap stays clamped without tuning")
savedValues[drivableKey .. "#cruiseControl"] = 99
local _, excessiveCruise = load(savedValues)
near(excessiveCruise.speed, 44, "restoration retains native validation against the tuned ceiling")
savedValues[drivableKey .. "#cruiseControl"] = nil
savedValues[drivableKey .. "#cruiseControlReverse"] = nil
local _, legacyCruise = load(savedValues)
near(legacyCruise.speed, 40, "missing native presets preserve the original default")
near(legacyCruise.speedReverse, 7, "missing reverse preset preserves the original default")
savedValues[drivableKey .. "#cruiseControl"] = 44
savedValues[adsKey .. "#isExcludedByPlayer"] = true
local _, excludedCruise = load(savedValues)
near(excludedCruise.speed, 40, "excluded vehicles do not restore unavailable tuned speeds")

print("ADS cruise-control speed tests passed: " .. assertions .. " assertions")
