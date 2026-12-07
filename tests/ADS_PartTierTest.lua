-- Component tier balance: real installation rolls, resource life, load
-- failures, maintenance quotes and dealer warranty/defect discovery.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_PartTierTest.lua")

local function assertTrue(condition, message)
    if not condition then
        error(message)
    end
end

local function assertNear(actual, expected, tolerance, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

unpack = unpack or table.unpack
math.log10 = math.log10 or function(value) return math.log(value) / math.log(10) end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    WORKSHOP = {DEALER = "dealer", MOBILE = "mobile", OWN = "own", PLAYER = "player"},
    STATES = {TERRIBLE = "terrible", BAD = "bad", NORMAL = "normal", GOOD = "good", EXCELLENT = "excellent"},
    INSPECTION_TYPES = {STANDARD = "standard", VISUAL = "visual", COMPLETE = "complete"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value) or tonumber(fallback) or 0
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end,
    getVehicleCapability = function() return false end,
    getIsElectricVehicle = function() return false end
}

local engineLoad = 0
ADS_Factors = {
    get = function(_, factorId) return factorId == "engineLoad" and engineLoad or 0 end,
    getEventCount = function() return 0 end
}
ADS_VehiclePerformance = {
    ConditionRegistry = {},
    CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end,
    endEffectUpdateBatch = function() end,
    resolveEffectForComponent = function() return 1 end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end,
    raiseDirty = function() end,
    markDirty = function() end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Maintenance.lua")

local M = ADS_Components
local COMPONENT_ID = "cylinderPistonCranktrain"
local definition = M.getComponentDefinition(COMPONENT_ID)
local TIERS = {"OEM", "USED", "AFTERMARKET", "PREMIUM"}
for _, failureId in ipairs(definition.failureModes) do
    ADS_VehiclePerformance.ConditionRegistry[failureId] = {kind = "component"}
end
-- Isolate tier behavior from capability detection, effects and unrelated
-- components; the production update, install and failure paths stay intact.
M.isComponentActive = function() return true end
M.getApplicableComponents = function() return {definition} end
M.recalculateSystemResources = function() end
M.markDirty = function() end

local nextVehicleId = 0
local function makeVehicle(tier, defective)
    nextVehicleId = nextVehicleId + 1
    local vehicle = {
        isServer = true,
        age = 24,
        uniqueId = "part-tier-test-" .. tostring(nextVehicleId),
        spec_AdvancedDamageSystem = {
            reliability = 1,
            maintainability = 1,
            workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
            activeBreakdowns = {},
            components = {[COMPONENT_ID] = {
                resource = 1, stress = 0,
                partType = AdvancedDamageSystem.PART_TYPES[tier],
                defect = defective == true
            }}
        }
    }
    function vehicle:getIsADSExcluded() return false end
    function vehicle:getPrice() return 300000 end
    function vehicle:getConditionLevel() return 1 end
    function vehicle:getOperatingTime() return 0 end
    function vehicle:getActiveBreakdowns() return self.spec_AdvancedDamageSystem.activeBreakdowns end
    function vehicle:hasBreakdown(failureId) return self:getActiveBreakdowns()[failureId] ~= nil end
    function vehicle:addBreakdown(failureId, state)
        self:getActiveBreakdowns()[failureId] = state
        return true
    end
    function vehicle:removeBreakdown(...)
        for _, failureId in ipairs({...}) do self:getActiveBreakdowns()[failureId] = nil end
    end
    return vehicle
end

local function installWithRoll(tier, conditionRoll, defectRoll, options)
    local vehicle = makeVehicle(tier)
    local originalRandom = math.random
    local draws = 0
    math.random = function()
        draws = draws + 1
        return tier == "USED" and draws <= 2 and conditionRoll or defectRoll
    end
    local installed = M.replaceComponent(vehicle, COMPONENT_ID, AdvancedDamageSystem.PART_TYPES[tier], options)
    math.random = originalRandom
    assertTrue(installed, tier .. " installs successfully")
    return vehicle, M.getComponentState(vehicle, COMPONENT_ID), draws
end

-- Repairs and replacements must remove all faults of the serviced component
-- while preserving unrelated faults, including on a Lua 5.1 host.
for _, operation in ipairs({"repairComponent", "replaceComponent"}) do
    local vehicle = makeVehicle("OEM")
    local faults = vehicle:getActiveBreakdowns()
    faults.CYLINDER_PISTON_CRANKTRAIN_FAILURE = {componentId = COMPONENT_ID}
    faults.ENGINE_SEIZURE = {componentId = COMPONENT_ID}
    faults.RADIATOR_FAILURE = {componentId = "radiator"}
    assertTrue(M[operation](vehicle, COMPONENT_ID), operation .. " succeeds with active faults")
    assertTrue(not vehicle:hasBreakdown("CYLINDER_PISTON_CRANKTRAIN_FAILURE"),
        operation .. " clears the component fault")
    assertTrue(not vehicle:hasBreakdown("ENGINE_SEIZURE"), operation .. " clears the second fault")
    assertTrue(vehicle:hasBreakdown("RADIATOR_FAILURE"), operation .. " preserves unrelated faults")
end

-- ==========================================================
--                   INSTALLATION AND DEFECTS
-- ==========================================================

-- The factory can prepare an independent part before it has a vehicle or
-- package. It must not consume an installation-defect roll.
do
    local originalRandom = math.random
    math.random = function() error("new part state must not roll random values") end
    for _, tier in ipairs({"OEM", "AFTERMARKET", "PREMIUM"}) do
        local initial = M.createInitialPartState(tier)
        assertNear(initial.resource, 1, 0, tier .. " factory resource")
        assertNear(initial.stress, 0, 0, tier .. " factory stress")
        assertTrue(initial.defect == nil, "factory leaves defect to installation")
        initial.resource = 0.1
        assertNear(M.createInitialPartState(AdvancedDamageSystem.PART_TYPES[tier]).resource,
            1, 0, "part states do not share mutable tables")
    end
    local fallback = M.createInitialPartState("unknown")
    assertNear(fallback.resource, 1, 0, "unknown tier keeps OEM fallback")
    math.random = originalRandom

    local draws = 0
    local rolls = {0.1234, 0.8766}
    math.random = function()
        draws = draws + 1
        assertTrue(draws <= #rolls, "used factory must not roll a defect")
        return rolls[draws]
    end
    local initial = M.createInitialPartState("used")
    math.random = originalRandom
    assertNear(draws, 2, 0, "used factory rolls resource and stress only")
    assertNear(initial.resource, 0.549, 0.000001, "resource uses the first roll with existing rounding")
    assertNear(initial.stress, 0.438, 0.000001, "stress uses the second roll with existing rounding")
end

local defectChances = {USED = 0.06, AFTERMARKET = 0.05, OEM = 0.02, PREMIUM = 0.005}
for _, tier in ipairs(TIERS) do
    local vehicle, state, draws = installWithRoll(tier, 0.5, defectChances[tier] - 0.000001)
    assertNear(draws, tier == "USED" and 3 or 1, 0, tier .. " preserves installation random draw count")
    assertTrue(M.isComponentDefective(vehicle, COMPONENT_ID), tier .. " rolls a defect below its chance")
    vehicle, state = installWithRoll(tier, 0.5, defectChances[tier])
    assertTrue(not M.isComponentDefective(vehicle, COMPONENT_ID), tier .. " does not roll at the chance boundary")
    assertTrue(state.partType == AdvancedDamageSystem.PART_TYPES[tier == "USED" and "OEM" or tier],
        tier .. " stores the installed quality, with used parts becoming OEM")
    if tier == "USED" then
        assertNear(state.resource, 0.70, 0.000001, "midpoint used part resource")
        assertNear(state.stress, 0.25, 0.000001, "midpoint used part stress")
    else
        assertNear(state.resource, 1, 0, tier .. " starts new")
        assertNear(state.stress, 0, 0, tier .. " starts without stress")
    end
end
for _, case in ipairs({{roll = 0, resource = 0.5, stress = 0}, {roll = 1, resource = 0.9, stress = 0.5}}) do
    local _, state = installWithRoll("USED", case.roll, 1)
    assertNear(state.resource, case.resource, 0.000001, "used resource boundary")
    assertNear(state.stress, case.stress, 0.000001, "used stress boundary")
end
for _, tier in ipairs(TIERS) do
    local chance = defectChances[tier] * 0.5
    local vehicle = installWithRoll(tier, 0.5, chance - 0.000001, {defectMultiplier = 0.5})
    assertTrue(M.isComponentDefective(vehicle, COMPONENT_ID), tier .. " keeps workshop defect multiplier")
    vehicle = installWithRoll(tier, 0.5, chance, {defectMultiplier = 0.5})
    assertTrue(not M.isComponentDefective(vehicle, COMPONENT_ID), tier .. " keeps scaled defect chance boundary")
end

-- ==========================================================
--                      BOXED INSTALLATION
-- ==========================================================

-- A supplied box condition bypasses only the condition rolls, keeping the
-- installation defect and its workshop multiplier for every tier.
do
    for _, tier in ipairs(TIERS) do
        local source = {resource = 0.83, stress = 0.298, defect = true}
        local vehicle, state, draws = installWithRoll(tier, 1, 1,
            {partState = source, defectMultiplier = 0.5})
        assertNear(draws, 1, 0, tier .. " boxed installation rolls only the defect")
        assertNear(state.resource, source.resource, 0, "boxed resource is exact")
        assertNear(state.stress, source.stress, 0, "boxed stress is exact")
        assertTrue(not state.defect, "supplied defect is ignored")
        state.resource = 0.1
        assertNear(source.resource, 0.83, 0, "installed state does not alias the box")
        assertNear(source.stress, 0.298, 0, "box stress remains immutable")
        assertTrue(source.defect, "box table is not changed")

        vehicle = installWithRoll(tier, 0, 0, {partState = source, defectMultiplier = 0.5})
        assertTrue(M.isComponentDefective(vehicle, COMPONENT_ID), "boxed part still rolls a defect")
        vehicle = installWithRoll(tier, defectChances[tier] * 0.5, defectChances[tier] * 0.5,
            {partState = source, defectMultiplier = 0.5})
        assertTrue(not M.isComponentDefective(vehicle, COMPONENT_ID), "boxed part keeps scaled chance boundary")
    end
    for _, source in ipairs({{resource = 0, stress = 0}, {resource = 1, stress = 1}}) do
        local _, state = installWithRoll("USED", 1, 1, {partState = source})
        assertNear(state.resource, source.resource, 0, "boxed resource accepts boundary")
        assertNear(state.stress, source.stress, 0, "boxed stress accepts boundary")
    end
    local originalRandom = math.random
    math.random = function() error("rejected box must not roll random values") end
    for _, source in ipairs({false, "invalid", {}, {resource = 0.83},
        {resource = -1, stress = 0}, {resource = 0.83, stress = -1},
        {resource = 1.01, stress = 0}, {resource = 0.83, stress = 1.01},
        {resource = 0/0, stress = 0}, {resource = 0.83, stress = math.huge}}) do
        local vehicle = makeVehicle("USED", true)
        assertTrue(not M.replaceComponent(vehicle, COMPONENT_ID, AdvancedDamageSystem.PART_TYPES.USED,
            {partState = source}), "invalid box condition rejects installation")
        local state = M.getComponentState(vehicle, COMPONENT_ID)
        assertNear(state.resource, 1, 0, "rejection preserves resource")
        assertNear(state.stress, 0, 0, "rejection preserves stress")
        assertTrue(state.defect, "rejection preserves defect")
    end
    math.random = originalRandom
end

-- ==========================================================
--                  RESOURCE LIFE AND LOAD FAILURES
-- ==========================================================

-- No load factors: compare resource life without assuming field load levels.
engineLoad = 0
local lifetimes = {}
for _, tier in ipairs(TIERS) do
    local vehicle = installWithRoll(tier, 0.5, 1)
    local hours = 0
    while M.getComponentState(vehicle, COMPONENT_ID).resource > 0 and hours < 300 do
        M.update(vehicle, 0.05 * 3600000)
        hours = hours + 0.05
    end
    assertTrue(hours < 300, tier .. " reaches its resource limit")
    lifetimes[tier] = hours
end
assertTrue(lifetimes.USED < lifetimes.AFTERMARKET and lifetimes.AFTERMARKET < lifetimes.OEM
    and lifetimes.OEM < lifetimes.PREMIUM, "resource life follows used / aftermarket / OEM / premium order")
assertTrue(lifetimes.PREMIUM / lifetimes.OEM < 1.15, "premium base life stays close to OEM")

-- A controlled existing engine-load factor exercises the real failure path.
-- Compare time to first failure, avoiding rounding of whole lifetime counts
-- and repair choices; these are relative rates, not a field cost forecast.
engineLoad = 1
local failureHours = {}
for _, tier in ipairs(TIERS) do
    local vehicle = makeVehicle(tier)
    local hours = 0
    while next(vehicle:getActiveBreakdowns()) == nil and hours < 100 do
        M.update(vehicle, 0.01 * 3600000)
        hours = hours + 0.01
    end
    assertTrue(hours < 100 and M.getComponentState(vehicle, COMPONENT_ID).resource > 0,
        tier .. " fails from stress before exhausting resource")
    failureHours[tier] = hours
end
-- Time to failure also depends on the resource lost while stress builds up.
-- Check the timing order here and the exact tier stress rates below.
assertTrue(failureHours.AFTERMARKET < failureHours.OEM and failureHours.OEM < failureHours.PREMIUM,
    "load failure timing follows aftermarket / OEM / premium order")
assertNear(failureHours.USED, failureHours.OEM, 0.000001,
    "used and OEM have the same load failure timing at equal starting condition")

local factorStressRates = {}
for _, tier in ipairs(TIERS) do
    local sound = makeVehicle(tier)
    local defective = makeVehicle(tier, true)
    M.update(sound, 1000)
    M.update(defective, 1000)
    local soundDebug = sound.spec_AdvancedDamageSystem.componentDebug[COMPONENT_ID]
    local defectDebug = defective.spec_AdvancedDamageSystem.componentDebug[COMPONENT_ID]
    factorStressRates[tier] = soundDebug.factorStressToAdd
    assertNear(defectDebug.resourceLossPerHour / soundDebug.resourceLossPerHour, 4, 0.000001,
        tier .. " defect multiplies resource wear by four")
    assertNear(defectDebug.factorStressToAdd / soundDebug.factorStressToAdd, 4, 0.000001,
        tier .. " defect multiplies load stress by four")
end
assertNear(factorStressRates.AFTERMARKET / factorStressRates.OEM, 2, 0.000001,
    "aftermarket accumulates load stress twice as fast as OEM")
assertNear(factorStressRates.OEM / factorStressRates.PREMIUM, 2.5, 0.000001,
    "premium accumulates load stress 2.5 times slower than OEM")
assertNear(factorStressRates.USED, factorStressRates.OEM, 0.000001,
    "used accumulates load stress at the OEM rate")

-- Installed identity is canonical across old saves, new saves and network
-- snapshots; migration preserves condition and never rolls another defect.
do
    local values = {
        ["vehicle#componentStateVersion"] = 5,
        ["vehicle#componentsState"] = COMPONENT_ID .. "|0.700000|0.250000|"
            .. AdvancedDamageSystem.PART_TYPES.USED .. "|1.500|1",
        ["vehicle#componentSimulationTime"] = 1.5
    }
    local xml = {
        getValue = function(_, key, fallback)
            if values[key] == nil then return fallback end
            return values[key]
        end,
        setValue = function(_, key, value) values[key] = value end
    }
    local originalRandom = math.random
    math.random = function() error("state migration must not reroll condition or defects") end
    local loaded = makeVehicle("OEM")
    M.loadState(loaded, xml, "vehicle")
    local function checkRestored(vehicle, source)
        local state = M.getComponentState(vehicle, COMPONENT_ID)
        assertTrue(state.partType == AdvancedDamageSystem.PART_TYPES.OEM, source .. " keeps OEM identity")
        assertNear(state.resource, 0.7, 0, source .. " preserves resource")
        assertNear(state.stress, 0.25, 0, source .. " preserves stress")
        assertNear(state.lastStressTime, 1.5, 0, source .. " preserves stress time")
        assertTrue(state.defect, source .. " preserves the installed defect")
    end
    checkRestored(loaded, "legacy save")
    M.saveState(loaded, xml, "vehicle")
    local restored = makeVehicle("OEM")
    M.loadState(restored, xml, "vehicle")
    checkRestored(restored, "new save")

    local stream, index = {}, 0
    local oldWriteVersion, oldWriteString = streamWriteUInt8, streamWriteString
    local oldReadVersion, oldReadString = streamReadUInt8, streamReadString
    streamWriteUInt8 = function(_, value) stream[#stream + 1] = value end
    streamWriteString = streamWriteUInt8
    streamReadUInt8 = function() index = index + 1; return stream[index] end
    streamReadString = streamReadUInt8
    M.writeStream(loaded, 1)
    local client = makeVehicle("OEM")
    client.isServer = false
    M.readStream(client, 1)
    checkRestored(client, "network snapshot")
    assertNear(index, #stream, 0, "network consumes every written field")
    streamWriteUInt8, streamWriteString = oldWriteVersion, oldWriteString
    streamReadUInt8, streamReadString = oldReadVersion, oldReadString
    math.random = originalRandom
end

-- ==========================================================
--                  ACTUAL MAINTENANCE QUOTES
-- ==========================================================

local prices = {USED = 0.35, AFTERMARKET = 0.55, OEM = 1, PREMIUM = 1.6}
local vehicle = makeVehicle("OEM")
local basePrice = vehicle:getPrice() * definition.workshop.priceRatio
local replacementLabor = basePrice * ADS_Config.MAINTENANCE.COMPONENT_LABOR_PRICE_RATIO_PER_HOUR
    * definition.workshop.laborHours.replacement
for index, tier in ipairs(TIERS) do
    local legacy = ADS_Config.MAINTENANCE.PARTS_PRICE_MULTIPLIERS
    assertNear(legacy[index], prices[tier], 0, tier .. " legacy numeric price")
    assertNear(legacy[tier], prices[tier], 0, tier .. " legacy named price")
    local quote = ADS_Maintenance.quoteProcedure(vehicle, {
        type = ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT,
        targetId = COMPONENT_ID,
        partType = AdvancedDamageSystem.PART_TYPES[tier]
    }, AdvancedDamageSystem.WORKSHOP.DEALER)
    assertTrue(quote.allowed, tier .. " replacement quote is allowed")
    assertNear(quote.partPrice, basePrice * prices[tier], 0.001, tier .. " quoted part price")
    assertNear(quote.laborPrice, replacementLabor, 0.001, tier .. " replacement labor stays independent of quality")
    assertNear(quote.price, quote.partPrice + quote.laborPrice, 0.001, tier .. " replacement total")
    -- One part price for the workshop quote, the parts menu and the boxes:
    -- a vehicle and a plain store source with the same values agree.
    local partType = AdvancedDamageSystem.PART_TYPES[tier]
    assertNear(ADS_Maintenance.getPartPrice(vehicle, COMPONENT_ID, partType,
        AdvancedDamageSystem.WORKSHOP.DEALER), quote.partPrice, 0.000001,
        tier .. " shared part price matches the quote")
    assertNear(ADS_Maintenance.getPartPrice({vehiclePrice = vehicle:getPrice(), maintainability = 1},
        COMPONENT_ID, partType), quote.partPrice, 0.000001,
        tier .. " store source prices like the vehicle")

    local servicePrice = ADS_Maintenance.getServicePrice(vehicle, AdvancedDamageSystem.STATUS.MAINTENANCE,
        nil, AdvancedDamageSystem.PART_TYPES[tier])
    local expectedServicePrice = math.ceil(vehicle:getPrice() * math.log10(vehicle.age)
        * 0.01 * prices[tier] / 10) * 10
    assertNear(servicePrice, expectedServicePrice, 0.001, tier .. " legacy maintenance shares tier prices")
end

-- A boxed filter costs the material share of the dealer filter replacement.
for _, quality in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
    local filterQuote = ADS_Maintenance.calculateConsumableProcedure(vehicle,
        ADS_Maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE, "oilFilter", quality,
        AdvancedDamageSystem.WORKSHOP.DEALER)
    assertNear(ADS_Maintenance.getFilterPrice(vehicle, "oilFilter", quality), filterQuote.materialPrice,
        0.000001, quality .. " boxed filter price matches the workshop material")
end
assertTrue(ADS_Maintenance.getFilterPrice(vehicle, "airFilter", "ORIGINAL") == nil,
    "graded consumables are not priced as filters")

-- ==========================================================
--                  WARRANTY AND DEFECT DISCOVERY
-- ==========================================================

g_currentMission = {getIsServer = function() return true end}
addModEventListener = function() end
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Consumables.lua")
ADS_Consumables.registerMaintenanceState()
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")
local inspection = ADS_Maintenance.getProcedureTypeHandler(ADS_Maintenance.PROCEDURE_TYPES.INSPECTION)
local coverageHours = {}
for _, tier in ipairs(TIERS) do
    local coveredVehicle = installWithRoll(tier, 0.5, 0)
    local ctx = ADS_Workshop.resolveContext(AdvancedDamageSystem.WORKSHOP.DEALER, coveredVehicle)
    local procedure = {
        type = ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT,
        targetId = COMPONENT_ID,
        partType = AdvancedDamageSystem.PART_TYPES[tier]
    }
    ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, ctx, coveredVehicle, {}, procedure)
    local record = ADS_Warranty.getRecord(coveredVehicle).components[COMPONENT_ID]
    assertTrue(record ~= nil, tier .. " installed part gets a warranty record")
    coverageHours[tier] = record.opHoursLimit
    assertTrue(not ADS_Warranty.isDefectRevealed(coveredVehicle, COMPONENT_ID), "installation does not reveal a defect")
    assertTrue(inspection.apply(coveredVehicle, nil, {
        inspectionLevel = ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS
    }), "basic inspection completes")
    assertTrue(not ADS_Warranty.isDefectRevealed(coveredVehicle, COMPONENT_ID), "basic inspection does not reveal a defect")
    assertTrue(inspection.apply(coveredVehicle, nil, {
        inspectionLevel = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS
    }), "complete inspection completes")
    assertTrue(ADS_Warranty.isDefectRevealed(coveredVehicle, COMPONENT_ID), tier .. " complete inspection reveals a defect")
    local quote = ADS_Maintenance.quoteProcedure(coveredVehicle, procedure, ctx)
    if tier == "USED" then
        assertTrue(not ADS_Warranty.isQuoteCovered(quote) and quote.price > 0, "used parts have no free warranty replacement")
    else
        assertTrue(ADS_Warranty.isQuoteCovered(quote), tier .. " revealed defect qualifies for warranty replacement")
        assertNear(quote.price, 0, 0, tier .. " warranty settles the complete replacement price")
    end
end
assertNear(coverageHours.AFTERMARKET / coverageHours.OEM, 0.5, 0.000001, "aftermarket warranty is half OEM")
assertNear(coverageHours.PREMIUM / coverageHours.OEM, 1.5, 0.000001, "premium warranty stays 1.5 times OEM")
assertNear(coverageHours.USED, 0, 0, "used part warranty stays absent")

local legacy = makeVehicle("OEM", true)
local legacySpec = legacy.spec_AdvancedDamageSystem
local types = ADS_Maintenance.PROCEDURE_TYPES
local level = ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS
assertTrue(inspection.apply(legacy, nil, {inspectionLevel = level}), "legacy inspection fixture")
local inspectionEntry = {
    procedureType = types.INSPECTION, inspectionLevel = level,
    inspectionSnapshot = legacySpec.lastInspectionSnapshot
}
local legacyState = M.getComponentState(legacy, COMPONENT_ID)
legacyState.defectRevealed = false
ADS_WorkshopState.update(ADS_Warranty.STATE_MODULE, legacy.uniqueId, function(data)
    data.components = {[COMPONENT_ID] = {defectRevealed = true}}
end)
legacySpec.maintenanceLog = {inspectionEntry, {procedureType = types.INSTALL_COMPONENT, targetId = COMPONENT_ID}}
ADS_Warranty.migratePartDiscoveries(legacy)
assertTrue(not ADS_Warranty.isDefectRevealed(legacy, COMPONENT_ID),
    "legacy discovery is discarded after an intervening manual installation, even on a defective spare")
legacySpec.maintenanceLog = {inspectionEntry}
ADS_Warranty.migratePartDiscoveries(legacy)
assertTrue(ADS_Warranty.isDefectRevealed(legacy, COMPONENT_ID), "confirmed legacy discovery migrates")

local legacyXml = {values = {}}
function legacyXml:setValue(key, value) self.values[key] = value end
function legacyXml:getValue(key, fallback)
    local value = self.values[key]
    if value == nil then return fallback end
    return value
end
M.saveState(legacy, legacyXml, "vehicle")
legacyXml.values["vehicle#componentStateVersion"] = 9
legacyXml.values["vehicle#componentsState"] = legacyXml.values["vehicle#componentsState"]:gsub("|[01]$", "")
local loadedLegacy = makeVehicle("OEM", false)
loadedLegacy.uniqueId = legacy.uniqueId
loadedLegacy.spec_AdvancedDamageSystem.maintenanceLog = {inspectionEntry}
M.loadState(loadedLegacy, legacyXml, "vehicle")
assertTrue(loadedLegacy.spec_AdvancedDamageSystem.componentStateVersion == 9, "loaded version remains v9 before finalization")
assertTrue(M.isComponentDefective(loadedLegacy, COMPONENT_ID), "v9 loaded part retains defect")
assertTrue(ADS_Warranty.getRecord(loadedLegacy).components[COMPONENT_ID].defectRevealed, "legacy warranty discovery remains available")
M.finalizeLoadedState(loadedLegacy)
assertTrue(ADS_Warranty.isDefectRevealed(loadedLegacy, COMPONENT_ID), "v9 load and finalization migrate confirmed discovery")
local replacedLegacy = makeVehicle("OEM", false)
replacedLegacy.uniqueId = legacy.uniqueId
replacedLegacy.spec_AdvancedDamageSystem.maintenanceLog = {inspectionEntry, {procedureType = types.INSTALL_COMPONENT, targetId = COMPONENT_ID}}
M.loadState(replacedLegacy, legacyXml, "vehicle")
M.finalizeLoadedState(replacedLegacy)
assertTrue(not ADS_Warranty.isDefectRevealed(replacedLegacy, COMPONENT_ID), "v9 load does not migrate discovery across installation")

local received = makeVehicle("OEM", false)
local dealer = ADS_Workshop.resolveContext(AdvancedDamageSystem.WORKSHOP.DEALER, received)
local replacement = {type = types.REPLACE_COMPONENT, targetId = COMPONENT_ID, partType = AdvancedDamageSystem.PART_TYPES.OEM}
ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, dealer, received, {}, replacement)
assertTrue(ADS_Warranty.isComponentCovered(dealer, received, COMPONENT_ID), "dealer-fitted component has coverage")
local _, part = M.dismantleComponent(legacy, COMPONENT_ID)
assertTrue(M.replaceComponent(received, COMPONENT_ID, replacement.partType, {partState = part}), "used part installs")
ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED,
    ADS_Workshop.resolveContext(AdvancedDamageSystem.WORKSHOP.PLAYER, received), received, {},
    {type = types.INSTALL_COMPONENT, targetId = COMPONENT_ID, partType = replacement.partType})
assertTrue(ADS_Warranty.isDefectRevealed(received, COMPONENT_ID), "manual receipt preserves the fitted part's discovery")
assertTrue(not ADS_Warranty.isProcedureCovered(dealer, received, replacement), "prior coverage does not follow the slot")

print("ADS_PartTierTest: PASS")
