-- Exercise the real component, breakdown, and effect invalidation paths.
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_Components.lua")

local components = ADS_Components
local performance = ADS_VehiclePerformance
local function vehicleWith(componentId)
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = {
            components = {[componentId] = {resource = 0.9, stress = 0}},
            adsDirtyFlag_components = 1,
            adsDirtyFlag_breakdowns = 2
        },
        dirty = {},
        raiseDirtyFlags = function(self, flag) self.dirty[flag] = true end,
        reconcileEffectLifecycle = function(self) self.reconciled = true end
    }
    performance.initializeState(vehicle)
    return vehicle
end

local vehicle = vehicleWith("radiator")
local originalRandom = math.random
math.random = function() return 0 end
local report = assert(components.applyCollisionImpact(vehicle, {zone = "FRONT", severity = 0.5}))
assert(report.applied and #report.components == 1 and report.components[1].id == "radiator")
assert(report.components[1].resourceBefore == 0.9 and report.components[1].resourceAfter < 0.9)
assert(report.components[1].resourceAfter == components.getComponentState(vehicle, "radiator").resource)
assert(#report.faults == 1 and report.faults[1].change == "added")
local firstFault = report.faults[1]
assert(vehicle.dirty[1] and vehicle.dirty[2] and vehicle.reconciled)

report = assert(components.applyCollisionImpact(vehicle, {zone = "FRONT", severity = 0.5}))
assert(report.faults[1].id == firstFault.id and report.faults[1].change == "advanced")
assert(report.faults[1].progressBefore == firstFault.progressAfter)
assert(report.faults[1].progressAfter > firstFault.progressAfter)

math.random = function() return 0.999 end
for _, case in ipairs({{"REAR", "threePointHitch"}, {"SIDE", "brakeMechanisms"}}) do
    local affected = vehicleWith(case[2])
    local impact = assert(components.applyCollisionImpact(affected, {zone = case[1], severity = 1}))
    assert(impact.applied and impact.components[1].id == case[2] and #impact.faults == 0)
end

math.random = function() error("no random roll for unaffected vehicle") end
local dismantled = vehicleWith("radiator")
components.getComponentState(dismantled, "radiator").installed = false
report = assert(components.applyCollisionImpact(dismantled, {zone = "FRONT", severity = 1}))
assert(not report.applied and next(dismantled.dirty) == nil)

for _, zone in ipairs({"REAR", "SIDE"}) do
    report = assert(components.applyCollisionImpact(vehicle, {zone = zone, severity = 1}))
    assert(not report.applied and #report.components == 0 and #report.faults == 0)
end
report = assert(components.applyCollisionImpact(vehicle, {zone = "FRONT", severity = 0}))
assert(not report.applied)
for _, severity in ipairs({-1, 2, "0.5", math.huge, 0/0}) do
    local rejected, reason = components.applyCollisionImpact(vehicle, {zone = "FRONT", severity = severity})
    assert(rejected == nil and reason == "invalidImpact")
end
local rejected, reason = components.applyCollisionImpact(vehicle, {zone = "UNKNOWN", severity = 1})
assert(rejected == nil and reason == "invalidImpact")
vehicle.isServer = false
rejected, reason = components.applyCollisionImpact(vehicle, {zone = "FRONT", severity = 1})
assert(rejected == nil and reason == "serverOnly")
vehicle.isServer = true
vehicle.getIsADSExcluded = function() return true end
rejected, reason = components.applyCollisionImpact(vehicle, {zone = "FRONT", severity = 1})
assert(rejected == nil and reason == "unsupportedVehicle")
rejected, reason = components.applyCollisionImpact({
    isServer = true, spec_AdvancedDamageSystemImplement = {components = {}}
}, {zone = "SIDE", severity = 1})
assert(rejected == nil and reason == "unsupportedVehicle")
math.random = originalRandom
print("ADS_CollisionImpactTest passed")
