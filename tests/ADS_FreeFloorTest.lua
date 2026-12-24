-- Free floor next to a vehicle: a drum-sized spot, checked with ray casts.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
g_terrainNode = 1
local terrain = function() return 0 end
function getTerrainHeightAtWorldPos(_, x, _, z) return terrain(x, z) end
function getWorldTranslation(node) return node.x, node.y, node.z end
function getParent() return 0 end
function entityExists() return true end
function getName(node) return "node" .. tostring(node) end
function getHasTrigger(node) return node == 60 end
-- Solids are axis-aligned boxes {x1, y1, z1, x2, y2, z2, node}; a ray starting inside one misses it.
local solids = {}
function raycastAll(x, y, z, dx, dy, dz, reach, callback, target)
    local origin, direction = {x, y, z}, {dx, dy, dz}
    for _, box in ipairs(solids) do
        local near, far = -math.huge, math.huge
        for axis = 1, 3 do
            if math.abs(direction[axis]) < 1e-9 then
                if origin[axis] < box[axis] or origin[axis] > box[axis + 3] then near = math.huge end
            else
                local a, b = (box[axis] - origin[axis]) / direction[axis], (box[axis + 3] - origin[axis]) / direction[axis]
                near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
            end
        end
        if near <= far and near >= 0 and near <= reach then target[callback](target, box[7], 0, 0, 0, near) end
    end
end
local root = {x = 0, y = 0, z = 0}
local trolley = {rootNode = root, components = {{node = root}}}
local extents = ADS_Config.HAND_TOOLS.DRUM_TROLLEY.DRUM_HALF_EXTENTS
local function floor() return ADS_UsedFluids.getFreeFloor(trolley, 0, 0.95, extents) end

local own = {-0.4, 0.05, -0.5, 0.4, 1.1, 0.5, root}
solids = {own}
assert(floor() == 0, "the trolley itself is no obstacle")
solids = {own, {-3, 0, -3, 3, 0.1, 3, 50}}
root.y = 0.1
assert(math.abs(floor() - 0.1) < 1e-6, "a workshop slab is the floor")
root.y = 0
for name, box in pairs({
    item = {-0.1, 0, 0.9, 0.1, 0.5, 1.1, 50},
    wall = {-2, 0, 0.7, 2, 3, 0.75, 50},
    post = {0.1, 0, 0.8, 0.15, 3, 0.85, 50},
    barrier = {-2, 0.5, 0.55, 2, 0.7, 0.6, 50}
}) do
    solids = {own, box}
    local y, reason = floor()
    assert(y == nil and reason ~= nil, name)
end
solids = {own, {-2, 0, 1.4, 2, 3, 1.5, 50}}
assert(floor() == 0, "a wall behind the drum leaves room")
solids = {own, {0.1, 0, 0.7, 2.1, 3, 2.7, 60}}
assert(floor() == 0, "the fill trigger of a canister nearby is no obstacle")
solids = {own, {0.26, 0, 1.21, 0.6, 0.5, 1.5, 50}}
assert(floor() == 0, "a round drum leaves the corners of its square free")
solids = {own, {0.2, 0, 1.0, 0.6, 0.5, 1.5, 50}}
local _, why = floor()
assert(why == "obstacle: node50" or why == "wall: node50", why)
solids = {own}
terrain = function(_, z) return -0.15 * z end
assert(floor() ~= nil, "a gentle slope")
terrain = function(_, z) return -0.6 * z end
assert(floor() == nil, "a steep slope")
terrain = function() return -1 end
assert(floor() == nil, "not from a trailer down to the ground")
print("ADS_FreeFloorTest: passed")
