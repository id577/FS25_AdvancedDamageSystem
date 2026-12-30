-- Server-side diesel supply, injection and mixture. Each consumer owns its
-- sample. The supply and burn calculations are independent of starter cues,
-- particle settings and the native fuel consumption rate. Cranking uses a
-- relative dose per injection, not litres deducted from the tank. The
-- starter soot history stops growing once combustion drives the shaft.
--
-- Only air in a leaking line survives saving. Evaluate drain-back lazily in
-- game hours. Short-lived residual rail pressure uses real simulation seconds.

ADS_DieselFuel = ADS_DieselFuel or {}
local M = ADS_DieselFuel

local function damage(faults, id)
    local fault = faults and faults[id]
    return math.clamp(fault and fault.breakdownProgress or 0, 0, 1)
end

local function loss(part, threshold, wearLoss, fault)
    if part and part.installed == false then return 1 end
    local wear = math.clamp((1 - (part and part.resource or 1) - threshold) / (1 - threshold), 0, 1)
    -- One damaged part can have both low resource and a fault.
    return math.max(wear * wear * wearLoss, fault * fault)
end

function M.filterRestriction(filter)
    if not filter then return 0 end
    local threshold = ADS_Config.FACTORS.FUEL_FILTER_RESTRICTION.CLOGGING_THRESHOLD
    return math.clamp(((filter.clogging or 0) - threshold) / math.max(1 - threshold, 0.000001), 0, 1)
end

function M.sampleSupply(vehicle, f)
    local spec = vehicle.spec_AdvancedDamageSystem
    local cfg = ADS_Config.COMPONENTS.HARD_START
    local parts, faults = spec.components, spec.activeBreakdowns
    local filter = spec.consumables and spec.consumables.fuelFilter
    f.pump = 1 - loss(parts and parts.highPressureFuelPump, cfg.PUMP_WEAR_PROGRESS,
        cfg.FUEL.PUMP_WEAR_LOSS, damage(faults, "HIGH_PRESSURE_FUEL_PUMP_FAILURE"))
    f.nozzleLoss = loss(parts and parts.injectorSet, cfg.INJECTOR_WEAR_PROGRESS,
        cfg.FUEL.NOZZLE_WEAR_LOSS, damage(faults, "INJECTOR_SET_FAILURE"))
    f.restriction = math.max(M.filterRestriction(filter), damage(faults, "FUEL_FILTER_CLOGGING"))
    f.leak = damage(faults, "FUEL_LINE_AIR_LEAK")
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

-- Running has already primed the line. A hot shutdown can leave pressure
-- for an immediate restart even if the previous start used the native path.
function M.onStopped(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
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

function M.beginCrank(vehicle, kind, inferred)
    local cfg = ADS_Config.COMPONENTS.HARD_START.FUEL
    local spec = vehicle.spec_AdvancedDamageSystem
    local f = {kind = kind, inferred = inferred, rail = kind == "commonRail",
        pressureBar = 0, minimumBar = cfg[kind].MIN_BAR, fueledMs = 0, penaltyC = 0}
    M.sampleSupply(vehicle, f)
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
function M.advanceCrank(f, rpm, turns, totalTurns, dt, runUp)
    local cfg = ADS_Config.COMPONENTS.HARD_START.FUEL
    local profile = cfg[f.kind]
    local flow = f.supplied and f.pump * (1 - cfg.FILTER_FLOW_LOSS * f.restriction ^ 2) or 0
    local air = f.air
    if air > 0 or f.leak > 0 then
        local floor = f.leak * cfg.AIR_INGRESS
        f.air = floor + (air - floor) * math.exp(-turns * flow / cfg.PURGE_TURNS)
        -- Repeated slugs of air follow shaft travel, independent of frame rate.
        air = math.clamp(f.air * (1 + cfg.AIR_PULSE * math.sin(totalTurns * math.pi)), 0, 1)
    end
    local speed = f.rail and turns * 60000 / math.max(dt, 1) or rpm
    local input = flow * (1 - air) * math.min(speed / cfg.REFERENCE_RPM, cfg.MAX_FLOW)
    local backflow = 1 + f.nozzleLoss * profile.RETURN_LOSS
    local pressure = profile.NOMINAL_BAR * input / backflow
    if f.rail then
        pressure = pressure + (f.pressureBar - pressure) * math.exp(-dt * backflow / (1000 * cfg.RAIL_FILL_S))
    end
    f.pressureBar = math.min(profile.NOMINAL_BAR, pressure)
    f.blocked = not f.supplied and "NO FUEL" or air >= cfg.AIR_LOCK and "AIR LOCK"
        or (f.pressureBar <= f.minimumBar or turns <= 0) and "LOW FUEL PRESSURE" or nil
    f.ready = f.blocked == nil
    local head = math.clamp((f.pressureBar - f.minimumBar) / (profile.NOMINAL_BAR - f.minimumBar), 0, 1)
    f.spray = f.ready and (1 - cfg.SPRAY_LOSS * f.nozzleLoss) * math.sqrt(f.pressureBar / profile.NOMINAL_BAR) or 0
    f.delivery = f.ready and flow * (1 - air) * math.sqrt(head) or 0
    f.penaltyC = f.ready and (1 - f.spray) * cfg.SPRAY_PENALTY_C or 0
    if not runUp then f.fueledMs = f.fueledMs + dt * f.delivery end
end

-- The two fractions are in units of nominal dose. A cold cylinder can
-- receive fuel and emit mist before it produces enough work to start.
function M.evaluateBurn(f, burn)
    local cfg = ADS_Config.COMPONENTS.HARD_START.FUEL
    f.burned = f.delivery * f.spray * burn
    f.unburned = f.delivery - f.burned
    local mist = f.delivery * cfg.MIST_BASE + f.unburned * (1 - cfg.MIST_BASE + cfg.MIST_SPRAY_GAIN * (1 - f.spray))
    -- Zero is reserved for legacy/test cues. One means no mist or firing.
    f.mistCode = f.ready and 1 + math.max(1, math.floor(mist * 10 + 0.5)) or 1
end
