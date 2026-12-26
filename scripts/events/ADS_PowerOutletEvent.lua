ADS_PowerOutletEvent = ADS_PowerOutletEvent or {}
local M = ADS_PowerOutletEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_PowerOutletEvent")

local ACTIONS = {"take", "connect", "return", "disconnect"}
local ACTION_IDS = {take = 0, connect = 1, ["return"] = 2, disconnect = 3}

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    ADS_PowerOutlet.writeSocketReference(streamId, self.placeable)
    streamWriteUIntN(streamId, ACTION_IDS[self.action], 2)
    if self.action == "connect" or self.action == "disconnect" then
        if streamWriteBool(streamId, self.vehicle ~= nil) then
            NetworkUtil.writeNodeObject(streamId, self.vehicle)
        end
    end
end

function M:readStream(streamId, connection)
    local placeable = ADS_PowerOutlet.readSocketReference(streamId)
    local action = ACTIONS[streamReadUIntN(streamId, 2) + 1]
    local vehicle
    if (action == "connect" or action == "disconnect") and streamReadBool(streamId) then
        vehicle = NetworkUtil.readNodeObject(streamId)
        if vehicle == nil then return end
    end
    -- Older outlet-end requests carry no vehicle. A disconnect must name
    -- the endpoint that was connected when the player selected the lead.
    if action == "disconnect" and vehicle == nil then return end
    if connection:getIsServer() or ADS_PowerOutlet == nil or g_currentMission == nil then return end
    local players = g_currentMission.playerSystem
    local player = players ~= nil and players:getPlayerByConnection(connection) or nil
    ADS_PowerOutlet.requestServer(placeable, player, action, vehicle)
end

function M.sendRequest(placeable, action, vehicle)
    local event = M.emptyNew()
    event.placeable, event.action, event.vehicle = placeable, action, vehicle
    g_client:getServerConnection():sendEvent(event)
end
