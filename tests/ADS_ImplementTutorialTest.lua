-- Verifies Step 16 tillage-implement tutorial hints, thresholds, event baselines,
-- real implement lubrication detection (including MP clients), unsupported implement
-- exclusion, transport guards, immediate soil-entry hints and reset behavior.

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
        unfolded = true,
        getIsUnfolded = function(self) return self.unfolded end,
        spec_AdvancedDamageSystemImplement = {
            hitchContext = {isLowered = true},
            operatingState = {isMoving = true, hasWorkContact = true},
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

-- A raised rotary hoe can register full drag for one simulation step on a bump.
-- The hint must check the same implement that produced the factor.
do
    local tractor = freshScenario("IMPLEMENT_HARD_SURFACE_DRAG", true)
    local hoe = createImplement({factors = {implementHardSurfaceDrag = 1}})
    local spec = hoe.spec_AdvancedDamageSystemImplement
    spec.operatingState.hasWorkContact = false
    spec.hitchContext.isLowered = false
    tractor.attached = {{object = hoe}, {object = createImplement()}}
    tick()
    equal(#notifications, 0, "raised hoe does not borrow another tool's lowered state")
    equal(hoe.factors.implementHardSurfaceDrag, 1, "tutorial leaves the wear factor intact")
    spec.hitchContext.isLowered = true
    hoe.getIsLowered = function() return false end
    tick()
    equal(#notifications, 0, "a live lift overrides the previous lowered sample")
    hoe.getIsLowered = nil
    hoe.unfolded = false
    tick()
    equal(#notifications, 0, "folded hoe cannot trigger a drag hint")
    hoe.unfolded = true
    spec.operatingState.isMoving = false
    tick()
    equal(#notifications, 0, "stopped hoe ignores the prior drag sample")
    spec.operatingState.isMoving = true
    hoe.factors.implementHardSurfaceDrag = 0
    tick()
    equal(#notifications, 0, "transport contact is never replayed")
    equal(ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_HARD_SURFACE_DRAG, false, "suppressed hint stays unread")
    hoe.factors.implementHardSurfaceDrag = 1
    tick()
    equal(#notifications, 1, "lowered moving hoe still warns on hard ground")
end

-- 4. IMPLEMENT_ENTRY_SHOCK is eligible only during the observation of a fresh shock.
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

    -- Blocked shocks must neither queue nor mark the tutorial as learned.
    menuOpen = true
    impl.spec_AdvancedDamageSystemImplement.factorRuntime.lastEntryShock = {sequence = 6, intensity = 0.65}
    tick()
    equal(#notifications, 0, "entry shock suppressed while menu open")
    menuOpen = false
    tick()
    equal(#notifications, 0, "closing the menu does not replay a shock")
    local spec = impl.spec_AdvancedDamageSystemImplement
    local function shock()
        local event = spec.factorRuntime.lastEntryShock
        event.sequence = event.sequence + 1
        tick()
    end
    ADS_Tutorial.messageDowntime = 60000
    shock()
    tick(59000)
    equal(#notifications, 0, "cooldown expiry does not replay a shock even during work")
    g_currentMission.hud.isVisible = false
    shock()
    g_currentMission.hud.isVisible = true
    tick()
    equal(#notifications, 0, "restoring HUD does not replay a shock")
    local panel = ADS_Main.hud.notificationPanel
    ADS_Main.hud.notificationPanel = nil
    shock()
    ADS_Main.hud.notificationPanel = panel
    tick()
    equal(#notifications, 0, "missing notification panel cannot leave a stale shock")
    local movingSpeed = tractor.getLastSpeed
    tractor.getLastSpeed = function() return 0 end
    shock()
    tractor.getLastSpeed = movingSpeed
    tick()
    equal(#notifications, 0, "stopping after a shock discards the hint")
    spec.hitchContext.isLowered = false
    shock()
    spec.hitchContext.isLowered = true
    impl.unfolded = false
    shock()
    impl.unfolded = true
    spec.operatingState.hasWorkContact = false
    shock()
    spec.operatingState.hasWorkContact = true
    tick()
    equal(#notifications, 0, "returning to work cannot revive an obsolete shock")
    equal(ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_ENTRY_SHOCK, false, "missed event stays unread")
    shock()
    equal(#notifications, 1, "new eligible entry shock at threshold shows immediately")
    equal(notifications[1].title, "ads_tutorial_implement_entry_shock_title", "entry shock title")
    equal(ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_ENTRY_SHOCK, true, "entry shock learned")

    -- Switching tractor establishes a new baseline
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

    local runtime = impl.spec_AdvancedDamageSystemImplement.factorRuntime
    ADS_Tutorial.messageDowntime = 2000
    runtime.lastStoneImpact = {sequence = 3, intensity = 0.9}
    tick()
    tick()
    equal(#notifications, 0, "a stone hit during cooldown is discarded")
    -- Even the slightest fresh impact > 0 triggers.
    runtime.lastStoneImpact = {sequence = 4, intensity = 0.05}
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

-- Two events compete for one display window. The lower-priority one must expire.
do
    local tractor = freshScenario("IMPLEMENT_ENTRY_SHOCK", true)
    ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_STONE_IMPACT = false
    local impl = createImplement()
    tractor.attached = {{object = impl}}
    local runtime = impl.spec_AdvancedDamageSystemImplement.factorRuntime
    tick()
    runtime.lastEntryShock = {sequence = 1, intensity = 1}
    runtime.lastStoneImpact = {sequence = 1, intensity = 1}
    tick()
    equal(#notifications, 1, "one notification per window")
    equal(notifications[1].title, "ads_tutorial_implement_stone_impact_title", "existing priority preserved")
    tick(60000)
    equal(#notifications, 1, "lower-priority shock is discarded")
    equal(ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_ENTRY_SHOCK, false, "missed shock remains unread")
    runtime.lastEntryShock = {sequence = 2, intensity = 1}
    tick()
    equal(#notifications, 2, "next fresh shock remains eligible")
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
