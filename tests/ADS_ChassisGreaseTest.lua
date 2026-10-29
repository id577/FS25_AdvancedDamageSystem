-- Chassis grease tests (scripts/core/ADS_Consumables.lua): the loss follows
-- the operating mode (parked, idling, road, field) and rain while driving;
-- moderate use reaches the 50% threshold in about half the basic interval.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ChassisGreaseTest.lua")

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

-- Each phase: share of the hour, engine on, speed [km/h], on field.
local PHASES = {
    parked = {motor = false, speed = 0, field = false},
    idle = {motor = true, speed = 0, field = false},
    road = {motor = true, speed = 30, field = false},
    field = {motor = true, speed = 8, field = true}
}

-- Hours until the grease of a point falls to 50% under a duty cycle
-- {{phase, minutes per hour}, ...}.
local function hoursToHalf(cycle, options)
    options = options or {}
    ADS_Main.currentWeather = options.rain and WeatherType.RAIN or WeatherType.SUN
    local phase = PHASES.parked
    local spec = {
        isUnderRoof = options.roof == true,
        debugData = {lubricationPoints = {chassis = {}}},
        consumables = {
            chassisLubrication = {level = 1.0, greaseShares = {LIZARD = 1}, tier = "LIZARD"}
        }
    }
    local vehicle = {
        spec_AdvancedDamageSystem = spec,
        getIsMotorStarted = function() return phase.motor end,
        getLastSpeed = function() return phase.speed end,
        getIsOnField = function() return phase.field end
    }
    local stepMs = 60 * 1000
    local minutes = 0
    while spec.consumables.chassisLubrication.level > 0.5 and minutes < 200 * 60 do
        for _, part in ipairs(cycle) do
            phase = PHASES[part[1]]
            for _ = 1, part[2] do
                if spec.consumables.chassisLubrication.level <= 0.5 then
                    return minutes / 60
                end
                M.updateChassisLubrication(vehicle, stepMs / (ADS_Config.getConsumablesWearIntervalHours() * 3600 * 1000))
                minutes = minutes + 1
            end
        end
    end
    return minutes / 60
end

-- Moderate use in 12-minute blocks: ~15% idling, 35% road, 50% field.
local moderate = {{"idle", 2}, {"road", 4}, {"field", 6}}
local hModerate = hoursToHalf(moderate)
local hRoad = hoursToHalf({{"idle", 6}, {"road", 54}})
local hField = hoursToHalf({{"idle", 6}, {"field", 54}})
local hFieldRain = hoursToHalf({{"idle", 6}, {"field", 54}}, {rain = true})
local hParked = hoursToHalf({{"parked", 60}})
local hParkedRoof = hoursToHalf({{"parked", 60}}, {roof = true})
local hParkedRain = hoursToHalf({{"parked", 60}}, {rain = true})
print(string.format("chassis grease hours to 50%%: moderate %.2f road %.2f field %.2f field+rain %.2f parked %.1f roof %.1f",
    hModerate, hRoad, hField, hFieldRain, hParked, hParkedRoof))

assertNear(hModerate, 2.5, 0.1, "moderate use needs one top-up per basic interval")
assertTrue(hRoad > 3.6 and hRoad < 4.4, "road transport is light on the kingpins")
assertTrue(hField > 1.7 and hField < 2.0, "field work is hard on the kingpins")
assertTrue(hFieldRain > 1.15 and hFieldRain < 1.4, "mud in the rain washes the grease out")
assertNear(hParked, 12.5, 0.2, "parked outside the grease dries slowly")
assertNear(hParkedRoof, 25, 0.3, "under a roof it dries slower")
assertNear(hParkedRain, hParked, 0.5, "rain does not reach the kingpins of a parked vehicle")

print("ADS_ChassisGreaseTest: PASS")
