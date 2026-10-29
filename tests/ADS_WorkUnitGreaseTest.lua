-- Work-unit grease tests (scripts/core/ADS_Consumables.lua): the unit
-- switched off, running without work, or working with the engine load as the
-- crop flow; rain while working washes the grease out; moderate combine use
-- reaches the 50% threshold in about half the basic interval.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_WorkUnitGreaseTest.lua")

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
    getVehicleCapability = function(vehicle, name)
        return name == "hasHarvestProcessingSystem" and vehicle.isCombine == true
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

-- Phases: engine on, unit on, speed, on field, lowered, harvesting, engine load, tree in head.
local PHASES = {
    parked = {motor = false},
    idle = {motor = true, speed = 0},
    driving = {motor = true, speed = 25},
    running = {motor = true, turnedOn = true, speed = 0},
    headland = {motor = true, turnedOn = true, speed = 4, field = true, lowered = false},
    harvestLight = {motor = true, turnedOn = true, speed = 6, field = true, harvesting = true, load = 0.5},
    harvestModerate = {motor = true, turnedOn = true, speed = 6, field = true, harvesting = true, load = 0.7},
    harvestHeavy = {motor = true, turnedOn = true, speed = 6, field = true, harvesting = true, load = 0.95},
    -- self-propelled mower: turned on, lowered, on the field
    mowing = {motor = true, turnedOn = true, speed = 12, field = true, lowered = true, load = 0.7},
    mowerRaisedOnField = {motor = true, turnedOn = true, speed = 12, field = true, lowered = false, load = 0.3},
    -- wood harvester with a tree in the head
    felling = {motor = true, turnedOn = true, speed = 0, tree = true, load = 0.7}
}

local function hoursToHalf(cycle, options)
    options = options or {}
    ADS_Main.currentWeather = options.rain and WeatherType.RAIN or WeatherType.SUN
    local phase = PHASES.parked
    local spec = {
        isUnderRoof = options.roof == true,
        debugData = {lubricationPoints = {workUnit = {}}},
        consumables = {
            workUnitLubrication = {level = 1.0, greaseShares = {LIZARD = 1}, tier = "LIZARD"}
        }
    }
    local vehicle = {
        isCombine = options.combine ~= false,
        spec_AdvancedDamageSystem = spec,
        getIsMotorStarted = function() return phase.motor end,
        getIsTurnedOn = function() return phase.turnedOn == true end,
        getLastSpeed = function() return phase.speed or 0 end,
        getIsOnField = function() return phase.field == true end,
        getIsLowered = function(_, default)
            if phase.lowered == nil then return default end
            return phase.lowered
        end
    }
    vehicle.spec_woodHarvester = {}
    local stepSeconds = 10
    local stepMultiplier = stepSeconds / (ADS_Config.getConsumablesWearIntervalHours() * 3600)
    local seconds = 0
    while seconds < 200 * 3600 do
        for _, part in ipairs(cycle) do
            phase = PHASES[part[1]]
            spec.isHarvesting = phase.harvesting == true
            spec.dynamicMotorLoad = phase.load or 0.2
            vehicle.spec_woodHarvester.hasAttachedSplitShape = phase.tree == true
            for _ = 1, math.floor(part[2] / stepSeconds) do
                if spec.consumables.workUnitLubrication.level <= 0.5 then
                    return seconds / 3600
                end
                M.updateWorkUnitLubrication(vehicle, stepMultiplier)
                seconds = seconds + stepSeconds
            end
        end
    end
    return seconds / 3600
end

-- Moderate combine use in 20-minute blocks: 2 min standing, 3 min driving,
-- 3 min the unit running without work, 12 min harvesting at 70% load.
local hModerate = hoursToHalf({{"idle", 120}, {"driving", 180}, {"headland", 180}, {"harvestModerate", 720}})
local hHeavy = hoursToHalf({{"idle", 120}, {"harvestHeavy", 1080}})
local hHeavyRain = hoursToHalf({{"idle", 120}, {"harvestHeavy", 1080}}, {rain = true})
local hLight = hoursToHalf({{"idle", 120}, {"harvestLight", 1080}})
local hDriving = hoursToHalf({{"driving", 600}})
local hRunning = hoursToHalf({{"running", 600}})
local hParked = hoursToHalf({{"parked", 600}})
local hParkedRain = hoursToHalf({{"parked", 600}}, {rain = true})
local hParkedRoof = hoursToHalf({{"parked", 600}}, {roof = true, rain = true})
-- A combine driving on the field with the threshing on but no crop flow is
-- not working; a mower is working when lowered on the field.
local hCombineNoCrop = hoursToHalf({{"mowing", 600}})
local hMowing = hoursToHalf({{"mowing", 600}}, {combine = false})
local hMowerRaised = hoursToHalf({{"mowerRaisedOnField", 600}}, {combine = false})
local hFelling = hoursToHalf({{"felling", 600}}, {combine = false})
print(string.format("work-unit grease hours to 50%%: moderate %.2f heavy %.2f heavy+rain %.2f light %.2f driving %.1f running %.2f parked %.1f/%.1f/%.1f combine-no-crop %.2f mowing %.2f mower-raised %.2f felling %.2f",
    hModerate, hHeavy, hHeavyRain, hLight, hDriving, hRunning, hParked, hParkedRain, hParkedRoof, hCombineNoCrop, hMowing, hMowerRaised, hFelling))

assertNear(hModerate, 2.5, 0.12, "moderate combine use needs one top-up per basic interval")
assertTrue(hHeavy > 1.6 and hHeavy < 1.8, "harvesting at full load wears the work unit fastest")
assertTrue(hHeavyRain > 1.2 and hHeavyRain < 1.4, "wet crop washes the grease out")
assertTrue(hLight > 2.2 and hLight < 2.4, "a light crop is gentler")
assertNear(hDriving, 12.5, 0.2, "driving with the unit off")
assertNear(hRunning, 2.5 / 0.8, 0.05, "the unit running without work")
assertNear(hParked, 12.5, 0.2, "parked outside the grease dries")
assertNear(hParkedRain, 6.25, 0.1, "parked in the rain the open chains wash out")
assertNear(hParkedRoof, 25, 0.3, "under a roof the grease dries slower and stays dry")
assertNear(hCombineNoCrop, 2.5 / 0.8, 0.05, "a combine works only with crop flow")
assertNear(hMowing, 2.5 / 1.4, 0.05, "a self-propelled mower works lowered on the field")
assertNear(hMowerRaised, 2.5 / 0.8, 0.05, "a raised mower only runs")
assertNear(hFelling, 2.5 / 1.4, 0.05, "a tree in the harvester head is work")

print("ADS_WorkUnitGreaseTest: PASS")
