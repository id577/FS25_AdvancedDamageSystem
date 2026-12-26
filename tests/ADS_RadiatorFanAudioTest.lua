-- Preparation and stock loop integration: phase order, RPM envelope and cleanup.
local function equal(a, b, message) assert(a == b, message .. ": " .. tostring(a)) end
local function near(a, b, message) assert(math.abs(a - b) < 0.000001, message .. ": " .. tostring(a)) end
math.clamp = function(v, a, b) return math.min(math.max(v, a), b) end
AdvancedDamageSystem = {}
g_currentModDirectory = ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Audio.lua")
local definition = ADS_Audio.getDefinition("vehicle.radiatorFan")
equal(definition.xmlKey, "radiatorFan", "stock sample registry matches XML")
equal(definition.scope, "vehicle", "fan audio is spatial")
equal(ADS_Audio.getDefinition("vehicle.radiatorFanPreparation").xmlKey, "radiatorFanPreparation",
    "preparation registry matches XML")
for _, phase in ipairs({"Cycle", "Start", "Middle", "End"}) do
    equal(ADS_Audio.getDefinition("vehicle.radiatorFan" .. phase), nil, "old recordings are not loaded")
end
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables
local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO
-- Live fan rotation stub: the thermal model owns the real value.
ADS_Thermal = {getCoolingFanSpeed = function(v)
    if v.fanSpeed ~= nil then return v.running and v.fanSpeed or 0 end
    return v.running and (0.30 + 0.35 * v.rpm) or 0
end, getCoolingFanDriveLimit = function(v) return v.fanLimit or 1 end}
-- The reversal sections below cover the lone layer; the continuous fan
-- sound and its hand-over are checked at the end.
config.NORMAL_ENABLED = false
local preparation = config.PREPARATION_DURATION
local duration = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DURATION
local plays, stops, preparationPlays = 0, 0, 0
AudioGroup = {VEHICLE = 1}
loadXMLFile = function(_, filename)
    equal(filename, "sounds/ads_sounds.xml", "ADS sound definition is used")
    return 1
end
local xmlVolumeScale
getXMLFloat = function(_, key)
    if key == "sounds.radiatorFan#volumeScale" or key == "sounds.radiatorFanPreparation#volumeScale" then
        return xmlVolumeScale
    end
end
delete = function() end
g_soundManager = {
    loadSampleFromXML = function(_, _, _, _, _, _, _, _, _, owner)
        local initialGain = (xmlVolumeScale or 1) * (owner ~= nil and owner.soundVolumeFactor or 1)
        return {volumeScale = initialGain, initialGain = initialGain, loops = 1, playing = false,
            inheritedSoundXml = owner ~= nil and owner.externalSoundsFile or nil, modifierTargetObject = owner}
    end,
    getIsSamplePlaying = function(_, s) return s.playing end,
    playSample = function(_, s)
        if s.preparation then preparationPlays = preparationPlays + 1 else plays = plays + 1 end
        s.playing = true
    end,
    stopSample = function(_, s) stops = stops + 1; s.playing = false end,
    setSamplePitchOffset = function(_, s, value) s.pitchOffset = value end,
    setSampleVolumeOffset = function(_, s, value) s.volumeOffset = value end
}
-- The real loader inherits very different gains from these two stock tractors.
-- Also cover zero gain without dividing by the model factor or changing its mix.
for _, factor in ipairs({0.2, 0.9, 0}) do
    for _, xmlGain in ipairs({false, 1.25}) do
        xmlVolumeScale = xmlGain or nil
        local expectedGain = xmlGain or 1
        local soundXml = {handle = 123}
        local owner = {isClient = true, soundVolumeFactor = factor, externalSoundsFile = soundXml,
            spec_AdvancedDamageSystem = {}}
        local loaded = ADS_Audio.loadVehicleSamples(owner)
        near(loaded.radiatorFan.volumeScale, expectedGain, "fan keeps its own gain on every model")
        near(loaded.radiatorFanPreparation.volumeScale, expectedGain, "preparation keeps its own gain on every model")
        near(loaded.radiatorFan.initialGain, expectedGain, "fan is model independent from source creation")
        near(loaded.radiatorFanPreparation.initialGain, expectedGain, "preparation is normalized before source creation")
        equal(loaded.radiatorFan.inheritedSoundXml, nil, "fan cannot inherit model sound overrides")
        equal(loaded.radiatorFanPreparation.inheritedSoundXml, nil, "preparation cannot inherit model sound overrides")
        near(loaded.starterCranking.volumeScale, expectedGain * factor, "other sounds keep the model mix")
        equal(loaded.starterCranking.inheritedSoundXml, soundXml, "other sounds retain vehicle definitions")
        equal(loaded.radiatorFan.modifierTargetObject, owner, "fan retains vehicle cabin context")
        equal(loaded.radiatorFanPreparation.modifierTargetObject, owner, "preparation retains runtime ownership")
        ADS_Audio.updateLoop(owner, "vehicle.radiatorFan", {volumeScale = config.VOLUME_SCALE})
        near(loaded.radiatorFan.volumeScale, expectedGain * config.VOLUME_SCALE, "configured boost is model independent")
        ADS_Audio.resetLoop(owner, "vehicle.radiatorFan")
        near(loaded.radiatorFan.volumeScale, expectedGain, "cleanup restores independent gain")
        near(owner.soundVolumeFactor, factor, "vehicle mix is never mutated")
        equal(owner.externalSoundsFile, soundXml, "vehicle sound XML is never mutated")
    end
end
xmlVolumeScale = nil
ADS_VehicleProfile = {getRadiatorFanDustEmitters = function() return {} end}
local function vehicle()
    g_time, plays, stops, preparationPlays = 0, 0, 0, 0
    local sample = {volumeScale = 1, loops = 1, playing = false}
    local intro = {volumeScale = 1, loops = 1, playing = false, preparation = true}
    local v = {isClient = true, running = true, rpm = 0.4,
        spec_AdvancedDamageSystem = {radiatorClogging = 0.8, samples = {radiatorFan = sample, radiatorFanPreparation = intro}}}
    function v:getIsMotorStarted() return self.running end
    function v:getMotorRpmPercentage() return self.rpm end
    function v:getIsADSExcluded() return self.excluded == true end
    function v:raiseActive() end
    return v, sample, intro
end
local function receive(v, status, remaining, elapsed)
    M.receiveRadiatorFanPresentation(v, status, remaining, elapsed, 0)
end

local v, sample, intro = vehicle()
v.spec_AdvancedDamageSystem.radiatorClogging = 0
receive(v, "ACTIVE", duration, 0)
local state = v.spec_AdvancedDamageSystem.radiatorFanAudio
equal(preparationPlays, 1, "blade adjustment starts once before the fan")
equal(intro.loops, 1, "preparation never loops")
near(intro.volumeScale, config.VOLUME_SCALE, "preparation uses configured gain")
equal(plays, 0, "fan waits for preparation")
equal(state.phase, "preparing", "cycle starts with blade adjustment")
g_time = 100
receive(v, "ACTIVE", duration - 100, 100)
equal(preparationPlays, 1, "snapshot does not replay preparation")
g_time = preparation - 1
M.updateRadiatorFanAudio(v)
equal(plays, 0, "fan remains silent for the entire preparation")
g_time = preparation
M.updateRadiatorFanAudio(v)
equal(intro.playing, false, "blade adjustment ends before acceleration")
equal(plays, 1, "one stock loop starts")
equal(sample.loops, 0, "sample loops continuously")
equal(state.phase, "accelerating", "fan begins accelerating")
local initialSpeed = state.speed
assert(initialSpeed > 0 and initialSpeed < 1, "running fan begins above zero RPM")
near(sample.volumeScale, 0, "extra layer enters without a click over native audio")
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "audio is independent of dust")
g_time = preparation + 100
M.updateRadiatorFanAudio(v)
assert(state.speed > initialSpeed and state.speed < 1, "fan accelerates progressively")
assert(sample.volumeScale > 0 and sample.volumeScale < config.VOLUME_SCALE, "airflow grows")
g_time = preparation + config.ACCELERATION_DURATION
M.updateRadiatorFanAudio(v)
equal(state.phase, "full", "rapid acceleration reaches full power")
near(state.speed, 1, "full fan speed")
near(sample.pitchOffset, config.PITCH_MAX - 1, "native pitch offset follows RPM")
near(sample.volumeScale, config.VOLUME_SCALE, "full airflow volume")
g_time = preparation + 5500
receive(v, "ACTIVE", 2500, preparation + 5500)
equal(plays, 1, "steady operation and snapshots never restart the loop")
near(state.speed, 1, "full power remains steady")
g_time = preparation + 7000
M.updateRadiatorFanAudio(v)
equal(state.phase, "decelerating", "last phase slows down")
assert(state.speed < 1 and state.speed > initialSpeed, "fan returns towards working RPM")
assert(sample.volumeScale > 0 and sample.volumeScale < config.VOLUME_SCALE, "boost fades into native audio")
g_time = preparation + 7250
v.rpm = 0.2
M.updateRadiatorFanAudio(v)
local slower = state.speed
v.rpm = 1
M.updateRadiatorFanAudio(v)
assert(state.speed > slower, "return RPM follows live engine RPM")
g_time = preparation + 7900
M.updateRadiatorFanAudio(v)
assert(state.speed > 0.5, "running fan does not slow to zero")
equal(plays, 1, "slowdown uses the same loop")
g_time = duration
receive(v, "STOP", 0, duration)
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "completion releases state")
equal(sample.playing, false, "temporary layer stops after fading")
equal(sample.loops, 1, "cleanup restores sample loops")
near(sample.volumeScale, 1, "cleanup restores volume")
near(sample.pitchOffset, 0, "cleanup restores pitch")
near(v.spec_AdvancedDamageSystem.radiatorClogging, 0, "full audio cycle works on a clean vehicle without changing its dirt")

for _, reason in ipairs({"stop", "engine"}) do
    for _, stopTime in ipairs({200, 2000, 7200}) do
        v, sample = vehicle()
        receive(v, "ACTIVE", duration, 0)
        g_time = preparation + stopTime
        M.updateRadiatorFanAudio(v)
        state = v.spec_AdvancedDamageSystem.radiatorFanAudio
        local beforeSpeed, beforeVolume = state.speed, sample.volumeScale
        if reason == "engine" then v.running = false; M.updateRadiatorFanAudio(v)
        else receive(v, "STOP", 0, g_time) end
        near(state.speed, beforeSpeed, "interruption never jumps back to full RPM")
        near(sample.volumeScale, beforeVolume, "interruption preserves current loudness")
        local finishTime = math.min(g_time + config.END_DURATION, duration)
        g_time = (g_time + finishTime) / 2
        M.updateRadiatorFanAudio(v)
        assert(state.speed < beforeSpeed and sample.volumeScale < beforeVolume, "interruption fades continuously")
        receive(v, "ACTIVE", duration - g_time, g_time)
        equal(state.finished, true, "stale snapshot cannot undo interruption")
        equal(plays, 1, "no replay on interruption")
        g_time = finishTime
        M.updateRadiatorFanAudio(v)
        equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "interruption releases state")
        equal(sample.playing, false, "interrupted sound stops after fading")
    end
end

for _, reason in ipairs({"stop", "engine"}) do
    v, sample, intro = vehicle()
    receive(v, "ACTIVE", duration, 0)
    g_time = preparation - 1
    if reason == "engine" then v.running = false; M.updateRadiatorFanAudio(v)
    else receive(v, "STOP", 0, g_time) end
    equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "interrupted preparation releases state")
    equal(intro.playing, false, "interrupted preparation stops its recording")
    equal(plays, 0, "interrupted preparation never starts the fan")
end

v, sample = vehicle()
receive(v, "ACTIVE", duration - 750, 750)
equal(preparationPlays, 0, "late observer never replays blade adjustment")
equal(plays, 0, "late observer waits for the rest of preparation")
g_time = preparation - 750
M.updateRadiatorFanAudio(v)
equal(plays, 1, "late observer joins acceleration at the original deadline")
M.releaseRadiatorFanAudio(v)

v, sample = vehicle()
receive(v, "ACTIVE", 6500, preparation + 1500)
state = v.spec_AdvancedDamageSystem.radiatorFanAudio
equal(state.phase, "full", "late observer skips already completed acceleration")
g_time = 500
receive(v, "ACTIVE", 6000, preparation + 2000)
equal(plays, 1, "late observer snapshots do not restart audio")
g_time = 6500
M.updateRadiatorFanAudio(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "missing stop packet cannot leave sound running")
v, sample = vehicle()
receive(v, "ACTIVE", 500, preparation + 7500)
state = v.spec_AdvancedDamageSystem.radiatorFanAudio
equal(state.phase, "decelerating", "late observer joins current slowdown")
assert(state.speed < 1 and sample.volumeScale < config.VOLUME_SCALE, "late tail never emits a full-power burst")
M.releaseRadiatorFanAudio(v)

-- A zero-cooldown restart must not inherit an aborted cycle's audio fade.
v, sample = vehicle()
receive(v, "ACTIVE", duration, 0)
g_time = preparation + 2000
M.updateRadiatorFanAudio(v)
receive(v, "STOP", 0, g_time)
local previousState = v.spec_AdvancedDamageSystem.radiatorFanAudio
equal(previousState.finished, true, "old cycle is still fading")
receive(v, "ACTIVE", duration, 0)
state = v.spec_AdvancedDamageSystem.radiatorFanAudio
assert(state ~= previousState, "immediate restart creates a fresh audio cycle")
equal(state.phase, "preparing", "immediate restart begins with preparation")
equal(preparationPlays, 2, "new cycle plays its own blade adjustment")
equal(sample.playing, false, "old fan fade stops before the new preparation")
g_time = g_time + preparation + config.ACCELERATION_DURATION
M.updateRadiatorFanAudio(v)
equal(state.phase, "full", "new fan reaches full power on its own timeline")
M.releaseRadiatorFanAudio(v)

for _, reason in ipairs({"disabled", "excluded", "deleted"}) do
    v, sample = vehicle()
    receive(v, "ACTIVE", duration, 0)
    g_time = preparation + config.ACCELERATION_DURATION
    M.updateRadiatorFanAudio(v)
    if reason == "disabled" then config.ENABLED = false; M.updateRadiatorFanAudio(v); config.ENABLED = true
    elseif reason == "excluded" then v.excluded = true; M.updateRadiatorFanAudio(v)
    else M.releaseRadiatorFanAudio(v) end
    equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, reason .. " releases audio")
    equal(sample.playing, false, reason .. " stops playback")
    local previous = stops
    M.releaseRadiatorFanAudio(v)
    equal(stops, previous, "release is idempotent")
end
v, sample = vehicle()
v.isClient = false
receive(v, "ACTIVE", duration, 0)
equal(plays, 0, "dedicated server never plays audio")
equal(preparationPlays, 0, "dedicated server never plays preparation")
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "dedicated server allocates no audio")

-- A damaged drive caps every reversal phase, including a changing restriction.
v, sample = vehicle()
v.fanLimit = 0.4
receive(v, "ACTIVE", duration, 0)
g_time = preparation
M.updateRadiatorFanAudio(v)
assert(v.spec_AdvancedDamageSystem.radiatorFanAudio.speed <= 0.4, "initial rotation cannot exceed the limit")
g_time = preparation + config.ACCELERATION_DURATION
M.updateRadiatorFanAudio(v)
state = v.spec_AdvancedDamageSystem.radiatorFanAudio
near(state.speed, 0.4, "reversal accelerates only to the available speed")
near(sample.volumeScale, config.VOLUME_SCALE * 0.4 ^ config.NORMAL_VOLUME_EXPONENT,
    "limited reversal has the corresponding airflow volume")
v.fanLimit = 0.2
M.updateRadiatorFanAudio(v)
near(state.speed, 0.2, "worsening drive immediately restricts reversal speed")
g_time = duration - config.END_DURATION / 2
M.updateRadiatorFanAudio(v)
assert(state.speed <= 0.2, "deceleration cannot exceed the drive limit")
v.fanLimit = 0
M.updateRadiatorFanAudio(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "full failure releases reversal audio")
equal(sample.playing, false, "failed fan stops playing")
v, sample = vehicle()
v.fanLimit = 0
receive(v, "ACTIVE", duration, 0)
equal(preparationPlays, 0, "full failure cannot play preparation from a stale active packet")

-- Continuous cooling fan: loudness follows rotation, full speed matches the
-- reversal peak, and the reversal hands the loop back without a restart.
config.NORMAL_ENABLED = true
v, sample = vehicle()
v.fanSpeed = 1
for _ = 1, 300 do M.updateCoolingFanAudio(v, 100) end
equal(sample.playing, true, "continuous fan plays while the engine runs")
equal(sample.loops, 0, "continuous fan loops")
near(sample.volumeScale, config.VOLUME_SCALE, "full fan reaches the reversal loudness")
near(sample.pitchOffset, config.PITCH_MAX - 1, "full fan reaches the reversal pitch")
v.fanSpeed = 0.12
for _ = 1, 300 do M.updateCoolingFanAudio(v, 100) end
near(sample.volumeScale, config.VOLUME_SCALE * 0.12 ^ config.NORMAL_VOLUME_EXPONENT,
    "slipping clutch follows the configured volume curve")
local slowSpeed = v.spec_AdvancedDamageSystem.coolingFanAudio.speed
receive(v, "ACTIVE", duration, 0)
state = v.spec_AdvancedDamageSystem.radiatorFanAudio
near(state.startSpeed, slowSpeed, "reversal starts from the live fan speed")
g_time = preparation + config.ACCELERATION_DURATION
M.updateRadiatorFanAudio(v)
M.updateCoolingFanAudio(v, 100)
near(sample.volumeScale, config.VOLUME_SCALE, "reversal peak keeps its loudness")
local playsBefore = plays
g_time = duration - 1
M.updateRadiatorFanAudio(v)
M.updateCoolingFanAudio(v, 100)
g_time = duration
M.updateRadiatorFanAudio(v)
equal(v.spec_AdvancedDamageSystem.radiatorFanAudio, nil, "reversal releases its state")
equal(sample.playing, true, "hand-over keeps the loop playing")
M.updateCoolingFanAudio(v, 100)
equal(plays, playsBefore, "hand-over never restarts the loop")
assert(math.abs(sample.volumeScale - config.VOLUME_SCALE * 0.12 ^ config.NORMAL_VOLUME_EXPONENT) < 0.00001,
    "hand-over preserves the final millisecond of smooth spin-down")
v.running = false
for _ = 1, 300 do M.updateCoolingFanAudio(v, 100) end
equal(v.spec_AdvancedDamageSystem.coolingFanAudio, nil, "engine stop spins the fan down and releases it")
equal(sample.playing, false, "stopped fan is silent")
v, sample = vehicle()
v.isClient = false
v.fanSpeed = 1
M.updateCoolingFanAudio(v, 100)
equal(plays, 0, "dedicated server never plays the continuous fan")
print("ADS radiator fan audio tests passed")
