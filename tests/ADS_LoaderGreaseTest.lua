-- Loader grease tests (scripts/core/ADS_Consumables.lua): loader work (the
-- boom moved within the last 30 s) wears the pins by the load on the boom,
-- driving and standing much less, rain washes the open pins out; moderate use
-- reaches the 50% threshold in about half the basic interval.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_LoaderGreaseTest.lua")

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
dofile("scripts/core/ADS_Consumables.lua")

local M = ADS_Consumables

local OWN_MASS = 10
local TOOL = 3 -- any loader tool joint type (not the three-point hitch)

local function chain(boomMoving, boomMass)
    local implements = {{isHead = true, mass = OWN_MASS, isCylinderedMoving = boomMoving}}
    if boomMass > 0 then
        table.insert(implements, {isHead = false, jointTypeId = TOOL, supportWheelCount = 0, mass = boomMass})
    end
    return implements
end

-- Phases: engine on, speed, boom moving, mass on the boom [t].
local PHASES = {
    parked = {motor = false, speed = 0, boom = false, load = 0.8},
    idle = {motor = true, speed = 0, boom = false, load = 0.8},
    driving = {motor = true, speed = 20, boom = false, load = 0.8},
    lightLift = {motor = true, speed = 0, boom = true, load = 1.0},
    lightCarry = {motor = true, speed = 8, boom = false, load = 1.0},
    heavyLift = {motor = true, speed = 0, boom = true, load = 3.5},
    heavyCarry = {motor = true, speed = 8, boom = false, load = 3.5}
}

local function hoursToHalf(cycle, options)
    options = options or {}
    ADS_Main.currentWeather = options.rain and WeatherType.RAIN or WeatherType.SUN
    local phase = PHASES.parked
    local spec = {
        isUnderRoof = options.roof == true,
        debugData = {lubricationPoints = {loader = {}}},
        consumables = {
            loaderLubrication = {level = 1.0, greaseShares = {LIZARD = 1}, tier = "LIZARD"}
        }
    }
    local vehicle = {
        spec_AdvancedDamageSystem = spec,
        getIsMotorStarted = function() return phase.motor end,
        getLastSpeed = function() return phase.speed end
    }
    local stepSeconds = 5
    local stepMultiplier = stepSeconds / (ADS_Config.getConsumablesWearIntervalHours() * 3600)
    local seconds = 0
    while seconds < 200 * 3600 do
        for _, part in ipairs(cycle) do
            phase = PHASES[part[1]]
            spec.implements = chain(phase.boom, phase.load)
            for _ = 1, math.floor(part[2] / stepSeconds) do
                if spec.consumables.loaderLubrication.level <= 0.5 then
                    return seconds / 3600
                end
                M.updateLoaderLubrication(vehicle, stepMultiplier)
                seconds = seconds + stepSeconds
            end
        end
    end
    return seconds / 3600
end

-- A loading cycle [s]: 10 s scoop/lift, 30 s carry, 10 s dump/lower, 10 s back.
local function loading(lift, carry)
    return {{lift, 10}, {carry, 30}, {lift, 10}, {carry, 10}}
end
local lightCycle = loading("lightLift", "lightCarry")
local heavyCycle = loading("heavyLift", "heavyCarry")

-- Moderate use in 10-minute blocks: 2 min standing, 2 min driving, 3 min
-- light loading, 3 min heavy loading.
local moderate = {{"idle", 120}, {"driving", 120}}
for _ = 1, 3 do for _, p in ipairs(lightCycle) do table.insert(moderate, p) end end
for _ = 1, 3 do for _, p in ipairs(heavyCycle) do table.insert(moderate, p) end end

local function repeated(cycle, count, prefix)
    local result = {}
    for _, p in ipairs(prefix or {}) do table.insert(result, p) end
    for _ = 1, count do for _, p in ipairs(cycle) do table.insert(result, p) end end
    return result
end

local hModerate = hoursToHalf(moderate)
local hHeavy = hoursToHalf(repeated(heavyCycle, 9, {{"idle", 60}}))
local hLight = hoursToHalf(repeated(lightCycle, 9, {{"idle", 60}}))
local hHeavyRain = hoursToHalf(repeated(heavyCycle, 9, {{"idle", 60}}), {rain = true})
local hDriving = hoursToHalf({{"driving", 600}})
local hIdle = hoursToHalf({{"idle", 600}})
local hParked = hoursToHalf({{"parked", 600}})
local hParkedRain = hoursToHalf({{"parked", 600}}, {rain = true})
local hParkedRoof = hoursToHalf({{"parked", 600}}, {roof = true, rain = true})
-- After the last boom movement the work mode holds for 30 s, then driving.
local hCarryLong = hoursToHalf({{"lightLift", 5}, {"lightCarry", 295}})
print(string.format("loader grease hours to 50%%: moderate %.2f heavy %.2f light %.2f heavy+rain %.2f driving %.2f idle %.1f parked %.1f/%.1f/%.1f long carry %.2f",
    hModerate, hHeavy, hLight, hHeavyRain, hDriving, hIdle, hParked, hParkedRain, hParkedRoof, hCarryLong))

assertNear(hModerate, 2.45, 0.15, "moderate use needs one top-up per basic interval")
assertTrue(hHeavy > 1.4 and hHeavy < 1.65, "heavy loads wear the boom pins fastest")
assertTrue(hLight > 2.1 and hLight < 2.4, "light loading is gentler")
assertTrue(hHeavyRain < hHeavy * 0.8, "rain washes the open pins out")
assertNear(hDriving, 6.25, 0.1, "driving between jobs is not loader work")
assertNear(hIdle, 12.5, 0.2, "standing with the engine running")
assertNear(hParked, 12.5, 0.2, "parked outside the grease dries")
assertNear(hParkedRain, 6.25, 0.1, "parked in the rain the open pins wash out")
assertNear(hParkedRoof, 25, 0.3, "under a roof the grease dries slower and stays dry")
assertTrue(hCarryLong > 4.0 and hCarryLong < 6.25, "the work mode holds 30 s after the boom stops, then driving")

print("ADS_LoaderGreaseTest: PASS")
