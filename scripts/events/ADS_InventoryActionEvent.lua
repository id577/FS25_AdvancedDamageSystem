-- ==========================================================
--                  INVENTORY ACTION EVENT
-- ==========================================================
-- Teleport a lost tool or request/confirm an inventory sale or handover.
-- Only the server issues quotes. The client echoes the displayed snapshot
-- and receives a new offer if the operation, amount or contents changed.

ADS_InventoryActionEvent = {}

local M = ADS_InventoryActionEvent
local eventMt = Class(M, Event)

InitEventClass(M, "ADS_InventoryActionEvent")

M.ACTION = {
    QUOTED_SALE = 0,
    TELEPORT = 1,
    -- Older messages carry only a node. Keep their layout and reject them.
    SELL = 2,
    HAND_OVER_WASTE = 3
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

function M.new(action, object, requestId, signature, offer)
    local self = M.emptyNew()
    self.action = action
    self.object = object
    self.requestId = requestId
    self.signature = signature
    self.offer = offer
    return self
end

function M:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.action, ACTION_NUM_BITS)
    NetworkUtil.writeNodeObject(streamId, self.object)
    if self.action == M.ACTION.QUOTED_SALE then
        streamWriteUIntN(streamId, self.requestId, 16)
        streamWriteString(streamId, self.signature or "")
        if not connection:getIsServer() then
            streamWriteInt32(streamId, self.offer.payout)
            streamWriteBool(streamId, self.offer.wasteOnly)
            streamWriteString(streamId, self.offer.drumLabel or "")
            if self.offer.drumLabel ~= nil then streamWriteFloat32(streamId, self.offer.liters) end
        end
    end
end

function M:readStream(streamId, connection)
    self.action = streamReadUIntN(streamId, ACTION_NUM_BITS)
    self.object = NetworkUtil.readNodeObject(streamId)
    if self.action == M.ACTION.QUOTED_SALE then
        self.requestId = streamReadUIntN(streamId, 16)
        self.signature = streamReadString(streamId)
        if connection:getIsServer() then
            self.offer = {signature = self.signature, payout = streamReadInt32(streamId), wasteOnly = streamReadBool(streamId)}
            local drumLabel = streamReadString(streamId)
            if drumLabel ~= nil and drumLabel ~= "" then
                self.offer.drumLabel = drumLabel
                self.offer.liters = streamReadFloat32(streamId)
            end
        end
    end
    self:run(connection)
end

function M:run(connection)
    if connection == nil or ADS_Inventory == nil then
        return
    end

    local object = self.object
    if object == nil or object.isDeleted or (object.getIsSynchronized ~= nil and not object:getIsSynchronized()) then
        return
    end
    if connection:getIsServer() then
        if self.offer ~= nil and ADS_InventoryPage ~= nil then
            ADS_InventoryPage.onSaleQuote(self.requestId, object, self.offer)
        end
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
        ADS_Inventory.resetToolToStoreServer(object, farmId)
    elseif self.action == M.ACTION.QUOTED_SALE then
        local isMasterUser = user ~= nil and user.getIsMasterUser ~= nil and user:getIsMasterUser() or false
        local _, offer = ADS_Inventory.sellItemServer(object, farmId, userId, isMasterUser, self.signature, player)
        if offer ~= nil then
            connection:sendEvent(M.new(self.action, object, self.requestId, offer.signature, offer))
        end
    end
end

function M.send(action, object, requestId, signature)
    if ADS_Inventory == nil or object == nil or object.isDeleted
        or (action ~= M.ACTION.TELEPORT and action ~= M.ACTION.QUOTED_SALE) then
        return false
    end

    if g_server ~= nil then
        local mission = g_currentMission
        local player = g_localPlayer
        local farmId = mission ~= nil and mission:getFarmId() or (player ~= nil and player.farmId or nil)
        if action == M.ACTION.TELEPORT then
            return ADS_Inventory.resetToolToStoreServer(object, farmId)
        elseif action == M.ACTION.QUOTED_SALE then
            local userId = mission ~= nil and mission.playerUserId or nil
            local isMasterUser = mission ~= nil and mission.isMasterUser == true
            return ADS_Inventory.sellItemServer(object, farmId, userId, isMasterUser, signature, player)
        end
        return false
    end

    if g_client == nil or g_client:getServerConnection() == nil then
        return false
    end
    g_client:getServerConnection():sendEvent(M.new(action, object, requestId, signature))
    return true
end
