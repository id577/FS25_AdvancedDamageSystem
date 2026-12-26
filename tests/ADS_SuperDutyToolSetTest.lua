-- A new service body gets the three physical case tools in its own upper paint.
-- Their identity and slot assignments use the existing toolbox lifecycle.
g_currentModDirectory, g_currentModName = "", "ADS_TEST"
g_server = {}
VehiclePropertyState = {OWNED = 1, LEASED = 2, SHOP_CONFIG = 3}
VehicleLoadingState = {OK = 1}
getWorldTranslation = function() return 1, 2, 3 end
getWorldRotation = function() return 0, 0, 0 end
ADS_Utils = {getDropPositionBesideVehicle = getWorldTranslation}
ADS_MobileCharger = {removeCables = function() end}
ADS_ObjectStorage = {getSavegame = function(body, savegame) return body.objectStorageSnapshot or savegame end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_ToolCase.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")

local Skid, Storage, Canisters = ADS_FieldServiceSkid, ADS_VehicleToolBox, ADS_Canisters
local bodyPath = "objects/superDutyWorkshop/superDutyWorkshop.xml"
local specKey = "spec_ADS_TEST.adsFieldServiceSkid"
local toolPaths = Canisters.CASE_TOOL_ITEMS
Canisters.parkStoredServer = function(item) item.parked = true end
Canisters.unparkStoredServer = function(item) item.parked = nil end
Canisters.isParked = function(item) return item.parked == true end
Canisters.isStored = Canisters.isParked

local function readPalette(filename, paintConfig)
    local file = assert(io.open(filename))
    local xml = file:read("*a")
    file:close()
    local section = assert(xml:match("<" .. paintConfig .. "Configurations[^>]*>(.-)</" .. paintConfig .. "Configurations>"))
    local palette = {}
    for saveId in section:gmatch("<" .. paintConfig .. "Configuration%s+[^>]-saveId=\"([^\"]+)\"") do
        palette[#palette + 1] = saveId
    end
    return palette
end

local upperPalette = readPalette(bodyPath, "designColor")
local palettes = {}
for _, filename in ipairs(toolPaths) do
    palettes[filename] = readPalette(filename, "baseColor")
    assert(#upperPalette == 14 and #palettes[filename] == 14)
end
ConfigurationUtil = {
    getConfigItemByConfigId = function(filename, config, index)
        assert(filename == bodyPath and config == "designColor", "only take the SU-400 upper paint")
        return {saveId = upperPalette[index] or "CUSTOM_COLOR"}
    end,
    getConfigIdBySaveId = function(filename, config, saveId)
        assert(config == "baseColor", "the tools use their own paint configuration")
        for id, candidate in ipairs(palettes[filename]) do
            if candidate == saveId then return id end
        end
        if saveId == "CUSTOM_COLOR" then return 15 end
    end
}

local requests, tools = {}, {}
VehicleLoadingData = {new = function()
    return {
        setFilename = function(self, filename) self.filename = filename end,
        setConfigurations = function(self, configurations) self.configurations = configurations end,
        setConfigurationData = function(self, configurationData) self.configurationData = configurationData end,
        setPosition = function() end,
        setOwnerFarmId = function(self, farmId) self.farmId = farmId end,
        setPropertyState = function(self, propertyState) self.propertyState = propertyState end,
        load = function(self, callback, body, args)
            requests[#requests + 1] = self
            local item = {configFileName = self.filename, customEnvironment = g_currentModName, uniqueId = tostring(#requests)}
            tools[#tools + 1] = item
            callback(body, {item}, VehicleLoadingState.OK, args)
        end
    }
end}
g_currentMission = {vehicleSystem = {vehicles = tools}}

local function newBody()
    return {isServer = true, [specKey] = {isBed = true}, configFileName = bodyPath, rootNode = 1,
        propertyState = VehiclePropertyState.OWNED, configurations = {baseColor = 2, designColor = 4},
        vehicleLoadingData = {}, getOwnerFarmId = function() return 7 end}
end
local function loadBody(body, savegame)
    Skid.onPostLoad(body, savegame)
    Skid.onRegistered(body)
end

local body = newBody()
loadBody(body)
Skid.onRegistered(body)
assert(#requests == #toolPaths, "registering twice still spawns just one physical set")
local slots, capacity = Storage.getSlots(body)
assert(capacity == 8 and slots[4] == nil, "the included tools occupy only three shared slots")
for slot, request in ipairs(requests) do
    assert(request.filename == toolPaths[slot] and slots[slot] == tools[slot] and tools[slot].parked)
    assert(request.farmId == 7 and request.propertyState == VehiclePropertyState.OWNED)
    local color = request.configurations.baseColor
    assert(upperPalette[4] == "OXBLOOD" and color == 5 and palettes[request.filename][color] == upperPalette[4],
        "paint follows the stable palette saveId across different indices")
end

assert(Storage.removeStoredItemServer(tools[1]), "a tool comes out as its original world object")
local saveKey = "vehicles.vehicle(0)"
local storageKey = saveKey .. ".ADS_TEST.adsFieldServiceSkid"
local values = {}
local xml = {
    setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key) return values[key] end,
    hasProperty = function(_, key) return values[key .. "#slot"] ~= nil end
}
Skid.saveToXMLFile(body, xml, storageKey)
Storage.reset()
local reloaded = newBody()
loadBody(reloaded, {key = saveKey, xmlFile = xml})
Storage.update(0)
assert(#requests == 3 and Storage.getSlotItem(reloaded, 1) == nil
    and Storage.getSlotItem(reloaded, 2) == tools[2] and Storage.getSlotItem(reloaded, 3) == tools[3],
    "reload restores stored IDs and does not replace a removed tool")

local resetBody = newBody()
loadBody(resetBody, {key = saveKey, xmlFile = xml, resetVehicles = true})
Skid.onDelete(reloaded)
Storage.update(500)
assert(#requests == 3 and Storage.getSlotItem(resetBody, 2) == nil and not tools[2].parked and not tools[3].parked,
    "reset issues no kit and the removed body's surviving tools leave storage")

local legacy = {key = saveKey, xmlFile = {hasProperty = function() return false end, getValue = function() end}}
values[storageKey .. "#toolSetInitialized"] = nil
loadBody(newBody(), {key = saveKey, xmlFile = xml})
assert(#requests == 3, "pending saved objects protect a nonempty legacy locker")
Storage.reset()
local withdrawn, preview, lease, used, client = newBody(), newBody(), newBody(), newBody(), newBody()
withdrawn.objectStorageSnapshot = legacy
preview.propertyState, lease.propertyState = VehiclePropertyState.SHOP_CONFIG, VehiclePropertyState.LEASED
used.vehicleLoadingData.saleItem = {}
client.isServer = false
for _, candidate in ipairs({withdrawn, preview, lease, used, client}) do loadBody(candidate) end
local oldLease = newBody()
Skid.onPostLoad(oldLease, legacy)
oldLease.propertyState = VehiclePropertyState.LEASED
Skid.onRegistered(oldLease)
assert(#requests == 3, "storage withdrawals, previews, leases, used listings and clients grant no kit")

local custom = newBody()
custom.configurations.designColor = 15
local paint = {0.25, 0.5, 0.75}
custom.configurationData = {designColor = {[15] = {color = paint, materialTemplateName = "calibratedPaint"}}}
loadBody(custom)
assert(#requests == 6)
for i = 4, 6 do
    local request = requests[i]
    assert(request.configurations.baseColor == 15)
    local detail = request.configurationData.baseColor[15]
    assert(detail.color ~= paint and detail.color[1] == 0.25 and detail.color[2] == 0.5 and detail.color[3] == 0.75
        and detail.materialTemplateName == "calibratedPaint", "each tool preserves the upper custom paint")
end

local missingPaint = newBody()
missingPaint.configurations.designColor = 15
loadBody(missingPaint)
assert(#requests == 9)
for i = 7, 9 do
    assert(requests[i].configurations.baseColor == 1 and requests[i].configurationData == nil,
        "fallback avoids a native custom color configuration without save/stream data")
end

local oldEmpty = newBody()
oldEmpty.configurations.designColor = 5
loadBody(oldEmpty, legacy)
assert(#requests == 12 and requests[10].configurations.baseColor == 4, "upgrade an empty old SLATE_BLUE body once")
for slot = 1, 3 do
    assert(Storage.removeStoredItemServer(Storage.getSlotItem(oldEmpty, slot)))
end
values = {}
Skid.saveToXMLFile(oldEmpty, xml, storageKey)
assert(values[storageKey .. "#toolSetInitialized"] == true)
Storage.reset()
loadBody(newBody(), {key = saveKey, xmlFile = xml})
assert(#requests == 12, "emptying the upgraded drawer and reloading must not replace the tools")

print("ADS_SuperDutyToolSetTest: passed")
