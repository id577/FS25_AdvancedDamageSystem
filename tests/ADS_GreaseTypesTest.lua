-- Grease type tests (scripts/core/ADS_Consumables.lua): the type factors
-- per channel, mixing when grease is added, fresh grease pushing the old out
-- of a full point, migration of the old quality score and the save/stream
-- symmetry of the shares, plus the shared drying-speed setting for all points.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_GreaseTypesTest.lua")

local function assertTrue(condition, message)
    if not condition then
        error(message)
    end
end

local function assertNear(actual, expected, tolerance, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = math.clamp or function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        local result = tonumber(value)
        if result == nil or result ~= result then
            result = tonumber(fallback) or 0
        end
        if minValue ~= nil then
            result = math.max(result, minValue)
        end
        if maxValue ~= nil then
            result = math.min(result, maxValue)
        end
        return result
    end,
    getVehicleCapability = function()
        return false
    end,
    getIsElectricVehicle = function()
        return false
    end
}

WeatherType = {SUN = 1, RAIN = 2, SNOW = 3}
ADS_Main = {currentWeather = WeatherType.SUN}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/core/ADS_Consumables.lua")

local M = ADS_Consumables
local POINT = "chassisLubrication"

local function newVehicle()
    local vehicle = {isServer = true, spec_AdvancedDamageSystem = {debugData = {lubricationPoints = {chassis = {}}}}}
    M.normalizeState(vehicle)
    return vehicle
end

local function state(vehicle)
    return vehicle.spec_AdvancedDamageSystem.consumables[POINT]
end

-- Factory grease follows the recommendation of the point.
local factory = newVehicle()
assertTrue(state(factory).tier == "ORIGINAL" and state(factory).greaseShares.ORIGINAL == 1,
    "the factory fills the kingpins with heavy-duty grease")
assertTrue(factory.spec_AdvancedDamageSystem.consumables.workUnitLubrication.tier == "PREMIUM",
    "the factory fills the work unit with bearing grease")

-- Hours of field work until 50% for each type: the heavy grease is the
-- right one for kingpins, the bearing grease the wrong one.
local function fieldHours(greaseType)
    local vehicle = newVehicle()
    local point = state(vehicle)
    point.level = 1.0
    point.greaseShares = {[greaseType] = 1}
    vehicle.getIsMotorStarted = function() return true end
    vehicle.getLastSpeed = function() return 10 end
    vehicle.getIsOnField = function() return true end
    local stepMultiplier = 60 / (ADS_Config.getConsumablesWearIntervalHours() * 3600)
    local minutes = 0
    while point.level > 0.5 and minutes < 6000 do
        M.updateChassisLubrication(vehicle, stepMultiplier)
        minutes = minutes + 1
    end
    return minutes / 60
end
local universal, heavy, bearing = fieldHours("LIZARD"), fieldHours("ORIGINAL"), fieldHours("PREMIUM")
print(string.format("chassis field work hours to 50%%: universal %.2f heavy %.2f bearing %.2f", universal, heavy, bearing))
assertNear(universal, 2.5 / 1.5, 0.05, "universal grease keeps the base rate")
assertNear(heavy, 2.5 / (1.5 * 0.6), 0.05, "heavy-duty grease takes the load")
assertNear(bearing, 2.5 / (1.5 * 1.5), 0.05, "bearing grease is squeezed out of loaded pins")

-- Mixing: grease added to a half-empty point mixes by volume.
local mixed = newVehicle()
state(mixed).level = 0.5
state(mixed).greaseShares = {LIZARD = 1}
local pointGrams = M.getLubricationPointGrams(mixed, POINT)
local used = M.addGrease(mixed, {POINT}, pointGrams * 0.5, "ORIGINAL")
assertNear(used, pointGrams * 0.5, 0.01, "the empty half takes the stroke")
assertNear(state(mixed).greaseShares.LIZARD, 0.5, 0.001, "half of the old grease remains")
assertNear(state(mixed).greaseShares.ORIGINAL, 0.5, 0.001, "half is the fresh grease")

-- Purge: strokes into a full point push the old grease out until the fresh
-- type reaches the target share; then the point is full for that grease.
local purged = newVehicle()
state(purged).level = 1.0
state(purged).greaseShares = {LIZARD = 1}
assertTrue(M.canAcceptGrease(purged, {POINT}, "ORIGINAL"), "a full point takes other grease")
assertTrue(not M.canAcceptGrease(purged, {POINT}, "LIZARD"), "a full point of the same grease is full")
assertNear(M.addGrease(purged, {POINT}, 8, "LIZARD"), 0, 0.0001, "no grease goes into a full point of the same type")
local strokes, totalUsed, steps = 0, 0, {}
while M.canAcceptGrease(purged, {POINT}, "ORIGINAL") and strokes < 200 do
    local before = state(purged).greaseShares.ORIGINAL or 0
    totalUsed = totalUsed + M.addGrease(purged, {POINT}, 8, "ORIGINAL")
    strokes = strokes + 1
    table.insert(steps, state(purged).greaseShares.ORIGINAL - before)
end
for index = 2, #steps - 1 do
    assertNear(steps[index], steps[1], 0.0001, "every stroke pushes out the same part of the old grease")
end
print(string.format("purge of a %.0f g point: %d strokes, %.0f g", pointGrams, strokes, totalUsed))
assertTrue(state(purged).greaseShares.ORIGINAL == 1 and state(purged).greaseShares.LIZARD == 0, "all of the old grease is pushed out")
assertTrue(state(purged).tier == "ORIGINAL", "the badge follows the dominant grease")
assertNear(state(purged).level, 1.0, 0.0001, "pushing out keeps the point full")
assertNear(totalUsed, pointGrams * 2, 0.01, "pushing all old grease out takes two point volumes")

-- Banner shares of several points weigh by the grease they hold.
local shares = M.getGreaseShares(purged, {POINT})
assertNear(shares.ORIGINAL + shares.LIZARD + shares.PREMIUM, 1, 0.0001, "shares sum to one")

-- Migration: an old quality score splits between its neighbouring slots.
local migrated = newVehicle()
state(migrated).greaseShares = nil
state(migrated).greaseScore = 1.5
M.normalizeState(migrated)
assertNear(state(migrated).greaseShares.LIZARD, 0.5, 0.001, "score 1.5 is half universal")
assertNear(state(migrated).greaseShares.ORIGINAL, 0.5, 0.001, "and half heavy-duty")
assertTrue(state(migrated).greaseScore == nil, "the old score is dropped")

-- Stream symmetry: a client reads the shares the server wrote.
local queue, readIndex = {}, 0
local function push(value) table.insert(queue, value) return value end
local function pop() readIndex = readIndex + 1 return queue[readIndex] end
streamWriteFloat32, streamWriteUInt8, streamWriteBool = function(_, v) return push(v) end, function(_, v) return push(v) end, function(_, v) return push(v) end
streamReadFloat32, streamReadUInt8, streamReadBool = function() return pop() end, function() return pop() end, function() return pop() end
local server = newVehicle()
state(server).greaseShares = {LIZARD = 0.25, ORIGINAL = 0.15, PREMIUM = 0.6}
M.writeStream(server, 0)
local client = newVehicle()
M.readStream(client, 0)
assertTrue(readIndex == #queue, "the stream reads exactly what was written")
assertNear(state(client).greaseShares.PREMIUM, 0.6, 0.0001, "the client gets the shares")
assertTrue(state(client).tier == "PREMIUM", "and the dominant type")

-- Savegame symmetry, and a legacy savegame with the score only.
local function newXml(values)
    return {
        values = values or {},
        setValue = function(self, key, value) self.values[key] = value end,
        getValue = function(self, key, default)
            local value = self.values[key]
            if value == nil then return default end
            return value
        end
    }
end
local saved = newXml()
M.saveState(server, saved, "v")
local loaded = newVehicle()
M.loadState(loaded, saved, "v")
assertNear(state(loaded).greaseShares.LIZARD, 0.25, 0.0001, "the savegame keeps the shares")
local legacy = newXml({["v.consumables.chassisLubrication#greaseScore"] = 3})
local legacyLoaded = newVehicle()
M.loadState(legacyLoaded, legacy, "v")
assertTrue(state(legacyLoaded).tier == "PREMIUM", "a Premium score becomes bearing grease")
local oldest = newVehicle()
M.loadState(oldest, newXml(), "v")
assertTrue(state(oldest).tier == "ORIGINAL", "savegames without grease data hold the Original slot")

-- Both settings scale working grease loss and leave calendar drying unchanged.
do
    local originalCapability = AdvancedDamageSystem.getVehicleCapability
    local originalSpeed = ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED
    local originalWear = ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER
    AdvancedDamageSystem.getVehicleCapability = function() return true end
    local points = {
        workUnit = "workUnitLubrication", chassis = "chassisLubrication",
        loader = "loaderLubrication", hitch = "hitchLubrication", pto = "ptoLubrication"
    }
    local function simulate(setting, wet, inactive, steps)
        ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED = setting
        ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = setting
        ADS_Main.currentWeather = wet and WeatherType.RAIN or WeatherType.SUN
        local vehicle = newVehicle()
        vehicle.getIsMotorStarted = function() return not inactive end
        vehicle.getIsTurnedOn = function() return true end
        vehicle.getLastSpeed = function() return 10 end
        vehicle.getIsOnField = function() return true end
        vehicle.updateWorkUnitLubrication = M.updateWorkUnitLubrication
        vehicle.updateChassisLubrication = M.updateChassisLubrication
        vehicle.updateLoaderLubrication = M.updateLoaderLubrication
        vehicle.updateHitchLubrication = M.updateHitchLubrication
        local spec = vehicle.spec_AdvancedDamageSystem
        spec.isHarvesting, spec.dynamicMotorLoad = true, 0.7
        spec.implements = {{isHead = true, mass = 8, isCylinderedMoving = true}, {jointTypeId = 1, isLowered = true}}
        spec.adsVehicleCapabilities = {ptoLubricationEnabled = true}
        spec.isPtoShaftActive = true
        M.finalizeLoadedState(vehicle)
        for _, key in pairs(points) do
            spec.consumables[key].level = 0.9
            spec.consumables[key].greaseShares = {LIZARD = 0.5, ORIGINAL = 0.5}
        end
        local options = inactive and {inactive = true, parkedMonths = 0.2 / steps,
            isUnderRoof = not wet, weather = ADS_Main.currentWeather} or nil
        for _ = 1, steps do M.updateLubricationPoints(vehicle, 60000 / steps, options) end
        return spec
    end
    for _, inactive in ipairs({false, true}) do
        for _, wet in ipairs({false, true}) do
            local baseline = simulate(1, wet, inactive, 1)
            for _, setting in ipairs({0.1, 1, 2, 3}) do
                local coarse = simulate(setting, wet, inactive, 1)
                local fine = simulate(setting, wet, inactive, 60)
                for debugKey, key in pairs(points) do
                    local baseLoss = 0.9 - baseline.consumables[key].level
                    assertTrue(baseLoss > 0, key .. " has a nonzero reference loss")
                    local lossScale = inactive and 1 or setting * setting
                    assertNear(0.9 - coarse.consumables[key].level, baseLoss * lossScale, 0.000001,
                        key .. " scales with both settings only while running")
                    assertNear(fine.consumables[key].level, coarse.consumables[key].level, 0.000001,
                        key .. " preserves time-step consistency")
                    local rateKey = inactive and "levelToReducePerGameMonth" or "levelToReducePerInterval"
                    assertNear(coarse.debugData.lubricationPoints[debugKey][rateKey],
                        baseline.debugData.lubricationPoints[debugKey][rateKey] * (inactive and 1 or setting),
                        0.000001, key .. " debug rate includes drying speed")
                    assertNear(coarse.consumables[key].greaseShares.ORIGINAL, 0.5, 0.000001,
                        key .. " keeps the grease mixture")
                end
            end
        end
    end
    AdvancedDamageSystem.getVehicleCapability = originalCapability
    ADS_Config.CONSUMABLES.LUBRICATION_DRYING_SPEED = originalSpeed
    ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = originalWear
end

print("ADS_GreaseTypesTest: PASS")
