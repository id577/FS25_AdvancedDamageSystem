-- Shared regression scenarios for the release and development vehicle paths.
math.clamp = function(x, a, b) return math.min(math.max(x, a), b) end
local function noop() end
local function yes() return true end
local function no() return false end
AdvancedDamageSystem = {sanitizeNumber = function(v, fallback) return tonumber(v) or fallback end}
g_currentModDirectory = ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Audio.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_ExhaustPuffs.lua")
dofile("scripts/core/ADS_Hydraulic.lua")
dofile("scripts/core/ADS_Consumables.lua")
local P = ADS_VehiclePerformance
local v = {
    spec_AdvancedDamageSystem = {}, spec_motorized = {}, isClient = true, isServer = true,
    spec_attacherJoints = {attacherJoints = {}, attachedImplements = {}},
    spec_cylindered = {movingTools = {}}, getRootVehicle = function(self) return self end,
    getIsADSExcluded = no, getIsAIActive = yes, getIsMotorStarted = yes
}
local spec = v.spec_AdvancedDamageSystem
P.initializeState(v)
local calls, stops, adStops = 0, 0, 0
local resolve = P.resolveEffect
P.resolveEffect = function(...)
    calls = calls + 1
    return resolve(...)
end
local function change(debugEffects)
    spec.debugEffects = debugEffects
    P.invalidateResolvedEffects(v)
    calls = 0
end

-- A neutral frame must call native physics exactly once, preserving nil results.
local nativeCalls = 0
local function native(self, dt, arg)
    assert(self == v and dt == 16 and arg == 42)
    nativeCalls = nativeCalls + 1
    return 17, nil, 44
end
local function tick()
    local before = nativeCalls
    local x, y, z = P.applyHydraulicDamageToAttacher(v, native, 16, 42)
    assert(x == 17 and y == nil and z == 44)
    x, y, z = P.applyHydraulicDamageToCylindered(v, native, 16, 42)
    assert(x == 17 and y == nil and z == 44 and nativeCalls == before + 2)
end
local hitches = {}
spec.hydraulicHoldDriftCache = {hitches = hitches}
tick()
calls = 0
local originalPairs = pairs
pairs = function(t)
    assert(t ~= v.spec_attacherJoints.attacherJoints and t ~= v.spec_attacherJoints.attachedImplements)
    return originalPairs(t)
end
for _ = 1, 100 do tick() end
pairs = originalPairs
assert(calls == 0 and spec.hydraulicHoldDriftCache.hitches == hitches)
spec.hydraulicFlowSteps = {0, 0, 0, 0}
tick()
assert(calls > 0, "flow starvation bypasses the neutral cache")
spec.hydraulicFlowSteps = nil
local sim = ADS_Config.HYDRAULICS.SIMULATION
local enabled = sim.ENABLED
sim.ENABLED = not enabled
calls = 0
tick()
assert(calls > 0)
sim.ENABLED = enabled
change({HYDRAULIC_HOLD_DRIFT_EFFECT = {value = 0.6}, WORK_EQUIPMENT_HOLD_DRIFT_EFFECT = {value = 0.5},
    WORK_EQUIPMENT_STICKING_EFFECT = {value = 0.2}, WORK_EQUIPMENT_BACKLASH_EFFECT = {value = 100}})
tick()
assert(calls > 0 and v.spec_attacherJoints.adsHoldDriftCleanup)
local joint = {ads_holdDriftForced = true, ads_holdDriftPreviousAlpha = 1, ads_holdDriftCommandPending = true}
local implement = {ads_holdDriftOrigDoCheckSpeedLimit = yes, doCheckSpeedLimit = no, ads_holdDriftBypassSpeedLimit = true}
v.spec_attacherJoints.attacherJoints[1] = joint
v.spec_attacherJoints.attachedImplements[1] = {object = implement, jointDescIndex = 1}
spec.hitchHoldDriftStates[1], spec.hitchHoldRestorePending[1], hitches[1] = {}, true, {}
local cyl = v.spec_cylindered
cyl.adsWorkEquipmentInput, cyl.adsHoldDriftRemainders, cyl.adsHoldDriftPreviousRotations = {}, {}, {}
change({})
tick()
assert(not joint.ads_holdDriftForced and not joint.ads_holdDriftPreviousAlpha and not joint.ads_holdDriftCommandPending)
assert(implement.doCheckSpeedLimit == yes and not implement.ads_holdDriftBypassSpeedLimit)
assert(next(spec.hitchHoldDriftStates) == nil and next(spec.hitchHoldRestorePending) == nil)
assert(not cyl.adsWorkEquipmentInput and not cyl.adsHoldDriftRemainders and not cyl.adsHoldDriftPreviousRotations)
local clean = spec.hydraulicHoldDriftCache.hitches
calls = 0
tick()
assert(calls == 0 and clean == spec.hydraulicHoldDriftCache.hitches and next(clean) == nil)
spec.hitchHoldDriftStates[1] = {}
tick()
assert(next(spec.hitchHoldDriftStates) == nil, "late incoming pose must still be cleared")

-- AI decisions must include dynamic metadata and arbitrary debug overrides.
AIMessageErrorVehicleBroken = {new = noop}
v.stopCurrentAIJob = function() stops = stops + 1 end
v.ad = {stateModule = {isActive = yes}}
v.stopAutoDrive = function() adStops = adStops + 1 end
calls = 0
for _ = 1, 200 do P.syncDisableAiWorkers(v) end
assert(calls == 0 and stops == 0)
change({HYDRAULIC_SPEED_MODIFIER = {value = -0.5, disableAi = true}})
P.syncDisableAiWorkers(v)
assert(calls == 1 and stops == 1 and adStops == 1)
change({})
P.ConditionRegistry.TEST_AI = {effects = {
    {id = "HITCH_SPEED_MODIFIER", parameters = {value = -0.4}, metadata = {disableAi = true}, metadataProgress = 0.8}
}}
spec.activeBreakdowns.TEST_AI = {breakdownProgress = 0.5}
P.syncDisableAiWorkers(v)
assert(stops == 1 and calls == 1)
spec.activeBreakdowns.TEST_AI.breakdownProgress = 1
change({})
P.syncDisableAiWorkers(v)
assert(stops == 2 and adStops == 2)
spec.activeBreakdowns.TEST_AI = nil
change({})
P.syncDisableAiWorkers(v)
assert(stops == 2 and calls == 0)
spec.activeBreakdowns.OVERHEAT_PROTECTION = {breakdownProgress = 1}
change({})
P.syncDisableAiWorkers(v)
assert(stops == 3 and adStops == 3 and calls == 1, "production overheat must stop both workers")
spec.activeBreakdowns.OVERHEAT_PROTECTION = nil
change({})


-- Compare every registered condition against the original registry walk.
AdvancedDamageSystem.TRANSMISSION_TYPES = {UNKNOWN = 0, VARIABLE = 1}
for id in pairs(P.ConditionRegistry) do
    for _, progress in ipairs({0, 0.5, 1}) do
        spec.activeBreakdowns[id] = {breakdownProgress = progress}
        change({})
        local expected = false
        for effectId in pairs(P.EffectRegistry) do
            local effect = P.resolveEffect(v, effectId)
            if effect and effect.metadata and effect.metadata.disableAi then
                expected = true
                break
            end
        end
        change({})
        local before, adBefore = stops, adStops
        P.syncDisableAiWorkers(v)
        assert((stops > before) == expected and (adStops > adBefore) == expected, id .. " at " .. progress)
        spec.activeBreakdowns[id] = nil
    end
end
change({})

-- Skip optional control work, retain callbacks and use one loader lookup.
local cotton, sticking, active, loaders = 0, 0, 0, 0
P.captureCottonModuleState = function() cotton = cotton + 1 end
P.restoreCottonModuleState = P.captureCottonModuleState
P.updateWorkEquipmentStickingStates = function() sticking = sticking + 1 end
spec.activeFunctions.test = function() active = active + 1 end
ADS_ImplementState = {getAttachedFrontLoader = function() loaders = loaders + 1 end}
P.updateActiveFunctions(v, 100)
assert(active == 1 and cotton == 0 and sticking == 0)
assert(loaders == (P.combineImplementHydraulicPerformance ~= nil and 1 or 0))
spec.cottonModuleRestorePending, cyl.adsWorkEquipmentInput = true, {}
P.updateActiveFunctions(v, 100)
assert(cotton == 2 and sticking == 1 and active == 2)

-- A dedicated process may still report isClient. Even populated samples must stay silent.
g_dedicatedServer = {}
local played = 0
g_soundManager = {playSample = function() played = played + 1 end}
spec.samples = {test = {}}
assert(ADS_Utils.isHeadlessServer() and not ADS_Audio.play(v, "test"))
assert(ADS_Audio.loadVehicleSamples(v) == nil and ADS_Audio.loadGlobalSamples() == nil)
assert(ADS_Audio.loadToolSamples({}) == nil)
v.raiseActive = function() error("headless presentation woke a vehicle") end
P.EffectRegistry.EXHAUST_SMOKE_EFFECT.handler.apply(v)
ADS_ExhaustPuffs.update(v, 16)
ADS_Consumables.receiveRadiatorFanPresentation(v, 1, 500, 10, 1)
ADS_Consumables.receiveRadiatorFanDust(v, 1, 500, 1, 10)
ADS_Hydraulic.updateSound(v, 100)
assert(ADS_Consumables.updateAirFilterDustPresentation(nil, 100, 1) == nil)
assert(not ADS_Audio.updateLoop(v, "test", {volume = 1}))
assert(spec.exhaustSmoke == nil and spec.radiatorFanDust == nil and played == 0)
local file = assert(io.open("scripts/core/ADS_Specialization.lua", "r"))
-- Lua on Linux keeps the CRLF line endings of a Windows checkout.
local code = file:read("*a"):gsub("\r\n", "\n")
file:close()
for _, method in ipairs({"onUpdate", "onPostUpdate"}) do
    assert(loadstring(assert(code:match("function AdvancedDamageSystem:" .. method .. "%(.-\nend\n"))))()
end
local presentation, simulation = 0, 0
local function visual() presentation = presentation + 1 end
local function simulate() simulation = simulation + 1 end
ADS_ThrottleControl, ADS_Thermal, ADS_VehicleState = {update = noop}, {syncVanillaMotorTemperature = simulate},
    {updateFuelConsumption = simulate}
v.updateVehicleStateSnapshot, v.getSmoothedTemperature, v.updateAiWorkerCruiseControl = simulate, noop, noop
AdvancedDamageSystem.updateStartButtonActionEvents, registerVehicle, syncBlinkingWarning = noop, noop, visual
ADS_ServicePointHud = {updatePreShiftInspectionCache = visual}
local pressureSamples = 0
ADS_Consumables = {updateEngineOilPressure = function() pressureSamples = pressureSamples + 1 end,
    updatePreShiftInspectionCache = visual, updateCoolingFanAudio = visual, updateRadiatorFanAudio = visual,
    updateRadiatorFanDust = visual, updateRadiatorFanDustPresentation = visual}
ADS_Hydraulic.updateSound = visual
ADS_ExhaustPuffs = {skipDistantPresentation = no, update = visual}
P.syncIgnitionLockInput, P.syncSideNotifications = noop, visual
P.syncRuntimeStates, P.syncDisableAiWorkers, P.updateActiveFunctions = simulate, simulate, simulate
-- A shop update without ADS state must not enter the excluded vehicle cleanup.
local preview = {getIsADSExcluded = yes}
AdvancedDamageSystem.onUpdate(preview, 16)
preview.spec_AdvancedDamageSystem = {radiatorFanDust = {}}
ADS_Consumables.releaseRadiatorFanDust = visual
AdvancedDamageSystem.onUpdate(preview, 16)
assert(presentation == 1 and simulation == 0, "cleanup resumes when ADS state becomes available")
presentation = 0

spec.onUpdateTimer, spec.radiatorFanDust, spec.radiatorFanAudio = 0, {}, {}
local function update()
    AdvancedDamageSystem.onUpdate(v, ADS_Config.SPECIALIZATION.UPDATE_DELAY)
    AdvancedDamageSystem.onPostUpdate(v, 16)
end
update()
assert(simulation == 6 and presentation == 0)
g_dedicatedServer, g_server, g_client = nil, {}, {}
update()
assert(simulation == 12 and presentation == 9 and ADS_Audio.play(v, "test") and played == 1)
ADS_ExhaustPuffs.skipDistantPresentation = yes
update()
assert(simulation == 18 and presentation == 16, "distance skips only the two frame presentations")
assert(pressureSamples == 3, "dedicated, listen host and distant vehicles sample pressure once per runtime tick")
g_dedicatedServerInfo, g_server = {}, nil
assert(not ADS_Utils.isHeadlessServer())
g_server, g_client = {}, nil
assert(ADS_Utils.isHeadlessServer())

-- The 100 ms scheduler keeps its phase without counting a previous
-- remainder twice or skipping elapsed time on a long frame.
do
    local samples = {}
    P.syncRuntimeStates = function(_, dt) samples[#samples + 1] = dt end
    spec.onUpdateTimer, spec.onUpdateRemainder = 0, 0
    for _, dt in ipairs({40, 85, 200, 15, 60, 150, 50}) do
        AdvancedDamageSystem.onUpdate(v, dt)
    end
    assert(#samples == 5 and samples[1] == 125 and samples[2] == 200 and samples[3] == 75
        and samples[4] == 150 and samples[5] == 50, "each runtime sample receives its actual elapsed time")
    assert(spec.onUpdateTimer == 0)
    assert(pressureSamples == 8, "oil pressure follows the runtime timer, including long frames")
    spec.onUpdateTimer, spec.onUpdateRemainder = 100, 100
    AdvancedDamageSystem.onUpdate(v, 16)
    assert(samples[6] == 16, "initial update does not charge the primed interval")
    P.syncRuntimeStates = simulate
end
g_isDedicatedServer, g_dedicatedServerInfo = true, nil
assert(ADS_Utils.isHeadlessServer())
