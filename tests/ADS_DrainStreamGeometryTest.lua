-- Exercise real drain presentation and shared stream geometry, not a mocked renderer.
g_currentModName, g_currentModDirectory, g_time = "ADS_TEST", "", 0
dofile("scripts/ADS_Config.lua")
local nodes, nextNode = {}, 0
local function node(name, parent)
    nextNode = nextNode + 1
    nodes[nextNode] = {name = name, parent = parent, children = {}, x = 0, y = 0, z = 0, visible = true}
    if parent then table.insert(nodes[parent].children, nextNode) end
    return nextNode
end
function createTransformGroup(name) return node(name) end
function getRootNode() return 0 end
function link(parent, child)
    local old = nodes[child].parent
    if old then
        for i, id in ipairs(nodes[old].children) do
            if id == child then table.remove(nodes[old].children, i); break end
        end
    end
    nodes[child].parent = parent ~= 0 and parent or nil
    if parent ~= 0 then table.insert(nodes[parent].children, child) end
end
function delete(id)
    while #nodes[id].children > 0 do delete(nodes[id].children[1]) end
    link(0, id)
    nodes[id] = nil
end
function entityExists(id) return nodes[id] ~= nil end
function getNumOfChildren(id) return #nodes[id].children end
function getChildAt(id, index) return nodes[id].children[index + 1] end
function getChild(id, name)
    for _, child in ipairs(nodes[id].children) do if nodes[child].name == name then return child end end
end
function setTranslation(id, x, y, z) nodes[id].x, nodes[id].y, nodes[id].z = x, y, z end
function getWorldTranslation(id)
    local n = nodes[id]
    local x, y, z = n.x, n.y, n.z
    if n.parent then
        local px, py, pz = getWorldTranslation(n.parent)
        x, y, z = x + px, y + py, z + pz
    end
    return x, y, z
end
function localToWorld(id, x, y, z)
    local px, py, pz = getWorldTranslation(id)
    return px + x, py + y, pz + z
end
function worldToLocal(id, x, y, z)
    local px, py, pz = getWorldTranslation(id)
    return x - px, y - py, z - pz
end
function worldDirectionToLocal(_, x, y, z) return x, y, z end
function setVisibility(id, visible) nodes[id].visible = visible end
function setDirection(id, x, y, z) nodes[id].direction = {x, y, z} end
function setScale(id, x, y, z) nodes[id].scale = {x, y, z} end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, ROAD = 8, VEHICLE = 16}
function raycastAll() end
function getTerrainHeightAtWorldPos() return 0 end
g_i3DManager = {
    loadSharedI3DFile = function(_, filename)
        assert(filename == ADS_Config.HAND_TOOLS.POUR_STREAM.FILENAME)
        local root = node("root")
        local stream = node("stream", root)
        for _, name in ipairs({"streamMotorOil", "streamUtto", "streamHydraulic", "streamCoolant", "streamDiesel"}) do
            local group = node(name, stream)
            for i = 1, 10 do node("segment" .. i, group) end
        end
        return root, root
    end,
    releaseSharedI3DFile = function() end
}
local chassis = node("chassis")
setTranslation(chassis, 3, 0.5, 4)
local vehicle = {rootNode = chassis, spec_AdvancedDamageSystem = {}}
local marker = {0.2, 1.4, 0.8}
ADS_VehicleProfile = {getCatalogValue = function(_, path)
    if path == "servicePoints.motorOilDrain" then return {0, 0.4, 1} end
    if path == "servicePoints.motorOilMarker" then return marker end
end}
ADS_Consumables = {isConsumableApplicable = function() return true end}
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/items/ADS_CanisterHandTool.lua")
dofile("scripts/core/ADS_FieldDrain.lua")
local function near(a, b, message) assert(math.abs(a - b) < 0.000001, message) end
local function bounds()
    local top, bottom, count = -math.huge, math.huge, 0
    for id, n in pairs(nodes) do
        if n.direction and n.visible and nodes[n.parent].visible then
            local x, y, z = getWorldTranslation(id)
            near(x, 3 + marker[1], "stream x stays at the displayed point")
            near(z, 4 + marker[3], "stream z stays at the displayed point")
            near(n.direction[2], -1, "drain falls vertically")
            top, bottom, count = math.max(top, y), math.min(bottom, y - n.scale[3]), count + 1
        end
    end
    assert(count > 0, "an active drain has visible geometry")
    return top, bottom
end
ADS_FieldDrain.receive(vehicle, "motorOil", 0, 1, 0)
ADS_FieldDrain.updateClient(16)
local top, bottom = bounds()
near(top, 0.5 + marker[2], "stream begins exactly at the body point")
near(bottom, 0, "stream reaches the ground on its first visible frame")
setTranslation(chassis, 3, 0.7, 4)
ADS_FieldDrain.updateClient(16)
top, bottom = bounds()
near(top, 0.7 + marker[2], "stream follows chassis height without a top gap")
near(bottom, 0, "changing chassis height does not lift the stream off the floor")
ADS_FieldDrain.receive(vehicle, "motorOil", 0, 1, 0.6)
ADS_FieldDrain.updateClient(16)
top, bottom = bounds()
near(bottom, top - 0.6, "a receiving tray ends the stream instead of the floor")
ADS_FieldDrain.receive(vehicle, "motorOil", 0, -1, 0.6)
ADS_FieldDrain.updateClient(16)
local stoppedTop = bounds()
assert(stoppedTop < top, "only a stopped flow detaches and falls away from the outlet")
ADS_FieldDrain.updateClient(1000)
assert(not ADS_FieldDrain.isActive(vehicle), "stopped liquid finishes falling")
ADS_FieldDrain.reset()

-- The portable pan's rim catches the stream, while the animated surface ends it.
dofile("scripts/items/ADS_OilDrainCart.lua")
dofile("scripts/items/ADS_DrainPan.lua")
local panNodes = {oilCatchArea = node("oilCatchArea"), streamOutlet = node("streamOutlet"),
    fluidSurface = node("fluidSurface")}
I3DUtil = {indexToObject = function(_, name) return panNodes[name] end}
ADS_OilBarrels = {pallets = {}, register = function() end, unregister = function() end}
local pan = {isAddedToPhysics = true}
local x, z = 3 + marker[1], 4 + marker[3]
local rimY = 0.122
setTranslation(panNodes.oilCatchArea, x, rimY, z)
setTranslation(panNodes.fluidSurface, x, 0.010, z)
setVisibility(panNodes.fluidSurface, false)
ADS_DrainPan.onRegistered(pan)

local panDrop = 0.7 + marker[2] - rimY
ADS_FieldDrain.receive(vehicle, "motorOil", 0, 2, panDrop)
ADS_FieldDrain.updateClient(16)
top, bottom = bounds()
near(bottom, 0.010, "the stream reaches the bottom of the empty pan")

setVisibility(panNodes.fluidSurface, true)
for _, surfaceY in ipairs({0.064, 0.117}) do
    setTranslation(panNodes.fluidSurface, x, surfaceY, z)
    ADS_FieldDrain.updateClient(16)
    top, bottom = bounds()
    near(top, 0.7 + marker[2], "the rising level does not move the start of the stream")
    near(bottom, surfaceY, "the stream follows the surface between drain snapshots")
end

ADS_DrainPan.onDelete(pan)
ADS_FieldDrain.receive(vehicle, "motorOil", 0, 2, 0)
ADS_FieldDrain.updateClient(16)
top, bottom = bounds()
near(bottom, 0, "the stream reaches the ground when the pan is removed")
ADS_FieldDrain.reset()

-- A held tool still grows its ballistic stream instead of appearing full-length.
local spout = node("heldSpout")
local stream = adsCanisterHandTool.createPourStream(spout)
assert(adsCanisterHandTool.updatePourStream(stream, true, "coolant", 0.01, 0.4, 16, true))
local length = 0
for _, segment in ipairs(stream.segments.coolant) do
    local n = nodes[segment]
    if n.visible then length = length + n.scale[3] end
end
assert(length > 0 and length <= ADS_Config.HAND_TOOLS.POUR_STREAM.FALL_SPEED * 0.016 + 0.01,
    "held canister preserves the progressive startup")
adsCanisterHandTool.resetPourStream(stream)
local gunEffect = ADS_Config.HAND_TOOLS.OIL_GUN_POUR_EFFECT
assert(adsCanisterHandTool.updatePourStream(stream, true, "diesel", gunEffect.STREAM_RADIUS.diesel, gunEffect.EXIT_SPEED, 100))
assert(stream.activeKey == "diesel" and nodes[stream.groups.diesel].visible
    and nodes[stream.segments.diesel[1]].visible, "the diesel nozzle activates its own stream")
local defaultRadius, defaultSpeed = stream.radius, stream.exitSpeed
for _, factor in ipairs({ 0.1, 1.25, 1 }) do
    assert(adsCanisterHandTool.updatePourStream(stream, true, "diesel", defaultRadius, defaultSpeed,
        100, nil, nil, nil, factor))
    near((stream.radius / defaultRadius)^2 * stream.exitSpeed / defaultSpeed, factor,
        "the live stream area and speed reflect a changed flow")
end
near(stream.radius, defaultRadius, "the original stream width returns at normal flow")
near(stream.exitSpeed, defaultSpeed, "the original jet speed returns at normal flow")
adsCanisterHandTool.resetPourStream(stream)
local panPose = ADS_Config.HAND_TOOLS.DRAIN_PAN
assert(adsCanisterHandTool.updatePourStream(stream, true, "coolant", panPose.STREAM_RADIUS, 0, 100))
local verticalSegments = 0
for _, segment in ipairs(stream.segments.coolant) do
    local n = nodes[segment]
    if n.visible then
        verticalSegments = verticalSegments + 1
        near(n.direction[2], -1, "the portable pan stream leaves the spout vertically")
    end
end
assert(verticalSegments == 1, "the pan stream has no ballistic bend")
adsCanisterHandTool.deletePourStream(stream)
local jet = adsCanisterHandTool.createPourStream(spout)
local hosePose = ADS_Config.SERVICE_POINTS.DRAIN_HOSE
assert(adsCanisterHandTool.updatePourStream(jet, true, "motorOil", 0.01, hosePose.EXIT_SPEED,
    100, false, hosePose.POUR_CLEARANCE_METERS, hosePose.ARC_TIME))
local arcEnd = jet.points[#jet.segments.motorOil]
near(arcEnd[3], hosePose.EXIT_SPEED * hosePose.ARC_TIME, "the pressure jet exits forward")
near(arcEnd[2], -0.5 * ADS_Config.HAND_TOOLS.POUR_STREAM.GRAVITY * hosePose.ARC_TIME^2,
    "gravity bends the pressure jet down")
near(jet.points[#jet.segments.motorOil + 1][3], arcEnd[3], "the final fall stays below the arc end")
adsCanisterHandTool.deletePourStream(jet)
print("ADS_DrainStreamGeometryTest: PASS")
