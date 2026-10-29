-- Saved and streamed effects must tolerate scripted motors without physics
-- or Lights, while native light controls, failure latches and restoration work.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
local M = ADS_VehiclePerformance
-- Keep the production effect lifecycle and motor refresh; speed-limit physics are absent.
M.applyElectronicMaxSpeedLimit = function() end
AdvancedDamageSystem = {flushInactiveSimulation = function(vehicle)
    vehicle.flushes = vehicle.flushes + 1
end}
ADS_EffectSyncEvent = {send = function() end}
ADS_Utils.getChancePerFrameFromMeanTime = function() return 1 end

local function nativeSetLights(vehicle, mask, force, noEventSend)
    equal(force, true, "native force flag preserved")
    equal(noEventSend, true, "native no-event flag preserved")
    vehicle.mask = mask
    vehicle.lightCalls = vehicle.lightCalls + 1
end
local function newVehicle(missing, isServer)
    local vehicle = {isServer = isServer, isClient = not isServer,
        spec_AdvancedDamageSystem = {}, spec_lights = {maxLightStateMask = 7},
        spec_motorized = {motor = {}}, motorRefreshCalls = 0,
        mask = 5, lightCalls = 0, flushes = 0}
    vehicle.updateMotorProperties = function(self)
        self.motorRefreshCalls = self.motorRefreshCalls + 1
        assert(self.spec_motorized.motorizedNode ~= nil, "scripted map motor cannot enter native physics")
    end
    vehicle.getIsADSExcluded = function() return false end
    vehicle.getActiveBreakdowns = M.getActiveBreakdowns
    vehicle.recalculateAndApplyIndicators = function() end
    vehicle.getRootVehicle = function(self) return self.root or self end
    vehicle.getIsMotorStarted = function() return true end
    vehicle.getLightsTypesMask = function(self) return self.mask end
    vehicle.setLightsTypesMask = function(self, ...)
        return M.setLightsTypesMask(self, nativeSetLights, ...)
    end
    if missing == "state" then vehicle.spec_lights = nil end
    if missing == "getter" then vehicle.getLightsTypesMask = nil end
    if missing == "setter" then vehicle.setLightsTypesMask = nil end
    if missing == "all" then
        vehicle.spec_lights, vehicle.getLightsTypesMask, vehicle.setLightsTypesMask = nil, nil, nil
    end
    M.initializeState(vehicle)
    return vehicle
end
local function setEffect(vehicle, id, value)
    vehicle.spec_AdvancedDamageSystem.debugEffects = id ~= nil and {[id] = {value = value}} or {}
    M.invalidateResolvedEffects(vehicle)
    M.reconcileEffectLifecycle(vehicle)
end
local function tick(vehicle)
    for _, active in pairs(vehicle.spec_AdvancedDamageSystem.activeFunctions) do active(vehicle, 100) end
end

local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, default)
    local value = self.values[key]
    if value == nil then return default end
    return value
end
local stream
function streamWriteString(_, value) stream = value end
function streamReadString() return stream end

for _, id in ipairs({"LIGHTS_FAILURE", "LIGHTS_BROWNOUT_EFFECT", "LIGHTS_FLICKER_CHANCE", "ENGINE_TORQUE_MODIFIER"}) do
    local sourceVehicle = newVehicle(nil, true)
    sourceVehicle.spec_AdvancedDamageSystem.debugEffects[id] = {value = 1}
    M.saveState(sourceVehicle, xml, "vehicle.ADS")
    M.writeStream(sourceVehicle, 1)
    for _, missing in ipairs({"all", "state", "getter", "setter"}) do
        for _, isServer in ipairs({true, false}) do
            local vehicle = newVehicle(missing, isServer)
            if isServer then M.loadState(vehicle, xml, "vehicle.ADS") else M.readStream(vehicle, 1) end
            M.reconcileEffectLifecycle(vehicle)
            tick(vehicle)
            equal(vehicle.lightCalls, 0, id .. " skips unsupported lights after load/join: " .. missing)
            equal(vehicle.motorRefreshCalls, 0, id .. " skips unsupported motor physics after load/join")
            equal(vehicle.spec_AdvancedDamageSystem.lightsBrownoutShed, nil, "unsupported lights are not latched")
            setEffect(vehicle)
            equal(next(vehicle.spec_AdvancedDamageSystem.activeFunctions), nil, "removal clears callbacks")
        end
    end
end

local excludedMapObject = newVehicle("all", true)
excludedMapObject.getIsADSExcluded = function() return true end
M.reconcileEffectLifecycle(excludedMapObject)
equal(excludedMapObject.motorRefreshCalls, 0, "excluded map objects also skip unsupported motor physics")

for _, isServer in ipairs({true, false}) do
    local vehicle = newVehicle(nil, isServer)
    vehicle:setLightsTypesMask(3, true, true)
    equal(vehicle.mask, 3, "healthy native controls work")
    equal(vehicle.flushes, 1, "native switch settles inactive simulation")
    setEffect(vehicle, "LIGHTS_FAILURE", 1)
    equal(vehicle.mask, 0, "failure turns supported lights off")
    vehicle:setLightsTypesMask(7, true, true)
    equal(vehicle.mask, 0, "failure prevents reactivation")
    setEffect(vehicle)
    vehicle:setLightsTypesMask(5, true, true)
    equal(vehicle.mask, 5, "native controls recover after failure removal")

    setEffect(vehicle, "LIGHTS_BROWNOUT_EFFECT", 1)
    tick(vehicle)
    equal(vehicle.mask, 0, "brownout turns supported lights off")
    equal(vehicle.spec_AdvancedDamageSystem.lightsBrownoutMaskBackup, 5, "brownout remembers original mask")
    vehicle:setLightsTypesMask(3, true, true)
    equal(vehicle.mask, 0, "brownout latch prevents reactivation")
    setEffect(vehicle)
    equal(vehicle.mask, 3, "brownout removal restores the latest requested mask")
    equal(vehicle.spec_AdvancedDamageSystem.lightsMaskBypass, false, "restore clears its bypass")

    setEffect(vehicle, "LIGHTS_FLICKER_CHANCE", 1)
    local runtime = M.getEffectRuntime(vehicle, "LIGHTS_FLICKER_CHANCE")
    runtime.status, runtime.timer, runtime.duration, runtime.maskBackup = "FLICKING", 0, 200, 3
    tick(vehicle)
    equal(vehicle.mask >= 0 and vehicle.mask <= 7, true, "flicker uses a valid native mask")
    runtime.timer = 201
    tick(vehicle)
    equal(vehicle.mask, 3, "flicker restores its saved mask")
    if isServer then
        runtime.status = "IDLE"
        tick(vehicle)
        equal(runtime.status, "FLICKING", "server can start another flicker")
        equal(runtime.maskBackup, 3, "flicker reads the native light mask")
    end
    vehicle.getLightsTypesMask = nil
    tick(vehicle)
    setEffect(vehicle)
end

-- A capability disappearing after activation must also be safe on removal.
for _, missing in ipairs({"spec_lights", "getLightsTypesMask", "setLightsTypesMask"}) do
    local vehicle = newVehicle(nil, true)
    setEffect(vehicle, "LIGHTS_BROWNOUT_EFFECT", 1)
    tick(vehicle)
    local calls = vehicle.lightCalls
    vehicle[missing] = nil
    tick(vehicle)
    setEffect(vehicle)
    equal(vehicle.lightCalls, calls, "brownout removal skips a missing capability: " .. missing)
    equal(vehicle.spec_AdvancedDamageSystem.lightsBrownoutShed, false, "unsupported removal clears latch")
    equal(vehicle.spec_AdvancedDamageSystem.lightsBrownoutMaskBackup, nil, "unsupported removal clears backup")
end

local vehicle = newVehicle("all", true)
local fallbackCalls = 0
local function fallback(self, mask, force, noEventSend)
    fallbackCalls = fallbackCalls + 1
    equal(self, vehicle, "unsupported native fallback retains receiver")
    equal(mask, 7, "unsupported native fallback retains mask")
    equal(force, true, "unsupported native fallback retains force")
    equal(noEventSend, true, "unsupported native fallback retains event flag")
    return "native"
end
equal(M.setLightsTypesMask(vehicle, fallback, 7, true, true), "native", "native fallback retains return value")
equal(fallbackCalls, 1, "unsupported override calls the native fallback once")
M.setLightsTypesMask(vehicle, nil, 7, true, true)
equal(vehicle.flushes, 0, "unsupported override skips ADS light handling")

print("ADS light effect tests passed: " .. assertions .. " assertions")
