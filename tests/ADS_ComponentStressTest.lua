-- Stress failures use the remaining component resource as their exact ceiling.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ComponentStressTest.lua")

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
-- Enable recovery to verify it cannot conceal a ceiling already reached.
ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE = 0.1

ADS_Factors = {
    get = function(vehicle) return vehicle.factorIntensity or 0 end,
    getEventCount = function() return 0 end
}
ADS_VehiclePerformance = {
    ConditionRegistry = {},
    CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end,
    endEffectUpdateBatch = function(vehicle, effectsChanged, lifecycleChanged)
        vehicle.effectsChanged = effectsChanged
        vehicle.lifecycleChanged = lifecycleChanged
    end,
    resolveEffectForComponent = function() return 1 end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end,
    raiseDirty = function() end,
    markDirty = function() end
}
dofile("scripts/core/ADS_Components.lua")

local M = ADS_Components
-- Isolate engagement and external effects; use the production wear, stress,
-- failure, component dirty flag and serialization paths.
M.isComponentActive = function(vehicle) return vehicle.active == true end
M.isComponentIdle = function() return false end

local function makeVehicle(componentId, resource, stress)
    local vehicle = {
        isServer = true,
        additionCount = 0,
        dirtyCount = 0,
        spec_AdvancedDamageSystem = {
            reliability = 1,
            isUnderRoof = true,
            componentSimulationTime = 1,
            adsDirtyFlag_components = 4,
            activeBreakdowns = {},
            components = {[componentId] = {resource = resource, stress = stress}}
        },
        getIsADSExcluded = function() return false end,
        hasBreakdown = function(self, id)
            return self.spec_AdvancedDamageSystem.activeBreakdowns[id] ~= nil
        end,
        addBreakdown = function(self, id, state)
            assertEqual(self:hasBreakdown(id), false, "failure must not be added twice")
            self.additionCount = self.additionCount + 1
            self.spec_AdvancedDamageSystem.activeBreakdowns[id] = state
            return true
        end,
        raiseDirtyFlags = function(self, flag)
            assertEqual(flag, 4, "component update uses its existing dirty flag")
            self.dirtyCount = self.dirtyCount + 1
        end
    }
    M.initializeSyncState(vehicle)
    return vehicle
end

for _, componentId in ipairs({"injectorSet", "turbocharger"}) do
    local definition = M.getComponentDefinition(componentId)
    local failureId = definition.failureModes[1]
    ADS_VehiclePerformance.ConditionRegistry[failureId] = {kind = "component"}

    for _, case in ipairs({
        {resource = 0.7, stress = 0.6999, triggered = false},
        {resource = 0.7, stress = 0.7, triggered = true},
        {resource = 0.7, stress = 0.8, triggered = true},
        {resource = 0.05, stress = 0.0499, triggered = false},
        {resource = 0.05, stress = 0.05, triggered = true},
        {resource = 1, stress = 0.9999, triggered = false},
        {resource = 1, stress = 1, triggered = true}
    }) do
        local vehicle = makeVehicle(componentId, case.resource, case.stress)
        assertEqual(M.update(vehicle, 1000), true, "server updates components")
        local spec = vehicle.spec_AdvancedDamageSystem
        local debugData = spec.componentDebug[componentId]
        local state = spec.components[componentId]
        assertEqual(debugData.failureTriggered, case.triggered, componentId .. " resource ceiling")
        assertEqual(debugData.effectiveResource, case.resource, "debug ceiling matches the resource")
        assertEqual(vehicle.effectsChanged, case.triggered, "new failure refreshes effects")
        assertEqual(vehicle.lifecycleChanged, case.triggered, "new failure refreshes lifecycle")
        if case.triggered then
            assertEqual(state.stress, case.resource, "stress stays at the failure ceiling")
            assertEqual(spec.activeBreakdowns[failureId].breakdownProgress, 0, "initial progress stays unchanged")
            if case.stress ~= case.resource then
                assertEqual(vehicle.dirtyCount > 0, true, "changed stress synchronizes component state")
            end
            -- Existing saves may still hold the old 100% stress lock.
            state.stress = 1
            vehicle.active = true
            M.update(vehicle, 1000)
            assertEqual(state.stress, state.resource, "active failure follows the worn resource ceiling")
            assertEqual(vehicle.additionCount, 1, "active failure prevents repeated additions")
            assertEqual(spec.componentDebug[componentId].failureTriggered, false, "next update does not retrigger")
        else
            assertEqual(state.stress < case.stress, true, "stress below the ceiling still recovers")
        end
    end

    local loadedVehicle = makeVehicle(componentId, 0.7, 0.8)
    local stream = {}
    streamWriteUInt8 = function(_, value) stream.version = value end
    streamWriteString = function(_, value) stream.payload = value end
    streamReadUInt8 = function() return stream.version end
    streamReadString = function() return stream.payload end
    M.writeStream(loadedVehicle, 1)
    local restoredVehicle = makeVehicle(componentId, 1, 0)
    M.readStream(restoredVehicle, 1)
    assertEqual(restoredVehicle.spec_AdvancedDamageSystem.components[componentId].resource, 0.7,
        "serialized resource survives round trip")
    assertEqual(restoredVehicle.spec_AdvancedDamageSystem.components[componentId].stress, 0.8,
        "serialized stress survives round trip")
    M.update(restoredVehicle, 1000)
    assertEqual(restoredVehicle.additionCount, 1, "restored stress above resource triggers a failure")

    local wornVehicle = makeVehicle(componentId, 0.7, 0.7 - 0.0000001)
    wornVehicle.active = true
    wornVehicle.spec_AdvancedDamageSystem.components[componentId].lastStressTime = 1
    M.update(wornVehicle, 1000)
    assertEqual(wornVehicle.additionCount, 1, "wear lowering resource past stress triggers a failure")

    local loadedComponent = makeVehicle(componentId, 0.7, 0.7 - 0.00001)
    loadedComponent.active = true
    loadedComponent.factorIntensity = 1
    M.update(loadedComponent, 1000)
    assertEqual(loadedComponent.additionCount, 1, "load stress reaching resource triggers a failure")
    local state = loadedComponent.spec_AdvancedDamageSystem.components[componentId]
    assertEqual(state.stress, state.resource, "load stress is capped at the current resource")

    local exhaustedVehicle = makeVehicle(componentId, 0, 0)
    M.update(exhaustedVehicle, 1000)
    assertEqual(exhaustedVehicle.spec_AdvancedDamageSystem.activeBreakdowns[failureId].breakdownProgress, 1,
        "exhausted resource still forces maximum failure progress")

    local client = makeVehicle(componentId, 0.7, 0.8)
    client.isServer = false
    assertEqual(M.update(client, 1000), false, "client cannot update component state")
    assertEqual(client.additionCount, 0, "client cannot create a failure")
    assertEqual(client.spec_AdvancedDamageSystem.components[componentId].stress, 0.8, "client stress stays unchanged")
end

-- A dedicated server can omit wear calculations only when a parked part
-- has nothing to consume, recover or trigger. The outer update still runs.
do
    g_dedicatedServer, ADS_Config.DEBUG = {}, false
    local parked = {inactive = true, isUnderRoof = true}
    local calls = 0
    ADS_VehiclePerformance.resolveEffectForComponent = function()
        calls = calls + 1
        return 1
    end
    local vehicle = makeVehicle("injectorSet", 0.8, 0)
    local spec = vehicle.spec_AdvancedDamageSystem
    local part = spec.components.injectorSet
    part.totalStress, part.stressHistory = 0.2, nil
    spec.components.turbocharger = {resource = 0, stress = 0, installed = false}
    M.update(vehicle, 2000, parked)
    assertEqual(calls, 0, "sheltered zero-stress part skips wear resolution")
    assertEqual(spec.componentSimulationTime, 1 + 2000 / 3600000, "simulation clock advances")
    assertEqual(part.stressHistory.__unattributed, 0.2, "legacy stress is still normalized")
    assertEqual(spec.components.turbocharger.installed, false, "removed component stays removed")
    assertEqual(vehicle.additionCount, 0, "removed exhausted component does not fail")
    assertEqual(spec.componentDebug, nil, "no diagnostics allocated on dedicated server")
    assertEqual(part.resource, 0.8, "no sheltered wear")
    M.initializeSyncState(vehicle)
    local dirty = vehicle.dirtyCount
    M.update(vehicle, 2000, parked)
    assertEqual(vehicle.dirtyCount, dirty, "unchanged parked part stays clean")

    spec.isUnderRoof = false
    M.update(vehicle, 2000, parked)
    assertEqual(calls, 1, "roof transition keeps the normal simulation")
    assertEqual(part.resource, 0.8, "previous roof still covers the parked interval")
    M.update(vehicle, 2000, {inactive = true, isUnderRoof = false})
    assertEqual(part.resource < 0.8, true, "outdoor passive wear resumes")
    local outdoorLoss = 0.8 - part.resource
    spec.isUnderRoof = true
    M.update(vehicle, 2000, {inactive = true, isUnderRoof = false})
    assertEqual(math.abs(0.8 - part.resource - 2 * outdoorLoss) < 1e-12, true,
        "entering shelter does not erase the preceding outdoor interval")
    local before = part.resource
    M.update(vehicle, 2000, {inactive = true})
    assertEqual(part.resource, before, "without a sample the current roof still applies")
    spec.isUnderRoof, vehicle.active = true, true
    vehicle.isUnderService = function() return true end
    M.update(vehicle, 2000)
    assertEqual(part.resource, before, "service still suppresses active wear")
    vehicle.isUnderService = function() return false end
    M.update(vehicle, 2000)
    assertEqual(part.resource < before, true, "active wear resumes under the roof")
    ADS_Config.DEBUG = true
    M.update(vehicle, 2000, parked)
    assertEqual(spec.componentDebug.injectorSet.resourceLoss, 0, "parked debug data remains complete")
    ADS_Config.DEBUG = false

    local recovering = makeVehicle("injectorSet", 0.8, 0.1)
    M.update(recovering, 2000, parked)
    assertEqual(recovering.spec_AdvancedDamageSystem.components.injectorSet.stress < 0.1, true,
        "nonzero stress still recovers")
    local failed = makeVehicle("injectorSet", 0.8, 0)
    local failureId = M.getComponentDefinition("injectorSet").failureModes[1]
    failed.spec_AdvancedDamageSystem.activeBreakdowns[failureId] = {breakdownProgress = 0.4}
    M.update(failed, 2000, parked)
    assertEqual(failed.spec_AdvancedDamageSystem.components.injectorSet.stress, 0.8,
        "active failures still lock zero stress to resource")
    local exhausted = makeVehicle("injectorSet", 0, 0)
    M.update(exhausted, 2000, parked)
    assertEqual(exhausted.additionCount, 1, "zero resource still triggers failure")

    -- A pending PTO impact belongs to the next active frame. An impact
    -- already in the current frame must be consumed exactly once per part.
    dofile("scripts/core/ADS_Factors.lua")
    local pto = makeVehicle("ptoClutch", 1, 0)
    local ptoSpec = pto.spec_AdvancedDamageSystem
    ADS_Factors.recordEventImpact(pto, "ptoEngagementShock", 0.8)
    ADS_Factors.update(pto, 2000, true)
    M.update(pto, 2000, parked)
    assertEqual(ptoSpec.components.ptoClutch.resource, 1, "queued impact not consumed while parked")
    ptoSpec.factorFrame.eventImpacts = ptoSpec.factorRuntime.pendingEventImpacts
    ptoSpec.factorRuntime.pendingEventImpacts = {}
    M.update(pto, 2000, parked)
    local afterImpact = ptoSpec.components.ptoClutch.resource
    assertEqual(afterImpact < 1, true, "present PTO impact reaches sheltered part")
    M.update(pto, 2000, parked)
    assertEqual(ptoSpec.components.ptoClutch.resource, afterImpact, "impact not replayed")
end

print("ADS_ComponentStressTest: PASS")
