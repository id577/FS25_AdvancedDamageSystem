-- Air-filter and external-clogging rates, permanent floor, migration and streams.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_AirFilterTest.lua")

local function near(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 0.000001,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    getVehicleCapability = function() return false end,
    getIsElectricVehicle = function(vehicle) return vehicle.electric == true end
}
ADS_Components = {
    hasComponentSystem = function() return true end,
    getComponentSystemResource = function() return 1 end
}
ADS_VehicleProfile = {getConsumableGrade = function() return "M" end}
g_currentMission = {environment = {currentDayInPeriod = 1, currentPeriod = 1, currentYear = 1}}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables
local HOUR = 3600000

local function vehicle(tier, sources, options)
    options = options or {}
    local rpmRatio = options.rpmRatio ~= nil and options.rpmRatio or 1.0
    local load = options.load ~= nil and options.load or 1.0
    local speed = options.speed ~= nil and options.speed or 10
    local result = {
        isServer = true, started = true, speed = speed, dirtyCount = 0,
        spec_AdvancedDamageSystem = {
            adsDirtyFlag_consumables = 1, dynamicMotorLoad = load,
            engineTemperature = 88,
            cloggingSources = sources or {dust = 1.0, debris = 0.0, mud = 0.0}
        },
        getIsMotorStarted = function(self) return self.started end,
        getLastSpeed = function(self) return self.speed end,
        getMotor = function()
            return {
                getMaxRpm = function() return 2000 end,
                getLastModulatedMotorRpm = function() return 2000 * rpmRatio end
            }
        end,
        getOperatingTime = function() return 0 end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end
    }
    M.initializeState(result)
    result.spec_AdvancedDamageSystem.consumables.airFilter.tier = tier or "ORIGINAL"
    return result
end

local function filter(vehicle)
    return vehicle.spec_AdvancedDamageSystem.consumables.airFilter
end

-- Public update path: all quality tiers, weighted sources, engine airflow and frame distribution.
for _, tier in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
    for _, case in ipairs({
        {sources = {dust = 1.0, debris = 0.0, mud = 0.0}, rpmRatio = 1.0, load = 1.0},
        {sources = {dust = 1.5, debris = 2.0, mud = 0.8}, rpmRatio = 0.8, load = 0.6},
        {sources = {dust = 0.0, debris = 1.5, mud = 1.0}, rpmRatio = 0.5, load = 0.0}
    }) do
        local coarse = vehicle(tier, case.sources, {rpmRatio = case.rpmRatio, load = case.load})
        local fine = vehicle(tier, case.sources, {rpmRatio = case.rpmRatio, load = case.load})
        local rawSource = case.sources.dust * 0.90 + case.sources.debris * 0.10 + case.sources.mud * 0.00
        local expectedSource = rawSource > 0 and (rawSource ^ ADS_Config.CONSUMABLES.CLOGGING_COMPONENTS.SOURCE_EXPONENT) or 0
        local expectedInternal = case.rpmRatio * (0.4 + 0.6 * case.load)
        local permanentRate = ADS_Config.CONSUMABLES.AIR_FILTER_CLOGGING_RATE
            * ADS_Config.CONSUMABLES.AIR_FILTER_TIERS[tier].CLOGGING_RATE_MULTIPLIER
            * expectedSource * expectedInternal / 5
        M.updateEngineConsumables(coarse, HOUR)
        for _ = 1, 60 do M.updateEngineConsumables(fine, HOUR / 60) end
        near(filter(coarse).permanentClogging, permanentRate, tier .. " permanent rate")
        near(filter(coarse).clogging, permanentRate * 2, tier .. " removable rate")
        near(filter(fine).permanentClogging, filter(coarse).permanentClogging, "permanent time-step consistency")
        near(filter(fine).clogging, filter(coarse).clogging, "current time-step consistency")
        near(coarse.spec_AdvancedDamageSystem.engineAirSupplyLevel, 1 - filter(coarse).clogging,
            "effects use effective clogging")
    end
end

-- External-clogging setting, weighted sources, internal airflow and no dirtLevel cap.
do
    local originalCapability = AdvancedDamageSystem.getVehicleCapability
    local originalThermal = ADS_Thermal
    local originalSpeed = ADS_Config.CONSUMABLES.CLOGGING_SPEED
    AdvancedDamageSystem.getVehicleCapability = function(_, key) return key == "requiresBlowOut" end
    ADS_Thermal = {getCoolingFanSpeed = function(v) return v.fanSpeed or 0.6 end}

    local exp = ADS_Config.CONSUMABLES.CLOGGING_COMPONENTS.SOURCE_EXPONENT
    local sources = {dust = 1.0, debris = 2.0, mud = 0.5}
    local radSrc = (1.0 * 0.25 + 2.0 * 0.50 + 0.5 * 0.25) ^ exp
    local intakeSrc = (1.0 * 0.35 + 2.0 * 0.60 + 0.5 * 0.05) ^ exp
    local filterSrc = (1.0 * 0.90 + 2.0 * 0.10 + 0.5 * 0.00) ^ exp
    local rpmRatio, load, speed, fanSpeed = 0.8, 0.5, 20, 0.6
    local engFlow = rpmRatio * (0.4 + 0.6 * load)
    local ramAir = speed / ADS_Config.THERMAL.FAN.RAM_AIR_FULL_SPEED
    local radInt = math.min(math.sqrt(fanSpeed * fanSpeed + ramAir * ramAir), 1)
    local intakeInt = math.min(0.8 * engFlow + 0.2 * ramAir, 1)

    for _, setting in ipairs({0.1, 1, 2, 3}) do
        ADS_Config.CONSUMABLES.CLOGGING_SPEED = setting
        local coarse = vehicle("ORIGINAL", sources, {rpmRatio = rpmRatio, load = load, speed = speed})
        local fine = vehicle("ORIGINAL", sources, {rpmRatio = rpmRatio, load = load, speed = speed})
        coarse.fanSpeed, fine.fanSpeed = fanSpeed, fanSpeed
        -- Even with zero vehicle body dirt, clogging is no longer capped by dirtLevel.
        coarse.getDirtAmount = function() return 0 end
        fine.getDirtAmount = function() return 0 end

        M.updateEngineConsumables(coarse, HOUR / 60)
        M.updateRadiatorClogging(coarse, HOUR / 60)
        for _ = 1, 60 do
            M.updateEngineConsumables(fine, HOUR / 3600)
            M.updateRadiatorClogging(fine, HOUR / 3600)
        end
        local spec = coarse.spec_AdvancedDamageSystem
        local radRate = ADS_Config.CONSUMABLES.RADIATOR_CLOGGING_RATE
        local intakeRate = ADS_Config.CONSUMABLES.AIR_INTAKE_CLOGGING_RATE
        local filterRate = ADS_Config.CONSUMABLES.AIR_FILTER_CLOGGING_RATE
        near(spec.airIntakeClogging, intakeRate * intakeSrc * intakeInt * setting / (5 * 60),
            "setting scales external air-intake clogging without dirt cap")
        near(spec.radiatorClogging, radRate * radSrc * radInt * setting / (5 * 60),
            "setting scales radiator clogging without dirt cap")
        near(fine.spec_AdvancedDamageSystem.airIntakeClogging, spec.airIntakeClogging,
            "intake setting preserves time-step consistency")
        near(fine.spec_AdvancedDamageSystem.radiatorClogging, spec.radiatorClogging,
            "radiator setting preserves time-step consistency")
        near(filter(coarse).clogging, filterRate * 0.70 * filterSrc * engFlow * 2 / (5 * 60),
            "external-clogging setting does not change internal filter wear")
        near(spec.debugData.radiator.ratePerHour, radRate * radSrc * radInt * setting / 5,
            "radiator debug rate per hour")
        near(spec.debugData.airIntake.ratePerHour, intakeRate * intakeSrc * intakeInt * setting / 5,
            "air intake debug rate per hour")
        near(spec.debugData.airFilter.ratePerHour, filterRate * 0.70 * filterSrc * engFlow * 2 / 5,
            "air filter debug rate per hour")
    end

    -- Sublinear oil-interval scaling for radiator & air intake (p = 0.4), linear for air filter.
    ADS_Config.CONSUMABLES.CLOGGING_SPEED = 1
    ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 0.01 -- 500 h oil interval (100x slower)
    local slow = vehicle("ORIGINAL", sources, {rpmRatio = rpmRatio, load = load, speed = speed})
    slow.fanSpeed = fanSpeed
    M.updateEngineConsumables(slow, HOUR)
    M.updateRadiatorClogging(slow, HOUR)
    local extInterval = 5 * (100 ^ ADS_Config.CONSUMABLES.CLOGGING_COMPONENTS.EXTERNAL_INTERVAL_EXPONENT)
    near(slow.spec_AdvancedDamageSystem.radiatorClogging,
        ADS_Config.CONSUMABLES.RADIATOR_CLOGGING_RATE * radSrc * radInt / extInterval,
        "radiator slows sublinearly (p=0.4) at 500h oil interval")
    near(slow.spec_AdvancedDamageSystem.airIntakeClogging,
        ADS_Config.CONSUMABLES.AIR_INTAKE_CLOGGING_RATE * intakeSrc * intakeInt / extInterval,
        "air intake slows sublinearly (p=0.4) at 500h oil interval")
    near(filter(slow).permanentClogging,
        ADS_Config.CONSUMABLES.AIR_FILTER_CLOGGING_RATE * 0.70 * filterSrc * engFlow / 500,
        "air filter scales linearly with 500h oil interval")
    ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1

    -- Compare the coordinated step with independent radiator and engine calls.
    -- A second speed query can see new conditions before the engine runs.
    local originalCVT = AdvancedDamageSystem.hasCVTTransmission
    AdvancedDamageSystem.hasCVTTransmission = function() return false end
    local function tractor()
        local v = setmetatable(vehicle("ORIGINAL", sources), {__index = M})
        v.spec_AdvancedDamageSystem.consumables.motorOil.level = 1
        function v:getIsOperating() return true end
        function v:getLastSpeed()
            self.reads = self.reads + 1
            if self.reads == 2 and self.changed then
                self.spec_AdvancedDamageSystem.cloggingSources = {dust = 0.2, debris = 0.3, mud = 0.4}
                return 45
            end
            return 10
        end
        return v
    end
    local combined, independent = tractor(), tractor()
    local actual, expected = combined.spec_AdvancedDamageSystem, independent.spec_AdvancedDamageSystem
    for i, multiplier in ipairs({1, 0.01, 3}) do
        ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = multiplier
        combined.reads, independent.reads = 0, 0
        combined.changed, independent.changed = i == 2, i == 2
        actual.debugData = nil
        local calls = {ensureDebugData = 0, getCloggingSourceValues = 0, getExternalCloggingIntervalHours = 0,
            getConsumablesWearIntervalHours = 0}
        debug.sethook(function()
            local name = debug.getinfo(2, "n").name
            if calls[name] then calls[name] = calls[name] + 1 end
        end, "c")
        local ok, err = pcall(M.updateConsumableSystems, combined, 375)
        debug.sethook()
        assert(ok, err)
        assert(calls.ensureDebugData == 1 and calls.getConsumablesWearIntervalHours == 1)
        assert(calls.getExternalCloggingIntervalHours == 1)
        assert(calls.getCloggingSourceValues == (combined.changed and 2 or 1))
        independent:updateRadiatorClogging(375)
        independent:updateEngineConsumables(375)
        assert(combined.reads == 2 and actual.radiatorClogging == expected.radiatorClogging)
        assert(actual.airIntakeClogging == expected.airIntakeClogging)
        assert(filter(combined).clogging == filter(independent).clogging)
        assert(filter(combined).permanentClogging == filter(independent).permanentClogging)
        assert(actual.consumables.motorOil.quality == expected.consumables.motorOil.quality)
    end
    ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1
    AdvancedDamageSystem.hasCVTTransmission = originalCVT
    AdvancedDamageSystem.getVehicleCapability = originalCapability
    ADS_Thermal = originalThermal
    ADS_Config.CONSUMABLES.CLOGGING_SPEED = originalSpeed
end

local stopped = vehicle()
stopped.started = false
M.updateEngineConsumables(stopped, HOUR)
near(filter(stopped).clogging, 0, "stopped engine does not clog")
near(filter(stopped).permanentClogging, 0, "stopped engine does not age filter")
local electric = vehicle()
electric.electric = true
M.updateEngineConsumables(electric, HOUR)
near(filter(electric).clogging, 0, "electric vehicle skips air-filter simulation")
local removed = vehicle()
filter(removed).installed = false
M.updateEngineConsumables(removed, HOUR)
near(filter(removed).clogging, 0, "removed filter does not clog")
near(filter(removed).permanentClogging, 0, "removed filter does not age")

local defaultFilterSrc = 0.90 ^ ADS_Config.CONSUMABLES.CLOGGING_COMPONENTS.SOURCE_EXPONENT
local defaultFilterRate = ADS_Config.CONSUMABLES.AIR_FILTER_CLOGGING_RATE
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 2
local accelerated = vehicle()
M.updateEngineConsumables(accelerated, HOUR)
near(filter(accelerated).permanentClogging, defaultFilterRate * 0.70 * defaultFilterSrc * 2 / 5,
    "wear setting scales permanent clogging")
near(filter(accelerated).clogging, defaultFilterRate * 0.70 * defaultFilterSrc * 2 * 2 / 5,
    "wear setting scales current clogging")
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1

local saturated = vehicle()
filter(saturated).clogging, filter(saturated).permanentClogging = 1, 0.4
M.updateEngineConsumables(saturated, HOUR)
near(filter(saturated).clogging, 1, "current clogging remains capped")
near(filter(saturated).permanentClogging, 0.4 + defaultFilterRate * 0.70 * defaultFilterSrc / 5,
    "permanent clogging keeps growing after saturation")
M.initializeSyncState(saturated)
filter(saturated).permanentClogging = 0.5
assert(M.markDirty(saturated), "permanent-only change must synchronize")

local floored = vehicle()
filter(floored).clogging, filter(floored).permanentClogging = 0.1, 0.4
M.updateEngineConsumables(floored, 0)
near(filter(floored).clogging, 0.4, "effective clogging is the maximum of both scales")
near(floored.spec_AdvancedDamageSystem.engineAirSupplyLevel, 0.6, "permanent floor affects air supply")
M.cleanRadiatorAndAirIntake(floored, HOUR)
near(filter(floored).clogging, 0.4, "existing blower does not clean the filter")
near(filter(floored).permanentClogging, 0.4, "existing blower does not remove permanent clogging")

-- Both scales follow the physical part, while a replacement resets both.
local source = vehicle()
source.started = false
filter(source).clogging, filter(source).permanentClogging = 0.7, 0.3
local part = M.removePartToState(source, "airFilter")
near(part.clogging, 0.7, "removed part retains current clogging")
near(part.permanentClogging, 0.3, "removed part retains permanent clogging")
local destination = vehicle()
destination.started = false
assert(M.installPart(destination, "airFilter", part), "used part installs")
near(filter(destination).clogging, 0.7, "installation retains current clogging")
near(filter(destination).permanentClogging, 0.3, "installation retains permanent clogging")
assert(M.replaceConsumable(destination, "airFilter", "PREMIUM"), "replacement succeeds")
near(filter(destination).clogging, 0, "replacement resets current clogging")
near(filter(destination).permanentClogging, 0, "replacement resets permanent clogging")
near(destination.spec_AdvancedDamageSystem.engineAirSupplyLevel, 1, "replacement restores air supply immediately")

-- Effective clogging decides whether installation starts a new service interval.
local filterInstallCases = {
    {clogging = 0, permanentClogging = 0, resets = true},
    {clogging = 0.0099, permanentClogging = 0, resets = true},
    {clogging = 0.01, permanentClogging = 0, resets = false},
    {clogging = 0.4, resets = false}, -- Legacy parts have no permanent field.
    {clogging = 0, permanentClogging = 0.01, resets = false}
}
for _, case in ipairs(filterInstallCases) do
    local target = vehicle()
    target.started = false
    target.spec_AdvancedDamageSystem.realOperatingTime = 100 * HOUR
    local state = filter(target)
    local previousDate = {day = 2, month = 3, year = 1}
    state.lastReplacementOperatingHours = 40
    state.lastReplacementDate = previousDate
    assert(M.installPart(target, "airFilter", {
        grade = "M", quality = "PREMIUM", clogging = case.clogging,
        permanentClogging = case.permanentClogging
    }), "filter installs at the new/used boundary")
    near(state.lastReplacementOperatingHours, case.resets and 100 or 40,
        "replacement hours follow effective clogging")
    if case.resets then
        assert(state.lastReplacementDate.day == 1 and state.lastReplacementDate.month == 1
            and state.lastReplacementDate.year == 1, "new filter records current date")
    else
        assert(state.lastReplacementDate == previousDate, "used filter keeps replacement date")
    end
    assert(state.tier == "PREMIUM" and state.installed, "installation applies tier and presence")
    assert(target.dirtyCount > 0, "installation synchronizes the final state")
end
assert(filter(source).lastReplacementOperatingHours == nil, "removal keeps missing replacement hours")
local unknownHistory = vehicle()
unknownHistory.started = false
assert(M.installPart(unknownHistory, "airFilter", part), "used filter with unknown history installs")
assert(filter(unknownHistory).lastReplacementOperatingHours == nil
    and filter(unknownHistory).lastReplacementDate == nil, "used filter does not invent replacement history")

local values = {}
local xml = {
    setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key, fallback)
        if values[key] == nil then return fallback end
        return values[key]
    end
}
M.saveState(source, xml, "vehicle")
local restored = vehicle()
M.loadState(restored, xml, "vehicle")
near(filter(restored).clogging, 0.7, "save/load keeps current clogging")
near(filter(restored).permanentClogging, 0.3, "save/load keeps permanent clogging")
values["vehicle.consumables.airFilter#permanentClogging"] = nil
local legacy = vehicle()
M.loadState(legacy, xml, "vehicle")
near(filter(legacy).clogging, 0.7, "legacy migration preserves condition")
near(filter(legacy).permanentClogging, 0.7, "legacy migration adopts old clogging as permanent")

local tokens, cursor = {}, 1
for _, kind in ipairs({"Float32", "UInt8", "Bool"}) do
    local tokenKind = kind
    _G["streamWrite" .. kind] = function(_, value)
        assert(value ~= nil, "stream value must have a default")
        tokens[#tokens + 1] = {kind = tokenKind, value = value}
        return value
    end
    _G["streamRead" .. kind] = function()
        local token = tokens[cursor]
        assert(token.kind == tokenKind, "stream order/types must match")
        cursor = cursor + 1
        return token.value
    end
end
M.writeStream(source, 1)
local client = vehicle()
client.isServer = false
M.readStream(client, 1)
assert(cursor == #tokens + 1, "initial stream consumed exactly")
near(filter(client).clogging, 0.7, "initial stream keeps current clogging")
near(filter(client).permanentClogging, 0.3, "initial stream keeps permanent clogging")
tokens, cursor = {}, 1
bitAND = function(a, b) return a == b and a or 0 end
filter(source).permanentClogging = 0.5
M.writeUpdateStream(source, 1, 1)
M.readUpdateStream(client, 1)
assert(cursor == #tokens + 1, "update stream consumed exactly")
near(filter(client).permanentClogging, 0.5, "update stream carries permanent-only changes")

-- Clean the actual loose part, then reinstall it through the normal core API.
g_currentModName = "ADS"
ADS_Canisters = {isParked = function() return false end}
ADS_ServiceMaterial = {setCost = function() error("cleaning must preserve purchase cost") end}
dofile("scripts/items/ADS_ConsumablePack.lua")
local partFunctions = {}
SpecializationUtil = {registerFunction = function(_, name, fn) partFunctions[name] = fn end}
ADS_ConsumablePack.registerFunctions({})
assert(type(partFunctions.getAirFilterCleaningState) == "function", "filter getter is registered on the item")
assert(type(partFunctions.cleanAirFilterServer) == "function", "filter cleaning is registered on the item")
local loose = {
    isServer = true,
    raiseDirtyFlags = function() end,
    ["spec_ADS.adsConsumablePack"] = {
        targetId = "airFilter", isPallet = false, remainingCount = 1, dirtyFlag = 1, state = part
    }
}
setmetatable(loose, {__index = partFunctions})
assert(loose:getAirFilterCleaningState() == part, "registered item method finds its own state")
assert(loose:cleanAirFilterServer(2000), "loose part can be cleaned through its registered method")
near(part.clogging, 0.6, "two seconds remove ten percentage points")
near(part.permanentClogging, 0.3, "cleaning preserves permanent contamination")
assert(ADS_ConsumablePack.cleanAirFilterServer(loose, 20000), "continued cleaning reaches the floor")
near(part.clogging, 0.3, "cleaning stops at permanent contamination")
destination.spec_AdvancedDamageSystem.realOperatingTime = 100 * HOUR
filter(destination).lastReplacementOperatingHours = 40
local replacementDate = {day = 2, month = 3, year = 1}
filter(destination).lastReplacementDate = replacementDate
assert(M.installPart(destination, "airFilter", part), "cleaned part can be reinstalled")
near(filter(destination).lastReplacementOperatingHours, 40, "cleaned filter keeps replacement hours")
assert(filter(destination).lastReplacementDate == replacementDate, "cleaned filter keeps replacement date")
near(filter(destination).clogging, 0.3, "cleaned condition survives installation")
near(filter(destination).permanentClogging, 0.3, "cleaned part keeps its permanent floor")
near(destination.spec_AdvancedDamageSystem.engineAirSupplyLevel, 0.7, "cleaned filter restores air supply")

values = {}
M.saveState(destination, xml, "vehicle")
local cleanedRestored = vehicle()
M.loadState(cleanedRestored, xml, "vehicle")
near(filter(cleanedRestored).lastReplacementOperatingHours, 40, "cleaned filter history survives save/load")
tokens, cursor = {}, 1
M.writeUpdateStream(destination, 1, 1)
M.readUpdateStream(client, 1)
assert(cursor == #tokens + 1, "cleaned filter update stream consumed exactly")
near(filter(client).lastReplacementOperatingHours, 40, "cleaned filter history synchronizes")

-- Native pallet-based items inherit Vehicle.getDistanceToNode's infinite
-- interaction distance even when their physical position is next to the player.
g_currentModDirectory = ""
dofile("scripts/items/ADS_HandTools.lua")
local partDistance = 1
function entityExists(node) return node == 1 or node == 2 end
function getWorldTranslation(node) return node == 2 and partDistance or 0, 0, 0 end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}
loose.rootNode = 2
loose.getDistanceToNode = function() return math.huge end
local player = {rootNode = 1}
local blowerSpec = {toolKind = "airBlower"}
local blower = {
    isServer = true,
    getCarryingPlayer = function() return player end,
    ["spec_ADS.adsHandTools"] = blowerSpec
}
assert(adsHandTools.setAirBlowerTargetServer(blower, loose), "nearby pallet filter is reachable by physical position")
assert(blowerSpec.serverTargetVehicle == loose, "physical filter remains the accepted target")
partDistance = 10
assert(not adsHandTools.setAirBlowerTargetServer(blower, loose), "distant filter is still rejected")
assert(blowerSpec.serverTargetVehicle == nil, "invalid distant target is cleared")

-- Both manual and workshop receipts must use the same new/used boundary.
AdvancedDamageSystem.STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
    REPAIR = "repair", BROKEN = "broken"}
AdvancedDamageSystem.sanitizeNumber = function(value, fallback, minimum, maximum)
    value = tonumber(value) or fallback or 0
    if minimum ~= nil then value = math.max(value, minimum) end
    if maximum ~= nil then value = math.min(value, maximum) end
    return value
end
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
local maintenance = ADS_Maintenance
local types = maintenance.PROCEDURE_TYPES
local sentEntries = 0
ADS_LogEntrySyncEvent = {
    updateOnClients = function() sentEntries = sentEntries + 1 end,
    sendToClients = function() sentEntries = sentEntries + 1 end
}
ADS_Workshop.canProgressWorkOrder = function() return true end
ADS_Components.createComponentSnapshot = function() return {} end
ADS_VehiclePerformance = {createEffectSnapshot = function() return {} end}
-- Installation is checked above; exercise order completion with its final state.
maintenance.getProcedureTypeHandler(types.REPLACE_CONSUMABLE).apply = function() return true end
for _, case in ipairs(filterInstallCases) do
    local target = vehicle()
    target.started = false
    local spec = target.spec_AdvancedDamageSystem
    spec.currentState = AdvancedDamageSystem.STATUS.READY
    spec.maintenanceLog = {}
    target.getOwnerFarmId = function() return 1 end
    target.getConditionLevel = function() return 1 end
    target.getActiveBreakdowns = function() return {} end
    target.updateConditionLevel = function() end
    target.reconcileEffectLifecycle = function() end
    assert(M.installPart(target, "airFilter", {
        grade = "M", quality = "PREMIUM", clogging = case.clogging,
        permanentClogging = case.permanentClogging
    }), "receipt test installs filter")
    local sentBefore = sentEntries
    local entry = maintenance.recordManualService(target, types.REPLACE_CONSUMABLE, "airFilter", "PREMIUM", 25)
    local expectedCount = case.resets and 1 or 0
    assert(#spec.maintenanceLog == expectedCount, "only a new filter creates a manual receipt")
    assert((entry ~= nil) == case.resets, "used filter returns no manual receipt")
    assert(sentEntries - sentBefore == expectedCount, "used filter sends no manual log event")
    spec.maintenanceLog, spec.lastLogEntry = {}, nil
    spec.workOrder = {
        id = 1, status = maintenance.WORK_ORDER_STATUS.RUNNING,
        workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
        procedures = {
            {type = types.REPLACE_CONSUMABLE, targetId = "airFilter", consumableQuality = "PREMIUM",
                duration = 1, remainingTime = 1, stockPartState = case},
            {type = types.REPAIR_COMPONENT, targetId = "radiator", duration = 100000, remainingTime = 100000}
        },
        completedProcedures = {}
    }
    sentBefore = sentEntries
    maintenance.processWorkOrder(target, 1, {ignoreSchedule = true})
    assert(#spec.workOrder.completedProcedures == 1, "used filter still completes the workshop procedure")
    assert(#spec.maintenanceLog == expectedCount, "only a new filter creates a workshop receipt")
    assert(sentEntries - sentBefore == expectedCount, "used filter sends no workshop log event")
end

print("ADS air filter: rates, migration, transfers, streams and replacement receipts passed")
