-- The real player-work client cycle: confirmed start, smooth/reversible
-- pose, sound-driven recoil, pauses and cleanup when a held tool disappears.
-- Run: python tests/run_tests.py ADS_ImpactWrenchAnimationTest.lua

g_currentModName = "ADS_TEST"
math.clamp = math.clamp or function(v, lo, hi) return math.max(lo, math.min(hi, v)) end
dofile("scripts/ADS_Config.lua")
local hasDedicatedServer = false
ADS_Utils = {isHeadlessServer = function() return hasDedicatedServer end}
dofile("scripts/core/ADS_ServicePoints.lua")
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
local pointDefinition = ADS_Audio.getDefinition("player.servicePoint.ratchet")
assert(pointDefinition.xmlKey == "drainRatchet2D")
local boltFailDefinition = ADS_Audio.getDefinition("player.repairGame.boltFail")
assert(boltFailDefinition ~= nil and boltFailDefinition.xmlKey == "repairGameBoltFail2D",
    "boltFail 2D sound is registered")
local boltUnscrewSuccessDefinition = ADS_Audio.getDefinition("player.repairGame.boltUnscrewSuccess")
assert(boltUnscrewSuccessDefinition ~= nil and boltUnscrewSuccessDefinition.xmlKey == "repairGameBoltUnscrewSuccess2D",
    "boltUnscrewSuccess 2D sound is registered")
local mountWrenchDefinition = ADS_Audio.getDefinition("player.servicePoint.impactWrench")
local installation = ADS_Audio.getDefinition("player.servicePoint.equipmentInstallation")
assert(installation.is2D and installation.scope == "global2D" and installation.xmlKey == "equipmentInstallation2D")
local removal = ADS_Audio.getDefinition("player.servicePoint.equipmentRemoval")
assert(removal.is2D and removal.scope == "global2D" and removal.xmlKey == "equipmentRemoval2D")
assert(mountWrenchDefinition.is2D and mountWrenchDefinition.scope == "global2D",
    "mounts use the local sound bank")
for index, variant in ipairs({1, 2, 8, 9, 21, 22, 23, 24, 25}) do
    assert(mountWrenchDefinition.variants[index] == accentDefinition.variants[variant],
        "mounts reuse the same impact clips as the manual mini-game")
end
local soundDefinition = accentDefinition
ADS_Audio = {
    getDefinition = function() return soundDefinition end,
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

-- Ratchet presentation uses its own pivot and the recording clock.
confirmStop()
local ratchet = {typeName = "ADS_TEST.adsRatchet", components = {},
    i3dMappings = {graphics = 51, drainPivot = 52}}
poses[51] = {translation = {unpack(restT)}, rotation = {unpack(restR)}}
poses[52] = {translation = {unpack(restT)}, rotation = {unpack(restR)}}
player.currentHandTool = ratchet
local ratchetConfig = ADS_Config.SERVICE_POINTS.RATCHET
local plays, stops, completed = 0, 0, 0
local playbackElapsed
ADS_Audio.play2D = function(id)
    assert(id == "player.servicePoint.ratchet")
    plays = plays + 1
    return true
end
ADS_Audio.getPlaybackElapsed = function(_, id)
    assert(id == "player.servicePoint.ratchet")
    return playbackElapsed
end
ADS_Audio.stop = function(_, id)
    assert(id == "player.servicePoint.ratchet")
    stops = stops + 1
end
local requestCount = #requests
local function onComplete() completed = completed + 1 end
assert(not M.startDrainRatchet(vehicle, other, onComplete), "the impact wrench cannot loosen a drain plug")
assert(M.startDrainRatchet(vehicle, ratchet, onComplete))
assert(not M.startDrainRatchet(vehicle, ratchet), "a repeated click cannot restart the operation")
M.updateClient(ratchetConfig.RAISE_MS / 2)
assert(plays == 0 and poses[51].translation[1] < restT[1], "reach happens before the recording starts")
M.updateClient(ratchetConfig.RAISE_MS / 2 + 15)
assert(plays == 1)
near(M.getDrainRatchetProgress(), ratchetConfig.RAISE_MS / ratchetConfig.DURATION_MS, "audio and stroke clock start together")
local _, click, reset = unpack(ratchetConfig.STROKES_MS[1])
playbackElapsed = click / 2
M.updateClient(click)
near(poses[52].rotation[2], restR[2] + math.rad(ratchetConfig.SWING_DEGREES) / 2,
    "the handle follows the audio position even when the frame clock advances faster")
playbackElapsed = click
M.updateClient(0)
near(poses[52].rotation[2], restR[2] + math.rad(ratchetConfig.SWING_DEGREES), "the handle turns about the socket at the first click")
playbackElapsed = reset
M.updateClient(0)
near(poses[52].rotation[2], restR[2], "the handle has reset at the end of the clicking burst")
playbackElapsed = nil
M.updateClient(ratchetConfig.DURATION_MS - ratchetConfig.RAISE_MS - reset - 1)
assert(completed == 0, "no confirmation before the action ends")
M.updateClient(1)
assert(M.getDrainRatchetProgress() == nil and #requests == requestCount and completed == 1 and stops == 1)
assert(order.procedures[1].remainingTime == 4000, "drain animation never changes a work order")
checkRest(51)
checkRest(52)

assert(M.startDrainRatchet(vehicle, ratchet, onComplete))
M.updateClient(ratchetConfig.RAISE_MS)
player.currentHandTool = other
M.updateClient(0)
assert(M.getDrainRatchetProgress() == nil and stops == 2 and completed == 1, "tool switching restores the pose without opening the plug")
checkRest(51)
checkRest(52)

-- Manual bolt dismantle mini-game: silences repair background & random 1..20 accents,
-- plays only repair21..25 while holding, spins socketNode continuously, plays boltFail on red zone,
-- and resumes automatic background sound on Auto-dismantle.
do
    local socketNode = 61
    local mgWrench = newWrench(60)
    poses[socketNode] = {rotation = {0, 0, 0}, translation = {0, 0, 0}}
    mgWrench.i3dMappings.socketNode = socketNode
    player.currentHandTool = mgWrench

    ADS_Maintenance = {
        PROCEDURE_TYPES = {DISMANTLE_COMPONENT = "DISMANTLE_COMPONENT"},
        raiseDirty = function() end
    }
    local bgCalls, accentVariants, stoppedAccents, played2D = {}, {}, {}, {}
    soundDefinition = accentDefinition
    ADS_Main.vehicles = {vehicle}
    ADS_Audio.updateLoop = function(_, id, opts)
        if id == "vehicle.repair.background" then
            bgCalls[#bgCalls + 1] = opts.active == true
        end
    end
    ADS_Audio.play = function(_, id, opts)
        if id == "vehicle.repair.accent" then
            accentVariants[#accentVariants + 1] = opts and opts.variant
            soundPlaying = true
            return true
        end
        played2D[#played2D + 1] = id
        return true
    end
    ADS_Audio.stop = function(_, id, opts)
        if id == "vehicle.repair.accent" then
            stoppedAccents[#stoppedAccents + 1] = opts and opts.variant
            soundPlaying = false
        else
            stoppedAccents[#stoppedAccents + 1] = id
        end
        return true
    end

    order.status, order.hold = "RUNNING", nil
    order.procedures = {{id = 1, type = "DISMANTLE_COMPONENT", targetId = "radiator", duration = 10000, remainingTime = 10000}}
    M.onSessionState(vehicle, true)
    assert(not M.startMountWork({}), "mount animation cannot take over an active vehicle session")

    -- Idle in mini-game: no background loop, no accent
    M.updateClient(1000)
    for _, active in ipairs(bgCalls) do
        assert(active == false, "manual dismantle never starts vehicle.repair.background")
    end
    assert(#accentVariants == 0, "manual dismantle never plays idle accents")
    assert(poses[socketNode].rotation[3] == 0, "socket stays still before holding bolt")

    -- Holding aimed bolt: plays repair1,2,8,9,21..25 and rotates socketNode
    local allowedWrench = {[1]=true,[2]=true,[8]=true,[9]=true,[21]=true,[22]=true,[23]=true,[24]=true,[25]=true}
    M.setMiniGameAimedBolt(1)
    M.onMiniGameInput(true)
    M.updateClient(150)
    M.updateClient(150)
    assert(#accentVariants >= 1, "holding bolt plays wrench accent")
    for _, v in ipairs(accentVariants) do
        assert(allowedWrench[v] == true, "mini-game only plays repair1,2,8,9,21..25, got " .. tostring(v))
    end
    assert(poses[socketNode].rotation[3] ~= 0, "socketNode rotates while holding a bolt")

    -- Over-spinning into red zone: stops wrench sound, plays boltFail, and next frame starts repair11..20 back-to-back
    accentVariants = {}
    M.updateClient(1200)
    assert(#stoppedAccents >= 1, "red-zone drop stops mini-game wrench sound")
    local hasBoltFail = false
    for _, id in ipairs(played2D) do
        if id == "player.repairGame.boltFail" then hasBoltFail = true end
    end
    assert(hasBoltFail, "red-zone drop plays player.repairGame.boltFail")
    M.updateClient(16)
    assert(#accentVariants == 1 and accentVariants[1] >= 11 and accentVariants[1] <= 20,
        "red-zone drop starts repair11..20 extraction sound on next frame")
    soundPlaying = false
    M.updateClient(200)
    assert(#accentVariants == 2 and accentVariants[2] >= 11 and accentVariants[2] <= 20
        and accentVariants[2] ~= accentVariants[1],
        "extraction chains next random repair11..20 clip immediately without pause")

    -- After 5s extraction completes, bolt 1 turns removed (green) and active repair11..20 accent stops
    local prevStopped = #stoppedAccents
    M.updateClient(4900)
    local viewAfterExtract = M.getMiniGameView()
    assert(viewAfterExtract.bolts[1].status == "removed" and viewAfterExtract.bolts[1].failed == false,
        "bolt 1 becomes removed after 5s extraction")
    assert(#stoppedAccents > prevStopped and stoppedAccents[#stoppedAccents] == accentVariants[2],
        "active repair11..20 extraction sound stops when 5s extraction completes")

    -- Green-zone release on bolt 2: plays player.repairGame.boltUnscrewSuccess
    M.setMiniGameAimedBolt(2)
    M.onMiniGameInput(true)
    M.updateClient(950)
    M.onMiniGameInput(false)
    local hasBoltUnscrewSuccess = false
    for _, id in ipairs(played2D) do
        if id == "player.repairGame.boltUnscrewSuccess" then hasBoltUnscrewSuccess = true end
    end
    assert(hasBoltUnscrewSuccess, "green-zone unbolt plays player.repairGame.boltUnscrewSuccess")

    -- Enabling Auto-dismantle restores automatic repair background loop
    bgCalls = {}
    order.procedures[1].autoDismantle = true
    M.onAutoDismantleState(vehicle, true)
    M.updateClient(100)
    local hasBgOn = false
    for _, active in ipairs(bgCalls) do
        if active == true then hasBgOn = true end
    end
    assert(hasBgOn, "Auto-dismantle restores automatic vehicle.repair.background loop")
end

-- Timed mount dismantling shares the work pose and wrench sounds. Its final
-- cue is independently triggered by the successful packing acknowledgment.
do
    confirmStop()
    ADS_Main.vehicles = {}
    local mount = {}
    local mountWrench = newWrench(70)
    player.currentHandTool = mountWrench
    local runningId = "player.servicePoint.impactWrench"
    local installedId, installations = "player.servicePoint.equipmentInstallation", 0
    local removedId = "player.servicePoint.equipmentRemoval"
    local running, starts, lastStopped, removals = nil, 0, nil, 0
    ADS_Audio.play = function(owner, id, options)
        assert(owner == nil, "mount audio must work without vehicle samples")
        if id == runningId then
            assert(mountWrenchDefinition.variants[options.variant] ~= nil)
            running, starts = options.variant, starts + 1
        elseif id == installedId then
            installations = installations + 1
        else
            assert(id == removedId, "acknowledgment uses the equipment removal cue")
            removals = removals + 1
        end
        return true
    end
    ADS_Audio.isPlaying = function(owner, id, options)
        return owner == nil and id == runningId and options.variant == running
    end
    ADS_Audio.stop = function(owner, id, options)
        assert(owner == nil and id == runningId)
        lastStopped, running = options.variant, nil
        return true
    end

    hasDedicatedServer = true
    assert(not M.startMountWork(mount))
    M.playMountCompleted()
    M.playMountCompleted(true)
    assert(installations == 0)
    M.updateClient(200)
    assert(starts == 0 and removals == 0, "dedicated hosts skip mount feedback")
    hasDedicatedServer = false

    assert(M.startMountWork(mount))
    M.updateClient(config.RAISE_DURATION_MS)
    assert(starts == 1 and running ~= nil and removals == 0)
    near(poses[70].translation[2], restT[2] + config.LIFT_METERS, "mount work raises the wrench")
    local firstClip, firstRotation = running, poses[70].rotation[3]
    M.updateClient(10)
    assert(poses[70].rotation[3] ~= firstRotation, "wrench vibrates during dismantling")
    assert(M.startMountWork(mount))
    M.updateClient(200)
    assert(starts == 1, "a repeated start cannot restart the playing clip")
    running = nil
    M.updateClient(200)
    assert(starts == 2 and running ~= firstClip, "dismantling chains the next wrench clip")

    local playingAtStop = running
    M.stopMountWork()
    M.updateClient(config.RETURN_DURATION_MS)
    assert(running == nil and lastStopped == playingAtStop and removals == 0,
        "ending the hold stops the wrench and waits for packing confirmation")
    checkRest(70)
    mount.isDeleted = true
    M.playMountCompleted()
    assert(removals == 1, "the completion cue plays after the mount has been deleted")
    M.playMountCompleted(true)
    assert(installations == 1 and removals == 1, "installation has its own completion cue")

    mount.isDeleted = false
    assert(M.startMountWork(mount))
    M.updateClient(config.RAISE_DURATION_MS)
    playingAtStop = running
    player.currentHandTool = nil
    M.updateClient(0)
    assert(running == nil and lastStopped == playingAtStop and removals == 1,
        "losing the wrench interrupts playback without a completion cue")
    checkRest(70)
    player.currentHandTool = mountWrench
    M.updateClient(200)
    assert(running == nil, "taking the wrench again cannot resume an interrupted hold")
end

-- Tightening happens outside a workshop order. Exercise the client hold
-- without sound accents so they cannot mask a missing animation signal.
do
    ADS_Audio = nil
    local fasteners = {level = 0.25}
    ADS_Consumables = {
        IMPLEMENT_FASTENERS_KEY = "implementFasteners",
        getConsumableState = function() return fasteners end
    }
    ADS_ServicePoints.getFastenersBlockKey = function() return nil end
    ADS_ServicePoints.isFastenersPointWithinReach = function() return true end
    getWorldTranslation = function() return 0, 0, 0 end
    local implement = {getLastSpeed = function(self) return self.speed or 0 end}
    local tool = newWrench(80)
    tool.i3dMappings.triggerNode, tool.i3dMappings.socketNode = 81, 82
    for _, node in ipairs({81, 82}) do
        poses[node] = {rotation = {unpack(restR)}, translation = {unpack(restT)}}
    end
    player.currentHandTool = tool
    assert(M.startFastenerTighten(implement, tool))
    M.updateClient(config.RAISE_DURATION_MS)
    near(poses[80].translation[2], restT[2] + config.LIFT_METERS, "tightening raises the wrench")
    assert(poses[81].translation[3] < restT[3], "trigger pressed while tightening")
    local angle = poses[82].rotation[3]
    M.updateClient(16)
    assert(poses[82].rotation[3] ~= angle, "socket turns continuously during the hold")
    implement.speed = 2
    M.updateClient(config.RETURN_DURATION_MS)
    assert(not M.isFastenerTightening(), "movement interrupts the hold")
    checkRest(80)
    checkRest(81)
    local idleWrites = writes
    M.updateClient(16)
    assert(writes == idleWrites, "no animation writes after returning to rest")

    implement.speed = 0
    assert(M.startFastenerTighten(implement, tool))
    M.updateClient(config.RAISE_DURATION_MS)
    fasteners.level = 1
    M.updateClient(config.RETURN_DURATION_MS)
    assert(not M.isFastenerTightening(), "synchronized completion ends the hold")
    checkRest(80)
    checkRest(81)
    player.currentHandTool = ratchet
    M.updateClient(0)
    checkRest(82)
    fasteners.level = 0.25
    assert(M.startFastenerTighten(implement, ratchet))
    M.updateClient(ratchetConfig.RAISE_MS / 2)
    assert(poses[51].translation[1] < restT[1], "tightening with the ratchet uses its own pose")
    checkRest(80)
    assert(M.stopFastenerTighten())
    checkRest(51)
    checkRest(52)
end

print("ADS_ImpactWrenchAnimationTest: PASS")
