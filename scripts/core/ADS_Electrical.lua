-- Active circuits, alternator output and Joule heat use real time.
-- Starter demand and boost end at catch. Ignition and undervoltage protection
-- retain the full startup state while the engine settles to idle.
-- Start permission, shaft torque and injection use the same live source
-- model, with separate terminal drops for the starter and fuel controls.
-- Only actual energy use samples the random variation in starter demand.
-- Starter pulse capability falls separately from the running bus supply.
-- A damaged diesel harness adds a local voltage drop to the starter circuit.
-- Engagement requires power, ignition also requires enough crankshaft speed.
-- The starter audition evaluates an isolated battery at a requested charge
-- without running a simulation step or writing to either connected vehicle.
-- The single-player start bench runs the normal circuit on a temporary
-- battery bank isolated from jump leads and chargers.
-- The electrical simulation uses a 12 V reference. Instruments and diagnostic
-- devices use the model's bus voltage from Vehicle Setup, then the catalog,
-- then the battery size. None of these voltage choices change battery capacity.
-- The running battery exchanges heat with the engine bay; the parked battery
-- exchanges heat with the vehicle's local air on the mission clock.
-- During an ads_room heater test passive exchange follows the probe clock.
-- A mobile charger integrates charge in bounded SOC steps over mission time.
-- AC-powered and battery-backed chargers share the solve with their own current limits.
-- Charger meters receive the combined bus support and charge current from that solve.
-- Settle the connected target before changing supplies or removing clamps.
-- Jumper leads release when their endpoints exceed the same range used to connect.
-- Only accepted charge and delivered electrical loads reach the grid meter.
-- Grid charging follows the calendar through sleep and records the actual
-- charge delivered on each side of a tariff boundary.
-- Parked batteries lose charge by calendar month, independently of the active
-- capacity setting. Loose batteries in measured rooms use local air in
-- place of the shared outdoor history for the corresponding intervals.
-- A battery issued to workshop staff stays in storage until installed or returned.
-- Battery body temperature still governs active capacity, charging and starting.
-- Missing battery temperatures are seeded with the other thermal readings.
-- Rebuild available Ah from SOC only after the installed battery is known.
-- Parked interval context excludes newly enabled lights, starter and external sources.
-- Currents change SOC against reference capacity. Only available Ah follow
-- battery temperature, so warming after a jumper transfer cannot create charge.
-- Both ends of the leads share one elapsed interval, split at source changes.
-- Only alternators supplying current regulate a shared bus.
-- The mobile charger also charges a loose battery part (ADS_ConsumablePack)
-- with the same charge current and acceptance curve, at the ambient temperature.
-- Switched instruments, ECU and cab displays draw only when fitted and awake.
-- The two display cutoffs use bus hysteresis. Native electrical indicators
-- get an extra visibility group, never a change to the motor or input state.
-- Native lights, horn and wipers use the same supply on the host and peers.
-- Exclusion releases native equipment and external power connections. Returning
-- to ADS starts a new electrical interval without billing the excluded time.
-- Signal lamps use mean flash current; short horn presses accumulate between solves.
-- Third-party devices share the server bus. Each switch settles the previous
-- interval. Supply is published only after a solve, independently of other
-- pending switches. Bus voltage can also be measured without drawing current.
-- Consumer circuits share the existing current budget and expose terminal voltage
-- to undervoltage states; the starter uses its prospective cranking voltage.
-- Glow plugs and intake heaters draw from this bus only while powered, including
-- partial intervals and the grid's maintenance pulses before cranking.
-- Crank voltage uses live heater demand on both ends of a jump lead.
-- Battery accounting keeps the average load for the elapsed interval.
-- Disconnected terminals isolate the installed battery from the vehicle bus
-- and parked current draw. Chemical self-discharge continues in isolation.
-- Test Lab overrides run in the same electrical solve. They belong to the live
-- vehicle session and are replicated separately from its saved battery state.
ADS_Electrical = ADS_Electrical or {}

local M = ADS_Electrical

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    BATTERY_SOC = 1.0,
    BATTERY_TEMPERATURE = 0,
    BATTERY_VOLTAGE = 12.7,
    CURRENT = 0
}

M.SYNC_EPSILON = 0.01

local LAB_FIELDS = {
    {id = "batteryTempC", min = -60, max = 85, requiresBattery = true},
    {id = "batteryNominalAh", min = 1, max = 1000, requiresBattery = true},
    {id = "alternatorRatedA", min = 0, max = 1000},
    {id = "extraLoadA", min = 0, max = 1000},
    {id = "crankingA", min = 0, max = 3000},
    {id = "terminalsDisconnected", binary = true, requiresBattery = true},
    {id = "freezeCharge", binary = true, requiresBattery = true}
}
local labFieldsById = {}
M.LAB_LIMITS = {}
for _, field in ipairs(LAB_FIELDS) do
    labFieldsById[field.id] = field
    M.LAB_LIMITS[field.id] = {field.min or 0, field.max or 1}
end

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

local function getMissionTimeMs()
    return (g_currentMission ~= nil and tonumber(g_currentMission.time)) or tonumber(g_time) or 0
end

-- The snapshot also covers the run-up to idle. Charge the overlapping
-- fraction of the last solve, just as for glow plugs. Without an interval
-- the charger display and outlet use the instantaneous switch state.
local function starterLoadShare(spec, dtS)
    local release = spec.starterReleaseMs
    if release == nil then return 1 end
    local now = getMissionTimeMs()
    if dtS == nil or dtS <= 0 then return now < release and 1 or 0 end
    local elapsed = dtS * 1000
    local from = now - elapsed
    if spec.starterEngagedMs then from = math.max(from, spec.starterEngagedMs) end
    return math.clamp((math.min(release, now) - from) / elapsed, 0, 1)
end

local function isExcluded(vehicle)
    return vehicle ~= nil and vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()
end

-- Standby, switched loads and undervoltage effects must agree even when a
-- catalog declaration overrides the year. Only unresolved profiles need the
-- component owner's hardware fallback.
function M.hasElectronicEngineControl(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local profile = spec and spec.vehicleProfile
    if profile ~= nil and profile.electronicEngineControl ~= nil then
        return profile.electronicEngineControl
    end
    return spec ~= nil and ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getHasElectronicEngineControl ~= nil
        and ADS_VehicleProfile.getHasElectronicEngineControl(vehicle) == true
end

-- Shared with the Test Lab. These factors isolate battery condition from
-- vehicle size, temperature and temporary electrical loads.
function M.getBatteryCapacityFactor(health)
    return health * (2.0 - health)
end

function M.getBatteryResistanceFactor(health)
    local maximum = math.max(ADS_Config.ELECTRICAL.BATTERY_HEALTH_RINT_MAX_MULT or 3.0, 1.0)
    return 1 + (1 - health) * (maximum - 1)
end

local function canRaiseDirtyFlag(vehicle, spec)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and spec.adsDirtyFlag_electrical ~= nil
end

local function syncFloatChanged(firstValue, secondValue, epsilon)
    local first = sanitizeNumber(firstValue, 0)
    local second = sanitizeNumber(secondValue, 0)
    return math.abs(first - second) > (epsilon or 0)
end

local function getLabOverride(spec, id)
    local overrides = spec ~= nil and spec.electricalLabOverrides
    return overrides and overrides[id] or nil
end

local function getBatteryNominalCapacityAh(spec)
    return getLabOverride(spec, "batteryNominalAh") or (spec ~= nil and spec.batteryCapacityAh or nil)
end

local function getBatteryTemperatureC(spec)
    return getLabOverride(spec, "batteryTempC") or (spec ~= nil and spec.batteryTempC or nil)
end

function M.getBatteryTemperatureC(vehicle)
    return getBatteryTemperatureC(vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil)
end

local function getAlternatorOutputScale(vehicle, uncached)
    local effect = ADS_VehiclePerformance.resolveEffect(vehicle, "ALTERNATOR_OUTPUT_MODIFIER", uncached)
    return math.clamp(1.0 + (tonumber(effect ~= nil and effect.value) or 0.0), 0.0, 1.0)
end

local function getEffectiveAlternatorOutputScale(vehicle)
    if ADS_VehiclePerformance.isAlternatorChargeDropoutActive ~= nil
        and ADS_VehiclePerformance.isAlternatorChargeDropoutActive(vehicle) then
        return 0
    end
    return getAlternatorOutputScale(vehicle)
end

M.getAlternatorOutputScale = getAlternatorOutputScale
M.getEffectiveAlternatorOutputScale = getEffectiveAlternatorOutputScale

-- ALT_MAX_OUTPUT describes the alternator paired with the reference battery.
-- Vehicle alternators follow battery size only; battery quality, health and
-- charge state must not change their rated output.
function M.getNominalAlternatorCurrent(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local labRatingA = getLabOverride(spec, "alternatorRatedA")
    if labRatingA ~= nil then
        return labRatingA
    end

    local electricalConfig = ADS_Config.ELECTRICAL or {}
    local referenceOutputA = sanitizeNumber(electricalConfig.ALT_MAX_OUTPUT, 100, 0)
    local referenceCapacityAh = math.max(sanitizeNumber(
        electricalConfig.BATTERY_NOMINAL_CAPACITY, 150, 0.000001
    ), 0.000001)
    local capacityAh = tonumber(spec ~= nil and spec.batteryCapacityAh or nil)
    if capacityAh == nil and ADS_VehicleProfile ~= nil
        and ADS_VehicleProfile.getConsumableGrade ~= nil
        and ADS_VehicleProfile.getBatteryGradeCapacityAh ~= nil then
        local grade = ADS_VehicleProfile.getConsumableGrade(vehicle, "battery")
        capacityAh = ADS_VehicleProfile.getBatteryGradeCapacityAh(grade)
    end
    capacityAh = sanitizeNumber(capacityAh, referenceCapacityAh, 0)

    local roundingStepA = sanitizeNumber(
        electricalConfig.ALT_OUTPUT_ROUNDING_STEP_A, 5, 0.000001
    )
    local scaledOutputA = referenceOutputA * capacityAh / referenceCapacityAh
    return math.floor(scaledOutputA / roundingStepA + 0.5) * roundingStepA
end

-- Also used to preview a battery size change before applying Vehicle Setup.
function M.getBatteryGradeVoltage(grade)
    local electricalConfig = ADS_Config.ELECTRICAL or {}
    local multipliers = electricalConfig.DISPLAY_VOLTAGE_MULTIPLIER_BY_GRADE or {}
    local multiplier = tonumber(multipliers[grade])
    if multiplier == nil or multiplier <= 0 then return 12 end
    return 12 * sanitizeNumber(multiplier, 1, 0.000001)
end

function M.getNominalVoltage(vehicle)
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getCatalogValue ~= nil then
        local voltage, source = ADS_VehicleProfile.getCatalogValue(vehicle, "electrical.nominalVoltage")
        if voltage ~= nil then return voltage, source end
    end
    local grade = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getConsumableGrade ~= nil
        and ADS_VehicleProfile.getConsumableGrade(vehicle, "battery") or nil
    return M.getBatteryGradeVoltage(grade), "estimate:batteryGrade"
end

function M.getDisplayVoltageMultiplier(vehicle)
    return M.getNominalVoltage(vehicle) / 12
end

function M.toDisplayVoltage(vehicle, voltageV)
    return sanitizeNumber(voltageV, 0) * M.getDisplayVoltageMultiplier(vehicle)
end

-- Capacity of the installed battery grade relative to the reference battery
-- (ELECTRICAL.BATTERY_NOMINAL_CAPACITY). Crank current, ordinary consumers
-- and thermal capacity grow with it and internal resistance falls with it, so
-- a larger vehicle electrical system behaves like parallel reference cells.
local function getBatterySizeScale(spec)
    local C = ADS_Config.ELECTRICAL or {}
    local referenceAh = math.max(tonumber(C.BATTERY_NOMINAL_CAPACITY) or 150, 1)
    local capacityAh = tonumber(getBatteryNominalCapacityAh(spec)) or referenceAh
    return sanitizeNumber(capacityAh / referenceAh, 1, 0.1, 10)
end

local function getBatteryTempFactors(tempC)
    local cap = 1.0
    if tempC < 25 then
        cap = math.clamp(1.0 - (25 - tempC) * 0.004, 0.55, 1.0)
    end

    local rint = 1.0
    if tempC < 20 then
        rint = 1.0 + (20 - tempC) * 0.02
    end

    return cap, rint
end

local function getBatteryTierConfig(spec)
    local consumablesConfig = ADS_Config.CONSUMABLES or {}
    local battery = spec.consumables ~= nil and spec.consumables.battery or nil
    local tier = (battery ~= nil and battery.tier) or consumablesConfig.BATTERY_DEFAULT_TIER or "ORIGINAL"
    local config = consumablesConfig.BATTERY_TIERS ~= nil and consumablesConfig.BATTERY_TIERS[tier] or {}
    return config, tier
end

local function getBatteryCapacityAtTemperature(spec, nominalAh, temperatureFactor, health)
    local electricalConfig = ADS_Config.ELECTRICAL or {}
    local tierConfig, tier = getBatteryTierConfig(spec)
    local tierCapacity = tonumber(tierConfig.CAPACITY_MULTIPLIER) or 1
    local usableAh = math.max(nominalAh * tierCapacity * temperatureFactor
        * (electricalConfig.BATTERY_USABLE_CAPACITY_FACTOR or 1), 0.01)
    local effectiveAh = math.max(usableAh * M.getBatteryCapacityFactor(health), 0.01)
    return effectiveAh, usableAh, tierConfig, tier, tierCapacity
end

local function createBatteryDebugData()
    return {
        soc = 1.0,
        iAltAvail = 0,
        iLoads = 0,
        baseLoadA = 0,
        lightsLoadA = 0,
        cabFanA = 0,
        winterHeaterA = 0,
        peakPulseA = 0,
        iNet = 0,
        dAh = 0,
        altFactor = 0
    }
end

local function createExternalPowerDebugData()
    return {
        isValidConnection = false,
        distance = 0
    }
end

local function ensureBatteryDebugData(spec)
    spec.debugData = spec.debugData or {}
    spec.debugData.battery = spec.debugData.battery or createBatteryDebugData()
    return spec.debugData.battery
end

local function resetBatteryCurrent(dbg)
    dbg.iNet = 0
    dbg.iNetRaw = 0
    dbg.dAh = 0
    dbg.iBatteryA = 0
    dbg.battTempTargetJouleRiseC = 0
    dbg.pJouleW = 0
    dbg.dTJoule = 0
    dbg.termLoadDropV = 0
    dbg.termChargeRiseV = 0
    dbg.termDischargeA = 0
    dbg.termChargeA = 0
    dbg.termIsCranking = 0
end

-- A removed battery keeps no physical battery state on the vehicle.
local function resetRemovedBatteryState(spec)
    spec.batterySoc = 0
    spec.batteryChargeAh = 0
    spec.batteryTempC = nil
    -- A replacement must not inherit the removed battery's test snapshot.
    if spec.roomProbe then spec.roomProbe.batteryTempC = nil end

    local dbg = ensureBatteryDebugData(spec)
    resetBatteryCurrent(dbg)
    dbg.soc = 0
    dbg.chargeAh = 0
    dbg.batteryTempC = nil
    dbg.battTempTargetC = nil
    dbg.rIntOhm = 0
end

-- ==========================================================
--                     DEBUG DISPLAY
-- ==========================================================

local function createDebugMetric(label, value, minimum, maximum, valueText, colorType)
    return {
        label = label,
        value = sanitizeNumber(value, minimum or 0),
        minimum = sanitizeNumber(minimum, 0),
        maximum = math.max(sanitizeNumber(maximum, 1), sanitizeNumber(minimum, 0) + 0.000001),
        valueText = valueText,
        colorType = colorType
    }
end

function M.getDebugDisplayEntry(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return nil
    end

    local C = ADS_Config.ELECTRICAL or {}
    local dbg = ensureBatteryDebugData(spec)
    local soc = math.clamp(tonumber(spec.batterySoc or dbg.soc) or 0, 0, 1)
    local health = math.clamp(
        tonumber(spec.consumables ~= nil and spec.consumables.battery ~= nil
            and spec.consumables.battery.health) or tonumber(dbg.batteryHealth) or 1,
        0,
        1
    )
    local chargeAh = math.max(tonumber(spec.batteryChargeAh or dbg.chargeAh) or 0, 0)
    local usableCapacityAh = math.max(tonumber(dbg.capacityUsableAh) or 0, 0.001)
    local effectiveCapacityAh = math.max(tonumber(dbg.capacityEffectiveAh) or (usableCapacityAh * M.getBatteryCapacityFactor(health)), 0.001)
    local batteryTempC = sanitizeNumber(dbg.batteryTempC or spec.batteryTempC, 0, -80, 85)
    local batteryTargetTempC = sanitizeNumber(dbg.battTempTargetC, batteryTempC, -80, 120)
    local acceptK = math.clamp(tonumber(dbg.acceptK) or 1, 0, 1)

    local voltageMultiplier = M.getDisplayVoltageMultiplier(vehicle)
    local terminalMinV = (tonumber(C.BATTERY_TERMINAL_MIN_V) or 8.5) * voltageMultiplier
    local terminalMaxV = (tonumber(C.BATTERY_TERMINAL_MAX_V) or 14.8) * voltageMultiplier
    local ocvV = sanitizeNumber(dbg.ocvV or spec.batteryOpenCircuitVoltageV, 0, 0, 30)
    local terminalV = sanitizeNumber(
        spec.batteryTerminalVoltageV or dbg.batteryTerminalVoltageV or dbg.batteryTerminalV,
        ocvV,
        0,
        30
    )
    local systemV = sanitizeNumber(
        spec.systemVoltageV or dbg.systemVoltageVSmoothed or dbg.systemVoltageV,
        terminalV,
        0,
        30
    )
    local regulatedV = sanitizeNumber(
        dbg.regulatedVoltageV,
        tonumber(C.ALTERNATOR_REGULATED_VOLTAGE) or 14.1,
        0,
        30
    )
    ocvV = M.toDisplayVoltage(vehicle, ocvV)
    terminalV = M.toDisplayVoltage(vehicle, terminalV)
    systemV = M.toDisplayVoltage(vehicle, systemV)
    regulatedV = M.toDisplayVoltage(vehicle, regulatedV)

    local alternatorMaxA = math.max(M.getNominalAlternatorCurrent(vehicle), 1)
    local alternatorA = math.max(tonumber(dbg.iAltAvail or spec.iAltAvail) or 0, 0)
    local alternatorRawA = math.max(tonumber(dbg.iAltRaw) or alternatorA, 0)
    local loadsA = math.max(tonumber(dbg.iLoads or spec.iLoads) or 0, 0)
    local netA = tonumber(dbg.iNet or dbg.iNetRaw) or (alternatorA - loadsA)
    local isCranking = spec.isCranking == true and starterLoadShare(spec) > 0
    local status = isCranking and "CRANKING"
        or (netA > 0.05 and "CHARGING" or (netA < -0.05 and "DISCHARGING" or "BALANCED"))

    local batteryMaximumTempC = math.max(
        tonumber(ADS_Config.CONSUMABLES ~= nil and ADS_Config.CONSUMABLES.BATTERY_OVERHEAT_MAX_TEMP) or 60,
        1
    )
    local batterySizeScale = getBatterySizeScale(spec)
    local baseMaximumA = math.max(
        C.RUNNING_BASE_CURRENT_A,
        tonumber(C.IDLE_CURRENT_A) or 0.5
    ) * batterySizeScale
    local lightsMaximumA = math.max(C.LIGHTS_CURRENT_PER_LEVEL_A * 4 * batterySizeScale, dbg.lightsLoadA or 0)
    local fanMaximumA = (tonumber(C.CAB_FAN_CURRENT_A) or 12) * batterySizeScale
    local heaterMaximumA = math.max(
        (tonumber(C.WINTER_HEATER_CURRENT_A) or 20) * batterySizeScale,
        tonumber(dbg.winterHeaterA) or 0,
        1
    )
    local pulseMaximumA = math.max(
        (math.max(
            tonumber(C.PULSE_BASE_CURRENT_A) or 2,
            tonumber(C.PULSE_PEAK_CURRENT_A) or 20
        )
            + math.max(tonumber(spec.extraCurrentPeak) or 0, 0)) * batterySizeScale,
        1
    )
    local starterMaximumA = math.max(
        (tonumber(C.BATTERY_CRANK_CURRENT_A) or 250)
            * batterySizeScale
            * 1.2
            * (1.0 + math.max(
                tonumber(ADS_Config.COMPONENTS.STARTER_FAILURE_CURRENT_DRAW_MAX) or 0,
                tonumber(ADS_Config.COMPONENTS.STARTER_WEAR_CURRENT_DRAW_MAX) or 0,
                0
            )),
        1
    )

    -- "12.3 A @13.62 V": demand of the circuit and the voltage at its consumer.
    local function consumerText(consumerId, currentA)
        local text = string.format("%.1f A", tonumber(currentA) or 0)
        local consumerV = consumerId ~= nil and M.getConsumerVoltage(vehicle, consumerId) or spec.systemVoltageV
        if consumerV ~= nil then
            text = text .. string.format(" @%.2f V", M.toDisplayVoltage(vehicle, consumerV))
        end
        return text
    end

    local entry = {
        status = status,
        netCurrentA = netA,
        currentScaleA = math.max(alternatorMaxA, math.abs(netA), 1),
        batteryMetrics = {
            createDebugMetric("SOC", soc, 0, 1, string.format("%.0f%%  %.1f/%.1f Ah", soc * 100, chargeAh, effectiveCapacityAh), "battery"),
            createDebugMetric("HEALTH", health, 0, 1, string.format("%.0f%%", health * 100), "battery"),
            createDebugMetric("EFFECTIVE CAP.", effectiveCapacityAh, 0, usableCapacityAh, string.format("%.1f/%.1f Ah", effectiveCapacityAh, usableCapacityAh), "battery"),
            createDebugMetric("TEMPERATURE", batteryTempC, 0, batteryMaximumTempC, string.format("%.1f C  target %.1f", batteryTempC, batteryTargetTempC), "temperature"),
            createDebugMetric("CHARGE ACCEPT.", acceptK, 0, 1, string.format("%.2fx", acceptK), "acceptance")
        },
        voltageMetrics = {
            createDebugMetric("OPEN CIRCUIT", ocvV, terminalMinV, terminalMaxV, string.format("%.2f V", ocvV), "voltage"),
            createDebugMetric("BATTERY TERM.", terminalV, terminalMinV, terminalMaxV, string.format("%.2f V", terminalV), "voltage"),
            createDebugMetric("SYSTEM", systemV, terminalMinV, terminalMaxV, string.format("%.2f V", systemV), "voltage"),
            createDebugMetric("REGULATED", regulatedV, terminalMinV, terminalMaxV, string.format("%.2f V", regulatedV), "voltage")
        },
        currentMetrics = {
            createDebugMetric("ALTERNATOR", alternatorA, 0, alternatorMaxA, string.format("%.1f/%.0f A", alternatorA, alternatorMaxA), "generation"),
            createDebugMetric("RAW OUTPUT", alternatorRawA, 0, alternatorMaxA, string.format("%.1f A", alternatorRawA), "generation"),
            createDebugMetric("TOTAL LOAD", loadsA, 0, alternatorMaxA, string.format("%.1f A", loadsA), "load")
        },
        generationFactors = {
            createDebugMetric("alternator RPM", dbg.altFactor or 0, 0, 1, string.format("%.2fx", tonumber(dbg.altFactor) or 0), "generation"),
            createDebugMetric("alternator output", getEffectiveAlternatorOutputScale(vehicle), 0, 1, string.format("%.2fx", getEffectiveAlternatorOutputScale(vehicle)), "generation"),
            createDebugMetric("acceptance", acceptK, 0, 1, string.format("%.2fx", acceptK), "acceptance"),
            createDebugMetric("temperature K", dbg.acceptTempK or 1, 0, 1, string.format("%.2fx", tonumber(dbg.acceptTempK) or 1), "acceptance"),
            createDebugMetric("SOC K", dbg.acceptSocK or 1, 0, 1, string.format("%.2fx", tonumber(dbg.acceptSocK) or 1), "acceptance"),
            createDebugMetric("health K", dbg.acceptHealthK or 1, 0, 1, string.format("%.2fx", tonumber(dbg.acceptHealthK) or 1), "acceptance")
        },
        consumers = {
            createDebugMetric("base systems", dbg.baseLoadA or 0, 0, baseMaximumA, consumerText("ECU", dbg.baseLoadA), "load"),
            createDebugMetric("engine ECU", dbg.ecuA or 0, 0, C.ECU_CURRENT_A * batterySizeScale, consumerText("ECU", dbg.ecuA), "load"),
            createDebugMetric("instruments", dbg.instrumentA or 0, 0, C.INSTRUMENT_CURRENT_A * batterySizeScale, consumerText(nil, dbg.instrumentA), "load"),
            createDebugMetric("cab terminal", dbg.terminalA or 0, 0, C.TERMINAL_CURRENT_A * batterySizeScale, consumerText(nil, dbg.terminalA), "load"),
            createDebugMetric("lights", dbg.lightsLoadA or 0, 0, lightsMaximumA, consumerText("LIGHTS", dbg.lightsLoadA), "load"),
            createDebugMetric("horn / wipers / alarm", dbg.accessoryA or 0, 0, C.HORN_CURRENT_A + C.WIPERS_CURRENT_A + C.REVERSE_ALARM_CURRENT_A, consumerText("CAB", dbg.accessoryA), "load"),
            createDebugMetric("cab fan", dbg.cabFanA or 0, 0, fanMaximumA, consumerText("CAB", dbg.cabFanA), "load"),
            createDebugMetric("winter heater", dbg.winterHeaterA or 0, 0, heaterMaximumA, consumerText("CAB", dbg.winterHeaterA), "load"),
            createDebugMetric("current pulse", dbg.peakPulseA or 0, 0, pulseMaximumA, consumerText("VALVES", dbg.peakPulseA), "load"),
            createDebugMetric("starter", dbg.crankingLoadA or 0, 0, starterMaximumA, consumerText("STARTER", dbg.crankingLoadA), "load")
        },
        diagnostics = string.format(
            "drop %.2f V | deficit %.1f A | unserved %.1f A | served %.0f%% | batt support %.2f | sag %.2f V | resistance %.4f Ohm | charge rise %.2f V | Joule %.1f W",
            M.toDisplayVoltage(vehicle, dbg.termLoadDropV),
            tonumber(dbg.altDeficitA) or 0,
            tonumber(dbg.busUnservedA) or 0,
            (tonumber(dbg.busServedRatio) or 1) * 100,
            tonumber(dbg.batterySupportK) or 1,
            M.toDisplayVoltage(vehicle, dbg.altSagV),
            tonumber(dbg.rIntOhm) or 0,
            M.toDisplayVoltage(vehicle, dbg.termChargeRiseV),
            tonumber(dbg.pJouleW) or 0
        )
    }

    if (tonumber(dbg.externalConnected) or 0) > 0 then
        entry.externalPower = {
            role = tostring(dbg.externalRole or "-"),
            partner = tostring(dbg.externalPartnerName or "-"),
            balanceCurrentA = tonumber(dbg.externalBalanceCurrentA) or 0,
            commonNetA = tonumber(dbg.externalCommonNetA) or 0,
            compositeSoc = math.clamp(tonumber(dbg.externalCompositeSoc) or 0, 0, 1),
            maximumCurrentA = math.max(tonumber(C.EXTERNAL_POWER_MAX_CABLE_CURRENT_A) or 400, 1)
        }
    end

    entry.lineCount = 8
        + math.max(#entry.batteryMetrics, #entry.voltageMetrics, #entry.currentMetrics)
        + math.max(#entry.generationFactors, #entry.consumers)
        + (entry.externalPower ~= nil and 4 or 0)
    return entry
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

function M.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#batterySoc", "Battery State Of Charge")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#batteryChargeAh", "Battery Absolute Charge")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#batteryTempC", "Battery Temperature")
    schemaSavegame:register(XMLValueType.BOOL, baseKey .. "#batteryTerminalsDisconnected", "Battery terminals disconnected")
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local electricalConfig = ADS_Config.ELECTRICAL or {}

    spec.externalElectricalLoads, spec.externalLoadA = nil, nil
    spec.extraCurrentPeak = M.DEFAULTS.CURRENT
    spec.batterySoc = M.DEFAULTS.BATTERY_SOC
    spec.batteryChargeAh = nil
    spec.batteryCapacityAh = electricalConfig.BATTERY_NOMINAL_CAPACITY or 1
    spec.batteryTempC = nil
    spec.batteryTerminalsDisconnected = false
    spec.glowPlugActive = false
    spec.glowPlugReady = false
    spec.electricalLabOverrides = nil
    spec.batteryOpenCircuitVoltageV = M.DEFAULTS.BATTERY_VOLTAGE
    spec.rawBatteryTerminalVoltageV = M.DEFAULTS.BATTERY_VOLTAGE
    spec.batteryTerminalVoltageV = M.DEFAULTS.BATTERY_VOLTAGE
    spec.rawSystemVoltageV = M.DEFAULTS.BATTERY_VOLTAGE
    spec.systemVoltageV = M.DEFAULTS.BATTERY_VOLTAGE
    spec.iAltAvail = M.DEFAULTS.CURRENT
    spec.iAltRaw = M.DEFAULTS.CURRENT
    spec.iLoads = M.DEFAULTS.CURRENT
    spec.externalPowerConnection = nil
    spec._electricalSettledUntil = nil
    spec.debugData = spec.debugData or {}
    spec.debugData.battery = createBatteryDebugData()
    spec.debugData.externalPower = createExternalPowerDebugData()
end

function M.normalizeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local electricalConfig = ADS_Config.ELECTRICAL or {}

    spec.extraCurrentPeak = sanitizeNumber(spec.extraCurrentPeak, M.DEFAULTS.CURRENT, 0)
    spec.batterySoc = sanitizeNumber(spec.batterySoc, M.DEFAULTS.BATTERY_SOC, 0, 1)
    local batteryChargeAh = tonumber(spec.batteryChargeAh)
    if AdvancedDamageSystem.isFiniteNumber(batteryChargeAh) then
        spec.batteryChargeAh = sanitizeNumber(batteryChargeAh, 0, 0, 10000)
    else
        spec.batteryChargeAh = nil
    end
    spec.batteryCapacityAh = sanitizeNumber(
        spec.batteryCapacityAh,
        electricalConfig.BATTERY_NOMINAL_CAPACITY or 1,
        1,
        10000
    )
    if spec.batteryTempC ~= nil then
        spec.batteryTempC = sanitizeNumber(spec.batteryTempC, M.DEFAULTS.BATTERY_TEMPERATURE, -80, 85)
    end
    spec.batteryOpenCircuitVoltageV = sanitizeNumber(
        spec.batteryOpenCircuitVoltageV,
        M.DEFAULTS.BATTERY_VOLTAGE,
        0,
        30
    )
    spec.rawBatteryTerminalVoltageV = sanitizeNumber(
        spec.rawBatteryTerminalVoltageV,
        spec.batteryOpenCircuitVoltageV,
        0,
        30
    )
    spec.batteryTerminalVoltageV = sanitizeNumber(
        spec.batteryTerminalVoltageV,
        spec.rawBatteryTerminalVoltageV,
        0,
        30
    )
    spec.rawSystemVoltageV = sanitizeNumber(
        spec.rawSystemVoltageV,
        spec.rawBatteryTerminalVoltageV,
        0,
        30
    )
    spec.systemVoltageV = sanitizeNumber(spec.systemVoltageV, spec.rawSystemVoltageV, 0, 30)
    spec.iAltAvail = sanitizeNumber(spec.iAltAvail, M.DEFAULTS.CURRENT, 0, 10000)
    spec.iAltRaw = sanitizeNumber(spec.iAltRaw, spec.iAltAvail or M.DEFAULTS.CURRENT, 0, 10000)
    spec.iLoads = sanitizeNumber(spec.iLoads, M.DEFAULTS.CURRENT, 0, 10000)
    ensureBatteryDebugData(spec)
    spec.debugData.externalPower = spec.debugData.externalPower or createExternalPowerDebugData()
end

-- Dedicated servers do not load audio samples. Read the same base and
-- selected motor definitions as Motorized:loadSounds once after loading.
local function hasReverseAlarm(vehicle, key)
    if vehicle.xmlFile:hasProperty(key) then return true end
    return vehicle.externalSoundsFile ~= nil
        and vehicle.externalSoundsFile:hasProperty(Vehicle.xmlSchemaSounds:replaceRootName(key))
end

function M.finalizeLoadedState(vehicle, restoreBatteryChargeFromSoc)
    local spec = vehicle.spec_AdvancedDamageSystem
    ensureBatteryDebugData(spec)
    if vehicle.isServer and vehicle.spec_motorized ~= nil and vehicle.xmlFile ~= nil then
        local motor = vehicle.configurations and vehicle.configurations.motor
        if hasReverseAlarm(vehicle, "vehicle.motorized.sounds.reverseDrive") or (motor ~= nil and
            hasReverseAlarm(vehicle, string.format("vehicle.motorized.motorConfigurations.motorConfiguration(%d).sounds.reverseDrive", motor - 1))) then
            spec.reverseAlarmThreshold = vehicle.xmlFile:getValue("vehicle.motorized.reverseDriveSound#threshold", 4)
        end
    end
    if vehicle.isServer and vehicle.getIsMotorStarted ~= nil and not vehicle:getIsMotorStarted() and (spec.batteryTerminalsDisconnected
        or spec.batterySoc < ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD
        or (spec.consumables and spec.consumables.battery and spec.consumables.battery.installed == false)) then
        spec.rawSystemVoltageV, spec.systemVoltageV = 0, 0
        M.syncEquipmentPower(vehicle)
    end
    local battery = spec.consumables and spec.consumables.battery
    if battery and battery.installed == false then
        resetRemovedBatteryState(spec)
    elseif battery and (restoreBatteryChargeFromSoc or vehicle.isServer) then
        M.rescaleBatteryChargeFromSoc(vehicle)
        return true
    end
    return false
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

function M.setExtraCurrentPeak(vehicle, value)
    vehicle.spec_AdvancedDamageSystem.extraCurrentPeak = value
end

local function invalidateExternalSupply(spec)
    if spec.externalElectricalLoads then spec.externalElectricalLoads.servedRatio = nil end
end

function M.setChargeState(vehicle, batterySoc, batteryChargeAh)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.batterySoc = batterySoc
    spec.batteryChargeAh = batteryChargeAh
    invalidateExternalSupply(spec)
    if vehicle.isServer and batterySoc < ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD
        and not M.hasExternalStartPower(vehicle) and vehicle.getIsMotorStarted ~= nil and not vehicle:getIsMotorStarted() then
        spec.rawSystemVoltageV, spec.systemVoltageV = 0, 0
        M.syncEquipmentPower(vehicle)
    end
end

function M.areBatteryTerminalsDisconnected(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local override = getLabOverride(spec, "terminalsDisconnected")
    if override ~= nil then
        return override == 1
    end
    return spec ~= nil and spec.batteryTerminalsDisconnected == true
end

function M.hasBatteryTerminals(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and vehicle.getIsMotorStarted ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "battery")
        and ADS_Consumables.isConsumableInstalled(vehicle, "battery")
end

function M.getBatteryTerminalsBlockKey(vehicle, player)
    if not M.hasBatteryTerminals(vehicle) or M.getLabOverride(vehicle, "terminalsDisconnected") ~= nil
        or vehicle:getIsADSExcluded()
        or player == nil or player.isDeleted or player:getIsInVehicle()
        or player.rootNode == nil or player.rootNode == 0
        or player:getIsHoldingHandTool() or player:getAreHandsHoldingObject()
        or not ADS_ServicePoints.canAccess(vehicle, player) then
        return "ads_service_point_unavailable"
    end

    local x, y, z = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
    if distance == nil or distance > ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE then
        return "ads_service_point_unavailable"
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if vehicle:getIsMotorStarted() or spec.isCranking
        or (MotorState ~= nil and vehicle.getMotorState ~= nil and vehicle:getMotorState() == MotorState.STARTING)
        or math.abs(vehicle:getLastSpeed()) > ADS_Config.SERVICE_POINTS.MAX_DRAIN_SPEED_KMH then
        return "ads_service_point_park_and_stop"
    end
    if spec.externalPowerConnection ~= nil then
        return "ads_battery_terminals_remove_external_power"
    end
end

--- Charges the installed battery to the given state of charge (a loose part
--- carries its own charge) on its effective capacity. Returns the effective
--- capacity in Ah.
function M.rechargeBattery(vehicle, batterySoc, temperatureC)
    local spec = vehicle.spec_AdvancedDamageSystem
    local nominalCapacityAh = math.max(getBatteryNominalCapacityAh(spec) or 0, 1)
    -- A handover already has a local temperature. Loose parts keep their nominal rating.
    local capFactor = temperatureC and getBatteryTempFactors(temperatureC) or 1
    local health = math.clamp(tonumber(spec.consumables.battery.health) or 1, 0.0001, 1)
    local effectiveCapacityAh = getBatteryCapacityAtTemperature(spec, nominalCapacityAh, capFactor, health)
    local soc = sanitizeNumber(batterySoc, M.DEFAULTS.BATTERY_SOC, 0, 1)
    M.setChargeState(vehicle, soc, soc * effectiveCapacityAh)
    return effectiveCapacityAh
end

function M.setFullyCharged(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    if not ADS_Consumables.isConsumableInstalled(vehicle, "battery") then
        return false
    end

    local electricalConfig = ADS_Config.ELECTRICAL or {}
    local nominalCapacityAh = math.max(
        tonumber(getBatteryNominalCapacityAh(spec))
            or tonumber(electricalConfig.BATTERY_NOMINAL_CAPACITY)
            or 1,
        1
    )
    local usableCapacityFactor = math.max(
        tonumber(electricalConfig.BATTERY_USABLE_CAPACITY_FACTOR) or 1,
        0.0001
    )
    local batteryTier = (spec.consumables ~= nil and spec.consumables.battery ~= nil and spec.consumables.battery.tier)
        or (ADS_Config.CONSUMABLES ~= nil and ADS_Config.CONSUMABLES.BATTERY_DEFAULT_TIER)
        or "ORIGINAL"
    local tierConfig = (ADS_Config.CONSUMABLES ~= nil and ADS_Config.CONSUMABLES.BATTERY_TIERS and ADS_Config.CONSUMABLES.BATTERY_TIERS[batteryTier]) or {}
    local tierCapMult = tonumber(tierConfig.CAPACITY_MULTIPLIER) or 1.0
    local batteryHealth = math.clamp(tonumber(spec.consumables.battery.health) or 1, 0.0001, 1)
    local effectiveCapacityAh = math.max(
        nominalCapacityAh * tierCapMult * usableCapacityFactor * M.getBatteryCapacityFactor(batteryHealth),
        0.01
    )
    local fullVoltage = tonumber(electricalConfig.OCV_FULL_V) or M.DEFAULTS.BATTERY_VOLTAGE

    invalidateExternalSupply(spec)
    spec.batterySoc = M.DEFAULTS.BATTERY_SOC
    spec.batteryChargeAh = effectiveCapacityAh
    spec.batteryOpenCircuitVoltageV = fullVoltage
    spec.rawBatteryTerminalVoltageV = fullVoltage
    spec.batteryTerminalVoltageV = fullVoltage
    if not M.areBatteryTerminalsDisconnected(vehicle) then
        spec.rawSystemVoltageV = fullVoltage
        spec.systemVoltageV = fullVoltage
        M.syncEquipmentPower(vehicle)
    end
    M.markDirty(vehicle)

    return true, effectiveCapacityAh, batteryHealth
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local savedTemperature = spec.roomProbe and spec.roomProbe.batteryTempC or spec.batteryTempC
    xmlFile:setValue(key .. "#batterySoc", sanitizeNumber(spec.batterySoc, M.DEFAULTS.BATTERY_SOC, 0, 1))
    local batteryChargeAh = tonumber(spec.batteryChargeAh)
    if AdvancedDamageSystem.isFiniteNumber(batteryChargeAh) then
        if (spec.roomProbe or getLabOverride(spec, "batteryTempC") ~= nil or getLabOverride(spec, "batteryNominalAh") ~= nil)
            and ADS_Consumables.isConsumableInstalled(vehicle, "battery") then
            local capFactor = getBatteryTempFactors(tonumber(savedTemperature) or 25)
            local health = sanitizeNumber(spec.consumables.battery.health, 1, 0.0001, 1)
            local capacityAh = getBatteryCapacityAtTemperature(spec, math.max(spec.batteryCapacityAh or 1, 1), capFactor, health)
            batteryChargeAh = capacityAh * sanitizeNumber(spec.batterySoc, 1, 0, 1)
        end
        xmlFile:setValue(key .. "#batteryChargeAh", sanitizeNumber(batteryChargeAh, 0, 0, 10000))
    end
    xmlFile:setValue(key .. "#batteryTempC", sanitizeNumber(savedTemperature, 20, -80, 85))
    xmlFile:setValue(key .. "#batteryTerminalsDisconnected", spec.batteryTerminalsDisconnected == true)
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.electricalLabOverrides = nil
    spec.batterySoc = sanitizeNumber(
        xmlFile:getValue(key .. "#batterySoc", spec.batterySoc),
        M.DEFAULTS.BATTERY_SOC,
        0,
        1
    )
    local loadedBatteryChargeAh = xmlFile:getValue(key .. "#batteryChargeAh", spec.batteryChargeAh)
    spec.batteryChargeAh = loadedBatteryChargeAh ~= nil
        and sanitizeNumber(loadedBatteryChargeAh, 0, 0, 10000)
        or nil
    -- The absolute charge is always rebuilt from the saved SOC once the battery
    -- consumable is loaded: the nominal capacity follows the battery size grade
    -- (ADS_VehicleProfile) and may differ from the one the charge was saved
    -- with, e.g. in savegames from before the grades existed.
    local restoreBatteryChargeFromSoc = spec.batteryChargeAh ~= nil
    if spec.batteryChargeAh ~= nil and spec.batteryChargeAh <= 0 and spec.batterySoc > 0 then
        spec.batteryChargeAh = nil
    end
    spec.batteryTempC = ADS_Thermal.validTemperature(xmlFile:getValue(key .. "#batteryTempC"), -80, 85)
    spec.batteryTerminalsDisconnected = xmlFile:getValue(key .. "#batteryTerminalsDisconnected", false)
    if spec.batteryTerminalsDisconnected then
        spec.rawSystemVoltageV, spec.systemVoltageV = 0, 0
    end
    M.normalizeState(vehicle)
    return restoreBatteryChargeFromSoc
end

-- ==========================================================
--                   NETWORK SYNCHRONIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                       INITIAL STREAM
-- ----------------------------------------------------------

local function writeElectricalStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteFloat32(streamId, sanitizeNumber(spec.batterySoc, M.DEFAULTS.BATTERY_SOC, 0, 1))
    streamWriteFloat32(streamId, sanitizeNumber(spec.batteryChargeAh, 0, 0, 10000))
    streamWriteFloat32(streamId, sanitizeNumber(spec.batteryTerminalVoltageV, M.DEFAULTS.BATTERY_VOLTAGE, 0, 30))
    streamWriteFloat32(streamId, sanitizeNumber(spec.systemVoltageV, M.DEFAULTS.BATTERY_VOLTAGE, 0, 30))
    streamWriteBool(streamId, spec.batteryTerminalsDisconnected == true)
    local overrides = spec.electricalLabOverrides
    if streamWriteBool(streamId, overrides ~= nil) then
        for _, field in ipairs(LAB_FIELDS) do
            local value = overrides[field.id]
            if streamWriteBool(streamId, value ~= nil) then
                if field.binary then
                    streamWriteBool(streamId, value == 1)
                else
                    streamWriteFloat32(streamId, value)
                end
            end
        end
    end
end

local function readElectricalStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.batterySoc = sanitizeNumber(streamReadFloat32(streamId), M.DEFAULTS.BATTERY_SOC, 0, 1)
    spec.batteryChargeAh = sanitizeNumber(streamReadFloat32(streamId), 0, 0, 10000)
    spec.batteryTerminalVoltageV = sanitizeNumber(
        streamReadFloat32(streamId),
        M.DEFAULTS.BATTERY_VOLTAGE,
        0,
        30
    )
    spec.rawBatteryTerminalVoltageV = spec.batteryTerminalVoltageV
    spec.systemVoltageV = sanitizeNumber(streamReadFloat32(streamId), spec.batteryTerminalVoltageV, 0, 30)
    spec.rawSystemVoltageV = spec.systemVoltageV
    spec.batteryTerminalsDisconnected = streamReadBool(streamId)
    local overrides = nil
    if streamReadBool(streamId) then
        overrides = spec.electricalLabOverrides or {}
        for _, field in ipairs(LAB_FIELDS) do
            local value = nil
            if streamReadBool(streamId) then
                if field.binary then
                    value = streamReadBool(streamId) and 1 or 0
                else
                    value = streamReadFloat32(streamId)
                end
            end
            overrides[field.id] = value
        end
    end
    spec.electricalLabOverrides = overrides
    M.syncEquipmentPower(vehicle)
end

function M.writeStream(vehicle, streamId)
    writeElectricalStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteBool(streamId, spec.glowPlugActive == true)
    if spec.glowPlugActive then streamWriteBool(streamId, spec.glowPlugReady == true) end
end

function M.readStream(vehicle, streamId)
    readElectricalStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.glowPlugActive = streamReadBool(streamId)
    spec.glowPlugReady = spec.glowPlugActive and streamReadBool(streamId)
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_electrical) ~= 0) then
        writeElectricalStream(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        readElectricalStream(vehicle, streamId)
    end
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec._lastSyncElectrical_batterySoc = spec.batterySoc
    spec._lastSyncElectrical_batteryChargeAh = spec.batteryChargeAh
    spec._lastSyncElectrical_batteryTerminalVoltage = spec.batteryTerminalVoltageV
    spec._lastSyncElectrical_systemVoltage = spec.systemVoltageV
end

function M.raiseDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    spec.adsSyncRevision_electrical = (spec.adsSyncRevision_electrical or 0) + 1
    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_electrical)
    M.initializeSyncState(vehicle)
    return true
end

function M.markDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    local previous, current = spec._lastSyncElectrical_systemVoltage, spec.systemVoltageV
    local C = ADS_Config.ELECTRICAL
    local circuits = C.CONSUMERS
    local crossed = previous ~= nil and current ~= nil and (
        (previous <= C.INSTRUMENT_POWER.failV) ~= (current <= C.INSTRUMENT_POWER.failV)
        or (previous >= C.INSTRUMENT_POWER.recoverV) ~= (current >= C.INSTRUMENT_POWER.recoverV)
        or (previous <= C.TERMINAL_POWER.failV) ~= (current <= C.TERMINAL_POWER.failV)
        or (previous >= C.TERMINAL_POWER.recoverV) ~= (current >= C.TERMINAL_POWER.recoverV)
        or (previous <= circuits.CAB.failV) ~= (current <= circuits.CAB.failV)
        or (previous <= circuits.LIGHTS.failV) ~= (current <= circuits.LIGHTS.failV))
    if crossed or syncFloatChanged(spec._lastSyncElectrical_batterySoc, spec.batterySoc, M.SYNC_EPSILON)
        or syncFloatChanged(
            spec._lastSyncElectrical_batteryChargeAh,
            spec.batteryChargeAh,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncElectrical_batteryTerminalVoltage,
            spec.batteryTerminalVoltageV,
            M.SYNC_EPSILON
        )
        or syncFloatChanged(
            spec._lastSyncElectrical_systemVoltage,
            spec.systemVoltageV,
            M.SYNC_EPSILON
        ) then
        return M.raiseDirty(vehicle)
    end

    return false
end

-- ==========================================================
--                     ELECTRICAL MODEL
-- ==========================================================

local getBatteryChargeAcceptance

local function evaluateAlternatorRpmCurve(curveData, rpmNorm)
    rpmNorm = math.clamp(rpmNorm or 0, 0, 1)
    if type(curveData) ~= "table" then
        return nil
    end

    local points = {}
    for _, point in pairs(curveData) do
        local x, y
        if type(point) == "table" then
            x = tonumber(point.x or point.rpm or point.rpmNorm or point[1])
            y = tonumber(point.y or point.factor or point.output or point[2])
        end

        if x ~= nil and y ~= nil then
            table.insert(points, {
                x = math.clamp(x, 0, 1),
                y = math.max(y, 0)
            })
        end
    end

    if #points == 0 then
        return nil
    end

    table.sort(points, function(a, b) return a.x < b.x end)

    if rpmNorm <= points[1].x then
        return points[1].y
    end

    for i = 2, #points do
        local p0 = points[i - 1]
        local p1 = points[i]
        if rpmNorm <= p1.x then
            local span = math.max(p1.x - p0.x, 0.000001)
            local t = (rpmNorm - p0.x) / span
            return p0.y + (p1.y - p0.y) * t
        end
    end

    return points[#points].y
end

local function getEnvironmentTemperatureC(vehicle)
    if ADS_Thermal ~= nil and ADS_Thermal.getEnvironmentTemperature ~= nil then
        return ADS_Thermal.getEnvironmentTemperature(vehicle, 15)
    end
    local override = vehicle ~= nil and ADS_Thermal ~= nil and ADS_Thermal.getLabOverride ~= nil
        and ADS_Thermal.getLabOverride(vehicle, "ambient") or nil
    if override ~= nil then
        return override
    end

    local environmentTemp = 15
    if g_currentMission ~= nil
        and g_currentMission.environment ~= nil
        and g_currentMission.environment.weather ~= nil
        and g_currentMission.environment.weather.forecast ~= nil then
        local weather = g_currentMission.environment.weather.forecast:getCurrentWeather()
        environmentTemp = sanitizeNumber(weather ~= nil and weather.temperature or nil, 15, -80, 80)
    end

    return environmentTemp
end

-- ==========================================================
--                    BATTERY STORAGE
-- ==========================================================

local function getMonthlyLoss(tempC)
    local curve = ADS_Config.ELECTRICAL.STORAGE_SELF_DISCHARGE
    if tempC <= curve[1][1] then return curve[1][2] end
    for i = 2, #curve do
        local right = curve[i]
        if tempC <= right[1] then
            local left = curve[i - 1]
            local t = (tempC - left[1]) / (right[1] - left[1])
            return left[2] + t * (right[2] - left[2])
        end
    end
    return curve[#curve][2]
end

local function storageWear(health)
    return 1 + ADS_Config.ELECTRICAL.STORAGE_WEAR_MULTIPLIER * (1 - health) ^ 2
end

local function storageExposure(loss, months)
    return -math.log(1 - loss) * months
end

local function getAmbientStorageLoss()
    local env = g_currentMission and g_currentMission.environment
    local weather = env and env.weather
    local air = weather and weather.getCurrentTemperature and weather:getCurrentTemperature()
    return getMonthlyLoss(tonumber(air) or getEnvironmentTemperatureC())
end

-- One bounded history per mission covers the longest parked interval plus
-- scheduler jitter. Only the accumulated exposure survives a world save.
local function newStorageHistory(now)
    local c = ADS_Config.ELECTRICAL
    local window = ADS_Config.MAIN.INACTIVE_UPDATE_DELAY_TUNING.max + 2 * ADS_Config.MAIN.UPDATE_DELAY_TUNING.max
    return {times = {now}, rates = {getAmbientStorageLoss()}, last = 1,
        size = math.ceil(window / c.STORAGE_WEATHER_INTERVAL_MS) + 2}
end

function M.setStorageExposure(value)
    local mission = g_currentMission
    if mission == nil then return end
    mission.adsStorageExposure = sanitizeNumber(value, 0, 0)
    mission.adsStorageMonths = 0
    mission.adsStorageCalendarTime = nil
    mission.adsStorageHistory = nil
end

local function advanceStorageClock(sampleWeather)
    local mission = g_currentMission
    if mission == nil or AdvancedDamageSystem.getStorageCalendarTime == nil then return nil end
    local now = AdvancedDamageSystem.getStorageCalendarTime()
    if now == nil then return nil end
    local last, history = mission.adsStorageCalendarTime, mission.adsStorageHistory
    mission.adsStorageCalendarTime = now
    if history == nil or last == nil or now < last then
        mission.adsStorageHistory = newStorageHistory(now)
        return mission.adsStorageExposure or 0, mission.adsStorageMonths or 0
    end

    -- Close elapsed time at the previously observed rate. Reading an item
    -- must never assign the weather at withdrawal to the entire interval.
    local index = (history.last - 1) % history.size + 1
    local loss = history.rates[index]
    if now > last then
        local elapsed = (now - last) * ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR
        mission.adsStorageExposure = (mission.adsStorageExposure or 0) + storageExposure(loss, elapsed)
        -- Elapsed calendar months already include each interval's setting.
        -- Only differences between samples in this session are needed.
        mission.adsStorageMonths = (mission.adsStorageMonths or 0) + elapsed
    end
    if sampleWeather then
        local nextLoss = getAmbientStorageLoss()
        if nextLoss ~= loss then
            if history.times[index] ~= now then
                history.last = history.last + 1
                index = index % history.size + 1
            end
            history.times[index], history.rates[index] = now, nextLoss
        end
    end
    return mission.adsStorageExposure or 0, mission.adsStorageMonths or 0
end

function M.updateStorageWeather(dt)
    local mission = g_currentMission
    if dt ~= nil then
        local interval = ADS_Config.ELECTRICAL.STORAGE_WEATHER_INTERVAL_MS
        local elapsed = (mission.adsStorageWeatherMs or 0) + dt
        mission.adsStorageWeatherMs = elapsed % interval
        if elapsed < interval then return end
    end
    advanceStorageClock(true)
end

function M.getStorageExposure()
    return advanceStorageClock(false)
end

-- Close the previous interval before adopting a new location. Keep the
-- outdoor stamp for save compatibility and for all time without a room.
function M.sampleBatteryStorage(record, exposure, months, air)
    local last, start = record.batteryStorageExposure, record.batteryStorageMonths
    local previousAir = record.batteryStorageAir
    record.batteryStorageExposure, record.batteryStorageMonths, record.batteryStorageAir = exposure, months, air
    if not last or exposure <= last then return 0 end
    if previousAir and start and months and months > start then
        return storageExposure(getMonthlyLoss(previousAir), months - start)
    end
    return exposure - last
end

function M.getExposedBatterySoc(soc, health, exposure)
    return soc * math.exp(-exposure * storageWear(health))
end

-- A stock snapshot has no physical item to tick. Settle just the exposure
-- since issue, without a standby load or a second per-vehicle timer.
function M.settleStockBattery(part)
    local now = M.getStorageExposure()
    if now == nil then return end
    local last = part.batteryStorageExposure
    if last ~= nil and now > last then
        part.soc = M.getExposedBatterySoc(part.soc, part.health, now - last)
    end
    part.batteryStorageExposure = now
end

local function hasIgnition(vehicle, spec)
    if spec.isCranking then return true end
    local state = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil
    return MotorState ~= nil and state ~= nil and (state == MotorState.IGNITION or state == MotorState.STARTING)
end

-- Available source charge in Ah. A powered mains supply has no capacity limit.
-- The optional second result identifies power from a fixed grid outlet.
local function getChargerAvailableAh(source)
    if ADS_MobileCharger ~= nil then
        local availableAh, onGrid = ADS_MobileCharger.getAvailableAh(source)
        return availableAh or math.huge, onGrid
    end
    return math.huge
end

local function getChargerSourceVoltage()
    local C = ADS_Config.ELECTRICAL or {}
    return math.min(sanitizeNumber(C.MOBILE_CHARGER_SOURCE_VOLTAGE_V, 12.6, 0, 30),
        sanitizeNumber(C.OCV_FULL_V, 12.7, 0, 30))
end

local function getChargerCurrentLimits(source)
    local C = ADS_Config.ELECTRICAL or {}
    if source ~= nil and ADS_MobileCharger ~= nil and ADS_MobileCharger.isPortable ~= nil
        and ADS_MobileCharger.isPortable(source) then
        local chargeLimitA = sanitizeNumber(C.BS140_CHARGE_CURRENT_A, 20, 0, 10000)
        return chargeLimitA, chargeLimitA, sanitizeNumber(C.BS140_CRANK_CURRENT_A, 120, 0, 10000)
    end
    return sanitizeNumber(C.MOBILE_CHARGER_MAX_OUTPUT_A, 60, 0, 10000),
        sanitizeNumber(C.MOBILE_CHARGER_CHARGE_CURRENT_A, 40, 0, 10000),
        sanitizeNumber(C.MOBILE_CHARGER_CRANK_CURRENT_A, 350, 0, 10000)
end

local function consumeChargerAh(source, amountAh, startMs, endMs, target)
    if ADS_MobileCharger ~= nil then ADS_MobileCharger.consumeServer(source, amountAh, startMs, endMs, target) end
end

local function getChargerGameTimeMs()
    if ADS_RoomProbe ~= nil and ADS_RoomProbe.gameTimeMs ~= nil then return ADS_RoomProbe.gameTimeMs() end
end

-- A clamp connection also samples the clock while powered by the built-in
-- battery, so plugging the charger in starts a fresh grid interval.
local function sampleMainsChargeInterval(state, onGrid)
    local previous, now = state.adsMainsChargeSince, getChargerGameTimeMs()
    state.adsMainsChargeSince = now
    if onGrid and previous ~= nil and now ~= nil and now >= previous then return previous, now end
end

local function getChargerChargeHours(dtS, startMs, endMs)
    if startMs ~= nil then return (endMs - startMs) / 3600000 end
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local timeScale = sanitizeNumber(missionInfo ~= nil and missionInfo.timeScale, 1, 0)
    return dtS * timeScale / 3600
end

-- On generating farms keep each change in charge current, including
-- completion before the interval ends. Otherwise only tariff edges matter.
local function getChargeTariffSplits(startMs, endMs, source)
    if startMs == nil or endMs <= startMs or ADS_Electricity == nil or ADS_Electricity.nextBoundary == nil then return end
    if ADS_Electricity.needsProfile and ADS_Electricity.needsProfile(source) then return {profile = true} end
    local boundary = ADS_Electricity.nextBoundary(startMs)
    if boundary ~= nil and boundary < endMs then return {nextMs = boundary} end
end

local function recordChargeTariffSplits(splits, endMs, remainingHours, stepHours, deliveredAh, stepAh)
    local boundary = splits.nextMs
    local stepStart = endMs - remainingHours * 3600000
    if splits.profile then
        if deliveredAh > 0 then
            local index = #splits + 1
            splits[index], splits[index + 1] = stepStart, deliveredAh
        end
        return
    end
    local stepEnd = stepStart + stepHours * 3600000
    while boundary ~= nil and boundary <= stepEnd do
        local fraction = math.clamp((boundary - stepStart) / (stepHours * 3600000), 0, 1)
        local index = #splits + 1
        splits[index], splits[index + 1] = boundary, deliveredAh + stepAh * fraction
        boundary = ADS_Electricity.nextBoundary(boundary)
    end
    splits.nextMs = boundary
end

local function consumeSplitCharge(source, deliveredAh, startMs, endMs, splits, target)
    local previousAh = 0
    for i = 1, #splits, 2 do
        local boundary, totalAh = splits[i], math.min(splits[i + 1], deliveredAh)
        consumeChargerAh(source, totalAh - previousAh, startMs, boundary, target)
        startMs, previousAh = boundary, totalAh
    end
    consumeChargerAh(source, deliveredAh - previousAh, startMs, endMs, target)
end

local function hasExternalSupply(connection)
    if connection == nil then return false end
    if connection.kind == "mobileCharger" then return getChargerAvailableAh(connection.object) > 0 end
    -- Leads between two stopped machines do not provide charging power.
    local other = connection.object or connection
    return other.getIsMotorStarted ~= nil and other:getIsMotorStarted()
end

-- Fractional iteration of SOC' = SOC * retention - draw. Standby is a
-- constant Ah load, so successive weather segments must stay in time order.
local function dischargeSegment(soc, wear, draw, rate, elapsed)
    local retention = (1 - rate) ^ wear
    local remaining = retention ^ elapsed
    local periods = retention < 1 and (1 - remaining) / (1 - retention) or elapsed
    return soc * remaining - draw * periods
end

local function storedCharge(soc, wear, draw, months, endTime)
    local factor = ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR
    local history = g_currentMission and g_currentMission.adsStorageHistory
    if history == nil or endTime == nil then
        return dischargeSegment(soc, wear, draw, getAmbientStorageLoss(), months * factor)
    end
    local from = endTime - months
    local size, last = history.size, history.last
    local first = last
    while first > math.max(1, last - size + 1) and history.times[(first - 1) % size + 1] > from do
        first = first - 1
    end
    for i = first, last do
        local untilTime = i == last and endTime or math.min(endTime, history.times[i % size + 1])
        soc = dischargeSegment(soc, wear, draw, history.rates[(i - 1) % size + 1], (untilTime - from) * factor)
        if untilTime >= endTime or soc <= 0 then break end
        from = untilTime
    end
    return soc
end

local function applyStorageDischarge(vehicle, spec, months, inactive, endTime)
    local c = ADS_Config.ELECTRICAL
    if months == nil or months <= 0 or not vehicle.isServer or c.STORAGE_DISCHARGE_FACTOR <= 0
        or spec.batterySoc <= 0 or getLabOverride(spec, "freezeCharge") == 1
        or (not inactive and (hasExternalSupply(spec.externalPowerConnection) or spec.isCranking or spec.glowPlugActive
            or (vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted())))
        or (VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG)
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)) then
        return
    end

    local health = math.clamp(spec.consumables.battery.health or 1, 0.0001, 1)
    local draw = 0
    local isolated = M.areBatteryTerminalsDisconnected(vehicle)
    if not isolated and (inactive or not hasIgnition(vehicle, spec)) then
        local profile = spec.vehicleProfile
        local milliamps = c.STORAGE_BASE_MA
        if M.hasElectronicEngineControl(vehicle) then milliamps = milliamps + c.STORAGE_ECU_MA end
        if profile and profile.hasCabTerminal then milliamps = milliamps + c.STORAGE_TERMINAL_MA end
        local tier = getBatteryTierConfig(spec)
        local capacity = (getBatteryNominalCapacityAh(spec) or c.BATTERY_NOMINAL_CAPACITY)
            * (tier.CAPACITY_MULTIPLIER or 1) * M.getBatteryCapacityFactor(health)
        draw = milliamps * 0.001 * c.STORAGE_HOURS_PER_MONTH / math.max(capacity, 0.01)
    end
    spec.batterySoc = math.max(storedCharge(spec.batterySoc, storageWear(health), draw, months, endTime), 0)
end

-- Settle only this battery before a transfer, save or change of settings.
-- The main scheduler subtracts the settled interval from its next update.
local function flushSingleStorage(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local schedule = spec and spec.adsUpdateSchedule
    if schedule == nil or schedule.updating or not vehicle.isServer then return end
    local now = AdvancedDamageSystem.getStorageCalendarTime()
    local last = schedule.batterySettledUntil or schedule.lastUpdateCalendarTime
    if now == nil or last == nil or now <= last then return end
    schedule.batterySettledUntil = now
    if ADS_Consumables.isConsumableInstalled(vehicle, "battery") then
        local before = spec.batterySoc
        applyStorageDischarge(vehicle, spec, now - last, schedule.slow, now)
        if before ~= spec.batterySoc then
            M.rescaleBatteryChargeFromSoc(vehicle)
            M.markDirty(vehicle)
        end
    end
end

function M.flushVehicleStorage(vehicle)
    flushSingleStorage(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local other = spec and spec.externalPowerConnection
    if other ~= nil and other.kind ~= "mobileCharger" then
        flushSingleStorage(other.object or other)
    end
end

function M.flushStorageDischarge()
    M.getStorageExposure()
    if ADS_Main == nil or ADS_Main.vehicles == nil then return end
    for _, vehicle in pairs(ADS_Main.vehicles) do
        if vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded() then
            flushSingleStorage(vehicle)
        end
    end
end

-- ==========================================================
--                   ALTERNATOR AND LOADS
-- ==========================================================

local function calculateAlternatorOutput(vehicle, isMotorStarted, iLoads, batteryState, batteryBacked)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0, 0
    end

    local cfg = ADS_Config.ELECTRICAL or {}
    local isBatteryBacked = batteryBacked ~= false

    local iAltAvail = 0
    local iAltRaw = 0
    local altFactor = 0
    local acceptK, tempK, socK, healthK = 1.0, 1.0, 1.0, 1.0

    local batteryTempC = getBatteryTemperatureC(spec)
    local batterySoc = spec.batterySoc
    local batteryHealth = (spec.consumables ~= nil and spec.consumables.battery ~= nil)
        and spec.consumables.battery.health
        or 1.0

    if batteryState ~= nil then
        batteryTempC = batteryState.tempC
        batterySoc = batteryState.soc
        batteryHealth = batteryState.health
    end

    if isMotorStarted then
        local motor = vehicle:getMotor()
        if motor ~= nil then
            local lastRpm = motor:getLastModulatedMotorRpm() or 0
            local maxRpm = math.max(motor.maxRpm or 1, 1)
            local rpmNorm = math.clamp(lastRpm / maxRpm, 0, 1)

            local curveFactor = evaluateAlternatorRpmCurve(cfg.ALT_RPM_CURVE, rpmNorm)
            if curveFactor == nil then
                local idleFactor = math.clamp(cfg.ALT_IDLE_FACTOR or 0.25, 0, 1)
                curveFactor = idleFactor + (1 - idleFactor) * rpmNorm
            end

            altFactor = math.max(curveFactor, 0)
            iAltRaw = M.getNominalAlternatorCurrent(vehicle)
                * altFactor * getEffectiveAlternatorOutputScale(vehicle)

            local loadA = math.max(iLoads or 0, 0)
            local chargeHeadroomA = math.max(iAltRaw - loadA, 0)

            if not isBatteryBacked then
                -- Without a battery the alternator only carries the loads;
                -- there is no charge acceptance to limit or to target.
                acceptK = 0
                iAltAvail = math.min(iAltRaw, loadA)
            else
                acceptK, tempK, socK, healthK =
                    getBatteryChargeAcceptance(batteryTempC, batterySoc, batteryHealth)

                if iAltRaw <= loadA then
                    iAltAvail = iAltRaw
                else
                    iAltAvail = loadA + chargeHeadroomA * acceptK
                end
            end
        end
    end

    if ADS_Config.DEBUG then
        local dbg = spec.debugData.battery
        dbg.iAltAvail = iAltAvail or 0
        dbg.iAltRaw = iAltRaw or 0
        dbg.altFactor = altFactor or 0
        dbg.acceptK = acceptK
        dbg.acceptTempK = tempK
        dbg.acceptSocK = socK
        dbg.acceptHealthK = healthK
        dbg.acceptSourceSoc = batterySoc or 0
        dbg.acceptSourceTempC = batteryTempC or 0
        dbg.acceptSourceHealth = batteryHealth or 1
        dbg.acceptUsesExternalState = batteryState ~= nil
    end

    return iAltAvail, iAltRaw
end

-- Load multiplier per load part (base, lights, cab, pulse, starter) from the
-- consumers of ELECTRICAL.CONSUMERS that feed on it.
local function getConsumerLoadScales(vehicle)
    local scales = {}
    local consumersConfig = (ADS_Config.ELECTRICAL or {}).CONSUMERS or {}
    if ADS_VehiclePerformance == nil or ADS_VehiclePerformance.resolveEffectForConsumer == nil then
        return scales
    end
    for consumerId, consumerConfig in pairs(consumersConfig) do
        local loadKey = consumerConfig.load
        if loadKey ~= nil then
            local scale = math.clamp(tonumber(ADS_VehiclePerformance.resolveEffectForConsumer(
                vehicle,
                "ELECTRICAL_CONSUMER_LOAD_MODIFIER",
                consumerId
            )) or 1, 0, 1)
            scales[loadKey] = (scales[loadKey] or 1) * scale
        end
    end
    return scales
end

-- Nominal starter draw before random spread, including battery size and starter wear.
local function getNominalCrankCurrentA(vehicle, spec, stepSizeScale)
    local override = getLabOverride(spec, "crankingA")
    if override ~= nil then
        return override
    end

    local C = ADS_Config.ELECTRICAL or {}
    local starterCurrentEffect = ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect(vehicle, "STARTER_CURRENT_DRAW_MODIFIER")
        or nil
    local starterCurrentScale = 1.0 + math.max(
        tonumber(starterCurrentEffect ~= nil and starterCurrentEffect.value) or 0,
        0
    )
    return sanitizeNumber(C.BATTERY_CRANK_CURRENT_A, 250, 0, 10000)
        * (stepSizeScale or getBatterySizeScale(spec))
        * starterCurrentScale
end

-- The maintenance pulse falls at the end of each period. Subtract cumulative
-- on-times so a solve spanning any number of periods still bills exact ms.
local function maintenanceOnMs(elapsed)
    if elapsed <= 0 then return 0 end
    local cfg = ADS_Config.COMPONENTS.INTAKE_HEATER
    local interval, on = cfg.MAINTAIN_INTERVAL_MS, cfg.MAINTAIN_ON_MS
    return math.floor(elapsed / interval) * on + math.max(elapsed % interval - (interval - on), 0)
end

-- Only the manual bits describe independent lamp groups. FS adds top/bottom
-- variants and automatic signals above this mask, even for an input of zero.
local function getLightingCurrent(vehicle, C, sizeScale, running)
    local lights = vehicle.spec_lights
    if lights == nil then return 0 end
    local mask = vehicle.getLightsTypesMask ~= nil and vehicle:getLightsTypesMask() or 0
    local limit = lights.maxLightStateMask or 0
    if limit > 0 then mask = mask % (limit + 1) end
    local groups = 0
    while mask > 0 do
        groups = groups + mask % 2
        mask = math.floor(mask / 2)
    end
    local amps = groups * C.LIGHTS_CURRENT_PER_LEVEL_A * sizeScale
    if running and lights.staticLights ~= nil and lights.staticLights.dayTimeLights ~= nil
        and #lights.staticLights.dayTimeLights > 0 then amps = amps + C.DAYTIME_LIGHT_CURRENT_A end
    if lights.beaconLightsActive or M.hasAutomaticBeacon(vehicle) then
        amps = amps + C.BEACON_CURRENT_A
    end
    local turn = lights.turnLightState
    if turn ~= nil and turn ~= Lights.TURNLIGHT_OFF then
        amps = amps + C.TURN_SIDE_CURRENT_A * C.TURN_DUTY * (turn == Lights.TURNLIGHT_HAZARD and 2 or 1)
    end
    if lights.brakeLightsVisibility then amps = amps + C.BRAKE_LIGHT_CURRENT_A end
    if lights.reverseLightsVisibility then amps = amps + C.REVERSE_LIGHT_CURRENT_A end
    if lights.interiorLightsAvailable and vehicle.getIsActiveForInteriorLights ~= nil
        and vehicle:getIsActiveForInteriorLights() then
        -- Brightness follows FS dawn/dusk. Avoid mutating the client cache
        -- via getInteriorLightBrightness(true) from the server simulation.
        local env = g_currentMission.environment
        local hour = env.currentHour + env.currentMinute / 60
        amps = amps + C.INTERIOR_LIGHT_CURRENT_A * math.clamp(math.max(10 - hour, hour - 16) / 2, 0, 1)
    end
    return amps
end

local function getAccessoryCurrent(vehicle, spec, C, dtS, running)
    local amps = 0
    if running and spec.reverseAlarmThreshold ~= nil and vehicle:getLastSpeed() > spec.reverseAlarmThreshold
        and vehicle.movingDirection ~= (vehicle.getReverserDirection == nil and 1 or vehicle:getReverserDirection()) then
        amps = C.REVERSE_ALARM_CURRENT_A
    end
    local hornMs = spec.hornElapsedMs or 0
    if spec.hornStartedMs ~= nil then
        local now = getMissionTimeMs()
        hornMs = hornMs + math.max(now - spec.hornStartedMs, 0)
        spec.hornStartedMs = now
    end
    if hornMs > 0 then
        amps = amps + C.HORN_CURRENT_A * math.min(hornMs / (dtS * 1000), 1)
        spec.hornElapsedMs = nil
    end
    local wipers = vehicle.spec_wipers
    if wipers ~= nil and wipers.hasWipers then
        for _, wiper in pairs(wipers.wipers) do
            if vehicle:getIsAnimationPlaying(wiper.animName) then
                amps = amps + C.WIPERS_CURRENT_A
                break
            end
        end
    end
    return amps
end

-- ==========================================================
--               EXTERNAL ELECTRICAL CONSUMERS
-- ==========================================================

local function getExternalLoadSpec(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    if not spec or not vehicle.isServer or vehicle.isDeleted or vehicle.isDeleting
        or spec.batterySoc == nil or spec.systemVoltageV == nil then return nil end
    return spec
end

-- Server-only, vehicle-local loads. The caller owns the switch and restores
-- its demand after loading. Zero removes the entry, including while excluded.
function M.setElectricalConsumer(vehicle, id, amps)
    local spec = getExternalLoadSpec(vehicle)
    if not spec or type(id) ~= "string" or not id:find("%S")
        or type(amps) ~= "number" or amps ~= amps or amps < 0
        or amps > ADS_Config.ELECTRICAL.MAX_EXTERNAL_LOAD_A then
        return false
    end

    local loads = spec.externalElectricalLoads
    local device = loads and loads.devices[id]
    if (device and device.amps or 0) == amps then return true end

    -- Sum only on changes, avoiding drift after repeated switches and
    -- keeping the scheduled solve independent of the number of devices.
    local total = amps
    if loads then
        for key, other in pairs(loads.devices) do
            if key ~= id then total = total + other.amps end
        end
    end
    if amps > 0 and total > ADS_Config.ELECTRICAL.MAX_EXTERNAL_LOAD_A then return false end

    if not isExcluded(vehicle) then
        if spec.adsUpdateSchedule and spec.adsUpdateSchedule.slow then
            AdvancedDamageSystem.flushInactiveSimulation(vehicle)
        else
            M.flushElectricalInterval(vehicle)
        end
    end
    if total == 0 then
        spec.externalElectricalLoads, spec.externalLoadA = nil, nil
    else
        loads = loads or {devices = {}, revision = 0}
        if amps > 0 then
            device = device or {}
            device.amps, device.changedAt = amps, loads.revision
            loads.devices[id] = device
        else
            loads.devices[id] = nil
        end
        spec.externalElectricalLoads, spec.externalLoadA = loads, total
    end
    return true
end

-- A device can check its nominal rating and detect voltage recovery even
-- after its own low-voltage cutoff removed its demand.
function M.getElectricalBusVoltage(vehicle)
    local spec = getExternalLoadSpec(vehicle)
    if not spec or isExcluded(vehicle) then return nil end
    local nominal = M.getNominalVoltage(vehicle)
    return spec.systemVoltageV * (nominal / 12), nominal
end

function M.getElectricalConsumerSupply(vehicle, id)
    local spec = getExternalLoadSpec(vehicle)
    local loads = spec and spec.externalElectricalLoads
    local device = loads and loads.devices[id]
    if not device or device.changedAt == loads.revision or isExcluded(vehicle) then return nil end
    if spec.systemVoltageV <= 0 then return 0, 0 end
    if loads.servedRatio == nil then return nil end
    return M.toDisplayVoltage(vehicle, spec.systemVoltageV), device.amps * loads.servedRatio
end

-- ----------------------------------------------------------
--                       CURRENT DEMAND
-- ----------------------------------------------------------

local function calculateCurrentLoadAmps(vehicle, isMotorStarted, envTemp, inactive, dtS, stepSizeScale)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end
    local C = ADS_Config.ELECTRICAL or {}
    local batterySizeScale = stepSizeScale or getBatterySizeScale(spec)

    local isUEYStock = not isMotorStarted
        and AdvancedDamageSystem ~= nil
        and AdvancedDamageSystem.getUEYItem ~= nil
        and AdvancedDamageSystem.getUEYItem(vehicle) ~= nil
    -- Key-off standby is already charged in calendar time. Never bill it
    -- again through the real-time solve, even with lamps or beacons on.
    local baseLoadA = 0
    local ecuA, instrumentA, terminalA = 0, 0, 0
    if not inactive and not isUEYStock then
        if isMotorStarted or hasIgnition(vehicle, spec) then
            baseLoadA = (isMotorStarted and C.RUNNING_BASE_CURRENT_A or C.IDLE_CURRENT_A) * batterySizeScale
            local profile = spec.vehicleProfile
            if M.hasElectronicEngineControl(vehicle) and spec.systemVoltageV > C.CONSUMERS.ECU.failV then
                ecuA = C.ECU_CURRENT_A * batterySizeScale
            end
            if not spec.instrumentsOff then instrumentA = C.INSTRUMENT_CURRENT_A * batterySizeScale end
            if profile ~= nil and profile.hasCabTerminal and not spec.cabTerminalOff then
                terminalA = C.TERMINAL_CURRENT_A * batterySizeScale
            end
        end
    end

    local cabFanA = isMotorStarted
        and (tonumber(C.CAB_FAN_CURRENT_A) or 12) * batterySizeScale or 0

    local winterHeaterA = 0

    if isMotorStarted and envTemp <= 15 then
        winterHeaterA = (tonumber(C.WINTER_HEATER_CURRENT_A) or 20)
            * ((15 - envTemp) / 15) * batterySizeScale

    end

    local lightsLoadA = not inactive and not spec.signalLightsOff and getLightingCurrent(vehicle, C, batterySizeScale, isMotorStarted) or 0
    local accessoryA = not inactive and not spec.accessoriesOff and getAccessoryCurrent(vehicle, spec, C, dtS, isMotorStarted) or 0

    local crankingA = 0
    local starterShare = not inactive and not isMotorStarted and spec.isCranking and starterLoadShare(spec, dtS) or 0
    if starterShare > 0 then
        local starterFullFailure = ADS_VehiclePerformance ~= nil
            and ADS_VehiclePerformance.resolveEffect(vehicle, "STARTER_FULL_FAILURE_EFFECT")
            or nil
        if starterFullFailure == nil or starterFullFailure.value ~= true then
            crankingA = getLabOverride(spec, "crankingA")
                or getNominalCrankCurrentA(vehicle, spec, stepSizeScale) * (0.8 + math.random() * 0.4)
            crankingA = crankingA * starterShare
        end
    end

    local isPeakPulse = math.random() > 0.95
    local nominalPulse = (
        isPeakPulse
            and (tonumber(C.PULSE_PEAK_CURRENT_A) or 20)
            or (tonumber(C.PULSE_BASE_CURRENT_A) or 2)
    ) + spec.extraCurrentPeak
    nominalPulse = nominalPulse * batterySizeScale
    local pulseA = isMotorStarted and (nominalPulse * math.random()) or 0

    -- Undervoltage states shed or throttle their consumer through
    -- ELECTRICAL_CONSUMER_LOAD_MODIFIER (1.0 = full draw).
    local loadScales = getConsumerLoadScales(vehicle)
    baseLoadA = baseLoadA * (loadScales.base or 1)
    ecuA = ecuA * (loadScales.base or 1)
    lightsLoadA = lightsLoadA * (loadScales.lights or 1)
    cabFanA = cabFanA * (loadScales.cab or 1)
    winterHeaterA = winterHeaterA * (loadScales.cab or 1)
    pulseA = pulseA * (loadScales.pulse or 1)
    crankingA = crankingA * (loadScales.starter or 1)

    local extraLoadA = getLabOverride(spec, "extraLoadA") or 0
    local glowPlugA = 0
    local glowCycle = not inactive and spec.glowPlugCycle or nil
    if glowCycle ~= nil then
        -- Charge only for elapsed preheat, including an early cutoff between
        -- solves. The average demand goes through the normal source budget.
        local now, elapsedMs = getMissionTimeMs(), dtS * 1000
        local fromMs = math.max(now - elapsedMs, glowCycle.startedAt)
        local endMs = glowCycle.startedAt + glowCycle.durationMs
        -- READY on plugs is passive. On a grid the first crank permanently
        -- cuts off maintenance pulses, even when a quick stop relights READY.
        local untilMs = math.min(now, glowCycle.stoppedAt or now, glowCycle.intake and glowCycle.readyUntil or endMs)
        local poweredMs = math.max(math.min(untilMs, endMs) - fromMs, 0)
        if untilMs > endMs and untilMs > fromMs then
            poweredMs = poweredMs + maintenanceOnMs(untilMs - endMs) - maintenanceOnMs(fromMs - endMs)
        end
        glowPlugA = glowCycle.currentA * poweredMs / elapsedMs
        -- Preserve the final fractional load and let stored heat expire even
        -- while running. The phase owner must publish cutoff before cleanup.
        if not spec.glowPlugActive and glowCycle.coolUntil ~= nil and now >= glowCycle.coolUntil then
            spec.glowPlugCycle = nil
        end
    end
    local externalA = not inactive and not isUEYStock and spec.externalLoadA or 0
    if not isMotorStarted and M.areBatteryTerminalsDisconnected(vehicle) then
        externalA = 0
        baseLoadA, lightsLoadA, cabFanA, winterHeaterA, pulseA, crankingA = 0, 0, 0, 0, 0, 0
        extraLoadA, accessoryA = 0, 0
        ecuA, instrumentA, terminalA = 0, 0, 0
        glowPlugA = 0
    end

    local baseSystemsA = baseLoadA + ecuA + instrumentA + terminalA
    local iLoads = baseSystemsA + lightsLoadA + accessoryA + cabFanA + winterHeaterA + crankingA + pulseA + extraLoadA + glowPlugA + externalA

    -- Per-circuit demand for the consumer registry (ELECTRICAL.CONSUMERS).
    spec.loadComponentsA = spec.loadComponentsA or {}
    local components = spec.loadComponentsA
    components.base = baseSystemsA
    components.lights = lightsLoadA
    components.cab = cabFanA + winterHeaterA + accessoryA
    components.pulse = pulseA
    components.starter = crankingA
    components.lab = extraLoadA
    components.external = externalA
    components.glowPlug = glowPlugA

    if ADS_Config.DEBUG then
        local dbg = spec.debugData.battery
        dbg.iLoads = iLoads
        dbg.baseLoadA = baseLoadA
        dbg.ecuA, dbg.instrumentA, dbg.terminalA = ecuA, instrumentA, terminalA
        dbg.lightsLoadA = lightsLoadA
        dbg.accessoryA = accessoryA
        dbg.cabFanA = cabFanA
        dbg.winterHeaterA = winterHeaterA
        dbg.peakPulseA = pulseA
        dbg.crankingLoadA = crankingA
        dbg.ueyIdleCurrentSuppressed = isUEYStock and 1 or 0
    end

    spec.iLoads = iLoads
    return iLoads
end

local function smoothstep(x)
    x = math.clamp(x, 0, 1)
    return x * x * (3 - 2 * x)
end

local function getBatteryOpenCircuitVoltage(soc)
    local C = ADS_Config.ELECTRICAL or {}
    local vEmpty = C.OCV_EMPTY_V
    local vFull = C.OCV_FULL_V

    soc = math.clamp(soc or 0, 0, 1)

    local shapedSoc = 0.65 * smoothstep(soc) + 0.35 * soc
    return vEmpty + (vFull - vEmpty) * shapedSoc
end

local function getBatteryTerminalVoltage(ocvV, iAltAvail, iLoads, isCranking, rIntOhm)
    local C = ADS_Config.ELECTRICAL or {}

    local chargeRisePer20A = C.BATTERY_CHARGE_RISE_PER_20A_V or 0.18
    local chargeRiseMaxV = C.BATTERY_CHARGE_RISE_MAX_V or 1.6
    local chargeTargetMaxV = C.BATTERY_CHARGE_TARGET_MAX_V or 14.4
    local chargeIrScale = C.BATTERY_CHARGE_IR_SCALE or 0.0

    local termMinV = C.BATTERY_TERMINAL_MIN_V or 8.5
    local termMaxV = C.BATTERY_TERMINAL_MAX_V or 14.8

    local iAlt = math.max(iAltAvail or 0, 0)
    local iLoad = math.max(iLoads or 0, 0)
    local iDischarge = math.max(iLoad - iAlt, 0)
    local iCharge = math.max(iAlt - iLoad, 0)

    local loadDropV = iDischarge * math.max(rIntOhm or 0, 0)

    local vTerm = (ocvV or 0) - loadDropV

    local linearChargeRiseV = (iCharge / 20) * chargeRisePer20A
    local irChargeRiseV = iCharge * math.max(rIntOhm or 0, 0) * math.max(chargeIrScale, 0)
    local chargeRiseV = math.min(linearChargeRiseV + irChargeRiseV, chargeRiseMaxV)
    if iCharge > 0 then
        vTerm = math.min(vTerm + chargeRiseV, math.min(chargeTargetMaxV, termMaxV))
    end

    vTerm = math.clamp(vTerm, termMinV, termMaxV)
    return vTerm, loadDropV, chargeRiseV, iDischarge, iCharge
end

-- Charger output shares the vehicle's 12 V internal reference and has a finite current limit.
-- It covers the part of the load the vehicle cannot supply itself and uses the
-- remaining current to charge the battery. It intentionally does not alter the
-- alternator current values used by the regular electrical model.
local function getMobileChargerSupport(ctx, outputLimitA, chargeLimitA, chargeAcceptanceK)
    local iAltAvail = math.max(ctx.iAltAvail or 0, 0)
    local iLoads = math.max(ctx.iLoads or 0, 0)
    local supportCurrentA = math.min(math.max(iLoads - iAltAvail, 0), outputLimitA)
    local requestedChargeCurrentA = chargeLimitA * math.clamp(chargeAcceptanceK or 0, 0, 1)
    local chargeCurrentA = math.min(requestedChargeCurrentA, math.max(outputLimitA - supportCurrentA, 0))

    return supportCurrentA, chargeCurrentA
end

-- Share of a running-engine deficit the battery can still cover. Above
-- BATTERY_SUPPORT_FADE_SOC the battery covers the whole deficit; below it the
-- support falls as sqrt(soc / fade), so the remaining charge runs out in a
-- finite time and the bus collapses at the very end, like a real battery.
local function getBatterySupportK(soc)
    local C = ADS_Config.ELECTRICAL or {}
    local fadeSoc = sanitizeNumber(C.BATTERY_SUPPORT_FADE_SOC, 0.05, 0, 1)
    soc = math.clamp(tonumber(soc) or 0, 0, 1)
    if fadeSoc <= 0 then
        return soc > 0 and 1 or 0
    end
    return math.sqrt(math.clamp(soc / fadeSoc, 0, 1))
end

M.getBatterySupportK = getBatterySupportK

-- batterySupportK (0..1) is the share of the deficit the battery can cover;
-- nil keeps the full support (legacy behaviour). Whatever neither the
-- alternator nor the battery can deliver is "unserved": the bus voltage then
-- falls until the consumers draw only the available current (resistive model).
-- Extra returns: unservedA, servedRatio.
local function getSystemVoltage(isMotorStarted, batteryTerminalV, iAltAvail, iLoads, alternatorOutputScale, skipBatterySupport, batterySupportK)
    local C = ADS_Config.ELECTRICAL

    batteryTerminalV = batteryTerminalV or 12.0
    iAltAvail = math.max(iAltAvail or 0, 0)
    iLoads = math.max(iLoads or 0, 0)
    alternatorOutputScale = math.clamp(alternatorOutputScale or 1.0, 0.0, 1.0)

    if not isMotorStarted then
        local ratio = batterySupportK or (batteryTerminalV > 0 and 1 or 0)
        return batteryTerminalV, batteryTerminalV, 0, 0, 0, 1, 0, iLoads * (1 - ratio), ratio
    end

    local supportK = 1
    if skipBatterySupport then
        supportK = 0
    elseif batterySupportK ~= nil then
        supportK = math.clamp(tonumber(batterySupportK) or 0, 0, 1)
    end

    local regMinV = C.ALTERNATOR_MIN_REGULATED_VOLTAGE or 13.6
    local regMaxV = C.ALTERNATOR_REGULATED_VOLTAGE or 14.1
    local altThreshold = math.clamp(C.ALT_HEALTH_REGULATION_THRESHOLD or 0.15, 0.01, 1.0)
    local regulationHealth = math.clamp((alternatorOutputScale - altThreshold) / math.max(1 - altThreshold, 0.0001), 0, 1)
    local regulatedV = regMinV + (regMaxV - regMinV) * regulationHealth

    local deficitA = math.max(iLoads - iAltAvail, 0)
    local surplusA = math.max(iAltAvail - iLoads, 0)
    local deficitSagPerAmp = C.ALT_DEFICIT_SAG_PER_AMP or 0.045
    local lowHealthDeficitMult = C.ALT_LOW_HEALTH_DEFICIT_MULT or 1.8
    local supportGain = math.clamp(C.ALT_BATTERY_SUPPORT_GAIN or 0.45, 0, 1)
    local maxSystemV = C.MAX_SYSTEM_VOLTAGE or 14.4
    local surplusHeadroomV = math.max(C.ALT_SURPLUS_CHARGE_HEADROOM_V or 0.15, 0)
    local healthDeficitMult = 1 + (1 - alternatorOutputScale) * math.max(lowHealthDeficitMult - 1, 0)
    local sagV = deficitA * deficitSagPerAmp * healthDeficitMult
    local chargeHeadroomV = 0

    local rawSystemV
    -- Voltage the consumers would see if every one of them were fully supplied.
    local suppliedV = regulatedV
    -- Below the regulation threshold the setpoint stays at the minimum.
    -- A weak alternator still supplies its current-limited share.
    if iAltAvail <= 0 then
        rawSystemV = batteryTerminalV
        suppliedV = batteryTerminalV
    elseif iAltAvail >= iLoads then
        local chargeHeadroomT = math.clamp(surplusA / 60, 0, 1)
        chargeHeadroomV = math.min(surplusHeadroomV * chargeHeadroomT, math.max(maxSystemV - regulatedV, 0))
        rawSystemV = regulatedV + chargeHeadroomV
    else
        local alternatorOnlyV = regulatedV - sagV
        local batterySupportV = batteryTerminalV
            + (regulatedV - batteryTerminalV) * supportGain * alternatorOutputScale
        -- The battery holds the bus up only as far as it can still deliver
        -- current; an empty battery adds nothing.
        rawSystemV = math.max(
            alternatorOnlyV,
            alternatorOnlyV + (batterySupportV - alternatorOnlyV) * supportK
        )
    end

    local minSystemV = C.MIN_SYSTEM_VOLTAGE or 9.0
    if skipBatterySupport then
        -- Without a battery the bus has no floor either.
        minSystemV = 0
    end
    rawSystemV = math.clamp(rawSystemV, minSystemV, maxSystemV)

    -- Current the sources cannot deliver at all. The bus then sits where the
    -- consumers draw exactly the available current; the floor above does not
    -- apply, because nothing could hold it.
    local batteryCoverA = deficitA * supportK
    local unservedA = math.max(deficitA - batteryCoverA, 0)
    local servedRatio = 1
    if unservedA > 0.001 and iLoads > 0.001 then
        servedRatio = math.clamp((iAltAvail + batteryCoverA) / iLoads, 0, 1)
        local loadExponent = math.max(sanitizeNumber(C.LOAD_VOLTAGE_EXPONENT, 1.0, 0.1, 5), 0.1)
        local limitedV = math.max(suppliedV, 0) * servedRatio ^ (1 / loadExponent)
        -- With no battery the served fraction already accounts for all unmet
        -- demand. Applying sag for the full requested load can erase a live bus.
        rawSystemV = math.clamp(skipBatterySupport and limitedV or math.min(rawSystemV, limitedV), 0, maxSystemV)
    end

    return rawSystemV, regulatedV, deficitA, sagV, regulationHealth, healthDeficitMult, chargeHeadroomV, unservedA, servedRatio
end

getBatteryChargeAcceptance = function(tempC, soc, health)
    local C = ADS_Config.ELECTRICAL or {}

    local tMin = C.CHARGE_ACCEPT_TEMP_MIN_C or -15
    local tMax = C.CHARGE_ACCEPT_TEMP_MAX_C or 25
    local deepSoc = C.CHARGE_ACCEPT_DEEP_SOC or 0.20
    local normalSoc = C.CHARGE_ACCEPT_NORMAL_SOC or 0.40
    local taperStart = C.CHARGE_TAPER_SOC_START or 0.80
    local taperEnd = C.CHARGE_TAPER_SOC_END or 0.98

    local kDeep = C.CHARGE_ACCEPT_DEEP_K or 1.0
    local kNormal = C.CHARGE_ACCEPT_NORMAL_K or 0.25
    local kFloat = C.CHARGE_ACCEPT_FLOAT_K or 0.05

    local minHealthK = math.clamp(C.BATTERY_HEALTH_ACCEPTANCE_MIN or 0.35, 0.02, 1.0)

    tempC = tempC or 20
    soc = math.clamp(soc or 1, 0, 1)
    health = math.clamp(health or 1, 0.0001, 1.0)

    local tempK
    if tempC <= tMin then
        tempK = 0.15
    elseif tempC >= tMax then
        tempK = 1.0
    else
        local t = (tempC - tMin) / math.max(tMax - tMin, 0.001)
        tempK = 0.15 + 0.85 * smoothstep(t)
    end

    local socK
    if soc <= deepSoc then
        socK = kDeep
    elseif soc < normalSoc then
        local t = (soc - deepSoc) / math.max(normalSoc - deepSoc, 0.001)
        socK = kDeep + (kNormal - kDeep) * smoothstep(t)
    elseif soc <= taperStart then
        socK = kNormal
    elseif soc < taperEnd then
        local t = (soc - taperStart) / math.max(taperEnd - taperStart, 0.001)
        socK = kNormal + (kFloat - kNormal) * smoothstep(t)
    else
        socK = kFloat
    end

    local healthK = minHealthK + (1 - minHealthK) * smoothstep(health)

    return math.clamp(tempK * socK * healthK, 0.02, 1.0), tempK, socK, healthK
end

-- availableAh: what the charger can still deliver. Returns the charge (Ah) it gave.
local function integrateMobileChargerCharge(ctx, outputLimitA, chargeLimitA, remainingHours, availableAh, splits, endMs)
    local capacityAh = math.max(ctx.capacityAh or 0.01, 0.01)
    local maxStepAh = capacityAh * sanitizeNumber(
        ADS_Config.ELECTRICAL.MOBILE_CHARGER_MAX_SOC_STEP, 0.001, 0.0001, 1
    )
    local deliveredAh = 0

    -- Each complete step adds maxStepAh, rather than consuming a fixed amount
    -- of game time. Work is bounded by the remaining battery capacity even at
    -- extreme time scales; no elapsed charging time is discarded below full SOC.
    while remainingHours > 0 and ctx.chargeAh < capacityAh and deliveredAh < availableAh do
        local acceptK = getBatteryChargeAcceptance(ctx.batteryTempC, ctx.soc, ctx.batteryHealth)
        local _, chargeCurrentA = getMobileChargerSupport(ctx, outputLimitA, chargeLimitA, acceptK)
        if chargeCurrentA <= 0 then
            break
        end

        local stepAh = math.min(chargeCurrentA * remainingHours, maxStepAh, capacityAh - ctx.chargeAh,
            availableAh - deliveredAh)
        local nextChargeAh = math.min(ctx.chargeAh + stepAh, capacityAh)
        if nextChargeAh <= ctx.chargeAh then
            break
        end
        local stepHours = stepAh / chargeCurrentA
        if splits ~= nil then recordChargeTariffSplits(splits, endMs, remainingHours, stepHours, deliveredAh, stepAh) end
        remainingHours = math.max(remainingHours - stepHours, 0)
        deliveredAh = deliveredAh + stepAh
        ctx.chargeAh = nextChargeAh
        ctx.soc = math.clamp(ctx.chargeAh / capacityAh, 0, 1)
    end
    return deliveredAh, remainingHours
end

-- ==========================================================
--                    BATTERY TEMPERATURE
-- ==========================================================

local function batteryThermalTarget(cfg, ambientC, engineC)
    local coupling = math.clamp(cfg.ENGINE_BAY_COUPLING or 0.30, 0, 1) * math.max(engineC - ambientC, 0)
    return ambientC + coupling, math.max(cfg.BATTERY_THERMAL_TAU_S or 120, 1), coupling
end

function M.advanceParkedBatteryTemperature(vehicle, seconds, airStart, airEnd)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not vehicle.isServer or spec == nil or spec.roomProbe or seconds <= 0 or not M.hasBatteryTerminals(vehicle) then
        return
    end

    local tauHours = ADS_Config.THERMAL.PARKED_TAU_H.BATTERY
    local current = sanitizeNumber(spec.batteryTempC, airStart, -80, 85)
    local result = ADS_Thermal.exchangeParked(current, airStart, airEnd, seconds, tauHours)
    result = math.clamp(result, -80, 85)
    if result ~= spec.batteryTempC then
        local previousCapacityFactor = getBatteryTempFactors(getBatteryTemperatureC(spec) or current)
        spec.batteryTempC = result
        if previousCapacityFactor ~= getBatteryTempFactors(getBatteryTemperatureC(spec)) then
            M.rescaleBatteryChargeFromSoc(vehicle)
            M.markDirty(vehicle)
        end
    end

    local dbg = ADS_Config.DEBUG and spec.debugData and spec.debugData.battery
    if dbg then
        dbg.ambientC = airEnd
        dbg.battTempTargetC = airEnd
        dbg.battTempTauS = tauHours * 3600 / ADS_Config.THERMAL.PARKED_SPEED
        dbg.battTempAlpha = 1 - math.exp(-seconds / dbg.battTempTauS)
        dbg.battTempCoupling = 0
        dbg.batteryTempC = getBatteryTemperatureC(spec)
    end
end

function M.updateRoomBatteryTemperature(vehicle, seconds, ambientC)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec.batteryTempC or not M.hasBatteryTerminals(vehicle) then return end
    if not spec.roomProbe.batteryTempC then spec.roomProbe.batteryTempC = spec.batteryTempC end
    local current = spec.batteryTempC
    local result = ADS_Thermal.exchangeParked(current, ambientC, ambientC, seconds, ADS_Config.THERMAL.PARKED_TAU_H.BATTERY)
    spec.batteryTempC = math.clamp(result, -80, 85)
end

function M.updateBatteryTemperatureC(vehicle, dtS, ambientC, engineC, iBatteryA, rintF, stepSizeScale)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local cfg = ADS_Config.ELECTRICAL or {}

    dtS = sanitizeNumber(dtS, 0, 0)
    ambientC = sanitizeNumber(ambientC, cfg.AMBIENT_DEFAULT_C or 15, -80, 80)

    local parked = (spec.roomProbe and not vehicle:getIsMotorStarted())
        or (ADS_Thermal ~= nil and ADS_Thermal.isParked ~= nil and ADS_Thermal.isParked(vehicle))
    local tempC = spec.batteryTempC or ambientC

    local batteryTier = (spec.consumables ~= nil and spec.consumables.battery ~= nil and spec.consumables.battery.tier)
        or (ADS_Config.CONSUMABLES ~= nil and ADS_Config.CONSUMABLES.BATTERY_DEFAULT_TIER)
        or "ORIGINAL"
    local tierConfig = (ADS_Config.CONSUMABLES ~= nil and ADS_Config.CONSUMABLES.BATTERY_TIERS and ADS_Config.CONSUMABLES.BATTERY_TIERS[batteryTier]) or {}
    local tierRintMult = tonumber(tierConfig.INTERNAL_RESISTANCE_MULTIPLIER) or 1.0

    local rRef = math.max(cfg.RINT_REF_OHM or 0.005, 0.0001) / (stepSizeScale or getBatterySizeScale(spec))
    rintF = sanitizeNumber(rintF, 1.0, 0.1, 10.0)
    local rInt = rRef * rintF * tierRintMult

    local iA = sanitizeNumber(iBatteryA, 0, 0, 10000)
    local pJouleW = iA * iA * rInt

    local cTh = math.max((cfg.BATTERY_THERMAL_CAPACITY_J_PER_K or 20000) * (stepSizeScale or getBatterySizeScale(spec)), 100)
    local change, dTJoule, targetC, tauS, couplingC, alpha, targetJouleRiseC
    if parked then
        -- Mission-time exchange already handles heat loss, so only deposit
        -- the energy generated during this real-time circuit solve.
        dTJoule = pJouleW * dtS / cTh
        change = dTJoule
    else
        engineC = sanitizeNumber(engineC, ambientC, -80, 160)
        targetC, tauS, couplingC = batteryThermalTarget(cfg, ambientC, engineC)
        targetJouleRiseC = (pJouleW * tauS) / cTh
        targetC = targetC + targetJouleRiseC
        alpha = 1 - math.exp(-dtS / tauS)
        dTJoule = targetJouleRiseC * alpha
        change = (targetC - tempC) * alpha
    end
    spec.batteryTempC = sanitizeNumber(tempC + change, ambientC, -80, 85)

    if ADS_Config.DEBUG and spec.debugData ~= nil and spec.debugData.battery ~= nil then
        local dbg = spec.debugData.battery
        dbg.dtS = dtS
        dbg.engineC = engineC
        dbg.battTempTargetJouleRiseC = targetJouleRiseC
        if not parked then
            dbg.ambientC = ambientC
            dbg.battTempTargetC = targetC
            dbg.battTempAlpha = alpha
            dbg.battTempCoupling = couplingC
            dbg.battTempTauS = tauS
        end
        dbg.batteryTempC = getBatteryTemperatureC(spec)
        dbg.iBatteryA = iA
        dbg.rintFactor = rintF
        dbg.rIntOhm = rInt
        dbg.pJouleW = pJouleW
        dbg.dTJoule = dTJoule
    end
end

-- ==========================================================
--                     BATTERY CONTEXT
-- ==========================================================

local function buildBatteryContext(vehicle, dtS, inactive, standalone)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or M.areBatteryTerminalsDisconnected(vehicle)
        or not ADS_Consumables.isConsumableInstalled(vehicle, "battery") then
        return nil
    end

    local isMotorStarted = not inactive and vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() or false

    local environmentTemp = getEnvironmentTemperatureC(vehicle)

    spec.batteryTempC = sanitizeNumber(spec.batteryTempC, environmentTemp, -80, 85)
    local batteryTempC = getBatteryTemperatureC(spec)
    local _, rintF = getBatteryTempFactors(batteryTempC)
    -- Nominal capacity (including a Lab override) is fixed for this solve only.
    -- External sources keep their own per-vehicle sampling.
    local stepSizeScale = standalone and getBatterySizeScale(spec) or nil
    local iLoads = sanitizeNumber(
        calculateCurrentLoadAmps(vehicle, isMotorStarted, environmentTemp, inactive, dtS, stepSizeScale), 0, 0, 10000
    )

    local nominalCapacityAh = sanitizeNumber(getBatteryNominalCapacityAh(spec),
        ADS_Config.ELECTRICAL.BATTERY_NOMINAL_CAPACITY or 1, 1, 10000)
    local batteryHealth = sanitizeNumber(spec.consumables.battery.health, 1.0, 0.0001, 1.0)
    local referenceAh, usableCapacityAh, tierConfig, batteryTier, tierCapMult =
        getBatteryCapacityAtTemperature(spec, nominalCapacityAh, 1, batteryHealth)
    local tierRintMult = tonumber(tierConfig.INTERNAL_RESISTANCE_MULTIPLIER) or 1.0

    spec.batterySoc = sanitizeNumber(spec.batterySoc, 1.0, 0, 1)
    local freezeCharge = getLabOverride(spec, "freezeCharge") == 1
    -- One transferred Ah must have the same value at both ends of the leads.
    local soc = spec.batterySoc
    local chargeAh = soc * referenceAh

    local cfg = ADS_Config.ELECTRICAL or {}
    local rRef = math.max(cfg.RINT_REF_OHM or 0.005, 0.0001) / (stepSizeScale or getBatterySizeScale(spec))
    local healthRintMult = M.getBatteryResistanceFactor(batteryHealth)
    local rIntOhm = rRef * (rintF or 1) * healthRintMult * tierRintMult

    local iAltAvail, iAltRaw = calculateAlternatorOutput(vehicle, isMotorStarted, iLoads)
    iAltAvail = sanitizeNumber(iAltAvail, 0, 0, 10000)
    iAltRaw = sanitizeNumber(iAltRaw, iAltAvail, 0, 10000)

    -- External sources need the initial voltage. A standalone solve only
    -- uses the voltage after the charge transfer.
    local ocvV = not standalone and getBatteryOpenCircuitVoltage(soc) or nil

    return {
        vehicle = vehicle,
        spec = spec,
        dtS = dtS,
        standalone = standalone,

        isMotorStarted = isMotorStarted,
        environmentTemp = environmentTemp,

        batteryTempC = batteryTempC,
        stepSizeScale = stepSizeScale,
        batteryHealth = batteryHealth,
        batteryTier = batteryTier,
        tierCapMult = tierCapMult,
        tierRintMult = tierRintMult,

        rintF = rintF,

        nominalCapacityAh = nominalCapacityAh,
        usableCapacityAh = usableCapacityAh,
        capacityAh = referenceAh,

        chargeAh = chargeAh,
        soc = soc,
        freezeCharge = freezeCharge,

        rIntOhm = rIntOhm,
        ocvV = ocvV,

        iLoads = iLoads,
        iAltAvail = iAltAvail,
        iAltRaw = iAltRaw
    }, rRef, healthRintMult
end

-- ==========================================================
--                EXTERNAL POWER CALCULATION
-- ==========================================================

local function orderExternalPowerContexts(ctxA, ctxB)
    if ctxA == nil or ctxB == nil then
        return ctxA, ctxB
    end

    local aStarted = ctxA.isMotorStarted == true
    local bStarted = ctxB.isMotorStarted == true
    if aStarted ~= bStarted then
        if aStarted then
            return ctxB, ctxA
        end

        return ctxA, ctxB
    end

    local aOcv = tonumber(ctxA.ocvV) or 0
    local bOcv = tonumber(ctxB.ocvV) or 0
    if math.abs(aOcv - bOcv) > 0.001 then
        if aOcv < bOcv then
            return ctxA, ctxB
        end

        return ctxB, ctxA
    end

    local aSoc = tonumber(ctxA.soc) or 0
    local bSoc = tonumber(ctxB.soc) or 0
    if math.abs(aSoc - bSoc) > 0.0001 then
        if aSoc < bSoc then
            return ctxA, ctxB
        end

        return ctxB, ctxA
    end

    local aCharge = tonumber(ctxA.chargeAh) or 0
    local bCharge = tonumber(ctxB.chargeAh) or 0
    if math.abs(aCharge - bCharge) > 0.0001 then
        if aCharge < bCharge then
            return ctxA, ctxB
        end

        return ctxB, ctxA
    end

    local aKey = tonumber(ctxA.vehicle ~= nil and (ctxA.vehicle.rootNode or ctxA.vehicle.id or ctxA.vehicle.uniqueId) or 0) or 0
    local bKey = tonumber(ctxB.vehicle ~= nil and (ctxB.vehicle.rootNode or ctxB.vehicle.id or ctxB.vehicle.uniqueId) or 0) or 0
    if aKey <= bKey then
        return ctxA, ctxB
    end

    return ctxB, ctxA
end

local function buildCompositeBatteryContext(consumerCtx, donorCtx)
    if consumerCtx == nil or donorCtx == nil then
        return nil
    end

    local cableResistanceOhm = ADS_Config.ELECTRICAL.JUMPER_CABLE_RESISTANCE_OHM

    local totalCapacityAh = math.max(
        (consumerCtx.capacityAh or 0) + (donorCtx.capacityAh or 0),
        0.01
    )

    local totalChargeAh = math.max(
        (consumerCtx.chargeAh or 0) + (donorCtx.chargeAh or 0),
        0
    )

    local compositeSoc = math.clamp(totalChargeAh / totalCapacityAh, 0, 1)

    local compositeTempC =
        ((consumerCtx.batteryTempC or 20) * (consumerCtx.capacityAh or 0) +
         (donorCtx.batteryTempC or 20) * (donorCtx.capacityAh or 0))
        / totalCapacityAh

    local compositeHealth =
        ((consumerCtx.batteryHealth or 1.0) * (consumerCtx.capacityAh or 0) +
         (donorCtx.batteryHealth or 1.0) * (donorCtx.capacityAh or 0))
        / totalCapacityAh

    local rConsumer = math.max(consumerCtx.rIntOhm or 0.01, 0.0001)
    local rDonorPath = math.max((donorCtx.rIntOhm or 0.01) + cableResistanceOhm, 0.0001)

    local gConsumer = 1 / rConsumer
    local gDonor = 1 / rDonorPath

    local compositeRintOhm = 1 / math.max(gConsumer + gDonor, 0.0001)
    local compositeOcvV = getBatteryOpenCircuitVoltage(compositeSoc)

    return {
        capacityAh = totalCapacityAh,
        chargeAh = totalChargeAh,
        soc = compositeSoc,

        tempC = compositeTempC,
        health = compositeHealth,

        ocvV = compositeOcvV,
        rIntOhm = compositeRintOhm,

        cableResistanceOhm = cableResistanceOhm,

        conductanceConsumer = gConsumer,
        conductanceDonor = gDonor
    }
end

local function calculateBatteryBalanceCurrent(consumerCtx, donorCtx, compositeCtx)
    if consumerCtx == nil or donorCtx == nil or compositeCtx == nil then
        return 0
    end

    local cableResistanceOhm = math.max(compositeCtx.cableResistanceOhm or 0.01, 0.0001)
    local maxCableCurrentA = ADS_Config.ELECTRICAL.EXTERNAL_POWER_MAX_CABLE_CURRENT_A or 400

    local consumerOcvV = tonumber(consumerCtx.ocvV) or 0
    local donorOcvV = tonumber(donorCtx.ocvV) or 0

    local consumerRint = math.max(tonumber(consumerCtx.rIntOhm) or 0.01, 0.0001)
    local donorRint = math.max(tonumber(donorCtx.rIntOhm) or 0.01, 0.0001)

    local totalPathResistanceOhm = consumerRint + donorRint + cableResistanceOhm

    local balanceCurrentA = (donorOcvV - consumerOcvV) / totalPathResistanceOhm

    balanceCurrentA = math.clamp(balanceCurrentA, -maxCableCurrentA, maxCableCurrentA)

    return balanceCurrentA
end

local function applyBatteryBalanceCurrent(consumerCtx, donorCtx, balanceCurrentA, dtS)
    if consumerCtx == nil or donorCtx == nil then
        return consumerCtx, donorCtx
    end

    -- On long steps stop at equal SOC. Independent clipping at 0/100% would
    -- let the receiving battery store more than the donor actually supplied.
    local equalizingAh = (donorCtx.soc - consumerCtx.soc) / (1 / consumerCtx.capacityAh + 1 / donorCtx.capacityAh)
    local dAhBalance = math.clamp(balanceCurrentA * dtS / 3600, math.min(0, equalizingAh), math.max(0, equalizingAh))
    balanceCurrentA = dAhBalance * 3600 / dtS

    if not consumerCtx.freezeCharge then
        consumerCtx.chargeAh = math.clamp(
            (consumerCtx.chargeAh or 0) + dAhBalance,
            0,
            math.max(consumerCtx.capacityAh or 0.01, 0.01)
        )
    end

    if not donorCtx.freezeCharge then
        donorCtx.chargeAh = math.clamp(
            (donorCtx.chargeAh or 0) - dAhBalance,
            0,
            math.max(donorCtx.capacityAh or 0.01, 0.01)
        )
    end

    consumerCtx.soc = math.clamp(
        consumerCtx.chargeAh / math.max(consumerCtx.capacityAh or 0.01, 0.01),
        0,
        1
    )

    donorCtx.soc = math.clamp(
        donorCtx.chargeAh / math.max(donorCtx.capacityAh or 0.01, 0.01),
        0,
        1
    )

    consumerCtx.ocvV = getBatteryOpenCircuitVoltage(consumerCtx.soc)
    donorCtx.ocvV = getBatteryOpenCircuitVoltage(donorCtx.soc)

    consumerCtx.balanceCurrentA = balanceCurrentA
    donorCtx.balanceCurrentA = balanceCurrentA

    consumerCtx.balanceDeltaAh = dAhBalance
    donorCtx.balanceDeltaAh = -dAhBalance

    return consumerCtx, donorCtx
end

local function resetExternalPowerDebug(spec)
    local dbg = ensureBatteryDebugData(spec)
    dbg.isValidConnection = false
    dbg.distance = 0
    dbg.externalConnected = 0
    dbg.externalRole = "-"
    dbg.externalPartnerName = "-"
    dbg.externalCompositeSoc = 0
    dbg.externalCompositeCapacityAh = 0
    dbg.externalCompositeChargeAh = 0
    dbg.externalCompositeRintOhm = 0
    dbg.externalBalanceCurrentA = 0
    dbg.externalCommonNetA = 0
    dbg.externalCommonDeltaAh = 0
    dbg.externalLocalDeltaAh = 0
    dbg.externalAltBeforeA = 0
    dbg.externalAltAfterA = 0
end

local function normalizeExternalPowerConnection(connection)
    if connection == nil then
        return nil
    end

    if type(connection) == "table" and connection.object ~= nil then
        return connection.object
    end

    return connection
end

local function isMobileChargerConnection(connection, sourceObject)
    if type(connection) ~= "table" or connection.kind ~= "mobileCharger" then
        return false
    end

    return sourceObject == nil or connection.object == sourceObject
end

local function isValidConnectionObject(object)
    return object ~= nil
        and object.isDeleted ~= true
        and (object.rootNode == nil or entityExists(object.rootNode))
end

local function getJumperAnchor(vehicle)
    if vehicle.rootNode ~= nil then return vehicle.rootNode end
    local component = vehicle.components ~= nil and vehicle.components[1] or nil
    return component ~= nil and component.node or nil
end

local function getJumperPairDistance(vehicleA, vehicleB)
    local nodeA, nodeB = getJumperAnchor(vehicleA), getJumperAnchor(vehicleB)
    if nodeA == nil or nodeB == nil or not entityExists(nodeA) or not entityExists(nodeB) then return nil end

    local ax, ay, az = getWorldTranslation(nodeA)
    local bx, by, bz = getWorldTranslation(nodeB)
    return MathUtil.vector3Length(bx - ax, by - ay, bz - az)
end

local function getJumperMaxDistance()
    local config = ADS_Config and ADS_Config.HAND_TOOLS
    return config and config.JUMPER_CABLES_MAX_CONNECTION_DISTANCE or 12.0
end

M.isMobileChargerConnection = isMobileChargerConnection

-- A stopped donor can supply the starter even though the pair still incurs
-- calendar losses. Check the source itself, never the shared bus voltage.
function M.hasExternalStartPower(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local connection = spec and spec.externalPowerConnection
    if connection == nil or M.areBatteryTerminalsDisconnected(vehicle) then return false end
    local other = normalizeExternalPowerConnection(connection)
    if not isValidConnectionObject(other) or other == vehicle then return false end
    local c = ADS_Config.ELECTRICAL
    if isMobileChargerConnection(connection) then
        local _, _, crankLimitA = getChargerCurrentLimits(other)
        return getChargerSourceVoltage() > 0 and crankLimitA > 0 and getChargerAvailableAh(other) > 0
    end
    local donor = other.spec_AdvancedDamageSystem
    if donor == nil or isExcluded(other) or M.areBatteryTerminalsDisconnected(other) then return false end
    if (donor.batterySoc or 0) >= c.DEAD_CHARGE_THRESHOLD and ADS_Consumables.isConsumableInstalled(other, "battery") then
        return true
    end
    return other.getIsMotorStarted ~= nil and other:getIsMotorStarted()
        and M.getNominalAlternatorCurrent(other) > 0 and getEffectiveAlternatorOutputScale(other) > 0
end

-- A battery can still power accessories when it struggles with starter
-- pulses. Apply this curve to each battery before combining jumper sources.
local function crankSupport(soc)
    local curve = ADS_Config.ELECTRICAL.CRANK_SUPPORT
    if soc >= curve[#curve][1] then return curve[#curve][2] end
    for i = 2, #curve do
        local b = curve[i]
        if soc <= b[1] then
            local a = curve[i - 1]
            return a[2] + (b[2] - a[2]) * (soc - a[1]) / (b[1] - a[1])
        end
    end
    return 0
end

local function crankBattery(spec, sizeScale, resistance)
    local C = ADS_Config.ELECTRICAL
    local battery = spec.consumables and spec.consumables.battery
    local soc = spec.batterySoc or 0
    if soc < C.DEAD_CHARGE_THRESHOLD or battery == nil or battery.installed == false then
        return 0, 0
    end
    local voltage = spec.batteryOpenCircuitVoltageV
    if resistance == nil then
        voltage = getBatteryOpenCircuitVoltage(soc)
        local _, tempFactor = getBatteryTempFactors(getBatteryTemperatureC(spec) or C.AMBIENT_DEFAULT_C)
        local tier = getBatteryTierConfig(spec)
        resistance = C.RINT_REF_OHM / sizeScale * tempFactor
            * M.getBatteryResistanceFactor(battery.health or 1) * (tier.INTERNAL_RESISTANCE_MULTIPLIER or 1)
    end
    return voltage, crankSupport(soc) / math.max(resistance, 0.0001)
end

local function instantaneousPreheatCurrent(spec)
    local cycle = spec.glowPlugCycle
    if cycle == nil or cycle.currentA == nil then return 0 end
    local now = getMissionTimeMs()
    if now < cycle.startedAt or (cycle.stoppedAt ~= nil and now >= cycle.stoppedAt) then return 0 end
    local elapsed = now - cycle.startedAt
    if elapsed < cycle.durationMs then return cycle.currentA end
    if not cycle.intake or now >= cycle.readyUntil then return 0 end
    local cfg = ADS_Config.COMPONENTS.INTAKE_HEATER
    local phase = (elapsed - cycle.durationMs) % cfg.MAINTAIN_INTERVAL_MS
    return phase >= cfg.MAINTAIN_INTERVAL_MS - cfg.MAINTAIN_ON_MS and cycle.currentA or 0
end

local function nonStarterLoad(spec)
    -- Cranking needs current demand on either side of the leads. Preheat's
    -- interval average accounts for past consumption, including after cutoff.
    local parts = spec.loadComponentsA
    local native = spec.iLoads or 0
    if parts ~= nil then
        native = native - (parts.starter or 0) - (parts.external or 0) - (parts.glowPlug or 0)
    end
    return math.max(native, 0) + (spec.externalLoadA or 0) + instantaneousPreheatCurrent(spec)
end

local function standaloneCrankVoltage(voltage, conductance, demand, circuitDropV)
    if conductance <= 0 then return 0 end
    return math.max(voltage - demand / conductance - circuitDropV, 0)
end

-- Take one reading per audition. Retain battery condition, temperature and
-- starter size, but exclude other loads and jump leads for comparable takes.
function M.getStarterPreviewVoltages(vehicle, soc)
    local spec = vehicle.spec_AdvancedDamageSystem
    local scale = getBatterySizeScale(spec)
    local amps = getNominalCrankCurrentA(vehicle, spec, scale)
    local source, conductance = crankBattery({
        batterySoc = soc, batteryTempC = getBatteryTemperatureC(spec), consumables = spec.consumables
    }, scale)
    local drop = amps * ADS_Config.ELECTRICAL.CONSUMERS.STARTER.circuitOhm / scale
    return source, standaloneCrankVoltage(source, conductance, amps, drop)
end

-- The final connection is downstream of all sources, including jump
-- leads. Keep this loss separate from battery resistance and energy use.
local function starterCircuitOhm(vehicle, spec, scale)
    local ohms = ADS_Config.ELECTRICAL.CONSUMERS.STARTER.circuitOhm
    local fault = spec.activeBreakdowns and spec.activeBreakdowns.ENGINE_WIRING_HARNESS_FAILURE
    if fault then
        local features = spec.vehicleProfile and spec.vehicleProfile.featureValues
        local fuel = features and features["engine.fuelType"]
        if not fuel or fuel == "unknown" then fuel = ADS_VehicleProfile.getEngineFuelType(vehicle) end
        if fuel == "diesel" then
            local damage = math.clamp(fault.breakdownProgress or 0, 0, 1)
            ohms = ohms + ADS_Config.COMPONENTS.HARD_START.INJECTION_CONTROL.HARNESS_OHM * damage * damage
        end
    end
    return ohms / scale
end

-- Solve at the receiver's posts. Only the current still required from
-- the local battery causes its internal drop. The starter cable carries
-- the full nominal draw regardless of which source supplies it.
local function crankVoltage(vehicle, spec, sizeScale, crankA, circuitDropV, resistance)
    if M.areBatteryTerminalsDisconnected(vehicle) then return 0 end
    local voltage, conductance = crankBattery(spec, sizeScale, resistance)
    local demand = crankA + nonStarterLoad(spec)
    local connection = spec.externalPowerConnection
    local other = normalizeExternalPowerConnection(connection)
    if other ~= nil and other ~= vehicle and isValidConnectionObject(other) then
        if isMobileChargerConnection(connection) then
            local _, _, limit = getChargerCurrentLimits(other)
            local availableAh = getChargerAvailableAh(other)
            if availableAh > 0 and getChargerSourceVoltage() > 0 then
                -- A nearly exhausted MC-60 must sustain its share until
                -- the engine catches, even on a direct native start.
                if availableAh < math.huge and ADS_VehiclePerformance.getNativeCrankMs then
                    local duration = vehicle.spec_motorized and vehicle.spec_motorized.motorStartDuration
                    local ms = ADS_VehiclePerformance.getNativeCrankMs(duration)
                    if spec.starterReleaseMs then ms = spec.starterReleaseMs - getMissionTimeMs() end
                    limit = math.min(limit, availableAh * 3600000 / math.max(ms, 1))
                end
                if limit >= demand then
                    return math.max(math.max(voltage, getChargerSourceVoltage()) - circuitDropV, 0)
                end
                demand = demand - limit
            end
        elseif other.spec_AdvancedDamageSystem and not isExcluded(other) and not M.areBatteryTerminalsDisconnected(other) then
            local donor = other.spec_AdvancedDamageSystem
            local donorV, donorG = crankBattery(donor, getBatterySizeScale(donor))
            local cable = ADS_Config.ELECTRICAL.JUMPER_CABLE_RESISTANCE_OHM
            local running = other.getIsMotorStarted and other:getIsMotorStarted()
            local surplus = (running and donor.iAltRaw or 0) - nonStarterLoad(donor)
            if donor.isCranking and starterLoadShare(donor) > 0 then
                surplus = surplus - getNominalCrankCurrentA(other, donor)
            end
            -- The donor supplies its own loads first. Current through the
            -- leads is limited by both the cable and the donor's resistance.
            -- Refer donor current and conductance to the receiver through
            -- the leads. An empty donor can still supply alternator current
            -- or draw power for its loads, but adds no battery conductance.
            local divisor = 1 + cable * donorG
            local totalG = conductance + donorG / divisor
            local netA = voltage * conductance + (donorV * donorG + surplus) / divisor - demand
            if totalG == 0 and netA < 0 then return 0 end
            local sharedV = totalG > 0 and netA / totalG or math.huge
            if running then
                -- Apply the regulator ceiling at the donor's posts under load.
                local maxV = ADS_Config.ELECTRICAL.BATTERY_CHARGE_TARGET_MAX_V
                sharedV = math.min(sharedV, (maxV + cable * (voltage * conductance - demand))
                    / (1 + cable * conductance))
            end
            if totalG == 0 and not running then return 0 end
            return math.max(sharedV - circuitDropV, 0)
        end
    end
    return standaloneCrankVoltage(voltage, conductance, demand, circuitDropV)
end

-- Estimate mean shaft speed from voltage left after the starter's internal
-- losses. Transient compression pulses and sample tuning stay client-only.
function M.getCrankRpm(loadedV)
    local cfg = ADS_Config.ELECTRICAL.CRANK_SPEED
    return cfg.RATED_RPM * math.clamp((loadedV - cfg.LOSS_V) / (cfg.RATED_V - cfg.LOSS_V), 0, 1)
end

-- Read live connections even before the first solve and after a cable
-- disconnect. Do not rely on a smoothed bus or a previous attempt's roll.
-- Optional control branch shares the posts, not the starter cable.
-- Its base load is already included in nonStarterLoad.
function M.getCrankSupply(vehicle, consumerId)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec or spec.batterySoc == nil or isExcluded(vehicle)
        or not ADS_Consumables.isConsumableApplicable(vehicle, "battery") then return nil end
    local scale = getBatterySizeScale(spec)
    local amps = getNominalCrankCurrentA(vehicle, spec, scale)
    local posts = crankVoltage(vehicle, spec, scale, amps, 0)
    local loaded = math.max(posts - amps * starterCircuitOhm(vehicle, spec, scale), 0)
    local nominal = ADS_Config.ELECTRICAL.BATTERY_CRANK_CURRENT_A * scale
    if not consumerId then return loaded, amps, nominal end
    local branch = spec.electricalConsumers and spec.electricalConsumers[consumerId]
    return loaded, amps, nominal, math.max(0, posts - (branch and branch.circuitDropV or 0))
end

function M.hasSufficientCrankPower(vehicle, requiredRpm)
    local loaded, amps = M.getCrankSupply(vehicle)
    if not loaded then return true end
    local limits = ADS_Config.ELECTRICAL.CONSUMERS.STARTER
    if amps <= 0 then return false end
    return loaded > limits.failV and (not requiredRpm or M.getCrankRpm(loaded) >= requiredRpm)
end

-- ==========================================================
--                    CONSUMER REGISTRY
-- ==========================================================

-- ==========================================================
--                    ENGINE START GATE
-- ==========================================================

local MOTOR_STATE_STARTING = 3
local MOTOR_STATE_ON = 4

-- Remembers when the engine reached the running state, for the start gate.
local function updateEngineStartClock(vehicle, spec)
    local motorState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil
    if motorState == MOTOR_STATE_ON then
        spec.engineRunningSinceMs = spec.engineRunningSinceMs or getMissionTimeMs()
    else
        spec.engineRunningSinceMs = nil
    end
end

-- True while the starter cranks and for ELECTRICAL.START_GATE_MS after the
-- engine started. The bus is still recovering from the crank drop then and
-- the alternator is only coming up to speed, so consumer undervoltage states
-- must not react to it.
function M.isInStartGate(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end
    if spec.isCranking == true then
        return true
    end
    local motorState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil
    if motorState == MOTOR_STATE_STARTING then
        return true
    end
    local runningSinceMs = tonumber(spec.engineRunningSinceMs)
    if motorState ~= MOTOR_STATE_ON or runningSinceMs == nil then
        return false
    end
    local gateMs = sanitizeNumber((ADS_Config.ELECTRICAL or {}).START_GATE_MS, 5000, 0, 600000)
    return getMissionTimeMs() - runningSinceMs < gateMs
end

-- Refreshes the per-consumer supply after the bus voltage has been solved.
-- Each consumer sees the smoothed bus voltage minus the drop on its own
-- circuit; the circuit resistance is given for the reference vehicle and
-- falls with battery size, like the consumer currents grow with it.
local function updateConsumerSupply(vehicle, spec, unservedA, servedRatio, stepSizeScale, sourceChanged)
    if spec == nil then
        return
    end

    local C = ADS_Config.ELECTRICAL or {}
    local consumersConfig = C.CONSUMERS or {}
    local components = spec.loadComponentsA or {}
    local sizeScale = stepSizeScale or getBatterySizeScale(spec)
    local busV = sanitizeNumber(spec.systemVoltageV, 0, 0, 30)
    local ratio = math.clamp(tonumber(servedRatio) or 1, 0, 1)

    updateEngineStartClock(vehicle, spec)

    spec.busUnservedA = sanitizeNumber(unservedA, 0, 0, 10000)
    spec.busServedRatio = ratio
    -- Settle heat against this interval's supply, including short solves
    -- before a charger disconnect or a shared solve on the donor's tick.
    if spec.glowPlugActive and not spec.glowPlugReady and not sourceChanged and vehicle.isServer
        and ADS_GlowPlugs ~= nil then
        ADS_GlowPlugs.sampleSupply(spec, getMissionTimeMs())
    end
    local loads = spec.externalElectricalLoads
    if loads then
        -- A source transition refreshes the starter immediately but cannot
        -- promise the source will carry every device at full current.
        if sourceChanged then
            loads.servedRatio = nil
        else
            loads.revision = loads.revision + 1
            loads.servedRatio = busV > 0 and components.external > 0 and ratio or 0
        end
    end
    spec.electricalConsumers = spec.electricalConsumers or {}

    for consumerId, consumerConfig in pairs(consumersConfig) do
        local state = spec.electricalConsumers[consumerId] or {}
        local demandA = consumerConfig.load ~= nil
            and sanitizeNumber(components[consumerConfig.load], 0, 0, 10000)
            or 0
        local servedA = demandA * ratio
        local circuitOhm = sanitizeNumber(consumerConfig.circuitOhm, 0, 0, 10) / sizeScale

        state.demandA = demandA
        state.servedA = servedA
        state.circuitDropV = servedA * circuitOhm
        state.voltageV = math.max(busV - state.circuitDropV, 0)
        state.isProspective = false

        -- The starter is judged on the voltage it gets while cranking: source
        -- EMF minus crank current over the source and its own circuit. The
        -- start attempt reads its effects before the starter engages, and the
        -- smoothed bus lags behind the crank drop for a moment, so the same
        -- prospective value is kept while cranking too.
        if consumerConfig.prospective == "crank" then
            local crankA = getNominalCrankCurrentA(vehicle, spec, stepSizeScale)
            state.circuitDropV = crankA * starterCircuitOhm(vehicle, spec, sizeScale)
            state.voltageV = crankVoltage(vehicle, spec, sizeScale, crankA, state.circuitDropV, spec.crankSourceRintOhm)
            state.isProspective = true
        end
        spec.electricalConsumers[consumerId] = state
    end
    M.syncEquipmentPower(vehicle)
end

-- Voltage at the consumer terminals, or nil when the consumer is unknown or
-- the electrical model has not run yet.
function M.getConsumerVoltage(vehicle, consumerId)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local consumers = spec ~= nil and spec.electricalConsumers or nil
    local state = consumers ~= nil and consumers[consumerId] or nil
    return state ~= nil and state.voltageV or nil
end

-- Full supply state of a consumer: demandA, servedA, circuitDropV, voltageV.
function M.getConsumerState(vehicle, consumerId)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local consumers = spec ~= nil and spec.electricalConsumers or nil
    return consumers ~= nil and consumers[consumerId] or nil
end

local function commitBatteryContext(vehicle, ctx, dt, deferConsumers)
    if vehicle == nil or ctx == nil or ctx.spec == nil then
        return
    end

    local spec = ctx.spec
    local dbg = ensureBatteryDebugData(spec)

    -- The thermal step ran after the current balance. Publish available Ah
    -- at the end of the interval, including on slower parked updates.
    local capF = getBatteryTempFactors(getBatteryTemperatureC(spec))
    local availableAh = math.max(ctx.capacityAh * capF, 0.01)
    spec.batterySoc = sanitizeNumber(ctx.soc, 0, 0, 1)
    spec.batteryChargeAh = spec.batterySoc * availableAh
    spec.iAltAvail = sanitizeNumber(ctx.iAltAvail, 0, 0, 10000)
    spec.iAltRaw = sanitizeNumber(ctx.iAltRaw, spec.iAltAvail, 0, 10000)
    spec.iLoads = sanitizeNumber(ctx.iLoads, 0, 0, 10000)
    -- The standalone solve already bounded this value at the final SOC.
    spec.batteryOpenCircuitVoltageV = ctx.standalone and ctx.ocvV
        or sanitizeNumber(ctx.ocvV, getBatteryOpenCircuitVoltage(spec.batterySoc), 0, 30)
    spec.rawBatteryTerminalVoltageV = sanitizeNumber(ctx.rawBatteryTerminalVoltageV, spec.batteryOpenCircuitVoltageV, 0, 30)
    spec.rawSystemVoltageV = sanitizeNumber(ctx.rawSystemVoltageV, spec.rawBatteryTerminalVoltageV, 0, 30)

    local C = ADS_Config.ELECTRICAL or {}
    local safeDt = sanitizeNumber(dt, 0, 0)
    local batteryVAlpha = math.min(safeDt / ((C.BATTERY_VOLTAGE_TAU_MS or 300) + safeDt), 1)
    local systemVAlpha = math.min(safeDt / ((C.SYSTEM_VOLTAGE_TAU_MS or 250) + safeDt), 1)

    local currentBatteryTerminalV = sanitizeNumber(spec.batteryTerminalVoltageV, spec.rawBatteryTerminalVoltageV, 0, 30)
    spec.batteryTerminalVoltageV = sanitizeNumber(
        currentBatteryTerminalV + batteryVAlpha * (spec.rawBatteryTerminalVoltageV - currentBatteryTerminalV),
        spec.rawBatteryTerminalVoltageV,
        0,
        30
    )

    local currentSystemV = sanitizeNumber(spec.systemVoltageV, spec.rawSystemVoltageV, 0, 30)
    spec.systemVoltageV = sanitizeNumber(
        currentSystemV + systemVAlpha * (spec.rawSystemVoltageV - currentSystemV),
        spec.rawSystemVoltageV,
        0,
        30
    )

    -- An exhausted battery retains open-circuit voltage but cannot energize
    -- the bus. Keep the meter reading separate from the replicated supply.
    if spec.batterySoc < C.DEAD_CHARGE_THRESHOLD and spec.iAltRaw <= 0 and not ctx.externalSupply then
        spec.rawSystemVoltageV, spec.systemVoltageV = 0, 0
        ctx.crankOcvV = 0
        ctx.busServedRatio, ctx.busUnservedA = 0, spec.iLoads
    end

    dbg.soc = spec.batterySoc or 0
    dbg.chargeAh = spec.batteryChargeAh or 0
    dbg.capacityNominalAh = ctx.nominalCapacityAh or spec.batteryCapacityAh or 0
    dbg.capacityFactor = capF
    dbg.capacityUsableAh = math.max(ctx.usableCapacityAh * capF, 0.01)
    dbg.capacityEffectiveAh = availableAh
    dbg.batteryHealth = ctx.batteryHealth or spec.consumables.battery.health or 0
    dbg.batteryTier = ctx.batteryTier
    dbg.tierCapMult = ctx.tierCapMult
    dbg.tierRintMult = ctx.tierRintMult
    dbg.iNetRaw = ctx.iNetA or ((ctx.iAltAvail or 0) - (ctx.iLoads or 0))
    dbg.iNet = dbg.iNetRaw
    dbg.localBatteryCurrentA = ctx.localBatteryCurrentA or dbg.iNet
    dbg.externalCurrentA = ctx.externalCurrentA or 0
    dbg.localBatteryResistanceOhm = ctx.rIntOhm
    dbg.dAh = ctx.dAhTotal or (dbg.iNet * ((ctx.dtS or 0) / 3600))
    dbg.ocvV = spec.batteryOpenCircuitVoltageV or 0
    dbg.batteryTerminalV = spec.rawBatteryTerminalVoltageV or 0
    dbg.rawBatteryTerminalVoltageV = spec.rawBatteryTerminalVoltageV or 0
    dbg.batteryTerminalVoltageV = spec.batteryTerminalVoltageV or 0
    dbg.systemVoltageV = spec.rawSystemVoltageV or 0
    dbg.rawSystemVoltageV = spec.rawSystemVoltageV or 0
    dbg.systemVoltageVSmoothed = spec.systemVoltageV or 0

    if ctx.termLoadDropV ~= nil then dbg.termLoadDropV = ctx.termLoadDropV end
    if ctx.termChargeRiseV ~= nil then dbg.termChargeRiseV = ctx.termChargeRiseV end
    if ctx.termDischargeA ~= nil then dbg.termDischargeA = ctx.termDischargeA end
    if ctx.termChargeA ~= nil then dbg.termChargeA = ctx.termChargeA end
    if ctx.regulatedVoltageV ~= nil then dbg.regulatedVoltageV = ctx.regulatedVoltageV end
    if ctx.altDeficitA ~= nil then dbg.altDeficitA = ctx.altDeficitA end
    if ctx.altSagV ~= nil then dbg.altSagV = ctx.altSagV end
    if ctx.altRegulationHealth ~= nil then dbg.altRegulationHealth = ctx.altRegulationHealth end
    if ctx.altHealthDeficitMult ~= nil then dbg.altHealthDeficitMult = ctx.altHealthDeficitMult end
    if ctx.altChargeHeadroomV ~= nil then dbg.altChargeHeadroomV = ctx.altChargeHeadroomV end
    dbg.batterySupportK = ctx.batterySupportK or 1
    dbg.busUnservedA = ctx.busUnservedA or 0
    dbg.busServedRatio = ctx.busServedRatio or 1

    -- Source the starter would crank from (prospective STARTER voltage).
    spec.crankSourceOcvV = sanitizeNumber(ctx.crankOcvV or ctx.ocvV, spec.batteryOpenCircuitVoltageV, 0, 30)
    spec.crankSourceRintOhm = sanitizeNumber(ctx.crankRintOhm or ctx.rIntOhm, 0.01, 0, 10)

    if not deferConsumers then
        updateConsumerSupply(vehicle, spec, ctx.busUnservedA, ctx.busServedRatio, ctx.stepSizeScale)
    end
end

local function solveExternalPowerConnection(consumerCtx, donorCtx, dtS)
    if consumerCtx == nil or donorCtx == nil then
        return consumerCtx, donorCtx, nil
    end

    local donorAltBeforeA = donorCtx.iAltAvail or 0
    local consumerAltBeforeA = consumerCtx.iAltAvail or 0
    local compositeCtx = buildCompositeBatteryContext(consumerCtx, donorCtx)
    if compositeCtx == nil then
        return consumerCtx, donorCtx, nil
    end

    local externalBatteryState = {
        soc = compositeCtx.soc,
        tempC = compositeCtx.tempC,
        health = compositeCtx.health
    }

    if donorCtx.isMotorStarted then
        -- A stopped partner has no alternator of its own. Supply its
        -- add-ons before limiting surplus current by charge acceptance.
        local partner = consumerCtx.spec.loadComponentsA
        local load = donorCtx.iLoads + (partner.starter or 0)
        if not consumerCtx.isMotorStarted then load = load + (partner.external or 0) end
        local avail, raw = calculateAlternatorOutput(donorCtx.vehicle, donorCtx.isMotorStarted, load, externalBatteryState)
        donorCtx.iAltAvail = avail or 0
        donorCtx.iAltRaw = raw or donorCtx.iAltAvail
    end

    if consumerCtx.isMotorStarted then
        local load = consumerCtx.iLoads + (donorCtx.spec.loadComponentsA.starter or 0)
        local avail, raw = calculateAlternatorOutput(consumerCtx.vehicle, consumerCtx.isMotorStarted, load, externalBatteryState)
        consumerCtx.iAltAvail = avail or 0
        consumerCtx.iAltRaw = raw or consumerCtx.iAltAvail
    end

    local totalLoadsA = math.max((consumerCtx.iLoads or 0) + (donorCtx.iLoads or 0), 0)
    local totalAltA = math.max((consumerCtx.iAltAvail or 0) + (donorCtx.iAltAvail or 0), 0)
    local networkMotorStarted = consumerCtx.isMotorStarted or donorCtx.isMotorStarted
    -- The joined batteries cover a running deficit only while they still hold
    -- charge; the rest of the deficit stays unserved.
    local threshold = ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD
    local hasCharge = consumerCtx.soc >= threshold or donorCtx.soc >= threshold
    local networkSupportK = networkMotorStarted and getBatterySupportK(compositeCtx.soc) or (hasCharge and 1 or 0)
    local networkDeficitA = math.max(totalLoadsA - totalAltA, 0)
    if networkDeficitA > 0 then
        networkSupportK = math.min(networkSupportK, compositeCtx.chargeAh * 3600 / (dtS * networkDeficitA))
    end
    local networkCoverA = networkDeficitA * networkSupportK
    local commonNetA = networkDeficitA > 0 and -networkCoverA or (totalAltA - totalLoadsA)
    local dAhCommon = math.min(commonNetA * dtS / 3600, compositeCtx.capacityAh - compositeCtx.chargeAh)
    commonNetA = dAhCommon * 3600 / dtS

    local totalConductance = math.max(
        (compositeCtx.conductanceConsumer or 0) + (compositeCtx.conductanceDonor or 0),
        0.0001
    )
    local consumerShare = (compositeCtx.conductanceConsumer or 0) / totalConductance
    -- If one battery is empty or full, its partner covers the remainder.
    local dAhConsumerCommon = math.clamp(dAhCommon * consumerShare,
        math.max(-consumerCtx.chargeAh, dAhCommon - (donorCtx.capacityAh - donorCtx.chargeAh)),
        math.min(consumerCtx.capacityAh - consumerCtx.chargeAh, dAhCommon + donorCtx.chargeAh))
    local dAhDonorCommon = dAhCommon - dAhConsumerCommon

    if not consumerCtx.freezeCharge then
        consumerCtx.chargeAh = math.clamp(
            (consumerCtx.chargeAh or 0) + dAhConsumerCommon,
            0,
            math.max(consumerCtx.capacityAh or 0.01, 0.01)
        )
    end
    if not donorCtx.freezeCharge then
        donorCtx.chargeAh = math.clamp(
            (donorCtx.chargeAh or 0) + dAhDonorCommon,
            0,
            math.max(donorCtx.capacityAh or 0.01, 0.01)
        )
    end

    consumerCtx.soc = math.clamp(consumerCtx.chargeAh / math.max(consumerCtx.capacityAh or 0.01, 0.01), 0, 1)
    donorCtx.soc = math.clamp(donorCtx.chargeAh / math.max(donorCtx.capacityAh or 0.01, 0.01), 0, 1)
    consumerCtx.ocvV = getBatteryOpenCircuitVoltage(consumerCtx.soc)
    donorCtx.ocvV = getBatteryOpenCircuitVoltage(donorCtx.soc)

    compositeCtx = buildCompositeBatteryContext(consumerCtx, donorCtx)
    local balanceCurrentA = calculateBatteryBalanceCurrent(consumerCtx, donorCtx, compositeCtx)
    consumerCtx, donorCtx = applyBatteryBalanceCurrent(consumerCtx, donorCtx, balanceCurrentA, dtS)
    balanceCurrentA = consumerCtx.balanceCurrentA

    local dAhConsumerTotal = dAhConsumerCommon + (consumerCtx.balanceDeltaAh or 0)
    local dAhDonorTotal = dAhDonorCommon + (donorCtx.balanceDeltaAh or 0)

    local consumerBatteryA = math.abs(dAhConsumerTotal * 3600 / math.max(dtS, 0.0001))
    local donorBatteryA = math.abs(dAhDonorTotal * 3600 / math.max(dtS, 0.0001))

    M.updateBatteryTemperatureC(
        consumerCtx.vehicle,
        dtS,
        consumerCtx.environmentTemp,
        sanitizeNumber(consumerCtx.spec.rawEngineTemperature or consumerCtx.spec.engineTemperature, consumerCtx.environmentTemp, -80, 160),
        consumerBatteryA,
        consumerCtx.rintF
    )
    M.updateBatteryTemperatureC(
        donorCtx.vehicle,
        dtS,
        donorCtx.environmentTemp,
        sanitizeNumber(donorCtx.spec.rawEngineTemperature or donorCtx.spec.engineTemperature, donorCtx.environmentTemp, -80, 160),
        donorBatteryA,
        donorCtx.rintF
    )

    local finalCompositeCtx = buildCompositeBatteryContext(consumerCtx, donorCtx)
    local networkIsCranking =
        consumerCtx.spec.loadComponentsA.starter > 0 or donorCtx.spec.loadComponentsA.starter > 0

    local batteryTerminalV, loadDropV, chargeRiseV, iDischargeA, iChargeA =
        getBatteryTerminalVoltage(
            finalCompositeCtx.ocvV,
            totalAltA,
            networkDeficitA > 0 and (totalAltA + networkCoverA) or totalLoadsA,
            networkIsCranking,
            finalCompositeCtx.rIntOhm
        )

    local networkAlternatorOutputScale = math.max(
        consumerCtx.iAltAvail > 0 and getEffectiveAlternatorOutputScale(consumerCtx.vehicle) or 0,
        donorCtx.iAltAvail > 0 and getEffectiveAlternatorOutputScale(donorCtx.vehicle) or 0
    )

    local rawSystemV, regulatedV, deficitA, sagV, regulationHealth, healthDeficitMult, chargeHeadroomV, unservedA, servedRatio =
        getSystemVoltage(networkMotorStarted, batteryTerminalV, totalAltA, totalLoadsA, networkAlternatorOutputScale, false, networkSupportK)

    local networkPowered = totalAltA > 0 or consumerCtx.soc >= ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD
        or donorCtx.soc >= ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD
    consumerCtx.externalSupply, donorCtx.externalSupply = networkPowered, networkPowered
    consumerCtx.rawBatteryTerminalVoltageV = batteryTerminalV
    consumerCtx.rawSystemVoltageV = rawSystemV
    donorCtx.rawBatteryTerminalVoltageV = batteryTerminalV
    donorCtx.rawSystemVoltageV = rawSystemV

    consumerCtx.termLoadDropV = loadDropV
    consumerCtx.termChargeRiseV = chargeRiseV
    consumerCtx.termDischargeA = iDischargeA
    consumerCtx.termChargeA = iChargeA
    consumerCtx.regulatedVoltageV = regulatedV
    consumerCtx.altDeficitA = deficitA
    consumerCtx.altSagV = sagV
    consumerCtx.altRegulationHealth = regulationHealth
    consumerCtx.altHealthDeficitMult = healthDeficitMult
    consumerCtx.altChargeHeadroomV = chargeHeadroomV

    donorCtx.termLoadDropV = loadDropV
    donorCtx.termChargeRiseV = chargeRiseV
    donorCtx.termDischargeA = iDischargeA
    donorCtx.termChargeA = iChargeA
    donorCtx.regulatedVoltageV = regulatedV
    donorCtx.altDeficitA = deficitA
    donorCtx.altSagV = sagV
    donorCtx.altRegulationHealth = regulationHealth
    donorCtx.altHealthDeficitMult = healthDeficitMult
    donorCtx.altChargeHeadroomV = chargeHeadroomV

    consumerCtx.iNetA = commonNetA
    donorCtx.iNetA = commonNetA
    consumerCtx.localBatteryCurrentA = dAhConsumerTotal * 3600 / dtS
    donorCtx.localBatteryCurrentA = dAhDonorTotal * 3600 / dtS
    consumerCtx.externalCurrentA = consumerCtx.localBatteryCurrentA
        + consumerCtx.iLoads * (servedRatio or 1) - consumerCtx.iAltAvail
    donorCtx.externalCurrentA = -consumerCtx.externalCurrentA
    consumerCtx.batterySupportK = networkSupportK
    donorCtx.batterySupportK = networkSupportK
    consumerCtx.busUnservedA = unservedA
    donorCtx.busUnservedA = unservedA
    consumerCtx.busServedRatio = servedRatio
    donorCtx.busServedRatio = servedRatio
    -- Pitch uses the shared resting voltage. crankVoltage combines the
    -- individual resistances once, with the leads on the remote side.
    consumerCtx.crankOcvV = finalCompositeCtx.ocvV
    donorCtx.crankOcvV = finalCompositeCtx.ocvV
    consumerCtx.dAhTotal = consumerCtx.freezeCharge and 0 or dAhConsumerTotal
    donorCtx.dAhTotal = donorCtx.freezeCharge and 0 or dAhDonorTotal

    consumerCtx.externalPowerDebug = {
        connected = true,
        role = "consumer",
        partnerName = donorCtx.vehicle.getFullName ~= nil and donorCtx.vehicle:getFullName() or tostring(donorCtx.vehicle),
        compositeSoc = finalCompositeCtx.soc,
        compositeCapacityAh = finalCompositeCtx.capacityAh,
        compositeChargeAh = finalCompositeCtx.chargeAh,
        compositeRintOhm = finalCompositeCtx.rIntOhm,
        balanceCurrentA = balanceCurrentA,
        commonNetA = commonNetA,
        commonDeltaAh = dAhCommon,
        localDeltaAh = dAhConsumerTotal,
        altBeforeA = consumerAltBeforeA,
        altAfterA = consumerCtx.iAltAvail or 0
    }

    donorCtx.externalPowerDebug = {
        connected = true,
        role = "donor",
        partnerName = consumerCtx.vehicle.getFullName ~= nil and consumerCtx.vehicle:getFullName() or tostring(consumerCtx.vehicle),
        compositeSoc = finalCompositeCtx.soc,
        compositeCapacityAh = finalCompositeCtx.capacityAh,
        compositeChargeAh = finalCompositeCtx.chargeAh,
        compositeRintOhm = finalCompositeCtx.rIntOhm,
        balanceCurrentA = balanceCurrentA,
        commonNetA = commonNetA,
        commonDeltaAh = dAhCommon,
        localDeltaAh = dAhDonorTotal,
        altBeforeA = donorAltBeforeA,
        altAfterA = donorCtx.iAltAvail or 0
    }

    return consumerCtx, donorCtx, finalCompositeCtx
end

-- ==========================================================
--                       BATTERY STATE
-- ==========================================================

function M.rescaleBatteryChargeFromSoc(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local tempC = tonumber(getBatteryTemperatureC(spec)) or 25
    local capF = getBatteryTempFactors(tempC)
    local nominalCapacityAh = math.max(tonumber(getBatteryNominalCapacityAh(spec)) or 0, 1)
    local batteryHealth = math.max(tonumber(spec.consumables.battery.health) or 0, 0.0001)
    local effectiveCapacityAh = getBatteryCapacityAtTemperature(spec, nominalCapacityAh, capF, batteryHealth)
    local soc = math.clamp(tonumber(spec.batterySoc) or 1.0, 0, 1)

    spec.batteryChargeAh = math.clamp(soc * effectiveCapacityAh, 0, effectiveCapacityAh)
end

-- ==========================================================
--                          TEST LAB
-- ==========================================================

local function getLabSpec(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.getIsMotorStarted == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        return nil
    end
    return vehicle.spec_AdvancedDamageSystem
end

function M.getLabOverride(vehicle, id)
    return getLabOverride(vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil, id)
end

function M.getLabReading(vehicle, id)
    local spec = getLabSpec(vehicle)
    local field = labFieldsById[id]
    if spec == nil or field == nil or (field.requiresBattery and not M.hasBatteryTerminals(vehicle)) then
        return nil
    end

    if id == "batteryTempC" then
        return getBatteryTemperatureC(spec) or M.DEFAULTS.BATTERY_TEMPERATURE
    elseif id == "batteryNominalAh" then
        return getBatteryNominalCapacityAh(spec)
    elseif id == "alternatorRatedA" then
        return M.getNominalAlternatorCurrent(vehicle)
    elseif id == "crankingA" then
        return getNominalCrankCurrentA(vehicle, spec)
    elseif id == "terminalsDisconnected" then
        return M.areBatteryTerminalsDisconnected(vehicle) and 1 or 0
    end
    return getLabOverride(spec, id) or 0
end

-- Shared by the real terminal interaction and the temporary test override.
local function refreshTerminalConnectionState(vehicle, spec, disconnected, sourceVoltageV)
    if not vehicle:getIsMotorStarted() then
        local voltage = (disconnected or spec.batterySoc < ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD)
            and 0 or getBatteryOpenCircuitVoltage(spec.batterySoc)
        voltage = sourceVoltageV or voltage
        spec.rawSystemVoltageV, spec.systemVoltageV = voltage, voltage
    end
    spec.crankSourceOcvV, spec.crankSourceRintOhm = nil, nil
    local powered = spec.systemVoltageV > 0
    updateConsumerSupply(vehicle, spec, powered and 0 or spec.iLoads, powered and 1 or 0, nil, true)
end

-- A start bench switches battery banks while parked. Rebuild prospective
-- supply before the next key press without inventing a charging interval.
function M.refreshStartLabSupply(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    M.rescaleBatteryChargeFromSoc(vehicle)
    local ocv = getBatteryOpenCircuitVoltage(spec.batterySoc)
    spec.batteryOpenCircuitVoltageV = ocv
    spec.rawBatteryTerminalVoltageV, spec.batteryTerminalVoltageV = ocv, ocv
    refreshTerminalConnectionState(vehicle, spec, M.areBatteryTerminalsDisconnected(vehicle))
    spec.crankSourceOcvV = ocv
end

local function finishLabOverrideChange(vehicle, spec, wasDisconnected, refreshCapacity)
    if refreshCapacity and M.hasBatteryTerminals(vehicle) then
        M.rescaleBatteryChargeFromSoc(vehicle)
    end
    local disconnected = M.areBatteryTerminalsDisconnected(vehicle)
    if disconnected ~= wasDisconnected then
        refreshTerminalConnectionState(vehicle, spec, disconnected)
    end
    M.raiseDirty(vehicle)
end

function M.setLabOverride(vehicle, id, value)
    local spec = getLabSpec(vehicle)
    local field = labFieldsById[id]
    if spec == nil or not vehicle.isServer or field == nil then
        return false
    end
    if value ~= nil then
        if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge
            or (field.requiresBattery and not M.hasBatteryTerminals(vehicle)) then
            return false
        end
        if field.binary then
            if value ~= 0 and value ~= 1 then
                return false
            end
        elseif value < field.min or value > field.max then
            return false
        end
    end
    if getLabOverride(spec, id) == value then
        return true
    end

    M.flushVehicleStorage(vehicle)
    local wasDisconnected = M.areBatteryTerminalsDisconnected(vehicle)
    local overrides = spec.electricalLabOverrides or {}
    overrides[id] = value
    spec.electricalLabOverrides = next(overrides) ~= nil and overrides or nil
    finishLabOverrideChange(vehicle, spec, wasDisconnected, id == "batteryNominalAh" or id == "batteryTempC")
    return true
end

function M.clearLabOverrides(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isServer or spec.electricalLabOverrides == nil then
        return false
    end
    M.flushVehicleStorage(vehicle)
    local wasDisconnected = M.areBatteryTerminalsDisconnected(vehicle)
    local overrides = spec.electricalLabOverrides
    spec.electricalLabOverrides = nil
    finishLabOverrideChange(vehicle, spec, wasDisconnected,
        overrides.batteryNominalAh ~= nil or overrides.batteryTempC ~= nil)
    return true
end

function M.getLabTelemetry(vehicle)
    local spec = getLabSpec(vehicle)
    if spec == nil then
        return {}
    end
    local hasBattery = M.hasBatteryTerminals(vehicle)
    local multiplier = M.getDisplayVoltageMultiplier(vehicle)
    local readings = {
        batterySoc = hasBattery and spec.batterySoc or nil,
        batteryChargeAh = hasBattery and spec.batteryChargeAh or nil,
        batteryNominalAh = hasBattery and getBatteryNominalCapacityAh(spec) or nil,
        batteryTempC = hasBattery and (vehicle.isServer and getBatteryTemperatureC(spec)
            or getLabOverride(spec, "batteryTempC")) or nil,
        batteryTerminalV = hasBattery and (spec.batteryTerminalVoltageV or 0) * multiplier or nil,
        systemV = (spec.systemVoltageV or 0) * multiplier,
        alternatorRatedA = M.getNominalAlternatorCurrent(vehicle),
        terminalsDisconnected = hasBattery and (M.areBatteryTerminalsDisconnected(vehicle) and 1 or 0) or nil,
        freezeCharge = hasBattery and (getLabOverride(spec, "freezeCharge") or 0) or nil,
        extraLoadA = getLabOverride(spec, "extraLoadA") or 0
    }
    if vehicle.isServer then
        local dbg = spec.debugData ~= nil and spec.debugData.battery or nil
        readings.batteryOpenCircuitV = hasBattery and (spec.batteryOpenCircuitVoltageV or 0) * multiplier or nil
        readings.alternatorAvailableA = spec.iAltRaw
        readings.alternatorDeliveredA = spec.iAltAvail
        readings.loadA = spec.iLoads
        readings.batteryCurrentA = hasBattery and dbg ~= nil and dbg.localBatteryCurrentA or nil
        readings.externalCurrentA = dbg ~= nil and dbg.externalCurrentA or nil
        readings.unservedA = spec.busUnservedA
        readings.crankingA = spec.loadComponentsA ~= nil and spec.loadComponentsA.starter or nil
        if hasBattery then
            if dbg ~= nil and dbg.localBatteryResistanceOhm ~= nil then
                readings.batteryEffectiveAh = dbg.capacityEffectiveAh
                readings.internalResistanceOhm = dbg.localBatteryResistanceOhm
            else
                local capFactor, resistanceFactor = getBatteryTempFactors(readings.batteryTempC or 25)
                local health = sanitizeNumber(spec.consumables.battery.health, 1, 0.0001, 1)
                local capacity, _, tierConfig = getBatteryCapacityAtTemperature(spec,
                    readings.batteryNominalAh or 1, capFactor, health)
                readings.batteryEffectiveAh = capacity
                local electricalConfig = ADS_Config.ELECTRICAL or {}
                local referenceOhm = math.max(electricalConfig.RINT_REF_OHM or 0.005, 0.0001) / getBatterySizeScale(spec)
                readings.internalResistanceOhm = referenceOhm * resistanceFactor * M.getBatteryResistanceFactor(health)
                    * (tonumber(tierConfig.INTERNAL_RESISTANCE_MULTIPLIER) or 1)
            end
        end
    end
    return readings
end

-- ==========================================================
--                    ELECTRICAL PROCESSING
-- ==========================================================

function M.updateBatterySystems(self, dt, inactive, parkedMonths, endTime)
    self:updateBatteryChargingModel(dt, inactive, parkedMonths, endTime)
    self:updateBatteryConsumable(dt, inactive)
end

-- Settle the old circuit before switching ignition, loads or sources. Only
-- electrical time advances here. Wear and all other systems keep their tick.
function M.flushElectricalInterval(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local schedule = spec and spec.adsUpdateSchedule
    if spec == nil or not vehicle.isServer or (schedule ~= nil and schedule.updating) then return end
    if schedule == nil and spec.externalPowerConnection == nil then return end
    local now = getMissionTimeMs()
    local connection = spec.externalPowerConnection
    local lastCharge = connection ~= nil and connection.adsMainsChargeSince or nil
    local chargeNow = lastCharge ~= nil and getChargerGameTimeMs() or nil
    -- Connecting a charger records a timestamp even before the first scheduled update.
    local last = spec._electricalSettledUntil or (schedule and schedule.lastUpdateTime)
    M.flushVehicleStorage(vehicle)
    local elapsed = last ~= nil and math.max(now - last, 0) or 0
    if vehicle.updateBatteryChargingModel ~= nil and (elapsed > 0 or (chargeNow ~= nil and chargeNow > lastCharge)) then
        vehicle:updateBatteryChargingModel(elapsed, false)
        M.markDirty(vehicle)
    end
end

-- The bus can run on the alternator without the vehicle battery. An isolated
-- battery still has open-circuit voltage and exchanges heat with its surroundings.
local function updateBatteryChargingModelWithoutBattery(vehicle, dt, spec, inactive, batteryIsolated)
    local dtS = math.max(sanitizeNumber(dt, 0, 0) / 1000, 0)
    if dtS <= 0 then
        return
    end

    if not batteryIsolated then resetRemovedBatteryState(spec) end

    local isMotorStarted = not inactive and vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() or false
    local environmentTemp = getEnvironmentTemperatureC(vehicle)
    local iLoads = sanitizeNumber(
        calculateCurrentLoadAmps(vehicle, isMotorStarted, environmentTemp, inactive, dtS),
        0,
        0,
        10000
    )
    local iAltAvail, iAltRaw = calculateAlternatorOutput(vehicle, isMotorStarted, iLoads, nil, false)
    iAltAvail = sanitizeNumber(iAltAvail, 0, 0, 10000)
    iAltRaw = sanitizeNumber(iAltRaw, iAltAvail, 0, 10000)

    local alternatorOutputScale = getEffectiveAlternatorOutputScale(vehicle)

    local rawSystemV, regulatedV, deficitA, sagV, regulationHealth, healthDeficitMult, chargeHeadroomV, unservedA, servedRatio =
        getSystemVoltage(isMotorStarted, 0, iAltAvail, iLoads, alternatorOutputScale, true)
    rawSystemV = sanitizeNumber(rawSystemV, 0, 0, 30)

    local dbg = ensureBatteryDebugData(spec)
    local rawBatteryTerminalV = isMotorStarted and rawSystemV or 0
    if batteryIsolated then
        resetBatteryCurrent(dbg)
        local _, rintF = getBatteryTempFactors(tonumber(getBatteryTemperatureC(spec)) or environmentTemp)
        M.updateBatteryTemperatureC(vehicle, dtS, environmentTemp,
            spec.rawEngineTemperature or spec.engineTemperature, 0, rintF)
        rawBatteryTerminalV = getBatteryOpenCircuitVoltage(spec.batterySoc)
        spec.batteryTerminalVoltageV = rawBatteryTerminalV
        M.rescaleBatteryChargeFromSoc(vehicle)
        dbg.soc = spec.batterySoc
        dbg.chargeAh = spec.batteryChargeAh
        dbg.batteryTempC = getBatteryTemperatureC(spec)
        resetExternalPowerDebug(spec)
    end

    spec.iAltAvail = iAltAvail
    spec.iAltRaw = iAltRaw
    spec.batteryOpenCircuitVoltageV = batteryIsolated and rawBatteryTerminalV or 0
    spec.rawBatteryTerminalVoltageV = rawBatteryTerminalV
    spec.rawSystemVoltageV = rawSystemV
    spec.debugData = spec.debugData or {}
    spec.debugData.externalPower = spec.debugData.externalPower or createExternalPowerDebugData()

    local C = ADS_Config.ELECTRICAL or {}
    if rawSystemV <= 0 then
        -- No source at all: the bus collapses immediately without a battery.
        if not batteryIsolated then spec.batteryTerminalVoltageV = 0 end
        spec.systemVoltageV = 0
    else
        local safeDt = sanitizeNumber(dt, 0, 0)
        local batteryVAlpha = math.min(safeDt / ((C.BATTERY_VOLTAGE_TAU_MS or 300) + safeDt), 1)
        local systemVAlpha = math.min(safeDt / ((C.SYSTEM_VOLTAGE_TAU_MS or 250) + safeDt), 1)

        local currentBatteryTerminalV = sanitizeNumber(spec.batteryTerminalVoltageV, rawBatteryTerminalV, 0, 30)
        spec.batteryTerminalVoltageV = sanitizeNumber(
            currentBatteryTerminalV + batteryVAlpha * (rawBatteryTerminalV - currentBatteryTerminalV),
            rawBatteryTerminalV,
            0,
            30
        )

        local currentSystemV = sanitizeNumber(spec.systemVoltageV, rawSystemV, 0, 30)
        spec.systemVoltageV = sanitizeNumber(
            currentSystemV + systemVAlpha * (rawSystemV - currentSystemV),
            rawSystemV,
            0,
            30
        )
    end

    dbg.iNet = batteryIsolated and 0 or (iAltAvail - iLoads)
    dbg.iNetRaw = dbg.iNet
    dbg.localBatteryCurrentA = 0
    dbg.localBatteryResistanceOhm = nil
    dbg.externalCurrentA = 0
    dbg.ocvV = spec.batteryOpenCircuitVoltageV
    dbg.acceptK = 0
    dbg.acceptUsesExternalState = false
    dbg.batteryTerminalV = rawBatteryTerminalV
    dbg.rawBatteryTerminalVoltageV = rawBatteryTerminalV
    dbg.batteryTerminalVoltageV = spec.batteryTerminalVoltageV
    dbg.systemVoltageV = rawSystemV
    dbg.rawSystemVoltageV = rawSystemV
    dbg.systemVoltageVSmoothed = spec.systemVoltageV
    if regulatedV ~= nil then dbg.regulatedVoltageV = regulatedV end
    if deficitA ~= nil then dbg.altDeficitA = deficitA end
    if sagV ~= nil then dbg.altSagV = sagV end
    if regulationHealth ~= nil then dbg.altRegulationHealth = regulationHealth end
    if healthDeficitMult ~= nil then dbg.altHealthDeficitMult = healthDeficitMult end
    if chargeHeadroomV ~= nil then dbg.altChargeHeadroomV = chargeHeadroomV end
    dbg.batterySupportK = 0
    dbg.busUnservedA = unservedA or 0
    dbg.busServedRatio = servedRatio or 1
    spec.crankSourceOcvV = nil
    spec.crankSourceRintOhm = nil

    updateConsumerSupply(vehicle, spec, unservedA, servedRatio)
end

function M.updateBatteryChargingModel(self, dt, inactive, parkedMonths, endTime)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local solveStamp = getMissionTimeMs()
    if inactive then
        -- A passive step may end at an earlier scheduler sample.
        spec._electricalSettledUntil = nil
    elseif spec.adsUpdateSchedule ~= nil or spec.externalPowerConnection ~= nil then
        local last = spec._electricalSettledUntil
        if last ~= nil and last <= solveStamp then
            dt = solveStamp - last
        elseif spec.externalPowerConnection ~= nil and solveStamp > 0 then
            dt = math.min(dt, solveStamp)
        end
        -- Reserve this interval before equipment callbacks can re-enter.
        spec._electricalSettledUntil = solveStamp
    end

    local batteryInstalled = ADS_Consumables.isConsumableInstalled(self, "battery")
    if batteryInstalled and parkedMonths ~= nil then
        applyStorageDischarge(self, spec, parkedMonths, inactive, endTime)
    end
    local batteryIsolated = M.areBatteryTerminalsDisconnected(self)
    if not batteryInstalled or batteryIsolated then
        updateBatteryChargingModelWithoutBattery(self, dt, spec, inactive, batteryInstalled and batteryIsolated)
        return
    end

    local dtS = math.max(sanitizeNumber(dt, 0, 0) / 1000, 0)
    local externalConnection = not inactive and spec.externalPowerConnection or nil
    local usingCharger = isMobileChargerConnection(externalConnection)
    if dtS <= 0 and not usingCharger then return end
    if externalConnection ~= nil and ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(self) then
        if self.isServer then
            M.clearExternalPowerConnection(self, nil, true)
        end
        externalConnection, usingCharger = nil, false
    end
    local sourceObject = usingCharger and externalConnection.object or nil
    local availableAh, startMs, endMs
    if usingCharger and isValidConnectionObject(sourceObject) then
        local onGrid
        availableAh, onGrid = getChargerAvailableAh(sourceObject)
        if self.isServer then startMs, endMs = sampleMainsChargeInterval(externalConnection, onGrid) end
    end
    if dtS <= 0 and (startMs == nil or endMs <= startMs) then return end

    ensureBatteryDebugData(spec)
    resetExternalPowerDebug(spec)

    if usingCharger then
        if availableAh == nil then
            if self.isServer then
                spec.externalPowerConnection = nil
            end
        else
            local ctx = buildBatteryContext(self, dtS)
            if ctx ~= nil then
                local acceptK, tempK, socK, healthK = getBatteryChargeAcceptance(
                    ctx.batteryTempC,
                    ctx.soc,
                    ctx.batteryHealth
                )
                local isCranking = spec.loadComponentsA.starter > 0
                local normalLimitA, chargeLimitA, crankLimitA = getChargerCurrentLimits(sourceObject)
                local outputLimitA = isCranking and crankLimitA or normalLimitA
                local availableA = math.min(outputLimitA, availableAh * 3600 / math.max(dtS, 0.001))
                local sourceVoltageV = availableA > 0 and getChargerSourceVoltage() or 0
                local supportCurrentA, chargeCurrentA = getMobileChargerSupport(ctx, availableA, chargeLimitA, acceptK)
                local initialChargeAh = ctx.chargeAh or 0
                -- Once the charger reaches its output limit, only stored
                -- charge can cover the remaining starter or accessory load.
                local realTimeNetA = ctx.iAltAvail + supportCurrentA - ctx.iLoads
                local unservedA = 0
                if realTimeNetA < 0 and dtS > 0 then
                    local availableA = initialChargeAh * 3600 / dtS
                    if ctx.soc < ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD then availableA = 0 end
                    unservedA = math.max(-realTimeNetA - availableA, 0)
                    realTimeNetA = realTimeNetA + unservedA
                end
                local batteryNetA = realTimeNetA + chargeCurrentA
                ctx.busUnservedA = unservedA
                ctx.busServedRatio = ctx.iLoads > 0 and 1 - unservedA / ctx.iLoads or 1

                if not ctx.freezeCharge then
                    ctx.chargeAh = math.max(initialChargeAh + realTimeNetA * dtS / 3600, 0)
                    ctx.soc = math.clamp(ctx.chargeAh / math.max(ctx.capacityAh or 0.01, 0.01), 0, 1)
                    local supportAh = supportCurrentA * dtS / 3600
                    local hours = getChargerChargeHours(dtS, startMs, endMs)
                    local splits = ctx.soc < 1 and hours > 0 and getChargeTariffSplits(startMs, endMs, sourceObject) or nil
                    local deliveredAh, remainingHours = integrateMobileChargerCharge(ctx, outputLimitA, chargeLimitA, hours,
                        math.max(availableAh - supportAh, 0), splits, endMs)
                    if self.isServer then
                        if splits ~= nil then
                            -- Supporting the bus lasts the whole solve, even after charging stops.
                            consumeChargerAh(sourceObject, supportAh, startMs, endMs, self)
                            consumeSplitCharge(sourceObject, deliveredAh, startMs,
                                endMs - remainingHours * 3600000, splits, self)
                        else
                            consumeChargerAh(sourceObject, supportAh + deliveredAh, startMs, endMs, self)
                        end
                    end
                    ctx.chargeAh = math.clamp(ctx.chargeAh, 0, math.max(ctx.capacityAh or 0.01, 0.01))
                    ctx.soc = math.clamp(ctx.chargeAh / math.max(ctx.capacityAh or 0.01, 0.01), 0, 1)
                end
                local dAh = ctx.chargeAh - initialChargeAh
                ctx.ocvV = getBatteryOpenCircuitVoltage(ctx.soc)

                M.updateBatteryTemperatureC(
                    self,
                    dtS,
                    ctx.environmentTemp,
                    sanitizeNumber(spec.rawEngineTemperature or spec.engineTemperature, ctx.environmentTemp, -80, 160),
                    math.abs(batteryNetA),
                    ctx.rintF
                )

                local batterySupplyA = (ctx.iAltAvail or 0) + chargeCurrentA
                local batteryLoadsA = math.max(ctx.iLoads - supportCurrentA - unservedA, 0)
                local batteryTerminalV, loadDropV, chargeRiseV, iDischargeA, iChargeA =
                    getBatteryTerminalVoltage(ctx.ocvV, batterySupplyA, batteryLoadsA, isCranking, ctx.rIntOhm)
                local alternatorOutputScale = getEffectiveAlternatorOutputScale(self)
                local rawSystemV, regulatedV, deficitA, sagV, regulationHealth, healthDeficitMult, chargeHeadroomV =
                    getSystemVoltage(
                        ctx.isMotorStarted,
                        batteryTerminalV,
                        ctx.iAltAvail,
                        ctx.iLoads,
                        alternatorOutputScale
                    )

                -- A current-limited charger cannot hold the bus up while
                -- the battery is supplying the remainder of the load.
                if not ctx.isMotorStarted and (supportCurrentA > 0 or chargeCurrentA > 0) then
                    if supportCurrentA >= ctx.iLoads then
                        batteryTerminalV = math.max(batteryTerminalV, sourceVoltageV)
                        rawSystemV = math.max(rawSystemV, sourceVoltageV)
                    end
                    ctx.externalSupply = sourceVoltageV > 0
                end

                ctx.rawBatteryTerminalVoltageV = batteryTerminalV
                ctx.rawSystemVoltageV = rawSystemV
                ctx.termLoadDropV = loadDropV
                ctx.termChargeRiseV = chargeRiseV
                ctx.termDischargeA = iDischargeA
                ctx.termChargeA = iChargeA
                ctx.regulatedVoltageV = regulatedV
                ctx.altDeficitA = deficitA
                ctx.altSagV = sagV
                ctx.altRegulationHealth = regulationHealth
                ctx.altHealthDeficitMult = healthDeficitMult
                ctx.altChargeHeadroomV = chargeHeadroomV
                ctx.iNetA = batteryNetA
                ctx.externalCurrentA = supportCurrentA + chargeCurrentA
                ctx.dAhTotal = dAh
                -- Unloaded reference for starter audio.
                ctx.crankOcvV = math.max(ctx.ocvV or 0, sourceVoltageV)
                ctx.crankRintOhm = ctx.rIntOhm

                commitBatteryContext(self, ctx, dt)

                local dbg = ensureBatteryDebugData(spec)
                dbg.acceptK = acceptK
                dbg.acceptTempK = tempK
                dbg.acceptSocK = socK
                dbg.acceptHealthK = healthK
                dbg.acceptUsesExternalState = true
                dbg.externalConnected = 1
                dbg.externalRole = "charger"
                dbg.externalPartnerName = sourceObject.getFullName ~= nil and sourceObject:getFullName() or "-"
                dbg.externalCommonNetA = supportCurrentA + chargeCurrentA
                dbg.externalCommonDeltaAh = dAh
                dbg.termIsCranking = isCranking and 1 or 0
                if self.isServer and ADS_MobileCharger and ADS_MobileCharger.setOutputCurrentServer then
                    ADS_MobileCharger.setOutputCurrentServer(sourceObject, ctx.externalCurrentA)
                end

                return
            end
        end
    end

    local connectionVehicle = not inactive and normalizeExternalPowerConnection(spec.externalPowerConnection) or nil
    local connectionSpec = connectionVehicle ~= nil and connectionVehicle.spec_AdvancedDamageSystem or nil

    if connectionVehicle ~= nil and (isExcluded(connectionVehicle) or (ADS_UsedVehicles ~= nil
        and (ADS_UsedVehicles.isVehicleForSale(self) or ADS_UsedVehicles.isVehicleForSale(connectionVehicle)))) then
        if self.isServer then
            M.clearExternalPowerConnection(self, connectionVehicle, true)
        end
        connectionVehicle, connectionSpec = nil, nil
    end

    if self.isServer and connectionVehicle ~= nil
        and connectionVehicle ~= self
        and connectionSpec ~= nil
        and isValidConnectionObject(connectionVehicle) then

        local distance = getJumperPairDistance(self, connectionVehicle)
        if distance ~= nil and distance > getJumperMaxDistance() then
            M.clearExternalPowerConnection(self, connectionVehicle, true)
            if adsHandTools ~= nil and adsHandTools.onJumperPairOutOfRange ~= nil then
                adsHandTools.onJumperPairOutOfRange(self, connectionVehicle)
            end
            connectionVehicle = nil
            connectionSpec = nil
        end
    end

    if connectionVehicle ~= nil
        and connectionVehicle ~= self
        and connectionSpec ~= nil
        and (connectionVehicle.rootNode == nil or entityExists(connectionVehicle.rootNode)) then

        ensureBatteryDebugData(connectionSpec)
        resetExternalPowerDebug(connectionSpec)

        -- Both vehicles share this solve, including when their scheduled
        -- updates land in the same frame. Account for the other battery first.
        flushSingleStorage(connectionVehicle)
        local selfCtx = buildBatteryContext(self, dtS)
        local connectionCtx = buildBatteryContext(connectionVehicle, dtS)

        if selfCtx ~= nil and connectionCtx ~= nil then
            local consumerCtx, donorCtx = orderExternalPowerContexts(selfCtx, connectionCtx)
            consumerCtx, donorCtx = solveExternalPowerConnection(consumerCtx, donorCtx, dtS)

            if consumerCtx ~= nil and donorCtx ~= nil then
                connectionSpec._electricalSettledUntil = solveStamp
                -- Both sides must see this tick's alternator and accessory
                -- loads when calculating the prospective starter voltage.
                commitBatteryContext(consumerCtx.vehicle, consumerCtx, dt, true)
                commitBatteryContext(donorCtx.vehicle, donorCtx, dt)
                updateConsumerSupply(consumerCtx.vehicle, consumerCtx.spec, consumerCtx.busUnservedA,
                    consumerCtx.busServedRatio, consumerCtx.stepSizeScale)
                M.markDirty(connectionVehicle)

                local selfIsConsumer = consumerCtx.vehicle == self
                local selfExt = selfIsConsumer and consumerCtx.externalPowerDebug or donorCtx.externalPowerDebug
                local connectionExt = selfIsConsumer and donorCtx.externalPowerDebug or consumerCtx.externalPowerDebug

                local selfDbg = ensureBatteryDebugData(spec)
                local connectionDbg = ensureBatteryDebugData(connectionSpec)

                if selfExt ~= nil then
                    selfDbg.externalConnected = 1
                    selfDbg.externalRole = selfExt.role or "-"
                    selfDbg.externalPartnerName = selfExt.partnerName or "-"
                    selfDbg.externalCompositeSoc = selfExt.compositeSoc or 0
                    selfDbg.externalCompositeCapacityAh = selfExt.compositeCapacityAh or 0
                    selfDbg.externalCompositeChargeAh = selfExt.compositeChargeAh or 0
                    selfDbg.externalCompositeRintOhm = selfExt.compositeRintOhm or 0
                    selfDbg.externalBalanceCurrentA = selfExt.balanceCurrentA or 0
                    selfDbg.externalCommonNetA = selfExt.commonNetA or 0
                    selfDbg.externalCommonDeltaAh = selfExt.commonDeltaAh or 0
                    selfDbg.externalLocalDeltaAh = selfExt.localDeltaAh or 0
                    selfDbg.externalAltBeforeA = selfExt.altBeforeA or 0
                    selfDbg.externalAltAfterA = selfExt.altAfterA or 0
                end

                if connectionExt ~= nil then
                    connectionDbg.externalConnected = 1
                    connectionDbg.externalRole = connectionExt.role or "-"
                    connectionDbg.externalPartnerName = connectionExt.partnerName or "-"
                    connectionDbg.externalCompositeSoc = connectionExt.compositeSoc or 0
                    connectionDbg.externalCompositeCapacityAh = connectionExt.compositeCapacityAh or 0
                    connectionDbg.externalCompositeChargeAh = connectionExt.compositeChargeAh or 0
                    connectionDbg.externalCompositeRintOhm = connectionExt.compositeRintOhm or 0
                    connectionDbg.externalBalanceCurrentA = connectionExt.balanceCurrentA or 0
                    connectionDbg.externalCommonNetA = connectionExt.commonNetA or 0
                    connectionDbg.externalCommonDeltaAh = connectionExt.commonDeltaAh or 0
                    connectionDbg.externalLocalDeltaAh = connectionExt.localDeltaAh or 0
                    connectionDbg.externalAltBeforeA = connectionExt.altBeforeA or 0
                    connectionDbg.externalAltAfterA = connectionExt.altAfterA or 0
                end

                return
            end
        end
    end

    local ctx, rRef, healthRintMult = buildBatteryContext(self, dtS, inactive, true)
    if ctx == nil then
        return
    end

    -- While the engine runs the battery covers a deficit only as far as its
    -- remaining charge allows (getBatterySupportK); the rest stays unserved.
    local deficitA = math.max((ctx.iLoads or 0) - (ctx.iAltAvail or 0), 0)
    local batterySupportK = ctx.isMotorStarted and getBatterySupportK(ctx.soc)
        or (ctx.soc >= ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD and 1 or 0)
    if deficitA > 0 and not ctx.freezeCharge then
        batterySupportK = math.min(batterySupportK, ctx.chargeAh * 3600 / (dtS * deficitA))
    end
    local batteryCoverA = deficitA * batterySupportK
    local batteryNetA = deficitA > 0 and -batteryCoverA or ((ctx.iAltAvail or 0) - (ctx.iLoads or 0))
    batteryNetA = sanitizeNumber(batteryNetA, 0, -10000, 10000)

    local iBatteryA = math.abs(batteryNetA)
    M.updateBatteryTemperatureC(
        self,
        dtS,
        ctx.environmentTemp,
        sanitizeNumber(spec.rawEngineTemperature or spec.engineTemperature, ctx.environmentTemp, -80, 160),
        iBatteryA,
        ctx.rintF,
        ctx.stepSizeScale
    )

    local capacityAh = sanitizeNumber(ctx.capacityAh, 0.01, 0.01, 10000)
    local dAh = ctx.freezeCharge and 0 or sanitizeNumber(batteryNetA * dtS / 3600, 0, -capacityAh, capacityAh)
    ctx.chargeAh = sanitizeNumber((ctx.chargeAh or 0) + dAh, 0, 0, capacityAh)
    ctx.soc = sanitizeNumber(ctx.chargeAh / capacityAh, 0, 0, 1)
    ctx.ocvV = sanitizeNumber(getBatteryOpenCircuitVoltage(ctx.soc), 12.7, 0, 30)

    -- Voltage uses the pre-heating resistance. Apply its bounds only here:
    -- the starter and diagnostics still need the original context value.
    local rIntOhm = sanitizeNumber(ctx.rIntOhm, rRef, 0.0001, 10)

    local isCranking = spec.loadComponentsA.starter > 0

    local batteryTerminalV, loadDropV, chargeRiseV, iDischargeA, iChargeA =
        getBatteryTerminalVoltage(
            ctx.ocvV,
            ctx.iAltAvail,
            deficitA > 0 and ((ctx.iAltAvail or 0) + batteryCoverA) or ctx.iLoads,
            isCranking,
            rIntOhm
        )
    batteryTerminalV = sanitizeNumber(batteryTerminalV, ctx.ocvV, 0, 30)

    local alternatorOutputScale = getEffectiveAlternatorOutputScale(self)

    local rawSystemV, regulatedV, altDeficitA, sagV, regulationHealth, healthDeficitMult, chargeHeadroomV, unservedA, servedRatio =
        getSystemVoltage(ctx.isMotorStarted, batteryTerminalV, ctx.iAltAvail, ctx.iLoads, alternatorOutputScale, false, batterySupportK)
    rawSystemV = sanitizeNumber(rawSystemV, batteryTerminalV, 0, 30)

    ctx.rawBatteryTerminalVoltageV = batteryTerminalV
    ctx.rawSystemVoltageV = rawSystemV
    ctx.termLoadDropV = loadDropV
    ctx.termChargeRiseV = chargeRiseV
    ctx.termDischargeA = iDischargeA
    ctx.termChargeA = iChargeA
    ctx.regulatedVoltageV = regulatedV
    ctx.altDeficitA = altDeficitA
    ctx.altSagV = sagV
    ctx.altRegulationHealth = regulationHealth
    ctx.altHealthDeficitMult = healthDeficitMult
    ctx.altChargeHeadroomV = chargeHeadroomV
    ctx.iNetA = batteryNetA
    ctx.dAhTotal = dAh
    ctx.batterySupportK = batterySupportK
    ctx.busUnservedA = unservedA
    ctx.busServedRatio = servedRatio

    commitBatteryContext(self, ctx, dt)

    local dbg = ensureBatteryDebugData(spec)
    dbg.rIntHealthFactor = healthRintMult
    dbg.termIsCranking = isCranking and 1 or 0
end

-- ==========================================================
--                EXTERNAL POWER CONNECTION
-- ==========================================================

function M.setBatteryTerminalsServer(vehicle, player, disconnected)
    if type(disconnected) ~= "boolean" or vehicle == nil or not vehicle.isServer
        or M.getBatteryTerminalsBlockKey(vehicle, player) ~= nil
        or M.areBatteryTerminalsDisconnected(vehicle) == disconnected then
        return false
    end

    -- Pending parked time still belongs to the previous connection state.
    if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.batteryTerminalsDisconnected = disconnected
    refreshTerminalConnectionState(vehicle, spec, disconnected)
    M.raiseDirty(vehicle)
    return true
end

function M.isValidPowerPair(vehicleA, vehicleB)
    if vehicleA == nil or vehicleB == nil or vehicleA == vehicleB then
        return false, ''
    end

    if vehicleA.getRootVehicle ~= nil then
        vehicleA = vehicleA:getRootVehicle()
    end

    if vehicleB.getRootVehicle ~= nil then
        vehicleB = vehicleB:getRootVehicle()
    end

    if vehicleA == nil or vehicleB == nil or vehicleA == vehicleB then
        return false, 'SAME'
    end

    if ADS_UsedVehicles ~= nil
        and (ADS_UsedVehicles.isVehicleForSale(vehicleA) or ADS_UsedVehicles.isVehicleForSale(vehicleB)) then
        return false, 'FOR_SALE'
    end

    if vehicleA.spec_AdvancedDamageSystem == nil or vehicleB.spec_AdvancedDamageSystem == nil
        or isExcluded(vehicleA) or isExcluded(vehicleB) then
        return false, 'NO_ADS'
    end
    if vehicleA.spec_AdvancedDamageSystem.startSim or vehicleB.spec_AdvancedDamageSystem.startSim then
        return false, 'NO_ADS'
    end
    if M.areBatteryTerminalsDisconnected(vehicleA) or M.areBatteryTerminalsDisconnected(vehicleB) then
        return false, 'TERMINALS_DISCONNECTED'
    end

    -- Both ends must participate in the common battery/current solve.
    if not ADS_Consumables.isConsumableInstalled(vehicleA, "battery")
        or not ADS_Consumables.isConsumableInstalled(vehicleB, "battery") then
        return false, 'NO_BATTERY'
    end

    local distance = getJumperPairDistance(vehicleA, vehicleB)
    if distance == nil then
        return false, ''
    end

    if distance > getJumperMaxDistance() then
        return false, 'TOO_FAR'
    end
    
    return true
end

function M.isValidBatteryTesterTarget(vehicle)
    if vehicle ~= nil and vehicle.getRootVehicle ~= nil then
        vehicle = vehicle:getRootVehicle()
    end

    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        return ADS_ConsumablePack.getBatteryChargingState(vehicle) ~= nil
    end

    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end

    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return false
    end

    return ADS_Consumables ~= nil
        and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "battery")
        and ADS_Consumables.isConsumableInstalled ~= nil
        and ADS_Consumables.isConsumableInstalled(vehicle, "battery")
end

function M.isValidMobileChargerTarget(vehicle)
    if vehicle ~= nil and vehicle.getRootVehicle ~= nil then
        vehicle = vehicle:getRootVehicle()
    end
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil
        and (vehicle.spec_AdvancedDamageSystem.startSim or isExcluded(vehicle)) then return false end
    return not M.areBatteryTerminalsDisconnected(vehicle) and M.isValidBatteryTesterTarget(vehicle)
end

function M.establishMobileChargerConnection(vehicle, sourceObject)
    if vehicle ~= nil and vehicle.getRootVehicle ~= nil then
        vehicle = vehicle:getRootVehicle()
    end

    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        if not vehicle.isServer or not M.isValidMobileChargerTarget(vehicle)
            or not isValidConnectionObject(sourceObject) or ADS_ConsumablePack.getChargerSource(vehicle) ~= nil then
            return false
        end
        ADS_ConsumablePack.setChargerSource(vehicle, sourceObject)
        vehicle.adsMainsChargeSince = getChargerGameTimeMs()
        return true
    end

    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isServer or not M.isValidMobileChargerTarget(vehicle)
        or not isValidConnectionObject(sourceObject) or spec.externalPowerConnection ~= nil then
        return false
    end

    if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    local voltageV = getChargerAvailableAh(sourceObject) > 0 and getChargerSourceVoltage()
        or getBatteryOpenCircuitVoltage(spec.batterySoc)
    local setup = g_currentMission ~= nil and g_currentMission.adsInitialSetup or nil
    if setup ~= nil then setup.vehicles[vehicle] = nil end
    spec.externalPowerConnection = {
        kind = "mobileCharger", object = sourceObject, adsMainsChargeSince = getChargerGameTimeMs()
    }
    spec._electricalSettledUntil = getMissionTimeMs()

    -- Starting logic reads these values before the next electrical tick.
    spec.rawBatteryTerminalVoltageV = voltageV
    spec.batteryTerminalVoltageV = voltageV
    refreshTerminalConnectionState(vehicle, spec, false, voltageV)
    M.markDirty(vehicle)
    return true
end

local function restoreLocalSupply(vehicle, spec)
    if isMobileChargerConnection(spec.externalPowerConnection) and ADS_MobileCharger
        and ADS_MobileCharger.setOutputCurrentServer then
        ADS_MobileCharger.setOutputCurrentServer(spec.externalPowerConnection.object, 0)
    end
    spec.externalPowerConnection = nil
    resetExternalPowerDebug(spec)
    spec.debugData.battery.externalCurrentA = 0
    if vehicle.isDeleted or vehicle.getIsMotorStarted == nil then return end
    if not vehicle:getIsMotorStarted() then
        local voltage = getBatteryOpenCircuitVoltage(spec.batterySoc)
        spec.rawBatteryTerminalVoltageV, spec.batteryTerminalVoltageV = voltage, voltage
    end
    refreshTerminalConnectionState(vehicle, spec, M.areBatteryTerminalsDisconnected(vehicle))
    M.markDirty(vehicle)
end

function M.clearMobileChargerConnection(vehicle, sourceObject)
    if vehicle ~= nil and vehicle.getRootVehicle ~= nil then
        vehicle = vehicle:getRootVehicle()
    end

    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        if not vehicle.isServer or ADS_ConsumablePack.getChargerSource(vehicle) ~= sourceObject then
            return false
        end
        if sourceObject and ADS_MobileCharger then ADS_MobileCharger.flushOutput(sourceObject, vehicle) end
        ADS_ConsumablePack.setChargerSource(vehicle, nil)
        vehicle.adsMainsChargeSince = nil
        return true
    end

    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isServer
        or not isMobileChargerConnection(spec.externalPowerConnection, sourceObject) then
        return false
    end

    if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    if sourceObject and ADS_MobileCharger then ADS_MobileCharger.flushOutput(sourceObject, vehicle) end
    restoreLocalSupply(vehicle, spec)
    return true
end

-- ----------------------------------------------------------
--                       LOOSE BATTERY
-- ----------------------------------------------------------

local function getLooseBatteryGrade(part)
    local gradeIndex = ADS_ConsumablePack.getSelection(part)
    return ADS_Canisters ~= nil and ADS_Canisters.GRADE_BY_DESIGN_CONFIG[gradeIndex] or nil
end

local function getLooseBatteryCapacityAh(part)
    return math.max(ADS_VehicleProfile.getBatteryGradeCapacityAh(getLooseBatteryGrade(part)), 0.01)
end

function M.getChargerVoltageMultiplier(target)
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(target) then
        return M.getBatteryGradeVoltage(getLooseBatteryGrade(target)) / 12
    end
    return M.getDisplayVoltageMultiplier(target)
end

local function getLooseBatteryChargeCurrentA(soc, health, outputLimitA, chargeLimitA)
    local acceptK = getBatteryChargeAcceptance(getEnvironmentTemperatureC(), soc, health)
    return math.min(chargeLimitA * acceptK, outputLimitA)
end

--- Server, on the charger cables' ELECTRICAL.LOOSE_BATTERY_CHARGE_INTERVAL_MS
--- timer: charge a loose battery for dtS real seconds. Like the in-vehicle
--- charge, it uses mission time and bounded SOC steps along the acceptance
--- curve, so accelerated time cannot overshoot a full battery.
function M.chargeLooseBatteryServer(part, dtS)
    local state = ADS_ConsumablePack ~= nil and ADS_ConsumablePack.getBatteryChargingState(part) or nil
    if state == nil or not part.isServer then
        return false
    end
    local source = ADS_ConsumablePack.getChargerSource(part)
    local availableAh, onGrid = getChargerAvailableAh(source)
    local startMs, endMs = sampleMainsChargeInterval(part, onGrid)
    local remainingHours = getChargerChargeHours(math.max(dtS or 0, 0), startMs, endMs)
    if availableAh <= 0 or remainingHours <= 0 then return false end
    local C = ADS_Config.ELECTRICAL or {}
    local outputLimitA, chargeLimitA = getChargerCurrentLimits(source)
    local capacityAh = getLooseBatteryCapacityAh(part)
    local maxStepSoc = sanitizeNumber(C.MOBILE_CHARGER_MAX_SOC_STEP, 0.001, 0.0001, 1)
    local soc = sanitizeNumber(state.soc, 0, 0, 1)
    local initialSoc = soc
    local health = sanitizeNumber(state.health, 1, 0, 1)
    local deliveredAh = 0
    local splits = soc < 1 and getChargeTariffSplits(startMs, endMs, source) or nil

    while remainingHours > 0 and soc < 1 and deliveredAh < availableAh do
        local currentA = getLooseBatteryChargeCurrentA(soc, health, outputLimitA, chargeLimitA)
        if currentA <= 0 then
            break
        end
        local stepSoc = math.min(currentA * remainingHours / capacityAh, maxStepSoc, 1 - soc,
            (availableAh - deliveredAh) / capacityAh)
        if stepSoc <= 0 then
            break
        end
        local stepAh = stepSoc * capacityAh
        local stepHours = stepAh / currentA
        if splits ~= nil then recordChargeTariffSplits(splits, endMs, remainingHours, stepHours, deliveredAh, stepAh) end
        remainingHours = math.max(remainingHours - stepHours, 0)
        deliveredAh = deliveredAh + stepAh
        soc = math.min(soc + stepSoc, 1)
    end
    if not ADS_ConsumablePack.setBatteryChargeServer(part, soc) then return false end
    local acceptedAh = (soc - initialSoc) * capacityAh
    if splits ~= nil then
        consumeSplitCharge(source, acceptedAh, startMs, endMs - remainingHours * 3600000, splits, part)
    else
        consumeChargerAh(source, acceptedAh, startMs, endMs, part)
    end
    return true
end

--- DC output demanded from this charger right now. Use the electrical
--- model's last loads and alternator supply. The display rounds to FULL
--- early and shows the starter rating even for a smaller actual load.
function M.getMobileChargerOutputA(vehicle, source)
    if vehicle == nil or not vehicle.isServer or vehicle.isDeleted or vehicle.isDeleting
        or not M.isValidMobileChargerTarget(vehicle) then return 0 end
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        if source == nil or ADS_ConsumablePack.getChargerSource(vehicle) ~= source
            or getChargerAvailableAh(source) <= 0 then return 0 end
        local state = ADS_ConsumablePack.getBatteryChargingState(vehicle)
        if state == nil or state.soc >= 1 then return 0 end
        local outputLimitA, chargeLimitA = getChargerCurrentLimits(source)
        return getLooseBatteryChargeCurrentA(state.soc, state.health or 1, outputLimitA, chargeLimitA)
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not isMobileChargerConnection(spec.externalPowerConnection, source)
        or getLabOverride(spec, "freezeCharge") == 1 then return 0 end
    source = spec.externalPowerConnection.object
    if getChargerAvailableAh(source) <= 0 then return 0 end
    local normalLimitA, chargeLimitA, crankLimitA = getChargerCurrentLimits(source)
    local soc = spec.batterySoc or 1
    local battery = spec.consumables and spec.consumables.battery
    local acceptK = soc < 1 and getBatteryChargeAcceptance(getBatteryTemperatureC(spec), soc, battery and battery.health) or 0
    local boost = spec.isCranking and starterLoadShare(spec) > 0
    local supportA, chargeA = getMobileChargerSupport(spec, boost and crankLimitA or normalLimitA, chargeLimitA, acceptK)
    return supportA + chargeA
end

--- Display values for a loose battery (streamed charge, same curve on every peer).
local function getLooseBatteryReadout(part, source)
    local state = ADS_ConsumablePack.getBatteryChargingState(part)
    if state == nil then
        return nil
    end
    local C = ADS_Config.ELECTRICAL or {}
    local soc = sanitizeNumber(state.soc, 0, 0, 1)
    local isFull = soc >= (C.MOBILE_CHARGER_FULL_SOC or 0.99)
    source = source or ADS_ConsumablePack.getChargerSource(part)
    local hasOutput = getChargerAvailableAh(source) > 0
    local outputLimitA, chargeLimitA = getChargerCurrentLimits(source)
    local currentA = (isFull or not hasOutput) and 0
        or getLooseBatteryChargeCurrentA(soc, sanitizeNumber(state.health, 1, 0, 1), outputLimitA, chargeLimitA)
    local voltageV = getBatteryTerminalVoltage(getBatteryOpenCircuitVoltage(soc), currentA, 0, false, 0)
    if source ~= nil and ADS_MobileCharger ~= nil and ADS_MobileCharger.isPortable ~= nil
        and ADS_MobileCharger.isPortable(source) then
        voltageV = voltageV * M.getChargerVoltageMultiplier(part)
    end
    return { soc = soc, voltageV = voltageV, currentA = currentA, isCranking = false, isFull = isFull }
end

--- Read-only terminal measurement for a connected battery tester.
function M.getBatteryTesterReadout(vehicle)
    if vehicle ~= nil and vehicle.getRootVehicle ~= nil then
        vehicle = vehicle:getRootVehicle()
    end
    if not M.isValidBatteryTesterTarget(vehicle) then
        return nil
    end
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        local state = ADS_ConsumablePack.getBatteryChargingState(vehicle)
        if ADS_ConsumablePack.getChargerSource(vehicle) ~= nil then
            local readout = getLooseBatteryReadout(vehicle)
            return readout.voltageV, readout.soc
        end
        local soc = sanitizeNumber(state.soc, 0, 0, 1)
        return getBatteryOpenCircuitVoltage(soc), soc
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local soc = sanitizeNumber(spec.batterySoc, 0, 0, 1)
    if M.areBatteryTerminalsDisconnected(vehicle) then
        return M.toDisplayVoltage(vehicle, getBatteryOpenCircuitVoltage(soc)), soc
    end
    return M.toDisplayVoltage(vehicle, sanitizeNumber(spec.batteryTerminalVoltageV, getBatteryOpenCircuitVoltage(soc))), soc
end

--- What the mobile charger's display shows for a connected vehicle:
--- { soc, voltageV, currentA, isCranking, isFull }. Both charger panels use
--- the last server measurement. Sources without a meter retain the local
--- estimate when no electrical solve is available.
function M.getMobileChargerReadout(vehicle, source)
    if vehicle ~= nil and vehicle.getRootVehicle ~= nil then
        vehicle = vehicle:getRootVehicle()
    end
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        return getLooseBatteryReadout(vehicle, source)
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return nil
    end

    if source == nil and isMobileChargerConnection(spec.externalPowerConnection) then
        source = spec.externalPowerConnection.object
    end
    local C = ADS_Config.ELECTRICAL or {}
    local normalLimitA, chargeLimitA, crankLimitA = getChargerCurrentLimits(source)
    local soc = sanitizeNumber(spec.batterySoc, 0, 0, 1)
    local state = vehicle.getMotorState and vehicle:getMotorState()
    local isCranking = state ~= MOTOR_STATE_ON and (spec.isCranking == true or state == MOTOR_STATE_STARTING)
        and starterLoadShare(spec) > 0

    local currentA
    local hasOutput = not M.areBatteryTerminalsDisconnected(vehicle)
        and (source == nil or getChargerAvailableAh(source) > 0)
    local dbg = spec.debugData ~= nil and spec.debugData.battery or nil
    local measured = ADS_MobileCharger and ADS_MobileCharger.getMeterCurrentA
        and ADS_MobileCharger.getMeterCurrentA(source)
    if not hasOutput then
        currentA = 0
    elseif measured ~= nil then
        currentA = measured
    elseif vehicle.isServer and dbg ~= nil and dbg.externalRole == "charger" then
        currentA = sanitizeNumber(dbg.externalCommonNetA, 0, 0, 10000)
    else
        local health = spec.consumables ~= nil and spec.consumables.battery ~= nil and spec.consumables.battery.health or 1
        local acceptK = getBatteryChargeAcceptance(getBatteryTemperatureC(spec), soc, health)
        currentA = chargeLimitA * math.clamp(acceptK or 0, 0, 1)
    end
    if isCranking and hasOutput and measured == nil then
        currentA = math.max(currentA, crankLimitA)
    elseif not isCranking and spec.starterReleaseMs then
        -- The last averaged solve may still contain the end of the boost.
        currentA = math.min(currentA, normalLimitA)
    end

    return {
        soc = soc,
        voltageV = sanitizeNumber(spec.batteryTerminalVoltageV, 12.6, 0, 30) * M.getDisplayVoltageMultiplier(vehicle),
        currentA = currentA,
        isCranking = isCranking,
        isFull = soc >= (C.MOBILE_CHARGER_FULL_SOC or 0.99)
    }
end

local function refreshJumperSupply(vehicle, spec, partner)
    if vehicle:getIsMotorStarted() then
        invalidateExternalSupply(spec)
        return
    end
    local voltage
    if M.hasExternalStartPower(vehicle) then
        voltage = partner:getIsMotorStarted() and partner.spec_AdvancedDamageSystem.systemVoltageV
            or getBatteryOpenCircuitVoltage(partner.spec_AdvancedDamageSystem.batterySoc)
        voltage = math.max(voltage, getBatteryOpenCircuitVoltage(spec.batterySoc))
    end
    refreshTerminalConnectionState(vehicle, spec, false, voltage)
    M.markDirty(vehicle)
end

function M.establishExternalPowerConnection(self, externalConnection)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or not self.isServer then
        return
    end

    local otherVehicle = externalConnection
    if otherVehicle ~= nil and otherVehicle.getRootVehicle ~= nil then
        otherVehicle = otherVehicle:getRootVehicle()
    end

    local otherSpec = otherVehicle ~= nil and otherVehicle.spec_AdvancedDamageSystem or nil
    local isValid = M.isValidPowerPair(self, otherVehicle)

    if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(self)
        AdvancedDamageSystem.flushInactiveSimulation(otherVehicle)
    end
    if isValid then
        -- Charging and jump starts can change both batteries before either
        -- hour meter advances. Their new state belongs to the players.
        local setup = g_currentMission ~= nil and g_currentMission.adsInitialSetup or nil
        if setup ~= nil then
            setup.vehicles[self], setup.vehicles[otherVehicle] = nil, nil
        end
        spec.externalPowerConnection = otherVehicle
        spec._electricalSettledUntil = getMissionTimeMs()
        if otherSpec ~= nil then
            otherSpec.externalPowerConnection = self
            otherSpec._electricalSettledUntil = spec._electricalSettledUntil
            refreshJumperSupply(self, spec, otherVehicle)
            refreshJumperSupply(otherVehicle, otherSpec, self)
        end
        return true
    else
        spec.externalPowerConnection = nil
        if otherSpec ~= nil and otherSpec.externalPowerConnection == self then
            otherSpec.externalPowerConnection = nil
        end
        return false
    end
end

function M.clearExternalPowerConnection(self, otherVehicle, duringSolve)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or not self.isServer then
        return false
    end

    local normalizedOther = otherVehicle
    if normalizedOther ~= nil and normalizedOther.getRootVehicle ~= nil then
        normalizedOther = normalizedOther:getRootVehicle()
    end

    local currentConnection = spec.externalPowerConnection
    if type(currentConnection) == "table" and currentConnection.object ~= nil then
        currentConnection = currentConnection.object
    end

    if normalizedOther == nil then
        normalizedOther = currentConnection
    end

    -- Automatic disconnection is already inside the electrical update.
    -- Neither end can start another solve of this pair from here.
    if not duringSolve and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(self)
        AdvancedDamageSystem.flushInactiveSimulation(normalizedOther)
    end
    restoreLocalSupply(self, spec)

    local otherSpec = normalizedOther ~= nil and normalizedOther.spec_AdvancedDamageSystem or nil
    if otherSpec ~= nil then
        local reverseConnection = otherSpec.externalPowerConnection
        if type(reverseConnection) == "table" and reverseConnection.object ~= nil then
            reverseConnection = reverseConnection.object
        end

        if reverseConnection == self then
            restoreLocalSupply(normalizedOther, otherSpec)
        end
    end

    return true
end

-- Disconnect while the previous circuit can still settle both endpoints.
-- Tools also own single clamps, ropes and peer updates. A connection made
-- directly by another mod may have no tool to release it.
function M.disconnectVehiclePower(vehicle)
    if not vehicle.isServer then return end
    if adsHandTools ~= nil and adsHandTools.disconnectVehiclePower ~= nil then
        adsHandTools.disconnectVehiclePower(vehicle)
    end
    local connection = vehicle.spec_AdvancedDamageSystem.externalPowerConnection
    if isMobileChargerConnection(connection) then
        M.clearMobileChargerConnection(vehicle, connection.object)
    elseif connection ~= nil then
        M.clearExternalPowerConnection(vehicle)
    end
end

-- ==========================================================
--                  NATIVE ELECTRICAL EQUIPMENT
-- ==========================================================

-- The server sees remote occupants through getIsControlled, not getIsEntered.
function M.hasAutomaticBeacon(vehicle)
    local lights = vehicle.spec_lights
    return lights ~= nil and lights.alwaysActiveBeaconLights ~= nil and #lights.alwaysActiveBeaconLights > 0
        and vehicle.getIsControlled ~= nil and vehicle:getIsControlled()
        and not (vehicle.spec_AdvancedDamageSystem and vehicle.spec_AdvancedDamageSystem.signalLightsOff)
end

function M.setDaytimeLights(vehicle, active)
    local lights = vehicle.spec_lights
    if lights == nil or lights.staticLights == nil or lights.staticLights.dayTimeLights == nil
        or not vehicle.isClient or ADS_Utils.isHeadlessServer() then return end
    for _, lamp in ipairs(lights.staticLights.dayTimeLights) do lamp:setState(active) end
end

local function setSignalPower(vehicle, spec, off)
    local lights = vehicle.spec_lights
    spec.signalLightsOff = off
    if lights == nil or vehicle.setLightsTypesMask == nil or vehicle.getLightsTypesMask == nil then return end
    M.setDaytimeLights(vehicle, not off and vehicle:getIsMotorStarted())
    if off then
        spec.savedSignalMask = vehicle:getLightsTypesMask()
        spec.savedBeacon = lights.beaconLightsActive
        spec.savedTurn = lights.turnLightState
        spec.savedBrake = lights.brakeLightsVisibility
        spec.savedReverse = lights.reverseLightsVisibility
        -- FS rebuilds automatic bits on every mask write. Clear their sources
        -- first and let the native attachment callbacks propagate each change.
        spec.cuttingLights = true
        if spec.savedBeacon then vehicle:setBeaconLightsVisibility(false, true, true) end
        if spec.savedTurn ~= nil and spec.savedTurn ~= Lights.TURNLIGHT_OFF then
            vehicle:setTurnLightState(Lights.TURNLIGHT_OFF, true, true)
        end
        if spec.savedBrake then vehicle:setBrakeLightsVisibility(false) end
        if spec.savedReverse then vehicle:setReverseLightsVisibility(false) end
        if lights.interiorLightsVisibility then vehicle:setInteriorLightsVisibility(false) end
        -- A zero mask can still have an active FS light of type -1.
        vehicle:setLightsTypesMask(0, true, true)
        spec.cuttingLights = nil
    else
        local silent = not vehicle.isServer
        vehicle:setLightsTypesMask(spec.savedSignalMask or 0, true, silent or spec.savedSignalMask == 0)
        if spec.savedBeacon then vehicle:setBeaconLightsVisibility(true, true, silent) end
        if spec.savedTurn ~= nil and spec.savedTurn ~= Lights.TURNLIGHT_OFF then
            vehicle:setTurnLightState(spec.savedTurn, true, silent)
        end
        if spec.savedBrake then vehicle:setBrakeLightsVisibility(true) end
        if spec.savedReverse then vehicle:setReverseLightsVisibility(true) end
        spec.savedSignalMask, spec.savedBeacon, spec.savedTurn = nil, nil, nil
        spec.savedBrake, spec.savedReverse = nil, nil
    end
end

-- ----------------------------------------------------------
--             INSTRUMENT AND TERMINAL SUPPLIES
-- ----------------------------------------------------------

-- FS mixes pedals, keys and selectors with electronic instruments in the
-- same groups. Add a private AND condition only to the actual readouts.
-- It is deliberately absent from the native rotating group update list.
local electricalGauges = {
    speed = true, rpm = true, load = true, motorTemperature = true,
    fillLevel = true, fillLevelPct = true, battery = true
}

local function terminalUsesPanel(spec)
    return spec.vehicleProfile ~= nil and spec.vehicleProfile.hasCabTerminal == false
end

local function loadPoweredDashboard(self, superFunc, xml, key, dashboard, ...)
    local loaded = superFunc(self, xml, key, dashboard, ...)
    local spec = self.spec_AdvancedDamageSystem
    if not loaded or spec == nil or not self.isClient or ADS_Utils.isHeadlessServer()
        or self.adsPointEditorPreview or dashboard.groups == nil then return loaded end
    local electrical, daily = false, false
    for _, group in ipairs(dashboard.groups) do
        if group.electronicsStarting or group.electronicsRunning then
            electrical, daily = true, group.name == "DAILY_IGNITION"
            break
        end
    end
    if not electrical then return loaded end

    local kind = dashboard.displayTypeIndex
    local types = Dashboard.TYPES
    local node = xml:getString(key .. "#node") or ""
    -- The Daily shares one FS group between exterior running lights, the
    -- cluster and the media screen. Each still follows its own ADS supply.
    local runningLight = daily and (node == "runningFront" or node == "runningRear")
    local compound = key:match("^(dashboardCompounds%.dashboardCompound%(%d+%))")
    local screen = ADS_VehicleProfile.isCabScreenNode(node) or compound ~= nil
        or (daily and (node == "ic25MediaClock" or node == "ic25MediaOutside"))
    if compound ~= nil then
        local name = string.lower(xml:getString(compound .. "#name") or "")
        -- A digital cluster may share its compound file with a GPS terminal.
        if name:find("dashboard", 1, true) or name:find("apillar", 1, true) then screen = false end
    end
    local gauge = (kind == types.SLIDER or kind == types.ROT) and dashboard.valueType ~= nil
        and electricalGauges[dashboard.valueType.name] == true
    if not gauge and kind ~= types.TEXT and kind ~= types.NUMBER and kind ~= types.EMITTER
        and not (kind == types.VISIBILITY and (compound ~= nil or screen or dashboard.valueType ~= nil))
        and not (kind == types.MULTI_STATE and compound ~= nil) then return loaded end

    local field = runningLight and "runningLightGroup" or screen and "terminalGroup" or "instrumentGroup"
    local group = spec[field]
    if group == nil then
        local off = spec.instrumentsOff or (screen and not terminalUsesPanel(spec) and spec.cabTerminalOff)
        if runningLight then off = spec.signalLightsOff end
        group = {isActive = not off, entries = {}}
        spec[field] = group
    end
    table.insert(dashboard.groups, group)
    table.insert(group.entries, dashboard)
    return loaded
end

local function setDashboardGroup(vehicle, group, powered)
    if group == nil or group.isActive == powered then return end
    group.isActive = powered
    -- Group-only and event-driven entries otherwise retain their last image.
    vehicle:updateDashboards(group.entries, 0, true)
end

local function displayCut(voltage, limits, wasOff)
    return voltage <= limits.failV or (wasOff == true and voltage < limits.recoverV)
end

function M.refreshTerminalGroup(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec ~= nil and spec.terminalGroup ~= nil then
        local off = spec.instrumentsOff or (not terminalUsesPanel(spec) and spec.cabTerminalOff)
        setDashboardGroup(vehicle, spec.terminalGroup, not off)
    end
end

function M.syncDisplayPower(vehicle, snapshot, excluded)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or spec.systemVoltageV == nil then return end
    local C = ADS_Config.ELECTRICAL
    local instruments, terminal = spec.instrumentsOff, spec.cabTerminalOff
    -- The same voltage can describe two states inside the recovery band.
    -- Late joiners start with the server's last cutoff, then follow bus updates.
    if snapshot ~= nil then
        instruments, terminal = snapshot == 2, snapshot ~= 0
    end
    local panelOff = displayCut(spec.systemVoltageV, C.INSTRUMENT_POWER, instruments)
    local screenOff = panelOff or displayCut(spec.systemVoltageV, C.TERMINAL_POWER, terminal)
    if excluded ~= nil then
        setDashboardGroup(vehicle, spec.runningLightGroup, excluded or not spec.signalLightsOff)
    end
    if excluded ~= true and panelOff == (spec.instrumentsOff == true) and screenOff == (spec.cabTerminalOff == true) then return end
    if excluded or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        panelOff, screenOff = false, false
    end
    spec.instrumentsOff, spec.cabTerminalOff = panelOff, screenOff
    setDashboardGroup(vehicle, spec.instrumentGroup, not panelOff)
    M.refreshTerminalGroup(vehicle)
    -- Multiple solves may coalesce before a peer receives the voltage.
    -- Send the latch in the existing optional performance record on edges
    -- only, so a dip followed by partial recovery cannot be lost.
    if vehicle.isServer and spec.adsDirtyFlag_breakdowns ~= nil and excluded == nil then
        ADS_VehiclePerformance.raiseDirty(vehicle)
    end
end


-- Use the solved bus, including a generator or a connected donor. A battery
-- tester can still show open-circuit voltage when the vehicle bus is dead.
function M.syncEquipmentPower(vehicle, excluded)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or spec.systemVoltageV == nil then return end
    if excluded == nil and isExcluded(vehicle) then return end
    M.syncDisplayPower(vehicle, nil, excluded)
    local circuits = ADS_Config.ELECTRICAL.CONSUMERS
    local dark = not excluded and (spec.systemVoltageV <= circuits.LIGHTS.failV or spec.lightsBrownoutShed == true)
    -- DEAD_BATTERY may still own LIGHTS_FAILURE on the first powered
    -- solve. Keep the switches until its lifecycle permits the restore.
    if not excluded and not dark and spec.signalLightsOff and ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.resolveEffect ~= nil then
        dark = ADS_VehiclePerformance.resolveEffect(vehicle, "LIGHTS_FAILURE") ~= nil
    end
    local off = not excluded and spec.systemVoltageV <= circuits.CAB.failV
    if dark == (spec.signalLightsOff == true) and off == (spec.accessoriesOff == true) then return end
    if dark ~= (spec.signalLightsOff == true) then
        setSignalPower(vehicle, spec, dark)
        setDashboardGroup(vehicle, spec.runningLightGroup, not dark)
    end
    if off == (spec.accessoriesOff == true) then return end
    spec.accessoriesOff = off
    if vehicle.isClient and not ADS_Utils.isHeadlessServer() then
        local motor = vehicle.spec_motorized
        if motor ~= nil and motor.samples ~= nil and motor.samples.reverseDrive ~= nil then
            -- Motorized checks this threshold every frame. Suppress its own
            -- restart while the alarm is unpowered without detaching the sample.
            if off then
                spec.savedReverseThreshold = motor.reverseDriveThreshold
                motor.reverseDriveThreshold = math.huge
                g_soundManager:stopSample(motor.samples.reverseDrive)
            elseif spec.savedReverseThreshold ~= nil then
                motor.reverseDriveThreshold, spec.savedReverseThreshold = spec.savedReverseThreshold, nil
            end
        end
    end
    if off and vehicle.spec_honk ~= nil and vehicle.spec_honk.isPlaying then
        vehicle:playHonk(false, true)
    end
    if off then spec.hornStartedMs, spec.hornElapsedMs = nil, nil end
    local wipers = vehicle.spec_wipers
    if wipers ~= nil and wipers.hasWipers then
        for _, wiper in pairs(wipers.wipers) do
            local name = wiper.animName
            if off and vehicle:getIsAnimationPlaying(name) then
                wiper.adsPausedSpeed = vehicle:getAnimationSpeed(name)
                vehicle:stopAnimation(name, true)
                wiper.nextStartTime = nil
            elseif not off and wiper.adsPausedSpeed ~= nil then
                vehicle:playAnimation(name, wiper.adsPausedSpeed, vehicle:getAnimationTime(name), true)
                wiper.adsPausedSpeed = nil
            end
        end
    end
end

function M.onExclusionChanged(vehicle, excluded)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec._electricalSettledUntil = nil
    invalidateExternalSupply(spec)
    spec.hornStartedMs, spec.hornElapsedMs = nil, nil
    if excluded then
        -- Restore the switches even if the brownout effect is still active
        -- until the specialization reconciles its effect handlers.
        spec.lightsBrownoutShed, spec.lightsBrownoutMaskBackup = nil, nil
    elseif vehicle.isServer then
        spec._electricalSettledUntil = getMissionTimeMs()
        if vehicle.spec_honk ~= nil and vehicle.spec_honk.isPlaying then
            spec.hornStartedMs = spec._electricalSettledUntil
        end
    end
    M.syncEquipmentPower(vehicle, excluded)
end

local function switchedLight(field, saved)
    return function(self, superFunc, value, force, noEventSend)
        local spec = self.spec_AdvancedDamageSystem
        if spec ~= nil and spec.signalLightsOff and not spec.cuttingLights then
            -- Automatic brake/reverse requests can change while the bus is down.
            if saved == "savedBrake" or saved == "savedReverse" or (saved ~= nil and noEventSend and not self.isServer) then
                spec[saved] = value
            end
            return false
        end
        if self.isServer and saved ~= nil and not (spec ~= nil and spec.cuttingLights)
            and self.spec_lights[field] ~= value and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
            AdvancedDamageSystem.flushInactiveSimulation(self)
            if spec ~= nil and spec.signalLightsOff and not spec.cuttingLights then return false end
        end
        return superFunc(self, value, force, noEventSend)
    end
end

local function activeForLights(self, superFunc, ...)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and spec.signalLightsOff then return false end
    return superFunc(self, ...)
end

local function playHonk(self, superFunc, playing, noEventSend)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and not isExcluded(self) then
        if playing and spec.accessoriesOff then return end
        if self.isServer and self.spec_honk.isPlaying ~= playing then
            if playing then
                if AdvancedDamageSystem.flushInactiveSimulation ~= nil then AdvancedDamageSystem.flushInactiveSimulation(self) end
                if spec.accessoriesOff then return end
                spec.hornStartedMs = getMissionTimeMs()
            elseif spec.hornStartedMs ~= nil then
                spec.hornElapsedMs = (spec.hornElapsedMs or 0) + math.max(getMissionTimeMs() - spec.hornStartedMs, 0)
                spec.hornStartedMs = nil
            end
        end
    end
    return superFunc(self, playing, noEventSend)
end

local function activeForWipers(self, superFunc)
    local spec = self.spec_AdvancedDamageSystem
    return not (spec ~= nil and spec.accessoriesOff) and superFunc(self)
end

-- stopAnimation itself fires onFinishAnimation. At the end of a sweep FS
-- immediately asks for the return stroke, even if power just disappeared.
local function playPoweredAnimation(self, superFunc, name, speed, ...)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and spec.systemVoltageV ~= nil and self.spec_wipers ~= nil then
        local cab = ADS_Config.ELECTRICAL.CONSUMERS.CAB
        if (spec.accessoriesOff or spec.systemVoltageV < cab.degradeV) and not isExcluded(self) then
            for _, wiper in pairs(self.spec_wipers.wipers) do
                if wiper.animName == name then
                    if spec.accessoriesOff then return end
                    if speed ~= nil and wiper.adsPausedSpeed == nil then
                        speed = speed * math.clamp((spec.systemVoltageV - cab.failV) / (cab.degradeV - cab.failV),
                            ADS_Config.ELECTRICAL.WIPER_MIN_SPEED_FACTOR, 1)
                    end
                    break
                end
            end
        end
    end
    return superFunc(self, name, speed, ...)
end

function M.registerOverwrittenFunctions(vehicleType)
    local register = SpecializationUtil.registerOverwrittenFunction
    register(vehicleType, "loadDashboardFromXML", loadPoweredDashboard)
    register(vehicleType, "getIsActiveForLights", activeForLights)
    register(vehicleType, "getCanToggleLight", activeForLights)
    register(vehicleType, "setBeaconLightsVisibility", switchedLight("beaconLightsActive", "savedBeacon"))
    register(vehicleType, "setTurnLightState", switchedLight("turnLightState", "savedTurn"))
    register(vehicleType, "setBrakeLightsVisibility", switchedLight("brakeLightsVisibility", "savedBrake"))
    register(vehicleType, "setReverseLightsVisibility", switchedLight("reverseLightsVisibility", "savedReverse"))
    register(vehicleType, "setInteriorLightsVisibility", switchedLight("interiorLightsVisibility"))
    register(vehicleType, "playHonk", playHonk)
    register(vehicleType, "getIsActiveForWipers", activeForWipers)
    if vehicleType.functions ~= nil and vehicleType.functions.getIsActiveForWipers ~= nil then
        register(vehicleType, "playAnimation", playPoweredAnimation)
    end
end


-- ==========================================================
--                         REGISTRATION
-- ==========================================================

-- ----------------------------------------------------------
--                    VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "adsGetElectricalBusVoltage", M.getElectricalBusVoltage)
    SpecializationUtil.registerFunction(vehicleType, "adsSetElectricalConsumer", M.setElectricalConsumer)
    SpecializationUtil.registerFunction(vehicleType, "adsGetElectricalConsumerSupply", M.getElectricalConsumerSupply)
    SpecializationUtil.registerFunction(vehicleType, "updateBatterySystems", M.updateBatterySystems)
    SpecializationUtil.registerFunction(vehicleType, "updateBatteryChargingModel", M.updateBatteryChargingModel)
    SpecializationUtil.registerFunction(vehicleType, "establishExternalPowerConnection", M.establishExternalPowerConnection)
    SpecializationUtil.registerFunction(vehicleType, "clearExternalPowerConnection", M.clearExternalPowerConnection)
end
