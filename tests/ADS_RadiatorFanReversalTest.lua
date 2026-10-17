-- Reversible-fan balance, elapsed-time boundaries, interruptions, authority and
-- the installed-upgrade gate of the manual, driver-started blow-out.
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
    local v = {isServer = true, running = true, installed = true, dirt = 1, dirtyCalls = 0,
        spec_AdvancedDamageSystem = {radiatorClogging = clogging, airIntakeClogging = 0.65,
            adsDirtyFlag_consumables = 1, consumables = {airFilter = {clogging = 0.72}}}}
    function v:getIsADSExcluded() return self.excluded == true end
    function v:getIsMotorStarted() return self.running end
    function v:isUnderService() return self.servicing == true end
    function v:raiseDirtyFlags() self.dirtyCalls = self.dirtyCalls + 1 end
    function v:hasBreakdown(id) return self.installed == true and id == "REVERSIBLE_COOLING_FAN" end
    M.initializeState(v)
    v.spec_AdvancedDamageSystem.radiatorClogging = clogging
    v.spec_AdvancedDamageSystem.airIntakeClogging = 0.65
    v.spec_AdvancedDamageSystem.consumables.airFilter.clogging = 0.72
    return v
end
local function start(v)
    assert(M.startRadiatorFanReversal(v))
    return v.spec_AdvancedDamageSystem.radiatorFanReversal
end
local function update(v, dt, options) M.updateRadiatorFanReversal(v, dt, options) end

near(config.DURATION, 8000, "eight-second cycle")
near(config.COOLDOWN, 60000, "one-minute cooldown")
near(config.HOLD_DURATION, 1000, "one-second hold starts a cycle")
equal(config.AUTOMATIC_INTERVAL, nil, "no automatic mode")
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
    local started, reason = M.startRadiatorFanReversal(v)
    equal(started, false, "clean radiator cannot start")
    equal(reason, "clean", "clean radiator reason")
    update(v, 100000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, clogging, "clean radiator never dirtied")
end

local v = vehicle(1)
v.installed = false
local started, reason = M.startRadiatorFanReversal(v)
equal(started, false, "a vehicle without the upgrade cannot start")
equal(reason, "notInstalled", "missing upgrade reason")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "refusal creates no state")
v.installed = true
local state = start(v)
update(v, 1000)
started, reason = M.startRadiatorFanReversal(v)
equal(started, false, "active cycle cannot restart")
equal(reason, "active", "active cycle reason")
assert(M.stopRadiatorFanReversal(v))
local partial = v.spec_AdvancedDamageSystem.radiatorClogging
update(v, 1000)
near(v.spec_AdvancedDamageSystem.radiatorClogging, partial, "stop aborts without further cleaning")
started, reason = M.startRadiatorFanReversal(v)
equal(started, false, "stopping does not bypass cooldown")
equal(reason, "coolingDown", "cooldown reason")
update(v, 57999)
equal(M.startRadiatorFanReversal(v), false, "one millisecond of cooldown is respected")
update(v, 1)
assert(M.startRadiatorFanReversal(v))
update(v, 8000)
assert(v.spec_AdvancedDamageSystem.radiatorClogging >= 0.20, "repeated cycles retain floor")

local EXPECTED_REASON = {running = "engineStopped", servicing = "underService", excluded = "unavailable",
    electric = "unavailable", requiresBlowOut = "unavailable", forSale = "unavailable", installed = "notInstalled"}
for _, field in ipairs({"running", "servicing", "excluded", "electric", "requiresBlowOut", "forSale", "installed"}) do
    v = vehicle(1)
    state = start(v)
    update(v, 1000)
    partial = v.spec_AdvancedDamageSystem.radiatorClogging
    v[field] = field ~= "running" and field ~= "requiresBlowOut" and field ~= "installed"
    update(v, 70000)
    equal(state.active, false, field .. " interrupts cycle")
    near(v.spec_AdvancedDamageSystem.radiatorClogging, partial, field .. " retains partial cleaning")
    near(state.cooldownRemaining, 0, field .. " still counts down the cooldown")
    started, reason = M.startRadiatorFanReversal(v)
    equal(started, false, field .. " blocks manual start")
    equal(reason, EXPECTED_REASON[field], field .. " reason")
end
for _, code in ipairs(M.FAN_REVERSAL_REASONS) do
    assert(EXPECTED_REASON[code] == nil, "reason codes are not field names")
end
v = vehicle(1)
state = start(v)
update(v, 10000, {inactive = true})
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "past inactive time never cleans")
equal(state.active, false, "inactive interval aborts cycle")

v = vehicle(1)
state = start(v)
v.isServer = false
equal(M.stopRadiatorFanReversal(v), false, "client cannot stop")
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

-- Repeated manual cycles agree between large and small simulation steps,
-- including the remainder after a cycle end and the cooldown.
local coarse = vehicle(1)
local fine = vehicle(1)
start(coarse); start(fine)
update(coarse, 60000)
for _ = 1, 240 do update(fine, 250) end
start(coarse); start(fine)
update(coarse, 8000)
for _ = 1, 32 do update(fine, 250) end
near(coarse.spec_AdvancedDamageSystem.radiatorClogging, 0.232, "two manual cycles")
near(fine.spec_AdvancedDamageSystem.radiatorClogging, coarse.spec_AdvancedDamageSystem.radiatorClogging,
    "large and small steps agree")
for _, field in ipairs({"elapsed", "cooldownRemaining", "completedCycles"}) do
    near(fine.spec_AdvancedDamageSystem.radiatorFanReversal[field],
        coarse.spec_AdvancedDamageSystem.radiatorFanReversal[field], field .. " retains remainder")
end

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
v.installed = false
commands:reverseFan()
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "console cannot bypass the upgrade")
v.installed = true
commands:reverseFan("status")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "status does not start a cycle")
commands:reverseFan("auto")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "automatic mode no longer exists")
commands:reverseFan()
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal.active, true, "default command starts a cycle")
commands:reverseFan("stop")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal.active, false, "console stops the cycle")
M.initializeState(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "vehicle initialization clears session test state")
print("ADS radiator fan reversal tests passed")
