ADS_Components = ADS_Components or {}

local M = ADS_Components

-- Appraisal values chain oil by its remaining level at the single oil price.
-- Parked wear uses the roof state for the elapsed interval, including the
-- last outdoor interval before a vehicle moves into shelter.
-- Only an engaged external shaft can incur wear from poor shaft lubrication.
-- Piston, valve train and turbo wear each follow the oil burn curve.
-- Only the increase above new-engine burn is attributed to the parts.
-- Engine oil pump wear reduces delivery. Only low pressure causes starvation knock.
-- Severe fuel pump, injector and starter wear prolongs every manual start.
-- Cold fuel adds load-dependent wear and stress to the pump and injectors.
-- Long or closely repeated cranking adds wear and stress beyond the per-start cost.
-- After physical diesel takeover, shaft run-up adds no starter cranking wear.
-- Starter current draw increases earlier and feeds the loaded voltage model.
-- Drills share the implement frame, soil tools and hydraulics. Only pneumatic
-- field drills have a separate distribution component. Front hoppers own only
-- metering and fan equipment plus the shared frame, hoses and optional packer.
-- Drill openers, row units and shared bearings consume distance-scaled stone
-- impacts. Other implements retain the usual per-hit coefficients.
-- Add-on seed kits share the base working tools and have no separate opener or row assemblies.
-- Soil wetness adds a smaller load to metering, the mechanical drive and
-- distribution. It does not directly load powered drives or fans, and
-- frozen ground does not directly load the seed distributor.
-- Seeding parts are priced as complete sets. Openers are replacement-only;
-- the other units use standard repair rules and tool requirements.
-- A shared mowing system belongs to the actual mower, powered or drawn.
-- Merger rotation and grass flow are independent of the total cutting load.
-- Cutting load and drive activity are sampled once per component cycle.
-- Trailed mower running gear wears only while being towed. The reduced
-- cutting rate ends when crop flow stops, even if the drive stays on.
-- Headers reuse the frame and hydraulic components. The fitted working parts
-- wear at the normal rate during harvest, at an idle rate when running empty.
-- Header and mower cylinders need rod motion for base operating wear.
-- Stationary rods still receive transport vibration and parked aging.
-- Fitted tyres use standard component states and vehicle-local definitions.
-- Their resource is usable tread. Keep them out of the static registry used
-- for time wear, failures, workshop services, inspection and vehicle pricing.
-- Self-propelled boom components share the loader-grease activity window.
-- Detachable tractor loaders use the same boom definitions on their own component state.
-- Their oil stress modifiers come from the carrier that supplies hydraulic oil.
-- Track tensioners use cached belt motion, including stationary turns.
-- Tracked vehicles have no front driven axle unless explicitly declared.
-- Harvest work units follow engagement; hopper unloading is independent.
-- A main crop conveyor can be the only confirmed harvest component.
-- Vineyard tippers wear during commanded motion, not stationary gravity flow.
-- Direct-discharge conveyors rotate with the main drive. Engine-running idle allows vibration factors;
-- outdoor passive wear never creates factor stress.
-- Explicit parked steps preserve passive wear/recovery without replaying active work.
-- Sheltered motorized steps still normalize and synchronize every component.
-- Parts with impact events, stress, defects or failures keep the full simulation.
-- Lifetime totalStress belongs to the vehicle's component slot: only simulated
-- load/event stress adds to it, before caps and regardless of active failures.
-- Recovery, repairs, replacements and generated used-part history leave it alone.
-- stressHistory records each factor's actual contribution to the same total.
-- Older totals retain a separate unattributed entry instead of invented causes.
-- maintenanceStress counts the subset attributable to unsuitable oil, filters
-- or grease. operationStress is a disjoint share caused by continued use
-- after a credible warning. A prolonged critical episode can establish the
-- cause of a direct failure before the usual stress thresholds are reached.
-- Assessment baselines restart after installation/proper repair;
-- lifetime history stays intact. The first unresolved failure freezes its
-- pre-failure assessment, so later operation cannot revoke that claim.
-- Header oil attribution can cover part of a shared drive factor. The
-- physical stress and its history always use the full contribution once.
-- Small changes sync immediately if the lease return assessment changes.
-- Header and mower breakdown progress refreshes local effects and uses the effects
-- stream. Wear effects still need the component resource on remote clients.
-- Gradual effect strength follows the regular resource and progress packets.
-- Exhausted parts sync terminal failures only when created or advanced.
-- Save and network records preserve which side of the repair limit a part is on.
-- Boxed parts retain their resource and stress at installation. Removed parts
-- also carry their defect, its discovery and active breakdowns. Other replacements roll the
-- defect chance using the workshop's installation quality.
-- USED is an OEM purchase with initial wear/stress and its own installation
-- defect chance. Installed state (including legacy saves) stores OEM; the
-- workshop order retains USED for its price and lack of part warranty.
-- Sale value separates the unmodeled vehicle from each installed part's
-- residual list value, consumables, recovery labor and paint restoration.
-- Age is not an appraisal input. Hidden factory defects remain unpriced
-- until the complete inspection reveals them.
-- Fault discounts reward restoration labor; required replacements also
-- discount a share of a new OEM part, separately from lost residual value.
-- Ownership histories estimate past use and rare replacements; new machines
-- retain factory parts and parked handovers carry no transient load stress.
-- Construction profiles select existing assemblies and parts. Catalog part
-- exclusions never bypass parent applicability or create incompatible hardware.
-- Cylinder/piston and cylinder-head wear add blue-gray exhaust alongside their
-- oil consumption; the corresponding failures select their own smoke profiles.
-- Turbo wear contributes oil-burning and boost-loss smoke through the shared
-- maximum-intensity policy, replacing its legacy native exhaust recoloring.
-- External impacts use installed motorized components and ordinary component/fault sync.
-- Injector wear likewise uses the shared dark-smoke renderer from its existing
-- wear threshold; poor-ignition white smoke requires a separate modeled cause.
-- Diesel starting aids wear through heating cycles and accumulate stress from
-- repeated heating. Poor injector spray also stresses in-cylinder glow plugs.
-- A failed glow plug set or intake heater is replaced as a unit.

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.NODE_TYPES = {
    SYSTEM = "system",
    ASSEMBLY = "assembly",
    COMPONENT = "component"
}

M.ACTIVITY_MODES = {
    ALWAYS = "always",
    ENGINE_RUNNING = "engineRunning",
    ENGINE_ACTIVE = "engineActive",
    ENGINE_IDLE = "engineIdle",
    THERMOSTAT_REGULATING = "thermostatRegulating",
    VEHICLE_MOVING = "vehicleMoving",
    CRAWLER_MOVING = "crawlerMoving",
    CRANKING = "cranking",
    ELECTRICAL_ACTIVE = "electricalActive",
    PTO_ACTIVE = "ptoActive",
    PTO_SHAFT_ACTIVE = "ptoShaftActive",
    HYDRAULICS_ACTIVE = "hydraulicsActive",
    WORK_EQUIPMENT_ACTIVE = "workEquipmentActive",
    HARVEST_DRIVE_ACTIVE = "harvestDriveActive",
    HARVEST_UNLOADING_ACTIVE = "harvestUnloadingActive",
    HARVEST_MODULE_ACTIVE = "harvestModuleActive",
    HARVEST_CONVEYOR_ACTIVE = "harvestConveyorActive",
    HITCH_ACTIVE = "hitchActive",
    HITCH_LINKS_ACTIVE = "hitchLinksActive",
    BRAKING = "braking",
    STEERING_ACTIVE = "steeringActive",
    VEHICLE_MOVING_OR_STEERING = "vehicleMovingOrSteering",
    SEED_METER_ACTIVE = "seedMeterActive",
    SEED_FAN_ACTIVE = "seedFanActive",
    SEED_DISTRIBUTION_ACTIVE = "seedDistributionActive",
    IMPLEMENT_WORK_CONTACT = "implementWorkContact",
    IMPLEMENT_HYDRAULIC_MOTION = "implementHydraulicMotion",
    IMPLEMENT_HYDRAULIC_PRESSURE = "implementHydraulicPressure",
    IMPLEMENT_FRAME_ACTIVE = "implementFrameActive",
    MOWER_CUTTING = "mowerCutting",
    MOWER_ROTATING = "mowerRotating",
    MOWER_TRANSPORT = "mowerTransport",
    MOWER_MOVING_CUT = "mowerMovingCut",
    MOWER_MERGING = "mowerMerging",
    MOWER_MERGER_ROTATING = "mowerMergerRotating",
    HEADER_DRIVE_ACTIVE = "headerDriveActive",
    IMPLEMENT_TRANSPORT = "implementTransport",
    IMPLEMENT_MOVING = "implementMoving",
    IMPLEMENT_ACTIVE = "implementActive",
    IMPLEMENT_IDLE = "implementIdle",
    IMPLEMENT_GROUND_ENGAGEMENT = "implementGroundEngagement",
    IMPLEMENT_WORK_OR_TRANSPORT = "implementWorkOrTransport"
}

M.WEAR_BEHAVIORS = {
    TIME = "time",
    EVENT = "event"
}

M.APPLICABILITY = {
    ALWAYS = "always",
    COMBUSTION_ENGINE = "combustionEngine",
    DIESEL_ENGINE = "dieselEngine",
    TURBOCHARGED_ENGINE = "turbochargedEngine",
    ELECTRONIC_ENGINE_CONTROL = "electronicEngineControl",
    MANUAL_TRANSMISSION = "manualTransmission",
    POWERSHIFT_TRANSMISSION = "powershiftTransmission",
    AUTOMATIC_TRANSMISSION = "automaticTransmission",
    CVT_TRANSMISSION = "cvtTransmission",
    HYDRAULIC_STEPPED_TRANSMISSION = "hydraulicSteppedTransmission",
    TRANSMISSION_HYDRAULIC_CONTROL = "transmissionHydraulicControl",
    PTO = "pto",
    HYDRAULICS = "hydraulics",
    WORK_EQUIPMENT = "workEquipment",
    HARVEST_MACHINE = "harvestMachine",
    HARVEST_DRIVE = "harvestDrive",
    THRESHING_HARVESTER = "threshingHarvester",
    FORAGE_HARVESTER = "forageHarvester",
    FORAGE_DISCHARGE = "forageDischarge",
    HARVEST_AUGER = "harvestAuger",
    ROOT_CROP_HARVESTER = "rootCropHarvester",
    VEGETABLE_HARVESTER = "vegetableHarvester",
    SUGARCANE_HARVESTER = "sugarcaneHarvester",
    COTTON_HARVESTER = "cottonHarvester",
    COTTON_MODULE = "cottonModule",
    VINE_HARVESTER = "vineHarvester",
    HARVEST_TIPPER = "harvestTipper",
    HARVEST_CONVEYOR = "harvestConveyor",
    FINITE_HARVEST_HOPPER = "finiteHarvestHopper",
    DIRECT_HARVEST_CONVEYOR = "directHarvestConveyor",
    HOPPER_HARVEST_CONVEYOR = "hopperHarvestConveyor",
    CRAWLERS = "crawlers",
    THREE_POINT_HITCH = "threePointHitch",
    BRAKES = "brakes",
    STEERING = "steering",
    FRONT_DRIVEN_AXLE = "frontDrivenAxle",
    IMPLEMENT_SEEDING = "implementSeeding",
    IMPLEMENT_SEEDER = "implementSeeder",
    MOWER = "mower",
    IMPLEMENT_HEADER = "implementHeader",
    SEED_METER = "seedMeter",
    SEED_MECHANICAL_METER_DRIVE = "seedMechanicalMeterDrive",
    SEED_ELECTRIC_METER_DRIVE = "seedElectricMeterDrive",
    SEED_HYDRAULIC_METER_DRIVE = "seedHydraulicMeterDrive",
    SEED_MECHANICAL_FAN = "seedMechanicalFan",
    SEED_HYDRAULIC_FAN = "seedHydraulicFan",
    SEED_DISTRIBUTION = "seedDistribution",
    IMPLEMENT_TILLAGE = "implementTillage",
    IMPLEMENT_PLOW = "implementPlow",
    IMPLEMENT_SUBSOILER = "implementSubsoiler",
    IMPLEMENT_CULTIVATOR = "implementCultivator",
    IMPLEMENT_DISC_HARROW = "implementDiscHarrow",
    IMPLEMENT_ROLLER = "implementRoller",
    IMPLEMENT_ROTATING_SOIL_BEARINGS = "implementRotatingSoilBearings",
    IMPLEMENT_HYDRAULICS = "implementHydraulics",
    IMPLEMENT_HYDRAULIC_CYLINDERS = "implementHydraulicCylinders",
    IMPLEMENT_HYDRAULIC_LINES = "implementHydraulicLines",
    IMPLEMENT_RUNNING_GEAR = "implementRunningGear"
}

M.STATE_VERSION = 10

M.SYNC_RESOURCE_EPSILON = 0.005
M.SYNC_STRESS_EPSILON = 0.005
M.SYNC_TOTAL_STRESS_EPSILON = 0.005
M.SYNC_HISTORY_EPSILON = 0.01
-- Smaller drift is invisible to players. It accumulates instead of flushing
-- the full component state of every machine parked outdoors once a minute.
M.SYNC_MINOR_EPSILON = 0.0001
M.SYNC_MAX_STALE_MS = 60000

local UNATTRIBUTED_STRESS_ID = "__unattributed"
local EMPTY_FAILURES = {}

local function shouldCollectDebugData()
    if ADS_Config ~= nil and ADS_Config.DEBUG == true then
        return true
    end
    if g_dedicatedServer ~= nil
        or (g_currentMission ~= nil and g_currentMission.missionDynamicInfo ~= nil) then
        return false
    end
    return true
end

local function toFailureId(componentId)
    return string.upper(
        tostring(componentId or "")
            :gsub("(%l)(%u)", "%1_%2")
            :gsub("(%u)(%u%l)", "%1_%2")
    ) .. "_FAILURE"
end

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function component(data)
    data.type = M.NODE_TYPES.COMPONENT
    data.applicability = data.applicability or M.APPLICABILITY.ALWAYS
    data.activityMode = data.activityMode or M.ACTIVITY_MODES.ALWAYS
    data.wearBehavior = data.wearBehavior or M.WEAR_BEHAVIORS.TIME
    -- Idle modes reuse ACTIVITY_RULES; false means that the component has no idle state.
    if data.idleMode == nil then
        data.idleMode = false
    end
    data.applyFactorsInIdle = data.applyFactorsInIdle == true
    data.idleWearFactors = type(data.idleWearFactors) == "table" and data.idleWearFactors or nil
    data.idleWear = math.max(tonumber(data.idleWear) or 0.0, 0.0)
    data.passiveWear = math.max(tonumber(data.passiveWear) or 0.05, 0.0)
    data.stressMultiplier = tonumber(data.stressMultiplier) or 20.0
    local defaultRecoveryDelay = (tonumber(ADS_Config.COMPONENTS.STRESS_RECOVERY_DELAY_SECONDS) or 5.0) / 3600.0
    data.stressRecoveryDelay = tonumber(data.stressRecoveryDelay) or defaultRecoveryDelay
    data.failureModes = data.failureModes or {}
    data.wearEffects = data.wearEffects or {}
    data.secondaryDamage = data.secondaryDamage or {}
    data.workshop = data.workshop or {}
    data.workshop.laborHours = data.workshop.laborHours or {}
    data.workshop.laborHours.repair = math.max(tonumber(data.workshop.laborHours.repair) or 0, 0)
    data.workshop.laborHours.replacement = math.max(tonumber(data.workshop.laborHours.replacement) or 0, 0)
    data.workshop.repairAllowed = data.workshop.repairAllowed ~= false
    -- The mobile quick fix patches a fault in the field. Components whose
    -- faults cannot be patched outside a workshop (engine internals, gear
    -- sets, final drives) set quickFixAllowed = false.
    data.workshop.quickFixAllowed = data.workshop.quickFixAllowed ~= false
    -- Trade of the component work (ADS_Workshop.TRADES): mechanical unless
    -- the definition names another one.
    data.workshop.trade = data.workshop.trade or "mechanical"
    data.workshop.usedInInitialHistory = data.workshop.usedInInitialHistory == true
    -- Required workshop equipment level for the repair and the replacement of
    -- this component. The legacy mobileRepairAllowed flag keeps working for
    -- external definition edits: mobile capable work runs on the basic
    -- equipment level, everything else needs a full workshop.
    data.workshop.requiredEquipmentLevel = data.workshop.requiredEquipmentLevel or {}
    local legacyEquipmentLevel = data.workshop.mobileRepairAllowed == true and 1 or 2
    data.workshop.requiredEquipmentLevel.repair = tonumber(
        data.workshop.requiredEquipmentLevel.repair
    ) or legacyEquipmentLevel
    data.workshop.requiredEquipmentLevel.replacement = tonumber(
        data.workshop.requiredEquipmentLevel.replacement
    ) or legacyEquipmentLevel
    if data.workshop.serviceClass == nil or data.workshop.serviceClass == "" then
        data.workshop.serviceClass = math.max(
            data.workshop.requiredEquipmentLevel.repair,
            data.workshop.requiredEquipmentLevel.replacement
        ) <= 1 and "field" or "shop"
    end
    data.wearFactors = data.wearFactors or {}
    return data
end

local function sanitizeNumber(value, defaultValue, minimum, maximum)
    if AdvancedDamageSystem ~= nil and AdvancedDamageSystem.sanitizeNumber ~= nil then
        return AdvancedDamageSystem.sanitizeNumber(value, defaultValue, minimum, maximum)
    end

    local result = tonumber(value)
    if result == nil or result ~= result or result == math.huge or result == -math.huge then
        result = tonumber(defaultValue) or 0
    end
    if minimum ~= nil then
        result = math.max(result, minimum)
    end
    if maximum ~= nil then
        result = math.min(result, maximum)
    end
    return result
end

local function getDefaultPartType()
    local partTypes = AdvancedDamageSystem ~= nil and AdvancedDamageSystem.PART_TYPES or nil
    return partTypes ~= nil and partTypes.OEM or "OEM"
end

local function normalizePartType(partType)
    local requested = tostring(partType or "")
    local partTypes = AdvancedDamageSystem ~= nil and AdvancedDamageSystem.PART_TYPES or nil
    if partTypes ~= nil then
        for key, value in pairs(partTypes) do
            if type(key) == "string" and (requested == tostring(value) or string.upper(requested) == string.upper(key)) then
                return value
            end
        end
    end
    return getDefaultPartType()
end

local function getPartTierKey(partType)
    local requested = tostring(partType or "")
    local partTypes = AdvancedDamageSystem ~= nil and AdvancedDamageSystem.PART_TYPES or nil
    if partTypes ~= nil then
        for key, value in pairs(partTypes) do
            if type(key) == "string" and (requested == tostring(value) or string.upper(requested) == string.upper(key)) then
                return key
            end
        end
    end
    return "OEM"
end

local function getInstalledPartType(partType)
    if getPartTierKey(partType) == "USED" then
        return getDefaultPartType()
    end
    return normalizePartType(partType)
end

local function getPartTierConfig(partType)
    local tierKey = getPartTierKey(partType)
    local tiers = ADS_Config.COMPONENTS ~= nil and ADS_Config.COMPONENTS.PART_TIERS or nil
    if tiers ~= nil then
        return tiers[tierKey] or tiers.OEM or {}
    end
    return {}
end

local function createComponentState(componentId)
    return {
        id = componentId,
        resource = 1.0,
        stress = 0.0,
        totalStress = 0.0,
        stressHistory = {},
        partType = getDefaultPartType(),
        lastStressTime = 0.0,
        defect = false,
        defectRevealed = false,
        installed = true
    }
end

local function getVehicleOperatingHours(vehicle)
    if vehicle == nil then
        return 0
    end

    if vehicle.getOperatingTime ~= nil then
        local operatingTime = tonumber(vehicle:getOperatingTime())
        if operatingTime ~= nil then
            return math.max(operatingTime / (60 * 60 * 1000), 0)
        end
    end

    if vehicle.getFormattedOperatingTime ~= nil then
        return math.max(tonumber(vehicle:getFormattedOperatingTime()) or 0, 0)
    end

    return 0
end

local function getMinimumInitialResource()
    return math.clamp(
        tonumber(ADS_Config.COMPONENTS.MIN_INITIAL_RESOURCE) or 0.0,
        0.0,
        0.95
    )
end

local function getLifespanConfig()
    local defaultLifespan = math.max(
        tonumber(ADS_Config.COMPONENTS.DEFAULT_VEHICLE_LIFESPAN) or 100,
        0.000001
    )
    local vehicleLifespan = math.max(
        tonumber(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN) or defaultLifespan,
        0.000001
    )
    return defaultLifespan, vehicleLifespan, defaultLifespan / vehicleLifespan
end

local function estimateComponentWear(definition, operatingHours)
    if definition.baseWearMultiplier == 0 then return 0 end
    local nominalLife = math.max(tonumber(definition.nominalLife) or 1.0, 0.000001)
    local _, vehicleLifespan, lifespanScale = getLifespanConfig()
    local estimatedWear
    if definition.wearBehavior == M.WEAR_BEHAVIORS.EVENT then
        local referenceEvents = math.max(tonumber(definition.referenceEvents) or 1, 1)
        local estimatedEventsPerHour = math.max(tonumber(definition.estimatedEventsPerHour) or 0, 0)
        estimatedWear = math.max(tonumber(operatingHours) or 0, 0)
            * estimatedEventsPerHour / referenceEvents * lifespanScale / nominalLife
    else
        estimatedWear = math.max(tonumber(operatingHours) or 0, 0) * (1.0 / vehicleLifespan) / nominalLife
    end
    return estimatedWear
end

local function createComponentStateFromOperatingHours(definition, operatingHours)
    local randomFactor = 0.8 + math.random() * 0.4
    local resource = 1.0 - estimateComponentWear(definition, operatingHours) * randomFactor
    if resource < getMinimumInitialResource() then
        -- The base is raised to the floor and only then spread by the same
        -- +/-20% roll, so a used vehicle cannot spawn with a dead component.
        resource = getMinimumInitialResource() * randomFactor
    end
    resource = math.clamp(resource, 0.0, 1.0)

    return {
        id = definition.id,
        resource = resource,
        stress = 0.0,
        totalStress = 0.0,
        stressHistory = {},
        partType = getDefaultPartType(),
        lastStressTime = 0.0,
        defect = false,
        installed = true
    }
end

local function getConfiguredVehiclePrice(vehicle)
    if vehicle == nil then
        return 0, nil
    end

    local storeItem = g_storeManager ~= nil
        and g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        or nil
    if storeItem == nil then
        return math.max(tonumber(vehicle.getPrice ~= nil and vehicle:getPrice() or 0) or 0, 0), nil
    end

    local price = StoreItemUtil ~= nil
        and tonumber(StoreItemUtil.getDefaultPrice(storeItem, vehicle.configurations))
        or nil
    if price == nil or price <= 0 then
        price = tonumber(storeItem.price)
            or tonumber(vehicle.getPrice ~= nil and vehicle:getPrice() or 0)
            or 0
    end
    return math.max(price, 0), storeItem
end

local function getPriceRatioCondition(sellPrice, configuredPrice)
    local price = math.max(tonumber(configuredPrice) or 0, 0)
    if price <= 0 then
        return 1.0
    end
    local config = ADS_Config.COMPONENTS.APPRAISAL or {}
    return math.clamp(
        (tonumber(sellPrice) or price) / price,
        tonumber(config.MINIMUM_RATIO) or 0.03,
        tonumber(config.NEW_VEHICLE_RATIO) or 0.80
    )
end

local function normalizeComponentState(componentId, state)
    state = type(state) == "table" and state or createComponentState(componentId)
    state.id = componentId
    state.resource = sanitizeNumber(state.resource, 1.0, 0.0, 1.0)
    state.stress = sanitizeNumber(state.stress, 0.0, 0.0)
    state.totalStress = sanitizeNumber(state.totalStress, 0.0, 0.0)
    if type(state.stressHistory) ~= "table" then
        state.stressHistory = {}
        if state.totalStress > 0 then
            state.stressHistory[UNATTRIBUTED_STRESS_ID] = state.totalStress
        end
    end
    state.breakdownProgress = nil
    state.efficiency = nil
    state.partType = getInstalledPartType(state.partType)
    state.lastStressTime = sanitizeNumber(state.lastStressTime, 0.0, 0.0)
    state.defect = state.defect == true
    state.installed = state.installed ~= false
    state.defectRevealed = state.installed and state.defect and state.defectRevealed == true
    state.maintenanceStress = sanitizeNumber(state.maintenanceStress, 0, 0, state.totalStress)
    -- A missing baseline belongs to an older save, whose history may include
    -- previously replaced parts. Never turn it into a retrospective charge.
    state.stressBaseline = sanitizeNumber(state.stressBaseline, state.totalStress, 0, state.totalStress)
    state.maintenanceStressBaseline = sanitizeNumber(state.maintenanceStressBaseline,
        state.maintenanceStress, 0, state.maintenanceStress)
    if state.operationStress ~= nil then
        state.operationStress = sanitizeNumber(state.operationStress, 0, 0, state.totalStress - state.maintenanceStress)
        state.operationStressBaseline = sanitizeNumber(state.operationStressBaseline, 0, 0, state.operationStress)
    end
    if state.failureTotalStress ~= nil then
        state.failureTotalStress = sanitizeNumber(state.failureTotalStress, 0, 0)
        state.failureMaintenanceStress = sanitizeNumber(state.failureMaintenanceStress,
            0, 0, state.failureTotalStress)
        state.failureDefect = state.failureDefect == true
    end
    return state
end

local function resetMaintenanceAssessment(state, vehicle)
    state.operationStressBaseline = state.operationStress
    state.operationReason = nil
    state.failureOperationStress, state.failureOperationReason, state.failureOperationCritical = nil, nil, nil
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec and spec.operationWarnings then
        for reason in pairs(spec.operationWarnings) do
            local rule = ADS_Config.MAINTENANCE.CONDITION_MONITOR.OPERATION_WARNINGS[reason]
            if rule and (state.id == rule.SOURCE_COMPONENT or state.id == rule.CRITICAL_COMPONENT) then
                spec.operationWarnings[reason] = nil
            end
        end
    end
    state.stressBaseline = state.totalStress or 0
    state.maintenanceStressBaseline = state.maintenanceStress or 0
    state.failureTotalStress, state.failureMaintenanceStress, state.failureDefect = nil, nil, nil
end

local function isEngineRunning(vehicle)
    return vehicle ~= nil and vehicle.getIsMotorStarted ~= nil
        and vehicle:getIsMotorStarted() == true
end

local function isEngineIdle(vehicle)
    if not isEngineRunning(vehicle) then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local fallbackLoad = vehicle.getMotorLoadPercentage ~= nil
        and tonumber(vehicle:getMotorLoadPercentage())
        or 0
    local motorLoad = sanitizeNumber(
        spec ~= nil and spec.dynamicMotorLoad or fallbackLoad,
        fallbackLoad,
        0
    )
    local speed = vehicle.getLastSpeed ~= nil
        and math.abs(sanitizeNumber(vehicle:getLastSpeed(), 0))
        or 0
    local config = ADS_Config.COMPONENTS or {}
    local loadThreshold = sanitizeNumber(config.ENGINE_IDLE_LOAD_THRESHOLD, 0.30, 0)
    local speedThreshold = sanitizeNumber(config.ENGINE_IDLE_SPEED_THRESHOLD, 0.01, 0)

    return speed <= speedThreshold and motorLoad < loadThreshold
end

local function getComponentSpec(vehicle)
    if vehicle == nil then
        return nil, nil
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.spec_AdvancedDamageSystem, "motorized"
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return vehicle.spec_AdvancedDamageSystemImplement, "implement"
    end
    return nil, nil
end

local function isVehicleExcluded(vehicle, domain)
    if vehicle == nil then
        return true
    end
    if domain == "implement" then
        if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil then
            return not ADS_ImplementState.isSupportedImplement(vehicle)
        end
        if vehicle.getIsADSExcluded ~= nil then
            return vehicle:getIsADSExcluded() == true
        end
        return vehicle.getIsADSImplementExcluded ~= nil and vehicle:getIsADSImplementExcluded() == true
    end
    return vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() == true
end

local function getImplementCapabilities(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem ~= nil then
        return nil
    end
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    if spec == nil or type(spec.implementCapabilities) ~= "table" then
        return nil
    end
    return spec.implementCapabilities
end

local function getHeaderCapabilities(vehicle)
    local caps = getImplementCapabilities(vehicle)
    return caps ~= nil and caps.header or nil
end

local function getMowerCapabilities(vehicle)
    local spec = vehicle and (vehicle.spec_AdvancedDamageSystemImplement or vehicle.spec_AdvancedDamageSystem)
    local caps = spec and (spec.implementCapabilities or spec.adsVehicleCapabilities)
    return caps and caps.mower
end

local function supportsImplementComponents(caps)
    if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplementProfile ~= nil then
        return ADS_ImplementState.isSupportedImplementProfile(caps)
    end
    return caps ~= nil and caps.tillageProfile ~= nil and caps.tillageProfile ~= "none"
end

local function isTractorFrontLoader(vehicle)
    return ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader ~= nil
        and ADS_ImplementState.isTractorFrontLoader(vehicle)
end

local function getActiveImplementOperatingState(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystemImplement == nil then
        return nil
    end
    if isVehicleExcluded(vehicle, "implement") then
        return nil
    end
    return vehicle.spec_AdvancedDamageSystemImplement.operatingState
end

-- The general operating mode reports work whenever the mower spins.
-- The axle instead follows towing speed and confirmed crop contact.
local function isMowerRolling(vehicle, cutting)
    local state = getActiveImplementOperatingState(vehicle)
    if state == nil or not state.isMoving or state.hasWorkContact ~= cutting then return false end
    local hitch = vehicle.spec_AdvancedDamageSystemImplement.hitchContext
    return hitch ~= nil and hitch.isAttached == true
end

M.ACTIVITY_RULES = {
    [M.ACTIVITY_MODES.SEED_METER_ACTIVE] = function(vehicle)
        return ADS_ImplementState.isSeedMeterActive(vehicle, getActiveImplementOperatingState(vehicle))
    end,
    [M.ACTIVITY_MODES.SEED_FAN_ACTIVE] = function(vehicle)
        return ADS_ImplementState.isSeedFanActive(vehicle, getActiveImplementOperatingState(vehicle))
    end,
    [M.ACTIVITY_MODES.SEED_DISTRIBUTION_ACTIVE] = function(vehicle)
        return ADS_ImplementState.isSeedDistributionActive(vehicle, getActiveImplementOperatingState(vehicle))
    end,
    [M.ACTIVITY_MODES.ALWAYS] = function()
        return true
    end,
    [M.ACTIVITY_MODES.ENGINE_RUNNING] = function(vehicle)
        return isEngineRunning(vehicle)
    end,
    [M.ACTIVITY_MODES.ENGINE_ACTIVE] = function(vehicle)
        return isEngineRunning(vehicle) and not isEngineIdle(vehicle)
    end,
    [M.ACTIVITY_MODES.ENGINE_IDLE] = function(vehicle)
        return isEngineIdle(vehicle)
    end,
    [M.ACTIVITY_MODES.THERMOSTAT_REGULATING] = function(vehicle)
        if not isEngineRunning(vehicle) then
            return false
        end

        local spec = vehicle.spec_AdvancedDamageSystem
        local thermalConfig = ADS_Config.THERMAL ~= nil and ADS_Config.THERMAL.ENGINE or nil
        local minimumTemperature = sanitizeNumber(
            thermalConfig ~= nil and thermalConfig.THERMOSTAT_MIN_TEMP or nil,
            80
        )
        local engineTemperature = sanitizeNumber(
            spec ~= nil and spec.rawEngineTemperature or nil,
            -99
        )
        local thermostatState = sanitizeNumber(
            spec ~= nil and spec.thermostatState or nil,
            0,
            0,
            1
        )

        return engineTemperature > minimumTemperature and thermostatState > 0
    end,
    [M.ACTIVITY_MODES.VEHICLE_MOVING] = function(vehicle)
        return vehicle ~= nil and vehicle.getLastSpeed ~= nil
            and math.abs(tonumber(vehicle:getLastSpeed()) or 0) > 0.01
    end,
    [M.ACTIVITY_MODES.CRANKING] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        return spec ~= nil and spec.isCranking == true and not spec.physicalStarterReleased
    end,
    [M.ACTIVITY_MODES.CRAWLER_MOVING] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        return spec ~= nil and spec.isCrawlerMoving == true
    end,
    [M.ACTIVITY_MODES.ELECTRICAL_ACTIVE] = function(vehicle)
        if vehicle == nil then
            return false
        end
        local motorRunning = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
        local lightsActive = vehicle.getLightsTypesMask ~= nil
            and (tonumber(vehicle:getLightsTypesMask()) or 0) > 0
        return motorRunning or lightsActive
    end,
    [M.ACTIVITY_MODES.PTO_SHAFT_ACTIVE] = function(vehicle)
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec and spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.ptoLubricationEnabled then
            return spec.isPtoShaftActive == true
        end
        return M.ACTIVITY_RULES[M.ACTIVITY_MODES.PTO_ACTIVE](vehicle)
    end,
    [M.ACTIVITY_MODES.PTO_ACTIVE] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        return spec ~= nil and spec.isPtoActive == true
    end,
    [M.ACTIVITY_MODES.HYDRAULICS_ACTIVE] = function(vehicle)
        if not isEngineRunning(vehicle) then
            return false
        end
        local hydraulicState = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState ~= nil
            and ADS_Hydraulic.getState(vehicle) or nil
        if hydraulicState ~= nil then
            if (tonumber(hydraulicState.demandFlow) or 0) > 0 then
                return true
            end
            if ADS_Hydraulic.getWorkPressureRatio ~= nil
                and (tonumber(ADS_Hydraulic.getWorkPressureRatio(vehicle)) or 0) > 0 then
                return true
            end
            if ADS_Hydraulic.getHeldLoadRatio ~= nil
                and (tonumber(ADS_Hydraulic.getHeldLoadRatio(vehicle)) or 0) > 0 then
                return true
            end
            return false
        end
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        if spec ~= nil and (spec.isImplementOperating == true or spec.isImplementLifted == true) then
            return true
        end
        return false
    end,
    [M.ACTIVITY_MODES.WORK_EQUIPMENT_ACTIVE] = function(vehicle)
        return ADS_Consumables.isLoaderEquipmentActive(vehicle)
    end,
    -- A turned-on mechanism is active even without crop or successful output.
    -- ENGINE_RUNNING is the idle rule for these parts when they are switched off.
    [M.ACTIVITY_MODES.HARVEST_DRIVE_ACTIVE] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        local state = spec ~= nil and spec.harvestState or nil
        return state ~= nil and state.isDriveActive == true
    end,
    [M.ACTIVITY_MODES.HARVEST_UNLOADING_ACTIVE] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        local state = spec ~= nil and spec.harvestState or nil
        return state ~= nil and state.isUnloadingActive == true
    end,
    [M.ACTIVITY_MODES.HARVEST_MODULE_ACTIVE] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        local state = spec ~= nil and spec.harvestState or nil
        return state ~= nil and (state.isModuleFormingActive == true or state.isUnloadingActive == true)
    end,
    [M.ACTIVITY_MODES.HARVEST_CONVEYOR_ACTIVE] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        local profile = spec ~= nil and spec.adsVehicleCapabilities ~= nil
            and spec.adsVehicleCapabilities.harvestProfile or nil
        local mode = profile ~= nil and profile.isDirectDischarge
            and M.ACTIVITY_MODES.HARVEST_DRIVE_ACTIVE or M.ACTIVITY_MODES.HARVEST_UNLOADING_ACTIVE
        return M.ACTIVITY_RULES[mode](vehicle)
    end,
    [M.ACTIVITY_MODES.HITCH_LINKS_ACTIVE] = function(vehicle)
        return isEngineRunning(vehicle) and ADS_VehicleState.getRearHitchWorkMode(vehicle) ~= "idle"
    end,
    [M.ACTIVITY_MODES.HITCH_ACTIVE] = function(vehicle)
        if not isEngineRunning(vehicle) then
            return false
        end
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        if spec == nil or spec.implements == nil then
            return false
        end
        if ADS_VehicleState == nil or ADS_VehicleState.getThreePointImplementState == nil then
            return false
        end
        local hasLowered, hasRaised, isHitchMoving = ADS_VehicleState.getThreePointImplementState(vehicle)
        if isHitchMoving or hasRaised then
            return true
        end
        if hasLowered then
            local isMoving = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) > 0.01
            local isOnField = vehicle.getIsOnField ~= nil and vehicle:getIsOnField() == true
            return isMoving and isOnField
        end
        return false
    end,
    [M.ACTIVITY_MODES.BRAKING] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        local brakeState = spec ~= nil and spec.chassisBrakeState or nil
        if brakeState == nil or brakeState.isBraking ~= true then
            return false
        end
        local speed = vehicle ~= nil and vehicle.getLastSpeed ~= nil
            and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
        return speed > 0.1
    end,
    [M.ACTIVITY_MODES.STEERING_ACTIVE] = function(vehicle)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        local steerState = spec ~= nil and spec.chassisSteerState or nil
        return steerState ~= nil and steerState.isMoving == true
    end,
    [M.ACTIVITY_MODES.VEHICLE_MOVING_OR_STEERING] = function(vehicle)
        return M.ACTIVITY_RULES[M.ACTIVITY_MODES.VEHICLE_MOVING](vehicle)
            or M.ACTIVITY_RULES[M.ACTIVITY_MODES.STEERING_ACTIVE](vehicle)
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_WORK_CONTACT] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        return state ~= nil and state.hasWorkContact == true
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_FRAME_ACTIVE] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        local header = getHeaderCapabilities(vehicle)
        return state ~= nil and (state.hasWorkContact == true or state.mowerDriveActive == true or (header ~= nil
            and (state.headerTransportActive == true or state.headerDriveActive == true)))
    end,
    [M.ACTIVITY_MODES.MOWER_CUTTING] = function(vehicle)
        local spec = getComponentSpec(vehicle)
        return spec ~= nil and (spec.mowerLoad or 0) > 0
    end,
    [M.ACTIVITY_MODES.MOWER_ROTATING] = function(vehicle)
        local spec = getComponentSpec(vehicle)
        return spec ~= nil and spec.mowerDriveActive == true
    end,
    [M.ACTIVITY_MODES.MOWER_TRANSPORT] = function(vehicle)
        return isMowerRolling(vehicle, false)
    end,
    [M.ACTIVITY_MODES.MOWER_MOVING_CUT] = function(vehicle)
        return isMowerRolling(vehicle, true)
    end,
    [M.ACTIVITY_MODES.MOWER_MERGING] = function(vehicle)
        local spec = getComponentSpec(vehicle)
        return spec ~= nil and spec.mowerMergerActive == true and (spec.mowerMergerLoad or 0) > 0
    end,
    [M.ACTIVITY_MODES.MOWER_MERGER_ROTATING] = function(vehicle)
        local spec = getComponentSpec(vehicle)
        return spec ~= nil and spec.mowerMergerActive == true and spec.mowerDriveActive == true
    end,
    [M.ACTIVITY_MODES.HEADER_DRIVE_ACTIVE] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        return state ~= nil and state.headerDriveActive == true
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_HYDRAULIC_PRESSURE] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        if state == nil then return false end
        local header = getHeaderCapabilities(vehicle)
        return state.hasHydraulicMotion == true or (header ~= nil and state.headerDriveActive == true
            and (header.hydraulicLinesUseOwnCircuit and header.hasOwnHydraulicDrive
                or not header.hydraulicLinesUseOwnCircuit and header.hasHydraulicDrive))
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_HYDRAULIC_MOTION] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        return state ~= nil and state.hasHydraulicMotion == true
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        local modes = AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.OPERATING_MODES or nil
        local expected = modes ~= nil and modes.TRANSPORT or "TRANSPORT"
        return state ~= nil and state.operatingMode == expected
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_MOVING] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        return state ~= nil and state.isMoving == true
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_ACTIVE] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        local wearModes = AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.WEAR_MODES or nil
        local expected = wearModes ~= nil and wearModes.ACTIVE or "active"
        return state ~= nil and state.componentWearMode == expected
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_IDLE] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        local wearModes = AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.WEAR_MODES or nil
        local expected = wearModes ~= nil and wearModes.IDLE or "idle"
        return state ~= nil and state.componentWearMode == expected
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        if state == nil then
            return false
        end
        local modes = AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.OPERATING_MODES or nil
        local workContactMode = modes ~= nil and modes.WORK_CONTACT or "WORK_CONTACT"
        return state.operatingMode == workContactMode or state.hasHardSurfaceContact == true
    end,
    [M.ACTIVITY_MODES.IMPLEMENT_WORK_OR_TRANSPORT] = function(vehicle)
        local state = getActiveImplementOperatingState(vehicle)
        if state == nil then
            return false
        end
        local modes = AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.OPERATING_MODES or nil
        local workContactMode = modes ~= nil and modes.WORK_CONTACT or "WORK_CONTACT"
        local transportMode = modes ~= nil and modes.TRANSPORT or "TRANSPORT"
        return state.operatingMode == workContactMode or state.operatingMode == transportMode
    end
}

local function assembly(id, name, applicability, components)
    return {
        type = M.NODE_TYPES.ASSEMBLY,
        id = id,
        name = name,
        applicability = applicability or M.APPLICABILITY.ALWAYS,
        components = components or {}
    }
end

local function system(id, name, applicability, assemblies, domain)
    return {
        type = M.NODE_TYPES.SYSTEM,
        id = id,
        name = name,
        domain = domain or "motorized",
        applicability = applicability or M.APPLICABILITY.ALWAYS,
        assemblies = assemblies or {}
    }
end

local function getApplicabilityOverride(vehicle, ruleId)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local overrides = spec ~= nil and spec.componentApplicabilityOverrides or nil
    if type(overrides) ~= "table" then
        return nil
    end

    -- Explicit false must survive: the previous and/or chain collapsed it to nil.
    local value = overrides[ruleId]
    if type(value) == "boolean" then
        return value
    end
    return nil
end

local function getCapabilities(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.adsVehicleCapabilities or {}
end

local function getTransmissionType(vehicle)
    return ADS_VehicleProfile.getTransmissionType(vehicle)
end

local function hasPto(vehicle)
    local ptoSpec = vehicle ~= nil and vehicle.spec_powerTakeOffs or nil
    if ptoSpec ~= nil then
        return (ptoSpec.outputPowerTakeOffs ~= nil and #ptoSpec.outputPowerTakeOffs > 0)
            or (ptoSpec.inputPowerTakeOffs ~= nil and #ptoSpec.inputPowerTakeOffs > 0)
            or (ptoSpec.localPowerTakeOffs ~= nil and #ptoSpec.localPowerTakeOffs > 0)
    end
    return false
end

local function hasWheels(vehicle)
    return AdvancedDamageSystem.getHasWheels ~= nil
        and AdvancedDamageSystem.getHasWheels(vehicle)
end

M.APPLICABILITY_RULES = {
    [M.APPLICABILITY.ALWAYS] = function()
        return true
    end,
    [M.APPLICABILITY.COMBUSTION_ENGINE] = function(vehicle)
        return getCapabilities(vehicle).isElectricVehicle ~= true
            and vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() ~= nil
    end,
    [M.APPLICABILITY.DIESEL_ENGINE] = function(vehicle)
        return ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getEngineFuelType ~= nil
            and ADS_VehicleProfile.getEngineFuelType(vehicle) == "diesel"
    end,
    [M.APPLICABILITY.TURBOCHARGED_ENGINE] = function(vehicle)
        if ADS_VehicleProfile.getCatalogValue ~= nil
            and ADS_VehicleProfile.getCatalogValue(vehicle, "engine.turbocharger") ~= nil then
            return getCapabilities(vehicle).hasTurbocharger == true
        end
        local override = getApplicabilityOverride(vehicle, M.APPLICABILITY.TURBOCHARGED_ENGINE)
        if override ~= nil then
            return override
        end
        return getCapabilities(vehicle).hasTurbocharger == true
    end,
    [M.APPLICABILITY.ELECTRONIC_ENGINE_CONTROL] = function(vehicle)
        local override = getApplicabilityOverride(vehicle, M.APPLICABILITY.ELECTRONIC_ENGINE_CONTROL)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        local fallback = override
        if fallback == nil then fallback = (tonumber(spec ~= nil and spec.year) or 2000) >= 1995 end
        if ADS_VehicleProfile.resolveElectronicEngineControl ~= nil then
            return ADS_VehicleProfile.resolveElectronicEngineControl(vehicle, fallback,
                override ~= nil and "applicabilityOverride" or "heuristic:year")
        end
        return fallback
    end,
    [M.APPLICABILITY.MANUAL_TRANSMISSION] = function(vehicle)
        return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL
    end,
    [M.APPLICABILITY.POWERSHIFT_TRANSMISSION] = function(vehicle)
        local transmissionType = getTransmissionType(vehicle)
        return transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
    end,
    [M.APPLICABILITY.AUTOMATIC_TRANSMISSION] = function(vehicle)
        return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
    end,
    [M.APPLICABILITY.CVT_TRANSMISSION] = function(vehicle)
        return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
    end,
    [M.APPLICABILITY.HYDRAULIC_STEPPED_TRANSMISSION] = function(vehicle)
        local transmissionType = getTransmissionType(vehicle)
        return transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
    end,
    [M.APPLICABILITY.TRANSMISSION_HYDRAULIC_CONTROL] = function(vehicle)
        local transmissionType = getTransmissionType(vehicle)
        return transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
    end,
    [M.APPLICABILITY.PTO] = hasPto,
    [M.APPLICABILITY.HYDRAULICS] = function(vehicle)
        return AdvancedDamageSystem.getVehicleCapability ~= nil
            and AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") == true
    end,
    [M.APPLICABILITY.WORK_EQUIPMENT] = function(vehicle)
        return isTractorFrontLoader(vehicle) or getCapabilities(vehicle).hasWorkEquipment == true
    end,
    [M.APPLICABILITY.HARVEST_MACHINE] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and (profile.hasHarvestDrive == true or profile.unloading == "conveyor"
            or profile.id == "grain" or profile.id == "rice" or profile.id == "forage"
            or profile.id == "rootCrop" or profile.id == "vegetable" or profile.id == "sugarcane" or profile.id == "vine" or profile.id == "cotton")
    end,
    [M.APPLICABILITY.HARVEST_DRIVE] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.hasHarvestDrive ~= false
            and M.APPLICABILITY_RULES[M.APPLICABILITY.HARVEST_MACHINE](vehicle)
    end,
    [M.APPLICABILITY.FORAGE_HARVESTER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.id == "forage"
    end,
    [M.APPLICABILITY.FORAGE_DISCHARGE] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.id == "forage" and profile.unloading == "blower"
    end,
    [M.APPLICABILITY.THRESHING_HARVESTER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and (profile.id == "grain" or profile.id == "rice")
    end,
    [M.APPLICABILITY.HARVEST_AUGER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and (profile.id == "grain" or profile.id == "rice")
            and profile.unloading == "auger"
    end,
    [M.APPLICABILITY.ROOT_CROP_HARVESTER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.id == "rootCrop"
    end,
    [M.APPLICABILITY.VEGETABLE_HARVESTER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.id == "vegetable"
    end,
    [M.APPLICABILITY.SUGARCANE_HARVESTER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.id == "sugarcane"
    end,
    [M.APPLICABILITY.COTTON_HARVESTER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.id == "cotton"
    end,
    [M.APPLICABILITY.COTTON_MODULE] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.id == "cotton" and profile.unloading == "module"
    end,
    [M.APPLICABILITY.VINE_HARVESTER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.id == "vine"
    end,
    [M.APPLICABILITY.HARVEST_TIPPER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.unloading == "tipper"
    end,
    [M.APPLICABILITY.HARVEST_CONVEYOR] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.unloading == "conveyor"
    end,
    [M.APPLICABILITY.FINITE_HARVEST_HOPPER] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.hasFiniteHopper == true
    end,
    [M.APPLICABILITY.HOPPER_HARVEST_CONVEYOR] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        -- Missing capacity evidence suppresses yield loss, but cannot make
        -- an installed output conveyor immune to faults.
        return profile ~= nil and profile.isDirectDischarge ~= true
            and M.APPLICABILITY_RULES[M.APPLICABILITY.HARVEST_CONVEYOR](vehicle)
    end,
    [M.APPLICABILITY.DIRECT_HARVEST_CONVEYOR] = function(vehicle)
        local profile = getCapabilities(vehicle).harvestProfile
        return profile ~= nil and profile.isDirectDischarge == true
            and M.APPLICABILITY_RULES[M.APPLICABILITY.HARVEST_CONVEYOR](vehicle)
    end,
    [M.APPLICABILITY.CRAWLERS] = function(vehicle)
        return vehicle ~= nil and vehicle.spec_motorized ~= nil
            and AdvancedDamageSystem.getHasCrawlerTracks(vehicle)
    end,
    [M.APPLICABILITY.THREE_POINT_HITCH] = function(vehicle)
        return getCapabilities(vehicle).hasThreePointHitch == true
    end,
    [M.APPLICABILITY.BRAKES] = function(vehicle)
        return hasWheels(vehicle) and vehicle ~= nil and vehicle.getMotor ~= nil
    end,
    [M.APPLICABILITY.STEERING] = function(vehicle)
        -- Crawler-tracked vehicles steer by track speed difference, not a steering linkage.
        return hasWheels(vehicle) and getCapabilities(vehicle).hasCrawlerTracks ~= true
    end,
    [M.APPLICABILITY.FRONT_DRIVEN_AXLE] = function(vehicle)
        if ADS_VehicleProfile.getCatalogValue ~= nil
            and ADS_VehicleProfile.getCatalogValue(vehicle, "equipment.hasFrontDrivenAxle") ~= nil then
            return getCapabilities(vehicle).hasFrontDrivenAxle == true
        end
        local override = getApplicabilityOverride(vehicle, M.APPLICABILITY.FRONT_DRIVEN_AXLE)
        if override ~= nil then
            return override
        end
        local capabilities = getCapabilities(vehicle)
        if type(capabilities.hasFrontDrivenAxle) == "boolean" then
            return capabilities.hasFrontDrivenAxle
        end
        local vehicleType = tostring(capabilities.resolvedVehicleType or "")
        local matchesType = AdvancedDamageSystem ~= nil and AdvancedDamageSystem.matchesVehicleType or nil
        local hasCategory = AdvancedDamageSystem ~= nil and AdvancedDamageSystem.hasStoreCategory or nil
        return hasWheels(vehicle) and capabilities.hasCrawlerTracks ~= true and (
            vehicleType == "tractor"
            or vehicleType == "tractorReverseDriving"
            or vehicleType == "tractorForestry"
            or (matchesType ~= nil and (
                matchesType(capabilities, "tractor")
                or matchesType(capabilities, "tractorReverseDriving")
                or matchesType(capabilities, "tractorForestry")
            ))
            or (hasCategory ~= nil and hasCategory(capabilities, "tractorsS", "tractorsM", "tractorsL"))
        )
    end,
    [M.APPLICABILITY.IMPLEMENT_TILLAGE] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return supportsImplementComponents(caps)
    end,
    [M.APPLICABILITY.IMPLEMENT_SEEDING] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.seeding ~= nil
    end,
    [M.APPLICABILITY.MOWER] = function(vehicle)
        return getMowerCapabilities(vehicle) ~= nil
    end,
    [M.APPLICABILITY.IMPLEMENT_HEADER] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return supportsImplementComponents(caps) and caps.header ~= nil
    end,
    [M.APPLICABILITY.IMPLEMENT_SEEDER] = function(vehicle)
        return ADS_ImplementState.hasSeedRowUnits(getImplementCapabilities(vehicle))
    end,
    [M.APPLICABILITY.SEED_METER] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.seeding ~= nil and caps.seeding.meterDrive ~= "none"
    end,
    [M.APPLICABILITY.SEED_MECHANICAL_METER_DRIVE] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.seeding ~= nil and caps.seeding.meterDrive == "mechanical"
    end,
    [M.APPLICABILITY.SEED_ELECTRIC_METER_DRIVE] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.seeding ~= nil and caps.seeding.meterDrive == "electric"
    end,
    [M.APPLICABILITY.SEED_HYDRAULIC_METER_DRIVE] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.seeding ~= nil and caps.seeding.meterDrive == "hydraulic"
    end,
    [M.APPLICABILITY.SEED_MECHANICAL_FAN] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.seeding ~= nil and caps.seeding.fanDrive == "mechanical"
    end,
    [M.APPLICABILITY.SEED_HYDRAULIC_FAN] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.seeding ~= nil and caps.seeding.fanDrive == "hydraulic"
    end,
    [M.APPLICABILITY.SEED_DISTRIBUTION] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.seeding ~= nil and not caps.seeding.isFrontHopper
            and caps.seeding.delivery == "pneumatic"
    end,
    [M.APPLICABILITY.IMPLEMENT_PLOW] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.tillageProfile == "plow"
    end,
    [M.APPLICABILITY.IMPLEMENT_SUBSOILER] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.tillageProfile == "subsoiler"
    end,
    [M.APPLICABILITY.IMPLEMENT_CULTIVATOR] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.tillageProfile == "cultivator"
    end,
    [M.APPLICABILITY.IMPLEMENT_DISC_HARROW] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.tillageProfile == "discHarrow"
    end,
    [M.APPLICABILITY.IMPLEMENT_ROLLER] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.tillageProfile == "roller"
    end,
    [M.APPLICABILITY.IMPLEMENT_ROTATING_SOIL_BEARINGS] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return supportsImplementComponents(caps) and caps.hasRotatingSoilBearings == true
    end,
    [M.APPLICABILITY.IMPLEMENT_HYDRAULIC_CYLINDERS] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return supportsImplementComponents(caps) and caps.hasHydraulicCylinders == true
    end,
    [M.APPLICABILITY.IMPLEMENT_HYDRAULICS] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return supportsImplementComponents(caps) and (caps.hasHydraulicLines == true or caps.hasHydraulicCylinders == true)
    end,
    [M.APPLICABILITY.IMPLEMENT_HYDRAULIC_LINES] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return supportsImplementComponents(caps)
            and (caps.hasHydraulicLines == true or (caps.header == nil and caps.hasHydraulicCylinders == true))
    end,
    [M.APPLICABILITY.IMPLEMENT_RUNNING_GEAR] = function(vehicle)
        local caps = getImplementCapabilities(vehicle)
        return caps ~= nil and caps.mower ~= nil and caps.hasTransportChassis == true
    end
}

-- ==========================================================
--                     COMPONENT REGISTRY
-- ==========================================================

local workEquipmentConfig = ADS_Config.COMPONENTS.WORK_EQUIPMENT
local workEquipmentCylinderWear = workEquipmentConfig.HYDRAULIC_CYLINDERS.WEAR_EFFECTS
local hosesConfig = ADS_Config.HYDRAULICS.HOSES
local workEquipmentPinsWear = workEquipmentConfig.PINS_BUSHINGS.WEAR_EFFECTS
local trackTensionerConfig = ADS_Config.COMPONENTS.TRACK_TENSIONER
local trackTensionerWear = trackTensionerConfig.WEAR_EFFECTS

-- Harvesting units share service rules and quadratic wear effects;
-- their balance and physical workshop requirements remain explicit per unit.
local function harvestComponent(id, name, config, effectId, failureId, unloading, requires, applicability, options)
    options = options or {}
    local definition = component({
        id = id, name = name,
        applicability = applicability or (unloading and M.APPLICABILITY.HARVEST_AUGER or M.APPLICABILITY.THRESHING_HARVESTER),
        activityMode = options.activityMode
            or (unloading and M.ACTIVITY_MODES.HARVEST_UNLOADING_ACTIVE or M.ACTIVITY_MODES.HARVEST_DRIVE_ACTIVE),
        idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
        idleWear = config.IDLE_WEAR, passiveWear = config.PASSIVE_WEAR,
        nominalLife = config.NOMINAL_LIFE, stressMultiplier = config.STRESS_MULTIPLIER,
        wearFactors = config.WEAR_FACTORS,
        wearEffects = {{
            id = effectId, startProgress = config.WEAR_EFFECT.START_PROGRESS, curve = "quadratic",
            applicability = options.effectApplicability,
            parameters = {value = {min = config.WEAR_EFFECT.MIN_VALUE, max = config.WEAR_EFFECT.MAX_VALUE}}
        }},
        primaryFailureId = failureId, failureModes = options.failureModes or {failureId},
        workshop = {
            requires = requires, repairAllowed = true, quickFixAllowed = config.QUICK_FIX_ALLOWED == true,
            diagnosticDifficulty = config.DIAGNOSTIC_DIFFICULTY,
            laborHours = {repair = config.REPAIR_HOURS, replacement = config.REPLACEMENT_HOURS},
            priceRatio = config.PRICE_RATIO, usedInInitialHistory = false,
            serviceClass = config.EQUIPMENT_LEVEL == 1 and "field" or "shop",
            requiredEquipmentLevel = {repair = config.EQUIPMENT_LEVEL, replacement = config.EQUIPMENT_LEVEL}
        }
    })
    for _, effect in ipairs(options.extraWearEffects or {}) do
        definition.wearEffects[#definition.wearEffects + 1] = effect
    end
    return definition
end

local oilWear = ADS_Config.COMPONENTS.MOTOR_OIL_WEAR_EFFECT

local function motorOilWearEffect(weight)
    local totalWeight = oilWear.CYLINDER_PISTON_CRANKTRAIN + oilWear.CYLINDER_HEAD_VALVE_TRAIN
        + oilWear.TURBOCHARGER
    local scale = weight / (totalWeight * oilWear.REFERENCE_LOSS)
    local points = oilWear.CURVE
    local function extraBurn(_, wear)
        for i = 2, #points do
            local right = points[i]
            if wear <= right[1] then
                local left = points[i - 1]
                local t = (wear - left[1]) / (right[1] - left[1])
                return (left[2] - points[1][2] + t * (right[2] - left[2])) * scale
            end
        end
        return (points[#points][2] - points[1][2]) * scale
    end
    return {
        id = "MOTOR_OIL_CONSUMPTION_MODIFIER",
        startProgress = oilWear.START_PROGRESS,
        exclusiveStart = true,
        continuous = true,
        curve = "linear",
        parameters = { value = extraBurn }
    }
end

local function harvestYieldWearEffect(config)
    local effect = config.YIELD_WEAR_EFFECT
    return {id = "YIELD_REDUCTION_MODIFIER", startProgress = effect.START_PROGRESS,
        applicability = M.APPLICABILITY.FINITE_HARVEST_HOPPER, curve = "quadratic",
        parameters = {value = {min = effect.MIN_VALUE, max = effect.MAX_VALUE}}}
end

-- Soil-engaging implement wear effects begin at <=40% remaining resource
-- (draft from 0.60, speed limit from 0.80 wear progress).
local function soilToolWearEffects(draftMin, draftMax, speedMin, speedMax)
    return {
        {
            id = "IMPLEMENT_DRAFT_FORCE_MODIFIER",
            startProgress = 0.60,
            curve = "quadratic",
            parameters = { value = { min = draftMin, max = draftMax } }
        },
        {
            id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
            startProgress = 0.80,
            curve = "quadratic",
            parameters = { value = { min = speedMin, max = speedMax } }
        }
    }
end

local glowPlugConfig = ADS_Config.COMPONENTS.GLOW_PLUGS

local function coldStartingComponent(data, config, overheatFactor, failureId)
    data.activityMode = M.ACTIVITY_MODES.ENGINE_RUNNING
    data.wearBehavior = M.WEAR_BEHAVIORS.EVENT
    data.referenceEvents = config.CYCLES_AT_DEFAULT_LIFESPAN
    data.startsNewWhenMissing = true
    data.passiveWear = 0
    data.nominalLife = 1
    data.eventWearFactors = {[overheatFactor] = {stress = config.OVERHEAT_STRESS}}
    data.breakdownProgressPerEvent = config.BREAKDOWN_PROGRESS_PER_CYCLE
    data.wearEffects = {}
    for _, effectId in ipairs({"GLOW_PLUG_HEAT_LOSS", "GLOW_PLUG_DURATION_MODIFIER"}) do
        data.wearEffects[#data.wearEffects + 1] = {
            id = effectId,
            startProgress = config.WEAR_START,
            curve = "quadratic",
            parameters = {value = {min = 0, max = config.WEAR_LOSS_MAX}}
        }
    end
    data.primaryFailureId = failureId
    data.failureModes = {failureId}
    data.workshop = {
        requires = {replacement = {}},
        repairAllowed = false,
        quickFixAllowed = false,
        diagnosticDifficulty = config.DIAGNOSTIC_DIFFICULTY,
        laborHours = {replacement = config.REPLACEMENT_LABOR_HOURS},
        priceRatio = config.REPLACEMENT_PRICE_RATIO,
        serviceClass = "field",
        trade = "electrical",
        requiredEquipmentLevel = {replacement = 1}
    }
    return component(data)
end

-- Header mechanisms work at full base wear when they take in crop and at
-- their component's idle fraction while spinning empty. Service deficiencies
-- can still accelerate an unloaded moving part.
local headerConfig = ADS_Config.COMPONENTS.HEADER
local function headerComponent(data)
    local id = data.id
    local isDrive, isFeed = id == "headerDrive", id == "headerFeed"
    local repairs, replacements = data.repairRequires or {}, data.replacementRequires or {}
    local wearFactors = {
        implementWorkOverspeed = isDrive and 3.2 or 2.5,
        wetCrop = isDrive and 3.0 or 2.0,
        implementBearingGreaseDeficit = 5.0,
        implementLooseFasteners = 5.0
    }
    local idleWearFactors = {implementBearingGreaseDeficit = true, implementLooseFasteners = true}
    if isDrive then
        wearFactors.gearOilLubricationDeficit = 6.0
        wearFactors.headerDriveHydraulicLubricationDeficit = 4.0
        idleWearFactors.gearOilLubricationDeficit = true
        idleWearFactors.headerDriveHydraulicLubricationDeficit = true
    elseif not isFeed then
        wearFactors.implementHardSurfaceDrag = 6.0
        idleWearFactors.implementHardSurfaceDrag = true
    end
    if isDrive or isFeed then
        wearFactors.implementChainGreaseDeficit = 5.5
        idleWearFactors.implementChainGreaseDeficit = true
    end

    local wearEffect
    if id == "headerCorn" then
        wearEffect = {id = "HEADER_YIELD_LOSS", startProgress = 0.60, curve = "linear",
            parameters = {value = {min = 0, max = 0.10}}}
    else
        local startProgress, maxReduction = 0.60, -0.25
        if isDrive then startProgress, maxReduction = 0.70, -0.15 end
        if isFeed then startProgress, maxReduction = 0.65, -0.20 end
        wearEffect = {id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER", startProgress = startProgress, curve = "linear",
            parameters = {value = {min = 0, max = maxReduction}}}
    end

    return component({
        id = id,
        name = data.name,
        icon = "images/icons/service/components/" .. (isDrive and "harvestDrive" or id) .. ".dds",
        applicability = function(vehicle)
            local header = getHeaderCapabilities(vehicle)
            return header ~= nil and (isDrive or isFeed or header.workComponentId == id)
        end,
        activityMode = M.ACTIVITY_MODES.IMPLEMENT_WORK_CONTACT,
        idleMode = M.ACTIVITY_MODES.HEADER_DRIVE_ACTIVE,
        idleWear = data.idleWear,
        idleWearFactors = idleWearFactors,
        passiveWear = headerConfig.PASSIVE_WEAR,
        nominalLife = data.life,
        stressMultiplier = headerConfig.STRESS_MULTIPLIER,
        wearEffects = {wearEffect},
        wearFactors = wearFactors,
        eventWearFactors = data.stoneResourceLoss ~= nil
            and {implementStoneImpact = {resourceLoss = data.stoneResourceLoss, stress = data.stoneStress}} or {},
        failureModes = {toFailureId(id)},
        workshop = {
            requires = {repair = repairs, replacement = replacements},
            quickFixAllowed = true,
            diagnosticDifficulty = data.difficulty,
            laborHours = {repair = data.repairHours, replacement = data.replacementHours},
            priceRatio = data.priceRatio,
            usedInInitialHistory = true,
            requiredEquipmentLevel = {repair = #repairs > 0 and 2 or 1, replacement = 1}
        }
    })
end

-- Mowers share cutterbar and drive balance with direct-cut headers.
-- A merger only wears when its own drive is in use, even on a three-unit mower.
local function mowerComponent(id, name, life, idle, price, repair, replace, difficulty)
    local drive, merger = id == "mowerDrive", id == "mowerMerger"
    local suspension, bar = id == "mowerSuspension", id == "mowerBar"
    local cutting = bar or id == "mowerKnife"
    local factors = {implementWorkOverspeed = drive and 3.2 or 2.5, implementLooseFasteners = 5}
    local idleFactors = {implementLooseFasteners = true}
    local grease = suspension and "implementJointGreaseDeficit" or "implementBearingGreaseDeficit"
    factors[grease], idleFactors[grease] = 5, true
    if drive then
        factors.gearOilLubricationDeficit, idleFactors.gearOilLubricationDeficit = 6, true
        factors.implementChainGreaseDeficit, idleFactors.implementChainGreaseDeficit = 5.5, true
    elseif merger then
        factors.mowerMergerHydraulicLubricationDeficit, idleFactors.mowerMergerHydraulicLubricationDeficit = 4, true
    elseif suspension then
        factors.implementVibration, idleFactors.implementVibration = 4, true
    end
    local wear = {}
    if suspension then
        wear[1] = {id = "IMPLEMENT_WORK_AREA_SKIP", continuous = true, curve = "linear",
            startProgress = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.DEFORMATION_START_PROGRESS,
            parameters = {value = {min = 0, max = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.DEFORMATION_MAX_STRIP}}}
    elseif not merger then
        wear[1] = {id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER", curve = "linear",
            startProgress = drive and 0.70 or cutting and 0.60 or 0.65,
            parameters = {value = {min = 0, max = drive and -0.15 or cutting and -0.25 or -0.20}}}
    end
    local crane = not drive and id ~= "mowerKnife"
    return component({
        id = id, name = "ads_component_mower_" .. name,
        icon = "images/icons/service/components/" .. id .. ".dds",
        applicability = function(vehicle)
            local p = getMowerCapabilities(vehicle)
            return p ~= nil and (drive or p.workComponentId == id
                or (suspension and vehicle.spec_AdvancedDamageSystem ~= nil)
                or (merger and p.hasMerger) or (id == "mowerConditioner" and p.hasConditioner))
        end,
        activityMode = merger and M.ACTIVITY_MODES.MOWER_MERGING or M.ACTIVITY_MODES.MOWER_CUTTING,
        idleMode = suspension and M.ACTIVITY_MODES.VEHICLE_MOVING
            or merger and M.ACTIVITY_MODES.MOWER_MERGER_ROTATING or M.ACTIVITY_MODES.MOWER_ROTATING,
        idleWear = idle, idleWearFactors = idleFactors, passiveWear = headerConfig.PASSIVE_WEAR,
        nominalLife = life, stressMultiplier = headerConfig.STRESS_MULTIPLIER,
        wearEffects = wear, wearFactors = factors, failureModes = {toFailureId(id)},
        eventWearFactors = cutting and {implementStoneImpact = {
            resourceLoss = bar and 0.00038 or 0.00055, stress = bar and 0.007 or 0.009}} or {},
        workshop = {
            requires = {repair = bar and {"machining"} or {}, replacement = crane and {"lightCrane"} or {}},
            quickFixAllowed = true, diagnosticDifficulty = difficulty, usedInInitialHistory = true,
            laborHours = {repair = repair, replacement = replace}, priceRatio = price,
            requiredEquipmentLevel = {repair = bar and 2 or 1, replacement = 1}
        }
    })
end

M.REGISTRY = {
    system("engine", "ads_spec_system_engine", M.APPLICABILITY.COMBUSTION_ENGINE, {
        assembly("engineCore", "ads_component_assembly_engine_core", nil, {
            component({
                id = "cylinderPistonCranktrain",
                name = "ads_component_cylinder_piston_cranktrain",
                activityMode = M.ACTIVITY_MODES.ENGINE_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_IDLE,
                applyFactorsInIdle = true,
                idleWear = 0.50,
                passiveWear = 0.00,
                nominalLife = 1.20,
                stressMultiplier = 8.00,
                wearFactors = {
                    engineLubricationDeficit = 12.00,
                    engineLoad = 1.05,
                    lugging = 2.55,
                    airRestriction = 0.12,
                    engineDeposits = 0.12,
                    coldEngine = 27.00,
                    engineOverheat = 75.00
                },
                wearEffects = {
                    {
                        id = "EXHAUST_SMOKE_EFFECT",
                        startProgress = ADS_Config.COMPONENTS.CYLINDER_PISTON_CRANKTRAIN.EXHAUST_WEAR_EFFECT.START_PROGRESS,
                        curve = "linear",
                        continuous = true,
                        parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.COMPONENTS.CYLINDER_PISTON_CRANKTRAIN.EXHAUST_WEAR_EFFECT),
                        metadata = {
                            profile = ADS_Config.COMPONENTS.CYLINDER_PISTON_CRANKTRAIN.EXHAUST_WEAR_EFFECT.PROFILE
                        }
                    },
                    motorOilWearEffect(oilWear.CYLINDER_PISTON_CRANKTRAIN),
                    {
                        id = "ENGINE_TORQUE_MODIFIER",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.03, max = -0.12 }
                        }
                    }
                },
                failureModes = { "CYLINDER_PISTON_CRANKTRAIN_FAILURE", "ENGINE_SEIZURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"heavyCrane", "machining"}, replacement = {"heavyCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.70,
                    laborHours = {
                        repair = 4.0,
                        replacement = 3.0
                    },
                    priceRatio = 0.105,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "cylinderHeadValveTrain",
                name = "ads_component_cylinder_head_valve_train",
                activityMode = M.ACTIVITY_MODES.ENGINE_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_IDLE,
                applyFactorsInIdle = true,
                idleWear = 0.50,
                passiveWear = 0.01,
                nominalLife = 1.15,
                stressMultiplier = 10.00,
                wearFactors = {
                    engineLubricationDeficit = 8.50,
                    engineLoad = 0.68,
                    engineDeposits = 0.25,
                    coldEngine = 24.00,
                    engineOverheat = 100.00
                },
                wearEffects = {
                    {
                        id = "EXHAUST_SMOKE_EFFECT",
                        startProgress = ADS_Config.COMPONENTS.CYLINDER_HEAD_VALVE_TRAIN.EXHAUST_WEAR_EFFECT.START_PROGRESS,
                        curve = "linear",
                        continuous = true,
                        parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.COMPONENTS.CYLINDER_HEAD_VALVE_TRAIN.EXHAUST_WEAR_EFFECT),
                        metadata = {
                            profile = ADS_Config.COMPONENTS.CYLINDER_HEAD_VALVE_TRAIN.EXHAUST_WEAR_EFFECT.PROFILE
                        }
                    },
                    {
                        id = "VALVE_TRAIN_NOISE_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.10, max = 0.45 }
                        }
                    },
                    motorOilWearEffect(oilWear.CYLINDER_HEAD_VALVE_TRAIN),
                    {
                        id = "ENGINE_TORQUE_MODIFIER",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.02, max = -0.10 }
                        }
                    }
                },
                failureModes = { "CYLINDER_HEAD_VALVE_TRAIN_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"lightCrane", "machining"}, replacement = {"lightCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.65,
                    laborHours = {
                        repair = 4.0,
                        replacement = 2.5
                    },
                    priceRatio = 0.065,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            })
        }),
        assembly("engineAirAndLubrication", "ads_component_assembly_engine_air_lubrication", nil, {
            component({
                id = "turbocharger",
                name = "ads_component_turbocharger",
                activityMode = M.ACTIVITY_MODES.ENGINE_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_IDLE,
                applyFactorsInIdle = true,
                idleWear = 0.25,
                passiveWear = 0.02,
                applicability = M.APPLICABILITY.TURBOCHARGED_ENGINE,
                nominalLife = 0.90,
                stressMultiplier = 16.00,
                wearFactors = {
                    engineLubricationDeficit = 12.00,
                    engineLoad = 1.12,
                    airRestriction = 0.44,
                    engineDeposits = 0.20,
                    coldEngine = 21.00,
                    engineOverheat = 80.00
                },
                wearEffects = {
                    {
                        id = "TURBO_WHISTLE_NOISE_EFFECT",
                        startProgress = 0.45,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.05, max = 0.30 }
                        }
                    },
                    {
                        id = "ENGINE_TORQUE_MODIFIER",
                        startProgress = 0.55,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.02, max = -0.18 }
                        }
                    },
                    motorOilWearEffect(oilWear.TURBOCHARGER),
                    {
                        id = "EXHAUST_SMOKE_EFFECT",
                        startProgress = ADS_Config.COMPONENTS.TURBOCHARGER.OIL_EXHAUST_WEAR_EFFECT.START_PROGRESS,
                        curve = "linear",
                        continuous = true,
                        parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.COMPONENTS.TURBOCHARGER.OIL_EXHAUST_WEAR_EFFECT),
                        metadata = {
                            profile = ADS_Config.COMPONENTS.TURBOCHARGER.OIL_EXHAUST_WEAR_EFFECT.PROFILE
                        }
                    },
                    {
                        id = "EXHAUST_SMOKE_EFFECT",
                        startProgress = ADS_Config.COMPONENTS.TURBOCHARGER.BOOST_EXHAUST_WEAR_EFFECT.START_PROGRESS,
                        curve = "linear",
                        continuous = true,
                        parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.COMPONENTS.TURBOCHARGER.BOOST_EXHAUST_WEAR_EFFECT),
                        metadata = {
                            profile = ADS_Config.COMPONENTS.TURBOCHARGER.BOOST_EXHAUST_WEAR_EFFECT.PROFILE
                        }
                    }
                },
                failureModes = { "TURBOCHARGER_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"bench"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.45,
                    laborHours = {
                        repair = 2.0,
                        replacement = 1.0
                    },
                    priceRatio = 0.032,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            }),
            component({
                id = "engineOilPump",
                name = "ads_component_engine_oil_pump",
                activityMode = M.ACTIVITY_MODES.ENGINE_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_IDLE,
                applyFactorsInIdle = true,
                idleWear = 0.65,
                passiveWear = 0.00,
                nominalLife = 1.05,
                stressMultiplier = 14.00,
                wearFactors = {
                    engineLubricationDeficit = 7.50,
                    engineLoad = 0.68,
                    coldEngine = 30.00,
                    engineOverheat = 35.00
                },
                wearEffects = {
                    {
                        id = "ENGINE_LUBRICATION_LEVEL_MODIFIER",
                        startProgress = 0.55,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.02, max = -ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.PUMP_INITIAL_LOSS }
                        }
                    }
                },
                failureModes = { "ENGINE_OIL_PUMP_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"lift", "machining"}, replacement = {"lift"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.70,
                    laborHours = {
                        repair = 2.5,
                        replacement = 1.5
                    },
                    priceRatio = 0.018,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            })
        }),
        assembly("coldStart", "ads_component_assembly_cold_start", M.APPLICABILITY.DIESEL_ENGINE, {
            coldStartingComponent({
                id = "glowPlugSet",
                name = "ads_component_glow_plug_set",
                wearEvent = "glowCycle",
                stressMultiplier = glowPlugConfig.INJECTOR_STRESS_MULTIPLIER,
                wearFactors = {glowInjectorStress = 1},
                stressOnlyFactors = {glowInjectorStress = true}
            }, glowPlugConfig, "glowOverheat", "GLOW_PLUG_FAILURE"),
            coldStartingComponent({
                id = "intakeAirHeater",
                name = "ads_component_intake_air_heater",
                wearEvent = "intakeHeatCycle"
            }, ADS_Config.COMPONENTS.INTAKE_HEATER, "intakeOverheat", "INTAKE_AIR_HEATER_FAILURE")
        }),
        assembly("fuelInjection", "ads_component_assembly_fuel_injection", nil, {
            component({
                id = "highPressureFuelPump",
                name = "ads_component_high_pressure_fuel_pump",
                -- TODO: Restrict this to engines with a compatible high-pressure injection system;
                -- not every combustion engine uses common-rail or an equivalent high-pressure pump.
                activityMode = M.ACTIVITY_MODES.ENGINE_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_IDLE,
                applyFactorsInIdle = true,
                idleWear = 0.60,
                passiveWear = 0.00,
                nominalLife = 0.95,
                stressMultiplier = 14.00,
                wearFactors = {
                    lowFuelStarvation = 3.20,
                    coldFuel = ADS_Config.FACTORS.COLD_FUEL.PUMP_WEAR_MULTIPLIER,
                    highFuelDemand = 1.27,
                    fuelFilterRestriction = 4.00
                },
                wearEffects = {
                    {
                        id = "ENGINE_HARD_START_MODIFIER",
                        startProgress = ADS_Config.COMPONENTS.HARD_START.PUMP_WEAR_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.5, max = 2.0 }
                        }
                    },
                    {
                        id = "IDLE_HUNTING_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.015, max = 0.05 },
                            period = { min = 2200, max = 1900 }
                        }
                    },
                    {
                        id = "ENGINE_TORQUE_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.02, max = -0.10 }
                        }
                    },
                    {
                        id = "ENGINE_HESITATION_CHANCE",
                        startProgress = 0.80,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 1.0, max = 0.75 },
                            duration = { min = 200, max = 350 },
                            amplitude = { min = 0.15, max = 0.30 },
                            motorLoad = { min = 0.95, max = 0.85 }
                        }
                    }
                },
                -- TODO: Apply secondary damage to injectorSet when this pump fails destructively:
                -- metal debris can travel through the rail and damage injectors. The secondaryDamage
                -- data is not executed yet, so do not add inactive configuration here.
                failureModes = { "HIGH_PRESSURE_FUEL_PUMP_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"bench"}, replacement = {"scanner?"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.70,
                    laborHours = {
                        repair = 2.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.028,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "injectorSet",
                name = "ads_component_injector_set",
                activityMode = M.ACTIVITY_MODES.ENGINE_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_IDLE,
                applyFactorsInIdle = true,
                idleWear = 0.60,
                passiveWear = 0.01,
                nominalLife = 0.85,
                stressMultiplier = 10.00,
                wearFactors = {
                    lowFuelStarvation = 1.00,
                    coldFuel = ADS_Config.FACTORS.COLD_FUEL.INJECTOR_WEAR_MULTIPLIER,
                    engineDeposits = 0.64,
                    highFuelDemand = 0.90
                },
                wearEffects = {
                    {
                        id = "IDLE_HUNTING_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.05 },
                            period = { min = 2500, max = 2000 }
                        }
                    },
                    {
                        id = "FUEL_CONSUMPTION_MODIFIER",
                        startProgress = 0.65,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.03, max = 0.15 }
                        }
                    },
                    {
                        id = "EXHAUST_SMOKE_EFFECT",
                        startProgress = ADS_Config.COMPONENTS.INJECTOR_SET.EXHAUST_WEAR_EFFECT.START_PROGRESS,
                        curve = "linear",
                        continuous = true,
                        parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.COMPONENTS.INJECTOR_SET.EXHAUST_WEAR_EFFECT),
                        metadata = {
                            profile = ADS_Config.COMPONENTS.INJECTOR_SET.EXHAUST_WEAR_EFFECT.PROFILE
                        }
                    },
                    {
                        id = "ENGINE_TORQUE_MODIFIER",
                        startProgress = 0.75,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.02, max = -0.12 }
                        }
                    },
                    {
                        id = "ENGINE_HESITATION_CHANCE",
                        startProgress = 0.80,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 1.0, max = 0.75 },
                            duration = { min = 200, max = 300 },
                            amplitude = { min = 0.25, max = 0.45 },
                            motorLoad = { min = 0.95, max = 0.85 }
                        }
                    },
                    {
                        id = "ENGINE_HARD_START_MODIFIER",
                        startProgress = ADS_Config.COMPONENTS.HARD_START.INJECTOR_WEAR_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.5, max = 2.0 }
                        }
                    }
                },
                -- TODO: Add a dedicated rough-combustion sound effect for worn injectors;
                -- existing engine sounds do not distinguish injector misfire or diesel knock.
                failureModes = { "INJECTOR_SET_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"bench"}, replacement = {"scanner?"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.65,
                    laborHours = {
                        repair = 2.0,
                        replacement = 1.0
                    },
                    priceRatio = 0.024,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            })
        })
    }),

    system("cooling", "ads_spec_system_cooling", M.APPLICABILITY.COMBUSTION_ENGINE, {
        assembly("coolingCircuit", "ads_component_assembly_cooling_circuit", nil, {
            component({
                id = "radiator",
                name = "ads_component_radiator",
                activityMode = M.ACTIVITY_MODES.ENGINE_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_IDLE,
                applyFactorsInIdle = true,
                idleWear = 0.40,
                passiveWear = 0.05,
                nominalLife = 1.00,
                stressMultiplier = 10.00,
                wearFactors = {
                    coolantQualityDeficit = 3.20,
                    coolantLevelDeficit = 1.60,
                    vibration = 16.20,
                    weatherExposure = 0.24
                },
                wearEffects = {
                    {
                        id = "COOLANT_LEAK_RATE_MODIFIER",
                        startProgress = 0.80,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.20 }
                        }
                    }
                },
                -- TODO: Add a dedicated pressurized coolant-leak/steam-hiss sound for a hot engine;
                -- no existing sample represents a leaking radiator accurately.
                failureModes = { "RADIATOR_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"welding"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.30,
                    laborHours = {
                        repair = 1.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.020,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            }),
            component({
                id = "coolantPump",
                name = "ads_component_coolant_pump",
                activityMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                passiveWear = 0.01,
                nominalLife = 0.85,
                stressMultiplier = 14.00,
                wearFactors = {
                    coolantQualityDeficit = 4.00,
                    coolantLevelDeficit = 8.00,
                    coldCoolantLoad = 9.00,
                    vibration = 7.20
                },
                wearEffects = {
                    {
                        id = "COOLANT_LEAK_RATE_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.15 }
                        }
                    },
                    {
                        -- Bearing wear becomes audible before the pump fails.
                        id = "COOLANT_PUMP_BEARING_NOISE_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.10, max = 0.35 }
                        }
                    }
                },
                failureModes = { "COOLANT_PUMP_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"machining"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.50,
                    laborHours = {
                        repair = 1.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.010,
                    usedInInitialHistory = false,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            }),
            component({
                id = "thermostat",
                name = "ads_component_thermostat",
                activityMode = M.ACTIVITY_MODES.THERMOSTAT_REGULATING,
                -- Active regulation has priority; ENGINE_RUNNING therefore becomes
                -- the stationary-valve state while the engine is still operating.
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                applyFactorsInIdle = true,
                idleWear = 0.20,
                passiveWear = 0.00,
                nominalLife = 0.90,
                stressMultiplier = 14.00,
                wearFactors = {
                    coolantQualityDeficit = 3.20
                },
                wearEffects = {
                    {
                        id = "THERMOSTAT_RESPONSE_MODIFIER",
                        startProgress = 0.65,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.05, max = -0.35 }
                        }
                    },
                    {
                        id = "THERMOSTAT_INTERMITTENT_STICK_EFFECT",
                        startProgress = 0.75,
                        curve = "quadratic",
                        parameters = {
                            -- Mean active-regulation time between incidents, in minutes.
                            value = { min = 30.0, max = 6.0 },
                            duration = { min = 2000, max = 12000 }
                        }
                    },
                    {
                        id = "THERMOSTAT_MAX_OPENING_LIMIT",
                        startProgress = 0.80,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.95, max = 0.80 }
                        }
                    },
                    {
                        id = "THERMOSTAT_MIN_OPENING_LIMIT",
                        startProgress = 0.85,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.12 }
                        }
                    }
                },
                -- TODO: Revisit during the dedicated sound pass. No existing sample
                -- represents subtle thermostat-housing chatter accurately.
                failureModes = { "THERMOSTAT_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {}, replacement = {}},
                    repairAllowed = false,
                    diagnosticDifficulty = 0.55,
                    laborHours = {
                        repair = 1.0,
                        replacement = 1.0
                    },
                    priceRatio = 0.003,
                    usedInInitialHistory = false,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            }),
            component({
                id = "coolingFanDrive",
                name = "ads_component_cooling_fan_drive",
                activityMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                passiveWear = 0.02,
                nominalLife = 0.90,
                stressMultiplier = 14.00,
                wearFactors = {
                    coolingDemand = 1.50,
                    vibration = 16.20
                },
                wearEffects = {
                    {
                        id = "FAN_CLUTCH_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.02, max = -0.15 }
                        }
                    },
                    {
                        id = "FAN_CLUTCH_NOISE_EFFECT",
                        startProgress = 0.80,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.15, max = 0.40 }
                        }
                    }
                },
                failureModes = { "COOLING_FAN_DRIVE_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"machining"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.45,
                    laborHours = {
                        repair = 1.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.009,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            })
        })
    }),

    system("electrical", "ads_spec_system_electrical", M.APPLICABILITY.ALWAYS, {
        assembly("powerGenerationAndStarting", "ads_component_assembly_power_starting", nil, {
            component({
                id = "alternator",
                name = "ads_component_alternator",
                activityMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                applicability = M.APPLICABILITY.COMBUSTION_ENGINE,
                passiveWear = 0.04,
                nominalLife = 0.90,
                stressMultiplier = 10.00,
                wearFactors = {
                    alternatorLoad = 1.00,
                    engineOverheat = 35.00,
                    vibration = 19.80,
                    weatherExposure = 0.20
                },
                wearEffects = {
                    {
                        id = "ALTERNATOR_OUTPUT_MODIFIER",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = -0.03, max = -0.20 }
                        }
                    },
                    {
                        -- Bearing wear becomes audible before the alternator fails.
                        id = "ALTERNATOR_BEARING_NOISE_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.10, max = 0.35 }
                        }
                    }
                },
                failureModes = { "ALTERNATOR_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"machining"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.40,
                    laborHours = {
                        repair = 1.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.009,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    trade = "electrical",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            }),
            component({
                id = "starterMotor",
                name = "ads_component_starter_motor",
                activityMode = M.ACTIVITY_MODES.CRANKING,
                wearBehavior = M.WEAR_BEHAVIORS.EVENT,
                wearEvent = "starterAttempt",
                referenceEvents = ADS_Config.COMPONENTS.STARTER_CYCLES_AT_DEFAULT_LIFESPAN,
                estimatedEventsPerHour = ADS_Config.COMPONENTS.STARTER_ESTIMATED_CYCLES_PER_OPERATING_HOUR,
                passiveWear = 0.03,
                applicability = M.APPLICABILITY.COMBUSTION_ENGINE,
                nominalLife = ADS_Config.COMPONENTS.STARTER_NOMINAL_LIFE,
                stressMultiplier = ADS_Config.COMPONENTS.STARTER_STRESS_MULTIPLIER,
                wearFactors = {
                    cranking = ADS_Config.COMPONENTS.STARTER_CRANKING_WEAR_MULTIPLIER
                },
                wearEffects = {
                    {
                        id = "ENGINE_HARD_START_MODIFIER",
                        startProgress = ADS_Config.COMPONENTS.STARTER_WEAR_HARD_START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = {
                                min = ADS_Config.COMPONENTS.STARTER_WEAR_HARD_START_SECONDS_MIN,
                                max = ADS_Config.COMPONENTS.STARTER_WEAR_HARD_START_SECONDS_MAX
                            }
                        }
                    },
                    {
                        id = "STARTER_CURRENT_DRAW_MODIFIER",
                        startProgress = ADS_Config.COMPONENTS.STARTER_WEAR_CURRENT_DRAW_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = {
                                min = ADS_Config.COMPONENTS.STARTER_WEAR_CURRENT_DRAW_MIN,
                                max = ADS_Config.COMPONENTS.STARTER_WEAR_CURRENT_DRAW_MAX
                            }
                        }
                    }
                },
                failureModes = { "STARTER_MOTOR_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"machining"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.35,
                    laborHours = {
                        repair = 1.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.007,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    trade = "electrical",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            })
        }),
        assembly("engineElectronics", "ads_component_assembly_engine_electronics", M.APPLICABILITY.COMBUSTION_ENGINE, {
            component({
                id = "engineControlUnit",
                name = "ads_component_engine_control_unit",
                activityMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                applicability = M.APPLICABILITY.ELECTRONIC_ENGINE_CONTROL,
                passiveWear = 0.01,
                nominalLife = ADS_Config.COMPONENTS.ECU_NOMINAL_LIFE,
                stressMultiplier = ADS_Config.COMPONENTS.ECU_STRESS_MULTIPLIER,
                wearFactors = {
                    engineOverheat = ADS_Config.COMPONENTS.ECU_ENGINE_OVERHEAT_WEAR_MULTIPLIER,
                    vibration = ADS_Config.COMPONENTS.ECU_VIBRATION_WEAR_MULTIPLIER
                },
                wearEffects = {
                    {
                        id = "ENGINE_HESITATION_CHANCE",
                        startProgress = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            -- Mean engine-running time between incidents, in minutes.
                            value = {
                                min = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_MEAN_MINUTES_MIN,
                                max = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_MEAN_MINUTES_MAX
                            },
                            duration = {
                                min = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_DURATION_MS_MIN,
                                max = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_DURATION_MS_MAX
                            },
                            amplitude = {
                                min = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_AMPLITUDE_MIN,
                                max = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_AMPLITUDE_MAX
                            },
                            motorLoad = {
                                min = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_MOTOR_LOAD_MIN,
                                max = ADS_Config.COMPONENTS.ECU_WEAR_HESITATION_MOTOR_LOAD_MAX
                            }
                        }
                    }
                },
                failureModes = { "ENGINE_CONTROL_UNIT_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"bench"}, replacement = {"scanner"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.85,
                    laborHours = {
                        repair = 2.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.015,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    trade = "electrical",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "engineWiringHarness",
                name = "ads_component_engine_wiring_harness",
                activityMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                passiveWear = 0.05,
                nominalLife = 0.90,
                stressMultiplier = 12.00,
                wearFactors = {
                    engineOverheat = 55.00,
                    vibration = 25.20,
                    weatherExposure = 0.80
                },
                failureModes = { "ENGINE_WIRING_HARNESS_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"scanner"}, replacement = {"scanner"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.90,
                    laborHours = {
                        repair = 2.0,
                        replacement = 1.0
                    },
                    priceRatio = 0.012,
                    usedInInitialHistory = false,
                    serviceClass = "field",
                    trade = "electrical",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            })
        })
    }),

    system("transmission", "ads_spec_system_transmission", M.APPLICABILITY.COMBUSTION_ENGINE, {
        assembly("tractionCoupling", "ads_component_assembly_traction_coupling", nil, {
            component({
                id = "dryClutchPack",
                name = "ads_component_dry_clutch_pack",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.05,
                applicability = M.APPLICABILITY.MANUAL_TRANSMISSION,
                nominalLife = 0.70,
                stressMultiplier = 18.00,
                wearFactors = {
                    pullOverload = 1.12,
                    heavyTrailer = 1.30,
                    wheelSlip = 4.50,
                    lugging = 6.00
                },
                failureModes = { "DRY_CLUTCH_PACK_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"heavyCrane", "machining"}, replacement = {"heavyCrane"}},
                    complexRequires = {replacement = {"scanner"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.25,
                    laborHours = {
                        repair = 3.0,
                        replacement = 2.0
                    },
                    priceRatio = 0.018,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "powershiftClutchPack",
                name = "ads_component_powershift_clutch_pack",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                applyFactorsInIdle = true,
                idleWear = 0.20,
                passiveWear = 0.00,
                applicability = M.APPLICABILITY.POWERSHIFT_TRANSMISSION,
                nominalLife = 0.95,
                stressMultiplier = 16.00,
                wearFactors = {
                    transmissionLubricationStress = 12.00,
                    pullOverload = 1.27,
                    heavyTrailer = 1.20,
                    lugging = 5.50,
                    coldTransmission = 27.00,
                    transmissionOverheat = 90.00
                },
                wearEffects = {
                    {
                        id = "CLUTCH_SLIP_EFFECT",
                        startProgress = 0.65,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.30 }
                        }
                    }
                },
                failureModes = { "POWERSHIFT_CLUTCH_PACK_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"heavyCrane", "machining"}, replacement = {"heavyCrane"}},
                    complexRequires = {replacement = {"scanner"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.70,
                    laborHours = {
                        repair = 3.5,
                        replacement = 2.0
                    },
                    priceRatio = 0.045,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "torqueConverter",
                primaryFailureId = "TORQUE_CONVERTER_LOCKUP_CLUTCH_FAILURE",
                name = "ads_component_torque_converter",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                applyFactorsInIdle = true,
                idleWear = 0.40,
                passiveWear = 0.00,
                applicability = M.APPLICABILITY.AUTOMATIC_TRANSMISSION,
                nominalLife = 1.05,
                stressMultiplier = 10.00,
                wearFactors = {
                    transmissionLubricationStress = 12.00,
                    pullOverload = 1.20,
                    heavyTrailer = 1.30,
                    coldTransmission = 21.00,
                    transmissionOverheat = 100.00
                },
                wearEffects = {
                    {
                        id = "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.40 }
                        }
                    }
                },
                failureModes = { "TORQUE_CONVERTER_LOCKUP_CLUTCH_FAILURE" },
                workshop = {
                    repairAllowed = true,
                    diagnosticDifficulty = 0.65,
                    laborHours = {
                        repair = 3.5,
                        replacement = 2.0
                    },
                    priceRatio = 0.040,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "cvtVariator",
                name = "ads_component_cvt_variator",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                applyFactorsInIdle = true,
                idleWear = 0.30,
                passiveWear = 0.00,
                applicability = M.APPLICABILITY.CVT_TRANSMISSION,
                nominalLife = 0.90,
                stressMultiplier = 16.00,
                wearFactors = {
                    transmissionLubricationStress = 12.00,
                    pullOverload = 1.35,
                    heavyTrailer = 1.30,
                    lugging = 4.00,
                    coldTransmission = 30.00,
                    transmissionOverheat = 100.00
                },
                wearEffects = {
                    {
                        id = "CVT_SLIP_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.30 }
                        }
                    }
                },
                failureModes = { "CVT_VARIATOR_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"heavyCrane", "bench"}, replacement = {"heavyCrane", "scanner"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.75,
                    laborHours = {
                        repair = 4.0,
                        replacement = 2.5
                    },
                    priceRatio = 0.075,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            })
        }),
        assembly("gearbox", "ads_component_assembly_gearbox", nil, {
            component({
                id = "manualGearSet",
                name = "ads_component_manual_gear_set",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.00,
                applicability = M.APPLICABILITY.MANUAL_TRANSMISSION,
                nominalLife = 1.15,
                stressMultiplier = 8.00,
                wearFactors = {
                    transmissionLubricationStress = 8.00,
                    pullOverload = 1.05,
                    heavyTrailer = 1.10,
                    lugging = 8.00,
                    coldTransmission = 21.00,
                    transmissionOverheat = 50.00
                },
                wearEffects = {
                    {
                        id = "GEAR_SHIFT_FAILURE_CHANCE",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            -- Probability per distinct gear-change attempt; duration is milliseconds.
                            value = { min = 0.02, max = 0.15 },
                            duration = { min = 750, max = 1500 }
                        }
                    },
                    {
                        id = "GEAR_REJECTION_CHANCE",
                        startProgress = 0.85,
                        curve = "quadratic",
                        parameters = {
                            -- Mean high-load running time between incidents, in minutes.
                            value = { min = 60.0, max = 20.0 },
                            duration = { min = 2000, max = 2000 }
                        }
                    }
                },
                failureModes = { "MANUAL_GEAR_SET_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"heavyCrane", "machining"}, replacement = {"heavyCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.65,
                    laborHours = {
                        repair = 4.0,
                        replacement = 2.5
                    },
                    priceRatio = 0.070,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "powershiftGearSet",
                name = "ads_component_powershift_gear_set",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.15,
                passiveWear = 0.00,
                applicability = M.APPLICABILITY.POWERSHIFT_TRANSMISSION,
                nominalLife = 1.00,
                stressMultiplier = 10.00,
                wearFactors = {
                    transmissionLubricationStress = 9.00,
                    pullOverload = 1.12,
                    heavyTrailer = 1.20,
                    lugging = 6.00,
                    coldTransmission = 27.00,
                    transmissionOverheat = 70.00
                },
                wearEffects = {
                    {
                        id = "TRANSMISSION_INTERNAL_DRAG_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.40 }
                        }
                    },
                    {
                        -- Gear wear becomes audible before the failure.
                        id = "GEARBOX_WHINE_NOISE_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.10, max = 0.35 }
                        },
                    },
                },
                failureModes = { "POWERSHIFT_GEAR_SET_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"heavyCrane", "machining"}, replacement = {"heavyCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.75,
                    laborHours = {
                        repair = 4.0,
                        replacement = 3.0
                    },
                    priceRatio = 0.090,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "automaticGearSet",
                name = "ads_component_automatic_gear_set",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.20,
                passiveWear = 0.00,
                applicability = M.APPLICABILITY.AUTOMATIC_TRANSMISSION,
                nominalLife = 1.05,
                stressMultiplier = 10.00,
                wearFactors = {
                    transmissionLubricationStress = 12.00,
                    pullOverload = 1.10,
                    heavyTrailer = 1.10,
                    coldTransmission = 27.00,
                    transmissionOverheat = 90.00
                },
                wearEffects = {
                    {
                        id = "TRANSMISSION_INTERNAL_DRAG_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.02, max = 0.40 }
                        }
                    },
                    {
                        -- Gear wear becomes audible before the failure.
                        id = "GEARBOX_WHINE_NOISE_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.10, max = 0.35 }
                        },
                    },
                },
                failureModes = { "AUTOMATIC_GEAR_SET_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"heavyCrane", "machining"}, replacement = {"heavyCrane", "scanner"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.75,
                    laborHours = {
                        repair = 4.0,
                        replacement = 2.5
                    },
                    priceRatio = 0.085,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "transmissionHydraulicControl",
                name = "ads_component_transmission_hydraulic_control",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                applyFactorsInIdle = true,
                idleWear = 0.55,
                passiveWear = 0.00,
                applicability = M.APPLICABILITY.TRANSMISSION_HYDRAULIC_CONTROL,
                nominalLife = 1.00,
                stressMultiplier = 16.00,
                wearFactors = {
                    transmissionLubricationStress = 12.00,
                    pullOverload = 0.68,
                    coldTransmission = 36.00,
                    transmissionOverheat = 100.00
                },
                wearEffects = {
                    {
                        id = "TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT",
                        applicability = M.APPLICABILITY.HYDRAULIC_STEPPED_TRANSMISSION,
                        startProgress = 0.65,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.05, max = 0.30 },
                            duration = { min = 100, max = 300 }
                        }
                    },
                    {
                        id = "CVT_PRESSURE_DROP_CHANCE",
                        applicability = M.APPLICABILITY.CVT_TRANSMISSION,
                        startProgress = 0.65,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 12.0, max = 3.0 },
                            duration = { min = 250, max = 900 }
                        }
                    },
                    {
                        id = "CVT_MAX_RATIO_MODIFIER",
                        applicability = M.APPLICABILITY.CVT_TRANSMISSION,
                        startProgress = 0.80,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.03, max = 0.15 }
                        }
                    },
                    {
                        id = "TRANSMISSION_OIL_CONSUMPTION_MODIFIER",
                        startProgress = 0.65,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.30, max = 2.00 }
                        }
                    }
                },
                failureModes = { "TRANSMISSION_HYDRAULIC_CONTROL_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"bench"}, replacement = {"lift", "scanner?"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.85,
                    laborHours = {
                        repair = 3.0,
                        replacement = 1.5
                    },
                    priceRatio = 0.038,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            })
        }),
        assembly("finalDrive", "ads_component_assembly_final_drive", nil, {
            component({
                id = "differentialFinalDrive",
                name = "ads_component_differential_final_drive",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.01,
                nominalLife = 1.15,
                stressMultiplier = 10.00,
                wearFactors = {
                    finalDriveLubricationStress = 8.00,
                    pullOverload = 1.27,
                    heavyTrailer = 1.40,
                    wheelSlip = 4.00,
                    lugging = 5.50,
                    vibration = 7.20
                },
                wearEffects = {
                    {
                        id = "DRIVE_AXLE_DRAG_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.0, max = 0.40 }
                        }
                    },
                    {
                        id = "TRANSMISSION_OIL_CONSUMPTION_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.20, max = 1.50 }
                        }
                    },
                    {
                        -- Gear wear becomes audible before the failure.
                        id = "FINAL_DRIVE_WHINE_NOISE_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.10, max = 0.35 }
                        },
                    },
                },
                failureModes = { "DIFFERENTIAL_FINAL_DRIVE_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"heavyCrane", "machining"}, replacement = {"heavyCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.70,
                    laborHours = {
                        repair = 3.5,
                        replacement = 2.0
                    },
                    priceRatio = 0.060,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "finalReductionSet",
                name = "ads_component_final_reduction_set",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.02,
                nominalLife = 0.95,
                stressMultiplier = 8.00,
                wearFactors = {
                    finalDriveLubricationStress = 4.00,
                    pullOverload = 1.20,
                    heavyTrailer = 1.20,
                    wheelSlip = 10.00,
                    vibration = 16.20
                },
                wearEffects = {
                    {
                        id = "DRIVE_AXLE_DRAG_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.0, max = 0.35 }
                        }
                    },
                    {
                        id = "TRANSMISSION_OIL_CONSUMPTION_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.20, max = 1.50 }
                        }
                    },
                    {
                        -- Gear wear becomes audible before the failure.
                        id = "FINAL_DRIVE_WHINE_NOISE_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.10, max = 0.35 }
                        },
                    },
                },
                failureModes = { "FINAL_REDUCTION_SET_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"jack", "lightCrane", "machining"}, replacement = {"jack", "lightCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.65,
                    laborHours = {
                        repair = 3.0,
                        replacement = 2.0
                    },
                    priceRatio = 0.045,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            })
        }),
        assembly("ptoDrive", "ads_component_assembly_pto_drive", M.APPLICABILITY.PTO, {
            component({
                id = "ptoClutch",
                name = "ads_component_pto_clutch",
                activityMode = M.ACTIVITY_MODES.PTO_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.00,
                nominalLife = 0.75,
                stressMultiplier = 16.00,
                wearFactors = {
                    ptoLoad = 1.05,
                    ptoSharpAngle = 5.60,
                    vibration = 12.60,
                    transmissionLubricationStress = 6.00
                },
                eventWearFactors = {
                    ptoEngagementShock = {
                        resourceLoss = ADS_Config.FACTORS.PTO_ENGAGEMENT_SHOCK.CLUTCH_RESOURCE_LOSS,
                        stress = ADS_Config.FACTORS.PTO_ENGAGEMENT_SHOCK.CLUTCH_STRESS
                    }
                },
                wearEffects = {
                    {
                        id = "PTO_AUTO_DISENGAGE_CHANCE",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 45.0, max = 12.0 }
                        }
                    }
                },
                failureModes = { "PTO_CLUTCH_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"lightCrane", "machining"}, replacement = {"lightCrane"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.35,
                    laborHours = {
                        repair = 2.5,
                        replacement = 1.5
                    },
                    priceRatio = 0.020,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            component({
                id = "ptoDriveShaft",
                name = "ads_component_pto_drive_shaft",
                activityMode = M.ACTIVITY_MODES.PTO_SHAFT_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.04,
                nominalLife = 0.75,
                stressMultiplier = 10.00,
                wearFactors = {
                    ptoLoad = 1.00,
                    ptoSharpAngle = 8.00,
                    vibration = 16.00,
                    ptoGreaseDeficit = 4.00,
                    transmissionLubricationStress = 3.00
                },
                eventWearFactors = {
                    ptoEngagementShock = {
                        resourceLoss = ADS_Config.FACTORS.PTO_ENGAGEMENT_SHOCK.SHAFT_RESOURCE_LOSS,
                        stress = ADS_Config.FACTORS.PTO_ENGAGEMENT_SHOCK.SHAFT_STRESS
                    }
                },
                wearEffects = {
                    {
                        id = "PTO_TORQUE_TRANSFER_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = -0.15 }
                        }
                    }
                },
                failureModes = { "PTO_DRIVE_SHAFT_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.35,
                    laborHours = {
                        repair = 1.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.012,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            })
        })
    }),

    system("hydraulics", "ads_spec_system_hydraulics", M.APPLICABILITY.HYDRAULICS, {
        assembly("hydraulicPower", "ads_component_assembly_hydraulic_power", nil, {
            component({
                id = "mainHydraulicPump",
                name = "ads_component_main_hydraulic_pump",
                activityMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                passiveWear = 0.01,
                nominalLife = 0.85,
                stressMultiplier = 14.00,
                wearFactors = {
                    hydraulicCavitation = 8.00,
                    -- Dry running at rated rpm and default lifespan: a pump at
                    -- 80 % resource reaches its stress ceiling in about 7 min,
                    -- the failure then completes in about 6 min (idle: ~3x longer).
                    hydraulicDryRun = 40.00,
                    hydraulicOverheat = 60.00,
                    coldHydraulicOil = 48.00,
                    heavyLift = 0.70
                },
                wearEffects = {
                    -- Worn gears or pistons leak back inside: the simulation
                    -- loses delivery in proportion to the pressure.
                    {
                        id = "HYDRAULIC_PUMP_LEAKAGE_EFFECT",
                        startProgress = ADS_Config.HYDRAULICS.PUMP.WEAR_LEAKAGE.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = ADS_Config.HYDRAULICS.PUMP.WEAR_LEAKAGE.MAX_VALUE }
                        }
                    },
                    {
                        id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.80, max = 4.00 }
                        }
                    }
                },
                failureModes = { "MAIN_HYDRAULIC_PUMP_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"bench"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.60,
                    laborHours = {
                        repair = 2.0,
                        replacement = 1.0
                    },
                    priceRatio = 0.025,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            }),
            component({
                id = "hydraulicValveBlock",
                name = "ads_component_hydraulic_valve_block",
                activityMode = M.ACTIVITY_MODES.HYDRAULICS_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                applyFactorsInIdle = true,
                idleWear = 0.20,
                passiveWear = 0.04,
                nominalLife = 0.90,
                stressMultiplier = 14.00,
                wearFactors = {
                    hydraulicCavitation = 3.00,
                    hydraulicOverheat = 50.00,
                    coldHydraulicOil = 40.00,
                    heavyLift = 0.40,
                    hydraulicShock = 2.00
                },
                wearEffects = {
                    -- Worn spools leak at the function's pressure; worn load
                    -- check valves let a raised load creep down.
                    {
                        id = "HYDRAULIC_VALVE_LEAKAGE_EFFECT",
                        startProgress = ADS_Config.HYDRAULICS.VALVE_BLOCK.WEAR_LEAKAGE.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = ADS_Config.HYDRAULICS.VALVE_BLOCK.WEAR_LEAKAGE.MAX_VALUE }
                        }
                    },
                    {
                        id = "HYDRAULIC_HOLD_DRIFT_EFFECT",
                        startProgress = ADS_Config.HYDRAULICS.VALVE_BLOCK.WEAR_HOLD_DRIFT.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = ADS_Config.HYDRAULICS.VALVE_BLOCK.WEAR_HOLD_DRIFT.MAX_VALUE }
                        }
                    },
                    {
                        id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.50, max = 3.00 }
                        }
                    }
                },
                failureModes = { "HYDRAULIC_VALVE_BLOCK_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"bench"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.85,
                    laborHours = {
                        repair = 2.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.020,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            }),
            -- Machine hoses and quick couplers (ADS_Config.HYDRAULICS.HOSES). Their
            -- leaks lose the oil of the work hydraulics (UTTO or separate HVLP).
            component({
                id = "hydraulicHoses",
                primaryFailureId = "HYDRAULIC_HOSE_FAILURE",
                name = "ads_component_hydraulic_hoses",
                activityMode = M.ACTIVITY_MODES.HYDRAULICS_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = hosesConfig.IDLE_WEAR,
                passiveWear = hosesConfig.PASSIVE_WEAR,
                nominalLife = hosesConfig.NOMINAL_LIFE,
                stressMultiplier = hosesConfig.STRESS_MULTIPLIER,
                wearFactors = hosesConfig.WEAR_FACTORS,
                wearEffects = {
                    {
                        id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                        startProgress = hosesConfig.WEAR_LEAK.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = hosesConfig.WEAR_LEAK.MIN_VALUE, max = hosesConfig.WEAR_LEAK.MAX_VALUE }
                        }
                    }
                },
                failureModes = { "HYDRAULIC_HOSE_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {}, replacement = {}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = hosesConfig.DIAGNOSTIC_DIFFICULTY,
                    laborHours = {
                        repair = hosesConfig.REPAIR_HOURS,
                        replacement = hosesConfig.REPLACEMENT_HOURS
                    },
                    priceRatio = hosesConfig.PRICE_RATIO,
                    usedInInitialHistory = false,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            })
        }),
        assembly("workEquipment", "ads_component_assembly_work_equipment", M.APPLICABILITY.WORK_EQUIPMENT, {
            component({
                id = "workEquipmentHydraulicCylinders",
                name = "ads_component_work_equipment_hydraulic_cylinders",
                applicability = M.APPLICABILITY.WORK_EQUIPMENT,
                activityMode = M.ACTIVITY_MODES.WORK_EQUIPMENT_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWearFactors = {hydraulicShock = true},
                idleWear = workEquipmentConfig.HYDRAULIC_CYLINDERS.IDLE_WEAR,
                passiveWear = workEquipmentConfig.HYDRAULIC_CYLINDERS.PASSIVE_WEAR,
                nominalLife = workEquipmentConfig.HYDRAULIC_CYLINDERS.NOMINAL_LIFE,
                stressMultiplier = workEquipmentConfig.HYDRAULIC_CYLINDERS.STRESS_MULTIPLIER,
                wearFactors = workEquipmentConfig.HYDRAULIC_CYLINDERS.WEAR_FACTORS,
                wearEffects = {
                    {
                        id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                        startProgress = workEquipmentCylinderWear.OIL_CONSUMPTION.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = workEquipmentCylinderWear.OIL_CONSUMPTION.MIN_VALUE,
                                max = workEquipmentCylinderWear.OIL_CONSUMPTION.MAX_VALUE }
                        }
                    },
                    -- Worn piston seals pass oil under pressure and let the
                    -- raised boom sink (hydraulic simulation and hold drift).
                    {
                        id = "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT",
                        startProgress = workEquipmentCylinderWear.LEAKAGE.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = workEquipmentCylinderWear.LEAKAGE.MIN_VALUE,
                                max = workEquipmentCylinderWear.LEAKAGE.MAX_VALUE }
                        }
                    },
                    {
                        id = "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT",
                        startProgress = workEquipmentCylinderWear.HOLD_DRIFT.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = workEquipmentCylinderWear.HOLD_DRIFT.MIN_VALUE,
                                max = workEquipmentCylinderWear.HOLD_DRIFT.MAX_VALUE }
                        }
                    }
                },
                failureModes = { "WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {}, replacement = {"lightCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = true,
                    diagnosticDifficulty = workEquipmentConfig.HYDRAULIC_CYLINDERS.DIAGNOSTIC_DIFFICULTY,
                    laborHours = {
                        repair = workEquipmentConfig.HYDRAULIC_CYLINDERS.REPAIR_HOURS,
                        replacement = workEquipmentConfig.HYDRAULIC_CYLINDERS.REPLACEMENT_HOURS
                    },
                    priceRatio = workEquipmentConfig.HYDRAULIC_CYLINDERS.PRICE_RATIO,
                    usedInInitialHistory = false,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = workEquipmentConfig.HYDRAULIC_CYLINDERS.EQUIPMENT_LEVEL,
                        replacement = workEquipmentConfig.HYDRAULIC_CYLINDERS.EQUIPMENT_LEVEL
                    }
                }
            }),
            component({
                id = "workEquipmentPinsBushings",
                name = "ads_component_work_equipment_pins_bushings",
                applicability = M.APPLICABILITY.WORK_EQUIPMENT,
                activityMode = M.ACTIVITY_MODES.WORK_EQUIPMENT_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = workEquipmentConfig.PINS_BUSHINGS.IDLE_WEAR,
                passiveWear = workEquipmentConfig.PINS_BUSHINGS.PASSIVE_WEAR,
                nominalLife = workEquipmentConfig.PINS_BUSHINGS.NOMINAL_LIFE,
                stressMultiplier = workEquipmentConfig.PINS_BUSHINGS.STRESS_MULTIPLIER,
                wearFactors = workEquipmentConfig.PINS_BUSHINGS.WEAR_FACTORS,
                wearEffects = {
                    {
                        id = "WORK_EQUIPMENT_BACKLASH_EFFECT",
                        startProgress = workEquipmentPinsWear.BACKLASH.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = workEquipmentPinsWear.BACKLASH.MIN_VALUE,
                                max = workEquipmentPinsWear.BACKLASH.MAX_VALUE }
                        }
                    }
                },
                failureModes = { "WORK_EQUIPMENT_PINS_BUSHINGS_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"machining"}, replacement = {"machining"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = workEquipmentConfig.PINS_BUSHINGS.DIAGNOSTIC_DIFFICULTY,
                    laborHours = {
                        repair = workEquipmentConfig.PINS_BUSHINGS.REPAIR_HOURS,
                        replacement = workEquipmentConfig.PINS_BUSHINGS.REPLACEMENT_HOURS
                    },
                    priceRatio = workEquipmentConfig.PINS_BUSHINGS.PRICE_RATIO,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = workEquipmentConfig.PINS_BUSHINGS.EQUIPMENT_LEVEL,
                        replacement = workEquipmentConfig.PINS_BUSHINGS.EQUIPMENT_LEVEL
                    }
                }
            })
        }),
        assembly("rearHitch", "ads_component_assembly_rear_hitch", M.APPLICABILITY.THREE_POINT_HITCH, {
            component({
                id = "hitchLiftCylinders",
                name = "ads_component_hitch_lift_cylinders",
                activityMode = M.ACTIVITY_MODES.HITCH_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.20,
                passiveWear = 0.05,
                nominalLife = 0.75,
                stressMultiplier = 12.00,
                wearFactors = {
                    hydraulicLubricationDeficit = 3.00,
                    coldHydraulicOil = 21.00,
                    hydraulicOverheat = 20.00,
                    heavyLift = 1.00,
                    hydraulicShock = 10.00,
                    vibration = 10.00
                },
                wearEffects = {
                    -- Worn piston seals pass oil under pressure and let a
                    -- raised implement sink.
                    {
                        id = "HITCH_CYLINDER_LEAKAGE_EFFECT",
                        startProgress = ADS_Config.HYDRAULICS.HITCH_CYLINDERS.WEAR_LEAKAGE.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = ADS_Config.HYDRAULICS.HITCH_CYLINDERS.WEAR_LEAKAGE.MAX_VALUE }
                        }
                    },
                    {
                        id = "HYDRAULIC_HOLD_DRIFT_EFFECT",
                        startProgress = ADS_Config.HYDRAULICS.HITCH_CYLINDERS.WEAR_HOLD_DRIFT.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = ADS_Config.HYDRAULICS.HITCH_CYLINDERS.WEAR_HOLD_DRIFT.MAX_VALUE }
                        }
                    },
                    {
                        id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 1.00, max = 5.00 }
                        }
                    }
                },
                failureModes = { "HITCH_LIFT_CYLINDERS_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.45,
                    laborHours = {
                        repair = 2.0,
                        replacement = 1.0
                    },
                    priceRatio = 0.015,
                    usedInInitialHistory = false,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            }),
            component({
                id = "threePointHitch",
                name = "ads_component_three_point_hitch",
                activityMode = M.ACTIVITY_MODES.HITCH_LINKS_ACTIVE,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.05,
                nominalLife = 0.80,
                stressMultiplier = 8.00,
                wearFactors = {
                    heavyLift = 1.00,
                    hydraulicShock = 8.00,
                    vibration = 18.00,
                    hitchGreaseDeficit = 5.00
                },
                -- TODO: Fill wearEffects together with revision of HYDRAULIC_HOLD_DRIFT_EFFECT implementation.
                wearEffects = nil,
                failureModes = { "THREE_POINT_HITCH_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"welding"}, replacement = {"lightCrane"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.25,
                    laborHours = {
                        repair = 1.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.020,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            })
        })
    }),

    system("chassis", "ads_spec_system_chassis", M.APPLICABILITY.ALWAYS, {
        assembly("braking", "ads_component_assembly_braking", M.APPLICABILITY.BRAKES, {
            component({
                id = "brakeMechanisms",
                name = "ads_component_brake_mechanisms",
                activityMode = M.ACTIVITY_MODES.BRAKING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.20,
                passiveWear = 0.05,
                nominalLife = 0.65,
                stressMultiplier = 14.00,
                wearFactors = {
                    brakeLoad = 36.00,
                    vibration = 8.00
                },
                wearEffects = {
                    {
                        id = "BRAKE_FORCE_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = -0.30 }
                        }
                    }
                },
                failureModes = { "BRAKE_MECHANISMS_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"jack"}, replacement = {"jack"}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.20,
                    laborHours = {
                        repair = 1.5,
                        replacement = 1.0
                    },
                    priceRatio = 0.016,
                    usedInInitialHistory = false,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            })
        }),
        assembly("steering", "ads_component_assembly_steering", M.APPLICABILITY.STEERING, {
            component({
                id = "steeringMechanism",
                name = "ads_component_steering_mechanism",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING_OR_STEERING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.04,
                nominalLife = 0.85,
                stressMultiplier = 10.00,
                wearFactors = {
                    steeringLoad = 6.00,
                    vibration = 18.00,
                    steeringAxleGreaseDeficit = 4.00
                },
                wearEffects = {
                    {
                        id = "STEERING_SENSITIVITY_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = 0.15 }
                        }
                    }
                },
                failureModes = { "STEERING_MECHANISM_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"machining"}, replacement = {}},
                    repairAllowed = true,
                    diagnosticDifficulty = 0.50,
                    laborHours = {
                        repair = 2.0,
                        replacement = 1.0
                    },
                    priceRatio = 0.020,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = {
                        repair = 1,
                        replacement = 1
                    }
                }
            })
        }),
        assembly("frontAxle", "ads_component_assembly_front_axle", M.APPLICABILITY.FRONT_DRIVEN_AXLE, {
            component({
                id = "frontDriveAxle",
                name = "ads_component_front_drive_axle",
                activityMode = M.ACTIVITY_MODES.VEHICLE_MOVING_OR_STEERING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = 0.10,
                passiveWear = 0.03,
                nominalLife = 0.95,
                stressMultiplier = 8.00,
                wearFactors = {
                    pullOverload = 1.10,
                    heavyTrailer = 0.80,
                    wheelSlip = 10.00,
                    vibration = 24.00,
                    steeringLoad = 3.50,
                    steeringAxleGreaseDeficit = 3.00
                },
                wearEffects = {
                    {
                        id = "DRIVE_AXLE_DRAG_EFFECT",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.00, max = 0.15 }
                        }
                    },
                    {
                        -- Gear wear becomes audible before the failure.
                        id = "FINAL_DRIVE_WHINE_NOISE_EFFECT",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = {
                            value = { min = 0.10, max = 0.35 }
                        },
                    },
                },
                failureModes = { "FRONT_DRIVE_AXLE_FAILURE" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"jack", "lightCrane", "machining"}, replacement = {"jack", "heavyCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.65,
                    laborHours = {
                        repair = 3.5,
                        replacement = 2.0
                    },
                    priceRatio = 0.070,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = 2,
                        replacement = 2
                    }
                }
            })
        }),
        assembly("trackRunningGear", "ads_component_assembly_track_running_gear", M.APPLICABILITY.CRAWLERS, {
            component({
                id = "trackTensioner",
                name = "ads_component_track_tensioner",
                applicability = M.APPLICABILITY.CRAWLERS,
                activityMode = M.ACTIVITY_MODES.CRAWLER_MOVING,
                idleMode = M.ACTIVITY_MODES.ENGINE_RUNNING,
                idleWear = trackTensionerConfig.IDLE_WEAR,
                passiveWear = trackTensionerConfig.PASSIVE_WEAR,
                nominalLife = trackTensionerConfig.NOMINAL_LIFE,
                stressMultiplier = trackTensionerConfig.STRESS_MULTIPLIER,
                wearFactors = trackTensionerConfig.WEAR_FACTORS,
                wearEffects = {
                    {
                        id = "DRIVE_AXLE_DRAG_EFFECT",
                        startProgress = trackTensionerWear.DRAG.START_PROGRESS,
                        curve = "quadratic",
                        parameters = {
                            value = { min = trackTensionerWear.DRAG.MIN_VALUE,
                                max = trackTensionerWear.DRAG.MAX_VALUE }
                        }
                    }
                },
                -- Retain the existing failure's public name and wire ID.
                primaryFailureId = "TRACK_TENSIONER_MALFUNCTION",
                failureModes = { "TRACK_TENSIONER_MALFUNCTION" },
                workshop = {
                    -- Tools the work physically needs (F1; hand tools everywhere).
                    requires = {repair = {"welding", "lightCrane"}, replacement = {"heavyCrane"}},
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = trackTensionerConfig.DIAGNOSTIC_DIFFICULTY,
                    laborHours = {
                        repair = trackTensionerConfig.REPAIR_HOURS,
                        replacement = trackTensionerConfig.REPLACEMENT_HOURS
                    },
                    priceRatio = trackTensionerConfig.PRICE_RATIO,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = {
                        repair = trackTensionerConfig.EQUIPMENT_LEVEL,
                        replacement = trackTensionerConfig.EQUIPMENT_LEVEL
                    }
                }
            })
        })
    }),
    system("harvest", "ads_spec_system_harvest", M.APPLICABILITY.HARVEST_MACHINE, {
        assembly("harvestDriveAssembly", "ads_component_assembly_harvest_drive", nil, {
            harvestComponent("harvestDrive", "ads_component_harvest_drive", ADS_Config.COMPONENTS.HARVEST.DRIVE,
                "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_DRIVE_FAILURE", false,
                {repair = {}, replacement = {}}, M.APPLICABILITY.HARVEST_DRIVE)
        }),
        assembly("harvestProcessing", "ads_component_assembly_harvest_processing", nil, {
            harvestComponent("threshingSeparationUnit", "ads_component_threshing_separation_unit", ADS_Config.COMPONENTS.HARVEST.THRESHING,
                "YIELD_REDUCTION_MODIFIER", "HARVEST_PROCESSING_SYSTEM_WEAR", false,
                {repair = {"machining", "heavyCrane"}, replacement = {"heavyCrane"}}),
            harvestComponent("forageChoppingUnit", "ads_component_forage_chopping_unit", ADS_Config.COMPONENTS.HARVEST.FORAGE_CHOPPING,
                "HARVEST_WORK_SPEED_MODIFIER", "FORAGE_CHOPPING_UNIT_FAILURE", false,
                {repair = {"machining", "heavyCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.FORAGE_HARVESTER),
            harvestComponent("rootCropCleaningUnit", "ads_component_root_crop_cleaning_unit", ADS_Config.COMPONENTS.HARVEST.ROOT_CROP,
                "HARVEST_WORK_SPEED_MODIFIER", "ROOT_CROP_CLEANING_UNIT_FAILURE", false,
                {repair = {"machining", "heavyCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.ROOT_CROP_HARVESTER,
                {extraWearEffects = {harvestYieldWearEffect(ADS_Config.COMPONENTS.HARVEST.ROOT_CROP)}}),
            harvestComponent("vegetableHarvestingUnit", "ads_component_vegetable_harvesting_unit", ADS_Config.COMPONENTS.HARVEST.VEGETABLE,
                "HARVEST_WORK_SPEED_MODIFIER", "VEGETABLE_HARVESTING_UNIT_FAILURE", false,
                {repair = {"machining", "heavyCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.VEGETABLE_HARVESTER,
                {extraWearEffects = {harvestYieldWearEffect(ADS_Config.COMPONENTS.HARVEST.VEGETABLE)}}),
            harvestComponent("sugarcaneChoppingUnit", "ads_component_sugarcane_chopping_unit", ADS_Config.COMPONENTS.HARVEST.SUGARCANE,
                "HARVEST_WORK_SPEED_MODIFIER", "SUGARCANE_CHOPPING_UNIT_FAILURE", false,
                {repair = {"machining", "heavyCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.SUGARCANE_HARVESTER,
                {extraWearEffects = {harvestYieldWearEffect(ADS_Config.COMPONENTS.HARVEST.SUGARCANE)}}),
            harvestComponent("vineShakingUnit", "ads_component_vine_shaking_unit", ADS_Config.COMPONENTS.HARVEST.VINE_SHAKING,
                "HARVEST_WORK_SPEED_MODIFIER", "VINE_SHAKING_UNIT_FAILURE", false,
                {repair = {"machining", "lightCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.VINE_HARVESTER,
                {extraWearEffects = {harvestYieldWearEffect(ADS_Config.COMPONENTS.HARVEST.VINE_SHAKING)}}),
            harvestComponent("cottonPickingUnit", "ads_component_cotton_picking_unit", ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING,
                "HARVEST_WORK_SPEED_MODIFIER", "COTTON_PICKING_UNIT_FAILURE", false,
                {repair = {"machining", "heavyCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.COTTON_HARVESTER,
                {failureModes = {"COTTON_PICKING_UNIT_FAILURE", "COTTON_PICKING_INTERNAL_FAILURE"},
                    extraWearEffects = {harvestYieldWearEffect(ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING)}})
        }),
        assembly("harvestUnloading", "ads_component_assembly_harvest_unloading", nil, {
            harvestComponent("unloadingAuger", "ads_component_unloading_auger", ADS_Config.COMPONENTS.HARVEST.UNLOADING,
                "UNLOADING_SPEED_MODIFIER", "UNLOADING_AUGER_MALFUNCTION", true,
                {repair = {"lightCrane"}, replacement = {"heavyCrane"}}),
            -- A forage blower rotates with the main work drive, including
            -- running empty or without a trailer; discharge flow is separate.
            harvestComponent("forageDischargeUnit", "ads_component_forage_discharge_unit", ADS_Config.COMPONENTS.HARVEST.FORAGE_DISCHARGE,
                "HARVEST_WORK_SPEED_MODIFIER", "FORAGE_DISCHARGE_UNIT_FAILURE", false,
                {repair = {"machining", "lightCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.FORAGE_DISCHARGE),
            harvestComponent("hopperUnloadingMechanism", "ads_component_hopper_unloading_mechanism", ADS_Config.COMPONENTS.HARVEST.HOPPER_TIPPER,
                "HARVEST_TIPPER_SPEED_MODIFIER", "HOPPER_UNLOADING_MECHANISM_FAILURE", true,
                {repair = {"lightCrane"}, replacement = {"lightCrane"}}, M.APPLICABILITY.HARVEST_TIPPER),
            harvestComponent("cottonModuleHandlingUnit", "ads_component_cotton_module_handling_unit", ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE,
                "HARVEST_WORK_SPEED_MODIFIER", "COTTON_MODULE_HANDLING_UNIT_FAILURE", false,
                {repair = {"machining", "lightCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.COTTON_MODULE,
                {activityMode = M.ACTIVITY_MODES.HARVEST_MODULE_ACTIVE,
                    failureModes = {"COTTON_MODULE_HANDLING_UNIT_FAILURE", "COTTON_MODULE_UNLOADING_MECHANISM_FAILURE"},
                    extraWearEffects = {{id = "COTTON_MODULE_UNLOADING_SPEED_MODIFIER", curve = "quadratic",
                        startProgress = ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE.UNLOADING_WEAR_EFFECT.START_PROGRESS,
                        parameters = {value = {min = ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE.UNLOADING_WEAR_EFFECT.MIN_VALUE,
                            max = ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE.UNLOADING_WEAR_EFFECT.MAX_VALUE}}}}}),
            harvestComponent("unloadingConveyor", "ads_component_unloading_conveyor", ADS_Config.COMPONENTS.HARVEST.CONVEYOR,
                "UNLOADING_SPEED_MODIFIER", "UNLOADING_CONVEYOR_FAILURE", true,
                {repair = {"lightCrane"}, replacement = {"heavyCrane"}}, M.APPLICABILITY.HARVEST_CONVEYOR,
                {activityMode = M.ACTIVITY_MODES.HARVEST_CONVEYOR_ACTIVE,
                    effectApplicability = M.APPLICABILITY.HOPPER_HARVEST_CONVEYOR,
                    extraWearEffects = {{id = "HARVEST_WORK_SPEED_MODIFIER", curve = "quadratic",
                        startProgress = ADS_Config.COMPONENTS.HARVEST.CONVEYOR.DIRECT_WEAR_EFFECT.START_PROGRESS,
                        applicability = M.APPLICABILITY.DIRECT_HARVEST_CONVEYOR,
                        parameters = {
                            value = {
                                min = ADS_Config.COMPONENTS.HARVEST.CONVEYOR.DIRECT_WEAR_EFFECT.MIN_VALUE,
                                max = ADS_Config.COMPONENTS.HARVEST.CONVEYOR.DIRECT_WEAR_EFFECT.MAX_VALUE}}}}})
        })
    }),
    system("implementTillage", "ads_spec_system_implement_tillage", M.APPLICABILITY.IMPLEMENT_TILLAGE, {
        assembly("implementWorkingTools", "ads_component_assembly_implement_working_tools", M.APPLICABILITY.IMPLEMENT_TILLAGE, {
            component({
                id = "plowShares",
                name = "ads_component_plow_shares",
                icon = "images/icons/service/components/plowShares.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_PLOW,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.05,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = 0.03,
                nominalLife = 0.30,
                stressMultiplier = 6.0,
                wearFactors = {
                    implementHardSurfaceDrag = 25.0,
                    implementFrozenSoil = 3.5,
                    implementTurnInSoil = 2.8,
                    implementWorkOverspeed = 1.8,
                    implementWetSoil = 0.6,
                    implementVibration = 0.3,
                    implementLooseFasteners = 6.5
                },
                eventWearFactors = {
                    implementStoneImpact = { resourceLoss = 0.0005, stress = 0.0050 },
                    implementEntryShock = { resourceLoss = 0.00025, stress = 0.0026 }
                },
                failureModes = { "PLOW_SHARES_FAILURE" },
                wearEffects = soilToolWearEffects(0.05, 0.45, -0.05, -0.25),
                workshop = {
                    requires = { repair = { "welding" }, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    diagnosticDifficulty = 0.10,
                    laborHours = { repair = 1.0, replacement = 1.5 },
                    priceRatio = 0.22,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            }),
            component({
                id = "subsoilerShanks",
                name = "ads_component_subsoiler_shanks",
                icon = "images/icons/service/components/subsoilerShanks.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_SUBSOILER,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.05,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = 0.03,
                nominalLife = 0.40,
                stressMultiplier = 6.5,
                wearFactors = {
                    implementHardSurfaceDrag = 20.0,
                    implementFrozenSoil = 4.2,
                    implementTurnInSoil = 3.8,
                    implementWorkOverspeed = 2.0,
                    implementWetSoil = 0.5,
                    implementVibration = 0.3,
                    implementLooseFasteners = 6.5
                },
                eventWearFactors = {
                    implementStoneImpact = { resourceLoss = 0.0006, stress = 0.0065 },
                    implementEntryShock = { resourceLoss = 0.00035, stress = 0.0038 }
                },
                failureModes = { "SUBSOILER_SHANKS_FAILURE" },
                wearEffects = soilToolWearEffects(0.08, 0.55, -0.05, -0.30),
                workshop = {
                    requires = { repair = { "welding" }, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    diagnosticDifficulty = 0.10,
                    laborHours = { repair = 1.0, replacement = 1.5 },
                    priceRatio = 0.24,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            }),
            component({
                id = "cultivatorTines",
                name = "ads_component_cultivator_tines",
                icon = "images/icons/service/components/cultivatorTines.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_CULTIVATOR,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.05,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = 0.03,
                nominalLife = 0.35,
                stressMultiplier = 6.0,
                wearFactors = {
                    implementHardSurfaceDrag = 22.0,
                    implementFrozenSoil = 3.2,
                    implementTurnInSoil = 2.4,
                    implementWorkOverspeed = 2.4,
                    implementWetSoil = 0.7,
                    implementVibration = 0.4,
                    implementLooseFasteners = 6.5
                },
                eventWearFactors = {
                    implementStoneImpact = { resourceLoss = 0.00045, stress = 0.0045 },
                    implementEntryShock = { resourceLoss = 0.00022, stress = 0.0024 }
                },
                failureModes = { "CULTIVATOR_TINES_FAILURE" },
                wearEffects = soilToolWearEffects(0.05, 0.35, -0.05, -0.25),
                workshop = {
                    requires = { repair = { "welding" }, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    diagnosticDifficulty = 0.10,
                    laborHours = { repair = 1.2, replacement = 1.6 },
                    priceRatio = 0.20,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            }),
            component({
                id = "harrowDiscs",
                name = "ads_component_harrow_discs",
                icon = "images/icons/service/components/harrowDiscs.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_DISC_HARROW,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.05,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = 0.03,
                nominalLife = 0.50,
                stressMultiplier = 6.0,
                wearFactors = {
                    implementHardSurfaceDrag = 18.0,
                    implementFrozenSoil = 3.4,
                    implementTurnInSoil = 3.0,
                    implementWorkOverspeed = 2.2,
                    implementWetSoil = 0.6,
                    implementVibration = 0.35,
                    implementLooseFasteners = 5.5
                },
                eventWearFactors = {
                    implementStoneImpact = { resourceLoss = 0.0005, stress = 0.0055 },
                    implementEntryShock = { resourceLoss = 0.00020, stress = 0.0022 }
                },
                failureModes = { "HARROW_DISCS_FAILURE" },
                wearEffects = soilToolWearEffects(0.04, 0.30, -0.05, -0.25),
                workshop = {
                    requires = { repair = { "welding" }, replacement = { "lightCrane" } },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    diagnosticDifficulty = 0.10,
                    laborHours = { repair = 1.4, replacement = 2.0 },
                    priceRatio = 0.22,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            }),
            component({
                id = "rollerDrums",
                name = "ads_component_roller_drums",
                icon = "images/icons/service/components/rollerDrums.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_ROLLER,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.05,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = 0.03,
                nominalLife = 0.80,
                stressMultiplier = 6.0,
                wearFactors = {
                    implementHardSurfaceDrag = 14.0,
                    implementFrozenSoil = 3.0,
                    implementTurnInSoil = 2.0,
                    implementWorkOverspeed = 1.8,
                    implementWetSoil = 0.4,
                    implementVibration = 0.6,
                    implementLooseFasteners = 5.5
                },
                eventWearFactors = {
                    implementStoneImpact = { resourceLoss = 0.00035, stress = 0.0040 },
                    implementEntryShock = { resourceLoss = 0.00012, stress = 0.0014 }
                },
                failureModes = { "ROLLER_DRUMS_FAILURE" },
                wearEffects = soilToolWearEffects(0.03, 0.20, -0.04, -0.20),
                workshop = {
                    requires = { repair = { "welding" }, replacement = { "lightCrane" } },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    diagnosticDifficulty = 0.10,
                    laborHours = { repair = 1.5, replacement = 2.0 },
                    priceRatio = 0.24,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            }),
            component({
                id = "implementToolBearings",
                name = "ads_component_implement_tool_bearings",
                icon = "images/icons/service/components/implementToolBearings.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_ROTATING_SOIL_BEARINGS,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.05,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = 0.02,
                nominalLife = 0.65,
                stressMultiplier = 9.0,
                wearFactors = {
                    implementHardSurfaceDrag = 8.0,
                    implementTurnInSoil = 3.8,
                    implementWorkOverspeed = 2.2,
                    implementVibration = 0.8,
                    implementBearingGreaseDeficit = 6.0,
                    implementLooseFasteners = 7.0
                },
                eventWearFactors = {
                    implementStoneImpact = { resourceLoss = 0.00035, stress = 0.0055 },
                    implementEntryShock = { resourceLoss = 0.00015, stress = 0.0025 }
                },
                failureModes = { "IMPLEMENT_TOOL_BEARINGS_FAILURE" },
                wearEffects = soilToolWearEffects(0.05, 0.35, -0.05, -0.25),
                workshop = {
                    requires = { repair = { "machining" }, replacement = { "machining" } },
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.25,
                    laborHours = { repair = 1.5, replacement = 2.0 },
                    priceRatio = 0.14,
                    usedInInitialHistory = true,
                    serviceClass = "shop",
                    requiredEquipmentLevel = { repair = 2, replacement = 2 }
                }
            })
        }),
        assembly("headerMechanisms", "ads_component_assembly_header_mechanisms", M.APPLICABILITY.IMPLEMENT_HEADER, {
            headerComponent({id = "headerDrive", name = "ads_component_header_drive",
                life = headerConfig.DRIVE_LIFE, idleWear = 0.40, difficulty = 0.22,
                priceRatio = 0.10, repairHours = 1.2, replacementHours = 1.5}),
            headerComponent({id = "headerKnife", name = "ads_component_header_knife",
                life = headerConfig.KNIFE_LIFE, idleWear = 0.25, difficulty = 0.12,
                priceRatio = 0.08, repairHours = 0.8, replacementHours = 1.2,
                stoneResourceLoss = 0.00055, stoneStress = 0.009}),
            headerComponent({id = "headerCorn", name = "ads_component_header_corn",
                life = headerConfig.CORN_LIFE, idleWear = 0.20, difficulty = 0.12, replacementRequires = {"lightCrane"},
                priceRatio = 0.16, repairHours = 1.5, replacementHours = 2.0}),
            headerComponent({id = "headerDiscs", name = "ads_component_header_discs",
                life = headerConfig.DISCS_LIFE, idleWear = 0.15, difficulty = 0.12,
                priceRatio = 0.12, repairHours = 1.0, replacementHours = 1.5,
                stoneResourceLoss = 0.00034, stoneStress = 0.006}),
            headerComponent({id = "headerBar", name = "ads_component_header_bar",
                life = headerConfig.BAR_LIFE, idleWear = 0.15, difficulty = 0.17,
                repairRequires = {"machining"}, replacementRequires = {"lightCrane"},
                priceRatio = 0.16, repairHours = 1.5, replacementHours = 2.0,
                stoneResourceLoss = 0.00038, stoneStress = 0.007}),
            headerComponent({id = "headerSaws", name = "ads_component_header_saws",
                life = headerConfig.SAWS_LIFE, idleWear = 0.15, difficulty = 0.12,
                priceRatio = 0.10, repairHours = 0.8, replacementHours = 1.0,
                stoneResourceLoss = 0.00044, stoneStress = 0.008}),
            headerComponent({id = "headerPickup", name = "ads_component_header_pickup",
                life = headerConfig.PICKUP_LIFE, idleWear = 0.25, difficulty = 0.12,
                priceRatio = 0.10, repairHours = 0.8, replacementHours = 1.2,
                stoneResourceLoss = 0.00025, stoneStress = 0.005}),
            headerComponent({id = "headerFeed", name = "ads_component_header_feed",
                life = headerConfig.FEED_LIFE, idleWear = 0.30, difficulty = 0.14, replacementRequires = {"lightCrane"},
                priceRatio = 0.12, repairHours = 1.2, replacementHours = 1.8})
        }),
        assembly("implementHydraulics", "ads_component_assembly_implement_hydraulics", M.APPLICABILITY.IMPLEMENT_HYDRAULICS, {
            component({
                id = "implementHydraulicCylinders",
                name = "ads_component_implement_hydraulic_cylinders",
                icon = "images/icons/service/components/implementHydraulicCylinders.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_HYDRAULIC_CYLINDERS,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_HYDRAULIC_MOTION,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_WORK_OR_TRANSPORT,
                idleWear = 0.10,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = 0.03,
                nominalLife = 0.60,
                stressMultiplier = 10.0,
                wearFactors = {
                    implementVibration = 1.5,
                    implementJointGreaseDeficit = 4.0,
                    headerCylinderHydraulicLubricationDeficit = 4.0,
                    implementLooseFasteners = 4.5
                },
                eventWearFactors = {},
                failureModes = { "IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = { value = { min = 0.00, max = -0.35 } }
                    }
                },
                workshop = {
                    requires = { repair = { "machining" }, replacement = { "lightCrane" } },
                    repairAllowed = true,
                    quickFixAllowed = false,
                    diagnosticDifficulty = 0.25,
                    laborHours = { repair = 1.5, replacement = 1.2 },
                    priceRatio = 0.12,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = { repair = 2, replacement = 1 }
                }
            }),
            component({
                id = "implementHydraulicHoses",
                name = "ads_component_implement_hydraulic_hoses",
                icon = "images/icons/service/components/hydraulicHoses.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_HYDRAULIC_LINES,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_HYDRAULIC_PRESSURE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_WORK_OR_TRANSPORT,
                idleWear = 0.12,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = 0.08,
                nominalLife = 0.55,
                stressMultiplier = 10.0,
                wearFactors = {
                    implementVibration = 2.0
                },
                eventWearFactors = {},
                failureModes = { "IMPLEMENT_HYDRAULIC_HOSES_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER",
                        startProgress = 0.60,
                        curve = "quadratic",
                        parameters = { value = { min = 0.00, max = -0.15 } }
                    }
                },
                workshop = {
                    requires = { repair = {}, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    diagnosticDifficulty = 0.20,
                    laborHours = { repair = 0.6, replacement = 0.8 },
                    priceRatio = 0.05,
                    usedInInitialHistory = true,
                    serviceClass = "field",
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            })
        }),
        assembly("implementChassis", "ads_component_assembly_implement_chassis", M.APPLICABILITY.IMPLEMENT_TILLAGE, {
            component({
                id = "implementFrame",
                name = "ads_component_implement_frame",
                icon = "images/icons/service/components/implementFrame.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_TILLAGE,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_FRAME_ACTIVE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.18,
                applyFactorsInIdle = false,
                idleWearFactors = { implementVibration = true },
                passiveWear = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.PASSIVE_WEAR,
                nominalLife = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.NOMINAL_LIFE,
                stressMultiplier = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.STRESS_MULTIPLIER,
                wearFactors = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.WEAR_FACTORS,
                eventWearFactors = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.EVENT_WEAR_FACTORS,
                breakdownAccelerationFactors = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.CRACK_ACCELERATION_FACTORS,
                breakdownTransportFactors = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.CRACK_TRANSPORT_FACTORS,
                failureModes = { "IMPLEMENT_FRAME_FAILURE" },
                -- A deformed frame lifts one edge out of effective ground contact.
                wearEffects = {{
                    id = "IMPLEMENT_WORK_AREA_SKIP",
                    startProgress = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.DEFORMATION_START_PROGRESS,
                    curve = "linear",
                    continuous = true,
                    parameters = { value = { min = 0, max = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.DEFORMATION_MAX_STRIP } },
                    metadata = { mode = 0, pos = 1 }
                }},
                workshop = {
                    requires = { repair = { "welding" }, replacement = { "heavyCrane", "welding" } },
                    repairAllowed = true,
                    quickFixAllowed = false,
                    laborHours = { repair = 2.0, replacement = 3.0 },
                    priceRatio = 0.32,
                    usedInInitialHistory = false,
                    serviceClass = "shop",
                    requiredEquipmentLevel = { repair = 2, replacement = 2 }
                }
            }),
            -- Only trailed mowers opt into running-gear damage at this stage.
            component({
                id = "implementRunningGear", name = "ads_component_implement_running_gear",
                icon = "images/icons/service/components/implementRunningGear.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_RUNNING_GEAR,
                activityMode = M.ACTIVITY_MODES.MOWER_TRANSPORT,
                idleMode = M.ACTIVITY_MODES.MOWER_MOVING_CUT,
                idleWear = 0.35, applyFactorsInIdle = true, passiveWear = 0,
                nominalLife = 1.30, stressMultiplier = 16,
                wearFactors = {implementVibration = 4.2, implementWorkOverspeed = 1.5, implementLooseFasteners = 5},
                failureModes = {"IMPLEMENT_RUNNING_GEAR_FAILURE"},
                wearEffects = {{id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER", startProgress = 0.70,
                    curve = "linear", parameters = {value = {min = 0, max = -0.15}}}},
                workshop = {
                    requires = {repair = {"lightCrane"}, replacement = {"lightCrane", "machining"}},
                    repairAllowed = true, quickFixAllowed = false,
                    laborHours = {repair = 1.5, replacement = 3.0},
                    priceRatio = 0.16, usedInInitialHistory = true, serviceClass = "shop",
                    requiredEquipmentLevel = {repair = 2, replacement = 2}
                }
            })
        }),
        assembly("implementSeeding", "ads_component_assembly_seeding", M.APPLICABILITY.IMPLEMENT_SEEDING, {
            component({
                id = "seedOpeners",
                name = "ads_component_seed_openers",
                icon = "images/icons/service/components/seedOpeners.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_SEEDER,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.04,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true,
                    implementReverseWork = true
                },
                passiveWear = 0.03,
                nominalLife = 0.45,
                stressMultiplier = 6.0,
                wearFactors = {
                    implementHardSurfaceDrag = 20.0,
                    implementReverseWork = 16.0,
                    implementTurnInSoil = 3.5,
                    implementFrozenSoil = 3.5,
                    implementWorkOverspeed = 2.0,
                    implementWetSoil = 1.0,
                    implementLooseFasteners = 5.5,
                    implementVibration = 0.35
                },
                eventWearFactors = {
                    implementStoneImpact = { resourceLoss = 0.00050, stress = 0.0060 },
                    implementEntryShock = { resourceLoss = 0.00025, stress = 0.0030 }
                },
                failureModes = { "SEED_OPENERS_FAILURE" },
                wearEffects = soilToolWearEffects(0.04, 0.25, -0.04, -0.20),
                workshop = {
                    requires = { repair = {}, replacement = {} },
                    repairAllowed = false,
                    quickFixAllowed = false,
                    laborHours = { repair = 0, replacement = 1.5 },
                    priceRatio = 0.12,
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            }),
            component({
                id = "seedRowUnits",
                name = "ads_component_seed_row_units",
                icon = "images/icons/service/components/seedRowUnits.dds",
                applicability = M.APPLICABILITY.IMPLEMENT_SEEDER,
                activityMode = M.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.08,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true,
                    implementReverseWork = true
                },
                passiveWear = 0.02,
                nominalLife = 0.75,
                stressMultiplier = 7.5,
                wearFactors = {
                    implementReverseWork = 14.0,
                    implementHardSurfaceDrag = 10.0,
                    implementTurnInSoil = 4.5,
                    implementWorkOverspeed = 3.2,
                    implementFrozenSoil = 2.2,
                    implementWetSoil = 1.2,
                    implementJointGreaseDeficit = 4.5,
                    implementLooseFasteners = 6.5,
                    implementVibration = 1.0
                },
                eventWearFactors = {
                    implementStoneImpact = { resourceLoss = 0.00035, stress = 0.0055 },
                    implementEntryShock = { resourceLoss = 0.00030, stress = 0.0040 }
                },
                failureModes = { "SEED_ROW_UNITS_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = { value = { min = -0.05, max = -0.25 } }
                    },
                    {
                        id = "IMPLEMENT_DRAFT_FORCE_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = { value = { min = 0.03, max = 0.15 } }
                    },
                    {
                        id = "IMPLEMENT_WORK_AREA_SKIP",
                        startProgress = 0.85,
                        curve = "quadratic",
                        parameters = { value = { min = 0.05, max = 0.25 } },
                        metadata = { mode = 1, period = 2400, duration = 300 }
                    }
                },
                workshop = {
                    requires = { repair = { "welding", "machining" }, replacement = { "lightCrane" } },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    laborHours = { repair = 1.5, replacement = 2.5 },
                    priceRatio = 0.18,
                    requiredEquipmentLevel = { repair = 2, replacement = 1 }
                }
            }),
            component({
                id = "seedMeter",
                name = "ads_component_seed_meter",
                icon = "images/icons/service/components/seedMeter.dds",
                applicability = M.APPLICABILITY.SEED_METER,
                activityMode = M.ACTIVITY_MODES.SEED_METER_ACTIVE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.03,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true
                },
                passiveWear = 0.03,
                nominalLife = 0.70,
                stressMultiplier = 8.0,
                wearFactors = {
                    implementWorkOverspeed = 3.5,
                    implementWetSoil = ADS_Config.FACTORS.IMPLEMENT_WET_SOIL.SEED_METER_MULTIPLIER,
                    implementLooseFasteners = 3.5,
                    implementVibration = 0.8
                },
                eventWearFactors = {},
                failureModes = { "SEED_METER_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_SEED_USAGE_MODIFIER",
                        startProgress = 0.55,
                        curve = "quadratic",
                        parameters = { value = { min = 0.05, max = 0.45 } }
                    },
                    {
                        id = "IMPLEMENT_WORK_AREA_SKIP",
                        startProgress = 0.85,
                        curve = "quadratic",
                        parameters = { value = { min = 0.04, max = 0.18 } },
                        metadata = { mode = 1, period = 2600, duration = 280 }
                    }
                },
                workshop = {
                    requires = { repair = { "machining" }, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    laborHours = { repair = 1.5, replacement = 1.0 },
                    priceRatio = 0.10,
                    requiredEquipmentLevel = { repair = 2, replacement = 1 }
                }
            }),
            component({
                id = "seedMechanicalMeterDrive",
                name = "ads_component_seed_mechanical_meter_drive",
                icon = "images/icons/service/components/seedMechanicalMeterDrive.dds",
                applicability = M.APPLICABILITY.SEED_MECHANICAL_METER_DRIVE,
                activityMode = M.ACTIVITY_MODES.SEED_METER_ACTIVE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.03,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true
                },
                passiveWear = 0.04,
                nominalLife = 0.65,
                stressMultiplier = 8.0,
                wearFactors = {
                    implementChainGreaseDeficit = ADS_Config.FACTORS.IMPLEMENT_CHAIN_GREASE_DEFICIT.WEAR_MULTIPLIER,
                    implementWorkOverspeed = 3.2,
                    implementWetSoil = ADS_Config.FACTORS.IMPLEMENT_WET_SOIL.SEED_MECHANICAL_DRIVE_MULTIPLIER,
                    implementLooseFasteners = 5.0,
                    implementVibration = 0.8
                },
                eventWearFactors = {},
                failureModes = { "SEED_MECHANICAL_METER_DRIVE_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                        startProgress = 0.75,
                        curve = "quadratic",
                        parameters = { value = { min = -0.05, max = -0.25 } }
                    }
                },
                workshop = {
                    requires = { repair = {}, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    laborHours = { repair = 0.7, replacement = 0.8 },
                    priceRatio = 0.03,
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            }),
            component({
                id = "seedElectricMeterDrive",
                name = "ads_component_seed_electric_meter_drive",
                icon = "images/icons/service/components/seedElectricMeterDrive.dds",
                applicability = M.APPLICABILITY.SEED_ELECTRIC_METER_DRIVE,
                activityMode = M.ACTIVITY_MODES.SEED_METER_ACTIVE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.03,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true
                },
                passiveWear = 0.02,
                nominalLife = 0.85,
                stressMultiplier = 8.5,
                wearFactors = {
                    implementWorkOverspeed = 2.8,
                    implementLooseFasteners = 3.5,
                    implementVibration = 1.0
                },
                eventWearFactors = {},
                failureModes = { "SEED_ELECTRIC_METER_DRIVE_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                        startProgress = 0.75,
                        curve = "quadratic",
                        parameters = { value = { min = -0.05, max = -0.22 } }
                    }
                },
                workshop = {
                    requires = { repair = { "bench" }, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = false,
                    trade = "electrical",
                    laborHours = { repair = 1.2, replacement = 0.8 },
                    priceRatio = 0.06,
                    requiredEquipmentLevel = { repair = 2, replacement = 1 }
                }
            }),
            component({
                id = "seedHydraulicMeterDrive",
                name = "ads_component_seed_hydraulic_meter_drive",
                icon = "images/icons/service/components/seedHydraulicMeterDrive.dds",
                applicability = M.APPLICABILITY.SEED_HYDRAULIC_METER_DRIVE,
                activityMode = M.ACTIVITY_MODES.SEED_METER_ACTIVE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.03,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true
                },
                passiveWear = 0.03,
                nominalLife = 0.75,
                stressMultiplier = 9.0,
                wearFactors = {
                    coldHydraulicOil = 18.0,
                    hydraulicOverheat = 22.0,
                    implementWorkOverspeed = 2.8,
                    implementLooseFasteners = 4.0,
                    implementVibration = 0.8
                },
                eventWearFactors = {},
                failureModes = { "SEED_HYDRAULIC_METER_DRIVE_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = { value = { min = -0.05, max = -0.25 } }
                    }
                },
                workshop = {
                    requires = { repair = { "bench" }, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = false,
                    laborHours = { repair = 1.2, replacement = 1.0 },
                    priceRatio = 0.05,
                    requiredEquipmentLevel = { repair = 2, replacement = 1 }
                }
            }),
            component({
                id = "seedMechanicalFan",
                name = "ads_component_seed_mechanical_fan",
                icon = "images/icons/service/components/coolingFanDrive.dds",
                applicability = M.APPLICABILITY.SEED_MECHANICAL_FAN,
                activityMode = M.ACTIVITY_MODES.SEED_FAN_ACTIVE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.03,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true
                },
                passiveWear = 0.03,
                nominalLife = 0.75,
                stressMultiplier = 8.5,
                wearFactors = {
                    implementWorkOverspeed = 1.8,
                    implementLooseFasteners = 4.0,
                    implementVibration = 0.8
                },
                eventWearFactors = {
                    ptoEngagementShock = { resourceLoss = 0.0010, stress = 0.0120 }
                },
                failureModes = { "SEED_MECHANICAL_FAN_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_DRAFT_FORCE_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = { value = { min = 0.04, max = 0.20 } }
                    },
                    {
                        id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = { value = { min = -0.05, max = -0.22 } }
                    }
                },
                workshop = {
                    requires = { repair = { "machining" }, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    laborHours = { repair = 1.0, replacement = 1.0 },
                    priceRatio = 0.04,
                    requiredEquipmentLevel = { repair = 2, replacement = 1 }
                }
            }),
            component({
                id = "seedHydraulicFan",
                name = "ads_component_seed_hydraulic_fan",
                icon = "images/icons/service/components/seedHydraulicFan.dds",
                applicability = M.APPLICABILITY.SEED_HYDRAULIC_FAN,
                activityMode = M.ACTIVITY_MODES.SEED_FAN_ACTIVE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.03,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true
                },
                passiveWear = 0.03,
                nominalLife = 0.80,
                stressMultiplier = 9.0,
                wearFactors = {
                    coldHydraulicOil = 24.0,
                    hydraulicOverheat = 28.0,
                    implementWorkOverspeed = 1.5,
                    implementLooseFasteners = 4.0,
                    implementVibration = 0.8
                },
                eventWearFactors = {},
                failureModes = { "SEED_HYDRAULIC_FAN_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                        startProgress = 0.70,
                        curve = "quadratic",
                        parameters = { value = { min = -0.05, max = -0.25 } }
                    }
                },
                workshop = {
                    requires = { repair = { "bench" }, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = false,
                    laborHours = { repair = 1.5, replacement = 1.2 },
                    priceRatio = 0.06,
                    requiredEquipmentLevel = { repair = 2, replacement = 1 }
                }
            }),
            component({
                id = "seedDistribution",
                name = "ads_component_seed_distribution",
                icon = "images/icons/service/components/seedDistribution.dds",
                applicability = M.APPLICABILITY.SEED_DISTRIBUTION,
                activityMode = M.ACTIVITY_MODES.SEED_DISTRIBUTION_ACTIVE,
                idleMode = M.ACTIVITY_MODES.IMPLEMENT_TRANSPORT,
                idleWear = 0.06,
                applyFactorsInIdle = false,
                idleWearFactors = {
                    implementVibration = true
                },
                passiveWear = 0.06,
                nominalLife = 0.65,
                stressMultiplier = 7.0,
                wearFactors = {
                    implementWorkOverspeed = 2.5,
                    implementWetSoil = ADS_Config.FACTORS.IMPLEMENT_WET_SOIL.SEED_DISTRIBUTION_MULTIPLIER,
                    implementLooseFasteners = 4.0,
                    implementVibration = 1.5
                },
                eventWearFactors = {},
                failureModes = { "SEED_DISTRIBUTION_FAILURE" },
                wearEffects = {
                    {
                        id = "IMPLEMENT_SEED_USAGE_MODIFIER",
                        startProgress = 0.65,
                        curve = "quadratic",
                        parameters = { value = { min = 0.04, max = 0.30 } }
                    },
                    {
                        id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                        startProgress = 0.75,
                        curve = "quadratic",
                        parameters = { value = { min = -0.04, max = -0.18 } }
                    }
                },
                workshop = {
                    requires = { repair = {}, replacement = {} },
                    repairAllowed = true,
                    quickFixAllowed = true,
                    laborHours = { repair = 0.8, replacement = 1.2 },
                    priceRatio = 0.05,
                    requiredEquipmentLevel = { repair = 1, replacement = 1 }
                }
            })
        })
    }, "implement"),
    system("mowing", "ads_spec_system_mowing", M.APPLICABILITY.MOWER, {
        assembly("mowerMechanisms", "ads_component_assembly_mower_mechanisms", nil, {
            mowerComponent("mowerSuspension", "suspension", ADS_Config.COMPONENTS.MOWER.SUSPENSION_LIFE, 0.18, 0.04, 1.5, 2.0, 0.20),
            mowerComponent("mowerDrive", "drive", headerConfig.DRIVE_LIFE, 0.40, 0.10, 1.2, 1.5, 0.22),
            mowerComponent("mowerBar", "bar", headerConfig.BAR_LIFE, 0.15, 0.16, 1.5, 2.0, 0.17),
            mowerComponent("mowerKnife", "knife", headerConfig.KNIFE_LIFE, 0.25, 0.08, 0.8, 1.2, 0.12),
            mowerComponent("mowerConditioner", "conditioner", ADS_Config.COMPONENTS.MOWER.CONDITIONER_LIFE, 0.30, 0.10, 1.3, 1.8, 0.20),
            mowerComponent("mowerMerger", "merger", ADS_Config.COMPONENTS.MOWER.MERGER_LIFE, 0.30, 0.08, 1.2, 1.6, 0.18)
        })
    }, "shared")
}

-- ==========================================================
--                           INDEXES
-- ==========================================================

M.SYSTEMS_BY_ID = {}
M.ASSEMBLIES_BY_ID = {}
M.COMPONENTS_BY_ID = {}
M.ORDERED_COMPONENTS = {}

local function indexRegistry()
    for systemIndex, systemDefinition in ipairs(M.REGISTRY) do
        systemDefinition.order = systemIndex
        M.SYSTEMS_BY_ID[systemDefinition.id] = systemDefinition

        for assemblyIndex, assemblyDefinition in ipairs(systemDefinition.assemblies or {}) do
            assemblyDefinition.order = assemblyIndex
            assemblyDefinition.systemId = systemDefinition.id
            M.ASSEMBLIES_BY_ID[assemblyDefinition.id] = assemblyDefinition

            for componentIndex, componentDefinition in ipairs(assemblyDefinition.components or {}) do
                componentDefinition.order = componentIndex
                componentDefinition.systemId = systemDefinition.id
                componentDefinition.assemblyId = assemblyDefinition.id
                local expectedFailureId = componentDefinition.primaryFailureId or toFailureId(componentDefinition.id)
                if componentDefinition.wearBehavior ~= M.WEAR_BEHAVIORS.TIME
                    and componentDefinition.wearBehavior ~= M.WEAR_BEHAVIORS.EVENT then
                    print(string.format(
                        "[ADS_COMPONENTS] Component '%s' has invalid wear behavior '%s'",
                        tostring(componentDefinition.id),
                        tostring(componentDefinition.wearBehavior)
                    ))
                    componentDefinition.wearBehavior = M.WEAR_BEHAVIORS.TIME
                elseif componentDefinition.wearBehavior == M.WEAR_BEHAVIORS.EVENT
                    and (componentDefinition.wearEvent == nil
                        or (tonumber(componentDefinition.referenceEvents) or 0) <= 0) then
                    print(string.format(
                        "[ADS_COMPONENTS] Event-wear component '%s' requires wearEvent and positive referenceEvents",
                        tostring(componentDefinition.id)
                    ))
                    componentDefinition.wearBehavior = M.WEAR_BEHAVIORS.TIME
                end
                -- Wear-only components may have no implemented failures yet.
                -- When present, the generated primary failure must be stress-triggered.
                local failureModes = componentDefinition.failureModes or {}
                if failureModes[1] ~= nil and failureModes[1] ~= expectedFailureId then
                    print(string.format(
                        "[ADS_COMPONENTS] Component '%s' must use failure '%s'",
                        tostring(componentDefinition.id),
                        expectedFailureId
                    ))
                elseif failureModes[1] ~= nil and ADS_VehiclePerformance ~= nil
                    and ADS_VehiclePerformance.isFailureRandomlyTriggerable ~= nil
                    and not ADS_VehiclePerformance.isFailureRandomlyTriggerable(failureModes[1]) then
                    print(string.format(
                        "[ADS_COMPONENTS] Component '%s' primary failure '%s' must be stress-triggerable",
                        tostring(componentDefinition.id),
                        tostring(failureModes[1])
                    ))
                end
                M.COMPONENTS_BY_ID[componentDefinition.id] = componentDefinition
                table.insert(M.ORDERED_COMPONENTS, componentDefinition)
            end
        end
    end
end

indexRegistry()

-- ==========================================================
--                    SYSTEM RESOURCE CACHE
-- ==========================================================

-- An explicit snapshot lets migration calculate condition before filling
-- missing components, using the same price weights as the normal cache.
function M.recalculateSystemResources(vehicle, components)
    local spec, domain = getComponentSpec(vehicle)
    if spec == nil then
        return {}
    end

    local resources = {}
    components = components or spec.components or {}
    local overallWeightedResource = 0.0
    local overallPriceRatio = 0.0
    local overallResourceSum = 0.0
    local overallComponentCount = 0
    local loaderSystemId = isTractorFrontLoader(vehicle) and M.ASSEMBLIES_BY_ID.workEquipment.systemId or nil

    for _, systemDefinition in ipairs(M.REGISTRY) do
        if systemDefinition.id == loaderSystemId or (systemDefinition.domain or "motorized") == domain
            or (systemDefinition.domain == "shared" and M.isApplicable(vehicle, systemDefinition.applicability)) then
            local weightedResource = 0.0
            local totalPriceRatio = 0.0
            local resourceSum = 0.0
            local componentCount = 0

            for _, assemblyDefinition in ipairs(systemDefinition.assemblies or {}) do
                for _, componentDefinition in ipairs(assemblyDefinition.components or {}) do
                    local state = components[componentDefinition.id]
                    if state ~= nil then
                        local resource = state.installed == false and 0.0
                            or sanitizeNumber(state.resource, 1.0, 0.0, 1.0)
                        local priceRatio = math.max(
                            tonumber(componentDefinition.workshop.priceRatio) or 0.0,
                            0.0
                        )

                        weightedResource = weightedResource + resource * priceRatio
                        totalPriceRatio = totalPriceRatio + priceRatio
                        resourceSum = resourceSum + resource
                        componentCount = componentCount + 1
                        overallWeightedResource = overallWeightedResource + resource * priceRatio
                        overallPriceRatio = overallPriceRatio + priceRatio
                        overallResourceSum = overallResourceSum + resource
                        overallComponentCount = overallComponentCount + 1
                    end
                end
            end

            if componentCount > 0 then
                if totalPriceRatio > 0 then
                    resources[systemDefinition.id] = weightedResource / totalPriceRatio
                else
                    resources[systemDefinition.id] = resourceSum / componentCount
                end
            end
        end
    end

    spec.componentSystemResources = resources
    if overallComponentCount == 0 then
        spec.conditionLevel = 1.0
    elseif overallPriceRatio > 0 then
        spec.conditionLevel = math.clamp(overallWeightedResource / overallPriceRatio, 0.0, 1.0)
    else
        spec.conditionLevel = math.clamp(overallResourceSum / overallComponentCount, 0.0, 1.0)
    end
    return resources
end

function M.updateConditionLevel(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return 1.0
    end

    M.recalculateSystemResources(vehicle)
    return spec.conditionLevel
end

-- ==========================================================
--                       STATE LIFECYCLE
-- ==========================================================

local function getOrderedStateIds(components)
    local ids = {}
    for componentId, _ in pairs(components or {}) do
        table.insert(ids, componentId)
    end
    table.sort(ids)
    return ids
end

local function getMinimumRepairResource()
    local maintenanceConfig = ADS_Config ~= nil and ADS_Config.MAINTENANCE or nil
    return tonumber(maintenanceConfig ~= nil and maintenanceConfig.COMPONENT_MIN_REPAIR_RESOURCE or nil) or 0.40
end

-- The existing component record format also carries fitted tyres. Qualify
-- their slot by specification so a different tyre never inherits its tread.
local function serializeState(components, tyres)
    local minimumRepairResource = getMinimumRepairResource()
    local entries = {}
    local ids = getOrderedStateIds(components)
    if tyres ~= nil then
        for _, record in ipairs(tyres.records) do
            ids[#ids + 1] = record
        end
    end
    for _, componentId in ipairs(ids) do
        local tyre = tyres ~= nil and tyres.byRecord[componentId] or nil
        local state = tyre ~= nil and normalizeComponentState(tyre.id, tyre.state)
            or normalizeComponentState(componentId, components[componentId])
        local history = {}
        for _, factorId in ipairs(getOrderedStateIds(state.stressHistory)) do
            local stress = sanitizeNumber(state.stressHistory[factorId], 0, 0)
            if stress > 0 then
                table.insert(history, ADS_Utils.encodeDelimitedString(factorId)
                    .. ":" .. string.format("%.9f", stress))
            end
        end
        -- Six decimals can round a worn part back into the repairable range.
        local nearRepairLimit = math.abs(state.resource - minimumRepairResource) <= 0.0000005
        table.insert(entries, table.concat({
            ADS_Utils.encodeDelimitedString(componentId),
            string.format(nearRepairLimit and "%.17g" or "%.6f", state.resource),
            string.format("%.6f", state.stress),
            ADS_Utils.encodeDelimitedString(state.partType),
            string.format("%.3f", state.lastStressTime),
            state.defect == true and "1" or "0",
            string.format("%.9f", state.totalStress),
            table.concat(history, ","),
            string.format("%.9f", state.maintenanceStress),
            string.format("%.9f", state.stressBaseline),
            string.format("%.9f", state.maintenanceStressBaseline),
            string.format("%.9f", state.failureTotalStress or -1),
            string.format("%.9f", state.failureMaintenanceStress or 0),
            state.failureDefect == true and "1" or "0",
            state.installed == false and "0" or "1",
            state.defectRevealed and "1" or "0"
        }, "|"))
        -- A sparse extension immediately follows its component. Older readers
        -- ignore the unknown record and can still load every v10 part.
        if state.operationStress or state.failureOperationReason then
            entries[#entries + 1] = table.concat({
                "@operation", ADS_Utils.encodeDelimitedString(componentId),
                string.format("%.17g", state.operationStress or 0),
                string.format("%.17g", state.operationStressBaseline or 0),
                state.operationReason or "",
                string.format("%.17g", state.failureOperationStress or 0),
                state.failureOperationReason or "",
                state.failureOperationCritical and "1" or "0"
            }, "|")
        end
    end
    return table.concat(entries, ";")
end

local function deserializeStressHistory(serialized)
    local history = {}
    for entry in string.gmatch(serialized or "", "([^,]+)") do
        local encodedId, value = string.match(entry, "^([^:]+):([^:]+)$")
        if encodedId ~= nil then
            local factorId = ADS_Utils.decodeDelimitedString(encodedId)
            local aliases = ADS_Factors ~= nil and ADS_Factors.FACTOR_ALIASES or {}
            factorId = aliases[factorId] or factorId
            local stress = sanitizeNumber(value, 0, 0)
            if factorId ~= "" and stress > 0 then
                history[factorId] = (history[factorId] or 0) + stress
            end
        end
    end
    return history
end

local function deserializeState(serialized, sourceVersion, tyres)
    local result = {}
    if serialized == nil or serialized == "" then
        return result
    end

    for entry in string.gmatch(tostring(serialized), "([^;]+)") do
        local fields = {}
        for field in string.gmatch(entry .. "|", "(.-)|") do
            table.insert(fields, field)
        end

        local componentId = ADS_Utils.decodeDelimitedString(fields[1] or "")
        local version = tonumber(sourceVersion) or 0
        -- New fields are appended; older saves start lifetime stress at zero.
        local isDiscoveryVersion = version == 10 and #fields == 16
        local isInstalledVersion = isDiscoveryVersion or (version == 9 and #fields == 15)
        local isAssessmentVersion = isInstalledVersion or (version == 8 and #fields == 14)
        local isHistoryVersion = isAssessmentVersion or (version == 7 and #fields == 8)
        local isTotalStressVersion = isHistoryVersion or (version == 6 and #fields == 7)
        local isDefectVersion = isTotalStressVersion or (version == 5 and #fields == 6)
        local isCurrentVersion = isDefectVersion or (version == 4 and #fields == 5)
        local isLegacyVersion = version >= 2 and version <= 3 and #fields == 7
        local tyre = tyres ~= nil and tyres.byRecord[componentId] or nil
        if version == 10 and componentId == "@operation" and #fields == 8 then
            local state = result[ADS_Utils.decodeDelimitedString(fields[2])]
            local rules = ADS_Config.MAINTENANCE.CONDITION_MONITOR.OPERATION_WARNINGS
            if state ~= nil then
                state.operationStress = sanitizeNumber(fields[3], 0, 0, state.totalStress - state.maintenanceStress)
                state.operationStressBaseline = sanitizeNumber(fields[4], 0, 0, state.operationStress)
                state.operationReason = rules[fields[5]] and fields[5] or nil
                if state.failureTotalStress ~= nil and rules[fields[7]] then
                    state.failureOperationStress = sanitizeNumber(fields[6], 0, 0,
                        state.failureTotalStress - state.failureMaintenanceStress)
                    state.failureOperationReason = fields[7]
                    state.failureOperationCritical = fields[8] == "1"
                end
            end
        elseif tyre ~= nil and isDiscoveryVersion then
            -- Only tread is simulated. Never import stress or failure metadata.
            tyre.state.resource = sanitizeNumber(fields[2], tyre.state.resource, 0, 1)
        elseif (isCurrentVersion or isLegacyVersion) and M.COMPONENTS_BY_ID[componentId] ~= nil then
            local stressIndex = isCurrentVersion and 3 or 4
            local partTypeIndex = isCurrentVersion and 4 or 6
            local lastStressTimeIndex = isCurrentVersion and 5 or 7
            result[componentId] = normalizeComponentState(componentId, {
                resource = fields[2],
                stress = fields[stressIndex],
                partType = ADS_Utils.decodeDelimitedString(fields[partTypeIndex] or ""),
                lastStressTime = fields[lastStressTimeIndex],
                defect = isDefectVersion and fields[6] == "1",
                totalStress = isTotalStressVersion and fields[7] or 0,
                stressHistory = isHistoryVersion and deserializeStressHistory(fields[8]) or nil,
                maintenanceStress = isAssessmentVersion and fields[9] or nil,
                stressBaseline = isAssessmentVersion and fields[10] or nil,
                maintenanceStressBaseline = isAssessmentVersion and fields[11] or nil,
                failureTotalStress = isAssessmentVersion and tonumber(fields[12]) ~= nil
                    and tonumber(fields[12]) >= 0 and fields[12] or nil,
                failureMaintenanceStress = isAssessmentVersion and fields[13] or nil,
                failureDefect = isAssessmentVersion and fields[14] == "1",
                installed = not isInstalledVersion or fields[15] ~= "0",
                defectRevealed = isDiscoveryVersion and fields[16] == "1"
            })
        end
    end
    return result
end

local function reconcileApplicableState(vehicle, loadedState)
    local applicableDefinitions = M.getApplicableComponents(vehicle)
    local nextState = {}
    local missingDefinitions = {}
    for _, definition in ipairs(applicableDefinitions) do
        local componentId = definition.id
        local savedState = type(loadedState) == "table" and loadedState[componentId] or nil
        if type(savedState) == "table" then
            nextState[componentId] = normalizeComponentState(componentId, savedState)
        else
            table.insert(missingDefinitions, definition)
        end
    end

    local spec = getComponentSpec(vehicle)
    local initialResource
    if #missingDefinitions > 0 and next(nextState) ~= nil then
        -- Take one snapshot before inserting any new part; otherwise each
        -- default resource would inflate the average for the next component.
        M.recalculateSystemResources(vehicle, nextState)
        initialResource = spec ~= nil and spec.conditionLevel or 1.0
    end
    -- A nonempty save can contain only components no longer applicable to
    -- this vehicle. With no usable condition, fall back to operating hours.
    local fallbackHours = initialResource == nil and vehicle.isServer
        and type(loadedState) == "table" and next(loadedState) ~= nil
        and getVehicleOperatingHours(vehicle) or nil
    for _, definition in ipairs(missingDefinitions) do
        local state
        if definition.startsNewWhenMissing == true then
            -- Older saves have no record of cold starts to infer plug wear.
            state = createComponentState(definition.id)
        elseif fallbackHours ~= nil then
            state = createComponentStateFromOperatingHours(definition, fallbackHours)
        else
            state = createComponentState(definition.id)
            state.resource = initialResource or state.resource
        end
        nextState[definition.id] = state
    end
    return nextState
end

local function computeStateHash(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return ""
    end
    -- Periodic dirty checks only need tyre identity and tread. Avoid encoding
    -- paths and formatting inactive stress fields on every simulation tick.
    local components = serializeState(spec.components)
    if spec.tyres == nil then return components end
    local parts = {components}
    for _, record in ipairs(spec.tyres.records) do
        parts[#parts + 1] = record
        local resource = spec.tyres.byRecord[record].state.resource
        parts[#parts + 1] = string.format("%.6f", sanitizeNumber(resource, 1, 0, 1))
    end
    return table.concat(parts, "\0")
end

local function invalidateSerializedStreamCache(spec)
    if spec ~= nil then
        spec._cachedSerializedComponents = nil
        spec._cachedSerializedComponentsTime = nil
    end
end

local function syncFloatChanged(firstValue, secondValue, epsilon)
    if (firstValue == nil) ~= (secondValue == nil) then
        return true
    end
    if firstValue == nil then
        return false
    end
    return math.abs(firstValue - secondValue) > epsilon
end

local function getResourceSyncBand(resource)
    local wear = 1 - sanitizeNumber(resource, 1.0, 0.0, 1.0)
    if wear <= 0.01 then
        return 0
    elseif wear < 0.20 then
        return 1
    elseif wear < 0.40 then
        return 2
    elseif wear < 0.60 then
        return 3
    elseif wear < 0.80 then
        return 4
    elseif wear < 1.0 then
        return 5
    end
    return 6
end

local function evaluateMaintenanceStress(state, forFailure, periodBaseline)
    local source = type(state) == "table" and state or {}
    local total, maintenance, operation, reason
    local defect = source.defect == true
    if forFailure then
        -- The failure snapshot already covers the period up to the first fault.
        total = sanitizeNumber(source.failureTotalStress, 0, 0)
        maintenance = sanitizeNumber(source.failureMaintenanceStress, 0, 0)
        operation = source.failureOperationStress or 0
        reason = source.failureOperationReason
        defect = defect or source.failureDefect == true
    else
        total = sanitizeNumber(source.totalStress, 0, 0)
        maintenance = sanitizeNumber(source.maintenanceStress, 0, 0)
        local operationBaseline = source.operationStressBaseline or 0
        local totalBaseline = sanitizeNumber(source.stressBaseline, total, 0)
        local maintenanceBaseline = sanitizeNumber(source.maintenanceStressBaseline, maintenance, 0)
        if type(periodBaseline) == "table" then
            operationBaseline = math.max(operationBaseline, sanitizeNumber(periodBaseline.operationStress, 0, 0))
            totalBaseline = math.max(totalBaseline, sanitizeNumber(periodBaseline.totalStress, 0, 0))
            maintenanceBaseline = math.max(maintenanceBaseline, sanitizeNumber(periodBaseline.maintenanceStress, 0, 0))
        end
        operation = math.max((source.operationStress or 0) - operationBaseline, 0)
        reason = source.operationReason
        total = math.max(total - totalBaseline, 0)
        maintenance = math.max(maintenance - maintenanceBaseline, 0)
    end
    maintenance = math.min(maintenance, total)
    operation = math.min(operation, total - maintenance)
    local responsible = maintenance + operation
    local share = total > 0 and responsible / total or 0
    local direct = forFailure and source.failureOperationCritical == true and reason ~= nil
    if defect or (responsible <= 0 and not direct) then
        return total, maintenance, share, defect, false, operation
    end

    local maintenanceConfig = ADS_Config ~= nil and ADS_Config.MAINTENANCE or nil
    local config = maintenanceConfig ~= nil and maintenanceConfig.CONDITION_MONITOR or {}
    local minimum = sanitizeNumber(config.MIN_MAINTENANCE_STRESS, 0.10, 0)
    local minimumShare = sanitizeNumber(config.MIN_MAINTENANCE_STRESS_SHARE, 0.25, 0, 1)
    local requiresRepair = direct or (responsible + 1e-9 >= minimum and share + 1e-9 >= minimumShare)
    -- An old maintenance-only denial must not be relabelled by a tiny warning contribution.
    local dueToOperation = direct or (requiresRepair and operation > 0
        and (maintenance + 1e-9 < minimum or maintenance / total + 1e-9 < minimumShare))
    return total, maintenance, share, defect, requiresRepair, operation, dueToOperation and reason or nil
end

local function hasStressHistoryChanged(cachedHistory, liveHistory, epsilon)
    if type(liveHistory) ~= "table" then
        local changed = cachedHistory ~= nil and (cachedHistory._count or 0) > 0
        return changed, changed
    end
    local liveCount = 0
    local hasMinorDelta = false
    for factorId, rawValue in pairs(liveHistory) do
        local value = sanitizeNumber(rawValue, 0, 0)
        if value > 0 then
            liveCount = liveCount + 1
            local cachedValue = cachedHistory ~= nil and cachedHistory[factorId] or nil
            if cachedValue == nil then
                return true, true
            end
            local diff = math.abs(cachedValue - value)
            if diff > epsilon then
                return true, true
            end
            if diff > M.SYNC_MINOR_EPSILON then
                hasMinorDelta = true
            end
        end
    end
    local cachedCount = cachedHistory ~= nil and cachedHistory._count or 0
    local countChanged = liveCount ~= cachedCount
    return countChanged, countChanged or hasMinorDelta
end

local function hasComponentEntryChanged(cached, state, leaseBaseline)
    if cached == nil or state == nil then
        return true, true
    end
    local partType = getInstalledPartType(state.partType)
    local defect = state.defect == true
    local installed = state.installed ~= false
    local failureDefect = state.failureDefect == true
    local defectRevealed = state.defectRevealed == true
    local failureTotalStress = state.failureTotalStress ~= nil and sanitizeNumber(state.failureTotalStress, 0, 0) or nil
    local failureMaintenanceStress = failureTotalStress ~= nil
        and sanitizeNumber(state.failureMaintenanceStress, 0, 0) or nil

    if cached.partType ~= partType
        or cached.defect ~= defect
        or cached.installed ~= installed
        or cached.failureDefect ~= failureDefect
        or cached.operationReason ~= state.operationReason
        or cached.failureOperationReason ~= state.failureOperationReason
        or cached.failureOperationCritical ~= state.failureOperationCritical
        or cached.failureOperationStress ~= state.failureOperationStress
        or cached.operationStressBaseline ~= state.operationStressBaseline
        or cached.defectRevealed ~= defectRevealed then
        return true, true
    end

    local resource = sanitizeNumber(state.resource, 1.0, 0.0, 1.0)
    local stress = sanitizeNumber(state.stress, 0.0, 0.0, resource)
    local totalStress = sanitizeNumber(state.totalStress, 0.0, 0.0)
    local maintenanceStress = sanitizeNumber(state.maintenanceStress, 0.0, 0.0, totalStress)
    local stressBaseline = sanitizeNumber(state.stressBaseline, 0.0, 0.0)
    local maintenanceStressBaseline = sanitizeNumber(state.maintenanceStressBaseline, 0.0, 0.0)

    local minimumRepairResource = getMinimumRepairResource()
    if (cached.resource < minimumRepairResource) ~= (resource < minimumRepairResource)
        or getResourceSyncBand(cached.resource) ~= getResourceSyncBand(resource) then
        return true, true
    end

    if (cached.stress <= 0) ~= (stress <= 0)
        or (cached.totalStress <= 0) ~= (totalStress <= 0)
        or (cached.maintenanceStress <= 0) ~= (maintenanceStress <= 0) then
        return true, true
    end

    local _, _, _, _, requiresRepair = evaluateMaintenanceStress(state, false, nil)
    local _, _, _, _, failureRequiresRepair = evaluateMaintenanceStress(state, true, nil)
    if cached.requiresRepair ~= requiresRepair
        or cached.failureRequiresRepair ~= failureRequiresRepair then
        return true, true
    end

    if syncFloatChanged(cached.resource, resource, M.SYNC_RESOURCE_EPSILON)
        or syncFloatChanged(cached.stress, stress, M.SYNC_STRESS_EPSILON)
        or syncFloatChanged(cached.totalStress, totalStress, M.SYNC_TOTAL_STRESS_EPSILON)
        or syncFloatChanged(cached.maintenanceStress, maintenanceStress, M.SYNC_TOTAL_STRESS_EPSILON)
        or syncFloatChanged(cached.operationStress, state.operationStress, M.SYNC_TOTAL_STRESS_EPSILON)
        or syncFloatChanged(cached.stressBaseline, stressBaseline, M.SYNC_TOTAL_STRESS_EPSILON)
        or syncFloatChanged(cached.maintenanceStressBaseline, maintenanceStressBaseline, M.SYNC_TOTAL_STRESS_EPSILON)
        or syncFloatChanged(cached.failureTotalStress, failureTotalStress, M.SYNC_TOTAL_STRESS_EPSILON)
        or syncFloatChanged(cached.failureMaintenanceStress, failureMaintenanceStress, M.SYNC_TOTAL_STRESS_EPSILON) then
        return true, true
    end

    local historyChanged, historyMinor = hasStressHistoryChanged(cached.stressHistory, state.stressHistory, M.SYNC_HISTORY_EPSILON)
    if historyChanged then
        return true, true
    end

    -- A used machine can cross a lease threshold without changing its general
    -- assessment. Compare both states over the same lease and repair period.
    if leaseBaseline ~= nil and (cached.totalStress ~= totalStress
        or cached.maintenanceStress ~= maintenanceStress
        or cached.operationStress ~= state.operationStress
        or cached.stressBaseline ~= stressBaseline
        or cached.maintenanceStressBaseline ~= maintenanceStressBaseline) then
        local _, _, _, _, previousRepair = evaluateMaintenanceStress(cached, false, leaseBaseline)
        local _, _, _, _, currentRepair = evaluateMaintenanceStress(state, false, leaseBaseline)
        if previousRepair ~= currentRepair then
            return true, true
        end
    end

    local hasMinorDelta = historyMinor
        or syncFloatChanged(cached.resource, resource, M.SYNC_MINOR_EPSILON)
        or syncFloatChanged(cached.stress, stress, M.SYNC_MINOR_EPSILON)
        or syncFloatChanged(cached.totalStress, totalStress, M.SYNC_MINOR_EPSILON)
        or syncFloatChanged(cached.maintenanceStress, maintenanceStress, M.SYNC_MINOR_EPSILON)
        or syncFloatChanged(cached.operationStress, state.operationStress, M.SYNC_MINOR_EPSILON)
        or syncFloatChanged(cached.stressBaseline, stressBaseline, M.SYNC_MINOR_EPSILON)
        or syncFloatChanged(cached.maintenanceStressBaseline, maintenanceStressBaseline, M.SYNC_MINOR_EPSILON)
        or syncFloatChanged(cached.failureTotalStress, failureTotalStress, M.SYNC_MINOR_EPSILON)
        or syncFloatChanged(cached.failureMaintenanceStress, failureMaintenanceStress, M.SYNC_MINOR_EPSILON)
    return false, hasMinorDelta
end

local function hasComponentMapChanged(vehicle, cachedSnapshot, liveMap)
    if cachedSnapshot == nil or cachedSnapshot.entries == nil then
        return true, true
    end
    local leaseBaselines
    if ADS_Leasing ~= nil and ADS_Leasing.isLeasedVehicle ~= nil and ADS_Leasing.isLeasedVehicle(vehicle) then
        leaseBaselines = ADS_Leasing.getServiceRecord(vehicle).componentBaselines
    end
    local entries = cachedSnapshot.entries
    local liveCount = 0
    local hasMinorDelta = false
    for componentId, state in pairs(liveMap or {}) do
        liveCount = liveCount + 1
        local changed, minorDelta = hasComponentEntryChanged(entries[componentId], state,
            leaseBaselines ~= nil and leaseBaselines[componentId] or nil)
        if changed then
            return true, true
        end
        if minorDelta then
            hasMinorDelta = true
        end
    end
    local countChanged = liveCount ~= (cachedSnapshot._count or 0)
    return countChanged, countChanged or hasMinorDelta
end

local function captureComponentMapSnapshot(targetMap, liveMap)
    local snapshot = type(targetMap) == "table" and targetMap or {}
    local entries = snapshot.entries
    if type(entries) ~= "table" then
        entries = {}
        snapshot.entries = entries
    end

    for componentId in pairs(entries) do
        if liveMap == nil or liveMap[componentId] == nil then
            entries[componentId] = nil
        end
    end

    local count = 0
    for componentId, state in pairs(liveMap or {}) do
        count = count + 1
        local entry = entries[componentId]
        if type(entry) ~= "table" then
            entry = { stressHistory = {} }
            entries[componentId] = entry
        end
        local resource = sanitizeNumber(state.resource, 1.0, 0.0, 1.0)
        local totalStress = sanitizeNumber(state.totalStress, 0.0, 0.0)
        local failureTotalStress = state.failureTotalStress ~= nil and sanitizeNumber(state.failureTotalStress, 0, 0) or nil
        entry.resource = resource
        entry.stress = sanitizeNumber(state.stress, 0.0, 0.0, resource)
        entry.partType = getInstalledPartType(state.partType)
        entry.defect = state.defect == true
        entry.installed = state.installed ~= false
        entry.totalStress = totalStress
        entry.maintenanceStress = sanitizeNumber(state.maintenanceStress, 0.0, 0.0, totalStress)
        entry.stressBaseline = sanitizeNumber(state.stressBaseline, 0.0, 0.0)
        entry.maintenanceStressBaseline = sanitizeNumber(state.maintenanceStressBaseline, 0.0, 0.0)
        entry.failureTotalStress = failureTotalStress
        entry.failureMaintenanceStress = failureTotalStress ~= nil
            and sanitizeNumber(state.failureMaintenanceStress, 0.0, 0.0) or nil
        entry.failureDefect = state.failureDefect == true
        entry.operationStress = state.operationStress
        entry.operationStressBaseline = state.operationStressBaseline
        entry.operationReason = state.operationReason
        entry.failureOperationStress = state.failureOperationStress
        entry.failureOperationReason = state.failureOperationReason
        entry.failureOperationCritical = state.failureOperationCritical
        entry.defectRevealed = state.defectRevealed == true
        local _, _, _, _, requiresRepair = evaluateMaintenanceStress(state, false, nil)
        local _, _, _, _, failureRequiresRepair = evaluateMaintenanceStress(state, true, nil)
        entry.requiresRepair = requiresRepair
        entry.failureRequiresRepair = failureRequiresRepair

        local historySnapshot = entry.stressHistory
        if type(historySnapshot) ~= "table" then
            historySnapshot = {}
            entry.stressHistory = historySnapshot
        end
        local liveHistory = state.stressHistory
        for factorId in pairs(historySnapshot) do
            if factorId ~= "_count" then
                local liveValue = type(liveHistory) == "table" and sanitizeNumber(liveHistory[factorId], 0, 0) or 0
                if liveValue <= 0 then
                    historySnapshot[factorId] = nil
                end
            end
        end
        local historyCount = 0
        if type(liveHistory) == "table" then
            for factorId, rawValue in pairs(liveHistory) do
                local value = sanitizeNumber(rawValue, 0, 0)
                if value > 0 then
                    historyCount = historyCount + 1
                    historySnapshot[factorId] = value
                end
            end
        end
        historySnapshot._count = historyCount
    end
    snapshot._count = count
    return snapshot
end

local function hasTyresChanged(cachedTyres, liveTyres)
    if (cachedTyres == nil) ~= (liveTyres == nil) then
        return true, true
    end
    if liveTyres == nil then
        return false, false
    end
    local liveRecords = liveTyres.records or {}
    local cachedRecords = cachedTyres.records or {}
    if #cachedRecords ~= #liveRecords then
        return true, true
    end
    local minimumRepairResource = getMinimumRepairResource()
    local hasMinorDelta = false
    for index, record in ipairs(liveRecords) do
        if cachedRecords[index] ~= record then
            return true, true
        end
        local tyreEntry = liveTyres.byRecord[record]
        local resource = sanitizeNumber(tyreEntry ~= nil and tyreEntry.state ~= nil and tyreEntry.state.resource or nil, 1, 0, 1)
        local cachedResource = cachedTyres.resources[record]
        if cachedResource == nil
            or (cachedResource < minimumRepairResource) ~= (resource < minimumRepairResource)
            or getResourceSyncBand(cachedResource) ~= getResourceSyncBand(resource)
            or syncFloatChanged(cachedResource, resource, M.SYNC_RESOURCE_EPSILON) then
            return true, true
        end
        if syncFloatChanged(cachedResource, resource, M.SYNC_MINOR_EPSILON) then
            hasMinorDelta = true
        end
    end
    return false, hasMinorDelta
end

local function captureTyresSnapshot(cachedTyres, liveTyres)
    if liveTyres == nil then
        return nil
    end
    local snapshot = type(cachedTyres) == "table" and cachedTyres or {}
    local records = snapshot.records
    if type(records) ~= "table" then
        records = {}
        snapshot.records = records
    end
    for i = #records, 1, -1 do
        records[i] = nil
    end
    local resources = snapshot.resources
    if type(resources) ~= "table" then
        resources = {}
        snapshot.resources = resources
    end
    for k in pairs(resources) do
        resources[k] = nil
    end
    for index, record in ipairs(liveTyres.records or {}) do
        records[index] = record
        local tyreEntry = liveTyres.byRecord[record]
        resources[record] = sanitizeNumber(tyreEntry ~= nil and tyreEntry.state ~= nil and tyreEntry.state.resource or nil, 1, 0, 1)
    end
    return snapshot
end

function M.initializeTyres(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec == nil then return end
    invalidateSerializedStreamCache(spec)
    local fitted = ADS_Tyres.discover(vehicle)
    if fitted ~= nil then
        fitted.records = getOrderedStateIds(fitted.byRecord)
        for record, tyre in pairs(fitted.byRecord) do
            local previous = spec.tyres ~= nil and spec.tyres.byRecord[record] or nil
            tyre.state = previous ~= nil and previous.state or createComponentState(tyre.id)
        end
    end
    spec.tyres = fitted
end

function M.initializeState(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return
    end
    invalidateSerializedStreamCache(spec)
    spec.components = {}
    spec.componentSystemResources = {}
    spec.conditionLevel = 1.0
    spec.componentStateVersion = M.STATE_VERSION
    spec.componentSimulationTime = 0.0
    spec._hasLoadedComponentState = false
end

function M.initializeFromOperatingHours(vehicle, operatingHours)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return false
    end
    invalidateSerializedStreamCache(spec)

    local resolvedOperatingHours = operatingHours ~= nil
        and math.max(tonumber(operatingHours) or 0, 0)
        or getVehicleOperatingHours(vehicle)
    local initializedState = {}

    for _, definition in ipairs(M.getApplicableComponents(vehicle)) do
        initializedState[definition.id] = createComponentStateFromOperatingHours(
            definition,
            resolvedOperatingHours
        )
    end

    spec.components = initializedState
    -- Component wear feeds resolved effects (e.g. BRAKE_FORCE_MODIFIER), so a
    -- regenerated component state must not be served from the stale cache.
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    end
    M.recalculateSystemResources(vehicle)
    spec.componentStateVersion = M.STATE_VERSION
    spec._hasLoadedComponentState = true
    M.raiseDirty(vehicle)
    return true
end

--- A transient ownership history supplies correlated use and replacement
--- choices. Only installed state is persisted, never fictitious repair logs.
function M.initializeFromHistory(vehicle, history)
    local spec = getComponentSpec(vehicle)
    if spec == nil or not vehicle.isServer or history == nil then return false end
    local config = ADS_Config.VEHICLE_INITIALIZATION
    local states = {}
    local amplitude = config.COMPONENT_RANDOM_AMPLITUDE * (0.25 + 0.75 * history.maturity)
    history.replacements = {}
    local defects = 0
    for _, definition in ipairs(M.getApplicableComponents(vehicle)) do
        local spread = 1 - amplitude + history.random() * amplitude * 2
        local use = history.wear * (history.systemWear[definition.systemId] or 1) * spread
        local wear = estimateComponentWear(definition, history.operatingHours) * use
        local floor = getMinimumInitialResource() * spread
        local state = createComponentState(definition.id)
        local replacementAge
        local pressure = math.max(wear - config.REPLACEMENT_WEAR_START, 0)
        local expense = 1 + definition.workshop.priceRatio * config.EXPENSIVE_REPLACEMENT_PENALTY
        local chance = 1 - math.exp(-pressure * history.pattern.REPLACEMENT_RATE / expense)
        if history.maturity > 0 and history.random() < chance then
            local allowed = {OEM = true, AFTERMARKET = true, PREMIUM = true,
                USED = definition.workshop.usedInInitialHistory == true}
            local tier = history.pick(history.pattern.PART_TIERS, {"OEM", "AFTERMARKET", "PREMIUM", "USED"}, allowed)
            local purchasedType = AdvancedDamageSystem.PART_TYPES[tier]
            state.partType = getInstalledPartType(purchasedType)
            local initial = M.createInitialPartState(purchasedType, history.random)
            local lifeHours = 1 / math.max(estimateComponentWear(definition, 1), 0.000001)
            replacementAge = math.min(history.operatingHours, lifeHours * history.range(config.REPLACEMENT_AGE_SHARE))
            local tierConfig = getPartTierConfig(purchasedType)
            wear = estimateComponentWear(definition, replacementAge) * use * (tierConfig.WEAR_RATE_MULTIPLIER or 1)
            state.resource = math.clamp(initial.resource - wear, floor, 1)
            -- The machine was parked before handover: stress is transient,
            -- including stress a used boxed part had when it was installed.
            if replacementAge <= lifeHours * config.DEFECT_MAX_AGE_SHARE and defects < config.MAX_INITIAL_DEFECTS then
                state.defect = history.random() < (tierConfig.DEFECT_CHANCE or 0) * history.pattern.DEFECT_MULTIPLIER
                if state.defect then defects = defects + 1 end
            end
            table.insert(history.replacements, definition.id)
        else
            state.resource = math.clamp(1 - wear, floor, 1)
        end
        states[definition.id] = state
    end
    if next(states) == nil then return false end
    spec.components = states
    spec.componentStateVersion = M.STATE_VERSION
    spec.componentSimulationTime = 0
    spec._hasLoadedComponentState = true
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    end
    M.recalculateSystemResources(vehicle)
    M.raiseDirty(vehicle)
    return true
end

function M.initializeFromConditionLevel(vehicle, targetCondition, randomAmplitude)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return false
    end

    local definitions = M.getApplicableComponents(vehicle)
    if #definitions == 0 then
        spec.components = {}
        M.recalculateSystemResources(vehicle)
        return false
    end

    local target = math.clamp(tonumber(targetCondition) or 1.0, 0.0, 1.0)
    local amplitude = math.clamp(tonumber(randomAmplitude) or 0.0, 0.0, 0.95)
    local entries = {}
    local totalPriceRatio = 0.0

    for _, definition in ipairs(definitions) do
        local priceRatio = math.max(tonumber(definition.workshop.priceRatio) or 0.0, 0.0)
        local nominalLife = math.max(tonumber(definition.nominalLife) or 1.0, 0.000001)
        local randomFactor = 1.0 - amplitude + math.random() * amplitude * 2.0
        entries[#entries + 1] = {
            definition = definition,
            score = definition.baseWearMultiplier == 0 and 0 or randomFactor / nominalLife,
            weight = priceRatio,
            minimumResource = math.min(getMinimumInitialResource() * randomFactor, 1)
        }
        totalPriceRatio = totalPriceRatio + priceRatio
    end

    if totalPriceRatio <= 0 then
        for _, entry in ipairs(entries) do
            entry.weight = 1.0
        end
        totalPriceRatio = #entries
    end

    local function getWeightedResource(wearScale)
        local weightedResource = 0.0
        for _, entry in ipairs(entries) do
            weightedResource = weightedResource
                + math.clamp(1.0 - wearScale * entry.score, entry.minimumResource, 1.0) * entry.weight
        end
        return weightedResource / totalPriceRatio
    end

    local wearScale = 0.0
    if target < 1.0 then
        local low = 0.0
        local high = 1.0
        while getWeightedResource(high) > target and high < 1048576 do
            high = high * 2.0
        end
        for _ = 1, 60 do
            local middle = (low + high) * 0.5
            if getWeightedResource(middle) > target then
                low = middle
            else
                high = middle
            end
        end
        wearScale = (low + high) * 0.5
    end

    local initializedState = {}
    for _, entry in ipairs(entries) do
        -- Sample the floor once, before solving. Rerolling after the search
        -- would break monotonicity and change the requested appraisal again.
        local resource = math.clamp(1.0 - wearScale * entry.score, entry.minimumResource, 1.0)
        initializedState[entry.definition.id] = {
            id = entry.definition.id,
            resource = resource,
            stress = 0.0,
            totalStress = 0.0,
            stressHistory = {},
            partType = getDefaultPartType(),
            lastStressTime = 0.0,
            defect = false,
            installed = true
        }
    end

    spec.components = initializedState
    -- Component wear feeds resolved effects (e.g. BRAKE_FORCE_MODIFIER), so a
    -- regenerated component state must not be served from the stale cache.
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    end
    M.recalculateSystemResources(vehicle)
    spec.componentStateVersion = M.STATE_VERSION
    spec._hasLoadedComponentState = true
    M.raiseDirty(vehicle)
    return true, spec.conditionLevel
end

function M.getVanillaSellPriceCondition(vehicle)
    local configuredPrice, storeItem = getConfiguredVehiclePrice(vehicle)
    if configuredPrice <= 0 or storeItem == nil
            or Vehicle == nil or Vehicle.calculateSellPrice == nil then
        return 1.0, configuredPrice, configuredPrice
    end

    local repairPrice = vehicle.getRepairPrice ~= nil
        and math.max(tonumber(vehicle:getRepairPrice()) or 0, 0)
        or 0
    local wearAmount = vehicle.getWearTotalAmount ~= nil
        and math.clamp(tonumber(vehicle:getWearTotalAmount()) or 0, 0, 1)
        or 0
    local repaintPrice = Wearable ~= nil and Wearable.calculateRepaintPrice ~= nil
        and math.max(tonumber(Wearable.calculateRepaintPrice(configuredPrice, wearAmount)) or 0, 0)
        or 0
    local operatingTime = math.max(tonumber(vehicle.operatingTime) or 0, 0)
    local vanillaSellPrice = Vehicle.calculateSellPrice(
        storeItem,
        math.max(tonumber(vehicle.age) or 0, 0),
        operatingTime,
        configuredPrice,
        repairPrice,
        repaintPrice
    )
    vanillaSellPrice = math.max(tonumber(vanillaSellPrice) or configuredPrice, 0)

    return getPriceRatioCondition(vanillaSellPrice, configuredPrice), vanillaSellPrice, configuredPrice
end

function M.initializeFromVanillaSellPrice(vehicle, randomAmplitude)
    local _, vanillaSellPrice, configuredPrice = M.getVanillaSellPriceCondition(vehicle)
    local initialized, actualCondition = M.initializeFromSellPrice(vehicle, vanillaSellPrice, randomAmplitude)
    return initialized, actualCondition, vanillaSellPrice, configuredPrice
end

function M.getConditionLevelForPrice(sellPrice, configuredPrice, vehicle)
    if vehicle ~= nil then
        local appraisal = M.getVehicleAppraisal(vehicle)
        if appraisal ~= nil and appraisal.componentReferenceValue > 0 then
            -- Legacy price-based generation installs healthy OEM parts. Recovery labor of the
            -- previous installed parts must not inflate the target resource.
            return math.clamp(((tonumber(sellPrice) or 0) - appraisal.bodyValue - appraisal.consumableValue
                + appraisal.paintDeduction) / appraisal.componentReferenceValue, 0, 1)
        end
        return 1
    end
    -- Preserve the legacy two-argument API for external integrations.
    return getPriceRatioCondition(sellPrice, configuredPrice)
end

--- The legacy explicit price API uses the inverse appraisal, including
--- consumables and paint. The safe spawn floor can make a low target
--- unreachable; the returned condition always describes the actual result.
function M.initializeFromSellPrice(vehicle, sellPrice, randomAmplitude)
    return M.initializeFromConditionLevel(vehicle,
        M.getConditionLevelForPrice(sellPrice, getConfiguredVehiclePrice(vehicle), vehicle), randomAmplitude)
end

function M.getConfiguredVehiclePrice(vehicle)
    return getConfiguredVehiclePrice(vehicle)
end

--- Stress is rated against the remaining resource: the same absolute stress
--- matters more in a worn component. The effective floor keeps the ratio
--- finite for components near the end of their life.
function M.getComponentStressRatio(state)
    if state == nil then
        return nil
    end

    local resource = math.clamp(tonumber(state.resource) or 0, 0, 1)
    local effectiveResource = math.max(
        resource,
        math.clamp(
            tonumber(ADS_Config.COMPONENTS.RESOURCE_EFFECTIVE_FLOOR) or 0.10,
            0,
            1
        )
    )
    if effectiveResource <= 0 then
        return 0
    end
    return math.clamp((tonumber(state.stress) or 0) / effectiveResource, 0, 1)
end

-- A component that stopped being applicable (e.g. steering on a crawler loaded
-- from an older save) must not leave its failure behind: nothing could repair it.
local function pruneOrphanedComponentFailures(vehicle)
    local spec = getComponentSpec(vehicle)
    local registry = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.ConditionRegistry or nil
    if spec == nil or registry == nil or type(spec.activeBreakdowns) ~= "table" then
        return
    end

    local orphanedIds = {}
    for breakdownId, _ in pairs(spec.activeBreakdowns) do
        local definition = registry[breakdownId]
        local componentId = definition ~= nil and definition.componentId or nil
        if componentId ~= nil and not M.hasComponent(vehicle, componentId) then
            table.insert(orphanedIds, breakdownId)
        end
    end
    for _, breakdownId in ipairs(orphanedIds) do
        spec.activeBreakdowns[breakdownId] = nil
    end
end

function M.finalizeLoadedState(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return
    end
    invalidateSerializedStreamCache(spec)
    if vehicle.isServer and spec._hasLoadedComponentState ~= true then
        M.initializeFromOperatingHours(vehicle)
        if isTractorFrontLoader(vehicle) and vehicle.getDamageAmount ~= nil then
            -- Existing loaders have one native damage reading for the whole boom.
            -- Import it as a resource ceiling on first load, without counting operating wear twice.
            local nativeCondition = 1 - sanitizeNumber(vehicle:getDamageAmount(), 0, 0, 1)
            for _, state in pairs(spec.components) do
                state.resource = math.min(state.resource, nativeCondition)
            end
        end
    else
        spec.components = reconcileApplicableState(vehicle, spec.components)
    end
    if vehicle.isServer then
        pruneOrphanedComponentFailures(vehicle)
        if spec._hasLoadedComponentState == true and spec.componentStateVersion < M.STATE_VERSION
            and ADS_Warranty ~= nil and ADS_Warranty.migratePartDiscoveries ~= nil then
            ADS_Warranty.migratePartDiscoveries(vehicle)
        end
    end
    spec.componentStateVersion = M.STATE_VERSION
    M.recalculateSystemResources(vehicle)
end

--- Construction changed at runtime (ADS_VehicleSetup) on the server: installed
--- parts that still apply keep their state, new parts start at the machine's
--- current condition (as for a savegame from before they existed), parts that
--- no longer apply leave with their failures. Returns whether anything changed.
function M.reconcileInstalledComponents(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec == nil or not vehicle.isServer or type(spec.components) ~= "table" then
        return false
    end
    local before = computeStateHash(vehicle)
    spec.components = reconcileApplicableState(vehicle, spec.components)
    pruneOrphanedComponentFailures(vehicle)
    M.recalculateSystemResources(vehicle)
    local changed = computeStateHash(vehicle) ~= before
    if changed then
        invalidateSerializedStreamCache(spec)
    end
    return changed
end

function M.registerSavegameSchema(schema, baseKey)
    schema:register(XMLValueType.INT, baseKey .. "#componentStateVersion", "Component state version")
    schema:register(XMLValueType.STRING, baseKey .. "#componentsState", "Installed component state snapshot")
    schema:register(XMLValueType.FLOAT, baseKey .. "#componentSimulationTime", "Component simulation time in hours")
end

function M.saveState(vehicle, xmlFile, key)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return
    end
    xmlFile:setValue(key .. "#componentStateVersion", M.STATE_VERSION)
    xmlFile:setValue(key .. "#componentsState", serializeState(spec.components, spec.tyres))
    xmlFile:setValue(key .. "#componentSimulationTime", math.max(tonumber(spec.componentSimulationTime) or 0, 0))
end

function M.loadState(vehicle, xmlFile, key)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return
    end
    invalidateSerializedStreamCache(spec)

    local loadedVersion = sanitizeNumber(
        xmlFile:getValue(key .. "#componentStateVersion", 0),
        0,
        0
    )
    local serializedState = (loadedVersion >= 2 and loadedVersion <= M.STATE_VERSION)
        and xmlFile:getValue(key .. "#componentsState", "")
        or ""
    local loadedState = deserializeState(serializedState, loadedVersion, spec.tyres)
    spec.components = reconcileApplicableState(vehicle, loadedState)
    spec._hasLoadedComponentState = serializedState ~= "" and next(loadedState) ~= nil
    spec.componentSimulationTime = sanitizeNumber(
        xmlFile:getValue(key .. "#componentSimulationTime", 0),
        0,
        0
    )
    spec.componentStateVersion = sanitizeNumber(
        loadedVersion,
        0,
        0,
        M.STATE_VERSION
    )
    M.recalculateSystemResources(vehicle)
end

-- ==========================================================
--                    COMPONENT SIMULATION
-- ==========================================================

function M.calculateEfficiency(definition, resource, vehicle)
    if definition == nil then
        return 1.0
    end

    resource = sanitizeNumber(resource, 1.0, 0.0, 1.0)
    local firstEffectProgress = nil
    for _, effectDefinition in ipairs(definition.wearEffects or {}) do
        local isApplicable = ADS_VehiclePerformance == nil
            or ADS_VehiclePerformance.isEntryApplicable == nil
            or ADS_VehiclePerformance.isEntryApplicable(vehicle, effectDefinition)
        if isApplicable then
            local startProgress = math.max(
                sanitizeNumber(effectDefinition.startProgress, 0.0, 0.0, 1.0),
                sanitizeNumber(effectDefinition.activationProgress, 0.0, 0.0, 1.0)
            )
            firstEffectProgress = firstEffectProgress == nil
                and startProgress
                or math.min(firstEffectProgress, startProgress)
        end
    end

    if firstEffectProgress == nil then
        return 1.0
    end

    local firstEffectResource = 1.0 - firstEffectProgress
    if firstEffectResource <= 0.000001 then
        return resource <= 0.000001 and 0.0 or 1.0
    end
    return math.clamp(resource / firstEffectResource, 0.0, 1.0)
end

-- Random wear/stress failures must stay separate from condition-triggered
-- failures: the latter are owned by the component for repair purposes but are
-- only added by their own event or runtime state.
-- The tester also needs already active modes to edit their progress.
function M.getStressFailureModes(vehicle, definition, includeActive)
    local result = {}
    local registry = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.ConditionRegistry or nil
    if registry == nil then
        return result
    end

    for _, failureMode in ipairs(definition.failureModes or {}) do
        local breakdownDefinition = registry[failureMode]
        local isRandomlyTriggerable = ADS_VehiclePerformance.isFailureRandomlyTriggerable == nil
            or ADS_VehiclePerformance.isFailureRandomlyTriggerable(breakdownDefinition)
        local isApplicable = breakdownDefinition ~= nil
            and breakdownDefinition.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT
            and isRandomlyTriggerable
            and M.hasComponent(vehicle, definition.id)
        if isApplicable and (includeActive or vehicle.hasBreakdown == nil or not vehicle:hasBreakdown(failureMode)) then
            table.insert(result, failureMode)
        end
    end
    return result
end

-- Stress failures start at zero. Exhausted parts start at maximum progress.
local function triggerComponentFailure(vehicle, definition, initialProgress)
    local failureModes = M.getStressFailureModes(vehicle, definition)
    if #failureModes == 0 or vehicle.addBreakdown == nil then
        return false, nil
    end

    local failureMode = failureModes[math.random(1, #failureModes)]
    local wasAdded = vehicle:addBreakdown(failureMode, {
        breakdownProgress = initialProgress or 0.0,
        isVisible = true,
        componentId = definition.id
    }) == true
    return wasAdded, wasAdded and failureMode or nil
end

--- Each independent check can add one distinct developing auxiliary fault.
--- Mission handovers and young machines are protected; condition-triggered/
--- immobilizing failures are never sampled by this path.
function M.generateHistoryFailure(vehicle, history)
    history.failures = {}
    local config = ADS_Config.VEHICLE_INITIALIZATION
    if not vehicle.isServer or vehicle.addBreakdown == nil or history.allowFailures == false
        or history.operatingHours < history.lifespan * config.FAILURE_MIN_LIFESPAN_SHARE then return 0 end

    local addedModes = {}
    for attempt = 1, config.MAX_INITIAL_FAILURES do
        if history.random() < history.pattern.FAILURE_CHANCE then
            local candidates = {}
            for _, id in ipairs(config.FAILURE_COMPONENTS) do
                local definition = M.getComponentDefinition(id)
                local state = M.getComponentState(vehicle, id)
                if definition ~= nil and state ~= nil and state.resource <= config.FAILURE_RESOURCE_MAX then
                    local modes = {}
                    for _, mode in ipairs(M.getStressFailureModes(vehicle, definition)) do
                        if not addedModes[mode] then modes[#modes + 1] = mode end
                    end
                    if #modes > 0 then candidates[#candidates + 1] = {id = id, modes = modes} end
                end
            end
            if #candidates > 0 then
                local entry = candidates[math.floor(history.random() * #candidates) + 1]
                local mode = entry.modes[math.floor(history.random() * #entry.modes) + 1]
                if vehicle:addBreakdown(mode, {componentId = entry.id, isVisible = true,
                        breakdownProgress = history.range(config.FAILURE_PROGRESS)}) == true then
                    local state = M.getComponentState(vehicle, entry.id)
                    state.stress = state.resource
                    addedModes[mode] = true
                    history.failures[#history.failures + 1] = mode
                end
            end
        end
    end
    if #history.failures > 0 then M.raiseDirty(vehicle) end
    return #history.failures
end

local function componentHasFailureMode(definition, failureMode)
    for _, configuredFailureMode in ipairs(definition.failureModes or {}) do
        if configuredFailureMode == failureMode then
            return true
        end
    end
    return false
end

local function getComponentFailures(vehicle, definition)
    local spec = getComponentSpec(vehicle)
    if spec == nil or ADS_VehiclePerformance == nil then
        return EMPTY_FAILURES
    end
    local activeBreakdowns = spec.activeBreakdowns
    if activeBreakdowns == nil or next(activeBreakdowns) == nil then
        return EMPTY_FAILURES
    end
    -- Most components have no matching failure even when another part has failed.
    local failures
    for failureMode, breakdown in pairs(activeBreakdowns) do
        if type(breakdown) == "table" then
            local componentId = breakdown.componentId
            if (componentId == nil or componentId == "")
                and componentHasFailureMode(definition, failureMode) then
                breakdown.componentId = definition.id
                componentId = definition.id
            end

            if componentId == definition.id then
                local breakdownDefinition = ADS_VehiclePerformance.ConditionRegistry[failureMode]
                if breakdownDefinition ~= nil
                    and breakdownDefinition.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
                    failures = failures or {}
                    failures[#failures + 1] = {
                        id = failureMode,
                        state = breakdown,
                        definition = breakdownDefinition
                    }
                end
            end
        end
    end
    if failures == nil then return EMPTY_FAILURES end
    if #failures > 1 then
        table.sort(failures, function(a, b)
            return tostring(a.id) < tostring(b.id)
        end)
    end
    return failures
end

local function invalidateResolvedEffects(vehicle)
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    end
end

local function getBreakdownProgressChangeFlags(vehicle, breakdownId, oldProgress, newProgress)
    local definition = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.ConditionRegistry ~= nil
        and ADS_VehiclePerformance.ConditionRegistry[breakdownId]
        or nil
    if definition == nil then
        return oldProgress ~= newProgress, oldProgress ~= newProgress
    end

    return ADS_VehiclePerformance.didResolvedEffectBucketChange(
        vehicle,
        definition,
        oldProgress,
        newProgress
    ), ADS_VehiclePerformance.didCrossEffectThreshold(
        definition,
        oldProgress,
        newProgress
    )
end

local function forceMaximumComponentFailure(vehicle, definition, componentFailures)
    if #componentFailures == 0 then
        -- addBreakdown already synchronizes the initial progress.
        return triggerComponentFailure(vehicle, definition, 1.0)
    end

    local changed = false
    for _, failure in ipairs(componentFailures) do
        if failure.state.breakdownProgress ~= 1.0 then
            failure.state.breakdownProgress = 1.0
            changed = true
        end
    end
    if changed then
        -- Even the final fraction inside a rounded network bucket matters.
        ADS_VehiclePerformance.raiseDirty(vehicle)
    end
    return changed, componentFailures[1].id
end

-- The lubrication deficit factor a component wears from names the oil that
-- lubricates it.
local LUBRICATION_FACTOR_OILS = {
    engineLubricationDeficit = "motorOil",
    transmissionLubricationStress = "transmissionHydraulicOil",
    finalDriveLubricationStress = "transmissionHydraulicOil",
    hydraulicLubricationDeficit = "transmissionHydraulicOil",
    hydraulicCavitation = "transmissionHydraulicOil",
    hydraulicDryRun = "transmissionHydraulicOil"
}

-- Factors of the work hydraulics: beside a separate hydraulic oil these
-- components are lubricated by it instead of the UTTO.
local HYDRAULIC_LUBRICATION_FACTORS = {hydraulicLubricationDeficit = true, hydraulicCavitation = true,
    hydraulicDryRun = true}

local function getLubricatingOilKey(vehicle, definition)
    local wearFactors = definition.wearFactors
    if wearFactors == nil then
        return nil
    end
    for factorId, oilKey in pairs(LUBRICATION_FACTOR_OILS) do
        if wearFactors[factorId] ~= nil then
            if HYDRAULIC_LUBRICATION_FACTORS[factorId] and ADS_Consumables ~= nil
                and ADS_Consumables.getHydraulicOilKey ~= nil then
                return (ADS_Consumables.getHydraulicOilKey(vehicle))
            end
            return oilKey
        end
    end
    return nil
end

-- Keep the total and its attribution on one accumulation path. This also
-- counts load beyond the live stress ceiling and while a failure is active.
local function addOperationalStress(state, factorId, stress, maintenanceFactors)
    stress = sanitizeNumber(stress, 0, 0)
    if stress <= 0 then return 0 end
    local aliases = ADS_Factors ~= nil and ADS_Factors.FACTOR_ALIASES or {}
    factorId = aliases[factorId] or factorId
    state.stressHistory[factorId] = (state.stressHistory[factorId] or 0) + stress
    state.totalStress = state.totalStress + stress
    local share = maintenanceFactors and maintenanceFactors[factorId]
    if share then
        state.maintenanceStress = state.maintenanceStress + (share == true and stress or stress * share)
    end
    local operation = maintenanceFactors and maintenanceFactors.operation and maintenanceFactors.operation[factorId]
    if operation and share ~= true then
        local rule = ADS_Config.MAINTENANCE.CONDITION_MONITOR.OPERATION_WARNINGS[operation.reason]
        if state.id ~= rule.SOURCE_COMPONENT then
            local fraction = math.min(operation.share, 1 - (share or 0))
            if fraction > 0 then
                state.operationStressBaseline = state.operationStressBaseline or 0
                state.operationStress = (state.operationStress or 0) + stress * fraction
                state.operationReason = operation.reason
            end
        end
    end
    return stress
end

local function getFactorRate(vehicle, factorId, multiplier, definition)
    if factorId == "implementChainGreaseDeficit" and definition.assemblyId == "headerMechanisms" then
        local header = getHeaderCapabilities(vehicle)
        if header == nil or (definition.id == "headerDrive") ~= header.chainDrive then return 0 end
    end
    if factorId == "implementWorkOverspeed" and definition.id == "implementFrame"
        and getHeaderCapabilities(vehicle) ~= nil then return 0 end

    local intensity = ADS_Factors ~= nil and ADS_Factors.get ~= nil and ADS_Factors.get(vehicle, factorId, definition.assemblyId) or 0
    return math.max(tonumber(intensity) or 0, 0) * math.max(tonumber(multiplier) or 0, 0)
end

local function updateComponent(vehicle, definition, state, dtHours, simulationTime, isUnderService, options, maintenanceFactors, collectDebug)
    local spec, domain = getComponentSpec(vehicle)
    local usePerformance = ADS_VehiclePerformance ~= nil
    -- Old saves and external failures may not have passed the addition hook.
    -- Capture before this step generates any post-failure stress.
    local componentFailures = getComponentFailures(vehicle, definition)
    if state.failureTotalStress == nil and #componentFailures > 0 then
        M.recordMaintenanceFailure(vehicle, definition.id)
    end
    local reliabilityDivider = math.max(
        tonumber(spec ~= nil and spec.reliability) or 1.0,
        0.001
    )
    local nominalLife = math.max(tonumber(definition.nominalLife) or 1.0, 0.000001)
    local defaultLifespan, vehicleLifespan, lifespanStressScale = getLifespanConfig()
    local referenceWearPerHour = 1.0 / defaultLifespan
    local tierConfig = getPartTierConfig(state.partType)
    local wearRateMultiplier = math.max(tonumber(tierConfig.WEAR_RATE_MULTIPLIER) or 1.0, 0.0)
    local stressRateMultiplier = math.max(tonumber(tierConfig.STRESS_MULTIPLIER) or 1.0, 0.0)
    if state.defect == true then
        local defectConfig = ADS_Config.COMPONENTS.DEFECT or {}
        wearRateMultiplier = wearRateMultiplier
            * math.max(tonumber(defectConfig.WEAR_RATE_MULTIPLIER) or 1.0, 0.0)
        stressRateMultiplier = stressRateMultiplier
            * math.max(tonumber(defectConfig.STRESS_MULTIPLIER) or 1.0, 0.0)
    end
    -- One per-component multiplier scales every wear source of this component.
    -- Active-failure progression is a separate mechanism and stays untouched.
    local wearRateScale = 1.0
    if usePerformance
        and ADS_VehiclePerformance.resolveEffectForComponent ~= nil then
        wearRateScale = tonumber(ADS_VehiclePerformance.resolveEffectForComponent(
            vehicle,
            "COMPONENT_WEAR_RATE_MODIFIER",
            definition.id
        )) or 1.0
        if wearRateScale ~= wearRateScale then
            wearRateScale = 1.0
        end
    end
    local baseWearPerHour = referenceWearPerHour * lifespanStressScale * wearRateMultiplier
    local factorStressGlobalMultiplier = math.max(
        tonumber(ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER) or 1.0,
        0
    )
    local stressRateScale = lifespanStressScale * stressRateMultiplier
        * factorStressGlobalMultiplier / reliabilityDivider * wearRateScale
    local factorStressScale = referenceWearPerHour / nominalLife * dtHours
        * math.max(tonumber(definition.stressMultiplier) or 20.0, 0) * stressRateScale
    local isEventBased = definition.wearBehavior == M.WEAR_BEHAVIORS.EVENT
    local inactive = options ~= nil and options.inactive == true
    local eventCount = isEventBased and not isUnderService and not inactive
        and ADS_Factors ~= nil and ADS_Factors.getEventCount ~= nil
        and ADS_Factors.getEventCount(vehicle, definition.wearEvent)
        or 0
    local isActive = false
    local isIdle = false
    local isUnderRoof = spec ~= nil and spec.isUnderRoof == true
    if options ~= nil and options.isUnderRoof ~= nil then
        isUnderRoof = options.isUnderRoof == true
    end
    local isPassive = inactive and not isUnderService
        and ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED == true and not isUnderRoof

    if not isUnderService and not inactive then
        if isEventBased then
            -- Discrete events cover single engagements, while the activity rule
            -- keeps time-based factors running during the actual engagement,
            -- such as starter wear while the engine is being cranked.
            if eventCount > 0 or M.isComponentActive(vehicle, definition) then
                isActive = true
            elseif ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED == true
                and not isUnderRoof then
                isPassive = true
            end
        else
            isActive = M.isComponentActive(vehicle, definition)
            isIdle = not isActive and M.isComponentIdle(vehicle, definition)
            isPassive = not isActive
                and not isIdle
                and ADS_Config.COMPONENTS.PASSIVE_WEAR_ENABLED == true
                and not isUnderRoof
        end
    end
    local factorWearRate = 0.0
    local stressOnlyFactorRate = 0.0
    local factorStressToAdd = 0.0
    local dominantFactorId = nil
    local dominantFactorRate = 0.0
    local idleAllowedFactors = (not isActive and isIdle and definition.applyFactorsInIdle ~= true)
        and definition.idleWearFactors or nil
    local useOperatingFactors = isActive
        or (isIdle and (definition.applyFactorsInIdle == true or idleAllowedFactors ~= nil))
    if useOperatingFactors then
        -- Components lubricated by an oil take the protection of its film:
        -- the tier and the age of the oil scale their load, heat and cold
        -- factors (ADS_Consumables.getOilStressProfile).
        local oilStressScales, oilStressAging = nil, 1.0
        local oilVehicle = domain == "motorized" and vehicle or (options ~= nil and options.oilSourceVehicle or nil)
        local lubricatingOilKey = oilVehicle ~= nil and getLubricatingOilKey(oilVehicle, definition) or nil
        if lubricatingOilKey ~= nil
            and ADS_Consumables ~= nil
            and ADS_Consumables.getOilStressProfile ~= nil then
            oilStressScales, oilStressAging = ADS_Consumables.getOilStressProfile(oilVehicle, lubricatingOilKey)
        end
        for factorId, multiplier in pairs(definition.wearFactors or {}) do
            if idleAllowedFactors == nil or idleAllowedFactors[factorId] == true then
                if factorId == "implementBearingGreaseDeficit" and domain == "motorized"
                    and definition.assemblyId == "mowerMechanisms" then
                    factorId = "workUnitLubricationDeficit"
                end
                local factorRate = getFactorRate(vehicle, factorId, multiplier, definition)
                local oilStressScale = oilStressScales ~= nil and tonumber(oilStressScales[factorId]) or nil
                if oilStressScale ~= nil then
                    factorRate = factorRate * math.max(oilStressScale, 0) * oilStressAging
                end
                if definition.stressOnlyFactors ~= nil and definition.stressOnlyFactors[factorId] == true then
                    stressOnlyFactorRate = stressOnlyFactorRate + factorRate
                else
                    factorWearRate = factorWearRate + factorRate
                end
                factorStressToAdd = factorStressToAdd
                    + addOperationalStress(state, factorId, factorRate * factorStressScale, maintenanceFactors)
                if collectDebug and factorRate > dominantFactorRate then
                    dominantFactorRate = factorRate
                    dominantFactorId = factorId
                end
            end
        end
    end

    local baseActivityRate = 0.0
    if not isUnderService then
        if not isEventBased and isActive then
            baseActivityRate = 1.0
            if definition.assemblyId == "mowerMechanisms" and definition.id ~= "mowerSuspension" then
                -- Retain rotation wear even where only a sliver of crop is entering.
                local load = definition.id == "mowerMerger" and spec.mowerMergerLoad or spec.mowerLoad
                baseActivityRate = definition.idleWear + (1 - definition.idleWear) * load
            end
        elseif not isEventBased and isIdle then
            local cylinderCaps = definition.id == "implementHydraulicCylinders" and getImplementCapabilities(vehicle)
            if not (cylinderCaps and (cylinderCaps.header or cylinderCaps.mower)) then
                baseActivityRate = math.max(tonumber(definition.idleWear) or 0.0, 0.0)
            end
        elseif isPassive then
            baseActivityRate = math.max(tonumber(definition.passiveWear) or 0.05, 0.0)
        end
    end

    baseActivityRate = baseActivityRate * (definition.baseWearMultiplier or 1.0)

    -- Active failures progress at full speed while the component is engaged and
    -- at the component's idle wear fraction while the vehicle idles. Passive or
    -- serviced components must not progress an active failure at all.
    local breakdownActivityRate = 0.0
    if isActive then
        breakdownActivityRate = 1.0
    elseif isIdle then
        breakdownActivityRate = math.max(tonumber(definition.idleWear) or 0.0, 0.0)
    end

    local previousStress = collectDebug and math.clamp(tonumber(state.stress) or 0, 0, 1)
    local rawWearPerHourScale = baseWearPerHour / nominalLife
    local referenceEvents = math.max(tonumber(definition.referenceEvents) or 1, 1)
    local rawBaseEventResourceLoss = eventCount / referenceEvents * lifespanStressScale / nominalLife * wearRateMultiplier
    local rawResourceLossPerHour = (baseActivityRate + factorWearRate) * rawWearPerHourScale
        + rawBaseEventResourceLoss / math.max(dtHours, 0.0000001)
    local resourceLossPerHour = rawResourceLossPerHour / reliabilityDivider * wearRateScale
    local resourceLoss = resourceLossPerHour * dtHours
    -- Event impacts supplement time wear without converting the component to
    -- an event-only lifecycle. Each component consumes a frame impact once.
    local eventResourceLoss, eventStressToAdd = 0, 0
    if ADS_Factors ~= nil and ADS_Factors.consumeEventImpact ~= nil then
        for eventId, impact in pairs(definition.eventWearFactors or {}) do
            local intensity = ADS_Factors.consumeEventImpact(vehicle, eventId, definition.id)
            if not isUnderService then
                eventResourceLoss = eventResourceLoss + intensity
                    * sanitizeNumber(impact.resourceLoss, 0, 0)
                    * lifespanStressScale * wearRateMultiplier / reliabilityDivider * wearRateScale
                eventStressToAdd = eventStressToAdd + addOperationalStress(state, eventId,
                    intensity * sanitizeNumber(impact.stress, 0, 0) * stressRateScale)
            end
        end
    end
    resourceLoss = resourceLoss + eventResourceLoss
    local previousResource = sanitizeNumber(state.resource, 1.0, 0.0, 1.0)
    state.resource = math.clamp(previousResource - resourceLoss, 0, 1)

    -- The remaining resource is the stress ceiling, including below the
    -- effective floor used only for diagnostic stress ratios.
    local effectiveResource = state.resource
    local breakdownStressToAdd = 0.0
    local hasFailure = #componentFailures > 0
    local stressToAdd = hasFailure and 0.0 or (factorStressToAdd + eventStressToAdd)
    if hasFailure then
        state.stress = effectiveResource
    elseif stressToAdd > 0 then
        state.stress = math.clamp(
            (tonumber(state.stress) or 0) + stressToAdd,
            0,
            effectiveResource
        )
        state.lastStressTime = simulationTime
    elseif state.stress < effectiveResource then
        -- A reached ceiling must trigger before recovery can hide it, even
        -- when the component is inactive or its state came from a savegame.
        local defaultRecoveryDelay = (tonumber(ADS_Config.COMPONENTS.STRESS_RECOVERY_DELAY_SECONDS) or 5.0) / 3600.0
        local recoveryDelay = math.max(tonumber(definition.stressRecoveryDelay) or defaultRecoveryDelay, 0)
        if simulationTime - (tonumber(state.lastStressTime) or 0) >= recoveryDelay then
            local baseRecoveryRate = tonumber(ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE) or 0.0
            local recoveryRate = baseRecoveryRate / vehicleLifespan
            local recoveryHours = dtHours
            if inactive then
                -- A coarse parked step must not recover the part of its time
                -- that still falls inside the recovery delay.
                recoveryHours = math.min(dtHours,
                    math.max(simulationTime - (tonumber(state.lastStressTime) or 0) - recoveryDelay, 0))
            end
            state.stress = math.max((tonumber(state.stress) or 0) - recoveryRate * recoveryHours, 0)
        end
    end

    local breakdownEffectsChanged = false
    local breakdownLifecycleChanged = false
    local breakdownNeedsSync = false
    local breakdownProgressRatePerHour = 0.0
    -- Let the terminal path see the original progress before rounding to 100%.
    local canTriggerFailure = usePerformance and #(definition.failureModes or {}) > 0
    local progressFailure = hasFailure and not isUnderService and (state.resource > 0 or not canTriggerFailure)
    -- Failures degrade faster in worn components: progression scales with
    -- 100% / condition, capped by BREAKDOWN_CONDITION_RATE_MULTIPLIER_MAX.
    local breakdownConditionRateMultiplier = (progressFailure or collectDebug) and math.min(
        math.max(
            tonumber(ADS_Config.BREAKDOWNS.BREAKDOWN_CONDITION_RATE_MULTIPLIER_MAX) or 5.0,
            1.0
        ),
        1.0 / math.max(sanitizeNumber(state.resource, 1.0, 0.0, 1.0), 0.0001)
    )
    if progressFailure then
        local breakdownFactorRate = factorWearRate
        if useOperatingFactors and definition.breakdownAccelerationFactors ~= nil then
            breakdownFactorRate = 0.0
            for factorId, multiplier in pairs(definition.breakdownAccelerationFactors) do
                breakdownFactorRate = breakdownFactorRate + getFactorRate(vehicle, factorId, multiplier, definition)
            end
        end
        local factorAcceleration = 1.0 + breakdownFactorRate * factorStressGlobalMultiplier
        local progressionDivisor = math.max(
            tonumber(ADS_Config.COMPONENTS.BREAKDOWN_PROGRESSION_DIVISOR) or 20.0,
            0.000001
        )
        local crossedThreshold = false
        local resolvedEffectBucketChanged = false
        local eventProgressGain = 0
        if definition.breakdownProgressPerEvent ~= nil then
            -- A glow element deteriorates again when heated or exposed to
            -- poor injector spray while running.
            breakdownActivityRate = math.min(stressOnlyFactorRate, 1)
            eventProgressGain = eventCount * definition.breakdownProgressPerEvent * lifespanStressScale
        end
        -- Transport adds damage of its own instead of scaling the low idle rate.
        local breakdownTransportRate = 0.0
        for factorId, multiplier in pairs(definition.breakdownTransportFactors or {}) do
            breakdownTransportRate = breakdownTransportRate + getFactorRate(vehicle, factorId, multiplier, definition)
        end
        breakdownProgressRatePerHour = (breakdownActivityRate * factorAcceleration
                + breakdownTransportRate * factorStressGlobalMultiplier)
            * (progressionDivisor / vehicleLifespan) / reliabilityDivider
            * breakdownConditionRateMultiplier
        for _, failure in ipairs(componentFailures) do
            local progressMultiplier = math.max(
                tonumber(failure.definition.progressMultiplier) or 1.0,
                0
            )
            local progressGain = (breakdownProgressRatePerHour * dtHours
                + eventProgressGain * breakdownConditionRateMultiplier / reliabilityDivider) * progressMultiplier
            local previousProgress = math.clamp(
                tonumber(failure.state.breakdownProgress) or 0.0,
                0.0,
                1.0
            )
            local currentProgress = math.clamp(
                previousProgress + math.max(progressGain, 0),
                0.0,
                1.0
            )
            failure.state.breakdownProgress = currentProgress
            if ADS_VehiclePerformance.didCrossEffectThreshold ~= nil
                and ADS_VehiclePerformance.didCrossEffectThreshold(
                    failure.definition,
                    previousProgress,
                    currentProgress
                ) then
                crossedThreshold = true
            end
            if ADS_VehiclePerformance.didResolvedEffectBucketChange ~= nil then
                local changed, discrete = ADS_VehiclePerformance.didResolvedEffectBucketChange(
                    vehicle,
                    failure.definition,
                    previousProgress,
                    currentProgress
                )
                resolvedEffectBucketChanged = resolvedEffectBucketChanged or changed == true
                breakdownNeedsSync = breakdownNeedsSync or (changed == true and discrete ~= false)
            end
        end
        breakdownEffectsChanged = crossedThreshold or resolvedEffectBucketChanged
        breakdownLifecycleChanged = crossedThreshold
        breakdownNeedsSync = breakdownNeedsSync or crossedThreshold
    end

    local failureTriggered = false
    local failureProgressed = false
    local affectedFailureId = nil
    if canTriggerFailure then
        if state.resource <= 0 then
            failureProgressed, affectedFailureId = forceMaximumComponentFailure(vehicle, definition, componentFailures)
            breakdownEffectsChanged = failureProgressed
            breakdownLifecycleChanged = failureProgressed
        elseif state.stress >= effectiveResource and not hasFailure then
            state.stress = effectiveResource
            failureTriggered, affectedFailureId = triggerComponentFailure(vehicle, definition)
            breakdownEffectsChanged = breakdownEffectsChanged or failureTriggered
            breakdownLifecycleChanged = breakdownLifecycleChanged or failureTriggered
        end
    end

    local wearEffectsChanged = false
    local wearNeedsSync = false
    local wearLifecycleChanged = false
    -- Failure progress and sync history are independent of this step's wear.
    if usePerformance and previousResource ~= state.resource and #definition.wearEffects > 0 then
        local previousWearProgress = 1.0 - previousResource
        local currentWearProgress = 1.0 - state.resource
        if ADS_VehiclePerformance.didResolvedEffectBucketChange ~= nil then
            local discrete
            wearEffectsChanged, discrete = ADS_VehiclePerformance.didResolvedEffectBucketChange(
                vehicle,
                definition,
                previousWearProgress,
                currentWearProgress
            )
            wearNeedsSync = wearEffectsChanged and discrete ~= false
        end
        if ADS_VehiclePerformance.didCrossEffectThreshold ~= nil then
            wearLifecycleChanged = ADS_VehiclePerformance.didCrossEffectThreshold(
                definition,
                previousWearProgress,
                currentWearProgress
            )
        end
    end

    local resolvedEffectsChanged = breakdownEffectsChanged or wearEffectsChanged
    local lifecycleChanged = breakdownLifecycleChanged or wearLifecycleChanged
    -- A header or mower failure can progress every tick without changing
    -- any component threshold. New failures and exhausted parts still carry
    -- component history or a terminal resource, and wear depends on resource.
    -- Continuous strength changes every step too: SYNC_RESOURCE_EPSILON and the
    -- breakdown progress packet already keep it accurate on clients.
    local forceComponentSync = wearNeedsSync or wearLifecycleChanged or failureTriggered or failureProgressed
        or (breakdownNeedsSync and getHeaderCapabilities(vehicle) == nil and getMowerCapabilities(vehicle) == nil)
    if not collectDebug then
        return nil, resolvedEffectsChanged, lifecycleChanged, forceComponentSync
    end

    local baseEventResourceLoss = rawBaseEventResourceLoss / reliabilityDivider
    local baseResourceLossPerHour = baseActivityRate * rawWearPerHourScale / reliabilityDivider
        + baseEventResourceLoss / math.max(dtHours, 0.0000001)
    local resourceLossRateRatio = baseResourceLossPerHour > 0.000000001
        and resourceLossPerHour / baseResourceLossPerHour
        or (resourceLossPerHour > 0.000000001 and math.huge or 0.0)
    local rawFactorResourceLoss = factorWearRate * rawWearPerHourScale * dtHours
    local factorResourceLoss = rawFactorResourceLoss / reliabilityDivider * wearRateScale

    -- Display click damage separately from ongoing hourly stress rates.
    local appliedEventStress = not hasFailure
        and math.min(eventStressToAdd, math.max(state.stress - previousStress, 0)) or 0
    local stressDeltaPerHour = (state.stress - previousStress - appliedEventStress)
        / math.max(dtHours, 0.0000001)

    return {
        resourceLoss = resourceLoss,
        resourceLossPerHour = resourceLossPerHour,
        baseResourceLossPerHour = baseResourceLossPerHour,
        resourceLossRateRatio = resourceLossRateRatio,
        reliabilityDivider = reliabilityDivider,
        vehicleLifespan = vehicleLifespan,
        lifespanStressScale = lifespanStressScale,
        factorResourceLoss = factorResourceLoss,
        factorStressToAdd = factorStressToAdd,
        eventResourceLoss = eventResourceLoss,
        eventStressToAdd = appliedEventStress,
        stressDeltaPerHour = stressDeltaPerHour,
        factorStressGlobalMultiplier = factorStressGlobalMultiplier,
        breakdownStressToAdd = breakdownStressToAdd,
        effectiveResource = effectiveResource,
        baseActivityRate = baseActivityRate,
        breakdownActivityRate = breakdownActivityRate,
        breakdownProgressRatePerHour = breakdownProgressRatePerHour,
        isActive = isActive,
        isIdle = isIdle,
        isPassive = isPassive,
        factorWearRate = factorWearRate,
        wearBehavior = definition.wearBehavior,
        eventCount = eventCount,
        dominantFactorId = dominantFactorId,
        dominantFactorRate = dominantFactorRate,
        failureTriggered = failureTriggered,
        failureProgressed = failureProgressed,
        breakdownConditionRateMultiplier = breakdownConditionRateMultiplier,
        affectedFailureId = affectedFailureId,
        resolvedEffectsChanged = resolvedEffectsChanged,
        lifecycleChanged = lifecycleChanged,
        wearEffectsChanged = wearEffectsChanged,
        wearLifecycleChanged = wearLifecycleChanged
    }, resolvedEffectsChanged, lifecycleChanged, forceComponentSync
end

function M.update(vehicle, dt, options)
    local spec, domain = getComponentSpec(vehicle)
    if spec == nil or not vehicle.isServer then return false end
    local frontLoader = isTractorFrontLoader(vehicle)
    if (frontLoader and spec.isExcludedByPlayer) or (not frontLoader and isVehicleExcluded(vehicle, domain)) then
        return false
    end

    local dtHours = math.max(tonumber(dt) or 0, 0) / (60 * 60 * 1000)
    if dtHours <= 0 then
        return false
    end

    invalidateSerializedStreamCache(spec)
    spec.componentSimulationTime = math.max(tonumber(spec.componentSimulationTime) or 0, 0) + dtHours
    local collectDebug = shouldCollectDebugData()
    spec.componentDebug = collectDebug and {} or nil
    local inactive = options ~= nil and options.inactive == true
    local isUnderService = not inactive
        and vehicle.isUnderService ~= nil and vehicle:isUnderService() == true
    if getMowerCapabilities(vehicle) then
        if inactive then
            spec.mowerDriveActive, spec.mowerLoad, spec.mowerMergerActive, spec.mowerMergerLoad = false, 0, false, 0
        else
            spec.mowerDriveActive, spec.mowerLoad, spec.mowerMergerActive, spec.mowerMergerLoad = ADS_Mowers.getActivity(vehicle)
        end
    end
    local sheltered = inactive and domain == "motorized" and not collectDebug
        and options.isUnderRoof == true and spec.isUnderRoof == true
        and (tonumber(ADS_Config.COMPONENTS.STRESS_RECOVERY_RATE) or 0) >= 0

    local resolvedEffectsChanged = false
    local lifecycleChanged = false
    local forceComponentSync = false
    local usePerformance = ADS_VehiclePerformance ~= nil
    local oilSource = options ~= nil and options.oilSourceVehicle or nil
    -- Parked motorized steps cannot apply operating factors, even during a late wake-up.
    local maintenanceFactors = not isUnderService and not (inactive and domain == "motorized")
        and ADS_Consumables ~= nil
        and ADS_Consumables.getMaintenanceStressFactors ~= nil
        and (domain == "motorized"
            or ((getHeaderCapabilities(vehicle) or getMowerCapabilities(vehicle)) and not inactive)
            or (oilSource ~= nil and ADS_Consumables.isLoaderEquipmentActive(vehicle)))
        and ADS_Consumables.getMaintenanceStressFactors(vehicle, oilSource) or nil
    if usePerformance and ADS_VehiclePerformance.beginEffectUpdateBatch ~= nil then
        ADS_VehiclePerformance.beginEffectUpdateBatch(vehicle)
    end
    for componentId, state in pairs(spec.components or {}) do
        local definition = M.COMPONENTS_BY_ID[componentId]
        if definition ~= nil then
            state = normalizeComponentState(componentId, state)
            spec.components[componentId] = state
            -- Unlike operating factors, frame impacts can be consumed even on a
            -- passive step. An earlier component may also have just failed.
            local unchanged = sheltered and state.stress == 0 and state.resource > 0
                and not state.defect and definition.eventWearFactors == nil
                and spec.activeBreakdowns ~= nil and next(spec.activeBreakdowns) == nil
            if state.installed ~= false and not unchanged then
                local componentDebug, compResolvedChanged, compLifecycleChanged, compSync = updateComponent(
                    vehicle,
                    definition,
                    state,
                    dtHours,
                    spec.componentSimulationTime,
                    isUnderService,
                    options,
                    maintenanceFactors,
                    collectDebug
                )
                if collectDebug then
                    spec.componentDebug[componentId] = componentDebug
                end
                resolvedEffectsChanged = resolvedEffectsChanged or compResolvedChanged == true
                lifecycleChanged = lifecycleChanged or compLifecycleChanged == true
                forceComponentSync = forceComponentSync or compSync == true
            end
        end
    end
    if usePerformance and ADS_VehiclePerformance.endEffectUpdateBatch ~= nil then
        ADS_VehiclePerformance.endEffectUpdateBatch(vehicle, resolvedEffectsChanged, lifecycleChanged)
    end

    M.recalculateSystemResources(vehicle)
    if forceComponentSync then
        M.raiseDirty(vehicle)
    else
        M.markDirty(vehicle)
    end
    if usePerformance and ADS_VehiclePerformance.markDirty ~= nil then
        ADS_VehiclePerformance.markDirty(vehicle)
    end

    return true
end

-- ==========================================================
--                    NETWORK SYNCHRONIZATION
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec ~= nil then
        invalidateSerializedStreamCache(spec)
        spec._componentsDirtySince = nil
        spec._lastSyncComponents = captureComponentMapSnapshot(spec._lastSyncComponents, spec.components)
        spec._lastSyncTyres = captureTyresSnapshot(spec._lastSyncTyres, spec.tyres)
    end
end

function M.raiseDirty(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec ~= nil then
        invalidateSerializedStreamCache(spec)
    end
    if vehicle == nil or not vehicle.isServer or spec == nil
        or spec.adsDirtyFlag_components == nil then
        return false
    end
    spec.adsSyncRevision_components = (spec.adsSyncRevision_components or 0) + 1
    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_components)
    M.initializeSyncState(vehicle)
    return true
end

function M.markDirty(vehicle)
    local spec = getComponentSpec(vehicle)
    if vehicle == nil or not vehicle.isServer or spec == nil
        or spec.adsDirtyFlag_components == nil then
        return false
    end
    local componentsChanged, componentsMinor = hasComponentMapChanged(vehicle, spec._lastSyncComponents, spec.components)
    local tyresChanged, tyresMinor = hasTyresChanged(spec._lastSyncTyres, spec.tyres)
    if componentsChanged or tyresChanged then
        return M.raiseDirty(vehicle)
    end
    -- Even ignored drift must reach the next full packet of a joining client.
    invalidateSerializedStreamCache(spec)
    if componentsMinor or tyresMinor then
        local now = g_time
        if now ~= nil then
            spec._componentsDirtySince = spec._componentsDirtySince or now
            if (now - spec._componentsDirtySince) >= M.SYNC_MAX_STALE_MS then
                return M.raiseDirty(vehicle)
            end
        end
    else
        spec._componentsDirtySince = nil
    end
    return false
end

function M.writeStream(vehicle, streamId)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return
    end
    local now = g_time
    local serialized = nil
    if now ~= nil and spec._cachedSerializedComponents ~= nil
        and spec._cachedSerializedComponentsTime == now then
        serialized = spec._cachedSerializedComponents
    else
        serialized = serializeState(spec.components, spec.tyres)
        if now ~= nil then
            spec._cachedSerializedComponents = serialized
            spec._cachedSerializedComponentsTime = now
        end
    end
    streamWriteUInt8(streamId, M.STATE_VERSION)
    streamWriteString(streamId, serialized)
end

function M.readStream(vehicle, streamId)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return
    end
    invalidateSerializedStreamCache(spec)
    spec.componentStateVersion = streamReadUInt8(streamId)
    spec.components = deserializeState(streamReadString(streamId), spec.componentStateVersion, spec.tyres)
    spec._hasLoadedComponentState = true
    M.recalculateSystemResources(vehicle)
end

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return
    end
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_components or 0) ~= 0) then
        M.writeStream(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readStream(vehicle, streamId)
        local _, domain = getComponentSpec(vehicle)
        if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
            ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
        end
        if domain == "motorized" and vehicle.reconcileEffectLifecycle ~= nil then
            vehicle:reconcileEffectLifecycle()
        end
        return true
    end
    return false
end

-- ==========================================================
--                           GETTERS
-- ==========================================================

function M.getComponentDefinition(componentId, vehicle)
    if vehicle == nil then return M.COMPONENTS_BY_ID[componentId] end
    local spec = getComponentSpec(vehicle)
    local tyres = spec ~= nil and spec.tyres or nil
    return M.COMPONENTS_BY_ID[componentId] or (tyres ~= nil and tyres.byId[componentId] or nil)
end

-- Parts lists and boxes only carry the ID. Use the same artwork as the workshop.
function M.getComponentIconPath(componentId)
    local definition = M.getComponentDefinition(componentId)
    return definition and definition.icon or "images/icons/service/components/" .. componentId .. ".dds"
end

-- Nominal life excludes operating conditions, part quality and vehicle reliability.
-- Keep event-based parts in cycles rather than inferring hours from typical use.
function M.getComponentNominalLifeHours(componentId)
    local definition = M.getComponentDefinition(componentId)
    if definition == nil or definition.wearBehavior ~= M.WEAR_BEHAVIORS.TIME then
        return nil
    end
    local _, vehicleLifespan = getLifespanConfig()
    return vehicleLifespan * math.max(tonumber(definition.nominalLife) or 1.0, 0.000001)
end

function M.getComponentNominalLifeCycles(componentId)
    local definition = M.getComponentDefinition(componentId)
    if definition == nil or definition.wearBehavior ~= M.WEAR_BEHAVIORS.EVENT then
        return nil
    end
    local _, _, lifespanScale = getLifespanConfig()
    local referenceEvents = math.max(tonumber(definition.referenceEvents) or 1, 1)
    return referenceEvents * math.max(tonumber(definition.nominalLife) or 1.0, 0.000001) / lifespanScale
end

function M.getComponentState(vehicle, componentId)
    local spec = getComponentSpec(vehicle)
    local tyre = spec ~= nil and spec.tyres ~= nil and spec.tyres.byId[componentId] or nil
    if tyre ~= nil then return tyre.state end
    return spec ~= nil and spec.components ~= nil and spec.components[componentId] or nil
end

--- Read-only assessment since installation/proper repair. A claim uses the
--- frozen pre-failure values; an unknown old failure has no inferred misuse.
--- Leasing supplies an additional start baseline and includes operation after
--- a failure; the later of lease start and proper repair owns the period.
function M.getComponentMaintenanceAssessment(vehicle, componentId, forFailure, periodBaseline)
    local state = M.getComponentState(vehicle, componentId)
    local total, maintenance, share, defect, requiresRepair, operation, reason =
        evaluateMaintenanceStress(state, forFailure, periodBaseline)
    return {
        operationStress = operation,
        operationReason = reason,
        totalStress = total,
        maintenanceStress = maintenance,
        share = share,
        defect = defect,
        requiresRepair = requiresRepair
    }
end

--- Called when the first unresolved component failure is added, before any
--- subsequent operation. Several faults of one component need one recovery.
function M.recordMaintenanceFailure(vehicle, componentId, breakdownId, warning)
    local state = M.getComponentState(vehicle, componentId)
    local spec = getComponentSpec(vehicle)
    if vehicle == nil or not vehicle.isServer or state == nil or spec == nil then return end
    if state.failureTotalStress ~= nil then
        for _, failure in pairs(spec.activeBreakdowns or {}) do
            if type(failure) == "table" and failure.componentId == componentId then return end
        end
    end
    state = normalizeComponentState(componentId, state)
    local assessment = M.getComponentMaintenanceAssessment(vehicle, componentId)
    state.failureTotalStress = assessment.totalStress
    state.failureMaintenanceStress = assessment.maintenanceStress
    state.failureOperationStress = assessment.operationStress > 0 and assessment.operationStress or nil
    state.failureOperationReason = state.failureOperationStress and state.operationReason or nil
    state.failureOperationCritical = nil
    -- A direct seizure can precede enough cumulative stress for the normal
    -- threshold. The physical failure handler identifies its actual cause.
    local exposure = warning and spec.operationWarnings and spec.operationWarnings[warning]
    if exposure and exposure.active and exposure.wasCritical then
        local rule = ADS_Config.MAINTENANCE.CONDITION_MONITOR.OPERATION_WARNINGS[warning]
        if rule and rule.ENABLED and rule.CRITICAL_FAILURE == breakdownId and rule.CRITICAL_COMPONENT == componentId
            and exposure.critical >= rule.CRITICAL_MS then
            state.failureOperationReason = warning
            state.failureOperationCritical = true
        end
    end
    state.failureDefect = assessment.defect
    M.raiseDirty(vehicle)
end

--- Lifetime stress attribution, including factors no longer used by the part.
--- Shares use the full lifetime total, including the pre-tracking remainder.
function M.getComponentStressHistory(vehicle, componentId)
    local state = M.getComponentState(vehicle, componentId)
    if state == nil then return {} end
    local total = sanitizeNumber(state.totalStress, 0, 0)
    local history = state.stressHistory
    if type(history) ~= "table" then
        history = {[UNATTRIBUTED_STRESS_ID] = total}
    end
    local rows = {}
    for factorId, value in pairs(history) do
        local stress = sanitizeNumber(value, 0, 0)
        if stress > 0 then
            table.insert(rows, {
                factorId = factorId,
                stress = stress,
                share = total > 0 and stress / total or 0,
                isUnattributed = factorId == UNATTRIBUTED_STRESS_ID
            })
        end
    end
    table.sort(rows, function(a, b)
        if a.stress == b.stress then return a.factorId < b.factorId end
        return a.stress > b.stress
    end)
    return rows
end

function M.getComponentBreakdownProgress(vehicle, componentId)
    local state = M.getComponentState(vehicle, componentId)
    if state == nil then
        return nil
    end

    local maximumProgress = 0.0
    local spec = getComponentSpec(vehicle)
    for _, breakdown in pairs(spec ~= nil and spec.activeBreakdowns or {}) do
        if type(breakdown) == "table" and breakdown.componentId == componentId then
            maximumProgress = math.max(
                maximumProgress,
                sanitizeNumber(breakdown.breakdownProgress, 0.0, 0.0, 1.0)
            )
        end
    end
    return maximumProgress
end

function M.setComponentBreakdownProgress(vehicle, componentId, breakdownProgress)
    local state = M.getComponentState(vehicle, componentId)
    local definition = M.getComponentDefinition(componentId)
    local spec, domain = getComponentSpec(vehicle)
    if state == nil or definition == nil or spec == nil or not vehicle.isServer then
        return false
    end

    local newProgress = sanitizeNumber(
        breakdownProgress,
        0.0,
        0.0,
        1.0
    )
    local resolvedChanged = false
    local lifecycleChanged = false
    local didChange = false
    for breakdownId, breakdown in pairs(spec.activeBreakdowns or {}) do
        if type(breakdown) == "table" and breakdown.componentId == componentId then
            local oldProgress = sanitizeNumber(
                breakdown.breakdownProgress,
                0.0,
                0.0,
                1.0
            )
            breakdown.breakdownProgress = newProgress
            didChange = didChange or oldProgress ~= newProgress
            local bucketChanged, thresholdCrossed = getBreakdownProgressChangeFlags(
                vehicle,
                breakdownId,
                oldProgress,
                newProgress
            )
            resolvedChanged = resolvedChanged or bucketChanged
            lifecycleChanged = lifecycleChanged or thresholdCrossed
        end
    end
    if resolvedChanged or lifecycleChanged then
        invalidateResolvedEffects(vehicle)
    end
    if lifecycleChanged and domain == "motorized" and vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    if didChange then
        ADS_VehiclePerformance.raiseDirty(vehicle)
    end
    return didChange
end

local function getComponentBreakdownIds(vehicle, componentId)
    local result = {}
    local spec = getComponentSpec(vehicle)
    for breakdownId, breakdown in pairs(spec ~= nil and spec.activeBreakdowns or {}) do
        if type(breakdown) == "table" and breakdown.componentId == componentId then
            result[#result + 1] = breakdownId
        end
    end
    table.sort(result)
    return result
end

--- Server: capture the condition and active failures carried by a removed part.
function M.getInstalledPartSnapshot(vehicle, componentId)
    if vehicle == nil or not vehicle.isServer then
        return nil
    end
    local state = M.getComponentState(vehicle, componentId)
    local spec, domain = getComponentSpec(vehicle)
    if state == nil or state.installed == false or spec == nil then
        return nil
    end
    if domain == "motorized" and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    elseif domain == "implement" and AdvancedDamageSystemImplement ~= nil
        and AdvancedDamageSystemImplement.flushInactiveSimulation ~= nil then
        AdvancedDamageSystemImplement.flushInactiveSimulation(vehicle)
    end

    local breakdowns = {}
    local activeBreakdowns = spec.activeBreakdowns or {}
    for _, breakdownId in ipairs(getComponentBreakdownIds(vehicle, componentId)) do
        breakdowns[breakdownId] = activeBreakdowns[breakdownId]
    end
    return {
        resource = sanitizeNumber(state.resource, 1.0, 0.0, 1.0),
        stress = sanitizeNumber(state.stress, 0.0, 0.0, 1.0),
        partType = state.partType,
        isUsed = true,
        defect = state.defect == true,
        defectRevealed = state.defect == true and state.defectRevealed == true,
        breakdowns = ADS_Utils.serializeBreakdowns(breakdowns, true)
    }
end

--- Repairs a component. options.remainingStress is the share of the
--- accumulated stress the repair leaves (0, the default, clears it).
local function flushComponentSimulation(vehicle)
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        AdvancedDamageSystemImplement.flushInactiveSimulation(vehicle)
    elseif AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
end

function M.repairComponent(vehicle, componentId, options)
    local state = M.getComponentState(vehicle, componentId)
    local definition = M.getComponentDefinition(componentId)
    local minimumRepairResource = tonumber(
        ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE
    ) or 0.40
    if state == nil or definition == nil or not vehicle.isServer
        or state.installed == false
        or definition.workshop == nil
        or definition.workshop.repairAllowed ~= true
        or (tonumber(state.resource) or 0) < minimumRepairResource then
        return false
    end

    flushComponentSimulation(vehicle)
    local remainingStress = sanitizeNumber(
        type(options) == "table" and options.remainingStress or nil,
        0.0,
        0.0,
        1.0
    )
    state.stress = sanitizeNumber(state.stress, 0.0, 0.0) * remainingStress
    -- A skilled repair restores some resource (own workshop staff, F2).
    local restore = sanitizeNumber(type(options) == "table" and options.restoreResource or nil, 0.0, 0.0, 1.0)
    if restore > 0 then
        state.resource = math.min(sanitizeNumber(state.resource, 0.0, 0.0, 1.0) + restore, 1.0)
    end
    state.lastStressTime = sanitizeNumber(
        getComponentSpec(vehicle).componentSimulationTime,
        0.0,
        0.0
    )
    local breakdownIds = getComponentBreakdownIds(vehicle, componentId)
    if #breakdownIds > 0 then
        vehicle:removeBreakdown(unpack(breakdownIds))
    end
    if type(options) ~= "table" or options.badRepair ~= true then
        resetMaintenanceAssessment(state, vehicle)
    else
        state.failureTotalStress, state.failureMaintenanceStress, state.failureDefect = nil, nil, nil
        state.failureOperationStress, state.failureOperationReason, state.failureOperationCritical = nil, nil, nil
    end
    M.recalculateSystemResources(vehicle)
    M.raiseDirty(vehicle)
    return true
end

--- Generates resource and stress without installing a part or rolling a
--- defect. Call on the server when a part is created; keep the result for
--- that part instead of regenerating it when its package is displayed.
function M.createInitialPartState(partType, random)
    random = random or math.random
    local normalizedType = normalizePartType(partType)
    local state = { resource = 1.0, stress = 0.0 }
    if getPartTierKey(normalizedType) ~= "USED" then
        return state
    end

    local tierConfig = getPartTierConfig(normalizedType)
    local minRes = math.max(tonumber(tierConfig.MIN_INITIAL_RESOURCE) or 0.40, 0.0)
    local maxRes = math.min(tonumber(tierConfig.MAX_INITIAL_RESOURCE) or 0.80, 1.0)
    local rawRes = minRes + random() * (maxRes - minRes)
    state.resource = math.clamp(math.floor(rawRes * 1000 + 0.5) / 1000, minRes, maxRes)

    local minStress = math.max(tonumber(tierConfig.MIN_INITIAL_STRESS) or 0.00, 0.0)
    local maxStress = math.min(tonumber(tierConfig.MAX_INITIAL_STRESS) or 0.80, 1.0)
    local rawStress = minStress + random() * (maxStress - minStress)
    state.stress = math.clamp(math.floor(rawStress * 1000 + 0.5) / 1000, minStress, maxStress)
    return state
end

--- Installs a new part. options.defectMultiplier scales the defect chance
--- of the part tier (workshop installation quality, 1 by default).
--- options.partState supplies the existing resource/stress of a boxed part;
--- invalid supplied state rejects installation instead of rerolling it.
function M.replaceComponent(vehicle, componentId, partType, options)
    local state = M.getComponentState(vehicle, componentId)
    local definition = M.getComponentDefinition(componentId)
    if state == nil or definition == nil or not vehicle.isServer then
        return false
    end

    local normalizedType = normalizePartType(partType)
    local tierConfig = getPartTierConfig(normalizedType)
    local initialState
    if type(options) == "table" then
        initialState = options.partState
    end
    if initialState ~= nil then
        if type(initialState) ~= "table" then
            return false
        end
        for _, field in ipairs({"resource", "stress"}) do
            local value = initialState[field]
            if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then
                return false
            end
        end
    else
        initialState = M.createInitialPartState(normalizedType)
    end
    flushComponentSimulation(vehicle)
    state.installed = true
    state.resource = initialState.resource
    state.stress = initialState.stress
    resetMaintenanceAssessment(state, vehicle)

    state.partType = getInstalledPartType(normalizedType)
    local hasRemovedState = initialState.isUsed == true
    if hasRemovedState then
        state.defect = initialState.defect == true
    else
        local defectMultiplier = sanitizeNumber(
            type(options) == "table" and options.defectMultiplier or nil,
            1.0,
            0.0
        )
        state.defect = math.random() < math.clamp(
            (tonumber(tierConfig.DEFECT_CHANCE) or 0.0) * defectMultiplier,
            0.0,
            1.0
        )
    end
    state.defectRevealed = hasRemovedState and state.defect and initialState.defectRevealed == true
    state.lastStressTime = sanitizeNumber(
        getComponentSpec(vehicle).componentSimulationTime,
        0.0,
        0.0
    )

    local breakdownIds = getComponentBreakdownIds(vehicle, componentId)
    if #breakdownIds > 0 and vehicle.removeBreakdown ~= nil then
        vehicle:removeBreakdown(unpack(breakdownIds))
    end
    if hasRemovedState and initialState.breakdowns ~= nil and initialState.breakdowns ~= ""
        and ADS_VehiclePerformance ~= nil then
        ADS_VehiclePerformance.restoreComponentBreakdowns(vehicle, componentId,
            ADS_Utils.deserializeBreakdowns(initialState.breakdowns))
    end
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
        if vehicle.reconcileEffectLifecycle ~= nil then
            vehicle:reconcileEffectLifecycle()
        end
    end
    M.recalculateSystemResources(vehicle)
    M.raiseDirty(vehicle)
    -- A repair contract keeps what was fitted (ADS_RepairContracts.getFittedParts):
    -- once installed, a used part reads as OEM, so it is told here.
    if ADS_RepairContracts ~= nil and ADS_RepairContracts.onComponentFitted ~= nil then
        local tierKey = getPartTierKey(normalizedType)
        ADS_RepairContracts.onComponentFitted(vehicle, componentId, tierKey,
            hasRemovedState or tierKey == "USED")
    end
    return true
end

--- Server: dismantles an installed component and returns its part snapshot.
function M.dismantleComponent(vehicle, componentId)
    local state = M.getComponentState(vehicle, componentId)
    local definition = M.getComponentDefinition(componentId)
    if state == nil or definition == nil or vehicle == nil or not vehicle.isServer
        or state.installed == false then
        return false
    end

    flushComponentSimulation(vehicle)
    local removedSnapshot = M.getInstalledPartSnapshot(vehicle, componentId)

    state.installed = false
    state.resource = 0.0
    state.stress = 0.0
    state.defect = false
    state.defectRevealed = false
    resetMaintenanceAssessment(state, vehicle)
    state.lastStressTime = sanitizeNumber(
        getComponentSpec(vehicle).componentSimulationTime,
        0.0,
        0.0
    )

    local breakdownIds = getComponentBreakdownIds(vehicle, componentId)
    if #breakdownIds > 0 and vehicle.removeBreakdown ~= nil then
        vehicle:removeBreakdown(unpack(breakdownIds))
    end
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
        if vehicle.reconcileEffectLifecycle ~= nil then
            vehicle:reconcileEffectLifecycle()
        end
    end
    M.recalculateSystemResources(vehicle)
    M.raiseDirty(vehicle)
    return true, removedSnapshot
end

--- Whether the installed part of a component is defective. The flag is part
--- of the synchronized component state; the workshop only reveals it to the
--- player through the complete inspection.
function M.isComponentDefective(vehicle, componentId)
    local state = M.getComponentState(vehicle, componentId)
    return state ~= nil and state.defect == true
end

--- Whether diagnostics have identified the defect of the current part.
function M.isPartDefectRevealed(vehicle, componentId)
    local state = M.getComponentState(vehicle, componentId)
    return state ~= nil and state.installed ~= false
        and state.defect == true and state.defectRevealed == true
end

--- Server: reveal hidden defects on the installed parts examined by diagnostics.
function M.revealPartDefects(vehicle, scope)
    if vehicle == nil or not vehicle.isServer then
        return false
    end
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return false
    end
    local changed = false
    for componentId, state in pairs(spec.components or {}) do
        if (scope == nil or scope[componentId] == true) and state.installed ~= false
            and state.defect == true and not state.defectRevealed then
            state.defectRevealed = true
            changed = true
        end
    end
    if changed then
        M.raiseDirty(vehicle)
    end
    return changed
end

--- Server/debug helper: marks or clears the defect of an installed part.
function M.setComponentDefect(vehicle, componentId, isDefective)
    local state = M.getComponentState(vehicle, componentId)
    if state == nil or vehicle == nil or not vehicle.isServer then
        return false
    end
    local spec = getComponentSpec(vehicle)
    if spec.tyres ~= nil and spec.tyres.byId[componentId] ~= nil then return false end
    state.defect = isDefective == true
    if not state.defect then
        state.defectRevealed = false
    end
    M.raiseDirty(vehicle)
    return true
end

function M.getComponentBreakdownState(vehicle, componentId)
    local breakdownProgress = M.getComponentBreakdownProgress(vehicle, componentId)
    if breakdownProgress == nil then
        return AdvancedDamageSystem.STATES.UNKNOWN
    elseif breakdownProgress > 0.80 then
        return AdvancedDamageSystem.STATES.TERRIBLE
    elseif breakdownProgress > 0.60 then
        return AdvancedDamageSystem.STATES.BAD
    elseif breakdownProgress > 0.40 then
        return AdvancedDamageSystem.STATES.NORMAL
    elseif breakdownProgress > 0.20 then
        return AdvancedDamageSystem.STATES.GOOD
    end
    return AdvancedDamageSystem.STATES.EXCELLENT
end

function M.getComponentResource(vehicle, componentId)
    local state = M.getComponentState(vehicle, componentId)
    if state == nil then
        return nil
    end
    return sanitizeNumber(state.resource, 1.0, 0.0, 1.0)
end

function M.getComponentResourceState(vehicle, componentId)
    local resource = M.getComponentResource(vehicle, componentId)
    if resource == nil then
        return AdvancedDamageSystem.STATES.UNKNOWN
    elseif resource < 0.20 then
        return AdvancedDamageSystem.STATES.TERRIBLE
    elseif resource < 0.40 then
        return AdvancedDamageSystem.STATES.BAD
    elseif resource < 0.60 then
        return AdvancedDamageSystem.STATES.NORMAL
    elseif resource < 0.80 then
        return AdvancedDamageSystem.STATES.GOOD
    end
    return AdvancedDamageSystem.STATES.EXCELLENT
end

function M.createComponentSnapshot(vehicle)
    local spec = getComponentSpec(vehicle)
    local snapshot = {}
    for componentId, state in pairs(
        spec ~= nil and spec.components or {}
    ) do
        snapshot[componentId] = {
            resource = sanitizeNumber(state.resource, 1.0, 0.0, 1.0),
            breakdownProgress = M.getComponentBreakdownProgress(vehicle, componentId) or 0.0,
            stress = sanitizeNumber(state.stress, 0.0, 0.0),
            efficiency = M.getComponentEfficiency(vehicle, componentId),
            partType = state.partType,
            resourceState = M.getComponentResourceState(vehicle, componentId),
            installed = state.installed ~= false
        }
    end
    return snapshot
end

function M.hasComponent(vehicle, componentId)
    return M.getComponentState(vehicle, componentId) ~= nil
end

function M.isComponentInstalled(vehicle, componentId)
    local state = M.getComponentState(vehicle, componentId)
    return state ~= nil and state.installed ~= false
end

-- Removing mowing equipment blocks the cutting drive, not the carrier engine.
-- Service and inventory callers still see every dismantled part.
function M.getFirstDismantledComponent(vehicle, forEngine)
    local spec = getComponentSpec(vehicle)
    if spec == nil or type(spec.components) ~= "table" then
        return nil
    end
    for _, definition in ipairs(M.ORDERED_COMPONENTS or {}) do
        local state = spec.components[definition.id]
        if state ~= nil and state.installed == false and (not forEngine or definition.assemblyId ~= "mowerMechanisms") then
            return definition.id
        end
    end
    return nil
end

function M.hasDismantledComponent(vehicle, forEngine)
    local spec = getComponentSpec(vehicle)
    for id, state in pairs(spec ~= nil and spec.components or {}) do
        if state.installed == false then
            local definition = M.COMPONENTS_BY_ID[id]
            if not forEngine or not definition or definition.assemblyId ~= "mowerMechanisms" then return true end
        end
    end
    return false
end

function M.getComponentEfficiency(vehicle, componentId)
    local state = M.getComponentState(vehicle, componentId)
    local definition = M.getComponentDefinition(componentId)
    if state == nil or definition == nil then
        return 1.0
    end
    if state.installed == false then
        return 0.0
    end

    return M.calculateEfficiency(definition, state.resource, vehicle)
end

function M.getComponentSystemResource(vehicle, systemId)
    local spec = getComponentSpec(vehicle)
    if spec == nil or systemId == nil then
        return nil
    end

    if type(spec.componentSystemResources) ~= "table" then
        M.recalculateSystemResources(vehicle)
    end

    return spec.componentSystemResources[tostring(systemId)]
end

function M.getSystemComponentCount(vehicle, systemId, stopAtFirst)
    local spec = getComponentSpec(vehicle)
    if spec == nil or type(spec.components) ~= "table" or systemId == nil then
        return 0
    end

    local requestedSystemId = tostring(systemId)
    if requestedSystemId == "tyres" and spec.tyres ~= nil then
        return #spec.tyres.records
    end
    local count = 0
    for componentId, _ in pairs(spec.components) do
        local definition = M.COMPONENTS_BY_ID[componentId]
        if definition ~= nil and definition.systemId == requestedSystemId then
            if stopAtFirst == true then return 1 end
            count = count + 1
        end
    end
    return count
end

function M.hasComponentSystem(vehicle, systemId)
    return M.getSystemComponentCount(vehicle, systemId, true) > 0
end

function M.getConditionLevel(vehicle)
    local spec = getComponentSpec(vehicle)
    if spec == nil then
        return 1.0
    end

    if spec.conditionLevel == nil then
        M.recalculateSystemResources(vehicle)
    end

    return sanitizeNumber(spec.conditionLevel, 1.0, 0.0, 1.0)
end

local function getSupportedComponentSpec(vehicle)
    local spec, domain = getComponentSpec(vehicle)
    if domain == "implement" then
        local supported = ADS_ImplementState ~= nil and (
            (ADS_ImplementState.isSupportedImplement ~= nil and ADS_ImplementState.isSupportedImplement(vehicle))
            or (ADS_ImplementState.isSupportedImplement == nil and ADS_ImplementState.isSupportedTillageImplement(vehicle))
        )
        if not supported then
            return nil
        end
    end
    return spec
end

function M.getPartsAppraisalMultiplier(vehicle)
    local spec = getSupportedComponentSpec(vehicle)
    if spec == nil or type(spec.components) ~= "table" then
        return 1.0
    end

    local totalWeight = 0.0
    local weightedMultiplier = 0.0
    local target = {vehiclePrice = getConfiguredVehiclePrice(vehicle), maintainability = spec.maintainability,
        isMotorized = vehicle.spec_AdvancedDamageSystem ~= nil}

    for componentId, state in pairs(spec.components) do
        local definition = M.COMPONENTS_BY_ID[componentId]
        if definition ~= nil then
            local weight = ADS_Maintenance.getPartPrice(target, componentId, getDefaultPartType())
                * sanitizeNumber(state.resource, 1, 0, 1)
            local actual = ADS_Maintenance.getPartPrice(target, componentId, normalizePartType(state.partType))
                * sanitizeNumber(state.resource, 1, 0, 1)
            weightedMultiplier = weightedMultiplier + actual
            totalWeight = totalWeight + weight
        end
    end

    if totalWeight > 0 then
        return weightedMultiplier / totalWeight
    end
    return 1.0
end

-- ==========================================================
--                       VEHICLE APPRAISAL
-- ==========================================================

local function getAppraisalConfig()
    return ADS_Config.COMPONENTS.APPRAISAL or {}
end

local function getConsumableAppraisal(vehicle)
    local reference, residual = 0, 0
    -- Use the service catalog, independently of debug/UI presentation. Sort
    -- its keys so both peers sum the same floating-point terms in order.
    for _, key in ipairs(getOrderedStateIds(ADS_Consumables.REPLACEABLE_KEYS)) do
        if ADS_Consumables.isConsumableApplicable(vehicle, key) then
            local state = ADS_Consumables.getConsumableState(vehicle, key)
            local isGrease = key ~= "implementChainLubrication" and ADS_Consumables.LUBRICATION_KEYS[key] == true
            local referenceTier = isGrease and ADS_Consumables.getRecommendedGreaseType(key, vehicle) or "ORIGINAL"
            reference = reference + ADS_Maintenance.getConsumableMaterialPrice(vehicle, key, referenceTier)
            local value = ADS_Maintenance.getConsumableMaterialPrice(vehicle, key, state.tier or "ORIGINAL")
            if isGrease then
                value = 0
                local shares = ADS_Consumables.getGreaseShares(vehicle, {key})
                for _, tier in ipairs(ADS_Consumables.GREASE_TYPES) do
                    value = value + ADS_Maintenance.getConsumableMaterialPrice(vehicle, key, tier) * shares[tier]
                end
            end
            local condition = 1
            if state.clogging ~= nil then
                condition = 1 - sanitizeNumber(state.clogging, 0, 0, 1)
            elseif state.health ~= nil then
                condition = sanitizeNumber(state.health, 1, 0, 1)
            elseif state.level ~= nil then
                condition = sanitizeNumber(state.level, 1, 0, 1)
                    * sanitizeNumber(state.quality, 1, 0, 1)
            end
            if state.installed == false then condition = 0 end
            residual = residual + value * condition
        end
    end
    return reference, residual
end

local function getAppraisalFailures(spec)
    local failures = {}
    local registry = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.ConditionRegistry or {}
    local componentKind = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT or "component"
    for id, state in pairs(spec.activeBreakdowns or {}) do
        local definition = registry[id]
        if type(state) == "table" and definition ~= nil and definition.kind == componentKind then
            local componentId = state.componentId
            if componentId == nil or componentId == "" then componentId = definition.componentId end
            if componentId ~= nil then
                failures[componentId] = math.max(failures[componentId] or 0,
                    sanitizeNumber(state.breakdownProgress, 0, 0, 1))
            end
        end
    end
    return failures
end

--- Derived from already synchronized state; no migration coefficient or new
--- wire fields. No workshop quote validation/modifier scans run in this path.
function M.getVehicleAppraisal(vehicle)
    local spec = getSupportedComponentSpec(vehicle)
    if spec == nil then return nil end
    local config = getAppraisalConfig()
    local price = getConfiguredVehiclePrice(vehicle)
    local recovery = sanitizeNumber(config.MATERIAL_RECOVERY_RATIO, 0.70, 0, 1)
    local minimum = price * sanitizeNumber(config.MINIMUM_RATIO, 0.03, 0, 1)
    local newValue = price * sanitizeNumber(config.NEW_VEHICLE_RATIO, 0.80, 0, 1)
    local reference, materials, labor, replacementPenalty = 0, 0, 0, 0
    local replacementRatio = sanitizeNumber(config.REPLACEMENT_MATERIAL_RATIO, 0.30, 0, 1)
    local failures = getAppraisalFailures(spec)
    local target = {vehiclePrice = price, maintainability = spec.maintainability,
        isMotorized = vehicle.spec_AdvancedDamageSystem ~= nil}
    for _, definition in ipairs(M.getApplicableComponents(vehicle)) do
        local id = definition.id
        local oemPrice = ADS_Maintenance.getPartPrice(target, id, getDefaultPartType())
        reference = reference + oemPrice
        local state = spec.components ~= nil and spec.components[id] or nil
        if state ~= nil then
            if state.installed == false then
                replacementPenalty = replacementPenalty + oemPrice * replacementRatio
                labor = labor + ADS_Maintenance.getComponentLaborPrice(vehicle, id,
                    "replacement", nil, failures[id])
            else
                local resource = sanitizeNumber(state.resource, 1, 0, 1)
                local defectRevealed = M.isPartDefectRevealed(vehicle, id)
                local hasFailure = failures[id] ~= nil
                local replace = defectRevealed or (hasFailure and (failures[id] >= 1
                    or definition.workshop.repairAllowed ~= true
                    or resource < (tonumber(ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE) or 0.40)))
                if not replace then
                    materials = materials + ADS_Maintenance.getPartPrice(target, id, normalizePartType(state.partType))
                        * resource
                else
                    -- The old part contributes no residual value. This extra
                    -- discount offsets part of the required new OEM purchase.
                    replacementPenalty = replacementPenalty + oemPrice * replacementRatio
                end
                if hasFailure or defectRevealed then
                    -- One recovery per component. Terminal faults discard only
                    -- its remaining value; worn-out material is not charged twice.
                    labor = labor + ADS_Maintenance.getComponentLaborPrice(vehicle, id,
                        replace and "replacement" or "repair", nil, failures[id])
                end
            end
        end
    end
    local consumableReference, consumables = getConsumableAppraisal(vehicle)
    local budget = (reference + consumableReference) * recovery
    -- Oversized catalogs may exceed the vehicle's budget. Scale down only;
    -- never inflate a component's value by normalizing a short catalog.
    local scale = budget > 0 and math.min(math.max(newValue - minimum, 0) / budget, 1) or 1
    local body = math.max(newValue - budget * scale, minimum)
    local componentReference = reference * recovery * scale
    materials = materials * recovery * scale
    consumables = consumables * recovery * scale
    labor = labor * sanitizeNumber(config.REPAIR_LABOR_RATIO, 1.50, 0)
    local wear = vehicle.getWearTotalAmount ~= nil and vehicle:getWearTotalAmount() or 0
    local paint = ADS_Maintenance.getPaintRestorationPrice(vehicle)
        * sanitizeNumber(wear, 0, 0, 1) * sanitizeNumber(config.PAINT_REPAIR_RATIO, 0.70, 0, 1)
    local rawPrice = body + materials + consumables - labor - replacementPenalty - paint
    local maximum = math.max(newValue, price * sanitizeNumber(config.MAXIMUM_RATIO, 0.95, 0, 1))
    return {
        price = math.clamp(rawPrice, minimum, math.max(maximum, minimum)),
        rawPrice = rawPrice, bodyValue = body, componentValue = materials,
        componentReferenceValue = componentReference, consumableValue = consumables,
        recoveryLabor = labor, replacementMaterialPenalty = replacementPenalty, paintDeduction = paint
    }
end

function M.getSellPrice(self, superFunc)
    if getSupportedComponentSpec(self) == nil or self:getIsADSExcluded() then
        return superFunc(self)
    end

    local configuredPrice = getConfiguredVehiclePrice(self)
    if configuredPrice <= 0 then
        return superFunc(self)
    end

    return M.getVehicleAppraisal(self).price
end

function M.updateDamageAmount(wearable, superFunc, dt)
    if getSupportedComponentSpec(wearable) ~= nil and not wearable:getIsADSExcluded() then
        return 0
    end
    return superFunc(wearable, dt)
end

function M.isComponentActive(vehicle, componentOrId)
    local definition = type(componentOrId) == "table"
        and componentOrId
        or M.getComponentDefinition(componentOrId)
    if definition == nil then
        return false
    end
    local rule = M.ACTIVITY_RULES[definition.activityMode]
    return rule ~= nil and rule(vehicle) == true
end

function M.isComponentIdle(vehicle, componentOrId)
    local definition = type(componentOrId) == "table"
        and componentOrId
        or M.getComponentDefinition(componentOrId)
    if definition == nil or definition.idleMode == false then
        return false
    end
    if definition.activityMode == M.ACTIVITY_MODES.WORK_EQUIPMENT_ACTIVE and isTractorFrontLoader(vehicle) then
        vehicle = vehicle:getAttacherVehicle()
    end
    local rule = M.ACTIVITY_RULES[definition.idleMode]
    return rule ~= nil and rule(vehicle) == true
end

function M.doesComponentApplyFactors(vehicle, componentOrId, factorId)
    local definition = type(componentOrId) == "table"
        and componentOrId
        or M.getComponentDefinition(componentOrId)
    if definition == nil then
        return false
    end
    if M.isComponentActive(vehicle, definition) then
        return true
    end
    if not M.isComponentIdle(vehicle, definition) then
        return false
    end
    if definition.applyFactorsInIdle == true then
        return true
    end
    return factorId ~= nil
        and definition.idleWearFactors ~= nil
        and definition.idleWearFactors[factorId] == true
end

function M.isApplicable(vehicle, applicability)
    if applicability == nil then
        return true
    end
    if type(applicability) == "function" then
        return applicability(vehicle) == true
    end
    if type(applicability) == "table" then
        for _, ruleId in ipairs(applicability) do
            if not M.isApplicable(vehicle, ruleId) then
                return false
            end
        end
        return true
    end

    local rule = M.APPLICABILITY_RULES[applicability]
    return rule ~= nil and rule(vehicle) == true
end

-- Existing callers enumerate parts with generic wear and service rules.
-- Opt in to vehicle-local slots only when the consumer supports them.
function M.getApplicableComponents(vehicle, includeTyres)
    local result = {}
    if isTractorFrontLoader(vehicle) then
        for _, definition in ipairs(M.ASSEMBLIES_BY_ID.workEquipment.components) do
            result[#result + 1] = definition
        end
        return result
    end

    local spec, vehicleDomain = getComponentSpec(vehicle)
    for _, systemDefinition in ipairs(M.REGISTRY) do
        local systemDomain = systemDefinition.domain or "motorized"
        if (vehicleDomain == nil or systemDomain == vehicleDomain or systemDomain == "shared")
            and M.isApplicable(vehicle, systemDefinition.applicability) then
            for _, assemblyDefinition in ipairs(systemDefinition.assemblies or {}) do
                if M.isApplicable(vehicle, assemblyDefinition.applicability) then
                    for _, componentDefinition in ipairs(assemblyDefinition.components or {}) do
                        local applicable = M.isApplicable(vehicle, componentDefinition.applicability)
                        if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.resolveComponentPresence ~= nil then
                            applicable = ADS_VehicleProfile.resolveComponentPresence(vehicle, componentDefinition.id, applicable)
                        end
                        if applicable then table.insert(result, componentDefinition) end
                    end
                end
            end
        end
    end
    if includeTyres == true and spec ~= nil and spec.tyres ~= nil then
        for _, record in ipairs(spec.tyres.records) do
            result[#result + 1] = spec.tyres.byRecord[record]
        end
    end
    return result
end


-- ==========================================================
--                   EXTERNAL COLLISION DAMAGE
-- ==========================================================

--- Server-side API for collision detectors. Severity is a finite number in
--- [0, 1], where 0 has no effect and 1 requests the maximum modeled impact.
--- FRONT, REAR and SIDE are relative to the affected motorized vehicle.
--- Returns a detached report, or nil and a reason for a rejected request.
function M.applyCollisionImpact(vehicle, impact)
    local spec, domain = getComponentSpec(vehicle)
    if domain ~= "motorized" or type(spec.components) ~= "table"
        or vehicle.isDeleted or vehicle.isDeleting or isVehicleExcluded(vehicle, domain) then
        return nil, "unsupportedVehicle"
    end
    if vehicle.isServer ~= true then
        return nil, "serverOnly"
    end

    local config = ADS_Config.COMPONENTS.COLLISION
    local zone = type(impact) == "table" and impact.zone or nil
    local profile = type(zone) == "string" and config.ZONES[zone] or nil
    local severity = type(impact) == "table" and impact.severity or nil
    if not profile or type(severity) ~= "number" or severity ~= severity
        or severity < 0 or severity > 1 then
        return nil, "invalidImpact"
    end

    local result = {applied = false, components = {}, faults = {}}
    if severity == 0 then return result end

    local candidates, totalWeight = {}, 0
    for _, definition in ipairs(M.ORDERED_COMPONENTS) do
        local state = spec.components[definition.id]
        local weight = profile[definition.id]
        if state ~= nil and state.installed ~= false and weight ~= nil then
            candidates[#candidates + 1] = {definition = definition, state = state, weight = weight}
            totalWeight = totalWeight + weight
        end
    end

    local performance = ADS_VehiclePerformance
    local faultCandidates, faultWeight = {}, 0
    for _, candidate in ipairs(candidates) do
        local definition = candidate.definition
        local state = candidate.state
        local before = state.resource
        local after = math.max(before - severity * config.RESOURCE_BUDGET * candidate.weight / totalWeight, 0)
        if after < before then
            state.resource = after
            result.components[#result.components + 1] = {
                id = definition.id, resourceBefore = before, resourceAfter = after
            }
        end
        for _, id in ipairs(definition.failureModes or {}) do
            local fault = performance.ConditionRegistry[id]
            if fault ~= nil and fault.componentId == definition.id
                and performance.isFailureRandomlyTriggerable(fault)
                and performance.isEntryApplicable(vehicle, fault) then
                faultWeight = faultWeight + candidate.weight
                faultCandidates[#faultCandidates + 1] = {id = id, limit = faultWeight}
                break
            end
        end
    end

    if #result.components > 0 then
        M.recalculateSystemResources(vehicle)
        M.raiseDirty(vehicle)
        performance.invalidateResolvedEffects(vehicle)
        vehicle:reconcileEffectLifecycle()
    end

    if faultWeight > 0 and math.random() < severity * severity * config.MAX_FAULT_CHANCE then
        local pick = math.random() * faultWeight
        local id = faultCandidates[#faultCandidates].id
        for _, candidate in ipairs(faultCandidates) do
            if pick < candidate.limit then
                id = candidate.id
                break
            end
        end

        local progress = severity * config.MAX_FAULT_PROGRESS
        local active = performance.getActiveBreakdowns(vehicle)[id]
        local before = active ~= nil and active.breakdownProgress or nil
        local changed
        if before ~= nil then
            changed = performance.setBreakdownProgress(vehicle, id, math.min(before + progress, 1), true)
        else
            changed = performance.addBreakdown(vehicle, id, {breakdownProgress = progress})
        end
        if changed then
            result.faults[1] = {
                id = id, change = before ~= nil and "advanced" or "added",
                progressBefore = before,
                progressAfter = performance.getActiveBreakdowns(vehicle)[id].breakdownProgress
            }
        end
    end

    result.applied = #result.components > 0 or #result.faults > 0
    return result
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.registerWorkshopFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "repairADSComponent", M.repairComponent)
    SpecializationUtil.registerFunction(vehicleType, "replaceADSComponent", M.replaceComponent)
    SpecializationUtil.registerFunction(vehicleType, "dismantleADSComponent", M.dismantleComponent)
    SpecializationUtil.registerFunction(vehicleType, "getConditionLevel", M.getConditionLevel)
    SpecializationUtil.registerFunction(vehicleType, "updateConditionLevel", M.updateConditionLevel)
    SpecializationUtil.registerFunction(vehicleType, "getPartsAppraisalMultiplier", M.getPartsAppraisalMultiplier)
    SpecializationUtil.registerFunction(vehicleType, "getADSAppraisal", M.getVehicleAppraisal)
end

function M.registerFunctions(vehicleType)
    M.registerWorkshopFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "getApplicableComponents", M.getApplicableComponents)
    SpecializationUtil.registerFunction(vehicleType, "getComponentState", M.getComponentState)
    SpecializationUtil.registerFunction(vehicleType, "hasADSComponent", M.hasComponent)
    SpecializationUtil.registerFunction(vehicleType, "getComponentEfficiency", M.getComponentEfficiency)
    SpecializationUtil.registerFunction(vehicleType, "getComponentResource", M.getComponentResource)
    SpecializationUtil.registerFunction(vehicleType, "getComponentResourceState", M.getComponentResourceState)
    SpecializationUtil.registerFunction(vehicleType, "getComponentBreakdownProgress", M.getComponentBreakdownProgress)
    SpecializationUtil.registerFunction(vehicleType, "setComponentBreakdownProgress", M.setComponentBreakdownProgress)
    SpecializationUtil.registerFunction(vehicleType, "isADSComponentInstalled", M.isComponentInstalled)
    SpecializationUtil.registerFunction(vehicleType, "getFirstDismantledComponent", M.getFirstDismantledComponent)
    SpecializationUtil.registerFunction(vehicleType, "hasDismantledComponent", M.hasDismantledComponent)
    SpecializationUtil.registerFunction(vehicleType, "getComponentBreakdownState", M.getComponentBreakdownState)
    SpecializationUtil.registerFunction(vehicleType, "createComponentSnapshot", M.createComponentSnapshot)
    SpecializationUtil.registerFunction(vehicleType, "getComponentSystemResource", M.getComponentSystemResource)
    SpecializationUtil.registerFunction(vehicleType, "getADSSystemComponentCount", M.getSystemComponentCount)
    SpecializationUtil.registerFunction(vehicleType, "hasADSComponentSystem", M.hasComponentSystem)
    SpecializationUtil.registerFunction(vehicleType, "getIsComponentActive", M.isComponentActive)
    SpecializationUtil.registerFunction(vehicleType, "getIsComponentIdle", M.isComponentIdle)
    SpecializationUtil.registerFunction(vehicleType, "initializeComponentsFromOperatingHours", M.initializeFromOperatingHours)
    SpecializationUtil.registerFunction(vehicleType, "initializeComponentsFromConditionLevel", M.initializeFromConditionLevel)
    SpecializationUtil.registerFunction(vehicleType, "updateComponents", M.update)
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSellPrice", M.getSellPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateDamageAmount", M.updateDamageAmount)
end

function M.installCompatibilityAliases()
    AdvancedDamageSystem.COMPONENT_REGISTRY = M.REGISTRY
    AdvancedDamageSystem.COMPONENTS = M.COMPONENTS_BY_ID
    AdvancedDamageSystem.getApplicableComponents = M.getApplicableComponents
    AdvancedDamageSystem.getComponentState = M.getComponentState
    AdvancedDamageSystem.hasComponent = M.hasComponent
    AdvancedDamageSystem.getComponentEfficiency = M.getComponentEfficiency
    AdvancedDamageSystem.getComponentResource = M.getComponentResource
    AdvancedDamageSystem.getComponentResourceState = M.getComponentResourceState
    AdvancedDamageSystem.getComponentBreakdownProgress = M.getComponentBreakdownProgress
    AdvancedDamageSystem.setComponentBreakdownProgress = M.setComponentBreakdownProgress
    AdvancedDamageSystem.repairComponent = M.repairComponent
    AdvancedDamageSystem.replaceComponent = M.replaceComponent
    AdvancedDamageSystem.getComponentBreakdownState = M.getComponentBreakdownState
    AdvancedDamageSystem.createComponentSnapshot = M.createComponentSnapshot
    AdvancedDamageSystem.getComponentSystemResource = M.getComponentSystemResource
    AdvancedDamageSystem.getSystemComponentCount = M.getSystemComponentCount
    AdvancedDamageSystem.hasComponentSystem = M.hasComponentSystem
    AdvancedDamageSystem.calculateComponentEfficiency = M.calculateEfficiency
    AdvancedDamageSystem.getConditionLevel = M.getConditionLevel
    AdvancedDamageSystem.updateConditionLevel = M.updateConditionLevel
    AdvancedDamageSystem.getPartsAppraisalMultiplier = M.getPartsAppraisalMultiplier
    AdvancedDamageSystem.getADSAppraisal = M.getVehicleAppraisal
    AdvancedDamageSystem.isComponentActive = M.isComponentActive
    AdvancedDamageSystem.isComponentIdle = M.isComponentIdle
    AdvancedDamageSystem.initializeComponentsFromOperatingHours = M.initializeFromOperatingHours
    AdvancedDamageSystem.initializeComponentsFromConditionLevel = M.initializeFromConditionLevel
    AdvancedDamageSystem.initializeComponentsFromVanillaSellPrice = M.initializeFromVanillaSellPrice
    AdvancedDamageSystem.initializeComponentsFromSellPrice = M.initializeFromSellPrice
    AdvancedDamageSystem.getVanillaSellPriceCondition = M.getVanillaSellPriceCondition
    AdvancedDamageSystem.getConfiguredVehiclePrice = M.getConfiguredVehiclePrice
    AdvancedDamageSystem.getSellPrice = M.getSellPrice
    AdvancedDamageSystem.updateDamageAmount = M.updateDamageAmount
end
