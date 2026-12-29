-- Hydraulic pump and consumer simulation of the machine and its implements.
-- The per-machine workshop switch masks the fitted auto-throttle mode without
-- changing pump data, the model profile or the workshop kit.
-- Seed drills draw continuous flow only for hydraulic fan or meter drives.
-- The combined motor rating excludes transient folding and hitch demand.
-- A working header takes steady flow only for motors fed by the combine.
-- Its own intermittent adjustment strokes share oil with the separate feeder lift.
-- The result is shown in the debug panel and printed by ads_hydraulicSim. The
-- speed of the actuators (see Speed below) and the oil heat (transmission oil
-- or the separate hydraulic oil node, see Heat and Circuit below) follow it.
--
-- Runs on the server in the 200 ms state group (ADS_VehicleState). It reuses
-- the 500 ms attachment snapshot for which functions work (workSource) and
-- reads live joint alphas and tool heights for the stroke direction.
-- Manual Machine Hydraulics Control and Variable Tip Control draw oil at
-- the speed observed on the server. ADS never cancels their commands.
-- A mounted front loader uses the tractor pump with its own piston leakage
-- and cylinder speed. Other cylinders sharing the pump keep their own loss.
-- Wear queries can select the built-in boom, a detachable arm or the rear three-point hitch.
-- Seeder oil diagnostics query only the pressure of that implement's motor.
--
-- Pump: flow = maxFlow x engine rpm / rated rpm x volumetric efficiency x
-- suction fill, the efficiency falling with thin (hot) oil, pressure and the
-- leakage of a worn or failing pump (HYDRAULIC_PUMP_LEAKAGE_EFFECT); a failing
-- pump also loses a share of its delivery at any pressure, all of it when it
-- fails (HYDRAULIC_PUMP_DELIVERY_LOSS). Thick (cold) oil cannot fill the pump chambers in time: the fill falls
-- with viscosity and more at high rpm, so cold hydraulics are slow and raising
-- the engine speed helps little; the line losses rise as well. The oil of the
-- work hydraulics (ADS_Consumables.getHydraulicOilKey: the shared UTTO or the
-- separate HVLP, whose grade scales the viscosity) counts too: a low level lets
-- the pump draw air (less flow, foaming heat), a clogged suction filter
-- starves it at high flow, aged oil leaks more inside the pump. A gear pump
-- (open centre) always delivers its full flow at the working pressure and
-- spills the excess; a load-sensing pump delivers demand plus a pressure
-- margin and idles at standby. Steering takes its share first; the rest is
-- shared in proportion to demand. A load above the relief pressure stalls.
-- An implement on its own wheels loads the hitch with its share only
-- (hitchLoadShare data or ADS_VehicleState.getHitchLoadShare).
-- Pressure follows the lifted mass against the lifting capacity when lifting;
-- lowering runs at low pump pressure while the load's pressure is throttled
-- into heat. Folding, plough turnover and motors use fixed pressure shares.
-- Animated functions: a tipping body or hook-lift unloading (pressure from
-- empty to full load, lowering under its weight) and auxiliary animations
-- (covers, doors, ridge markers, pickups, pipes, bale loaders, lifting axles)
-- draw oil while their animation plays; their speed follows the flow too.
-- Variable Tip Control can move a bed without playing its animation. Its
-- measured travel feeds the same tipping consumer while VTC controls speed.
--
-- Speed: the flow each function receives against what it asks for (delivered /
-- demanded, counting only the functions that move) sets its actuator speed:
-- hitch and boom cylinders, folding and plough turnover run at that ratio, never
-- below FLOW_SPEED.MIN_RATIO. A load above the relief pressure does not move at
-- all (ratio 0) while the same command is held; the opposite command (lowering)
-- releases it. After PROTECTION.SECONDS against the relief the control cancels
-- the command: the function stays still, the relief closes, until a new command;
-- a hitch whose raise was cancelled is lowered (PROTECTION.LOWER_HITCH). A
-- hydraulic motor implement (seeder fan) loses
-- nothing above MOTOR_FULL_RATIO and works at a reduced maximum speed below it.
-- The ratios are server-calculated and synchronized in steps (getFlowRatio).
--
-- Steering: a hydrostatic metering unit needs flow in proportion to how fast
-- the driver steers and pressure in proportion to how hard the wheels turn
-- (front axle load against its rating, standstill, articulation; a front
-- ballast weight adds to it, a raised rear implement relieves it). It is served first; when its
-- flow is short the wheels follow the input at the speed the oil allows, not
-- below a hand-pumped minimum; a load above the steering relief spills over
-- it and the wheels barely move; with the engine off steering is manual.
-- A machine without power steering (powerSteering = false; old machines by
-- year without data) takes no steering oil: the driver's effort through the
-- steering box sets the wheel speed from the same axle load, engine or not.
-- Skid steers and other machines steered through the drive take no steering
-- flow from the work pump and keep their native steering input.
-- The input is limited on the server in the physics update (filterSteeringInput).
--
-- Heat: the snapshot carries fractions of the machine's own cooler budget:
-- pump duty and internal losses, pressurized oil returned without doing work,
-- and gravity-driven lowering. Pressure and load are cubed; a closed check
-- valve or a destroked pump is not a full-flow relief spill.
--
-- Circuit: work hydraulics share the transmission oil (UTTO) or have their own
-- tank (sharedTransmissionCircuit = false). Without data, ordinary tractors and
-- light vehicles share; loaders, telehandlers, harvesters, trucks and other
-- self-propelled machines are separate. hasSeparateCircuit (cached per vehicle,
-- reset by overrides) decides whether ADS_Thermal runs the separate oil node.
--
-- Data: Test Lab override -> console override -> catalog (ADS_VehicleCatalog, also for implements)
-- -> vehicle XML (vehicle.advancedDamageSystem.hydraulics#field) -> estimate.
-- Hydraulic motors have no estimate: without data their flow is zero.
-- Auto-throttle: optional server-side engine RPM boost under working hydraulic
-- demand ("none", "proportional", "stepped"), smoothly ramped and capped when
-- oil is cold, dry, or a stepped manual tractor is moving in gear.
-- Simulation and Test Lab overrides are transient. Test Lab can also add a
-- controlled demand to the working circuit. Overrides, speed ratios, warning
-- flags and pump readings are synchronized to clients.
-- Instrument warning flags compare those readings with nominal load-sensing
-- pump flow and relief pressure on the server; open-centre flow stays white.
-- Analog and digital thermometers use the same circuit-specific warning
-- threshold. The analog gauge needs only the thermal sample.
ADS_Hydraulic = ADS_Hydraulic or {}

local M = ADS_Hydraulic

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.PUMP_TYPES = {GEAR = "gear", LOAD_SENSING = "loadSensing"}
M.AUTO_THROTTLE_MODES = {NONE = "none", PROPORTIONAL = "proportional", STEPPED = "stepped"}
M.HYDRAULIC_AUTO_THROTTLE_STATE_ID = "HYDRAULIC_AUTO_THROTTLE"
M.FUNCTIONS = {LIFT = "lift", FOLD = "fold", TURNOVER = "plowRotation", CYLINDERS = "cylinders",
    MOTOR = "motor", STEERING = "steering", TIPPING = "tipping", AUXILIARY = "auxiliary"}
M.DIRECTIONS = {UP = "up", DOWN = "down", NEUTRAL = "neutral"}
M.REAR_HITCH_WEAR_SCOPE = "rearHitch"
M.XML_KEY = "vehicle.advancedDamageSystem.hydraulics"

local JOINT_ALPHA_EPSILON = 0.0001
-- Order of the synchronized flow ratios; the stream layout depends on it.
local FLOW_FUNCTIONS = {M.FUNCTIONS.LIFT, M.FUNCTIONS.FOLD, M.FUNCTIONS.TURNOVER,
    M.FUNCTIONS.CYLINDERS, M.FUNCTIONS.MOTOR, M.FUNCTIONS.TIPPING, M.FUNCTIONS.AUXILIARY}
local FLOW_INDEX = {}
for index, id in ipairs(FLOW_FUNCTIONS) do FLOW_INDEX[id] = index end
local FLOW_STEP_BITS = 5

-- Ordered for the hydraulic readings stream. Workload inputs have no pump
-- field because they describe a test consumer rather than machine hardware.
local LAB_FIELDS = {
    {id = "pumpType", pumpField = "type", minimum = 1, maximum = 2,
        values = {M.PUMP_TYPES.GEAR, M.PUMP_TYPES.LOAD_SENSING}},
    {id = "pumpFlowLpm", pumpField = "maxFlow", minimum = 1, maximum = 3000},
    {id = "reliefPressureBar", pumpField = "relief", minimum = 30, maximum = 500},
    {id = "ratedRpm", pumpField = "ratedRpm", minimum = 100, maximum = 6000},
    {id = "autoThrottle", pumpField = "autoThrottle", minimum = 0, maximum = 2,
        values = {[0] = M.AUTO_THROTTLE_MODES.NONE, M.AUTO_THROTTLE_MODES.PROPORTIONAL,
            M.AUTO_THROTTLE_MODES.STEPPED}},
    {id = "separateSteeringPump", pumpField = "separateSteeringPump", minimum = 0, maximum = 1, steering = true,
        values = {[0] = false, true}},
    {id = "rearLiftCapacityKg", pumpField = "rearLift", minimum = 1, maximum = 100000, hitch = "rear"},
    {id = "frontLiftCapacityKg", pumpField = "frontLift", minimum = 1, maximum = 100000, hitch = "front"},
    {id = "boomLiftCapacityKg", pumpField = "boomLift", minimum = 1, maximum = 100000, boom = true},
    {id = "testFlowLpm", minimum = 0, maximum = 3000},
    {id = "testPressureBar", minimum = 0, maximum = 600}
}
local LAB_FIELDS_BY_ID = {}
M.LAB_LIMITS = {}
for _, field in ipairs(LAB_FIELDS) do
    LAB_FIELDS_BY_ID[field.id] = field
    M.LAB_LIMITS[field.id] = {field.minimum, field.maximum}
end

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

local function raiseReadingsDirty(vehicle)
    if ADS_VehicleState ~= nil and ADS_VehicleState.raiseDirty ~= nil then
        ADS_VehicleState.raiseDirty(vehicle)
    elseif vehicle.spec_AdvancedDamageSystem.adsDirtyFlag_vehicleState ~= nil then
        vehicle:raiseDirtyFlags(vehicle.spec_AdvancedDamageSystem.adsDirtyFlag_vehicleState)
    end
end

local function getOwnMassKg(object)
    if object == nil or object.getTotalMass == nil then return 0 end
    return number(object:getTotalMass(true), 0, 0) * 1000
end

local function isValidValue(field, value)
    local kind = ADS_VehicleProfile.HYDRAULIC_FIELDS[field]
    if kind == "number" then
        return type(value) == "number" and value == value and value > 0 and value < math.huge
            and ((field ~= "hitchLoadShare" and field ~= "hitchLoadShareFolded") or value <= 1)
    elseif kind == "boolean" then
        return type(value) == "boolean"
    elseif field == "pumpType" then
        return value == M.PUMP_TYPES.GEAR or value == M.PUMP_TYPES.LOAD_SENSING
    elseif field == "autoThrottle" then
        return value == M.AUTO_THROTTLE_MODES.NONE
            or value == M.AUTO_THROTTLE_MODES.PROPORTIONAL
            or value == M.AUTO_THROTTLE_MODES.STEPPED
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

-- Only field paths are constant. The player's profile and overrides can
-- change in place, so always read the current value and its source.
local catalogPaths = {}

-- Returns value, source ("lab", "console", "catalog:*", "xml") or nil.
local function getDeclaredValue(object, field, ignoreOverride)
    if object == nil or ADS_VehicleProfile.HYDRAULIC_FIELDS[field] == nil then return nil end
    if not ignoreOverride then
        local lab = object.adsHydraulicLabOverrides
        local value = lab ~= nil and lab[field] or nil
        if value ~= nil then
            local values = LAB_FIELDS_BY_ID[field].values
            if values ~= nil then return values[value], "lab" end
            return value, "lab"
        end
        local overrides = object.adsHydraulicOverrides
        if overrides ~= nil and overrides[field] ~= nil then return overrides[field], "console" end
    end
    local path = catalogPaths[field]
    if path == nil then
        path = "hydraulics." .. field
        catalogPaths[field] = path
    end
    local value, source = ADS_VehicleProfile.getObjectCatalogValue(object, path)
    if value ~= nil then return value, source end
    value = getXmlValues(object)[field]
    if value ~= nil then return value, "xml" end
    return nil, nil
end

-- Legacy mod XML may declare a motor without a seeding profile. Only this
-- authored signal can infer a drive, never a player or console flow override.
function M.getSeederXmlMotorFlow(object)
    return getXmlValues(object).motorFlowLpm
end

-- A configured flow rates the whole drill, even with two hydraulic drives.
-- A dormant flow override must never turn a mechanical drive into a motor.
function M.getSeederMotorFlow(object, fanDrive, meterDrive, ignoreOverride)
    local fan, meter = fanDrive == "hydraulic", meterDrive == "hydraulic"
    if not fan and not meter then return nil, "constraint" end
    local flow, source = getDeclaredValue(object, "motorFlowLpm", ignoreOverride)
    if flow ~= nil then return flow, source end
    local rates = config().SEEDER_MOTOR
    return (fan and rates.FAN_LPM or 0) + (meter and rates.METER_LPM or 0), "estimate"
end

local function getHeaderProfile(object)
    local spec = object ~= nil and object.spec_AdvancedDamageSystemImplement or nil
    local capabilities = spec ~= nil and spec.implementCapabilities or nil
    return capabilities ~= nil and capabilities.header or nil, capabilities
end

-- For a confirmed combine-powered motor without a rating, scale a reel-sized
-- demand by width. Autonomous drives and passive adjustments never reach it.
local function estimateReelMotorFlow(object)
    if object.adsReelMotorFlow ~= nil then return object.adsReelMotorFlow end
    local R = config().REEL_MOTOR
    local width = 0
    for _, area in ipairs(object.spec_workArea ~= nil and object.spec_workArea.workAreas or {}) do
        width = math.max(width, number(area.workWidth, 0, 0))
    end
    if width <= 0 then width = number(object.size ~= nil and object.size.width, R.DEFAULT_WIDTH_M, 0) end
    object.adsReelMotorFlow = R.BASE_LPM + R.PER_METER_LPM * width
    return object.adsReelMotorFlow
end

function M.getReelMotorFlow(object)
    local header = getHeaderProfile(object)
    if header == nil or not header.hasHydraulicDrive then return nil end
    return estimateReelMotorFlow(object)
end

-- Setup also reads a draft drive selection before committing it.
function M.getHeaderMotorFlow(object, hasHydraulicDrive, ignoreOverride)
    if not hasHydraulicDrive then return nil, "constraint" end
    local flow, source = getDeclaredValue(object, "motorFlowLpm", ignoreOverride)
    if flow ~= nil then return flow, source end
    return estimateReelMotorFlow(object), "estimate, reel"
end

function M.getDataValue(object, field, ignoreOverride)
    if field == "motorFlowLpm" and object ~= nil then
        local spec = object.spec_AdvancedDamageSystemImplement
        local caps = spec ~= nil and spec.implementCapabilities or nil
        local seeding = caps ~= nil and caps.seeding or nil
        if seeding ~= nil then
            return M.getSeederMotorFlow(object, seeding.fanDrive, seeding.meterDrive, ignoreOverride)
        end
        if object.spec_cutter ~= nil then
            local header = getHeaderProfile(object)
            return M.getHeaderMotorFlow(object, header ~= nil and header.hasHydraulicDrive, ignoreOverride)
        end
    end
    return getDeclaredValue(object, field, ignoreOverride)
end

-- Transient manual value for tests in game; nil removes it. Returns success.
function M.setOverride(object, field, value)
    if object == nil or ADS_VehicleProfile.HYDRAULIC_FIELDS[field] == nil then return false end
    if value ~= nil and not isValidValue(field, value) then return false end
    object.adsHydraulicOverrides = object.adsHydraulicOverrides or {}
    object.adsHydraulicOverrides[field] = value
    object.adsSeparateHydraulicCircuit = nil
    return true
end

function M.clearOverrides(object)
    if object ~= nil then
        object.adsHydraulicOverrides = nil
        object.adsSeparateHydraulicCircuit = nil
    end
end

local function resolve(object, field, estimate)
    local value, source = M.getDataValue(object, field)
    if value ~= nil then return value, source end
    return estimate, "estimate"
end

-- ----------------------------------------------------------
--                     OIL CIRCUIT
-- ----------------------------------------------------------

-- Machine families (ADS_VehicleProfile fluid capacity families) whose work
-- hydraulics share the transmission oil when no data says otherwise.
local SHARED_CIRCUIT_FAMILIES = {tractor = true, heavyTractor = true, light = true}

-- Estimate of sharedTransmissionCircuit for a family; an unknown family
-- (profile not resolved yet) keeps the shared circuit.
function M.getSharedCircuitEstimate(family)
    if family == nil or family == "" then return true end
    return SHARED_CIRCUIT_FAMILIES[family] == true
end

-- Returns shared (bool) and its source. The family can be passed while the
-- profile is still resolving it.
function M.resolveSharedCircuit(vehicle, family)
    family = family or (ADS_VehicleProfile.getFluidCapacityFamily ~= nil
        and ADS_VehicleProfile.getFluidCapacityFamily(vehicle) or nil)
    return resolve(vehicle, "sharedTransmissionCircuit", M.getSharedCircuitEstimate(family))
end

function M.hasWorkHydraulics(vehicle)
    return vehicle ~= nil and AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") == true
        and ADS_Components.hasComponent(vehicle, "mainHydraulicPump")
end

-- True when the machine has work hydraulics with their own oil. Cached once the
-- capabilities and the profile family are known; overrides reset the cache.
function M.hasSeparateCircuit(vehicle)
    if vehicle == nil then return false end
    if vehicle.adsSeparateHydraulicCircuit ~= nil then return vehicle.adsSeparateHydraulicCircuit end
    local spec = vehicle.spec_AdvancedDamageSystem
    local family = ADS_VehicleProfile.getFluidCapacityFamily ~= nil
        and ADS_VehicleProfile.getFluidCapacityFamily(vehicle) or nil
    if spec == nil or spec.adsVehicleCapabilities == nil or family == nil then
        return false
    end
    local shared = M.resolveSharedCircuit(vehicle, family)
    vehicle.adsSeparateHydraulicCircuit = shared ~= true and M.hasWorkHydraulics(vehicle)
    return vehicle.adsSeparateHydraulicCircuit
end

-- ----------------------------------------------------------
--                       PUMP DATA
-- ----------------------------------------------------------

-- Power steering without data: none on machines built before power steering
-- spread, nor on low-power machines for some years after. An unknown year
-- (profile default) counts as a modern machine.
function M.getPowerSteeringEstimate(vehicle)
    local C = config().STEERING
    local spec = vehicle.spec_AdvancedDamageSystem
    local year = number(spec ~= nil and spec.year, 2000)
    if year < C.POWER_STEERING_FROM_YEAR then return false end
    if year < C.LOW_POWER_STEERING_FROM_YEAR then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local horsepower = motor ~= nil and number(motor.peakMotorPower, 0, 0) * 1.36 or 0
        if horsepower > 0 and horsepower < C.LOW_POWER_MAX_HP then return false end
    end
    return true
end

-- Whether the steering is power assisted (data first, then the estimate), and the source.
function M.resolvePowerSteering(vehicle)
    return resolve(vehicle, "powerSteering", M.getPowerSteeringEstimate(vehicle))
end

-- The machine's own tool coupling (ARM_JOINT_TYPES of a self-propelled loader):
-- "wheelLoader", "telehandler", "skidSteer" or false. It sets the boom estimate
-- (LIFT_CAPACITY_PER_MASS.BOOM_BY_COUPLING) and, for a wheel loader, the pump
-- flow. Joints never change after loading, so the answer is kept on the vehicle;
-- before the joints are loaded nothing is kept.
local BOOM_COUPLINGS = {"wheelLoader", "telehandler", "skidSteer"}
function M.getBoomCoupling(vehicle)
    if vehicle.adsBoomCoupling ~= nil then return vehicle.adsBoomCoupling end
    local spec, joints = vehicle.spec_attacherJoints, AttacherJoints
    if spec == nil or spec.attacherJoints == nil or joints == nil then return false end
    local found = false
    for _, name in ipairs(BOOM_COUPLINGS) do
        local jointType = joints["JOINTTYPE_" .. string.upper(name)]
        for _, jointDesc in ipairs(spec.attacherJoints) do
            if jointType ~= nil and jointDesc.jointType == jointType then found = name break end
        end
        if found then break end
    end
    vehicle.adsBoomCoupling = found
    return found
end

local function hasDriveSteering(vehicle)
    if vehicle.adsHasDriveSteering ~= nil then return vehicle.adsHasDriveSteering end
    local articulation = vehicle.spec_articulatedAxis
    if articulation ~= nil and articulation.componentJoint ~= nil then return false end
    -- The base-game skid steers can expose game steering angles even though
    -- their real steering is through the drive.
    if M.getBoomCoupling(vehicle) == "skidSteer" then
        vehicle.adsHasDriveSteering = true
        return true
    end

    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}
    local hasWheelAngles = #wheels > 0
    for _, wheel in ipairs(wheels) do
        local physics = wheel.physics or wheel
        local minAngle, maxAngle = tonumber(physics.rotMin), tonumber(physics.rotMax)
        if math.abs(minAngle or 0) > 0.01 or math.abs(maxAngle or 0) > 0.01 then
            vehicle.adsHasDriveSteering = false
            return false
        end
        hasWheelAngles = hasWheelAngles and minAngle ~= nil and maxAngle ~= nil
    end
    if hasWheelAngles then
        vehicle.adsHasDriveSteering = true
        return true
    end
    -- With incomplete wheel data, only known crawler hardware identifies
    -- drive steering. Recheck once the wheel data becomes available.
    return AdvancedDamageSystem.getVehicleCapability(vehicle, "hasCrawlerTracks") == true
end

-- Estimated pump flow: tractors from FLOW_BASE_LPM + FLOW_PER_HP_LPM; a wheel
-- loader's pump is sized for its boom, WHEEL_LOADER_FLOW_PER_HP_LPM per hp.
local function estimatePumpFlow(vehicle, horsepower)
    local C = config()
    local flow = C.FLOW_BASE_LPM + C.FLOW_PER_HP_LPM * horsepower
    if M.getBoomCoupling(vehicle) == "wheelLoader" then
        flow = math.max(flow, number(C.WHEEL_LOADER_FLOW_PER_HP_LPM, 0, 0) * horsepower)
    end
    return number(flow, 0, C.FLOW_MIN_LPM, C.FLOW_MAX_LPM)
end

local AUTO_THROTTLE_PROPORTIONAL_FAMILIES = {
    telehandler = true, loader = true, compactLoader = true, skidSteer = true, harvester = true
}

function M.getAutoThrottleEstimate(vehicle, pumpType)
    if vehicle == nil then return M.AUTO_THROTTLE_MODES.NONE end
    local family = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getFluidCapacityFamily ~= nil
        and ADS_VehicleProfile.getFluidCapacityFamily(vehicle) or nil
    local hasBoom = M.getBoomCoupling(vehicle) ~= false
    local isProportionalFamily = AUTO_THROTTLE_PROPORTIONAL_FAMILIES[family] == true or hasBoom

    local isElectric = AdvancedDamageSystem ~= nil and AdvancedDamageSystem.getIsElectricVehicle ~= nil
        and AdvancedDamageSystem.getIsElectricVehicle(vehicle) == true
    if isElectric then
        if family == "truck" then return M.AUTO_THROTTLE_MODES.STEPPED end
        if isProportionalFamily then return M.AUTO_THROTTLE_MODES.PROPORTIONAL end
        return M.AUTO_THROTTLE_MODES.NONE
    end

    local hasEcu = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getHasElectronicEngineControl ~= nil
        and ADS_VehicleProfile.getHasElectronicEngineControl(vehicle) == true
    if not hasEcu then return M.AUTO_THROTTLE_MODES.NONE end
    if isProportionalFamily then return M.AUTO_THROTTLE_MODES.PROPORTIONAL end
    if family == "truck" then return M.AUTO_THROTTLE_MODES.STEPPED end
    if family == "light" then return M.AUTO_THROTTLE_MODES.NONE end

    if pumpType == nil then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local horsepower = motor ~= nil and number(motor.peakMotorPower, 0, 0) * 1.36 or 0
        pumpType = resolve(vehicle, "pumpType",
            horsepower >= config().LOAD_SENSING_MIN_HP and M.PUMP_TYPES.LOAD_SENSING or M.PUMP_TYPES.GEAR)
    end
    if pumpType == M.PUMP_TYPES.LOAD_SENSING and VehicleMotor ~= nil
        and ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getTransmissionType ~= nil
        and ADS_VehicleProfile.getTransmissionType(vehicle) == "variable" then
        return M.AUTO_THROTTLE_MODES.PROPORTIONAL
    end
    return M.AUTO_THROTTLE_MODES.NONE
end

function M.resolveAutoThrottleMode(vehicle, pumpType)
    return resolve(vehicle, "autoThrottle", M.getAutoThrottleEstimate(vehicle, pumpType))
end

-- Factory or configured auto-throttle on the vehicle (ignores transient overrides).
function M.hasFactoryAutoThrottle(vehicle, pumpType)
    if vehicle == nil then return false end
    local dataValue = M.getDataValue(vehicle, "autoThrottle", true)
    if dataValue ~= nil then
        return dataValue ~= M.AUTO_THROTTLE_MODES.NONE
    end
    local estimated = M.getAutoThrottleEstimate(vehicle, pumpType)
    return estimated ~= nil and estimated ~= M.AUTO_THROTTLE_MODES.NONE
end

-- Active simulation mode: transient overrides take precedence, then the workshop switch, factory/model
-- auto-throttle, then the workshop-installed HYDRAULIC_AUTO_THROTTLE upgrade (stepped).
function M.getEffectiveAutoThrottleMode(vehicle, pump)
    local baseMode, baseSource
    if pump ~= nil and pump.autoThrottle ~= nil then
        baseMode = pump.autoThrottle
        baseSource = pump.sources ~= nil and pump.sources.autoThrottle or nil
    else
        baseMode, baseSource = M.resolveAutoThrottleMode(vehicle, pump ~= nil and pump.type or nil)
    end
    if baseSource == "console" or baseSource == "lab" then
        return baseMode, baseSource
    end
    if vehicle ~= nil and vehicle.hasBreakdown ~= nil
        and vehicle:hasBreakdown("HYDRAULIC_AUTO_THROTTLE_DISABLED") then
        return M.AUTO_THROTTLE_MODES.NONE, "workshop"
    end
    if baseMode ~= nil and baseMode ~= M.AUTO_THROTTLE_MODES.NONE then
        return baseMode, baseSource or "estimate"
    end
    if vehicle ~= nil and vehicle.hasBreakdown ~= nil
        and vehicle:hasBreakdown(M.HYDRAULIC_AUTO_THROTTLE_STATE_ID) == true then
        return M.AUTO_THROTTLE_MODES.STEPPED, "workshop"
    end
    return M.AUTO_THROTTLE_MODES.NONE, baseSource or "estimate"
end

function M.resolvePump(vehicle)
    local C = config()
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local horsepower = motor ~= nil and number(motor.peakMotorPower, 0, 0) * 1.36 or 0
    local massKg = getOwnMassKg(vehicle)
    local pump, sources = {}, {}
    local capacity = C.LIFT_CAPACITY_PER_MASS

    pump.type, sources.type = resolve(vehicle, "pumpType",
        horsepower >= C.LOAD_SENSING_MIN_HP and M.PUMP_TYPES.LOAD_SENSING or M.PUMP_TYPES.GEAR)
    pump.autoThrottle, sources.autoThrottle = M.resolveAutoThrottleMode(vehicle, pump.type)
    pump.maxFlow, sources.maxFlow = M.getDataValue(vehicle, "pumpFlowLpm")
    if pump.maxFlow == nil then
        pump.maxFlow, sources.maxFlow = estimatePumpFlow(vehicle, horsepower), "estimate"
    end
    pump.relief, sources.relief = resolve(vehicle, "reliefPressureBar", C.RELIEF_PRESSURE_BAR[pump.type])
    pump.ratedRpm, sources.ratedRpm = resolve(vehicle, "ratedRpm",
        motor ~= nil and number(motor.maxRpm, 2200, 1) or 2200)
    pump.separateSteeringPump, sources.separateSteeringPump = resolve(vehicle, "separateSteeringPump", false)
    pump.powerSteering, sources.powerSteering = M.resolvePowerSteering(vehicle)
    -- Selects the oil temperature (getOilTemperature) and the consumable.
    pump.sharedTransmissionCircuit, sources.sharedTransmissionCircuit = M.resolveSharedCircuit(vehicle)
    pump.rearLift, sources.rearLift = resolve(vehicle, "rearLiftCapacityKg", massKg * capacity.REAR)
    pump.frontLift, sources.frontLift = resolve(vehicle, "frontLiftCapacityKg", massKg * capacity.FRONT)
    local boomShare = (capacity.BOOM_BY_COUPLING or {})[M.getBoomCoupling(vehicle) or ""] or capacity.BOOM
    pump.boomLift, sources.boomLift = resolve(vehicle, "boomLiftCapacityKg", massKg * boomShare)
    pump.boomFlow, sources.boomFlow = M.getDataValue(vehicle, "strokeFlowLpm")
    if pump.boomFlow == nil then
        -- Only a temporary pump override separates available flow from
        -- nominal flow. It must not shrink the boom's demand.
        local nominalFlow = pump.maxFlow
        if sources.maxFlow == "lab" or sources.maxFlow == "console" then
            nominalFlow = M.getDataValue(vehicle, "pumpFlowLpm", true) or estimatePumpFlow(vehicle, horsepower)
        end
        pump.boomFlow, sources.boomFlow = nominalFlow * C.BOOM_DEMAND_SHARE, "estimate"
    end
    pump.steeringFlow, sources.steeringFlow = resolve(vehicle, "steeringFlowLpm",
        number(C.STEERING.FLOW_BASE_LPM + C.STEERING.FLOW_PER_TONNE_LPM * massKg / 1000, 0,
            C.STEERING.FLOW_MIN_LPM, C.STEERING.FLOW_MAX_LPM))
    pump.sources = sources
    return pump
end

-- ==========================================================
--                       OIL AND PUMP STATE
-- ==========================================================

-- multiplier: the oil grade (ADS_Consumables.getHydraulicOilViscosityMultiplier), 1 by default.
function M.getViscosityRatio(temperature, multiplier)
    local C = config().OIL
    local ratio = math.exp(-C.VISCOSITY_SLOPE * (number(temperature, C.REFERENCE_TEMPERATURE) - C.REFERENCE_TEMPERATURE))
        * number(multiplier, 1, 0.1, 5)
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
-- suction filter (restriction grows with flow and viscosity). Below EMPTY_LEVEL
-- the pickup lies mostly dry: the air fill falls on from MIN_FILL to 0 at
-- DRY_LEVEL. Returns air fill, filter fill, aeration (0..1) and dryness
-- (0 at EMPTY_LEVEL, 1 at DRY_LEVEL and below).
function M.getOilSupplyFill(oilLevel, filterClogging, viscosityRatio, rpmRatio, overfill)
    local A, F = config().OIL.AERATION, config().OIL.FILTER
    local level = number(oilLevel, 1, 0, 1)
    local span = math.max(A.START_LEVEL - A.EMPTY_LEVEL, 0.001)
    local air = number((A.START_LEVEL - level) / span, 0, 0, 1)
    local dryLevel = number(A.DRY_LEVEL, 0, 0, A.EMPTY_LEVEL)
    local dryness = number((A.EMPTY_LEVEL - level) / math.max(A.EMPTY_LEVEL - dryLevel, 0.001), 0, 0, 1)
    local airFill = (1 - (1 - A.MIN_FILL) * air) * (1 - dryness)
    local clog = number((number(filterClogging, 0, 0, 1) - F.START_CLOGGING) / math.max(1 - F.START_CLOGGING, 0.001), 0, 0, 1)
    local restriction = number(rpmRatio, 1, 0, 1) * math.sqrt(number(viscosityRatio, 1, 0.01, 4))
    local filterFill = 1 - F.MAX_FILL_LOSS * clog * number(restriction, 0, 0, 1)
    -- An overfilled tank aerates the oil like a low level does: the pump fills
    -- less and compressing the air heats the oil (quadratic, HVLP_OIL_OVERFILL).
    overfill = number(overfill, 0, 0, 1)
    if overfill > 0 then
        local O = ADS_Config.CONSUMABLES.HVLP_OIL_OVERFILL
        local foam = overfill * overfill
        airFill = airFill * (1 - number(O.FILL_LOSS, 0, 0, 1) * foam)
        air = math.max(air, number(O.AERATION, 0, 0, 1) * foam)
    end
    return airFill, filterFill, air, dryness
end

-- Internal leakage factor of aged oil (1 for fresh oil).
function M.getOilLeakageFactor(oilQuality)
    local Q = config().OIL.QUALITY
    local aged = number((Q.START_QUALITY - number(oilQuality, 1, 0, 1)) / math.max(Q.START_QUALITY, 0.001), 0, 0, 1)
    return 1 + (Q.MAX_LEAKAGE_FACTOR - 1) * aged
end

-- Internal leakage grows with pressure and wear, with thin and with aged oil.
function M.getVolumetricEfficiency(pressureRatio, viscosityRatio, pumpLeakage, leakageFactor)
    local C = config().VOLUMETRIC
    local leakage = (C.BASE_LEAKAGE + number(pumpLeakage, 0, 0, 1))
        * number(pressureRatio, 0, 0, 1) / math.sqrt(number(viscosityRatio, 1, 0.01))
        * number(leakageFactor, 1, 1)
    return number(1 - leakage, 1, C.MIN_EFFICIENCY, 1)
end

-- Oil of the work hydraulics from the consumables (the shared UTTO or the
-- separate hydraulic oil): level, quality, filter clogging.
local function getOilCondition(vehicle, spec)
    local consumables = spec.consumables or {}
    local oilKey, filterKey = "transmissionHydraulicOil", "transmissionHydraulicOilFilter"
    if ADS_Consumables ~= nil and ADS_Consumables.getHydraulicOilKey ~= nil then
        oilKey, filterKey = ADS_Consumables.getHydraulicOilKey(vehicle)
    end
    local oil, filter = consumables[oilKey], consumables[filterKey]
    -- Oil above MAX aerates: separate hydraulic oil in its full tank
    -- (CONSUMABLES.HVLP_OIL_OVERFILL), the shared UTTO whipped by the gears
    -- (RUNTIME_STATES.SHARED_OIL_OVERFILL); both use the HVLP fill and aeration.
    local overfill = 0
    local overfillConfig = oilKey == "hydraulicOil" and ADS_Config.CONSUMABLES.HVLP_OIL_OVERFILL
        or ADS_Config.RUNTIME_STATES.SHARED_OIL_OVERFILL
    if oil ~= nil and overfillConfig ~= nil and ADS_Consumables ~= nil
        and ADS_Consumables.getOverfillProgress ~= nil then
        overfill = ADS_Consumables.getOverfillProgress(oil, oilKey, overfillConfig.START_LEVEL)
    end
    return oil ~= nil and number(oil.level, 1, 0, 1) or 1, oil ~= nil and number(oil.quality, 1, 0, 1) or 1,
        filter ~= nil and number(filter.clogging, 0, 0, 1) or 0, overfill
end

local function getPumpWear(vehicle)
    if ADS_Components == nil or ADS_Components.getComponentResource == nil then return 0 end
    local resource = ADS_Components.getComponentResource(vehicle, "mainHydraulicPump")
    return resource ~= nil and number(1 - resource, 0, 0, 1) or 0
end

-- Valve block wear and failure from their effects: the spool leakage at relief
-- pressure (share of a function's flow), the relief pressure lost by a worn
-- relief valve, and whether the block has failed open.
local function getValveCondition(vehicle)
    local performance = ADS_VehiclePerformance
    if performance == nil or performance.resolveEffect == nil then return 0, 0, false end
    local leakage = performance.resolveEffect(vehicle, "HYDRAULIC_VALVE_LEAKAGE_EFFECT")
    local reliefLoss = performance.resolveEffect(vehicle, "HYDRAULIC_RELIEF_PRESSURE_LOSS")
    local failed = performance.resolveEffect(vehicle, "HYDRAULIC_VALVE_BLOCK_FAILED")
    return number(leakage ~= nil and leakage.value, 0, 0, 1),
        number(reliefLoss ~= nil and reliefLoss.value, 0, 0, 0.95),
        number(failed ~= nil and failed.value, 0, 0, 1) >= 1
end

-- Oil passing the worn pistons of the machine's own hitch or boom cylinders
-- at relief pressure (share of the function's flow); 1 = it cannot lift.
local function getCylinderLeakage(vehicle, effectId)
    local performance = ADS_VehiclePerformance
    if performance == nil or performance.resolveEffect == nil then return 0 end
    local leakage = performance.resolveEffect(vehicle, effectId)
    return number(leakage ~= nil and leakage.value, 0, 0, 1)
end

-- Pump wear and failure from their effects: extra internal leakage at relief
-- pressure and the share of the delivery lost at any pressure.
local function getPumpCondition(vehicle)
    local performance = ADS_VehiclePerformance
    if performance == nil or performance.resolveEffect == nil then return 0, 0 end
    local leakage = performance.resolveEffect(vehicle, "HYDRAULIC_PUMP_LEAKAGE_EFFECT")
    local loss = performance.resolveEffect(vehicle, "HYDRAULIC_PUMP_DELIVERY_LOSS")
    return number(leakage ~= nil and leakage.value, 0, 0, 1), number(loss ~= nil and loss.value, 0, 0, 1)
end

-- ==========================================================
--                         CONSUMERS
-- ==========================================================

local function strokeFlow(volumeLiters, seconds)
    local C = config()
    seconds = number(seconds, C.DEFAULT_STROKE_SECONDS, C.MIN_STROKE_SECONDS)
    return number(volumeLiters / seconds * 60, 0, C.STROKE_FLOW_MIN_LPM, C.STROKE_FLOW_MAX_LPM)
end

function M.getImplementCylinderFlowLpm(object, totalKg)
    local massKg = totalKg or getOwnMassKg(object)
    return resolve(object, "strokeFlowLpm",
        strokeFlow(massKg / 1000 * config().IMPLEMENT_CYLINDER_LITERS_PER_TONNE, nil))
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

local function isThreePointJoint(jointDesc)
    local implementType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT or 1
    return jointDesc ~= nil and jointDesc.jointType == implementType
end

-- A loader arm hangs on its own coupling, not on a hitch: its cylinders do the
-- lifting, so the joint is no lift consumer. Known loader joint types, or any
-- non-implement joint whose object is an arm carrying a tool coupling.
local function isArmJoint(jointDesc, object)
    local joints = AttacherJoints
    if joints == nil or jointDesc.jointType == nil then return false end
    for _, name in ipairs(config().ARM_JOINT_TYPES or {}) do
        if jointDesc.jointType == joints["JOINTTYPE_" .. string.upper(name)] then return true end
    end
    if jointDesc.jointType == joints.JOINTTYPE_IMPLEMENT then return false end
    local cylindered = object ~= nil and object.spec_cylindered or nil
    for _, tool in ipairs(cylindered ~= nil and cylindered.movingTools or {}) do
        if #(tool.attacherJoints or {}) > 0 then return true end
    end
    return false
end

-- The machine's own boom: moving tools the profile marks as work equipment
-- (telehandler, wheel loader, crane). A tractor's own moving parts are none.
local function hasOwnBoom(vehicle)
    if vehicle.spec_cylindered == nil or #(vehicle.spec_cylindered.movingTools or {}) == 0 then return false end
    for _, scope in pairs(ADS_VehicleProfile.getHydraulicToolScopes(vehicle)) do
        if scope == "workEquipment" then return true end
    end
    return false
end
M.hasOwnBoom = hasOwnBoom

-- The machine's own lowerable hitches by side ({front = bool, rear = bool}):
-- the joints a hitch lift consumer can come from. Joints never change after
-- loading, so the answer is kept on the vehicle.
function M.getOwnHitches(vehicle)
    if vehicle.adsOwnHitches ~= nil then return vehicle.adsOwnHitches end
    local hitches = {front = false, rear = false}
    local spec = vehicle.spec_attacherJoints
    for _, jointDesc in ipairs(spec ~= nil and spec.attacherJoints or {}) do
        if jointDesc.allowsLowering ~= false and not isArmJoint(jointDesc, nil) then
            hitches[isFrontJoint(vehicle, jointDesc) and "front" or "rear"] = true
        end
    end
    vehicle.adsOwnHitches = hitches
    return hitches
end

-- ==========================================================
--                         TEST LAB
-- ==========================================================

local function supportsLab(vehicle)
    return vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil
        and (vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded())
        and M.hasWorkHydraulics(vehicle)
end

local function supportsLabField(vehicle, field)
    if field.hitch ~= nil then return M.getOwnHitches(vehicle)[field.hitch] end
    if field.boom then return hasOwnBoom(vehicle) end
    if field.steering then return not hasDriveSteering(vehicle) and M.resolvePowerSteering(vehicle) end
    return true
end

function M.getLabOverride(vehicle, id)
    local overrides = vehicle ~= nil and vehicle.adsHydraulicLabOverrides or nil
    return overrides ~= nil and overrides[id] or nil
end

function M.setLabOverride(vehicle, id, value)
    local field = LAB_FIELDS_BY_ID[id]
    if field == nil or vehicle == nil or vehicle.isServer ~= true or not supportsLab(vehicle)
        or not supportsLabField(vehicle, field) then
        return false
    end
    if value ~= nil and (type(value) ~= "number" or value ~= value
        or value < field.minimum or value > field.maximum
        or (field.values ~= nil and field.values[value] == nil)) then
        return false
    end
    if M.getLabOverride(vehicle, id) == value then return true end
    local overrides = vehicle.adsHydraulicLabOverrides or {}
    overrides[id] = value
    vehicle.adsHydraulicLabOverrides = next(overrides) ~= nil and overrides or nil
    raiseReadingsDirty(vehicle)
    return true
end

function M.getLabReading(vehicle, id)
    if not supportsLab(vehicle) then return nil end
    -- Oil architecture determines the applicable persistent consumables and
    -- maintenance states. Here the configured circuit is a reading only.
    if id == "sharedTransmissionCircuit" then
        return M.resolveSharedCircuit(vehicle) and 1 or 0
    end
    local field = LAB_FIELDS_BY_ID[id]
    if field == nil or not supportsLabField(vehicle, field) then return nil end
    if field.pumpField == nil then return M.getLabOverride(vehicle, id) or 0 end
    local pump = M.resolvePump(vehicle)
    local value = pump[field.pumpField]
    if id == "autoThrottle" then value = M.getEffectiveAutoThrottleMode(vehicle, pump) end
    if field.values == nil then return value end
    for index, option in pairs(field.values) do
        if option == value then return index end
    end
    return nil
end

-- ==========================================================
--                     CONSUMER BEHAVIOR
-- ==========================================================

local function newConsumer(name, functionId, direction)
    return {name = name, functionId = functionId, direction = direction or M.DIRECTIONS.NEUTRAL,
        demand = 0, delivered = 0, required = 0, loadPressure = 0, loadKg = 0, capacityKg = 0,
        flowSource = "estimate", isStalled = false, isActive = false}
end

-- The relief pressure the functions are rated at. A worn relief valve opens
-- below it (pump.relief), so the same load reaches the relief sooner.
local function ratedRelief(pump)
    return pump.nominalRelief or pump.relief
end

-- Lifting needs load / capacity of the relief pressure; lowering runs at low
-- pump pressure, but the load pressure is throttled over the valve.
local function applyLoadPressure(consumer, pump, loadKg, capacityKg)
    local C = config()
    consumer.loadKg, consumer.capacityKg = loadKg, capacityKg
    consumer.loadPressure = capacityKg > 0 and ratedRelief(pump) * loadKg / capacityKg or 0
    if consumer.direction == M.DIRECTIONS.DOWN then
        consumer.required = math.min(C.LOWERING_PRESSURE_BAR, ratedRelief(pump))
    elseif consumer.direction == M.DIRECTIONS.UP then
        consumer.required = math.max(consumer.loadPressure, C.LOWERING_PRESSURE_BAR)
    else
        consumer.required = math.max(ratedRelief(pump) * C.FUNCTION_PRESSURE_RATIO.neutral, consumer.loadPressure * 0.5)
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
        return (alpha - previous) * (lower - upper) > 0 and M.DIRECTIONS.DOWN or M.DIRECTIONS.UP, true,
            math.abs((alpha - previous) / (lower - upper))
    end
    return jointDesc.moveDown == true and M.DIRECTIONS.DOWN or M.DIRECTIONS.UP, false
end

-- Largest height change of the object's actuator nodes since the last update.
-- Heights are taken relative to the carrying machine, so driving over bumps
-- does not read as lifting or lowering.
local function getToolDirection(cache, object, reference)
    local cylindered = object.spec_cylindered
    local relative = reference ~= nil and localToLocal ~= nil
    if cylindered == nil or (not relative and getWorldTranslation == nil) then return M.DIRECTIONS.NEUTRAL end
    local largest = 0
    for _, tool in ipairs(cylindered.movingTools or {}) do
        if tool.node ~= nil and (tool.rotSpeed ~= nil or tool.transSpeed ~= nil or tool.animName ~= nil) then
            local y
            if relative then
                _, y = localToLocal(tool.node, reference, 0, 0, 0)
            else
                _, y = getWorldTranslation(tool.node)
            end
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

local function pushingLimit(move, position, speed, minimum, maximum)
    if position == nil or speed == nil then return false end
    local travel = move * speed
    return (travel > 0 and position == maximum) or (travel < 0 and position == minimum)
end

-- Commanded tools that really moved since the last update (rotation, translation
-- or animation): each draws oil in proportion to its lever. Tools that move
-- without a command (drift, dependent parts) draw nothing. Returns the summed
-- lever share of the moving tools and whether a lever pushes into a travel limit.
local function getToolMotion(cache, object)
    local share, atEndStop = 0, false
    cache.toolPose = cache.toolPose or {}
    cache.nextToolPose = cache.nextToolPose or {}
    for _, tool in ipairs(object.spec_cylindered ~= nil and object.spec_cylindered.movingTools or {}) do
        local rot, trans = tool.curRot or {}, tool.curTrans or {}
        local pose = {number(rot[1], 0), number(rot[2], 0), number(rot[3], 0),
            number(trans[1], 0), number(trans[2], 0), number(trans[3], 0), number(tool.curAnimTime, 0)}
        local previous = cache.toolPose[tool]
        cache.nextToolPose[tool] = pose
        local lever = math.min(math.abs(number(tool.move, 0)), 1)
        if lever > 0.05 then
            local moved = false
            for index = 1, #pose do
                if previous ~= nil and math.abs(pose[index] - previous[index]) > config().TOOL_MOTION_EPSILON then
                    moved = true
                end
            end
            if moved then
                share = share + lever
            elseif previous ~= nil then
                -- Only a lever pushing into a native limit loads the stop.
                atEndStop = atEndStop or pushingLimit(tool.move, rot[tool.rotationAxis], tool.rotSpeed, tool.rotMin, tool.rotMax)
                    or pushingLimit(tool.move, trans[tool.translationAxis], tool.transSpeed, tool.transMin, tool.transMax)
            end
        end
    end
    return share, atEndStop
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

-- Self-propelled families (ADS_VehicleProfile): their couplings carry the tools
-- built for them. Tractors, light vehicles and the unknown "agricultural" family
-- have universal hitches, where an implement can be too heavy.
local SELF_PROPELLED_FAMILIES = {harvester = true, telehandler = true, loader = true, compactLoader = true,
    skidSteer = true, truck = true}

-- The implement this joint was built for: a dedicated work-unit coupling (header,
-- pick-up: any joint type but the 3-point hitch), a self-propelled machine, or
-- an implement from the same mod as the machine. Such a joint lifts its tool.
function M.isDesignedTool(machine, object, jointDesc)
    if machine == nil or object == nil then return false end
    local joints = AttacherJoints
    if joints ~= nil and jointDesc ~= nil and jointDesc.jointType ~= nil
        and jointDesc.jointType ~= joints.JOINTTYPE_IMPLEMENT then
        return true
    end
    local family = ADS_VehicleProfile.getFluidCapacityFamily ~= nil
        and ADS_VehicleProfile.getFluidCapacityFamily(machine) or nil
    if family ~= nil and SELF_PROPELLED_FAMILIES[family] then return true end
    -- Base game vehicles have no mod environment: their pairings are not implied.
    local environment = machine.customEnvironment
    return environment ~= nil and environment ~= "" and object.customEnvironment == environment
end

-- An estimated capacity never stops the tool the joint was built for: it is
-- raised to the load x DESIGNED_TOOL_MARGIN. Data (catalog, XML, console) stays.
local function fitDesignedTool(machine, object, jointDesc, loadKg, capacityKg, source)
    if source ~= "estimate" then return capacityKg, source end
    local floorKg = number(loadKg, 0, 0) * number(config().DESIGNED_TOOL_MARGIN, 1.25, 1)
    if capacityKg >= floorKg or not M.isDesignedTool(machine, object, jointDesc) then
        return capacityKg, source
    end
    return floorKg, "estimate, fitted to own tool"
end

-- Rated load of the tools on the machine's own boom that were built for it
-- (isDesignedTool): empty mass plus every fill unit full of material at
-- DESIGNED_TOOL_DENSITY (kg per litre). 0 without such a tool.
function M.getDesignedBoomLoadKg(vehicle)
    local spec, joints = vehicle.spec_attacherJoints, AttacherJoints
    if spec == nil or joints == nil or vehicle.getAttachedImplements == nil then return 0 end
    local couplings = {}
    for _, name in ipairs(BOOM_COUPLINGS) do
        local jointType = joints["JOINTTYPE_" .. string.upper(name)]
        if jointType ~= nil then couplings[jointType] = true end
    end
    local density = number(config().DESIGNED_TOOL_DENSITY, 1.8, 0)
    local totalKg = 0
    for _, implement in ipairs(vehicle:getAttachedImplements() or {}) do
        local object = implement.object
        local jointDesc = (spec.attacherJoints or {})[implement.jointDescIndex]
        if object ~= nil and jointDesc ~= nil and couplings[jointDesc.jointType]
            and M.isDesignedTool(vehicle, object, jointDesc) then
            local emptyKg = object.getDefaultMass ~= nil and number(object:getDefaultMass(), 0, 0) * 1000
                or getOwnMassKg(object)
            local liters = 0
            for _, fillUnit in ipairs(object.getFillUnits ~= nil and object:getFillUnits() or {}) do
                liters = liters + number(fillUnit.capacity, 0, 0)
            end
            totalKg = totalKg + emptyKg + liters * density
        end
    end
    return totalKg
end

-- Every lowerable joint is a lift consumer, read from the native joint state
-- and not from the 500 ms stroke snapshot: an overloaded hitch stands still but
-- its raise command (isMoving) stays, so it stays stalled instead of creeping.
local function addLiftConsumer(context, row, parent, jointDesc, isControlled, object)
    local C, pump, vehicle = config(), context.pump, context.vehicle
    if jointDesc == nil then return end
    local direction, moved, strokeShare = getJointDirection(context.cache, jointDesc)
    local consumer = newConsumer(row.name, M.FUNCTIONS.LIFT, direction)
    local capacityKg, capacitySource
    if parent == vehicle then
        local front = isFrontJoint(vehicle, jointDesc)
        consumer.carrier = front and "front" or "rear"
        consumer.isFrontLoad = front
        consumer.isRearThreePoint = not front and isThreePointJoint(jointDesc)
        capacityKg = front and pump.frontLift or pump.rearLift
        capacitySource = front and pump.sources.frontLift or pump.sources.rearLift
    else
        capacityKg, capacitySource = resolve(parent, "liftCapacityKg",
            getOwnMassKg(parent) * C.LIFT_CAPACITY_PER_MASS.IMPLEMENT)
    end
    local loadKg = getMassKg(ADS_VehicleState.getRowHitchMass(row))
    capacityKg, capacitySource = fitDesignedTool(parent, object, jointDesc, loadKg, capacityKg, capacitySource)
    applyLoadPressure(consumer, pump, loadKg, capacityKg)
    consumer.capacitySource = capacitySource
    -- JMZ controls speed independently of the native joint's nominal time.
    local manual = ADS_Compat ~= nil and ADS_Compat.sampleManualLinkage ~= nil
        and ADS_Compat.sampleManualLinkage(vehicle, object, jointDesc, context.cache.jointAlpha,
            context.cache.nextJointAlpha, context.manualDt) and moved and not isControlled
    local volume = capacityKg / 1000 * C.HITCH_CYLINDER_LITERS_PER_TONNE
    local moveSeconds = jointDesc.moveTime ~= nil and number(jointDesc.moveTime, 0, 0) / 1000 or nil
    if manual then
        consumer.manualSource = "JMZ"
        consumer.demand = math.min(volume * strokeShare * 60000 / context.manualDt, C.STROKE_FLOW_MAX_LPM)
    else
        consumer.demand = strokeFlow(volume, moveSeconds)
    end
    local elapsed = manual and context.manualDt or context.dt
    if strokeShare ~= nil and moveSeconds ~= nil and elapsed ~= nil and elapsed > 0 then
        consumer.loweringSpeed = number(strokeShare * moveSeconds * 1000 / elapsed, 0, 0, 1)
    end
    applyLoweringFlow(consumer, C.LOWERING_FLOW_SHARE.LIFT)
    consumer.flowSource = "estimate"
    -- A joint flagged as moving that neither moves nor stalls (end of travel,
    -- a mod that never clears the flag) draws nothing.
    -- Only a hitch with travel left can push against the relief; a raised one
    -- holds its load on the check valve.
    local hasTravel = math.abs(number(jointDesc.moveAlpha, 0) - number(jointDesc.upperAlpha, 0)) > 0.01
    local stalled = direction == M.DIRECTIONS.UP and consumer.required >= pump.relief and hasTravel
    if manual then
        -- JMZ owns this stroke. No native command to cancel on overload.
        consumer.isActive = true
    else
        consumer.isActive = (jointDesc.isMoving == true or isControlled == true) and (moved or stalled)
        consumer.protectKey, consumer.commandKey = jointDesc, jointDesc.moveDown == true and "down" or "up"
    end
    consumer.jointParent = parent
    -- Held on the cylinders: raised, with the whole implement or its known share
    -- of one standing on its own wheels (hydraulic shock, axle load).
    consumer.isHolding = jointDesc.moveDown ~= true and ADS_VehicleState.isRowHeldByHitch(row, jointDesc)
    -- Lowered to work, a tool with work areas (header, mower) rides on the ground
    -- on its skids, not on the axle. A lowered weight still hangs on the hitch.
    local workAreas = object ~= nil and object.spec_workArea ~= nil and object.spec_workArea.workAreas or nil
    consumer.restsOnGround = jointDesc.moveDown == true and workAreas ~= nil and #workAreas > 0
    table.insert(context.consumers, consumer)
end

local function addImplementStrokeConsumer(context, row, object, functionId, animationSeconds, isActive)
    local C, pump = config(), context.pump
    local consumer = newConsumer(row.name, functionId, M.DIRECTIONS.NEUTRAL)
    consumer.isActive = isActive == true
    local ratio = C.FUNCTION_PRESSURE_RATIO[functionId] or C.FUNCTION_PRESSURE_RATIO.neutral
    consumer.required = ratedRelief(pump) * ratio
    local massTonnes = number(row.mass, 0, 0)
    consumer.demand, consumer.flowSource = resolve(object, "strokeFlowLpm",
        strokeFlow(massTonnes * C.IMPLEMENT_CYLINDER_LITERS_PER_TONNE, animationSeconds))
    table.insert(context.consumers, consumer)
    return consumer
end

function M.getImplementLiftCapacityKg(object, ownKg)
    return resolve(object, "liftCapacityKg", (ownKg or getOwnMassKg(object)) * config().LIFT_CAPACITY_PER_MASS.IMPLEMENT)
end

local function getImplementBoomLoad(object)
    local ownKg = getOwnMassKg(object)
    local totalKg = getMassKg(ADS_VehicleState.getHitchLoadMass(object))
    local capacityKg, source = M.getImplementLiftCapacityKg(object, ownKg)
    return math.max(totalKg - ownKg, 0), capacityKg, source, totalKg
end

local function addCylinderConsumer(context, row, object, parent)
    local C, pump, vehicle = config(), context.pump, context.vehicle
    local cache = context.cache
    local root = vehicle.rootNode or ((vehicle.components or {})[1] or {}).node
    local direction = getToolDirection(cache, object, root)
    -- An overloaded arm stands still, so its height no longer tells the direction:
    -- the same held command keeps it lifting against the relief.
    local command = getToolCommand(object)
    if direction == M.DIRECTIONS.NEUTRAL and isSameCommand((cache.stalledCommands or {})[object], command) then
        direction = M.DIRECTIONS.UP
    end
    local leverShare, atEndStop = getToolMotion(cache, object)
    local consumer = newConsumer(row.name, M.FUNCTIONS.CYLINDERS, direction)
    consumer.object, consumer.command = object, command
    if object == context.frontLoader then
        consumer.flowGroup = object
        consumer.boomCylinderLeakage = getCylinderLeakage(object, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT")
    end
    -- The own boom and an arm mounted on the machine (front loader) load the steered axle.
    consumer.isFrontLoad = row.isHead == true or parent == vehicle or object == context.frontLoader
    -- Onboard boom circuits use piston leakage, resolved for the arm when it has its own components.
    consumer.isOwnArm = consumer.isFrontLoad
    local loadKg, capacityKg
    if row.isHead then
        -- Own boom: payload and attached tools, never the machine's chassis.
        loadKg = getMassKg(ADS_VehicleState.getWorkEquipmentLoadMass(vehicle))
        capacityKg, consumer.capacitySource = pump.boomLift, pump.sources.boomLift
        -- An estimate never stops the boom's own tool full of standard material.
        if consumer.capacitySource == "estimate" then
            local floorKg = M.getDesignedBoomLoadKg(vehicle) * number(C.DESIGNED_TOOL_MARGIN, 1.25, 1)
            if floorKg > capacityKg then
                capacityKg, consumer.capacitySource = floorKg, "estimate, fitted to own tool"
            end
        end
        consumer.demand, consumer.flowSource = pump.boomFlow, pump.sources.boomFlow
    else
        -- Implement arm (front loader, crane): everything it holds. A rated lift
        -- capacity is payload, so the arm's own mass is not counted against it.
        local totalKg
        loadKg, capacityKg, consumer.capacitySource, totalKg = getImplementBoomLoad(object)
        -- The steered axle carries the arm itself as well.
        consumer.axleLoadKg = totalKg
        consumer.demand, consumer.flowSource = M.getImplementCylinderFlowLpm(object, totalKg)
    end
    -- One tool at full lever takes TOOL_FLOW_SHARE of the arm's flow; several
    -- together up to all of it. Partial levers scale the moving demand; a
    -- stalled arm keeps its full-lever fallback without measured movement.
    local stalled = direction == M.DIRECTIONS.UP and leverShare <= 0 and command ~= nil
    if leverShare > 0 or stalled then
        local flowShare = stalled and 1 or leverShare
        consumer.demand = consumer.demand * math.min(flowShare * C.TOOL_FLOW_SHARE, 1)
    end
    applyLoadPressure(consumer, pump, loadKg, capacityKg)
    consumer.loweringSpeed = math.min(leverShare, 1)
    consumer.heatEndStop = atEndStop and leverShare == 0
    applyLoweringFlow(consumer, C.LOWERING_FLOW_SHARE.CYLINDERS)
    consumer.isActive = leverShare > 0 or stalled
    local commandKey = {}
    for index, sign in pairs(command or {}) do commandKey[#commandKey + 1] = index .. ":" .. sign end
    table.sort(commandKey)
    consumer.protectKey, consumer.commandKey = object, table.concat(commandKey, ",")
    table.insert(context.consumers, consumer)
end

local function addStrokeConsumers(context, index, row)
    local spec = context.spec
    local object = (spec.implementObjects or {})[index]
    if object == nil then return end
    local source = row.workSource
    if source == "cylinders" then
        addCylinderConsumer(context, row, object, (spec.implementParents or {})[index])
    end
end

-- Folding and plough turnover take their speed once, when commanded, so they
-- are always present: idle ones set the speed the next command starts at. The
-- live animation tells whether they move, independent of the stroke snapshot.
local function addFoldAndTurnoverConsumers(context, row, object)
    local fold = object.spec_foldable
    local parts = fold ~= nil and fold.foldingParts or {}
    if #parts > 0 then
        local moving = false
        for _, part in ipairs(parts) do
            local charSetMoving = part.animCharSet ~= nil and part.animCharSet ~= 0
                and math.abs(number(fold.foldMoveDirection, 0)) > 0.1
            moving = moving or charSetMoving or (part.animationName ~= nil and object.getIsAnimationPlaying ~= nil
                and object:getIsAnimationPlaying(part.animationName) == true)
        end
        addImplementStrokeConsumer(context, row, object, M.FUNCTIONS.FOLD,
            getAnimationSeconds(object, parts[1].animationName), moving)
    end
    local part = object.spec_plow ~= nil and object.spec_plow.rotationPart or nil
    if part ~= nil and part.turnAnimation ~= nil then
        local turning = object.getIsAnimationPlaying ~= nil and object:getIsAnimationPlaying(part.turnAnimation) == true
        addImplementStrokeConsumer(context, row, object, M.FUNCTIONS.TURNOVER,
            getAnimationSeconds(object, part.turnAnimation), turning)
    end
end

-- Only verified combine-powered motors contribute a continuous demand.
local function addMotorConsumer(context, row, object)
    if object.getIsTurnedOn == nil or not object:getIsTurnedOn() then
        -- Some mod drills engage on lowering and have no separate switch.
        local sowing = object.spec_sowingMachine
        if sowing == nil or sowing.needsActivation ~= false or sowing.isWorking ~= true then return end
        local spec = object.spec_AdvancedDamageSystemImplement
        local caps = spec ~= nil and spec.implementCapabilities or nil
        if caps == nil or caps.seeding == nil then return end
    end
    local flow, source = M.getDataValue(object, "motorFlowLpm")
    if flow == nil then return end
    local consumer = newConsumer(row.name, M.FUNCTIONS.MOTOR, M.DIRECTIONS.NEUTRAL)
    local pressure = M.getDataValue(object, "motorPressureBar")
    consumer.required = math.min(pressure or ratedRelief(context.pump) * config().FUNCTION_PRESSURE_RATIO.motor,
        ratedRelief(context.pump))
    consumer.demand, consumer.flowSource = flow, source
    consumer.isActive, consumer.object = true, object
    table.insert(context.consumers, consumer)
end

local function addHeaderCylinderConsumer(context, row, object)
    if object.spec_cylindered == nil or #(object.spec_cylindered.movingTools or {}) == 0 then return end
    local share = getToolMotion(context.cache, object)
    local consumer = addImplementStrokeConsumer(context, row, object, M.FUNCTIONS.CYLINDERS, nil, share > 0)
    consumer.object = object
    if share > 0 then
        consumer.demand = consumer.demand * math.min(share * config().TOOL_FLOW_SHARE, 1)
    end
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

-- Flow function (tipping / auxiliary / fold / plowRotation) of an animation,
-- nil when it is not hydraulic. Cached separately from getHydraulicAnimations
-- so folding and plow turnover do not create duplicate animation consumers.
function M.getAnimationFunction(object, animationName)
    if object == nil or type(animationName) ~= "string" or animationName == "" then return nil end
    local functions = object.adsHydraulicAnimationFunctions
    if functions == nil then
        functions = {}
        for name, kind in pairs(M.getHydraulicAnimations(object)) do
            functions[name] = kind == "tipping" and M.FUNCTIONS.TIPPING or M.FUNCTIONS.AUXILIARY
        end
        local fold = object.spec_foldable
        for _, part in ipairs(fold ~= nil and fold.foldingParts or {}) do
            addAnimation(functions, part.animationName, M.FUNCTIONS.FOLD)
        end
        local rotationPart = object.spec_plow ~= nil and object.spec_plow.rotationPart or nil
        if rotationPart ~= nil then
            addAnimation(functions, rotationPart.turnAnimation, M.FUNCTIONS.TURNOVER)
        end
        object.adsHydraulicAnimationFunctions = functions
    end
    return functions[animationName]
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

local function addAnimationConsumer(context, row, object, name, kind, manualSpeed, manualSeconds)
    local C, pump = config(), context.pump
    local isPlaying = manualSpeed ~= nil or isAnimationPlaying(object, name)
    local speed, seconds, massTonnes = manualSpeed, manualSeconds
    if manualSpeed == nil then
        speed = object.getAnimationSpeed ~= nil and number(object:getAnimationSpeed(name), 1) or 1
        seconds = getAnimationSeconds(object, name)
        if seconds ~= nil then seconds = seconds / math.max(math.abs(speed), 0.01) end
        massTonnes = (object.getTotalMass ~= nil and number(object:getTotalMass(), 0, 0)) or number(row.mass, 0, 0)
    end
    local consumer
    if kind == "tipping" then
        local A = C.ANIMATED.TIPPING
        local direction = isPlaying and speed < 0 and M.DIRECTIONS.DOWN or M.DIRECTIONS.UP
        consumer = newConsumer(row.name, M.FUNCTIONS.TIPPING, direction)
        local ratio = A.EMPTY_PRESSURE_RATIO + (A.FULL_PRESSURE_RATIO - A.EMPTY_PRESSURE_RATIO) * getTippingLoadRatio(object)
        consumer.loadPressure = ratedRelief(pump) * ratio
        consumer.required = direction == M.DIRECTIONS.DOWN and math.min(C.LOWERING_PRESSURE_BAR, ratedRelief(pump))
            or consumer.loadPressure
        if manualSpeed ~= nil then
            -- Only this bed moves. Apply the flow limit after measuring the
            -- actual stroke, even for short XML durations or a partial lever.
            consumer.manualSource = "VTC"
            local rated, source = M.getDataValue(object, "strokeFlowLpm")
            if rated ~= nil then
                consumer.demand, consumer.flowSource = rated * math.abs(speed), source
            else
                local tonnes = object.getTotalMass ~= nil and getOwnMassKg(object) / 1000 or number(row.mass, 0, 0)
                consumer.demand = math.min(tonnes * A.LITERS_PER_TONNE * math.abs(speed) * 60 / seconds,
                    C.STROKE_FLOW_MAX_LPM)
                consumer.flowSource = "estimate"
            end
        else
            consumer.demand, consumer.flowSource = resolve(object, "strokeFlowLpm",
                strokeFlow(massTonnes * A.LITERS_PER_TONNE, seconds))
        end
        consumer.loweringSpeed = math.min(math.abs(speed), 1)
        -- A single-acting tipping cylinder lowers under the body's weight.
        applyLoweringFlow(consumer, C.LOWERING_FLOW_SHARE.LIFT)
    else
        local A = C.ANIMATED.AUXILIARY[kind] or C.ANIMATED.AUXILIARY.cover
        consumer = newConsumer(row.name, M.FUNCTIONS.AUXILIARY, M.DIRECTIONS.NEUTRAL)
        consumer.required = ratedRelief(pump) * A.PRESSURE_RATIO
        consumer.demand, consumer.flowSource = strokeFlow(getOwnMassKg(object) / 1000 * A.LITERS_PER_TONNE, seconds),
            "estimate"
    end
    consumer.animation, consumer.isActive = name, isPlaying
    if manualSpeed == nil then
        consumer.protectKey, consumer.commandKey = object, name .. (speed < 0 and ":down" or ":up")
    end
    table.insert(context.consumers, consumer)
end

local function addAnimationConsumers(context, row, object)
    local idleTipping, isTipping = nil, false
    local animations = M.getHydraulicAnimations(object)
    for name, kind in pairs(animations) do
        if isAnimationPlaying(object, name) then
            addAnimationConsumer(context, row, object, name, kind)
            isTipping = isTipping or kind == "tipping"
        elseif kind == "tipping" and (idleTipping == nil or name < idleTipping) then
            idleTipping = name
        end
    end
    -- A closed tipping body still sets the speed its next command starts at.
    if idleTipping ~= nil and not isTipping then
        if object.spec_trailer ~= nil and ADS_Compat ~= nil and ADS_Compat.sampleManualTip ~= nil then
            local name, speed, seconds = ADS_Compat.sampleManualTip(context.vehicle, object, context.cache, context.manualDt)
            if name ~= nil and animations[name] == "tipping" then
                addAnimationConsumer(context, row, object, name, "tipping", speed, seconds)
                return
            end
        end
        addAnimationConsumer(context, row, object, idleTipping, "tipping")
    end
end

-- Which axle steers and how much of the machine's own mass it carries, from the
-- wheel data: wheels with a steering angle are the steered axle, the others the
-- fixed one; the centre of mass between them gives the share. Wheels and mass
-- distribution do not change after loading, so the answer is kept on the
-- vehicle. Without both axles (articulated frame, all-wheel steering, tracks)
-- the front axle steers with FRONT_AXLE_SHARE, as before.
function M.getSteeredAxle(vehicle)
    if vehicle.adsSteeredAxle ~= nil then return vehicle.adsSteeredAxle end
    local C = config().STEERING
    local axle = {position = "front", share = C.FRONT_AXLE_SHARE, source = "estimate"}
    local root = vehicle.rootNode or ((vehicle.components or {})[1] or {}).node
    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or nil
    if root ~= nil and wheels ~= nil and localToLocal ~= nil then
        local steerSum, steerCount, fixedSum, fixedCount = 0, 0, 0, 0
        for _, wheel in ipairs(wheels) do
            local physics = wheel.physics or wheel
            local node = wheel.driveNode or wheel.repr or wheel.node
            if node ~= nil then
                local _, _, z = localToLocal(node, root, 0, 0, 0)
                z = number(z, 0)
                if math.abs(number(physics.rotMax, 0)) > 0.01 or math.abs(number(physics.rotMin, 0)) > 0.01 then
                    steerSum, steerCount = steerSum + z, steerCount + 1
                else
                    fixedSum, fixedCount = fixedSum + z, fixedCount + 1
                end
            end
        end
        if steerCount > 0 and fixedCount > 0 then
            local steerZ, fixedZ = steerSum / steerCount, fixedSum / fixedCount
            if math.abs(steerZ - fixedZ) > 0.2 then
                axle.position = steerZ > fixedZ and "front" or "rear"
                axle.source = "wheels"
                local component = (vehicle.components or {})[1]
                if component ~= nil and component.node ~= nil and getCenterOfMass ~= nil then
                    local cx, cy, cz = getCenterOfMass(component.node)
                    local _, _, comZ = localToLocal(component.node, root, number(cx, 0), number(cy, 0), number(cz, 0))
                    local limits = C.STEERED_AXLE_SHARE_LIMITS
                    axle.share = number((number(comZ, 0) - fixedZ) / (steerZ - fixedZ), C.FRONT_AXLE_SHARE,
                        limits[1], limits[2])
                    axle.source = "wheels, centre of mass"
                end
            end
        end
    end
    vehicle.adsSteeredAxle = axle
    return axle
end

-- Steered axle load: the machine's own share, plus loads ahead of the front axle
-- (hitch, loader, boom) and raised rear loads, each with its lever over the other
-- axle: ahead of a front steered axle a load adds FRONT_LOAD_LEVER of itself and
-- takes FRONT_LOAD_LEVER - 1 off the rear one; a raised rear load the other way
-- round with REAR_LOAD_LEVER. A tool lowered on its skids loads neither. Returns
-- the load, the axle's rated load and the steered axle ("front"/"rear").
function M.getFrontAxleLoad(vehicle, consumers)
    local C = config().STEERING
    local ownKg = getOwnMassKg(vehicle)
    local axle = M.getSteeredAxle(vehicle)
    local frontSteers = axle.position ~= "rear"
    local baseKg = ownKg * axle.share
    local loadKg = baseKg
    for _, consumer in ipairs(consumers or {}) do
        if consumer.isFrontLoad and consumer.restsOnGround ~= true then
            local kg = number(consumer.axleLoadKg or consumer.loadKg, 0, 0)
            loadKg = loadKg + kg * (frontSteers and C.FRONT_LOAD_LEVER or -(C.FRONT_LOAD_LEVER - 1))
        elseif not consumer.isFrontLoad and consumer.functionId == M.FUNCTIONS.LIFT and consumer.isHolding == true then
            local kg = number(consumer.loadKg, 0, 0)
            loadKg = loadKg + kg * (frontSteers and -C.REAR_LOAD_LEVER or (1 + C.REAR_LOAD_LEVER))
        end
    end
    -- A loader is built to steer with its own tool full: that load ahead of the
    -- front axle belongs to the axle's rating.
    local ratedKg = ownKg * C.FRONT_AXLE_RATED_SHARE
    if frontSteers and M.getBoomCoupling(vehicle) then
        ratedKg = ratedKg + M.getDesignedBoomLoadKg(vehicle) * C.FRONT_LOAD_LEVER
    end
    return math.max(loadKg, baseKg * C.MIN_FRONT_AXLE_SHARE), math.max(ratedKg, 1), axle.position
end

-- Steering pressure from the steered axle load against its rating: RATED_PRESSURE_BAR
-- turning the rated load at standstill; moving divides it by STANDSTILL_FACTOR.
function M.getSteeringPressure(vehicle, consumers, speedKph)
    local C = config().STEERING
    local loadKg, ratedKg, position = M.getFrontAxleLoad(vehicle, consumers)
    local moving = number(number(speedKph, 0, 0) / math.max(C.FULL_SPEED_KPH, 0.1), 0, 0, 1)
    local speedFactor = 1 / (1 + (C.STANDSTILL_FACTOR - 1) * moving)
    local frameFactor = vehicle.spec_articulatedAxis ~= nil and C.ARTICULATED_FACTOR or 1
    return C.RATED_PRESSURE_BAR * loadKg / ratedKg * speedFactor * frameFactor, loadKg, ratedKg, position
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
    if hasDriveSteering(vehicle) then
        context.steering = {fullFlow = 0, rate = 0, isDriveSteering = true}
        return
    end
    local rate = number(context.steeringRate, 0, 0, C.FULL_RATE)
    local speed = vehicle.getLastSpeed ~= nil and number(vehicle:getLastSpeed(), 0, 0) or 0
    local pressure, axleKg, ratedKg, axlePosition = M.getSteeringPressure(vehicle, context.consumers, speed)
    -- The priority valve feeds the steering ahead of the valve block.
    local relief = math.min(C.RELIEF_BAR, ratedRelief(pump))
    context.steering = {fullFlow = pump.steeringFlow, pressure = pressure, relief = relief, rate = rate,
        axleKg = axleKg, ratedKg = ratedKg, axlePosition = axlePosition}
    if pump.powerSteering == false then
        -- By hand: no oil; the effort limits wheels that steer, not crawler tracks.
        local steering = context.steering
        steering.isMechanical, steering.fullFlow = true, 0
        steering.effort = pressure / math.max(C.RATED_PRESSURE_BAR, 1)
        steering.steersWheels = AdvancedDamageSystem.getVehicleCapability(vehicle, "hasWheels") == true
            and AdvancedDamageSystem.getVehicleCapability(vehicle, "hasCrawlerTracks") ~= true
        return
    end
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

-- Protection on a hitch: the cancelled raise drops the implement, the way a
-- tractor's lift control lowers an overloaded hitch. Server only: the native
-- call sends the lower event to the clients.
local function lowerProtectedHitch(consumer)
    local parent, jointDesc = consumer.jointParent, consumer.protectKey
    if parent == nil or parent.setJointMoveDown == nil or jointDesc.allowsLowering == false then return false end
    local joints = parent.spec_attacherJoints ~= nil and parent.spec_attacherJoints.attacherJoints or {}
    for jointIndex, candidate in ipairs(joints) do
        if candidate == jointDesc then
            parent:setJointMoveDown(jointIndex, true)
            return true
        end
    end
    return false
end

-- Steering speed limit (axis units / s) after the circuit solution, nil = free.
local function getSteeringLimit(steering, isRunning)
    local C = config().STEERING
    if steering ~= nil and steering.isDriveSteering then return nil, "free" end
    if steering ~= nil and steering.isMechanical then
        -- The steering box: the driver's effort, not the engine, sets the pace.
        if steering.steersWheels ~= true then return nil, "free" end
        local effort = number(steering.effort, 0, 0)
        local ratio = effort > 0 and C.MECHANICAL_FREE_EFFORT / effort or 1
        if ratio >= 1 then return nil, "free" end
        return C.FULL_RATE * math.max(ratio, C.MECHANICAL_MIN_RATE_RATIO), "mechanical"
    end
    if not isRunning then return C.FULL_RATE * C.MANUAL_RATE_RATIO, "manual" end
    local consumer = steering ~= nil and steering.consumer or nil
    if consumer == nil then return nil, "free" end
    if consumer.isSpilling then return C.FULL_RATE * C.STALL_RATE_RATIO, "stalled" end
    if consumer.demand <= 0 or consumer.delivered >= consumer.demand * 0.98 then return nil, "free" end
    local rate = steering.rate * consumer.delivered / consumer.demand
    return math.max(rate, C.FULL_RATE * C.MANUAL_RATE_RATIO), "limited"
end

local function getSnapshotShare(activeEffects, effectId)
    local effect = (activeEffects or {})[effectId]
    return number(type(effect) == "table" and effect.value, 0, 0, 1)
end

-- Steering speed left (share of FULL_RATE) for a recorded effect snapshot: the
-- flow of the main pump at rated rpm against full-rate steering. Nil when this
-- pump does not feed the steering. Same priority and floor as the live circuit.
function M.estimateSteeringRateRatio(vehicle, activeEffects)
    if ADS_Config.HYDRAULICS.SIMULATION.ENABLED ~= true or not M.hasWorkHydraulics(vehicle)
        or hasDriveSteering(vehicle) then
        return nil
    end
    local pump = M.resolvePump(vehicle)
    if pump.powerSteering == false or pump.separateSteeringPump == true
        or number(pump.steeringFlow, 0) <= 0 then
        return nil
    end
    local C = config().STEERING
    local efficiency = M.getVolumetricEfficiency(
        math.min(C.RATED_PRESSURE_BAR / math.max(number(pump.relief, 200), 1), 1),
        1, getSnapshotShare(activeEffects, "HYDRAULIC_PUMP_LEAKAGE_EFFECT"))
    local available = pump.maxFlow * efficiency
        * (1 - getSnapshotShare(activeEffects, "HYDRAULIC_PUMP_DELIVERY_LOSS"))
    if available >= pump.steeringFlow * 0.98 then return 1 end
    return math.max(available / pump.steeringFlow, C.MANUAL_RATE_RATIO)
end

function M.collectConsumers(context)
    if ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil then
        context.frontLoader = ADS_ImplementState.getAttachedFrontLoader(context.vehicle)
    end
    for index, row in ipairs(context.spec.implements or {}) do
        -- The chain is refreshed every 500 ms; a detached implement can be gone already.
        local object = (context.spec.implementObjects or {})[index]
        if object ~= nil and object.isDeleted ~= true then
            local header, capabilities = getHeaderProfile(object)
            if header == nil and row.workSource ~= nil and row.isStrokeSuppressed ~= true then
                addStrokeConsumers(context, index, row)
            end
            local jointDesc = (context.spec.implementJointDescs or {})[index]
            local isControlled = row.workSource == "jointControl"
            if jointDesc ~= nil and (jointDesc.allowsLowering ~= false or isControlled)
                and not isArmJoint(jointDesc, object) then
                addLiftConsumer(context, row, (context.spec.implementParents or {})[index], jointDesc, isControlled,
                    (context.spec.implementObjects or {})[index])
            end
            -- Keep each onboard arm in the snapshot while idle so its next
            -- command starts at the speed available to its own cylinders.
            if row.workSource ~= "cylinders" and (object == context.frontLoader
                or (object == context.vehicle and hasOwnBoom(object))) then
                addCylinderConsumer(context, row, object, (context.spec.implementParents or {})[index])
            end
            if header == nil then
                addFoldAndTurnoverConsumers(context, row, object)
                addMotorConsumer(context, row, object)
                addAnimationConsumers(context, row, object)
            elseif ADS_Headers ~= nil and ADS_Headers.getCombine(object) == context.vehicle then
                addMotorConsumer(context, row, object)
                if capabilities.hasHydraulicCylinders and not header.hydraulicCylindersUseOwnCircuit then
                    addFoldAndTurnoverConsumers(context, row, object)
                    addHeaderCylinderConsumer(context, row, object)
                    addAnimationConsumers(context, row, object)
                end
            end
        end
    end
    -- The lab runs a separate consumer so test loads share available oil and
    -- relief behavior without assuming a real actuator or a native command.
    local lab = context.vehicle.adsHydraulicLabOverrides
    if lab ~= nil and (lab.testFlowLpm or 0) > 0 then
        local consumer = newConsumer("ADS Test Lab", "labWorkload")
        consumer.demand, consumer.required = lab.testFlowLpm, lab.testPressureBar or 0
        consumer.flowSource, consumer.isActive = "lab", true
        table.insert(context.consumers, consumer)
    end
    -- Protection: a function whose command the control cancelled stays blocked
    -- until the command changes.
    local protected = context.cache.protected or {}
    context.cache.nextProtected = {}
    for _, consumer in ipairs(context.consumers) do
        if consumer.protectKey ~= nil and protected[consumer.protectKey] ~= nil
            and protected[consumer.protectKey] == consumer.commandKey then
            consumer.isBlocked, consumer.isActive = true, false
            context.cache.nextProtected[consumer.protectKey] = consumer.commandKey
        end
    end
    -- A failed valve block dumps the oil to the tank: no work function moves,
    -- the steering keeps its priority valve.
    if context.isValveFailed then
        for _, consumer in ipairs(context.consumers) do
            consumer.isDisabled, consumer.isActive = true, false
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
-- hasFlow: the pump delivers oil. Without it (dry tank, failed pump) a starved
-- stroke no longer creeps at MIN_RATIO; only lowering, which the load drives
-- with the oil already in the cylinders, keeps it. Idle consumers count by
-- their command when none of the function moves: a lift joint only counts as
-- active while it moves, so a held raise command must stop it here too, or
-- it would creep in steps (stopped -> idle -> MIN_RATIO -> moves -> stopped).
local function computeFlowRatios(consumers, remaining, hasFlow)
    local C = config().FLOW_SPEED
    local activeByFunction, largest, stalled, valveLoss, activeTotal = {}, {}, {}, {}, 0
    local raising, idleRaising = {}, {}
    for _, consumer in ipairs(consumers) do
        -- A stalled manual stroke gets no delivery. Its relief load remains
        -- in the circuit, but it cannot lock another native hitch or bed.
        if not consumer.isPriority and not (consumer.manualSource ~= nil and consumer.isStalled) then
            local id = consumer.flowGroup or consumer.functionId
            largest[id] = math.max(largest[id] or 0, consumer.potentialDemand or consumer.demand)
            if consumer.isActive ~= false then
                activeByFunction[id] = (activeByFunction[id] or 0) + consumer.demand
                activeTotal = activeTotal + consumer.demand
                if consumer.direction ~= M.DIRECTIONS.DOWN then raising[id] = true end
            elseif consumer.commandKey ~= "down" then
                idleRaising[id] = true
            end
            if (consumer.isStalled and consumer.isActive ~= false) or consumer.isBlocked or consumer.isDisabled then
                stalled[id] = true
            end
            valveLoss[id] = math.max(valveLoss[id] or 0, number(consumer.valveLoss, 0, 0, 1))
            -- All the oil leaks away (a failed cylinder): the function does not move.
            if valveLoss[id] >= 0.999 then stalled[id] = true end
        end
    end
    local ratios = {}
    for id, peak in pairs(largest) do
        local own = activeByFunction[id] or peak
        local total = activeTotal - (activeByFunction[id] or 0) + own
        local ratio = total > 0 and math.min(remaining / total, 1) or 1
        -- Oil leaking through worn spools never reaches the cylinder.
        ratio = ratio * (1 - (valveLoss[id] or 0))
        -- Moving consumers decide; with none moving, the commands of the idle ones.
        local isRaising = raising[id] or (activeByFunction[id] == nil and idleRaising[id])
        if stalled[id] or (hasFlow == false and isRaising) then
            ratio = 0
        elseif id ~= M.FUNCTIONS.MOTOR then
            ratio = math.max(ratio, C.MIN_RATIO)
        end
        ratios[id] = ratio
    end
    return ratios
end

-- Pure calculation: pump data, consumers and operating point in, state out.
-- operating = {rpm, oilTemperature, viscosityMultiplier, pumpWear (display), pumpLeakage,
-- deliveryLoss, valveLeakage, oil level/quality, oil overfill (0..1), filter clogging}
function M.solve(pump, consumers, operating)
    local C, heat = config(), ADS_Config.THERMAL.HYDRAULIC
    local ratedFlow = math.max(number(pump.maxFlow, 0, 0), 0.001)
    local viscosityRatio = M.getViscosityRatio(operating.oilTemperature, operating.viscosityMultiplier)
    local rpmRatio = number(number(operating.rpm, 0, 0) / number(pump.ratedRpm, 1, 1), 0, 0, C.MAX_RPM_RATIO)
    local relief = number(pump.relief, 200, 1)
    local state = {pumpType = pump.type, rpmRatio = rpmRatio, viscosityRatio = viscosityRatio,
        oilTemperature = operating.oilTemperature, pumpWear = number(operating.pumpWear, 0, 0, 1),
        pumpLeakage = number(operating.pumpLeakage, 0, 0, 1), deliveryLoss = number(operating.deliveryLoss, 0, 0, 1),
        valveLeakage = number(operating.valveLeakage, 0, 0, 1), nominalRelief = number(ratedRelief(pump), 200, 1),
        hitchCylinderLeakage = number(operating.hitchCylinderLeakage, 0, 0, 1),
        boomCylinderLeakage = number(operating.boomCylinderLeakage, 0, 0, 1),
        hoseLeakage = number(operating.hoseLeakage, 0, 0, 1),
        valveOpeningLoss = number(operating.valveOpeningLoss, 0, 0, 1),
        internalLeakFlow = 0, loweringHeat = 0,
        relief = relief, consumers = consumers, demandFlow = 0, deliveredFlow = 0,
        reliefFlow = 0, isReliefOpen = false}

    -- Spool leakage of each function grows with its pressure; lowering runs on
    -- the load's own weight and the steering is fed ahead of the block.
    -- The machine's own hitch cylinders leak past their pistons the same way;
    -- both paths in series: 1 - (1 - spool) x (1 - cylinder).
    for _, consumer in ipairs(consumers) do
        local leaks = not consumer.isPriority
            and consumer.functionId ~= M.FUNCTIONS.STEERING and consumer.direction ~= M.DIRECTIONS.DOWN
        local pressureShare = number(number(consumer.required, 0, 0) / state.nominalRelief, 0, 0, 1)
        local spoolLoss = leaks and state.valveLeakage * pressureShare or 0
        local cylinderLeakage = 0
        if leaks and consumer.functionId == M.FUNCTIONS.LIFT and consumer.carrier ~= nil then
            cylinderLeakage = state.hitchCylinderLeakage
        elseif leaks and consumer.functionId == M.FUNCTIONS.CYLINDERS and consumer.isOwnArm then
            cylinderLeakage = consumer.boomCylinderLeakage or state.boomCylinderLeakage
        end
        local cylinderLoss = cylinderLeakage >= 1 and 1 or cylinderLeakage * pressureShare
        -- A cracked hose sprays oil out under pressure; a burst one loses it all.
        local hoseLoss = leaks and (state.hoseLeakage >= 1 and 1 or state.hoseLeakage * pressureShare) or 0
        local internal = 1 - (1 - spoolLoss) * (1 - cylinderLoss)
        -- Spools held partly shut (weak solenoids) pass less at any pressure;
        -- the oil they hold back returns at low pressure, so it does not heat.
        local openingLoss = leaks and state.valveOpeningLoss or 0
        consumer.valveLoss = 1 - (1 - internal) * (1 - hoseLoss) * (1 - openingLoss)
        -- Only the oil that stays in the circuit (spools, pistons) heats it.
        consumer.internalLossShare = consumer.valveLoss > 0 and internal / consumer.valveLoss or 0
    end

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
        viscosityRatio, state.pumpLeakage, state.leakageFactor)
    state.coldFill = M.getSuctionFill(viscosityRatio, rpmRatio)
    state.airFill, state.filterFill, state.aeration, state.dryness = M.getOilSupplyFill(state.oilLevel,
        state.filterClogging, viscosityRatio, rpmRatio, operating.oilOverfill)
    -- The floor covers thick oil and the filter (both still pass oil); oil that
    -- is not there cannot be pumped, so the air fill stays outside it.
    state.suctionFill = math.max(state.coldFill * state.filterFill, C.OIL.MIN_TOTAL_FILL) * state.airFill
    local available = pump.maxFlow * rpmRatio * state.volumetricEfficiency * state.suctionFill
        * (1 - state.deliveryLoss)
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
        -- Worn spools pass part of the flow to the tank at the function's
        -- pressure: the cylinder gets less, the lost oil turns into heat.
        if (consumer.valveLoss or 0) > 0 and consumer.delivered > 0 then
            local leaked = consumer.delivered * consumer.valveLoss
            consumer.delivered = consumer.delivered - leaked
            local internal = consumer.internalLossShare or 1
            consumer.internalLeakFlow = leaked * internal
            state.internalLeakFlow = state.internalLeakFlow + consumer.internalLeakFlow
        else
            consumer.internalLeakFlow = 0
        end
    end
    state.flowRatios = computeFlowRatios(consumers, remaining,
        number(state.dryness, 0, 0, 1) < 1 and state.deliveryLoss < 1)
    -- Return oil comes from the loaded cylinder, not the pump supply. Joint
    -- travel and animation speed already include any imposed slowdown; booms
    -- use lever travel and the function's available speed instead.
    for _, consumer in ipairs(working) do
        if consumer.direction == M.DIRECTIONS.DOWN and not consumer.isStalled then
            local load = number(consumer.loadPressure / state.nominalRelief, 0, 0, 1)
            local speed = number(consumer.loweringSpeed, 1, 0, 1)
            if consumer.functionId == M.FUNCTIONS.CYLINDERS or consumer.loweringSpeed == nil then
                speed = speed * (state.flowRatios[consumer.flowGroup or consumer.functionId] or 1)
            end
            state.loweringHeat = math.min(state.loweringHeat + heat.LOWERING_HEAT * load ^ 3 * speed,
                heat.LOWERING_HEAT)
        end
    end
    -- Overload warning: a function in use holds against the relief valve.
    state.isOverloaded, state.isProtected = false, false
    for _, consumer in ipairs(working) do
        if consumer.isStalled then state.isOverloaded = true end
    end
    for _, consumer in ipairs(consumers) do
        if consumer.isBlocked then state.isProtected = true end
    end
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
        end
    end
    state.pumpFlow, state.pressure = pumpFlow, pressure
    -- Preserve the displacement used by cavitation/wear. Heat uses rated flow,
    -- not delivered flow: a small leak cannot cost the entire cooling budget.
    state.displacedFlow = math.max(pumpFlow, number(pump.maxFlow, 0, 0) * rpmRatio * C.VOLUMETRIC.MIN_DISPLACEMENT_SHARE)
    if rpmRatio <= 0 then
        state.pumpHeat, state.spillHeat, state.loweringHeat, state.totalHeat = 0, 0, 0, 0
        return state
    end
    local manifold, endStop = highestRequired, false
    for _, consumer in ipairs(consumers) do
        -- Heat-only observation: a commanded native end stop need not be an
        -- active stroke. Do not change the flow ratios, protection or wear.
        if consumer.heatEndStop and not consumer.isBlocked and not consumer.isDisabled then
            manifold, endStop = relief, true
        end
    end
    local pressureShare = number(math.max(manifold, pressure) / relief, 0, 0, 1)
    local displacement = number(state.displacedFlow / ratedFlow, 0, 0, 1)
    local duty = manifold > 0 and pressureShare * displacement or 0
    -- Healthy volumetric losses are in PUMP_FULL already. Charge excess
    -- leakage against displaced (pre-leak) flow, not surviving delivery.
    local leakage = M.getVolumetricEfficiency(pressureShare, viscosityRatio, 0)
        - M.getVolumetricEfficiency(pressureShare, viscosityRatio, state.pumpLeakage, state.leakageFactor)
    local swept = pump.type == M.PUMP_TYPES.GEAR and rpmRatio or math.max(displacement,
        math.min(demand / ratedFlow, rpmRatio))
    local extraLoss = heat.LEAKAGE_HEAT * leakage + C.OIL.AERATION.HEAT_FACTOR * state.aeration
    state.pumpHeat = heat.PUMP_IDLE + (heat.PUMP_FULL - heat.PUMP_IDLE) * duty
        + pressureShare * math.min(swept, 1) * extraLoss

    -- Open-centre bypass is at load-manifold pressure; outlet margin/line loss
    -- is in pump duty. A lower-pressure branch throttles the difference.
    -- External hose losses never return to the tank.
    local bypass = math.max(pumpFlow - state.deliveredFlow, 0) / ratedFlow
    local spillFactor = (state.isReliefOpen or endStop) and heat.OVERLOAD_SPILL_HEAT or heat.SPILL_HEAT
    local pressureCube = (manifold / relief) ^ 3
    local spill = bypass * pressureCube * spillFactor
    for _, consumer in ipairs(working) do
        local branchPressure = math.min(consumer.required, relief)
        local wastedShare = manifold > 0 and (1 - branchPressure / manifold) or 0
        local lost = consumer.internalLeakFlow / ratedFlow * (branchPressure / relief) ^ 3
        if consumer.heatEndStop or consumer.isSpilling then
            spill = spill + heat.OVERLOAD_SPILL_HEAT * consumer.delivered / ratedFlow * pressureCube
        else
            spill = spill + spillFactor * consumer.delivered / ratedFlow * wastedShare * pressureCube
        end
        spill = spill + heat.SPILL_HEAT * lost
    end
    state.spillHeat = math.min(spill, heat.OVERLOAD_SPILL_HEAT)
    state.totalHeat = state.pumpHeat + state.spillHeat + state.loweringHeat
    return state
end

-- ==========================================================
--                          UPDATE
-- ==========================================================

-- Boom of a recorded effect snapshot: how fast it lifts at the working load of
-- estimateWorkPerformance with a healthy supply, how well the raised load stays
-- up and how freely its joints follow the lever. Every ratio is 1 when sound.
function M.estimateBoomCondition(activeEffects)
    local function getValue(effectId)
        local effect = (activeEffects or {})[effectId]
        return number(type(effect) == "table" and effect.value, 0)
    end
    local function getShare(effectId) return getSnapshotShare(activeEffects, effectId) end
    local leakage = getShare("WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT")
    local jointSpeed = number(1 + getValue("WORK_EQUIPMENT_SPEED_MODIFIER"), 1, 0, 1)
    local backlashMs = getValue("WORK_EQUIPMENT_BACKLASH_EFFECT")
    local sticking = getShare("WORK_EQUIPMENT_STICKING_EFFECT")
    local maxBacklashMs = ADS_Config.COMPONENTS.WORK_EQUIPMENT.PINS_BUSHINGS.FAILURE_EFFECTS.BACKLASH.MAX_VALUE
    -- Play only delays the boom, so the longest delay still leaves half the bar.
    local backlashRatio = 1 - 0.5 * number(backlashMs / math.max(maxBacklashMs, 1), 0, 0, 1)
    return {
        liftRatio = (leakage >= 1 and 0 or 1 - leakage * config().REPORT_LOAD_PRESSURE_RATIO) * jointSpeed,
        holdRatio = 1 - getShare("WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"),
        jointRatio = math.min(backlashRatio, 1 - sticking, jointSpeed),
        isSeized = jointSpeed <= 0,
        hasBacklash = backlashMs > 0,
        isSticking = sticking > 0
    }
end

-- Work hydraulics of a recorded effect snapshot against the healthy machine:
-- pump flow (l/min), working pressure (bar) and the lifting speed ratios of the
-- machine's own hitch and boom (nil without one). Solved by the live circuit
-- under fixed, comparable conditions: rated rpm, warm fresh oil at full level,
-- one function lifting at REPORT_LOAD_PRESSURE_RATIO.
function M.estimateWorkPerformance(vehicle, activeEffects)
    if not M.hasWorkHydraulics(vehicle) then return nil end
    local C, pump = config(), M.resolvePump(vehicle)
    local healthy = {rpm = pump.ratedRpm, oilTemperature = C.OIL.REFERENCE_TEMPERATURE}
    local function getShare(effectId) return getSnapshotShare(activeEffects, effectId) end
    local function getSpeedScale(effectId)
        local effect = (activeEffects or {})[effectId]
        return number(1 + number(type(effect) == "table" and effect.value, 0), 1, 0, 1)
    end
    local recorded = {rpm = healthy.rpm, oilTemperature = healthy.oilTemperature,
        pumpLeakage = getShare("HYDRAULIC_PUMP_LEAKAGE_EFFECT"),
        deliveryLoss = getShare("HYDRAULIC_PUMP_DELIVERY_LOSS"),
        valveLeakage = getShare("HYDRAULIC_VALVE_LEAKAGE_EFFECT"),
        valveOpeningLoss = getShare("HYDRAULIC_VALVE_OPENING_LOSS"),
        hoseLeakage = getShare("HYDRAULIC_HOSE_LEAKAGE_EFFECT"),
        hitchCylinderLeakage = getShare("HITCH_CYLINDER_LEAKAGE_EFFECT"),
        boomCylinderLeakage = getShare("WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT")}
    local function solve(functionId, demand, operating)
        local consumer = newConsumer(nil, functionId, M.DIRECTIONS.UP)
        consumer.isActive, consumer.demand = true, demand
        consumer.required = pump.relief * C.REPORT_LOAD_PRESSURE_RATIO
        consumer.carrier, consumer.isOwnArm = "rear", functionId == M.FUNCTIONS.CYLINDERS
        local state = M.solve(pump, {consumer}, operating)
        return state.availableFlow, state.flowRatios[functionId] or 0
    end
    -- A failed block or a burst hose drops the pressure of every work function.
    local holdsPressure = getShare("HYDRAULIC_VALVE_BLOCK_FAILED") < 1 and recorded.hoseLeakage < 1
    -- Slows every function, only without the simulation or in older records.
    local speedScale = holdsPressure and getSpeedScale("HYDRAULIC_SPEED_MODIFIER") or 0
    local function getLiftRatio(functionId, demand, modifierId)
        local _, nominal = solve(functionId, demand, healthy)
        local _, current = solve(functionId, demand, recorded)
        return number(current / math.max(nominal, 0.001), 1, 0, 1) * speedScale * getSpeedScale(modifierId)
    end

    local nominalFlow = solve(M.FUNCTIONS.LIFT, pump.maxFlow, healthy)
    local flow = solve(M.FUNCTIONS.LIFT, pump.maxFlow, recorded)
    local result = {nominalFlow = pump.maxFlow, nominalPressure = pump.relief,
        flowRatio = number(flow / math.max(nominalFlow, 0.001), 1, 0, 1),
        pressureRatio = holdsPressure and 1 - getShare("HYDRAULIC_RELIEF_PRESSURE_LOSS") or 0}
    local hitches = M.getOwnHitches(vehicle)
    if hitches.rear or hitches.front then
        local capacityKg = hitches.rear and pump.rearLift or pump.frontLift
        result.hitchRatio = getLiftRatio(M.FUNCTIONS.LIFT,
            strokeFlow(capacityKg / 1000 * C.HITCH_CYLINDER_LITERS_PER_TONNE, C.MIN_STROKE_SECONDS),
            "HITCH_SPEED_MODIFIER")
    end
    if hasOwnBoom(vehicle) then
        result.boomRatio = getLiftRatio(M.FUNCTIONS.CYLINDERS, pump.boomFlow, "WORK_EQUIPMENT_SPEED_MODIFIER")
    end
    return result
end

function M.isAvailable(vehicle)
    return ADS_Config.HYDRAULICS.SIMULATION.ENABLED == true
        and vehicle ~= nil and vehicle.isServer == true
        and M.hasWorkHydraulics(vehicle)
end

local function getCache(spec)
    spec.hydraulicSimCache = spec.hydraulicSimCache
        or {jointAlpha = {}, toolHeight = {}, stalledCommands = {}, reliefSeconds = 0}
    return spec.hydraulicSimCache
end

-- Instrument precision also bounds network updates: tenths of l/min, whole bar.
-- Keep the simulation's unrounded values for physics and heat calculations.
local function updateReadings(vehicle, state)
    local spec = vehicle.spec_AdvancedDamageSystem
    local previous = spec.hydraulicReadings
    local flow, pressure, demand
    local flowWarning, pressureWarning = false, false
    if state ~= nil then
        flow = state.isRunning and math.floor(number(state.pumpFlow, 0, 0, 6553.5) * 10 + 0.5) or 0
        demand = state.isRunning and math.floor(number(state.demandFlow, 0, 0, 6553.5) * 10 + 0.5) or 0
        pressure = state.isRunning and math.floor(number(state.pressure, 0, 0, 65535) + 0.5) or 0
        local ratio = number(config().READINGS_WARNING_RATIO, 0.85, 0, 1)
        local maxFlow = number(state.pump ~= nil and state.pump.maxFlow, 0, 0)
        local relief = number(state.relief, 0, 0)
        -- A fixed-displacement open-centre pump normally circulates its full
        -- delivery even without demand, so high flow alone is not a warning.
        flowWarning = state.pump ~= nil and state.pump.type == M.PUMP_TYPES.LOAD_SENSING
            and maxFlow > 0 and flow / 10 > maxFlow * ratio
        pressureWarning = relief > 0 and pressure > relief * ratio
    end
    if (previous == nil and state == nil)
        or (previous ~= nil and previous.flow == flow and previous.pressure == pressure
            and previous.demand == demand and previous.flowWarning == flowWarning and previous.pressureWarning == pressureWarning) then
        return
    end
    spec.hydraulicReadings = state ~= nil and {flow = flow, pressure = pressure, demand = demand,
        flowWarning = flowWarning, pressureWarning = pressureWarning} or nil

    local synced = spec._lastSyncedHydraulicReadings
    local shouldRaiseDirty = false
    if synced == nil or state == nil then
        shouldRaiseDirty = (synced ~= nil) or (state ~= nil)
    elseif synced.flowWarning ~= flowWarning or synced.pressureWarning ~= pressureWarning then
        shouldRaiseDirty = true
    elseif (synced.flow == 0) ~= (flow == 0)
        or (synced.pressure == 0) ~= (pressure == 0)
        or (synced.demand == 0) ~= (demand == 0) then
        shouldRaiseDirty = true
    elseif vehicle.getIsControlled == nil or vehicle:getIsControlled() == true then
        if math.abs(flow - synced.flow) >= 5
            or math.abs(pressure - synced.pressure) >= 2
            or math.abs(demand - synced.demand) >= 5 then
            shouldRaiseDirty = true
        end
    end

    if shouldRaiseDirty then
        spec._lastSyncedHydraulicReadings = spec.hydraulicReadings
        raiseReadingsDirty(vehicle)
    end
end

-- The start of the amber band also sets the analog needle's scale.
function M.getOilTemperatureState(temperature, separate)
    local overheat = ADS_Config.FACTORS.HYDRAULIC_OVERHEAT
    local limits = separate and overheat.SEPARATE or overheat.SHARED
    local temperatureState
    if temperature ~= nil and temperature > -90 then
        if temperature >= overheat.INDICATOR_CRITICAL_TEMPERATURE then
            temperatureState = "CRITICAL"
        elseif temperature >= limits.TEMPERATURE_THRESHOLD then
            temperatureState = "WARNING"
        elseif temperature < ADS_Config.FACTORS.COLD_HYDRAULIC_OIL.TEMPERATURE_THRESHOLD then
            temperatureState = "COOL"
        end
    end
    return temperatureState, limits.TEMPERATURE_THRESHOLD
end

-- Current pump outlet pressure, not the pressure trapped behind individual
-- valves. Oil temperature already travels through ADS_Thermal's stream.
-- Returns the three readings, their warning flags and the oil temperature state.
function M.getReadings(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local readings = spec ~= nil and spec.hydraulicReadings or nil
    if readings == nil then return nil end
    local separate = M.hasSeparateCircuit(vehicle) and spec.hydraulicOilTemperature ~= nil
    local temperature = separate and spec.hydraulicOilTemperature or spec.transmissionTemperature
    local temperatureState = M.getOilTemperatureState(temperature, separate)
    local temperatureWarning = temperatureState == "WARNING" or temperatureState == "CRITICAL"
    return temperature, readings.flow / 10, readings.pressure,
        temperatureWarning, readings.flowWarning == true, readings.pressureWarning == true, temperatureState
end

-- Flow requested by the functions in use (l/min), in instrument precision.
function M.getDemandReading(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local readings = spec ~= nil and spec.hydraulicReadings or nil
    return readings ~= nil and (readings.demand or 0) / 10 or nil
end

function M.writeReadings(vehicle, streamId)
    local readings = vehicle.spec_AdvancedDamageSystem.hydraulicReadings
    if streamWriteBool(streamId, readings ~= nil) then
        streamWriteUIntN(streamId, readings.flow, 16)
        streamWriteUIntN(streamId, readings.pressure, 16)
        streamWriteUIntN(streamId, readings.demand or 0, 16)
        streamWriteBool(streamId, readings.flowWarning == true)
        streamWriteBool(streamId, readings.pressureWarning == true)
    end
    local lab = vehicle.adsHydraulicLabOverrides
    if streamWriteBool(streamId, lab ~= nil) then
        for _, field in ipairs(LAB_FIELDS) do
            local value = lab[field.id]
            if streamWriteBool(streamId, value ~= nil) then
                streamWriteFloat32(streamId, value)
            end
        end
    end
end

function M.readReadings(vehicle, streamId)
    local readings
    if streamReadBool(streamId) then
        readings = {flow = streamReadUIntN(streamId, 16), pressure = streamReadUIntN(streamId, 16),
            demand = streamReadUIntN(streamId, 16)}
        readings.flowWarning = streamReadBool(streamId)
        readings.pressureWarning = streamReadBool(streamId)
    end
    vehicle.spec_AdvancedDamageSystem.hydraulicReadings = readings
    local lab
    if streamReadBool(streamId) then
        lab = {}
        for _, field in ipairs(LAB_FIELDS) do
            if streamReadBool(streamId) then
                lab[field.id] = streamReadFloat32(streamId)
            end
        end
    end
    vehicle.adsHydraulicLabOverrides = lab
end

-- ----------------------------------------------------------
--                   SPEED FROM FLOW (SYNCED)
-- ----------------------------------------------------------

local function getStepCount()
    return math.min(math.max(math.floor(number(config().FLOW_SPEED.STEPS, 20, 1)), 1), 2 ^ FLOW_STEP_BITS - 1)
end

-- Server: stores the quantized ratios and, when they changed, sends them with
-- the vehicle state group. nil means unrestricted.
local function setFlowSteps(vehicle, spec, ratios, isColdLimited, isOverloaded, isProtected)
    local count = getStepCount()
    local steps = {}
    local changed = (spec.hydraulicColdLimited == true) ~= (isColdLimited == true)
        or (spec.hydraulicOverloaded == true) ~= (isOverloaded == true)
        or (spec.hydraulicProtected == true) ~= (isProtected == true)
    spec.hydraulicColdLimited = isColdLimited == true
    spec.hydraulicOverloaded = isOverloaded == true
    spec.hydraulicProtected = isProtected == true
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
    if spec.adsDirtyFlag_vehicleState ~= nil then
        spec.adsSyncRevision_vehicleState = (spec.adsSyncRevision_vehicleState or 0) + 1
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_vehicleState)
    end
end

-- Speed ratio 0..1 of a function (lift, fold, plowRotation, cylinders, motor)
-- of the vehicle's pump; clients read the synchronized value.
function M.getFlowRatio(vehicle, functionId, arm)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if arm ~= nil then
        -- Cylindered speed is applied on the server. Native tool positions
        -- replicate, so object-specific flow does not need its own stream.
        local state = spec ~= nil and spec.hydraulicState or nil
        local ratios = state ~= nil and state.flowRatios or nil
        return ratios ~= nil and ratios[arm] or 1
    end
    local steps = spec ~= nil and spec.hydraulicFlowSteps or nil
    if steps == nil then return 1 end
    local index = FLOW_INDEX[functionId]
    if index == nil then return 1 end
    local count = getStepCount()
    return number(steps[index], count, 0) / count
end

-- Same layout in the full and the update stream: one value per function, then
-- the cold oil, overload and protection flags.
function M.writeFlowSteps(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local steps, count = spec.hydraulicFlowSteps, getStepCount()
    for index = 1, #FLOW_FUNCTIONS do
        streamWriteUIntN(streamId, steps ~= nil and number(steps[index], count, 0, count) or count, FLOW_STEP_BITS)
    end
    streamWriteBool(streamId, spec.hydraulicColdLimited == true)
    streamWriteBool(streamId, spec.hydraulicOverloaded == true)
    streamWriteBool(streamId, spec.hydraulicProtected == true)
end

function M.readFlowSteps(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local steps = {}
    for index = 1, #FLOW_FUNCTIONS do steps[index] = streamReadUIntN(streamId, FLOW_STEP_BITS) end
    spec.hydraulicFlowSteps = steps
    spec.hydraulicColdLimited = streamReadBool(streamId)
    spec.hydraulicOverloaded = streamReadBool(streamId)
    spec.hydraulicProtected = streamReadBool(streamId)
end

-- True while the control keeps a cancelled overloaded command blocked.
function M.getIsProtected(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    return spec ~= nil and spec.hydraulicProtected == true
end

-- True while a function in use holds against the relief valve (too heavy);
-- clients read the synchronized flag.
function M.getIsOverloaded(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    return spec ~= nil and spec.hydraulicOverloaded == true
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

-- Lowers the working speed limit of the machine or implement whose hydraulic
-- motor is short of flow. Server only.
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
            local objectLimit
            if object ~= vehicle then
                objectLimit = object:getSpeedLimit(true)
            elseif object:doCheckSpeedLimit() then
                -- The full getter would re-enter this hook and include other implements' limits.
                objectLimit = object:getRawSpeedLimit()
                local damage = object:getVehicleDamage()
                if damage > 0 then
                    objectLimit = objectLimit * (1 - damage * Vehicle.DAMAGED_SPEEDLIMIT_REDUCTION)
                end
            end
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
    if steer ~= nil and steer.isDriveSteering then return axisSide end
    if steer == nil then
        steer = {wanted = 0, time = 0}
        spec.hydraulicSteering = steer
    end
    local C = config().STEERING
    local previous = number(steer.axis, axisSide, -1, 1)
    local gap = axisSide - previous
    local isAiActive = vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true
    local isFree = steer.maxRate == nil or isAiActive
    -- Wheels held back catch up at the full rate once the flow returns, instead
    -- of jumping to the input; then they follow it directly again.
    local isCatchingUp = steer.isCatchingUp == true and not isAiActive
    -- Free wheels count the travel made; held-back wheels still ask to close the
    -- gap at up to the full rate every frame.
    local asked = (isFree and not isCatchingUp) and math.abs(gap) or math.min(math.abs(gap), C.FULL_RATE * seconds)
    steer.wanted = number(steer.wanted, 0, 0) + asked
    steer.time = number(steer.time, 0, 0) + seconds
    local rate = (not isFree and steer.maxRate) or (isCatchingUp and C.FULL_RATE) or nil
    if rate == nil then
        steer.axis = axisSide
    else
        local step = rate * seconds
        steer.axis = previous + math.min(math.max(gap, -step), step)
    end
    steer.isCatchingUp = not isAiActive and math.abs(axisSide - steer.axis) > 0.001
    return steer.axis
end

-- ----------------------------------------------------------
--                          SOUND
-- ----------------------------------------------------------

-- Starving pump on every client: low oil makes the pump draw air (an uneven
-- whine that comes and goes), a dry pickup a steady harsh one, a clogged suction
-- filter adds to it. Read from the synchronized consumables and the engine
-- speed, so it needs no extra network data and also sounds when nothing is
-- used: the pump turns with the engine. 0..1 intensity.
function M.getStarvationNoise(vehicle, rpmRatio)
    local spec = vehicle.spec_AdvancedDamageSystem
    local S = config().SOUND.STARVATION
    local level, _, clogging, overfill = getOilCondition(vehicle, spec)
    -- Reference viscosity: the temperature is not needed to hear the air.
    local airFill, filterFill, _, dryness = M.getOilSupplyFill(level, clogging, 1, rpmRatio, overfill)
    local loss = 1 - airFill * filterFill
    local intensity = number((loss - S.START_LOSS) / math.max(S.FULL_LOSS - S.START_LOSS, 0.001), 0, 0, 1)
    return intensity, dryness
end

local function getPumpSoundData(vehicle, spec)
    -- A script reload in a running game leaves the old cache (the pump type
    -- string) behind; rebuild it then.
    if type(spec.hydraulicSoundPump) ~= "table" then
        -- Read once: catalog and XML data are the same on every machine.
        local pump = M.resolvePump(vehicle)
        spec.hydraulicSoundPump = {type = pump.type, ratedRpm = number(pump.ratedRpm, 2200, 1),
            hasPump = ADS_Config.HYDRAULICS.SIMULATION.ENABLED == true
                and AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") == true
                and ADS_Components.hasComponent(vehicle, "mainHydraulicPump")}
    end
    return spec.hydraulicSoundPump
end

local function stopLoop(vehicle, id, timeKey, idKey)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec[timeKey] ~= nil then
        ADS_Audio.updateLoop(vehicle, spec[idKey] or id, {active = false})
        spec[timeKey], spec[idKey] = nil, nil
    end
end

-- Runs in the specialization timer (100 ms) on every client.
function M.updateSound(vehicle, dt)
    if ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isClient or ADS_Audio == nil or ADS_Audio.updateLoop == nil then return end
    local C = config().SOUND
    local seconds = number(dt, 0, 0) / 1000
    local pumpData = getPumpSoundData(vehicle, spec)
    local isRunning = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()

    -- Overload: the relief valve squeal of an open-centre pump or the strained
    -- hiss of a load-sensing pump at cut-off, a little louder and higher the
    -- longer the load is held.
    local overloaded = M.getIsOverloaded(vehicle) and isRunning
    local id = pumpData.type == M.PUMP_TYPES.LOAD_SENSING and "vehicle.hydraulicPumpStrain"
        or "vehicle.hydraulicReliefValve"
    if not overloaded then
        stopLoop(vehicle, id, "hydraulicSoundTime", "hydraulicSoundId")
    else
        spec.hydraulicSoundTime = (spec.hydraulicSoundTime or 0) + seconds
        spec.hydraulicSoundId = id
        local rise = number(spec.hydraulicSoundTime / math.max(C.RISE_SECONDS, 0.1), 0, 0, 1)
        ADS_Audio.updateLoop(vehicle, id, {loops = 0,
            volumeScale = C.START_VOLUME + (1 - C.START_VOLUME) * rise,
            pitch = C.PITCH_RISE * rise})
    end

    -- Starving pump: louder with the air it draws and the engine speed, higher
    -- with the speed and when dry. Drawn air comes and goes, so the volume
    -- wavers; a dry pump whines steadily. The overload sound takes precedence.
    local S, starveId = C.STARVATION, "vehicle.hydraulicPumpStarving"
    local base, volume, pitch = 0, 0, 0
    local debug = spec.hydraulicStarveDebug or {}
    spec.hydraulicStarveDebug = debug
    debug.isRunning, debug.hasPump, debug.rpmRatio, debug.intensity, debug.dryness =
        isRunning == true, pumpData.hasPump == true, 0, 0, 0
    if isRunning and pumpData.hasPump then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local rpm = motor ~= nil and motor.getLastModulatedMotorRpm ~= nil and motor:getLastModulatedMotorRpm() or 0
        local rpmRatio = number(number(rpm, 0, 0) / pumpData.ratedRpm, 0, 0, 1)
        local intensity, dryness = M.getStarvationNoise(vehicle, rpmRatio)
        debug.rpmRatio, debug.intensity, debug.dryness = rpmRatio, intensity, dryness
        if intensity > 0 then
            local t = (spec.hydraulicStarveTime or 0) + seconds
            spec.hydraulicStarveTime = t
            local wave = 0.5 + 0.5 * math.sin(t * S.WAVER_HZ_A * 2 * math.pi) * math.sin(t * S.WAVER_HZ_B * 2 * math.pi)
            local waver = 1 - S.WAVER_DEPTH * (1 - dryness) * wave
            base = intensity * (S.IDLE_VOLUME + (1 - S.IDLE_VOLUME) * rpmRatio)
                * (overloaded and S.OVERLOAD_DUCK or 1)
            volume = base * waver
            pitch = S.RPM_PITCH * (rpmRatio - 1) + S.DRY_PITCH * dryness
        end
    end
    debug.base, debug.volume, debug.pitch = base, volume, pitch
    -- On/off from the steady level: the waver must not restart the loop.
    if base < S.MIN_VOLUME then
        if spec.hydraulicStarveTime ~= nil then
            ADS_Audio.updateLoop(vehicle, starveId, {active = false})
            spec.hydraulicStarveTime = nil
        end
        return
    end
    ADS_Audio.updateLoop(vehicle, starveId, {loops = 0, volumeScale = volume, pitch = pitch})
end

-- One console line on the starving-pump sound of this client (ads_hydraulicSim).
function M.getStarvationSoundDebug(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local d = spec ~= nil and spec.hydraulicStarveDebug or nil
    if not vehicle.isClient then return "starving-pump sound: not a client" end
    if d == nil then return "starving-pump sound: not updated yet" end
    local loaded = spec.samples ~= nil and spec.samples.hydraulicPumpStarving ~= nil
    local playing = ADS_Audio ~= nil and ADS_Audio.isPlaying ~= nil
        and ADS_Audio.isPlaying(vehicle, "vehicle.hydraulicPumpStarving") == true
    return string.format("starving-pump sound: engine %s | pump %s | rpm %.0f%% | intensity %.2f | dry %.2f | base %.2f, volume %.2f, pitch %+.2f | sample %s, playing %s",
        tostring(d.isRunning), tostring(d.hasPump), (d.rpmRatio or 0) * 100, d.intensity or 0, d.dryness or 0,
        d.base or 0, d.volume or 0, d.pitch or 0, loaded and "loaded" or "MISSING", tostring(playing))
end

-- Localization key of the flow warning to show the driver, or nil. An overload
-- (a load held against the relief valve) warns first: nothing moves until the
-- command is released. Motor implements (seeders) warn because their working
-- speed is limited; thick cold
-- oil warns because raising the engine speed does not help. Slow strokes alone
-- are visible and need no message. Uses the synchronized values, so it works
-- on every client.
function M.getFlowWarning(vehicle)
    local C = config().FLOW_SPEED
    if M.getIsOverloaded(vehicle) then return "ads_spec_hydraulic_overload" end
    if M.getIsProtected(vehicle) then return "ads_spec_hydraulic_protection" end
    local motorRatio = M.getFlowRatio(vehicle, M.FUNCTIONS.MOTOR)
    if motorRatio <= C.MOTOR_STOP_RATIO then return "ads_spec_hydraulic_flow_critical" end
    if M.getIsColdLimited(vehicle) then return "ads_spec_hydraulic_oil_cold" end
    if motorRatio < C.MOTOR_FULL_RATIO then return "ads_spec_hydraulic_flow_low_motor" end
    return nil
end

-- ==========================================================
--                       AUTO-THROTTLE
-- ==========================================================

local function isAutoThrottleMotorOn(vehicle)
    if vehicle == nil or vehicle.getIsMotorStarted == nil or vehicle:getIsMotorStarted() ~= true then
        return false
    end
    if vehicle.getMotorState ~= nil and MotorState ~= nil and MotorState.ON ~= nil then
        return vehicle:getMotorState() == MotorState.ON
    end
    return true
end

local function isManualTransmissionType(transmissionType)
    return transmissionType == "manual" or transmissionType == "manual_powershift"
end

-- Pure target RPM calculation from the solved hydraulic circuit, motor limits
-- and vehicle context. Returns targetRpm (0 when idle suffices or inhibited)
-- and a diagnostic table.
function M.computeAutoThrottleTarget(pump, state, motorLimits, context)
    local C = config()
    local AT = C.AUTO_THROTTLE or {}
    local mode = (context ~= nil and context.mode)
        or (pump ~= nil and pump.autoThrottle)
        or M.AUTO_THROTTLE_MODES.NONE
    local info = {
        mode = mode,
        active = false,
        reason = "disabled",
        workDemand = 0,
        totalDemand = 0,
        maxAllowedRpm = 0,
        coldCapRpm = 0,
        targetRpm = 0
    }
    if AT.ENABLED ~= true or mode == M.AUTO_THROTTLE_MODES.NONE then
        return 0, info
    end
    if state == nil or state.isRunning ~= true then
        info.reason = "engine_off"
        return 0, info
    end
    if number(state.dryness, 0, 0, 1) >= 0.5 then
        info.reason = "dry_tank"
        return 0, info
    end

    local workDemand, priorityDemand = 0, 0
    for _, consumer in ipairs(state.consumers or {}) do
        if consumer.isActive ~= false and not consumer.isStalled
            and not consumer.isBlocked and not consumer.isDisabled then
            local demand = number(consumer.demand, 0, 0)
            if consumer.isPriority == true then
                priorityDemand = priorityDemand + demand
            else
                workDemand = workDemand + demand
            end
        end
    end
    info.workDemand = workDemand
    info.totalDemand = workDemand + priorityDemand

    context = context or {}
    if mode == M.AUTO_THROTTLE_MODES.STEPPED
        and isManualTransmissionType(context.transmissionType)
        and context.isNeutralOrClutched ~= true
        and number(context.speedKmh, 0, 0) > number(AT.STATIONARY_MAX_KMH, 1.5, 0) then
        info.reason = "moving_manual"
        return 0, info
    end

    motorLimits = motorLimits or {}
    local ratedRpm = number(pump ~= nil and pump.ratedRpm, 2200, 1)
    local minRpm = number(motorLimits.minRpm, 800, 0)
    local maxRpm = number(motorLimits.maxRpm, ratedRpm, minRpm)
    local rpmLimit = math.min(maxRpm, number(motorLimits.rpmLimit, maxRpm, minRpm))
    local maxRatio = number(AT.MAX_RPM_RATIO, 0.85, 0.1, 1.1)
    local coldRatio = number(AT.COLD_MAX_RPM_RATIO, 0.50, 0.1, maxRatio)
    local COLD = C.OIL.COLD
    local coldSpan = math.max(COLD.MIN_FILL_VISCOSITY_RATIO - COLD.FULL_FILL_VISCOSITY_RATIO, 0.001)
    local coldThickness = number((number(state.viscosityRatio, 1) - COLD.FULL_FILL_VISCOSITY_RATIO) / coldSpan, 0, 0, 1)
    local coldCapRpm = ratedRpm * (maxRatio - (maxRatio - coldRatio) * coldThickness)
    local maxAllowedRpm = math.min(ratedRpm * maxRatio, coldCapRpm, rpmLimit)
    info.coldCapRpm = coldCapRpm
    info.maxAllowedRpm = maxAllowedRpm

    if mode == M.AUTO_THROTTLE_MODES.PROPORTIONAL then
        if workDemand < number(AT.MIN_WORK_DEMAND_LPM, 6.0, 0) then
            info.reason = "idle"
            return 0, info
        end
        local baseLeakage = number(C.VOLUMETRIC.BASE_LEAKAGE, 0.05, 0, 0.5)
        local effectiveRatedFlow = math.max(number(pump ~= nil and pump.maxFlow, 0, 0) * (1 - baseLeakage), 1)
        local desiredRpm = (info.totalDemand * number(AT.FLOW_MARGIN, 1.10, 1) / effectiveRatedFlow) * ratedRpm
        local targetRpm = math.min(desiredRpm, maxAllowedRpm)
        if targetRpm <= minRpm + 1 then
            info.reason = "idle_sufficient"
            return 0, info
        end
        info.active = true
        info.targetRpm = targetRpm
        info.reason = (coldThickness > 0 and desiredRpm > coldCapRpm + 1) and "cold_limited" or "demand"
        return targetRpm, info
    end

    if workDemand < number(AT.STEPPED_MIN_DEMAND_LPM, 8.0, 0) then
        info.reason = "idle"
        return 0, info
    end
    local desiredRpm = ratedRpm * number(AT.STEPPED_RPM_RATIO, 0.68, 0.1, 1.0)
    local targetRpm = math.min(desiredRpm, maxAllowedRpm)
    if targetRpm <= minRpm + 1 then
        info.reason = "idle_sufficient"
        return 0, info
    end
    info.active = true
    info.targetRpm = targetRpm
    info.reason = (coldThickness > 0 and desiredRpm > coldCapRpm + 1) and "cold_limited" or "stepped"
    return targetRpm, info
end

local function updateAutoThrottleSnapshot(vehicle, spec, pump, state, motor, isRunning)
    local AT = config().AUTO_THROTTLE or {}
    local motorStateOk = isRunning and isAutoThrottleMotorOn(vehicle)
    local effectiveMode, effectiveSource = M.getEffectiveAutoThrottleMode(vehicle, pump)
    local motorLimits = {
        minRpm = motor ~= nil and number(motor.minRpm, 800, 0) or 800,
        maxRpm = motor ~= nil and number(motor.maxRpm, pump.ratedRpm, 1) or pump.ratedRpm,
        rpmLimit = motor ~= nil and number(motor.rpmLimit, math.huge, 1) or math.huge
    }
    local transmissionType = nil
    if effectiveMode == M.AUTO_THROTTLE_MODES.STEPPED
        and ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getTransmissionType ~= nil
        and VehicleMotor ~= nil then
        transmissionType = ADS_VehicleProfile.getTransmissionType(vehicle)
    end
    local speedKmh = vehicle.getLastSpeed ~= nil and number(vehicle:getLastSpeed(), 0, 0) or 0
    local isNeutralOrClutched = motor ~= nil
        and ((motor.getIsInNeutral ~= nil and motor:getIsInNeutral() == true)
            or (motor.getManualClutchPedal ~= nil and number(motor:getManualClutchPedal(), 0, 0) > 0.5))
    local targetRpm, info = M.computeAutoThrottleTarget(pump, motorStateOk and state or nil, motorLimits, {
        mode = effectiveMode,
        transmissionType = transmissionType,
        speedKmh = speedKmh,
        isNeutralOrClutched = isNeutralOrClutched
    })
    state.autoThrottle = info

    local at = spec.hydraulicAutoThrottle
    if at == nil then
        at = {holdSeconds = 0, heldRpm = 0, targetRpm = 0, currentRpm = 0}
        spec.hydraulicAutoThrottle = at
    end
    at.mode = info.mode
    at.source = effectiveSource
    at.reason = info.reason
    at.workDemand = info.workDemand
    at.totalDemand = info.totalDemand
    at.maxAllowedRpm = info.maxAllowedRpm
    at.coldCapRpm = info.coldCapRpm
    at.requestedRpm = targetRpm

    if not motorStateOk or info.mode == M.AUTO_THROTTLE_MODES.NONE then
        at.holdSeconds, at.heldRpm, at.targetRpm, at.currentRpm = 0, 0, 0, 0
    elseif info.reason == "dry_tank" or info.reason == "moving_manual" then
        at.holdSeconds, at.heldRpm, at.targetRpm = 0, 0, 0
    elseif targetRpm > 0 then
        at.targetRpm = targetRpm
        at.heldRpm = targetRpm
        at.holdSeconds = number(AT.HOLD_SECONDS, 2.0, 0)
    end
end

-- Per-frame smooth RPM ramp on the server (called from VehicleMotor.update).
-- Returns the active boost RPM floor (> 0) or 0 when inactive.
function M.updateAutoThrottleRpm(vehicle, motor, dt)
    if vehicle == nil or vehicle.isServer ~= true or motor == nil then
        return 0
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local at = spec ~= nil and spec.hydraulicAutoThrottle or nil
    if at == nil or at.mode == nil or at.mode == M.AUTO_THROTTLE_MODES.NONE then
        return 0
    end
    if not isAutoThrottleMotorOn(vehicle) then
        at.currentRpm, at.targetRpm, at.heldRpm, at.holdSeconds = 0, 0, 0, 0
        return 0
    end

    local AT = config().AUTO_THROTTLE or {}
    local minRpm = number(motor.minRpm, 800, 0)
    local maxRpm = math.min(number(motor.maxRpm, 2200, minRpm), number(motor.rpmLimit, math.huge, minRpm))
    local seconds = number(dt, 0, 0) / 1000

    if (at.requestedRpm or 0) > minRpm then
        at.targetRpm = math.min(at.requestedRpm, maxRpm)
    elseif (at.holdSeconds or 0) > 0 and (at.heldRpm or 0) > minRpm then
        at.holdSeconds = math.max(at.holdSeconds - seconds, 0)
        at.targetRpm = math.min(at.heldRpm, maxRpm)
        if at.holdSeconds <= 0 then
            at.heldRpm = 0
            at.targetRpm = 0
        end
    else
        at.targetRpm = 0
    end

    local desired = at.targetRpm > minRpm and at.targetRpm or minRpm
    if (at.currentRpm or 0) < minRpm then
        at.currentRpm = minRpm
    end
    if desired > at.currentRpm then
        local currentMotorRpm = math.min(number(motor.lastMotorRpm, minRpm, minRpm, maxRpm), desired)
        local startRpm = math.max(at.currentRpm, currentMotorRpm)
        at.currentRpm = math.min(startRpm + number(AT.RAMP_UP_RPM_PER_SEC, 1400, 1) * seconds, desired)
    elseif desired < at.currentRpm then
        at.currentRpm = math.max(at.currentRpm - number(AT.RAMP_DOWN_RPM_PER_SEC, 800, 1) * seconds, desired)
    end

    if at.currentRpm <= minRpm + 0.5 and at.targetRpm <= minRpm then
        at.currentRpm = 0
        return 0
    end
    if vehicle.raiseActive ~= nil then
        vehicle:raiseActive()
    end
    return at.currentRpm
end

function M.getAutoThrottleRpm(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local at = spec ~= nil and spec.hydraulicAutoThrottle or nil
    if at == nil or at.mode == nil or at.mode == M.AUTO_THROTTLE_MODES.NONE then
        return 0
    end
    return number(at.currentRpm, 0, 0)
end

function M.getAutoThrottleState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.hydraulicAutoThrottle or nil
end

function M.installMotorHooks()
    if M._motorHooksInstalled or VehicleMotor == nil or Utils == nil or Utils.overwrittenFunction == nil then
        return
    end
    if VehicleMotor.getRequiredMotorRpmRange ~= nil then
        VehicleMotor.getRequiredMotorRpmRange = Utils.overwrittenFunction(
            VehicleMotor.getRequiredMotorRpmRange,
            function(self, superFunc)
                local minRpm, maxRpm = superFunc(self)
                local vehicle = self.vehicle
                if vehicle ~= nil and vehicle.isServer == true then
                    local boostRpm = M.getAutoThrottleRpm(vehicle)
                    if boostRpm > 0 then
                        local clampedMax = maxRpm or number(self.maxRpm, boostRpm, 0)
                        local target = math.min(boostRpm, clampedMax)
                        if target > (minRpm or 0) then
                            minRpm = target
                        end
                    end
                end
                return minRpm, maxRpm
            end
        )
    end
    if VehicleMotor.setLastRpm ~= nil then
        VehicleMotor.setLastRpm = Utils.overwrittenFunction(
            VehicleMotor.setLastRpm,
            function(self, superFunc, lastRpm)
                local boostRpm = self.adsHydraulicAutoThrottleRpm
                if boostRpm ~= nil and boostRpm > 0 and self.vehicle ~= nil and self.vehicle.isServer == true then
                    local clamped = math.min(boostRpm, number(self.maxRpm, boostRpm, 0))
                    lastRpm = math.max(number(lastRpm, 0, 0), clamped)
                end
                return superFunc(self, lastRpm)
            end
        )
    end
    if VehicleMotor.update ~= nil then
        VehicleMotor.update = Utils.overwrittenFunction(
            VehicleMotor.update,
            function(self, superFunc, dt)
                local vehicle = self.vehicle
                local boostRpm = (vehicle ~= nil and vehicle.isServer == true)
                    and M.updateAutoThrottleRpm(vehicle, self, dt) or 0
                local previousBoost = self.adsHydraulicAutoThrottleRpm
                self.adsHydraulicAutoThrottleRpm = boostRpm > 0 and boostRpm or nil
                superFunc(self, dt)
                self.adsHydraulicAutoThrottleRpm = previousBoost
                if boostRpm > 0 and vehicle ~= nil and vehicle.isServer == true then
                    local clamped = math.min(boostRpm, number(self.maxRpm, boostRpm, 0))
                    self.equalizedMotorRpm = math.max(number(self.equalizedMotorRpm, 0, 0), clamped)
                end
            end
        )
    end
    M._motorHooksInstalled = true
end

function M.update(vehicle, dt, manualDt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return end
    if not M.isAvailable(vehicle) then
        spec.hydraulicState = nil
        spec.hydraulicAutoThrottle = nil
        updateReadings(vehicle, nil)
        if spec.hydraulicSteering ~= nil then
            spec.hydraulicSteering.maxRate, spec.hydraulicSteering.wanted, spec.hydraulicSteering.time = nil, 0, 0
        end
        setFlowSteps(vehicle, spec, nil, false)
        return
    end
    local cache = getCache(spec)
    cache.nextJointAlpha, cache.nextToolHeight, cache.nextStalledCommands = {}, {}, {}
    cache.nextToolPose, cache.nextProtected = {}, {}
    local pump = M.resolvePump(vehicle)
    -- A worn relief valve opens below the rated pressure the loads are rated at.
    local valveLeakage, reliefLoss, isValveFailed = getValveCondition(vehicle)
    if reliefLoss > 0 then
        local worn = {}
        for key, value in pairs(pump) do worn[key] = value end
        worn.nominalRelief, worn.relief = pump.relief, pump.relief * (1 - reliefLoss)
        pump = worn
    end
    local isRunning = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
    local context = {vehicle = vehicle, spec = spec, pump = pump, cache = cache, consumers = {}, dt = dt,
        steeringRate = takeSteeringRate(spec), isValveFailed = isValveFailed}
    if ADS_Compat ~= nil and (ADS_Compat.sampleManualLinkage ~= nil or ADS_Compat.sampleManualTip ~= nil) then
        -- The first sample after the simulation resumes only establishes position.
        context.manualDt = spec.hydraulicState ~= nil and (manualDt or dt) or 0
    end
    if isRunning then
        M.collectConsumers(context)
    elseif pump.powerSteering == false or hasDriveSteering(vehicle) then
        -- Resolve steering that does not use the work pump with the engine off.
        addSteeringConsumer(context)
    end

    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local rpm = isRunning and motor ~= nil and motor.getLastModulatedMotorRpm ~= nil
        and motor:getLastModulatedMotorRpm() or 0
    local oilLevel, oilQuality, filterClogging, oilOverfill = getOilCondition(vehicle, spec)
    local oilTemperature, hasOwnOil = M.getOilTemperature(vehicle, pump)
    local pumpLeakage, deliveryLoss = getPumpCondition(vehicle)
    local viscosityMultiplier = ADS_Consumables ~= nil and ADS_Consumables.getHydraulicOilViscosityMultiplier ~= nil
        and ADS_Consumables.getHydraulicOilViscosityMultiplier(vehicle) or 1
    local state = M.solve(pump, context.consumers, {rpm = rpm,
        oilTemperature = oilTemperature, viscosityMultiplier = viscosityMultiplier,
        pumpWear = getPumpWear(vehicle), pumpLeakage = pumpLeakage, deliveryLoss = deliveryLoss,
        valveLeakage = valveLeakage,
        hitchCylinderLeakage = getCylinderLeakage(vehicle, "HITCH_CYLINDER_LEAKAGE_EFFECT"),
        boomCylinderLeakage = getCylinderLeakage(vehicle, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT"),
        hoseLeakage = getCylinderLeakage(vehicle, "HYDRAULIC_HOSE_LEAKAGE_EFFECT"),
        valveOpeningLoss = getCylinderLeakage(vehicle, "HYDRAULIC_VALVE_OPENING_LOSS"),
        oilLevel = oilLevel, oilQuality = oilQuality, oilOverfill = oilOverfill,
        filterClogging = filterClogging})
    state.pump, state.isRunning, state.hasOwnOilTemperature = pump, isRunning, hasOwnOil
    updateAutoThrottleSnapshot(vehicle, spec, pump, state, motor, isRunning)

    state.steering = context.steering or {fullFlow = pump.steeringFlow, rate = 0}
    state.steering.maxRate, state.steering.mode = getSteeringLimit(context.steering, isRunning)
    spec.hydraulicSteering = spec.hydraulicSteering or {wanted = 0, time = 0}
    spec.hydraulicSteering.maxRate = state.steering.maxRate
    spec.hydraulicSteering.isDriveSteering = state.steering.isDriveSteering
    if state.steering.isDriveSteering then
        spec.hydraulicSteering.axis = nil
        spec.hydraulicSteering.isCatchingUp = nil
    end

    cache.reliefSeconds = state.isReliefOpen and cache.reliefSeconds + number(dt, 0, 0) / 1000 or 0
    state.reliefSeconds = cache.reliefSeconds
    -- Protection timer: seconds each function holds against the relief; past
    -- PROTECTION.SECONDS the command is cancelled (latched until it changes).
    local protection = config().PROTECTION
    cache.stallSeconds = cache.stallSeconds or {}
    local stallSeconds = {}
    for _, consumer in ipairs(state.consumers) do
        if consumer.isStalled and consumer.isActive ~= false and consumer.protectKey ~= nil then
            local seconds = (cache.stallSeconds[consumer.protectKey] or 0) + number(dt, 0, 0) / 1000
            stallSeconds[consumer.protectKey] = seconds
            if protection.ENABLED and seconds >= protection.SECONDS then
                cache.nextProtected[consumer.protectKey] = consumer.commandKey
                cache.protectionWarning = protection.WARNING_SECONDS
                if consumer.functionId == M.FUNCTIONS.LIFT and protection.LOWER_HITCH
                    and consumer.direction == M.DIRECTIONS.UP then
                    lowerProtectedHitch(consumer)
                end
            end
        end
    end
    cache.stallSeconds = stallSeconds
    cache.protected = cache.nextProtected or {}
    -- The warning outlives the latch: a lowered hitch releases it at once.
    cache.protectionWarning = math.max(number(cache.protectionWarning, 0) - number(dt, 0, 0) / 1000, 0)
    if state.isProtected then cache.protectionWarning = protection.WARNING_SECONDS end
    -- A stopped engine leaves the speed alone: no consumer exists to compare.
    setFlowSteps(vehicle, spec, isRunning and state.flowRatios or nil,
        isRunning and state.isColdLimited == true, isRunning and state.isOverloaded == true,
        isRunning and cache.protectionWarning > 0)
    for _, consumer in ipairs(state.consumers) do
        if consumer.functionId == M.FUNCTIONS.CYLINDERS and consumer.isStalled and consumer.command ~= nil then
            cache.nextStalledCommands[consumer.object] = consumer.command
        end
    end
    cache.jointAlpha, cache.toolHeight = cache.nextJointAlpha, cache.nextToolHeight
    cache.stalledCommands = cache.nextStalledCommands
    cache.toolPose = cache.nextToolPose
    spec.hydraulicState = state
    updateReadings(vehicle, state)
end

function M.getState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.hydraulicState or nil
end

function M.getLabTelemetry(vehicle)
    if not supportsLab(vehicle) then return {} end
    local temperature, flow, pressure = M.getReadings(vehicle)
    local result = {
        oilTemperatureC = temperature,
        flowLpm = flow,
        pressureBar = pressure,
        demandLpm = M.getDemandReading(vehicle)
    }
    if flow ~= nil and pressure ~= nil then result.pumpPowerKw = flow * pressure / 600 end
    local state = M.getState(vehicle)
    if state == nil then return result end

    -- Pump delivery includes valve losses. Report the oil that actually
    -- reaches the functions separately from the oil leaking back internally.
    local delivered = 0
    for _, consumer in ipairs(state.consumers) do
        delivered = delivered + consumer.delivered
    end
    result.deliveredFlowLpm = delivered
    result.internalLeakFlowLpm = state.internalLeakFlow
    result.availableFlowLpm = state.availableFlow
    result.reliefPressureBar = state.relief
    result.loadPercent = pressure ~= nil and pressure / state.relief * 100 or nil
    if state.availableFlow > 0 then
        result.flowLoadPercent = state.demandFlow / state.availableFlow * 100
    elseif state.demandFlow == 0 then
        result.flowLoadPercent = 0
    end
    return result
end

-- Developer summary of the machine type and the hydraulic rules applied to it
-- (debug panel OVERALL). Two lines; reads cached answers and the last state.
function M.getRulesSummary(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem or {}
    local profile = spec.vehicleProfile or {}
    local calc = profile.fluidCapacityCalculation or {}
    local capabilities = spec.adsVehicleCapabilities or {}
    local typeLine = string.format("Type: %s (%s) | XML type: %s | %.0f hp (%s), %.1f t",
        tostring(calc.family or "?"), tostring(calc.familyReason or "?"),
        tostring(capabilities.resolvedVehicleType or capabilities.baseVehicleType or "?"),
        number(calc.horsepower, 0), tostring(calc.horsepowerSource or "?"), number(calc.ownMassTons, 0))
    if capabilities.hydraulicsEnabled ~= true then
        return typeLine, "Hydraulics: none"
    end
    local shared, sharedSource = M.resolveSharedCircuit(vehicle, calc.family)
    local coupling = M.getBoomCoupling(vehicle)
    local capacity = config().LIFT_CAPACITY_PER_MASS
    local boomShare = (capacity.BOOM_BY_COUPLING or {})[coupling or ""] or capacity.BOOM
    local axle = M.getSteeredAxle(vehicle)
    local state = M.getState(vehicle)
    local pump = state ~= nil and state.pump or nil
    local ownTools = {"dedicated couplings"}
    if calc.family ~= nil and SELF_PROPELLED_FAMILIES[calc.family] then ownTools[#ownTools + 1] = "all tools (self-propelled)" end
    if vehicle.customEnvironment ~= nil and vehicle.customEnvironment ~= "" then
        ownTools[#ownTools + 1] = "same mod " .. vehicle.customEnvironment
    end
    local rulesLine = string.format(
        "Hydraulics: circuit %s (%s) | pump %s, %s | boom x%.2f (%s) | steered axle %s (%s, own %.0f%%)%s | own tools: %s",
        shared == true and "shared UTTO" or "separate HVLP", tostring(sharedSource),
        pump ~= nil and string.format("%s %.0f l/min (%s)", tostring(pump.type), number(pump.maxFlow, 0),
            tostring((pump.sources or {}).maxFlow)) or "-",
        coupling == "wheelLoader" and "wheel loader flow" or "tractor flow",
        boomShare, coupling and ("coupling " .. coupling) or "default",
        tostring(axle.position), tostring(axle.source), number(axle.share, 0) * 100,
        vehicle.spec_articulatedAxis ~= nil and ", articulated" or "",
        table.concat(ownTools, ", "))
    return typeLine, rulesLine
end

-- Oil temperature of the work hydraulics. A shared circuit is the transmission
-- oil; a separate circuit uses its own node (ADS_Thermal fills
-- spec.hydraulicOilTemperature), the transmission one until it exists.
-- The second value tells whether the circuit's own temperature is in use.
function M.getOilTemperature(vehicle, pump)
    local spec = vehicle.spec_AdvancedDamageSystem
    pump = pump or M.resolvePump(vehicle)
    if pump.sharedTransmissionCircuit ~= true and spec.hydraulicOilTemperature ~= nil then
        return number(spec.hydraulicOilTemperature, 20, -100, 250), true
    end
    return number(spec.transmissionTemperature, 20, -100, 250), false
end

-- Cavitation: the share of the pump's suction the oil supply leaves empty
-- (low level drawing air, clogged suction filter; cold oil is left to its own
-- factor) and the share of the pump's displacement now in use. Nil without
-- a simulation state.
function M.getCavitation(vehicle)
    local state = M.getState(vehicle)
    if state == nil then return nil, 0 end
    if not state.isRunning then return 0, 0 end
    local loss = 1 - number(state.airFill, 1, 0, 1) * number(state.filterFill, 1, 0, 1)
    local maxFlow = number(state.pump ~= nil and state.pump.maxFlow, 0, 0)
    local share = maxFlow > 0 and number(state.displacedFlow, 0, 0) / maxFlow or 0
    return loss, math.min(share, 1)
end

-- Dry running: how dry the pump runs (0 at OIL.AERATION.EMPTY_LEVEL, 1 at
-- DRY_LEVEL and below) and its shaft speed as rpm ratio (0..1). The pump turns
-- with the engine whether or not it finds oil. Nil without a simulation state.
function M.getDryRun(vehicle)
    local state = M.getState(vehicle)
    if state == nil then return nil, 0 end
    if not state.isRunning then return 0, 0 end
    return number(state.dryness, 0, 0, 1), number(state.rpmRatio, 0, 0, 1)
end

local function matchesWearScope(consumer, equipment, functionId)
    if equipment == M.REAR_HITCH_WEAR_SCOPE then
        return consumer.functionId == M.FUNCTIONS.LIFT and consumer.isRearThreePoint == true
    end
    return equipment == nil or (consumer.object == equipment
        and consumer.functionId == (functionId or M.FUNCTIONS.CYLINDERS))
end

-- Weight carried or moved by the tractor's rear three-point cylinders, in tonnes.
-- Used only for the wear estimate when detailed hydraulic simulation is off.
function M.getRearHitchWearLoad(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then return 0, 0, false end
    local operatingMass, liftedMass, isMoving = 0, 0, false
    local parents, joints = spec.implementParents or {}, spec.implementJointDescs or {}
    for index, row in ipairs(spec.implements or {}) do
        local joint = joints[index]
        if parents[index] == vehicle and isThreePointJoint(joint) and not isFrontJoint(vehicle, joint) then
            local mass = ADS_VehicleState.getRowHitchMass(row)
            if row.isMoving then
                operatingMass = operatingMass + mass
                isMoving = true
            end
            if not row.isLowered and ADS_VehicleState.isRowHeldByHitch(row, joint) then
                liftedMass = liftedMass + mass
            end
        end
    end
    return operatingMass, liftedMass, isMoving
end

-- Share of its lifting capacity that the most loaded raised hitch or boom
-- holds now, 0..1. Lowered implements rest on the ground; a raised one on its
-- own wheels counts with its hitch share. Equipment selects a boom or rear hitch.
-- Nil without a simulation state.
function M.getHeldLoadRatio(vehicle, equipment)
    local state = M.getState(vehicle)
    if state == nil then return nil end
    if not state.isRunning then return 0 end
    local ratio = 0
    local hasMatchingLoad = false
    for _, consumer in ipairs(state.consumers or {}) do
        local isHeld = (consumer.functionId == M.FUNCTIONS.LIFT and consumer.isHolding == true)
            or consumer.functionId == M.FUNCTIONS.CYLINDERS
        local capacity = number(consumer.capacityKg, 0, 0)
        if isHeld and capacity > 0 and matchesWearScope(consumer, equipment) then
            hasMatchingLoad = true
            ratio = math.max(ratio, math.min(number(consumer.loadKg, 0, 0) / capacity, 1))
        end
    end
    if type(equipment) == "table" and equipment ~= vehicle and not hasMatchingLoad then
        -- The stroke snapshot omits a stationary detachable arm. It can still
        -- be holding a load after the controls are released.
        local load, capacity = getImplementBoomLoad(equipment)
        if capacity > 0 then return math.min(load / capacity, 1) end
    end
    return ratio
end

-- Working pressure of the most loaded function as a share of the relief that
-- limits it (the steering relief for the steering), 1 at the relief. Lowering,
-- idle and cancelled functions do not count. Equipment selects a specific
-- boom or rear hitch by default. Pass a functionId to select another function
-- on a particular object (e.g. its motor, not its cylinders). Nil without state.
function M.getWorkPressureRatio(vehicle, equipment, functionId)
    local state = M.getState(vehicle)
    if state == nil then return nil end
    if not state.isRunning then return 0 end
    local ratio = 0
    for _, consumer in ipairs(state.consumers or {}) do
        if consumer.isActive ~= false and not consumer.isBlocked and consumer.direction ~= M.DIRECTIONS.DOWN
            and matchesWearScope(consumer, equipment, functionId) then
            local value
            if consumer.functionId == M.FUNCTIONS.STEERING then
                local steering = state.steering or {}
                value = consumer.isSpilling and 1 or number(consumer.required, 0, 0) / math.max(number(steering.relief, 1), 1)
            else
                value = consumer.isStalled and 1 or number(consumer.required, 0, 0) / math.max(number(state.relief, 1), 1)
            end
            ratio = math.max(ratio, math.min(value, 1))
        end
    end
    return ratio
end
