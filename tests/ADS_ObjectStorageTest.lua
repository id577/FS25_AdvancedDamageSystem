-- Exercise the native abstract-vehicle contract: storage discards custom
-- vehicle data, constructs withdrawals now and finishes their loads later.
-- Run: node tmp/lua-check/run-lua.js tests/ADS_ObjectStorageTest.lua
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function copy(values)
    local result = {}
    for key, value in pairs(values) do result[key] = value end
    return result
end
local function readFile(name)
    local file = assert(io.open(name, "r"))
    local result = file:read("*a")
    file:close()
    return result
end

g_currentModName, g_currentModDirectory = "FS25_AdvancedDamageSystem", ""
NetworkUtil = {convertFromNetworkFilename = function(value)
    return value:gsub("^%$moddir%$FS25_AdvancedDamageSystem/", "")
end}
Utils = {
    overwrittenFunction = function(original, replacement)
        return function(self, ...) return replacement(self, original, ...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end
}
XMLValueType = {STRING = "string"}
local paths = {}
Placeable = {xmlSchemaSavegame = {register = function(_, kind, path) paths[path] = kind end}}
local handles, documents, nextHandle, nextDocument, liveXML = {}, {}, 0, 0, 0
local function xml(values)
    nextHandle, liveXML = nextHandle + 1, liveXML + 1
    local handle = nextHandle
    handles[handle] = values
    return {
        handle = handle,
        setValue = function(_, key, value) values[key] = value end,
        getValue = function(_, key, fallback)
            if values[key] ~= nil then return values[key] end
            return fallback
        end,
        delete = function()
            assert(handles[handle] ~= nil, "XML disposed twice")
            handles[handle], liveXML = nil, liveXML - 1
        end
    }
end
XMLFile = {
    create = function() return xml({}) end,
    new = function(_, _, handle)
        -- Adopt the handle produced by loadXMLFileFromMemory.
        local values = assert(handles[handle])
        handles[handle], liveXML = nil, liveXML - 1
        return xml(values)
    end
}
-- Like the engine, equal documents serialize to equal text.
function saveXMLFileToMemory(handle)
    local values = assert(handles[handle])
    local keys, lines = {}, {}
    for key in pairs(values) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do lines[#lines + 1] = key .. "=" .. tostring(values[key]) end
    nextDocument = nextDocument + 1
    local state = "xml-snapshot:" .. table.concat(lines, ";")
    documents[state] = copy(values)
    return state
end
function loadXMLFileFromMemory(_, state)
    if documents[state] == nil then return 0 end
    local document = xml(copy(documents[state]))
    return document.handle
end

Vehicle = {
    xmlSchemaSavegame = {},
    loadCallback = function(vehicle)
        if vehicle.afterLoad ~= nil then vehicle.afterLoad(vehicle) end
    end,
    delete = function(vehicle) vehicle.isDeleted = true end
}
VehicleLoadingData = {new = function()
    return {
        customParameters = {},
        setCustomParameter = function(self, key, value) self.customParameters[key] = value end,
        getCustomParameter = function(self, key) return self.customParameters[key] end
    }
end}
ADS_Canisters = {isParked = function(vehicle) return vehicle.parked == true end}

local pending = {}
local C = {}
C.__index = C
function C.new() return setmetatable({}, C) end
function C:getXMLFilename() return self.filename end
function C.canStoreObject(_, vehicle) return vehicle.nativeAllowed ~= false, "native reason" end
function C:addToStorage(_, vehicle)
    self.filename, self.nativeFill, self.nativeConfiguration = vehicle.configFileName, vehicle.nativeFill, vehicle.nativeConfiguration
    self.palletAttributes = {configFileName = self.filename, fillLevel = self.nativeFill}
    vehicle.isDeleted = true
    return "stored", nil, 7
end
function C:saveToXMLFile(_, file, key)
    file:setValue(key .. "#filename", self.filename)
    file:setValue(key .. "#nativeFill", self.nativeFill)
    file:setValue(key .. "#nativeConfiguration", self.nativeConfiguration)
    return "saved"
end
function C.loadFromXMLFile(storage, file, key)
    local object = C.new()
    object.filename = file:getValue(key .. "#filename")
    object.nativeFill = file:getValue(key .. "#nativeFill")
    object.palletAttributes = {configFileName = object.filename, fillLevel = object.nativeFill}
    object.nativeConfiguration = file:getValue(key .. "#nativeConfiguration")
    table.insert(storage.spec_objectStorage.storedObjects, object)
    return object, "loaded"
end
function C:removeFromStorage(_, callback)
    local data = VehicleLoadingData.new()
    pending[#pending + 1] = {data = data, object = self, callback = callback}
    return "withdrawal", nil, 9
end
function C:spawnVisualObjects()
    return VehicleLoadingData.new()
end
function C:getIsIdentical(other) return self.filename == other.filename end
-- A minimal ordered stream: native data first, then whatever ADS appends.
function streamWriteBool(stream, value) stream[#stream + 1] = value == true end
function streamWriteString(stream, value) stream[#stream + 1] = value end
local function streamRead(stream)
    stream.position = (stream.position or 0) + 1
    return stream[stream.position]
end
streamReadBool, streamReadString = streamRead, streamRead
function C:writeStream(stream)
    streamWriteString(stream, self.filename)
    return "native storage packet"
end
function C.readStream(stream)
    local object = C.new()
    object.filename = streamReadString(stream)
    object.palletAttributes = {configFileName = object.filename}
    return object, "native storage reader"
end
PlaceableObjectStorage = {ABSTRACT_OBJECTS_BY_CLASS_NAME = {Vehicle = C}}
local nativeWrite, nativeRead, nativeVisuals, nativeIdentical = C.writeStream, C.readStream, C.spawnVisualObjects,
    C.getIsIdentical
dofile("scripts/items/ADS_ObjectStorage.lua")
local M = ADS_ObjectStorage
equal(M.installHooks(), true, "hooks installed")
local installedRemove = C.removeFromStorage
equal(M.installHooks(), true, "installation is idempotent")
equal(C.removeFromStorage, installedRemove, "hooks are not installed twice")
assert(C.writeStream ~= nativeWrite and C.readStream ~= nativeRead, "stored object stream carries the snapshot")
assert(C.spawnVisualObjects ~= nativeVisuals, "display copies show the stored state")
assert(C.getIsIdentical ~= nativeIdentical, "storage entries are split by snapshot")
equal(paths["placeables.placeable(?).objectStorage.object(?).FS25_AdvancedDamageSystem.adsObjectStorage#state"],
    "string", "snapshot save path registered")

local function writer(values)
    return {saveToXMLFile = function(_, file, key)
        for name, value in pairs(values) do file:setValue(key .. "#" .. name, value) end
    end}
end
local function item(filename, states)
    local vehicle = {configFileName = filename, specializationNames = {}, specializations = {},
        nativeFill = 37.25, nativeConfiguration = 3, isServer = true,
        getIsInUse = function(self) return self.reserved == true end}
    for name, values in pairs(states or {}) do
        local index = #vehicle.specializations + 1
        vehicle.specializations[index] = writer(values)
        vehicle.specializationNames[index] = "FS25_AdvancedDamageSystem." .. name
    end
    -- Non-ADS writers must never enter the custom snapshot.
    vehicle.specializations[#vehicle.specializations + 1] = writer({unrelated = "do not copy"})
    vehicle.specializationNames[#vehicle.specializations] = "fillUnit"
    return vehicle
end
local function put(vehicle)
    local object = C.new()
    equal(C.canStoreObject({}, vehicle), true, "free item allowed")
    local first, middle, last = object:addToStorage({}, vehicle)
    equal(first, "stored", "preserve native store result")
    equal(middle, nil, "preserve nil native result")
    equal(last, 7, "preserve last native result")
    equal(vehicle.isDeleted, true, "native storage disposed the source")
    return object
end
local function roundTrip(object)
    local file = xml({})
    equal(object:saveToXMLFile({}, file, "storage.object(0)"), "saved", "native save result")
    local storage = {spec_objectStorage = {storedObjects = {}}}
    local restored, result = C.loadFromXMLFile(storage, file, "storage.object(0)")
    equal(result, "loaded", "native load result")
    file:delete()
    return restored
end

-- A physical tool has neither a fill unit nor an ADS snapshot. Native
-- records may omit both fill fields on storage, reload and client join.
do
    local cables = item("objects/jumperCables/jumperCablesItem.xml")
    cables.nativeFill = nil
    local stored = put(cables)
    local packet = {}
    stored:writeStream(packet)
    for _, record in ipairs({stored, roundTrip(stored), (C.readStream(packet))}) do
        equal(record.palletAttributes.fillLevel, 0, "inventory mods skip tools without contents")
        equal(record.palletAttributes.fillType, nil, "no artificial commodity")
    end
    local foreign = item("otherMod/objects/tool.xml")
    foreign.nativeFill = nil
    equal(put(foreign).palletAttributes.fillLevel, nil, "foreign pallet unchanged")
    local filled = put(item("objects/canister.xml"))
    equal(filled.palletAttributes.fillLevel, 37.25, "native inventory amount retained")
    equal(roundTrip(filled).palletAttributes.fillLevel, 37.25, "loaded amount retained")
end
local function queue(object)
    local first, middle, last = object:removeFromStorage({})
    equal(first, "withdrawal", "native withdrawal result")
    equal(middle, nil, "native withdrawal nil result")
    equal(last, 9, "native withdrawal last result")
    return pending[#pending]
end
local function finish(request, expectedStates, keepOpen)
    local object = request.object
    local vehicle = {configFileName = object.filename, vehicleLoadingData = request.data}
    local nativeSavegame = {native = true}
    local loaded = M.getSavegame(vehicle, nativeSavegame)
    if next(expectedStates) == nil then
        equal(loaded, nativeSavegame, "stock-only items keep native loading")
    else
        assert(loaded ~= nativeSavegame, "custom state restored before item initialization")
        equal(M.getSavegame(vehicle, nil), loaded, "all readers share one document")
        for name, values in pairs(expectedStates) do
            for field, value in pairs(values) do
                equal(loaded.xmlFile:getValue(loaded.key .. ".FS25_AdvancedDamageSystem." .. name .. "#" .. field),
                    value, "restore " .. name .. "." .. field)
            end
        end
        equal(loaded.xmlFile:getValue(loaded.key .. ".fillUnit#unrelated"), nil, "no native writer copied")
    end
    if not keepOpen then Vehicle.loadCallback(vehicle) end
    return vehicle
end

local partState = {
    componentId = "starterMotor", vehicleName = "John Deere 445", vehicleModel = "$moddir$FS25_JohnDeere445/johnDeere445.xml",
    brandName = "JOHNDEERE", isPreview = false, tier = "PREMIUM", resource = 0.18, stress = 0.21, isUsed = true,
    width = 0.45, height = 0.35, length = 0.30, mass = 15
}
local parts = {adsSparePartsBox = partState, adsServiceMaterial = {remainingCost = 0}}
local oldPart = put(item("objects/sparePartsBox/sparePartsBox.xml", parts))
local savedPart = roundTrip(oldPart)
equal(oldPart.adsItemState, savedPart.adsItemState, "shelf restart retains the snapshot")
local first = queue(savedPart)
local otherPartState = copy(partState)
otherPartState.componentId, otherPartState.vehicleName, otherPartState.resource = "alternator", "Another vehicle", 0.83
local otherParts = {adsSparePartsBox = otherPartState, adsServiceMaterial = {remainingCost = 126.5}}
local sameFilename = queue(roundTrip(put(item("objects/sparePartsBox/sparePartsBox.xml", otherParts))))
local battery = {adsConsumablePack = {remainingCount = 1, health = 0.42, soc = 0.13}, adsServiceMaterial = {remainingCost = 0}}
local second = queue(roundTrip(put(item("objects/battery/battery.xml", battery))))
-- Complete in reverse order, as concurrent dedicated-server loads can do.
finish(second, battery)
finish(sameFilename, otherParts)
finish(first, parts)
equal(liveXML, 0, "concurrent withdrawals release their own XML")
local sample = copy(partState)
sample.isPreview = true
finish(queue(roundTrip(put(item("objects/sparePartsBox/sparePartsBox.xml", {adsSparePartsBox = sample})))),
    {adsSparePartsBox = sample})

local packs = {
    battery = battery,
    filter = {adsConsumablePack = {remainingCount = 1, clogging = 0.72, permanentClogging = 0.29}, adsServiceMaterial = {remainingCost = 0}},
    pallet = {adsConsumablePack = {remainingCount = 3, health = 0.94, soc = 0.81}, adsServiceMaterial = {remainingCost = 821.25}},
    material = {adsServiceMaterial = {remainingCost = 46.875}}
}
for name, states in pairs(packs) do finish(queue(roundTrip(put(item("objects/" .. name .. "/item.xml", states)))), states) end

-- Audit every shop-listed vehicle against its runtime type. Each saved ADS
-- specialization is covered by the bridge; stock-only types retain native
-- fill/configuration state, and purchase emitters remain stock-only.
local descriptor = readFile("modDesc.xml")
local types = {}
-- A type inheriting only native specializations can be self-closing. Expand
-- its empty body so the next vehicle's specializations stay with that vehicle.
local vehicleTypes = descriptor:match("<vehicleTypes>(.-)</vehicleTypes>"):gsub("(<type%s[^>]-)/>", "%1></type>")
for name, body in vehicleTypes:gmatch('<type name="([^"]+)"(.-)</type>') do
    local states = {}
    for specialization in body:gmatch('<specialization name="([^"]+)"') do
        if specialization == "adsSparePartsBox" then states[specialization] = partState end
        if specialization == "adsConsumablePack" then states[specialization] = packs.pallet.adsConsumablePack end
        if specialization == "adsServiceMaterial" then states[specialization] = packs.material.adsServiceMaterial end
    end
    types[name] = states
end
types.pallet = {}
types.multipleItemPurchase = {}
local count = 0
for filename in descriptor:match("<storeItems>(.-)</storeItems>"):gmatch('<storeItem xmlFilename="([^"]+)"') do
    local contents = readFile(filename)
    local attributes = contents:match("<vehicle%s+([^>]+)>")
    local typeName = attributes ~= nil and attributes:match('type%s*=%s*"([^"]+)"') or nil
    if typeName ~= nil then
        local states = assert(types[typeName], "unreviewed item type: " .. typeName .. " in " .. filename)
        local restored = roundTrip(put(item(filename, states)))
        equal(restored.nativeFill, 37.25, filename .. " retains native fill state")
        equal(restored.nativeConfiguration, 3, filename .. " retains native configurations")
        finish(queue(restored), states)
        count = count + 1
    end
end
assert(count > 0, "shop item variants audited")

local reserved = item("objects/sparePartsBox/sparePartsBox.xml", parts)
reserved.reserved = true
equal(C.canStoreObject({}, reserved), false, "reserved work-order parts cannot enter storage")
reserved.reserved, reserved.parked = false, true
equal(C.canStoreObject({}, reserved), false, "held proxy items cannot enter storage")
reserved.parked, reserved.nativeAllowed = false, false
equal(C.canStoreObject({}, reserved), false, "native restrictions are retained")
-- The shed may check a world pallet before the tool box's first update.
do
    dofile("scripts/items/ADS_VehicleToolBox.lua")
    local box = ADS_VehicleToolBox
    local previousServer = g_server
    g_server = {}
    local harvester, replacement = {}, {}
    local cables = item("objects/jumperCables/jumperCablesItem.xml")
    local loose = item(cables.configFileName)
    cables.uniqueId, loose.uniqueId = 42, 43
    local key = "vehicle.toolBox.item(0)"
    local file = xml({[key .. "#slot"] = 1, [key .. "#uniqueId"] = "42"})
    file.hasProperty = function(_, path) return path == key end
    box.loadState(harvester, file, "vehicle")
    equal(C.canStoreObject({}, cables), false, "shed cannot take an unresolved tool")
    equal(C.canStoreObject({}, loose), true, "identical loose tool is still eligible")
    box.loadState(replacement, file, "vehicle")
    box.onVehicleDelete(harvester)
    equal(C.canStoreObject({}, cables), false, "replacement still owns the claim")
    box.onVehicleDelete(replacement)
    equal(C.canStoreObject({}, cables), true, "last owner removed")
    box.loadState(harvester, file, "vehicle")
    box.reset()
    equal(C.canStoreObject({}, cables), true, "no claim survives a mission reset")
    file:delete()
    g_server = previousServer
end
local foreign = item("otherMod/objects/battery.xml", battery)
equal(put(foreign).adsItemState, nil, "foreign vehicles have no ADS snapshot")

local oldFile = xml({["storage.object(0)#filename"] = "objects/battery/battery.xml"})
local oldStorage = {spec_objectStorage = {storedObjects = {}}}
local legacy = C.loadFromXMLFile(oldStorage, oldFile, "storage.object(0)")
oldFile:delete()
finish(queue(legacy), {})
equal(legacy.adsItemState, nil, "legacy native storage loads without inventing lost data")

local active = finish(queue(savedPart), parts, true)
Vehicle.delete(active)
Vehicle.loadCallback(active)
equal(liveXML, 0, "immediate deletion and completion cannot leak or double-dispose XML")
local untouched = {vehicleLoadingData = VehicleLoadingData.new(), configFileName = "objects/battery/battery.xml"}
equal(M.getSavegame(untouched, "native"), "native", "withdrawal context does not leak")
local visual = {vehicleLoadingData = savedPart:spawnVisualObjects(), configFileName = savedPart.filename}
local shown = M.getSavegame(visual, "preview")
assert(shown ~= "preview", "shelf display copy shows the stored part")
equal(shown.xmlFile:getValue(shown.key .. ".FS25_AdvancedDamageSystem.adsSparePartsBox#vehicleName"),
    partState.vehicleName, "display copy carries the part identity")
equal(M.isDisplayCopy(visual), true, "display copy is marked and never a usable part")
Vehicle.loadCallback(visual)
equal(M.isDisplayCopy(active), false, "withdrawn items are not display copies")
local afterVisual = {vehicleLoadingData = VehicleLoadingData.new(), configFileName = savedPart.filename}
equal(M.getSavegame(afterVisual, "native"), "native", "display context does not leak")
local plainVisual = {vehicleLoadingData = legacy:spawnVisualObjects(), configFileName = legacy.filename}
equal(M.getSavegame(plainVisual, "preview"), "preview", "items without snapshot keep the native display")

-- Grouping: same XML but different part, tier or count are separate entries.
local partA = roundTrip(put(item("objects/sparePartsBox/sparePartsBox.xml", parts)))
local partA2 = roundTrip(put(item("objects/sparePartsBox/sparePartsBox.xml", parts)))
local partB = roundTrip(put(item("objects/sparePartsBox/sparePartsBox.xml", otherParts)))
equal(partA:getIsIdentical(partA2), true, "equal parts share one storage entry")
equal(partA:getIsIdentical(partB), false, "parts of different vehicles are separate entries")
equal(legacy:getIsIdentical(C.readStream({legacy.filename})), true, "items without snapshot group natively")
local otherFile = C.new()
otherFile.filename = "objects/battery/other.xml"
equal(legacy:getIsIdentical(otherFile), false, "native identity still decides first")

-- Network: clients receive the entry's snapshot after the native data.
local packet = {}
equal(partB:writeStream(packet), "native storage packet", "native write result")
local received, readResult = C.readStream(packet)
equal(readResult, "native storage reader", "native read result")
equal(received.filename, partB.filename, "native data first")
equal(received.adsItemState, partB.adsItemState, "client entry carries the snapshot")
local legacyPacket = {}
legacy:writeStream(legacyPacket)
equal(C.readStream(legacyPacket).adsItemState, nil, "no snapshot is sent as none")
equal(legacyPacket.position, 2, "packet fully consumed")

-- An unrelated loader started inside a native withdrawal still must not
-- consume the withdrawing item's state.
local unrelated = {vehicleLoadingData = first.data, configFileName = "otherMod/battery.xml"}
equal(M.getSavegame(unrelated, "native"), "native", "snapshot belongs to its exact item filename")
local previousRemove = installedRemove
local failing = roundTrip(put(item("objects/battery/battery.xml", battery)))
-- The original native operation may fail synchronously. Its context must
-- be restored without hiding the error or contaminating the next load.
local nativeFailure = C.new()
nativeFailure.filename = failing.filename
nativeFailure.adsItemState = failing.adsItemState
nativeFailure.removeFromStorage = function(self)
    local originalNew = VehicleLoadingData.new
    VehicleLoadingData.new = function() error("native loading failure") end
    local ok, message = pcall(previousRemove, self, {})
    VehicleLoadingData.new = originalNew
    assert(not ok and message:find("native loading failure", 1, true), "native error propagated")
end
nativeFailure:removeFromStorage()
local afterFailure = {vehicleLoadingData = VehicleLoadingData.new(), configFileName = failing.filename}
equal(M.getSavegame(afterFailure, "native"), "native", "failed withdrawal clears its loading context")

-- A future saved ADS field requires no separate storage field registration.
local future = {adsSparePartsBox = {newField = "model & part <used>", depleted = false, amount = 0}}
finish(queue(roundTrip(put(item("objects/future/item.xml", future)))), future)
equal(liveXML, 0, "all snapshot documents released")

local brokenWriter = item("objects/battery/battery.xml", battery)
brokenWriter.specializations[1].saveToXMLFile = function() error("item serialization failed") end
local ok, message = pcall(function() C.new():addToStorage({}, brokenWriter) end)
assert(not ok and message:find("item serialization failed", 1, true), "capture failures propagate")
equal(brokenWriter.isDeleted, nil, "serialization failure cannot destroy the source item")
equal(liveXML, 0, "failed serialization releases its XML")

local handToolCount = 0
for filename in readFile("xml/handTools.xml"):gmatch('<type[^>]+xmlFile="([^"]+)"') do
    assert(readFile(filename):find("<handTool", 1, true), "hand tools use HandToolSystem rather than pallet storage")
    handToolCount = handToolCount + 1
end
assert(handToolCount > 0, "hand tool registrations audited separately")

for _, filename in ipairs({"scripts/items/ADS_SparePartsBox.lua", "scripts/items/ADS_ConsumablePack.lua", "scripts/items/ADS_Canisters.lua"}) do
    assert(readFile(filename):find("savegame = ADS_ObjectStorage.getSavegame(self, savegame)", 1, true),
        "saved item reader must restore the snapshot: " .. filename)
end

-- Use the real cost writer and initialization path: storage must neither
-- discard partly spent cost nor charge again for a removed/used item.
addModEventListener = function() end
AdvancedDamageSystem = {sanitizeNumber = function(value, fallback, minimum)
    return math.max(tonumber(value) or fallback, minimum)
end}
dofile("scripts/items/ADS_Canisters.lua")
g_storeManager = {getItemByXMLFilename = function() error("stored material must not be repriced") end}
local costSpec = "spec_FS25_AdvancedDamageSystem.adsServiceMaterial"
for _, cost in ipairs({0, 46.875}) do
    local source = item("objects/canister/items/motorOil.xml")
    source.specializations = {ADS_ServiceMaterial}
    source.specializationNames = {"FS25_AdvancedDamageSystem.adsServiceMaterial"}
    source[costSpec] = {remainingCost = cost}
    local request = queue(roundTrip(put(source)))
    local issued = {configFileName = source.configFileName, vehicleLoadingData = request.data,
        isServer = true, [costSpec] = {}, getNextDirtyFlag = function() return 4 end}
    ADS_ServiceMaterial.onLoad(issued, nil)
    ADS_ServiceMaterial.onLoadFinished(issued, nil)
    equal(ADS_ServiceMaterial.getCost(issued), cost, "real material cost survives storage without rebilling")
    equal(issued[costSpec].isNewMaterial, false, "withdrawal is an existing material")
    Vehicle.loadCallback(issued)
end
equal(liveXML, 0, "real material initialization releases the snapshot")
-- Each drum keeps its own fluid, litres and label in storage. The native record
-- has one fill level, added in the completion callback after onLoadFinished.
do
    dofile("scripts/items/ADS_BarrelPallet.lua")
    local B = ADS_BarrelPallet
    local key = "spec_FS25_AdvancedDamageSystem.adsBarrelPallet"
    VehiclePropertyState = {SHOP_CONFIG = 99}
    FillType, ToolType = {UNKNOWN = 0}, {UNDEFINED = 0}
    math.clamp = function(n, a, b) return math.min(b, math.max(n, a)) end
    local names = {"ADS_MOTOR_OIL_ORIGINAL", "ADS_COOLANT_ORIGINAL"}
    g_fillTypeManager = {
        getFillTypeNameByIndex = function(_, index) return names[index] end,
        getFillTypeIndexByName = function(_, name)
            for index, known in ipairs(names) do if known == name then return index end end
        end
    }
    ADS_VehicleToolBox = {saveState = function() end, isPendingItem = function() return false end}
    local registered = 0
    ADS_OilBarrels = {register = function() registered = registered + 1 end, setLabels = function() end,
        setTape = function() end, setCollisionEnabled = function() end, getLabelKey = function() end}
    setVisibility = function() end
    -- Four native 200 l units; the first is widened as while loading.
    local function drumPallet(object, contents)
        local units, drums, barrels = {}, {}, {}
        for index = 1, 4 do
            local content = contents[index] or {}
            units[index] = {capacity = 200, fillLevel = content.liters or 0, fillType = content.fillType or 0}
            drums[index] = {present = content.present == true, taped = content.taped == true, origin = content.origin, cost = content.cost or 0}
            barrels[index] = {}
        end
        object.isServer, object.spec_fillUnit = true, {fillUnits = units}
        object[key] = {pumpSockets = {{}, {}, {}, {}}, litersPerBarrel = 200, isPurchased = true, pumpFlag = 1,
            drums = drums, barrels = barrels}
        object.getFillUnitFillLevel = function(_, index) return units[index].fillLevel end
        object.getFillUnitFillType = function(_, index) return units[index].fillType end
        object.getOwnerFarmId = function() return 1 end
        object.raiseDirtyFlags = function() end
        object.addFillUnitFillLevel = function(self, _, index, delta, fillType)
            local unit = units[index]
            if unit.fillLevel > 0 and unit.fillType ~= fillType then return 0 end
            local before = unit.fillLevel
            unit.fillLevel = math.clamp(before + delta, 0, unit.capacity)
            unit.fillType = unit.fillLevel > 0 and fillType or 0
            B.onFillUnitFillLevelChanged(self, index)
            return unit.fillLevel - before
        end
        return object
    end
    local source = drumPallet(item("objects/oilBarrel/motorOil.xml"), {
        {present = true, taped = true, origin = 1},
        {present = true, liters = 90, fillType = 2, origin = 1, taped = true, cost = 45},
        {},
        {present = true, liters = 200, fillType = 1, origin = 1, cost = 400}
    })
    source.specializations = {B}
    source.specializationNames = {"FS25_AdvancedDamageSystem.adsBarrelPallet"}
    local stored = put(source)
    equal(stored.palletAttributes.fillLevel, 290, "the record reports the litres of all drums")
    local request = queue(roundTrip(stored))
    local issued = drumPallet({configFileName = source.configFileName, vehicleLoadingData = request.data, finishedLoading = true}, {})
    issued.spec_fillUnit.fillUnits[1].capacity = 800
    B.onPostLoad(issued, nil)
    B.onLoadFinished(issued)
    issued.afterLoad = function(self) self:addFillUnitFillLevel(1, 1, 290, 2) end
    Vehicle.loadCallback(issued)
    equal(registered, 1, "withdrawn pallet becomes usable")
    equal(B.getBarrelCount(issued), 3, "storage preserves an empty and two filled drums")
    equal(issued.spec_fillUnit.fillUnits[1].capacity, 200, "the first unit returns to one drum")
    for index, expected in ipairs({{0, 0, true}, {90, 2, true}, {0, 0, false}, {200, 1, false}}) do
        equal(issued:getFillUnitFillLevel(index), expected[1], "stored litres of drum " .. index)
        equal(issued:getFillUnitFillType(index), expected[2], "stored fluid of drum " .. index)
        equal(issued[key].drums[index].taped, expected[3], "stored tape of drum " .. index)
    end
    equal(issued[key].drums[4].cost, 400, "stored cost of a drum")
    issued:addFillUnitFillLevel(1, 4, -10, 1)
    equal(B.getDrumLiters(issued, 4), 190, "normal withdrawals resume after storage")
    equal(liveXML, 0, "stored drum snapshot released")
end
-- Native groups only retain XML. Store two batteries a month apart and
-- verify one temperature sample per shelf, including across a world save.
do
    dofile("scripts/ADS_Config.lua")
    dofile("scripts/core/ADS_Electrical.lua")
    local month, samples = 0, 0
    AdvancedDamageSystem = {getStorageCalendarTime = function() return month end}
    g_server = {}
    g_currentMission = {environment = {weather = {getCurrentTemperature = function() return -20 end}}}
    ADS_RoomHeating = {active = true, getStorageTemperature = function(x, y, z)
        assert(x == 3 and y == 1 and z == 7)
        samples = samples + 1
        return 20
    end}
    function getWorldTranslation(node) return node, 1, 7 end
    local function warehouse()
        return {rootNode = 90, spec_objectStorage = {storedObjects = {},
            storageArea = {area = {{startNode = 2, endNode = 4}}}}}
    end
    local storage = warehouse()
    local function deposit()
        local obj = C.new()
        obj:addToStorage(storage, item("objects/battery/battery.xml", {adsConsumablePack = {
            soc = 1, health = 1, remainingCount = 1, batteryStorageExposure = ADS_Electrical.getStorageExposure()
        }}))
        return obj
    end
    local function checkWithdrawal(obj, building, expected)
        obj:removeFromStorage(building)
        local request = pending[#pending]
        local v = {configFileName = obj.filename, vehicleLoadingData = request.data}
        local save = M.getSavegame(v)
        local key = save.key .. ".FS25_AdvancedDamageSystem.adsConsumablePack"
        assert(math.abs(save.xmlFile:getValue(key .. "#soc") - expected) < 1e-8)
        equal(save.xmlFile:getValue(key .. "#batteryStorageExposure"), ADS_Electrical.getStorageExposure(), "withdrawal clock")
        Vehicle.loadCallback(v)
    end
    local first = deposit()
    local original = first.adsItemState
    month = 1
    local second = deposit()
    month = 2
    local before = samples
    M.updateBatteryShelves(ADS_Electrical.getStorageExposure())
    equal(samples, before + 1, "one room lookup for the whole shelf")
    local file = xml({})
    first:saveToXMLFile(storage, file, "battery")
    equal(first.adsItemState, original, "saving leaves the native grouping key intact")
    checkWithdrawal(first, storage, 0.97 ^ 2)
    checkWithdrawal(second, storage, 0.97)
    local otherStorage = warehouse()
    local loaded = C.loadFromXMLFile(otherStorage, file, "battery")
    file:delete()
    month = 3
    checkWithdrawal(loaded, otherStorage, 0.97 ^ 3)
    equal(liveXML, 0, "room-adjusted snapshot handles released")
end
print("ADS_ObjectStorage: " .. count .. " shop items and " .. handToolCount
    .. " hand tool types, per-instance save/load, concurrent withdrawals, grouping, display copies and networking passed")
