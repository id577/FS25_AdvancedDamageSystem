ADS_UsedVehicles = ADS_UsedVehicles or {}

local M = ADS_UsedVehicles

-- First handover creates one server-side ownership history. Components and
-- consumables own its physical calculations; no vanilla resale discount is
-- converted into mechanical wear. UEY normally keeps its offer/negotiation
-- factors, with rare appraisal-based prices for freshly generated stock.
-- Electric listings keep UEY's original offer and condition, even on reload.
-- RedTape keeps its hour scaling and mission service baseline. Generated
-- physical state uses the existing save and stream formats.
-- Pending handovers use the same restored real clock as vehicle simulation.
-- A live UEY listing allows inspections only, like a repair contract before
-- approval (ADS_RepairContracts): the pre-shift inspection and an inspection
-- work order at any workshop. Every other procedure and all hands-on work
-- (fluids, grease, parts, blowing out, charging) stay refused. Sale access is
-- queried from UEY inventory so purchasing immediately unlocks normal service.
-- Player trade-ins use the ADS appraisal for quotes, validation and resale.
-- Other mods that sell vehicles get the same rules for their listings by
-- registering a seller (M.registerSeller).
-- The listed vehicle belongs to the yard (farm 0), so the farm that orders
-- the inspection is its customer: it pays, the workshop serves it and it gets
-- the notifications (M.getCustomerFarmId, ADS_Workshop.getServiceFarmId).
-- The host or first dedicated-server admin can change wear after loading.
-- Brief engine or implement use is allowed before confirmation. Service
-- always protects the original state. Dedicated saves retain the generation
-- inputs and cumulative real runtime while waiting, never the connection.

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

local UEY_PRICE_RANDOM_MIN = 0.88
local UEY_PRICE_RANDOM_MAX = 1.12
local UEY_BARTER_FACTOR_MIN = 0.70
local UEY_BARTER_FACTOR_MAX = 0.95
local UEY_SERVICE_BASELINE_VERSION = 1
local UEY_AGE_RELATED_QUALITY = "AGE_RELATED_ADS"
local UEY_AGE_REFERENCE_YEAR = 2025
local UEY_AGE_MAX_YEARS = 75
local UEY_AGE_MIN_HOURS_PER_YEAR = 0.5
local UEY_AGE_MAX_HOURS_PER_YEAR = 4.5
local UEY_AGE_MAX_REFERENCE_HOURS = 400
local UEY_AGE_CURRENT_YEAR_MIN_HOURS = 0.2
local UEY_AGE_CURRENT_YEAR_MAX_HOURS = 1.0
local RED_TAPE_BASE_MIN_HOURS = 5
local RED_TAPE_BASE_MAX_HOURS = 15
local RED_TAPE_REFERENCE_LIFESPAN = 100
local RED_TAPE_SERVICE_BASELINE_VERSION = 1

local function getUsedVehicleSpec(vehicle)
    if vehicle == nil then
        return nil, false
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.spec_AdvancedDamageSystem, false
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return vehicle.spec_AdvancedDamageSystemImplement, true
    end
    return nil, false
end

local function isSupportedUsedVehicle(vehicle)
    local spec, isImplement = getUsedVehicleSpec(vehicle)
    if spec == nil then
        return false, nil, false
    end
    if isImplement then
        if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil
            and not ADS_ImplementState.isSupportedImplement(vehicle) then
            return false, nil, true
        end
    elseif vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() then
        return false, nil, false
    end
    return true, spec, isImplement
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = getUsedVehicleSpec(vehicle)
    if spec == nil then
        return
    end

    spec.UEYItem = false
    spec.ueyReferenceOperatingTime = 0
    spec.ueyLifespanScale = 1
    spec.ueyInitialRepairPrice = 0
    spec.ueyServiceBaselineVersion = 0
    spec.redTapeInitialized = false
    spec.redTapeReferenceOperatingTime = 0
    spec.redTapeLifespanScale = 1
    spec.redTapeServiceBaselineVersion = 0
    spec._hasLoadedADSState = false
end

-- ==========================================================
--                        SAVEGAME
-- ==========================================================

local canReplayFirstHandover

local function getSetupRuntimeMs(vehicle, inputs)
    if inputs.implementRuntimeMs ~= nil then return math.floor(inputs.implementRuntimeMs + 0.5) end
    -- Subtract the initial reading, including any hours the machine had
    -- before ADS. The real meter is independent of accelerated FS hours.
    return math.floor((ADS_Utils.getOperatingHours(vehicle) - inputs.setupStartHours) * 3600000 + 0.5)
end

function M.registerSavegameSchema(schema, baseKey)
    schema:register(XMLValueType.INT, baseKey .. "#pendingSetupSeed", "Pending first handover seed")
    schema:register(XMLValueType.INT, baseKey .. "#pendingSetupRuntimeMs", "Real runtime since first handover in ms")
    schema:register(XMLValueType.FLOAT, baseKey .. "#pendingSetupDamage", "Original damage before ADS handover")
    schema:register(XMLValueType.BOOL, baseKey .. "#UEYItem", "UEY generated-item initialization flag")
    schema:register(XMLValueType.FLOAT, baseKey .. "#ueyReferenceOperatingTime", "UEY operating time before ADS lifespan scaling")
    schema:register(XMLValueType.FLOAT, baseKey .. "#ueyLifespanScale", "ADS lifespan scale applied to the UEY item")
    schema:register(XMLValueType.FLOAT, baseKey .. "#ueyInitialRepairPrice", "Original vanilla UEY repair-price deduction")
    schema:register(XMLValueType.INT, baseKey .. "#ueyServiceBaselineVersion", "UEY service-interval baseline format version")
    schema:register(XMLValueType.BOOL, baseKey .. "#redTapeInitialized", "RedTape scheme-vehicle initialization flag")
    schema:register(XMLValueType.FLOAT, baseKey .. "#redTapeReferenceOperatingTime", "RedTape operating time before ADS lifespan scaling")
    schema:register(XMLValueType.FLOAT, baseKey .. "#redTapeLifespanScale", "ADS lifespan scale applied to the RedTape vehicle")
    schema:register(XMLValueType.INT, baseKey .. "#redTapeServiceBaselineVersion", "RedTape service-interval baseline format version")
end

function M.saveState(vehicle, xmlFile, key)
    local spec = getUsedVehicleSpec(vehicle)
    if spec == nil then
        return
    end

    local setup = g_currentMission ~= nil and g_currentMission.adsInitialSetup or nil
    local inputs = setup ~= nil and setup.dedicated and setup.vehicles[vehicle] or nil
    if inputs ~= nil and canReplayFirstHandover(vehicle, inputs, true) then
        xmlFile:setValue(key .. "#pendingSetupSeed", inputs.seed)
        xmlFile:setValue(key .. "#pendingSetupDamage", inputs.damageAmount)
        xmlFile:setValue(key .. "#pendingSetupRuntimeMs", getSetupRuntimeMs(vehicle, inputs))
    end
    xmlFile:setValue(key .. "#UEYItem", spec.UEYItem == true)
    if spec.UEYItem == true then
        xmlFile:setValue(key .. "#ueyReferenceOperatingTime", math.max(tonumber(spec.ueyReferenceOperatingTime) or 0, 0))
        xmlFile:setValue(key .. "#ueyLifespanScale", math.max(tonumber(spec.ueyLifespanScale) or 1, 0.000001))
        xmlFile:setValue(key .. "#ueyInitialRepairPrice", math.max(tonumber(spec.ueyInitialRepairPrice) or 0, 0))
        xmlFile:setValue(key .. "#ueyServiceBaselineVersion", math.max(math.floor(tonumber(spec.ueyServiceBaselineVersion) or 0), 0))
    end

    xmlFile:setValue(key .. "#redTapeInitialized", spec.redTapeInitialized == true)
    if spec.redTapeInitialized == true then
        xmlFile:setValue(
            key .. "#redTapeReferenceOperatingTime",
            math.max(tonumber(spec.redTapeReferenceOperatingTime) or 0, 0)
        )
        xmlFile:setValue(
            key .. "#redTapeLifespanScale",
            math.max(tonumber(spec.redTapeLifespanScale) or 1, 0.000001)
        )
        xmlFile:setValue(
            key .. "#redTapeServiceBaselineVersion",
            math.max(math.floor(tonumber(spec.redTapeServiceBaselineVersion) or 0), 0)
        )
    end
end

function M.loadState(vehicle, xmlFile, key)
    local spec, isImplement = getUsedVehicleSpec(vehicle)
    if spec == nil then
        return
    end

    spec._hasLoadedADSState = (xmlFile ~= nil and (
        (xmlFile.hasProperty ~= nil and xmlFile:hasProperty(key))
        or (xmlFile.hasProperty == nil and xmlFile.getValue ~= nil and (
            xmlFile:getValue(key .. "#isExcludedByPlayer") ~= nil
            or xmlFile:getValue(key .. "#UEYItem") ~= nil
            or xmlFile:getValue(key .. "#redTapeInitialized") ~= nil
        ))
    )) == true
    local mission = g_currentMission
    local setup = mission ~= nil and mission.adsInitialSetup or nil
    if spec._hasLoadedADSState and vehicle.isServer and setup ~= nil then
        if not mission.adsSetupWasPending and not setup.waitForPath then
            -- An imported fleet can outlive a missing save-specific settings file.
            mission.adsInitialSetup = nil
        else
            -- When the directory arrives late, retain only marked candidates
            -- provisionally. The save's own settings must confirm the marker.
            setup.restoredFleet = true
            local seed = xmlFile:getValue(key .. "#pendingSetupSeed")
            local damage = xmlFile:getValue(key .. "#pendingSetupDamage")
            local elapsed = xmlFile:getValue(key .. "#pendingSetupRuntimeMs", 0)
            if seed ~= nil and seed >= 1 and seed <= 2147483646 and elapsed >= 0
                    and damage ~= nil and damage >= 0 and damage <= 1 then
                local inputs = {
                    seed = seed, damageAmount = damage, initialSetup = true,
                    serviceInterval = xmlFile:getValue(key .. "#serviceIntervalHours"),
                    serviceOrigin = xmlFile:getValue(key .. "#serviceIntervalResetOperatingHours")
                }
                if isImplement then
                    inputs.implementRuntimeMs = elapsed
                    setup.vehicles[vehicle] = inputs
                else
                    -- The meters load later. Rebase against the same rounded
                    -- XML reading that the motorized simulation will restore.
                    local vehicleKey = key:match("^(.*)%.[^.]+$")
                    local seconds = vehicleKey ~= nil and xmlFile:getValue(vehicleKey .. "#operatingTime") or nil
                    if seconds ~= nil and seconds >= 0 then
                        local realMs = ADS_Utils.readRealOperatingTime(vehicle, xmlFile, key)
                        if realMs == nil or realMs <= 0 then realMs = seconds * 1000 end
                        inputs.setupStartHours = (realMs - elapsed) / 3600000
                        setup.vehicles[vehicle] = inputs
                    end
                end
            end
        end
    end
    spec.UEYItem = ADS_Utils.normalizeBoolValue(xmlFile:getValue(key .. "#UEYItem", false), false)
    spec.ueyReferenceOperatingTime = math.max(
        ADS_Utils.readXMLMilliseconds(xmlFile, key .. "#ueyReferenceOperatingTime", 0),
        0
    )
    spec.ueyLifespanScale = math.max(
        tonumber(xmlFile:getValue(key .. "#ueyLifespanScale", 1)) or 1,
        0.000001
    )
    spec.ueyInitialRepairPrice = math.max(
        tonumber(xmlFile:getValue(key .. "#ueyInitialRepairPrice", 0)) or 0,
        0
    )
    spec.ueyServiceBaselineVersion = math.max(
        math.floor(tonumber(xmlFile:getValue(key .. "#ueyServiceBaselineVersion", 0)) or 0),
        0
    )
    spec.redTapeInitialized = ADS_Utils.normalizeBoolValue(
        xmlFile:getValue(key .. "#redTapeInitialized", false),
        false
    )
    spec.redTapeReferenceOperatingTime = math.max(
        ADS_Utils.readXMLMilliseconds(xmlFile, key .. "#redTapeReferenceOperatingTime", 0),
        0
    )
    spec.redTapeLifespanScale = math.max(
        tonumber(xmlFile:getValue(key .. "#redTapeLifespanScale", 1)) or 1,
        0.000001
    )
    spec.redTapeServiceBaselineVersion = math.max(
        math.floor(tonumber(xmlFile:getValue(key .. "#redTapeServiceBaselineVersion", 0)) or 0),
        0
    )
end

-- ==========================================================
--                    GENERAL HELPERS
-- ==========================================================

local function log_dbg(...)
    if ADS_Config and ADS_Config.DEBUG then
        local args = { ... }
        for index = 1, #args do
            args[index] = tostring(args[index])
        end
        print("[ADS_USED_VEHICLES] " .. table.concat(args, " "))
    end
end

-- ==========================================================
--                     REGISTERED SELLERS
-- ==========================================================
--
-- Another mod that sells vehicles it keeps on the map (an auction, a dealer
-- lot) registers a seller, so its listings get the same treatment as a live
-- UEY listing: any farm may inspect them, nothing else is allowed, and the
-- farm that orders the inspection is the customer. The seller answers live,
-- as UEY's inventory does, so a sold vehicle is serviceable at once and ADS
-- needs no word of the sale.
--
--     ADS_UsedVehicles.registerSeller("myMod", function(vehicle)
--         return myListings[vehicle] ~= nil
--     end)
--     ADS_UsedVehicles.unregisterSeller("myMod")
--
-- isListed(vehicle) returns true only while the vehicle is listed, and gives
-- the same answer on the server and on every client (client UI asks too). It
-- is asked often, so it must be a cheap lookup.

-- id -> isListed, and the ids in registration order so every machine asks
-- in the same order.
local sellers = {}
local sellerOrder = {}

--- Registers (or replaces) a seller. Returns true, or false and a reason.
function M.registerSeller(id, isListed)
    if type(id) ~= "string" or id == "" or type(isListed) ~= "function" then
        return false, "invalidSeller"
    end
    if sellers[id] == nil then
        sellerOrder[#sellerOrder + 1] = id
    end
    sellers[id] = isListed
    return true
end

--- Removes a seller. Returns whether it was registered.
function M.unregisterSeller(id)
    if id == nil or sellers[id] == nil then
        return false
    end
    sellers[id] = nil
    for index, sellerId in ipairs(sellerOrder) do
        if sellerId == id then
            table.remove(sellerOrder, index)
            break
        end
    end
    return true
end

local function isListedBySeller(vehicle)
    for _, id in ipairs(sellerOrder) do
        if sellers[id](vehicle) == true then
            return true
        end
    end
    return false
end

-- ==========================================================
--                        LOOKUPS
-- ==========================================================

function M.getUEYItem(vehicle)
    local ueyEnvironment = type(FS25_UsedEquipmentYards) == "table" and FS25_UsedEquipmentYards or nil
    local uey = ueyEnvironment ~= nil and ueyEnvironment.UsedEquipmentYards or nil
    if vehicle == nil
            or g_modIsLoaded == nil
            or g_modIsLoaded["FS25_UsedEquipmentYards"] ~= true
            or type(uey) ~= "table"
            or type(uey.findItemForVehicle) ~= "function" then
        return nil
    end

    return uey.findItemForVehicle(vehicle)
end

--- UEYItem records provenance and survives a purchase. Only the live yard
--- inventory, or a registered seller's own listings, determines whether the
--- seller still owns the vehicle.
function M.isVehicleForSale(vehicle)
    if vehicle == nil then
        return false
    end
    return M.getUEYItem(vehicle) ~= nil or isListedBySeller(vehicle)
end

--- Client feedback for a refused service action; inspections stay available.
--- Callers recheck this when clicking, not just when opening a menu.
function M.showServiceRefusal(vehicle)
    if not M.isVehicleForSale(vehicle) then
        return false
    end
    local text = g_i18n:getText("ads_ws_error_vehicleForSale")
    if InfoDialog ~= nil then
        InfoDialog.show(text)
    elseif g_currentMission ~= nil then
        g_currentMission:showBlinkingWarning(text, 2200)
    end
    return true
end

function M.getRedTapeScheme(vehicle)
    if vehicle == nil
            or g_modIsLoaded == nil
            or g_modIsLoaded["FS25_RedTape"] ~= true
            or g_currentMission == nil
            or type(g_currentMission.RedTape) ~= "table" then
        return nil
    end

    local schemeSystem = g_currentMission.RedTape.SchemeSystem
    if type(schemeSystem) ~= "table" or type(schemeSystem.activeSchemesByFarm) ~= "table" then
        return nil
    end

    local farmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or vehicle.ownerFarmId
    if farmId == nil then
        return nil
    end

    local activeSchemes = schemeSystem.activeSchemesByFarm[farmId]
    for _, scheme in pairs(activeSchemes or {}) do
        if type(scheme) == "table"
                and type(scheme.isSchemeVehicle) == "function"
                and scheme:isSchemeVehicle(vehicle) then
            return scheme
        end
    end

    return nil
end

-- ==========================================================
--                  SELLER'S VEHICLE: INSPECTIONS
-- ==========================================================
--
-- The customer farm of a listed vehicle, in this order: the farm stored in
-- the work order (charges, refunds and notifications of that order); the
-- farm of the request the server is serving (M.runAsCustomer); the farm of a
-- running order; the farm on a UEY test drive; the local player's farm.

-- Server: the farm of the request being served per vehicle (runAsCustomer).
local requestFarms = {}

local function isCustomerFarmId(farmId)
    local spectator = FarmManager ~= nil and FarmManager.SPECTATOR_FARM_ID or 0
    return type(farmId) == "number" and farmId > 0 and farmId ~= spectator
end

local function isActiveWorkOrder(workOrder)
    local statuses = ADS_Maintenance ~= nil and ADS_Maintenance.WORK_ORDER_STATUS or nil
    return workOrder ~= nil and statuses ~= nil
        and (workOrder.status == statuses.DRAFT or workOrder.status == statuses.RUNNING)
end

local function getTestDriveFarmId(vehicle)
    local item = M.getUEYItem(vehicle)
    local testDrive = type(item) == "table" and item.testDrive or nil
    return type(testDrive) == "table" and tonumber(testDrive.farmId) or nil
end

local function getLocalFarmId()
    local mission = g_currentMission
    return mission ~= nil and mission.getFarmId ~= nil and mission:getFarmId() or nil
end

--- Whether the work order may go on: on a listed vehicle every remaining
--- procedure must be an inspection (ADS_Maintenance.quoteProcedure refuses
--- the rest; an order started before the listing waits until the vehicle is
--- bought back).
function M.isWorkOrderAllowed(vehicle, workOrder)
    if not M.isVehicleForSale(vehicle) then
        return true
    end
    for _, procedure in ipairs(workOrder ~= nil and workOrder.procedures or {}) do
        if procedure.type ~= ADS_Maintenance.PROCEDURE_TYPES.INSPECTION then
            return false
        end
    end
    return true
end

--- The farm a listed vehicle is serviced for, or nil (not listed, or no
--- customer known). A given work order answers with its stored customer; an
--- active one even after the purchase, so its charges and refunds stay with
--- that farm.
function M.getCustomerFarmId(vehicle, workOrder)
    local forSale = vehicle ~= nil and M.isVehicleForSale(vehicle)
    if workOrder ~= nil and isCustomerFarmId(workOrder.customerFarmId)
        and (forSale or isActiveWorkOrder(workOrder)) then
        return workOrder.customerFarmId
    end
    if not forSale then
        return nil
    end
    if isCustomerFarmId(requestFarms[vehicle]) then
        return requestFarms[vehicle]
    end
    local spec = getUsedVehicleSpec(vehicle)
    local current = spec ~= nil and spec.workOrder or nil
    if isActiveWorkOrder(current) and isCustomerFarmId(current.customerFarmId) then
        return current.customerFarmId
    end
    local testDriveFarmId = getTestDriveFarmId(vehicle)
    if isCustomerFarmId(testDriveFarmId) then
        return testDriveFarmId
    end
    local localFarmId = getLocalFarmId()
    return isCustomerFarmId(localFarmId) and localFarmId or nil
end

--- Server: whether the farm of a request may order an inspection of a
--- vehicle it does not own (a listed vehicle).
function M.canFarmOrderInspection(vehicle, farmId)
    return isCustomerFarmId(farmId) and M.isVehicleForSale(vehicle)
end

local function finishCustomerRequest(vehicle, previousFarmId, ok, ...)
    requestFarms[vehicle] = previousFarmId
    if not ok then
        error((...), 0)
    end
    return ...
end

--- Server: runs callback(...) while the request of farmId is served, so a
--- listed vehicle resolves that farm as its customer (workshop context,
--- payment, the stored customer of a new work order).
function M.runAsCustomer(vehicle, farmId, callback, ...)
    if vehicle == nil then
        return callback(...)
    end
    local previousFarmId = requestFarms[vehicle]
    requestFarms[vehicle] = farmId
    return finishCustomerRequest(vehicle, previousFarmId, pcall(callback, ...))
end

-- ==========================================================
--                        CONDITION HELPERS
-- ==========================================================

local function getUEYCenteredRandom(amplitude)
    local triangularRandom = (math.random() + math.random()) * 0.5
    return (triangularRandom - 0.5) * 2 * amplitude
end

local function getADSLifespanScale()
    local defaultVehicleLifespan = math.max(
        tonumber(ADS_Config.COMPONENTS.DEFAULT_VEHICLE_LIFESPAN) or 100,
        0.000001
    )
    local vehicleLifespan = math.max(
        tonumber(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN) or defaultVehicleLifespan,
        0.000001
    )
    return vehicleLifespan / defaultVehicleLifespan
end

local function clearInitialBreakdowns(vehicle)
    if vehicle.removeBreakdown ~= nil then
        vehicle:removeBreakdown()
    else
        local spec = getUsedVehicleSpec(vehicle)
        if spec ~= nil then
            spec.activeBreakdowns = {}
        end
    end
end

-- Initial component generation replaces the wear state after onPostLoad has
-- already reconciled effects. removeBreakdown() is a no-op on an empty list, so
-- effects driven by the new wear (brakes, engine...) must be reconciled here,
-- otherwise they resolve later without runtime state and handlers never apply.
local function reconcileInitializedEffects(vehicle)
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    end
    if vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
end

-- ==========================================================
--                     OWNERSHIP HISTORY
-- ==========================================================

--- A private Park-Miller stream makes an explicit diagnostic seed repeatable
--- without reseeding the game's random generator. The context is transient;
--- saved vehicles load their actual generated parts instead of rolling again.
function M.createOwnershipHistory(vehicle, options)
    options = type(options) == "table" and options or {}
    local config = ADS_Config.VEHICLE_INITIALIZATION
    local seed
    if options.seed ~= nil then seed = tonumber(options.seed)
    else seed = math.random(1, 2147483646) end
    if seed == nil or seed ~= seed or seed < 1 or seed > 2147483646 then return nil, "INVALID_SEED" end
    seed = math.floor(seed)
    local initialSeed = seed
    local function random()
        seed = seed * 16807 % 2147483647
        return (seed - 1) / 2147483646
    end
    -- Decorrelation for consecutive small seeds used during diagnostics.
    for _ = 1, 3 do random() end
    local function pick(weights, order, allowed)
        local total, fallback = 0, order[1]
        for _, key in ipairs(order) do
            if allowed == nil or allowed[key] then total = total + math.max(tonumber(weights[key]) or 0, 0); fallback = key end
        end
        local roll = random() * total
        for _, key in ipairs(order) do
            if allowed == nil or allowed[key] then
                roll = roll - math.max(tonumber(weights[key]) or 0, 0)
                if roll < 0 then return key end
            end
        end
        return fallback
    end
    local function range(values) return values[1] + random() * (values[2] - values[1]) end
    local pattern
    if options.pattern ~= nil and options.pattern ~= "random" then
        for _, entry in ipairs(config.PATTERNS) do if entry.id == options.pattern then pattern = entry; break end end
        if pattern == nil then return nil, "INVALID_PATTERN" end
    else
        local weights, order = {}, {}
        for _, entry in ipairs(config.PATTERNS) do weights[entry.id] = entry.weight; order[#order + 1] = entry.id end
        local id = pick(weights, order)
        for _, entry in ipairs(config.PATTERNS) do if entry.id == id then pattern = entry; break end end
    end
    local hours = math.max(tonumber(vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or vehicle.operatingTime) or 0, 0) / 3600000
    local lifespan = math.max(tonumber(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN) or 100, 0.001)
    local maturity = math.clamp((hours / lifespan - config.YOUNG_LIFESPAN_SHARE)
        / math.max(config.FULL_HISTORY_LIFESPAN_SHARE - config.YOUNG_LIFESPAN_SHARE, 0.001), 0, 1)
    local damage = options.damageAmount
    if damage == nil then damage = vehicle.getDamageAmount ~= nil and vehicle:getDamageAmount() or 0 end
    damage = math.clamp(tonumber(damage) or 0, 0, 1)
    local history = {pattern = pattern, seed = initialSeed, damageAmount = damage, random = random, range = range, pick = pick,
        operatingHours = hours, lifespan = lifespan, maturity = maturity, systemWear = {},
        allowFailures = options.allowFailures ~= false,
        wear = 1 + (range(pattern.WEAR) - 1) * maturity,
        neglect = pattern.NEGLECT * maturity,
        servicePhase = range(pattern.SERVICE_PHASE) + damage * config.DAMAGE_SERVICE_PHASE_WEIGHT * maturity}
    if options.freshService == true then history.servicePhase = 0 end
    for _, system in ipairs(ADS_Components.REGISTRY) do
        history.systemWear[system.id] = 1 + (random() * 2 - 1) * config.SYSTEM_RANDOM_AMPLITUDE * maturity
    end
    if VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.MISSION then history.allowFailures = false end
    return history
end

function M.initializeVehicleFromHistory(vehicle, options)
    local supported, spec, isImplement = isSupportedUsedVehicle(vehicle)
    if not supported or not vehicle.isServer then
        return false, nil, "EXCLUDED"
    end

    if ADS_Components == nil or ADS_Components.getApplicableComponents == nil
            or #ADS_Components.getApplicableComponents(vehicle) == 0 then
        return false
    end
    local history, reason = M.createOwnershipHistory(vehicle, options)
    if history == nil then return false, nil, reason end
    local firstHandover = not spec._hasLoadedADSState and options == nil
    if isImplement then
        if AdvancedDamageSystemImplement ~= nil and AdvancedDamageSystemImplement.flushInactiveSimulation ~= nil then
            AdvancedDamageSystemImplement.flushInactiveSimulation(vehicle, true)
        end
    elseif AdvancedDamageSystem ~= nil and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle, true)
    end
    clearInitialBreakdowns(vehicle)
    if not ADS_Components.initializeFromHistory(vehicle, history) then return false, nil, "INITIALIZATION_FAILED" end
    if ADS_Consumables ~= nil then
        if ADS_Consumables.initializeFromHistory ~= nil then
            ADS_Consumables.initializeFromHistory(vehicle, history)
        end
        if ADS_Consumables.resetMaintenanceHistory ~= nil then
            ADS_Consumables.resetMaintenanceHistory(vehicle)
        end
    end
    if ADS_Warranty ~= nil and ADS_Warranty.resetForInitialization ~= nil then ADS_Warranty.resetForInitialization(vehicle) end
    if not isImplement then
        ADS_Maintenance.initializeServiceIntervalFromHistory(vehicle, history.serviceElapsedHours,
            firstHandover or (type(options) == "table" and options.initialSetup == true))
        if ADS_Electrical ~= nil then
            ADS_Electrical.rechargeBattery(vehicle, spec.batterySoc, spec.batteryTempC)
            ADS_Electrical.markDirty(vehicle)
        end
    end
    ADS_Components.generateHistoryFailure(vehicle, history)
    if vehicle.setDamageAmount ~= nil then
        vehicle:setDamageAmount(0.0, true)
    end
    reconcileInitializedEffects(vehicle)
    spec._hasLoadedADSState = true
    local setup = g_currentMission ~= nil and g_currentMission.adsInitialSetup or nil
    if setup ~= nil then
        -- Repeated explicit initialization supersedes the pending handover.
        setup.vehicles[vehicle] = nil
        if firstHandover and vehicle.propertyState ~= nil and (vehicle.propertyState == VehiclePropertyState.OWNED
                or vehicle.propertyState == VehiclePropertyState.LEASED)
                and not M.isVehicleForSale(vehicle) then
            setup.vehicles[vehicle] = {
                seed = history.seed, damageAmount = history.damageAmount, initialSetup = true,
                setupStartHours = not isImplement and ADS_Utils.getOperatingHours(vehicle) or nil,
                implementRuntimeMs = isImplement and 0 or nil, serviceInterval = spec.serviceIntervalHours,
                serviceOrigin = spec.serviceIntervalResetOperatingHours
            }
        end
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.raiseLifecycleDirtyFlags ~= nil then
        ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)
    end
    return true, spec.conditionLevel, nil, history
end

-- Public compatibility name; ownership generation no longer fits resale price.
function M.initializeVehicleFromVanillaPrice(vehicle, randomAmplitude)
    local ok, condition = M.initializeVehicleFromHistory(vehicle)
    return ok, condition, ok and vehicle:getSellPrice() or nil, ADS_Components.getConfiguredVehiclePrice(vehicle)
end

local function getUEYModelAgeMonths(storeItem)
    if storeItem == nil then
        return nil, nil
    end

    pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
    local modelYear = storeItem.specs ~= nil and tonumber(storeItem.specs.year) or nil
    if modelYear == nil or modelYear ~= modelYear or modelYear < 1800 or modelYear > 3000 then
        return nil, nil
    end

    modelYear = math.floor(modelYear + 0.5)
    local ageYears = math.clamp(UEY_AGE_REFERENCE_YEAR - modelYear, 0, UEY_AGE_MAX_YEARS)
    return math.floor(ageYears * 12), modelYear
end

local function applyUEYModelAgeToVehicle(vehicle, item, storeItem)
    if vehicle == nil or item == nil then
        return false, false
    end

    storeItem = storeItem or (
        g_storeManager ~= nil
        and g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        or nil
    )
    local modelAgeMonths, modelYear = getUEYModelAgeMonths(storeItem)
    if modelAgeMonths == nil then
        return false, false
    end

    local itemAge = math.max(math.floor(tonumber(item.age) or 0), 0)
    local currentVehicleAge = math.max(math.floor(tonumber(vehicle.age) or 0), 0)
    local isLegacyUnappliedAge = itemAge == modelAgeMonths and currentVehicleAge == 0
    local isAgeRelatedItem = item.adsAgeRelatedProfile == true or isLegacyUnappliedAge
    if not isAgeRelatedItem then
        return false, false
    end

    local ageChanged = itemAge ~= modelAgeMonths or currentVehicleAge ~= modelAgeMonths
    item.adsAgeRelatedProfile = true
    item.age = modelAgeMonths
    vehicle.age = modelAgeMonths

    if ageChanged then
        log_dbg(string.format(
            "[UEY][%s] Applied model age to '%s': modelYear=%d vehicleAgeMonths=%d priceAgeMonths=0",
            UEY_AGE_RELATED_QUALITY,
            vehicle:getFullName(),
            modelYear,
            modelAgeMonths
        ))
    end
    return true, ageChanged
end

-- ==========================================================
--                        UEY AGE PROFILE
-- ==========================================================

function M.applyUEYAgeRelatedProfile(inventory, item)
    if item == nil
            or inventory == nil
            or inventory.config == nil
            or inventory.config.quality ~= UEY_AGE_RELATED_QUALITY
            or g_storeManager == nil then
        return false
    end

    local storeItem = g_storeManager:getItemByXMLFilename(item.xmlFilename)
    if storeItem == nil then
        log_dbg(string.format(
            "[UEY][%s] Keeping MEDIUM fallback for '%s': store item was not found",
            UEY_AGE_RELATED_QUALITY,
            tostring(item.xmlFilename)
        ))
        return false
    end

    pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
    -- No vehicle exists yet. Check the motor UEY picked, since a single
    -- store item can offer both combustion and electric configurations.
    if storeItem.specs ~= nil and storeItem.specs.fuel ~= nil then
        local ok, charge = pcall(Motorized.getSpecValueFuel, storeItem, nil, item.configurations,
            FillType.ELECTRICCHARGE, true)
        if not ok or charge ~= nil then return false end
    end
    local modelYear = storeItem.specs ~= nil and tonumber(storeItem.specs.year) or nil
    if modelYear == nil or modelYear ~= modelYear or modelYear < 1800 or modelYear > 3000 then
        log_dbg(string.format(
            "[UEY][%s] Keeping MEDIUM fallback for '%s': Vehicle Years model year is unavailable or invalid (%s)",
            UEY_AGE_RELATED_QUALITY,
            tostring(storeItem.name or item.xmlFilename),
            tostring(modelYear)
        ))
        return false
    end
    modelYear = math.floor(modelYear + 0.5)

    local configurations = item.configurations or {}
    local configuredPrice = tonumber(StoreItemUtil.getDefaultPrice(storeItem, configurations))
        or tonumber(storeItem.price)
        or 0
    if configuredPrice <= 0 then
        log_dbg(string.format(
            "[UEY][%s] Keeping MEDIUM fallback for '%s': configured price is invalid",
            UEY_AGE_RELATED_QUALITY,
            tostring(storeItem.name or item.xmlFilename)
        ))
        return false
    end

    local oldAge = math.max(tonumber(item.age) or 1, 1)
    local oldOperatingTime = math.max(tonumber(item.operatingTime) or 0, 0)
    local oldHours = oldOperatingTime / (60 * 60 * 1000)
    local oldDamage = math.clamp(tonumber(item.damage) or 0, 0, 1)
    local oldWear = math.clamp(tonumber(item.wear) or 0, 0, 1)
    local oldPrice = math.max(tonumber(item.price) or 1, 1)
    local oldMinPrice = math.clamp(tonumber(item.minPrice) or oldPrice, 1, oldPrice)

    local oldRepairPrice = 0
    local oldRepaintPrice = 0
    if Wearable ~= nil then
        oldRepairPrice = math.max(tonumber(Wearable.calculateRepairPrice(configuredPrice, oldDamage)) or 0, 0)
        oldRepaintPrice = math.max(tonumber(Wearable.calculateRepaintPrice(configuredPrice, oldWear)) or 0, 0)
    end

    local oldBasePrice = configuredPrice
    if Vehicle ~= nil and Vehicle.calculateSellPrice ~= nil then
        oldBasePrice = Vehicle.calculateSellPrice(
            storeItem,
            0,
            oldOperatingTime,
            configuredPrice,
            oldRepairPrice,
            oldRepaintPrice
        )
    end
    oldBasePrice = math.max(tonumber(oldBasePrice) or configuredPrice, 1)

    local priceRandomFactor = math.clamp(
        oldPrice / oldBasePrice,
        UEY_PRICE_RANDOM_MIN,
        UEY_PRICE_RANDOM_MAX
    )
    local barterFactor = math.clamp(
        oldMinPrice / oldPrice,
        UEY_BARTER_FACTOR_MIN,
        UEY_BARTER_FACTOR_MAX
    )

    local ageYears = math.clamp(UEY_AGE_REFERENCE_YEAR - modelYear, 0, UEY_AGE_MAX_YEARS)
    local centeredRoll = (math.random() + math.random()) * 0.5
    local hoursPerYear = UEY_AGE_MIN_HOURS_PER_YEAR
        + centeredRoll * (UEY_AGE_MAX_HOURS_PER_YEAR - UEY_AGE_MIN_HOURS_PER_YEAR)

    local referenceHours
    if ageYears <= 0 then
        referenceHours = UEY_AGE_CURRENT_YEAR_MIN_HOURS
            + math.random() * (UEY_AGE_CURRENT_YEAR_MAX_HOURS - UEY_AGE_CURRENT_YEAR_MIN_HOURS)
    else
        referenceHours = math.min(ageYears * hoursPerYear, UEY_AGE_MAX_REFERENCE_HOURS)
    end

    local usageRatio = math.clamp(referenceHours / UEY_AGE_MAX_REFERENCE_HOURS, 0, 1)
    local ageRatio = math.clamp(ageYears / UEY_AGE_MAX_YEARS, 0, 1)
    local damage = math.clamp(
        0.015 + usageRatio * 0.50 + ageRatio * 0.12 + getUEYCenteredRandom(0.08),
        0,
        0.75
    )
    local wear = math.clamp(
        0.01 + usageRatio * 0.68 + ageRatio * 0.18 + getUEYCenteredRandom(0.12),
        0,
        1
    )

    local age = math.floor(ageYears * 12)
    local operatingTime = referenceHours * 60 * 60 * 1000
    local numOwners = math.max(1, math.floor(referenceHours / 25) + math.random(-1, 1))

    local repairPrice = 0
    local repaintPrice = 0
    if Wearable ~= nil then
        repairPrice = math.max(tonumber(Wearable.calculateRepairPrice(configuredPrice, damage)) or 0, 0)
        repaintPrice = math.max(tonumber(Wearable.calculateRepaintPrice(configuredPrice, wear)) or 0, 0)
    end

    local newBasePrice = configuredPrice
    if Vehicle ~= nil and Vehicle.calculateSellPrice ~= nil then
        newBasePrice = Vehicle.calculateSellPrice(
            storeItem,
            0,
            operatingTime,
            configuredPrice,
            repairPrice,
            repaintPrice
        )
    end
    newBasePrice = math.max(tonumber(newBasePrice) or configuredPrice, 1)

    local newPrice = math.max(1, math.floor(newBasePrice * priceRandomFactor))
    local newMinPrice = math.max(1, math.floor(newPrice * barterFactor))

    item.age = age
    item.operatingTime = operatingTime
    item.damage = damage
    item.wear = wear
    item.numOwners = numOwners
    item.price = newPrice
    item.minPrice = math.min(newMinPrice, newPrice)
    item.adsAgeRelatedProfile = true

    log_dbg(string.format(
        "[UEY][%s] '%s': modelYear=%d ageYears=%.2f centeredRoll=%.4f hoursPerYear=%.3f referenceHours=%.3f damage=%.4f wear=%.4f owners=%d",
        UEY_AGE_RELATED_QUALITY,
        tostring(storeItem.name or item.xmlFilename),
        modelYear,
        ageYears,
        centeredRoll,
        hoursPerYear,
        referenceHours,
        damage,
        wear,
        numOwners
    ))
    log_dbg(string.format(
        "[UEY][%s] Price '%s': configured=%.2f oldItemAge=%d priceAge=0 oldHours=%.3f oldBase=%.2f oldPrice=%.2f oldMin=%.2f priceFactor=%.6f barterFactor=%.6f vehicleAge=%d newHours=%.3f repair=%.2f repaint=%.2f newBase=%.2f newPrice=%d newMin=%d",
        UEY_AGE_RELATED_QUALITY,
        tostring(storeItem.name or item.xmlFilename),
        configuredPrice,
        oldAge,
        oldHours,
        oldBasePrice,
        oldPrice,
        oldMinPrice,
        priceRandomFactor,
        barterFactor,
        age,
        referenceHours,
        repairPrice,
        repaintPrice,
        newBasePrice,
        newPrice,
        item.minPrice
    ))
    return true
end

-- ==========================================================
--                        SERVICE BASELINES
-- ==========================================================

local function setUEYBatteryFullyCharged(vehicle, reason)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or spec == nil or not vehicle.isServer then
        return false
    end

    local success, effectiveCapacityAh, batteryHealth = ADS_Electrical.setFullyCharged(vehicle)
    if not success then
        return false
    end

    log_dbg(string.format(
        "[UEY] Battery charged '%s': reason=%s soc=%.4f chargeAh=%.4f effectiveCapacityAh=%.4f health=%.4f",
        vehicle:getFullName(),
        tostring(reason or "INITIALIZATION"),
        spec.batterySoc,
        spec.batteryChargeAh,
        effectiveCapacityAh,
        batteryHealth
    ))
    return true
end

local function resetUEYServiceBaseline(vehicle, reason)
    local spec, isImplement = getUsedVehicleSpec(vehicle)
    if vehicle == nil or spec == nil or not vehicle.isServer then
        return false
    end

    local initialEntry = ADS_Maintenance.resetLogWithBaseline(vehicle)
    if initialEntry == nil then
        return false
    end

    spec.ueyServiceBaselineVersion = UEY_SERVICE_BASELINE_VERSION

    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)
    ADS_LogEntrySyncEvent.replaceOnClients(vehicle, initialEntry)

    local hoursSinceMaintenance = (not isImplement and vehicle.getServiceIntervalElapsedHours ~= nil)
        and vehicle:getServiceIntervalElapsedHours() or 0
    local maintenanceInterval = (not isImplement and vehicle.getServiceInterval ~= nil)
        and vehicle:getServiceInterval() or 0
    local intervalRatio = maintenanceInterval > 0 and hoursSinceMaintenance / maintenanceInterval or 0
    local rawOpTime = spec.realOperatingTime
        or (vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime())
        or vehicle.operatingTime or 0
    log_dbg(string.format(
        "[UEY] Maintenance baseline '%s': reason=%s operatingHours=%.3f hoursSinceMaintenance=%.3f interval=%.3f ratio=%.4f version=%d",
        vehicle:getFullName(),
        tostring(reason or "INITIALIZATION"),
        (tonumber(rawOpTime) or 0) / (60 * 60 * 1000),
        hoursSinceMaintenance,
        maintenanceInterval,
        intervalRatio,
        spec.ueyServiceBaselineVersion
    ))
    return true
end

local function resetRedTapeServiceBaseline(vehicle)
    local spec = getUsedVehicleSpec(vehicle)
    if vehicle == nil or spec == nil or not vehicle.isServer then
        return false
    end

    local initialEntry = ADS_Maintenance.resetLogWithBaseline(vehicle)
    if initialEntry == nil then
        return false
    end

    if vehicle.getIsSynchronized ~= nil and vehicle:getIsSynchronized() then
        ADS_LogEntrySyncEvent.replaceOnClients(vehicle, initialEntry)
    end
    return true
end

local function getRedTapeOperatingHoursRange(lifespanScale)
    local scale = math.max(tonumber(lifespanScale) or 1, 0.000001)
    local minHours = RED_TAPE_BASE_MIN_HOURS * scale
        + RED_TAPE_BASE_MIN_HOURS * math.max(scale - 1, 0)
    local maxHours = RED_TAPE_BASE_MAX_HOURS * scale
    return math.min(minHours, maxHours), math.max(minHours, maxHours)
end

local function hasInitializedADSCondition(spec)
    if math.abs((tonumber(spec.conditionLevel) or 1) - 1) > 0.0001 then
        return true
    end

    for _, componentState in pairs(spec.components or {}) do
        if type(componentState) == "table"
                and math.abs((tonumber(componentState.resource) or 1) - 1) > 0.0001 then
            return true
        end
    end
    return false
end

-- ==========================================================
--                        REDTAPE INITIALIZATION
-- ==========================================================

function M.initializeRedTapeVehicle(vehicle, scheme, allowLoadedStateMigration)
    local supported, spec, isImplement = isSupportedUsedVehicle(vehicle)
    if not supported
            or spec.redTapeInitialized == true
            or not vehicle.isServer then
        return false
    end

    local activeScheme = scheme or M.getRedTapeScheme(vehicle)
    if activeScheme == nil then
        return false
    end
    if type(activeScheme.isSchemeVehicle) == "function"
            and not activeScheme:isSchemeVehicle(vehicle) then
        return false
    end
    if #ADS_Components.getApplicableComponents(vehicle) == 0 then return false end

    local lifespanScale = getADSLifespanScale()
    local currentOperatingTime = math.max(tonumber(
        vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or vehicle.operatingTime
    ) or 0, 0)

    if allowLoadedStateMigration == true
            and spec._hasLoadedADSState == true
            and hasInitializedADSCondition(spec) then
        spec.redTapeInitialized = true
        spec.redTapeReferenceOperatingTime = currentOperatingTime / lifespanScale
        spec.redTapeLifespanScale = lifespanScale
        log_dbg(string.format(
            "[RedTape] Preserved loaded ADS state for '%s': actualHours=%.3f referenceHours=%.3f lifespanScale=%.4f.",
            vehicle:getFullName(),
            currentOperatingTime / (60 * 60 * 1000),
            spec.redTapeReferenceOperatingTime / (60 * 60 * 1000),
            lifespanScale
        ))
        return false
    end

    local minHours, maxHours = getRedTapeOperatingHoursRange(lifespanScale)
    local actualOperatingHours
    if allowLoadedStateMigration == true and currentOperatingTime > 1000 then
        actualOperatingHours = currentOperatingTime / (60 * 60 * 1000)
    else
        actualOperatingHours = minHours + math.random() * (maxHours - minHours)
    end

    local actualOperatingTime = actualOperatingHours * 60 * 60 * 1000
    local referenceOperatingTime = actualOperatingTime / lifespanScale
    local referenceOperatingHours = referenceOperatingTime / (60 * 60 * 1000)

    if isImplement then
        if vehicle.setOperatingTime ~= nil then
            vehicle:setOperatingTime(actualOperatingTime, false)
        end
    else
        ADS_VehicleState.setTrackedOperatingTime(vehicle, actualOperatingTime, false)
    end

    spec.redTapeInitialized = true
    spec.redTapeReferenceOperatingTime = referenceOperatingTime
    spec.redTapeLifespanScale = lifespanScale
    if not isImplement then
        ADS_VehicleProfile.refresh(vehicle, true)
    end

    local _, targetCondition = M.initializeVehicleFromHistory(vehicle,
        {pattern = "normal", allowFailures = false, freshService = true})
    resetRedTapeServiceBaseline(vehicle)
    spec.redTapeServiceBaselineVersion = RED_TAPE_SERVICE_BASELINE_VERSION

    if not isImplement and ADS_VehicleState ~= nil and ADS_VehicleState.markDirty ~= nil then
        ADS_VehicleState.markDirty(vehicle)
    end
    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)

    log_dbg(string.format(
        "[RedTape] Initialized '%s': scheme=%s lifespan=%.1fh range=%.3f-%.3fh actualHours=%.3f referenceHours=%.3f generatedCondition=%.4f actualCondition=%.4f.",
        vehicle:getFullName(),
        tostring(activeScheme.schemeIndex or activeScheme.id or "unknown"),
        RED_TAPE_REFERENCE_LIFESPAN * lifespanScale,
        minHours,
        maxHours,
        actualOperatingHours,
        referenceOperatingHours,
        tonumber(targetCondition) or 1,
        tonumber(spec.conditionLevel) or 1
    ))
    return true, targetCondition
end

-- Older initializations left the service origin at hour zero, so the whole
-- delivery odometer counted as unserviced time and demo vehicles arrived
-- overdue. Delivery hours are always positive, so an origin still at or below
-- zero was never moved by a service or a manual reset: it goes to delivery.
function M.migrateRedTapeServiceBaseline(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil
            or spec == nil
            or not vehicle.isServer
            or spec.redTapeInitialized ~= true
            or (tonumber(spec.redTapeServiceBaselineVersion) or 0) >= RED_TAPE_SERVICE_BASELINE_VERSION then
        return false
    end

    spec.redTapeServiceBaselineVersion = RED_TAPE_SERVICE_BASELINE_VERSION
    local previousOriginHours = ADS_Maintenance.getServiceIntervalResetOperatingHours(vehicle)
    if previousOriginHours > 0.0001 then
        return false
    end

    local currentHours = ADS_Utils.getOperatingHours(vehicle)
    local deliveryHours = math.clamp(
        (tonumber(spec.redTapeReferenceOperatingTime) or 0)
            * (tonumber(spec.redTapeLifespanScale) or 1)
            / (60 * 60 * 1000),
        0,
        currentHours
    )
    if deliveryHours <= 0 then
        return false
    end

    ADS_Maintenance.applyServiceIntervalState(
        vehicle,
        ADS_Maintenance.getServiceInterval(vehicle),
        deliveryHours
    )
    ADS_Maintenance.raiseDirty(vehicle)

    log_dbg(string.format(
        "[RedTape] Migrated service baseline '%s': origin %.3fh -> %.3fh, currentHours=%.3f elapsed=%.3f interval=%.3f.",
        vehicle:getFullName(),
        previousOriginHours,
        deliveryHours,
        currentHours,
        ADS_Maintenance.getServiceIntervalElapsedHours(vehicle),
        ADS_Maintenance.getServiceInterval(vehicle)
    ))
    return true
end

-- ==========================================================
--                        UEY PLAYER SALES
-- ==========================================================

local function withUEYSaleAppraisal(vehicle, operation, ...)
    if not isSupportedUsedVehicle(vehicle)
            or Vehicle == nil or Vehicle.calculateSellPrice == nil then
        return operation(...)
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        return operation(...)
    end

    -- UEY calls the game's static formula directly. Substitute only the
    -- targeted valuation and restore it before UEY continues the transaction.
    local calculateSellPrice = Vehicle.calculateSellPrice
    Vehicle.calculateSellPrice = function(item, ...)
        if item == storeItem then
            Vehicle.calculateSellPrice = calculateSellPrice
            local appraisal = ADS_Components.getSellPrice(vehicle, function() return nil end)
            if appraisal ~= nil then return appraisal end
        end
        return calculateSellPrice(item, ...)
    end

    local ok, result = pcall(operation, ...)
    Vehicle.calculateSellPrice = calculateSellPrice
    if not ok then error(result, 0) end
    return result
end

function M.installUEYPlayerSalePricing(uey)
    local dialog = uey.SellBarterDialog
    local inventory = uey.YardInventory
    local saleEvent = uey.VehicleSoldEvent
    if type(dialog) ~= "table" or type(dialog.getBaseValue) ~= "function"
            or type(inventory) ~= "table" or type(inventory.createItemFromVehicle) ~= "function"
            or type(saleEvent) ~= "table" or type(saleEvent.run) ~= "function" then
        return false
    end

    local getBaseValue = dialog.getBaseValue
    dialog.getBaseValue = function(vehicle)
        return withUEYSaleAppraisal(vehicle, getBaseValue, vehicle)
    end

    local createItemFromVehicle = inventory.createItemFromVehicle
    inventory.createItemFromVehicle = function(self, vehicle, purchasePrice)
        return withUEYSaleAppraisal(vehicle, createItemFromVehicle, self, vehicle, purchasePrice)
    end

    local runSaleEvent = saleEvent.run
    saleEvent.run = function(self, connection)
        if connection:getIsServer() then
            return runSaleEvent(self, connection)
        end
        local vehicle = NetworkUtil.getObject(self.vehicleId)
        return withUEYSaleAppraisal(vehicle, runSaleEvent, self, connection)
    end
    return true
end

-- ==========================================================
--                        UEY INITIALIZATION
-- ==========================================================

function M.setUEYItemPrices(vehicle, item, price, minPrice)
    local priceChanged = item.price ~= price
    item.price = price
    item.minPrice = minPrice
    if not priceChanged then return end

    -- UEY can render its price plate before ADS values the spawned vehicle.
    local environment = type(FS25_UsedEquipmentYards) == "table" and FS25_UsedEquipmentYards or nil
    local renderer = environment ~= nil and environment.PriceTagRenderer or nil
    if renderer ~= nil and renderer.tags ~= nil and renderer.tags[vehicle] ~= nil
            and renderer.removeTag ~= nil and renderer.addTag ~= nil then
        renderer.removeTag(vehicle)
        renderer.addTag(vehicle, item)
    end
end

local function getUEYListingPrices(item, appraisal, priceFactor, barterFactor)
    if item.adsNewListing then
        local pricing = ADS_Config.UEY_PRICING
        local roll = math.random()
        if roll < pricing.DEAL_CHANCE then
            local ratio = pricing.DEAL_MIN_PRICE_RATIO
                + math.random() * (pricing.DEAL_MAX_PRICE_RATIO - pricing.DEAL_MIN_PRICE_RATIO)
            local price = math.max(math.floor(appraisal * ratio), 1)
            local minPrice = math.max(
                math.ceil(price * (1 - pricing.DEAL_MAX_BARTER_DISCOUNT)),
                math.floor(appraisal * pricing.DEAL_MIN_PRICE_RATIO)
            )
            return price, minPrice, "DEAL"
        end
        if roll < pricing.DEAL_CHANCE + pricing.OVERPRICED_CHANCE then
            local ratio = pricing.OVERPRICED_MIN_PRICE_RATIO
                + math.random() * (pricing.OVERPRICED_MAX_PRICE_RATIO - pricing.OVERPRICED_MIN_PRICE_RATIO)
            local price = math.max(math.floor(appraisal * ratio), 1)
            return price, math.ceil(price * (1 - pricing.OVERPRICED_MAX_BARTER_DISCOUNT)), "OVERPRICED"
        end
    end

    local price = math.max(math.floor(appraisal * priceFactor), 1)
    local minPrice = math.clamp(math.floor(appraisal * priceFactor * barterFactor), 1, price)
    return price, minPrice, "STANDARD"
end

local function initializeUEYVehicle(vehicle, item)
    local supported, spec, isImplement = isSupportedUsedVehicle(vehicle)
    if not supported or item == nil or spec.UEYItem == true or not vehicle.isServer then
        return false
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        log_dbg("[UEY] Initialization skipped: store item not found for", vehicle:getFullName())
        return false
    end

    pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
    if not isImplement then
        ADS_VehicleProfile.refresh(vehicle, true)
    end
    if #ADS_Components.getApplicableComponents(vehicle) == 0 then return false end

    local configurations = item.configurations or vehicle.configurations or {}
    local configuredPrice = tonumber(StoreItemUtil.getDefaultPrice(storeItem, configurations))
    if configuredPrice == nil or configuredPrice <= 0 then
        configuredPrice = tonumber(vehicle:getPrice()) or tonumber(storeItem.price) or 0
    end
    if configuredPrice <= 0 then
        log_dbg("[UEY] Initialization skipped: configured price is invalid for", vehicle:getFullName())
        return false
    end

    applyUEYModelAgeToVehicle(vehicle, item, storeItem)
    local referenceOperatingTime = math.max(tonumber(item.operatingTime) or 0, 0)
    local referenceOperatingHours = referenceOperatingTime / (60 * 60 * 1000)
    local vehicleAge = math.max(tonumber(vehicle.age) or tonumber(item.age) or 0, 0)
    local priceAge = 0
    local damage = math.clamp(tonumber(item.damage) or 0, 0, 1)
    local wear = math.clamp(tonumber(item.wear) or 0, 0, 1)
    local originalPrice = math.max(tonumber(item.price) or 1, 1)
    local originalMinPrice = math.clamp(tonumber(item.minPrice) or originalPrice, 1, originalPrice)

    local repairPrice = 0
    local repaintPrice = 0
    if Wearable ~= nil then
        repairPrice = math.max(tonumber(Wearable.calculateRepairPrice(configuredPrice, damage)) or 0, 0)
        repaintPrice = math.max(tonumber(Wearable.calculateRepaintPrice(configuredPrice, wear)) or 0, 0)
    end

    local ueyBasePrice = configuredPrice
    if Vehicle ~= nil and Vehicle.calculateSellPrice ~= nil then
        ueyBasePrice = Vehicle.calculateSellPrice(
            storeItem,
            priceAge,
            referenceOperatingTime,
            configuredPrice,
            repairPrice,
            repaintPrice
        )
    end
    ueyBasePrice = math.max(tonumber(ueyBasePrice) or configuredPrice, 1)

    local rawPriceRandomFactor = originalPrice / ueyBasePrice
    local priceRandomFactor = math.clamp(rawPriceRandomFactor, UEY_PRICE_RANDOM_MIN, UEY_PRICE_RANDOM_MAX)
    local rawBarterFactor = originalMinPrice / originalPrice
    local barterFactor = math.clamp(rawBarterFactor, UEY_BARTER_FACTOR_MIN, UEY_BARTER_FACTOR_MAX)

    local lifespanScale = getADSLifespanScale()
    local scaledOperatingTime = referenceOperatingTime * lifespanScale

    spec.UEYItem = true
    spec.ueyReferenceOperatingTime = referenceOperatingTime
    spec.ueyLifespanScale = lifespanScale
    spec.ueyInitialRepairPrice = repairPrice

    item.operatingTime = scaledOperatingTime
    if isImplement then
        if vehicle.setOperatingTime ~= nil then
            vehicle:setOperatingTime(scaledOperatingTime, false)
        end
    else
        ADS_VehicleState.setTrackedOperatingTime(vehicle, scaledOperatingTime, false)
    end

    local _, targetCondition = M.initializeVehicleFromHistory(vehicle, {
        damageAmount = math.max(
            vehicle.getDamageAmount ~= nil and (tonumber(vehicle:getDamageAmount()) or 0) or 0,
            tonumber(item.damage) or 0
        )
    })
    if not isImplement then
        setUEYBatteryFullyCharged(vehicle, "INITIALIZATION")
    end
    resetUEYServiceBaseline(vehicle, "INITIALIZATION")

    local adsBasePrice = math.max(tonumber(vehicle:getSellPrice()) or 1, 1)

    local newPrice, newMinPrice, offerType = getUEYListingPrices(item, adsBasePrice, priceRandomFactor, barterFactor)
    item.adsNewListing = nil

    local directSellMultiplier = 1
    if EconomyManager ~= nil then
        directSellMultiplier = math.max(tonumber(EconomyManager.DIRECT_SELL_MULTIPLIER) or 1, 0)
    end
    local actualVehiclePrice = math.max(tonumber(vehicle:getPrice()) or configuredPrice, 1)
    local immediateShopPrice = math.min(
        math.floor(adsBasePrice * directSellMultiplier),
        math.floor(actualVehiclePrice)
    )
    immediateShopPrice = math.max(immediateShopPrice, 1)

    local immediateResaleDifference = immediateShopPrice - newMinPrice

    M.setUEYItemPrices(vehicle, item, newPrice, newMinPrice)

    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)
    ADS_UEYItemSyncEvent.sendToClients(vehicle, item)

    log_dbg(string.format(
        "[UEY] Initialized '%s': referenceHours=%.3f scaledHours=%.3f lifespanScale=%.4f vehicleAge=%.2f priceAge=%d damage=%.4f wear=%.4f",
        vehicle:getFullName(),
        referenceOperatingHours,
        scaledOperatingTime / (60 * 60 * 1000),
        lifespanScale,
        vehicleAge,
        priceAge,
        damage,
        wear
    ))
    log_dbg(string.format(
        "[UEY] Vanilla pricing: configured=%.2f repair=%.2f repaint=%.2f base=%.2f originalPrice=%.2f originalMin=%.2f priceFactor=%.6f(raw %.6f) barterFactor=%.6f(raw %.6f)",
        configuredPrice,
        repairPrice,
        repaintPrice,
        ueyBasePrice,
        originalPrice,
        originalMinPrice,
        priceRandomFactor,
        rawPriceRandomFactor,
        barterFactor,
        rawBarterFactor
    ))
    log_dbg(string.format(
        "[UEY] ADS pricing: nativeOfferBase=%.2f generatedCondition=%.4f actualCondition=%.4f adsBase=%.2f directSell=%.2f offer=%s finalPrice=%d finalMin=%d immediateResaleDifference=%.2f immediateResaleProfitPossible=%s",
        ueyBasePrice,
        targetCondition,
        tonumber(spec.conditionLevel) or 0,
        adsBasePrice,
        immediateShopPrice,
        offerType,
        newPrice,
        newMinPrice,
        immediateResaleDifference,
        tostring(immediateResaleDifference > 0)
    ))

    return true, targetCondition
end

function M.initializeUEYItem(vehicle, item)
    local spec, isImplement = getUsedVehicleSpec(vehicle)
    if vehicle == nil or spec == nil or item == nil then
        return false
    end

    if not isImplement and AdvancedDamageSystem ~= nil and AdvancedDamageSystem.refreshVehicleExclusionCapabilities ~= nil then
        AdvancedDamageSystem.refreshVehicleExclusionCapabilities(vehicle)
        -- Legacy UEY stock must also skip the age, battery and service migration below.
        if AdvancedDamageSystem.getIsElectricVehicle(vehicle) then return false end
    end
    if isImplement and not isSupportedUsedVehicle(vehicle) then
        return false
    end
    if not vehicle.isServer then
        return false
    end

    if spec.UEYItem == true then
        local _, ageChanged = applyUEYModelAgeToVehicle(vehicle, item)
        if not isImplement then
            setUEYBatteryFullyCharged(vehicle, "LOT_LOAD")
        end
        if ageChanged then
            ADS_UEYItemSyncEvent.sendToClients(vehicle, item)
        end
        if (tonumber(spec.ueyServiceBaselineVersion) or 0) < UEY_SERVICE_BASELINE_VERSION then
            return resetUEYServiceBaseline(vehicle, "LEGACY_MIGRATION")
        end
        return false
    end

    local itemOperatingTime = math.max(tonumber(item.operatingTime) or 0, 0)
    local vehicleOperatingTime = math.max(tonumber(
        vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or vehicle.operatingTime
    ) or 0, 0)
    local hasBlockedLegacyUEYHours = spec._hasLoadedADSState
        and itemOperatingTime > 1000
        and vehicleOperatingTime <= 1000
        and math.abs((tonumber(spec.conditionLevel) or 1) - 1.0) < 0.0001
    local isExcludedByDefault = isImplement
        or (AdvancedDamageSystem ~= nil and AdvancedDamageSystem.getIsVehicleExcludedByDefault ~= nil
            and AdvancedDamageSystem.getIsVehicleExcludedByDefault(vehicle))
    local hasLegacyGeneratedUEYState = spec._hasLoadedADSState
        and not isExcludedByDefault
        and itemOperatingTime > 1000
        and math.max(tonumber(item.damage) or 0, 0) > 0.000001

    if spec._hasLoadedADSState and not hasBlockedLegacyUEYHours and not hasLegacyGeneratedUEYState then
        log_dbg(string.format(
            "[UEY] Skipped special initialization for '%s': existing ADS state was loaded (player-sold or legacy yard vehicle).",
            vehicle:getFullName()
        ))
        return false
    end

    if hasBlockedLegacyUEYHours then
        log_dbg(string.format(
            "[UEY] Recovering previously blocked UEY hours for '%s': vehicle=%.3fh item=%.3fh.",
            vehicle:getFullName(),
            vehicleOperatingTime / (60 * 60 * 1000),
            itemOperatingTime / (60 * 60 * 1000)
        ))
    elseif hasLegacyGeneratedUEYState then
        log_dbg(string.format(
            "[UEY] Migrating legacy generated lot '%s': referenceHours=%.3f damage=%.4f.",
            vehicle:getFullName(),
            itemOperatingTime / (60 * 60 * 1000),
            math.max(tonumber(item.damage) or 0, 0)
        ))
    end

    return initializeUEYVehicle(vehicle, item)
end

-- ==========================================================
--                        REINITIALIZATION
-- ==========================================================

local function getVehicleReinitializationBlockReason(vehicle)
    local spec, isImplement = getUsedVehicleSpec(vehicle)
    if vehicle == nil or spec == nil or vehicle.isDeleted == true then
        return "INVALID"
    end
    if not vehicle.isServer then
        return "SERVER_ONLY"
    end
    if isImplement then
        if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil
                and not ADS_ImplementState.isSupportedImplement(vehicle) then
            return "EXCLUDED"
        end
    elseif vehicle.getIsADSExcluded == nil or vehicle:getIsADSExcluded() then
        return "EXCLUDED"
    end

    local shopConfigPropertyState = VehiclePropertyState ~= nil and VehiclePropertyState.SHOP_CONFIG or nil
    if vehicle.propertyState == "SHOP_CONFIG"
            or (shopConfigPropertyState ~= nil and vehicle.propertyState == shopConfigPropertyState) then
        return "SHOP_CONFIG"
    end

    local isServiceActive = spec.currentState ~= AdvancedDamageSystem.STATUS.READY
        and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN
    if isServiceActive
            or spec.plannedState ~= AdvancedDamageSystem.STATUS.READY
            or (tonumber(spec.maintenanceTimer) or 0) > 0 then
        return "BUSY"
    end

    if spec.fieldInspection ~= nil and spec.fieldInspection.isActive == true then
        return "BUSY"
    end

    return nil
end

function M.reinitializeVehicle(vehicle, options)
    local blockReason = getVehicleReinitializationBlockReason(vehicle)
    if blockReason ~= nil then
        return false, nil, blockReason
    end

    local ok, targetCondition, reason, history = M.initializeVehicleFromHistory(vehicle, options)
    if not ok then
        return false, nil, reason or "INITIALIZATION_FAILED"
    end

    ADS_Maintenance.resetServiceState(vehicle)

    if vehicle.spec_enterable ~= nil and vehicle.spec_enterable.setIsTabbable ~= nil then
        vehicle.spec_enterable:setIsTabbable(true)
    end

    local initialEntry = ADS_Maintenance.resetLogWithBaseline(vehicle)

    if vehicle.updateConditionLevel ~= nil then
        vehicle:updateConditionLevel()
    elseif ADS_Components ~= nil and ADS_Components.updateConditionLevel ~= nil then
        ADS_Components.updateConditionLevel(vehicle)
    end
    if vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)

    if initialEntry ~= nil and ADS_LogEntrySyncEvent ~= nil and ADS_LogEntrySyncEvent.replaceOnClients ~= nil then
        ADS_LogEntrySyncEvent.replaceOnClients(vehicle, initialEntry)
    end

    local _, spec = isSupportedUsedVehicle(vehicle)
    return true, spec ~= nil and spec.conditionLevel or targetCondition, nil, history
end

-- ==========================================================
--                     FIRST SAVEGAME SETUP
-- ==========================================================

function M.beginInitialSetup()
    local mission = g_currentMission
    if mission == nil or not mission:getIsServer() then return end
    local firstSetup = ADS_Config.isFirstSetup()
    if firstSetup == false then return end
    local dedicated = ADS_Utils.isHeadlessServer()
    if not dedicated and not mission:getIsClient() then return end
    mission.adsInitialSetup = {
        vehicles = setmetatable({}, {__mode = "k"}), dedicated = dedicated, waitForPath = firstSetup == nil
    }
end

function M.canOfferManualStart()
    local mission = g_currentMission
    if mission == nil or not mission:getIsServer() or mission.missionInfo == nil
            or mission.missionInfo.automaticMotorStartEnabled ~= true then return false end
    -- Never make a host-only edit to a multiplayer game setting.
    return type(mission.setAutomaticMotorStartEnabled) == "function"
        or (SavegameSettingsEvent ~= nil and type(SavegameSettingsEvent.sendEvent) == "function")
        or (mission.missionDynamicInfo ~= nil and mission.missionDynamicInfo.isMultiplayer == false)
end

canReplayFirstHandover = function(vehicle, inputs, saving)
    if getVehicleReinitializationBlockReason(vehicle) ~= nil
            or (vehicle.propertyState ~= VehiclePropertyState.OWNED and vehicle.propertyState ~= VehiclePropertyState.LEASED)
            or ADS_Main.vehicles[vehicle.uniqueId] ~= vehicle or M.isVehicleForSale(vehicle) then return end
    local spec, isImplement = getUsedVehicleSpec(vehicle)
    -- An autosave during brief use must not consume the allowance.
    -- Never rebuild a live machine or an operating implement.
    if not saving then
        if isImplement then
            if ADS_ImplementState.isOperatingForSetup(vehicle) then return end
        elseif (vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted())
                or (vehicle.getIsOperating ~= nil and vehicle:getIsOperating()) then return end
    end
    -- Other players can keep working while the server waits for confirmation.
    if spec.serviceIntervalHours ~= inputs.serviceInterval
            or spec.serviceIntervalResetOperatingHours ~= inputs.serviceOrigin then return end
    local log = spec.maintenanceLog
    if (log ~= nil and (#log > 1 or (log[1] ~= nil and log[1].isVisible ~= false)))
            or spec.workOrder ~= nil or (spec.workshopSettlements ~= nil and next(spec.workshopSettlements) ~= nil) then
        return
    end
    local elapsed = getSetupRuntimeMs(vehicle, inputs)
    return elapsed >= 0 and elapsed <= ADS_Config.WELCOME.RUNTIME_GRACE_MINUTES * 60000
end

local function replayFirstHandover(vehicle, inputs)
    if canReplayFirstHandover(vehicle, inputs) then M.reinitializeVehicle(vehicle, inputs) end
end

function M.finishInitialSetup(setup, selection, initial)
    local mission = g_currentMission
    if setup == nil or mission == nil or mission.adsInitialSetup ~= setup or not mission:getIsServer() then return end
    -- A rejected network request cannot consume the server's pending setup.
    if not setup.dedicated then mission.adsInitialSetup = nil end
    if selection == nil then return end
    local life, rate = selection.vehicleLifespan, selection.consumablesWearMultiplier
    if not AdvancedDamageSystem.isFiniteNumber(life) or life < 40 or life > 50000
            or not AdvancedDamageSystem.isFiniteNumber(rate) or rate < 0.005 or rate > 5 then return end
    -- A second admin might have changed either value since the dialog opened.
    -- Preserve untouched fields just like the normal settings page does.
    local changes = {}
    if life ~= initial.vehicleLifespan and life ~= ADS_Config.COMPONENTS.VEHICLE_LIFESPAN then
        changes.vehicleLifespan = life
    end
    if math.abs(rate - initial.consumablesWearMultiplier) >= 0.000001
            and math.abs(rate - ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER) >= 0.000001 then
        changes.consumablesWearMultiplier = rate
    end
    local replayNeeded = next(changes) ~= nil or mission.adsSetupReplayRequired == true
    local stress = selection.systemStressGlobalMultiplier
    if stress ~= nil and stress ~= initial.systemStressGlobalMultiplier
            and stress ~= ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER then
        -- Only named frequencies can be selected here. An untouched custom
        -- value from the full settings page is preserved by the checks above.
        for _, multiplier in ipairs(ADS_Config.WELCOME.STRESS_MULTIPLIERS) do
            if stress == multiplier then changes.systemStressGlobalMultiplier = multiplier end
        end
        if changes.systemStressGlobalMultiplier == nil then return end
    end
    if setup.dedicated or mission.adsSetupWasPending then
        mission.adsSetupAwaitingSave = true
        mission.adsSetupReplayRequired = replayNeeded
    end
    mission.adsInitialSetup, mission.adsSetupWasPending = nil, nil
    -- Automatic starting is a native savegame option. It should never enter
    -- ADS shared defaults or cause a second generation of ownership history.
    if selection.disableAutostart == true and initial.offerManualStart and M.canOfferManualStart() then
        if mission.setAutomaticMotorStartEnabled ~= nil then
            mission:setAutomaticMotorStartEnabled(false)
        else
            mission.missionInfo.automaticMotorStartEnabled = false
            if SavegameSettingsEvent ~= nil and SavegameSettingsEvent.sendEvent ~= nil then
                SavegameSettingsEvent.sendEvent()
            end
        end
    end
    -- Use the ordinary server commit and replication paths. Do not send an
    -- all-vehicles reset request or modify a previously saved service log.
    if next(changes) ~= nil then ADS_SettingsChangeEvent.commit(changes) end
    -- Stress affects future operation, not the initial ownership history.
    if not replayNeeded then return end
    for vehicle, inputs in pairs(setup.vehicles) do
        local ok, detail = pcall(replayFirstHandover, vehicle, inputs)
        if not ok then
            Logging.warning("[ADS] Failed to apply first setup to %s: %s", tostring(vehicle.uniqueId), tostring(detail))
        end
    end
end

-- ==========================================================
--                  EXPLICIT FLEET REINITIALIZATION
-- ==========================================================

function M.reinitializeAllVehicles()
    if g_currentMission == nil or not g_currentMission:getIsServer()
            or ADS_Main == nil or ADS_Main.vehicles == nil then
        return 0, 0, 0
    end

    local reinitializedCount = 0
    local busyCount = 0
    local skippedCount = 0

    for _, vehicle in pairs(ADS_Main.vehicles) do
        if isSupportedUsedVehicle(vehicle) then
            local callOk, wasReinitialized, _, reason = pcall(M.reinitializeVehicle, vehicle)
            if callOk and wasReinitialized then
                reinitializedCount = reinitializedCount + 1
            elseif callOk and reason == "BUSY" then
                busyCount = busyCount + 1
            else
                skippedCount = skippedCount + 1
                if not callOk then
                    print(string.format(
                        "ADS Error: Failed to reinitialize a fleet vehicle: %s",
                        tostring(wasReinitialized)
                    ))
                end
            end
        end
    end

    return reinitializedCount, busyCount, skippedCount
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.installCompatibilityAliases()
    AdvancedDamageSystem.getUEYItem = M.getUEYItem
    AdvancedDamageSystem.getRedTapeScheme = M.getRedTapeScheme
    AdvancedDamageSystem.applyUEYAgeRelatedProfile = M.applyUEYAgeRelatedProfile
    AdvancedDamageSystem.initializeVehicleConditionFromVanillaPrice = M.initializeVehicleFromVanillaPrice
    AdvancedDamageSystem.initializeVehicleFromHistory = M.initializeVehicleFromHistory
    AdvancedDamageSystem.initializeRedTapeVehicle = M.initializeRedTapeVehicle
    AdvancedDamageSystem.initializeUEYItem = M.initializeUEYItem
    AdvancedDamageSystem.reinitializeVehicle = M.reinitializeVehicle
    AdvancedDamageSystem.reinitializeAllVehicles = M.reinitializeAllVehicles
end
