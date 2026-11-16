-- Separate hydraulic oil (HVLP) consumable: which oil the hydraulics use, the
-- UTTO name beside it, tier protection and viscosity, ageing by pressure and
-- heat, leak routing, warranty/leasing factor lists, savegame migration from
-- the UTTO, save and the network stream (scripts/core/ADS_Consumables.lua).
-- Run: python tests/run_tests.py ADS_HydraulicOilConsumableTest.lua
local checks = 0
local function check(condition, message)
    checks = checks + 1
    if not condition then error(message, 2) end
end
local function equal(actual, expected, message)
    check(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, tolerance, message)
    check(type(actual) == "number" and math.abs(actual - expected) <= tolerance,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = math.clamp or function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        local result = tonumber(value)
        if result == nil or result ~= result then result = tonumber(fallback) or 0 end
        if minValue ~= nil then result = math.max(result, minValue) end
        if maxValue ~= nil then result = math.min(result, maxValue) end
        return result
    end,
    getVehicleCapability = function() return false end,
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end
}
ADS_Hydraulic = {
    hasSeparateCircuit = function(vehicle) return vehicle.separate == true end,
    getWorkPressureRatio = function(vehicle) return vehicle.pressure or 0 end
}
ADS_Components = {hasComponentSystem = function() return true end}
local effects = {}
ADS_VehiclePerformance = {resolveEffect = function(_, id) return effects[id] end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables
local C = ADS_Config.CONSUMABLES

local function makeVehicle(separate)
    local vehicle = {isServer = true, separate = separate, spec_AdvancedDamageSystem = {}}
    vehicle.getIsMotorStarted = function() return true end
    M.initializeState(vehicle)
    vehicle.spec_AdvancedDamageSystem.dynamicMotorLoad = 0.5
    vehicle.spec_AdvancedDamageSystem.transmissionTemperature = 70
    local consumables = vehicle.spec_AdvancedDamageSystem.consumables
    for _, key in ipairs({"motorOil", "transmissionHydraulicOil", "hydraulicOil", "coolant"}) do
        consumables[key].level = 1.0
    end
    return vehicle
end

-- ----------------------------------------------------------
--                  WHICH OIL, WHICH NAME
-- ----------------------------------------------------------

local shared, separate = makeVehicle(false), makeVehicle(true)
equal(M.getHydraulicOilKey(shared), "transmissionHydraulicOil", "shared hydraulics use the UTTO")
equal(M.getHydraulicOilKey(separate), "hydraulicOil", "separate hydraulics use their own oil")
equal(select(2, M.getHydraulicOilKey(separate)), "hydraulicOilFilter", "and their own filter")
check(not M.isConsumableApplicable(shared, "hydraulicOil"), "no hydraulic oil on a shared circuit")
check(M.isConsumableApplicable(separate, "hydraulicOil") and M.isConsumableApplicable(separate, "hydraulicOilFilter"),
    "hydraulic oil and filter on a separate circuit")
check(M.isConsumableApplicable(separate, "transmissionHydraulicOil"), "the transmission keeps its UTTO")
equal(M.getConsumableNameKey(separate, "transmissionHydraulicOil", "ads_ws_consumable_transmission_hydraulic_oil"),
    "ads_inspection_transmission_fluid", "beside separate hydraulics the UTTO is the transmission oil")
equal(M.getConsumableNameKey(shared, "transmissionHydraulicOil", "ads_ws_consumable_transmission_hydraulic_oil"),
    "ads_ws_consumable_transmission_hydraulic_oil", "a shared UTTO keeps its name")
check(M.FLUID_KEYS.hydraulicOil and M.REPLACEABLE_KEYS.hydraulicOil and M.REPLACEABLE_KEYS.hydraulicOilFilter,
    "the hydraulic oil is a replaceable fluid")

-- ----------------------------------------------------------
--               TIER PROTECTION AND VISCOSITY
-- ----------------------------------------------------------

local expectedScales = {LIZARD = 1.5, ORIGINAL = 1.0, PREMIUM = 0.7}
local expectedViscosity = {LIZARD = 1.25, ORIGINAL = 1.0, PREMIUM = 0.8}
for tier, scale in pairs(expectedScales) do
    local vehicle = makeVehicle(true)
    vehicle.spec_AdvancedDamageSystem.consumables.hydraulicOil.tier = tier
    near(M.getOilStressScale(vehicle, "hydraulicOil", "heavyLift"), scale, 1e-6, tier .. " protects the hydraulics")
    near(M.getHydraulicOilViscosityMultiplier(vehicle), expectedViscosity[tier], 1e-6, tier .. " viscosity")
end
local utto = makeVehicle(false)
utto.spec_AdvancedDamageSystem.consumables.hydraulicOil.tier = "LIZARD"
near(M.getHydraulicOilViscosityMultiplier(utto), 1.0, 1e-6, "a shared UTTO has no grade multiplier")

-- ----------------------------------------------------------
--                         AGEING
-- ----------------------------------------------------------

local function hoursToBadQuality(tier, pressure, temperature)
    local vehicle = makeVehicle(true)
    local spec = vehicle.spec_AdvancedDamageSystem
    vehicle.pressure = pressure
    spec.hydraulicOilTemperature = temperature
    spec.consumables.hydraulicOil.tier = tier
    spec.consumables.hydraulicOilFilter.tier = "PREMIUM"
    local stepMs, elapsedMs = 5 * 60 * 1000, 0
    while spec.consumables.hydraulicOil.quality > C.HVLP_OIL_BAD_QUALITY_THRESHOLD and elapsedMs < 300 * 3600 * 1000 do
        M.updateHydraulicConsumables(vehicle, stepMs)
        elapsedMs = elapsedMs + stepMs
        if elapsedMs % (10 * 3600 * 1000) == 0 then spec.consumables.hydraulicOilFilter.clogging = 0 end
    end
    return elapsedMs / (3600 * 1000)
end
local lightLizard = hoursToBadQuality("LIZARD", 0.3, 50)
local lightOriginal = hoursToBadQuality("ORIGINAL", 0.3, 50)
local lightPremium = hoursToBadQuality("PREMIUM", 0.3, 50)
check(lightLizard < lightOriginal and lightOriginal < lightPremium, "tier order of oil life")
check(lightOriginal > 30, "HVLP outlasts the UTTO service interval in light work: " .. lightOriginal)
check(hoursToBadQuality("LIZARD", 0.95, 85) < lightLizard * 0.7, "pressure and heat break cheap oil down")
check(hoursToBadQuality("PREMIUM", 0.95, 85) > lightPremium * 0.8, "premium oil hardly reacts")
local sharedAged = makeVehicle(false)
M.updateHydraulicConsumables(sharedAged, 3600 * 1000)
equal(sharedAged.spec_AdvancedDamageSystem.consumables.hydraulicOil.quality, 1.0, "no ageing without separate hydraulics")

-- ----------------------------------------------------------
--                          LEAKS
-- ----------------------------------------------------------

local function levelLoss(vehicle, key, update)
    local before = vehicle.spec_AdvancedDamageSystem.consumables[key].level
    update(vehicle, 3600 * 1000)
    return before - vehicle.spec_AdvancedDamageSystem.consumables[key].level
end
local function lossesWith(effectId)
    effects = effectId ~= nil and {[effectId] = {value = 2}} or {}
    local losses = {
        sharedUtto = levelLoss(makeVehicle(false), "transmissionHydraulicOil", M.updateTransmissionHydraulicConsumables),
        separateUtto = levelLoss(makeVehicle(true), "transmissionHydraulicOil", M.updateTransmissionHydraulicConsumables),
        separateHvlp = levelLoss(makeVehicle(true), "hydraulicOil", M.updateHydraulicConsumables)
    }
    effects = {}
    return losses
end
local base = lossesWith(nil)
local hydraulicLeak = lossesWith("HYDRAULIC_OIL_CONSUMPTION_MODIFIER")
local transmissionLeak = lossesWith("TRANSMISSION_OIL_CONSUMPTION_MODIFIER")
near(hydraulicLeak.sharedUtto, base.sharedUtto * 3, 1e-9, "a hydraulic leak drains the shared UTTO")
near(hydraulicLeak.separateUtto, base.separateUtto, 1e-9, "a hydraulic leak spares the UTTO beside separate hydraulics")
near(hydraulicLeak.separateHvlp, base.separateHvlp * 3, 1e-9, "a hydraulic leak drains the hydraulic oil")
near(transmissionLeak.separateUtto, base.separateUtto * 3, 1e-9, "a transmission leak drains the UTTO")
near(transmissionLeak.separateHvlp, base.separateHvlp, 1e-9, "a transmission leak spares the hydraulic oil")
near(transmissionLeak.sharedUtto, base.sharedUtto * 3, 1e-9, "a transmission leak drains the shared UTTO")

-- ----------------------------------------------------------
--               WARRANTY AND LEASING FACTORS
-- ----------------------------------------------------------

local lists = ADS_Config.MAINTENANCE.CONDITION_MONITOR.STRESS_FACTORS
local function contains(list, value)
    for _, entry in ipairs(list) do if entry == value then return true end end
    return false
end
check(contains(M.getMaintenanceFactorIds(shared, "transmissionHydraulicOil", lists), "hydraulicCavitation"),
    "a shared UTTO answers for the hydraulics")
check(not contains(M.getMaintenanceFactorIds(separate, "transmissionHydraulicOil", lists), "hydraulicCavitation"),
    "beside separate hydraulics the UTTO does not")
check(contains(M.getMaintenanceFactorIds(separate, "transmissionHydraulicOil", lists), "transmissionLubricationStress"),
    "the UTTO keeps the transmission factors")
check(contains(M.getMaintenanceFactorIds(separate, "hydraulicOil", lists), "hydraulicLubricationDeficit"),
    "the hydraulic oil answers for the hydraulics")

-- ----------------------------------------------------------
--                 SAVEGAME MIGRATION AND SAVE
-- ----------------------------------------------------------

local function makeXml(values)
    values = values or {}
    return {
        values = values,
        setValue = function(_, key, value) values[key] = value end,
        getValue = function(_, key, default)
            if values[key] == nil then return default end
            return values[key]
        end
    }
end
local old = makeVehicle(true)
local oldXml = makeXml({
    ["v.consumables.transmissionHydraulicOil#level"] = 0.7,
    ["v.consumables.transmissionHydraulicOil#quality"] = 0.6,
    ["v.consumables.transmissionHydraulicOil#tier"] = "PREMIUM",
    ["v.consumables.transmissionHydraulicOilFilter#clogging"] = 0.4,
    ["v.consumables.transmissionHydraulicOil#replacementHours"] = 120
})
M.loadState(old, oldXml, "v")
M.finalizeLoadedState(old)
local oldOil = old.spec_AdvancedDamageSystem.consumables.hydraulicOil
near(oldOil.level, 0.7, 1e-9, "an old save takes the hydraulic oil level over from the UTTO")
near(oldOil.quality, 0.6, 1e-9, "and its quality")
equal(oldOil.tier, "PREMIUM", "and its tier")
equal(oldOil.lastReplacementOperatingHours, 120, "and its replacement hours")
near(old.spec_AdvancedDamageSystem.consumables.hydraulicOilFilter.clogging, 0.4, 1e-9, "the filter likewise")

local saveXml = makeXml()
old.spec_AdvancedDamageSystem.consumables.hydraulicOil.quality = 0.55
M.saveState(old, saveXml, "v")
equal(saveXml.values["v.consumables.hydraulicOil#quality"], 0.55, "separate hydraulics save their oil")
local reloaded = makeVehicle(true)
M.loadState(reloaded, saveXml, "v")
M.finalizeLoadedState(reloaded)
near(reloaded.spec_AdvancedDamageSystem.consumables.hydraulicOil.quality, 0.55, 1e-9,
    "a saved hydraulic oil is not migrated again")
local sharedXml = makeXml()
M.saveState(shared, sharedXml, "v")
equal(sharedXml.values["v.consumables.hydraulicOil#level"], nil, "a shared circuit saves no hydraulic oil")
local sharedOld = makeVehicle(false)
M.loadState(sharedOld, makeXml({["v.consumables.transmissionHydraulicOil#quality"] = 0.3}), "v")
M.finalizeLoadedState(sharedOld)
near(sharedOld.spec_AdvancedDamageSystem.consumables.hydraulicOil.quality, 1.0, 1e-9,
    "a shared circuit takes nothing over")

-- ----------------------------------------------------------
--                         STREAM
-- ----------------------------------------------------------

local queue, readIndex = {}, 0
local function push(value) queue[#queue + 1] = value; return value end
local function pop() readIndex = readIndex + 1; return queue[readIndex] end
streamWriteFloat32, streamWriteUInt8, streamWriteBool = function(_, v) push(v) end, function(_, v) push(v) end,
    function(_, v) return push(v) end
streamReadFloat32, streamReadUInt8, streamReadBool = pop, pop, pop
M.writeStream(old, 1)
local client = makeVehicle(true)
M.readStream(client, 1)
equal(readIndex, #queue, "stream reads exactly what was written")
near(client.spec_AdvancedDamageSystem.consumables.hydraulicOil.quality, 0.55, 1e-6, "client receives the oil quality")
equal(client.spec_AdvancedDamageSystem.consumables.hydraulicOil.tier, "PREMIUM", "client receives the tier")
near(client.spec_AdvancedDamageSystem.consumables.hydraulicOilFilter.clogging, 0.4, 1e-6, "client receives the filter")
equal(client.spec_AdvancedDamageSystem.consumables.hydraulicOil.lastReplacementOperatingHours, 120,
    "client receives the replacement hours")

-- Field work persists every slot flag and preserves the stream layout.
local fittedStreamLength = #queue
for _, key in ipairs(M.FIELD_FILTER_KEYS) do
    equal(M.isConsumableInstalled(reloaded, key), true, "legacy save defaults to fitted: " .. key)
    M.getConsumableState(old, key).installed = false
end
M.saveState(old, saveXml, "v")
M.loadState(reloaded, saveXml, "v")
M.finalizeLoadedState(reloaded)
queue, readIndex = {}, 0
M.writeStream(old, 1)
M.readStream(client, 1)
equal(#queue, fittedStreamLength, "the filter flag does not append a stream field")
equal(readIndex, #queue, "the stream still reads exactly what was written")
for _, key in ipairs(M.FIELD_FILTER_KEYS) do
    equal(M.isConsumableInstalled(reloaded, key), false, "save preserves empty slot: " .. key)
    equal(M.isConsumableInstalled(client, key), false, "stream preserves empty slot: " .. key)
end
equal(M.getConsumableState(client, "hydraulicOilFilter").tier, M.getConsumableState(old, "hydraulicOilFilter").tier,
    "a missing filter still carries its quality tier")

-- ----------------------------------------------------------
--                        OVERFILL
-- ----------------------------------------------------------

-- The excess leaves with the work of the hydraulics; the aerated oil lubricates worse.
do
    local overfill = C.HVLP_OIL_OVERFILL
    local working, idle = makeVehicle(true), makeVehicle(true)
    working.pressure, idle.pressure = 1.0, 0.0
    local ceiling = M.getFluidLevelCeiling("hydraulicOil")
    working.spec_AdvancedDamageSystem.consumables.hydraulicOil.level = ceiling
    idle.spec_AdvancedDamageSystem.consumables.hydraulicOil.level = ceiling
    M.updateHydraulicConsumables(working, 1)
    near(working.spec_AdvancedDamageSystem.hydraulicLubricationLevel, 1 - overfill.LUBRICATION_LOSS, 0.01,
        "a full overfill lowers the hydraulic lubrication")
    local stepMs, elapsedMs = 60 * 1000, 0
    while working.spec_AdvancedDamageSystem.consumables.hydraulicOil.level > 1.10 and elapsedMs < 10 * 3600 * 1000 do
        M.updateHydraulicConsumables(working, stepMs)
        M.updateHydraulicConsumables(idle, stepMs)
        elapsedMs = elapsedMs + stepMs
    end
    near(elapsedMs / 3600000, 0.5, 0.15, "full work pressure throws the excess out to 1.10 in about 30 min")
    check(idle.spec_AdvancedDamageSystem.consumables.hydraulicOil.level > ceiling - 0.01,
        "without hydraulic work the excess stays")
    working.spec_AdvancedDamageSystem.consumables.hydraulicOil.level = 1.04
    working.spec_AdvancedDamageSystem.consumables.hydraulicOil.quality = 1.0
    M.updateHydraulicConsumables(working, 1)
    near(working.spec_AdvancedDamageSystem.hydraulicLubricationLevel, 1.0, 0.0001, "a level just above MAX has no effect")
end

-- Shared circuit: the UTTO overfill brings the hydraulic set too - the cylinders'
-- return flow throws out more of the excess while the hydraulics work.
do
    local function hoursTo110(pressure)
        local vehicle = makeVehicle(false)
        vehicle.pressure = pressure
        local oil = vehicle.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil
        oil.level = M.getFluidLevelCeiling("transmissionHydraulicOil")
        local stepMs, elapsedMs = 60 * 1000, 0
        while oil.level > 1.10 and elapsedMs < 20 * 3600 * 1000 do
            M.updateTransmissionHydraulicConsumables(vehicle, stepMs)
            elapsedMs = elapsedMs + stepMs
        end
        return elapsedMs / 3600000, vehicle
    end
    local idleHours, idle = hoursTo110(0)
    local workHours = hoursTo110(1)
    check(workHours < idleHours * 0.5, "hydraulic work throws the shared excess out faster")
    near(idleHours, 3.0, 0.6, "without hydraulic work the transmission expulsion alone remains")
    local oil = idle.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil
    oil.level, oil.quality = M.getFluidLevelCeiling("transmissionHydraulicOil"), 1.0
    M.updateTransmissionHydraulicConsumables(idle, 1)
    near(idle.spec_AdvancedDamageSystem.transmissionHydraulicLubricationLevel,
        1 - math.max(ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.LUBRICATION_LOSS, C.HVLP_OIL_OVERFILL.LUBRICATION_LOSS),
        0.01, "the shared oil loses the larger lubrication share")
end

print(string.format("ADS_HydraulicOilConsumableTest: PASS (%d checks)", checks))
