-- Exercise the registered turn-on wrapper, the event frame and actual component
-- damage together; verify independence from timestep and hourly multipliers.
-- Mechanical connections also gate live activity, angles and failure handlers.
dofile("tests/ADS_PtoLoadTest.lua")
dofile("scripts/ADS_Utils.lua")
local assertions = 0
local function near(actual, expected, message)
    assertions = assertions + 1
    if type(actual) ~= "number" or math.abs(actual - expected) > 0.00000001 then
        error(message .. ": got " .. tostring(actual) .. ", expected " .. tostring(expected))
    end
end
local function check(value, message)
    assertions = assertions + 1
    if not value then error(message) end
end
Utils = {appendedFunction = function(original, appended)
    return function(...)
        original(...)
        appended(...)
    end
end}
TurnOnVehicle = {registerOverwrittenFunctions = function(vehicleType)
    vehicleType.nativeRegistrations = (vehicleType.nativeRegistrations or 0) + 1
end}
SpecializationUtil = {registerOverwrittenFunction = function(vehicleType, name, fn)
    check(name == "setIsTurnedOn", "all TurnOnVehicle types receive the wrapper")
    vehicleType.wrapper = fn
    vehicleType.hookRegistrations = (vehicleType.hookRegistrations or 0) + 1
end}
ADS_VehicleState.installPtoEngagementTracking()
ADS_VehicleState.installPtoEngagementTracking()
local vehicleType = {}
TurnOnVehicle.registerOverwrittenFunctions(vehicleType)
near(vehicleType.hookRegistrations, 1, "hook installation is idempotent")
near(vehicleType.nativeRegistrations, 1, "native registration is retained")
local turnOn = vehicleType.wrapper

ADS_VehiclePerformance = {
    ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end,
    endEffectUpdateBatch = function() end,
    resolveEffectForComponent = function() return 1 end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end,
    raiseDirty = function() end, markDirty = function() end
}
-- Isolate shock from continuous wear and existing load/angle/vibration factors.
ADS_Components.isComponentActive = function() return false end
ADS_Components.isComponentIdle = function() return false end
local function rootVehicle(ratio, ready)
    local root = {
        isServer = true, running = true,
        motor = {rpm = ratio * 2000, maxRpm = 2000, peakMotorPower = 300,
            getLastRealMotorRpm = function(self) return self.rpm end},
        getMotor = function(self) return self.motor end,
        getIsMotorStarted = function(self) return self.running end,
        getIsADSExcluded = function(self) return self.excluded == true end,
        raiseDirtyFlags = function(self) self.dirtyCalls = (self.dirtyCalls or 0) + 1 end,
        getAttachedImplements = function(self) return self.attachedImplements or {} end,
        spec_AdvancedDamageSystem = {}
    }
    ADS_VehicleState.initializeState(root)
    ADS_Factors.initializeState(root)
    local spec = root.spec_AdvancedDamageSystem
    spec.reliability, spec.isUnderRoof, spec.adsDirtyFlag_components = 1, true, 4
    spec.components = {
        ptoClutch = {resource = 1, stress = 0, partType = "OEM"},
        ptoDriveShaft = {resource = 1, stress = 0, partType = "OEM"}
    }
    spec.activeBreakdowns = {}
    ADS_Components.initializeSyncState(root)
    if ready ~= false then ADS_Factors.update(root, 50) end
    return root
end
local function nativeTurnOn(object, enabled, noEventSend)
    object.receivedNoEventSend = noEventSend
    if object.spec_turnOnVehicle.isTurnedOn ~= enabled then
        object.spec_turnOnVehicle.isTurnedOn = enabled
        if enabled and object.onTurnedOn ~= nil then object:onTurnedOn() end
    end
    return "native-result"
end
local function implement(root, pto)
    local object = {
        rootVehicle = root,
        spec_turnOnVehicle = {isTurnedOn = false},
        getIsTurnedOn = function(self) return self.spec_turnOnVehicle.isTurnedOn end,
        getIsPowerTakeOffActive = function(self) return self:getIsTurnedOn() end,
        setIsTurnedOn = function(self, enabled) return turnOn(self, nativeTurnOn, enabled) end
    }
    if pto ~= false then
        object.spec_powerConsumer = {ptoRpm = 540, neededMaxPtoPower = 20}
        object.getConsumedPtoTorque = function(self)
            return self.spec_turnOnVehicle.isTurnedOn and 0.2 or 0
        end
        local input = {connectedOutput = {}, connectedVehicle = root}
        object.getInputPowerTakeOffs = function() return {input} end
        root.getOutputPowerTakeOffsByJointDescIndex = function() return {{connectedInput = input}} end
    end
    root.attachedImplements = {{object = object, jointDescIndex = 1}}
    return object
end
local function tick(root, dt)
    ADS_Factors.update(root, dt or 50)
    ADS_Components.update(root, dt or 50)
end

local shockId = "ptoEngagementShock"
local function adsImplement(root, pto)
    local object = implement(root, pto)
    object.isServer = true
    object.spec_AdvancedDamageSystemImplement = {
        implementCapabilities = {hasPtoInput = pto ~= false, tillageProfile = "cultivator"},
        operatingState = {hasWorkContact = false},
        hitchContext = {isAttached = true, isLowered = false, rootVehicle = root}
    }
    ADS_Factors.initializeState(object)
    return object
end

local function getShockEntry(vehicle, expectedCount)
    local shockEntry, count = nil, 0
    for _, entry in ipairs(ADS_Factors.getDisplayEntries(vehicle)) do
        if entry.id == shockId then
            count = count + 1
            shockEntry = entry
        end
    end
    near(count, expectedCount, "PTO event occurs at most once in applicable debug lists")
    return shockEntry
end

for _, case in ipairs({{0.5, 0}, {0.6, 0}, {0.7, 0.0625}, {0.8, 0.25}, {0.9, 0.5625}, {1, 1}, {1.2, 1}}) do
    for _, dt in ipairs({16, 1000}) do
        local root = rootVehicle(case[1])
        local object = implement(root)
        check(turnOn(object, nativeTurnOn, true, true) == "native-result", "wrapper retains the native result")
        check(object.receivedNoEventSend == true, "server/native noEventSend flag is retained")
        tick(root, dt)
        local spec = root.spec_AdvancedDamageSystem
        near(ADS_Factors.get(root, "ptoEngagementShock"), case[2], "agreed quadratic intensity")
        near(spec.components.ptoClutch.resource, 1 - 0.0020 * case[2], "clutch resource loss per engagement")
        near(spec.components.ptoClutch.stress, 0.020 * case[2], "clutch stress excludes hourly multiplier 28")
        near(spec.components.ptoDriveShaft.resource, 1 - 0.0008 * case[2], "shaft resource loss per engagement")
        near(spec.components.ptoDriveShaft.stress, 0.008 * case[2], "shaft stress excludes hourly multiplier 18")
        near(spec.componentDebug.ptoClutch.stressDeltaPerHour, 0, "click stress is not presented as an hourly rate")
        near(spec.componentDebug.ptoClutch.eventStressToAdd, 0.020 * case[2], "debug exposes the actual event stress")
        ADS_Components.update(root, dt)
        near(spec.components.ptoClutch.stress, 0.020 * case[2], "the same frame cannot charge a component twice")
        turnOn(object, nativeTurnOn, true)
        tick(root, dt)
        near(spec.components.ptoClutch.stress, 0.020 * case[2], "holding/repeating ON does not retrigger")
        near(ADS_Factors.get(root, "ptoEngagementShock"), 0, "event intensity clears on the next frame")
    end
end

-- Restore/initialization and clients must not create authoritative events.
for _, mode in ipairs({"loading", "client", "stopped", "excluded", "disabled", "nonPto", "rejected"}) do
    local root = rootVehicle(1, mode ~= "loading")
    local object = adsImplement(root, mode ~= "nonPto")
    if mode == "client" then root.isServer = false end
    if mode == "stopped" then root.running = false end
    if mode == "excluded" then root.excluded = true end
    if mode == "disabled" then ADS_Config.FACTORS.PTO_ENGAGEMENT_SHOCK.ENABLED = false end
    turnOn(object, mode == "rejected" and function() end or nativeTurnOn, true, true)
    root.isServer, root.running, root.excluded = true, true, false
    ADS_Config.FACTORS.PTO_ENGAGEMENT_SHOCK.ENABLED = true
    tick(root)
    ADS_Factors.updateImplement(object, 50)
    near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0, "no phantom impact: " .. mode)
    near(ADS_Factors.getEventCount(object, shockId), 0, "no implement event: " .. mode)
end

-- Two genuine starts before a frame are both retained, including ON/OFF taps.
local root = rootVehicle(1)
local object = adsImplement(root)
for _ = 1, 2 do
    turnOn(object, nativeTurnOn, true)
    turnOn(object, nativeTurnOn, false)
end
tick(root)
ADS_Factors.updateImplement(object, 50)
near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0.04, "both short starts are applied once")
near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 2, "event count retains multiple starts")
near(ADS_Factors.getEventCount(object, shockId), 2, "independent fast starts also reach the implement")

-- Combine/startThreshing enables a nested cutter in the same turn-on call.
for _, ratio in ipairs({0.5, 1}) do
    root = rootVehicle(ratio)
    local header = implement(root)
    root.spec_turnOnVehicle = {isTurnedOn = false}
    root.spec_powerConsumer = {ptoRpm = 400, neededMaxPtoPower = 10}
    root.getConsumedPtoTorque = function(self) return self.spec_turnOnVehicle.isTurnedOn and 0.1 or 0 end
    root.onTurnedOn = function(self)
        self.motor.rpm = 2000 -- automatic governor changes RPM before enabling the header
        turnOn(header, nativeTurnOn, true, true)
    end
    turnOn(root, nativeTurnOn, true)
    tick(root)
    near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 1, "combine and header count as one command")
    near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, ratio > 0.6 and 0.020 or 0,
        "RPM is captured before automatic governor changes")
end

do
    g_currentMission = {time = 1000}
    local tractor = rootVehicle(0.8)
    local front = adsImplement(tractor)
    local rear = adsImplement(tractor)
    local idle = adsImplement(tractor)
    local disconnected = adsImplement(tractor)
    disconnected:getInputPowerTakeOffs()[1].connectedOutput = nil
    local hydraulic = adsImplement(tractor, false)
    tractor.attachedImplements = {{object = front}, {object = rear}, {object = idle},
        {object = disconnected}, {object = hydraulic}}
    near(getShockEntry(idle, 1).intensity, 0, "mechanical input is visible while idle")
    getShockEntry(hydraulic, 0)

    front.onTurnedOn = function(self)
        tractor.motor.rpm = 2000 -- after the command's capture, before its nested starts
        rear:setIsTurnedOn(true)
        rear:setIsTurnedOn(false)
        rear:setIsTurnedOn(true)
        disconnected:setIsTurnedOn(true)
        hydraulic:setIsTurnedOn(true)
    end
    -- The wrapper must collect recipients from transitions, not scan the tractor's attachments.
    local getAttachedImplements = tractor.getAttachedImplements
    tractor.getAttachedImplements = function() error("attachment scan during PTO recording") end
    front:setIsTurnedOn(true)
    tractor.getAttachedImplements = getAttachedImplements
    tick(tractor)
    near(ADS_Factors.getEventCount(tractor, shockId), 1, "multiple implements do not duplicate the tractor event")
    near(tractor.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0.005, "tractor takes only one impact")
    near(getShockEntry(tractor, 1).intensity, 0.25, "tractor still displays the original factor")
    for _, tool in ipairs({front, rear}) do
        ADS_Factors.updateImplement(tool, 50)
        near(ADS_Factors.getEventCount(tool, shockId), 1, "each engaged implement gets one event per command")
        local entry = getShockEntry(tool, 1)
        near(entry.intensity, 0.25, "each recipient uses the original tractor RPM without work contact")
        check(entry.isEvent and entry.diagnostic == "last R0.80 I0.25; events 1",
            "implement exposes pre-engagement RPM, intensity and event count")
    end
    near(ADS_Factors.getFrame(front).eventImpacts[shockId].intensity, 0.25, "first implement holds its own impact")
    check(ADS_Factors.getFrame(front).eventImpacts[shockId] ~= ADS_Factors.getFrame(rear).eventImpacts[shockId],
        "separate frames do not share mutable impacts")
    for _, tool in ipairs({idle, disconnected, hydraulic}) do
        ADS_Factors.updateImplement(tool, 50)
        near(ADS_Factors.getEventCount(tool, shockId), 0, "other attachments get no event")
        near(ADS_Factors.getDisplayIntensity(tool, shockId), 0, "other attachments get no held peak")
    end
    front:setIsTurnedOn(true)
    front:setIsTurnedOn(false)
    ADS_Factors.updateImplement(front, 50)
    near(ADS_Factors.getEventCount(front, shockId), 0, "repeated ON and OFF queue no extra implement events")
    near(ADS_Factors.get(front, shockId), 0, "implement intensity clears after the event frame")
    g_currentMission.time = 3999
    local heldEntry = getShockEntry(front, 1)
    check(heldEntry.isPeakHold, "implement peak is display only")
    near(heldEntry.intensity, 0.25, "implement peak lasts the full hold window")
    g_currentMission.time = 4000
    near(ADS_Factors.getDisplayIntensity(front, shockId), 0, "implement peak expires at three seconds")
    g_currentMission = nil
end

local function setAutomation(object, mode)
    if mode == "AI" then object.getIsAIActive = function() return true end end
    if mode == "CP" then object.getIsCpActive = function() return true end end
    if mode == "AD" then object.ad = {stateModule = {isActive = function() return true end}} end
end

for _, mode in ipairs({"AI", "CP", "AD"}) do
    for _, automationOnRoot in ipairs({true, false}) do
        local tractor = rootVehicle(1)
        local tool = adsImplement(tractor)
        setAutomation(automationOnRoot and tractor or tool, mode)
        tool:setIsTurnedOn(true)
        tick(tractor)
        ADS_Factors.updateImplement(tool, 50)
        near(ADS_Factors.getEventCount(tractor, shockId), automationOnRoot and 0 or 1,
            "tractor automation exclusions are unchanged: " .. mode)
        near(ADS_Factors.getEventCount(tool, shockId), 0, "automated operation produces no implement event: " .. mode)
    end
end

for _, mode in ipairs({"excluded", "playerExcluded", "client", "noInput"}) do
    local tractor = rootVehicle(1)
    local tool = adsImplement(tractor)
    local spec = tool.spec_AdvancedDamageSystemImplement
    if mode == "excluded" then tool.getIsADSExcluded = function() return true end end
    if mode == "playerExcluded" then spec.isExcludedByPlayer = true end
    if mode == "client" then tool.isServer = false end
    if mode == "noInput" then spec.implementCapabilities.hasPtoInput = false end
    tool:setIsTurnedOn(true)
    tick(tractor)
    near(ADS_Factors.getEventCount(tractor, shockId), 1, "recipient filtering preserves the tractor event: " .. mode)
    check(spec.factorRuntime.pendingEvents[shockId] == nil, "ineligible implement receives no event: " .. mode)
end

do
    local tractor = rootVehicle(0.6)
    local tool = adsImplement(tractor)
    tool:setIsTurnedOn(true)
    tractor.motor.rpm = 2000
    tick(tractor)
    ADS_Factors.updateImplement(tool, 50)
    near(getShockEntry(tool, 1).intensity, 0, "raising RPM after a safe start does not create a shock")
    ADS_Factors.updateImplement(tool, 50)
    near(ADS_Factors.getDisplayIntensity(tool, shockId), 0, "a zero-intensity start holds no peak")
end

root = rootVehicle(1)
object = implement(root)
object.getConsumedPtoTorque = function() return 0 end
turnOn(object, nativeTurnOn, true)
tick(root)
near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0.020,
    "variable consumer with zero working load still starts its rotor")
check(root.dirtyCalls > 0, "event damage raises the existing component dirty flag")

-- Pending events are transient; saved state contains only persistent timers.
root = rootVehicle(1)
object = implement(root)
turnOn(object, nativeTurnOn, true)
local saved = {}
ADS_Factors.saveState(root, {setValue = function(_, key, value) saved[key] = value end}, "ads")
check(not saved["ads#factorRuntime"]:find("pto"), "event/readiness data is absent from saves")
local loaded = rootVehicle(1, false)
ADS_Factors.loadState(loaded, {getValue = function(_, key) return saved[key] end}, "ads")
tick(loaded)
near(loaded.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0, "loading does not replay pending damage")

root = rootVehicle(1)
object = implement(root)
root.isUnderService = function() return true end
turnOn(object, nativeTurnOn, true)
tick(root)
near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0, "workshop/service suppresses event damage")
root.isUnderService = nil
ADS_Components.update(root, 50)
near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0, "suppressed service damage cannot replay later")

root = rootVehicle(1)
object = implement(root)
local oldLifespan = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 200
root.spec_AdvancedDamageSystem.reliability = 2
turnOn(object, nativeTurnOn, true)
tick(root)
near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0.005, "lifespan and reliability scale event stress")
near(root.spec_AdvancedDamageSystem.components.ptoClutch.resource, 1 - 0.0005, "lifespan and reliability scale event wear")
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = oldLifespan

root = rootVehicle(1)
object = implement(root)
local oldStressScale = ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER
ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER = 0
turnOn(object, nativeTurnOn, true)
tick(root)
near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0, "global stress setting also controls event stress")
near(root.spec_AdvancedDamageSystem.components.ptoClutch.resource, 0.9980, "disabling stress preserves event wear")
ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER = oldStressScale

root = rootVehicle(1)
object = adsImplement(root)
local nestedTool = adsImplement(root)
check(not pcall(turnOn, object, function()
    nestedTool:setIsTurnedOn(true)
    error("rejected native operation")
end, true), "native errors propagate")
check(root.spec_AdvancedDamageSystem.ptoEngagementCommand == nil, "failed native calls release the command context")
ADS_Factors.updateImplement(nestedTool, 50)
near(ADS_Factors.getEventCount(nestedTool, shockId), 0, "a failed command discards even collected recipients")
turnOn(object, nativeTurnOn, true)
tick(root)
ADS_Factors.updateImplement(object, 50)
near(ADS_Factors.getEventCount(object, shockId), 1, "a later command reaches its own implement")
near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress, 0.020, "a later command survives an earlier native error")

-- An event that reaches the existing resource ceiling triggers the usual failure.
root = rootVehicle(1)
object = implement(root)
local failureId = "PTO_CLUTCH_FAILURE"
ADS_VehiclePerformance.ConditionRegistry[failureId] = {kind = "component"}
root.spec_AdvancedDamageSystem.components.ptoClutch.stress = 0.998
root.hasBreakdown = function(self, id) return self.spec_AdvancedDamageSystem.activeBreakdowns[id] ~= nil end
root.addBreakdown = function(self, id, state)
    self.spec_AdvancedDamageSystem.activeBreakdowns[id] = state
    return true
end
turnOn(object, nativeTurnOn, true)
tick(root)
check(root:hasBreakdown(failureId), "shock uses the existing component failure path")
near(root.spec_AdvancedDamageSystem.components.ptoClutch.stress,
    root.spec_AdvancedDamageSystem.components.ptoClutch.resource, "stress remains bounded by remaining resource")
-- Use the actual attachment sampler, including mixed branches and angles.
local sampleImplements
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_VehicleState.updateVehicleStateSnapshot, index)
    if name == nil then break end
    if name == "updateImplementChainState" then sampleImplements = value; break end
end
check(sampleImplements ~= nil, "attachment sampler is available")
for _, liveTorque in ipairs({0, 0.2}) do
    root = rootVehicle(1)
    object = implement(root)
    object.getInputPowerTakeOffs = nil
    object.getDoConsumePtoPower = function(self) return self:getIsTurnedOn() end
    object.getPtoRpm = function() return 540 end
    object.getConsumedPtoTorque = function() return liveTorque end
    root.getOutputPowerTakeOffsByJointDescIndex = nil
    turnOn(object, nativeTurnOn, true)
    sampleImplements(root)
    tick(root)
    check(not root.spec_AdvancedDamageSystem.hasConnectedPto, "unconnected tool has no shaft")
    check(not root.spec_AdvancedDamageSystem.isPtoActive, "generic ON/power/RPM/torque do not activate the PTO")
    check(not ADS_VehicleState.getIsPtoActive(root), "live failure check also excludes unconnected tools")
    near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 0, "no event or tutorial for an unconnected consumer")
    near(root.spec_AdvancedDamageSystem.components.ptoClutch.resource, 1, "unconnected tool cannot damage clutch on startup")
    near(root.spec_AdvancedDamageSystem.components.ptoDriveShaft.stress, 0, "unconnected tool cannot stress the shaft")
    check(not ADS_VehicleState.disengagePtoConsumers(root), "PTO failure leaves an unconnected tool enabled")
    check(object:getIsTurnedOn(), "hydraulic tool remains on")
end

localDirectionToWorld = function(node) return math.sin(node.angle), 0, math.cos(node.angle) end
MathUtil = {
    vector3Normalize = function(x, y, z) return x, y, z end,
    vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end,
    dotProduct = function(x, y, z, a, b, c) return x*a + y*b + z*c end
}
root = rootVehicle(1)
object = implement(root)
local input = object:getInputPowerTakeOffs()[1]
input.inputNode = {angle = math.rad(50)}
local hydraulic = implement(root)
hydraulic.getInputPowerTakeOffs = nil
root.attachedImplements = {{object = object, jointDescIndex = 1}, {object = hydraulic, jointDescIndex = 2}}
root.spec_AdvancedDamageSystem.adsVehicleCapabilities = {ptoLubricationEnabled = true}
input.connectedOutput = {connectedInput = input, outputNode = {angle = 0}, connectedVehicle = object}
root.spec_AdvancedDamageSystem.externalPtoOutputs = {[input.connectedOutput] = true}
root.getOutputPowerTakeOffsByJointDescIndex = function(_, index)
    return index == 1 and {input.connectedOutput} or {}
end
turnOn(hydraulic, nativeTurnOn, true)
sampleImplements(root)
tick(root)
check(root.spec_AdvancedDamageSystem.hasConnectedPto, "idle mechanical branch is still connected")
check(not root.spec_AdvancedDamageSystem.isPtoShaftActive, "an idle shaft does not work its grease")
check(not root.spec_AdvancedDamageSystem.isPtoActive, "hydraulic branch cannot activate the idle mechanical branch")
near(root.spec_AdvancedDamageSystem.maxConnectedPtoAngleDeg, 0, "idle shaft does not supply the active angle")
near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 0, "a neighboring shaft does not authorize startup damage")
turnOn(object, nativeTurnOn, true)
sampleImplements(root)
tick(root)
check(root.spec_AdvancedDamageSystem.isPtoActive, "real connected consumer activates PTO")
near(root.spec_AdvancedDamageSystem.maxConnectedPtoAngleDeg, 50, "active shaft angle is sampled")
check(root.spec_AdvancedDamageSystem.isPtoShaftActive, "linked shaft works its grease")
near(root.spec_AdvancedDamageSystem.ptoShaftAngleDeg, 50, "working angle reaches the shaft grease calculation")
near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 1, "real connected consumer still triggers startup shock")
check(ADS_VehicleState.getIsPtoActive(root), "live failure check finds the mechanical branch")
check(ADS_VehicleState.disengagePtoConsumers(root), "failure disables a mechanical consumer")
check(not object:getIsTurnedOn() and hydraulic:getIsTurnedOn(), "failure disables only the mechanical branch")

-- Exercise both production failure handlers, retaining their event transport.
local file = assert(io.open("scripts/core/ADS_VehiclePerformance.lua", "r"))
local source = file:read("*a")
file:close()
local handlers, sentEvents = {}, 0
local registry = {PTO_FAILURE = {}, PTO_AUTO_DISENGAGE_CHANCE = {}}
local environment = setmetatable({
    ADS_VehiclePerformance = {EffectRegistry = registry},
    log_dbg = function() end,
    getEffectState = function(v, id) return v.testEffects[id] end,
    addFuncToActive = function(_, id, fn) handlers[id] = fn end,
    removeFuncFromActive = function(_, id) handlers[id] = nil end,
    ADS_EffectSyncEvent = {send = function() sentEvents = sentEvents + 1 end},
    ADS_Utils = {getChancePerFrameFromMeanTime = function() return 1 end}
}, {__index = _G})
for _, id in ipairs({"PTO_FAILURE", "PTO_AUTO_DISENGAGE_CHANCE"}) do
    local startIndex = assert(source:find("M.EffectRegistry." .. id .. ".handler =", 1, true))
    local endIndex = assert(source:find("\n-- ----------------------------------------------------------", startIndex, true))
    local chunk = assert(loadstring("local M = ADS_VehiclePerformance\n" .. source:sub(startIndex, endIndex - 1)))
    setfenv(chunk, environment)
    chunk()
    registry[id].handler.apply(root, {}, registry[id].handler)
end
root.testEffects = {PTO_FAILURE = {value = 1}, PTO_AUTO_DISENGAGE_CHANCE = {value = 1, extraData = {}}}
object.spec_turnOnVehicle.isTurnedOn = true
handlers.PTO_FAILURE(root, 100)
check(not object:getIsTurnedOn() and hydraulic:getIsTurnedOn(), "permanent PTO failure preserves the hydraulic branch")
handlers.PTO_AUTO_DISENGAGE_CHANCE(root, 100)
near(sentEvents, 0, "hydraulic-only activity cannot trigger a random PTO failure")
object.spec_turnOnVehicle.isTurnedOn = true
handlers.PTO_AUTO_DISENGAGE_CHANCE(root, 100)
near(sentEvents, 1, "mechanical activity sends the existing disengagement event")
AdvancedDamageSystem.getWarningMessagesEnabled = function() return false end
handlers.PTO_AUTO_DISENGAGE_CHANCE(root, 100)
check(not object:getIsTurnedOn() and hydraulic:getIsTurnedOn(), "random disengagement preserves the hydraulic branch")
for _, id in ipairs({"PTO_FAILURE", "PTO_AUTO_DISENGAGE_CHANCE"}) do
    registry[id].handler.remove(root, registry[id].handler)
    check(handlers[id] == nil, "PTO failure handler is removed normally")
end

-- A stopped engine must not keep a consumer active from stale native flags.
object.spec_turnOnVehicle.isTurnedOn = true
root.running = false
sampleImplements(root)
check(not root.spec_AdvancedDamageSystem.isPtoActive, "engine shutdown clears PTO activity")
check(not ADS_VehicleState.getIsPtoActive(root), "stale flags do not trigger automatic disengagement")

-- Follow a multi-stage drive back to the engine; a broken link is not a PTO.
root = rootVehicle(1)
local adapter = implement(root)
object = implement(root)
object:getInputPowerTakeOffs()[1].connectedVehicle = adapter
root.attachedImplements = {{object = adapter, jointDescIndex = 1}}
adapter.getAttachedImplements = function() return {{object = object, jointDescIndex = 1}} end
local function attachShaft(parent, child, degrees)
    local link = child:getInputPowerTakeOffs()[1]
    link.inputNode = {angle = math.rad(degrees)}
    link.connectedOutput = {connectedInput = link, outputNode = {angle = 0}, connectedVehicle = child}
    parent.getOutputPowerTakeOffsByJointDescIndex = function() return {link.connectedOutput} end
    return link.connectedOutput
end
local rootOutput = attachShaft(root, adapter, 5)
attachShaft(adapter, object, 50)
root.spec_AdvancedDamageSystem.externalPtoOutputs = {[rootOutput] = true}
turnOn(object, nativeTurnOn, true)
check(ADS_VehicleState.getIsPtoActive(root), "a connected adapter transmits PTO activity")
sampleImplements(root)
check(root.spec_AdvancedDamageSystem.isPtoShaftActive, "a driven adapter works the tractor shaft")
near(root.spec_AdvancedDamageSystem.ptoShaftAngleDeg, 5, "adapter's second shaft cannot consume tractor grease")
near(root.spec_AdvancedDamageSystem.maxConnectedPtoAngleDeg, 50, "the chain-wide angle is still available")
adapter:getInputPowerTakeOffs()[1].connectedOutput = nil
check(not ADS_VehicleState.getIsPtoActive(root), "an upstream disconnection breaks the mechanical drive")
check(not ADS_VehicleState.disengagePtoConsumers(root), "disconnected downstream equipment is not disabled")
adapter:getInputPowerTakeOffs()[1].connectedOutput = {}
adapter:getInputPowerTakeOffs()[1].connectedVehicle = object
check(not ADS_VehicleState.getIsPtoActive(root), "malformed connection cycles terminate safely")

root = rootVehicle(1)
root.spec_turnOnVehicle = {isTurnedOn = false}
root.spec_powerConsumer = {ptoRpm = 400, neededMaxPtoPower = 10}
root.getConsumedPtoTorque = function(self) return self.spec_turnOnVehicle.isTurnedOn and 0.1 or 0 end
turnOn(root, nativeTurnOn, true)
sampleImplements(root)
tick(root)
check(not root.spec_AdvancedDamageSystem.hasConnectedPto, "internal drive has no external shaft")
check(root.spec_AdvancedDamageSystem.isPtoActive, "self-propelled machine retains its internal drive activity")
near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 1, "internal drive still receives engagement wear")

do
    g_currentMission = {time = 10000}
    local peakRoot = rootVehicle(1)
    check(ADS_Factors.recordPtoEngagement(peakRoot, 1), "full PTO shock queued")
    tick(peakRoot)
    local resource = peakRoot.spec_AdvancedDamageSystem.components.ptoClutch.resource
    g_currentMission.time = 10250
    tick(peakRoot)
    local intensity, held = ADS_Factors.getDisplayIntensity(peakRoot, "ptoEngagementShock")
    near(intensity, 1, "PTO peak remains visible after event frame")
    check(held, "PTO peak is marked as display only")
    near(ADS_Factors.get(peakRoot, "ptoEngagementShock"), 0, "PTO simulation intensity already zero")
    near(peakRoot.spec_AdvancedDamageSystem.components.ptoClutch.resource, resource, "PTO display peak adds no wear")
    local displayEntry
    for _, entry in ipairs(ADS_Factors.getDisplayEntries(peakRoot)) do
        if entry.id == "ptoEngagementShock" then displayEntry = entry end
    end
    check(displayEntry.isEvent and displayEntry.isPeakHold, "PTO display entries expose event peak metadata")
    g_currentMission.time = 12999
    near(ADS_Factors.getDisplayIntensity(peakRoot, "ptoEngagementShock"), 1, "PTO peak lasts the full hold window")
    g_currentMission.time = 13000
    near(ADS_Factors.getDisplayIntensity(peakRoot, "ptoEngagementShock"), 0, "PTO peak expires at three seconds")
end

print(string.format("ADS_PtoEngagementShockTest: %d assertions passed", assertions))
