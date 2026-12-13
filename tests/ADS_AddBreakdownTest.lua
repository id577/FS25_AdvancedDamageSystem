-- External breakdown API: eligible random failures, explicit conditions,
-- server authority, lifecycle notifications and existing save/network payloads.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_AddBreakdownTest.lua")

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
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_Components.lua")

local M = ADS_VehiclePerformance
local function makeVehicle(componentIds)
    local vehicle = {
        isServer = true,
        dirtyCount = 0,
        lifecycleCount = 0,
        spec_AdvancedDamageSystem = { components = {}, adsDirtyFlag_breakdowns = 8 },
        getActiveBreakdowns = M.getActiveBreakdowns,
        hasBreakdown = M.hasBreakdown,
        addBreakdown = M.addBreakdown,
        getIsADSExcluded = function(self) return self.isExcluded == true end,
        raiseDirtyFlags = function(self, flag)
            assertEqual(flag, 8, "existing breakdown dirty flag")
            self.dirtyCount = self.dirtyCount + 1
        end,
        reconcileEffectLifecycle = function(self)
            self.lifecycleCount = self.lifecycleCount + 1
        end
    }
    M.initializeState(vehicle)
    for _, componentId in ipairs(componentIds or {}) do
        vehicle.spec_AdvancedDamageSystem.components[componentId] = { resource = 1.0, stress = 0.0 }
    end
    return vehicle
end

local vehicle = makeVehicle({ "cylinderPistonCranktrain" })
local added, selectedId = vehicle:addBreakdown()
assertEqual(added, true, "no-argument call adds an eligible failure")
assertEqual(selectedId, "CYLINDER_PISTON_CRANKTRAIN_FAILURE", "condition-only seizure is excluded")
local breakdown = vehicle:getActiveBreakdowns()[selectedId]
assertEqual(breakdown.componentId, "cylinderPistonCranktrain", "failure keeps its repair owner")
assertEqual(breakdown.breakdownProgress, 0.0, "random failure starts at initial progress")
assertEqual(breakdown.isVisible, false, "existing visibility default")
assertEqual(breakdown.isSelectedForRepair, true, "existing repair selection default")
assertEqual(vehicle.dirtyCount, 1, "successful addition synchronizes state")
assertEqual(vehicle.lifecycleCount, 1, "successful addition reconciles effects")
assertEqual(vehicle.spec_AdvancedDamageSystem.effectRevision, 1, "successful addition invalidates effects")
assertEqual(vehicle:addBreakdown(), false, "no remaining candidates returns false")
assertEqual(vehicle:addBreakdown(selectedId), false, "duplicate explicit failure returns false")
assertEqual(vehicle.dirtyCount, 1, "failed additions do not synchronize")
assertEqual(vehicle.lifecycleCount, 1, "failed additions do not reconcile effects")

-- Exercise both ends of the pool without relying on chance or table iteration.
local originalRandom = math.random
for _, chooseLast in ipairs({ false, true }) do
    math.random = function(minimum, maximum)
        assertEqual(minimum, 1, "random index starts at one")
        assertEqual(maximum, 2, "pool contains only the two installed component failures")
        return chooseLast and maximum or minimum
    end
    local twoComponents = makeVehicle({ "alternator", "cylinderPistonCranktrain" })
    local ok, id = twoComponents:addBreakdown()
    assertEqual(ok, true, "every eligible pool entry is addable")
    assertEqual(id, chooseLast and "CYLINDER_PISTON_CRANKTRAIN_FAILURE" or "ALTERNATOR_FAILURE",
        "both candidate boundaries can be selected")
end
math.random = originalRandom

local filtered = makeVehicle({ "alternator", "cylinderPistonCranktrain" })
assertEqual(filtered:addBreakdown(nil, {
    componentId = "alternator",
    breakdownProgress = 0.25,
    isVisible = true,
    isSelectedForRepair = false
}), true, "random options can target an installed component")
breakdown = filtered:getActiveBreakdowns().ALTERNATOR_FAILURE
assertEqual(breakdown.breakdownProgress, 0.25, "random options set initial progress")
assertEqual(breakdown.isVisible, true, "random options set visibility")
assertEqual(breakdown.isSelectedForRepair, false, "random options set repair selection")
assertEqual(filtered:addBreakdown(nil, { componentId = "turbocharger" }), false,
    "absent requested component cannot produce a random failure")

local explicit = makeVehicle({ "torqueConverter" })
local ok, id = explicit:addBreakdown("torque_converter_failure", { breakdownProgress = 0.5 })
assertEqual(ok, true, "legacy alias remains callable")
assertEqual(id, "TORQUE_CONVERTER_LOCKUP_CLUTCH_FAILURE", "legacy alias resolves to canonical ID")
assertEqual(explicit:getActiveBreakdowns()[id].breakdownProgress, 0.5, "explicit progress is retained")
assertEqual(makeVehicle({ "alternator" }):addBreakdown(
    M.ConditionRegistry.ALTERNATOR_FAILURE.registryId, { breakdownProgress = 2 }
), true, "short registry ID is accepted")
local clamped = makeVehicle({ "alternator" })
assertEqual(clamped:addBreakdown("ALTERNATOR_FAILURE", { breakdownProgress = -1 }), true,
    "negative progress can be clamped")
assertEqual(clamped:getActiveBreakdowns().ALTERNATOR_FAILURE.breakdownProgress, 0,
    "negative progress clamps to zero")
local maximum = makeVehicle({ "alternator" })
maximum:addBreakdown("ALTERNATOR_FAILURE", { breakdownProgress = 2 })
assertEqual(maximum:getActiveBreakdowns().ALTERNATOR_FAILURE.breakdownProgress, 1,
    "excess progress clamps to one")

assertEqual(makeVehicle():addBreakdown(), false, "empty component set has no random failure")
assertEqual(makeVehicle():addBreakdown("TURBOCHARGER_FAILURE"), false,
    "explicit failure cannot target an absent component")
assertEqual(makeVehicle({ "alternator" }):addBreakdown("ALTERNATOR_FAILURE", {
    componentId = "cylinderPistonCranktrain"
}), false, "explicit failure cannot change its repair owner")
assertEqual(makeVehicle():addBreakdown("UNKNOWN_FAILURE"), false, "unknown name fails safely")
assertEqual(makeVehicle():addBreakdown(999999), false, "unknown short ID fails safely")
assertEqual(makeVehicle():addBreakdown(""), false, "empty name is not a random request")
assertEqual(M.addBreakdown({ isServer = true }), false, "vehicle without ADS fails safely")
assertEqual(M.addBreakdown(nil), false, "missing vehicle fails safely")

local client = makeVehicle({ "alternator" })
client.isServer = false
assertEqual(client:addBreakdown(), false, "client cannot add a random failure")
assertEqual(client:addBreakdown("ALTERNATOR_FAILURE"), false, "client cannot add an explicit failure")
assertEqual(next(client:getActiveBreakdowns()), nil, "client calls do not change state")
assertEqual(client.dirtyCount, 0, "client calls do not raise dirty flags")
local excluded = makeVehicle({ "alternator" })
excluded.isExcluded = true
assertEqual(excluded:addBreakdown(), false, "ADS-excluded vehicle cannot receive a random failure")
assertEqual(excluded:addBreakdown("ALTERNATOR_FAILURE"), false, "ADS exclusion applies to explicit failure")
assertEqual(next(excluded:getActiveBreakdowns()), nil, "excluded vehicle stays unchanged")

-- Runtime states do not consume the component failure limit, and explicit
-- standalone conditions used by other integrations remain supported.
local originalLimit = ADS_Config.BREAKDOWNS.CONCURRENT_BREAKDOWN_LIMIT_PER_VEHICLE
ADS_Config.BREAKDOWNS.CONCURRENT_BREAKDOWN_LIMIT_PER_VEHICLE = 1
local limited = makeVehicle({ "alternator", "cylinderPistonCranktrain" })
limited.spec_wearable = {}
assertEqual(limited:addBreakdown("BODY_PROTECTIVE_TREATMENT", { breakdownProgress = 1 }), true,
    "applicable runtime state can be installed explicitly")
assertEqual(limited:addBreakdown("ALTERNATOR_FAILURE"), true, "runtime state does not consume failure limit")
assertEqual(limited:addBreakdown(), false, "random call respects the failure limit")
assertEqual(limited:addBreakdown("CYLINDER_PISTON_CRANKTRAIN_FAILURE"), false,
    "explicit call respects the failure limit")
assertEqual(makeVehicle():addBreakdown("BODY_PROTECTIVE_TREATMENT"), false,
    "inapplicable runtime state is rejected")
assertEqual(makeVehicle():addBreakdown("CVT_ADDON_MALFUNCTION"), true,
    "explicit standalone integration condition remains supported")
ADS_Config.BREAKDOWNS.CONCURRENT_BREAKDOWN_LIMIT_PER_VEHICLE = originalLimit

local soundCount = 0
ADS_EffectSyncEvent = {
    send = function(sentVehicle, eventName, soundId)
        assertEqual(eventName, "BREAKDOWN_SOUND", "existing one-shot sound event")
        assertEqual(soundId, "vehicle.engineSeizure", "existing seizure sound ID")
        soundCount = soundCount + 1
    end
}
assertEqual(makeVehicle({ "cylinderPistonCranktrain" }):addBreakdown("ENGINE_SEIZURE"), true,
    "condition-triggered failure is still explicitly addable")
assertEqual(soundCount, 1, "explicit condition still broadcasts its sound")

local savedValue
M.saveState(filtered, { setValue = function(self, key, value) savedValue = value end }, "ads")
local loaded = makeVehicle({ "alternator" })
M.loadState(loaded, { getValue = function() return savedValue end }, "ads")
local streamedValue
streamWriteString = function(streamId, value) streamedValue = value end
streamReadString = function() return streamedValue end
M.writeStream(filtered, 1)
assertEqual(streamedValue, savedValue, "network and save use the same existing payload")
local joinedClient = makeVehicle({ "alternator" })
joinedClient.isServer = false
local streamHasChanges
streamWriteBool = function(streamId, value)
    streamHasChanges = value
    return value
end
streamReadBool = function() return streamHasChanges end
bitAND = function(mask, flag) return mask == flag and flag or 0 end
M.writeUpdateStream(filtered, 1, 8)
assertEqual(streamHasChanges, true, "dirty flag includes the new failure in an update")
M.readUpdateStream(joinedClient, 1)
assertEqual(joinedClient.lifecycleCount, 1, "client reconciles effects after the failure update")
M.writeUpdateStream(filtered, 1, 0)
assertEqual(streamHasChanges, false, "clean update carries no failure payload")
for _, restored in ipairs({ loaded, joinedClient }) do
    local restoredBreakdown = restored:getActiveBreakdowns().ALTERNATOR_FAILURE
    assertEqual(restoredBreakdown.componentId, "alternator", "repair owner survives save and network")
    assertEqual(restoredBreakdown.breakdownProgress, 0.25, "progress survives save and network")
    assertEqual(restoredBreakdown.isVisible, true, "visibility survives save and network")
    assertEqual(restoredBreakdown.isSelectedForRepair, false, "repair selection survives save and network")
end

-- A terminal failure must sync exactly once, even inside the last rounded
-- progress bucket. Later parked ticks must not resend unchanged breakdowns.
dofile("scripts/core/ADS_Factors.lua")
local parked = {inactive = true, isUnderRoof = true}
for _, initial in ipairs({false, 0.25, 0.99999, 1}) do
    local exhausted = makeVehicle({"alternator"})
    if initial then
        assertEqual(exhausted:addBreakdown("ALTERNATOR_FAILURE", {breakdownProgress = initial}),
            true, "seed existing alternator failure")
    end
    exhausted.spec_AdvancedDamageSystem.components.alternator.resource = 0
    exhausted.dirtyCount = 0
    local previousLifecycle = exhausted.lifecycleCount
    ADS_Components.update(exhausted, 2000, parked)
    assertEqual(exhausted:getActiveBreakdowns().ALTERNATOR_FAILURE.breakdownProgress, 1,
        "exhausted alternator reaches maximum progress")
    local expected = initial == 1 and 0 or 1
    assertEqual(exhausted.dirtyCount, expected, "only new or changed failures sync once")
    assertEqual(exhausted.lifecycleCount, previousLifecycle + expected, "terminal effects reconciled once")
    for i = 1, 30 do ADS_Components.update(exhausted, 2000, parked) end
    assertEqual(exhausted.dirtyCount, expected, "no repeat sync over a minute parked")
    assertEqual(exhausted.lifecycleCount, previousLifecycle + expected, "no repeated effect activation")
end

-- Terminal progress disables repair. A nearly complete fault must still be
-- repairable on the client, even when both values share the last sync bucket.
local nearTerminal = makeVehicle({"alternator"})
nearTerminal:addBreakdown("ALTERNATOR_FAILURE", {breakdownProgress = 0.99999})
M.writeStream(nearTerminal, 1)
M.readStream(joinedClient, 1)
assertEqual(joinedClient:getActiveBreakdowns().ALTERNATOR_FAILURE.breakdownProgress < 1, true,
    "initial stream preserves a non-terminal failure")
local fault = nearTerminal:getActiveBreakdowns().ALTERNATOR_FAILURE
fault.breakdownProgress = 1
assertEqual(M.markDirty(nearTerminal), true, "last fraction of progress syncs immediately")
M.writeUpdateStream(nearTerminal, 1, 8)
M.readUpdateStream(joinedClient, 1)
assertEqual(joinedClient:getActiveBreakdowns().ALTERNATOR_FAILURE.breakdownProgress, 1,
    "terminal progress reaches the client")
assertEqual(M.markDirty(nearTerminal), false, "terminal progress stays clean after sync")
fault.breakdownProgress = 0.99998
assertEqual(M.markDirty(nearTerminal), true, "leaving terminal progress also syncs")
fault.breakdownProgress = 0.99997
assertEqual(M.markDirty(nearTerminal), false, "minor changes below terminal progress stay throttled")

print("ADS_AddBreakdownTest: passed")
