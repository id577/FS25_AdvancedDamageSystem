-- Vehicle setup: player layer precedence and constraints, defaults vs effective
-- values, runtime reconciliation, requests, shared profile migration, exports and streams.
-- Run: python tests/run_tests.py ADS_VehicleSetupTest.lua
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function contains(values, value)
    for _, candidate in ipairs(values) do if candidate == value then return true end end
    return false
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
FillType = {ELECTRICCHARGE = 777, DIESEL = 1, METHANE = 2, DEF = 3, PETROL = 4, GASOLINE = 5}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}

-- In-memory XML files for the savegame round trip.
local files, failedSave = {}, nil
local function newXml(data, filename)
    local xml = {data = data}
    function xml:hasProperty(path)
        for key in pairs(self.data) do
            if key == path or key:sub(1, #path + 1) == path .. "." or key:sub(1, #path + 1) == path .. "#" then
                return true
            end
        end
        return false
    end
    function xml:getString(path) return self.data[path] end
    function xml:getBool(path) return self.data[path] end
    function xml:getFloat(path) return self.data[path] end
    xml.getInt = xml.getFloat
    function xml:setString(path, value) self.data[path] = value end
    xml.setBool, xml.setFloat, xml.setInt = xml.setString, xml.setString, xml.setString
    function xml:save()
        if failedSave == filename then
            failedSave = nil
            files[filename] = {}
            return false
        end
        files[filename] = self.data
    end
    function xml:delete() end
    return xml
end
XMLFile = {
    create = function(_, path) return newXml({}, path) end,
    loadIfExists = function(_, path) return files[path] ~= nil and newXml(files[path]) or nil end
}
fileExists = function(path) return files[path] ~= nil end
getUserProfileAppPath = function() return "C:/profile/" end
createFolder = function() end

local isServerMission = true
local missionVehicles = {}
g_currentMission = {time = 0, missionInfo = {savegameDirectory = "C:/save1"},
    missionDynamicInfo = {isMultiplayer = false},
    getIsServer = function() return isServerMission end,
    vehicleSystem = {vehicles = missionVehicles}}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local P, S = ADS_VehicleProfile, ADS_VehicleSetup
local items = {}
g_storeManager = {getItemByXMLFilename = function(_, filename) return items[filename] end}
local key = "basegame:data/vehicles/test/fixture.xml"
ADS_VehicleCatalog.vehicles = {[key] = {features = {year = 2010, hydraulics = {pumpFlowLpm = 110}}}}
ADS_Main = {vehicles = {}}

local nextId = 0
local function makeVehicle(extra)
    local motor = {peakMotorPower = 180 / 1.36, forwardGears = {{ratio = 1}}}
    nextId = nextId + 1
    local vehicle = {
        uniqueId = "vehicle" .. nextId,
        configFileName = "data/vehicles/test/fixture.xml", configurations = {motor = 1, design = 1},
        type = {name = "tractor"}, spec_AdvancedDamageSystem = {},
        spec_motorized = {}, spec_wheels = {wheels = {{}}},
        spec_attacherJoints = {attacherJoints = {{jointType = 1}}},
        getMotor = function() return motor end,
        getName = function() return "Setup fixture" end,
        getFullName = function() return "Setup fixture" end,
        getBrand = function() return 1 end,
        getTotalMass = function() return 8 end,
        getOperatingTime = function() return 0 end,
        getIsMotorStarted = function(self) return self.motorStarted == true end,
        isServer = false
    }
    for field, value in pairs(extra or {}) do vehicle[field] = value end
    items[vehicle.configFileName] = {categoryName = vehicle.type.name == "truck" and "trucks" or "tractorsM", specs = {
        year = 2005, weight = 8000, power = 180, transmission = {"Manual"}
    }}
    P.initializeState(vehicle)
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    P.finalizeLoadedState(vehicle)
    missionVehicles[#missionVehicles + 1] = vehicle
    return vehicle
end
local function spec(vehicle) return vehicle.spec_AdvancedDamageSystem end
local function profile(vehicle) return spec(vehicle).vehicleProfile end
local function componentIds(vehicle)
    local ids = {}
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do ids[#ids + 1] = definition.id end
    return ids
end
local function stateByPath(states, path)
    for _, state in ipairs(states) do if state.path == path then return state end end
    return nil
end

-- The store loads lazily on the server and starts empty.
local vehicle = makeVehicle()
equal(S.getOverrides(key), nil, "no player values without a file")
equal(spec(vehicle).year, 2010, "catalog year")
equal(P.getTransmissionType(vehicle), "manual", "game transmission")

-- Validation: editable paths, profile rules and window ranges.
equal(S.isValidValue("year", 1995), true, "valid year")
equal(S.isValidValue("year", 1936), true, "pre-war tractor year")
equal(S.isValidValue("year", 1900), true, "earliest supported profile year")
equal(S.isValidValue("year", 1899), false, "below supported profile year")
equal(S.isValidValue("year", 1995.5), false, "integer year")
equal(S.isValidValue("year", 1800), false, "year range")
equal(S.isValidValue("transmission.type", "variable"), true, "enum value")
equal(S.isValidValue("transmission.type", "magic"), false, "unknown enum value")
equal(S.isValidValue("electrical.nominalVoltage", 18), false, "no intermediate voltage")
equal(S.isValidValue("electrical.nominalVoltage", "12"), false, "voltage must be numeric")
equal(S.isValidValue("hydraulics.autoThrottle", "proportional"), true, "autoThrottle enum value")
equal(S.isValidValue("hydraulics.autoThrottle", "turbo"), false, "unknown autoThrottle enum value")
equal(S.isValidValue("hydraulics.pumpFlowLpm", 2), false, "pump flow below the window range")
equal(S.isValidValue("servicePoints.motorOilDrain", {0, 0, 0}), false, "service points are not editable")
equal(S.isValidValue("components.thermostat", false), true, "component presence")
equal(S.isValidValue("components.noSuchPart", false), false, "unknown component")

-- The player layer wins over catalog, game data and estimates, per model.
local other = makeVehicle()
do
    local path = "electrical.nominalVoltage"
    local entry = ADS_VehicleCatalog.vehicles[key]
    entry.features.electrical = {nominalVoltage = 12}
    S.applyModelValues(key, {[path] = 24, ["consumableGrades.battery"] = "L"})
    local voltage = stateByPath(S.getFieldStates(vehicle), path)
    equal(voltage.defaultValue, 12, "catalog voltage in the default column")
    equal(voltage.source, P.PLAYER_SOURCE, "player voltage overrides the catalog")
    equal(voltage.value, 24, "selected voltage in the setup")
    S.applyModelValues(key, {["consumableGrades.battery"] = "L"})
    equal(ADS_Electrical.getNominalVoltage(other), 12, "reset follows the catalog even with a large battery")
    entry.features.electrical = nil
    S.applyModelValues(key, {})
end
equal(S.isValidValue("dashboard", "invented"), false, "reject unknown dashboard identifiers")
ADS_Config.HUD.DASHBOARD = ADS_Config.DASHBOARD_INDEX.modern
S.applyModelValues(key, {dashboard = "ivory"})
for _, machine in ipairs({vehicle, other}) do
    equal(ADS_Config.getDashboardYear(spec(machine)), 1959, "model overrides the personal dashboard")
    equal(spec(machine).year, 2010, "dashboard leaves production year intact")
end
local dashboardState = stateByPath(S.getFieldStates(vehicle), "dashboard")
equal(dashboardState.defaultValue, "hud", "model inherits the personal preference by default")
equal(dashboardState.value, "ivory", "selected model dashboard")
S.applyModelValues(key, {dashboard = "auto"})
equal(ADS_Config.getDashboardYear(spec(other)), 2010, "model can force automatic selection")
S.applyModelValues(key, {})
equal(ADS_Config.getDashboardYear(spec(other)), 2021, "clearing restores personal preference")
ADS_Config.HUD.DASHBOARD = 1
equal(ADS_Config.getDashboardYear(spec(other)), 2010, "personal changes apply without rebuilding the model")
equal(S.isValidValue("speedMeter", "off"), false, "dial cannot use a light-only option")
equal(S.isValidValue("lightSymbols", "vanilla"), false, "light strip cannot use the stock dial option")
equal(S.isValidValue("lightSymbols", "four"), false, "1971-84 uses one light strip")
local speedState, lightState
do
    local hud, styles = ADS_Config.HUD, ADS_Config.DASHBOARD_INDEX
    local oldSpeed, oldLights = hud.CUSTOM_SPEED_METER, hud.SHOW_LIGHT_SYMBOLS
    hud.CUSTOM_SPEED_METER, hud.SHOW_LIGHT_SYMBOLS = false, false
    S.applyModelValues(key, {dashboard = "matrix", speedMeter = "framed", lightSymbols = "amber"})
    for _, machine in ipairs({vehicle, other}) do
        local data = spec(machine)
        equal(ADS_Config.getDashboardIndex(data), styles.matrix, "independent model dashboard")
        equal(ADS_Config.getSpeedMeterIndex(data), styles.framed, "model dial overrides stock")
        equal(ADS_Config.getLightSymbolIndex(data), styles.amber, "model strip overrides off")
        equal(data.year, 2010, "model HUD leaves machine age alone")
    end
    local states = S.getFieldStates(vehicle)
    speedState, lightState = stateByPath(states, "speedMeter"), stateByPath(states, "lightSymbols")
    equal(speedState.defaultValue, "hud", "inherit dial")
    equal(lightState.defaultValue, "hud", "inherit lights")
    S.applyModelValues(key, {speedMeter = "auto", lightSymbols = "auto"})
    equal(ADS_Config.getSpeedMeterIndex(spec(other)), 1, "force automatic dial")
    equal(ADS_Config.getLightSymbolIndex(spec(other)), 1, "force automatic lights")
    S.applyModelValues(key, {})
    equal(ADS_Config.getSpeedMeterIndex(spec(other)), 0, "inherit stock again")
    equal(ADS_Config.getLightSymbolIndex(spec(other)), 0, "inherit disabled lights again")
    hud.CUSTOM_SPEED_METER, hud.SHOW_LIGHT_SYMBOLS = true, true
    equal(ADS_Config.getSpeedMeterIndex(spec(other)), hud.SPEED_METER_STYLE, "personal dial updates immediately")
    equal(ADS_Config.getLightSymbolIndex(spec(other)), ADS_Config.HUD_LIGHT_STYLES[hud.LIGHT_SYMBOL_STYLE],
        "personal light selection updates immediately")
    S.applyModelValues(key, {speedMeter = "vanilla", lightSymbols = "off"})
    equal(ADS_Config.getSpeedMeterIndex(spec(other)), 0, "force stock despite active personal dial")
    equal(ADS_Config.getLightSymbolIndex(spec(other)), 0, "force off despite active personal lights")
    hud.CUSTOM_SPEED_METER, hud.SHOW_LIGHT_SYMBOLS = oldSpeed, oldLights
    S.applyModelValues(key, {})
end
do
    local hud, styles = ADS_Config.HUD, ADS_Config.DASHBOARD_INDEX
    local originalBrandLookup = g_brandManager.getBrandByIndex
    local originalGetBrand, originalBrand = vehicle.getBrand, vehicle.brand
    local originalAutomatic = hud.BRANDED_DASHBOARDS
    vehicle.brand = {name = "LIZARD"}
    vehicle.getBrand = function() return 2 end
    g_brandManager.getBrandByIndex = function(_, index)
        if index == 2 then return {name = "CLAAS"} end
        if index == 3 then return {name = "CASEIH"} end
        if index == 4 then return {name = "NEWHOLLAND"} end
        if index == 5 then return {name = "MASSEYFERGUSON"} end
        if index == 6 then return {name = "VALTRA"} end
        if index == 7 then return {name = "DEUTZFAHR"} end
        if index == 8 then return {name = "KUBOTA"} end
        if index == 9 then return {name = "JCB"} end
        return {name = "LIZARD"}
    end
    hud.BRANDED_DASHBOARDS = true
    S.applyModelValues(key, {year = 2010, dashboard = "auto", speedMeter = "auto", lightSymbols = "auto"})
    equal(ADS_Config.getIsClaasHud(vehicle, "dashboard"), false, "2010 CLAAS follows the generic era")
    S.applyModelValues(key, {year = 2011, dashboard = "auto", speedMeter = "auto", lightSymbols = "auto"})
    for _, part in ipairs({"dashboard", "speedMeter", "lights"}) do
        equal(ADS_Config.getHudBrand(vehicle, part), "CLAAS", "automatic follows the configured brand for " .. part)
        equal(ADS_Config.getIsClaasHud(other, part), false, "automatic still follows each machine's own brand")
    end
    equal(ADS_Config.getDashboardYear(spec(vehicle), vehicle), ADS_Config.HUD_DASHBOARDS[styles.modern].year,
        "automatic CLAAS uses the modern layout year")
    hud.BRANDED_DASHBOARDS = false
    equal(ADS_Config.getIsClaasHud(vehicle, "dashboard"), false, "automatic follows the brand setting")
    S.applyModelValues(key, {dashboard = "claas", speedMeter = "claas", lightSymbols = "claas"})
    for _, part in ipairs({"dashboard", "speedMeter", "lights"}) do
        equal(ADS_Config.getIsClaasHud(other, part), true, "model override selects CLAAS for " .. part)
    end
    hud.BRANDED_DASHBOARDS = true
    for brandIndex, brandName in pairs({
        [3] = "CASEIH", [4] = "NEWHOLLAND", [5] = "MASSEYFERGUSON", [6] = "VALTRA", [7] = "DEUTZFAHR",
        [8] = "KUBOTA", [9] = "JCB"
    }) do
        vehicle.getBrand = function() return brandIndex end
        S.applyModelValues(key, {year = 2010, dashboard = "auto", speedMeter = "auto", lightSymbols = "auto"})
        for _, part in ipairs({"dashboard", "speedMeter", "lights"}) do
            equal(ADS_Config.getHudBrand(vehicle, part), false, "2010 " .. brandName .. " follows the generic era for " .. part)
        end
        S.applyModelValues(key, {year = 2011, dashboard = "auto", speedMeter = "auto", lightSymbols = "auto"})
        for _, part in ipairs({"dashboard", "speedMeter", "lights"}) do
            equal(ADS_Config.getHudBrand(vehicle, part), brandName, "2011 " .. brandName .. " matches automatically for " .. part)
        end
        equal(ADS_Config.getDashboardYear(spec(vehicle), vehicle), ADS_Config.HUD_DASHBOARDS[styles.modern].year,
            "automatic " .. brandName .. " uses the modern layout year")
    end
    hud.BRANDED_DASHBOARDS = false
    S.applyModelValues(key, {year = 2011, dashboard = "caseIH", speedMeter = "fendt", lightSymbols = "auto"})
    equal(ADS_Config.getHudBrand(other, "dashboard"), "CASEIH", "model override selects Case IH on another brand")
    equal(ADS_Config.getHudBrand(other, "speedMeter"), "FENDT", "model dial remains independent")
    equal(ADS_Config.getHudBrand(vehicle, "lights"), false, "automatic lights honor the brand setting")
    S.applyModelValues(key, {year = 2010, dashboard = "fendt", speedMeter = "caseIH", lightSymbols = "newHolland"})
    equal(ADS_Config.getHudBrand(other, "dashboard"), "FENDT", "model dashboard remains independent")
    equal(ADS_Config.getHudBrand(other, "speedMeter"), "CASEIH", "model dial remains independent of New Holland lights")
    equal(ADS_Config.getHudBrand(other, "lights"), "NEWHOLLAND", "explicit New Holland lights ignore year and brand preference")
    S.applyModelValues(key, {year = 2010, dashboard = "masseyFerguson", speedMeter = "caseIH", lightSymbols = "newHolland"})
    equal(ADS_Config.getHudBrand(other, "dashboard"), "MASSEYFERGUSON", "explicit Massey Ferguson dashboard ignores year and brand preference")
    equal(ADS_Config.getHudBrand(other, "speedMeter"), "CASEIH", "model dial remains independent of Massey Ferguson dashboard")
    equal(ADS_Config.getHudBrand(other, "lights"), "NEWHOLLAND", "model lights remain independent of Massey Ferguson dashboard")
    S.applyModelValues(key, {year = 2010, dashboard = "kubota", speedMeter = "kubota", lightSymbols = "kubota"})
    for _, part in ipairs({"dashboard", "speedMeter", "lights"}) do
        equal(ADS_Config.getHudBrand(other, part), "KUBOTA", "explicit Kubota ignores year and brand preference for " .. part)
    end
    S.applyModelValues(key, {year = 2010, dashboard = "jcb", speedMeter = "jcb", lightSymbols = "jcb"})
    for _, part in ipairs({"dashboard", "speedMeter", "lights"}) do
        equal(ADS_Config.getHudBrand(other, part), "JCB", "explicit JCB ignores year and brand preference for " .. part)
    end
    vehicle.getBrand, vehicle.brand = originalGetBrand, originalBrand
    g_brandManager.getBrandByIndex = originalBrandLookup
    hud.BRANDED_DASHBOARDS = originalAutomatic
end
S.applyModelValues(key, {year = 1995, ["transmission.type"] = "variable", ["hydraulics.pumpFlowLpm"] = 95,
    ["hydraulics.autoThrottle"] = "stepped", ["consumableGrades.battery"] = "L", bogus = 1})
equal(S.getOverrides(key).bogus, nil, "invalid entries are not stored")
for _, machine in ipairs({vehicle, other}) do
    equal(spec(machine).year, 1995, "player year on every machine of the model")
    equal(profile(machine).catalogSources.year, P.PLAYER_SOURCE, "player source")
    equal(P.getTransmissionType(machine), "variable", "player transmission")
    equal(spec(machine).consumableGrades.battery, "L", "player battery grade")
    local pump = ADS_Hydraulic.resolvePump(machine)
    equal(pump.maxFlow, 95, "player pump flow over catalog")
    equal(pump.sources.maxFlow, P.PLAYER_SOURCE, "pump flow source")
    equal(pump.autoThrottle, "stepped", "player autoThrottle over catalog")
    equal(pump.sources.autoThrottle, P.PLAYER_SOURCE, "autoThrottle source")
end

-- Window data: defaults without the player layer, effective values with it.
local states, statesKey = S.getFieldStates(vehicle)
equal(statesKey, key, "field states of the model")
local year = stateByPath(states, "year")
equal(year.value, 1995, "effective year")
equal(year.defaultValue, 2010, "default year from catalog")
equal(year.defaultSource, "catalog:vehicle", "default year source")
equal(year.playerValue, 1995, "player value marked")
local transmission = stateByPath(states, "transmission.type")
equal(transmission.defaultValue, "manual", "default transmission from game data")
equal(transmission.value, "variable", "effective transmission")
local flow = stateByPath(states, "hydraulics.pumpFlowLpm")
equal(flow.defaultValue, 110, "default pump flow from catalog")
equal(flow.value, 95, "effective pump flow")
equal(stateByPath(states, "hydraulics.ratedRpm").defaultSource, "estimate", "estimated field source")
local autoThrottleState = stateByPath(states, "hydraulics.autoThrottle")
equal(autoThrottleState.tab, "hydraulics", "autoThrottle tab")
equal(autoThrottleState.value, "stepped", "autoThrottle state value")
equal(autoThrottleState.source, P.PLAYER_SOURCE, "autoThrottle state source")
equal(autoThrottleState.playerValue, "stepped", "autoThrottle player value marked")
equal(stateByPath(states, "components.thermostat").value, true, "installed part listed")
equal(stateByPath(states, "components.thermostat").tab, "engine", "part on its system tab")
equal(stateByPath(states, "components.cvtVariator"), nil, "incompatible parts are not offered")
equal(spec(vehicle).year, 1995, "field states leave the player values resolved")
equal(profile(vehicle).playerLayerSuppressed, nil, "suppression cleared")
for _, state in ipairs(states) do
    equal(type(state.tab), "string", "tab of " .. state.path)
    if state.kind == "number" then equal(type(state.defaultValue), "number", "numeric default of " .. state.path) end
end

-- Hardware constraints apply to player values like to the catalog.
S.applyModelValues(key, {["components.cvtVariator"] = true})
equal(contains(componentIds(vehicle), "cvtVariator"), false, "player cannot force an incompatible part")

-- Removing and restoring a part on the server keeps the other parts and
-- gives a returning part the machine's condition.
local server = makeVehicle({isServer = true})
ADS_Main.vehicles[server.uniqueId] = server
S.applyModelValues(key, nil)
ADS_Components.initializeState(server)
ADS_Components.finalizeLoadedState(server)
for _, state in pairs(spec(server).components) do state.resource = 0.6 end
equal(spec(server).components.thermostat ~= nil, true, "thermostat installed")
S.applyModelValues(key, {["components.thermostat"] = false})
equal(spec(server).components.thermostat, nil, "removed part leaves the server state")
equal(contains(componentIds(vehicle), "thermostat"), false, "client profile follows")
S.applyModelValues(key, {})
local returned = spec(server).components.thermostat
equal(returned ~= nil, true, "restored part is installed again")
equal(math.abs(returned.resource - ADS_Components.getConditionLevel(server)) < 1e-6, true,
    "restored part starts at the machine condition")
equal(S.getOverrides(key), nil, "restore defaults clears the model")
equal(spec(vehicle).year, 2010, "defaults resolved again")

-- Separate hydraulics take over the UTTO's oil and filter; the battery keeps
-- its state of charge on the new capacity; levels stay shares.
ADS_Consumables.initializeState(server)
ADS_Electrical.initializeState(server)
ADS_Consumables.finalizeLoadedState(server)
local consumables = spec(server).consumables
equal(ADS_Hydraulic.hasSeparateCircuit(server), false, "tractor shares the transmission oil")
consumables.transmissionHydraulicOil.level, consumables.transmissionHydraulicOil.quality = 0.83, 0.61
consumables.transmissionHydraulicOil.tier = "BUDGET"
consumables.transmissionHydraulicOilFilter.clogging = 0.37
consumables.hydraulicOil.level, consumables.hydraulicOil.quality = 1, 1
consumables.motorOil.level = 0.7
spec(server).batterySoc = 0.55
ADS_Electrical.rescaleBatteryChargeFromSoc(server)
local smallAh = spec(server).batteryCapacityAh
local smallCharge = spec(server).batteryChargeAh
S.applyModelValues(key, {["hydraulics.sharedTransmissionCircuit"] = false, ["consumableGrades.battery"] = "L",
    ["fluidCapacities.motorOilLiters"] = 30})
equal(ADS_Hydraulic.hasSeparateCircuit(server), true, "player separates the circuit")
equal(ADS_Consumables.getHydraulicOilKey(server), "hydraulicOil", "hydraulics use their own oil")
equal(consumables.hydraulicOil.level, 0.83, "hydraulic oil level carried over")
equal(consumables.hydraulicOil.quality, 0.61, "hydraulic oil quality carried over")
equal(consumables.hydraulicOil.tier, "BUDGET", "hydraulic oil tier carried over")
equal(consumables.hydraulicOilFilter.clogging, 0.37, "hydraulic filter carried over")
equal(consumables.transmissionHydraulicOil.level, 0.83, "UTTO unchanged")
equal(spec(server).batteryCapacityAh > smallAh, true, "larger battery")
equal(spec(server).batterySoc, 0.55, "state of charge kept")
equal(spec(server).batteryChargeAh > smallCharge, true, "charge follows the capacity")
equal(spec(server).fluidCapacities.motorOilLiters, 30, "player capacity")
equal(consumables.motorOil.level, 0.7, "level stays a share of the capacity")
consumables.hydraulicOil.quality = 0.9
S.applyModelValues(key, {["hydraulics.sharedTransmissionCircuit"] = false, ["consumableGrades.battery"] = "L"})
equal(consumables.hydraulicOil.quality, 0.9, "separate oil not copied again while it stays separate")
S.applyModelValues(key, {})
equal(ADS_Hydraulic.hasSeparateCircuit(server), false, "shared again")
equal(consumables.transmissionHydraulicOil.quality, 0.61, "UTTO untouched when sharing again")

-- Requests: admin only, engine off, model from the vehicle.
local broadcasts = {}
ADS_VehicleSetupEvent = {broadcastModel = function(model, values) broadcasts[#broadcasts + 1] = {model, values} end}
equal(S.handleRequest(vehicle, {year = 2001}, false), S.RESULTS.NO_ACCESS, "non-admin refused")
vehicle.motorStarted = true
equal(S.handleRequest(vehicle, {year = 2001}, true), S.RESULTS.ENGINE_RUNNING, "running engine refused")
vehicle.motorStarted = false
equal(S.handleRequest(vehicle, {year = 1800}, true), S.RESULTS.INVALID_VALUE, "invalid value refused")
equal(S.handleRequest(nil, {year = 2001}, true), S.RESULTS.NO_VEHICLE, "missing vehicle refused")
server.isUnderService = function() return true end
equal(S.handleRequest(vehicle, {year = 2001}, true), S.RESULTS.MODEL_IN_SERVICE, "machine of the model in service")
server.isUnderService = function() return false end
equal(#broadcasts, 0, "nothing broadcast for refused requests")
equal(S.handleRequest(vehicle, {year = 2001, ["engine.turbocharger"] = false}, true), S.RESULTS.OK, "admin request")
equal(#broadcasts, 1, "applied model broadcast")
equal(broadcasts[1][1], key, "broadcast model key")
equal(broadcasts[1][2].year, 2001, "broadcast values")
equal(spec(other).year, 2001, "server machines follow")
local directory = getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory
local sharedPath = directory .. S.FILE_NAME
assert(files[sharedPath] ~= nil, "Apply persists before the next game save")
failedSave = sharedPath
equal(S.handleRequest(vehicle, {year = 2010}, true), S.RESULTS.SAVE_FAILED, "failed writes are reported")
equal(#broadcasts, 1, "failed writes do not broadcast")
equal(spec(other).year, 2001, "failed writes leave the active model unchanged")
equal(S.requestValue(vehicle, "year", nil), S.RESULTS.OK, "host request of one value")
equal(S.getOverrides(key).year, nil, "single value cleared")
equal(S.getOverrides(key)["engine.turbocharger"], false, "other values kept")

-- Profile round trip; opening an old save adds unknown models and leaves
-- conflicts to the already confirmed profile.
S.applyModelValues(key, {year = 1999, dashboard = "sector", ["electrical.nominalVoltage"] = 24, ["hydraulics.reliefPressureBar"] = 190,
    speedMeter = "vanilla", lightSymbols = "off",
    ["engine.fuelType"] = "petrol", ["components.thermostat"] = false})
local otherKey = "fs25_mod:vehicles/other.xml"
S.applyModelValues(otherKey, {dashboard = "fendt", speedMeter = "newHolland", lightSymbols = "caseIH",
    ["consumableGrades.airFilter"] = "S", ["engine.dieselParticulateFilter"] = false})
local masseyKey = "fs25_mod:vehicles/massey.xml"
S.applyModelValues(masseyKey, {dashboard = "masseyFerguson", speedMeter = "masseyFerguson", lightSymbols = "masseyFerguson"})
equal(S.saveToXMLFile(), true, "saved")
local function switchMission(save, multiplayer, server, admin)
    g_currentMission = {time = 0, missionInfo = {savegameDirectory = save},
        missionDynamicInfo = {isMultiplayer = multiplayer}, isMasterUser = admin,
        getIsServer = function() return server end, vehicleSystem = {vehicles = {}}}
end
switchMission("C:/save1", false, true)
local loaded = S.getOverrides(key)
equal(loaded.year, 1999, "loaded number")
equal(loaded.dashboard, "sector", "model dashboard survives reload")
equal(loaded.speedMeter, "vanilla", "stock dial survives reload")
equal(loaded.lightSymbols, "off", "disabled lights survive reload")
equal(loaded["electrical.nominalVoltage"], 24, "nominal voltage survives reload")
equal(loaded["hydraulics.reliefPressureBar"], 190, "loaded hydraulic value")
equal(loaded["engine.fuelType"], "petrol", "loaded string")
equal(loaded["components.thermostat"], false, "loaded component presence")
equal(S.getOverrides(otherKey)["consumableGrades.airFilter"], "S", "models not in the mission kept")
equal(S.getOverrides(otherKey)["engine.dieselParticulateFilter"], false, "DPF removal survives reload")
equal(S.getOverrides(otherKey).dashboard, "fendt", "branded model dashboard survives reload")
equal(S.getOverrides(otherKey).speedMeter, "newHolland", "New Holland model dial survives reload")
equal(S.getOverrides(otherKey).lightSymbols, "caseIH", "Case IH model light style survives reload")
for _, part in ipairs({"dashboard", "speedMeter", "lightSymbols"}) do
    equal(S.getOverrides(masseyKey)[part], "masseyFerguson", "Massey Ferguson model " .. part .. " survives reload")
end
local legacyKey = "fs25_mod:vehicles/legacy.xml"
local legacyPath = "C:/save2/" .. S.FILE_NAME
local legacy = {[S.FILE_ROOT .. "#version"] = 1}
for i, model in ipairs({key, legacyKey}) do
    local entry = string.format("%s.model(%d)", S.FILE_ROOT, i - 1)
    legacy[entry .. "#key"] = model
    legacy[entry .. ".value(0)#path"] = "year"
    legacy[entry .. ".value(0)#type"] = "number"
    legacy[entry .. ".value(0)#value"] = 1985
end
files[legacyPath] = legacy
switchMission("C:/save2", false, true)
equal(S.getOverrides(key).year, 1999, "confirmed model remains the same in another save")
equal(S.getOverrides(legacyKey).year, 1985, "old save adds previously unconfigured models")
equal(files[legacyPath], legacy, "legacy file is preserved")
switchMission("C:/save3", false, true)
equal(S.getOverrides(legacyKey).year, 1985, "imported settings are shared")
local selectedExport, otherExport = assert(S.export(key)), assert(S.export(otherKey))
equal(S.export(), nil, "export requires a model")
equal(selectedExport, directory .. "exports/vehicleSetupExport.xml", "model export path")
equal(otherExport, directory .. "exports/vehicleSetupExport-2.xml", "exports preserve earlier files")
local exportPrefix = S.FILE_ROOT .. ".model"
equal(files[selectedExport][exportPrefix .. "(0)#key"], key, "selected model export")
equal(files[selectedExport][exportPrefix .. "(0).value(0)#value"], false, "export preserves a false value")
equal(files[selectedExport][exportPrefix .. "(1)#key"], nil, "current model export excludes other models")
equal(files[otherExport][exportPrefix .. "(0)#key"], otherKey, "the second file contains its model")
equal(files[otherExport][exportPrefix .. "(1)#key"], nil, "the second file also excludes other models")
equal(S.handleRequest(vehicle, {}, true), S.RESULTS.OK, "reset an existing shared model")
switchMission("C:/save2", false, true)
equal(S.getOverrides(key), nil, "an older save cannot resurrect explicit resets")
equal(#S.getModelKeys(), 3, "reset models are absent from export and the configured model list")

local personal = files[sharedPath]
switchMission("C:/server1", true, true)
equal(S.getOverrides(legacyKey), nil, "multiplayer starts from its own profile")
equal(S.handleRequest(vehicle, {year = 2002}, true), S.RESULTS.OK, "server admin persists in the server file")
assert(files[sharedPath] == personal and files[directory .. "ads_vehicleSetupServer.xml"] ~= nil)
switchMission("C:/server2", true, true)
equal(S.getOverrides(key).year, 2002, "settings follow the server to a second save")
local serverProfile = files[directory .. "ads_vehicleSetupServer.xml"]
serverProfile[exportPrefix .. "(0).value(0)#value"] = "2003"
equal(S.handleRequest(vehicle, {year = 2004}, true), S.RESULTS.SAVE_FAILED,
    "an external save is not overwritten by an older running mission")
equal(serverProfile[exportPrefix .. "(0).value(0)#value"], "2003", "outside change is preserved")
switchMission("C:/save1", true, false)
equal(S.getOverrides(key), nil, "clients never read the file")
S.applyModelValues(key, {year = 2002})
equal(S.export(key), nil, "ordinary clients cannot export shared settings")
g_currentMission.isMasterUser = true
assert(S.export(key), "an administrator exports the settings received from the server")

-- Stream symmetry of every event kind.
local stream = {}
local function push(value) stream[#stream + 1] = value end
local function pop() return table.remove(stream, 1) end
streamWriteUIntN, streamReadUIntN = function(_, value) push(value) end, function() return pop() end
streamWriteString, streamReadString = streamWriteUIntN, streamReadUIntN
streamWriteBool, streamReadBool = streamWriteUIntN, streamReadUIntN
streamWriteFloat32, streamReadFloat32 = streamWriteUIntN, streamReadUIntN
NetworkUtil = {writeNodeObject = function(_, object) push(object) end, readNodeObject = function() return pop() end}
Class = function() return {} end
InitEventClass = function() end
Event = {new = function() return {} end}
ADS_VehicleSetupEvent = nil
dofile("scripts/events/ADS_VehicleSetupEvent.lua")
local E = ADS_VehicleSetupEvent
setmetatable(E, nil)
local function roundTrip(event)
    stream = {}
    E.writeStream(event, 1)
    local copy = {}
    copy.run = function() end
    E.readStream(setmetatable(copy, {__index = E}), 1, {})
    equal(#stream, 0, "stream fully read")
    return copy
end
local values = {year = 1999, dashboard = "masseyFerguson", ["electrical.nominalVoltage"] = 12,
    speedMeter = "caseIH", lightSymbols = "newHolland",
    ["engine.turbocharger"] = true, ["engine.dieselParticulateFilter"] = true, ["transmission.type"] = "powershift"}
local request = roundTrip(E.newRequest(vehicle, values))
equal(request.kind, E.KINDS.REQUEST, "request kind")
equal(request.vehicle, vehicle, "request vehicle")
equal(request.values.year, 1999, "request number")
equal(request.values.dashboard, "masseyFerguson", "Massey Ferguson dashboard request")
equal(request.values.speedMeter, "caseIH", "Case IH dial request")
equal(request.values.lightSymbols, "newHolland", "New Holland light strip request")
equal(request.values["electrical.nominalVoltage"], 12, "voltage request")
equal(request.values["engine.turbocharger"], true, "request boolean")
equal(request.values["transmission.type"], "powershift", "request string")
local model = roundTrip(E.newModel(key, values))
equal(model.key, key, "model key")
equal(model.values["engine.dieselParticulateFilter"], true, "DPF model broadcast")
equal(model.values.dashboard, "masseyFerguson", "Massey Ferguson dashboard broadcast")
equal(model.values.speedMeter, "caseIH", "Case IH dial broadcast and join")
equal(model.values.lightSymbols, "newHolland", "New Holland light strip broadcast and join")
equal(model.values["electrical.nominalVoltage"], 12, "voltage broadcast and join")
equal(model.values["transmission.type"], "powershift", "model values")
equal(next(roundTrip(E.newModel(key, nil)).values), nil, "empty model clears")
equal(roundTrip(E.newResult(S.RESULTS.ENGINE_RUNNING)).result, S.RESULTS.ENGINE_RUNNING, "result")

-- Dialog: separate hydraulic oil stays greyed out on a shared circuit, shows
-- its effective value and editable choices once switched to separate, and
-- never collapses numeric choices when defaultValue is 0.
Class = function(class) return {__index = class} end
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end}
g_currentModDirectory = ""
dofile("scripts/ADS_Units.lua")
dofile("gui/dialogs/ADS_VehicleSetupDialog.lua")
local D = ADS_VehicleSetupDialog
local function makeCell()
    local attrs = {
        fieldName = {setText = function(s, t) s.text = t end, setTextColor = function(s, r, g, b, a) s.color = {r, g, b, a} end},
        fieldDefault = {setText = function(s, t) s.text = t end},
        fieldValue = {setTexts = function(s, t) s.texts = t end, setState = function(s, i) s.state = i end, setDisabled = function(s, d) s.disabled = d end},
        fieldReset = {setVisible = function(s, v) s.visible = v end},
        fieldResetIcon = {setImageFilename = function() end},
        sourceBadge = {},
        sourceBadgeText = {setText = function(s, t) s.text = t end}
    }
    return {attrs = attrs, getAttribute = function(self, name) return self.attrs[name] end}
end
do
    local setup, row = D.new(), makeCell()
    local state = {path = "year", tab = "general", field = S.FIELDS_BY_PATH.year,
        value = 2000, defaultValue = 2000, source = "default", defaultSource = "default"}
    setup.stored, setup.draft, setup.states, setup.sections = {}, {}, {state}, {{items = {state}}}
    setup.fieldList = {reloadData = function() end}
    setup:populateCellForItemInSection(nil, 1, 1, row)
    local option = row.attrs.fieldValue
    equal(#option.adsChoices, 161, "all years from 1900 through 2060")
    for i, value in ipairs(option.adsChoices) do equal(value, 1899 + i, "consecutive model year") end
    equal(option.adsChoices[option.state], 2000, "fallback selected")
    setup:onClickValue(120, option)
    equal(setup.draft.year, 2019, "choose a precise production year")
    setup:populateCellForItemInSection(nil, 1, 1, row)
    equal(option.adsChoices[option.state - 1], 2018, "one year back after refresh")
    equal(option.adsChoices[option.state + 1], 2020, "one year forward after refresh")
end
do
    local setup = D.new()
    assert(setup:setVehicle(vehicle))
    equal(setup.tabs[2], "dashboard", "dashboard follows General")
    setup.activeTab, setup.adsVsOpen = "dashboard", true
    setup.setupPanel = {absPosition = {0, 0}, absSize = {0.5, 0.5}}
    setup.fieldList = {reloadData = function() end}
    setup:reloadFields()
    local items = setup.sections[1].items
    equal(#items, 4, "only year and three styles above the preview")
    for i, path in ipairs({"year", "dashboard", "speedMeter", "lightSymbols"}) do
        equal(items[i].path, path, "preview row " .. i)
    end
    local updates, shown = 0
    setup.previewHud = {
        setSetupPreview = function(_, _, ...) updates, shown = updates + 1, {...} end,
        drawSetupPreview = function() end,
        deleteSetupPreview = function(self) self.deleted = true end
    }
    D.superClass = function() return {draw = function() end, onClose = function() end} end
    setup.stored, setup.draft = {dashboard = "modern"}, {dashboard = "modern"}
    items[2].value, items[2].baseValue = "modern", "hud"
    setup:onClickValue(1, {adsPath = "year", adsChoices = {2012}})
    setup:onClickValue(1, {adsPath = "speedMeter", adsChoices = {"ivory"}})
    setup:onClickValue(1, {adsPath = "lightSymbols", adsChoices = {"off"}})
    setup:draw()
    setup:draw()
    equal(updates, 1, "unchanged draws reuse the preview")
    equal(shown[1], 2012, "pending year")
    equal(shown[2], true, "draft year is known")
    equal(shown[3], "modern", "stored dashboard")
    equal(shown[4], "ivory", "pending speedometer")
    equal(shown[5], "off", "pending light strip")
    setup:onClickReset({adsPath = "dashboard"})
    setup:draw()
    equal(shown[3], "hud", "reset inherits personal style before Apply")
    setup:onClickDefaults()
    setup:draw()
    equal(shown[1], items[1].value, "defaults restore original year")
    equal(shown[4], items[3].value, "defaults restore original speedometer")
    local preview = setup.previewHud
    setup:onClose()
    equal(preview.deleted, true, "closing releases the preview")
    D.superClass = nil
end
local dialog = D.new()
dialog.stored, dialog.draft = {}, {}
dialog.states = {
    {path = "capabilities.hydraulicsEnabled", tab = "hydraulics", field = S.FIELDS_BY_PATH["capabilities.hydraulicsEnabled"],
        value = true, source = "construction", defaultValue = true, defaultSource = "construction"},
    {path = "hydraulics.sharedTransmissionCircuit", tab = "hydraulics", field = S.FIELDS_BY_PATH["hydraulics.sharedTransmissionCircuit"],
        value = true, source = "estimate", defaultValue = true, defaultSource = "estimate"},
    {path = "fluidCapacities.hydraulicOilLiters", tab = "fluids", field = S.FIELDS_BY_PATH["fluidCapacities.hydraulicOilLiters"],
        value = 0, source = "calculated", defaultValue = 0, defaultSource = "calculated"},
    {path = "hydraulics.frontLiftCapacityKg", tab = "hydraulics", field = S.FIELDS_BY_PATH["hydraulics.frontLiftCapacityKg"],
        value = nil, source = "default", defaultValue = nil, defaultSource = "default"}
}
dialog.sections = {{items = {dialog.states[3], dialog.states[4]}}}
local cell = makeCell()
dialog:populateCellForItemInSection(nil, 1, 1, cell)
equal(cell.attrs.fieldValue.disabled, true, "shared circuit locks separate hydraulic oil")
equal(cell.attrs.fieldName.color[1], 0.42, "locked row name is dimmed grey")
dialog:populateCellForItemInSection(nil, 1, 2, cell)
equal(cell.attrs.fieldValue.disabled, true, "nil capacity field is locked")
equal(cell.attrs.fieldValue.texts[1], "-", "locked nil field renders dash")

-- Switching to separate circuit in draft unlocks hydraulic oil with valid >0 choices.
dialog.draft["hydraulics.sharedTransmissionCircuit"] = false
dialog:populateCellForItemInSection(nil, 1, 1, cell)
equal(cell.attrs.fieldValue.disabled, false, "separate circuit draft unlocks hydraulic oil")
assert(#cell.attrs.fieldValue.adsChoices > 5, "0 default still offers positive hydraulic oil choices")

-- After Apply, effective calculated value (45 l) is shown instead of 0 default.
dialog.draft = {["hydraulics.sharedTransmissionCircuit"] = false}
dialog.stored = {["hydraulics.sharedTransmissionCircuit"] = false}
dialog.states[2].value, dialog.states[2].source = false, "player"
dialog.states[3].value, dialog.states[3].source = 45, "calculated"
dialog:populateCellForItemInSection(nil, 1, 1, cell)
equal(cell.attrs.fieldValue.disabled, false, "applied separate circuit keeps hydraulic oil editable")
equal(cell.attrs.fieldValue.adsChoices[cell.attrs.fieldValue.state], 45, "dialog shows effective calculated hydraulic oil")

-- The export button uses the applied server values even with a pending draft.
local feedback
InfoDialog = {show = function(message) feedback = message end}
g_i18n = {
    hasText = function() return true end,
    getText = function(_, textKey)
        if textKey == "ads_pointEditor_exportDone" then return "%s" end
        return textKey
    end
}
-- Zero is a valid capacity on implements. Exercise both directions through
-- the same row refresh that rebuilds the choices after each click.
do
    local units = ADS_Config.HUD.UNIT_SYSTEM
    ADS_Config.HUD.UNIT_SYSTEM = 2
    for path, field in pairs(S.FIELDS_BY_PATH) do
        if field.kind == "number" and field.minimum == 0 then
            local setup, row = D.new(), makeCell()
            local state = {path = path, tab = field.tab, field = field,
                value = 0, defaultValue = 0, source = "game", defaultSource = "game"}
            setup.stored, setup.draft, setup.states, setup.sections = {}, {}, {state}, {{items = {state}}}
            setup.fieldList = {reloadData = function() setup:populateCellForItemInSection(nil, 1, 1, row) end}
            setup:refreshRows()
            local option = row.attrs.fieldValue
            equal(option.disabled, false, path .. " editable at zero")
            setup:onClickValue(option.state + 1, option)
            equal(setup.draft[path], field.step, path .. " first positive step")
            equal(option.adsChoices[option.state + 1], 2 * field.step, path .. " next step after refresh")
            setup:onClickValue(option.state - 1, option)
            equal(setup.draft[path], nil, path .. " returning to zero clears the override")

            state.value, state.defaultValue = 10, 10
            setup:refreshRows()
            equal(option.adsChoices[1], 0, path .. " zero available with positive default")
            setup:onClickValue(1, option)
            equal(setup.draft[path], 0, path .. " explicit zero override")
            equal(option.adsChoices[option.state + 1], field.step, path .. " can raise zero override")
        end
    end
    ADS_Config.HUD.UNIT_SYSTEM = units
end
do
    local setup, row = D.new(), makeCell()
    setup.stored, setup.draft = {dashboard = "ivory"}, {dashboard = "ivory"}
    setup.states, setup.sections = {dashboardState}, {{items = {dashboardState}}}
    setup.fieldList = {reloadData = function() end}
    setup:populateCellForItemInSection(nil, 1, 1, row)
    local option = row.attrs.fieldValue
    equal(#option.texts, 24, "inherit, automatic, twelve era styles and ten branded dashboards")
    equal(option.state, 3, "current model style")
    equal(option.texts[1], "ads_vs_dashboard_hud", "inherit local HUD")
    setup:onClickValue(2, option)
    equal(setup.draft.dashboard, "auto", "explicit automatic selection")
    setup:onClickValue(#option.texts - 5, option)
    equal(setup.draft.dashboard, "newHolland", "explicit New Holland dashboard")
    setup:onClickValue(#option.texts - 4, option)
    equal(setup.draft.dashboard, "masseyFerguson", "explicit Massey Ferguson dashboard")
    setup:onClickValue(#option.texts - 3, option)
    equal(setup.draft.dashboard, "valtra", "explicit Valtra dashboard")
    setup:onClickValue(#option.texts - 2, option)
    equal(setup.draft.dashboard, "deutzFahr", "explicit Deutz-Fahr dashboard")
    setup:onClickValue(#option.texts - 1, option)
    equal(setup.draft.dashboard, "kubota", "explicit Kubota dashboard")
    setup:onClickValue(#option.texts, option)
    equal(option.texts[#option.texts], "ads_dash_jcb", "JCB dashboard label")
    equal(setup.draft.dashboard, "jcb", "explicit JCB dashboard")
    setup:onClickValue(1, option)
    equal(setup.draft.dashboard, nil, "inherit removes model override")
    for _, sample in ipairs({
        {speedState, 25, "framed", "vanilla", "ads_hudSpeedMeter_vanilla", "ads_hudSpeedStyle_framed 16–20"},
        {lightState, 24, "amber", "off", "ads_hudShowLightSymbols_off", "ads_hudLightStyle_amber 00–05"}
    }) do
        local state = sample[1]
        setup.stored, setup.draft = {[state.path] = sample[3]}, {[state.path] = sample[3]}
        setup.states, setup.sections = {state}, {{items = {state}}}
        setup:populateCellForItemInSection(nil, 1, 1, row)
        equal(#option.texts, sample[2], "model options including HUD inheritance")
        equal(option.texts[option.state], sample[6], "named period matches HUD settings")
        equal(option.texts[1], "ads_vs_dashboard_hud", "use HUD first")
        equal(option.texts[2], sample[5], "stock or off second")
        equal(option.texts[3], "ads_dash_auto", "automatic third")
        setup:onClickValue(2, option)
        equal(setup.draft[state.path], sample[4], "explicit stock or off")
        setup:onClickValue(3, option)
        equal(setup.draft[state.path], "auto", "force model year")
        setup:onClickValue(#option.texts - 5, option)
        equal(setup.draft[state.path], "newHolland", "explicit New Holland style")
        setup:onClickValue(#option.texts - 4, option)
        equal(setup.draft[state.path], "masseyFerguson", "explicit Massey Ferguson style")
        setup:onClickValue(#option.texts - 3, option)
        equal(setup.draft[state.path], "valtra", "explicit Valtra style")
        setup:onClickValue(#option.texts - 2, option)
        equal(setup.draft[state.path], "deutzFahr", "explicit Deutz-Fahr style")
        setup:onClickValue(#option.texts - 1, option)
        equal(setup.draft[state.path], "kubota", "explicit Kubota style")
        setup:onClickValue(#option.texts, option)
        equal(option.texts[#option.texts], "ads_dash_jcb", "JCB style label")
        equal(setup.draft[state.path], "jcb", "explicit JCB style")
        setup:onClickValue(1, option)
        equal(setup.draft[state.path], nil, "clear model choice")
    end
end
dialog.modelKey, dialog.draft.year = key, 2012
dialog:onClickExport()
equal(files[feedback][exportPrefix .. "(0).value(0)#value"], "2002", "export uses the applied value")
equal(dialog.draft.year, 2012, "export leaves the pending edit available")
dialog.modelKey = otherKey
dialog:onClickExport()
equal(feedback, "ads_vs_exportEmpty", "an unconfigured model gives feedback even when another model has settings")

-- Uncatalogued trucks derive the voltage from the battery size until overridden.
do
    switchMission("C:/save_voltage", false, true, true)
    local path, battery = "electrical.nominalVoltage", "consumableGrades.battery"
    local function truck()
        local v = makeVehicle({configFileName = "C:/Mods/FS25_Road/tractor.xml", type = {name = "truck"}})
        table.insert(g_currentMission.vehicleSystem.vehicles, v)
        return v
    end
    local first, second = truck(), truck()
    local setup, row = D.new(), makeCell()
    setup.fieldList = {reloadData = function() end}
    local function show(fieldPath)
        local state = assert(stateByPath(setup.states, fieldPath))
        setup.sections = {{items = {state}}}
        setup:populateCellForItemInSection(nil, 1, 1, row)
        return row.attrs.fieldValue
    end
    assert(setup:setVehicle(first))
    equal(setup.modelKey, "fs25_road:tractor.xml", "mod truck key")
    equal(stateByPath(setup.states, path).tab, "electrical", "voltage on Electrical tab")
    local option = show(path)
    equal(#option.texts, 2, "two voltage choices")
    equal(option.texts[1], "ads_vs_value_12", "localized 12 V")
    equal(option.texts[2], "ads_vs_value_24", "localized 24 V")
    equal(option.state, 2, "large battery defaults to 24 V")
    setup:onClickValue(1, option)
    equal(S.handleRequest(first, setup.draft, true), S.RESULTS.OK, "apply 12 V")
    for _, v in ipairs({first, second}) do
        equal(ADS_Electrical.toDisplayVoltage(v, 12.6), 12.6, "every truck of the model switches to 12 V")
        equal(spec(v).batteryCapacityAh, 225, "voltage leaves large battery capacity intact")
    end
    assert(setup:setVehicle(first))
    equal(show(path).state, 1, "saved voltage selected")
    setup:onClickReset({adsPath = path})
    equal(show(path).state, 2, "reset previews battery-based voltage")
    setup:onClickValue(2, show(battery))
    equal(show(path).state, 1, "pending medium battery previews 12 V")
    setup:onClickValue(2, show(path))
    equal(setup.draft[path], 24, "can override the new battery's 12 V default in the same edit")
    equal(S.handleRequest(first, setup.draft, true), S.RESULTS.OK, "apply both fields")
    equal(ADS_Electrical.toDisplayVoltage(second, 12.6), 25.2, "24 V with medium battery")
    equal(S.handleRequest(first, {[path] = S.RESET_VALUE}, true, true), S.RESULTS.OK, "reset voltage only")
    equal(ADS_Electrical.toDisplayVoltage(second, 12.6), 12.6, "reset follows the saved medium battery")
    equal(S.handleRequest(first, {}, true), S.RESULTS.OK, "reset mod truck")
end

-- Coupled boolean overrides: lowering year flips estimated powerSteering to false
-- while defaultValue stays true; toggling to Yes, resetting, and overwriting
-- a stored false must all use the per-field baseline instead of state.defaultValue.
do
    switchMission("C:/save_ps", false, true, true)
    isServerMission = true
    local psVehicle = makeVehicle()
    g_currentMission.vehicleSystem.vehicles[1] = psVehicle
    local psDialog = D.new()
    psDialog.fieldList = {reloadData = function() end}
    local psCell = makeCell()
    local function findDialogState(targetDialog, targetPath)
        return stateByPath(targetDialog.states, targetPath)
    end
    local function populatePath(targetDialog, targetCell, targetPath)
        local st = assert(findDialogState(targetDialog, targetPath), "missing state " .. targetPath)
        targetDialog.sections = {{items = {st}}}
        targetDialog:populateCellForItemInSection(nil, 1, 1, targetCell)
        return st
    end

    equal(S.handleRequest(psVehicle, {year = 1960}, true), S.RESULTS.OK, "set pre-1965 year")
    equal(ADS_Hydraulic.resolvePump(psVehicle).powerSteering, false, "1960 year disables power steering by estimate")
    assert(psDialog:setVehicle(psVehicle), "open dialog for 1960 vehicle")
    local psState = populatePath(psDialog, psCell, "hydraulics.powerSteering")
    equal(psState.defaultValue, true, "defaultValue remains true without overrides")
    equal(psState.value, false, "effective value is false under year=1960")
    equal(psState.baseValue, false, "per-field baseline reflects year=1960")
    equal(psCell.attrs.fieldDefault.text, "ads_vs_value_true", "Default column shows Yes")
    equal(psCell.attrs.fieldValue.adsChoices[psCell.attrs.fieldValue.state], false, "selector starts at No")

    psDialog:onClickValue(2, psCell.attrs.fieldValue)
    equal(psDialog.draft["hydraulics.powerSteering"], true, "selecting Yes records true in draft")
    populatePath(psDialog, psCell, "hydraulics.powerSteering")
    equal(psCell.attrs.fieldValue.adsChoices[psCell.attrs.fieldValue.state], true, "selector stays on Yes")
    equal(psCell.attrs.sourceBadgeText.text, "ads_vs_source_pending", "unsaved Yes shows pending badge")

    equal(S.handleRequest(psVehicle, psDialog.draft, true), S.RESULTS.OK, "apply Yes override")
    equal(ADS_Hydraulic.resolvePump(psVehicle).powerSteering, true, "effective powerSteering becomes true")
    equal(S.getOverrides(key)["hydraulics.powerSteering"], true, "powerSteering=true is stored")

    -- Reset and switching back to No under {year=1960, powerSteering=true}:
    assert(psDialog:setVehicle(psVehicle), "refresh dialog with both overrides")
    psState = populatePath(psDialog, psCell, "hydraulics.powerSteering")
    equal(psState.baseValue, false, "baseline under year=1960 stays false")
    psDialog:onClickReset({adsPath = "hydraulics.powerSteering"})
    equal(psDialog.draft["hydraulics.powerSteering"], nil, "reset clears powerSteering draft")
    populatePath(psDialog, psCell, "hydraulics.powerSteering")
    equal(psCell.attrs.fieldValue.adsChoices[psCell.attrs.fieldValue.state], false, "reset previews baseline No")
    equal(psCell.attrs.sourceBadgeText.text, "ads_vs_source_pending", "reset previews pending removal")

    psDialog.draft["hydraulics.powerSteering"] = true
    psDialog:onClickValue(1, psCell.attrs.fieldValue)
    equal(psDialog.draft["hydraulics.powerSteering"], nil, "selecting No clears redundant override")
    equal(S.handleRequest(psVehicle, psDialog.draft, true), S.RESULTS.OK, "apply removal")
    equal(S.getOverrides(key)["hydraulics.powerSteering"], nil, "redundant override removed")
    local pumpAfterReset = ADS_Hydraulic.resolvePump(psVehicle)
    equal(pumpAfterReset.powerSteering, false, "effective value returns to false")
    equal(pumpAfterReset.sources.powerSteering, "estimate", "source returns to estimate")

    -- Stored {year=1960, powerSteering=false} -> switching to Yes must persist true on first Apply:
    equal(S.handleRequest(psVehicle, {year = 1960, ["hydraulics.powerSteering"] = false}, true),
        S.RESULTS.OK, "store explicit false with year=1960")
    assert(psDialog:setVehicle(psVehicle), "open dialog with explicit false")
    psState = populatePath(psDialog, psCell, "hydraulics.powerSteering")
    equal(psState.baseValue, false, "baseline under year=1960 is false")
    equal(psState.defaultValue, true, "defaultValue remains true")
    psDialog:onClickValue(2, psCell.attrs.fieldValue)
    equal(psDialog.draft["hydraulics.powerSteering"], true, "switching stored false to Yes sets draft=true")
    equal(S.handleRequest(psVehicle, psDialog.draft, true), S.RESULTS.OK, "first Apply succeeds")
    equal(ADS_Hydraulic.resolvePump(psVehicle).powerSteering, true, "powerSteering is true after first Apply")
    equal(S.getOverrides(key)["hydraulics.powerSteering"], true, "powerSteering=true stored on first Apply")

    -- Synthetic state without hasBaseValue must still avoid the Lua and/or trap for false:
    local synthDialog = D.new()
    synthDialog.fieldList = {reloadData = function() end}
    synthDialog.stored, synthDialog.draft = {}, {}
    synthDialog.states = {
        {path = "hydraulics.powerSteering", tab = "hydraulics", field = S.FIELDS_BY_PATH["hydraulics.powerSteering"],
            value = false, source = "estimate", defaultValue = true, defaultSource = "estimate"}
    }
    synthDialog:onClickValue(2, {adsPath = "hydraulics.powerSteering", adsChoices = {false, true}})
    equal(synthDialog.draft["hydraulics.powerSteering"], true, "synthetic false->true click is not dropped")
end

do
    switchMission("C:/save_cold_start", false, true, true)
    isServerMission = true
    local diesel = makeVehicle({spec_motorized = {consumers = {{fillType = FillType.DIESEL}}}})
    g_currentMission.vehicleSystem.vehicles[1] = diesel
    local heaterPath, glowPath = "components.intakeAirHeater", "components.glowPlugSet"
    local setup = D.new()
    setup.fieldList = {reloadData = function() end}
    assert(setup:setVehicle(diesel), "open diesel vehicle setup")
    local dpf = "engine.dieselParticulateFilter"
    local row = makeCell()
    setup.sections = {{items = {stateByPath(setup.states, dpf)}}}
    setup:populateCellForItemInSection(nil, 1, 1, row)
    equal(row.attrs.fieldValue.disabled, false, "DPF editable for a diesel")
    setup.draft["engine.fuelType"] = "petrol"
    setup:populateCellForItemInSection(nil, 1, 1, row)
    equal(row.attrs.fieldValue.disabled, true, "switching to petrol locks DPF before applying")
    setup.draft["engine.fuelType"] = nil
    setup:populateCellForItemInSection(nil, 1, 1, row)
    setup:onClickValue(2, row.attrs.fieldValue)
    equal(S.handleRequest(diesel, setup.draft, true), S.RESULTS.OK, "apply DPF in vehicle setup")
    equal(P.getHasDieselParticulateFilter(diesel), true, "engine reads fitted DPF")
    assert(setup:setVehicle(diesel))
    setup:onClickReset({adsPath = dpf})
    equal(S.handleRequest(diesel, setup.draft, true), S.RESULTS.OK, "clear DPF override")
    equal(P.getHasDieselParticulateFilter(diesel), false, "restore default filtration")
    assert(setup:setVehicle(diesel))
    local heaterState = stateByPath(setup.states, heaterPath)
    local glowState = stateByPath(setup.states, glowPath)
    equal(heaterState.value, false, "intake heater is initially absent")
    equal(glowState.value, true, "glow plugs are the default diesel hardware")
    local optionCell = makeCell()
    setup.sections = {{items = {heaterState}}}
    setup:populateCellForItemInSection(nil, 1, 1, optionCell)
    setup:onClickValue(2, optionCell.attrs.fieldValue)
    equal(setup.draft[heaterPath], true, "choose Yes on the intake heater row")
    equal(S.handleRequest(diesel, setup.draft, true), S.RESULTS.OK, "apply heater override from setup")
    assert(setup:setVehicle(diesel), "read setup after installing intake heat")
    equal(stateByPath(setup.states, heaterPath).value, true, "setup reports the installed heater")
    equal(stateByPath(setup.states, glowPath).value, false, "setup reports that plugs were displaced")
    setup:onClickReset({adsPath = heaterPath})
    equal(S.handleRequest(diesel, setup.draft, true), S.RESULTS.OK, "remove heater override from setup")
    assert(setup:setVehicle(diesel), "read setup after removing heater override")
    equal(stateByPath(setup.states, heaterPath).value, false, "reset removes the player heater")
    equal(stateByPath(setup.states, glowPath).value, true, "reset restores default glow plugs")

    local failure = ADS_VehiclePerformance.ConditionRegistry.INTAKE_AIR_HEATER_FAILURE
    equal(failure.componentId, "intakeAirHeater", "heater failure is associated with its component")
    equal(failure.effects[1].id, "GLOW_PLUG_HEAT_LOSS", "heater failure shares starting heat loss")
    equal(failure.effects[2].id, "GLOW_PLUG_DURATION_MODIFIER", "heater failure shares duration penalty")

    local unknown = makeVehicle({configFileName = "C:/Mods/FS25_FuelTest/tractor.xml"})
    local unknownKey = P.getCatalogKey(unknown)
    equal(stateByPath(S.getFieldStates(unknown), heaterPath), nil, "unknown fuel has no heater control")
    S.applyModelValues(unknownKey, {["engine.fuelType"] = "diesel"})
    local corrected = S.getFieldStates(unknown)
    equal(stateByPath(corrected, glowPath).defaultValue, false, "uncorrected model has no default plugs")
    equal(stateByPath(corrected, glowPath).value, true, "corrected diesel uses the default plugs")
    equal(stateByPath(corrected, heaterPath).value, false, "corrected diesel can select intake heating")
    S.applyModelValues(unknownKey, {["engine.fuelType"] = "diesel", [heaterPath] = true})
    equal(stateByPath(S.getFieldStates(unknown), heaterPath).value, true, "heater follows the corrected fuel")
    S.applyModelValues(unknownKey, {["engine.fuelType"] = "petrol"})
    equal(stateByPath(S.getFieldStates(unknown), heaterPath), nil, "petrol hides the heater again")
end

-- A model loaded without the processor has no grease state for it. Restoring
-- defaults must make the next parked tick safe, including on the server.
do
    switchMission("C:/harvest", true, true, true)
    local C = ADS_Consumables
    local drive, processor, outlet = unpack(C.HARVEST_LUBRICATION_KEYS)
    local combine = makeVehicle({
        configFileName = "data/vehicles/test/harvester.xml", isServer = true,
        type = {name = "combineDrivable"}, spec_combine = {fillUnitIndex = 1, isBufferCombine = false},
        spec_dischargeable = {dischargeNodes = {{fillUnitIndex = 1}}}, spec_pipe = {dischargeNodeIndex = 1}
    })
    local model = P.getCatalogKey(combine)
    items[combine.configFileName].categoryName = "harvesters"
    g_currentMission.vehicleSystem.vehicles = {combine}
    local disabled = {["components.threshingSeparationUnit"] = false}
    S.applyModelValues(model, disabled)
    ADS_Main.vehicles[combine.uniqueId] = combine
    ADS_Components.initializeState(combine)
    ADS_Components.finalizeLoadedState(combine)
    C.initializeState(combine)
    C.finalizeLoadedState(combine)
    ADS_VehicleState.initializeState(combine)
    local s = spec(combine)
    local points = s.consumables
    equal(points[processor], nil, "no processor grease at load")
    local retained = assert(points[drive])
    retained.level, retained.lastReplacementOperatingHours = 0, 17.25
    retained.greaseShares.PREMIUM, retained.greaseShares.ORIGINAL = 0.7, 0.3
    points[outlet].level = 0.35
    local flags = 0
    s.adsDirtyFlag_consumables = 2
    function combine:raiseDirtyFlags(flag)
        if flag == 2 then flags = flags + 1 end
    end
    C.initializeSyncState(combine)
    S.applyModelValues(model, {})
    assert(s.components.threshingSeparationUnit)
    C.updateWorkUnitLubrication(combine, 0.01, {isUnderRoof = true, parkedMonths = 0})
    equal(points[processor].level, 1, "restored processor starts full")
    equal(points[processor].greaseShares.PREMIUM, 1, "restored processor uses the recommended grease")
    equal(flags, 1, "restoring a point replicates the change once")
    S.applyModelValues(model, {year = 2000})
    equal(flags, 1, "other model edits do not resend consumables")
    S.applyModelValues(model, disabled)
    equal(points[processor], nil, "disabled processor leaves the stream and save state")
    equal(flags, 2, "removal replicates once")
    equal(points[drive], retained, "existing drive state retained")
    equal(retained.level, 0, "empty point stays empty")
    equal(retained.greaseShares.ORIGINAL, 0.3, "mixture preserved")
    equal(retained.lastReplacementOperatingHours, 17.25, "service history preserved")
    equal(points[outlet].level, 0.35, "auger level preserved")
end

-- A drain override belongs to the model, including an explicit plug that
-- happens to match the selected machine's current factory method.
do
    local oilPath = "servicePoints.motorOilHose"
    local coolantPath = "servicePoints.coolantHose"
    local circuitPath = "hydraulics.sharedTransmissionCircuit"
    switchMission("C:/drainSetup", false, true, true)
    g_currentMission.vehicleSystem.vehicles = {vehicle, server, other}
    S.applyModelValues(key, {})
    ADS_ServicePoints = {getDrainOffset = function(_, fluid)
        if fluid == "motorOil" then return {0, 0, 0} end
    end}

    local setup = D.new()
    setup.fieldList = {reloadData = function() end}
    setup.activeTab = "fluids"
    equal(setup:setVehicle(vehicle), true, "open vehicle's fluid settings")
    setup:reloadFields()
    local drainSection = setup.sections[2]
    equal(drainSection.title, "ads_vs_section_drain_methods", "drains have their own section")
    equal(setup:getTitleForSectionHeader(nil, 1), "ads_vs_section_parameters", "several sections have headings")
    setup.activeTab = "general"
    setup:reloadFields()
    equal(setup:getTitleForSectionHeader(nil, 1), nil, "parameters alone need no heading")
    setup.activeTab = "fluids"
    setup:reloadFields()
    drainSection = setup.sections[2]
    equal(#drainSection.items, 1, "only supported drain points are listed")
    equal(drainSection.items[1].path, oilPath, "engine oil point")
    local cell = makeCell()
    setup:populateCellForItemInSection(nil, 2, 1, cell)
    local option = cell.attrs.fieldValue
    equal(option.state, 1, "no override selects Default")
    equal(cell.attrs.fieldDefault.text, "ads_vs_drain_plug", "default column shows factory plug")
    equal(option.texts[2], "ads_vs_drain_plug", "plug choice")
    equal(option.texts[3], "ads_vs_drain_hose", "hose choice")
    setup:onClickValue(2, option)
    equal(setup.draft[oilPath], false, "an explicit plug is distinct from Default")
    equal(S.handleRequest(vehicle, setup.draft, true), S.RESULTS.OK, "save explicit plug")
    local saved = roundTrip(E.newModel(key, S.getOverrides(key)))
    equal(saved.values[oilPath], false, "explicit plug survives network serialization")
    switchMission("C:/drainSetupReloaded", false, true, true)
    g_currentMission.vehicleSystem.vehicles = {vehicle, server, other}
    equal(S.getOverrides(key)[oilPath], false, "explicit plug survives storage reload")

    local activeFluid, detachedFluid
    ADS_FieldDrain = {isActive = function(target, fluid, includePending)
        return target == server and fluid == activeFluid and includePending == true
    end}
    ADS_DrainHose = {isDetachedOrPending = function(target, fluid)
        return target == server and fluid == detachedFluid
    end}
    activeFluid = "motorOil"
    equal(S.handleRequest(vehicle, {[oilPath] = true}, true), S.RESULTS.DRAIN_IN_USE,
        "active or opening plug on another machine of the model blocks change")
    equal(S.getOverrides(key)[oilPath], false, "refusal leaves the stored method")
    equal(S.handleRequest(vehicle, {[oilPath] = false, [coolantPath] = true}, true), S.RESULTS.OK,
        "a drain in progress does not block changes to another fluid")
    activeFluid = "transmissionHydraulicOil"
    equal(S.handleRequest(vehicle, {[oilPath] = false, [coolantPath] = true, [circuitPath] = false}, true),
        S.RESULTS.DRAIN_IN_USE, "changing circuit cannot invalidate an active drain")
    activeFluid = nil
    equal(S.handleRequest(vehicle, {[oilPath] = true}, true), S.RESULTS.OK, "apply after closing the plug")
    equal(P.getHasDrainHose(server, "motorOil"), true, "other machine resolves the hose after apply")
    setup:setVehicle(server)
    setup:reloadFields()
    setup:populateCellForItemInSection(nil, 2, 1, cell)
    equal(option.state, 3, "applied hose remains selected")
    setup:onClickValue(1, option)
    equal(setup.draft[oilPath], nil, "Default clears the override")
    detachedFluid = "motorOil"
    equal(S.handleRequest(vehicle, setup.draft, true), S.RESULTS.DRAIN_IN_USE, "detached hose blocks model reset")
    detachedFluid = nil
    equal(S.handleRequest(vehicle, setup.draft, true), S.RESULTS.OK, "reset after returning the hose")
    equal(P.getHasDrainHose(server, "motorOil"), false, "factory method restored")
end

-- Two windows start with the same model. Keep their drafts open across a
-- competing write and pass remote edits through the real request codec.
do
    local turbo, pump = "engine.turbocharger", "hydraulics.pumpFlowLpm"
    local file = directory .. "ads_vehicleSetupServer.xml"
    local sent, reply, snapshots = nil, nil, {}
    local client = {getIsServer = function() return false end, admin = true,
        sendEvent = function(_, event) reply = roundTrip(event).result end}
    local function loadServer()
        switchMission("C:/concurrent", true, true, true)
        g_currentMission.vehicleSystem.vehicles = {vehicle, other}
        g_currentMission.userManager = {
            getUserIdByConnection = function() return 1 end,
            getUserByUserId = function() return {getIsMasterUser = function() return client.admin end} end
        }
    end
    loadServer()
    g_server = {broadcastEvent = function(_, event) snapshots[#snapshots + 1] = roundTrip(event) end}
    g_client = {getServerConnection = function()
        return {sendEvent = function(_, event) assert(sent == nil); sent = roundTrip(event) end}
    end}
    local function open(machine)
        local window = D.new()
        window.fieldList = {reloadData = function() end}
        assert(window:setVehicle(machine))
        return window
    end
    local function remoteRequest(action)
        local serverCheck = g_currentMission.getIsServer
        g_currentMission.getIsServer = function() return false end
        sent = nil
        action()
        g_currentMission.getIsServer = serverCheck
        return sent
    end
    local function accept(packet, expected)
        reply = nil
        E.run(packet, client)
        equal(reply, expected or S.RESULTS.OK, "server reply")
    end
    local function remote(window)
        local packet = remoteRequest(function() window:onClickApply() end)
        equal(packet.kind, E.KINDS.EDIT, "editor sends changes")
        accept(packet)
    end
    local function host(window) window:onClickApply() end
    for _, order in ipairs({{host, remote}, {remote, host}, {remote, remote}}) do
        equal(S.handleRequest(vehicle, {[pump] = 100}, true), S.RESULTS.OK, "seed model")
        local a, b = open(vehicle), open(other)
        a.draft.year, b.draft[turbo] = 2001, false
        local before = #snapshots
        order[1](a)
        order[2](b)
        equal(sent.values[pump], nil, "unchanged override is never requested")
        equal(#snapshots, before + 2, "one full broadcast for each edit")
        local final = snapshots[#snapshots]
        equal(final.kind, E.KINDS.MODEL, "broadcast kind")
        equal(final.values.year, 2001, "other administrator's year survives")
        equal(final.values[turbo], false, "false remains an explicit edit")
        equal(final.values[pump], 100, "broadcast retains unedited fields")
        equal(spec(other).year, 2001, "another machine of this model follows")
    end
    loadServer()
    equal(S.getOverrides(key).year, 2001, "merged year persists")
    equal(S.getOverrides(key)[turbo], false, "merged boolean persists")
    local joined
    S.synchronize({sendEvent = function(_, event) if event.key == key then joined = roundTrip(event) end end})
    equal(joined.values.year, 2001, "late join gets full model")
    equal(joined.values[turbo], false, "late join gets both edits")

    -- Both requests are in flight. A clear only affects its own path.
    local a, b = open(vehicle), open(other)
    a:onClickReset({adsPath = "year"})
    b.draft[pump], b.draft["transmission.type"] = 120, "powershift"
    local clear = remoteRequest(function() a:onClickApply() end)
    local change = remoteRequest(function() b:onClickApply() end)
    equal(clear.values.year, S.RESET_VALUE, "reset marker survives the network")
    equal(clear.values[turbo], nil, "unchanged false is omitted")
    accept(change)
    accept(clear)
    equal(S.getOverrides(key).year, nil, "only the selected override is removed")
    equal(S.getOverrides(key)[pump], 120, "parallel numeric edit survives")
    equal(S.getOverrides(key)["transmission.type"], "powershift", "parallel string edit survives")

    a, b = open(vehicle), open(other)
    a.draft.year, b.draft.year = 1995, 1998
    local delayed = remoteRequest(function() a:onClickApply() end)
    host(b)
    accept(delayed)
    equal(S.getOverrides(key).year, 1995, "last accepted edit wins on the same path")
    a = open(vehicle)
    local count = #snapshots
    equal(remoteRequest(function() a:onClickApply() end), nil, "unchanged Apply sends nothing")
    host(a)
    equal(#snapshots, count, "unchanged host draft does not broadcast")

    -- Validation and failed writes must not mutate the live model.
    client.admin = false
    accept(clear, S.RESULTS.NO_ACCESS)
    client.admin = true
    accept(roundTrip(E.newRequest(vehicle, {year = S.RESET_VALUE, bogus = true}, true)), S.RESULTS.INVALID_VALUE)
    accept(roundTrip(E.newRequest(vehicle, {bogus = S.RESET_VALUE}, true)), S.RESULTS.INVALID_VALUE)
    failedSave = file
    accept(clear, S.RESULTS.SAVE_FAILED)
    equal(S.getOverrides(key).year, 1995, "rejected clear is atomic")
    equal(#snapshots, count, "rejected changes do not broadcast")

    -- Defaults removes every original override, including false, while a
    -- field added by another admin after the window opened is preserved.
    a = open(vehicle)
    a:onClickDefaults()
    equal(S.requestValue(other, "hydraulics.powerSteering", false), S.RESULTS.OK, "concurrent new field")
    remote(a)
    equal(sent.values[turbo], S.RESET_VALUE, "clear an explicit false")
    equal(S.getOverrides(key).year, nil, "defaults clears the original year")
    equal(S.getOverrides(key)[pump], nil, "defaults clears the original pump")
    equal(S.getOverrides(key)["hydraulics.powerSteering"], false, "defaults preserves new override")
    local console = remoteRequest(function() S.requestValue(vehicle, "hydraulics.powerSteering", nil) end)
    equal(console.kind, E.KINDS.EDIT, "console set/clear also targets a single field")
    accept(console)
    equal(next(snapshots[#snapshots].values), nil, "last clear broadcasts an empty model")
    loadServer()
    equal(S.getOverrides(key), nil, "reset survives reload")

    -- Choosing the rounded representation again must not undo a competing
    -- change. The construction also has to resolve the merged year and steering.
    local rounded = ADS_Utils.toFloat32(0.30)
    equal(S.requestValue(vehicle, "reliability", rounded), S.RESULTS.OK, "Float32 starting value")
    a, b = open(vehicle), open(other)
    local option = {adsPath = "reliability", adsChoices = {0.50, 0.30}}
    a:onClickValue(1, option)
    equal(a.draft.reliability, 0.50, "edit numeric option")
    a:onClickValue(2, option)
    equal(a.draft.reliability, rounded, "reverted edit uses the original precision")
    b.draft.reliability, b.draft.year = 0.75, 1960
    host(b)
    a.draft["hydraulics.powerSteering"] = true
    remote(a)
    equal(sent.values.reliability, nil, "reverted field absent from packet")
    equal(S.getOverrides(key).reliability, 0.75, "parallel value remains")
    equal(spec(vehicle).year, 1960, "parallel year remains")
    equal(ADS_Hydraulic.resolvePump(other).powerSteering, true, "explicit steering overrides year estimate")
    a = open(vehicle)
    a:onClickReset({adsPath = "hydraulics.powerSteering"})
    host(a)
    equal(ADS_Hydraulic.resolvePump(other).powerSteering, false, "clear uses the merged year's estimate")

    -- Check the drain interlock against the merged model, not the sparse request.
    local oilPath = "servicePoints.motorOilHose"
    a = open(vehicle)
    equal(S.requestValue(other, oilPath, true), S.RESULTS.OK, "add hose while draft is open")
    ADS_FieldDrain = {isActive = function(target, fluid) return target == other and fluid == "motorOil" end}
    a.draft.year = 2000
    remote(a)
    equal(S.getOverrides(key)[oilPath], true, "unrelated edit retains active hose")
    local packet = remoteRequest(function() S.requestValue(vehicle, oilPath, nil) end)
    accept(packet, S.RESULTS.DRAIN_IN_USE)
    equal(S.getOverrides(key)[oilPath], true, "active hose reset rejected")
    ADS_FieldDrain = nil
    local reset = remoteRequest(function() S.requestModelValues(vehicle, {}) end)
    equal(reset.kind, E.KINDS.REQUEST, "explicit console reset remains a full replacement")
    accept(reset)
    equal(S.getOverrides(key), nil, "console reset clears every override")
end

print("ADS_VehicleSetupTest: PASS (" .. checks .. " checks)")
