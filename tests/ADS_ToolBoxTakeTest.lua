-- Send real take events after another player has emptied or refilled the slot.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
local function no() return false end
local function yes() return true end
Class = function(t) return {__index = t} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("scripts/items/ADS_ToolCase.lua")
dofile("scripts/events/ADS_VehicleToolBoxEvent.lua")
dofile("scripts/events/ADS_ToolCaseEvent.lua")
local Box, Case = ADS_VehicleToolBox, ADS_ToolCase
local function push(s, value) s[#s + 1] = value; return value end
local function pop(s) assert(#s > 0); return table.remove(s, 1) end
streamWriteUIntN, streamWriteUInt8, streamWriteUInt16, streamWriteBool = push, push, push, push
streamReadUIntN, streamReadUInt8, streamReadUInt16, streamReadBool = pop, pop, pop, pop
local objects = {}
NetworkUtil = {
    getObjectId = function(v) return v.id end, getObject = function(id) return objects[id] end,
    writeNodeObject = function(s, v) push(s, v.id) end, readNodeObject = function(s) return objects[pop(s)] end,
    writeNodeObjectId = push, readNodeObjectId = pop
}
local sent, reply, broadcasts, refreshes, grips = nil, nil, 0, 0, 0
local server = {broadcastEvent = function() broadcasts = broadcasts + 1 end}
local remote = {getIsServer = no, sendEvent = function(_, event) assert(reply == nil); reply = event end}
local host = {getIsServer = yes, sendEvent = function(_, event) sent = event end}
g_client = {getServerConnection = function() return host end}
local player = {rootNode = 1, farmId = 1, getIsInVehicle = no, getHeldHandTool = function() return nil end,
    getAreHandsHoldingObject = no}
local other = setmetatable({}, {__index = player})
g_currentMission = {connectionsToPlayer = {[remote] = player},
    showBlinkingWarning = function(_, key) assert(key == "ads_vehicle_toolbox_slot_changed") end}
g_i18n = {getText = function(_, k) return k end}
getWorldTranslation = function() return 0, 0, 0 end
worldToLocal = getWorldTranslation
ADS_Workshop = {canUseServiceTools = yes}
ADS_Utils.getDistanceToVehicleBounds = function() return 0 end
ADS_Canisters = {
    isParked = function(item) return item.stored end, isStored = function(item) return item.stored end,
    parkStoredServer = function(item) item.stored = true end,
    canTakeIntoHands = yes, isGrippable = yes,
    gripStoredServer = function(_, item) grips = grips + 1; item.stored = false; return true end
}
local function deliver(class, event, writer, reader)
    local stream = {}
    event:writeStream(stream, writer)
    class.emptyNew():readStream(stream, reader)
    assert(#stream == 0, "the receiver consumes the entire request or response")
end

for _, isCase in ipairs({false, true}) do
    local container = {id = 10, rootNode = 10, isServer = true, isAddedToPhysics = true,
        spec_AdvancedDamageSystem = {}, spec_motorized = {}, getIsADSExcluded = no,
        getOwnerFarmId = function() return 1 end, getIsSynchronized = yes}
    if isCase then container["spec_ADS_TEST.adsToolCase"] = {open = true, progress = 1, guns = {}} end
    local class = isCase and ADS_ToolCaseEvent or ADS_VehicleToolBoxEvent
    local api = isCase and Case or Box
    local original, replacement = {id = 143}, {id = 144}
    objects = {[10] = container, [143] = original, [144] = replacement}
    ADS_ServicePointHud = {onToolBoxSlotChanged = function(target)
        assert(target == container)
        refreshes = refreshes + 1
    end}
    g_server, g_localPlayer = server, player
    assert(Box.storeItemServer(container, 1, original))
    g_server = nil
    -- Different Lua instances on the two peers, matched by network ID.
    assert(api.request(container, 1, {id = original.id}))
    local delayed = sent
    g_server = server
    assert(api.requestServer(container, other, 1, nil, original))
    local function reject(expected)
        local before, count, previous = broadcasts, grips, refreshes
        deliver(class, delayed, host, remote)
        assert(broadcasts == before and grips == count and Box.getSlotItem(container, 1) == expected)
        assert(reply.eventType == ADS_VehicleToolBoxEvent.TYPE.SLOT_CHANGED)
        g_server = nil
        deliver(ADS_VehicleToolBoxEvent, reply, remote, host)
        assert(refreshes == previous + 1 and Box.getSlotItem(container, 1) == expected)
        reply, g_server = nil, server
    end
    reject(nil) -- two players tried to take the same item
    assert(Box.storeItemServer(container, 1, replacement))
    reject(replacement)
    objects[143] = nil
    reject(replacement) -- unresolved object on the server must not turn into a slot-only take
    assert(not api.request(container, 1, original) and Box.getSlotItem(container, 1) == replacement)
    assert(replacement.stored and Box.getStoredContainer(replacement) == container)
    g_server = nil
    assert(api.request(container, 1, {id = replacement.id}))
    g_server = server
    local before = grips
    deliver(class, sent, host, remote)
    assert(grips == before + 1 and Box.getSlotItem(container, 1) == nil and reply == nil)
end

-- A remote client must forget the old slots before a network ID is reused.
g_server = nil
local trafficVehicle = {id = 77}
Box.applyNetworkState(77, 1, {143})
assert(Box.isSlotOccupied(trafficVehicle, 1))
Box.onVehicleDelete(trafficVehicle)
assert(not Box.isSlotOccupied(trafficVehicle, 1))

-- Traffic mods can delete vehicles after both network endpoints have gone.
g_client = nil
NetworkUtil.getObjectId = function() error("network lookup during map teardown") end
Box.onVehicleDelete(trafficVehicle)
Box.reset()
Box.onVehicleDelete(trafficVehicle)
print("ADS_ToolBoxTakeTest: PASS")
