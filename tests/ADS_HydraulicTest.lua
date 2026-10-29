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
    return name == "hydraulicsEnabled" and vehicle.hydraulicsEnabled ~= false
end}
ADS_Components = {
    hasComponent = function(_, id) return id == "mainHydraulicPump" end,
    getComponentResource = function() return pumpResource end
}
ADS_VehicleState = {
    getWorkEquipmentLoadMass = function() return 0 end,
    getHitchLoadMass = function(object) return object.mass end
}
local factorValues = {hydraulicMotionLoad = 0.25, heavyLift = 0.5}
ADS_Factors = {get = function(_, id) return factorValues[id] end}
-- Joints in front of the root node have positive z.
localToLocal = function(node) return 0, 0, node.z or -1 end
getWorldTranslation = function(node) return 0, node.y or 0, 0 end

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
for _, category in ipairs({"tractorsS", "tractorsM", "tractorsL", "planters"}) do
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

local state = H.solve(lsPump, {}, operating)
equal(state.pressure, C.STANDBY_PRESSURE_BAR, "LS idles at standby")
equal(state.pumpFlow, 0, "LS delivers nothing without demand")
state = H.solve(gearPump, {}, operating)
check(state.pumpFlow > 55, "gear pump always circulates its flow")
check(state.pressure < 20, "open centre circulates at low pressure")
check(state.heatPowerKw > 0 and state.heatPowerKw < 2, "circulation loss is small")

local function consumer(required, demand, direction, loadPressure)
    return {name = "test", functionId = "lift", direction = direction or "up", required = required,
        demand = demand, delivered = 0, loadPressure = loadPressure or 0}
end
state = H.solve(gearPump, {consumer(250, 40)}, operating)
equal(state.isReliefOpen, true, "load above relief opens the valve")
equal(state.pressure, 190, "pressure held at relief")
equal(state.consumers[1].delivered, 0, "overloaded lift stalls")
near(state.reliefFlow, state.availableFlow, 0.001, "gear pump spills the whole flow over relief")
near(state.heatPowerKw, 190 * state.availableFlow / 600, 0.01, "all gear-pump power becomes heat")
state = H.solve(lsPump, {consumer(250, 40)}, operating)
equal(state.pumpFlow, 0, "LS pump cuts off at relief")
check(state.heatPowerKw < 0.001, "LS stall wastes almost nothing")

state = H.solve(lsPump, {consumer(120, 40)}, operating)
equal(state.isReliefOpen, false, "load below relief")
near(state.consumers[1].delivered, 40, 0.001, "demand met")
check(state.pressure > 120 and state.pressure < 150, "LS pressure = load + margin + line loss")

state = H.solve(lsPump, {consumer(C.LOWERING_PRESSURE_BAR, 40, "down", 150)}, operating)
check(state.pressure < 60, "lowering runs at low pump pressure")
near(state.throttleHeatKw, 150 * 40 / 600, 0.001, "lowered load is throttled into heat")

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
local cold = H.solve(lsPump, {consumer(100, 100)}, {rpm = 2200, oilTemperature = -10, pumpWear = 0})
local warm = H.solve(lsPump, {consumer(100, 100)}, {rpm = 2200, oilTemperature = 50, pumpWear = 0})
check(cold.pressure > warm.pressure, "cold oil raises line losses")

-- ----------------------------------------------------------
--                       UPDATE
-- ----------------------------------------------------------

-- Rex 4 lifting a 2.2 t mounted plough, 2.7 t rear capacity, Precea fan running.
rex.spec_AdvancedDamageSystem.chassisSteerState = {isMoving = true, rateFactor = 1}
local plough = makeImplement("data/vehicles/test/plough.xml", 2.2)
local joint = {moveAlpha = 0.5, lowerAlpha = 1, upperAlpha = 0, moveDown = false, moveTime = 3000,
    jointTransform = {z = -2}}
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
local texts, rectangles = 0, 0
drawView({x = 0, topY = 1, width = 0.6, textSize = 0.012, lineHeight = 0.012,
    queueText = function(_, _, _, value) texts = texts + 1; check(type(value) == "string", "text row") end,
    queueRectangle = function() rectangles = rectangles + 1 end}, view)
check(texts > view.lineCount and rectangles >= 6, "rows and bars drawn")
equal(buildView(client).lineCount, 1, "client shows the server-only note")
equal(buildView(makeTractor("data/vehicles/test/none.xml", 100, 4)).lineCount, 1,
    "vehicle without state shows a note")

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
check(output:find("pump: gear", 1, true) ~= nil, "info prints the pump")
check(output:find("Usage", 1, true) ~= nil, "invalid value prints usage")
equal(preceaFlow, 40, "set on an implement row")
equal(rexFlow, 64, "set on the machine refreshes the state")
equal(H.getState(rex).pump.maxFlow, 50, "reset restores catalog data")
equal(H.getDataValue(precea, "motorFlowLpm"), 28, "reset clears implement values")

print(string.format("ADS_HydraulicTest: PASS (%d checks)", checks))
