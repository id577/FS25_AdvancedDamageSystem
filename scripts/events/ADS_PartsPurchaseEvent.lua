-- Parts menu purchase: the client sends the order and the total it showed,
-- the server checks the buyer and runs ADS_PartsShop.purchase, the result
-- goes back to the buyer only (for a packed order once the pallets and
-- parts have loaded, with the parts that could not be delivered and the
-- amount refunded). The order is for a vehicle, or for a model in
-- the vehicle shop: then only the store item travels, and the server builds
-- the model target from its own store data.

ADS_PartsPurchaseEvent = {}
local ADS_PartsPurchaseEvent_mt = Class(ADS_PartsPurchaseEvent, Event)
InitEventClass(ADS_PartsPurchaseEvent, "ADS_PartsPurchaseEvent")

ADS_PartsPurchaseResultEvent = {}
local ADS_PartsPurchaseResultEvent_mt = Class(ADS_PartsPurchaseResultEvent, Event)
InitEventClass(ADS_PartsPurchaseResultEvent, "ADS_PartsPurchaseResultEvent")

-- Stream bound of the order lines; ADS_PartsShop limits the parts count.
local MAX_LINES = 64

-- ==========================================================
--                          RESULT
-- ==========================================================

function ADS_PartsPurchaseResultEvent.emptyNew()
    return Event.new(ADS_PartsPurchaseResultEvent_mt)
end

--- failedUnits: parts of a packed order that could not be delivered;
--- refund: the amount refunded for them and for pallets that could not be
--- made; unpackedUnits: parts of such pallets delivered unpacked.
function ADS_PartsPurchaseResultEvent.new(success, errorCode, units, failedUnits, refund, unpackedUnits)
    local self = ADS_PartsPurchaseResultEvent.emptyNew()
    self.success = success == true
    self.errorCode = errorCode or ""
    self.units = math.max(math.min(math.floor(tonumber(units) or 0), 65535), 0)
    self.failedUnits = math.max(math.min(math.floor(tonumber(failedUnits) or 0), self.units), 0)
    self.refund = math.max(tonumber(refund) or 0, 0)
    self.unpackedUnits = math.max(math.min(math.floor(tonumber(unpackedUnits) or 0), self.units), 0)
    return self
end

function ADS_PartsPurchaseResultEvent:writeStream(streamId, connection)
    streamWriteBool(streamId, self.success)
    streamWriteString(streamId, self.errorCode)
    streamWriteUInt16(streamId, self.units)
    streamWriteUInt16(streamId, self.failedUnits)
    streamWriteFloat32(streamId, self.refund)
    streamWriteUInt16(streamId, self.unpackedUnits)
end

function ADS_PartsPurchaseResultEvent:readStream(streamId, connection)
    self.success = streamReadBool(streamId)
    self.errorCode = streamReadString(streamId)
    self.units = streamReadUInt16(streamId)
    self.failedUnits = streamReadUInt16(streamId)
    self.refund = streamReadFloat32(streamId)
    self.unpackedUnits = streamReadUInt16(streamId)
    self:run(connection)
end

function ADS_PartsPurchaseResultEvent:run(connection)
    if ADS_PartsDialog ~= nil and ADS_PartsDialog.onPurchaseResult ~= nil then
        ADS_PartsDialog.onPurchaseResult(self.success, self.errorCode, self.units, self.failedUnits, self.refund,
            self.unpackedUnits)
    end
end

-- ==========================================================
--                          REQUEST
-- ==========================================================

function ADS_PartsPurchaseEvent.emptyNew()
    return Event.new(ADS_PartsPurchaseEvent_mt)
end

--- vehicle: the vehicle the parts are for, or nil with modelTarget (a model
--- in the vehicle shop, ADS_PartsShop.createModelTarget). items:
--- {{componentId, tier, count, grade}, ...}; expectedTotal: the total shown.
-- Preserve the delivery byte: 1..3 loose, 4..6 packed (4 was packed pickup).
local PACKED_OFFSET = 3

--- delivery: {kind, placeable, packaged} of ADS_PartsShop.DELIVERY (default: the shop).
function ADS_PartsPurchaseEvent.new(vehicle, items, expectedTotal, modelTarget, delivery)
    local self = ADS_PartsPurchaseEvent.emptyNew()
    self.vehicle = vehicle
    self.items = items or {}
    self.expectedTotal = tonumber(expectedTotal) or 0
    self.deliveryKind = delivery ~= nil and tonumber(delivery.kind) or ADS_PartsShop.DELIVERY.STORE
    self.packaged = delivery ~= nil and delivery.packaged == true
    self.deliveryPlaceable = delivery ~= nil and delivery.placeable or nil
    if modelTarget ~= nil then
        self.xmlFilename = modelTarget.configFileName
    end
    return self
end

local function clampUInt16(value)
    return math.max(math.min(math.floor(tonumber(value) or 0), 65535), 0)
end


function ADS_PartsPurchaseEvent:writeStream(streamId, connection)
    local isShop = self.xmlFilename ~= nil
    streamWriteBool(streamId, isShop)
    if isShop then
        streamWriteString(streamId, NetworkUtil.convertToNetworkFilename(self.xmlFilename))
    else
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
    end
    local count = math.min(#self.items, MAX_LINES)
    streamWriteUInt8(streamId, count)
    for index = 1, count do
        local item = self.items[index]
        streamWriteString(streamId, tostring(item.componentId or ""))
        streamWriteString(streamId, tostring(item.tier or ""))
        streamWriteString(streamId, tostring(item.grade or ""))
        streamWriteUInt16(streamId, clampUInt16(item.count))
    end
    streamWriteFloat32(streamId, self.expectedTotal)
    streamWriteUInt8(streamId, self.deliveryKind + (self.packaged and PACKED_OFFSET or 0))
    if self.deliveryKind == ADS_PartsShop.DELIVERY.WORKSHOP then
        NetworkUtil.writeNodeObject(streamId, self.deliveryPlaceable)
    end
end

function ADS_PartsPurchaseEvent:readStream(streamId, connection)
    if streamReadBool(streamId) then
        self.xmlFilename = NetworkUtil.convertFromNetworkFilename(streamReadString(streamId))
    else
        self.vehicle = NetworkUtil.readNodeObject(streamId)
    end
    self.items = {}
    local count = math.min(streamReadUInt8(streamId), MAX_LINES)
    for _ = 1, count do
        self.items[#self.items + 1] = {
            componentId = streamReadString(streamId),
            tier = streamReadString(streamId),
            grade = streamReadString(streamId),
            count = streamReadUInt16(streamId)
        }
    end
    self.expectedTotal = streamReadFloat32(streamId)
    local code = streamReadUInt8(streamId)
    self.packaged = code > PACKED_OFFSET
    self.deliveryKind = self.packaged and code - PACKED_OFFSET or code
    if self.deliveryKind == ADS_PartsShop.DELIVERY.WORKSHOP then
        self.deliveryPlaceable = NetworkUtil.readNodeObject(streamId)
    end
    self:run(connection)
end

-- Model target from the server's own store data; unknown models are refused.
local function getModelTarget(xmlFilename)
    local storeItem = xmlFilename ~= nil and g_storeManager:getItemByXMLFilename(xmlFilename) or nil
    return ADS_PartsShop.createModelTarget(storeItem)
end

-- The connection identifies the paying farm. Vehicle orders require
-- ownership or an active service partnership.
local function getBuyerFarmId(connection, vehicle, isShop)
    if connection:getIsServer() then
        return nil
    end
    if not isShop and (vehicle == nil or vehicle.isDeleted or not ADS_PartsShop.supportsVehicle(vehicle)
        or (vehicle.getIsSynchronized ~= nil and not vehicle:getIsSynchronized())) then
        return nil
    end
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local farm = g_farmManager:getFarmByUserId(userId)
    local farmId = farm ~= nil and farm.farmId or nil
    if farmId == nil or farmId == FarmManager.SPECTATOR_FARM_ID then
        return nil
    end
    if not isShop and vehicle:getOwnerFarmId() ~= farmId and not ADS_Workshop.hasServicePartner(vehicle, farmId) then
        return nil
    end
    if g_currentMission.getHasPlayerPermission ~= nil
        and not g_currentMission:getHasPlayerPermission(Farm.PERMISSION.BUY_VEHICLE, connection, farmId) then
        return nil
    end
    return farmId
end

function ADS_PartsPurchaseEvent:run(connection)
    local isShop = self.xmlFilename ~= nil
    local farmId = getBuyerFarmId(connection, self.vehicle, isShop)
    local modelTarget = isShop and getModelTarget(self.xmlFilename) or nil
    local success, result, deferred = false, ADS_PartsShop.ERRORS.NO_PERMISSION, false
    -- A packed order answers once its pallets have loaded.
    local function onPackaged(units, failedUnits, refund, unpackedUnits)
        -- The pallets load after this request returns: the buyer may have
        -- left by then (refunds are already booked on the server).
        if connection.getIsConnected ~= nil and not connection:getIsConnected() then
            return
        end
        connection:sendEvent(ADS_PartsPurchaseResultEvent.new(true, "", units, failedUnits, refund, unpackedUnits))
    end
    if isShop and modelTarget == nil then
        result = ADS_PartsShop.ERRORS.INVALID
    elseif farmId ~= nil then
        success, result, deferred = ADS_PartsShop.purchase(isShop and nil or self.vehicle, self.items, farmId,
            self.expectedTotal, modelTarget, {kind = self.deliveryKind, placeable = self.deliveryPlaceable, packaged = self.packaged},
            onPackaged)
    end
    if success and deferred then
        return
    end
    connection:sendEvent(ADS_PartsPurchaseResultEvent.new(
        success,
        success and "" or tostring(result or ADS_PartsShop.ERRORS.INVALID),
        success and result or 0
    ))
end

function ADS_PartsPurchaseEvent.send(vehicle, items, expectedTotal, modelTarget, delivery)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_PartsPurchaseEvent.new(vehicle, items, expectedTotal,
            modelTarget, delivery))
    end
end
