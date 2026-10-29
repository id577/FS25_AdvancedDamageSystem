-- Native sprayer source activation must not damage a PTO that the attached
-- tool's turn-on restriction immediately cancels. No AI exemption is needed.
-- Run: python tests/run_tests.py ADS_PtoTransportTest.lua
local checks = 0
local function near(actual, expected, label)
    checks = checks + 1
    assert(type(actual) == "number" and math.abs(actual - expected) < 0.00000001,
        label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function check(value, label)
    checks = checks + 1
    assert(value, label)
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value)
        if result == nil or result ~= result or result == math.huge or result == -math.huge then result = fallback or 0 end
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end
}
ADS_VehiclePerformance = {
    ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end, endEffectUpdateBatch = function() end,
    resolveEffectForComponent = function() return 1 end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end,
    raiseDirty = function() end, markDirty = function() end
}
ADS_Thermal = {getCoolingFanSpeed = function() return 0 end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_Components.lua")

local sampleImplements
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_VehicleState.updateVehicleStateSnapshot, index)
    if name == nil then break end
    if name == "updateImplementChainState" then sampleImplements = value; break end
end
check(sampleImplements ~= nil, "use the production attachment snapshot")
localDirectionToWorld = function(node) return math.sin(node.angle), 0, math.cos(node.angle) end
MathUtil = {
    vector3Normalize = function(x, y, z) return x, y, z end,
    vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end,
    dotProduct = function(x, y, z, a, b, c) return x*a + y*b + z*c end
}
PowerConsumer = {getTotalConsumedPtoTorque = function(object)
    local function sum(vehicle)
        local torque = vehicle.getConsumedPtoTorque ~= nil and vehicle:getConsumedPtoTorque() or 0
        for _, entry in pairs(vehicle.getAttachedImplements ~= nil and vehicle:getAttachedImplements() or {}) do
            torque = torque + sum(entry.object)
        end
        return torque
    end
    return sum(object), 1
end}
local function nativeTurnOn(object, enabled)
    if object.spec_turnOnVehicle.isTurnedOn ~= enabled then
        object.spec_turnOnVehicle.isTurnedOn = enabled
        if enabled then object.starts = object.starts + 1 end
    end
    return "native-result"
end
local function implement(root, parent, power)
    local object = {
        rootVehicle = root, starts = 0, allowed = true, power = power or 20, attachedImplements = {},
        spec_turnOnVehicle = {isTurnedOn = false, turnOffIfNotAllowed = true},
        spec_powerConsumer = {ptoRpm = 400},
        getCanBeTurnedOn = function(self) return self.allowed end,
        getIsTurnedOn = function(self) return self.spec_turnOnVehicle.isAlwaysTurnedOn or self.spec_turnOnVehicle.isTurnedOn end,
        getIsPowerTakeOffActive = function(self) return self:getIsTurnedOn() end,
        getConsumedPtoTorque = function(self) return self:getIsTurnedOn() and self.power / (400 * math.pi / 30) or 0 end,
        getAttachedImplements = function(self) return self.attachedImplements end,
        setIsTurnedOn = function(self, enabled)
            return ADS_VehicleState.setIsTurnedOn(self, nativeTurnOn, enabled)
        end
    }
    if parent ~= nil then
        local input = {connectedOutput = {}, connectedVehicle = parent, inputNode = {angle = math.rad(50)}}
        object.getInputPowerTakeOffs = function() return {input} end
        local index = #parent.attachedImplements + 1
        parent.attachedImplements[index] = {object = object, jointDescIndex = index}
        parent.outputs = parent.outputs or {}
        parent.outputs[index] = {{connectedInput = input, outputNode = {angle = 0}}}
        parent.getOutputPowerTakeOffsByJointDescIndex = function(self, jointIndex) return self.outputs[jointIndex] or {} end
    end
    return object
end
local function vehicle(mode)
    local root = {
        isServer = true, running = true, attachedImplements = {},
        motor = {maxRpm = 2000, peakMotorPower = 10,
            getLastRealMotorRpm = function() return 2000 end,
            getLastModulatedMotorRpm = function() return 2000 end},
        getMotor = function(self) return self.motor end,
        getIsMotorStarted = function(self) return self.running end,
        getIsADSExcluded = function() return false end,
        getAttachedImplements = function(self) return self.attachedImplements end,
        getIsAIActive = function() return mode == "native" end,
        getIsCpActive = function() return mode == "courseplay" end,
        raiseDirtyFlags = function() end, spec_AdvancedDamageSystem = {}
    }
    if mode == "autodrive" then root.ad = {stateModule = {isActive = function() return true end}} end
    ADS_VehicleState.initializeState(root)
    ADS_Factors.initializeState(root)
    local spec = root.spec_AdvancedDamageSystem
    spec.reliability, spec.isUnderRoof, spec.adsDirtyFlag_components = 1, true, 1
    spec.adsVehicleCapabilities = {ptoSharpAngleWearEnabled = true}
    spec.components = {
        ptoClutch = {resource = 1, stress = 0, partType = "OEM"},
        ptoDriveShaft = {resource = 1, stress = 0, partType = "OEM"}
    }
    ADS_Components.initializeSyncState(root)
    ADS_Factors.update(root, 250)
    local tank = implement(root, root)
    local sprayer = implement(root, nil)
    sprayer.allowed = false -- folded transport position
    -- No mechanical PTO on the applicator: its restriction still stops its tank.
    tank.attachedImplements = {{object = sprayer, jointDescIndex = 1}}
    return root, tank, sprayer
end
local function tick(root, dt)
    sampleImplements(root)
    ADS_Factors.update(root, dt)
    ADS_Components.update(root, dt)
end
local function noPtoWork(root, label)
    check(not ADS_VehicleState.getIsPtoActive(root), label .. ": live PTO is inactive")
    check(not root.spec_AdvancedDamageSystem.isPtoActive, label .. ": snapshot PTO is inactive")
    near(ADS_VehicleState.getPtoLoadData(root).demandPower, 0, label .. ": no PTO demand")
    for _, id in ipairs({"ptoLoad", "ptoSharpAngle", "ptoEngagementShock"}) do
        near(ADS_Factors.get(root, id), 0, label .. ": " .. id)
    end
    near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 0, label .. ": no startup event")
end

-- Recreate the two native callbacks in both sampling orders. Even a snapshot
-- taken between the game's source activation and cancellation must stay clean.
for _, mode in ipairs({"manual", "native", "courseplay", "autodrive"}) do
    for _, dt in ipairs({16, 250, 1000}) do
        local root, tank = vehicle(mode)
        local baseline = vehicle(mode)
        for index = 1, 500 do
            tank:setIsTurnedOn(true) -- Sprayer:onStartWorkAreaProcessing source request
            tick(root, dt)
            tick(baseline, dt)
            if index == 1 or index == 500 then noPtoWork(root, mode .. " while source is ON") end
            tank:setIsTurnedOn(false) -- TurnOnVehicle:onUpdateTick rejects the folded applicator
            tick(root, dt)
            tick(baseline, dt)
        end
        near(tank.starts, 500, mode .. ": native ON/OFF commands remain intact")
        for _, id in ipairs({"ptoClutch", "ptoDriveShaft"}) do
            local state = root.spec_AdvancedDamageSystem.components[id]
            near(state.resource, baseline.spec_AdvancedDamageSystem.components[id].resource, mode .. ": only baseline wear")
            near(state.totalStress, 0, mode .. ": no lifetime stress from transport toggles")
            near(state.stress, 0, mode .. ": no live stress from transport toggles")
        end
    end
end

-- Unfolding restores ordinary work immediately. Genuine rapid ON/OFF commands
-- retain their damage; neither a cooldown nor the snapshot timer swallows them.
local root, tank, sprayer = vehicle("manual")
sprayer.allowed = true
tank:setIsTurnedOn(true)
tick(root, 250)
check(ADS_VehicleState.getIsPtoActive(root), "unfolded applicator allows live PTO work")
check(root.spec_AdvancedDamageSystem.isPtoActive, "unfolded applicator allows snapshot PTO work")
check(ADS_Factors.get(root, "ptoSharpAngle") > 0, "working shaft retains its sharp-angle penalty")
check(ADS_Factors.get(root, "ptoLoad") > 0, "working source retains its load penalty")
near(root.spec_AdvancedDamageSystem.componentDebug.ptoClutch.eventStressToAdd, 0.02, "genuine startup stresses the clutch")
near(root.spec_AdvancedDamageSystem.componentDebug.ptoDriveShaft.eventStressToAdd, 0.008, "genuine startup stresses the shaft")
for _ = 1, 2 do tank:setIsTurnedOn(false); tank:setIsTurnedOn(true) end
tick(root, 250)
near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 2, "two genuine rapid restarts are counted")

root, tank, sprayer = vehicle("manual")
tank.allowed = false
sprayer.allowed = true
tank:setIsTurnedOn(true)
tick(root, 250)
noPtoWork(root, "source's own turn-on restriction")

-- A restriction matters only when native TurnOnVehicle would cancel operation.
for _, alwaysOn in ipairs({false, true}) do
    root, tank, sprayer = vehicle("manual")
    if alwaysOn then
        sprayer.spec_turnOnVehicle.isAlwaysTurnedOn = true
    else
        sprayer.spec_turnOnVehicle.turnOffIfNotAllowed = false
    end
    tank:setIsTurnedOn(true)
    tick(root, 250)
    check(ADS_VehicleState.getIsPtoActive(root), "non-cancelling attached tool preserves source work")
    near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 1, "non-cancelling tool preserves startup")
end

-- A blocked tank cannot suppress or amplify an independent working PTO branch.
root, tank = vehicle("manual")
local front = implement(root, root, 5)
tank:setIsTurnedOn(true)
front:setIsTurnedOn(true)
tick(root, 250)
check(ADS_VehicleState.getIsPtoActive(root), "independent front PTO remains active")
near(ADS_VehicleState.getPtoLoadData(root).demandPower, 5, "blocked torque remains in the aggregate denominator")
near(ADS_Factors.getEventCount(root, "ptoEngagementShock"), 1, "only the independent valid branch starts")

-- Server ownership and startup readiness are unchanged.
for _, mode in ipairs({"client", "loading", "stopped"}) do
    root, tank, sprayer = vehicle("manual")
    sprayer.allowed = true
    if mode == "client" then root.isServer = false end
    if mode == "loading" then root.spec_AdvancedDamageSystem.factorRuntime.ptoEngagementTrackingReady = false end
    if mode == "stopped" then root.running = false end
    tank:setIsTurnedOn(true)
    check(root.spec_AdvancedDamageSystem.factorRuntime.lastPtoEngagement == nil, mode .. ": no authoritative startup")
end
print(string.format("ADS_PtoTransportTest: %d checks passed", checks))
