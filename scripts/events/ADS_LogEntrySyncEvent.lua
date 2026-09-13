-- ADS_LogEntrySyncEvent
-- Delivers maintenance-log changes from the server to each client.

ADS_LogEntrySyncEvent = {}
local ADS_LogEntrySyncEvent_mt = Class(ADS_LogEntrySyncEvent, Event)

InitEventClass(ADS_LogEntrySyncEvent, "ADS_LogEntrySyncEvent")


local function refreshWorkshop(vehicle)
    local dialog = ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.INSTANCE or nil
    if dialog == nil or dialog.vehicle ~= vehicle or not dialog.isDialogOpen then
        return
    end

    dialog:updateScreen()
    dialog:buildServiceData()
    dialog:setupServiceLists()
    dialog:updateInspectionState()
end


local function appendEntry(vehicle, serializedEntry, replaceLog)
    local spec = vehicle.spec_AdvancedDamageSystem
    if replaceLog then
        spec.maintenanceLog = {}
        spec.lastLogEntry = nil
    end

    local entry = ADS_Utils.deserializeMaintenanceLogEntry(serializedEntry)
    if entry ~= nil then
        spec.maintenanceLog[#spec.maintenanceLog + 1] = entry
        spec.lastLogEntry = entry
    end
end


local function broadcast(vehicle, entry, replaceLog)
    if g_server == nil or vehicle == nil or entry == nil then
        return
    end

    local payload = ADS_Utils.serializeMaintenanceLogEntry(entry)
    g_server:broadcastEvent(ADS_LogEntrySyncEvent.new(vehicle, payload, replaceLog), nil, nil, vehicle)
end


function ADS_LogEntrySyncEvent.emptyNew()
    return Event.new(ADS_LogEntrySyncEvent_mt)
end


function ADS_LogEntrySyncEvent.new(vehicle, serializedEntry, replaceLog)
    local self = ADS_LogEntrySyncEvent.emptyNew()
    self.vehicle = vehicle
    self.serializedEntry = serializedEntry or ""
    self.replaceLog = replaceLog == true
    return self
end


function ADS_LogEntrySyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.replaceLog)
    streamWriteString(streamId, self.serializedEntry)
end


function ADS_LogEntrySyncEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.replaceLog = streamReadBool(streamId)
    self.serializedEntry = streamReadString(streamId)
    self:run(connection)
end


function ADS_LogEntrySyncEvent:run(connection)
    if connection == nil or not connection:getIsServer() then
        return
    end

    local vehicle = self.vehicle
    if vehicle == nil or not vehicle:getIsSynchronized() or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end

    appendEntry(vehicle, self.serializedEntry, self.replaceLog)
    refreshWorkshop(vehicle)
end


function ADS_LogEntrySyncEvent.sendToClients(vehicle, entry)
    broadcast(vehicle, entry, false)
end


function ADS_LogEntrySyncEvent.replaceOnClients(vehicle, entry)
    broadcast(vehicle, entry, true)
end
