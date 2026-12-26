-- ADS_LogEntrySyncEvent
-- Delivers maintenance-log changes from the server to each client.
-- A full history restored on re-enable refreshes the same open views once.
-- The open inspection uses the target to distinguish consumables from other work.

ADS_LogEntrySyncEvent = {}
local ADS_LogEntrySyncEvent_mt = Class(ADS_LogEntrySyncEvent, Event)

InitEventClass(ADS_LogEntrySyncEvent, "ADS_LogEntrySyncEvent")


function ADS_LogEntrySyncEvent.refreshDialogs(vehicle, entry)
    local logDialog = ADS_MaintenanceLogDialog ~= nil and ADS_MaintenanceLogDialog.INSTANCE or nil
    if logDialog ~= nil and logDialog.vehicle == vehicle and logDialog.isDialogOpen then
        logDialog:updateScreen()
    end
    if ADS_InspectionDialog ~= nil and ADS_InspectionDialog.onServiceDataChanged ~= nil then
        ADS_InspectionDialog.onServiceDataChanged(vehicle, entry)
    end
    local dialog = ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.INSTANCE or nil
    if dialog == nil or not dialog.isDialogOpen then
        return
    end
    if dialog.vehicle ~= vehicle and (ADS_Maintenance.getWorkshopFrontLoader == nil
        or ADS_Maintenance.getWorkshopFrontLoader(dialog.vehicle) ~= vehicle) then
        return
    end

    dialog:updateScreen()
    dialog:buildServiceData()
    dialog:setupServiceLists()
    dialog:updateInspectionState()
end


local function applyEntry(vehicle, serializedEntry, replaceLog, updateEntry)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    if replaceLog then
        spec.maintenanceLog = {}
        spec.lastLogEntry = nil
    end

    local entry = ADS_Utils.deserializeMaintenanceLogEntry(serializedEntry)
    if entry ~= nil then
        local updated = false
        local updatedIndex = nil
        if updateEntry then
            for index, existing in ipairs(spec.maintenanceLog) do
                if existing.id == entry.id then
                    spec.maintenanceLog[index] = entry
                    updated = true
                    updatedIndex = index
                    break
                end
            end
        end
        if not updated then
            if entry.id == 0 and #spec.maintenanceLog > 0 then
                table.insert(spec.maintenanceLog, 1, entry)
            else
                spec.maintenanceLog[#spec.maintenanceLog + 1] = entry
                spec.lastLogEntry = entry
            end
        elseif updatedIndex == #spec.maintenanceLog then
            spec.lastLogEntry = entry
        end
    end
    return entry
end


local function broadcast(vehicle, entry, replaceLog, updateEntry)
    if g_server == nil or vehicle == nil or entry == nil then
        return
    end

    local payload = ADS_Utils.serializeMaintenanceLogEntry(entry)
    g_server:broadcastEvent(
        ADS_LogEntrySyncEvent.new(vehicle, payload, replaceLog, updateEntry),
        nil,
        nil,
        vehicle
    )
    ADS_LogEntrySyncEvent.refreshDialogs(vehicle, entry)
end


function ADS_LogEntrySyncEvent.emptyNew()
    return Event.new(ADS_LogEntrySyncEvent_mt)
end


function ADS_LogEntrySyncEvent.new(vehicle, serializedEntry, replaceLog, updateEntry)
    local self = ADS_LogEntrySyncEvent.emptyNew()
    self.vehicle = vehicle
    self.serializedEntry = serializedEntry or ""
    self.replaceLog = replaceLog == true
    self.updateEntry = updateEntry == true
    return self
end


function ADS_LogEntrySyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.replaceLog)
    streamWriteBool(streamId, self.updateEntry)
    streamWriteString(streamId, self.serializedEntry)
end


function ADS_LogEntrySyncEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.replaceLog = streamReadBool(streamId)
    self.updateEntry = streamReadBool(streamId)
    self.serializedEntry = streamReadString(streamId)
    self:run(connection)
end


function ADS_LogEntrySyncEvent:run(connection)
    if connection == nil or not connection:getIsServer() then
        return
    end

    local vehicle = self.vehicle
    if vehicle == nil or not vehicle:getIsSynchronized() or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return
    end

    local entry = applyEntry(vehicle, self.serializedEntry, self.replaceLog, self.updateEntry)
    ADS_LogEntrySyncEvent.refreshDialogs(vehicle, entry)
end


function ADS_LogEntrySyncEvent.sendToClients(vehicle, entry)
    broadcast(vehicle, entry, false, false)
end


function ADS_LogEntrySyncEvent.replaceOnClients(vehicle, entry)
    broadcast(vehicle, entry, true, false)
end


function ADS_LogEntrySyncEvent.updateOnClients(vehicle, entry)
    broadcast(vehicle, entry, false, true)
end
