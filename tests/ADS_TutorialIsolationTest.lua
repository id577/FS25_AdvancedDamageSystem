-- Production factors, servicing and local event observation must not depend
-- on another player's learning history or consume shared vehicle events.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
local function number(value, fallback, minimum, maximum)
    local result = tonumber(value)
    if result == nil or result ~= result or result == math.huge or result == -math.huge then result = fallback or 0 end
    if minimum ~= nil then result = math.max(result, minimum) end
    if maximum ~= nil then result = math.min(result, maximum) end
    return result
end
AdvancedDamageSystem = {
    sanitizeNumber = number,
    getVehicleCapability = function(vehicle, key) return vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities[key] == true end,
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end
}
ADS_Components = {getSystemComponentCount = function() return 1 end,
    hasComponentSystem = function() return true end, getComponentSystemResource = function() return 1 end}
WeatherType = {SUN = 1, RAIN = 2, SNOW = 3}
ADS_Main = {currentWeather = WeatherType.SUN}
g_currentMission = {missionDynamicInfo = {isMultiplayer = false}, hud = {isVisible = true},
    getIsClient = function() return true end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/core/ADS_Consumables.lua")
ADS_Thermal = {getCoolingFanSpeed = function() return 0 end}
dofile("scripts/core/ADS_Factors.lua")

local function vehicle()
    local result = {isServer = true, running = true, speed = 5,
        motor = {maxRpm = 2000, getLastModulatedMotorRpm = function() return 400 end},
        spec_AdvancedDamageSystem = {adsVehicleCapabilities = {requiresChassisLubrication = true}}}
    result.getMotor = function(self) return self.motor end
    result.getIsMotorStarted = function(self) return self.running end
    result.getLastSpeed = function(self) return self.speed end
    result.getTotalMass = function() return 100 end
    result.getIsADSExcluded = function() return false end
    result.getOperatingTime = function() return 0 end
    ADS_VehicleState.initializeState(result)
    ADS_Consumables.initializeState(result)
    ADS_Factors.initializeState(result)
    local spec = result.spec_AdvancedDamageSystem
    spec.dynamicMotorLoad, spec.wheelSlipIntensity, spec.avgTireGroundFrictionCoeff = 1.3, 1, 1
    spec.iAltRaw, spec.iAltAvail, spec.batterySoc = 100, 100, 0.1
    return result
end

local first, second = vehicle(), vehicle()
local unread = {LUGGING = false, WHEEL_SLIP = false, ALTERNATOR_LOAD = false, PTO_ENGAGEMENT_SHOCK = false}
local learned = {LUGGING = true, WHEEL_SLIP = true, ALTERNATOR_LOAD = true, PTO_ENGAGEMENT_SHOCK = true}
for _, dt in ipairs({250, 1000, 1750}) do
    ADS_Config.TUTORIAL.MODE, ADS_Config.TUTORIAL.MESSAGES = true, unread
    local firstFrame = ADS_Factors.update(first, dt)
    ADS_Config.TUTORIAL.MODE, ADS_Config.TUTORIAL.MESSAGES = false, learned
    local secondFrame = ADS_Factors.update(second, dt)
    for factorId, intensity in pairs(firstFrame.values) do
        equal(secondFrame.values[factorId], intensity, "same factor regardless of learning: " .. factorId)
    end
    for _, key in ipairs({"luggingTutorialTimer", "wheelSlipTutorialTimer", "alternatorLoadTutorialTimer"}) do
        equal(second.spec_AdvancedDamageSystem[key], first.spec_AdvancedDamageSystem[key], "same exposure: " .. key)
    end
end
for _, key in ipairs({"luggingTutorialTimer", "wheelSlipTutorialTimer", "alternatorLoadTutorialTimer"}) do
    equal(first.spec_AdvancedDamageSystem[key], 3000, "full periodic time step: " .. key)
end

-- Fail on any access, so removal of a write alone cannot leave a hidden read.
ADS_Config.TUTORIAL.MESSAGES = setmetatable({}, {
    __index = function() error("gameplay read personal learning") end,
    __newindex = function() error("gameplay wrote personal learning") end
})
ADS_Factors.update(first, 250)
first.running = false
ADS_Factors.update(first, 250)
for _, key in ipairs({"luggingTutorialTimer", "wheelSlipTutorialTimer", "alternatorLoadTutorialTimer"}) do
    equal(first.spec_AdvancedDamageSystem[key], 0, "stopping resets exposure: " .. key)
end
first.running = true
ADS_Factors.update(first, 250)
ADS_Factors.update(first, 2000, true)
for _, key in ipairs({"luggingTutorialTimer", "wheelSlipTutorialTimer", "alternatorLoadTutorialTimer"}) do
    equal(first.spec_AdvancedDamageSystem[key], 0, "inactive step resets exposure: " .. key)
end
ADS_Factors.update(first, 250)
equal(ADS_Factors.recordPtoEngagement(first, 1), true, "shock ignores personal history")
equal(first.spec_AdvancedDamageSystem.factorRuntime.lastPtoEngagement.sequence, 1, "positive shock advances sequence")
ADS_Factors.recordPtoEngagement(first, 0.5)
equal(first.spec_AdvancedDamageSystem.factorRuntime.lastPtoEngagement.sequence, 1, "benign engagement retains positive event sequence")

local spec = first.spec_AdvancedDamageSystem
spec.radiatorClogging, spec.airIntakeClogging = 1, 1
ADS_Consumables.cleanRadiatorAndAirIntake(first, 1000)
equal(spec.radiatorClogging < 1, true, "cleaning still changes physical state")
spec.consumables.chassisLubrication.level = 0.4
local used = ADS_Consumables.addGrease(first, {"chassisLubrication"}, 10, "LIZARD")
equal(used > 0, true, "greasing still consumes material")
equal(spec.consumables.chassisLubrication.level > 0.4, true, "greasing still restores level")

-- The sequence is nested transient diagnostics, not a new saved runtime value.
local serialized
ADS_Factors.saveState(first, {setValue = function(_, _, value) serialized = value end}, "vehicle")
equal(serialized:find("sequence", 1, true), nil, "event sequence not saved")
equal(serialized:find("lastPtoEngagement", 1, true), nil, "event diagnostics not saved")
local restored = vehicle()
ADS_Factors.loadState(restored, {getValue = function() return serialized end}, "vehicle")
equal(restored.spec_AdvancedDamageSystem.factorRuntime.lastPtoEngagement, nil, "load does not replay event")

-- Separate local histories observe the same authoritative event without clearing it.
addModEventListener = function() end
g_i18n = {getText = function(_, key) return key end}
local menuOpen, currentVehicle = false, first
g_gui = {getIsGuiVisible = function() return menuOpen end}
g_localPlayer = {getCurrentVehicle = function() return currentVehicle end}
local shown, saves = 0, 0
ADS_Main.hud = {notificationPanel = {}, setNotification = function() return true end}
ADS_Hud = {showNotification = function() shown = shown + 1; return true end}
ADS_Config._tutorialSettingsLoaded = true
ADS_Config.TUTORIAL.MODE = true
ADS_Config.saveTutorialSettings = function() saves = saves + 1; return true end
dofile("scripts/ADS_Tutorial.lua")
ADS_Tutorial:loadMap()
local histories = {}
local function observer()
    local result = setmetatable({timer = 0, messageDowntime = 0, byTheWayTimer = 0,
        byTheWayPending = false, ptoEngagementShockPending = false}, {__index = ADS_Tutorial})
    local history = {}
    for messageId in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do history[messageId] = true end
    history.PTO_ENGAGEMENT_SHOCK = false
    histories[result] = history
    return result
end
local function tick(result, dt)
    ADS_Config.TUTORIAL.MESSAGES = histories[result]
    result:update(dt or 1000)
end
local one, two = observer(), observer()
tick(one); tick(two)
equal(shown, 0, "entry ignores prior driver's event")
ADS_Factors.recordPtoEngagement(first, 1)
menuOpen = true
tick(one); tick(two)
equal(one.ptoEngagementShockPending, true, "first observer retains event through menu")
equal(two.ptoEngagementShockPending, true, "second observer independently retains event")
ADS_Factors.recordPtoEngagement(first, 0.5)
menuOpen = false
one.messageDowntime = 60000
tick(one); tick(two)
equal(shown, 1, "second observer displays while first waits")
equal(histories[one].PTO_ENGAGEMENT_SHOCK, false, "other observer cannot complete first history")
equal(one.ptoEngagementShockPending, true, "other display cannot consume pending event")
tick(one, 60000)
equal(shown, 2, "first observer displays after cooldown")
equal(spec.factorRuntime.lastPtoEngagement.sequence, 2, "neither reader clears authoritative sequence")
tick(one, 60000); tick(two, 60000)
equal(shown, 2, "shown event not repeated")
equal(saves, 2, "only shown hints save progress")

local changing = observer()
tick(changing)
ADS_Factors.recordPtoEngagement(first, 1)
menuOpen = true
tick(changing)
equal(changing.ptoEngagementShockPending, true, "new event pending before change")
currentVehicle = second
ADS_Factors.recordPtoEngagement(second, 1)
tick(changing)
equal(changing.ptoEngagementShockPending, false, "changing vehicle discards former event")
menuOpen = false
tick(changing)
equal(shown, 2, "another vehicle's prior event not displayed")
ADS_Factors.recordPtoEngagement(second, 1)
tick(changing)
equal(shown, 3, "new selected-vehicle event displays")

local function source(path)
    local file = assert(io.open(path, "r"))
    local text = file:read("*a")
    file:close()
    return text
end
for _, path in ipairs({"scripts/core/ADS_Factors.lua", "scripts/core/ADS_Consumables.lua", "scripts/core/ADS_Specialization.lua"}) do
    equal(source(path):find("ADS_Config.TUTORIAL", 1, true), nil, "core has no personal tutorial dependency: " .. path)
end

-- Execute the production specialization callback on an unselected client vehicle.
local callbackSource = source("scripts/core/ADS_Specialization.lua")
local start = assert(callbackSource:find("function AdvancedDamageSystem:onUpdate(dt,", 1, true))
local finish = assert(callbackSource:find("--                   MAIN SIMULATION SCHEDULE", start, true))
local compile = loadstring or load
assert(compile("local registerVehicle = function() end; local syncBlinkingWarning = function() end;\n"
    .. callbackSource:sub(start, finish - 1), "specialization update"))()
local noop = function() end
ADS_Thermal = {syncVanillaMotorTemperature = noop}
ADS_Consumables.updatePreShiftInspectionCache = noop
ADS_Consumables.updateCoolingFanAudio = noop
AdvancedDamageSystem.updateStartButtonActionEvents = noop
ADS_ThrottleControl = {update = noop}
ADS_VehicleState.updateFuelConsumption = noop
ADS_VehiclePerformance = {updateExhaustSmokeTestPulse = noop, syncRuntimeStates = noop,
    syncSideNotifications = noop, syncDisableAiWorkers = noop, updateActiveFunctions = noop,
    resolveEffect = function() return {} end}
second.isServer, second.isClient = false, true
second.updateVehicleStateSnapshot, second.getSmoothedTemperature, second.updateAiWorkerCruiseControl = noop, noop, noop
second.spec_AdvancedDamageSystem.onUpdateTimer = 0
ADS_Config.TUTORIAL.MESSAGES = {HARD_START = false}
AdvancedDamageSystem.onUpdate(second, 1000)
equal(ADS_Config.TUTORIAL.MESSAGES.HARD_START, false, "unselected vehicle's successful start cannot complete learning")

print(string.format("ADS tutorial isolation: %d assertions passed", assertions))
