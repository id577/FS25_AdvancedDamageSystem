-- The real player-work client cycle: confirmed start, smooth/reversible
-- pose, sound-driven recoil, pauses and cleanup when a held tool disappears.
-- Run: python tests/run_tests.py ADS_ImpactWrenchAnimationTest.lua

dofile("scripts/ADS_Config.lua")
local config = ADS_Config.HAND_TOOLS.IMPACT_WRENCH_ANIMATION
ADS_Workshop = { EVENTS = { PROCEDURE_COMPLETED = "procedure", WORK_ORDER_FINISHED = "finished" } }
for _, name in ipairs({ "registerModifierProvider", "registerEquipmentLevelResolver", "registerKitResolver",
    "registerRule", "registerProgressRule", "registerBadge", "addListener" }) do
    ADS_Workshop[name] = function() end
end
local requests = {}
ADS_PlayerWorkEvent = { sendToServer = function(vehicle, start, reason)
    requests[#requests + 1] = { vehicle, start, reason }
end }
local guiVisible = false
g_gui = { getIsGuiVisible = function() return guiVisible end }

local poses, writes = {}, 0
function getRotation(node) return unpack(poses[node].rotation) end
function getTranslation(node) return unpack(poses[node].translation) end
function setRotation(node, rx, ry, rz)
    assert(not poses[node].deleted, "cannot write a deleted I3D node")
    poses[node].rotation = { rx, ry, rz }
    writes = writes + 1
end
function setTranslation(node, x, y, z)
    assert(not poses[node].deleted, "cannot write a deleted I3D node")
    poses[node].translation = { x, y, z }
    writes = writes + 1
end
I3DUtil = { indexToObject = function(_, key, mappings) return mappings[key] end }

local restR = { 0.1, 0.2, 0.3 }
local restT = { 0.000184253, -0.0122568, -0.0495487 }
local function newWrench(node)
    poses[node] = { rotation = { unpack(restR) }, translation = { unpack(restT) } }
    return { configFileName = "objects/toolBox/impactWrench.xml", components = {},
        i3dMappings = { workPivot = node }, getIsHeld = function() return true end }
end
local wrench = newWrench(11)
local inVehicle = false
local player = { currentHandTool = wrench,
    getIsHoldingHandTool = function(self) return self.currentHandTool ~= nil end,
    getIsInVehicle = function() return inVehicle end }
g_localPlayer = player
local order = { status = "RUNNING", hold = {}, procedures = { { duration = 5000, remainingTime = 4000 } } }
local vehicle = { order = order }
ADS_Main = { vehicles = { vehicle } }
local soundPlaying, soundsStarted = false, 0
local lastVariant = nil
dofile("scripts/core/ADS_Audio.lua")
local accentDefinition = ADS_Audio.getDefinition("vehicle.repair.accent")
assert(#accentDefinition.variants == 25, "all repair accents are registered")
local pointDefinition = ADS_Audio.getDefinition("player.servicePoint.impact")
assert(#pointDefinition.variants > 1, "point preview has a choice of wrench sounds")
for _, sample in ipairs(pointDefinition.variants) do
    assert(config.SOUND_TEMPLATES[sample], "point preview plays only wrench samples")
end
local soundDefinition = accentDefinition
ADS_Audio = {
    getDefinition = function(id)
        return id == "player.servicePoint.impact" and pointDefinition or soundDefinition
    end,
    updateLoop = function() end,
    play = function(_, _, options)
        lastVariant = options.variant
        soundPlaying = true
        soundsStarted = soundsStarted + 1
        return true
    end,
    isPlaying = function() return soundPlaying end
}
-- Deterministic first accent after 500 ms and quiet gaps after it.
math.random = function(count) return count ~= nil and 1 or 0 end
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
local M = ADS_PlayerWorkshop
M.getRunningSelfServiceOrder = function(v)
    return not v.isDeleted and v.order.status == "RUNNING" and v.order or nil
end
M.getStopReason = function() return nil end
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-9, message)
end
local function checkRest(node)
    for i = 1, 3 do
        near(poses[node].rotation[i], restR[i], "original rotation restored")
        near(poses[node].translation[i], restT[i], "original translation restored")
    end
end
local function confirmStart()
    order.status, order.hold = "RUNNING", nil
    M.onSessionState(vehicle, true)
end
local function confirmStop()
    M.onSessionState(vehicle, false)
    order.hold = {}
end

M.updateClient(100)
assert(writes == 0, "idle tools do no pose work")
M.requestSession(vehicle, true)
M.updateClient(100)
assert(writes == 0 and #requests == 1, "no animation before the server confirms work")
confirmStart()
M.updateClient(config.RAISE_DURATION_MS / 2)
near(poses[11].rotation[1], restR[1] + math.rad(config.WORK_TILT_DEGREES) / 2, "half raise")
near(poses[11].translation[2], restT[2] + config.LIFT_METERS / 2, "half lift")
M.updateClient(config.RAISE_DURATION_MS / 2)
near(poses[11].rotation[2], restR[2] + math.rad(config.WORK_YAW_DEGREES), "head turns toward the work")
near(poses[11].translation[3], restT[3] + config.REACH_METERS, "tool reaches forward")
assert(soundsStarted == 0, "no extra impact sound is introduced")

M.updateClient(200)
assert(soundsStarted == 1, "existing repair accent starts its burst")
near(poses[11].translation[3], restT[3] + config.REACH_METERS - config.RECOIL_METERS,
    "accent onset recoils the wrench")
M.updateClient(10)
assert(poses[11].rotation[3] ~= restR[3], "vibration follows the playing accent")
soundPlaying = false
M.updateClient(200)
near(poses[11].rotation[3], restR[3], "vibration ends with the accent")
near(poses[11].translation[3], restT[3] + config.REACH_METERS, "recoil ends during the quiet gap")
local settledWrites = writes
M.updateClient(10)
assert(writes == settledWrites, "a settled quiet work pose does no transform work")

-- All repair sounds remain audible; only the wrench samples drive impacts.
local wrenchSamples = {
    repair1 = true, repair2 = true, repair7 = true, repair8 = true, repair9 = true,
    repair21 = true, repair22 = true, repair23 = true, repair24 = true, repair25 = true
}
for variant = 2, #accentDefinition.variants do
    local sample = accentDefinition.variants[variant]
    order.hold = {}
    M.updateWorkSounds(0)
    order.hold = nil
    -- Also verify template identity rather than the sample's variant index.
    soundDefinition = {variants = {sample}}
    M.updateClient(10000)
    assert(soundsStarted == variant, "every repair accent still plays: " .. sample)
    local expectedRecoil = wrenchSamples[sample] and config.RECOIL_METERS or 0
    near(poses[11].translation[3], restT[3] + config.REACH_METERS - expectedRecoil,
        "recoil classification: " .. sample)
    M.updateClient(10)
    if wrenchSamples[sample] then
        assert(poses[11].rotation[3] ~= restR[3], "wrench vibration: " .. sample)
    else
        near(poses[11].rotation[3], restR[3], "other repair sounds do not vibrate: " .. sample)
    end
    soundPlaying = false
    M.updateClient(200)
    near(poses[11].rotation[3], restR[3], "vibration ends: " .. sample)
    near(poses[11].translation[3], restT[3] + config.REACH_METERS, "recoil ends: " .. sample)
end

-- Enumerate every equally likely draw with a fresh history: wrench samples
-- must each occur twice as often as other accents, without adding variants.
local deterministicRandom = math.random
local selections = {}
soundDefinition = accentDefinition
for draw = 1, 35 do
    order.hold = {}
    M.updateWorkSounds(0)
    order.hold = nil
    math.random = function(count) return count ~= nil and draw or 0 end
    M.updateClient(10000)
    local sample = accentDefinition.variants[lastVariant]
    selections[sample] = (selections[sample] or 0) + 1
end
math.random = deterministicRandom
for _, sample in ipairs(accentDefinition.variants) do
    assert(selections[sample] == (wrenchSamples[sample] and 2 or 1), "selection weight: " .. sample)
end

-- A stop request may wait for the server: presentation still returns promptly.
M.requestSession(vehicle, false, M.STOP_REASONS.PLAYER)
assert(M.isLocalWorking(vehicle), "presentation must not clear the authoritative session early")
M.updateClient(config.RETURN_DURATION_MS / 2)
near(poses[11].translation[2], restT[2] + config.LIFT_METERS / 2, "return during a pending stop")
local beforeRestart = poses[11].rotation[1]
confirmStart()
M.updateClient(0)
near(poses[11].rotation[1], beforeRestart, "restart cannot snap the current pose")
M.updateClient(config.RAISE_DURATION_MS)
confirmStop()
M.updateClient(config.RETURN_DURATION_MS)
checkRest(11)
settledWrites = writes
M.updateClient(10)
assert(writes == settledWrites, "completed returns stop writing transforms")

-- Compare equal elapsed times with different frame sizes, without sound accents.
ADS_Main.vehicles = {}
confirmStart()
M.updateClient(config.RAISE_DURATION_MS * 0.4)
local largeFrameAngle = poses[11].rotation[1]
confirmStop()
M.updateClient(10000)
checkRest(11)
confirmStart()
for i = 1, 20 do M.updateClient(config.RAISE_DURATION_MS * 0.4 / 20) end
near(poses[11].rotation[1], largeFrameAngle, "raise is independent of frame count")
confirmStop()
local partial = poses[11].rotation[1]
M.updateClient(config.RETURN_DURATION_MS * 0.1)
assert(poses[11].rotation[1] > partial and poses[11].rotation[1] < restR[1], "partial stops reverse smoothly")
M.updateClient(10000)
checkRest(11)

confirmStart()
M.updateClient(config.RAISE_DURATION_MS)
order.hold = { labelKey = "paused" }
M.updateClient(config.RETURN_DURATION_MS)
checkRest(11)
order.hold = nil
M.updateClient(config.RAISE_DURATION_MS)
order.status = "COMPLETED"
M.updateClient(config.RETURN_DURATION_MS)
checkRest(11)
assert(order.procedures[1].remainingTime == 4000, "animation never changes work progress")

confirmStart()
M.updateClient(config.RAISE_DURATION_MS)
guiVisible = true
M.updateClient(config.RETURN_DURATION_MS)
checkRest(11)
assert(requests[#requests][3] == M.STOP_REASONS.MENU, "menu retains the existing pause request")
confirmStop()
order.status, guiVisible = "COMPLETED", false
M.updateClient(0) -- clear the existing menu-resume candidate

confirmStart()
M.updateClient(config.RAISE_DURATION_MS)
player.currentHandTool = { configFileName = "objects/greaseGun/greaseGunHand.xml" }
M.updateClient(0)
checkRest(11)
player.currentHandTool = wrench
confirmStart()
M.updateClient(config.RAISE_DURATION_MS)
inVehicle = true
M.updateClient(0)
checkRest(11)
inVehicle = false

M.updateClient(config.RAISE_DURATION_MS)
g_localPlayer = nil
M.updateClient(0)
checkRest(11)
g_localPlayer = player
M.updateClient(config.RAISE_DURATION_MS)
wrench.isDeleted, poses[11].deleted = true, true
M.updateClient(0) -- must discard cached nodes without touching them

-- Missing optional mappings remain safe (older fixture tools and failed loads).
player.currentHandTool = { configFileName = "objects/toolBox/impactWrench.xml", components = {}, i3dMappings = {} }
M.updateClient(100)
local other = newWrench(21)
player.currentHandTool = other
confirmStart()
M.updateClient(config.RAISE_DURATION_MS)
player.currentHandTool = nil
M.updateClient(0)
checkRest(21)

-- A point click uses the existing pose without creating a work session or
-- changing any service state. The clip's duration determines the impact phase.
confirmStop()
player.currentHandTool = other
local previewConfig = ADS_Config.SERVICE_POINTS.WRENCH_PREVIEW
local impactDuration = 750
local previewLength = previewConfig.RAISE_MS + impactDuration + previewConfig.RETURN_MS
local previewPlays, previewStops = 0, 0
local durationVariant, playingVariant
ADS_Audio.getDuration = function(_, id, options)
    assert(id == "player.servicePoint.impact")
    durationVariant = options.variant
    return impactDuration
end
ADS_Audio.play2D = function(id, options)
    assert(id == "player.servicePoint.impact")
    assert(options.variant == durationVariant, "use the duration of the selected clip")
    playingVariant = options.variant
    previewPlays = previewPlays + 1
    return true
end
ADS_Audio.stop = function(_, id, options)
    assert(id == "player.servicePoint.impact")
    assert(options.variant == playingVariant, "stop the same clip")
    previewStops = previewStops + 1
end
local requestCount = #requests
local completed = 0
local function onComplete() completed = completed + 1 end
assert(M.startPointWrenchPreview(vehicle, other, onComplete))
assert(not M.startPointWrenchPreview(vehicle, other), "a repeated click does not restart the preview")
M.updateClient(previewConfig.RAISE_MS / 2)
assert(previewPlays == 0 and poses[21].rotation[1] < restR[1], "raise comes before the impact sound")
M.updateClient(previewConfig.RAISE_MS / 2 + 15)
assert(previewPlays == 1)
near(M.getPointWrenchProgress(), previewConfig.RAISE_MS / previewLength, "progress starts the impact clock with audio")
M.updateClient(impactDuration)
assert(previewStops == 1 and completed == 0, "impact ends before the plug action is confirmed")
M.updateClient(previewConfig.RETURN_MS)
checkRest(21)
assert(M.getPointWrenchProgress() == 1, "finished ring briefly stays full")
M.updateClient(previewConfig.COMPLETE_MS)
assert(M.getPointWrenchProgress() == nil and #requests == requestCount and completed == 1)
assert(order.procedures[1].remainingTime == 4000, "preview never changes the order")

local firstVariant = playingVariant
assert(M.startPointWrenchPreview(vehicle, other, onComplete))
M.updateClient(previewConfig.RAISE_MS)
assert(playingVariant ~= firstVariant, "consecutive previews do not repeat the clip")
player.currentHandTool = nil
M.updateClient(0)
assert(M.getPointWrenchProgress() == nil and previewStops == 2, "tool removal stops the local clip")
assert(completed == 1, "cancellation does not open the plug")
checkRest(21)

print("ADS_ImpactWrenchAnimationTest: PASS")
