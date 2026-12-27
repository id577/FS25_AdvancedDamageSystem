-- Hydraulic simulation: data precedence (console > catalog > XML > estimate),
-- both pump types, relief stall, lowering, flow sharing, the 200 ms update with
-- joint direction, and the debug view with its l10n keys.
-- Run: python tests/run_tests.py ADS_HydraulicTest.lua
local checks = 0
local function check(value, message)
    checks = checks + 1
    if not value then error(message, 2) end
end
local function equal(actual, expected, message)
    check(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, tolerance, message)
    check(math.abs(actual - expected) <= (tolerance or 0.001),
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
g_time = 0
Logging = {warning = function() end}
local translations = {}
do
    local file = assert(io.open("translations/l10n_en.xml", "r"))
    local xml = file:read("*a")
    file:close()
    for key, value in string.gmatch(xml, '<text name="([^"]+)" text="([^"]*)"') do
        translations[key] = value:gsub("&gt;", ">"):gsub("&lt;", "<"):gsub("&amp;", "&")
    end
end
g_i18n = {getText = function(_, key) return assert(translations[key], "missing l10n: " .. key) end}

local pumpResource = 1
AdvancedDamageSystem = {getVehicleCapability = function(vehicle, name)
    if name == "hasWheels" then return vehicle.hasCrawlerTracks ~= true end
    if name == "hasCrawlerTracks" then return vehicle.hasCrawlerTracks == true end
    return name == "hydraulicsEnabled" and vehicle.hydraulicsEnabled ~= false
end}
ADS_Components = {
    hasComponent = function(_, id) return id == "mainHydraulicPump" end,
    getComponentResource = function() return pumpResource end
}
ADS_VehicleState = {
    -- Rows here carry no geometry: the fallback share and the wheel contact rule.
    getRowHitchMass = function(row) return (row.supportWheelCount or 0) == 0 and row.mass or row.mass / 2 end,
    isRowHeldByHitch = function(row) return (row.supportWheelCount or 0) == 0 end,
    getWorkEquipmentLoadMass = function() return 0 end,
    getHitchLoadMass = function(object) return object.mass + (object.payload or 0) end
}
local factorValues = {heavyLift = 0.5}
ADS_Factors = {get = function(_, id) return factorValues[id] end}
-- Joints in front of the root node have positive z.
localToLocal = function(node) return 0, node.y or 0, node.z or -1 end
getWorldTranslation = function(node) return 0, node.y or 0, 0 end

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
for _, category in ipairs({"tractorsS", "tractorsM", "tractorsL", "planters", "seeders", "rootCrops", "loaders", "frontLoaders"}) do
    dofile("scripts/core/catalog/" .. category .. ".lua")
end
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_Hydraulic.lua")
local H = ADS_Hydraulic
local C = ADS_Config.HYDRAULICS.SIMULATION

local function makeTractor(configFileName, horsepower, massTonnes)
    local motor = {peakMotorPower = horsepower / 1.36, maxRpm = 2200, rpm = 2200}
    motor.getLastModulatedMotorRpm = function(self) return self.rpm end
    return {
        configFileName = configFileName, isServer = true, rootNode = {}, motorStarted = true,
        spec_AdvancedDamageSystem = {transmissionTemperature = 50, implements = {}},
        getMotor = function() return motor end, motor = motor,
        getTotalMass = function() return massTonnes end,
        getIsMotorStarted = function(self) return self.motorStarted end,
        getName = function() return "Tractor" end,
        getFullName = function() return "Tractor" end
    }
end
local function makeImplement(configFileName, massTonnes, extra)
    local object = {configFileName = configFileName, mass = massTonnes,
        getTotalMass = function() return massTonnes end,
        getFullName = function() return configFileName end}
    for key, value in pairs(extra or {}) do object[key] = value end
    return object
end
local function attach(tractor, object, row, jointDesc)
    local spec = tractor.spec_AdvancedDamageSystem
    spec.implementObjects = spec.implementObjects or {tractor}
    spec.implementParents = spec.implementParents or {}
    spec.implementJointDescs = spec.implementJointDescs or {}
    if #spec.implements == 0 then
        spec.implements[1] = {name = "Tractor", mass = tractor:getTotalMass(), isHead = true, supportWheelCount = 4}
    end
    local index = #spec.implements + 1
    row.name = row.name or object.configFileName
    row.mass = row.mass or object.mass
    row.supportWheelCount = row.supportWheelCount or 0
    spec.implements[index] = row
    spec.implementObjects[index] = object
    spec.implementParents[index] = tractor
    spec.implementJointDescs[index] = jointDesc
    return index
end

-- ----------------------------------------------------------
--                   DATA RESOLUTION
-- ----------------------------------------------------------

local fendt = makeTractor("data/vehicles/fendt/vario700/vario700.xml", 237, 7.98)
local pump = H.resolvePump(fendt)
equal(pump.type, "loadSensing", "Fendt pump type from catalog")
equal(pump.maxFlow, 165, "Fendt flow from catalog")
equal(pump.sources.maxFlow, "catalog:vehicle", "catalog source")
equal(pump.relief, C.RELIEF_PRESSURE_BAR.loadSensing, "undeclared relief uses the type default")
equal(pump.sources.relief, "estimate", "relief source")
equal(pump.rearLift, 11268, "rear lift capacity from catalog")
equal(pump.frontLift, 5404, "front lift capacity from catalog")

local rex = makeTractor("data/vehicles/landini/seriesREX4/seriesREX4.xml", 102, 2.8)
pump = H.resolvePump(rex)
equal(pump.type, "gear", "Rex 4 gear pump")
equal(pump.separateSteeringPump, true, "Rex 4 separate steering pump")

local unknown = makeTractor("data/vehicles/test/unknown.xml", 100, 4)
pump = H.resolvePump(unknown)
equal(pump.type, "gear", "small unknown tractor estimates a gear pump")
near(pump.maxFlow, C.FLOW_BASE_LPM + C.FLOW_PER_HP_LPM * 100, 0.01, "estimated flow from horsepower")
near(pump.rearLift, 4000 * C.LIFT_CAPACITY_PER_MASS.REAR, 0.01, "estimated rear lift from mass")
equal(H.resolvePump(makeTractor("data/vehicles/test/big.xml", 300, 10)).type, "loadSensing",
    "large unknown tractor estimates load sensing")

check(H.setOverride(unknown, "pumpFlowLpm", 70), "console override accepted")
pump = H.resolvePump(unknown)
equal(pump.maxFlow, 70, "console override wins")
equal(pump.sources.maxFlow, "console", "console source")
check(not H.setOverride(unknown, "pumpType", "piston"), "invalid pump type rejected")
check(not H.setOverride(unknown, "pumpFlowLpm", -5), "negative flow rejected")
check(not H.setOverride(unknown, "unknownField", 1), "unknown field rejected")
H.clearOverrides(unknown)
equal(H.resolvePump(unknown).sources.maxFlow, "estimate", "overrides cleared")

-- A pump read may reuse its nominal flow, but the next read must reflect
-- changes in the profile, fitted engine, lab and console immediately.
do
    local v = makeTractor("data/vehicles/test/flow.xml", 100, 4)
    local lookup, reads = ADS_VehicleProfile.getObjectCatalogValue, 0
    ADS_VehicleProfile.getObjectCatalogValue = function(object, path)
        if object == v and path == "hydraulics.pumpFlowLpm" then reads = reads + 1 end
        return lookup(object, path)
    end
    local first = H.resolvePump(v)
    equal(reads, 1, "one nominal pump lookup per resolution")
    equal(first.boomFlow, first.maxFlow * C.BOOM_DEMAND_SHARE, "estimated boom uses estimated flow")
    v.motor.peakMotorPower = 160 / 1.36
    local changed = H.resolvePump(v)
    check(changed.maxFlow > first.maxFlow, "pump estimate follows an engine change")
    equal(changed.boomFlow, changed.maxFlow * C.BOOM_DEMAND_SHARE, "updated boom estimate")
    v.adsHydraulicXmlValues = {pumpFlowLpm = 145}
    equal(H.resolvePump(v).boomFlow, 145 * C.BOOM_DEMAND_SHARE, "XML pump flow sizes the boom")
    check(H.setOverride(v, "pumpFlowLpm", 30), "temporary pump limit")
    v.adsHydraulicLabOverrides = {pumpFlowLpm = 20}
    local limited = H.resolvePump(v)
    equal(limited.maxFlow, 20, "lab override masks console")
    equal(limited.boomFlow, 145 * C.BOOM_DEMAND_SHARE, "temporary limit leaves nominal boom demand intact")
    v.adsHydraulicLabOverrides = nil
    local profile = v.spec_AdvancedDamageSystem.vehicleProfile
    profile.catalogValues["hydraulics.pumpFlowLpm"] = 175
    profile.catalogSources["hydraulics.pumpFlowLpm"] = "catalog:player"
    limited = H.resolvePump(v)
    equal(limited.maxFlow, 30, "removing lab override reveals console limit")
    equal(limited.boomFlow, 175 * C.BOOM_DEMAND_SHARE, "updated profile still sets nominal flow")
    v.adsHydraulicXmlValues.strokeFlowLpm = 44
    reads = 0
    equal(H.resolvePump(v).boomFlow, 44, "explicit boom flow takes priority")
    equal(reads, 0, "an overridden pump and an explicit boom need no nominal lookup")
    H.clearOverrides(v)
    equal(H.resolvePump(v).maxFlow, 175, "player configuration remains live")
    ADS_VehicleProfile.getObjectCatalogValue = lookup
end

local precea = makeImplement("data/vehicles/amazone/precea4500/precea4500.xml", 3.0)
local flow, source = H.getDataValue(precea, "motorFlowLpm")
equal(flow, 28, "implement catalog without ADS spec")
equal(source, "catalog:vehicle", "implement catalog source")
equal(precea.adsCatalogProfile.catalogMatched, true, "implement catalog cache")
equal(H.getDataValue(makeImplement("data/vehicles/test/plow.xml", 1), "motorFlowLpm"), nil,
    "unknown implement has no motor data")

-- ----------------------------------------------------------
--                   CIRCUIT SOLUTION
-- ----------------------------------------------------------

local operating = {rpm = 2200, oilTemperature = 50, pumpWear = 0}
local gearPump = {type = "gear", maxFlow = 60, relief = 190, ratedRpm = 2200}
local lsPump = {type = "loadSensing", maxFlow = 150, relief = 200, ratedRpm = 2200}

local heat = ADS_Config.THERMAL.HYDRAULIC
local function totalHeat(state) return state.pumpHeat + state.spillHeat + state.loweringHeat end
local state = H.solve(lsPump, {}, operating)
equal(state.pressure, C.STANDBY_PRESSURE_BAR, "LS idles at standby")
equal(state.pumpFlow, 0, "LS delivers nothing without demand")
state = H.solve(gearPump, {}, operating)
check(state.pumpFlow > 55, "gear pump always circulates its flow")
check(state.pressure < 20, "open centre circulates at low pressure")
near(totalHeat(state), heat.PUMP_IDLE, 1e-9, "warm unloaded circulation costs only pump background")

local function consumer(required, demand, direction, loadPressure)
    return {name = "test", functionId = "lift", direction = direction or "up", required = required,
        demand = demand, delivered = 0, loadPressure = loadPressure or 0}
end
state = H.solve(gearPump, {consumer(250, 40)}, operating)
equal(state.isReliefOpen, true, "load above relief opens the valve")
equal(state.pressure, 190, "pressure held at relief")
equal(state.consumers[1].delivered, 0, "overloaded lift stalls")
near(state.reliefFlow, state.availableFlow, 0.001, "gear pump spills the whole flow over relief")
near(state.spillHeat, heat.OVERLOAD_SPILL_HEAT * state.reliefFlow / gearPump.maxFlow, 0.001, "relief heats by spilled flow share")
check(totalHeat(state) > 1, "sustained full-flow relief exceeds nominal cooling")
local gearStallHeat = totalHeat(state)
state = H.solve(lsPump, {consumer(250, 40)}, operating)
equal(state.pumpFlow, 0, "LS pump cuts off at relief")
equal(state.spillHeat, 0, "LS cut-off spills nothing over relief")
check(totalHeat(state) > 0 and totalHeat(state) < gearStallHeat * 0.3, "LS cut-off only feeds the pump losses")

state = H.solve(lsPump, {consumer(120, 40)}, operating)
equal(state.isReliefOpen, false, "load below relief")
near(state.consumers[1].delivered, 40, 0.001, "demand met")
check(state.pressure > 120 and state.pressure < 150, "LS pressure = load + margin + line loss")

state = H.solve(lsPump, {consumer(C.LOWERING_PRESSURE_BAR, 40, "down", 150)}, operating)
check(state.pressure < 60, "lowering runs at low pump pressure")
near(state.loweringHeat, heat.LOWERING_HEAT * (150 / 200) ^ 3, 0.001, "lowering follows cubed load at full stroke speed")
equal(state.spillHeat, 0, "return flow is not counted again as relief")
local slowLower = consumer(C.LOWERING_PRESSURE_BAR, 40, "down", 150)
slowLower.loweringSpeed = 0.25
near(H.solve(lsPump, {slowLower}, operating).loweringHeat, state.loweringHeat * 0.25, 1e-9, "slow lowering releases heat more slowly")
slowLower.isActive = false
equal(H.solve(lsPump, {slowLower}, operating).loweringHeat, 0, "no lowering heat after motion ends")
local light = H.solve(lsPump, {consumer(C.LOWERING_PRESSURE_BAR, 40, "down", 20)}, operating)
near(light.loweringHeat, 0.6 * 0.1 ^ 3, 1e-9, "light lowering has no artificial threshold")
-- Same duty on geometrically scaled machines, including almost all flow
-- bypassing a slowly raised load. This is the adverse normal case for gear pumps.
for _, kind in ipairs({"gear", "loadSensing"}) do
    for _, demand in ipairs({0.001, 0.1, 0.65, 1}) do
        local reference
        for _, nominal in ipairs({50, 140, 600}) do
            local sized = {type = kind, relief = 200, maxFlow = nominal, ratedRpm = 2200}
            local sample = H.solve(sized, {consumer(140, nominal * demand)}, operating)
            check(sample.totalHeat <= 0.60, "70% load stays within 60% of reference cooling")
            if reference then near(sample.totalHeat, reference, 1e-9, "scaling all flows preserves heat") end
            reference = sample.totalHeat
        end
    end
end
local lifting = H.solve(gearPump, {consumer(100, 40)}, operating)
check(lifting.spillHeat > 0 and lifting.pressure >= 100 + C.VALVE_PRESSURE_DROP_BAR, "open-centre lift bypasses unused flow")

operating.rpm = 900
state = H.solve(gearPump, {consumer(100, 40), consumer(80, 30)}, operating)
check(state.saturation > 1, "low rpm cannot meet two functions")
near(state.consumers[1].delivered / 40, state.consumers[2].delivered / 30, 0.001, "shortage shared by demand")
local steering = consumer(80, 10)
steering.isPriority = true
state = H.solve(gearPump, {consumer(100, 40), steering}, operating)
near(steering.delivered, 10, 0.001, "priority steering is served first")
operating.rpm = 2200

check(H.getViscosityRatio(0) > H.getViscosityRatio(50) and H.getViscosityRatio(90) < 1, "viscosity falls with heat")
check(H.getVolumetricEfficiency(1, 0.3, 0) < H.getVolumetricEfficiency(1, 1, 0), "thin oil leaks more")
check(H.getVolumetricEfficiency(1, 1, 0.8) < H.getVolumetricEfficiency(1, 1, 0), "worn pump leaks more")
-- Pump wear and failure: leakage grows with pressure, delivery loss at any pressure.
local healthyLight = H.solve(gearPump, {consumer(40, 60)}, {rpm = 2200, oilTemperature = 50})
local wornLight = H.solve(gearPump, {consumer(40, 60)}, {rpm = 2200, oilTemperature = 50, pumpLeakage = 0.3})
local healthyHeavy = H.solve(gearPump, {consumer(170, 60)}, {rpm = 2200, oilTemperature = 50})
local wornHeavy = H.solve(gearPump, {consumer(170, 60)}, {rpm = 2200, oilTemperature = 50, pumpLeakage = 0.3})
check(healthyLight.availableFlow - wornLight.availableFlow < healthyHeavy.availableFlow - wornHeavy.availableFlow,
    "a worn pump loses more delivery under heavy load")
check(wornHeavy.pumpHeat > healthyHeavy.pumpHeat, "a worn pump heats the oil more")
local failing = H.solve(gearPump, {consumer(40, 60)}, {rpm = 2200, oilTemperature = 50, deliveryLoss = 0.4})
near(failing.availableFlow, healthyLight.availableFlow * 0.6, 0.01, "a failing pump loses delivery at any pressure")
local dead = H.solve(gearPump, {consumer(40, 60)}, {rpm = 2200, oilTemperature = 50, deliveryLoss = 1})
equal(dead.availableFlow, 0, "a failed pump delivers nothing")
local cold = H.solve(lsPump, {consumer(100, 100)}, {rpm = 2200, oilTemperature = -10, pumpWear = 0})
local warm = H.solve(lsPump, {consumer(100, 100)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0})
check(cold.pressure > warm.pressure, "cold oil raises line losses")

-- Cold oil: thick oil fills the pump incompletely, more at high rpm.
local COLD = C.OIL.COLD
equal(H.getSuctionFill(1, 1), 1, "warm oil fills the pump")
equal(H.getSuctionFill(COLD.FULL_FILL_VISCOSITY_RATIO, 1), 1, "no loss up to the full fill viscosity")
near(H.getSuctionFill(COLD.MIN_FILL_VISCOSITY_RATIO, 1), COLD.MIN_FILL, 0.0001, "minimum fill at rated rpm")
check(H.getSuctionFill(8, 0.4) > H.getSuctionFill(8, 1), "low rpm fills thick oil better")
local frozen = H.solve(gearPump, {consumer(100, 55)}, {rpm = 2200, oilTemperature = -5, pumpWear = 0})
local warmGear = H.solve(gearPump, {consumer(100, 55)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0})
check(frozen.availableFlow < warmGear.availableFlow * 0.6, "frozen oil starves the pump")
check(frozen.consumers[1].delivered < 55, "frozen oil slows the stroke")
equal(frozen.isColdLimited, true, "starved function with thick oil flags cold oil")
equal(warmGear.isColdLimited, false, "warm oil never flags cold oil")
local frozenIdle = H.solve(gearPump, {}, {rpm = 2200, oilTemperature = -5, pumpWear = 0})
equal(frozenIdle.isColdLimited, false, "idle hydraulics never flag cold oil")
local slowWarm = H.solve(gearPump, {consumer(100, 55)}, {rpm = 800, oilTemperature = 50, pumpWear = 0})
equal(slowWarm.isColdLimited, false, "low rpm shortage with warm oil is not a cold warning")

-- ----------------------------------------------------------
--                       UPDATE
-- ----------------------------------------------------------

-- Rex 4 lifting a 2.2 t mounted plough, 2.7 t rear capacity, Precea fan running.
rex.spec_AdvancedDamageSystem.chassisSteerState = {isMoving = true, rateFactor = 1}
local plough = makeImplement("data/vehicles/test/plough.xml", 2.2)
local joint = {moveAlpha = 0.5, lowerAlpha = 1, upperAlpha = 0, moveDown = false, moveTime = 3000,
    jointTransform = {z = -2}, isMoving = true}
attach(rex, plough, {workSource = "hitch"}, joint)
H.update(rex, 200)
state = H.getState(rex)
equal(#state.consumers, 1, "hitch only: separate steering pump draws nothing from the main pump")
local lift = state.consumers[1]
equal(lift.functionId, "lift", "hitch stroke is a lift consumer")
equal(lift.direction, "up", "lowering command off means lifting")
equal(lift.capacityKg, 2700, "rear capacity from the Rex 4 catalog")
near(lift.required, 190 * 2200 / 2700, 0.01, "pressure follows load / capacity")

joint.moveAlpha = 0.6
joint.moveDown = false
H.update(rex, 200)
equal(H.getState(rex).consumers[1].direction, "down", "alpha toward lowerAlpha means lowering")
local lowering = H.getState(rex).consumers[1]
near(lowering.demand, lowering.returnFlow * C.LOWERING_FLOW_SHARE.LIFT, 0.001, "a lowering hitch asks the pump for a small share only")
local heating = H.solve(gearPump, {{name = "t", functionId = "lift", direction = "down", required = 15, demand = 4,
    returnFlow = 40, delivered = 0, loadPressure = 100}}, {rpm = 2200, oilTemperature = 50, pumpWear = 0})
near(heating.loweringHeat, heat.LOWERING_HEAT * (100 / gearPump.relief) ^ 3, 0.001, "valve heat follows the returning oil, not the pump flow")

plough.mass = 3.0
rex.spec_AdvancedDamageSystem.implements[2].mass = 3.0
joint.moveAlpha = 0.5
H.update(rex, 200)
H.update(rex, 200)
state = H.getState(rex)
equal(state.isReliefOpen, true, "lifting beyond capacity opens the relief valve")
near(state.reliefSeconds, 0.4, 0.0001, "relief time accumulates over updates")

local preceaIndex = attach(rex, precea, {workSource = nil})
precea.getIsTurnedOn = function() return true end
H.update(rex, 200)
state = H.getState(rex)
local motor
for _, entry in ipairs(state.consumers) do if entry.functionId == "motor" then motor = entry end end
check(motor ~= nil, "turned-on catalog implement runs its motor")
equal(motor.demand, 28, "motor demand from catalog")
precea.getIsTurnedOn = function() return false end
H.update(rex, 200)
for _, entry in ipairs(H.getState(rex).consumers) do
    check(entry.functionId ~= "motor", "switched-off motor draws nothing")
end
check(preceaIndex == 3, "implement index")

-- Exercise the tractor circuit for every catalog drill, including those
-- with no declared motor flow. A combined rating is consumed exactly once.
do
    local totals = {hydraulic = 0, other = 0, hoppers = 0}
    local function verify(drill, expected, label)
        local tractor = makeTractor("data/vehicles/test/seedCarrier.xml", 200, 8)
        attach(tractor, drill, {})
        local active = true
        drill.getIsTurnedOn = function() return active end
        local function demand()
            H.update(tractor, 200)
            local amount = 0
            for _, entry in ipairs(H.getState(tractor).consumers) do
                if entry.functionId == "motor" then amount = amount + entry.demand end
            end
            return amount
        end
        equal(demand(), expected, label .. " running")
        active = false
        equal(demand(), 0, label .. " off")
        if drill.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.isFrontHopper then return end
        drill.spec_sowingMachine = {needsActivation = false, isWorking = true}
        equal(demand(), expected, label .. " automatic engagement")
        drill.spec_sowingMachine.isWorking = false
        equal(demand(), 0, label .. " automatic disengagement")
    end
    for identity, profile in pairs(ADS_VehicleCatalog.vehicles) do
        local seed = profile.features and profile.features.seeding
        if seed ~= nil then
            local drill = makeImplement(identity:gsub("^basegame:", ""), 3, {
                spec_AdvancedDamageSystemImplement = {implementCapabilities = {seeding = seed}}
            })
            local rated = profile.features.hydraulics and profile.features.hydraulics.motorFlowLpm
            local expected = 0
            if seed.fanDrive == "hydraulic" or seed.meterDrive == "hydraulic" then
                local group = seed.isFrontHopper and "hoppers" or "hydraulic"
                totals[group] = totals[group] + 1
                expected = rated or (C.SEEDER_MOTOR.FAN_LPM
                    + (seed.meterDrive == "hydraulic" and C.SEEDER_MOTOR.METER_LPM or 0))
            else
                totals.other = totals.other + 1
                equal(rated, nil, identity .. " no phantom rating")
            end
            verify(drill, expected, identity)
        end
    end
    equal(totals.hydraulic, 16, "catalog hydraulic drills")
    equal(totals.hoppers, 3, "catalog hydraulic front hoppers")
    equal(totals.other, 6, "catalog drills without onboard hydraulic drives")

    local seed = {fanDrive = "none", meterDrive = "hydraulic"}
    local drill = makeImplement("data/vehicles/test/seed.xml", 2, {
        spec_AdvancedDamageSystemImplement = {implementCapabilities = {seeding = seed}}
    })
    verify(drill, C.SEEDER_MOTOR.METER_LPM, "meter only")
    drill.adsHydraulicXmlValues = {motorFlowLpm = 37, strokeFlowLpm = 29}
    seed.fanDrive = "hydraulic"
    verify(drill, 37, "combined XML rating")
    seed.fanDrive, seed.meterDrive = "mechanical", "electric"
    verify(drill, 0, "inactive XML rating")
    equal(H.getDataValue(drill, "strokeFlowLpm"), 29, "folding still available")
    H.setOverride(drill, "motorFlowLpm", 80)
    verify(drill, 0, "console flow cannot install a hydraulic motor")
end

-- Only directly mounted headers with a combine-powered motor draw steady flow.
do
dofile("scripts/core/ADS_Headers.lua")
local R = C.REEL_MOTOR
local function makeHeader(kind, hasHydraulicDrive, width)
    local header = makeImplement("data/vehicles/test/" .. kind .. ".xml", 2.5, {
        spec_cutter = {}, spec_AdvancedDamageSystemImplement = {
            implementCapabilities = {header = {kind = kind, hasHydraulicDrive = hasHydraulicDrive}}
        },
        getIsTurnedOn = function() return true end,
        getAttacherVehicle = function() return rex end
    })
    if width ~= nil then header.spec_workArea = {workAreas = {{workWidth = width}}} end
    return header
end
local grainHeader = makeHeader("auger", true, 9)
near(H.getReelMotorFlow(grainHeader), R.BASE_LPM + R.PER_METER_LPM * 9, 0.001, "a grain header runs its reel")
local cornHeader = makeHeader("corn", false, 6)
equal(H.getReelMotorFlow(cornHeader), nil, "a mechanically driven corn header has no reel")
cornHeader.adsHydraulicXmlValues = {motorFlowLpm = 37}
H.setOverride(cornHeader, "motorFlowLpm", 80)
equal(H.getDataValue(cornHeader, "motorFlowLpm"), nil, "a flow override cannot install a motor")
local narrow = makeHeader("auger", true)
near(H.getReelMotorFlow(narrow), R.BASE_LPM + R.PER_METER_LPM * R.DEFAULT_WIDTH_M, 0.001,
    "without a work area the default width counts")
equal(H.getReelMotorFlow(makeImplement("data/vehicles/test/plow.xml", 1)), nil, "no cutter, no reel")

rex.spec_combine = {attachedCutters = {[grainHeader] = true, [cornHeader] = true}}
local headerIndex = attach(rex, grainHeader, {workSource = nil})
local cornIndex = attach(rex, cornHeader, {workSource = nil})
rex.motorStarted = true
H.update(rex, 200)
local function countMotors(object)
    local count, motor = 0, nil
    for _, consumer in ipairs(H.getState(rex).consumers) do
        if consumer.functionId == "motor" and consumer.object == object then
            count, motor = count + 1, consumer
        end
    end
    return count, motor
end
local count, reel = countMotors(grainHeader)
equal(count, 1, "a turned-on grain header draws its reel once")
equal(reel ~= nil and reel.flowSource, "estimate, reel", "the reel flow is marked as an estimate")
equal(countMotors(cornHeader), 0, "a turned-on mechanical header draws no motor flow")
grainHeader.getAttacherVehicle = function() return {} end
H.update(rex, 200)
equal(countMotors(grainHeader), 0, "a header on a carrier draws no flow from its towing combine")

local rexSpec = rex.spec_AdvancedDamageSystem
for _, list in ipairs({rexSpec.implements, rexSpec.implementObjects, rexSpec.implementParents, rexSpec.implementJointDescs}) do
    list[headerIndex], list[cornIndex] = nil, nil
end
rex.spec_combine = nil
H.update(rex, 200)
end

rex.motorStarted = false
H.update(rex, 200)
state = H.getState(rex)
equal(state.isRunning, false, "engine off")
equal(state.pumpFlow, 0, "no flow without engine")
equal(#state.consumers, 0, "no consumers without engine")
rex.motorStarted = true

local client = makeTractor("data/vehicles/test/client.xml", 100, 4)
client.isServer = false
H.update(client, 200)
equal(H.getState(client), nil, "clients do not simulate")

-- ----------------------------------------------------------
--                     DEBUG VIEW
-- ----------------------------------------------------------

dofile("gui/hud/ADS_DebugPanel.lua")
local function upvalue(fn, wanted)
    local index = 1
    while true do
        local name, value = debug.getupvalue(fn, index)
        if name == nil then error("missing upvalue: " .. wanted) end
        if name == wanted then return value end
        index = index + 1
    end
end
local buildView = upvalue(ADS_DebugPanel.drawActiveVehicleHUD, "buildHydraulicsDebugView")
local drawView = upvalue(ADS_DebugPanel.drawActiveVehicleHUD, "drawHydraulicsSection")
getTextWidth = function(size, text) return size * #text * 0.5 end

-- Every function and direction label is translated.
for _, functionId in pairs(H.FUNCTIONS) do g_i18n:getText("ads_debug_hy_fn_" .. functionId) end
for _, direction in pairs(H.DIRECTIONS) do g_i18n:getText("ads_debug_hy_dir_" .. direction) end
for _, pumpType in pairs(H.PUMP_TYPES) do g_i18n:getText("ads_debug_hy_type_" .. pumpType) end

plough.mass = 1.0
rex.spec_AdvancedDamageSystem.implements[2].mass = 1.0
H.update(rex, 200)
local view = buildView(rex)
check(view.lineCount >= 8, "view has pump, bars, consumer and note rows")
local loadRow
for _, row in ipairs(view.rows) do
    for _, entry in ipairs(row.entries or {}) do
        if type(entry.value) == "string" and entry.value:find("1000 / 2700", 1, true) then loadRow = entry.value end
    end
end
check(loadRow ~= nil, "rear hitch load against its capacity is shown")
local texts, rectangles = 0, 0
drawView({x = 0, topY = 1, width = 0.6, textSize = 0.012, lineHeight = 0.012,
    queueText = function(_, _, _, value) texts = texts + 1; check(type(value) == "string", "text row") end,
    queueRectangle = function() rectangles = rectangles + 1 end}, view)
check(texts > view.lineCount and rectangles >= 6, "rows and bars drawn")
equal(buildView(client).lineCount, 1, "client shows the server-only note")
equal(buildView(makeTractor("data/vehicles/test/none.xml", 100, 4)).lineCount, 1,
    "vehicle without state shows a note")

-- Only rows for what the machine has: hitch sides, its own boom.
local function viewLabels(target)
    local labels, consumerRows = {}, {}
    for _, row in ipairs(buildView(target).rows) do
        for _, entry in ipairs(row.entries or {}) do labels[entry.label] = entry.value end
        if row.kind == "consumer" then consumerRows[#consumerRows + 1] = row end
    end
    return labels, consumerRows
end
local function label(key) return g_i18n:getText("ads_debug_hy_" .. key) end
local labels, consumerRows = viewLabels(rex)
check(labels[label("lift_rear")] ~= nil and labels[label("load_rear")] ~= nil, "rear hitch rows while it lifts")
check(labels[label("lift_boom")] == nil and labels[label("boom_flow")] == nil and labels[label("load_boom")] == nil,
    "a tractor without its own boom or loader shows no boom rows")
check(labels[label("steer_axle")] ~= nil, "steered axle load has its own row")
check(#consumerRows > 0 and consumerRows[1].source ~= nil and not consumerRows[1].text:find("estimate", 1, true),
    "consumer flow source is a tag, not text")
local originalLocalToLocal = localToLocal
localToLocal = function(node) return 0, 0, node.z end
local frontOnly = makeTractor("data/vehicles/test/front.xml", 100, 4)
frontOnly.spec_attacherJoints = {attacherJoints = {{jointTransform = {z = 2}, allowsLowering = true},
    {jointTransform = {z = -2}, allowsLowering = false}}}
H.update(frontOnly, 200)
labels = viewLabels(frontOnly)
check(labels[label("lift_front")] ~= nil and labels[label("load_front")] ~= nil, "front hitch rows from the joints")
check(labels[label("lift_rear")] == nil and labels[label("load_rear")] == nil, "a fixed rear hitch shows no lift rows")
local originalHasOwnBoom = H.hasOwnBoom
H.hasOwnBoom = function() return true end
labels = viewLabels(frontOnly)
check(labels[label("lift_boom")] ~= nil and labels[label("boom_flow")] ~= nil and labels[label("load_boom")] == "--",
    "a machine with its own boom shows its capacity, flow and load")
H.hasOwnBoom, localToLocal = originalHasOwnBoom, originalLocalToLocal
check(not g_i18n:getText("ads_debug_hy_note"):find("not affected", 1, true), "the note no longer denies wear")

-- ----------------------------------------------------------
--                   CONSOLE COMMAND
-- ----------------------------------------------------------

Event = {new = function(meta) return setmetatable({}, meta) end}
function Class(class) return {__index = class} end
function InitEventClass() end
function addConsoleCommand() end
g_currentMission = {isMasterUser = true, getIsServer = function() return true end}
g_localPlayer = {getCurrentVehicle = function() return rex end}
dofile("scripts/ADS_Utils.lua")
dofile("scripts/events/ADS_ConsoleCommandEvent.lua")
dofile("scripts/ADS_ConsoleCommands.lua")
local printed = {}
local originalPrint = print
print = function(text) printed[#printed + 1] = tostring(text) end
local commands = AdvancedDamageSystem.ConsoleCommands
commands:hydraulicSim()
commands:hydraulicSim("set", "pumpFlowLpm", "abc")
commands:hydraulicSim("set", "motorFlowLpm", "40", "3")
local preceaFlow = H.getDataValue(precea, "motorFlowLpm")
commands:hydraulicSim("set pumpFlowLpm 64")
local rexFlow = H.getState(rex).pump.maxFlow
commands:hydraulicSim("reset")
print = originalPrint
local output = table.concat(printed, "\n")
check(output:find("fraction of reference cooling", 1, true) and not output:find(" kW", 1, true), "heat is reported against the cooler budget")
check(output:find("pump: gear", 1, true) ~= nil, "info prints the pump")
check(output:find("Usage", 1, true) ~= nil, "invalid value prints usage")
equal(preceaFlow, 40, "set on an implement row")
equal(rexFlow, 64, "set on the machine refreshes the state")
equal(H.getState(rex).pump.maxFlow, 50, "reset restores catalog data")
equal(H.getDataValue(precea, "motorFlowLpm"), 28, "reset clears implement values")

-- ----------------------------------------------------------
--                    SPEED FROM FLOW
-- ----------------------------------------------------------

local function mover(id, demand, active, required)
    return {name = id, functionId = id, direction = "neutral", required = required or 60, demand = demand,
        delivered = 0, loadPressure = 0, isActive = active}
end
local FS = ADS_Config.HYDRAULICS.SIMULATION.FLOW_SPEED
local full = {rpm = 2200, oilTemperature = 50, pumpWear = 0}
state = H.solve(gearPump, {mover("lift", 20, true), mover("fold", 20, false)}, full)
equal(state.flowRatios.lift, 1, "enough flow runs at full speed")
state = H.solve(gearPump, {mover("lift", 100, true)}, full)
near(state.flowRatios.lift, state.availableFlow / 100, 0.001, "short flow slows the stroke by delivered / demand")
state = H.solve(gearPump, {mover("lift", 100, true)}, {rpm = 100, oilTemperature = 50, pumpWear = 0})
equal(state.flowRatios.lift, FS.MIN_RATIO, "starved stroke never drops below the minimum speed")
state = H.solve(gearPump, {mover("lift", 40, true), mover("cylinders", 40, true)}, full)
near(state.flowRatios.cylinders, state.availableFlow / 80, 0.001, "moving functions share the flow")
state = H.solve(gearPump, {mover("lift", 40, true), mover("fold", 40, false)}, full)
near(state.flowRatios.fold, state.availableFlow / 80, 0.001, "an idle function is judged as if it moved with the active ones")
state = H.solve(gearPump, {mover("lift", 40, true, 250)}, full)
equal(state.flowRatios.lift, 0, "overloaded stroke does not move")
for id, source in pairs({lift = "JMZ", tipping = "VTC"}) do
    local manual, native = mover(id, 100, true, 250), mover(id, 20, true)
    manual.manualSource = source
    local mixed = H.solve(gearPump, {manual, native}, full)
    equal(mixed.isOverloaded, true, source .. " overload still opens the relief")
    equal(manual.delivered, 0, source .. " stalled stroke gets no oil")
    equal(native.delivered, 20, source .. " independent native stroke gets oil")
    equal(mixed.flowRatios[id], 1, source .. " does not lock a native command")
    manual.required = 60
    mixed = H.solve(gearPump, {manual, native}, full)
    near(mixed.flowRatios[id], mixed.availableFlow / 120, 0.001, source .. " moving strokes share the pump")
end
state = H.solve(gearPump, {mover("motor", 40, true, 250)}, full)
equal(state.flowRatios.motor, 0, "stalled motor stops")
state = H.solve(gearPump, {mover("lift", 20, false, 250)}, full)
equal(state.flowRatios.lift, 1, "an idle overloaded stroke does not slow the next command")

state = H.solve(gearPump, {mover("lift", 40, false, 150)}, full)
equal(state.demandFlow, 0, "a function that does not move asks for no flow")
check(state.pressure < 20, "an idle hitch leaves the open-centre pump circulating")
equal(state.consumers[1].potentialDemand, 40, "the idle function keeps what it would ask for")
equal(state.isReliefOpen, false, "an idle overloaded hitch does not open the relief valve")
check(totalHeat(state) < 0.1, "holding a load makes no flow heat")

equal(H.getMotorSpeedFactor(1), 1, "no slowdown with full flow")
equal(H.getMotorSpeedFactor(FS.MOTOR_FULL_RATIO), 1, "no slowdown at the full ratio")
equal(H.getMotorSpeedFactor(FS.MOTOR_STOP_RATIO), FS.MOTOR_MIN_SPEED_FACTOR, "minimum speed at the stop ratio")
equal(H.getMotorSpeedFactor(0), FS.MOTOR_MIN_SPEED_FACTOR, "minimum speed below the stop ratio")
near(H.getMotorSpeedFactor(0.65), (1 + FS.MOTOR_MIN_SPEED_FACTOR) / 2, 0.0001, "linear between the ratios")

-- Synchronized steps: round trip through a fake stream, plain defaults.
local function makeStream()
    local stream = {values = {}, position = 1}
    streamWriteUIntN = function(s, value, bits) table.insert(s.values, value) end
    streamReadUIntN = function(s, bits) s.position = s.position + 1; return s.values[s.position - 1] end
    streamWriteBool = function(s, value) table.insert(s.values, value) end
    streamReadBool = function(s) s.position = s.position + 1; return s.values[s.position - 1] end
    return stream
end
local steps = H.getFlowRatio(rex, "lift")
equal(steps, 1, "unrestricted vehicle runs at full speed")
rex.spec_AdvancedDamageSystem.hydraulicFlowSteps = {10, 20, 4, 2, 0}
rex.spec_AdvancedDamageSystem.hydraulicColdLimited = true
local stream = makeStream()
H.writeFlowSteps(rex, stream)
rex.spec_AdvancedDamageSystem.hydraulicFlowSteps = nil
rex.spec_AdvancedDamageSystem.hydraulicColdLimited = nil
H.readFlowSteps(rex, stream)
equal(H.getIsColdLimited(rex), true, "cold oil flag survives the stream")
equal(stream.position, #stream.values + 1, "stream read consumes exactly what was written")
rex.spec_AdvancedDamageSystem.hydraulicColdLimited = false
equal(H.getFlowRatio(rex, "lift"), 0.5, "lift ratio survives the stream")
equal(H.getFlowRatio(rex, "plowRotation"), 0.2, "turnover ratio survives the stream")
equal(H.getFlowRatio(rex, "motor"), 0, "motor ratio survives the stream")
rex.spec_AdvancedDamageSystem.hydraulicFlowSteps = nil

-- Warnings from the synchronized ratios.
local ratiosSpec = rex.spec_AdvancedDamageSystem
ratiosSpec.hydraulicFlowSteps = {20, 20, 20, 20, 8}
equal(H.getFlowWarning(rex), "ads_spec_hydraulic_flow_critical", "motor at its stop ratio warns critically")
ratiosSpec.hydraulicFlowSteps = {20, 20, 20, 20, 14}
equal(H.getFlowWarning(rex), "ads_spec_hydraulic_flow_low_motor", "reduced motor flow warns")
ratiosSpec.hydraulicColdLimited = true
equal(H.getFlowWarning(rex), "ads_spec_hydraulic_oil_cold", "cold oil explains the shortage")
ratiosSpec.hydraulicColdLimited = false
ratiosSpec.hydraulicFlowSteps = {4, 20, 20, 20, 20}
local savedJoints = rex.spec_attacherJoints
rex.spec_attacherJoints = {attacherJoints = {{isMoving = true}}}
equal(H.getFlowWarning(rex), nil, "slow strokes never raise a warning")
rex.spec_attacherJoints = savedJoints
ratiosSpec.hydraulicFlowSteps = nil
equal(H.getFlowWarning(rex), nil, "healthy flow does not warn")

-- Motor speed limit: only the starved implement's working limit is lowered.
precea.getIsTurnedOn = function() return true end
H.update(rex, 200)
precea.getSpeedLimit = function() return 15 end
local limited = H.limitWorkingSpeed(rex, 15)
check(limited <= 15, "speed limit never rises")
H.getState(rex).flowRatios.motor = 0.5
equal(H.limitWorkingSpeed(rex, 20), 15 * FS.MOTOR_MIN_SPEED_FACTOR, "starved motor lowers the working speed limit")
H.getState(rex).flowRatios.motor = 1
equal(H.limitWorkingSpeed(rex, 20), 20, "healthy flow leaves the limit alone")
precea.getIsTurnedOn = function() return false end

-- The motor consumer can be the self-propelled machine whose limit is being computed.
Vehicle = {DAMAGED_SPEEDLIMIT_REDUCTION = 0.3}
local baler = {
    working = true,
    getSpeedLimit = function() error("self motor re-entered getSpeedLimit") end,
    doCheckSpeedLimit = function(self) return self.working end,
    getRawSpeedLimit = function() return 15 end,
    getVehicleDamage = function() return 0.5 end
}
baler.spec_AdvancedDamageSystem = {hydraulicState = {
    flowRatios = {motor = 0.5}, consumers = {{functionId = H.FUNCTIONS.MOTOR, object = baler}}
}}
near(H.limitWorkingSpeed(baler, 12.75), 12.75 * FS.MOTOR_MIN_SPEED_FACTOR, nil,
    "self motor scales the machine's damage-adjusted working limit")
equal(H.limitWorkingSpeed(baler, 2), 2, "self motor does not scale a lower attachment limit")
baler.working = false
equal(H.limitWorkingSpeed(baler, 20), 20, "self motor leaves the limit alone outside work")

-- ----------------------------------------------------------
--                       STEERING
-- ----------------------------------------------------------

local SC = C.STEERING
-- Pressure: front axle load against its rating, more at standstill, front loads add, raised rear loads relieve.
local steerTractor = makeTractor("data/vehicles/test/steer.xml", 100, 6)
local ownShare = SC.RATED_PRESSURE_BAR * SC.FRONT_AXLE_SHARE / SC.FRONT_AXLE_RATED_SHARE
near(H.getSteeringPressure(steerTractor, {}, 0), ownShare, 0.001, "standstill turns the own axle share")
near(H.getSteeringPressure(steerTractor, {}, SC.FULL_SPEED_KPH), ownShare / SC.STANDSTILL_FACTOR, 0.001, "moving eases the tyres")
check(ownShare < SC.RELIEF_BAR * 0.6, "an unladen tractor steers well below the relief at standstill")
local frontWeight = {isFrontLoad = true, loadKg = 650}
local weighted = H.getSteeringPressure(steerTractor, {frontWeight}, 0)
check(weighted > ownShare and weighted < SC.RELIEF_BAR * 0.85, "a front weight raises the pressure, far from the relief")
local rearPlanter = {functionId = "lift", isHolding = true, loadKg = 2700}
check(H.getSteeringPressure(steerTractor, {frontWeight, rearPlanter}, 0) < weighted, "a raised rear implement relieves the front axle")
local fullBucket = {isFrontLoad = true, loadKg = 1500, axleLoadKg = 2300}
check(H.getSteeringPressure(steerTractor, {fullBucket}, 0) > SC.RELIEF_BAR * 0.85, "a full loader bucket at standstill steers near the relief")
local overloadedBucket = {isFrontLoad = true, loadKg = 2500, axleLoadKg = 3300}
check(H.getSteeringPressure(steerTractor, {overloadedBucket}, 0) >= SC.RELIEF_BAR, "an overloaded front axle at standstill spills over the relief")
steerTractor.spec_articulatedAxis = {}
near(H.getSteeringPressure(steerTractor, {}, 0), ownShare * SC.ARTICULATED_FACTOR, 0.001, "articulated frame steers harder")
steerTractor.spec_articulatedAxis = nil

-- Steered axle from the wheels (scoped: the main chunk is near the local limit).
do
local windrower = makeTractor("data/vehicles/test/windrower.xml", 100, 6)
windrower.components = {{node = {z = 0.5}}}
windrower.spec_wheels = {wheels = {
    {physics = {rotMax = 0, rotMin = 0}, driveNode = {z = 1.5}}, {physics = {rotMax = 0, rotMin = 0}, driveNode = {z = 1.5}},
    {physics = {rotMax = 0.6, rotMin = -0.6}, driveNode = {z = -2}}, {physics = {rotMax = 0.6, rotMin = -0.6}, driveNode = {z = -2}}}}
local axle = H.getSteeredAxle(windrower)
equal(axle.position, "rear", "rear wheels with a steering angle are the steered axle")
equal(axle.share, SC.FRONT_AXLE_SHARE, "without a centre of mass the default share stays")
local originalCenterOfMass = getCenterOfMass
getCenterOfMass = function() return 0, 0, 0 end
windrower.adsSteeredAxle = nil
near(H.getSteeredAxle(windrower).share, (0.5 - 1.5) / (-2 - 1.5), 0.0001, "the centre of mass sets the own share")
getCenterOfMass = originalCenterOfMass
local header = {isFrontLoad = true, functionId = "lift", isHolding = true, loadKg = 2000}
local bare = H.getFrontAxleLoad(windrower, {})
check(H.getFrontAxleLoad(windrower, {header}) < bare, "a raised header unloads a rear steered axle")
local lowered = {isFrontLoad = true, functionId = "lift", restsOnGround = true, loadKg = 2000}
equal(H.getFrontAxleLoad(windrower, {lowered}), bare, "a header on its skids loads no axle")
local rearWeight = {functionId = "lift", isHolding = true, loadKg = 800}
check(H.getFrontAxleLoad(windrower, {rearWeight}) > bare, "a raised rear load adds to a rear steered axle")
local _, _, position = H.getFrontAxleLoad(windrower, {})
equal(position, "rear", "the axle load reports the steered axle")
-- Without usable wheel data the front axle steers, as before.
equal(H.getSteeredAxle(steerTractor).position, "front", "no wheel data keeps the front steered axle")
local frontTractor = makeTractor("data/vehicles/test/frontSteer.xml", 100, 6)
frontTractor.spec_wheels = {wheels = {{physics = {rotMax = 0.6}, driveNode = {z = 1.4}}, {physics = {}, driveNode = {z = -1.2}}}}
equal(H.getSteeredAxle(frontTractor).position, "front", "front wheels with a steering angle steer")
check(H.getFrontAxleLoad(frontTractor, {header}) > H.getFrontAxleLoad(frontTractor, {}),
    "a raised front load adds to a front steered axle")
end

-- Wheel loader: boom estimate and pump flow by its coupling, the own bucket
-- full of standard material always lifts and steers (scoped locals).
do
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_WHEELLOADER = 12, JOINTTYPE_TELEHANDLER = 13}
local loader = makeTractor("data/vehicles/test/wheelLoader.xml", 100, 10)
local bucketJoint = {jointType = 12}
loader.spec_attacherJoints = {attacherJoints = {bucketJoint}}
local bucket = {getDefaultMass = function() return 0.8 end, getFillUnits = function() return {{capacity = 2000}} end}
loader.getAttachedImplements = function() return {{object = bucket, jointDescIndex = 1}} end
equal(H.getBoomCoupling(loader), "wheelLoader", "the tool coupling tells a wheel loader")
local loaderPump = H.resolvePump(loader)
near(loaderPump.boomLift, 10000 * C.LIFT_CAPACITY_PER_MASS.BOOM_BY_COUPLING.wheelLoader, 0.01,
    "a wheel loader boom lifts its share of the machine")
near(loaderPump.maxFlow, math.max(C.FLOW_BASE_LPM + C.FLOW_PER_HP_LPM * 100, C.WHEEL_LOADER_FLOW_PER_HP_LPM * 100),
    0.01, "a wheel loader pump is sized for its boom")
near(H.getDesignedBoomLoadKg(loader), 800 + 2000 * C.DESIGNED_TOOL_DENSITY, 0.01,
    "the own bucket counts full of standard material")
local _, loaderRated = H.getFrontAxleLoad(loader, {})
near(loaderRated, 10000 * SC.FRONT_AXLE_RATED_SHARE + H.getDesignedBoomLoadKg(loader) * SC.FRONT_LOAD_LEVER, 0.01,
    "the full own bucket belongs to the loader's axle rating")
local fullBucket = {isFrontLoad = true, loadKg = H.getDesignedBoomLoadKg(loader)}
check(H.getSteeringPressure(loader, {fullBucket}, 0) < SC.RELIEF_BAR, "a loader steers its full own bucket")
local tele = makeTractor("data/vehicles/test/teleCoupling.xml", 100, 8)
tele.spec_attacherJoints = {attacherJoints = {{jointType = 13}}}
near(H.resolvePump(tele).boomLift, 8000 * C.LIFT_CAPACITY_PER_MASS.BOOM_BY_COUPLING.telehandler, 0.01,
    "a telehandler boom keeps its own share")
near(H.resolvePump(tele).maxFlow, C.FLOW_BASE_LPM + C.FLOW_PER_HP_LPM * 100, 0.01, "a telehandler keeps the tractor flow")
local noJoints = makeTractor("data/vehicles/test/noJoints.xml", 100, 8)
equal(H.getBoomCoupling(noJoints), false, "no joints loaded yet: no coupling")
equal(noJoints.adsBoomCoupling, nil, "nothing is kept before the joints are loaded")
AttacherJoints = nil
end

-- Own tool: an estimate never stops what the joint was built for.
do
local originalFamily = ADS_VehicleProfile.getFluidCapacityFamily
local family = "tractor"
ADS_VehicleProfile.getFluidCapacityFamily = function() return family end
local machine = {customEnvironment = "FS25_e303_pack"}
check(H.isDesignedTool(machine, {customEnvironment = "FS25_e303_pack"}, {}), "an implement from the machine's mod is its own tool")
check(not H.isDesignedTool(machine, {customEnvironment = "FS25_otherPlough"}, {}), "another mod's implement on a tractor is not")
check(not H.isDesignedTool({}, {}, {}), "base game pairings are not implied")
family = "harvester"
check(H.isDesignedTool({}, {}, {}), "a self-propelled machine carries its own tools")
ADS_VehicleProfile.getFluidCapacityFamily = originalFamily
end

-- A forage harvester with no catalog entry must lift its matching header.
do
local originalJointTypes = AttacherJoints
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_CUTTERHARVESTER = 2}
local harvester = makeTractor("data/vehicles/test/forageHarvester.xml", 300, 6)
local header = makeImplement("data/vehicles/test/forageHeader.xml", 4)
local headerJoint = {jointType = AttacherJoints.JOINTTYPE_CUTTERHARVESTER, jointTransform = {z = 2},
    moveAlpha = 0.8, lowerAlpha = 1, upperAlpha = 0, moveDown = false, moveTime = 2500, isMoving = true}
attach(harvester, header, {workSource = "hitch"}, headerJoint)
check(H.resolvePump(harvester).frontLift < 4000, "the mass-based estimate alone cannot raise this header")

H.update(harvester, 200)
headerJoint.moveAlpha = 0.79
H.update(harvester, 200)
local hydraulicState = H.getState(harvester)
local headerLift = hydraulicState.consumers[1]
equal(headerLift.functionId, "lift", "matching header uses the front lift")
near(headerLift.capacityKg, 4000 * C.DESIGNED_TOOL_MARGIN, 0.01, "estimated lift includes the matching header reserve")
check(headerLift.required < hydraulicState.relief and H.getFlowRatio(harvester, "lift") > 0,
    "the estimated capacity lets the header lift below relief pressure")

H.setOverride(harvester, "frontLiftCapacityKg", 3500)
headerJoint.moveAlpha = 0.78
H.update(harvester, 200)
equal(H.getFlowRatio(harvester, "lift"), 0, "an explicitly configured lift capacity still limits the hitch")
AttacherJoints = originalJointTypes
end

-- Input filter: free without a limit, rate-limited with one, AI untouched.
do
local originalAttacherJoints = AttacherJoints
AttacherJoints = {JOINTTYPE_SKIDSTEER = 1}
local l318 = makeTractor("data/vehicles/newHolland/l318/l318.xml", 68, 2.43)
l318.spec_articulatedAxis = {}
l318.spec_attacherJoints = {attacherJoints = {{jointType = AttacherJoints.JOINTTYPE_SKIDSTEER}}}
l318.spec_wheels = {wheels = {{physics = {rotMin = -0.6, rotMax = 0.6}}}}
local spec = l318.spec_AdvancedDamageSystem
H.update(l318, 200)
local baseline = H.getState(l318)
spec.hydraulicSteering.wanted, spec.hydraulicSteering.time = 1, 0.2
H.update(l318, 200)
local turning = H.getState(l318)
check(turning.steering.isDriveSteering and turning.steering.consumer == nil, "L318 has no steering consumer")
equal(turning.pressure, baseline.pressure, "turning the L318 leaves pump pressure unchanged")
equal(totalHeat(turning), totalHeat(baseline), "turning the L318 adds no pump heat")
l318.motorStarted = false
H.update(l318, 200)
equal(H.filterSteeringInput(l318, 1, 16), 1, "drive steering passes the native input with the engine off")
equal(spec.hydraulicSteering.maxRate, nil, "drive steering never gets a hydraulic speed limit")

local function steeringForFixedWheels(articulated)
    local vehicle = makeTractor("data/vehicles/test/fixedWheels.xml", 100, 6)
    vehicle.spec_wheels = {wheels = {{physics = {rotMin = 0, rotMax = 0}}}}
    vehicle.spec_articulatedAxis = articulated and {componentJoint = {}} or nil
    vehicle.spec_AdvancedDamageSystem.hydraulicSteering = {wanted = 1, time = 0.2}
    H.update(vehicle, 200)
    return H.getState(vehicle).steering
end
check(steeringForFixedWheels(false).isDriveSteering, "fixed wheels without articulation take no steering oil")
check(steeringForFixedWheels(true).consumer ~= nil, "an articulated frame can take steering oil with fixed wheels")
AttacherJoints = originalAttacherJoints
end

local steerSpec = steerTractor.spec_AdvancedDamageSystem
equal(H.filterSteeringInput(steerTractor, 0, 16), 0, "first frame starts at the input")
equal(H.filterSteeringInput(steerTractor, 0.8, 100), 0.8, "free steering follows the input")
near(steerSpec.hydraulicSteering.wanted, 0.8, 0.0001, "free steering counts the travel made")
steerSpec.hydraulicSteering.maxRate = 0.5
near(H.filterSteeringInput(steerTractor, -0.8, 100), 0.75, 0.0001, "limited steering moves at the allowed rate")
steerSpec.hydraulicSteering.maxRate = nil
near(H.filterSteeringInput(steerTractor, -0.8, 100), 0.65, 0.0001, "released wheels catch up at the full rate")
for _ = 1, 20 do H.filterSteeringInput(steerTractor, -0.8, 100) end
equal(H.filterSteeringInput(steerTractor, 0.2, 100), 0.2, "caught-up wheels follow the input again")
steerSpec.hydraulicSteering.maxRate = 0.5
H.filterSteeringInput(steerTractor, -0.8, 100)
steerTractor.getIsAIActive = function() return true end
equal(H.filterSteeringInput(steerTractor, -0.8, 100), -0.8, "AI keeps native steering")
steerTractor.getIsAIActive = nil

-- Circuit: steering is served first; short flow slows it, never below the hand-pumped minimum.
steerSpec.hydraulicSteering = {wanted = 0, time = 0}
steerTractor.getLastSpeed = function() return 20 end
steerTractor.motor.rpm = 2200
H.filterSteeringInput(steerTractor, 0, 16)
for _ = 1, 12 do H.filterSteeringInput(steerTractor, 1, 16) end
H.update(steerTractor, 200)
local steerState = H.getState(steerTractor).steering
check(steerState.consumer ~= nil and steerState.consumer.isPriority, "fast steering asks the main pump first")
near(steerState.consumer.demand, H.getState(steerTractor).pump.steeringFlow, 0.01, "fast steering asks the full steering flow")
equal(steerState.mode, "free", "rated rpm feeds the steering in full")
steerTractor.motor.rpm = 60
for _ = 1, 12 do H.filterSteeringInput(steerTractor, -1, 16) end
H.update(steerTractor, 200)
steerState = H.getState(steerTractor).steering
equal(steerState.mode, "limited", "near-stall rpm starves the steering")
near(steerState.maxRate, SC.FULL_RATE * SC.MANUAL_RATE_RATIO, 0.0001, "starved steering keeps the hand-pumped minimum")
steerTractor.motor.rpm = 2200

-- Heavy front load at standstill spills over the steering relief: slow wheels, valve heat.
steerTractor.getLastSpeed = function() return 0 end
local loader = makeImplement("data/vehicles/test/loader.xml", 4)
attach(steerTractor, loader, {workSource = "hitch"}, {moveAlpha = 0, lowerAlpha = 1, upperAlpha = 0,
    moveDown = false, moveTime = 3000, jointTransform = {z = 2}, isMoving = false})
for _ = 1, 12 do H.filterSteeringInput(steerTractor, 1, 16) end
H.update(steerTractor, 200)
local heavy = H.getState(steerTractor)
equal(heavy.steering.mode, "stalled", "front load at standstill stalls the steering")
near(heavy.steering.maxRate, SC.FULL_RATE * SC.STALL_RATE_RATIO, 0.0001, "stalled steering barely moves")
check(heavy.spillHeat > 0, "steering relief spill is valve heat")

-- Engine off: manual steering.
steerTractor.motorStarted = false
H.update(steerTractor, 200)
equal(H.getState(steerTractor).steering.mode, "manual", "engine off steers by hand")
equal(steerSpec.hydraulicSteering.maxRate, SC.FULL_RATE * SC.MANUAL_RATE_RATIO, "manual limit reaches the input filter")
steerTractor.motorStarted = true

-- No power steering: the year estimate, then steering by hand through the box.
local oldTractor = makeTractor("data/vehicles/test/old.xml", 100, 6)
check(H.resolvePowerSteering(oldTractor) == true, "an unknown year counts as power steering")
oldTractor.spec_AdvancedDamageSystem.year = SC.POWER_STEERING_FROM_YEAR - 1
local value, source = H.resolvePowerSteering(oldTractor)
check(value == false and source == "estimate", "built before power steering spread: none")
oldTractor.spec_AdvancedDamageSystem.year = SC.LOW_POWER_STEERING_FROM_YEAR - 1
equal(H.getPowerSteeringEstimate(oldTractor), true, "a strong machine of the transition years has power steering")
equal(H.getPowerSteeringEstimate(makeTractor("data/vehicles/test/small.xml", SC.LOW_POWER_MAX_HP - 10, 2)), true,
    "a small machine of unknown year has power steering")
local small = makeTractor("data/vehicles/test/small.xml", SC.LOW_POWER_MAX_HP - 10, 2)
small.spec_AdvancedDamageSystem.year = SC.LOW_POWER_STEERING_FROM_YEAR - 1
equal(H.getPowerSteeringEstimate(small), false, "a small machine of the transition years steers by hand")
H.setOverride(oldTractor, "powerSteering", true)
equal(H.resolvePowerSteering(oldTractor), true, "data overrides the year estimate")
H.setOverride(oldTractor, "powerSteering", false)
oldTractor.spec_AdvancedDamageSystem.year = nil
oldTractor.getLastSpeed = function() return 0 end
for _ = 1, 12 do H.filterSteeringInput(oldTractor, 1, 16) end
H.update(oldTractor, 200)
local manualState = H.getState(oldTractor)
for _, entry in ipairs(manualState.consumers) do
    check(entry.functionId ~= "steering", "steering by hand takes no oil")
end
equal(manualState.steering.mode, "mechanical", "a standstill turn by hand is slow")
near(manualState.steering.maxRate, SC.FULL_RATE * math.max(SC.MECHANICAL_FREE_EFFORT / manualState.steering.effort,
    SC.MECHANICAL_MIN_RATE_RATIO), 0.0001, "hand steering speed follows the effort")
oldTractor.getLastSpeed = function() return SC.FULL_SPEED_KPH end
H.update(oldTractor, 200)
equal(H.getState(oldTractor).steering.mode, "free", "moving, the wheels turn by hand at full speed")
oldTractor.getLastSpeed = function() return 0 end
oldTractor.motorStarted = false
H.update(oldTractor, 200)
equal(H.getState(oldTractor).steering.mode, "mechanical", "hand steering does not depend on the engine")
oldTractor.motorStarted = true
oldTractor.hasCrawlerTracks = true
H.update(oldTractor, 200)
equal(H.getState(oldTractor).steering.mode, "free", "a clutch-and-brake crawler is not limited")
check(H.getState(oldTractor).steering.isDriveSteering, "the crawler still takes no steering oil")
oldTractor.hasCrawlerTracks = nil
H.update(oldTractor, 200)
local shown = {}
for _, row in ipairs(buildView(oldTractor).rows) do
    for _, entry in ipairs(row.entries or {}) do shown[tostring(entry.value)] = entry.label end
end
check(shown[label("steering_none")] ~= nil, "debug shows the missing power steering")
check(shown[string.format(label("steer_none_format"), H.getState(oldTractor).steering.effort * 100)] ~= nil,
    "debug shows the hand effort")
check(shown[string.format(label("steer_mechanical"), H.getState(oldTractor).steering.maxRate / SC.FULL_RATE * 100)]
    ~= nil, "debug shows the slowed wheels")
-- Catalog: clutch-and-brake crawlers have no power steering.
for _, key in ipairs({"FS25_FiatAllisAD9:fiatAllisAD9.xml", "FS25_NewHolland180_55:newHolland180.xml"}) do
    equal(ADS_VehicleCatalog.vehicles[key].features.hydraulics.powerSteering, false, key .. " steers without power")
end

-- Overloaded front loader arm: no movement while the lifting command is held,
-- the opposite command (lowering) releases it.
local loaderTractor = makeTractor("data/vehicles/test/loaderTractor.xml", 100, 5)
local armTool = {node = {y = 1}, rotSpeed = 1, move = 1}
local arm = makeImplement("data/vehicles/test/arm.xml", 0.8, {payload = 2.5, spec_cylindered = {movingTools = {armTool}}})
attach(loaderTractor, arm, {workSource = "cylinders"}, nil)
H.setOverride(arm, "liftCapacityKg", 2000)
H.update(loaderTractor, 200)
armTool.node.y = 1.2
H.update(loaderTractor, 200)
local armConsumer = H.getState(loaderTractor).consumers[1]
equal(armConsumer.direction, "up", "rising arm lifts")
equal(armConsumer.isStalled, true, "arm load above capacity stalls")
near(armConsumer.loadKg, 2500, 0.01, "the arm's own mass is not counted against its rated capacity")
near(H.getHeldLoadRatio(loaderTractor), 1, 0.0001, "an overloaded boom holds its full capacity")
equal(H.getState(loaderTractor).flowRatios.cylinders, 0, "stalled arm does not move")
H.update(loaderTractor, 200)
equal(H.getState(loaderTractor).consumers[1].isStalled, true, "held command keeps the frozen arm stalled")
near(H.getState(loaderTractor).consumers[1].demand, armConsumer.demand, 0.001,
    "a stalled arm keeps its held-command demand without measured movement")
equal(H.getState(loaderTractor).flowRatios.cylinders, 0, "frozen arm stays frozen")
armTool.move = -1
H.update(loaderTractor, 200)
check(H.getState(loaderTractor).flowRatios.cylinders > 0, "opposite command releases the arm")
armTool.move = 0

-- Attached loader arms use the same proportional lever demand as an own boom.
do
    arm.payload = 0
    armTool.curRot = {0, 0, 0}
    H.update(loaderTractor, 200)
    armTool.move, armTool.node.y, armTool.curRot[1] = 1, 1.4, 0.1
    H.update(loaderTractor, 200)
    local fullDemand = H.getState(loaderTractor).consumers[1].demand
    for _, lever in ipairs({0.1, 0.25, 0.5}) do
        armTool.move = lever
        armTool.node.y = armTool.node.y + 0.1 * lever
        armTool.curRot[1] = armTool.curRot[1] + 0.1 * lever
        H.update(loaderTractor, 200)
        near(H.getState(loaderTractor).consumers[1].demand, fullDemand * lever, 0.001,
            "attached loader flow follows partial lever " .. lever)
    end
    armTool.move = 0
end

-- Animated functions: tipping body, hook lift, small hydraulic animations.
local AN = C.ANIMATED
local function animated(extra)
    local playing, speeds = {}, {}
    local object = makeImplement("data/vehicles/test/tipper.xml", 6, extra)
    object.getIsAnimationPlaying = function(_, name) return playing[name] == true end
    object.getAnimationSpeed = function(_, name) return speeds[name] or 1 end
    object.getAnimationDuration = function() return 10000 end
    object.play = function(name, speed) playing[name], speeds[name] = speed ~= nil, speed end
    return object
end
local fillLevel = 0
local tipper = animated({
    spec_trailer = {tipSides = {{animation = {name = "tipBack"}, doorAnimation = {name = "doorBack"}},
        {animation = {name = "tipLeft"}}}},
    spec_cover = {covers = {{openAnimation = "coverOpen", closeAnimation = "coverClose"}}},
    spec_fillUnit = {fillUnits = {{}}},
    getFillUnitCapacity = function() return 20000 end,
    getFillUnitFillLevel = function() return fillLevel end})
local kinds = H.getHydraulicAnimations(tipper)
equal(kinds.tipBack, "tipping", "tip side animation is tipping")
equal(kinds.doorBack, "door", "tailgate is an auxiliary door")
equal(kinds.coverOpen, "cover", "cover animation is auxiliary")
equal(H.getAnimationFunction(tipper, "tipLeft"), "tipping", "every tip side tips")
equal(H.getAnimationFunction(tipper, "coverClose"), "auxiliary", "covers share the auxiliary flow")
equal(H.getAnimationFunction(tipper, "wheelChocks"), nil, "other animations are not hydraulic")

local tipTractor = makeTractor("data/vehicles/test/tipTractor.xml", 100, 6)
attach(tipTractor, tipper, {name = "Tipper", supportWheelCount = 4}, nil)
local function consumersOf(vehicle, functionId)
    local list = {}
    for _, consumer in ipairs(H.getState(vehicle).consumers) do
        if consumer.functionId == functionId then list[#list + 1] = consumer end
    end
    return list
end
H.update(tipTractor, 200)
local tipping = consumersOf(tipTractor, "tipping")
equal(#tipping, 1, "one idle tipping body per trailer sets the next start speed")
equal(tipping[1].isActive, false, "a closed body draws no oil")
equal(#consumersOf(tipTractor, "auxiliary"), 0, "idle auxiliary animations are left out")

fillLevel = 20000
tipper.play("tipBack", 1)
H.update(tipTractor, 200)
tipping = consumersOf(tipTractor, "tipping")
equal(tipping[1].isActive, true, "raising body draws oil")
equal(tipping[1].direction, "up", "positive speed raises the body")
near(tipping[1].required, 190 * AN.TIPPING.FULL_PRESSURE_RATIO, 0.01, "full body needs the full tipping pressure")
check(tipping[1].demand > 0, "raising body asks for flow")
fillLevel = 0
H.update(tipTractor, 200)
near(consumersOf(tipTractor, "tipping")[1].required, 190 * AN.TIPPING.EMPTY_PRESSURE_RATIO, 0.01, "empty body needs little pressure")
tipper.play("tipBack", -1)
H.update(tipTractor, 200)
tipping = consumersOf(tipTractor, "tipping")
equal(tipping[1].direction, "down", "negative speed lowers the body")
check(H.getState(tipTractor).loweringHeat > 0, "lowering body throttles its weight into heat")
tipper.play("tipBack", nil)
tipper.play("coverOpen", 1)
H.update(tipTractor, 200)
local cover = consumersOf(tipTractor, "auxiliary")
equal(#cover, 1, "opening cover draws oil")
near(cover[1].required, 190 * AN.AUXILIARY.cover.PRESSURE_RATIO, 0.01, "cover pressure share")
tipTractor.motor.rpm = 150
fillLevel = 20000
tipper.play("coverOpen", nil)
tipper.play("tipBack", 1)
H.update(tipTractor, 200)
check(H.getState(tipTractor).flowRatios.tipping < 1, "low rpm slows the tipping body")
tipTractor.motor.rpm = 2200

-- Variable Tip Control positions the selected bed without playAnimation.
-- Leave the native animation speed at a stale negative value on purpose.
do
    local control = {enabled = true, active = true, tiltFullTime = 10000, tipTarget = 0.5, tiltAxis = 0}
    local times = {back = 0.4, left = 0}
    local trailer = {tipState = 0, preferedTipSideIndex = 1, tipSides = {
        {animation = {name = "back"}, doorAnimation = {name = "door"}}, {animation = {name = "left"}}}}
    local reads = 0
    local bed = animated({
        spec_trailer = trailer, ["spec_FS25_VariableTipControl.variableTipControl"] = control,
        getVTCTipSide = function() return trailer.tipSides[trailer.currentTipSideIndex or trailer.preferedTipSideIndex] end,
        getAnimationTime = function(_, name) reads = reads + 1; return times[name] end,
        spec_fillUnit = tipper.spec_fillUnit, getFillUnitCapacity = tipper.getFillUnitCapacity,
        getFillUnitFillLevel = tipper.getFillUnitFillLevel
    })
    local tow = makeTractor("data/vehicles/fendt/vario700/vario700.xml", 237, 7.98)
    attach(tow, bed, {name = "VTC", supportWheelCount = 4}, nil)
    local function sample(position, active, label, dt)
        times[bed:getVTCTipSide().animation.name] = position
        H.update(tow, dt or 200)
        local list = consumersOf(tow, "tipping")
        equal(#list, 1, label .. " single tipping consumer")
        equal(list[1].isActive, active, label .. " activity")
        equal(list[1].demand > 0, active, label .. " demand")
        return list[1]
    end
    local function install(loaded)
        ADS_Compat = nil
        g_modIsLoaded = {FS25_VariableTipControl = loaded}
        dofile("scripts/compat/ADS_Compat.lua")
        dofile("scripts/compat/ADS_Compat_VariableTipControl.lua")
        ADS_Compat.tryInstallAll()
        equal(ADS_Compat.pendingCount, 0, "VTC registration settled")
    end
    Trailer = {TIPSTATE_CLOSED = 0, TIPSTATE_OPENING = 1, TIPSTATE_OPEN = 2, TIPSTATE_CLOSING = 3}
    FS25_VariableTipControl = {}
    install(false)
    sample(0.38, false, "without VTC")
    sample(0.40, false, "similar fields without VTC")
    equal(reads, 0, "no pose reads without VTC")
    install(true)
    bed.getAnimationSpeed = function() return -2 end
    sample(0.4, false, "restored raised bed")
    local full = sample(0.42, true, "raise towards remote target")
    equal(full.direction, "up", "actual direction wins over stale speed")
    equal(full.protectKey, nil, "no native cancellation for a manual stroke")
    near(full.demand, 21.6, 0.001, "full stroke uses VTC duration")
    equal(full.manualSource, "VTC", "manual tip diagnostics")
    near(full.required, H.getState(tow).pump.relief * AN.TIPPING.FULL_PRESSURE_RATIO, 0.01, "loaded bed pressure")
    near(sample(0.435, true, "half rate", 300).demand, full.demand / 2, 0.001, "actual elapsed time")
    sample(0.435, false, "target alone does not move oil")
    control.tipTarget = 0.415
    local lower = sample(0.415, true, "manual return")
    equal(lower.direction, "down", "manual return direction")
    near(lower.demand, full.demand * C.LOWERING_FLOW_SHARE.LIFT, 0.001, "gravity return")
    check(H.getState(tow).loweringHeat > 0, "manual return throttles oil")
    sample(0.415, false, "hold")
    sample(0.42, false, "passive displacement away from the target")
    trailer.currentTipSideIndex = 2
    control.tipTarget = 1
    sample(0.1, false, "switch tip side")
    trailer.tipState = Trailer.TIPSTATE_OPEN
    bed.play("door", 1)
    equal(sample(0.12, true, "adjust during unloading").animation, "left", "selected side")
    equal(#consumersOf(tow, "auxiliary"), 1, "door counted separately")
    bed.play("door", nil)
    trailer.tipState = Trailer.TIPSTATE_OPENING
    sample(0.14, false, "native opening snap")
    bed.play("back", -1)
    trailer.tipState = Trailer.TIPSTATE_CLOSING
    equal(sample(0.16, true, "native closing").animation, "back", "native tipping takes priority")
    trailer.tipState = Trailer.TIPSTATE_CLOSED
    sample(0.18, true, "native playback with VTC active")
    bed.play("back", nil)
    sample(0.2, false, "baseline after native playback")
    control.active = false
    sample(0.22, false, "per-trailer toggle off")
    control.active, control.enabled = true, false
    sample(0.24, false, "VTC disabled by trailer XML")
    control.enabled = true
    sample(1, false, "baseline after enable")
    control.tiltAxis = 1
    sample(1, false, "held at end stop")
    control.tipTarget = 0
    sample(0.5, false, "network correction towards target")
    near(H.getState(tow).loweringHeat, 0, 0.001, "correction cannot heat oil")
    sample(0.48, true, "motion resumes from corrected position")
    tow.spec_enterable = {controllerUserId = 17}
    sample(0.46, false, "new driver baseline")
    sample(0.44, true, "new driver moves")
    C.ENABLED = false
    H.update(tow, 200)
    C.ENABLED = true
    sample(0.42, false, "new baseline after simulation pause")
    control.tipTarget = 1
    bed.getTotalMass = function(_, onlyThisTrailer) return onlyThisTrailer and 6 or 12 end
    near(sample(0.44, true, "second loaded trailer").demand, full.demand, 0.001, "only this bed draws oil")
    bed.getRootVehicle = function() return bed end
    sample(0.46, false, "detached before chain refresh")
    bed.getRootVehicle = function() return tow end
    sample(0.48, false, "reconnected trailer baseline")
    control.tiltFullTime = 500
    near(sample(0.58, true, "quarter speed short stroke").demand, 108, 0.001, "limit after speed scaling")
    control.tiltFullTime = 2000
    near(sample(0.68, true, "same travel normal stroke").demand, 108, 0.001, "same measured stroke rate")
    tow.spec_AdvancedDamageSystem.implements = {}
    H.update(tow, 200)
    equal(H.getState(tow).demandFlow, 0, "detached trailer idle")
    equal(tow.spec_AdvancedDamageSystem.hydraulicSimCache.toolPose[trailer.tipSides[2]], nil, "side sample pruned")
    ADS_Compat, ADS_Compat_VariableTipControl, FS25_VariableTipControl, g_modIsLoaded, Trailer = nil, nil, nil, nil, nil
end

-- Hook lift: the carried container is the load.
local hook = animated({spec_hookLiftTrailer = {unloadingAnimation = "unloading"}})
equal(H.getAnimationFunction(hook, "unloading"), "tipping", "hook-lift unloading tips a container")

-- Speed ratios of the new functions travel with the others.
local spare = makeTractor("data/vehicles/test/spare.xml", 100, 4)
spare.spec_AdvancedDamageSystem.hydraulicFlowSteps = {20, 20, 20, 20, 20, 6, 12}
local spareStream = makeStream()
H.writeFlowSteps(spare, spareStream)
spare.spec_AdvancedDamageSystem.hydraulicFlowSteps = nil
H.readFlowSteps(spare, spareStream)
near(H.getFlowRatio(spare, "tipping"), 0.3, 0.0001, "tipping ratio survives the stream")
near(H.getFlowRatio(spare, "auxiliary"), 0.6, 0.0001, "auxiliary ratio survives the stream")

-- Shared oil condition: level (air), suction filter, oil age.
local OIL = C.OIL
local airFill, filterFill = H.getOilSupplyFill(1, 0, 1, 1)
equal(airFill * filterFill, 1, "full clean oil fills the pump")
airFill = H.getOilSupplyFill(OIL.AERATION.START_LEVEL, 0, 1, 1)
equal(airFill, 1, "no air down to the start level")
airFill = H.getOilSupplyFill(OIL.AERATION.EMPTY_LEVEL, 0, 1, 1)
near(airFill, OIL.AERATION.MIN_FILL, 0.0001, "almost empty tank draws air")
-- Dry pickup below the empty level (scoped: the main chunk is near the local limit).
do
local dryFill, _, _, dryness = H.getOilSupplyFill(OIL.AERATION.DRY_LEVEL, 0, 1, 1)
equal(dryFill, 0, "a dry pickup fills nothing")
equal(dryness, 1, "the pump runs fully dry at the dry level")
local emptyDryness = select(4, H.getOilSupplyFill(0, 0, 1, 1))
equal(emptyDryness, 1, "an empty tank stays fully dry")
local halfDryLevel = (OIL.AERATION.EMPTY_LEVEL + OIL.AERATION.DRY_LEVEL) / 2
local halfDryFill, _, _, halfDryness = H.getOilSupplyFill(halfDryLevel, 0, 1, 1)
near(halfDryFill, OIL.AERATION.MIN_FILL * 0.5, 0.0001, "the fill falls on linearly below the empty level")
near(halfDryness, 0.5, 0.0001, "dryness grows linearly below the empty level")
equal(select(4, H.getOilSupplyFill(OIL.AERATION.EMPTY_LEVEL, 0, 1, 1)), 0, "no dry running at the empty level")
end
local _, cloggedFast = H.getOilSupplyFill(1, 1, 1, 1)
local _, cloggedSlow = H.getOilSupplyFill(1, 1, 1, 0.4)
near(cloggedFast, 1 - OIL.FILTER.MAX_FILL_LOSS, 0.0001, "clogged filter starves the pump at rated rpm")
check(cloggedSlow > cloggedFast, "clogged filter matters less at low flow")
equal(select(2, H.getOilSupplyFill(1, OIL.FILTER.START_CLOGGING, 1, 1)), 1, "half-clogged filter still passes")
equal(H.getOilLeakageFactor(1), 1, "fresh oil does not leak more")
near(H.getOilLeakageFactor(0), OIL.QUALITY.MAX_LEAKAGE_FACTOR, 0.0001, "worn-out oil leaks most")
local fresh = H.solve(gearPump, {consumer(100, 50)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0})
local low = H.solve(gearPump, {consumer(100, 50)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0, oilLevel = 0.4})
check(low.availableFlow < fresh.availableFlow * 0.7, "low oil level costs flow")
check(low.pumpHeat > fresh.pumpHeat,
    "foaming oil turns more of the pump power into heat")
equal(low.isColdLimited, false, "low level is not a cold oil warning")
local aged = H.solve(gearPump, {consumer(150, 50)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0, oilQuality = 0})
local agedFresh = H.solve(gearPump, {consumer(150, 50)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0})
check(aged.volumetricEfficiency < agedFresh.volumetricEfficiency, "aged oil lowers the pump efficiency")
local everything = H.solve(gearPump, {}, {rpm = 2200, oilTemperature = -20, pumpWear = 0,
    oilLevel = OIL.AERATION.EMPTY_LEVEL, filterClogging = 1})
-- No oil: nothing to pump, no floor, the raising stroke stops instead of creeping.
do
local dry = H.solve(gearPump, {consumer(100, 50)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0, oilLevel = 0})
equal(dry.suctionFill, 0, "a dry pump fills nothing despite the suction floor")
equal(dry.availableFlow, 0, "a dry pump delivers no oil")
equal(dry.flowRatios.lift, 0, "without oil a raising stroke does not creep")
local dryLower = H.solve(gearPump, {consumer(100, 50, "down", 60)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0,
    oilLevel = 0})
check(dryLower.flowRatios.lift > 0, "the load still lowers on the oil in its cylinders")
-- A lift stopped by the dry pump turns idle; its raise command must keep it
-- stopped, or it creeps in steps. An idle lowering command may still lower.
local idleRaise = consumer(100, 50)
idleRaise.isActive, idleRaise.commandKey = false, "up"
local dryIdle = H.solve(gearPump, {idleRaise}, {rpm = 2200, oilTemperature = 50, pumpWear = 0, oilLevel = 0})
equal(dryIdle.flowRatios.lift, 0, "a held raise command on a dry pump does not creep")
local idleLower = consumer(100, 50)
idleLower.isActive, idleLower.commandKey = false, "down"
local dryIdleLower = H.solve(gearPump, {idleLower}, {rpm = 2200, oilTemperature = 50, pumpWear = 0, oilLevel = 0})
check(dryIdleLower.flowRatios.lift > 0, "an idle lowering command can still start on a dry pump")
local wetRaise = consumer(100, 50)
wetRaise.isActive, wetRaise.commandKey = false, "up"
local wetIdle = H.solve(gearPump, {wetRaise}, {rpm = 2200, oilTemperature = 50, pumpWear = 0})
check(wetIdle.flowRatios.lift > 0, "with oil an idle raise command starts as before")
local starved = H.solve(gearPump, {consumer(100, 50)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0,
    oilLevel = OIL.AERATION.DRY_LEVEL + 0.02})
check(starved.availableFlow > 0 and starved.flowRatios.lift == ADS_Config.HYDRAULICS.SIMULATION.FLOW_SPEED.MIN_RATIO,
    "a nearly dry pump still creeps at the minimum speed")
check(starved.dryness > 0 and starved.dryness < 1, "the solve reports how dry the pump runs")
end
-- Overfilled separate hydraulic oil aerates in the full tank: less pump fill, more heat.
local overfill = ADS_Config.CONSUMABLES.HVLP_OIL_OVERFILL
local overfilled = H.solve(gearPump, {consumer(100, 50)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0, oilOverfill = 1})
near(overfilled.airFill, 1 - overfill.FILL_LOSS, 0.0001, "a full overfill costs FILL_LOSS of the pump fill")
near(overfilled.aeration, overfill.AERATION, 0.0001, "a full overfill aerates the oil")
check(overfilled.pumpHeat > fresh.pumpHeat,
    "aerated overfilled oil heats more")
local halfOverfilled = H.solve(gearPump, {consumer(100, 50)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0, oilOverfill = 0.5})
near(halfOverfilled.airFill, 1 - overfill.FILL_LOSS * 0.25, 0.0001, "the overfill effects are quadratic")
near(everything.suctionFill, math.max(everything.coldFill * everything.filterFill, OIL.MIN_TOTAL_FILL)
    * everything.airFill, 0.0001, "the floor holds cold oil and the filter, the missing oil scales below it")
check(everything.suctionFill < OIL.MIN_TOTAL_FILL, "a low level is not lifted to the floor")
-- The update reads the consumables.
local oilTractor = makeTractor("data/vehicles/test/oil.xml", 100, 5)
oilTractor.spec_AdvancedDamageSystem.consumables = {transmissionHydraulicOil = {level = 0.5, quality = 0.3},
    transmissionHydraulicOilFilter = {clogging = 0.9}}
H.update(oilTractor, 200)
local oilState = H.getState(oilTractor)
equal(oilState.oilLevel, 0.5, "update reads the oil level")
equal(oilState.filterClogging, 0.9, "update reads the filter clogging")
check(oilState.airFill < 1 and oilState.filterFill < 1 and oilState.leakageFactor > 1, "all three losses apply")
local cavitationLoss, displacedShare = H.getCavitation(oilTractor)
near(cavitationLoss, 1 - oilState.airFill * oilState.filterFill, 0.0001, "cavitation takes the air and filter losses")
check(displacedShare > 0 and displacedShare <= 1, "cavitation weighs the displacement in use")
do
local dryness0, dryRpm = H.getDryRun(oilTractor)
equal(dryness0, 0, "half a tank does not run the pump dry")
check(dryRpm >= 0 and dryRpm <= 1, "dry running reports the pump speed")
end
-- Valve block: spool leakage grows with the function's pressure.
local lightLift = consumer(40, 30)
local heavyLift = consumer(170, 30)
lightLift.functionId, heavyLift.functionId = "lift", "cylinders"
local leaky = H.solve(gearPump, {lightLift, heavyLift}, {rpm = 2200, oilTemperature = 50, valveLeakage = 0.4})
check(leaky.flowRatios.cylinders < leaky.flowRatios.lift, "worn spools slow a heavy function more than a light one")
check(leaky.internalLeakFlow > 0 and leaky.spillHeat > 0, "spool leakage heats as valve heat")
-- Relief loss and a failed block through the update.
local valveTractor = makeTractor("data/vehicles/test/valveTractor.xml", 100, 4)
local valveJoint = {moveAlpha = 0.8, lowerAlpha = 1, upperAlpha = 0, moveDown = false, moveTime = 3000,
    jointTransform = {z = -2}, isMoving = true}
attach(valveTractor, makeImplement("data/vehicles/test/valvePlough.xml", 1.6), {workSource = "hitch"}, valveJoint)
H.setOverride(valveTractor, "rearLiftCapacityKg", 2000)
local valveEffects = {}
local previousValvePerformance = ADS_VehiclePerformance
ADS_VehiclePerformance = {resolveEffect = function(_, effectId)
    return valveEffects[effectId] ~= nil and {value = valveEffects[effectId]} or nil
end}
H.update(valveTractor, 200)
valveJoint.moveAlpha = 0.79
H.update(valveTractor, 200)
check(H.getFlowRatio(valveTractor, "lift") > 0, "80% of the capacity lifts with a healthy relief valve")
valveEffects.HYDRAULIC_RELIEF_PRESSURE_LOSS = 0.3
H.update(valveTractor, 200)
equal(H.getFlowRatio(valveTractor, "lift"), 0, "a weak relief valve stalls the same load")
equal(H.getState(valveTractor).relief, H.resolvePump(valveTractor).relief * 0.7, "the relief opens 30% lower")
valveEffects.HYDRAULIC_RELIEF_PRESSURE_LOSS, valveEffects.HYDRAULIC_VALVE_BLOCK_FAILED = nil, 1
valveJoint.moveAlpha = 0.78
H.update(valveTractor, 200)
equal(H.getFlowRatio(valveTractor, "lift"), 0, "a failed valve block moves nothing")
equal(H.getIsOverloaded(valveTractor), false, "a failed block is no overload")
equal(H.getIsProtected(valveTractor), false, "a failed block does not trip the protection")
-- Hitch cylinders: only the machine's own hitch, heavier loads lose more, a failed cylinder does not lift.
valveEffects.HYDRAULIC_VALVE_BLOCK_FAILED = nil
valveEffects.HITCH_CYLINDER_LEAKAGE_EFFECT = 0.5
valveJoint.moveAlpha = 0.77
H.update(valveTractor, 200)
valveJoint.moveAlpha = 0.76
H.update(valveTractor, 200)
local leakyLift = H.getFlowRatio(valveTractor, "lift")
check(leakyLift > 0 and leakyLift < 1, "leaking hitch cylinders slow the lift")
for _, item in ipairs(H.getState(valveTractor).consumers) do
    if item.functionId == "lift" then
        near(item.valveLoss, 0.5 * item.required / H.getState(valveTractor).nominalRelief, 0.0001,
            "cylinder leakage follows the lift pressure")
    end
end
valveEffects.HITCH_CYLINDER_LEAKAGE_EFFECT = 1
valveJoint.moveAlpha = 0.75
H.update(valveTractor, 200)
equal(H.getFlowRatio(valveTractor, "lift"), 0, "a failed hitch cylinder does not lift")
equal(H.getIsOverloaded(valveTractor), false, "a failed cylinder is no overload")
-- Hoses: a crack loses flow under pressure and no heat, a burst stops the work functions.
valveEffects.HITCH_CYLINDER_LEAKAGE_EFFECT = nil
local cracked = H.solve(gearPump, {consumer(150, 30)}, {rpm = 2200, oilTemperature = 50, hoseLeakage = 0.3})
local sound = H.solve(gearPump, {consumer(150, 30)}, {rpm = 2200, oilTemperature = 50})
check(cracked.consumers[1].delivered < sound.consumers[1].delivered, "a cracked hose loses flow under pressure")
equal(cracked.internalLeakFlow, 0, "oil sprayed out does not heat the circuit")
check(totalHeat(cracked) <= totalHeat(sound), "a cracked hose adds no heat")
-- Weak solenoids: the same share lost at any pressure, without heat.
local lightOpen = H.solve(gearPump, {consumer(40, 30)}, {rpm = 2200, oilTemperature = 50, valveOpeningLoss = 0.5})
local heavyOpen = H.solve(gearPump, {consumer(160, 30)}, {rpm = 2200, oilTemperature = 50, valveOpeningLoss = 0.5})
near(lightOpen.consumers[1].valveLoss, 0.5, 0.0001, "a partly open spool loses its share with a light load")
near(heavyOpen.consumers[1].valveLoss, 0.5, 0.0001, "and the same with a heavy load")
equal(lightOpen.internalLeakFlow, 0, "oil held back by the spool does not heat")
valveEffects.HYDRAULIC_HOSE_LEAKAGE_EFFECT = 1
valveJoint.moveDown, valveJoint.moveAlpha = false, 0.74
H.update(valveTractor, 200)
equal(H.getFlowRatio(valveTractor, "lift"), 0, "a burst hose stops the work functions")
equal(H.getIsOverloaded(valveTractor), false, "a burst hose is no overload")
valveEffects.HYDRAULIC_HOSE_LEAKAGE_EFFECT = nil
ADS_VehiclePerformance = previousValvePerformance
H.clearOverrides(valveTractor)

-- The update reads the pump wear and failure effects.
local previousPerformance = ADS_VehiclePerformance
ADS_VehiclePerformance = {resolveEffect = function(_, effectId)
    if effectId == "HYDRAULIC_PUMP_DELIVERY_LOSS" then return {value = 1} end
    if effectId == "HYDRAULIC_PUMP_LEAKAGE_EFFECT" then return {value = 0.5} end
end}
H.update(oilTractor, 200)
equal(H.getState(oilTractor).availableFlow, 0, "a failed pump effect stops the delivery")
equal(H.getState(oilTractor).pumpLeakage, 0.5, "the pump leakage effect reaches the simulation")
ADS_VehiclePerformance = previousPerformance
H.update(oilTractor, 200)
-- Oil temperature: shared circuits use the transmission oil; a separate one its own once provided.
oilTractor.spec_AdvancedDamageSystem.transmissionTemperature = 70
local sharedPump = {sharedTransmissionCircuit = true}
local separatePump = {sharedTransmissionCircuit = false}
equal(H.getOilTemperature(oilTractor, separatePump), 70, "a separate circuit without its own model uses the transmission oil")
oilTractor.spec_AdvancedDamageSystem.hydraulicOilTemperature = 55
local ownTemperature, isOwn = H.getOilTemperature(oilTractor, separatePump)
check(ownTemperature == 55 and isOwn, "a separate circuit uses its own oil temperature")
local sharedTemperature, sharedOwn = H.getOilTemperature(oilTractor, sharedPump)
check(sharedTemperature == 70 and not sharedOwn, "a shared circuit always uses the transmission oil")
oilTractor.spec_AdvancedDamageSystem.hydraulicOilTemperature = nil

-- Turnover and folding know their speed before the command: they take it once, at the start.
local turnTractor = makeTractor("data/vehicles/test/turnTractor.xml", 100, 4)
local turning = false
local reversible = makeImplement("data/vehicles/test/reversible.xml", 1.5, {
    spec_plow = {rotationPart = {turnAnimation = "turn"}},
    spec_foldable = {foldingParts = {{animationName = "fold"}}},
    getIsAnimationPlaying = function(_, name) return name == "turn" and turning end,
    getAnimationDuration = function() return 3000 end})
attach(turnTractor, reversible, {workSource = nil}, {moveAlpha = 0, lowerAlpha = 1, upperAlpha = 0,
    moveDown = false, moveTime = 3000, jointTransform = {z = -2}, isMoving = false})
H.setOverride(turnTractor, "pumpFlowLpm", 10)
H.update(turnTractor, 200)
check(H.getFlowRatio(turnTractor, "plowRotation") < 1, "idle plough already knows its slow turnover speed")
check(H.getFlowRatio(turnTractor, "fold") < 1, "idle folding already knows its slow speed")
turnTractor.spec_AdvancedDamageSystem.implements[2].workSource = "hitch"
H.update(turnTractor, 200)
check(H.getFlowRatio(turnTractor, "plowRotation") < 1, "a hitch stroke does not reset the turnover speed")
turning = true
H.update(turnTractor, 200)
local turnConsumer
for _, consumer in ipairs(H.getState(turnTractor).consumers) do
    if consumer.functionId == "plowRotation" then turnConsumer = consumer end
end
equal(turnConsumer.isActive, true, "a playing turn animation draws oil")
turning = false
H.clearOverrides(turnTractor)

-- The machine's own boom (telehandler): no stroke snapshot marks it, the simulation finds it.
local tele = makeTractor("data/vehicles/test/telehandler.xml", 130, 7)
local boomTool = {node = {y = 2}, rotSpeed = 1, move = 0, curRot = {0, 0, 0}}
local tiltTool = {node = {y = 2}, rotSpeed = 1, move = 0, curRot = {0, 0, 0}}
boomTool.axisActionIcon, tiltTool.axisActionIcon = "CRANE_ARM1_ROTATE_X", "CRANE_ARM2_ROTATE_TOOL"
tele.spec_cylindered = {movingTools = {boomTool, tiltTool}}
tele.spec_AdvancedDamageSystem.adsVehicleCapabilities = {hasWorkEquipment = true}
tele.spec_AdvancedDamageSystem.implements = {{name = "Telehandler", mass = 7, isHead = true, supportWheelCount = 4}}
tele.spec_AdvancedDamageSystem.implementObjects = {tele}
H.update(tele, 200)
local function boomConsumer()
    for _, consumer in ipairs(H.getState(tele).consumers) do
        if consumer.functionId == "cylinders" then return consumer end
    end
end
check(boomConsumer() ~= nil and boomConsumer().isActive == false, "parked boom is known but idle")
boomTool.move, boomTool.node.y, boomTool.curRot[1] = 1, 2.3, 0.1
H.update(tele, 200)
equal(boomConsumer().isActive, true, "raising the own boom draws oil")
equal(boomConsumer().direction, "up", "own boom rising is lifting")
check(H.getState(tele).deliveredFlow > 0, "the pump feeds the own boom")
boomTool.move, boomTool.node.y, boomTool.curRot[1] = -1, 2.0, 0
H.update(tele, 200)
equal(boomConsumer().direction, "down", "own boom lowering")
boomTool.move = 0
H.update(tele, 200)
equal(boomConsumer().isActive, false, "released boom stops drawing oil")
boomTool.rotationAxis, boomTool.rotMin, boomTool.move = 1, 0, -1
H.update(tele, 200)
check(boomConsumer().heatEndStop, "a held lever into the native limit is a pressurized end stop")
check(H.getState(tele).pumpHeat > heat.PUMP_IDLE, "holding pressure at the stop costs pump heat")
boomTool.move = 1
H.update(tele, 200)
check(not boomConsumer().heatEndStop, "reversing away from the limit clears stop heat immediately")
boomTool.move = 0
tiltTool.move, tiltTool.curRot[1] = 1, 0.2
H.update(tele, 200)
equal(boomConsumer().isActive, true, "tilting the forks draws oil without any height change")
local tiltDemand = boomConsumer().demand
near(tiltDemand, H.getState(tele).pump.boomFlow * C.TOOL_FLOW_SHARE, 0.01, "one tool takes its share of the boom flow")
-- Partial inputs must change demand, delivered flow and instrument readings.
do
    for _, lever in ipairs({0.1, 0.25, 0.5, 1}) do
        tiltTool.move = lever
        tiltTool.curRot[1] = tiltTool.curRot[1] + lever * 0.1
        H.update(tele, 200)
        near(boomConsumer().demand, tiltDemand * lever, 0.001, "own tool demand follows lever " .. lever)
        near(boomConsumer().delivered, tiltDemand * lever, 0.001, "own tool receives proportional flow")
        local _, flow = H.getReadings(tele)
        near(flow, H.getState(tele).pumpFlow, 0.05, "instrument shows current pump delivery")
    end
    for _, lever in ipairs({-0.1, -0.5, -1}) do
        boomTool.move, tiltTool.move = lever, 0
        boomTool.curRot[1] = boomTool.curRot[1] + lever * 0.1
        boomTool.node.y = boomTool.node.y + lever * 0.1
        H.update(tele, 200)
        equal(boomConsumer().direction, "down", "partial reverse input lowers the boom")
        near(boomConsumer().returnFlow, tiltDemand * -lever, 0.001, "lowering return flow follows lever")
    end
    boomTool.move, tiltTool.move = 0.25, 0.5
    boomTool.curRot[1], tiltTool.curRot[1] = 0.1, 0.4
    H.update(tele, 200)
    near(boomConsumer().demand, tiltDemand * 0.75, 0.001, "simultaneous partial levers add their demand")
end
boomTool.move, tiltTool.move = 1, 1
boomTool.curRot[1], tiltTool.curRot[1] = 0.2, 0.5
H.update(tele, 200)
near(boomConsumer().demand, H.getState(tele).pump.boomFlow, 0.01, "two tools together take the whole boom flow")
local nominalBoom = H.getState(tele).pump.boomFlow
H.setOverride(tele, "pumpFlowLpm", 10)
boomTool.curRot[1], tiltTool.curRot[1] = 0.2, 0.6
H.update(tele, 200)
equal(H.getState(tele).pump.boomFlow, nominalBoom, "a weak pump override keeps the boom demand")
check(H.getFlowRatio(tele, "cylinders") < 0.5, "a weak pump slows the boom")
H.clearOverrides(tele)
-- Leaking boom cylinders: only the own boom; a failed cylinder does not lift.
local boomLeak = 0.6
local previousBoomPerformance = ADS_VehiclePerformance
ADS_VehiclePerformance = {resolveEffect = function(_, effectId)
    if effectId == "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT" then return {value = boomLeak} end
end}
boomTool.curRot[1], tiltTool.curRot[1] = 0.3, 0.7
H.update(tele, 200)
check(boomConsumer().valveLoss > 0, "leaking boom cylinders lose flow")
local leakyBoom = H.getFlowRatio(tele, "cylinders")
check(leakyBoom < 1, "leaking boom cylinders slow the boom")
boomLeak = 1
boomTool.curRot[1], tiltTool.curRot[1] = 0.4, 0.8
H.update(tele, 200)
equal(H.getFlowRatio(tele, "cylinders"), 0, "a failed boom cylinder does not lift")
ADS_VehiclePerformance = previousBoomPerformance
boomTool.move, tiltTool.move = 0, 0

-- A tractor's own moving parts are no boom; a loader arm's coupling is no hitch.
local loaderTractor = makeTractor("data/vehicles/test/loaderTractor.xml", 107, 6)
loaderTractor.spec_cylindered = {movingTools = {{node = {y = 1}, rotSpeed = 1, move = 0, curRot = {0, 0, 0}}}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_ATTACHABLEFRONTLOADER = 7}
local loaderJoint = {moveAlpha = 0, lowerAlpha = 1, upperAlpha = 0, moveDown = false, moveTime = 3000,
    jointTransform = {z = 2}, isMoving = false, jointType = 7}
attach(loaderTractor, makeImplement("data/vehicles/test/frontLoader.xml", 0.75), {}, loaderJoint)
H.update(loaderTractor, 200)
local loaderFunctions = {}
for _, consumer in ipairs(H.getState(loaderTractor).consumers) do loaderFunctions[consumer.functionId] = true end
equal(loaderFunctions.cylinders, nil, "a tractor without work equipment has no own boom")
equal(loaderFunctions.lift, nil, "a loader coupling is no lift consumer")
loaderJoint.jointType = 1
H.update(loaderTractor, 200)
loaderFunctions = {}
for _, consumer in ipairs(H.getState(loaderTractor).consumers) do loaderFunctions[consumer.functionId] = true end
equal(loaderFunctions.lift, true, "the same joint as a front hitch is a lift consumer")
near(H.getHeldLoadRatio(loaderTractor, H.REAR_HITCH_WEAR_SCOPE), 0, 0.0001, "a raised front hitch supplies no rear hitch shock")
AttacherJoints = nil

-- Overloaded hitch: stays stalled while frozen (no oscillation), warns, lowering releases it.
local heavyTractor = makeTractor("data/vehicles/test/heavyTractor.xml", 100, 4)
local heavyJoint = {moveAlpha = 0.8, lowerAlpha = 1, upperAlpha = 0, moveDown = false, moveTime = 3000,
    jointTransform = {z = -2}, isMoving = true}
attach(heavyTractor, makeImplement("data/vehicles/test/heavyPlough.xml", 2), {workSource = "hitch"}, heavyJoint)
H.setOverride(heavyTractor, "rearLiftCapacityKg", 300)
H.update(heavyTractor, 200)
heavyJoint.moveAlpha = 0.79
H.update(heavyTractor, 200)
equal(H.getFlowRatio(heavyTractor, "lift"), 0, "overloaded hitch does not move")
equal(H.getFlowWarning(heavyTractor), "ads_spec_hydraulic_overload", "overload warns")
-- Frozen: the snapshot no longer sees a stroke, the native raise command remains.
heavyTractor.spec_AdvancedDamageSystem.implements[2].workSource = nil
for _ = 1, 5 do
    H.update(heavyTractor, 200)
    equal(H.getFlowRatio(heavyTractor, "lift"), 0, "frozen overloaded hitch stays stalled")
end
heavyJoint.moveDown = true
heavyJoint.moveAlpha = 0.85
H.update(heavyTractor, 200)
check(H.getFlowRatio(heavyTractor, "lift") > 0, "lowering releases the stall")
equal(H.getIsOverloaded(heavyTractor), false, "lowering clears the overload")
heavyJoint.isMoving = false
H.update(heavyTractor, 200)
equal(H.getState(heavyTractor).isReliefOpen, false, "a hitch at rest draws nothing")
H.clearOverrides(heavyTractor)
local overloadStream = makeStream()
heavyTractor.spec_AdvancedDamageSystem.hydraulicOverloaded = true
H.writeFlowSteps(heavyTractor, overloadStream)
heavyTractor.spec_AdvancedDamageSystem.hydraulicOverloaded = nil
H.readFlowSteps(heavyTractor, overloadStream)
equal(H.getIsOverloaded(heavyTractor), true, "overload flag survives the stream")
equal(overloadStream.position, #overloadStream.values + 1, "stream read consumes exactly what was written")

-- Protection: 5 s against the relief cancels the command until it changes.
local guardTractor = makeTractor("data/vehicles/test/guardTractor.xml", 100, 4)
local guardJoint = {moveAlpha = 0.8, lowerAlpha = 1, upperAlpha = 0, moveDown = false, moveTime = 3000,
    jointTransform = {z = -2}, isMoving = true, jointType = 1}
attach(guardTractor, makeImplement("data/vehicles/test/guardPlough.xml", 2), {workSource = "hitch"}, guardJoint)
local loweredJoints = {}
guardTractor.spec_attacherJoints = {attacherJoints = {{}, guardJoint}}
guardTractor.setJointMoveDown = function(_, jointIndex, moveDown) loweredJoints[jointIndex] = moveDown end
H.setOverride(guardTractor, "rearLiftCapacityKg", 300)
for _ = 1, 20 do H.update(guardTractor, 200) end
equal(H.getIsOverloaded(guardTractor), true, "4 s against the relief: still pushing")
equal(H.getWorkPressureRatio(guardTractor), 1, "pushing against the relief is full working pressure")
near(H.getHeldLoadRatio(guardTractor), 1, 0.0001, "a raised hitch holds its whole load")
equal(H.getWorkPressureRatio(guardTractor, H.REAR_HITCH_WEAR_SCOPE), 1, "the direct rear three-point owns its pressure")
near(H.getHeldLoadRatio(guardTractor, H.REAR_HITCH_WEAR_SCOPE), 1, 0.0001, "the direct rear three-point owns its held load")
local cleanLoss = H.getCavitation(guardTractor)
equal(cleanLoss, 0, "full oil and a clean filter leave no suction loss")
for _ = 1, 6 do H.update(guardTractor, 200) end
equal(H.getIsOverloaded(guardTractor), false, "after 5 s the command is cancelled")
equal(H.getIsProtected(guardTractor), true, "the protection is reported")
equal(H.getState(guardTractor).isReliefOpen, false, "the relief closes")
equal(H.getFlowRatio(guardTractor, "lift"), 0, "the hitch stays still")
equal(H.getFlowWarning(guardTractor), "ads_spec_hydraulic_protection", "protection warns")
equal(H.getWorkPressureRatio(guardTractor), 0, "a cancelled command carries no working pressure")
equal(loweredJoints[2], true, "the cancelled raise lowers the hitch")
guardJoint.moveDown, guardJoint.moveAlpha = true, 0.85
H.update(guardTractor, 200)
equal(H.getFlowWarning(guardTractor), "ads_spec_hydraulic_protection", "the warning outlives the latch")
for _ = 1, 26 do H.update(guardTractor, 200) end
equal(H.getIsProtected(guardTractor), false, "the warning ends after WARNING_SECONDS")
check(H.getFlowRatio(guardTractor, "lift") > 0, "lowering works after the protection")
equal(H.getHeldLoadRatio(guardTractor), 0, "a lowered hitch rests on the ground")
-- A raised hitch holds its load on the check valve: no relief, no overload.
guardJoint.moveDown, guardJoint.moveAlpha = false, 0
for _ = 1, 3 do H.update(guardTractor, 200) end
equal(H.getIsOverloaded(guardTractor), false, "a hitch at the top never pushes against the relief")
H.clearOverrides(guardTractor)

-- Overload sound: the loop of the pump type follows the synchronized overload flag.
local loops = {}
ADS_Audio = {updateLoop = function(_, id, options) loops[#loops + 1] = {id = id, options = options} end}
local soundTractor = makeTractor("data/vehicles/landini/seriesREX4/seriesREX4.xml", 102, 2.8)
soundTractor.isClient = true
soundTractor.spec_AdvancedDamageSystem.hydraulicOverloaded = true
H.updateSound(soundTractor, 100)
equal(loops[#loops].id, "vehicle.hydraulicReliefValve", "open-centre pump squeals over the relief valve")
local firstVolume = loops[#loops].options.volumeScale
for _ = 1, 60 do H.updateSound(soundTractor, 100) end
check(loops[#loops].options.volumeScale > firstVolume, "the squeal grows while the load is held")
soundTractor.spec_AdvancedDamageSystem.hydraulicOverloaded = false
H.updateSound(soundTractor, 100)
equal(loops[#loops].options.active, false, "the loop stops with the overload")
local lsTractor = makeTractor("data/vehicles/fendt/vario700/vario700.xml", 237, 7.98)
lsTractor.isClient = true
lsTractor.spec_AdvancedDamageSystem.hydraulicOverloaded = true
H.updateSound(lsTractor, 100)
equal(loops[#loops].id, "vehicle.hydraulicPumpStrain", "load-sensing pump strains instead of squealing")
-- Starving pump: low oil makes the pump whine with the engine running, even idle.
do
local function starving(level, rpm)
    local tractor = makeTractor("data/vehicles/test/starving.xml", 100, 4)
    tractor.isClient = true
    tractor.motor.rpm = rpm or 2200
    tractor.spec_AdvancedDamageSystem.consumables = {transmissionHydraulicOil = {level = level, quality = 1},
        transmissionHydraulicOilFilter = {clogging = 0}}
    loops = {}
    H.updateSound(tractor, 100)
    return tractor, loops[#loops]
end
local _, full = starving(1)
equal(full, nil, "a full tank makes no starvation noise")
local lowTractor, low = starving(0.4)
equal(low.id, "vehicle.hydraulicPumpStarving", "a low tank makes the pump whine")
check(low.options.volumeScale > 0, "the whine is audible")
local _, lowIdle = starving(0.4, 800)
check(lowIdle.options.volumeScale < low.options.volumeScale, "the whine is quieter at idle")
check(lowIdle.options.pitch < low.options.pitch, "the whine is lower at idle")
local _, dry = starving(0)
check(dry.options.pitch > low.options.pitch, "a dry pump whines higher")
lowTractor.motorStarted = false
H.updateSound(lowTractor, 100)
equal(loops[#loops].options.active, false, "the whine stops with the engine")
end
ADS_Audio = nil

-- ----------------------------------------------------------
--                      AUTO-THROTTLE
-- ----------------------------------------------------------

(function()
local AT = C.AUTO_THROTTLE
local atTractor = makeTractor("data/vehicles/fendt/vario700/vario700.xml", 237, 7.98)
equal(H.resolvePump(atTractor).autoThrottle, "proportional", "Fendt 700 catalog default autoThrottle is proportional")
equal(H.resolvePump(rex).autoThrottle, "none", "Landini Rex 4 catalog default autoThrottle is none")
check(H.setOverride(atTractor, "autoThrottle", "stepped"), "stepped autoThrottle override accepted")
equal(H.resolvePump(atTractor).autoThrottle, "stepped", "stepped override wins")
check(H.setOverride(atTractor, "autoThrottle", "none"), "none autoThrottle override accepted")
equal(H.resolvePump(atTractor).autoThrottle, "none", "none override wins")
check(H.setOverride(atTractor, "autoThrottle", "proportional"), "proportional autoThrottle override accepted")
equal(H.resolvePump(atTractor).autoThrottle, "proportional", "proportional override wins")
check(not H.setOverride(atTractor, "autoThrottle", "turbo"), "invalid autoThrottle mode rejected")
H.clearOverrides(atTractor)
equal(H.resolvePump(atTractor).autoThrottle, "proportional", "autoThrottle override cleared back to catalog default")

local propPump = {maxFlow = 165, ratedRpm = 2200, autoThrottle = "proportional"}
local stepPump = {maxFlow = 165, ratedRpm = 2200, autoThrottle = "stepped"}
local limits = {minRpm = 800, maxRpm = 2200, rpmLimit = 2200}

local rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "lift", isActive = true, demand = 4}}}, limits)
equal(rpm, 0, "work demand below MIN_WORK_DEMAND_LPM does not boost")
equal(info.reason, "idle", "below threshold reports idle")

rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "lift", isActive = true, demand = 30}}}, limits)
equal(rpm, 0, "idle RPM already covers small work demand")
equal(info.reason, "idle_sufficient", "sufficient idle flow reports idle_sufficient")

local expectedPropRpm = (80 * AT.FLOW_MARGIN / (165 * (1 - C.VOLUMETRIC.BASE_LEAKAGE))) * 2200
rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "cylinders", isActive = true, demand = 80}}}, limits)
near(rpm, expectedPropRpm, 0.01, "proportional mode computes flow-matched target RPM")
equal(info.active, true, "proportional mode active")
equal(info.reason, "demand", "proportional mode reason")

rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "cylinders", isActive = true, demand = 200}}}, limits)
near(rpm, 2200 * AT.MAX_RPM_RATIO, 0.01, "proportional target caps at MAX_RPM_RATIO * ratedRpm")

rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "cylinders", isActive = true, demand = 200}}},
    {minRpm = 800, maxRpm = 2200, rpmLimit = 1500})
near(rpm, 1500, 0.01, "target respects motor.rpmLimit")

rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "steering", isPriority = true, isActive = true, demand = 35}}}, limits)
equal(rpm, 0, "steering alone does not trigger auto-throttle")

local expectedWithSteering = ((60 + 25) * AT.FLOW_MARGIN / (165 * (1 - C.VOLUMETRIC.BASE_LEAKAGE))) * 2200
rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {
        {functionId = "steering", isPriority = true, isActive = true, demand = 25},
        {functionId = "cylinders", isActive = true, demand = 60}
    }}, limits)
near(rpm, expectedWithSteering, 0.01, "steering + active work adds to totalDemand")

rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "lift", isActive = true, isStalled = true, demand = 80}}}, limits)
equal(rpm, 0, "stalled consumer against relief does not trigger boost")

rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 12, dryness = 0,
    consumers = {{functionId = "cylinders", isActive = true, demand = 140}}}, limits)
near(rpm, 2200 * AT.COLD_MAX_RPM_RATIO, 0.01, "cold oil limits target RPM to COLD_MAX_RPM_RATIO")
equal(info.reason, "cold_limited", "cold cap reason reported")

rpm, info = H.computeAutoThrottleTarget(propPump, {isRunning = true, viscosityRatio = 1, dryness = 0.5,
    consumers = {{functionId = "cylinders", isActive = true, demand = 80}}}, limits)
equal(rpm, 0, "dry tank inhibits auto-throttle")
equal(info.reason, "dry_tank", "dry tank reason reported")

rpm, info = H.computeAutoThrottleTarget(stepPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "lift", isActive = true, demand = 6}}}, limits,
    {transmissionType = "manual", speedKmh = 0, isNeutralOrClutched = false})
equal(rpm, 0, "stepped mode ignores demand below STEPPED_MIN_DEMAND_LPM")

rpm, info = H.computeAutoThrottleTarget(stepPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "lift", isActive = true, demand = 25}}}, limits,
    {transmissionType = "manual", speedKmh = 0, isNeutralOrClutched = false})
near(rpm, 2200 * AT.STEPPED_RPM_RATIO, 0.01, "stepped mode sets STEPPED_RPM_RATIO when stationary")
equal(info.reason, "stepped", "stepped reason reported")

rpm, info = H.computeAutoThrottleTarget(stepPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "lift", isActive = true, demand = 25}}}, limits,
    {transmissionType = "manual", speedKmh = 5, isNeutralOrClutched = false})
equal(rpm, 0, "stepped mode inhibits while moving in manual gear")
equal(info.reason, "moving_manual", "moving manual reason reported")

rpm = H.computeAutoThrottleTarget(stepPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "lift", isActive = true, demand = 25}}}, limits,
    {transmissionType = "manual", speedKmh = 5, isNeutralOrClutched = true})
near(rpm, 2200 * AT.STEPPED_RPM_RATIO, 0.01, "stepped mode allows boost when clutched/neutral")

rpm = H.computeAutoThrottleTarget(stepPump, {isRunning = true, viscosityRatio = 1, dryness = 0,
    consumers = {{functionId = "lift", isActive = true, demand = 25}}}, limits,
    {transmissionType = "variable", speedKmh = 8, isNeutralOrClutched = false})
near(rpm, 2200 * AT.STEPPED_RPM_RATIO, 0.01, "stepped mode allows boost on CVT while moving")

-- Motor hooks, smooth ramp, hold timer, and closed-loop flow improvement
local setLastRpmCalls = 0
Utils = {
    overwrittenFunction = function(oldFunc, newFunc)
        return function(self, ...)
            return newFunc(self, oldFunc, ...)
        end
    end
}
MotorState = {OFF = 0, STARTING = 1, ON = 2}
VehicleMotor = {
    getRequiredMotorRpmRange = function(self)
        return self.minRpm, self.maxRpm
    end,
    setLastRpm = function(self, lastRpm)
        setLastRpmCalls = setLastRpmCalls + 1
        self.lastRealMotorRpm = lastRpm
        self.lastMotorRpm = lastRpm
    end,
    update = function(self, _dt)
        self:setLastRpm(self.rawPhysicsRpm)
        self.equalizedMotorRpm = self.lastRealMotorRpm
    end
}
H._motorHooksInstalled = false
H.installMotorHooks()

local closedLoop = makeTractor("data/vehicles/test/autothrottle.xml", 120, 5.0)
local boomTool = makeImplement("data/vehicles/test/folder.xml", 1.5, {
    folding = true,
    spec_foldable = {foldingParts = {{animationName = "fold"}}},
    getIsAnimationPlaying = function(self) return self.folding end
})
attach(closedLoop, boomTool, {isHead = false})
H.setOverride(closedLoop, "pumpType", "loadSensing")
H.setOverride(closedLoop, "pumpFlowLpm", 120)
H.setOverride(closedLoop, "ratedRpm", 2200)
H.setOverride(boomTool, "strokeFlowLpm", 80)

local clMotor = closedLoop.motor
clMotor.vehicle = closedLoop
clMotor.minRpm = 800
clMotor.maxRpm = 2200
clMotor.rpmLimit = 2200
clMotor.rawPhysicsRpm = 800
clMotor.lastMotorRpm = 800
clMotor.equalizedMotorRpm = 800
clMotor.getLastModulatedMotorRpm = function(self) return self.lastMotorRpm end
closedLoop.getMotorState = function() return MotorState.ON end
closedLoop.getLastSpeed = function() return 0 end
closedLoop.raiseActive = function(self) self.activeRaised = (self.activeRaised or 0) + 1 end
for key, fn in pairs(VehicleMotor) do clMotor[key] = fn end

-- With autoThrottle off at idle (800 RPM), the fold stroke is starved.
H.update(closedLoop, 200)
local idleRatio = H.getFlowRatio(closedLoop, "fold")
check(idleRatio < 0.7, "idle RPM starves high-demand fold flow before auto-throttle")

-- Enable proportional auto-throttle and tick motor + hydraulic updates.
H.setOverride(closedLoop, "autoThrottle", "proportional")
H.update(closedLoop, 200)
local targetInfo = H.getAutoThrottleState(closedLoop)
check(targetInfo.requestedRpm > 1400, "auto-throttle computes elevated target RPM")

setLastRpmCalls = 0
clMotor:update(100)
equal(setLastRpmCalls, 1, "VehicleMotor:update invokes setLastRpm exactly once")
check(clMotor.lastMotorRpm > 800 and clMotor.lastMotorRpm < targetInfo.requestedRpm,
    "ramp up is smooth rather than instantaneous")
local reqMin, reqMax = clMotor:getRequiredMotorRpmRange()
near(reqMin, clMotor.lastMotorRpm, 0.01, "getRequiredMotorRpmRange reflects ramped boost RPM")
equal(reqMax, 2200, "getRequiredMotorRpmRange preserves maxRpm")
near(clMotor.equalizedMotorRpm, clMotor.lastMotorRpm, 0.01, "equalizedMotorRpm matches boosted RPM")

for _ = 1, 20 do
    clMotor:update(100)
    H.update(closedLoop, 200)
end
near(H.getAutoThrottleRpm(closedLoop), targetInfo.requestedRpm, 1.0, "boost reaches target RPM")
near(H.getFlowRatio(closedLoop, "fold"), 1.0, 0.01, "boosted RPM restores full fold flow ratio")

-- Stop demand: hold timer maintains RPM during HOLD_SECONDS, then ramps down smoothly.
boomTool.folding = false
H.update(closedLoop, 200)
local heldRpm = H.getAutoThrottleRpm(closedLoop)
for _ = 1, 10 do clMotor:update(100) end
near(H.getAutoThrottleRpm(closedLoop), heldRpm, 1.0, "RPM holds during HOLD_SECONDS after demand ends")
for _ = 1, 15 do clMotor:update(100) end
check(H.getAutoThrottleRpm(closedLoop) < heldRpm and H.getAutoThrottleRpm(closedLoop) > 800,
    "RPM ramps down smoothly after hold expires")
for _ = 1, 30 do clMotor:update(100) end
equal(H.getAutoThrottleRpm(closedLoop), 0, "boost returns to 0 at idle")

-- Engine stop or switching to none clears active boost immediately.
boomTool.folding = true
H.update(closedLoop, 200)
clMotor:update(500)
check(H.getAutoThrottleRpm(closedLoop) > 800, "boost active before engine stop")
closedLoop.motorStarted = false
clMotor:update(100)
equal(H.getAutoThrottleRpm(closedLoop), 0, "engine stop clears boost immediately")

closedLoop.motorStarted = true
H.update(closedLoop, 200)
clMotor:update(500)
check(H.getAutoThrottleRpm(closedLoop) > 800, "boost active before disabling mode")
H.setOverride(closedLoop, "autoThrottle", "none")
H.update(closedLoop, 200)
equal(H.getAutoThrottleRpm(closedLoop), 0, "switching autoThrottle to none clears boost immediately")

H.clearOverrides(closedLoop)
H.clearOverrides(boomTool)
Utils = nil
MotorState = nil
VehicleMotor = nil

-- Folding & plow animation mapping: exposed via getAnimationFunction without
-- duplicating tipping/auxiliary consumers in getHydraulicAnimations.
local plowFolder = makeImplement("data/vehicles/test/plowFolder.xml", 2.0, {
    spec_foldable = {foldingParts = {{animationName = "foldPlow", animCharSet = 0}}},
    spec_plow = {rotationPart = {turnAnimation = "turnPlow"}}
})
equal(H.getAnimationFunction(plowFolder, "foldPlow"), "fold", "folding animation maps to fold")
equal(H.getAnimationFunction(plowFolder, "turnPlow"), "plowRotation", "plow turn animation maps to plowRotation")
local auxOnly = H.getHydraulicAnimations(plowFolder)
equal(auxOnly.foldPlow, nil, "fold animation is excluded from getHydraulicAnimations")
equal(auxOnly.turnPlow, nil, "plow turn animation is excluded from getHydraulicAnimations")

-- Skeletal i3d folding track (animCharSet ~= 0) activates fold consumer while foldMoveDirection ~= 0.
local charSetTractor = makeTractor("data/vehicles/test/charSetTractor.xml", 100, 5.0)
local charSetImpl = makeImplement("data/vehicles/test/charSetImpl.xml", 2.0, {
    spec_foldable = {foldMoveDirection = 1, foldingParts = {{animCharSet = 7}}}
})
attach(charSetTractor, charSetImpl, {isHead = false})
H.update(charSetTractor, 200)
local activeFold = false
for _, consumer in ipairs(H.getState(charSetTractor).consumers) do
    if consumer.functionId == "fold" and consumer.isActive ~= false then activeFold = true end
end
equal(activeFold, true, "animCharSet folding track activates fold consumer")
end)()

-- Catalog loader limits include the reference tool once. Run the actual
-- attachment mass sampler for both the machine boom and a detachable arm.
do
    dofile("scripts/core/ADS_VehicleState.lua")
    AttacherJoints = {JOINTTYPE_SKIDSTEER = 12, JOINTTYPE_FRONTLOADER = 13, JOINTTYPE_IMPLEMENT = 1}
    local function lift(kg, armPath, override)
        local vehicle = makeTractor(armPath and "data/vehicles/test/tractor.xml" or
            "data/vehicles/newHolland/l318/l318.xml", 61, 2.43)
        local joint = {jointType = armPath and AttacherJoints.JOINTTYPE_FRONTLOADER or AttacherJoints.JOINTTYPE_SKIDSTEER}
        local tool = {node = {y = 1}, rotSpeed = 1, move = 0, curRot = {0, 0, 0},
            attacherJoints = {joint}, axisActionIcon = "CRANE_ARM1_ROTATE_X"}
        local bucket = makeImplement("bucket.xml", kg / 1000)
        local carrier = vehicle
        if armPath then
            carrier = makeImplement("data/vehicles/" .. armPath .. ".xml", 0.75)
            attach(vehicle, carrier, {workSource = "cylinders"})
        else
            local spec = vehicle.spec_AdvancedDamageSystem
            spec.adsVehicleCapabilities = {hasWorkEquipment = true}
            spec.implements = {{name = "L318", mass = 2.43, isHead = true, supportWheelCount = 4}}
            spec.implementObjects = {vehicle}
        end
        carrier.spec_cylindered = {movingTools = {tool}}
        carrier.spec_attacherJoints = {attacherJoints = {joint}}
        carrier.getAttachedImplements = function() return {{object = bucket, jointDescIndex = 1}} end
        if override then
            H.setOverride(carrier, armPath and "liftCapacityKg" or "boomLiftCapacityKg", override)
        end
        H.update(vehicle, 200)
        tool.move, tool.node.y, tool.curRot[1] = 1, 1.2, 0.1
        H.update(vehicle, 200)
        local state = H.getState(vehicle)
        local c = state.consumers[1]
        near(c.loadKg, kg, 0.01, "only the attachment and its contents count")
        equal(c.direction, "up", "testing a lifting command")
        equal(c.isStalled, state.flowRatios.cylinders == 0, "stall and actuator agree")
        return c
    end
    local reported = lift(860)
    equal(reported.isStalled, false, "L318 lifts the reported 860 kg")
    near(reported.required, 139.63, 0.1, "reported load leaves working pressure in reserve")
    equal(lift(612 + 702 * 0.78).isStalled, false, "Paladin with 702 L of wheat")
    equal(lift(612 + 1284 * 0.80).isStalled, true, "oversized load still opens relief")
    equal(lift(860, nil, 820).isStalled, true, "explicit machine override stays exact")
    local l630 = "caseIH/frontloaderL630/frontloaderL630"
    equal(lift(450 + 1250 * 0.7, l630).isStalled, false, "L630 lifts a full Albutt manure grab")
    equal(lift(2000, l630).isStalled, true, "L630 still has a finite lift limit")
    equal(lift(1325, l630, 1100).isStalled, true, "explicit arm override stays exact")
    equal(lift(2506 + 355, "johnDeere/frontloader600R/frontloader683R").isStalled, false,
        "683R lifts the published payload with its reference bucket")
    for _, model in ipairs({"xb150", "xb190"}) do
        local c = lift(2600, "hauer/" .. model .. "/" .. model)
        equal(c.capacitySource, "catalog:vehicle", model .. " uses its own rating")
        equal(c.isStalled, false, model .. " lifts pallet and fork")
    end
end

print(string.format("ADS_HydraulicTest: PASS (%d checks)", checks))
