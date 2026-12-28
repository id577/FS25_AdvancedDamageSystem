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

-- A welcome selection can arrive before or after a machine's first update.
-- Replaying the same handover must match a single pass with the chosen settings.
do
    local originalRate, originalLife = ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, ADS_Config.COMPONENTS.VEHICLE_LIFESPAN
    local originalStress = ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER
    local originalMain, originalChanges = ADS_Main, ADS_SettingsChangeEvent
    local previousFileExists, originalSave = fileExists, ADS_Config.saveToXMLFile
    VehiclePropertyState.OWNED, VehiclePropertyState.LEASED = 1, 2
    local mission = g_currentMission
    mission.getIsClient = function() return true end
    mission.missionInfo = {savegameDirectory = "testSave"}
    local hasSaveSettings, commits, broadcasts = false, 0, 0
    fileExists = function(path) return path ~= "testSave/advancedDamageSystem.xml" or hasSaveSettings end
    ADS_Main = {vehicles = {}}
    -- Run the ordinary host commit and settings side effects. Intercept only
    -- the engine's event registration, XML write and network broadcast.
    Class, InitEventClass = function() return {} end, function() end
    dofile("gui/pages/ADS_SettingsPage.lua")
    dofile("scripts/events/ADS_SettingsSyncEvent.lua")
    ADS_Config.saveToXMLFile = function() commits = commits + 1 end
    ADS_SettingsSyncEvent.synchronize = function() broadcasts = broadcasts + 1 end
    local function handover(id, property)
        local machine = makeSpecialVehicle()
        machine.uniqueId, machine.propertyState = id, property or VehiclePropertyState.OWNED
        machine.operatingTime = 27 * 3600000
        ADS_Main.vehicles[id] = machine
        local success, _, _, initial = ADS_UsedVehicles.initializeVehicleFromHistory(machine)
        check(success, "provisional generation " .. id)
        ADS_Maintenance.ensureBaselineLogEntry(machine)
        return machine, initial, machine.spec_AdvancedDamageSystem.components
    end
    local initial = {vehicleLifespan = originalLife, consumablesWearMultiplier = originalRate,
        systemStressGlobalMultiplier = originalStress}
    local begin = ADS_UsedVehicles.beginInitialSetup
    local function finish(setup, selection)
        ADS_UsedVehicles.finishInitialSetup(setup, selection, initial)
    end
    hasSaveSettings = true
    begin()
    check(mission.adsInitialSetup == nil, "settings in this save suppress setup")
    hasSaveSettings, g_isDedicatedServer = false, true
    begin()
    check(mission.adsInitialSetup.dedicated, "dedicated host waits for the first authenticated admin")
    local untouchedMachine, history = handover("pending")
    local used = handover("in-use")
    used.operatingTime = used.operatingTime + 300001
    local running = handover("running")
    -- Exercise the real ADS meter with a mod that accelerates the native one.
    local oldState, oldMotorState, oldMods = ADS_VehicleState, MotorState, g_modIsLoaded
    ADS_VehicleState, MotorState, g_modIsLoaded = {}, {ON = 2, OFF = 0}, {FS25_ingameTimeOperatingHours = true}
    dofile("scripts/core/ADS_VehicleState.lua")
    local updateMeter = ADS_VehicleState.updateOperatingTime
    ADS_VehicleState = oldState
    mission.missionInfo.timeScale = 120
    local function runFor(machine, ms)
        machine.getMotorState = function(self) return self.motorState end
        machine.getIsMotorStarted = function(self) return self.motorState == MotorState.ON end
        machine.setOperatingTime = function(self, value) self.operatingTime = value end
        machine.motorState = MotorState.ON
        updateMeter(machine, ms)
    end
    runFor(running, 60000)
    running.motorState = MotorState.OFF
    updateMeter(running, 900000)
    runFor(running, 120000)
    check(running.operatingTime == 33 * 3600000, "native meter advanced by six game hours")
    local drainedMachine = handover("drained-before-save")
    runFor(drainedMachine, 250)
    drainedMachine.motorState = MotorState.OFF
    ADS_Consumables.drainFluid(drainedMachine, "motorOil", 1)
    local poured = handover("pour-in-progress")
    poured.spec_AdvancedDamageSystem.consumables.motorOil.level = 0.6
    check(ADS_Consumables.addFluidVolume(poured, "motorOil", 0.1, nil, true) > 0
        and not mission.adsInitialSetup.vehicles[poured], "even an unflushed pour protects the machine")
    local missingFilter = handover("removed-filter")
    check(ADS_Consumables.dismantleConsumable(missingFilter, "airFilter"), "removed air filter")
    local function savePending(machine, key)
        local spec = machine.spec_AdvancedDamageSystem
        xml:setValue(key .. "#operatingTime", machine.operatingTime / 1000)
        xml:setValue(key .. ".ads#realOperatingTime", spec.realOperatingTime)
        xml:setValue(key .. ".ads#serviceIntervalHours", spec.serviceIntervalHours)
        xml:setValue(key .. ".ads#serviceIntervalResetOperatingHours", spec.serviceIntervalResetOperatingHours)
        ADS_UsedVehicles.saveState(machine, xml, key .. ".ads")
        return xml:getValue(key .. ".ads#pendingSetupSeed")
    end
    check(savePending(untouchedMachine, "pending") == history.seed, "parked handover persists its seed")
    check(savePending(used, "used") == nil, "over five minutes is protected before saving")
    check(savePending(running, "running") ~= nil and xml:getValue("running.ads#pendingSetupRuntimeMs") == 180000,
        "autosave during a brief run preserves three cumulative real minutes")
    check(savePending(drainedMachine, "drained") == nil, "manual service cannot be lost after a restart")
    check(savePending(missingFilter, "filter") == nil, "replay must not duplicate a removed filter")
    mission.adsInitialSetup, mission.missionInfo, hasSaveSettings = nil, nil, true
    begin()
    check(mission.adsInitialSetup.waitForPath, "late save directory keeps a provisional setup")
    local function restorePending(key, id)
        local machine = makeSpecialVehicle()
        machine.uniqueId, machine.propertyState = id, VehiclePropertyState.OWNED
        ADS_Main.vehicles[id] = machine
        machine.operatingTime = 0
        ADS_UsedVehicles.loadState(machine, xml, key .. ".ads")
        -- Vehicle.lua restores its own meter after specialization onPostLoad.
        machine.operatingTime = xml:getValue(key .. "#operatingTime") * 1000
        local spec = machine.spec_AdvancedDamageSystem
        spec.realOperatingTime = xml:getValue(key .. ".ads#realOperatingTime")
        spec.serviceIntervalHours = xml:getValue(key .. ".ads#serviceIntervalHours")
        spec.serviceIntervalResetOperatingHours = xml:getValue(key .. ".ads#serviceIntervalResetOperatingHours")
        ADS_Maintenance.ensureBaselineLogEntry(machine)
        return machine, spec.components
    end
    local parked, oldParked = restorePending("pending", "parked")
    mission.missionInfo, mission.adsSetupWasPending = {savegameDirectory = "testSave"}, true
    check(mission.adsInitialSetup.restoredFleet and ADS_Config.isFirstSetup(), "late pending marker accepts restored handovers")
    local before, oldBefore = restorePending("used", "before")
    local after, oldAfter = restorePending("running", "after")
    local exact, oldExact = restorePending("running", "exact")
    mission.missionInfo.timeScale = 10
    runFor(after, 120001)
    runFor(exact, 120000)
    after.motorState, exact.motorState = MotorState.OFF, MotorState.OFF
    check(mission.adsInitialSetup.vehicles[parked].seed == history.seed
        and mission.adsInitialSetup.vehicles[before] == nil, "only marked machines restored")
    finish(mission.adsInitialSetup, {vehicleLifespan = 200, consumablesWearMultiplier = 0.5})
    check(parked.spec_AdvancedDamageSystem.components ~= oldParked, "untouched machine rebuilt after restart")
    check(exact.spec_AdvancedDamageSystem.components ~= oldExact, "exactly five real minutes across restart still eligible")
    MotorState, g_modIsLoaded = oldMotorState, oldMods
    near(parked:getServiceInterval(), 10, "new interval applied to parked machine")
    check(before.spec_AdvancedDamageSystem.components == oldBefore and after.spec_AdvancedDamageSystem.components == oldAfter,
        "work before or after restart protects the machine")
    check(not mission.adsSetupWasPending and not mission.adsInitialSetup and commits == 1 and broadcasts == 1,
        "dedicated setup commits once")
    mission.adsSetupReplayRequired, mission.adsSetupAwaitingSave = nil, nil
    ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = originalRate, originalLife
    hasSaveSettings, commits, broadcasts = false, 0, 0
    g_isDedicatedServer = nil
    begin()
    check(mission.adsInitialSetup ~= nil, "shared settings do not suppress a new save")
    local restored = makeSpecialVehicle()
    ADS_UsedVehicles.loadState(restored, xml, "vehicle.ads")
    check(mission.adsInitialSetup == nil, "saved ADS vehicle suppresses setup even without its settings file")

    begin()
    finish(mission.adsInitialSetup, nil)
    check(mission.adsInitialSetup == nil and commits == 0, "unconfirmed dismissal keeps current settings")
    begin()
    finish(mission.adsInitialSetup, {vehicleLifespan = 200, consumablesWearMultiplier = 0/0})
    check(mission.adsInitialSetup == nil and commits == 0, "invalid draft cannot partially apply")
    begin()
    local unchanged, _, oldParts = handover("unchanged")
    finish(mission.adsInitialSetup, {vehicleLifespan = originalLife, consumablesWearMultiplier = originalRate})
    check(unchanged.spec_AdvancedDamageSystem.components == oldParts and commits == 0, "no reroll on default confirmation")
    begin()
    local setup = mission.adsInitialSetup
    local owned, first = handover("owned")
    local leased, _, leasedParts = handover("leased", VehiclePropertyState.LEASED)
    local job, _, jobParts = handover("mission", VehiclePropertyState.MISSION)
    local busy, _, busyParts = handover("busy")
    busy.spec_AdvancedDamageSystem.fieldInspection.isActive = true
    local worked, _, workedParts = handover("worked")
    worked.operatingTime = worked.operatingTime + 300001
    local brief, _, briefParts = handover("brief")
    brief.operatingTime = brief.operatingTime + 250
    local briefSpec = brief.spec_AdvancedDamageSystem
    briefSpec.adsDirtyFlag_consumables = 1
    brief.raiseDirtyFlags = function(self) self.sent = true end
    ADS_Consumables.initializeSyncState(brief)
    briefSpec.consumables.motorOil.quality = briefSpec.consumables.motorOil.quality - 0.05
    check(ADS_Consumables.markDirty(brief) and brief.sent and setup.vehicles[brief] ~= nil,
        "replicating normal oil wear does not count as service")
    local live, _, liveParts = handover("live")
    live.getIsMotorStarted = function() return true end
    local serviced, _, servicedParts = handover("serviced")
    serviced.spec_AdvancedDamageSystem.maintenanceLog[2] = {isVisible = true}
    local adjusted, _, adjustedParts = handover("custom-interval")
    ADS_Maintenance.updateServiceInterval(adjusted, 36, true, false)
    local drained, _, drainedParts = handover("drained")
    ADS_Consumables.drainFluid(drained, "motorOil", 1)
    local oilLevel = drained.spec_AdvancedDamageSystem.consumables.motorOil.level
    check(setup.vehicles[drained] == nil, "manual drain revokes welcome replay")
    local deleted, _, deletedParts = handover("deleted")
    ADS_Main.vehicles.deleted = nil
    local late = makeSpecialVehicle()
    local chosen = {vehicleLifespan = 200, consumablesWearMultiplier = 0.5, systemStressGlobalMultiplier = 2}
    finish(setup, chosen)
    check(mission.adsInitialSetup == nil and commits == 1 and broadcasts == 1, "setup committed and broadcast once")
    near(ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER, 2, "stress and wear apply together")
    finish(setup, ADS_Config.WELCOME.PRESETS[3])
    check(commits == 1, "obsolete setup cannot commit again")
    check(leased.spec_AdvancedDamageSystem.components ~= leasedParts, "fresh lease included")
    check(briefSpec.components ~= briefParts, "brief start followed by shutdown allows replay")
    check(live.spec_AdvancedDamageSystem.components == liveParts, "running engine protected during confirmation")
    check(job.spec_AdvancedDamageSystem.components == jobParts and busy.spec_AdvancedDamageSystem.components == busyParts,
        "missions and busy machines protected")
    check(worked.spec_AdvancedDamageSystem.components == workedParts and serviced.spec_AdvancedDamageSystem.components == servicedParts
        and deleted.spec_AdvancedDamageSystem.components == deletedParts, "changed or removed machines protected")
    check(adjusted.spec_AdvancedDamageSystem.components == adjustedParts and adjusted:getServiceInterval() == 36,
        "concurrent manual interval remains intact")
    check(drained.spec_AdvancedDamageSystem.components == drainedParts
        and drained.spec_AdvancedDamageSystem.consumables.motorOil.level == oilLevel, "no duplicate fluid after manual drain")
    local expected = makeSpecialVehicle()
    expected.operatingTime = owned.operatingTime
    check(ADS_UsedVehicles.initializeVehicleFromHistory(expected, {seed = first.seed}), "comparison handover")
    compare(physical(owned), physical(expected), "same seed and original damage")
    near(owned:getServiceIntervalElapsedHours(), expected:getServiceIntervalElapsedHours(), "original damage drives service phase")
    near(owned:getServiceInterval(), 10, "new service interval")
    near(owned.spec_AdvancedDamageSystem.serviceIntervalWearMultiplier, 0.5, "new service rate baseline")
    check(#owned.spec_AdvancedDamageSystem.maintenanceLog == 1, "one hidden baseline after welcome")
    check(ADS_UsedVehicles.initializeVehicleFromHistory(late), "late registration succeeds")
    near(late:getServiceInterval(), 10, "late registration uses chosen service interval")
    begin()
    finish(mission.adsInitialSetup, initial)
    check(commits == 1, "an untouched selection does not undo a concurrent admin change")
    begin()
    finish(mission.adsInitialSetup, {vehicleLifespan = 220, consumablesWearMultiplier = originalRate,
        systemStressGlobalMultiplier = originalStress})
    check(commits == 2 and ADS_Config.COMPONENTS.VEHICLE_LIFESPAN == 220
        and ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER == 0.5, "only edited settings committed")
    near(ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER, 2, "concurrent frequency change is preserved")
    local current = {vehicleLifespan = 220, consumablesWearMultiplier = 0.5, systemStressGlobalMultiplier = 2}
    begin()
    ADS_UsedVehicles.finishInitialSetup(mission.adsInitialSetup,
        {vehicleLifespan = 50, consumablesWearMultiplier = 1, systemStressGlobalMultiplier = 0.3}, current)
    check(commits == 2 and ADS_Config.COMPONENTS.VEHICLE_LIFESPAN == 220, "reject edits outside named frequencies")
    begin()
    local machine, _, parts = handover("stress-only")
    local baseline = machine.spec_AdvancedDamageSystem.maintenanceLog[1]
    ADS_UsedVehicles.finishInitialSetup(mission.adsInitialSetup,
        {vehicleLifespan = 220, consumablesWearMultiplier = 0.5, systemStressGlobalMultiplier = 0.1}, current)
    check(commits == 3 and ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER == 0.1, "frequency alone is saved")
    check(machine.spec_AdvancedDamageSystem.components == parts
        and machine.spec_AdvancedDamageSystem.maintenanceLog[1] == baseline, "frequency alone never rebuilds the machine")

    -- Opting into manual starting changes the native save setting only.
    -- A previous offer cannot override another admin or bypass server sync.
    local oldDynamic, oldEvent = mission.missionDynamicInfo, SavegameSettingsEvent
    local calls = 0
    mission.missionDynamicInfo = {isMultiplayer = true}
    mission.missionInfo.automaticMotorStartEnabled = true
    current.systemStressGlobalMultiplier, current.offerManualStart = 0.1, true
    local function confirmStartChoice(disable)
        begin()
        ADS_UsedVehicles.finishInitialSetup(mission.adsInitialSetup, {
            vehicleLifespan = 220, consumablesWearMultiplier = 0.5,
            systemStressGlobalMultiplier = 0.1, disableAutostart = disable
        }, current)
    end
    check(not ADS_UsedVehicles.canOfferManualStart(), "no multiplayer offer without a replication path")
    confirmStartChoice(true)
    check(mission.missionInfo.automaticMotorStartEnabled, "no local-only change in multiplayer")
    function mission:setAutomaticMotorStartEnabled(enabled, noEventSend)
        check(enabled == false and not noEventSend, "use native manual start and permit its broadcast")
        self.missionInfo.automaticMotorStartEnabled = enabled
        calls = calls + 1
    end
    check(ADS_UsedVehicles.canOfferManualStart(), "offer appears while auto-start is enabled")
    confirmStartChoice(false)
    check(calls == 0 and mission.missionInfo.automaticMotorStartEnabled, "No keeps auto-start")
    confirmStartChoice(true)
    check(calls == 1 and not ADS_UsedVehicles.canOfferManualStart(), "Yes disables auto-start exactly once")
    confirmStartChoice(true)
    check(calls == 1, "do not reapply a stale offer")
    mission.setAutomaticMotorStartEnabled = nil
    mission.missionInfo.automaticMotorStartEnabled = true
    SavegameSettingsEvent = {sendEvent = function()
        check(not mission.missionInfo.automaticMotorStartEnabled, "setting applied before native event")
        calls = calls + 1
    end}
    confirmStartChoice(true)
    check(calls == 2, "one native event if the mission has no setter")
    SavegameSettingsEvent = oldEvent
    mission.missionDynamicInfo.isMultiplayer = false
    mission.missionInfo.automaticMotorStartEnabled = true
    confirmStartChoice(true)
    check(not mission.missionInfo.automaticMotorStartEnabled, "offline save uses its mission setting")
    check(commits == 3, "manual start alone does not write ADS defaults")
    -- The saved defaults from a different map can still be Slow. Confirming
    -- the initially selected Standard card must change the actual handover.
    ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 200
    ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 0.5
    begin()
    local inheritedSlow = handover("inherited-slow")
    near(inheritedSlow:getServiceInterval(), 10, "shared profile supplied a provisional slow interval")
    ADS_UsedVehicles.finishInitialSetup(mission.adsInitialSetup,
        ADS_Config.WELCOME.PRESETS[ADS_Config.WELCOME.DEFAULT_PRESET_INDEX], ADS_Config.WELCOME.PRESETS[1])
    near(inheritedSlow:getServiceInterval(), 5, "confirmed Standard replaces provisional slow interval")
    near(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN, 100, "confirmed Standard lifespan")
    check(commits == 4, "one commit for both Standard values")
    mission.missionDynamicInfo = oldDynamic
    mission.missionInfo.automaticMotorStartEnabled = nil
    ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER = originalStress
    ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = originalRate, originalLife
    check(broadcasts == commits, "only new choices trigger a settings broadcast")
    ADS_Config.saveToXMLFile = originalSave
    ADS_Main, ADS_SettingsChangeEvent, fileExists = originalMain, originalChanges, previousFileExists
end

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
