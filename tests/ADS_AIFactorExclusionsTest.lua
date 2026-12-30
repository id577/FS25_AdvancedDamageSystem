-- Verify selective penalties through the real factor frame and event consumer,
-- including automation transitions and optional mods absent or inactive.
local assertions = 0
local function check(value, message)
    assertions = assertions + 1
    assert(value, message)
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {}
ADS_Main = {}
ADS_Thermal = {getCoolingFanSpeed = function() return 0 end}
ADS_VehicleState = {getPtoLoadData = function() return {load = 1} end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Factors.lua")

local function vehicle()
    local v = {
        isServer = true, ai = false, cp = false, autoDrive = false,
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function() return true end,
        getIsAIActive = function(self) return self.ai end,
        getIsCpActive = function(self) return self.cp end,
        getLastSpeed = function(self) return self.speed or 0 end,
        getMotor = function(self) return {maxRpm = 2000,
            getLastModulatedMotorRpm = function() return self.rpm or 2000 end} end,
        spec_AdvancedDamageSystem = {
            dynamicMotorLoad = 1, engineTemperature = 80, isUnderRoof = true,
            isPtoActive = true, hasConnectedPto = true, maxConnectedPtoAngleDeg = 50,
            avgTireGroundFrictionCoeff = 1, isCranking = true,
            adsVehicleCapabilities = {ptoSharpAngleWearEnabled = true},
            chassisSteerState = {isLowSpeedActive = true, groundContact = 1,
                isMoving = true, rateFactor = 1}
        }
    }
    v.ad = {stateModule = {isActive = function() return v.autoDrive end}}
    ADS_Factors.initializeState(v)
    ADS_Factors.update(v, 50)
    return v
end

local function checkFactors(v, suppressed, label)
    ADS_Factors.update(v, 11000)
    for _, id in ipairs({"ptoSharpAngle", "steeringLoad", "cranking"}) do
        local intensity = ADS_Factors.get(v, id)
        check(suppressed and intensity == 0 or not suppressed and intensity > 0,
            label .. ": " .. id)
    end
    check(ADS_Factors.get(v, "ptoLoad") > 0, label .. ": normal PTO load remains")
    check(ADS_Factors.get(v, "engineLoad") > 0, label .. ": normal engine load remains")
end

for _, mode in ipairs({"ai", "cp", "autoDrive"}) do
    local v = vehicle()
    v[mode] = true
    checkFactors(v, true, mode)
    check(v.spec_AdvancedDamageSystem.factorRuntime.crankingTimer < 1,
        mode .. ": automated cranking does not build up the timer")
    check(not ADS_Factors.recordPtoEngagement(v, 1), mode .. ": shock not queued")
    check(ADS_Factors.recordEvent(v, "starterAttempt", 1), mode .. ": ordinary start retained")
    ADS_Factors.update(v, 50)
    check(ADS_Factors.getEventCount(v, "starterAttempt") == 1, mode .. ": ordinary starter wear retained")
    check(ADS_Factors.consumeEventImpact(v, "ptoEngagementShock", "ptoClutch") == 0,
        mode .. ": no clutch impact")
    check(ADS_Factors.consumeEventImpact(v, "ptoEngagementShock", "ptoDriveShaft") == 0,
        mode .. ": no shaft impact")
    v[mode] = false
    ADS_Factors.update(v, 50)
    check(ADS_Factors.getEventCount(v, "ptoEngagementShock") == 0,
        mode .. ": no deferred automation event after handover")
    check(ADS_Factors.get(v, "cranking") == 0, mode .. ": no deferred cranking penalty")
    checkFactors(v, false, mode .. " stopped")
    check(ADS_Factors.recordPtoEngagement(v, 1), mode .. ": manual shock restored")
    ADS_Factors.update(v, 50)
    check(ADS_Factors.consumeEventImpact(v, "ptoEngagementShock", "ptoClutch") == 1,
        mode .. ": manual clutch impact restored")
    check(ADS_Factors.consumeEventImpact(v, "ptoEngagementShock", "ptoDriveShaft") == 1,
        mode .. ": manual shaft impact restored")
    v[mode] = true
    checkFactors(v, true, mode .. " restarted")
end

local v = vehicle()
v.getIsAIActive, v.getIsCpActive, v.ad = nil, nil, nil
checkFactors(v, false, "no optional APIs")
check(ADS_Factors.recordPtoEngagement(v, 1), "manual shock without optional APIs")

do
    local v = vehicle()
    local spec = v.spec_AdvancedDamageSystem
    ADS_Factors.update(v, 11000)
    local crankingTimer = spec.factorRuntime.crankingTimer
    check(ADS_Factors.get(v, "cranking") > 0, "an engaged starter accumulates heat and wear")

    spec.physicalStarterReleased = true
    check(ADS_Factors.recordEvent(v, "starterAttempt", 1), "record the accepted starter engagement")
    ADS_Factors.update(v, 250)
    check(spec.factorRuntime.crankingTimer < crankingTimer, "starter cools during diesel run-up")
    check(ADS_Factors.get(v, "cranking") == 0, "starter wear factor stops during diesel run-up")
    check(ADS_Factors.getEventCount(v, "starterAttempt") == 1, "starter engagement still counts")

    local cooledTimer = spec.factorRuntime.crankingTimer
    spec.physicalStarterReleased = nil
    ADS_Factors.update(v, 250)
    check(spec.factorRuntime.crankingTimer > cooledTimer, "a fresh engagement heats the starter again")
end

local function checkColdAndLugging(v, suppressed, label)
    local spec = v.spec_AdvancedDamageSystem
    spec.engineTemperature, spec.transmissionTemperature = 10, 10
    spec.isImplementOperating = true
    v.rpm, v.speed = 2000, 5
    ADS_Factors.update(v, 50)
    for _, id in ipairs({"coldEngine", "coldTransmission", "coldCoolantLoad", "coldHydraulicOil"}) do
        local intensity = ADS_Factors.get(v, id)
        check(suppressed and intensity == 0 or not suppressed and intensity > 0, label .. ": " .. id)
    end
    -- Own-boom work uses a different hydraulic activation path.
    spec.isImplementOperating = false
    spec.adsVehicleCapabilities.hasWorkEquipment = true
    ADS_Consumables = {isLoaderEquipmentActive = function() return true end}
    ADS_Factors.update(v, 50)
    local coldOil = ADS_Factors.get(v, "coldHydraulicOil")
    check(suppressed and coldOil == 0 or not suppressed and coldOil > 0, label .. ": own-boom cold oil")
    v.rpm = 800
    ADS_Factors.update(v, 50)
    local intensity = ADS_Factors.get(v, "lugging")
    check(suppressed and intensity == 0 or not suppressed and intensity > 0, label .. ": lugging")
    check(suppressed and spec.luggingTutorialTimer == 0 or not suppressed and spec.luggingTutorialTimer > 0,
        label .. ": lugging exposure follows the factor")
    check(ADS_Factors.get(v, "engineLoad") > 0, label .. ": engine load preserved")
    -- The same automation must still be subject to real overheating.
    spec.engineTemperature, spec.transmissionTemperature = 120, 120
    ADS_Factors.update(v, 50)
    check(ADS_Factors.get(v, "engineOverheat") > 0, label .. ": engine overheating preserved")
    check(ADS_Factors.get(v, "transmissionOverheat") > 0, label .. ": transmission overheating preserved")
end

for _, mode in ipairs({"ai", "cp", "autoDrive"}) do
    v = vehicle()
    checkColdAndLugging(v, false, mode .. " before automation")
    v[mode] = true
    checkColdAndLugging(v, true, mode .. " active")
    v[mode] = false
    checkColdAndLugging(v, false, mode .. " manual handover")
end
v = vehicle()
v.getIsAIActive, v.getIsCpActive, v.ad = nil, nil, nil
checkColdAndLugging(v, false, "manual without optional APIs")
v = vehicle()
v.isServer = false
check(not ADS_Factors.recordPtoEngagement(v, 1), "client cannot queue damage")

-- Hydraulic factors from the simulation: pressure, cold oil, shock and cavitation.
local hydraulic = {state = {viscosityRatio = 9.49}, pressure = 0.9, held = 0, loss = 0, share = 0}
ADS_Hydraulic = {
    getState = function() return hydraulic.state end,
    getWorkPressureRatio = function() return hydraulic.pressure end,
    getHeldLoadRatio = function() return hydraulic.held end,
    getCavitation = function() return hydraulic.loss, hydraulic.share end
}
local function near(actual, expected, message)
    check(math.abs(actual - expected) < 0.001, message .. ": " .. tostring(actual))
end
v = vehicle()
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "coldHydraulicOil"), ((9.49 - 3) / 9) ^ 2 * 0.9, "cold oil: viscosity severity x pressure")
near(ADS_Factors.get(v, "heavyLift"), ((0.9 - 0.85) / 0.15) ^ 2, "hydraulic pressure above its threshold")
hydraulic.pressure = 0
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "coldHydraulicOil"), 0, "cold oil warming up at idle costs nothing")
hydraulic.state.viscosityRatio, hydraulic.pressure = 20, 1
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "coldHydraulicOil"), 1, "frozen oil at the relief is full cold load")
v.ai = true
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "coldHydraulicOil"), 0, "automation exempts cold hydraulic oil")
v.ai = false
hydraulic.loss, hydraulic.share = 0.4, 0.5
v.spec_AdvancedDamageSystem.chassisVibState = {smoothed = 0.36, fieldMultiplier = 1}
hydraulic.held = 1
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "hydraulicCavitation"), 0.5, "cavitation: full suction loss x displacement share")
near(ADS_Factors.get(v, "hydraulicShock"), 1, "shock: full bumps with a full held load")
hydraulic.held = 0.3
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "hydraulicShock"), 0, "shock ignores light held loads")
hydraulic.held, hydraulic.loss = 0, 0
hydraulic.state = {viscosityRatio = 1, oilTemperature = 107.5}
hydraulic.pressure = 0
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "hydraulicOverheat"), 0.25 * 0.25, "hot shared oil wears a little even without load")
hydraulic.pressure = 1
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "hydraulicOverheat"), 0.25, "hot shared oil under full pressure")
hydraulic.state = {viscosityRatio = 1, oilTemperature = 90, hasOwnOilTemperature = true}
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "hydraulicOverheat"), 0.25, "a separate circuit's own oil has lower limits")
hydraulic.state.hasOwnOilTemperature = false
ADS_Factors.update(v, 250)
near(ADS_Factors.get(v, "hydraulicOverheat"), 0, "90 C is normal for shared transmission oil")
ADS_Hydraulic = nil
print(string.format("ADS_AIFactorExclusionsTest: %d assertions passed", assertions))
