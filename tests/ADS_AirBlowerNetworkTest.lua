-- Air blower requests clean the carrier's target on listen/dedicated servers;
-- dust uses only a current finite raycast distance, and stop/no-hit clears use.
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
local poses, emitting, sent = {}, false, {}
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
        M.handToolRaycastCallback(tool, 10, 0, 0, 0, hitDistance, 0, 0, 1)
        if overrideDistance then
            tool["spec_ADS.adsHandTools"].raycastVehicleDistance = overrideValue
        end
    end
end
ParticleUtil = {
    setEmittingState = function(_, value) emitting = value end,
    setEmitCountScale = function() end,
    setParticleLifespan = function() end
}
g_client = { getServerConnection = function()
    return { sendEvent = function(_, event) sent[#sent + 1] = event end }
end }

local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-9, message)
end
local function newVehicle()
    return {
        isServer = true, uniqueId = "target", requiresBlowOut = true,
        spec_AdvancedDamageSystem = { radiatorClogging = 0.5, airIntakeClogging = 0.4 },
        cleanRadiatorAndAirIntake = ADS_Consumables.cleanRadiatorAndAirIntake,
        getFullName = function() return "Target" end
    }
end
local function newTool(isServer, isClient, isLocal)
    dirty, raycasts, emitting, sent = 0, 0, false, {}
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
        near(poses[2][3], spec.dustEmitterBaseZ, "remote dust stays at nozzle")
        assert(emitting)
    end

    request(tool, "use", nil)
    M.onUpdate(tool, 1000)
    assert(spec.serverTargetVehicle == nil and dirty == 1 and raycasts == 0 and not emitting,
        "no target stops cleaning without falling back to the server pose")
    request(tool, "use", decoy)
    M.onUpdate(tool, 1000)
    near(decoy.spec_AdvancedDamageSystem.radiatorClogging, 0.5 - delta, "new target cleaned")
    request(tool, "stop")
    M.onUpdate(tool, 1000)
    assert(not spec.serverUseActive and spec.serverTargetVehicle == nil and dirty == 2 and not emitting,
        "release stops cleaning and dust")
end
g_localPlayer = localPlayer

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
    assert(raycasts == 1 and emitting)
    near(poses[2][3], -0.8, "owner dust follows current hit")
    near(target.spec_AdvancedDamageSystem.radiatorClogging, isServer and 0.5 - delta or 0.5,
        "only server cleans")
    if not isServer then
        assert(#sent == 1 and sent[1].state == "use" and sent[1].targetVehicle == target)
        M.onUpdate(tool, 1000)
        assert(#sent == 1, "unchanged target does not send every frame")
        hitVehicle = nil
        M.onUpdate(tool, 1000)
        assert(#sent == 2 and sent[2].targetVehicle == nil and not emitting, "aiming away clears target")
    end
end

-- Bad hit distances never reach the engine; absent data resets to the saved
-- nozzle position, while finite near hits retain the minimum offset.
for _, value in ipairs({ math.huge, -math.huge, 0 / 0, "invalid", false, 0, -1, 0.8 }) do
    tool, spec = newTool(false, true, true)
    hitVehicle, hitDistance = newVehicle(), 0.8
    overrideDistance, overrideValue = true, value ~= false and value or nil
    M.onUpdate(tool, 16)
    local expected = type(value) == "number" and value == value
        and value ~= math.huge and value ~= -math.huge and -math.max(value, 0.1)
        or spec.dustEmitterBaseZ
    near(poses[2][3], expected, "safe dust distance")
end

-- A removed filter is a part item rather than an ADS vehicle. Reuse the same
-- targeting/event/particle path and validate its carrier's reach and access.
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
    assert(emitting, "filter emits the existing cleaning dust")
    near(poses[2][3], isLocal and -0.8 or spec.dustEmitterBaseZ, "filter shares safe dust positioning")
    if not isServer then
        assert(#sent == 1 and sent[1].targetVehicle == part, "client sends filter as cleaning target")
    else
        M.onUpdate(tool, 20000)
        near(part[PART_SPEC].state.clogging, 0.3, "cleaning stops at permanent floor")
        assert(not emitting, "dust stops at permanent floor")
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
    assert(not emitting, "aiming away stops filter dust")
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

print("Air blower network and loose-filter cleaning regression checks passed")
