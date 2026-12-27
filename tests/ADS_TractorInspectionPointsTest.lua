-- Stage 1: tractor manual-inspection points (wheeled, articulated, tracked).
-- Run: python tests/run_tests.py ADS_TractorInspectionPointsTest.lua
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
AttacherJoints = {JOINTTYPE_IMPLEMENT = 3, JOINTTYPE_TRAILER = 1}
AdvancedDamageSystem = {
    getVehicleCapability = function(_, key) return key == "requiresLubrication" end,
    getVehicleCapabilities = function(v) return v.capabilities end,
    hasStoreCategory = function(c, ...)
        for _, actual in ipairs(c ~= nil and c.storeCategories or {}) do
            for i = 1, select("#", ...) do if actual == select(i, ...) then return true end end
        end
        return false
    end
}
local hints = {}
ADS_VehicleProfile = {
    getFluidCapacityFamily = function(v) return v.family or "tractor" end,
    getFrontCoolingPosition = function() end,
    getCatalogValue = function(v, path)
        if path == "servicePoints.ptoLubricationMarker" then return v.authoredPto end
    end,
    getLoaderServicePosition = function() end,
    -- Hints are given in the scanned frame, like the real scan.
    getTractorServicePosition = function(v, root, service, minZ, maxZ)
        local hint = hints[service]
        if hint == nil then return nil end
        local x, y, z = localToLocal(v.rootNode, root, hint[1], hint[2], hint[3])
        if z < minZ or z > maxZ then return nil end
        return x, y, z
    end
}
ADS_Consumables = {isConsumableApplicable = function(v, key)
    return key ~= "ptoLubrication" or not v.disablePto
end}
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints
local config = ADS_Config.SERVICE_POINTS

local function spec() return {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = true}} end
local function wheel(n, x, y, z, r) return {node = n, physics = {positionX = x, positionY = y, positionZ = z, radius = r}} end
local size = {width = 2.6, height = 3.1, length = 5.2, widthOffset = 0, heightOffset = 0, lengthOffset = 0.3}

local function rigidTractor(withHitch)
    local root = node(0, 0, 0)
    local v = {rootNode = root, size = size, capabilities = {}, spec_AdvancedDamageSystem = spec(), spec_motorized = {},
        getIsADSExcluded = function() return false end,
        spec_wheels = {wheels = {wheel(root, -0.9, 0.6, 1.4, 0.6), wheel(root, 0.9, 0.6, 1.4, 0.6),
            wheel(root, -1.0, 0.9, -1.1, 0.9), wheel(root, 1.0, 0.9, -1.1, 0.9)}}}
    if withHitch then
        local transform = node(0, 0.55, -2.0)
        v.spec_attacherJoints = {attacherJoints = {
            {jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, jointTransform = node(0, 0.5, 2.3), bottomArm = {rotationNode = node(0, 1, 1.8)}}, -- front hitch
            {jointType = AttacherJoints.JOINTTYPE_TRAILER, jointTransform = node(0, 0.4, -2.4)},
            {jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, jointTransform = transform,
                bottomArm = {rotationNode = node(0, 0.72, -1.55), armLeft = node(0.34, 0.71, -1.56),
                    armLeftReferenceNode = node(0.45, 0.55, -2), armRightReferenceNode = node(-0.45, 0.55, -2)}}}}
    end
    return v
end

local function distance(a, b) return math.sqrt((a[1]-b[1])^2 + (a[2]-b[2])^2 + (a[3]-b[3])^2) end
local function checkApart(v, label)
    local positions = {}
    for _, key in ipairs(S.DRAIN_KEYS) do
        local m = S.getInspectionFluidOffset(v, key)
        if m then positions[#positions + 1] = {key, {S.getOffsetPosition(v, m)}} end
    end
    for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
        local m = S.getInspectionPointOffset(v, key)
        if m then positions[#positions + 1] = {key, {S.getOffsetPosition(v, m)}} end
    end
    for i = 1, #positions do
        for j = i + 1, #positions do
            local d = distance(positions[i][2], positions[j][2])
            assert(d >= config.POINT_MIN_SEPARATION - 1e-6,
                string.format("%s: %s and %s only %.3f m apart", label, positions[i][1], positions[j][1], d))
        end
    end
end

-- Wheeled tractor: every tractor key except the work unit is inferred, on the right side and region.
local v = rigidTractor(true)
for _, key in ipairs({"airFilter", "battery", "radiator", "airIntake", "chassisLubrication", "hitchLubrication", "loaderLubrication"}) do
    local info = S.getPointInfo(v, key)
    assert(info.source == "inferred", key .. " inferred on a wheeled tractor, got " .. tostring(info.source))
    local m = info.marker
    assert(m[2] <= size.heightOffset + config.POINT_MAX_HEIGHT_ABOVE_GROUND + 1e-9, key .. " within hand reach")
    assert(math.abs(m[1] - size.widthOffset) <= size.width / 2, key .. " inside the body width")
end
assert(S.getPointInfo(v, "workUnitLubrication").source == "fallback", "tractors have no inferred work unit")
local p = function(key) return S.getPointInfo(v, key).marker end
local oilFilter = S.getFilterOffset(v, "oilFilter")
assert(p("airFilter")[1] * oilFilter[1] < 0, "air filter opposite the oil filter")
assert(p("airIntake")[1] * p("airFilter")[1] > 0, "pre-cleaner on the air-filter side")
assert(p("airIntake")[2] > p("airFilter")[2], "pre-cleaner above the air filter")
assert(math.abs(p("radiator")[1]) < 1e-9 and p("radiator")[3] > p("airFilter")[3], "radiator centred at the front")
assert(p("battery")[1] * S.getFilterOffset(v, "fuelFilter")[1] < 0, "battery opposite the fuel filter")
assert(p("battery")[3] < 1.4 and p("battery")[3] > -1.1, "battery between the axles by default")
assert(math.abs(p("chassisLubrication")[3] - 1.4) < 0.31 and math.abs(math.abs(p("chassisLubrication")[1]) - 0.72) < 1e-6,
    "chassis grease at the front kingpin")
local pin = p("hitchLubrication")
assert(pin[1] == 0.34 and pin[2] == 0.71 and pin[3] == -1.56, "grease follows the rear lower link pin")
assert(S.getLubricationPointOffset(v, "ptoLubrication") == nil, "a tractor without a PTO has no grease point")

local withPto = rigidTractor(true)
withPto.spec_powerTakeOffs = {outputPowerTakeOffs = {
    {outputNode = node(0, 0.85, 2.4)},
    {outputNode = 0},
    {outputNode = node(0.35, 0.71, -1.56)},
    {skipToInputAttacherIndex = 3}}}
local pto, ptoReach = S.getLubricationPointOffset(withPto, "ptoLubrication")
assert(pto == ptoReach and pto == S.getInspectionPointOffset(withPto, "ptoLubrication", true),
    "manual inspection and the grease gun share the accessible PTO outlet")
assert(pto[2] == 0.71 and pto[3] == -1.56 and distance(pto, pin) >= config.POINT_MIN_SEPARATION - 1e-6,
    "the rear outlet takes priority and moves aside only enough to clear the lower link pin")
assert(distance(pin, S.getPointInfo(withPto, "hitchLubrication").marker) < 1e-6, "the hitch stays at its own pivot")
assert(S.getEditableOffset(withPto, "grease/ptoLubrication/marker") == pto
    and S.getEditableOffset(withPto, "grease/ptoLubrication/check") == pto,
    "both editor roles can resolve the real PTO point")

local frontPto = rigidTractor(false)
frontPto.spec_wheels = nil
frontPto.spec_powerTakeOffs = {outputPowerTakeOffs = {{outputNode = node(0, 0.8, 2.4)}}}
assert(distance(S.getLubricationPointOffset(frontPto, "ptoLubrication"), {0, 0.8, 2.4}) < 1e-6,
    "a front-only PTO remains available even without supported wheel geometry")
local authored = rigidTractor(true)
authored.spec_powerTakeOffs = withPto.spec_powerTakeOffs
authored.authoredPto = {-0.22, 0.9, -1.9}
assert(S.getLubricationPointOffset(authored, "ptoLubrication") == authored.authoredPto,
    "the catalog can position the PTO point explicitly")
local passthrough = rigidTractor(true)
passthrough.spec_powerTakeOffs = {outputPowerTakeOffs = {{skipToInputAttacherIndex = 3}}}
assert(S.getEditableOffset(passthrough, "grease/ptoLubrication/marker") == nil,
    "a passthrough alone has no output to service")
local disabled = rigidTractor(true)
disabled.spec_powerTakeOffs = withPto.spec_powerTakeOffs
disabled.disablePto = true
assert(S.getInspectionPointOffset(disabled, "ptoLubrication", true) == nil,
    "the PTO point respects applicability")

local raised = rigidTractor(true)
local joint = raised.spec_attacherJoints.attacherJoints[3]
setTranslation(joint.jointTransform, 0, 1.3, -1.9)
joint.bottomArm.armLeftReferenceNode = nil
local axis = S.getInspectionPointOffset(raised, "hitchLubrication", true)
assert(axis[1] == config.TRACTOR_GEOMETRY.POINT_HITCH_SIDE_OFFSET and axis[2] == 0.72 and axis[3] == -1.55,
    "width-adjustable links use the hinge axis regardless of hook height")
local missing = rigidTractor(true)
missing.spec_attacherJoints.attacherJoints[3].bottomArm = nil
assert(S.getInspectionPointOffset(missing, "hitchLubrication")[3] > -1.9, "fallback stays inboard of the hooks")
assert(p("loaderLubrication")[1] * p("battery")[1] < 0, "loader bracket away from the battery")
checkApart(v, "wheeled")

-- Dual tyres can widen the vehicle envelope without widening the hood or gearbox.
local wide = rigidTractor(true)
wide.size = {width = 5.2, height = size.height, length = size.length, lengthOffset = size.lengthOffset}
local wheels = wide.spec_wheels.wheels
wheels[5] = wheel(wide.rootNode, -2.1, 0.9, -1.1, 0.9)
wheels[6] = wheel(wide.rootNode, 2.1, 0.9, -1.1, 0.9)
for _, key in ipairs(S.DRAIN_KEYS) do
    local normal = S.getFluidAccessOffset(v, key)
    local widened = S.getFluidAccessOffset(wide, key)
    assert(math.abs(widened[1]) < 0.45 and math.abs(widened[1] - normal[1]) < 1e-6,
        key .. " stays in the housing when dual tyres widen the tractor")
end
checkApart(wide, "dual tyres")

-- A powered custom type such as Modding Welt's Case1455xl is still a tractor
-- by its shop category, even when fluid capacity classification is agricultural.
local custom = rigidTractor(true)
custom.family = "agricultural"
custom.capabilities = {resolvedVehicleType = "Mod.Case1455xl", storeCategories = {"tractorsS"}}
for _, fluid in ipairs(S.DRAIN_KEYS) do
    local expected, actual = S.getDrainOutletOffset(v, fluid), S.getDrainOutletOffset(custom, fluid)
    assert(distance(actual, expected) < 1e-6, "powered custom tractor preserves " .. fluid .. " outlet layout")
end
for _, key in ipairs({"oilFilter", "fuelFilter", "transmissionHydraulicOilFilter", "hydraulicOilFilter"}) do
    assert(distance(S.getFilterOffset(custom, key), S.getFilterOffset(v, key)) < 1e-6,
        "powered custom tractor preserves " .. key .. " placement")
end
for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
    if key ~= "ptoLubrication" and not S.isHarvestLubricationPointKey(key) then
        assert(distance(S.getPointInfo(custom, key).marker, S.getPointInfo(v, key).marker) < 1e-6,
            "powered custom tractor preserves manual-inspection " .. key .. " placement")
    end
end

-- Without a rear implement joint the hitch point sits behind the rear axle.
v = rigidTractor(false)
local hitch = S.getPointInfo(v, "hitchLubrication").marker
assert(math.abs(hitch[3] - (-1.1 - 0.9 * config.TRACTOR_GEOMETRY.POINT_HITCH_FALLBACK_REAR_RADIUS_RATIO)) < 0.31, "hitch fallback")

-- A battery hint in front of the cab moves the battery (and the loader bracket to the other side).
hints.battery = {-0.5, 1.0, 1.8}
v = rigidTractor(true)
assert(p("battery")[1] < 0 and math.abs(p("battery")[3] - 1.8) < 0.31, "battery follows its hint's side and length")
assert(math.abs(p("battery")[2] - (0.9 - 0.9 * 0.10)) < 1e-6, "battery height stays the axle rule")
assert(p("loaderLubrication")[1] > 0, "loader bracket flips with the battery side")
hints.battery = nil
checkApart(v, "battery hint")

-- Articulated tractor: points are component-local and do not depend on the steering pose at first use.
local function articulated(angle)
    local front, rear = node(10, 0, 20, -0.3), node(0, 0, 0)
    local a = {rootNode = front, rear = rear, size = {width = 3, height = 3.6, length = 7.5, widthOffset = 0, heightOffset = 0, lengthOffset = -1},
        capabilities = {}, spec_AdvancedDamageSystem = spec(), spec_motorized = {},
        getIsADSExcluded = function() return false end,
        getParentComponent = function(self, n) return (n == self.hitchNode or n == self.pivot or n == self.ptoOutlet) and rear or front end,
        components = {
            {node = front, originalTranslation = {0, 0, 0}, originalRotation = {0, 0, 0}},
            {node = rear, originalTranslation = {0, 0, -1.6}, originalRotation = {0, 0, 0}}},
        spec_articulatedAxis = {componentJoint = {componentIndices = {1, 2}}},
        spec_wheels = {wheels = {wheel(front, -1.1, 0.95, 1.2, 0.95), wheel(front, 1.1, 0.95, 1.2, 0.95),
            wheel(rear, -1.1, 0.95, -1.4, 0.95), wheel(rear, 1.1, 0.95, -1.4, 0.95)}}}
    -- Steer: the rear half swings around the joint before anything is cached.
    local x, y, z = localToWorld(front, 0, 0, -1.6)
    setTranslation(rear, x, y, z)
    setRotation(rear, 0, nodes[front].yaw + angle, 0)
    a.hitchNode = node(0, 0, 0)
    local hx, hy, hz = localToWorld(rear, 0, 0.6, -3.2)
    setTranslation(a.hitchNode, hx, hy, hz)
    nodes[a.hitchNode].yaw = nodes[rear].yaw
    a.pivot = node(localToWorld(rear, 0, 0.85, -2.05))
    a.ptoOutlet = node(localToWorld(rear, 0, 0.9, -2.1))
    a.spec_powerTakeOffs = {outputPowerTakeOffs = {
        {outputNode = node(localToWorld(front, 0, 0.8, 2.1))}, {outputNode = a.ptoOutlet}}}
    a.spec_attacherJoints = {attacherJoints = {{jointType = AttacherJoints.JOINTTYPE_IMPLEMENT,
        jointTransform = a.hitchNode, bottomArm = {rotationNode = a.pivot}}}}
    return a
end
local straight, steered = articulated(0), articulated(0.55)
for _, key in ipairs({"airFilter", "battery", "radiator", "airIntake", "chassisLubrication", "hitchLubrication", "loaderLubrication", "ptoLubrication"}) do
    local m1, m2 = S.getPointInfo(straight, key).marker, S.getPointInfo(steered, key).marker
    assert(m1.node ~= nil and m2.node ~= nil, key .. " is component-local on an articulated tractor")
    assert((m1.node == straight.rootNode) == (m2.node == steered.rootNode), key .. " keeps its half-frame")
    for i = 1, 3 do
        assert(math.abs(m1[i] - m2[i]) < 1e-6, string.format("%s offset %d independent of steering (%.4f vs %.4f)", key, i, m1[i], m2[i]))
    end
end
assert(S.getPointInfo(steered, "hitchLubrication").marker.node == steered.rear, "hitch grease on the rear half")
local steeredPto = S.getLubricationPointOffset(steered, "ptoLubrication")
assert(steeredPto.node == steered.rear, "PTO grease on the rear half")
assert(S.getPointInfo(steered, "chassisLubrication").marker.node == steered.rootNode, "front axle grease on the front half")
assert(S.getPointInfo(steered, "radiator").marker.node == steered.rootNode, "radiator on the front half")
local hitchLocal = S.getPointInfo(steered, "hitchLubrication").marker
assert(math.abs(hitchLocal[3] - -2.05) < 1e-6, "hitch point follows the rear joint in the rear frame")

-- Reserve edits before the PTO and the articulated layout choose positions.
do
    local model = "test:tractor"
    local oldMission = g_currentMission
    g_currentMission = {getIsServer = function() return false end}
    ADS_VehicleProfile.getCatalogKey = function() return model end
    function fileExists() return false end
    function getName() return "axle" end
    dofile("scripts/core/ADS_ServicePointOverrides.lua")
    local unit = rigidTractor(false)
    unit.spec_powerTakeOffs = {outputPowerTakeOffs = {{outputNode = node(0, 0.8, 2.4)}}}
    ADS_ServicePointOverrides.applyProfile(model, "", 1, {
        ["manual/battery/marker"] = {0, 0.8, 2.4, anchor = "root"}
    })
    local shaft = S.getLubricationPointOffset(unit, "ptoLubrication")
    local fixed = S.getInspectionPointOffset(unit, "battery")
    assert(fixed.edited and fixed[1] == 0 and math.abs(distance(fixed, shaft) - config.POINT_MIN_SEPARATION) < 1e-6)

    -- The finding is not yet visible. The axle's live pose differs from its
    -- construction pose, which places the saved point at the old air filter.
    local filter = S.getPointInfo(straight, "airFilter").marker
    assert(filter.node == straight.rootNode)
    ADS_ServicePointOverrides.applyProfile(model, "", 2, {
        ["finding/alternator/marker"] = {filter[1], filter[2], filter[3] - 1, anchor = "component/3/axle"}
    })
    for _, angle in ipairs({0, 0.55}) do
        local machine = articulated(angle)
        machine.components[3] = {node = node(10, -1, 21, angle),
            originalTranslation = {0, 0, 1}, originalRotation = {0, 0, 0}}
        local last = nextNode
        local automatic = S.getPointInfo(machine, "airFilter").marker
        assert(distance(automatic, filter) >= config.POINT_MIN_SEPARATION - 1e-6)
        for id = last + 1, nextNode do assert(nodes[id] == nil, "construction reference leaked") end
    end
    ADS_ServicePointOverrides, g_currentMission = nil, oldMission
end

-- Steering later carries points with their half-frame.
local before = {S.getOffsetPosition(steered, S.getPointInfo(steered, "hitchLubrication").marker)}
local beforePto = {S.getOffsetPosition(steered, steeredPto)}
setRotation(steered.rear, 0, nodes[steered.rootNode].yaw - 0.4, 0)
local after = {S.getOffsetPosition(steered, S.getPointInfo(steered, "hitchLubrication").marker)}
local rx, ry, rz = worldToLocal(steered.rear, after[1], after[2], after[3])
assert(math.abs(rz - hitchLocal[3]) < 1e-6 and distance(before, after) > 0.1, "rear point moves with the rear half")
assert(distance(beforePto, {S.getOffsetPosition(steered, steeredPto)}) > 0.1, "the PTO outlet moves with the rear frame")

-- Tracked tractor (two crawlers): the same rules work from the crawler supports.
local root = node(0, 0, 0)
local function track(x)
    return {trackWidth = 0.6, wheels = {{wheel = {node = root, physics = {positionX = x, positionY = 0.5, positionZ = 1.6}}},
        {wheel = {node = root, physics = {positionX = x, positionY = 0.5, positionZ = -1.6}}}}}
end
local crawler = {rootNode = root, size = {width = 3, height = 3.4, length = 6.5, widthOffset = 0, heightOffset = 0, lengthOffset = 0.2},
    capabilities = {}, spec_AdvancedDamageSystem = spec(), spec_motorized = {}, getIsADSExcluded = function() return false end,
    spec_crawlers = {crawlers = {track(-1.1), track(1.1)}}}
for _, key in ipairs({"airFilter", "battery", "radiator", "airIntake", "chassisLubrication", "hitchLubrication", "loaderLubrication"}) do
    assert(S.getPointInfo(crawler, key).source == "inferred", key .. " inferred on a tracked tractor")
end
checkApart(crawler, "tracked")
-- A wide tractor may put the interaction on a side surface without moving the inspection marker.
local wideBody = rigidTractor(true)
wideBody.size = {width = 3.6, height = 3.3, length = 5.2, lengthOffset = 0.1}
CollisionFlag = {VEHICLE = 4}
function getParent() return 0 end
function localDirectionToWorld(_, x, y, z) return x, y, z end
function raycastAll(x, y, z, dx, _, _, length, callback, probe)
    local sideX = -dx * 0.80
    local hitDistance = (sideX - x) / dx
    if hitDistance >= 0 and hitDistance <= length then
        probe[callback](probe, wideBody.rootNode, sideX, y, z, hitDistance)
    end
end

local gun, reach = S.getLubricationPointOffset(wide, "hitchLubrication")
assert(gun == S.getInspectionPointOffset(wide, "hitchLubrication", true) and gun[1] == pin[1] and gun[3] == pin[3],
    "dual tyres cannot project the rear pin onto a side panel")
assert(S.isDrainWithinReach(wide, reach, 0, 0, -3.0), "the pin is reachable on foot behind the tractor")
local radiator, radiatorReach = S.getInspectionPointOffset(wideBody, "radiator", true)
assert(radiator == S.getPointInfo(wideBody, "radiator").marker and radiator[1] == 0,
    "the radiator stays visible at the grille")
assert(radiatorReach.exteriorSide == 1 and radiatorReach ~= radiator,
    "the radiator can still be checked from the side")
local filler, fillReach = S.getInspectionFluidOffset(wideBody, "motorOil")
local oilCheck, oilReach = S.getInspectionFluidOffset(wideBody, "motorOil", true)
assert(oilCheck == S.getFluidAccessOffset(wideBody, "motorOil") and oilCheck ~= filler,
    "the manual oil check keeps its original marker")
assert(filler.exteriorSide == 1 and oilReach == fillReach and filler ~= fillReach and math.abs(filler[1] - 0.8) < 1e-6,
    "pouring and side access still use the reachable filler position")

print("ADS tractor inspection points: wheeled, hints, hitch, articulated steering and tracked passed")
