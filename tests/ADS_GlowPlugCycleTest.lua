-- Exercise the cycle, electrical load, live registry and actual crank handler together.
math.clamp = function(n, a, b) return math.min(math.max(n, a), b) end
math.random = function() return 0.5 end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory, g_currentModName = "", "FS25_AdvancedDamageSystem"
g_modsDirectory, g_baseDirectory = "C:/Mods/", "C:/Game/"
g_currentMission = {time = 10000, missionInfo = {timeScale = 1}, environment = {weather = {forecast = {
    getCurrentWeather = function() return {temperature = 20} end
}}}}
g_sleepManager = {isSleeping = false}
FillType = {ELECTRICCHARGE = 777, DIESEL = 5}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
MotorState = {OFF = 0, STARTING = 3, ON = 4}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1}
Logging = {warning = function() end}
g_i18n = {getText = function(_, key) return key end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local G, P, E = ADS_GlowPlugs, ADS_VehiclePerformance, ADS_Electrical
local handler = P.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler
local transitions = 0
ADS_GlowPlugEvent = {sync = function(v)
    transitions = transitions + 1
    assert(G.isActive(v) == (v.spec_AdvancedDamageSystem.glowPlugActive == true))
end}
local function near(a, b)
    assert(math.abs(a - b) < 1e-6, tostring(a) .. " expected " .. tostring(b))
end
local function tractor(temp, resource, failure)
    local spec = {components = {glowPlugSet = {resource = resource or 1, installed = true}},
        consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}},
        rawEngineTemperature = temp, year = 2020}
    local v = {isServer = true, isClient = false, spec_AdvancedDamageSystem = spec,
        spec_motorized = {consumers = {{fillType = FillType.DIESEL}}},
        getMotorState = function(self) return self.motorState or 0 end,
        getIsMotorStarted = function(self) return self:getMotorState() == MotorState.ON end,
        getIsADSExcluded = function() return false end, isUnderService = function() return false end,
        getMotor = function() return nil end, getLightsTypesMask = function() return 0 end,
        getActiveBreakdowns = P.getActiveBreakdowns, raiseDirtyFlags = function() end}
    E.initializeState(v)
    P.initializeState(v)
    spec.rawSystemVoltageV, spec.batteryTempC, spec.batterySoc = 12.5, 20, 1
    if failure then spec.activeBreakdowns.GLOW_PLUG_FAILURE = {breakdownProgress = failure, componentId = "glowPlugSet"} end
    return v, spec
end
local function advance(v, dt)
    g_currentMission.time = g_currentMission.time + dt
    G.update(v)
end

local function grid(temp, resource, failure)
    local v, s = tractor(temp)
    s.components = {intakeAirHeater = {resource = resource or 1, installed = true}}
    if failure then
        s.activeBreakdowns.INTAKE_AIR_HEATER_FAILURE = {breakdownProgress = failure, componentId = "intakeAirHeater"}
    end
    return v, s
end

-- Both heater types pass their healthy cycle energy to the cylinder model.
-- The legacy reference curves still drive the preheat and bypass thresholds.
for _, make in ipairs({tractor, grid}) do
    for _, temp in ipairs({-10, -15, -25, -30}) do
        local v, s = make(temp)
        s.year = 1985
        assert(not E.hasElectronicEngineControl(v))
        local unheated = handler.getCrankingDurationMs(v, 0, 0)
        local modern = make(temp)
        near(unheated, handler.getCrankingDurationMs(modern, 0, 0) * 1.5)
        assert(G.start(v) and G.start(modern))
        local cycle = s.glowPlugCycle.durationMs
        advance(v, cycle)
        G.update(modern)
        local heat, intake, nominal = G.getStoredHeat(v)
        local charge = {engineC = temp, compression = 1}
        ADS_DieselStart.initialize(v, charge, 0)
        near(heat, 1)
        near(nominal, cycle / 1000)
        assert(intake == (make == grid))
        local cfg = ADS_Config.COMPONENTS.HARD_START.COMPRESSION
        if intake then
            near(charge.glowC, 0)
            near(charge.intakeC, charge.ambientC + (temp - charge.ambientC) * cfg.WALL_SHARE
                + nominal * cfg.INTAKE_C_PER_S)
        else
            near(charge.glowC, nominal * cfg.GLOW_C_PER_S)
        end
        local heated = handler.getCrankingDurationMs(modern, 0, G.getStartEfficiency(modern))
        near(handler.getCrankingDurationMs(v, 0, G.getStartEfficiency(v)), heated)
        v, s = make(temp)
        s.year = 1985
        assert(G.start(v))
        advance(v, cycle / 2)
        near(handler.getCrankingDurationMs(v, 0, G.getStartEfficiency(v)), (unheated + heated) / 2)
    end
end

-- Real cold-state registration, handler lifecycle and cooling. READY can
-- appear between two 100 ms runtime ticks, so also check immediately.
do
    local all = P.RUNTIME_STATE_DEFINITIONS
    P.RUNTIME_STATE_DEFINITIONS = {{id = "COLD_ENGINE", state = P.ConditionRegistry.COLD_ENGINE.state}}
    local id = "ENGINE_HARD_START_MODIFIER"
    local v, s = tractor(-10)
    v.addBreakdown, v.removeBreakdown, v.setBreakdownProgress = P.addBreakdown, P.removeBreakdown, P.setBreakdownProgress
    v.reconcileEffectLifecycle, v.recalculateAndApplyIndicators = P.reconcileEffectLifecycle, P.recalculateAndApplyIndicators
    P.syncRuntimeStates(v, 100)
    assert(s.activeBreakdowns.COLD_ENGINE and s.effectRuntime[id] and s.activeFunctions[id])
    assert(G.start(v))
    advance(v, 4999)
    P.syncRuntimeStates(v, 100)
    assert(s.glowPlugActive and s.effectRuntime[id], "state inspection must not cut a cycle short")
    advance(v, 1)
    assert(G.isReady(v) and not G.canStart(v), "plugs show READY after the heating phase")
    assert(not s.activeBreakdowns.COLD_ENGINE and not P.hasEffect(v, id), "full preheat clears the actual effect")
    assert(not s.effectRuntime[id] and not s.activeFunctions[id], "no residual hard-start audio handler")
    advance(v, 4999)
    assert(G.isReady(v))
    advance(v, 1)
    assert(not G.isActive(v) and not G.isReady(v), "plug READY expires after five seconds")
    P.syncRuntimeStates(v, 100)
    assert(not P.hasEffect(v, id), "the cold marker stays off for the full hold")
    advance(v, 1)
    P.syncRuntimeStates(v, 100)
    assert(s.activeBreakdowns.COLD_ENGINE and s.effectRuntime[id], "cooling restores even a small remaining penalty")
    s.rawEngineTemperature = -12.5
    advance(v, 30000)
    assert(G.start(v))
    advance(v, 5500)
    P.syncRuntimeStates(v, 100)
    assert(s.activeBreakdowns.COLD_ENGINE and s.effectRuntime[id], "one remaining second retains hard starting")
    advance(v, 5000)
    s.rawEngineTemperature = -5
    v:addBreakdown("LOW_STARTING_VOLTAGE", {breakdownProgress = 0.5})
    local batteryDelay = P.resolveEffect(v, id).value
    assert(batteryDelay > 0 and G.start(v))
    advance(v, 4000)
    assert(not s.activeBreakdowns.COLD_ENGINE and s.effectRuntime[id], "battery cause survives full heating")
    near(P.resolveEffect(v, id).value, batteryDelay)

    v, s = grid(-10)
    v.addBreakdown, v.removeBreakdown, v.setBreakdownProgress = P.addBreakdown, P.removeBreakdown, P.setBreakdownProgress
    v.reconcileEffectLifecycle, v.recalculateAndApplyIndicators = P.reconcileEffectLifecycle, P.recalculateAndApplyIndicators
    P.syncRuntimeStates(v, 100)
    assert(s.activeBreakdowns.COLD_ENGINE and G.start(v))
    advance(v, 8000)
    assert(G.isReady(v) and not s.activeBreakdowns.COLD_ENGINE and not s.effectRuntime[id])
    advance(v, 9999)
    P.syncRuntimeStates(v, 100)
    assert(G.isReady(v) and not s.activeBreakdowns.COLD_ENGINE)
    advance(v, 2)
    P.syncRuntimeStates(v, 100)
    assert(not G.isActive(v) and s.activeBreakdowns.COLD_ENGINE and s.effectRuntime[id])
    -- Removing the mains cable settles its last interval before the next
    -- start. Even deep cold needs no plug cycle once the block is warm.
    v, s = tractor(-20)
    v.addBreakdown, v.removeBreakdown, v.setBreakdownProgress = P.addBreakdown, P.removeBreakdown, P.setBreakdownProgress
    v.hasBreakdown = P.hasBreakdown
    v.reconcileEffectLifecycle, v.recalculateAndApplyIndicators = P.reconcileEffectLifecycle, P.recalculateAndApplyIndicators
    v:addBreakdown("ENGINE_BLOCK_HEATER")
    P.syncRuntimeStates(v, 100)
    assert(s.activeBreakdowns.COLD_ENGINE and s.effectRuntime[id])
    local outlet, env = {}, g_currentMission.environment
    env.currentDay, env.dayTime, s.testLabThermalOverrides = 1, 0, {ambient = -20}
    assert(ADS_Thermal.connectEngineBlockHeater(v, outlet))
    env.dayTime = 25 * 60000
    assert(ADS_Thermal.disconnectEngineBlockHeater(v, outlet))
    P.syncRuntimeStates(v, 100)
    near(s.rawEngineTemperature, 5)
    assert(not s.activeBreakdowns.COLD_ENGINE and not s.effectRuntime[id] and not G.canStart(v))
    assert(not s.activeFunctions[id] and not G.isReady(v))
    -- Sleep ends just before tabbing into the tractor. No ADS update or
    -- marker tick has run yet. The first automatic attempt must see cold.
    s.rawEngineTemperature, s.engineTemperature = 80, 80
    env.dayTime = env.dayTime + 8 * 3600000
    g_currentMission.missionInfo.automaticMotorStartEnabled = true
    local nativeStarts = 0
    P.startMotor(v, function() nativeStarts = nativeStarts + 1 end)
    near(s.rawEngineTemperature, -20 + 100 * math.exp(-8 / 3.2))
    assert(s.activeBreakdowns.COLD_ENGINE and nativeStarts == 0, "sleep cannot bypass cold-start rules")
    g_currentMission.missionInfo.automaticMotorStartEnabled = nil
    env.currentDay, env.dayTime = nil, nil
    P.RUNTIME_STATE_DEFINITIONS = all
end

for _, point in ipairs({{4,5,0}, {0,5,0}, {-5,6.5,0}, {-10,8,0}, {-15,9.5,2}, {-30,14,11}}) do
    local v, s = grid(point[1])
    local before = transitions
    assert(G.start(v) and not G.isReady(v))
    near(s.glowPlugCycle.currentA, 135)
    near(s.factorRuntime.pendingEvents.intakeHeatCycle, 1)
    assert(not s.factorRuntime.pendingEvents.glowCycle)
    advance(v, point[2] * 1000 - 1)
    assert(G.isActive(v) and not G.isReady(v))
    advance(v, 1)
    assert(G.isReady(v) and G.isActive(v) and not G.start(v))
    advance(v, 9999)
    assert(G.isReady(v) and transitions == before + 2, "pulses do not send extra events")
    local efficiency = G.getStoredEfficiency(v, 5 - point[1])
    near(handler.getCrankingDurationMs(v, 0, efficiency), point[3] * 1000)
    advance(v, 1)
    assert(not G.isActive(v) and not G.isReady(v) and transitions == before + 3)
    advance(v, 5000)
    near(G.getStoredEfficiency(v, 5 - point[1]), efficiency / 2)
    advance(v, 5000)
    near(G.getStoredEfficiency(v, 5 - point[1]), 0)
    near(s.rawEngineTemperature, point[1])
end

do
    local v, s = grid(0)
    assert(G.start(v))
    advance(v, 2500)
    near(G.getStartEfficiency(v), 0.5)
    assert(not G.isActive(v) and not G.isReady(v))
    v, s = grid(-10)
    assert(G.start(v))
    advance(v, 10000)
    assert(G.isReady(v))
    near(G.getStartEfficiency(v), 1)
    assert(not G.isReady(v) and not G.isActive(v), "cranking stops READY immediately")
    near(s.glowPlugCycle.stoppedAt, g_currentMission.time)
    v, s = grid(0)
    assert(G.start(v))
    advance(v, 20000)
    near(G.getStoredEfficiency(v, 5), 0.5)
    assert(not G.isReady(v) and G.start(v), "a late update accounts for elapsed cooling")
    near(s.factorRuntime.pendingEventImpacts.intakeOverheat.intensity, 0.25)
    near(s.factorRuntime.pendingEvents.intakeHeatCycle, 2)
    advance(v, 5000)
    s.batteryTerminalsDisconnected = true
    advance(v, 250)
    assert(not G.isActive(v) and not G.isReady(v) and not s.glowPlugCycle)

    v, s = grid(0, 0.1, 0.5)
    assert(G.start(v) and s.glowPlugCycle.durationMs > 5000)
    near(s.glowPlugCycle.currentA, 135 * 0.375)
    advance(v, 9000)
    assert(G.isReady(v))
    near(G.getStartEfficiency(v), 0.375)
    v, s = grid(0, 0, 1)
    assert(G.start(v))
    near(s.glowPlugCycle.currentA, 0)
    advance(v, 8000)
    assert(not G.isReady(v) and not G.isActive(v), "dead heater cannot show ready")
    near(G.getStartEfficiency(v), 0)
end

-- A warm, weak battery can turn a cold diesel below its unassisted speed.
-- Checking the required RPM must never consume the heater cycle.
do
    local v, s = tractor(-10)
    s.components.alternator = {resource = 1}
    s.batterySoc, s.batteryTempC = 0.05, 20
    s.electricalLabOverrides = {extraLoadA = 0}
    s.iLoads = 4
    assert(not P.isCrankPowerBlocked(v) and P.isCrankPowerBlocked(v, true))
    assert(G.start(v))
    advance(v, 4999)
    E.updateBatteryChargingModel(v, 250)
    local chargedDemand = s.iLoads
    assert(chargedDemand >= s.glowPlugCycle.currentA, "last solve includes the glow plugs")
    advance(v, 1)
    assert(G.isReady(v) and not P.isCrankPowerBlocked(v, true) and G.isReady(v))
    near(s.iLoads, chargedDemand)
end

-- Exercise real battery resistance at the coldest fully compensated point.
do
    local forecast = g_currentMission.environment.weather.forecast
    local previousWeather = forecast.getCurrentWeather
    forecast.getCurrentWeather = function() return {temperature = -10} end
    for _, capacity in ipairs({110, 150, 225}) do
        for _, soc in ipairs({1, 0.2}) do
            local v, s = grid(-10)
            s.batterySoc, s.batteryTempC, s.batteryCapacityAh = soc, -10, capacity
            assert(G.start(v))
            for i = 1, 32 do
                g_currentMission.time = g_currentMission.time + 250
                E.updateBatteryChargingModel(v, 250)
                G.update(v)
            end
            assert(s.batterySoc < soc and G.isReady(v))
            local efficiency = G.getStartEfficiency(v)
            if soc == 1 then
                assert(efficiency == 1, "charged battery must remove all cold delay, capacity " .. capacity)
            else
                assert(efficiency < 1 and efficiency > 0, "low charge reduces heating")
            end
        end
    end
    forecast.getCurrentWeather = previousWeather
end

for _, item in ipairs({{4,3,0},{0,3,0},{-5,4,0},{-10,5,0},{-11,5.2,0.4},{-12.5,5.5,1},
    {-15,6,2},{-20,7,4},{-25,8,7},{-30,9,11}}) do
    local v, s = tractor(item[1])
    local before = transitions
    assert(G.start(v) and not G.start(v) and not G.canStart(v))
    near(s.glowPlugCycle.currentA, 60)
    near(s.factorRuntime.pendingEvents.glowCycle, 1)
    advance(v, item[2] * 1000 - 1)
    assert(G.isActive(v))
    advance(v, 1)
    assert(G.isActive(v) and G.isReady(v) and transitions == before + 2)
    near(handler.getCrankingDurationMs(v, 3, G.getStartEfficiency(v)), (item[3] + 3) * 1000)
    assert(not G.isActive(v) and transitions == before + 3)
    near(s.rawEngineTemperature, item[1])
end

-- Interpolation yields fractional milliseconds. A long-running mission must
-- still give exactly zero delay at full voltage for both kinds of heater.
for _, make in ipairs({tractor, grid}) do
    for _, temp in ipairs({-2.3712, -2.3317, -4.2314, -9.8978}) do
        g_currentMission.time = 12345678
        local machine = make(temp)
        assert(G.start(machine))
        advance(machine, 1573)
        advance(machine, 6427)
        assert(handler.getCrankingDurationMs(machine, 0, G.getStartEfficiency(machine)) == 0,
            "fractional cycle produced a phantom hard start at " .. temp)
    end
end

local v, s = tractor(0)
assert(G.start(v))
for _ = 1, 10 do advance(v, 300) end
assert(handler.getCrankingDurationMs(v, 0, G.getStartEfficiency(v)) == 0,
    "full heating must leave exactly zero delay even across uneven binary fractions")

-- At -15 C a full cycle leaves 2 seconds of the 15-second cold delay.
local fullEfficiency = 1 - 2 / 15
v, s = tractor(-15)
assert(G.start(v))
advance(v, 3000)
near(G.getStartEfficiency(v), fullEfficiency / 2)
assert(not G.isActive(v))
advance(v, 5000)
near(G.getStartEfficiency(v), fullEfficiency / 2)
advance(v, 12500)
near(G.getStartEfficiency(v), fullEfficiency / 4)
advance(v, 12500)
near(G.getStartEfficiency(v), 0)
assert(G.start(v))
advance(v, 6000)
near(G.getStartEfficiency(v), fullEfficiency)
assert(G.start(v))
near(s.factorRuntime.pendingEventImpacts.glowOverheat.intensity, 1)
advance(v, 6000)
near(G.getStartEfficiency(v), 1 - 1 / 15)
assert(s.factorRuntime.pendingEvents.glowCycle == 3)
v, s = tractor(-15)
assert(G.start(v))
advance(v, 6000)
advance(v, 15000)
assert(G.start(v))
near(s.factorRuntime.pendingEventImpacts.glowOverheat.intensity, 0.25)

v, s = tractor(-15, 0.1)
assert(G.start(v))
near(s.glowPlugCycle.durationMs, 7215)
advance(v, 7300)
near(G.getStartEfficiency(v), fullEfficiency * (1 - 0.45 * 0.45))
v, s = tractor(-15, 0.1, 0.5)
assert(G.start(v))
near(s.glowPlugCycle.durationMs, 7950)
near(s.glowPlugCycle.currentA, 22.5)
advance(v, 7950)
near(G.getStartEfficiency(v), fullEfficiency * 0.375)
v, s = tractor(-15, 0, 1)
assert(G.start(v))
near(s.glowPlugCycle.currentA, 0)
advance(v, 9000)
near(G.getStartEfficiency(v), 0)
v, s = tractor(-15)
assert(G.start(v))
s.rawSystemVoltageV = 10.25
advance(v, 6000)
near(G.getStartEfficiency(v), fullEfficiency / 2)
assert(not G.isActive(v))

v, s = tractor(0)
assert(G.start(v))
for i = 1, 12 do
    g_currentMission.time = g_currentMission.time + 250
    E.updateBatteryChargingModel(v, 250)
    G.update(v)
end
assert(s.batterySoc < 1 and s.iLoads >= 60 and G.isReady(v))
near(G.getStoredEfficiency(v, 5), 1)
g_currentMission.time = g_currentMission.time + 2000
E.updateBatteryChargingModel(v, 2000)
assert(s.iLoads < 60 and G.isReady(v), "plug READY must not draw grid maintenance pulses")
near(G.getStartEfficiency(v), 1)
g_currentMission.time = g_currentMission.time + 250
E.updateBatteryChargingModel(v, 250)
assert(s.iLoads < 60)
v.motorState = MotorState.ON
g_currentMission.time = g_currentMission.time + 250
E.updateBatteryChargingModel(v, 250)
assert(s.glowPlugCycle and not G.isActive(v), "running retains residual heat with power off")
g_currentMission.time = s.glowPlugCycle.coolUntil
E.updateBatteryChargingModel(v, 250)
assert(s.glowPlugCycle == nil, "running retires the cycle only when cold")

-- A rapid stop relights the remaining READY time without granting a new
-- cycle, new energy, or another period of full heat. Test both aid types.
for _, make in ipairs({tractor, grid}) do
    local machine, spec = make(-10)
    local intake = make == grid
    local holdMs = intake and 10000 or 5000
    local coolMs = intake and 10000 or 25000
    local function change(nextState)
        local old = machine:getMotorState()
        machine.motorState = nextState
        G.onMotorStateChanged(machine, old, nextState)
    end
    assert(G.start(machine))
    advance(machine, spec.glowPlugCycle.durationMs)
    local readyStart = g_currentMission.time
    assert(G.isReady(machine))
    change(MotorState.STARTING)
    assert(not G.isActive(machine))
    advance(machine, 1500)
    change(MotorState.ON)
    advance(machine, 100)
    E.updateBatteryChargingModel(machine, 100)
    change(MotorState.OFF)
    assert(G.isReady(machine) and not G.canStart(machine))
    near(G.getStoredEfficiency(machine, 15), 1)
    advance(machine, 250)
    E.updateBatteryChargingModel(machine, 250)
    assert(spec.iLoads < 60, "shutdown during a pulse cannot repower either aid")
    change(MotorState.STARTING)
    change(MotorState.ON)
    near(G.getStoredEfficiency(machine, 15), 1)
    advance(machine, 1000)
    change(MotorState.OFF)
    assert(G.isReady(machine))
    near(spec.glowPlugCycle.readyUntil, readyStart + holdMs)
    near(spec.glowPlugCycle.stoppedAt, readyStart)
    near(spec.factorRuntime.pendingEvents[intake and "intakeHeatCycle" or "glowCycle"], 1)
    advance(machine, holdMs - 2850)
    assert(not G.isReady(machine) and not G.isActive(machine))
    change(MotorState.ON)
    advance(machine, coolMs / 2)
    change(MotorState.OFF)
    assert(not G.isReady(machine), "partly cooled elements do not show READY")
    near(G.getStartEfficiency(machine), 0.5)
    advance(machine, coolMs / 2)
    near(G.getStartEfficiency(machine), 0)
    E.updateBatteryChargingModel(machine, 250)
    assert(not spec.glowPlugCycle)

    machine, spec = make(0)
    assert(G.start(machine))
    advance(machine, spec.glowPlugCycle.durationMs / 2)
    change(MotorState.STARTING)
    change(MotorState.ON)
    change(MotorState.OFF)
    assert(not G.isActive(machine), "a partial cycle cannot report readiness")
    near(G.getStoredEfficiency(machine, 5), 0.5)
    advance(machine, holdMs + coolMs)
    near(G.getStoredEfficiency(machine, 5), 0)
end

v, s = tractor(5)
s.adsDirtyFlag_thermal = 1
ADS_Thermal.initializeSyncState(v)
s.rawEngineTemperature = 4.99
assert(ADS_Thermal.markDirty(v) and G.canStart(v))
s.rawEngineTemperature = 4.98
assert(not ADS_Thermal.markDirty(v))
s.rawEngineTemperature = 5
assert(ADS_Thermal.markDirty(v))
assert(not G.start(v))
s.rawEngineTemperature = -99
assert(not G.start(v))
s.rawEngineTemperature = -15
s.batteryTerminalsDisconnected = true
assert(not G.start(v))
s.batteryTerminalsDisconnected = false
v.motorState = MotorState.STARTING
assert(not G.start(v))
v.motorState = MotorState.OFF
assert(G.start(v))
s.batteryTerminalsDisconnected = true
advance(v, 250)
assert(not G.isActive(v) and s.glowPlugCycle == nil)
s.batteryTerminalsDisconnected = false
s.components.glowPlugSet.installed = false
assert(not G.start(v))
s.components.glowPlugSet.installed = true
v.isServer = false
assert(not G.start(v))

-- Even an empty battery can retain almost normal open-circuit voltage.
-- Only actual bus current can heat the plugs or the intake grid.
do
    local original = ADS_MobileCharger
    local warnings = 0
    ADS_GlowPlugEvent.warnDriver = function(machine, key)
        assert(key == "ads_preheat_insufficient_power" and not G.isActive(machine))
        warnings = warnings + 1
    end
    local bs, mc = {}, {}
    ADS_MobileCharger = {
        isPortable = function(source) return source == bs end,
        getAvailableAh = function() return math.huge end,
        consumeServer = function() end
    }
    for _, make in ipairs({tractor, grid}) do
        for _, charger in ipairs({bs, mc}) do
            local machine, spec = make(-15)
            spec.components.alternator = {resource = 1}
            spec.batterySoc, spec.batteryTempC = 0, -15
            local before = warnings
            assert(E.establishMobileChargerConnection(machine, charger))
            assert(G.start(machine))
            local cycle = spec.glowPlugCycle
            local available = charger == bs and 20 or 60
            for step = 1, cycle.durationMs / 250 do
                g_currentMission.time = g_currentMission.time + 250
                E.updateBatteryChargingModel(machine, 250)
                G.update(machine)
                near(spec.busServedRatio, math.min(available / cycle.currentA, 1))
            end
            if charger == mc and make == tractor then
                assert(G.isReady(machine) and warnings == before)
                near(cycle.heat, 1)
            else
                assert(not G.isActive(machine) and not G.isReady(machine) and warnings == before + 1)
                assert(cycle.heat > 0 and cycle.heat <= available / cycle.currentA + 1e-6)
                near(G.getStoredHeat(machine), cycle.heat)
                G.onMotorStateChanged(machine, MotorState.STARTING, MotorState.OFF)
                assert(not G.isReady(machine), "a failed cycle cannot restore READY")
                g_currentMission.time = g_currentMission.time + 1000
                E.updateBatteryChargingModel(machine, 1000)
                G.update(machine)
                assert(spec.iLoads == 0 and warnings == before + 1, "no maintenance pulses or repeated warning")
                if make == grid then assert(G.getStoredHeat(machine) < cycle.heat) end
            end
        end
    end
    local early, es = tractor(-15)
    es.components.alternator = {resource = 1}
    es.batterySoc, es.batteryTempC = 0, -15
    early.updateBatteryChargingModel = E.updateBatteryChargingModel
    assert(E.establishMobileChargerConnection(early, bs))
    assert(G.start(early))
    local started = g_currentMission.time
    es.adsUpdateSchedule = {lastUpdateTime = started}
    g_currentMission.time = started + 180
    G.getStartEfficiency(early)
    near(es.glowPlugCycle.sampledAt, started + 180)
    near(es.busServedRatio, 20 / es.glowPlugCycle.currentA)
    local elapsedShare = 180 / es.glowPlugCycle.durationMs
    assert(es.glowPlugCycle.heat > 0 and es.glowPlugCycle.heat <= elapsedShare * es.busServedRatio)
    ADS_MobileCharger = original

    -- A shortfall affects only its own interval, even if the driver starts
    -- between regular electrical ticks. The old voltage curve still applies.
    local machine, spec = tractor(0)
    local before = warnings
    assert(G.start(machine))
    spec.busServedRatio = 0.25
    advance(machine, 1000)
    spec.busServedRatio = 1
    advance(machine, 2000)
    near(G.getStoredHeat(machine), 0.75)
    assert(G.isReady(machine) and warnings == before)
    machine, spec = tractor(0)
    assert(G.start(machine))
    spec.busServedRatio = ADS_Config.COMPONENTS.GLOW_PLUGS.MIN_READY_SUPPLY
    advance(machine, 3000)
    assert(G.isReady(machine) and warnings == before, "the minimum electrical supply is inclusive")
    machine, spec = tractor(0)
    assert(G.start(machine))
    spec.rawSystemVoltageV = 9
    advance(machine, 3000)
    assert(not G.isReady(machine) and warnings == before + 1)
    near(G.getStoredHeat(machine), 1 / 7)
end

-- A remote driver receives the electrical readings but not the donor link.
-- Round-trip the driver's request, the server phase and a private refusal.
do
    Class = function(class) return {__index = class} end
    Event = {new = function(mt) return setmetatable({}, mt) end}
    InitEventClass = function() end
    local function read(t) return table.remove(t, 1) end
    NetworkUtil = {writeNodeObject = table.insert, readNodeObject = read}
    streamWriteBool, streamWriteString, streamWriteFloat32 = table.insert, table.insert, table.insert
    streamReadBool, streamReadString, streamReadFloat32 = read, read, read
    dofile("scripts/events/ADS_GlowPlugEvent.lua")
    local server = {getIsServer = function() return true end}
    local driver = {getIsServer = function() return false end}
    g_currentMission.userManager = {getUserIdByConnection = function(_, c) if c == driver then return 1 end end}
    g_client = {getServerConnection = function() return server end}
    entityExists = function() return true end
    getWorldTranslation = function(node) return node, 0, 0 end
    MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
    for _, make in ipairs({tractor, grid}) do
        local host, hs = make(-12)
        local peer, ps = make(-12)
        local donor, ds = tractor(-12)
        host.rootNode, donor.rootNode = 1, 2
        host.spec_enterable = {controllerUserId = 1}
        host.getIsControlled = function() return true end
        host.getIsSynchronized = function() return true end
        peer.getIsSynchronized = host.getIsSynchronized
        peer.getIsEnteredForInput = function() return true end
        peer.isServer, peer.isClient = false, true
        hs.batterySoc = 0
        assert(E.establishExternalPowerConnection(host, donor))
        local stream = {}
        E.writeStream(host, stream)
        E.readStream(peer, stream)
        assert(#stream == 0 and ps.batterySoc == 0 and ps.externalPowerConnection == nil)
        local request, reply, warning
        local function deliver(event, target, from, to)
            local packet = {}
            event:writeStream(packet, to)
            packet[1] = target
            event.emptyNew():readStream(packet, from)
            assert(#packet == 0)
        end
        function server:sendEvent(event) request = event end
        function driver:sendEvent(event) reply = event end
        local spectator = {getIsServer = function() return false end,
            sendEvent = function() error("preheat warning reached a spectator") end}
        g_currentMission.connectionsToPlayer = {[driver] = {}, [spectator] = {}}
        function g_currentMission:showBlinkingWarning(key) warning = key end
        local function submit()
            request, reply, warning = nil, nil, nil
            assert(G.request(peer) and request and not warning, "ask the server before reporting a dead battery")
            g_server = {broadcastEvent = function(_, event)
                assert(event.active ~= nil, "only phase transitions may be broadcast")
                deliver(event, peer, server, driver)
            end}
            deliver(request, host, driver, server)
        end
        hs.batteryTerminalsDisconnected = true
        assert(not G.start(host), "a donor cannot bypass disconnected terminals")
        hs.batteryTerminalsDisconnected = false
        submit()
        assert(G.isActive(host) and G.isActive(peer) and not reply)
        ds.batterySoc = 0
        advance(host, 250)
        assert(not G.isActive(host) and not G.isActive(peer), "loss of donor power cuts heating")
        assert(reply, "a driver whose donor fails receives a private warning")
        deliver(reply, peer, server, driver)
        assert(warning == "ads_preheat_insufficient_power")
        g_server = nil
        submit()
        assert(reply and not G.isActive(host))
        g_server = nil
        deliver(reply, peer, server, driver)
        assert(warning == "ads_breakdowns_dead_battery_message" and not G.isActive(peer))
        warning = nil
        peer.getIsEnteredForInput = function() return false end
        deliver(reply, peer, server, driver)
        assert(not warning, "ignore a delayed refusal after the driver leaves")
    end
end
