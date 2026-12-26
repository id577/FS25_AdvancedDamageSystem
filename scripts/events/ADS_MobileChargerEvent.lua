-- Client request for the mains cord of a workshop appliance
-- (ADS_MainsCord).
-- The server takes the player from the connection and validates everything.

ADS_MobileChargerEvent = ADS_MobileChargerEvent or {}
local M = ADS_MobileChargerEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_MobileChargerEvent")

local ACTIONS = {"take", "store", "plug", "unplug"}
local ACTION_IDS = {take = 0, store = 1, plug = 2, unplug = 3}

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.appliance)
    streamWriteUIntN(streamId, ACTION_IDS[self.action], 2)
    if streamWriteBool(streamId, self.outlet ~= nil) then
        ADS_PowerOutlet.writeSocketReference(streamId, self.outlet)
    end
end

function M:readStream(streamId, connection)
    local appliance = NetworkUtil.readNodeObject(streamId)
    local action = ACTIONS[streamReadUIntN(streamId, 2) + 1]
    local outlet
    if streamReadBool(streamId) then
        outlet = ADS_PowerOutlet.readSocketReference(streamId)
        if outlet == nil then return end
    end
    if connection:getIsServer() or ADS_MainsCord == nil or g_currentMission == nil then return end
    local players = g_currentMission.playerSystem
    local player = players ~= nil and players:getPlayerByConnection(connection) or nil
    ADS_MainsCord.requestServer(appliance, player, action, outlet)
end

function M.sendRequest(appliance, action, outlet)
    local event = M.emptyNew()
    event.appliance, event.action, event.outlet = appliance, action, outlet
    g_client:getServerConnection():sendEvent(event)
end
