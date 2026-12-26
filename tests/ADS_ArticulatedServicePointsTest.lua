-- Service points must follow their half-frame, regardless of steering at first use.
g_currentModDirectory, g_currentModName, g_time = "", "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
local nodes, nextNode = {}, 100
local function node(x, y, z, yaw)
    nextNode = nextNode + 1
    nodes[nextNode] = {x = x, y = y, z = z, yaw = yaw or 0}
    return nextNode
end
function localToWorld(id, x, y, z)
    local n = assert(nodes[id])
    local c, s = math.cos(n.yaw), math.sin(n.yaw)
    return n.x + c*x + s*z, n.y + y, n.z - s*x + c*z
end
function worldToLocal(id, x, y, z)
    local n = assert(nodes[id])
    local c, s = math.cos(n.yaw), math.sin(n.yaw)
    x, z = x - n.x, z - n.z
    return c*x - s*z, y - n.y, s*x + c*z
end
function localToLocal(from, to, x, y, z) return worldToLocal(to, localToWorld(from, x, y, z)) end
function createTransformGroup() return node(0, 0, 0) end
function setTranslation(id, x, y, z) nodes[id].x, nodes[id].y, nodes[id].z = x, y, z end
function setRotation(id, x, y, z) assert(x == 0 and z == 0); nodes[id].yaw = y end
function delete(id) nodes[id] = nil end
function getWorldTranslation(id) return localToWorld(id, 0, 0, 0) end
function getParent() return 0 end
function getRootNode() return 0 end
function link() end
function getTerrainHeightAtWorldPos() return 0 end
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, ROAD = 8, VEHICLE = 16}
function raycastAll() end
AdvancedDamageSystem = {
    getVehicleCapabilities = function(v) return v.capabilities end,
    hasStoreCategory = function(c) return c ~= nil and c.loader == true end
}
ADS_VehicleProfile = {
    getFluidCapacityFamily = function() return "heavyTractor" end,
    getFrontCoolingPosition = function() end,
    getLoaderServicePosition = function() end,
    getCatalogValue = function(v, path) return v.catalog[path] end
}
ADS_Consumables = {
    isConsumableApplicable = function(_, key) return key ~= "hydraulicOil" and key ~= "hydraulicOilFilter" end,
    getFluidRoomLiters = function(v) return 20*(1-v.level), 20, v.level end,
    drainFluid = function(v, _, liters)
        local before = v.level
        v.level = liters == nil and 0 or math.max(0, before - liters/20)
        return true, (before - v.level)*20
    end
}
ADS_Workshop = {hasServicePartner = function() return false end}
ADS_PlayerWorkshop = {hasActiveWork = function() return false end}
ADS_ConsumableActionEvent = {refreshDialogs = function() end}
local snapshots = {}
ADS_EffectSyncEvent = {send = function(v, _, key, liters, token)
    snapshots[#snapshots + 1] = {vehicle = v, key = key, liters = liters, token = token}
end}
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_FieldDrain.lua")
local points, drain = ADS_ServicePoints, ADS_FieldDrain
local function steer(v, angle)
    local x, y, z = localToWorld(v.rootNode, 0, 0, -1)
    setTranslation(v.rear, x, y, z)
    setRotation(v.rear, 0, nodes[v.rootNode].yaw + angle, 0)
end
local function vehicle(angle)
    local front, rear = node(10, 0.3, 20, -0.3), node(0, 0, 0)
    local function wheel(n, x, z)
        return {node = n, physics = {positionX = x, positionY = 1.1, positionZ = z, radius = 0.9}}
    end
    local v = {rootNode = front, rear = rear, level = 1, isServer = true, catalog = {},
        spec_AdvancedDamageSystem = {},
        components = {
            {node = front, originalTranslation = {0, 0, 0}, originalRotation = {0, 0, 0}},
            {node = rear, originalTranslation = {0, 0, -1}, originalRotation = {0, 0, 0}}
        },
        spec_articulatedAxis = {componentJoint = {componentIndices = {1, 2}}},
        spec_wheels = {wheels = {wheel(front, -1.5, 2), wheel(front, 1.5, 2),
            wheel(rear, -1.5, -1), wheel(rear, 1.5, -1)}},
        getOwnerFarmId = function() return 1 end, getLastSpeed = function() return 0 end,
        getIsMotorStarted = function() return false end}
    steer(v, angle)
    return v
end
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function at(v, offset, n, x, y, z, message)
    assert(offset ~= nil, message .. " exists")
    local ax, ay, az = points.getOffsetPosition(v, offset)
    local ex, ey, ez = localToWorld(n, x, y, z)
    near(ax, ex, message .. " x"); near(ay, ey, message .. " y"); near(az, ez, message .. " z")
end
local straight, turned = vehicle(0), vehicle(0.6)
straight.spec_motorized, turned.spec_motorized = {}, {}
local before = 0
for _ in pairs(nodes) do before = before + 1 end
local aEngine, bEngine = assert(points.getEngineOffset(straight)), assert(points.getEngineOffset(turned))
assert(bEngine.node == turned.rootNode and bEngine[1] == 0 and bEngine[3] > 0.8,
    "articulated tractor engine stays in the front bay")
for i = 1, 3 do near(aEngine[i], bEngine[i], "tractor engine offset independent of steering") end
local rearDrain = points.getDrainOffset(turned, "transmissionHydraulicOil")
assert(rearDrain ~= nil, "articulated tractor has a transmission drain")
local after = 0
for _ in pairs(nodes) do after = after + 1 end
assert(before == after, "construction reference nodes are released")
local rearX, rearY, rearZ = worldToLocal(turned.rear, points.getDrainPosition(turned, "transmissionHydraulicOil"))
assert(rearZ > -1 and rearZ < 0.8 and rearY > 0,
    "transmission access remains within the rear housing region")
for _, key in ipairs({"motorOil", "coolant", "transmissionHydraulicOil"}) do
    local a, b = points.getDrainOffset(straight, key), points.getDrainOffset(turned, key)
    for i = 1, 3 do near(a[i], b[i], key .. " independent of steering at first use") end
end
local motor = points.getDrainOffset(turned, "motorOil")
-- Cable reach uses the chassis center even without a size box or service points.
dofile("scripts/items/ADS_Cables.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
local hx, hy, hz = ADS_PowerOutlet.getVehiclePosition(turned)
local cx, cy, cz = localToWorld(turned.rootNode, 0, ADS_Config.HAND_TOOLS.MOBILE_CHARGER.FALLBACK_CLIP_HEIGHT, 0)
near(hx, cx, "heater follows chassis x")
near(hy, cy, "heater follows chassis y")
near(hz, cz, "heater follows chassis z")
local motorX, motorY, motorZ = worldToLocal(turned.rootNode, points.getDrainPosition(turned, "motorOil"))
assert(motorZ > 0.8 and motorZ < 2.18, "engine access stays near the front axle")
local marker = points.getMarkerOffset(turned, "transmissionHydraulicOil")
local markerX, markerY, markerZ = worldToLocal(turned.rear, points.getOffsetPosition(turned, marker))
assert(markerY > rearY and markerZ > -1 and markerZ < 0.8, "outlet stays inside the rear housing")
local filler = points.getFluidAccessOffset(turned, "transmissionHydraulicOil")
assert(filler == points.getInspectionFluidOffset(turned, "transmissionHydraulicOil"),
    "the manual check and fill use the same point")
assert(filler.node == turned.rear and filler[2] > markerY and math.abs(filler[1]) > math.abs(markerX),
    "filler is raised and moved outward on the rear half-frame")
local straightFiller = points.getFluidAccessOffset(straight, "transmissionHydraulicOil")
for i = 1, 3 do near(filler[i], straightFiller[i], "filler independent of steering at first use") end
local filter = points.getFilterOffset(turned, "transmissionHydraulicOilFilter")
local filterX, filterY, filterZ = worldToLocal(turned.rear, points.getOffsetPosition(turned, filter))
assert(filterX < 0 and math.abs(filterX) < 0.75 and filterY > markerY and filterZ > -1 and filterZ < 0.8,
    "transmission filter stays to the side inside the rear housing")
steer(turned, -0.5)
at(turned, rearDrain, turned.rear, rearX, rearY, rearZ, "drain follows steering after caching")
at(turned, marker, turned.rear, markerX, markerY, markerZ, "cached HUD marker follows steering")
at(turned, filler, turned.rear, filler[1], filler[2], filler[3], "cached filler follows steering")
at(turned, filter, turned.rear, filterX, filterY, filterZ, "filter follows steering")
at(turned, motor, turned.rootNode, motorX, motorY, motorZ, "engine point stays on front frame")
local px, py, pz = points.getOffsetPosition(turned, rearDrain)
assert(points.isDrainWithinReach(turned, rearDrain, px, py, pz), "reach uses the moved half-frame")
assert(not points.isDrainWithinReach(turned, rearDrain, px + 10, py, pz), "distant player cannot reach drain")
assert(points.getDrainOffset(turned, "hydraulicOil") == nil, "inapplicable separate hydraulic drain stays absent")
assert(points.getFluidAccessOffset(turned, "hydraulicOil") == nil, "shared circuit has no separate filler")
local override = {0.2, 0.5, 1}
turned.catalog["servicePoints.coolantDrain"] = override
at(turned, points.getDrainOffset(turned, "coolant"), turned.rootNode, 0.2, 0.5, 1, "catalog drain remains root-local")

do
    local applicable = ADS_Consumables.isConsumableApplicable
    ADS_Consumables.isConsumableApplicable = function(_, key) return key ~= "coolant" end
    local narrow, dual = vehicle(0), vehicle(0)
    for _, wheel in ipairs(narrow.spec_wheels.wheels) do wheel.physics.positionX = wheel.physics.positionX * 0.5 end
    for _, wheel in ipairs(dual.spec_wheels.wheels) do wheel.physics.positionX = wheel.physics.positionX * 0.5 end
    dual.spec_wheels.wheels[5] = {node = dual.rootNode,
        physics = {positionX = 3, positionY = 1.1, positionZ = 2, radius = 0.9}}
    dual.spec_wheels.wheels[6] = {node = dual.rear,
        physics = {positionX = -3, positionY = 1.1, positionZ = -1, radius = 0.9}}
    for _, key in ipairs({"oilFilter", "fuelFilter", "transmissionHydraulicOilFilter", "hydraulicOilFilter"}) do
        local a, b = points.getFilterOffset(narrow, key), points.getFilterOffset(dual, key)
        assert(a ~= nil and b ~= nil, "applicable filter does not require a coolant system")
        for i = 1, 3 do near(a[i], b[i], "dual tyres must not push " .. key .. " outside the housing") end
        assert(math.abs(a[1]) < 0.75 and a[2] > 1.1, "filters stay inside the narrow track and above the axle")
    end
    local oil, fuel = points.getFilterOffset(narrow, "oilFilter"), points.getFilterOffset(narrow, "fuelFilter")
    assert(oil[1] * fuel[1] < 0 and fuel[3] > oil[3] and fuel[3] < 2.2,
        "engine filters occupy distinct sides of the engine, not the front radiator")
    ADS_Consumables.isConsumableApplicable = applicable
end

do
    local applicable = ADS_Consumables.isConsumableApplicable
    ADS_Consumables.isConsumableApplicable = function() return true end
    local a, b = vehicle(0), vehicle(0.6)
    a.capabilities, b.capabilities = {loader = true}, {loader = true}
    local saved = {}
    for _, key in ipairs(points.DRAIN_KEYS) do
        local p, q = points.getDrainOutletOffset(a, key), points.getDrainOutletOffset(b, key)
        assert(p ~= nil and q ~= nil, "articulated loader exposes each applicable fluid")
        local x, y, z = worldToLocal(b.rear, points.getOffsetPosition(b, q))
        local ax, ay, az = worldToLocal(a.rear, points.getOffsetPosition(a, p))
        near(x, ax, "loader geometry independent of steering x")
        near(y, ay, "loader geometry independent of steering y")
        near(z, az, "loader geometry independent of steering z")
        assert(z < 0 and math.abs(x) <= 0.65, "loader points stay in rear housing, away from boom frame")
        saved[key] = {q, x, y, z}
    end
    steer(b, -0.5)
    for key, p in pairs(saved) do at(b, p[1], b.rear, p[2], p[3], p[4], key .. " follows loader rear frame") end
    local oil = points.getFilterOffset(b, "oilFilter")
    local fuel = points.getFilterOffset(b, "fuelFilter")
    local ox, _, oz = worldToLocal(b.rear, points.getOffsetPosition(b, oil))
    local fx, _, fz = worldToLocal(b.rear, points.getOffsetPosition(b, fuel))
    assert(ox * fx < 0 and oz < fz and fz < 0, "loader engine filters remain distinct in rear bay")
    local c = vehicle(0.4)
    c.capabilities = {loader = true}
    local axle = node(0, 0, 0)
    local ax, ay, az = localToWorld(c.rear, 0, 0, -1)
    setTranslation(axle, ax, ay, az)
    c.components[3] = {node = axle, originalTranslation = {0, 0, -2}, originalRotation = {0, 0, 0}}
    c.componentJoints = {c.spec_articulatedAxis.componentJoint, {componentIndices = {2, 3}}}
    for i = 3, 4 do
        c.spec_wheels.wheels[i].node = axle
        c.spec_wheels.wheels[i].physics.positionZ = 0
    end
    local outlet = points.getDrainOutletOffset(c, "motorOil")
    assert(outlet ~= nil, "loader with rear wheels on a third component still has engine service")
    local x, y, z = points.getOffsetPosition(c, outlet)
    setTranslation(axle, ax + 0.5, ay + 0.2, az)
    local nx, ny, nz = points.getOffsetPosition(c, outlet)
    near(nx, x, "axle oscillation cannot move loader outlet x")
    near(ny, y, "axle oscillation cannot move loader outlet y")
    near(nz, z, "axle oscillation cannot move loader outlet z")
    ADS_Consumables.isConsumableApplicable = applicable
end

do
    local function roller(n, x, z, radius)
        return {wheel = {node = n, physics = {positionX = x, positionY = 0.4, positionZ = z, radius = radius}}}
    end
    local function twoTracks(radius)
        local v = vehicle(0)
        v.spec_articulatedAxis = nil
        v.size = {width = 3, height = 3.5, length = 6}
        v.spec_wheels = nil
        v.spec_crawlers = {crawlers = {
            {trackWidth = 0.8, wheels = {roller(v.rootNode, -1.2, -1.8, radius), roller(v.rootNode, -1.2, 1.4, radius)}},
            {trackWidth = 0.8, wheels = {roller(v.rootNode, 1.2, -1.8, radius), roller(v.rootNode, 1.2, 1.4, radius)}}
        }}
        return v
    end
    local small, large = twoTracks(0.2), twoTracks(0.8)
    for _, key in ipairs({"motorOil", "coolant", "transmissionHydraulicOil"}) do
        local a, b = points.getDrainOutletOffset(small, key), points.getDrainOutletOffset(large, key)
        assert(a ~= nil and b ~= nil, "two-track tractor does not require four physical wheels")
        for i = 1, 3 do near(a[i], b[i], "roller radius cannot move " .. key .. " service point") end
        assert(math.abs(a[1]) < 0.8 and a[2] > 0.8, "tracked service stays inside the tracks at body height")
    end
    local noseCoolant = points.getDrainOutletOffset(small, "coolant")
    assert(noseCoolant[3] > 2 and noseCoolant[3] < 3,
        "missing crawler cooling hints keep coolant near the body nose, not the track centre")
    local quad = vehicle(0.6)
    quad.size = {width = 3.1, height = 4, length = 8}
    quad.spec_wheels = nil
    quad.spec_crawlers = {crawlers = {}}
    quad.componentJoints = {quad.spec_articulatedAxis.componentJoint}
    for i = 1, 4 do
        local front = i <= 2
        local frame = front and quad.rootNode or quad.rear
        local z = front and 2 or -1
        local n = node(0, 0, 0)
        local x = i % 2 == 0 and 1.3 or -1.3
        local wx, wy, wz = localToWorld(frame, x, 0, z)
        setTranslation(n, wx, wy, wz)
        local index = #quad.components + 1
        quad.components[index] = {node = n, originalTranslation = {x, 0, front and 2 or -2}, originalRotation = {0, 0, 0}}
        quad.componentJoints[#quad.componentJoints + 1] = {componentIndices = {front and 1 or 2, index}}
        quad.spec_crawlers.crawlers[i] = {trackWidth = 0.8,
            wheels = {roller(n, 0, -0.5, 0.2), roller(n, 0, 0.5, 0.2)}}
    end
    local oil, trans = points.getDrainOutletOffset(quad, "motorOil"), points.getDrainOutletOffset(quad, "transmissionHydraulicOil")
    assert(oil ~= nil and trans ~= nil, "Quadtrac separate track components still yield service points")
    local ox, oy, oz = worldToLocal(quad.rootNode, points.getOffsetPosition(quad, oil))
    local tx, ty, tz = worldToLocal(quad.rear, points.getOffsetPosition(quad, trans))
    steer(quad, -0.5)
    at(quad, oil, quad.rootNode, ox, oy, oz, "Quadtrac engine point follows front frame")
    at(quad, trans, quad.rear, tx, ty, tz, "Quadtrac transmission follows rear frame")
    local trackNode = quad.components[3].node
    setTranslation(trackNode, 99, 99, 99)
    at(quad, oil, quad.rootNode, ox, oy, oz, "track rocking cannot move engine service point")
end

do
    local getFamily, applicable = ADS_VehicleProfile.getFluidCapacityFamily, ADS_Consumables.isConsumableApplicable
    ADS_VehicleProfile.getFluidCapacityFamily = function() return "agricultural" end
    ADS_Consumables.isConsumableApplicable = function(v, key)
        return not (v.shared and (key == "hydraulicOil" or key == "hydraulicOilFilter"))
    end
    local platform = node(0, 1.5, 0, 0.8)
    local base = node(0, 0, 0)
    getName = function(n) return n == platform and "bodyYRot" or "chassis" end
    getVisibility = function() return true end
    getNumOfChildren = function(n) return n == base and 1 or 0 end
    getChildAt = function() return platform end
    local v = {rootNode = base, typeName = "forestryExcavator", size = {width = 3.5, height = 8, length = 11},
        components = {{node = base}}, catalog = {}, spec_AdvancedDamageSystem = {}, spec_motorized = {}}
    local saved = {}
    for _, key in ipairs(points.DRAIN_KEYS) do
        local p = points.getDrainOutletOffset(v, key)
        assert(p ~= nil and p[3] >= -2.8 and p[3] <= 0.6 and math.abs(p[1]) <= 0.75,
            "excavator service uses compact upper body rather than boom-sized vehicle bounds")
        local x, y, z = worldToLocal(platform, points.getOffsetPosition(v, p))
        saved[key] = {p, x, y, z}
    end
    setRotation(platform, 0, -1, 0)
    for key, p in pairs(saved) do at(v, p[1], platform, p[2], p[3], p[4], key .. " follows rotating upper structure") end
    local engine = assert(points.getEngineOffset(v))
    assert(engine.node == platform, "excavator engine is on the upper structure")
    setRotation(platform, 0, 0.5, 0)
    at(v, engine, platform, engine[1], engine[2], engine[3], "cached engine follows the rotating upper structure")
    v.shared = true
    assert(points.getDrainOffset(v, "hydraulicOil") == nil and points.getFilterOffset(v, "hydraulicOilFilter") == nil,
        "fallback geometry cannot override shared-circuit applicability")
    local forest = vehicle(0.5)
    forest.typeName, forest.spec_motorized = "forwarder", {}
    forest.size = {width = 3, height = 4, length = 11}
    forest.componentJoints = {forest.spec_articulatedAxis.componentJoint}
    local forestPoint = points.getDrainOutletOffset(forest, "motorOil")
    local x, y, z = worldToLocal(forest.rootNode, points.getOffsetPosition(forest, forestPoint))
    steer(forest, -0.5)
    at(forest, forestPoint, forest.rootNode, x, y, z, "forwarder engine remains on front frame, not rear load bed")
    local sprayer = {rootNode = base, catalog = {}, typeName = "selfPropelledSprayer", spec_motorized = {}, spec_AdvancedDamageSystem = {},
        size = {width = 4, height = 4, length = 9}}
    local mixer = {rootNode = base, catalog = {}, typeName = "drivableMixerWagon", spec_motorized = {}, spec_AdvancedDamageSystem = {},
        size = {width = 3, height = 3.5, length = 11, lengthOffset = -2}}
    assert(points.getDrainOutletOffset(sprayer, "motorOil")[3] > 0, "unknown sprayer falls back to front engine region")
    assert(points.getDrainOutletOffset(mixer, "motorOil")[3] < -2, "unknown mixer respects rear engine/body offset")
    for _, key in ipairs({"oilFilter", "fuelFilter", "transmissionHydraulicOilFilter", "hydraulicOilFilter"}) do
        assert(points.getFilterOffset(mixer, key) ~= nil, "misc self-propelled machine exposes every applicable screw-on filter")
    end
    ADS_VehicleProfile.getFluidCapacityFamily, ADS_Consumables.isConsumableApplicable = getFamily, applicable
end

-- Real plug lifecycle: collection uses the moving outlet; moving that frame stops the flow.
local tool = {typeName = "ADS_TEST.adsRatchet"}
local playerNode = node(px, py, pz)
local player = {farmId = 1, rootNode = playerNode, getIsInVehicle = function() return false end,
    getIsHoldingHandTool = function() return true end, getHeldHandTool = function() return tool end}
local outlet = points.getDrainOutletOffset(turned, "transmissionHydraulicOil")
at(turned, outlet, turned.rear, markerX, markerY, markerZ, "stream begins at the articulated body point")
local collected = 0
local cart = {}
ADS_OilDrainCart = {
    findStreamReceiver = function(x, y, z)
        local ex, ey, ez = points.getOffsetPosition(turned, outlet)
        near(x, ex, "collection x"); near(y, ey, "collection y"); near(z, ez, "collection z")
        return cart, 0.3
    end,
    collectStreamServer = function(_, _, liters) collected = collected + liters; return liters end
}
local key = "transmissionHydraulicOil"
assert(drain.beginPlugServer(turned, key, player))
g_time = g_time + ADS_Config.SERVICE_POINTS.RATCHET.DURATION_MS
assert(drain.finishPlugServer(turned, key, player))
drain.updateServer(ADS_Config.SERVICE_POINTS.FIELD_DRAIN.UPDATE_MS)
assert(turned.level < 1 and collected > 0, "articulated plug drains into the cart")
local partial = turned.level
steer(turned, 0.8)
drain.updateServer(ADS_Config.SERVICE_POINTS.FIELD_DRAIN.UPDATE_MS)
assert(not drain.isActive(turned) and turned.level == partial and snapshots[#snapshots].token < 0,
    "half-frame displacement stops the server drain without draining more oil")
ADS_OilDrainCart = nil
local spout
adsCanisterHandTool = {
    createPourStream = function(n) spout = n; return {} end,
    updatePourStream = function() return true end,
    deletePourStream = function() end
}
drain.receive(turned, key, 0, 99, 0)
steer(turned, -0.7)
drain.updateClient(16)
local ex, ey, ez = points.getOffsetPosition(turned, outlet)
near(nodes[spout].x, ex, "visual stream follows rear x")
near(nodes[spout].y, ey, "visual stream follows rear y")
near(nodes[spout].z, ez, "visual stream follows rear z")
drain.reset()
print("ADS_ArticulatedServicePointsTest: PASS")
