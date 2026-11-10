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
    hasStoreCategory = function() return false end
}
ADS_VehicleProfile = {
    getFluidCapacityFamily = function() return "heavyTractor" end,
    getFrontCoolingPosition = function() end,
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
local before = 0
for _ in pairs(nodes) do before = before + 1 end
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
local motorX, motorY, motorZ = worldToLocal(turned.rootNode, points.getDrainPosition(turned, "motorOil"))
assert(motorZ > 0.8 and motorZ < 2.18, "engine access stays near the front axle")
local marker = points.getMarkerOffset(turned, "transmissionHydraulicOil")
local markerX, markerY, markerZ = worldToLocal(turned.rear, points.getOffsetPosition(turned, marker))
assert(markerY > rearY and markerZ > -1 and markerZ < 0.8, "outlet stays inside the rear housing")
local filter = points.getFilterOffset(turned, "transmissionHydraulicOilFilter")
local filterX, filterY, filterZ = worldToLocal(turned.rear, points.getOffsetPosition(turned, filter))
assert(filterX < 0 and math.abs(filterX) < 0.75 and filterY > markerY and filterZ > -1 and filterZ < 0.8,
    "transmission filter stays to the side inside the rear housing")
steer(turned, -0.5)
at(turned, rearDrain, turned.rear, rearX, rearY, rearZ, "drain follows steering after caching")
at(turned, marker, turned.rear, markerX, markerY, markerZ, "cached HUD marker follows steering")
at(turned, filter, turned.rear, filterX, filterY, filterZ, "filter follows steering")
at(turned, motor, turned.rootNode, motorX, motorY, motorZ, "engine point stays on front frame")
local px, py, pz = points.getOffsetPosition(turned, rearDrain)
assert(points.isDrainWithinReach(turned, rearDrain, px, py, pz), "reach uses the moved half-frame")
assert(not points.isDrainWithinReach(turned, rearDrain, px + 10, py, pz), "distant player cannot reach drain")
assert(points.getDrainOffset(turned, "hydraulicOil") == nil, "inapplicable separate hydraulic drain stays absent")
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
