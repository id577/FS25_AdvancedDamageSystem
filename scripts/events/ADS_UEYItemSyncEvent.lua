-- ADS_UEYItemSyncEvent
-- Only initialized UEY stock sends this event. It also establishes provenance
-- for already connected clients, even if UEY has yet to resolve the listing.

ADS_UEYItemSyncEvent = {}
local ADS_UEYItemSyncEvent_mt = Class(ADS_UEYItemSyncEvent, Event)

InitEventClass(ADS_UEYItemSyncEvent, "ADS_UEYItemSyncEvent")


function ADS_UEYItemSyncEvent.emptyNew()
    return Event.new(ADS_UEYItemSyncEvent_mt)
end


function ADS_UEYItemSyncEvent.new(vehicle, price, minPrice, operatingTime, age)
    local self = ADS_UEYItemSyncEvent.emptyNew()
    self.vehicle = vehicle
    self.price = math.max(math.floor(tonumber(price) or 1), 1)
    self.minPrice = math.max(math.floor(tonumber(minPrice) or self.price), 1)
    self.operatingTime = math.max(tonumber(operatingTime) or 0, 0)
    self.age = math.clamp(math.floor(tonumber(age) or 0), 0, 65535)
    return self
end


function ADS_UEYItemSyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteInt32(streamId, self.price)
    streamWriteInt32(streamId, self.minPrice)
    streamWriteInt32(streamId, math.floor(self.operatingTime / 1000))
    streamWriteUInt16(streamId, self.age)
end


function ADS_UEYItemSyncEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.price = streamReadInt32(streamId)
    self.minPrice = streamReadInt32(streamId)
    self.operatingTime = streamReadInt32(streamId) * 1000
    self.age = streamReadUInt16(streamId)
    self:run(connection)
end


function ADS_UEYItemSyncEvent:run(connection)
    if not connection:getIsServer() then
        return
    end

    if self.vehicle == nil then
        return
    end

    local spec = self.vehicle.spec_AdvancedDamageSystem
    if spec ~= nil then
        if AdvancedDamageSystem.getIsElectricVehicle(self.vehicle) then return end
        spec.UEYItem = true
        if not self.vehicle.isServer then spec.serverExclusionLocked = false end
        AdvancedDamageSystem.refreshVehicleExclusionCapabilities(self.vehicle)
    end

    self.vehicle.age = math.clamp(math.floor(tonumber(self.age) or 0), 0, 65535)
    local item = AdvancedDamageSystem.getUEYItem(self.vehicle)
    if item == nil then
        return
    end

    local price = math.max(self.price or 1, 1)
    local minPrice = math.clamp(self.minPrice or price, 1, price)
    ADS_UsedVehicles.setUEYItemPrices(self.vehicle, item, price, minPrice)
    item.operatingTime = math.max(self.operatingTime or 0, 0)
    item.age = self.vehicle.age
end


function ADS_UEYItemSyncEvent.sendToClients(vehicle, item)
    if g_server == nil or vehicle == nil or item == nil then
        return
    end

    g_server:broadcastEvent(ADS_UEYItemSyncEvent.new(
        vehicle,
        item.price,
        item.minPrice,
        item.operatingTime,
        vehicle.age
    ), nil, nil, vehicle)
end
