-- ADS_ConsumableActionEvent
-- Client request and server confirmation for consumable actions started from the
-- pre-shift inspection or a drain point: draining a fluid or recording the operating hours
-- of its last replacement by hand. A dismantled part goes into the hands
-- (ADS_ConsumablePack.dismantleToHandServer, with the part rules); only its
-- confirmation to the clients uses the "remove" sync operation here. The module
-- table at the end of the file also carries the shared dialog refresh for other
-- owners of the same consumable state, such as the hand canisters.
-- The inspection dialog resolves the current header before refreshing service rows.
-- Headers and mowers accept drain and filter requests only for their own
-- fitted circuits. A mower always uses its own inspection reach.

ADS_ConsumableActionRequestEvent = {}
local ADS_ConsumableActionRequestEvent_mt = Class(ADS_ConsumableActionRequestEvent, Event)
InitEventClass(ADS_ConsumableActionRequestEvent, "ADS_ConsumableActionRequestEvent")

ADS_ConsumableActionSyncEvent = {}
local ADS_ConsumableActionSyncEvent_mt = Class(ADS_ConsumableActionSyncEvent, Event)
InitEventClass(ADS_ConsumableActionSyncEvent, "ADS_ConsumableActionSyncEvent")

local OPERATION_DRAIN = "drain"
local OPERATION_FIELD_DRAIN = "fieldDrain"
local OPERATION_BEGIN_SPILL_DRAIN = "beginSpillDrain"
local OPERATION_SPILL_DRAIN = "spillDrain"
ADS_ConsumableActionRequestEvent.FIELD_DRAIN = OPERATION_FIELD_DRAIN
ADS_ConsumableActionRequestEvent.BEGIN_SPILL_DRAIN = OPERATION_BEGIN_SPILL_DRAIN
ADS_ConsumableActionRequestEvent.SPILL_DRAIN = OPERATION_SPILL_DRAIN
local OPERATION_BEGIN_FILTER = "beginFilter"
local OPERATION_FINISH_FILTER = "finishFilter"
ADS_ConsumableActionRequestEvent.BEGIN_FILTER = OPERATION_BEGIN_FILTER
ADS_ConsumableActionRequestEvent.FINISH_FILTER = OPERATION_FINISH_FILTER
local OPERATION_START_TIGHTEN = "startTighten"
local OPERATION_STOP_TIGHTEN = "stopTighten"
ADS_ConsumableActionRequestEvent.START_TIGHTEN = OPERATION_START_TIGHTEN
ADS_ConsumableActionRequestEvent.STOP_TIGHTEN = OPERATION_STOP_TIGHTEN
local OPERATION_REMOVE = "remove"
local OPERATION_SET_REPLACEMENT_HOURS = "setReplacementHours"

local function isKnownOperation(operation)
    return operation == OPERATION_DRAIN or operation == OPERATION_REMOVE
        or operation == OPERATION_SET_REPLACEMENT_HOURS
end

-- Operations a client may request. A removal without the part rules (engine,
-- ignition, access) would destroy the part, so it is not requestable.
local function isSpillOperation(operation)
    return operation == OPERATION_BEGIN_SPILL_DRAIN or operation == OPERATION_SPILL_DRAIN
end

local function isFilterOperation(operation)
    return operation == OPERATION_BEGIN_FILTER or operation == OPERATION_FINISH_FILTER
end

local function isFastenerOperation(operation)
    return operation == OPERATION_START_TIGHTEN or operation == OPERATION_STOP_TIGHTEN
end

local function isRequestableOperation(operation)
    return operation == OPERATION_DRAIN or operation == OPERATION_FIELD_DRAIN
        or isSpillOperation(operation) or isFilterOperation(operation)
        or isFastenerOperation(operation) or operation == OPERATION_SET_REPLACEMENT_HOURS
end

-- The report does not require a ratchet. A player standing by the combine
-- can also reach the working header listed in its current inspection.
local function canDrainImplementFromReport(vehicle, player, key)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or not ADS_ServicePoints.canAccess(vehicle, player)
        or ADS_ServicePoints.getDrainVehicleBlockKey(vehicle, key) ~= nil then return false end
    local combine = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil
    if combine ~= nil and (ADS_Maintenance.getWorkshopHeader(combine) ~= vehicle
        or not ADS_ServicePoints.canInspect(combine, player)) then return false end
    return ADS_ServicePoints.isWithinInspectionReach(vehicle, player, combine)
end

-- Both immediate drain entry points use the same mutation and sync.
local function getDrainOperation(vehicle, consumableKey, operation, amount, player)
    if operation ~= OPERATION_DRAIN and operation ~= OPERATION_FIELD_DRAIN then return operation end
    local implement = vehicle.spec_AdvancedDamageSystem == nil
    if not ADS_Config.isSimplifiedServiceEnabled()
        or amount ~= amount or math.abs(amount) == math.huge or (amount <= 0 and amount ~= -1)
        or (ADS_FieldDrain ~= nil and ADS_FieldDrain.isActive(vehicle, consumableKey, implement)) then
        return nil
    end
    if operation == OPERATION_FIELD_DRAIN and ADS_ServicePoints.getDrainBlockKey(vehicle, player, consumableKey) ~= nil then
        return nil
    end
    if implement and operation == OPERATION_DRAIN
        and not canDrainImplementFromReport(vehicle, player, consumableKey) then return nil end
    return OPERATION_DRAIN
end

--- Refreshes the open inspection and workshop dialogs of the vehicle after a
--- consumable changed outside of them.
local function refreshDialogs(vehicle)
    if ADS_InspectionDialog ~= nil and ADS_InspectionDialog.onServiceDataChanged ~= nil then
        ADS_InspectionDialog.onServiceDataChanged(vehicle)
    end

    local workshop = ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.INSTANCE or nil
    if workshop ~= nil and workshop.isDialogOpen and workshop.vehicle == vehicle then
        workshop:updateScreen()
        workshop:buildServiceData()
        workshop:setupServiceLists()
        workshop:updateInspectionState()
    end
end

local function supportsImplementAction(vehicle, operation, key)
    if ADS_ImplementState == nil or not ADS_ImplementState.isSupportedImplement(vehicle) then return false end
    if operation == OPERATION_SET_REPLACEMENT_HOURS or isFastenerOperation(operation) then return true end
    if (ADS_Headers == nil or ADS_Headers.getProfile(vehicle) == nil)
        and (ADS_Mowers == nil or ADS_Mowers.getProfile(vehicle) == nil) then return false end
    -- Check applicability rather than installation: an empty filter slot can
    -- accept a replacement. The hand tool determines the direction of work.
    if isFilterOperation(operation) then
        return ADS_Consumables.isFieldFilter(key) and ADS_Consumables.isConsumableApplicable(vehicle, key)
    end
    return (operation == OPERATION_DRAIN or operation == OPERATION_FIELD_DRAIN or isSpillOperation(operation))
        and ADS_Consumables.getConsumableKind(key) == "fluid"
        and ADS_Consumables.isConsumableApplicable(vehicle, key)
end

local function canManageVehicle(connection, vehicle, operation, key)
    if connection == nil or connection:getIsServer() or vehicle == nil
        or not vehicle:getIsSynchronized() then
        return false
    end
    if vehicle.spec_AdvancedDamageSystem == nil and not supportsImplementAction(vehicle, operation, key) then
        return false
    end

    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    return farm ~= nil and (farm.farmId == vehicle:getOwnerFarmId()
        or ((operation == OPERATION_DRAIN or operation == OPERATION_FIELD_DRAIN
            or isSpillOperation(operation) or isFilterOperation(operation)
            or isFastenerOperation(operation))
            and ADS_Workshop ~= nil
            and ADS_Workshop.hasServicePartner(vehicle, farm.farmId)))
end

local function requestPlugWork(vehicle, key, operation, player)
    if operation == OPERATION_BEGIN_SPILL_DRAIN then
        return ADS_FieldDrain.beginPlugServer(vehicle, key, player)
    end
    return ADS_FieldDrain.finishPlugServer(vehicle, key, player)
end

-- amount: liters to drain (negative = everything) for a drain, the new
-- replacement operating hours for setReplacementHours.
local function applyConsumableAction(vehicle, consumableKey, operation, amount)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return false
    end
    if ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle) then
        return false
    end
    if ADS_Consumables == nil then
        return false
    end

    if operation == OPERATION_DRAIN then
        return ADS_Consumables.drainFluid(vehicle, consumableKey, amount >= 0 and amount or nil)
    elseif operation == OPERATION_SET_REPLACEMENT_HOURS then
        return ADS_Consumables.setReplacementHours(vehicle, consumableKey, amount)
    end

    return false
end

-- value: resulting state the server computed for the operation: the fluid
-- level after a drain or the recorded replacement hours.
local function applySyncedAction(vehicle, consumableKey, operation, value)
    if operation == OPERATION_DRAIN then
        ADS_Consumables.setFluidLevel(vehicle, consumableKey, value)
    elseif operation == OPERATION_REMOVE then
        ADS_Consumables.setConsumableInstalled(vehicle, consumableKey, false)
        if consumableKey == "battery" and ADS_Electrical ~= nil
            and ADS_Electrical.setChargeState ~= nil then
            ADS_Electrical.setChargeState(vehicle, 0, 0)
        end
    elseif operation == OPERATION_SET_REPLACEMENT_HOURS then
        ADS_Consumables.setReplacementHours(vehicle, consumableKey, value)
    end
end

local function getSyncedValue(vehicle, consumableKey, operation)
    local state = ADS_Consumables.getConsumableState(vehicle, consumableKey)
    if state == nil then
        return 0
    end

    if operation == OPERATION_SET_REPLACEMENT_HOURS then
        return tonumber(state.lastReplacementOperatingHours) or 0
    end
    return tonumber(state.level) or 0
end

local function broadcastAction(vehicle, consumableKey, operation)
    if g_server == nil then
        return
    end

    g_server:broadcastEvent(
        ADS_ConsumableActionSyncEvent.new(
            vehicle,
            consumableKey,
            operation,
            getSyncedValue(vehicle, consumableKey, operation)
        ),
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
    if not isRequestableOperation(self.operation)
        or not canManageVehicle(connection, self.vehicle, self.operation, self.consumableKey) then
        return
    end

    local players = g_currentMission.connectionsToPlayer
    local player = players ~= nil and players[connection] or nil
    if isFilterOperation(self.operation) then
        ADS_FieldFilters.requestServer(self.vehicle, self.consumableKey, player,
            self.operation == OPERATION_BEGIN_FILTER, connection)
        return
    end
    if isFastenerOperation(self.operation) then
        if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.setFastenerTightenServer ~= nil then
            ADS_PlayerWorkshop.setFastenerTightenServer(
                self.vehicle,
                player,
                self.operation == OPERATION_START_TIGHTEN
            )
        end
        return
    end
    if isSpillOperation(self.operation) then
        requestPlugWork(self.vehicle, self.consumableKey, self.operation, player)
        return
    end
    local operation = getDrainOperation(self.vehicle, self.consumableKey, self.operation, self.amount, player)
    if operation ~= nil and applyConsumableAction(self.vehicle, self.consumableKey, operation, self.amount) then
        broadcastAction(self.vehicle, self.consumableKey, operation)
    end
end

--- amount: liters for a drain (nil or negative drains everything); the new
--- operating hours for setReplacementHours.
function ADS_ConsumableActionRequestEvent.send(vehicle, consumableKey, operation, amount)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(vehicle) then
        return false
    end
    if vehicle == nil or ADS_Consumables == nil or not isRequestableOperation(operation) then
        return false
    end
    if vehicle.spec_AdvancedDamageSystem == nil and operation ~= OPERATION_SET_REPLACEMENT_HOURS
        and not isFastenerOperation(operation) and not supportsImplementAction(vehicle, operation, consumableKey) then
        return false
    end
    if isFilterOperation(operation) then
        if g_server ~= nil then
            return ADS_FieldFilters.requestServer(vehicle, consumableKey, g_localPlayer, operation == OPERATION_BEGIN_FILTER)
        elseif g_client ~= nil then
            g_client:getServerConnection():sendEvent(ADS_ConsumableActionRequestEvent.new(vehicle, consumableKey, operation))
            return true
        end
        return false
    end
    if isFastenerOperation(operation) then
        if ADS_PlayerWorkshop == nil or ADS_PlayerWorkshop.setFastenerTightenServer == nil then
            return false
        end
        if g_server ~= nil then
            return ADS_PlayerWorkshop.setFastenerTightenServer(
                vehicle,
                g_localPlayer,
                operation == OPERATION_START_TIGHTEN
            )
        elseif g_client ~= nil then
            g_client:getServerConnection():sendEvent(ADS_ConsumableActionRequestEvent.new(vehicle, consumableKey, operation))
            return true
        end
        return false
    end
    if isSpillOperation(operation) then
        if g_server ~= nil then return requestPlugWork(vehicle, consumableKey, operation, g_localPlayer) end
        if ADS_ServicePoints.getDrainBlockKey(vehicle, g_localPlayer, consumableKey) ~= nil then return false end
    end

    amount = tonumber(amount) or -1
    local resolvedOperation = getDrainOperation(vehicle, consumableKey, operation, amount, g_localPlayer)
    if resolvedOperation == nil then return false end
    if resolvedOperation == OPERATION_DRAIN and ADS_Audio ~= nil then
        -- The draining sound belongs to the vehicle that loses the fluid.
        ADS_Audio.play(vehicle, "vehicle.fluidDrain")
    end

    if g_server ~= nil then
        local changed = applyConsumableAction(vehicle, consumableKey, resolvedOperation, amount)
        if changed then
            broadcastAction(vehicle, consumableKey, resolvedOperation)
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

function ADS_ConsumableActionSyncEvent.new(vehicle, consumableKey, operation, value)
    local self = ADS_ConsumableActionSyncEvent.emptyNew()
    self.vehicle = vehicle
    self.consumableKey = consumableKey or ""
    self.operation = operation or ""
    self.value = tonumber(value) or 0
    return self
end

function ADS_ConsumableActionSyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.consumableKey)
    streamWriteString(streamId, self.operation)
    streamWriteFloat32(streamId, self.value)
end

function ADS_ConsumableActionSyncEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.consumableKey = streamReadString(streamId)
    self.operation = streamReadString(streamId)
    self.value = streamReadFloat32(streamId)
    self:run(connection)
end

function ADS_ConsumableActionSyncEvent:run(connection)
    if connection == nil or not connection:getIsServer() or self.vehicle == nil
        or not self.vehicle:getIsSynchronized()
        or not isKnownOperation(self.operation) then
        return
    end

    applySyncedAction(self.vehicle, self.consumableKey, self.operation, self.value)
    refreshDialogs(self.vehicle)
end

-- Shared with ADS_Canisters and ADS_ConsumablePack: the same dialogs follow a
-- part installed from the hands, and a part dismantled into the hands reaches
-- the clients the same way as a regular removal.
ADS_ConsumableActionEvent = {
    refreshDialogs = refreshDialogs,
    broadcastRemoval = function(vehicle, consumableKey)
        broadcastAction(vehicle, consumableKey, OPERATION_REMOVE)
    end
}
