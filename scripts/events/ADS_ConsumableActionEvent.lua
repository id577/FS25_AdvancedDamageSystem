-- ADS_ConsumableActionEvent
-- Client request and server confirmation for consumable actions started from the
-- pre-shift inspection dialog: draining a fluid or dismantling an installed part.

ADS_ConsumableActionRequestEvent = {}
local ADS_ConsumableActionRequestEvent_mt = Class(ADS_ConsumableActionRequestEvent, Event)
InitEventClass(ADS_ConsumableActionRequestEvent, "ADS_ConsumableActionRequestEvent")

ADS_ConsumableActionSyncEvent = {}
local ADS_ConsumableActionSyncEvent_mt = Class(ADS_ConsumableActionSyncEvent, Event)
InitEventClass(ADS_ConsumableActionSyncEvent, "ADS_ConsumableActionSyncEvent")

local OPERATION_DRAIN = "drain"
local OPERATION_REMOVE = "remove"

local function isKnownOperation(operation)
    return operation == OPERATION_DRAIN or operation == OPERATION_REMOVE
end

local function refreshDialogs(vehicle)
    local inspection = ADS_InspectionDialog ~= nil and ADS_InspectionDialog.INSTANCE or nil
    if inspection ~= nil and inspection.isDialogOpen and inspection.vehicle == vehicle then
        inspection:updateScreen()
    end

    local workshop = ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.INSTANCE or nil
    if workshop ~= nil and workshop.isDialogOpen and workshop.vehicle == vehicle then
        workshop:updateScreen()
        workshop:buildServiceData()
        workshop:setupServiceLists()
        workshop:updateInspectionState()
    end
end

local function canManageVehicle(connection, vehicle)
    if connection == nil or connection:getIsServer() or vehicle == nil
        or not vehicle:getIsSynchronized()
        or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end

    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    return farm ~= nil and farm.farmId == vehicle:getOwnerFarmId()
end

-- amount: liters to drain (negative = everything); unused for removal.
local function applyConsumableAction(vehicle, consumableKey, operation, amount)
    if ADS_Consumables == nil then
        return false
    end

    if operation == OPERATION_DRAIN then
        return ADS_Consumables.drainFluid(vehicle, consumableKey, amount >= 0 and amount or nil)
    elseif operation == OPERATION_REMOVE then
        return ADS_Consumables.dismantleConsumable(vehicle, consumableKey)
    end

    return false
end

-- level: resulting fluid level after a drain, as computed by the server.
local function applySyncedAction(vehicle, consumableKey, operation, level)
    if operation == OPERATION_DRAIN then
        ADS_Consumables.setFluidLevel(vehicle, consumableKey, level)
    elseif operation == OPERATION_REMOVE then
        ADS_Consumables.setConsumableInstalled(vehicle, consumableKey, false)
        if consumableKey == "battery" and ADS_Electrical ~= nil
            and ADS_Electrical.setChargeState ~= nil then
            ADS_Electrical.setChargeState(vehicle, 0, 0)
        end
    end
end

local function getResultingLevel(vehicle, consumableKey)
    local state = ADS_Consumables.getConsumableState(vehicle, consumableKey)
    return state ~= nil and tonumber(state.level) or 0
end

local function broadcastAction(vehicle, consumableKey, operation)
    if g_server == nil then
        return
    end

    g_server:broadcastEvent(
        ADS_ConsumableActionSyncEvent.new(vehicle, consumableKey, operation, getResultingLevel(vehicle, consumableKey)),
        nil,
        nil,
        vehicle
    )
end

function ADS_ConsumableActionRequestEvent.emptyNew()
    return Event.new(ADS_ConsumableActionRequestEvent_mt)
end

function ADS_ConsumableActionRequestEvent.new(vehicle, consumableKey, operation, amount)
    local self = ADS_ConsumableActionRequestEvent.emptyNew()
    self.vehicle = vehicle
    self.consumableKey = consumableKey or ""
    self.operation = operation or ""
    self.amount = tonumber(amount) or -1
    return self
end

function ADS_ConsumableActionRequestEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.consumableKey)
    streamWriteString(streamId, self.operation)
    streamWriteFloat32(streamId, self.amount)
end

function ADS_ConsumableActionRequestEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.consumableKey = streamReadString(streamId)
    self.operation = streamReadString(streamId)
    self.amount = streamReadFloat32(streamId)
    self:run(connection)
end

function ADS_ConsumableActionRequestEvent:run(connection)
    if not canManageVehicle(connection, self.vehicle)
        or not isKnownOperation(self.operation) then
        return
    end

    if applyConsumableAction(self.vehicle, self.consumableKey, self.operation, self.amount) then
        broadcastAction(self.vehicle, self.consumableKey, self.operation)
    end
end

--- amount: liters for a drain; nil or negative drains everything.
function ADS_ConsumableActionRequestEvent.send(vehicle, consumableKey, operation, amount)
    if vehicle == nil or ADS_Consumables == nil or not isKnownOperation(operation) then
        return false
    end

    amount = tonumber(amount) or -1

    if operation == OPERATION_DRAIN and ADS_Audio ~= nil then
        -- The draining sound belongs to the vehicle that loses the fluid.
        ADS_Audio.play(vehicle, "vehicle.fluidDrain")
    end

    if g_server ~= nil then
        local changed = applyConsumableAction(vehicle, consumableKey, operation, amount)
        if changed then
            broadcastAction(vehicle, consumableKey, operation)
            refreshDialogs(vehicle)
        end
        return changed
    end

    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(
            ADS_ConsumableActionRequestEvent.new(vehicle, consumableKey, operation, amount)
        )
        return true
    end

    return false
end

function ADS_ConsumableActionSyncEvent.emptyNew()
    return Event.new(ADS_ConsumableActionSyncEvent_mt)
end

function ADS_ConsumableActionSyncEvent.new(vehicle, consumableKey, operation, level)
    local self = ADS_ConsumableActionSyncEvent.emptyNew()
    self.vehicle = vehicle
    self.consumableKey = consumableKey or ""
    self.operation = operation or ""
    self.level = tonumber(level) or 0
    return self
end

function ADS_ConsumableActionSyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.consumableKey)
    streamWriteString(streamId, self.operation)
    streamWriteFloat32(streamId, self.level)
end

function ADS_ConsumableActionSyncEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.consumableKey = streamReadString(streamId)
    self.operation = streamReadString(streamId)
    self.level = streamReadFloat32(streamId)
    self:run(connection)
end

function ADS_ConsumableActionSyncEvent:run(connection)
    if connection == nil or not connection:getIsServer() or self.vehicle == nil
        or not self.vehicle:getIsSynchronized()
        or not isKnownOperation(self.operation) then
        return
    end

    applySyncedAction(self.vehicle, self.consumableKey, self.operation, self.level)
    refreshDialogs(self.vehicle)
end
