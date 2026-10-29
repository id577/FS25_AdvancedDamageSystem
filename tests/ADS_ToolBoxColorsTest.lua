-- Native design material changes must reach all LODs and the separately
-- spawned wrench in either asynchronous load order, without changing other tools.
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
    end
}
I3DUtil = {indexToObject = function(_, key, mappings) return mappings[key] end}
local slots = {}
setMaterialSlotName = function(node, _, name) slots[node] = name end
local applied = {}
VehicleMaterial = {new = function()
    return {
        loadFromXML = function(self, xml, key) self.texture = xml:getValue(key .. ".textures#diffuse") end,
        applyToMaterial = function(self, node) applied[node] = self.texture end
    }
end}
local nativeCalls = 0
VehicleConfigurationDataMaterial = {onLoadFinished = function(vehicle)
    nativeCalls = nativeCalls + 1
    if vehicle.configFileName == "objects/toolBox/toolBox.xml" then
        for _, node in ipairs({1, 2, 3}) do equal(slots[node], "adsToolBox_mat", "slot prepared before native loader") end
    end
end}
HandToolHolder = {onSpawnedHandToolLoaded = function(holder, handTool)
    holder.spawnedHandTool = handTool
end}
dofile("scripts/items/ADS_HandTools.lua")
adsHandTools.installToolBoxColorHooks()

local paths = {}
for index, color in ipairs({"graphite", "navy", "olive"}) do
    local key = string.format("vehicle.designConfigurations.designConfiguration(%d).material(1)", index - 1)
    paths[key .. "#materialSlotName"] = "adsImpactWrench_mat"
    paths[key .. ".textures#diffuse"] = "impactWrench_" .. color .. "_diffuse.dds"
end
local box = {
    configFileName = "objects/toolBox/toolBox.xml", configurations = {design = 2}, components = {},
    i3dMappings = {toolBox_lod0 = 1, toolBox_lod1 = 2, toolBox_lod2 = 3},
    xmlFile = {
        getValue = function(_, key) return paths[key] end,
        iterate = function(_, key, callback) callback(2, key .. "(1)") end
    }
}
local wrench = {components = {}, i3dMappings = {wrench_vis = 4}}
local holder = {parent = box}
box.spec_handToolHolders = {handToolHolders = {holder}}
local config = {configName = "design"}

-- Configuration first, then async wrench spawn.
VehicleConfigurationDataMaterial.onLoadFinished(box, config)
HandToolHolder.onSpawnedHandToolLoaded(holder, wrench)
equal(applied[4], "impactWrench_navy_diffuse.dds", "late wrench takes selected color")

-- Wrench first, then configuration change (also the shop preview path).
box.configurations.design = 3
VehicleConfigurationDataMaterial.onLoadFinished(box, config)
equal(applied[4], "impactWrench_olive_diffuse.dds", "existing wrench follows design change")

box.configurations = {}
HandToolHolder.onSpawnedHandToolLoaded(holder, wrench)
equal(applied[4], "impactWrench_graphite_diffuse.dds", "older save uses default color")

applied[4] = nil
VehicleConfigurationDataMaterial.onLoadFinished(box, {configName = "wheel"})
equal(applied[4], nil, "unrelated configuration leaves wrench alone")
HandToolHolder.onSpawnedHandToolLoaded({parent = {configFileName = "objects/oilDispenser/oilDispenser.xml"}}, wrench)
equal(applied[4], nil, "other holders leave materials alone")
HandToolHolder.onSpawnedHandToolLoaded(holder, nil)
equal(applied[4], nil, "failed tool load is safe")
equal(nativeCalls, 3, "native material loader preserved")
print("ADS_ToolBoxColorsTest: passed")
