-- A reset request identifies the thermometer. The server uses its own
-- temperature and the placeable's usual synchronization carries the result.
-- The confirmation is a one-shot so every accepted press can play its click.
ADS_ThermometerResetEvent = ADS_ThermometerResetEvent or {}
local M = ADS_ThermometerResetEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_ThermometerResetEvent")

local function getResetNode(placeable)
    if ADS_Thermometer == nil or placeable == nil or not ADS_Thermometer.instances[placeable]
        or placeable.isDeleted or placeable.isDeleting or placeable.markedForDeletion
        or placeable.rootNode == nil or placeable.rootNode == 0 or not placeable:getIsSynchronized() then return end
    local state = placeable.adsThermometer
    if state ~= nil and state.reset ~= 0 then return state.reset end
end

function M.getControlKey(placeable, player, includePreview)
    local node = getResetNode(placeable)
    if node == nil or placeable.adsThermometer.current == nil
        or not ADS_PowerOutlet.isInReach(placeable, player, node, ADS_Config.ROOM_PROBE.HEAT.REACH_M)
        or player:getHeldHandTool() ~= nil or player:getAreHandsHoldingObject()
        or ADS_PowerOutlet.getHeldOutlet(player) ~= nil
        or (ADS_MainsCord ~= nil and ADS_MainsCord.getHeld(player) ~= nil) then return end
    -- Wall mounting aligns local +Z with the front of the thermometer.
    local _, _, side = worldToLocal(placeable.rootNode, getWorldTranslation(player.rootNode))
    if side <= 0 then return nil, includePreview and node or nil end
    return "ads_thermometer_reset", node
end

local function playResetClick(placeable, node)
    if placeable.isClient and not ADS_Utils.isHeadlessServer() then
        ADS_Audio.playAt("world.button.press", node)
    end
end

local function requestServer(placeable, player)
    if placeable == nil or not placeable.isServer then return false end
    local key, node = M.getControlKey(placeable, player)
    if key == nil or not ADS_Thermometer.reset(placeable) then return false end

    playResetClick(placeable, node)
    local info = g_currentMission and g_currentMission.missionDynamicInfo
    if g_server ~= nil and info ~= nil and info.isMultiplayer then
        local event = M.emptyNew()
        event.placeable = placeable
        g_server:broadcastEvent(event, false, nil, placeable)
    end
    return true
end

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.placeable)
end

function M:readStream(streamId, connection)
    local placeable = NetworkUtil.readNodeObject(streamId)
    if g_currentMission == nil then return end
    if connection:getIsServer() then
        local node = getResetNode(placeable)
        if node ~= nil and not placeable.isServer then playResetClick(placeable, node) end
        return
    end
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
