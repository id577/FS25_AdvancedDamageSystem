-- Tests the workshop service package presets in ADS_Config. The packages must
-- form the recommended four-interval cycle Basic -> Seasonal -> Basic -> Full,
-- so every later package in the cycle is a superset of the ones before it, and
-- the full service must cover every fluid and filter of the service cycle.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_ServicePackagesTest.lua")

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format(
            "%s: expected %s, got %s",
            message,
            tostring(expected),
            tostring(actual)
        ))
    end
end

local function assertTrue(value, message)
    assertEqual(value == true, true, message)
end

dofile("scripts/ADS_Config.lua")

local packages = ADS_Config.MAINTENANCE.WORKSHOP.SERVICE_PACKAGES
assertEqual(#packages, 3, "workshop defines exactly the three service packages")

local byId = {}
for _, definition in ipairs(packages) do
    byId[definition.id] = definition
end

assertEqual(byId.basic ~= nil and byId.basic.intervalMultiplier, 1, "basic sits in the first interval")
assertEqual(byId.seasonal ~= nil and byId.seasonal.intervalMultiplier, 2, "seasonal sits in the second interval")
assertEqual(byId.full ~= nil and byId.full.intervalMultiplier, 4, "full sits in the fourth interval")

local function collectActions(definition)
    local actions = {
        byConsumable = {},
        list = {}
    }
    for _, actionId in ipairs(definition.actionIds) do
        local consumable = actionId:match("^consumable_(%w+)_(%w+)$")
        local procedure = actionId:match("^consumable_%w+_(%w+)$")
        assertTrue(consumable ~= nil, "malformed action id in " .. definition.id .. ": " .. actionId)
        assertTrue(procedure == "replace" or procedure == "lubricate",
            "unsupported procedure in " .. definition.id .. ": " .. actionId)
        actions.byConsumable[consumable] = procedure
        actions.list[actionId] = true
    end
    return actions
end

local basic = collectActions(byId.basic)
local seasonal = collectActions(byId.seasonal)
local full = collectActions(byId.full)

local function assertSubset(subset, superset, label)
    for actionId in pairs(subset.list) do
        assertTrue(superset.list[actionId] == true, label .. " does not include " .. actionId)
    end
end

assertSubset(basic, seasonal, "seasonal service")
assertSubset(basic, full, "full service")
assertSubset(seasonal, full, "full service")

for _, consumable in ipairs({
    "motorOil",
    "transmissionHydraulicOil",
    -- HVLP of separate work hydraulics; dropped for shared circuits by validation.
    "hydraulicOil",
    "coolant",
    "oilFilter",
    "transmissionHydraulicOilFilter",
    "hydraulicOilFilter",
    "airFilter",
    "fuelFilter",
    "workUnitLubrication",
    "chassisLubrication",
    "loaderLubrication",
    "hitchLubrication",
    "ptoLubrication"
}) do
    assertTrue(full.byConsumable[consumable] ~= nil,
        "full service does not renew " .. consumable)
end

print("ADS_ServicePackagesTest: PASS")
