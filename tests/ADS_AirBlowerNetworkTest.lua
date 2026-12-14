-- Air blower requests clean the carrier's target on listen/dedicated servers;
-- dust uses the contact point or remote target, and stop/no-hit clears use.
-- Run: python tests/run_tests.py ADS_AirBlowerNetworkTest.lua

g_currentModName, g_currentModDirectory = "ADS", "/mod/"
g_i18n = { getText = function(_, key) return key end }
math.clamp = function(value, minValue, maxValue)
    return math.max(minValue, math.min(value, maxValue))
end
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
ToolType = { UNDEFINED = 0 }
AdvancedDamageSystem = {
    getVehicleCapability = function(vehicle) return vehicle.requiresBlowOut ~= false end
}
ADS_UsedVehicles = { isVehicleForSale = function(vehicle) return vehicle ~= nil and vehicle.forSale == true end }
dofile("scripts/core/ADS_Consumables.lua")
local dirty = 0
ADS_Consumables.raiseDirty = function() dirty = dirty + 1 end
dofile("scripts/items/ADS_HandTools.lua")
local M = adsHandTools
function Class(class) return { __index = class } end
Event = { new = function(mt) return setmetatable({}, mt) end }
function InitEventClass() end
dofile("scripts/events/ADS_HandToolSyncEvent.lua")

local localPlayer, remotePlayer = {}, {}
local connection = { getIsServer = function() return false end }
g_localPlayer = localPlayer
g_currentMission = {
    connectionsToPlayer = { [connection] = remotePlayer }, nodeToObject = {},
    getNodeObject = function() return nil end,
    showBlinkingWarning = function() end
}
local raycasts, hitVehicle, hitDistance, overrideDistance, overrideValue = 0, nil, 0.8, false, nil
local poses, emitting, sent, blowOutHit = {}, false, {}, nil
ADS_Consumables.updateAirFilterDustPresentation = function(_, _, demand, x, y, z)
    blowOutHit = demand ~= nil and {x, y, z} or nil
    return blowOutHit
end
local positionedObjects, nextNode = {}, 200
function getWorldTranslation(node)
    local object = positionedObjects[node]
    return object ~= nil and object.distance or 0, 0, 0
end
function entityExists(node) return node ~= nil and node ~= 0 end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}
function localDirectionToWorld() return 0, 0, -1 end
function setTranslation(node, x, y, z)
    for _, value in ipairs({ x, y, z }) do
        assert(value == value and value ~= math.huge and value ~= -math.huge, "finite emitter coordinates")
    end
    poses[node] = { x, y, z }
end
function raycastAll(x, y, z, dx, dy, dz, maxDistance, callback, tool)
    raycasts = raycasts + 1
    if hitVehicle ~= nil then
        g_currentMission.nodeToObject[10] = hitVehicle
        M.handToolRaycastCallback(tool, 10, 0, 0, -hitDistance, hitDistance, 0, 0, 1)
        if overrideDistance then
            tool["spec_ADS.adsHandTools"].raycastVehicleDistance = overrideValue
        end
    end
end
ParticleUtil = {
    setEmittingState = function(_, value) emitting = value end,
    setEmitCountScale = function() end,
    setParticleLifespan = function() end,
    deleteParticleSystem = function() end
}
g_client = { getServerConnection = function()
    return { sendEvent = function(_, event) sent[#sent + 1] = event end }
end }

local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-9, message)
end
local function newVehicle()
    return {
        isServer = true, uniqueId = "target", requiresBlowOut = true, rootNode = 201,
        spec_AdvancedDamageSystem = { radiatorClogging = 0.5, airIntakeClogging = 0.4 },
        cleanRadiatorAndAirIntake = ADS_Consumables.cleanRadiatorAndAirIntake,
        getFullName = function() return "Target" end
    }
end
local function newTool(isServer, isClient, isLocal)
    dirty, raycasts, emitting, sent, blowOutHit = 0, 0, false, {}, nil
    overrideDistance, overrideValue = false, nil
    local spec = {
        toolKind = "airBlower", isActive = isLocal, activatePressed = isLocal,
        serverUseActive = false, raycastNode = 1, raycastVehicleDistance = math.huge,
        actionHintTimer = 100000, dustEmitterRootNode = 2,
        dustEmitterBaseX = 0.01, dustEmitterBaseY = 0.02, dustEmitterBaseZ = -0.03,
        dustParticleSystem = isClient and {} or nil
    }
    local tool = setmetatable({
        isServer = isServer, isClient = isClient, ["spec_ADS.adsHandTools"] = spec,
        getCarryingPlayer = function() return isLocal and localPlayer or remotePlayer end,
        getIsSynchronized = function() return true end, raiseActive = function() end
    }, { __index = M })
    return tool, spec
end
local function request(tool, state, vehicle, sender)
    ADS_HandToolSyncEvent.new(tool, state, vehicle):run(sender or connection)
end
local delta = ADS_Config.CONSUMABLES.CLEANING_SPEED

-- A host's remote copy deliberately points at a different vehicle. Neither
-- that pose nor a distance left from previous local use may affect cleaning.
for _, mode in ipairs({ { true, localPlayer }, { false, localPlayer }, { true, false } }) do
    g_localPlayer = mode[2] or nil
    local tool, spec = newTool(true, mode[1], false)
    local target, decoy = newVehicle(), newVehicle()
    hitVehicle = decoy
    request(tool, "start")
    request(tool, "use", target)
    spec.raycastVehicleDistance = 0.6
    M.onUpdate(tool, 1000)
    near(target.spec_AdvancedDamageSystem.radiatorClogging, 0.5 - delta, "requested radiator cleaned")
    near(target.spec_AdvancedDamageSystem.airIntakeClogging, 0.4 - delta, "requested intake cleaned")
    near(decoy.spec_AdvancedDamageSystem.radiatorClogging, 0.5, "server pose cannot clean another vehicle")
    assert(dirty == 1 and raycasts == 0, "server changes state without a remote raycast")
    if mode[1] then
        near(poses[2][3], spec.dustEmitterBaseZ, "remote cleaning leaves the wheel emitter at the nozzle")
        assert(not emitting and blowOutHit ~= nil, "remote clean emits fan dust at the target")
        near(blowOutHit[3], 0, "remote dust uses the target position")
    end

    request(tool, "use", nil)
    M.onUpdate(tool, 1000)
    assert(spec.serverTargetVehicle == nil and dirty == 1 and raycasts == 0 and not emitting and blowOutHit == nil,
        "no target stops cleaning without falling back to the server pose")
    request(tool, "use", decoy)
    M.onUpdate(tool, 1000)
    near(decoy.spec_AdvancedDamageSystem.radiatorClogging, 0.5 - delta, "new target cleaned")
    request(tool, "stop")
    M.onUpdate(tool, 1000)
    assert(not spec.serverUseActive and spec.serverTargetVehicle == nil and dirty == 2 and not emitting and blowOutHit == nil,
        "release stops cleaning and dust")
end
g_localPlayer = localPlayer

-- An attached drill remains the target even when it has a powered root.
-- The server rechecks range, farm access and hopper contents during a hold.
do
    local gun, state = newTool(true, false, false)
    local tractor = newVehicle()
    local distance, access, seeds = 1, true, 0
    local previous = ADS_ServicePoints
    remotePlayer.rootNode = 500
    ADS_ServicePoints = {
        canAccess = function() return access end,
        getBlowOutZoneDistance = function() return distance end
    }
    local drill = {
        uniqueId = "drill", isServer = true, rootNode = 501,
        spec_AdvancedDamageSystemImplement = {implementCapabilities = {seeding = {meterDrive = "electric"}}},
        spec_sowingMachine = {fillUnitIndex = 1, seedFillType = 42},
        getFillUnitFillLevel = function() return seeds end,
        getFillUnitFillType = function() return 42 end,
        getRootVehicle = function() return tractor end
    }
    local meter = ADS_Consumables.getConsumableState(drill, "seedMeterCleanliness")
    meter.level = 0.4
    request(gun, "start")
    request(gun, "use", drill)
    assert(state.serverTargetVehicle == drill, "attached meter retained as target")
    M.onUpdate(gun, 1200)
    near(meter.level, 0.5, "compressed air cleans the meter")
    distance = 100
    M.onUpdate(gun, 1200)
    distance, access = 1, false
    M.onUpdate(gun, 1200)
    access, seeds = true, 100
    M.onUpdate(gun, 1200)
    near(meter.level, 0.5, "leaving range, losing access or refilling blocks cleaning")
    near(tractor.spec_AdvancedDamageSystem.radiatorClogging, 0.5, "tractor remains untouched")
    ADS_ServicePoints, remotePlayer.rootNode = previous, nil
end

-- Requests still pass through the existing carrier and vehicle validation.
local tool, spec = newTool(true, true, false)
local target = newVehicle()
local stranger = { getIsServer = function() return false end }
g_currentMission.connectionsToPlayer[stranger] = {}
request(tool, "use", target, stranger)
assert(not spec.serverUseActive and spec.serverTargetVehicle == nil, "another player cannot use this tool")
request(tool, "use", target)
target.forSale = true
M.onUpdate(tool, 1000)
assert(dirty == 0, "a target put up for sale cannot be cleaned")
request(tool, "use", target)
assert(spec.serverTargetVehicle == nil, "for-sale target refused")
request(tool, "use", {})
assert(spec.serverTargetVehicle == nil, "vehicle without ADS refused")
target.forSale, target.requiresBlowOut = false, false
request(tool, "use", target)
M.onUpdate(tool, 1000)
assert(dirty == 0, "vehicle capability remains authoritative")

-- Host and joined owner aim locally; only the host changes consumable state.
for _, isServer in ipairs({ true, false }) do
    tool, spec = newTool(isServer, true, true)
    target = newVehicle()
    hitVehicle, hitDistance = target, 0.8
    M.onUpdate(tool, 1000)
    assert(raycasts == 1 and not emitting and blowOutHit ~= nil)
    near(blowOutHit[3], -0.8, "owner dust follows current hit")
    near(target.spec_AdvancedDamageSystem.radiatorClogging, isServer and 0.5 - delta or 0.5,
        "only server cleans")
    if not isServer then
        assert(#sent == 1 and sent[1].state == "use" and sent[1].targetVehicle == target)
        M.onUpdate(tool, 1000)
        assert(#sent == 1, "unchanged target does not send every frame")
        hitVehicle = nil
        M.onUpdate(tool, 1000)
        assert(#sent == 2 and sent[2].targetVehicle == nil and not emitting and blowOutHit == nil, "aiming away clears target")
    end
end

-- Dust follows the contact coordinates independently of the stored hit distance.
for _, value in ipairs({ math.huge, -math.huge, 0 / 0, "invalid", false, 0, -1, 0.8 }) do
    tool, spec = newTool(false, true, true)
    hitVehicle, hitDistance = newVehicle(), 0.8
    overrideDistance, overrideValue = true, value ~= false and value or nil
    M.onUpdate(tool, 16)
    near(blowOutHit[3], -0.8, "dust uses contact coordinates even with a stale distance")
end

-- A removed filter is a part item rather than an ADS vehicle. Reuse the same
-- targeting and events, with fan dust at the contact point.
dofile("scripts/items/ADS_ConsumablePack.lua")
-- Hand-tool specializations can run outside the vehicle class environment.
-- The raycast object must expose its own API; a global class lookup is optional.
local toolEnvironment = setmetatable({adsHandTools = {}}, {__index = function(_, key)
    if key == "ADS_ConsumablePack" then return nil end
    return _G[key]
end})
setfenv(assert(loadfile("scripts/items/ADS_HandTools.lua")), toolEnvironment)()
M = toolEnvironment.adsHandTools
ADS_Canisters = {isParked = function(vehicle) return vehicle.parked == true end}
localPlayer.rootNode, remotePlayer.rootNode = 100, 101
local accessAllowed = true
g_currentMission.accessHandler = {canPlayerAccess = function(_, _, player)
    assert(player == localPlayer or player == remotePlayer)
    return accessAllowed
end}
local PART_SPEC = "spec_ADS.adsConsumablePack"
local dustHit
ADS_Consumables.updateAirFilterDustPresentation = function(_, _, demand, x, y, z, nx, ny, nz)
    dustHit = demand ~= nil and {demand, x, y, z, nx, ny, nz} or nil
    return dustHit
end
local function newFilter()
    nextNode = nextNode + 1
    local part = {
        isServer = true, uniqueId = "filter", distance = 1,
        rootNode = nextNode,
        -- Native Vehicle.getDistanceToNode returns infinity for a pallet.
        -- Only Enterable vehicles override it with an interaction distance.
        getDistanceToNode = function() return math.huge end,
        getFullName = function() return "Filter" end,
        getAirFilterCleaningState = ADS_ConsumablePack.getAirFilterCleaningState,
        cleanAirFilterServer = ADS_ConsumablePack.cleanAirFilterServer,
        raiseDirtyFlags = function() dirty = dirty + 1 end,
        [PART_SPEC] = {
            targetId = "airFilter", isPallet = false, remainingCount = 1, dirtyFlag = 2,
            state = {clogging = 0.7, permanentClogging = 0.3}
        }
    }
    positionedObjects[part.rootNode] = part
    return part
end

for _, mode in ipairs({{true, true}, {true, false}, {false, true}}) do
    local isServer, isLocal = mode[1], mode[2]
    tool, spec = newTool(isServer, true, isLocal)
    local part = newFilter()
    hitVehicle, hitDistance = part, 0.8
    if isServer and not isLocal then request(tool, "use", part) end
    M.onUpdate(tool, 1000)
    near(part[PART_SPEC].state.clogging, isServer and 0.65 or 0.7, "only server cleans loose filter")
    near(part[PART_SPEC].state.permanentClogging, 0.3, "permanent clogging never changes")
    assert(not emitting and dustHit ~= nil, "filter uses fan dust instead of the wheel particle system")
    near(dustHit[1], isServer and 0.35 or 0.4, "filter emission uses its fractional clogging range")
    near(dustHit[2], isLocal and 0 or part.distance, "dust uses the contact point or remote filter position")
    near(dustHit[6], isLocal and 0 or 1, "remote filter dust rises from its surface")
    if not isServer then
        assert(#sent == 1 and sent[1].targetVehicle == part, "client sends filter as cleaning target")
    else
        M.onUpdate(tool, 20000)
        near(part[PART_SPEC].state.clogging, 0.3, "cleaning stops at permanent floor")
        assert(dustHit == nil, "dust stops at permanent floor")
        local count = dirty
        M.onUpdate(tool, 1000)
        assert(dirty == count, "clean filter does not keep raising dirty flags")
    end
    if isLocal then
        hitVehicle = nil
    else
        request(tool, "use", nil)
    end
    M.onUpdate(tool, 1000)
    assert(dustHit == nil, "aiming away stops filter dust")
end

tool, spec = newTool(true, true, false)
local attachedFilter, carrier = newFilter(), newVehicle()
attachedFilter.getRootVehicle = function() return carrier end
request(tool, "use", attachedFilter)
assert(spec.serverTargetVehicle == attachedFilter, "filter target must not become its carrier")
M.onUpdate(tool, 1000)
near(attachedFilter[PART_SPEC].state.clogging, 0.65, "attached filter is cleaned as a part")
near(carrier.spec_AdvancedDamageSystem.radiatorClogging, 0.5, "filter cleaning does not clean its carrier")

tool, spec = newTool(true, true, false)
local part = newFilter()
request(tool, "use", part, stranger)
assert(spec.serverTargetVehicle == nil, "another player cannot request filter cleaning")
part.distance = 10
request(tool, "use", part)
assert(spec.serverTargetVehicle == nil, "distant filter refused")
part.distance, accessAllowed = 1, false
request(tool, "use", part)
assert(spec.serverTargetVehicle == nil, "filter without farm access refused")
accessAllowed = true
request(tool, "use", part)
accessAllowed = false
M.onUpdate(tool, 1000)
near(part[PART_SPEC].state.clogging, 0.7, "losing access during use stops cleaning")
assert(not emitting and spec.serverTargetVehicle == nil)
accessAllowed = true
request(tool, "use", part)
part.distance = 10
M.onUpdate(tool, 1000)
near(part[PART_SPEC].state.clogging, 0.7, "moving away during use stops cleaning")
assert(not emitting and spec.serverTargetVehicle == nil)
part.distance = 1
part.parked = true
request(tool, "use", part)
assert(spec.serverTargetVehicle == nil, "gripped proxy's parked part cannot be cleaned")
part.parked = false
part[PART_SPEC].isPallet = true
request(tool, "use", part)
assert(spec.serverTargetVehicle == nil, "a pallet cannot be cleaned as one filter")
part[PART_SPEC].isPallet = false
part[PART_SPEC].targetId = "battery"
request(tool, "use", part)
assert(spec.serverTargetVehicle == nil, "battery is not a filter-cleaning target")
part[PART_SPEC].targetId = "airFilter"
part.isServer = false
assert(not ADS_ConsumablePack.cleanAirFilterServer(part, 1000), "client cannot mutate filter state")
part.isServer = true
assert(not ADS_ConsumablePack.cleanAirFilterServer(part, -1000), "negative step cannot add pollution")
assert(not ADS_ConsumablePack.cleanAirFilterServer(part, 0), "zero step does not dirty the filter")

local coarse, fine = newFilter(), newFilter()
ADS_ConsumablePack.cleanAirFilterServer(coarse, 2000)
for _ = 1, 20 do ADS_ConsumablePack.cleanAirFilterServer(fine, 100) end
near(coarse[PART_SPEC].state.clogging, fine[PART_SPEC].state.clogging, "cleaning is time-step independent")

-- Native transfers must swap the stowed mesh and deployed hose on each client.
do
    local tool, spec = newTool(false, true, false)
    local holder = {
        parent = { components = {}, i3dMappings = { hoseStart = 30, stowedHose = 31 } },
        getHandTool = function(self) return self.stored end
    }
    tool.spec_tethered = { attachedHolder = holder }
    tool.getIsHeld = function() return holder.stored == nil end
    spec.airHoseEnd = 32
    I3DUtil = { indexToObject = function(_, id, mappings) return mappings[id] end }
    local shown, created, removed = true, 0, 0
    function setVisibility(node, visible)
        assert(node == 31)
        shown = visible
    end
    ADS_Cables = {
        KIND = { HOSE = 1 },
        createCable = function(params)
            assert(params.adaptive and params.kind == ADS_Cables.KIND.HOSE)
            assert(params.getFloorIgnoreObjects() == holder.parent)
            assert(params.getStart() ~= nil and params.getEnd() ~= nil)
            created = created + 1
            return {}
        end,
        deleteCable = function() removed = removed + 1 end
    }
    local motorStarts, motorStops = 0, 0
    ADS_Audio = {
        updateLoop = function(owner, id, options)
            assert(owner == holder.parent and id == "tool.airCompressor.motor" and options.loops == 0)
            motorStarts = motorStarts + 1
            return true
        end,
        resetLoop = function(owner, id)
            assert(owner == holder.parent and id == "tool.airCompressor.motor")
            motorStops = motorStops + 1
        end,
        releaseToolSamples = function() end
    }

    M.onUpdate(tool, 50)
    M.onUpdate(tool, 50)
    assert(not shown and created == 1, "held gun deploys a single hose")
    assert(motorStarts == 1 and motorStops == 0, "taking the gun starts the compressor at the cart")
    M.onUpdate(tool, ADS_Config.HAND_TOOLS.AIR_GUN.MOTOR_RUN_ON_MS)
    assert(motorStops == 1, "the charged reservoir goes quiet while idle")
    spec.activatePressed = true
    M.onUpdate(tool, 50)
    spec.activatePressed = false
    assert(motorStarts == 2, "blowing calls for another refill")
    M.setHolder(tool, function(self, target) target.stored = self end, holder)
    assert(shown and removed == 1, "return restores the stowed mesh")
    assert(motorStops == 2, "return switches off the compressor")
    holder.stored = nil
    M.onUpdate(tool, 50)
    assert(not shown and created == 2, "another take can deploy the hose again")
    M.onDelete(tool)
    assert(shown and removed == 2, "deletion releases the deployed hose")
    assert(motorStarts == 3 and motorStops == 3, "deletion stops the cart loop")
    ADS_Audio = nil
end

-- Only the carrier can trigger motor events, and clients follow the server.
do
    local server, serverSpec = newTool(true, false, false)
    local observer, observerSpec = newTool(false, true, false)
    serverSpec.airHoseEnd = 32
    local relayed, fromServer = 0, { getIsServer = function() return true end }
    g_server = { broadcastEvent = function(_, event, _, excluded, object)
        assert(excluded == connection and object == server)
        relayed = relayed + 1
        ADS_HandToolSyncEvent.new(observer, event.state):run(fromServer)
    end }
    request(server, "start")
    assert(observerSpec.airMotorRemoteActive and relayed == 1)
    request(server, "start")
    assert(relayed == 1, "an unchanged state does not retransmit")
    request(server, "stop")
    assert(not observerSpec.airMotorRemoteActive and relayed == 2)
    request(observer, "airMotorStart")
    assert(not observerSpec.airMotorRemoteActive, "a client cannot inject a motor notification")
    g_server = nil
end

-- Old inventory entries still resolve their store path, then leave the save.
do
    local tool = newTool(true, false, false)
    tool.configFileName = "/mod/objects/airBlower/airBlower.xml"
    tool.canBeSaved = true
    local queued = nil
    ADS_Canisters = { deleteProxyDeferred = function(item) queued = item end }
    M.onPostLoad(tool)
    assert(tool.canBeSaved == false and queued == tool, "retired tool is discarded after loading")
end

print("Air blower network, loose-filter cleaning and compressor hose checks passed")
