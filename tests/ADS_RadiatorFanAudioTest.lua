-- Full-cycle fan audio and derived interruption/late-observer clips follow server time.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(v, a, b) return math.min(math.max(v, a), b) end
AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Audio.lua")
for _, phase in ipairs({"Cycle", "Start", "Middle", "End"}) do
    local definition = ADS_Audio.getDefinition("vehicle.radiatorFan" .. phase)
    equal(definition.xmlKey, "radiatorFan" .. phase, "sample registry matches XML")
    equal(definition.scope, "vehicle", "fan samples use spatial vehicle audio")
end
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables
local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO
local actions = {}
local function record(action, id, options)
    actions[#actions + 1] = {action = action, id = id, time = g_time, options = options}
    return true
end
ADS_Audio = {
    play = function(_, id) return record("play", id) end,
    stop = function(_, id) return record("stop", id) end,
    resetLoop = function(_, id) return record("reset", id) end,
    updateLoop = function(_, id, options) return record("loop", id, options) end
}
ADS_VehicleProfile = {getRadiatorFanDustEmitters = function() return {} end}
local function vehicle()
    g_time, actions = 0, {}
    local v = {isClient = true, running = true, spec_AdvancedDamageSystem = {radiatorClogging = 0.8}}
    function v:getIsMotorStarted() return self.running end
    function v:getIsADSExcluded() return self.excluded == true end
    function v:raiseActive() end
    return v
end
local function count(action, phase)
    local total = 0
    for _, entry in ipairs(actions) do
        if entry.action == action and entry.id == "vehicle.radiatorFan" .. phase then total = total + 1 end
    end
    return total
end
local function receive(v, status, remaining, elapsed)
    M.receiveRadiatorFanPresentation(v, status, remaining, elapsed, 0)
end

local v = vehicle()
receive(v, "ACTIVE", 8000, 0)
equal(count("play", "Cycle"), 1, "complete recording begins immediately")
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "sound works without mapped grilles or dust")
g_time = 500
receive(v, "ACTIVE", 7500, 500)
equal(count("play", "Cycle"), 1, "snapshot does not restart the recording")
g_time = config.START_DURATION
M.updateRadiatorFanAudio(v)
equal(count("loop", "Middle"), 0, "normal playback needs no splice after acceleration")
g_time = 5500
M.updateRadiatorFanAudio(v)
equal(count("play", "Cycle"), 1, "steady section stays in the original recording")
g_time = 6600
M.updateRadiatorFanAudio(v)
equal(count("play", "End"), 0, "recorded deceleration needs no separate tail")
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio.phase, "cycle", "one recording covers every phase")
g_time = 7000
receive(v, "ACTIVE", 1000, 7000)
g_time = 8000
receive(v, "STOP", 0, 8000)
equal(count("play", "End"), 0, "natural completion never adds a second deceleration")
M.updateRadiatorFanAudio(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "completed recording releases runtime state")
equal(v.spec_AdvancedDamageSystem.radiatorClogging, 0.8, "sound never changes physical state")

for _, reason in ipairs({"stop", "engine"}) do
    v = vehicle()
    receive(v, "ACTIVE", 8000, 0)
    g_time = 600
    if reason == "stop" then receive(v, "STOP", 0, 600)
    else v.running = false; M.updateRadiatorFanAudio(v) end
    equal(count("play", "End"), 1, reason .. " switches immediately to the ending")
    equal(count("loop", "Middle"), 0, reason .. " cannot start the middle afterward")
    g_time = 1000
    M.updateRadiatorFanAudio(v)
    equal(count("play", "End"), 1, reason .. " does not replay the tail")
    g_time = 600 + config.END_DURATION
    M.updateRadiatorFanAudio(v)
    equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, reason .. " releases stopped audio")
end

-- An engine stop during the recording's own slowdown must not replay the tail.
v = vehicle()
receive(v, "ACTIVE", 8000, 0)
g_time = 6800
v.running = false
M.updateRadiatorFanAudio(v)
equal(count("play", "End"), 0, "recorded tail continues through a late engine stop")
g_time = 8000
M.updateRadiatorFanAudio(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "recorded tail completes on schedule")

v = vehicle()
receive(v, "ACTIVE", 8000, 0)
g_time = 8000
M.updateRadiatorFanAudio(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "missing stop packet releases the full recording")
equal(count("play", "Cycle"), 1, "missing packets cannot cause a replay")
equal(count("play", "End"), 0, "missing packets cannot add a duplicate tail")

-- Missing packets time out, while late observers skip the already passed rise.
v = vehicle()
receive(v, "ACTIVE", 7000, 1000)
equal(count("play", "Start"), 0, "late observer skips start")
equal(count("loop", "Middle"), 1, "late observer joins loop")
g_time = 500
receive(v, "ACTIVE", 6500, 1500)
equal(count("loop", "Middle"), 1, "late observer snapshot does not restart loop")
g_time = 7000
M.updateRadiatorFanAudio(v)
equal(count("play", "End"), 1, "missing stop packet cannot leave middle running")
g_time = 7000 + config.END_DURATION
M.updateRadiatorFanAudio(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "missing stop still releases audio")

for _, reason in ipairs({"disabled", "excluded", "deleted"}) do
    v = vehicle()
    receive(v, "ACTIVE", 8000, 0)
    if reason == "disabled" then config.ENABLED = false; M.updateRadiatorFanAudio(v); config.ENABLED = true
    elseif reason == "excluded" then v.excluded = true; M.updateRadiatorFanAudio(v)
    else M.releaseRadiatorFanAudio(v) end
    equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, reason .. " immediately releases audio")
    equal(count("play", "End"), 0, reason .. " does not play a new sound while releasing")
    local previous = #actions
    M.releaseRadiatorFanAudio(v)
    equal(#actions, previous, "release remains idempotent")
end
v = vehicle()
v.isClient = false
receive(v, "ACTIVE", 8000, 0)
equal(#actions, 0, "dedicated server never plays audio")
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "dedicated server allocates no audio state")
print("ADS radiator fan audio tests passed")
