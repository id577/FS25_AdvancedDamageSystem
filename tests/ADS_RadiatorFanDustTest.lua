-- CPU emitters, automatic/explicit placement, shared flow curve and resource lifetime.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message .. ": " .. tostring(actual))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    getIsElectricVehicle = function() return false end,
    getVehicleCapability = function(_, key) return key == "requiresBlowOut" end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables
local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
g_time = 0
ClassIds = {SHAPE = 1}
local nodes = {[10] = true, [20] = true, [30] = false}
nodes[1] = false
local data = {
    [1] = {name = "vehicleRoot", position = {0, 0, 0}, children = {}},
    [10] = {name = "grille", position = {0, 1.5, 2}, parent = 1, children = {}},
    [20] = {name = "grille", position = {1, 2.5, -2}, parent = 1, children = {}},
    [30] = {name = "coolingReference", position = {0, 1.5, 2}, parent = 1, children = {}}
}
local nextNode, nextRequest, nameCalls = 1000, 0, 0
local prepared, outstanding = {}, {}
function getRootNode() return 1 end
function getGeometry(node) return node end
function setParticleSystemDamping(node, value) data[node].damping = value end
function setShaderParameter(node, key, r, g, b, a, shared)
    equal(key, "colorAlpha", "particle shader uses the tint parameter")
    equal(shared, false, "dust tint never alters shared materials")
    data[node].color = {r, g, b, a}
end
function entityExists(node) return nodes[node] ~= nil end
function getHasClassId(node) return nodes[node] == true end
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
    loadParticleSystemFromNode = function(node, system, emitting, worldSpace)
        equal(emitting, false, "loaded particles start stopped")
        equal(worldSpace, true, "dust separates from moving vehicle in world space")
        if failCopy then return end
        system.shape = node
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

M.receiveRadiatorFanDust(v, "ACTIVE", 4000, 0.8)
local state = v.spec_AdvancedDamageSystem.radiatorFanDust
equal(#state.systems, 2, "one independent particle copy per grille")
near(state.systems[1].setEmitCountScale, config.MAX_EMISSION_SCALE * 0.8 / 2, "total demand shared between grilles")
assert(state.systems[1].emitter ~= 10 and prepared[state.systems[1].emitter], "prepared emitter replaces GPU-only first grille")
assert(state.systems[2].emitter ~= 20 and prepared[state.systems[2].emitter], "prepared emitter replaces GPU-only second grille")
equal(data[state.systems[1].adsFanEmitterRoot].parent, 1, "outlet follows vehicle component")
equal(state.systems[1].setParticleSystemNormalSpeed, 1, "prepared shape supplies particle normals")
equal(state.systems[1].setParticleSystemVelocityScale, 1, "particles inherit moving vehicle velocity")
equal(state.systems[1].setEmittingState, true, "dust starts")
equal(v.spec_AdvancedDamageSystem.radiatorClogging, 0.65, "presentation never changes physical condition")
near(data[state.systems[1].shape].color[1], config.COLOR[1], "dust receives the configured brown tint")
near(data[state.systems[1].shape].color[4], config.COLOR[4], "dust receives the configured opacity")
near(data[state.systems[1].shape].damping, config.DAMPING, "drag disperses the forward jet")
equal(data[state.systems[1].shape].parent, getRootNode(), "particles stay in world space")
assert(data[state.systems[1].adsFanEmitterRoot].direction[3] > 0, "tractor jet points forward")
assert(data[state.systems[1].adsFanEmitterRoot].direction[2] < 0.1, "jet does not point up like smoke")
local count = #copies
g_time = 500
M.receiveRadiatorFanDust(v, "ACTIVE", 3500, 0.2)
equal(#copies, count, "periodic snapshot reuses existing resources")
near(state.systems[1].setEmitCountScale, config.MAX_EMISSION_SCALE * 0.2 / 2, "lower demand thins the cloud")
equal(state.expiresAt, 4000, "snapshot keeps the actual completion deadline")
g_time = 4000
M.updateRadiatorFanDust(v)
equal(state.emitting, false, "missing stop packet cannot leave emission running")
equal(state.systems[1].setEmittingState, false, "expiry stops particle generation")
equal(state.releaseAt, 4000 + config.LIFESPAN, "existing cloud is allowed to disperse")
g_time = state.releaseAt
local before = deleted
M.updateRadiatorFanDust(v)
equal(deleted - before, 2, "both particle copies released after fading")
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "drained effect has no runtime resources")
equal(nodes[10], true, "vehicle grille is never deleted")
M.releaseRadiatorFanDust(v)
equal(deleted - before, 2, "release is idempotent")

-- Explicit stops, engine stops, no dirt, disabled visuals and dedicated server.
for _, interrupt in ipairs({"STOP", "engine", "no dirt", "disabled"}) do
    v = vehicle()
    M.receiveRadiatorFanDust(v, "ACTIVE", 8000, 1)
    state = v.spec_AdvancedDamageSystem.radiatorFanDust
    if interrupt == "STOP" then M.receiveRadiatorFanDust(v, "STOP", 0, 0)
    elseif interrupt == "engine" then v.running = false; M.updateRadiatorFanDust(v)
    elseif interrupt == "no dirt" then M.receiveRadiatorFanDust(v, "ACTIVE", 7000, 0)
    else config.ENABLED = false; M.updateRadiatorFanDust(v); config.ENABLED = true end
    equal(state.emitting, false, interrupt .. " stops generation")
    M.releaseRadiatorFanDust(v)
end
v = vehicle()
v.isClient = false
M.receiveRadiatorFanDust(v, "ACTIVE", 8000, 1)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "dedicated server allocates no graphics")
for _, failure in ipairs({"preset", "copy", "load"}) do
    v = vehicle()
    unavailable, failCopy, failLoad = failure == "preset", failure == "copy", failure == "load"
    M.receiveRadiatorFanDust(v, "ACTIVE", 8000, 1)
    equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, failure .. " failure leaves no resources")
end
unavailable, failCopy, failLoad = false, false, false
equal(next(outstanding), nil, "failure paths release every shared emitter request")

-- Only the initial puff gets extra density/velocity; snapshots retain its age.
v = vehicle()
g_time = 999
M.receiveRadiatorFanPresentation(v, "ACTIVE", 7001, 999, 0)
equal(v.spec_AdvancedDamageSystem.radiatorFanDust, nil, "boost does not bypass the one-second start delay")
g_time = 1000
M.receiveRadiatorFanPresentation(v, "ACTIVE", 7000, 1000, 0.5)
state = v.spec_AdvancedDamageSystem.radiatorFanDust
local initialSystem = state.systems[1]
near(initialSystem.setEmitCountScale, config.MAX_EMISSION_SCALE * 0.5 * 2,
    "first dust is twice as dense at the same physical cleaning rate")
near(initialSystem.setParticleSystemSpeed, config.SPEED * 2, "first dust launches twice as fast")
near(initialSystem.setParticleSystemSpeedRandom, config.SPEED_RANDOM * 2, "velocity spread follows initial speed")
g_time = 1250
M.updateRadiatorFanDust(v)
near(initialSystem.setParticleSystemSpeed, config.SPEED * 1.5625, "initial speed decays between packets")
near(initialSystem.setEmitCountScale, config.MAX_EMISSION_SCALE * 0.5 * 1.5625,
    "initial density decays together with speed")
g_time = 1500
M.receiveRadiatorFanPresentation(v, "ACTIVE", 6500, 1500, 0.5)
near(initialSystem.setParticleSystemSpeed, config.SPEED * 1.25, "snapshot does not restart the initial puff")
g_time = 2000
M.updateRadiatorFanDust(v)
near(initialSystem.setParticleSystemSpeed, config.SPEED, "timer restores baseline speed at the end of the burst")
near(initialSystem.setParticleSystemSpeedRandom, config.SPEED_RANDOM, "timer restores baseline velocity spread")
M.receiveRadiatorFanPresentation(v, "ACTIVE", 6000, 2000, 0.2)
near(initialSystem.setEmitCountScale, config.MAX_EMISSION_SCALE * 0.2, "tail uses the existing density curve")
near(initialSystem.setParticleSystemSpeed, config.SPEED, "tail snapshot keeps the existing speed")
M.releaseRadiatorFanDust(v)
v = vehicle()
g_time = 3000
M.receiveRadiatorFanPresentation(v, "ACTIVE", 5000, 3000, 0.2)
near(v.spec_AdvancedDamageSystem.radiatorFanDust.systems[1].setParticleSystemSpeed, config.SPEED,
    "late observer does not replay the first puff")
M.releaseRadiatorFanDust(v)

-- Real simulation sends actual cleaning demand at a bounded cadence.
v = vehicle()
v.isServer, v.isClient = true, false
M.initializeState(v)
v.spec_AdvancedDamageSystem.radiatorClogging = 1
v.spec_AdvancedDamageSystem.adsDirtyFlag_consumables = 1
function v:raiseDirtyFlags() end
function v:hasBreakdown(id) return id == "REVERSIBLE_COOLING_FAN" end
local packets = {}
ADS_EffectSyncEvent = {send = function(target, id, status, timer, _, demand)
    equal(target, v, "presentation packet targets the cleaning vehicle")
    equal(id, "RADIATOR_FAN_DUST", "uses existing effect event channel")
    packets[#packets + 1] = {status = status, timer = timer, demand = demand}
end}
assert(M.startRadiatorFanReversal(v))
equal(#packets, 1, "cycle start is sent before cleaning so audio can begin immediately")
equal(packets[1].demand, 0, "start packet does not invent removed dirt")
M.updateRadiatorFanReversal(v, 250)
equal(#packets, 1, "spin-up does not send an invented dust start")
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "spin-up retains dirt")
M.updateRadiatorFanReversal(v, 250)
equal(#packets, 2, "warm-up sends an audio timeline snapshot")
equal(packets[2].status, "ACTIVE", "active snapshot")
equal(packets[2].timer, 7500, "remaining cycle time transmitted")
equal(packets[2].demand, 0, "dust waits through the first half second")
near(v.spec_AdvancedDamageSystem.radiatorClogging, 1, "dust and physical cleaning stay synchronized")
M.updateRadiatorFanReversal(v, 500)
equal(#packets, 3, "dust begins at one second, before audible spin-up finishes")
equal(packets[3].timer, 7000, "earlier burst retains the eight-second cycle")
local burstDemand = packets[3].demand
assert(burstDemand > 0, "earlier burst produces dust")
M.updateRadiatorFanReversal(v, 250)
equal(#packets, 3, "no packet each simulation tick")
M.updateRadiatorFanReversal(v, 250)
equal(#packets, 4, "periodic snapshot reaches newly observing clients")
near(packets[4].demand, burstDemand, "first second maintains the strong initial burst")
M.updateRadiatorFanReversal(v, 500)
local tailDemand = packets[#packets].demand
assert(tailDemand < burstDemand, "tail drops after 65 percent of dust leaves")
M.updateRadiatorFanReversal(v, 3000)
near(packets[#packets].demand, tailDemand / 4, "tail's half-time flow is one quarter")
v.spec_AdvancedDamageSystem.radiatorClogging = 0
M.updateRadiatorFanReversal(v, 250)
equal(packets[#packets].status, "ACTIVE", "cycle audio continues without dirt")
equal(packets[#packets].demand, 0, "no actual removed dirt stops dust")

-- The client evaluates the same curve on its presentation timer between packets.
v = vehicle()
g_time = 2000
M.receiveRadiatorFanPresentation(v, "ACTIVE", 6000, 2000, tailDemand)
state = v.spec_AdvancedDamageSystem.radiatorFanDust
g_time = 5000
M.updateRadiatorFanDust(v)
near(state.systems[1].setEmitCountScale, config.MAX_EMISSION_SCALE * tailDemand / 4,
    "local timer follows quadratic decay without a new network packet")
M.receiveRadiatorFanPresentation(v, "ACTIVE", 3000, 5000, 0)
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
equal(next(outstanding), nil, "all presentation packets leave balanced shared emitter ownership")
for node in pairs(nodes) do assert(node <= 1000, "fan dust leaves no owned scene nodes after release") end
print("ADS radiator fan dust tests passed")
