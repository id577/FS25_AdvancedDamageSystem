-- Hitch grease tests (scripts/core/ADS_Consumables.lua): the loss follows the
-- work of the three-point hitch (empty, raised or lowered implement), a
-- running PTO shaft and rain; moderate use reaches the 50% threshold in about
-- half the basic interval.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_HitchGreaseTest.lua")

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

local MOUNTED = 1
local TRAILER = 2

-- Phases: engine on, speed [km/h], implements on the vehicle, PTO driving.
local PHASES = {
    parked = {motor = false, speed = 0, implements = {}, pto = false},
    idle = {motor = true, speed = 0, implements = {}, pto = false},
    trailer = {motor = true, speed = 30, implements = {{jointTypeId = TRAILER, isLowered = false}}, pto = false},
    raised = {motor = true, speed = 20, implements = {{jointTypeId = MOUNTED, isLowered = false}}, pto = false},
    plough = {motor = true, speed = 8, implements = {{jointTypeId = MOUNTED, isLowered = true}}, pto = false},
    mower = {motor = true, speed = 10, implements = {{jointTypeId = MOUNTED, isLowered = true}}, pto = true},
    baler = {motor = true, speed = 10, implements = {{jointTypeId = TRAILER, isLowered = true}}, pto = true},
    trailedCultivator = {motor = true, speed = 10, implements = {{jointTypeId = TRAILER, isLowered = true}}, pto = false},
    lifting = {motor = true, speed = 5, implements = {{jointTypeId = MOUNTED, isLowered = false, isMoving = true}}, pto = false},
    trailerHitchMoving = {motor = true, speed = 5, implements = {{jointTypeId = TRAILER, isLowered = false, isMoving = true}}, pto = false}
}

local function hoursToHalf(cycle, options)
    options = options or {}
    ADS_Main.currentWeather = options.rain and WeatherType.RAIN or WeatherType.SUN
    local phase = PHASES.parked
    local spec = {
        isUnderRoof = options.roof == true,
        debugData = {lubricationPoints = {hitch = {}}},
        consumables = {
            hitchLubrication = {level = 1.0, greaseShares = {LIZARD = 1}, tier = "LIZARD"}
        }
    }
    local vehicle = {
        spec_AdvancedDamageSystem = spec,
        getIsMotorStarted = function() return phase.motor end,
        getLastSpeed = function() return phase.speed end
    }
    local stepMultiplier = 60 * 1000 / (ADS_Config.getConsumablesWearIntervalHours() * 3600 * 1000)
    local minutes = 0
    while minutes < 200 * 60 do
        for _, part in ipairs(cycle) do
            phase = PHASES[part[1]]
            spec.implements = phase.implements
            spec.isPtoActive = phase.pto
            spec.hasConnectedPto = phase.pto
            for _ = 1, part[2] do
                if spec.consumables.hitchLubrication.level <= 0.5 then
                    return minutes / 60
                end
                M.updateHitchLubrication(vehicle, stepMultiplier)
                minutes = minutes + 1
            end
        end
    end
    return minutes / 60
end

-- Moderate use in 20-minute blocks: 20% standing or trailer, 15% raised
-- implement, 35% work without PTO, 30% work with PTO.
local hModerate = hoursToHalf({{"idle", 2}, {"trailer", 2}, {"raised", 3}, {"plough", 7}, {"mower", 6}})
-- Field work with a headland turn every 90 s: 6 s raising and lowering.
local function withHeadlands(work)
    local cycle = {}
    for _ = 1, 4 do
        table.insert(cycle, {work, 14})
        table.insert(cycle, {"lifting", 1})
    end
    return cycle
end
local hLifting = hoursToHalf({{"lifting", 60}})
local hPloughHeadlands = hoursToHalf(withHeadlands("plough"))
local hTrailerHitchMoving = hoursToHalf({{"trailerHitchMoving", 60}})
local hPlough = hoursToHalf({{"idle", 6}, {"plough", 54}})
local hMower = hoursToHalf({{"idle", 6}, {"mower", 54}})
local hMowerRain = hoursToHalf({{"idle", 6}, {"mower", 54}}, {rain = true})
local hRaised = hoursToHalf({{"idle", 6}, {"raised", 54}})
local hTrailer = hoursToHalf({{"trailer", 60}})
local hBaler = hoursToHalf({{"baler", 60}})
local hTrailedCultivator = hoursToHalf({{"trailedCultivator", 60}})
local hParked = hoursToHalf({{"parked", 60}})
local hParkedRain = hoursToHalf({{"parked", 60}}, {rain = true})
local hParkedRoof = hoursToHalf({{"parked", 60}}, {roof = true, rain = true})
print(string.format("hitch grease hours to 50%%: moderate %.2f plough %.2f mower %.2f mower+rain %.2f raised %.2f trailer %.1f baler %.2f parked %.1f/%.1f/%.1f",
    hModerate, hPlough, hMower, hMowerRain, hRaised, hTrailer, hBaler, hParked, hParkedRain, hParkedRoof))

assertNear(hModerate, 2.5, 0.1, "moderate use needs one top-up per basic interval")
assertTrue(hPlough > 2.6 and hPlough < 2.85, "ploughing loads the links")
assertTrue(hMower > 1.5 and hMower < 1.7, "a PTO implement also works the shaft joints")
assertTrue(hMowerRain > 1.15 and hMowerRain < 1.35, "rain washes the open joints out")
assertTrue(hRaised > 3.7 and hRaised < 4.0, "transport with a raised implement is lighter")
assertNear(hTrailer, 12.5, 0.2, "a trailer does not load the three-point hitch")
assertNear(hTrailedCultivator, 12.5, 0.2, "a trailed implement pulls through the drawbar")
assertNear(hBaler, 2.5 / 0.9, 0.1, "a trailed baler only works the PTO shaft")
assertNear(hParked, 12.5, 0.2, "parked outside the grease dries")
assertNear(hParkedRain, 6.25, 0.1, "parked in the rain the open joints wash out")
assertNear(hParkedRoof, 25, 0.3, "under a roof the grease dries slower and stays dry")

print(string.format("hitch grease: lifting non-stop %.2f h, plough with headlands %.2f h", hLifting, hPloughHeadlands))
assertNear(hLifting, 2.5 / 3.0, 0.05, "raising and lowering is the hardest work for the hitch")
assertTrue(hPloughHeadlands < 2.5 and hPloughHeadlands > 2.0, "headland turns add to the field work")
assertNear(hTrailerHitchMoving, 12.5, 0.2, "a moving trailer joint is not the three-point hitch")

print("ADS_HitchGreaseTest: PASS")
