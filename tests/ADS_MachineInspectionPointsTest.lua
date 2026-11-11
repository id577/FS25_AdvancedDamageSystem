-- Stage 5: other powered machines and forestry manual-inspection points.
-- Run: python tests/run_tests.py ADS_MachineInspectionPointsTest.lua
g_currentModDirectory, g_currentModName, g_time = "", "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
local nodes, nextNode = {}, 100
local function node(x, y, z, yaw, name, parent)
    nextNode = nextNode + 1
    nodes[nextNode] = {x = x, y = y, z = z, yaw = yaw or 0, name = name or "", children = {}}
    if parent then table.insert(nodes[parent].children, nextNode) end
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
function getName(id) return nodes[id].name end
function getVisibility() return true end
function getNumOfChildren(id) return #nodes[id].children end
function getChildAt(id, i) return nodes[id].children[i + 1] end
engineFrame = nil
AdvancedDamageSystem = {
    getVehicleCapabilities = function(v) return {resolvedVehicleType = v.kind, forestry = v.forestry} end,
    hasStoreCategory = function(c, ...)
        for _, name in ipairs({...}) do if name == "forestryHarvesters" and c and c.forestry then return true end end
        return false
    end
}
ADS_VehicleProfile = {
    getFluidCapacityFamily = function() return "agricultural" end,
    getCatalogValue = function() return nil end,
    getLoaderServicePosition = function(_, frame, aggregate)
        if aggregate == "engine" and (engineFrame == nil or frame == engineFrame) then return 0.9, 1.0, -0.5, 1 end
    end
}
ADS_Consumables = {isConsumableApplicable = function() return true end}
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints
local config = ADS_Config.SERVICE_POINTS
local MP = config.MACHINE_GEOMETRY.POINTS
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
local inferredKeys = {"airFilter", "battery", "radiator", "airIntake", "chassisLubrication", "workUnitLubrication"}

-- Self-propelled sprayer: root frame, engine side from the hint, rear-steered axle.
local root = node(0, 0, 0)
local sprayer = {rootNode = root, kind = "selfpropelledsprayer", spec_AdvancedDamageSystem = spec(), spec_motorized = {},
    getIsADSExcluded = function() return false end, components = {{node = root}},
    size = {width = 2.8, height = 3.8, length = 7.5, widthOffset = 0, heightOffset = 0, lengthOffset = 0},
    spec_wheels = {wheels = {wheel(root, -1.0, 0.8, 2.0, 0.8), wheel(root, 1.0, 0.8, 2.0, 0.8),
        wheel(root, -1.0, 0.8, -1.8, 0.8, 0.4), wheel(root, 1.0, 0.8, -1.8, 0.8, 0.4)}}}
local function p(v, key) return S.getPointInfo(v, key) end
for _, key in ipairs(inferredKeys) do
    assert(p(sprayer, key).source == "inferred", key .. " inferred on a sprayer")
    assert(p(sprayer, key).marker.node == nil, key .. " root frame on a rigid machine")
end
local oil = S.getInspectionFluidOffset(sprayer, "motorOil")
assert(p(sprayer, "radiator").marker[1] * oil[1] > 0 and p(sprayer, "airIntake").marker[1] * oil[1] > 0, "cooling and intake on the engine side")
assert(p(sprayer, "battery").marker[1] * oil[1] < 0, "battery opposite the engine side")
assert(math.abs(p(sprayer, "chassisLubrication").marker[3] - -1.8) < 0.31, "grease at the steered rear axle")
assert(p(sprayer, "workUnitLubrication").marker[3] < 0, "boom mount at the end away from the front engine")
apart(sprayer, "sprayer")

-- Articulated machine with the engine on the rear half: points on that half-frame, axle grease
-- from that frame's wheels only.
local front, rear = node(3, 0, 6, 0.5), node(0, 0, 0, 0.9)
engineFrame = rear
local articulated = {rootNode = front, kind = "articulatedmachine", spec_AdvancedDamageSystem = spec(), spec_motorized = {},
    getIsADSExcluded = function() return false end,
    size = {width = 2.9, height = 3.7, length = 10, widthOffset = 0, heightOffset = 0, lengthOffset = -2},
    components = {{node = front}, {node = rear}}, componentJoints = {},
    spec_articulatedAxis = {componentJoint = {componentIndices = {1, 2}}},
    spec_wheels = {wheels = {wheel(front, -1.1, 0.7, 1.0, 0.7), wheel(front, 1.1, 0.7, 1.0, 0.7),
        wheel(rear, -1.1, 0.7, -1.5, 0.7), wheel(rear, 1.1, 0.7, -1.5, 0.7)}}}
for _, key in ipairs(inferredKeys) do
    local info = p(articulated, key)
    assert(info.source == "inferred", key .. " inferred on an articulated machine")
    assert(info.marker.node == rear, key .. " on the rear (engine) frame")
end
assert(math.abs(p(articulated, "chassisLubrication").marker[3] - -1.5) < 0.31, "engine frame axle, not the other half's wheels")
-- Steering later carries the points with their half-frame.
local axle = p(articulated, "chassisLubrication").marker
local bx, _, bz = S.getOffsetPosition(articulated, axle)
nodes[rear].yaw = nodes[rear].yaw - 0.5
local ax, _, az = S.getOffsetPosition(articulated, axle)
assert(math.abs(bx - ax) + math.abs(bz - az) > 0.1 and math.abs(select(3, worldToLocal(rear, ax, 0, az)) - axle[3]) < 1e-6,
    "axle grease follows the rear half")
engineFrame = nil
apart(articulated, "articulated")

-- Forestry harvester with a rotating upper body: every point on the platform.
local troot = node(0, 0, 0, 0, "harvester")
local platform = node(0, 1.4, 0.3, 1.2, "upperBody", troot)
local excavator = {rootNode = troot, kind = "woodharvester", forestry = true, spec_AdvancedDamageSystem = spec(), spec_motorized = {},
    getIsADSExcluded = function() return false end, components = {{node = troot}},
    size = {width = 3.0, height = 3.9, length = 7.5, widthOffset = 0, heightOffset = 0, lengthOffset = 0},
    spec_wheels = {wheels = {}}}
for _, key in ipairs(inferredKeys) do
    local info = p(excavator, key)
    assert(info.source == "inferred", key .. " inferred on a platform machine")
    assert(info.marker.node == platform, key .. " on the rotating platform")
    assert(info.marker[2] + 1.4 <= config.POINT_MAX_HEIGHT_ABOVE_GROUND + 1e-6, key .. " within hand reach above ground")
end
local crane = p(excavator, "workUnitLubrication").marker
assert(math.abs(crane[3] - config.MACHINE_GEOMETRY.PLATFORM_FRONT_LIMIT) < 0.31, "crane base at the platform front")
local ring = p(excavator, "chassisLubrication").marker
assert(math.abs(math.abs(ring[1]) - MP.SLEWING_RING_RADIUS) < 1e-6 and math.abs(ring[3]) < 0.31, "slewing ring beside the centre")
-- Turning the platform carries the points with it.
local before = {S.getOffsetPosition(excavator, crane)}
nodes[platform].yaw = nodes[platform].yaw + 1.0
local after = {S.getOffsetPosition(excavator, crane)}
assert(math.abs(before[1] - after[1]) + math.abs(before[3] - after[3]) > 0.1, "crane base turns with the platform")
apart(excavator, "platform")
print("ADS machine inspection points: sprayer, articulated machine and platform harvester passed")
