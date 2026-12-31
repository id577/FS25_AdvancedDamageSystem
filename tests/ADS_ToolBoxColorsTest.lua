-- Equipment paint must reach separately spawned tools in either load order,
-- and keep the active paint and owned options when migrating older saves.
local function equal(actual, expected, message)
    assert(actual == expected, string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

g_currentModName = "ADS_TEST"
g_currentModDirectory = ""
Utils = {
    prependedFunction = function(original, before)
        return function(...)
            before(...)
            return original(...)
        end
    end,
    appendedFunction = function(original, after)
        return function(...)
            original(...)
            after(...)
        end
    end,
    overwrittenFunction = function(original, replacement)
        return function(self, ...) return replacement(self, original, ...) end
    end
}
I3DUtil = {indexToObject = function(_, key, mappings) return mappings[key] end}
local slots = {}
setMaterialSlotName = function(node, _, name) slots[node] = name end
local applied = {}
local paint = {}
setShaderParameter = function(node, parameter, r, g, b, _, shared, index)
    equal(parameter, "colorScale", "paint shader parameter")
    equal(shared, false, "paint belongs to this equipment instance")
    paint[node] = {r, g, b, index}
end
VehicleMaterial = {new = function()
    return {
        loadFromXML = function(self, xml, key) self.texture = xml:getValue(key .. ".textures#diffuse") end,
        applyToMaterial = function(self, node) applied[node] = self.texture end
    }
end}
local nativeColorItemCalls = 0
VehicleConfigurationItemColor = {onPostLoad = function(item, vehicle)
    nativeColorItemCalls = nativeColorItemCalls + 1
    if vehicle.configFileName == "objects/toolBox/toolBox.xml" and item.configName == "baseColor" then
        for _, node in ipairs({1, 2}) do equal(slots[node], "adsToolBox_mat", "slot prepared before VehicleConfigurationItemColor.onPostLoad") end
        equal(slots[3], nil, "dark trim is excluded from recoloring")
    end
end}
local nativeCalls = 0
VehicleConfigurationDataMaterial = {onLoadFinished = function(vehicle, item)
    nativeCalls = nativeCalls + 1
    if vehicle.configFileName == "objects/toolBox/toolBox.xml" and item.configName == "baseColor" then
        for _, node in ipairs({1, 2}) do equal(slots[node], "adsToolBox_mat", "slot prepared before native loader") end
        equal(slots[3], nil, "dark trim is excluded from recoloring")
    end
end}
HandToolHolder = {onSpawnedHandToolLoaded = function(holder, handTool)
    holder.spawnedHandTool = handTool
end}
HandToolHolderActivatable = { run = function() end }
getNumOfChildren = function(node) return node == 1 and 2 or 0 end
getChildAt = function(_, index) return index + 2 end
getHasClassId = function() return true end
getName = function(node) return node == 3 and "darkTrim" or "casePaint_panel" end
ClassIds = { SHAPE = 1 }

local configs, paths = {}, {}
for index, color in ipairs({"graphite", "navy", "olive"}) do
    local configKey = string.format("vehicle.baseColorConfigurations.baseColorConfiguration(%d)", index - 1)
    local colorValue = index / 10
    configs[index] = {configName = "baseColor", configKey = configKey,
        getColorAndMaterialFromVehicle = function() return {colorValue, 0.2, 0.3} end}
    local key = configKey .. ".material(1)"
    paths[key .. "#materialSlotName"] = "adsImpactWrench_mat"
    paths[key .. ".textures#diffuse"] = "impactWrench_" .. color .. "_diffuse.dds"
end
local selectedPaint = {0.17, 0.32, 0.45}
local cartConfig = {configName = "baseColor", getColorAndMaterialFromVehicle = function() return selectedPaint end}
VehicleLoadingData = {
    setSavegameData = function(data)
        data.configurations = data.configurations or {}
        data.boughtConfigurations = {}
    end
}
ConfigurationUtil = {
    getConfigItemByConfigId = function(filename, name, index)
        equal(name, "baseColor", "read native color configuration")
        return filename == "objects/toolBox/toolBox.xml" and configs[index] or cartConfig
    end,
    getConfigIdBySaveId = function(filename, name, id)
        equal(name, "baseColor", "migrate to native color configuration")
        if filename == "objects/toolBox/toolBox.xml" then
            return ({GRAPHITE = 1, NAVY = 2, OLIVE = 3})[id]
        end
        return ({SAFETY_YELLOW = 1, SIGNAL_RED = 2, COBALT_BLUE = 3})[id]
    end
}
dofile("scripts/items/ADS_HandTools.lua")
adsHandTools.installToolBoxColorHooks()

local box = {
    configFileName = "objects/toolBox/toolBox.xml", configurations = {baseColor = 2}, components = {},
    i3dMappings = {toolBox_vis = 1},
    xmlFile = {
        getValue = function(_, key) return paths[key] end,
        iterate = function(_, key, callback) callback(2, key .. "(1)") end
    }
}
local wrench = {components = {}, i3dMappings = {wrench_vis = 4}}
local holder = {parent = box}
local ratchet = {components = {}, i3dMappings = {accentUpper = 7}}
local pliers = {components = {}, i3dMappings = {accentUpper = 8, accentLower = 9}}
local ratchetHolder, pliersHolder = {parent = box}, {parent = box}
box.spec_handToolHolders = {handToolHolders = {holder, ratchetHolder, pliersHolder}}

-- Configuration first, then async wrench spawn.
VehicleConfigurationItemColor.onPostLoad({configName = "baseColor", configKey = ""}, box)
VehicleConfigurationDataMaterial.onLoadFinished(box, configs[2])
HandToolHolder.onSpawnedHandToolLoaded(holder, wrench)
equal(applied[4], "impactWrench_navy_diffuse.dds", "late wrench takes selected color")

-- Custom unlimited-color configuration (empty configKey) falls back to colorScale on the wrench.
local customConfig = {
    configName = "baseColor",
    configKey = "",
    getColorAndMaterialFromVehicle = function() return {0.42, 0.13, 0.77} end
}
VehicleConfigurationDataMaterial.onLoadFinished(box, customConfig)
equal(paint[4][1], 0.42, "custom unlimited color applies colorScale to existing wrench")
equal(paint[4][4], 0, "wrench colorScale targets material 0")
VehicleConfigurationDataMaterial.onLoadFinished(box, configs[2])
HandToolHolder.onSpawnedHandToolLoaded(ratchetHolder, ratchet)
HandToolHolder.onSpawnedHandToolLoaded(pliersHolder, pliers)
for node = 7, 9 do
    equal(paint[node][1], 0.2, "late tool accent takes selected case color")
    equal(paint[node][4], 0, "only the accent subset is painted")
end

-- Wrench first, then configuration change (also the shop preview path).
box.configurations.baseColor = 3
VehicleConfigurationDataMaterial.onLoadFinished(box, configs[3])
equal(applied[4], "impactWrench_olive_diffuse.dds", "existing wrench follows color change")
for node = 7, 9 do equal(paint[node][1], 0.3, "existing accent follows the case color change") end

box.configurations = {}
HandToolHolder.onSpawnedHandToolLoaded(holder, wrench)
equal(applied[4], "impactWrench_graphite_diffuse.dds", "older save uses default color")

applied[4] = nil
VehicleConfigurationDataMaterial.onLoadFinished(box, {configName = "wheel"})
equal(applied[4], nil, "unrelated configuration leaves wrench alone")
HandToolHolder.onSpawnedHandToolLoaded({parent = {configFileName = "otherMod/objects/toolBox/toolBox.xml"}}, wrench)
equal(applied[4], nil, "other holders leave materials alone")
HandToolHolder.onSpawnedHandToolLoaded(holder, nil)
equal(applied[4], nil, "failed tool load is safe")
equal(nativeCalls, 5, "native material loader preserved")
equal(nativeColorItemCalls, 1, "native VehicleConfigurationItemColor loader preserved")

for _, data in ipairs({
    {"objects/airCompressor/airCompressor.xml", "compressorVisual", 0, "gunVisual", 1},
    {"objects/oilDispenser/oilDispenser.xml", "body", 1, "gun_body", 2},
    {"objects/oilDrainCart/oilDrainCart.xml", "cartVisual", 2, "gun_body", 2}
}) do
    local vehicle = {configFileName = data[1], configurations = {baseColor = 2}, components = {},
        i3dMappings = {[data[2]] = 5}}
    if data[2] == "body" then vehicle.i3dMappings.fdBatteryKit = 7 end
    if data[2] == "cartVisual" then
        vehicle.i3dMappings.odBatteryKit, vehicle.i3dMappings.odTankKit = 8, 9
    end
    local gun = {components = {}, i3dMappings = {[data[4]] = 6}}
    local gunHolder = {parent = vehicle}
    vehicle.spec_handToolHolders = {handToolHolders = {gunHolder}}
    VehicleConfigurationDataMaterial.onLoadFinished(vehicle, cartConfig)
    HandToolHolder.onSpawnedHandToolLoaded(gunHolder, gun)
    if vehicle.i3dMappings.fdBatteryKit then
        equal(paint[7][4], 0, "only the powder-coated frame of the FD-200 kit")
        equal(paint[7][1], paint[5][1], "the battery tray matches the frame")
    end
    if vehicle.i3dMappings.odTankKit then
        for _, part in ipairs({8, 9}) do
            equal(paint[part][4], 0, "OD-65 option paint leaves the hardware and badges alone")
            equal(paint[part][1], paint[5][1], "the battery and tank match the OD-65 frame")
        end
    end
    equal(paint[5][4], data[3], "cart paint slot")
    equal(paint[6][4], data[5], "gun paint slot")
    equal(paint[6][1], paint[5][1], "late gun inherits the cart color")
    selectedPaint = {0.09, 0.11, 0.14}
    VehicleConfigurationDataMaterial.onLoadFinished(vehicle, cartConfig)
    equal(paint[6][1], selectedPaint[1], "existing gun follows cart configuration")
end

-- The drum trolley has no gun: only its frame is painted.
local drumTrolley = {configFileName = "objects/drumTrolley/drumTrolley.xml", configurations = {baseColor = 2}, components = {},
    i3dMappings = {body = 5}}
VehicleConfigurationDataMaterial.onLoadFinished(drumTrolley, cartConfig)
equal(paint[5][4], 0, "drum trolley paint slot")
equal(paint[5][1], selectedPaint[1], "drum trolley follows its configuration")

local saved = {
    ["c0#name"] = "design", ["c0#id"] = "1", ["c0#isActive"] = false,
    ["c1#name"] = "design", ["c1#id"] = "2", ["c1#isActive"] = true
}
local savegame = {key = "vehicle", xmlFile = {
    iterator = function() return ipairs({"c0", "c1"}) end,
    getValue = function(_, key) return saved[key] end
}}
for _, filename in ipairs({"objects/toolBox/toolBox.xml", "objects/greaseGun/greaseGunItem.xml"}) do
    local loadingData = {storeItem = {xmlFilename = filename}}
    VehicleLoadingData.setSavegameData(loadingData, savegame)
    equal(loadingData.configurations.baseColor, 2, "active legacy color migrates")
    equal(loadingData.boughtConfigurations.baseColor[1], true, "previously owned legacy color migrates")
    loadingData.configurations.baseColor = 7
    VehicleLoadingData.setSavegameData(loadingData, savegame)
    equal(loadingData.configurations.baseColor, 7, "explicit base color takes priority")
end
print("ADS_ToolBoxColorsTest: passed")
