-- Stage 3: loader, skid-steer and telehandler manual-inspection points.
-- Run: python tests/run_tests.py ADS_LoaderInspectionPointsTest.lua
g_currentModDirectory, g_currentModName, g_time = "", "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
local nodes, nextNode = {}, 100
local function node(x, y, z, yaw)
    nextNode = nextNode + 1
    nodes[nextNode] = {x = x, y = y, z = z, yaw = yaw or 0}
    return nextNode
end
function localToWorld(id, x, y, z)
    local n = assert(nodes[id], "unknown node " .. tostring(id))
    local c, s = math.cos(n.yaw), math.sin(n.yaw)
    return n.x + c*x + s*z, n.y + y, n.z - s*x + c*z
end
function worldToLocal(id, x, y, z)
    local n = assert(nodes[id], "unknown node " .. tostring(id))
    local c, s = math.cos(n.yaw), math.sin(n.yaw)
    x, z = x - n.x, z - n.z
    return c*x - s*z, y - n.y, s*x + c*z
end
function localToLocal(from, to, x, y, z) return worldToLocal(to, localToWorld(from, x, y, z)) end
function createTransformGroup() return node(0, 0, 0) end
function setTranslation(id, x, y, z) nodes[id].x, nodes[id].y, nodes[id].z = x, y, z end
function setRotation(id, x, y, z) assert(x == 0 and z == 0); nodes[id].yaw = y end
function delete(id) nodes[id] = nil end
function getRootNode() return 0 end
function link() end
AdvancedDamageSystem = {
    getVehicleCapabilities = function(v) return v.capabilities end,
    hasStoreCategory = function(c, ...)
        for _, name in ipairs({...}) do if c ~= nil and c[name] then return true end end
        return false
    end
}
local hints = {}
ADS_VehicleProfile = {
    getFluidCapacityFamily = function() return "loader" end,
    getCatalogValue = function() return nil end,
    getLoaderServicePosition = function(_, _, aggregate)
        local h = hints[aggregate]
        if h then return h[1], h[2], h[3] end
    end
}
ADS_Consumables = {isConsumableApplicable = function() return true end}
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints
local config = ADS_Config.SERVICE_POINTS
local L, T = config.LOADER_GEOMETRY.POINTS, config.TELEHANDLER_GEOMETRY.POINTS
local function spec() return {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = true}} end
local function wheel(n, x, y, z, r, rotMax)
    return {node = n, physics = {positionX = x, positionY = y, positionZ = z, radius = r, rotMax = rotMax or 0}}
end
local function apart(v, label)
    local list = {}
    for _, key in ipairs(S.DRAIN_KEYS) do
        local m = S.getInspectionFluidOffset(v, key)
        if m then list[#list + 1] = {key, {S.getOffsetPosition(v, m)}} end
    end
    for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
        local m = S.getInspectionPointOffset(v, key)
        if m then list[#list + 1] = {key, {S.getOffsetPosition(v, m)}} end
    end
    for i = 1, #list do for j = i + 1, #list do
        local a, b = list[i][2], list[j][2]
        local d = math.sqrt((a[1]-b[1])^2 + (a[2]-b[2])^2 + (a[3]-b[3])^2)
        assert(d >= config.POINT_MIN_SEPARATION - 1e-6, string.format("%s: %s/%s %.3f m", label, list[i][1], list[j][1], d))
    end end
end

-- Articulated wheel loader: engine on the rear frame, boom on the front frame.
local function wheelLoader(angle)
    local front, rear = node(5, 0, 8, 0.4), node(0, 0, 0)
    local v = {rootNode = front, rear = rear, capabilities = {wheelLoaderVehicles = true}, spec_AdvancedDamageSystem = spec(),
        spec_motorized = {}, getIsADSExcluded = function() return false end,
        size = {width = 2.7, height = 3.4, length = 8, widthOffset = 0, heightOffset = 0, lengthOffset = -0.5},
        components = {
            {node = front, originalTranslation = {0, 0, 0}, originalRotation = {0, 0, 0}},
            {node = rear, originalTranslation = {0, 0, -1.8}, originalRotation = {0, 0, 0}}},
        spec_wheels = {wheels = {wheel(front, -1.0, 0.8, 1.3, 0.8), wheel(front, 1.0, 0.8, 1.3, 0.8),
            wheel(rear, -1.0, 0.8, -1.3, 0.8), wheel(rear, 1.0, 0.8, -1.3, 0.8)}}}
    local jx, jy, jz = localToWorld(front, 0, 0.9, -0.9)
    local joint = node(jx, jy, jz, nodes[front].yaw)
    v.spec_articulatedAxis = {componentJoint = {componentIndices = {1, 2}, jointNode = joint}}
    -- The rear frame swings around the joint before anything is cached.
    local rx, ry, rz = localToWorld(joint, 0, -0.9, 0)
    local c, s = math.cos(angle), math.sin(angle)
    local yaw = nodes[front].yaw + angle
    local cy, sy = math.cos(yaw), math.sin(yaw)
    setTranslation(rear, rx - sy * 0.9, ry, rz - cy * 0.9)
    setRotation(rear, 0, yaw, 0)
    return v
end
local straight, steered = wheelLoader(0), wheelLoader(0.6)
local aEngine, bEngine = assert(S.getEngineOffset(straight)), assert(S.getEngineOffset(steered))
assert(bEngine.node == steered.rear and bEngine[1] == 0 and bEngine[3] < 0, "loader engine uses the middle of the rear bay")
for i = 1, 3 do
    assert(math.abs(aEngine[i] - bEngine[i]) < 1e-6, "engine offset independent of steering")
end
local keys = {"airFilter", "battery", "radiator", "airIntake", "chassisLubrication", "loaderLubrication"}
for _, key in ipairs(keys) do
    local a, b = S.getPointInfo(straight, key), S.getPointInfo(steered, key)
    assert(a.source == "inferred" and b.source == "inferred", key .. " inferred on an articulated loader")
    for i = 1, 3 do
        assert(math.abs(a.marker[i] - b.marker[i]) < 1e-6, string.format("%s offset %d independent of steering", key, i))
    end
end
for _, key in ipairs({"airFilter", "battery", "radiator", "airIntake", "chassisLubrication"}) do
    assert(S.getPointInfo(steered, key).marker.node == steered.rear, key .. " on the engine (rear) frame")
end
local boom = S.getPointInfo(steered, "loaderLubrication").marker
assert(boom.node == steered.rootNode, "boom pins on the front frame")
assert(math.abs(boom[3] - (1.3 - 0.8 * L.BOOM_PIN_BEHIND_FRONT_AXLE_RADIUS_RATIO)) < 0.31
    and math.abs(boom[2] - (0.8 + 0.8 * L.BOOM_PIN_HEIGHT_RADIUS_RATIO)) < 1e-6, "boom pins behind the front axle, up high")
local radiator = S.getPointInfo(steered, "radiator").marker
assert(radiator[3] < -1.3 and math.abs(radiator[1]) < 1e-6, "rear grille behind the rear axle")
local joint = S.getPointInfo(steered, "chassisLubrication").marker
assert(math.abs(joint[3] - 0.9) < 0.31 and math.abs(math.abs(joint[1]) - L.JOINT_SIDE_OFFSET) < 1e-6,
    "joint grease beside the pivot, in the rear frame")
local fa, ba = S.getPointInfo(steered, "airFilter").marker, S.getPointInfo(steered, "battery").marker
assert(fa[1] * ba[1] < 0, "air filter and battery on opposite sides of the rear bay")
assert(S.getPointInfo(steered, "airIntake").marker[2] > fa[2], "air intake on the hood top")
apart(straight, "wheel loader")
-- The boom pin moves with the front frame when steering later.
local bx, by, bz = S.getOffsetPosition(steered, boom)
local lx, ly, lz = worldToLocal(steered.rootNode, bx, by, bz)
assert(math.abs(lz - boom[3]) < 1e-6, "boom pin stays front-frame local")

-- Rigid skid steer: arm pivots high at the rear, outside the cab.
local root = node(0, 0, 0)
local skid = {rootNode = root, capabilities = {skidSteerVehicles = true}, spec_AdvancedDamageSystem = spec(), spec_motorized = {},
    getIsADSExcluded = function() return false end,
    size = {width = 1.8, height = 2.1, length = 3.4, widthOffset = 0, heightOffset = 0, lengthOffset = 0},
    spec_wheels = {wheels = {wheel(root, -0.7, 0.35, 0.5, 0.35), wheel(root, 0.7, 0.35, 0.5, 0.35),
        wheel(root, -0.7, 0.35, -0.6, 0.35), wheel(root, 0.7, 0.35, -0.6, 0.35)}}}
local arm = S.getPointInfo(skid, "loaderLubrication")
assert(arm.source == "inferred" and arm.marker.node == nil, "skid-steer points are root-frame")
assert(math.abs(arm.marker[1]) > 0.8 and arm.marker[2] >= 2.1 * L.SKID_STEER_BOOM_HEIGHT_RATIO - 1e-6
    and arm.marker[3] < 0, "skid-steer arm pivot high at the rear side")
assert(S.getPointInfo(skid, "chassisLubrication").source == "fallback", "no articulation joint on a skid steer")
apart(skid, "skid steer")

-- Telehandler: engine bay on one side, boom heel at the rear on the other.
local troot = node(0, 0, 0)
local tele = {rootNode = troot, capabilities = {teleLoaderVehicles = true}, spec_AdvancedDamageSystem = spec(), spec_motorized = {},
    getIsADSExcluded = function() return false end,
    size = {width = 2.4, height = 2.5, length = 5.8, widthOffset = 0, heightOffset = 0, lengthOffset = 0.3},
    spec_wheels = {wheels = {wheel(troot, -0.95, 0.6, 1.4, 0.6, 0.5), wheel(troot, 0.95, 0.6, 1.4, 0.6, 0.5),
        wheel(troot, -0.95, 0.6, -1.5, 0.6, 0.5), wheel(troot, 0.95, 0.6, -1.5, 0.6, 0.5)}}}
hints.engine = {0.8, 1.0, 0.0}
local teleEngine = assert(S.getEngineOffset(tele))
assert(teleEngine[1] == 0.8 and teleEngine[2] == 1 and teleEngine[3] == 0, "telehandler engine uses the native side position")
for _, key in ipairs(keys) do
    assert(S.getPointInfo(tele, key).source == "inferred", key .. " inferred on a telehandler")
end
local tp = function(key) return S.getPointInfo(tele, key).marker end
assert(tp("radiator")[1] > 0 and tp("airFilter")[1] > 0 and tp("airIntake")[1] > 0, "cooling, intake and filter in the engine bay side")
assert(tp("battery")[1] < 0, "battery on the opposite side by default")
assert(tp("loaderLubrication")[1] < 0 and tp("loaderLubrication")[3] < -1.5, "boom heel behind the rear axle, opposite the engine")
assert(math.abs(tp("chassisLubrication")[3] - 1.4) < 0.31, "chassis grease on the front axle")
apart(tele, "telehandler")
hints.engine = nil
print("ADS loader inspection points: articulated loader, skid steer and telehandler passed")
