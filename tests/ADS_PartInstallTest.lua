-- Part transfer rules and state carry-over tests for
-- scripts/core/ADS_Consumables.lua and scripts/core/ADS_Electrical.lua:
-- the install block reasons, extractPartState, installPart and
-- removePartToState for the battery and the air filter.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_PartInstallTest.lua")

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
    if value ~= true then
        error(message)
    end
end

local function assertNear(actual, expected, tolerance, message)
    if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
        error(string.format(
            "%s: expected %s +/- %s, got %s",
            message,
            tostring(expected),
            tostring(tolerance),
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
    isFiniteNumber = function(value)
        return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
    end,
    getVehicleCapability = function()
        return false
    end
}

SpecializationUtil = {
    registerFunction = function() end
}

MotorState = { OFF = 0, IGNITION = 1, STARTING = 2, ON = 3 }

ADS_Components = {
    hasComponentSystem = function(vehicle, systemId)
        return vehicle.systems[systemId] ~= false
    end,
    getComponentSystemResource = function()
        return 1.0
    end
}

ADS_VehicleProfile = {
    getConsumableGrade = function(vehicle, consumableKey)
        return vehicle.grades[consumableKey]
    end,
    normalizeConsumableGrade = function(grade)
        if grade == nil then
            return nil
        end
        return string.upper(tostring(grade))
    end
}

ADS_VehiclePerformance = {
    resolveEffect = function()
        return nil
    end,
    isAlternatorChargeDropoutActive = function()
        return false
    end
}

g_currentMission = {
    environment = {
        currentDayInPeriod = 5,
        currentPeriod = 2,
        currentYear = 3
    },
    accessHandler = {
        canPlayerAccess = function(_, vehicle, player)
            -- canPlayerAccess without a player tests the host farm, so the
            -- rules must always hand the acting player over.
            assert(player ~= nil, "canPlayerAccess needs the acting player")
            return vehicle.accessAllowed ~= false
        end
    }
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Electrical.lua")

local M = ADS_Consumables
local E = ADS_Electrical
local REASONS = M.PART_BLOCK_REASONS

local CONTAMINATED_AIR_INTAKE = 0.1

local function makeVehicle(options)
    options = options or {}
    local vehicle = {
        isServer = options.isServer ~= false,
        accessAllowed = options.accessAllowed,
        motorStarted = options.motorStarted or false,
        motorState = options.motorState or MotorState.OFF,
        systems = options.systems or {},
        grades = {
            battery = options.batteryGrade or "M",
            airFilter = options.airFilterGrade or "M"
        },
        raisedFlags = {}
    }
    vehicle.getIsMotorStarted = function(self)
        return self.motorStarted
    end
    vehicle.getMotorState = function(self)
        return self.motorState
    end
    vehicle.raiseDirtyFlags = function(self, flag)
        table.insert(self.raisedFlags, flag)
    end

    vehicle.spec_AdvancedDamageSystem = {
        realOperatingTime = 2 * 60 * 60 * 1000
    }
    M.initializeState(vehicle)
    E.initializeState(vehicle)

    local spec = vehicle.spec_AdvancedDamageSystem
    spec.adsDirtyFlag_consumables = 2
    spec.adsDirtyFlag_electrical = 4
    spec.batteryCapacityAh = 150
    spec.airIntakeClogging = CONTAMINATED_AIR_INTAKE
    return vehicle
end

local function wasFlagRaised(vehicle, flag)
    for _, raised in ipairs(vehicle.raisedFlags) do
        if raised == flag then
            return true
        end
    end
    return false
end

-- ==========================================================
--                       EXTRACT
-- ==========================================================

local batteryVehicle = makeVehicle()
local batteryState = batteryVehicle.spec_AdvancedDamageSystem.consumables.battery
batteryState.health = 0.6
batteryState.tier = "PREMIUM"
E.setChargeState(batteryVehicle, 0.4, 30)

local extractedBattery = M.extractPartState(batteryVehicle, "battery")
assertEqual(extractedBattery.grade, "M", "extracted battery grade follows the vehicle")
assertEqual(extractedBattery.quality, "PREMIUM", "extracted battery quality is the tier")
assertEqual(extractedBattery.health, 0.6, "extracted battery condition")
assertEqual(extractedBattery.soc, 0.4, "extracted battery charge")
assertEqual(extractedBattery.clogging, nil, "a battery carries no clogging")

local filterVehicle = makeVehicle()
local filterState = filterVehicle.spec_AdvancedDamageSystem.consumables.airFilter
filterState.clogging = 0.3
filterState.tier = "LIZARD"

local extractedFilter = M.extractPartState(filterVehicle, "airFilter")
assertEqual(extractedFilter.grade, "M", "extracted filter grade follows the vehicle")
assertEqual(extractedFilter.quality, "LIZARD", "extracted filter quality is the tier")
assertEqual(extractedFilter.health, nil, "a filter carries no condition")
assertEqual(extractedFilter.soc, nil, "a filter carries no charge")
assertEqual(extractedFilter.clogging, 0.3, "extracted filter clogging")

filterState.installed = false
assertEqual(M.extractPartState(filterVehicle, "airFilter"), nil, "no snapshot without an installed part")
assertEqual(M.extractPartState(batteryVehicle, "oilFilter"), nil, "only parts have a part state")

-- ==========================================================
--                   INSTALL BLOCK REASONS
-- ==========================================================

local goodPart = { grade = "M", quality = "ORIGINAL", health = 1, soc = 1 }
local goodFilterPart = { grade = "M", quality = "ORIGINAL", clogging = 0 }

assertEqual(M.getPartInstallBlockReason(makeVehicle(), "battery", goodPart), nil, "a matching part installs")
assertEqual(
    M.getPartInstallBlockReason(makeVehicle({ batteryGrade = "S" }), "battery", goodPart),
    REASONS.WRONG_GRADE,
    "the part size must match the vehicle"
)
assertEqual(
    M.getPartInstallBlockReason(makeVehicle({ batteryGrade = "s" }), "battery", { grade = "S", quality = "ORIGINAL" }),
    nil,
    "grade comparison ignores the letter case"
)
assertEqual(
    M.getPartInstallBlockReason(makeVehicle({ systems = { engine = false } }), "airFilter", goodFilterPart),
    REASONS.NOT_APPLICABLE,
    "the vehicle must use the part"
)
assertEqual(
    M.getPartInstallBlockReason(makeVehicle(), "oilFilter", { grade = "M", quality = "ORIGINAL" }),
    REASONS.NOT_APPLICABLE,
    "only battery and air filter are parts"
)
assertEqual(
    M.getPartInstallBlockReason(makeVehicle({ motorStarted = true }), "battery", goodPart),
    REASONS.ENGINE_RUNNING,
    "the engine must be stopped"
)
assertEqual(
    M.getPartInstallBlockReason(makeVehicle({ motorState = MotorState.IGNITION }), "battery", goodPart),
    REASONS.IGNITION_ON,
    "the ignition must be off"
)
local TEST_PLAYER = { farmId = 1 }
assertEqual(
    M.getPartInstallBlockReason(makeVehicle({ accessAllowed = false }), "battery", goodPart, TEST_PLAYER),
    REASONS.NO_PERMISSION,
    "the player must have access"
)
assertEqual(
    M.getPartInstallBlockReason(makeVehicle({ accessAllowed = false }), "battery", goodPart),
    nil,
    "a server without the acting player leaves the access check to its caller"
)
assertEqual(
    M.getPartInstallBlockReason(makeVehicle(), "battery", { targetId = "airFilter", grade = "M", quality = "ORIGINAL" }),
    REASONS.NOT_APPLICABLE,
    "an air filter is no battery"
)
assertEqual(
    M.getPartInstallBlockReason(makeVehicle(), "battery", { targetId = "battery", grade = "M", quality = "ORIGINAL" }),
    nil,
    "a part of the right kind installs"
)
assertEqual(
    M.getPartInstallBlockReason(
        makeVehicle({ batteryGrade = "S", motorStarted = true }),
        "battery",
        goodPart
    ),
    REASONS.WRONG_GRADE,
    "the size rule is checked before the engine rule"
)

-- Texts: one key per refusal code, shared by the client and the server.
local expectedTextKeys = {
    [REASONS.NOT_APPLICABLE] = "ads_part_install_not_applicable",
    [REASONS.WRONG_GRADE] = "ads_part_install_wrong_grade",
    [REASONS.ENGINE_RUNNING] = "ads_part_install_engine_running",
    [REASONS.IGNITION_ON] = "ads_part_install_ignition_on",
    [REASONS.NO_PERMISSION] = "ads_part_install_no_permission",
    [REASONS.UNDER_SERVICE] = "ads_part_install_under_service"
}
for reason, textKey in pairs(expectedTextKeys) do
    assertEqual(M.getPartBlockTextKey(reason), textKey, "text key of refusal " .. reason)
end
assertEqual(M.getPartBlockTextKey(nil), "ads_part_install_not_applicable", "unknown refusal falls back")

-- ==========================================================
--                        INSTALL
-- ==========================================================

local installVehicle = makeVehicle()
local consumables = installVehicle.spec_AdvancedDamageSystem.consumables
consumables.battery.health = 0.9
consumables.battery.tier = "LIZARD"
E.setChargeState(installVehicle, 0.3, 10)

assertTrue(
    M.installPart(installVehicle, "battery", { grade = "M", quality = "PREMIUM", health = 0.5, soc = 0.25 }),
    "server install of a battery succeeds"
)
assertEqual(consumables.battery.health, 0.5, "the old part is lost, the carried condition applies")
assertEqual(consumables.battery.tier, "PREMIUM", "the carried quality tier applies")
assertEqual(consumables.battery.installed, true, "the part is installed")
assertEqual(consumables.battery.lastReplacementDate.day, 5, "replacement day")
assertEqual(consumables.battery.lastReplacementDate.month, 2, "replacement month")
assertEqual(consumables.battery.lastReplacementDate.year, 3, "replacement year")
assertEqual(consumables.battery.lastReplacementOperatingHours, 2, "replacement operating hours")

local tierCapacityMultiplier = ADS_Config.CONSUMABLES.BATTERY_TIERS.PREMIUM.CAPACITY_MULTIPLIER
local usableFactor = ADS_Config.ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR
local expectedCapacityAh = 150 * tierCapacityMultiplier * usableFactor * 0.5 * (2 - 0.5)
local spec = installVehicle.spec_AdvancedDamageSystem
assertNear(spec.batterySoc, 0.25, 0.0001, "the carried charge state applies")
assertNear(spec.batteryChargeAh, 0.25 * expectedCapacityAh, 0.001, "charge is carried on the effective capacity")
assertTrue(wasFlagRaised(installVehicle, spec.adsDirtyFlag_consumables), "install raises the consumables flag")
assertTrue(wasFlagRaised(installVehicle, spec.adsDirtyFlag_electrical), "install raises the electrical flag")

-- A blocked install must not touch anything.
local blockedVehicle = makeVehicle({ motorStarted = true })
local blockedConsumables = blockedVehicle.spec_AdvancedDamageSystem.consumables
blockedConsumables.battery.health = 0.9
E.setChargeState(blockedVehicle, 0.5, 20)
assertTrue(
    not M.installPart(blockedVehicle, "battery", { grade = "M", quality = "PREMIUM", health = 0.2, soc = 0.1 }),
    "install with the engine running is refused"
)
assertEqual(blockedConsumables.battery.health, 0.9, "a refused install keeps the old part")
local _, blockedReason = M.installPart(blockedVehicle, "battery", { grade = "M", quality = "PREMIUM", health = 0.2, soc = 0.1 })
assertEqual(blockedReason, REASONS.ENGINE_RUNNING, "a refused install reports why")
local deniedVehicle = makeVehicle({ accessAllowed = false })
local deniedOk, deniedReason = M.installPart(deniedVehicle, "battery", goodPart, TEST_PLAYER)
assertTrue(not deniedOk, "install without access is refused")
assertEqual(deniedReason, REASONS.NO_PERMISSION, "install refusal names the missing access")

local clientVehicle = makeVehicle({ isServer = false })
assertTrue(
    not M.installPart(clientVehicle, "battery", { grade = "M", quality = "PREMIUM", health = 0.5, soc = 0.25 }),
    "only the server installs"
)

local filterInstallVehicle = makeVehicle()
local filterInstallSpec = filterInstallVehicle.spec_AdvancedDamageSystem
assertTrue(
    M.installPart(filterInstallVehicle, "airFilter", { grade = "M", quality = "LIZARD", clogging = 0.4 }),
    "server install of an air filter succeeds"
)
assertEqual(filterInstallSpec.consumables.airFilter.clogging, 0.4, "the carried clogging applies")
assertEqual(filterInstallSpec.consumables.airFilter.tier, "LIZARD", "the carried filter tier applies")
assertEqual(filterInstallSpec.consumables.airFilter.installed, true, "the filter is installed")
assertNear(
    filterInstallSpec.engineAirSupplyLevel,
    1 - math.max(0.4, CONTAMINATED_AIR_INTAKE),
    0.0001,
    "the air supply follows the installed filter"
)

-- ==========================================================
--                        REMOVE
-- ==========================================================

local removeVehicle = makeVehicle()
local removeSpec = removeVehicle.spec_AdvancedDamageSystem
removeSpec.consumables.battery.health = 0.45
removeSpec.consumables.battery.tier = "ORIGINAL"
E.setChargeState(removeVehicle, 0.6, 25)

local removed = M.removePartToState(removeVehicle, "battery")
assertEqual(removed.grade, "M", "removed battery grade")
assertEqual(removed.quality, "ORIGINAL", "removed battery quality")
assertEqual(removed.health, 0.45, "removed battery condition")
assertEqual(removed.soc, 0.6, "removed battery charge comes before the zeroing")
assertEqual(removeSpec.consumables.battery.installed, false, "the slot is empty after the removal")
assertEqual(removeSpec.batterySoc, 0, "the vehicle keeps no charge")
assertEqual(removeSpec.batteryChargeAh, 0, "the vehicle keeps no absolute charge")
assertEqual(M.extractPartState(removeVehicle, "battery"), nil, "nothing left to extract")
assertTrue(wasFlagRaised(removeVehicle, removeSpec.adsDirtyFlag_consumables), "removal raises the consumables flag")
assertTrue(wasFlagRaised(removeVehicle, removeSpec.adsDirtyFlag_electrical), "removal raises the electrical flag")
assertEqual(M.removePartToState(removeVehicle, "battery"), nil, "an empty slot removes nothing")
assertEqual(M.getPartRemoveBlockReason(removeVehicle, "battery"), REASONS.NOT_APPLICABLE, "an empty slot cannot be removed")

-- Removing follows the same work rules as installing.
local runningVehicle = makeVehicle({ motorStarted = true })
local keptPart, runningReason = M.removePartToState(runningVehicle, "battery", TEST_PLAYER)
assertEqual(keptPart, nil, "no removal with the engine running")
assertEqual(runningReason, REASONS.ENGINE_RUNNING, "removal refusal reports the running engine")
assertEqual(runningVehicle.spec_AdvancedDamageSystem.consumables.battery.installed, true, "a refused removal keeps the part")
assertEqual(
    M.getPartRemoveBlockReason(makeVehicle({ motorState = MotorState.IGNITION }), "battery", TEST_PLAYER),
    REASONS.IGNITION_ON,
    "removal needs the ignition off"
)
assertEqual(
    M.getPartRemoveBlockReason(makeVehicle({ accessAllowed = false }), "airFilter", TEST_PLAYER),
    REASONS.NO_PERMISSION,
    "removal needs access"
)
-- A running workshop order owns the parts: neither install nor removal.
local serviceVehicle = makeVehicle()
ADS_Maintenance = { isUnderService = function(vehicle) return vehicle == serviceVehicle end }
assertEqual(M.getPartRemoveBlockReason(serviceVehicle, "battery", TEST_PLAYER), REASONS.UNDER_SERVICE,
    "removal waits for the workshop order")
assertEqual(M.getPartInstallBlockReason(serviceVehicle, "battery",
    M.extractPartState(serviceVehicle, "battery"), TEST_PLAYER), REASONS.UNDER_SERVICE,
    "install waits for the workshop order")
assertEqual(M.getPartRemoveBlockReason(makeVehicle(), "battery", TEST_PLAYER), nil, "a vehicle outside the workshop is free")
ADS_Maintenance = nil

local zeroHealthVehicle = makeVehicle()
zeroHealthVehicle.spec_AdvancedDamageSystem.consumables.battery.health = 0
assertEqual(M.extractPartState(zeroHealthVehicle, "battery").health, 0.0001, "a dead battery keeps the minimal condition")

local filterRemoveVehicle = makeVehicle()
local filterRemoveSpec = filterRemoveVehicle.spec_AdvancedDamageSystem
filterRemoveSpec.consumables.airFilter.clogging = 0.3

local removedFilter = M.removePartToState(filterRemoveVehicle, "airFilter")
assertEqual(removedFilter.clogging, 0.3, "removed filter clogging")
assertEqual(filterRemoveSpec.consumables.airFilter.installed, false, "the filter slot is empty")
assertNear(
    filterRemoveSpec.engineAirSupplyLevel,
    1 - CONTAMINATED_AIR_INTAKE,
    0.0001,
    "without a filter only the air intake restricts the supply"
)

-- ==========================================================
--             EFFECTIVE CAPACITY (rechargeBattery)
-- ==========================================================

local capacityVehicle = makeVehicle()
capacityVehicle.spec_AdvancedDamageSystem.consumables.battery.tier = "PREMIUM"
capacityVehicle.spec_AdvancedDamageSystem.consumables.battery.health = 0.5
local premiumCapacity = 150
    * ADS_Config.CONSUMABLES.BATTERY_TIERS.PREMIUM.CAPACITY_MULTIPLIER
    * ADS_Config.ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR
    * 0.5
    * (2 - 0.5)

local effectiveCapacity = E.rechargeBattery(capacityVehicle)
assertNear(effectiveCapacity, premiumCapacity, 0.001, "rechargeBattery returns the effective capacity")
assertNear(capacityVehicle.spec_AdvancedDamageSystem.batterySoc, 1, 0.0001, "rechargeBattery without a target is a full charge")
assertNear(
    capacityVehicle.spec_AdvancedDamageSystem.batteryChargeAh,
    premiumCapacity,
    0.001,
    "a full charge fills the effective capacity"
)

E.rechargeBattery(capacityVehicle, 0.5)
assertNear(capacityVehicle.spec_AdvancedDamageSystem.batterySoc, 0.5, 0.0001, "a target state of charge applies")
assertNear(
    capacityVehicle.spec_AdvancedDamageSystem.batteryChargeAh,
    0.5 * premiumCapacity,
    0.001,
    "the absolute charge follows the target state of charge"
)

print("ADS_PartInstallTest: PASS")
