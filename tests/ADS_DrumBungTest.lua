-- Whatever pours into a drum ends at its open large bung, whichever side the player stands on.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
local config = ADS_Config.HAND_TOOLS.DRUM_BUNG

-- A small scene graph: every node keeps its translation and rotation matrix in its parent.
local function mul(a, b)
    local r = {}
    for i = 1, 3 do
        r[i] = {}
        for j = 1, 3 do r[i][j] = a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j] end
    end
    return r
end
local function apply(m, x, y, z)
    return m[1][1] * x + m[1][2] * y + m[1][3] * z, m[2][1] * x + m[2][2] * y + m[2][3] * z,
        m[3][1] * x + m[3][2] * y + m[3][3] * z
end
local function transposed(m)
    return {{m[1][1], m[2][1], m[3][1]}, {m[1][2], m[2][2], m[3][2]}, {m[1][3], m[2][3], m[3][3]}}
end
local function pitchYaw(degX, degY)
    local a, b = math.rad(degX or 0), math.rad(degY or 0)
    local rx = {{1, 0, 0}, {0, math.cos(a), -math.sin(a)}, {0, math.sin(a), math.cos(a)}}
    local ry = {{math.cos(b), 0, math.sin(b)}, {0, 1, 0}, {-math.sin(b), 0, math.cos(b)}}
    return mul(ry, rx)
end
local function newNode(parent, x, y, z, degX, degY)
    return {parent = parent, t = {x or 0, y or 0, z or 0}, r = pitchYaw(degX, degY), children = {}}
end
local function world(node)
    if node.parent == nil then return node.r, node.t end
    local r, t = world(node.parent)
    local x, y, z = apply(r, unpack(node.t))
    return mul(r, node.r), {x + t[1], y + t[2], z + t[3]}
end
function localToWorld(node, x, y, z)
    local r, t = world(node)
    x, y, z = apply(r, x, y, z)
    return x + t[1], y + t[2], z + t[3]
end
function worldToLocal(node, x, y, z)
    local r, t = world(node)
    return apply(transposed(r), x - t[1], y - t[2], z - t[3])
end
function localDirectionToWorld(node, x, y, z) return apply((world(node)), x, y, z) end
function worldDirectionToLocal(node, x, y, z) return apply(transposed((world(node))), x, y, z) end
function localToLocal(from, to, x, y, z) return worldToLocal(to, localToWorld(from, x, y, z)) end
function localDirectionToLocal(from, to, x, y, z) return worldDirectionToLocal(to, localDirectionToWorld(from, x, y, z)) end
function getWorldTranslation(node) return localToWorld(node, 0, 0, 0) end
function getParent(node) return node.parent end
function getTranslation(node) return unpack(node.t) end
function setTranslation(node, x, y, z) node.t = {x, y, z} end
function setDirection(node, x, y, z, ux, uy, uz)
    local sx, sy, sz = uy * z - uz * y, uz * x - ux * z, ux * y - uy * x
    node.r = {{sx, ux, x}, {sy, uy, y}, {sz, uz, z}}
end
-- The matrix stands in for the quaternion; the slerp only has to keep both ends.
function getQuaternion(node) return node.r, 0, 0, 0 end
function setQuaternion(node, r) node.r = r end
function setRotation(node, x, y, z) node.turn = y end
MathUtil = {slerpQuaternionShortestPath = function(a, _, _, _, b, _, _, _, t) return t < 0.5 and a or b, 0, 0, 0 end}
function math.clamp(value, low, high) return math.min(math.max(value, low), high) end
function entityExists(node) return node ~= nil and not node.deleted end
function delete(node) node.deleted = true end
function link(parent, node) node.parent = parent end
function getChildAt(node, index) return node.children[index + 1] end

-- ---- the drum
local present, pumped, live, released = true, false, {}, 0
local drumNode = newNode(nil, 5, 0.144, -3, 0, 70)
local socket = {index = 2, node = newNode(drumNode, -0.00065, 0.91934, 0.19730)}
local pallet = {}
ADS_BarrelPallet = {isDrumPresent = function(item, index) return item == pallet and present and index == 2 end,
    hasPump = function() return pumped end, getPumpSockets = function() return {{}, socket} end}
ADS_Utils = {isHeadlessServer = function() return false end}
g_client, g_time = {}, 1000
function clone(node)
    local copy = newNode(nil)
    copy.children = {newNode(copy), newNode(copy)}
    live[#live + 1] = copy
    return copy
end
g_i3DManager = {loadSharedI3DFile = function(_, name)
        assert(name == "objects/oilBarrel/drumBung.i3d")
        return {children = {{}}}, 9
    end, releaseSharedI3DFile = function(_, id) assert(id == 9); released = released + 1 end}
dofile("scripts/items/ADS_DrumBung.lua")
local B = ADS_DrumBung

local function near(a, b, what) assert(math.abs(a - b) < 1e-6, (what or "") .. " " .. a .. " ~= " .. b) end
local bx, by, bz = localToWorld(socket.node, 0, config.RIM_HEIGHT, 0)
local lid = select(2, localToWorld(drumNode, 0, 0.898, 0))
local tool = {}

-- Offsets from canisterHand.i3d, canister30Hand.i3d, oilGun.i3d and the pan pose.
local cases = {
    {name = "canister", pose = config.CANISTER, spout = {0, -0.031, 0.10, -90}, body = {{0, -0.47, 0.12}, {0, -0.47, -0.12}, {0, -0.06, 0.14}}},
    {name = "canister30", pose = config.CANISTER, spout = {0, 0.0423, 0.1898, -90}, body = {{0, -0.55, 0.2}, {0, 0.02, 0.23}}},
    {name = "gun", pose = config.GUN, spout = {0, 0.069, 0.3777, 35}, body = {{0, -0.035, -0.076}, {0, -0.06, 0.05}}, inside = true},
    {name = "pan", pose = config.PAN, spout = {0.31, -0.0008, 0.296, 96.8428}, body = {{0.31, -0.115, -0.2}, {0.31, -0.115, 0.23}}}
}
for _, case in ipairs(cases) do
    for angle = 0, 330, 30 do
        local a = math.rad(angle)
        local px, pz = bx + 1.1 * math.cos(a), bz + 1.1 * math.sin(a)
        tool.getCarryingPlayer = function() return {rootNode = newNode(nil, px, 0, pz)} end
        local hand = newNode(nil, px, 1.2, pz, 25, angle * 2) -- the camera looks anywhere
        local function start()
            local pivot = newNode(hand, 0.3, -0.2, 0.5)
            return pivot, newNode(pivot, unpack(case.spout))
        end
        local pivot, spout = start()
        B.blendPose(tool, socket, pivot, spout, case.pose, 0)
        near(pivot.t[1], 0.3, "untouched in the hand")
        B.blendPose(tool, socket, pivot, spout, case.pose, 1)
        local x, y, z = localToWorld(spout, 0, 0, 0)
        local dx, dy, dz = localDirectionToWorld(spout, 0, 0, 1)
        if case.inside then
            near(dy, math.sin(math.rad(config.GUN.SPOUT_PITCH)), case.name)
            assert(y < by - 0.03 and math.sqrt((x - bx) ^ 2 + (z - bz) ^ 2) < 0.022, "the nozzle tip is inside the neck")
            local t = (by - y) / dy
            near(x + dx * t, bx, "through the middle"); near(z + dz * t, bz, "through the middle")
        else
            near(x, bx, case.name); near(z, bz, case.name); near(y, by + case.pose.HEIGHT, case.name)
        end
        for _, point in ipairs(case.body) do
            local wx, wy, wz = localToWorld(pivot, unpack(point))
            assert(wy > lid + 0.005, case.name .. " stays above the lid: " .. wy - lid)
        end
        -- The body of the tool is to the player's right, not behind the drum, and
        -- leaves the straight view of the opening free.
        local gx, _, gz = localToWorld(pivot, unpack(case.body[1]))
        local toX, toZ = (bx - px) / 1.1, (bz - pz) / 1.1
        local right = -(gx - bx) * toZ + (gz - bz) * toX
        assert(right > 0.12, case.name .. " stands on the right: " .. right)
        assert((gx - bx) * toX + (gz - bz) * toZ < 0, case.name .. " is not behind the drum")
        near(select(2, localDirectionToWorld(pivot, 1, 0, 0)), 0, "held level")
    end
end
-- Over the neck of a standing canister the tool also clears its handle, whichever
-- way the canister is turned (handNode in canisterHand.i3d and canister30Hand.i3d).
local necks = {
    {0, 0.4390, 0.1000, handle = {{0, 0.49, 0.05}, {0, 0.50, 0}, {0, 0.49, -0.05}}},
    {0, 0.5923, -0.1398, handle = {{0, 0.575, -0.06}, {0, 0.575, 0.05}}}
}
for number, position in ipairs(necks) do
    for turn = 0, 315, 45 do
        local item = newNode(nil, 5, 0, -3, 0, turn)
        local neck = {index = 1, pose = "NECK", node = newNode(item, position[1], position[2], position[3])}
        local nx, ny, nz = getWorldTranslation(neck.node)
        for _, case in ipairs(cases) do
            local pose = case.name == "gun" and B.getPose(neck, "GUN") or B.getPose(neck, "CANISTER")
            if case.name ~= "pan" then
                assert(pose == config.NECK[case.name == "gun" and "GUN" or "CANISTER"])
                tool.getCarryingPlayer = function() return {rootNode = newNode(nil, nx, 0, nz - 1)} end
                local pivot = newNode(newNode(nil, nx, 1.2, nz - 1, 25, 10), 0.3, -0.2, 0.5)
                local spout = newNode(pivot, unpack(case.spout))
                B.blendPose(tool, neck, pivot, spout, pose, 1)
                local x, y, z = getWorldTranslation(spout)
                assert(math.sqrt((x - nx) ^ 2 + (z - nz) ^ 2) < 0.016, "at the neck")
                near(y, ny + (pose.HEIGHT >= 0 and pose.HEIGHT or -math.sin(math.rad(pose.SPOUT_PITCH)) * pose.HEIGHT))
                -- Underside of the held body: a line up from the spout's lower edge.
                local dx, dy, dz = localDirectionToWorld(spout, 0, 0, 1)
                local level = math.sqrt(dx * dx + dz * dz)
                local edge = case.name == "gun" and 0.012 or 0.04
                for _, h in ipairs(position.handle) do
                    local hx, hy, hz = localToWorld(item, unpack(h))
                    local along = -((hx - x) * dx + (hz - z) * dz) / level
                    local beside = math.abs((hx - x) * dz - (hz - z) * dx) / level
                    if along > 0 and beside < (case.name == "gun" and 0.03 or 0.09) then
                        assert(y - edge / level + along * -dy / level > hy, case.name .. " " .. number .. " clears the handle")
                    end
                end
            end
        end
    end
end
-- Facing +Z, the right hand is at -X: a tool from the right points to +X.
do
    local x, z = B.turnToSide(0, 1, 90)
    near(x, 1); near(z, 0)
end
-- Halfway the tool is above the straight line, clear of the drum's edge.
do
    local hand = newNode(nil, bx - 1, 1.2, bz)
    tool.getCarryingPlayer = function() return {rootNode = newNode(nil, bx - 1, 0, bz)} end
    local pivot = newNode(hand)
    local spout = newNode(pivot, 0, -0.031, 0.10, -90)
    B.blendPose(tool, socket, pivot, spout, config.CANISTER, 1)
    local finalY = pivot.t[2]
    pivot.t, pivot.r = {0, 0, 0}, pitchYaw()
    B.blendPose(tool, socket, pivot, spout, config.CANISTER, 0.5)
    near(pivot.t[2], finalY / 2 + config.APPROACH_LIFT)
end

-- ---- which drum: the server's own state, streamed to the clients
local stream
local function write(_, value) stream[#stream + 1] = value; return value end
local function read() return table.remove(stream, 1) end
streamWriteBool, streamReadBool = write, read
streamWriteUIntN = function(_, value, bits) assert(value < 2 ^ bits); write(nil, value) end
streamReadUIntN = read
NetworkUtil = {getObjectId = function(object) assert(object == pallet); return 77 end, writeNodeObjectId = write,
    readNodeObjectId = read, getObject = function(id) return id == 77 and pallet or nil end}
local function sent(spec)
    stream = {}
    B.writeTarget(1, spec)
    local result = {isPouring = true}
    B.readTarget(1, result)
    assert(#stream == 0)
    return result
end
local client = {}
for name, spec in pairs({canister = {pourVehicle = pallet, pourDrumIndex = 2}, pump = {wastePump = {pallet = pallet, index = 2, isDrum = true}},
    suction = {wasteTaking = true, wastePump = {pallet = pallet, index = 2, isDrum = true}}}) do
    spec.isPouring = true
    assert(B.updateTool({isServer = true}, spec, 0) == socket, name)
    assert(B.updateTool(client, sent(spec), 0) == socket, name)
end
for name, spec in pairs({vehicle = {pourVehicle = {}}, suction = {wasteTaking = true, wastePump = {pallet = pallet, index = 1}}}) do
    spec.isPouring = true
    assert(B.updateTool({isServer = true}, spec, 0) == nil, name)
    assert(B.updateTool(client, sent(spec), 0) == nil, name)
end
pumped = true
assert(B.getSocket(pallet, 2) == nil, "a mounted pump occupies the bung")
pumped = false

-- ---- the plug: out while a tool is there, back afterwards
B.reset()
live = {}
local spec = {isPouring = true, pourVehicle = pallet, pourDrumIndex = 2}
local host = {isServer = true}
local function frame(progress)
    g_time = g_time + 50
    B.updateTool(host, spec, progress)
    B.update(50)
end
frame(0)
assert(#live == 1 and live[1].parent == socket.node)
local plug = live[1].children[2]
for _ = 1, 10 do frame(1) end
near(plug.t[1], config.PLUG_OFFSET[1]); near(plug.t[2], config.PLUG_OFFSET[2])
spec.isPouring = false
frame(0.9)
near(plug.t[1], config.PLUG_OFFSET[1], "still open while the tool is over it")
for _ = 1, 14 do frame(0.2) end
assert(live[1].deleted and spec.bungSocket == socket, "closed, the tool still returns")
frame(0)
assert(spec.bungSocket == nil and #live == 1)
spec.isPouring = true
frame(1)
present = false
frame(1)
assert(live[2].deleted, "the drum was taken away")
present = true
frame(1)
B.reset()
assert(live[3].deleted and released == 1)

-- ---- a standing canister has a cap instead of the plug
local neck, canister, off = {index = 1, pose = "NECK", hasCap = true, node = newNode(nil)}, {}, 0
local standing = true
ADS_Canisters = {getPourSocket = function(item) if item == canister and standing then return neck end end}
adsCanisterHandTool = {
    takeItemCap = function(item, from) assert(item == canister and from == "stream"); off = off + 1; return "cap" end,
    putItemCap = function(cap) assert(cap == "cap"); off = off - 1 end
}
live, present = {}, true
spec = {isPouring = true, pourVehicle = canister, pourDrumIndex = 1, pourStream = "stream"}
for _ = 1, 5 do frame(1) end
assert(off == 1 and #live == 0 and spec.bungSocket == neck, "taken off once, no plug model")
spec.isPouring = false
for _ = 1, 14 do frame(0.2) end
assert(off == 0, "back on after the pour")
spec.isPouring = true
frame(1)
standing = false
frame(1)
assert(off == 0 and spec.bungSocket == nil, "picked up while it was filled")
print("ADS_DrumBungTest: passed")
