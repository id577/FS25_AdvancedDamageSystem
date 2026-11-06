-- Confirmed grease strokes animate on host/remote clients, with a bounded
-- queue, elapsed-time preservation, cleanup and unchanged stream fields.
-- Run: python tests/run_tests.py ADS_GreaseGunAnimationTest.lua

g_currentModName, g_currentModDirectory = "ADS", "/mod/"
g_i18n = { getText = function(_, key) return key end }
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
local config = ADS_Config.HAND_TOOLS.GREASE_STROKE_ANIMATION
local specName = "spec_ADS.adsHandTools"
local duration = config.PRESS_DURATION_MS + config.RETURN_DURATION_MS
local player = { rootNode = 1, camera = { isFirstPerson = true }, getPosition = function() return 0, 0, 0 end }
g_localPlayer = player
local poses, writes, sounds = {}, 0, 0
local restR, restT = { 0.1, 0.2, 0.3 }, { -0.0117173, 0.32997, -0.0000739185 }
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
ADS_Audio = {
    loadToolSamples = function(tool) return tool.adsAudioToolKind == "greaseGun" and { greaseGun = {} } or {} end,
    play = function(_, id) if id == "tool.greaseGun" then sounds = sounds + 1 end end
}
dofile("scripts/items/ADS_HandTools.lua")
local M = adsHandTools
local nextNode = 100
local function newTool(isClient, isLocal, kind)
    nextNode = nextNode + 1
    local node = nextNode
    poses[node] = { rotation = { unpack(restR) }, translation = { unpack(restT) } }
    local owner = isLocal == false and { camera = { isFirstPerson = false } } or player
    local tool = {
        isClient = isClient ~= false, isServer = false, held = true, activeCalls = 0,
        configFileName = kind == "unrelated" and "/mod/objects/unrelated/unrelated.xml"
            or "/mod/objects/greaseGun/greaseGunHand.xml",
        components = {}, i3dMappings = { pumpPivot = node },
        getNextDirtyFlag = function() return 1 end,
        raiseDirtyFlags = function() end,
        getCarryingPlayer = function() return owner end,
        getIsHeld = function(self) return self.held end,
        raiseActive = function(self) self.activeCalls = self.activeCalls + 1 end
    }
    M.onLoad(tool)
    M.onPostLoad(tool)
    return tool, tool[specName], node
end
local tokens, cursor = {}, 1
local function push(kind, value, bits) tokens[#tokens + 1] = { kind, value, bits }; return value end
local function pop(kind, bits)
    local token = tokens[cursor]
    cursor = cursor + 1
    assert(token[1] == kind and token[3] == bits, "stream types and bit widths must match")
    return token[2]
end
function streamWriteBool(_, value) return push("bool", value) end
function streamReadBool() return pop("bool") end
function streamWriteUIntN(_, value, bits) push("uint", value, bits) end
function streamReadUIntN(_, bits) return pop("uint", bits) end
function streamWriteFloat32(_, value) push("float", value) end
function streamReadFloat32() return pop("float") end
bit32 = { btest = function(mask, flag) return mask == flag end }
local serverConnection = { getIsServer = function() return true end }
local clientConnection = { getIsServer = function() return false end }
local function feedCount(tool, count)
    tokens, cursor = {}, 1
    push("bool", true)
    push("uint", count, 8)
    push("float", 0.5)
    push("uint", 0, 8)
    push("bool", false)
    M.onReadUpdateStream(tool, 1, 0, serverConnection)
    assert(cursor == #tokens + 1, "the reader consumes exactly the existing wire format")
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
M.onUpdate(tool, 100)
assert(writes == 0, "idle guns do no pose work")
spec.activatePressed = true
M.onUpdate(tool, 100)
assert(writes == 0, "input alone cannot animate an unconfirmed stroke")
feedCount(tool, 1)
assert(spec.greaseAnimation.pumping and tool.activeCalls > 0 and sounds == 1)
checkRest(node)
M.onUpdate(tool, config.PRESS_DURATION_MS / 2)
near(poses[node].rotation[1], restR[1] + math.rad(config.TILT_DEGREES) / 2, "half press")
near(poses[node].translation[3], restT[3] - config.FORWARD_METERS / 2, "half camera reach")
M.onUpdate(tool, config.PRESS_DURATION_MS / 2)
near(poses[node].rotation[1], restR[1] + math.rad(config.TILT_DEGREES), "full pump effort")
M.onUpdate(tool, config.RETURN_DURATION_MS / 2)
near(poses[node].rotation[1], restR[1] + math.rad(config.TILT_DEGREES) / 2, "half return")
M.onUpdate(tool, config.RETURN_DURATION_MS / 2)
checkRest(node)
assert(not spec.greaseAnimation.pumping)
local settledWrites = writes
feedCount(tool, 1)
M.onUpdate(tool, 100)
assert(writes == settledWrites and sounds == 1, "repeated stream snapshots do not replay a stroke")

feedCount(tool, 2)
M.onUpdate(tool, config.PRESS_DURATION_MS / 2)
local beforeQueue = poses[node].rotation[1]
feedCount(tool, 3)
near(poses[node].rotation[1], beforeQueue, "another stroke queues without snapping the current pose")
assert(spec.greaseAnimation.queuedStrokes == 1)
M.onUpdate(tool, duration - config.PRESS_DURATION_MS / 2 + 25)
near(spec.greaseAnimation.elapsed, 25, "a long frame carries its remainder into the next stroke")
assert(spec.greaseAnimation.pumping and spec.greaseAnimation.queuedStrokes == 0)
feedCount(tool, 200)
assert(spec.greaseAnimation.queuedStrokes == config.MAX_QUEUED_STROKES, "network batches cannot create a long backlog")
M.onUpdate(tool, 10000)
checkRest(node)
assert(not spec.greaseAnimation.pumping and spec.greaseAnimation.queuedStrokes == 0)

local small, smallSpec, smallNode = newTool()
local large, largeSpec, largeNode = newTool()
feedCount(small, 1)
feedCount(large, 1)
for i = 1, 10 do M.onUpdate(small, config.PRESS_DURATION_MS / 20) end
M.onUpdate(large, config.PRESS_DURATION_MS / 2)
near(poses[smallNode].rotation[1], poses[largeNode].rotation[1], "press is independent of FPS")
near(poses[smallNode].translation[3], poses[largeNode].translation[3], "reach is independent of FPS")
M.onUpdate(small, config.PRESS_DURATION_MS / 2)
M.onUpdate(large, config.PRESS_DURATION_MS / 2)
for i = 1, 10 do M.onUpdate(small, config.RETURN_DURATION_MS / 20) end
M.onUpdate(large, config.RETURN_DURATION_MS / 2)
near(poses[smallNode].rotation[1], poses[largeNode].rotation[1], "return is independent of FPS")

local remote, remoteSpec, remoteNode = newTool(true, false)
remoteSpec.greaseStrokeCount = 255
feedCount(remote, 0)
assert(remoteSpec.greaseAnimation.pumping and remoteSpec.greaseAnimation.queuedStrokes == 0,
    "counter wrap is one stroke")
M.onUpdate(remote, config.PRESS_DURATION_MS)
near(poses[remoteNode].translation[3], restT[3], "remote grip cannot slide out of the hand")
near(poses[remoteNode].rotation[1], restR[1] + math.rad(config.TILT_DEGREES), "remote clients see the pump motion")
M.onUpdate(remote, config.RETURN_DURATION_MS)
checkRest(remoteNode)

feedCount(tool, 201)
M.onUpdate(tool, config.PRESS_DURATION_MS)
M.onHeldEnd(tool)
checkRest(node)
assert(not spec.greaseAnimation.pumping and spec.greaseAnimation.queuedStrokes == 0)
tool.held = false
feedCount(tool, 202)
M.onUpdate(tool, 100)
assert(not spec.greaseAnimation.pumping, "late packets do not animate a put-away gun")
tool.held = true
feedCount(tool, 203)
M.onUpdate(tool, config.PRESS_DURATION_MS)
M.onDelete(tool)
checkRest(node)

-- Use the real server handler: refusals do not animate or consume grease;
-- accepted host strokes start the pose without needing a loopback stream.
local allowed = false
ADS_Maintenance = {PROCEDURE_TYPES = {LUBRICATE = "lubricate"}, recordManualService = function() end}
ADS_Consumables = {
    getGreaseTierByFillType = function() return "ORIGINAL" end,
    isPositionNearLubricationSide = function() return true end,
    getLubricationKeysForSide = function() return { "chassisLubrication" } end,
    canAcceptGrease = function() return allowed end,
    addGrease = function(_, _, grams) return grams, 0.5 end,
    raiseDirty = function() end
}
ToolType = { UNDEFINED = 0 }
local item = { grams = 100,
    getFillUnitFillLevel = function(self) return self.grams end,
    getFillUnitCapacity = function() return 400 end,
    getFillUnitFillType = function() return 102 end,
    getOwnerFarmId = function() return 1 end,
    addFillUnitFillLevel = function(self, _, _, delta) self.grams = self.grams + delta end }
local host, hostSpec, hostNode = newTool()
host.isServer = true
host.getCanisterVehicle = function() return item end
local vehicle = { spec_AdvancedDamageSystem = {}, getDistanceToNode = function() return 1 end }
assert(not M.applyGreaseServer(host, vehicle, "front"))
assert(not hostSpec.greaseAnimation.pumping and item.grams == 100, "a rejected stroke has no pose or fluid use")
allowed = true
assert(M.applyGreaseServer(host, vehicle, "front"))
assert(hostSpec.greaseAnimation.pumping and hostSpec.greaseStrokeCount == 1)
near(item.grams, 100 - ADS_Config.HAND_TOOLS.GREASE_STROKE_GRAMS, "actual grease use is unchanged")
M.onUpdate(host, duration)
checkRest(hostNode)

tokens, cursor = {}, 1
M.onWriteUpdateStream(host, 1, clientConnection, hostSpec.dirtyFlag)
assert(#tokens == 7 and tokens[2][3] == 8 and tokens[7][3] == 2, "animation adds no fields to the grease stream")
M.onReadUpdateStream(remote, 1, 0, serverConnection)
assert(cursor == #tokens + 1 and remoteSpec.gunGrams == item.grams, "grease stream remains symmetrical")
local dedicated, dedicatedSpec = newTool(false)
assert(dedicatedSpec.greaseAnimation == nil, "dedicated servers create no visual state")
local unrelated, unrelatedSpec = newTool(true, true, "unrelated")
assert(unrelatedSpec.greaseAnimation == nil, "other hand tools have no grease pump pose")

-- The coupler connects once and stays pinned while the body/lever pumps,
-- including the pauses between strokes; release has its own transition.
local held, heldSpec, heldRoot = newTool(true, false)
local coupler, target = 3000, 3001
poses[coupler] = { rotation = {0,0,0}, translation = {0,0,0} }
poses[target] = { rotation = {0,0,0}, translation = {0.05,0.45,0} }
local function position(id)
    local p = poses[id].translation
    if id == coupler then
        local root = poses[heldRoot].translation
        return p[1]+root[1], p[2]+root[2], p[3]+root[3]
    end
    return unpack(p)
end
getWorldTranslation = position
localToWorld = function(id, x, y, z)
    local a,b,c = position(id); return a+x,b+y,c+z
end
worldToLocal = function(id, x, y, z)
    local a,b,c = position(id); return x-a,y-b,z-c
end
localDirectionToWorld = function(_, x,y,z) return x,y,z end
worldDirectionToLocal = function(_, x,y,z) return x,y,z end
setDirection = function() end
ADS_Audio.stop = function() end
heldSpec.greaseHose = { root = heldRoot, coupler = coupler, target = target,
    segments = {}, params = {}, start = {0,0,0}, rest = {0,0.1,0}, curve = {},
    length = 1, segmentLength = 1, attach = 0 }
local useConfig = ADS_Config.HAND_TOOLS.GREASE_USE
M.applyGreaseUseState(held, true, vehicle)
M.onUpdate(held, useConfig.CONNECT_MS/2)
near(heldSpec.greaseHose.attach, 0.5, "half-connected hose")
local hose = heldSpec.greaseHose
near(hose.bendWeight, 1, "connection reaches a full intermediate elbow")
local h, tip = hose.bendPoint, poses[coupler].translation
local ux, uy, uz = h[1]-hose.start[1], h[2]-hose.start[2], h[3]-hose.start[3]
local vx, vy, vz = tip[1]-h[1], tip[2]-h[2], tip[3]-h[3]
near(ux*vx + uy*vy + uz*vz, 0, "distal half turns ninety degrees at the midpoint")
assert(hose.bendCurveA[10] == hose.bendCurveB[1], "rounded elbow stays continuous")
M.onUpdate(held, useConfig.CONNECT_MS/2)
near(heldSpec.greaseHose.attach, 1, "fully connected hose")
near(hose.bendWeight, 0, "temporary elbow straightens on connection")
local function checkPinned()
    local x,y,z = position(coupler)
    near(x, poses[target].translation[1], "coupler stays on target X")
    near(y, poses[target].translation[2], "coupler stays on target Y")
    near(z, poses[target].translation[3], "coupler stays on target Z")
end
checkPinned()
feedCount(held, 1)
M.onUpdate(held, config.PRESS_DURATION_MS)
checkPinned()
M.onUpdate(held, useConfig.STROKE_INTERVAL_MS)
checkPinned()
assert(not heldSpec.greaseAnimation.pumping and heldSpec.greaseHose.attach == 1,
    "hose remains connected between strokes")
M.applyGreaseUseState(held, false, nil)
M.onUpdate(held, useConfig.DISCONNECT_MS/2)
near(heldSpec.greaseHose.attach, 0.5, "half-disconnected hose")
M.onUpdate(held, useConfig.DISCONNECT_MS/2)
assert(heldSpec.greaseUse == nil and heldSpec.greaseHose.attach == 0)

-- Free hose lag settles slowly and monotonically, without ringing. The
-- exact damping step gives the same response at different frame rates.
local cfgHose = ADS_Config.HAND_TOOLS.GREASE_HOSE
local x,y,z = localToWorld(heldRoot, unpack(hose.rest))
hose.state = {x=x+0.02, y=y-cfgHose.GRAVITY/cfgHose.RESPONSE_RATE^2, z=z, vx=0, vy=0, vz=0}
local initialState = {x=hose.state.x,y=hose.state.y,z=hose.state.z,vx=0,vy=0,vz=0}
M.onUpdate(held, 100)
assert(hose.state.x > x+0.015 and hose.state.x < x+0.02, "brief motion leaves a gentle slow lag")
local previous = hose.state.x
for _ = 1, 9 do
    M.onUpdate(held, 100)
    assert(hose.state.x >= x and hose.state.x <= previous, "free hose does not oscillate around rest")
    previous = hose.state.x
end
local smallStep = hose.state.x
hose.state = initialState
M.onUpdate(held, 1000)
near(hose.state.x, smallStep, "free-hose damping is independent of frame size")

print("ADS_GreaseGunAnimationTest: PASS")
