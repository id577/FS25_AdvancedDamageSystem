-- Hydraulic pump and consumer simulation of the machine and its implements.
-- Stage 1 is diagnostic: the result is shown in the debug panel and printed by
-- ads_hydraulicSim, and nothing here feeds wear, heat or effects yet.
--
-- Runs on the server in the 200 ms state group (ADS_VehicleState). It reuses
-- the 500 ms attachment snapshot for which functions work (workSource) and
-- reads live joint alphas and tool heights for the stroke direction.
--
-- Pump: flow = maxFlow x engine rpm / rated rpm x volumetric efficiency, the
-- efficiency falling with thin (hot) oil, pressure and pump wear. A gear pump
-- (open centre) always delivers its full flow at the working pressure and
-- spills the excess; a load-sensing pump delivers demand plus a pressure
-- margin and idles at standby. Steering takes its share first; the rest is
-- shared in proportion to demand. A load above the relief pressure stalls.
-- Pressure follows the lifted mass against the lifting capacity when lifting;
-- lowering runs at low pump pressure while the load's pressure is throttled
-- into heat. Folding, plough turnover and motors use fixed pressure shares.
--
-- Data: console override -> catalog (ADS_VehicleCatalog, also for implements)
-- -> vehicle XML (vehicle.advancedDamageSystem.hydraulics#field) -> estimate.
-- Hydraulic motors have no estimate: without data their flow is zero.
-- All state is transient, server-side, never saved or synchronized.
ADS_Hydraulic = ADS_Hydraulic or {}

local M = ADS_Hydraulic

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.PUMP_TYPES = {GEAR = "gear", LOAD_SENSING = "loadSensing"}
M.FUNCTIONS = {LIFT = "lift", FOLD = "fold", TURNOVER = "plowRotation", CYLINDERS = "cylinders",
    MOTOR = "motor", STEERING = "steering"}
M.DIRECTIONS = {UP = "up", DOWN = "down", NEUTRAL = "neutral"}
M.XML_KEY = "vehicle.advancedDamageSystem.hydraulics"

local JOINT_ALPHA_EPSILON = 0.0001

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
    local capacity = C.LIFT_CAPACITY_PER_MASS

    pump.type, sources.type = resolve(vehicle, "pumpType",
        horsepower >= C.LOAD_SENSING_MIN_HP and M.PUMP_TYPES.LOAD_SENSING or M.PUMP_TYPES.GEAR)
    pump.maxFlow, sources.maxFlow = resolve(vehicle, "pumpFlowLpm",
        number(C.FLOW_BASE_LPM + C.FLOW_PER_HP_LPM * horsepower, 0, C.FLOW_MIN_LPM, C.FLOW_MAX_LPM))
    pump.relief, sources.relief = resolve(vehicle, "reliefPressureBar", C.RELIEF_PRESSURE_BAR[pump.type])
    pump.ratedRpm, sources.ratedRpm = resolve(vehicle, "ratedRpm",
        motor ~= nil and number(motor.maxRpm, 2200, 1) or 2200)
    pump.separateSteeringPump, sources.separateSteeringPump = resolve(vehicle, "separateSteeringPump", false)
    pump.rearLift, sources.rearLift = resolve(vehicle, "rearLiftCapacityKg", massKg * capacity.REAR)
    pump.frontLift, sources.frontLift = resolve(vehicle, "frontLiftCapacityKg", massKg * capacity.FRONT)
    pump.boomLift, sources.boomLift = resolve(vehicle, "boomLiftCapacityKg", massKg * capacity.BOOM)
    pump.boomFlow, sources.boomFlow = resolve(vehicle, "strokeFlowLpm", pump.maxFlow * C.BOOM_DEMAND_SHARE)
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

-- Internal leakage grows with pressure and wear and with thin oil.
function M.getVolumetricEfficiency(pressureRatio, viscosityRatio, pumpWear)
    local C = config().VOLUMETRIC
    local leakage = (C.BASE_LEAKAGE + C.WEAR_LEAKAGE * number(pumpWear, 0, 0, 1))
        * number(pressureRatio, 0, 0, 1) / math.sqrt(number(viscosityRatio, 1, 0.01))
    return number(1 - leakage, 1, C.MIN_EFFICIENCY, 1)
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
        flowSource = "estimate", isStalled = false}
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
    consumer.flowSource = "estimate"
    table.insert(context.consumers, consumer)
end

local function addImplementStrokeConsumer(context, row, object, functionId, animationSeconds)
    local C, pump = config(), context.pump
    local consumer = newConsumer(row.name, functionId, M.DIRECTIONS.NEUTRAL)
    local ratio = C.FUNCTION_PRESSURE_RATIO[functionId] or C.FUNCTION_PRESSURE_RATIO.neutral
    consumer.required = pump.relief * ratio
    local massTonnes = number(row.mass, 0, 0)
    consumer.demand, consumer.flowSource = resolve(object, "strokeFlowLpm",
        strokeFlow(massTonnes * C.IMPLEMENT_CYLINDER_LITERS_PER_TONNE, animationSeconds))
    table.insert(context.consumers, consumer)
end

local function addCylinderConsumer(context, row, object)
    local C, pump, vehicle = config(), context.pump, context.vehicle
    local consumer = newConsumer(row.name, M.FUNCTIONS.CYLINDERS, getToolDirection(context.cache, object))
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
            getAnimationSeconds(object, part ~= nil and part.animationName or nil))
    elseif source == "plowRotation" then
        local part = object.spec_plow ~= nil and object.spec_plow.rotationPart or nil
        addImplementStrokeConsumer(context, row, object, M.FUNCTIONS.TURNOVER,
            getAnimationSeconds(object, part ~= nil and part.turnAnimation or nil))
    elseif source == "cylinders" then
        addCylinderConsumer(context, row, object)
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
    table.insert(context.consumers, consumer)
end

local function addSteeringConsumer(context)
    local C, pump = config(), context.pump
    local steerState = context.spec.chassisSteerState or {}
    if pump.separateSteeringPump == true or steerState.isMoving ~= true then return end
    local consumer = newConsumer(context.vehicle.getName ~= nil and context.vehicle:getName() or "",
        M.FUNCTIONS.STEERING, M.DIRECTIONS.NEUTRAL)
    consumer.required = pump.relief * C.STEERING.PRESSURE_RATIO
    consumer.demand = pump.maxFlow * C.STEERING.DEMAND_SHARE * number(steerState.rateFactor, 1, 0.2, 1)
    consumer.isPriority = true
    table.insert(context.consumers, consumer)
end

function M.collectConsumers(context)
    for index, row in ipairs(context.spec.implements or {}) do
        -- The chain is refreshed every 500 ms; a detached implement can be gone already.
        local object = (context.spec.implementObjects or {})[index]
        if object ~= nil and object.isDeleted ~= true then
            if row.workSource ~= nil and row.isStrokeSuppressed ~= true then
                addStrokeConsumers(context, index, row)
            end
            addMotorConsumer(context, row, object)
        end
    end
    addSteeringConsumer(context)
    return context.consumers
end

-- ==========================================================
--                       CIRCUIT SOLUTION
-- ==========================================================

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
        reliefFlow = 0, isReliefOpen = false, usefulPowerKw = 0, throttleHeatKw = 0}

    local highestRequired, demand = 0, 0
    for _, consumer in ipairs(consumers) do
        consumer.isStalled = consumer.required >= relief
        if consumer.isStalled then state.isReliefOpen = true end
        highestRequired = math.max(highestRequired, math.min(consumer.required, relief))
        demand = demand + consumer.demand
    end
    state.demandFlow = demand

    local estimatedPressure = demand > 0 and highestRequired or C.STANDBY_PRESSURE_BAR
    state.volumetricEfficiency = M.getVolumetricEfficiency(estimatedPressure / relief,
        viscosityRatio, state.pumpWear)
    local available = pump.maxFlow * rpmRatio * state.volumetricEfficiency
    state.availableFlow = available

    -- Priority steering first, then the rest shared in proportion to demand.
    local remaining, sharedDemand = available, 0
    for _, consumer in ipairs(consumers) do
        if consumer.isPriority and not consumer.isStalled then
            consumer.delivered = math.min(consumer.demand, remaining)
            remaining = remaining - consumer.delivered
        elseif not consumer.isStalled then
            sharedDemand = sharedDemand + consumer.demand
        end
    end
    local share = sharedDemand > 0 and math.min(remaining / sharedDemand, 1) or 0
    for _, consumer in ipairs(consumers) do
        if consumer.isStalled then
            consumer.delivered = 0
        elseif not consumer.isPriority then
            consumer.delivered = consumer.demand * share
        end
        state.deliveredFlow = state.deliveredFlow + consumer.delivered
        local usefulPressure = consumer.direction == M.DIRECTIONS.DOWN and 0 or consumer.required
        state.usefulPowerKw = state.usefulPowerKw + kilowatts(usefulPressure, consumer.delivered)
        if consumer.direction == M.DIRECTIONS.DOWN then
            state.throttleHeatKw = state.throttleHeatKw + kilowatts(consumer.loadPressure, consumer.delivered)
        end
    end
    state.saturation = available > 0 and demand / available or (demand > 0 and math.huge or 0)

    local pumpFlow, pressure
    if pump.type == M.PUMP_TYPES.LOAD_SENSING then
        -- Delivers what is used; cut-off at relief keeps a stall nearly flowless.
        pumpFlow = state.deliveredFlow
        local lineLoss = C.LINE_LOSS_BAR_AT_MAX_FLOW * pumpFlow / math.max(pump.maxFlow, 1) * math.sqrt(viscosityRatio)
        if #consumers == 0 then
            pressure = C.STANDBY_PRESSURE_BAR
        else
            pressure = math.min(highestRequired + C.LOAD_SENSING_MARGIN_BAR + lineLoss, relief)
        end
        if state.isReliefOpen then pressure = relief end
    else
        -- Fixed displacement: the whole flow passes at the working pressure.
        pumpFlow = available
        local lineLoss = C.LINE_LOSS_BAR_AT_MAX_FLOW * pumpFlow / math.max(pump.maxFlow, 1) * math.sqrt(viscosityRatio)
        if #consumers == 0 then
            pressure = C.OPEN_CENTER_CIRCULATION_BAR + lineLoss
        else
            pressure = math.min(highestRequired + lineLoss, relief)
        end
        if state.isReliefOpen then
            pressure = relief
            state.reliefFlow = math.max(available - state.deliveredFlow, 0)
        end
    end
    state.pumpFlow, state.pressure = pumpFlow, pressure
    state.hydraulicPowerKw = kilowatts(pressure, pumpFlow)
    state.inputPowerKw = state.hydraulicPowerKw / C.MECHANICAL_EFFICIENCY
    state.heatPowerKw = math.max(state.hydraulicPowerKw - state.usefulPowerKw, 0) + state.throttleHeatKw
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
    spec.hydraulicSimCache = spec.hydraulicSimCache or {jointAlpha = {}, toolHeight = {}, reliefSeconds = 0}
    return spec.hydraulicSimCache
end

function M.update(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return end
    if not M.isAvailable(vehicle) then
        spec.hydraulicState = nil
        return
    end
    local cache = getCache(spec)
    cache.nextJointAlpha, cache.nextToolHeight = {}, {}
    local pump = M.resolvePump(vehicle)
    local isRunning = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
    local context = {vehicle = vehicle, spec = spec, pump = pump, cache = cache, consumers = {}}
    if isRunning then M.collectConsumers(context) end

    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local rpm = isRunning and motor ~= nil and motor.getLastModulatedMotorRpm ~= nil
        and motor:getLastModulatedMotorRpm() or 0
    local state = M.solve(pump, context.consumers, {rpm = rpm,
        oilTemperature = number(spec.transmissionTemperature, 20, -100, 250),
        pumpWear = getPumpWear(vehicle)})
    state.pump, state.isRunning = pump, isRunning

    cache.reliefSeconds = state.isReliefOpen and cache.reliefSeconds + number(dt, 0, 0) / 1000 or 0
    state.reliefSeconds = cache.reliefSeconds
    cache.jointAlpha, cache.toolHeight = cache.nextJointAlpha, cache.nextToolHeight
    spec.hydraulicState = state
end

function M.getState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.hydraulicState or nil
end
