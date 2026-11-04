-- Component help must use the production API for both hourly and cycle life.
-- Run: python tests/run_tests.py ADS_ComponentNominalLifeTest.lua
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Components.lua")

local M = ADS_Components
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 200
equal(M.getComponentNominalLifeHours("radiator"), 200, "hourly life follows the current lifespan setting")
equal(M.getComponentNominalLifeHours("coolantPump"), 170, "hourly life uses the component's own factor")
equal(M.getComponentNominalLifeHours("starterMotor"), nil, "cycle-based parts have no hourly estimate")
equal(M.getComponentNominalLifeCycles("starterMotor"), 600, "starter life is measured in attempts")
equal(M.getComponentNominalLifeCycles("radiator"), nil, "hourly parts have no cycle estimate")
equal(M.getComponentNominalLifeHours("unknownComponent"), nil, "unknown parts have no hourly estimate")
equal(M.getComponentNominalLifeCycles("unknownComponent"), nil, "unknown parts have no cycle estimate")

ADS_Config.COMPONENTS.VEHICLE_LIFESPAN = 100
equal(M.getComponentNominalLifeHours("radiator"), 100, "hourly estimates refresh after a setting change")
equal(M.getComponentNominalLifeCycles("starterMotor"), 300, "cycle estimates refresh after a setting change")

-- Definitions own their nominal factor and event count, just as in wear simulation.
local starter = M.getComponentDefinition("starterMotor")
starter.referenceEvents, starter.nominalLife = 800, 0.5
equal(M.getComponentNominalLifeCycles("starterMotor"), 400, "cycle estimates use the registry definition")

print("ADS_ComponentNominalLifeTest: " .. checks .. " checks passed")
