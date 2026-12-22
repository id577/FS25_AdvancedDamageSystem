-- Visual finding points: selection from component faults and rough placement by vehicle family.
-- Run: python tests/run_tests.py ADS_FindingPointsTest.lua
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
    getVehicleCapabilities = function(v) return v.capabilities end,
    hasStoreCategory = function() return false end
}
local hints = {}
ADS_VehicleProfile = {
    getFluidCapacityFamily = function() return "tractor" end,
    getFrontCoolingPosition = function() end,
    getCatalogValue = function() return nil end,
    -- Hints are given in the scanned frame, like the real scan.
    getTractorServicePosition = function(v, root, service, minZ, maxZ)
        local hint = hints[service]
        if hint == nil then return nil end
        local x, y, z = localToLocal(v.rootNode, root, hint[1], hint[2], hint[3])
        if z < minZ or z > maxZ then return nil end
        return x, y, z
    end
}
ADS_Consumables = {isConsumableApplicable = function() return true end}

local function wheel(n, x, y, z, r) return {node = n, physics = {positionX = x, positionY = y, positionZ = z, radius = r}} end
math.clamp = math.clamp or function(v, a, b) return math.min(math.max(v, a), b) end
Class = function(class) return {__index = class} end
MessageDialog = {}
g_i18n = {getText = function(_, key) return key end}
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/ADS_InspectionDialog.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
local S = ADS_ServicePoints
local config = ADS_Config.SERVICE_POINTS

-- Findings: component faults only, past their stage, applicable, furthest stage per component.
local applicable = true
ADS_VehiclePerformance = {CONDITION_KINDS = {COMPONENT = "component", STATE = "state"},
    isEntryApplicable = function(_, entry) return entry.blocked ~= true and applicable end,
    ConditionRegistry = {
        HOSES = {kind = "component", componentId = "hydraulicHoses", inspection = {
            {startProgress = 0.0, additional = "weeping"}, {startProgress = 0.35, additional = "damaged"}}},
        HITCH = {kind = "component", componentId = "threePointHitch", inspection = {{startProgress = 0.25, additional = "hitch"}}},
        TURBO = {kind = "component", componentId = "turbocharger", inspection = {{startProgress = 0.25, additional = "turbo", blocked = true}}},
        COLD = {kind = "state", inspection = {{startProgress = 0, additional = "never"}}},
        FRONT = {kind = "component", componentId = "frontDriveAxle", inspection = {{startProgress = 0.25, additional = "axle"}}}
    }}
local breakdowns = {HOSES = {breakdownProgress = 0.5}, HITCH = {breakdownProgress = 0.3}, TURBO = {breakdownProgress = 0.9},
    COLD = {breakdownProgress = 1}, FRONT = {breakdownProgress = 0.1}}
local probe = {getActiveBreakdowns = function() return breakdowns end}
local findings = ADS_InspectionDialog.getVisualFindings(probe)
assert(#findings == 2 and findings[1].componentId == "hydraulicHoses" and findings[2].componentId == "threePointHitch",
    "only visible component findings, sorted by component")
assert(findings[1].textKey == "damaged", "the furthest stage of a component wins")
assert(ADS_InspectionDialog.getFindingCondition(probe, "threePointHitch") == "hitch", "finding condition is its text")
assert(ADS_InspectionDialog.getFindingCondition(probe, "turbocharger") == "ads_inspection_no_suspicious_symptoms",
    "a finding no longer present reads as no symptoms")

-- Placement on a wheeled tractor: near the family's own anchor point, apart from everything, in reach.
local root = node(0, 0, 0)
local tractor = {rootNode = root, capabilities = {}, spec_motorized = {}, getIsADSExcluded = function() return false end,
    size = {width = 2.6, height = 3.1, length = 5.2, widthOffset = 0, heightOffset = 0, lengthOffset = 0.3},
    spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {requiresBlowOut = true}},
    spec_wheels = {wheels = {wheel(root, -0.9, 0.6, 1.4, 0.6), wheel(root, 0.9, 0.6, 1.4, 0.6),
        wheel(root, -1.0, 0.9, -1.1, 0.9), wheel(root, 1.0, 0.9, -1.1, 0.9)}}}
local internal = S.getFindingOffset(tractor, "ptoDriveShaft")
local rear = S.getPointInfo(tractor, "hitchLubrication").marker
assert(math.abs(internal[3] - rear[3]) < 0.001, "a shaft without an external PTO retains its rear finding")
local placed = {}
for component, anchor in pairs(config.FINDING_ANCHORS) do
    if component ~= "DEFAULT" then
        local offset = assert(S.getFindingOffset(tractor, component), component .. " placed")
        assert(S.getFindingOffset(tractor, component) == offset, component .. " cached")
        placed[#placed + 1] = {component, {S.getOffsetPosition(tractor, offset)}, anchor}
    end
end
local others = {}
for _, key in ipairs(S.DRAIN_KEYS) do
    local m = S.getInspectionFluidOffset(tractor, key)
    if m then others[#others + 1] = {key, {S.getOffsetPosition(tractor, m)}} end
end
for _, key in ipairs(S.INSPECTION_POINT_KEYS) do
    local m = S.getInspectionPointOffset(tractor, key)
    if m then others[#others + 1] = {key, {S.getOffsetPosition(tractor, m)}} end
end
local function distance(a, b) return math.sqrt((a[1]-b[1])^2 + (a[2]-b[2])^2 + (a[3]-b[3])^2) end
local crowded = 0
for i, entry in ipairs(placed) do
    local p = entry[2]
    assert(p[2] <= config.POINT_MAX_HEIGHT_ABOVE_GROUND + config.FINDING_SEPARATION_STEP * 4 + 1e-6, entry[1] .. " in reach")
    for _, other in ipairs(others) do
        if distance(p, other[2]) < config.POINT_MIN_SEPARATION - 1e-6 then crowded = crowded + 1 end
    end
    for j = 1, i - 1 do
        if distance(p, placed[j][2]) < config.POINT_MIN_SEPARATION - 1e-6 then crowded = crowded + 1 end
    end
end
-- Even all known findings at once stay apart on a small tractor.
assert(crowded == 0, "findings stay apart from points and each other (crowded pairs: " .. crowded .. ")")
-- Rough regions follow the vehicle: hitch findings at the rear, front-axle findings at the front.
local function z(component) for _, e in ipairs(placed) do if e[1] == component then return e[2][3] end end end
assert(z("threePointHitch") < -1.1 and z("hitchLiftCylinders") < -1.1, "hitch findings behind the rear axle")
assert(z("frontDriveAxle") > 1.0 and z("steeringMechanism") > 1.0, "front axle findings at the front axle")
assert(z("radiator") > z("engineWiringHarness") - 0.6, "cooling findings at the front of the engine")
-- Few active faults: all apart.
S.resetGeometryCache(tractor)
local few = {}
for _, component in ipairs({"turbocharger", "hydraulicHoses", "threePointHitch"}) do
    few[#few + 1] = {S.getOffsetPosition(tractor, S.getFindingOffset(tractor, component))}
end
for _, p in ipairs(few) do
    for _, other in ipairs(others) do
        assert(distance(p, other[2]) >= config.POINT_MIN_SEPARATION - 1e-6, "a single finding clears " .. other[1])
    end
end
assert(distance(few[1], few[2]) >= config.POINT_MIN_SEPARATION - 1e-6, "findings clear each other")
print("ADS finding points: selection, condition, family anchors, separation and cache passed")
