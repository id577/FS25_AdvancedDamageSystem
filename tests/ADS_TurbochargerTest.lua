-- Tests the turbocharger applicability decision in ADS_VehicleProfile and its
-- use by the TURBOCHARGED_ENGINE rule in ADS_Components.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_TurbochargerTest.lua")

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

math.clamp = math.clamp or function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        local result = tonumber(value)
        if result == nil then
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
    TRANSMISSION_TYPES = {
        UNKNOWN = "unknown",
        MANUAL = "manual",
        MANUAL_POWERSHIFT = "manual_powershift",
        POWERSHIFT = "powershift",
        AUTOMATIC = "automatic",
        VARIABLE = "variable"
    }
}

SpecializationUtil = {
    registerFunction = function() end,
    registerOverwrittenFunction = function() end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")

local M = ADS_VehicleProfile
local turboConfig = ADS_Config.COMPONENTS.TURBOCHARGER

local function makeMotor(horsepower)
    -- peakMotorPower is reported in kW; the engine expects hp.
    return { peakMotorPower = horsepower / 1.36 }
end

local function makeVehicle(options)
    options = options or {}
    local vehicle = {
        configurations = { motor = 1 },
        xmlFile = options.xmlFile,
        spec_motorized = options.motorizedSpec
    }
    if options.motor ~= nil then
        vehicle.getMotor = function()
            return options.motor
        end
    end
    return vehicle
end

local function makeDeclaredXmlFile(declared)
    return {
        declared = declared,
        hasProperty = function(self)
            return self.declared ~= nil
        end,
        getValue = function(self)
            return self.declared
        end
    }
end

local function makeBlowOffValveMotorizedSpec()
    return { samples = { blowOffValve = { sampleName = "blowOffValve" } } }
end

local function makeCapabilities(vehicleType, isElectric)
    return {
        baseVehicleType = vehicleType or "tractor",
        resolvedVehicleType = vehicleType or "tractor",
        isElectricVehicle = isElectric == true
    }
end

local cases = {
    {
        name = "tractor above the power threshold is turbocharged",
        vehicle = makeVehicle({ motor = makeMotor(100) }),
        capabilities = makeCapabilities("tractor"),
        expected = true,
        expectedSource = "typeAndPower"
    },
    {
        name = "tractor below the power threshold is naturally aspirated",
        vehicle = makeVehicle({ motor = makeMotor(80) }),
        capabilities = makeCapabilities("tractor"),
        expected = false,
        expectedSource = "power"
    },
    {
        name = "vehicle type outside the safe list stays unmodified",
        vehicle = makeVehicle({ motor = makeMotor(400) }),
        capabilities = makeCapabilities("combineDrivable"),
        expected = false,
        expectedSource = "vehicleType"
    },
    {
        name = "electric vehicle has no turbocharger",
        vehicle = makeVehicle({ motor = makeMotor(200) }),
        capabilities = makeCapabilities("tractor", true),
        expected = false,
        expectedSource = "electric"
    },
    {
        name = "vehicle without a combustion engine has no turbocharger",
        vehicle = makeVehicle({}),
        capabilities = makeCapabilities("tractor"),
        expected = false,
        expectedSource = "noCombustionEngine"
    },
    {
        name = "unknown engine power is treated as naturally aspirated",
        vehicle = makeVehicle({ motor = { peakMotorPower = 0 } }),
        capabilities = makeCapabilities("tractor"),
        expected = false,
        expectedSource = "power"
    },
    {
        name = "XML declaration installs the component outside the safe list",
        vehicle = makeVehicle({
            motor = makeMotor(400),
            xmlFile = makeDeclaredXmlFile(true)
        }),
        capabilities = makeCapabilities("combineDrivable"),
        expected = true,
        expectedSource = "declared"
    },
    {
        name = "XML declaration removes the component from a tractor",
        vehicle = makeVehicle({
            motor = makeMotor(300),
            xmlFile = makeDeclaredXmlFile(false)
        }),
        capabilities = makeCapabilities("tractor"),
        expected = false,
        expectedSource = "declared"
    },
    {
        name = "blow-off valve sample is positive evidence",
        vehicle = makeVehicle({
            motor = makeMotor(400),
            motorizedSpec = makeBlowOffValveMotorizedSpec()
        }),
        capabilities = makeCapabilities("combineDrivable"),
        expected = true,
        expectedSource = "blowOffValveSample"
    },
    {
        name = "XML declaration outranks the blow-off valve sample",
        vehicle = makeVehicle({
            motor = makeMotor(300),
            motorizedSpec = makeBlowOffValveMotorizedSpec(),
            xmlFile = makeDeclaredXmlFile(false)
        }),
        capabilities = makeCapabilities("tractor"),
        expected = false,
        expectedSource = "declared"
    }
}

for _, case in ipairs(cases) do
    local isTurbocharged, source = M.detectHasTurbocharger(case.vehicle, case.capabilities)
    assertEqual(isTurbocharged, case.expected, case.name .. ": decision")
    assertEqual(source, case.expectedSource, case.name .. ": source")
end

-- The global switch must be able to disable the component everywhere.
local originalEnabled = turboConfig.ENABLED
turboConfig.ENABLED = false
local disabledVehicle = makeVehicle({ motor = makeMotor(200) })
local isDisabled, disabledSource = M.detectHasTurbocharger(disabledVehicle, makeCapabilities("tractor"))
assertEqual(isDisabled, false, "disabled config: decision")
assertEqual(disabledSource, "disabled", "disabled config: source")
turboConfig.ENABLED = originalEnabled

local originalTypes = turboConfig.VEHICLE_TYPES
turboConfig.VEHICLE_TYPES = { combineDrivable = true }
local widenedVehicle = makeVehicle({ motor = makeMotor(400) })
local isWidened, widenedSource = M.detectHasTurbocharger(widenedVehicle, makeCapabilities("combineDrivable"))
assertEqual(isWidened, true, "widened type list: decision")
assertEqual(widenedSource, "typeAndPower", "widened type list: source")
turboConfig.VEHICLE_TYPES = originalTypes

-- The component rule must follow the capability instead of re-detecting.
dofile("scripts/core/ADS_Components.lua")

local function makeRuleVehicle(hasTurbocharger, override)
    return {
        spec_AdvancedDamageSystem = {
            adsVehicleCapabilities = { hasTurbocharger = hasTurbocharger },
            componentApplicabilityOverrides = override
        }
    }
end

assertEqual(
    ADS_Components.isApplicable(makeRuleVehicle(true), "turbochargedEngine"),
    true,
    "turbocharged engine rule follows the capability"
)
assertEqual(
    ADS_Components.isApplicable(makeRuleVehicle(false), "turbochargedEngine"),
    false,
    "turbocharged engine rule stays off without the capability"
)
assertEqual(
    ADS_Components.isApplicable(
        makeRuleVehicle(false, { turbochargedEngine = true }),
        "turbochargedEngine"
    ),
    true,
    "explicit applicability override outranks the capability"
)
assertEqual(
    ADS_Components.isApplicable(
        makeRuleVehicle(true, { turbochargedEngine = false }),
        "turbochargedEngine"
    ),
    false,
    "explicit applicability override also removes the component"
)

print("ADS_TurbochargerTest: PASS")
