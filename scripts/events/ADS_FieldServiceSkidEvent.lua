-- Field service station requests for filling, paid refills, tool holders, lights and crane deployment.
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

-- Local orders bypass the network, just like evacuation requests. Remote
-- buyers receive a private receipt. Native fill units and farm money replicate.
ADS_StationRefillEvent = {}
local Refill = ADS_StationRefillEvent
local refillMt = Class(Refill, Event)
InitEventClass(Refill, "ADS_StationRefillEvent")

function Refill.emptyNew()
    return Event.new(refillMt)
end

local function canTrade(station, player, connection)
    return player ~= nil and ADS_FieldServiceSkid.isFluidStation(station)
        and (connection == nil or station:getIsSynchronized())
        and g_currentMission:getHasPlayerPermission(Farm.PERMISSION.BUY_VEHICLE, connection, station:getOwnerFarmId())
end

local function purchase(station, player, order, total, connection)
    if not canTrade(station, player, connection) then return false, 0 end
    return ADS_FieldServiceSkid.purchaseRefill(station, player, order, total)
end

function Refill.send(station, order, total)
    if g_server ~= nil then
        ADS_StationRefillDialog.onResult(purchase(station, g_localPlayer, order, total))
        return
    end
    local server = g_client ~= nil and g_client:getServerConnection() or nil
    if server == nil then
        ADS_StationRefillDialog.onResult(false, 0)
        return
    end
    local request = Refill.emptyNew()
    request.station, request.order, request.total = station, order, total
    server:sendEvent(request)
end

function Refill:writeStream(streamId, connection)
    if connection:getIsServer() then
        NetworkUtil.writeNodeObject(streamId, self.station)
        for i = 1, 5 do
            streamWriteUIntN(streamId, self.order[i].liters, 10)
            if self.order[i].liters > 0 then streamWriteUIntN(streamId, self.order[i].fillType, 16) end
        end
    else
        streamWriteBool(streamId, self.success)
    end
    streamWriteFloat32(streamId, self.total)
end

function Refill:readStream(streamId, connection)
    if connection:getIsServer() then
        self.success = streamReadBool(streamId)
    else
        self.station = NetworkUtil.readNodeObject(streamId)
        self.order = {}
        for i = 1, 5 do
            local liters = streamReadUIntN(streamId, 10)
            self.order[i] = {liters = liters, fillType = liters > 0 and streamReadUIntN(streamId, 16) or FillType.UNKNOWN}
        end
    end
    self.total = streamReadFloat32(streamId)
    self:run(connection)
end

function Refill:run(connection)
    if connection:getIsServer() then
        if not ADS_Utils.isHeadlessServer() then ADS_StationRefillDialog.onResult(self.success, self.total) end
        return
    end
    local result = Refill.emptyNew()
    local player = g_currentMission.connectionsToPlayer[connection]
    result.success, result.total = purchase(self.station, player, self.order, self.total, connection)
    connection:sendEvent(result)
end

-- Hands the used fluid in one of the station's waste tanks to the dealer. The signature of the quote
-- the player confirmed lets the server refuse changed contents or prices.
ADS_StationWasteEvent = {}
local Waste = ADS_StationWasteEvent
local wasteMt = Class(Waste, Event)
InitEventClass(Waste, "ADS_StationWasteEvent")

function Waste.emptyNew()
    return Event.new(wasteMt)
end

local function emptyWaste(station, player, tank, signature, connection)
    if not canTrade(station, player, connection) then return false, 0 end
    return ADS_FieldServiceSkid.emptyWasteTank(station, player, tank, signature)
end

function Waste.send(station, tank, signature)
    if g_server ~= nil then
        ADS_StationRefillDialog.onWasteResult(emptyWaste(station, g_localPlayer, tank, signature))
        return
    end
    local server = g_client ~= nil and g_client:getServerConnection() or nil
    if server == nil then
        ADS_StationRefillDialog.onWasteResult(false, 0)
        return
    end
    local request = Waste.emptyNew()
    request.station, request.tank, request.signature = station, tank, signature
    server:sendEvent(request)
end

function Waste:writeStream(streamId, connection)
    if connection:getIsServer() then
        NetworkUtil.writeNodeObject(streamId, self.station)
        streamWriteUInt8(streamId, self.tank)
        streamWriteString(streamId, self.signature)
    else
        streamWriteBool(streamId, self.success)
        streamWriteFloat32(streamId, self.total)
    end
end

function Waste:readStream(streamId, connection)
    if connection:getIsServer() then
        self.success = streamReadBool(streamId)
        self.total = streamReadFloat32(streamId)
    else
        self.station = NetworkUtil.readNodeObject(streamId)
        self.tank = streamReadUInt8(streamId)
        self.signature = streamReadString(streamId)
    end
    self:run(connection)
end

function Waste:run(connection)
    if connection:getIsServer() then
        if not ADS_Utils.isHeadlessServer() then ADS_StationRefillDialog.onWasteResult(self.success, self.total) end
        return
    end
    local result = Waste.emptyNew()
    local player = g_currentMission.connectionsToPlayer[connection]
    result.success, result.total = emptyWaste(self.station, player, self.tank, self.signature, connection)
    connection:sendEvent(result)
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
-- In the reverse direction a failed deployment only notifies its operator.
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

local function showSupportWarning()
    if not ADS_Utils.isHeadlessServer() then
        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_daily_supports_blocked"), 3500)
    end
end

function CraneEvent.notifyUnsupported(station, userId)
    if userId == nil then return end
    if not ADS_Utils.isHeadlessServer() and g_localPlayer ~= nil and g_localPlayer.userId == userId then
        showSupportWarning()
        return
    end
    for connection, player in pairs(g_currentMission.connectionsToPlayer) do
        if player.userId == userId then
            local event = CraneEvent.emptyNew()
            event.station, event.deploy = station, true
            connection:sendEvent(event)
            return
        end
    end
end

function CraneEvent:readStream(streamId, connection)
    local station = NetworkUtil.readNodeObject(streamId)
    local deploy = streamReadBool(streamId)
    if connection:getIsServer() then
        if deploy and station ~= nil then showSupportWarning() end
    elseif station ~= nil and station.getIsSynchronized ~= nil
        and station:getIsSynchronized() then
        ADS_FieldServiceSkid.setCraneServer(station, g_currentMission.connectionsToPlayer[connection], deploy)
    end
end

function CraneEvent.sendRequest(station, deploy)
    local event = CraneEvent.emptyNew()
    event.station, event.deploy = station, deploy
    g_client:getServerConnection():sendEvent(event)
end

-- Service cart DRAWER INTERLOCK on the server: an entry request can arrive
-- before the requesting client sees the drawer another player opened, and the
-- native request does not ask getIsEnterable. The server refuses to hand the
-- push handle over while the drawer is open or still closing.
if VehicleEnterRequestEvent ~= nil then
    VehicleEnterRequestEvent.run = Utils.overwrittenFunction(VehicleEnterRequestEvent.run,
        function(event, superFunc, connection)
            if not connection:getIsServer() and ADS_FieldServiceSkid ~= nil
                and ADS_FieldServiceSkid.isDrawerOpen(event.object) then
                return
            end
            return superFunc(event, connection)
        end)
end
