-- Client canister pose: server-confirmed start/stop, frame-independent
-- transitions, interruption cleanup and isolation from other held items.
-- Run from the mod root: python tests/run_tests.py ADS_CanisterAnimationTest.lua

g_currentModName = "ADS"
dofile("scripts/ADS_Config.lua")
local config = ADS_Config.HAND_TOOLS.CANISTER_POUR_ANIMATION
local specName = "spec_ADS.adsCanisterHandTool"
local fluid = { bodyNode = "bodyMotor", labelNode = "labelMotorLizard" }
ADS_Canisters = {
    FLUIDS = { motorOil = fluid },
    isCaseToolHandTool = function() return false end,
    getFluidInfo = function() return fluid end,
    requestPourStop = function() end,
    cancelInstall = function() end,
    onProxyLostServer = function() end
}

local rotations, rotationWrites = {}, 0
function getRotation(node)
    local pose = rotations[node] or { 0, 0, 0 }
    return unpack(pose)
end
function setRotation(node, rx, ry, rz)
    rotations[node] = { rx, ry, rz }
    rotationWrites = rotationWrites + 1
end
function setVisibility() end
I3DUtil = { indexToObject = function(_, key, mappings) return mappings[key] end }
function streamReadBool(stream) return table.remove(stream, 1) end
function streamReadFloat32(stream) return table.remove(stream, 1) end
function streamWriteBool(stream, value) stream[#stream + 1] = value; return value end
function streamWriteFloat32(stream, value) stream[#stream + 1] = value end
bit32 = { btest = function(mask, flag) return mask == flag end }

dofile("scripts/items/ADS_CanisterHandTool.lua")
local M = adsCanisterHandTool
local nextNode = 100
local function newTool(kind, isClient)
    nextNode = nextNode + 3
    local tool = {
        isClient = isClient ~= false,
        isServer = false,
        components = {},
        i3dMappings = { pourPivot = nextNode },
        specializationNames = {},
        held = true,
        activeCalls = 0,
        getNextDirtyFlag = function() return 1 end,
        getIsHeld = function(self) return self.held end,
        getCarryingPlayer = function() return {} end,
        raiseActive = function(self) self.activeCalls = self.activeCalls + 1 end
    }
    if kind ~= "part" then
        tool.i3dMappings.bodyMotor = nextNode + 1
        tool.i3dMappings.labelMotorLizard = nextNode + 2
    end
    if kind == "tool" then
        tool.specializationNames = { "ADS.adsHandTools" }
    end
    M.onLoad(tool)
    return tool, tool[specName]
end

local connection = { getIsServer = function() return true end }
local function feedPour(tool, pouring)
    local packet = { true, 7, pouring }
    if pouring then
        packet[#packet + 1] = 3
        packet[#packet + 1] = 10
    end
    M.onReadUpdateStream(tool, packet, 0, connection)
    assert(#packet == 0, "the update reader consumes exactly the existing wire format")
end

local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-9, message)
end
local function angle(tool)
    return getRotation(tool.i3dMappings.pourPivot)
end

local tool, spec = newTool()
local writesAtRest = rotationWrites
M.onUpdate(tool, 100)
assert(rotationWrites == writesAtRest, "idle pose does no per-frame transform work")
spec.pourRequested = true
M.onUpdate(tool, 100)
near(angle(tool), 0, "a request alone cannot animate an unconfirmed pour")

feedPour(tool, true)
local tilt = math.rad(config.TILT_DEGREES)
M.onUpdate(tool, config.TILT_DURATION_MS / 2)
near(angle(tool), tilt / 2, "halfway into the tilt")
M.onUpdate(tool, config.TILT_DURATION_MS / 2)
near(angle(tool), tilt, "full pour pose")
local writesAtHold = rotationWrites
M.onUpdate(tool, 100)
assert(rotationWrites == writesAtHold, "holding the pour pose does not rewrite its rotation")
assert(spec.fillLevel == 7 and spec.pourLevel == 3 and spec.pourCapacity == 10,
    "pose updates leave synchronized fluid data alone")

tool.activeCalls = 0
feedPour(tool, false)
assert(tool.activeCalls > 0, "a remote stop wakes the tool for its return transition")
near(angle(tool), tilt, "streamed stop cannot snap the pose")
M.onUpdate(tool, config.RETURN_DURATION_MS / 2)
near(angle(tool), tilt / 2, "halfway back to rest")
assert(tool.activeCalls > 1, "the return keeps remote tools active until it finishes")
M.onUpdate(tool, config.RETURN_DURATION_MS / 2)
near(angle(tool), 0, "the return ends exactly at rest")
local writesAfterReturn = rotationWrites
M.onUpdate(tool, 100)
assert(rotationWrites == writesAfterReturn, "settled tools stop updating the pose")

-- Reverse a partial tilt and resume during the return without a pose jump.
feedPour(tool, true)
M.onUpdate(tool, config.TILT_DURATION_MS * 0.4)
local partialAngle = angle(tool)
feedPour(tool, false)
near(angle(tool), partialAngle, "early release leaves the current pose intact")
M.onUpdate(tool, config.RETURN_DURATION_MS * 0.1)
assert(angle(tool) > 0 and angle(tool) < partialAngle, "an early stop returns from the partial pose")
local returningAngle = angle(tool)
feedPour(tool, true)
near(angle(tool), returningAngle, "restarting mid-return leaves the current pose intact")
M.onUpdate(tool, config.TILT_DURATION_MS)
near(angle(tool), tilt, "restarting reaches the full tilt")

-- dt controls elapsed time, independently of how many frames run.
local smallFrames = newTool()
local largeFrames = newTool()
feedPour(smallFrames, true)
feedPour(largeFrames, true)
for i = 1, 25 do M.onUpdate(smallFrames, config.TILT_DURATION_MS / 50) end
M.onUpdate(largeFrames, config.TILT_DURATION_MS / 2)
near(angle(smallFrames), angle(largeFrames), "tilt is frame-independent")
feedPour(smallFrames, false)
feedPour(largeFrames, false)
for i = 1, 10 do M.onUpdate(smallFrames, config.RETURN_DURATION_MS / 50) end
M.onUpdate(largeFrames, config.RETURN_DURATION_MS / 5)
near(angle(smallFrames), angle(largeFrames), "return is frame-independent")
M.onUpdate(largeFrames, 10000)
near(angle(largeFrames), 0, "a long frame cannot overshoot rest")

-- Losing the held item restores it immediately, even before the stop arrives.
M.onHeldEnd(tool)
near(angle(tool), 0, "putting the tool away restores the pivot")
assert(spec.pourAnimation.progress == 0)
tool.held = false
M.onUpdate(tool, 1000)
near(angle(tool), 0, "a delayed pour packet cannot reanimate a hidden tool")
tool.held = true
M.onUpdate(tool, config.TILT_DURATION_MS)
M.onCarryingPlayerChanged(tool, nil, {})
near(angle(tool), 0, "losing the holder restores the pivot")
M.onUpdate(tool, config.TILT_DURATION_MS)
spec.isReleased = true
M.onUpdate(tool, 16)
near(angle(tool), 0, "released proxies cannot stay tilted")
spec.isReleased = false
M.onUpdate(tool, config.TILT_DURATION_MS)
M.onDelete(tool)
near(angle(tool), 0, "deleting the tool restores the pivot")

-- The pose remembers the I3D rest rotation instead of assuming zero.
local rotated, rotatedSpec = newTool()
rotatedSpec.pourAnimation.rx = 0.1
rotatedSpec.pourAnimation.ry = 0.2
rotatedSpec.pourAnimation.rz = 0.3
feedPour(rotated, true)
M.onUpdate(rotated, config.TILT_DURATION_MS)
near(angle(rotated), 0.1 + tilt, "tilt is relative to the rest rotation")
M.onHeldEnd(rotated)
local rx, ry, rz = getRotation(rotated.i3dMappings.pourPivot)
near(rx, 0.1, "rest X restored")
near(ry, 0.2, "rest Y preserved")
near(rz, 0.3, "rest Z preserved")

for _, kind in ipairs({ "part", "tool" }) do
    local other, otherSpec = newTool(kind)
    assert(otherSpec.pourAnimation == nil, "other item proxies have no pour animation")
    otherSpec.isPouring = true
    local writes = rotationWrites
    M.onUpdate(other, 1000)
    assert(rotationWrites == writes, "other items are never tilted")
end
local serverTool, serverSpec = newTool(nil, false)
assert(serverSpec.pourAnimation == nil, "a dedicated server creates no visual animation")

-- Writing a pour still uses the existing dirty/fill/pour/level/capacity block.
local output = {}
rotatedSpec.fillLevel = 7
rotatedSpec.isPouring = true
rotatedSpec.pourLevel = 3
rotatedSpec.pourCapacity = 10
M.onWriteUpdateStream(rotated, output, { getIsServer = function() return false end }, rotatedSpec.dirtyFlag)
assert(#output == 5 and output[1] == true and output[2] == 7 and output[3] == true
    and output[4] == 3 and output[5] == 10, "no animation fields are added to the protocol")

print("ADS_CanisterAnimationTest: PASS")
