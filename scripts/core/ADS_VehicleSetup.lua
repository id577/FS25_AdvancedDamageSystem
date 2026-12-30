-- ==========================================================
--                      VEHICLE SETUP
-- ==========================================================

-- The dashboard tab overrides the dashboard, dial and light strip independently
-- for the model. Unspecified styles follow each player's local HUD.
-- The engine tab can correct the diesel particulate filter fitted to a model.
-- The electrical tab sets the nominal bus voltage independently of battery
-- size and can override the cab terminal detected from dashboard XML.
-- Seeders expose continuous hydraulic demand separately from cylinder motion.
-- Fluid drain methods override each model's service point defaults per fluid.
-- Implements with wheels and a three-point coupling expose the share of their
-- mass on the hitch, folding ones separately for both positions. Its default
-- follows the live geometry and is "auto" until a position has been seen.
-- Purchased options determine hopper packers and seed kits. Combined tools keep
-- their soil settings and expose only drives installed on the implement itself.
-- Per-model construction values an admin enters in game ("vehicle setup"): a
-- one-time correction of catalog/heuristic data that is not realistic, not a
-- gameplay mechanic. The values are a layer on top of the catalog in
-- ADS_VehicleProfile (source PLAYER_SOURCE) and use its validation rules, so
-- every consumer of the profile (hydraulics, fluids, components, estimates)
-- follows them without changes of its own.
--
-- Key: the catalog key of the vehicle XML (ADS_VehicleProfile.getCatalogKey),
-- so one entry covers every machine of the model in every configuration.
-- Values: {path = value}, only paths of FIELDS or "components.<id>". An empty
-- table is "restore defaults". Values of models not in the mission are kept.
--
-- Server: owns the profile-wide store, imports old savegame records for
-- models it has not seen and writes confirmed changes before broadcasting.
-- Host and client edits replace or clear individual overrides on the current
-- model. The last accepted edit wins for each path. Broadcasts stay complete.
-- Single-player and multiplayer use separate files. Empty model entries
-- remember explicit resets so old saves cannot restore retired overrides.
-- Clients: receive the whole store on join and each change afterwards
-- (ADS_VehicleSetupEvent). Every peer re-resolves the profiles of the loaded
-- machines of a changed model; component state follows from the server.
--
-- Changing a model must not be felt in its machines' state: the server keeps
-- installed parts and gives new ones the machine's condition (ADS_Components
-- .reconcileInstalledComponents), hands the UTTO's oil and filter to newly
-- separate hydraulics, keeps the battery's state of charge on a new capacity.
-- Harvest grease follows the installed mechanisms, preserving unchanged points.
-- Fluid levels are shares of the capacity and the separate hydraulic oil
-- temperature node follows the circuit by itself (ADS_Thermal), so neither
-- needs a step here. Machines under service block a change of their model.
--
-- getFieldStates resolves each field twice, without and with the player
-- layer, to show the default and the effective value with their sources. It
-- re-runs the construction resolution and is meant for the setup window and
-- the console, not for per-frame use. readValue only reads the current profile.

ADS_VehicleSetup = ADS_VehicleSetup or {}

local M = ADS_VehicleSetup

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.FILE_NAME = "ads_vehicleSetup.xml"
M.FILE_ROOT = "adsVehicleSetup"
M.FILE_VERSION = 1
local SERVER_FILE_NAME = "ads_vehicleSetupServer.xml"

-- A missing key in an edit means unchanged. This marker removes an override,
-- including an explicit false, and never enters a profile or the XML.
M.RESET_VALUE = {}

M.RESULTS = {
    OK = "ok",
    NO_ACCESS = "noAccess",
    NO_VEHICLE = "noVehicle",
    ENGINE_RUNNING = "engineRunning",
    MOVING = "moving",
    UNKNOWN_MODEL = "unknownModel",
    INVALID_VALUE = "invalidValue",
    MODEL_IN_SERVICE = "modelInService",
    DRAIN_IN_USE = "drainInUse",
    SAVE_FAILED = "saveFailed"
}

M.IMPLEMENT_MAX_SPEED_KMH = 1.0

M.TABS = {"general", "dashboard", "seeding", "tillage", "engine", "transmission", "hydraulics", "electrical", "pneumatics", "fluids", "harvest"}

-- Components are listed on the tab of their system.
M.SYSTEM_TABS = {
    engine = "engine", cooling = "engine", transmission = "transmission", chassis = "transmission",
    hydraulics = "hydraulics", electrical = "electrical", harvest = "harvest", mowing = "harvest"
}

local function getProfileTable(vehicle)
    local spec = vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement) or nil
    return spec ~= nil and spec.vehicleProfile or nil
end

local function isImplementVehicle(vehicle)
    return type(vehicle) == "table" and vehicle.spec_AdvancedDamageSystem == nil
        and vehicle.spec_AdvancedDamageSystemImplement ~= nil
end

local function isImplementMoving(vehicle)
    if vehicle == nil or vehicle.getLastSpeed == nil then return false end
    local speed = tonumber(vehicle:getLastSpeed()) or 0
    return math.abs(speed) >= M.IMPLEMENT_MAX_SPEED_KMH
end

local function getCapabilities(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.adsVehicleCapabilities or nil
end

-- Reads the value the profile resolved for a path; trigger runs the lazy
-- resolver of fields that are not resolved at load.
local function featureReader(trigger)
    return function(vehicle, field)
        if trigger ~= nil then trigger(vehicle) end
        local profile = getProfileTable(vehicle)
        if profile == nil or profile.featureValues == nil then return nil, nil end
        return profile.featureValues[field.path], profile.featureSources[field.path]
    end
end

local readFeature = featureReader(nil)

local function readCapabilityFeature(capability)
    return function(vehicle, field)
        local value, source = readFeature(vehicle, field)
        if value ~= nil then return value, source end
        local capabilities = getCapabilities(vehicle)
        return capabilities ~= nil and capabilities[capability] == true, "construction"
    end
end

-- Hydraulic fields come from ADS_Hydraulic.resolvePump (data, then estimate).
local PUMP_FIELDS = {
    pumpType = "type", autoThrottle = "autoThrottle", pumpFlowLpm = "maxFlow", reliefPressureBar = "relief", ratedRpm = "ratedRpm",
    separateSteeringPump = "separateSteeringPump", powerSteering = "powerSteering",
    sharedTransmissionCircuit = "sharedTransmissionCircuit", steeringFlowLpm = "steeringFlow",
    rearLiftCapacityKg = "rearLift", frontLiftCapacityKg = "frontLift", boomLiftCapacityKg = "boomLift",
    strokeFlowLpm = "boomFlow"
}

local function readPump(vehicle, field, context)
    if ADS_Hydraulic == nil or vehicle.getMotor == nil then return nil, nil end
    context.pump = context.pump or ADS_Hydraulic.resolvePump(vehicle)
    local key = PUMP_FIELDS[field.path:match("^hydraulics%.(.+)$")]
    return context.pump[key], context.pump.sources[key]
end

local function readImplementStrokeFlow(vehicle)
    if ADS_Hydraulic ~= nil and ADS_Hydraulic.getDataValue ~= nil then
        local value, source = ADS_Hydraulic.getDataValue(vehicle, "strokeFlowLpm")
        if value ~= nil then return value, source end
    end
    local C = ADS_Config ~= nil and ADS_Config.HYDRAULIC or nil
    local massTonnes = vehicle ~= nil and vehicle.getTotalMass ~= nil and (tonumber(vehicle:getTotalMass(true)) or 0) or 0
    if massTonnes <= 0 then massTonnes = 2.0 end
    local litersPerTonne = tonumber(C ~= nil and C.IMPLEMENT_CYLINDER_LITERS_PER_TONNE or nil) or 2.5
    local defaultSeconds = tonumber(C ~= nil and C.DEFAULT_STROKE_SECONDS or nil) or 5.0
    local minFlow = tonumber(C ~= nil and C.STROKE_FLOW_MIN_LPM or nil) or 5
    local maxFlow = tonumber(C ~= nil and C.STROKE_FLOW_MAX_LPM or nil) or 200
    local raw = massTonnes * litersPerTonne / math.max(defaultSeconds, 0.5) * 60
    local estimate = math.floor(math.min(math.max(raw, minFlow), maxFlow) + 0.5)
    return estimate, "estimate"
end

local function readImplementLiftCapacity(vehicle)
    local value, source = ADS_Hydraulic.getImplementLiftCapacityKg(vehicle)
    return math.max(value, 100), source
end

-- Rounded to the window's step, so the calculated default is one of its choices.
local function readHitchLoadShare(vehicle, field)
    local share, source = ADS_VehicleState.getSupportedHitchLoadShare(vehicle, field.isFolded == true)
    if share == nil then return source ~= nil and "auto" or nil, source end
    return math.floor(share * 100 + 0.5) / 100, source
end

local function trigger(name)
    return function(vehicle)
        local resolver = ADS_VehicleProfile[name]
        if resolver ~= nil then resolver(vehicle) end
    end
end

-- kind: "boolean", "number" or "enum" (values). Numbers carry the window's
-- range and step; the server also enforces the range.
local function numberField(path, tab, minimum, maximum, step, unit, read)
    return {path = path, tab = tab, kind = "number", minimum = minimum, maximum = maximum, step = step,
        unit = unit, read = read or readFeature}
end

local function booleanField(path, tab, read)
    return {path = path, tab = tab, kind = "boolean", read = read or readFeature}
end

local function enumField(path, tab, values, read)
    return {path = path, tab = tab, kind = "enum", values = values, read = read or readFeature}
end

M.FIELDS = {
    numberField("year", "general", 1900, 2060, 1, nil),
    enumField("dashboard", "dashboard", ADS_Config.MODEL_DASHBOARDS),
    enumField("speedMeter", "dashboard", ADS_Config.MODEL_SPEED_METERS),
    enumField("lightSymbols", "dashboard", ADS_Config.MODEL_LIGHT_SYMBOLS),
    numberField("reliability", "general", 0.1, 3.0, 0.05, nil),
    numberField("maintainability", "general", 0.1, 3.0, 0.05, nil),

    booleanField("engine.turbocharger", "engine"),
    booleanField("engine.electronicControl", "engine", featureReader(trigger("getHasElectronicEngineControl"))),
    booleanField("engine.dieselParticulateFilter", "engine", featureReader(trigger("getHasDieselParticulateFilter"))),
    enumField("engine.fuelType", "engine", {"diesel", "petrol", "methane", "electric", "unknown"},
        featureReader(trigger("getEngineFuelType"))),
    enumField("cooling.thermostatType", "engine", {"mechanical", "electronic"},
        featureReader(trigger("getThermostatType"))),
    enumField("cooling.fanDrive", "engine", {"direct", "thermostatic", "electronic"},
        featureReader(trigger("getCoolingFanDrive"))),

    enumField("transmission.type", "transmission",
        {"manual", "manual_powershift", "powershift", "automatic", "variable", "unknown"},
        featureReader(trigger("getTransmissionType"))),
    booleanField("equipment.hasFrontDrivenAxle", "transmission", readCapabilityFeature("hasFrontDrivenAxle")),

    -- Master switch of the hydraulics tab: off by default on machines without hydraulics.
    booleanField("capabilities.hydraulicsEnabled", "hydraulics", readCapabilityFeature("hydraulicsEnabled")),
    enumField("hydraulics.pumpType", "hydraulics", {"gear", "loadSensing"}, readPump),
    enumField("hydraulics.autoThrottle", "hydraulics", {"none", "proportional", "stepped"}, readPump),
    numberField("hydraulics.pumpFlowLpm", "hydraulics", 5, 1000, 1, "l/min", readPump),
    numberField("hydraulics.reliefPressureBar", "hydraulics", 50, 450, 5, "bar", readPump),
    numberField("hydraulics.ratedRpm", "hydraulics", 800, 4000, 50, "rpm", readPump),
    booleanField("hydraulics.sharedTransmissionCircuit", "hydraulics", readPump),
    booleanField("hydraulics.powerSteering", "hydraulics", readPump),
    booleanField("hydraulics.separateSteeringPump", "hydraulics", readPump),
    numberField("hydraulics.steeringFlowLpm", "hydraulics", 5, 300, 1, "l/min", readPump),
    numberField("hydraulics.rearLiftCapacityKg", "hydraulics", 100, 100000, 100, "kg", readPump),
    numberField("hydraulics.frontLiftCapacityKg", "hydraulics", 100, 100000, 100, "kg", readPump),
    numberField("hydraulics.boomLiftCapacityKg", "hydraulics", 100, 100000, 100, "kg", readPump),
    numberField("hydraulics.strokeFlowLpm", "hydraulics", 5, 1000, 1, "l/min", readPump),
    booleanField("equipment.hasThreePointHitch", "hydraulics"),
    booleanField("equipment.hasWorkEquipment", "hydraulics"),

    booleanField("equipment.hasCabTerminal", "electrical", featureReader(trigger("getHasCabTerminal"))),
    enumField("consumableGrades.battery", "electrical", {"S", "M", "L"}),
    enumField("electrical.nominalVoltage", "electrical", {12, 24}, ADS_Electrical.getNominalVoltage),

    booleanField("equipment.hasAirCompressor", "pneumatics", featureReader(trigger("getHasAirCompressor"))),

    numberField("fluidCapacities.motorOilLiters", "fluids", 0.5, 2000, 0.5, "l"),
    numberField("fluidCapacities.transmissionHydraulicOilLiters", "fluids", 0.5, 2000, 0.5, "l"),
    numberField("fluidCapacities.hydraulicOilLiters", "fluids", 0.5, 2000, 0.5, "l"),
    numberField("fluidCapacities.coolantLiters", "fluids", 0.5, 2000, 0.5, "l"),
    enumField("consumableGrades.airFilter", "fluids", {"S", "M", "L"}),
    booleanField("capabilities.requiresBlowOut", "fluids")
}

M.IMPLEMENT_FIELDS = {
    numberField("year", "general", 1900, 2060, 1, nil),
    numberField("reliability", "general", 0.1, 3.0, 0.05, nil),
    numberField("maintainability", "general", 0.1, 3.0, 0.05, nil),

    enumField("seeding.method", "seeding", {"row", "precision"}),
    enumField("seeding.delivery", "seeding", {"gravity", "pneumatic"}),
    enumField("seeding.meterDrive", "seeding", {"none", "mechanical", "electric", "hydraulic"}),
    enumField("seeding.fanDrive", "seeding", {"none", "mechanical", "hydraulic"}),
    enumField("seeding.opener", "seeding", {"disc", "tine"}),
    enumField("seeding.preparation", "seeding", {"none", "discHarrow", "cultivator", "powerHarrow", "roller"}),
    enumField("tillage.profile", "tillage", {"plow", "subsoiler", "cultivator", "discHarrow", "roller"}),
    booleanField("tillage.hasRotatingSoilBearings", "tillage"),
    booleanField("tillage.hasJointLubrication", "tillage"),
    booleanField("tillage.hasTransportChassis", "tillage"),

    booleanField("hydraulics.hasHydraulicLines", "hydraulics"),
    booleanField("hydraulics.hasHydraulicCylinders", "hydraulics"),
    {
        path = "hydraulics.strokeFlowLpm",
        tab = "hydraulics",
        kind = "number",
        minimum = 5,
        maximum = 1000,
        step = 1,
        unit = "l/min",
        read = readImplementStrokeFlow,
        labelKey = "ads_vs_field_hydraulics_implementStrokeFlowLpm"
    }
}

local mowerFields = {
    enumField("mower.kind", "harvest", {"disc", "sickle"}),
    booleanField("mower.hasConditioner", "harvest"),
    booleanField("mower.hasMerger", "harvest"),
    booleanField("mower.hasJoints", "harvest"),
    booleanField("mower.hasChains", "harvest"),
    numberField("mower.hydraulicOilLiters", "fluids", 0, 500, 1, "l"),
    booleanField("mower.hasHydraulicFilter", "fluids"),
    numberField("mower.gearOilLiters", "fluids", 0, 300, 0.5, "l")
}

local headerFields = {
    enumField("header.kind", "harvest", {"auger", "draper", "corn", "sunflower", "sorghum", "rotary", "pickup", "disc", "poplar"}),
    numberField("header.rows", "harvest", 0, 64, 1, nil),
    booleanField("header.flex", "harvest"),
    booleanField("header.hasJoints", "harvest"),
    booleanField("header.hasChains", "harvest"),
    booleanField("header.chainDrive", "harvest"),
    booleanField("header.highCut", "harvest"),
    booleanField("header.beltMonitor", "harvest"),
    booleanField("header.hasHydraulicDrive", "hydraulics"),
    booleanField("header.hasOwnHydraulicDrive", "hydraulics"),
    booleanField("header.hydraulicCylindersUseOwnCircuit", "hydraulics"),
    booleanField("header.hydraulicLinesUseOwnCircuit", "hydraulics"),
    numberField("header.gearOilLiters", "fluids", 0, 300, 0.5, "l"),
    numberField("header.hydraulicOilLiters", "fluids", 0, 500, 0.5, "l"),
    enumField("header.hydraulicOilType", "fluids", {"utto", "hvlp"}),
    booleanField("header.hasHydraulicFilter", "fluids")
}

-- Inactive drive types show zero. Hydraulic types use the simulation's
-- combined rating or its estimate when the model has no declared flow.
local implementMotorFlow = numberField("hydraulics.motorFlowLpm", "hydraulics", 1, 1000, 1, "l/min",
    function(vehicle)
        local flow, source = ADS_Hydraulic.getDataValue(vehicle, "motorFlowLpm", true)
        return flow or 0, source or "default"
    end)

M.FIELDS_BY_PATH = {[implementMotorFlow.path] = implementMotorFlow}
local drainFields = {}
for _, key in ipairs({"motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil", "gearOil"}) do
    local field = booleanField("servicePoints." .. key .. "Hose", "fluids",
        function(vehicle) return ADS_VehicleProfile.getHasDrainHose(vehicle, key) end)
    field.drainKey = key
    drainFields[#drainFields + 1] = field
    M.FIELDS_BY_PATH[field.path] = field
end

-- Stored as a share; the window shows percent and the matching current mass.
local function hitchShareField(path, isFolded, labelKey)
    local field = numberField(path, "hydraulics", 0.05, 1, 0.01, "%", readHitchLoadShare)
    field.isMassShare, field.isFolded, field.labelKey = true, isFolded, labelKey
    M.FIELDS_BY_PATH[path] = field
    return field
end
local hitchLoadShareUnfolded = hitchShareField("hydraulics.hitchLoadShare", false,
    "ads_vs_field_hydraulics_hitchLoadShareUnfolded")
local hitchLoadShareFolded = hitchShareField("hydraulics.hitchLoadShareFolded", true)
-- Implements that do not fold use the same value without naming a position.
local hitchLoadShare = hitchShareField("hydraulics.hitchLoadShare", false)

local frontLoaderLiftCapacity = numberField("hydraulics.liftCapacityKg", "hydraulics", 100, 100000, 100, "kg",
    readImplementLiftCapacity)
frontLoaderLiftCapacity.labelKey = "ads_vs_field_hydraulics_boomLiftCapacityKg"
M.FIELDS_BY_PATH[frontLoaderLiftCapacity.path] = frontLoaderLiftCapacity
local frontLoaderStrokeFlow = numberField("hydraulics.strokeFlowLpm", "hydraulics", 5, 1000, 1, "l/min",
    function(vehicle) return ADS_Hydraulic.getImplementCylinderFlowLpm(vehicle) end)
frontLoaderStrokeFlow.labelKey = "ads_vs_field_hydraulics_implementStrokeFlowLpm"
for _, field in ipairs(M.FIELDS) do
    M.FIELDS_BY_PATH[field.path] = field
end
for _, field in ipairs(mowerFields) do
    M.FIELDS_BY_PATH[field.path] = field
end
for _, field in ipairs(headerFields) do
    M.FIELDS_BY_PATH[field.path] = field
end
for _, field in ipairs(M.IMPLEMENT_FIELDS) do
    if M.FIELDS_BY_PATH[field.path] == nil then
        M.FIELDS_BY_PATH[field.path] = field
    end
end

-- ==========================================================
--                           STORE
-- ==========================================================

local store = {}
local storeMission, storagePath, storageBaseline, storageError, migrationChecked, dirty

local function isServer()
    return g_currentMission ~= nil and g_currentMission.getIsServer ~= nil and g_currentMission:getIsServer() == true
end

function M.isLocalAdmin()
    return isServer() or (g_currentMission ~= nil and g_currentMission.isMasterUser == true)
end

local function getSharedDirectory()
    if getUserProfileAppPath ~= nil then return getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory end
end

local function getSharedFilePath()
    local directory = getSharedDirectory()
    if directory == nil then return nil end
    local dynamic = g_currentMission ~= nil and g_currentMission.missionDynamicInfo or nil
    if g_dedicatedServer ~= nil or (dynamic ~= nil and dynamic.isMultiplayer == true) then
        return directory .. SERVER_FILE_NAME
    end
    if dynamic ~= nil and dynamic.isMultiplayer == false then return directory .. M.FILE_NAME end
end

local function getLegacyFilePath()
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    if missionInfo == nil then return nil end
    local directory = missionInfo.savegameDirectory
    if directory == nil and missionInfo.savegameIndex ~= nil and getUserProfileAppPath ~= nil then
        directory = string.format("%ssavegame%d", getUserProfileAppPath(), missionInfo.savegameIndex)
    end
    return directory ~= nil and directory .. "/" .. M.FILE_NAME or nil
end

local function getComponentId(path)
    local componentId = type(path) == "string" and path:match("^components%.([^%.]+)$") or nil
    if componentId ~= nil and ADS_Components ~= nil and ADS_Components.COMPONENTS_BY_ID ~= nil
        and ADS_Components.COMPONENTS_BY_ID[componentId] ~= nil then
        return componentId
    end
    return nil
end

function M.isEditablePath(path)
    return M.FIELDS_BY_PATH[path] ~= nil or getComponentId(path) ~= nil
end

--- Whether a value may be stored for a path: an editable path, the profile's
--- declaration rules and, for numbers, the window's range.
function M.isValidValue(path, value)
    if not M.isEditablePath(path) or not ADS_VehicleProfile.validateFeature(path, value) then
        return false
    end
    local field = M.FIELDS_BY_PATH[path]
    if field ~= nil and field.kind == "number" then
        return value >= field.minimum and value <= field.maximum
    end
    return true
end

local function copyValues(values)
    local result = {}
    for path, value in pairs(values or {}) do result[path] = value end
    return result
end

-- Only edits have a base. Copy it so a failed validation or write cannot
-- mutate either the live profile or the last confirmed file contents.
local function sanitizeValues(values, base)
    local result, dropped = copyValues(base), false
    for path, value in pairs(type(values) == "table" and values or {}) do
        if base ~= nil and value == M.RESET_VALUE and M.isEditablePath(path) then
            result[path] = nil
        elseif M.isValidValue(path, value) then
            result[path] = value
        else
            dropped = true
        end
    end
    return next(result) ~= nil and result or nil, dropped
end

local function sortedKeys(values)
    local keys = {}
    for key in pairs(values) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

local function readDocument(path, keepEmptyModels)
    if not fileExists(path) then return {} end
    local xmlFile = XMLFile.loadIfExists("adsVehicleSetup", path)
    if xmlFile == nil then return nil, "invalid" end
    local version = xmlFile:getInt(M.FILE_ROOT .. "#version")
    if version ~= M.FILE_VERSION then
        xmlFile:delete()
        return nil, version == nil and "invalid" or "version"
    end
    local result = {}
    local modelIndex = 0
    while true do
        local modelKey = string.format("%s.model(%d)", M.FILE_ROOT, modelIndex)
        if not xmlFile:hasProperty(modelKey) then break end
        local key = xmlFile:getString(modelKey .. "#key")
        local values = {}
        local valueIndex = 0
        while true do
            local valueKey = string.format("%s.value(%d)", modelKey, valueIndex)
            if not xmlFile:hasProperty(valueKey) then break end
            local path, kind = xmlFile:getString(valueKey .. "#path"), xmlFile:getString(valueKey .. "#type")
            local value
            if kind == "boolean" then
                value = xmlFile:getBool(valueKey .. "#value")
            elseif kind == "number" then
                local encoded = xmlFile:getString(valueKey .. "#value")
                value = tonumber(encoded)
            elseif kind == "string" then
                value = xmlFile:getString(valueKey .. "#value")
            end
            if path ~= nil then values[path] = value end
            valueIndex = valueIndex + 1
        end
        local clean, dropped = sanitizeValues(values)
        if dropped and Logging ~= nil then
            Logging.warning("[ADS VehicleSetup] %s: invalid saved values ignored", tostring(key))
        end
        if type(key) == "string" and key ~= "" then
            result[key] = clean or (keepEmptyModels and valueIndex == 0 and {} or nil)
        end
        modelIndex = modelIndex + 1
    end
    xmlFile:delete()
    return result
end

local function writeDocument(path, values)
    local xmlFile = XMLFile.create("adsVehicleSetup", path, M.FILE_ROOT)
    if xmlFile == nil then return false end
    local ok, saved = pcall(function()
        xmlFile:setInt(M.FILE_ROOT .. "#version", M.FILE_VERSION)
        for modelIndex, key in ipairs(sortedKeys(values)) do
            local modelKey = string.format("%s.model(%d)", M.FILE_ROOT, modelIndex - 1)
            xmlFile:setString(modelKey .. "#key", key)
            for valueIndex, fieldPath in ipairs(sortedKeys(values[key])) do
                local value = values[key][fieldPath]
                local valueKey = string.format("%s.value(%d)", modelKey, valueIndex - 1)
                xmlFile:setString(valueKey .. "#path", fieldPath)
                xmlFile:setString(valueKey .. "#type", type(value))
                if type(value) == "boolean" then
                    xmlFile:setBool(valueKey .. "#value", value)
                elseif type(value) == "number" then
                    xmlFile:setString(valueKey .. "#value", string.format("%.17g", value))
                else
                    xmlFile:setString(valueKey .. "#value", value)
                end
            end
        end
        return xmlFile:save()
    end)
    xmlFile:delete()
    return ok and saved ~= false and fileExists(path)
end

local function sameDocument(actual, expected)
    if actual == nil then return false end
    for key, fields in pairs(actual) do
        local other = expected[key]
        if other == nil then return false end
        for field, value in pairs(fields) do
            if other[field] ~= value then return false end
        end
    end
    for key, fields in pairs(expected) do
        local other = actual[key]
        if other == nil then return false end
        for field, value in pairs(fields) do
            if other[field] ~= value then return false end
        end
    end
    return true
end

local function matchesDocument(path, expected)
    return sameDocument(readDocument(path, true), expected)
end

local function persist(values)
    if storagePath == nil or storageError ~= nil then return false end
    createFolder(getSharedDirectory())
    local path, backup = storagePath, storagePath .. ".bak"
    local previous, err = readDocument(path, true)
    if err == "invalid" and fileExists(backup) then
        previous, err = readDocument(backup, true)
    end
    if not sameDocument(previous, storageBaseline) then
        if Logging ~= nil then Logging.warning("[ADS VehicleSetup] %s changed on disk; reload the mission", path) end
        return false
    end
    if previous ~= nil and fileExists(path)
        and not matchesDocument(backup, previous)
        and not (writeDocument(backup, previous) and matchesDocument(backup, previous)) then
        return false
    end
    if err ~= nil or not writeDocument(path, values) or not matchesDocument(path, values) then
        if previous ~= nil and fileExists(path) then writeDocument(path, previous) end
        return false
    end
    storageBaseline = copyValues(values)
    dirty = false
    return true
end

local function ensureStore()
    if storeMission ~= g_currentMission then
        store, storeMission = {}, g_currentMission
        storagePath, storageBaseline, storageError, migrationChecked, dirty = nil, nil, nil, nil, nil
    end
    if not isServer() or XMLFile == nil or fileExists == nil then return store end
    if storagePath == nil then
        storagePath = getSharedFilePath()
        if storagePath == nil then return store end
        local values
        values, storageError = readDocument(storagePath, true)
        if storageError == "invalid" and fileExists(storagePath .. ".bak") then
            values, storageError = readDocument(storagePath .. ".bak", true)
        end
        store = values or {}
        storageBaseline = copyValues(store)
        if storageError ~= nil and Logging ~= nil then
            Logging.warning("[ADS VehicleSetup] Cannot read %s (%s)", storagePath, storageError)
        end
    end
    local legacyPath = not migrationChecked and getLegacyFilePath() or nil
    if legacyPath ~= nil then
        migrationChecked = true
        local legacy = readDocument(legacyPath, false)
        for key, fields in pairs(legacy or {}) do
            if store[key] == nil then
                store[key], dirty = fields, true
            end
        end
        if dirty and not persist(store) and Logging ~= nil then
            Logging.warning("[ADS VehicleSetup] Could not migrate %s to %s", legacyPath, storagePath)
        end
    end
    return store
end

--- Player values of a model ({path = value}) or nil. Do not modify the result.
function M.getOverrides(key)
    if key == nil then return nil end
    local fields = ensureStore()[key]
    return fields ~= nil and next(fields) ~= nil and fields or nil
end

function M.getModelKeys()
    local models = {}
    for key, fields in pairs(ensureStore()) do
        if next(fields) ~= nil then models[#models + 1] = key end
    end
    table.sort(models)
    return models
end

function M.saveToXMLFile()
    if not isServer() then return false end
    local values = ensureStore()
    if storagePath == nil or storageError ~= nil then return false end
    return not dirty or persist(values)
end

function M.canExport(key)
    return M.isLocalAdmin() and M.getOverrides(key) ~= nil
end

--- Export the applied values for one model.
function M.export(key)
    if not M.canExport(key) then return nil end
    local profileDirectory = getSharedDirectory()
    if profileDirectory == nil then return nil end
    local directory = profileDirectory .. "exports/"
    createFolder(profileDirectory)
    createFolder(directory)
    local values = {[key] = M.getOverrides(key)}
    local path, index = directory .. "vehicleSetupExport.xml", 1
    while fileExists(path) do
        index = index + 1
        path = string.format("%svehicleSetupExport-%d.xml", directory, index)
    end
    if writeDocument(path, values) and matchesDocument(path, values) then return path end
    if Logging ~= nil then Logging.warning("[ADS VehicleSetup] Could not write export %s", path) end
end

-- ==========================================================
--                     PROFILE RESOLUTION
-- ==========================================================

-- Same order as AdvancedDamageSystem:onPostLoad. Capabilities and the profile
-- are derived on every peer; caches built from them are dropped.
local function resolveProfile(vehicle, suppressed)
    local suppressedLayer = (suppressed == true or type(suppressed) == "string") and suppressed or nil
    if isImplementVehicle(vehicle) then
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        spec.vehicleProfile = spec.vehicleProfile or {}
        spec.vehicleProfile.playerLayerSuppressed = suppressedLayer
        if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.resolveImplementProfile ~= nil then
            ADS_VehicleProfile.resolveImplementProfile(vehicle)
        end
        if ADS_ImplementState ~= nil and ADS_ImplementState.detectCapabilities ~= nil then
            ADS_ImplementState.detectCapabilities(vehicle)
        end
        vehicle.adsCatalogProfile = nil
        if ADS_ServicePoints ~= nil and ADS_ServicePoints.resetGeometryCache ~= nil then
            ADS_ServicePoints.resetGeometryCache(vehicle)
        end
        return
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.vehicleProfile = spec.vehicleProfile or {}
    spec.vehicleProfile.playerLayerSuppressed = suppressedLayer
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    ADS_VehicleProfile.finalizeLoadedState(vehicle)
    if ADS_Electrical ~= nil and ADS_Electrical.refreshTerminalGroup ~= nil then
        ADS_Electrical.refreshTerminalGroup(vehicle)
    end
    vehicle.adsSeparateHydraulicCircuit = nil
    if ADS_ServicePoints ~= nil and ADS_ServicePoints.resetGeometryCache ~= nil then
        ADS_ServicePoints.resetGeometryCache(vehicle)
    end
end

local function isResolvedVehicle(vehicle)
    if type(vehicle) ~= "table" or vehicle.isDeleted then return false end
    if vehicle.spec_AdvancedDamageSystem ~= nil and vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities ~= nil then
        return true
    end
    return ADS_ImplementState ~= nil
        and ((ADS_ImplementState.isSupportedImplement ~= nil and ADS_ImplementState.isSupportedImplement(vehicle))
            or (ADS_ImplementState.isSupportedFrontLoader ~= nil and ADS_ImplementState.isSupportedFrontLoader(vehicle)))
        or false
end

-- Server: carries the state of one simulated machine over to its new construction.
local function carryOverState(vehicle, wasSeparate, previousBatteryAh)
    local spec = vehicle.spec_AdvancedDamageSystem
    if ADS_Components.reconcileInstalledComponents(vehicle) then
        ADS_Components.raiseDirty(vehicle)
    end
    local consumablesChanged = ADS_Consumables.reconcileHarvestLubrication(vehicle)
    if ADS_Consumables.reconcileMowerService ~= nil and ADS_Consumables.reconcileMowerService(vehicle) then
        consumablesChanged = true
    end
    if not wasSeparate and ADS_Hydraulic.hasSeparateCircuit(vehicle)
        and ADS_Consumables.adoptHydraulicOilFromTransmission(vehicle) then
        consumablesChanged = true
    end
    if consumablesChanged then ADS_Consumables.raiseDirty(vehicle) end
    if spec.batteryCapacityAh ~= previousBatteryAh and spec.consumables ~= nil then
        ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
        ADS_Electrical.raiseDirty(vehicle)
    end
end

--- Re-resolves the construction of one machine after its model's values changed.
--- The server also carries its state over and syncs it.
function M.refreshVehicle(vehicle)
    if not isResolvedVehicle(vehicle) then return false end
    if isImplementVehicle(vehicle) then
        resolveProfile(vehicle, false)
        local isSimulated = ADS_Main ~= nil and ADS_Main.vehicles ~= nil
            and vehicle.uniqueId ~= nil and ADS_Main.vehicles[vehicle.uniqueId] == vehicle
        if vehicle.isServer and isSimulated then
            if ADS_Components ~= nil and ADS_Components.reconcileInstalledComponents ~= nil
                and ADS_Components.reconcileInstalledComponents(vehicle) and ADS_Components.raiseDirty ~= nil then
                ADS_Components.raiseDirty(vehicle)
            end
            if ADS_Consumables ~= nil and ADS_Consumables.normalizeImplementState ~= nil then
                ADS_Consumables.normalizeImplementState(vehicle)
                if ADS_Consumables.raiseDirty ~= nil then ADS_Consumables.raiseDirty(vehicle) end
            end
            local spec = vehicle.spec_AdvancedDamageSystemImplement
            if spec ~= nil and spec.dirtyFlag ~= nil and vehicle.raiseDirtyFlags ~= nil then
                vehicle:raiseDirtyFlags(spec.dirtyFlag)
            end
        end
        if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
            ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
        end
        if vehicle.isServer and isSimulated and vehicle.reconcileEffectLifecycle ~= nil then
            vehicle:reconcileEffectLifecycle()
        end
        return true
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local wasSeparate = ADS_Hydraulic.hasSeparateCircuit(vehicle)
    local previousBatteryAh = spec.batteryCapacityAh
    resolveProfile(vehicle, false)
    spec.hydraulicSoundPump = nil
    if ADS_Audio and ADS_Audio.refreshStarterProfile then ADS_Audio.refreshStarterProfile(vehicle) end
    local isSimulated = ADS_Main ~= nil and ADS_Main.vehicles ~= nil
        and vehicle.uniqueId ~= nil and ADS_Main.vehicles[vehicle.uniqueId] == vehicle
    if vehicle.isServer and isSimulated then
        carryOverState(vehicle, wasSeparate, previousBatteryAh)
    end
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    end
    if vehicle.isServer and isSimulated and vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    return true
end

local function forEachMissionVehicle(callback)
    local seen = {}
    local function visit(vehicle)
        if type(vehicle) == "table" and not seen[vehicle] then
            seen[vehicle] = true
            callback(vehicle)
        end
    end
    local vehicleSystem = g_currentMission ~= nil and g_currentMission.vehicleSystem or nil
    if vehicleSystem ~= nil and vehicleSystem.getVehicles ~= nil then
        for _, vehicle in pairs(vehicleSystem:getVehicles() or {}) do visit(vehicle) end
    elseif vehicleSystem ~= nil and vehicleSystem.vehicles ~= nil then
        for _, vehicle in pairs(vehicleSystem.vehicles) do visit(vehicle) end
    end
    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do visit(vehicle) end
end

local function isModelInService(key)
    local inService = false
    forEachMissionVehicle(function(vehicle)
        if inService or not isResolvedVehicle(vehicle) or ADS_VehicleProfile.getCatalogKey(vehicle) ~= key then return end
        -- A pending field action still references the current conveyor filter.
        if (vehicle.isUnderService ~= nil and vehicle:isUnderService() == true)
            or (vehicle.spec_mower and ADS_FieldFilters and ADS_FieldFilters.isActive(vehicle)) then
            inService = true
        end
    end)
    return inService
end

local function isModelDrainInUse(key, previous, values)
    local affected = {}
    local circuitChanged = previous["hydraulics.sharedTransmissionCircuit"] ~= values["hydraulics.sharedTransmissionCircuit"]
    for _, field in ipairs(drainFields) do
        local fluid = field.drainKey
        if previous[field.path] ~= values[field.path]
            or (circuitChanged and (fluid == "hydraulicOil" or fluid == "transmissionHydraulicOil")) then
            affected[#affected + 1] = fluid
        end
    end
    if previous["mower.gearOilLiters"] ~= values["mower.gearOilLiters"] then
        affected[#affected + 1] = "gearOil"
    end
    if previous["mower.hydraulicOilLiters"] ~= values["mower.hydraulicOilLiters"]
        or previous["mower.hasMerger"] ~= values["mower.hasMerger"]
        or previous["mower.hasHydraulicFilter"] ~= values["mower.hasHydraulicFilter"] then
        affected[#affected + 1] = "hydraulicOil"
    end
    if #affected == 0 then return false end

    local inUse = false
    forEachMissionVehicle(function(vehicle)
        if inUse or not isResolvedVehicle(vehicle) or ADS_VehicleProfile.getCatalogKey(vehicle) ~= key then return end
        for _, fluid in ipairs(affected) do
            if (ADS_FieldDrain ~= nil and ADS_FieldDrain.isActive(vehicle, fluid, true))
                or (ADS_DrainHose ~= nil and ADS_DrainHose.isDetachedOrPending(vehicle, fluid)) then
                inUse = true
                return
            end
        end
    end)
    return inUse
end

--- Re-resolves every loaded machine of a model; returns how many.
function M.refreshModel(key)
    local count = 0
    forEachMissionVehicle(function(vehicle)
        if isResolvedVehicle(vehicle) and ADS_VehicleProfile.getCatalogKey(vehicle) == key
            and M.refreshVehicle(vehicle) then
            count = count + 1
        end
    end)
    return count
end

-- ----------------------------------------------------------
--                        FIELD STATES
-- ----------------------------------------------------------

local function collectComponentFields(vehicle, fields, fuelOverride)
    if ADS_Components == nil or ADS_Components.REGISTRY == nil then return end
    local isApplicable = ADS_Components.isApplicable
    for _, system in ipairs(ADS_Components.REGISTRY) do
        -- Fitted mowing mechanisms are already selected by the construction
        -- fields. A second per-part toggle could contradict those settings.
        if system.id ~= "mowing" and isApplicable(vehicle, system.applicability) then
            for _, assembly in ipairs(system.assemblies or {}) do
                -- The defaults pass suppresses player values, including the
                -- fuel correction on a mod whose native fuel is unspecified.
                local compatible = isApplicable(vehicle, assembly.applicability)
                if assembly.applicability == ADS_Components.APPLICABILITY.DIESEL_ENGINE and fuelOverride ~= nil then
                    compatible = fuelOverride == "diesel"
                end
                if compatible then
                    for _, definition in ipairs(assembly.components or {}) do
                        if isApplicable(vehicle, definition.applicability) then
                            fields[#fields + 1] = {path = "components." .. definition.id, kind = "boolean",
                                tab = M.SYSTEM_TABS[system.id] or "general", componentId = definition.id,
                                systemId = system.id, name = definition.name, assemblyRule = assembly.applicability}
                        end
                    end
                end
            end
        end
    end
end

local function readComponent(vehicle, field)
    if field.assemblyRule == ADS_Components.APPLICABILITY.DIESEL_ENGINE
        and not ADS_Components.isApplicable(vehicle, field.assemblyRule) then
        return false, "constraint:hardware"
    end
    local present, source = ADS_VehicleProfile.resolveComponentPresence(vehicle, field.componentId, true)
    return present == true, source or "construction"
end

local function readField(vehicle, field, context)
    if field.componentId ~= nil then
        return readComponent(vehicle, field)
    end
    return field.read(vehicle, field, context)
end

local function readValues(vehicle, fields)
    local values, context = {}, {}
    for _, field in ipairs(fields) do
        local value, source = readField(vehicle, field, context)
        values[field.path] = {value = value, source = source}
    end
    return values
end

--- The fields that apply to an implement in its current construction.
function M.getImplementFields(vehicle)
    local fields = {}
    local implement = vehicle.spec_AdvancedDamageSystemImplement
    local hasHeader = implement.implementCapabilities ~= nil and implement.implementCapabilities.header ~= nil
    if ADS_ImplementState.isTractorFrontLoader(vehicle) then
        for _, field in ipairs(M.IMPLEMENT_FIELDS) do
            if field.tab == "general" then fields[#fields + 1] = field end
        end
        fields[#fields + 1] = frontLoaderLiftCapacity
        fields[#fields + 1] = frontLoaderStrokeFlow
    elseif hasHeader or implement.implementCapabilities.mower then
        for _, field in ipairs(M.IMPLEMENT_FIELDS) do
            if field.tab == "general" or field.tab == "hydraulics" then
                fields[#fields + 1] = field
            end
        end
        for _, field in ipairs(hasHeader and headerFields or mowerFields) do fields[#fields + 1] = field end
        if hasHeader then
            fields[#fields + 1] = implementMotorFlow
        else
            fields[#fields + 1] = booleanField("tillage.hasTransportChassis", "general")
        end
    else
        local seeding = vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding
        for _, field in ipairs(M.IMPLEMENT_FIELDS) do
            local include
            if seeding == nil then
                include = field.tab ~= "seeding"
            elseif seeding.isCombined then
                include = field.tab ~= "seeding" or (not seeding.usesFrontHopper
                    and (field.path == "seeding.meterDrive" or field.path == "seeding.fanDrive"))
            elseif seeding.isFrontHopper then
                include = field.tab == "general" or field.path == "seeding.meterDrive" or field.path == "seeding.fanDrive"
            else
                include = field.path ~= "tillage.profile" and field.path ~= "tillage.hasTransportChassis"
            end
            if include then fields[#fields + 1] = field end
        end
        if seeding and not seeding.usesFrontHopper then fields[#fields + 1] = implementMotorFlow end
    end
    if ADS_VehicleState ~= nil and not ADS_ImplementState.isTractorFrontLoader(vehicle) then
        local isSupported, isFoldable = ADS_VehicleState.getHasSupportedHitchLoad(vehicle)
        if isSupported then
            fields[#fields + 1] = isFoldable and hitchLoadShareUnfolded or hitchLoadShare
            if isFoldable then fields[#fields + 1] = hitchLoadShareFolded end
        end
    end
    return fields
end

--- Effective value of one field and its source from the profile as it is now.
--- Unlike getFieldStates it does not resolve the profile again, so it is safe
--- for a running machine. context is a table shared by reads of one machine.
function M.readValue(vehicle, field, context)
    return readField(vehicle, field, context)
end

--- Every field of the machine with its default (without player values) and
--- effective value and their sources, in window order. The component fields
--- include compatible parts and both starting aid options on a diesel.
--- Leaves the machine resolved with its player values.
function M.getFieldStates(vehicle)
    if not isResolvedVehicle(vehicle) then return nil end
    local key = ADS_VehicleProfile.getCatalogKey(vehicle)
    local overrides = M.getOverrides(key) or {}
    resolveProfile(vehicle, true)
    local fields = {}
    if isImplementVehicle(vehicle) then
        fields = M.getImplementFields(vehicle)
    else
        for _, field in ipairs(M.FIELDS) do fields[#fields + 1] = field end
        if getCapabilities(vehicle).mower then
            for _, field in ipairs(mowerFields) do
                if field.path ~= "mower.hydraulicOilLiters" and field.path ~= "mower.hasHydraulicFilter" then
                    fields[#fields + 1] = field
                end
            end
        end
        collectComponentFields(vehicle, fields, overrides["engine.fuelType"])
    end
    local drainDefaults = readValues(vehicle, drainFields)
    local defaults = readValues(vehicle, fields)
    local overrideCount = 0
    for _ in pairs(overrides) do overrideCount = overrideCount + 1 end
    local baseValues = {}
    if overrideCount >= 2 then
        for _, field in ipairs(fields) do
            if overrides[field.path] ~= nil then
                resolveProfile(vehicle, field.path)
                local value = readField(vehicle, field, {})
                baseValues[field.path] = {value = value}
            end
        end
    end
    resolveProfile(vehicle, false)
    local effective = readValues(vehicle, fields)

    local states = {}
    for _, field in ipairs(fields) do
        local baseValue
        if overrides[field.path] == nil then
            baseValue = effective[field.path].value
        elseif overrideCount == 1 then
            baseValue = defaults[field.path].value
        else
            baseValue = baseValues[field.path].value
        end
        states[#states + 1] = {
            field = field, path = field.path, tab = field.tab, kind = field.kind,
            value = effective[field.path].value, source = effective[field.path].source,
            defaultValue = defaults[field.path].value, defaultSource = defaults[field.path].source,
            baseValue = baseValue, hasBaseValue = true,
            playerValue = overrides[field.path]
        }
    end
    if ADS_ServicePoints ~= nil and ADS_ServicePoints.getDrainOffset ~= nil then
        for _, field in ipairs(drainFields) do
            if ADS_ServicePoints.getDrainOffset(vehicle, field.drainKey) ~= nil then
                local value = overrides[field.path]
                local source = ADS_VehicleProfile.PLAYER_SOURCE
                if value == nil then value, source = "default", "default" end
                states[#states + 1] = {
                    field = field, path = field.path, tab = field.tab, kind = field.kind,
                    value = value, source = source, defaultValue = drainDefaults[field.path].value,
                    baseValue = "default", hasBaseValue = true, playerValue = overrides[field.path]
                }
            end
        end
    end
    return states, key
end

-- ==========================================================
--                     CHANGES AND SYNC
-- ==========================================================

-- Stores the values of a model (nil/empty clears it) and re-resolves its
-- machines on this peer. Returns the stored copy.
function M.applyModelValues(key, values)
    local clean = sanitizeValues(values)
    local data = ensureStore()
    if isServer() then
        data[key], dirty = clean or {}, true
    else
        data[key] = clean
    end
    M.refreshModel(key)
    return clean
end

--- Server check of a change request; returns a RESULTS value. The model is
--- taken from the vehicle, never from the request.
function M.validateRequest(vehicle, isAdmin)
    if not isAdmin then return M.RESULTS.NO_ACCESS end
    if not isResolvedVehicle(vehicle) then return M.RESULTS.NO_VEHICLE end
    if isImplementVehicle(vehicle) then
        if ADS_ImplementState.isMountedFrontLoader(vehicle) then return M.RESULTS.NO_VEHICLE end
        if isImplementMoving(vehicle) then return M.RESULTS.MOVING end
    elseif vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true then
        return M.RESULTS.ENGINE_RUNNING
    end
    local key = ADS_VehicleProfile.getCatalogKey(vehicle)
    if key == nil then return M.RESULTS.UNKNOWN_MODEL end
    -- Running work orders reference the parts they work on.
    if isModelInService(key) then return M.RESULTS.MODEL_IN_SERVICE end
    return M.RESULTS.OK
end

--- Server: applies a validated request and broadcasts the model.
function M.handleRequest(vehicle, values, isAdmin, isEdit)
    if not isServer() then return M.RESULTS.NO_ACCESS end
    local result = M.validateRequest(vehicle, isAdmin)
    if result ~= M.RESULTS.OK then return result end
    local key = ADS_VehicleProfile.getCatalogKey(vehicle)
    local current = ensureStore()
    local stored, dropped = sanitizeValues(values, isEdit and (current[key] or {}) or nil)
    if type(values) ~= "table" or dropped then return M.RESULTS.INVALID_VALUE end
    local requested = stored or {}
    if isModelDrainInUse(key, current[key] or {}, requested) then return M.RESULTS.DRAIN_IN_USE end
    local updated = copyValues(current)
    updated[key] = requested
    if not persist(updated) then
        if Logging ~= nil then
            Logging.warning("[ADS VehicleSetup] Could not save %s to %s", key, tostring(storagePath))
        end
        return M.RESULTS.SAVE_FAILED
    end
    store = updated
    M.refreshModel(key)
    if ADS_VehicleSetupEvent ~= nil then ADS_VehicleSetupEvent.broadcastModel(key, stored) end
    return M.RESULTS.OK
end

local function submitValues(vehicle, values, isEdit)
    if isServer() then
        local result = M.handleRequest(vehicle, values, true, isEdit)
        M.onResult(result)
        return result
    end
    if ADS_VehicleSetupEvent ~= nil then ADS_VehicleSetupEvent.sendRequest(vehicle, copyValues(values), isEdit) end
    return nil
end

--- Without an opening snapshot, preserve the full replacement API (including
--- console reset). An editor must compare against its own snapshot, even if a
--- broadcast has already changed the local model while the window was open.
function M.requestModelValues(vehicle, values, original)
    if original == nil then return submitValues(vehicle, values, false) end
    local changes = {}
    for path, value in pairs(values) do
        if original[path] ~= value then changes[path] = value end
    end
    for path in pairs(original) do
        if values[path] == nil then changes[path] = M.RESET_VALUE end
    end
    if next(changes) == nil then
        M.onResult(M.RESULTS.OK)
        return M.RESULTS.OK
    end
    return submitValues(vehicle, changes, true)
end

--- Requests one changed value (nil removes the player value of that path).
function M.requestValue(vehicle, path, value)
    if value == nil then value = M.RESET_VALUE end
    return submitValues(vehicle, {[path] = value}, true)
end

-- Answer to a request of this player: the setup window tells the player why
-- a change was refused; the console only logs it.
function M.onResult(result)
    if result ~= M.RESULTS.OK then
        print("ADS VehicleSetup: change refused (" .. tostring(result) .. ")")
    end
    if ADS_VehicleSetupDialog ~= nil and ADS_VehicleSetupDialog.onRequestResult ~= nil then
        ADS_VehicleSetupDialog.onRequestResult(result)
    end
end

--- Server: sends every stored model to a joining client.
function M.synchronize(connection)
    if connection == nil or not isServer() or ADS_VehicleSetupEvent == nil then return end
    local values = ensureStore()
    for _, key in ipairs(M.getModelKeys()) do
        connection:sendEvent(ADS_VehicleSetupEvent.newModel(key, values[key]))
    end
end

-- A mission may fill in its paths after the first vehicle was resolved.
function M.loadPersistentState()
    if not isServer() then return end
    local hadPaths = storeMission == g_currentMission and storagePath ~= nil and migrationChecked
    local values = ensureStore()
    if not hadPaths then
        for key in pairs(values) do M.refreshModel(key) end
    end
end
