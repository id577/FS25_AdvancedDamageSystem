ADS_OilDrainCartEvent = ADS_OilDrainCartEvent or {}
local M = ADS_OilDrainCartEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_OilDrainCartEvent")

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.cart)
    streamWriteBool(streamId, self.retract)
end

function M:readStream(streamId, connection)
    local cart = NetworkUtil.readNodeObject(streamId)
    local retract = streamReadBool(streamId)
    if not connection:getIsServer() and cart ~= nil and cart.getIsSynchronized ~= nil and cart:getIsSynchronized() then
        ADS_OilDrainCart.requestServer(cart, g_currentMission.connectionsToPlayer[connection], retract)
    end
end

function M.sendRequest(cart, retract)
    local event = M.emptyNew()
    event.cart, event.retract = cart, retract
    g_client:getServerConnection():sendEvent(event)
end

-- The server transfers the native tethered tool before asking the owner to
-- equip it. Keep the movement request and its wire format independent.
ADS_OilDrainCartGunEvent = ADS_OilDrainCartGunEvent or {}
local GunEvent = ADS_OilDrainCartGunEvent
local gunEventMt = Class(GunEvent, Event)
InitEventClass(GunEvent, "ADS_OilDrainCartGunEvent")

function GunEvent.emptyNew()
    return Event.new(gunEventMt)
end

function GunEvent:writeStream(streamId, connection)
    if connection:getIsServer() then
        NetworkUtil.writeNodeObject(streamId, self.cart)
        streamWriteBool(streamId, self.returning)
    else
        NetworkUtil.writeNodeObject(streamId, self.gun)
    end
end

function GunEvent:readStream(streamId, connection)
    if connection:getIsServer() then
        local gun = NetworkUtil.readNodeObject(streamId)
        local player = g_localPlayer
        if gun ~= nil and player ~= nil and gun:getCarryingPlayer() == player and player:getHeldHandTool() == nil then
            player:setCurrentHandTool(gun)
        end
    else
        local cart = NetworkUtil.readNodeObject(streamId)
        local returning = streamReadBool(streamId)
        if cart ~= nil and cart.getIsSynchronized ~= nil and cart:getIsSynchronized() then
            ADS_OilDrainCart.requestGunServer(cart, g_currentMission.connectionsToPlayer[connection], returning, connection)
        end
    end
end

function GunEvent.sendRequest(cart, returning)
    local event = GunEvent.emptyNew()
    event.cart, event.returning = cart, returning
    g_client:getServerConnection():sendEvent(event)
end

function GunEvent.sendEquip(connection, gun)
    local event = GunEvent.emptyNew()
    event.gun = gun
    connection:sendEvent(event)
end

ADS_OilDrainCartPumpEvent = ADS_OilDrainCartPumpEvent or {}
local PumpEvent = ADS_OilDrainCartPumpEvent
local pumpEventMt = Class(PumpEvent, Event)
InitEventClass(PumpEvent, "ADS_OilDrainCartPumpEvent")
PumpEvent.ACTION = {START = 1, RENEW = 2, STOP = 3}

function PumpEvent.emptyNew()
    return Event.new(pumpEventMt)
end

function PumpEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.gun)
    streamWriteUIntN(streamId, self.action, 2)
    if self.action == PumpEvent.ACTION.START then
        NetworkUtil.writeNodeObject(streamId, self.pallet)
        streamWriteBool(streamId, self.index == 2)
    end
end

function PumpEvent:readStream(streamId, connection)
    local gun = NetworkUtil.readNodeObject(streamId)
    local action = streamReadUIntN(streamId, 2)
    local pallet, index
    if action == PumpEvent.ACTION.START then
        pallet = NetworkUtil.readNodeObject(streamId)
        index = streamReadBool(streamId) and 2 or 1
    end
    if connection:getIsServer() or gun == nil or gun.getIsSynchronized == nil or not gun:getIsSynchronized() then return end
    local mission = g_currentMission
    local player = mission ~= nil and mission.connectionsToPlayer ~= nil and mission.connectionsToPlayer[connection] or nil
    if player == nil then return end
    if action == PumpEvent.ACTION.START then
        ADS_OilDrainCart.startPumpServer(gun, player, pallet, index)
    elseif action == PumpEvent.ACTION.RENEW then
        ADS_OilDrainCart.renewPumpServer(gun, player)
    elseif action == PumpEvent.ACTION.STOP then
        ADS_OilDrainCart.stopPumpServer(gun, player)
    end
end

function PumpEvent.sendRequest(gun, action, pallet, index)
    local event = PumpEvent.emptyNew()
    event.gun, event.action, event.pallet, event.index = gun, action, pallet, index
    g_client:getServerConnection():sendEvent(event)
end

-- The native event broadcasts client changes before applying them. A drain
-- gun can only be taken through our server request. Preserve native tether
-- returns by the player who is actually carrying that gun.
if HandToolSetHolderEvent ~= nil then
    HandToolSetHolderEvent.run = Utils.overwrittenFunction(HandToolSetHolderEvent.run,
        function(event, superFunc, connection)
            local gun = event.handTool
            local isStationHose = gun ~= nil and ADS_FieldServiceSkid ~= nil
                and ADS_FieldServiceSkid.getWasteToolSupply ~= nil and ADS_FieldServiceSkid.getWasteToolSupply(gun) ~= nil
            if gun ~= nil and not connection:getIsServer() and (isStationHose
                or (ADS_PushCart ~= nil and ADS_PushCart.getGunCarrier(gun) ~= nil)) then
                local player = g_currentMission.connectionsToPlayer[connection]
                if player == nil or gun:getCarryingPlayer() ~= player
                    or (event.hasHolder and event.holder ~= gun.spec_tethered.attachedHolder) then return end
            end
            return superFunc(event, connection)
        end)
end

-- The native server request can arrive before the client sees the lowered
-- state. It does not call getIsEnterable before assigning control.
if VehicleEnterRequestEvent ~= nil then
    VehicleEnterRequestEvent.run = Utils.overwrittenFunction(VehicleEnterRequestEvent.run,
        function(event, superFunc, connection)
            local cart = event.object
            if ADS_OilDrainCart ~= nil and ADS_OilDrainCart.getIsEntryBlocked(cart) then
                if not connection:getIsServer() and cart:getIsSynchronized() then
                    local player = g_currentMission.connectionsToPlayer[connection]
                    ADS_OilDrainCart.handleEnterAttempt(cart, player)
                end
                return
            end
            return superFunc(event, connection)
        end)
end
