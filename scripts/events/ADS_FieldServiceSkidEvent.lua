-- Field service station requests for filling, tool holders, lights and crane deployment.
ADS_FieldServiceSkidFillEvent = {}
local FillEvent = ADS_FieldServiceSkidFillEvent
local fillEventMt = Class(FillEvent, Event)
InitEventClass(FillEvent, "ADS_FieldServiceSkidFillEvent")

-- The engine builds every received event through emptyNew() before readStream.
function FillEvent.emptyNew()
    return Event.new(fillEventMt)
end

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
    local event = FillEvent.emptyNew()
    event.station = station
    event.index = index
    event.pallet = pallet
    g_client:getServerConnection():sendEvent(event)
end

-- The server owns the native holder transfer. The client only requests it.
ADS_FieldServiceSkidHolderEvent = {}
local HolderEvent = ADS_FieldServiceSkidHolderEvent
local holderEventMt = Class(HolderEvent, Event)
InitEventClass(HolderEvent, "ADS_FieldServiceSkidHolderEvent")

function HolderEvent.emptyNew()
    return Event.new(holderEventMt)
end

function HolderEvent:writeStream(streamId)
    NetworkUtil.writeNodeObject(streamId, self.station)
    streamWriteUIntN(streamId, self.index - 1, 4)
    streamWriteBool(streamId, self.take)
end

function HolderEvent:readStream(streamId, connection)
    local station = NetworkUtil.readNodeObject(streamId)
    local index = streamReadUIntN(streamId, 4) + 1
    local take = streamReadBool(streamId)
    if not connection:getIsServer() and station ~= nil and station.getIsSynchronized ~= nil
        and station:getIsSynchronized() then
        ADS_FieldServiceSkid.transferHolderTool(station, g_currentMission.connectionsToPlayer[connection], index, take)
    end
end

function HolderEvent.sendRequest(station, index, take)
    local event = HolderEvent.emptyNew()
    event.station, event.index, event.take = station, index, take
    g_client:getServerConnection():sendEvent(event)
end

ADS_FieldServiceSkidLightsEvent = {}
local LightsEvent = ADS_FieldServiceSkidLightsEvent
local lightsEventMt = Class(LightsEvent, Event)
InitEventClass(LightsEvent, "ADS_FieldServiceSkidLightsEvent")

function LightsEvent.emptyNew()
    return Event.new(lightsEventMt)
end

function LightsEvent:writeStream(streamId)
    NetworkUtil.writeNodeObject(streamId, self.station)
    streamWriteBool(streamId, self.on)
end

function LightsEvent:readStream(streamId, connection)
    local station = NetworkUtil.readNodeObject(streamId)
    local on = streamReadBool(streamId)
    if not connection:getIsServer() and station ~= nil and station.getIsSynchronized ~= nil
        and station:getIsSynchronized() then
        ADS_FieldServiceSkid.setWorkLightsServer(station, g_currentMission.connectionsToPlayer[connection], on)
    end
end

function LightsEvent.sendRequest(station, on)
    local event = LightsEvent.emptyNew()
    event.station, event.on = station, on
    g_client:getServerConnection():sendEvent(event)
end

-- The small service cart's drawer: the client asks, the server checks reach and syncs the state.
ADS_FieldServiceSkidDrawerEvent = {}
local DrawerEvent = ADS_FieldServiceSkidDrawerEvent
local drawerEventMt = Class(DrawerEvent, Event)
InitEventClass(DrawerEvent, "ADS_FieldServiceSkidDrawerEvent")

function DrawerEvent.emptyNew()
    return Event.new(drawerEventMt)
end

function DrawerEvent:writeStream(streamId)
    NetworkUtil.writeNodeObject(streamId, self.station)
    streamWriteBool(streamId, self.open)
end

function DrawerEvent:readStream(streamId, connection)
    local station = NetworkUtil.readNodeObject(streamId)
    local open = streamReadBool(streamId)
    if not connection:getIsServer() and station ~= nil and station.getIsSynchronized ~= nil
        and station:getIsSynchronized() then
        ADS_FieldServiceSkid.setDrawerOpenServer(station, g_currentMission.connectionsToPlayer[connection], open)
    end
end

function DrawerEvent.sendRequest(station, open)
    local event = DrawerEvent.emptyNew()
    event.station, event.open = station, open
    g_client:getServerConnection():sendEvent(event)
end

-- Clients request a destination pose. The server decides when service is active.
ADS_FieldServiceSkidCraneEvent = {}
local CraneEvent = ADS_FieldServiceSkidCraneEvent
local craneEventMt = Class(CraneEvent, Event)
InitEventClass(CraneEvent, "ADS_FieldServiceSkidCraneEvent")

function CraneEvent.emptyNew()
    return Event.new(craneEventMt)
end

function CraneEvent:writeStream(streamId)
    NetworkUtil.writeNodeObject(streamId, self.station)
    streamWriteBool(streamId, self.deploy)
end

function CraneEvent:readStream(streamId, connection)
    local station = NetworkUtil.readNodeObject(streamId)
    local deploy = streamReadBool(streamId)
    if not connection:getIsServer() and station ~= nil and station.getIsSynchronized ~= nil
        and station:getIsSynchronized() then
        ADS_FieldServiceSkid.setCraneServer(station, g_currentMission.connectionsToPlayer[connection], deploy)
    end
end

function CraneEvent.sendRequest(station, deploy)
    local event = CraneEvent.emptyNew()
    event.station, event.deploy = station, deploy
    g_client:getServerConnection():sendEvent(event)
end
