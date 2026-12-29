-- Runs the production tutorial on simulated local MP clients. Native tank
-- queries use production vehicle-state code; server-only API calls are traps.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(v, a, b) return math.min(math.max(v, a), b) end
FillType = {DIESEL = 1, METHANE = 2, ELECTRICCHARGE = 3, DEF = 4}
WeatherType = {SUN = 1, RAIN = 2, SNOW = 3, HAIL = 4}
MotorState = {OFF = 0, ON = 1, STARTING = 3}
addModEventListener = function() end
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleState.lua")
local notifications, saves, welcomes, pauses = {}, 0, 0, 0
local currentVehicle, menuOpen, weatherType, temperature
ADS_Hud = {showNotification = function(message, _, title)
    notifications[#notifications + 1] = {message = message, title = title}
    return true
end}
ADS_WelcomeDialog = {show = function() welcomes = welcomes + 1; return true end}
g_i18n = {getText = function(_, key) return key end}
g_gui = {getIsGuiVisible = function() return menuOpen end}
g_localPlayer = {getCurrentVehicle = function() return currentVehicle end}
ADS_Config.saveTutorialSettings = function() saves = saves + 1; return true end
ADS_Components = {getSystemComponentCount = function(vehicle, id)
    return vehicle.systems[id] ~= false and 1 or 0
end}
AdvancedDamageSystem = {
    getVehicleCapability = function(vehicle, id) return vehicle.capabilities[id] == true end,
    getIsElectricVehicle = function(vehicle) return vehicle.electric == true end,
    hasCVTTransmission = function(vehicle) return vehicle.cvt == true end,
    getUEYItem = function(vehicle) return vehicle.uey and {} or nil end
}
ADS_Leasing = {isLeasedVehicle = function(vehicle) return vehicle.leased == true end}
ADS_Consumables = {
    hasMaintenanceViolation = function(vehicle)
        assert(vehicle.isServer, "remote client read maintenance activity")
        return true
    end,
    getLowestSupportedLubricationLevel = function(vehicle) return vehicle.grease or 1, vehicle.grease ~= nil end,
    getConsumableState = function(vehicle, key)
        if key == "implementFasteners" then
            return {level = vehicle.fasteners or 1}
        end
        return nil
    end,
    isConsumableApplicable = function() return true end
}
ADS_VehiclePerformance = {getEffectRuntime = function(vehicle, id) return vehicle.runtimes[id] end}
ADS_Factors = {get = function(vehicle)
    assert(vehicle.isServer, "remote client read server factor")
    return 1
end}
ADS_ImplementState = {isSupportedImplement = function(vehicle)
    return vehicle ~= nil and vehicle.supportedImplement == true
end}
ADS_Warranty = {getFactoryWarrantyLimits = function() return 12, 100 end}
ADS_Main = {currentWeather = WeatherType.SUN,
    hud = {notificationPanel = {}, setNotification = function() return true end}}
dofile("scripts/ADS_Tutorial.lua")

local function fresh(messageId)
    notifications, saves, welcomes, pauses = {}, 0, 0, 0
    menuOpen, weatherType, temperature = false, WeatherType.SUN, 20
    g_currentMission = {
        hud = {isVisible = true},
        missionDynamicInfo = {isMultiplayer = true},
        getIsClient = function() return true end, getIsServer = function() return false end,
        setManualPause = function() pauses = pauses + 1 end,
        environment = {weather = {
            getCurrentWeatherType = function() return weatherType end,
            forecast = {getCurrentWeather = function() return {temperature = temperature} end}
        }}
    }
    ADS_Config.TUTORIAL.MODE, ADS_Config._tutorialSettingsLoaded = true, true
    ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL = 0
    for id in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do
        ADS_Config.TUTORIAL.MESSAGES[id] = id ~= messageId
    end
    currentVehicle = {
        isServer = false, running = true, speed = 5, motorState = MotorState.ON,
        systems = {}, capabilities = {}, effects = {}, runtimes = {},
        level = 80, capacity = 100, consumerIndex = 1,
        spec_motorized = {consumers = {}},
        spec_AdvancedDamageSystem = {
            adsVehicleCapabilities = {}, consumables = {}, fuelState = {level = 0},
            engineTemperature = 70, transmissionTemperature = 70, dynamicMotorLoad = 0
        },
        getIsADSExcluded = function(self) return self.excluded == true end,
        getIsMotorStarted = function(self) return self.running end,
        getLastSpeed = function(self) return self.speed end,
        getMotorState = function(self) return self.motorState end,
        getFullName = function() return "local vehicle" end,
        getAttachedImplements = function(self) return self.attachedImplements or {} end,
        getIsOnField = function(self) return self.onField == true end,
        getTotalMass = function(self)
            assert(self.isServer, "remote client scanned server-only mass condition")
            return 100
        end,
        getConsumerFillUnitIndex = function(self) return self.consumerIndex end,
        getFillUnitFillLevel = function(self, index)
            equal(index, 1, "reads native fuel tank index")
            return self.level
        end,
        getFillUnitCapacity = function(self) return self.capacity end,
        hasBreakdown = function(self, id) return id == nil and self.broken == true or id == "STARTER_UNDERVOLTAGE" and self.undervoltage == true end,
        hasEffect = function(self, id) return self.effects[id] == true end
    }
    ADS_Tutorial:loadMap()
    ADS_Tutorial.messageDowntime = 0
    return currentVehicle, currentVehicle.spec_AdvancedDamageSystem
end
local function tick(dt) ADS_Tutorial:update(dt or 1000) end
local function expectShown(id, configure)
    local vehicle, spec = fresh(id)
    configure(vehicle, spec)
    tick()
    equal(#notifications, 1, "remote client shows " .. id)
    equal(ADS_Config.TUTORIAL.MESSAGES[id], true, "remote progress records " .. id)
    equal(saves, 1, "remote progress saves " .. id)
    tick(60000)
    equal(#notifications, 1, "remote client does not repeat " .. id)
end

do
    fresh("SERVICE_POINTS_HIDDEN")
    currentVehicle = nil
    local binding = {axisNames = {"KEY_lshift", "KEY_g"}}
    ADS_Tutorial.messageDowntime = 500
    ADS_Tutorial:onServicePointsHidden(binding)
    tick(1000)
    equal(#notifications, 0, "blocked marker reminder is discarded")
    local original = g_i18n.getText
    g_i18n.getText = function(self, key)
        if key == "ads_tutorial_service_points_hidden_message" then return "Press %s" end
        return original(self, key)
    end
    ADS_Tutorial:onServicePointsHidden(binding)
    g_i18n.getText = original
    equal(notifications[1].message, "Press Shift+G", "marker reminder uses the actual shortcut")
    equal(saves, 1, "marker reminder saves personal progress")
    ADS_Tutorial.messageDowntime = 0
    ADS_Tutorial:onServicePointsHidden(binding)
    equal(#notifications, 1, "learned marker reminder does not repeat")
end

expectShown("THROTTLE_CONTROL", function(v, s)
    v.speed, v.running = 0, false
    s.acceleratorPedalLimit = 0.95
    tick()
    equal(#notifications, 0, "a saved limit is not a local adjustment")
    ADS_Tutorial.messageDowntime = 1500
    ADS_Tutorial:onThrottleAdjustment(v)
    tick(2000)
    equal(#notifications, 0, "a missed adjustment never replays after cooldown")
    menuOpen = true
    ADS_Tutorial:onThrottleAdjustment(v)
    menuOpen = false
    tick()
    equal(#notifications, 0, "closing the menu cannot replay an adjustment")
    ADS_Tutorial:onThrottleAdjustment(v)
    equal(#notifications, 1, "a new adjustment displays the tip immediately")
end)

-- Every approved vehicle condition must actually be reachable on a remote client.
local conditions = {
    NEEDS_REPAIR = function(v) v.broken = true end,
    LEASED_VEHICLE = function(v) v.leased = true end,
    HOT_WEATHER = function() temperature = 35 end,
    WET_WEATHER = function() weatherType = WeatherType.RAIN end,
    RAD_OR_INTAKE_CLOGGED = function(v, s) v.capabilities.requiresBlowOut = true; s.radiatorClogging = 0.8 end,
    NEEDS_LUBRICATION = function(v) v.grease = 0.4 end,
    THROTTLE_CONTROL = function(v, s) v.speed = 15; s.dynamicMotorLoad = 1 end,
    ENGINE_OVERHEAT = function(_, s) s.engineTemperature = 110 end,
    COLD_ENGINE = function(v, s) v.speed = 0; s.engineTemperature = 20 end,
    ENGINE_OVERLOAD = function(_, s) s.dynamicMotorLoad = 1.2 end,
    CVT_OVERHEAT = function(v, s) v.cvt = true; s.transmissionTemperature = 110 end,
    CHASSIS_VIBRATION = function(v) v.speed = 45; v.onField = true end,
    BATTERY_LOW = function(v) v.running = false; v.motorState = MotorState.OFF; v.undervoltage = true end,
    HARD_START = function(v) v.running = false; v.effects.ENGINE_HARD_START_MODIFIER = true end,
    CRITICAL_FAILURE = function(v) v.effects.ENGINE_FAILURE = true end,
    MOTOR_OIL_LEVEL = function(_, s) s.consumables.motorOil = {level = 0.7} end,
    MOTOR_OIL_QUALITY = function(_, s) s.consumables.motorOil = {quality = 0.4} end,
    TRANSMISSION_HYDRAULIC_OIL_LEVEL = function(_, s) s.consumables.transmissionHydraulicOil = {level = 0.7} end,
    TRANSMISSION_HYDRAULIC_OIL_QUALITY = function(_, s) s.consumables.transmissionHydraulicOil = {quality = 0.4} end,
    COOLANT_LEVEL = function(_, s) s.consumables.coolant = {level = 0.7} end,
    COOLANT_QUALITY = function(_, s) s.consumables.coolant = {quality = 0.4} end,
    LOW_FUEL = function(v) v.level = 10 end,
    FUEL_FILTER_RESTRICTION = function(_, s) s.consumables.fuelFilter = {clogging = 0.9} end,
    IDLE_DEPOSIT = function(_, s) s.consumables.engineDeposits = {level = 1} end,
    IMPLEMENT_NEEDS_LUBRICATION = function(v)
        v.attachedImplements = {
            {
                object = {
                    supportedImplement = true,
                    isServer = false,
                    grease = 0.4,
                    getFullName = function() return "attached cultivator" end
                }
            }
        }
    end,
    IMPLEMENT_LOOSE_FASTENERS = function(v)
        v.attachedImplements = {
            {
                object = {
                    supportedImplement = true,
                    isServer = false,
                    fasteners = 0.4,
                    getFullName = function() return "attached cultivator" end
                }
            }
        }
    end
}
local approvedCount = 0
for id, configure in pairs(conditions) do expectShown(id, configure); approvedCount = approvedCount + 1 end
equal(approvedCount, 26, "approved vehicle conditions covered")
for _, tip in ipairs(ADS_Tutorial.BY_THE_WAY_TIPS) do
    fresh(tip.messageId)
    currentVehicle = nil
    ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL = 1000
    tick()
    equal(#notifications, 1, "remote general tip: " .. tip.messageId)
    equal(ADS_Config.TUTORIAL.MESSAGES[tip.messageId], true, "remote general progress: " .. tip.messageId)
end
fresh("WELCOME")
tick()
equal(welcomes, 1, "MP welcome shown locally")
equal(pauses, 0, "MP welcome never pauses mission")
equal(ADS_Config.TUTORIAL.MESSAGES.WELCOME, true, "MP welcome progress saved")

-- Server caches can contain plausible stale values; none may unlock these 19 tips.
local deferred = {"MAINTENANCE_VIOLATION", "HEAVY_TRAILER", "STEERING", "CRANKING",
    "ALTERNATOR_LOAD", "HEAVY_LIFT", "PTO_SHARP_ANGLE",
    "PTO_LOAD", "PTO_ENGAGEMENT_SHOCK", "WHEEL_SLIP", "LUGGING",
    "IMPLEMENT_TURN_IN_SOIL", "IMPLEMENT_ENTRY_SHOCK", "IMPLEMENT_HARD_SURFACE_DRAG",
    "IMPLEMENT_STONE_IMPACT", "IMPLEMENT_WORK_OVERSPEED", "IMPLEMENT_WET_SOIL",
    "IMPLEMENT_FROZEN_SOIL", "IMPLEMENT_VIBRATION"}
local function activateServerCaches(v, s)
    v.speed = 10
    s.luggingTutorialTimer, s.wheelSlipTutorialTimer, s.alternatorLoadTutorialTimer = 10000, 10000, 10000
    s.wheelSlipIntensity, s.liftedMass, s.operatingMass = 1, 100, 100
    s.isImplementOperating, s.isPtoActive, s.hasConnectedPto = true, true, true
    s.maxConnectedPtoAngleDeg = 80
    s.factorRuntime = {crankingTimer = 20, lastPtoEngagement = {sequence = 1}}
    s.chassisBrakeState = {trailerMass = 100, hpTrailerMassRatio = 1, hpGrossMassRatio = 1}
    s.chassisSteerState = {groundContact = 1, isMoving = true}
    v.capabilities.ptoSharpAngleWearEnabled = true
    v.attachedImplements = {
        {
            object = {
                supportedImplement = true,
                isServer = false,
                spec_AdvancedDamageSystemImplement = {
                    factorRuntime = {
                        lastEntryShock = {sequence = 1, intensity = 1.0},
                        lastStoneImpact = {sequence = 1, intensity = 1.0}
                    }
                }
            }
        }
    }
end
for _, id in ipairs(deferred) do
    local v, s = fresh(id)
    activateServerCaches(v, s)
    if id == "STEERING" then v.speed = 0 end
    tick()
    s.factorRuntime.lastPtoEngagement.sequence = 2
    local implRuntime = v.attachedImplements[1].object.spec_AdvancedDamageSystemImplement.factorRuntime
    implRuntime.lastEntryShock.sequence = 2
    implRuntime.lastStoneImpact.sequence = 2
    tick()
    equal(#notifications, 0, "remote server-derived tip deferred: " .. id)
    equal(ADS_Config.TUTORIAL.MESSAGES[id], false, "deferred tip remains unlearned: " .. id)
    equal(saves, 0, "deferred tip writes nothing: " .. id)
end
-- Host and SP retain the authoritative path, including a formerly gated hint.
for _, multiplayer in ipairs({true, false}) do
    local v, s = fresh("LUGGING")
    v.isServer = true
    g_currentMission.missionDynamicInfo.isMultiplayer = multiplayer
    s.luggingTutorialTimer = 6000
    tick()
    equal(#notifications, 1, "server/local path retains lugging")
end

-- Correct local sources: a zero server cache is not proof of an empty native tank.
local v, s = fresh("LOW_FUEL")
tick()
equal(#notifications, 0, "full native tank ignores default-zero fuel cache")
v.level = 0
tick()
equal(#notifications, 1, "known empty native tank shows warning")
for _, scenario in ipairs({"capacity", "level", "index", "methods", "types", "nan", "infinity"}) do
    v = fresh("LOW_FUEL")
    if scenario == "capacity" then v.capacity = 0
    elseif scenario == "level" then v.level = nil
    elseif scenario == "index" then v.consumerIndex = nil
    elseif scenario == "methods" then v.getFillUnitCapacity = nil
    elseif scenario == "types" then FillType = nil
    elseif scenario == "nan" then v.level = 0 / 0
    else v.capacity = math.huge end
    tick()
    equal(#notifications, 0, "unknown tank does not show warning: " .. scenario)
    equal(ADS_Config.TUTORIAL.MESSAGES.LOW_FUEL, false, "unknown tank remains unlearned: " .. scenario)
    FillType = {DIESEL = 1, METHANE = 2, ELECTRICCHARGE = 3, DEF = 4}
end
v = fresh("LOW_FUEL")
v.consumerIndex, v.level = nil, 10
v.spec_motorized.consumers = {{fillType = FillType.DEF, fillUnitIndex = 2}, {fillType = FillType.METHANE, fillUnitIndex = 1}}
tick()
equal(#notifications, 1, "methane fallback excludes DEF tank")
for _, descriptor in ipairs({{fillUnitIndex = 1}, {index = 1}, {1}}) do
    v = fresh("LOW_FUEL")
    v.consumerIndex, v.level = descriptor, 10
    tick()
    equal(#notifications, 1, "legacy consumer descriptor remains supported")
end
for _, index in ipairs({0, -1, 0.5, math.huge, 0 / 0}) do
    v = fresh("LOW_FUEL")
    v.consumerIndex, v.level = index, 10
    tick()
    equal(#notifications, 0, "invalid native tank index is unknown")
end

fresh("WET_WEATHER")
weatherType = WeatherType.SNOW
tick()
equal(#notifications, 1, "native snow ignores stale sunny ADS cache")
fresh("WET_WEATHER")
ADS_Main.currentWeather = WeatherType.RAIN
tick()
equal(#notifications, 0, "native dry weather ignores stale rainy ADS cache")
fresh("WET_WEATHER")
weatherType = WeatherType.HAIL
tick()
equal(#notifications, 1, "native hail supported")
fresh("WET_WEATHER")
g_currentMission.environment = nil
tick()
equal(#notifications, 0, "missing weather never fabricates wet condition")

for _, state in ipairs({MotorState.STARTING, MotorState.ON}) do
    v, s = fresh("BATTERY_LOW")
    v.running, v.motorState, v.undervoltage = false, state, true
    s.isCranking = false
    tick()
    equal(#notifications, 0, "battery hint suppressed during native start/on state")
end
for _, effectId in ipairs({"ENGINE_HARD_START_MODIFIER", "ENGINE_FAILURE"}) do
    for _, status in ipairs({"CRANKING", "PASSED"}) do
        v = fresh("BATTERY_LOW")
        v.running, v.motorState, v.undervoltage = false, MotorState.OFF, true
        v.runtimes[effectId] = {status = status}
        tick()
        equal(#notifications, 0, "battery hint suppressed during ADS effect " .. effectId .. ": " .. status)
    end
end
v, s = fresh("BATTERY_LOW")
v.running, v.motorState, v.undervoltage, s.isCranking = false, MotorState.OFF, true, true
tick()
equal(#notifications, 1, "native/effect idle ignores stale server cranking cache")
v = fresh("BATTERY_LOW")
v.running, v.motorState, v.undervoltage = false, nil, true
tick()
equal(#notifications, 0, "unknown starter state suppresses battery hint")

-- Startup, missing presentation dependencies and vehicle changes are reversible.
for _, missing in ipairs({"capabilities", "consumables", "motor", "temperature", "load"}) do
    v, s = fresh(missing == "load" and "THROTTLE_CONTROL" or "COLD_ENGINE")
    v.speed = 0
    if missing == "capabilities" then s.adsVehicleCapabilities = nil
    elseif missing == "consumables" then s.consumables = nil
    elseif missing == "motor" then v.getIsMotorStarted = nil
    elseif missing == "load" then s.dynamicMotorLoad = nil; v.speed = 15
    else s.engineTemperature = nil end
    tick()
    equal(#notifications, 0, "partial vehicle safely waits: " .. missing)
end
v, s = fresh("COLD_ENGINE")
v.speed, s.engineTemperature = 0, -99
tick()
equal(#notifications, 0, "uninitialized temperature sentinel is not a cold engine")
v = fresh("LOW_FUEL")
v.level, v.excluded = 10, true
tick()
equal(#notifications, 0, "excluded vehicle receives no vehicle tip")
v = fresh("LOW_FUEL")
v.level, v.uey = 10, true
tick()
equal(#notifications, 0, "sale item receives no vehicle tip")
v = fresh("LOW_FUEL")
v.level, menuOpen = 10, true
tick()
equal(#notifications, 0, "menu blocks MP notification")
v.level, menuOpen = 80, false
tick()
equal(#notifications, 0, "refueling in the menu leaves no notification")
v.level, menuOpen = 10, true
tick()
menuOpen = false
tick()
equal(#notifications, 1, "still low fuel qualifies after menu")
fresh("WELCOME")
ADS_Config._tutorialSettingsLoaded = false
tick()
equal(welcomes, 0, "unloaded local preferences delay welcome")
fresh("WELCOME")
local gui = g_gui
g_gui = nil
tick()
equal(welcomes, 0, "missing GUI delays welcome safely")
g_gui = gui
fresh("WELCOME")
local i18n = g_i18n
g_i18n = nil
tick()
equal(welcomes, 0, "missing localization delays welcome safely")
g_i18n = i18n
fresh("WELCOME")
g_currentMission.getIsClient = function() return false end
tick()
equal(welcomes, 0, "dedicated server never shows welcome")
fresh("WELCOME")
g_localPlayer = nil
tick()
equal(welcomes, 0, "absent local player delays welcome")

print(string.format("ADS multiplayer tutorial: %d assertions passed", assertions))
