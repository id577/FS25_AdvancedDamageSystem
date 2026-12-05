-- ==========================================================
--                      VEHICLE SETUP
-- ==========================================================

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
-- Server: owns the store, loads it lazily from <savegame>/ads_vehicleSetup.xml
-- on the first catalog resolution of the mission (before vehicles finish
-- loading), saves it with the savegame, accepts changes from admins only for
-- a vehicle whose engine is off, and broadcasts every model it changed.
-- Clients: receive the whole store on join and each change afterwards
-- (ADS_VehicleSetupEvent). Every peer re-resolves the profiles of the loaded
-- machines of a changed model; component state follows from the server.
--
-- Changing a model must not be felt in its machines' state: the server keeps
-- installed parts and gives new ones the machine's condition (ADS_Components
-- .reconcileInstalledComponents), hands the UTTO's oil and filter to newly
-- separate hydraulics, keeps the battery's state of charge on a new capacity.
-- Fluid levels are shares of the capacity and the separate hydraulic oil
-- temperature node follows the circuit by itself (ADS_Thermal), so neither
-- needs a step here. Machines under service block a change of their model.
--
-- getFieldStates resolves each field twice, without and with the player
-- layer, to show the default and the effective value with their sources. It
-- re-runs the construction resolution and is meant for the setup window and
-- the console, not for per-frame use.

ADS_VehicleSetup = ADS_VehicleSetup or {}

local M = ADS_VehicleSetup

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.FILE_NAME = "ads_vehicleSetup.xml"
M.FILE_ROOT = "adsVehicleSetup"
M.FILE_VERSION = 1

M.RESULTS = {
    OK = "ok",
    NO_ACCESS = "noAccess",
    NO_VEHICLE = "noVehicle",
    ENGINE_RUNNING = "engineRunning",
    UNKNOWN_MODEL = "unknownModel",
    INVALID_VALUE = "invalidValue",
    MODEL_IN_SERVICE = "modelInService"
}

M.TABS = {"general", "engine", "transmission", "hydraulics", "electrical", "pneumatics", "fluids", "harvest"}

-- Components are listed on the tab of their system.
M.SYSTEM_TABS = {
    engine = "engine", cooling = "engine", transmission = "transmission", chassis = "transmission",
    hydraulics = "hydraulics", electrical = "electrical", harvest = "harvest"
}

local function getProfileTable(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.vehicleProfile or nil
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
    numberField("year", "general", 1940, 2060, 1, nil),
    numberField("reliability", "general", 0.1, 3.0, 0.05, nil),
    numberField("maintainability", "general", 0.1, 3.0, 0.05, nil),

    booleanField("engine.turbocharger", "engine"),
    booleanField("engine.electronicControl", "engine", featureReader(trigger("getHasElectronicEngineControl"))),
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

    enumField("consumableGrades.battery", "electrical", {"S", "M", "L"}),

    booleanField("equipment.hasAirCompressor", "pneumatics", featureReader(trigger("getHasAirCompressor"))),

    numberField("fluidCapacities.motorOilLiters", "fluids", 0.5, 2000, 0.5, "l"),
    numberField("fluidCapacities.transmissionHydraulicOilLiters", "fluids", 0.5, 2000, 0.5, "l"),
    numberField("fluidCapacities.hydraulicOilLiters", "fluids", 0.5, 2000, 0.5, "l"),
    numberField("fluidCapacities.coolantLiters", "fluids", 0.5, 2000, 0.5, "l"),
    enumField("consumableGrades.airFilter", "fluids", {"S", "M", "L"}),
    booleanField("capabilities.requiresBlowOut", "fluids")
}

M.FIELDS_BY_PATH = {}
for _, field in ipairs(M.FIELDS) do
    M.FIELDS_BY_PATH[field.path] = field
end

-- ==========================================================
--                           STORE
-- ==========================================================

local store = {}
local storeMission

local function isServer()
    return g_currentMission ~= nil and g_currentMission.getIsServer ~= nil and g_currentMission:getIsServer() == true
end

local function getStateFilePath()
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

-- Returns a clean copy (nil when nothing valid is left) and whether entries were dropped.
local function sanitizeValues(values)
    local result, dropped = {}, false
    for path, value in pairs(type(values) == "table" and values or {}) do
        if M.isValidValue(path, value) then
            result[path] = value
        else
            dropped = true
        end
    end
    return next(result) ~= nil and result or nil, dropped
end

local function copyValues(values)
    local result = {}
    for path, value in pairs(values or {}) do result[path] = value end
    return result
end

local function sortedKeys(values)
    local keys = {}
    for key in pairs(values) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

local function loadFromXMLFile()
    local path = getStateFilePath()
    if path == nil or XMLFile == nil or (fileExists ~= nil and not fileExists(path)) then return end
    local xmlFile = XMLFile.loadIfExists("adsVehicleSetup", path)
    if xmlFile == nil then return end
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
                value = xmlFile:getFloat(valueKey .. "#value")
            else
                value = xmlFile:getString(valueKey .. "#value")
            end
            if path ~= nil then values[path] = value end
            valueIndex = valueIndex + 1
        end
        local clean, dropped = sanitizeValues(values)
        if dropped and Logging ~= nil then
            Logging.warning("[ADS VehicleSetup] %s: invalid saved values ignored", tostring(key))
        end
        if type(key) == "string" and key ~= "" then store[key] = clean end
        modelIndex = modelIndex + 1
    end
    xmlFile:delete()
end

-- A new mission (another savegame in the same session) starts from its own file.
local function ensureStore()
    if g_currentMission == nil then return store end
    if storeMission ~= g_currentMission then
        store, storeMission = {}, g_currentMission
        if isServer() then loadFromXMLFile() end
    end
    return store
end

--- Player values of a model ({path = value}) or nil. Do not modify the result.
function M.getOverrides(key)
    if key == nil then return nil end
    return ensureStore()[key]
end

function M.getModelKeys()
    return sortedKeys(ensureStore())
end

function M.saveToXMLFile()
    if not isServer() or XMLFile == nil then return false end
    local path = getStateFilePath()
    if path == nil then return false end
    local xmlFile = XMLFile.create("adsVehicleSetup", path, M.FILE_ROOT)
    if xmlFile == nil then return false end
    xmlFile:setInt(M.FILE_ROOT .. "#version", M.FILE_VERSION)
    local values = ensureStore()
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
                xmlFile:setFloat(valueKey .. "#value", value)
            else
                xmlFile:setString(valueKey .. "#value", tostring(value))
            end
        end
    end
    xmlFile:save()
    xmlFile:delete()
    return true
end

-- ==========================================================
--                     PROFILE RESOLUTION
-- ==========================================================

-- Same order as AdvancedDamageSystem:onPostLoad. Capabilities and the profile
-- are derived on every peer; caches built from them are dropped.
local function resolveProfile(vehicle, withoutPlayerLayer)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.vehicleProfile = spec.vehicleProfile or {}
    spec.vehicleProfile.playerLayerSuppressed = withoutPlayerLayer == true or nil
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    ADS_VehicleProfile.finalizeLoadedState(vehicle)
    vehicle.adsSeparateHydraulicCircuit = nil
    if ADS_ServicePoints ~= nil and ADS_ServicePoints.resetGeometryCache ~= nil then
        ADS_ServicePoints.resetGeometryCache(vehicle)
    end
end

local function isResolvedVehicle(vehicle)
    return type(vehicle) == "table" and not vehicle.isDeleted and vehicle.spec_AdvancedDamageSystem ~= nil
        and vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities ~= nil
end

-- Server: carries the state of one simulated machine over to its new construction.
local function carryOverState(vehicle, wasSeparate, previousBatteryAh)
    local spec = vehicle.spec_AdvancedDamageSystem
    if ADS_Components.reconcileInstalledComponents(vehicle) then
        ADS_Components.raiseDirty(vehicle)
    end
    if not wasSeparate and ADS_Hydraulic.hasSeparateCircuit(vehicle)
        and ADS_Consumables.adoptHydraulicOilFromTransmission(vehicle) then
        ADS_Consumables.raiseDirty(vehicle)
    end
    if spec.batteryCapacityAh ~= previousBatteryAh and spec.consumables ~= nil then
        ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
        ADS_Electrical.raiseDirty(vehicle)
    end
end

--- Re-resolves the construction of one machine after its model's values changed.
--- The server also carries its state over and syncs it.
function M.refreshVehicle(vehicle)
    if not isResolvedVehicle(vehicle) then return false end
    local spec = vehicle.spec_AdvancedDamageSystem
    local wasSeparate = ADS_Hydraulic.hasSeparateCircuit(vehicle)
    local previousBatteryAh = spec.batteryCapacityAh
    resolveProfile(vehicle, false)
    spec.hydraulicSoundPump = nil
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
        if not inService and isResolvedVehicle(vehicle) and vehicle.isUnderService ~= nil
            and vehicle:isUnderService() == true and ADS_VehicleProfile.getCatalogKey(vehicle) == key then
            inService = true
        end
    end)
    return inService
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

local function collectComponentFields(vehicle, fields)
    if ADS_Components == nil or ADS_Components.REGISTRY == nil then return end
    local isApplicable = ADS_Components.isApplicable
    for _, system in ipairs(ADS_Components.REGISTRY) do
        if isApplicable(vehicle, system.applicability) then
            for _, assembly in ipairs(system.assemblies or {}) do
                if isApplicable(vehicle, assembly.applicability) then
                    for _, definition in ipairs(assembly.components or {}) do
                        if isApplicable(vehicle, definition.applicability) then
                            fields[#fields + 1] = {path = "components." .. definition.id, kind = "boolean",
                                tab = M.SYSTEM_TABS[system.id] or "general", componentId = definition.id,
                                systemId = system.id, name = definition.name}
                        end
                    end
                end
            end
        end
    end
end

local function readComponent(vehicle, field)
    local present, source = ADS_VehicleProfile.resolveComponentPresence(vehicle, field.componentId, true)
    return present == true, source or "construction"
end

local function readValues(vehicle, fields)
    local values, context = {}, {}
    for _, field in ipairs(fields) do
        local value, source
        if field.componentId ~= nil then
            value, source = readComponent(vehicle, field)
        else
            value, source = field.read(vehicle, field, context)
        end
        values[field.path] = {value = value, source = source}
    end
    return values
end

--- Every field of the machine with its default (without player values) and
--- effective value and their sources, in window order. Components are the
--- parts the construction installs by default; a player value can only
--- remove them (true never installs a part the construction does not allow).
--- Leaves the machine resolved with its player values.
function M.getFieldStates(vehicle)
    if not isResolvedVehicle(vehicle) then return nil end
    local key = ADS_VehicleProfile.getCatalogKey(vehicle)
    local overrides = M.getOverrides(key) or {}
    resolveProfile(vehicle, true)
    local fields = {}
    for _, field in ipairs(M.FIELDS) do fields[#fields + 1] = field end
    collectComponentFields(vehicle, fields)
    local defaults = readValues(vehicle, fields)
    resolveProfile(vehicle, false)
    local effective = readValues(vehicle, fields)

    local states = {}
    for _, field in ipairs(fields) do
        states[#states + 1] = {
            field = field, path = field.path, tab = field.tab, kind = field.kind,
            value = effective[field.path].value, source = effective[field.path].source,
            defaultValue = defaults[field.path].value, defaultSource = defaults[field.path].source,
            playerValue = overrides[field.path]
        }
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
    ensureStore()[key] = clean
    M.refreshModel(key)
    return clean
end

--- Server check of a change request; returns a RESULTS value. The model is
--- taken from the vehicle, never from the request.
function M.validateRequest(vehicle, isAdmin)
    if not isAdmin then return M.RESULTS.NO_ACCESS end
    if not isResolvedVehicle(vehicle) then return M.RESULTS.NO_VEHICLE end
    if vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true then
        return M.RESULTS.ENGINE_RUNNING
    end
    local key = ADS_VehicleProfile.getCatalogKey(vehicle)
    if key == nil then return M.RESULTS.UNKNOWN_MODEL end
    -- Running work orders reference the parts they work on.
    if isModelInService(key) then return M.RESULTS.MODEL_IN_SERVICE end
    return M.RESULTS.OK
end

--- Server: applies a validated request and broadcasts the model.
function M.handleRequest(vehicle, values, isAdmin)
    local result = M.validateRequest(vehicle, isAdmin)
    if result ~= M.RESULTS.OK then return result end
    local _, dropped = sanitizeValues(values)
    if dropped then return M.RESULTS.INVALID_VALUE end
    local key = ADS_VehicleProfile.getCatalogKey(vehicle)
    local stored = M.applyModelValues(key, values)
    if ADS_VehicleSetupEvent ~= nil then ADS_VehicleSetupEvent.broadcastModel(key, stored) end
    return M.RESULTS.OK
end

--- Requests the full set of player values of the vehicle's model ({} restores
--- the defaults). Host and single player apply at once; clients ask the server.
--- Returns the result on the host, nil when the answer comes later.
function M.requestModelValues(vehicle, values)
    if isServer() then
        local result = M.handleRequest(vehicle, values, true)
        M.onResult(result)
        return result
    end
    if ADS_VehicleSetupEvent ~= nil then ADS_VehicleSetupEvent.sendRequest(vehicle, copyValues(values)) end
    return nil
end

--- Requests one changed value (nil removes the player value of that path).
function M.requestValue(vehicle, path, value)
    local values = copyValues(M.getOverrides(ADS_VehicleProfile.getCatalogKey(vehicle)))
    values[path] = value
    return M.requestModelValues(vehicle, values)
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
    for _, key in ipairs(sortedKeys(values)) do
        connection:sendEvent(ADS_VehicleSetupEvent.newModel(key, values[key]))
    end
end
