-- Direct stress attribution, claim snapshots, repair periods and shared codec.
-- Run: python tests/run_tests.py ADS_ComponentMaintenanceStressTest.lua
local checks = 0
local function equal(a, b, label)
    checks = checks + 1
    assert(a == b, label .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end
local function near(a, b, label)
    checks = checks + 1
    assert(math.abs(a - b) < 1e-8, label .. ": " .. tostring(a))
end
math.clamp = function(n, lo, hi) return math.min(math.max(n, lo), hi) end
AdvancedDamageSystem = {PART_TYPES = {OEM = "OEM", USED = "USED", PREMIUM = "PREMIUM"}}
ADS_VehiclePerformance = {
    ConditionRegistry = {FAULT = {kind = "component", effects = {}}},
    CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end, endEffectUpdateBatch = function() end,
    invalidateResolvedEffects = function() end, markDirty = function() end, raiseDirty = function() end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end
}
local factors = {engineLoad = 1, engineLubricationDeficit = 1}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Factors.lua")
ADS_Factors.get = function(_, id) return factors[id] or 0 end
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Components
ADS_Consumables.isConsumableApplicable = function(v, key)
    return v.spec_AdvancedDamageSystem.consumables[key] ~= nil
end
-- Oil protection is independently tested; use a fixed scale here to measure
-- whether real condition checks attribute each generated factor once.
ADS_Consumables.getOilStressProfile = function() return nil, 1 end
ADS_Config.COMPONENTS.PART_TIERS.OEM = {WEAR_RATE_MULTIPLIER = 1, STRESS_MULTIPLIER = 1, DEFECT_CHANCE = 0}
local definition = {
    id = "alternator", nominalLife = 1, stressMultiplier = 10,
    activityMode = M.ACTIVITY_MODES.ALWAYS, idleMode = false,
    wearFactors = {engineLoad = 2, engineLubricationDeficit = 2},
    wearEffects = {}, failureModes = {}, workshop = {repairAllowed = true}
}
M.COMPONENTS_BY_ID.alternator = definition
M.getApplicableComponents = function() return {definition} end
local function vehicle()
    local v = {
        isServer = true, dirtyCount = 0,
        spec_AdvancedDamageSystem = {
            components = {alternator = {resource = 1, stress = 0, totalStress = 0,
                stressHistory = {}, stressBaseline = 0, maintenanceStressBaseline = 0, partType = "OEM"}},
            consumables = {motorOil = {level = 1, quality = 1}, oilFilter = {clogging = 0}},
            reliability = 1, activeBreakdowns = {}, adsDirtyFlag_components = 1
        },
        getIsADSExcluded = function(self) return self.excluded == true end,
        isUnderService = function(self) return self.servicing == true end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end,
        reconcileEffectLifecycle = function() end,
        removeBreakdown = function(self, ...)
            for _, id in ipairs({...}) do self.spec_AdvancedDamageSystem.activeBreakdowns[id] = nil end
        end
    }
    return v
end
local function state(v) return v.spec_AdvancedDamageSystem.components.alternator end
local function assessment(v, failure) return M.getComponentMaintenanceAssessment(v, "alternator", failure) end
local hour = 3600000
local v = vehicle()
M.update(v, hour / 2)
near(state(v).totalStress, 0.2, "real factor stress is recorded")
near(state(v).maintenanceStress, 0, "healthy oil excludes mechanical lubrication deficits")
v.spec_AdvancedDamageSystem.consumables.motorOil.level = 0.1
equal(M.repairComponent(v, "alternator"), true, "proper repair establishes period")
M.update(v, hour / 4)
near(assessment(v).maintenanceStress, 0.05, "only direct generated contributions count")
equal(assessment(v).requiresRepair, false, "below absolute minimum is tolerated")
v.spec_AdvancedDamageSystem.consumables.oilFilter.clogging = 1
M.update(v, hour / 4)
near(assessment(v).maintenanceStress, 0.10, "bad oil and filter do not double-charge one factor")
near(assessment(v).share, 0.5, "share excludes previous periods")
equal(assessment(v).requiresRepair, true, "absolute threshold is inclusive")

local boundary = vehicle()
state(boundary).totalStress, state(boundary).maintenanceStress = 0.4, 0.1
equal(assessment(boundary).requiresRepair, true, "exact 25 percent share qualifies")
state(boundary).totalStress = 0.40001
equal(assessment(boundary).requiresRepair, false, "absolute threshold alone is insufficient")
state(boundary).totalStress, state(boundary).maintenanceStress = 0.01, 0.01
equal(assessment(boundary).requiresRepair, false, "100 percent of tiny stress is tolerated")

M.recordMaintenanceFailure(v, "alternator")
v.spec_AdvancedDamageSystem.activeBreakdowns.FAULT = {componentId = "alternator", breakdownProgress = 0}
near(assessment(v, true).maintenanceStress, 0.1, "claim freezes pre-failure stress")
local oldDedicated, oldDebug = g_dedicatedServer, ADS_Config.DEBUG
g_dedicatedServer, ADS_Config.DEBUG = {}, false
M.update(v, hour / 4)
g_dedicatedServer, ADS_Config.DEBUG = oldDedicated, oldDebug
equal(v.spec_AdvancedDamageSystem.componentDebug, nil, "dedicated step skips diagnostic data")
equal(v.spec_AdvancedDamageSystem.activeBreakdowns.FAULT.breakdownProgress > 0, true,
    "an existing fault progresses without diagnostic data")
near(assessment(v).maintenanceStress, 0.15, "lease tracks subsequent operation")
near(assessment(v, true).maintenanceStress, 0.1, "subsequent operation cannot change the claim")
M.recordMaintenanceFailure(v, "alternator")
near(assessment(v, true).maintenanceStress, 0.1, "a second unresolved fault preserves the first snapshot")
state(v).defect = true
local claim = M.getComponentMaintenanceAssessment(v, "alternator", true, {totalStress = 10, maintenanceStress = 10})
equal(claim.requiresRepair, false, "factory defect overrides claim denial")
equal(claim.defect, true, "factory defect remains visible")
near(claim.totalStress, 0.2, "frozen claim ignores a later lease baseline")
near(claim.maintenanceStress, 0.1, "defect keeps frozen maintenance stress")
near(claim.share, 0.5, "defect keeps frozen share")
equal(assessment(v).requiresRepair, false, "factory defect overrides preventive billing")
state(v).defect = false

local saved = {}
local xml = {
    setValue = function(_, key, value) saved[key] = value end,
    getValue = function(_, key, fallback) if saved[key] ~= nil then return saved[key] end; return fallback end
}
M.saveState(v, xml, "ads")
local restored = vehicle()
M.loadState(restored, xml, "ads")
local fields = {"totalStress", "maintenanceStress", "stressBaseline", "maintenanceStressBaseline",
    "failureTotalStress", "failureMaintenanceStress", "failureDefect"}
local function checkFields(label)
    for _, key in ipairs(fields) do
        if type(state(v)[key]) == "number" then near(state(restored)[key], state(v)[key], label .. key)
        else equal(state(restored)[key], state(v)[key], label .. key) end
    end
end
checkFields("save/load: ")
local function write(stream, value) stream[#stream + 1] = value end
local function read(stream) stream.index = (stream.index or 0) + 1; return stream[stream.index] end
streamWriteUInt8, streamWriteString, streamReadUInt8, streamReadString = write, write, read, read
streamWriteBool = function(stream, value) write(stream, value); return value end
streamReadBool = read
bitAND = function(a, b) return a == b and a or 0 end
local stream = {}
M.writeStream(v, stream)
restored.isServer = false
M.readStream(restored, stream)
equal(stream.index, #stream, "initial stream is symmetrical")
checkFields("initial stream: ")
state(v).maintenanceStress = state(v).maintenanceStress + 0.02
stream = {}
M.writeUpdateStream(v, stream, 1)
M.readUpdateStream(restored, stream)
equal(stream.index, #stream, "update stream is symmetrical")
checkFields("update stream: ")
local before = state(restored).totalStress
M.update(restored, hour)
near(state(restored).totalStress, before, "client never generates stress")

local lifetime = state(v).totalStress
M.repairComponent(v, "alternator", {badRepair = true, remainingStress = 0.8})
equal(assessment(v).requiresRepair, true, "poor repair cannot erase preventive need")
M.repairComponent(v, "alternator")
equal(assessment(v).requiresRepair, false, "proper repair closes the period")
near(state(v).totalStress, lifetime, "repair keeps lifetime stress")
M.update(v, hour / 2)
equal(assessment(v).requiresRepair, true, "new neglect is assessed in its own period")
M.replaceComponent(v, "alternator", "OEM")
equal(assessment(v).requiresRepair, false, "replacement closes the period")
equal(state(v).failureTotalStress, nil, "replacement clears old failure snapshot")
near(state(v).totalStress, lifetime + 0.2, "replacement keeps lifetime history")

saved["ads#componentStateVersion"] = 7
saved["ads#componentsState"] = "alternator|0.8|0.3|OEM|2.125|0|4|engineLubricationDeficit:4"
M.loadState(v, xml, "ads")
near(state(v).totalStress, 4, "legacy lifetime history survives migration")
near(assessment(v).totalStress, 0, "legacy part starts a fresh assessment")
equal(assessment(v).requiresRepair, false, "legacy history creates no retrospective bill")
equal(assessment(v, true).requiresRepair, false, "unknown old failure has no inferred neglect")

local direct = vehicle()
direct.spec_AdvancedDamageSystem.consumables.motorOil.level = 0.1
direct.spec_AdvancedDamageSystem.consumables.coolant = {level = 0, quality = 0}
direct.spec_AdvancedDamageSystem.consumables.battery = {health = 0, charge = 0}
local selected = ADS_Consumables.getMaintenanceStressFactors(direct)
equal(selected.engineLubricationDeficit, true, "bad oil selects direct lubrication evidence")
equal(selected.engineOverheat, nil, "heat is not direct maintenance evidence")
equal(selected.coolantLevelDeficit, nil, "coolant is outside the initial policy")
direct.servicing = true
M.update(direct, hour)
near(state(direct).maintenanceStress, 0, "servicing generates no maintenance stress")
direct.servicing = false
local scans, getFactors = 0, ADS_Consumables.getMaintenanceStressFactors
ADS_Consumables.getMaintenanceStressFactors = function(...)
    scans = scans + 1
    return getFactors(...)
end
M.update(direct, hour, {inactive = true, isUnderRoof = false})
equal(scans, 0, "parked motorized step skips the consumable scan")
near(state(direct).maintenanceStress, 0, "parked time generates no maintenance stress")
M.update(direct, hour / 4)
ADS_Consumables.getMaintenanceStressFactors = getFactors
equal(scans, 1, "first active step evaluates consumables once")
near(state(direct).maintenanceStress, 0.05, "low oil applies immediately after waking")

-- Exercise the real public failure hook, rather than only calling the
-- snapshot helper. A runtime condition must never freeze a component claim.
dofile("scripts/core/ADS_VehiclePerformance.lua")
local hooked = vehicle()
hooked.getActiveBreakdowns = ADS_VehiclePerformance.getActiveBreakdowns
hooked.hasBreakdown = ADS_VehiclePerformance.hasBreakdown
hooked.addBreakdown = ADS_VehiclePerformance.addBreakdown
ADS_VehiclePerformance.initializeState(hooked)
state(hooked).totalStress, state(hooked).maintenanceStress = 0.4, 0.1
hooked.spec_wearable = {}
equal(hooked:addBreakdown("BODY_PROTECTIVE_TREATMENT"), true, "runtime condition can be added")
equal(state(hooked).failureTotalStress, nil, "runtime condition never freezes component evidence")
equal(hooked:addBreakdown("ALTERNATOR_FAILURE"), true, "real addition hook succeeds")
near(assessment(hooked, true).maintenanceStress, 0.1, "real addition hook captures pre-failure contribution")
state(hooked).totalStress, state(hooked).maintenanceStress = 0.8, 0.3
equal(hooked:addBreakdown("ALTERNATOR_FAILURE"), false, "duplicate real addition is rejected")
near(assessment(hooked, true).maintenanceStress, 0.1, "rejected additions cannot overwrite evidence")

-- Exercise the pressure model and the real oil factor at a fixed load.
-- Only the measured increase over the same engine after service is evidence.
do
    local pump = "ENGINE_OIL_PUMP_FAILURE"
    local function sample(progress, level, quality, clogging, load, temperature)
        local unit = vehicle()
        local spec = unit.spec_AdvancedDamageSystem
        ADS_VehiclePerformance.initializeState(unit)
        local motor = {minRpm = 800, maxRpm = 2200, lastMotorRpm = 2200}
        function unit:getMotor() return motor end
        function unit:getIsMotorStarted() return true end
        spec.engineTemperature, spec.dynamicMotorLoad = temperature or 90, load or 1
        spec.consumables.motorOil.level, spec.consumables.motorOil.quality = level, quality
        spec.consumables.oilFilter.clogging = clogging
        if progress then spec.activeBreakdowns[pump] = {breakdownProgress = progress, componentId = "engineOilPump"} end
        ADS_Consumables.updateEngineOilPressure(unit, 100)
        local actual = ADS_Factors.getEngineLubricationDeficit(spec.engineLubricationLevel, spec.dynamicMotorLoad)
        factors.engineLubricationDeficit = actual
        motor.lastMotorRpm, spec.engineTemperature = 800, 0
        local selected = ADS_Consumables.getMaintenanceStressFactors(unit)
        local share = selected.engineLubricationDeficit
        near(spec.consumables.motorOil.level, level, "assessment does not refill the sump")
        near(spec.consumables.motorOil.quality, quality, "assessment does not change oil quality")
        return share == true and 1 or share or 0, actual, unit
    end

    local share, actual = sample(0.7, 1, 1, 0.65)
    near(actual, 0.2573, "pump alone causes wear")
    near(share, 0, "a clogged filter cannot take credit for pump damage")
    near(sample(0.7, 0.65, 0.4, 1), 0, "exact operating limits are allowed even with a clogged filter")
    near(sample(nil, 0.4, 1, 0), 1, "low level alone causes the entire deficit")
    near(sample(nil, 0.64, 1, 0), 0, "low level with no deficit is not evidence")
    near(sample(0.7, 1, 0.3, 0), 0.1427 / 0.4, "bad quality only explains its marginal contribution")
    near(sample(0.7, 0.65, 1, 0), 0, "the operating minimum does not implicate the owner")
    near(sample(0.7, 0.64, 1, 0), 1 - 0.2573 / 0.3345408, "correct only the low level")
    near(sample(0.7, 0.4, 0.3, 1), 1 - 0.2573 / 0.62865, "two oil issues are corrected together once")
    near(sample(nil, 0.64, 0.45, 0), 0, "a top-up cannot repair permitted oil quality")
    near(sample(0.7, 0.65, 0.3, 0), (0.7427 * 0.90771484375 - 0.6) / 0.4,
        "a quality issue does not authorize charging for a tolerated level")
    near(sample(1, 0, 0.1, 1), 0, "no service can restore pressure with a dead pump")
    near(sample(0.7, 0, 1, 0, 1.15), 1 - 0.2573 * 1.15, "overload applies the same cap to both cases")
    near(sample(0.7, 0, 1, 0, 0), 0.7427, "idle applies the same load floor")
    near(sample(0.7, 0, 1, 0, 1, 120), 0.7427 * 0.65, "retain temperature from the pressure sample")

    local _, measured, mixed = sample(0.7, 0.4, 1, 1)
    M.update(mixed, hour / 4)
    near(state(mixed).totalStress, 0.05 * (1 + measured), "physical stress is unchanged")
    near(state(mixed).maintenanceStress, 0.05 * (measured - 0.2573), "only additional oil stress is attributed")
    M.recordMaintenanceFailure(mixed, "alternator")
    near(assessment(mixed, true).maintenanceStress, state(mixed).maintenanceStress, "claim freezes proportional evidence")
    -- Use the same sampled pressure, runtime warning, factor and seizure
    -- handler as gameplay. Only the random failure roll is forced.
    local V = ADS_VehiclePerformance
    local defs, reason = V.RUNTIME_STATE_DEFINITIONS, "lowEngineOilPressure"
    V.RUNTIME_STATE_DEFINITIONS = {}
    for _, entry in ipairs(defs) do
        if entry.id == "LOW_ENGINE_OIL_PRESSURE" then V.RUNTIME_STATE_DEFINITIONS[1] = entry end
    end
    local crank = "cylinderPistonCranktrain"
    local function prepare(unit)
        unit.spec_wearable = {}
        unit.getIsMotorStarted = function(self) return not self.stopped end
        unit.getIsControlled = function(self) return not self.unoccupied end
        unit.addBreakdown, unit.removeBreakdown = V.addBreakdown, V.removeBreakdown
        unit.getActiveBreakdowns, unit.hasBreakdown = V.getActiveBreakdowns, V.hasBreakdown
        unit.setBreakdownProgress = V.setBreakdownProgress
        local spec = unit.spec_AdvancedDamageSystem
        spec.components[crank] = {resource = 1, totalStress = 0, stressBaseline = 0}
        spec.components.engineOilPump = {resource = 1, totalStress = 0, stressBaseline = 0}
        V.syncRuntimeStates(unit, 100)
        return spec
    end
    local function exposure(unit, dt, expected)
        V.syncRuntimeStates(unit, dt)
        near(V.getOperationResponsibility(unit, reason), expected, "warning response after " .. dt .. " ms")
    end
    local function seize(unit)
        local handler = V.EffectRegistry.ENGINE_SEIZURE_CHANCE.handler
        handler.apply(unit, nil, handler)
        local random = math.random
        math.random = function() return 0 end
        unit.spec_AdvancedDamageSystem.activeFunctions.ENGINE_SEIZURE_CHANCE(unit, 100)
        math.random = random
        equal(unit:hasBreakdown("ENGINE_SEIZURE"), true, "pressure seizure actually recorded")
        return M.getComponentMaintenanceAssessment(unit, crank, true)
    end
    local _, deficit, active = sample(0.7, 0.4, 1, 0)
    local spec = prepare(active)
    exposure(active, 10000, 0)
    exposure(active, 5000, 0.25)
    exposure(active, 5000, 0.50)
    M.update(active, hour / 4)
    near(state(active).totalStress, 0.05 * (1 + deficit), "physical stress counted once")
    near(state(active).maintenanceStress, 0.05 * (deficit - 0.2573), "maintenance retains its share")
    near(state(active).operationStress, 0.05 * 0.2573 * 0.5, "warning covers half of remaining loss")
    near(spec.components.engineOilPump.operationStress or 0, 0, "source pump never blamed for its own failure")
    exposure(active, 5000, 0.75)
    exposure(active, 5000, 1)
    local shares = ADS_Consumables.getMaintenanceStressFactors(active)
    near(shares.operation.engineLubricationDeficit.share + shares.engineLubricationDeficit, 1,
        "proportions add up to measured loss")
    spec.engineOilPressureRatio, spec.engineOilPressureFactor = 1, 1
    exposure(active, 9999, 0)
    exposure(active, 1, 0)
    equal(spec.operationWarnings[reason], nil, "sustained normal pressure closes episode")
    equal(state(active).operationStress > 0, true, "recovery keeps accrued damage")

    local _, _, quality = sample(0.7, 1, 0.4, 0)
    prepare(quality)
    exposure(quality, 30000, 1)
    local attributed = ADS_Consumables.getMaintenanceStressFactors(quality)
    near(attributed.operation.engineLubricationDeficit.share, (0.2573 - 0.2) / 0.2573,
        "tolerated quality limits pressure contribution")

    local _, _, early = sample(1, 1, 1, 0)
    prepare(early)
    exposure(early, 29999, 0.99995)
    equal(seize(early).requiresRepair, false, "early seizure stays covered")
    local _, _, late = sample(1, 1, 1, 0)
    prepare(late)
    exposure(late, 20000, 0.5)
    late.stopped = true
    exposure(late, 60000, 0)
    late.stopped = false
    exposure(late, 100, 0.5)
    V.saveState(late, xml, "live")
    local _, _, resumed = sample(1, 1, 1, 0)
    local resumedSpec = prepare(resumed)
    V.loadState(resumed, xml, "live")
    exposure(resumed, 100, 0.5)
    exposure(resumed, 10000, 1)
    local denied = seize(resumed)
    equal(denied.requiresRepair, true, "critical seizure does not need a large stress history")
    equal(denied.operationReason, reason, "claim specifies ignored pressure")
    equal(M.getComponentMaintenanceAssessment(resumed, "engineOilPump", true).requiresRepair, false,
        "initial pump claim stays intact")
    local remote, packet = vehicle(), {}
    local originalApplicable = M.getApplicableComponents
    M.getApplicableComponents = function()
        return {M.getComponentDefinition(crank), M.getComponentDefinition("engineOilPump"), definition}
    end
    M.saveState(resumed, xml, "seized")
    M.loadState(remote, xml, "seized")
    equal(M.getComponentMaintenanceAssessment(remote, crank, true).operationReason, reason,
        "direct seizure exception survives save and load without minimum stress")
    M.getApplicableComponents = originalApplicable
    remote.isServer = false
    M.writeStream(resumed, packet)
    M.readStream(remote, packet)
    equal(M.getComponentMaintenanceAssessment(remote, crank, true).operationReason, reason,
        "joining client sees pressure denial")
    resumedSpec.components[crank].defect = true
    equal(M.getComponentMaintenanceAssessment(resumed, crank, true).requiresRepair, false,
        "defective seized component stays covered")
    M.writeUpdateStream(resumed, packet, 1)
    M.readUpdateStream(remote, packet)
    equal(M.getComponentMaintenanceAssessment(remote, crank, true).requiresRepair, false,
        "updated component retains defect precedence")

    local _, _, idle = sample(1, 1, 1, 0, 0)
    local idleSpec = prepare(idle)
    idle.unoccupied = true
    exposure(idle, 100000, 0)
    idle.unoccupied = false
    exposure(idle, 100, 0)
    local worker = ADS_AIWorker
    ADS_AIWorker = {isOilPressureAutomationActive = function() return true end}
    exposure(idle, 30000, 0)
    ADS_AIWorker = worker
    exposure(idle, 100, 0)
    exposure(idle, 60000, 1)
    near(idleSpec.operationWarnings[reason].critical, 15000, "idle accrues at quarter speed")
    exposure(idle, 60000, 1)
    equal(seize(idle).operationReason, reason, "two minutes at zero load meet the critical limit")

    local part = state(active)
    part.totalStress, part.maintenanceStress, part.operationStress = 0.4, 0.06, 0.04
    M.recordMaintenanceFailure(active, "alternator")
    equal(assessment(active, true).operationReason, reason, "combined loss crosses both thresholds")
    part.operationStress = 0.05
    near(assessment(active, true).operationStress, 0.04, "frozen warning evidence")
    M.saveState(active, xml, "evidence")
    M.loadState(restored, xml, "evidence")
    equal(assessment(restored, true).operationReason, reason, "save preserves frozen reason")
    near(assessment(restored).operationStress, 0.05, "save preserves current operation stress")
    equal(M.repairComponent(active, "alternator"), true, "repair succeeds")
    near(assessment(active).operationStress, 0, "proper repair resets operating assessment")
    equal(assessment(active, true).operationReason, nil, "proper repair clears failure evidence")
    equal(M.repairComponent(resumed, crank), true, "seized cranktrain repaired")
    equal(M.getComponentMaintenanceAssessment(resumed, crank, true).requiresRepair, false,
        "critical claim cannot follow the repaired part")
    equal(resumedSpec.operationWarnings[reason], nil, "new part gets a fresh reaction window")
    V.RUNTIME_STATE_DEFINITIONS = defs
    factors.engineLubricationDeficit = 1
end

-- Lease penalties use a later start than the component's general history.
Mission00 = {}
Utils = {prependedFunction = function() end}
addModEventListener = function() end
dofile("scripts/ADS_Leasing.lua")
local record = {componentBaselines = {alternator = {totalStress = 0.6, maintenanceStress = 0}}}
ADS_Leasing.getServiceRecord = function() return record end
local leased, client = vehicle(), vehicle()
leased.propertyState, client.propertyState = 3, 3
client.isServer = false
local function leaseRepair(target)
    return ADS_Leasing.getComponentMaintenanceAssessment(target, "alternator").requiresRepair
end
local function checkLeaseTransition(total, maintenance, nextTotal, nextMaintenance, expected)
    local part = state(leased)
    part.totalStress, part.maintenanceStress = total, maintenance
    M.initializeSyncState(leased)
    local initialStream = {}
    M.writeStream(leased, initialStream)
    M.readStream(client, initialStream)
    equal(leaseRepair(client), not expected, "client starts on previous side of lease threshold")
    part.totalStress, part.maintenanceStress = nextTotal, nextMaintenance
    equal(assessment(leased).requiresRepair, false, "general assessment stays below threshold")
    equal(leaseRepair(leased), expected, "lease assessment changes")
    equal(M.markDirty(leased), true, "lease-only change immediately requests sync")
    local update = {}
    M.writeUpdateStream(leased, update, 1)
    M.readUpdateStream(client, update)
    equal(leaseRepair(client), expected, "lease assessment agrees after update")
    equal(M.markDirty(leased), false, "unchanged lease does not repeat the update")
end
checkLeaseTransition(0.699, 0.099, 0.701, 0.101, true)
checkLeaseTransition(1.003, 0.101, 1.005, 0.101, false)
state(leased).totalStress = 1.006
equal(M.markDirty(leased), false, "small changes within the lease band stay throttled")
leased.propertyState = 1
state(leased).totalStress = 1.003
equal(M.markDirty(leased), false, "owned vehicle ignores previous lease thresholds")

-- A dirty flag alone cannot protect the threshold if the codec rounds the
-- remaining resource back up to the exact repair minimum.
local minimum = ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE
local worn = vehicle()
state(worn).resource = minimum
M.initializeSyncState(worn)
for _, resource in ipairs({minimum - 0.0000001, minimum, minimum - 0.001}) do
    state(worn).resource = resource
    equal(M.markDirty(worn), true, "crossing the repair minimum requests sync")
    local update = {}
    M.writeUpdateStream(worn, update, 1)
    M.readUpdateStream(client, update)
    equal(state(client).resource < minimum, resource < minimum, "repair eligibility survives update")
    equal(M.markDirty(worn), false, "unchanged resource stays clean")
end

print("Component maintenance stress: " .. checks .. " checks passed")
