-- Hydraulic pump and consumer simulation of the machine and its implements.
-- The result is shown in the debug panel and printed by ads_hydraulicSim. The
-- speed of the actuators (see Speed below) and the transmission oil heat (see
-- Heat below) follow it; wear does not read it yet.
--
-- Runs on the server in the 200 ms state group (ADS_VehicleState). It reuses
-- the 500 ms attachment snapshot for which functions work (workSource) and
-- reads live joint alphas and tool heights for the stroke direction.
--
-- Pump: flow = maxFlow x engine rpm / rated rpm x volumetric efficiency x
-- suction fill, the efficiency falling with thin (hot) oil, pressure and pump
-- wear. Thick (cold) oil cannot fill the pump chambers in time: the fill falls
-- with viscosity and more at high rpm, so cold hydraulics are slow and raising
-- the engine speed helps little; the line losses rise as well. The shared
-- transmission/hydraulic oil (ADS_Consumables) counts too: a low level lets
-- the pump draw air (less flow, foaming heat), a clogged suction filter
-- starves it at high flow, aged oil leaks more inside the pump. A gear pump
-- (open centre) always delivers its full flow at the working pressure and
-- spills the excess; a load-sensing pump delivers demand plus a pressure
-- margin and idles at standby. Steering takes its share first; the rest is
-- shared in proportion to demand. A load above the relief pressure stalls.
-- Pressure follows the lifted mass against the lifting capacity when lifting;
-- lowering runs at low pump pressure while the load's pressure is throttled
-- into heat. Folding, plough turnover and motors use fixed pressure shares.
-- Animated functions: a tipping body or hook-lift unloading (pressure from
-- empty to full load, lowering under its weight) and auxiliary animations
-- (covers, doors, ridge markers, pickups, pipes, bale loaders, lifting axles)
-- draw oil while their animation plays; their speed follows the flow too.
--
-- Speed: the flow each function receives against what it asks for (delivered /
-- demanded, counting only the functions that move) sets its actuator speed:
-- hitch and boom cylinders, folding and plough turnover run at that ratio, never
-- below FLOW_SPEED.MIN_RATIO. A load above the relief pressure does not move at
-- all (ratio 0) while the same command is held; the opposite command (lowering)
-- releases it. A hydraulic motor implement (seeder fan) loses
-- nothing above MOTOR_FULL_RATIO and works at a reduced maximum speed below it.
-- The ratios are server-calculated and synchronized in steps (getFlowRatio).
--
-- Steering: a hydrostatic metering unit needs flow in proportion to how fast
-- the driver steers and pressure in proportion to how hard the wheels turn
-- (front axle load, standstill, articulation). It is served first; when its
-- flow is short the wheels follow the input at the speed the oil allows, not
-- below a hand-pumped minimum; a load above the steering relief spills over
-- it and the wheels barely move; with the engine off steering is manual.
-- The input is limited on the server in the physics update (filterSteeringInput).
--
-- Heat: pump losses are the hydraulic power that does no work (excess flow of
-- an open-centre pump at the working pressure, the spool and line pressure
-- drops, the load-sensing margin), the internal leakage at the working
-- pressure and the mechanical loss of the pump. Valve heat is oil forced
-- through a restriction: relief spill and the throttled load while lowering.
-- ADS_Thermal turns valve heat into temperature faster (THERMAL.HYDRAULIC).
--
-- Data: console override -> catalog (ADS_VehicleCatalog, also for implements)
-- -> vehicle XML (vehicle.advancedDamageSystem.hydraulics#field) -> estimate.
-- Hydraulic motors have no estimate: without data their flow is zero.
-- All state is transient and server-side, never saved; only the speed ratios
-- and the cold oil flag are synchronized to clients.
ADS_Hydraulic = ADS_Hydraulic or {}

local M = ADS_Hydraulic

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.PUMP_TYPES = {GEAR = "gear", LOAD_SENSING = "loadSensing"}
M.FUNCTIONS = {LIFT = "lift", FOLD = "fold", TURNOVER = "plowRotation", CYLINDERS = "cylinders",
    MOTOR = "motor", STEERING = "steering", TIPPING = "tipping", AUXILIARY = "auxiliary"}
M.DIRECTIONS = {UP = "up", DOWN = "down", NEUTRAL = "neutral"}
M.XML_KEY = "vehicle.advancedDamageSystem.hydraulics"

local JOINT_ALPHA_EPSILON = 0.0001
-- Order of the synchronized flow ratios; the stream layout depends on it.
local FLOW_FUNCTIONS = {M.FUNCTIONS.LIFT, M.FUNCTIONS.FOLD, M.FUNCTIONS.TURNOVER,
    M.FUNCTIONS.CYLINDERS, M.FUNCTIONS.MOTOR, M.FUNCTIONS.TIPPING, M.FUNCTIONS.AUXILIARY}
local FLOW_STEP_BITS = 5

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function number(value, fallback, minimum, maximum)
    local result = tonumber(value)
    if result == nil or result ~= result or result == math.huge or result == -math.huge then
        result = tonumber(fallback) or 0
    end
    if minimum ~= nil then result = math.max(result, minimum) end
    if maximum ~= nil then result = math.min(result, maximum) end
    return result
end

local function config()
    return ADS_Config.HYDRAULICS.SIMULATION
end

-- bar x l/min / 600 = kW
local function kilowatts(pressureBar, flowLpm)
    return pressureBar * flowLpm / 600
end

local function getOwnMassKg(object)
    if object == nil or object.getTotalMass == nil then return 0 end
    return number(object:getTotalMass(true), 0, 0) * 1000
end

local function isValidValue(field, value)
    local kind = ADS_VehicleProfile.HYDRAULIC_FIELDS[field]
    if kind == "number" then
        return type(value) == "number" and value == value and value > 0 and value < math.huge
    elseif kind == "boolean" then
        return type(value) == "boolean"
    elseif field == "pumpType" then
        return value == M.PUMP_TYPES.GEAR or value == M.PUMP_TYPES.LOAD_SENSING
    end
    return false
end

-- ==========================================================
--                      DATA RESOLUTION
-- ==========================================================

-- Read once per object; mod authors can declare the same fields as attributes
-- of vehicle.advancedDamageSystem.hydraulics in their vehicle XML.
local function getXmlValues(object)
    if object.adsHydraulicXmlValues ~= nil then return object.adsHydraulicXmlValues end
    local values = {}
    object.adsHydraulicXmlValues = values
    if XMLFile == nil or XMLFile.loadIfExists == nil or type(object.configFileName) ~= "string" then
        return values
    end
    local xmlFile = XMLFile.loadIfExists("adsHydraulicData", object.configFileName)
    if xmlFile == nil then return values end
    for field, kind in pairs(ADS_VehicleProfile.HYDRAULIC_FIELDS) do
        local path = M.XML_KEY .. "#" .. field
        local value
        if kind == "number" then
            value = xmlFile:getFloat(path)
        elseif kind == "boolean" then
            value = xmlFile:getBool(path)
        else
            value = xmlFile:getString(path)
        end
        if value ~= nil and isValidValue(field, value) then values[field] = value end
    end
    xmlFile:delete()
    return values
end

-- Returns value, source ("console", "catalog:*", "xml") or nil.
function M.getDataValue(object, field)
    if object == nil or ADS_VehicleProfile.HYDRAULIC_FIELDS[field] == nil then return nil end
    local overrides = object.adsHydraulicOverrides
    if overrides ~= nil and overrides[field] ~= nil then return overrides[field], "console" end
    local value, source = ADS_VehicleProfile.getObjectCatalogValue(object, "hydraulics." .. field)
    if value ~= nil then return value, source end
    value = getXmlValues(object)[field]
    if value ~= nil then return value, "xml" end
    return nil, nil
end

-- Transient manual value for tests in game; nil removes it. Returns success.
function M.setOverride(object, field, value)
    if object == nil or ADS_VehicleProfile.HYDRAULIC_FIELDS[field] == nil then return false end
    if value ~= nil and not isValidValue(field, value) then return false end
    object.adsHydraulicOverrides = object.adsHydraulicOverrides or {}
    object.adsHydraulicOverrides[field] = value
    return true
end

function M.clearOverrides(object)
    if object ~= nil then object.adsHydraulicOverrides = nil end
end

local function resolve(object, field, estimate)
    local value, source = M.getDataValue(object, field)
    if value ~= nil then return value, source end
    return estimate, "estimate"
end

-- ----------------------------------------------------------
--                       PUMP DATA
-- ----------------------------------------------------------

function M.resolvePump(vehicle)
    local C = config()
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local horsepower = motor ~= nil and number(motor.peakMotorPower, 0, 0) * 1.36 or 0
    local massKg = getOwnMassKg(vehicle)
    local pump, sources = {}, {}
    pump.enginePowerKw = horsepower / 1.36
    local capacity = C.LIFT_CAPACITY_PER_MASS

    pump.type, sources.type = resolve(vehicle, "pumpType",
        horsepower >= C.LOAD_SENSING_MIN_HP and M.PUMP_TYPES.LOAD_SENSING or M.PUMP_TYPES.GEAR)
    pump.maxFlow, sources.maxFlow = resolve(vehicle, "pumpFlowLpm",
        number(C.FLOW_BASE_LPM + C.FLOW_PER_HP_LPM * horsepower, 0, C.FLOW_MIN_LPM, C.FLOW_MAX_LPM))
    pump.relief, sources.relief = resolve(vehicle, "reliefPressureBar", C.RELIEF_PRESSURE_BAR[pump.type])
    pump.ratedRpm, sources.ratedRpm = resolve(vehicle, "ratedRpm",
        motor ~= nil and number(motor.maxRpm, 2200, 1) or 2200)
    pump.separateSteeringPump, sources.separateSteeringPump = resolve(vehicle, "separateSteeringPump", false)
    -- Data only for now (debug panel and analysis): the simulation does not read it yet.
    pump.sharedTransmissionCircuit, sources.sharedTransmissionCircuit = resolve(vehicle, "sharedTransmissionCircuit", false)
    pump.rearLift, sources.rearLift = resolve(vehicle, "rearLiftCapacityKg", massKg * capacity.REAR)
    pump.frontLift, sources.frontLift = resolve(vehicle, "frontLiftCapacityKg", massKg * capacity.FRONT)
    pump.boomLift, sources.boomLift = resolve(vehicle, "boomLiftCapacityKg", massKg * capacity.BOOM)
    pump.boomFlow, sources.boomFlow = resolve(vehicle, "strokeFlowLpm", pump.maxFlow * C.BOOM_DEMAND_SHARE)
    pump.steeringFlow, sources.steeringFlow = resolve(vehicle, "steeringFlowLpm",
        number(C.STEERING.FLOW_BASE_LPM + C.STEERING.FLOW_PER_TONNE_LPM * massKg / 1000, 0,
            C.STEERING.FLOW_MIN_LPM, C.STEERING.FLOW_MAX_LPM))
    pump.sources = sources
    return pump
end

-- ==========================================================
--                       OIL AND PUMP STATE
-- ==========================================================

function M.getViscosityRatio(temperature)
    local C = config().OIL
    local ratio = math.exp(-C.VISCOSITY_SLOPE * (number(temperature, C.REFERENCE_TEMPERATURE) - C.REFERENCE_TEMPERATURE))
    return number(ratio, 1, C.MIN_VISCOSITY_RATIO, C.MAX_VISCOSITY_RATIO)
end

-- Share of the displacement that thick oil still fills on the suction side.
-- Falls from 1 at COLD.FULL_FILL_VISCOSITY_RATIO to COLD.MIN_FILL at
-- COLD.MIN_FILL_VISCOSITY_RATIO, in proportion to the rpm ratio.
function M.getSuctionFill(viscosityRatio, rpmRatio)
    local C = config().OIL.COLD
    local span = math.max(C.MIN_FILL_VISCOSITY_RATIO - C.FULL_FILL_VISCOSITY_RATIO, 0.001)
    local thickness = number((number(viscosityRatio, 1) - C.FULL_FILL_VISCOSITY_RATIO) / span, 0, 0, 1)
    return number(1 - (1 - C.MIN_FILL) * thickness * number(rpmRatio, 1, 0, 1), 1, C.MIN_FILL, 1)
end

-- Share the pump still fills with a low oil level (air) and through a clogged
-- suction filter (restriction grows with flow and viscosity). Returns air, filter.
function M.getOilSupplyFill(oilLevel, filterClogging, viscosityRatio, rpmRatio)
    local A, F = config().OIL.AERATION, config().OIL.FILTER
    local span = math.max(A.START_LEVEL - A.EMPTY_LEVEL, 0.001)
    local air = number((A.START_LEVEL - number(oilLevel, 1, 0, 1)) / span, 0, 0, 1)
    local airFill = 1 - (1 - A.MIN_FILL) * air
    local clog = number((number(filterClogging, 0, 0, 1) - F.START_CLOGGING) / math.max(1 - F.START_CLOGGING, 0.001), 0, 0, 1)
    local restriction = number(rpmRatio, 1, 0, 1) * math.sqrt(number(viscosityRatio, 1, 0.01, 4))
    local filterFill = 1 - F.MAX_FILL_LOSS * clog * number(restriction, 0, 0, 1)
    return airFill, filterFill, air
end

-- Internal leakage factor of aged oil (1 for fresh oil).
function M.getOilLeakageFactor(oilQuality)
    local Q = config().OIL.QUALITY
    local aged = number((Q.START_QUALITY - number(oilQuality, 1, 0, 1)) / math.max(Q.START_QUALITY, 0.001), 0, 0, 1)
    return 1 + (Q.MAX_LEAKAGE_FACTOR - 1) * aged
end

-- Internal leakage grows with pressure and wear, with thin and with aged oil.
function M.getVolumetricEfficiency(pressureRatio, viscosityRatio, pumpWear, leakageFactor)
    local C = config().VOLUMETRIC
    local leakage = (C.BASE_LEAKAGE + C.WEAR_LEAKAGE * number(pumpWear, 0, 0, 1))
        * number(pressureRatio, 0, 0, 1) / math.sqrt(number(viscosityRatio, 1, 0.01))
        * number(leakageFactor, 1, 1)
    return number(1 - leakage, 1, C.MIN_EFFICIENCY, 1)
end

-- Shared transmission/hydraulic oil from the consumables: level, quality, filter clogging.
local function getOilCondition(spec)
    local consumables = spec.consumables or {}
    local oil, filter = consumables.transmissionHydraulicOil, consumables.transmissionHydraulicOilFilter
    return oil ~= nil and number(oil.level, 1, 0, 1) or 1, oil ~= nil and number(oil.quality, 1, 0, 1) or 1,
        filter ~= nil and number(filter.clogging, 0, 0, 1) or 0
end

local function getPumpWear(vehicle)
    if ADS_Components == nil or ADS_Components.getComponentResource == nil then return 0 end
    local resource = ADS_Components.getComponentResource(vehicle, "mainHydraulicPump")
    return resource ~= nil and number(1 - resource, 0, 0, 1) or 0
end

-- ==========================================================
--                         CONSUMERS
-- ==========================================================

local function strokeFlow(volumeLiters, seconds)
    local C = config()
    seconds = number(seconds, C.DEFAULT_STROKE_SECONDS, C.MIN_STROKE_SECONDS)
    return number(volumeLiters / seconds * 60, 0, C.STROKE_FLOW_MIN_LPM, C.STROKE_FLOW_MAX_LPM)
end

local function getAnimationSeconds(object, animationName)
    if animationName == nil or object.getAnimationDuration == nil then return nil end
    -- Native fallback for an unknown animation is 1 ms.
    local duration = tonumber(object:getAnimationDuration(animationName))
    return duration ~= nil and duration > 1 and duration / 1000 or nil
end

local function isFrontJoint(vehicle, jointDesc)
    local node = jointDesc ~= nil and jointDesc.jointTransform or nil
    local root = vehicle.rootNode or ((vehicle.components or {})[1] or {}).node
    if node == nil or root == nil or localToLocal == nil then return false end
    local _, _, z = localToLocal(node, root, 0, 0, 0)
    return number(z, 0) > 0
end

local function newConsumer(name, functionId, direction)
    return {name = name, functionId = functionId, direction = direction or M.DIRECTIONS.NEUTRAL,
        demand = 0, delivered = 0, required = 0, loadPressure = 0, loadKg = 0, capacityKg = 0,
        flowSource = "estimate", isStalled = false, isActive = false}
end

-- Lifting needs load / capacity of the relief pressure; lowering runs at low
-- pump pressure, but the load pressure is throttled over the valve.
local function applyLoadPressure(consumer, pump, loadKg, capacityKg)
    local C = config()
    consumer.loadKg, consumer.capacityKg = loadKg, capacityKg
    consumer.loadPressure = capacityKg > 0 and pump.relief * loadKg / capacityKg or 0
    if consumer.direction == M.DIRECTIONS.DOWN then
        consumer.required = math.min(C.LOWERING_PRESSURE_BAR, pump.relief)
    elseif consumer.direction == M.DIRECTIONS.UP then
        consumer.required = math.max(consumer.loadPressure, C.LOWERING_PRESSURE_BAR)
    else
        consumer.required = math.max(pump.relief * C.FUNCTION_PRESSURE_RATIO.neutral, consumer.loadPressure * 0.5)
        consumer.loadPressure = 0
    end
end

-- A lowering load pushes its oil out through the valve at the stroke flow, but
-- the pump only supplies a share of it (see LOWERING_FLOW_SHARE).
local function applyLoweringFlow(consumer, share)
    if consumer.direction ~= M.DIRECTIONS.DOWN then return end
    consumer.returnFlow = consumer.demand
    consumer.demand = consumer.demand * number(share, 1, 0, 1)
end

-- Joint alpha moving toward its lower alpha means lowering; without a usable
-- sample the native lowering command decides.
local function getJointDirection(cache, jointDesc)
    local alpha = tonumber(jointDesc.moveAlpha)
    local previous = cache.jointAlpha[jointDesc]
    cache.nextJointAlpha[jointDesc] = alpha
    local lower, upper = tonumber(jointDesc.lowerAlpha), tonumber(jointDesc.upperAlpha)
    if alpha ~= nil and previous ~= nil and lower ~= nil and upper ~= nil and lower ~= upper
        and math.abs(alpha - previous) > JOINT_ALPHA_EPSILON then
        return (alpha - previous) * (lower - upper) > 0 and M.DIRECTIONS.DOWN or M.DIRECTIONS.UP
    end
    return jointDesc.moveDown == true and M.DIRECTIONS.DOWN or M.DIRECTIONS.UP
end

-- Largest height change of the object's actuator nodes since the last update.
local function getToolDirection(cache, object)
    local cylindered = object.spec_cylindered
    if cylindered == nil or getWorldTranslation == nil then return M.DIRECTIONS.NEUTRAL end
    local largest = 0
    for _, tool in ipairs(cylindered.movingTools or {}) do
        if tool.node ~= nil and (tool.rotSpeed ~= nil or tool.transSpeed ~= nil or tool.animName ~= nil) then
            local _, y = getWorldTranslation(tool.node)
            local previous = cache.toolHeight[tool]
            cache.nextToolHeight[tool] = y
            if previous ~= nil and y ~= nil and math.abs(y - previous) > math.abs(largest) then
                largest = y - previous
            end
        end
    end
    if math.abs(largest) <= config().BOOM_HEIGHT_EPSILON_M then return M.DIRECTIONS.NEUTRAL end
    return largest > 0 and M.DIRECTIONS.UP or M.DIRECTIONS.DOWN
end

-- Signs of the commanded tool movements of an arm, or nil when nothing is commanded.
local function getToolCommand(object)
    local command
    for index, tool in ipairs(object.spec_cylindered ~= nil and object.spec_cylindered.movingTools or {}) do
        local move = number(tool.move, 0)
        if math.abs(move) > 0.05 then
            command = command or {}
            command[index] = move > 0 and 1 or -1
        end
    end
    return command
end

local function isSameCommand(first, second)
    if first == nil or second == nil then return false end
    for index, sign in pairs(first) do
        if second[index] ~= sign then return false end
    end
    for index in pairs(second) do
        if first[index] == nil then return false end
    end
    return true
end

local function getMassKg(massTonnes)
    return number(massTonnes, 0, 0) * 1000
end

local function addLiftConsumer(context, row, parent, jointDesc)
    local C, pump, vehicle = config(), context.pump, context.vehicle
    if jointDesc == nil then return end
    local consumer = newConsumer(row.name, M.FUNCTIONS.LIFT, getJointDirection(context.cache, jointDesc))
    local capacityKg, capacitySource
    if parent == vehicle then
        local front = isFrontJoint(vehicle, jointDesc)
        consumer.carrier = front and "front" or "rear"
        consumer.isFrontLoad = front
        capacityKg = front and pump.frontLift or pump.rearLift
        capacitySource = front and pump.sources.frontLift or pump.sources.rearLift
    else
        capacityKg, capacitySource = resolve(parent, "liftCapacityKg",
            getOwnMassKg(parent) * C.LIFT_CAPACITY_PER_MASS.IMPLEMENT)
    end
    local loadKg = getMassKg(row.supportWheelCount == 0 and row.mass or number(row.mass, 0) / 2)
    applyLoadPressure(consumer, pump, loadKg, capacityKg)
    consumer.capacitySource = capacitySource
    -- The carrier's lifting cylinders: volume from its capacity, time from the joint.
    local moveSeconds = jointDesc.moveTime ~= nil and number(jointDesc.moveTime, 0, 0) / 1000 or nil
    consumer.demand = strokeFlow(capacityKg / 1000 * C.HITCH_CYLINDER_LITERS_PER_TONNE, moveSeconds)
    applyLoweringFlow(consumer, C.LOWERING_FLOW_SHARE.LIFT)
    consumer.flowSource = "estimate"
    consumer.isActive = jointDesc.isMoving == true
    table.insert(context.consumers, consumer)
end

local function addImplementStrokeConsumer(context, row, object, functionId, animationSeconds, isActive)
    local C, pump = config(), context.pump
    local consumer = newConsumer(row.name, functionId, M.DIRECTIONS.NEUTRAL)
    consumer.isActive = isActive == true
    local ratio = C.FUNCTION_PRESSURE_RATIO[functionId] or C.FUNCTION_PRESSURE_RATIO.neutral
    consumer.required = pump.relief * ratio
    local massTonnes = number(row.mass, 0, 0)
    consumer.demand, consumer.flowSource = resolve(object, "strokeFlowLpm",
        strokeFlow(massTonnes * C.IMPLEMENT_CYLINDER_LITERS_PER_TONNE, animationSeconds))
    table.insert(context.consumers, consumer)
end

local function addCylinderConsumer(context, row, object, parent)
    local C, pump, vehicle = config(), context.pump, context.vehicle
    local cache = context.cache
    local direction = getToolDirection(cache, object)
    -- An overloaded arm stands still, so its height no longer tells the direction:
    -- the same held command keeps it lifting against the relief.
    local command = getToolCommand(object)
    if direction == M.DIRECTIONS.NEUTRAL and isSameCommand((cache.stalledCommands or {})[object], command) then
        direction = M.DIRECTIONS.UP
    end
    local consumer = newConsumer(row.name, M.FUNCTIONS.CYLINDERS, direction)
    consumer.object, consumer.command = object, command
    -- The own boom and an arm mounted on the machine (front loader) load the steered axle.
    consumer.isFrontLoad = row.isHead == true or parent == vehicle
    local loadKg, capacityKg
    if row.isHead then
        -- Own boom: payload and attached tools, never the machine's chassis.
        loadKg = getMassKg(ADS_VehicleState.getWorkEquipmentLoadMass(vehicle))
        capacityKg, consumer.capacitySource = pump.boomLift, pump.sources.boomLift
        consumer.demand, consumer.flowSource = pump.boomFlow, pump.sources.boomFlow
    else
        -- Implement arm (front loader, crane): its own mass and everything it holds.
        loadKg = getMassKg(ADS_VehicleState.getHitchLoadMass(object))
        capacityKg, consumer.capacitySource = resolve(object, "liftCapacityKg",
            getOwnMassKg(object) * C.LIFT_CAPACITY_PER_MASS.IMPLEMENT)
        consumer.demand, consumer.flowSource = resolve(object, "strokeFlowLpm",
            strokeFlow(loadKg / 1000 * C.IMPLEMENT_CYLINDER_LITERS_PER_TONNE, nil))
    end
    applyLoadPressure(consumer, pump, loadKg, capacityKg)
    applyLoweringFlow(consumer, C.LOWERING_FLOW_SHARE.CYLINDERS)
    consumer.isActive = consumer.direction ~= M.DIRECTIONS.NEUTRAL
    table.insert(context.consumers, consumer)
end

local function addStrokeConsumers(context, index, row)
    local spec = context.spec
    local object = (spec.implementObjects or {})[index]
    if object == nil then return end
    local source = row.workSource
    if source == "hitch" or source == "jointControl" then
        addLiftConsumer(context, row, (spec.implementParents or {})[index],
            (spec.implementJointDescs or {})[index])
    elseif source == "fold" then
        local fold = object.spec_foldable
        local part = fold ~= nil and (fold.foldingParts or {})[1] or nil
        addImplementStrokeConsumer(context, row, object, M.FUNCTIONS.FOLD,
            getAnimationSeconds(object, part ~= nil and part.animationName or nil),
            fold ~= nil and number(fold.foldMoveDirection, 0) ~= 0)
    elseif source == "plowRotation" then
        local part = object.spec_plow ~= nil and object.spec_plow.rotationPart or nil
        local turning = part ~= nil and part.turnAnimation ~= nil and object.getIsAnimationPlaying ~= nil
            and object:getIsAnimationPlaying(part.turnAnimation) == true
        addImplementStrokeConsumer(context, row, object, M.FUNCTIONS.TURNOVER,
            getAnimationSeconds(object, part ~= nil and part.turnAnimation or nil), turning)
    elseif source == "cylinders" then
        addCylinderConsumer(context, row, object, (spec.implementParents or {})[index])
    end
end

-- Motors only run with declared data; an unknown implement draws nothing.
local function addMotorConsumer(context, row, object)
    if object.getIsTurnedOn == nil or not object:getIsTurnedOn() then return end
    local flow, source = M.getDataValue(object, "motorFlowLpm")
    if flow == nil then return end
    local consumer = newConsumer(row.name, M.FUNCTIONS.MOTOR, M.DIRECTIONS.NEUTRAL)
    local pressure = M.getDataValue(object, "motorPressureBar")
    consumer.required = math.min(pressure or context.pump.relief * config().FUNCTION_PRESSURE_RATIO.motor,
        context.pump.relief)
    consumer.demand, consumer.flowSource = flow, source
    consumer.isActive, consumer.object = true, object
    table.insert(context.consumers, consumer)
end

-- ----------------------------------------------------------
--                    ANIMATED FUNCTIONS
-- ----------------------------------------------------------

local function addAnimation(map, name, kind)
    if type(name) == "string" and name ~= "" and map[name] == nil then map[name] = kind end
end

-- Hydraulic animations of an object by name -> kind, read once from its specs.
function M.getHydraulicAnimations(object)
    if object == nil then return {} end
    if object.adsHydraulicAnimations ~= nil then return object.adsHydraulicAnimations end
    local map = {}
    for _, tipSide in ipairs(object.spec_trailer ~= nil and object.spec_trailer.tipSides or {}) do
        addAnimation(map, tipSide.animation ~= nil and tipSide.animation.name or nil, "tipping")
        addAnimation(map, tipSide.doorAnimation ~= nil and tipSide.doorAnimation.name or nil, "door")
    end
    if object.spec_hookLiftTrailer ~= nil then
        addAnimation(map, object.spec_hookLiftTrailer.unloadingAnimation, "tipping")
    end
    for _, cover in ipairs(object.spec_cover ~= nil and object.spec_cover.covers or {}) do
        addAnimation(map, cover.openAnimation, "cover")
        addAnimation(map, cover.closeAnimation, "cover")
    end
    for _, marker in ipairs(object.spec_ridgeMarker ~= nil and object.spec_ridgeMarker.ridgeMarkers or {}) do
        addAnimation(map, marker.animName, "marker")
    end
    if object.spec_pickup ~= nil then addAnimation(map, object.spec_pickup.animationName, "pickup") end
    if object.spec_pipe ~= nil and object.spec_pipe.animation ~= nil then
        addAnimation(map, object.spec_pipe.animation.name, "pipe")
    end
    for _, name in pairs(object.spec_baleLoader ~= nil and object.spec_baleLoader.animations or {}) do
        addAnimation(map, name, "baleLoader")
    end
    if object.spec_liftableAxle ~= nil then addAnimation(map, object.spec_liftableAxle.animationName, "liftAxle") end
    object.adsHydraulicAnimations = map
    return map
end

-- Flow function (tipping / auxiliary) of an animation, nil when it is not hydraulic.
function M.getAnimationFunction(object, animationName)
    local kind = M.getHydraulicAnimations(object)[animationName]
    if kind == nil then return nil end
    return kind == "tipping" and M.FUNCTIONS.TIPPING or M.FUNCTIONS.AUXILIARY
end

local function getFillRatio(object)
    local ratio = 0
    local units = object.spec_fillUnit ~= nil and object.spec_fillUnit.fillUnits or {}
    if object.getFillUnitFillLevel == nil or object.getFillUnitCapacity == nil then return 0 end
    for index = 1, #units do
        local capacity = number(object:getFillUnitCapacity(index), 0, 0)
        if capacity > 0 then
            ratio = math.max(ratio, number(object:getFillUnitFillLevel(index), 0, 0) / capacity)
        end
    end
    return number(ratio, 0, 0, 1)
end

-- Load share 0..1 of a tipping body: its fill, or the carried container of a hook lift.
local function getTippingLoadRatio(object)
    if object.spec_hookLiftTrailer ~= nil then
        local total = object.getTotalMass ~= nil and number(object:getTotalMass(), 0, 0) or 0
        local own = getOwnMassKg(object) / 1000
        local capacity = own * config().LIFT_CAPACITY_PER_MASS.IMPLEMENT
        return capacity > 0 and number((total - own) / capacity, 0, 0, 1) or 0
    end
    return getFillRatio(object)
end

local function isAnimationPlaying(object, name)
    return object.getIsAnimationPlaying ~= nil and object:getIsAnimationPlaying(name) == true
end

local function addAnimationConsumer(context, row, object, name, kind)
    local C, pump = config(), context.pump
    local isPlaying = isAnimationPlaying(object, name)
    local speed = object.getAnimationSpeed ~= nil and number(object:getAnimationSpeed(name), 1) or 1
    local seconds = getAnimationSeconds(object, name)
    if seconds ~= nil then seconds = seconds / math.max(math.abs(speed), 0.01) end
    local massTonnes = (object.getTotalMass ~= nil and number(object:getTotalMass(), 0, 0)) or number(row.mass, 0, 0)
    local consumer
    if kind == "tipping" then
        local A = C.ANIMATED.TIPPING
        local direction = isPlaying and speed < 0 and M.DIRECTIONS.DOWN or M.DIRECTIONS.UP
        consumer = newConsumer(row.name, M.FUNCTIONS.TIPPING, direction)
        local ratio = A.EMPTY_PRESSURE_RATIO + (A.FULL_PRESSURE_RATIO - A.EMPTY_PRESSURE_RATIO) * getTippingLoadRatio(object)
        consumer.loadPressure = pump.relief * ratio
        consumer.required = direction == M.DIRECTIONS.DOWN and math.min(C.LOWERING_PRESSURE_BAR, pump.relief)
            or consumer.loadPressure
        consumer.demand, consumer.flowSource = resolve(object, "strokeFlowLpm",
            strokeFlow(massTonnes * A.LITERS_PER_TONNE, seconds))
        -- A single-acting tipping cylinder lowers under the body's weight.
        applyLoweringFlow(consumer, C.LOWERING_FLOW_SHARE.LIFT)
    else
        local A = C.ANIMATED.AUXILIARY[kind] or C.ANIMATED.AUXILIARY.cover
        consumer = newConsumer(row.name, M.FUNCTIONS.AUXILIARY, M.DIRECTIONS.NEUTRAL)
        consumer.required = pump.relief * A.PRESSURE_RATIO
        consumer.demand, consumer.flowSource = strokeFlow(getOwnMassKg(object) / 1000 * A.LITERS_PER_TONNE, seconds),
            "estimate"
    end
    consumer.animation, consumer.isActive = name, isPlaying
    table.insert(context.consumers, consumer)
end

local function addAnimationConsumers(context, row, object)
    local idleTipping, isTipping = nil, false
    for name, kind in pairs(M.getHydraulicAnimations(object)) do
        if isAnimationPlaying(object, name) then
            addAnimationConsumer(context, row, object, name, kind)
            isTipping = isTipping or kind == "tipping"
        elseif kind == "tipping" and (idleTipping == nil or name < idleTipping) then
            idleTipping = name
        end
    end
    -- A closed tipping body still sets the speed its next command starts at.
    if idleTipping ~= nil and not isTipping then
        addAnimationConsumer(context, row, object, idleTipping, "tipping")
    end
end

-- Steering resistance: base pressure at the designed front axle load, more with
-- extra front load, at standstill and for an articulated frame.
function M.getSteeringPressure(vehicle, consumers, speedKph)
    local C = config().STEERING
    local designKg = math.max(getOwnMassKg(vehicle) * C.FRONT_AXLE_SHARE, 1)
    local extraKg = 0
    for _, consumer in ipairs(consumers or {}) do
        if consumer.isFrontLoad then extraKg = extraKg + number(consumer.loadKg, 0, 0) end
    end
    local standstill = number(1 - number(speedKph, 0, 0) / math.max(C.FULL_SPEED_KPH, 0.1), 0, 0, 1)
    local speedFactor = 1 + (C.STANDSTILL_FACTOR - 1) * standstill
    local frameFactor = vehicle.spec_articulatedAxis ~= nil and C.ARTICULATED_FACTOR or 1
    return C.BASE_PRESSURE_BAR * (designKg + extraKg) / designKg * speedFactor * frameFactor
end

-- The steering rate the driver asked for since the last update (axis units / s).
local function takeSteeringRate(spec)
    local steer = spec.hydraulicSteering
    if steer == nil or number(steer.time, 0) <= 0 then return 0 end
    local rate = math.min(steer.wanted / steer.time, config().STEERING.FULL_RATE)
    steer.wanted, steer.time = 0, 0
    return rate
end

local function addSteeringConsumer(context)
    local C, pump, vehicle = config().STEERING, context.pump, context.vehicle
    local rate = number(context.steeringRate, 0, 0, C.FULL_RATE)
    local speed = vehicle.getLastSpeed ~= nil and number(vehicle:getLastSpeed(), 0, 0) or 0
    local pressure = M.getSteeringPressure(vehicle, context.consumers, speed)
    local relief = math.min(C.RELIEF_BAR, pump.relief)
    context.steering = {fullFlow = pump.steeringFlow, pressure = pressure, relief = relief, rate = rate}
    if pump.separateSteeringPump == true or rate <= C.RATE_DEADZONE then return end
    local consumer = newConsumer(vehicle.getName ~= nil and vehicle:getName() or "",
        M.FUNCTIONS.STEERING, M.DIRECTIONS.NEUTRAL)
    consumer.required = math.min(pressure, relief)
    -- Above the steering relief the metered oil spills instead of turning the wheels.
    consumer.isSpilling = pressure >= relief
    consumer.demand = pump.steeringFlow * rate / C.FULL_RATE
    consumer.isPriority, consumer.isActive = true, true
    context.steering.consumer = consumer
    table.insert(context.consumers, consumer)
end

-- Steering speed limit (axis units / s) after the circuit solution, nil = free.
local function getSteeringLimit(steering, isRunning)
    local C = config().STEERING
    if not isRunning then return C.FULL_RATE * C.MANUAL_RATE_RATIO, "manual" end
    local consumer = steering ~= nil and steering.consumer or nil
    if consumer == nil then return nil, "free" end
    if consumer.isSpilling then return C.FULL_RATE * C.STALL_RATE_RATIO, "stalled" end
    if consumer.demand <= 0 or consumer.delivered >= consumer.demand * 0.98 then return nil, "free" end
    local rate = steering.rate * consumer.delivered / consumer.demand
    return math.max(rate, C.FULL_RATE * C.MANUAL_RATE_RATIO), "limited"
end

function M.collectConsumers(context)
    for index, row in ipairs(context.spec.implements or {}) do
        -- The chain is refreshed every 500 ms; a detached implement can be gone already.
        local object = (context.spec.implementObjects or {})[index]
        if object ~= nil and object.isDeleted ~= true then
            if row.workSource ~= nil and row.isStrokeSuppressed ~= true then
                addStrokeConsumers(context, index, row)
            elseif row.workSource ~= nil then
                -- The stroke guard drops a stroke that never ends; a hitch held
                -- against the relief stays a stalled lift instead of lifting freely.
                local count = #context.consumers
                addStrokeConsumers(context, index, row)
                local consumer = context.consumers[count + 1]
                if consumer ~= nil and not (consumer.direction == M.DIRECTIONS.UP
                    and consumer.required >= context.pump.relief) then
                    context.consumers[count + 1] = nil
                end
            end
            addMotorConsumer(context, row, object)
            addAnimationConsumers(context, row, object)
        end
    end
    addSteeringConsumer(context)
    return context.consumers
end

-- ==========================================================
--                       CIRCUIT SOLUTION
-- ==========================================================

-- Speed ratio per function if it moved together with the functions moving now:
-- the flow left after the priority steering over the combined demand. A
-- function that is idle asks for its largest actuator, so a command starts at
-- the speed it will get. A stalled moving stroke only creeps.
local function computeFlowRatios(consumers, remaining)
    local C = config().FLOW_SPEED
    local activeByFunction, largest, stalled, activeTotal = {}, {}, {}, 0
    for _, consumer in ipairs(consumers) do
        if not consumer.isPriority then
            local id = consumer.functionId
            largest[id] = math.max(largest[id] or 0, consumer.potentialDemand or consumer.demand)
            if consumer.isActive ~= false then
                activeByFunction[id] = (activeByFunction[id] or 0) + consumer.demand
                activeTotal = activeTotal + consumer.demand
            end
            if consumer.isStalled and consumer.isActive ~= false then stalled[id] = true end
        end
    end
    local ratios = {}
    for id, peak in pairs(largest) do
        local own = activeByFunction[id] or peak
        local total = activeTotal - (activeByFunction[id] or 0) + own
        local ratio = total > 0 and math.min(remaining / total, 1) or 1
        if stalled[id] then
            ratio = 0
        elseif id ~= M.FUNCTIONS.MOTOR then
            ratio = math.max(ratio, C.MIN_RATIO)
        end
        ratios[id] = ratio
    end
    return ratios
end

-- Pure calculation: pump data, consumers and operating point in, state out.
-- operating = {rpm, oilTemperature, pumpWear}
function M.solve(pump, consumers, operating)
    local C = config()
    local viscosityRatio = M.getViscosityRatio(operating.oilTemperature)
    local rpmRatio = number(number(operating.rpm, 0, 0) / number(pump.ratedRpm, 1, 1), 0, 0, C.MAX_RPM_RATIO)
    local relief = number(pump.relief, 200, 1)
    local state = {pumpType = pump.type, rpmRatio = rpmRatio, viscosityRatio = viscosityRatio,
        oilTemperature = operating.oilTemperature, pumpWear = number(operating.pumpWear, 0, 0, 1),
        relief = relief, consumers = consumers, demandFlow = 0, deliveredFlow = 0,
        reliefFlow = 0, isReliefOpen = false, usefulPowerKw = 0, throttleHeatKw = 0, reliefHeatKw = 0}

    -- Only the functions that move load the circuit; the others keep their
    -- potentialDemand for the speed ratios and the debug lines.
    local working = {}
    local highestRequired, demand = 0, 0
    for _, consumer in ipairs(consumers) do
        if consumer.isActive == false then
            consumer.potentialDemand, consumer.demand = consumer.demand, 0
            consumer.delivered, consumer.isStalled = 0, false
        else
            working[#working + 1] = consumer
            consumer.isStalled = consumer.required >= relief
            if consumer.isStalled then state.isReliefOpen = true end
            highestRequired = math.max(highestRequired, math.min(consumer.required, relief))
            demand = demand + consumer.demand
        end
    end
    state.demandFlow = demand

    local estimatedPressure = demand > 0 and highestRequired or C.STANDBY_PRESSURE_BAR
    state.oilLevel = number(operating.oilLevel, 1, 0, 1)
    state.oilQuality = number(operating.oilQuality, 1, 0, 1)
    state.filterClogging = number(operating.filterClogging, 0, 0, 1)
    state.leakageFactor = M.getOilLeakageFactor(state.oilQuality)
    state.volumetricEfficiency = M.getVolumetricEfficiency(estimatedPressure / relief,
        viscosityRatio, state.pumpWear, state.leakageFactor)
    state.coldFill = M.getSuctionFill(viscosityRatio, rpmRatio)
    state.airFill, state.filterFill, state.aeration = M.getOilSupplyFill(state.oilLevel, state.filterClogging,
        viscosityRatio, rpmRatio)
    state.suctionFill = math.max(state.coldFill * state.airFill * state.filterFill, C.OIL.MIN_TOTAL_FILL)
    local available = pump.maxFlow * rpmRatio * state.volumetricEfficiency * state.suctionFill
    state.availableFlow = available

    -- Priority steering first, then the rest shared in proportion to demand.
    local remaining, sharedDemand = available, 0
    for _, consumer in ipairs(working) do
        if consumer.isPriority and not consumer.isStalled then
            consumer.delivered = math.min(consumer.demand, remaining)
            remaining = remaining - consumer.delivered
        elseif not consumer.isStalled then
            sharedDemand = sharedDemand + consumer.demand
        end
    end
    local share = sharedDemand > 0 and math.min(remaining / sharedDemand, 1) or 0
    for _, consumer in ipairs(working) do
        if consumer.isStalled then
            consumer.delivered = 0
        elseif not consumer.isPriority then
            consumer.delivered = consumer.demand * share
        end
        state.deliveredFlow = state.deliveredFlow + consumer.delivered
        local usefulPressure = (consumer.direction == M.DIRECTIONS.DOWN or consumer.isSpilling) and 0
            or consumer.required
        if consumer.isSpilling then
            state.reliefHeatKw = state.reliefHeatKw + kilowatts(consumer.required, consumer.delivered)
        end
        state.usefulPowerKw = state.usefulPowerKw + kilowatts(usefulPressure, consumer.delivered)
        if consumer.direction == M.DIRECTIONS.DOWN then
            state.throttleHeatKw = state.throttleHeatKw
                + kilowatts(consumer.loadPressure, consumer.returnFlow or consumer.delivered)
        end
    end
    state.flowRatios = computeFlowRatios(consumers, remaining)
    -- Cold warning: thick oil starves a function that is in use right now.
    state.isColdLimited = false
    if state.coldFill < C.OIL.COLD.WARNING_FILL then
        for _, consumer in ipairs(working) do
            if not consumer.isPriority and consumer.delivered < consumer.demand * 0.98 then
                state.isColdLimited = true
                break
            end
        end
    end
    state.saturation = available > 0 and demand / available or (demand > 0 and math.huge or 0)

    local pumpFlow, pressure
    if pump.type == M.PUMP_TYPES.LOAD_SENSING then
        -- Delivers what is used; cut-off at relief keeps a stall nearly flowless.
        pumpFlow = state.deliveredFlow
        local lineLoss = C.LINE_LOSS_BAR_AT_MAX_FLOW * pumpFlow / math.max(pump.maxFlow, 1) * math.sqrt(viscosityRatio)
        if #working == 0 then
            pressure = C.STANDBY_PRESSURE_BAR
        else
            pressure = math.min(highestRequired + C.LOAD_SENSING_MARGIN_BAR + lineLoss, relief)
        end
        if state.isReliefOpen then pressure = relief end
    else
        -- Fixed displacement: the whole flow passes at the working pressure.
        pumpFlow = available
        local lineLoss = C.LINE_LOSS_BAR_AT_MAX_FLOW * pumpFlow / math.max(pump.maxFlow, 1) * math.sqrt(viscosityRatio)
        if #working == 0 then
            pressure = C.OPEN_CENTER_CIRCULATION_BAR + lineLoss
        else
            -- The open spool still drops pressure on the way to the cylinder.
            pressure = math.min(highestRequired + C.VALVE_PRESSURE_DROP_BAR + lineLoss, relief)
        end
        if state.isReliefOpen then
            pressure = relief
            state.reliefFlow = math.max(available - state.deliveredFlow, 0)
            state.reliefHeatKw = state.reliefHeatKw + kilowatts(relief, state.reliefFlow)
        end
    end
    state.pumpFlow, state.pressure = pumpFlow, pressure
    state.hydraulicPowerKw = kilowatts(pressure, pumpFlow)
    -- Leakage follows the displaced flow at the working pressure: all of it for a
    -- gear pump, the delivery for a load-sensing pump, which still displaces a
    -- minimum share at cut-off to hold the pressure.
    local leakage = 1 - M.getVolumetricEfficiency(pressure / relief, viscosityRatio, state.pumpWear,
        state.leakageFactor)
    local displaced = math.max(pumpFlow, number(pump.maxFlow, 0, 0) * rpmRatio * C.VOLUMETRIC.MIN_DISPLACEMENT_SHARE)
    state.leakageHeatKw = kilowatts(pressure, displaced * leakage)
    -- Air drawn in with a low level foams the oil; compressing it turns pump work into heat.
    state.leakageHeatKw = state.leakageHeatKw + state.hydraulicPowerKw * C.OIL.AERATION.HEAT_FACTOR * state.aeration
    local shaftPowerKw = state.hydraulicPowerKw + state.leakageHeatKw
    state.inputPowerKw = shaftPowerKw / C.MECHANICAL_EFFICIENCY
    state.mechanicalHeatKw = state.inputPowerKw - shaftPowerKw
    state.valveHeatKw = state.reliefHeatKw + state.throttleHeatKw
    state.heatPowerKw = math.max(state.hydraulicPowerKw - state.usefulPowerKw, 0) + state.throttleHeatKw
        + state.leakageHeatKw + state.mechanicalHeatKw
    state.pumpLossHeatKw = math.max(state.heatPowerKw - state.valveHeatKw, 0)
    return state
end

-- ==========================================================
--                          UPDATE
-- ==========================================================

function M.isAvailable(vehicle)
    return ADS_Config.HYDRAULICS.SIMULATION.ENABLED == true
        and vehicle ~= nil and vehicle.isServer == true
        and AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") == true
        and ADS_Components.hasComponent(vehicle, "mainHydraulicPump")
end

local function getCache(spec)
    spec.hydraulicSimCache = spec.hydraulicSimCache
        or {jointAlpha = {}, toolHeight = {}, stalledCommands = {}, reliefSeconds = 0}
    return spec.hydraulicSimCache
end

-- ----------------------------------------------------------
--                   SPEED FROM FLOW (SYNCED)
-- ----------------------------------------------------------

local function getStepCount()
    return math.min(math.max(math.floor(number(config().FLOW_SPEED.STEPS, 20, 1)), 1), 2 ^ FLOW_STEP_BITS - 1)
end

-- Server: stores the quantized ratios and, when they changed, sends them with
-- the vehicle state group. nil means unrestricted.
local function setFlowSteps(vehicle, spec, ratios, isColdLimited)
    local count = getStepCount()
    local steps, changed = {}, (spec.hydraulicColdLimited == true) ~= (isColdLimited == true)
    spec.hydraulicColdLimited = isColdLimited == true
    local previous = spec.hydraulicFlowSteps
    for index, id in ipairs(FLOW_FUNCTIONS) do
        local ratio = ratios ~= nil and ratios[id] or 1
        steps[index] = math.min(math.max(math.floor(number(ratio, 1, 0, 1) * count + 0.5), 0), count)
        if previous == nil then
            changed = changed or steps[index] ~= count
        elseif previous[index] ~= steps[index] then
            changed = true
        end
    end
    if not changed then return end
    spec.hydraulicFlowSteps = steps
    if spec.adsDirtyFlag_vehicleState ~= nil then vehicle:raiseDirtyFlags(spec.adsDirtyFlag_vehicleState) end
end

-- Speed ratio 0..1 of a function (lift, fold, plowRotation, cylinders, motor)
-- of the vehicle's pump; clients read the synchronized value.
function M.getFlowRatio(vehicle, functionId)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local steps = spec ~= nil and spec.hydraulicFlowSteps or nil
    if steps == nil then return 1 end
    for index, id in ipairs(FLOW_FUNCTIONS) do
        if id == functionId then return number(steps[index], getStepCount(), 0) / getStepCount() end
    end
    return 1
end

-- Same layout in the full and the update stream: one value per function, then
-- the cold oil flag.
function M.writeFlowSteps(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local steps, count = spec.hydraulicFlowSteps, getStepCount()
    for index = 1, #FLOW_FUNCTIONS do
        streamWriteUIntN(streamId, steps ~= nil and number(steps[index], count, 0, count) or count, FLOW_STEP_BITS)
    end
    streamWriteBool(streamId, spec.hydraulicColdLimited == true)
end

function M.readFlowSteps(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local steps = {}
    for index = 1, #FLOW_FUNCTIONS do steps[index] = streamReadUIntN(streamId, FLOW_STEP_BITS) end
    spec.hydraulicFlowSteps = steps
    spec.hydraulicColdLimited = streamReadBool(streamId)
end

-- True while thick oil starves a function in use (suction fill below
-- COLD.WARNING_FILL); clients read the synchronized flag.
function M.getIsColdLimited(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    return spec ~= nil and spec.hydraulicColdLimited == true
end

-- Maximum working speed factor of a motor implement for its flow ratio.
function M.getMotorSpeedFactor(ratio)
    local C = config().FLOW_SPEED
    ratio = number(ratio, 1, 0, 1)
    if ratio >= C.MOTOR_FULL_RATIO then return 1 end
    if ratio <= C.MOTOR_STOP_RATIO then return C.MOTOR_MIN_SPEED_FACTOR end
    local t = (ratio - C.MOTOR_STOP_RATIO) / (C.MOTOR_FULL_RATIO - C.MOTOR_STOP_RATIO)
    return C.MOTOR_MIN_SPEED_FACTOR + (1 - C.MOTOR_MIN_SPEED_FACTOR) * t
end

-- Lowers the working speed limit set by an implement whose hydraulic motor is
-- short of flow; the other implements' limits stay as they are. Server only.
function M.limitWorkingSpeed(vehicle, speedLimit)
    local state = M.getState(vehicle)
    if state == nil or state.flowRatios == nil or state.flowRatios[M.FUNCTIONS.MOTOR] == nil then
        return speedLimit
    end
    local factor = M.getMotorSpeedFactor(state.flowRatios[M.FUNCTIONS.MOTOR])
    if factor >= 1 then return speedLimit end
    for _, consumer in ipairs(state.consumers) do
        local object = consumer.object
        if consumer.functionId == M.FUNCTIONS.MOTOR and object ~= nil and object.isDeleted ~= true
            and object.getSpeedLimit ~= nil then
            local objectLimit = object:getSpeedLimit(true)
            if type(objectLimit) == "number" and objectLimit < math.huge then
                speedLimit = math.min(speedLimit, objectLimit * factor)
            end
        end
    end
    return speedLimit
end

-- Steering axis the wheels follow: the driver's axis, moved toward at no more
-- than the speed the steering oil allows. Records the asked rate for the next
-- circuit update. Server physics update, every frame: the wheel angle is set
-- from this axis each frame, so the limit has to act there; the work is a few
-- arithmetic operations. AI drivers keep their native steering.
function M.filterSteeringInput(vehicle, axisSide, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    local seconds = number(dt, 0, 0) / 1000
    if spec == nil or seconds <= 0 then return axisSide end
    local steer = spec.hydraulicSteering
    if steer == nil then
        steer = {wanted = 0, time = 0}
        spec.hydraulicSteering = steer
    end
    local C = config().STEERING
    local previous = number(steer.axis, axisSide, -1, 1)
    local gap = axisSide - previous
    local isAiActive = vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true
    local isFree = steer.maxRate == nil or isAiActive
    -- Free wheels count the travel made; held-back wheels still ask to close the
    -- gap at up to the full rate every frame.
    local asked = isFree and math.abs(gap) or math.min(math.abs(gap), C.FULL_RATE * seconds)
    steer.wanted = number(steer.wanted, 0, 0) + asked
    steer.time = number(steer.time, 0, 0) + seconds
    if isFree then
        steer.axis = axisSide
    else
        local step = steer.maxRate * seconds
        steer.axis = previous + math.min(math.max(gap, -step), step)
    end
    return steer.axis
end

-- Localization key of the flow warning to show the driver, or nil. Motor
-- implements (seeders) warn because their working speed is limited; thick cold
-- oil warns because raising the engine speed does not help. Slow strokes alone
-- are visible and need no message. Uses the synchronized values, so it works
-- on every client.
function M.getFlowWarning(vehicle)
    local C = config().FLOW_SPEED
    local motorRatio = M.getFlowRatio(vehicle, M.FUNCTIONS.MOTOR)
    if motorRatio <= C.MOTOR_STOP_RATIO then return "ads_spec_hydraulic_flow_critical" end
    if M.getIsColdLimited(vehicle) then return "ads_spec_hydraulic_oil_cold" end
    if motorRatio < C.MOTOR_FULL_RATIO then return "ads_spec_hydraulic_flow_low_motor" end
    return nil
end

function M.update(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return end
    if not M.isAvailable(vehicle) then
        spec.hydraulicState = nil
        if spec.hydraulicSteering ~= nil then
            spec.hydraulicSteering.maxRate, spec.hydraulicSteering.wanted, spec.hydraulicSteering.time = nil, 0, 0
        end
        setFlowSteps(vehicle, spec, nil, false)
        return
    end
    local cache = getCache(spec)
    cache.nextJointAlpha, cache.nextToolHeight, cache.nextStalledCommands = {}, {}, {}
    local pump = M.resolvePump(vehicle)
    local isRunning = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
    local context = {vehicle = vehicle, spec = spec, pump = pump, cache = cache, consumers = {},
        steeringRate = takeSteeringRate(spec)}
    if isRunning then M.collectConsumers(context) end

    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local rpm = isRunning and motor ~= nil and motor.getLastModulatedMotorRpm ~= nil
        and motor:getLastModulatedMotorRpm() or 0
    local oilLevel, oilQuality, filterClogging = getOilCondition(spec)
    local state = M.solve(pump, context.consumers, {rpm = rpm,
        oilTemperature = number(spec.transmissionTemperature, 20, -100, 250),
        pumpWear = getPumpWear(vehicle), oilLevel = oilLevel, oilQuality = oilQuality,
        filterClogging = filterClogging})
    state.pump, state.isRunning = pump, isRunning
    -- A stopped engine leaves the speed alone: no consumer exists to compare.
    setFlowSteps(vehicle, spec, isRunning and state.flowRatios or nil,
        isRunning and state.isColdLimited == true)

    state.steering = context.steering or {fullFlow = pump.steeringFlow, rate = 0}
    state.steering.maxRate, state.steering.mode = getSteeringLimit(context.steering, isRunning)
    spec.hydraulicSteering = spec.hydraulicSteering or {wanted = 0, time = 0}
    spec.hydraulicSteering.maxRate = state.steering.maxRate

    cache.reliefSeconds = state.isReliefOpen and cache.reliefSeconds + number(dt, 0, 0) / 1000 or 0
    state.reliefSeconds = cache.reliefSeconds
    for _, consumer in ipairs(state.consumers) do
        if consumer.functionId == M.FUNCTIONS.CYLINDERS and consumer.isStalled and consumer.command ~= nil then
            cache.nextStalledCommands[consumer.object] = consumer.command
        end
    end
    cache.jointAlpha, cache.toolHeight = cache.nextJointAlpha, cache.nextToolHeight
    cache.stalledCommands = cache.nextStalledCommands
    spec.hydraulicState = state
end

function M.getState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.hydraulicState or nil
end
