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
ADS_VehiclePerformance = {resolveEffect = function(v, id)
    if id == "FAN_CLUTCH_MODIFIER" and v.fanEffect ~= nil then return {value = v.fanEffect} end
end}
dofile("scripts/core/ADS_Thermal.lua")
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables
local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL

local function vehicle(clogging, intakeClogging)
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
    v.spec_AdvancedDamageSystem.airIntakeClogging = intakeClogging or 0.65
    v.spec_AdvancedDamageSystem.consumables.airFilter.clogging = 0.72
    v.spec_AdvancedDamageSystem.consumables.airFilter.permanentClogging = 0.30
    return v
end
local function start(v)
    assert(M.startRadiatorFanReversal(v))
    return v.spec_AdvancedDamageSystem.radiatorFanReversal
end
local function update(v, dt, options) M.updateRadiatorFanReversal(v, dt, options) end

near(config.DURATION, 9500, "blade adjustment precedes the eight-second fan cycle")
near(config.COOLDOWN, 0, "cycles have no cooldown by default")
near(config.HOLD_DURATION, 1000, "one-second hold starts a cycle")
for _, example in ipairs({{1, 0.36}, {0.60, 0.28}, {0.30, 0.22}}) do
    local v = vehicle(example[1])
    local state = start(v)
    update(v, config.AUDIO.PREPARATION_DURATION)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, example[1], "blade adjustment removes no dirt")
    near(v.spec_AdvancedDamageSystem.airIntakeClogging, 0.65, "blade adjustment leaves air intake unchanged")
    update(v, 1000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, example[1], "spin-up removes no dirt")
    equal(v.dirtyCalls, 0, "spin-up raises no condition synchronization")
    update(v, 1000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging,
        example[1] - (example[1] - example[2]) * 0.65, "burst removes 65 percent of releasable dirt")
    near(v.spec_AdvancedDamageSystem.airIntakeClogging, 0.65 - 0.36 * 0.65,
        "air intake shares the same initial burst")
    equal(state.active, true, "tail remains active after burst")
    update(v, 3000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging,
        example[2] + (example[1] - example[2]) * 0.35 / 8, "quadratic flow has cubic remaining mass")
    update(v, 3000)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, example[2], "balance example")
    near(state.lastRemoved, example[1] - example[2], "actual removed dirt")
    equal(state.active, false, "cycle finishes")
    equal(state.completedCycles, 1, "completion recorded")
    near(state.cooldownRemaining, 0, "completion has no cooldown")
    near(v.spec_AdvancedDamageSystem.airIntakeClogging, 0.29, "air intake retains the same residual rule")
    near(state.lastAirIntakeRemoved, 0.36, "actual air-intake cleaning is recorded")
    equal(v.spec_AdvancedDamageSystem.consumables.airFilter.clogging, 0.72, "air filter unchanged")
    equal(v.spec_AdvancedDamageSystem.consumables.airFilter.permanentClogging, 0.30,
        "fan never removes permanent air-filter clogging")
    equal(v.dirt, 1, "body dirt unchanged")
    assert(v.dirtyCalls > 0, "existing consumable synchronization is raised")
    assert(M.startRadiatorFanReversal(v), "another cycle starts immediately after completion")
end

for _, clogging in ipairs({0, 0.10, 0.20}) do
    local v = vehicle(clogging, clogging)
    local started, reason = M.startRadiatorFanReversal(v)
    equal(started, true, "clean or lightly dirty vehicle can start")
    equal(reason, nil, "clean vehicle is not refused")
    local state = v.spec_AdvancedDamageSystem.radiatorFanReversal
    update(v, config.DURATION - 1)
    equal(state.active, true, "empty cycle runs for the full duration")
    update(v, 1)
    near(v.spec_AdvancedDamageSystem.radiatorClogging, clogging, "clean radiator never dirtied")
    near(v.spec_AdvancedDamageSystem.airIntakeClogging, clogging, "clean air intake never dirtied")
    near(state.lastRemoved, 0, "empty cycle invents no removed radiator dirt")
    near(state.lastAirIntakeRemoved, 0, "empty cycle invents no removed intake dirt")
    equal(v.dirtyCalls, 0, "empty cycle raises no physical synchronization")
    equal(state.completedCycles, 1, "empty cycle completes normally")
    assert(M.startRadiatorFanReversal(v), "empty cycle can immediately repeat")
end

-- Intake-only cleaning updates air supply and synchronization even when the
-- radiator has no removable dirt. The filter remains an independent limiter.
local intakeOnly = vehicle(0, 1)
intakeOnly.spec_AdvancedDamageSystem.consumables.airFilter.clogging = 0.1
intakeOnly.spec_AdvancedDamageSystem.consumables.airFilter.permanentClogging = 0.05
intakeOnly.spec_AdvancedDamageSystem.engineAirSupplyLevel = 0
start(intakeOnly)
update(intakeOnly, config.DURATION)
near(intakeOnly.spec_AdvancedDamageSystem.radiatorClogging, 0, "intake-only cycle preserves clean radiator")
near(intakeOnly.spec_AdvancedDamageSystem.airIntakeClogging, 0.36, "intake-only cycle removes exterior dirt")
near(intakeOnly.spec_AdvancedDamageSystem.engineAirSupplyLevel, 0.64, "air supply reflects the cleared intake immediately")
assert(intakeOnly.dirtyCalls > 0, "intake-only cleaning synchronizes physical state")
near(intakeOnly.spec_AdvancedDamageSystem.consumables.airFilter.clogging, 0.1, "intake-only cleaning leaves filter alone")

-- Drive wear/failure raises the residual floor as well as reducing flow.
local limited = vehicle(1)
limited.fanEffect = -0.5
start(limited)
update(limited, config.DURATION)
near(limited.spec_AdvancedDamageSystem.radiatorClogging, 0.74, "half speed also raises the radiator floor to 35 percent")
near(limited.spec_AdvancedDamageSystem.airIntakeClogging, 0.53, "air intake shares the increased floor")
near(limited.spec_AdvancedDamageSystem.radiatorFanReversal.lastRemoved, 0.26, "limited removal is recorded")
for _ = 1, 40 do
    start(limited)
    update(limited, config.DURATION)
end
near(limited.spec_AdvancedDamageSystem.radiatorClogging, 0.35, "repeated cycles cannot bypass the raised floor")
near(limited.spec_AdvancedDamageSystem.airIntakeClogging, 0.35, "intake converges to the same raised floor")
local weak = vehicle(0.5, 0.49)
weak.fanEffect = -0.99
start(weak)
update(weak, config.DURATION)
near(weak.spec_AdvancedDamageSystem.radiatorClogging, 0.499976, "near-zero efficiency approaches the 50 percent floor")
near(weak.spec_AdvancedDamageSystem.airIntakeClogging, 0.49, "an intake below the raised floor stays unchanged")

for _, dirt in ipairs({0, 1}) do
    local broken = vehicle(dirt, dirt)
    broken.fanEffect = -1
    local accepted, refusal = M.startRadiatorFanReversal(broken)
    equal(accepted, false, "fully failed drive cannot start even on a clean vehicle")
    equal(refusal, "fanBroken", "failed drive reports a specific reason")
    equal(broken.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "failed drive creates no cycle")
end
local failing = vehicle(1)
local failingState = start(failing)
update(failing, 3500)
local radiatorBefore = failing.spec_AdvancedDamageSystem.radiatorClogging
local intakeBefore = failing.spec_AdvancedDamageSystem.airIntakeClogging
failing.fanEffect = -1
update(failing, 1000)
equal(failingState.active, false, "full failure interrupts the active cycle")
near(failing.spec_AdvancedDamageSystem.radiatorClogging, radiatorBefore, "failure preserves previously removed radiator dirt")
near(failing.spec_AdvancedDamageSystem.airIntakeClogging, intakeBefore, "failure stops intake cleaning")

local degrading = vehicle(1)
start(degrading)
update(degrading, 3500)
degrading.fanEffect = -0.5
update(degrading, config.DURATION - 3500)
near(degrading.spec_AdvancedDamageSystem.radiatorClogging, 1 - 0.64 * 0.65 - 0.52 * 0.35 * 0.5,
    "a mid-cycle restriction raises the floor and reduces only subsequent cleaning")
local alreadyClean = vehicle(0.4, 0.4)
start(alreadyClean)
update(alreadyClean, 3500)
local cleanBefore = alreadyClean.spec_AdvancedDamageSystem.radiatorClogging
alreadyClean.fanEffect = -0.9
update(alreadyClean, config.DURATION - 3500)
near(alreadyClean.spec_AdvancedDamageSystem.radiatorClogging, cleanBefore,
    "a floor increase never returns previously removed dirt")
near(alreadyClean.spec_AdvancedDamageSystem.airIntakeClogging, cleanBefore,
    "a floor increase never dirties the intake")
limited.fanEffect = 0
start(limited)
update(limited, config.DURATION)
near(limited.spec_AdvancedDamageSystem.radiatorClogging, 0.23, "repair restores cleaning toward the healthy floor")

-- Optional positive configuration retains the existing cooldown semantics.
config.COOLDOWN = 60000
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
local partialIntake = v.spec_AdvancedDamageSystem.airIntakeClogging
update(v, 1000)
near(v.spec_AdvancedDamageSystem.radiatorClogging, partial, "stop aborts without further cleaning")
near(v.spec_AdvancedDamageSystem.airIntakeClogging, partialIntake, "stop aborts intake cleaning too")
started, reason = M.startRadiatorFanReversal(v)
equal(started, false, "stopping does not bypass cooldown")
equal(reason, "coolingDown", "cooldown reason")
update(v, 57999)
equal(M.startRadiatorFanReversal(v), false, "one millisecond of cooldown is respected")
update(v, 1)
assert(M.startRadiatorFanReversal(v))
update(v, config.DURATION)
assert(v.spec_AdvancedDamageSystem.radiatorClogging >= 0.20, "repeated cycles retain floor")
config.COOLDOWN = 0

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
for _, manuallyCleaned in ipairs({0.25, 0.10, 0}) do
    v = vehicle(1)
    start(v)
    update(v, config.AUDIO.PREPARATION_DURATION + 1500)
    v.spec_AdvancedDamageSystem.airIntakeClogging = manuallyCleaned
    update(v, config.DURATION)
    near(v.spec_AdvancedDamageSystem.airIntakeClogging, manuallyCleaned,
        "concurrent intake washing is not undone")
end

-- Repeated manual cycles agree between large and small simulation steps,
-- including the remainder after a cycle end and the cooldown.
local coarse = vehicle(1)
local fine = vehicle(1)
start(coarse); start(fine)
update(coarse, config.DURATION)
for _ = 1, config.DURATION / 250 do update(fine, 250) end
start(coarse); start(fine)
update(coarse, config.DURATION)
for _ = 1, config.DURATION / 250 do update(fine, 250) end
near(coarse.spec_AdvancedDamageSystem.radiatorClogging, 0.232, "two manual cycles")
near(coarse.spec_AdvancedDamageSystem.airIntakeClogging, 0.218, "two intake-cleaning cycles")
near(fine.spec_AdvancedDamageSystem.airIntakeClogging, coarse.spec_AdvancedDamageSystem.airIntakeClogging,
    "large and small steps agree on intake cleaning")
near(fine.spec_AdvancedDamageSystem.radiatorClogging, coarse.spec_AdvancedDamageSystem.radiatorClogging,
    "large and small steps agree")
for _, field in ipairs({"elapsed", "cooldownRemaining", "completedCycles", "lastAirIntakeRemoved"}) do
    near(fine.spec_AdvancedDamageSystem.radiatorFanReversal[field],
        coarse.spec_AdvancedDamageSystem.radiatorFanReversal[field], field .. " retains remainder")
end

-- Partitioning across the spin-up/burst/tail boundaries must not change mass.
for _, elapsed in ipairs({1499, 1500, 1501, 2499, 2500, 2501, 3499, 3500, 3501, 6500, 9499, 9500}) do
    coarse, fine = vehicle(1), vehicle(1)
    start(coarse); start(fine)
    update(coarse, elapsed)
    for _ = 1, math.floor(elapsed / 37) do update(fine, 37) end
    update(fine, elapsed % 37)
    near(fine.spec_AdvancedDamageSystem.radiatorClogging, coarse.spec_AdvancedDamageSystem.radiatorClogging,
        "flow integration is independent of step at " .. elapsed)
    near(fine.spec_AdvancedDamageSystem.airIntakeClogging, coarse.spec_AdvancedDamageSystem.airIntakeClogging,
        "intake flow integration is independent of step at " .. elapsed)
end

-- The automatic schedule counts running time and uses the same cleaning cycle.
local automatic = vehicle(1)
local autoSpec = automatic.spec_AdvancedDamageSystem
local interval = 5 * 60000
equal(autoSpec.radiatorFanAutoIntervalMinutes, 0, "automatic blow-out is off by default")
M.updateRadiatorFanAutoCycle(automatic, interval)
equal(autoSpec.radiatorFanReversal, nil, "default does not start a cycle")
for _, invalid in ipairs({-5, 3, 5.5, 65}) do
    equal(M.setRadiatorFanAutoInterval(automatic, invalid), false, "unsupported choice is refused")
end
automatic.installed = false
equal(M.setRadiatorFanAutoInterval(automatic, 5), false, "settings require an installed fan")
automatic.installed, automatic.running = true, false
assert(M.setRadiatorFanAutoInterval(automatic, 5), "settings can be changed with the engine off")
equal(automatic.dirtyCalls, 1, "interval change is synchronized")
M.updateRadiatorFanAutoCycle(automatic, interval)
equal(autoSpec.radiatorFanReversal, nil, "parked time cannot trigger a cycle")
automatic.running = true
M.updateRadiatorFanAutoCycle(automatic, interval - 1)
equal(autoSpec.radiatorFanReversal, nil, "cycle waits for the full interval")
automatic.servicing = true
M.updateRadiatorFanAutoCycle(automatic, interval)
equal(autoSpec.radiatorFanReversal, nil, "servicing pauses the schedule")
automatic.servicing = false
M.updateRadiatorFanAutoCycle(automatic, 1)
equal(autoSpec.radiatorFanReversal.active, true, "automatic cycle starts at the interval")
update(automatic, config.DURATION)
near(autoSpec.radiatorClogging, 0.36, "automatic cycle uses the standard cleaning balance")
M.updateRadiatorFanAutoCycle(automatic, interval - 1)
equal(autoSpec.radiatorFanReversal.active, false, "automatic cycle waits between starts")
M.updateRadiatorFanAutoCycle(automatic, 1)
equal(autoSpec.radiatorFanReversal.active, true, "automatic cycle repeats")
update(automatic, config.DURATION)
assert(M.setRadiatorFanAutoInterval(automatic, 0))
M.updateRadiatorFanAutoCycle(automatic, interval)
equal(autoSpec.radiatorFanReversal.active, false, "turning off prevents further starts")

-- Persistence and both network sync paths retain the selected interval.
assert(M.setRadiatorFanAutoInterval(automatic, 60))
local stored = {}
local xml = {
    setValue = function(_, key, value) stored[key] = value end,
    getValue = function(_, key, default) if stored[key] ~= nil then return stored[key] end return default end
}
local restored = vehicle(0)
local restoredSpec = restored.spec_AdvancedDamageSystem
M.saveState(automatic, xml, "vehicle.ads")
M.loadState(restored, xml, "vehicle.ads")
equal(restoredSpec.radiatorFanAutoIntervalMinutes, 60, "save/load retains the interval")
stored["vehicle.ads#radiatorFanAutoIntervalMinutes"] = nil
M.loadState(restored, xml, "vehicle.ads")
equal(restoredSpec.radiatorFanAutoIntervalMinutes, 0, "legacy save defaults to off")

local function writer(kind)
    return function(stream, value)
        stream[#stream + 1] = {kind, value}
        return value
    end
end
local function reader(kind)
    return function(stream)
        stream.cursor = (stream.cursor or 0) + 1
        local entry = stream[stream.cursor]
        equal(entry[1], kind, "stream field type")
        return entry[2]
    end
end
streamWriteFloat32, streamReadFloat32 = writer("float"), reader("float")
streamWriteUInt8, streamReadUInt8 = writer("byte"), reader("byte")
streamWriteBool, streamReadBool = writer("bool"), reader("bool")
bitAND = function(mask, flag) return mask == flag and flag or 0 end
restored.isServer = false
local initialStream = {}
M.writeStream(automatic, initialStream)
M.readStream(restored, initialStream)
equal(restoredSpec.radiatorFanAutoIntervalMinutes, 60, "joining client receives the interval")
assert(M.setRadiatorFanAutoInterval(automatic, 15))
local updateStream = {}
M.writeUpdateStream(automatic, updateStream, autoSpec.adsDirtyFlag_consumables)
M.readUpdateStream(restored, updateStream)
equal(restoredSpec.radiatorFanAutoIntervalMinutes, 15, "connected client receives the updated interval")
M.updateRadiatorFanAutoCycle(restored, interval * 3)
equal(restoredSpec.radiatorFanReversal, nil, "client does not run a second cycle")

local converted = vehicle(0.5)
assert(M.setRadiatorFanAutoInterval(converted, 15))
assert(M.startRadiatorFanReversal(converted))
M.removeRadiatorFanReversal(converted)
equal(converted.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "standard drive retires the running cycle")
local resetStream = {}
M.writeUpdateStream(converted, resetStream, converted.spec_AdvancedDamageSystem.adsDirtyFlag_consumables)
M.readUpdateStream(restored, resetStream)
equal(restoredSpec.radiatorFanAutoIntervalMinutes, 0, "client loses the old fan schedule")

-- Only a valid request from the owning farm can change the server's interval.
Class = function(event) return {__index = event} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
NetworkUtil = {writeNodeObject = writer("vehicle"), readNodeObject = reader("vehicle")}
g_currentMission = {userManager = {getUserIdByConnection = function(_, connection) return connection.farmId end}}
g_farmManager = {getFarmByUserId = function(_, farmId) return {farmId = farmId} end}
automatic.getOwnerFarmId = function() return 1 end
automatic.getIsSynchronized = function() return true end
dofile("scripts/events/ADS_RadiatorFanReversalEvent.lua")
local settingsEvent = ADS_RadiatorFanSettingsEvent
local function request(farmId, minutes, fromServer)
    local stream = {}
    settingsEvent.new(automatic, minutes):writeStream(stream)
    settingsEvent.emptyNew():readStream(stream, {farmId = farmId, getIsServer = function() return fromServer end})
end
request(2, 10, false)
request(1, 8, false)
request(1, 10, true)
equal(autoSpec.radiatorFanAutoIntervalMinutes, 15, "unpermitted requests leave the interval unchanged")
request(1, 10, false)
equal(autoSpec.radiatorFanAutoIntervalMinutes, 10, "owner's valid request changes the server interval")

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
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "console auto argument does not start a cycle")
commands:reverseFan()
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal.active, true, "default command starts a cycle")
commands:reverseFan("stop")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal.active, false, "console stops the cycle")
M.initializeState(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal, nil, "vehicle initialization clears session test state")
print("ADS radiator fan reversal tests passed")
