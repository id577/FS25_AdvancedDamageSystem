-- Confirmed grease strokes animate on host/remote clients, with a bounded
-- queue, elapsed-time preservation, cleanup and unchanged stream fields.
-- Connection blends into a working grip that persists between doses.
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
    play = function(_, id) if id == "tool.greaseGun" then sounds = sounds + 1 end end,
    stop = function() end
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
ADS_ServicePoints = { isLubricationPointWithinReach = function() return true end }
ADS_Consumables = {
    getGreaseTierByFillType = function() return "ORIGINAL" end,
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
assert(not M.applyGreaseServer(host, vehicle, "chassisLubrication"))
assert(not hostSpec.greaseAnimation.pumping and item.grams == 100, "a rejected stroke has no pose or fluid use")
allowed = true
assert(M.applyGreaseServer(host, vehicle, "chassisLubrication"))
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

-- Each observer starts counting at its own join. An intervening refill
-- must not replay old strokes, even when either counter wraps on the server.
do
    local server, s = newTool(false, false)
    server.isServer = true
    local first, late = {getIsServer = clientConnection.getIsServer}, {getIsServer = clientConnection.getIsServer}
    local a, sa = newTool(true, false)
    local b, sb = newTool(true, false)
    local function join(peer, client)
        tokens, cursor = {}, 1
        M.onWriteStream(server, 1, peer)
        M.onReadStream(client, 1, serverConnection)
        assert(cursor == #tokens + 1 and #tokens == 1, "idle gun initial stream stays unchanged")
    end
    local function update(peer, client, mask)
        tokens, cursor = {}, 1
        M.onWriteUpdateStream(server, 1, peer, mask)
        M.onReadUpdateStream(client, 1, 0, serverConnection)
        assert(cursor == #tokens + 1 and #tokens == (mask == 0 and 1 or 7))
    end
    join(first, a)
    s.gunGreaseKnown, s.gunGrams, s.gunTierIndex = true, 376, 1
    s.greaseStrokeCount, s.greaseReloadCount = 3, 255
    update(first, a, s.dirtyFlag)
    M.onUpdate(a, duration * 4)
    local before = sounds
    join(late, b)
    update(late, b, 0)
    s.greaseReloadCount, s.gunGrams = 0, 400
    update(first, a, s.dirtyFlag)
    update(late, b, s.dirtyFlag)
    assert(sa.gunGrams == 400 and sb.gunGrams == 400 and sb.greaseReloadCount == 1)
    assert(sounds == before and not sa.greaseAnimation.pumping and not sb.greaseAnimation.pumping,
        "reload alone never animates earlier strokes")
    s.greaseStrokeCount = 4
    update(first, a, s.dirtyFlag)
    update(late, b, s.dirtyFlag)
    update(late, b, s.dirtyFlag)
    assert(sounds == before + 2 and sa.greaseAnimation.pumping and sb.greaseAnimation.pumping)
    assert(sa.greaseAnimation.queuedStrokes == 0 and sb.greaseAnimation.queuedStrokes == 0)
    M.onUpdate(b, duration * 2)
    s.greaseStrokeCount, s.greaseReloadCount = 255, 7
    join(late, b)
    s.greaseStrokeCount = 0
    update(late, b, s.dirtyFlag)
    assert(sounds == before + 3 and sb.greaseAnimation.pumping and sb.greaseAnimation.queuedStrokes == 0,
        "the first real stroke across 255 to 0 plays exactly once after rejoin")
    assert(sb.greaseReloadCount == 0 and s.greaseReloadCount == 7, "no historical refill on first stroke")
end

-- A held-use session owns the base grip, while confirmed strokes add their
-- small effort on top. Neither a pause nor the end of a stroke stands it up.
local useConfig = ADS_Config.HAND_TOOLS.GREASE_USE
local grip = ADS_Config.HAND_TOOLS.GREASE_USE_ANIMATION
ADS_HandToolSyncEvent = {send=function(_,state) assert(state=="greaseStop") end}
local work, workSpec, workNode = newTool()
local workTarget = {spec_AdvancedDamageSystem={}}
workSpec.activatePressed, workSpec.raycastVehicle = true, workTarget
-- The owner keeps aiming at the greased point.
ADS_ServicePointHud = {getGreaseTarget = function()
    return workTarget, workSpec.greaseUse ~= nil and workSpec.greaseUse.key or nil
end}
M.applyGreaseUseState(work,true,workTarget)
M.onUpdate(work,useConfig.CONNECT_MS/2)
near(poses[workNode].rotation[1],restR[1]+math.rad(grip.PITCH_DEGREES)*.5,"connection smoothly pitches the gun forward")
near(poses[workNode].rotation[3],restR[3],"connection never rolls the gun sideways")
near(poses[workNode].rotation[2],restR[2],"connection never yaws the gun sideways")
near(poses[workNode].translation[3],restT[3]-grip.FORWARD_METERS*.5,"connection reaches forward smoothly")
M.onUpdate(work,useConfig.CONNECT_MS/2)
local workPitch, workZ = poses[workNode].rotation[1], poses[workNode].translation[3]
near(workPitch,restR[1]+math.rad(grip.PITCH_DEGREES),"fully connected forward grip")
local settledGripWrites = writes
M.onUpdate(work,300)
assert(writes==settledGripWrites,"a steady grip needs no repeated local transform writes")
feedCount(work,1)
M.onUpdate(work,config.PRESS_DURATION_MS/2)
near(poses[workNode].rotation[3],restR[3],"a squeeze cannot introduce sideways roll")
near(poses[workNode].rotation[1],workPitch+math.rad(config.TILT_DEGREES)*.5,"pump effort composes with the forward pitch")
near(poses[workNode].translation[3],workZ-config.FORWARD_METERS*.5,"stroke reach adds to the connection reach")
M.onUpdate(work,duration-config.PRESS_DURATION_MS/2)
assert(not workSpec.greaseAnimation.pumping)
near(poses[workNode].rotation[1],workPitch,"stroke completion keeps the forward inclination")
near(poses[workNode].translation[3],workZ,"stroke completion keeps the base reach")
M.applyGreaseUseState(work,false,nil)
M.onUpdate(work,useConfig.DISCONNECT_MS/2)
near(poses[workNode].rotation[1],restR[1]+math.rad(grip.PITCH_DEGREES)*.5,"disconnect smoothly releases the forward grip")
M.onUpdate(work,useConfig.DISCONNECT_MS/2)
checkRest(workNode)

-- Releasing early starts from the rendered partial tilt. Reattaching during
-- the return starts from that pose instead of snapping to the upright grip.
M.applyGreaseUseState(work,true,workTarget)
M.onUpdate(work,useConfig.CONNECT_MS/4)
local partialPitch, partialZ = poses[workNode].rotation[1], poses[workNode].translation[3]
M.applyGreaseUseState(work,false,nil)
M.onUpdate(work,0)
near(poses[workNode].rotation[1],partialPitch,"short release has no rotation discontinuity")
near(poses[workNode].translation[3],partialZ,"short release has no reach discontinuity")
M.onUpdate(work,useConfig.DISCONNECT_MS/4)
local returningPitch, returningZ = poses[workNode].rotation[1], poses[workNode].translation[3]
M.applyGreaseUseState(work,true,workTarget)
M.onUpdate(work,0)
near(poses[workNode].rotation[1],returningPitch,"reattaching keeps the visible partial forward tilt")
near(poses[workNode].translation[3],returningZ,"reattaching keeps the visible partial reach")
M.onUpdate(work,useConfig.CONNECT_MS/2)
assert(poses[workNode].rotation[1]<returningPitch,"reattaching continues toward the forward grip")
M.onHeldEnd(work)
checkRest(workNode)

local observer, observerSpec, observerNode = newTool(true,false)
M.applyGreaseUseState(observer,true,workTarget,useConfig.CONNECT_MS)
M.onUpdate(observer,0)
near(poses[observerNode].rotation[1],workPitch,"late observer immediately sees the attached forward grip")
near(poses[observerNode].translation[3],restT[3],"observer's tool stays anchored to its carrier's hand")
M.onDelete(observer)
checkRest(observerNode)

-- The coupler connects once and stays pinned while the body/lever pumps,
-- including the pauses between strokes; release has its own transition.
local held, heldSpec, heldRoot = newTool(true, false)
local coupler, target, levelParent = 3000, 3001, 3002
local worldOffset = {0,0,0}
local rootYaw, rootScale, parentPitch = 0, 1, 0
heldSpec.greaseAnimation.rx,heldSpec.greaseAnimation.ry,heldSpec.greaseAnimation.rz=0,0,0
poses[heldRoot].rotation={0,0,0}
local function parentVector(x,y,z,inverse)
    local a=inverse and -parentPitch or parentPitch
    local c,s=math.cos(a),math.sin(a)
    return x,c*y-s*z,s*y+c*z
end
local function toWorldVector(x,y,z)
    local c,s=math.cos(poses[heldRoot].rotation[1]),math.sin(poses[heldRoot].rotation[1])
    y,z=c*y-s*z,s*y+c*z
    local c,s = math.cos(rootYaw),math.sin(rootYaw)
    return parentVector((c*x+s*z)*rootScale,y*rootScale,(-s*x+c*z)*rootScale)
end
local function toLocalVector(x,y,z)
    x,y,z=parentVector(x,y,z,true)
    local c,s = math.cos(rootYaw),math.sin(rootYaw)
    x,y,z=(c*x-s*z)/rootScale,y/rootScale,(s*x+c*z)/rootScale
    c,s=math.cos(poses[heldRoot].rotation[1]),math.sin(poses[heldRoot].rotation[1])
    return x,c*y+s*z,-s*y+c*z
end
poses[coupler] = { rotation = {0,0,0}, translation = {0,0,0} }
poses[target] = { rotation = {0,0,0}, translation = {0.05,0.45,0} }
poses[levelParent] = {translation={0,0,0}}
local function position(id)
    local p = poses[id].translation
    if id == coupler then
        local rx,ry,rz=position(heldRoot)
        local x,y,z = toWorldVector(unpack(p))
        return x+rx,y+ry,z+rz
    end
    local x,y,z=parentVector(unpack(p))
    return x+worldOffset[1], y+worldOffset[2], z+worldOffset[3]
end
getWorldTranslation = position
localToWorld = function(id, x, y, z)
    if id == heldRoot then x,y,z = toWorldVector(x,y,z) end
    if id == levelParent then x,y,z=parentVector(x,y,z) end
    local a,b,c = position(id); return a+x,b+y,c+z
end
worldToLocal = function(id, x, y, z)
    local a,b,c = position(id)
    if id == heldRoot then return toLocalVector(x-a,y-b,z-c) end
    if id == levelParent then return parentVector(x-a,y-b,z-c,true) end
    return x-a,y-b,z-c
end
localToLocal=function(from,to,x,y,z)
    if from==to then return x,y,z end
    return worldToLocal(to,localToWorld(from,x,y,z))
end
getParent=function(node) assert(node==heldRoot); return levelParent end
localDirectionToWorld = function(_, x,y,z) return x,y,z end
worldDirectionToLocal = function(id, x,y,z)
    if id == heldRoot then return toLocalVector(x,y,z) end
    return x,y,z
end
setDirection = function(node,x,y,z) poses[node].direction={x,y,z} end
setScale = function() end
ADS_Audio.stop = function() end
heldSpec.greaseHose = { root = heldRoot, coupler = coupler, target = target,
    segments = {}, params = {}, start = {0,0,0}, rest = {0,-0.1,0}, curve = {},
    length = 1, segmentLength = 1, attach = 0 }
for i=1,12 do
    local n=3100+i
    poses[n]={rotation={0,0,0},translation={0,0,0}}
    heldSpec.greaseHose.segments[i],heldSpec.greaseHose.params[i]=n,i/12
end
local useConfig = ADS_Config.HAND_TOOLS.GREASE_USE
M.applyGreaseUseState(held, true, vehicle)
M.onUpdate(held, useConfig.CONNECT_MS/2)
near(heldSpec.greaseHose.attach, 0.5, "half-connected hose")
local hose = heldSpec.greaseHose
local h, tip = hose.bendPoint, poses[coupler].translation
local vx, vy, vz = tip[1]-h[1], tip[2]-h[2], tip[3]-h[3]
local bendAngle=ADS_Config.HAND_TOOLS.GREASE_HOSE.CONNECT_BEND_DEGREES
near(-vy/math.sqrt(vx*vx+vy*vy+vz*vz),math.cos(math.rad(bendAngle)),
    "straight tail makes sixty degrees with the body")
assert(tip[1]<h[1],"first fold goes forward in body space even when the target lies on the other side")
local foldedTip={unpack(tip)}
local foldedAxis={unpack(poses[coupler].direction)}
near(-foldedAxis[2],math.cos(math.rad(bendAngle)),"coupler follows the sixty-degree straight tail")
local oldTarget={unpack(poses[target].translation)}
poses[target].translation={-.4,.3,.2}
M.onUpdate(held,0)
for i=1,3 do near(poses[coupler].translation[i],foldedTip[i],"first bend is independent of target placement") end
poses[target].translation=oldTarget

-- All three phases meet without snapping. The straightening phase holds
-- the tip in place while bringing the only bend back to the outlet.
local hoseConfig=ADS_Config.HAND_TOOLS.GREASE_HOSE
for _,boundary in ipairs({hoseConfig.CONNECT_FOLD_SHARE,hoseConfig.CONNECT_STRAIGHTEN_SHARE}) do
    heldSpec.greaseUse.elapsed=useConfig.CONNECT_MS*(boundary-.00001)
    M.onUpdate(held,0)
    local beforeTip={unpack(poses[coupler].translation)}
    local beforeAxis={unpack(poses[coupler].direction)}
    heldSpec.greaseUse.elapsed=useConfig.CONNECT_MS*(boundary+.00001)
    M.onUpdate(held,0)
    for i=1,3 do
        assert(math.abs(poses[coupler].translation[i]-beforeTip[i])<1e-6,"phase boundary has no position snap")
        assert(math.abs(poses[coupler].direction[i]-beforeAxis[i])<1e-6,"phase boundary has no rotation snap")
    end
end
heldSpec.greaseUse.elapsed=useConfig.CONNECT_MS*.6
M.onUpdate(held,0)
local straighteningTip={unpack(poses[coupler].translation)}
poses[target].translation={-.4,.3,.2}
M.onUpdate(held,0)
for i=1,3 do near(poses[coupler].translation[i],straighteningTip[i],"straightening does not reach toward the target yet") end
poses[target].translation=oldTarget
local middleArm=math.abs(hose.bendPoint[1])
heldSpec.greaseUse.elapsed=useConfig.CONNECT_MS*.7
M.onUpdate(held,0)
near(math.abs(hose.bendPoint[1]),hoseConfig.CONNECT_BASE_ARM,"bend returns to the base before reaching")
assert(math.abs(hose.bendPoint[1])<middleArm,"straightening brings the bend toward the base")
heldSpec.greaseUse.elapsed=useConfig.CONNECT_MS*.85
M.onUpdate(held,0)
local function sidewaysDistance(p)
    local x=hose.start[1]-hoseConfig.CONNECT_BASE_ARM
    return math.sqrt((p[1]-x)^2+(p[3]-hose.start[3])^2)
end
assert(sidewaysDistance(poses[coupler].translation)<sidewaysDistance(foldedTip),"second phase guides the coupler onto the barrel axis")
local axis=poses[coupler].direction
near(axis[1]^2+axis[2]^2+axis[3]^2,1,"coupler direction stays normalized while straightening")
-- Sample the actual 12-piece rendered chain for targets in different 3D
-- directions. All nonzero turn normals must agree: a reversal is an S bend.
for _,testTarget in ipairs({oldTarget,{-.3,.15,.2},{0,-.02,-.04}}) do
    poses[target].translation=testTarget
    for sample=1,100 do
        heldSpec.greaseUse.elapsed=useConfig.CONNECT_MS*sample/100
        M.onUpdate(held,0)
        local previous,normal=nil,nil
        for _,segment in ipairs(hose.segments) do
            local d=poses[segment].direction
            if previous~=nil then
                local x=previous[2]*d[3]-previous[3]*d[2]
                local y=previous[3]*d[1]-previous[1]*d[3]
                local z=previous[1]*d[2]-previous[2]*d[1]
                if x*x+y*y+z*z>1e-12 then
                    if normal~=nil then
                        assert(normal[1]*x+normal[2]*y+normal[3]*z>=0,"rendered hose must never acquire a reverse bend")
                    else normal={x,y,z} end
                end
            end
            previous=d
        end
    end
end
poses[target].translation=oldTarget
M.onUpdate(held,0)
near(heldSpec.greaseHose.attach, 1, "fully connected hose")
near(math.abs(hose.bendPoint[1]),hoseConfig.CONNECT_BASE_ARM,"attached hose bends only at the outlet")
local function checkParallel()
    local endpoint, bend=poses[coupler].translation, hose.bendPoint
    near(endpoint[1],bend[1],"coupler stays in line with barrel X")
    near(endpoint[3],bend[3],"coupler stays in line with barrel Z")
    assert(endpoint[2]>bend[2],"the hose extends forward from the outlet")
    local d=poses[coupler].direction
    near(d[1],0,"coupler does not point sideways")
    near(d[2],1,"coupler points along the barrel")
    near(d[3],0,"coupler does not bend out of plane")
end
checkParallel()
feedCount(held, 1)
M.onUpdate(held, config.PRESS_DURATION_MS)
checkParallel()
M.onUpdate(held, useConfig.STROKE_INTERVAL_MS)
checkParallel()
assert(not heldSpec.greaseAnimation.pumping and heldSpec.greaseHose.attach == 1,
    "hose remains connected between strokes")
for i,angle in ipairs({-.4,.35,0}) do
    parentPitch=angle
    M.onUpdate(held,0)
    checkParallel()
    feedCount(held,1+i)
    M.onUpdate(held,config.PRESS_DURATION_MS)
    checkParallel()
    M.onUpdate(held,config.RETURN_DURATION_MS)
    checkParallel()
end
M.applyGreaseUseState(held, false, nil)
M.onUpdate(held, useConfig.DISCONNECT_MS/2)
near(heldSpec.greaseHose.attach, 0.5, "half-disconnected hose")
M.onUpdate(held, useConfig.DISCONNECT_MS/2)
assert(heldSpec.greaseUse == nil and heldSpec.greaseHose.attach == 0)

-- Free hose lag settles slowly and monotonically, without ringing. The
-- exact damping step gives the same response at different frame rates.
local cfgHose = ADS_Config.HAND_TOOLS.GREASE_HOSE
local x,y,z = localToWorld(heldRoot, unpack(hose.rest))
local displacement = cfgHose.MAX_SWING * 0.5
hose.state = {x=displacement, y=-cfgHose.GRAVITY/cfgHose.RESPONSE_RATE^2, z=0,
    vx=0, vy=0, vz=0, lastX=x, lastY=y, lastZ=z}
local initialState = {x=hose.state.x,y=hose.state.y,z=hose.state.z,
    vx=0,vy=0,vz=0,lastX=x,lastY=y,lastZ=z}
M.onUpdate(held, 100)
assert(hose.state.x > displacement*0.75 and hose.state.x < displacement, "brief motion leaves a gentle slow lag")
local previous = hose.state.x
for _ = 1, 9 do
    M.onUpdate(held, 100)
    assert(hose.state.x >= 0 and hose.state.x <= previous, "free hose does not oscillate around rest")
    previous = hose.state.x
end
local smallStep = hose.state.x
hose.state = initialState
M.onUpdate(held, 1000)
near(hose.state.x, smallStep, "free-hose damping is independent of frame size")

-- Feed actual hand motion into the solver. A one-millimetre nudge must not
-- snap the coupler to its limit; small continuous motions remain proportional.
local function resetMotion()
    poses[heldRoot].translation = {unpack(restT)}
    hose.state = nil
    M.onUpdate(held, 0)
end
local function moveHand(delta, dt)
    poses[heldRoot].translation[1] = poses[heldRoot].translation[1] + delta
    M.onUpdate(held, dt)
    return math.abs(poses[coupler].translation[1] - hose.rest[1])
end
resetMotion()
local immediate = moveHand(0.001, 16)
local peak = immediate
for _ = 1, 60 do peak = math.max(peak, moveHand(0,16)) end
assert(immediate < 0.00005 and peak < 0.0002 and peak > 0.000001,
    "a 1 mm nudge produces a tiny, gradual response, not a full-amplitude snap")
local function continuousMotion(delta)
    resetMotion()
    local maximum = 0
    for _ = 1, 120 do maximum = math.max(maximum, moveHand(delta, 16)) end
    return maximum
end
local tiny, small = continuousMotion(0.0001), continuousMotion(0.001)
assert(small < cfgHose.MAX_SWING*0.55, "continuous millimetre movements stay away from the travel limit")
assert(small > tiny*7 and small < tiny*11, "response scales with hand movement")
local originResponse = small
worldOffset = {10000,50,-10000}
near(continuousMotion(0.001), originResponse, "response is independent of map coordinates")
worldOffset = {0,0,0}
resetMotion()
moveHand(0.01,0)
for _ = 1,10 do moveHand(0,100) end
local fineFrames = poses[coupler].translation[1]
resetMotion()
moveHand(0.01,0)
moveHand(0,1000)
near(poses[coupler].translation[1], fineFrames, "movement impulse is frame-rate independent")
moveHand(1,16)
near(poses[coupler].translation[1], hose.rest[1], "camera teleport resets the reference without kicking the hose")
rootScale = 1.5
hose.rest[1] = -0.08 -- real model's coupler is offset from the yaw axis
resetMotion()
local turnResponse = 0
for _ = 1,30 do
    rootYaw = rootYaw+0.001
    M.onUpdate(held,16)
    local p = poses[coupler].translation
    turnResponse = math.max(turnResponse,math.sqrt((p[1]-hose.rest[1])^2+(p[3]-hose.rest[3])^2)*rootScale)
end
assert(turnResponse > 0 and turnResponse < 0.0008,
    "small camera turns on the scaled gun produce small motion, not a limit snap")
local limit = cfgHose.MAX_SWING
cfgHose.MAX_SWING = 0
moveHand(0.001,16)
near(poses[coupler].translation[1], hose.rest[1], "zero swing limit remains finite and suppresses inertial motion")
cfgHose.MAX_SWING = limit

print("ADS_GreaseGunAnimationTest: PASS")
