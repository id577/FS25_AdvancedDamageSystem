-- Orders keep the carrier as the network object. Shared procedures qualify
-- their target with the implement's synchronized server ID in the same string.
-- A wrench order requests its own session in the same transaction. An
-- ordinary PLAYER order from the workshop window still waits for the worker.
-- A request refused over its price is answered with the server quote, so the
-- player confirms the price the server will charge.
ADS_WorkOrderRequestEvent = {}
local ADS_WorkOrderRequestEvent_mt = Class(ADS_WorkOrderRequestEvent, Event)

InitEventClass(ADS_WorkOrderRequestEvent, "ADS_WorkOrderRequestEvent")

-- Keep the existing string field for work-order requests. An explicit box
-- picked by a client travels as a network object ID, since Vehicle.uniqueId
-- is local. The server resolves it to its persistent box ID before quoting.
local PART_BOX_OBJECT_PREFIX = "object:"

-- Use the existing workshop string for this specific PLAYER request. Keep
-- the price, order options and part selection on their normal wire paths.
local HAND_WORK_REQUEST = "@ADS:handWork"

-- The request this client waits for: onServerQuote presents the server price,
-- description is the quote the player confirmed, logged when it is refused.
local pendingRequest = nil

ADS_WorkOrderResultEvent = {}
local ADS_WorkOrderResultEvent_mt = Class(ADS_WorkOrderResultEvent, Event)
InitEventClass(ADS_WorkOrderResultEvent, "ADS_WorkOrderResultEvent")

function ADS_WorkOrderResultEvent.emptyNew()
    return Event.new(ADS_WorkOrderResultEvent_mt)
end

function ADS_WorkOrderResultEvent.new(success, errorCode, serverQuote)
    local self = ADS_WorkOrderResultEvent.emptyNew()
    self.success = success == true
    self.errorCode = errorCode or ""
    self.serverQuote = serverQuote
    return self
end

local function writeServerQuote(streamId, quote)
    streamWriteFloat32(streamId, quote.totalPrice)
    streamWriteFloat32(streamId, quote.suppliesPrice)
    streamWriteFloat32(streamId, quote.workHours)
    streamWriteFloat32(streamId, quote.startDelayHours or 0)
    streamWriteFloat32(streamId, quote.priceMultiplier)
    streamWriteString(streamId, ADS_Utils.serializePriceLines(quote.orderLines))
    local count = math.min(#quote.procedures, 128)
    streamWriteUInt8(streamId, count)
    for index = 1, count do
        local procedure = quote.procedures[index]
        streamWriteString(streamId, procedure.type or "")
        streamWriteString(streamId, procedure.targetId or "")
        streamWriteFloat32(streamId, procedure.price or 0)
        streamWriteFloat32(streamId, procedure.materialPrice or 0)
        streamWriteFloat32(streamId, procedure.laborPrice or 0)
        streamWriteFloat32(streamId, procedure.workHours or 0)
        streamWriteString(streamId, ADS_Utils.serializePriceLines(procedure.lines))
    end
end

local function readServerQuote(streamId)
    local quote = {
        totalPrice = streamReadFloat32(streamId),
        suppliesPrice = streamReadFloat32(streamId),
        workHours = streamReadFloat32(streamId),
        startDelayHours = streamReadFloat32(streamId),
        priceMultiplier = streamReadFloat32(streamId),
        orderLines = ADS_Utils.deserializePriceLines(streamReadString(streamId)) or {},
        procedures = {}
    }
    for index = 1, streamReadUInt8(streamId) do
        quote.procedures[index] = {
            type = streamReadString(streamId),
            targetId = streamReadString(streamId),
            price = streamReadFloat32(streamId),
            materialPrice = streamReadFloat32(streamId),
            laborPrice = streamReadFloat32(streamId),
            workHours = streamReadFloat32(streamId),
            lines = ADS_Utils.deserializePriceLines(streamReadString(streamId))
        }
    end
    return quote
end

function ADS_WorkOrderResultEvent:writeStream(streamId, connection)
    streamWriteBool(streamId, self.success)
    streamWriteString(streamId, self.errorCode)
    streamWriteBool(streamId, self.serverQuote ~= nil)
    if self.serverQuote ~= nil then
        writeServerQuote(streamId, self.serverQuote)
    end
end

function ADS_WorkOrderResultEvent:readStream(streamId, connection)
    self.success = streamReadBool(streamId)
    self.errorCode = streamReadString(streamId)
    if streamReadBool(streamId) then
        self.serverQuote = readServerQuote(streamId)
    end
    self:run(connection)
end

function ADS_WorkOrderResultEvent:run(connection)
    if not connection:getIsServer() then
        return
    end
    local request = pendingRequest
    pendingRequest = nil
    local dialog = ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.INSTANCE or nil
    if dialog ~= nil and dialog.isDialogOpen then
        if self.success then
            if dialog.clearOrderSelection ~= nil then
                dialog:clearOrderSelection()
            end
        else
            dialog.workOrderRequestPending = false
            if self.errorCode == "priceChanged" then
                -- The quote drifted while the request was in flight: rebuild
                -- the window so the player sees the current prices.
                dialog:updateScreen()
                dialog:buildServiceData()
                dialog:setupServiceLists()
                dialog:refreshOrderSummary()
            end
        end
        dialog:syncOrderControls()
    end
    if self.serverQuote ~= nil and request ~= nil then
        if request.description ~= nil then
            Logging.info("%s", "[ADS] Work order price mismatch: client " .. request.description
                .. " | server " .. ADS_Maintenance.describeOrderQuote(nil, self.serverQuote))
        end
        if request.onServerQuote ~= nil and request.onServerQuote(self.serverQuote) then
            return
        end
    end
    if not self.success then
        local key = "ads_ws_error_" .. tostring(self.errorCode)
        local message = g_i18n:getText(key)
        if message == nil or message == "" or message == key then
            message = tostring(self.errorCode ~= "" and self.errorCode or "Unable to update work order")
        end
        InfoDialog.show(message)
    end
end

function ADS_WorkOrderRequestEvent.emptyNew()
    return Event.new(ADS_WorkOrderRequestEvent_mt)
end

-- expectedTotalPrice is the order total the client showed in the confirmation
-- window; the server refuses to charge a different sum. It is optional:
-- internal callers skip the price comparison.
function ADS_WorkOrderRequestEvent.new(vehicle, workshopType, descriptors, resetServiceInterval, followUpRepair, followUpMaintenance, expectedTotalPrice, orderOptions)
    local self = ADS_WorkOrderRequestEvent.emptyNew()
    self.vehicle = vehicle
    self.workshopType = workshopType
    self.descriptors = descriptors or {}
    self.resetServiceInterval = resetServiceInterval == true
    self.followUpRepair = math.max(math.min(
        math.floor(tonumber(followUpRepair) or 0),
        2
    ), 0)
    self.followUpMaintenance = math.max(math.min(
        math.floor(tonumber(followUpMaintenance) or 0),
        3
    ), 0)
    self.expectedTotalPrice = tonumber(expectedTotalPrice)
    self.orderOptions = orderOptions or {}
    return self
end

function ADS_WorkOrderRequestEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.startHandWork and HAND_WORK_REQUEST or self.workshopType or "")
    streamWriteBool(streamId, self.resetServiceInterval)
    streamWriteUInt16(streamId, math.min(#self.descriptors, 128))
    for index = 1, math.min(#self.descriptors, 128) do
        local descriptor = self.descriptors[index]
        local procedureType = descriptor.type or ""
        local targetId = descriptor.targetId or ""
        if descriptor.attachmentId ~= nil then
            if ADS_Maintenance.ATTACHMENT_TARGET_KINDS[procedureType] ~= nil then
                targetId = targetId .. "@" .. descriptor.attachmentId
            else
                -- Reject the entire draft instead of silently ordering carrier work.
                procedureType = ""
            end
        end
        streamWriteString(streamId, procedureType)
        streamWriteString(streamId, targetId)
        streamWriteString(streamId, descriptor.partType or "")
        streamWriteString(streamId, descriptor.consumableQuality or "")
        streamWriteUInt8(streamId, math.max(math.min(
            math.floor(tonumber(descriptor.inspectionLevel) or 0),
            255
        ), 0))
        local partBoxId = descriptor.partBoxId
        if descriptor.partBox ~= nil then
            partBoxId = PART_BOX_OBJECT_PREFIX .. tostring(NetworkUtil.getObjectId(descriptor.partBox) or 0)
        end
        streamWriteString(streamId, partBoxId or "")
    end
    streamWriteUInt8(streamId, self.followUpRepair)
    streamWriteUInt8(streamId, self.followUpMaintenance)
    -- Prices are never negative, so -1 marks "no expected price sent".
    streamWriteFloat32(streamId, self.expectedTotalPrice or -1)
    streamWriteUInt8(streamId, math.min(#self.orderOptions, 16))
    for index = 1, math.min(#self.orderOptions, 16) do
        streamWriteString(streamId, tostring(self.orderOptions[index] or ""))
    end
end

function ADS_WorkOrderRequestEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.workshopType = streamReadString(streamId)
    if self.workshopType == HAND_WORK_REQUEST then
        self.workshopType = AdvancedDamageSystem.WORKSHOP.PLAYER
        self.startHandWork = true
    end
    self.resetServiceInterval = streamReadBool(streamId)
    self.descriptors = {}
    self.hasMissingPartBox = false
    self.hasInvalidAttachment = false
    local count = math.min(streamReadUInt16(streamId), 128)
    for _ = 1, count do
        local descriptor = {
            type = streamReadString(streamId),
            targetId = streamReadString(streamId),
            partType = streamReadString(streamId),
            consumableQuality = streamReadString(streamId),
            inspectionLevel = streamReadUInt8(streamId),
            partBoxId = streamReadString(streamId)
        }
        -- Leave custom operation IDs intact. An empty suffix must not bind
        -- an inspection to whichever implement is attached at receipt time.
        local targetId, attachmentId = string.match(descriptor.targetId, "^([^@]*)@(.*)$")
        if attachmentId ~= nil and ADS_Maintenance.ATTACHMENT_TARGET_KINDS[descriptor.type] ~= nil then
            if attachmentId == "" then
                self.hasInvalidAttachment = true
            else
                descriptor.targetId = targetId
                descriptor.attachmentId = attachmentId
            end
        end
        if descriptor.partType == "" then
            descriptor.partType = nil
        end
        if descriptor.consumableQuality == "" then
            descriptor.consumableQuality = nil
        end
        if descriptor.partBoxId == "" then
            descriptor.partBoxId = nil
        else
            local objectId = tonumber(string.match(descriptor.partBoxId, "^" .. PART_BOX_OBJECT_PREFIX .. "(%d+)$"))
            if objectId ~= nil then
                local box = objectId > 0 and objectId <= 0xFFFFFFFF and NetworkUtil.getObject(objectId) or nil
                if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(box)
                    and not box.isDeleted and box.uniqueId ~= nil and box.uniqueId ~= "" then
                    descriptor.partBoxId = box.uniqueId
                else
                    self.hasMissingPartBox = true
                end
            end
        end
        self.descriptors[#self.descriptors + 1] = descriptor
    end
    self.followUpRepair = math.max(math.min(streamReadUInt8(streamId), 2), 0)
    self.followUpMaintenance = math.max(math.min(streamReadUInt8(streamId), 3), 0)
    local expectedTotalPrice = streamReadFloat32(streamId)
    self.expectedTotalPrice = expectedTotalPrice >= 0 and expectedTotalPrice or nil
    self.orderOptions = {}
    local optionCount = math.min(streamReadUInt8(streamId), 16)
    for _ = 1, optionCount do
        local optionId = streamReadString(streamId)
        if optionId ~= "" then
            self.orderOptions[#self.orderOptions + 1] = optionId
        end
    end
    if self.workshopType == "" then
        self.workshopType = nil
    end
    self:run(connection)
end

-- The farm of the sender when it may order work on the vehicle: the owner,
-- or any farm for an inspection of a listed UEY vehicle (its customer).
local function getRequestFarmId(connection, vehicle, workshopType)
    if connection:getIsServer() or vehicle == nil or not vehicle:getIsSynchronized()
        or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return nil
    end
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    if farm == nil then
        return nil
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return ADS_UsedVehicles.canFarmOrderInspection(vehicle, farm.farmId) and farm.farmId or nil
    end
    return (farm.farmId == vehicle:getOwnerFarmId()
        or (ADS_Workshop.canSubmitAsFarm ~= nil
            and ADS_Workshop.canSubmitAsFarm(vehicle, workshopType, farm.farmId))) and farm.farmId or nil
end

function ADS_WorkOrderRequestEvent:submit(connection, farmId)
    local workshopType, reason = ADS_Workshop.resolveRequestedType(
        self.vehicle,
        self.workshopType,
        connection
    )
    if workshopType == nil then
        return false, reason
    end
    if self.hasMissingPartBox then
        return false, "playerPartRequired"
    end
    if self.hasInvalidAttachment then
        return false, "actionNotFound"
    end
    if self.startHandWork and (workshopType ~= AdvancedDamageSystem.WORKSHOP.PLAYER
        or #self.descriptors ~= 1 or not ADS_PlayerWorkshop.isHandWorkProcedure(self.descriptors[1])) then
        return false, "actionNotFound"
    end
    return self.vehicle:submitWorkOrder(
        workshopType,
        self.descriptors,
        self.resetServiceInterval,
        self.followUpRepair,
        self.followUpMaintenance,
        self.expectedTotalPrice,
        self.orderOptions,
        farmId
    )
end

-- Written only on a refusal. A client repeating the same request does not
-- repeat the line.
local lastMismatch = nil
local function logPriceMismatch(request, serverQuote)
    local message = string.format("[ADS] Work order price mismatch: %s, %s, client total=%.2f | server %s",
        tostring(request.vehicle.configFileName), tostring(request.workshopType),
        request.expectedTotalPrice or 0, ADS_Maintenance.describeOrderQuote(request.vehicle, serverQuote))
    if message ~= lastMismatch then
        lastMismatch = message
        Logging.info("%s", message)
    end
end

function ADS_WorkOrderRequestEvent:run(connection)
    local farmId = getRequestFarmId(connection, self.vehicle, self.workshopType)
    if farmId ~= nil then
        local success, result, serverQuote
        if ADS_UsedVehicles ~= nil then
            success, result, serverQuote = ADS_UsedVehicles.runAsCustomer(self.vehicle, farmId, self.submit, self, connection, farmId)
        else
            success, result, serverQuote = self:submit(connection, farmId)
        end
        if serverQuote ~= nil then
            logPriceMismatch(self, serverQuote)
            -- Identical settings are the precondition of equal quotes: repair a
            -- client that missed them before it reads the refusal.
            ADS_SettingsSyncEvent.synchronize(connection)
        end
        connection:sendEvent(ADS_WorkOrderResultEvent.new(
            success,
            success and "" or tostring(result or "workOrderFailed"),
            serverQuote
        ))
        if success and self.startHandWork then
            ADS_PlayerWorkshop.onSessionRequest(self.vehicle, true, "", connection, result.id)
        end
    elseif not connection:getIsServer() then
        connection:sendEvent(ADS_WorkOrderResultEvent.new(false, "permissionDenied"))
    end
end

function ADS_WorkOrderRequestEvent.sendHandWork(vehicle, descriptor)
    if g_client ~= nil then
        local request = ADS_WorkOrderRequestEvent.new(vehicle, AdvancedDamageSystem.WORKSHOP.PLAYER, {descriptor}, false)
        request.startHandWork = true
        g_client:getServerConnection():sendEvent(request)
    end
end

--- onServerQuote(quote) presents the server price of a refused request
--- and returns true when it opened a new confirmation.
function ADS_WorkOrderRequestEvent.send(vehicle, workshopType, descriptors, resetServiceInterval, followUpRepair, followUpMaintenance, expectedTotalPrice, orderOptions, onServerQuote, description)
    if g_client ~= nil then
        pendingRequest = {onServerQuote = onServerQuote, description = description}
        g_client:getServerConnection():sendEvent(
            ADS_WorkOrderRequestEvent.new(
                vehicle,
                workshopType,
                descriptors,
                resetServiceInterval,
                followUpRepair,
                followUpMaintenance,
                expectedTotalPrice,
                orderOptions
            )
        )
    end
end
