-- A reset request identifies the thermometer. The server uses its own
-- temperature and the placeable's usual synchronization carries the result.
ADS_ThermometerResetEvent = ADS_ThermometerResetEvent or {}
local M = ADS_ThermometerResetEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_ThermometerResetEvent")

function M.getControlKey(placeable, player)
    if ADS_Thermometer == nil or placeable == nil or not ADS_Thermometer.instances[placeable]
        or placeable.isDeleted or placeable.isDeleting or placeable.markedForDeletion
        or placeable.rootNode == nil or placeable.rootNode == 0 then return end
    local state = placeable.adsThermometer
    local node = state ~= nil and state.reset or nil
    if node == nil or node == 0 or state.current == nil or not placeable:getIsSynchronized()
        or not ADS_PowerOutlet.isInReach(placeable, player, node, ADS_Config.ROOM_PROBE.HEAT.REACH_M)
        or player:getHeldHandTool() ~= nil or player:getAreHandsHoldingObject()
        or ADS_PowerOutlet.getHeldOutlet(player) ~= nil
        or (ADS_MainsCord ~= nil and ADS_MainsCord.getHeld(player) ~= nil) then return end
    -- Wall mounting aligns local +Z with the front of the thermometer.
    local _, _, side = worldToLocal(placeable.rootNode, getWorldTranslation(player.rootNode))
    if side <= 0 then return end
    return "ads_thermometer_reset", node
end

local function requestServer(placeable, player)
    if placeable == nil or not placeable.isServer or M.getControlKey(placeable, player) == nil then return false end
    return ADS_Thermometer.reset(placeable)
end

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.placeable)
end

function M:readStream(streamId, connection)
    local placeable = NetworkUtil.readNodeObject(streamId)
    if connection:getIsServer() or g_currentMission == nil then return end
    local players = g_currentMission.playerSystem
    local player = players ~= nil and players:getPlayerByConnection(connection) or nil
    requestServer(placeable, player)
end

function M.request(placeable, player)
    if placeable == nil then return false end
    if placeable.isServer then return requestServer(placeable, player) end
    if M.getControlKey(placeable, player) == nil then return false end
    local event = M.emptyNew()
    event.placeable = placeable
    g_client:getServerConnection():sendEvent(event)
    return true
end
