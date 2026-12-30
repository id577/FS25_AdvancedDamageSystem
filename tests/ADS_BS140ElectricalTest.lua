-- BS140 current limits across the electrical solver, start gate and readout.
local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 1e-8,
        string.format("%s: expected %g, got %g", message, expected, actual))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {isFiniteNumber = function(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end}
ADS_Consumables = {isConsumableApplicable = function() return true end, isConsumableInstalled = function() return true end}
ADS_VehiclePerformance = {resolveEffect = function() return nil end}
ADS_VehicleProfile = {
    getBatteryGradeCapacityAh = function() return 100 end,
    getCatalogValue = function(vehicle, key)
        if key == "electrical.nominalVoltage" then return vehicle.nominalVoltage end
    end
}
g_currentMission = {
    time = 0,
    missionInfo = {timeScale = 1},
    environment = {weather = {forecast = {getCurrentWeather = function() return {temperature = 25} end}}}
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Electrical.lua")
ADS_Config.DEBUG = true
math.random = function() return 0.5 end

local E, C = ADS_Electrical, ADS_Config.ELECTRICAL
local charger = {isPowered = false, deliveredAh = 0}
ADS_MobileCharger = {
    flushOutput = function() end,
    isPortable = function(source) return source == charger end,
    getAvailableAh = function(source)
        if source == charger and not source.isPowered then return 0 end
        return math.huge
    end,
    consumeServer = function(source, amountAh, _startMs, _endMs, target)
        if source == charger then
            source.deliveredAh = source.deliveredAh + amountAh
            source.lastTarget = target
        end
    end
}

local tractor = {
    isServer = true,
    nominalVoltage = 24,
    getIsMotorStarted = function() return false end,
    getMotor = function()
        return {maxRpm = 2000, getLastModulatedMotorRpm = function() return 2000 end}
    end,
    spec_AdvancedDamageSystem = {
        batteryCapacityAh = 150,
        batterySoc = 0.05,
        batteryTempC = 25,
        extraCurrentPeak = 0,
        consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}}
    }
}
local spec = tractor.spec_AdvancedDamageSystem
local function update(dt, timeScale)
    g_currentMission.time = g_currentMission.time + dt
    g_currentMission.missionInfo.timeScale = timeScale or 1
    E.updateBatteryChargingModel(tractor, dt)
end

assert(E.establishMobileChargerConnection(tractor, charger))
assert(spec.batteryTerminalVoltageV < C.MOBILE_CHARGER_SOURCE_VOLTAGE_V)
assert(not E.hasExternalStartPower(tractor) and E.getMobileChargerReadout(tractor).currentA == 0)
update(1000)
assert(spec.batterySoc <= 0.05 and charger.deliveredAh == 0 and E.getMobileChargerOutputA(tractor, charger) == 0)

charger.isPowered = true
assert(E.hasExternalStartPower(tractor))
local initialSoc = spec.batterySoc
update(1000, 60)
local limit = C.BS140_CHARGE_CURRENT_A
near(E.getMobileChargerOutputA(tractor, charger), limit, "ordinary output")
near(E.getMobileChargerReadout(tractor).currentA, limit, "ordinary ammeter")
near(E.getMobileChargerReadout(tractor, charger).voltageV, spec.batteryTerminalVoltageV * 2, "24 V presentation")
near(charger.deliveredAh, (spec.batterySoc - initialSoc) * spec.debugData.battery.capacityEffectiveAh
    + spec.iLoads / 3600, "accepted charging and supported load")
assert(charger.lastTarget == tractor and spec.batterySoc > initialSoc)

spec.isCranking = true
local before = charger.deliveredAh
update(1000)
local crankLimit = C.BS140_CRANK_CURRENT_A
assert(spec.iLoads > crankLimit and E.getMobileChargerReadout(tractor, charger).isCranking)
near(E.getMobileChargerOutputA(tractor, charger), crankLimit, "starter output")
near(E.getMobileChargerReadout(tractor, charger).currentA, crankLimit, "starter ammeter")
near(charger.deliveredAh - before, crankLimit / 3600, "starter energy")

charger.isPowered = false
assert(not E.hasExternalStartPower(tractor) and E.getMobileChargerOutputA(tractor, charger) == 0)
assert(E.getMobileChargerReadout(tractor, charger).currentA == 0)

-- A fixed nominal demand governs admission, even on the lowest draw roll.
spec.isCranking, spec.batterySoc, spec.iLoads, spec.loadComponentsA.starter = false, 0, 0, 0
charger.isPowered = true
for _, roll in ipairs({0, 0.5, 1}) do
    math.random = function() return roll end
    assert(E.hasExternalStartPower(tractor) and not E.hasSufficientCrankPower(tractor))
end
math.random = function() return 0.5 end
spec.batterySoc = 0.05
spec.electricalLabOverrides = {freezeCharge = 1}
update(250)
spec.electricalLabOverrides = nil
local resting = spec.batteryOpenCircuitVoltageV
local demand = C.BATTERY_CRANK_CURRENT_A
local expected = resting - (demand + spec.iLoads - crankLimit) * C.RINT_REF_OHM / 0.425
    - demand * C.CONSUMERS.STARTER.circuitOhm
near(E.getConsumerVoltage(tractor, "STARTER"), expected, "only the battery share causes internal loss")
assert(E.hasSufficientCrankPower(tractor))
spec.batterySoc = 0.002
assert(not E.hasSufficientCrankPower(tractor), "a deeply discharged battery cannot cover the remaining demand")
spec.batterySoc = 0.03
assert(E.hasSufficientCrankPower(tractor, 120), "BS140 and a weak battery together reach ignition speed")
charger.isPowered = false
assert(not E.hasSufficientCrankPower(tractor), "unplugging cuts boost immediately")
assert(E.clearMobileChargerConnection(tractor, charger))
spec.batterySoc = 0
local mc60 = {}
assert(E.establishMobileChargerConnection(tractor, mc60))
assert(E.hasSufficientCrankPower(tractor), "MC-60 can cover 250 A without battery help")
spec.batteryCapacityAh = 225
assert(not E.hasSufficientCrankPower(tractor), "MC-60 cannot supply 375 A alone")
assert(E.clearMobileChargerConnection(tractor, mc60))

local part = {isServer = true}
local chargeState = {soc = 0.05, health = 1}
ADS_Canisters = {GRADE_BY_DESIGN_CONFIG = {"L"}}
ADS_ConsumablePack = {
    isPack = function(vehicle) return vehicle == part end,
    getSelection = function() return 1 end,
    getBatteryChargingState = function() return chargeState end,
    getChargerSource = function(vehicle) return vehicle.source end,
    setChargerSource = function(vehicle, source) vehicle.source = source end,
    setBatteryChargeServer = function(_, soc) chargeState.soc = soc return true end
}

assert(E.getChargerVoltageMultiplier(part) == 2)
assert(E.establishMobileChargerConnection(part, charger))
assert(not E.chargeLooseBatteryServer(part, 60) and chargeState.soc == 0.05)
charger.isPowered = true
near(E.getMobileChargerOutputA(part, charger), limit, "loose battery output")
near(E.getMobileChargerReadout(part, charger).currentA, limit, "loose battery ammeter")
local voltage24 = E.getMobileChargerReadout(part, charger).voltageV
ADS_Canisters.GRADE_BY_DESIGN_CONFIG[1] = "M"
near(E.getMobileChargerReadout(part, charger).voltageV * 2, voltage24, "automatic loose battery voltage")
ADS_Canisters.GRADE_BY_DESIGN_CONFIG[1] = "L"
assert(E.chargeLooseBatteryServer(part, 60))
near(chargeState.soc, 0.05 + limit / 60 / 100, "loose battery charge")
assert(charger.lastTarget == part)

local clientVehicle = {spec_AdvancedDamageSystem = {batterySoc = 0.05, batteryTempC = 25}}
near(E.getMobileChargerReadout(clientVehicle, charger).currentA, limit, "client estimate with explicit source")
near(E.getMobileChargerReadout(clientVehicle).currentA, C.MOBILE_CHARGER_CHARGE_CURRENT_A, "default charger estimate")

print("ADS_BS140ElectricalTest: OK")
