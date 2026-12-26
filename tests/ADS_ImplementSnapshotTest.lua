-- The 500 ms group samples the attachment chain immediately before clogging.
math.clamp = function(x, low, high) return math.min(math.max(x, low), high) end
g_currentModDirectory, g_time = "", 1000
AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleState.lua")

local function upvalue(fn, name)
    for i = 1, 100 do
        local key, value = debug.getupvalue(fn, i)
        if key == name then return value end
        if key == nil then break end
    end
    error("missing snapshot function " .. name)
end
local update = ADS_VehicleState.updateVehicleStateSnapshot
local sampleChain = upvalue(update, "updateImplementChainState")
local sampleWork = upvalue(upvalue(update, "updateCloggingSources"), "updateCloggingWork")
local spec, work = {}, {entries = {}}
local calls = 0
local function makeObject(name)
    return {
        label = name, children = {}, spec_sprayer = {workAreaParameters = {lastSprayTime = g_time}},
        getAttachedImplements = function(self) return self.children end,
        getFullName = function(self)
            calls = calls + 1
            return self.label
        end
    }
end
local tractor, cart, tool = makeObject("Tractor"), makeObject("Cart"), makeObject("Tool")
tractor.spec_AdvancedDamageSystem = spec
tractor.children[1], cart.children[1] = {object = cart}, {object = tool}
local function sample()
    calls = 0
    sampleChain(tractor)
    sampleWork(tractor, spec, work, ADS_Config.VEHICLE_STATE.CLOGGING_SOURCES, 14)
end

sample()
assert(work.entries[1].name == "Tractor" and work.entries[2].name == "Cart" and work.entries[3].name == "Tool")
assert(calls == 3, "one full name per object in a snapshot")
cart.label = "Renamed"
cart.children[1] = {object = makeObject("Replacement")}
sample()
assert(calls == 3 and work.entries[2].name == "Renamed" and work.entries[3].name == "Replacement")
cart.children[1] = nil
cart.label, cart.customEnvironment = nil, "ModName"
sample()
assert(#work.entries == 2 and work.entries[2].name == "implement" and spec.implements[2].name == "ModName")
cart.configFileName = "cart.xml"
sample()
assert(work.entries[2].name == "cart.xml" and spec.implements[2].name == "cart.xml")

-- A shared child and a back edge must not count a consumer twice. Sparse
-- attachment tables are valid, and even inactive tools have multiplier hooks.
local sampleDraft = upvalue(update, "updateActiveDraftStats")
local multipliers = {}
local function consumer(object, force, multiplier)
    object.spec_powerConsumer = {maxForce = force, forceDir = 1, forceNode = 1}
    object.lastSpeedReal, object.movingDirection = 0.01, 1
    object.getPowerMultiplier = function(self)
        multipliers[self] = (multipliers[self] or 0) + 1
        return multiplier
    end
end
consumer(cart, 10, 0.5)
consumer(tool, 20, 1.5)
consumer(tractor, 100, 1)
tractor.children = {[3] = {object = cart}, [7] = {object = tool}}
cart.children = {[4] = {object = tool}}
tool.children = {{object = tractor}}
sampleDraft(tractor)
assert(spec.activeDraftMaxForce == 30 and spec.activeDraftEffectiveForceCap == 35)
assert(multipliers[cart] == 1 and multipliers[tool] == 1 and multipliers[tractor] == nil)
tool.movingDirection = -1
tractor.children[7] = nil
sampleDraft(tractor)
assert(spec.activeDraftMaxForce == 10 and spec.activeDraftEffectiveForceCap == 5)
assert(multipliers[tool] == 2, "inactive tools still receive their multiplier callbacks")

-- A getter may expose a new attachment list between the two samplers.
tractor.children = {{object = tool}}
sampleChain(tractor)
assert(#spec.implementObjects == 2 and spec.implementObjects[2] == tool)
tractor.children = {}
sampleDraft(tractor)
assert(spec.activeDraftMaxForce == 0 and spec.activeDraftEffectiveForceCap == 0)
tractor.getAttachedImplements = nil
spec.activeDraftMaxForce, spec.activeDraftEffectiveForceCap = 10, 5
sampleDraft(tractor)
assert(spec.activeDraftMaxForce == 0 and spec.activeDraftEffectiveForceCap == 0)

print("ADS_ImplementSnapshotTest passed")
