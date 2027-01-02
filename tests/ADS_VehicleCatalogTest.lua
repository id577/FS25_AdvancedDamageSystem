-- Construction catalog precedence, identity, hydraulic working pressures, hardware constraints and lifecycle.
-- Run: python tests/run_tests.py ADS_VehicleCatalogTest.lua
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
g_currentMission = {time = 0}
FillType = {ELECTRICCHARGE = 777, DIESEL = 1, METHANE = 2, DEF = 3, PETROL = 4, GASOLINE = 5}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local M = ADS_VehicleProfile
local items = {}
g_storeManager = {getItemByXMLFilename = function(_, filename) return items[filename] end}
local key = "basegame:data/vehicles/test/fixture.xml"
local function makeVehicle(extra, storeItem)
    local motor = {peakMotorPower = 180 / 1.36, forwardGears = {{ratio = 1}}}
    local vehicle = {
        configFileName = "data/vehicles/test/fixture.xml", configurations = {motor = 1, design = 1},
        type = {name = "tractor"}, spec_AdvancedDamageSystem = {},
        spec_motorized = {}, spec_wheels = {wheels = {{}}},
        spec_attacherJoints = {attacherJoints = {{jointType = 1}}},
        getMotor = function() return motor end,
        getName = function() return "Catalog fixture" end,
        getFullName = function() return "Catalog fixture" end,
        getBrand = function() return 1 end,
        getTotalMass = function() return 8 end,
        getOperatingTime = function() return 0 end,
        isServer = false
    }
    for field, value in pairs(extra or {}) do vehicle[field] = value end
    items[vehicle.configFileName] = storeItem or {categoryName = "tractorsM", specs = {
        year = 2010, weight = 8000, power = 180, transmission = {"Manual", "Automatic"}
    }}
    M.initializeState(vehicle)
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    M.finalizeLoadedState(vehicle)
    return vehicle
end
local function profile(vehicle) return vehicle.spec_AdvancedDamageSystem.vehicleProfile end
local function caps(vehicle) return vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities end
local function componentIds(vehicle)
    local ids = {}
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do ids[#ids + 1] = definition.id end
    return ids
end

do
    local vestrum = makeVehicle({configFileName = "data/vehicles/caseIH/vestrum130/vestrum130.xml"},
        {categoryName = "tractorsS", specs = {power = 100}})
    equal(profile(vestrum).year, 2019, "Vestrum series launch year without store data")
    equal(profile(vestrum).isYearKnown, true, "Vestrum uses a dated dashboard")
end

-- The same large battery fits trucks with different nominal bus voltages.
do
    local E = ADS_Electrical
    local function makeTruck(model)
        return makeVehicle({configFileName = "data/vehicles/" .. model .. ".xml",
            type = {name = "truck"}, getIsMotorStarted = function() return false end},
            {categoryName = "trucks", specs = {power = 500}})
    end
    local trucks = {
        ["mack/anthem/anthem"] = 12,
        ["mack/superliner1979/superliner1979"] = 12,
        ["volvo/fh16/fh16"] = 24,
        ["volvo/fhElectric/fhElectric"] = 24,
        ["international/cvSeries/cvSeries"] = 12,
        ["volvo/vnx300/vnx300"] = 12,
        ["lizard/multiPurposeTruck/multiPurposeTruck"] = 24,
        ["mack/anthem/anthemBlack"] = 12,
        ["international/transtarII/transtarIIEagle"] = 12,
        ["riedler/timberFrameFH16/timberFrameFH16"] = 24,
    }
    for model, nominal in pairs(trucks) do
        local vehicle = makeTruck(model)
        local spec = vehicle.spec_AdvancedDamageSystem
        equal(M.getCatalogValue(vehicle, "electrical.nominalVoltage"), nominal, model .. " bus voltage")
        equal(M.getConsumableGrade(vehicle, "battery"), "L", model .. " battery size")
        equal(spec.batteryCapacityAh, 225, model .. " battery capacity")
        spec.components = {alternator = {}}
        spec.consumables = {battery = {installed = true, health = 1}}
        spec.batterySoc, spec.batteryTerminalVoltageV, spec.systemVoltageV = 0.8, 12.6, 14.1
        local terminal, bus = nominal == 12 and 12.6 or 25.2, nominal == 12 and 14.1 or 28.2
        equal(E.toDisplayVoltage(vehicle, spec.systemVoltageV), bus, model .. " dashboard")
        equal(E.getBatteryTesterReadout(vehicle), terminal, model .. " battery tester")
        equal(E.getMobileChargerReadout(vehicle).voltageV, terminal, model .. " charger")
        equal(E.getLabTelemetry(vehicle).systemV, bus, model .. " diagnostics")
        equal(spec.batteryTerminalVoltageV, 12.6, model .. " unchanged simulation")
    end
    local unknown = makeTruck("unknown/test")
    equal(E.toDisplayVoltage(unknown, 12.6), 25.2, "uncatalogued truck still uses grade L")
    unknown.spec_AdvancedDamageSystem.consumableGrades.battery = "M"
    equal(E.toDisplayVoltage(unknown, 12.6), 12.6, "uncatalogued grade M still uses 12 V")
    equal(M.validateFeature("electrical.nominalVoltage", 18), false, "unsupported bus voltage")
end

-- Bundled entries can describe tractor hardware, hydraulics and inspection geometry/construction.
local reviewedMotorDrives = {
    ["basegame:data/vehicles/amazone/zats3200/zats3200.xml"] = true,
    ["basegame:data/vehicles/amazone/zgts10001/zgts10001.xml"] = true,
    ["basegame:data/vehicles/bredal/sg/sg.xml"] = true,
    ["basegame:data/vehicles/samsonAgro/us235/us235.xml"] = true,
    ["basegame:data/vehicles/jenz/cobraHybrid/cobraHybrid.xml"] = true
}
local dailyPath = "C:/Mods/FS25_AdvancedDamageSystem/objects/ivecoDaily/daily.xml"
local dailyKey = M.getCatalogKey({configFileName = dailyPath})
for identity, entry in pairs(ADS_VehicleCatalog.vehicles) do
    for group in pairs(entry.features or {}) do
        if group == "year" then
            equal(M.validateFeature(group, entry.features[group]), true, "valid catalog year: " .. identity)
        elseif identity:lower() == dailyKey or group == "fluidCapacities" or group == "electrical" or group == "engine"
            or (group == "equipment" and identity:match("^[Ff][Ss]25_")) then
            local filename = identity:gsub("^basegame:", ""):gsub("^([Ff][Ss]25_[^:]+):", "C:/Mods/%1/")
            local object = {configFileName = filename}
            for field, expected in pairs(entry.features[group]) do
                local path = group .. "." .. field
                equal(M.validateFeature(path, expected), true, "valid feature " .. identity .. " " .. path)
                equal(M.getObjectCatalogValue(object, path), expected, "resolved feature " .. identity .. " " .. path)
            end
        elseif group == "servicePoints" then
            -- DLC entries are identified by their environment, as in the game.
            local environment, filename = identity:match("^(pdlc_[^:]+):(.+)$")
            local object = {configFileName = filename or identity:gsub("^basegame:", ""), customEnvironment = environment}
            for point in pairs(entry.features.servicePoints) do
                local value = M.getObjectCatalogValue(object, "servicePoints." .. point)
                local expectedType = point:match("Hose$") and "boolean" or point:match("Node$") and "string" or "table"
                equal(type(value), expectedType, "service point declaration: " .. identity .. " " .. point)
            end
        elseif group == "seeding" then
            local object = {configFileName = identity:gsub("^basegame:", "")}
            local keys = {"method", "delivery", "meterDrive", "fanDrive", "opener", "preparation"}
            if entry.features.seeding.isCombined then
                keys = {"isCombined", "delivery", "meterDrive", "fanDrive", "preparation"}
                equal(M.getObjectCatalogValue(object, "seeding.opener"), nil, "no separate kit opener: " .. identity)
            elseif entry.features.seeding.isFrontHopper then
                keys = {"isFrontHopper", "meterDrive", "fanDrive"}
                equal(M.getObjectCatalogValue(object, "seeding.opener"), nil, "no hopper opener: " .. identity)
                local preparation = M.getObjectCatalogValue(object, "seeding.preparation")
                equal(preparation == nil or preparation == "roller", true, "hopper packer: " .. identity)
            end
            for _, key in ipairs(keys) do
                local path = "seeding." .. key
                local value = M.getObjectCatalogValue(object, path)
                equal(M.validateFeature(path, value), true, "valid seeding field: " .. identity .. " " .. path)
            end
        elseif group == "header" or group == "mower" or (group == "tillage" and entry.features.mower) then
            local object = {configFileName = identity:gsub("^basegame:", "")}
            for field, expected in pairs(entry.features[group]) do
                local path = group .. "." .. field
                equal(M.validateFeature(path, expected), true, "valid equipment entry " .. identity .. " " .. path)
                equal(M.getObjectCatalogValue(object, path), expected, "resolved equipment entry " .. identity .. " " .. path)
            end
        elseif group == "tillage" then
            local object = {configFileName = identity:gsub("^basegame:", "")}
            local tool = M.getObjectCatalogValue(object, "tillage.workingTool")
            equal(tool == "tines" or tool == "rollerRings", true, "tillage tool declaration: " .. identity)
        elseif group == "components" then
            local object = {configFileName = identity:gsub("^basegame:", "")}
            for id, installed in pairs(entry.features.components) do
                local path = "components." .. id
                equal(M.validateFeature(path, installed), true, "valid component: " .. identity .. " " .. path)
                equal(M.getObjectCatalogValue(object, path), installed, "component declaration: " .. identity .. " " .. path)
            end
        elseif group == "equipment" then
            local object = {configFileName = identity:gsub("^basegame:", "")}
            equal(type(M.getObjectCatalogValue(object, "equipment.hasAirCompressor")), "boolean", "bundled hardware field: " .. identity)
        else
            equal(group, "hydraulics", "bundled entry declares only supported feature groups: " .. identity)
        end
    end
    for _, variant in ipairs(entry.variants or {}) do
        for group in pairs(variant.features or {}) do
            if group == "engine" then
                equal(type(variant.features.engine.electronicControl), "boolean",
                    "bundled variant declares engine control: " .. identity)
            elseif group == "equipment" then
                equal(type(variant.features.equipment.hasAirCompressor), "boolean",
                    "bundled variant declares air supply: " .. identity)
            elseif group == "year" then
                equal(M.validateFeature(group, variant.features.year), true, "valid variant year: " .. identity)
            elseif group == "seeding" or group == "servicePoints" or group == "components"
                or group == "fluidCapacities" or group == "cooling" or group == "electrical" then
                local filename = identity:gsub("^basegame:", ""):gsub("^([Ff][Ss]25_[^:]+):", "C:/Mods/%1/")
                local object = {configFileName = filename, configurations = variant.configurations}
                for key in pairs(variant.features[group]) do
                    local path = group .. "." .. key
                    equal(M.validateFeature(path, M.getObjectCatalogValue(object, path)), true,
                        "valid catalog variant: " .. identity .. " " .. path)
                end
            else
                equal(group, "hydraulics", "bundled variant declares a supported feature group: " .. identity)
            end
        end
    end

    local autoThrottle = entry.features ~= nil and entry.features.hydraulics ~= nil
        and entry.features.hydraulics.autoThrottle or nil
    if autoThrottle ~= nil then
        equal(autoThrottle == "none" or autoThrottle == "proportional" or autoThrottle == "stepped", true,
            "bundled autoThrottle value: " .. identity)
    end
    if identity:sub(1, 9) == "basegame:" and entry.features ~= nil and entry.features.engine ~= nil then
        equal(type(autoThrottle), "string", "basegame motorized entry declares autoThrottle: " .. identity)
    end

    -- These reviewed drives must not stall an adequately supplied 190/200 bar
    -- circuit just because catalog working pressure was set to pump relief.
    local hydraulics = entry.features ~= nil and entry.features.hydraulics or nil
    if reviewedMotorDrives[identity] then
        for _, pumpType in ipairs({"gear", "loadSensing"}) do
            local object = {configFileName = identity:gsub("^basegame:", ""),
                getIsTurnedOn = function() return true end}
            local pump = {type = pumpType, maxFlow = 400, ratedRpm = 2200,
                relief = hydraulics.reliefPressureBar or ADS_Config.HYDRAULICS.SIMULATION.RELIEF_PRESSURE_BAR[pumpType],
                separateSteeringPump = true}
            local context = {vehicle = {}, pump = pump, cache = {}, consumers = {},
                spec = {implements = {{name = identity}}, implementObjects = {object}}}
            ADS_Hydraulic.collectConsumers(context)
            equal(#context.consumers, 1, "one catalog motor collected: " .. identity)
            local consumer = context.consumers[1]
            equal(consumer.required, hydraulics.motorPressureBar, "working pressure is not clamped: " .. identity)
            local state = ADS_Hydraulic.solve(pump, context.consumers,
                {rpm = 2200, oilTemperature = 50, pumpWear = 0, oilLevel = 1, oilQuality = 1, filterClogging = 0})
            equal(consumer.isStalled, false, "catalog motor runs on " .. pumpType .. ": " .. identity)
            equal(consumer.delivered, consumer.demand, "adequate flow reaches the motor: " .. identity)
            equal(state.isReliefOpen, false, "working motor does not hold relief open: " .. identity)
        end
    end
end

do
    local expectedCatalogModes = {
        ["data/vehicles/fendt/vario700/vario700.xml"] = "proportional",
        ["data/vehicles/valtra/tSeries/tSeries.xml"] = "proportional",
        ["data/vehicles/jcb/series547/series547.xml"] = "proportional",
        ["data/vehicles/mack/anthem/anthem.xml"] = "stepped",
        ["data/vehicles/volvo/fh16/fh16.xml"] = "stepped",
        ["data/vehicles/zetor/crystal16045/crystal16045.xml"] = "none",
        ["data/vehicles/johnDeere/series6M/series6M.xml"] = "none",
        ["data/vehicles/landini/seriesREX4/seriesREX4.xml"] = "none",
        ["data/vehicles/mack/superliner1979/superliner1979.xml"] = "none"
    }
    for path, expectedMode in pairs(expectedCatalogModes) do
        local obj = {configFileName = path}
        local mode, source = ADS_Hydraulic.resolveAutoThrottleMode(obj)
        equal(mode, expectedMode, "bundled catalog autoThrottle for " .. path)
        equal(source, "catalog:vehicle", "bundled catalog source for " .. path)
    end
end

do
    local path = "data/vehicles/sennebogen/series835G/series835G.xml"
    local diesel = makeVehicle({configFileName = path, configurations = {motor = 1}})
    local electric = makeVehicle({
        configFileName = path,
        configurations = {motor = 2},
        spec_motorized = {consumers = {{fillType = FillType.ELECTRICCHARGE}}}
    })
    equal(M.getHasElectronicEngineControl(diesel), true, "835 G diesel has an ECU")
    equal(M.getHasElectronicEngineControl(electric), false, "835 G electric has no combustion engine ECU")
    equal(profile(electric).featureSources["engine.electronicControl"], "catalog:variant(1)",
        "835 G electric uses the explicit motor declaration")

    local pmTracPath = "data/vehicles/pfanzelt/pmTraclll/pmTraclll.xml"
    local shield = makeVehicle({configFileName = pmTracPath, configurations = {attacherJoint = 1}})
    local hitch = makeVehicle({configFileName = pmTracPath, configurations = {attacherJoint = 4}})
    local air, source = M.getHasAirCompressor(shield)
    equal(air, false, "Pm Trac shield configuration has no supply coupling")
    equal(source, "catalog:variant(1)", "Pm Trac shield uses the hitch declaration")
    equal(M.getHasAirCompressor(hitch), true, "Pm Trac standard hitch has an air supply")
end

do
    local path = "engine.dieselParticulateFilter"
    local function filter(model, declared)
        local machine = makeVehicle({configFileName = "data/vehicles/" .. model,
            spec_motorized = {consumers = {{fillType=FillType.DIESEL}, {fillType=FillType.DEF}}},
            xmlFile = {
                hasProperty = function(_, k) return k == M.DPF_XML_KEY and declared ~= nil end,
                getValue = function(_, k) if k == M.DPF_XML_KEY then return declared end end
            }}, {categoryName = "tractorsL", specs = {year = 2025, weight = 8000, power = 250}})
        local fitted = M.getHasDieselParticulateFilter(machine)
        return fitted, profile(machine).featureSources[path]
    end
    local jd = "johnDeere/series8R/series8R.xml"
    equal(M.getObjectCatalogValue({configFileName = dailyPath}, path), true, "factory DPF on the Daily 70S18HA8 WX")
    equal(filter(jd), true, "factory DPF on the 8R")
    equal(filter("fendt/vario900/vario900.xml"), true, "factory DPF on the 900")
    local fitted, source = filter("caseIH/magnumT4B/magnumT4B.xml")
    equal(fitted, false, "SCR without DPF")
    equal(source, "catalog:vehicle", "explicitly unfiltered version")
    fitted, source = filter("unlisted/tractor.xml")
    equal(fitted, false, "recent year plus DEF cannot confirm a DPF")
    equal(source, "default", "unknown equipment stays distinguishable")
    equal(filter("unlisted/tractor.xml", true), true, "mod XML can install DPF")
    equal(filter(jd, false), false, "mod XML can remove factory DPF")
end

-- Some petrol and intake-heated machines also consume DIESEL in FS25.
do
    local function checkPlugs(path, motor, fuel, expected, source, heaterSource)
        local vehicle = makeVehicle({configFileName = path, configurations = {motor = motor},
            spec_motorized = {consumers = {{fillType = fuel}}}})
        local ids = componentIds(vehicle)
        local label = path .. " " .. motor
        equal(contains(ids, "glowPlugSet"), expected, "installed plugs: " .. label)
        equal(contains(ids, "intakeAirHeater"), heaterSource ~= nil, "installed intake heater: " .. label)
        equal(profile(vehicle).catalogSources["components.intakeAirHeater"], heaterSource,
            "intake heater declaration: " .. label)
        equal(profile(vehicle).catalogSources["components.glowPlugSet"], source, "plug declaration: " .. path)
    end
    checkPlugs("data/vehicles/kubota/rtvx1140/rtvx1140.xml", 1, FillType.DIESEL, true, "catalog:vehicle")
    checkPlugs("data/vehicles/kubota/rtvxG850/rtvxG850.xml", 1, FillType.DIESEL, false, "catalog:vehicle")
    checkPlugs("data/vehicles/mack/anthem/anthem.xml", 1, FillType.DIESEL, false, "catalog:vehicle")
    checkPlugs("data/vehicles/caseIH/magnumT4B/magnumT4B.xml", 1, FillType.DIESEL, false,
        "catalog:vehicle", "catalog:vehicle")
    local l120 = "data/vehicles/volvo/l120H/"
    checkPlugs(l120 .. "l120H.xml", 1, FillType.DIESEL, false, "catalog:vehicle", "catalog:variant(1)")
    checkPlugs(l120 .. "l120H.xml", 2, FillType.ELECTRICCHARGE, false, "catalog:vehicle")
    checkPlugs(l120 .. "l120HElectric.xml", 2, FillType.ELECTRICCHARGE, false, "catalog:vehicle")
    checkPlugs("data/vehicles/johnDeere/series8R/series8R.xml", 1, FillType.DIESEL, false, "catalog:vehicle")
    for motor = 1, 5 do
        checkPlugs("data/vehicles/johnDeere/series7R/series7R.xml", motor, FillType.DIESEL, motor == 1, "catalog:variant(1)")
    end
    checkPlugs("data/vehicles/skoda/kodiaq/kodiaq.xml", 1, FillType.DIESEL, true, nil)
    checkPlugs("data/vehicles/skoda/kodiaq/kodiaq.xml", 2, FillType.DIESEL, true, "catalog:variant(1)")
    checkPlugs("C:/Mods/FS25_Example/anthem.xml", 1, FillType.DIESEL, true, nil)
    checkPlugs("C:/Mods/FS25_Example/anthem.xml", 1, FillType.PETROL, false, nil)
end

-- Real ModHub identities must resolve independently of the local installation,
-- and model/transmission choices must not silently reuse another generation's pump.
do
    local function modObject(identity, motorIndex)
        return {configFileName = "C:/Mods/" .. identity:gsub(":", "/"),
            configurations = motorIndex ~= nil and {motor = motorIndex} or {}}
    end
    local function data(identity, field, motorIndex)
        return ADS_Hydraulic.getDataValue(modObject(identity, motorIndex), field)
    end
    do
        local function modelYear(identity, configuration, index)
            local vehicle = modObject(identity)
            if configuration ~= nil then vehicle.configurations[configuration] = index end
            return M.getObjectCatalogValue(vehicle, "year")
        end
        local valtra = "FS25_ValtraPackage:vehicles/"
        equal(modelYear(valtra .. "gSeries/gSeries.xml"), 2020, "original Valtra G powershift")
        equal(modelYear(valtra .. "gSeries/g2B5Series.xml"), 2025, "Valtra G CVT has its own launch year")
        equal(modelYear(valtra .. "nSeries/nSeries.xml", "beaconLight", 2), 2025, "N Series MY25 selector")
        local t6 = "FS25_newHollandT6:t6.xml"
        equal(modelYear(t6), 2026, "T6 default model year without a selection")
        equal(modelYear(t6, "design", 1), 2021, "T6 original model year")
        equal(modelYear(t6, "design2", 1), 2026, "Blue Power trim does not choose the model year")
        local deere = "FS25_JohnDeere3X50Series:series3X50"
        equal(modelYear(deere .. ".xml", "motor", 11), nil, "Vehicle Years covers the standard XML")
        equal(modelYear(deere .. "_2WD.xml", "motor", 10), 1984, "last tuned 3640")
        equal(modelYear(deere .. "_2WD.xml", "motor", 11), 1986, "first 3050")
        local fendt700 = "FS25_Fendt700VarioSeries:i3d/vario700S4.xml"
        equal(modelYear(fendt700, "beaconLight", 1), 2015, "700 S4 MY15")
        equal(modelYear(fendt700, "beaconLight", 2), 2019, "700 S4 MY19")
        local fendt800 = "FS25_Fendt800VarioS4:i3d/vario800S4.xml"
        equal(modelYear(fendt800), 2016, "800 S4 representative year without selection")
        equal(modelYear(fendt800, "design10", 1), 2014, "800 S4 MY14")
        equal(modelYear(fendt800, "design10", 2), 2018, "800 S4 MY18")
        local slh = modObject("FS25_SLHSCA:SLH150_190.xml", 3)
        slh.configurations.design = 1
        equal(M.getObjectCatalogValue(slh, "year"), 1998, "Same Titan 165")
        local racing = modObject("FS25_SLHSCA:SLH150_190.xml", 3)
        racing.configurations.design = 3
        equal(M.getObjectCatalogValue(racing, "year"), 1991, "Lamborghini Racing 165")
        local mf = "FS25_MF7400:MF7400.xml"
        equal(modelYear(mf, "motor", 1), 2003, "7465 Tier 2")
        equal(modelYear(mf, "motor", 2), 2007, "7465 Tier 3")
        equal(modelYear(mf, "motor", 14), 2009, "7499 Tier 3")
        local largeDeere = "FS25_series9R:series9R.xml"
        equal(modelYear(largeDeere, "design", 7), 2015, "9R trim does not select the model year")
        equal(modelYear(largeDeere, "design2", 7), 2021, "9R last model year")
        equal(modelYear("FS25_4WD_Series:4WD.xml", "design", 5), 2026, "Versatile 4WD model year")
        equal(modelYear("FS25_JohnDeere7RPack:series7RX.xml"), 2021, "tracked 7R Gen2 donor year")
        local xerion = "FS25_ClaasXerion2500:xerion.xml"
        equal(modelYear(xerion, "motor", 2), 1997, "original Xerion 3000")
        equal(modelYear(xerion, "motor", 3), 1999, "updated Xerion 2500")
        equal(data(xerion, "pumpFlowLpm", 3), nil, "year alone does not declare a pump")
        for _, xml in ipairs({"mf9030.xml", "mf9030_sprayer.xml"}) do
            local sprayer = "FS25_MF9030_valtraBS2225H:" .. xml
            equal(modelYear(sprayer), 2011, "MF 9030 without a selection")
            equal(modelYear(sprayer, "design", 2), 2021, "Valtra BS2225H body")
            equal(modelYear(sprayer, "motor", 2), 2011, "motor does not select the Valtra body")
        end
        local carrier = "FS25_holmerTVPack:holmer/terraVariant585/terraVariant585.xml"
        equal(modelYear(carrier, "motor", 1), 2017, "Terra Variant 585")
        equal(modelYear(carrier, "motor", 2), 2021, "Terra Variant 650")
        local jcb = "FS25_JCB435s:wheelLoader435S.xml"
        equal(modelYear(jcb, "motor", 1), 2016, "435S Stage IV")
        equal(modelYear(jcb, "motor", 2), 2019, "435S Stage V")
        equal(modelYear("FS25_JCB_435S:wheelLoader435S.xml"), 2019, "separate Stage V pack")
        equal(data(jcb, "boomLiftCapacityKg", 2), nil, "loader year does not declare a lift rating")
        local kramer = "FS25_Kramer_KT577:xml/kt557.xml"
        equal(modelYear(kramer, "motor", 2), 2018, "agricultural KT557")
        equal(modelYear(kramer, "motor", 3), 2015, "construction 5507")
        equal(modelYear("FS25_Weidemann1140:loader1140/loader1140.xml", "motor", 4), 2012, "1140 33 PS")
        local axial = "FS25_AxialFlow_Series:axialFlow.xml"
        equal(modelYear(axial, "design2", 1), 2026, "Axial-Flow model years run newest first")
        equal(modelYear(axial, "design2", 8), 2019, "Axial-Flow oldest model year")
        equal(modelYear(axial, "motor", 1), 2019, "Axial-Flow class does not select the model year")
        local cruiser = "FS25_NH_FR:fr780.xml"
        equal(modelYear(cruiser, "motor", 5), 2025, "last FR MY2025 motor")
        equal(modelYear(cruiser, "motor", 6), 2018, "first FR MY2018 motor")
        equal(modelYear("FS25_claasTrion700:trion700.xml"), nil, "Vehicle Years covers the standard Trion")
        equal(modelYear("FS25_claasTrion700:trion700Montana.xml"), 2022, "Montana has a distinct XML")
    end
    local fendt1000 = "FS25_Fendt1000VarioSeries:i3d/vario1000Gen3.xml"
    local fendt1000New = "FS25_Fendt1000VarioSeries:i3d/vario1000Gen4.xml"
    equal(data(fendt1000, "pumpFlowLpm"), 165, "ModHub Fendt Gen3 stock pump")
    equal(data(fendt1000New, "pumpFlowLpm"), 220, "same ZIP Gen4 has its own pump")
    equal(data(fendt1000, "ratedRpm"), 1700, "low-speed engine pump rating")
    equal(data("FS25_OtherPack:i3d/vario1000Gen4.xml", "pumpFlowLpm"), nil,
        "same XML path in another mod is not a match")
    equal(data("FS25_Fendt1000VarioSeries:vario1000Gen4.xml", "pumpFlowLpm"), nil,
        "basename without the verified subdirectory is not a match")
    local packed = {configFileName = "D:/DownloadedMods/series9S.xml", baseDirectory = "D:/DownloadedMods/",
        customEnvironment = "FS25_masseyFergusonSeries9S"}
    local flow, flowSource = ADS_Hydraulic.getDataValue(packed, "pumpFlowLpm")
    equal(flow, 270, "ModHub XML identity through custom environment")
    equal(flowSource, "catalog:vehicle", "ModHub pump provenance")
    equal(ADS_Hydraulic.getDataValue(packed, "ratedRpm"), 1850, "MF ECO pump operating point")
    equal(ADS_Hydraulic.getDataValue(packed, "sharedTransmissionCircuit"), false, "MF separate work oil")

    local old8R = "FS25_JD_8R_2010_crossplay:series8R.xml"
    equal(data(old8R, "pumpFlowLpm", 1), 166.6, "8225R stock 63 cc pump")
    equal(data(old8R, "pumpFlowLpm", 10), 227.1, "8295R stock 85 cc pump")
    equal(data(old8R, "rearLiftCapacityKg", 1), 5625, "8225R standard hitch")
    equal(data(old8R, "rearLiftCapacityKg", 10), 6895, "8295R standard hitch")
    equal(data(old8R, "pumpFlowLpm"), nil, "absent model does not select the first pump")
    equal(data("FS25_John_Deere_8R540HighHorsepower:johnDeere_8R540.xml", "pumpFlowLpm"), 209,
        "high horsepower 8R does not inherit 8R 410 pump")
    equal(data("FS25_John_Deere_8R540HighHorsepower:johnDeere_8R540.xml", "separateSteeringPump"), true,
        "high horsepower 8R dedicated steering supply")

    local steiger = "FS25_CaseIH_Steiger_Series_2025:steigerSmall.xml"
    equal(data(steiger, "pumpFlowLpm", 1), 159, "Steiger PowerDrive standard pump")
    equal(data(steiger, "pumpFlowLpm", 2), 216, "Steiger CVT standard pump")
    equal(data(steiger, "pumpFlowLpm"), nil, "missing transmission selector retains fallback")
    equal(data(steiger, "reliefPressureBar"), 210, "shared pressure independent of transmission")
    local quadtrac = "FS25_CaseIH_Steiger_Series_2025:quadtracLarge.xml"
    equal(data(quadtrac, "pumpFlowLpm", 1), 216, "confirmed Quadtrac 715 pump")
    equal(data(quadtrac, "pumpFlowLpm", 2), nil, "unconfirmed Quadtrac 785 retains flow fallback")

    equal(data("FS25_Claas_Axion_900:w1800/w1800.xml", "pumpFlowLpm"), nil,
        "bundled weight does not inherit the tractor pump")
    equal(data("FS25_4WD_Series:4WD.xml", "reliefPressureBar"), nil,
        "conflicting manufacturer pressure units retain fallback")
    equal(data("FS25_Ruslan:Ruslan.xml", "pumpFlowLpm"), nil, "unknown Ruslan pump remains unknown")
    equal(data("FS25_Ruslan:Ruslan.xml", "rearLiftCapacityKg"), 7000, "confirmed Ruslan hitch still applies")

    local old700 = "FS25_Fendt700VarioSeries:i3d/vario700Gen6.xml"
    local new700 = "FS25_Fendt700VarioSeries:i3d/vario700Gen7.xml"
    equal(data(old700, "pumpFlowLpm"), 109, "European Gen6 standard, not optional 152 l/min")
    equal(data(new700, "pumpFlowLpm"), 165, "same medium pack selects Gen7 hydraulics by XML")
    equal(data(new700, "ratedRpm"), 1700, "Gen7 low-speed engine pump rating")
    equal(data(old700, "sharedTransmissionCircuit"), false, "Gen6 has separate working oil")
    local comfort = "FS25_JohnDeere6030comfort:johndeere6030comfort.xml"
    local premium = "FS25_JohnDeere6030premium4cyl:johndeere6030Premium4cyl.xml"
    equal(data(comfort, "pumpType", 1), "gear", "Comfort constant-flow PC is not a Premium variable pump")
    equal(data(comfort, "pumpFlowLpm", 1), 65, "smaller Comfort standard supply")
    equal(data(comfort, "pumpFlowLpm", 7), 80, "6930 Comfort has its own standard flow")
    equal(data(premium, "pumpType", 1), "loadSensing", "100 hp Premium keeps its PFC pump")
    equal(data(premium, "pumpFlowLpm", 1), 110, "Premium PFC flow does not follow horsepower")
    equal(data("FS25_Fendt_Favorit600_LS_LSA:xml/FendtFavorit600.xml", "pumpType"), "gear",
        "Favorit LS model suffix is not evidence of load sensing")
    for _, suffix in ipairs({"", "_real"}) do
        local identity = "FS25_Fendt_Favorit600_LS_LSA:xml/FendtFavorit600" .. suffix .. ".xml"
        local tractor = modObject(identity, 6)
        equal(M.getObjectCatalogValue(tractor, "year"), 1993, "612 LSA late model")
        equal(M.getObjectCatalogValue(tractor, "components.highPressureFuelPump"), true, "mechanical injection pump")
        equal(M.getObjectCatalogValue(tractor, "engine.electronicControl"), false, "mechanical governor")
        equal(M.getObjectCatalogValue(tractor, "fluidCapacities.transmissionHydraulicOilLiters"), 45, "shared sump")
        equal(data(identity, "sharedTransmissionCircuit", 6), true, "612 inherits shared working oil")
        equal(data(identity, "pumpFlowLpm", 6), 72, "612 inherits combined working flow")
        equal(data(identity, "steeringFlowLpm", 6), 21, "steering has its own pump")
        for _, index in ipairs({1, 2, 3, 4, 5, 7, 8, 9}) do
            local expectedYear = suffix == "_real" and (index < 5 and 1979 or 1987) or nil
            equal(M.getObjectCatalogValue(modObject(identity, index), "year"), expectedYear,
                "only the alternate Favorit XML lacks a Vehicle Years entry")
        end
    end
    equal(data("FS25_JD4755:JD_4755_2WD.xml", "pumpFlowLpm"), 114,
        "local parent-derived 2WD store item has an explicit identity")
    local pumaEP = "FS25_FD_Puma_CVX_EP:xml/puma_oldTop.xml"
    equal(data(pumaEP, "pumpFlowLpm", 1), 113, "Puma 170 PowerShift standard package")
    equal(data(pumaEP, "pumpFlowLpm", 6), 120, "Puma 185 PowerShift standard package")
    equal(data(pumaEP, "pumpFlowLpm", 4), 150, "Puma EP CVX has the European CVX pump")
    equal(data(pumaEP, "pumpFlowLpm"), nil, "unknown transmission does not select a pump package")
    local tractionKing = "FS25_Case_IH_Traction_King_Series:TractionKing.xml"
    equal(data(tractionKing, "pumpType", 1), "loadSensing", "4490 PFC circuit")
    equal(data(tractionKing, "pumpType", 2), "gear", "2470 fixed-pump circuit in the same XML")
    equal(data(tractionKing, "pumpType"), nil, "missing King model keeps fallback")
    equal(data("FS25_ValtraPackage:vehicles/gSeries/gSeries.xml", "sharedTransmissionCircuit"), true,
        "G powershift common oil")
    equal(data("FS25_ValtraPackage:vehicles/gSeries/g2B5Series.xml", "sharedTransmissionCircuit"), false,
        "G CVT separate working oil")
    equal(data("FS25_valtraQSeries:qSeries.xml", "ratedRpm"), 1950, "Q standard pump is not the ECO option")
    equal(data("FS25_valtraQSeries:qSeries.xml", "sharedTransmissionCircuit"), false, "Q separate work circuit")
    equal(data("FS25_masseyFergusonSeries8S:series8S.xml", "pumpFlowLpm"), 205,
        "8S Dyna-VT does not inherit the 150 l/min powershift standard")
    equal(data("FS25_KubotaSeriesM7JT:seriesM7.xml", "pumpType"), "loadSensing",
        "M7 KVT does not inherit Standard open-centre equipment")
    equal(data("FS25_StaraMax105_150:xml/stMax105.xml", "pumpFlowLpm"), nil,
        "plausible unknown ST MAX 105 retains its normal heuristic")

    local function pump(identity, horsepower, massKg)
        local object = modObject(identity, 1)
        object.type = {name = "tractor"}
        object.getMotor = function() return {peakMotorPower = horsepower / 1.36, maxRpm = 2200} end
        object.getTotalMass = function() return massKg / 1000 end
        return ADS_Hydraulic.resolvePump(object)
    end
    local schlueter = pump("FS25_Schlueter_2500_VL:schlueter2500VL.xml", 240.7, 9700)
    equal(schlueter.type, "gear", "old high-power tractor bypasses the 120 hp LS heuristic")
    equal(schlueter.maxFlow, 60, "Schlueter generation estimate replaces inflated 157 l/min")
    local malformedValtra = pump("FS25_valtraSeries8x50:series8x50.xml", 278897, 3895)
    equal(malformedValtra.maxFlow, 73, "malformed third-party torque curve cannot inflate the hydraulic pump")
    equal(malformedValtra.rearLift, 5600, "8050 model-specific hitch overrides light XML component mass")
    local mf200 = pump("FS25_Massey_ferguson_200:SeriesMF.xml", 75.9, 6000)
    equal(mf200.rearLift, 2500, "utility hitch estimate does not inherit inflated XML mass")
    local tunedMF200 = pump("FS25_Massey_ferguson_200:SeriesMF.xml", 300, 6000)
    equal(tunedMF200.maxFlow, mf200.maxFlow, "engine tuning does not install a different pump")
    equal(tunedMF200.type, mf200.type, "engine tuning does not change pump architecture")
    local unknown = pump("FS25_UnlistedTractor:schlueter2500VL.xml", 240, 9700)
    equal(unknown.type, "loadSensing", "unknown mod keeps ordinary ADS pump type fallback")
    equal(math.abs(unknown.maxFlow - 157) < 0.000001, true, "unknown mod keeps ordinary ADS power-scaled flow")
    equal(unknown.sources.maxFlow, "estimate", "unlisted same basename does not inherit curated data")

    -- Small-tractor equipment is selected by its actual XML configuration slot.
    -- Low horsepower, CVT simulation or a turbo name cannot identify the pump.
    local function equipmentData(identity, field, selector, selection)
        local object = modObject(identity, 1)
        object.configurations[selector] = selection
        return ADS_Hydraulic.getDataValue(object, field)
    end
    local smallFendt = "FS25_Fendt300VarioSeries:i3d/vario300.xml"
    equal(equipmentData(smallFendt, "pumpType", "design2", 1), "gear", "300 Power has fixed-flow hydraulics")
    equal(equipmentData(smallFendt, "pumpFlowLpm", "design2", 1), 84, "300 Power tandem working supply")
    equal(equipmentData(smallFendt, "pumpType", "design2", 3), "loadSensing", "300 Profi selects a variable pump")
    equal(equipmentData(smallFendt, "pumpFlowLpm", "design2", 3), 110, "same 300 engine, different hydraulic equipment")
    equal(data(smallFendt, "pumpType", 1), nil, "absent 300 equipment does not select Power or Profi")
    equal(equipmentData(smallFendt, "pumpType", "design", 3), nil, "unrelated 300 design slot is not the pump selector")
    local fendt500 = "FS25_Fendt500VarioSeries:i3d/vario500.xml"
    equal(equipmentData(fendt500, "pumpFlowLpm", "design4", 1), 75, "500 Power standard pump")
    equal(equipmentData(fendt500, "pumpFlowLpm", "design4", 5), 110, "500 Profi standard pump")
    equal(equipmentData(fendt500, "pumpFlowLpm", "design2", 5), nil, "500 cosmetic option does not select hydraulic trim")
    local smallDeutz = "FS25_FD_SDF_6C:xml/tractor/6115C_6135C.xml"
    equal(data(smallDeutz, "pumpType", 1), "gear", "6C RVshift standard fixed pump")
    equal(data(smallDeutz, "pumpFlowLpm", 1), 90, "6C RVshift standard flow")
    equal(data(smallDeutz, "pumpType", 3), "loadSensing", "6C TTV standard variable pump")
    equal(data(smallDeutz, "pumpFlowLpm", 3), 120, "6C TTV standard flow")
    equal(data("FS25_JohnDeere6R_SmallSeries:series6RSmall.xml", "pumpType", 1), "loadSensing",
        "110 hp 6R keeps manufacturer PFC hydraulics")
    equal(data("FS25_JohnDeere_330_LawnTractor:johnDeere330LawnTractor.xml", "powerSteering"), false,
        "garden 330 mechanical steering does not consume hydraulic working flow")
    equal(data("FS25_JohnDeere445:johnDeere445.xml", "powerSteering"), nil,
        "garden 445 is not assigned another model's mechanical steering")
    equal(data("FS25_Fortschritt_RS09:xml/rs09.xml", "pumpFlowLpm"), 12,
        "historic tractor catalog can use flow below the ordinary 30 l/min fallback minimum")
    equal(data("FS25_JohnDeere4020:JD_EYM_4020.xml", "pumpType"), "loadSensing",
        "classic closed-centre variable pump is not classified as gear from low engine power")
    local t25 = pump("FS25_t25_wladymirec:t25.xml", 26.62, 2133)
    equal(t25.maxFlow, 14, "T25 NSH10 working pump replaces oversized heuristic")
    equal(t25.rearLift, 600, "T25 hitch is not sized from full tractor mass")
    equal(t25.powerSteering, false, "T25 working pump does not feed invented power steering")
    equal(t25.sharedTransmissionCircuit, false, "T25 has separate working oil")
    local turboUniversal = pump("FS25_UTB_Universal_650:xml/Universal_650_4WD.xml", 250, 4000)
    equal(turboUniversal.type, "gear", "Universal turbo does not convert mechanical hydraulics to LS")
    equal(turboUniversal.maxFlow, 35, "Universal turbo retains original-class pump budget")
    local oldMF = "FS25_MasseyFerguson100:MF105.xml"
    equal(data(oldMF, "pumpFlowLpm", 1), 14.1, "MF165 main lift pump excludes auxiliary combined-flow option")
    equal(data(oldMF, "ratedRpm", 1), 2000, "MF lift pump is rated at its published engine speed")
    equal(data(oldMF, "pumpFlowLpm", 3), 14.1, "MF165 turbo does not imply combined auxiliary hydraulics")
    local electric = pump("FS25_Rigitrac_SKE_50_Electric:xml/ske50.xml", 68, 2405)
    equal(electric.type, "loadSensing", "electric SKE50 uses the actual LS pump")
    equal(electric.maxFlow, 54, "electric SKE50 pump is independent of traction horsepower heuristic")
    equal(electric.sharedTransmissionCircuit, false, "electric SKE50 has dedicated working oil")
end
equal(ADS_VehicleCatalog.vehicles[key], nil, "fixture is not a product entry")
do
    local oldJoint = AttacherJoints.JOINTTYPE_WHEELLOADER
    AttacherJoints.JOINTTYPE_WHEELLOADER = 70
    local function machine(kind, category, joint, gearbox)
        local v = makeVehicle({type = {name = kind},
            spec_attacherJoints = {attacherJoints = {{jointType = joint}}}},
            {categoryName = category, specs = {year = 1965, weight = 10000, power = 135, transmission = {gearbox}}})
        ADS_Components.initializeState(v)
        ADS_Components.finalizeLoadedState(v)
        return v
    end
    local loader = machine("tractor", "tractorsM", 70, "Automatic")
    equal(caps(loader).isSelfPropelledLoader, true, "own tool coupling on an uncatalogued loader")
    equal(ADS_Components.hasComponent(loader, "torqueConverter"), true, "automatic includes converter")
    equal(ADS_Thermal.hasHydraulicOilNode(loader), true, "1965 loader defaults to separate work oil")
    local manual = machine("tractor", "wheelLoaderVehicles", 1, "Manual")
    equal(caps(manual).isSelfPropelledLoader, true, "loader shop category without a standard coupling")
    equal(ADS_Components.hasComponent(manual, "torqueConverter"), false, "manual lacks converter")
    equal(ADS_Thermal.hasHydraulicOilNode(manual), true, "separate oil does not imply a converter")
    local tractor = machine("tractor", "tractorsM", 1, "Automatic")
    equal(caps(tractor).isSelfPropelledLoader, false, "tractor without its own boom")
    equal(caps(machine("selfPropelledSprayer", "sprayers", 1, "Automatic")).isSelfPropelledSprayer,
        true, "self-propelled field sprayer has a spray-line gauge")
    equal(caps(machine("selfPropelledSprayer", "fertilizerSpreaders", 1, "Automatic")).isSelfPropelledSprayer,
        false, "dry spreaders have no spray-line gauge")
    equal(caps(machine("tractor", "sprayers", 1, "Manual")).isSelfPropelledSprayer,
        false, "the sprayer category alone cannot change tractor instruments")
    equal(ADS_Thermal.hasHydraulicOilNode(tractor), false, "tractor defaults to shared oil")
    equal(caps(loader).usesLoaderDashboard, true, "loader coupling selects the hydraulic dashboard")
    equal(caps(tractor).usesLoaderDashboard, false, "ordinary tractor keeps its dashboard")
    for _, name in ipairs({"woodHarvester", "forwarder", "selfPropelledFellerBuncher", "forestryExcavator",
        "forestryExcavatorGrapple", "forestryExcavatorHarvester", "forestryExcavatorHarvesterGrapple",
        "tractorForestry", "woodCrusherDrivable"}) do
        local forestry = machine(name, "forestryMisc", 1, "Automatic")
        equal(caps(forestry).usesLoaderDashboard, true, name .. " uses loader instruments without a tool coupling")
        equal(caps(forestry).resolvedVehicleType, name, name .. " retains its mechanical profile")
        equal(ADS_Hydraulic.hasWorkHydraulics(forestry), true, name .. " has a working pump")
    end
    equal(caps(makeVehicle({type = {name = "mod.customCrane", parent = "forwarder"}})).usesLoaderDashboard,
        true, "derived forestry types inherit the dashboard")
    equal(caps(machine("woodTruck", "forestryMisc", 1, "Automatic")).usesLoaderDashboard,
        false, "forestry category alone does not select loader instruments")
    AttacherJoints.JOINTTYPE_WHEELLOADER = oldJoint
end
equal(M.getCatalogKey({configFileName = "$data/vehicles/test/fixture.xml"}), key, "data token")
equal(M.getCatalogKey({configFileName = "C:\\Game\\data\\vehicles\\test\\fixture.xml"}), key, "absolute game path")
equal(M.getCatalogKey({configFileName = "C:/Mods/FS25_A/vehicles/fixture.xml"}), "fs25_a:vehicles/fixture.xml", "mod root")
equal(M.getCatalogKey({configFileName = "C:/Mods/FS25_B/vehicles/fixture.xml"}), "fs25_b:vehicles/fixture.xml", "distinct mod")
equal(M.getCatalogKey({configFileName = "D:/Other/vehicles/fixture.xml", baseDirectory = "D:/Other/",
    customEnvironment = "FS25_A"}), "fs25_a:vehicles/fixture.xml", "custom root")
equal(M.getCatalogKey({configFileName = "D:/Other/fixture.xml", customEnvironment = "FS25_A"}), nil, "unknown mod root")
equal(M.getCatalogKey({configFileName = "fixture.xml"}), nil, "basename is not identity")

local baseline = makeVehicle()
equal(baseline.spec_AdvancedDamageSystem.year, 2010, "store year remains")
equal(M.getTransmissionType(baseline), "manual", "ordinary transmission")
equal(M.getThermostatType(baseline), "electronic", "ordinary thermostat")
do
    -- The shop name is translated, the XML keeps the l10n key.
    local function gearbox(names, shopName, motor)
        return M.getTransmissionType(makeVehicle({
            configurations = {motor = motor or 1},
            xmlFile = {getString = function(_, path)
                local index = path:match("motorConfiguration%((%d+)%)%.transmission#name$")
                return index and names[tonumber(index) + 1]
            end}
        }, {categoryName = "tractorsM", specs = {year = 2010, weight = 8000, power = 180, transmission = {shopName}}}))
    end
    local prefix = "$l10n_info_transmission_"
    for key, expected in pairs({cvt = "variable", variableCustom = "variable", powerShift = "powershift",
        manualWithPowerShiftGroups = "manual_powershift", automatic = "automatic", manual = "manual"}) do
        equal(gearbox({prefix .. key}, "Коробка передач"), expected, key .. " in a translated game")
    end
    equal(gearbox({prefix .. "manual", prefix .. "automatic"}, "Коробка", 2), "automatic", "selected motor's gearbox")
    equal(gearbox({prefix .. "powerShift"}, "Коробка", 2), "powershift", "motor inherits the first gearbox")
    equal(gearbox({"$l10n_myGearbox"}, "Automatic 6"), "automatic", "unclear mod key falls back to the shop name")
    equal(gearbox({"Power Shift 16"}, "Power Shift 16"), "powershift", "literal mod name")
    equal(gearbox({}, "Коробка"), "manual", "no usable name falls back to the gears")
end
equal(caps(baseline).hasTurbocharger, true, "ordinary turbo")
equal(M.getHasAirCompressor(baseline), false, "no evidence of onboard air")
do
    local machine = makeVehicle()
    local calls = 0
    machine.spec_dashboard = {numDashboards = 0}
    machine.xmlFile = {
        iterator = function(_, path)
            local pending = path == "vehicle.dashboard.compounds.compound"
            if pending then calls = calls + 1 end
            if path:find("configurationDependency", 1, true) then pending = true end
            return function() if pending then pending = false return 0, path .. "(0)" end end
        end,
        getValue = function(_, key)
            if key:find("#configName", 1, true) then return "design" end
            if key:find("#configIndex", 1, true) then return 1 end
            return true
        end,
        getString = function(_, key) if key:find("#filename", 1, true) then return "shared/oneDisplays.xml" end end
    }
    M.refreshCatalog(machine)
    equal(M.getHasCabTerminal(machine), true, "server finds shared display without visual instances")
    equal(M.getHasCabTerminal(machine), true, "display detection cached")
    equal(calls, 1, "no repeated XML scan")
    M.refreshCatalog(machine)
    machine.configurations.design = 2
    equal(M.getHasCabTerminal(machine), false, "unequipped optional display draws no power")
    machine.configurations.design = 1
    M.refreshCatalog(machine)
    profile(machine).catalogValues["equipment.hasCabTerminal"] = false
    profile(machine).catalogSources["equipment.hasCabTerminal"] = M.PLAYER_SOURCE
    equal(M.getHasCabTerminal(machine), false, "explicit equipment override after profile rebuild")
end
local modWithAir = makeVehicle({
    configFileName = "C:/Mods/FS25_A/data/vehicles/fendt/vario200/vario200.xml",
    spec_connectionHoses = {targetNodesByType = {airDoubleRed = {{}}}}
})
local hasAir, airSource = M.getHasAirCompressor(modWithAir)
equal(hasAir, true, "mod uses supply coupling heuristic")
equal(airSource, "heuristic:airDoubleRed", "mod air provenance")
local vanillaWithoutAir = makeVehicle({
    configFileName = "data/vehicles/fendt/vario200/vario200.xml",
    spec_connectionHoses = modWithAir.spec_connectionHoses
})
hasAir, airSource = M.getHasAirCompressor(vanillaWithoutAir)
equal(hasAir, false, "explicit catalog false overrides a supply coupling")
equal(airSource, "catalog:vehicle", "catalog air provenance")
do
    local originalBrandManager = g_brandManager
    g_brandManager = {getBrandByIndex = function() return {name = "ADS_IVECO_DAILY"} end}
    local daily = makeVehicle({
        configFileName = dailyPath, type = {name = "FS25_AdvancedDamageSystem.adsDailyService"},
        spec_attacherJoints = {}, getTotalMass = function() return 4.3 end
    }, {categoryName = "cars", specs = {weight = 4300, power = 180, transmission = {"HI-MATIC"}}})
    g_brandManager = originalBrandManager
    equal(daily.spec_AdvancedDamageSystem.year, 2024, "Daily year without Vehicle Years")
    equal(daily.spec_AdvancedDamageSystem.reliability, 1.10, "Daily reliability")
    equal(daily.spec_AdvancedDamageSystem.maintainability, 0.95, "Daily maintainability")
    local rel, maint = M.getBrandReliability(nil, {xmlFilename = dailyPath, brandNameRaw = "ADS_IVECO_DAILY"})
    equal(rel, 1.10, "Daily shop reliability")
    equal(maint, 0.95, "Daily shop maintainability")
    equal(M.getTransmissionType(daily), "automatic", "Daily transmission independent of locale")
    equal(M.getEngineFuelType(daily), "diesel", "Daily engine fuel")
    equal(M.getDieselInjectionType(daily), "commonRail", "Daily F1C common-rail injection")
    equal(caps(daily).hasTurbocharger, true, "Daily VGT")
    equal(caps(daily).hasFrontDrivenAxle, true, "Daily permanent AWD")
    equal(M.getHasAirCompressor(daily), false, "workshop blower is separate")
    local ids = componentIds(daily)
    equal(contains(ids, "torqueConverter"), true, "Daily torque converter")
    equal(contains(ids, "automaticGearSet"), true, "Daily automatic gear set")
    equal(contains(ids, "mainHydraulicPump"), false, "no tractor hydraulic circuit")
    local fluids = daily.spec_AdvancedDamageSystem.fluidCapacities
    equal(fluids.motorOilLiters, 7.7, "Daily engine oil")
    equal(fluids.transmissionHydraulicOilLiters, 9.5, "Daily transmission")
end
local baseCapacities = baseline.spec_AdvancedDamageSystem.fluidCapacities
local baseGrade = M.getConsumableGrade(baseline, "airFilter")
local baseComponents = table.concat(componentIds(baseline), ",")

do
    local dieselMotor = {consumers = {{fillType = FillType.DIESEL}}}
    local function expectInjection(vehicle, expected, expectedSource, expectedInference, label)
        local injectionType, source, inferred = M.getDieselInjectionType(vehicle)
        equal(injectionType, expected, label)
        equal(source, expectedSource, label .. " source")
        equal(inferred, expectedInference, label .. " inference")
    end

    expectInjection(makeVehicle({configFileName = "C:/Mods/FS25_IH955/ih955.xml", spec_motorized = dieselMotor}),
        "mechanical", "catalog:vehicle", false, "IH955 distributor pump")
    equal(M.getCrankingCylinderCount(makeVehicle({configFileName = "C:/Mods/FS25_IH955/ih955.xml", spec_motorized = dieselMotor})),
        6, "IH955 six-cylinder firing order overrides size estimate")
    expectInjection(makeVehicle({configFileName = "data/vehicles/caseIH/vestrum130/vestrum130.xml", spec_motorized = dieselMotor}),
        "commonRail", "catalog:vehicle", false, "Vestrum FPT common rail before the inference threshold")
    expectInjection(makeVehicle({configFileName = "C:/Mods/FS25_VOLVO_NL_EDC/NL12EDC.xml", spec_motorized = dieselMotor}),
        "electronic", "catalog:vehicle", false, "Volvo NL12EDC electronically regulated inline pump")

    local originalCatalog = ADS_VehicleCatalog.vehicles
    local recent = {categoryName = "tractorsM", specs = {year = 2024}}
    local unknown = {categoryName = "tractorsM", specs = {}}
    ADS_VehicleCatalog.vehicles = {[key] = {features = {engine = {dieselParticulateFilter = true}}}}
    expectInjection(makeVehicle({spec_motorized = dieselMotor}, unknown), "electronic", "heuristic:engineControl", true,
        "DPF and undated electronic-control estimate leave the injection circuit unknown")
    expectInjection(makeVehicle({spec_motorized = dieselMotor}, recent), "commonRail", "heuristic:yearAndEngineControl", true,
        "known recent year and electronic control support the common-rail estimate")
    local legacy = {spec_AdvancedDamageSystem = {vehicleProfile = {
        featureValues = {["engine.fuelType"] = "diesel"},
        electronicEngineControl = false, isYearKnown = true, year = 2024
    }}}
    expectInjection(legacy, "mechanical", "heuristic:engineControl", true,
        "cached diesel and mechanical control work before native consumer data arrives")
    profile(legacy).electronicEngineControl = true
    expectInjection(legacy, "commonRail", "heuristic:yearAndEngineControl", true,
        "cached electronic control supports the estimate without rebuilding the profile")

    ADS_VehicleCatalog.vehicles = {[key] = {features = {engine = {electronicControl = false, hasFuelShutoffSolenoid = true}}, variants = {
        {configurations = {motor = 2}, features = {engine = {injectionType = "electronic"}}}
    }}}
    local tractor = makeVehicle({spec_motorized = dieselMotor}, recent)
    expectInjection(tractor, "mechanical", "heuristic:engineControl", true, "recent diesel with mechanical control")
    equal(M.getCatalogValue(tractor, "engine.hasFuelShutoffSolenoid"), true, "powered mechanical stop")
    tractor.configurations.motor = 2
    M.refreshCatalog(tractor)
    expectInjection(tractor, "electronic", "catalog:variant(1)", false, "selected motor overrides the estimate")

    local xmlValue = "commonRail"
    tractor.xmlFile = {getValue = function(_, path)
        if path == M.DIESEL_INJECTION_TYPE_XML_KEY then return xmlValue end
        if path == M.FUEL_SHUTOFF_XML_KEY then return false end
    end}
    M.refreshCatalog(tractor)
    expectInjection(tractor, "commonRail", "xml", false, "vehicle XML overrides the selected motor declaration")
    equal(M.getCatalogValue(tractor, "engine.hasFuelShutoffSolenoid"), false, "XML can remove a catalog valve")

    xmlValue = "highPressure"
    M.refreshCatalog(tractor)
    expectInjection(tractor, "electronic", "catalog:variant(1)", false, "invalid XML leaves catalog evidence in effect")
    equal(#profile(tractor).warnings, 1, "invalid injection type warning")
    tractor.spec_motorized = {consumers = {{fillType = FillType.PETROL}}}
    M.refreshCatalog(tractor)
    expectInjection(tractor, nil, nil, nil, "a petrol consumer disables the diesel injection declaration")
    ADS_VehicleCatalog.vehicles = originalCatalog
end

do
    equal(M.getEngineFuelType(baseline), "unknown", "missing engine fuel is not presumed diesel")
    for _, fuel in ipairs({
        {FillType.DIESEL, "diesel"}, {FillType.METHANE, "methane"},
        {FillType.ELECTRICCHARGE, "electric"}, {FillType.PETROL, "petrol"}, {FillType.GASOLINE, "petrol"}
    }) do
        local subject = makeVehicle({spec_motorized = {consumers = {{fillType=fuel[1]}, {fillType=FillType.DEF}}}})
        equal(M.getEngineFuelType(subject), fuel[2], "native engine consumer classification")
    end
    local diesel = makeVehicle({spec_motorized = {consumers = {{fillType=FillType.DIESEL}}}})
    equal(M.getEngineFuelType(diesel), "diesel", "diesel consumer fallback")
    equal(profile(diesel).featureSources["engine.fuelType"], "game:consumers", "fuel fallback provenance")
    diesel.spec_motorized.consumers = {{fillType=FillType.DIESEL}, {fillType=FillType.ELECTRICCHARGE}}
    equal(M.getEngineFuelType(diesel), "unknown", "mixed energy consumers require an explicit declaration")
    diesel.spec_motorized.consumers = {{fillType=FillType.DIESEL}}

    ADS_VehicleCatalog.vehicles = {[key] = {features = {engine = {fuelType="petrol"}}, variants = {
        {configurations = {motor=2}, features = {engine = {fuelType="diesel"}}}
    }}}
    local declaredFuel = makeVehicle({spec_motorized = diesel.spec_motorized})
    equal(M.getEngineFuelType(declaredFuel), "petrol", "catalog overrides provisional native DIESEL")
    declaredFuel.configurations.motor = 2
    AdvancedDamageSystem.initializeVehicleCapabilities(declaredFuel)
    M.finalizeLoadedState(declaredFuel)
    equal(M.getEngineFuelType(declaredFuel), "diesel", "selected motor variant overrides general engine fuel")
    equal(profile(declaredFuel).featureSources["engine.fuelType"], "catalog:variant(1)", "fuel variant provenance")
    for _, fuel in ipairs({"methane", "electric", "unknown"}) do
        ADS_VehicleCatalog.vehicles = {[key] = {features = {engine = {fuelType=fuel}}}}
        equal(M.getEngineFuelType(makeVehicle({spec_motorized = diesel.spec_motorized})), fuel,
            "explicit catalog fuel overrides native consumer")
    end
    ADS_VehicleCatalog.vehicles = {[key] = {features = {engine = {fuelType="invalid"}}}}
    equal(M.getEngineFuelType(makeVehicle({spec_motorized = diesel.spec_motorized})), "diesel",
        "invalid catalog fuel falls back to native consumer")
    ADS_VehicleCatalog.vehicles = {}
end

ADS_VehicleCatalog.vehicles = {[key] = {features = {
    engine = {turbocharger = false, electronicControl = false},
    transmission = {type = "powershift"}, cooling = {thermostatType = "mechanical"},
    fluidCapacities = {motorOilLiters = 17.3}, consumableGrades = {airFilter = "S"}
}, variants = {
    {configurations = {motor = 2}, features = {transmission = {type = "automatic"}, consumableGrades = {battery = "L"}}},
    {configurations = {motor = 2, design = 3}, features = {transmission = {type = "variable"}}}
}}}
local declaredXml = {
    hasProperty = function(_, path) return path == M.TURBOCHARGER_XML_KEY end,
    getValue = function(_, path)
        if path == M.TURBOCHARGER_XML_KEY then return true end
        if path == M.FLUID_CAPACITY_XML_KEY .. "#motorOil" then return 20 end
        if path == M.CONSUMABLE_GRADE_XML_KEY .. "#airFilter" then return "L" end
    end
}
local declared = makeVehicle({xmlFile = declaredXml})
equal(caps(declared).hasTurbocharger, false, "false overrides XML true")
equal(M.getHasElectronicEngineControl(declared), false, "false overrides year")
equal(M.getTransmissionType(declared), "powershift", "catalog overrides transmission name")
equal(M.getThermostatType(declared), "mechanical", "catalog overrides thermostat year")
equal(declared.spec_AdvancedDamageSystem.fluidCapacities.motorOilLiters, 17.3, "catalog overrides XML capacity")
equal(declared.spec_AdvancedDamageSystem.fluidCapacities.coolantLiters, baseCapacities.coolantLiters, "partial capacities")
equal(M.getConsumableGrade(declared, "airFilter"), "S", "catalog overrides XML grade")
equal(profile(declared).featureSources["engine.turbocharger"], "catalog:vehicle", "false source")
local specific = makeVehicle({configurations = {motor = 2, design = 3}})
equal(M.getTransmissionType(specific), "variable", "most specific variant")
equal(M.getConsumableGrade(specific, "battery"), "L", "inherit less specific field")
equal(caps(specific).hasTurbocharger, false, "inherit general field")
local servicePointPath = "servicePoints.motorOilDrain"
local catalog = ADS_VehicleCatalog.vehicles[key]
catalog.features.servicePoints = {motorOilDrain = {0, 0.5, 1}}
catalog.variants[1].features.servicePoints = {motorOilDrain = {0.1, 0.6, 1.1}}
catalog.variants[#catalog.variants + 1] = {
    configurations = {design = 3},
    features = {servicePoints = {motorOilDrain = {0.1, 0.6, 1.1}}}
}
M.refreshCatalog(specific)
equal(M.getCatalogValue(specific, servicePointPath)[3], 1.1, "identical variants agree on service point")
catalog.variants[#catalog.variants].features.servicePoints.motorOilDrain = {0.1, 0.6, 1.2}
M.refreshCatalog(specific)
equal(M.getCatalogValue(specific, servicePointPath)[3], 1, "conflicting vectors fall back as a whole")
catalog.variants[#catalog.variants].features.servicePoints.motorOilDrain = {0.1, math.huge, 1.2}
M.refreshCatalog(specific)
equal(M.getCatalogValue(specific, servicePointPath)[3], 1.1, "malformed vector is ignored")
equal(ADS_VehicleCatalog.vehicles[key].features.transmission.type, "powershift", "source table immutable")
equal(M.getTransmissionType(makeVehicle({configurations = {design = 3}})), "powershift", "missing selector is not 1 or 2")
specific.configurations = {motor = 1}
AdvancedDamageSystem.initializeVehicleCapabilities(specific)
M.finalizeLoadedState(specific)
equal(M.getTransmissionType(specific), "powershift", "configuration refresh clears cached transmission")
equal(M.getConsumableGrade(specific, "battery"), M.getConsumableGrade(baseline, "battery"), "variant field does not survive refresh")

local conflictVariants = {
    {configurations = {motor = 1}, features = {engine = {turbocharger = true}, transmission = {type = "automatic"}}},
    {configurations = {design = 1}, features = {engine = {turbocharger = false}, transmission = {type = "automatic"}}}
}
ADS_VehicleCatalog.vehicles = {[key] = {features = {engine = {turbocharger = false}}, variants = conflictVariants}}
local conflict = makeVehicle()
equal(caps(conflict).hasTurbocharger, false, "conflict falls back per field")
equal(M.getTransmissionType(conflict), "automatic", "equal variant values are valid")
equal(#profile(conflict).warnings, 1, "conflict diagnostic")
conflictVariants[1], conflictVariants[2] = conflictVariants[2], conflictVariants[1]
local reversed = makeVehicle()
equal(caps(reversed).hasTurbocharger, false, "conflict is order independent")
equal(M.getTransmissionType(reversed), "automatic", "other fields unaffected")

ADS_VehicleCatalog.vehicles = {[key] = {features = {
    engine = {turbocharger = "false"}, year = 0 / 0,
    transmission = {type = "CVT"}, cooling = {thermostatType = "unsupported"},
    fluidCapacities = {motorOilLiters = -1, coolantLiters = math.huge},
    consumableGrades = {airFilter = "XL"}, futureMechanic = {enabled = true}, components = {noSuchComponent = true}
}}}
local invalid = makeVehicle()
equal(table.concat(componentIds(invalid), ","), baseComponents, "invalid declarations leave component set unchanged")
equal(M.getTransmissionType(invalid), "manual", "invalid enum falls back")
equal(M.getThermostatType(invalid), "electronic", "invalid thermostat falls back")
equal(invalid.spec_AdvancedDamageSystem.year, 2010, "nonfinite year falls back")
equal(invalid.spec_AdvancedDamageSystem.fluidCapacities.motorOilLiters, baseCapacities.motorOilLiters, "invalid capacity falls back")
equal(M.getConsumableGrade(invalid, "airFilter"), baseGrade, "invalid grade falls back")
equal(#profile(invalid).warnings >= 8, true, "invalid fields diagnosed")
ADS_VehicleCatalog.vehicles = {[key] = {}, [key:upper()] = {features = {year = 1990}}}
local duplicate = makeVehicle()
equal(duplicate.spec_AdvancedDamageSystem.year, 2010, "duplicate identity ignored")
equal(#profile(duplicate).warnings, 1, "duplicate identity diagnosed")

ADS_VehicleCatalog.vehicles = {[key] = {features = {
    year = 1980, reliability = 1.25, maintainability = 1.75,
    equipment = {hasThreePointHitch = false, hasWorkEquipment = true},
    components = {thermostat = false, cvtVariator = true}
}}}
local parts = makeVehicle()
equal(parts.spec_AdvancedDamageSystem.year, 1980, "declared year")
equal(parts.spec_AdvancedDamageSystem.reliability, 1.25, "declared reliability")
equal(parts.spec_AdvancedDamageSystem.maintainability, 1.75, "declared maintainability")
equal(caps(parts).hasThreePointHitch, false, "hitch explicitly absent")
equal(caps(parts).hitchLubricationEnabled, false, "hitch grease follows profile")
equal(caps(parts).hasWorkEquipment, false, "no invented moving tools")
equal(contains(componentIds(parts), "thermostat"), false, "component exclusion")
equal(contains(componentIds(parts), "cvtVariator"), false, "cannot force incompatible transmission part")
equal(#profile(parts).warnings >= 2, true, "hardware conflicts diagnosed")
ADS_Components.initializeState(parts)
ADS_Components.finalizeLoadedState(parts)
equal(parts.spec_AdvancedDamageSystem.components.thermostat, nil, "new state respects exclusion")
parts.spec_AdvancedDamageSystem.components.thermostat = {resource = 0.5, stress = 0, partType = "OEM"}
ADS_Components.finalizeLoadedState(parts)
equal(parts.spec_AdvancedDamageSystem.components.thermostat, nil, "old state reconciles against profile")
local server = makeVehicle({isServer = true})
equal(table.concat(componentIds(server), ","), table.concat(componentIds(parts), ","), "server/client construction symmetry")
local shopReliability, shopMaintainability = M.getBrandReliability(nil, {xmlFilename = "data/vehicles/test/fixture.xml"})
equal(shopReliability, 1.25, "shop uses general catalog record")
equal(shopMaintainability, 1.75, "shop maintainability")

ADS_VehicleCatalog.vehicles = {[key] = {features = {engine = {turbocharger = true}, transmission = {type = "variable"}}}}
local oldEnabled = ADS_Config.COMPONENTS.TURBOCHARGER.ENABLED
ADS_Config.COMPONENTS.TURBOCHARGER.ENABLED = false
equal(caps(makeVehicle()).hasTurbocharger, false, "catalog cannot enable disabled turbo system")
ADS_Config.COMPONENTS.TURBOCHARGER.ENABLED = oldEnabled
local noMotor = makeVehicle({getMotor = function() return nil end})
equal(caps(noMotor).hasTurbocharger, false, "catalog cannot invent combustion engine")
equal(M.getTransmissionType(noMotor), "unknown", "catalog cannot invent motor transmission")

ADS_VehicleCatalog.vehicles = {[key] = {features = {harvest = {id = "forage", unloading = "blower"}}}}
local harvester = makeVehicle({spec_combine = {}, spec_dischargeable = {dischargeNodes = {{}}}})
equal(caps(harvester).harvestProfile.id, "forage", "catalog purpose")
equal(caps(harvester).harvestProfile.processing, "forageChopping", "purpose selects existing process")
equal(caps(harvester).harvestProfile.unloading, "blower", "catalog discharge mechanism")
local noDischarge = makeVehicle({spec_combine = {}})
equal(caps(noDischarge).harvestProfile.unloading, "none", "no discharge hardware")
equal(caps(makeVehicle()).harvestProfile, nil, "no invented harvester specialization")

-- Thermostat declaration changes selection only. The legacy call still uses year.
local function thermostatStep(kind)
    local debugData = {}
    local value = ADS_Thermal.getNewTermostatState(250, 85, 90, {}, 1, 2010, nil, 0, 1, debugData, kind)
    return value, debugData.kp
end
local ordinaryValue, ordinaryKp = thermostatStep(nil)
local electronicValue, electronicKp = thermostatStep("electronic")
equal(ordinaryValue, electronicValue, "legacy thermostat response unchanged")
equal(ordinaryKp, electronicKp, "legacy thermostat tuning unchanged")
local _, mechanicalKp = thermostatStep("mechanical")
equal(mechanicalKp, 0, "explicit mechanical branch despite recent year")

ADS_VehicleCatalog.vehicles = {}
equal(table.concat(componentIds(makeVehicle()), ","), baseComponents, "empty catalog restores ordinary construction")
-- Service hose defaults use actual resolved harvesting profiles and retain
-- per-fluid catalog/variant precedence. Modded machines follow the same rule.
do
    local function harvestMachine(purpose, features, extra)
        features = features or {}
        features.harvest = {id = purpose}
        ADS_VehicleCatalog.vehicles = {[key] = {features = features}}
        extra = extra or {}
        extra.spec_combine = {}
        return makeVehicle(extra)
    end
    for _, purpose in ipairs({"grain", "rice", "forage", "rootCrop", "vegetable", "sugarcane", "cotton", "generic"}) do
        local machine = harvestMachine(purpose)
        for _, fluid in ipairs({"motorOil", "coolant", "hydraulicOil"}) do
            equal(M.getHasDrainHose(machine, fluid), true, purpose .. " default hose " .. fluid)
        end
        equal(M.getHasDrainHose(machine, "transmissionHydraulicOil"), false, purpose .. " separate gearbox plug")
        equal(M.getHasDrainHose(machine, "battery"), false, "parts cannot become hose fluids")
    end
    local shared = harvestMachine("grain", {hydraulics = {sharedTransmissionCircuit = true}})
    equal(M.getHasDrainHose(shared, "transmissionHydraulicOil"), true, "common transmission/hydraulic tank uses a hose")
    local disabled = harvestMachine("forage", {servicePoints = {motorOilHose = false}})
    equal(M.getHasDrainHose(disabled, "motorOil"), false, "catalog false overrides the class default")
    equal(M.getHasDrainHose(disabled, "coolant"), true, "a per-fluid exception retains other hoses")
    ADS_VehicleCatalog.vehicles = {[key] = {
        features = {harvest = {id = "grain"}, servicePoints = {motorOilHose = true}},
        variants = {{configurations = {motor = 1}, features = {servicePoints = {motorOilHose = false}}}}
    }}
    equal(M.getHasDrainHose(makeVehicle({spec_combine = {}}), "motorOil"), false, "variant can disable a factory hose")
    local vine = harvestMachine("vine")
    equal(M.getHasDrainHose(vine, "motorOil"), false, "compact vine machinery has no class default")
    equal(M.getHasDrainHose(harvestMachine("vine", {servicePoints = {motorOilHose = true}}), "motorOil"), true,
        "a confirmed model can opt into a hose")
    local attached = harvestMachine("rootCrop")
    attached.spec_motorized = nil
    equal(M.getHasDrainHose(attached, "motorOil"), false, "a trailed harvester cannot inherit self-propelled hoses")
    ADS_VehicleCatalog.vehicles = {}
    local uncatalogued = makeVehicle({type = {name = "FS25_CustomHarvester"}, spec_combine = {}})
    equal(caps(uncatalogued).harvestProfile.id, "generic", "uncatalogued combine keeps its generic process")
    equal(M.getHasDrainHose(uncatalogued, "motorOil"), true, "uncatalogued mod combine inherits service hoses")
    for _, kind in ipairs({"tractor", "selfPropelledSprayer", "truck", "woodHarvester"}) do
        equal(M.getHasDrainHose(makeVehicle({type = {name = kind}}), "motorOil"), false, kind .. " outside harvesting defaults")
    end
    local mower = makeVehicle({type = {name = "selfPropelledMower"}, spec_mower = {}})
    equal(M.getHasDrainHose(mower, "motorOil"), true, "self-propelled mower engine hose")
    equal(M.getHasDrainHose(mower, "coolant"), true, "self-propelled mower coolant hose")
    local modMower = makeVehicle({type = {name = "CustomMower"}, spec_mower = {}, spec_enterable = {}})
    items[modMower.configFileName].categoryName = "mowers"
    AdvancedDamageSystem.initializeVehicleCapabilities(modMower)
    M.finalizeLoadedState(modMower)
    equal(M.getHasDrainHose(modMower, "hydraulicOil"), true, "modded drivable mower recognized by hardware and category")
    modMower.spec_enterable = nil
    equal(M.getHasDrainHose(modMower, "hydraulicOil"), false, "powered mounted mower is outside the class")
    -- The public hose entry point also checks the actual fluid systems.
    dofile("scripts/items/ADS_DrainHose.lua")
    local complete = harvestMachine("grain")
    ADS_Components.initializeState(complete)
    ADS_Components.finalizeLoadedState(complete)
    complete.spec_AdvancedDamageSystem.consumables = {
        motorOil = {level = 1}, coolant = {level = 1}, hydraulicOil = {level = 1}, transmissionHydraulicOil = {level = 1}
    }
    equal(ADS_DrainHose.hasHose(complete, "motorOil"), true, "public hose entry resolves the class default")
    complete.spec_AdvancedDamageSystem.consumables.motorOil = nil
    equal(ADS_DrainHose.hasHose(complete, "motorOil"), false, "missing fluid state has no usable hose")
    equal(ADS_DrainHose.hasHose(complete, "battery"), false, "public entry rejects non-fluid keys")
    ADS_VehicleCatalog.vehicles = {}
end

do
    local function makeHeuristicVehicle(category, year, extra)
        local motor = {peakMotorPower = (extra and extra.hp or 200) / 1.36, forwardGears = extra and extra.forwardGears}
        local v = {
            configFileName = "data/vehicles/mod/custom_" .. category .. ".xml",
            configurations = {motor = 1, design = 1},
            type = {name = extra and extra.typeName or "tractor"},
            spec_AdvancedDamageSystem = {},
            spec_motorized = extra and extra.spec_motorized or {},
            spec_wheels = {wheels = {{}}},
            spec_attacherJoints = {attacherJoints = extra and extra.joints or {{jointType = 1}}},
            getMotor = function() return motor end,
            getName = function() return "Heuristic Test" end,
            getFullName = function() return "Heuristic Test" end,
            getBrand = function() return 1 end,
            getTotalMass = function() return extra and extra.mass or 8 end,
            getOperatingTime = function() return 0 end,
            isServer = false
        }
        items[v.configFileName] = {
            categoryName = category,
            specs = {year = year, weight = (extra and extra.mass or 8) * 1000,
                power = extra and extra.hp or 200, transmission = extra and extra.transmission or {"Variable"}}
        }
        M.initializeState(v)
        AdvancedDamageSystem.initializeVehicleCapabilities(v)
        M.finalizeLoadedState(v)
        return v
    end

    local cvtLs = makeHeuristicVehicle("tractorsM", 2020, {transmission = {"Variable"}})
    equal(ADS_Hydraulic.getAutoThrottleEstimate(cvtLs, "loadSensing"), "proportional",
        "modern ECU + LS + CVT tractor estimates proportional")
    equal(ADS_Hydraulic.getAutoThrottleEstimate(cvtLs, "gear"), "none",
        "gear-pump CVT tractor estimates none")

    local psLs = makeHeuristicVehicle("tractorsM", 2020, {transmission = {"Powershift"}, forwardGears = {{ratio = 1}}})
    equal(ADS_Hydraulic.getAutoThrottleEstimate(psLs, "loadSensing"), "none",
        "modern ECU + LS + powershift tractor estimates none without catalog")

    local oldTractor = makeHeuristicVehicle("tractorsM", 1985, {transmission = {"Variable"}})
    equal(ADS_Hydraulic.getAutoThrottleEstimate(oldTractor, "loadSensing"), "none",
        "mechanical tractor without ECU estimates none")

    local modTele = makeHeuristicVehicle("telehandlers", 2020, {typeName = "telehandler", hp = 140})
    equal(ADS_Hydraulic.getAutoThrottleEstimate(modTele, "loadSensing"), "proportional",
        "modern ECU telehandler estimates proportional")

    local modHarvester = makeHeuristicVehicle("harvesters", 2020, {typeName = "combineDrivable", hp = 400})
    equal(ADS_Hydraulic.getAutoThrottleEstimate(modHarvester, "loadSensing"), "proportional",
        "modern ECU harvester estimates proportional")

    local modTruck = makeHeuristicVehicle("trucks", 2020, {typeName = "truck", hp = 450, mass = 10})
    equal(ADS_Hydraulic.getAutoThrottleEstimate(modTruck, "gear"), "stepped",
        "modern ECU truck estimates stepped")

    local elecLoader = makeHeuristicVehicle("wheelLoaders", 2023, {
        typeName = "loader", hp = 150, spec_motorized = {consumers = {{fillType = FillType.ELECTRICCHARGE}}}
    })
    equal(ADS_Hydraulic.getAutoThrottleEstimate(elecLoader, "loadSensing"), "proportional",
        "electric loader estimates proportional")

    local elecTruck = makeHeuristicVehicle("trucks", 2023, {
        typeName = "truck", hp = 450, mass = 10, spec_motorized = {consumers = {{fillType = FillType.ELECTRICCHARGE}}}
    })
    equal(ADS_Hydraulic.getAutoThrottleEstimate(elecTruck, "gear"), "stepped",
        "electric truck estimates stepped")
end

print("ADS_VehicleCatalogTest: PASS (" .. checks .. " checks)")
