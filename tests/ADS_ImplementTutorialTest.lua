-- Verifies Step 16 tillage-implement tutorial hints, thresholds, event baselines,
-- real implement lubrication detection (including MP clients), unsupported implement
-- exclusion, and reset behavior.

local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function approx(actual, expected, message)
    assertions = assertions + 1
    assert(math.abs((tonumber(actual) or 0) - expected) <= 1e-6,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
FillType = {DIESEL = 1, METHANE = 2, ELECTRICCHARGE = 3, DEF = 4}
WeatherType = {SUN = 1, RAIN = 2, SNOW = 3, HAIL = 4}
MotorState = {OFF = 0, ON = 1, STARTING = 3}
Logging = {warning = function() end}
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
addModEventListener = function() end
g_dedicatedServer = nil

local profileFiles = {}
getUserProfileAppPath = function() return "profile/" end
createFolder = function() end
fileExists = function(path) return profileFiles[path] ~= nil end
loadXMLFile = function(_, path)
    if profileFiles[path] == nil then return 0 end
    local data = {}
    for k, v in pairs(profileFiles[path]) do data[k] = v end
    return {path = path, data = data}
end
createXMLFile = function(_, path) return {path = path, data = {}} end
getXMLBool = function(h, key) if type(h.data[key]) == "boolean" then return h.data[key] end end
getXMLFloat = function(h, key) if type(h.data[key]) == "number" then return h.data[key] end end
setXMLBool = function(h, key, value) h.data[key] = value end
setXMLFloat = setXMLBool
saveXMLFile = function(h)
    local copy = {}
    for k, v in pairs(h.data) do copy[k] = v end
    profileFiles[h.path] = copy
end
delete = function() end

local notifications = {}
local currentVehicle = nil
local menuOpen = false
local isServerMission = true

local i18nTexts = {
    ads_tutorial_implement_needs_lubrication_message = "Grease needed on %s",
    ads_tutorial_implement_needs_lubrication_title = "Implement Lubrication"
}

g_i18n = {
    getText = function(_, key)
        return i18nTexts[key] or key
    end,
    formatNumber = function(_, value, decimals)
        return string.format("%." .. tostring(decimals or 0) .. "f", value)
    end
}
g_gui = {getIsGuiVisible = function() return menuOpen end}
g_localPlayer = {getCurrentVehicle = function() return currentVehicle end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_Consumables.lua")

ADS_Components = {
    getSystemComponentCount = function(vehicle)
        return vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil and 1 or 0
    end,
    hasComponentSystem = function() return false end
}
AdvancedDamageSystem = {
    getVehicleCapability = function() return false end,
    getIsElectricVehicle = function() return false end,
    hasCVTTransmission = function() return false end,
    getUEYItem = function(vehicle) return vehicle ~= nil and vehicle.uey and {} or nil end
}
ADS_Leasing = {isLeasedVehicle = function() return false end}
ADS_VehiclePerformance = {getEffectRuntime = function() return nil end}
ADS_Hydraulic = {getWorkPressureRatio = function() return nil end}
ADS_Warranty = {getFactoryWarrantyLimits = function() return 12, 100 end}
ADS_Factors = {
    get = function(vehicle, factorId)
        assert(vehicle.isServer == true, "server-only factor read on remote client")
        return vehicle.factors ~= nil and vehicle.factors[factorId] or 0
    end
}
ADS_ServicePoints = {
    getLubricationPointOffset = function(vehicle, consumableKey)
        if vehicle.applicableGreasePoints ~= nil then
            return vehicle.applicableGreasePoints[consumableKey] and {0, 0, 0} or nil
        end
        return nil
    end
}
ADS_Hud = {
    showNotification = function(message, _, title)
        notifications[#notifications + 1] = {message = message, title = title}
        return true
    end
}
ADS_WelcomeDialog = {show = function() return true end}
ADS_Main = {
    currentWeather = WeatherType.SUN,
    hud = {notificationPanel = {}, setNotification = function() return true end}
}

dofile("scripts/ADS_Tutorial.lua")

local function createTractor(isServer)
    return {
        isServer = isServer ~= false,
        attached = {},
        spec_AdvancedDamageSystem = {
            adsVehicleCapabilities = {},
            consumables = {},
            engineTemperature = 80,
            transmissionTemperature = 80,
            dynamicMotorLoad = 0.2,
            factorRuntime = {}
        },
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function() return true end,
        getLastSpeed = function() return 8 end,
        getMotorState = function() return MotorState.ON end,
        getFullName = function() return "Test Tractor" end,
        getAttachedImplements = function(self) return self.attached end,
        hasBreakdown = function() return false end,
        hasEffect = function() return false end
    }
end

local function createImplement(opts)
    opts = opts or {}
    local profile = opts.tillageProfile or "cultivator"
    return {
        isServer = opts.isServer ~= false,
        isDeleted = false,
        uey = opts.uey == true,
        applicableGreasePoints = opts.applicableGreasePoints or {
            implementJointLubrication = true,
            implementBearingLubrication = true
        },
        factors = opts.factors or {},
        spec_AdvancedDamageSystemImplement = {
            isExcludedByPlayer = opts.excluded == true,
            implementCapabilities = {
                tillageProfile = profile,
                hasFoldable = opts.hasFoldable ~= false,
                hasRotatingSoilBearings = opts.hasRotatingSoilBearings ~= false
            },
            consumables = {
                implementJointLubrication = {level = opts.jointLevel or 1.0, tier = "lizard"},
                implementBearingLubrication = {level = opts.bearingLevel or 1.0, tier = "lizard"}
            },
            factorRuntime = opts.factorRuntime or {
                lastEntryShock = {sequence = 0, intensity = 0},
                lastStoneImpact = {sequence = 0, intensity = 0}
            }
        },
        getFullName = function() return opts.name or "Test Cultivator 3000" end
    }
end

local function freshScenario(targetMessageId, isServer)
    notifications = {}
    menuOpen = false
    profileFiles = {}
    isServerMission = isServer ~= false
    g_currentMission = {
        hud = {isVisible = true},
        missionDynamicInfo = {isMultiplayer = not isServerMission},
        missionInfo = {savegameDirectory = "mapA"},
        getIsClient = function() return true end,
        getIsServer = function() return isServerMission end,
        environment = {
            weather = {
                getCurrentWeatherType = function() return WeatherType.SUN end,
                forecast = {getCurrentWeather = function() return {temperature = 20} end}
            }
        }
    }
    ADS_Config.unloadTutorialSettings()
    ADS_Config.TUTORIAL.MODE = true
    ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL = 0
    ADS_Config._tutorialSettingsLoaded = true
    for messageId in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do
        ADS_Config.TUTORIAL.MESSAGES[messageId] = messageId ~= targetMessageId
    end
    currentVehicle = createTractor(isServerMission)
    ADS_Tutorial:loadMap()
    ADS_Tutorial.messageDowntime = 0
    return currentVehicle
end

local function tick(dt)
    ADS_Tutorial:update(dt or 1000)
end

-- 1. Verify all 9 tutorial flags are registered and default false, and reset resets them
local expectedKeys = {
    "IMPLEMENT_TURN_IN_SOIL",
    "IMPLEMENT_ENTRY_SHOCK",
    "IMPLEMENT_HARD_SURFACE_DRAG",
    "IMPLEMENT_STONE_IMPACT",
    "IMPLEMENT_WORK_OVERSPEED",
    "IMPLEMENT_WET_SOIL",
    "IMPLEMENT_FROZEN_SOIL",
    "IMPLEMENT_VIBRATION",
    "IMPLEMENT_NEEDS_LUBRICATION"
}
for _, id in ipairs(expectedKeys) do
    equal(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS[id], false, id .. " default must be false")
    ADS_Config.TUTORIAL.MESSAGES[id] = true
end
ADS_Config.unloadTutorialSettings()
freshScenario("WELCOME", true)
for _, id in ipairs(expectedKeys) do
    ADS_Config.TUTORIAL.MESSAGES[id] = true
end
ADS_Config.resetTutorialMessages()
for _, id in ipairs(expectedKeys) do
    equal(ADS_Config.TUTORIAL.MESSAGES[id], false, id .. " reset restores false")
end

-- 2. Continuous factor thresholds (below threshold = silent, at threshold = fires once)
local continuousCases = {
    {id = "IMPLEMENT_HARD_SURFACE_DRAG", factor = "implementHardSurfaceDrag", below = 0.44, at = 0.45,
        title = "ads_tutorial_implement_hard_surface_drag_title"},
    {id = "IMPLEMENT_TURN_IN_SOIL", factor = "implementTurnInSoil", below = 0.54, at = 0.55,
        title = "ads_tutorial_implement_turn_in_soil_title"},
    {id = "IMPLEMENT_WORK_OVERSPEED", factor = "implementWorkOverspeed", below = 0.10, at = 0.11,
        title = "ads_tutorial_implement_work_overspeed_title"},
    {id = "IMPLEMENT_WET_SOIL", factor = "implementWetSoil", below = 0.21, at = 0.22,
        title = "ads_tutorial_implement_wet_soil_title"},
    {id = "IMPLEMENT_FROZEN_SOIL", factor = "implementFrozenSoil", below = 0.04, at = 0.05,
        title = "ads_tutorial_implement_frozen_soil_title"},
    {id = "IMPLEMENT_VIBRATION", factor = "implementVibration", below = 0.79, at = 0.80,
        title = "ads_tutorial_implement_vibration_title"}
}

for _, case in ipairs(continuousCases) do
    local tractor = freshScenario(case.id, true)
    local impl = createImplement({factors = {[case.factor] = case.below}})
    tractor.attached = {{object = impl}}
    tick()
    equal(#notifications, 0, case.id .. " below threshold must not trigger")
    equal(ADS_Config.TUTORIAL.MESSAGES[case.id], false, case.id .. " stays unread below threshold")

    impl.factors[case.factor] = case.at
    tick()
    equal(#notifications, 1, case.id .. " triggers at threshold")
    equal(notifications[1].title, case.title, case.id .. " uses expected title key")
    equal(ADS_Config.TUTORIAL.MESSAGES[case.id], true, case.id .. " marked shown")

    tick(60000)
    equal(#notifications, 1, case.id .. " does not repeat")
end

-- 3. Unsupported implement (e.g. trailer/seeder with tillageProfile="none") is ignored
for _, case in ipairs(continuousCases) do
    local tractor = freshScenario(case.id, true)
    local trailer = createImplement({tillageProfile = "none", factors = {[case.factor] = 1.0}})
    tractor.attached = {{object = trailer}}
    tick()
    equal(#notifications, 0, "unsupported implement ignored for " .. case.id)
end

-- 4. Event-based IMPLEMENT_ENTRY_SHOCK: pre-existing sequence ignored, < 0.65 ignored, >= 0.65 queued through menu
do
    local tractor = freshScenario("IMPLEMENT_ENTRY_SHOCK", true)
    local impl = createImplement({
        factorRuntime = {
            lastEntryShock = {sequence = 4, intensity = 0.95},
            lastStoneImpact = {sequence = 0, intensity = 0}
        }
    })
    tractor.attached = {{object = impl}}
    tick()
    equal(#notifications, 0, "pre-existing entry shock sequence is treated as baseline")

    -- Mild shock below 0.65 threshold must not trigger
    impl.spec_AdvancedDamageSystemImplement.factorRuntime.lastEntryShock = {sequence = 5, intensity = 0.64}
    tick()
    equal(#notifications, 0, "entry shock intensity 0.64 ignored")

    -- Strong shock >= 0.65 while menu is open stays pending until menu closes
    menuOpen = true
    impl.spec_AdvancedDamageSystemImplement.factorRuntime.lastEntryShock = {sequence = 6, intensity = 0.65}
    tick()
    equal(#notifications, 0, "entry shock deferred while menu open")
    menuOpen = false
    tick()
    equal(#notifications, 1, "queued entry shock shows once menu closes")
    equal(notifications[1].title, "ads_tutorial_implement_entry_shock_title", "entry shock title")
    equal(ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_ENTRY_SHOCK, true, "entry shock learned")

    -- Switching tractor clears pending observation
    freshScenario("IMPLEMENT_ENTRY_SHOCK", true)
    local implB = createImplement()
    currentVehicle.attached = {{object = implB}}
    tick()
    menuOpen = true
    implB.spec_AdvancedDamageSystemImplement.factorRuntime.lastEntryShock = {sequence = 1, intensity = 0.9}
    tick()
    currentVehicle = createTractor(true)
    menuOpen = false
    tick()
    equal(#notifications, 0, "vehicle change discards stale implement entry shock")
end

-- 5. Event-based IMPLEMENT_STONE_IMPACT: baseline ignored, any intensity > 0 triggers immediately, pruning works on detach
do
    local tractor = freshScenario("IMPLEMENT_STONE_IMPACT", true)
    local impl = createImplement({
        factorRuntime = {
            lastEntryShock = {sequence = 0, intensity = 0},
            lastStoneImpact = {sequence = 2, intensity = 0.5}
        }
    })
    tractor.attached = {{object = impl}}
    tick()
    equal(#notifications, 0, "pre-existing stone impact sequence treated as baseline")

    -- Even slightest impact > 0 triggers
    impl.spec_AdvancedDamageSystemImplement.factorRuntime.lastStoneImpact = {sequence = 3, intensity = 0.05}
    tick()
    equal(#notifications, 1, "slightest stone impact > 0 triggers warning")
    equal(notifications[1].title, "ads_tutorial_implement_stone_impact_title", "stone impact title")
    equal(ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_STONE_IMPACT, true, "stone impact learned")

    -- Detach & reattach establishes fresh baseline
    freshScenario("IMPLEMENT_STONE_IMPACT", true)
    local impl2 = createImplement()
    currentVehicle.attached = {{object = impl2}}
    tick()
    currentVehicle.attached = {}
    tick()
    impl2.spec_AdvancedDamageSystemImplement.factorRuntime.lastStoneImpact = {sequence = 5, intensity = 0.8}
    currentVehicle.attached = {{object = impl2}}
    tick()
    equal(#notifications, 0, "reattaching after offline impact re-baselines without false trigger")
end

-- 6. Real ADS_Consumables.getLowestSupportedLubricationLevel + IMPLEMENT_NEEDS_LUBRICATION (host + remote MP client)
do
    local implForHelper = createImplement({
        jointLevel = 0.72,
        bearingLevel = 0.48,
        applicableGreasePoints = {implementJointLubrication = true, implementBearingLubrication = true}
    })
    local lowest, hasPoint = ADS_Consumables.getLowestSupportedLubricationLevel(implForHelper)
    approx(lowest, 0.48, "getLowestSupportedLubricationLevel returns lowest implement grease level")
    equal(hasPoint, true, "hasPoint true for implement with applicable grease point")

    local implInapplicable = createImplement({
        jointLevel = 0.2,
        bearingLevel = 0.2,
        applicableGreasePoints = {}
    })
    local lowestNone, hasNone = ADS_Consumables.getLowestSupportedLubricationLevel(implInapplicable)
    approx(lowestNone, 1.0, "inapplicable grease points keep level 1.0")
    equal(hasNone, false, "hasPoint false when no implement grease points apply")

    -- Remote MP client should fire at <= 0.50 with formatted implement name, stay silent at 0.51
    local tractorClient = freshScenario("IMPLEMENT_NEEDS_LUBRICATION", false)
    local clientImpl = createImplement({
        isServer = false,
        name = "Vaderstad Carrier 650",
        jointLevel = 0.51,
        bearingLevel = 0.80,
        applicableGreasePoints = {implementJointLubrication = true, implementBearingLubrication = true}
    })
    tractorClient.attached = {{object = clientImpl}}
    tick()
    equal(#notifications, 0, "lubrication level 0.51 remains silent")

    clientImpl.spec_AdvancedDamageSystemImplement.consumables.implementBearingLubrication.level = 0.50
    tick()
    equal(#notifications, 1, "lubrication level 0.50 triggers on remote MP client")
    equal(notifications[1].message, "Grease needed on Vaderstad Carrier 650", "formats attached implement full name")
    equal(ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_NEEDS_LUBRICATION, true, "implement lubrication hint marked learned")
end

print("Assertions: " .. assertions)
