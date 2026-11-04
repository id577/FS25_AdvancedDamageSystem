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
local function makeVehicle(extra)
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
    items[vehicle.configFileName] = {categoryName = "tractorsM", specs = {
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

-- Bundled product entries declare hydraulic data only, so construction
-- defaults of real machines are still unchanged by the catalog.
local reviewedMotorDrives = {
    ["basegame:data/vehicles/amazone/zats3200/zats3200.xml"] = true,
    ["basegame:data/vehicles/amazone/zgts10001/zgts10001.xml"] = true,
    ["basegame:data/vehicles/bredal/sg/sg.xml"] = true,
    ["basegame:data/vehicles/samsonAgro/us235/us235.xml"] = true,
    ["basegame:data/vehicles/jenz/cobraHybrid/cobraHybrid.xml"] = true
}
for identity, entry in pairs(ADS_VehicleCatalog.vehicles) do
    for group in pairs(entry.features or {}) do
        equal(group, "hydraulics", "bundled entry declares hydraulics only: " .. identity)
    end
    equal(entry.variants, nil, "bundled entry has no variants: " .. identity)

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
equal(ADS_VehicleCatalog.vehicles[key], nil, "fixture is not a product entry")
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
equal(caps(baseline).hasTurbocharger, true, "ordinary turbo")
local baseCapacities = baseline.spec_AdvancedDamageSystem.fluidCapacities
local baseGrade = M.getConsumableGrade(baseline, "airFilter")
local baseComponents = table.concat(componentIds(baseline), ",")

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
print("ADS_VehicleCatalogTest: PASS (" .. checks .. " checks)")
