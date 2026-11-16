-- Field service station: the driver asks the server to fill a tank from a nearby drum pallet.
ADS_FieldServiceSkidFillEvent = {}
local FillEvent = ADS_FieldServiceSkidFillEvent
local fillEventMt = Class(FillEvent, Event)
InitEventClass(FillEvent, "ADS_FieldServiceSkidFillEvent")

function FillEvent:writeStream(streamId)
    NetworkUtil.writeNodeObject(streamId, self.station)
    streamWriteUIntN(streamId, self.index - 1, 3)
    NetworkUtil.writeNodeObject(streamId, self.pallet)
end

function FillEvent:readStream(streamId, connection)
    local station = NetworkUtil.readNodeObject(streamId)
    local index = streamReadUIntN(streamId, 3) + 1
    local pallet = NetworkUtil.readNodeObject(streamId)
    if not connection:getIsServer() and station ~= nil and station.getIsSynchronized ~= nil
        and station:getIsSynchronized() and pallet ~= nil and pallet.getIsSynchronized ~= nil
        and pallet:getIsSynchronized() then
        ADS_FieldServiceSkid.fillFromBarrel(station, g_currentMission.connectionsToPlayer[connection], index, pallet)
    end
end

function FillEvent.sendRequest(station, index, pallet)
    local event = Event.new(fillEventMt)
    event.station = station
    event.index = index
    event.pallet = pallet
    g_client:getServerConnection():sendEvent(event)
end
