-- Independent linkage and external shaft cycles with the default five-hour service interval.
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
SpecializationUtil = {registerFunction = function() end, registerEventListener = function() end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleState.lua")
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
    local shaft = options.shaft
    local key = shaft and "ptoLubrication" or "hitchLubrication"
    local tier = options.tier or M.getRecommendedGreaseType(key)
    local spec = {
        ptoShaftAngleDeg = options.angle or 0,
        isUnderRoof = options.roof == true,
        debugData = {lubricationPoints = {hitch = {}, pto = {}}},
        consumables = {
            [key] = {level = 1.0, greaseShares = {[tier] = 1}, tier = tier}
        }
    }
    local vehicle = {
        spec_AdvancedDamageSystem = spec,
        getIsMotorStarted = function() return phase.motor end,
        getLastSpeed = function() return phase.speed end
    }
    local stepMultiplier = 60 * 1000 / (ADS_Config.getConsumablesWearIntervalHours() * 3600 * 1000)
    local minutes = 0
    while minutes < 10 * 60 do
        for _, part in ipairs(cycle) do
            phase = PHASES[part[1]]
            spec.implements = phase.implements
            spec.isPtoActive = phase.pto
            spec.hasConnectedPto = phase.pto
            spec.isPtoShaftActive = phase.pto
            for _ = 1, part[2] do
                if spec.consumables[key].level <= 0.5 then
                    return minutes / 60
                end
                if shaft then M.updatePtoLubrication(vehicle, stepMultiplier, nil, options.load or 0.5)
                else M.updateHitchLubrication(vehicle, stepMultiplier) end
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
local hPlough = hoursToHalf({{"plough", 60}})
local hMower = hoursToHalf({{"mower", 60}})
local hMowerRain = hoursToHalf({{"mower", 60}}, {rain = true})
local hRaised = hoursToHalf({{"raised", 60}})
local hTrailer = hoursToHalf({{"trailer", 60}})
local hBaler = hoursToHalf({{"baler", 60}})
local hTrailedCultivator = hoursToHalf({{"trailedCultivator", 60}})
print(string.format("hitch grease hours to 50%%: moderate %.2f plough %.2f mower %.2f mower+rain %.2f raised %.2f trailer %.1f baler %.2f",
    hModerate, hPlough, hMower, hMowerRain, hRaised, hTrailer, hBaler))

assertTrue(hPlough > 3 and hPlough < 4, "rear linkage interval on heavy-duty grease")
assertNear(hMower, hPlough, 0.001, "a running shaft cannot consume rear lift grease")
assertTrue(hMowerRain < hMower and hRaised > hPlough and hModerate > hPlough, "weather and road cycles")
assertTrue(hPloughHeadlands < hPlough and hLifting < hPloughHeadlands, "headland lifts accelerate grease use")
assertTrue(hTrailer == 10 and hTrailedCultivator == 10 and hTrailerHitchMoving == 10 and hBaler == 10,
    "a drawbar does not work the rear lift even with a running PTO")
local function shaftHours(phase, load, angle, tier)
    return hoursToHalf({{phase, 60}}, {shaft = true, load = load, angle = angle, tier = tier})
end
local shaft = shaftHours("mower")
assertTrue(shaft > 2.5 and shaft < 3, "shaft interval on bearing grease")
assertNear(shaftHours("baler"), shaft, 0.001, "mounting type cannot consume shaft grease")
assertTrue(shaftHours("plough") == 10 and shaftHours("lifting") == 10, "hitch work leaves shaft untouched")
assertTrue(shaftHours("baler", 1) < shaft and shaftHours("baler", 0) > shaft, "external power load")
assertTrue(shaftHours("baler", 0.5, 50) < shaft and shaftHours("baler", 0.5, 30) == shaft, "shaft angle")
assertTrue(shaftHours("mower", nil, nil, "ORIGINAL") < shaftHours("mower", nil, nil, "LIZARD")
    and shaftHours("mower", nil, nil, "LIZARD") < shaft, "bearing grease protects rotating joints best")
assertTrue(hoursToHalf({{"plough", 60}}, {tier = "PREMIUM"}) < hoursToHalf({{"plough", 60}}, {tier = "LIZARD"})
    and hoursToHalf({{"plough", 60}}, {tier = "LIZARD"}) < hPlough, "heavy duty grease protects lift arms best")
print(string.format("hours to half: linkage %.2f, headlands %.2f, raised %.2f, PTO %.2f, heavy PTO %.2f, angled PTO %.2f",
    hPlough, hPloughHeadlands, hRaised, shaft, shaftHours("mower", 1), shaftHours("mower", 0.5, 50)))
print("ADS_HitchGreaseTest: PASS")
