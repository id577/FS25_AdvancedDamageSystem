-- Settle live battery loads before extracting charge. Removing the battery
-- also releases its external leads at both ends.
-- The carrier owns separate grease for its rear linkage and external PTO shafts.
-- Service protects a fresh handover immediately, even during a batched pour.
-- Ordinary wear can still sync during the welcome runtime allowance.
-- Hand installation and staff installation share the part transfer. Only the
-- owning running order may fit an issued stock part during workshop service.
-- A pre-split save seeds both points from the same mixture and service hours.
-- Harvester grease is split by confirmed mechanism. Other machines keep a shared work unit.
-- Grease icons pair the gun with that mechanism across the HUD and service menus.
-- Header and mower drive oils start at factory zero on their own operating clock.
-- Headers and mowers share grease response to bearing speed and joint load.
-- An attached mower owns its filter service but takes engine and ignition state from the tractor.
-- Its conveyor circuit ages with belt rotation and routed flow, independently of gearbox load.
-- For cylinder warranty evidence, the tractor supplies mower lift oil.
-- As on headers, a supply leak does not by itself establish neglect.
-- Integrated mowers keep work-unit grease and service their working transmission independently of traction.
-- Chain oil uses the same service point on an implement or an integrated mower with a chain drive.
-- Only confirmed crop processing can use motor load in place of a missing or zero cutter reading.
-- Pickups share measured windrow flow with the harvester for grease only.
-- A confirmed output conveyor keeps its own point even without a drive or processor.
-- Live model edits add or remove only the affected harvest points on the server.
-- Grease capacity follows the configured machine size regardless of current fill levels.
-- Fluid top-ups, grease gun strokes and workshop lubrication stay in sync across
-- small level changes and Float32 rounding on both vehicle and implement streams.
-- A full grease point can take fresh grease until its mixture reaches the purity limit.
-- Implement fasteners also preserve service eligibility across Float32 rounding.
-- Derived oil and air readings also accept unsaved Test Lab inputs.
-- Engine oil operation allows a margin below dipstick MIN. Lease returns
-- still use the common fluid level requirement.
-- Engine lubrication is limited by gallery pressure and oil quality.
-- Attribute service omissions first, then only the remaining pressure loss
-- during continued operation. Neither attribution adds physical stress.
-- Cold oil adds pressure only within the relief limit. The extra pressure
-- falls faster than the warm contribution when the pickup loses oil.
-- Warranty and lease evidence excludes the deficit that would persist after
-- correcting only overdue engine oil service at the same pump output.
-- Pressure is sampled locally. Only a running engine can suffer starvation.
-- New-engine burn and additive wear or fault losses share one load response.
-- Engine oil burn follows load through moderate overload. Lizard shares
-- Original's light-load burn but keeps its own heat penalty. Ageing and
-- filter contamination retain their own load threshold and idle deposits.
-- Feed chains depend more on crop flow than drive chains. At reference load
-- both chain types use the same amount of oil.
-- Header grease uses drive, harvest load and joint motion. Header oils and
-- filter belong to the implement. First handover and save loading create
-- the tanks declared by its resolved profile. Only connected shared hydraulic
-- leaks debit the combine. Manual changes use the same history as tractors.
-- Header warranty evidence follows the oil supply of each mechanism. An
-- active leak excludes the loss of level, but not independently degraded oil.
-- Implement fasteners use the current load, vibration and dragging factors, including
-- hard surface contact while a native work area is outside the field.
-- Consumable state and service rules. Full manual fluid drains stay pending
-- through partial refills and saves; only a service-level fill resets hours.
-- Actual-condition maintenance counters are server-owned workshop state:
-- system activity below the tolerated thresholds accumulates badMs;
-- historical counters remain available for integrations, while warranty and
-- leasing assess actual direct stress in ADS_Components.
-- Battery condition is excluded from maintenance violations and return charges.
-- Pre-shift inspection and loose parts share visual battery/filter condition keys.
-- Vehicle-specific fluid/filter labels use the resolved hydraulics capability.
-- Separate work hydraulics (ADS_Hydraulic.hasSeparateCircuit) have their own
-- HVLP oil and filter (hydraulicOil, hydraulicOilFilter): the pump, valves and
-- cylinders, the hydraulic leaks and the hydraulic simulation use it, the UTTO
-- (transmissionHydraulicOil) then serves only the transmission and its failures
-- (TRANSMISSION_OIL_CONSUMPTION_MODIFIER). getHydraulicOilKey is the single
-- choice. Savegames from before take the hydraulic oil over from the UTTO once.
-- Parked vehicles use the simulation's inactivity rules immediately, including
-- its physics deadzone, before the scheduler switches to slower updates.
-- The tutorial shares current violation rules without periodic side notices.
-- Servicing changes physical state only; personal tutorial progress is owned
-- by the local tutorial and is never completed by servicing another vehicle.
-- Parked steps retain grease drying/washout and battery ageing; their explicit
-- context prevents a newly active engine or equipment from rewriting past time.
-- Initial ownership histories share service groups and the runtime tier/rate
-- definitions; they preserve only physical state and replacement hours.
-- Vehicle saves distinguish legacy zero estimates from valid service at 0 h.
-- Only loading an unmarked save can reconstruct a stamp from wear.
-- Air-filter clogging uses the stronger field/harvest multiplier without stacking.
-- permanentClogging retains the base rate; clogging grows at the removable rate
-- and stays at least permanentClogging, so existing consumers see their maximum.
-- Legacy filters adopt their saved clogging as permanent without changing condition.
-- Installing an air filter at or above the used-clogging threshold preserves
-- replacement history, including after removal and blower cleaning.
-- CLOGGING_SPEED scales both exterior channels, independently of filter wear.
-- Both channels share total environment multipliers; harvesting supersedes field work.
-- Header and mechanical meter chains have one oil level, independent of grease
-- mixtures. Legacy saves keep their level and hours. The old three share slots
-- remain reserved on the wire for compatibility.
-- Front hoppers retain chain oil across saves and joins even while the
-- receiving client still has the factory meter drive.
-- Standalone drills and planters have separate working joint and bearing
-- grease rates. Optional seeding kits retain their host implement's rates.
-- LUBRICATION_DRYING_SPEED scales active grease and oil loss. Engine-off
-- grease loss follows the game calendar at fixed rates.
-- Boom grease uses the motion and payload of its own work equipment.
-- Front-loader grease updates also refresh an open local inspection report.
-- Reversible-fan cleaning clears the radiator and exterior air intakes with a
-- shared residual-floor rule; the internal air filter remains a service item.
-- Hired-worker blow-outs (ADS_AIWorker) act at once: radiator and intakes as a
-- complete manual blow-out, the air filter down to its permanent clogging.
-- The resolved drive limit scales removed mass and caps reversal speed; a
-- fully failed drive refuses new cycles and interrupts an active one.
-- Weaker airflow also raises the residual floor linearly from 20% to 50%.
-- A clean vehicle can run the full audio cycle without invented dust or dirt.
-- Blade adjustment and spin-up remove nothing; a short initial burst removes
-- most releasable dirt, followed by a quadratic flow decay. Integration and
-- client dust share one curve.
-- The workshop upgrade state REVERSIBLE_COOLING_FAN owns installation; the
-- driver can start one cycle manually or configure a per-vehicle interval.
-- The interval is saved and synchronized; cycle and countdown state is server-only.
-- Replacing the drive with a standard one retires the cycle and its schedule.
-- Client dust reuses the independent exhaust renderer, never vehicle meshes.
-- A hand blower aimed at a loose air filter emits smaller puffs of the same dust.
-- Each birth captures world position, vehicle motion and weather wind; short
-- launch/momentum decay gives way to air drift, growth and fading at speed.
-- Front/rear outlets progressively split toward the hood edges above 10 km/h,
-- so new dust clears the moving body before its momentum decays.
-- Dust keeps a fixed birth rate and cloud geometry; actual cleaning demand
-- controls birth opacity, including the denser initial burst.
-- The first puff has a brief speed/density boost which follows the burst phase;
-- subsequent particles return to the normal settings without replaying on sync.
-- Cached outlet placement comes from XML/model hints or automatic construction.
-- Server presentation packets carry actual cleaning demand; no new save or
-- vehicle-stream fields are introduced, and clients never perform cleaning.
-- Fan audio shares the cycle packets, independently of dust demand/mappings;
-- a one-shot blade adjustment precedes the stock fan loop's fast acceleration,
-- full-speed run and return to live engine-related working speed.
-- The extra layer fades into native audio.
ADS_Consumables = ADS_Consumables or {}

local M = ADS_Consumables

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    LEVEL = 1.0,
    CLOGGING = 0.0,
    DEPOSITS = 0.0,
    BATTERY_HEALTH = 1.0
}

M.SYNC_EPSILON = 0.005

M.OIL_TIERS = {
    LIZARD = 1,
    ORIGINAL = 2,
    PREMIUM = 3,
    [1] = "LIZARD",
    [2] = "ORIGINAL",
    [3] = "PREMIUM"
}

M.FLUID_KEYS = {
    gearOil = true,
    motorOil = true,
    transmissionHydraulicOil = true,
    hydraulicOil = true,
    coolant = true,
    workUnitLubrication = true,
    chassisLubrication = true,
    loaderLubrication = true,
    hitchLubrication = true,
    ptoLubrication = true
}

M.REPLACEABLE_KEYS = {
    gearOil = true,
    motorOil = true,
    transmissionHydraulicOil = true,
    coolant = true,
    oilFilter = true,
    transmissionHydraulicOilFilter = true,
    hydraulicOil = true,
    hydraulicOilFilter = true,
    airFilter = true,
    fuelFilter = true,
    battery = true,
    workUnitLubrication = true,
    chassisLubrication = true,
    loaderLubrication = true,
    hitchLubrication = true,
    ptoLubrication = true,
    implementJointLubrication = true,
    implementBearingLubrication = true,
    implementChainLubrication = true
}

local function getHeaderProfile(spec)
    local caps = spec and spec.implementCapabilities or nil
    return caps ~= nil and caps.header or nil
end

local function getWorkingFluidCapacity(profile, key)
    if profile == nil then return 0 end
    if key == "gearOil" then return tonumber(profile.gearOilLiters) or 0 end
    if key == "hydraulicOil" then return tonumber(profile.hydraulicOilLiters) or 0 end
    return 0
end

local mowerService = {
    fluidKeys = {"gearOil"},
    noFluidKeys = {},
    greaseKeys = {"implementJointLubrication", "implementChainLubrication"},
    poweredGreaseKeys = {"implementJointLubrication", "workUnitLubrication"}
}

function mowerService.getProfile(spec)
    local caps = spec and (spec.implementCapabilities or spec.adsVehicleCapabilities)
    return caps and not caps.isADSExcluded and caps.mower or nil
end

function mowerService.getApplicable(spec, key)
    local profile = mowerService.getProfile(spec)
    if profile == nil or spec.isExcludedByPlayer then return false end
    if key == "gearOil" then return getWorkingFluidCapacity(profile, key) > 0 end
    if key == "hydraulicOil" or key == "hydraulicOilFilter" then
        return spec.implementCapabilities ~= nil and profile.hasOwnHydraulicDrive == true
            and getWorkingFluidCapacity(profile, "hydraulicOil") > 0
            and (key ~= "hydraulicOilFilter" or profile.hasHydraulicFilter == true)
    end
    if key == "implementJointLubrication" then return profile.hasJoints == true end
    if key == "implementChainLubrication" then return profile.hasChains == true end
    return key == "implementFasteners" or key == "implementBearingLubrication"
end

local headerConsumableKeys = {"gearOil", "hydraulicOil", "hydraulicOilFilter"}
local function getImplementFluidKeys(spec)
    if getHeaderProfile(spec) or mowerService.getProfile(spec) then return headerConsumableKeys end
end

local headerOilKeys = {"gearOil", "hydraulicOil"}


local standardGreaseKeys = {"implementJointLubrication", "implementBearingLubrication"}
M.IMPLEMENT_LUBRICATION_KEYS = {"implementJointLubrication", "implementBearingLubrication", "implementChainLubrication"}

-- Reserve the chain slot by machine identity, independent of drive overrides.
-- Front hoppers have a meter but no native sowing specialization.
local function getImplementLubricationKeys(vehicle)
    if getHeaderProfile(vehicle.spec_AdvancedDamageSystemImplement) ~= nil
        or mowerService.getProfile(vehicle.spec_AdvancedDamageSystemImplement) ~= nil
        or vehicle.spec_sowingMachine ~= nil or vehicle.spec_planter ~= nil
        or ADS_ImplementState.isFrontHopperModel(vehicle) then
        return M.IMPLEMENT_LUBRICATION_KEYS
    end
    return standardGreaseKeys
end
M.IMPLEMENT_FASTENERS_KEY = "implementFasteners"
M.FASTENERS_KEYS = {
    implementFasteners = true
}
M.IMPLEMENT_CONSUMABLE_KEYS = {"implementJointLubrication", "implementBearingLubrication", "implementFasteners", "implementChainLubrication",
    "gearOil", "hydraulicOil", "hydraulicOilFilter"}

local implementLubricationKeys = {}
M.LUBRICATION_KEYS = {
    workUnitLubrication = true,
    chassisLubrication = true,
    loaderLubrication = true,
    hitchLubrication = true,
    ptoLubrication = true
}
for _, key in ipairs(M.IMPLEMENT_LUBRICATION_KEYS) do
    implementLubricationKeys[key] = true
    M.LUBRICATION_KEYS[key] = true
end

-- A point exists only on a machine with the corresponding harvest mechanism.
-- Keep these IDs in wire order. The legacy work unit stays on other machines.
M.HARVEST_LUBRICATION_KEYS = {"harvestDriveLubrication", "harvestProcessingLubrication", "harvestUnloadingLubrication"}
M.HARVEST_GREASE_INDEX = {}
for i, key in ipairs(M.HARVEST_LUBRICATION_KEYS) do
    M.HARVEST_GREASE_INDEX[key] = i
    M.LUBRICATION_KEYS[key], M.REPLACEABLE_KEYS[key], M.FLUID_KEYS[key] = true, true, true
end

do
    local processors = {
        grain = "threshingSeparationUnit", rice = "threshingSeparationUnit",
        forage = "forageChoppingUnit", rootCrop = "rootCropCleaningUnit",
        vegetable = "vegetableHarvestingUnit", sugarcane = "sugarcaneChoppingUnit",
        vine = "vineShakingUnit", cotton = "cottonPickingUnit"
    }
    local outlets = {
        auger = "unloadingAuger", blower = "forageDischargeUnit", conveyor = "unloadingConveyor",
        tipper = "hopperUnloadingMechanism", module = "cottonModuleHandlingUnit"
    }

    local componentPaths = {harvestDrive = "components.harvestDrive"}
    for _, id in pairs(processors) do componentPaths[id] = "components." .. id end
    for _, id in pairs(outlets) do componentPaths[id] = "components." .. id end

    -- Grain machines share the three default icons used before a vehicle is selected.
    local greaseIcons = {
        threshingSeparationUnit = "consumables/harvestProcessingLubrication.dds",
        unloadingAuger = "consumables/harvestUnloadingLubrication.dds"
    }
    for id in pairs(componentPaths) do
        greaseIcons[id] = greaseIcons[id] or "consumables/" .. id .. "Lubrication.dds"
    end

    function M.getHarvestLubricationIcon(vehicle, key)
        return greaseIcons[M.getHarvestLubricationComponent(vehicle, key)]
    end

    local function getSplitHarvestProfile(vehicle)
        local spec = vehicle and vehicle.spec_AdvancedDamageSystem
        local caps = spec and spec.adsVehicleCapabilities
        local profile = caps and caps.harvestProfile
        if profile and caps.workUnitLubricationEnabled and (processors[profile.id] ~= nil
            or profile.hasHarvestDrive == true or profile.unloading == "conveyor") then
            return profile
        end
        return nil
    end

    function M.hasSplitHarvestGrease(vehicle)
        return getSplitHarvestProfile(vehicle) ~= nil
    end

    function M.getHarvestLubricationComponent(vehicle, key)
        local index = M.HARVEST_GREASE_INDEX[key]
        if index == nil then return nil end
        local profile = getSplitHarvestProfile(vehicle)
        if profile == nil then return nil end
        local id
        if index == 1 and profile.hasHarvestDrive ~= false then id = "harvestDrive"
        elseif index == 2 then id = processors[profile.id]
        elseif index == 3 then id = outlets[profile.unloading] end
        if id and ADS_VehicleProfile and ADS_VehicleProfile.getCatalogValue
            and ADS_VehicleProfile.getCatalogValue(vehicle, componentPaths[id]) == false then return nil end
        return id
    end
end

M.DISMANTLE_KEYS = {
    airFilter = true,
    battery = true
}

M.FIELD_FILTER_KEYS = {"oilFilter", "fuelFilter", "transmissionHydraulicOilFilter", "hydraulicOilFilter"}
local fieldFilterNameKeys = {
    oilFilter = "ads_ws_consumable_oil_filter",
    fuelFilter = "ads_ws_consumable_fuel_filter",
    transmissionHydraulicOilFilter = "ads_ws_consumable_transmission_hydraulic_filter",
    hydraulicOilFilter = "ads_ws_consumable_hydraulic_filter"
}
function M.isFieldFilter(key)
    return fieldFilterNameKeys[key] ~= nil
end

local function canTransferPart(key)
    return M.DISMANTLE_KEYS[key] == true or M.isFieldFilter(key)
end

--- Every consumable a player can take out of or fit to a vehicle as a loose
--- part (the same keys canTransferPart allows), sorted.
function M.getTransferablePartKeys()
    local keys = {}
    for key in pairs(M.DISMANTLE_KEYS) do
        keys[#keys + 1] = key
    end
    for _, key in ipairs(M.FIELD_FILTER_KEYS) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

function M.getFieldFilterNameKey(key, vehicle)
    local nameKey = fieldFilterNameKeys[key]
    if nameKey ~= nil and vehicle ~= nil then return M.getConsumableNameKey(vehicle, key, nameKey) end
    return nameKey
end

-- Why a part cannot be installed. The same rules run on the client (to
-- explain the refusal) and on the server (to validate the install).
M.PART_BLOCK_REASONS = {
    NOT_APPLICABLE = 1,
    WRONG_GRADE = 2,
    ENGINE_RUNNING = 3,
    IGNITION_ON = 4,
    NO_PERMISSION = 5,
    UNDER_SERVICE = 6,
    FOR_SALE = 7,
    CONTRACT_LOCKED = 8
}

local PART_BLOCK_TEXT_KEYS = {
    [M.PART_BLOCK_REASONS.NOT_APPLICABLE] = "ads_part_install_not_applicable",
    [M.PART_BLOCK_REASONS.WRONG_GRADE] = "ads_part_install_wrong_grade",
    [M.PART_BLOCK_REASONS.ENGINE_RUNNING] = "ads_part_install_engine_running",
    [M.PART_BLOCK_REASONS.IGNITION_ON] = "ads_part_install_ignition_on",
    [M.PART_BLOCK_REASONS.NO_PERMISSION] = "ads_part_install_no_permission",
    [M.PART_BLOCK_REASONS.UNDER_SERVICE] = "ads_part_install_under_service",
    [M.PART_BLOCK_REASONS.FOR_SALE] = "ads_ws_error_vehicleForSale",
    [M.PART_BLOCK_REASONS.CONTRACT_LOCKED] = "ads_ws_error_contractNotAuthorized"
}

-- Consumables whose last replacement time is tracked, saved and synchronized.
local REPLACEMENT_HOURS_KEYS = {
    "motorOil",
    "transmissionHydraulicOil",
    "coolant",
    "oilFilter",
    "transmissionHydraulicOilFilter",
    "airFilter",
    "fuelFilter",
    "battery",
    "workUnitLubrication",
    "chassisLubrication",
    "loaderLubrication",
    "hitchLubrication",
    "hydraulicOil",
    "hydraulicOilFilter"
}

local REPLACEMENT_HOURS_SET = {}
for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
    REPLACEMENT_HOURS_SET[consumableKey] = true
end

local MANUAL_FLUID_KEYS = {"motorOil", "transmissionHydraulicOil", "coolant", "hydraulicOil"}

M.APPLICABILITY_BY_KEY = {
    motorOil = { systemIds = { "engine" } },
    oilFilter = { systemIds = { "engine" } },
    airFilter = { systemIds = { "engine" } },
    fuelFilter = { systemIds = { "engine" } },
    transmissionHydraulicOil = { systemIds = { "transmission", "hydraulics" } },
    transmissionHydraulicOilFilter = { systemIds = { "transmission", "hydraulics" } },
    hydraulicOil = { separateHydraulicCircuit = true },
    hydraulicOilFilter = { separateHydraulicCircuit = true },
    coolant = { systemIds = { "cooling" } },
    battery = { systemIds = { "electrical" } },
    workUnitLubrication = { capability = "workUnitLubricationEnabled" },
    chassisLubrication = { capability = "frontAxleSteeringLubricationEnabled" },
    loaderLubrication = { capability = "loaderEquipmentLubricationEnabled" },
    hitchLubrication = { capability = "hitchLubricationEnabled" },
    ptoLubrication = { capability = "ptoLubricationEnabled" }
}

-- ==========================================================
--                    DEBUG CATALOG
-- ==========================================================

M.DEBUG_CATALOG = {
    {id = "motorOil", group = "engine", debugName = "Motor oil", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "engineConsumables", metrics = {"quality"}},
    {id = "engineDeposits", group = "engine", debugName = "Engine deposits", stateField = "level", stateLabel = "level", rateField = "engineDepositDeltaPerSecond", debugKey = "engineConsumables", rateIsPerSecond = true, inverted = true},
    {id = "oilFilter", group = "engine", debugName = "Oil filter", stateField = "clogging", rateField = "filterCloggingToAddPerInterval", debugKey = "engineConsumables", inverted = true},
    {id = "airIntake", group = "air", debugName = "Air intake", stateSource = "airIntakeClogging", rateField = "cloggingToAddPerInterval", debugKey = "airIntake", inverted = true, capability = "requiresBlowOut"},
    {id = "airFilter", group = "air", debugName = "Air filter", stateField = "clogging", rateField = "cloggingToAddPerInterval", debugKey = "airFilter", inverted = true},
    {id = "transmissionHydraulicOil", group = "transmission", debugName = "Trans / hydr oil", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "transmissionHydraulicConsumables", metrics = {"quality"}},
    {id = "transmissionHydraulicOilFilter", group = "transmission", debugName = "Transmission oil filter", stateField = "clogging", rateField = "filterCloggingToAddPerInterval", debugKey = "transmissionHydraulicConsumables", inverted = true},
    {id = "hydraulicOil", group = "hydraulics", debugName = "Hydraulic oil", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "hydraulicConsumables", metrics = {"quality"}},
    {id = "hydraulicOilFilter", group = "hydraulics", debugName = "Hydraulic oil filter", stateField = "clogging", rateField = "filterCloggingToAddPerInterval", debugKey = "hydraulicConsumables", inverted = true},
    {id = "fuelFilter", group = "fuel", debugName = "Fuel filter", stateField = "clogging", rateField = "cloggingToAddPerInterval", debugKey = "fuelFilter", inverted = true},
    {id = "coolant", group = "cooling", debugName = "Coolant", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "coolant", metrics = {"quality"}},
    {id = "radiator", group = "cooling", debugName = "Radiator", stateSource = "radiatorClogging", debugKey = "radiator", inverted = true, capability = "requiresBlowOut"},
    {id = "battery", group = "electrical", debugName = "Battery", stateField = "health", rateField = "healthToReducePerInterval", rateSign = -1, debugKey = "batteryConsumable"},
    {id = "workUnitLubrication", group = "lubrication", debugName = "Work-unit grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "workUnit"},
    {id = "harvestDriveLubrication", group = "lubrication", debugName = "Harvest drive grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "harvestDriveLubrication"},
    {id = "harvestProcessingLubrication", group = "lubrication", debugName = "Harvest processing grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "harvestProcessingLubrication"},
    {id = "harvestUnloadingLubrication", group = "lubrication", debugName = "Harvest unloading grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "harvestUnloadingLubrication"},
    {id = "chassisLubrication", group = "lubrication", debugName = "Chassis grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "chassis"},
    {id = "loaderLubrication", group = "lubrication", debugName = "Loader grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "loader"},
    {id = "hitchLubrication", group = "lubrication", debugName = "Hitch grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "hitch"},
    {id = "ptoLubrication", group = "lubrication", debugName = "PTO shaft grease", stateField = "level", rateField = "levelToReducePerInterval", rateSign = -1, debugKey = "pto"}
}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function sanitizeNumber(value, fallback, minValue, maxValue)
    if AdvancedDamageSystem ~= nil and AdvancedDamageSystem.sanitizeNumber ~= nil then
        return AdvancedDamageSystem.sanitizeNumber(value, fallback, minValue, maxValue)
    end

    local sanitized = tonumber(value)
    if type(sanitized) ~= "number" or sanitized ~= sanitized or sanitized == math.huge or sanitized == -math.huge then
        sanitized = tonumber(fallback) or 0
    end

    if minValue ~= nil then
        sanitized = math.max(sanitized, minValue)
    end
    if maxValue ~= nil then
        sanitized = math.min(sanitized, maxValue)
    end

    return sanitized
end

local MANUAL_FLUID_SET = {gearOil = true}
for _, consumableKey in ipairs(MANUAL_FLUID_KEYS) do
    MANUAL_FLUID_SET[consumableKey] = true
end

--- Highest level a fluid system can hold. 1.0 is the MAX mark; refillable
--- fluids (oils, coolant) can be overfilled up to FLUID_OVERFILL_MAX_LEVEL,
--- anything poured beyond that spills. Grease points stop at 1.0.
function M.getFluidLevelCeiling(consumableKey)
    if MANUAL_FLUID_SET[consumableKey] ~= true then
        return 1.0
    end
    local config = ADS_Config ~= nil and ADS_Config.CONSUMABLES or nil
    return sanitizeNumber(config ~= nil and config.FLUID_OVERFILL_MAX_LEVEL, 1.25, 1.0, 2.0)
end

local getFluidLevelCeiling = M.getFluidLevelCeiling

local function getFluidTopUpLevel()
    return math.clamp(tonumber(ADS_Config.CONSUMABLES.FLUID_TOP_UP_MAX_LEVEL) or 0.90, 0, 1)
end

--- 0 at startLevel (above MAX) .. 1 at the overfill ceiling of a fluid.
function M.getOverfillProgress(state, consumableKey, startLevel)
    if state == nil then return 0 end
    startLevel = sanitizeNumber(startLevel, 1.05, 1.0)
    local span = getFluidLevelCeiling(consumableKey) - startLevel
    if span <= 0 then return 0 end
    return math.min(math.max((sanitizeNumber(state.level, 1.0, 0) - startLevel) / span, 0), 1)
end

local function getTransmissionOverfillConfig()
    return ADS_Config.RUNTIME_STATES ~= nil and ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL or nil
end

--- Overfilled oil foams or aerates: its lubrication level drops quadratically
--- above the overfill config's START_LEVEL by up to LUBRICATION_LOSS.
local function applyOverfillLubrication(lubricationLevel, oil, consumableKey, overfill)
    if overfill == nil then return lubricationLevel end
    local progress = M.getOverfillProgress(oil, consumableKey, overfill.START_LEVEL)
    if progress <= 0 then return lubricationLevel end
    return math.clamp(lubricationLevel - sanitizeNumber(overfill.LUBRICATION_LOSS, 0.3, 0, 1) * progress * progress,
        0.01, 1.0)
end

local function getSharedOverfillConfig()
    return ADS_Config.RUNTIME_STATES ~= nil and ADS_Config.RUNTIME_STATES.SHARED_OIL_OVERFILL or nil
end

--- UTTO overfill of a vehicle: the transmission set alone beside separate
--- hydraulics; on a shared circuit the hydraulic set joins (SHARED_OIL_OVERFILL).
--- Returns the overfill config, the hydraulic config (shared circuit only).
local function getUttoOverfillConfigs(vehicle)
    local transmission = getTransmissionOverfillConfig()
    if transmission == nil or vehicle == nil or M.hasSeparateHydraulicOil(vehicle) then return transmission, nil end
    local shared, hydraulic = getSharedOverfillConfig(), ADS_Config.CONSUMABLES.HVLP_OIL_OVERFILL
    if shared == nil or hydraulic == nil then return transmission, nil end
    return {
        START_LEVEL = shared.START_LEVEL,
        EXPULSION_RATE = transmission.EXPULSION_RATE,
        LUBRICATION_LOSS = math.max(sanitizeNumber(transmission.LUBRICATION_LOSS, 0, 0, 1),
            sanitizeNumber(hydraulic.LUBRICATION_LOSS, 0, 0, 1))
    }, hydraulic
end

local function applyTransmissionOverfillLubrication(lubricationLevel, oil, vehicle)
    return applyOverfillLubrication(lubricationLevel, oil, "transmissionHydraulicOil", (getUttoOverfillConfigs(vehicle)))
end

local function applyHydraulicOverfillLubrication(lubricationLevel, oil)
    return applyOverfillLubrication(lubricationLevel, oil, "hydraulicOil", ADS_Config.CONSUMABLES.HVLP_OIL_OVERFILL)
end

--- Shared by installed and loose air filters. Keep the existing clogging field
--- as max(current, permanent), including legacy states with only that field.
function M.normalizeAirFilterState(state)
    local clogging = sanitizeNumber(state.clogging, M.DEFAULTS.CLOGGING, 0, 1)
    state.permanentClogging = sanitizeNumber(state.permanentClogging, clogging, 0, 1)
    state.clogging = math.max(clogging, state.permanentClogging)
    return state
end

--- Observable condition only; loose parts must not reveal diagnostic percentages.
function M.getVisualConditionKey(targetId, state)
    state = state or {}
    local value, goodKey, warningKey, overdueKey
    if targetId == "airFilter" then
        value = 1 - sanitizeNumber(state.clogging, M.DEFAULTS.CLOGGING, 0, 1)
        goodKey = "ads_inspection_status_clean"
        warningKey = "ads_inspection_status_filter_loading"
        overdueKey = "ads_inspection_status_filter_restricted"
    elseif targetId == "battery" then
        value = sanitizeNumber(state.health, M.DEFAULTS.BATTERY_HEALTH, 0, 1)
        goodKey = "ads_inspection_status_serviceable"
        warningKey = "ads_inspection_status_battery_oxidation"
        overdueKey = "ads_inspection_status_battery_corrosion"
    elseif state.installed ~= false then
        return "ads_inspection_status_requires_disassembly"
    end

    -- A removed part reads the same for every slot, the field filters included.
    if state.installed == false then
        return "ads_inspection_status_dismantled"
    elseif value > 0.65 then
        return goodKey
    elseif value > 0.50 then
        return warningKey
    end
    return overdueKey
end

--- Shared new/used rule for replacement counters and maintenance receipts.
function M.isUsedAirFilter(state)
    if state == nil then return false end
    local clogging = sanitizeNumber(state.clogging, M.DEFAULTS.CLOGGING, 0, 1)
    local permanentClogging = sanitizeNumber(state.permanentClogging, clogging, 0, 1)
    local usedThreshold = sanitizeNumber(ADS_Config.CONSUMABLES.AIR_FILTER_USED_CLOGGING_THRESHOLD, 0.01, 0, 1)
    return math.max(clogging, permanentClogging) >= usedThreshold
end

local function getAirFilterRemovableMultiplier()
    return sanitizeNumber(ADS_Config.CONSUMABLES.AIR_FILTER_REMOVABLE_CLOGGING_MULTIPLIER, 2.0, 1.0)
end

-- A repair contract vehicle before the customer's approval: hands-on work
-- (fluids, grease, parts, blowing out) waits; inspections stay possible.
local function isContractWorkLocked(vehicle)
    return ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle)
end

local function protectServiceFromSetup(vehicle)
    if vehicle ~= nil and g_currentMission ~= nil and g_currentMission.adsInitialSetup ~= nil then
        g_currentMission.adsInitialSetup.vehicles[vehicle] = nil
    end
end

local function canRaiseDirtyFlag(vehicle, spec)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and spec.adsDirtyFlag_consumables ~= nil
end

local function syncFloatChanged(firstValue, secondValue, epsilon)
    local first = sanitizeNumber(firstValue, 0)
    local second = sanitizeNumber(secondValue, 0)
    return math.abs(first - second) > (epsilon or 0)
end

local function syncReplacementHoursChanged(syncValue, currentValue)
    if (syncValue == nil) ~= (currentValue == nil) then
        return true
    end
    return syncFloatChanged(syncValue, currentValue, M.SYNC_EPSILON)
end

local function normalizeOilTier(tier)
    if tier == nil then
        return "ORIGINAL"
    end
    local normalized = string.upper(tostring(tier))
    if M.OIL_TIERS[normalized] ~= nil then
        return normalized
    end
    return "ORIGINAL"
end

local function getOilTierRank(tier)
    local normalized = normalizeOilTier(tier)
    return M.OIL_TIERS[normalized] or 2
end

-- Tier index is the persisted representation: snapshots store only numeric
-- fields, so the string tier is written as its OIL_TIERS index and resolved
-- back through getTierByIndex when history is displayed.
function M.getTierIndex(tier)
    if tier == nil then
        return nil
    end
    return M.OIL_TIERS[string.upper(tostring(tier))]
end

function M.getTierByIndex(tierIndex)
    local numericIndex = tonumber(tierIndex)
    if numericIndex == nil then
        return nil
    end
    return M.OIL_TIERS[math.floor(numericIndex)]
end

-- Resolves the tier of a live, confirmed, or snapshot consumable state.
function M.getStateTier(state)
    if type(state) ~= "table" then
        return nil
    end
    local tierIndex = M.getTierIndex(state.tier)
    if tierIndex ~= nil then
        return M.OIL_TIERS[tierIndex]
    end
    return M.getTierByIndex(state.tierIndex)
end

local function createOilState(replacementHours)
    return {
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL,
        tier = "ORIGINAL",
        manualReplacementPending = false,
        lastReplacementDate = nil,
        lastReplacementOperatingHours = replacementHours
    }
end

local function createEngineDepositsState()
    return {
        level = M.DEFAULTS.DEPOSITS
    }
end

local function createCoolantState()
    return {
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL,
        tier = "ORIGINAL",
        manualReplacementPending = false,
        lastReplacementDate = nil,
        lastReplacementOperatingHours = nil
    }
end

local function createFilterState(replacementHours)
    return {
        clogging = M.DEFAULTS.CLOGGING,
        tier = "ORIGINAL",
        installed = true,
        lastReplacementDate = nil,
        lastReplacementOperatingHours = replacementHours
    }
end

local function createAirFilterState()
    local state = createFilterState()
    state.permanentClogging = M.DEFAULTS.CLOGGING
    return state
end

local function createBatteryState()
    return {
        health = M.DEFAULTS.BATTERY_HEALTH,
        tier = "ORIGINAL",
        installed = true,
        lastReplacementDate = nil,
        lastReplacementOperatingHours = nil
    }
end

-- Grease in a lubrication point: greaseShares holds the share of every
-- grease type (the cartridge slots: LIZARD universal, ORIGINAL heavy-duty
-- MoS2, PREMIUM bearing grease, CONSUMABLES.GREASE_TYPES). Added grease mixes
-- by volume; fresh grease pumped into a full point pushes the old out. tier
-- is the type with the largest share, kept for the tier badges.
M.GREASE_TYPES = {"LIZARD", "ORIGINAL", "PREMIUM"}
local GREASE_DEFAULT_TYPE = "ORIGINAL"
local GREASE_PURE_SHARE = 0.9999

-- Lubrication points in savegame and stream order of their grease shares.
local GREASE_POINT_KEYS = {
    "workUnitLubrication",
    "chassisLubrication",
    "loaderLubrication",
    "hitchLubrication"
}

-- Optional points share the presence-tagged stream tail. Clients can read
-- it before resolving the vehicle profile. Keep the order stable.
local OPTIONAL_GREASE_KEYS = {unpack(M.HARVEST_LUBRICATION_KEYS)}
OPTIONAL_GREASE_KEYS[#OPTIONAL_GREASE_KEYS + 1] = "ptoLubrication"

local function hasOptionalGreasePoint(vehicle, key)
    if key == "ptoLubrication" then
        local caps = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities
        return caps ~= nil and caps.ptoLubricationEnabled == true
    end
    return M.getHarvestLubricationComponent(vehicle, key) ~= nil
end

-- Savegame attribute of the share of each grease type.
local GREASE_SHARE_ATTRIBUTES = {
    LIZARD = "greaseLizard",
    ORIGINAL = "greaseOriginal",
    PREMIUM = "greasePremium"
}

local function normalizeGreaseType(greaseType)
    local normalized = greaseType ~= nil and string.upper(tostring(greaseType)) or nil
    for _, knownType in ipairs(M.GREASE_TYPES) do
        if knownType == normalized then
            return knownType
        end
    end
    return GREASE_DEFAULT_TYPE
end

local function createGreaseShares(greaseType)
    local shares = {}
    for _, knownType in ipairs(M.GREASE_TYPES) do
        shares[knownType] = 0
    end
    shares[normalizeGreaseType(greaseType)] = 1
    return shares
end

--- A copy of the shares that sums to 1, or the pure fallback type.
local function normalizeGreaseShares(shares, fallbackType)
    if type(shares) ~= "table" then
        return createGreaseShares(fallbackType)
    end
    local total = 0
    for _, knownType in ipairs(M.GREASE_TYPES) do
        total = total + math.max(tonumber(shares[knownType]) or 0, 0)
    end
    if total <= 0.0001 then
        return createGreaseShares(fallbackType)
    end
    local normalized = {}
    for _, knownType in ipairs(M.GREASE_TYPES) do
        normalized[knownType] = math.max(tonumber(shares[knownType]) or 0, 0) / total
    end
    return normalized
end

-- Savegames before grease types held a score from 1 (Lizard) to 3
-- (Premium): it splits between the two neighbouring slots.
local function getGreaseSharesFromScore(score)
    local clamped = sanitizeNumber(score, 2, 1, 3)
    local lowerRank = math.min(math.floor(clamped), 2)
    local upperShare = clamped - lowerRank
    local shares = createGreaseShares(M.GREASE_TYPES[lowerRank])
    shares[M.GREASE_TYPES[lowerRank]] = 1 - upperShare
    shares[M.GREASE_TYPES[lowerRank + 1]] = upperShare
    return shares
end

local function getDominantGreaseType(shares)
    local dominantType, dominantShare = GREASE_DEFAULT_TYPE, -1
    for _, knownType in ipairs(M.GREASE_TYPES) do
        local share = tonumber(shares ~= nil and shares[knownType]) or 0
        if share > dominantShare + 0.0001 then
            dominantType, dominantShare = knownType, share
        end
    end
    return dominantType
end

--- Grease type the factory fills and the workshop uses by default for a
--- lubrication point (CONSUMABLES.GREASE_RECOMMENDED_TYPES).
function M.getRecommendedGreaseType(consumableKey, vehicle)
    -- Fixed compatibility code for existing tool messages and work orders only.
    if consumableKey == "implementChainLubrication" then return "PREMIUM" end
    local consumables = ADS_Config ~= nil and ADS_Config.CONSUMABLES or nil
    local component = M.getHarvestLubricationComponent(vehicle, consumableKey)
    if component ~= nil then return consumables.HARVEST_GREASE.GROUPS[component].tier end
    local recommended = consumables ~= nil and consumables.GREASE_RECOMMENDED_TYPES or nil
    return normalizeGreaseType(recommended ~= nil and recommended[consumableKey] or nil)
end

local function setGreaseShares(state, shares)
    state.greaseShares = normalizeGreaseShares(shares, state.tier)
    state.tier = getDominantGreaseType(state.greaseShares)
end

local function createLubricationState(consumableKey, vehicle)
    local greaseType = M.getRecommendedGreaseType(consumableKey, vehicle)
    return {
        level = M.DEFAULTS.LEVEL,
        greaseShares = createGreaseShares(greaseType),
        tier = greaseType,
        lastReplacementDate = nil,
        lastReplacementOperatingHours = nil
    }
end

function mowerService.ensureSlots(spec, consumables)
    if mowerService.getProfile(spec) == nil or spec.isExcludedByPlayer then return end
    if mowerService.getApplicable(spec, "gearOil") then
        consumables.gearOil = consumables.gearOil or createOilState(0)
    else
        consumables.gearOil = nil
    end
    if spec.implementCapabilities ~= nil then
        if mowerService.getApplicable(spec, "hydraulicOil") then
            consumables.hydraulicOil = consumables.hydraulicOil or createOilState(0)
        else
            consumables.hydraulicOil = nil
        end
        if mowerService.getApplicable(spec, "hydraulicOilFilter") then
            consumables.hydraulicOilFilter = consumables.hydraulicOilFilter or createFilterState(0)
        else
            consumables.hydraulicOilFilter = nil
        end
        return
    end
    if mowerService.getApplicable(spec, "implementJointLubrication") then
        consumables.implementJointLubrication = consumables.implementJointLubrication
            or createLubricationState("implementJointLubrication")
    else
        consumables.implementJointLubrication = nil
    end
    if mowerService.getApplicable(spec, "implementChainLubrication") then
        consumables.implementChainLubrication = consumables.implementChainLubrication or {level = 1}
    else
        consumables.implementChainLubrication = nil
    end
    consumables.implementFasteners = consumables.implementFasteners or {level = 1}
end

local function createConsumablesState(vehicle)
    local result = {
        motorOil = createOilState(),
        engineDeposits = createEngineDepositsState(),
        transmissionHydraulicOil = createOilState(),
        coolant = createCoolantState(),
        oilFilter = createFilterState(),
        transmissionHydraulicOilFilter = createFilterState(),
        hydraulicOil = createOilState(),
        hydraulicOilFilter = createFilterState(),
        airFilter = createAirFilterState(),
        fuelFilter = createFilterState(),
        battery = createBatteryState(),
        workUnitLubrication = createLubricationState("workUnitLubrication"),
        chassisLubrication = createLubricationState("chassisLubrication"),
        loaderLubrication = createLubricationState("loaderLubrication"),
        hitchLubrication = createLubricationState("hitchLubrication")
    }
    if vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities ~= nil then
        for _, key in ipairs(OPTIONAL_GREASE_KEYS) do
            if hasOptionalGreasePoint(vehicle, key) then
                result[key] = createLubricationState(key, vehicle)
            end
        end
    end
    mowerService.ensureSlots(vehicle.spec_AdvancedDamageSystem, result)
    return result
end

local function createImplementConsumablesState()
    return {
        implementJointLubrication = createLubricationState("implementJointLubrication"),
        implementBearingLubrication = createLubricationState("implementBearingLubrication"),
        implementChainLubrication = {level = M.DEFAULTS.LEVEL},
        implementFasteners = {
            level = M.DEFAULTS.LEVEL,
            lastReplacementOperatingHours = nil
        }
    }
end

local function normalizeImplementLevel(state, defaultState)
    state.level = sanitizeNumber(state.level, defaultState.level, 0, 1)
    if state.lastReplacementOperatingHours ~= nil then
        state.lastReplacementOperatingHours = math.max(tonumber(state.lastReplacementOperatingHours) or 0, 0)
    end
end

local function normalizeLubricationState(state, defaultState)
    normalizeImplementLevel(state, defaultState)
    if defaultState.greaseShares == nil then
        state.greaseScore, state.greaseShares, state.tier = nil, nil, nil
        return
    end
    if state.greaseShares == nil and state.greaseScore ~= nil then
        state.greaseShares = getGreaseSharesFromScore(state.greaseScore)
    end
    state.greaseScore = nil
    state.greaseShares = normalizeGreaseShares(state.greaseShares, state.tier or defaultState.tier)
    state.tier = getDominantGreaseType(state.greaseShares)
end

local function ensureImplementFluidSlots(spec)
    local consumables = spec.consumables
    mowerService.ensureSlots(spec, consumables)
    local profile = getHeaderProfile(spec)
    if profile == nil then return end
    -- Factory fills and filters start their service counter at zero hours.
    for _, key in ipairs(headerOilKeys) do
        if getWorkingFluidCapacity(profile, key) > 0 then
            consumables[key] = consumables[key] or createOilState(0)
        end
    end
    if getWorkingFluidCapacity(profile, "hydraulicOil") > 0 and profile.hasHydraulicFilter then
        consumables.hydraulicOilFilter = consumables.hydraulicOilFilter or createFilterState(0)
    end
end

local function ensureImplementConsumables(spec, normalize)
    if not normalize and spec.consumables ~= nil and spec.consumables.implementChainLubrication ~= nil then
        return spec.consumables
    end
    local defaults = createImplementConsumablesState()
    spec.consumables = spec.consumables or defaults
    for _, key in ipairs(M.IMPLEMENT_LUBRICATION_KEYS) do
        spec.consumables[key] = spec.consumables[key] or defaults[key]
        normalizeLubricationState(spec.consumables[key], defaults[key])
    end
    spec.consumables[M.IMPLEMENT_FASTENERS_KEY] =
        spec.consumables[M.IMPLEMENT_FASTENERS_KEY] or defaults[M.IMPLEMENT_FASTENERS_KEY]
    normalizeImplementLevel(
        spec.consumables[M.IMPLEMENT_FASTENERS_KEY],
        defaults[M.IMPLEMENT_FASTENERS_KEY]
    )
    ensureImplementFluidSlots(spec)
    return spec.consumables
end

local IMPLEMENT_LUBRICATION_DEBUG_KEYS = {
    implementJointLubrication = "implementJoint",
    implementChainLubrication = "implementChain",
    implementBearingLubrication = "implementBearing"
}

local function createLubricationPointDebugData()
    return {
        baseRate = 0.0,
        envMultiplier = 1.0,
        activeMultiplier = 1.0,
        totalMultiplier = 1.0,
        isUnderRoof = false,
        isWet = false,
        isActive = false,
        levelToReduce = 0.0,
        levelToReducePerInterval = 0.0,
        level = M.DEFAULTS.LEVEL
    }
end

local function ensureImplementDebugData(spec)
    spec.debugData = spec.debugData or {}
    spec.debugData.lubricationPoints = spec.debugData.lubricationPoints or {}
    for _, debugKey in pairs(IMPLEMENT_LUBRICATION_DEBUG_KEYS) do
        spec.debugData.lubricationPoints[debugKey] =
            spec.debugData.lubricationPoints[debugKey] or createLubricationPointDebugData()
    end
    spec.debugData.implementFasteners =
        spec.debugData.implementFasteners or createLubricationPointDebugData()
end

local function isImplementFastenersApplicable(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or vehicle.isDeleted == true or spec.isExcludedByPlayer == true then
        return false
    end
    if getHeaderProfile(spec) ~= nil or mowerService.getApplicable(spec, M.IMPLEMENT_FASTENERS_KEY) then return true end
    if spec.implementCapabilities ~= nil and spec.implementCapabilities.seeding ~= nil then return true end
    if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedTillageImplement ~= nil then
        return ADS_ImplementState.isSupportedTillageImplement(vehicle) == true
    end
    local caps = spec.implementCapabilities
    return caps ~= nil and caps.tillageProfile ~= nil and caps.tillageProfile ~= "none"
end

local function isImplementLubricationPointApplicable(vehicle, consumableKey)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or not implementLubricationKeys[consumableKey]
        or vehicle.isDeleted == true or spec.isExcludedByPlayer == true then
        return false
    end
    if mowerService.getProfile(spec) ~= nil then return mowerService.getApplicable(spec, consumableKey) end
    local caps = spec.implementCapabilities
    local header = getHeaderProfile(spec)
    if header ~= nil then
        return consumableKey == "implementBearingLubrication"
            or (consumableKey == "implementJointLubrication" and header.hasJoints == true)
            or (consumableKey == "implementChainLubrication" and header.hasChains == true)
    end
    if caps ~= nil and caps.isTractorFrontLoader == true then
        return consumableKey == "implementJointLubrication"
    end
    if consumableKey == "implementChainLubrication" then
        return ADS_ImplementState.hasMechanicalSeedMeterDrive(caps)
    end
    if ADS_ServicePoints ~= nil and ADS_ServicePoints.getLubricationPointOffset ~= nil then
        return ADS_ServicePoints.getLubricationPointOffset(vehicle, consumableKey) ~= nil
    end
    if caps == nil or (caps.seeding == nil and (caps.tillageProfile == nil or caps.tillageProfile == "none")) then
        return false
    end
    if consumableKey == "implementBearingLubrication" then
        return caps.hasRotatingSoilBearings == true
    end
    if caps.hasJointLubrication ~= nil then
        return caps.hasJointLubrication == true
    end
    local plow = vehicle.spec_plow
    return caps.hasFoldable == true or (plow ~= nil and plow.rotationPart ~= nil and plow.rotationPart.turnAnimation ~= nil)
end

-- Supported points and their debug readings. ADS_ServicePoints resolves
-- the marker and reach of each individual grease fitting.
local LUBRICATION_POINTS = {
    {consumableKey = "harvestDriveLubrication", debugKey = "harvestDriveLubrication"},
    {consumableKey = "harvestProcessingLubrication", debugKey = "harvestProcessingLubrication"},
    {consumableKey = "harvestUnloadingLubrication", debugKey = "harvestUnloadingLubrication"},
    {
        capability = "workUnitLubricationEnabled",
        consumableKey = "workUnitLubrication",
        debugKey = "workUnit"
    },
    {
        capability = "frontAxleSteeringLubricationEnabled",
        consumableKey = "chassisLubrication",
        debugKey = "chassis"
    },
    {
        capability = "loaderEquipmentLubricationEnabled",
        consumableKey = "loaderLubrication",
        debugKey = "loader"
    },
    {
        capability = "hitchLubricationEnabled",
        consumableKey = "hitchLubrication",
        debugKey = "hitch"
    },
    {
        capability = "ptoLubricationEnabled",
        consumableKey = "ptoLubrication",
        debugKey = "pto"
    }
}

-- ----------------------------------------------------------
--                   ENGINE OIL PRESSURE
-- ----------------------------------------------------------

-- Wear and failure describe the same pump. Use the larger loss once.
-- Foaming and other independent film losses stay outside the pressure curve.
function M.getEngineOilModifiers(vehicle, preview)
    local perf = ADS_VehiclePerformance
    local effect = perf and perf.resolveEffect
        and perf.resolveEffect(vehicle, "ENGINE_LUBRICATION_LEVEL_MODIFIER", preview)
    if effect == nil then return 1, 0 end
    if effect.contributions == nil then return 1, effect.value or 0 end
    local delivery, modifier = 1, 0
    for _, entry in ipairs(effect.contributions) do
        local source = entry.source
        if source.breakdownId == "ENGINE_OIL_PUMP_FAILURE"
            or (source.kind == "wear" and source.componentId == "engineOilPump") then
            delivery = math.min(delivery, 1 + entry.value)
        elseif not preview or source.breakdownId ~= "MOTOR_OIL_OVERFILL" then
            modifier = modifier + entry.value
        end
    end
    return math.max(0, delivery), math.clamp(modifier, -1, 0)
end

function M.resetEngineOilPressure(spec)
    spec.engineOilPressureBar, spec.engineOilPressureFactor = 0, 0
    spec.engineOilPressureSampled = false
    spec.engineOilPressureRatio, spec.engineOilPressureStartMs = nil, nil
    spec.engineOilFullPickupRatio = nil
end

function M.isEngineOilPressureActive(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    return spec ~= nil and spec.engineOilPressureSampled == true and spec.engineOilPressureRatio ~= nil
end

-- Keep the unclipped margin for lubrication above the warning threshold.
-- The gauge and the starvation effects still use the same physical sample.
local function oilPressurePoint(level, delivery, motor, rpm, temperature)
    local c = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE
    local idle = motor and math.max(motor.minRpm or 0, 1) or 1
    local speed = motor and math.clamp((rpm - idle) / math.max(1, (motor.maxRpm or 0) - idle), 0, 1) or 1
    local rotation = motor and math.min(1, rpm / idle) or 1
    local nominal = c.WARM_IDLE_BAR + speed * (c.WARM_RATED_BAR - c.WARM_IDLE_BAR)
    local required = c.MIN_IDLE_BAR + speed * (c.MIN_RATED_BAR - c.MIN_IDLE_BAR)
    temperature = sanitizeNumber(temperature, c.WARM_C, c.COLD_C, c.HOT_C)
    local viscosity
    if temperature < c.WARM_C then
        local cold = (c.WARM_C - temperature) / (c.WARM_C - c.COLD_C)
        viscosity = 1 + (c.COLD_MULTIPLIER - 1) * cold * cold
    else
        local hot = (temperature - c.WARM_C) / (c.HOT_C - c.WARM_C)
        viscosity = 1 + (c.HOT_MULTIPLIER - 1) * hot
    end
    local fill = sanitizeNumber(level, 1, 0, c.FULL_PICKUP_LEVEL) / c.FULL_PICKUP_LEVEL
    local pickup = fill * fill * (3 - 2 * fill)
    local fullPressure = nominal * viscosity * rotation * delivery
    local capped = math.min(c.RELIEF_BAR, fullPressure)
    if temperature < c.WARM_C then
        -- Only the cold increment scales with pickup squared. The warm
        -- contribution already accounts for reduced supply once.
        local base = math.min(capped, nominal * rotation * delivery)
        local pressure = pickup * (base + (capped - base) * pickup)
        return pressure / required, pressure, fullPressure / required, capped / required, base / required
    end
    local pressure = math.min(c.RELIEF_BAR, fullPressure * pickup)
    return pressure / required, pressure, fullPressure / required, capped / required
end

-- Service and Test Lab previews use warm rated speed when parked.
-- Never publish this estimate as a real pressure or arm a failure with it.
function M.previewEngineOilPressure(vehicle, level, delivery)
    local motor = M.isEngineOilPressureActive(vehicle) and vehicle.getMotor and vehicle:getMotor()
    if not motor then return oilPressurePoint(level, delivery) end
    return oilPressurePoint(level, delivery, motor, sanitizeNumber(motor.lastMotorRpm, 0, 0),
        vehicle.spec_AdvancedDamageSystem.engineTemperature)
end

-- Sample on the existing runtime timer. A real pressure drop after startup
-- stays actionable even when the shaft falls back below idle.
function M.updateEngineOilPressure(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    local oil = spec.consumables and spec.consumables.motorOil
    if oil == nil or not vehicle:getIsMotorStarted() then
        M.resetEngineOilPressure(spec)
        return
    end
    local motor = vehicle.getMotor and vehicle:getMotor()
    local rpm = motor and sanitizeNumber(motor.lastMotorRpm, 0, 0) or 0
    if rpm == 0 then
        M.resetEngineOilPressure(spec)
        return
    end
    local idle = math.max(motor.minRpm or 0, 1)
    local delivery, modifier = M.getEngineOilModifiers(vehicle)
    -- The wear tick can run later, after RPM, temperature or pump output changed.
    local ratio, pressure, _, fullPickup = oilPressurePoint(oil.level, delivery, motor, rpm, spec.engineTemperature)
    spec.engineOilFullPickupRatio = fullPickup
    spec.engineOilPressureBar = pressure
    spec.engineOilPressureFactor = math.min(ratio, 1)
    spec.engineOilPressureSampled = true

    local c = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE
    local starter = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
    local starting = spec.isCranking or (starter and (starter.status == "CRANKING" or starter.status == "PASSED"))
        or (MotorState and vehicle.getMotorState and vehicle:getMotorState() == MotorState.STARTING)
    if starting then
        spec.engineOilPressureStartMs, spec.engineOilPressureRatio = nil, nil
    elseif spec.engineOilPressureRatio == nil and rpm < idle * c.STARTUP_IDLE_RATIO then
        spec.engineOilPressureStartMs = (spec.engineOilPressureStartMs or 0) + (dt or 0)
        if spec.engineOilPressureStartMs >= c.STARTUP_LIMIT_MS then spec.engineOilPressureRatio = ratio end
    else
        spec.engineOilPressureRatio = ratio
    end
    spec.engineLubricationLevel = M.calculateOilLubrication(vehicle, "motorOil", oil, modifier,
        spec.engineOilPressureRatio or c.FULL_PROTECTION_RATIO)
end

-- ----------------------------------------------------------
--                      OIL LUBRICATION
-- ----------------------------------------------------------

local function normalizeLowerIsWorse(value, sourceThreshold, normalizedThreshold)
    value = sanitizeNumber(value, M.DEFAULTS.LEVEL, 0.0, 1.0)
    sourceThreshold = sanitizeNumber(sourceThreshold, 0.5, 0.0001, 0.9999)
    normalizedThreshold = sanitizeNumber(normalizedThreshold, 0.5, 0.0001, 0.9999)

    if value < sourceThreshold then
        return normalizedThreshold * value / sourceThreshold
    end

    return normalizedThreshold
        + (1.0 - normalizedThreshold) * (value - sourceThreshold) / (1.0 - sourceThreshold)
end

local function calculateOilLubricationLevel(
    oilState,
    lowLevelThreshold,
    badQualityThreshold,
    badLubricationThreshold
)
    local oil = oilState or {}
    local levelState = normalizeLowerIsWorse(
        oil.level,
        lowLevelThreshold,
        badLubricationThreshold
    )
    local qualityState = normalizeLowerIsWorse(
        oil.quality,
        badQualityThreshold,
        badLubricationThreshold
    )
    return math.min(levelState, qualityState), levelState, qualityState
end

local function oilThresholds(key)
    local C = ADS_Config.CONSUMABLES
    if key == "motorOil" then
        return C.MOTOR_OIL_LOW_LEVEL_THRESHOLD, C.MOTOR_OIL_BAD_QUALITY_THRESHOLD,
            C.MOTOR_OIL_BAD_LUBRICATION_THRESHOLD
    elseif key == "transmissionHydraulicOil" then
        return C.HYDRAULIC_OIL_LOW_LEVEL_THRESHOLD, C.HYDRAULIC_OIL_BAD_QUALITY_THRESHOLD,
            C.HYDRAULIC_OIL_BAD_LUBRICATION_THRESHOLD
    end
    return C.HVLP_OIL_LOW_LEVEL_THRESHOLD, C.HVLP_OIL_BAD_QUALITY_THRESHOLD,
        C.HVLP_OIL_BAD_LUBRICATION_THRESHOLD
end

-- Swapping the two breakpoints inverts the piecewise linear oil curve.
function M.getOilInputsForLubrication(key, target, vehicle, delivery)
    local level, quality, lubrication = oilThresholds(key)
    if key == "motorOil" then
        local c = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE
        local ratio = target <= lubrication and target / lubrication
            or 1 + (target - lubrication) / (1 - lubrication) * (c.FULL_PROTECTION_RATIO - 1)
        local maximum, _, unrestricted, _, base = M.previewEngineOilPressure(vehicle, c.FULL_PICKUP_LEVEL, delivery or 1)
        local requiredLevel
        if ratio <= maximum and unrestricted > 0 then
            local pickup
            if base ~= nil then
                -- Solve the cold pressure quadratic before inverting smoothstep.
                -- This root stays stable as the cold increment tends to zero.
                pickup = 2 * ratio / (base + math.sqrt(base * base + 4 * (maximum - base) * ratio))
            else
                pickup = ratio / unrestricted
            end
            pickup = math.clamp(pickup, 0, 1)
            requiredLevel = c.FULL_PICKUP_LEVEL * (0.5 - math.sin(math.asin(1 - 2 * pickup) / 3))
        end
        return requiredLevel, normalizeLowerIsWorse(target, lubrication, quality)
    end
    return normalizeLowerIsWorse(target, lubrication, level),
        normalizeLowerIsWorse(target, lubrication, quality)
end

-- Pump delivery is already reflected in pressure. The remaining modifier
-- covers overfill and any independent film losses.
function M.calculateOilLubrication(vehicle, key, oil, modifier, pressureRatio)
    if key == "motorOil" then
        local c = ADS_Config.CONSUMABLES
        local threshold = c.MOTOR_OIL_BAD_LUBRICATION_THRESHOLD
        local full = c.MOTOR_OIL_PRESSURE.FULL_PROTECTION_RATIO
        local ratio = pressureRatio or M.previewEngineOilPressure(vehicle, oil and oil.level, 1)
        local supply = ratio <= 1 and threshold * ratio
            or math.min(1, threshold + (1 - threshold) * (ratio - 1) / (full - 1))
        local quality = normalizeLowerIsWorse(oil and oil.quality, c.MOTOR_OIL_BAD_QUALITY_THRESHOLD, threshold)
        local base = math.min(supply, quality)
        return math.clamp(base + (modifier or 0), 0, 1), supply, quality, base
    end
    local base, level, quality = calculateOilLubricationLevel(oil, oilThresholds(key))
    local value
    if key == "transmissionHydraulicOil" then
        value = applyTransmissionOverfillLubrication(base, oil, vehicle)
    elseif key == "hydraulicOil" then
        value = applyHydraulicOverfillLubrication(base, oil)
    else
        value = base
    end
    return value, level, quality, base
end

local function updateDerivedOilState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil then
        return
    end

    local consumables = spec.consumables
    local delivery, lubricationModifier = M.getEngineOilModifiers(vehicle)
    local ratio = spec.engineOilPressureRatio
    if ratio == nil then
        ratio = spec.engineOilPressureSampled and ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.FULL_PROTECTION_RATIO
            or M.previewEngineOilPressure(vehicle, consumables.motorOil and consumables.motorOil.level, delivery)
    end

    local levelState, qualityState, baseEngineLubricationLevel
    spec.engineLubricationLevel, levelState, qualityState, baseEngineLubricationLevel =
        M.calculateOilLubrication(vehicle, "motorOil", consumables.motorOil, lubricationModifier, ratio)
    spec.transmissionHydraulicLubricationLevel =
        M.calculateOilLubrication(vehicle, "transmissionHydraulicOil", consumables.transmissionHydraulicOil)
    spec.hydraulicLubricationLevel = M.calculateOilLubrication(vehicle, "hydraulicOil", consumables.hydraulicOil)

    local dbg = spec.debugData ~= nil and spec.debugData.engineConsumables or nil
    if dbg ~= nil then
        dbg.engineLubricationBaseLevel = baseEngineLubricationLevel
        dbg.engineLubricationModifier = lubricationModifier
        dbg.engineLubricationLevel = spec.engineLubricationLevel
    end
    return levelState, qualityState
end

--- Engine air supply follows the worse of the air filter and the air intake;
--- without an installed filter only the intake restricts it.
function M.calculateAirSupply(airFilter, intakeClogging)
    local effectiveFilterClogging = airFilter ~= nil and airFilter.installed ~= false
        and sanitizeNumber(airFilter.clogging, 0, 0, 1)
        or 0
    return math.clamp(
        1.0 - math.max(effectiveFilterClogging, sanitizeNumber(intakeClogging, 0, 0, 1)),
        0.0,
        1.0
    )
end

local function updateEngineAirSupplyLevel(spec)
    local airFilter = spec.consumables ~= nil and spec.consumables.airFilter or nil
    if airFilter ~= nil then M.normalizeAirFilterState(airFilter) end
    spec.engineAirSupplyLevel = M.calculateAirSupply(airFilter, spec.airIntakeClogging)
end

local function createAirIntakeDebugData()
    return {
        dust = 0.0,
        debris = 0.0,
        mud = 0.0,
        externalSource = 0.0,
        engineAirflow = 0.0,
        rpmRatio = 0.0,
        motorLoad = 0.0,
        ramAir = 0.0,
        internalMultiplier = 0.0,
        cloggingSpeed = 1.0,
        totalMultiplier = 0.0,
        cloggingToAdd = 0.0,
        cloggingToAddPerInterval = 0.0,
        ratePerHour = 0.0
    }
end

local function createAirFilterDebugData()
    return {
        airFilterTier = "ORIGINAL",
        tierCloggingMultiplier = 1.0,
        removableMultiplier = 2.0,
        installed = true,
        dust = 0.0,
        debris = 0.0,
        mud = 0.0,
        externalSource = 0.0,
        rpmRatio = 0.0,
        motorLoad = 0.0,
        internalMultiplier = 0.0,
        totalMultiplier = 0.0,
        cloggingToAdd = 0.0,
        cloggingToAddPerInterval = 0.0,
        ratePerHour = 0.0,
        permanentCloggingToAdd = 0.0,
        permanentCloggingToAddPerInterval = 0.0,
        permanentRatePerHour = 0.0,
        airFilterClogging = 0.0,
        permanentClogging = 0.0
    }
end

local function createFuelFilterDebugData()
    return {
        fuelFilterTier = "ORIGINAL",
        tierCloggingMultiplier = 1.0,
        currentFuelUsageRatio = 0.0,
        consumptionFactor = 0.0,
        consumptionInfluence = 0.0,
        totalMultiplier = 1.0,
        cloggingToAdd = 0.0,
        cloggingToAddPerInterval = 0.0,
        fuelFilterClogging = 0.0
    }
end

local function createCoolantDebugData()
    return {
        coolantTier = "ORIGINAL",
        level = M.DEFAULTS.LEVEL,
        quality = M.DEFAULTS.LEVEL,
        qualityMultiplier = 1.0,
        engineTemperature = 0.0,
        boilCurve = 0.0,
        boilInfluence = 0.0,
        radiatorLeakRate = 0.0,
        levelLossRate = 0.0,
        levelToReduce = 0.0,
        qualityToReduce = 0.0,
        levelToReducePerInterval = 0.0,
        qualityToReducePerInterval = 0.0
    }
end

local function createBatteryConsumableDebugData()
    return {
        tier = "ORIGINAL",
        tierDegradationMult = 1.0,
        tierDeepDischargeMult = 1.0,
        tierVibrationMult = 1.0,
        isActive = false,
        baseDegradationRate = 0.0,
        dtMultiplier = 0.0,
        health = M.DEFAULTS.BATTERY_HEALTH,
        soc = 1.0,
        batteryTempC = 0.0,
        deepDischargeCurve = 0.0,
        deepDischargeMultiplier = 1.0,
        vibrationRaw = 0.0,
        vibrationSignal = 0.0,
        vibrationFieldMultiplier = 1.0,
        vibrationCurve = 0.0,
        vibrationInfluence = 0.0,
        overheatCurve = 0.0,
        overheatInfluence = 0.0,
        totalMultiplier = 1.0,
        healthToReduce = 0.0,
        healthToReducePerInterval = 0.0
    }
end

local function createRadiatorDebugData()
    return {
        dust = 0.0,
        debris = 0.0,
        mud = 0.0,
        externalSource = 0.0,
        fanSpeed = 0.0,
        ramAir = 0.0,
        internalMultiplier = 0.0,
        cloggingSpeed = 1.0,
        totalMultiplier = 0.0,
        cloggingToAdd = 0.0,
        cloggingToAddPerInterval = 0.0,
        ratePerHour = 0.0
    }
end

local function createFieldInspectionState()
    return {
        isActive = false,
        elapsedTime = 0,
        duration = 0,
        targetNode = nil,
        targetVehicle = nil,
        wasSoundStarted = false
    }
end

local function ensureDebugData(spec)
    spec.debugData = spec.debugData or {}
    spec.debugData.engineConsumables = spec.debugData.engineConsumables or {}
    spec.debugData.transmissionHydraulicConsumables =
        spec.debugData.transmissionHydraulicConsumables or {}
    spec.debugData.hydraulicConsumables = spec.debugData.hydraulicConsumables or {}
    spec.debugData.airIntake = spec.debugData.airIntake or createAirIntakeDebugData()
    spec.debugData.airFilter = spec.debugData.airFilter or createAirFilterDebugData()
    spec.debugData.fuelFilter = spec.debugData.fuelFilter or createFuelFilterDebugData()
    spec.debugData.coolant = spec.debugData.coolant or createCoolantDebugData()
    spec.debugData.batteryConsumable =
        spec.debugData.batteryConsumable or createBatteryConsumableDebugData()
    spec.debugData.radiator = spec.debugData.radiator or createRadiatorDebugData()
    spec.debugData.lubricationPoints = spec.debugData.lubricationPoints or {}
    for _, point in ipairs(LUBRICATION_POINTS) do
        spec.debugData.lubricationPoints[point.debugKey] =
            spec.debugData.lubricationPoints[point.debugKey] or createLubricationPointDebugData()
    end
end

local function resetFieldInspectionState(inspection, completed)
    inspection.isActive = false
    inspection.elapsedTime = completed and inspection.duration or 0
    inspection.targetNode = nil
    inspection.targetVehicle = nil
    inspection.wasSoundStarted = false
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

local WORKING_OIL_FIELDS = {
    {"level", "Float32", "FLOAT", 1, 0, 1.25},
    {"quality", "Float32", "FLOAT", 1, 0, 1},
    {"tier", "UInt8", "STRING", "ORIGINAL"},
    {"manualReplacementPending", "Bool", "BOOL", false},
    {"lastReplacementOperatingHours", "Float32", "FLOAT", 0, -1, nil, "replacementHours"}
}
local WORKING_FILTER_FIELDS = {
    {"clogging", "Float32", "FLOAT", 0, 0, 1},
    {"tier", "UInt8", "STRING", "ORIGINAL"},
    {"installed", "Bool", "BOOL", true},
    {"lastReplacementOperatingHours", "Float32", "FLOAT", 0, -1, nil, "replacementHours"}
}

local function workingFluidFields(key)
    return key == "hydraulicOilFilter" and WORKING_FILTER_FIELDS or WORKING_OIL_FIELDS
end

local function normalizeWorkingFluidField(field, value, key)
    local id = field[1]
    if field[2] == "Float32" then
        if id == "lastReplacementOperatingHours" then
            -- Older saves may omit the factory baseline, encoded as -1 on the stream.
            return sanitizeNumber(value, field[4], 0)
        end
        local ceiling = id == "level" and getFluidLevelCeiling(key) or field[6]
        return sanitizeNumber(value, field[4], field[5], ceiling)
    elseif id == "tier" then
        return normalizeOilTier(value)
    end
    if value == nil then return field[4] end
    return value == true
end

function M.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.BOOL, baseKey .. ".consumables#replacementHoursMigrated",
        "Zero replacement hours are valid service records")
    for _, consumableKey in ipairs(MANUAL_FLUID_KEYS) do
        schemaSavegame:register(XMLValueType.BOOL,
            baseKey .. ".consumables." .. consumableKey .. "#manualReplacementPending",
            "Full manual drain awaiting a fresh fill")
    end
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#radiatorClogging", "Radiator clogging level")
    schemaSavegame:register(XMLValueType.INT, baseKey .. "#radiatorFanAutoIntervalMinutes", "Automatic fan reversal interval in minutes (0 disables it)")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#airIntakeClogging", "Air intake clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#engineAirSupplyLevel", "Engine air supply level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.motorOil#level", "Motor oil level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.motorOil#quality", "Motor oil quality")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.motorOil#tier", "Motor oil tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.motorOil#contamination", "Legacy motor oil contamination")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.engineDeposits#level", "Engine deposit level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.transmissionHydraulicOil#level", "Transmission and hydraulic oil level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.transmissionHydraulicOil#quality", "Transmission and hydraulic oil quality")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.transmissionHydraulicOil#tier", "Transmission and hydraulic oil tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.transmissionHydraulicOil#contamination", "Legacy transmission and hydraulic oil contamination")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.coolant#level", "Coolant level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.coolant#quality", "Coolant quality")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.coolant#tier", "Coolant tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.oilFilter#clogging", "Oil filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.oilFilter#tier", "Oil filter tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.transmissionHydraulicOilFilter#clogging", "Transmission and hydraulic oil filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.transmissionHydraulicOilFilter#tier", "Transmission and hydraulic oil filter tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.hydraulicOil#level", "Separate hydraulic oil level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.hydraulicOil#quality", "Separate hydraulic oil quality")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.hydraulicOil#tier", "Separate hydraulic oil tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.hydraulicOilFilter#clogging", "Separate hydraulic oil filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.hydraulicOilFilter#tier", "Separate hydraulic oil filter tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.airFilter#clogging", "Air filter clogging level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.airFilter#permanentClogging", "Permanent air filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.airFilter#tier", "Air filter tier")
    schemaSavegame:register(XMLValueType.BOOL, baseKey .. ".consumables.airFilter#installed", "Air filter installed on the vehicle")
    for _, filterKey in ipairs(M.FIELD_FILTER_KEYS) do
        schemaSavegame:register(XMLValueType.BOOL, baseKey .. ".consumables." .. filterKey .. "#installed", "Filter installed")
    end
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.fuelFilter#clogging", "Fuel filter clogging level")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.fuelFilter#tier", "Fuel filter tier")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.battery#health", "Battery health")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. ".consumables.battery#tier", "Battery tier")
    schemaSavegame:register(XMLValueType.BOOL, baseKey .. ".consumables.battery#installed", "Battery installed on the vehicle")
    for _, key in ipairs(OPTIONAL_GREASE_KEYS) do
        local path = baseKey .. ".consumables." .. key
        schemaSavegame:register(XMLValueType.FLOAT, path .. "#level", "Lubrication point level")
        schemaSavegame:register(XMLValueType.FLOAT, path .. "#replacementHours", "Last service in operating hours")
        for _, name in ipairs(M.GREASE_TYPES) do
            schemaSavegame:register(XMLValueType.FLOAT, path .. "#" .. GREASE_SHARE_ATTRIBUTES[name], "Grease share")
        end
    end
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.workUnitLubrication#level", "Harvest work unit lubrication level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.chassisLubrication#level", "Front axle and steering lubrication level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.loaderLubrication#level", "Loader equipment lubrication level")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. ".consumables.hitchLubrication#level", "Hitch lubrication level")
    for _, consumableKey in ipairs(GREASE_POINT_KEYS) do
        schemaSavegame:register(
            XMLValueType.FLOAT,
            baseKey .. ".consumables." .. consumableKey .. "#greaseScore",
            "Legacy grease quality in the point: 1 Lizard .. 3 Premium"
        )
        for _, greaseType in ipairs(M.GREASE_TYPES) do
            schemaSavegame:register(
                XMLValueType.FLOAT,
                baseKey .. ".consumables." .. consumableKey .. "#" .. GREASE_SHARE_ATTRIBUTES[greaseType],
                "Share of the grease type in the point"
            )
        end
    end

    mowerService.registerSlots(schemaSavegame, baseKey, mowerService.greaseKeys, mowerService.fluidKeys)
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        schemaSavegame:register(
            XMLValueType.FLOAT,
            baseKey .. ".consumables." .. consumableKey .. "#replacementHours",
            "Operating hours at the last replacement"
        )
    end
end

function mowerService.registerSlots(schemaSavegame, baseKey, greaseKeys, fluidKeys)
    for _, consumableKey in ipairs(greaseKeys) do
        local pointKey = baseKey .. ".consumables." .. consumableKey
        schemaSavegame:register(XMLValueType.FLOAT, pointKey .. "#level", "Implement lubrication level")
        -- Keep the old chain attributes registered for existing saves only.
        for _, greaseType in ipairs(M.GREASE_TYPES) do
            schemaSavegame:register(
                XMLValueType.FLOAT,
                pointKey .. "#" .. GREASE_SHARE_ATTRIBUTES[greaseType],
                "Share of the grease type in the lubrication point"
            )
        end
        schemaSavegame:register(
            XMLValueType.FLOAT,
            pointKey .. "#replacementHours",
            "Operating hours at the last implement lubrication"
        )
    end
    local fastenersKey = baseKey .. ".consumables." .. M.IMPLEMENT_FASTENERS_KEY
    schemaSavegame:register(XMLValueType.FLOAT, fastenersKey .. "#level", "Implement bolted fastener tightness level")
    schemaSavegame:register(
        XMLValueType.FLOAT,
        fastenersKey .. "#replacementHours",
        "Operating hours at the last implement fastener tightening"
    )
    for _, key in ipairs(fluidKeys) do
        for _, field in ipairs(workingFluidFields(key)) do
            schemaSavegame:register(XMLValueType[field[3]],
                baseKey .. ".consumables." .. key .. "#" .. (field[7] or field[1]),
                key .. " " .. field[1])
        end
    end
end

function M.registerImplementSavegameSchema(schemaSavegame, baseKey)
    if schemaSavegame == nil or baseKey == nil then return end
    mowerService.registerSlots(schemaSavegame, baseKey, M.IMPLEMENT_LUBRICATION_KEYS, headerConsumableKeys)
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

local INITIAL_FLUID_LEVEL_KEYS = {
    "motorOil",
    "transmissionHydraulicOil",
    "hydraulicOil",
    "coolant"
}

-- Ownership histories and missing replacement dates use the same wear rates.
-- Inverted fields (filter clogging) start at zero and grow with wear.
local INITIAL_DAMAGE_TARGETS = {
    { key = "motorOil", field = "quality", group = "engine", tiers = "MOTOR_OIL_TIERS", tierRate = "QUALITY_DEGRADATION_MULTIPLIER", rateKey = "MOTOR_OIL_QUALITY_DEGRADATION_RATE" },
    { key = "transmissionHydraulicOil", field = "quality", group = "transmission", tiers = "HYDRAULIC_OIL_TIERS", tierRate = "QUALITY_DEGRADATION_MULTIPLIER", rateKey = "HYDRAULIC_OIL_QUALITY_DEGRADATION_RATE" },
    { key = "hydraulicOil", field = "quality", group = "hydraulics", tiers = "HVLP_OIL_TIERS", tierRate = "QUALITY_DEGRADATION_MULTIPLIER", rateKey = "HVLP_OIL_QUALITY_DEGRADATION_RATE" },
    { key = "hydraulicOilFilter", field = "clogging", group = "hydraulics", tiers = "HYDRAULIC_OIL_FILTER_TIERS", tierRate = "CLOGGING_RATE_MULTIPLIER", inverted = true, rateKey = "HVLP_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE" },
    { key = "coolant", field = "quality", group = "coolant", tiers = "COOLANT_TIERS", tierRate = "QUALITY_DEGRADATION_MULTIPLIER", rateKey = "COOLANT_QUALITY_DEGRADATION_RATE" },
    { key = "oilFilter", field = "clogging", group = "engine", tiers = "OIL_FILTER_TIERS", tierRate = "CLOGGING_RATE_MULTIPLIER", inverted = true, rateKey = "MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE" },
    { key = "transmissionHydraulicOilFilter", field = "clogging", group = "transmission", tiers = "HYDRAULIC_OIL_FILTER_TIERS", tierRate = "CLOGGING_RATE_MULTIPLIER", inverted = true, rateKey = "HYDRAULIC_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE" },
    { key = "airFilter", field = "clogging", group = "air", tiers = "AIR_FILTER_TIERS", tierRate = "CLOGGING_RATE_MULTIPLIER", inverted = true, rateKey = "AIR_FILTER_CLOGGING_RATE" },
    { key = "fuelFilter", field = "clogging", group = "fuel", tiers = "FUEL_FILTER_TIERS", tierRate = "CLOGGING_RATE_MULTIPLIER", inverted = true, rateKey = "FUEL_FILTER_CLOGGING_RATE" },
    { key = "battery", field = "health", group = "battery", tiers = "BATTERY_TIERS", tierRate = "DEGRADATION_RATE_MULTIPLIER", rateKey = "BATTERY_ACTIVE_DEGRADATION_RATE" }
}

local function applyInitialFluidLevels(consumables)
    local initialization = ADS_Config.CONSUMABLES.INITIAL_CONDITION or {}
    local minLevel = sanitizeNumber(initialization.FLUID_LEVEL_MIN, 0.87, 0.0, 1.0)
    local maxLevel = sanitizeNumber(initialization.FLUID_LEVEL_MAX, 0.97, minLevel, 1.0)

    for _, consumableKey in ipairs(INITIAL_FLUID_LEVEL_KEYS) do
        local state = consumables[consumableKey]
        if state ~= nil then
            state.level = minLevel + math.random() * (maxLevel - minLevel)
        end
    end
end

-- A freshly spawned used vehicle can still have realOperatingTime at zero
-- while the vanilla counter already holds its hours, so an unset value must
-- fall back to the vehicle API instead of producing zero-based replacements.
local function getCurrentOperatingHours(vehicle, spec)
    local operatingTime = spec ~= nil and tonumber(spec.realOperatingTime) or nil
    if (operatingTime == nil or operatingTime <= 0) and vehicle.getOperatingTime ~= nil then
        operatingTime = tonumber(vehicle:getOperatingTime())
    end
    return math.max(operatingTime or 0, 0) / (60 * 60 * 1000)
end

local function getBaseDegradationRate(rateKey)
    if rateKey == nil then
        return 0
    end
    return math.max(tonumber(ADS_Config.CONSUMABLES[rateKey]) or 0, 0)
end

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem

    if spec.radiatorFanReversal ~= nil then M.stopRadiatorFanReversal(vehicle) end
    if spec.radiatorFanDust ~= nil then M.releaseRadiatorFanDust(vehicle) end
    if spec.radiatorFanAudio ~= nil then M.releaseRadiatorFanAudio(vehicle) end
    spec.radiatorFanIndicator = nil

    spec.engineLubricationLevel = M.DEFAULTS.LEVEL
    M.resetEngineOilPressure(spec)
    spec.engineAirSupplyLevel = M.DEFAULTS.LEVEL
    spec.consumables = createConsumablesState(vehicle)
    applyInitialFluidLevels(spec.consumables)
    spec.airIntakeClogging = M.DEFAULTS.CLOGGING
    spec.radiatorClogging = M.DEFAULTS.CLOGGING
    spec.radiatorFanReversal = nil
    spec.radiatorFanAutoIntervalMinutes = 0
    spec.radiatorFanAutoElapsed = 0
    spec.radiatorFanDustError = nil
    spec.transmissionHydraulicLubricationLevel = M.DEFAULTS.LEVEL
    spec.hydraulicLubricationLevel = M.DEFAULTS.LEVEL
    spec.hydraulicOilMigrationPending = nil
    spec.fieldInspection = createFieldInspectionState()
    ensureDebugData(spec)
    updateDerivedOilState(vehicle)
end

local function getTierRate(target, tierName)
    local tiers = ADS_Config.CONSUMABLES[target.tiers] or {}
    local tier = tiers[tierName] or {}
    return tonumber(tier[target.tierRate]) or 1
end

function M.getTierWearRate(key, tierName)
    for _, target in ipairs(INITIAL_DAMAGE_TARGETS) do
        if target.key == key then return getTierRate(target, tierName) end
    end
end

local function getHistoryDegradationRate(target, tierName)
    return getBaseDegradationRate(target.rateKey) * getTierRate(target, tierName)
end

local function initializeLubricationFromHistory(vehicle, spec, key, history, config, interval)
    if not M.isConsumableApplicable(vehicle, key) then
        return
    end
    local state = spec.consumables[key]
    if state == nil then
        return
    end
    local phase = math.min(history.operatingHours / interval, history.servicePhase)
    state.lastReplacementOperatingHours = math.max(history.operatingHours - phase * interval, 0)
    if key == "implementChainLubrication" then
        state.level = math.clamp(1 - phase * config.CHAIN_OIL_DEPLETION_PER_SERVICE, config.MIN_CONSUMABLE_CONDITION, 1)
        return
    end
    local recommended = M.getRecommendedGreaseType(key, vehicle)
    local tier = recommended
    if history.maturity > 0 and history.random() > history.pattern.RECOMMENDED_GREASE_CHANCE then
        tier = "LIZARD"
    end
    state.level = math.clamp(1 - phase * config.GREASE_DEPLETION_PER_SERVICE, config.MIN_CONSUMABLE_CONDITION, 1)
    local shares = createGreaseShares(tier)
    if history.maturity > 0 and history.random() < config.GREASE_MIX_CHANCE then
        local oldTier = tier == recommended and "LIZARD" or recommended
        if oldTier ~= tier then
            local share = history.range(config.GREASE_PREVIOUS_SHARE)
            shares[tier], shares[oldTier] = 1 - share, share
        end
    end
    setGreaseShares(state, shares)
end

local function initializeFastenersFromHistory(vehicle, spec, history, config, interval)
    if not M.isConsumableApplicable(vehicle, M.IMPLEMENT_FASTENERS_KEY) then
        return
    end
    local state = spec.consumables[M.IMPLEMENT_FASTENERS_KEY]
    if state == nil then
        return
    end
    local operatingHours = tonumber(history.operatingHours) or 0
    local servicePhase = tonumber(history.servicePhase) or 0
    local phase = math.min(operatingHours / math.max(interval or 5, 0.0001), servicePhase)
    state.level = math.clamp(1 - phase * config.GREASE_DEPLETION_PER_SERVICE, config.MIN_CONSUMABLE_CONDITION, 1)
    state.lastReplacementOperatingHours = math.max(operatingHours - phase * interval, 0)
end

--- Service groups share the last visit and material choice; independent
--- groups have their own ages. No calendar dates or repair receipts are
--- invented, only the existing replacement-hour fields are populated.
function M.initializeFromHistory(vehicle, history)
    if vehicle == nil or not vehicle.isServer or history == nil then
        return false
    end
    local config = ADS_Config.VEHICLE_INITIALIZATION
    local interval = ADS_Config.getConsumablesWearIntervalHours()

    if vehicle.spec_AdvancedDamageSystemImplement ~= nil and vehicle.spec_AdvancedDamageSystem == nil then
        local implSpec = vehicle.spec_AdvancedDamageSystemImplement
        -- First handover runs after capability detection, including on new and leased headers.
        M.initializeImplementState(vehicle)
        for _, key in ipairs(M.IMPLEMENT_LUBRICATION_KEYS) do
            initializeLubricationFromHistory(vehicle, implSpec, key, history, config, interval)
        end
        initializeFastenersFromHistory(vehicle, implSpec, history, config, interval)
        M.raiseDirty(vehicle)
        return true
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return false end
    spec.consumables = createConsumablesState(vehicle)
    spec.fieldInspection = createFieldInspectionState()
    local groups = {}
    for _, target in ipairs(INITIAL_DAMAGE_TARGETS) do
        if M.isConsumableApplicable(vehicle, target.key) then
            local group = groups[target.group]
            if group == nil then
                local spread = 1 - config.SERVICE_GROUP_RANDOM_AMPLITUDE
                    + history.random() * config.SERVICE_GROUP_RANDOM_AMPLITUDE * 2
                local hours = math.min(history.operatingHours,
                    interval * config.GROUP_INTERVALS[target.group] * history.servicePhase * spread)
                local tier = "ORIGINAL"
                if hours < history.operatingHours and history.random() < history.maturity then
                    tier = history.pick(history.pattern.CONSUMABLE_TIERS, {"ORIGINAL", "LIZARD", "PREMIUM"})
                end
                -- Bound the whole visit so paired oil and filter keep one date.
                for _, member in ipairs(INITIAL_DAMAGE_TARGETS) do
                    if member.group == target.group and M.isConsumableApplicable(vehicle, member.key) then
                        local rate = getHistoryDegradationRate(member, tier)
                        local minimum = member.key == "battery" and config.MIN_BATTERY_HEALTH or config.MIN_CONSUMABLE_CONDITION
                        if rate > 0 then hours = math.min(hours, (1 - minimum) * interval / rate) end
                    end
                end
                group = {hours = hours, tier = tier}
                groups[target.group] = group
            end
            local state = spec.consumables[target.key]
            state.tier = group.tier
            local rate = getHistoryDegradationRate(target, group.tier)
            local consumed = rate * group.hours / interval
            local minimum = target.key == "battery" and config.MIN_BATTERY_HEALTH or config.MIN_CONSUMABLE_CONDITION
            consumed = math.clamp(consumed, 0, 1 - minimum)
            state[target.field] = target.inverted and consumed or 1 - consumed
            if target.key == "airFilter" then
                state.permanentClogging = consumed
                state.clogging = math.min(consumed * getAirFilterRemovableMultiplier(), 1)
            end
            -- Keep replacement time consistent with the final bounded state.
            local elapsed = rate > 0 and consumed * interval / rate or group.hours
            state.lastReplacementOperatingHours = math.max(history.operatingHours - elapsed, 0)
            if state.level ~= nil then
                local fresh = history.range({ADS_Config.CONSUMABLES.FLUID_SERVICE_LEVEL_MIN,
                    ADS_Config.CONSUMABLES.FLUID_SERVICE_LEVEL_MAX})
                state.level = math.clamp(fresh - config.FLUID_LOSS_PER_SERVICE * elapsed / interval
                    * (0.5 + history.neglect), config.MIN_FLUID_LEVEL, fresh)
            end
        end
    end
    history.serviceElapsedHours = groups.engine ~= nil and groups.engine.hours or 0
    for _, key in ipairs(GREASE_POINT_KEYS) do
        initializeLubricationFromHistory(vehicle, spec, key, history, config, interval)
    end
    for _, key in ipairs(OPTIONAL_GREASE_KEYS) do
        initializeLubricationFromHistory(vehicle, spec, key, history, config, interval)
    end
    spec.consumables.engineDeposits.level = config.MAX_DEPOSITS * history.neglect * history.random()
    spec.airIntakeClogging = config.MAX_EXTERNAL_CLOGGING * history.neglect * history.random()
    spec.radiatorClogging = config.MAX_EXTERNAL_CLOGGING * history.neglect * history.random()
    spec.batterySoc = 1 - (1 - history.range(config.BATTERY_SOC)) * history.maturity
    updateDerivedOilState(vehicle)
    updateEngineAirSupplyLevel(spec)
    M.raiseDirty(vehicle)
    return true
end

-- Old initialization used zero for unknown dates. Estimate those stamps
-- once from the installed material's wear rate. Absent hours stay unknown.
local function repairZeroReplacementHours(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil then
        return
    end

    local currentOperatingHours = getCurrentOperatingHours(vehicle, spec)
    if currentOperatingHours <= 0 then
        return
    end

    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()

    for _, target in ipairs(INITIAL_DAMAGE_TARGETS) do
        local state = spec.consumables[target.key]
        if state ~= nil and state.lastReplacementOperatingHours == 0 then
            local value = tonumber(target.key == "airFilter" and state.permanentClogging or state[target.field])
            local consumed = target.inverted
                and (value or 0)
                or (value ~= nil and (1.0 - value) or 0)
            local baseRate = getHistoryDegradationRate(target, state.tier or "ORIGINAL")
            if baseRate > 0 and consumed > 0 then
                state.lastReplacementOperatingHours = math.max(
                    currentOperatingHours - consumed * maintenanceInterval / baseRate,
                    0
                )
            end
        end
    end
end

function M.normalizeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local defaults = createConsumablesState(vehicle)
    spec.consumables = spec.consumables or defaults
    local consumables = spec.consumables

    for key, defaultState in pairs(defaults) do
        consumables[key] = consumables[key] or defaultState
        local state = consumables[key]
        if defaultState.level ~= nil then
            state.level = sanitizeNumber(state.level, defaultState.level, 0, getFluidLevelCeiling(key))
        end
        if defaultState.quality ~= nil then
            state.quality = sanitizeNumber(state.quality, defaultState.quality, 0, 1)
        end
        if defaultState.clogging ~= nil then
            state.clogging = sanitizeNumber(state.clogging, defaultState.clogging, 0, 1)
        end
        if defaultState.health ~= nil then
            state.health = sanitizeNumber(state.health, defaultState.health, 0.0001, 1)
        end
        if defaultState.tier ~= nil then
            state.tier = normalizeOilTier(state.tier)
        end
        if defaultState.installed ~= nil then
            state.installed = state.installed ~= false
        end
        if defaultState.manualReplacementPending ~= nil then
            state.manualReplacementPending = state.manualReplacementPending == true
        end
        if defaultState.greaseShares ~= nil then
            if state.greaseShares == nil and state.greaseScore ~= nil then
                state.greaseShares = getGreaseSharesFromScore(state.greaseScore)
            end
            state.greaseScore = nil
            state.greaseShares = normalizeGreaseShares(state.greaseShares, defaultState.tier)
            state.tier = getDominantGreaseType(state.greaseShares)
        end
    end
    spec.airIntakeClogging = sanitizeNumber(spec.airIntakeClogging, M.DEFAULTS.CLOGGING, 0)
    M.normalizeAirFilterState(consumables.airFilter)
    spec.radiatorClogging = sanitizeNumber(spec.radiatorClogging, M.DEFAULTS.CLOGGING, 0)
    spec.engineAirSupplyLevel = sanitizeNumber(spec.engineAirSupplyLevel, M.DEFAULTS.LEVEL, 0, 1)
    spec.engineLubricationLevel = sanitizeNumber(spec.engineLubricationLevel, M.DEFAULTS.LEVEL, 0, 1)
    spec.transmissionHydraulicLubricationLevel = sanitizeNumber(
        spec.transmissionHydraulicLubricationLevel,
        M.DEFAULTS.LEVEL,
        0.01,
        1
    )
    spec.hydraulicLubricationLevel = sanitizeNumber(spec.hydraulicLubricationLevel, M.DEFAULTS.LEVEL, 0.01, 1)
    spec.fieldInspection = spec.fieldInspection or createFieldInspectionState()
    ensureDebugData(spec)
    updateDerivedOilState(vehicle)
    updateEngineAirSupplyLevel(spec)
end

-- A savegame from before the separate hydraulic oil: the UTTO the hydraulics
-- used so far becomes the starting hydraulic oil, filter alike, so loading
-- neither renews nor spoils it. Runs once, when the circuit is known.
local function migrateHydraulicOil(vehicle, spec)
    if spec.hydraulicOilMigrationPending ~= true then
        return
    end
    spec.hydraulicOilMigrationPending = nil
    if not M.isConsumableApplicable(vehicle, "hydraulicOil") then
        return
    end
    local consumables = spec.consumables
    local source, sourceFilter = consumables.transmissionHydraulicOil, consumables.transmissionHydraulicOilFilter
    local oil, filter = consumables.hydraulicOil, consumables.hydraulicOilFilter
    oil.level, oil.quality, oil.tier = source.level, source.quality, source.tier
    oil.lastReplacementOperatingHours = source.lastReplacementOperatingHours
    oil.lastReplacementDate = source.lastReplacementDate
    oil.manualReplacementPending = false
    filter.clogging, filter.tier = sourceFilter.clogging, sourceFilter.tier
    filter.lastReplacementOperatingHours = sourceFilter.lastReplacementOperatingHours
    filter.lastReplacementDate = sourceFilter.lastReplacementDate
    filter.installed = true
end

--- The work hydraulics just got their own circuit (ADS_VehicleSetup): they keep
--- the oil and filter they had in the shared UTTO, so the change goes unnoticed.
function M.adoptHydraulicOilFromTransmission(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil then return false end
    spec.hydraulicOilMigrationPending = true
    migrateHydraulicOil(vehicle, spec)
    return true
end

function M.initializeImplementState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return
    end
    spec.consumables = createImplementConsumablesState()
    ensureImplementFluidSlots(spec)
    ensureImplementDebugData(spec)
end

function M.normalizeImplementState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return
    end
    ensureImplementConsumables(spec, true)
    ensureImplementDebugData(spec)
end

function M.finalizeLoadedState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec ~= nil and spec.consumables ~= nil then
        migrateHydraulicOil(vehicle, spec)
    end
    M.normalizeState(vehicle)
end

-- Called after resolving a live model edit. Keep existing mixtures and service
-- hours intact. A returning mechanism must not inherit its old motion sample.
function M.reconcileHarvestLubrication(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not vehicle.isServer or spec == nil or spec.consumables == nil then return false end
    local changed = false
    for _, key in ipairs(M.HARVEST_LUBRICATION_KEYS) do
        local installed = M.getHarvestLubricationComponent(vehicle, key) ~= nil
        if installed ~= (spec.consumables[key] ~= nil) then
            spec.consumables[key] = installed and createLubricationState(key, vehicle) or nil
            spec.debugData.lubricationPoints[key] = createLubricationPointDebugData()
            changed = true
        end
    end
    return changed
end

-- Model edits take effect before a powered mower next runs or enters a workshop.
function M.reconcileMowerService(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not vehicle.isServer or mowerService.getProfile(spec) == nil or spec.consumables == nil then return false end

    local consumables = spec.consumables
    local gear, joints = consumables.gearOil, consumables.implementJointLubrication
    local chain, fasteners = consumables.implementChainLubrication, consumables.implementFasteners
    mowerService.ensureSlots(spec, consumables)
    return gear ~= consumables.gearOil or joints ~= consumables.implementJointLubrication
        or chain ~= consumables.implementChainLubrication or fasteners ~= consumables.implementFasteners
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

function M.getConsumableState(vehicle, consumableKey)
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        if M.FASTENERS_KEYS[consumableKey] == true then
            if not isImplementFastenersApplicable(vehicle) then
                return nil
            end
        elseif consumableKey == "hydraulicOilFilter" or MANUAL_FLUID_SET[consumableKey] then
            local spec = vehicle.spec_AdvancedDamageSystemImplement
            local profile = getHeaderProfile(spec) or mowerService.getProfile(spec)
            if profile == nil or vehicle.isDeleted == true or spec.isExcludedByPlayer == true then return nil end
            if mowerService.getProfile(spec) ~= nil then
                if not mowerService.getApplicable(spec, consumableKey) then return nil end
            elseif consumableKey == "hydraulicOilFilter" then
                if not profile.hasHydraulicFilter or getWorkingFluidCapacity(profile, "hydraulicOil") <= 0 then
                    return nil
                end
            elseif getWorkingFluidCapacity(profile, consumableKey) <= 0 then
                return nil
            end
            if spec.consumables ~= nil and spec.consumables[consumableKey] == nil then ensureImplementFluidSlots(spec) end
        elseif not isImplementLubricationPointApplicable(vehicle, consumableKey) then
            return nil
        end
        local consumables = ensureImplementConsumables(vehicle.spec_AdvancedDamageSystemImplement)
        return consumables[consumableKey]
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.consumables ~= nil
        and (not (consumableKey == "gearOil" or implementLubricationKeys[consumableKey] or M.FASTENERS_KEYS[consumableKey])
            or mowerService.getApplicable(spec, consumableKey))
        and spec.consumables[consumableKey]
        or nil
end

--- Consumable category shared by the workshop presentation and the service
--- rules: lubrication points first, then fasteners, then fluids, then the
--- battery, and the remaining replaceable keys are filters.
function M.getConsumableKind(consumableKey)
    if M.LUBRICATION_KEYS[consumableKey] == true then
        return "lubrication"
    elseif M.FASTENERS_KEYS[consumableKey] == true then
        return "fasteners"
    elseif M.FLUID_KEYS[consumableKey] == true then
        return "fluid"
    elseif consumableKey == "battery" then
        return "battery"
    end
    return "filter"
end

local HEADER_CONSUMABLE_NAMES = {
    gearOil = "ads_ws_consumable_gear_oil",
    implementJointLubrication = "ads_ws_consumable_header_joint_grease",
    implementBearingLubrication = "ads_ws_consumable_header_work_grease",
    implementChainLubrication = "ads_ws_consumable_header_chain_grease"
}

mowerService.names = {
    gearOil = "ads_ws_consumable_gear_oil",
    implementJointLubrication = "ads_ws_consumable_mower_joint_grease",
    implementBearingLubrication = "ads_ws_consumable_mower_work_grease",
    workUnitLubrication = "ads_ws_consumable_mower_work_grease",
    implementChainLubrication = "ads_ws_consumable_mower_chain_oil"
}

function M.getConsumableNameKey(vehicle, consumableKey, defaultKey)
    local component = M.getHarvestLubricationComponent(vehicle, consumableKey)
    if component then return "ads_lubrication_point_" .. component end
    local header = getHeaderProfile(vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement)
    if header ~= nil then
        if consumableKey == "hydraulicOil" and header.hydraulicOilType == "utto" then
            return "ads_ws_consumable_header_hydraulic_utto"
        end
        return HEADER_CONSUMABLE_NAMES[consumableKey] or defaultKey
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if mowerService.getProfile(spec or (vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement)) then
        local name = mowerService.names[consumableKey]
        if name then return name end
    end
    local capabilities = spec ~= nil and spec.adsVehicleCapabilities or nil
    -- The UTTO serves only the transmission without hydraulics or beside a
    -- separate hydraulic oil.
    if (capabilities ~= nil and capabilities.hydraulicsEnabled == false) or M.hasSeparateHydraulicOil(vehicle) then
        if consumableKey == "transmissionHydraulicOil" then
            return "ads_inspection_transmission_fluid"
        elseif consumableKey == "transmissionHydraulicOilFilter" then
            return "ads_ws_consumable_transmission_filter"
        end
    end
    return defaultKey
end

-- Separate work hydraulics with their own oil (ADS_Hydraulic.hasSeparateCircuit).
function M.hasSeparateHydraulicOil(vehicle)
    local implement = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement
    if getHeaderProfile(implement) ~= nil or mowerService.getProfile(implement) ~= nil then
        return M.isConsumableApplicable(vehicle, "hydraulicOil")
    end
    return ADS_Hydraulic ~= nil and ADS_Hydraulic.hasSeparateCircuit ~= nil
        and ADS_Hydraulic.hasSeparateCircuit(vehicle) == true
end

-- The oil that lubricates the work hydraulics: the separate hydraulic oil or
-- the shared UTTO. Single source for the simulation, the wear and the leaks.
function M.getHydraulicOilKey(vehicle)
    if M.hasSeparateHydraulicOil(vehicle) then
        return "hydraulicOil", "hydraulicOilFilter"
    end
    return "transmissionHydraulicOil", "transmissionHydraulicOilFilter"
end

-- Hydraulic oil viscosity multiplier of its tier; 1 for the UTTO.
function M.getHydraulicOilViscosityMultiplier(vehicle)
    local oilKey = M.getHydraulicOilKey(vehicle)
    if oilKey ~= "hydraulicOil" then
        return 1.0
    end
    local oil = M.getConsumableState(vehicle, oilKey)
    local tiers = ADS_Config.CONSUMABLES.HVLP_OIL_TIERS or {}
    local tier = tiers[normalizeOilTier(oil ~= nil and oil.tier or nil)] or tiers.ORIGINAL or {}
    return sanitizeNumber(tier.COLD_VISCOSITY_MULTIPLIER, 1.0, 0.1, 5.0)
end

function M.isConsumableApplicable(vehicle, consumableKey)
    if M.getConsumableState(vehicle, consumableKey) == nil then
        return false
    end

    if vehicle.spec_AdvancedDamageSystemImplement ~= nil
        or consumableKey == "gearOil"
        or implementLubricationKeys[consumableKey] or M.FASTENERS_KEYS[consumableKey] == true then
        return true
    end
    if M.HARVEST_GREASE_INDEX[consumableKey] then
        return M.getHarvestLubricationComponent(vehicle, consumableKey) ~= nil
    end
    if consumableKey == "workUnitLubrication" and M.hasSplitHarvestGrease(vehicle) then
        return false
    end
    local rule = M.APPLICABILITY_BY_KEY[consumableKey]
    if rule == nil then
        return false
    end
    if rule.separateHydraulicCircuit == true then
        return M.hasSeparateHydraulicOil(vehicle)
    end
    if rule.capability ~= nil then
        return AdvancedDamageSystem.getVehicleCapability(vehicle, rule.capability)
    end
    for _, systemId in ipairs(rule.systemIds or {}) do
        if ADS_Components.hasComponentSystem(vehicle, systemId) then
            return true
        end
    end
    return false
end

-- ==========================================================
--                  ACTUAL-CONDITION MAINTENANCE
-- ==========================================================

M.MAINTENANCE_STATE_MODULE = "maintenanceCondition"
local maintenanceStateRegistered = false

local function getMaintenanceConfig()
    return ADS_Config.MAINTENANCE.CONDITION_MONITOR or {}
end

function M.registerMaintenanceState()
    if maintenanceStateRegistered then return end
    ADS_WorkshopState.registerModule(M.MAINTENANCE_STATE_MODULE, {
        scope = ADS_WorkshopState.SCOPES.VEHICLE,
        version = 2,
        createDefault = function()
            return {badMs = {}, componentHours = {}}
        end,
        migrate = function(data)
            local badMs = data.badMs or {}
            -- Preserve recorded time and warranty exposure without billing
            -- old grace time retroactively. Episodes are no longer needed.
            for key, episode in pairs(data.episodes or {}) do
                badMs[key] = sanitizeNumber(episode.badMs, 0, 0)
            end
            return {badMs = badMs, componentHours = data.componentHours or {}}
        end
    })
    maintenanceStateRegistered = true
end

--- Reinitialization replaces the whole ownership history; old exposure must
--- not void the new parts' coverage or leak into a new leasing assessment.
function M.resetMaintenanceHistory(vehicle)
    if not vehicle.isServer or vehicle.uniqueId == nil or ADS_WorkshopState == nil then return false end
    M.registerMaintenanceState()
    return ADS_WorkshopState.update(M.MAINTENANCE_STATE_MODULE, vehicle.uniqueId, function(data)
        data.badMs = {}
        data.componentHours = {}
    end)
end

function M.getMaintenanceRecord(vehicle)
    local key = ADS_WorkshopState ~= nil and ADS_WorkshopState.getVehicleKey(vehicle) or nil
    if key == nil then return {} end
    return ADS_WorkshopState.get(M.MAINTENANCE_STATE_MODULE, key) or {}
end

function M.getMaintenanceComponentHours(vehicle, componentId)
    local hours = M.getMaintenanceRecord(vehicle).componentHours or {}
    return sanitizeNumber(hours[componentId], 0, 0)
end

local function maintenanceMinimum(config, tolerance)
    return math.max(sanitizeNumber(config.MIN_CONDITION, 0.5, 0.001, 1) - tolerance, 0.001)
end

-- Filter condition uses 1 - clogging. Roundoff at the threshold must not
-- start a violation, including when deciding whether to replicate a change.
local function maintenanceSeverity(condition, minimum)
    local severity = (minimum - condition) / minimum
    return severity >= 1e-9 and severity or 0
end

--- Shared eligibility and severity thresholds. Missing parts are
--- fully severe; simultaneous defects of a consumable use their maximum.
--- Only the operating check uses the engine oil dipstick margin.
--- operation is a semantic action, mapped to procedures by maintenance.
function M.getMaintenanceCondition(vehicle, consumableKey, forOperation)
    if consumableKey == "battery" then return nil end
    if not M.isConsumableApplicable(vehicle, consumableKey) then return nil end
    local state = M.getConsumableState(vehicle, consumableKey)
    local config = getMaintenanceConfig()
    local kind = M.getConsumableKind(consumableKey)
    local tolerance = forOperation
        and sanitizeNumber(config.OPERATING_THRESHOLD_TOLERANCE, 0.10, 0, 1) or 0
    local minimum = maintenanceMinimum(config, tolerance)
    local condition = 1
    if kind == "fluid" then
        condition = sanitizeNumber(state.quality, 1, 0, 1)
    elseif kind == "filter" then
        condition = 1 - sanitizeNumber(state.clogging, 0, 0, 1)
    else
        condition = sanitizeNumber(state.level, 1, 0, 1)
    end
    local severity = maintenanceSeverity(condition, minimum)
    local lowLevel
    local operation = kind == "lubrication" and "lubricate"
        or kind == "fasteners" and "tighten"
        or "replace"
    if kind == "fluid" then
        local level = sanitizeNumber(state.level, 1, 0, 1)
        local levelSeverity
        if forOperation and consumableKey == "motorOil" then
            -- Use the same strict comparison as the replicated oil level.
            local minimumLevel = ADS_Config.getMotorOilOperatingMinimum()
            levelSeverity = math.max(0, (minimumLevel - level) / minimumLevel)
        else
            local minimumLevel = math.max(sanitizeNumber(config.MIN_FLUID_LEVEL, 0.8, 0.001, 1) - tolerance, 0.001)
            levelSeverity = maintenanceSeverity(level, minimumLevel)
        end
        lowLevel = levelSeverity > 0
        severity = math.max(severity, levelSeverity)
        if condition >= minimum and state.installed ~= false then operation = "topUp" end
    end
    if state.installed == false then
        severity, operation = 1, "replace"
    end
    return {severity = math.clamp(severity, 0, 1), operation = operation, kind = kind, lowLevel = lowLevel}
end

--- Identify direct factors that can be attributed to unsuitable consumables.
--- A failed pump or restricted intake with healthy consumables is not neglect.
--- Contributions and activity are measured by the component simulation itself.
-- Factors of a consumable in a CONDITION_MONITOR list. Beside a separate
-- hydraulic oil the UTTO keeps only its transmission factors.
local UTTO_KEYS = {transmissionHydraulicOil = "hydraulicOil", transmissionHydraulicOilFilter = "hydraulicOilFilter"}
function M.getMaintenanceFactorIds(vehicle, consumableKey, factorLists)
    local factorIds = factorLists[consumableKey] or {}
    local hydraulicKey = UTTO_KEYS[consumableKey]
    if hydraulicKey == nil or not M.hasSeparateHydraulicOil(vehicle) then
        return factorIds
    end
    local moved = {}
    for _, factorId in ipairs(factorLists[hydraulicKey] or {}) do moved[factorId] = true end
    local result = {}
    for _, factorId in ipairs(factorIds) do
        if not moved[factorId] then result[#result + 1] = factorId end
    end
    return result
end

local function getMaintenanceDependencies(vehicle)
    local result = {}
    local factors = getMaintenanceConfig().COMPONENT_FACTORS or {}
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        local isComponentActive = ADS_Components.isComponentActive(vehicle, definition)
        for consumableKey in pairs(factors) do
            local factorIds = M.isConsumableApplicable(vehicle, consumableKey)
                and M.getMaintenanceFactorIds(vehicle, consumableKey, factors) or {}
            for _, factorId in ipairs(factorIds) do
                if definition.wearFactors ~= nil and definition.wearFactors[factorId] ~= nil then
                    local active = isComponentActive
                    if ADS_Components.doesComponentApplyFactors ~= nil then
                        active = ADS_Components.doesComponentApplyFactors(vehicle, definition, factorId)
                    end
                    result[consumableKey] = result[consumableKey] or {}
                    result[consumableKey][#result[consumableKey] + 1] = {
                        id = definition.id, active = active
                    }
                    break
                end
            end
        end
    end
    return result
end

local function isMaintenanceConsumableActive(vehicle, key, dependencies)
    if key == "motorOil" or key == "oilFilter" or key == "airFilter"
        or key == "fuelFilter" or key == "coolant" then
        return vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
    end
    if dependencies ~= nil and #dependencies > 0 then
        for _, component in ipairs(dependencies) do
            if component.active then return true end
        end
        return false
    end
    if key == "battery" then
        return ADS_Components.ACTIVITY_RULES[ADS_Components.ACTIVITY_MODES.ELECTRICAL_ACTIVE](vehicle)
    elseif M.LUBRICATION_KEYS[key] == true then
        return vehicle.getIsOperating ~= nil and vehicle:getIsOperating() == true
    end
    return false
end

-- Share the current operating violation rules with the tutorial; historical
-- counters alone must not report a violation after servicing or stopping.
local function collectMaintenanceViolations(vehicle)
    -- Fine component wear detects smaller motion than the parked deadzone.
    -- Do not treat resting physics as misuse during the scheduler's idle delay.
    if ADS_VehicleState.getIsSimulationInactive(vehicle) then return {}, {} end
    local dependencies = getMaintenanceDependencies(vehicle)
    local severities, badKeys = {}, {}
    for key in pairs(M.REPLACEABLE_KEYS) do
        local condition = M.getMaintenanceCondition(vehicle, key, true)
        if condition ~= nil and condition.severity > 0
            and isMaintenanceConsumableActive(vehicle, key, dependencies[key]) then
            badKeys[key] = true
            for _, component in ipairs(dependencies[key] or {}) do
                if component.active then
                    severities[component.id] = math.max(severities[component.id] or 0, condition.severity)
                end
            end
        end
    end
    return severities, badKeys
end

function M.hasMaintenanceViolation(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or vehicle:getIsADSExcluded() or vehicle:isUnderService() then return false end
    local _, badKeys = collectMaintenanceViolations(vehicle)
    return next(badKeys) ~= nil
end

--- Server simulation step only. Quotes never advance counters. Healthy or
--- paused systems stop accrual immediately; accumulated time is never reset.
--- Returns this step's weighted exposure per component for leasing.
function M.updateMaintenanceCondition(vehicle, dt)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isServer or vehicle.uniqueId == nil
        or vehicle:getIsADSExcluded() or vehicle:isUnderService() then return {} end
    dt = sanitizeNumber(dt, 0, 0)
    if dt <= 0 then return {} end
    local severities, badKeys = collectMaintenanceViolations(vehicle)
    if next(badKeys) == nil then return {} end
    local weightedHours, hours = {}, dt / 3600000
    for componentId, severity in pairs(severities) do
        weightedHours[componentId] = hours * severity
    end
    local ok = ADS_WorkshopState.update(M.MAINTENANCE_STATE_MODULE, vehicle.uniqueId, function(data)
        data.badMs = data.badMs or {}
        for key in pairs(badKeys) do
            data.badMs[key] = sanitizeNumber(data.badMs[key], 0, 0) + dt
        end
        data.componentHours = data.componentHours or {}
        for componentId in pairs(severities) do
            data.componentHours[componentId] = sanitizeNumber(data.componentHours[componentId], 0, 0) + hours
        end
    end)
    if not ok then return {} end
    return weightedHours
end

-- ----------------------------------------------------------
--                      FLUID SERVICE
-- ----------------------------------------------------------

-- A workshop fluid service settles just below the nominal maximum instead of
-- exactly 1.0. Lubrication points keep a definite full level because their
-- service procedure treats level 1.0 as complete.
local function resolveServicedFluidLevel(consumableKey)
    if M.FLUID_KEYS[consumableKey] ~= true
        or M.LUBRICATION_KEYS[consumableKey] == true then
        return 1.0
    end

    local configuration = ADS_Config.CONSUMABLES or {}
    local minimum = sanitizeNumber(
        configuration.FLUID_SERVICE_LEVEL_MIN,
        0.96,
        0.0,
        1.0
    )
    local maximum = sanitizeNumber(
        configuration.FLUID_SERVICE_LEVEL_MAX,
        0.99,
        minimum,
        1.0
    )
    return minimum + math.random() * (maximum - minimum)
end

-- A mixture is only as good as its weakest part: adding a lower tier fluid
-- downgrades the whole fill, adding a higher tier never upgrades it. An
-- entirely drained system has no remaining fluid, so its first new fill
-- establishes the tier instead of inheriting the prior service tier.
local function applyAddedFluidTier(state, consumableKey, tier, previousLevel)
    if tier == nil then
        return
    end
    if consumableKey ~= "motorOil" and consumableKey ~= "transmissionHydraulicOil" and consumableKey ~= "coolant"
        and consumableKey ~= "hydraulicOil" and consumableKey ~= "gearOil" then
        return
    end

    local addedTier = normalizeOilTier(tier)
    if previousLevel ~= nil and previousLevel <= 0 then
        state.tier = addedTier
        return
    end

    local currentTier = state.tier or "ORIGINAL"
    if getOilTierRank(addedTier) < getOilTierRank(currentTier) then
        state.tier = addedTier
    end
end

function M.canTopUpFluid(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil
        or M.FLUID_KEYS[consumableKey] ~= true
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return false
    end
    return (tonumber(state.level) or 1) < getFluidTopUpLevel()
end

function M.topUpFluid(vehicle, consumableKey, tier)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil or M.FLUID_KEYS[consumableKey] ~= true
        or not vehicle.isServer or not M.canTopUpFluid(vehicle, consumableKey) then
        return false
    end

    local oldLevel = sanitizeNumber(state.level, 1.0, 0.0, 1.0)
    local servicedLevel = resolveServicedFluidLevel(consumableKey)
    local addedVolume = servicedLevel - oldLevel
    if addedVolume <= 0 then
        return true
    end

    if state.quality ~= nil then
        local oldQuality = sanitizeNumber(state.quality, 1.0, 0.0, 1.0)
        -- Added fluid is fresh (quality 1.0), so the mixture is the volume
        -- weighted average over the level actually reached, not over a full
        -- tank. servicedLevel is a fraction of the capacity, exactly like
        -- oldLevel and addedVolume.
        state.quality = math.clamp(
            (oldQuality * oldLevel + addedVolume) / servicedLevel,
            0.0,
            1.0
        )
    end
    state.level = servicedLevel
    applyAddedFluidTier(state, consumableKey, tier, oldLevel)
    if state.manualReplacementPending ~= nil then state.manualReplacementPending = false end

    updateDerivedOilState(vehicle)
    M.raiseDirty(vehicle)
    return true
end

function M.getFluidCapacity(vehicle, consumableKey)
    local implement = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement
    local profile = getHeaderProfile(implement)
    if profile ~= nil then return getWorkingFluidCapacity(profile, consumableKey) end
    local mower = mowerService.getProfile(implement)
    if mower ~= nil then
        return mowerService.getApplicable(implement, consumableKey) and getWorkingFluidCapacity(mower, consumableKey) or 0
    end
    if consumableKey == "gearOil" then
        local spec = vehicle ~= nil and (vehicle.spec_AdvancedDamageSystemImplement or vehicle.spec_AdvancedDamageSystem)
        return getWorkingFluidCapacity(mowerService.getProfile(spec), consumableKey)
    end
    return ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getFluidCapacity ~= nil
        and ADS_VehicleProfile.getFluidCapacity(vehicle, consumableKey) or 0
end

function M.getFluidMaterialKey(vehicle, key)
    local profile = getHeaderProfile(vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement)
    if profile ~= nil and key == "hydraulicOil" and profile.hydraulicOilType == "utto" then
        return "transmissionHydraulicOil"
    end
    return key
end

--- Icon of a consumable under images/icons/service/. A fluid shows the material that is
--- actually in the tank, so a header filled with UTTO never shows the HVLP drop.
function M.getConsumableIcon(vehicle, key)
    if key == "implementChainLubrication" then return "consumables/oilChain.dds" end
    return M.getHarvestLubricationIcon(vehicle, key)
        or "consumables/" .. M.getFluidMaterialKey(vehicle, key) .. ".dds"
end

function M.getFluidServiceKey(vehicle, materialKey)
    if materialKey == nil then return nil end
    local profile = getHeaderProfile(vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement)
    if profile ~= nil and (materialKey == "transmissionHydraulicOil" or materialKey == "hydraulicOil") then
        if M.getFluidMaterialKey(vehicle, "hydraulicOil") == materialKey
            and M.isConsumableApplicable(vehicle, "hydraulicOil") then return "hydraulicOil" end
        return nil
    end
    return M.isConsumableApplicable(vehicle, materialKey) and materialKey or nil
end

--- Liters that still fit below the MAX mark (level 1.0) of a fluid system,
--- plus its capacity and current level. The level may stand above 1.0 when
--- the system is overfilled (see getFluidLevelCeiling); the room is then 0.
function M.getFluidRoomLiters(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil or M.FLUID_KEYS[consumableKey] ~= true
        or M.LUBRICATION_KEYS[consumableKey] == true
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return 0, 0, 1
    end

    local capacity = sanitizeNumber(M.getFluidCapacity(vehicle, consumableKey), 0, 0)
    local level = sanitizeNumber(state.level, 1.0, 0.0, getFluidLevelCeiling(consumableKey))

    return math.max(capacity * (1 - level), 0), capacity, level
end

--- Liters a manual refill can still put in: up to the overfill ceiling, above
--- MAX. Whatever is poured beyond that spills.
function M.getFluidOverfillRoomLiters(vehicle, consumableKey)
    local _, capacity, level = M.getFluidRoomLiters(vehicle, consumableKey)
    return math.max(capacity * (getFluidLevelCeiling(consumableKey) - level), 0), capacity, level
end

local function recordReplacementTime(vehicle, state)
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment ~= nil then
        state.lastReplacementDate = {
            day = environment.currentDayInPeriod or 1,
            month = environment.currentPeriod or 1,
            year = environment.currentYear or 1
        }
    end
    state.lastReplacementOperatingHours = getCurrentOperatingHours(vehicle, vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement)
end

--- Server: adds a volume of fresh fluid (manual refill from a canister).
--- Quality mixes by volume, the tier follows the weakest-part rule. The level
--- may go above MAX up to the overfill ceiling. Returns the liters actually
--- added; the caller treats the rest as spilled. skipDirty lets a continuous
--- pour batch syncs.
function M.addFluidVolume(vehicle, consumableKey, liters, tier, skipDirty)
    if vehicle == nil or not vehicle.isServer then
        return 0
    end

    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return 0
    end
    if isContractWorkLocked(vehicle) then
        return 0
    end

    local room, capacity, oldLevel = M.getFluidOverfillRoomLiters(vehicle, consumableKey)
    local addedLiters = math.min(sanitizeNumber(liters, 0, 0), room)
    if capacity <= 0 or addedLiters <= 0 then
        return 0
    end

    local state = M.getConsumableState(vehicle, consumableKey)
    local addedLevel = addedLiters / capacity
    local newLevel = math.min(oldLevel + addedLevel, getFluidLevelCeiling(consumableKey))

    if state.quality ~= nil and newLevel > 0 then
        local oldQuality = sanitizeNumber(state.quality, 1.0, 0.0, 1.0)
        state.quality = math.clamp((oldQuality * oldLevel + addedLevel) / newLevel, 0.0, 1.0)
    end
    state.level = newLevel
    applyAddedFluidTier(state, consumableKey, tier, oldLevel)

    -- A partial canister or a pause is not proof of a finished oil change.
    -- Reaching the normal level band completes a drained system.
    local minimum = sanitizeNumber(ADS_Config.CONSUMABLES.MANUAL_FLUID_REPLACEMENT_MIN_LEVEL, 0.85, 0, 1)
    if state.manualReplacementPending == true and newLevel >= minimum then
        state.manualReplacementPending = false
        recordReplacementTime(vehicle, state)
    end

    updateDerivedOilState(vehicle)
    if skipDirty then
        -- The server can confirm setup before the next batched pour sync.
        protectServiceFromSetup(vehicle)
    else
        M.raiseDirty(vehicle)
    end
    return addedLiters
end

function M.replaceConsumable(vehicle, consumableKey, tier)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or M.REPLACEABLE_KEYS[consumableKey] ~= true
        or not vehicle.isServer then
        return false
    end

    if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    if state.level ~= nil then
        state.level = resolveServicedFluidLevel(consumableKey)
    end
    if state.quality ~= nil then state.quality = 1.0 end
    if state.clogging ~= nil then state.clogging = 0.0 end
    if state.permanentClogging ~= nil then state.permanentClogging = 0.0 end
    if state.health ~= nil then state.health = 1.0 end
    if state.installed ~= nil then state.installed = true end
    if consumableKey == "motorOil" or consumableKey == "transmissionHydraulicOil" or consumableKey == "coolant" or consumableKey == "oilFilter" or consumableKey == "transmissionHydraulicOilFilter" or consumableKey == "airFilter" or consumableKey == "fuelFilter" or consumableKey == "battery"
        or consumableKey == "hydraulicOil" or consumableKey == "hydraulicOilFilter" or consumableKey == "gearOil" then
        state.tier = normalizeOilTier(tier)
    end

    if state.manualReplacementPending ~= nil then state.manualReplacementPending = false end
    recordReplacementTime(vehicle, state)

    updateDerivedOilState(vehicle)
    if consumableKey == "airFilter" then
        updateEngineAirSupplyLevel(vehicle.spec_AdvancedDamageSystem)
    elseif consumableKey == "battery"
        and ADS_Electrical ~= nil and ADS_Electrical.rechargeBattery ~= nil then
        ADS_Electrical.rechargeBattery(vehicle)
    end
    M.raiseDirty(vehicle)
    return true
end

function M.replaceFluid(vehicle, consumableKey, tier)
    if M.FLUID_KEYS[consumableKey] ~= true then
        return false
    end
    return M.replaceConsumable(vehicle, consumableKey, tier)
end

--- Records the operating hours of the last replacement by hand, so a
--- replacement done outside the workshop still starts the replacement counter
--- of the pre-shift inspection from the right reading. A record can never lie
--- in the future: a value above the current reading is clamped to it.
function M.setReplacementHours(vehicle, consumableKey, hours)
    if vehicle == nil or (REPLACEMENT_HOURS_SET[consumableKey] ~= true and not M.LUBRICATION_KEYS[consumableKey] and consumableKey ~= "gearOil") then
        return false
    end

    local state = M.getConsumableState(vehicle, consumableKey)
    local replacementHours = tonumber(hours)
    if state == nil or replacementHours == nil then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    state.lastReplacementOperatingHours = math.clamp(
        replacementHours,
        0,
        getCurrentOperatingHours(vehicle, spec)
    )
    M.raiseDirty(vehicle)
    return true
end

function M.setFluidLevel(vehicle, consumableKey, level)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil or M.FLUID_KEYS[consumableKey] ~= true then
        return false
    end

    state.level = sanitizeNumber(level, state.level, 0.0, getFluidLevelCeiling(consumableKey))
    updateDerivedOilState(vehicle)
    return true
end

--- Server: drains a volume in liters; nil (or anything at or above the
--- current volume) drains the system completely. Quality and tier of the
--- remaining fluid are unchanged. Drains collect into waste drums by default.
--- An open drain plug spills onto the floor and owns that presentation.
function M.drainFluid(vehicle, consumableKey, liters, collect)
    if vehicle == nil or not vehicle.isServer
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return false
    end

    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return false
    end
    if isContractWorkLocked(vehicle) then
        return false
    end

    local targetLevel = 0.0
    local _, previousCapacity, previousLevel = M.getFluidRoomLiters(vehicle, consumableKey)
    local drainLiters = tonumber(liters)
    if drainLiters ~= nil then
        if drainLiters <= 0 or previousLevel <= 0 then
            return false
        end
        if previousCapacity > 0 then
            targetLevel = math.max(previousLevel - drainLiters / previousCapacity, 0.0)
        end
    end

    if not M.setFluidLevel(vehicle, consumableKey, targetLevel) then
        return false
    end

    if targetLevel <= 0 and previousLevel > 0 then
        M.getConsumableState(vehicle, consumableKey).manualReplacementPending = true
    end

    local drained = math.max(previousLevel - targetLevel, 0) * previousCapacity
    if collect ~= false and ADS_UsedFluids ~= nil then
        ADS_UsedFluids.collectServer(vehicle, consumableKey, drained)
    end

    M.raiseDirty(vehicle)
    return true, drained
end

function M.isConsumableInstalled(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    return state == nil or state.installed ~= false
end

function M.getMissingFieldFilter(vehicle)
    for _, key in ipairs(M.FIELD_FILTER_KEYS) do
        if not M.isConsumableInstalled(vehicle, key) and M.isConsumableApplicable(vehicle, key) then return key end
    end
end

function M.setConsumableInstalled(vehicle, consumableKey, installed)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.installed == nil then
        return false
    end

    if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    if consumableKey == "battery" and not installed and vehicle.isServer then
        ADS_Electrical.disconnectVehiclePower(vehicle)
    end
    state.installed = installed == true
    updateDerivedOilState(vehicle)
    return true
end

function M.dismantleConsumable(vehicle, consumableKey)
    if vehicle == nil or not vehicle.isServer
        or not canTransferPart(consumableKey)
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return false
    end
    if not M.setConsumableInstalled(vehicle, consumableKey, false) then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if consumableKey == "airFilter" then
        updateEngineAirSupplyLevel(spec)
    elseif consumableKey == "battery" and ADS_Electrical ~= nil
        and ADS_Electrical.setChargeState ~= nil then
        ADS_Electrical.setChargeState(vehicle, 0, 0)
        if ADS_Electrical.markDirty ~= nil then
            ADS_Electrical.markDirty(vehicle)
        end
    end

    M.raiseDirty(vehicle)
    return true
end

-- ----------------------------------------------------------
--                      PART TRANSFER
-- ----------------------------------------------------------

--- A service partner receives the consumable they remove by hand so they
--- can carry it away. Workshop removals belong to the vehicle's farm.
function M.getRemovedPartFarmId(vehicle, player)
    if player ~= nil and ADS_Workshop ~= nil and ADS_Workshop.hasServicePartner ~= nil
        and ADS_Workshop.hasServicePartner(vehicle, player.farmId) then
        return player.farmId
    end
    return vehicle:getOwnerFarmId()
end

do
--- Size grade of a graded consumable (battery, air filter) on this vehicle.
local function getPartGrade(vehicle, consumableKey)
    if ADS_VehicleProfile == nil or ADS_VehicleProfile.getConsumableGrade == nil then
        return nil
    end
    return ADS_VehicleProfile.getConsumableGrade(vehicle, consumableKey)
end

local function normalizePartGrade(grade)
    if grade == nil then
        return nil
    end
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.normalizeConsumableGrade ~= nil then
        return ADS_VehicleProfile.normalizeConsumableGrade(grade)
    end
    return string.upper(tostring(grade))
end

--- Localized text key of a PART_BLOCK_REASONS code.
function M.getPartBlockTextKey(reason)
    return PART_BLOCK_TEXT_KEYS[reason] or PART_BLOCK_TEXT_KEYS[M.PART_BLOCK_REASONS.NOT_APPLICABLE]
end

--- Access of the acting player. Without an explicit player the local one is
--- used (client presentation, single player). A server that cannot name the
--- player skips the check: canPlayerAccess without a player would test the
--- host's (or on a dedicated server no) farm, so server callers pass the
--- requesting player.
local function canPlayerWorkOn(vehicle, player)
    if player ~= nil and ADS_Workshop ~= nil and ADS_Workshop.canUseServiceTools ~= nil then
        return ADS_Workshop.canUseServiceTools(vehicle, player)
    end
    local accessHandler = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    if accessHandler == nil or accessHandler.canPlayerAccess == nil then
        return true
    end
    player = player or g_localPlayer
    if player == nil then
        return true
    end
    return accessHandler:canPlayerAccess(vehicle, player) ~= false
end

--- Rules shared by installing and removing a part: no workshop order running,
--- engine stopped, ignition off, access for the acting player.
local function getPartWorkBlockReason(vehicle, player)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return M.PART_BLOCK_REASONS.FOR_SALE
    end
    if isContractWorkLocked(vehicle) then
        return M.PART_BLOCK_REASONS.CONTRACT_LOCKED
    end
    -- A running workshop order owns the vehicle's parts.
    local carrier = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil
    if ADS_Maintenance ~= nil and ADS_Maintenance.isUnderService ~= nil
        and (ADS_Maintenance.isUnderService(vehicle)
            or (carrier ~= nil and ADS_Maintenance.isUnderService(carrier))) then
        return M.PART_BLOCK_REASONS.UNDER_SERVICE
    end

    local powerSource = carrier or vehicle
    if mowerService.getProfile(vehicle.spec_AdvancedDamageSystemImplement) and vehicle.getRootVehicle ~= nil then
        powerSource = vehicle:getRootVehicle() or vehicle
    end
    if powerSource.getIsMotorStarted ~= nil and powerSource:getIsMotorStarted() then
        return M.PART_BLOCK_REASONS.ENGINE_RUNNING
    end

    if MotorState ~= nil and powerSource.getMotorState ~= nil and powerSource:getMotorState() ~= MotorState.OFF then
        return M.PART_BLOCK_REASONS.IGNITION_ON
    end

    if not canPlayerWorkOn(vehicle, player) then
        return M.PART_BLOCK_REASONS.NO_PERMISSION
    end

    return nil
end

local function getPartFitBlockReason(vehicle, consumableKey, partState)
    if vehicle == nil or type(partState) ~= "table" or not canTransferPart(consumableKey)
        or (partState.targetId ~= nil and partState.targetId ~= consumableKey)
        or not M.isConsumableApplicable(vehicle, consumableKey) then
        return M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end

    if fieldFilterNameKeys[consumableKey] ~= nil and M.isConsumableInstalled(vehicle, consumableKey) then
        return M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end
    if normalizePartGrade(partState.grade) ~= normalizePartGrade(getPartGrade(vehicle, consumableKey)) then
        return M.PART_BLOCK_REASONS.WRONG_GRADE
    end
end

--- Hand fitting requires access to a stopped vehicle outside workshop service.
function M.getPartInstallBlockReason(vehicle, consumableKey, partState, player)
    return getPartFitBlockReason(vehicle, consumableKey, partState) or getPartWorkBlockReason(vehicle, player)
end

--- Why the installed part cannot be removed, or nil when it can. Same work
--- rules as the install (engine, ignition, access); the slot must hold a part.
function M.getPartRemoveBlockReason(vehicle, consumableKey, player)
    if vehicle == nil or not canTransferPart(consumableKey)
        or not M.isConsumableApplicable(vehicle, consumableKey)
        or not M.isConsumableInstalled(vehicle, consumableKey) then
        return M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end

    return getPartWorkBlockReason(vehicle, player)
end

--- Snapshot of the installed part. Its size grade follows the vehicle (only
--- a matching grade can be installed), the quality tier and the condition
--- values come from the consumable state. The battery charge is taken before
--- dismantle zeroes it.
function M.extractPartState(vehicle, consumableKey)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or not canTransferPart(consumableKey)
        or not M.isConsumableInstalled(vehicle, consumableKey) then
        return nil
    end

    if consumableKey == "battery" and vehicle.isServer then
        local schedule = vehicle.spec_AdvancedDamageSystem.adsUpdateSchedule
        if schedule and schedule.slow then
            ADS_Electrical.flushVehicleStorage(vehicle)
        elseif ADS_Electrical.flushElectricalInterval ~= nil then
            ADS_Electrical.flushElectricalInterval(vehicle)
        end
    end
    if consumableKey == "airFilter" then M.normalizeAirFilterState(state) end
    local spec = vehicle.spec_AdvancedDamageSystem
    return {
        grade = getPartGrade(vehicle, consumableKey),
        quality = M.getStateTier(state),
        health = state.health ~= nil and sanitizeNumber(state.health, M.DEFAULTS.BATTERY_HEALTH, 0.0001, 1) or nil,
        soc = consumableKey == "battery" and math.clamp(tonumber(spec.batterySoc) or 0, 0, 1) or nil,
        clogging = state.clogging ~= nil and sanitizeNumber(state.clogging, M.DEFAULTS.CLOGGING, 0, 1) or nil,
        permanentClogging = consumableKey == "airFilter"
            and sanitizeNumber(state.permanentClogging, state.clogging, 0, 1) or nil
    }
end

local function installPartState(vehicle, consumableKey, partState)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil then
        return false
    end
    if consumableKey == "airFilter" or consumableKey == "battery" then
        if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
            AdvancedDamageSystem.flushInactiveSimulation(vehicle)
        end
        state.installed = true
        state.tier = normalizeOilTier(partState.quality)
        if consumableKey == "battery" then
            state.health = M.DEFAULTS.BATTERY_HEALTH
            if state.manualReplacementPending ~= nil then state.manualReplacementPending = false end
            recordReplacementTime(vehicle, state)
        end
    elseif fieldFilterNameKeys[consumableKey] ~= nil and partState.isUsed == true then
        M.setConsumableInstalled(vehicle, consumableKey, true)
        state.tier = normalizeOilTier(partState.quality)
    elseif not M.replaceConsumable(vehicle, consumableKey, partState.quality) then
        return false
    end

    if state.health ~= nil and partState.health ~= nil then
        state.health = sanitizeNumber(partState.health, state.health, 0.0001, 1)
    end
    if state.clogging ~= nil then
        state.clogging = sanitizeNumber(partState.clogging, M.DEFAULTS.CLOGGING, 0, 1)
    end
    if consumableKey == "airFilter" then
        state.permanentClogging = sanitizeNumber(partState.permanentClogging, state.clogging, 0, 1)
        M.normalizeAirFilterState(state)
        -- Cleaning a used filter is not a replacement with a new one.
        if not M.isUsedAirFilter(state) then
            recordReplacementTime(vehicle, state)
        end
    end

    if consumableKey == "battery" and ADS_Electrical ~= nil and ADS_Electrical.rechargeBattery ~= nil then
        -- The charge travels with the part: its state of charge on the
        -- effective capacity of the installed battery (tier and health).
        local soc = sanitizeNumber(partState.soc, ADS_Electrical.DEFAULTS.BATTERY_SOC, 0, 1)
        ADS_Electrical.rechargeBattery(vehicle, soc)
    elseif consumableKey == "airFilter" then
        updateEngineAirSupplyLevel(vehicle.spec_AdvancedDamageSystem)
    end

    M.raiseDirty(vehicle)
    if ADS_Electrical ~= nil and ADS_Electrical.markDirty ~= nil then
        ADS_Electrical.markDirty(vehicle)
    end
    return true
end

--- Server: the hand action retains all player and workshop access checks.
function M.installPart(vehicle, consumableKey, partState, player)
    if vehicle == nil or not vehicle.isServer then return false, M.PART_BLOCK_REASONS.NOT_APPLICABLE end
    local reason = M.getPartInstallBlockReason(vehicle, consumableKey, partState, player)
    if reason ~= nil then return false, reason end
    return installPartState(vehicle, consumableKey, partState)
end

--- Server only. The caller cannot supply a different part or a bypass flag.
function M.installWorkshopPart(vehicle, order, procedure)
    local maintenance = ADS_Maintenance
    local spec = maintenance.getVehicleSpec(vehicle)
    if spec == nil or not vehicle.isServer or order == nil or procedure == nil or spec.workOrder ~= order
        or order.status ~= maintenance.WORK_ORDER_STATUS.RUNNING or order.procedures == nil or order.procedures[1] ~= procedure
        or procedure.type ~= maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE
        or procedure.status ~= maintenance.PROCEDURE_STATUS.RUNNING or procedure.stockCost == nil
        or (tonumber(procedure.remainingTime) or 1) > 0 then
        return false
    end
    local key, part = procedure.targetId, procedure.stockPartState
    if (key ~= "battery" and key ~= "airFilter") or getPartFitBlockReason(vehicle, key, part) ~= nil
        or normalizePartGrade(part.grade) == nil or M.getTierIndex(part.quality) == nil then
        return false
    end
    if key == "battery" then
        if part.health == nil or part.soc == nil then return false end
        ADS_Electrical.settleStockBattery(part)
    elseif part.clogging == nil then
        return false
    end
    return installPartState(vehicle, key, part)
end
end

--- Server: takes the installed part out and returns its state (for the loose
--- part item); the vehicle keeps an empty slot. The same work rules as the
--- install apply (getPartRemoveBlockReason).
--- Returns the part state, or nil and a PART_BLOCK_REASONS code.
function M.removePartToState(vehicle, consumableKey, player)
    if vehicle == nil or not vehicle.isServer or not canTransferPart(consumableKey) then
        return nil, M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end
    local reason = M.getPartRemoveBlockReason(vehicle, consumableKey, player)
    if reason ~= nil then
        return nil, reason
    end

    local partState = M.extractPartState(vehicle, consumableKey)
    if partState == nil or not M.dismantleConsumable(vehicle, consumableKey) then
        return nil, M.PART_BLOCK_REASONS.NOT_APPLICABLE
    end
    return partState
end

--- Workshop service: the old grease is pushed out and the point is filled
--- with fresh grease of the given type (default: the recommended type).
function M.lubricatePoint(vehicle, consumableKey, quality)
    local state = M.getConsumableState(vehicle, consumableKey)
    if state == nil or state.level == nil
        or M.LUBRICATION_KEYS[consumableKey] ~= true
        or not vehicle.isServer then
        return false
    end

    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        if AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.flushInactiveSimulation ~= nil then
            AdvancedDamageSystemImplement.flushInactiveSimulation(vehicle)
        end
    elseif AdvancedDamageSystem ~= nil and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    if consumableKey == "implementChainLubrication" then
        state.level = 1.0
        M.raiseDirty(vehicle)
        return true
    end
    local greaseType = quality ~= nil and normalizeGreaseType(quality) or M.getRecommendedGreaseType(consumableKey, vehicle)

    -- A paid, queued order from before the split still covers the full unit.
    if consumableKey == "workUnitLubrication" and M.hasSplitHarvestGrease(vehicle) then
        for _, key in ipairs(M.HARVEST_LUBRICATION_KEYS) do
            if M.isConsumableApplicable(vehicle, key) then
                local point = M.getConsumableState(vehicle, key)
                point.level = 1.0
                setGreaseShares(point, createGreaseShares(greaseType))
            end
        end
        M.raiseDirty(vehicle)
        return true
    end
    state.level = 1.0
    setGreaseShares(state, createGreaseShares(greaseType))
    M.raiseDirty(vehicle)
    return true
end

function M.tightenFasteners(vehicle, consumableKey, deltaLevel, options)
    local key = consumableKey or M.IMPLEMENT_FASTENERS_KEY
    local state = M.getConsumableState(vehicle, key)
    if state == nil or state.level == nil
        or M.FASTENERS_KEYS[key] ~= true
        or not vehicle.isServer then
        return false
    end

    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale ~= nil
        and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return false
    end
    if options == nil or options.ignoreContract ~= true then
        if isContractWorkLocked(vehicle) then
            return false
        end
    end

    local implSpec = vehicle.spec_AdvancedDamageSystemImplement
    if implSpec ~= nil and (options == nil or options.skipFlush ~= true)
        and AdvancedDamageSystemImplement ~= nil
        and AdvancedDamageSystemImplement.flushInactiveSimulation ~= nil then
        AdvancedDamageSystemImplement.flushInactiveSimulation(vehicle)
    end

    local currentLevel = sanitizeNumber(state.level, M.DEFAULTS.LEVEL, 0.0, 1.0)
    local newLevel = 1.0
    if deltaLevel ~= nil then
        local delta = tonumber(deltaLevel) or 0
        if delta <= 0 or currentLevel >= 1.0 then
            return false
        end
        newLevel = math.clamp(currentLevel + delta, 0.0, 1.0)
    elseif currentLevel >= 1.0 then
        return false
    end

    state.level = newLevel
    if newLevel >= 0.999 or deltaLevel == nil then
        state.level = 1.0
        state.lastReplacementOperatingHours = getCurrentOperatingHours(vehicle, implSpec or vehicle.spec_AdvancedDamageSystem)
    end
    if options == nil or options.deferDirty ~= true then
        M.raiseDirty(vehicle)
    else
        protectServiceFromSetup(vehicle)
    end
    return true
end

function M.restoreEngineConsumables(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.motorOil = createOilState()
    spec.consumables.oilFilter = createFilterState()
    spec.consumables.airFilter = createAirFilterState()
    spec.engineAirSupplyLevel = M.DEFAULTS.LEVEL
    updateDerivedOilState(vehicle)
    return true
end

function M.restoreTransmissionHydraulicConsumables(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.transmissionHydraulicOil = createOilState()
    spec.consumables.transmissionHydraulicOilFilter = createFilterState()
    spec.transmissionHydraulicLubricationLevel = M.DEFAULTS.LEVEL
    spec.consumables.hydraulicOil = createOilState()
    spec.consumables.hydraulicOilFilter = createFilterState()
    spec.hydraulicLubricationLevel = M.DEFAULTS.LEVEL
    return true
end

function M.restoreFuelFilter(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.fuelFilter = createFilterState()
    return true
end

function M.restoreCoolant(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.coolant = createCoolantState()
    return true
end

function M.restoreBattery(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.consumables.battery = createBatteryState()
    if ADS_Electrical ~= nil and ADS_Electrical.rechargeBattery ~= nil then
        ADS_Electrical.rechargeBattery(vehicle)
    end
    return true
end

function M.restoreAfterMaintenance(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    spec.radiatorClogging = M.DEFAULTS.CLOGGING
    spec.airIntakeClogging = M.DEFAULTS.CLOGGING
    for _, key in ipairs(OPTIONAL_GREASE_KEYS) do
        if hasOptionalGreasePoint(vehicle, key) then
            spec.consumables[key] = createLubricationState(key, vehicle)
        end
    end
    spec.consumables.workUnitLubrication = createLubricationState()
    spec.consumables.chassisLubrication = createLubricationState()
    spec.consumables.loaderLubrication = createLubricationState()
    spec.consumables.hitchLubrication = createLubricationState("hitchLubrication")
    M.restoreEngineConsumables(vehicle)
    M.restoreTransmissionHydraulicConsumables(vehicle)
    M.restoreFuelFilter(vehicle)
    M.restoreCoolant(vehicle)
    M.restoreBattery(vehicle)
    M.raiseDirty(vehicle)
    return true
end

function M.normalizeCloggingState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.radiatorClogging = math.clamp(tonumber(spec.radiatorClogging) or 0, 0.0, 1.0)
    spec.airIntakeClogging = math.clamp(tonumber(spec.airIntakeClogging) or 0, 0.0, 1.0)
    M.raiseDirty(vehicle)
end

local function getFieldInspectionSpec(vehicle)
    return vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement) or nil
end

function M.getFieldVisualInspection(vehicle)
    local spec = getFieldInspectionSpec(vehicle)
    return spec ~= nil and spec.fieldInspection or nil
end

function M.cancelFieldVisualInspection(vehicle)
    local inspection = M.getFieldVisualInspection(vehicle)
    if inspection == nil then
        return false
    end

    resetFieldInspectionState(inspection, false)
    if ADS_Audio ~= nil then
        ADS_Audio.stop(vehicle, "vehicle.inspection")
    end
    return true
end

function M.completeFieldVisualInspection(vehicle)
    local inspection = M.getFieldVisualInspection(vehicle)
    if inspection == nil then
        return false
    end

    resetFieldInspectionState(inspection, true)
    if ADS_Audio ~= nil then
        ADS_Audio.stop(vehicle, "vehicle.inspection")
    end
    return true
end

function M.advanceFieldVisualInspection(vehicle, dt)
    local inspection = M.getFieldVisualInspection(vehicle)
    if inspection == nil then
        return nil, nil, false
    end

    inspection.elapsedTime = math.min(inspection.elapsedTime + dt, inspection.duration)
    return inspection.elapsedTime, inspection.duration, inspection.elapsedTime >= inspection.duration
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    local consumablesKey = key .. ".consumables"
    xmlFile:setValue(key .. "#radiatorClogging", math.max(spec.radiatorClogging or 0, 0))
    xmlFile:setValue(key .. "#radiatorFanAutoIntervalMinutes", spec.radiatorFanAutoIntervalMinutes or 0)
    xmlFile:setValue(key .. "#airIntakeClogging", math.max(spec.airIntakeClogging or 0, 0))
    for _, id in ipairs(OPTIONAL_GREASE_KEYS) do
        local state = consumables[id]
        if state and M.isConsumableApplicable(vehicle, id) then
            local path = consumablesKey .. "." .. id
            xmlFile:setValue(path .. "#level", state.level)
            if state.lastReplacementOperatingHours ~= nil then
                xmlFile:setValue(path .. "#replacementHours", state.lastReplacementOperatingHours)
            end
            for _, name in ipairs(M.GREASE_TYPES) do
                xmlFile:setValue(path .. "#" .. GREASE_SHARE_ATTRIBUTES[name], state.greaseShares[name])
            end
        end
    end
    xmlFile:setValue(consumablesKey .. ".workUnitLubrication#level", sanitizeNumber(consumables.workUnitLubrication.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".chassisLubrication#level", sanitizeNumber(consumables.chassisLubrication.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".loaderLubrication#level", sanitizeNumber(consumables.loaderLubrication.level, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".hitchLubrication#level", sanitizeNumber(consumables.hitchLubrication.level, 1.0, 0.0, 1.0))
    for _, consumableKey in ipairs(GREASE_POINT_KEYS) do
        local shares = normalizeGreaseShares(consumables[consumableKey].greaseShares, consumables[consumableKey].tier)
        for _, greaseType in ipairs(M.GREASE_TYPES) do
            xmlFile:setValue(
                consumablesKey .. "." .. consumableKey .. "#" .. GREASE_SHARE_ATTRIBUTES[greaseType],
                shares[greaseType]
            )
        end
    end
    xmlFile:setValue(consumablesKey .. ".motorOil#level", sanitizeNumber(motorOil.level, 1.0, 0.0, getFluidLevelCeiling("motorOil")))
    xmlFile:setValue(consumablesKey .. ".motorOil#quality", sanitizeNumber(motorOil.quality, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".motorOil#tier", motorOil.tier or "ORIGINAL")
    if xmlFile.removeProperty ~= nil then
        xmlFile:removeProperty(consumablesKey .. ".motorOil#contamination")
    end
    xmlFile:setValue(
        consumablesKey .. ".engineDeposits#level",
        sanitizeNumber(consumables.engineDeposits.level, M.DEFAULTS.DEPOSITS, 0.0, 1.0)
    )
    xmlFile:setValue(consumablesKey .. ".oilFilter#clogging", sanitizeNumber(consumables.oilFilter.clogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".oilFilter#tier", consumables.oilFilter.tier or "ORIGINAL")
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOil#level",
        sanitizeNumber(transmissionHydraulicOil.level, 1.0, 0.0, getFluidLevelCeiling("transmissionHydraulicOil"))
    )
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOil#quality",
        sanitizeNumber(transmissionHydraulicOil.quality, 1.0, 0.0, 1.0)
    )
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOil#tier",
        transmissionHydraulicOil.tier or "ORIGINAL"
    )
    if xmlFile.removeProperty ~= nil then
        xmlFile:removeProperty(consumablesKey .. ".transmissionHydraulicOil#contamination")
    end
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOilFilter#clogging",
        sanitizeNumber(consumables.transmissionHydraulicOilFilter.clogging, 0.0, 0.0, 1.0)
    )
    xmlFile:setValue(
        consumablesKey .. ".transmissionHydraulicOilFilter#tier",
        consumables.transmissionHydraulicOilFilter.tier or "ORIGINAL"
    )
    -- Only machines with separate hydraulics keep the hydraulic oil.
    if M.isConsumableApplicable(vehicle, "hydraulicOil") then
        local hydraulicOil, hydraulicOilFilter = consumables.hydraulicOil, consumables.hydraulicOilFilter
        xmlFile:setValue(consumablesKey .. ".hydraulicOil#level", sanitizeNumber(hydraulicOil.level, 1.0, 0.0, getFluidLevelCeiling("hydraulicOil")))
        xmlFile:setValue(consumablesKey .. ".hydraulicOil#quality", sanitizeNumber(hydraulicOil.quality, 1.0, 0.0, 1.0))
        xmlFile:setValue(consumablesKey .. ".hydraulicOil#tier", hydraulicOil.tier or "ORIGINAL")
        xmlFile:setValue(consumablesKey .. ".hydraulicOilFilter#clogging",
            sanitizeNumber(hydraulicOilFilter.clogging, 0.0, 0.0, 1.0))
        xmlFile:setValue(consumablesKey .. ".hydraulicOilFilter#tier", hydraulicOilFilter.tier or "ORIGINAL")
    end
    xmlFile:setValue(consumablesKey .. ".airFilter#clogging", sanitizeNumber(consumables.airFilter.clogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".airFilter#permanentClogging",
        sanitizeNumber(consumables.airFilter.permanentClogging, consumables.airFilter.clogging, 0, 1))
    xmlFile:setValue(consumablesKey .. ".airFilter#tier", consumables.airFilter.tier or "ORIGINAL")
    xmlFile:setValue(consumablesKey .. ".airFilter#installed", consumables.airFilter.installed ~= false)
    for _, filterKey in ipairs(M.FIELD_FILTER_KEYS) do
        xmlFile:setValue(consumablesKey .. "." .. filterKey .. "#installed", consumables[filterKey].installed ~= false)
    end
    xmlFile:setValue(key .. "#engineAirSupplyLevel", sanitizeNumber(spec.engineAirSupplyLevel, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".fuelFilter#clogging", sanitizeNumber(consumables.fuelFilter.clogging, 0.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".fuelFilter#tier", consumables.fuelFilter.tier or "ORIGINAL")
    xmlFile:setValue(consumablesKey .. ".coolant#level", sanitizeNumber(coolant.level, 1.0, 0.0, getFluidLevelCeiling("coolant")))
    xmlFile:setValue(consumablesKey .. ".coolant#quality", sanitizeNumber(coolant.quality, 1.0, 0.0, 1.0))
    xmlFile:setValue(consumablesKey .. ".coolant#tier", coolant.tier or "ORIGINAL")
    xmlFile:setValue(consumablesKey .. ".battery#health", sanitizeNumber(consumables.battery.health, 1.0, 0.0001, 1.0))
    xmlFile:setValue(consumablesKey .. ".battery#tier", consumables.battery.tier or "ORIGINAL")
    xmlFile:setValue(consumablesKey .. ".battery#installed", consumables.battery.installed ~= false)

    for _, consumableKey in ipairs(MANUAL_FLUID_KEYS) do
        xmlFile:setValue(consumablesKey .. "." .. consumableKey .. "#manualReplacementPending",
            consumables[consumableKey].manualReplacementPending == true)
    end

    if consumables.implementFasteners ~= nil then
        mowerService.saveSlots(consumables, xmlFile, consumablesKey, mowerService.greaseKeys, mowerService.fluidKeys)
    end
    xmlFile:setValue(consumablesKey .. "#replacementHoursMigrated", true)
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        local replacementHours = consumables[consumableKey].lastReplacementOperatingHours
        if replacementHours ~= nil then
            xmlFile:setValue(
                consumablesKey .. "." .. consumableKey .. "#replacementHours",
                sanitizeNumber(replacementHours, 0, 0)
            )
        end
    end
end

local function loadOilQuality(xmlFile, qualityKey, legacyContaminationKey, fallback)
    local quality = sanitizeNumber(xmlFile:getValue(qualityKey, fallback), fallback, 0.0, 1.0)
    local legacyContamination = sanitizeNumber(
        xmlFile:getValue(legacyContaminationKey, 0.0),
        0.0,
        0.0,
        1.0
    )
    return math.max(quality - legacyContamination, 0.0)
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    local consumablesKey = key .. ".consumables"
    spec.radiatorClogging = math.max(xmlFile:getValue(key .. "#radiatorClogging", spec.radiatorClogging), 0)
    local fanInterval = xmlFile:getValue(key .. "#radiatorFanAutoIntervalMinutes", 0)
    spec.radiatorFanAutoIntervalMinutes = M.isRadiatorFanAutoIntervalValid(fanInterval) and fanInterval or 0
    spec.radiatorFanAutoElapsed = 0
    spec.airIntakeClogging = math.max(xmlFile:getValue(key .. "#airIntakeClogging", spec.airIntakeClogging), 0)
    -- A missing harvest group starts with factory grease. The former
    -- shared hitch state is migrated after reading its legacy fields below.
    for _, id in ipairs(OPTIONAL_GREASE_KEYS) do
        if hasOptionalGreasePoint(vehicle, id) then
            local state = createLubricationState(id, vehicle)
            local path = consumablesKey .. "." .. id
            state.level = sanitizeNumber(xmlFile:getValue(path .. "#level"), 1, 0, 1)
            state.lastReplacementOperatingHours = xmlFile:getValue(path .. "#replacementHours")
            local shares = {}
            for _, name in ipairs(M.GREASE_TYPES) do
                shares[name] = xmlFile:getValue(path .. "#" .. GREASE_SHARE_ATTRIBUTES[name])
            end
            setGreaseShares(state, shares)
            consumables[id] = state
        end
    end
    consumables.workUnitLubrication.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".workUnitLubrication#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.chassisLubrication.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".chassisLubrication#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.loaderLubrication.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".loaderLubrication#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.hitchLubrication.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".hitchLubrication#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    -- Savegames from before grease types hold a quality score (split
    -- between its neighbouring slots); older ones hold Original grease.
    for _, consumableKey in ipairs(GREASE_POINT_KEYS) do
        local state = consumables[consumableKey]
        local pointKey = consumablesKey .. "." .. consumableKey
        local shares = nil
        for _, greaseType in ipairs(M.GREASE_TYPES) do
            local share = xmlFile:getValue(pointKey .. "#" .. GREASE_SHARE_ATTRIBUTES[greaseType])
            if share ~= nil then
                shares = shares or {}
                shares[greaseType] = share
            end
        end
        if shares == nil then
            shares = getGreaseSharesFromScore(xmlFile:getValue(pointKey .. "#greaseScore", 2))
        end
        setGreaseShares(state, shares)
    end
    consumables.motorOil.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".motorOil#level", consumables.motorOil.level),
        1.0,
        0.0,
        getFluidLevelCeiling("motorOil")
    )
    consumables.motorOil.quality = loadOilQuality(
        xmlFile,
        consumablesKey .. ".motorOil#quality",
        consumablesKey .. ".motorOil#contamination",
        consumables.motorOil.quality
    )
    consumables.motorOil.tier = normalizeOilTier(
        xmlFile:getValue(consumablesKey .. ".motorOil#tier", consumables.motorOil.tier)
    )
    consumables.engineDeposits.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".engineDeposits#level", M.DEFAULTS.DEPOSITS),
        M.DEFAULTS.DEPOSITS,
        0.0,
        1.0
    )
    consumables.oilFilter.clogging = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".oilFilter#clogging", consumables.oilFilter.clogging),
        0.0,
        0.0,
        1.0
    )
    consumables.oilFilter.tier = normalizeOilTier(
        xmlFile:getValue(consumablesKey .. ".oilFilter#tier", consumables.oilFilter.tier)
    )
    consumables.transmissionHydraulicOil.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".transmissionHydraulicOil#level", consumables.transmissionHydraulicOil.level),
        1.0,
        0.0,
        getFluidLevelCeiling("transmissionHydraulicOil")
    )
    consumables.transmissionHydraulicOil.quality = loadOilQuality(
        xmlFile,
        consumablesKey .. ".transmissionHydraulicOil#quality",
        consumablesKey .. ".transmissionHydraulicOil#contamination",
        consumables.transmissionHydraulicOil.quality
    )
    consumables.transmissionHydraulicOil.tier = normalizeOilTier(
        xmlFile:getValue(
            consumablesKey .. ".transmissionHydraulicOil#tier",
            consumables.transmissionHydraulicOil.tier
        )
    )
    consumables.transmissionHydraulicOilFilter.clogging = sanitizeNumber(
        xmlFile:getValue(
            consumablesKey .. ".transmissionHydraulicOilFilter#clogging",
            consumables.transmissionHydraulicOilFilter.clogging
        ),
        0.0,
        0.0,
        1.0
    )
    consumables.transmissionHydraulicOilFilter.tier = normalizeOilTier(
        xmlFile:getValue(
            consumablesKey .. ".transmissionHydraulicOilFilter#tier",
            consumables.transmissionHydraulicOilFilter.tier
        )
    )
    local hydraulicOilLevel = xmlFile:getValue(consumablesKey .. ".hydraulicOil#level")
    if hydraulicOilLevel ~= nil then
        local hydraulicOil, hydraulicOilFilter = consumables.hydraulicOil, consumables.hydraulicOilFilter
        hydraulicOil.level = sanitizeNumber(hydraulicOilLevel, 1.0, 0.0, getFluidLevelCeiling("hydraulicOil"))
        hydraulicOil.quality = sanitizeNumber(
            xmlFile:getValue(consumablesKey .. ".hydraulicOil#quality", hydraulicOil.quality), 1.0, 0.0, 1.0)
        hydraulicOil.tier = normalizeOilTier(xmlFile:getValue(consumablesKey .. ".hydraulicOil#tier", hydraulicOil.tier))
        hydraulicOilFilter.clogging = sanitizeNumber(
            xmlFile:getValue(consumablesKey .. ".hydraulicOilFilter#clogging", hydraulicOilFilter.clogging), 0.0, 0.0, 1.0)
        hydraulicOilFilter.tier = normalizeOilTier(
            xmlFile:getValue(consumablesKey .. ".hydraulicOilFilter#tier", hydraulicOilFilter.tier))
        spec.hydraulicOilMigrationPending = nil
    else
        -- Decided in finalizeLoadedState, once the circuit is known.
        spec.hydraulicOilMigrationPending = true
    end
    consumables.airFilter.clogging = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".airFilter#clogging", consumables.airFilter.clogging),
        0.0,
        0.0,
        1.0
    )
    consumables.airFilter.permanentClogging = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".airFilter#permanentClogging"),
        consumables.airFilter.clogging, 0, 1
    )
    M.normalizeAirFilterState(consumables.airFilter)
    consumables.airFilter.tier = normalizeOilTier(
        xmlFile:getValue(consumablesKey .. ".airFilter#tier", consumables.airFilter.tier)
    )
    consumables.airFilter.installed = xmlFile:getValue(
        consumablesKey .. ".airFilter#installed",
        true
    ) ~= false
    for _, filterKey in ipairs(M.FIELD_FILTER_KEYS) do
        consumables[filterKey].installed = xmlFile:getValue(consumablesKey .. "." .. filterKey .. "#installed", true) ~= false
    end
    local derivedAirSupplyLevel = 1.0 - math.max(spec.airIntakeClogging, consumables.airFilter.clogging)
    spec.engineAirSupplyLevel = sanitizeNumber(
        xmlFile:getValue(key .. "#engineAirSupplyLevel", derivedAirSupplyLevel),
        derivedAirSupplyLevel,
        0.0,
        1.0
    )
    consumables.fuelFilter.clogging = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".fuelFilter#clogging", consumables.fuelFilter.clogging),
        0.0,
        0.0,
        1.0
    )
    consumables.fuelFilter.tier = normalizeOilTier(
        xmlFile:getValue(consumablesKey .. ".fuelFilter#tier", consumables.fuelFilter.tier)
    )
    consumables.coolant.level = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".coolant#level", consumables.coolant.level),
        M.DEFAULTS.LEVEL,
        0.0,
        getFluidLevelCeiling("coolant")
    )
    consumables.coolant.quality = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".coolant#quality", consumables.coolant.quality),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    consumables.coolant.tier = normalizeOilTier(
        xmlFile:getValue(
            consumablesKey .. ".coolant#tier",
            consumables.coolant.tier
        )
    )
    consumables.battery.health = sanitizeNumber(
        xmlFile:getValue(consumablesKey .. ".battery#health", consumables.battery.health),
        M.DEFAULTS.BATTERY_HEALTH,
        0.0001,
        1.0
    )
    consumables.battery.tier = normalizeOilTier(
        xmlFile:getValue(
            consumablesKey .. ".battery#tier",
            consumables.battery.tier
        )
    )
    consumables.battery.installed = xmlFile:getValue(
        consumablesKey .. ".battery#installed",
        true
    ) ~= false

    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        local replacementHours = tonumber(
            xmlFile:getValue(consumablesKey .. "." .. consumableKey .. "#replacementHours")
        )
        if replacementHours ~= nil then
            consumables[consumableKey].lastReplacementOperatingHours = math.max(replacementHours, 0)
        end
    end
    local shaft = consumables.ptoLubrication
    if shaft and xmlFile:getValue(consumablesKey .. ".ptoLubrication#level") == nil
        and xmlFile:getValue(consumablesKey .. ".hitchLubrication#level") ~= nil then
        local hitch = consumables.hitchLubrication
        shaft.level = hitch.level
        shaft.lastReplacementOperatingHours = hitch.lastReplacementOperatingHours
        setGreaseShares(shaft, hitch.greaseShares)
    end
    if not xmlFile:getValue(consumablesKey .. "#replacementHoursMigrated", false) then
        repairZeroReplacementHours(vehicle)
    end
    for _, consumableKey in ipairs(MANUAL_FLUID_KEYS) do
        consumables[consumableKey].manualReplacementPending = xmlFile:getValue(
            consumablesKey .. "." .. consumableKey .. "#manualReplacementPending", false) == true
    end
    mowerService.ensureSlots(spec, consumables)
    if consumables.implementFasteners ~= nil then
        mowerService.loadSlots(consumables, xmlFile, consumablesKey, mowerService.greaseKeys, mowerService.fluidKeys)
    end
    M.normalizeState(vehicle)
end

function mowerService.saveSlots(consumables, xmlFile, consumablesKey, greaseKeys, fluidKeys)
    for _, consumableKey in ipairs(greaseKeys) do
        local state = consumables[consumableKey]
        if state ~= nil then
            local pointKey = consumablesKey .. "." .. consumableKey
            xmlFile:setValue(pointKey .. "#level", sanitizeNumber(state.level, M.DEFAULTS.LEVEL, 0.0, 1.0))
            if consumableKey ~= "implementChainLubrication" then
                local shares = normalizeGreaseShares(state.greaseShares, state.tier)
                for _, greaseType in ipairs(M.GREASE_TYPES) do
                    xmlFile:setValue(pointKey .. "#" .. GREASE_SHARE_ATTRIBUTES[greaseType], shares[greaseType])
                end
            end
            if state.lastReplacementOperatingHours ~= nil then
                xmlFile:setValue(pointKey .. "#replacementHours", sanitizeNumber(state.lastReplacementOperatingHours, 0, 0))
            end
        end
    end
    local fastenersState = consumables[M.IMPLEMENT_FASTENERS_KEY]
    local fastenersKey = consumablesKey .. "." .. M.IMPLEMENT_FASTENERS_KEY
    xmlFile:setValue(
        fastenersKey .. "#level",
        sanitizeNumber(fastenersState.level, M.DEFAULTS.LEVEL, 0.0, 1.0)
    )
    if fastenersState.lastReplacementOperatingHours ~= nil then
        xmlFile:setValue(
            fastenersKey .. "#replacementHours",
            sanitizeNumber(fastenersState.lastReplacementOperatingHours, 0, 0)
        )
    end
    for _, key in ipairs(fluidKeys) do
        local state = consumables[key]
        if state ~= nil then
            for _, field in ipairs(workingFluidFields(key)) do
                local value = state[field[1]]
                if value ~= nil then xmlFile:setValue(consumablesKey .. "." .. key .. "#" .. (field[7] or field[1]), value) end
            end
        end
    end
end

function M.saveImplementState(vehicle, xmlFile, key)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or xmlFile == nil then
        return
    end
    local consumables = ensureImplementConsumables(spec)
    local consumablesKey = key .. ".consumables"
    mowerService.saveSlots(consumables, xmlFile, consumablesKey, getImplementLubricationKeys(vehicle),
        getImplementFluidKeys(spec) or mowerService.noFluidKeys)
end

function mowerService.loadSlots(consumables, xmlFile, consumablesKey, greaseKeys, fluidKeys)
    for _, consumableKey in ipairs(greaseKeys) do
        local state = consumables[consumableKey]
        if state ~= nil then
            local pointKey = consumablesKey .. "." .. consumableKey
            state.level = sanitizeNumber(
                xmlFile:getValue(pointKey .. "#level", M.DEFAULTS.LEVEL),
                M.DEFAULTS.LEVEL,
                0.0,
                1.0
            )
            if consumableKey ~= "implementChainLubrication" then
                local shares = nil
                for _, greaseType in ipairs(M.GREASE_TYPES) do
                    local share = xmlFile:getValue(pointKey .. "#" .. GREASE_SHARE_ATTRIBUTES[greaseType])
                    if share ~= nil then
                        shares = shares or {}
                        shares[greaseType] = share
                    end
                end
                if shares ~= nil then
                    setGreaseShares(state, shares)
                else
                    setGreaseShares(state, createGreaseShares(M.getRecommendedGreaseType(consumableKey)))
                end
            end
            local replacementHours = tonumber(xmlFile:getValue(pointKey .. "#replacementHours"))
            state.lastReplacementOperatingHours = replacementHours ~= nil and math.max(replacementHours, 0) or nil
        end
    end
    local fastenersState = consumables[M.IMPLEMENT_FASTENERS_KEY]
    local fastenersKey = consumablesKey .. "." .. M.IMPLEMENT_FASTENERS_KEY
    fastenersState.level = sanitizeNumber(
        xmlFile:getValue(fastenersKey .. "#level", M.DEFAULTS.LEVEL),
        M.DEFAULTS.LEVEL,
        0.0,
        1.0
    )
    local fastenersReplacementHours = tonumber(xmlFile:getValue(fastenersKey .. "#replacementHours"))
    fastenersState.lastReplacementOperatingHours =
        fastenersReplacementHours ~= nil and math.max(fastenersReplacementHours, 0) or nil
    for _, key in ipairs(fluidKeys) do
        local state = consumables[key]
        if state ~= nil then
            for _, field in ipairs(workingFluidFields(key)) do
                local value = xmlFile:getValue(consumablesKey .. "." .. key .. "#" .. (field[7] or field[1]), field[4])
                state[field[1]] = normalizeWorkingFluidField(field, value, key)
            end
        end
    end
end

function M.loadImplementState(vehicle, xmlFile, key)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or xmlFile == nil then
        return
    end
    -- Resolve optional oil and filter slots after capability detection.
    M.normalizeImplementState(vehicle)
    local consumables = spec.consumables
    local consumablesKey = key .. ".consumables"
    mowerService.loadSlots(consumables, xmlFile, consumablesKey, getImplementLubricationKeys(vehicle),
        getImplementFluidKeys(spec) or mowerService.noFluidKeys)
end

-- ==========================================================
--                   NETWORK SYNCHRONIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                       INITIAL STREAM
-- ----------------------------------------------------------

-- The high bit of the existing filter-tier byte carries an empty slot.
-- An old save/stream supplies a plain tier, which means the filter is fitted.
local FIELD_FILTER_MISSING_BIT = 128

local function writeFieldFilterTier(streamId, filter)
    local tier = M.OIL_TIERS[filter.tier or "ORIGINAL"] or 2
    streamWriteUInt8(streamId, filter.installed == false and tier + FIELD_FILTER_MISSING_BIT or tier)
end

local function readFieldFilterTier(streamId, filter)
    local tier = streamReadUInt8(streamId)
    filter.installed = tier < FIELD_FILTER_MISSING_BIT
    filter.tier = M.OIL_TIERS[tier % FIELD_FILTER_MISSING_BIT] or "ORIGINAL"
end

-- Preserve dipstick, dashboard and operating boundaries in the existing Float32 field.
local function serviceLevelLimit(fluidKey, level)
    if not fluidKey then return M.LUBRICATION_LEVEL_FULL end
    if fluidKey == "motorOil" then
        local c = ADS_Config.CONSUMABLES
        if math.abs(level - c.MOTOR_OIL_NEAR_MIN_LEVEL) < 2^-24 then return c.MOTOR_OIL_NEAR_MIN_LEVEL end
        if math.abs(level - c.MOTOR_OIL_LOW_LEVEL_THRESHOLD) < 2^-24 then return c.MOTOR_OIL_LOW_LEVEL_THRESHOLD end
        if math.abs(level - c.MOTOR_OIL_LEVEL_WARNING) < 2^-24 then return c.MOTOR_OIL_LEVEL_WARNING end
        local operating = ADS_Config.getMotorOilOperatingMinimum()
        if math.abs(level - operating) < 2^-24 then return operating end
        if math.abs(level - c.MOTOR_OIL_LEVEL_CRITICAL) < 2^-24 then return c.MOTOR_OIL_LEVEL_CRITICAL end
    end
    return getFluidTopUpLevel()
end

-- Reserve the nearest Float32 for the exact limit, as for implements below.
-- Only move neighbouring values which would round onto that same number.
local function writeServiceLevel(streamId, level, fluidKey)
    level = sanitizeNumber(level, M.DEFAULTS.LEVEL, 0, fluidKey and getFluidLevelCeiling(fluidKey) or 1)
    local limit = serviceLevelLimit(fluidKey, level)
    if not fluidKey and level < 1 and level > 1 - 2^-24 then
        -- The workshop accepts even the last fraction the grease gun ignores.
        level = 1 - 2^-24
    elseif level ~= limit and math.abs(level - limit) < 2^-24 then
        local rounded = ADS_Utils.toFloat32(level)
        if rounded == ADS_Utils.toFloat32(limit) then
            level = math.max(0, rounded + (level < limit and -2^-24 or 2^-24))
        end
    end
    streamWriteFloat32(streamId, level)
end

local function readServiceLevel(streamId, fluidKey)
    local level = sanitizeNumber(streamReadFloat32(streamId), M.DEFAULTS.LEVEL, 0,
        fluidKey and getFluidLevelCeiling(fluidKey) or 1)
    local limit = serviceLevelLimit(fluidKey, level)
    if math.abs(level - limit) < 2^-24 and level == ADS_Utils.toFloat32(limit) then return limit end
    return level
end

local function writeGreaseShares(streamId, state)
    -- Factory and freshly serviced points need no temporary mixture per client.
    local shares = state.greaseShares
    if shares == nil or shares[state.tier] ~= 1 then
        shares = normalizeGreaseShares(shares, state.tier)
    end
    for _, name in ipairs(M.GREASE_TYPES) do
        local share = shares[name] or 0
        -- The gun tests a normalized mixture. Only near the purity limit
        -- can rounding the three shares independently change that decision.
        if math.abs(share - GREASE_PURE_SHARE) < 2^-24 then
            local total = 0
            for _, other in ipairs(M.GREASE_TYPES) do
                total = total + ADS_Utils.toFloat32(shares[other])
            end
            local rounded = ADS_Utils.toFloat32(share)
            if (rounded / total < GREASE_PURE_SHARE) ~= (share < GREASE_PURE_SHARE) then
                -- Two steps cover opposite rounding of the main type and the remainder.
                share = rounded + (share < GREASE_PURE_SHARE and -2^-23 or 2^-23)
            end
        end
        streamWriteFloat32(streamId, share)
    end
end

function M.writeStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    streamWriteFloat32(streamId, sanitizeNumber(spec.radiatorClogging, 0, 0))
    streamWriteFloat32(streamId, sanitizeNumber(spec.airIntakeClogging, 0, 0))
    writeServiceLevel(streamId, consumables.workUnitLubrication.level)
    writeServiceLevel(streamId, consumables.chassisLubrication.level)
    writeServiceLevel(streamId, consumables.loaderLubrication.level)
    writeServiceLevel(streamId, consumables.hitchLubrication.level)
    for _, consumableKey in ipairs(GREASE_POINT_KEYS) do
        writeGreaseShares(streamId, consumables[consumableKey])
    end
    writeServiceLevel(streamId, motorOil.level, "motorOil")
    streamWriteFloat32(streamId, sanitizeNumber(motorOil.quality, 1.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[motorOil.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.engineDeposits.level, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId, sanitizeNumber(consumables.oilFilter.clogging, 0.0, 0.0, 1.0))
    writeFieldFilterTier(streamId, consumables.oilFilter)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.airFilter.clogging, 0.0, 0.0, 1.0))
    streamWriteFloat32(streamId,
        sanitizeNumber(consumables.airFilter.permanentClogging, consumables.airFilter.clogging, 0, 1))
    streamWriteUInt8(streamId, M.OIL_TIERS[consumables.airFilter.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(spec.engineAirSupplyLevel, 1.0, 0.0, 1.0))
    writeServiceLevel(streamId, transmissionHydraulicOil.level, "transmissionHydraulicOil")
    streamWriteFloat32(streamId, sanitizeNumber(transmissionHydraulicOil.quality, 1.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[transmissionHydraulicOil.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.transmissionHydraulicOilFilter.clogging, 0.0, 0.0, 1.0))
    writeFieldFilterTier(streamId, consumables.transmissionHydraulicOilFilter)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.fuelFilter.clogging, 0.0, 0.0, 1.0))
    writeFieldFilterTier(streamId, consumables.fuelFilter)
    streamWriteFloat32(streamId, sanitizeNumber(consumables.battery.health, 1.0, 0.0001, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[consumables.battery.tier or "ORIGINAL"] or 2)
    writeServiceLevel(streamId, coolant.level, "coolant")
    streamWriteFloat32(streamId, sanitizeNumber(coolant.quality, 1.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[coolant.tier or "ORIGINAL"] or 2)
    local hydraulicOil, hydraulicOilFilter = consumables.hydraulicOil, consumables.hydraulicOilFilter
    writeServiceLevel(streamId, hydraulicOil.level, "hydraulicOil")
    streamWriteFloat32(streamId, sanitizeNumber(hydraulicOil.quality, 1.0, 0.0, 1.0))
    streamWriteUInt8(streamId, M.OIL_TIERS[hydraulicOil.tier or "ORIGINAL"] or 2)
    streamWriteFloat32(streamId, sanitizeNumber(hydraulicOilFilter.clogging, 0.0, 0.0, 1.0))
    writeFieldFilterTier(streamId, hydraulicOilFilter)
    streamWriteBool(streamId, consumables.airFilter.installed ~= false)
    streamWriteBool(streamId, consumables.battery.installed ~= false)
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        streamWriteFloat32(
            streamId,
            sanitizeNumber(consumables[consumableKey].lastReplacementOperatingHours, -1, -1)
        )
    end
    for _, consumableKey in ipairs(MANUAL_FLUID_KEYS) do
        streamWriteBool(streamId, consumables[consumableKey].manualReplacementPending == true)
    end
    streamWriteUInt8(streamId, spec.radiatorFanAutoIntervalMinutes or 0)
    -- One presence bit on the rest of the fleet. Explicit optional groups
    -- keep the reader aligned even before it finishes resolving the profile.
    local split = consumables.harvestDriveLubrication ~= nil or consumables.harvestProcessingLubrication ~= nil
        or consumables.harvestUnloadingLubrication ~= nil or consumables.ptoLubrication ~= nil
    streamWriteBool(streamId, split)
    if split then
        for _, id in ipairs(OPTIONAL_GREASE_KEYS) do
            local state = consumables[id]
            streamWriteBool(streamId, state ~= nil)
            if state ~= nil then
                writeServiceLevel(streamId, state.level)
                writeGreaseShares(streamId, state)
                streamWriteFloat32(streamId, state.lastReplacementOperatingHours or -1)
            end
        end
    end
    if vehicle.spec_mower ~= nil then mowerService.writePoweredSlots(streamId, consumables) end
end

function M.readStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    spec.radiatorClogging = sanitizeNumber(streamReadFloat32(streamId), 0, 0)
    spec.airIntakeClogging = sanitizeNumber(streamReadFloat32(streamId), 0, 0)
    consumables.workUnitLubrication.level = readServiceLevel(streamId)
    consumables.chassisLubrication.level = readServiceLevel(streamId)
    consumables.loaderLubrication.level = readServiceLevel(streamId)
    consumables.hitchLubrication.level = readServiceLevel(streamId)
    for _, consumableKey in ipairs(GREASE_POINT_KEYS) do
        local shares = {}
        for _, greaseType in ipairs(M.GREASE_TYPES) do
            shares[greaseType] = sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1)
        end
        setGreaseShares(consumables[consumableKey], shares)
    end
    consumables.motorOil.level = readServiceLevel(streamId, "motorOil")
    consumables.motorOil.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    local tierIndex = streamReadUInt8(streamId)
    consumables.motorOil.tier = M.OIL_TIERS[tierIndex] or "ORIGINAL"
    consumables.engineDeposits.level = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    consumables.oilFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    readFieldFilterTier(streamId, consumables.oilFilter)
    consumables.airFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    consumables.airFilter.permanentClogging = sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1)
    M.normalizeAirFilterState(consumables.airFilter)
    local airFilterTierIndex = streamReadUInt8(streamId)
    consumables.airFilter.tier = M.OIL_TIERS[airFilterTierIndex] or "ORIGINAL"
    spec.engineAirSupplyLevel = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.transmissionHydraulicOil.level = readServiceLevel(streamId, "transmissionHydraulicOil")
    consumables.transmissionHydraulicOil.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    local transmissionTierIndex = streamReadUInt8(streamId)
    consumables.transmissionHydraulicOil.tier = M.OIL_TIERS[transmissionTierIndex] or "ORIGINAL"
    consumables.transmissionHydraulicOilFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    readFieldFilterTier(streamId, consumables.transmissionHydraulicOilFilter)
    consumables.fuelFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    readFieldFilterTier(streamId, consumables.fuelFilter)
    consumables.battery.health = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0001, 1.0)
    local batteryTierIndex = streamReadUInt8(streamId)
    consumables.battery.tier = M.OIL_TIERS[batteryTierIndex] or "ORIGINAL"
    consumables.coolant.level = readServiceLevel(streamId, "coolant")
    consumables.coolant.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    local coolantTierIndex = streamReadUInt8(streamId)
    consumables.coolant.tier = M.OIL_TIERS[coolantTierIndex] or "ORIGINAL"
    consumables.hydraulicOil.level = readServiceLevel(streamId, "hydraulicOil")
    consumables.hydraulicOil.quality = sanitizeNumber(streamReadFloat32(streamId), 1.0, 0.0, 1.0)
    consumables.hydraulicOil.tier = M.OIL_TIERS[streamReadUInt8(streamId)] or "ORIGINAL"
    consumables.hydraulicOilFilter.clogging = sanitizeNumber(streamReadFloat32(streamId), 0.0, 0.0, 1.0)
    readFieldFilterTier(streamId, consumables.hydraulicOilFilter)
    consumables.airFilter.installed = streamReadBool(streamId) ~= false
    consumables.battery.installed = streamReadBool(streamId) ~= false
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        local replacementHours = sanitizeNumber(streamReadFloat32(streamId), -1, -1)
        consumables[consumableKey].lastReplacementOperatingHours = replacementHours >= 0
            and replacementHours
            or nil
    end
    for _, consumableKey in ipairs(MANUAL_FLUID_KEYS) do
        consumables[consumableKey].manualReplacementPending = streamReadBool(streamId)
    end
    local fanInterval = streamReadUInt8(streamId)
    local split = streamReadBool(streamId)
    for _, id in ipairs(OPTIONAL_GREASE_KEYS) do
        if split and streamReadBool(streamId) then
            local state = consumables[id] or createLubricationState(id, vehicle)
            state.level = readServiceLevel(streamId)
            for _, name in ipairs(M.GREASE_TYPES) do
                state.greaseShares[name] = streamReadFloat32(streamId)
            end
            state.tier = getDominantGreaseType(state.greaseShares)
            local hours = streamReadFloat32(streamId)
            state.lastReplacementOperatingHours = hours >= 0 and hours or nil
            consumables[id] = state
        else
            consumables[id] = nil
        end
    end
    if vehicle.spec_mower ~= nil then mowerService.readPoweredSlots(streamId, consumables) end
    spec.radiatorFanAutoIntervalMinutes = M.isRadiatorFanAutoIntervalValid(fanInterval) and fanInterval or 0
    updateDerivedOilState(vehicle)
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_consumables) ~= 0) then
        M.writeStream(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        -- A low sump can still have healthy pressure and no breakdown packet.
        local readColor = ADS_VehiclePerformance and ADS_VehiclePerformance.getMotorOilLevelIndicatorColor
        local previous = readColor and readColor(vehicle)
        M.readStream(vehicle, streamId)
        if readColor and vehicle.recalculateAndApplyIndicators and previous ~= readColor(vehicle) then
            vehicle:recalculateAndApplyIndicators()
        end
        return true
    end
    return false
end

function mowerService.mergerOilDryChanged(previous, current)
    return ADS_Mowers ~= nil and ADS_Mowers.isMergerOilDry ~= nil
        and ADS_Mowers.isMergerOilDry(previous) ~= ADS_Mowers.isMergerOilDry(current)
end

function mowerService.writeFluidSlots(streamId, consumables, keys, mergerTank)
    for _, key in ipairs(keys) do
        local state = consumables[key]
        if streamWriteBool(streamId, state ~= nil) then
            for _, field in ipairs(workingFluidFields(key)) do
                local value = state[field[1]]
                if field[1] == "level" then
                    if mergerTank and key == "hydraulicOil" then
                        local rounded = ADS_Utils.toFloat32(value)
                        if mowerService.mergerOilDryChanged(value, rounded) then
                            value = math.max(0, rounded + (value < rounded and -2^-24 or 2^-24))
                        end
                    end
                    writeServiceLevel(streamId, value, key)
                elseif field[2] == "Float32" then
                    streamWriteFloat32(streamId, value or field[4])
                elseif field[2] == "UInt8" then
                    streamWriteUInt8(streamId, M.OIL_TIERS[value] or 2)
                else
                    streamWriteBool(streamId, value == true)
                end
            end
        end
    end
end

function mowerService.readFluidSlots(streamId, consumables, keys)
    for _, key in ipairs(keys) do
        if streamReadBool(streamId) then
            local state = consumables[key] or (key == "hydraulicOilFilter" and createFilterState() or createOilState())
            consumables[key] = state
            for _, field in ipairs(workingFluidFields(key)) do
                local value
                if field[1] == "level" then
                    value = readServiceLevel(streamId, key)
                elseif field[2] == "Float32" then
                    value = streamReadFloat32(streamId)
                elseif field[2] == "UInt8" then
                    value = M.OIL_TIERS[streamReadUInt8(streamId)]
                else
                    value = streamReadBool(streamId)
                end
                state[field[1]] = normalizeWorkingFluidField(field, value, key)
            end
        else
            consumables[key] = nil
        end
    end
end

-- Inspection treats equality as the lower band, while workshop recommendations
-- use strict '<'. Reaching the boundary itself can therefore change one of them.
local function implementLevelChanged(key, a, b, vehicle)
    if a == b then return false end
    if a == nil or b == nil or math.abs(a - b) > M.SYNC_EPSILON then return true end
    local maintenance = ADS_Config.MAINTENANCE
    local normal = maintenance.CONSUMABLE_STATUS_NORMAL_CONDITION
    local critical = maintenance.CONSUMABLE_STATUS_CRITICAL_CONDITION
    local monitor = getMaintenanceConfig()
    local operating = maintenanceMinimum(monitor, sanitizeNumber(monitor.OPERATING_THRESHOLD_TOLERANCE, 0.10, 0, 1))
    local worker = ADS_Config.AI_WORKER.SELF_SERVICE.LUBRICATION_LEVEL
    local fasteners = key == M.IMPLEMENT_FASTENERS_KEY
    local full = fasteners and ADS_Config.SERVICE_POINTS.FASTENERS.FULL_LEVEL or M.LUBRICATION_LEVEL_FULL
    local serviced = ADS_Config.REPAIR_CONTRACTS.SERVICED
    local contract = fasteners and serviced.FASTENERS_LEVEL or serviced.LUBRICATION_LEVEL
    local minimum = maintenanceMinimum(monitor, 0)
    return (a < normal) ~= (b < normal) or (a > normal) ~= (b > normal)
        or (a < critical) ~= (b < critical) or (a > critical) ~= (b > critical)
        or (a < minimum) ~= (b < minimum)
        or (maintenanceSeverity(a, operating) > 0) ~= (maintenanceSeverity(b, operating) > 0)
        or (a < worker) ~= (b < worker) or (a < full) ~= (b < full)
        or (a == 0) ~= (b == 0) or (a == 1) ~= (b == 1)
        -- Only look up workshop state on a crossing. Encode the boundary even
        -- during initial sync, when the contract record can arrive separately.
        or ((a > contract) ~= (b > contract) and (vehicle == nil
            or (ADS_RepairContracts ~= nil and ADS_RepairContracts.isContractVehicle(vehicle))))
end

-- Reserve the nearest Float32 for exact equality at the two shared boundaries.
-- Both initial and incremental streams use the same encoding and field layout.
local function restoreImplementLevel(level)
    local maintenance = ADS_Config.MAINTENANCE
    local normal = maintenance.CONSUMABLE_STATUS_NORMAL_CONDITION
    local critical = maintenance.CONSUMABLE_STATUS_CRITICAL_CONDITION
    if math.abs(level - normal) < 2^-24 and level == ADS_Utils.toFloat32(normal) then return normal end
    if math.abs(level - critical) < 2^-24 and level == ADS_Utils.toFloat32(critical) then return critical end
    return level
end

local function writeImplementLevel(streamId, key, level)
    level = sanitizeNumber(level, M.DEFAULTS.LEVEL, 0, 1)
    if level > 0 and level < 1 then
        local rounded = restoreImplementLevel(ADS_Utils.toFloat32(level))
        if implementLevelChanged(key, level, rounded) then
            -- One Float32 step at full scale is enough to get off the boundary.
            level = math.clamp(level + (level > rounded and 2^-24 or -2^-24), 0, 1)
        end
    end
    streamWriteFloat32(streamId, level)
end

function mowerService.writeGreaseSlots(streamId, consumables, keys)
    for _, consumableKey in ipairs(keys) do
        local state = consumables[consumableKey]
        writeImplementLevel(streamId, consumableKey, state.level)
        if consumableKey == "implementChainLubrication" then
            -- Preserve the three legacy Float32 slots for older readers.
            streamWriteFloat32(streamId, 0)
            streamWriteFloat32(streamId, 0)
            streamWriteFloat32(streamId, 1)
        else
            writeGreaseShares(streamId, state)
        end
        streamWriteFloat32(streamId, sanitizeNumber(state.lastReplacementOperatingHours, -1, -1))
    end
end

function M.writeImplementStream(vehicle, streamId)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return
    end
    local consumables = ensureImplementConsumables(spec)
    mowerService.writeGreaseSlots(streamId, consumables, getImplementLubricationKeys(vehicle))
    local fastenersState = consumables[M.IMPLEMENT_FASTENERS_KEY]
    writeImplementLevel(streamId, M.IMPLEMENT_FASTENERS_KEY, fastenersState.level)
    streamWriteFloat32(streamId, sanitizeNumber(fastenersState.lastReplacementOperatingHours, -1, -1))
    local fluidKeys = getImplementFluidKeys(spec)
    if fluidKeys then
        mowerService.writeFluidSlots(streamId, consumables, fluidKeys, mowerService.getApplicable(spec, "hydraulicOil"))
    end
end

function mowerService.readGreaseSlots(streamId, consumables, keys)
    for _, consumableKey in ipairs(keys) do
        local state = consumables[consumableKey]
        state.level = restoreImplementLevel(sanitizeNumber(streamReadFloat32(streamId), M.DEFAULTS.LEVEL, 0.0, 1.0))
        if consumableKey == "implementChainLubrication" then
            -- Consume legacy shares without retaining a grade or blend.
            streamReadFloat32(streamId)
            streamReadFloat32(streamId)
            streamReadFloat32(streamId)
        else
            local shares = {}
            for _, greaseType in ipairs(M.GREASE_TYPES) do
                shares[greaseType] = sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1)
            end
            setGreaseShares(state, shares)
        end
        local replacementHours = sanitizeNumber(streamReadFloat32(streamId), -1, -1)
        state.lastReplacementOperatingHours = replacementHours >= 0 and replacementHours or nil
    end
end

function mowerService.writePoweredSlots(streamId, consumables)
    for _, key in ipairs(mowerService.greaseKeys) do
        local state = consumables[key]
        if streamWriteBool(streamId, state ~= nil) then
            writeImplementLevel(streamId, key, state.level)
            if state.greaseShares ~= nil then writeGreaseShares(streamId, state) end
            streamWriteFloat32(streamId, state.lastReplacementOperatingHours or -1)
        end
    end
    local fasteners = consumables.implementFasteners
    if streamWriteBool(streamId, fasteners ~= nil) then
        writeImplementLevel(streamId, M.IMPLEMENT_FASTENERS_KEY, fasteners.level)
        streamWriteFloat32(streamId, fasteners.lastReplacementOperatingHours or -1)
    end
    mowerService.writeFluidSlots(streamId, consumables, mowerService.fluidKeys)
end

function mowerService.readPoweredSlots(streamId, consumables)
    for _, key in ipairs(mowerService.greaseKeys) do
        if streamReadBool(streamId) then
            local state = consumables[key] or (key == "implementChainLubrication" and {} or createLubricationState(key))
            state.level = restoreImplementLevel(sanitizeNumber(streamReadFloat32(streamId), 1, 0, 1))
            if key ~= "implementChainLubrication" then
                local shares = {}
                for _, greaseType in ipairs(M.GREASE_TYPES) do shares[greaseType] = streamReadFloat32(streamId) end
                setGreaseShares(state, shares)
            end
            local hours = streamReadFloat32(streamId)
            state.lastReplacementOperatingHours = hours >= 0 and hours or nil
            consumables[key] = state
        else
            consumables[key] = nil
        end
    end
    if streamReadBool(streamId) then
        local fasteners = consumables.implementFasteners or {}
        fasteners.level = restoreImplementLevel(sanitizeNumber(streamReadFloat32(streamId), 1, 0, 1))
        local hours = streamReadFloat32(streamId)
        fasteners.lastReplacementOperatingHours = hours >= 0 and hours or nil
        consumables.implementFasteners = fasteners
    else
        consumables.implementFasteners = nil
    end
    mowerService.readFluidSlots(streamId, consumables, mowerService.fluidKeys)
end

function M.readImplementStream(vehicle, streamId)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return
    end
    local consumables = ensureImplementConsumables(spec)
    mowerService.readGreaseSlots(streamId, consumables, getImplementLubricationKeys(vehicle))
    local fastenersState = consumables[M.IMPLEMENT_FASTENERS_KEY]
    fastenersState.level = restoreImplementLevel(sanitizeNumber(streamReadFloat32(streamId), M.DEFAULTS.LEVEL, 0.0, 1.0))
    local fastenersReplacementHours = sanitizeNumber(streamReadFloat32(streamId), -1, -1)
    fastenersState.lastReplacementOperatingHours =
        fastenersReplacementHours >= 0 and fastenersReplacementHours or nil
    local fluidKeys = getImplementFluidKeys(spec)
    if fluidKeys then mowerService.readFluidSlots(streamId, consumables, fluidKeys) end
    M.normalizeImplementState(vehicle)
end

function M.writeImplementUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return
    end
    if streamWriteBool(streamId, spec.adsDirtyFlag_consumables ~= nil and bitAND(dirtyMask, spec.adsDirtyFlag_consumables) ~= 0) then
        M.writeImplementStream(vehicle, streamId)
    end
end

local function notifyFrontLoaderGreaseChanged(vehicle)
    if vehicle.isClient and ADS_InspectionDialog ~= nil and ADS_InspectionDialog.onFrontLoaderGreaseChanged ~= nil
        and ADS_ImplementState.isTractorFrontLoader(vehicle) then
        ADS_InspectionDialog.onFrontLoaderGreaseChanged(vehicle)
    end
end

function M.readImplementUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        M.readImplementStream(vehicle, streamId)
        notifyFrontLoaderGreaseChanged(vehicle)
    end
end

function M.refreshDerivedOilState(vehicle)
    updateDerivedOilState(vehicle)
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    local syncState = consumables._lastSync or {}
    consumables._lastSync = syncState
    syncState.radiatorClogging = spec.radiatorClogging
    syncState.airIntakeClogging = spec.airIntakeClogging
    if vehicle.spec_mower ~= nil then
        mowerService.cachePoweredSlots(consumables, syncState)
        mowerService.cacheFluidSlots(consumables, syncState, mowerService.fluidKeys)
    end
    for _, id in ipairs(OPTIONAL_GREASE_KEYS) do
        local state = consumables[id]
        if state then
            local saved = syncState[id] or {}
            syncState[id] = saved
            saved.level, saved.hours = state.level, state.lastReplacementOperatingHours
            for _, name in ipairs(M.GREASE_TYPES) do saved[name] = state.greaseShares[name] end
        else
            syncState[id] = nil
        end
    end
    syncState.workUnitLubricationLevel = consumables.workUnitLubrication.level
    syncState.chassisLubricationLevel = consumables.chassisLubrication.level
    syncState.loaderLubricationLevel = consumables.loaderLubrication.level
    syncState.hitchLubricationLevel = consumables.hitchLubrication.level
    for _, consumableKey in ipairs(GREASE_POINT_KEYS) do
        local shares = consumables[consumableKey].greaseShares or {}
        for _, greaseType in ipairs(M.GREASE_TYPES) do
            syncState[consumableKey .. "Grease" .. greaseType] = shares[greaseType]
        end
    end
    syncState.motorOilLevel = motorOil.level
    syncState.motorOilQuality = motorOil.quality
    syncState.motorOilTier = motorOil.tier or "ORIGINAL"
    syncState.engineDepositLevel = consumables.engineDeposits.level
    syncState.oilFilterClogging = consumables.oilFilter.clogging
    syncState.oilFilterTier = consumables.oilFilter.tier or "ORIGINAL"
    syncState.airFilterClogging = consumables.airFilter.clogging
    syncState.airFilterPermanentClogging = consumables.airFilter.permanentClogging
    syncState.airFilterTier = consumables.airFilter.tier or "ORIGINAL"
    syncState.airFilterInstalled = consumables.airFilter.installed ~= false
    for _, filterKey in ipairs(M.FIELD_FILTER_KEYS) do
        syncState[filterKey] = consumables[filterKey].installed ~= false
    end
    syncState.engineAirSupplyLevel = spec.engineAirSupplyLevel
    syncState.transmissionHydraulicOilLevel = transmissionHydraulicOil.level
    syncState.transmissionHydraulicOilQuality = transmissionHydraulicOil.quality
    syncState.transmissionHydraulicOilTier = transmissionHydraulicOil.tier or "ORIGINAL"
    syncState.transmissionHydraulicOilFilterClogging = consumables.transmissionHydraulicOilFilter.clogging
    syncState.transmissionHydraulicOilFilterTier = consumables.transmissionHydraulicOilFilter.tier or "ORIGINAL"
    syncState.fuelFilterClogging = consumables.fuelFilter.clogging
    syncState.fuelFilterTier = consumables.fuelFilter.tier or "ORIGINAL"
    syncState.batteryHealth = consumables.battery.health
    syncState.batteryTier = consumables.battery.tier or "ORIGINAL"
    syncState.batteryInstalled = consumables.battery.installed ~= false
    syncState.coolantLevel = coolant.level
    syncState.coolantQuality = coolant.quality
    syncState.coolantTier = coolant.tier or "ORIGINAL"
    syncState.hydraulicOilLevel = consumables.hydraulicOil.level
    syncState.hydraulicOilQuality = consumables.hydraulicOil.quality
    syncState.hydraulicOilTier = consumables.hydraulicOil.tier or "ORIGINAL"
    syncState.hydraulicOilFilterClogging = consumables.hydraulicOilFilter.clogging
    syncState.hydraulicOilFilterTier = consumables.hydraulicOilFilter.tier or "ORIGINAL"
    for _, consumableKey in ipairs(MANUAL_FLUID_KEYS) do
        syncState[consumableKey .. "ManualReplacementPending"] = consumables[consumableKey].manualReplacementPending == true
    end
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        syncState[consumableKey .. "ReplacementHours"] = consumables[consumableKey]
            .lastReplacementOperatingHours
    end
end

function M.initializeImplementSyncState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return
    end
    local consumables = ensureImplementConsumables(spec)
    local syncState = consumables._lastSync or {}
    consumables._lastSync = syncState
    for _, consumableKey in ipairs(getImplementLubricationKeys(vehicle)) do
        local state = consumables[consumableKey]
        syncState[consumableKey .. "Level"] = state.level
        if consumableKey ~= "implementChainLubrication" then
            local shares = state.greaseShares or {}
            for _, greaseType in ipairs(M.GREASE_TYPES) do
                syncState[consumableKey .. "Grease" .. greaseType] = shares[greaseType]
            end
        end
        syncState[consumableKey .. "ReplacementHours"] = state.lastReplacementOperatingHours
    end
    local fastenersState = consumables[M.IMPLEMENT_FASTENERS_KEY]
    syncState[M.IMPLEMENT_FASTENERS_KEY .. "Level"] = fastenersState.level
    syncState[M.IMPLEMENT_FASTENERS_KEY .. "ReplacementHours"] = fastenersState.lastReplacementOperatingHours
    mowerService.cacheFluidSlots(consumables, syncState, getImplementFluidKeys(spec))
end

function mowerService.cacheFluidSlots(consumables, syncState, keys)
    if keys then
        for _, key in ipairs(keys) do
            local state = consumables[key]
            if state ~= nil then
                local last = syncState[key] or {}
                syncState[key] = last
                for _, field in ipairs(workingFluidFields(key)) do last[field[1]] = state[field[1]] end
            else
                syncState[key] = nil
            end
        end
    end
end

local function syncConsumables(vehicle)
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        local implSpec = vehicle.spec_AdvancedDamageSystemImplement
        if not canRaiseDirtyFlag(vehicle, implSpec) then
            return false
        end
        implSpec.adsSyncRevision_consumables = (implSpec.adsSyncRevision_consumables or 0) + 1
        vehicle:raiseDirtyFlags(implSpec.adsDirtyFlag_consumables)
        M.initializeImplementSyncState(vehicle)
        notifyFrontLoaderGreaseChanged(vehicle)
        return true
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    spec.adsSyncRevision_consumables = (spec.adsSyncRevision_consumables or 0) + 1
    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_consumables)
    M.initializeSyncState(vehicle)
    return true
end

function M.raiseDirty(vehicle)
    protectServiceFromSetup(vehicle)
    return syncConsumables(vehicle)
end

local function greaseShareChanged(a, b, level)
    if a == b then return false end
    a, b = a or 0, b or 0
    return math.abs(a - b) > M.SYNC_EPSILON
        or (level >= M.LUBRICATION_LEVEL_FULL and (a < GREASE_PURE_SHARE) ~= (b < GREASE_PURE_SHARE))
end

local function greaseSharesChanged(syncState, consumables)
    for _, consumableKey in ipairs(GREASE_POINT_KEYS) do
        local state = consumables[consumableKey]
        local shares = state.greaseShares or {}
        for _, greaseType in ipairs(M.GREASE_TYPES) do
            if greaseShareChanged(syncState[consumableKey .. "Grease" .. greaseType], shares[greaseType], state.level) then
                return true
            end
        end
    end
    return false
end

local function fluidLevelChanged(a, b, motorOil)
    if a == b then return false end
    if a == nil or b == nil or math.abs(a - b) > M.SYNC_EPSILON then return true end
    local limit = getFluidTopUpLevel()
    if motorOil then
        local c = ADS_Config.CONSUMABLES
        local operating = ADS_Config.getMotorOilOperatingMinimum()
        if (a < operating) ~= (b < operating)
            or (a < c.MOTOR_OIL_NEAR_MIN_LEVEL) ~= (b < c.MOTOR_OIL_NEAR_MIN_LEVEL)
            or (a < c.MOTOR_OIL_LOW_LEVEL_THRESHOLD) ~= (b < c.MOTOR_OIL_LOW_LEVEL_THRESHOLD)
            or (a <= c.MOTOR_OIL_LEVEL_WARNING) ~= (b <= c.MOTOR_OIL_LEVEL_WARNING)
            or (a <= c.MOTOR_OIL_LEVEL_CRITICAL) ~= (b <= c.MOTOR_OIL_LEVEL_CRITICAL) then return true end
    end
    return (a < limit) ~= (b < limit)
end

local function greaseServiceLevelChanged(a, b)
    if a == b then return false end
    return a == nil or b == nil or math.abs(a - b) > M.SYNC_EPSILON
        or (a < M.LUBRICATION_LEVEL_FULL) ~= (b < M.LUBRICATION_LEVEL_FULL)
        or (a < 1) ~= (b < 1)
end

local function greaseLevelChanged(a, b)
    if a == b then return false end
    return greaseServiceLevelChanged(a, b)
        or (a < 0.4) ~= (b < 0.4) or (a <= 0.5) ~= (b <= 0.5) or (a < 0.5) ~= (b < 0.5)
        or (a > 0.65) ~= (b > 0.65) or (a < 0.8) ~= (b < 0.8)
        or (a == 0) ~= (b == 0)
end

function M.markImplementDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end
    local consumables = ensureImplementConsumables(spec)
    local syncState = consumables._lastSync or {}
    for _, consumableKey in ipairs(getImplementLubricationKeys(vehicle)) do
        local state = consumables[consumableKey]
        if syncReplacementHoursChanged(syncState[consumableKey .. "ReplacementHours"], state.lastReplacementOperatingHours) then
            return M.raiseDirty(vehicle)
        end
        if implementLevelChanged(consumableKey, syncState[consumableKey .. "Level"], state.level, vehicle) then
            return syncConsumables(vehicle)
        end
        if consumableKey ~= "implementChainLubrication" then
            local shares = state.greaseShares or {}
            for _, greaseType in ipairs(M.GREASE_TYPES) do
                if greaseShareChanged(syncState[consumableKey .. "Grease" .. greaseType], shares[greaseType], state.level) then
                    return M.raiseDirty(vehicle)
                end
            end
        end
    end
    local fastenersState = consumables[M.IMPLEMENT_FASTENERS_KEY]
    if syncReplacementHoursChanged(syncState[M.IMPLEMENT_FASTENERS_KEY .. "ReplacementHours"],
            fastenersState.lastReplacementOperatingHours) then
        return M.raiseDirty(vehicle)
    end
    if implementLevelChanged(M.IMPLEMENT_FASTENERS_KEY, syncState[M.IMPLEMENT_FASTENERS_KEY .. "Level"],
            fastenersState.level, vehicle) then
        return syncConsumables(vehicle)
    end
    return mowerService.checkFluidSlots(vehicle, consumables, syncState, getImplementFluidKeys(spec))
end

function mowerService.checkFluidSlots(vehicle, consumables, syncState, keys)
    if keys then
        for _, key in ipairs(keys) do
            local state, last = consumables[key], syncState[key]
            if (state == nil) ~= (last == nil) then return M.raiseDirty(vehicle) end
            if state ~= nil then
                for _, field in ipairs(workingFluidFields(key)) do
                    local id = field[1]
                    local previous, current = last[id], state[id]
                    if id == "level" then
                        if (previous == 0) ~= (current == 0) or fluidLevelChanged(previous, current)
                            or (key == "hydraulicOil"
                                and mowerService.getApplicable(vehicle.spec_AdvancedDamageSystemImplement, key)
                                and mowerService.mergerOilDryChanged(previous, current)) then
                            return syncConsumables(vehicle)
                        end
                    elseif (field[5] == 0 and syncFloatChanged(previous, current, M.SYNC_EPSILON))
                        or (field[5] ~= 0 and previous ~= current) then
                        if id == "quality" or id == "clogging" then return syncConsumables(vehicle) end
                        return M.raiseDirty(vehicle)
                    end
                end
            end
        end
    end
    return false
end

mowerService.levelKeys = {"implementJointLubrication", "implementChainLubrication", "implementFasteners"}

function mowerService.cachePoweredSlots(consumables, syncState)
    for _, key in ipairs(mowerService.levelKeys) do
        local state = consumables[key]
        if state then
            local saved = syncState[key] or {}
            syncState[key] = saved
            saved.level, saved.hours = state.level, state.lastReplacementOperatingHours
            if state.greaseShares then
                for _, name in ipairs(M.GREASE_TYPES) do saved[name] = state.greaseShares[name] end
            end
        else
            syncState[key] = nil
        end
    end
end

function mowerService.checkPoweredSlots(vehicle, consumables, syncState)
    for _, key in ipairs(mowerService.levelKeys) do
        local state, saved = consumables[key], syncState[key]
        if (state == nil) ~= (saved == nil) then return M.raiseDirty(vehicle) end
        if state then
            if saved.hours ~= state.lastReplacementOperatingHours then return M.raiseDirty(vehicle) end
            if implementLevelChanged(key, saved.level, state.level, vehicle) then return syncConsumables(vehicle) end
            if state.greaseShares then
                for _, name in ipairs(M.GREASE_TYPES) do
                    if greaseShareChanged(saved[name], state.greaseShares[name], state.level) then
                        return M.raiseDirty(vehicle)
                    end
                end
            end
        end
    end
    return mowerService.checkFluidSlots(vehicle, consumables, syncState, mowerService.fluidKeys)
end

function M.markDirty(vehicle)
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return M.markImplementDirty(vehicle)
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    local consumables = spec.consumables
    local motorOil = consumables.motorOil
    local transmissionHydraulicOil = consumables.transmissionHydraulicOil
    local coolant = consumables.coolant
    local syncState = consumables._lastSync or {}
    if vehicle.spec_mower ~= nil and mowerService.checkPoweredSlots(vehicle, consumables, syncState) then return true end
    for _, filterKey in ipairs(M.FIELD_FILTER_KEYS) do
        if syncState[filterKey] ~= (consumables[filterKey].installed ~= false) then
            return M.raiseDirty(vehicle)
        end
    end
    if consumables.ptoLubrication or syncState.ptoLubrication
        or consumables.harvestDriveLubrication or syncState.harvestDriveLubrication
        or consumables.harvestProcessingLubrication or syncState.harvestProcessingLubrication
        or consumables.harvestUnloadingLubrication or syncState.harvestUnloadingLubrication then
        for _, id in ipairs(OPTIONAL_GREASE_KEYS) do
            local state, saved = consumables[id], syncState[id]
            if (state == nil) ~= (saved == nil) then return M.raiseDirty(vehicle) end
            if state then
                local a, b = saved.level, state.level
                if saved.hours ~= state.lastReplacementOperatingHours then return M.raiseDirty(vehicle) end
                if greaseLevelChanged(a, b) then return syncConsumables(vehicle) end
                for _, name in ipairs(M.GREASE_TYPES) do
                    if saved[name] ~= state.greaseShares[name] then return M.raiseDirty(vehicle) end
                end
            end
        end
    end
    if syncFloatChanged(syncState.radiatorClogging, spec.radiatorClogging, M.SYNC_EPSILON)
        or greaseSharesChanged(syncState, consumables)
        or syncFloatChanged(
            syncState.airIntakeClogging,
            spec.airIntakeClogging,
            M.SYNC_EPSILON
        )
        or greaseServiceLevelChanged(syncState.workUnitLubricationLevel, consumables.workUnitLubrication.level)
        or greaseServiceLevelChanged(syncState.chassisLubricationLevel, consumables.chassisLubrication.level)
        or greaseServiceLevelChanged(syncState.loaderLubricationLevel, consumables.loaderLubrication.level)
        or greaseLevelChanged(syncState.hitchLubricationLevel, consumables.hitchLubrication.level)
        or fluidLevelChanged(syncState.motorOilLevel, motorOil.level, true)
        or syncFloatChanged(syncState.motorOilQuality, motorOil.quality, M.SYNC_EPSILON)
        or syncState.motorOilTier ~= motorOil.tier
        or syncFloatChanged(
            syncState.engineDepositLevel,
            consumables.engineDeposits.level,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.oilFilterClogging,
            consumables.oilFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncState.oilFilterTier ~= consumables.oilFilter.tier
        or syncFloatChanged(
            syncState.airFilterClogging,
            consumables.airFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            syncState.airFilterPermanentClogging,
            consumables.airFilter.permanentClogging,
            M.SYNC_EPSILON
        )
        or syncState.airFilterTier ~= consumables.airFilter.tier
        or syncState.airFilterInstalled ~= (consumables.airFilter.installed ~= false)
        or syncFloatChanged(
            syncState.engineAirSupplyLevel,
            spec.engineAirSupplyLevel,
            M.SYNC_EPSILON
        )
        or fluidLevelChanged(syncState.transmissionHydraulicOilLevel, transmissionHydraulicOil.level)
        or syncFloatChanged(
            syncState.transmissionHydraulicOilQuality,
            transmissionHydraulicOil.quality,
            M.SYNC_EPSILON
        )
        or syncState.transmissionHydraulicOilTier ~= transmissionHydraulicOil.tier
        or syncFloatChanged(
            syncState.transmissionHydraulicOilFilterClogging,
            consumables.transmissionHydraulicOilFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncState.transmissionHydraulicOilFilterTier ~= consumables.transmissionHydraulicOilFilter.tier
        or syncFloatChanged(
            syncState.fuelFilterClogging,
            consumables.fuelFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncState.fuelFilterTier ~= consumables.fuelFilter.tier
        or syncFloatChanged(
            syncState.batteryHealth,
            consumables.battery.health,
            M.SYNC_EPSILON
        )
        or syncState.batteryTier ~= consumables.battery.tier
        or syncState.batteryInstalled ~= (consumables.battery.installed ~= false)
        or fluidLevelChanged(syncState.coolantLevel, coolant.level)
        or syncFloatChanged(
            syncState.coolantQuality,
            coolant.quality,
            M.SYNC_EPSILON
        )
        or syncState.coolantTier ~= coolant.tier
        or fluidLevelChanged(syncState.hydraulicOilLevel, consumables.hydraulicOil.level)
        or syncFloatChanged(syncState.hydraulicOilQuality, consumables.hydraulicOil.quality, M.SYNC_EPSILON)
        or syncState.hydraulicOilTier ~= consumables.hydraulicOil.tier
        or syncFloatChanged(
            syncState.hydraulicOilFilterClogging,
            consumables.hydraulicOilFilter.clogging,
            M.SYNC_EPSILON
        )
        or syncState.hydraulicOilFilterTier ~= consumables.hydraulicOilFilter.tier then
        return syncConsumables(vehicle)
    end

    for _, consumableKey in ipairs(MANUAL_FLUID_KEYS) do
        if syncState[consumableKey .. "ManualReplacementPending"] ~= (consumables[consumableKey].manualReplacementPending == true) then
            return M.raiseDirty(vehicle)
        end
    end
    for _, consumableKey in ipairs(REPLACEMENT_HOURS_KEYS) do
        if syncReplacementHoursChanged(
            syncState[consumableKey .. "ReplacementHours"],
            consumables[consumableKey].lastReplacementOperatingHours
        ) then
            return M.raiseDirty(vehicle)
        end
    end

    return false
end

-- ==========================================================
--                         ENGINE
-- ==========================================================

local function resolveEffectRateMultiplier(vehicle, effectId, maximumMultiplier)
    local effect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, effectId)
        or nil
    local value = sanitizeNumber(effect ~= nil and effect.value, 0.0, 0.0, 1.0)
    local maximum = math.max(tonumber(maximumMultiplier) or 1.0, 1.0)
    return 1.0 + (maximum - 1.0) * value
end

local function updateEngineDepositState(vehicle, spec, motorLoad, speed, dt)
    local C = ADS_Config.CONSUMABLES.ENGINE_DEPOSITS
    local missingFilterConfig = ADS_Config.CONSUMABLES.MISSING_AIR_FILTER or {}
    local depositRateMultiplier = resolveEffectRateMultiplier(
        vehicle,
        "ENGINE_DEPOSIT_RATE_MODIFIER",
        missingFilterConfig.ENGINE_DEPOSIT_RATE_MULTIPLIER
    )
    local deposits = spec.consumables.engineDeposits
    local maximumLevel = sanitizeNumber(C.MAXIMUM_LEVEL, 1.0, 0.0001, 1.0)
    local fullAccumulationSeconds = sanitizeNumber(C.FULL_ACCUMULATION_SECONDS, 30 * 60, 0.001)
    local currentLevel = sanitizeNumber(deposits.level, M.DEFAULTS.DEPOSITS, 0.0, maximumLevel)
    local previousLevel = currentLevel
    local equivalentProgress = math.sqrt(currentLevel / maximumLevel)
    local dtSeconds = math.max(sanitizeNumber(dt, 0), 0) / 1000
    local idleSpeedThreshold = sanitizeNumber(C.IDLE_SPEED_THRESHOLD, 0.5, 0)
    local idleLoadThreshold = sanitizeNumber(C.IDLE_LOAD_THRESHOLD, 0.3, 0)
    local isIdling = math.abs(sanitizeNumber(speed, 0)) <= idleSpeedThreshold
        and sanitizeNumber(motorLoad, 0, 0) <= idleLoadThreshold
    local mode
    local equivalentRate

    if isIdling then
        mode = "accumulation"
        equivalentRate = sanitizeNumber(C.ACCUMULATION_RATE, 1.0, 0) * depositRateMultiplier
    elseif motorLoad >= sanitizeNumber(C.BURN_OFF_LOAD_THRESHOLD, 0.6, 0) then
        mode = "burnOff"
        equivalentRate = -sanitizeNumber(C.BURN_OFF_RECOVERY_RATE, 2.0, 0)
    else
        mode = "passiveRecovery"
        equivalentRate = -sanitizeNumber(C.PASSIVE_RECOVERY_RATE, 0.25, 0)
    end

    equivalentProgress = math.clamp(
        equivalentProgress + dtSeconds * equivalentRate / fullAccumulationSeconds,
        0,
        1
    )
    deposits.level = maximumLevel * equivalentProgress * equivalentProgress

    local dbg = spec.debugData.engineConsumables
    dbg.engineDepositLevel = deposits.level
    dbg.engineDepositMode = mode
    dbg.engineDepositEquivalentSeconds = equivalentProgress * fullAccumulationSeconds
    dbg.engineDepositEquivalentRate = equivalentRate
    dbg.engineDepositRateMultiplier = depositRateMultiplier
    dbg.engineDepositDeltaPerSecond = dtSeconds > 0 and (deposits.level - previousLevel) / dtSeconds or 0
    dbg.engineDepositIsIdling = isIdling
end

-- ----------------------------------------------------------
--                    OIL FILM PROTECTION
-- ----------------------------------------------------------

-- Oils whose tier and age scale the wear factors of the components they
-- lubricate: the factor table of each tier and the ageing configuration.
local OIL_STRESS_CONFIG = {
    motorOil = {
        tiers = "MOTOR_OIL_TIERS",
        factors = "ENGINE_STRESS_FACTORS",
        aging = "MOTOR_OIL_ENGINE_STRESS_AGING"
    },
    transmissionHydraulicOil = {
        tiers = "HYDRAULIC_OIL_TIERS",
        factors = "COMPONENT_STRESS_FACTORS",
        aging = "HYDRAULIC_OIL_STRESS_AGING"
    },
    hydraulicOil = {
        tiers = "HVLP_OIL_TIERS",
        factors = "COMPONENT_STRESS_FACTORS",
        aging = "HVLP_OIL_STRESS_AGING"
    }
}

-- Wear factors scaled by an oil (its tier factor table) and the ageing
-- multiplier that grows as the oil quality falls. ADS_Components applies the
-- factor scale times the ageing multiplier to every component lubricated by
-- that oil. Returns nil when the vehicle has no such oil.
function M.getOilStressProfile(vehicle, oilKey, draftOil)
    local oilConfig = OIL_STRESS_CONFIG[oilKey]
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local oil = draftOil or (spec ~= nil and spec.consumables ~= nil and spec.consumables[oilKey] or nil)
    if oilConfig == nil or oil == nil then
        return nil, 1.0
    end

    local C = ADS_Config.CONSUMABLES
    local tiersConfig = C[oilConfig.tiers] or {}
    local tierConfig = tiersConfig[normalizeOilTier(oil.tier)] or tiersConfig.ORIGINAL or {}
    local factorScales = tierConfig[oilConfig.factors]
    if factorScales == nil then
        return nil, 1.0
    end

    local agingConfig = C[oilConfig.aging] or {}
    local freshQuality = sanitizeNumber(agingConfig.FRESH_QUALITY, 1.0, 0.0, 1.0)
    local wornQuality = sanitizeNumber(agingConfig.WORN_QUALITY, 0.5, 0.0, freshQuality)
    local maximumIncrease = sanitizeNumber(agingConfig.MAXIMUM_INCREASE, 0.0, 0.0)
    local quality = sanitizeNumber(oil.quality, M.DEFAULTS.LEVEL, 0.0, 1.0)
    local agedShare = 0.0
    if freshQuality > wornQuality then
        agedShare = math.clamp((freshQuality - quality) / (freshQuality - wornQuality), 0.0, 1.0)
    elseif quality < freshQuality then
        agedShare = 1.0
    end

    return factorScales, 1.0 + maximumIncrease * agedShare, wornQuality, freshQuality
end

--- Oil film profile of the motor oil (engine components).
function M.getMotorOilEngineStressProfile(vehicle)
    return M.getOilStressProfile(vehicle, "motorOil")
end

--- Multiplier of one wear factor of a component lubricated by the oil.
function M.getOilFactorScale(factorScales, agingMultiplier, factorId)
    local factorScale = factorScales ~= nil and tonumber(factorScales[factorId]) or nil
    if factorScale == nil then
        return 1.0
    end
    return math.max(factorScale, 0) * agingMultiplier
end

function M.getOilStressScale(vehicle, oilKey, factorId)
    local scales, aging = M.getOilStressProfile(vehicle, oilKey)
    return M.getOilFactorScale(scales, aging, factorId)
end

-- Share of the generated contamination an oil filter holds back: all of it
-- below the bypass clogging (OIL_FILTER_BYPASS_CLOGGING by default), then the
-- bypass valve opens progressively and passes everything into the oil from
-- the tier's fullOpenClogging on (1.0 when the tier does not set it).
local function getOilFilterCaptureShare(clogging, bypassKey, fullOpenClogging)
    local C = ADS_Config.CONSUMABLES
    local bypassClogging = sanitizeNumber(C[bypassKey or "OIL_FILTER_BYPASS_CLOGGING"], 0.5, 0.0, 0.9999)
    local fullOpen = sanitizeNumber(fullOpenClogging, 1.0, bypassClogging + 0.0001, 1.0)
    clogging = sanitizeNumber(clogging, 0.0, 0.0, 1.0)
    local capture = clogging <= bypassClogging and 1.0 or math.max((fullOpen - clogging) / (fullOpen - bypassClogging), 0.0)
    return capture, bypassClogging, fullOpen
end

function M.getOilFilterCapture(key, state, tierConfig)
    local C = ADS_Config.CONSUMABLES
    local tiers = (key == "oilFilter" and C.OIL_FILTER_TIERS or C.HYDRAULIC_OIL_FILTER_TIERS) or {}
    local tier = tierConfig or tiers[normalizeOilTier(state.tier)] or tiers.ORIGINAL or {}
    local bypass = key == "oilFilter" and "OIL_FILTER_BYPASS_CLOGGING"
        or key == "hydraulicOilFilter" and "HVLP_OIL_FILTER_BYPASS_CLOGGING"
        or "HYDRAULIC_OIL_FILTER_BYPASS_CLOGGING"
    return getOilFilterCaptureShare(state.clogging, bypass, tier.BYPASS_FULL_OPEN_CLOGGING)
end

-- Contamination that scales with the fuel burned (combustion soot in the
-- motor oil, wear particles of the transmitted power in the transmission
-- oil), 1.0 at the reference usage of light work.
local function getFuelContaminationMultiplier(spec, configKey)
    local config = ADS_Config.CONSUMABLES[configKey or "MOTOR_OIL_FUEL_CONTAMINATION"] or {}
    local base = sanitizeNumber(config.BASE, 0.25, 0.0)
    local reference = sanitizeNumber(config.REFERENCE_USAGE_RATIO, 0.35, 0.0)
    if base + reference <= 0 then
        return 1.0
    end
    local fuelState = spec.fuelState or {}
    local usageRatio = sanitizeNumber(fuelState.smoothedUsageRatio, reference, 0.0, 1.0)
    return (base + usageRatio) / (base + reference)
end

function M.getDepositContaminationIncrease(level)
    return level * sanitizeNumber(
        ADS_Config.CONSUMABLES.ENGINE_DEPOSITS.MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_MAXIMUM_INCREASE, 1.0, 0)
end

local function updateMotorLubState(vehicle, spec, motorLoad, motorTemp, dtMultiplier)
    local C = ADS_Config.CONSUMABLES
    local motorOil = spec.consumables.motorOil
    local oilFilter = spec.consumables.oilFilter
    spec.debugData = spec.debugData or {}
    spec.debugData.engineConsumables = spec.debugData.engineConsumables or {}

    local oilTierName = normalizeOilTier(motorOil.tier)
    local tiersConfig = C.MOTOR_OIL_TIERS or {}
    local tierConfig = tiersConfig[oilTierName] or tiersConfig.ORIGINAL or {}
    local overheatThreshold = sanitizeNumber(tierConfig.OVERHEAT_THRESHOLD, C.MOTOR_OIL_OVERHEAT_THRESHOLD or 95, 50, 150)
    local tierBurnMultiplier = sanitizeNumber(tierConfig.BURN_RATE_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierQualityMultiplier = sanitizeNumber(tierConfig.QUALITY_DEGRADATION_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierStressSensitivity = sanitizeNumber(tierConfig.STRESS_SENSITIVITY, 1.0, 0.0, 10.0)

    local oilFilterTierName = normalizeOilTier(oilFilter.tier)
    local filterTiersConfig = C.OIL_FILTER_TIERS or {}
    local filterTierConfig = filterTiersConfig[oilFilterTierName] or filterTiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(filterTierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)

    local motorLoadFactor = ADS_Utils.calculateQuadraticMultiplier(
        motorLoad, C.MOTOR_OIL_OVERLOAD_THRESHOLD, false, C.MOTOR_OIL_OVERLOAD_REFERENCE)
    local motorTempFactor = ADS_Utils.calculateQuadraticMultiplier(motorTemp, overheatThreshold, false, 120)

    local overloadFactor = C.MOTOR_OIL_OVERLOAD_FACTOR or 0
    local loadInfluence = motorLoadFactor * overloadFactor
    local tempInfluence = motorTempFactor * (C.MOTOR_OIL_OVERHEAT_FACTOR or 0)
    -- The tier decides how strongly load and heat age the oil: cheap oil
    -- breaks down under heavy work, premium oil hardly reacts to it.
    local wearMultiplier = 1 + (loadInfluence + tempInfluence) * tierStressSensitivity

    -- Extend the same quadratic from the reference load through overload.
    -- The cap applies only to oil burn, so ageing above still sees the full load.
    local referenceLoad = C.MOTOR_OIL_BURN_REFERENCE_LOAD
    local baseBurn, burnLoadInfluence = 1, 0
    if motorLoad < referenceLoad then
        local noLoad = C.MOTOR_OIL_BURN_NO_LOAD_MULTIPLIER
        baseBurn = noLoad + (1 - noLoad) * math.max(motorLoad, 0) / referenceLoad
    else
        local fullLoadInfluence = overloadFactor * ADS_Utils.calculateQuadraticMultiplier(
            1, C.MOTOR_OIL_OVERLOAD_THRESHOLD, false, C.MOTOR_OIL_OVERLOAD_REFERENCE)
        local progress = (math.min(motorLoad, C.MOTOR_OIL_BURN_MAX_LOAD) - referenceLoad) / (1 - referenceLoad)
        burnLoadInfluence = progress * progress * fullLoadInfluence
    end

    -- Blend the two load responses before adding the fitted oil's heat penalty.
    local burnMultiplier = tierBurnMultiplier * (baseBurn + burnLoadInfluence * tierStressSensitivity)
    local matchThrough = tierConfig.MATCH_ORIGINAL_BURN_THROUGH_LOAD
    if matchThrough ~= nil and motorLoad < 1 then
        local original = tiersConfig.ORIGINAL
        local originalBurn = original.BURN_RATE_MULTIPLIER
            * (baseBurn + burnLoadInfluence * original.STRESS_SENSITIVITY)
        if motorLoad <= matchThrough then
            burnMultiplier = originalBurn
        else
            local progress = (motorLoad - matchThrough) / (1 - matchThrough)
            local blend = progress * progress * (3 - 2 * progress)
            burnMultiplier = originalBurn + (burnMultiplier - originalBurn) * blend
        end
    end
    burnMultiplier = burnMultiplier + tierBurnMultiplier * tempInfluence * tierStressSensitivity

    local engineDepositLevel = sanitizeNumber(spec.consumables.engineDeposits.level, 0.0, 0.0, 1.0)
    local depositQualityDegradationInfluence = M.getDepositContaminationIncrease(engineDepositLevel)
    local contaminantLoadMultiplier = 1 + depositQualityDegradationInfluence
    local oilConsumptionEffect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, "MOTOR_OIL_CONSUMPTION_MODIFIER")
        or nil
    -- Keep faults and overfill relative to the original reference rate.
    -- Only the new-engine share is reduced, even on a naturally aspirated engine.
    local oilWear = ADS_Config.COMPONENTS.MOTOR_OIL_WEAR_EFFECT
    local oilConsumptionMultiplier = oilWear.CURVE[1][2] / oilWear.REFERENCE_LOSS + sanitizeNumber(
        oilConsumptionEffect ~= nil and oilConsumptionEffect.value,
        0,
        0,
        10
    )
    local missingFilterConfig = C.MISSING_AIR_FILTER or {}
    local oilContaminationMultiplier = resolveEffectRateMultiplier(
        vehicle,
        "OIL_CONTAMINATION_RATE_MODIFIER",
        missingFilterConfig.MOTOR_OIL_CONTAMINATION_RATE_MULTIPLIER
    )

    local levelToReduce = C.MOTOR_OIL_BURN_RATE
        * burnMultiplier
        * oilConsumptionMultiplier
        * dtMultiplier
    local baseQualityToReduce = C.MOTOR_OIL_QUALITY_DEGRADATION_RATE
        * tierQualityMultiplier
        * wearMultiplier
        * dtMultiplier
    local fuelContaminationMultiplier = getFuelContaminationMultiplier(spec)
    local generatedQualityLoss = C.MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE
        * tierQualityMultiplier
        * wearMultiplier
        * contaminantLoadMultiplier
        * oilContaminationMultiplier
        * fuelContaminationMultiplier
        * dtMultiplier
    local filterCaptureShare = M.getOilFilterCapture("oilFilter", oilFilter, filterTierConfig)
    local capturedContamination = generatedQualityLoss * filterCaptureShare
    local filterCloggingToAdd = capturedContamination * tierCloggingMultiplier
    local unfilteredQualityToReduce = generatedQualityLoss - capturedContamination
    local qualityToReduce = baseQualityToReduce + unfilteredQualityToReduce

    motorOil.level = math.max(motorOil.level - levelToReduce, 0.0)
    motorOil.quality = math.max(motorOil.quality - qualityToReduce, 0.0)
    oilFilter.clogging = math.min(oilFilter.clogging + filterCloggingToAdd, 1.0)

    local levelState, qualityState = updateDerivedOilState(vehicle)

    local dbg = spec.debugData.engineConsumables
    dbg.motorLoad = motorLoad
    dbg.motorTemp = motorTemp
    dbg.dtMultiplier = dtMultiplier
    dbg.motorOilTier = oilTierName
    dbg.oilFilterTier = oilFilterTierName
    dbg.overheatThreshold = overheatThreshold
    dbg.tierBurnMultiplier = tierBurnMultiplier
    dbg.tierQualityMultiplier = tierQualityMultiplier
    dbg.tierStressSensitivity = tierStressSensitivity
    dbg.oilFilterTierCloggingMultiplier = tierCloggingMultiplier
    dbg.motorLoadFactor = motorLoadFactor
    dbg.motorTempFactor = motorTempFactor
    dbg.loadInfluence = loadInfluence
    dbg.tempInfluence = tempInfluence
    dbg.wearMultiplier = wearMultiplier
    dbg.burnMultiplier = burnMultiplier
    dbg.engineDepositLevel = engineDepositLevel
    dbg.depositQualityDegradationInfluence = depositQualityDegradationInfluence
    dbg.contaminantLoadMultiplier = contaminantLoadMultiplier
    dbg.fuelContaminationMultiplier = fuelContaminationMultiplier
    dbg.oilFilterCaptureShare = filterCaptureShare
    dbg.oilConsumptionMultiplier = oilConsumptionMultiplier
    dbg.oilContaminationMultiplier = oilContaminationMultiplier
    dbg.levelToReduce = levelToReduce
    dbg.baseQualityToReduce = baseQualityToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.generatedQualityLoss = generatedQualityLoss
    dbg.unfilteredQualityToReduce = unfilteredQualityToReduce
    dbg.filterCloggingToAdd = filterCloggingToAdd
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.baseQualityToReducePerInterval = dtMultiplier > 0 and baseQualityToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
    dbg.generatedQualityLossPerInterval = dtMultiplier > 0
        and generatedQualityLoss / dtMultiplier or 0
    dbg.unfilteredQualityToReducePerInterval = dtMultiplier > 0
        and unfilteredQualityToReduce / dtMultiplier or 0
    dbg.filterCloggingToAddPerInterval = dtMultiplier > 0
        and filterCloggingToAdd / dtMultiplier or 0
    dbg.engineLubricationLevel = spec.engineLubricationLevel
    dbg.motorOilLevelState = levelState
    dbg.motorOilQualityState = qualityState
    dbg.motorOilLevel = motorOil.level
    dbg.motorOilQuality = motorOil.quality
    dbg.oilFilterClogging = oilFilter.clogging
end

local function getCloggingSourceValues(spec)
    local sources = spec ~= nil and spec.cloggingSources or nil
    if sources == nil then
        return 0, 0, 0
    end
    return math.max(tonumber(sources.dust) or 0, 0),
        math.max(tonumber(sources.debris) or 0, 0),
        math.max(tonumber(sources.mud) or 0, 0)
end

local function getExternalCloggingIntervalHours(maintenanceInterval)
    local baseInterval = math.max(
        tonumber(ADS_Config.MAINTENANCE ~= nil and ADS_Config.MAINTENANCE.DEFAULT_INTERVAL) or 5,
        0.0001
    )
    local safeInterval = math.max(
        tonumber(maintenanceInterval) or ADS_Config.getConsumablesWearIntervalHours(),
        0.0001
    )
    local CC = ADS_Config.CONSUMABLES.CLOGGING_COMPONENTS or {}
    local exponent = sanitizeNumber(CC.EXTERNAL_INTERVAL_EXPONENT, 0.4, 0, 2)
    return baseInterval * ((safeInterval / baseInterval) ^ exponent)
end

local function computeWeightedCloggingSource(dust, debris, mud, weights)
    if weights == nil then
        return 0
    end
    local raw = dust * (tonumber(weights.DUST) or 0)
        + debris * (tonumber(weights.DEBRIS) or 0)
        + mud * (tonumber(weights.MUD) or 0)
    if raw <= 0 then
        return 0
    end
    local CC = ADS_Config.CONSUMABLES.CLOGGING_COMPONENTS or {}
    local exponent = sanitizeNumber(CC.SOURCE_EXPONENT, 0.5, 0.1, 2.0)
    return raw ^ exponent
end

local function getCloggingRamAirFlow(speed)
    local fanConfig = ADS_Config.THERMAL ~= nil and ADS_Config.THERMAL.FAN or nil
    local fullSpeed = sanitizeNumber(fanConfig ~= nil and fanConfig.RAM_AIR_FULL_SPEED, 100, 1, 1000)
    return math.clamp(sanitizeNumber(speed, 0, 0, 1000) / fullSpeed, 0, 1)
end

local function getCloggingEngineAirflow(vehicle, spec, motorLoadOverride)
    if vehicle == nil or vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() then
        return 0, 0, 0
    end
    local rpmRatio = 1.0
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if motor ~= nil and motor.getMaxRpm ~= nil and motor.getLastModulatedMotorRpm ~= nil then
        local maxRpm = sanitizeNumber(motor:getMaxRpm(), 0, 0)
        if maxRpm > 0 then
            rpmRatio = math.clamp(sanitizeNumber(motor:getLastModulatedMotorRpm(), 0, 0) / maxRpm, 0, 1)
        end
    end
    local rawLoad = motorLoadOverride
    if rawLoad == nil then
        rawLoad = spec ~= nil and spec.dynamicMotorLoad
            or (vehicle.getMotorLoadPercentage ~= nil and vehicle:getMotorLoadPercentage())
            or 0
    end
    local motorLoad = math.clamp(tonumber(rawLoad) or 0, 0, 1)
    local CC = ADS_Config.CONSUMABLES.CLOGGING_COMPONENTS or {}
    local loadBase = sanitizeNumber(CC.ENGINE_AIRFLOW_LOAD_BASE, 0.4, 0, 1)
    local airflow = math.clamp(rpmRatio * (loadBase + (1 - loadBase) * motorLoad), 0, 1)
    return airflow, rpmRatio, motorLoad
end

local function getRadiatorInternalMultiplier(vehicle, speed)
    local fanSpeed
    if ADS_Thermal ~= nil and ADS_Thermal.getCoolingFanSpeed ~= nil then
        fanSpeed = math.clamp(tonumber(ADS_Thermal.getCoolingFanSpeed(vehicle)) or 0, 0, 1)
    else
        fanSpeed = (vehicle ~= nil and vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()) and 1.0 or 0.0
    end
    local ramAir = getCloggingRamAirFlow(speed)
    return math.clamp(math.sqrt(fanSpeed * fanSpeed + ramAir * ramAir), 0, 1), fanSpeed, ramAir
end

local function resetAirSupplyDebugRates(spec)
    local intakeDbg = spec.debugData.airIntake
    intakeDbg.engineAirflow = 0
    intakeDbg.rpmRatio = 0
    intakeDbg.motorLoad = 0
    intakeDbg.ramAir = 0
    intakeDbg.internalMultiplier = 0
    intakeDbg.totalMultiplier = 0
    intakeDbg.cloggingToAdd = 0
    intakeDbg.cloggingToAddPerInterval = 0
    intakeDbg.ratePerHour = 0

    local filterDbg = spec.debugData.airFilter
    local airFilter = spec.consumables ~= nil and spec.consumables.airFilter or nil
    if airFilter ~= nil then
        M.normalizeAirFilterState(airFilter)
        local tierName = normalizeOilTier(airFilter.tier)
        local tiersConfig = ADS_Config.CONSUMABLES.AIR_FILTER_TIERS or {}
        local tierConfig = tiersConfig[tierName] or tiersConfig.ORIGINAL or {}
        filterDbg.airFilterTier = tierName
        filterDbg.tierCloggingMultiplier = sanitizeNumber(tierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)
        filterDbg.installed = airFilter.installed ~= false
        filterDbg.airFilterClogging = math.clamp(tonumber(airFilter.clogging) or 0, 0, 1)
        filterDbg.permanentClogging = math.clamp(tonumber(airFilter.permanentClogging) or 0, 0, 1)
    end
    filterDbg.rpmRatio = 0
    filterDbg.motorLoad = 0
    filterDbg.internalMultiplier = 0
    filterDbg.totalMultiplier = 0
    filterDbg.cloggingToAdd = 0
    filterDbg.cloggingToAddPerInterval = 0
    filterDbg.ratePerHour = 0
    filterDbg.permanentCloggingToAdd = 0
    filterDbg.permanentCloggingToAddPerInterval = 0
    filterDbg.permanentRatePerHour = 0
end

local function updateAirSupplyState(vehicle, spec, motorLoad, speed, dtMultiplier, maintenanceInterval,
        externalInterval, dust, debris, mud)
    local C = ADS_Config.CONSUMABLES
    local CC = C.CLOGGING_COMPONENTS or {}
    local safeDtMultiplier = math.max(tonumber(dtMultiplier) or 0, 0)
    local safeInterval = math.max(tonumber(maintenanceInterval) or ADS_Config.getConsumablesWearIntervalHours(), 0.0001)
    local safeSpeed = math.max(tonumber(speed) or 0, 0)
    local airIntakeClogging = math.clamp(tonumber(spec.airIntakeClogging) or 0, 0.0, 1.0)
    local airFilter = M.normalizeAirFilterState(spec.consumables.airFilter)
    local airFilterInstalled = airFilter.installed ~= false
    local airFilterClogging = math.clamp(tonumber(airFilter.clogging) or 0, 0.0, 1.0)
    -- Reuse the radiator sample only while all three inputs still match.
    -- Speed, fan and engine airflow are sampled at their original call sites.
    local sources = spec.cloggingSources
    if dust == nil or sources == nil or sources.dust ~= dust or sources.debris ~= debris or sources.mud ~= mud then
        dust, debris, mud = getCloggingSourceValues(spec)
    end
    local engineAirflow, rpmRatio, clampedLoad = getCloggingEngineAirflow(vehicle, spec, motorLoad)
    local ramAir = getCloggingRamAirFlow(safeSpeed)

    local intakeDbg = spec.debugData.airIntake
    intakeDbg.dust = dust
    intakeDbg.debris = debris
    intakeDbg.mud = mud

    if not AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut") then
        airIntakeClogging = 0.0
        intakeDbg.externalSource = 0
        intakeDbg.engineAirflow = 0
        intakeDbg.rpmRatio = 0
        intakeDbg.motorLoad = 0
        intakeDbg.ramAir = 0
        intakeDbg.internalMultiplier = 0
        intakeDbg.cloggingSpeed = sanitizeNumber(C.CLOGGING_SPEED, 1.0, 0, 10)
        intakeDbg.totalMultiplier = 0
        intakeDbg.cloggingToAdd = 0
        intakeDbg.cloggingToAddPerInterval = 0
        intakeDbg.ratePerHour = 0
    else
        local externalSource = computeWeightedCloggingSource(dust, debris, mud, CC.AIR_INTAKE)
        local engineShare = sanitizeNumber(CC.AIR_INTAKE_ENGINE_SHARE, 0.8, 0, 1)
        local ramShare = sanitizeNumber(CC.AIR_INTAKE_RAM_SHARE, 0.2, 0, 1)
        local internalMultiplier = math.clamp(engineShare * engineAirflow + ramShare * ramAir, 0, 1)
        local cloggingSpeed = sanitizeNumber(C.CLOGGING_SPEED, 1.0, 0, 10)
        local totalMultiplier = externalSource * internalMultiplier * cloggingSpeed
        local intakeInterval = externalInterval or getExternalCloggingIntervalHours(safeInterval)
        local intervalScale = safeInterval / intakeInterval
        local ratePerInterval = (C.AIR_INTAKE_CLOGGING_RATE or 0) * totalMultiplier
        local ratePerHour = ratePerInterval / intakeInterval
        local intakeCloggingToAdd = ratePerInterval * safeDtMultiplier * intervalScale

        airIntakeClogging = math.min(airIntakeClogging + intakeCloggingToAdd, 1.0)

        intakeDbg.externalSource = externalSource
        intakeDbg.engineAirflow = engineAirflow
        intakeDbg.rpmRatio = rpmRatio
        intakeDbg.motorLoad = clampedLoad
        intakeDbg.ramAir = ramAir
        intakeDbg.internalMultiplier = internalMultiplier
        intakeDbg.cloggingSpeed = cloggingSpeed
        intakeDbg.totalMultiplier = totalMultiplier
        intakeDbg.cloggingToAdd = intakeCloggingToAdd
        intakeDbg.cloggingToAddPerInterval = ratePerHour * safeInterval
        intakeDbg.ratePerHour = ratePerHour
    end

    local airFilterTierName = normalizeOilTier(airFilter.tier)
    local tiersConfig = C.AIR_FILTER_TIERS or {}
    local tierConfig = tiersConfig[airFilterTierName] or tiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(tierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)
    local removableMultiplier = getAirFilterRemovableMultiplier()
    local filterExternalSource = computeWeightedCloggingSource(dust, debris, mud, CC.AIR_FILTER)
    local filterTotalMultiplier = filterExternalSource * engineAirflow * tierCloggingMultiplier
    local permanentRatePerInterval = (C.AIR_FILTER_CLOGGING_RATE or 0) * filterTotalMultiplier
    local currentRatePerInterval = permanentRatePerInterval * removableMultiplier
    local permanentCloggingToAdd = permanentRatePerInterval * safeDtMultiplier
    local filterCloggingToAdd = currentRatePerInterval * safeDtMultiplier

    if airFilterInstalled then
        airFilter.permanentClogging = math.min(airFilter.permanentClogging + permanentCloggingToAdd, 1.0)
        airFilterClogging = math.min(airFilterClogging + filterCloggingToAdd, 1.0)
        airFilter.clogging = airFilterClogging
    else
        permanentRatePerInterval = 0
        currentRatePerInterval = 0
        filterCloggingToAdd = 0
        permanentCloggingToAdd = 0
    end
    spec.airIntakeClogging = airIntakeClogging
    updateEngineAirSupplyLevel(spec)

    local filterDbg = spec.debugData.airFilter
    filterDbg.airFilterTier = airFilterTierName
    filterDbg.tierCloggingMultiplier = tierCloggingMultiplier
    filterDbg.removableMultiplier = removableMultiplier
    filterDbg.installed = airFilterInstalled
    filterDbg.dust = dust
    filterDbg.debris = debris
    filterDbg.mud = mud
    filterDbg.externalSource = filterExternalSource
    filterDbg.rpmRatio = rpmRatio
    filterDbg.motorLoad = clampedLoad
    filterDbg.internalMultiplier = engineAirflow
    filterDbg.totalMultiplier = filterTotalMultiplier
    filterDbg.cloggingToAdd = filterCloggingToAdd
    filterDbg.cloggingToAddPerInterval = currentRatePerInterval
    filterDbg.ratePerHour = currentRatePerInterval / safeInterval
    filterDbg.airFilterClogging = airFilterClogging
    filterDbg.permanentClogging = airFilter.permanentClogging
    filterDbg.permanentCloggingToAdd = permanentCloggingToAdd
    filterDbg.permanentCloggingToAddPerInterval = permanentRatePerInterval
    filterDbg.permanentRatePerHour = permanentRatePerInterval / safeInterval
end

function M.updateEngineConsumables(self, dt, stepInterval, externalInterval, dust, debris, mud)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or AdvancedDamageSystem.getIsElectricVehicle(self) then
        return
    end

    if stepInterval == nil then ensureDebugData(spec) end
    if self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        updateDerivedOilState(self)
        local dbg = spec.debugData.engineConsumables
        local depositsC = ADS_Config.CONSUMABLES.ENGINE_DEPOSITS
        local maximumDepositLevel = sanitizeNumber(depositsC.MAXIMUM_LEVEL, 1.0, 0.0001, 1.0)
        dbg.engineDepositLevel = sanitizeNumber(
            spec.consumables.engineDeposits.level,
            M.DEFAULTS.DEPOSITS,
            0.0,
            maximumDepositLevel
        )
        dbg.engineDepositMode = "engineOff"
        dbg.engineDepositEquivalentSeconds = math.sqrt(dbg.engineDepositLevel / maximumDepositLevel)
            * sanitizeNumber(depositsC.FULL_ACCUMULATION_SECONDS, 30 * 60, 0)
        dbg.engineDepositEquivalentRate = 0
        dbg.engineDepositDeltaPerSecond = 0
        dbg.engineDepositIsIdling = false
        resetAirSupplyDebugRates(spec)
        return
    end

    local motorTemp = spec.engineTemperature or 0
    local motorLoad = spec.dynamicMotorLoad or self:getMotorLoadPercentage() or 0
    local speed = self:getLastSpeed() or 0
   
    local maintenanceInterval = stepInterval or ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = dt / (maintenanceInterval * 60 * 60 * 1000)

    updateEngineDepositState(self, spec, motorLoad, speed, dt)
    updateMotorLubState(self, spec, motorLoad, motorTemp, dtMultiplier)
    updateAirSupplyState(self, spec, motorLoad, speed, dtMultiplier, maintenanceInterval,
        externalInterval, dust, debris, mud)
end

-- ==========================================================
--                HYDRAULIC AND TRANSMISSION
-- ==========================================================

-- Extra oil loss share of a leak effect (0 = none).
local function getLeakEffectValue(vehicle, effectId)
    local effect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, effectId)
        or nil
    return sanitizeNumber(effect ~= nil and effect.value, 0, 0, 50)
end

local function getHydraulicOilLeakModifier(vehicle)
    local effectId = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER"
    local loader = ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
        and ADS_ImplementState.getAttachedFrontLoader(vehicle) or nil
    return getLeakEffectValue(vehicle, effectId) + (loader ~= nil and getLeakEffectValue(loader, effectId) or 0)
end

local headerHydraulicFailureComponents = {
    IMPLEMENT_HYDRAULIC_HOSES_FAILURE = "implementHydraulicHoses",
    IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE = "implementHydraulicCylinders"
}

function M.headerUsesOwnHydraulicCircuit(vehicle, componentId)
    local profile = getHeaderProfile(vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement)
    if getWorkingFluidCapacity(profile, "hydraulicOil") <= 0 then return false end
    if componentId == "implementHydraulicCylinders" then return profile.hydraulicCylindersUseOwnCircuit == true end
    if componentId == "implementHydraulicHoses" then return profile.hydraulicLinesUseOwnCircuit == true end
    return componentId == "headerDrive" and profile.hasOwnHydraulicDrive == true
end

function M.getHeaderHydraulicLeakRate(vehicle, effect, ownCircuit)
    if effect == nil or effect.contributions == nil then return 0 end
    local rate = 0
    for _, contribution in ipairs(effect.contributions) do
        local source = contribution.source
        local componentId = source.componentId or headerHydraulicFailureComponents[source.breakdownId]
        if M.headerUsesOwnHydraulicCircuit(vehicle, componentId) == ownCircuit then
            rate = rate + sanitizeNumber(contribution.value, 0, 0, 50)
        end
    end
    return math.min(rate, 50)
end

do
    local function hasSupplyLeak(header, carrier, oilKey)
        if getHydraulicOilLeakModifier(carrier) > 0
            or getLeakEffectValue(carrier, "HYDRAULIC_OIL_BURST_LOSS") > 0
            or (oilKey == "transmissionHydraulicOil"
                and getLeakEffectValue(carrier, "TRANSMISSION_OIL_CONSUMPTION_MODIFIER") > 0) then
            return true
        end
        local effect = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.resolveEffect ~= nil
            and ADS_VehiclePerformance.resolveEffect(header, "IMPLEMENT_HYDRAULIC_LEAK_RATE") or nil
        return M.getHeaderHydraulicLeakRate(header, effect, false) > 0
    end

    -- Only charge the part of the measured deficit supported by the oil
    -- condition. A leak can lower the level while oil quality is also poor.
    local function attributableDeficit(header, owner, key, measured)
        if owner == nil or measured <= 0 then return 0 end
        local condition = M.getMaintenanceCondition(owner, key, true)
        if condition == nil or condition.severity <= 0 then return 0 end
        if owner == header and key ~= "gearOil" then
            -- The header tank's own wear factor uses quality alone.
            return condition.operation == "topUp" and 0 or measured
        end
        local gear = key == "gearOil"
        local leaking = gear and getLeakEffectValue(header, "IMPLEMENT_GEAR_OIL_LEAK_RATE") > 0
            or (not gear and hasSupplyLeak(header, owner, key))
        if leaking and condition.operation == "topUp" then return 0 end
        if gear and not leaking then return measured end
        -- Bound the evidence by the oil actually supplying this circuit,
        -- even when the carrier's cached lubrication reading differs.
        local film, _, quality = M.calculateOilLubrication(owner, key, M.getConsumableState(owner, key))
        local threshold = gear and ADS_Config.HEADER_SERVICE.OIL_DEFICIT_THRESHOLD
            or ADS_Config.FACTORS.HYDRAULIC_LUBRICATION_DEFICIT.LUBRICATION_THRESHOLD
        return math.min(measured, ADS_Factors.getDeficitIntensity(leaking and quality or film, threshold, 0))
    end

    local function recordShare(result, id, actual, eligible)
        if eligible > 0 then result[id] = eligible >= actual or eligible / actual end
    end

    -- Replace degraded oil or restore pickup only for the inputs outside
    -- operating tolerance. Keep pump loss, temperature, RPM and foaming.
    local freshMotorOil = {quality = 1}
    local function recordMotorOilShare(result, vehicle, condition, responsibility)
        local id = "engineLubricationDeficit"
        local actual = ADS_Factors.get(vehicle, id)
        if actual <= 0 then return end

        local spec = vehicle.spec_AdvancedDamageSystem
        local oil = spec.consumables.motorOil
        local delivery, modifier = M.getEngineOilModifiers(vehicle)
        local ratio = spec.engineOilPressureRatio
        if ratio == nil and spec.engineOilPressureSampled then
            -- Spin-up suppresses pressure penalties for both comparisons.
            ratio = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.FULL_PROTECTION_RATIO
        elseif condition.lowLevel then
            ratio = spec.engineOilFullPickupRatio
        end
        if ratio == nil then
            ratio = M.previewEngineOilPressure(vehicle, condition.lowLevel and 1 or oil.level, delivery)
        end
        local serviced = condition.severity > 0 and condition.operation == "replace" and freshMotorOil or oil
        local film = M.calculateOilLubrication(vehicle, "motorOil", serviced, modifier, ratio)
        local remaining = ADS_Factors.getEngineLubricationDeficit(film, spec.dynamicMotorLoad)
        if condition.severity > 0 then
            recordShare(result, id, actual, actual - remaining)
        else
            remaining = actual
        end
        if responsibility <= 0 or remaining <= 0 or ratio >= 1 then return end
        -- A tolerated oil quality or foaming can limit the film even at
        -- adequate pressure. Do not attribute that part to the warning.
        local safeFilm = M.calculateOilLubrication(vehicle, "motorOil", serviced, modifier,
            ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.FULL_PROTECTION_RATIO)
        local unrelated = ADS_Factors.getEngineLubricationDeficit(safeFilm, spec.dynamicMotorLoad)
        local eligible = math.min(actual, remaining) - unrelated
        if eligible > 0 then
            result.operation = result.operation or {}
            result.operation[id] = {reason = "lowEngineOilPressure", share = responsibility * eligible / actual}
        end
    end

    local function getCuttingImplementMaintenanceStressFactors(vehicle, header, factorLists)
        local result = {}
        for _, key in ipairs(M.IMPLEMENT_CONSUMABLE_KEYS) do
            if implementLubricationKeys[key] or M.FASTENERS_KEYS[key] then
                local condition = M.getMaintenanceCondition(vehicle, key, true)
                if condition ~= nil and condition.severity > 0 and factorLists[key] ~= nil then
                    for _, id in ipairs(factorLists[key]) do result[id] = true end
                end
            end
        end
        local frame = vehicle.spec_AdvancedDamageSystemImplement.factorFrame
        if frame == nil or frame.values == nil then return result end
        local gear = frame.values.gearOilLubricationDeficit or 0
        if gear > 0 then
            recordShare(result, "gearOilLubricationDeficit", gear, attributableDeficit(vehicle, vehicle, "gearOil", gear))
        end
        if header == nil then
            local factorId = "mowerMergerHydraulicLubricationDeficit"
            local merger = frame.values[factorId] or 0
            if merger > 0 then
                recordShare(result, factorId, merger, attributableDeficit(vehicle, vehicle, "hydraulicOil", merger))
            end
        end
        local drive = header and frame.values.headerDriveHydraulicLubricationDeficit or 0
        local cylinder = frame.values.headerCylinderHydraulicLubricationDeficit or 0
        if drive <= 0 and cylinder <= 0 then return result end

        -- The two motors share a single stress contribution. Attribute at
        -- most the stronger eligible source, never their sum.
        local own = frame.headerDriveOwnDeficit or 0
        local supply = frame.headerDriveSupplyDeficit or 0
        local localCylinders = header and header.hydraulicCylindersUseOwnCircuit
        local ownDeficit = math.max(own, localCylinders and cylinder or 0)
        local supplyDeficit = math.max(supply, not localCylinders and cylinder or 0)
        local ownCredit, supplyCredit = 0, 0
        if ownDeficit > 0 then
            ownCredit = attributableDeficit(vehicle, vehicle, M.getHydraulicOilKey(vehicle), ownDeficit)
        end
        if supplyDeficit > 0 then
            local carrier
            if header then
                carrier = ADS_Headers.getCombine(vehicle)
            else
                local hitch = vehicle.spec_AdvancedDamageSystemImplement.hitchContext
                carrier = hitch and hitch.isAttached and hitch.rootVehicle or nil
            end
            if carrier ~= nil then
                supplyCredit = attributableDeficit(vehicle, carrier, M.getHydraulicOilKey(carrier), supplyDeficit)
            end
        end
        if drive > 0 then
            recordShare(result, "headerDriveHydraulicLubricationDeficit", drive,
                math.max(math.min(own, ownCredit), math.min(supply, supplyCredit)))
        end
        if cylinder > 0 then
            recordShare(result, "headerCylinderHydraulicLubricationDeficit", cylinder,
                localCylinders and ownCredit or supplyCredit)
        end
        return result
    end

    function M.getMaintenanceStressFactors(vehicle, oilSource)
        local factorLists = getMaintenanceConfig().STRESS_FACTORS or {}
        local implement = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement
        local header = getHeaderProfile(implement)
        if header ~= nil or mowerService.getProfile(implement) ~= nil then
            return getCuttingImplementMaintenanceStressFactors(vehicle, header, factorLists)
        end
        local result = {}
        local oilKey = oilSource ~= nil and M.getHydraulicOilKey(oilSource) or nil
        local spec = vehicle.spec_AdvancedDamageSystem
        local responsibility = spec and spec.operationWarnings and spec.engineOilPressureRatio
            and spec.engineOilPressureRatio < 1
            and ADS_VehiclePerformance.getOperationResponsibility(vehicle, "lowEngineOilPressure") or 0
        for key in pairs(factorLists) do
            local owner, conditionKey = vehicle, key
            if oilSource ~= nil then
                if key == "loaderLubrication" then
                    conditionKey = "implementJointLubrication"
                else
                    owner = key == oilKey and oilSource or nil
                end
            end
            local condition = owner ~= nil and M.getMaintenanceCondition(owner, conditionKey, true) or nil
            if condition ~= nil and (condition.severity > 0 or (key == "motorOil" and responsibility > 0)) then
                for _, factorId in ipairs(M.getMaintenanceFactorIds(owner, key, factorLists)) do
                    if factorId == "engineLubricationDeficit" then
                        recordMotorOilShare(result, owner, condition, responsibility)
                    elseif factorId == "gearOilLubricationDeficit" and mowerService.getProfile(spec) then
                        local frame = spec.factorFrame
                        local measured = frame and frame.values and frame.values[factorId] or 0
                        recordShare(result, factorId, measured, attributableDeficit(vehicle, owner, key, measured))
                    else
                        result[factorId] = true
                    end
                end
            end
        end
        return result
    end
end

-- Sums IMPLEMENT_HYDRAULIC_LEAK_RATE across all attached ADS implements sharing
-- the tractor's active hydraulic oil circuit.
local function getAttachedImplementHydraulicLeakRate(vehicle, circuitKey)
    if vehicle == nil or ADS_VehiclePerformance == nil or ADS_VehiclePerformance.resolveEffect == nil then
        return 0
    end
    local totalRate = 0
    local visited = {}

    local function visit(node)
        if node == nil or visited[node] then
            return
        end
        visited[node] = true
        if node ~= vehicle then
            local implSpec = node.spec_AdvancedDamageSystemImplement
            if implSpec ~= nil then
                local effect = ADS_VehiclePerformance.resolveEffect(node, "IMPLEMENT_HYDRAULIC_LEAK_RATE")
                local header = getHeaderProfile(implSpec)
                local rate = 0
                if header == nil then
                    rate = sanitizeNumber(effect ~= nil and effect.value, 0, 0, 50)
                elseif ADS_Headers ~= nil and ADS_Headers.getCombine(node) == vehicle then
                    rate = M.getHeaderHydraulicLeakRate(node, effect, false)
                end
                if rate > 0 then
                    totalRate = totalRate + rate
                    implSpec.effectRuntime = implSpec.effectRuntime or {}
                    implSpec.effectRuntime.IMPLEMENT_HYDRAULIC_LEAK_RATE = {
                        status = "ACTIVE",
                        active = true,
                        rate = rate,
                        circuit = circuitKey or "-"
                    }
                elseif implSpec.effectRuntime ~= nil and implSpec.effectRuntime.IMPLEMENT_HYDRAULIC_LEAK_RATE ~= nil then
                    implSpec.effectRuntime.IMPLEMENT_HYDRAULIC_LEAK_RATE = nil
                end
            end
        end
        local attachedList = nil
        if node.getAttachedImplements ~= nil then
            attachedList = node:getAttachedImplements()
        elseif node.spec_attacherJoints ~= nil then
            attachedList = node.spec_attacherJoints.attachedImplements
        end
        for _, entry in pairs(attachedList or {}) do
            local obj = entry ~= nil and entry.object or nil
            if obj ~= nil then
                visit(obj)
            end
        end
    end

    visit(vehicle)
    return totalRate
end

local function updateTransmissionHydraulicLubState(vehicle, spec, motorLoad, transmissionTemp, isCVT, dtMultiplier)
    local C = ADS_Config.CONSUMABLES
    local oil = spec.consumables.transmissionHydraulicOil
    local oilFilter = spec.consumables.transmissionHydraulicOilFilter
    spec.transmissionHydraulicLubricationLevel = spec.transmissionHydraulicLubricationLevel or 1.0
    spec.debugData = spec.debugData or {}
    spec.debugData.transmissionHydraulicConsumables = spec.debugData.transmissionHydraulicConsumables or {}

    local oilTierName = normalizeOilTier(oil.tier)
    local tiersConfig = C.HYDRAULIC_OIL_TIERS or {}
    local tierConfig = tiersConfig[oilTierName] or tiersConfig.ORIGINAL or {}
    local overheatThreshold = sanitizeNumber(tierConfig.OVERHEAT_THRESHOLD, C.HYDRAULIC_OIL_OVERHEAT_THRESHOLD or 95, 50, 150)
    local overloadThreshold = sanitizeNumber(tierConfig.OVERLOAD_THRESHOLD, C.HYDRAULIC_OIL_OVERLOAD_THRESHOLD or 0.85, 0.5, 1.0)
    local tierBurnMultiplier = sanitizeNumber(tierConfig.BURN_RATE_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierQualityMultiplier = sanitizeNumber(tierConfig.QUALITY_DEGRADATION_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierStressSensitivity = sanitizeNumber(tierConfig.STRESS_SENSITIVITY, 1.0, 0.0, 10.0)

    local oilFilterTierName = normalizeOilTier(oilFilter.tier)
    local filterTiersConfig = C.HYDRAULIC_OIL_FILTER_TIERS or {}
    local filterTierConfig = filterTiersConfig[oilFilterTierName] or filterTiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(filterTierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)

    local motorLoadFactor = ADS_Utils.calculateQuadraticMultiplier(motorLoad, overloadThreshold, false, 1.05)
    local transmissionTempFactor = ADS_Utils.calculateQuadraticMultiplier(transmissionTemp, overheatThreshold, false, 120)

    local loadInfluence = motorLoadFactor * (C.HYDRAULIC_OIL_OVERLOAD_FACTOR or 0)
    local tempInfluence = transmissionTempFactor * (C.HYDRAULIC_OIL_OVERHEAT_FACTOR or 0)
    -- As with the motor oil, the tier decides how strongly load and heat age
    -- the oil.
    local wearMultiplier = 1 + (loadInfluence + tempInfluence) * tierStressSensitivity

    -- Transmission leaks always lose UTTO; hydraulic leaks only while the
    -- hydraulics share it.
    local implementHydraulicLeakRate = 0
    local hydraulicConsumptionMultiplier = 1 + getLeakEffectValue(vehicle, "TRANSMISSION_OIL_CONSUMPTION_MODIFIER")
    if not M.hasSeparateHydraulicOil(vehicle) then
        implementHydraulicLeakRate = getAttachedImplementHydraulicLeakRate(vehicle, "transmissionHydraulicOil")
        hydraulicConsumptionMultiplier = hydraulicConsumptionMultiplier
            + getHydraulicOilLeakModifier(vehicle)
            + implementHydraulicLeakRate
    end

    local levelToReduce = C.HYDRAULIC_OIL_BURN_RATE
        * tierBurnMultiplier
        * wearMultiplier
        * hydraulicConsumptionMultiplier
        * dtMultiplier
    local baseQualityToReduce = C.HYDRAULIC_OIL_QUALITY_DEGRADATION_RATE
        * tierQualityMultiplier
        * wearMultiplier
        * dtMultiplier
    local powerContaminationMultiplier = getFuelContaminationMultiplier(
        spec,
        "HYDRAULIC_OIL_POWER_CONTAMINATION"
    )
    local generatedQualityLoss =
        C.HYDRAULIC_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE
        * tierQualityMultiplier
        * wearMultiplier
        * powerContaminationMultiplier
        * dtMultiplier
    local filterCaptureShare = M.getOilFilterCapture("transmissionHydraulicOilFilter", oilFilter, filterTierConfig)
    local capturedContamination = generatedQualityLoss * filterCaptureShare
    local filterCloggingToAdd = capturedContamination * tierCloggingMultiplier
    local unfilteredQualityToReduce = generatedQualityLoss - capturedContamination
    local qualityToReduce = baseQualityToReduce + unfilteredQualityToReduce

    -- Overfilled: the excess is pushed out through the breather and seals; on a
    -- shared circuit the oil returning from the cylinders throws out more.
    local overfill, hydraulicOverfill = getUttoOverfillConfigs(vehicle)
    if overfill ~= nil then
        local progress = M.getOverfillProgress(oil, "transmissionHydraulicOil", overfill.START_LEVEL)
        local expulsionRate = sanitizeNumber(overfill.EXPULSION_RATE, 0, 0)
        if hydraulicOverfill ~= nil and progress > 0 then
            local pressureRatio = ADS_Hydraulic ~= nil and ADS_Hydraulic.getWorkPressureRatio ~= nil
                and ADS_Hydraulic.getWorkPressureRatio(vehicle) or 0
            expulsionRate = expulsionRate
                + sanitizeNumber(hydraulicOverfill.EXPULSION_RATE, 0, 0) * sanitizeNumber(pressureRatio, 0, 0, 1)
        end
        levelToReduce = levelToReduce + expulsionRate * progress * progress * dtMultiplier
    end

    oil.level = math.max(oil.level - levelToReduce, 0.0)
    oil.quality = math.max(oil.quality - qualityToReduce, 0.0)
    oilFilter.clogging = math.min(oilFilter.clogging + filterCloggingToAdd, 1.0)

    local levelState, qualityState
    spec.transmissionHydraulicLubricationLevel, levelState, qualityState =
        M.calculateOilLubrication(vehicle, "transmissionHydraulicOil", oil)

    local dbg = spec.debugData.transmissionHydraulicConsumables
    dbg.oilTier = oilTierName
    dbg.oilFilterTier = oilFilterTierName
    dbg.tierBurnMultiplier = tierBurnMultiplier
    dbg.tierQualityMultiplier = tierQualityMultiplier
    dbg.tierStressSensitivity = tierStressSensitivity
    dbg.oilFilterTierCloggingMultiplier = tierCloggingMultiplier
    dbg.overheatThreshold = overheatThreshold
    dbg.overloadThreshold = overloadThreshold
    dbg.motorLoad = motorLoad
    dbg.transmissionTemp = transmissionTemp
    dbg.isCVT = isCVT
    dbg.dtMultiplier = dtMultiplier
    dbg.motorLoadFactor = motorLoadFactor
    dbg.transmissionTempFactor = transmissionTempFactor
    dbg.loadInfluence = loadInfluence
    dbg.tempInfluence = tempInfluence
    dbg.wearMultiplier = wearMultiplier
    dbg.hydraulicConsumptionMultiplier = hydraulicConsumptionMultiplier
    dbg.implementHydraulicLeakRate = implementHydraulicLeakRate
    dbg.powerContaminationMultiplier = powerContaminationMultiplier
    dbg.oilFilterCaptureShare = filterCaptureShare
    dbg.levelToReduce = levelToReduce
    dbg.baseQualityToReduce = baseQualityToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.generatedQualityLoss = generatedQualityLoss
    dbg.unfilteredQualityToReduce = unfilteredQualityToReduce
    dbg.filterCloggingToAdd = filterCloggingToAdd
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.baseQualityToReducePerInterval = dtMultiplier > 0 and baseQualityToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
    dbg.generatedQualityLossPerInterval = dtMultiplier > 0
        and generatedQualityLoss / dtMultiplier or 0
    dbg.unfilteredQualityToReducePerInterval = dtMultiplier > 0
        and unfilteredQualityToReduce / dtMultiplier or 0
    dbg.filterCloggingToAddPerInterval = dtMultiplier > 0
        and filterCloggingToAdd / dtMultiplier or 0
    dbg.lubricationLevel = spec.transmissionHydraulicLubricationLevel
    dbg.oilLevelState = levelState
    dbg.oilQualityState = qualityState
    dbg.oilLevel = oil.level
    dbg.oilQuality = oil.quality
    dbg.oilFilterClogging = oilFilter.clogging
end

function M.updateTransmissionHydraulicConsumables(self, dt, stepInterval)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or AdvancedDamageSystem.getIsElectricVehicle(self)
        or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local motorLoad = spec.dynamicMotorLoad or self:getMotorLoadPercentage() or 0
    local transmissionTemp = spec.transmissionTemperature or 0
    local maintenanceInterval = stepInterval or ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = dt / (maintenanceInterval * 60 * 60 * 1000)

    updateTransmissionHydraulicLubState(
        self,
        spec,
        motorLoad,
        transmissionTemp,
        AdvancedDamageSystem.hasCVTTransmission(self),
        dtMultiplier
    )
end

-- ==========================================================
--                  SEPARATE HYDRAULIC OIL
-- ==========================================================

-- HVLP oil of separate work hydraulics, built like the UTTO update: load is
-- the working pressure share, heat the separate oil node, wear particles
-- follow the pressure, the filter catches them until its bypass opens.
local function updateHydraulicOilLubState(vehicle, spec, pressureRatio, oilTemperature, dtMultiplier)
    local C = ADS_Config.CONSUMABLES
    local oil = spec.consumables.hydraulicOil
    local oilFilter = spec.consumables.hydraulicOilFilter
    spec.debugData = spec.debugData or {}
    spec.debugData.hydraulicConsumables = spec.debugData.hydraulicConsumables or {}

    local oilTierName = normalizeOilTier(oil.tier)
    local tiersConfig = C.HVLP_OIL_TIERS or {}
    local tierConfig = tiersConfig[oilTierName] or tiersConfig.ORIGINAL or {}
    local overheatThreshold = sanitizeNumber(tierConfig.OVERHEAT_THRESHOLD, 75, 30, 150)
    local overloadThreshold = sanitizeNumber(tierConfig.OVERLOAD_THRESHOLD, 0.85, 0.1, 1.0)
    local tierBurnMultiplier = sanitizeNumber(tierConfig.BURN_RATE_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierQualityMultiplier = sanitizeNumber(tierConfig.QUALITY_DEGRADATION_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierStressSensitivity = sanitizeNumber(tierConfig.STRESS_SENSITIVITY, 1.0, 0.0, 10.0)

    local oilFilterTierName = normalizeOilTier(oilFilter.tier)
    local filterTiersConfig = C.HYDRAULIC_OIL_FILTER_TIERS or {}
    local filterTierConfig = filterTiersConfig[oilFilterTierName] or filterTiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(filterTierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)

    pressureRatio = sanitizeNumber(pressureRatio, 0, 0, 1.2)
    local pressureFactor = ADS_Utils.calculateQuadraticMultiplier(pressureRatio, overloadThreshold, false, 1.05)
    local temperatureFactor = ADS_Utils.calculateQuadraticMultiplier(oilTemperature, overheatThreshold, false, 110)
    local loadInfluence = pressureFactor * sanitizeNumber(C.HVLP_OIL_OVERLOAD_FACTOR, 0, 0)
    local tempInfluence = temperatureFactor * sanitizeNumber(C.HVLP_OIL_OVERHEAT_FACTOR, 0, 0)
    local wearMultiplier = 1 + (loadInfluence + tempInfluence) * tierStressSensitivity
    local implementHydraulicLeakRate = getAttachedImplementHydraulicLeakRate(vehicle, "hydraulicOil")
    local leakMultiplier = 1 + getHydraulicOilLeakModifier(vehicle)
        + implementHydraulicLeakRate

    local levelToReduce = sanitizeNumber(C.HVLP_OIL_BURN_RATE, 0, 0)
        * tierBurnMultiplier * wearMultiplier * leakMultiplier * dtMultiplier
    local baseQualityToReduce = sanitizeNumber(C.HVLP_OIL_QUALITY_DEGRADATION_RATE, 0, 0)
        * tierQualityMultiplier * wearMultiplier * dtMultiplier
    local contaminationConfig = C.HVLP_OIL_PRESSURE_CONTAMINATION or {}
    local contaminationBase = sanitizeNumber(contaminationConfig.BASE, 0.25, 0)
    local contaminationReference = sanitizeNumber(contaminationConfig.REFERENCE_PRESSURE_RATIO, 0.35, 0)
    local pressureContaminationMultiplier = contaminationBase + contaminationReference > 0
        and (contaminationBase + math.min(pressureRatio, 1)) / (contaminationBase + contaminationReference)
        or 1.0
    local generatedQualityLoss = sanitizeNumber(C.HVLP_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE, 0, 0)
        * tierQualityMultiplier * wearMultiplier * pressureContaminationMultiplier * dtMultiplier
    local filterCaptureShare = oilFilter.installed == false and 0 or M.getOilFilterCapture("hydraulicOilFilter", oilFilter, filterTierConfig)
    local capturedContamination = generatedQualityLoss * filterCaptureShare
    local filterCloggingToAdd = capturedContamination * tierCloggingMultiplier
    local unfilteredQualityToReduce = generatedQualityLoss - capturedContamination
    local qualityToReduce = baseQualityToReduce + unfilteredQualityToReduce

    -- Overfilled: oil returning from the cylinders throws the excess out of the
    -- full tank, so it leaves with the work of the hydraulics.
    local overfill = C.HVLP_OIL_OVERFILL
    if overfill ~= nil then
        local progress = M.getOverfillProgress(oil, "hydraulicOil", overfill.START_LEVEL)
        levelToReduce = levelToReduce + sanitizeNumber(overfill.EXPULSION_RATE, 0, 0)
            * progress * progress * math.min(pressureRatio, 1) * dtMultiplier
    end

    oil.level = math.max(oil.level - levelToReduce, 0.0)
    oil.quality = math.max(oil.quality - qualityToReduce, 0.0)
    oilFilter.clogging = math.min(oilFilter.clogging + filterCloggingToAdd, 1.0)

    local levelState, qualityState
    spec.hydraulicLubricationLevel, levelState, qualityState = M.calculateOilLubrication(vehicle, "hydraulicOil", oil)

    local dbg = spec.debugData.hydraulicConsumables
    dbg.oilTier = oilTierName
    dbg.oilFilterTier = oilFilterTierName
    dbg.overheatThreshold = overheatThreshold
    dbg.overloadThreshold = overloadThreshold
    dbg.pressureRatio = pressureRatio
    dbg.oilTemperature = oilTemperature
    dbg.dtMultiplier = dtMultiplier
    dbg.loadInfluence = loadInfluence
    dbg.tempInfluence = tempInfluence
    dbg.wearMultiplier = wearMultiplier
    dbg.hydraulicConsumptionMultiplier = leakMultiplier
    dbg.implementHydraulicLeakRate = implementHydraulicLeakRate
    dbg.powerContaminationMultiplier = pressureContaminationMultiplier
    dbg.oilFilterCaptureShare = filterCaptureShare
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
    dbg.unfilteredQualityToReducePerInterval = dtMultiplier > 0 and unfilteredQualityToReduce / dtMultiplier or 0
    dbg.filterCloggingToAddPerInterval = dtMultiplier > 0 and filterCloggingToAdd / dtMultiplier or 0
    dbg.lubricationLevel = spec.hydraulicLubricationLevel
    dbg.oilLevelState = levelState
    dbg.oilQualityState = qualityState
    dbg.oilLevel = oil.level
    dbg.oilQuality = oil.quality
    dbg.oilFilterClogging = oilFilter.clogging
end

-- The pump turns with the running engine, electric drives included.
function M.updateHydraulicConsumables(self, dt, stepInterval)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or self.getIsMotorStarted == nil or not self:getIsMotorStarted()
        or not M.isConsumableApplicable(self, "hydraulicOil") then
        return
    end

    local pressureRatio = ADS_Hydraulic ~= nil and ADS_Hydraulic.getWorkPressureRatio ~= nil
        and ADS_Hydraulic.getWorkPressureRatio(self) or 0
    local oilTemperature = spec.hydraulicOilTemperature or spec.transmissionTemperature or 0
    local maintenanceInterval = stepInterval or ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = dt / (maintenanceInterval * 60 * 60 * 1000)
    updateHydraulicOilLubState(self, spec, pressureRatio, oilTemperature, dtMultiplier)
end

-- ==========================================================
--                       FUEL FILTER
-- ==========================================================

function M.updateFuelFilterConsumable(self, dt, stepInterval)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or AdvancedDamageSystem.getIsElectricVehicle(self)
        or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local C = ADS_Config.CONSUMABLES
    local maintenanceInterval = stepInterval or ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = dt / (maintenanceInterval * 60 * 60 * 1000)
    local currentFuelUsageRatio = math.clamp(
        tonumber(spec.fuelState ~= nil and spec.fuelState.currentUsageRatio or 0) or 0,
        0.0,
        1.0
    )
    local fuelFilter = spec.consumables.fuelFilter
    local fuelFilterTierName = normalizeOilTier(fuelFilter.tier)
    local tiersConfig = C.FUEL_FILTER_TIERS or {}
    local tierConfig = tiersConfig[fuelFilterTierName] or tiersConfig.ORIGINAL or {}
    local tierCloggingMultiplier = sanitizeNumber(tierConfig.CLOGGING_RATE_MULTIPLIER, 1.0, 0.1, 5.0)

    -- The dirt comes with the fuel pumped through the filter.
    local consumptionFactor = getFuelContaminationMultiplier(spec, "FUEL_FILTER_FUEL_CONTAMINATION")
    local consumptionInfluence = consumptionFactor - 1.0
    local totalMultiplier = consumptionFactor * tierCloggingMultiplier
    local cloggingToAdd = (C.FUEL_FILTER_CLOGGING_RATE or 0) * totalMultiplier * dtMultiplier

    fuelFilter.clogging = math.min(
        math.clamp(tonumber(fuelFilter.clogging) or 0, 0.0, 1.0) + cloggingToAdd,
        1.0
    )

    if stepInterval == nil then ensureDebugData(spec) end
    local dbg = spec.debugData.fuelFilter
    dbg.fuelFilterTier = fuelFilterTierName
    dbg.tierCloggingMultiplier = tierCloggingMultiplier
    dbg.currentFuelUsageRatio = currentFuelUsageRatio
    dbg.consumptionFactor = consumptionFactor
    dbg.consumptionInfluence = consumptionInfluence
    dbg.totalMultiplier = totalMultiplier
    dbg.cloggingToAdd = cloggingToAdd
    dbg.cloggingToAddPerInterval = dtMultiplier > 0 and cloggingToAdd / dtMultiplier or 0
    dbg.fuelFilterClogging = fuelFilter.clogging
end

-- ==========================================================
--                         COOLANT
-- ==========================================================

local function calculateCoolantBoilInfluence(engineTemperature, C, boilThreshold)
    local threshold = tonumber(boilThreshold) or tonumber(C.COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD) or 105
    local maximumTemperature = math.max(
        tonumber(C.COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD_MAX) or 125,
        threshold + 0.1
    )
    local strength = math.max(tonumber(C.COOLANT_BOIL_OVERHEAT_FACTOR) or 0, 0)
    local curve = ADS_Utils.calculateQuadraticMultiplier(
        math.min(engineTemperature, maximumTemperature),
        threshold,
        false,
        maximumTemperature
    )
    return math.min(curve * strength, strength), curve
end

function M.updateCoolantConsumable(self, dt, stepInterval)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or AdvancedDamageSystem.getIsElectricVehicle(self)
        or self.getIsMotorStarted == nil or not self:getIsMotorStarted() then
        return
    end

    local C = ADS_Config.CONSUMABLES
    local coolant = spec.consumables.coolant
    local maintenanceInterval = stepInterval or ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = math.max(tonumber(dt) or 0, 0) / (maintenanceInterval * 60 * 60 * 1000)
    local engineTemperature = sanitizeNumber(spec.engineTemperature, 20, -80, 160)

    local coolantTierName = normalizeOilTier(coolant.tier)
    local tiersConfig = C.COOLANT_TIERS or {}
    local tierConfig = tiersConfig[coolantTierName] or tiersConfig.ORIGINAL or {}
    local overheatThreshold = sanitizeNumber(tierConfig.OVERHEAT_THRESHOLD, 95, 50, 150)
    local boilThreshold = sanitizeNumber(tierConfig.BOIL_OVERHEAT_THRESHOLD, C.COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD or 105, 70, 150)
    local tierQualityMultiplier = sanitizeNumber(tierConfig.QUALITY_DEGRADATION_MULTIPLIER, 1.0, 0.1, 5.0)
    local tierStressSensitivity = sanitizeNumber(tierConfig.STRESS_SENSITIVITY, 1.0, 0.0, 10.0)

    local overheatFactor = ADS_Utils.calculateQuadraticMultiplier(
        engineTemperature,
        overheatThreshold,
        false,
        125
    )
    local tempInfluence = overheatFactor * 1.5
    -- As with the oils, the tier decides how strongly heat ages the coolant.
    local qualityMultiplier = 1.0 + tempInfluence * tierStressSensitivity

    local boilInfluence, boilCurve = calculateCoolantBoilInfluence(engineTemperature, C, boilThreshold)
    local coolantLeakEffect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(self, "COOLANT_LEAK_RATE_MODIFIER")
        or nil
    local coolantLeakRate = sanitizeNumber(
        coolantLeakEffect ~= nil and coolantLeakEffect.value,
        0.0,
        0.0,
        2.0
    )
    local levelLossRate = math.max(tonumber(C.COOLANT_LOSS_RATE) or 0, 0)
        + boilInfluence
        + coolantLeakRate
    local levelToReduce = levelLossRate * dtMultiplier
    local qualityToReduce = math.max(
        tonumber(C.COOLANT_QUALITY_DEGRADATION_RATE) or 0,
        0
    ) * tierQualityMultiplier * qualityMultiplier * dtMultiplier

    coolant.level = math.max(sanitizeNumber(coolant.level, M.DEFAULTS.LEVEL, 0, getFluidLevelCeiling("coolant")) - levelToReduce, 0.0)
    -- Overfilled: the warm coolant expands and the cap vents the excess down to MAX.
    local overfill = C.COOLANT_OVERFILL
    if overfill ~= nil and coolant.level > 1.0 then
        local startTemperature = sanitizeNumber(overfill.VENT_START_TEMPERATURE, 60)
        local span = math.max(sanitizeNumber(overfill.VENT_FULL_TEMPERATURE, 85) - startTemperature, 0.1)
        local warmth = math.min(math.max((engineTemperature - startTemperature) / span, 0), 1)
        local settleSeconds = math.max(sanitizeNumber(overfill.SETTLE_SECONDS, 300, 0), 0.001)
        local seconds = math.max(tonumber(dt) or 0, 0) / 1000
        coolant.level = 1.0 + (coolant.level - 1.0) * math.exp(-warmth * seconds / settleSeconds)
    end
    coolant.quality = math.max(sanitizeNumber(coolant.quality, M.DEFAULTS.LEVEL, 0, 1) - qualityToReduce, 0.0)
    if stepInterval == nil then ensureDebugData(spec) end
    local dbg = spec.debugData.coolant
    dbg.coolantTier = coolantTierName
    dbg.tierQualityMultiplier = tierQualityMultiplier
    dbg.tierStressSensitivity = tierStressSensitivity
    dbg.overheatThreshold = overheatThreshold
    dbg.boilThreshold = boilThreshold
    dbg.level = coolant.level
    dbg.quality = coolant.quality
    dbg.overheatFactor = overheatFactor
    dbg.tempInfluence = tempInfluence
    dbg.qualityMultiplier = qualityMultiplier
    dbg.engineTemperature = engineTemperature
    dbg.boilCurve = boilCurve
    dbg.boilInfluence = boilInfluence
    dbg.coolantLeakRate = coolantLeakRate
    dbg.radiatorLeakRate = coolantLeakRate
    dbg.levelLossRate = levelLossRate
    dbg.levelToReduce = levelToReduce
    dbg.qualityToReduce = qualityToReduce
    dbg.levelToReducePerInterval = dtMultiplier > 0 and levelToReduce / dtMultiplier or 0
    dbg.qualityToReducePerInterval = dtMultiplier > 0 and qualityToReduce / dtMultiplier or 0
end

-- ==========================================================
--                         BATTERY
-- ==========================================================

function M.calculateBatteryDeepDischargeMultiplier(batterySoc, C, tierFactorMult)
    local threshold = math.clamp(tonumber(C.BATTERY_DEEP_DISCHARGE_THRESHOLD) or 0, 0.0001, 1.0)
    local baseFactor = math.max(tonumber(C.BATTERY_DEEP_DISCHARGE_FACTOR) or 1.0, 1.0)
    local factorScale = (tierFactorMult ~= nil) and math.max(tonumber(tierFactorMult) or 0, 0) or 1.0
    local maximumMultiplier = 1.0 + (baseFactor - 1.0) * factorScale
    local curve = ADS_Utils.calculateQuadraticMultiplier(batterySoc, threshold, true, 0.0)
    return 1.0 + curve * (maximumMultiplier - 1.0), curve, threshold
end

local function calculateBatteryVibrationInfluence(vibState, C, tierFactorMult)
    local electricalVibrationConfig = ADS_Config.FACTORS.ELECTRICAL_VIBRATION or {}
    local threshold = tonumber(electricalVibrationConfig.SIGNAL_THRESHOLD) or 0.08
    local maximumSignal = math.max(
        tonumber(electricalVibrationConfig.FULL_EFFECT_SIGNAL) or 0.36,
        threshold + 0.001
    )
    local signal = math.max(tonumber(vibState.smoothed) or 0, 0)
    local fieldMultiplier = math.max(tonumber(vibState.fieldMultiplier) or 1.0, 0)
    local factorScale = (tierFactorMult ~= nil) and math.max(tonumber(tierFactorMult) or 0, 0) or 1.0
    local strength = math.max(tonumber(C.BATTERY_VIBRATION_FACTOR) or 0, 0) * factorScale
    local curve = ADS_Utils.calculateQuadraticMultiplier(
        math.min(signal, maximumSignal),
        threshold,
        false,
        maximumSignal
    )
    local influence = math.min(curve * strength * fieldMultiplier, strength * fieldMultiplier)
    return influence, curve, signal, fieldMultiplier
end

local function calculateBatteryOverheatInfluence(batteryTempC, C, tierFactorMult)
    local threshold = tonumber(C.BATTERY_OVERHEAT_THRESHOLD) or 35
    local maximumTemperature = math.max(
        tonumber(C.BATTERY_OVERHEAT_MAX_TEMP) or 60,
        threshold + 0.1
    )
    local factorScale = (tierFactorMult ~= nil) and math.max(tonumber(tierFactorMult) or 0, 0) or 1.0
    local strength = math.max(tonumber(C.BATTERY_OVERHEAT_FACTOR) or 0, 0) * factorScale
    local curve = ADS_Utils.calculateQuadraticMultiplier(
        math.min(batteryTempC, maximumTemperature),
        threshold,
        false,
        maximumTemperature
    )
    return math.min(curve * strength, strength), curve
end

function M.updateBatteryConsumable(self, dt, inactive)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if not M.isConsumableInstalled(self, "battery") then
        ensureDebugData(spec)
        local dbg = spec.debugData.batteryConsumable
        dbg.isActive = false
        dbg.baseDegradationRate = 0
        dbg.dtMultiplier = 0
        dbg.health = spec.consumables.battery.health
        dbg.soc = 0
        dbg.batteryTempC = 0
        dbg.healthToReduce = 0
        dbg.healthToReducePerInterval = 0
        return
    end

    local C = ADS_Config.CONSUMABLES
    local isActive = not inactive and self.getIsMotorStarted ~= nil and self:getIsMotorStarted() or false
    local baseDegradationRate = math.max(
        tonumber(
            isActive
                and C.BATTERY_ACTIVE_DEGRADATION_RATE
                or C.BATTERY_PASSIVE_DEGRADATION_RATE
        ) or 0,
        0
    )
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local dtMultiplier = math.max(tonumber(dt) or 0, 0) / (maintenanceInterval * 60 * 60 * 1000)
    local batteryHealth = sanitizeNumber(
        spec.consumables.battery.health,
        M.DEFAULTS.BATTERY_HEALTH,
        0.0001,
        1.0
    )
    local batterySoc = sanitizeNumber(spec.batterySoc, 1.0, 0.0, 1.0)
    local batteryTempC = sanitizeNumber(spec.electricalLabOverrides and ADS_Electrical.getBatteryTemperatureC(self) or spec.batteryTempC, 0, -80, 85)
    local vibState = not inactive and spec.chassisVibState or {}
    local batteryTier = (spec.consumables.battery ~= nil and spec.consumables.battery.tier)
        or C.BATTERY_DEFAULT_TIER or "ORIGINAL"
    local tierConfig = (C.BATTERY_TIERS and C.BATTERY_TIERS[batteryTier]) or {}
    local tierDegradationMult = tonumber(tierConfig.DEGRADATION_RATE_MULTIPLIER) or 1.0
    local tierDeepDischargeMult = tonumber(tierConfig.DEEP_DISCHARGE_FACTOR) or 1.0
    local tierVibrationMult = tonumber(tierConfig.VIBRATION_FACTOR) or 1.0
    local tierOverheatMult = tonumber(tierConfig.OVERHEAT_FACTOR) or 1.0

    local deepDischargeMultiplier, deepDischargeCurve =
        M.calculateBatteryDeepDischargeMultiplier(batterySoc, C, tierDeepDischargeMult)
    local vibrationInfluence, vibrationCurve, vibrationSignal, vibrationFieldMultiplier =
        calculateBatteryVibrationInfluence(vibState, C, tierVibrationMult)
    local overheatInfluence, overheatCurve = calculateBatteryOverheatInfluence(batteryTempC, C, tierOverheatMult)
    local totalMultiplier = deepDischargeMultiplier + vibrationInfluence + overheatInfluence
    local healthToReduce = baseDegradationRate * tierDegradationMult * totalMultiplier * dtMultiplier

    spec.consumables.battery.health = math.max(batteryHealth - healthToReduce, 0.0001)

    ensureDebugData(spec)
    local dbg = spec.debugData.batteryConsumable
    dbg.tier = batteryTier
    dbg.tierDegradationMult = tierDegradationMult
    dbg.tierDeepDischargeMult = tierDeepDischargeMult
    dbg.tierVibrationMult = tierVibrationMult
    dbg.tierOverheatMult = tierOverheatMult
    dbg.isActive = isActive
    dbg.baseDegradationRate = baseDegradationRate
    dbg.dtMultiplier = dtMultiplier
    dbg.health = spec.consumables.battery.health
    dbg.soc = batterySoc
    dbg.batteryTempC = batteryTempC
    dbg.deepDischargeCurve = deepDischargeCurve
    dbg.deepDischargeMultiplier = deepDischargeMultiplier
    dbg.vibrationRaw = math.max(tonumber(vibState.raw) or 0, 0)
    dbg.vibrationSignal = vibrationSignal
    dbg.vibrationFieldMultiplier = vibrationFieldMultiplier
    dbg.vibrationCurve = vibrationCurve
    dbg.vibrationInfluence = vibrationInfluence
    dbg.overheatCurve = overheatCurve
    dbg.overheatInfluence = overheatInfluence
    dbg.totalMultiplier = totalMultiplier
    dbg.healthToReduce = healthToReduce
    dbg.healthToReducePerInterval = dtMultiplier > 0 and healthToReduce / dtMultiplier or 0
end

-- ==========================================================
--                   RADIATOR CLOGGING
-- ==========================================================

function M.updateRadiatorClogging(self, dt, stepInterval)
    local C = ADS_Config.CONSUMABLES
    local CC = C.CLOGGING_COMPONENTS or {}
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    if stepInterval == nil then ensureDebugData(spec) end
    local dbg = spec.debugData.radiator

    if not AdvancedDamageSystem.getVehicleCapability(self, "requiresBlowOut") then
        spec.radiatorClogging = 0
        dbg.dust = 0
        dbg.debris = 0
        dbg.mud = 0
        dbg.externalSource = 0
        dbg.fanSpeed = 0
        dbg.ramAir = 0
        dbg.internalMultiplier = 0
        dbg.cloggingSpeed = sanitizeNumber(C.CLOGGING_SPEED, 1.0, 0, 10)
        dbg.totalMultiplier = 0
        dbg.cloggingToAdd = 0
        dbg.cloggingToAddPerInterval = 0
        dbg.ratePerHour = 0
        return
    end

    local safeDt = math.max(tonumber(dt) or 0, 0)
    local lastSpeed = self.getLastSpeed ~= nil and math.max(tonumber(self:getLastSpeed()) or 0, 0) or 0
    local dust, debris, mud = getCloggingSourceValues(spec)
    local externalSource = computeWeightedCloggingSource(dust, debris, mud, CC.RADIATOR)
    local internalMultiplier, fanSpeed, ramAir = getRadiatorInternalMultiplier(self, lastSpeed)
    local cloggingSpeed = sanitizeNumber(C.CLOGGING_SPEED, 1.0, 0, 10)
    local totalMultiplier = externalSource * internalMultiplier * cloggingSpeed
    local maintenanceInterval = math.max(tonumber(stepInterval or ADS_Config.getConsumablesWearIntervalHours()) or 5, 0.0001)
    local radiatorInterval = getExternalCloggingIntervalHours(maintenanceInterval)
    local dtMultiplier = safeDt / (radiatorInterval * 60 * 60 * 1000)
    local ratePerInterval = (C.RADIATOR_CLOGGING_RATE or 0) * totalMultiplier
    local ratePerHour = ratePerInterval / radiatorInterval
    local change = ratePerInterval * dtMultiplier

    spec.radiatorClogging = math.min(math.max(tonumber(spec.radiatorClogging) or 0, 0) + change, 1.0)

    dbg.dust = dust
    dbg.debris = debris
    dbg.mud = mud
    dbg.externalSource = externalSource
    dbg.fanSpeed = fanSpeed
    dbg.ramAir = ramAir
    dbg.internalMultiplier = internalMultiplier
    dbg.cloggingSpeed = cloggingSpeed
    dbg.totalMultiplier = totalMultiplier
    dbg.cloggingToAdd = change
    dbg.cloggingToAddPerInterval = ratePerHour * maintenanceInterval
    dbg.ratePerHour = ratePerHour

    -- Share only the inputs. The intake has different weights and dt scaling.
    if stepInterval ~= nil then return radiatorInterval, dust, debris, mud end
end

-- ----------------------------------------------------------
--                    REVERSIBLE FAN
-- ----------------------------------------------------------

local function getFanPreparationDuration()
    return sanitizeNumber(ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO.PREPARATION_DURATION, 1500, 0)
end

local function getFanSpeedLimit(vehicle)
    if ADS_Thermal == nil or ADS_Thermal.getCoolingFanDriveLimit == nil then return 1 end
    return sanitizeNumber(ADS_Thermal.getCoolingFanDriveLimit(vehicle), 1, 0, 1)
end

local function getFanCleaningTarget(clogging, config, efficiency)
    clogging = sanitizeNumber(clogging, 0, 0, 1)
    local floor = sanitizeNumber(config.RESIDUAL_CLOGGING, 0.20, 0, 1)
    local maxFloor = sanitizeNumber(config.MAX_RESIDUAL_CLOGGING, 0.50, floor, 1)
    floor = floor + (maxFloor - floor) * (1 - efficiency)
    local share = sanitizeNumber(config.REMOVAL_SHARE, 0.80, 0, 1)
    local removable = math.max(clogging - floor, 0) * share
    return clogging - removable, removable
end

local function applyFanCleaning(clogging, target, removable, progress)
    clogging = sanitizeNumber(clogging, 0, 0, 1)
    -- Concurrent servicing or washing can lower either channel below its target.
    local cleaned = math.min(clogging, math.max(target, clogging - removable * progress))
    return cleaned, clogging - cleaned
end

-- Return cumulative removed share, its derivative (per millisecond), and the
-- initial puff strength. The latter fades to zero over the shared burst phase.
-- Integrating the quadratic tail analytically preserves the cleaning balance
-- even when a distributed simulation step crosses several presentation phases.
local function getFanBlowoutProgress(elapsed, duration)
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL
    local spinUp = math.clamp(getFanPreparationDuration() + sanitizeNumber(config.AUDIO.START_DURATION, 1500, 0)
        + sanitizeNumber(config.BLOWOUT.START_DELAY, -500), 0, duration - 1)
    if elapsed < spinUp then return 0, 0, 0 end
    if elapsed >= duration then return 1, 0, 0 end
    local available = duration - spinUp
    local burst = math.min(sanitizeNumber(config.BLOWOUT.BURST_DURATION, 1000, 1), available)
    local share = burst >= available and 1 or sanitizeNumber(config.BLOWOUT.BURST_SHARE, 0.65, 0, 1)
    local time = elapsed - spinUp
    if time < burst then return share * time / burst, share / burst, (1 - time / burst)^2 end
    local tail = available - burst
    local remaining = 1 - (time - burst) / tail
    return 1 - (1 - share) * remaining^3, 3 * (1 - share) * remaining^2 / tail, 0
end

local function syncRadiatorFanPresentation(vehicle, scale, dt)
    local state = vehicle.spec_AdvancedDamageSystem.radiatorFanReversal
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
    local remaining = state.active and math.max(state.duration - state.elapsed, 0) or 0
    local active = remaining > 0
    local demand = config.ENABLED == true and active and scale or 0
    local emitting = demand > 0
    state.dustSyncElapsed = (state.dustSyncElapsed or 0) + (dt or 0)
    if active ~= (state.presentationActive == true) or emitting ~= (state.dustEmitting == true)
        or (active and state.dustSyncElapsed >= sanitizeNumber(config.SYNC_INTERVAL, 500, 1)) then
        state.presentationActive = active
        state.dustEmitting = emitting == true
        state.dustSyncElapsed = 0
        local status = active and "ACTIVE" or "STOP"
        -- BroadcastEvent does not execute the event on the listen server.
        M.receiveRadiatorFanPresentation(vehicle, status, remaining, state.elapsed or 0, demand)
        if ADS_EffectSyncEvent ~= nil then
            ADS_EffectSyncEvent.send(vehicle, "RADIATOR_FAN_DUST", status, remaining, math.floor(state.elapsed or 0), demand)
        end
    end
end

M.REVERSIBLE_FAN_STATE_ID = "REVERSIBLE_COOLING_FAN"

-- Reason codes of a refused cycle. The index is the network id of the code
-- (ADS_RadiatorFanReversalEvent); the l10n key is "ads_fan_reversal_" .. code.
-- Keep the legacy "clean" id reserved to preserve the refusal protocol.
M.FAN_REVERSAL_REASONS = {"unavailable", "notInstalled", "underService",
    "engineStopped", "active", "coolingDown", "clean", "fanBroken"}

function M.hasReversibleFan(vehicle)
    return vehicle ~= nil and vehicle.hasBreakdown ~= nil
        and vehicle:hasBreakdown(M.REVERSIBLE_FAN_STATE_ID) == true
end

function M.getRadiatorFanSettingsBlockReason(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or vehicle.isDeleted
        or ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.ENABLED ~= true
        or vehicle:getIsADSExcluded() then
        return "unavailable"
    end
    if not AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut")
        or AdvancedDamageSystem.getVehicleCapability(vehicle, "isElectricVehicle")
        or vehicle.getIsMotorStarted == nil then
        return "unavailable"
    end
    if not M.hasReversibleFan(vehicle) then return "notInstalled" end
    if vehicle.propertyState == 4
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)) then
        return "unavailable"
    end
    return nil
end

local function getFanReversalBlockReason(vehicle)
    if vehicle == nil or not vehicle.isServer then return "unavailable" end
    local reason = M.getRadiatorFanSettingsBlockReason(vehicle)
    if reason ~= nil then return reason end
    if vehicle:isUnderService() then return "underService" end
    if not vehicle:getIsMotorStarted() then return "engineStopped" end
    if getFanSpeedLimit(vehicle) <= 0 then return "fanBroken" end
    return nil
end

function M.isRadiatorFanAutoIntervalValid(minutes)
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL
    return type(minutes) == "number" and minutes >= 0 and minutes <= config.AUTO_INTERVAL_MAX_MINUTES
        and minutes % config.AUTO_INTERVAL_STEP_MINUTES == 0
end

function M.setRadiatorFanAutoInterval(vehicle, minutes)
    if vehicle == nil or not vehicle.isServer or not M.isRadiatorFanAutoIntervalValid(minutes)
        or M.getRadiatorFanSettingsBlockReason(vehicle) ~= nil then return false end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.radiatorFanAutoIntervalMinutes ~= minutes then
        spec.radiatorFanAutoIntervalMinutes = minutes
        spec.radiatorFanAutoElapsed = 0
        M.raiseDirty(vehicle)
    end
    return true
end

--- Aborts a running cycle without undoing the dirt already removed. The
--- cooldown keeps running, so stopping cannot be used to skip it.
function M.stopRadiatorFanReversal(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local state = spec ~= nil and spec.radiatorFanReversal or nil
    if state == nil or not vehicle.isServer then return false end
    state.active = false
    syncRadiatorFanPresentation(vehicle, 0)
    return true
end

function M.removeRadiatorFanReversal(vehicle)
    if not vehicle.isServer then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    M.stopRadiatorFanReversal(vehicle)
    spec.radiatorFanReversal = nil
    spec.radiatorFanAutoElapsed = 0
    if (spec.radiatorFanAutoIntervalMinutes or 0) > 0 then
        spec.radiatorFanAutoIntervalMinutes = 0
        M.raiseDirty(vehicle)
    end
end

--- Starts one blow-out cycle on the server. Returns false and a code
--- of M.FAN_REVERSAL_REASONS when the cycle cannot start.
function M.startRadiatorFanReversal(vehicle)
    local reason = getFanReversalBlockReason(vehicle)
    if reason ~= nil then return false, reason end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.radiatorFanReversal
    if state ~= nil and state.active then return false, "active" end
    if state ~= nil and state.cooldownRemaining > 0 then return false, "coolingDown" end
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL
    if state == nil then
        state = {active = false, elapsed = 0, cooldownRemaining = 0, lastRemoved = 0, completedCycles = 0}
        spec.radiatorFanReversal = state
    end
    state.active = true
    state.elapsed = 0
    state.duration = sanitizeNumber(config.DURATION, 9500, 1)
    state.initialClogging = sanitizeNumber(spec.radiatorClogging, 0, 0, 1)
    state.initialAirIntakeClogging = sanitizeNumber(spec.airIntakeClogging, 0, 0, 1)
    local efficiency = getFanSpeedLimit(vehicle)
    state.targetClogging, state.removable = getFanCleaningTarget(state.initialClogging, config, efficiency)
    state.targetAirIntakeClogging, state.airIntakeRemovable = getFanCleaningTarget(state.initialAirIntakeClogging, config, efficiency)
    state.lastRemoved = 0
    state.lastAirIntakeRemoved = 0
    state.cooldownRemaining = sanitizeNumber(config.COOLDOWN, 0, 0)
    spec.radiatorFanAutoElapsed = 0
    syncRadiatorFanPresentation(vehicle, 0)
    return true
end

function M.updateRadiatorFanAutoCycle(vehicle, dt)
    if not vehicle.isServer then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local interval = (spec.radiatorFanAutoIntervalMinutes or 0) * 60000
    if interval == 0 or ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.ENABLED ~= true or not M.hasReversibleFan(vehicle)
        or vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() or vehicle:isUnderService() then
        return
    end
    -- Keep a due cycle pending if the same guards as manual blow-out block it.
    spec.radiatorFanAutoElapsed = math.min(spec.radiatorFanAutoElapsed + dt, interval)
    if spec.radiatorFanAutoElapsed >= interval then M.startRadiatorFanReversal(vehicle) end
end

-- Uses elapsed simulation time from the existing distributed vehicle cycle.
-- Splitting at the cycle end keeps large steps equivalent to small ones.
function M.updateRadiatorFanReversal(vehicle, dt, options)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local state = spec ~= nil and spec.radiatorFanReversal or nil
    if state == nil or not vehicle.isServer then return end
    local remaining = sanitizeNumber(dt, 0, 0)
    local oldClogging = spec.radiatorClogging
    local oldAirIntakeClogging = spec.airIntakeClogging
    local efficiency = getFanSpeedLimit(vehicle)
    local blocked = getFanReversalBlockReason(vehicle) ~= nil
        or (options ~= nil and options.inactive == true)
    if blocked then
        state.active = false
        state.cooldownRemaining = math.max(state.cooldownRemaining - remaining, 0)
        syncRadiatorFanPresentation(vehicle, 0, remaining)
        return
    end
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL
    if state.active then
        -- Keep the cycle's starting mass, but follow drive damage/repairs live.
        -- applyFanCleaning never adds dirt when the new floor exceeds current dirt.
        state.targetClogging, state.removable = getFanCleaningTarget(state.initialClogging, config, efficiency)
        state.targetAirIntakeClogging, state.airIntakeRemovable = getFanCleaningTarget(state.initialAirIntakeClogging, config, efficiency)
    end
    while remaining > 0 do
        local step = remaining
        if state.active then
            step = math.min(step, state.duration - state.elapsed)
            local before = getFanBlowoutProgress(state.elapsed, state.duration)
            local after = getFanBlowoutProgress(state.elapsed + step, state.duration)
            -- Scale this step's removed mass, so a fault or repair mid-cycle
            -- affects only subsequent cleaning and never restores removed dirt.
            local progress = (after - before) * efficiency
            local cleaned, removed = applyFanCleaning(spec.radiatorClogging,
                state.targetClogging, state.removable, progress)
            spec.radiatorClogging = cleaned
            state.lastRemoved = state.lastRemoved + removed
            cleaned, removed = applyFanCleaning(spec.airIntakeClogging,
                state.targetAirIntakeClogging, state.airIntakeRemovable, progress)
            spec.airIntakeClogging = cleaned
            state.lastAirIntakeRemoved = state.lastAirIntakeRemoved + removed
            state.elapsed = math.min(state.elapsed + step, state.duration)
            if state.elapsed >= state.duration then
                state.active = false
                state.completedCycles = state.completedCycles + 1
            end
        end
        state.cooldownRemaining = math.max(state.cooldownRemaining - step, 0)
        remaining = math.max(remaining - step, 0)
    end
    local demand = 0
    if state.active then
        local removable = 0
        if spec.radiatorClogging > state.targetClogging then removable = state.removable end
        if spec.airIntakeClogging > state.targetAirIntakeClogging then
            removable = removable + state.airIntakeRemovable
        end
        local dust = config.DUST
        local _, flow = getFanBlowoutProgress(state.elapsed, state.duration)
        local rate = sanitizeNumber(dust.REFERENCE_REMOVAL_PER_SECOND, 0.42, 0.000001)
        demand = math.min(removable * flow * 1000 * efficiency / rate, 1)
    end
    syncRadiatorFanPresentation(vehicle, demand, sanitizeNumber(dt, 0, 0))
    if spec.airIntakeClogging ~= oldAirIntakeClogging then updateEngineAirSupplyLevel(spec) end
    if spec.radiatorClogging ~= oldClogging or spec.airIntakeClogging ~= oldAirIntakeClogging then
        M.raiseDirty(vehicle)
    end
end

-- ----------------------------------------------------------
--                     FAN PRESENTATION
-- ----------------------------------------------------------

local function getFanPresentationTime()
    return g_time or (g_currentMission ~= nil and g_currentMission.time) or 0
end

-- Client copy of the running cycle window for the cab lamp (ADS_Hud). The
-- start is fixed once, so periodic snapshots never shift the signal rhythm;
-- only the end follows them. A fresh cycle (elapsed 0) restarts the rhythm.
local function updateRadiatorFanIndicator(vehicle, status, remaining, elapsed)
    local spec = vehicle.spec_AdvancedDamageSystem
    remaining = sanitizeNumber(remaining, 0, 0)
    if not vehicle.isClient or status ~= "ACTIVE" or remaining <= 0 then
        spec.radiatorFanIndicator = nil
        return
    end
    local now = getFanPresentationTime()
    elapsed = sanitizeNumber(elapsed, 0, 0)
    local state = spec.radiatorFanIndicator
    if state == nil or elapsed == 0 then
        state = {startedAt = now - elapsed}
        spec.radiatorFanIndicator = state
    end
    state.endsAt = now + remaining
end

--- Milliseconds since the running cycle started on this client, or nil when
--- no cycle is shown.
function M.getRadiatorFanIndicatorElapsed(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local state = spec ~= nil and spec.radiatorFanIndicator or nil
    if state == nil then return nil end
    local now = getFanPresentationTime()
    if now >= state.endsAt then return nil end
    return math.max(now - state.startedAt, 0)
end

-- ----------------------------------------------------------
--                    FAN AUDIO PRESENTATION
-- ----------------------------------------------------------

-- handOver keeps the stock loop playing so the continuous cooling fan sound
-- takes it over without a restart; every other release stops it.
function M.releaseRadiatorFanAudio(vehicle, handOver)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.radiatorFanAudio == nil then return end
    if ADS_Audio ~= nil then
        ADS_Audio.resetLoop(vehicle, "vehicle.radiatorFanPreparation")
        if handOver ~= true then
            ADS_Audio.resetLoop(vehicle, "vehicle.radiatorFan")
        end
    end
    spec.radiatorFanAudio = nil
end

local function isCoolingFanAudioEnabled(config)
    return config.ENABLED == true and config.NORMAL_ENABLED == true
end

-- Live fan rotation from the thermal model (clutch x drive wear x engine rpm).
local function getNormalFanAudioSpeed(vehicle, config)
    if not vehicle:getIsMotorStarted() then return 0 end
    if ADS_Thermal ~= nil and ADS_Thermal.getCoolingFanSpeed ~= nil then
        return sanitizeNumber(ADS_Thermal.getCoolingFanSpeed(vehicle), 0, 0, 1)
    end
    return 0
end

-- Loudness of the continuous fan relative to VOLUME_SCALE; 0 when the
-- continuous sound is disabled, so the reversal fades out as a lone layer.
local function getNormalFanAudioVolume(config, speed)
    if not isCoolingFanAudioEnabled(config) then return 0 end
    return sanitizeNumber(speed, 0, 0, 1) ^ sanitizeNumber(config.NORMAL_VOLUME_EXPONENT, 1.5, 0.1, 5)
end

local function getFanAudioPitchOffset(config, speed)
    local minimumPitch = sanitizeNumber(config.PITCH_MIN, 0.65, 0.1, 2)
    local maximumPitch = sanitizeNumber(config.PITCH_MAX, 1.15, minimumPitch, 3)
    return minimumPitch + (maximumPitch - minimumPitch) * speed - 1
end

-- ----------------------------------------------------------
--               CONTINUOUS COOLING FAN AUDIO
-- ----------------------------------------------------------

function M.releaseCoolingFanAudio(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.coolingFanAudio == nil then return end
    if ADS_Audio ~= nil and spec.radiatorFanAudio == nil then
        ADS_Audio.resetLoop(vehicle, "vehicle.radiatorFan")
    end
    spec.coolingFanAudio = nil
end

-- Runs on the 100 ms specialization timer. Speed is smoothed so rpm steps
-- and network updates never zipper; the reversal owns the loop while active.
function M.updateCoolingFanAudio(vehicle, dt)
    if ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO
    if not vehicle.isClient or ADS_Audio == nil or not isCoolingFanAudioEnabled(config)
        or vehicle:getIsADSExcluded() then
        M.releaseCoolingFanAudio(vehicle)
        return
    end
    local targetSpeed = getNormalFanAudioSpeed(vehicle, config)
    local state = spec.coolingFanAudio
    if state == nil then
        if targetSpeed <= 0 then return end
        state = {speed = 0}
        spec.coolingFanAudio = state
    end
    if spec.radiatorFanAudio ~= nil then
        -- Follow the reversal so the hand-over resumes from its final speed.
        if state.handOverSpeed ~= nil then state.speed = state.handOverSpeed end
        return
    end
    state.handOverSpeed = nil
    local smoothing = sanitizeNumber(config.NORMAL_SMOOTHING_TIME, 800, 1)
    local safeDt = sanitizeNumber(dt, 0, 0)
    state.speed = state.speed + (targetSpeed - state.speed) * (safeDt / (smoothing + safeDt))
    state.speed = math.min(state.speed, getFanSpeedLimit(vehicle))
    if targetSpeed <= 0 and state.speed < 0.01 then
        M.releaseCoolingFanAudio(vehicle)
        return
    end
    ADS_Audio.updateLoop(vehicle, "vehicle.radiatorFan", {
        active = true, loops = 0,
        pitch = getFanAudioPitchOffset(config, state.speed),
        volumeScale = sanitizeNumber(config.VOLUME_SCALE, 1, 0, 3) * getNormalFanAudioVolume(config, state.speed)
    })
    -- Keep updating through the spin-down after the engine stops.
    if targetSpeed <= 0 and vehicle.raiseActive ~= nil then vehicle:raiseActive() end
end

function M.updateRadiatorFanAudio(vehicle)
    if ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.radiatorFanAudio
    if state == nil then return end
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO
    local now = getFanPresentationTime()
    local speedLimit = getFanSpeedLimit(vehicle)
    if not config.ENABLED or vehicle:getIsADSExcluded() or ADS_Audio == nil or speedLimit <= 0 then
        M.releaseRadiatorFanAudio(vehicle)
        return
    end
    if now >= state.endsAt then
        M.releaseRadiatorFanAudio(vehicle, vehicle:getIsMotorStarted() and isCoolingFanAudioEnabled(config))
        return
    end
    if not vehicle:getIsMotorStarted() then state.finished = true end
    local normalSpeed = math.min(getNormalFanAudioSpeed(vehicle, config), speedLimit)
    local normalVolume = getNormalFanAudioVolume(config, normalSpeed)
    local peakVolume = speedLimit ^ sanitizeNumber(config.NORMAL_VOLUME_EXPONENT, 1, 0.1)
    local preparation = getFanPreparationDuration()
    if now - state.startedAt < preparation then
        if state.finished then
            M.releaseRadiatorFanAudio(vehicle)
            return
        end
        state.phase, state.speed, state.volume = "preparing", normalSpeed, 0
        if vehicle.raiseActive ~= nil then vehicle:raiseActive() end
        return
    end
    if state.preparationPlaying then
        ADS_Audio.resetLoop(vehicle, "vehicle.radiatorFanPreparation")
        state.preparationPlaying = nil
    end
    local endDuration = math.min(sanitizeNumber(config.END_DURATION, 1500, 1), state.endsAt - state.startedAt)
    local speed, volume
    if state.finished then
        if state.stopStartedAt == nil then
            state.stopStartedAt = now
            state.stopEndsAt = math.min(now + endDuration, state.endsAt)
            state.stopSpeed = state.speed or normalSpeed
            state.stopVolume = state.volume or 0
        end
        if now >= state.stopEndsAt then
            M.releaseRadiatorFanAudio(vehicle, vehicle:getIsMotorStarted() and isCoolingFanAudioEnabled(config))
            return
        end
        local progress = math.clamp((now - state.stopStartedAt) / (state.stopEndsAt - state.stopStartedAt), 0, 1)
        local fade = progress * progress * (3 - 2 * progress)
        speed = state.stopSpeed + (normalSpeed - state.stopSpeed) * fade
        volume = state.stopVolume + (normalVolume - state.stopVolume) * fade
        state.phase = "decelerating"
    elseif state.endsAt - now <= endDuration then
        local progress = math.clamp(1 - (state.endsAt - now) / endDuration, 0, 1)
        local fade = progress * progress * (3 - 2 * progress)
        speed = speedLimit + (normalSpeed - speedLimit) * fade
        volume = peakVolume + (normalVolume - peakVolume) * fade
        state.phase = "decelerating"
    else
        local acceleration = sanitizeNumber(config.ACCELERATION_DURATION, 500, 1)
        local progress = math.clamp((now - state.startedAt - preparation) / acceleration, 0, 1)
        local rise = 1 - (1 - progress)^3
        speed = state.startSpeed + (speedLimit - state.startSpeed) * rise
        local startVolume = state.startVolume or 0
        volume = startVolume + (peakVolume - startVolume) * rise
        state.phase = progress < 1 and "accelerating" or "full"
    end
    speed, volume = math.min(speed, speedLimit), math.min(volume, peakVolume)
    state.speed, state.volume = speed, volume
    if spec.coolingFanAudio ~= nil then
        -- The continuous sound resumes from the speed the reversal ends at.
        spec.coolingFanAudio.handOverSpeed = speed
    end
    ADS_Audio.updateLoop(vehicle, "vehicle.radiatorFan", {
        active = true, loops = 0,
        pitch = getFanAudioPitchOffset(config, speed),
        volumeScale = sanitizeNumber(config.VOLUME_SCALE, 1, 0, 3) * volume
    })
    if vehicle.raiseActive ~= nil then vehicle:raiseActive() end
end

function M.receiveRadiatorFanPresentation(vehicle, status, remaining, elapsed, demand)
    if ADS_Utils.isHeadlessServer() then return end
    M.receiveRadiatorFanDust(vehicle, status, remaining, demand, elapsed)
    updateRadiatorFanIndicator(vehicle, status, remaining, elapsed)
    if not vehicle.isClient or ADS_Audio == nil then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.radiatorFanAudio
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUDIO
    if not config.ENABLED or vehicle:getIsADSExcluded() or getFanSpeedLimit(vehicle) <= 0 then
        M.releaseRadiatorFanAudio(vehicle)
        return
    end
    remaining = sanitizeNumber(remaining, 0, 0)
    if status == "ACTIVE" and remaining > 0 and vehicle:getIsMotorStarted() then
        local now = getFanPresentationTime()
        elapsed = sanitizeNumber(elapsed, 0, 0)
        -- With no cooldown a new cycle may arrive while an aborted one is
        -- still fading. Its initial event starts a fresh preparation phase.
        if elapsed == 0 and state ~= nil and (state.finished or now >= state.endsAt) then
            M.releaseRadiatorFanAudio(vehicle)
            state = nil
        end
        if state == nil then
            local startSpeed = getNormalFanAudioSpeed(vehicle, config)
            local continuous = spec.coolingFanAudio
            if continuous ~= nil then startSpeed = continuous.speed end
            state = {startSpeed = startSpeed, startVolume = getNormalFanAudioVolume(config, startSpeed)}
            spec.radiatorFanAudio = state
            -- A late observer joins the current phase without replaying the
            -- blade adjustment. Only the initial cycle event starts this one-shot.
            if elapsed == 0 and getFanPreparationDuration() > 0 then
                state.preparationPlaying = ADS_Audio.updateLoop(vehicle, "vehicle.radiatorFanPreparation", {
                    active = true, loops = 1, volumeScale = sanitizeNumber(config.VOLUME_SCALE, 1, 0, 3)
                })
            end
        end
        -- A late observer joins the current RPM envelope. Snapshots cannot
        -- restart acceleration or undo an already requested interruption.
        if not state.finished then
            state.startedAt = now - elapsed
            state.endsAt = now + remaining
        end
    elseif state ~= nil then
        state.finished = true
    else
        return
    end
    M.updateRadiatorFanAudio(vehicle)
end

-- ----------------------------------------------------------
--                    FAN DUST PRESENTATION
-- ----------------------------------------------------------

function M.releaseRadiatorFanDust(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local state = spec ~= nil and spec.radiatorFanDust or nil
    if state == nil then return end
    ADS_ExhaustPuffs.releasePuffLayer(state)
    spec.radiatorFanDust = nil
end

local function stopRadiatorFanDust(state)
    if not state.emitting then return end
    state.emitting, state.emissionRate, state.opacity = false, 0, 0
    for _, outlet in ipairs(state.outlets) do outlet.remainder = 0 end
    state.releaseAt = getFanPresentationTime() + state.lifespan
end

local function reportFanDustFailure(vehicle, reason)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.radiatorFanDustError == reason then return end
    spec.radiatorFanDustError = reason
    if Logging ~= nil and Logging.warning ~= nil then
        Logging.warning("[ADS] Fan dust: %s (%s)", reason, tostring(vehicle.configFileName))
    end
end

local function updateFanDustWind(state)
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    local weather = environment ~= nil and environment.weather or nil
    local updater = weather ~= nil and weather.windUpdater or nil
    local x, z, speed = 0, 0, 0
    if updater ~= nil and updater.getCurrentValues ~= nil then x, z, speed = updater:getCurrentValues() end
    x, z = sanitizeNumber(x, 0, -1, 1), sanitizeNumber(z, 0, -1, 1)
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
    speed = sanitizeNumber(speed, 0, 0, config.MAX_WIND_SPEED_MPS) * config.WIND_COUPLING
    local length = math.sqrt(x * x + z * z)
    local scale = length > 0.000001 and speed / length or 0
    state.windX, state.windZ = x * scale, z * scale
end

local function setFanDustDemand(vehicle, state, demand, burstStrength)
    local speedLimit = getFanSpeedLimit(vehicle)
    if demand <= 0 or speedLimit <= 0 then stopRadiatorFanDust(state); return end
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
    state.releaseAt = nil
    burstStrength = burstStrength or 0
    local density = 1 + (sanitizeNumber(config.INITIAL_DENSITY_MULTIPLIER, 2, 1, 10) - 1) * burstStrength
    state.speedScale = speedLimit * (1 + (sanitizeNumber(config.INITIAL_SPEED_MULTIPLIER, 2, 1, 10) - 1) * burstStrength)
    -- Keep a continuous cloud even for a lightly clogged radiator. Changing
    -- removed mass makes its new puffs transparent rather than sparse.
    state.emissionRate = config.SPAWN_RATE
    state.opacity = math.clamp(config.COLOR[4] * demand * density, 0, 1)
    state.emitting = true
end

function M.receiveRadiatorFanDust(vehicle, status, remaining, demand, elapsed)
    if ADS_Utils.isHeadlessServer() then return end
    if not vehicle.isClient then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.radiatorFanDust
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
    remaining = sanitizeNumber(remaining, 0, 0, ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DURATION)
    demand = sanitizeNumber(demand, 0, 0, 1)
    if status ~= "ACTIVE" or remaining <= 0 or demand <= 0 or not config.ENABLED
        or vehicle:getIsADSExcluded() or not vehicle:getIsMotorStarted() or getFanSpeedLimit(vehicle) <= 0 then
        if state ~= nil then
            state.demandPerFlow = 0
            stopRadiatorFanDust(state)
        end
        return
    end
    if state == nil then
        local _, _, placements = ADS_VehicleProfile.getRadiatorFanDustEmitters(vehicle)
        if placements == nil or #placements == 0 then return end
        state = ADS_ExhaustPuffs.createPuffLayer(config, "Fan dust")
        state.outlets = {}
        state.lifespan = sanitizeNumber(config.LIFESPAN, 1200, 1)
        for _, placement in ipairs(placements) do
            local outlet = ADS_ExhaustPuffs.createPuffOutlet(vehicle, placement.node, placement.offset, placement.direction)
            outlet.width, outlet.height = placement.scale[1], placement.scale[2]
            -- Side radiators already blow clear of the body. Only front/rear
            -- outlets need to split around the hood as travel speed increases.
            outlet.deflectAtSpeed = math.abs(placement.direction[3]) > math.abs(placement.direction[1])
            local width = tonumber(vehicle.size ~= nil and vehicle.size.width) or config.AUTO.DEFAULT_WIDTH
            outlet.sideClearance = math.max(width * config.SIDE_DEFLECTION_WIDTH_RATIO - outlet.width * 0.5, 0)
            state.outlets[#state.outlets + 1] = outlet
            ADS_ExhaustPuffs.readOutlet(outlet, 1, vehicle, config)
        end
        spec.radiatorFanDust = state
    end
    local now = getFanPresentationTime()
    state.expiresAt = now + remaining
    state.demandPerFlow = nil
    local burstStrength = 0
    if elapsed ~= nil then
        elapsed = sanitizeNumber(elapsed, 0, 0)
        state.startedAt, state.duration = now - elapsed, elapsed + remaining
        local _, flow, strength = getFanBlowoutProgress(elapsed, state.duration)
        state.demandPerFlow = flow > 0 and demand / flow or 0
        burstStrength = strength
    end
    updateFanDustWind(state)
    setFanDustDemand(vehicle, state, demand, burstStrength)
    if vehicle.raiseActive ~= nil then vehicle:raiseActive() end
end

-- Control and weather reads retain the specialization's periodic cycle. The
-- renderer below only advances already resolved sources and independent puffs.
function M.updateRadiatorFanDust(vehicle)
    if ADS_Utils.isHeadlessServer() then return end
    local state = vehicle.spec_AdvancedDamageSystem.radiatorFanDust
    if state == nil then return end
    local now = getFanPresentationTime()
    if not ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST.ENABLED
        or not vehicle:getIsMotorStarted() or now >= state.expiresAt or getFanSpeedLimit(vehicle) <= 0 then
        stopRadiatorFanDust(state)
    elseif state.demandPerFlow ~= nil and state.demandPerFlow > 0 then
        local _, flow, burstStrength = getFanBlowoutProgress(now - state.startedAt, state.duration)
        setFanDustDemand(vehicle, state, math.min(flow * state.demandPerFlow, 1), burstStrength)
    end
    updateFanDustWind(state)
    if vehicle.raiseActive ~= nil then vehicle:raiseActive() end
end

local function emitFanDustPuff(state, outlet, dt, birthSeconds, ax, ay, az, bx, by, bz, dx, dy, dz, vx, vy, vz)
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
    local puffs = ADS_ExhaustPuffs
    local sizeScale = state.sizeScale or 1
    local random = puffs.randomUnit
    local fraction = birthSeconds * 1000 / dt
    local energy = 1 + (random(state) * 2 - 1) * config.JET_SPEED_VARIATION
    local speed = config.EXIT_SPEED_MPS * state.speedScale * energy
    local windX, windZ = state.windX or 0, state.windZ or 0
    local airflow = math.sqrt((vx - windX)^2 + vy^2 + (vz - windZ)^2)
    local drag = 1 + airflow * config.AIRFLOW_DRAG_GAIN
    local hold = config.JET_HOLD_SECONDS / drag
    local motionTau = config.MOTION_DECAY_SECONDS / drag
    local jetX, jetY, jetZ = puffs.getLaunchDirection(state, dx, dy, dz, config)
    -- Spread births over the outlet face. These offsets belong to each puff;
    -- the source transform is never reused to move an already emitted cloud.
    local ux, uy, uz = -dz, 0, dx
    if math.abs(dy) > 0.9 then ux, uy, uz = 0, dz, -dy end
    local length = math.sqrt(ux * ux + uy * uy + uz * uz)
    ux, uy, uz = ux / length, uy / length, uz / length
    local tx, ty, tz = dy * uz - dz * uy, dz * ux - dx * uz, dx * uy - dy * ux
    local angle, radius = random(state) * math.pi * 2, math.sqrt(random(state)) * 0.5
    local u, v = math.cos(angle) * radius * outlet.width, math.sin(angle) * radius * outlet.height
    if outlet.deflectAtSpeed then
        local travelKph = math.sqrt(vx * vx + vz * vz) * 3.6
        local blend = math.clamp((travelKph - config.SIDE_DEFLECTION_START_KPH)
            / math.max(config.SIDE_DEFLECTION_FULL_KPH - config.SIDE_DEFLECTION_START_KPH, 0.001), 0, 1)
        blend = blend * blend * (3 - 2 * blend)
        if blend > 0 then
            -- Keep both jets on their own side of the grille. Capture the
            -- adjustment at birth; old dust still follows its world trajectory.
            local side = u >= 0 and 1 or -1
            local turn = blend * config.SIDE_DEFLECTION_ANGLE_DEGREES * math.pi / 180
            local forward, sideways = math.cos(turn), math.sin(turn) * side
            jetX, jetY, jetZ = jetX * forward + ux * sideways,
                jetY * forward + uy * sideways, jetZ * forward + uz * sideways
            local jetLength = math.sqrt(jetX * jetX + jetY * jetY + jetZ * jetZ)
            jetX, jetY, jetZ = jetX / jetLength, jetY / jetLength, jetZ / jetLength
            speed = speed + blend * config.SIDE_DEFLECTION_EXTRA_SPEED_MPS
            u = u + side * blend * outlet.sideClearance
        end
    end
    local puff = {
        bornMs = state.clockMs - dt + birthSeconds * 1000,
        lifespanMs = state.lifespan / (1 + math.min(airflow * config.AIRFLOW_FADE_GAIN, 1)),
        originX = ax + (bx - ax) * fraction + ux * u + tx * v,
        originY = ay + (by - ay) * fraction + uy * u + ty * v,
        originZ = az + (bz - az) * fraction + uz * u + tz * v,
        jetX = jetX * speed, jetY = jetY * speed, jetZ = jetZ * speed,
        jetHoldSeconds = hold, jetTau = config.JET_DECAY_SECONDS / drag,
        motionX = vx, motionY = vy, motionZ = vz, motionTau = motionTau,
        driftX = windX, driftZ = windZ, driftTau = config.WIND_RESPONSE_SECONDS / drag,
        riseSpeed = config.SETTLING_SPEED_MPS, riseTau = config.WIND_RESPONSE_SECONDS,
        curlStartSeconds = hold, curlRampSeconds = config.CURL_RAMP_SECONDS,
        curlRadius = sizeScale * (config.CURL_RADIUS_M + math.min(airflow, 20) * config.AIRFLOW_CURL_GAIN),
        curlOmega = math.pi * 2 * config.CURL_FREQUENCY_HZ * (0.8 + random(state) * 0.4),
        curlPhase = random(state) * math.pi * 2, curlVerticalPhase = random(state) * math.pi * 2,
        curlVerticalShare = 0.25,
        startSize = sizeScale * config.START_SIZE_M * (0.85 + random(state) * 0.30),
        growth = sizeScale * config.GROWTH_MPS * (1 + math.min(airflow * config.AIRFLOW_GROWTH_GAIN, 1.2)),
        opacity = state.opacity, fadeInMs = config.FADE_IN_MS, fadeStart = config.FADE_OUT_SHARE,
        red = config.COLOR[1], green = config.COLOR[2], blue = config.COLOR[3]
    }
    return puffs.emitPuff(state, puff)
end

-- A birth direction across the air jet (ax, ay, az, unit): a random direction
-- perpendicular to it, plus a little rebound back toward the gun.
local function getSidewaysDustDirection(state, ax, ay, az)
    local settings = ADS_Config.HAND_TOOLS.AIR_GUN
    local ux, uy, uz = -az, 0, ax
    if math.abs(ay) > 0.9 then ux, uy, uz = 0, az, -ay end
    local length = math.sqrt(ux * ux + uy * uy + uz * uz)
    ux, uy, uz = ux / length, uy / length, uz / length
    local tx, ty, tz = ay * uz - az * uy, az * ux - ax * uz, ax * uy - ay * ux
    local angle = ADS_ExhaustPuffs.randomUnit(state) * math.pi * 2
    local side, back = settings.BLOW_OUT_DUST_SIDE or 1, settings.BLOW_OUT_DUST_BACK or 0
    local c, s = math.cos(angle) * side, math.sin(angle) * side
    local dx, dy, dz = ux * c + tx * s - ax * back, uy * c + ty * s - ay * back, uz * c + tz * s - az * back
    length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.000001 then return -ax, -ay, -az end
    return dx / length, dy / length, dz / length
end

--- Advance the hand blower's world-space dust. A missing hit lets existing puffs fade.
--- airflow (optional, radiator / air intake blow-out): {x, y, z} unit direction of the air
--- jet; puffs then leave the hit point sideways across it instead of along the normal.
function M.updateAirFilterDustPresentation(state, dt, demand, x, y, z, nx, ny, nz, airflow)
    if ADS_Utils.isHeadlessServer() then return nil end
    local puffs = ADS_ExhaustPuffs
    if puffs == nil then return nil end
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
    local settings = ADS_Config.HAND_TOOLS.AIR_GUN
    if state == nil then
        if demand == nil then return nil end
        state = puffs.createPuffLayer(config, airflow ~= nil and "Blow-out dust" or "Air filter dust")
        state.sizeScale = airflow ~= nil and settings.BLOW_OUT_DUST_SCALE or settings.FILTER_DUST_SCALE
        state.speedScale = math.sqrt(state.sizeScale)
        state.lifespan = config.LIFESPAN * state.speedScale
        state.outlet = {width = 0, height = 0, remainder = 0}
    end
    if state.failed then return demand ~= nil and state or nil end
    puffs.updatePuffLayer(state, dt)
    local outlet = state.outlet
    if demand ~= nil and dt > 0 and dt <= config.MAX_EMISSION_GAP_MS then
        nx, ny, nz = nx or 0, ny or 0, nz or 0
        local length = math.sqrt(nx * nx + ny * ny + nz * nz)
        if length > 0.000001 then
            nx, ny, nz = nx / length, ny / length, nz / length
        else
            nx, ny, nz = 0, 1, 0
        end
        local offset = settings.FILTER_DUST_SURFACE_OFFSET
        x, y, z = x + nx * offset, y + ny * offset, z + nz * offset
        state.opacity = config.COLOR[4] * (0.35 + 0.65 * math.clamp(demand, 0, 1))
        local rate = config.SPAWN_RATE * state.sizeScale
        local remainder = outlet.remainder
        local total = remainder + rate * dt / 1000
        local births = math.floor(total)
        outlet.remainder = total - births
        for i = 1, math.min(births, config.MAX_BIRTHS_PER_FRAME) do
            local birthSeconds = (i - remainder) / rate
            local dx, dy, dz = nx, ny, nz
            if airflow ~= nil then dx, dy, dz = getSidewaysDustDirection(state, airflow[1], airflow[2], airflow[3]) end
            if not emitFanDustPuff(state, outlet, dt, birthSeconds, x, y, z, x, y, z,
                dx, dy, dz, 0, 0, 0) then break end
        end
    else
        outlet.remainder = 0
    end
    if state.failed then
        -- Wait for the next spray before retrying a failed renderer load.
        puffs.releasePuffLayer(state)
    elseif demand == nil and #state.active == 0 then
        puffs.releasePuffLayer(state)
        return nil
    end
    return state
end

function M.updateRadiatorFanDustPresentation(vehicle, dt)
    if ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec ~= nil and spec.radiatorFanDust or nil
    if state == nil or dt <= 0 then return end
    if vehicle:getIsADSExcluded() then M.releaseRadiatorFanDust(vehicle); return end
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST
    local now = getFanPresentationTime()
    if not config.ENABLED or not vehicle:getIsMotorStarted() or now >= state.expiresAt then stopRadiatorFanDust(state) end
    -- Like exhaust, independent world positions and births inside a moving
    -- frame require render frequency. Controls, placement scans and wind do not.
    ADS_ExhaustPuffs.updatePuffLayer(state, dt)
    local budget = config.MAX_BIRTHS_PER_FRAME
    if state.emitting and not state.failed then
        for _, outlet in ipairs(state.outlets) do
            if state.failed or budget <= 0 then break end
            if entityExists(outlet.node) then
                local ax, ay, az, bx, by, bz, dx, dy, dz, vx, vy, vz, distance =
                    ADS_ExhaustPuffs.readOutlet(outlet, dt, vehicle, config)
                if dt > config.MAX_EMISSION_GAP_MS or distance > config.MAX_SOURCE_STEP_M then
                    outlet.remainder = 0
                else
                    local rate = state.emissionRate / #state.outlets
                    local remainder = outlet.remainder
                    local total = remainder + rate * dt / 1000
                    local births = math.floor(total)
                    outlet.remainder = total - births
                    local count = math.min(births, budget)
                    for i = 1, count do
                        local birthSeconds = (math.ceil(i * births / count) - remainder) / rate
                        budget = budget - 1
                        if not emitFanDustPuff(state, outlet, dt, birthSeconds,
                            ax, ay, az, bx, by, bz, dx, dy, dz, vx, vy, vz) then break end
                    end
                end
            end
        end
    end
    if state.failed then
        reportFanDustFailure(vehicle, "unable to initialize independent dust renderer")
        M.releaseRadiatorFanDust(vehicle)
    elseif not state.emitting and #state.active == 0 then
        M.releaseRadiatorFanDust(vehicle)
    elseif vehicle.raiseActive ~= nil then
        if #state.active > 0 then spec.radiatorFanDustError = nil end
        vehicle:raiseActive()
    end
end

-- ----------------------------------------------------------
--                     MANUAL BLOWOUT
-- ----------------------------------------------------------

function M.cleanRadiatorAndAirIntake(self, dt)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(self) then
        return
    end
    if isContractWorkLocked(self) then
        return
    end
    local C = ADS_Config.CONSUMABLES
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local prevRadiatorClogging = tonumber(spec.radiatorClogging) or 0
    local prevAirIntakeClogging = tonumber(spec.airIntakeClogging) or 0
    local cleaningDelta = (C.CLEANING_SPEED / 1000) * dt

    spec.radiatorClogging = math.max(prevRadiatorClogging - cleaningDelta, 0)
    spec.airIntakeClogging = math.max(prevAirIntakeClogging - cleaningDelta, 0)

    if self.isServer then
        M.raiseDirty(self)
    end
end

-- ----------------------------------------------------------
--                     WORKER BLOWOUT
-- ----------------------------------------------------------

-- The hired worker (ADS_AIWorker self-service) does the same works at once:
-- the radiator and intakes end as after a complete manual blow-out, the air
-- filter is taken out, blown and refitted, keeping its permanent clogging.

--- Removable part of the installed air filter's clogging (0 when the filter
--- is missing or does not apply).
function M.getRemovableAirFilterClogging(vehicle)
    local state = M.getConsumableState(vehicle, "airFilter")
    if state == nil or state.installed == false or not M.isConsumableApplicable(vehicle, "airFilter") then
        return 0
    end
    M.normalizeAirFilterState(state)
    return math.max(state.clogging - state.permanentClogging, 0)
end

--- Server: blows out the removable clogging of the installed air filter.
--- Returns the removed clogging.
function M.blowOutInstalledAirFilter(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isServer then return 0 end
    local removed = M.getRemovableAirFilterClogging(vehicle)
    if removed <= 0 then return 0 end
    local state = spec.consumables.airFilter
    state.clogging = state.permanentClogging
    updateEngineAirSupplyLevel(spec)
    M.raiseDirty(vehicle)
    return removed
end

--- Server: blows the radiator and the exterior air intakes clean. Returns
--- the larger removed clogging of both.
function M.blowOutRadiatorAndAirIntake(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isServer
        or not AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut") then
        return 0
    end
    local removed = math.max(sanitizeNumber(spec.radiatorClogging, 0, 0, 1),
        sanitizeNumber(spec.airIntakeClogging, 0, 0, 1))
    if removed <= 0 then return 0 end
    spec.radiatorClogging = 0
    spec.airIntakeClogging = 0
    updateEngineAirSupplyLevel(spec)
    M.raiseDirty(vehicle)
    return removed
end

-- ==========================================================
--                    LUBRICATION POINTS
-- ==========================================================

local function getLubricationDtMultiplier(dt, stepInterval)
    local maintenanceInterval = stepInterval or ADS_Config.getConsumablesWearIntervalHours()
    return math.max(tonumber(dt) or 0, 0) / (maintenanceInterval * 60 * 60 * 1000)
end

local function getIsWetWeather(options)
    local weather = ADS_Main ~= nil and ADS_Main.currentWeather or nil
    if options ~= nil and (options.weather ~= nil or options.inactive == true or options.parkedMonths ~= nil) then
        weather = options.weather
    end
    if WeatherType == nil then
        return false
    end
    local isHail = (WeatherType.HAIL ~= nil and weather == WeatherType.HAIL)
        or (WeatherType.HALL ~= nil and weather == WeatherType.HALL)
    return weather == WeatherType.RAIN or weather == WeatherType.SNOW or isHail
end

local function getIsVehicleUnderRoof(vehicle, spec, options)
    if options ~= nil and (options.inactive == true or options.parkedMonths ~= nil) then
        return options.isUnderRoof == true
    end
    if spec ~= nil and spec.isUnderRoof ~= nil then
        return spec.isUnderRoof == true
    end
    if vehicle.isUnderRoof ~= nil then
        return vehicle:isUnderRoof() == true
    end
    return false
end

-- Share of the mode multiplier that falls on each load channel of the grease
-- (CONSUMABLES.GREASE_TYPES): load (pins, kingpins, links under weight and
-- shock), speed (bearings turning fast and hot); the rest of the
-- mode (parked, idling, road) is the same for every grease.
local NO_GREASE_CHANNELS = {load = 0, speed = 0}

local PARKED_GREASE_CHANNELS = {parked = true}

-- Engine-off rates are fractions per calendar month. Only the open points
-- (hitch, loader, work unit) collect rain while stationary.
local function getParkedPointMultipliers(isUnderRoof, isRaining)
    local config = ADS_Config.CONSUMABLES.PARKED_LUBRICATION
    local multiplier = isUnderRoof and config.UNDER_ROOF or config.OUTSIDE
    local envMultiplier = isRaining and config.RAIN_MULTIPLIER or 1.0
    local mode = isUnderRoof and "parked roof" or (isRaining and "parked rain" or "parked")
    return envMultiplier, multiplier, envMultiplier * multiplier, isUnderRoof, isRaining, false, mode, PARKED_GREASE_CHANNELS
end

-- Channel factors of the grease in a point: CONSUMABLES.GREASE_TYPES mixed
-- by the shares of the types.
function M.getGreaseTypeFactors(lubrication)
    local types = ADS_Config.CONSUMABLES ~= nil and ADS_Config.CONSUMABLES.GREASE_TYPES or {}
    -- State creation, service and loading already normalize the mixture.
    -- Keep accepting partial shares from legacy states and external callers.
    local shares = lubrication.greaseShares
    if not (type(shares) == "table" and type(shares.LIZARD) == "number"
        and type(shares.ORIGINAL) == "number" and type(shares.PREMIUM) == "number"
        and shares.LIZARD >= 0 and shares.ORIGINAL >= 0 and shares.PREMIUM >= 0
        and math.abs(shares.LIZARD + shares.ORIGINAL + shares.PREMIUM - 1) < 1e-7) then
        shares = normalizeGreaseShares(shares, lubrication.tier)
    end
    local loadFactor, speedFactor, waterFactor = 0, 0, 0
    for _, greaseType in ipairs(M.GREASE_TYPES) do
        local factors = types[greaseType] or {}
        local share = shares[greaseType]
        loadFactor = loadFactor + share * math.max(tonumber(factors.LOAD) or 1, 0)
        speedFactor = speedFactor + share * math.max(tonumber(factors.SPEED) or 1, 0)
        waterFactor = waterFactor + share * math.max(tonumber(factors.WATER) or 1, 0)
    end
    return loadFactor, speedFactor, waterFactor, shares
end

local function formatGreaseShares(shares)
    local parts = {}
    for _, greaseType in ipairs(M.GREASE_TYPES) do
        if shares[greaseType] >= 0.005 then
            table.insert(parts, string.format("%s %.0f%%", string.sub(greaseType, 1, 1), shares[greaseType] * 100))
        end
    end
    return table.concat(parts, " ")
end

-- Both lubricants use the same elapsed time, player multiplier and diagnostics.
-- Material-specific rates are resolved before applying the level change.
local function applyLubricationLoss(lubrication, baseRate, envMultiplier, activeMultiplier, isUnderRoof, isWet,
        isActive, dtMultiplier, dbg, parked, options, minWashout, waterFactor)
    local rate = math.max(tonumber(baseRate) or 0, 0)
    local mult = math.max(envMultiplier * activeMultiplier, 0.0)
    local elapsed = dtMultiplier
    if parked then
        rate = 1.0
        elapsed = math.max(options ~= nil and tonumber(options.parkedMonths) or 0, 0)
    else
        mult = mult * sanitizeNumber(ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED, 1.0, 0.0)
    end
    local lossPerStepUnit = rate * mult
    if isWet and minWashout then
        -- Rain can also wash exposed, stationary joints on a running machine.
        -- Apply only the greater of passive and in-motion washout.
        local dry = rate * activeMultiplier * ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED
        lossPerStepUnit = math.max(lossPerStepUnit, dry + minWashout * waterFactor
            * ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED)
    end
    local levelToReduce = lossPerStepUnit * elapsed
    lubrication.level = math.max(
        sanitizeNumber(lubrication.level, M.DEFAULTS.LEVEL, 0.0, 1.0) - levelToReduce,
        0.0
    )

    dbg.baseRate = rate
    dbg.envMultiplier = envMultiplier
    dbg.activeMultiplier = activeMultiplier
    dbg.totalMultiplier = mult
    dbg.isUnderRoof = isUnderRoof
    dbg.isWet = isWet
    dbg.isActive = isActive
    dbg.levelToReduce = levelToReduce
    dbg.levelToReducePerInterval = not parked and lossPerStepUnit or 0
    dbg.levelToReducePerGameMonth = parked and lossPerStepUnit or nil
    dbg.level = lubrication.level
end

-- The grease type scales the load and speed parts of the mode and the rain
-- part of the weather multiplier.
local function applyLubricationReduction(spec, consumableKey, baseRate, envMultiplier, activeMultiplier, isUnderRoof, isWet, isActive, dtMultiplier, dbg, channels, options)
    local lubrication = spec.consumables[consumableKey]
    local loadFactor, speedFactor, waterFactor, shares = M.getGreaseTypeFactors(lubrication)
    channels = channels or NO_GREASE_CHANNELS
    local loadPart = math.max(tonumber(channels.load) or 0, 0)
    local speedPart = math.max(tonumber(channels.speed) or 0, 0)
    activeMultiplier = math.max((tonumber(activeMultiplier) or 1.0) - loadPart - speedPart, 0)
        + loadPart * loadFactor + speedPart * speedFactor
    if isWet then
        envMultiplier = 1 + (envMultiplier - 1) * waterFactor
    end
    -- A parked fleet normally repeats the same mode and mixture every tick.
    if dbg.lastMode ~= dbg.mode or dbg.lastLizard ~= shares.LIZARD or dbg.lastOriginal ~= shares.ORIGINAL
        or dbg.lastPremium ~= shares.PREMIUM or dbg.formattedMode == nil then
        dbg.lastMode = dbg.mode
        dbg.lastLizard, dbg.lastOriginal, dbg.lastPremium = shares.LIZARD, shares.ORIGINAL, shares.PREMIUM
        dbg.formattedMode = string.format("%s | %s", tostring(dbg.mode or "-"), formatGreaseShares(shares))
    end
    dbg.mode = dbg.formattedMode
    applyLubricationLoss(lubrication, baseRate, envMultiplier, activeMultiplier, isUnderRoof, isWet,
        isActive, dtMultiplier, dbg, channels.parked, options, channels.minWashout, waterFactor)
end

-- The vehicle and its directly attached implements (a harvester head on an
-- excavator, a header on a harvester).
local function getVehicleAndImplements(vehicle)
    local objects = {vehicle}
    local attached = vehicle.getAttachedImplements ~= nil and vehicle:getAttachedImplements() or nil
    for _, implementData in pairs(attached or {}) do
        if implementData ~= nil and implementData.object ~= nil then
            table.insert(objects, implementData.object)
        end
    end
    return objects
end

-- Whether the work unit runs, and whether a wood harvester head holds a tree.
local function getWorkUnitRunState(vehicle)
    local isTurnedOn, hasTree = false, false
    for _, object in ipairs(getVehicleAndImplements(vehicle)) do
        if object.getIsTurnedOn ~= nil and object:getIsTurnedOn() == true then
            isTurnedOn = true
        end
        local woodHarvester = object.spec_woodHarvester
        if woodHarvester ~= nil and (woodHarvester.hasAttachedSplitShape == true
            or woodHarvester.attachedSplitShape ~= nil
            or woodHarvester.curSplitShape ~= nil) then
            hasTree = true
        end
    end
    return isTurnedOn, hasTree
end

-- Work-unit grease: the unit switched off, running without work, or working
-- with the engine load as the crop flow; rain while working washes it out
-- (CONSUMABLES.WORK_UNIT_LUBRICATION).
local function calculateWorkUnitLubricationMultipliers(vehicle, spec, options)
    local C = ADS_Config.CONSUMABLES
    local modes = C.WORK_UNIT_LUBRICATION or {}
    local function setting(name, default)
        return math.max(tonumber(modes[name]) or default, 0)
    end

    local isUnderRoof = getIsVehicleUnderRoof(vehicle, spec, options)
    local isRaining = not isUnderRoof and getIsWetWeather(options)
    local isMotorStarted = not (options ~= nil and options.inactive == true)
        and vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true

    if not isMotorStarted then
        return getParkedPointMultipliers(isUnderRoof, isRaining)
    end

    local isTurnedOn, hasTree = getWorkUnitRunState(vehicle)
    local harvestState = spec.harvestState
    -- The unloading drive consumes the shared grease independently of the
    -- main harvesting switch; an empty enabled auger uses the running rate.
    if harvestState ~= nil then
        isTurnedOn = isTurnedOn or harvestState.isDriveActive == true or harvestState.isUnloadingActive == true
            or harvestState.isModuleFormingActive == true
    end
    local isWorking = false
    if spec.isHarvesting == true or hasTree or (harvestState ~= nil and harvestState.isUnloading == true) then
        isWorking = true
    elseif isTurnedOn and not (spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.harvestProfile)
        and not AdvancedDamageSystem.getVehicleCapability(vehicle, "hasHarvestProcessingSystem") then
        -- Mowers, balers, planters: driving on the field with the working
        -- part lowered (vehicles without lowering count as lowered).
        local speed = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
        local isOnField = vehicle.getIsOnField ~= nil and vehicle:getIsOnField() == true
        local isLowered = spec.isImplementLowered == true
            or (vehicle.getIsLowered ~= nil and vehicle:getIsLowered(true) == true)
        isWorking = speed > setting("MOVING_SPEED", 0.5) and isOnField and isLowered
    end

    local mode, modeMultiplier
    if isWorking then
        local lightLoad = setting("LIGHT_ENGINE_LOAD", 0.5)
        local heavyLoad = math.max(setting("HEAVY_ENGINE_LOAD", 0.9), lightLoad + 0.001)
        local engineLoad = sanitizeNumber(spec.dynamicMotorLoad, 0, 0, 1)
        local heaviness = math.clamp((engineLoad - lightLoad) / (heavyLoad - lightLoad), 0, 1)
        local light = setting("WORK_LIGHT", 1.2)
        mode = string.format("work, load %.0f%%", engineLoad * 100)
        modeMultiplier = light + (setting("WORK_HEAVY", 1.6) - light) * heaviness
    elseif isTurnedOn then
        mode, modeMultiplier = "running", setting("RUNNING", 0.8)
    else
        mode, modeMultiplier = "idle", setting("IDLE", 0.2)
    end

    local isWet = isWorking and isRaining
    local envMultiplier = isWet and setting("RAIN", 1.3) or 1.0
    local channels = (isWorking or isTurnedOn) and {load = 0, speed = modeMultiplier} or NO_GREASE_CHANNELS
    return envMultiplier, modeMultiplier, envMultiplier * modeMultiplier, isUnderRoof, isWet, isWorking, mode, channels
end

-- ==========================================================
--              SELF-PROPELLED HARVESTER GREASE
-- ==========================================================
-- Run on the ordinary consumables clock. These samples are intentionally
-- transient: loading a save with an extended pipe is not a folding stroke.
do
    local function pipeStroke(vehicle, sample, isSpout)
        local pipe = vehicle.spec_pipe
        if pipe == nil then return 0 end
        local stroke = 0
        local animation = pipe.animation and pipe.animation.name
        if animation and vehicle.getAnimationTime then
            local time = vehicle:getAnimationTime(animation)
            if time ~= nil then
                stroke = math.abs(time - (sample.pipeTime or time))
                sample.pipeTime = time
            end
        end
        -- Forage pipes can split yaw and elevation over the first two
        -- pivots (FR780). Ignore the outlet flap and telescopic sections.
        for i = 1, isSpout and 2 or 1 do
            local pivot = pipe.nodes and pipe.nodes[i]
            local angles = pivot and pivot.curRotation
            if angles then
                for axis = 1, 3 do
                    local angle = angles[axis]
                    if angle then
                        local slot = (i - 1) * 3 + axis
                        local delta = math.abs(angle - (sample[slot] or angle)) % (2 * math.pi)
                        stroke = math.max(stroke, math.min(delta, 2 * math.pi - delta) / math.pi)
                        sample[slot] = angle
                    end
                end
            end
        end
        return stroke
    end

    local function tipLoss(vehicle, profile, sample, cfg)
        if not vehicle.getAnimationTime or not profile.tipperAnimations then return 0 end
        local up, down = 0, 0
        sample.tips = sample.tips or {}
        for name in pairs(profile.tipperAnimations) do
            local time = vehicle:getAnimationTime(name)
            if time ~= nil then
                local delta = time - (sample.tips[name] or time)
                sample.tips[name] = time
                up, down = math.max(up, delta), math.max(down, -delta)
            end
        end
        local fill = 0
        local index = vehicle.spec_combine and vehicle.spec_combine.fillUnitIndex
        if up > 0 and index and vehicle.getFillUnitFillLevelPercentage then
            fill = sanitizeNumber(vehicle:getFillUnitFillLevelPercentage(index), 0, 0, 1)
        end
        return up * (cfg.TIP_UP + cfg.TIP_LOADED * fill) + down * cfg.TIP_DOWN
    end

    local function pointLoss(vehicle, profile, state, dbg, component, group, cfg, hours, moving, load, wet)
        local active, duration = state.isDriveActive, group.hours
        local travel = moving and (group.movement or 0) or 0
        local movementLoss = 0
        if component == "unloadingAuger" or (component == "unloadingConveyor" and not profile.isDirectDischarge) then
            active = state.isUnloadingActive or state.isUnloading
            load = state.isUnloading and 1 or 0
            duration = group.hopperHours or duration
            travel = 0
        elseif component == "hopperUnloadingMechanism" then
            local loss = tipLoss(vehicle, profile, dbg, cfg)
            return loss + (moving and hours * 0.5 / cfg.TIP_MOVING_HOURS or 0), loss > 0
        elseif component == "cottonModuleHandlingUnit" then
            active = state.isModuleFormingActive or state.isUnloadingActive
            -- Opening, platform travel and closing may be separate phases.
            -- Charge their actual duration once, even during compaction.
            if state.isCompacting or state.isUnloadingActive then load = 1 end
        end
        if (component == "unloadingAuger" or component == "forageDischargeUnit") and profile.hasCropPipe ~= false then
            local spout = component == "forageDischargeUnit"
            movementLoss = pipeStroke(vehicle, dbg, spout) * (spout and cfg.SPOUT_STROKE or cfg.PIPE_STROKE)
        end

        local reference = group.rotation + group.crop * cfg.REFERENCE_LOAD + group.movement
        if component == "unloadingAuger" or (group.hopperHours and not profile.isDirectDischarge) then reference = 1 end
        local mass = group.crop * load
        -- An exposed unit already pays the washout penalty in rain.
        if group.wet and not wet then
            mass = mass * (1 + cfg.WET_CROP * (state.groundWetness or 0))
        end
        local work = active and group.rotation + mass or 0
        local rate = (work + travel) / reference
        if component == "cottonModuleHandlingUnit" then rate = math.min(rate, cfg.MODULE_MAX_RATE) end
        return movementLoss + hours * 0.5 * rate / duration, active or movementLoss > 0
    end

    local function getHarvestGreaseLoad(vehicle, spec, state, cfg)
        local cutters = vehicle.spec_combine and vehicle.spec_combine.attachedCutters
        if cutters ~= nil and ADS_Headers ~= nil then
            -- Preserve Combine's mean for multiple cutters. A measured zero
            -- must not fall through to engine load during a gap in the row.
            local sum, count, hasPickup = 0, 0, false
            for cutter in pairs(cutters) do
                local flow = ADS_Headers.getPickupGreaseLoad(cutter)
                if flow ~= nil then
                    sum, hasPickup = sum + flow, true
                elseif vehicle.spec_combine.numAttachedCutters ~= 1 and cutter.getCutterLoad ~= nil then
                    sum = sum + cutter:getCutterLoad()
                end
                count = count + 1
            end
            if hasPickup then return math.clamp(sum / count, 0, 1) end
        end
        if (state.cropLoad or 0) > 0 then return state.cropLoad end
        return sanitizeNumber(spec.dynamicMotorLoad, cfg.REFERENCE_LOAD, 0, 1)
    end

    function M.updateHarvestLubrication(vehicle, dtMultiplier, options, stepInterval)
        local spec = vehicle.spec_AdvancedDamageSystem
        local profile = spec.adsVehicleCapabilities.harvestProfile
        local state = spec.harvestState
        local cfg = ADS_Config.CONSUMABLES.HARVEST_GREASE
        local roof = getIsVehicleUnderRoof(vehicle, spec, options)
        local rain = not roof and getIsWetWeather(options)
        local parked = (options and options.inactive) or not vehicle:getIsMotorStarted()
        local moving = not parked and vehicle.getLastSpeed ~= nil
            and math.abs(vehicle:getLastSpeed()) > ADS_Config.CONSUMABLES.WORK_UNIT_LUBRICATION.MOVING_SPEED
        local hours = dtMultiplier * (stepInterval or ADS_Config.getConsumablesWearIntervalHours())
        local load = 0
        if not parked and state.isProcessing then
            load = getHarvestGreaseLoad(vehicle, spec, state, cfg)
        end
        for _, key in ipairs(M.HARVEST_LUBRICATION_KEYS) do
            -- A profile update can arrive before the corresponding point state.
            local component = spec.consumables[key] and M.getHarvestLubricationComponent(vehicle, key)
            if component then
                local dbg = spec.debugData.lubricationPoints[key]
                local group = cfg.GROUPS[component]
                local wet = rain and group.open == true
                if parked then
                    dbg.pipeTime, dbg.tips = nil, nil
                    if dbg[1] or dbg[4] then
                        for i = 1, 6 do dbg[i] = nil end
                    end
                    local env, activity, _, _, _, _, mode, channels = getParkedPointMultipliers(roof, wet)
                    dbg.mode = mode
                    applyLubricationReduction(spec, key, 1, env, activity, roof, wet, false, dtMultiplier, dbg, channels, options)
                elseif hours > 0 then
                    local loss, active = pointLoss(vehicle, profile, state, dbg, component, group, cfg, hours, moving, load, wet)
                    -- Crop throughput loads both rolling and sliding contacts.
                    -- Calibrate to the recommended mixture, then let the shared
                    -- grease model charge the actual mixture in the fitting.
                    local share = cfg.LOAD_SHARE[group.tier]
                    local grease = ADS_Config.CONSUMABLES.GREASE_TYPES[group.tier]
                    local reference = share * grease.LOAD + (1 - share) * grease.SPEED
                    local rate = loss / hours * ADS_Config.MAINTENANCE.DEFAULT_INTERVAL / reference
                    dbg.mode = active and "working" or (moving and "transport" or "idle")
                    dbg.channels = dbg.channels or {load = share, speed = 1 - share,
                        minWashout = group.open and cfg.MIN_WASHOUT_PER_INTERVAL or nil}
                    applyLubricationReduction(spec, key, rate, wet and 1 + cfg.OPEN_RAIN or 1,
                        1, roof, wet, active, dtMultiplier, dbg, dbg.channels, options)
                end
            end
        end
    end
end

function M.updateWorkUnitLubrication(self, dtMultiplier, options, stepInterval)
    if M.hasSplitHarvestGrease(self) then return M.updateHarvestLubrication(self, dtMultiplier, options, stepInterval) end
    local spec = self.spec_AdvancedDamageSystem
    local C = ADS_Config.CONSUMABLES
    local dbg = spec.debugData.lubricationPoints.workUnit
    local envMultiplier, activeMultiplier, _, isUnderRoof, isWet, isActive, mode, channels =
        calculateWorkUnitLubricationMultipliers(self, spec, options)
    dbg.mode = mode

    applyLubricationReduction(
        spec,
        "workUnitLubrication",
        C.HARVEST_LUBRICATION_REDUCE_RATE,
        envMultiplier,
        activeMultiplier,
        isUnderRoof,
        isWet,
        isActive,
        dtMultiplier,
        dbg,
        channels,
        options
    )
end

-- Chassis grease: the operating mode (parked, idling, road, field) sets the
-- loss, rain while driving washes the grease out (CONSUMABLES.CHASSIS_LUBRICATION).
local function calculateChassisLubricationMultipliers(vehicle, spec, options)
    local C = ADS_Config.CONSUMABLES
    local modes = C.CHASSIS_LUBRICATION or {}
    local function setting(name, default)
        return math.max(tonumber(modes[name]) or default, 0)
    end

    local isUnderRoof = getIsVehicleUnderRoof(vehicle, spec, options)
    local isMotorStarted = not (options ~= nil and options.inactive == true)
        and vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
    local speed = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
    local isMoving = isMotorStarted and speed > setting("MOVING_SPEED", 0.5)
    local isOnField = isMoving and vehicle.getIsOnField ~= nil and vehicle:getIsOnField() == true

    if not isMotorStarted then
        return getParkedPointMultipliers(isUnderRoof, false)
    end

    local mode, modeMultiplier
    if not isMoving then
        mode = "idle"
        modeMultiplier = setting("IDLE", 0.2)
    elseif isOnField then
        mode = "field"
        modeMultiplier = setting("FIELD", 1.5)
    else
        mode = "road"
        modeMultiplier = setting("ROAD", 0.7)
    end

    local isWet = isMoving and not isUnderRoof and getIsWetWeather(options)
    local envMultiplier = 1.0
    if isWet then
        envMultiplier = isOnField and setting("RAIN_FIELD", 1.5) or setting("RAIN_ROAD", 1.2)
    end

    local channels = mode == "field" and {load = modeMultiplier, speed = 0} or NO_GREASE_CHANNELS
    return envMultiplier, modeMultiplier, envMultiplier * modeMultiplier, isUnderRoof, isWet, isMoving, mode, channels
end

function M.updateChassisLubrication(self, dtMultiplier, options)
    local spec = self.spec_AdvancedDamageSystem
    local C = ADS_Config.CONSUMABLES
    local dbg = spec.debugData.lubricationPoints.chassis
    local envMultiplier, activeMultiplier, _, isUnderRoof, isWet, isActive, mode, channels =
        calculateChassisLubricationMultipliers(self, spec, options)
    dbg.mode = mode

    applyLubricationReduction(
        spec,
        "chassisLubrication",
        C.CHASSIS_LUBRICATION_REDUCE_RATE,
        envMultiplier,
        activeMultiplier,
        isUnderRoof,
        isWet,
        isActive,
        dtMultiplier,
        dbg,
        channels,
        options
    )
end

-- Loader grease: loader work (the boom moved within WORK_HOLD_SECONDS) sets
-- the loss by the load on the boom; otherwise standing or driving; rain
-- washes the open pins out (CONSUMABLES.LOADER_LUBRICATION).
-- Components and factors read the same window; this getter never advances it.
local function isLoaderWorking(spec, isBoomMoving)
    local holdSeconds = math.max(tonumber(ADS_Config.CONSUMABLES.LOADER_LUBRICATION.WORK_HOLD_SECONDS) or 30, 0)
    return isBoomMoving or (tonumber(spec.loaderSinceBoomMovedSeconds) or math.huge) <= holdSeconds
end

function M.isLoaderEquipmentActive(vehicle)
    if vehicle == nil then return false end
    local implement = vehicle.spec_AdvancedDamageSystemImplement
    if implement ~= nil and implement.implementCapabilities ~= nil
        and implement.implementCapabilities.isTractorFrontLoader == true then
        local carrier = vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() or nil
        return not implement.isExcludedByPlayer and carrier ~= nil
            and carrier.getIsMotorStarted ~= nil and carrier:getIsMotorStarted() == true
            and isLoaderWorking(implement, false)
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or vehicle.getIsMotorStarted == nil or vehicle:getIsMotorStarted() ~= true then
        return false
    end
    return isLoaderWorking(spec, spec.isWorkEquipmentMoving == true)
end

local function calculateLoaderLubricationMultipliers(vehicle, spec, carrier, isBoomMoving, loadRatio, dtSeconds, options)
    local C = ADS_Config.CONSUMABLES
    local modes = C.LOADER_LUBRICATION or {}
    local function setting(name, default)
        return math.max(tonumber(modes[name]) or default, 0)
    end

    local isUnderRoof = getIsVehicleUnderRoof(vehicle, spec, options)
    local isWet = not isUnderRoof and getIsWetWeather(options)
    local isMotorStarted = not (options ~= nil and options.inactive == true)
        and carrier ~= nil and carrier.getIsMotorStarted ~= nil and carrier:getIsMotorStarted() == true

    local sinceBoomMoved = tonumber(spec.loaderSinceBoomMovedSeconds) or math.huge
    if isMotorStarted and isBoomMoving then
        sinceBoomMoved = 0
    else
        sinceBoomMoved = sinceBoomMoved + math.max(tonumber(dtSeconds) or 0, 0)
    end
    spec.loaderSinceBoomMovedSeconds = sinceBoomMoved

    if not isMotorStarted then
        local envMultiplier, modeMultiplier, totalMultiplier, isRoof, isParkedWet, isActive, mode, channels =
            getParkedPointMultipliers(isUnderRoof, isWet)
        return envMultiplier, modeMultiplier, totalMultiplier, isRoof, isParkedWet, isActive, mode, channels
    end

    local mode, modeMultiplier
    if isLoaderWorking(spec, isBoomMoving) then
        local lightRatio = setting("LIGHT_LOAD_RATIO", 0.10)
        local heavyRatio = math.max(setting("HEAVY_LOAD_RATIO", 0.35), lightRatio + 0.001)
        local heaviness = math.clamp((loadRatio - lightRatio) / (heavyRatio - lightRatio), 0, 1)
        local light = setting("WORK_LIGHT", 1.2)
        mode = "work"
        modeMultiplier = light + (setting("WORK_HEAVY", 1.8) - light) * heaviness
    else
        local speed = carrier.getLastSpeed ~= nil and math.abs(tonumber(carrier:getLastSpeed()) or 0) or 0
        if speed > setting("MOVING_SPEED", 0.5) then
            mode, modeMultiplier = "driving", setting("DRIVING", 0.4)
        else
            mode, modeMultiplier = "idle", setting("IDLE", 0.2)
        end
    end

    local envMultiplier = isWet and setting("RAIN", 1.3) or 1.0
    local channels = mode ~= "idle" and {load = modeMultiplier, speed = 0} or NO_GREASE_CHANNELS
    return envMultiplier, modeMultiplier, envMultiplier * modeMultiplier, isUnderRoof, isWet, mode == "work", mode, channels
end

local function updateLoaderPoint(vehicle, spec, carrier, key, dbg, isBoomMoving, loadRatio, dtMultiplier, options, stepInterval)
    local dtSeconds = math.max(tonumber(dtMultiplier) or 0, 0) * (stepInterval or ADS_Config.getConsumablesWearIntervalHours()) * 3600
    local envMultiplier, activeMultiplier, _, isUnderRoof, isWet, isActive, mode, channels =
        calculateLoaderLubricationMultipliers(vehicle, spec, carrier, isBoomMoving, loadRatio, dtSeconds, options)
    dbg.mode = string.format("%s, load %.0f%%", mode, loadRatio * 100)

    applyLubricationReduction(
        spec,
        key,
        ADS_Config.CONSUMABLES.LOADER_LUBRICATION_REDUCE_RATE,
        envMultiplier,
        activeMultiplier,
        isUnderRoof,
        isWet,
        isActive,
        dtMultiplier,
        dbg,
        channels,
        options
    )
end

function M.updateLoaderLubrication(self, dtMultiplier, options, stepInterval)
    local spec = self.spec_AdvancedDamageSystem
    local isBoomMoving = spec.isWorkEquipmentMoving == true
    local loadRatio = 0
    if (options == nil or options.inactive ~= true) and self.getIsMotorStarted ~= nil
        and self:getIsMotorStarted() == true and isLoaderWorking(spec, isBoomMoving) then
        local ownMass = self.getTotalMass ~= nil and self:getTotalMass(true) or 0
        if ownMass > 0 then
            loadRatio = ADS_VehicleState.getWorkEquipmentLoadMass(self) / ownMass
        end
    end
    updateLoaderPoint(self, spec, self, "loaderLubrication", spec.debugData.lubricationPoints.loader,
        isBoomMoving, loadRatio, dtMultiplier, options, stepInterval)
end

function M.updateFrontLoaderLubrication(vehicle, dt, options)
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    if not vehicle.isServer or spec.isExcludedByPlayer then return end

    local carrier = vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() or nil
    local isBoomMoving = spec.lastFrontLoaderMotionTime ~= nil
        and spec.lastFrontLoaderMotionTime ~= spec.lastGreaseMotionSample
    spec.lastGreaseMotionSample = spec.lastFrontLoaderMotionTime
    local loadRatio = 0
    if carrier ~= nil and carrier.getIsMotorStarted ~= nil and carrier:getIsMotorStarted()
        and not (options ~= nil and options.inactive == true) and isLoaderWorking(spec, isBoomMoving) then
        local ownMass = ADS_VehicleProfile.getOwnMassTons(vehicle)
        local machineMass = ADS_VehicleProfile.getOwnMassTons(carrier) + ownMass
        local payload = math.max(ADS_VehicleState.getHitchLoadMass(vehicle) - ownMass, 0)
        loadRatio = machineMass > 0 and payload / machineMass or 0
    end
    updateLoaderPoint(vehicle, spec, carrier, "implementJointLubrication", spec.debugData.lubricationPoints.implementJoint,
        isBoomMoving, loadRatio, getLubricationDtMultiplier(dt), options)
    M.markImplementDirty(vehicle)
end

-- Only the rear lift arms work the hitch grease. A drawbar load or an
-- implement on the front lift leaves the rear joints at rest.
function M.updateHitchLubrication(self, dtMultiplier, options)
    local spec = self.spec_AdvancedDamageSystem
    local dbg = spec.debugData.lubricationPoints.hitch
    local cfg = ADS_Config.CONSUMABLES.HITCH_LUBRICATION
    local roof = getIsVehicleUnderRoof(self, spec, options)
    local wet = not roof and getIsWetWeather(options)
    local env, rate, active, channels
    if (options and options.inactive) or not self:getIsMotorStarted() then
        local _, mode
        env, rate, _, _, _, active, mode, channels = getParkedPointMultipliers(roof, wet)
        dbg.mode = mode
    else
        dbg.mode = ADS_VehicleState.getRearHitchWorkMode(self)
        rate = dbg.mode == "lifting" and cfg.MOVING or dbg.mode == "lowered" and cfg.LOWERED
            or dbg.mode == "raised" and cfg.LIFTED or 0
        env, active = wet and cfg.RAIN or 1, rate > 0
        dbg.channels = dbg.channels or {}
        channels = dbg.channels
        channels.load = rate
    end
    applyLubricationReduction(spec, "hitchLubrication", ADS_Config.CONSUMABLES.HITCH_LUBRICATION_REDUCE_RATE,
        env, rate, roof, wet, active, dtMultiplier, dbg, channels, options)
end

-- One set of guarded shaft joints on the carrier. Rotation is counted once
-- even with two mowers, with their combined demand and steepest working angle.
function M.updatePtoLubrication(self, dtMultiplier, options, shaftLoad)
    local spec = self.spec_AdvancedDamageSystem
    local dbg = spec.debugData.lubricationPoints.pto
    local roof = getIsVehicleUnderRoof(self, spec, options)
    local rate, channels, active = 0, NO_GREASE_CHANNELS, false
    if (options and options.inactive) or not self:getIsMotorStarted() then
        local _, mode
        _, rate, _, _, _, _, mode, channels = getParkedPointMultipliers(roof, false)
        dbg.mode = mode
    elseif spec.isPtoShaftActive then
        local cfg = ADS_Config.CONSUMABLES.PTO_LUBRICATION
        local angles = ADS_Config.FACTORS.PTO_SHARP_ANGLE
        local angle = math.clamp(((spec.ptoShaftAngleDeg or 0) - angles.ANGLE_THRESHOLD_DEGREES)
            / math.max(angles.FULL_EFFECT_ANGLE_DEGREES - angles.ANGLE_THRESHOLD_DEGREES, 0.001), 0, 1)
        local load = math.clamp(shaftLoad or 0, 0, 1)
        rate = cfg.ROTATING + cfg.LOAD_BONUS * load + cfg.ANGLE_BONUS * angle
        dbg.channels = dbg.channels or {}
        channels = dbg.channels
        channels.speed = rate
        dbg.mode, active = "rotating", true
    else
        dbg.mode = "idle"
    end
    applyLubricationReduction(spec, "ptoLubrication", 1, 1, rate, roof, false, active,
        dtMultiplier, dbg, channels, options)
end

function M.updateLubricationPoints(self, dt, options, shaftLoad, stepInterval)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or (self.getIsADSExcluded ~= nil and self:getIsADSExcluded()) then
        return
    end

    if stepInterval == nil then ensureDebugData(spec) end
    local dtMultiplier = getLubricationDtMultiplier(dt, stepInterval)
    local mower = mowerService.getProfile(spec)
    if mower ~= nil and self.isServer then
        if self.isUnderService == nil or not self:isUnderService() then
            ensureImplementDebugData(spec)
            mowerService.updateGrease(self, spec, mower, dtMultiplier, options, true)
            mowerService.updateFasteners(self, spec, options, dtMultiplier)
            M.updateMowerDriveOil(self, dt, options)
        end
    elseif AdvancedDamageSystem.getVehicleCapability(self, "workUnitLubricationEnabled") then
        self:updateWorkUnitLubrication(dtMultiplier, options, stepInterval)
    end
    if AdvancedDamageSystem.getVehicleCapability(self, "frontAxleSteeringLubricationEnabled") then
        self:updateChassisLubrication(dtMultiplier, options)
    end
    if AdvancedDamageSystem.getVehicleCapability(self, "loaderEquipmentLubricationEnabled") then
        self:updateLoaderLubrication(dtMultiplier, options, stepInterval)
    end
    if AdvancedDamageSystem.getVehicleCapability(self, "hitchLubricationEnabled") then
        self:updateHitchLubrication(dtMultiplier, options)
    end
    if spec.consumables.ptoLubrication and AdvancedDamageSystem.getVehicleCapability(self, "ptoLubricationEnabled") then
        M.updatePtoLubrication(self, dtMultiplier, options, shaftLoad)
    end
end

local function getImplementTurnCurvatureRatio(operatingState)
    if operatingState == nil or operatingState.hasWorkContact ~= true then
        return 0
    end
    local turnConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
        and ADS_Config.FACTORS.IMPLEMENT_TURN_IN_SOIL or nil
    local safeCurv = math.max(tonumber(turnConfig ~= nil and turnConfig.SAFE_CURVATURE_DEG_PER_M) or 1.6, 0)
    local fullCurv = math.max(tonumber(turnConfig ~= nil and turnConfig.FULL_EFFECT_CURVATURE_DEG_PER_M) or 6.0, safeCurv + 0.1)
    local curv = math.max(tonumber(operatingState.turnCurvatureDegPerM) or 0, 0)
    return math.clamp((curv - safeCurv) / (fullCurv - safeCurv), 0, 1)
end

local function calculateImplementJointLubricationMultipliers(vehicle, spec, options)
    local C = ADS_Config.CONSUMABLES
    local modes = C.IMPLEMENT_JOINT_LUBRICATION or {}
    local function setting(name, default)
        return math.max(tonumber(modes[name]) or default, 0)
    end

    local isUnderRoof = getIsVehicleUnderRoof(vehicle, spec, options)
    local isRaining = not isUnderRoof and getIsWetWeather(options)
    local state = spec.operatingState or {}
    local mode = state.operatingMode or "STATIC"

    if (options ~= nil and options.inactive == true) or mode == "STATIC" then
        return getParkedPointMultipliers(isUnderRoof, isRaining)
    end

    if mode == "HYDRAULIC_MOTION" then
        local modeMultiplier = setting("MOVING", 3.5)
        local envMultiplier = isRaining and setting("RAIN_TRANSPORT", 1.25) or 1.0
        return envMultiplier, modeMultiplier, envMultiplier * modeMultiplier,
            isUnderRoof, isRaining, true, "hydraulic", {load = modeMultiplier, speed = 0}
    end

    if mode == "WORK_CONTACT" then
        local lightPower = setting("LIGHT_POWER_MULTIPLIER", 0.3)
        local heavyPower = math.max(setting("HEAVY_POWER_MULTIPLIER", 0.9), lightPower + 0.001)
        local powerMult = sanitizeNumber(state.powerMultiplier, 0, 0, 1)
        local heaviness = math.clamp((powerMult - lightPower) / (heavyPower - lightPower), 0, 1)
        local light = setting("WORK_LIGHT", 0.8)
        local baseWork = light + (setting("WORK_HEAVY", 1.3) - light) * heaviness
        local turnLoad = setting("TURN_LOAD_MAX", 0.4) * getImplementTurnCurvatureRatio(state)
        local modeMultiplier = baseWork + turnLoad
        if ADS_ImplementState.hasSeedRowUnits(spec.implementCapabilities) then
            modeMultiplier = modeMultiplier * setting("SEEDER_WORK_MULTIPLIER", 1.0)
        end

        local rainFloor = setting("RAIN_WETNESS_FLOOR", 0.7)
        local wetness = math.max(sanitizeNumber(state.groundWetness, 0, 0, 1), isRaining and rainFloor or 0)
        local isWet = wetness > 0.001
        local envMultiplier = isWet and (1 + setting("WET_WORK_BONUS", 0.45) * wetness) or 1.0
        local desc = string.format("work, load %.0f%%", powerMult * 100)
        return envMultiplier, modeMultiplier, envMultiplier * modeMultiplier,
            isUnderRoof, isWet, true, desc, {load = modeMultiplier, speed = 0}
    end

    local isField = state.isOnField == true
    local modeMultiplier = isField and setting("FIELD_TRANSPORT", 0.7) or setting("ROAD", 0.3)
    local channels = isField and {load = modeMultiplier, speed = 0} or NO_GREASE_CHANNELS
    local envMultiplier = isRaining and setting("RAIN_TRANSPORT", 1.25) or 1.0
    local desc = isField and "field transport" or "road"
    return envMultiplier, modeMultiplier, envMultiplier * modeMultiplier,
        isUnderRoof, isRaining, true, desc, channels
end

local function calculateImplementBearingLubricationMultipliers(vehicle, spec, options)
    local C = ADS_Config.CONSUMABLES
    local modes = C.IMPLEMENT_BEARING_LUBRICATION or {}
    local function setting(name, default)
        return math.max(tonumber(modes[name]) or default, 0)
    end

    local isUnderRoof = getIsVehicleUnderRoof(vehicle, spec, options)
    local isRaining = not isUnderRoof and getIsWetWeather(options)
    local state = spec.operatingState or {}
    local mode = state.operatingMode or "STATIC"

    if (options ~= nil and options.inactive == true) or mode == "STATIC" then
        return getParkedPointMultipliers(isUnderRoof, false)
    end

    if state.hasHardSurfaceContact == true then
        local modeMultiplier = setting("HARD_SURFACE", 2.5)
        local speedShare = math.clamp(setting("HARD_SURFACE_SPEED_SHARE", 0.5), 0, 1)
        local channels = {load = modeMultiplier * (1 - speedShare), speed = modeMultiplier * speedShare}
        local envMultiplier = isRaining and (1 + setting("WET_SOIL_BONUS", 0.50) * setting("RAIN_WETNESS_FLOOR", 0.7)) or 1.0
        return envMultiplier, modeMultiplier, envMultiplier * modeMultiplier,
            isUnderRoof, isRaining, true, "hard surface", channels
    end

    if mode == "WORK_CONTACT" then
        local lightRatio = setting("LIGHT_SPEED_RATIO", 0.5)
        local heavyRatio = math.max(setting("HEAVY_SPEED_RATIO", 1.25), lightRatio + 0.001)
        local speedRatio = tonumber(state.rawSpeedLimitKmh) ~= nil and tonumber(state.rawSpeedLimitKmh) > 0.1
            and sanitizeNumber(state.speedRatio, 0, 0)
            or sanitizeNumber(state.speedKmh, 0, 0) / 12.0
        local heaviness = math.clamp((speedRatio - lightRatio) / (heavyRatio - lightRatio), 0, 1)
        local light = setting("WORK_LIGHT", 0.8)
        local baseSpeed = light + (setting("WORK_HEAVY", 1.6) - light) * heaviness

        local caps = spec.implementCapabilities
        local profile = caps ~= nil and caps.tillageProfile or nil
        local profileMults = type(modes.PROFILE_MULTIPLIERS) == "table" and modes.PROFILE_MULTIPLIERS or {}
        local profileMult = profile ~= nil and math.max(tonumber(profileMults[profile]) or 1.0, 0) or 1.0
        if profile == "none" and caps.seeding ~= nil then
            profileMult = C.SEEDER_BEARING_LUBRICATION_MULTIPLIER
        elseif ADS_ImplementState.hasSeedRowUnits(caps) then
            profileMult = modes.SEEDER_PROFILE_MULTIPLIERS[profile] or profileMult
        end
        local speedPart = baseSpeed * profileMult
        local turnPart = setting("TURN_LOAD_MAX", 0.5) * getImplementTurnCurvatureRatio(state)
        local modeMultiplier = speedPart + turnPart

        local rainFloor = setting("RAIN_WETNESS_FLOOR", 0.7)
        local wetness = math.max(sanitizeNumber(state.groundWetness, 0, 0, 1), isRaining and rainFloor or 0)
        local isWet = wetness > 0.001
        local envMultiplier = isWet and (1 + setting("WET_SOIL_BONUS", 0.50) * wetness) or 1.0
        local desc = string.format("work %s, r%.2f", tostring(profile or "none"), speedRatio)
        return envMultiplier, modeMultiplier, envMultiplier * modeMultiplier,
            isUnderRoof, isWet, true, desc, {load = turnPart, speed = speedPart}
    end

    local modeMultiplier = setting("TRANSPORT", 0.05)
    return 1.0, modeMultiplier, modeMultiplier,
        isUnderRoof, false, false, mode == "HYDRAULIC_MOTION" and "hydraulic" or "transport", NO_GREASE_CHANNELS
end

-- ==========================================================
--                  CHAIN OIL AND HEADER LUBRICATION
-- ==========================================================

local function updateChainOil(vehicle, spec, dtMultiplier, options, underRoof, wet, header, load)
    local oil = ADS_Config.CONSUMABLES.IMPLEMENT_CHAIN_LUBRICATION
    local state = spec.operatingState
    local dbg = spec.debugData.lubricationPoints.implementChain
    local parked = (options and options.inactive) or (header == nil and state.operatingMode == "STATIC")
    local rate, rain, activity, active = 1, oil.RAIN_MULTIPLIER, 0, false
    if parked then
        activity = underRoof and oil.UNDER_ROOF or oil.OUTSIDE
        dbg.mode = underRoof and "parked roof" or (wet and "parked rain" or "parked")
    elseif header ~= nil then
        active = state.headerDriveActive
        rate = ADS_Config.MAINTENANCE.DEFAULT_INTERVAL * 0.5 / oil.HEADER_INTERVAL_HOURS
        if active then
            local rotation = oil.ROTATION
            if not header.chainDrive then
                rotation = rotation * (1 + oil.FEED_CHAIN_FLOW_SHARE * (load / oil.REFERENCE_LOAD - 1))
            end
            activity = rotation + oil.SPEED + oil.LOAD * load
        end
        local moving = state.isMoving == true
        if moving then activity = activity + oil.TRANSPORT end
        dbg.mode = active and "drive" or (moving and "transport" or "idle")
    else
        active = ADS_ImplementState.isMechanicalSeedMeterDriveActive(vehicle, state)
        rate, rain = oil.SEEDER_RATE, oil.SEEDER_RAIN_MULTIPLIER
        activity = active and state.speedRatio or 0
        dbg.mode = active and "drive" or "idle"
    end
    applyLubricationLoss(spec.consumables.implementChainLubrication, rate, wet and rain or 1, activity,
        underRoof, wet, active, dtMultiplier, dbg, parked, options)
end

-- Keep the grease-sensitive parts alongside the total. Base rotation, conveyor
-- overhead and travel consume the same amount regardless of the grease mixture.
function mowerService.getCuttingGreaseActivity(dbg, joint, drive, load, jointDemand, moving, extraRotation)
    local settings = ADS_Config.HEADER_SERVICE
    dbg.cuttingChannels = dbg.cuttingChannels or {}
    local channels = dbg.cuttingChannels
    channels.load = joint and jointDemand or 0
    channels.speed = not joint and drive and (settings.GREASE_SPEED + settings.GREASE_LOAD * load) or 0
    local rotation = joint and 0 or ((drive and settings.GREASE_ROTATION or 0) + extraRotation)
    local travel = moving and (joint and 0.12 or 0.025) or 0
    return rotation + channels.load + channels.speed + travel, channels
end

local function updateHeaderLubrication(vehicle, spec, profile, dtMultiplier, options)
    local settings = ADS_Config.HEADER_SERVICE
    local operating = spec.operatingState
    local drive, load, motion = operating.headerDriveActive, operating.headerHarvestLoad or 0, operating.headerHydraulicMotion or 0
    local underRoof = getIsVehicleUnderRoof(vehicle, spec, options)
    local wet = not underRoof and getIsWetWeather(options)
    local parked = options ~= nil and options.inactive == true
    if not parked and drive and profile.kind == "pickup" then
        load = ADS_Headers.getPickupGreaseLoad(vehicle) or load
    end
    local jointDemand = motion + (profile.flex and drive and (0.25 + 0.55 * load) or 0)
    local cfg = ADS_Config.CONSUMABLES
    local rate = ADS_Config.MAINTENANCE.DEFAULT_INTERVAL * 0.5 / settings.GREASE_INTERVAL_HOURS
    local dbgPoints = spec.debugData.lubricationPoints
    if isImplementLubricationPointApplicable(vehicle, "implementChainLubrication") then
        updateChainOil(vehicle, spec, dtMultiplier, options, underRoof, wet, profile, load)
    end
    for _, key in ipairs(standardGreaseKeys) do
        if isImplementLubricationPointApplicable(vehicle, key) then
            local dbg = dbgPoints[IMPLEMENT_LUBRICATION_DEBUG_KEYS[key]]
            local open = key ~= "implementBearingLubrication"
            local env, activity, active, mode, channels
            if parked then
                local _
                env, activity, _, _, _, active, mode, channels = getParkedPointMultipliers(underRoof, wet and open)
            else
                local joint = key == "implementJointLubrication"
                local moving = operating.isMoving == true
                active = (joint and (motion > 0 or (profile.flex and drive))) or (not joint and drive)
                activity, channels = mowerService.getCuttingGreaseActivity(dbg, joint, drive, load, jointDemand, moving, 0)
                env = wet and open and cfg.PARKED_LUBRICATION.RAIN_MULTIPLIER or 1
                mode = active and (joint and "hydraulic/flex" or "drive") or (moving and "transport" or "idle")
            end
            dbg.mode = mode
            applyLubricationReduction(spec, key, rate, env, activity, underRoof, wet and open, active,
                dtMultiplier, dbg, channels, options)
        end
    end
end

-- Mower joints follow the ground in motion. At a stop only drive vibration
-- and folding remain, even while the last crop sample is still valid.
function mowerService.updateGrease(vehicle, spec, profile, dtMultiplier, options, powered)
    local settings = ADS_Config.HEADER_SERVICE
    local wear = ADS_Config.MAINTENANCE.DEFAULT_INTERVAL * 0.5 / settings.GREASE_INTERVAL_HOURS
    local underRoof = getIsVehicleUnderRoof(vehicle, spec, options)
    local wet = not underRoof and getIsWetWeather(options)
    local parked = options ~= nil and options.inactive == true
    local drive, load, merger = false, 0, false
    if not parked then drive, load, merger = ADS_Mowers.getActivity(vehicle) end
    load = sanitizeNumber(load, 0, 0, 1)
    local state = spec.operatingState
    local folding = vehicle.spec_foldable
    local moving = state and state.isMoving == true
        or (powered and vehicle.getLastSpeed ~= nil and math.abs(vehicle:getLastSpeed()) > ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD)
    local foldMotion = not parked and ((state and state.hasHydraulicMotion == true)
        or (folding ~= nil and math.abs(tonumber(folding.foldMoveDirection) or 0) > 0.1))
    local jointActive = not parked and (drive or foldMotion)
    local cfg = ADS_Config.COMPONENTS.MOWER
    local jointDemand = foldMotion and cfg.JOINT_GREASE_FOLD or 0
    if drive then
        jointDemand = jointDemand + (moving and (cfg.JOINT_GREASE_MOVING + cfg.JOINT_GREASE_LOAD * load)
            or cfg.JOINT_GREASE_VIBRATION)
    end
    local bearingKey = powered and "workUnitLubrication" or "implementBearingLubrication"
    local dbg = spec.debugData.lubricationPoints
    for _, key in ipairs(powered and mowerService.poweredGreaseKeys or standardGreaseKeys) do
        if key == bearingKey or mowerService.getApplicable(spec, key) then
            local joint = key == "implementJointLubrication"
            local debugPoint = dbg[joint and "implementJoint" or (powered and "workUnit" or "implementBearing")]
            local exposure = wet and joint
            local env = exposure and ADS_Config.CONSUMABLES.PARKED_LUBRICATION.RAIN_MULTIPLIER or 1
            local active = joint and jointActive or (not joint and drive)
            local mode = active and "drive" or (moving and "transport" or "idle")
            local activity, channels
            if parked then
                local _
                env, activity, _, _, _, active, mode, channels = getParkedPointMultipliers(underRoof, exposure)
            else
                activity, channels = mowerService.getCuttingGreaseActivity(debugPoint, joint, drive, load,
                    jointDemand, moving, merger and 0.1 or 0)
            end
            debugPoint.mode = mode
            applyLubricationReduction(spec, key, wear, env, activity, underRoof, exposure, active,
                dtMultiplier, debugPoint, channels, options)
        end
    end
    if profile.hasChains == true then
        local oil = ADS_Config.CONSUMABLES.IMPLEMENT_CHAIN_LUBRICATION
        local chainActive = drive
        local rate = ADS_Config.MAINTENANCE.DEFAULT_INTERVAL * 0.5 / oil.HEADER_INTERVAL_HOURS
        local activity = chainActive and (oil.ROTATION + oil.SPEED + oil.LOAD * load) or 0
        local mode = chainActive and "drive" or "idle"
        if parked then
            rate, activity = 1, underRoof and oil.UNDER_ROOF or oil.OUTSIDE
            mode = underRoof and "parked roof" or (wet and "parked rain" or "parked")
        end
        local debugPoint = dbg.implementChain
        debugPoint.mode = mode
        applyLubricationLoss(spec.consumables.implementChainLubrication, rate, wet and oil.RAIN_MULTIPLIER or 1,
            activity, underRoof, wet, chainActive, dtMultiplier, debugPoint, parked, options)
    end
end

function M.updateImplementLubricationPoints(self, dt, options)
    local spec = self ~= nil and self.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or not self.isServer or spec.isExcludedByPlayer == true
        or (self.getIsADSExcluded ~= nil and self:getIsADSExcluded()) then
        return
    end

    ensureImplementConsumables(spec)
    ensureImplementDebugData(spec)
    local C = ADS_Config.CONSUMABLES
    local dtMultiplier = getLubricationDtMultiplier(dt)

    local mower = mowerService.getProfile(spec)
    if mower ~= nil then
        if self.isUnderService == nil or not self:isUnderService() then
            mowerService.updateGrease(self, spec, mower, dtMultiplier, options, false)
            M.markImplementDirty(self)
        end
        return
    end
    local header = getHeaderProfile(spec)
    if header ~= nil then
        updateHeaderLubrication(self, spec, header, dtMultiplier, options)
        M.markImplementDirty(self)
        return
    end

    if isImplementLubricationPointApplicable(self, "implementChainLubrication") then
        local underRoof = getIsVehicleUnderRoof(self, spec, options)
        updateChainOil(self, spec, dtMultiplier, options, underRoof, not underRoof and getIsWetWeather(options))
    end

    if isImplementLubricationPointApplicable(self, "implementJointLubrication") then
        local dbg = spec.debugData.lubricationPoints.implementJoint
        local envMultiplier, activeMultiplier, _, isUnderRoof, isWet, isActive, mode, channels =
            calculateImplementJointLubricationMultipliers(self, spec, options)
        dbg.mode = mode
        applyLubricationReduction(
            spec,
            "implementJointLubrication",
            C.IMPLEMENT_JOINT_LUBRICATION_REDUCE_RATE,
            envMultiplier,
            activeMultiplier,
            isUnderRoof,
            isWet,
            isActive,
            dtMultiplier,
            dbg,
            channels,
            options
        )
    end

    if isImplementLubricationPointApplicable(self, "implementBearingLubrication") then
        local dbg = spec.debugData.lubricationPoints.implementBearing
        local envMultiplier, activeMultiplier, _, isUnderRoof, isWet, isActive, mode, channels =
            calculateImplementBearingLubricationMultipliers(self, spec, options)
        dbg.mode = mode
        applyLubricationReduction(
            spec,
            "implementBearingLubrication",
            C.IMPLEMENT_BEARING_LUBRICATION_REDUCE_RATE,
            envMultiplier,
            activeMultiplier,
            isUnderRoof,
            isWet,
            isActive,
            dtMultiplier,
            dbg,
            channels,
            options
        )
    end

    M.markImplementDirty(self)
end

local function calculateImplementFastenersMultipliers(vehicle, spec, options)
    local C = ADS_Config.CONSUMABLES
    local cfg = C.IMPLEMENT_FASTENERS or {}
    local function setting(name, default)
        return math.max(tonumber(cfg[name]) or default, 0)
    end

    local state = spec.operatingState or {}
    local mode = state.operatingMode or "STATIC"
    if options ~= nil and options.inactive == true then return 1, 0, 0, false, "static" end

    local values = spec.factorFrame and spec.factorFrame.values
    local header = getHeaderProfile(spec)
    local mower = mowerService.getProfile(spec)
    if header ~= nil or mower ~= nil then
        local vibration = values ~= nil and sanitizeNumber(values.implementVibration, 0, 0, 1) or 0
        local drag = values ~= nil and sanitizeNumber(values.implementHardSurfaceDrag, 0, 0, 1) or 0
        local drive, load = state.headerDriveActive, state.headerHarvestLoad
        local moving = state.isMoving
        if mower ~= nil then
            drive, load = ADS_Mowers.getActivity(vehicle)
            if vehicle.spec_AdvancedDamageSystem ~= nil and vehicle.getLastSpeed ~= nil then
                moving = math.abs(vehicle:getLastSpeed()) > ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD
            end
        end
        local rotation = drive and (0.35 + sanitizeNumber(load, 0, 0, 1) * 0.85) or 0
        local transport = moving and setting("TRANSPORT_BASE", 0.05) or 0
        local activity = rotation + transport + vibration * setting("VIBRATION_BONUS", 1.20)
            + drag * setting("HARD_SURFACE_BONUS", 2.5)
        local current = spec.consumables[M.IMPLEMENT_FASTENERS_KEY].level
        local accel = current < setting("LOW_TIGHTNESS_THRESHOLD", 0.50) and setting("LOW_TIGHTNESS_MULTIPLIER", 1.35) or 1
        return accel, activity, accel * activity, activity > 0, drive and "drive" or mode
    elseif mode == "STATIC" then
        return 1, 0, 0, false, "static"
    end
    local activeMultiplier = 0.0
    local desc = "transport"
    if mode == "WORK_CONTACT" then
        local lightPower = setting("LIGHT_POWER_MULTIPLIER", 0.3)
        local heavyPower = math.max(setting("HEAVY_POWER_MULTIPLIER", 0.9), lightPower + 0.001)
        local powerMult = sanitizeNumber(state.powerMultiplier, 0, 0, 1)
        local heaviness = math.clamp((powerMult - lightPower) / (heavyPower - lightPower), 0, 1)
        local light = setting("WORK_LIGHT", 0.85)
        activeMultiplier = light + (setting("WORK_HEAVY", 1.30) - light) * heaviness
        activeMultiplier = activeMultiplier + setting("TURN_LOAD_MAX", 0.60) * getImplementTurnCurvatureRatio(state)

        if values ~= nil then
            activeMultiplier = activeMultiplier
                + setting("FROZEN_SOIL_BONUS", 0.50) * sanitizeNumber(values.implementFrozenSoil, 0, 0, 1)
                + setting("OVERSPEED_BONUS", 0.50) * sanitizeNumber(values.implementWorkOverspeed, 0, 0, 1)
        end
        desc = string.format("work, load %.0f%%", powerMult * 100)
    else
        local vib = values and sanitizeNumber(values.implementVibration, 0, 0, 1) or 0
        if state.isMoving == true or mode == "TRANSPORT" or vib > 0 then
            activeMultiplier = setting("TRANSPORT_BASE", 0.05) + setting("VIBRATION_BONUS", 1.20) * vib
            desc = string.format("transport, vib %.2f", vib)
        else
            return 1.0, 0.0, 0.0, false, "idle"
        end
    end

    -- Dragging on pavement normally reports TRANSPORT, or HYDRAULIC_MOTION during a lift.
    if state.hasHardSurfaceContact and values ~= nil then
        activeMultiplier = activeMultiplier
            + setting("HARD_SURFACE_BONUS", 2.50) * sanitizeNumber(values.implementHardSurfaceDrag, 0, 0, 1)
    end
    local fastenersState = spec.consumables[M.IMPLEMENT_FASTENERS_KEY]
    local currentLevel = sanitizeNumber(fastenersState ~= nil and fastenersState.level, M.DEFAULTS.LEVEL, 0.0, 1.0)
    local selfAccelThreshold = setting("LOW_TIGHTNESS_THRESHOLD", 0.50)
    local selfAccelMult = currentLevel < selfAccelThreshold and setting("LOW_TIGHTNESS_MULTIPLIER", 1.35) or 1.0
    return selfAccelMult, activeMultiplier, selfAccelMult * activeMultiplier, true, desc
end

function M.updateImplementFasteners(self, dt, options)
    local spec = self ~= nil and self.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or not self.isServer or spec.isExcludedByPlayer == true
        or (self.getIsADSExcluded ~= nil and self:getIsADSExcluded()) then
        return
    end
    if self.isUnderService ~= nil and self:isUnderService() then
        return
    end
    if not isImplementFastenersApplicable(self) then
        return
    end

    ensureImplementConsumables(spec)
    ensureImplementDebugData(spec)

    mowerService.updateFasteners(self, spec, options, getLubricationDtMultiplier(dt))
    M.markImplementDirty(self)
end

function mowerService.updateFasteners(self, spec, options, dtMultiplier)
    local C = ADS_Config.CONSUMABLES
    local fastenersState = spec.consumables[M.IMPLEMENT_FASTENERS_KEY]
    local dbg = spec.debugData.implementFasteners
    local envMultiplier, activeMultiplier, totalMultiplier, isActive, mode =
        calculateImplementFastenersMultipliers(self, spec, options)
    local baseRate = math.max(tonumber(C.IMPLEMENT_FASTENERS_REDUCE_RATE) or 0.50, 0)
    local lossPerInterval = baseRate * totalMultiplier
    local levelToReduce = lossPerInterval * dtMultiplier

    fastenersState.level = math.max(
        sanitizeNumber(fastenersState.level, M.DEFAULTS.LEVEL, 0.0, 1.0) - levelToReduce,
        0.0
    )

    dbg.mode = mode
    dbg.baseRate = baseRate
    dbg.envMultiplier = envMultiplier
    dbg.activeMultiplier = activeMultiplier
    dbg.totalMultiplier = totalMultiplier
    dbg.isUnderRoof = getIsVehicleUnderRoof(self, spec, options)
    dbg.isWet = false
    dbg.isActive = isActive
    dbg.levelToReduce = levelToReduce
    dbg.levelToReducePerInterval = lossPerInterval
    dbg.level = fastenersState.level
end

-- ==========================================================
--                         UPDATE
-- ==========================================================

do
    local function workingOilActivity(load)
        return 0.45 + 0.80 * sanitizeNumber(load, 0, 0, 1)
    end

    local function updateWorkingGearOil(vehicle, oil, profile, dt, wear, activity, settings)
        local tier = settings.GEAR_OIL_QUALITY_MULTIPLIERS[oil.tier] or 1
        oil.quality = math.max(oil.quality - wear * activity * tier / settings.GEAR_OIL_INTERVAL_HOURS, 0)
        local liters = getLeakEffectValue(vehicle, "IMPLEMENT_GEAR_OIL_LEAK_RATE") * dt * 0.001
        oil.level = math.max(oil.level - liters / profile.gearOilLiters, 0)
    end

    local function ageWorkingHydraulicOil(consumables, profile, wear, activity, settings)
        local oil = consumables.hydraulicOil
        local C = ADS_Config.CONSUMABLES
        local tiers = profile.hydraulicOilType == "utto" and C.HYDRAULIC_OIL_TIERS or C.HVLP_OIL_TIERS
        local tier = tiers[oil.tier] or tiers.ORIGINAL
        local filter = profile.hasHydraulicFilter and consumables.hydraulicOilFilter or nil
        local contamination = 0
        if filter ~= nil then
            local filterTier = C.HYDRAULIC_OIL_FILTER_TIERS[filter.tier] or C.HYDRAULIC_OIL_FILTER_TIERS.ORIGINAL
            local capture = filter.installed and M.getOilFilterCapture("hydraulicOilFilter", filter, filterTier) or 0
            contamination = (1 - capture) * settings.HYDRAULIC_OIL_FILTER_BYPASS_WEAR
            if filter.installed then
                filter.clogging = math.min(filter.clogging + wear * activity * filterTier.CLOGGING_RATE_MULTIPLIER
                    / settings.HYDRAULIC_FILTER_INTERVAL_HOURS, 1)
            end
        end
        oil.quality = math.max(oil.quality - wear * activity * tier.QUALITY_DEGRADATION_MULTIPLIER
            * (1 + contamination) / settings.HYDRAULIC_OIL_INTERVAL_HOURS, 0)
    end

    function M.updateMowerDriveOil(vehicle, dt, options)
        if not vehicle.isServer or (options ~= nil and options.inactive == true)
            or (vehicle.isUnderService ~= nil and vehicle:isUnderService())
            or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then return end
        local implement = vehicle.spec_AdvancedDamageSystemImplement
        local spec = implement or vehicle.spec_AdvancedDamageSystem
        local profile = mowerService.getProfile(spec)
        if profile == nil or spec.isExcludedByPlayer then return end
        local drive, load, merger, mergerLoad = ADS_Mowers.getActivity(vehicle)
        if not drive then return end
        local gearOil = M.getConsumableState(vehicle, "gearOil")
        local conveyorOil = merger and implement ~= nil and M.getConsumableState(vehicle, "hydraulicOil") or nil
        if gearOil == nil and conveyorOil == nil then return end
        local settings = ADS_Config.HEADER_SERVICE
        local wear = getLubricationDtMultiplier(dt) * ADS_Config.MAINTENANCE.DEFAULT_INTERVAL
        if gearOil ~= nil then
            updateWorkingGearOil(vehicle, gearOil, profile, dt, wear, workingOilActivity(load), settings)
        end
        if conveyorOil ~= nil then
            -- This pump serves only the conveyors. Tractor-fed folding hoses
            -- and cylinders never debit the local oil supply.
            ageWorkingHydraulicOil(spec.consumables, profile, wear, workingOilActivity(mergerLoad), settings)
        end
        if implement ~= nil then M.markImplementDirty(vehicle) end
    end

    function M.updateHeaderFluids(vehicle, dt, options)
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        local profile = getHeaderProfile(spec)
        if profile == nil or not vehicle.isServer or spec.isExcludedByPlayer == true
            or (options ~= nil and options.inactive == true)
            or (vehicle.isUnderService ~= nil and vehicle:isUnderService()) then return end
        local operating = spec.operatingState
        local drive, load, motion = operating.headerDriveActive, operating.headerHarvestLoad or 0, operating.headerHydraulicMotion or 0
        if not drive and motion == 0 then return end
        local consumables = ensureImplementConsumables(spec)
        local settings = ADS_Config.HEADER_SERVICE
        local wear = getLubricationDtMultiplier(dt) * ADS_Config.MAINTENANCE.DEFAULT_INTERVAL
        local gearOil = consumables.gearOil
        local gearRunning = drive and gearOil ~= nil
        if gearRunning then updateWorkingGearOil(vehicle, gearOil, profile, dt, wear, workingOilActivity(load), settings) end
        local oil = consumables.hydraulicOil
        local driveActivity = profile.hasOwnHydraulicDrive and drive and workingOilActivity(load) or 0
        local jointActivity = profile.hydraulicCylindersUseOwnCircuit and motion or 0
        local activity = math.max(driveActivity, jointActivity)
        if oil ~= nil and activity > 0 then
            ageWorkingHydraulicOil(consumables, profile, wear, activity, settings)
            local effect = ADS_VehiclePerformance.resolveEffect(vehicle, "IMPLEMENT_HYDRAULIC_LEAK_RATE")
            local rate = M.getHeaderHydraulicLeakRate(vehicle, effect, true)
            local leakedLiters = settings.HYDRAULIC_LEAK_LOSS_PER_RATE * rate * activity * dt * 0.001
            oil.level = math.max(oil.level - leakedLiters / profile.hydraulicOilLiters, 0)
        elseif not gearRunning then
            return
        end
        M.markImplementDirty(vehicle)
    end
end

-- Fluid losses of a recorded effect snapshot on one scale: the share of the
-- tank lost through wear and faults over one service interval, at the reference
-- burn rate (no load, heat or oil grade). Hydraulic and transmission leaks of a
-- shared circuit drain one tank. Returns {effectId, share} entries, the worst
-- first, and the largest loss of a tank (0..1).
function M.estimateFluidLosses(vehicle, activeEffects)
    local C = ADS_Config.CONSUMABLES
    local hydraulicTank = M.getHydraulicOilKey(vehicle)
    local hydraulicRate = hydraulicTank == "hydraulicOil" and C.HVLP_OIL_BURN_RATE or C.HYDRAULIC_OIL_BURN_RATE
    local losses, tanks, worst = {}, {}, 0
    for _, source in ipairs({
        -- A share per second: the tank is empty long before the service.
        {"HYDRAULIC_OIL_BURST_LOSS", hydraulicTank, ADS_Config.getConsumablesWearIntervalHours() * 3600},
        {"COOLANT_LEAK_RATE_MODIFIER", "coolant", 1},
        {"HYDRAULIC_OIL_CONSUMPTION_MODIFIER", hydraulicTank, hydraulicRate},
        {"TRANSMISSION_OIL_CONSUMPTION_MODIFIER", "transmissionHydraulicOil", C.HYDRAULIC_OIL_BURN_RATE},
        {"MOTOR_OIL_CONSUMPTION_MODIFIER", "motorOil", C.MOTOR_OIL_BURN_RATE}
    }) do
        local effect = (activeEffects or {})[source[1]]
        local value = type(effect) == "table" and tonumber(effect.value) or 0
        if value > 0 then
            local share = math.min(value * source[3], 1)
            losses[#losses + 1] = {effectId = source[1], share = share, order = #losses}
            tanks[source[2]] = math.min((tanks[source[2]] or 0) + share, 1)
            worst = math.max(worst, tanks[source[2]])
        end
    end
    table.sort(losses, function(a, b)
        if a.share ~= b.share then return a.share > b.share end
        return a.order < b.order
    end)
    return losses, worst
end

-- A burst hose (HYDRAULIC_OIL_BURST_LOSS) sprays the oil of the work
-- hydraulics out while the pump runs; with the engine off nothing is lost.
function M.applyHydraulicBurstLoss(vehicle, dt)
    local effect = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.resolveEffect ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, "HYDRAULIC_OIL_BURST_LOSS") or nil
    local rate = sanitizeNumber(effect ~= nil and effect.value, 0, 0, 1)
    if rate <= 0 or vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() then
        return
    end
    local oilKey = M.getHydraulicOilKey(vehicle)
    local oil = M.getConsumableState(vehicle, oilKey)
    if oil ~= nil then
        oil.level = math.max(sanitizeNumber(oil.level, 1.0, 0.0, getFluidLevelCeiling(oilKey))
            - rate * (tonumber(dt) or 0) / 1000, 0)
    end
end

function M.updateConsumableSystems(self, dt, options, shaftLoad)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then return end
    local updateRadiator = self:getIsOperating() and self.propertyState ~= 4
    -- Only this coordinator passes stepInterval, after preparing all debug
    -- groups. Standalone calls (including parked grease) still do both locally.
    ensureDebugData(spec)
    local stepInterval = ADS_Config.getConsumablesWearIntervalHours()
    local externalInterval, dust, debris, mud
    if updateRadiator then
        externalInterval, dust, debris, mud = self:updateRadiatorClogging(dt, stepInterval)
    else
        local radDbg = spec.debugData.radiator
        radDbg.fanSpeed = 0
        radDbg.ramAir = 0
        radDbg.internalMultiplier = 0
        radDbg.totalMultiplier = 0
        radDbg.cloggingToAdd = 0
        radDbg.cloggingToAddPerInterval = 0
        radDbg.ratePerHour = 0
    end

    self:updateEngineConsumables(dt, stepInterval, externalInterval, dust, debris, mud)
    self:updateTransmissionHydraulicConsumables(dt, stepInterval)
    M.updateHydraulicConsumables(self, dt, stepInterval)
    M.applyHydraulicBurstLoss(self, dt)
    self:updateFuelFilterConsumable(dt, stepInterval)
    self:updateCoolantConsumable(dt, stepInterval)
    self:updateLubricationPoints(dt, options, shaftLoad, stepInterval)
end

function M.getLowestSupportedLubricationLevel(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capabilities = spec ~= nil and spec.adsVehicleCapabilities or nil
    if capabilities == nil then
        local implSpec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
        if implSpec == nil or implSpec.consumables == nil then
            return 1.0, false
        end

        local lowestLevel = 1.0
        local hasLubricationPoint = false
        for _, key in ipairs(getImplementLubricationKeys(vehicle)) do
            if isImplementLubricationPointApplicable(vehicle, key) and implSpec.consumables[key] ~= nil then
                lowestLevel = math.min(
                    lowestLevel,
                    sanitizeNumber(implSpec.consumables[key].level, 1.0, 0.0, 1.0)
                )
                hasLubricationPoint = true
            end
        end
        return lowestLevel, hasLubricationPoint
    end

    local lowestLevel = 1.0
    local hasLubricationPoint = false
    if mowerService.getProfile(spec) ~= nil then
        for _, key in ipairs(mowerService.greaseKeys) do
            local point = M.getConsumableState(vehicle, key)
            if point ~= nil then
                lowestLevel = math.min(lowestLevel, sanitizeNumber(point.level, 1, 0, 1))
                hasLubricationPoint = true
            end
        end
    end
    for _, point in ipairs(LUBRICATION_POINTS) do
        local id = point.consumableKey
        if (M.HARVEST_GREASE_INDEX[id] and spec.consumables[id] ~= nil and M.getHarvestLubricationComponent(vehicle, id))
            or (capabilities[point.capability] == true and (id ~= "workUnitLubrication" or not M.hasSplitHarvestGrease(vehicle))) then
            lowestLevel = math.min(
                lowestLevel,
                sanitizeNumber(spec.consumables[point.consumableKey].level, 1.0, 0.0, 1.0)
            )
            hasLubricationPoint = true
        end
    end
    return lowestLevel, hasLubricationPoint
end

-- ==========================================================
--                 GREASING INDIVIDUAL POINTS
-- ==========================================================

-- Reasons shown when the grease gun has no serviceable target.
M.GREASE_BLOCK_REASONS = {
    NO_VEHICLE = 1,
    NOT_REQUIRED = 2,
    FOR_SALE = 5,
    CONTRACT_LOCKED = 6
}

-- Localization suffixes for individual lubrication points.
mowerService.greaseNames = {
    implementJointLubrication = "mower_joints",
    implementBearingLubrication = "mower_work",
    workUnitLubrication = "mower_work",
    implementChainLubrication = "mower_chains"
}

local LUBRICATION_POINT_NAMES = {
    chassisLubrication = "front_axle",
    hitchLubrication = "hitch",
    ptoLubrication = "pto",
    loaderLubrication = "loader",
    workUnitLubrication = "work_unit",
    harvestDriveLubrication = "harvest_drive",
    harvestProcessingLubrication = "harvest_processing",
    harvestUnloadingLubrication = "harvest_unloading",
    implementJointLubrication = "implement_joints",
    implementChainLubrication = "seed_chain",
    implementBearingLubrication = "implement_bearings"
}

-- Below this level a point still takes grease.
M.LUBRICATION_LEVEL_FULL = 0.999

--- Lowest level of the given points (1 when none).
function M.getLubricationLevel(vehicle, keys)
    local lowestLevel = 1.0
    if vehicle == nil then
        return lowestLevel
    end

    for _, consumableKey in ipairs(keys or {}) do
        local state = M.getConsumableState(vehicle, consumableKey)
        if state ~= nil then
            lowestLevel = math.min(lowestLevel, sanitizeNumber(state.level, 1.0, 0.0, 1.0))
        end
    end
    return lowestLevel
end

--- Name the selected point for the gun, the HUD and inspection results.
function M.getLubricationPointsName(keys, vehicle)
    if keys == nil or #keys == 0 then
        return nil
    end
    local component = M.getHarvestLubricationComponent(vehicle, keys[1])
    if component then return component end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if mowerService.getProfile(spec or (vehicle ~= nil and vehicle.spec_AdvancedDamageSystem)) then
        return mowerService.greaseNames[keys[1]] or LUBRICATION_POINT_NAMES[keys[1]]
    end
    if getHeaderProfile(spec) ~= nil then
        if keys[1] == "implementJointLubrication" then return "header_joints" end
        if keys[1] == "implementBearingLubrication" then return "header_work" end
        if keys[1] == "implementChainLubrication" then return "header_chains" end
    end
    if keys[1] == "implementJointLubrication" and spec ~= nil
        and spec.implementCapabilities ~= nil and spec.implementCapabilities.isTractorFrontLoader == true then
        return "loader"
    end
    return LUBRICATION_POINT_NAMES[keys[1]]
end

-- ----------------------------------------------------------
--                   GREASE AMOUNT AND QUALITY
-- ----------------------------------------------------------

-- The grease gun and its cartridges carry grease as a fill type per tier.
M.GREASE_FILL_TYPES = {
    ADS_GREASE_LIZARD = "LIZARD",
    ADS_GREASE_ORIGINAL = "ORIGINAL",
    ADS_GREASE_PREMIUM = "PREMIUM"
}

--- Tier of a grease fill type index, or nil for anything else.
function M.getGreaseTierByFillType(fillTypeIndex)
    if fillTypeIndex == nil or g_fillTypeManager == nil then
        return nil
    end
    return M.GREASE_FILL_TYPES[g_fillTypeManager:getFillTypeNameByIndex(fillTypeIndex) or ""]
end

--- Tier shown for the grease in a point (the type with the largest share).
function M.getGreaseTier(vehicle, consumableKey)
    if consumableKey == "implementChainLubrication" then return nil end
    local state = M.getConsumableState(vehicle, consumableKey)
    return state ~= nil and getDominantGreaseType(state.greaseShares) or nil
end

--- Shares of the grease types in the given points, weighted by the grease
--- they hold: {LIZARD = 0..1, ORIGINAL = ..., PREMIUM = ...}.
function M.getGreaseShares(vehicle, keys)
    if keys ~= nil and #keys == 1 and keys[1] == "implementChainLubrication" then return nil end
    local weighted = {}
    for _, greaseType in ipairs(M.GREASE_TYPES) do
        weighted[greaseType] = 0
    end
    for _, consumableKey in ipairs(keys or {}) do
        local state = M.getConsumableState(vehicle, consumableKey)
        if state ~= nil and consumableKey ~= "implementChainLubrication" and M.LUBRICATION_KEYS[consumableKey] == true then
            local shares = normalizeGreaseShares(state.greaseShares, state.tier)
            local weight = math.max(sanitizeNumber(state.level, 0, 0, 1), 0.001) * M.getLubricationPointGrams(vehicle, consumableKey)
            for _, greaseType in ipairs(M.GREASE_TYPES) do
                weighted[greaseType] = weighted[greaseType] + shares[greaseType] * weight
            end
        end
    end
    return normalizeGreaseShares(weighted, GREASE_DEFAULT_TYPE)
end

local function getConsumableSetting(name, default)
    local consumables = ADS_Config ~= nil and ADS_Config.CONSUMABLES or nil
    local value = consumables ~= nil and consumables[name] or nil
    if value == nil then
        return default
    end
    return value
end

local function getLubricationSizeFactor(vehicle, referenceTons, minimum, maximum)
    local massTons = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getGreaseMassTons ~= nil
        and ADS_VehicleProfile.getGreaseMassTons(vehicle) or nil
    referenceTons = math.max(referenceTons, 0.1)
    return math.clamp(math.sqrt(math.max(tonumber(massTons) or referenceTons, 0.1) / referenceTons), minimum, maximum)
end

--- Grams of grease that fill an empty point: a base amount per point scaled
--- by the size of the machine (square root of its own mass against a
--- reference); the work unit of a harvesting machine takes several times more.
function M.getLubricationPointGrams(vehicle, consumableKey)
    local baseGrams = getConsumableSetting("GREASE_POINT_GRAMS", {})
    local caps = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil
        and vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities or nil
    local sizingKey = consumableKey == "implementJointLubrication" and caps ~= nil and caps.isTractorFrontLoader == true
        and "loaderLubrication" or consumableKey
    local grams = tonumber(baseGrams[sizingKey]) or 40

    local index = M.HARVEST_GREASE_INDEX[consumableKey]
    if index and M.getHarvestLubricationComponent(vehicle, consumableKey) then
        local profile = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile
        grams = ADS_Config.CONSUMABLES.HARVEST_GREASE.GRAMS[profile.id][index]
    end
    local sizeFactor = getLubricationSizeFactor(vehicle,
        tonumber(getConsumableSetting("GREASE_REFERENCE_MASS_TONS", 8)) or 8,
        tonumber(getConsumableSetting("GREASE_SIZE_FACTOR_MIN", 0.6)) or 0.6,
        tonumber(getConsumableSetting("GREASE_SIZE_FACTOR_MAX", 2.0)) or 2.0
    )

    if consumableKey == "workUnitLubrication"
        and (AdvancedDamageSystem.getVehicleCapability(vehicle, "hasHarvestProcessingSystem") == true
            or (vehicle.spec_AdvancedDamageSystem and vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities
                and vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile)) then
        grams = grams * (tonumber(getConsumableSetting("GREASE_HARVEST_WORK_UNIT_MULTIPLIER", 3)) or 3)
    end

    return math.max(grams * sizeFactor, 1)
end

-- The oiler and workshop share one volume in millilitres, scaled by machine size.
function M.getChainOilCapacityMl(vehicle)
    local oil = ADS_Config.CONSUMABLES.IMPLEMENT_CHAIN_LUBRICATION
    local size = getLubricationSizeFactor(vehicle, oil.REFERENCE_MASS_TONS, oil.MIN_SIZE, oil.MAX_SIZE)
    return math.max(oil.CAPACITY_ML * size, 1)
end

function M.addChainOil(vehicle, ml)
    local key = "implementChainLubrication"
    if vehicle == nil or not vehicle.isServer or vehicle.isDeleted
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        or isContractWorkLocked(vehicle) then return 0 end
    -- getConsumableState checks drive applicability for both kinds of owner.
    local state = M.getConsumableState(vehicle, key)
    if state == nil then return 0 end
    local level = sanitizeNumber(state.level, 1, 0, 1)
    if level >= M.LUBRICATION_LEVEL_FULL then return 0, level end
    local capacity = M.getChainOilCapacityMl(vehicle)
    local added = math.min(math.max(ml, 0), (1 - level) * capacity)
    if added > 0 then
        state.level = math.min(1, level + added / capacity)
        protectServiceFromSetup(vehicle)
    end
    return added, state.level
end

--- Whether a stroke of grease of the given type changes the points: one of
--- them is not full, or still holds other grease (fresh grease then pushes
--- the old out).
function M.canAcceptGrease(vehicle, keys, greaseType)
    for _, consumableKey in ipairs(keys or {}) do
        local state = M.getConsumableState(vehicle, consumableKey)
        if state ~= nil and M.LUBRICATION_KEYS[consumableKey] == true then
            if sanitizeNumber(state.level, M.DEFAULTS.LEVEL, 0, 1) < M.LUBRICATION_LEVEL_FULL then
                return true
            end
            if greaseType ~= nil and consumableKey ~= "implementChainLubrication" then
                local shares = normalizeGreaseShares(state.greaseShares, state.tier)
                if shares[normalizeGreaseType(greaseType)] < GREASE_PURE_SHARE then
                    return true
                end
            end
        end
    end
    return false
end

--- Server: pumps up to grams of grease of a type into the given points (one
--- stroke of the gun). The stroke is shared by the points in proportion to
--- their size. Grease fills an empty part of a point and mixes with what is
--- there; in a full point holding other grease it pushes the old out evenly
--- (the point keeps its level, every stroke replaces the same part of the
--- point until no old grease is left, GREASE_PURGE_EFFICIENCY). Returns the
--- grams actually used and the new lowest level of the points.
function M.addGrease(vehicle, keys, grams, tier)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return 0, M.getLubricationLevel(vehicle, keys)
    end
    if isContractWorkLocked(vehicle) then
        return 0, M.getLubricationLevel(vehicle, keys)
    end
    local spec = vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement) or nil
    if spec == nil or not vehicle.isServer or keys == nil or #keys == 0 then
        return 0, M.getLubricationLevel(vehicle, keys)
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        if spec.implementCapabilities ~= nil and spec.implementCapabilities.isTractorFrontLoader == true
            and AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.flushInactiveSimulation ~= nil then
            AdvancedDamageSystemImplement.flushInactiveSimulation(vehicle, true)
        end
        ensureImplementConsumables(spec)
    elseif spec.consumables == nil then
        return 0, M.getLubricationLevel(vehicle, keys)
    end

    local totalGrams = 0
    for _, consumableKey in ipairs(keys) do
        if consumableKey == "implementChainLubrication" then return 0, M.getLubricationLevel(vehicle, keys) end
        totalGrams = totalGrams + M.getLubricationPointGrams(vehicle, consumableKey)
    end

    local greaseType = normalizeGreaseType(tier)
    local purgeEfficiency = math.max(tonumber(getConsumableSetting("GREASE_PURGE_EFFICIENCY", 0.5)) or 0.5, 0.001)
    local levelStep = math.max(tonumber(grams) or 0, 0) / math.max(totalGrams, 1)
    local usedGrams = 0
    for _, consumableKey in ipairs(keys) do
        local state = M.getConsumableState(vehicle, consumableKey)
        if state ~= nil and M.LUBRICATION_KEYS[consumableKey] == true then
            local pointGrams = M.getLubricationPointGrams(vehicle, consumableKey)
            local shares = normalizeGreaseShares(state.greaseShares, state.tier)
            local oldLevel = sanitizeNumber(state.level, M.DEFAULTS.LEVEL, 0.0, 1.0)
            local newLevel = math.min(oldLevel + levelStep, 1.0)
            local addedLevel = newLevel - oldLevel
            local changed = false
            if addedLevel > 0 then
                for _, knownType in ipairs(M.GREASE_TYPES) do
                    local fresh = knownType == greaseType and addedLevel or 0
                    shares[knownType] = (shares[knownType] * oldLevel + fresh) / newLevel
                end
                state.level = newLevel
                usedGrams = usedGrams + addedLevel * pointGrams
                changed = true
            end

            -- The rest of the stroke goes through a full point and pushes
            -- the old grease out of the joint: the same part per gram, down
            -- to the last of it; the last stroke uses only what it needs.
            local purgeLevel = levelStep - addedLevel
            local oldShare = 1 - shares[greaseType]
            if purgeLevel > 0 and newLevel >= M.LUBRICATION_LEVEL_FULL and shares[greaseType] < GREASE_PURE_SHARE then
                local replaced = math.min(purgeLevel * purgeEfficiency, oldShare)
                local keptOld = (oldShare - replaced) / oldShare
                for _, knownType in ipairs(M.GREASE_TYPES) do
                    if knownType == greaseType then
                        shares[knownType] = shares[knownType] + replaced
                    else
                        shares[knownType] = shares[knownType] * keptOld
                    end
                end
                if keptOld <= 1 - GREASE_PURE_SHARE then
                    shares = createGreaseShares(greaseType)
                end
                usedGrams = usedGrams + replaced / purgeEfficiency * pointGrams
                changed = true
            end

            if changed then
                setGreaseShares(state, shares)
            end
        end
    end

    if usedGrams > 0 then protectServiceFromSetup(vehicle) end
    return usedGrams, M.getLubricationLevel(vehicle, keys)
end

-- ==========================================================
--                    FIELD INSPECTION
-- ==========================================================

function M.startFieldVisualInspectionProcess(self)
    local spec = getFieldInspectionSpec(self)
    local implement = self.spec_AdvancedDamageSystem == nil
    if spec == nil or self.isDeleted then return false end
    if implement then
        if ADS_ImplementState == nil or not ADS_ImplementState.isStandaloneServiceImplement(self) then return false end
    elseif self:getIsADSExcluded() then
        return false
    end

    if self.getIsMotorStarted ~= nil and self:getIsMotorStarted() then
        if self.isClient and not ADS_Utils.isHeadlessServer() and ADS_Hud ~= nil then
            ADS_Hud.showToolNotice(g_i18n:getText("ads_field_inspection_engine_must_be_stopped"), 2200)
        end
        return false
    end

    if self.getCurrentStatus ~= nil and self:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then
        return false
    end

    if implement and spec.fieldInspection == nil then
        spec.fieldInspection = createFieldInspectionState()
    end
    local inspection = spec.fieldInspection
    if inspection == nil then
        return false
    end

    if inspection.isActive then
        return false
    end

    local remainingPoints = ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getRemainingPreShiftPointCount ~= nil
        and ADS_ServicePointHud.getRemainingPreShiftPointCount(self) or 0
    inspection.isActive = true
    inspection.elapsedTime = 0
    inspection.duration = remainingPoints * ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS
    inspection.targetVehicle = self
    inspection.wasSoundStarted = false

    local node = self.rootNode
    if (node == nil or node == 0) and self.components ~= nil and self.components[1] ~= nil then
        node = self.components[1].node
    end
    inspection.targetNode = node

    if self.isClient and ADS_Audio ~= nil then
        inspection.wasSoundStarted = ADS_Audio.play(self, "vehicle.inspection")
    end

    if self.isClient and ADS_Hud ~= nil then
        ADS_Hud.setFieldInspectionActivity(0)
    end

    return true
end

-- ==========================================================
--                     DEBUG DISPLAY
-- ==========================================================

local function getDebugData(spec, definition)
    local debugData = spec.debugData or {}
    if definition.group == "lubrication" then
        return (debugData.lubricationPoints or {})[definition.debugKey] or {}
    end
    return debugData[definition.debugKey] or {}
end

local function getDebugState(spec, definition)
    if definition.stateSource ~= nil then
        return sanitizeNumber(spec[definition.stateSource], 0, 0, 1)
    end
    local state = spec.consumables ~= nil and spec.consumables[definition.id] or nil
    return state ~= nil and sanitizeNumber(state[definition.stateField], 0, 0, 1) or 0
end

local function getDebugCondition(state, definition, consumableState)
    local condition = definition.inverted == true and 1.0 - state or state
    for _, metric in ipairs(definition.metrics or {}) do
        local value = sanitizeNumber(consumableState ~= nil and consumableState[metric], 0, 0, 1)
        if metric == "clogging" then
            value = 1.0 - value
        end
        condition = math.min(condition, value)
    end
    return math.clamp(condition, 0, 1)
end

local function getDebugRatePerHour(definition, debugData)
    if definition.rateField == nil then
        return 0
    end

    local rawRate = tonumber(debugData[definition.rateField]) or 0
    if definition.rateIsPerSecond == true then
        return rawRate * 60 * 60
    end
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    local rate = math.max(rawRate, 0) / maintenanceInterval
    if definition.rateSign ~= nil then
        return rate * definition.rateSign
    end
    return definition.inverted == true and rate or -rate
end

local function formatDebugMetrics(state, definition, consumableState)
    local parts = {}
    local stateLabel = definition.stateLabel
        or (definition.inverted == true and "clog" or definition.stateField)
    table.insert(parts, string.format("%s %.1f%%", tostring(stateLabel or "state"), state * 100))
    for _, metric in ipairs(definition.metrics or {}) do
        table.insert(parts, string.format(
            "%s %.1f%%",
            metric,
            sanitizeNumber(consumableState ~= nil and consumableState[metric], 0, 0, 1) * 100
        ))
    end
    return table.concat(parts, " | ")
end

local function getPerHourPercent(value)
    local maintenanceInterval = ADS_Config.getConsumablesWearIntervalHours()
    return math.max(tonumber(value) or 0, 0) / maintenanceInterval * 100
end

local function buildDebugDetailLines(definition, debugData)
    if definition.id == "motorOil" or definition.id == "transmissionHydraulicOil" or definition.id == "hydraulicOil" then
        local lines = {
            string.format(
                "loss/h level %.3f%% | quality %.3f%% | unfiltered %.3f%% | %s %.3f",
                getPerHourPercent(debugData.levelToReducePerInterval),
                getPerHourPercent(debugData.qualityToReducePerInterval),
                getPerHourPercent(debugData.unfilteredQualityToReducePerInterval),
                definition.id == "motorOil" and "ageing" or "multiplier",
                tonumber(debugData.wearMultiplier) or 1
            )
        }
        if definition.id == "motorOil" then
            table.insert(lines, string.format(
                "burn x%.3f | wear and faults x%.3f | load %.3f | temp %.3f | deposits %.3f",
                tonumber(debugData.burnMultiplier) or 1,
                tonumber(debugData.oilConsumptionMultiplier) or 1,
                tonumber(debugData.motorLoad) or 0,
                tonumber(debugData.motorTemp) or 0,
                tonumber(debugData.depositQualityDegradationInfluence) or 0
            ))
            table.insert(lines, string.format(
                "engine lubrication base %.3f | modifier %+.3f | final %.3f",
                tonumber(debugData.engineLubricationBaseLevel) or 1,
                tonumber(debugData.engineLubricationModifier) or 0,
                tonumber(debugData.engineLubricationLevel) or 1
            ))
        else
            table.insert(lines, string.format(
                "inputs load %.3f | temp %.3f | system wear %.3f | deposits %.3f",
                tonumber(debugData.loadInfluence) or 0,
                tonumber(debugData.tempInfluence) or 0,
                tonumber(debugData.wearInfluence) or 0,
                tonumber(debugData.depositQualityDegradationInfluence) or 0
            ))
        end
        return lines
    elseif definition.id == "engineDeposits" then
        return {
            string.format(
                "mode %s | delta %+.3f%%/min | equivalent idle %.1f min",
                tostring(debugData.engineDepositMode or "unknown"),
                (tonumber(debugData.engineDepositDeltaPerSecond) or 0) * 60 * 100,
                (tonumber(debugData.engineDepositEquivalentSeconds) or 0) / 60
            )
        }
    elseif definition.group == "lubrication" then
        local monthlyLoss = debugData.levelToReducePerGameMonth
        local loss = monthlyLoss ~= nil and string.format("%.3f%%/game month", monthlyLoss * 100)
            or string.format("%.3f%%/h", getPerHourPercent(debugData.levelToReducePerInterval))
        return {
            string.format(
                "base %.3f | multiplier %.3f | loss %s",
                tonumber(debugData.baseRate) or 0,
                tonumber(debugData.totalMultiplier) or 1,
                loss
            ),
            string.format(
                "inputs work %.3f | drive %.3f | dirt %.3f | moisture %.3f | vibration %.3f | steering %.3f",
                tonumber(debugData.workingInfluence) or 0,
                tonumber(debugData.driveInfluence) or 0,
                tonumber(debugData.dirtInfluence) or 0,
                tonumber(debugData.moistureInfluence) or 0,
                tonumber(debugData.vibrationInfluence) or 0,
                (tonumber(debugData.steeringInfluence) or 0)
                    + (tonumber(debugData.stationarySteeringInfluence) or 0)
            )
        }
    elseif definition.id == "battery" then
        return {
            string.format(
                "mode %s | base %.3f | multiplier %.3f | SoC %.1f%% | temp %.1fC",
                debugData.isActive == true and "active" or "passive",
                tonumber(debugData.baseDegradationRate) or 0,
                tonumber(debugData.totalMultiplier) or 1,
                sanitizeNumber(debugData.soc, 0, 0, 1) * 100,
                tonumber(debugData.batteryTempC) or 0
            ),
            string.format(
                "inputs deep discharge x%.3f | vibration %.3f | overheat %.3f",
                tonumber(debugData.deepDischargeMultiplier) or 1,
                tonumber(debugData.vibrationInfluence) or 0,
                tonumber(debugData.overheatInfluence) or 0
            )
        }
    elseif definition.id == "coolant" then
        return {
            string.format(
                "temperature %.1fC | boil %.3f | leak %.3f | total loss %.3f | system wear %.3f | quality x%.3f",
                tonumber(debugData.engineTemperature) or 0,
                tonumber(debugData.boilInfluence) or 0,
                tonumber(debugData.radiatorLeakRate) or 0,
                tonumber(debugData.levelLossRate) or 0,
                tonumber(debugData.wearInfluence) or 0,
                tonumber(debugData.qualityMultiplier) or 1
            )
        }
    end
    return {
        string.format(
            "multiplier %.3f | src %.2f | int %.2f | dust %.2f | debris %.2f | mud %.2f",
            tonumber(debugData.totalMultiplier) or 0,
            tonumber(debugData.externalSource) or 0,
            tonumber(debugData.internalMultiplier) or 0,
            tonumber(debugData.dust) or 0,
            tonumber(debugData.debris) or 0,
            tonumber(debugData.mud) or 0
        )
    }
end

function M.getDisplayEntries(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or spec.consumables == nil then
        return {}
    end

    local entries = {}
    for _, definition in ipairs(M.DEBUG_CATALOG) do
        local applicabilityId = definition.id == "engineDeposits" and "motorOil" or definition.id
        local applicable = definition.capability ~= nil
            and AdvancedDamageSystem.getVehicleCapability(vehicle, definition.capability)
            or M.isConsumableApplicable(vehicle, applicabilityId)
        if applicable then
            local consumableState = spec.consumables[definition.id]
            local debugData = getDebugData(spec, definition)
            local state = getDebugState(spec, definition)
            table.insert(entries, {
                id = definition.id,
                group = definition.group,
                debugName = definition.debugName,
                state = state,
                condition = getDebugCondition(state, definition, consumableState),
                ratePerHour = getDebugRatePerHour(definition, debugData),
                stateText = formatDebugMetrics(state, definition, consumableState),
                detailLines = buildDebugDetailLines(definition, debugData)
            })
        end
    end
    return entries
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                    VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "getConsumableState", M.getConsumableState)
    SpecializationUtil.registerFunction(vehicleType, "topUpFluid", M.topUpFluid)
    SpecializationUtil.registerFunction(vehicleType, "replaceFluid", M.replaceFluid)
    SpecializationUtil.registerFunction(vehicleType, "replaceADSConsumable", M.replaceConsumable)
    SpecializationUtil.registerFunction(vehicleType, "lubricateADSPoint", M.lubricatePoint)
    SpecializationUtil.registerFunction(vehicleType, "tightenADSFasteners", M.tightenFasteners)
    SpecializationUtil.registerFunction(vehicleType, "updateConsumableSystems", M.updateConsumableSystems)
    SpecializationUtil.registerFunction(vehicleType, "updateEngineConsumables", M.updateEngineConsumables)
    SpecializationUtil.registerFunction(
        vehicleType,
        "updateTransmissionHydraulicConsumables",
        M.updateTransmissionHydraulicConsumables
    )
    SpecializationUtil.registerFunction(vehicleType, "updateFuelFilterConsumable", M.updateFuelFilterConsumable)
    SpecializationUtil.registerFunction(vehicleType, "updateCoolantConsumable", M.updateCoolantConsumable)
    SpecializationUtil.registerFunction(vehicleType, "updateBatteryConsumable", M.updateBatteryConsumable)
    SpecializationUtil.registerFunction(vehicleType, "updateRadiatorClogging", M.updateRadiatorClogging)
    SpecializationUtil.registerFunction(vehicleType, "cleanRadiatorAndAirIntake", M.cleanRadiatorAndAirIntake)
    SpecializationUtil.registerFunction(vehicleType, "updateLubricationPoints", M.updateLubricationPoints)
    SpecializationUtil.registerFunction(vehicleType, "updateWorkUnitLubrication", M.updateWorkUnitLubrication)
    SpecializationUtil.registerFunction(vehicleType, "updateChassisLubrication", M.updateChassisLubrication)
    SpecializationUtil.registerFunction(vehicleType, "updateLoaderLubrication", M.updateLoaderLubrication)
    SpecializationUtil.registerFunction(vehicleType, "updateHitchLubrication", M.updateHitchLubrication)
    SpecializationUtil.registerFunction(
        vehicleType,
        "startFieldVisualInspectionProcess",
        M.startFieldVisualInspectionProcess
    )
end

-- ----------------------------------------------------------
--                  COMPATIBILITY ALIASES
-- ----------------------------------------------------------

function M.installCompatibilityAliases()
    AdvancedDamageSystem.updateConsumables = M.restoreEngineConsumables
    AdvancedDamageSystem.getConsumableState = M.getConsumableState
    AdvancedDamageSystem.topUpFluid = M.topUpFluid
    AdvancedDamageSystem.replaceFluid = M.replaceFluid
    AdvancedDamageSystem.replaceConsumable = M.replaceConsumable
    AdvancedDamageSystem.lubricatePoint = M.lubricatePoint
end
