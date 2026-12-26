-- Effect state, actions and driver-only starter requests; uses the real event.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
Event = { new = function(meta) return setmetatable({}, meta) end }
function Class(class) return { __index = class } end
function InitEventClass() end
function streamWriteString() end
function streamReadString() end
function streamWriteFloat32() end
function streamReadFloat32() end
function streamWriteInt32() end
function streamReadInt32() end
dofile("scripts/ADS_Utils.lua")

local server = { getIsServer = function() return true end }
local owner = { getIsServer = function() return false end }
local foreign = { getIsServer = function() return false end }
local trace, runtime = {}, nil
local function record(action) trace[#trace + 1] = action end
g_currentMission = {
    userManager = {
        getUserIdByConnection = function(_, connection) return connection == owner and 1 or 2 end,
        getUserByUserId = function() return nil end
    },
    showBlinkingWarning = function(_, key, duration) record("warning:" .. key .. ":" .. duration) end
}
g_farmManager = { getFarmByUserId = function(_, id) return { farmId = id == 1 and 10 or 20 } end }
local motor = { setGear = function(_, gear, noEventSend) record("gear:" .. gear .. ":" .. tostring(noEventSend)) end }
local vehicle = {
    isServer = true, spec_AdvancedDamageSystem = { startButtonHeld = true },
    spec_enterable = {controllerUserId = 1},
    getIsControlled = function() return true end,
    getIsSynchronized = function() return true end,
    getIsADSExcluded = function() return false end,
    getOwnerFarmId = function() return 10 end,
    getIsActiveForInput = function() return true end,
    getMotor = function() return motor end,
    stopMotor = function() record("stop") end,
    startMotor = function(_, noEventSend) record("start:" .. tostring(noEventSend)) end,
    getCruiseControlState = function() return 2 end,
    setCruiseControlState = function(_, state, noEventSend) record("cruise:" .. state .. ":" .. tostring(noEventSend)) end
}
AdvancedDamageSystem = { getWarningMessagesEnabled = function() return true end }
ADS_VehiclePerformance = {
    getEffectRuntime = function() return runtime end,
    beginStarterAttempt = function() record("attempt"); return true end
}
ADS_Factors = { recordEvent = function(_, id, value) record(id .. ":" .. value) end }
ADS_Audio = {
    play = function(_, id) record("sound:" .. id) end,
    playRandom = function(_, id) record("random:" .. id) end
}
g_i18n = { getText = function(_, key) return key end }
local broadcasts = {}
g_server = {
    broadcastEvent = function(_, event, _, excluded, relevant)
        broadcasts[#broadcasts + 1] = { effectId = event.effectId, status = event.status,
            timer = event.timer, extraInt = event.extraInt, extraFloat = event.extraFloat,
            excludesOwner = excluded == owner, correctVehicle = relevant == vehicle }
    end
}
dofile("scripts/events/ADS_EffectSyncEvent.lua")

local effects = {
    ENGINE_STALLS_CHANCE = "STALLED", ENGINE_HARD_START_MODIFIER = "CRANKING",
    ENGINE_FAILURE = "FAILED", BREAKDOWN_SOUND = "vehicle.sound",
    STARTER_ENGAGEMENT_FAILURE_EFFECT = "ATTEMPT", PTO_AUTO_DISENGAGE_CHANCE = "FAILED",
    PTO_FAILED = "FAILED", GEAR_SHIFT_FAILURE_CHANCE = "FAILED", GEAR_REJECTION_CHANCE = "REJECTED",
    LIGHTS_FLICKER_CHANCE = "FLICKERING", ENGINE_HESITATION_CHANCE = "CHOKING",
    DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT = "INTERRUPTING",
    FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT = "INTERRUPTING", UNKNOWN_EFFECT = "UNKNOWN"
}
local results = {}
for id, status in pairs(effects) do
    for _, connection in ipairs({ server, owner, foreign }) do
        for _, hasRuntime in ipairs({ true, false }) do
            trace, broadcasts = {}, {}
            runtime = hasRuntime and { status = "OLD", timer = 99, maskBackup = 8 } or nil
            motor.gearChangeTimer, motor.autoGearChangeTimer = nil, nil
            ADS_EffectSyncEvent.new(vehicle, id, status, 250, 4, 0.5):run(connection)
            if connection == foreign then
                equal(#trace, 0, "non-driver requests have no actions")
                equal(#broadcasts, 0, "non-driver requests are not relayed")
                if runtime ~= nil then equal(runtime.status, "OLD", "non-driver runtime unchanged") end
            end
            results[#results + 1] = { id = id, server = connection == server, owner = connection == owner,
                hasRuntime = hasRuntime, runtime = runtime, actions = trace, broadcasts = broadcasts,
                gearTimer = motor.gearChangeTimer, autoTimer = motor.autoGearChangeTimer }
        end
    end
end
equal(#results, 84, "effect policy case count")
trace, broadcasts = {}, {}
runtime = {status = "IDLE", timer = 0}
vehicle.spec_enterable.controllerUserId = 2
vehicle.getCanMotorRun = function() return true end
local attempt = ADS_EffectSyncEvent.new(vehicle, "ENGINE_HARD_START_MODIFIER", "ATTEMPT", 0)
attempt:run(owner)
equal(#trace, 0, "owner cannot start a cab driven by a contractor")
equal(ADS_Utils.connectionOwnsVehicle(foreign, vehicle), false, "contractor still has no ownership")
attempt:run(foreign)
equal(trace[1], "start:false", "contractor can request a cold start")
ADS_EffectSyncEvent.new(vehicle, "ENGINE_STALLS_CHANCE", "STALLED"):run(foreign)
equal(#trace, 1, "driver cannot send server-only effects")
trace = {}
vehicle.spec_enterable.controllerUserId = 1
attempt:run(server)
attempt:run(foreign)
equal(#trace, 0, "only a request from the driver may initiate a cold start")
attempt:run(owner)
equal(trace[1], "start:false", "driver requests a server decision")
equal(#trace, 1, "starter attempt is recorded only by the actual start path")
equal(#broadcasts, 0, "do not relay speculative cold starts")
equal(runtime.status, "IDLE", "request does not mutate hard-start state")
runtime = { status = "OLD", timer = 99, maskBackup = 8 }
ADS_EffectSyncEvent.new(vehicle, "LIGHTS_FLICKER_CHANCE", "IDLE", 0, 0):run(server)
equal(runtime.maskBackup, 8, "zero mask preserves backup")
equal(runtime.timer, 0, "zero timer applied")
runtime = { status = "OLD", timer = 99 }
ADS_EffectSyncEvent.new(vehicle, "ENGINE_FAILURE", "FAILED", 0):run(server)
equal(runtime.timer, 99, "status-only effect retains timer")
equal(ADS_Utils.connectionOwnsVehicle(owner, vehicle), true, "ownership depends on farm, not admin status")
equal(ADS_Utils.connectionOwnsVehicle(server, vehicle), false, "server connection is not a client owner request")

-- Use the real loader classification and sound resolver for a client receiving
-- a one-shot failure on the loader, whose carrier owns the loaded audio.
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_ImplementSpecialization.lua")
dofile("scripts/core/ADS_Audio.lua")
AttacherJoints = {JOINTTYPE_ATTACHABLEFRONTLOADER = 1}
ADS_Maintenance = {getVehicleSpec = function(subject) return subject.spec_AdvancedDamageSystemImplement end}
local pivotSample = {}
vehicle.spec_AdvancedDamageSystem.samples = {boomPivot = pivotSample}
local loaderSpec = {implementCapabilities = {isTractorFrontLoader = true}}
local loader = {
    spec_AdvancedDamageSystemImplement = loaderSpec,
    getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded,
    getIsSynchronized = vehicle.getIsSynchronized,
    getOwnerFarmId = vehicle.getOwnerFarmId,
    getAttacherVehicle = function() return vehicle end
}
local joint = {jointDescIndex = 1, object = loader}
vehicle.spec_attacherJoints = {
    attacherJoints = {{jointType = AttacherJoints.JOINTTYPE_ATTACHABLEFRONTLOADER}},
    attachedImplements = {joint}
}
local played = {}
g_soundManager = {playSample = function(_, sample) played[#played + 1] = sample end}
local loaderEvent = ADS_EffectSyncEvent.new(loader, "BREAKDOWN_SOUND", "vehicle.boomPivot")
loaderEvent:run(server)
equal(played[1], pivotSample, "enabled loader's server event plays the mounted tractor's boom sample")
loaderEvent:run(owner)
equal(#played, 1, "an owning client may not send a loader breakdown sound")
loaderSpec.isExcludedByPlayer = true
loaderEvent:run(server)
equal(#played, 1, "excluded loader ignores an incoming breakdown sound")
loaderSpec.isExcludedByPlayer = false
joint.object = nil
loaderEvent:run(server)
equal(#played, 1, "a pending loader sound does not play after detachment")
joint.object = loader
loaderEvent:run(server)
equal(#played, 2, "re-enabled, mounted loader receives the sound again")
print("ADS effect synchronization policy tests passed")
