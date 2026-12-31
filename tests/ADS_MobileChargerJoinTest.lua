-- A remote player joins after the clamps have been parked at the charger.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_MobileCharger.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")
local M, C, key = adsHandTools, ADS_MobileCharger, "spec_ADS_TEST.adsHandTools"
local objects, visible = {}, {}
streamWriteBool = function(stream, value) stream[#stream + 1] = value; return value end
streamReadBool = function(stream) return table.remove(stream, 1) end
streamWriteString, streamReadString = streamWriteBool, streamReadBool
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_JumperCablesEvent.lua")
NetworkUtil = {
    writeNodeObject = function(stream, object) stream[#stream + 1] = object and object.id or 0 end,
    readNodeObjectId = function(stream) return table.remove(stream, 1) end,
    readNodeObject = function(stream) return objects[table.remove(stream, 1)] end,
    getObject = function(id) return objects[id] end
}
local serverConnection = {getIsServer = function() return true end}
local function receive(tool, state, target, a, b)
    local stream = {}
    objects[1] = tool
    tool.getIsSynchronized = function() return true end
    tool.applyJumperCablesState = M.applyJumperCablesState
    ADS_JumperCablesEvent.new({id = 1}, state, target, a, b):writeStream(stream, serverConnection)
    assert(#stream == 5 and stream[1] == 1 and stream[2] == state)
    ADS_JumperCablesEvent.emptyNew():readStream(stream, serverConnection)
    assert(#stream == 0)
end
math.clamp = function(v, low, high) return math.max(low, math.min(v, high)) end
ADS_Canisters = {QUALITY_BY_FILL_UNIT_CONFIG = {}}
setVisibility = function(node, value) visible[node] = value end
entityExists = function() return true end
getWorldTranslation = function() return 0, 0, 0 end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
local function no() return false end
local player = {rootNode = 1, isControlled = true, getIsInVehicle = no,
    getAreHandsHoldingObject = no, getIsHoldingHandTool = no,
    targeter = {getClosestTargetedNodeFromType = function() return 2 end}}
local function wake(self) self.wakes = self.wakes + 1 end

local function join(kind, connected)
    local skid = kind == "station"
    local path = "objects/mobileCharger/" .. (skid and "chargerJumperCablesSkid.xml" or "chargerJumperCables.xml")
    local server = {isServer = true, configFileName = path}
    M.onPostLoad(server)
    if connected then server[key].connectedVehicleA = {id = 42} end
    local stream = {}
    M.onWriteStream(server, stream)
    assert(#stream == (connected and 3 or 2), "grease flag, one charger flag and only the connected target ID")

    local source = {typeName = "ADS_TEST." .. kind, isClient = true, wakes = 0, raiseActive = wake}
    local holder = {parent = source}
    local tool = {isClient = true, configFileName = path, spec_tethered = {attachedHolder = holder},
        wakes = 0, raiseActive = wake}
    holder.getHandTool = function() return tool end
    holder.getSpawnedHandTool = holder.getHandTool
    if skid then
        source["spec_ADS_TEST.adsFieldServiceSkid"] = {toolHolders = {[7] = holder}}
    else
        source["spec_ADS_TEST.adsMobileCharger"] = {}
        source.spec_handToolHolders = {handToolHolders = {holder}}
    end
    M.onPostLoad(tool)
    M.onReadStream(tool, stream)
    assert(#stream == 0 and tool.wakes == (connected and 1 or 0))
    return tool, source
end

for _, kind in ipairs({"adsPortableCharger", "adsPushableMobileCharger", "station"}) do
    local idle, source = join(kind, false)
    assert(not C.getIsConnected(source) and idle[key].pendingJumperVehicleAId == nil)
    objects[42] = nil
    local initial, initiallyConnected = join(kind, true)
    M.onUpdate(initial, 16)
    objects[42] = {id = 42}
    M.onUpdate(initial, 16)
    assert(initial[key].connectedVehicleA == objects[42] and C.getIsConnected(initiallyConnected),
        "the initial stream also works without a live message")
    receive(initial, "jumperStored", nil)
    for _, loose in ipairs({false, true}) do
        local target = {id = 42, rootNode = 2, getDistanceToNode = function() return 1 end,
            getIsSynchronized = function(self) return self.ready == true end}
        if loose then
            target["spec_ADS_TEST.adsConsumablePack"] = {targetId = "battery", grades = {{chargerClamps = 3}}}
        end
        g_currentMission = {getNodeObject = function() return target end,
            accessHandler = {canPlayerAccess = function(_, _, who) return who == player end}}
        objects[42], visible[3] = nil, false
        local tool, charger = join(kind, true)
        M.onUpdate(tool, 16)
        assert(tool.wakes == 2 and not C.getIsConnected(charger) and C.getDisconnectTarget(player) == nil)
        receive(tool, "jumperConnected", target, target)
        assert(tool[key].pendingJumperVehicleAId == 42, "a live event must retain the missing target ID")
        objects[42] = target
        receive(tool, "jumperSync", nil, target)
        assert(tool[key].connectedVehicleA == nil and not visible[3], "a registered battery may still lack clamp nodes")
        local wakes, sourceWakes = tool.wakes, charger.wakes
        M.onUpdate(tool, 16)
        assert(tool.wakes == wakes + 1 and not visible[3] and charger.wakes == sourceWakes, "wait for the target's own stream")
        target.ready = true
        M.onUpdate(tool, 16)
        local found, vehicle = C.getDisconnectTarget(player)
        assert(found == tool and vehicle == target and C.getIsConnected(charger))
        assert(visible[3] == loose and (not loose or ADS_ConsumablePack.getChargerSource(target) == charger))
        M.onUpdate(tool, 16)
        assert(charger.wakes == sourceWakes + 1 and tool.wakes == wakes + 1, "wake the sleeping source once when the target resolves")
        receive(tool, "jumperDisconnected", target)
        assert(not visible[3] and not C.getIsConnected(charger) and C.getDisconnectTarget(player) == nil)
    end

    -- A live disconnect supersedes the initial state even while the target is missing.
    local target = objects[42]
    objects[42] = nil
    local tool, charger = join(kind, true)
    M.onUpdate(tool, 16)
    receive(tool, "jumperConnected", target, target)
    receive(tool, "jumperAutoDisconnected", target)
    objects[42] = target
    M.onUpdate(tool, 16)
    assert(not C.getIsConnected(charger) and not visible[3] and C.getDisconnectTarget(player) == nil)
    assert(tool[key].pendingJumperVehicleAId == nil, "zero cancels unresolved endpoints")

    -- A new target can replace a pending one or an already visible one.
    objects[42], objects[43] = nil, nil
    tool, charger = join(kind, true)
    local other = {id = 43, getIsSynchronized = function() return true end}
    receive(tool, "jumperConnected", other, other)
    objects[42] = target
    M.onUpdate(tool, 16)
    assert(tool[key].pendingJumperVehicleAId == 43 and not C.getIsConnected(charger))
    objects[43] = other
    M.onUpdate(tool, 16)
    assert(tool[key].connectedVehicleA == other and not visible[3])
    receive(tool, "jumperConnected", target, target)
    assert(tool[key].connectedVehicleA == target and visible[3], "available targets apply without a tick")
    objects[43] = nil
    receive(tool, "jumperConnected", other, other)
    assert(not visible[3] and C.getDisconnectTarget(player) == nil, "release the old battery while waiting")
    receive(tool, "jumperStored", nil)
    objects[43] = other
    M.onUpdate(tool, 16)
    assert(not C.getIsConnected(charger) and tool[key].pendingJumperVehicleAId == nil)
end

-- A live connection may be the first message after an idle snapshot.
local tool, charger = join("adsPortableCharger", false)
local a, b = {id = 51}, {id = 52}
receive(tool, "jumperConnected", a, a)
assert(tool.wakes == 1 and tool[key].pendingJumperVehicleAId == 51)
objects[51] = a
M.onUpdate(tool, 16)
assert(C.getIsConnected(charger) and tool[key].connectedVehicleA == a)
receive(tool, "jumperDisconnected", a)

-- Ordinary jump leads share the event. Keep the loaded end in either order,
-- and consume one request only, even when the second end arrives later.
local pair = {toolKind = "jumperCables", isPhysicalJumperCables = true, pendingJumperRequests = 1,
    leftPairNode = 4, rightPairNode = 5, stowedLeads = 6}
tool = {isClient = true, [key] = pair, wakes = 0, raiseActive = wake}
receive(tool, "jumperConnected", b, a, b)
assert(pair.connectedVehicleA == a and pair.pendingJumperVehicleBId == 52)
assert(visible[4] == false and visible[5] == false and visible[6] == false)
assert(pair.pendingJumperRequests == 0 and M.shouldDeferJumperRelease(tool))
objects[52], pair.pendingJumperRequests = b, 1
M.onUpdate(tool, 16)
assert(pair.connectedVehicleA == a and pair.connectedVehicleB == b and pair.pendingJumperRequests == 1)
objects[51] = nil
receive(tool, "jumperConnected", a, a, b)
assert(pair.connectedVehicleB == b and pair.pendingJumperVehicleAId == 51)
receive(tool, "jumperDisconnected", a, nil, b)
objects[51] = a
M.onUpdate(tool, 16)
assert(pair.connectedVehicleA == nil and pair.connectedVehicleB == b and not M.shouldDeferJumperRelease(tool))
assert(visible[4] and not visible[5] and not visible[6])
print("ADS_MobileChargerJoinTest: PASS")
