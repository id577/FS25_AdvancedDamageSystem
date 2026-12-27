-- ==========================================================
--                     ITEM OBJECT STORAGE
-- ==========================================================
-- Vanilla pallet storage retains fill units and configurations, but not
-- specialization save data. Keep one XML snapshot on each stored ADS item,
-- using the existing specialization writers and readers: parts
-- identity/condition, battery/filter state, drum positions, counts and material cost.
-- Stock fill-based items (grease, fluids and tools) keep their native path.
-- Stored ADS pallets without a fill level report zero to inventory mods
-- (Time Saving Stock Check and Net Worth Tracker), including legacy saves.
-- Saved tool box items are reserved before the first server update can park them.
-- Snapshots contain only ADS specialization nodes, never scene positions,
-- farm ownership or network/holder ids. Native storage still owns spawning.
-- Grouping: equal-looking items (same XML, fill and configurations) are one
-- storage entry only when their snapshots match too, so parts of different
-- vehicles, tiers or condition and packs with different counts stay apart
-- and the withdrawal dialog issues exactly what the entry shows.
-- Shelf display copies load the entry's snapshot as well, marked as display
-- (isDisplayCopy): they look like the stored item but never become usable
-- items (readers keep them out of handover and use). Actual withdrawals
-- restore state before initialization and use the existing vehicle streams.
-- Stored batteries share one air sample per storage placeable. Apply the
-- difference from outdoor self-discharge only on save or withdrawal.
-- Network: the stored object stream (storage entries for clients, which
-- spawn their own display copies) carries the snapshot after the native
-- data; both sides run the same mod version.

ADS_ObjectStorage = ADS_ObjectStorage or {}
local M = ADS_ObjectStorage
local MOD_NAME = g_currentModName
local MOD_DIRECTORY = g_currentModDirectory
local SPEC_PREFIX = MOD_NAME .. "."
local VEHICLE_KEY = "vehicles.vehicle(0)"
local SAVE_SUFFIX = "." .. MOD_NAME .. ".adsObjectStorage#state"
local LOAD_PARAMETER = "adsObjectStorageState"
-- Stream strings are length-limited; a larger snapshot is not sent (the
-- client display then falls back to the native preview).
local MAX_STREAM_STATE_LENGTH = 60000
local unpackValues = unpack or table.unpack
local loadingSnapshot
local installed = false

local function pack(...)
    return {n = select("#", ...), ...}
end

local function normalizeFilename(filename)
    if type(filename) ~= "string" then return "" end
    if NetworkUtil ~= nil and NetworkUtil.convertFromNetworkFilename ~= nil then
        filename = NetworkUtil.convertFromNetworkFilename(filename)
    end
    return string.lower(filename):gsub("\\", "/")
end

local ITEM_DIRECTORY = normalizeFilename(MOD_DIRECTORY .. "objects/")
local BATTERY_KEY = VEHICLE_KEY .. "." .. SPEC_PREFIX .. "adsConsumablePack"
local batteryShelves = setmetatable({}, {__mode = "kv"})

local function isModItem(vehicle)
    local filename = normalizeFilename(vehicle ~= nil and vehicle.configFileName or nil)
    return filename:sub(1, #ITEM_DIRECTORY) == ITEM_DIRECTORY
end

-- Native groups have no stable individual slot. Use the centre of the
-- first storage area rather than a display copy or the pickup trigger.
local function shelfAir(storage)
    if not ADS_RoomHeating or not ADS_RoomHeating.active then return end
    local areas = storage.spec_objectStorage and storage.spec_objectStorage.storageArea
    local area = areas and areas.area and areas.area[1]
    if area then
        local x, y, z = getWorldTranslation(area.startNode)
        local x2, y2, z2 = getWorldTranslation(area.endNode)
        return ADS_RoomHeating.getStorageTemperature((x+x2)/2, (y+y2)/2, (z+z2)/2)
    end
    if storage.rootNode and storage.rootNode ~= 0 then
        return ADS_RoomHeating.getStorageTemperature(getWorldTranslation(storage.rootNode))
    end
end

local function sampleShelf(storage, clock, exposure, months)
    local last = clock.batteryStorageExposure
    if exposure == nil or exposure == last then return end
    local delta = ADS_Electrical.sampleBatteryStorage(clock, exposure, months, shelfAir(storage))
    if last and exposure > last then
        clock.adjustment = clock.adjustment + (delta - (exposure - last))
    end
end

function M.updateBatteryShelves(exposure, months)
    for storage, clock in pairs(batteryShelves) do
        if not storage.isDeleted and not storage.isDeleting then
            sampleShelf(storage, clock, exposure, months)
        end
    end
end

local function trackBattery(object, storage)
    if not g_server or not object.adsItemState
            or normalizeFilename(object:getXMLFilename()) ~= ITEM_DIRECTORY .. "battery/battery.xml" then return end
    local clock = batteryShelves[storage] or {adjustment = 0}
    batteryShelves[storage] = clock
    sampleShelf(storage, clock, ADS_Electrical.getStorageExposure())
    -- Only battery entries hold the clock alive. Later deposits must not
    -- inherit any heating that happened before they arrived.
    object.adsBatteryShelf, object.adsBatteryStart = clock, clock.adjustment
end

-- Keep the live snapshot immutable for native grouping and display copies.
-- A saved or withdrawn copy uses the existing SOC and global timestamp,
-- so a reload needs neither a shelf history nor an extra network field.
local function settledSnapshot(object, storage)
    local clock = object.adsBatteryShelf
    if not clock then return object.adsItemState end
    sampleShelf(storage, clock, ADS_Electrical.getStorageExposure())
    local adjustment = clock.adjustment - object.adsBatteryStart
    if adjustment == 0 then return object.adsItemState end
    local handle = loadXMLFileFromMemory("adsStoredBattery", object.adsItemState)
    if not handle or handle == 0 then return object.adsItemState end
    local xml = XMLFile.new("adsStoredBattery", "", handle, Vehicle.xmlSchemaSavegame)
    local ok, result = pcall(function()
        local start = xml:getValue(BATTERY_KEY .. "#batteryStorageExposure", 0)
        local soc = xml:getValue(BATTERY_KEY .. "#soc")
        if not soc then return object.adsItemState end
        local elapsed = math.max(0, clock.batteryStorageExposure - start + adjustment)
        local health = xml:getValue(BATTERY_KEY .. "#health", 1)
        xml:setValue(BATTERY_KEY .. "#soc", ADS_Electrical.getExposedBatterySoc(soc, health, elapsed))
        xml:setValue(BATTERY_KEY .. "#batteryStorageExposure", clock.batteryStorageExposure)
        return saveXMLFileToMemory(xml.handle)
    end)
    xml:delete()
    if not ok then error(result, 0) end
    return result or object.adsItemState
end

local function captureState(vehicle)
    if not isModItem(vehicle) then return nil end
    local writers = {}
    for id, specialization in pairs(vehicle.specializations or {}) do
        local name = vehicle.specializationNames[id]
        if type(name) == "string" and name:sub(1, #SPEC_PREFIX) == SPEC_PREFIX
            and specialization.saveToXMLFile ~= nil then
            writers[#writers + 1] = {name = name, specialization = specialization}
        end
    end
    if #writers == 0 then return nil end
    -- A stable order lets equal item states serialize consistently.
    table.sort(writers, function(a, b) return a.name < b.name end)
    local xmlFile = XMLFile.create("adsStoredItem", "", "vehicles", Vehicle.xmlSchemaSavegame)
    assert(xmlFile ~= nil, "ADS: could not capture item state before storage")
    local ok, state = pcall(function()
        for _, writer in ipairs(writers) do
            writer.specialization.saveToXMLFile(vehicle, xmlFile, VEHICLE_KEY .. "." .. writer.name, {})
        end
        return saveXMLFileToMemory(xmlFile.handle)
    end)
    xmlFile:delete()
    if not ok then error(state, 0) end
    assert(type(state) == "string" and state ~= "", "ADS: empty item state before storage")
    return state
end

-- Called by ADS item readers only; vanilla transforms, ownership, fill and
-- configurations must keep reading the storage's own loading data.
function M.getSavegame(vehicle, savegame)
    local loadingData = vehicle.vehicleLoadingData
    local snapshot = loadingData ~= nil and loadingData:getCustomParameter(LOAD_PARAMETER) or nil
    if snapshot == nil or normalizeFilename(vehicle.configFileName) ~= snapshot.filename then
        return savegame
    end
    vehicle.adsObjectStorageDisplay = snapshot.isDisplay == true
    if vehicle.adsObjectStorageSavegame == nil then
        local handle = loadXMLFileFromMemory("adsStoredItem", snapshot.state)
        assert(handle ~= nil and handle ~= 0, "ADS: could not restore stored item state")
        local xmlFile = XMLFile.new("adsStoredItem", "", handle, Vehicle.xmlSchemaSavegame)
        vehicle.adsObjectStorageSavegame = {xmlFile = xmlFile, key = VEHICLE_KEY}
    end
    return vehicle.adsObjectStorageSavegame
end

-- Shelf display copy of a stored item: shows the stored state, never usable.
function M.isDisplayCopy(vehicle)
    return vehicle ~= nil and vehicle.adsObjectStorageDisplay == true
end

local function releaseSavegame(vehicle)
    local savegame = vehicle.adsObjectStorageSavegame
    if savegame ~= nil then
        vehicle.adsObjectStorageSavegame = nil
        savegame.xmlFile:delete()
    end
end

local function canStoreObject(storage, original, vehicle, ...)
    if isModItem(vehicle) then
        if vehicle.getIsInUse ~= nil and vehicle:getIsInUse() then return false end
        if ADS_Canisters ~= nil and ADS_Canisters.isParked ~= nil
            and ADS_Canisters.isParked(vehicle) then return false end
        if ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.isPendingItem(vehicle) then return false end
    end
    return original(storage, vehicle, ...)
end

local function ensurePalletFillLevel(object)
    local attributes = type(object) == "table" and object.palletAttributes
    -- Tools such as jumper cables have no fill unit. Leave the type unset
    -- so the storage does not treat them as a particular commodity.
    if attributes and attributes.fillLevel == nil and isModItem(attributes) then
        attributes.fillLevel = 0
    end
end

-- The native record has one fluid per item. A drum pallet reports the litres
-- of all drums under the fluid of its first filled one; the snapshot restores
-- the exact contents of every drum.
local function setDrumPalletFill(object, contents, liters)
    local attributes = type(object) == "table" and object.palletAttributes
    if not attributes then return end
    attributes.fillLevel = liters
    if contents ~= nil then attributes.fillType = contents end
end

local function addToStorage(object, original, storage, vehicle, ...)
    -- Capture before vanilla deletes the world item. Each abstract object
    -- owns its state even when native storage groups equal-looking pallets.
    object.adsItemState = captureState(vehicle)
    local isDrumPallet = ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getDrums(vehicle) ~= nil
    local contents, liters
    if isDrumPallet then contents, liters = ADS_BarrelPallet.getContents(vehicle) end
    local results = pack(original(object, storage, vehicle, ...))
    trackBattery(object, storage)
    if isDrumPallet then setDrumPalletFill(object, contents, liters) end
    ensurePalletFillLevel(object)
    return unpackValues(results, 1, results.n)
end

local function saveToXMLFile(object, original, storage, xmlFile, key, ...)
    local results = pack(original(object, storage, xmlFile, key, ...))
    if object.adsItemState ~= nil then
        xmlFile:setValue(key .. SAVE_SUFFIX, settledSnapshot(object, storage))
    end
    return unpackValues(results, 1, results.n)
end

local function loadFromXMLFile(storage, original, xmlFile, key, ...)
    local objects = storage.spec_objectStorage.storedObjects
    local firstNewIndex = #objects + 1
    local results = pack(original(storage, xmlFile, key, ...))
    local object = objects[firstNewIndex]
    for i = firstNewIndex, #objects do
        ensurePalletFillLevel(objects[i])
    end
    local state = xmlFile:getValue(key .. SAVE_SUFFIX)
    if object ~= nil and type(state) == "string" and state ~= "" then
        object.adsItemState = state
        trackBattery(object, storage)
    end
    return unpackValues(results, 1, results.n)
end

local function removeFromStorage(object, original, storage, ...)
    if object.adsItemState == nil then return original(object, storage, ...) end
    -- Native withdrawal constructs VehicleLoadingData synchronously, then
    -- loads asynchronously. Tag the loader, not a filename-wide queue, so
    -- simultaneous withdrawals retain the right per-instance snapshot.
    local previous = loadingSnapshot
    loadingSnapshot = {state = settledSnapshot(object, storage), filename = normalizeFilename(object:getXMLFilename())}
    local results = pack(pcall(original, object, storage, ...))
    loadingSnapshot = previous
    if not results[1] then error(results[2], 0) end
    return unpackValues(results, 2, results.n)
end

-- Native identity first; ADS items additionally need the same snapshot
-- (nil == nil keeps legacy and foreign items grouped as before).
local function getIsIdentical(object, original, other, ...)
    if not original(object, other, ...) then return false end
    return other == nil or object.adsItemState == other.adsItemState
end

-- Display copies are constructed synchronously like withdrawals, loaded later.
local function spawnVisualObjects(object, original, ...)
    if object.adsItemState == nil then return original(object, ...) end
    local previous = loadingSnapshot
    loadingSnapshot = {state = object.adsItemState, filename = normalizeFilename(object:getXMLFilename()),
        isDisplay = true}
    local results = pack(pcall(original, object, ...))
    loadingSnapshot = previous
    if not results[1] then error(results[2], 0) end
    return unpackValues(results, 2, results.n)
end

local function writeStream(object, original, streamId, connection, ...)
    local results = pack(original(object, streamId, connection, ...))
    local state = object.adsItemState
    local send = type(state) == "string" and #state <= MAX_STREAM_STATE_LENGTH
    streamWriteBool(streamId, send)
    if send then streamWriteString(streamId, state) end
    return unpackValues(results, 1, results.n)
end

local function readStream(original, streamId, connection, ...)
    local results = pack(original(streamId, connection, ...))
    local state = streamReadBool(streamId) and streamReadString(streamId) or nil
    local object = results[1]
    ensurePalletFillLevel(object)
    if type(object) == "table" and state ~= nil and state ~= "" then
        object.adsItemState = state
    end
    return unpackValues(results, 1, results.n)
end

function M.installHooks()
    if installed then return true end
    local classes = PlaceableObjectStorage ~= nil and PlaceableObjectStorage.ABSTRACT_OBJECTS_BY_CLASS_NAME or nil
    local objectClass = classes ~= nil and classes.Vehicle or nil
    if objectClass == nil or Placeable.xmlSchemaSavegame == nil then return false end

    Placeable.xmlSchemaSavegame:register(XMLValueType.STRING,
        "placeables.placeable(?).objectStorage.object(?)" .. SAVE_SUFFIX, "ADS item specialization state")
    objectClass.canStoreObject = Utils.overwrittenFunction(objectClass.canStoreObject, canStoreObject)
    objectClass.addToStorage = Utils.overwrittenFunction(objectClass.addToStorage, addToStorage)
    objectClass.saveToXMLFile = Utils.overwrittenFunction(objectClass.saveToXMLFile, saveToXMLFile)
    objectClass.loadFromXMLFile = Utils.overwrittenFunction(objectClass.loadFromXMLFile, loadFromXMLFile)
    objectClass.removeFromStorage = Utils.overwrittenFunction(objectClass.removeFromStorage, removeFromStorage)
    if objectClass.getIsIdentical ~= nil then
        objectClass.getIsIdentical = Utils.overwrittenFunction(objectClass.getIsIdentical, getIsIdentical)
    end
    if objectClass.spawnVisualObjects ~= nil then
        objectClass.spawnVisualObjects = Utils.overwrittenFunction(objectClass.spawnVisualObjects, spawnVisualObjects)
    end
    -- Both stream sides or neither: a one-sided hook would desync the packet.
    if objectClass.writeStream ~= nil and objectClass.readStream ~= nil then
        objectClass.writeStream = Utils.overwrittenFunction(objectClass.writeStream, writeStream)
        local originalRead = objectClass.readStream
        objectClass.readStream = function(...) return readStream(originalRead, ...) end
    end

    local originalNew = VehicleLoadingData.new
    VehicleLoadingData.new = function(...)
        local data = originalNew(...)
        if loadingSnapshot ~= nil then data:setCustomParameter(LOAD_PARAMETER, loadingSnapshot) end
        return data
    end
    -- Readers may need the same XML through onLoadFinished. Release it after
    -- the native completion callback, including immediate display disposal;
    -- deletion also covers cancelled or failed vehicle loads.
    Vehicle.loadCallback = Utils.appendedFunction(Vehicle.loadCallback, function(vehicle)
        if vehicle.adsObjectStorageSavegame == nil then return end
        releaseSavegame(vehicle)
        if vehicle.finishedLoading and not vehicle.isDeleted and ADS_BarrelPallet ~= nil
            and ADS_BarrelPallet.getDrums(vehicle) ~= nil then
            ADS_BarrelPallet.finishDrumLoad(vehicle)
        end
    end)
    Vehicle.delete = Utils.appendedFunction(Vehicle.delete, releaseSavegame)
    installed = true
    return true
end
