-- Test Lab allowlisted editors, dirty groups, scenario presets and rollback.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message .. ": " .. tostring(actual))
end

math.clamp = function(value, min, max) return math.min(math.max(value, min), max) end
AdvancedDamageSystem = {
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end,
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    getVehicleCapability = function(_, id) return id == "requiresBlowOut" or id == "hitchLubricationEnabled" end,
    sanitizeNumber = function(value, default, min, max)
        value = tonumber(value) or default
        if min ~= nil then value = math.max(value, min) end
        if max ~= nil then value = math.min(value, max) end
        return value
    end
}
ADS_TestLabDialog = {t = function(key) return key end}
ADS_Hydraulic = {hasSeparateCircuit = function(vehicle) return vehicle.separateOil == true end}
ADS_VehicleProfile = {getConsumableGrade = function() return "M" end}
ADS_Components = {
    hasComponentSystem = function() return true end,
    getComponentSystemResource = function() return 1 end,
    recalculateSystemResources = function() end,
    raiseDirty = function(vehicle) vehicle:raiseDirtyFlags(8) end,
    getComponentState = function(vehicle, id)
        local spec = vehicle.spec_AdvancedDamageSystem
        return spec.components[id] or (spec.tyres.byId[id] or {}).state
    end
}
ADS_VehiclePerformance = {
    invalidateResolvedEffects = function() end,
    setDebugEffect = function(vehicle, id, fields)
        vehicle.spec_AdvancedDamageSystem.debugEffects[id] = fields
        return true
    end,
    removeDebugEffect = function(vehicle, id) vehicle.spec_AdvancedDamageSystem.debugEffects[id] = nil end,
    isComponentBreakdown = function(id) return id ~= "RUNTIME" end,
    getActiveBreakdowns = function(vehicle) return vehicle.spec_AdvancedDamageSystem.activeBreakdowns end,
    setBreakdownProgress = function(vehicle, id, value)
        vehicle.spec_AdvancedDamageSystem.activeBreakdowns[id].breakdownProgress = value
    end,
    addBreakdown = function(vehicle, id, options)
        local spec = vehicle.spec_AdvancedDamageSystem
        spec.activeBreakdowns[id] = {componentId = "alternator", breakdownProgress = options.breakdownProgress}
        spec.components.alternator.failureTotalStress = 1
        return true
    end,
    removeBreakdown = function(vehicle, id) vehicle.spec_AdvancedDamageSystem.activeBreakdowns[id] = nil end,
    restoreComponentBreakdowns = function(vehicle, _, faults)
        for id, state in pairs(faults) do vehicle.spec_AdvancedDamageSystem.activeBreakdowns[id] = state end
    end
}
ADS_VehicleState = {
    setTrackedOperatingTime = function(vehicle, value)
        vehicle.spec_AdvancedDamageSystem.realOperatingTime = value
        vehicle.operatingTime = value
        return true
    end,
    raiseDirty = function(vehicle) vehicle:raiseDirtyFlags(16) end
}
FillType = {DIESEL = 1, ELECTRICCHARGE = 2}
ToolType = {UNDEFINED = 0}
g_currentMission = {environment = {currentDayInPeriod = 1, currentPeriod = 1, currentYear = 1}}
g_currentModName = "FS25_AdvancedDamageSystem"
g_modManager = {getModByName = function() return {version = "1.2.3"} end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/core/ADS_Thermal.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_TestLabTools.lua")

local M = ADS_TestLabTools
local spec = {
    adsDirtyFlag_consumables = 1, adsDirtyFlag_electrical = 2, adsDirtyFlag_thermal = 4,
    currentState = "ready", maintenanceLog = {}, serviceIntervalHours = 10,
    serviceIntervalResetOperatingHours = 0, realOperatingTime = 2 * 3600000,
    batterySoc = 0.8, batteryCapacityAh = 100, batteryTempC = 5,
    rawEngineTemperature = 30, engineTemperature = 27,
    components = {alternator = {resource = 1, stress = 0, installed = true, partType = "OEM"}},
    activeBreakdowns = {RUNTIME = {breakdownProgress = 0.1}},
    debugEffects = {EXAMPLE_EFFECT = {value = 0.2}},
    tyres = {byId = {tyre = {state = {resource = 0.96}}}}
}
local vehicle = {
    isServer = true, dirty = {}, dirtyCounts = {}, spec_AdvancedDamageSystem = spec,
    operatingTime = spec.realOperatingTime, fuel = 50, dirt = 0.3,
    getFullName = function() return "Test machine" end,
    getIsADSExcluded = function(self) return self.excluded == true end,
    getMotor = function() return {torqueCurve = {}} end,
    getOperatingTime = function(self) return self.operatingTime end,
    setOperatingTime = function(self, value) self.operatingTime = value end,
    getDirtAmount = function(self) return self.dirt end,
    setDirtAmount = function(self, value) self.dirt = value end,
    getOwnerFarmId = function() return 1 end,
    getConsumerFillUnitIndex = function(_, fillType) if fillType == FillType.DIESEL then return 1 end end,
    getFillUnitCapacity = function() return 100 end,
    getFillUnitFillLevel = function(self) return self.fuel end,
    addFillUnitFillLevel = function(self, _, _, delta) self.fuel = self.fuel + delta end,
    raiseDirtyFlags = function(self, flag)
        self.dirty[flag] = true
        self.dirtyCounts[flag] = (self.dirtyCounts[flag] or 0) + 1
    end
}
ADS_Consumables.initializeState(vehicle)

local function rowsById(tab)
    local result = {}
    for _, row in ipairs(M.rows(vehicle, tab)) do
        assert(result[row.id] == nil, "duplicate row: " .. row.id)
        result[row.id] = row
    end
    return result
end

local editors = rowsById("consumables")
assert(editors.transmissionHydraulicOil ~= nil and editors.hydraulicOil == nil)
assert(editors.transmissionHydraulicOilFilter ~= nil and editors.hydraulicOilFilter == nil)
equal(editors.motorOil.fields[1].id, "level", "oil level field")
equal(editors.motorOil.fields[2].id, "quality", "oil quality field")
equal(editors.motorOil.fields[2].name, "ads_ws_detail_quality", "oil quality label")
equal(editors.motorOil.fields[1].max, ADS_Consumables.getFluidLevelCeiling("motorOil"), "oil overfill bound")
equal(table.concat(editors.motorOil.tiers, ","), "LIZARD,ORIGINAL,PREMIUM", "oil tier choices")
equal(editors.battery.fields[1].id, "health", "battery health field")
equal(editors.battery.fields[2].id, "batterySoc", "battery charge field grouped with health")
assert(editors.batterySoc == nil)
equal(editors.airFilter.fields[1].id, "clogging", "air filter total clogging field")
equal(editors.airFilter.fields[2].id, "permanentClogging", "air filter permanent clogging field")
assert(editors.hitchLubrication.isGrease and editors.hitchLubrication.tiers ~= nil)
equal(editors.radiatorClogging.fields[1].id, "clogging", "radiator embedded clogging field")
assert(editors.radiatorClogging.tiers == nil and editors.engineDeposits.tiers == nil)
vehicle.separateOil = true
local utto, hvlp = spec.transmissionHydraulicLubricationLevel, spec.hydraulicLubricationLevel
spec.transmissionHydraulicLubricationLevel, spec.hydraulicLubricationLevel = 0.7, 0.35
local separateEditors = rowsById("consumables")
near(separateEditors.transmissionHydraulicOil.lubrication, 0.7, "transmission badge uses applied UTTO")
near(separateEditors.hydraulicOil.lubrication, 0.35, "hydraulic badge uses applied HVLP")
spec.transmissionHydraulicLubricationLevel, spec.hydraulicLubricationLevel = utto, hvlp
assert(separateEditors.hydraulicOil ~= nil and separateEditors.hydraulicOilFilter ~= nil)
equal(separateEditors.transmissionHydraulicOil.name, "ads_inspection_transmission_fluid", "separate transmission oil")
vehicle.separateOil = false
spec.consumables.oilFilter.installed = false
assert(rowsById("consumables").oilFilter == nil)
local oil = spec.consumables.motorOil
local initialOilLevel, initialOilTier = oil.level, oil.tier
equal(M.apply(vehicle, "consumables", "oilFilter.clogging", "0.5", ""), false, "missing filter rejected")
equal(M.apply(vehicle, "consumables", "oilFilter", "", "clogging=0.5 tier=PREMIUM"), false, "missing filter group rejected")
equal(M.apply(vehicle, "consumables", "hydraulicOil", "", "tier=PREMIUM"), false, "shared hydraulic circuit has no separate oil")

equal(M.apply(vehicle, "consumables", "airFilter.clogging", "nan", ""), false, "NaN rejected")
equal(M.apply(vehicle, "consumables", "airFilter.clogging", "1e309", ""), false, "infinity rejected")
equal(M.apply(vehicle, "consumables", "airFilter.clogging", "1.1", ""), false, "range checked")
equal(M.apply(vehicle, "consumables", "motorOil.installed", "0", ""), false, "raw path rejected")
equal(M.apply(vehicle, "consumables", "airFilter.clogging", "0.5", "extra"), false, "extra payload rejected")
equal(M.apply(vehicle, "consumables", "motorOil", "0.5", "level=0.5"), false, "mixed input forms rejected")
equal(M.apply(vehicle, "consumables", "motorOil", "", "level=0.5 quality=1.1 tier=PREMIUM"), false, "invalid quality rejects group")
equal(M.apply(vehicle, "consumables", "motorOil", "", "level=0.5 tier=UNKNOWN"), false, "unknown tier rejects group")
equal(M.apply(vehicle, "consumables", "motorOil", "", "level=0.5 level=0.6"), false, "duplicate field rejects group")
equal(M.apply(vehicle, "consumables", "airFilter", "", "clogging=0.3 permanentClogging=0.4 tier=PREMIUM"), false,
    "contradictory air filter fields rejected together")
equal(M.apply(vehicle, "consumables", "radiatorClogging", "", "tier=PREMIUM"), false, "radiator has no grade")
equal(M.apply(vehicle, "scenario", "snapshot", "1", ""), false, "one-click value rejected")
equal(M.apply(vehicle, "scenario", "restore", "", ""), false, "no initial snapshot")
assert(not next(vehicle.dirty), "invalid actions raised no dirty flags")
near(oil.level, initialOilLevel, "invalid groups did not alter oil level")
equal(oil.tier, initialOilTier, "invalid groups did not change oil tier")
local oilReplacementDate = oil.lastReplacementDate
assert(M.apply(vehicle, "consumables", "motorOil", "", "level=1.15 quality=0.7 tier=PREMIUM"))
near(oil.level, 1.15, "overfull oil level")
near(oil.quality, 0.7, "changed oil quality")
equal(oil.tier, "PREMIUM", "changed oil tier")
equal(oil.lastReplacementDate, oilReplacementDate, "debug tier change is not a replacement")
equal(vehicle.dirtyCounts[1], 1, "multi-field edit refreshes consumables once")

assert(M.apply(vehicle, "consumables", "airFilter.permanentClogging", "0.7", ""))
near(spec.engineAirSupplyLevel, 0.3, "permanent clogging updates the derived air supply")
assert(M.apply(vehicle, "consumables", "airFilter.clogging", "0.2", ""))
near(spec.consumables.airFilter.permanentClogging, 0.7, "lower total preserves the permanent floor")
near(spec.consumables.airFilter.clogging, 0.7, "server enforces the same floor as the editor")
near(spec.engineAirSupplyLevel, 0.3, "the permanent floor limits the air supply")
assert(M.apply(vehicle, "consumables", "airFilter", "", "clogging=0.6 permanentClogging=0.3 tier=LIZARD"))
near(spec.consumables.airFilter.permanentClogging, 0.3, "grouped permanent clogging")
near(spec.engineAirSupplyLevel, 0.4, "grouped clogging recalculates supply")
equal(spec.consumables.airFilter.tier, "LIZARD", "grouped filter tier")
assert(M.apply(vehicle, "consumables", "radiatorClogging", "", "clogging=0.33"))
near(spec.radiatorClogging, 0.33, "grouped radiator edit")
assert(M.apply(vehicle, "consumables", "batterySoc", "0.25", ""))
near(spec.batterySoc, 0.25, "charge is authoritative")
assert(spec.batteryChargeAh > 0 and spec.batteryChargeAh < 25, "charge is based on cold effective capacity")
assert(vehicle.dirty[1] and vehicle.dirty[2], "consumable and electrical streams dirtied")
local electricalCalls = vehicle.dirtyCounts[2]
local consumableCalls = vehicle.dirtyCounts[1]
assert(M.apply(vehicle, "consumables", "battery", "", "health=0.6 batterySoc=0.5 tier=PREMIUM"))
near(spec.batterySoc, 0.5, "grouped battery charge")
near(spec.consumables.battery.health, 0.6, "grouped battery health")
equal(spec.consumables.battery.tier, "PREMIUM", "grouped battery tier")
equal(vehicle.dirtyCounts[1], consumableCalls + 1, "grouped battery update dirties consumables once")
equal(vehicle.dirtyCounts[2], electricalCalls + 1, "grouped battery update dirties electrical once")

local grease = spec.consumables.hitchLubrication
grease.greaseShares = {LIZARD = 0.3, ORIGINAL = 0.6, PREMIUM = 0.1}
ADS_Consumables.normalizeState(vehicle)
assert(M.apply(vehicle, "consumables", "hitchLubrication", "", "level=0.4"))
near(grease.level, 0.4, "grease amount changed")
near(grease.greaseShares.LIZARD, 0.3, "level edit preserves grease mixture")
equal(grease.tier, "ORIGINAL", "mixture retains its dominant type")

local originalHours = ADS_VehicleState.setTrackedOperatingTime
ADS_VehicleState.setTrackedOperatingTime = function() return false end
equal(M.apply(vehicle, "scenario", "neglected", "", ""), false, "hour update failure stops the preset")
near(spec.components.alternator.resource, 1, "failed preset leaves condition intact")
ADS_VehicleState.setTrackedOperatingTime = originalHours

assert(M.apply(vehicle, "scenario", "snapshot", "", ""))
assert(M.apply(vehicle, "consumables", "motorOil", "", "tier=LIZARD"))
assert(M.apply(vehicle, "consumables", "battery", "", "health=0.3 batterySoc=0.1 tier=LIZARD"))
assert(M.apply(vehicle, "consumables", "hitchLubrication", "", "level=0.25 tier=PREMIUM"))
near(grease.level, 0.25, "combined amount/type edit")
equal(grease.tier, "PREMIUM", "grease tier follows changed mixture")
near(grease.greaseShares.PREMIUM, 1, "explicit type edit replaces the real grease mixture")
near(grease.greaseShares.LIZARD, 0, "explicit type edit clears the old share")
assert(M.apply(vehicle, "scenario", "neglected", "", ""))
near(spec.components.alternator.resource, 0.4, "neglected age")
near(ADS_Maintenance.getServiceIntervalElapsedHours(vehicle), 18, "overdue reminder")
assert(M.apply(vehicle, "scenario", "multiple", "", ""))
near(spec.activeBreakdowns.RADIATOR_FAILURE.breakdownProgress, 0.75, "fault progress")
assert(not M.apply(vehicle, "vehicle", "dirt", "0.5", "freeze"))
assert(not M.apply(vehicle, "vehicle", "rawEngineTemperature", "120", "unknown"))
assert(M.apply(vehicle, "vehicle", "rawEngineTemperature", "29", "hold"))
near(spec.engineTemperature, 30, "hold uses the live server reading")
assert(rowsById("vehicle").rawEngineTemperature.frozen)
assert(M.rows(vehicle, "vehicle")[1].id == "reinitialize")
assert(not M.apply(vehicle, "override", "ambient", "61", ""))
assert(not M.apply(vehicle, "override", "ambient", "1e309", ""))
assert(not M.apply(vehicle, "override", "engineTemperature", "0", ""))
assert(M.apply(vehicle, "override", "ambient", "-15", ""))
assert(M.apply(vehicle, "override", "thermostat", "0", ""))
assert(rowsById("vehicle").thermostat.manual and rowsById("vehicle").thermostat.value == 0)
local sampled, payload = M.apply(vehicle, "telemetry", "thermal", "thermostat", "")
assert(sampled and payload:find("ambient=-15", 1, true) and payload:find("current=0", 1, true))
assert(M.apply(vehicle, "override", "thermostat", "", ""))
assert(not rowsById("vehicle").thermostat.manual)
assert(M.apply(vehicle, "resetOverrides", "resetOverrides", "", ""))
assert(spec.testLabFrozenTemperatures == nil and spec.testLabThermalOverrides == nil)
assert(not M.apply(vehicle, "reinitialize", "reinitialize", "invalid", ""))
local used = ADS_UsedVehicles
ADS_UsedVehicles = {isVehicleForSale = function() return false end,
    reinitializeVehicle = function(target, options) return target == vehicle and options.pattern == "careful" end}
assert(M.apply(vehicle, "reinitialize", "reinitialize", "careful", ""))
ADS_UsedVehicles = used
assert(M.apply(vehicle, "vehicle", "rawEngineTemperature", "74.25", "freeze"))
near(spec.rawEngineTemperature, 74.25, "typed temperature kept exactly")
assert(M.apply(vehicle, "vehicle", "rawEngineTemperature", "74.25", "resume"))
assert(spec.testLabFrozenTemperatures == nil)
assert(M.apply(vehicle, "vehicle", "rawEngineTemperature", "120", "freeze"))
assert(vehicle.dirty[4] and vehicle.dirty[8] and vehicle.dirty[16], "thermal, components and hours streams dirtied")
local ok, message = M.apply(vehicle, "vehicle", "fuel", "0.25", "")
equal(ok, true, "fuel edit")
equal(message, nil, "successful fuel edit has no error")
assert(M.apply(vehicle, "vehicle", "dirt", "0.7", ""))
assert(M.apply(vehicle, "vehicle", "torque", "-0.2", ""))
spec.debugEffects.ORDERING_TEST = {z = 2, a = 1}
local log, realPrint = {}, print
print = function(line) log[#log + 1] = line end
assert(M.apply(vehicle, "scenario", "report", "", ""))
print = realPrint
local report = table.concat(log, "\n")
assert(report:find("ADS Test Lab v1.2.3", 1, true))
assert(report:find("Debug effect ORDERING_TEST / a=1, z=2", 1, true))
assert(report:find("motorOil.tier = LIZARD", 1, true))

spec.activeBreakdowns.RUNTIME.breakdownProgress = 0.5
spec.debugEffects.EXAMPLE_EFFECT.value = 0.4
spec.tyres.byId.tyre.state.resource = 0.1
assert(M.apply(vehicle, "scenario", "restore", "", ""))
near(spec.components.alternator.resource, 1, "component resource restored")
equal(spec.components.alternator.failureTotalStress, nil, "failure assessment restored")
equal(spec.activeBreakdowns.RADIATOR_FAILURE, nil, "new component fault removed")
near(spec.activeBreakdowns.RUNTIME.breakdownProgress, 0.5, "automatic state kept")
near(spec.debugEffects.EXAMPLE_EFFECT.value, 0.2, "debug parameters copied before mutation")
equal(spec.debugEffects.ENGINE_TORQUE_MODIFIER, nil, "new debug effect removed")
near(spec.tyres.byId.tyre.state.resource, 0.96, "tyre resource restored")
assert(spec.testLabFrozenTemperatures == nil, "snapshot restores previous simulation mode")
near(spec.engineTemperature, 27, "smoothed temperature restored")
near(spec.rawEngineTemperature, 30, "raw temperature restored")
equal(oil.tier, "PREMIUM", "oil tier restored")
near(oil.quality, 0.7, "oil quality restored")
near(oil.level, 1.15, "oil level restored")
equal(spec.consumables.battery.tier, "PREMIUM", "battery tier restored")
near(spec.batterySoc, 0.5, "battery charge restored")
near(spec.consumables.battery.health, 0.6, "battery health restored")
near(grease.greaseShares.LIZARD, 0.3, "original grease composition restored")
near(grease.greaseShares.ORIGINAL, 0.6, "dominant grease share restored")
near(grease.level, 0.4, "original grease amount restored")
equal(grease.tier, "ORIGINAL", "dominant grease type restored")
near(ADS_Utils.getOperatingHours(vehicle), 2, "operating counter restored")
near(vehicle.fuel, 25, "native fuel stays edited")
near(vehicle.dirt, 0.7, "native dirt stays edited")
assert(M.apply(vehicle, "scenario", "restore", "", ""), "snapshot can be reused")

assert(ADS_Consumables.replaceConsumable(vehicle, "motorOil", "PREMIUM"))
assert(M.apply(vehicle, "consumables", "motorOil", "", "tier=LIZARD"))
equal(M.apply(vehicle, "scenario", "restore", "", ""), false, "tier edit cannot conceal a real replacement")
assert(M.apply(vehicle, "scenario", "snapshot", "", ""))
spec.maintenanceLog[1] = {}
equal(M.apply(vehicle, "scenario", "restore", "", ""), false, "snapshot cannot bypass service history")
spec.currentState = "inspection"
equal(M.apply(vehicle, "vehicle", "dirt", "0", ""), false, "edits blocked during service")
vehicle.isServer = false
equal(M.apply(vehicle, "scenario", "snapshot", "", ""), false, "client cannot apply")

ADS_ImplementState = {
    isSupportedImplementProfile = function() return false end,
    isFrontHopperModel = function() return false end
}
local loaderSpec = {implementCapabilities = {isTractorFrontLoader = true}, adsDirtyFlag_consumables = 1}
local loader = {isServer = true, spec_AdvancedDamageSystemImplement = loaderSpec,
    dirty = {}, dirtyCounts = {}, raiseDirtyFlags = vehicle.raiseDirtyFlags}
equal(#M.rows(loader, "consumables"), 0, "a loading implement has no editable points")
assert(loaderSpec.consumables == nil)
ADS_Consumables.initializeImplementState(loader)
local loaderRows = M.rows(loader, "consumables")
equal(#loaderRows, 1, "only the front-loader joints are applicable")
equal(loaderRows[1].id, "implementJointLubrication", "front-loader grease editor")
assert(loaderRows[1].isGrease)
assert(M.apply(loader, "consumables", loaderRows[1].id, "", "level=0.2 tier=PREMIUM"))
local loaderGrease = loaderSpec.consumables.implementJointLubrication
near(loaderGrease.level, 0.2, "front-loader grease level")
near(loaderGrease.greaseShares.PREMIUM, 1, "front-loader grease composition")
equal(loaderSpec.consumables._lastSync.implementJointLubricationGreasePREMIUM, 1, "implement sync tracks the new mixture")
equal(loader.dirtyCounts[1], 1, "front-loader consumable edit raises its own dirty flag once")
print("ADS Test Lab tools checks passed")
