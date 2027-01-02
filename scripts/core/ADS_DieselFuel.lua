-- Server-side diesel supply, injection and mixture. Each consumer owns its
-- sample. The supply and burn calculations are independent of starter cues,
-- particle settings and the native fuel consumption rate. Cranking uses a
-- relative dose per injection, not litres deducted from the tank. The
-- starter soot history stops growing once combustion drives the shaft.
-- Through free run-up, warm mechanical engines use more of a poor spray.
-- Severe rail injector faults bleed shared pressure before injection.
-- A fully failed set always cuts delivery, even with residual pressure.
-- ECU faults alter injection timing and dosage or skip individual injections.
-- Harness interruptions cut consecutive commands without emptying the rail.
-- Under starter load the ECU may miss commands or reboot. Only declared
-- powered-open mechanical valves can close when the supply sags.
-- During free run-up the governor or optional pedal can request surplus
-- pump flow above the starting dose, subject to return flow and pressure.
--
-- A stop during stabilization preserves actual line air and rail pressure.
-- Only air in a leaking line survives saving. Evaluate drain-back lazily in
-- game hours. Short-lived residual rail pressure uses real simulation seconds.

ADS_DieselFuel = ADS_DieselFuel or {}
local M = ADS_DieselFuel

local function damage(faults, id)
    local fault = faults and faults[id]
    return math.clamp(fault and fault.breakdownProgress or 0, 0, 1)
end

local function wearLoss(part, threshold, scale)
    if part and part.installed == false then return 1 end
    local wear = math.clamp((1 - (part and part.resource or 1) - threshold) / (1 - threshold), 0, 1)
    return wear * wear * scale
end

function M.filterRestriction(filter)
    if not filter then return 0 end
    local threshold = ADS_Config.FACTORS.FUEL_FILTER_RESTRICTION.CLOGGING_THRESHOLD
    return math.clamp(((filter.clogging or 0) - threshold) / math.max(1 - threshold, 0.000001), 0, 1)
end

local function updateCommandFault(f)
    local active = f.ecu > 0 or f.wiring > 0 or f.voltageSkip ~= nil
    if f.commandFault and not active then
        f.pendingDoseMs, f.lastDose, f.timingError, f.cut = nil, nil, nil, nil
        f.doseScale = nil
    end
    f.commandFault = active
end

-- Voltage comes from the same live solve as shaft torque. No branch is
-- sampled for a manual stop, free run-up or the running engine.
local function sampleStartPower(f, volts, cfg)
    f.feedV = volts
    if f.kind == "mechanical" then
        f.powerCut = volts <= cfg.VALVE_CLOSE_V or (f.powerCut == true and volts < cfg.VALVE_OPEN_V)
        return
    end
    if volts <= cfg.ECU_CUT_V or (f.powerCut and volts < cfg.ECU_RESTART_V) then
        f.powerCut, f.rebootMs = true, cfg.ECU_REBOOT_MS
    end
    local sag = (cfg.ECU_FULL_V - volts) / (cfg.ECU_FULL_V - cfg.ECU_CUT_V)
    f.voltageSkip = sag > 0 and cfg.ECU_MAX_VOLTAGE_SKIP * math.min(sag, 1) ^ 2 or nil
end

function M.releaseStarter(f)
    f.feedV, f.powerCut, f.rebootMs, f.voltageSkip = nil, nil, nil, nil
    updateCommandFault(f)
end

function M.sampleSupply(vehicle, f, feedV)
    local spec = vehicle.spec_AdvancedDamageSystem
    local cfg = ADS_Config.COMPONENTS.HARD_START
    local parts, faults = spec.components, spec.activeBreakdowns
    local filter = spec.consumables and spec.consumables.fuelFilter
    local fuel = cfg.FUEL
    local pumpWear = wearLoss(parts and parts.highPressureFuelPump, cfg.PUMP_WEAR_PROGRESS, fuel.PUMP_WEAR_LOSS)
    f.pump = 1 - math.max(pumpWear, damage(faults, "HIGH_PRESSURE_FUEL_PUMP_FAILURE") ^ 2)
    local wear = wearLoss(parts and parts.injectorSet, cfg.INJECTOR_WEAR_PROGRESS, fuel.NOZZLE_WEAR_LOSS)
    local fault = damage(faults, "INJECTOR_SET_FAILURE") ^ 2
    f.nozzleLoss = math.max(wear, fault)
    -- Cache both losses for the shaft steps. A worn and damaged set pays
    -- only the larger loss in each channel. Keep raw severity for misfires.
    local returnLoss = fuel[f.kind].RETURN_LOSS
    local leakage = returnLoss * fault
    if f.extraReturnLoss then leakage = leakage + f.extraReturnLoss * fault * fault * fault end
    f.backflow = 1 + math.max(returnLoss * wear, leakage)
    f.sprayFactor = 1 - math.max(fuel.SPRAY_LOSS * wear, (f.faultSprayLoss or fuel.SPRAY_LOSS) * fault)
    f.restriction = math.max(M.filterRestriction(filter), damage(faults, "FUEL_FILTER_CLOGGING"))
    f.leak = damage(faults, "FUEL_LINE_AIR_LEAK")
    local ecu = f.kind ~= "mechanical" and damage(faults, "ENGINE_CONTROL_UNIT_FAILURE") or 0
    local wiring = damage(faults, "ENGINE_WIRING_HARNESS_FAILURE")
    f.ecu, f.wiring = ecu * ecu, wiring * wiring
    if feedV then sampleStartPower(f, feedV, cfg.INJECTION_CONTROL) end
    updateCommandFault(f)
    if f.cutRemaining and wiring == 0 then f.cutRemaining = nil end
    -- Unknown capacity on a third-party vehicle does not imply an empty tank.
    f.supplied = f.pump > 0 and f.nozzleLoss < 1 and not (filter and filter.installed == false)
        and f.restriction < 1 and ADS_VehicleState.getFuelLevelRatio(vehicle) ~= 0
end

local function hours()
    local env = g_currentMission and g_currentMission.environment
    if not env then return 0 end
    return (env.currentMonotonicDay or env.currentDay or 0) * 24 + (env.dayTime or 0) / 3600000
end

local function now()
    return g_currentMission and g_currentMission.time or g_time or 0
end

local function parkedAir(spec, leak)
    if leak <= 0 then return 0 end
    local history = spec.dieselPrime
    -- Existing unprimed machines with an unknown parking time start soaked.
    if not history then return leak end
    local elapsed = math.max(0, hours() - history.hours)
    local fill = 1 - math.exp(-elapsed / ADS_Config.COMPONENTS.HARD_START.FUEL.AIR_SOAK_HOURS)
    return history.air + (leak - history.air) * fill
end

function M.remember(spec, f)
    if f.leak > 0 or f.rail then
        spec.dieselPrime = {air = f.air, hours = hours(), time = now(), pressure = f.rail and f.pressureBar or 0}
    else
        spec.dieselPrime = nil
    end
end

function M.onStopped(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.dieselAfterStart then
        M.remember(spec, spec.dieselAfterStart.fuel)
        return
    end
    -- Only settled or native running implies a fully primed fuel system.
    local rail = ADS_VehicleProfile.getDieselInjectionType(vehicle) == "commonRail"
    local leak = spec.activeBreakdowns and spec.activeBreakdowns.FUEL_LINE_AIR_LEAK
    if rail or leak then
        spec.dieselPrime = {air = 0, hours = hours(), time = now(),
            pressure = rail and ADS_Config.COMPONENTS.HARD_START.FUEL.commonRail.NOMINAL_BAR or 0}
    else
        spec.dieselPrime = nil
    end
end

function M.saveAir(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local leak = damage(spec.activeBreakdowns, "FUEL_LINE_AIR_LEAK")
    if leak <= 0 then return nil end
    if vehicle.getIsMotorStarted and vehicle:getIsMotorStarted() then return 0 end
    local active = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
    if active and active.drive then return active.drive.fuel.air end
    return parkedAir(spec, leak)
end

function M.loadAir(spec, air)
    spec.dieselPrime = air and {air = math.clamp(air, 0, 1), hours = hours()} or nil
end

function M.beginCrank(vehicle, kind, inferred, feedV)
    local cfg = ADS_Config.COMPONENTS.HARD_START.FUEL
    local spec = vehicle.spec_AdvancedDamageSystem
    local f = {kind = kind, inferred = inferred, rail = kind == "commonRail",
        pressureBar = 0, minimumBar = cfg[kind].MIN_BAR, fueledMs = 0, penaltyC = 0}
    -- The starting charge uses the same initial block temperature as the
    -- shaft. A running engine gets its own supply sample without these terms.
    local profile = cfg[kind]
    if kind == "mechanical" then
        local temp = spec.rawEngineTemperature or spec.engineTemperature or profile.WARM_FROM_C
        local warm = math.clamp((temp - profile.WARM_FROM_C) / (profile.WARM_FULL_C - profile.WARM_FROM_C), 0, 1)
        f.faultSprayLoss = cfg.SPRAY_LOSS * (1 - profile.WARM_SPRAY_RECOVERY * warm)
    elseif f.rail then
        f.faultSprayLoss, f.extraReturnLoss = profile.FAULT_SPRAY_LOSS, profile.EXTRA_RETURN_LOSS
    end
    M.sampleSupply(vehicle, f, feedV)
    f.air = parkedAir(spec, f.leak)
    local history = spec.dieselPrime
    if f.rail and history and history.pressure and history.time and hours() - history.hours < 1 then
        f.pressureBar = history.pressure * math.exp(-math.max(0, now() - history.time) / (1000 * cfg.RAIL_BLEED_S))
    end
    return f
end

-- Pressure generation and injection are separate in a common rail. Balance
-- shaft-driven inflow against pressure-dependent return flow analytically.
-- A conventional pump must open the nozzle afresh on every delivery stroke.
function M.advanceCrank(f, rpm, turns, totalTurns, dt, runUp, runUpRequest)
    local cfg = ADS_Config.COMPONENTS.HARD_START.FUEL
    local profile = cfg[f.kind]
    -- Count uninterrupted recovery on the fixed shaft clock. An unpowered
    -- ECU inhibits the injectors, but the crank can still pressurize a rail.
    if f.rebootMs and f.feedV >= ADS_Config.COMPONENTS.HARD_START.INJECTION_CONTROL.ECU_RESTART_V then
        f.rebootMs = f.rebootMs - dt
        if f.rebootMs <= 0 then f.powerCut, f.rebootMs = false, nil end
    end
    local closed = f.powerCut and f.kind == "mechanical"
    local flow = f.supplied and not closed and f.pump * (1 - cfg.FILTER_FLOW_LOSS * f.restriction ^ 2) or 0
    local air = f.air
    if air > 0 or f.leak > 0 then
        local floor = f.leak * cfg.AIR_INGRESS
        f.air = floor + (air - floor) * math.exp(-turns * flow / cfg.PURGE_TURNS)
        -- Repeated slugs of air follow shaft travel, independent of frame rate.
        air = math.clamp(f.air * (1 + cfg.AIR_PULSE * math.sin(totalTurns * math.pi)), 0, 1)
    end
    local speed = f.rail and turns * 60000 / math.max(dt, 1) or rpm
    local input = flow * (1 - air) * math.min(speed / cfg.REFERENCE_RPM, cfg.MAX_FLOW)
    local backflow = f.backflow
    local pressure = profile.NOMINAL_BAR * input / backflow
    if f.rail then
        pressure = pressure + (f.pressureBar - pressure) * math.exp(-dt * backflow / (1000 * cfg.RAIL_FILL_S))
    end
    f.pressureBar = math.min(profile.NOMINAL_BAR, pressure)
    f.blocked = not f.supplied and "NO FUEL" or f.powerCut and "INJECTION POWER"
        or air >= cfg.AIR_LOCK and "AIR LOCK"
        or (f.pressureBar <= f.minimumBar or turns <= 0) and "LOW FUEL PRESSURE" or nil
    f.ready = f.blocked == nil
    local head = math.clamp((f.pressureBar - f.minimumBar) / (profile.NOMINAL_BAR - f.minimumBar), 0, 1)
    f.spray = f.ready and f.sprayFactor * math.sqrt(f.pressureBar / profile.NOMINAL_BAR) or 0
    f.delivery = f.ready and flow * (1 - air) * math.sqrt(head) or 0
    -- Only flow left over after maintaining nominal pressure is available
    -- for a larger starting dose. No change to pressure or atomization.
    f.extraDose = 0
    if runUp and (runUpRequest or 0) > 0 and f.ready and input > backflow and f.pressureBar >= profile.NOMINAL_BAR then
        f.extraDose = f.delivery * math.min(runUpRequest, input / backflow - 1)
        f.delivery = f.delivery + f.extraDose
    end
    f.penaltyC = f.ready and (1 - f.spray) * cfg.SPRAY_PENALTY_C or 0
    if f.commandFault then
        -- Pressure evolves between firing slots. Only a delivered command
        -- may contribute to the catch plume. Hold its dose for presentation.
        f.availableDose, f.availableExtra = f.delivery, f.extraDose
        if not runUp then f.pendingDoseMs = (f.pendingDoseMs or 0) + dt * f.delivery end
        if not f.ready then f.lastDose, f.pendingDoseMs = nil, nil end
        f.delivery = f.lastDose or 0
    elseif not runUp then
        f.fueledMs = f.fueledMs + dt * f.delivery
    end
end

-- Sample on shaft crossings only. Separate local sequences keep a wiring
-- fault independent of ECU scatter and of combustion's cylinder sequence.
function M.commandInjection(f, seed, cfg, running)
    local scale, timing, cut = 1, 0, nil
    if f.wiring > 0 then
        if (f.cutRemaining or 0) > 0 then
            f.cutRemaining = f.cutRemaining - 1
            cut = "contact"
        else
            f.contactSeed = (f.contactSeed or seed) * 48271 % 2147483647
            local roll = f.contactSeed / 2147483647
            local chance = cfg.CONTACT_LOSS_CHANCE * f.wiring
            if roll < chance then
                local spread = cfg.MAX_CUT_STROKES - cfg.MIN_CUT_STROKES
                f.cutRemaining = cfg.MIN_CUT_STROKES - 1 + math.floor(roll / chance * (1 + spread * f.wiring))
                cut = "contact"
            end
        end
    end
    if f.ecu > 0 then
        local r = (f.ecuSeed or seed) * 69621 % 2147483647
        if r / 2147483647 < cfg.ECU_SKIP_CHANCE * f.ecu then cut = cut or "ecu" end
        r = r * 69621 % 2147483647
        scale = 1 + (2 * r / 2147483647 - 1) * cfg.DOSE_SCATTER * f.ecu
        f.ecuSeed = r * 69621 % 2147483647
        timing = (2 * f.ecuSeed / 2147483647 - 1) * cfg.TIMING_ERROR_DEG * f.ecu
    end
    if f.powerCut then
        cut = "power"
    elseif f.voltageSkip then
        f.voltageSeed = (f.voltageSeed or seed) * 16807 % 2147483647
        if f.voltageSeed / 2147483647 < f.voltageSkip then cut = cut or "voltage" end
    end
    -- At crank the pump is already delivering its available starting dose.
    -- At idle the governor can request less, leaving room for over-metering.
    f.cut = cut
    f.timingError = not cut and f.ready and timing or 0
    f.doseScale = cut and 0 or scale
    local delivered = cut and 0 or (running and 1 or math.min(1, scale))
    f.delivery = f.availableDose * delivered
    f.extraDose = f.availableExtra * delivered
    f.lastDose = f.delivery
    if f.pendingDoseMs then
        if f.ready then f.fueledMs = f.fueledMs + f.pendingDoseMs * delivered end
        f.pendingDoseMs = nil
    end
end

-- The two fractions are in units of nominal dose. A cold cylinder can
-- receive fuel and emit mist before it produces enough work to start.
function M.evaluateBurn(f, burn)
    local cfg = ADS_Config.COMPONENTS.HARD_START.FUEL
    f.burned = f.delivery * f.spray * burn
    f.unburned = f.delivery - f.burned
    local mist = f.delivery * cfg.MIST_BASE + f.unburned * (1 - cfg.MIST_BASE + cfg.MIST_SPRAY_GAIN * (1 - f.spray))
    -- Zero is reserved for legacy/test cues. One means no mist or firing.
    f.mistCode = f.ready and f.delivery > 0 and 1 + math.max(1, math.floor(mist * 10 + 0.5)) or 1
end
