-- Oil gun client pose: confirmed pours, smooth reversals, bounded pump
-- motion, remote return, lifecycle cleanup and typed flow synchronization.
-- Run: python tests/run_tests.py ADS_OilGunAnimationTest.lua

g_currentModName = "ADS"
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
function math.clamp(value, min, max) return math.max(min, math.min(value, max)) end
local config = ADS_Config.HAND_TOOLS.OIL_GUN_POUR_ANIMATION
-- Isolate the pour pose from the camera-only idle hold adjustment.
local hold = ADS_Config.HAND_TOOLS.OIL_METER
hold.HOLD_PITCH_DEGREES, hold.HOLD_YAW_DEGREES, hold.HOLD_ROLL_DEGREES = 0, 0, 0
hold.HOLD_DROP_METERS, hold.HOLD_BACK_METERS = 0, 0
local specName = "spec_ADS.adsOilGunHandTool"
local restR = { 0.1, 0.2, 0.3 }
local restT = { -0.000301807, -0.0432205, -0.150163 }
local poses, writes = {}, 0
function getRotation(node) return unpack(poses[node].rotation) end
function getTranslation(node) return unpack(poses[node].translation) end
function setRotation(node, rx, ry, rz)
    poses[node].rotation = { rx, ry, rz }
    writes = writes + 1
end
function setTranslation(node, x, y, z)
    poses[node].translation = { x, y, z }
    writes = writes + 1
end
I3DUtil = { indexToObject = function(_, key, mappings) return mappings[key] end }
local player = { camera = { isFirstPerson = true } }
g_localPlayer = player
ADS_OilBarrels = {
    getGunTrolley = function() return nil end,
    getGunFluid = function() return nil, 0 end,
    getGunFlowFactor = function(tool)
        local context = tool[specName]
        local step = not context.isWastePickup and context.flowStep or 0
        return (ADS_Config.HAND_TOOLS.OIL_GUN_FLOW_STEPS[step] or 100) / 100
    end,
    getGunMaxFlowFactor = function() return 1.25 end,
    showMeter = function() end,
    updateGunPourClient = function() end,
    updateGunPourServer = function() end,
    getGunPourHint = function() return nil end,
    requestGunPourStop = function() end,
    stopGunPourServer = function() end
}
local pumpId = "tool.oilDispenser.pump"
ADS_Audio = { updateLoop = function(tool, id, options)
    tool.sounds = tool.sounds or {}
    tool.sounds[id] = options.active
    tool.soundOptions = tool.soundOptions or {}
    if options.pitch ~= nil then tool.soundOptions[id] = options end
end }
g_currentModDirectory = g_currentModDirectory or ""
dofile("scripts/items/ADS_DrumBung.lua")
dofile("scripts/items/ADS_OilGunHandTool.lua")
local M = ADS_OilGunHandTool
local nextNode = 100
local function newTool(isClient, isLocal, isWastePickup)
    nextNode = nextNode + 1
    local node = nextNode
    poses[node] = { rotation = { unpack(restR) }, translation = { unpack(restT) } }
    local owner = isLocal == false and { camera = { isFirstPerson = false } } or player
    local tool = {
        isClient = isClient ~= false, isServer = false,
        components = {}, i3dMappings = { pourPivot = node },
        held = true, activeCalls = 0,
        getNextDirtyFlag = function() return 1 end,
        getCarryingPlayer = function() return owner end,
        getIsHeld = function(self) return self.held end,
        raiseActive = function(self) self.activeCalls = self.activeCalls + 1 end
    }
    if isWastePickup then
        tool.i3dMappings.wasteWand = 0 -- Only the mapping is needed for the input and pose.
        tool.i3dMappings.pourSpout = node
    end
    M.onLoad(tool)
    return tool, tool[specName], node
end

-- The stream fixture checks field types and integer widths.
local tokens, cursor = {}, 1
local function write(kind, value, bits)
    tokens[#tokens + 1] = { kind = kind, value = value, bits = bits }
    return value
end
local function read(kind, bits)
    local token = tokens[cursor]
    cursor = cursor + 1
    assert(token.kind == kind and token.bits == bits, "read/write types and bit widths must match")
    return token.value
end
function streamWriteBool(_, value) return write("bool", value) end
function streamReadBool() return read("bool") end
function streamWriteUIntN(_, value, bits) write("uint", value, bits) end
function streamReadUIntN(_, bits) return read("uint", bits) end
function streamWriteFloat32(_, value) write("float", value) end
function streamReadFloat32() return read("float") end
bit32 = { btest = function(mask, flag) return mask == flag end }
local serverConnection = { getIsServer = function() return true end }
local clientConnection = { getIsServer = function() return false end }
local function feedPour(tool, pouring, keyIndex, flowStep)
    tokens, cursor = {}, 1
    write("bool", true)
    write("bool", pouring)
    if pouring then
        write("uint", keyIndex or 1, 3)
        write("uint", flowStep or 0, 4)
        write("float", 3)
        write("float", 10)
        write("bool", false) -- a vehicle, no drum
    end
    M.onReadUpdateStream(tool, 1, 0, serverConnection)
    assert(cursor == #tokens + 1, "reader consumes the active gun payload exactly")
end
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-9, message)
end
local function checkRest(node)
    for i = 1, 3 do
        near(poses[node].rotation[i], restR[i], "original rotation restored")
        near(poses[node].translation[i], restT[i], "original translation restored")
    end
end

local tool, spec, node = newTool()
M.onUpdate(tool, 0)
writes = 0
M.onUpdate(tool, 100)
assert(writes == 0, "idle tools do no per-frame pose work")
spec.pourRequested = true
M.onUpdate(tool, 100)
assert(writes == 0, "an unconfirmed request cannot animate the gun")
feedPour(tool, true)
assert(tool.sounds[pumpId] == true, "pump and animation start from the same confirmed state")
M.onUpdate(tool, config.RAISE_DURATION_MS / 2)
near(poses[node].rotation[1], restR[1] + math.rad(config.WORK_TILT_DEGREES) / 2, "half tilt")
near(poses[node].translation[2], restT[2] + config.LIFT_METERS / 2, "half lift")
M.onUpdate(tool, config.RAISE_DURATION_MS / 2)
near(poses[node].rotation[2], restR[2] + math.rad(config.WORK_YAW_DEGREES), "full working direction")
near(poses[node].translation[2], restT[2] + config.LIFT_METERS, "full camera lift")
local beforePulse = poses[node].translation[3]
M.onUpdate(tool, 40)
assert(beforePulse ~= poses[node].translation[3], "the pump pulse continues while pouring")
assert(math.abs(poses[node].translation[3] - restT[3] - config.REACH_METERS) <= config.PULSE_METERS,
    "pump movement remains millimetre-scale")
assert(spec.pourLevel == 3 and spec.pourCapacity == 10, "animation leaves fluid state alone")

local beforeStop = poses[node].translation[3]
feedPour(tool, false)
assert(tool.sounds[pumpId] == false, "pump stops with the confirmed pour")
M.onUpdate(tool, 0)
near(poses[node].translation[3], beforeStop, "stopping freezes the pulse without snapping its last offset")
M.onUpdate(tool, config.RETURN_DURATION_MS / 2)
near(poses[node].translation[2], restT[2] + config.LIFT_METERS / 2, "half return")
local beforeRestart = poses[node].translation[3]
feedPour(tool, true)
M.onUpdate(tool, 0)
near(poses[node].translation[3], beforeRestart, "restarting mid-return cannot jump the nozzle")
M.onUpdate(tool, config.RAISE_DURATION_MS)
feedPour(tool, false)
M.onUpdate(tool, config.RETURN_DURATION_MS)
checkRest(node)
local settledWrites = writes
M.onUpdate(tool, 100)
assert(writes == settledWrites and spec.pourAnimation.pulsePhase == 0, "return settles exactly and stops pose work")

-- Equal elapsed time produces the same pose and pump phase at different FPS.
local small, smallSpec, smallNode = newTool()
local large, largeSpec, largeNode = newTool()
feedPour(small, true)
feedPour(large, true)
for i = 1, 30 do M.onUpdate(small, config.RAISE_DURATION_MS / 60) end
M.onUpdate(large, config.RAISE_DURATION_MS / 2)
for i = 1, 3 do
    near(poses[smallNode].rotation[i], poses[largeNode].rotation[i], "frame-independent rotation")
    near(poses[smallNode].translation[i], poses[largeNode].translation[i], "frame-independent pump movement")
end
feedPour(small, false)
feedPour(large, false)
for i = 1, 10 do M.onUpdate(small, config.RETURN_DURATION_MS / 50) end
M.onUpdate(large, config.RETURN_DURATION_MS / 5)
near(poses[smallNode].translation[3], poses[largeNode].translation[3], "frame-independent return")
M.onUpdate(large, 10000)
checkRest(largeNode)

-- Remote tools tilt around the grip, with no camera-only lift/reach.
local remote, remoteSpec, remoteNode = newTool(true, false)
feedPour(remote, true, 3)
M.onUpdate(remote, config.RAISE_DURATION_MS)
near(poses[remoteNode].translation[2], restT[2], "remote grip is not lifted away from the hand")
assert(math.abs(poses[remoteNode].translation[3] - restT[3]) <= config.PULSE_METERS)
remote.activeCalls = 0
feedPour(remote, false)
assert(remote.activeCalls > 0, "remote stop wakes the gun for its return")
M.onUpdate(remote, config.RETURN_DURATION_MS / 2)
assert(remote.activeCalls > 1, "the return stays active after the sound loop stops")
M.onUpdate(remote, config.RETURN_DURATION_MS / 2)
checkRest(remoteNode)

feedPour(tool, true)
M.onUpdate(tool, config.RAISE_DURATION_MS)
M.onHeldEnd(tool)
checkRest(node)
tool.held = false
M.onUpdate(tool, 1000)
checkRest(node)
tool.held = true
M.onUpdate(tool, config.RAISE_DURATION_MS)
M.onDelete(tool)
checkRest(node)
assert(tool.sounds[pumpId] == false, "delete stops the pump too")

-- Host-side automatic stops are applied before the pose/sound update.
tool.isServer = true
feedPour(tool, true)
M.onUpdate(tool, config.RAISE_DURATION_MS)
ADS_OilBarrels.updateGunPourServer = function(t) t[specName].isPouring = false end
M.onUpdate(tool, config.RETURN_DURATION_MS)
checkRest(node)
assert(tool.sounds[pumpId] == false, "a host's automatic stop silences the pump")
tool.isServer = false

local dedicated, dedicatedSpec = newTool(false)
assert(dedicatedSpec.pourAnimation == nil, "dedicated servers create no animation state")
g_isDedicatedServer = true
local headless, headlessSpec = newTool(true, false)
feedPour(headless, true)
assert(headlessSpec.pourAnimation == nil and headless.sounds == nil,
    "headless instances tagged as clients do not create or start gun effects")
g_isDedicatedServer = nil
local missing = { isClient = true, components = {}, i3dMappings = {},
    getNextDirtyFlag = function() return 1 end }
M.onLoad(missing)
assert(missing[specName].pourAnimation == nil, "missing optional pivots are safe")

-- Animation adds nothing to the dirty update; its last bit tells a drum from a vehicle.
for index, key in ipairs({ "motorOil", "transmissionHydraulicOil", "coolant", "hydraulicOil" }) do
    spec.isPouring, spec.pourConsumableKey = true, key
    spec.flowStep = index
    spec.pourLevel, spec.pourCapacity = 3, 10
    tokens, cursor = {}, 1
    M.onWriteUpdateStream(tool, 1, clientConnection, spec.dirtyFlag)
    assert(#tokens == 7 and tokens[7].value == false and tokens[3].value == index and tokens[3].bits == 3
        and tokens[4].value == index and tokens[4].bits == 4, "active supply gun wire format includes the selected flow")
    M.onReadUpdateStream(remote, 1, 0, serverConnection)
    assert(cursor == #tokens + 1 and remoteSpec.pourConsumableKey == key and remoteSpec.flowStep == index,
        "active supply gun synchronization preserves the consumable and the selected flow")
end
for _, dirty in ipairs({ 0, spec.dirtyFlag }) do
    spec.isPouring = false
    tokens, cursor = {}, 1
    M.onWriteUpdateStream(tool, 1, clientConnection, dirty)
    assert(#tokens == (dirty == 0 and 1 or 2), "stopped/clean streams retain their exact size")
    M.onReadUpdateStream(remote, 1, 0, serverConnection)
    assert(cursor == #tokens + 1, "no animation data in the return stream")
end

-- Only the new hand tools add a direction bit to the active update.
spec.isWastePickup, remoteSpec.isWastePickup = true, true
for _, taking in ipairs({true, false}) do
    spec.isPouring, spec.wasteTaking, spec.pourConsumableKey = true, taking, "coolant"
    spec.pourLevel, spec.pourCapacity = 0.25, 40
    tokens, cursor = {}, 1
    M.onWriteUpdateStream(tool, 1, clientConnection, spec.dirtyFlag)
    assert(#tokens == 7 and tokens[3].value == taking, "station hose writes a direction bit")
    M.onReadUpdateStream(remote, 1, 0, serverConnection)
    assert(cursor == #tokens + 1 and (remoteSpec.wasteTaking == true) == taking
        and remoteSpec.pourLevel == 0.25 and remoteSpec.pourCapacity == 40)
end
spec.isPouring = false
tokens, cursor = {}, 1
M.onWriteUpdateStream(tool, 1, clientConnection, spec.dirtyFlag)
M.onReadUpdateStream(remote, 1, 0, serverConnection)
assert(#tokens == 2 and cursor == #tokens + 1 and remoteSpec.wasteTaking == nil)
-- The station wand extends on suction and uses the ordinary gun pose and stream for discharge.
ADS_OilDrainCart = { updatePumpClient = function() end }
adsCanisterHandTool = {
    createPourStream = function() return {} end,
    resetPourStream = function(stream) stream.flowing = false end,
    updatePourStream = function(stream, flowing, _, _, _, _, _, _, _, factor)
        stream.flowing, stream.flowFactor = flowing == true, factor
    end
}
local wand, wandSpec, wandNode = newTool(true, true, true)
local dispenser, _, dispenserNode = newTool()
local function feedWaste(pouring, taking)
    spec.isPouring, spec.wasteTaking, spec.pourConsumableKey = pouring, taking, "coolant"
    tokens, cursor = {}, 1
    M.onWriteUpdateStream(tool, 1, clientConnection, spec.dirtyFlag)
    M.onReadUpdateStream(wand, 1, 0, serverConnection)
end

feedWaste(true, true)
M.onUpdate(wand, config.RAISE_DURATION_MS)
for i = 1, 3 do
    near(poses[wandNode].rotation[i], restR[i], "suction keeps the aim rotation")
end
near(poses[wandNode].translation[2], restT[2], "suction moves straight forward")
local extendedZ = poses[wandNode].translation[3]
assert(math.abs(extendedZ - restT[3] - config.WASTE_SUCTION_REACH_METERS) <= config.PULSE_METERS)
assert(wandSpec.pourStream.flowing == false, "suction does not render an outgoing stream")

wand.activeCalls = 0
feedWaste(false)
assert(wand.activeCalls > 0 and wandSpec.wasteTaking == nil, "stop wakes the wand after clearing direction")
M.onUpdate(wand, 0)
near(poses[wandNode].translation[3], extendedZ, "suction stop does not snap the wand back")
M.onUpdate(wand, config.RETURN_DURATION_MS / 2)
near(poses[wandNode].translation[3], (extendedZ + restT[3]) / 2, "suction retracts along its original path")
M.onUpdate(wand, config.RETURN_DURATION_MS / 2)
checkRest(wandNode)

feedWaste(true, false)
feedPour(dispenser, true, 3)
for _, fraction in ipairs({ 0.5, 0.5 }) do
    M.onUpdate(dispenser, config.RAISE_DURATION_MS * fraction)
    M.onUpdate(wand, config.RAISE_DURATION_MS * fraction)
    for i = 1, 3 do
        near(poses[wandNode].rotation[i], poses[dispenserNode].rotation[i], "discharge shares the dispenser rotation")
        near(poses[wandNode].translation[i], poses[dispenserNode].translation[i], "discharge shares the dispenser motion")
    end
end
assert(wandSpec.pourStream.flowing == true, "discharge renders the outgoing stream")

-- Confirmed flow changes are reflected in the presentation of a remote gun.
local adjustable, adjustableSpec = newTool(true, false)
local triggerNode = nextNode + 1
poses[triggerNode] = { rotation = { unpack(restR) } }
adjustableSpec.trigger = { node = triggerNode, rx = restR[1], ry = restR[2], rz = restR[3], progress = 0 }
adjustableSpec.pourStream = {}
feedPour(adjustable, true, nil, 1)
local animationDt = math.max(config.RAISE_DURATION_MS, hold.TRIGGER_MS)
M.onUpdate(adjustable, animationDt)
local fullAngle = math.rad(hold.TRIGGER_DEGREES)
near(poses[triggerNode].rotation[1], restR[1] + fullAngle * 0.1 / 1.25, "low flow partly opens the trigger")
near(adjustableSpec.pourStream.flowFactor, 0.1, "the rendered stream receives the confirmed low flow")
local fluidId = "tool.canister.pourOil"
assert(adjustable.soundOptions[pumpId].pitch < 0 and adjustable.soundOptions[fluidId].volumeScale < 1,
    "low flow lowers the pump pitch and liquid sound level")

feedPour(adjustable, true, nil, #ADS_Config.HAND_TOOLS.OIL_GUN_FLOW_STEPS)
M.onUpdate(adjustable, animationDt)
near(poses[triggerNode].rotation[1], restR[1] + fullAngle, "maximum flow opens the trigger to its modeled limit")
near(adjustableSpec.pourStream.flowFactor, 1.25, "the existing stream responds to a change during the pour")
assert(adjustable.soundOptions[pumpId].pitch > 0 and adjustable.soundOptions[fluidId].volumeScale > 1,
    "higher flow raises the pump pitch and liquid sound level")

feedPour(adjustable, true, nil, 9)
M.onUpdate(adjustable, animationDt)
near(adjustable.soundOptions[pumpId].pitch, 0, "returning to normal flow restores the original pump pitch")
near(adjustable.soundOptions[fluidId].volumeScale, 1, "returning to normal flow restores the original liquid volume")
feedPour(adjustable, false)
M.onUpdate(adjustable, animationDt)
near(poses[triggerNode].rotation[1], restR[1], "the trigger releases completely when the pour stops")
print("ADS_OilGunAnimationTest: PASS")
