-- Injects failures into production tutorial callbacks and the actual HUD/dialog
-- acceptance APIs. Exceptions must stay inside this optional client subsystem.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function source(path)
    local file = assert(io.open(path, "r"))
    local text = file:read("*a")
    file:close()
    return text
end
local compile = loadstring or load
math.clamp = function(v, a, b) return math.min(math.max(v, a), b) end
g_currentModDirectory = ""
g_time = 0
utf8ToUpper = string.upper
addModEventListener = function() end
Class = function(class, parent)
    class.superClass = function() return parent end
    return {__index = class}
end
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end, onClose = function() end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("gui/dialogs/ADS_WelcomeDialog.lua")
-- The HUD constructor needs engine graphics; execute its notification section unchanged.
ADS_Hud = {}
local hudSource = source("gui/hud/ADS_Hud.lua")
local start = assert(hudSource:find("function ADS_Hud.showNotification(", 1, true))
local finish = assert(hudSource:find("function ADS_Hud:getNotificationGamepadState()", start, true))
assert(compile(hudSource:sub(start, finish - 1), "HUD notification API"))()
local notificationApi = ADS_Hud.showNotification
local warnings, saves, shows, eligibilityCalls = 0, 0, 0, 0
local vehicle, hud, dialogResult, menuOpen, pauses
local originalTips
local function fail() error("injected failure") end
Logging = {warning = function() warnings = warnings + 1 end}
local function fresh(messageId)
    warnings, saves, shows, eligibilityCalls = 0, 0, 0, 0
    dialogResult, menuOpen, pauses = {}, false, {}
    ADS_Audio = nil
    g_currentMission = {
        hud = {isVisible = true},
        missionDynamicInfo = {isMultiplayer = true},
        getIsClient = function() return true end,
        getIsServer = function() return false end,
        setManualPause = function(_, paused) pauses[#pauses + 1] = paused end
    }
    g_gui = {
        guis = {}, getIsGuiVisible = function() return menuOpen end,
        loadGui = function(self, _, name, dialog) self.guis[name] = {target = dialog} end,
        showDialog = function() shows = shows + 1; return dialogResult end
    }
    g_i18n = {getText = function(_, key) return key end}
    g_localPlayer = {getCurrentVehicle = function() return vehicle end}
    ADS_Config._tutorialSettingsLoaded, ADS_Config.TUTORIAL.MODE = true, true
    ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL = 0
    ADS_Config.saveTutorialSettings = function() saves = saves + 1; return true end
    for id in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do ADS_Config.TUTORIAL.MESSAGES[id] = id ~= messageId end
    ADS_WelcomeDialog.INSTANCE = nil
    hud = setmetatable({notificationPanel = {persistentDurationMs = 25000}}, {__index = ADS_Hud})
    ADS_Hud.showNotification = notificationApi
    ADS_Main = {hud = hud}
    ADS_Components = {getSystemComponentCount = function() return 1 end}
    AdvancedDamageSystem = {
        getUEYItem = function() return nil end,
        getVehicleCapability = function() return false end,
        getIsElectricVehicle = function() return false end,
        hasCVTTransmission = function() return false end
    }
    ADS_Leasing = {isLeasedVehicle = function() return false end}
    ADS_Consumables = {getLowestSupportedLubricationLevel = function() return 1, false end,
        isConsumableApplicable = function() return true end}
    vehicle = {
        isServer = false, spec_AdvancedDamageSystem = {adsVehicleCapabilities = {}, consumables = {}},
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function() return true end,
        getLastSpeed = function() return 5 end,
        getFullName = function() return "vehicle" end,
        hasBreakdown = function() return true end,
        hasEffect = function() return false end
    }
    if ADS_Tutorial ~= nil then
        ADS_Tutorial.BY_THE_WAY_TIPS = originalTips
        ADS_Tutorial:loadMap()
        ADS_Tutorial.messageDowntime = 0
    end
end
fresh("NEEDS_REPAIR")
dofile("scripts/ADS_Tutorial.lua")
originalTips = ADS_Tutorial.BY_THE_WAY_TIPS
local function tick(dt)
    local ok, detail = pcall(ADS_Tutorial.update, ADS_Tutorial, dt or 1000)
    equal(ok, true, "tutorial update cannot escape into game loop: " .. tostring(detail))
end

-- The event listener is dormant until loadMap, and deleteMap releases all runtime references.
tick()
equal(saves, 0, "module bootstrap cannot consume history")
fresh("NEEDS_REPAIR")
tick()
equal(ADS_Config.TUTORIAL.MESSAGES.NEEDS_REPAIR, true, "production HUD accepts a tip")
equal(hud.notificationPanel.isVisible, true, "accepted notification is visible")
equal(saves, 1, "accepted display saves history")
ADS_Tutorial.lastPtoEngagementShockSequence, ADS_Tutorial.byTheWayTimer = 4, 800
ADS_Tutorial:deleteMap()
equal(ADS_Tutorial.vehicle, nil, "deleteMap releases selected vehicle")
equal(ADS_Tutorial.player, nil, "deleteMap releases local player")
equal(ADS_Tutorial.lastPtoEngagementShockSequence, nil, "deleteMap clears vehicle observations")
equal(ADS_Tutorial.byTheWayTimer, 0, "deleteMap resets the general tip timer")
tick()
equal(saves, 1, "update after deleteMap does nothing")

for _, missing in ipairs({"hud", "panel", "setter", "api", "gui", "i18n", "profile", "nativeHUD", "hiddenHUD"}) do
    fresh("NEEDS_REPAIR")
    if missing == "hud" then ADS_Main.hud = nil
    elseif missing == "panel" then hud.notificationPanel = nil
    elseif missing == "setter" then hud.setNotification = false
    elseif missing == "api" then ADS_Hud.showNotification = nil
    elseif missing == "gui" then g_gui = nil
    elseif missing == "i18n" then g_i18n = nil
    elseif missing == "nativeHUD" then g_currentMission.hud = nil
    elseif missing == "hiddenHUD" then g_currentMission.hud.isVisible = false
    else ADS_Config._tutorialSettingsLoaded = false end
    tick()
    equal(ADS_Config.TUTORIAL.MESSAGES.NEEDS_REPAIR, false, "missing dependency preserves progress: " .. missing)
    equal(saves, 0, "missing dependency writes nothing: " .. missing)
    equal(ADS_Tutorial.isSuspended, false, "missing dependency waits without suspension: " .. missing)
    equal(warnings, 0, "missing dependency logs no error: " .. missing)
    ADS_Main.hud, ADS_Hud.showNotification = hud, notificationApi
    hud.setNotification, hud.notificationPanel = ADS_Hud.setNotification, {}
    g_gui = {getIsGuiVisible = function() return false end}
    g_i18n = {getText = function(_, key) return key end}
    ADS_Config._tutorialSettingsLoaded = true
    g_currentMission.hud = {isVisible = true}
    tick()
    equal(ADS_Config.TUTORIAL.MESSAGES.NEEDS_REPAIR, true, "ready dependency retries tip: " .. missing)
end

-- A rejected notification aborts progress without becoming a permanent failure.
fresh("NEEDS_REPAIR")
ADS_Hud.showNotification = function() return false end
tick()
equal(ADS_Config.TUTORIAL.MESSAGES.NEEDS_REPAIR, false, "rejected HUD preserves progress")
equal(saves, 0, "rejected HUD writes nothing")
equal(ADS_Tutorial.isSuspended, false, "rejected HUD remains retryable")
equal(warnings, 0, "rejected HUD is not an error")
ADS_Hud.showNotification = notificationApi
tick()
equal(saves, 1, "accepted retry saves progress")
fresh("NEEDS_REPAIR")
g_i18n.getText = function() return " " end
tick()
equal(saves, 0, "empty localized text cannot complete learning")
equal(ADS_Tutorial.isSuspended, false, "empty text stays retryable")

-- Faults before acceptance are contained and log only once per map, even at frame rate.
for _, fault in ipairs({"mission", "player", "exclusion", "components", "motor", "speed", "fuel",
    "grease", "breakdown", "name", "translation", "format", "HUD", "setter", "audio"}) do
    fresh("NEEDS_REPAIR")
    if fault == "mission" then g_currentMission.getIsClient = fail
    elseif fault == "player" then g_localPlayer.getCurrentVehicle = fail
    elseif fault == "exclusion" then vehicle.getIsADSExcluded = fail
    elseif fault == "components" then ADS_Components.getSystemComponentCount = fail
    elseif fault == "motor" then vehicle.getIsMotorStarted = fail
    elseif fault == "speed" then vehicle.getLastSpeed = fail
    elseif fault == "fuel" then
        FillType = {DIESEL = 1}; vehicle.getConsumerFillUnitIndex = fail
        vehicle.getFillUnitCapacity = function() return 100 end
        vehicle.getFillUnitFillLevel = function() return 50 end
    elseif fault == "grease" then ADS_Consumables.getLowestSupportedLubricationLevel = fail
    elseif fault == "breakdown" then vehicle.hasBreakdown = fail
    elseif fault == "name" then vehicle.getFullName = fail
    elseif fault == "translation" then g_i18n.getText = fail
    elseif fault == "format" then g_i18n.getText = function() return "%d" end
    elseif fault == "HUD" then ADS_Hud.showNotification = fail
    elseif fault == "setter" then hud.setNotification = fail
    else ADS_Audio = {play2D = fail} end
    tick()
    equal(ADS_Tutorial.isSuspended, true, "unexpected error suspends only tutorial: " .. fault)
    equal(warnings, 1, "unexpected error logs once: " .. fault)
    equal(ADS_Config.TUTORIAL.MODE, true, "unexpected error preserves personal switch: " .. fault)
    equal(ADS_Config.TUTORIAL.MESSAGES.NEEDS_REPAIR, false, "unaccepted display preserves progress: " .. fault)
    equal(saves, 0, "unaccepted display writes nothing: " .. fault)
    for _ = 1, 60 do ADS_Tutorial:update(16) end
    equal(warnings, 1, "suspended module does not spam logs: " .. fault)
    FillType = nil
    fresh("NEEDS_REPAIR")
    tick()
    equal(saves, 1, "next map recovers tutorial: " .. fault)
end
fresh("NEEDS_REPAIR")
ADS_Config.saveTutorialSettings = fail
tick()
equal(ADS_Config.TUTORIAL.MESSAGES.NEEDS_REPAIR, true, "save exception retains already displayed progress in memory")
equal(ADS_Tutorial.isSuspended, true, "unexpected save exception stays in tutorial")
fresh("NEEDS_REPAIR")
ADS_Components.getSystemComponentCount, Logging.warning = fail, fail
tick()
equal(ADS_Tutorial.isSuspended, true, "even logger failure cannot escape tutorial")
Logging.warning = function() warnings = warnings + 1 end

-- Welcome success comes from the real GUI result, and never pauses multiplayer.
for _, rejection in ipairs({"nil", "false"}) do
    fresh("WELCOME")
    if rejection == "false" then dialogResult = false else dialogResult = nil end
    tick()
    equal(ADS_Config.TUTORIAL.MESSAGES.WELCOME, false, "GUI rejection preserves welcome: " .. rejection)
    equal(saves, 0, "GUI rejection writes nothing")
    equal(ADS_Tutorial.isSuspended, false, "GUI rejection can retry")
    for _ = 1, 50 do ADS_Tutorial:update(10) end
    equal(shows, 1, "welcome rejection does not retry every frame")
    dialogResult = {}
    tick()
    equal(ADS_Config.TUTORIAL.MESSAGES.WELCOME, true, "GUI retry saves welcome")
end
fresh("WELCOME")
equal(ADS_Tutorial:showWelcome(true, 5000), true, "direct MP welcome accepted")
equal(#pauses, 0, "even requested MP pause is suppressed")
ADS_WelcomeDialog.INSTANCE.tipsEnabled = false
ADS_WelcomeDialog.INSTANCE.confirmedSettings = {}
ADS_WelcomeDialog.INSTANCE:onClose()
equal(ADS_Config.TUTORIAL.MODE, false, "current welcome callback changes personal preference")
fresh("WELCOME")
g_currentMission.missionDynamicInfo.isMultiplayer = false
dialogResult = nil
equal(ADS_Tutorial:showWelcome(true, 5000), false, "SP rejected welcome reports failure")
equal(pauses[1], true, "SP pause begins")
equal(pauses[2], false, "SP pause rolls back after rejection")
fresh("WELCOME")
g_gui.showDialog = fail
tick()
equal(ADS_Tutorial.isSuspended, true, "dialog exception stays inside tutorial")
equal(ADS_Config.TUTORIAL.MESSAGES.WELCOME, false, "dialog exception preserves welcome progress")
fresh("WELCOME")
g_currentMission.missionDynamicInfo.isMultiplayer = false
ADS_Tutorial:showWelcome(true, 5000)
ADS_Config.saveTutorialSettings = fail
ADS_WelcomeDialog.INSTANCE.tipsEnabled = false
ADS_WelcomeDialog.INSTANCE.confirmedSettings = {}
local callbackOk = pcall(ADS_WelcomeDialog.INSTANCE.onClose, ADS_WelcomeDialog.INSTANCE)
equal(callbackOk, true, "welcome close callback contains preference save exception")
equal(pauses[#pauses], false, "SP pause ends before failing preference save")
equal(ADS_Tutorial.isSuspended, true, "callback failure suspends tutorial safely")

-- Preview may exercise the entire dialog, but never changes the map or profile.
fresh("WELCOME")
local savedLifespan, savedWear = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN, ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN, ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 200, 0.5
equal(ADS_Tutorial:previewWelcome(), true, "local preview is available on an existing save")
local preview = ADS_WelcomeDialog.INSTANCE
equal(preview.canConfigure, true, "preview includes the three presets")
equal(preview.vehicleLifespan, 100, "preview starts on Standard even with Slow loaded")
equal(preview.consumablesWearMultiplier, 1, "preview starts with normal consumable wear")
equal(preview.offerManualStart, true, "preview includes optional manual start")
preview:onClickAutostart(2)
preview.close = preview.onClose
preview.tipsEnabled, preview.vehicleLifespan = false, 50
preview.systemStressGlobalMultiplier = 0.1
equal(preview:onClickBack(), false, "preview consumes Back without applying the draft")
equal(ADS_Config.TUTORIAL.MESSAGES.WELCOME, false, "preview does not consume personal welcome")
equal(ADS_Config.TUTORIAL.MODE, true, "preview leaves the tutorial preference alone")
equal(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN, 200, "preview discards the draft")
equal(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER, 0.5, "preview leaves the loaded wear rate alone")
ADS_Config.COMPONENTS.VEHICLE_LIFESPAN, ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = savedLifespan, savedWear
equal(ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER, 1, "preview leaves stress unchanged")
equal(saves, 0, "preview never writes to the profile")

-- Setup belongs to a save, not the player's previous map or tutorial toggle.
do
    local oldUsed, oldExists = ADS_UsedVehicles, fileExists
    local submitted
    ADS_UsedVehicles = {canOfferManualStart = function() return true end, finishInitialSetup = function(setup, selection, initial)
        equal(setup, g_currentMission.adsInitialSetup, "only this map's setup can be confirmed")
        submitted = {selection = selection, initial = initial}
        g_currentMission.adsInitialSetup = nil
    end}
    fileExists = function() return false end
    for _, stress in ipairs({0.1, 0.5, 1, 2}) do
        fresh("NEEDS_REPAIR")
        submitted = nil
        ADS_Config.TUTORIAL.MODE = false
        g_currentMission.getIsServer = function() return true end
        g_currentMission.adsInitialSetup = {vehicles = {}}
        g_currentMission.missionInfo = {savegameDirectory = "new"}
        g_currentMission.missionDynamicInfo.isMultiplayer = false
        equal(ADS_Tutorial:previewWelcome(), false, "preview cannot bypass first setup")
        menuOpen = true
        tick()
        equal(shows, 0, "wait for the initial loading menu to close")
        menuOpen = false
        tick()
        local dialog = ADS_WelcomeDialog.INSTANCE
        equal(dialog.canConfigure, true, "host gets setup even with tutorial disabled")
        equal(dialog.offerManualStart, true, "enabled auto-start can be disabled")
        equal(dialog.vehicleLifespan, ADS_Config.COMPONENTS.VEHICLE_LIFESPAN, "current lifespan retained")
        equal(dialog.systemStressGlobalMultiplier, ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER, "current stress retained")
        equal(dialog.tipsEnabled, false, "local preference retained")
        equal(pauses[1], true, "single player pauses for setup")
        tick()
        equal(shows, 1, "setup stays single while the guide is open")
        dialog.vehicleLifespan, dialog.consumablesWearMultiplier = 200, 0.5
        dialog.systemStressGlobalMultiplier = stress
        dialog:onClickAutostart(2)
        equal(submitted, nil, "preview never commits")
        dialog.tipsEnabled = true
        dialog.close = dialog.onClose
        if stress == 0.5 then
            equal(dialog:onClickBack(), false, "main screen Back confirms setup")
        else
            dialog:onClickStart()
        end
        equal(submitted.selection.vehicleLifespan, 200, "confirmed lifespan forwarded")
        equal(submitted.selection.consumablesWearMultiplier, 0.5, "confirmed consumables forwarded")
        equal(submitted.selection.systemStressGlobalMultiplier, stress, "confirmed frequency forwarded")
        equal(submitted.selection.disableAutostart, true, "manual start request forwarded")
        equal(submitted.initial.systemStressGlobalMultiplier, 1, "initial stress preserved")
        equal(submitted.initial.vehicleLifespan, 100, "initial draft preserved for concurrent changes")
        equal(ADS_Config.TUTORIAL.MODE, true, "welcome can re-enable personal tips")
        equal(pauses[2], false, "setup releases single player pause")
    end
    fresh("WELCOME")
    g_currentMission.adsInitialSetup = {vehicles = {}}
    g_currentMission.missionInfo = {savegameDirectory = "existing"}
    fileExists = function() return true end
    tick()
    equal(g_currentMission.adsInitialSetup, nil, "late save path suppresses configuration for an existing world")
    tick()
    equal(ADS_WelcomeDialog.INSTANCE.canConfigure, false, "personal welcome has no fleet controls")
    equal(ADS_WelcomeDialog.INSTANCE.offerManualStart, false, "personal welcome cannot change game options")
    fresh("NEEDS_REPAIR")
    local oldEvent = ADS_InitialSetupEvent
    local offer = {id = 42, offerManualStart = true, systemStressGlobalMultiplier = 0.5}
    ADS_Config.TUTORIAL.MODE = false
    g_currentMission.adsWelcomeOffer = offer
    ADS_InitialSetupEvent = {confirm = function(received, selection)
        equal(received, offer, "reply belongs to the active server offer")
        submitted = selection
        g_currentMission.adsWelcomeOffer = nil
    end}
    menuOpen = true
    tick()
    equal(shows, 0, "admin can finish logging in before setup")
    menuOpen = false
    tick()
    local adminDialog = ADS_WelcomeDialog.INSTANCE
    equal(adminDialog.canConfigure, true, "admin can configure despite local history and disabled tips")
    equal(adminDialog.adminOfferId, 42, "dedicated information shown only for the recipient")
    equal(adminDialog.systemStressGlobalMultiplier, 0.5, "admin starts with server frequency")
    equal(adminDialog.offerManualStart, true, "server decides availability of manual starting")
    equal(#pauses, 0, "admin setup never pauses multiplayer")
    adminDialog.close = adminDialog.onClose
    adminDialog:onClickAutostart(2)
    adminDialog:onClickBack()
    equal(submitted.disableAutostart, true, "Esc sends admin edits to server")
    equal(submitted.vehicleLifespan, 100, "admin Esc confirms Standard")
    tick()
    equal(shows, 1, "no second welcome after confirmation")
    ADS_InitialSetupEvent = oldEvent
    ADS_UsedVehicles, fileExists = oldUsed, oldExists
end

-- Old dialog closures cannot disable a new mission, including reused mission objects.
for _, transition in ipairs({"unload", "newMission", "sameMission"}) do
    fresh("WELCOME")
    tick()
    local oldCallback, target = ADS_WelcomeDialog.INSTANCE.callback, ADS_WelcomeDialog.INSTANCE.callbackTarget
    if transition == "newMission" then g_currentMission = {getIsClient = function() return true end}
    else ADS_Tutorial:deleteMap() end
    if transition == "sameMission" then ADS_Tutorial:loadMap() end
    local writesBefore = saves
    oldCallback(target, true)
    equal(ADS_Config.TUTORIAL.MODE, true, "stale callback cannot change new preference: " .. transition)
    equal(saves, writesBefore, "stale callback writes nothing: " .. transition)
end

-- A missed interval is consumed, but the tip remains available at the next interval.
for _, block in ipairs({"rejected", "menu", "cooldown", "busy", "hidden"}) do
    fresh("PART_TIERS")
    ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL = 4000
    vehicle = nil
    tick(3000)
    if block == "rejected" then ADS_Hud.showNotification = function() return false end
    elseif block == "menu" then menuOpen = true
    elseif block == "busy" then hud.notificationPanel.isVisible = true
    elseif block == "hidden" then g_currentMission.hud.isVisible = false
    else ADS_Tutorial.messageDowntime = 1500 end
    tick()
    equal(ADS_Config.TUTORIAL.MESSAGES.PART_TIERS, false, block .. " general tip remains unread")
    ADS_Hud.showNotification, menuOpen = notificationApi, false
    hud.notificationPanel.isVisible, g_currentMission.hud.isVisible = false, true
    tick()
    equal(saves, 0, block .. " general tip does not replay at the first opportunity")
    tick(3000)
    equal(saves, 1, block .. " next general interval can show the tip")
end
fresh("PART_TIERS")
ADS_Tutorial.BY_THE_WAY_TIPS = {{messageId = "PART_TIERS", messageKey = "message", titleKey = "title",
    getIsEligible = function() eligibilityCalls = eligibilityCalls + 1; return true end}}
ADS_Tutorial.messageDowntime = 60000
ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL = 900000
for _ = 1, 99 do ADS_Tutorial:update(10) end
equal(eligibilityCalls, 0, "eligibility is not evaluated per frame")
ADS_Tutorial:update(10)
equal(eligibilityCalls, 1, "eligibility runs once on periodic tick")
fresh("PART_TIERS")
ADS_Tutorial.BY_THE_WAY_TIPS = {{messageId = "PART_TIERS", messageKey = "message", titleKey = "title", getIsEligible = fail}}
tick()
equal(ADS_Tutorial.isSuspended, true, "eligibility exception cannot escape game loop")
fresh("PART_TIERS")
ADS_Tutorial.BY_THE_WAY_TIPS = {{messageId = "PART_TIERS", messageKey = "message", titleKey = "title", getMessageArgs = fail}}
equal(ADS_Tutorial:showByTheWayTip(), false, "direct formatting callback failure contained")
equal(saves, 0, "failed general tip does not save progress")

-- Every observation consumes only the local opportunity, even on HUD rejection.
local function ptoEvent()
    fresh("PTO_ENGAGEMENT_SHOCK")
    vehicle.isServer = true
    local runtime = {lastPtoEngagement = {sequence = 1}}
    vehicle.spec_AdvancedDamageSystem.factorRuntime = runtime
    tick()
    runtime.lastPtoEngagement.sequence = 2
    return runtime
end
for _, block in ipairs({"menu", "hidden", "busy", "rejected", "cooldown", "missing"}) do
    local runtime = ptoEvent()
    if block == "menu" then menuOpen = true
    elseif block == "hidden" then g_currentMission.hud.isVisible = false
    elseif block == "busy" then hud.notificationPanel.isVisible = true
    elseif block == "missing" then ADS_Main.hud = nil
    elseif block == "rejected" then ADS_Hud.showNotification = function() return false end
    else ADS_Tutorial.messageDowntime = 1500 end
    tick()
    ADS_Main.hud, ADS_Hud.showNotification, menuOpen = hud, notificationApi, false
    hud.notificationPanel.isVisible, g_currentMission.hud.isVisible = false, true
    tick()
    equal(saves, 0, block .. " PTO shock never replays")
    equal(ADS_Config.TUTORIAL.MESSAGES.PTO_ENGAGEMENT_SHOCK, false, block .. " leaves PTO tip unread")
    runtime.lastPtoEngagement.sequence = 3
    tick()
    equal(saves, 1, block .. " does not suppress a new shock")
    equal(runtime.lastPtoEngagement.sequence, 3, "display never consumes server event sequence")
end
-- The first poll after a cooldown must distinguish events on either side of expiry.
for _, eventTime in ipairs({10499, 10501}) do
    local runtime = ptoEvent()
    ADS_Tutorial.messageDowntime = 500
    g_currentMission.time = 11000
    runtime.lastPtoEngagement.time = eventTime
    tick(1000)
    equal(saves, eventTime > 10500 and 1 or 0, "PTO shock time relative to cooldown: " .. eventTime)
end
ptoEvent()
g_currentMission.hud.isVisible = false
local previousVehicle = vehicle
vehicle = nil
tick()
equal(ADS_Tutorial.lastPtoEngagementShockSequence, nil, "leaving vehicle clears event baseline")
previousVehicle.spec_AdvancedDamageSystem.factorRuntime.lastPtoEngagement.sequence = 3
vehicle = previousVehicle
tick()
g_currentMission.hud.isVisible = true
tick()
equal(saves, 0, "hidden HUD cannot transfer another driver's earlier event")
ptoEvent()
g_localPlayer = {getCurrentVehicle = function() return vehicle end}
tick()
equal(saves, 0, "replacement player cannot inherit a prior event")
ptoEvent()
vehicle = nil
tick()
equal(ADS_Tutorial.vehicle, nil, "deleted/unselected vehicle reference released")
equal(saves, 0, "deleted vehicle drops the event")
ptoEvent()
ADS_Config.TUTORIAL.MODE = false
tick()
equal(ADS_Tutorial.vehicle, nil, "disabling tutorials releases selected vehicle")
ADS_Config.TUTORIAL.MODE = true
tick()
equal(saves, 0, "reenabling tutorials does not replay prior event")

-- Execute the owner's real unload callback in either listener order. Its HUD
-- pointer must not survive into the next map before that map creates a new HUD.
local mainSource = source("scripts/ADS_Main.lua")
local lampStart = assert(hudSource:find("function ADS_Hud:releasePreheatLamp()", 1, true))
local lampEnd = assert(hudSource:find("function ADS_Hud:setVehicle(", lampStart, true))
assert(compile(hudSource:sub(lampStart, lampEnd - 1), "HUD lamp cleanup"))()
ADS_Hud.releaseDashboardInstruments = function() end
local unloadStart = assert(mainSource:find("function M:deleteMap()", 1, true))
local unloadEnd = assert(mainSource:find("--                         BOOTSTRAP", unloadStart, true))
ADS_SettingsPage = {reset = function() end}
ADS_Canisters = {
    releaseAssets = function() end,
    resetFillTypeAvailability = function() end,
    resetPendingParkStates = function() end
}
ADS_UsedFluids = {reset = function() end}
ADS_ServicePointHud = {delete = function() end}
ADS_FieldDrain = {reset = function() end}
ADS_FieldFilters = {reset = function() end}
ADS_Cables = {deleteAll = function() end}
dofile("scripts/items/ADS_DrumPump.lua")
ADS_DrumPlacement = {update = function() end, reset = function() end}
ADS_DrumBung = {update = function() end, reset = function() end}
ADS_VehicleToolBox = {reset = function() end}
for _, tutorialFirst in ipairs({true, false}) do
    fresh("NEEDS_REPAIR")
    assert(compile("local M = ADS_Main; local workshopUpdateElapsed;\n"
        .. mainSource:sub(unloadStart, unloadEnd - 1), "main unload callback"))()
    local releases = 0
    hud.preheatIcon = {delete = function() releases = releases + 1 end}
    if tutorialFirst then ADS_Tutorial:deleteMap() end
    ADS_Main:deleteMap()
    equal(releases, 1, "map unload releases the preheat overlay before dropping the HUD")
    if not tutorialFirst then ADS_Tutorial:deleteMap() end
    equal(ADS_Main.hud, nil, "main unload drops old HUD in either listener order")
    equal(ADS_Config._tutorialSettingsLoaded, nil, "main unload resets local profile readiness")
    equal(ADS_Tutorial.isMapLoaded, false, "unload leaves tutorial dormant")
    local writesBeforeReload = saves
    ADS_Tutorial:loadMap()
    ADS_Config._tutorialSettingsLoaded = true
    tick()
    equal(saves, writesBeforeReload, "next map cannot consume a tip through the previous HUD")
    equal(ADS_Tutorial.isSuspended, false, "next map waits for its own HUD without errors")
end

print(string.format("ADS tutorial lifecycle: %d assertions passed", assertions))
