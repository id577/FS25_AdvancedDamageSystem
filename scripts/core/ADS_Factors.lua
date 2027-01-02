-- A running engine needs an oil film even under negligible external load.
-- Maintenance attribution uses the same load floor and overload cap as wear.
-- Rear linkage and shaft grease deficits affect their own components only.
-- Split harvest profiles ignore stored work-unit grease even when all individual points are disabled.
-- PTO load compares nominal consumer demand with fixed engine power;
-- intensity rises quadratically from 75% to 100% and is capped at one.
-- Cooling demand is exclusive to the fan drive and follows actual fan speed,
-- including clutch engagement, drive condition and engine rpm, not the thermostat.
-- Engagement shock is a transient weighted event, consumed once per component;
-- its resource loss and stress are separate from hourly wear factors.
-- On seedMechanicalFan it applies PTO engagement shock; on other implements it is diagnostic only.
-- Soil entry is another one-shot event: 50% of nominal work speed is safe,
-- nominal speed gives full intensity, and automation skips the impact.
-- Only drill and planter openers, row units and tool bearings receive reduced
-- entry wear and stress. The frame and displayed shock keep the full intensity.
-- Work overspeed is continuous above 105% of nominal speed. Event peaks
-- stay visible in diagnostics only; they never extend the actual impact.
-- Reverse work drives wear on seedOpeners and seedRowUnits and remains diagnostic on plows/cultivators:
-- with ground contact (not work-area processing), its intensity rises quadratically
-- with reverse speed and caps at full intensity.
-- Drill and planter stone wear integrates sampled distance at the current speed.
-- Discrete hits remain the audio/display/tutorial signal and the wear source on other tools.
-- Implement debug entries show factors used by installed components or explicitly
-- enabled for diagnostics, even at zero intensity.
-- Hydraulic seeders query the carrier's oil using their own motor pressure;
-- coldHydraulicOil and hydraulicOverheat apply to seedHydraulicMeterDrive and seedHydraulicFan.
-- Mowers read native cut throughput independently of soil contact. Powered
-- units use their own work-unit grease but share implement drive-oil rules.
-- Moving without crop contact exposes attached mowers to transport vibration
-- and speed-related frame crack growth even with the cutting drive still on.
-- Attached mower cylinders use the tractor's working oil film only during
-- motion. A separate merger tank supplies the conveyors alone.
-- Header crop factors take the Cutter result rather than infer contact from
-- lowered geometry. Header motors and cylinders use their own reservoir
-- or the carrier's working oil film (shared UTTO or separate hydraulic oil).
-- Keep both drive contributions for maintenance attribution before taking
-- their maximum for the physical load.
-- A carried header reads the towing vehicle's existing chassis vibration
-- through its transport root without treating it as the working tractor.
-- Own-boom cold-oil exposure and loader grease deficit use the same 30-second
-- work window as loaderLubrication; no new equipment-load factor is added.
-- Detachable booms evaluate these same formulas with their own load and grease
-- and the carrier's hydraulic circuit and chassis vibration.
-- Boom and rear hitch assemblies read their own hydraulic load factors;
-- shared hydraulic components continue to use demand across the whole machine.
-- A loader carrying a suspended load can take shocks while driving after the
-- boom's work window expires. The grease timer still follows boom movement.
-- Parked frames have no active factors and leave newly queued events untouched.
-- Only their fixed factor IDs are shared. Each frame owns its values and events.
-- Overload and cranking durations recover with the full passive time step.
-- Operating exposure timers are vehicle diagnostics, independent of personal
-- tutorial history. Shock times and sequences are transient observations; readers
-- never clear the authoritative event or another reader's observation.
-- Native AI, Courseplay and AutoDrive skip player-controlled PTO angle,
-- engagement shock, stationary steering and repeated-cranking penalties.
-- They also skip lugging and cold engine, transmission, coolant and hydraulic-oil factors.
-- Ordinary starter-cycle wear and the other load factors remain active.
-- Glow plug overheating queues one impact per heating event. Poor injector
-- spray stresses installed glow plugs only while the diesel engine is running.
ADS_Factors = ADS_Factors or {}

local M = ADS_Factors

local function isPtoEngagementApplicable(capabilities)
    return capabilities ~= nil and capabilities.hasPtoInput == true
end

local function isReverseWorkApplicable(capabilities)
    return capabilities ~= nil and (capabilities.seeding ~= nil
        or capabilities.tillageProfile == "plow" or capabilities.tillageProfile == "cultivator")
end

local function hasSeederHydraulicMotor(capabilities)
    local seeding = capabilities ~= nil and capabilities.seeding or nil
    return seeding ~= nil and (seeding.fanDrive == "hydraulic" or seeding.meterDrive == "hydraulic")
end

local function shouldCollectDebugData()
    if ADS_Config ~= nil and ADS_Config.DEBUG == true then
        return true
    end
    if g_dedicatedServer ~= nil
        or (g_currentMission ~= nil and g_currentMission.missionDynamicInfo ~= nil) then
        return false
    end
    return true
end

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.FRAME_VERSION = 13
M.MAX_INTENSITY = ADS_Config.FACTORS.MAX_INTENSITY

M.DEFINITIONS = {
    { id = "engineLubricationDeficit",              abbreviation = "eLub",    group = "engine",      debugName = "Engine lubrication" },
    { id = "engineLoad",                            abbreviation = "eLoad",   group = "engine",      debugName = "Engine load" },
    { id = "lugging",                               abbreviation = "lug",     group = "drivetrain",  debugName = "Lugging" },
    { id = "airRestriction",                        abbreviation = "air",     group = "engine",      debugName = "Air restriction" },
    { id = "coldEngine",                            abbreviation = "eCold",   group = "engine",      debugName = "Cold engine" },
    { id = "engineOverheat",                        abbreviation = "eHot",    group = "thermal",     debugName = "Engine overheat" },
    { id = "transmissionLubricationStress",          abbreviation = "tLub",    group = "drivetrain",  debugName = "Transmission oil" },
    { id = "finalDriveLubricationStress",            abbreviation = "fdLub",   group = "drivetrain",  debugName = "Final drive oil" },
    { id = "pullOverload",                          abbreviation = "pull",    group = "drivetrain",  debugName = "Pull overload" },
    { id = "heavyTrailer",                          abbreviation = "trail",   group = "drivetrain",  debugName = "Heavy trailer" },
    { id = "wheelSlip",                             abbreviation = "slip",    group = "drivetrain",  debugName = "Wheel slip" },
    { id = "coldTransmission",                      abbreviation = "tCold",   group = "drivetrain",  debugName = "Cold transmission" },
    { id = "transmissionOverheat",                  abbreviation = "tHot",    group = "drivetrain",  debugName = "Transmission heat" },
    { id = "hydraulicLubricationDeficit",            abbreviation = "hLub",    group = "hydraulics",  debugName = "Hydraulic oil" },
    { id = "coldHydraulicOil",                      abbreviation = "hCold",   group = "hydraulics",  debugName = "Cold hydraulic oil", domain = "shared",
        isDiagnosticApplicable = hasSeederHydraulicMotor },
    { id = "heavyLift",                             abbreviation = "lift",    group = "hydraulics",  debugName = "Hydraulic pressure" },
    { id = "hydraulicShock",                        abbreviation = "hShk",    group = "hydraulics",  debugName = "Hydraulic shock" },
    { id = "hydraulicCavitation",                   abbreviation = "hCav",    group = "hydraulics",  debugName = "Pump cavitation" },
    { id = "hydraulicDryRun",                       abbreviation = "hDry",    group = "hydraulics",  debugName = "Pump running dry" },
    { id = "hydraulicOverheat",                     abbreviation = "hHot",    group = "hydraulics",  debugName = "Hydraulic oil heat", domain = "shared",
        isDiagnosticApplicable = hasSeederHydraulicMotor },
    { id = "vibration",                             abbreviation = "vib",     group = "chassis",     debugName = "Vibration" },
    { id = "ptoSharpAngle",                         abbreviation = "ptoAng",  group = "drivetrain",  debugName = "PTO angle" },
    { id = "ptoLoad",                               abbreviation = "ptoLoad", group = "drivetrain",  debugName = g_i18n ~= nil and g_i18n:getText("ads_factor_pto_load") or "PTO load" },
    { id = "ptoEngagementShock",                    abbreviation = "ptoShock", group = "drivetrain", debugName = g_i18n ~= nil and g_i18n:getText("ads_factor_pto_engagement_shock") or "PTO engagement", isEvent = true, domain = "shared",
        isDiagnosticApplicable = isPtoEngagementApplicable },
    { id = "ptoGreaseDeficit",                      abbreviation = "pGrs",    group = "drivetrain",  debugName = "PTO shaft grease" },
    { id = "hitchGreaseDeficit",                    abbreviation = "hGrs",    group = "hydraulics",  debugName = "Hitch grease" },
    { id = "coolingDemand",                         abbreviation = "cool",    group = "cooling",     debugName = g_i18n ~= nil and g_i18n:getText("ads_factor_cooling_fan_speed") or "Cooling fan speed" },
    { id = "coolantQualityDeficit",                 abbreviation = "coolQ",   group = "cooling",     debugName = "Coolant quality" },
    { id = "coolantLevelDeficit",                   abbreviation = "coolL",   group = "cooling",     debugName = "Coolant level" },
    { id = "coldCoolantLoad",                       abbreviation = "cCold",   group = "thermal",     debugName = "Cold coolant load" },
    { id = "alternatorLoad",                       abbreviation = "alt",     group = "electrical",  debugName = "Alternator load" },
    { id = "weatherExposure",                       abbreviation = "weath",   group = "environment", debugName = "Weather exposure" },
    { id = "cranking",                              abbreviation = "crank",   group = "electrical",  debugName = "Cranking" },
    { id = "glowOverheat",                          abbreviation = "glowHot", group = "electrical",  debugName = g_i18n ~= nil and g_i18n:getText("ads_factor_glow_overheat") or "Glow plug overheating",
        isEvent = true, diagnosticComponent = "glowPlugSet" },
    { id = "glowInjectorStress",                    abbreviation = "glowInj", group = "fuel",        debugName = g_i18n ~= nil and g_i18n:getText("ads_factor_glow_injector_stress") or "Injector spray on glow plugs",
        diagnosticComponent = "glowPlugSet" },
    { id = "intakeOverheat",                        abbreviation = "intHot",  group = "electrical",  debugName = g_i18n ~= nil and g_i18n:getText("ads_factor_intake_overheat") or "Intake heater overheating",
        isEvent = true, diagnosticComponent = "intakeAirHeater" },
    { id = "brakeLoad",                             abbreviation = "brake",   group = "chassis",     debugName = "Brake load" },
    { id = "steeringLoad",                          abbreviation = "steer",   group = "chassis",     debugName = "Steering load" },
    { id = "steeringAxleGreaseDeficit",             abbreviation = "saGrs",   group = "chassis",     debugName = "Steering grease" },
    { id = "lowFuelStarvation",                     abbreviation = "fuelLo",  group = "fuel",        debugName = "Low fuel" },
    { id = "coldFuel",                              abbreviation = "fCold",   group = "fuel",        debugName = "Cold fuel" },
    { id = "engineDeposits",                        abbreviation = "depos",   group = "engine",      debugName = "Engine deposits" },
    { id = "highFuelDemand",                        abbreviation = "fuelHi",  group = "fuel",        debugName = "Fuel demand" },
    { id = "fuelFilterRestriction",                 abbreviation = "fFilt",   group = "fuel",        debugName = "Fuel filter" },
    { id = "wetCrop",                               abbreviation = "wet",     group = "workprocess", debugName = "Wet crop", domain = "shared" },
    { id = "workUnitLubricationDeficit",            abbreviation = "wGrs",    group = "workprocess", debugName = "Work-unit grease",
        displayConsumableKey = "workUnitLubrication" },
    { id = "loaderLubricationDeficit",              abbreviation = "lGrs",    group = "hydraulics",  debugName = g_i18n ~= nil and g_i18n:getText("ads_factor_loader_lubrication_deficit") or "Loader grease deficit" },
    { id = "implementStoneImpact",                  abbreviation = "STN",     group = "implement",   debugName = "Stone Impact", domain = "implement", isEvent = true },
    { id = "implementTurnInSoil",                   abbreviation = "TRN",     group = "implement",   debugName = "Turn in Soil", domain = "implement" },
    { id = "implementEntryShock",                   abbreviation = "ENT",     group = "implement",   debugName = "Soil Entry Shock", domain = "implement", isEvent = true },
    { id = "implementWorkOverspeed",                abbreviation = "OSP",     group = "implement",   debugName = "Work Overspeed", domain = "implement" },
    { id = "implementWetSoil",                      abbreviation = "WET",     group = "implement",   debugName = "Wet Soil", domain = "implement" },
    { id = "implementFrozenSoil",                   abbreviation = "FRZ",     group = "implement",   debugName = "Frozen Soil", domain = "implement" },
    { id = "implementHardSurfaceDrag",              abbreviation = "PAV",     group = "implement",   debugName = "Hard Surface Drag", domain = "implement" },
    { id = "implementVibration",                    abbreviation = "VIB",     group = "implement",   debugName = "Transport Vibration", domain = "implement" },
    { id = "implementTransportSpeed",               abbreviation = "TSP",     group = "implement",   debugName = "Transport Speed", domain = "implement" },
    { id = "implementJointGreaseDeficit",           abbreviation = "iJnt",    group = "implement",   debugName = "Joint grease", domain = "implement",
        displayConsumableKey = "implementJointLubrication" },
    { id = "implementBearingGreaseDeficit",         abbreviation = "iBrg",    group = "implement",   debugName = "Bearing grease", domain = "implement",
        displayConsumableKey = "implementBearingLubrication" },
    { id = "implementChainGreaseDeficit",           abbreviation = "iChn",    group = "implement",   debugName = "Chain grease", domain = "implement",
        displayConsumableKey = "implementChainLubrication" },
    { id = "implementLooseFasteners",               abbreviation = "iFst",    group = "implement",   debugName = "Loose fasteners", domain = "implement",
        displayConsumableKey = "implementFasteners" },
    { id = "gearOilLubricationDeficit",              abbreviation = "gOil",    group = "implement",   debugName = "Gear oil lubrication",
        domain = "implement", displayConsumableKey = "gearOil" },
    { id = "mowerMergerHydraulicLubricationDeficit", abbreviation = "mmOil", group = "implement", debugName = "Merger hydraulic oil lubrication",
        domain = "implement", isDiagnosticApplicable = function(caps)
            return caps ~= nil and caps.mower ~= nil and caps.mower.hasOwnHydraulicDrive
        end },
    { id = "headerDriveHydraulicLubricationDeficit", abbreviation = "hdOil",   group = "implement",   debugName = "Header motor oil lubrication",
        domain = "implement", isDiagnosticApplicable = function(caps)
            return caps ~= nil and caps.header ~= nil and (caps.header.hasHydraulicDrive or caps.header.hasOwnHydraulicDrive)
        end },
    -- Keep the original factor ID for existing component stress histories.
    { id = "headerCylinderHydraulicLubricationDeficit", abbreviation = "hcOil", group = "implement",  debugName = "Cylinder oil lubrication",
        domain = "implement", isDiagnosticApplicable = function(caps)
            return caps ~= nil and (caps.header ~= nil or caps.mower ~= nil) and caps.hasHydraulicCylinders == true
        end },
    { id = "implementReverseWork",                  abbreviation = "REV",     group = "implement",   debugName = "Reverse Work", domain = "implement",
        isDiagnosticApplicable = isReverseWorkApplicable },
    { id = "harvestDriveLubricationDeficit", abbreviation = "hDrv", group = "workprocess", debugName = "Harvest drive grease",
        displayConsumableKey = "harvestDriveLubrication" },
    { id = "harvestProcessingLubricationDeficit", abbreviation = "hPrc", group = "workprocess", debugName = "Harvest processing grease",
        displayConsumableKey = "harvestProcessingLubrication" },
    { id = "harvestUnloadingLubricationDeficit", abbreviation = "hOut", group = "workprocess", debugName = "Harvest unloading grease",
        displayConsumableKey = "harvestUnloadingLubrication" }
}

M.DIAGNOSTIC_FORMULAS = {
    engineLubricationDeficit = "I = linearBelow(engine lubrication) x max(dynamic motor load, minimum running load)",
    engineLoad = "I = quadraticAbove(dynamic motor load)",
    lugging = "I = quadraticAbove(dynamic load - RPM ratio), zero under automation",
    airRestriction = "I = linearBelow(engine air supply) x dynamic motor load",
    coldEngine = "I = quadraticBelow(engine temperature) x quadraticAbove(RPM ratio)",
    engineOverheat = "I = overheat severity x (minimum load influence + dynamic-load severity)",
    transmissionLubricationStress = "I = transmission-oil deficit x combined load/RPM/slip influence",
    finalDriveLubricationStress = "I = final-drive oil deficit x combined load/RPM/speed/slip influence",
    pullOverload = "I = overload timer / full-effect time x dynamic motor load",
    heavyTrailer = "I = quadraticBelow(hp per tonne) x quadraticAbove(dynamic motor load)",
    wheelSlip = "I = slip severity x ground friction^exponent x dynamic motor load",
    coldTransmission = "I = quadraticBelow(transmission temperature) x quadraticAbove(RPM ratio)",
    transmissionOverheat = "I = heat severity x combined dynamic-load/RPM/slip influence",
    hydraulicLubricationDeficit = "I = linearBelow(transmission-hydraulic oil level)",
    coldHydraulicOil = "I = min(quadraticAbove(oil viscosity ratio), 1) x work pressure / relief; without the simulation cold-oil severity x operating-mass influence",
    heavyLift = "I = quadraticAbove(work pressure / relief pressure); without the simulation quadraticAbove(lifted mass / vehicle mass)",
    hydraulicOverheat = "I = min(quadraticAbove(hydraulic oil temperature, circuit thresholds), 1) x max(work pressure / relief, minimum)",
    hydraulicCavitation = "I = linearAbove(pump suction loss from air and filter) x pump displacement share",
    hydraulicDryRun = "I = (oil level below the empty level, 0..1 to the dry level)^2 x max(RPM ratio, minimum)",
    hydraulicShock = "I = quadraticAbove(smoothed vibration) x linearAbove(held load / lifting capacity), zero under automation",
    vibration = "I = quadraticAbove(smoothed vibration) x field multiplier",
    ptoSharpAngle = "I = PTO-angle severity x combined load/RPM influence",
    ptoLoad = "I = min(quadraticAbove(PTO demand / fixed engine power), 1), without virtual scaling",
    ptoEngagementShock = "Event I = clamp(((pre-engagement RPM ratio - 0.60) / 0.40)^2, 0, 1), zero below threshold",
    hitchGreaseDeficit = "I = linearBelow(hitch grease level)",
    ptoGreaseDeficit = "I = linearBelow(PTO shaft grease level)",
    coolingDemand = "I = quadraticAbove(normalized cooling fan speed)",
    coolantQualityDeficit = "I = linearBelow(coolant quality)",
    coolantLevelDeficit = "I = linearBelow(coolant level)",
    coldCoolantLoad = "I = cold-coolant severity x RPM influence, zero under automation",
    alternatorLoad = "I = quadraticAbove(alternator output ratio vs RPM threshold)",
    weatherExposure = "I = configured intensity for current rain/snow/hail exposure",
    cranking = "I = max((cranking timer - safe duration) / full-effect excess duration, 0)^2",
    glowOverheat = "Event I = repeated-heating intensity (0..1)",
    glowInjectorStress = "I = max(quadratic injector wear severity, linear injector failure severity) x engine load influence",
    intakeOverheat = "Event I = repeated-heating intensity (0..1)",
    brakeLoad = "I = mass severity x speed severity x brake-pedal severity",
    steeringLoad = "I = low-speed severity x steering rate x ground-friction severity",
    steeringAxleGreaseDeficit = "I = linearBelow(steering-axle grease level)",
    lowFuelStarvation = "I = low-fuel severity x dynamic-load influence",
    coldFuel = "I = cold-fuel severity x dynamic-load influence",
    engineDeposits = "I = engine deposit level",
    highFuelDemand = "I = quadraticAbove(smoothed fuel-usage ratio)",
    fuelFilterRestriction = "I = filter-clogging severity x fuel-usage influence",
    wetCrop = "I = harvesting state x configured weather intensity",
    workUnitLubricationDeficit = "I = linearBelow(work-unit grease level)",
    harvestDriveLubricationDeficit = "I = linearBelow(harvest drive grease level)",
    harvestProcessingLubricationDeficit = "I = linearBelow(harvest processing grease level)",
    harvestUnloadingLubricationDeficit = "I = linearBelow(harvest unloading grease level)",
    loaderLubricationDeficit = "I = loader work window x linearBelow(loader grease level)",
    implementStoneImpact = "Event I = weight(lvl: 0/0.25/0.60/1.00) * clamp(spd / 15, 0, 1)",
    implementTurnInSoil = "quadraticAbove(curv, 1.6, 6.0) * depthK * dirK * (0.70 + 0.30 * clamp(spd / 12, 0, 1))",
    implementReverseWork = "I = min((reverseSpeed / fullSpeed)^2, 1) for an attached, lowered soil tool with active ground reference; otherwise 0",
    implementEntryShock = "Event I = quadraticAbove(speed / rawSpeedLimit, 0.50, 1.00), clamped to 1, zero under AI/automation",
    implementWorkOverspeed = "I = quadraticAbove(speed / rawSpeedLimit, 1.05, 1.50)",
    implementWetSoil = "I = quadraticAbove(groundWetness, 0.20, 1.00)",
    implementFrozenSoil = "I = quadraticBelow(ambientTemp, 0.0, -6.0)",
    implementHardSurfaceDrag = "I = linearAbove(speed, 1.0, 10.0) on paved surface",
    implementVibration = "I = carrier vibration during transport, including mowers moving without cutting",
    implementTransportSpeed = "I = quadraticAbove(speed, 15, 50) during attached transport, including empty cutting passes",
    implementJointGreaseDeficit = "I = linearBelow(implement-joint grease level)",
    implementBearingGreaseDeficit = "I = linearBelow(implement-bearing grease level)",
    implementChainGreaseDeficit = "I = quadraticBelow(chain grease level)",
    implementLooseFasteners = "I = linearBelow(implement fastener tightness level)"
}

M.FACTOR_ALIASES = {
    transmissionHydraulicLubricationDeficit = "transmissionLubricationStress",
    -- Compatibility alias for external callers that used the former, misleading name.
    idleDeposit = "engineDeposits"
}

M.DEFINITIONS_BY_ID = {}
for index, definition in ipairs(M.DEFINITIONS) do
    definition.order = index
    M.DEFINITIONS_BY_ID[definition.id] = definition
end
for aliasId, factorId in pairs(M.FACTOR_ALIASES) do
    M.DEFINITIONS_BY_ID[aliasId] = M.DEFINITIONS_BY_ID[factorId]
end

-- ==========================================================
--                           HELPERS
-- ==========================================================

local function sanitizeNumber(value, defaultValue, minimum, maximum)
    if AdvancedDamageSystem ~= nil and AdvancedDamageSystem.sanitizeNumber ~= nil then
        return AdvancedDamageSystem.sanitizeNumber(value, defaultValue, minimum, maximum)
    end

    local result = tonumber(value)
    if result == nil or result ~= result or result == math.huge or result == -math.huge then
        result = tonumber(defaultValue) or 0
    end
    if minimum ~= nil then
        result = math.max(result, minimum)
    end
    if maximum ~= nil then
        result = math.min(result, maximum)
    end
    return result
end

local function getSimulationTime()
    return (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
end

local function getEventPeakHoldMs()
    return sanitizeNumber(
        ADS_Config ~= nil and ADS_Config.FACTORS ~= nil and ADS_Config.FACTORS.EVENT_PEAK_HOLD_MS,
        3000,
        0
    )
end

local function getNestedNumber(root, firstKey, secondKey, fieldKey, defaultValue)
    local first = type(root) == "table" and root[firstKey] or nil
    local second = type(first) == "table" and first[secondKey] or nil
    local value = type(second) == "table" and second[fieldKey] or nil
    return sanitizeNumber(value, defaultValue)
end

local function quadraticAbove(value, threshold, referenceValue)
    value = sanitizeNumber(value, 0)
    threshold = sanitizeNumber(threshold, 0)
    referenceValue = sanitizeNumber(referenceValue, threshold + 1)
    if value <= threshold then
        return 0
    end

    local span = math.max(referenceValue - threshold, 0.0001)
    local ratio = (value - threshold) / span
    return ratio * ratio
end

local function quadraticBelow(value, threshold, referenceValue)
    value = sanitizeNumber(value, threshold)
    threshold = sanitizeNumber(threshold, 0)
    referenceValue = sanitizeNumber(referenceValue, threshold - 1)
    if value >= threshold then
        return 0
    end

    local span = math.max(threshold - referenceValue, 0.0001)
    local ratio = (threshold - value) / span
    return ratio * ratio
end

local function linearAbove(value, threshold, referenceValue)
    value = sanitizeNumber(value, 0)
    threshold = sanitizeNumber(threshold, 0)
    referenceValue = sanitizeNumber(referenceValue, threshold + 1)
    if value <= threshold then
        return 0
    end

    local span = math.max(referenceValue - threshold, 0.0001)
    return math.min((value - threshold) / span, 1.0)
end

local function linearBelow(value, threshold, referenceValue)
    value = sanitizeNumber(value, threshold)
    threshold = sanitizeNumber(threshold, 0)
    referenceValue = sanitizeNumber(referenceValue, threshold - 1)
    if value >= threshold then
        return 0
    end

    local span = math.max(threshold - referenceValue, 0.0001)
    return math.min((threshold - value) / span, 1.0)
end

-- Static severity for a draft level, before the operating conditions gate wear.
function M.getDeficitIntensity(level, threshold, full, quadratic)
    local curve = quadratic and quadraticBelow or linearBelow
    return math.min(curve(level, threshold, full), ADS_Config.FACTORS.MAX_INTENSITY)
end

local function smoothstep(x)
    x = math.clamp(x, 0, 1)
    return x * x * (3 - 2 * x)
end

local function approach(currentValue, targetValue, delta)
    currentValue = sanitizeNumber(currentValue, 0, 0)
    targetValue = sanitizeNumber(targetValue, 0, 0)
    delta = sanitizeNumber(delta, 0, 0)

    if currentValue < targetValue then
        return math.min(currentValue + delta, targetValue)
    end
    return math.max(currentValue - delta, targetValue)
end

local function setFactor(frame, factorId, value)
    frame.values[factorId] = math.clamp(
        sanitizeNumber(value, 0, 0),
        0,
        M.MAX_INTENSITY
    )
end

local function getWeatherIntensity(spec)
    if spec.isUnderRoof == true or ADS_Main == nil then
        return 0
    end

    local weatherExposureC = ADS_Config.FACTORS.WEATHER_EXPOSURE
    local weatherType = ADS_Main.currentWeather
    if WeatherType ~= nil and weatherType == WeatherType.RAIN then
        return sanitizeNumber(weatherExposureC.RAIN_INTENSITY, 1.0, 0)
    elseif WeatherType ~= nil and weatherType == WeatherType.SNOW then
        return sanitizeNumber(weatherExposureC.SNOW_INTENSITY, 0.75, 0)
    elseif WeatherType ~= nil and (
            (WeatherType.HAIL ~= nil and weatherType == WeatherType.HAIL)
            or (WeatherType.HALL ~= nil and weatherType == WeatherType.HALL)
        ) then
        return sanitizeNumber(weatherExposureC.HAIL_INTENSITY, 1.0, 0)
    end

    return 0
end

local function getAlternatorLoad(vehicle, rpmRatio)
    if vehicle == nil or vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() then
        return 0
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0
    end

    local alternatorLoadC = ADS_Config.FACTORS.ALTERNATOR_LOAD
    local currentMaxOutput = sanitizeNumber(spec.iAltRaw, 0, 0)
    if currentMaxOutput <= 0.001 then
        currentMaxOutput = math.max(
            ADS_Electrical ~= nil and ADS_Electrical.getNominalAlternatorCurrent ~= nil
                and ADS_Electrical.getNominalAlternatorCurrent(vehicle)
                or sanitizeNumber(ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT, 100, 0),
            0.001
        )
    end
    local outputRatio = math.clamp(sanitizeNumber(spec.iAltAvail, 0, 0) / currentMaxOutput, 0, 1)

    if rpmRatio == nil then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local lastRpm = motor ~= nil and motor.getLastModulatedMotorRpm ~= nil
            and sanitizeNumber(motor:getLastModulatedMotorRpm(), 0, 0)
            or 0
        local maxRpm = motor ~= nil and sanitizeNumber(motor.maxRpm, 0, 0) or 0
        rpmRatio = maxRpm > 0 and (lastRpm / maxRpm) or 0
    end

    local idleThreshold = sanitizeNumber(alternatorLoadC.IDLE_OUTPUT_RATIO_THRESHOLD, 0.75)
    local ratedThreshold = sanitizeNumber(alternatorLoadC.RATED_OUTPUT_RATIO_THRESHOLD, 0.90)
    local idleRpm = sanitizeNumber(alternatorLoadC.IDLE_RPM_RATIO, 0.30)
    local ratedRpm = sanitizeNumber(alternatorLoadC.RATED_RPM_RATIO, 0.70)
    local ratedScale = sanitizeNumber(alternatorLoadC.RATED_LOAD_SCALE, 0.50)

    rpmRatio = math.clamp(sanitizeNumber(rpmRatio, 0, 0, 1), 0, 1)
    local rpmT = math.clamp((rpmRatio - idleRpm) / math.max(ratedRpm - idleRpm, 0.001), 0, 1)
    local smoothedRpmT = smoothstep(rpmT)
    local threshold = idleThreshold + (ratedThreshold - idleThreshold) * smoothedRpmT
    local coolingScale = 1.0 + (ratedScale - 1.0) * smoothedRpmT

    local baseLoad = quadraticAbove(
        outputRatio,
        threshold,
        sanitizeNumber(alternatorLoadC.FULL_EFFECT_OUTPUT_RATIO, 1.0)
    )

    return math.min(baseLoad * coolingScale, 1.0)
end

local function getFactorSpec(vehicle)
    if vehicle == nil then
        return nil, nil
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.spec_AdvancedDamageSystem, "motorized"
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return vehicle.spec_AdvancedDamageSystemImplement, "implement"
    end
    return nil, nil
end

local function getVehicleDomain(vehicle)
    local spec, domain = getFactorSpec(vehicle)
    local capabilities = domain == "implement" and spec.implementCapabilities or nil
    if capabilities ~= nil and capabilities.isTractorFrontLoader == true then
        return "frontLoader"
    end
    return domain
end

local function definitionMatchesDomain(definition, domain, capabilities)
    if definition == nil then
        return false
    end
    if domain == nil then
        return true
    end
    if domain == "frontLoader" then
        local equipment = ADS_Config.COMPONENTS.WORK_EQUIPMENT
        return equipment.HYDRAULIC_CYLINDERS.WEAR_FACTORS[definition.id] ~= nil
            or equipment.PINS_BUSHINGS.WEAR_FACTORS[definition.id] ~= nil
            or (definition.domain == "shared" and definition.isDiagnosticApplicable ~= nil
                and definition.isDiagnosticApplicable(capabilities))
    end
    local defDomain = definition.domain or "motorized"
    return defDomain == "shared" or defDomain == domain
end

-- Motorized and ordinary implement membership is fixed by the definitions.
-- Keep registry order, and rebuild after a registry replacement, addition or removal.
local parkedFactorIds = {}
local function getParkedFactorIds(domain)
    local ids = parkedFactorIds[domain]
    if ids == nil or ids.source ~= M.DEFINITIONS or ids.sourceCount ~= #M.DEFINITIONS then
        ids = {source = M.DEFINITIONS, sourceCount = #M.DEFINITIONS}
        for _, definition in ipairs(M.DEFINITIONS) do
            if definitionMatchesDomain(definition, domain) then
                ids[#ids + 1] = definition.id
            end
        end
        parkedFactorIds[domain] = ids
    end
    return ids
end

local function createEmptyValues(domain, capabilities, parked)
    local values = {}
    if parked and (domain == "motorized" or domain == "implement") then
        local ids = getParkedFactorIds(domain)
        for i = 1, #ids do
            values[ids[i]] = 0
        end
    else
        -- Front loader membership also depends on live equipment and capabilities.
        for _, definition in ipairs(M.DEFINITIONS) do
            if definitionMatchesDomain(definition, domain, capabilities) then
                values[definition.id] = 0
            end
        end
    end
    for aliasId, factorId in pairs(M.FACTOR_ALIASES) do
        if definitionMatchesDomain(M.DEFINITIONS_BY_ID[factorId], domain, capabilities) then
            values[aliasId] = 0
        end
    end
    return values
end

local function createRuntimeState(domain)
    if domain == "implement" then
        return {
            pendingEvents = {},
            pendingEventImpacts = {},
            eventDisplayPeaks = {}
        }
    end
    return {
        pullOverloadTimer = 0,
        crankingTimer = 0,
        pendingEvents = {},
        pendingEventImpacts = {},
        eventDisplayPeaks = {},
        ptoEngagementTrackingReady = false
    }
end

local function ensureRuntimeState(spec, domain)
    if type(spec.factorRuntime) ~= "table" then
        spec.factorRuntime = createRuntimeState(domain)
    end

    if domain == "implement" then
        spec.factorRuntime.pendingEvents = type(spec.factorRuntime.pendingEvents) == "table"
            and spec.factorRuntime.pendingEvents
            or {}
        spec.factorRuntime.pendingEventImpacts = type(spec.factorRuntime.pendingEventImpacts) == "table"
            and spec.factorRuntime.pendingEventImpacts
            or {}
        spec.factorRuntime.eventDisplayPeaks = type(spec.factorRuntime.eventDisplayPeaks) == "table"
            and spec.factorRuntime.eventDisplayPeaks
            or {}
        return spec.factorRuntime
    end

    spec.factorRuntime.pullOverloadTimer = sanitizeNumber(spec.factorRuntime.pullOverloadTimer, 0, 0, 3600)
    spec.factorRuntime.crankingTimer = sanitizeNumber(spec.factorRuntime.crankingTimer, 0, 0, 60)
    spec.factorRuntime.pendingEvents = type(spec.factorRuntime.pendingEvents) == "table"
        and spec.factorRuntime.pendingEvents
        or {}
    spec.factorRuntime.pendingEventImpacts = type(spec.factorRuntime.pendingEventImpacts) == "table"
        and spec.factorRuntime.pendingEventImpacts or {}
    spec.factorRuntime.eventDisplayPeaks = type(spec.factorRuntime.eventDisplayPeaks) == "table"
        and spec.factorRuntime.eventDisplayPeaks
        or {}
    return spec.factorRuntime
end

local function recordEventDisplayPeak(runtime, eventId, intensity, now)
    if type(runtime) ~= "table" or eventId == nil then
        return
    end

    runtime.eventDisplayPeaks = type(runtime.eventDisplayPeaks) == "table"
        and runtime.eventDisplayPeaks
        or {}
    local holdMs = getEventPeakHoldMs()
    local resolvedIntensity = math.clamp(sanitizeNumber(intensity, 0, 0), 0, M.MAX_INTENSITY)
    local currentTime = now ~= nil and sanitizeNumber(now, getSimulationTime()) or getSimulationTime()
    local existing = runtime.eventDisplayPeaks[eventId]

    if holdMs <= 0 then
        runtime.eventDisplayPeaks[eventId] = nil
        return
    end
    if resolvedIntensity <= 0 then
        if type(existing) == "table" and currentTime >= (tonumber(existing.expiresAt) or 0) then
            runtime.eventDisplayPeaks[eventId] = nil
        end
        return
    end

    local heldIntensity = resolvedIntensity
    if type(existing) == "table" and currentTime < (tonumber(existing.expiresAt) or 0) then
        heldIntensity = math.max(sanitizeNumber(existing.intensity, 0, 0), resolvedIntensity)
    end
    runtime.eventDisplayPeaks[eventId] = {
        intensity = heldIntensity,
        expiresAt = currentTime + holdMs
    }
end

local function getEventDisplayPeak(spec, eventId, now)
    local runtime = spec ~= nil and spec.factorRuntime or nil
    local peaks = type(runtime) == "table" and runtime.eventDisplayPeaks or nil
    local peak = type(peaks) == "table" and eventId ~= nil and peaks[eventId] or nil
    if type(peak) ~= "table" then
        return 0
    end

    local currentTime = now ~= nil and sanitizeNumber(now, getSimulationTime()) or getSimulationTime()
    if currentTime >= (tonumber(peak.expiresAt) or 0) then
        peaks[eventId] = nil
        return 0
    end

    local heldIntensity = math.clamp(sanitizeNumber(peak.intensity, 0, 0), 0, M.MAX_INTENSITY)
    if heldIntensity <= 0 then
        peaks[eventId] = nil
        return 0
    end
    return heldIntensity
end

local function isAutomationActive(vehicle)
    if vehicle == nil then return false end
    if vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true then return true end
    if vehicle.getIsCpActive ~= nil and vehicle:getIsCpActive() == true then return true end
    local stateModule = vehicle.ad ~= nil and vehicle.ad.stateModule or nil
    return stateModule ~= nil and stateModule.isActive ~= nil and stateModule:isActive() == true
end

local function getHydraulicLubricationLevel(vehicle, spec)
    -- Oil film of the working circuit: separate hydraulic oil or shared UTTO.
    return sanitizeNumber(ADS_Consumables ~= nil and ADS_Consumables.getHydraulicOilKey ~= nil
        and ADS_Consumables.getHydraulicOilKey(vehicle) == "hydraulicOil"
        and spec.hydraulicLubricationLevel or spec.transmissionHydraulicLubricationLevel, 1, 0, 1)
end

local function buildContext(vehicle, dt, ptoLoadData)
    local spec = vehicle.spec_AdvancedDamageSystem
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local dynamicMotorLoad = sanitizeNumber(spec.dynamicMotorLoad, 0, 0, 2)
    local cavitationLoss, cavitationShare = nil, 0
    local dryness, dryRpmRatio = nil, 0
    local hydraulicState = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState(vehicle) or nil
    if ADS_Hydraulic ~= nil then cavitationLoss, cavitationShare = ADS_Hydraulic.getCavitation(vehicle) end
    if ADS_Hydraulic ~= nil and ADS_Hydraulic.getDryRun ~= nil then
        dryness, dryRpmRatio = ADS_Hydraulic.getDryRun(vehicle)
    end
    local lastRpm = motor ~= nil and motor.getLastModulatedMotorRpm ~= nil
        and sanitizeNumber(motor:getLastModulatedMotorRpm(), 0, 0)
        or 0
    local maxRpm = motor ~= nil and sanitizeNumber(motor.maxRpm, 0, 0) or 0
    local rpmRatio = maxRpm > 0 and lastRpm / maxRpm or 0
    local brakeState = spec.chassisBrakeState or {}
    local fuelState = spec.fuelState or {}
    local vibState = spec.chassisVibState or {}
    local steerState = spec.chassisSteerState or {}
    local capabilities = spec.adsVehicleCapabilities or {}
    local isTruck = AdvancedDamageSystem.getVehicleCapability ~= nil
        and AdvancedDamageSystem.getVehicleCapability(vehicle, "usesTruckMassModel") == true
    local trailerMass = sanitizeNumber(brakeState.trailerMass, 0, 0)
    local hpTrailerMassRatio = sanitizeNumber(brakeState.hpTrailerMassRatio or brakeState.hpMassRatio, 100, 0)
    local hpGrossMassRatio = sanitizeNumber(brakeState.hpGrossMassRatio, 100, 0)
    ptoLoadData = ptoLoadData or (ADS_VehicleState ~= nil and ADS_VehicleState.getPtoLoadData ~= nil
        and ADS_VehicleState.getPtoLoadData(vehicle)) or {}

    return {
        dtSeconds = sanitizeNumber(dt, 0, 0) / 1000,
        isMotorStarted = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true,
        isElectric = capabilities.isElectricVehicle == true,
        isAIActive = vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true,
        isAutomationActive = isAutomationActive(vehicle),
        isTruck = isTruck,
        dynamicMotorLoad = dynamicMotorLoad,
        rpmRatio = rpmRatio,
        speed = vehicle.getLastSpeed ~= nil and sanitizeNumber(vehicle:getLastSpeed(), 0, 0) or 0,
        totalMass = vehicle.getTotalMass ~= nil and sanitizeNumber(vehicle:getTotalMass(true), 0, 0) or 0,
        trailerMass = trailerMass,
        hpMassRatio = isTruck and hpGrossMassRatio or hpTrailerMassRatio,
        engineTemperature = sanitizeNumber(spec.engineTemperature, 20, -100, 250),
        transmissionTemperature = sanitizeNumber(spec.transmissionTemperature, 20, -100, 250),
        -- Oil of the work hydraulics without the simulation: the separate node or the transmission.
        workHydraulicOilTemperature = sanitizeNumber(spec.hydraulicOilTemperature or spec.transmissionTemperature,
            20, -100, 250),
        coolingFanSpeed = sanitizeNumber(ADS_Thermal.getCoolingFanSpeed(vehicle), 0, 0, 1),
        engineLubricationLevel = sanitizeNumber(spec.engineLubricationLevel, 1, 0, 1),
        transmissionHydraulicLubricationLevel = sanitizeNumber(spec.transmissionHydraulicLubricationLevel, 1, 0, 1),
        hydraulicLubricationLevel = getHydraulicLubricationLevel(vehicle, spec),
        engineAirSupplyLevel = sanitizeNumber(spec.engineAirSupplyLevel, 1, 0, 1),
        coolantQuality = getNestedNumber(spec, "consumables", "coolant", "quality", 1),
        coolantLevel = getNestedNumber(spec, "consumables", "coolant", "level", 1),
        fuelFilterClogging = getNestedNumber(spec, "consumables", "fuelFilter", "clogging", 0),
        ptoLubricationLevel = getNestedNumber(spec, "consumables", "ptoLubrication", "level", 1),
        hitchLubricationLevel = getNestedNumber(spec, "consumables", "hitchLubrication", "level", 1),
        chassisLubricationLevel = getNestedNumber(spec, "consumables", "chassisLubrication", "level", 1),
        hasSplitHarvestGrease = capabilities.harvestProfile ~= nil and ADS_Consumables.hasSplitHarvestGrease(vehicle),
        workUnitLubricationLevel = getNestedNumber(spec, "consumables", "workUnitLubrication", "level", 1),
        harvestDriveLubricationLevel = spec.consumables and spec.consumables.harvestDriveLubrication and spec.consumables.harvestDriveLubrication.level,
        harvestProcessingLubricationLevel = spec.consumables and spec.consumables.harvestProcessingLubrication and spec.consumables.harvestProcessingLubrication.level,
        harvestUnloadingLubricationLevel = spec.consumables and spec.consumables.harvestUnloadingLubrication and spec.consumables.harvestUnloadingLubrication.level,
        loaderLubricationLevel = getNestedNumber(spec, "consumables", "loaderLubrication", "level", 1),
        isLoaderEquipmentActive = capabilities.hasWorkEquipment == true
            and ADS_Consumables.isLoaderEquipmentActive(vehicle),
        wheelSlipIntensity = sanitizeNumber(spec.wheelSlipIntensity, 0, 0),
        groundFrictionCoefficient = sanitizeNumber(spec.avgTireGroundFrictionCoeff, 0, 0),
        isImplementOperating = spec.isImplementOperating == true,
        isImplementLifted = spec.isImplementLifted == true,
        liftedMass = sanitizeNumber(spec.liftedMass, 0, 0),
        hydraulicPressureRatio = ADS_Hydraulic ~= nil and ADS_Hydraulic.getWorkPressureRatio(vehicle) or nil,
        hydraulicHeldLoadRatio = ADS_Hydraulic ~= nil and ADS_Hydraulic.getHeldLoadRatio(vehicle) or 0,
        hydraulicSuctionLoss = cavitationLoss or 0,
        hydraulicViscosityRatio = hydraulicState ~= nil and hydraulicState.viscosityRatio or nil,
        hydraulicOilTemperature = hydraulicState ~= nil and hydraulicState.oilTemperature or nil,
        hasOwnHydraulicOil = hydraulicState ~= nil and hydraulicState.hasOwnOilTemperature == true,
        hydraulicDisplacedShare = cavitationShare or 0,
        hydraulicDryness = dryness or 0,
        hydraulicPumpRpmRatio = dryRpmRatio or 0,
        operatingMass = sanitizeNumber(spec.operatingMass, 0, 0),
        isPtoActive = spec.isPtoActive == true,
        ptoLoad = sanitizeNumber(ptoLoadData.load, 0, 0),
        ptoDemandPower = sanitizeNumber(ptoLoadData.demandPower, 0, 0),
        ptoRatedPower = sanitizeNumber(ptoLoadData.ratedPower, 0, 0),
        hasConnectedPto = spec.hasConnectedPto == true,
        ptoAngleDeg = sanitizeNumber(spec.maxConnectedPtoAngleDeg, 0, 0),
        isStarterEngaged = spec.isCranking == true and not spec.physicalStarterReleased,
        vibration = sanitizeNumber(vibState.smoothed, 0, 0),
        vibrationFieldMultiplier = sanitizeNumber(vibState.fieldMultiplier, 1, 0),
        brakePedal = sanitizeNumber(brakeState.pedal, 0, 0, 1),
        isBraking = brakeState.isBraking == true,
        isBrakingByAxis = brakeState.isBrakingByAxis == true,
        steeringLowSpeedActive = steerState.isLowSpeedActive == true,
        steeringGroundContact = sanitizeNumber(steerState.groundContact, 0, 0),
        steeringMoving = steerState.isMoving == true,
        steeringRateFactor = sanitizeNumber(steerState.rateFactor, 0, 0),
        fuelLevel = sanitizeNumber(fuelState.level, 0, 0, 1),
        fuelUsageRatio = sanitizeNumber(fuelState.smoothedUsageRatio, 0, 0, 1),
        fuelTemperature = sanitizeNumber(fuelState.temperature, 20, -100, 150),
        engineDepositLevel = getNestedNumber(spec, "consumables", "engineDeposits", "level", 0),
        isTurnedOn = vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn() == true,
        isHarvesting = spec.isHarvesting == true,
        -- Preserve the wet-crop factor's original full-width assumption for an unavailable reading.
        harvestCropLoad = sanitizeNumber(spec.harvestState ~= nil and spec.harvestState.cropLoad,
            spec.isHarvesting and 1 or 0, 0, 1),
        harvestGroundWetness = sanitizeNumber(spec.harvestState ~= nil and spec.harvestState.groundWetness, 0, 0, 1),
        weatherIntensity = getWeatherIntensity(spec),
        alternatorLoad = getAlternatorLoad(vehicle, rpmRatio),
        capabilities = capabilities
    }
end

local function describeColdHydraulicOil(context, operatingMassRatio)
    if context.hydraulicViscosityRatio ~= nil and context.hydraulicPressureRatio ~= nil then
        return string.format("V%.1f x P%.2f", context.hydraulicViscosityRatio, context.hydraulicPressureRatio)
    end
    return string.format("T%.0f x M%.2f", context.workHydraulicOilTemperature, operatingMassRatio)
end

local function describeHydraulicOverheat(context)
    return string.format("T%.0f%s x P%.2f", context.hydraulicOilTemperature or 0,
        context.hasOwnHydraulicOil and "s" or "t", context.hydraulicPressureRatio or 0)
end

local function buildDiagnostics(context, runtime)
    local totalMass = math.max(context.totalMass, 0.001)
    local operatingMassRatio = context.operatingMass / totalMass
    local liftedMassRatio = context.liftedMass / totalMass
    local aiValue = context.isAIActive and 1 or 0

    return {
        engineLubricationDeficit = string.format("lube%.2f x L%.2f", context.engineLubricationLevel, context.dynamicMotorLoad),
        engineLoad = string.format("L%.2f", context.dynamicMotorLoad),
        lugging = string.format("L%.2f-R%.2f AI%d", context.dynamicMotorLoad, context.rpmRatio, aiValue),
        airRestriction = string.format("air%.2f x L%.2f", context.engineAirSupplyLevel, context.dynamicMotorLoad),
        coldEngine = string.format("T%.0f x R%.2f AI%d", context.engineTemperature, context.rpmRatio, aiValue),
        engineOverheat = string.format("T%.0f x L%.2f", context.engineTemperature, context.dynamicMotorLoad),
        transmissionLubricationStress = string.format(
            "oil%.2f L%.2f R%.2f S%.2f",
            context.transmissionHydraulicLubricationLevel,
            context.dynamicMotorLoad,
            context.rpmRatio,
            context.wheelSlipIntensity
        ),
        finalDriveLubricationStress = string.format(
            "oil%.2f L%.2f V%.1f S%.2f",
            context.transmissionHydraulicLubricationLevel,
            context.dynamicMotorLoad,
            context.speed,
            context.wheelSlipIntensity
        ),
        pullOverload = string.format("t%.1fs x L%.2f", runtime.pullOverloadTimer, context.dynamicMotorLoad),
        heavyTrailer = string.format("%.1fhp/t %.1ft x L%.2f", context.hpMassRatio, context.trailerMass / 1000, context.dynamicMotorLoad),
        wheelSlip = string.format(
            "S%.2f F%.2f L%.2f V%.1f",
            context.wheelSlipIntensity,
            context.groundFrictionCoefficient,
            context.dynamicMotorLoad,
            context.speed
        ),
        coldTransmission = string.format("T%.0f x R%.2f", context.transmissionTemperature, context.rpmRatio),
        transmissionOverheat = string.format(
            "T%.0f L%.2f R%.2f S%.2f",
            context.transmissionTemperature,
            context.dynamicMotorLoad,
            context.rpmRatio,
            context.wheelSlipIntensity
        ),
        hydraulicLubricationDeficit = string.format("oil%.2f", context.hydraulicLubricationLevel),
        coldHydraulicOil = describeColdHydraulicOil(context, operatingMassRatio),
        heavyLift = context.hydraulicPressureRatio ~= nil
            and string.format("P%.2f", context.hydraulicPressureRatio)
            or string.format("M%.2f", liftedMassRatio),
        vibration = string.format("sig%.3f x fld%.2f", context.vibration, context.vibrationFieldMultiplier),
        hydraulicShock = string.format("sig%.3f x H%.2f", context.vibration, context.hydraulicHeldLoadRatio),
        hydraulicCavitation = string.format("loss%.2f x D%.2f", context.hydraulicSuctionLoss, context.hydraulicDisplacedShare),
        hydraulicDryRun = string.format("dry%.2f x R%.2f", context.hydraulicDryness, context.hydraulicPumpRpmRatio),
        hydraulicOverheat = describeHydraulicOverheat(context),
        ptoSharpAngle = string.format("A%.0f L%.2f R%.2f", context.ptoAngleDeg, context.dynamicMotorLoad, context.rpmRatio),
        ptoLoad = string.format("%.1f/%.1fkW L%.2f", context.ptoDemandPower, context.ptoRatedPower, context.ptoLoad),
        ptoGreaseDeficit = string.format("grease%.2f", context.ptoLubricationLevel),
        hitchGreaseDeficit = string.format("grease%.2f", context.hitchLubricationLevel),
        coolingDemand = string.format("fan%.2f", context.coolingFanSpeed),
        coolantQualityDeficit = string.format("quality%.2f", context.coolantQuality),
        coolantLevelDeficit = string.format("level%.2f", context.coolantLevel),
        coldCoolantLoad = string.format("T%.0f x R%.2f AI%d", context.engineTemperature, context.rpmRatio, aiValue),
        alternatorLoad = string.format("out%.2f", context.alternatorLoad),
        weatherExposure = string.format("weather%.2f", context.weatherIntensity),
        cranking = string.format("t%.1fs", runtime.crankingTimer),
        brakeLoad = string.format("%.1fhp/t V%.1f P%.2f", context.hpMassRatio, context.speed, context.brakePedal),
        steeringLoad = string.format(
            "V%.1f R%.2f F%.2f",
            context.speed,
            context.steeringRateFactor,
            context.groundFrictionCoefficient
        ),
        steeringAxleGreaseDeficit = string.format("grease%.2f", context.chassisLubricationLevel),
        lowFuelStarvation = string.format("fuel%.2f x L%.2f", context.fuelLevel, context.dynamicMotorLoad),
        coldFuel = string.format("T%.0f x L%.2f", context.fuelTemperature, context.dynamicMotorLoad),
        engineDeposits = string.format("dep%.2f", context.engineDepositLevel),
        highFuelDemand = string.format("usage%.2f", context.fuelUsageRatio),
        fuelFilterRestriction = string.format("clog%.2f x use%.2f", context.fuelFilterClogging, context.fuelUsageRatio),
        wetCrop = string.format("harv%d x wet%.2f", context.isHarvesting and 1 or 0, context.weatherIntensity),
        workUnitLubricationDeficit = string.format("grease%.2f", context.workUnitLubricationLevel),
        harvestDriveLubricationDeficit = string.format("grease%.2f", context.harvestDriveLubricationLevel or 1),
        harvestProcessingLubricationDeficit = string.format("grease%.2f", context.harvestProcessingLubricationLevel or 1),
        harvestUnloadingLubricationDeficit = string.format("grease%.2f", context.harvestUnloadingLubricationLevel or 1),
        loaderLubricationDeficit = string.format("work%d grease%.2f", context.isLoaderEquipmentActive and 1 or 0, context.loaderLubricationLevel)
    }
end

-- ==========================================================
--                       STATE LIFECYCLE
-- ==========================================================

function M.initializeState(vehicle)
    local spec, domain = getFactorSpec(vehicle)
    if spec == nil then
        return
    end

    spec.factorRuntime = createRuntimeState(domain)
    spec.factorFrame = {
        version = M.FRAME_VERSION,
        generation = 0,
        dt = 0,
        values = createEmptyValues(domain),
        diagnostics = {},
        events = {},
        eventImpacts = {}
    }
end

function M.resetImplementFrame(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then
        return nil
    end

    local runtime = ensureRuntimeState(spec, "implement")
    runtime.pendingEvents = {}
    runtime.pendingEventImpacts = {}
    runtime.eventDisplayPeaks = {}
    runtime.lastPtoEngagement = nil
    spec.factorFrame = {
        version = M.FRAME_VERSION,
        generation = sanitizeNumber(spec.factorFrame ~= nil and spec.factorFrame.generation or 0, 0, 0) + 1,
        dt = 0,
        values = createEmptyValues("implement"),
        diagnostics = {},
        events = {},
        eventImpacts = {}
    }
    return spec.factorFrame
end

function M.registerSavegameSchema(schema, baseKey)
    schema:register(XMLValueType.STRING, baseKey .. "#factorRuntime", "Persistent runtime state of operating factors")
end

function M.saveState(vehicle, xmlFile, key)
    local spec, domain = getFactorSpec(vehicle)
    if spec == nil then
        return
    end

    xmlFile:setValue(key .. "#factorRuntime", ADS_Utils.serializeNumericMap(ensureRuntimeState(spec, domain)))
end

function M.loadState(vehicle, xmlFile, key)
    local spec, domain = getFactorSpec(vehicle)
    if spec == nil then
        return
    end

    local loaded = ADS_Utils.deserializeNumericMap(xmlFile:getValue(key .. "#factorRuntime", ""))
    local runtime = ensureRuntimeState(spec, domain)
    for runtimeKey, value in pairs(loaded) do
        if runtime[runtimeKey] ~= nil then
            runtime[runtimeKey] = sanitizeNumber(value, runtime[runtimeKey], 0)
        end
    end
    ensureRuntimeState(spec, domain)
    -- Loading never replays an engagement or arms tracking before simulation.
    runtime.pendingEvents = {}
    runtime.pendingEventImpacts = {}
    runtime.eventDisplayPeaks = {}
    if domain ~= "implement" then
        runtime.ptoEngagementTrackingReady = false
    end
end

-- ==========================================================
--                      RUNTIME FACTORS
-- ==========================================================

local function updatePullOverloadRuntime(runtime, context, C)
    local targetTimer = 0
    local threshold = sanitizeNumber(C.LOAD_THRESHOLD, 0.85)
    local speedThreshold = sanitizeNumber(C.SPEED_THRESHOLD, 0.5, 0)
    if context.isMotorStarted and not context.isElectric
        and context.speed > speedThreshold and context.dynamicMotorLoad >= threshold then
        local targetSecondsAtFullEffect = sanitizeNumber(
            C.TARGET_SECONDS_AT_FULL_EFFECT_LOAD,
            90,
            1
        )
        local targetSecondsAtThreshold = sanitizeNumber(
            C.TARGET_SECONDS_AT_THRESHOLD,
            30,
            0,
            targetSecondsAtFullEffect
        )
        local targetSecondsAtNominalLoad = sanitizeNumber(
            C.TARGET_SECONDS_AT_NOMINAL_LOAD,
            60,
            targetSecondsAtThreshold,
            targetSecondsAtFullEffect
        )
        local fullEffectLoad = math.max(
            sanitizeNumber(C.FULL_EFFECT_LOAD, 1.15),
            threshold + 0.001
        )
        local nominalLoad = math.clamp(
            sanitizeNumber(C.NOMINAL_LOAD, 1.0),
            threshold,
            fullEffectLoad
        )

        if context.dynamicMotorLoad <= nominalLoad then
            local loadRatio = (context.dynamicMotorLoad - threshold)
                / math.max(nominalLoad - threshold, 0.001)
            targetTimer = targetSecondsAtThreshold
                + (targetSecondsAtNominalLoad - targetSecondsAtThreshold) * math.clamp(loadRatio, 0, 1)
        else
            local loadRatio = (context.dynamicMotorLoad - nominalLoad)
                / math.max(fullEffectLoad - nominalLoad, 0.001)
            targetTimer = targetSecondsAtNominalLoad
                + (targetSecondsAtFullEffect - targetSecondsAtNominalLoad) * math.clamp(loadRatio, 0, 1)
        end
    end

    local accumulationRate = sanitizeNumber(C.ACCUMULATION_RATE, 1.0, 0)
    local recoveryRate = sanitizeNumber(C.RECOVERY_RATE, 1.0, 0)
    local approachRate = runtime.pullOverloadTimer < targetTimer and accumulationRate or recoveryRate
    runtime.pullOverloadTimer = approach(
        runtime.pullOverloadTimer,
        targetTimer,
        context.dtSeconds * approachRate
    )
end

local function updateCrankingRuntime(runtime, context, C)
    local safeDuration = sanitizeNumber(C.SAFE_DURATION_SECONDS, 5.0, 0)
    local fullEffectExcessDuration = sanitizeNumber(C.FULL_EFFECT_EXCESS_DURATION_SECONDS, 5.0, 0.001)
    local timerMaximum = math.max(
        sanitizeNumber(C.TIMER_MAXIMUM_SECONDS, 15.0, 0),
        safeDuration + fullEffectExcessDuration
    )
    if not context.isElectric and context.isStarterEngaged and not context.isAutomationActive then
        local accumulationRate = sanitizeNumber(C.ACCUMULATION_RATE, 1.0, 0)
        runtime.crankingTimer = math.min(
            runtime.crankingTimer + context.dtSeconds * accumulationRate,
            timerMaximum
        )
    else
        local recoveryRate = sanitizeNumber(C.RECOVERY_RATE, 1.0 / 30.0, 0)
        runtime.crankingTimer = math.max(
            runtime.crankingTimer - context.dtSeconds * recoveryRate,
            0
        )
    end
end

-- ==========================================================
--                       ENGINE FACTORS
-- ==========================================================

function M.getEngineLubricationDeficit(lubrication, motorLoad)
    local c = ADS_Config.FACTORS.ENGINE_LUBRICATION_DEFICIT
    local deficit = linearBelow(lubrication, sanitizeNumber(c.LUBRICATION_THRESHOLD, 0.5), 0)
    local load = math.max(sanitizeNumber(motorLoad, 0, 0, 2), c.MIN_RUNNING_LOAD or 0.15)
    return math.min(deficit * load, M.MAX_INTENSITY)
end

local function evaluateEngineFactors(frame, context, spec)
    if not context.isMotorStarted or context.isElectric then
        spec.luggingTutorialTimer = 0
        return
    end

    local F = ADS_Config.FACTORS
    setFactor(frame, "engineLubricationDeficit",
        M.getEngineLubricationDeficit(context.engineLubricationLevel, context.dynamicMotorLoad))

    local engineLoadC = F.ENGINE_LOAD
    setFactor(frame, "engineLoad", quadraticAbove(
        context.dynamicMotorLoad,
        sanitizeNumber(engineLoadC.LOAD_THRESHOLD, 0.85),
        sanitizeNumber(engineLoadC.FULL_EFFECT_LOAD, 1.05)
    ))

    local luggingC = F.LUGGING
    local isLugging = not context.isAutomationActive and context.speed > 0.5
        and context.dynamicMotorLoad > sanitizeNumber(luggingC.MOTOR_LOAD_THRESHOLD, 0.8)
        and context.rpmRatio < sanitizeNumber(luggingC.RPM_THRESHOLD, 0.6)
    if isLugging then
        local minDiff = math.clamp(
            sanitizeNumber(luggingC.MOTOR_LOAD_THRESHOLD, 0.8)
                - sanitizeNumber(luggingC.RPM_THRESHOLD, 0.6),
            0,
            0.6
        )
        local currentDiff = math.clamp(context.dynamicMotorLoad - context.rpmRatio, 0, 1)
        local baseIntensity = math.min(quadraticAbove(currentDiff, minDiff, 0.6), 1.0)
        setFactor(frame, "lugging", baseIntensity)

        spec.luggingTutorialTimer = sanitizeNumber(spec.luggingTutorialTimer, 0, 0)
            + context.dtSeconds * 1000
    else
        spec.luggingTutorialTimer = 0
    end

    local airRestrictionC = F.AIR_RESTRICTION
    local airDeficit = linearBelow(
        context.engineAirSupplyLevel,
        sanitizeNumber(airRestrictionC.AIR_SUPPLY_THRESHOLD, 0.5),
        0
    )
    setFactor(frame, "airRestriction", airDeficit * context.dynamicMotorLoad)

    local coldEngineC = F.COLD_ENGINE
    if not context.isAutomationActive and context.rpmRatio > sanitizeNumber(coldEngineC.RPM_THRESHOLD, 0.5) then
        local coldSeverity = math.min(
            quadraticBelow(
                context.engineTemperature,
                sanitizeNumber(coldEngineC.TEMPERATURE_THRESHOLD, 50),
                sanitizeNumber(coldEngineC.FULL_EFFECT_TEMPERATURE, 0)
            ),
            1.0
        )
        local rpmInfluence = quadraticAbove(
            context.rpmRatio,
            sanitizeNumber(coldEngineC.RPM_THRESHOLD, 0.5),
            1.0
        )
        setFactor(frame, "coldEngine", coldSeverity * rpmInfluence)
    end

    local engineOverheatC = F.ENGINE_OVERHEAT
    local overheatLoadThreshold = sanitizeNumber(engineOverheatC.LOAD_THRESHOLD, 0.3)
    local heatSeverity = math.min(
        quadraticAbove(
            context.engineTemperature,
            sanitizeNumber(engineOverheatC.TEMPERATURE_THRESHOLD, 95),
            sanitizeNumber(engineOverheatC.FULL_EFFECT_TEMPERATURE, 120)
        ),
        1.0
    )
    local loadSeverity = math.min(
        quadraticAbove(
            context.dynamicMotorLoad,
            overheatLoadThreshold,
            sanitizeNumber(engineOverheatC.FULL_EFFECT_LOAD, 1.0)
        ),
        1.0
    )
    local minimumLoadInfluence = sanitizeNumber(engineOverheatC.MINIMUM_LOAD_INFLUENCE, 0.25, 0, 1)
    local loadInfluence = minimumLoadInfluence + (1.0 - minimumLoadInfluence) * loadSeverity
    setFactor(frame, "engineOverheat", heatSeverity * loadInfluence)
end

-- ==========================================================
--                TRANSMISSION OIL FACTORS
-- ==========================================================

local function calculateOperatingInfluence(
    primarySeverity,
    secondarySeverity,
    secondaryMaxInfluence,
    minimumInfluence
)
    local operatingSeverity = math.max(
        math.clamp(primarySeverity, 0, 1),
        math.clamp(secondarySeverity, 0, 1) * math.clamp(secondaryMaxInfluence, 0, 1)
    )
    return minimumInfluence + (1.0 - minimumInfluence) * math.clamp(operatingSeverity, 0, 1)
end

local function calculateTransmissionOilLubricationDeficit(lubricationLevel, C)
    return math.min(
        linearBelow(
            lubricationLevel,
            sanitizeNumber(C.LUBRICATION_THRESHOLD, 0.5),
            0
        ),
        1.0
    )
end

local function evaluateTransmissionHydraulicLubricationFactors(frame, context)
    if not context.isMotorStarted or context.isElectric then
        return
    end

    local F = ADS_Config.FACTORS
    local transmissionC = F.TRANSMISSION_LUBRICATION_STRESS
    local transmissionDeficit = calculateTransmissionOilLubricationDeficit(
        context.transmissionHydraulicLubricationLevel,
        transmissionC
    )
    local transmissionMinimumInfluence = sanitizeNumber(
        transmissionC.MINIMUM_OPERATING_INFLUENCE,
        0.15,
        0,
        1
    )
    local transmissionLoadSeverity = math.min(
        quadraticAbove(
            context.dynamicMotorLoad,
            sanitizeNumber(transmissionC.LOAD_THRESHOLD, 0.3),
            sanitizeNumber(transmissionC.FULL_EFFECT_LOAD, 1.0)
        ),
        1.0
    )
    local transmissionRpmSeverity = math.min(
        quadraticAbove(
            context.rpmRatio,
            sanitizeNumber(transmissionC.RPM_THRESHOLD, 0.4),
            sanitizeNumber(transmissionC.FULL_EFFECT_RPM, 1.0)
        ),
        1.0
    )
    local transmissionInfluence = calculateOperatingInfluence(
        transmissionLoadSeverity,
        transmissionRpmSeverity,
        sanitizeNumber(transmissionC.RPM_MAXIMUM_INFLUENCE, 0.6, 0, 1),
        transmissionMinimumInfluence
    )

    local finalDriveC = F.FINAL_DRIVE_LUBRICATION_STRESS
    local finalDriveDeficit = calculateTransmissionOilLubricationDeficit(
        context.transmissionHydraulicLubricationLevel,
        finalDriveC
    )
    local finalDriveMinimumInfluence = sanitizeNumber(
        finalDriveC.MINIMUM_OPERATING_INFLUENCE,
        0.15,
        0,
        1
    )
    local finalDriveLoadSeverity = math.min(
        quadraticAbove(
            context.dynamicMotorLoad,
            sanitizeNumber(finalDriveC.LOAD_THRESHOLD, 0.3),
            sanitizeNumber(finalDriveC.FULL_EFFECT_LOAD, 1.0)
        ),
        1.0
    )
    local finalDriveSpeedSeverity = math.min(
        quadraticAbove(
            context.speed,
            sanitizeNumber(finalDriveC.SPEED_THRESHOLD, 1.0),
            sanitizeNumber(finalDriveC.FULL_EFFECT_SPEED, 40.0)
        ),
        1.0
    )
    local finalDriveInfluence = calculateOperatingInfluence(
        finalDriveLoadSeverity,
        finalDriveSpeedSeverity,
        sanitizeNumber(finalDriveC.SPEED_MAXIMUM_INFLUENCE, 0.5, 0, 1),
        finalDriveMinimumInfluence
    )

    local hydraulicC = F.HYDRAULIC_LUBRICATION_DEFICIT
    local hydraulicDeficit = calculateTransmissionOilLubricationDeficit(
        context.hydraulicLubricationLevel,
        hydraulicC
    )

    local transmissionIntensity = transmissionDeficit * transmissionInfluence
    setFactor(frame, "transmissionLubricationStress", transmissionIntensity)
    setFactor(frame, "transmissionHydraulicLubricationDeficit", transmissionIntensity)
    setFactor(frame, "finalDriveLubricationStress", finalDriveDeficit * finalDriveInfluence)
    setFactor(frame, "hydraulicLubricationDeficit", hydraulicDeficit)
end

-- ==========================================================
--                    TRANSMISSION FACTORS
-- ==========================================================

local function evaluateTransmissionFactors(frame, context, runtime, spec)
    if not context.isMotorStarted or context.isElectric then
        spec.wheelSlipTutorialTimer = 0
        return
    end

    local F = ADS_Config.FACTORS
    local pullOverloadC = F.PULL_OVERLOAD
    local timerMax = sanitizeNumber(pullOverloadC.TARGET_SECONDS_AT_FULL_EFFECT_LOAD, 90, 1)
    local timerSeverity = runtime.pullOverloadTimer / timerMax
    setFactor(frame, "pullOverload", timerSeverity * context.dynamicMotorLoad)

    local heavyTrailerC = F.HEAVY_TRAILER
    local hpPerTonneThreshold = context.isTruck
        and sanitizeNumber(heavyTrailerC.TRUCK_HP_PER_TONNE_THRESHOLD, 6, 0.001)
        or sanitizeNumber(heavyTrailerC.TRACTOR_HP_PER_TONNE_THRESHOLD, 10, 0.001)
    local hpPerTonneFullEffect = context.isTruck and sanitizeNumber(
        heavyTrailerC.TRUCK_HP_PER_TONNE_FULL_EFFECT,
        3,
        0,
        hpPerTonneThreshold
    ) or sanitizeNumber(
        heavyTrailerC.TRACTOR_HP_PER_TONNE_FULL_EFFECT,
        5,
        0,
        hpPerTonneThreshold
    )
    local minimumAttachedMass = sanitizeNumber(
        heavyTrailerC.MINIMUM_ATTACHED_MASS_TONNES,
        0.1,
        0
    )
    local speedThreshold = sanitizeNumber(heavyTrailerC.SPEED_THRESHOLD, 0.5, 0)
    local loadThreshold = sanitizeNumber(heavyTrailerC.MOTOR_LOAD_THRESHOLD, 0.7, 0)
    local loadFullEffect = math.max(
        sanitizeNumber(heavyTrailerC.MOTOR_LOAD_FULL_EFFECT, 1.0, 0),
        loadThreshold + 0.001
    )
    if context.trailerMass > minimumAttachedMass and context.speed > speedThreshold
        and context.hpMassRatio < hpPerTonneThreshold and context.dynamicMotorLoad > loadThreshold then
        local massSeverity = quadraticBelow(
            context.hpMassRatio,
            hpPerTonneThreshold,
            hpPerTonneFullEffect
        )
        local loadSeverity = quadraticAbove(context.dynamicMotorLoad, loadThreshold, loadFullEffect)
        setFactor(frame, "heavyTrailer", massSeverity * loadSeverity)
    end

    local wheelSlipC = F.WHEEL_SLIP
    local wheelSlipFactorIntensity = 0
    if context.speed < sanitizeNumber(wheelSlipC.MAXIMUM_SPEED, 20, 0)
        and context.dynamicMotorLoad > sanitizeNumber(wheelSlipC.MOTOR_LOAD_THRESHOLD, 0.5, 0) then
        local slipSeverity = quadraticAbove(
            context.wheelSlipIntensity,
            sanitizeNumber(wheelSlipC.SLIP_THRESHOLD, 0.05),
            sanitizeNumber(wheelSlipC.FULL_EFFECT_SLIP, 1.0)
        )
        local groundFrictionExponent = sanitizeNumber(wheelSlipC.GROUND_FRICTION_EXPONENT, 2.0, 0)
        wheelSlipFactorIntensity = slipSeverity * (context.groundFrictionCoefficient ^ groundFrictionExponent)
            * context.dynamicMotorLoad
        setFactor(
            frame,
            "wheelSlip",
            wheelSlipFactorIntensity
        )
    end

    if context.wheelSlipIntensity > 0.9 and wheelSlipFactorIntensity > 0 then
        spec.wheelSlipTutorialTimer = sanitizeNumber(spec.wheelSlipTutorialTimer, 0, 0)
            + context.dtSeconds * 1000
    else
        spec.wheelSlipTutorialTimer = 0
    end

    local coldTransmissionC = F.COLD_TRANSMISSION
    local coldTransmissionRpmThreshold = sanitizeNumber(coldTransmissionC.RPM_THRESHOLD, 0.5)
    if not context.isAutomationActive
        and context.rpmRatio > coldTransmissionRpmThreshold then
        local coldSeverity = quadraticBelow(
            context.transmissionTemperature,
            sanitizeNumber(coldTransmissionC.TEMPERATURE_THRESHOLD, 45),
            sanitizeNumber(coldTransmissionC.FULL_EFFECT_TEMPERATURE, 0)
        )
        local rpmInfluence = quadraticAbove(
            context.rpmRatio,
            coldTransmissionRpmThreshold,
            sanitizeNumber(coldTransmissionC.FULL_EFFECT_RPM, 1.0)
        )
        setFactor(frame, "coldTransmission", coldSeverity * rpmInfluence)
    end

    local transmissionOverheatC = F.TRANSMISSION_OVERHEAT
    local heatSeverity = math.min(
        quadraticAbove(
            context.transmissionTemperature,
            sanitizeNumber(transmissionOverheatC.TEMPERATURE_THRESHOLD, 95),
            sanitizeNumber(transmissionOverheatC.FULL_EFFECT_TEMPERATURE, 120)
        ),
        1.0
    )
    local loadSeverity = math.min(
        quadraticAbove(
            context.dynamicMotorLoad,
            sanitizeNumber(transmissionOverheatC.LOAD_THRESHOLD, 0.3),
            sanitizeNumber(transmissionOverheatC.FULL_EFFECT_LOAD, 1.0)
        ),
        1.0
    )
    local rpmSeverity = math.min(
        quadraticAbove(
            context.rpmRatio,
            sanitizeNumber(transmissionOverheatC.RPM_THRESHOLD, 0.5),
            sanitizeNumber(transmissionOverheatC.FULL_EFFECT_RPM, 1.0)
        ),
        1.0
    )
    local operatingSeverity = math.max(
        loadSeverity,
        rpmSeverity * sanitizeNumber(transmissionOverheatC.RPM_MAXIMUM_INFLUENCE, 0.5, 0, 1)
    )
    local minimumOperatingInfluence = sanitizeNumber(
        transmissionOverheatC.MINIMUM_OPERATING_INFLUENCE,
        0.25,
        0,
        1
    )
    local operatingInfluence = minimumOperatingInfluence
        + (1.0 - minimumOperatingInfluence) * operatingSeverity
    setFactor(frame, "transmissionOverheat", heatSeverity * operatingInfluence)
end

-- ==========================================================
--                      HYDRAULIC FACTORS
-- ==========================================================

-- A jolt can raise cylinder pressure while a boom or hitch holds a load.
local function calculateHydraulicShock(vibration, heldLoadRatio, isAutomationActive)
    if isAutomationActive then return 0 end
    local config = ADS_Config.FACTORS.HYDRAULIC_SHOCK
    local signalThreshold = sanitizeNumber(config.SIGNAL_THRESHOLD, 0.08)
    local loadThreshold = sanitizeNumber(config.LOAD_THRESHOLD, 0.3, 0, 1)
    local loadInfluence = math.clamp((heldLoadRatio - loadThreshold)
        / math.max(sanitizeNumber(config.FULL_EFFECT_LOAD, 1.0) - loadThreshold, 0.001), 0, 1)
    return quadraticAbove(vibration, signalThreshold,
        math.max(sanitizeNumber(config.FULL_EFFECT_SIGNAL, 0.36), signalThreshold + 0.001)) * loadInfluence
end

local function calculateBoomTransportShock(carrier, boom, vibration, isAutomationActive)
    local speed = carrier.getLastSpeed ~= nil and math.abs(sanitizeNumber(carrier:getLastSpeed(), 0)) or 0
    local movingSpeed = sanitizeNumber(ADS_Config.CONSUMABLES.LOADER_LUBRICATION.MOVING_SPEED, 0.5, 0)
    if speed <= movingSpeed or isAutomationActive or ADS_Hydraulic == nil
        or ADS_Hydraulic.getHeldLoadRatio == nil then return 0 end
    local heldLoadRatio = ADS_Hydraulic.getHeldLoadRatio(carrier, boom) or 0
    local shock = calculateHydraulicShock(vibration, heldLoadRatio, false)
    if shock <= 0 or ADS_VehicleState == nil or ADS_VehicleState.getWorkEquipmentLoadMass == nil
        or ADS_VehiclePerformance == nil or ADS_VehiclePerformance.getWorkEquipmentGroundClearance == nil then
        return 0
    end

    -- Probe only after speed, load and vibration qualify. The same surfaces
    -- that stop boom drift tell us when the tool is supported by the ground.
    local _, targets = ADS_VehicleState.getWorkEquipmentLoadMass(boom)
    if targets == nil or #targets == 0 then return 0 end
    local clearance = ADS_VehiclePerformance.getWorkEquipmentGroundClearance(boom, targets,
        carrier ~= boom and carrier or nil)
    local groundConfig = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_HOLD_DRIFT
    local stopClearance = sanitizeNumber(groundConfig.GROUND_STOP_CLEARANCE, 0.02, 0)
    return clearance ~= nil and clearance > stopClearance + 0.000001 and shock or 0
end

local function evaluateHydraulicOilFactors(frame, context)
    local F = ADS_Config.FACTORS

    -- Cold oil: pressure on thick oil strains seals and hoses and opens the
    -- filter bypass. Coldness from the oil viscosity, load from the working
    -- pressure, so warming up at idle costs almost nothing.
    local coldHydraulicOilC = F.COLD_HYDRAULIC_OIL
    if not context.isAutomationActive and context.hydraulicViscosityRatio ~= nil
        and context.hydraulicPressureRatio ~= nil then
        local coldSeverity = math.min(quadraticAbove(
            context.hydraulicViscosityRatio,
            sanitizeNumber(coldHydraulicOilC.VISCOSITY_THRESHOLD, 3.0),
            sanitizeNumber(coldHydraulicOilC.FULL_EFFECT_VISCOSITY, 12.0)
        ), 1)
        setFactor(frame, "coldHydraulicOil", coldSeverity * context.hydraulicPressureRatio)
    -- Without the simulation: the hydraulic oil temperature and the operating
    -- mass (the machine's own boom counts through its loader work window).
    elseif not context.isAutomationActive and (context.isImplementOperating or context.isLoaderEquipmentActive) then
        local operatingMassRatio = context.totalMass > 0 and context.operatingMass / context.totalMass or 0
        local coldSeverity = quadraticBelow(
            context.workHydraulicOilTemperature,
            sanitizeNumber(coldHydraulicOilC.TEMPERATURE_THRESHOLD, 30),
            sanitizeNumber(coldHydraulicOilC.FULL_EFFECT_TEMPERATURE, 0)
        )
        local minimumMassInfluence = sanitizeNumber(
            coldHydraulicOilC.MINIMUM_MASS_INFLUENCE,
            0.5,
            0,
            1
        )
        local fullEffectMassRatio = sanitizeNumber(
            coldHydraulicOilC.FULL_EFFECT_MASS_RATIO,
            1.0,
            0.001
        )
        local massSeverity = math.clamp(operatingMassRatio / fullEffectMassRatio, 0, 1)
        local massInfluence = minimumMassInfluence
            + (1.0 - minimumMassInfluence) * massSeverity
        setFactor(frame, "coldHydraulicOil", coldSeverity * massInfluence)
    end

    -- Hydraulic oil heat: thin hot oil breaks the film in the pump and hardens
    -- the seals, worse under pressure. A separate circuit's own oil has lower
    -- limits than the transmission oil of a shared one.
    if context.hydraulicOilTemperature ~= nil then
        local overheatC = F.HYDRAULIC_OVERHEAT
        local limits = context.hasOwnHydraulicOil and overheatC.SEPARATE or overheatC.SHARED
        local heatSeverity = math.min(quadraticAbove(
            context.hydraulicOilTemperature,
            sanitizeNumber(limits.TEMPERATURE_THRESHOLD, 95),
            sanitizeNumber(limits.FULL_EFFECT_TEMPERATURE, 120)
        ), 1)
        local loadInfluence = math.max(sanitizeNumber(context.hydraulicPressureRatio, 0, 0, 1),
            sanitizeNumber(overheatC.MINIMUM_LOAD_INFLUENCE, 0.25, 0, 1))
        setFactor(frame, "hydraulicOverheat", heatSeverity * loadInfluence)
    end
end

local function evaluateHydraulicLoadFactors(frame, context)
    evaluateHydraulicOilFactors(frame, context)
    -- Hydraulic pressure: the most loaded function against its relief, full at
    -- the relief (overload, holding against a stop, steering a heavy front at
    -- standstill). Without the simulation the lifted-mass estimate remains.
    local heavyLiftC = ADS_Config.FACTORS.HEAVY_LIFT
    if context.hydraulicPressureRatio ~= nil then
        setFactor(frame, "heavyLift", quadraticAbove(
            context.hydraulicPressureRatio,
            sanitizeNumber(heavyLiftC.PRESSURE_THRESHOLD, 0.85),
            sanitizeNumber(heavyLiftC.FULL_EFFECT_PRESSURE, 1.0)
        ))
    else
        local liftedMassRatio = context.totalMass > 0 and context.liftedMass / context.totalMass or 0
        setFactor(frame, "heavyLift", quadraticAbove(
            liftedMassRatio,
            sanitizeNumber(heavyLiftC.MASS_RATIO_THRESHOLD, 0.6),
            sanitizeNumber(heavyLiftC.FULL_EFFECT_MASS_RATIO, 1.2)
        ))
    end
end

local function evaluateHydraulicEquipmentFactors(frame, context)
    evaluateHydraulicLoadFactors(frame, context)
    setFactor(frame, "hydraulicShock", calculateHydraulicShock(context.vibration,
        context.hydraulicHeldLoadRatio, context.isAutomationActive))
    if context.isLoaderEquipmentActive then
        local greaseConfig = ADS_Config.FACTORS.LOADER_LUBRICATION_DEFICIT
        setFactor(frame, "loaderLubricationDeficit", linearBelow(
            context.loaderLubricationLevel,
            sanitizeNumber(greaseConfig.LEVEL_THRESHOLD, 0.5, 0, 1),
            sanitizeNumber(greaseConfig.FULL_EFFECT_LEVEL, 0.0, 0, 1)
        ))
    end
end

local function recordHydraulicWearScope(frame, context, vehicle, assemblyId, operatingMass, liftedMass, isOperating)
    local transporting = assemblyId == "workEquipment" and not isOperating
    local pressureRatio, heldLoadRatio = nil, 0
    if context.hydraulicPressureRatio ~= nil then
        local equipment = assemblyId == "workEquipment" and vehicle or assemblyId
        pressureRatio = ADS_Hydraulic.getWorkPressureRatio(vehicle, equipment)
        if not transporting then heldLoadRatio = ADS_Hydraulic.getHeldLoadRatio(vehicle, equipment) or 0 end
    end
    local scoped = {values = {coldHydraulicOil = 0, hydraulicOverheat = 0, hydraulicShock = 0, heavyLift = 0}}
    local shock
    if transporting then
        shock = calculateBoomTransportShock(vehicle, vehicle, context.vibration, context.isAutomationActive)
    else
        shock = calculateHydraulicShock(context.vibration, heldLoadRatio, context.isAutomationActive)
    end
    setFactor(scoped, "hydraulicShock", shock)
    evaluateHydraulicLoadFactors(scoped, {
        totalMass = context.totalMass,
        operatingMass = operatingMass,
        liftedMass = liftedMass,
        isImplementOperating = isOperating,
        isAutomationActive = context.isAutomationActive,
        workHydraulicOilTemperature = context.workHydraulicOilTemperature,
        hydraulicPressureRatio = pressureRatio,
        hydraulicViscosityRatio = context.hydraulicViscosityRatio,
        hydraulicOilTemperature = context.hydraulicOilTemperature,
        hasOwnHydraulicOil = context.hasOwnHydraulicOil
    })
    frame.hydraulicWearScopes = frame.hydraulicWearScopes or {}
    frame.hydraulicWearScopes[assemblyId] = scoped.values
end

local function evaluateHydraulicWearScopes(frame, context, vehicle)
    local caps = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities or {}
    if caps.hasWorkEquipment then
        local load = 0
        if context.hydraulicPressureRatio == nil and context.isLoaderEquipmentActive and ADS_VehicleState ~= nil
            and ADS_VehicleState.getWorkEquipmentLoadMass ~= nil then
            load = sanitizeNumber(ADS_VehicleState.getWorkEquipmentLoadMass(vehicle), 0, 0)
        end
        recordHydraulicWearScope(frame, context, vehicle, "workEquipment",
            load, load, context.isLoaderEquipmentActive)
    end
    if caps.hasThreePointHitch and ADS_Hydraulic ~= nil and ADS_Hydraulic.REAR_HITCH_WEAR_SCOPE ~= nil then
        local operatingMass, liftedMass, isMoving = 0, 0, false
        if context.hydraulicPressureRatio == nil then
            operatingMass, liftedMass, isMoving = ADS_Hydraulic.getRearHitchWearLoad(vehicle)
        end
        local scope = ADS_Hydraulic.REAR_HITCH_WEAR_SCOPE
        recordHydraulicWearScope(frame, context, vehicle, scope, operatingMass, liftedMass, isMoving)
    end
end

local function evaluateHydraulicFactors(frame, context, vehicle)
    if not context.isMotorStarted then return end

    evaluateHydraulicEquipmentFactors(frame, context)
    evaluateHydraulicWearScopes(frame, context, vehicle)
    local F = ADS_Config.FACTORS

    -- Pump cavitation and dry running are maintenance factors for the pump.
    local cavitationC = F.HYDRAULIC_CAVITATION
    local lossThreshold = sanitizeNumber(cavitationC.LOSS_THRESHOLD, 0.05, 0, 1)
    local lossSeverity = math.clamp((context.hydraulicSuctionLoss - lossThreshold)
        / math.max(sanitizeNumber(cavitationC.FULL_EFFECT_LOSS, 0.4) - lossThreshold, 0.001), 0, 1)
    setFactor(frame, "hydraulicCavitation", lossSeverity * context.hydraulicDisplacedShare)

    if context.hydraulicDryness > 0 then
        local dryRunC = F.HYDRAULIC_DRY_RUN or {}
        local rpmInfluence = math.max(context.hydraulicPumpRpmRatio,
            sanitizeNumber(dryRunC.MIN_RPM_INFLUENCE, 0.3, 0, 1))
        setFactor(frame, "hydraulicDryRun", context.hydraulicDryness * context.hydraulicDryness * rpmInfluence)
    end

    local ptoLoadC = F.PTO_LOAD
    setFactor(frame, "ptoLoad", math.min(quadraticAbove(
        context.ptoLoad,
        sanitizeNumber(ptoLoadC.LOAD_THRESHOLD, 0.75),
        sanitizeNumber(ptoLoadC.FULL_EFFECT_LOAD, 1.00)
    ), 1.0))

    if not context.isAutomationActive and context.isPtoActive and context.hasConnectedPto
        and context.capabilities.ptoSharpAngleWearEnabled == true then
        local ptoSharpAngleC = F.PTO_SHARP_ANGLE
        local angleThreshold = sanitizeNumber(ptoSharpAngleC.ANGLE_THRESHOLD_DEGREES, 30, 0)
        local fullEffectAngle = sanitizeNumber(
            ptoSharpAngleC.FULL_EFFECT_ANGLE_DEGREES,
            50,
            angleThreshold + 0.001
        )
        local angleSeverity = math.min(
            quadraticAbove(context.ptoAngleDeg, angleThreshold, fullEffectAngle),
            1.0
        )
        local loadSeverity = math.min(
            quadraticAbove(
                context.dynamicMotorLoad,
                sanitizeNumber(ptoSharpAngleC.LOAD_THRESHOLD, 0.3),
                sanitizeNumber(ptoSharpAngleC.FULL_EFFECT_LOAD, 1.0)
            ),
            1.0
        )
        local rpmSeverity = math.min(
            quadraticAbove(
                context.rpmRatio,
                sanitizeNumber(ptoSharpAngleC.RPM_THRESHOLD, 0.5),
                sanitizeNumber(ptoSharpAngleC.FULL_EFFECT_RPM, 1.0)
            ),
            1.0
        )
        local operatingInfluence = calculateOperatingInfluence(
            loadSeverity,
            rpmSeverity,
            sanitizeNumber(ptoSharpAngleC.RPM_MAXIMUM_INFLUENCE, 0.5, 0, 1),
            sanitizeNumber(ptoSharpAngleC.MINIMUM_OPERATING_INFLUENCE, 0.25, 0, 1)
        )
        setFactor(frame, "ptoSharpAngle", angleSeverity * operatingInfluence)
    end

    if context.capabilities.ptoLubricationEnabled then
        local shaft = F.PTO_GREASE_DEFICIT
        setFactor(frame, "ptoGreaseDeficit", linearBelow(context.ptoLubricationLevel,
            shaft.LUBRICATION_THRESHOLD, shaft.FULL_EFFECT_LUBRICATION_LEVEL))
    end
    if context.capabilities.hitchLubricationEnabled == true then
        local hitchGreaseC = F.HITCH_GREASE_DEFICIT
        setFactor(frame, "hitchGreaseDeficit", linearBelow(
            context.hitchLubricationLevel,
            sanitizeNumber(hitchGreaseC.LUBRICATION_THRESHOLD, 0.5),
            sanitizeNumber(hitchGreaseC.FULL_EFFECT_LUBRICATION_LEVEL, 0.0)
        ))
    end
end

-- ==========================================================
--                 COOLING AND ELECTRICAL FACTORS
-- ==========================================================

local function evaluateCoolingFactors(frame, context)
    if context.isMotorStarted and not context.isElectric then
        local F = ADS_Config.FACTORS
        setFactor(frame, "coolingDemand", quadraticAbove(
            context.coolingFanSpeed,
            sanitizeNumber(F.COOLING_DEMAND.FAN_SPEED_THRESHOLD, 0.85),
            sanitizeNumber(F.COOLING_DEMAND.FULL_EFFECT_FAN_SPEED, 1.0)
        ))

        setFactor(frame, "coolantQualityDeficit", linearBelow(
            context.coolantQuality,
            sanitizeNumber(F.COOLANT_QUALITY_DEFICIT.QUALITY_THRESHOLD, 0.5),
            sanitizeNumber(F.COOLANT_QUALITY_DEFICIT.FULL_EFFECT_QUALITY, 0.0)
        ))

        setFactor(frame, "coolantLevelDeficit", linearBelow(
            context.coolantLevel,
            sanitizeNumber(F.COOLANT_LEVEL_DEFICIT.LEVEL_THRESHOLD, 0.8),
            sanitizeNumber(F.COOLANT_LEVEL_DEFICIT.FULL_EFFECT_LEVEL, 0.0)
        ))

        local coldCoolantC = F.COLD_COOLANT_LOAD
        local rpmThreshold = sanitizeNumber(coldCoolantC.RPM_THRESHOLD, 0.5)
        if not context.isAutomationActive and context.rpmRatio > rpmThreshold then
            local coldSeverity = math.min(quadraticBelow(
                context.engineTemperature,
                sanitizeNumber(coldCoolantC.TEMPERATURE_THRESHOLD, 50),
                sanitizeNumber(coldCoolantC.FULL_EFFECT_TEMPERATURE, 0)
            ), 1.0)
            local rpmInfluence = math.min(quadraticAbove(
                context.rpmRatio,
                rpmThreshold,
                sanitizeNumber(coldCoolantC.FULL_EFFECT_RPM, 1.0)
            ), 1.0)
            setFactor(frame, "coldCoolantLoad", coldSeverity * rpmInfluence)
        end
    end
end

local function evaluateElectricalFactors(frame, context, runtime, spec)
    setFactor(frame, "alternatorLoad", context.alternatorLoad)
    setFactor(frame, "weatherExposure", context.weatherIntensity)

    local deepSocThreshold = sanitizeNumber(
        ADS_Config.ELECTRICAL.CHARGE_ACCEPT_DEEP_SOC,
        0.20,
        0,
        1
    )
    if context.isMotorStarted
        and not context.isElectric
        and frame.values.alternatorLoad > 0.5
        and sanitizeNumber(spec.batterySoc, 1.0, 0, 1) <= deepSocThreshold then
        spec.alternatorLoadTutorialTimer = sanitizeNumber(spec.alternatorLoadTutorialTimer, 0, 0)
            + context.dtSeconds * 1000
    else
        spec.alternatorLoadTutorialTimer = 0
    end

    if context.isStarterEngaged and not context.isAutomationActive then
        local safeDuration = sanitizeNumber(
            ADS_Config.FACTORS.CRANKING.SAFE_DURATION_SECONDS,
            5.0,
            0
        )
        local fullEffectExcessDuration = sanitizeNumber(
            ADS_Config.FACTORS.CRANKING.FULL_EFFECT_EXCESS_DURATION_SECONDS,
            5.0,
            0.001
        )
        local excessDuration = math.max(runtime.crankingTimer - safeDuration, 0)
        local durationRatio = excessDuration / fullEffectExcessDuration
        setFactor(frame, "cranking", durationRatio * durationRatio)
    end
end

-- ==========================================================
--                       CHASSIS FACTORS
-- ==========================================================

local function evaluateVibration(frame, context)
    local vibrationC = ADS_Config.FACTORS.VIBRATION
    local vibrationThreshold = sanitizeNumber(vibrationC.SIGNAL_THRESHOLD, 0.08)
    local vibrationReference = math.max(
        sanitizeNumber(vibrationC.FULL_EFFECT_SIGNAL, 0.36),
        vibrationThreshold + 0.001
    )
    setFactor(
        frame,
        "vibration",
        quadraticAbove(context.vibration, vibrationThreshold, vibrationReference) * context.vibrationFieldMultiplier
    )
end

local function evaluateChassisFactors(frame, context)
    if not context.isMotorStarted then return end

    evaluateVibration(frame, context)
    local F = ADS_Config.FACTORS
    local brakeLoadC = F.BRAKE_LOAD
    local massThreshold = context.isTruck
        and sanitizeNumber(brakeLoadC.TRUCK_HP_PER_TONNE_THRESHOLD, 6)
        or sanitizeNumber(brakeLoadC.TRACTOR_HP_PER_TONNE_THRESHOLD, 10)
    local massReference = context.isTruck
        and sanitizeNumber(brakeLoadC.TRUCK_HP_PER_TONNE_FULL_EFFECT, 3)
        or sanitizeNumber(brakeLoadC.TRACTOR_HP_PER_TONNE_FULL_EFFECT, 5)
    local minimumTrailerMass = sanitizeNumber(brakeLoadC.MINIMUM_TRAILER_MASS_TONNES, 0.1, 0)
    local speedThreshold = sanitizeNumber(brakeLoadC.SPEED_THRESHOLD, 2, 0)
    local speedFullEffect = math.max(
        sanitizeNumber(brakeLoadC.SPEED_FULL_EFFECT, 40, 0),
        speedThreshold + 0.001
    )
    local pedalThreshold = sanitizeNumber(brakeLoadC.PEDAL_THRESHOLD, 0.15, 0, 0.999)
    local pedalFullEffect = math.max(
        sanitizeNumber(brakeLoadC.PEDAL_FULL_EFFECT, 1.0, 0, 1),
        pedalThreshold + 0.001
    )
    local hasRelevantMass = context.isTruck or context.trailerMass > minimumTrailerMass
    if hasRelevantMass and context.isBraking and context.speed > speedThreshold
        and context.hpMassRatio < massThreshold then
        local massSeverity = math.min(quadraticBelow(context.hpMassRatio, massThreshold, massReference), 1)
        local speedSeverity = math.min(quadraticAbove(context.speed, speedThreshold, speedFullEffect), 1)
        local effectivePedal = context.isBrakingByAxis and pedalFullEffect or context.brakePedal
        local pedalSeverity = math.clamp(
            (effectivePedal - pedalThreshold) / math.max(pedalFullEffect - pedalThreshold, 0.0001),
            0,
            1
        )
        setFactor(frame, "brakeLoad", massSeverity * speedSeverity * pedalSeverity)
    end

    local steeringLoadC = F.STEERING_LOAD
    local steeringSpeedThreshold = sanitizeNumber(steeringLoadC.SPEED_THRESHOLD, 4, 0)
    -- Crawler-tracked vehicles skid-steer: no steered wheels, so no in-place steering load.
    if not context.isAutomationActive
        and steeringSpeedThreshold > 0 and context.capabilities.hasCrawlerTracks ~= true
        and context.steeringLowSpeedActive
        and context.steeringGroundContact > 0 and context.steeringMoving then
        local steeringSpeedFullEffect = sanitizeNumber(
            steeringLoadC.SPEED_FULL_EFFECT,
            0,
            0,
            math.max(steeringSpeedThreshold - 0.001, 0)
        )
        local groundFrictionFullEffect = math.max(
            sanitizeNumber(steeringLoadC.GROUND_FRICTION_FULL_EFFECT, 1.0, 0),
            0.001
        )
        local lowSpeedSeverity = math.min(
            quadraticBelow(context.speed, steeringSpeedThreshold, steeringSpeedFullEffect),
            1
        )
        local groundFrictionSeverity = math.min(
            quadraticAbove(context.groundFrictionCoefficient, 0, groundFrictionFullEffect),
            1
        )
        setFactor(
            frame,
            "steeringLoad",
            lowSpeedSeverity
                * context.steeringRateFactor
                * groundFrictionSeverity
        )
    end

    if context.capabilities.frontAxleSteeringLubricationEnabled == true then
        local steeringAxleGreaseC = F.STEERING_AXLE_GREASE_DEFICIT
        setFactor(frame, "steeringAxleGreaseDeficit", linearBelow(
            context.chassisLubricationLevel,
            sanitizeNumber(steeringAxleGreaseC.LUBRICATION_THRESHOLD, 0.5),
            sanitizeNumber(steeringAxleGreaseC.FULL_EFFECT_LUBRICATION_LEVEL, 0.0)
        ))
    end
end

-- ==========================================================
--                         FUEL FACTORS
-- ==========================================================

local function evaluateGlowInjectorStress(frame, context, spec)
    if not context.isMotorStarted or context.isElectric then
        return
    end
    local components = spec.components
    local glowPlugs = components ~= nil and components.glowPlugSet or nil
    local injectors = components ~= nil and components.injectorSet or nil
    if glowPlugs == nil or glowPlugs.installed == false or injectors == nil or injectors.installed == false then
        return
    end

    local config = ADS_Config.COMPONENTS.GLOW_PLUGS
    local wear = 1 - math.clamp(tonumber(injectors.resource) or 1, 0, 1)
    local severity = quadraticAbove(wear, config.INJECTOR_WEAR_START, 1) * config.INJECTOR_WEAR_MAX_INTENSITY
    local failure = spec.activeBreakdowns ~= nil and spec.activeBreakdowns.INJECTOR_SET_FAILURE or nil
    if failure ~= nil then
        local progress = sanitizeNumber(failure.breakdownProgress, 0, 0, 1)
        severity = math.max(severity, config.INJECTOR_FAILURE_MIN_INTENSITY
            + (config.INJECTOR_FAILURE_MAX_INTENSITY - config.INJECTOR_FAILURE_MIN_INTENSITY) * progress)
    end
    local minimumLoadInfluence = config.INJECTOR_MIN_LOAD_INFLUENCE
    local loadInfluence = minimumLoadInfluence
        + (1 - minimumLoadInfluence) * math.clamp(context.dynamicMotorLoad, 0, 1)
    setFactor(frame, "glowInjectorStress", severity * loadInfluence)
end

local function evaluateFuelFactors(frame, context)
    if not context.isMotorStarted or context.isElectric then
        return
    end

    local F = ADS_Config.FACTORS
    local lowFuelC = F.LOW_FUEL_STARVATION
    local lowFuelSeverity = math.min(quadraticBelow(
        context.fuelLevel,
        sanitizeNumber(lowFuelC.FUEL_LEVEL_THRESHOLD, 0.2),
        sanitizeNumber(lowFuelC.FULL_EFFECT_FUEL_LEVEL, 0.0)
    ), 1)
    local lowFuelLoadSeverity = math.min(quadraticAbove(
        context.dynamicMotorLoad,
        sanitizeNumber(lowFuelC.LOAD_THRESHOLD, 0.3),
        sanitizeNumber(lowFuelC.FULL_EFFECT_LOAD, 1.0)
    ), 1)
    local minimumLowFuelLoadInfluence = sanitizeNumber(
        lowFuelC.MINIMUM_LOAD_INFLUENCE,
        0.25,
        0,
        1
    )
    local lowFuelLoadInfluence = minimumLowFuelLoadInfluence
        + (1 - minimumLowFuelLoadInfluence) * lowFuelLoadSeverity
    setFactor(frame, "lowFuelStarvation", lowFuelSeverity * lowFuelLoadInfluence)

    local coldFuelC = F.COLD_FUEL
    local coldFuelSeverity = math.min(quadraticBelow(
        context.fuelTemperature,
        sanitizeNumber(coldFuelC.TEMPERATURE_THRESHOLD, 0),
        sanitizeNumber(coldFuelC.FULL_EFFECT_TEMPERATURE, -15)
    ), 1)
    local coldFuelLoadSeverity = math.min(quadraticAbove(
        context.dynamicMotorLoad,
        sanitizeNumber(coldFuelC.LOAD_THRESHOLD, 0.3),
        sanitizeNumber(coldFuelC.FULL_EFFECT_LOAD, 1.0)
    ), 1)
    local minimumColdFuelLoadInfluence = sanitizeNumber(
        coldFuelC.MINIMUM_LOAD_INFLUENCE,
        0.25,
        0,
        1
    )
    local coldFuelLoadInfluence = minimumColdFuelLoadInfluence
        + (1 - minimumColdFuelLoadInfluence) * coldFuelLoadSeverity
    setFactor(frame, "coldFuel", coldFuelSeverity * coldFuelLoadInfluence)

    setFactor(frame, "engineDeposits", context.engineDepositLevel)

    local highFuelDemandC = F.HIGH_FUEL_DEMAND
    local highFuelDemandUsageRatio = math.clamp(context.fuelUsageRatio, 0, 1)
    setFactor(frame, "highFuelDemand", math.min(quadraticAbove(
        highFuelDemandUsageRatio,
        sanitizeNumber(highFuelDemandC.USAGE_RATIO_THRESHOLD, 0.8),
        sanitizeNumber(highFuelDemandC.FULL_EFFECT_USAGE_RATIO, 1.0)
    ), 1))

    local fuelFilterRestrictionC = F.FUEL_FILTER_RESTRICTION
    local fuelFilterCloggingSeverity = math.min(linearAbove(
        context.fuelFilterClogging,
        sanitizeNumber(fuelFilterRestrictionC.CLOGGING_THRESHOLD, 0.5),
        sanitizeNumber(fuelFilterRestrictionC.FULL_EFFECT_CLOGGING, 1.0)
    ), 1)
    local fuelFilterUsageSeverity = math.min(quadraticAbove(
        math.clamp(context.fuelUsageRatio, 0, 1),
        0,
        sanitizeNumber(fuelFilterRestrictionC.FULL_EFFECT_FUEL_USAGE_RATIO, 1.0)
    ), 1)
    local minimumFuelUsageInfluence = sanitizeNumber(
        fuelFilterRestrictionC.MINIMUM_FUEL_USAGE_INFLUENCE,
        0.25,
        0,
        1
    )
    local fuelFilterUsageInfluence = minimumFuelUsageInfluence
        + (1 - minimumFuelUsageInfluence) * fuelFilterUsageSeverity
    setFactor(frame, "fuelFilterRestriction", fuelFilterCloggingSeverity * fuelFilterUsageInfluence)
end

-- ==========================================================
--                    WORK PROCESS FACTORS
-- ==========================================================

local function evaluateWorkProcessFactors(frame, context)
    -- TODO(RH compatibility — harvest overload): Integrate RH's actual server-side
    -- overload signal after verifying its API. Gate it by crop processing and
    -- normalize it to 0..1; leave the factor at zero when RH is unavailable.
    -- Vanilla cutter load describes ordinary work, not overload. Do not infer
    -- overload from it or duplicate engine/PTO load penalties.
    if not context.isMotorStarted then return end
    local harvestProfile = context.capabilities.harvestProfile
    if context.isElectric and not harvestProfile then return end
    -- Ground wetness is only the grain/rice wet-crop proxy. It cannot
    -- describe abnormal loads for fresh forage, root crops or vegetables.
    if not context.isElectric and context.isHarvesting and (harvestProfile == nil
        or harvestProfile.id == "grain" or harvestProfile.id == "rice") then
        setFactor(frame, "wetCrop", context.harvestGroundWetness * context.harvestCropLoad)
    end

    -- Unloading can rotate independently of the main harvesting switch.
    if context.capabilities.workUnitLubricationEnabled == true then
        local config = ADS_Config.FACTORS.WORK_UNIT_LUBRICATION_DEFICIT
        if context.hasSplitHarvestGrease then
            local threshold, full = config.LEVEL_THRESHOLD, config.FULL_EFFECT_LEVEL
            setFactor(frame, "harvestDriveLubricationDeficit", linearBelow(context.harvestDriveLubricationLevel, threshold, full))
            setFactor(frame, "harvestProcessingLubricationDeficit", linearBelow(context.harvestProcessingLubricationLevel, threshold, full))
            setFactor(frame, "harvestUnloadingLubricationDeficit", linearBelow(context.harvestUnloadingLubricationLevel, threshold, full))
        else
            setFactor(frame, "workUnitLubricationDeficit", linearBelow(context.workUnitLubricationLevel,
                config.LEVEL_THRESHOLD, config.FULL_EFFECT_LEVEL))
        end
    end
end

-- ==========================================================
--                           UPDATE
-- ==========================================================

local function hasActiveSoilGroundReference(vehicle)
    local workAreas = vehicle.spec_workArea ~= nil and vehicle.spec_workArea.workAreas or nil
    if workAreas == nil or WorkAreaType == nil then return false end
    for _, area in ipairs(workAreas) do
        local areaType = area.type
        if areaType ~= nil and (areaType == WorkAreaType.SOWINGMACHINE or areaType == WorkAreaType.PLOW
            or areaType == WorkAreaType.PLOWSHARE or areaType == WorkAreaType.PLOW_SHARE
            or areaType == WorkAreaType.CULTIVATOR)
            and area.requiresGroundContact ~= false and area.groundReferenceNode ~= nil
            and area.groundReferenceNode.isActive == true then
            return true
        end
    end
    return false
end

local function buildImplementContext(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    local state = spec.operatingState or {}
    local hitch = spec.hitchContext or {}
    local caps = spec.implementCapabilities or {}
    local vibrationSource = hitch.isAttached and hitch.rootVehicle or nil
    if caps.header and state.headerTransportActive and not hitch.isAttached then
        vibrationSource = spec.headerTransportRoot
    end
    local chainGreaseC = ADS_Config.FACTORS.IMPLEMENT_CHAIN_GREASE_DEFICIT
    local chainLubricationState = chainGreaseC.ENABLED and ((caps.header ~= nil and caps.header.hasChains)
        or (caps.mower ~= nil and caps.mower.hasChains)
        or (caps.seeding ~= nil and ADS_ImplementState.hasMechanicalSeedMeterDrive(caps)))
        and ADS_Consumables ~= nil and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, "implementChainLubrication") or nil
    local reverseWorkApplicable = isReverseWorkApplicable(caps)
    -- FS25 stores the sign separately from speed and disables some work areas in reverse.
    local speedKmh = sanitizeNumber(state.speedKmh, 0, 0)
    local isReversing = speedKmh > 0 and (vehicle.movingDirection or 0) < 0
    local reverseWorkContact = reverseWorkApplicable and hitch.isAttached == true
        and hitch.isLowered == true and isReversing and hasActiveSoilGroundReference(vehicle)

    local jointLubricationApplicable = ADS_Consumables ~= nil
        and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "implementJointLubrication") == true
    local jointLubricationState = jointLubricationApplicable
        and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, "implementJointLubrication")
        or nil
    local bearingLubricationApplicable = ADS_Consumables ~= nil
        and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "implementBearingLubrication") == true
    local bearingLubricationState = bearingLubricationApplicable
        and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, "implementBearingLubrication")
        or nil
    local fastenersApplicable = ADS_Consumables ~= nil
        and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, "implementFasteners") == true
    local fastenersState = fastenersApplicable
        and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, "implementFasteners")
        or nil

    return {
        dtSeconds = sanitizeNumber(dt, 0, 0) / 1000,
        operatingMode = state.operatingMode or "STATIC",
        componentWearMode = state.componentWearMode or "passive",
        isAttached = hitch.isAttached == true,
        isLowered = hitch.isLowered == true,
        workAreaActive = hitch.workAreaActive == true,
        rootVehicle = hitch.rootVehicle,
        speedKmh = speedKmh,
        isMoving = state.isMoving == true,
        reverseWorkApplicable = reverseWorkApplicable,
        isReversing = isReversing,
        reverseWorkContact = reverseWorkContact,
        hasWorkContact = state.hasWorkContact == true,
        workContactSource = state.workContactSource,
        isOnFieldSoil = state.isOnFieldSoil == true,
        hasHardSurfaceContact = state.hasHardSurfaceContact == true,
        surfaceType = tostring(state.surfaceType or "none"),
        hasHydraulicMotion = state.hasHydraulicMotion == true,
        hydraulicMotionSource = state.hydraulicMotionSource,
        rawSpeedLimitKmh = sanitizeNumber(state.rawSpeedLimitKmh, 0, 0),
        speedRatio = sanitizeNumber(state.speedRatio, 0, 0),
        tillageDepthMode = state.tillageDepthMode or "none",
        maxForce = sanitizeNumber(state.maxForce, 0, 0),
        powerMultiplier = sanitizeNumber(state.powerMultiplier, 0, 0, 1),
        effectiveDraftForce = sanitizeNumber(state.effectiveDraftForce, 0, 0),
        groundType = sanitizeNumber(state.groundType, 0, 0),
        groundTypeName = tostring(state.groundTypeName or "NONE"),
        groundWetness = sanitizeNumber(state.groundWetness, 0, 0, 1),
        ambientTemperature = state.ambientTemperature ~= nil
            and sanitizeNumber(state.ambientTemperature, 0)
            or nil,
        stoneLevel = sanitizeNumber(state.stoneLevel, 0, 0),
        stoneWeight = state.stoneWeight,
        distanceBasedStones = caps.seeding ~= nil and not caps.isStonePicker and ADS_ImplementState.hasSeedRowUnits(caps),
        stoneMask = state.stoneMask == true,
        stonesEnabled = state.stonesEnabled == true,
        yawRateDegPerSec = sanitizeNumber(state.yawRateDegPerSec, 0, 0),
        signedYawRateDegPerSec = sanitizeNumber(state.signedYawRateDegPerSec, 0),
        turnCurvatureDegPerM = sanitizeNumber(state.turnCurvatureDegPerM, 0, 0),
        turnRadiusM = sanitizeNumber(state.turnRadiusM, 0, 0),
        workAreaOffsetX = sanitizeNumber(state.workAreaOffsetX, 0),
        turnDirectionRelation = tostring(state.turnDirectionRelation or "sym"),
        isPtoActive = state.isPtoActive == true,
        headerDriveActive = state.headerDriveActive == true,
        headerHarvestLoad = sanitizeNumber(state.headerHarvestLoad, 0, 0, 1),
        headerTransportActive = state.headerTransportActive == true,
        rootVibration = vibrationSource ~= nil
            and sanitizeNumber(M.get(vibrationSource, "vibration"), 0, 0, 1)
            or 0,
        isAutomationActive = isAutomationActive(vehicle)
            or (hitch.rootVehicle ~= nil and isAutomationActive(hitch.rootVehicle)),
        implementJointLubricationApplicable = jointLubricationApplicable,
        implementJointLubricationLevel = sanitizeNumber(
            jointLubricationState ~= nil and jointLubricationState.level,
            1.0,
            0.0,
            1.0
        ),
        implementBearingLubricationApplicable = bearingLubricationApplicable,
        implementBearingLubricationLevel = sanitizeNumber(
            bearingLubricationState ~= nil and bearingLubricationState.level,
            1.0,
            0.0,
            1.0
        ),
        implementChainLubricationLevel = chainLubricationState ~= nil
            and sanitizeNumber(chainLubricationState.level, 1, 0, 1) or nil,
        implementFastenersApplicable = fastenersApplicable,
        implementFastenersLevel = sanitizeNumber(
            fastenersState ~= nil and fastenersState.level,
            1.0,
            0.0,
            1.0
        ),
        capabilities = caps
    }
end

function M.getStoneWeight(level)
    local config = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil and ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT or nil
    local weight = 0
    if level == 1 then
        weight = sanitizeNumber(config ~= nil and config.SMALL_WEIGHT, 0.25, 0, 1)
    elseif level == 2 then
        weight = sanitizeNumber(config ~= nil and config.MEDIUM_WEIGHT, 0.60, 0, 1)
    elseif level >= 3 then
        weight = sanitizeNumber(config ~= nil and config.LARGE_WEIGHT, 1.00, 0, 1)
    end
    return weight
end

local function stoneSpeedFactor(config, speedKmh)
    local fullSpeed = sanitizeNumber(config ~= nil and config.FULL_EFFECT_SPEED_KMH, 15, 0.1)
    return math.min(speedKmh / fullSpeed, 1), fullSpeed
end

-- Keep short, infrequent impact peaks for diagnostics. A peak must not charge
-- an extra hit on the first metre of every strip, or survive a lift as wear.
local function applySeederStoneExposure(frame, context, impact)
    local config = ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT
    if not context.hasWorkContact or not context.stonesEnabled or context.stoneLevel <= 0
        or config.ENABLED == false or context.speedKmh <= 0 or frame.dt <= 0 then
        frame.eventImpacts.implementStoneImpact = nil
        return
    end

    local weight = context.stoneWeight or M.getStoneWeight(context.stoneLevel)
    local speedFactor = stoneSpeedFactor(config, context.speedKmh)
    if impact == nil then
        impact = { count = 0, intensity = 0, consumedBy = {} }
        frame.eventImpacts.implementStoneImpact = impact
    end
    impact.weightedKm = context.speedKmh * frame.dt / 3600000 * weight * speedFactor
end

-- The faster an implement is carried, the harder its weight loads the frame.
local function evaluateTransportSpeed(frame, context)
    local config = ADS_Config.FACTORS.IMPLEMENT_TRANSPORT_SPEED
    if config == nil or config.ENABLED == false or not context.isAttached then return end
    setFactor(frame, "implementTransportSpeed", math.min(
        quadraticAbove(context.speedKmh, config.SPEED_THRESHOLD_KMH, config.FULL_EFFECT_SPEED_KMH), 1))
end

local GRAIN_HEADER_KINDS = {auger = true, draper = true, corn = true, sorghum = true, sunflower = true}

local function getCarrierHydraulicDeficit(carrier)
    local spec = carrier and carrier.spec_AdvancedDamageSystem
    local config = ADS_Config.FACTORS.HYDRAULIC_LUBRICATION_DEFICIT
    if spec == nil or config == nil then return 0 end
    return calculateTransmissionOilLubricationDeficit(getHydraulicLubricationLevel(carrier, spec), config)
end

local function evaluateHeaderFactors(frame, vehicle, context)
    local header = context.capabilities.header
    -- TODO(Realistic Harvesting / CombineX): Verify an explicit server overload
    -- signal at crop intake. Avoid duplicate engine or PTO penalties. Native
    -- cutter load describes ordinary work, with no overload factor.
    if not context.headerDriveActive and not context.hasHydraulicMotion then return end

    local combine = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil
    local combineSpec = combine ~= nil and combine.spec_AdvancedDamageSystem or nil
    if GRAIN_HEADER_KINDS[header.kind] and context.headerHarvestLoad > 0 then
        local harvestState = combineSpec ~= nil and combineSpec.harvestState or nil
        local wetness = sanitizeNumber(harvestState ~= nil and harvestState.groundWetness, 0, 0, 1)
        setFactor(frame, "wetCrop", wetness * context.headerHarvestLoad)
    end
    if ADS_Consumables == nil or ADS_Consumables.getConsumableState == nil then return end
    if context.headerDriveActive and header.gearOilLiters ~= nil and ADS_Consumables.calculateOilLubrication ~= nil then
        local gearOil = ADS_Consumables.getConsumableState(vehicle, "gearOil")
        if gearOil ~= nil then
            local lubrication = ADS_Consumables.calculateOilLubrication(vehicle, "gearOil", gearOil)
            setFactor(frame, "gearOilLubricationDeficit", linearBelow(sanitizeNumber(lubrication, 1, 0, 1), ADS_Config.HEADER_SERVICE.OIL_DEFICIT_THRESHOLD, 0))
        end
    end

    -- Sample each active circuit once, including when the reel moves while harvesting.
    local suppliedDrive = context.headerDriveActive and header.hasHydraulicDrive
    local ownDrive = context.headerDriveActive and header.hasOwnHydraulicDrive
    local cylinders = context.hasHydraulicMotion and context.capabilities.hasHydraulicCylinders
    local ownCylinders = header.hydraulicCylindersUseOwnCircuit
    local supplied, own = 0, 0
    if suppliedDrive or (cylinders and not ownCylinders) then
        supplied = getCarrierHydraulicDeficit(combine)
    end
    if ownDrive or (cylinders and ownCylinders) then
        local oilKey = ADS_Consumables.getHydraulicOilKey(vehicle)
        local oil = ADS_Consumables.getConsumableState(vehicle, oilKey)
        own = linearBelow(sanitizeNumber(oil ~= nil and oil.quality, 1, 0, 1),
            ADS_Config.HEADER_SERVICE.OIL_DEFICIT_THRESHOLD, 0)
    end

    if suppliedDrive or ownDrive then
        -- A mixed drive can be vulnerable in either circuit. Use the strongest
        -- deficit once for the grouped drive rather than sum the same load twice.
        frame.headerDriveSupplyDeficit = suppliedDrive and supplied or 0
        frame.headerDriveOwnDeficit = ownDrive and own or 0
        setFactor(frame, "headerDriveHydraulicLubricationDeficit",
            math.max(frame.headerDriveSupplyDeficit, frame.headerDriveOwnDeficit))
    end
    if cylinders then
        setFactor(frame, "headerCylinderHydraulicLubricationDeficit", ownCylinders and own or supplied)
    end
end

local function evaluateWorkOverspeed(frame, contact, limit, ratio)
    local overspeedConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
        and ADS_Config.FACTORS.IMPLEMENT_WORK_OVERSPEED or nil
    if (overspeedConfig == nil or overspeedConfig.ENABLED ~= false)
        and contact == true
        and limit > 0.1 then
        local threshold = sanitizeNumber(overspeedConfig ~= nil and overspeedConfig.SPEED_RATIO_THRESHOLD, 1.05, 0.1)
        local fullRatio = math.max(
            sanitizeNumber(overspeedConfig ~= nil and overspeedConfig.FULL_EFFECT_SPEED_RATIO, 1.50, threshold + 0.05),
            threshold + 0.05
        )
        setFactor(frame, "implementWorkOverspeed", math.min(quadraticAbove(ratio, threshold, fullRatio), 1))
    end
end

local function evaluateImplementService(frame, context)
    if context.implementJointLubricationApplicable == true then
        local jointGreaseC = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
            and ADS_Config.FACTORS.IMPLEMENT_JOINT_GREASE_DEFICIT or {}
        setFactor(frame, "implementJointGreaseDeficit", linearBelow(
            context.implementJointLubricationLevel,
            sanitizeNumber(jointGreaseC.LUBRICATION_THRESHOLD, 0.5),
            sanitizeNumber(jointGreaseC.FULL_EFFECT_LUBRICATION_LEVEL, 0.0)
        ))
    end

    if context.implementBearingLubricationApplicable == true then
        local bearingGreaseC = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
            and ADS_Config.FACTORS.IMPLEMENT_BEARING_GREASE_DEFICIT or {}
        setFactor(frame, "implementBearingGreaseDeficit", linearBelow(
            context.implementBearingLubricationLevel,
            sanitizeNumber(bearingGreaseC.LUBRICATION_THRESHOLD, 0.5),
            sanitizeNumber(bearingGreaseC.FULL_EFFECT_LUBRICATION_LEVEL, 0.0)
        ))
    end

    if context.implementChainLubricationLevel ~= nil then
        local chainGreaseC = ADS_Config.FACTORS.IMPLEMENT_CHAIN_GREASE_DEFICIT
        setFactor(frame, "implementChainGreaseDeficit", quadraticBelow(
            context.implementChainLubricationLevel,
            chainGreaseC.LUBRICATION_THRESHOLD,
            chainGreaseC.FULL_EFFECT_LUBRICATION_LEVEL
        ))
    end

    if context.implementFastenersApplicable == true then
        local fastenersC = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
            and ADS_Config.FACTORS.IMPLEMENT_LOOSE_FASTENERS or {}
        setFactor(frame, "implementLooseFasteners", linearBelow(
            context.implementFastenersLevel,
            sanitizeNumber(fastenersC.TIGHTNESS_THRESHOLD, 0.50),
            sanitizeNumber(fastenersC.FULL_EFFECT_LEVEL, 0.0)
        ))
    end
end

local function evaluateMowerFactors(frame, vehicle, profile, powered)
    local drive, load, merging = ADS_Mowers.getActivity(vehicle)
    if merging and profile.hasOwnHydraulicDrive then
        local oil = ADS_Consumables.getConsumableState(vehicle, ADS_Consumables.getHydraulicOilKey(vehicle))
        setFactor(frame, "mowerMergerHydraulicLubricationDeficit",
            linearBelow(sanitizeNumber(oil and oil.quality, 1, 0, 1), ADS_Config.HEADER_SERVICE.OIL_DEFICIT_THRESHOLD, 0))
    end
    if drive and profile.gearOilLiters > 0 then
        local oil = ADS_Consumables.getConsumableState(vehicle, "gearOil")
        if oil then
            local lubrication = ADS_Consumables.calculateOilLubrication(vehicle, "gearOil", oil)
            setFactor(frame, "gearOilLubricationDeficit",
                linearBelow(lubrication or 1, ADS_Config.HEADER_SERVICE.OIL_DEFICIT_THRESHOLD, 0))
        end
    end
    if not powered then return end
    local limit = vehicle.getRawSpeedLimit and vehicle:getRawSpeedLimit() or vehicle.speedLimit or 0
    evaluateWorkOverspeed(frame, load > 0, limit, limit > 0 and powered.speed / limit or 0)
    local consumables = vehicle.spec_AdvancedDamageSystem.consumables or {}
    local joints, chain, bolts = consumables.implementJointLubrication, consumables.implementChainLubrication,
        consumables.implementFasteners
    evaluateImplementService(frame, {
        implementJointLubricationApplicable = profile.hasJoints and joints ~= nil,
        implementJointLubricationLevel = joints and joints.level or 1,
        implementChainLubricationLevel = profile.hasChains and chain and chain.level or nil,
        implementFastenersApplicable = bolts ~= nil, implementFastenersLevel = bolts and bolts.level or 1
    })
    setFactor(frame, "implementVibration", frame.values.vibration or 0)
end

local function evaluateImplementFactors(frame, context, runtime)
    local hasSoilTools = context.capabilities ~= nil and context.capabilities.hasSoilTools == true
    if context.reverseWorkContact then
        local ratio = context.speedKmh / ADS_Config.FACTORS.IMPLEMENT_REVERSE_WORK_FULL_SPEED_KMH
        setFactor(frame, "implementReverseWork", math.min(ratio * ratio, 1))
    end

    local stoneImpact = frame.eventImpacts ~= nil and frame.eventImpacts.implementStoneImpact or nil
    if context.distanceBasedStones and (stoneImpact ~= nil or context.stoneLevel > 0) then
        applySeederStoneExposure(frame, context, stoneImpact)
    end
    setFactor(frame, "implementStoneImpact", stoneImpact ~= nil and math.min(stoneImpact.intensity, 1) or 0)

    local turnConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil and ADS_Config.FACTORS.IMPLEMENT_TURN_IN_SOIL or nil
    if (turnConfig == nil or turnConfig.ENABLED ~= false)
        and hasSoilTools
        and context.hasWorkContact == true then
        local safeCurv = sanitizeNumber(turnConfig ~= nil and turnConfig.SAFE_CURVATURE_DEG_PER_M, 1.6, 0)
        local fullCurv = math.max(
            sanitizeNumber(turnConfig ~= nil and turnConfig.FULL_EFFECT_CURVATURE_DEG_PER_M, 6.0, safeCurv + 0.1),
            safeCurv + 0.1
        )
        local baseSeverity = math.min(quadraticAbove(context.turnCurvatureDegPerM, safeCurv, fullCurv), 1)

        local depthMultipliers = turnConfig ~= nil and turnConfig.DEPTH_MULTIPLIERS or nil
        local defaultDepthWeights = {
            subsoiler = 1.25,
            plow = 1.15,
            deep = 1.00,
            shallow = 0.75,
            none = 1.00
        }
        local depthMode = context.tillageDepthMode
        local defaultDepth = defaultDepthWeights[depthMode] or 1.00
        local depthK = sanitizeNumber(depthMultipliers ~= nil and depthMultipliers[depthMode] or nil, defaultDepth, 0)

        local dirK = 1.00
        if context.turnDirectionRelation == "with" then
            dirK = sanitizeNumber(turnConfig ~= nil and turnConfig.WITH_FURROW_MULTIPLIER, 0.80, 0)
        elseif context.turnDirectionRelation == "against" then
            dirK = sanitizeNumber(turnConfig ~= nil and turnConfig.AGAINST_FURROW_MULTIPLIER, 1.25, 0)
        end

        local minSpeedScale = sanitizeNumber(turnConfig ~= nil and turnConfig.MIN_SPEED_SCALE, 0.70, 0, 1)
        local fullSpeedKmh = math.max(sanitizeNumber(turnConfig ~= nil and turnConfig.FULL_SPEED_KMH, 12.0, 0.1), 0.1)
        local speedK = minSpeedScale + (1 - minSpeedScale) * math.min(math.max(sanitizeNumber(context.speedKmh, 0, 0) / fullSpeedKmh, 0), 1)
        setFactor(frame, "implementTurnInSoil", math.min(baseSeverity * depthK * dirK * speedK, 1))
    end

    local entryShock = frame.eventImpacts ~= nil and frame.eventImpacts.implementEntryShock or nil
    setFactor(frame, "implementEntryShock", entryShock ~= nil and math.min(entryShock.intensity, 1) or 0)

    evaluateWorkOverspeed(frame, context.hasWorkContact, context.rawSpeedLimitKmh, context.speedRatio)

    local frozenConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
        and ADS_Config.FACTORS.IMPLEMENT_FROZEN_SOIL or nil
    local frozenThreshold = sanitizeNumber(frozenConfig ~= nil and frozenConfig.TEMP_THRESHOLD, 0.0)
    local isSubZero = context.ambientTemperature ~= nil and context.ambientTemperature <= frozenThreshold

    local wetConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
        and ADS_Config.FACTORS.IMPLEMENT_WET_SOIL or nil
    if (wetConfig == nil or wetConfig.ENABLED ~= false)
        and hasSoilTools
        and context.hasWorkContact == true
        and not isSubZero then
        local threshold = sanitizeNumber(wetConfig ~= nil and wetConfig.WETNESS_THRESHOLD, 0.20, 0, 1)
        local fullWetness = math.max(
            sanitizeNumber(wetConfig ~= nil and wetConfig.FULL_EFFECT_WETNESS, 1.00, threshold + 0.05),
            threshold + 0.05
        )
        setFactor(frame, "implementWetSoil", math.min(quadraticAbove(context.groundWetness, threshold, fullWetness), 1))
    end

    if (frozenConfig == nil or frozenConfig.ENABLED ~= false)
        and hasSoilTools
        and context.hasWorkContact == true
        and context.ambientTemperature ~= nil then
        local fullFrozenTemp = math.min(
            sanitizeNumber(frozenConfig ~= nil and frozenConfig.FULL_EFFECT_TEMP, -6.0),
            frozenThreshold - 0.1
        )
        setFactor(frame, "implementFrozenSoil", math.min(quadraticBelow(context.ambientTemperature, frozenThreshold, fullFrozenTemp), 1))
    end

    local hardConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
        and ADS_Config.FACTORS.IMPLEMENT_HARD_SURFACE_DRAG or nil
    if (hardConfig == nil or hardConfig.ENABLED ~= false)
        and context.hasHardSurfaceContact == true then
        local minSpeed = sanitizeNumber(hardConfig ~= nil and hardConfig.MIN_SPEED_KMH, 1.0, 0)
        local fullSpeed = math.max(
            sanitizeNumber(hardConfig ~= nil and hardConfig.FULL_EFFECT_SPEED_KMH, 10.0, minSpeed + 0.1),
            minSpeed + 0.1
        )
        setFactor(frame, "implementHardSurfaceDrag", linearAbove(context.speedKmh, minSpeed, fullSpeed))
    end

    -- A spinning drive can keep a mower or header in WORK_CONTACT over a cleared strip.
    local mowerTransport = context.capabilities and context.capabilities.mower
        and context.isMoving and not context.hasWorkContact
    if context.headerTransportActive or (context.isAttached and (context.operatingMode == "TRANSPORT" or mowerTransport)) then
        local vibration = ADS_Config.FACTORS.IMPLEMENT_VIBRATION
        if vibration == nil or vibration.ENABLED ~= false then
            setFactor(frame, "implementVibration", context.rootVibration)
        end
        -- Trailer-carried headers receive vibration but fail the speed factor's hitch check.
        evaluateTransportSpeed(frame, context)
    end

    evaluateImplementService(frame, context)
end

local function buildImplementDiagnostics(context, runtime, frame)
    local stoneConfig = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil and ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT or nil
    local fullSpeed = math.max(sanitizeNumber(stoneConfig ~= nil and stoneConfig.FULL_EFFECT_SPEED_KMH, 15.0, 0.1), 0.1)
    local rText = (context.turnRadiusM > 0 and context.turnRadiusM < 999)
        and string.format("%.1fm", context.turnRadiusM)
        or "inf"
    local entryShock = frame ~= nil and frame.eventImpacts ~= nil and frame.eventImpacts.implementEntryShock or nil
    local lastEntry = runtime ~= nil and runtime.lastEntryShock or nil
    local stoneImpact = frame ~= nil and frame.eventImpacts ~= nil and frame.eventImpacts.implementStoneImpact or nil
    local lastStone = runtime ~= nil and runtime.lastStoneImpact or nil

    return {
        implementStoneImpact = context.distanceBasedStones
            and string.format("drill lvl=%d speed=%.1f/%.0f km/h | weighted distance=%.3f m",
                context.stoneLevel, context.speedKmh, fullSpeed,
                (stoneImpact ~= nil and stoneImpact.weightedKm or 0) * 1000)
            or lastStone ~= nil and string.format(
                "last lvl=%d spd=%.1f/%.0f I%.2f (#%d); events %d | now work=%d stonesOn=%d lvl=%d mask=%d",
                lastStone.level,
                lastStone.speedKmh,
                lastStone.fullSpeedKmh,
                lastStone.intensity,
                lastStone.sequence,
                stoneImpact ~= nil and stoneImpact.count or 0,
                context.hasWorkContact and 1 or 0,
                context.stonesEnabled and 1 or 0,
                math.floor(sanitizeNumber(context.stoneLevel, 0, 0)),
                context.stoneMask and 1 or 0
            )
            or string.format(
                "work=%d stonesOn=%d lvl=%d mask=%d spd=%.1f/%.0f km/h",
                context.hasWorkContact and 1 or 0,
                context.stonesEnabled and 1 or 0,
                math.floor(sanitizeNumber(context.stoneLevel, 0, 0)),
                context.stoneMask and 1 or 0,
                sanitizeNumber(context.speedKmh, 0, 0),
                fullSpeed
            ),
        implementReverseWork = string.format(
            "app=%d reverse=%d lowered=%d contact=%d spd=%.1f/%.1f km/h",
            context.reverseWorkApplicable and 1 or 0,
            context.isReversing and 1 or 0,
            context.isLowered and 1 or 0,
            context.reverseWorkContact and 1 or 0,
            context.isReversing and context.speedKmh or 0,
            ADS_Config.FACTORS.IMPLEMENT_REVERSE_WORK_FULL_SPEED_KMH
        ),
        implementTurnInSoil = string.format(
            "work=%d curv=%.2f/m R=%s depth=%s dir=%s(off=%.2f) spd=%.1f",
            context.hasWorkContact and 1 or 0,
            context.turnCurvatureDegPerM,
            rText,
            context.tillageDepthMode,
            context.turnDirectionRelation,
            context.workAreaOffsetX,
            context.speedKmh
        ),
        implementEntryShock = lastEntry ~= nil
            and string.format(
                "last %.1f/%.0f (r%.2f) I%.2f (#%d); events %d",
                lastEntry.speedKmh,
                lastEntry.refSpeedKmh,
                lastEntry.speedRatio,
                lastEntry.intensity,
                lastEntry.sequence,
                entryShock ~= nil and entryShock.count or 0
            )
            or "",
        implementWorkOverspeed = string.format(
            "work=%d spd=%.1f/%.0f (r%.2f)",
            context.hasWorkContact and 1 or 0,
            context.speedKmh,
            context.rawSpeedLimitKmh,
            context.speedRatio
        ),
        implementWetSoil = string.format(
            "work=%d wet=%.2f",
            context.hasWorkContact and 1 or 0,
            sanitizeNumber(context.groundWetness, 0, 0, 1)
        ),
        implementFrozenSoil = string.format(
            "work=%d T=%s",
            context.hasWorkContact and 1 or 0,
            context.ambientTemperature ~= nil and string.format("%.1fC", context.ambientTemperature) or "n/a"
        ),
        implementHardSurfaceDrag = string.format(
            "hard=%d surf=%s spd=%.1f km/h",
            context.hasHardSurfaceContact and 1 or 0,
            tostring(context.surfaceType or "none"),
            sanitizeNumber(context.speedKmh, 0, 0)
        ),
        implementVibration = string.format(
            "mode=%s rootVib=%.2f",
            tostring(context.operatingMode or "STATIC"),
            sanitizeNumber(context.rootVibration, 0, 0, 1)
        ),
        implementTransportSpeed = string.format(
            "mode=%s spd=%.1f",
            tostring(context.operatingMode or "STATIC"),
            sanitizeNumber(context.speedKmh, 0, 0)
        ),
        implementJointGreaseDeficit = string.format(
            "app=%d lvl=%.0f%%",
            context.implementJointLubricationApplicable and 1 or 0,
            sanitizeNumber(context.implementJointLubricationLevel, 1, 0, 1) * 100
        ),
        implementBearingGreaseDeficit = string.format(
            "app=%d lvl=%.0f%%",
            context.implementBearingLubricationApplicable and 1 or 0,
            sanitizeNumber(context.implementBearingLubricationLevel, 1, 0, 1) * 100
        ),
        implementChainGreaseDeficit = context.implementChainLubricationLevel ~= nil
            and string.format("lvl=%.0f%%", context.implementChainLubricationLevel * 100) or nil,
        implementLooseFasteners = string.format(
            "app=%d lvl=%.0f%%",
            context.implementFastenersApplicable and 1 or 0,
            sanitizeNumber(context.implementFastenersLevel, 1, 0, 1) * 100
        )
    }
end

local function evaluatePtoEngagement(frame, runtime, collectDebug)
    local shock = frame.eventImpacts.ptoEngagementShock
    setFactor(frame, "ptoEngagementShock", shock ~= nil and math.min(shock.intensity, 1) or 0)
    if collectDebug then
        local lastShock = runtime.lastPtoEngagement
        frame.diagnostics.ptoEngagementShock = lastShock ~= nil
            and string.format("last R%.2f I%.2f; events %d", lastShock.rpmRatio,
                lastShock.intensity, shock ~= nil and shock.count or 0) or ""
    end
end

function M.update(vehicle, dt, inactive, ptoLoadData)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isServer or vehicle:getIsADSExcluded() then
        return spec ~= nil and spec.factorFrame or nil
    end

    local runtime = ensureRuntimeState(spec, "motorized")
    if inactive then
        -- A late wake-up must not apply its current load to past parked time,
        -- or consume events that have just been queued by the activating action.
        -- Existing overload/start durations still recover while the machine rests.
        spec.luggingTutorialTimer = 0
        spec.wheelSlipTutorialTimer = 0
        spec.alternatorLoadTutorialTimer = 0
        local context = {dtSeconds = sanitizeNumber(dt, 0, 0) / 1000,
            isMotorStarted = false, isImplementOperating = false, isStarterEngaged = false, isElectric = false}
        updatePullOverloadRuntime(runtime, context, ADS_Config.FACTORS.PULL_OVERLOAD)
        updateCrankingRuntime(runtime, context, ADS_Config.FACTORS.CRANKING)
        spec.factorFrame = {version = M.FRAME_VERSION,
            generation = sanitizeNumber(spec.factorFrame ~= nil and spec.factorFrame.generation or 0, 0, 0) + 1,
            dt = sanitizeNumber(dt, 0, 0), values = createEmptyValues("motorized", nil, true), diagnostics = {}, events = {}, eventImpacts = {}}
        return spec.factorFrame
    end
    local context = buildContext(vehicle, dt, ptoLoadData)
    local frame = {
        version = M.FRAME_VERSION,
        generation = sanitizeNumber(spec.factorFrame ~= nil and spec.factorFrame.generation or 0, 0, 0) + 1,
        dt = sanitizeNumber(dt, 0, 0),
        values = createEmptyValues("motorized"),
        diagnostics = {},
        events = runtime.pendingEvents,
        eventImpacts = runtime.pendingEventImpacts
    }
    runtime.pendingEvents = {}
    runtime.pendingEventImpacts = {}
    runtime.ptoEngagementTrackingReady = true

    updatePullOverloadRuntime(runtime, context, ADS_Config.FACTORS.PULL_OVERLOAD)
    updateCrankingRuntime(runtime, context, ADS_Config.FACTORS.CRANKING)

    evaluateEngineFactors(frame, context, spec)
    evaluateTransmissionHydraulicLubricationFactors(frame, context)
    evaluateTransmissionFactors(frame, context, runtime, spec)
    evaluateHydraulicFactors(frame, context, vehicle)
    evaluateCoolingFactors(frame, context)
    evaluateElectricalFactors(frame, context, runtime, spec)
    evaluateChassisFactors(frame, context)
    evaluateFuelFactors(frame, context)
    evaluateGlowInjectorStress(frame, context, spec)
    evaluateWorkProcessFactors(frame, context)
    if context.capabilities.mower then evaluateMowerFactors(frame, vehicle, context.capabilities.mower, context) end
    local collectDebug = shouldCollectDebugData()
    if collectDebug then
        frame.diagnostics = buildDiagnostics(context, runtime)
    end
    evaluatePtoEngagement(frame, runtime, collectDebug)

    spec.factorFrame = frame
    return frame
end

local function evaluateFrontLoaderFactors(frame, vehicle)
    local carrier = vehicle:getAttacherVehicle()
    if carrier == nil or carrier.getIsMotorStarted == nil or not carrier:getIsMotorStarted() then return end

    local spec = carrier.spec_AdvancedDamageSystem or {}
    local vib = spec.chassisVibState or {}
    local vibration = sanitizeNumber(vib.smoothed, 0, 0)
    local automation = isAutomationActive(carrier)
    if not ADS_Consumables.isLoaderEquipmentActive(vehicle) then
        setFactor(frame, "hydraulicShock", calculateBoomTransportShock(carrier, vehicle,
            vibration, automation))
        return
    end
    local state = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState(carrier) or nil
    local grease = ADS_Consumables.getConsumableState(vehicle, "implementJointLubrication")
    local payload, machineMass = 0, 0
    if state == nil then
        -- The same mass fallback as the built-in hydraulics, scoped to the boom.
        local armMass = ADS_VehicleProfile.getOwnMassTons(vehicle)
        payload = math.max(ADS_VehicleState.getHitchLoadMass(vehicle) - armMass, 0)
        machineMass = ADS_VehicleProfile.getOwnMassTons(carrier) + armMass
    end

    local context = {
        isLoaderEquipmentActive = true,
        isAutomationActive = automation,
        loaderLubricationLevel = grease ~= nil and grease.level or 1,
        totalMass = machineMass,
        operatingMass = payload,
        liftedMass = payload,
        workHydraulicOilTemperature = sanitizeNumber(spec.hydraulicOilTemperature or spec.transmissionTemperature,
            20, -100, 250),
        hydraulicPressureRatio = state ~= nil and ADS_Hydraulic.getWorkPressureRatio(carrier, vehicle) or nil,
        hydraulicHeldLoadRatio = state ~= nil and ADS_Hydraulic.getHeldLoadRatio(carrier, vehicle) or 0,
        hydraulicViscosityRatio = state ~= nil and state.viscosityRatio or nil,
        hydraulicOilTemperature = state ~= nil and state.oilTemperature or nil,
        hasOwnHydraulicOil = state ~= nil and state.hasOwnOilTemperature == true,
        vibration = vibration,
        vibrationFieldMultiplier = sanitizeNumber(vib.fieldMultiplier, 1, 0)
    }
    setFactor(frame, "hydraulicLubricationDeficit", calculateTransmissionOilLubricationDeficit(
        getHydraulicLubricationLevel(carrier, spec), ADS_Config.FACTORS.HYDRAULIC_LUBRICATION_DEFICIT))
    evaluateHydraulicEquipmentFactors(frame, context)
    evaluateVibration(frame, context)
end

local function evaluateSeederHydraulicDiagnostics(frame, vehicle, carrier)
    local state = ADS_Hydraulic ~= nil and ADS_Hydraulic.getState(carrier) or nil
    if state == nil or not state.isRunning then return end

    -- The tractor's aggregate pressure may be set by steering or another tool.
    -- Even this seeder's own folding cylinders do not load its hydraulic motor.
    local context = {
        hydraulicPressureRatio = ADS_Hydraulic.getWorkPressureRatio(carrier, vehicle, ADS_Hydraulic.FUNCTIONS.MOTOR),
        hydraulicViscosityRatio = state.viscosityRatio,
        hydraulicOilTemperature = state.oilTemperature,
        hasOwnHydraulicOil = state.hasOwnOilTemperature == true,
        isAutomationActive = isAutomationActive(carrier)
    }
    evaluateHydraulicOilFactors(frame, context)
    if context.hydraulicViscosityRatio ~= nil and context.hydraulicPressureRatio ~= nil then
        frame.diagnostics.coldHydraulicOil = describeColdHydraulicOil(context)
    end
    frame.diagnostics.hydraulicOverheat = describeHydraulicOverheat(context)
end

function M.updateImplement(vehicle, dt, inactive)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or not vehicle.isServer
        or (vehicle.getIsADSImplementExcluded ~= nil and vehicle:getIsADSImplementExcluded())
        or spec.isExcludedByPlayer then
        return spec ~= nil and spec.factorFrame or nil
    end

    local domain = getVehicleDomain(vehicle)
    local capabilities = spec.implementCapabilities
    local runtime = ensureRuntimeState(spec, "implement")
    if inactive then
        spec.factorFrame = {
            version = M.FRAME_VERSION,
            generation = sanitizeNumber(spec.factorFrame ~= nil and spec.factorFrame.generation or 0, 0, 0) + 1,
            dt = sanitizeNumber(dt, 0, 0),
            values = createEmptyValues(domain, capabilities, true),
            diagnostics = {},
            events = {},
            eventImpacts = {}
        }
        return spec.factorFrame
    end

    local frame = {
        version = M.FRAME_VERSION,
        generation = sanitizeNumber(spec.factorFrame ~= nil and spec.factorFrame.generation or 0, 0, 0) + 1,
        dt = sanitizeNumber(dt, 0, 0),
        values = createEmptyValues(domain, capabilities),
        diagnostics = {},
        events = runtime.pendingEvents,
        eventImpacts = runtime.pendingEventImpacts
    }
    runtime.pendingEvents = {}
    runtime.pendingEventImpacts = {}

    local collectDebug = (domain ~= "frontLoader" or isPtoEngagementApplicable(capabilities))
        and shouldCollectDebugData()
    if domain == "frontLoader" then
        evaluateFrontLoaderFactors(frame, vehicle)
    else
        local context = buildImplementContext(vehicle, dt)
        evaluateImplementFactors(frame, context, runtime)
        if capabilities ~= nil and capabilities.header ~= nil then evaluateHeaderFactors(frame, vehicle, context) end
        if capabilities and capabilities.mower then
            evaluateMowerFactors(frame, vehicle, capabilities.mower)
            if context.isAttached and context.hasHydraulicMotion and capabilities.hasHydraulicCylinders then
                local carrier = context.rootVehicle
                if carrier and not carrier.isDeleted and not carrier.isDeleting
                    and (not carrier.getIsADSExcluded or not carrier:getIsADSExcluded()) then
                    setFactor(frame, "headerCylinderHydraulicLubricationDeficit", getCarrierHydraulicDeficit(carrier))
                end
            end
        end
        if collectDebug then
            frame.diagnostics = buildImplementDiagnostics(context, runtime, frame)
        end
        if context.isAttached and context.rootVehicle ~= nil and hasSeederHydraulicMotor(capabilities) then
            evaluateSeederHydraulicDiagnostics(frame, vehicle, context.rootVehicle)
        end
    end
    if isPtoEngagementApplicable(capabilities) then
        evaluatePtoEngagement(frame, runtime, collectDebug)
    end

    spec.factorFrame = frame
    return frame
end

-- ==========================================================
--                           GETTERS
-- ==========================================================

function M.getFrame(vehicle)
    local spec = getFactorSpec(vehicle)
    return spec ~= nil and spec.factorFrame or nil
end

function M.get(vehicle, factorId, assemblyId)
    local frame = M.getFrame(vehicle)
    if factorId == nil then
        return 0
    end
    factorId = M.FACTOR_ALIASES[factorId] or factorId
    local scoped = assemblyId ~= nil and frame ~= nil and frame.hydraulicWearScopes ~= nil
        and frame.hydraulicWearScopes[assemblyId] or nil
    if scoped ~= nil and scoped[factorId] ~= nil then return scoped[factorId] end
    return frame ~= nil and frame.values ~= nil and sanitizeNumber(frame.values[factorId], 0, 0) or 0
end

function M.recordEvent(vehicle, eventId, count)
    local spec, domain = getFactorSpec(vehicle)
    if spec == nil or not vehicle.isServer or eventId == nil then
        return false
    end

    local runtime = ensureRuntimeState(spec, domain)
    local resolvedCount = math.max(math.floor(sanitizeNumber(count, 1, 0)), 0)
    if resolvedCount <= 0 then
        return false
    end
    runtime.pendingEvents[eventId] = math.max(
        math.floor(sanitizeNumber(runtime.pendingEvents[eventId], 0, 0)),
        0
    ) + resolvedCount
    return true
end

function M.recordEventImpact(vehicle, eventId, intensity)
    local spec, domain = getFactorSpec(vehicle)
    if spec == nil or not vehicle.isServer or eventId == nil then
        return false
    end
    intensity = sanitizeNumber(intensity, 0, 0, 1)
    if intensity <= 0 then
        return false
    end
    local runtime = ensureRuntimeState(spec, domain)
    local impact = runtime.pendingEventImpacts[eventId]
    if impact == nil then
        impact = {intensity = 0, count = 0, consumedBy = {}}
        runtime.pendingEventImpacts[eventId] = impact
    end
    impact.intensity = impact.intensity + intensity
    impact.count = impact.count + 1
    recordEventDisplayPeak(runtime, eventId, intensity)
    return true
end

local function queuePtoEngagement(vehicle, runtime, rpmRatio, intensity, now)
    local impact = runtime.pendingEventImpacts.ptoEngagementShock
    if impact == nil then
        impact = {intensity = 0, count = 0, consumedBy = {}}
        runtime.pendingEventImpacts.ptoEngagementShock = impact
    end
    impact.intensity = impact.intensity + intensity
    impact.count = impact.count + 1
    local sequence = sanitizeNumber(runtime.lastPtoEngagement ~= nil
        and runtime.lastPtoEngagement.sequence, 0, 0)
    if intensity > 0 then sequence = sequence + 1 end
    -- Nested diagnostics stay out of the numeric runtime save map and streams.
    runtime.lastPtoEngagement = {rpmRatio = rpmRatio, intensity = intensity, sequence = sequence, time = now}
    M.recordEvent(vehicle, "ptoEngagementShock", 1)
    if intensity > 0 then
        recordEventDisplayPeak(runtime, "ptoEngagementShock", intensity, now)
    end
end

function M.recordPtoEngagement(vehicle, rpmRatio, implements)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local config = ADS_Config.FACTORS.PTO_ENGAGEMENT_SHOCK
    if spec == nil or not vehicle.isServer or config.ENABLED ~= true or isAutomationActive(vehicle) then
        return false
    end
    local runtime = ensureRuntimeState(spec, "motorized")
    if runtime.ptoEngagementTrackingReady ~= true then
        return false
    end
    rpmRatio = sanitizeNumber(rpmRatio, 0, 0)
    local intensity = math.min(quadraticAbove(rpmRatio,
        sanitizeNumber(config.RPM_THRESHOLD, 0.60),
        sanitizeNumber(config.FULL_EFFECT_RPM, 1.00)), 1)
    local now = intensity > 0 and getSimulationTime() or nil
    queuePtoEngagement(vehicle, runtime, rpmRatio, intensity, now)
    if implements ~= nil then
        for implement in pairs(implements) do
            local implementSpec = implement.spec_AdvancedDamageSystemImplement
            if implement.isServer == true and implementSpec ~= nil and not implementSpec.isExcludedByPlayer
                and isPtoEngagementApplicable(implementSpec.implementCapabilities)
                and (implement.getIsADSExcluded == nil or not implement:getIsADSExcluded())
                and (implement.getIsADSImplementExcluded == nil or not implement:getIsADSImplementExcluded())
                and not isAutomationActive(implement) then
                queuePtoEngagement(implement, ensureRuntimeState(implementSpec, "implement"), rpmRatio, intensity, now)
            end
        end
    end
    return true
end

function M.recordImplementEntryShock(vehicle, entrySpeedKmh, rawSpeedLimitKmh, now)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or vehicle.isServer ~= true
        or (vehicle.getIsADSImplementExcluded ~= nil and vehicle:getIsADSImplementExcluded())
        or spec.isExcludedByPlayer
        or spec.implementCapabilities == nil
        or spec.implementCapabilities.hasSoilTools ~= true then
        return false
    end

    local config = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
        and ADS_Config.FACTORS.IMPLEMENT_ENTRY_SHOCK or nil
    if config ~= nil and config.ENABLED == false then
        return false
    end

    if isAutomationActive(vehicle)
        or (spec.hitchContext ~= nil and spec.hitchContext.rootVehicle ~= nil and isAutomationActive(spec.hitchContext.rootVehicle)) then
        return false
    end

    local rawLimit = sanitizeNumber(rawSpeedLimitKmh, 0, 0)
    local defaultRefSpeed = sanitizeNumber(config ~= nil and config.DEFAULT_REFERENCE_SPEED_KMH, 12.0, 0.1)
    local refSpeed = rawLimit > 0.1 and rawLimit or defaultRefSpeed
    local resolvedEntrySpeed = sanitizeNumber(entrySpeedKmh, 0, 0)
    local speedRatio = resolvedEntrySpeed / math.max(refSpeed, 0.1)
    local safeRatio = sanitizeNumber(config ~= nil and config.SAFE_SPEED_RATIO, 0.50, 0)
    local fullRatio = math.max(
        sanitizeNumber(config ~= nil and config.FULL_EFFECT_SPEED_RATIO, 1.00, safeRatio + 0.05),
        safeRatio + 0.05
    )
    local intensity = math.min(quadraticAbove(speedRatio, safeRatio, fullRatio), 1)

    local runtime = ensureRuntimeState(spec, "implement")
    local impact = runtime.pendingEventImpacts.implementEntryShock
    if impact == nil then
        impact = {intensity = 0, count = 0, consumedBy = {}}
        runtime.pendingEventImpacts.implementEntryShock = impact
    end
    impact.intensity = impact.intensity + intensity
    impact.count = impact.count + 1

    local sequence = sanitizeNumber(
        runtime.lastEntryShock ~= nil and runtime.lastEntryShock.sequence,
        0,
        0
    )
    if intensity > 0 then
        sequence = sequence + 1
    end
    -- Nested diagnostics stay out of the numeric runtime save map and streams.
    runtime.lastEntryShock = {
        time = now or getSimulationTime(),
        speedKmh = resolvedEntrySpeed,
        refSpeedKmh = refSpeed,
        speedRatio = speedRatio,
        intensity = intensity,
        sequence = sequence
    }

    M.recordEvent(vehicle, "implementEntryShock", 1)
    if intensity > 0 then
        recordEventDisplayPeak(runtime, "implementEntryShock", intensity, now)
    end
    return true
end

function M.recordImplementStoneImpact(vehicle, stoneLevel, speedKmh, now)
    local mower = vehicle and vehicle.spec_mower and ADS_Mowers and ADS_Mowers.getProfile(vehicle)
    if mower and not ADS_Mowers.getActivity(vehicle) then return false end
    local spec = vehicle and (vehicle.spec_AdvancedDamageSystemImplement
        or (mower and vehicle.spec_AdvancedDamageSystem)) or nil
    if spec == nil or vehicle.isServer ~= true
        or (vehicle.getIsADSImplementExcluded ~= nil and vehicle:getIsADSImplementExcluded())
        or spec.isExcludedByPlayer
        or (spec.implementCapabilities ~= nil and spec.implementCapabilities.isStonePicker == true) then
        return false
    end

    -- Require confirmed working-element contact for headers and mowers.
    -- Native stoneLastState only describes the density map under the full area.
    local header = spec.implementCapabilities ~= nil and spec.implementCapabilities.header or nil
    if header ~= nil and (header.highCut or spec.operatingState == nil
        or spec.operatingState.headerDriveActive ~= true) then return false end

    local config = ADS_Config ~= nil and ADS_Config.FACTORS ~= nil
        and ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT or nil
    if config ~= nil and config.ENABLED == false then
        return false
    end

    local level = math.floor(sanitizeNumber(stoneLevel, 0, 0))
    local weight = M.getStoneWeight(level)
    if weight <= 0 then
        return false
    end

    local resolvedSpeed = sanitizeNumber(speedKmh, 0, 0)
    local speedFactor, fullSpeed = stoneSpeedFactor(config, resolvedSpeed)
    local intensity = math.min(weight * speedFactor, 1)

    local runtime = ensureRuntimeState(spec, getVehicleDomain(vehicle))
    local impact = runtime.pendingEventImpacts.implementStoneImpact
    if impact == nil then
        impact = {intensity = 0, count = 0, consumedBy = {}}
        runtime.pendingEventImpacts.implementStoneImpact = impact
    end
    impact.intensity = impact.intensity + intensity
    impact.count = impact.count + 1

    local sequence = sanitizeNumber(
        runtime.lastStoneImpact ~= nil and runtime.lastStoneImpact.sequence,
        0,
        0
    )
    if intensity > 0 then
        sequence = sequence + 1
    end
    -- Nested diagnostics stay out of the numeric runtime save map and streams.
    runtime.lastStoneImpact = {
        time = now or getSimulationTime(),
        level = level,
        speedKmh = resolvedSpeed,
        fullSpeedKmh = fullSpeed,
        intensity = intensity,
        sequence = sequence
    }

    M.recordEvent(vehicle, "implementStoneImpact", 1)
    if intensity > 0 then
        recordEventDisplayPeak(runtime, "implementStoneImpact", intensity, now)
        if ADS_OperationSoundEvent ~= nil then
            local variant = ADS_Audio.selectStoneImpactVariant(level)
            ADS_OperationSoundEvent.send(vehicle, ADS_Audio.STONE_IMPACT, variant, intensity)
        end
    end
    return true
end

function M.consumeEventImpact(vehicle, eventId, componentId)
    if vehicle == nil or not vehicle.isServer or componentId == nil then
        return 0
    end
    local frame = M.getFrame(vehicle)
    local impact = frame ~= nil and frame.eventImpacts ~= nil and frame.eventImpacts[eventId] or nil
    if impact == nil or impact.consumedBy[componentId] then
        return 0
    end
    impact.consumedBy[componentId] = true
    if impact.weightedKm ~= nil then
        local rates = ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT.SEEDER_IMPACTS_PER_KM
        return impact.weightedKm * math.max(rates[componentId] or rates.DEFAULT, 0)
    end
    local intensity = sanitizeNumber(impact.intensity, 0, 0)
    if eventId == "implementStoneImpact" then
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        local header = spec ~= nil and spec.implementCapabilities ~= nil and spec.implementCapabilities.header or nil
        if header ~= nil and componentId ~= header.workComponentId then return 0 end
    end
    if eventId == "implementEntryShock"
        and (componentId == "seedOpeners" or componentId == "seedRowUnits" or componentId == "implementToolBearings") then
        -- Bearings are shared with tillage tools, including those with optional seed kits.
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        if spec ~= nil and ADS_ImplementState.hasSeedRowUnits(spec.implementCapabilities) then
            return intensity * math.max(ADS_Config.FACTORS.IMPLEMENT_ENTRY_SHOCK.SEEDER_WEAR_MULTIPLIER, 0)
        end
    end
    return intensity
end

function M.getEventCount(vehicle, eventId)
    local frame = M.getFrame(vehicle)
    return frame ~= nil and frame.events ~= nil
        and math.max(math.floor(sanitizeNumber(frame.events[eventId], 0, 0)), 0)
        or 0
end

function M.getDisplayIntensity(vehicle, factorId, now)
    if vehicle == nil or factorId == nil then
        return 0, false
    end

    local resolvedId = M.FACTOR_ALIASES[factorId] or factorId
    local live = M.get(vehicle, resolvedId)
    local definition = M.DEFINITIONS_BY_ID[resolvedId]
    if definition ~= nil and definition.isEvent == true then
        local spec = getFactorSpec(vehicle)
        local peak = getEventDisplayPeak(spec, resolvedId, now)
        if peak > live then
            return peak, true
        end
    end
    return live, false
end

local function collectUsedFactors(usedFactors, factorMap)
    if factorMap == nil then return end
    for id in pairs(factorMap) do
        usedFactors[M.FACTOR_ALIASES[id] or id] = true
    end
end

local function getUsedImplementFactors(vehicle, spec)
    local usedFactors = {}
    if spec.components == nil or ADS_Components == nil or ADS_Components.getComponentDefinition == nil then
        return usedFactors
    end
    -- Resolve only the installed components and only when the debug UI requests entries.
    for id, state in pairs(spec.components) do
        if state.installed ~= false then
            local definition = ADS_Components.getComponentDefinition(id, vehicle)
            if definition ~= nil then
                collectUsedFactors(usedFactors, definition.wearFactors)
                collectUsedFactors(usedFactors, definition.eventWearFactors)
                collectUsedFactors(usedFactors, definition.breakdownAccelerationFactors)
                collectUsedFactors(usedFactors, definition.breakdownTransportFactors)
            end
        end
    end
    return usedFactors
end

local function isImplementDisplayApplicable(vehicle, capabilities, definition, usedFactors)
    if definition.id == "mowerMergerHydraulicLubricationDeficit"
        or definition.id == "headerDriveHydraulicLubricationDeficit"
        or definition.id == "headerCylinderHydraulicLubricationDeficit" then
        return definition.isDiagnosticApplicable(capabilities)
    end
    if capabilities ~= nil and capabilities.header ~= nil and definition.id == "implementStoneImpact"
        and capabilities.header.highCut then return false end
    if not usedFactors[definition.id] and (definition.isDiagnosticApplicable == nil
        or not definition.isDiagnosticApplicable(capabilities)) then
        return false
    end
    if definition.id == "implementChainGreaseDeficit" and not ADS_Config.FACTORS.IMPLEMENT_CHAIN_GREASE_DEFICIT.ENABLED then
        return false
    end
    local key = definition.displayConsumableKey
    return key == nil or (ADS_Consumables ~= nil and ADS_Consumables.isConsumableApplicable ~= nil
        and ADS_Consumables.isConsumableApplicable(vehicle, key) == true)
end

function M.getDisplayEntries(vehicle, now)
    local frame = M.getFrame(vehicle)
    local domain = getVehicleDomain(vehicle)
    local spec = (domain == "implement" or domain == "frontLoader")
        and vehicle.spec_AdvancedDamageSystemImplement or nil
    local capabilities = spec ~= nil and spec.implementCapabilities or nil
    local usedFactors = domain == "implement" and getUsedImplementFactors(vehicle, spec) or nil
    local mower = domain == "motorized" and vehicle.spec_mower and ADS_Mowers and ADS_Mowers.getProfile(vehicle)
    local mowerFactors = mower and getUsedImplementFactors(vehicle, vehicle.spec_AdvancedDamageSystem)
    local entries = {}
    for _, definition in ipairs(M.DEFINITIONS) do
        local mowing = mowerFactors and definition.domain == "implement" and mowerFactors[definition.id]
            and definition.id ~= "mowerMergerHydraulicLubricationDeficit"
        if (mowing or definitionMatchesDomain(definition, domain, capabilities))
            and (definition.diagnosticComponent == nil or ADS_Components ~= nil
                and ADS_Components.isComponentInstalled(vehicle, definition.diagnosticComponent))
            and (domain ~= "motorized" or definition.displayConsumableKey == nil
                or (ADS_Consumables and ADS_Consumables.isConsumableApplicable
                    and ADS_Consumables.isConsumableApplicable(vehicle, definition.displayConsumableKey)))
            and (usedFactors == nil
                or isImplementDisplayApplicable(vehicle, capabilities, definition, usedFactors)) then
            local intensity, isPeakHold = M.getDisplayIntensity(vehicle, definition.id, now)
            table.insert(entries, {
                id = definition.id,
                abbreviation = definition.abbreviation,
                group = definition.group,
                debugName = definition.debugName,
                isEvent = definition.isEvent == true,
                isPeakHold = isPeakHold == true,
                intensity = intensity,
                diagnostic = frame ~= nil and frame.diagnostics ~= nil
                    and tostring(frame.diagnostics[definition.id] or "")
                    or "",
                formula = tostring(M.DIAGNOSTIC_FORMULAS[definition.id] or "")
            })
        end
    end
    return entries
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "updateFactors", M.update)
    SpecializationUtil.registerFunction(vehicleType, "getFactorIntensity", M.get)
    SpecializationUtil.registerFunction(vehicleType, "getFactorFrame", M.getFrame)
end

function M.installCompatibilityAliases()
    AdvancedDamageSystem.FACTORS = M.DEFINITIONS_BY_ID
    AdvancedDamageSystem.FACTOR_DEFINITIONS = M.DEFINITIONS
    AdvancedDamageSystem.FACTOR_ALIASES = M.FACTOR_ALIASES
    AdvancedDamageSystem.updateFactors = M.update
    AdvancedDamageSystem.getFactorIntensity = M.get
    AdvancedDamageSystem.getFactorFrame = M.getFrame
end
