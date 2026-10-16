-- Reversible-fan balance, elapsed-time boundaries, interruptions and authority.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message .. ": " .. tostring(actual))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    getIsElectricVehicle = function(v) return v.electric == true end,
    getVehicleCapability = function(vehicle, key)
        if key == "requiresBlowOut" then return vehicle.requiresBlowOut ~= false end
        if key == "isElectricVehicle" then return vehicle.electric == true end
    end
}
ADS_UsedVehicles = {isVehicleForSale = function(vehicle) return vehicle.forSale == true end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables
local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL

local function vehicle(clogging)
    local v = {isServer = true, running = true, dirt = 1, dirtyCalls = 0,
        spec_AdvancedDamageSystem = {radiatorClogging = clogging, airIntakeClogging = 0.65,
            adsDirtyFlag_consumables = 1, consumables = {airFilter = {clogging = 0.72}}}}
    function v:getIsADSExcluded() return self.excluded == true end
    function v:getIsMotorStarted() return self.running end
    function v:isUnderService() return self.servicing == true end
    function v:raiseDirtyFlags() self.dirtyCalls = self.dirtyCalls + 1 end
    M.initializeState(v)
    v.spec_AdvancedDamageSystem.radiatorClogging = clogging
    v.spec_AdvancedDamageSystem.airIntakeClogging = 0.65
    v.spec_AdvancedDamageSystem.consumables.airFilter.clogging = 0.72
    return v
end
local function start(v, mode)
    assert(M.setRadiatorFanReversalMode(v, mode or "manual"))
    assert(M.startRadiatorFanReversal(v))
    return v.spec_AdvancedDamageSystem.radiatorFanReversal
end
local function update(v, dt, options) M.updateRadiatorFanReversal(v, dt, options) end

near(config.DURATION, 8000, "eight-second cycle")
near(config.COOLDOWN, 60000, "one-minute cooldown")
near(config.AUTOMATIC_INTERVAL, 300000, "five-minute automatic interval")
for _, example in ipairs({{1, 0.36}, {0.60, 0.28}, {0.30, 0.22}}) do
    local v = vehicle(example[1])
    local state = start(v)
    update(v, 1000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, example[1], "spin-up removes no dirt")
    equal(v.dirtyCalls, 0, "spin-up raises no condition synchronization")
    update(v, 1000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging,
        example[1] - (example[1] - example[2]) * 0.65, "burst removes 65 percent of releasable dirt")
    equal(state.active, true, "tail remains active after burst")
    update(v, 3000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging,
        example[2] + (example[1] - example[2]) * 0.35 / 8, "quadratic flow has cubic remaining mass")
    update(v, 3000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, example[2], "balance example")
    near(state.lastRemoved, example[1] - example[2], "actual removed dirt")
    equal(state.active, false, "cycle finishes")
    equal(state.completedCycles, 1, "completion recorded")
    near(state.cooldownRemaining, 52000, "cooldown starts with the cycle")
    equal(v.spec_AdvancedDamageSystem.airIntakeClogging, 0.65, "engine intake unchanged")
    equal(v.spec_AdvancedDamageSystem.consumables.airFilter.clogging, 0.72, "air filter unchanged")
    equal(v.dirt, 1, "body dirt unchanged")
    assert(v.dirtyCalls > 0, "existing consumable synchronization is raised")
end

for _, clogging in ipairs({0, 0.10, 0.20}) do
    local v = vehicle(clogging)
    assert(M.setRadiatorFanReversalMode(v, "manual"))
    equal(M.startRadiatorFanReversal(v), false, "clean radiator cannot start")
    update(v, 100000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, clogging, "clean radiator never dirtied")
end

local v = vehicle(1)
equal(M.startRadiatorFanReversal(v), false, "disabled by default")
local state = start(v)
update(v, 1000)
equal(M.startRadiatorFanReversal(v), false, "active cycle cannot restart")
assert(M.setRadiatorFanReversalMode(v, "off"))
local partial = v.spec_AdvancedDamageSystem.radiatorClogging
update(v, 1000)
near(v.spec_AdvancedDamageSystem.radiatorClogging, partial, "off aborts without further cleaning")
assert(M.setRadiatorFanReversalMode(v, "manual"))
equal(M.startRadiatorFanReversal(v), false, "mode toggle does not bypass cooldown")
update(v, 57999)
equal(M.startRadiatorFanReversal(v), false, "one millisecond of cooldown is respected")
update(v, 1)
assert(M.startRadiatorFanReversal(v))
update(v, 8000)
assert(v.spec_AdvancedDamageSystem.radiatorClogging >= 0.20, "repeated cycles retain floor")

for _, field in ipairs({"running", "servicing", "excluded", "electric", "requiresBlowOut", "forSale"}) do
    v = vehicle(1)
    state = start(v, "auto")
    update(v, 1000)
    partial = v.spec_AdvancedDamageSystem.radiatorClogging
    v[field] = field ~= "running" and field ~= "requiresBlowOut"
    update(v, 10000)
    equal(state.active, false, field .. " interrupts cycle")
    near(v.spec_AdvancedDamageSystem.radiatorClogging, partial, field .. " retains partial cleaning")
    near(state.automaticElapsed, 1000, field .. " does not advance automatic work timer")
    equal(M.startRadiatorFanReversal(v), false, field .. " blocks manual start")
end
v = vehicle(1)
state = start(v)
update(v, 10000, {inactive = true})
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "past inactive time never cleans")
equal(state.active, false, "inactive interval aborts cycle")

v = vehicle(1)
state = start(v)
v.isServer = false
equal(M.setRadiatorFanReversalMode(v, "off"), false, "client cannot change mode")
equal(M.startRadiatorFanReversal(v), false, "client cannot start")
update(v, 8000)
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "client cannot clean")
near(state.elapsed, 0, "client cannot advance authoritative timers")
v = vehicle(1)
state = start(v)
config.ENABLED = false
update(v, 8000)
equal(state.active, false, "global disable aborts")
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "global disable prevents cleaning")
config.ENABLED = true

-- Concurrent servicing may reduce clogging below either the target or floor.
for _, manuallyCleaned in ipairs({0.30, 0.10, 0}) do
    v = vehicle(1)
    start(v)
    update(v, 1000)
    v.spec_AdvancedDamageSystem.radiatorClogging = manuallyCleaned
    update(v, 7000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, manuallyCleaned, "manual cleaning is not undone")
end

-- Automatic start at the exact interval, without cleaning the preceding time.
v = vehicle(1)
assert(M.setRadiatorFanReversalMode(v, "auto"))
state = v.spec_AdvancedDamageSystem.radiatorFanReversal
update(v, 299999)
equal(state.active, false, "not yet due")
update(v, 1)
equal(state.active, true, "starts at five minutes")
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "automatic start has no retroactive cleaning")
update(v, 8000)
near(v.spec_AdvancedDamageSystem.radiatorClogging, 0.36, "automatic cycle balance")
local coarse = vehicle(1)
assert(M.setRadiatorFanReversalMode(coarse, "auto"))
update(coarse, 608000)
local fine = vehicle(1)
assert(M.setRadiatorFanReversalMode(fine, "auto"))
for _ = 1, 2432 do update(fine, 250) end
near(coarse.spec_AdvancedDamageSystem.radiatorClogging, 0.232, "two automatic cycles")
near(fine.spec_AdvancedDamageSystem.radiatorClogging, coarse.spec_AdvancedDamageSystem.radiatorClogging,
    "large and small steps agree")
for _, field in ipairs({"elapsed", "automaticElapsed", "cooldownRemaining", "completedCycles"}) do
    near(fine.spec_AdvancedDamageSystem.radiatorFanReversal[field],
        coarse.spec_AdvancedDamageSystem.radiatorFanReversal[field], field .. " retains remainder")
end
v = vehicle(0.10)
assert(M.setRadiatorFanReversalMode(v, "auto"))
state = v.spec_AdvancedDamageSystem.radiatorFanReversal
update(v, 300000)
equal(state.active, false, "automatic mode skips clean radiator")
near(state.automaticElapsed, 0, "skipped interval is consumed")
v.spec_AdvancedDamageSystem.radiatorClogging = 1
v.running = false
update(v, 600000)
near(state.automaticElapsed, 0, "engine stopped time does not count")
v.running = true
update(v, 304000)
near(v.spec_AdvancedDamageSystem.radiatorClogging, 0.36 + 0.64 * 0.35 * (4 / 6)^3,
    "remainder integrates only the new cycle's burst and tail")

-- Partitioning across the spin-up/burst/tail boundaries must not change mass.
for _, elapsed in ipairs({999, 1000, 1001, 1499, 1500, 1501, 1999, 2000, 2001, 5000, 7999, 8000}) do
    coarse, fine = vehicle(1), vehicle(1)
    start(coarse); start(fine)
    update(coarse, elapsed)
    for _ = 1, math.floor(elapsed / 37) do update(fine, 37) end
    update(fine, elapsed % 37)
    near(fine.spec_AdvancedDamageSystem.radiatorClogging, coarse.spec_AdvancedDamageSystem.radiatorClogging,
        "flow integration is independent of step at " .. elapsed)
end

-- Exercise the real local console entry point; remote routing is tested separately.
g_currentMission = {getIsServer = function() return true end}
g_localPlayer = {getCurrentVehicle = function() return v end}
local registrations = {}
function addConsoleCommand(name, _, handler) registrations[name] = handler end
dofile("scripts/ADS_ConsoleCommands.lua")
equal(registrations.ads_reverseFan, "reverseFan", "console registration")
local commands = AdvancedDamageSystem.ConsoleCommands
v = vehicle(1)
commands:reverseFan("status")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "status does not enable equipment")
commands:reverseFan("invalid")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "invalid action does not mutate")
commands:reverseFan()
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal.active, true, "default command enables test and starts")
commands:reverseFan("auto")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal.automatic, true, "console selects automatic mode")
commands:reverseFan("off")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal.enabled, false, "console disables test")
commands:reverseFan("manual")
M.initializeState(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "vehicle initialization clears session test state")
print("ADS radiator fan reversal tests passed")
