-- ==========================================================
--                  INVENTORY ACTION EVENT
-- ==========================================================
-- Client -> server request from the in-game inventory tab to teleport a
-- lost ground tool to the requesting player or sell an ADS inventory item.

ADS_InventoryActionEvent = {}

local M = ADS_InventoryActionEvent
local eventMt = Class(M, Event)

InitEventClass(M, "ADS_InventoryActionEvent")

M.ACTION = {
    TELEPORT = 1,
    SELL = 2
}

local ACTION_NUM_BITS = 2

local function resolveConnectionPlayer(connection)
    local mission = g_currentMission
    if mission == nil or connection == nil then
        return nil
    end
    if mission.connectionsToPlayer ~= nil and mission.connectionsToPlayer[connection] ~= nil then
        return mission.connectionsToPlayer[connection]
    end
    if mission.playerSystem ~= nil and mission.playerSystem.getPlayerByConnection ~= nil then
        return mission.playerSystem:getPlayerByConnection(connection)
    end
    return nil
end

function M.emptyNew()
    return Event.new(eventMt)
end

function M.new(action, object)
    local self = M.emptyNew()
    self.action = action
    self.object = object
    return self
end

function M:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.action or M.ACTION.TELEPORT, ACTION_NUM_BITS)
    NetworkUtil.writeNodeObject(streamId, self.object)
end

function M:readStream(streamId, connection)
    self.action = streamReadUIntN(streamId, ACTION_NUM_BITS)
    self.object = NetworkUtil.readNodeObject(streamId)
    self:run(connection)
end

function M:run(connection)
    if connection == nil or connection:getIsServer() or ADS_Inventory == nil then
        return
    end

    local object = self.object
    if object == nil or object.isDeleted or (object.getIsSynchronized ~= nil and not object:getIsSynchronized()) then
        return
    end

    local player = resolveConnectionPlayer(connection)
    local user, userId = nil, nil
    if ADS_Utils ~= nil and ADS_Utils.getConnectionUser ~= nil then
        user, userId = ADS_Utils.getConnectionUser(connection)
    end
    local farmId = player ~= nil and (player.farmId or (player.getFarmId ~= nil and player:getFarmId() or nil)) or nil
    if (farmId == nil or farmId == 0) and userId ~= nil and g_farmManager ~= nil then
        local farm = g_farmManager:getFarmByUserId(userId)
        farmId = farm ~= nil and farm.farmId or farmId
    end
    if farmId == nil or farmId == 0 then
        return
    end

    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    if access ~= nil and player ~= nil and access.canPlayerAccess ~= nil
        and access:canPlayerAccess(object, player) == false then
        return
    end

    if self.action == M.ACTION.TELEPORT then
        if player ~= nil then
            ADS_Inventory.teleportToPlayerServer(object, player)
        end
    elseif self.action == M.ACTION.SELL then
        local isMasterUser = user ~= nil and user.getIsMasterUser ~= nil and user:getIsMasterUser() or false
        ADS_Inventory.sellItemServer(object, farmId, userId, isMasterUser)
    end
end

function M.send(action, object)
    if ADS_Inventory == nil or object == nil or object.isDeleted then
        return false
    end

    if g_server ~= nil then
        local mission = g_currentMission
        local player = g_localPlayer
        local farmId = mission ~= nil and mission:getFarmId() or (player ~= nil and player.farmId or nil)
        if action == M.ACTION.TELEPORT then
            return ADS_Inventory.teleportToPlayerServer(object, player)
        elseif action == M.ACTION.SELL then
            local userId = mission ~= nil and mission.playerUserId or nil
            local isMasterUser = mission ~= nil and mission.isMasterUser == true
            return ADS_Inventory.sellItemServer(object, farmId, userId, isMasterUser)
        end
        return false
    end

    if g_client == nil or g_client:getServerConnection() == nil then
        return false
    end
    g_client:getServerConnection():sendEvent(M.new(action, object))
    return true
end
