-- Physical size, immutable identity, save/network symmetry and dynamic labels of parts boxes.
-- Run with: node tmp/lua-check/run-lua.js tests/ADS_SparePartsBoxTest.lua

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function near(actual, expected, message)
    if math.abs(actual - expected) > 0.00001 then
        error(message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
dofile("scripts/ADS_Config.lua")
local SPEC = "spec_FS25_AdvancedDamageSystem.adsSparePartsBox"
local SAVE_KEY = "vehicles.vehicle(0).FS25_AdvancedDamageSystem.adsSparePartsBox"
local registrations = {}
XMLValueType = {STRING = "STRING", FLOAT = "FLOAT", BOOL = "BOOL", NODE_INDEX = "NODE_INDEX", VECTOR_3 = "VECTOR_3"}
local function schema()
    return {setXMLSpecializationType = function() end,
        register = function(_, kind, path) registrations[path] = kind end}
end
Vehicle = {xmlSchema = schema(), xmlSchemaSavegame = schema()}
SpecializationUtil = {registerEventListener = function() end, registerOverwrittenFunction = function() end}
AdvancedDamageSystem = {PART_TYPES = {OEM = "oem", USED = "used", AFTERMARKET = "aftermarket", PREMIUM = "premium"}}
dofile("scripts/core/ADS_Components.lua")
ADS_Components.getComponentDefinition = function(id)
    return id == "alternator" and {name = "ads_component_alternator"} or nil
end
g_i18n = {getText = function(_, key) return key end}
XMLFile = {loadIfExists = function()
    local values = {ads_component_alternator = "Alternator", ads_spare_parts_for_model = "FOR MODEL",
        ads_spec_part_types_oem = "OEM", ads_spec_part_types_premium = "Premium",
        ads_spec_part_types_aftermarket = "Aftermarket", ads_ws_consumable_hydraulic_filter = "Hydraulic filter",
        ads_ws_consumable_transmission_hydraulic_filter = "Trans./hyd. filter"}
    return {
        iterate = function(_, _, callback)
            for key in pairs(values) do callback(0, key) end
        end,
        getString = function(_, path)
            local key, attribute = string.match(path, "^(.-)#(.+)$")
            return attribute == "name" and key or values[key]
        end,
        delete = function() end
    }
end}
g_materialManager = nil
g_server = {}
local scales, positions, masses, centers, dynamicNodes = {}, {}, {}, {}, {}
local shaderValues, shaderCalls = {}, 0
local materials, materialTextures, texturePaths, nextMaterial = {}, {}, {}, 10000
local resealedTexture = "images/textures/airFilterBox/airFilterBox_resealed_diffuse.dds"
function setMaterial(node, material) materials[node] = material end
function getMaterial(node) return materials[node] or node end
function setMaterialDiffuseMapFromFile(material, filename, wrap, srgb, shared)
    equal(shared, false, "body/label/brand material remains private")
    texturePaths[#texturePaths + 1] = filename
    nextMaterial = nextMaterial + 1
    materialTextures[nextMaterial] = filename
    return nextMaterial
end
function getHasShaderParameter(node, name)
    return not dynamicNodes[node] and name == "scratches_dirt_snow_wetness"
end
function setShaderParameter(node, name, x, y, z, w, shared, materialIndex)
    equal(shared, false, "condition parameters remain per shape")
    shaderCalls = shaderCalls + 1
    shaderValues[node] = shaderValues[node] or {}
    shaderValues[node][name] = {x, y, z, w, materialIndex = materialIndex}
end
function setHasCollision() error("Baked dynamic bodies must retain their collision") end
function setScale(node, x, y, z)
    if dynamicNodes[node] then error("Scale is not allowed for dynamic objects") end
    scales[node] = {x, y, z}
end
function setTranslation(node, x, y, z) positions[node] = {x, y, z} end
function getTranslation(node) return unpack(positions[node] or {0, 0, 0}) end
function setMass(node, mass) masses[node] = mass end
function setCenterOfMass(node, x, y, z) centers[node] = {x, y, z} end
function localToWorld(_, x, y, z) return x, y, z end
function getTerrainHeightAtWorldPos() return 12 end

local function xml(values)
    return {
        getValue = function(_, key, default)
            if type(values[key]) == "table" then
                -- FS25's XML VECTOR_3 reader returns three values, not a table.
                return unpack(values[key])
            end
            if values[key] ~= nil then return values[key] end
            return default
        end,
        setValue = function(_, key, value) values[key] = value end
    }
end

dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_SparePartsBox.lua")
ADS_SparePartsBox.initSpecialization()
equal(registrations["vehicles.vehicle(?).FS25_AdvancedDamageSystem.adsSparePartsBox#isPreview"], "BOOL", "saved preview tag schema")
equal(registrations["vehicles.vehicle(?).FS25_AdvancedDamageSystem.adsSparePartsBox#mass"], "FLOAT", "saved mass schema")
equal(registrations["vehicles.vehicle(?).FS25_AdvancedDamageSystem.adsSparePartsBox#tier"], "STRING", "saved tier schema")
equal(registrations[SAVE_KEY:gsub("%(0%)", "(?)") .. "#resource"], "FLOAT", "saved resource schema")
equal(registrations[SAVE_KEY:gsub("%(0%)", "(?)") .. "#stress"], "FLOAT", "saved stress schema")
equal(registrations[SAVE_KEY:gsub("%(0%)", "(?)") .. "#isUsed"], "BOOL", "saved used flag schema")

local nextNode = 0
local function box(initialState, savegame, client, physicalSize, labelRadius)
    nextNode = nextNode + 5
    local requestedWidth = initialState ~= nil and initialState.width or nil
    if savegame ~= nil then requestedWidth = savegame.xmlFile:getValue(SAVE_KEY .. "#width") end
    if physicalSize == nil then
        physicalSize = requestedWidth == 0.8 and {0.8,0.6,0.5}
            or requestedWidth == 0.25 and {0.25,0.20,0.18} or {0.45,0.35,0.30}
    end
    dynamicNodes[nextNode] = true
    local values = {
        ["vehicle.adsSparePartsBox#visualNode"] = nextNode + 1,
        ["vehicle.adsSparePartsBox#collisionNode"] = nextNode,
        ["vehicle.adsSparePartsBox#panelTemplate"] = nextNode + 3,
        ["vehicle.adsSparePartsBox#logoTemplate"] = nextNode + 4,
        ["vehicle.adsSparePartsBox#labelRadius"] = labelRadius,
        ["vehicle.adsSparePartsBox#sourceSize"] = {0.4, 0.1344, 0.1708},
        ["vehicle.adsSparePartsBox#physicalSize"] = physicalSize
    }
    local vehicle = {[SPEC] = {}, xmlFile = xml(values), components = {{node = nextNode, mrDefaultMass = 1}},
        size = {}, isClient = client == true, isServer = client ~= true, isAddedToPhysics = false,
        vehicleLoadingData = {getCustomParameter = function() return initialState end}}
    function vehicle:removeFromPhysics() self.removes = (self.removes or 0) + 1; self.isAddedToPhysics = false end
    function vehicle:addToPhysics() self.adds = (self.adds or 0) + 1; self.isAddedToPhysics = true end
    function vehicle:getOwnerFarmId() return self.farmId or 1 end
    function vehicle:delete() self.isDeleted = true end
    ADS_SparePartsBox.onLoad(vehicle, savegame)
    return vehicle
end

local state = {componentId = "alternator", vehicleName = "Fendt 942 Vario", brandName = "FENDT",
    width = 0.8, height = 0.6, length = 0.5, mass = 20, isPreview = false, tier = "PREMIUM"}
local server = box(state)
equal(scales[server.components[1].node], nil, "dynamic body is never scaled")
equal(server[SPEC].state.isPreview, false, "explicit false preview tag survives normalization")
near(scales[server[SPEC].visualNode][1], 2, "visible width matches baked body")
near(scales[server[SPEC].visualNode][2], 0.6 / 0.1344, "visible height matches baked body")
near(positions[server[SPEC].visualNode][2], 0, "visible bottom stays at body origin")
equal(ADS_SparePartsBox.getMeshNodes(server)[1], server[SPEC].collisionNode, "belts use baked collision mesh")
near(masses[server.components[1].node], 0.020, "kilograms converted to tonnes")
near(server.components[1].mrDefaultMass, 0.020, "MoreRealistic base mass agrees")
near(centers[server.components[1].node][2], 0.3, "center of mass stays inside baked body")
equal(server.removes, nil, "initial geometry set before entering physics")

local saved = {}
-- The game hands the specialization key to saveToXMLFile and the vehicle
-- key to onLoad; a mismatch loses the whole identity on reload.
ADS_SparePartsBox.saveToXMLFile(server, xml(saved), SAVE_KEY)
local restored = box(nil, {xmlFile = xml(saved), key = "vehicles.vehicle(0)"})
equal(scales[restored.components[1].node], nil, "restored dynamic body is never scaled")
for name, value in pairs(server[SPEC].state) do
    equal(restored[SPEC].state[name], value, "save/load " .. name)
end

-- A shelf withdrawal has no native vehicle savegame; the storage bridge
-- supplies the item specialization snapshot before preview defaults apply.
do
    local previousStorage = ADS_ObjectStorage
    local snapshot = {xmlFile = xml(saved), key = "vehicles.vehicle(0)"}
    ADS_ObjectStorage = {getSavegame = function(_, nativeSavegame)
        equal(nativeSavegame, nil, "native pallet withdrawal has no vehicle savegame")
        return snapshot
    end}
    local issued = box(nil, nil, nil, {0.8, 0.6, 0.5})
    for name, value in pairs(server[SPEC].state) do
        equal(issued[SPEC].state[name], value, "storage withdrawal " .. name)
    end
    equal(issued[SPEC].state.isPreview, false, "issued part remains usable rather than a sample")
    ADS_ObjectStorage = previousStorage
end
equal(saved[SAVE_KEY .. "#isPreview"], false, "false is written to savegame")
equal(saved[SAVE_KEY .. "#componentId"], "alternator", "identity written at the specialization key")

-- Boxes saved by the earlier version sit under a repeated specialization key.
local legacyValues = {}
for name, value in pairs(saved) do
    legacyValues[string.gsub(name, "^" .. string.gsub(SAVE_KEY, "%p", "%%%0"),
        SAVE_KEY .. ".FS25_AdvancedDamageSystem.adsSparePartsBox")] = value
end
local legacyXml = xml(legacyValues)
function legacyXml:hasProperty(path) return legacyValues[path] ~= nil end
local legacy = box(nil, {xmlFile = legacyXml, key = "vehicles.vehicle(0)"}, nil, {0.8, 0.6, 0.5})
equal(legacy[SPEC].state.componentId, "alternator", "legacy save keeps its component")
equal(legacy[SPEC].state.tier, "PREMIUM", "legacy save keeps its tier")
equal(legacy[SPEC].state.brandName, "FENDT", "legacy save keeps its brand")
local oldSave = box(nil, {xmlFile = xml({}), key = "vehicles.vehicle(0)"})
near(oldSave.size.width, 0.45, "missing dimensions have safe defaults")
equal(oldSave[SPEC].state.brandName, "LIZARD", "missing brand defaults")
equal(oldSave[SPEC].state.tier, "OEM", "old saves default to OEM badge")
equal(box({tier = "unknown"})[SPEC].state.tier, "OEM", "unknown saved tier has safe default")
equal(box({tier = "used"})[SPEC].state.tier, "USED", "tier casing normalized")

-- Initial condition is fixed by the server before a box enters its save or
-- network lifecycle. Both migrated and newly created boxes keep that result.
local originalRandom = math.random
local conditionRolls = 0
math.random = function()
    conditionRolls = conditionRolls + 1
    return conditionRolls % 2 == 1 and 0.25 or 0.75
end
local used = box({componentId = "alternator", tier = "USED", isPreview = false})
near(used[SPEC].state.resource, 0.6, "used box rolls initial resource")
near(used[SPEC].state.stress, 0.375, "used box rolls initial stress")
equal(conditionRolls, 2, "used box rolls condition once and does not roll a defect")

local usedSaved = {}
ADS_SparePartsBox.saveToXMLFile(used, xml(usedSaved), SAVE_KEY)
near(usedSaved[SAVE_KEY .. "#resource"], 0.6, "resource is saved at the specialization key")
near(usedSaved[SAVE_KEY .. "#stress"], 0.375, "stress is saved at the specialization key")
local usedRestored = box(nil, {xmlFile = xml(usedSaved), key = "vehicles.vehicle(0)"})
near(usedRestored[SPEC].state.resource, 0.6, "used resource survives reloading")
near(usedRestored[SPEC].state.stress, 0.375, "used stress survives reloading")
equal(conditionRolls, 2, "saved condition is never rerolled")

local oldUsedValues = {[SAVE_KEY .. "#componentId"] = "alternator", [SAVE_KEY .. "#tier"] = "USED",
    [SAVE_KEY .. "#isPreview"] = false}
local oldUsed = box(nil, {xmlFile = xml(oldUsedValues), key = "vehicles.vehicle(0)"})
near(oldUsed[SPEC].state.resource, 0.6, "old used box gets server-generated resource")
near(oldUsed[SPEC].state.stress, 0.375, "old used box gets server-generated stress")
equal(conditionRolls, 4, "old used box is migrated with one condition roll pair")
ADS_SparePartsBox.saveToXMLFile(oldUsed, xml(oldUsedValues), SAVE_KEY)
box(nil, {xmlFile = xml(oldUsedValues), key = "vehicles.vehicle(0)"})
equal(conditionRolls, 4, "migration becomes permanent after saving")

local oldClient = box(nil, {xmlFile = xml(oldUsedValues), key = "vehicles.vehicle(0)"}, true)
near(oldClient[SPEC].state.resource, 0.6, "client accepts saved condition without rolling")
equal(materialTextures[getMaterial(oldClient[SPEC].visualNode)], resealedTexture, "old used save gets the replacement tape")
local pendingClient = box({componentId = "alternator", tier = "USED"}, nil, true)
equal(conditionRolls, 4, "client with missing fields never generates condition")
equal(pendingClient[SPEC].state.resource, -1, "client waits for authoritative condition")

local partial = box({componentId = "alternator", tier = "USED", resource = 0.123})
near(partial[SPEC].state.resource, 0.123, "partial data preserves valid resource outside initial tier range")
near(partial[SPEC].state.stress, 0.375, "partial data initializes only the missing field")
local malformed = box({componentId = "alternator", tier = "USED", resource = 0/0, stress = math.huge})
near(malformed[SPEC].state.resource, 0.6, "nonfinite resource gets a valid server default")
near(malformed[SPEC].state.stress, 0.375, "nonfinite stress gets a valid server default")
local clamped = box({componentId = "alternator", tier = "USED", resource = 2, stress = 0})
near(clamped[SPEC].state.resource, 1, "resource is bounded by one")
near(clamped[SPEC].state.stress, 0, "zero stress is valid and preserved")
local beforeConsumable = conditionRolls
local boxedFilter = box({componentId = "oilFilter", tier = "OEM", isPreview = false})
near(boxedFilter[SPEC].state.resource, 1, "boxed consumables start new")
near(boxedFilter[SPEC].state.stress, 0, "boxed consumables have no component stress")
equal(conditionRolls, beforeConsumable, "consumable defaults do not consume component random rolls")
math.random = originalRandom

local stream, cursor = {}, 0
local function writer(kind, value) table.insert(stream, {kind, value}) end
local function reader(kind)
    cursor = cursor + 1
    equal(stream[cursor][1], kind, "network type at field " .. cursor)
    return stream[cursor][2]
end
function streamWriteString(_, value) writer("STRING", value) end
function streamWriteBool(_, value) writer("BOOL", value) end
function streamWriteFloat32(_, value) writer("FLOAT", value) end
function streamReadString() return reader("STRING") end
function streamReadBool() return reader("BOOL") end
function streamReadFloat32() return reader("FLOAT") end
function streamWriteInt32(_, value) writer("INT", value) end
function streamReadInt32() return reader("INT") end
ADS_SparePartsBox.onWriteStream(server, 1)
equal(#stream, 16, "initial stream carries fourteen state fields and two reservation fields")
local client = box(nil, nil, true, {0.8,0.6,0.5})
client.isAddedToPhysics = true
ADS_SparePartsBox.onReadStream(client, 1)
equal(scales[client.components[1].node], nil, "network never scales dynamic body")
equal(cursor, #stream, "network consumes entire state")
for name, value in pairs(server[SPEC].state) do
    equal(client[SPEC].state[name], value, "network identity " .. name)
end
equal(client.removes, nil, "network retains baked body in physics")
equal(client.adds, nil, "network does not rebuild baked physics")
equal(client[SPEC].labelsPending, true, "labels wait until fonts are ready")

-- Vehicle finishes loading on a remote client before its initial stream.
-- Without custom loading parameters the box is still a preview at that point.
do
    local previousBarrels = ADS_OilBarrels
    ADS_OilBarrels = {pallets = {},
        register = function(list, object) list[object] = true end,
        unregister = function(list, object) list[object] = nil end}
    local remote = box(nil, nil, true)
    ADS_SparePartsBox.onLoadFinished(remote)
    equal(ADS_OilBarrels.pallets[remote], nil, "unsynchronized client preview has no handover action")
    stream, cursor = {}, 0
    ADS_SparePartsBox.onWriteStream(server, 1)
    ADS_SparePartsBox.onReadStream(remote, 1)
    equal(ADS_OilBarrels.pallets[remote], true, "initial stream registers the real client box for handover")
    equal(cursor, #stream, "handover registration adds no network fields")
    cursor = 0
    ADS_SparePartsBox.onReadStream(remote, 1)
    ADS_SparePartsBox.onLoadFinished(remote)
    equal(ADS_OilBarrels.pallets[remote], true, "registration survives repeated reads and either loading order")
    local preview = box({isPreview = true})
    stream, cursor = {}, 0
    ADS_SparePartsBox.onWriteStream(preview, 1)
    ADS_SparePartsBox.onReadStream(remote, 1)
    equal(ADS_OilBarrels.pallets[remote], nil, "preview state cannot retain a real box registration")
    stream, cursor = {}, 0
    ADS_SparePartsBox.onWriteStream(server, 1)
    ADS_SparePartsBox.onReadStream(remote, 1)
    ADS_SparePartsBox.onDelete(remote)
    equal(ADS_OilBarrels.pallets[remote], nil, "deleted client box leaves the handover registry")
    ADS_OilBarrels = previousBarrels
end

stream, cursor = {}, 0
math.random = function() error("network receive must not generate condition") end
ADS_SparePartsBox.onWriteStream(used, 1)
ADS_SparePartsBox.onReadStream(pendingClient, 1)
math.random = originalRandom
equal(cursor, #stream, "used box reader consumes exactly the writer fields")
near(pendingClient[SPEC].state.resource, used[SPEC].state.resource, "client receives server resource")
near(pendingClient[SPEC].state.stress, used[SPEC].state.stress, "client receives server stress")

-- ==========================================================
--              REAL PARTS: COMPATIBILITY AND RESERVATION
-- ==========================================================

NetworkUtil = {convertToNetworkFilename = function(filename)
    return (string.gsub(filename, "^C:/mods/", "$moddir$"))
end}
local fendt = {configFileName = "C:/mods/FS25_Fendt/fendt942.xml"}
local other = {configFileName = "C:/mods/FS25_Fendt/fendt724.xml"}
equal(ADS_SparePartsBox.getVehicleModelKey(fendt), "$moddir$FS25_Fendt/fendt942.xml", "model key is the network filename")
local part = box({componentId = "alternator", vehicleName = "Fendt 942 Vario", isPreview = false,
    tier = "OEM", vehicleModel = ADS_SparePartsBox.getVehicleModelKey(fendt)})
equal(ADS_SparePartsBox.isCompatible(part, fendt, "alternator"), true, "part fits its model")
equal(ADS_SparePartsBox.isCompatible(part, fendt, "alternator", "oem"), true, "tier check ignores casing")
equal(ADS_SparePartsBox.isCompatible(part, fendt, "alternator", "PREMIUM"), false, "other tier rejected")
equal(ADS_SparePartsBox.isCompatible(part, other, "alternator"), false, "other model rejected")
equal(ADS_SparePartsBox.isCompatible(part, fendt, "starterMotor"), false, "other component rejected")
equal(ADS_SparePartsBox.isCompatible(server, fendt, "alternator"), false, "box without model fits nothing")
local sampleForFendt = box({componentId = "alternator", vehicleModel = ADS_SparePartsBox.getVehicleModelKey(fendt)})
equal(ADS_SparePartsBox.isCompatible(sampleForFendt, fendt, "alternator"), false, "preview sample fits nothing")

equal(ADS_SparePartsBox.isReserved(part), false, "new part is free")
equal(ADS_SparePartsBox.reserve(sampleForFendt, "vehicle-1", 3), false, "preview cannot be reserved")
equal(ADS_SparePartsBox.reserve(part, "", 3), false, "reservation needs a vehicle")
equal(ADS_SparePartsBox.reserve(part, "vehicle-1", 0), false, "reservation needs a work order")
local dirtyRaised = 0
function part:raiseDirtyFlags() dirtyRaised = dirtyRaised + 1 end
equal(ADS_SparePartsBox.reserve(part, "vehicle-1", 3), true, "free part reserved")
equal(dirtyRaised, 1, "reservation change is synchronized")
equal(ADS_SparePartsBox.reserve(part, "vehicle-1", 3), true, "same order may confirm its reservation")
equal(dirtyRaised, 1, "unchanged reservation sends nothing")
equal(select(2, ADS_SparePartsBox.reserve(part, "vehicle-2", 1)), "partsBoxReserved", "another order cannot take it")
local heldVehicle, heldOrder = ADS_SparePartsBox.getReservation(part)
equal(heldVehicle, "vehicle-1", "holding vehicle kept")
equal(heldOrder, 3, "holding order kept")
equal(ADS_SparePartsBox.getIsInUse(part, function() return false end), true, "reserved part is in use and cannot be sold")
equal(ADS_SparePartsBox.getIsInUse(server, function() return false end), false, "free box defers to the vehicle")

local reservedSave = {}
ADS_SparePartsBox.saveToXMLFile(part, xml(reservedSave), SAVE_KEY)
local reloaded = box(nil, {xmlFile = xml(reservedSave), key = "vehicles.vehicle(0)"})
equal(reloaded[SPEC].state.vehicleModel, "$moddir$FS25_Fendt/fendt942.xml", "model survives save/load")
equal(select(2, ADS_SparePartsBox.getReservation(reloaded)), 3, "reservation survives save/load")
equal(ADS_SparePartsBox.getReservation(oldSave), nil, "old saves load free")

stream, cursor = {}, 0
ADS_SparePartsBox.onWriteStream(part, 1)
local partClient = box(nil, nil, true)
ADS_SparePartsBox.onReadStream(partClient, 1)
equal(cursor, #stream, "initial stream carries identity and reservation")
equal(select(2, ADS_SparePartsBox.getReservation(partClient)), 3, "reservation in the initial stream")
equal(partClient[SPEC].state.vehicleModel, part[SPEC].state.vehicleModel, "model in the initial stream")

bit32 = bit32 or {btest = function(a, b) return a % (2 * b) >= b end}
part[SPEC].dirtyFlag, partClient[SPEC].dirtyFlag = 4, 4
local toClient = {getIsServer = function() return false end}
local fromServer = {getIsServer = function() return true end}
equal(ADS_SparePartsBox.release(part), true, "server frees the part")
stream, cursor = {}, 0
function streamWriteBool(_, value) writer("BOOL", value); return value end
ADS_SparePartsBox.onWriteUpdateStream(part, 1, toClient, 4)
equal(#stream, 3, "immutable condition adds no fields to reservation updates")
ADS_SparePartsBox.onReadUpdateStream(partClient, 1, 0, fromServer)
equal(cursor, #stream, "update stream symmetric")
equal(ADS_SparePartsBox.isReserved(partClient), false, "release reaches the client")
stream, cursor = {}, 0
ADS_SparePartsBox.onWriteUpdateStream(part, 1, toClient, 0)
ADS_SparePartsBox.onReadUpdateStream(partClient, 1, 0, fromServer)
equal(#stream, 1, "clean update stream sends only the flag")
equal(select(2, ADS_SparePartsBox.reserve(partClient, "vehicle-1", 3)), "serverOnly", "client cannot reserve")

-- Missing model data falls back to carried cost; samples are worthless.
dofile("scripts/core/ADS_PartsShop.lua")
ADS_ServiceMaterial = {getCost = function(object) return object == part and 1000 or 0 end}
near(ADS_SparePartsBox.getSellPrice(part, function() return 0 end),
    1000 * ADS_Config.SPARE_PARTS_BOX.SELL_PRICE_RATIO, "missing model falls back to carried cost")
equal(ADS_SparePartsBox.getSellPrice(sampleForFendt, function() return 50 end), 0, "preview sells for nothing")
equal(ADS_SparePartsBox.getComponentSizeName("cylinderPistonCranktrain"), "L", "engine block ships in L")
equal(ADS_SparePartsBox.getComponentSizeName("engineControlUnit"), "S", "control unit ships in S")
equal(ADS_SparePartsBox.getComponentSizeName("alternator"), "M", "unlisted part uses the default size")
ADS_ServiceMaterial = nil
ADS_PartsShop = nil

local invalid = box({width = 0/0, height = math.huge, length = -10, mass = 9999})
near(invalid.size.width, 0.45, "NaN dimension rejected")
near(invalid.size.height, 0.35, "infinite dimension rejected")
near(invalid.size.length, 0.30, "baked body overrides invalid dimension")
near(masses[invalid.components[1].node], 0.2, "mass bounded")

local loading
VehiclePropertyState = {OWNED = 1}
VehicleLoadingState = {OK = 1}
VehicleLoadingData = {new = function()
    loading = {custom = {}}
    function loading:setFilename(value) self.filename = value end
    function loading:setCustomParameter(key, value) self.custom[key] = value end
    function loading:setPosition(x, y, z) self.position = {x, y, z} end
    function loading:setRotation(rx, ry, rz) self.rotation = {rx, ry, rz} end
    function loading:setPropertyState(value) self.propertyState = value end
    function loading:setOwnerFarmId(value) self.farmId = value end
    function loading:load(callback, target, args) self.callback, self.target, self.args = callback, target, args end
    return loading
end}
g_storeManager = {getItemByXMLFilename = function() return {brandIndex = 1} end}
g_brandManager = {getBrandByIndex = function() return {name = "FENDT"} end}
function server:getFullName() return "Fendt 942 Vario" end
equal(ADS_SparePartsBox.spawnPreview(server, "alternator", "S"), true, "spawn requested")
equal(loading.custom.adsSparePartsBox.componentId, "alternator", "identity supplied before load")
equal(loading.custom.adsSparePartsBox.brandName, "FENDT", "brand comes from target machine")
equal(loading.custom.adsSparePartsBox.tier, "OEM", "preview defaults to OEM")
near(loading.custom.adsSparePartsBox.width, 0.25, "preview profile supplied before physics")
near(loading.position[2], 12.15, "bottom-origin baked body spawns above terrain")
equal(loading.filename, "objects/sparePartsBox/sparePartsBoxS.xml", "size selects registered baked body")
local sample = box(loading.custom.adsSparePartsBox)
equal(ADS_SparePartsBox.spawnPreview(server, "alternator", "M", nil, "used"), true, "Used preview accepted")
equal(loading.custom.adsSparePartsBox.tier, "USED", "requested tier supplied before load")
local previousLoading = loading
equal(ADS_SparePartsBox.spawnPreview(server, "alternator", "M", nil, "unknown"), false, "unknown preview tier rejected")
equal(loading, previousLoading, "invalid tier does not start loading")
-- A real part takes its size from the component, the model and the cost
-- from the target vehicle and the caller.
ADS_ServiceMaterial = {LOAD_PARAMETER = "adsServiceMaterialCost"}
server.configFileName = "C:/mods/FS25_Fendt/fendt942.xml"
function server:getOwnerFarmId() return 1 end
equal(ADS_SparePartsBox.spawnBox(server, "alternator", "premium", {cost = 812.5}), true, "real part requested")
equal(loading.filename, "objects/sparePartsBox/sparePartsBox.xml", "alternator ships in the M body")
equal(ADS_SparePartsBox.getSpawnFilename("alternator"), "objects/sparePartsBox/sparePartsBox.xml", "getSpawnFilename matches alternator box")
equal(ADS_SparePartsBox.getSpawnFilename("oilFilter"), "objects/engineOilFilter/engineOilFilter.xml", "getSpawnFilename matches oil filter")
equal(ADS_SparePartsBox.spawnBox(server, "alternator", "OEM", {position = {5, 6, 7, 1.25}}), true, "rotated spot accepted")
near(loading.rotation[2], 1.25, "box receives rotY from position[4]")
do
    local boxResult = "unset"
    local prevLogging = Logging
    Logging = {error = function() end}
    equal(ADS_SparePartsBox.spawnBox(server, "alternator", "OEM", {
        callback = function(loaded) boxResult = loaded end
    }), true, "callback box spawn started")
    loading.callback(loading.target, {}, VehicleLoadingState.OK, loading.args)
    equal(boxResult, nil, "onBoxLoaded passes nil when OK returns empty vehicles list")
    Logging = prevLogging
end
equal(ADS_SparePartsBox.spawnBox(server, "alternator", "premium", {cost = 812.5}), true, "real part requested again")
equal(loading.custom.adsSparePartsBox.isPreview, false, "real part is no sample")
equal(loading.custom.adsSparePartsBox.tier, "PREMIUM", "requested tier")
equal(loading.custom.adsSparePartsBox.vehicleModel, "$moddir$FS25_Fendt/fendt942.xml", "fits the target model")
near(loading.custom.adsServiceMaterialCost, 812.5, "purchase cost handed to the material")
do
    local filename = "objects/engineOilFilter/engineOilFilter.xml"
    equal(ADS_SparePartsBox.spawnBox(server, "oilFilter", "OEM"), true, "tractor oil filter requested")
    equal(loading.filename, filename, "oil filter ships in its own body")
    equal(loading.custom.adsSparePartsBox.vehicleName, "Fendt 942 Vario", "tractor gets its own lettering")

    local combine = {
        configFileName = "C:/mods/FS25_Claas/lexion8900.xml",
        getFullName = function() return "Claas Lexion 8900" end,
        getOwnerFarmId = function() return 1 end
    }
    equal(ADS_SparePartsBox.spawnBox(combine, "oilFilter", "PREMIUM", {position = {1, 2, 3}}), true,
        "combine oil filter requested")
    equal(loading.filename, filename, "combine and tractor share the filter body")
    local combineFilter = box(loading.custom.adsSparePartsBox)
    equal(ADS_SparePartsBox.getState(combineFilter).vehicleName, "Claas Lexion 8900", "combine gets its own lettering")
    equal(ADS_SparePartsBox.isCompatible(combineFilter, combine, "oilFilter"), true, "filter fits its combine")
    equal(ADS_SparePartsBox.isCompatible(combineFilter, server, "oilFilter"), false, "shared body keeps model compatibility")
    equal(ADS_SparePartsBox.spawnBox(combine, "fuelFilter", "OEM", {position = {1, 2, 3}}), true,
        "fuel filter requested through the same parts flow")
    equal(loading.filename, "objects/fuelFilter/fuelFilter.xml", "fuel filter ships in its own body")
    equal(loading.custom.adsSparePartsBox.vehicleName, "Claas Lexion 8900", "fuel filter keeps its target model name")

    local hydraulicFilename = "objects/hydraulicOilFilter/hydraulicOilFilter.xml"
    equal(ADS_SparePartsBox.spawnBox(server, "hydraulicOilFilter", "OEM"), true, "separate hydraulic filter requested")
    equal(loading.filename, hydraulicFilename, "separate hydraulic filter has its own body")
    local hydraulic = box(loading.custom.adsSparePartsBox)
    equal(ADS_SparePartsBox.spawnBox(server, "transmissionHydraulicOilFilter", "OEM"), true, "shared circuit filter requested")
    equal(loading.filename, hydraulicFilename, "both circuits share the same filter body")
    equal(loading.custom.adsSparePartsBox.componentId, "transmissionHydraulicOilFilter", "shared circuit keeps its identity")
    equal(ADS_SparePartsBox.isCompatible(hydraulic, server, "transmissionHydraulicOilFilter"), false,
        "shared geometry does not make filters interchangeable")
end
local spawnRolls = 0
math.random = function()
    spawnRolls = spawnRolls + 1
    return spawnRolls == 1 and 0.25 or 0.75
end
equal(ADS_SparePartsBox.spawnBox(server, "alternator", "USED"), true, "used part requested")
near(loading.custom.adsSparePartsBox.resource, 0.6, "resource is generated before loading the new box")
near(loading.custom.adsSparePartsBox.stress, 0.375, "stress is generated before loading the new box")
equal(spawnRolls, 2, "new used box rolls condition once")
local spawnedUsed = box(loading.custom.adsSparePartsBox)
near(spawnedUsed[SPEC].state.resource, 0.6, "onLoad keeps the generated resource")
near(spawnedUsed[SPEC].state.stress, 0.375, "onLoad keeps the generated stress")
equal(spawnRolls, 2, "onLoad does not reroll the new box")
equal(ADS_SparePartsBox.spawnBox(server, "alternator", "USED", {
    partState = {resource = 0.12, stress = 0.08}, position = {4, 5, 6}, cost = 0
}), true, "removed part requested")
near(loading.custom.adsSparePartsBox.resource, 0.12, "removed part keeps its actual resource")
near(loading.custom.adsSparePartsBox.stress, 0.08, "removed part keeps its actual stress")
near(loading.position[2], 5, "removed part uses the consumed box position")
near(loading.custom.adsServiceMaterialCost, 0, "removed part carries no new purchase cost")
equal(spawnRolls, 2, "removed part condition is never rerolled")
local boxedFailure = "v4,ALTERNATOR_FAILURE,0,1,alternator,1"
for _, tier in ipairs({"OEM", "PREMIUM", "AFTERMARKET"}) do
    equal(ADS_SparePartsBox.spawnBox(server, "alternator", tier, {
        partState = {resource = 0.12, stress = 0.08, defect = true,
            defectRevealed = tier ~= "PREMIUM", breakdowns = boxedFailure},
        position = {4, 5, 6}, isUsed = true, cost = 0
    }), true, "removed part keeps original tier: " .. tier)
    local removed = box(loading.custom.adsSparePartsBox)
    local saved = {}
    ADS_SparePartsBox.saveToXMLFile(removed, xml(saved), SAVE_KEY)
    local loaded = box(nil, {xmlFile = xml(saved), key = "vehicles.vehicle(0)"})
    equal(loaded[SPEC].state.tier, tier, "original tier survives save/load")
    equal(loaded[SPEC].state.isUsed, true, "used flag survives save/load")
    near(loaded[SPEC].state.resource, 0.12, "removed resource survives save/load")
    near(loaded[SPEC].state.stress, 0.08, "removed stress survives save/load")
    equal(loaded[SPEC].state.defect, true, "removed defect survives save/load")
    equal(loaded[SPEC].state.defectRevealed, tier ~= "PREMIUM", "discovery survives save/load")
    equal(loaded[SPEC].state.breakdowns, boxedFailure, "terminal failure survives save/load")
    stream, cursor = {}, 0
    ADS_SparePartsBox.onWriteStream(loaded, 1)
    local client = box(nil, nil, true)
    ADS_SparePartsBox.onReadStream(client, 1)
    equal(cursor, #stream, "removed part stream remains symmetrical")
    equal(client[SPEC].state.tier, tier, "original tier survives network sync")
    equal(ADS_SparePartsBox.isUsed(client), true, "used flag survives network sync")
    near(client[SPEC].state.resource, 0.12, "removed resource survives network sync")
    near(client[SPEC].state.stress, 0.08, "removed stress survives network sync")
    equal(client[SPEC].state.defect, false, "box stream does not expose the raw defect")
    equal(client[SPEC].state.defectRevealed, tier ~= "PREMIUM", "only discovered defects are visible on clients")
    equal(client[SPEC].state.breakdowns, "", "box stream does not expose detached faults")
end
equal(spawnRolls, 2, "original-tier removed parts never reroll condition during creation or reload")
local pristineRemoved = box({componentId = "alternator", tier = "OEM", isUsed = true, resource = 1, stress = 0})
equal(ADS_SparePartsBox.isUsed(pristineRemoved), true, "a removed part stays used at full resource and zero stress")
do
    local saved = {}
    ADS_SparePartsBox.saveToXMLFile(pristineRemoved, xml(saved), SAVE_KEY)
    local loaded = box(nil, {xmlFile = xml(saved), key = "vehicles.vehicle(0)"})
    stream, cursor = {}, 0
    ADS_SparePartsBox.onWriteStream(loaded, 1)
    local client = box(nil, nil, true)
    ADS_SparePartsBox.onReadStream(client, 1)
    equal(ADS_SparePartsBox.isUsed(client), true, "pristine used flag survives save/load and network sync")
    equal(cursor, #stream, "pristine used state stream is symmetrical")
end
equal(ADS_SparePartsBox.isUsed(box({resource = 0.7, stress = 0})), true, "legacy wear identifies used parts")
equal(ADS_SparePartsBox.isUsed(box({resource = 1, stress = 0.1})), true, "legacy stress identifies used parts")
equal(ADS_SparePartsBox.isUsed(box({resource = 1, stress = 0})), false, "new part is not used")
equal(ADS_SparePartsBox.spawnBox(server, "alternator", "gold"), false, "unknown tier rejected")
server.configFileName = nil
equal(ADS_SparePartsBox.spawnBox(server, "alternator", "OEM"), false, "vehicle without model rejected")
equal(spawnRolls, 2, "rejected spawns never generate condition")
math.random = originalRandom
ADS_ServiceMaterial = nil

local otherFarm = box(nil); otherFarm.farmId = 2
g_currentMission = {vehicleSystem = {vehicles = {server, sample, otherFarm}}}
equal(ADS_SparePartsBox.clearPreviews(1), 1, "cleanup only own-farm previews")
equal(sample.isDeleted, true, "preview removed")
equal(server.isDeleted, nil, "non-preview retained")
equal(otherFarm.isDeleted, nil, "other farm retained")
g_server = nil
equal(ADS_SparePartsBox.spawnPreview(server, "alternator", "S"), false, "client cannot spawn boxes")
equal(ADS_SparePartsBox.clearPreviews(1), 0, "client cannot delete boxes")

-- Fonts become available after the physical object loads. Exercise the
-- deferred label path and verify it never edits GIANTS' shared font/brand.
local function characters(text)
    local result = {}
    for character in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
        table.insert(result, character)
    end
    return result
end
function utf8Strlen(text) return #characters(text) end
function utf8Substr(text, start, length)
    local values, result = characters(text), {}
    for i = start + 1, math.min(start + length, #values) do result[#result + 1] = values[i] end
    return table.concat(result)
end
texturePaths = {}
local nodeId, textLines, groups, lineStyles = 1000, {}, {}, {}
function createTransformGroup(name) nodeId = nodeId + 1; groups[nodeId] = name; return nodeId end
function clone() return createTransformGroup("badgeClone") end
local parents, layers, clips, deleted, fontColors = {}, {}, {}, {}, {}
function link(parent, child) parents[child] = parent end
function setRotation() end
function entityExists(node) return not deleted[node] end
function setVisibility() end
function setShapeCastShadowmap() end
function setClipDistance(node, distance) clips[node] = distance end
function setShapeDecalLayer(node, layer) layers[node] = layer end
function delete(node)
    deleted[node] = true
    for child, parent in pairs(parents) do
        if parent == node then delete(child) end
    end
end
local coloredLogoAvailable, coloredLogoExtension, uiLogoAvailable = false, ".dds", true
function textureFileExists(filename)
    if string.find(filename, "/brands/", 1, true) ~= nil then
        return coloredLogoAvailable and string.sub(filename, -4) == coloredLogoExtension
    end
    if filename == "brand_fendt.dds" then return uiLogoAvailable end
    return true
end
FontMaterial = {}
function FontMaterial.new() return setmetatable({}, {__index = FontMaterial}) end
function FontMaterial:getClonedShape(parent)
    local node = createTransformGroup("fontShape")
    link(parent, node)
    layers[node], clips[node] = 2, 15 -- Native font clone defaults.
    return node
end
function FontMaterial:setFontCharacter(node, character) return self.characterToCharacterData[character] end
function FontMaterial:setFontCharacterColor(node, r, g, b, a, emissive)
    fontColors[node] = {r, g, b, a, emissive}
end
local base = FontMaterial.new()
base.materialId, base.materialIdNoNormal, base.characterShape = 80, 90, 10
base.spacingX, base.spacingY, base.charToCharSpace = 0.035, 0.055, 0.05
base.characterToCharacterData = {A = {uvIndex = 11}}
g_materialManager = {getFontMaterial = function(_, name)
    equal(name, "GENERIC_BOLD", "label selects the native bold font")
    return base
end}
local labelFont
CharacterLine = {new = function(_, font, count)
    labelFont = font
    local line = {holder = _, rootNode = createTransformGroup("characterLine"), characters = {}, emissiveScale = 0}
    link(_, line.rootNode)
    for i = 1, count do line.characters[i] = font:getClonedShape(line.rootNode) end
    function line:setUseNormalMap() end
    function line:setColor(color, hiddenColor, emissiveScale)
        self.color, self.emissiveScale = color, emissiveScale or self.emissiveScale
        for _, shape in ipairs(self.characters) do
            font:setFontCharacterColor(shape, color[1], color[2], color[3], 1, self.emissiveScale)
        end
    end
    function line:setDecalLayer(layer)
        for _, shape in ipairs(self.characters) do setShapeDecalLayer(shape, layer) end
    end
    function line:setTextAlignment(alignment) self.alignment = alignment end
    function line:setTextVerticalAlignment() end
    function line:setSizeAndScale(size, scaleX) self.size, self.scaleX = size, scaleX end
    function line:setCharacterSpacing(spacing) self.spacing = spacing end
    function line:setText(text)
        equal(utf8Strlen(text), count, "allocated shapes match UTF-8 character count")
        textLines[#textLines + 1] = text
        lineStyles[#lineStyles + 1] = self
        for i, char in ipairs(characters(text)) do
            font:setFontCharacter(self.characters[i], char, self.color)
            setTranslation(self.characters[i], -(i - 0.5) * self.size * self.scaleX, self.size * 0.5, 0)
        end
        setTranslation(self.rootNode, count * self.size * self.scaleX * 0.5, -self.size * 0.5, 0)
    end
    return line
end}
RenderText = {ALIGN_CENTER = 1, VERTICAL_ALIGN_MIDDLE = 2, ALIGN_LEFT = 3}
g_brandManager.getBrandByName = function() return {title = "Fendt", image = "brand_fendt.dds"} end
g_i18n.getText = function(_, key)
    local values = {ads_component_alternator = "Генератор", ads_spare_parts_for_model = "ДЛЯ МОДЕЛИ"}
    return values[key] or key
end
client[SPEC].state.vehicleName = string.rep("Tractor", 10)
ADS_SparePartsBox.onUpdate(client, 16)
equal(client[SPEC].labelsPending, false, "deferred labels built when fonts become ready")
local labelRoot = client[SPEC].labelRoot
equal(scales[labelRoot], nil, "labels need no counter-scale for unscaled body")
near(positions[labelRoot][2], 0, "labels start at visual bottom")
equal(#textLines, 8, "title/model caption/model/tier on each face")
equal(textLines[1], "ALTERNATOR", "English uppercase component name even in Russian game")
equal(textLines[2], "FOR MODEL", "small English model caption")
equal(utf8Strlen(textLines[3]), 48, "long model name cropped by characters")
equal(string.sub(textLines[3], -3), "...", "long name has ellipsis")
equal(labelFont, base, "English label uses the game's font")
equal(base.materialIdNoNormal, 90, "base material not changed")
equal(textLines[4], "PREMIUM", "premium badge text")
equal(texturePaths[1], "images/textures/sparePartsBox/label_premium.dds", "orange premium frame selected")
equal(texturePaths[3], "images/textures/sparePartsBox/logo_backing.dds", "game UI logo gets contrasting backing")
equal(lineStyles[1].alignment, RenderText.ALIGN_LEFT, "title aligned left")
equal(lineStyles[4].alignment, RenderText.ALIGN_CENTER, "tier centered in badge")
for _, index in ipairs({4, 8}) do
    for channel = 1, 4 do near(lineStyles[index].color[channel], 1, "badge uses white lettering") end
    near(lineStyles[index].emissiveScale, 0.5, "white badge uses softer emission")
    for _, shape in ipairs(lineStyles[index].characters) do
        near(fontColors[shape][5], 0.5, "soft white emission reaches every glyph")
    end
end
near(lineStyles[1].emissiveScale, 0, "dark title stays non-emissive")
near(lineStyles[1].color[1], 0.015, "title ink stays dark")
near(lineStyles[2].color[1], 0.10, "caption ink keeps its colour")
near(lineStyles[1].scaleX, 0.64, "title uses condensed lettering")
local labelWidth, labelHeight = 0.8 * 0.90, 0.8 * 0.90 / (8/3)
near(positions[lineStyles[1].holder][1], -labelWidth * 0.445, "title starts inside left margin")
near(positions[lineStyles[3].holder][2], -labelHeight * 0.36, "model inside lower row")
for node, name in pairs(groups) do
    if name == "brandLogo" then
        near(positions[node][1], labelWidth * 0.35, "brand inside upper-right cell")
    end
end

local function verifyLabelLayers(root, needsBacking)
    local counts = {panel = 0, backing = 0, logo = 0}
    for node, material in pairs(materials) do
        local holder = parents[node]
        local face = groups[holder] == "labelFace" and holder or parents[holder]
        if parents[face] == root and not deleted[node] then
            local name = groups[holder]
            local expected = name == "labelFace" and 1 or name == "brandBacking" and 2 or 3
            equal(layers[node], expected, "paper/backing/logo has explicit decal order")
            near(clips[node], 25, "all label planes share clipping distance")
            local kind = name == "labelFace" and "panel" or name == "brandBacking" and "backing" or "logo"
            counts[kind] = counts[kind] + 1
            if kind == "backing" then near(positions[holder][3], 0.001, "backing above paper") end
            if kind == "logo" then near(positions[holder][3], 0.002, "logo a millimetre above backing") end
            equal(materialTextures[material] ~= nil, true, "plane keeps its own texture material")
        end
    end
    equal(counts.panel, 2, "paper present on both faces")
    equal(counts.logo, 2, "logo present on both faces")
    equal(counts.backing, needsBacking and 2 or 0, "backing only for game UI artwork")
    for _, style in ipairs(lineStyles) do
        for _, shape in ipairs(style.characters) do
            equal(layers[shape], 3, "glyphs drawn above paper")
            near(clips[shape], 25, "glyphs share plane clipping distance")
        end
        near(positions[style.holder][3], 0.002, "glyphs separated from paper")
    end
end
verifyLabelLayers(labelRoot, true)

textLines, texturePaths, lineStyles = {}, {}, {}
client[SPEC].state.tier = "USED"
client[SPEC].labelsPending = true
ADS_SparePartsBox.onUpdate(client, 16)
equal(#textLines, 6, "Used has no tier text on either face")
equal(texturePaths[1], "images/textures/sparePartsBox/label_used.dds", "Used frame has no badge")

coloredLogoAvailable = true
texturePaths = {}
client[SPEC].labelsPending = true
ADS_SparePartsBox.onUpdate(client, 16)
equal(texturePaths[2], "images/textures/sparePartsBox/brands/FENDT.dds", "colored logo overrides game UI artwork")
equal(#texturePaths, 2, "colored logo has no dark backing")
verifyLabelLayers(client[SPEC].labelRoot, false)

-- PNG overrides and unavailable UI artwork follow the same label layout.
coloredLogoExtension = ".png"
texturePaths = {}
client[SPEC].labelsPending = true
ADS_SparePartsBox.onUpdate(client, 16)
equal(texturePaths[2], "images/textures/sparePartsBox/brands/FENDT.png", "PNG override supported")
coloredLogoAvailable, uiLogoAvailable = false, false
textLines, texturePaths, lineStyles = {}, {}, {}
client[SPEC].labelsPending = true
ADS_SparePartsBox.onUpdate(client, 16)
equal(textLines[1], "Fendt", "missing logo falls back to brand title")
equal(#texturePaths, 1, "missing logo loads only paper")

uiLogoAvailable = true
for _, tier in ipairs({"OEM", "PREMIUM", "AFTERMARKET"}) do
    textLines, texturePaths, lineStyles = {}, {}, {}
    client[SPEC].state.tier, client[SPEC].labelsPending = tier, true
    ADS_SparePartsBox.onUpdate(client, 16)
    equal(texturePaths[1], "images/textures/sparePartsBox/label_" .. string.lower(tier) .. ".dds", "tier texture " .. tier)
    equal(textLines[4], tier, "tier caption " .. tier)
    near(lineStyles[4].emissiveScale, 0.5, "all tier captions use softer white emission")
    verifyLabelLayers(client[SPEC].labelRoot, true)
end

-- A stream rebuild removes only this box's old tree and keeps other labels.
local neighbour = box({tier = "OEM", brandName = "FENDT"}, nil, true)
ADS_SparePartsBox.onLoadFinished(neighbour)
local neighbourRoot, oldRoot = neighbour[SPEC].labelRoot, client[SPEC].labelRoot
local oldPanelMaterial = getMaterial(client[SPEC].panelTemplate)
local oldLogoMaterial = getMaterial(client[SPEC].logoTemplate)
textLines, texturePaths, lineStyles, stream, cursor = {}, {}, {}, {}, 0
ADS_SparePartsBox.onWriteStream(server, 1)
ADS_SparePartsBox.onReadStream(client, 1)
equal(deleted[oldRoot], true, "stream rebuild deletes the old label tree")
equal(deleted[neighbourRoot], nil, "another box's label tree survives")
equal(getMaterial(client[SPEC].panelTemplate), oldPanelMaterial, "paper template material survives rebuild")
equal(getMaterial(client[SPEC].logoTemplate), oldLogoMaterial, "logo template material survives rebuild")
equal(cursor, #stream, "label rebuild does not change the network format")
verifyLabelLayers(client[SPEC].labelRoot, true)

-- A long part title wraps at a word boundary and stays in the title cell.
-- Use a multiword missing key as the fallback title without adding a fake translation.
local originalDefinition = ADS_Components.getComponentDefinition
ADS_Components.getComponentDefinition = function() return {name = "TRANSMISSION HYDRAULIC CONTROL"} end
textLines = {}
client[SPEC].labelsPending = true
ADS_SparePartsBox.onUpdate(client, 16)
equal(textLines[1], "TRANSMISSION", "long part title wraps first line at word")
equal(textLines[2], "HYDRAULIC CONTROL", "long part title wraps second line at word")
ADS_Components.getComponentDefinition = originalDefinition

-- Verify the real assets as well: a Lua-only mock cannot establish whether a
-- dynamic TransformGroup has a collision mesh or whether it is scaled.
local function readFile(path)
    local file = assert(io.open(path, "r"))
    local value = file:read("*a")
    file:close()
    return value
end
local modDesc = readFile("modDesc.xml")
for name, profile in pairs(ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES) do
    local suffix = name == "M" and "" or name
    local filename = "objects/sparePartsBox/sparePartsBox" .. suffix .. ".xml"
    local contents = readFile(filename)
    equal(string.find(modDesc, 'xmlFilename="' .. filename .. '"', 1, true) ~= nil, true, "baked size registered " .. name)
    local dimensions = string.match(contents, 'physicalSize="([^"]+)"')
    local w, h, l = string.match(dimensions, "(%S+) (%S+) (%S+)")
    near(tonumber(w), profile.width, "physical width agrees with preview " .. name)
    near(tonumber(h), profile.height, "physical height agrees with preview " .. name)
    near(tonumber(l), profile.length, "physical depth agrees with preview " .. name)
    local model = readFile(string.match(contents, "<filename>(.-)</filename>"))
    -- Plane centres differ horizontally. Alpha blending sorts whole shapes
    -- by camera distance, allowing the paper to cover the logo from the left.
    -- Lua mocks cannot catch this: verify both source materials for every size.
    for _, materialName in ipairs({"paper", "brand"}) do
        local material = string.match(model, '<Material name="' .. materialName .. '"[^>]*>')
        equal(material ~= nil, true, "label material exists " .. materialName .. " " .. name)
        equal(string.find(material, 'alphaBlending="false"', 1, true) ~= nil, true,
            "label uses cutout transparency instead of camera sorting " .. materialName .. " " .. name)
    end
    for _, materialName in ipairs({"cardboard", "paper"}) do
        local material = string.match(model, '<Material name="' .. materialName .. '".-</Material>')
        equal(string.find(material, 'customShaderId="50"', 1, true) ~= nil, true,
            "condition material uses vehicle shader " .. materialName .. " " .. name)
        local mask = materialName == "cardboard" and "51" or "52"
        equal(string.find(material, '<Glossmap fileId="' .. mask .. '"', 1, true) ~= nil, true,
            "condition material uses its correct mask " .. materialName .. " " .. name)
    end
    local body = string.match(model, '<Shape name="sparePartsBox"[^>]*>')
    equal(body ~= nil, true, "dynamic root is a mesh " .. name)
    equal(string.find(body, 'dynamic="true"', 1, true) ~= nil, true, "baked root is dynamic " .. name)
    equal(string.find(body, 'scale=', 1, true), nil, "dynamic root has no scale " .. name)
    equal(string.find(model, 'compoundChild=', 1, true), nil, "body has no separately scaled compound geometry " .. name)
    equal(string.find(contents, '<supportsPickUp>true</supportsPickUp>', 1, true) ~= nil, true, "hand pickup enabled " .. name)
end
print("ADS_SparePartsBox: physical size, save/network symmetry, preview ownership and dynamic labels passed")

do
    local radius = 0.0655
    for _, tier in ipairs({"OEM", "AFTERMARKET", "PREMIUM", "USED"}) do
        local componentId = tier == "OEM" and "oilFilter" or "fuelFilter"
        local height = componentId == "oilFilter" and 0.184 or 0.226
        local resource = tier == "OEM" and 1 or 0.25
        local filter = box({componentId = componentId, vehicleName = "Case IH AF11", tier = tier,
            isPreview = false, resource = resource, stress = 0}, nil, true, {0.134, height, 0.134}, radius)
        local spec = filter[SPEC]
        equal(materials[spec.visualNode], nil, "bare filters keep their original material")
        spec.labelSurfaceNode = createTransformGroup("labelSurface")
        spec.beltHullNode = createTransformGroup("filterBeltHull")
        equal(ADS_SparePartsBox.getMeshNodes(filter)[1], spec.beltHullNode, "filter straps use the simplified hull")
        textLines, lineStyles = {}, {}
        local previousTextures = #texturePaths
        ADS_SparePartsBox.onLoadFinished(filter)
        local settings = ADS_Config.SPARE_PARTS_BOX.VISUALS
        local dirt = (1 - resource) ^ settings.DIRT_EXPONENT * settings.DIRT_SCALE
        near(shaderValues[spec.visualNode].scratches_dirt_snow_wetness[2], dirt, "filter body uses the box wear curve")
        near(shaderValues[spec.labelSurfaceNode].scratches_dirt_snow_wetness[2], dirt * settings.LABEL_DIRT_SCALE,
            "filter print area uses the gentler label dirt")
        local hasBadge = tier ~= "USED"
        equal(#textLines, hasBadge and 6 or 4, "cylinder shows title, model and optional tier on each side")
        equal(textLines[2], "CASE IH AF11", "filter front shows the target model directly below its title")
        equal(textLines[hasBadge and 5 or 4], "CASE IH AF11", "filter back shows the same target model")
        equal(#texturePaths - previousTextures, hasBadge and 1 or 0, "badge material is shared by the two faces")
        if hasBadge then
            equal(texturePaths[#texturePaths], "images/textures/sparePartsBox/label_" .. string.lower(tier) .. ".dds",
                "filter reuses the box badge texture")
            equal(textLines[3], tier, "tier is printed on the badge")
            near(lineStyles[3].emissiveScale, 0.5, "badge text uses the box emission")
        end
        equal(#spec.conditionLabelNodes, hasBadge and 2 or 0, "both tier badges are tracked for condition")
        for _, badge in ipairs(spec.conditionLabelNodes) do
            near(shaderValues[badge].scratches_dirt_snow_wetness[2], dirt * settings.LABEL_DIRT_SCALE,
                "tier badge dirt matches the print area")
        end
        local modelLine = lineStyles[2]
        for _, glyph in ipairs(modelLine.characters) do
            local x, _, z = getTranslation(glyph)
            local _, _, holderZ = getTranslation(modelLine.holder)
            near(math.sqrt(x * x + (z + holderZ) ^ 2), radius, "glyph follows the cylindrical print surface")
        end
    end
end

do
    local function readVariant(componentId, title)
        local source = box({componentId = componentId, vehicleName = "Case IH AF11", isPreview = false,
            resource = 0.3, stress = 0}, nil, nil, {0.134, 0.208, 0.134})
        local client = box(nil, nil, true, {0.134, 0.208, 0.134})
        local spec = client[SPEC]
        spec.labelRadius = 0.0655
        spec.beltHullNode = createTransformGroup("hydraulicBeltHull")
        stream, cursor, textLines = {}, 0, {}
        ADS_SparePartsBox.onWriteStream(source, 1)
        ADS_SparePartsBox.onReadStream(client, 1)
        equal(cursor, #stream, "shared filter needs no extra network fields")
        equal(textLines[1], title, "hydraulic filter label uses the streamed circuit")
        equal(textLines[4], title, "both sides show the same circuit")
        equal(ADS_SparePartsBox.getMeshNodes(client)[1], spec.beltHullNode, "hydraulic filter uses its belt proxy")
        local color = shaderValues[spec.visualNode].colorScale
        equal(color.materialIndex, 0, "only the enamel shell gets the circuit paint")
        return color
    end
    local hydraulic = readVariant("hydraulicOilFilter", "HYDRAULIC FILTER")
    local transmission = readVariant("transmissionHydraulicOilFilter", "TRANS./HYD. FILTER")
    equal(hydraulic[3] > transmission[3], true, "hydraulic and shared circuit filters have distinct paint")
end

do
    local source = box({componentId = "hydraulicOilFilter", vehicleName = "Case IH AF11", tier = "PREMIUM",
        isPreview = false, vehicleModel = ADS_SparePartsBox.getVehicleModelKey(server), resource = 0.3, stress = 0})
    source[SPEC].labelRadius = 0.0655
    equal(ADS_SparePartsBox.isGrippable(source), true, "loose filter can be gripped")
    equal(ADS_SparePartsBox.isGrippable(server), true, "a boxed part of any size can be gripped as well")
    equal(ADS_SparePartsBox.getHandToolFilename(source), ADS_SparePartsBox.FILTER_HAND_FILENAME,
        "a loose filter keeps its own proxy")
    equal(ADS_SparePartsBox.getHandToolFilename(server), ADS_SparePartsBox.BOX_HAND_FILENAME,
        "a parts box uses the carry proxy")
    for _, sizeName in ipairs({"S", "M", "L"}) do
        equal(ADS_SparePartsBox.getSizeName(ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES[sizeName]), sizeName,
            "hand pose follows the box size " .. sizeName)
        equal(ADS_Config.SPARE_PARTS_BOX.HAND_POSE[sizeName] ~= nil, true, "hand pose configured for " .. sizeName)
    end
    equal(ADS_SparePartsBox.reserve(source, "vehicle-1", 1), true, "loose filter can still be reserved")
    equal(ADS_SparePartsBox.isGrippable(source), false, "reserved filter cannot be gripped")
    ADS_SparePartsBox.release(source)
    local previousCanisters = ADS_Canisters
    ADS_Canisters = {isParked = function(object) return object == source end}
    equal(ADS_SparePartsBox.reserve(source, "vehicle-1", 1), false, "held filter cannot be reserved")
    equal(ADS_SparePartsBox.isCompatible(source, server, "hydraulicOilFilter"), false, "workshop skips the held filter")
    equal(ADS_SparePartsBox.getIsInUse(source, function() return false end), true, "held filter cannot be sold")
    ADS_Canisters = previousCanisters

    local client = box(nil, nil, true, {0.134, 0.208, 0.134})
    local spec = client[SPEC]
    spec.labelRadius = 0.0655
    local previousClone, previousChildAt = clone, getChildAt
    local sleeves = {}
    function clone(node)
        local copy = previousClone(node)
        if node == spec.visualNode then
            sleeves[copy] = createTransformGroup("clonedSleeve")
            link(copy, sleeves[copy])
        end
        return copy
    end
    function getChildAt(node, index) return index == 0 and sleeves[node] or nil end

    local tool = {isClient = true}
    local grip = createTransformGroup("filterGrip")
    ADS_SparePartsBox.applyHandVisuals(client, tool, grip)
    local hand = spec.handVisuals
    equal(parents[hand.root], grip, "hand gets its own visible filter subtree")
    equal(hand.labelSurfaceNode, sleeves[hand.visualNode], "the sleeve comes from the body clone")
    ADS_SparePartsBox.applyHandVisuals(client, tool, grip)
    equal(spec.handVisuals, hand, "a repeated proxy update does not duplicate the model")
    stream, cursor, textLines = {}, 0, {}
    ADS_SparePartsBox.onWriteStream(source, 1)
    ADS_SparePartsBox.onReadStream(client, 1)
    equal(textLines[8], "CASE IH AF11", "held filter picks up the target name from late state")
    equal(textLines[9], "PREMIUM", "held filter picks up the tier from late state")
    equal(shaderValues[hand.visualNode].colorScale[3], shaderValues[spec.visualNode].colorScale[3], "hand retains the circuit paint")
    equal(shaderValues[hand.visualNode].scratches_dirt_snow_wetness[2],
        shaderValues[spec.visualNode].scratches_dirt_snow_wetness[2], "hand retains the resource dirt")
    ADS_SparePartsBox.clearHandVisuals(client, tool)
    equal(spec.handVisuals, nil, "release clears the filter's proxy reference")
    equal(deleted[hand.root], true, "release deletes the cloned visuals")
    clone, getChildAt = previousClone, previousChildAt
end

-- Condition is applied on events, with full-resolution paper masks and
-- untouched text/logo materials. Both new and loaded objects use one curve.
do
    local parameter = "scratches_dirt_snow_wetness"
    local settings = ADS_Config.SPARE_PARTS_BOX.VISUALS
    local function dirtOf(node) return shaderValues[node][parameter][2] end
    local returned = box({componentId = "alternator", tier = "OEM", isUsed = true, resource = 1, stress = 0}, nil, true)
    equal(materialTextures[getMaterial(returned[SPEC].visualNode)], resealedTexture, "a pristine removed part has a cut seal")
    local newStock = box({componentId = "alternator", resource = 1, stress = 0}, nil, true)
    equal(materials[newStock[SPEC].visualNode], nil, "new stock keeps its factory seal")
    g_isDedicatedServer = true
    local headless = box({tier = "USED", resource = 0.5}, nil, true)
    equal(materials[headless[SPEC].visualNode], nil, "headless client does not request carton materials")
    g_isDedicatedServer = nil
    local function visualBox(resource, tier, physicalSize)
        local item = box({componentId = "alternator", tier = tier or "USED",
            resource = resource, stress = 0.298, brandName = "FENDT"}, nil, true, physicalSize)
        ADS_SparePartsBox.onLoadFinished(item)
        return item
    end
    local previousDirt = -1
    for _, resource in ipairs({1, 0.9, 0.83, 0.6, 0.5, 0}) do
        local item = visualBox(resource)
        local spec = item[SPEC]
        local amount = (1 - resource) ^ settings.DIRT_EXPONENT * settings.DIRT_SCALE
        near(dirtOf(spec.visualNode), amount, "body follows smooth resource curve")
        equal(amount > previousDirt, true, "dirt increases monotonically with lost resource")
        previousDirt = amount
        equal(#spec.conditionLabelNodes, 2, "paper on both faces cached")
        for _, node in ipairs(spec.conditionLabelNodes) do
            near(dirtOf(node), amount * settings.LABEL_DIRT_SCALE, "paper has gentler dirt")
            near(shaderValues[node][parameter][1], 0, "no scratches")
            near(shaderValues[node][parameter][3], 0, "no snow")
            near(shaderValues[node][parameter][4], 0, "no wetness")
        end
        near(shaderValues[spec.visualNode].dirtColor[1], settings.DIRT_COLOR[1], "dirt color follows config")
        equal(shaderValues[spec.panelTemplate], nil, "paper template stays clean")
        equal(shaderValues[spec.logoTemplate], nil, "logo template never receives dirt")
        local calls = shaderCalls
        for _ = 1, 100 do ADS_SparePartsBox.onUpdate(item, 16) end
        equal(shaderCalls, calls, "no per-frame shader updates after label creation")
    end
    local dirtyBox = visualBox(0.5)
    local dirtyNode = dirtyBox[SPEC].visualNode
    for _, tier in ipairs({"OEM", "AFTERMARKET", "PREMIUM"}) do
        near(dirtOf(visualBox(1, tier)[SPEC].visualNode), 0, tier .. " new box is clean")
    end
    near(dirtOf(dirtyNode), 0.5 ^ settings.DIRT_EXPONENT * settings.DIRT_SCALE,
        "new boxes do not clear another box's dirt")
    for _, profile in pairs(ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES) do
        local item = visualBox(0.6, "USED", {profile.width, profile.height, profile.length})
        near(dirtOf(item[SPEC].visualNode), 0.4 ^ settings.DIRT_EXPONENT * settings.DIRT_SCALE,
            "all sizes use the same resource curve")
        for _, node in ipairs(item[SPEC].conditionLabelNodes) do
            near(scales[node][1] / scales[node][2], 8/3, "aging keeps landscape label aspect")
        end
    end
    local calls = shaderCalls
    local savedBox = box({componentId = "alternator", tier = "USED", resource = 0.83, stress = 0.298})
    equal(shaderCalls, calls, "dedicated server does no shader work")
    local pending = box(nil, nil, true)
    near(dirtOf(pending[SPEC].visualNode), 0, "missing client condition stays clean before stream")
    local grip, tool = createTransformGroup("boxGrip"), {isClient = true}
    ADS_SparePartsBox.applyCarryVisuals(pending, tool, grip)
    local firstCopy = pending[SPEC].carryVisuals.root
    stream, cursor = {}, 0
    ADS_SparePartsBox.onWriteStream(savedBox, 1)
    ADS_SparePartsBox.onReadStream(pending, 1)
    local sealedMaterial = getMaterial(pending[SPEC].visualNode)
    equal(materialTextures[sealedMaterial], resealedTexture, "initial stream selects the hand-taped carton")
    equal(deleted[firstCopy], true, "late identity replaces the provisional carry model")
    equal(parents[pending[SPEC].carryVisuals.root], grip, "rebuilt carry model uses the same grip")
    ADS_SparePartsBox.clearCarryVisuals(pending, tool)
    near(dirtOf(pending[SPEC].visualNode), 0.17 ^ settings.DIRT_EXPONENT * settings.DIRT_SCALE,
        "joining client receives authoritative dirt")
    equal(cursor, #stream, "visuals add no network fields")
    local oldRoot, oldPanels = pending[SPEC].labelRoot, pending[SPEC].conditionLabelNodes
    pending[SPEC].labelsPending = true
    ADS_SparePartsBox.onUpdate(pending, 16)
    equal(deleted[oldRoot], true, "old labels removed on rebuild")
    equal(getMaterial(pending[SPEC].visualNode), sealedMaterial, "rebuilding the label keeps the same tape material")
    for index, node in ipairs(pending[SPEC].conditionLabelNodes) do
        equal(node ~= oldPanels[index], true, "shader node cache replaced on rebuild")
        near(dirtOf(node), dirtOf(pending[SPEC].visualNode) * settings.LABEL_DIRT_SCALE,
            "rebuilt labels immediately restore their condition")
    end
    settings.ENABLED = false
    pending[SPEC].labelsPending = true
    ADS_SparePartsBox.onUpdate(pending, 16)
    near(dirtOf(pending[SPEC].visualNode), 0, "disabled effect clears body")
    equal(materialTextures[getMaterial(pending[SPEC].visualNode)], "images/textures/airFilterBox/airFilterBox_diffuse.dds",
        "disabled effect restores factory packaging")
    for _, node in ipairs(pending[SPEC].conditionLabelNodes) do near(dirtOf(node), 0, "disabled effect clears paper") end
    settings.ENABLED = true
    for _, style in ipairs(lineStyles) do
        for _, node in ipairs(style.characters) do
            equal(shaderValues[node], nil, "glyph materials never receive condition parameters")
        end
    end
    for node in pairs(shaderValues) do
        if layers[node] ~= nil then equal(layers[node], 1, "only paper planes receive condition parameters") end
    end
    print("ADS_SparePartsBox: smooth per-instance aging, label rebuilds, sizes and network load passed")
end
