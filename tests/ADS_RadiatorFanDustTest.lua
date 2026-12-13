-- Independent puffs, automatic placement, shared flow and motion-aware drift.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message .. ": " .. tostring(actual))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
g_currentModDirectory = ""
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value)
        if value == nil or value ~= value or math.abs(value) == math.huge then value = fallback end
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end,
    getIsElectricVehicle = function() return false end,
    getVehicleCapabilities = function(v) return v.spec_AdvancedDamageSystem.adsVehicleCapabilities end,
    hasStoreCategory = function(c, ...)
        for _, actual in ipairs(c ~= nil and c.storeCategories or {}) do
            for i = 1, select("#", ...) do if actual == select(i, ...) then return true end end
        end
        return false
    end,
    getVehicleCapability = function(_, key) return key == "requiresBlowOut" end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
ADS_VehiclePerformance = {EffectRegistry = {EXHAUST_SMOKE_EFFECT = {}}}
ADS_Thermal = {getCoolingFanDriveLimit = function(v) return v.fanLimit or 1 end}
dofile("scripts/core/ADS_ExhaustPuffs.lua")
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables
local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
g_time = 0
ClassIds = {SHAPE = 1}
local nodes = {[0] = false, [10] = true, [20] = true, [30] = false}
nodes[1] = false
local data = {
    [0] = {name = "world", position = {0, 0, 0}, children = {}},
    [1] = {name = "vehicleRoot", position = {0, 0, 0}, parent = 0, children = {}, velocity = {0, 0, 0}},
    [10] = {name = "grille", position = {0, 1.5, 2}, parent = 1, children = {}},
    [20] = {name = "grille", position = {1, 2.5, -2}, parent = 1, children = {}},
    [30] = {name = "coolingReference", position = {0, 1.5, 2}, parent = 1, children = {}}
}
local nextNode, nextRequest, nameCalls = 1000, 0, 0
local prepared, outstanding = {}, {}
function getRootNode() return 0 end
function getGeometry(node) return node end
function setParticleSystemDamping(node, value) data[node].damping = value end
function setShaderParameter(node, key, r, g, b, a, shared)
    equal(key, "colorAlpha", "particle shader uses the tint parameter")
    equal(shared, false, "dust tint never alters shared materials")
    data[node].color = {r, g, b, a}
end
function entityExists(node) return nodes[node] ~= nil end
function getHasClassId(node) return nodes[node] == true end
function getShapeBoundingSphere(node) return unpack(data[node].bounds or {0, 0, 0, 0}) end
function getVisibility(node) return data[node].visible ~= false end
function getName(node) nameCalls = nameCalls + 1; return data[node].name end
function getParent(node) return data[node].parent or 0 end
function getNumOfChildren(node) return #data[node].children end
function getChildAt(node, index) return assert(data[node].children[index + 1]) end
function createTransformGroup(name)
    nextNode = nextNode + 1
    nodes[nextNode] = false
    data[nextNode] = {name = name, position = {0, 0, 0}, children = {}}
    return nextNode
end
function link(parent, child)
    local previous = data[child].parent
    if previous ~= nil then
        for index, node in ipairs(data[previous].children) do
            if node == child then table.remove(data[previous].children, index); break end
        end
    end
    data[child].parent = parent
    data[parent].children[#data[parent].children + 1] = child
end
function setTranslation(node, x, y, z) data[node].position = {x, y, z} end
function setRotation(node, x, y, z) data[node].rotation = {x, y, z} end
function setScale(node, x, y, z) data[node].scale = {x, y, z} end
function setDirection(node, x, y, z) data[node].direction = {x, y, z} end
function localToLocal(from, target, x, y, z)
    local function position(node)
        local result = {0, 0, 0}
        while node ~= nil do
            for index = 1, 3 do result[index] = result[index] + data[node].position[index] end
            node = data[node].parent
        end
        return result
    end
    local a, b = position(from), position(target)
    return a[1] - b[1] + x, a[2] - b[2] + y, a[3] - b[3] + z
end
function localToWorld(node, x, y, z) return localToLocal(node, 0, x, y, z) end
function getWorldTranslation(node) return localToWorld(node, 0, 0, 0) end
function setWorldTranslation(node, x, y, z)
    local parent = data[node].parent or 0
    local px, py, pz = getWorldTranslation(parent)
    data[node].position = {x - px, y - py, z - pz}
end
function localDirectionToWorld(_, x, y, z) return x, y, z end
function getLinearVelocity(node) return unpack(data[node].velocity or {0, 0, 0}) end
function setVisibility(node, value) data[node].visible = value end
Logging = {warning = function() end}
function delete(node)
    assert(node > 1000, "vehicle geometry must never be deleted")
    while #data[node].children > 0 do delete(data[node].children[1]) end
    local parent = data[node].parent
    if parent ~= nil then
        for index, child in ipairs(data[parent].children) do
            if child == node then table.remove(data[parent].children, index); break end
        end
    end
    nodes[node], data[node] = nil, nil
end
local lookupCount, copies, deleted = 0, {}, 0
I3DUtil = {indexToObject = function(components, path)
    lookupCount = lookupCount + 1
    return components[path]
end}
local unavailable, failCopy, failLoad = false, false, false
g_i3DManager = {
    loadSharedI3DFile = function(_, filename)
        equal(filename, config.FILENAME, "dedicated fan dust asset")
        nextRequest = nextRequest + 1
        outstanding[nextRequest] = true
        if failLoad then return 0, nextRequest end
        local root = createTransformGroup("loadedEmitterScene")
        if unavailable then return root, nextRequest end
        local particle = createTransformGroup("ADS_radiatorDust")
        local emitter = createTransformGroup("nativeEmitter")
        nodes[emitter], prepared[emitter] = true, true
        link(root, particle)
        link(particle, emitter)
        return root, nextRequest
    end,
    releaseSharedI3DFile = function(_, request)
        assert(outstanding[request], "shared load request released once")
        outstanding[request] = nil
    end
}
ParticleUtil = {
    loadParticleSystemFromNode = function(node, system, emitting, worldSpace, fullLife)
        equal(emitting, false, "loaded particles start stopped")
        equal(worldSpace, false, "one stationary local sprite follows its independent world transform")
        equal(fullLife, true, "renderer is seeded for a complete native lifespan")
        if failCopy then return end
        system.shape = node
        data[node].ps = system
        copies[#copies + 1] = system
    end,
    setEmitterShape = function(system, emitter)
        assert(prepared[emitter], "GPU-only vehicle grille is not a valid particle emitter")
        system.emitter = emitter
    end,
    deleteParticleSystem = function(system)
        assert(not system.deleted, "particle copy must not be released twice")
        system.deleted = true
        delete(system.shape)
        deleted = deleted + 1
    end
}
ParticleUtil.resetNumOfEmittedParticles = function(system) system.count = 0 end
function addParticleSystemSimulationTime(node, dt)
    local system = data[node].ps
    if system.setEmittingState then
        equal(dt, 1, "a puff seeds one native sprite")
        equal(system.count, 0, "a recycled sprite starts empty")
        system.count = 1
    elseif dt > system.setParticleLifespan then system.count = 0 end
end
for _, method in ipairs({"setEmittingState", "setParticleLifespan", "setParticleSystemSpeed",
    "setParticleSystemSpeedRandom", "setParticleSystemNormalSpeed", "setParticleSystemTangentSpeed",
    "setParticleSystemVelocityScale", "setParticleSystemSpriteScaleX", "setParticleSystemSpriteScaleY",
    "setParticleSystemSpriteScaleXGain", "setParticleSystemSpriteScaleYGain", "setEmitCountScale"}) do
    ParticleUtil[method] = function(system, value)
        assert(not system.deleted, "released copy cannot be updated")
        system[method] = value
    end
end
local function vehicle(identity)
    local v = {isClient = true, isServer = false, running = true, activeCalls = 0,
        configFileName = identity or "$data/vehicles/fendt/vario700/vario700.xml",
        spec_AdvancedDamageSystem = {radiatorClogging = 0.65}, components = {[1] = {node = 1}}}
    for _, paths in pairs(config.EMITTERS) do
        for _, path in ipairs(paths) do v.components[path] = 10 end
    end
    function v:getIsADSExcluded() return self.excluded == true end
    function v:getIsMotorStarted() return self.running end
    function v:isUnderService() return false end
    function v:raiseActive() self.activeCalls = self.activeCalls + 1 end
    return v
end

-- Exact identity, correct mesh type, per-vehicle caching and mod isolation.
-- These were the console test vehicles that previously had no dust mapping.
for _, filename in ipairs({"$data/vehicles/johnDeere/series6R/series6RLarge.xml",
    "$data/vehicles/johnDeere/series6R/series6RExtraLarge.xml",
    "$data/vehicles/caseIH/vestrum130/vestrum130.xml"}) do
    local target = vehicle(filename)
    M.receiveRadiatorFanDust(target, "ACTIVE", 8000, 1)
    assert(target.spec_AdvancedDamageSystem.radiatorFanDust ~= nil,
        "reported tractor must be able to create dust: " .. filename)
    M.releaseRadiatorFanDust(target)
end

for identity, paths in pairs(config.EMITTERS) do
    local v = vehicle(identity:sub(#"basegame:" + 1))
    local emitters, origin = ADS_VehicleProfile.getRadiatorFanDustEmitters(v)
    equal(#emitters, 1, "bundled grille mapping resolves")
    equal(origin, identity:lower(), "source preserves exact normalized identity")
    local count = lookupCount
    ADS_VehicleProfile.getRadiatorFanDustEmitters(v)
    equal(lookupCount, count, "mapping is not rescanned during effects")
end
local unknown = vehicle("$data/vehicles/unknown/combine/combine.xml")
unknown.spec_combine = {}
M.receiveRadiatorFanDust(unknown, "ACTIVE", 8000, 1)
assert(unknown.spec_AdvancedDamageSystem.radiatorFanDust ~= nil, "unknown combine gets a default outlet")
local _, fallbackSource, fallbackPlacements = ADS_VehicleProfile.getRadiatorFanDustEmitters(unknown)
equal(fallbackSource, "automatic layout: side", "unknown combine uses side layout")
assert(fallbackPlacements[1].offset[1] < 0, "combine fallback is at the side")
M.releaseRadiatorFanDust(unknown)
local modded = vehicle("C:/mods/FS25_Test/vario700.xml")
modded.customEnvironment = "FS25_Test"
modded.baseDirectory = "C:/mods/FS25_Test/"
M.receiveRadiatorFanDust(modded, "ACTIVE", 8000, 1)
assert(modded.spec_AdvancedDamageSystem.radiatorFanDust ~= nil, "unknown mod receives an automatic outlet")
local _, modSource = ADS_VehicleProfile.getRadiatorFanDustEmitters(modded)
equal(modSource, "automatic layout: front", "similar mod name does not borrow base-game geometry")
M.releaseRadiatorFanDust(modded)
local malformed = vehicle()
malformed.components[config.EMITTERS["basegame:data/vehicles/fendt/vario700/vario700.xml"][1]] = 30
M.receiveRadiatorFanDust(malformed, "ACTIVE", 8000, 1)
assert(malformed.spec_AdvancedDamageSystem.radiatorFanDust ~= nil, "transform group is a valid location reference")
M.releaseRadiatorFanDust(malformed)

-- Automatic search prefers engine cooling and excludes cabin/process fans.
local function attach(name, position, parent)
    local node = createTransformGroup(name)
    data[node].position = position
    link(parent or 1, node)
    return node
end
local cabin = attach("cabin", {0, 0, 0})
attach("radiator", {0, 2, 2}, cabin)
local processing = attach("cleaning", {0, 0, 0})
attach("engineFan", {0, 2, 1}, processing)
local cooling = attach("engineFan", {0, 1.7, 2})
local automatic = vehicle("$data/vehicles/unknown/tractor.xml")
local automaticNodes, automaticSource, automaticPlacements = ADS_VehicleProfile.getRadiatorFanDustEmitters(automatic)
equal(automaticNodes[1], cooling, "automatic scan rejects cabin and grain-process matches")
equal(automaticSource, "automatic cooling node: engineFan", "automatic source is reported")
assert(automaticPlacements[1].offset[3] > 2, "internal fan is projected to exterior outlet")
local scanCalls = nameCalls
ADS_VehicleProfile.getRadiatorFanDustEmitters(automatic)
equal(nameCalls, scanCalls, "automatic scan is cached rather than repeated per packet")
delete(cabin)
delete(processing)
delete(cooling)

-- SAME Virtus 115/125/135 inherits the Deutz 6C scene. Prefer its active,
-- stationary grille over fanEngine and the other brand's hidden design.
local shared = attach("series6C_vis", {0, 0.993384, -1.139054})
local moving = attach("movingParts", {0, -0.993384, 1.139054}, shared)
attach("fanEngine", {0, 1.301495, 1.148783}, moving)
local designs = attach("configurations", {0, -0.993384, 1.139054}, shared)
local hidden = attach("deutz", {0, 0, 0}, designs)
data[hidden].visible = false
attach("grille", {0, 1.55, 2.2}, hidden)
local same = attach("same", {0, 0, 0}, designs)
attach("grid1", {0, 1.55432, 1.175063}, same)
attach("grid2", {0, 1.43786, 1.369804}, same)
local frontGrid = attach("grid4", {0.002751, 1.31182, 1.534776}, same)
nodes[frontGrid] = true
data[frontGrid].bounds = {0, 0.12, 0.08, 0.3}
local hitch = attach("attacherJoints", {0, 0, 0}, shared)
attach("radiatorGrille", {0, 2, 3}, hitch)
local rearGrid = attach("engineGrille", {0, 1.4, -1.5})
local virtus = vehicle("$data/vehicles/same/virtus135RVShift/virtus135RVShift.xml")
virtus.size = {width = 2.45, height = 2.95, length = 4.2}
local refs, _, outlets = ADS_VehicleProfile.getRadiatorFanDustEmitters(virtus)
equal(#outlets, 1, "shared tractor scene resolves one radiator outlet")
equal(refs[1], frontGrid, "active front grille wins over fan pivot, hidden designs and hitch branches")
near(outlets[1].offset[2], 1.43182, "outlet uses grille geometry height")
near(outlets[1].offset[3], 1.764776, "outlet sits just outside the front grille")
assert(outlets[1].direction[3] > 0, "front-engine tractor never blows out through the rear hitch")
delete(shared)
delete(rearGrid)

-- Modded meshes can have their pivot at the hitch while the grille geometry
-- is at the hood. Rotation of unrelated internal fans must not matter.
local displaced = attach("engineGrille", {0, 0, -2})
nodes[displaced] = true
data[displaced].bounds = {0, 1.6, 4, 0.4}
local shifted = vehicle("C:/mods/FS25_Shifted/tractor.xml")
refs, _, outlets = ADS_VehicleProfile.getRadiatorFanDustEmitters(shifted)
equal(refs[1], displaced, "valid grille geometry survives a misplaced mesh pivot")
near(outlets[1].offset[2], 1.6, "mesh pivot cannot pull dust down to the hitch")
near(outlets[1].offset[3], 2.15, "mesh pivot cannot pull dust behind the tractor")
delete(displaced)

-- Coolant uses the same model search but sits inside the grille, not at the
-- exterior dust outlet. Axle-identical short/long bonnets need different points.
do
    local consumables = ADS_Consumables
    local getFamily = ADS_VehicleProfile.getFluidCapacityFamily
    ADS_Consumables = {isConsumableApplicable = function() return true end}
    ADS_VehicleProfile.getFluidCapacityFamily = function() return "tractor" end
    dofile("scripts/core/ADS_ServicePoints.lua")
    local function serviceVehicle()
        local v = vehicle("unknown.xml")
        v.rootNode, v.size = 1, {width = 2.5, height = 3, length = 8}
        local function wheel(x, z)
            return {node = 1, physics = {positionX = x, positionY = 0.9, positionZ = z, radius = 0.7}}
        end
        v.spec_wheels = {wheels = {wheel(-1, 1.4), wheel(1, 1.4), wheel(-1, -1.4), wheel(1, -1.4)}}
        return v
    end
    local grille = attach("gridB1", {0, 1.4, 2})
    local hidden = attach("hiddenDesign", {0, 0, 0})
    data[hidden].visible = false
    attach("frontGrille", {0, 1.5, 3.5}, hidden)
    local hitch = attach("attacherJoints", {0, 0, 0})
    attach("radiatorGrille", {0, 1.4, 3.4}, hitch)
    local short = serviceVehicle()
    local point = ADS_ServicePoints.getDrainOutletOffset(short, "coolant")
    assert(point[3] > 1.4 and point[3] < 1.85,
        "short bonnet drains behind the visible grille, ignoring hidden and hitch geometry")
    local calls = nameCalls
    ADS_ServicePoints.getDrainOutletOffset(short, "coolant")
    equal(nameCalls, calls, "coolant geometry scan is cached")
    -- A displaced mesh pivot must not drag the long tractor's point back to its axle.
    data[grille].position = {0, 0, -2}
    nodes[grille], data[grille].bounds = true, {0, 1.4, 5.2, 0.2}
    local long = serviceVehicle()
    local longPoint = ADS_ServicePoints.getDrainOutletOffset(long, "coolant")
    assert(longPoint[3] > 2.8 and longPoint[3] < 3.1,
        "long bonnet coolant follows grille geometry rather than the identical front axle")
    near(longPoint[2], point[2], "coolant keeps the lower housing height rather than grille centre height")
    local motor = ADS_ServicePoints.getDrainOffset(short, "motorOil")
    local longMotor = ADS_ServicePoints.getDrainOffset(long, "motorOil")
    for index = 1, 3 do near(motor[index], longMotor[index], "cooling refinement cannot move engine oil") end
    -- A combined grille mesh can cover the whole hood; its centre is not the
    -- front radiator face. A parent grid transform at the origin is not a face either.
    local gridGroup = attach("grid", {0, 0, 0})
    local broad = attach("gridA", {0, 1.7, 1.2}, gridGroup)
    nodes[broad], data[broad].bounds = true, {0, 0, 0, 1.4}
    delete(grille)
    local broadPoint = ADS_ServicePoints.getDrainOutletOffset(serviceVehicle(), "coolant")
    assert(broadPoint[3] > 1.7 and broadPoint[3] < 2.7,
        "combined hood grille uses a bounded front extent instead of sinking coolant to its centre")
    delete(gridGroup)
    delete(hidden)
    delete(hitch)
    local fallback = ADS_ServicePoints.getDrainOutletOffset(serviceVehicle(), "coolant")
    assert(fallback[3] > 1 and fallback[3] < 1.6, "missing cooling geometry retains axle-based fallback")
    ADS_Consumables = consumables
    ADS_VehicleProfile.getFluidCapacityFamily = getFamily
end

do
    local consumables, getFamily = ADS_Consumables, ADS_VehicleProfile.getFluidCapacityFamily
    ADS_Consumables = {isConsumableApplicable = function(v, key)
        if key == "hydraulicOil" or key == "hydraulicOilFilter" then return v.shared ~= true end
        return not (v.electric and key == "motorOil")
    end}
    ADS_VehicleProfile.getFluidCapacityFamily = function() return "harvester" end
    local function harvester()
        local v = vehicle("unknownHarvester.xml")
        v.rootNode, v.size = 1, {width = 4, height = 4, length = 8}
        return v
    end
    local engine = attach("engineBlock", {0, 2.8, -2.3})
    local radiator = attach("radiator", {1.8, 2.5, -2.8})
    local cab = attach("cabin", {0, 0, 0})
    attach("engine", {-1.8, 2, 0}, cab)
    local hidden = attach("hiddenDesign", {0, 0, 0})
    data[hidden].visible = false
    attach("engineBlock", {-1.8, 2.5, -3}, hidden)
    local v = harvester()
    local oil = ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")
    local coolant = ADS_ServicePoints.getDrainOutletOffset(v, "coolant")
    assert(oil[1] > 0 and oil[1] < 2 and oil[2] < 1.7 and oil[3] < -2,
        "high centred engine gives an accessible lower side outlet on the cooling side")
    assert(coolant[1] > 0 and coolant[1] < 1.8 and coolant[3] < oil[3],
        "coolant outlet sits inside the rear side radiator")
    local oilFilter = ADS_ServicePoints.getFilterOffset(v, "oilFilter")
    local fuelFilter = ADS_ServicePoints.getFilterOffset(v, "fuelFilter")
    assert(oilFilter[2] > oil[2] and oilFilter[1] > 0 and fuelFilter[1] > 0,
        "engine filters share the accessible engine bay side")
    assert(math.abs(oilFilter[3] - fuelFilter[3]) > 0.3, "filters remain independently targetable")
    local transmission = ADS_ServicePoints.getDrainOutletOffset(v, "transmissionHydraulicOil")
    local hydraulic = ADS_ServicePoints.getDrainOutletOffset(v, "hydraulicOil")
    assert(transmission ~= nil and hydraulic ~= nil and transmission[1] * oil[1] < 0,
        "transmission and separate hydraulics gain their own lower service bank")
    assert(math.abs(transmission[3] - hydraulic[3]) >= 0.6,
        "transmission and hydraulic drain markers remain independently targetable")
    for _, key in ipairs({"transmissionHydraulicOilFilter", "hydraulicOilFilter"}) do
        local filter = ADS_ServicePoints.getFilterOffset(v, key)
        assert(filter[1] * oilFilter[1] < 0 and math.abs(filter[1]) <= 1 and filter[2] < 1.7,
            "drive filters use the narrow lower service bank, not generic upper-width placement")
    end
    v.shared = true
    equal(ADS_ServicePoints.getDrainOffset(v, "hydraulicOil"), nil, "shared circuit has no separate hydraulic drain")
    equal(ADS_ServicePoints.getFilterOffset(v, "hydraulicOilFilter"), nil, "shared circuit has no separate hydraulic filter")
    assert(ADS_ServicePoints.getDrainOffset(v, "transmissionHydraulicOil") ~= nil,
        "shared circuit retains its combined oil drain")
    v.shared = false
    local calls = nameCalls
    ADS_ServicePoints.getFilterOffset(v, "fuelFilter")
    equal(calls, nameCalls, "harvester aggregate search is cached")
    -- Upper radiator/engine panels may overhang the much narrower lower chassis.
    -- Coincident hints near the rear boundary must not collapse either point pair.
    data[engine].position = {2.8, 3.4, -3.9}
    data[radiator].position = {2.9, 3.2, -3.9}
    local overhang = harvester()
    overhang.size.width = 6
    local lowerOil = ADS_ServicePoints.getDrainOutletOffset(overhang, "motorOil")
    local lowerCoolant = ADS_ServicePoints.getDrainOutletOffset(overhang, "coolant")
    local lowerOilFilter = ADS_ServicePoints.getFilterOffset(overhang, "oilFilter")
    local lowerFuelFilter = ADS_ServicePoints.getFilterOffset(overhang, "fuelFilter")
    for _, point in ipairs({lowerOil, lowerCoolant, lowerOilFilter, lowerFuelFilter}) do
        assert(math.abs(point[1]) <= 1 and point[3] > -4,
            "lower service points cannot inherit the wide upper panel position")
    end
    assert(math.abs(lowerOil[3] - lowerCoolant[3]) >= 0.6,
        "coincident rear engine/cooling hints still produce distinguishable drain markers")
    assert(math.abs(lowerOilFilter[3] - lowerFuelFilter[3]) >= 0.6,
        "rear body clamping must not collapse the two filter positions")
    local axleBound = harvester()
    local rearFrame = attach("rearFrame", {0, 0, -0.6})
    local function wheel(node, z)
        return {node = node, physics = {positionX = 1, positionY = 0.7, positionZ = z, radius = 0.7}}
    end
    axleBound.spec_wheels = {wheels = {wheel(1, 1.5), wheel(1, 1.5),
        wheel(rearFrame, -1), wheel(rearFrame, -1)}}
    local boundedOil = ADS_ServicePoints.getDrainOutletOffset(axleBound, "motorOil")
    local boundedCoolant = ADS_ServicePoints.getDrainOutletOffset(axleBound, "coolant")
    local boundedOilFilter = ADS_ServicePoints.getFilterOffset(axleBound, "oilFilter")
    local boundedFuelFilter = ADS_ServicePoints.getFilterOffset(axleBound, "fuelFilter")
    for _, point in ipairs({boundedOil, boundedCoolant, boundedOilFilter, boundedFuelFilter}) do
        assert(point[3] >= -2 and point[3] < 0,
            "lower service points stay near the rear axle instead of under the long rear overhang")
    end
    assert(boundedOil[3] - boundedCoolant[3] >= 0.6,
        "coincident rear references separate forwards within the axle-bounded service area")
    -- An already suitable bay should not be dragged towards the axle.
    data[engine].position = {0, 2.8, -2.3}
    data[radiator].position = {1.8, 2.5, -2.8}
    local suitable = harvester()
    suitable.spec_wheels = {wheels = {wheel(1, 1.5), wheel(1, 1.5), wheel(1, -3), wheel(1, -3)}}
    local suitableOil = ADS_ServicePoints.getDrainOutletOffset(suitable, "motorOil")
    near(suitableOil[3], oil[3], "axle boundary preserves an already suitable engine service position")
    local suitableCoolant = ADS_ServicePoints.getDrainOutletOffset(suitable, "coolant")
    near(suitableCoolant[3], coolant[3], "axle boundary preserves an already suitable cooling position")
    local gearbox = attach("transmissionHousing", {-1.5, 0.6, 1.1})
    local tank = attach("hydraulicOilTank", {-1.6, 1.0, -0.7})
    local distractor = attach("attacherJoints", {0, 0, 0})
    attach("hydraulicTank", {-1.9, 1.1, 2}, distractor)
    attach("gearbox", {-1.9, 1, 2}, distractor)
    local referenced = harvester()
    referenced.spec_wheels = suitable.spec_wheels
    local referencedTrans = ADS_ServicePoints.getDrainOutletOffset(referenced, "transmissionHydraulicOil")
    local referencedHydraulic = ADS_ServicePoints.getDrainOutletOffset(referenced, "hydraulicOil")
    assert(referencedTrans[3] > 1 and referencedTrans[3] < 1.5,
        "low traction gearbox geometry refines the axle fallback outside the rear engine search band")
    assert(referencedHydraulic[3] > -1 and referencedHydraulic[3] < 0,
        "hydraulic tank geometry locates its own service point without borrowing attached equipment")
    near(ADS_ServicePoints.getDrainOutletOffset(referenced, "motorOil")[3], suitableOil[3],
        "new aggregate hints cannot move accepted engine oil placement")
    delete(gearbox); delete(tank); delete(distractor)
    delete(rearFrame)
    v.electric = true
    equal(ADS_ServicePoints.getDrainOffset(v, "motorOil"), nil, "applicability still overrides cached engine placement")
    delete(engine); delete(radiator); delete(cab); delete(hidden)
    local fallback = ADS_ServicePoints.getDrainOutletOffset(harvester(), "motorOil")
    assert(fallback[1] < 0 and fallback[3] < 0 and fallback[2] < 1.7,
        "unknown harvester retains an accessible rear-side layout without node hints")
    ADS_Consumables, ADS_VehicleProfile.getFluidCapacityFamily = consumables, getFamily
end

do
    local consumables, getFamily = ADS_Consumables, ADS_VehicleProfile.getFluidCapacityFamily
    ADS_Consumables = {isConsumableApplicable = function(v, key)
        if v.noTransmission and (key == "transmissionHydraulicOil" or key == "transmissionHydraulicOilFilter") then return false end
        return not (v.electric and (key == "motorOil" or key == "coolant"))
    end}
    ADS_VehicleProfile.getFluidCapacityFamily = function() return "light" end
    local function car()
        local v = vehicle("modCar.xml")
        v.rootNode, v.size = 1, {width = 1.8, height = 1.5, length = 4.5}
        local function wheel(x, z)
            return {node = 1, physics = {positionX = x, positionY = 0.35, positionZ = z, radius = 0.3}}
        end
        v.spec_wheels = {wheels = {wheel(-0.7, 1.3), wheel(0.7, 1.3), wheel(-0.7, -1.3), wheel(0.7, -1.3)}}
        return v
    end
    local engine = attach("engineBlock", {0, 0.65, 0.9})
    local grille = attach("frontGrille", {0, 0.7, 1.8})
    local rear = attach("radiatorGrille", {0, 0.8, -1.8})
    local hidden = attach("hiddenDesign", {0, 0, 0})
    data[hidden].visible = false
    attach("grille", {0, 0.8, 2.1}, hidden)
    local v = car()
    local oil = ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")
    local coolant = ADS_ServicePoints.getDrainOutletOffset(v, "coolant")
    assert(oil ~= nil and oil[3] > 0.4 and oil[3] < 1.3 and oil[2] > 0.35 and oil[2] < 0.7,
        "car oil drains from the lower front engine bay")
    assert(coolant[3] > oil[3] + 0.3 and coolant[3] < 1.8,
        "car coolant stays inside the front grille and separate from engine oil")
    local oilFilter = ADS_ServicePoints.getFilterOffset(v, "oilFilter")
    local fuelFilter = ADS_ServicePoints.getFilterOffset(v, "fuelFilter")
    assert(oilFilter[1] * fuelFilter[1] < 0 and math.abs(oilFilter[1]) < 0.7
        and oilFilter[2] > oil[2] and fuelFilter[3] > 0,
        "car engine filters are distinct and inside the track, not at generic body positions")
    local calls = nameCalls
    ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")
    equal(calls, nameCalls, "light vehicle model searches are cached")
    local transmission = ADS_ServicePoints.getDrainOutletOffset(v, "transmissionHydraulicOil")
    local transmissionFilter = ADS_ServicePoints.getFilterOffset(v, "transmissionHydraulicOilFilter")
    assert(transmission ~= nil and transmission[3] < oil[3] - 0.3 and transmission[3] > -1.3,
        "light transmission drain sits behind the engine, inside the wheelbase")
    assert(transmissionFilter[3] < oilFilter[3] - 0.3 and math.abs(transmissionFilter[1]) < 0.7,
        "transmission filter is distinct from the engine filter and remains inside the track")
    v.noTransmission = true
    equal(ADS_ServicePoints.getDrainOffset(v, "transmissionHydraulicOil"), nil,
        "inapplicable transmission cannot expose a cached drain")
    equal(ADS_ServicePoints.getFilterOffset(v, "transmissionHydraulicOilFilter"), nil,
        "inapplicable transmission cannot expose a cached filter")
    v.noTransmission = false
    local gearbox = attach("transmissionHousing", {0, 0.25, -0.2})
    local referenced = car()
    local referencedTransmission = ADS_ServicePoints.getDrainOutletOffset(referenced, "transmissionHydraulicOil")
    assert(referencedTransmission[3] < 0 and referencedTransmission[3] > -0.4,
        "low gearbox behind the root refines placement instead of being rejected as front-engine geometry")
    near(ADS_ServicePoints.getDrainOutletOffset(referenced, "motorOil")[3], oil[3],
        "transmission reference cannot shift accepted engine placement")
    delete(gearbox)
    v.electric = true
    equal(ADS_ServicePoints.getDrainOffset(v, "motorOil"), nil, "electric applicability suppresses oil drain")
    delete(engine); delete(grille); delete(rear); delete(hidden)
    local pickup = car()
    pickup.size = {width = 2.2, height = 2, length = 6}
    for i, wheel in ipairs(pickup.spec_wheels.wheels) do
        wheel.physics.positionZ = i <= 2 and 1.8 or -1.8
        wheel.physics.positionY, wheel.physics.radius = 0.55, 0.45
    end
    local fallback = ADS_ServicePoints.getDrainOutletOffset(pickup, "motorOil")
    assert(fallback[3] > 0 and fallback[3] < 1.8 and fallback[2] > 0.55,
        "unknown pickup uses front axle geometry instead of the bed or rear body")
    local tricycle = car()
    tricycle.size = {width = 1.27, height = 1.55, length = 2.65, lengthOffset = -0.1}
    tricycle.spec_wheels.wheels = {
        {node = 1, physics = {positionX = 0.003, positionY = 0.21, positionZ = 0.85, radius = 0.21}},
        {node = 1, physics = {positionX = 0.55, positionY = 0.21, positionZ = -0.63, radius = 0.21}},
        {node = 1, physics = {positionX = -0.55, positionY = 0.21, positionZ = -0.63, radius = 0.21}}
    }
    local tricycleOil = ADS_ServicePoints.getDrainOutletOffset(tricycle, "motorOil")
    local tricycleTransmission = ADS_ServicePoints.getDrainOutletOffset(tricycle, "transmissionHydraulicOil")
    assert(tricycleOil ~= nil and tricycleOil[3] < 0 and math.abs(tricycleOil[1]) < 0.55,
        "single-front-wheel road machine services its rear bay, not its front fork")
    assert(tricycleTransmission[3] < tricycleOil[3] and tricycleTransmission[3] > -1.325,
        "three-wheel gearbox point remains separated within the rear body")
    local tricycleFilter = ADS_ServicePoints.getFilterOffset(tricycle, "oilFilter")
    assert(tricycleFilter[3] < 0 and tricycleFilter[2] > tricycleOil[2], "three-wheel filters follow the rear bay")
    local bike = car()
    bike.spec_wheels.wheels = {bike.spec_wheels.wheels[1], bike.spec_wheels.wheels[3]}
    equal(ADS_ServicePoints.getDrainOffset(bike, "motorOil"), nil, "two-wheel light machines do not inherit car drains")
    ADS_Consumables, ADS_VehicleProfile.getFluidCapacityFamily = consumables, getFamily
end

do
    local consumables, getFamily = ADS_Consumables, ADS_VehicleProfile.getFluidCapacityFamily
    ADS_VehicleProfile.getFluidCapacityFamily = function() return "truck" end
    ADS_Consumables = {isConsumableApplicable = function(v, key)
        return not ((key == "hydraulicOil" or key == "hydraulicOilFilter") and not v.hydraulics)
    end}
    local function truck()
        local v = vehicle("unknownTruck.xml")
        v.rootNode, v.size = 1, {width = 2.5, height = 3.5, length = 8}
        local function wheel(x, z)
            return {node = 1, physics = {positionX = x, positionY = 0.6, positionZ = z, radius = 0.5}}
        end
        v.spec_wheels = {wheels = {wheel(-1, 2.5), wheel(1, 2.5), wheel(-1, -1.5), wheel(1, -1.5), wheel(-1, -2.5), wheel(1, -2.5)}}
        return v
    end
    local engine = attach("engineBlock", {0, 1.2, 2.4})
    local grille = attach("radiatorGrille", {0, 1.5, 3.5})
    local gearbox = attach("transmissionHousing", {0, 0.7, 1.3})
    local tank = attach("hydraulicTank", {-1, 0.9, 0.7})
    local v = truck()
    local oil = ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")
    local coolant = ADS_ServicePoints.getDrainOutletOffset(v, "coolant")
    local transmission = ADS_ServicePoints.getDrainOutletOffset(v, "transmissionHydraulicOil")
    assert(coolant[3] > oil[3] and coolant[3] < 3.5 and transmission[3] < oil[3] - 0.4,
        "truck cooling, engine and gearbox stay in distinct front chassis regions")
    equal(ADS_ServicePoints.getDrainOffset(v, "hydraulicOil"), nil, "ordinary truck gains no hydraulic drain")
    equal(ADS_ServicePoints.getFilterOffset(v, "hydraulicOilFilter"), nil, "ordinary truck gains no hydraulic filter")
    v.hydraulics = true
    local hydraulic = ADS_ServicePoints.getDrainOutletOffset(v, "hydraulicOil")
    assert(hydraulic[1] < 0 and hydraulic[3] < transmission[3], "applicable tank drain follows tank side behind cab")
    for _, key in ipairs({"oilFilter", "fuelFilter", "transmissionHydraulicOilFilter", "hydraulicOilFilter"}) do
        local filter = ADS_ServicePoints.getFilterOffset(v, key)
        assert(math.abs(filter[1]) < 1 and filter[3] > 0 and filter[2] > oil[2], "truck filter remains inside front chassis track")
    end
    data[engine].position = {0, 1.2, 3}
    local bonnet = truck()
    local bonnetOil = ADS_ServicePoints.getDrainOutletOffset(bonnet, "motorOil")
    assert(bonnetOil[3] > oil[3], "forward engine geometry distinguishes bonneted truck from cab-over fallback")
    local before = oil[3]
    data[engine].position = {0, 3.5, 1}
    near(ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")[3], before, "cached truck point does not move with lifted cab")
    delete(engine); delete(grille); delete(gearbox); delete(tank)
    local fallback = ADS_ServicePoints.getDrainOutletOffset(truck(), "motorOil")
    assert(fallback[3] > 1.5 and fallback[3] < 2.5, "unknown truck uses front axle, not rear trailer chassis")
    ADS_Consumables, ADS_VehicleProfile.getFluidCapacityFamily = consumables, getFamily
end

do
    local consumables = ADS_Consumables
    ADS_Consumables = {isConsumableApplicable = function(v, key)
        return not (v.electric and (key == "motorOil" or key == "oilFilter"))
    end}
    local function loader(tracked)
        local v = vehicle("modSkidSteer.xml")
        v.rootNode, v.size = 1, {width = 1.8, height = 2.4, length = 3.5}
        v.spec_AdvancedDamageSystem.adsVehicleCapabilities = {storeCategories = {"skidSteerVehicles"}}
        if not tracked then
            local function wheel(x, z) return {node = 1, physics = {positionX = x, positionY = 0.45, positionZ = z, radius = 0.35}} end
            v.spec_wheels = {wheels = {wheel(-0.7, 0.6), wheel(0.7, 0.6), wheel(-0.7, -0.7), wheel(0.7, -0.7)}}
        end
        return v
    end
    local engine = attach("engineBlock", {0, 1.1, -0.9})
    local grille = attach("rearGrille", {0, 1.2, -1.25})
    local boom = attach("attacherJoints", {0, 0, 0})
    attach("radiatorGrille", {0, 1.3, 1}, boom)
    local v = loader()
    for _, key in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        local p = ADS_ServicePoints.getDrainOutletOffset(v, key)
        assert(p ~= nil and p[3] < 0.3 and p[3] >= -1.25 and math.abs(p[1]) < 0.7,
            "skid steer fluids stay inside the rear housing rather than the boom")
    end
    local oil = ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")
    local cooling = ADS_ServicePoints.getDrainOutletOffset(v, "coolant")
    assert(cooling[3] < oil[3] - 0.3, "rear cooling stays separate behind loader engine oil")
    v.electric = true
    equal(ADS_ServicePoints.getDrainOffset(v, "motorOil"), nil, "electric loader keeps applicability constraints")
    equal(ADS_ServicePoints.getFilterOffset(v, "oilFilter"), nil, "electric loader cannot expose engine oil filter")
    assert(ADS_ServicePoints.getDrainOffset(v, "hydraulicOil") ~= nil, "electric loader keeps work hydraulics")
    delete(engine); delete(grille); delete(boom)
    local tracked = ADS_ServicePoints.getDrainOutletOffset(loader(true), "motorOil")
    assert(tracked ~= nil and tracked[3] < 0, "tracked skid steer needs no four-wheel geometry for rear fallback")
    ADS_Consumables = consumables
end

do
    local consumables = ADS_Consumables
    ADS_Consumables = {isConsumableApplicable = function(v, key)
        return not (v.shared and (key == "hydraulicOil" or key == "hydraulicOilFilter"))
    end}
    local function telehandler()
        local v = vehicle("modTelehandler.xml")
        v.rootNode, v.size = 1, {width = 2.4, height = 2.5, length = 5}
        v.spec_AdvancedDamageSystem.adsVehicleCapabilities = {storeCategories = {"teleLoaderVehicles"}}
        local function wheel(x, z) return {node = 1, physics = {positionX = x, positionY = 0.5, positionZ = z, radius = 0.45}} end
        v.spec_wheels = {wheels = {wheel(-0.9, 1.3), wheel(0.9, 1.3), wheel(-0.9, -1.3), wheel(0.9, -1.3)}}
        return v
    end
    local engine = attach("engineBlock", {0.9, 1, -0.2})
    local grille = attach("radiatorGrille", {1, 1.1, -0.9})
    local boom = attach("telescopicArm", {0, 0, 0})
    attach("engineBlock", {-1.2, 1.2, 0.7}, boom)
    attach("radiatorGrille", {-1.2, 1.2, 0.7}, boom)
    local v = telehandler()
    local oil = ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")
    local coolant = ADS_ServicePoints.getDrainOutletOffset(v, "coolant")
    assert(oil[1] > 0 and oil[1] < 0.9 and coolant[1] > 0 and coolant[3] < oil[3] - 0.4,
        "telehandler engine and cooling use the real side bay, not the moving boom")
    for _, key in ipairs({"transmissionHydraulicOil", "hydraulicOil"}) do
        local p = ADS_ServicePoints.getDrainOutletOffset(v, key)
        assert(p[1] < 0 and p[3] > -1.3 and p[3] < 1.3,
            "telehandler drive/tank bank stays on the other side between axles")
    end
    local oilFilter = ADS_ServicePoints.getFilterOffset(v, "oilFilter")
    local fuelFilter = ADS_ServicePoints.getFilterOffset(v, "fuelFilter")
    assert(oilFilter[1] > 0 and fuelFilter[1] > 0 and math.abs(oilFilter[3] - fuelFilter[3]) > 0.4,
        "side engine filters remain independently targetable")
    data[engine].position = {-0.9, 1, -0.2}
    data[grille].position = {-1, 1.1, -0.9}
    local mirrored = ADS_ServicePoints.getDrainOutletOffset(telehandler(), "motorOil")
    assert(mirrored[1] < 0, "left engine geometry mirrors telehandler service side")
    data[boom].position = {0, 2, 2}
    near(ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")[3], oil[3], "moving boom cannot move cached service point")
    v.shared = true
    equal(ADS_ServicePoints.getDrainOffset(v, "hydraulicOil"), nil, "shared telehandler circuit has no separate drain")
    equal(ADS_ServicePoints.getFilterOffset(v, "hydraulicOilFilter"), nil, "shared telehandler circuit has no separate filter")
    delete(engine); delete(grille); delete(boom)
    local fallback = ADS_ServicePoints.getDrainOutletOffset(telehandler(), "motorOil")
    assert(fallback[1] < 0 and fallback[3] > -1.3 and fallback[3] < 1.3,
        "unknown telehandler retains a side engine bay between axles")
    ADS_Consumables = consumables
end

do
    local consumables, getFamily = ADS_Consumables, ADS_VehicleProfile.getFluidCapacityFamily
    ADS_Consumables = {isConsumableApplicable = function() return true end}
    ADS_VehicleProfile.getFluidCapacityFamily = function() return "agricultural" end
    local engine = attach("engineBlock", {0.5, 1.2, -1.6})
    local boom = attach("boom", {0, 0, 0})
    attach("engineBlock", {-1.4, 1.3, 2}, boom)
    local v = vehicle("customSelfPropelled.xml")
    v.rootNode, v.spec_motorized, v.typeName = 1, {}, "customSelfPropelled"
    v.size = {width = 3, height = 3, length = 6}
    local p = ADS_ServicePoints.getDrainOutletOffset(v, "motorOil")
    assert(p ~= nil and p[1] > 0 and p[3] < -1,
        "miscellaneous powered machine uses stationary aggregate hints, not boom geometry")
    local calls = nameCalls
    ADS_ServicePoints.getFilterOffset(v, "fuelFilter")
    equal(calls, nameCalls, "generic aggregate scans remain behind the geometry cache")
    local implement = vehicle("unpowered.xml")
    implement.rootNode = 1
    equal(ADS_ServicePoints.getDrainOffset(implement, "motorOil"), nil,
        "generic self-propelled fallback cannot invent drain geometry for an unpowered implement")
    delete(engine); delete(boom)
    ADS_Consumables, ADS_VehicleProfile.getFluidCapacityFamily = consumables, getFamily
end

for _, example in ipairs({{"wheelLoader", "rear"}, {"telehandler", "side"}, {"tractor", "front"}}) do
    local target = vehicle("$data/vehicles/unknown/" .. example[1] .. ".xml")
    target.typeName = example[1]
    target.size = {width = 4, height = 4, length = 8}
    local _, layout, placements = ADS_VehicleProfile.getRadiatorFanDustEmitters(target)
    equal(layout, "automatic layout: " .. example[2], "fallback follows vehicle construction")
    if example[2] == "rear" then assert(placements[1].offset[3] < 0, "loader emits at rear")
    elseif example[2] == "side" then assert(placements[1].offset[1] < 0, "telehandler emits at side")
    else assert(placements[1].offset[3] > 0, "tractor emits at front") end
end

local oldLimit = config.AUTO.MAX_SCAN_NODES
config.AUTO.MAX_SCAN_NODES = 2
local crowded = attach("details", {0, 0, 0})
for _ = 1, 15 do attach("decoration", {0, 0, 0}, crowded) end
local bounded = vehicle("$data/vehicles/unknown/bounded.xml")
scanCalls = nameCalls
ADS_VehicleProfile.getRadiatorFanDustEmitters(bounded)
assert(nameCalls - scanCalls <= 2, "node scan obeys its budget")
config.AUTO.MAX_SCAN_NODES = oldLimit
delete(crowded)

local function customXml(v, list)
    v.xmlFile = {
        hasProperty = function(_, key) return key == ADS_VehicleProfile.RADIATOR_FAN_DUST_XML_KEY .. "(0)" end,
        iterate = function(_, key, callback)
            for index in ipairs(list) do callback(index, key .. "(" .. (index - 1) .. ")") end
        end,
        getValue = function(_, key)
            local index = tonumber(key:match("%((%d+)%)#node$"))
            return index ~= nil and list[index + 1] or nil
        end
    }
end
local v = vehicle()
customXml(v, {10, 10, 20, 0, 99})
local emitters, origin = ADS_VehicleProfile.getRadiatorFanDustEmitters(v)
equal(#emitters, 2, "XML override deduplicates and validates meshes")
equal(origin, "vehicle XML", "explicit XML takes precedence")
local invalidOverride = vehicle()
customXml(invalidOverride, {0})
equal(#ADS_VehicleProfile.getRadiatorFanDustEmitters(invalidOverride), 1, "invalid XML falls back to automatic placement")

local exact = vehicle()
customXml(exact, {30})
local getNode = exact.xmlFile.getValue
exact.xmlFile.getValue = function(self, key)
    if key:find("#offset", 1, true) then return {0.1, 0.2, 0.3} end
    if key:find("#direction", 1, true) then return {1, 0, 0} end
    if key:find("#scale", 1, true) then return {0.2, 0.3, 0.1} end
    return getNode(self, key)
end
local _, _, precise = ADS_VehicleProfile.getRadiatorFanDustEmitters(exact)
equal(precise[1].node, 30, "exact outlet may follow an arbitrary reference transform")
near(precise[1].offset[3], 0.3, "exact position overrides type estimate")
near(precise[1].direction[1], 1, "exact direction overrides inferred flow")
near(precise[1].scale[2], 0.3, "exact emitter dimensions retained")

local function frame(v, dt)
    g_time = g_time + dt
    M.updateRadiatorFanDust(v)
    M.updateRadiatorFanDustPresentation(v, dt)
end
local function drive(v, duration, dt)
    while duration > 0 do
        local step = math.min(duration, dt)
        frame(v, step)
        duration = duration - step
    end
end

M.receiveRadiatorFanDust(v, "ACTIVE", 4000, 0.8)
local state = v.spec_AdvancedDamageSystem.radiatorFanDust
equal(#state.outlets, 2, "one resolved outlet per grille")
near(state.emissionRate, config.SPAWN_RATE, "fixed total rate is shared between grilles")
frame(v, 100)
assert(#state.active > 0, "independent dust is emitted")
for _, slot in ipairs(state.active) do
    equal(data[slot.node].parent, getRootNode(), "each puff is attached to the world")
    equal(slot.ps.setParticleSystemVelocityScale, 0, "native velocity cannot double-count ADS motion")
    assert(slot.ps.emitter ~= 10 and slot.ps.emitter ~= 20, "vehicle meshes never become particle emitters")
    near(slot.puff.red, config.COLOR[1], "dust keeps the configured brown tint")
    near(slot.puff.opacity, config.COLOR[4] * 0.8, "actual cleaning demand controls opacity")
    assert(math.sqrt(slot.puff.jetX^2 + slot.puff.jetZ^2) > math.abs(slot.puff.jetY),
        "dust launches outward rather than upward")
end
near(v.spec_AdvancedDamageSystem.radiatorClogging, 0.65, "presentation never cleans")
local oldPuff = state.active[1].puff
local oldX, oldY, oldZ = ADS_ExhaustPuffs.getPuffPose(oldPuff, 500)
M.receiveRadiatorFanDust(v, "ACTIVE", 3900, 0.2)
near(state.emissionRate, config.SPAWN_RATE, "lower demand keeps a continuous cloud")
near(state.opacity, config.COLOR[4] * 0.2, "lower demand makes future puffs more transparent")
near(oldPuff.opacity, config.COLOR[4] * 0.8, "a weaker snapshot never recolors old dust")
near(state.expiresAt, 4000, "snapshot retains the completion deadline")
local x, y, z = ADS_ExhaustPuffs.getPuffPose(oldPuff, 500)
near(x, oldX, "snapshot cannot move old dust X")
near(y, oldY, "snapshot cannot move old dust Y")
near(z, oldZ, "snapshot cannot move old dust Z")
v.fanLimit = 0.5
M.receiveRadiatorFanDust(v, "ACTIVE", 3900, 0.2)
near(state.speedScale, 0.5, "drive restriction reduces new dust launch speed")
near(oldPuff.opacity, config.COLOR[4] * 0.8, "drive restriction preserves already emitted dust")
v.fanLimit = 0
M.updateRadiatorFanDust(v)
equal(state.emitting, false, "full failure stops births while old dust disperses")
v.fanLimit = nil
g_time = 4000
M.updateRadiatorFanDust(v)
equal(state.emitting, false, "missing stop packet cannot leave emission running")
drive(v, config.LIFESPAN + 1, 100)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "faded puffs release their layer")
equal(nodes[10], true, "vehicle grille is never deleted")
M.releaseRadiatorFanDust(v)

-- Engine/explicit stops drain existing dust; exclusion/deletion release it.
for _, interrupt in ipairs({"STOP", "engine", "no dirt", "disabled"}) do
    v = vehicle()
    M.receiveRadiatorFanDust(v, "ACTIVE", 8000, 1)
    frame(v, 100)
    state = v.spec_AdvancedDamageSystem.radiatorFanDust
    if interrupt == "STOP" then M.receiveRadiatorFanDust(v, "STOP", 0, 0)
    elseif interrupt == "engine" then v.running = false; M.updateRadiatorFanDust(v)
    elseif interrupt == "no dirt" then M.receiveRadiatorFanDust(v, "ACTIVE", 7000, 0)
    else config.ENABLED = false; M.updateRadiatorFanDust(v); config.ENABLED = true end
    equal(state.emitting, false, interrupt .. " stops generation")
    local births = #copies
    drive(v, config.LIFESPAN + 1, 100)
    equal(#copies, births, interrupt .. " does not add new dust")
    equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, interrupt .. " drains owned resources")
end
v = vehicle()
v.isClient = false
M.receiveRadiatorFanDust(v, "ACTIVE", 8000, 1)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "dedicated server allocates no graphics")
for _, failure in ipairs({"preset", "copy", "load"}) do
    v = vehicle()
    unavailable, failCopy, failLoad = failure == "preset", failure == "copy", failure == "load"
    M.receiveRadiatorFanDust(v, "ACTIVE", 8000, 1)
    frame(v, 100)
    equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, failure .. " failure leaves no resources")
end
unavailable, failCopy, failLoad = false, false, false
equal(next(outstanding), nil, "failure paths release every shared renderer request")

-- Birth momentum is short-lived; world wind takes over without later vehicle
-- movement, braking or weather snapshots steering an already emitted puff.
local windX, windZ, windSpeed = 1, 0, 4
g_currentMission = {environment = {weather = {windUpdater = {
    getCurrentValues = function() return windX, windZ, windSpeed end
}}}}
g_time = 0
data[1].position, data[1].velocity = {0, 0, 0}, {0, 0, 10}
v = vehicle()
v.isServer = true
customXml(v, {10})
M.receiveRadiatorFanDust(v, "ACTIVE", 8000, 1)
data[1].position[3] = 1
frame(v, 100)
state = v.spec_AdvancedDamageSystem.radiatorFanDust
local movingSlot = state.active[1]
local movingPuff = movingSlot.puff
near(movingPuff.motionZ, 10, "birth captures physical vehicle speed")
near(movingPuff.driftX, windSpeed * config.WIND_COUPLING, "birth captures world wind")
local windPoseX, windPoseY, windPoseZ = ADS_ExhaustPuffs.getPuffPose(movingPuff, 500)
assert(windPoseX > movingPuff.originX + 0.7, "wind carries dust sideways")
assert(windPoseZ - movingPuff.originZ < 1, "dust rapidly loses forward vehicle momentum")
assert(movingPuff.growth > config.GROWTH_MPS, "relative airflow disperses dust faster")
assert(movingPuff.lifespanMs < config.LIFESPAN, "relative airflow fades dust sooner")
windX, windSpeed = -1, 8
data[1].position, data[1].velocity = {0, 0, 100}, {0, 0, -10}
local beforeJump = #state.active
frame(v, 100)
equal(#state.active, beforeJump, "a source teleport never draws a dust bridge")
local wx, wy, wz = ADS_ExhaustPuffs.getPuffPose(movingPuff, 500)
near(wx, windPoseX, "a gust cannot move old birth data X")
near(wy, windPoseY, "a vehicle jump cannot move old birth data Y")
near(wz, windPoseZ, "reversing cannot move old birth data Z")
local px, py, pz = ADS_ExhaustPuffs.getPuffPose(movingPuff, state.clockMs - movingPuff.bornMs)
local rx, ry, rz = getWorldTranslation(movingSlot.node)
near(rx, px, "actual renderer X stays independent of the moved vehicle")
near(ry, py, "actual renderer Y follows analytical age")
near(rz, pz, "actual renderer Z follows analytical age")
data[1].position[3] = 99
frame(v, 100)
local latest = state.active[#state.active].puff
near(latest.motionZ, -10, "new dust follows reverse movement")
assert(latest.driftX < 0, "new dust receives the changed wind")
M.releaseRadiatorFanDust(v)

-- A remote pose jump is neither vehicle momentum nor a delayed emission batch.
g_currentMission = nil
g_time = 0
data[1].position, data[1].velocity = {0, 0, 0}, {0, 0, 0}
v = vehicle()
customXml(v, {10})
M.receiveRadiatorFanDust(v, "ACTIVE", 8000, 1)
data[1].position[3] = 50
frame(v, 16)
state = v.spec_AdvancedDamageSystem.radiatorFanDust
equal(#state.active, 0, "client teleport emits nothing")
data[1].position[3] = 50.16
frame(v, 16)
assert(#state.active > 0, "client emission resumes from the new pose")
for _, slot in ipairs(state.active) do
    assert(math.abs(slot.puff.motionZ) <= config.MAX_MOTION_ACCEL_MPS2 * 0.016 + 0.000001,
        "remote interpolation cannot launch a rogue puff")
    near(slot.puff.driftX, 0, "missing weather safely means calm air")
end
-- A distant camera stops births while real pooled particles finish.
do
    local oldRoot = v.rootNode
    v.rootNode = 1
    nodes[999], data[999] = true, {position = {500, 0, 0}}
    g_cameraManager = {getActiveCamera = function() return 999 end}
    for _ = 1, 50 do
        g_time = g_time + 100
        M.updateRadiatorFanDust(v)
        assert(ADS_ExhaustPuffs.skipDistantPresentation(v, 100))
    end
    assert(#state.active == 0 and state.emitting, "distant residual dust drains while the fan runs")
    data[999].position = {0, 0, 0}
    assert(not ADS_ExhaustPuffs.skipDistantPresentation(v, 500))
    frame(v, 100)
    assert(#state.active > 0, "live dust emission resumes on return")
    nodes[999], data[999], g_cameraManager, v.rootNode = nil, nil, nil, oldRoot
end
v.excluded = true
frame(v, 16)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "exclusion releases all puff slots")

-- Moving births retain their subframe positions at different render rates.
local function movingBirths(step, demand)
    g_time = 0
    data[1].position, data[1].velocity = {0, 0, 0}, {0, 0, 10}
    local target = vehicle()
    target.isServer = true
    customXml(target, {10})
    M.receiveRadiatorFanDust(target, "ACTIVE", 8000, demand or 0.4)
    for _ = 1, 1000 / step do
        data[1].position[3] = data[1].position[3] + 10 * step / 1000
        frame(target, step)
    end
    local result = {}
    for _, slot in ipairs(target.spec_AdvancedDamageSystem.radiatorFanDust.active) do
        local puff = slot.puff
        local x, y, z, size = ADS_ExhaustPuffs.getPuffPose(puff, 1000 - puff.bornMs)
        result[#result + 1] = {born = puff.bornMs, x = x, y = y, z = z, size = size, opacity = puff.opacity}
    end
    table.sort(result, function(a, b) return a.born < b.born end)
    M.releaseRadiatorFanDust(target)
    return result
end
local coarsePuffs, finePuffs = movingBirths(100), movingBirths(20)
equal(#coarsePuffs, #finePuffs, "render rate preserves the surviving puff count")
for index, coarse in ipairs(coarsePuffs) do
    local fine = finePuffs[index]
    near(coarse.born, fine.born, "render rate preserves birth time")
    near(coarse.x, fine.x, "render rate preserves puff X")
    near(coarse.y, fine.y, "render rate preserves puff Y")
    near(coarse.z, fine.z, "render rate preserves puff Z")
end
local weakPuffs, strongPuffs = movingBirths(20, 0.08), movingBirths(20, 0.8)
equal(#weakPuffs, #strongPuffs, "weak cleaning keeps the same number of puffs")
for index, weak in ipairs(weakPuffs) do
    local strong = strongPuffs[index]
    near(weak.born, strong.born, "removed mass never changes birth spacing")
    near(weak.size, strong.size, "removed mass preserves cloud size")
    near(weak.x, strong.x, "removed mass preserves cloud shape X")
    near(weak.y, strong.y, "removed mass preserves cloud shape Y")
    near(weak.z, strong.z, "removed mass preserves cloud shape Z")
    near(weak.opacity * 10, strong.opacity, "ten times less removed dust is ten times more transparent")
end
equal(next(outstanding), nil, "moving layers release every renderer request")

-- Slow travel retains the original jet; faster travel splits new dust around
-- the hood. Side radiators already clear the body and retain their own direction.
local function speedBirths(kph, sideOutlet)
    g_time = 0
    g_currentMission = nil
    local velocity = kph / 3.6
    data[1].position, data[1].velocity = {0, 0, 0}, {0, 0, velocity}
    local target = vehicle()
    target.isServer = true
    target.size = {width = 2.8}
    customXml(target, {10})
    local original = target.xmlFile.getValue
    target.xmlFile.getValue = function(self, key)
        if key:find("#offset", 1, true) then return {0, 1.5, 2} end
        if key:find("#direction", 1, true) then return sideOutlet and {1, 0, 0} or {0, 0, 1} end
        return original(self, key)
    end
    M.receiveRadiatorFanDust(target, "ACTIVE", 8000, 0.4)
    data[1].position[3] = velocity * 0.1
    frame(target, 100)
    local result = {}
    for _, slot in ipairs(target.spec_AdvancedDamageSystem.radiatorFanDust.active) do
        local puff = slot.puff
        result[#result + 1] = {x = puff.originX, y = puff.originY,
            z = puff.originZ - velocity * puff.bornMs / 1000,
            jetX = puff.jetX, jetY = puff.jetY, jetZ = puff.jetZ, opacity = puff.opacity}
    end
    M.releaseRadiatorFanDust(target)
    return result
end
local parked, slow = speedBirths(0), speedBirths(10)
local medium, fast = speedBirths(25), speedBirths(40)
local left, right = false, false
equal(#parked, #fast, "speed changes neither cloud density nor particle count")
for index, still in ipairs(parked) do
    local low, mid, high = slow[index], medium[index], fast[index]
    for _, field in ipairs({"x", "y", "z", "jetX", "jetY", "jetZ", "opacity"}) do
        near(still[field], low[field], "up to 10 km/h preserves birth geometry and jet: " .. field)
    end
    assert(math.abs(mid.x) > math.abs(low.x) and math.abs(high.x) > math.abs(mid.x),
        "increasing speed progressively moves births toward grille edges")
    assert(math.abs(high.jetX) > math.abs(mid.jetX) and math.abs(mid.jetX) > math.abs(low.jetX),
        "increasing speed progressively strengthens the lateral jet")
    assert(high.x * high.jetX > 0, "each high-speed jet blows away from the hood center")
    near(high.opacity, still.opacity, "speed does not invent additional cleaning dust")
    left, right = left or high.jetX < 0, right or high.jetX > 0
end
assert(left and right, "fast front outlet splits dust to both sides")
local sideParked, sideFast = speedBirths(0, true), speedBirths(40, true)
for index, still in ipairs(sideParked) do
    for _, field in ipairs({"x", "y", "z", "jetX", "jetY", "jetZ"}) do
        near(still[field], sideFast[index][field], "side radiator keeps its outward geometry: " .. field)
    end
end

-- Only the initial puff gets extra density/velocity; snapshots retain its age.
local preparation = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO.PREPARATION_DURATION
v = vehicle()
g_time = preparation + 999
M.receiveRadiatorFanPresentation(v, "ACTIVE", 7001, preparation + 999, 0)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "dust waits through preparation and the start delay")
g_time = preparation + 1000
M.receiveRadiatorFanPresentation(v, "ACTIVE", 7000, preparation + 1000, 0.5)
state = v.spec_AdvancedDamageSystem.radiatorFanDust
local initialRate = state.emissionRate
near(initialRate, config.SPAWN_RATE, "initial burst keeps the same cloud coverage")
near(state.opacity, config.COLOR[4] * 0.5 * 2,
    "first dust is twice as opaque at the same physical cleaning rate")
near(state.speedScale, 2, "first dust launches twice as fast")
g_time = preparation + 1250
M.updateRadiatorFanDust(v)
near(state.speedScale, 1.5625, "initial speed decays between packets")
near(state.opacity, config.COLOR[4] * 0.5 * 1.5625,
    "initial opacity decays together with speed")
g_time = preparation + 1500
M.receiveRadiatorFanPresentation(v, "ACTIVE", 6500, preparation + 1500, 0.5)
near(state.speedScale, 1.25, "snapshot does not restart the initial puff")
g_time = preparation + 2000
M.updateRadiatorFanDust(v)
near(state.speedScale, 1, "timer restores baseline speed at the end of the burst")
M.receiveRadiatorFanPresentation(v, "ACTIVE", 6000, preparation + 2000, 0.2)
near(state.emissionRate, config.SPAWN_RATE, "tail preserves cloud coverage")
near(state.opacity, config.COLOR[4] * 0.2, "tail fades through opacity")
near(state.speedScale, 1, "tail snapshot keeps the existing speed")
M.releaseRadiatorFanDust(v)
v = vehicle()
g_time = preparation + 3000
M.receiveRadiatorFanPresentation(v, "ACTIVE", 5000, preparation + 3000, 0.2)
near(v.spec_AdvancedDamageSystem.radiatorFanDust.speedScale, 1,
    "late observer does not replay the first puff")
M.releaseRadiatorFanDust(v)

-- Real simulation sends actual cleaning demand at a bounded cadence.
local function serverVehicle(radiator, intake)
    local target = vehicle()
    target.isServer, target.isClient = true, false
    M.initializeState(target)
    target.spec_AdvancedDamageSystem.radiatorClogging = radiator
    target.spec_AdvancedDamageSystem.airIntakeClogging = intake
    target.spec_AdvancedDamageSystem.adsDirtyFlag_consumables = 1
    function target:raiseDirtyFlags() end
    function target:hasBreakdown(id) return id == "REVERSIBLE_COOLING_FAN" end
    return target
end
v = serverVehicle(1, 0)
local packets = {}
ADS_EffectSyncEvent = {send = function(target, id, status, timer, _, demand)
    equal(target, v, "presentation packet targets the cleaning vehicle")
    equal(id, "RADIATOR_FAN_DUST", "uses existing effect event channel")
    packets[#packets + 1] = {status = status, timer = timer, demand = demand}
end}
assert(M.startRadiatorFanReversal(v))
equal(#packets, 1, "cycle start is sent before cleaning so audio can begin immediately")
equal(packets[1].demand, 0, "start packet does not invent removed dirt")
M.updateRadiatorFanReversal(v, preparation)
equal(#packets, 2, "preparation sends a timeline snapshot")
equal(packets[2].timer, 8000, "the full fan cycle remains after preparation")
equal(packets[2].demand, 0, "blade adjustment does not emit dust")
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "preparation retains dirt")
M.updateRadiatorFanReversal(v, 250)
equal(#packets, 2, "spin-up does not send an invented dust start")
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "spin-up retains dirt")
M.updateRadiatorFanReversal(v, 250)
equal(#packets, 3, "warm-up sends an audio timeline snapshot")
equal(packets[3].status, "ACTIVE", "active snapshot")
equal(packets[3].timer, 7500, "remaining cycle time transmitted")
equal(packets[3].demand, 0, "dust waits through the first half second after preparation")
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "dust and physical cleaning stay synchronized")
M.updateRadiatorFanReversal(v, 500)
equal(#packets, 4, "dust begins one second after preparation")
equal(packets[4].timer, 7000, "earlier burst retains the eight-second fan cycle")
local burstDemand = packets[4].demand
assert(burstDemand > 0, "earlier burst produces dust")
M.updateRadiatorFanReversal(v, 250)
equal(#packets, 4, "no packet each simulation tick")
M.updateRadiatorFanReversal(v, 250)
equal(#packets, 5, "periodic snapshot reaches newly observing clients")
near(packets[5].demand, burstDemand, "first second maintains the strong initial burst")
M.updateRadiatorFanReversal(v, 500)
local tailDemand = packets[#packets].demand
assert(tailDemand < burstDemand, "tail drops after 65 percent of dust leaves")
M.updateRadiatorFanReversal(v, 3000)
near(packets[#packets].demand, tailDemand / 4, "tail's half-time flow is one quarter")
v.spec_AdvancedDamageSystem.radiatorClogging = 0
M.updateRadiatorFanReversal(v, 250)
equal(packets[#packets].status, "ACTIVE", "cycle audio continues without dirt")
equal(packets[#packets].demand, 0, "no actual removed dirt stops dust")

-- Clean vehicles still broadcast the full audio timeline without any dust.
v = serverVehicle(0, 0)
packets = {}
assert(M.startRadiatorFanReversal(v))
equal(packets[1].status, "ACTIVE", "clean cycle starts presentation")
equal(packets[1].timer, ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DURATION,
    "clean cycle keeps the full sound duration")
for _ = 1, 38 do M.updateRadiatorFanReversal(v, 250) end
for _, packet in ipairs(packets) do near(packet.demand, 0, "clean audio packets never invent visible dust") end
equal(packets[#packets].status, "STOP", "clean cycle sends its completion")
equal(v.spec_AdvancedDamageSystem.radiatorFanReversal.completedCycles, 1, "clean cycle completes")

-- Either intake or radiator dirt supplies the cloud; both contribute to opacity.
v = serverVehicle(0, 1)
packets = {}
assert(M.startRadiatorFanReversal(v))
M.updateRadiatorFanReversal(v, preparation + 1000)
local intakeDemand = packets[#packets].demand
assert(intakeDemand > 0, "intake-only cleaning emits visible dust")
v = serverVehicle(1, 0)
packets = {}
assert(M.startRadiatorFanReversal(v))
M.updateRadiatorFanReversal(v, preparation + 1000)
near(packets[#packets].demand, intakeDemand, "equal removable masses give equal opacity from either channel")
v = serverVehicle(1, 1)
packets = {}
assert(M.startRadiatorFanReversal(v))
M.updateRadiatorFanReversal(v, preparation + 1000)
near(packets[#packets].demand, math.min(2 * intakeDemand, 1), "both channels contribute to cloud opacity")
v.spec_AdvancedDamageSystem.radiatorClogging = 0
M.updateRadiatorFanReversal(v, 500)
assert(packets[#packets].demand > 0, "washing the radiator alone does not hide remaining intake dust")
v.spec_AdvancedDamageSystem.airIntakeClogging = 0
M.updateRadiatorFanReversal(v, 250)
near(packets[#packets].demand, 0, "dust stops once neither channel has removable dirt")

-- Dust mass follows the same drive restriction as actual cleaning.
v = serverVehicle(0.6, 0)
packets = {}
assert(M.startRadiatorFanReversal(v))
M.updateRadiatorFanReversal(v, preparation + 1000)
local healthyDemand = packets[#packets].demand
assert(healthyDemand > 0 and healthyDemand < 1, "comparison uses unsaturated cleaning demand")
v = serverVehicle(0.6, 0)
v.fanLimit = 0.5
packets = {}
assert(M.startRadiatorFanReversal(v))
M.updateRadiatorFanReversal(v, preparation + 1000)
near(packets[#packets].demand, healthyDemand * 0.3125,
    "half-speed fan dust reflects both lower flow and the increased residual floor")
v.fanLimit = 0
M.updateRadiatorFanReversal(v, 250)
equal(packets[#packets].status, "STOP", "complete failure broadcasts cycle interruption")
near(packets[#packets].demand, 0, "complete failure cannot emit dust")

-- The client evaluates the same curve on its presentation timer between packets.
v = vehicle()
g_time = preparation + 2000
M.receiveRadiatorFanPresentation(v, "ACTIVE", 6000, preparation + 2000, tailDemand)
state = v.spec_AdvancedDamageSystem.radiatorFanDust
g_time = preparation + 5000
M.updateRadiatorFanDust(v)
near(state.opacity, config.COLOR[4] * tailDemand / 4,
    "local timer follows quadratic decay without a new network packet")
M.receiveRadiatorFanPresentation(v, "ACTIVE", 3000, preparation + 5000, 0)
M.updateRadiatorFanDust(v)
equal(state.emitting, false, "zero-dirt packet cannot be undone by local curve evaluation")
M.releaseRadiatorFanDust(v)

-- Exercise the real event: clients may receive but cannot request this effect.
Event = {new = function(meta) return setmetatable({}, meta) end}
function Class(class) return {__index = class} end
function InitEventClass() end
for _, name in ipairs({"streamWriteString", "streamReadString", "streamWriteFloat32", "streamReadFloat32",
    "streamWriteInt32", "streamReadInt32"}) do _G[name] = function() end end
ADS_VehiclePerformance = {getEffectRuntime = function() return nil end}
dofile("scripts/events/ADS_EffectSyncEvent.lua")
v = vehicle()
function v:getIsSynchronized() return true end
local server = {getIsServer = function() return true end}
local client = {getIsServer = function() return false end}
ADS_EffectSyncEvent.new(v, "RADIATOR_FAN_DUST", "ACTIVE", 8000, 0, 1):run(client)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "client cannot forge a dust start")
ADS_EffectSyncEvent.new(v, "RADIATOR_FAN_DUST", "ACTIVE", 7000, 1000, 1):run(server)
assert(v.spec_AdvancedDamageSystem.radiatorFanDust ~= nil, "server event creates client graphics")
ADS_EffectSyncEvent.new(v, "RADIATOR_FAN_DUST", "STOP", 0, 0, 0):run(client)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust.emitting, true, "client cannot forge a stop either")
ADS_EffectSyncEvent.new(v, "RADIATOR_FAN_DUST", "STOP", 0, 0, 0):run(server)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust.emitting, false, "server stop is applied")
M.releaseRadiatorFanDust(v)

local filterDust = M.updateAirFilterDustPresentation(nil, 100, 0.6, 1, 2, 3, 0, 1, 0)
local filterSettings = ADS_Config.HAND_TOOLS.AIR_GUN
equal(#filterDust.active, math.floor(config.SPAWN_RATE * filterSettings.FILTER_DUST_SCALE * 0.1), "filter uses a lower birth rate")
local puff = filterDust.active[1].puff
near(puff.originX, 1, "filter puff starts at the world hit point")
near(puff.originY, 2 + filterSettings.FILTER_DUST_SURFACE_OFFSET, "filter puff starts outside the surface")
near(puff.red, config.COLOR[1], "filter uses the fan dust tint")
assert(puff.jetY > 0 and puff.startSize < config.START_SIZE_M and puff.lifespanMs < config.LIFESPAN)
filterDust = M.updateAirFilterDustPresentation(filterDust, 100, nil)
assert(filterDust ~= nil and filterDust.active[1].puff == puff, "existing puffs stay in the world after release")
equal(M.updateAirFilterDustPresentation(filterDust, config.LIFESPAN, nil), nil, "the filter renderer drains and releases its slots")
equal(next(outstanding), nil, "all presentation paths leave balanced shared emitter ownership")
for node in pairs(nodes) do assert(node <= 1000, "fan dust leaves no owned scene nodes after release") end
print("ADS radiator fan dust tests passed")
