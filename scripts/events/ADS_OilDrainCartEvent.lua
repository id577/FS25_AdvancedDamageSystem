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
