-- Air-filter rates, permanent floor, legacy migration, transfers and streams.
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

local function vehicle(tier, field, harvest)
    local result = {
        isServer = true, started = true, field = field, speed = 10, dirtyCount = 0,
        spec_AdvancedDamageSystem = {
            adsDirtyFlag_consumables = 1, dynamicMotorLoad = 0.6,
            engineTemperature = 88, isImplementLowered = field, isHarvesting = harvest
        },
        getIsMotorStarted = function(self) return self.started end,
        getLastSpeed = function(self) return self.speed end,
        getIsOnField = function(self) return self.field end,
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

-- Public update path: all quality tiers, environmental overlap and frame distribution.
for _, tier in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
    for _, case in ipairs({
        {field = false, harvest = false, multiplier = 1},
        {field = true, harvest = false, multiplier = 1.5},
        {field = false, harvest = true, multiplier = 2},
        {field = true, harvest = true, multiplier = 2}
    }) do
        local coarse = vehicle(tier, case.field, case.harvest)
        local fine = vehicle(tier, case.field, case.harvest)
        local permanentRate = 0.47 * ADS_Config.CONSUMABLES.AIR_FILTER_TIERS[tier].CLOGGING_RATE_MULTIPLIER
            * case.multiplier / 5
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

ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 2
local accelerated = vehicle()
M.updateEngineConsumables(accelerated, HOUR)
near(filter(accelerated).permanentClogging, 0.1316, "wear setting scales permanent clogging")
near(filter(accelerated).clogging, 0.2632, "wear setting scales current clogging")
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1

local saturated = vehicle()
filter(saturated).clogging, filter(saturated).permanentClogging = 1, 0.4
M.updateEngineConsumables(saturated, HOUR)
near(filter(saturated).clogging, 1, "current clogging remains capped")
near(filter(saturated).permanentClogging, 0.4658, "permanent clogging keeps growing after saturation")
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
assert(M.installPart(destination, "airFilter", part), "cleaned part can be reinstalled")
near(filter(destination).clogging, 0.3, "cleaned condition survives installation")
near(filter(destination).permanentClogging, 0.3, "cleaned part keeps its permanent floor")
near(destination.spec_AdvancedDamageSystem.engineAirSupplyLevel, 0.7, "cleaned filter restores air supply")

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

print("ADS air filter: dual rates, effective maximum, migration, transfers and streams passed")
