-- Ownership generation against real subsystem owners and persisted formats.
local assertions = 0
local function check(value, message)
    assertions = assertions + 1
    assert(value, message)
end
local function near(actual, expected, message)
    check(math.abs(actual - expected) < 0.000002, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function compare(actual, expected, path)
    for key, value in pairs(expected) do
        local name = path .. "." .. tostring(key)
        if type(value) == "table" then compare(actual[key] or {}, value, name)
        elseif type(value) == "number" then near(actual[key], value, name)
        elseif type(value) ~= "function" then check(actual[key] == value, name) end
    end
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    STATES = {UNKNOWN = "unknown", TERRIBLE = "terrible", BAD = "bad", NORMAL = "normal", GOOD = "good", EXCELLENT = "excellent"},
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    TRANSMISSION_TYPES = {MANUAL = "manual", MANUAL_POWERSHIFT = "manualPowershift", POWERSHIFT = "powershift",
        AUTOMATIC = "automatic", VARIABLE = "variable"},
    INSPECTION_TYPES = {VISUAL = {}, STANDARD = {}, COMPLETE = {}},
    getHasWheels = function() return true end,
    getHasCrawlerTracks = function() return false end,
    getVehicleCapability = function(vehicle, key) return vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities[key] == true end,
    isFiniteNumber = function(value)
        return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
    end
}
AdvancedDamageSystem.sanitizeNumber = function(value, fallback, minimum, maximum)
    value = tonumber(value)
    if not AdvancedDamageSystem.isFiniteNumber(value) then value = fallback end
    if minimum ~= nil then value = math.max(value, minimum) end
    if maximum ~= nil then value = math.min(value, maximum) end
    return value
end
log_dbg = function() end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Thermal.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
ADS_Hydraulic = {hasSeparateCircuit = function() return true end}
ADS_VehicleProfile = {
    getTransmissionType = function() return "manual" end,
    getFluidCapacity = function(_, key) return ({motorOil = 30, hydraulicOil = 50, transmissionHydraulicOil = 100, coolant = 20})[key] or 0 end,
    getConsumableGrade = function() return "M" end,
    getOwnMassTons = function() return 10 end
}
ADS_VehiclePerformance = {
    ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"},
    resolveEffect = function() return nil end, invalidateResolvedEffects = function() end,
    raiseDirty = function() return false end,
    isFailureRandomlyTriggerable = function(definition)
        return type(definition) == "string" or (type(definition) == "table" and definition.random == true)
    end
}
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/ADS_UsedVehicles.lua")
g_storeManager = {getItemByXMLFilename = function() return {price = 100000} end}
StoreItemUtil = {getDefaultPrice = function() return 100000 end}
VehiclePropertyState = {MISSION = 99}

local function makeVehicle(hours)
    local vehicle = {
        isServer = true, configFileName = "historyTest", configurations = {},
        operatingTime = hours * 3600000, age = 5, damage = 0.4, paint = 0.3,
        spec_motorized = {}, spec_powerTakeOffs = {outputPowerTakeOffs = {1}},
        spec_AdvancedDamageSystem = {maintainability = 1, activeBreakdowns = {}, year = 2000,
            adsVehicleCapabilities = {hasTurbocharger = true, hasThreePointHitch = true, hasFrontDrivenAxle = true,
                hydraulicsEnabled = true, frontAxleSteeringLubricationEnabled = true, hitchLubricationEnabled = true}}
    }
    vehicle.getIsADSExcluded = function(self) return self.excluded == true end
    vehicle.getMotor = function() return {} end
    vehicle.getOperatingTime = function(self) return self.operatingTime end
    vehicle.getWearTotalAmount = function(self) return self.paint end
    vehicle.getDamageAmount = function(self) return self.damage end
    vehicle.getPrice = function() return 1 end -- Resale must not affect generation.
    vehicle.setDamageAmount = function(self, value) self.damage = value end
    vehicle.getActiveBreakdowns = function(self) return self.spec_AdvancedDamageSystem.activeBreakdowns end
    vehicle.removeBreakdown = function(self, id)
        if id == nil then self.spec_AdvancedDamageSystem.activeBreakdowns = {}
        else self.spec_AdvancedDamageSystem.activeBreakdowns[id] = nil end
    end
    vehicle.addBreakdown = function(self, id, options)
        self.spec_AdvancedDamageSystem.activeBreakdowns[id] = ADS_Utils.deepCopy(options)
        return true
    end
    vehicle.reconcileEffectLifecycle = function() end
    ADS_Components.initializeState(vehicle)
    ADS_Consumables.initializeState(vehicle)
    ADS_Electrical.initializeState(vehicle)
    ADS_Maintenance.initializeState(vehicle)
    return vehicle
end
local function generate(hours, pattern, seed, extra)
    local vehicle = makeVehicle(hours)
    local options = extra or {}
    options.pattern, options.seed = pattern, seed
    local ok, _, reason, history = ADS_UsedVehicles.initializeVehicleFromHistory(vehicle, options)
    check(ok, "generation succeeded: " .. tostring(reason))
    return vehicle, history
end
local lifespan = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN

-- A handover rebuilds battery health and tier after the initial air sample.
do
    local cold = makeVehicle(120)
    local state = cold.spec_AdvancedDamageSystem
    state.batteryTempC = -20
    check(ADS_UsedVehicles.initializeVehicleFromHistory(cold, {pattern = "normal", seed = 1}), "cold handover")
    local charge = state.batteryChargeAh
    ADS_Electrical.rescaleBatteryChargeFromSoc(cold)
    near(charge, state.batteryChargeAh, "handover respects local battery temperature")
end
local function physical(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    return {components = spec.components, consumables = spec.consumables,
        batterySoc = spec.batterySoc, batteryChargeAh = spec.batteryChargeAh,
        airIntakeClogging = spec.airIntakeClogging, radiatorClogging = spec.radiatorClogging}
end

local vehicle, history = generate(lifespan, "neglected", 42)
compare(physical(generate(lifespan, "neglected", 42)), physical(vehicle), "same seed and inputs")
check(vehicle.paint == 0.3 and vehicle.operatingTime == lifespan * 3600000, "generation preserves paint and hours")
check(vehicle.damage == 0, "ADS consumes native damage")
local originalRandom = math.random
local privateStreamVehicle = makeVehicle(lifespan)
math.random = function() error("explicit seed must use a private stream") end
check(ADS_UsedVehicles.initializeVehicleFromHistory(privateStreamVehicle, {pattern = "normal", seed = 1}), "private stream")
math.random = originalRandom
for _, hours in ipairs({0, lifespan * 0.005}) do
    local young, context = generate(hours, "neglected", 123)
    local spec = young.spec_AdvancedDamageSystem
    check(#context.replacements == 0 and #context.failures == 0, "young factory parts and no failures")
    for _, state in pairs(spec.components) do
        check(state.partType == AdvancedDamageSystem.PART_TYPES.OEM and not state.defect and state.stress == 0, "young factory parts")
        check(state.resource > 0.98, "young has no resale penalty")
    end
    for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "coolant", "oilFilter", "airFilter", "fuelFilter", "battery"}) do
        check(spec.consumables[key].tier == "ORIGINAL", "young factory consumable: " .. key)
    end
    check(spec.consumables.motorOil.level >= 0.95 and spec.batterySoc == 1, "young healthy fluids and charge")
    near(spec.consumables.engineDeposits.level, 0, "young deposits")
end
local counts = {normal = 0, careful = 0, economical = 0, neglected = 0}
local countVehicle = makeVehicle(lifespan)
for seed = 1, 6000 do
    local context = ADS_UsedVehicles.createOwnershipHistory(countVehicle, {seed = seed})
    counts[context.pattern.id] = counts[context.pattern.id] + 1
end
for _, pattern in ipairs(ADS_Config.VEHICLE_INITIALIZATION.PATTERNS) do
    check(math.abs(counts[pattern.id] / 6000 - pattern.weight / 100) < 0.015, "pattern prevalence: " .. pattern.id)
end
local totals = {}
for _, pattern in ipairs(ADS_Config.VEHICLE_INITIALIZATION.PATTERNS) do
    local total = {resource = 0, premium = 0, cheap = 0, oem = 0, replacements = 0}
    for seed = 1, 120 do
        local sampled, context = generate(lifespan * 0.8, pattern.id, seed)
        local spec = sampled.spec_AdvancedDamageSystem
        total.resource = total.resource + spec.conditionLevel
        total.premium = total.premium + (spec.consumables.motorOil.tier == "PREMIUM" and 1 or 0)
        local replacements = {}
        for _, id in ipairs(context.replacements) do replacements[id] = true end
        for id, state in pairs(spec.components) do
            if state.partType ~= AdvancedDamageSystem.PART_TYPES.OEM then check(replacements[id], "non-OEM means replacement") end
            check(state.partType ~= AdvancedDamageSystem.PART_TYPES.USED, "used history installs OEM parts")
            if replacements[id] then
                total.replacements = total.replacements + 1
                total.oem = total.oem + (state.partType == AdvancedDamageSystem.PART_TYPES.OEM and 1 or 0)
                total.cheap = total.cheap + (state.partType == AdvancedDamageSystem.PART_TYPES.AFTERMARKET and 1 or 0)
            end
        end
        near(spec.consumables.motorOil.lastReplacementOperatingHours, spec.consumables.oilFilter.lastReplacementOperatingHours, "engine visit")
        near(spec.consumables.transmissionHydraulicOil.lastReplacementOperatingHours,
            spec.consumables.transmissionHydraulicOilFilter.lastReplacementOperatingHours, "transmission visit")
        near(spec.serviceIntervalResetOperatingHours, lifespan * 0.8 - context.serviceElapsedHours, "engine service clock")
        local tier = ADS_Config.CONSUMABLES.BATTERY_TIERS[spec.consumables.battery.tier]
        local health = spec.consumables.battery.health
        near(spec.batteryChargeAh, spec.batterySoc * spec.batteryCapacityAh * tier.CAPACITY_MULTIPLIER
            * ADS_Config.ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR * health * (2 - health), "generated battery charge")
    end
    totals[pattern.id] = total
end
check(totals.careful.resource > totals.normal.resource and totals.normal.resource > totals.neglected.resource, "care affects condition")
check(totals.careful.premium > totals.normal.premium and totals.economical.premium == 0, "premium care materials")
check(totals.normal.oem > totals.normal.replacements * 0.75, "normal mostly OEM")
check(totals.economical.cheap > totals.economical.replacements * 0.6, "economical mostly cheap")
check(totals.normal.replacements > 0, "older replacements occur")
local allowedFailures = {}
for _, id in ipairs(ADS_Config.VEHICLE_INITIALIZATION.FAILURE_COMPONENTS) do
    allowedFailures[id] = true
    for _, mode in ipairs(ADS_Components.getComponentDefinition(id).failureModes) do
        ADS_VehiclePerformance.ConditionRegistry[mode] = {kind = "component", random = true}
    end
end
-- Controlled rolls verify independent checks, distinct faults and add failures.
local function checkFailureRolls(rolls, expected, rejectAdd)
    local sampled = generate(lifespan * 2, "neglected", 42, {allowFailures = false})
    for _, id in ipairs(ADS_Config.VEHICLE_INITIALIZATION.FAILURE_COMPONENTS) do
        local state = ADS_Components.getComponentState(sampled, id)
        if state ~= nil then state.resource = 0.1 end
    end
    sampled.hasBreakdown = function(self, id)
        return self.spec_AdvancedDamageSystem.activeBreakdowns[id] ~= nil
    end
    if rejectAdd then sampled.addBreakdown = function() return false end end
    local index = 0
    local context = {operatingHours = lifespan * 2, lifespan = lifespan,
        pattern = {FAILURE_CHANCE = 0.25},
        random = function()
            index = index + 1
            assert(rolls[index] ~= nil, "unexpected extra random draw")
            return rolls[index]
        end,
        range = function(bounds) return (bounds[1] + bounds[2]) / 2 end}
    check(ADS_Components.generateHistoryFailure(sampled, context) == expected, "successful fault count")
    check(index == #rolls, "all three independent checks consumed")
    check(#context.failures == expected, "history records successful additions")
    local active = 0
    for _ in pairs(sampled.spec_AdvancedDamageSystem.activeBreakdowns) do active = active + 1 end
    check(active == expected, "distinct active faults match history")
end
checkFailureRolls({0, 0, 0, 0, 0, 0, 0, 0, 0}, 3)
checkFailureRolls({0.9, 0, 0, 0, 0.9}, 1)
checkFailureRolls({0.9, 0.9, 0.9}, 0)
checkFailureRolls({0, 0, 0, 0, 0, 0, 0, 0, 0}, 0, true)
local faults = 0
for seed = 1, 100 do
    local old, context = generate(lifespan * 2, "neglected", seed)
    check(#context.failures <= 3, "fault cap")
    for _, failure in pairs(old.spec_AdvancedDamageSystem.activeBreakdowns) do
        faults = faults + 1
        check(allowedFailures[failure.componentId], "auxiliary fault whitelist")
        check(failure.breakdownProgress >= 0.10 and failure.breakdownProgress <= 0.50 and failure.isVisible, "developing visible fault")
    end
    local mission = makeVehicle(lifespan * 2)
    mission.propertyState = VehiclePropertyState.MISSION
    local ok, _, _, missionHistory = ADS_UsedVehicles.initializeVehicleFromHistory(mission, {pattern = "neglected", seed = seed})
    check(ok and #missionHistory.failures == 0, "mission protected")
end
check(faults > 0, "old neglected can have auxiliary failure")
local serviced, service = generate(lifespan, "normal", 42, {freshService = true, allowFailures = false})
near(service.serviceElapsedHours, 0, "fresh service baseline")
near(serviced.spec_AdvancedDamageSystem.consumables.motorOil.quality, 1, "fresh service oil")
local untouched = makeVehicle(10)
local before = untouched.spec_AdvancedDamageSystem.components
for _, options in ipairs({{seed = 0}, {seed = "bad"}, {seed = 1, pattern = "missing"}}) do
    check(not ADS_UsedVehicles.initializeVehicleFromHistory(untouched, options)
        and untouched.spec_AdvancedDamageSystem.components == before and untouched.damage == 0.4, "invalid context leaves state")
end
untouched.isServer = false
check(not ADS_UsedVehicles.initializeVehicleFromHistory(untouched, {seed = 1}), "client cannot generate")
local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, fallback) if self.values[key] ~= nil then return self.values[key] end return fallback end
function xml:hasProperty(key)
    for name in pairs(self.values) do if name:sub(1, #key) == key then return true end end
    return false
end
for _, hours in ipairs({lifespan * 0.005, lifespan}) do
    local saved = generate(hours, "careful", 42)
    for _, owner in ipairs({ADS_Components, ADS_Consumables, ADS_Electrical, ADS_UsedVehicles}) do owner.saveState(saved, xml, "vehicle.ads") end
    local loaded = makeVehicle(hours)
    for _, owner in ipairs({ADS_Components, ADS_Consumables, ADS_Electrical, ADS_UsedVehicles}) do owner.loadState(loaded, xml, "vehicle.ads") end
    compare(physical(loaded), physical(saved), "save/load " .. hours)
    check(loaded.spec_AdvancedDamageSystem._hasLoadedADSState, "loaded guard")
end
local stream = {values = {}, cursor = 0}
for _, kind in ipairs({"Float32", "UInt8", "String", "Bool"}) do
    _G["streamWrite" .. kind] = function(buffer, value) buffer.values[#buffer.values + 1] = {kind = kind, value = value}; return value end
    _G["streamRead" .. kind] = function(buffer)
        buffer.cursor = buffer.cursor + 1
        local entry = buffer.values[buffer.cursor]
        check(entry ~= nil and entry.kind == kind, "stream order/type")
        return entry.value
    end
end
local networked = makeVehicle(lifespan)
for _, owner in ipairs({ADS_Components, ADS_Consumables, ADS_Electrical}) do owner.writeStream(vehicle, stream) end
for _, owner in ipairs({ADS_Components, ADS_Consumables, ADS_Electrical}) do owner.readStream(networked, stream) end
compare(physical(networked), physical(vehicle), "network roundtrip")
check(stream.cursor == #stream.values, "whole stream consumed")

-- Existing mission state must describe the generated parts, not the old set.
g_currentMission = {getIsServer = function() return true end,
    environment = {currentDay = 10, currentDayInPeriod = 1, currentPeriod = 1, currentYear = 1, daysPerPeriod = 1, dayTime = 0}}
addModEventListener = function() end
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")
ADS_VehiclePerformance.createEffectSnapshot = function() return {} end
local syncedEntry
ADS_LogEntrySyncEvent = {replaceOnClients = function(_, entry) syncedEntry = entry end}
local diagnostic = makeVehicle(lifespan)
diagnostic.uniqueId = "diagnostic"
diagnostic.getFullName = function() return "History test" end
diagnostic.getConditionLevel = function(self) return self.spec_AdvancedDamageSystem.conditionLevel end
diagnostic.updateConditionLevel = ADS_Components.updateConditionLevel
diagnostic.addEntryToMaintenanceLog = ADS_Maintenance.addEntryToMaintenanceLog
ADS_Consumables.registerMaintenanceState()
check(ADS_WorkshopState.update(ADS_Consumables.MAINTENANCE_STATE_MODULE, diagnostic.uniqueId, function(data)
    data.badMs = {motorOil = 9000}; data.componentHours = {starterMotor = 3}
end), "old maintenance exposure")
check(ADS_WorkshopState.update(ADS_Warranty.STATE_MODULE, diagnostic.uniqueId, function(data)
    data.initialized = true
    data.factory = {voided = true}
    data.components = {starterMotor = {defectRevealed = true, expiresAt = 9999}}
end), "old warranty discovery")
diagnostic.spec_AdvancedDamageSystem.maintenanceLog = {{id = 1}, {id = 2}}
local ok, _, reason = ADS_UsedVehicles.reinitializeVehicle(diagnostic, {pattern = "careful", seed = 42})
check(ok, "console reinitialization: " .. tostring(reason))
check(not ADS_Warranty.isDefectRevealed(diagnostic, "starterMotor"), "old discovery cleared")
check(next(ADS_Warranty.getRecord(diagnostic).components) == nil, "old receipts cleared")
check(ADS_Warranty.getRecord(diagnostic).factory == nil, "old machine does not regain factory coverage")
check(next(ADS_Consumables.getMaintenanceRecord(diagnostic).badMs) == nil, "old exposure cleared")
check(#diagnostic.spec_AdvancedDamageSystem.maintenanceLog == 1 and syncedEntry == diagnostic.spec_AdvancedDamageSystem.lastLogEntry,
    "one replacement baseline synchronized")
compare(syncedEntry.conditionData.components, ADS_Components.createComponentSnapshot(diagnostic), "baseline generated parts")
diagnostic.spec_AdvancedDamageSystem.fieldInspection.isActive = true
local protectedState = diagnostic.spec_AdvancedDamageSystem.components
ok, _, reason = ADS_UsedVehicles.reinitializeVehicle(diagnostic, {pattern = "neglected", seed = 7})
check(not ok and reason == "BUSY" and diagnostic.spec_AdvancedDamageSystem.components == protectedState, "active inspection protected")

ADS_VehicleProfile.refresh = function() end
ADS_VehicleState = {
    setTrackedOperatingTime = function(target, time)
        target.operatingTime = time; target.spec_AdvancedDamageSystem.realOperatingTime = time
    end,
    markDirty = function() end
}
AdvancedDamageSystem.getIsVehicleExcludedByDefault = function() return false end
ADS_UEYItemSyncEvent = {sendToClients = function() end}
local function makeSpecialVehicle()
    local target = makeVehicle(0)
    target.getFullName = diagnostic.getFullName
    target.getConditionLevel = diagnostic.getConditionLevel
    target.updateConditionLevel = ADS_Components.updateConditionLevel
    target.addEntryToMaintenanceLog = ADS_Maintenance.addEntryToMaintenanceLog
    target.getSellPrice = ADS_Components.getSellPrice
    target.getServiceInterval = ADS_Maintenance.getServiceInterval
    target.getServiceIntervalElapsedHours = ADS_Maintenance.getServiceIntervalElapsedHours
    return target
end
local scheme = makeSpecialVehicle()
scheme.propertyState = VehiclePropertyState.MISSION
check(ADS_UsedVehicles.initializeRedTapeVehicle(scheme, {id = "scheme"}), "RedTape handover")
near(scheme.spec_AdvancedDamageSystem.consumables.motorOil.quality, 1, "RedTape fresh service")
near(scheme:getServiceIntervalElapsedHours(), 0, "RedTape fresh interval")
check(next(scheme.spec_AdvancedDamageSystem.activeBreakdowns) == nil, "RedTape no startup faults")
local schemeState = scheme.spec_AdvancedDamageSystem.components
check(not ADS_UsedVehicles.initializeRedTapeVehicle(scheme, {id = "scheme"})
    and scheme.spec_AdvancedDamageSystem.components == schemeState, "RedTape generated once")
local function yardVehicle(price)
    local target = makeSpecialVehicle()
    local item = {operatingTime = lifespan * 3600000, price = price, minPrice = price * 0.8, damage = 0.4, wear = 0.3}
    math.randomseed(77)
    check(ADS_UsedVehicles.initializeUEYItem(target, item), "UEY handover")
    near(target.spec_AdvancedDamageSystem.batterySoc, 1, "UEY delivery charge")
    local state = target.spec_AdvancedDamageSystem.components
    check(not ADS_UsedVehicles.initializeUEYItem(target, item) and target.spec_AdvancedDamageSystem.components == state,
        "UEY generated once")
    return target
end
compare(physical(yardVehicle(10000)), physical(yardVehicle(90000)), "UEY offer price does not fit condition")

addConsoleCommand = function() end
ADS_UsedVehicles.installCompatibilityAliases()
dofile("scripts/ADS_ConsoleCommands.lua")
diagnostic.spec_AdvancedDamageSystem.fieldInspection.isActive = false
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = diagnostic
AdvancedDamageSystem.ConsoleCommands:reinitializeVehicle("careful 42")
local packedArguments = physical(diagnostic)
AdvancedDamageSystem.ConsoleCommands:reinitializeVehicle("careful", "42")
compare(physical(diagnostic), packedArguments, "console packed and separate arguments")
local invalidCommandState = diagnostic.spec_AdvancedDamageSystem.components
AdvancedDamageSystem.ConsoleCommands:reinitializeVehicle("careful", "invalid")
check(diagnostic.spec_AdvancedDamageSystem.components == invalidCommandState, "invalid console seed keeps state")
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = nil

print("Ownership initialization: " .. assertions .. " assertions passed")
