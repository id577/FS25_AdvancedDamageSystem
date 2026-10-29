-- Modded types in truck/car store categories use the ordinary vehicle rules.
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local storeItem
g_storeManager = {getItemByXMLFilename = function() return storeItem end}
local function makeVehicle(vehicleType, item)
    storeItem = item
    local vehicle = {
        type = {name = vehicleType},
        configFileName = "testRoadVehicle.xml",
        isServer = true,
        spec_motorized = {},
        spec_cylindered = {movingTools = {{node = 1}}},
        spec_AdvancedDamageSystem = {},
        getTotalMass = function() return 10 end
    }
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    ADS_Components.initializeState(vehicle)
    return vehicle
end

for _, case in ipairs({
    {"truck", {categoryName = "trucks"}},
    {"tractor", {categoryName = "trucks"}},
    {"CustomMod.semiTruck", {categoryName = "trucks"}},
    {"CustomMod.semiTruck", {categoryName = "TRUCKS"}},
    {"CustomMod.semiTruck", {categoryName = "misc", categoryNames = {"trucks"}}},
    {"CustomMod.semiTruck", {categoryName = "misc", categoryNames = {trucks = true}}},
    {"truck", nil},
    {"car", {categoryName = "cars"}, "car"},
    {"carFillable", {categoryName = "cars"}, "car"},
    {"tractor", {categoryName = "cars"}, "car"},
    {"CustomMod.pickup", {categoryName = "cars"}, "car"},
    {"CustomMod.pickup", {categoryName = "CARS"}, "car"},
    {"CustomMod.pickup", {categoryName = "misc", categoryNames = {"cars"}}, "car"},
    {"CustomMod.pickup", {categoryName = "misc", categoryNames = {cars = true}}, "car"},
    {"car", nil, "car"},
    {"carFillable", nil, "carFillable"}
}) do
    local vehicle = makeVehicle(case[1], case[2])
    local spec = vehicle.spec_AdvancedDamageSystem
    local caps = spec.adsVehicleCapabilities
    local expectedType = case[3] or "truck"
    equal(caps.baseVehicleType, case[1], "original engine type retained")
    equal(caps.resolvedVehicleType, expectedType, "road vehicle classification")
    equal(caps.hydraulicsEnabled, false, "ordinary road vehicle hydraulics disabled")
    equal(caps.usesTruckMassModel, expectedType == "truck", "mass model matches the vehicle family")
    local hydraulicCount = 0
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        if definition.systemId == "hydraulics" then hydraulicCount = hydraulicCount + 1 end
    end
    equal(hydraulicCount, 0, "no applicable work-hydraulic components")
    -- Reconcile a save made while a custom road vehicle incorrectly had hydraulics.
    spec._hasLoadedComponentState = true
    spec.components = {
        mainHydraulicPump = {resource = 0.4, stress = 0.2, partType = "OEM"},
        hydraulicValveBlock = {resource = 0.6, stress = 0.1, partType = "OEM"}
    }
    ADS_Components.finalizeLoadedState(vehicle)
    equal(spec.components.mainHydraulicPump, nil, "old inapplicable pump removed")
    equal(spec.components.hydraulicValveBlock, nil, "old inapplicable valve block removed")
    equal(ADS_Components.getSystemComponentCount(vehicle, "hydraulics"), 0,
        "hydraulic tutorial remains disabled after loading an old save")
end

for _, case in ipairs({
    {"tractor", {categoryName = "tractorsM"}},
    {"CustomMod.tractor", {categoryName = "tractorsM"}},
    {"CustomMod.unknown", nil},
    {"woodTruck", {categoryName = "woodTransport"}}
}) do
    local vehicle = makeVehicle(case[1], case[2])
    local caps = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities
    equal(caps.resolvedVehicleType, case[1], "other categories retain their type")
    equal(caps.hydraulicsEnabled, true, "other categories retain their hydraulic rules")
    equal(caps.usesTruckMassModel, false, "other categories retain their mass model")
end
print("ADS_TruckCapabilitiesTest: " .. checks .. " checks passed")
