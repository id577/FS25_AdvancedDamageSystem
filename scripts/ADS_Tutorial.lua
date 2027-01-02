-- Hiding interaction markers offers a one-time reminder using the triggering binding.
-- Both pre-start voltage checks share the same battery hint.
-- Manual diesel cranking can precede the workshop's hard-start symptom.
-- Personal history and display decisions stay on the local client in SP/MP.
-- Remote clients use only native or already replicated data. Server-derived
-- conditions remain available to the host, without extending the wire protocol.
-- The Service Point Editor tip is part of the general rotation, even on foot.
-- Only shown messages complete learning. Sampled event sequences are baselines,
-- never a queue. Missed events and general tip intervals expire on that tick.
-- Road drag and soil entry advice requires a moving, lowered, unfolded tool.
-- Equipment advice appears on foot beside the player's own equipment. It polls
-- the modules' own registries with the tutorial timer and ends once shown. Only
-- tool box advice scans vehicles, and only while a storable item is in the hands.
-- Pump battery advice is triggered by local gun input on the FD-200 and OD-65.
-- One wrench hint covers both accessible cartons and installed controls.
-- Missing presentation waits for readiness; an unexpected failure suspends only
-- this module until the next map. Dialog callbacks cannot cross map sessions.
-- Host setup and a dedicated server's targeted admin offer are independent
-- of personal tutorial progress. The server alone can finalize either.
-- Wear settings and the stress multiplier are independent choices.
ADS_Tutorial = ADS_Tutorial or {}

local M = ADS_Tutorial

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.INITIAL_MESSAGE_DOWNTIME = ADS_Config.TUTORIAL.INITIAL_MESSAGE_DELAY
M.DOWNTIME_AFTER_MESSAGE = 60000
local NOTIFICATION_UNAVAILABLE = {}
-- An explicit allowlist prevents new server-derived hints from silently
-- becoming available on remote clients. General tips need no vehicle state.
local CLIENT_VEHICLE_MESSAGES = {
    NEEDS_REPAIR = true, LEASED_VEHICLE = true, HOT_WEATHER = true, WET_WEATHER = true,
    RAD_OR_INTAKE_CLOGGED = true, NEEDS_LUBRICATION = true,
    THROTTLE_CONTROL = true, ENGINE_OVERHEAT = true, COLD_ENGINE = true, COLD_START = true,
    ENGINE_OVERLOAD = true, CVT_OVERHEAT = true, CHASSIS_VIBRATION = true,
    BATTERY_LOW = true, HARD_START = true, CRITICAL_FAILURE = true,
    MOTOR_OIL_LEVEL = true, MOTOR_OIL_QUALITY = true,
    TRANSMISSION_HYDRAULIC_OIL_LEVEL = true, TRANSMISSION_HYDRAULIC_OIL_QUALITY = true,
    HYDRAULIC_OIL_LEVEL = true, HYDRAULIC_OIL_QUALITY = true,
    SEPARATE_HYDRAULIC_OIL = true, HYDRAULIC_OIL_OVERHEAT = true,
    COOLANT_LEVEL = true, COOLANT_QUALITY = true,
    LOW_FUEL = true, FUEL_FILTER_RESTRICTION = true, IDLE_DEPOSIT = true,
    IMPLEMENT_NEEDS_LUBRICATION = true,
    IMPLEMENT_LOOSE_FASTENERS = true
}
local function formatTutorialNumber(value)
    local number = tonumber(value) or 0
    number = math.floor(number * 10 + 0.5) / 10

    if number == math.floor(number) then
        return string.format("%d", number)
    end

    return string.format("%.1f", number)
end

-- Add entries as { messageId = "...", messageKey = "...", titleKey = "...",
-- getMessageArgs = function() return {...} end, getIsEligible = function() return true end }
-- when their l10n keys exist.
M.BY_THE_WAY_TIPS = {
    {
        messageId = "IDLE_AND_DOWNTIME",
        messageKey = "ads_tutorial_idle_and_downtime_message",
        titleKey = "ads_tutorial_idle_and_downtime_title"
    },
    {
        messageId = "SERVICE_INTERVAL",
        messageKey = "ads_tutorial_service_interval_message",
        titleKey = "ads_tutorial_service_interval_title",
        getMessageArgs = function()
            return {formatTutorialNumber(ADS_Config.getConsumablesWearIntervalHours())}
        end
    },
    {
        messageId = "SELF_SERVICE",
        messageKey = "ads_tutorial_self_service_message",
        titleKey = "ads_tutorial_self_service_title"
    },
    {
        messageId = "SERVICE_POINT_EDITOR",
        messageKey = "ads_tutorial_service_point_editor_message",
        titleKey = "ads_pointEditor_title"
    },
    {
        messageId = "CONSUMABLES_WEAR",
        messageKey = "ads_tutorial_consumables_wear_message",
        titleKey = "ads_tutorial_consumables_wear_title"
    },
    {
        messageId = "GREASE_SELECTION",
        messageKey = "ads_tutorial_grease_selection_message",
        titleKey = "ads_tutorial_grease_selection_title"
    },
    {
        messageId = "PART_TIERS",
        messageKey = "ads_tutorial_part_tiers_message",
        titleKey = "ads_tutorial_part_tiers_title"
    },
    {
        messageId = "CONSUMABLE_TIERS",
        messageKey = "ads_tutorial_consumable_tiers_message",
        titleKey = "ads_tutorial_consumable_tiers_title"
    },
    {
        messageId = "RELIABILITY_AND_MAINTAINABILITY",
        messageKey = "ads_tutorial_reliability_and_maintainability_message",
        titleKey = "ads_tutorial_reliability_and_maintainability_title"
    },
    {
        messageId = "WARRANTY",
        messageKey = "ads_tutorial_warranty_message",
        titleKey = "ads_tutorial_warranty_title",
        getIsEligible = function()
            return ADS_Config.MAINTENANCE.WARRANTY.ENABLED ~= false
        end,
        getMessageArgs = function()
            local months, operatingHours = ADS_Warranty.getFactoryWarrantyLimits()
            return {formatTutorialNumber(months), formatTutorialNumber(operatingHours)}
        end
    }
}

-- ==========================================================
--                         STATE INITIALIZATION
-- ==========================================================

local function clearVehicleTracking(self)
    self.vehicle = nil
    self.lastPtoEngagementShockSequence = nil
    self.implementEntryShockSequences = nil
    self.implementStoneImpactSequences = nil
end

local function initializeState(self, isMapLoaded)
    clearVehicleTracking(self)
    self.player = nil
    self.timer = 0
    self.messageDowntime = M.INITIAL_MESSAGE_DOWNTIME
    self.windowOpenedAt = nil
    self.byTheWayTimer = 0
    self.isMapLoaded = isMapLoaded
    self.welcomeOpen = false
    self.sessionToken = {}
    self.isSuspended = false
end

function M:loadMap()
    initializeState(self, true)
end

function M:deleteMap()
    initializeState(self, false)
end

local function isMenuOpen()
    return g_gui ~= nil and g_gui.getIsGuiVisible ~= nil and g_gui:getIsGuiVisible()
end

local function suspendAfterError(self, detail)
    if self.isSuspended then return end
    self.isSuspended = true
    local setup = g_currentMission ~= nil and g_currentMission.adsInitialSetup or nil
    if setup ~= nil and not setup.dedicated then g_currentMission.adsInitialSetup = nil end
    clearVehicleTracking(self)
    self.player = nil
    local message = "[ADS_TUTORIAL] Tutorial disabled for this map after an error: "
        .. (type(detail) == "string" and detail or "unknown failure")
    -- Logging must not let a failed optional subsystem escape into the game loop.
    if Logging ~= nil and Logging.warning ~= nil then
        pcall(Logging.warning, "%s", message)
    else
        pcall(print, message)
    end
end

local function runProtected(self, action, ...)
    if not self.isMapLoaded or self.isSuspended then return false end
    local ok, result = pcall(action, self, ...)
    if not ok then
        if result ~= NOTIFICATION_UNAVAILABLE then suspendAfterError(self, result) end
        return false
    end
    return result
end

local function isPresentationReady()
    return ADS_Config._tutorialSettingsLoaded == true
        and (ADS_Utils == nil or ADS_Utils.isHeadlessServer == nil or not ADS_Utils.isHeadlessServer())
        and g_currentMission ~= nil and g_currentMission.getIsClient ~= nil
        and g_currentMission:getIsClient() and g_localPlayer ~= nil
        and g_gui ~= nil and g_gui.getIsGuiVisible ~= nil
        and g_i18n ~= nil and g_i18n.getText ~= nil
end

local function isNotificationReady(requireVisible)
    local hud = ADS_Main ~= nil and ADS_Main.hud or nil
    local mission = g_currentMission
    -- ADS_Hud.draw skips all notifications while the native HUD is hidden.
    return mission ~= nil and mission.hud ~= nil
        and (requireVisible == false or mission.hud.isVisible == true)
        and ADS_Hud ~= nil and type(ADS_Hud.showNotification) == "function"
        and hud ~= nil and type(hud.setNotification) == "function" and hud.notificationPanel ~= nil
        and (requireVisible == false or hud.notificationPanel.isVisible ~= true)
end

-- ==========================================================
--                         MESSAGE DISPLAY
-- ==========================================================

local function finishTutorialMessage(self)
    self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE
    ADS_Config.saveTutorialSettings()
end

local function showTutorialNotification(...)
    -- Rejection leaves history untouched. Only a new eligible observation can try again.
    if not isNotificationReady() or ADS_Hud.showNotification(...) ~= true then
        error(NOTIFICATION_UNAVAILABLE, 0)
    end
end

local function getWelcomeOptions(canConfigure)
    return {
        canConfigure = canConfigure,
        vehicleLifespan = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN,
        consumablesWearMultiplier = ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER,
        systemStressGlobalMultiplier = ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER,
        offerManualStart = canConfigure and ADS_UsedVehicles.canOfferManualStart(),
        tipsEnabled = ADS_Config.TUTORIAL.MODE
    }
end

-- A console preview has no completion callback, so even Start discards the draft.
function M:previewWelcome()
    if not self.isMapLoaded or self.welcomeOpen or not isPresentationReady() or isMenuOpen()
            or g_currentMission.adsInitialSetup ~= nil or g_currentMission.adsWelcomeOffer ~= nil then return false end
    local options = getWelcomeOptions(false)
    options.canConfigure, options.offerManualStart = true, true
    return ADS_WelcomeDialog.show(nil, nil, options)
end

local function showWelcome(self, doPause, downtime)
    local mission = g_currentMission
    local setup = mission ~= nil and mission.adsInitialSetup or nil
    local offer = mission ~= nil and mission.adsWelcomeOffer or nil
    if self.welcomeOpen or not isPresentationReady() or (setup == nil and offer == nil and not isNotificationReady()) or isMenuOpen()
        or ADS_WelcomeDialog == nil or ADS_WelcomeDialog.show == nil then
        return false
    end
    local options = getWelcomeOptions(setup ~= nil)
    if offer ~= nil then
        options.canConfigure, options.adminOfferId = true, offer.id
        options.offerManualStart = offer.offerManualStart
        options.systemStressGlobalMultiplier = offer.systemStressGlobalMultiplier
    end
    doPause = doPause == true and mission.missionDynamicInfo ~= nil
        and mission.missionDynamicInfo.isMultiplayer == false
    local sessionToken = self.sessionToken
    local function setPause(paused)
        if mission.setManualPause ~= nil then
            mission:setManualPause(paused)
        elseif paused and mission.pauseGame ~= nil then
            mission:pauseGame()
        elseif not paused and mission.tryUnpauseGame ~= nil then
            mission:tryUnpauseGame()
        end
    end
    if doPause then
        setPause(true)
    end

    self.welcomeOpen = true
    local ok, shown = pcall(ADS_WelcomeDialog.show, function(_, disableTutorial, selection)
        if not self.isMapLoaded or self.sessionToken ~= sessionToken or g_currentMission ~= mission then return end
        self.welcomeOpen = false
        local callbackOk, detail = pcall(function()
            if doPause then setPause(false) end
            if offer ~= nil then
                ADS_InitialSetupEvent.confirm(offer, selection)
            elseif setup ~= nil then
                ADS_UsedVehicles.finishInitialSetup(setup, selection, options)
            end
            local tipsEnabled = not disableTutorial
            if disableTutorial ~= nil and tipsEnabled ~= ADS_Config.TUTORIAL.MODE then
                ADS_Config.setTutorialMode(tipsEnabled)
            end
        end)
        if not callbackOk then suspendAfterError(self, detail) end
    end, self, options)
    if not ok or shown ~= true then
        self.welcomeOpen = false
        if doPause then setPause(false) end
        if not ok then error(shown, 0) end
        return false
    end
    -- Welcome must not shorten the startup delay for gameplay hints.
    self.messageDowntime = math.max(self.messageDowntime, tonumber(downtime) or 0)
    ADS_Config.TUTORIAL.MESSAGES.WELCOME = true
    ADS_Config.saveTutorialSettings()
    return true
end

function M:showWelcome(doPause, downtime)
    return runProtected(self, showWelcome, doPause, downtime)
end

local function isByTheWayTip(tip)
    return type(tip) == "table"
        and type(tip.messageId) == "string"
        and type(tip.messageKey) == "string"
        and type(tip.titleKey) == "string"
        and (tip.getMessageArgs == nil or type(tip.getMessageArgs) == "function")
        and (tip.getIsEligible == nil or type(tip.getIsEligible) == "function")
end

local function isUnshownByTheWayTip(tip, messages)
    return isByTheWayTip(tip) and messages[tip.messageId] == false
        and (tip.getIsEligible == nil or tip.getIsEligible())
end

local function getUnshownByTheWayTips()
    local unshownTips = {}
    local messages = ADS_Config.TUTORIAL.MESSAGES or {}
    local tips = M.BY_THE_WAY_TIPS

    if type(tips) ~= "table" then
        return unshownTips
    end

    for _, tip in ipairs(tips) do
        if isUnshownByTheWayTip(tip, messages) then
            table.insert(unshownTips, tip)
        end
    end

    return unshownTips
end

local function hasUnshownByTheWayTip()
    local messages = ADS_Config.TUTORIAL.MESSAGES or {}
    local tips = M.BY_THE_WAY_TIPS

    if type(tips) ~= "table" then
        return false
    end

    for _, tip in ipairs(tips) do
        if isUnshownByTheWayTip(tip, messages) then
            return true
        end
    end

    return false
end

local function canShowTipNow(self)
    return ADS_Config.TUTORIAL.MODE and ADS_Config.TUTORIAL.MESSAGES.WELCOME
        and self.messageDowntime <= 0 and isPresentationReady() and isNotificationReady() and not isMenuOpen()
end

local function showByTheWayTip(self)
    if not canShowTipNow(self) then
        return false
    end

    local unshownTips = getUnshownByTheWayTips()
    if #unshownTips == 0 then
        return false
    end

    local selectedTip = unshownTips[math.random(1, #unshownTips)]
    local message = g_i18n:getText(selectedTip.messageKey)

    if selectedTip.getMessageArgs ~= nil then
        message = string.format(message, unpack(selectedTip.getMessageArgs()))
    end

    showTutorialNotification(
        message,
        0,
        g_i18n:getText(selectedTip.titleKey),
        true
    )
    ADS_Config.TUTORIAL.MESSAGES[selectedTip.messageId] = true
    finishTutorialMessage(self)
    return true
end

function M:showByTheWayTip()
    return runProtected(self, showByTheWayTip)
end

-- ==========================================================
--                         VEHICLE TRACKING
-- ==========================================================

local function collectAttachedSupportedImplements(vehicle)
    local result = {}
    if vehicle == nil or ADS_ImplementState == nil or ADS_ImplementState.isSupportedImplement == nil then
        return result
    end

    local visited = {}
    local function walk(object)
        if object == nil or visited[object] then
            return
        end
        visited[object] = true

        local attached = object.getAttachedImplements ~= nil and object:getAttachedImplements()
            or (object.spec_attacherJoints ~= nil and object.spec_attacherJoints.attachedImplements or nil)
        for _, implementData in pairs(attached or {}) do
            local child = implementData ~= nil and implementData.object or nil
            if child ~= nil then
                local isUEYItem = AdvancedDamageSystem ~= nil
                    and AdvancedDamageSystem.getUEYItem ~= nil
                    and AdvancedDamageSystem.getUEYItem(child) ~= nil
                if child ~= vehicle and not isUEYItem and ADS_ImplementState.isSupportedImplement(child)
                    and (ADS_Headers == nil or ADS_Headers.getProfile(child) == nil
                        or ADS_Headers.getCombine(child) == vehicle) then
                    result[#result + 1] = child
                end
                walk(child)
            end
        end
    end

    walk(vehicle)
    return result
end

-- A raised tool can strike the road and incur wear without the driver
-- having left it lowered. Filter the advice only, never the wear factor.
local function isMovingInWorkPosition(implement)
    local spec = implement.spec_AdvancedDamageSystemImplement
    local hitch = spec and spec.hitchContext
    local state = spec and spec.operatingState
    return hitch ~= nil and hitch.isLowered == true
        and state ~= nil and state.isMoving == true
        -- The driver may already have lifted the tool since the last sample.
        and (implement.getIsLowered == nil or implement:getIsLowered(false) == true)
        and (implement.getIsUnfolded == nil or implement:getIsUnfolded() ~= false)
end

local function findImplementWithFactor(implements, factorId, threshold, isEligible)
    if ADS_Factors == nil or ADS_Factors.get == nil then
        return nil
    end

    for _, impl in ipairs(implements or {}) do
        if impl.isServer == true and (tonumber(ADS_Factors.get(impl, factorId)) or 0) >= threshold
            and (isEligible == nil or isEligible(impl)) then
            return impl
        end
    end
    return nil
end

local function findImplementNeedingLubrication(implements, threshold)
    if ADS_Consumables == nil or ADS_Consumables.getLowestSupportedLubricationLevel == nil then
        return nil
    end

    for _, impl in ipairs(implements or {}) do
        local level, hasPoint = ADS_Consumables.getLowestSupportedLubricationLevel(impl)
        if hasPoint and level <= threshold then
            return impl
        end
    end
    return nil
end

local function findImplementWithLooseFasteners(implements, threshold)
    if ADS_Consumables == nil or ADS_Consumables.getConsumableState == nil
        or ADS_Consumables.isConsumableApplicable == nil then
        return nil
    end

    local key = ADS_Consumables.IMPLEMENT_FASTENERS_KEY or "implementFasteners"
    for _, impl in ipairs(implements or {}) do
        if ADS_Consumables.isConsumableApplicable(impl, key) then
            local state = ADS_Consumables.getConsumableState(impl, key)
            local level = tonumber(state ~= nil and state.level or nil)
            if level ~= nil and level <= threshold then
                return impl
            end
        end
    end
    return nil
end

local function isSowing(capabilities, state)
    return capabilities.seeding ~= nil and state.sowingAreaActive == true
end

local function isMowing(capabilities, state)
    return capabilities.mower ~= nil and (tonumber(state.mowerLoad) or 0) > 0
end

local function isHarvesting(capabilities, state)
    return capabilities.header ~= nil and (tonumber(state.headerHarvestLoad) or 0) > 0
end

local function findWorkingImplement(implements, isWorking)
    for _, implement in ipairs(implements or {}) do
        local spec = implement.spec_AdvancedDamageSystemImplement
        if spec ~= nil and spec.implementCapabilities ~= nil and spec.operatingState ~= nil
            and isWorking(spec.implementCapabilities, spec.operatingState) then
            return implement
        end
    end
    return nil
end

local function updateVehicleObservations(self, previousVehicle, earliestEventTime)
    if self.vehicle == nil or self.vehicle.isServer ~= true then
        self.lastPtoEngagementShockSequence = nil
        self.implementEntryShockSequences = nil
        self.implementStoneImpactSequences = nil
        return
    end

    local runtime = self.vehicle.spec_AdvancedDamageSystem.factorRuntime
    local engagement = runtime and runtime.lastPtoEngagement
    local sequence = engagement and tonumber(engagement.sequence) or 0
    local previousSequence = self.lastPtoEngagementShockSequence
    local freshPtoShock = self.vehicle == previousVehicle and previousSequence ~= nil and sequence > previousSequence
        and (engagement.time == nil or engagement.time >= earliestEventTime)
        and (engagement.intensity == nil or engagement.intensity > 0)
    self.lastPtoEngagementShockSequence = sequence

    if self.vehicle ~= previousVehicle or self.implementEntryShockSequences == nil then
        self.implementEntryShockSequences = {}
        self.implementStoneImpactSequences = {}
    end

    local freshEntryShock, freshStoneImpact = false, false
    local attachedImplements = collectAttachedSupportedImplements(self.vehicle)
    local seen = {}
    for _, implement in ipairs(attachedImplements) do
        seen[implement] = true
        local implSpec = implement.spec_AdvancedDamageSystemImplement
        local implRuntime = implSpec ~= nil and implSpec.factorRuntime or nil

        local entryShock = implRuntime ~= nil and implRuntime.lastEntryShock or nil
        local entrySeq = entryShock ~= nil and (tonumber(entryShock.sequence) or 0) or 0
        local prevEntrySeq = self.implementEntryShockSequences[implement]
        if prevEntrySeq ~= nil and entrySeq > prevEntrySeq
            and (entryShock.time == nil or entryShock.time >= earliestEventTime)
            and (tonumber(entryShock.intensity) or 0) >= 0.65
            and isMovingInWorkPosition(implement) and implSpec.operatingState.hasWorkContact == true then
            freshEntryShock = true
        end
        self.implementEntryShockSequences[implement] = entrySeq

        local stoneImpact = implRuntime ~= nil and implRuntime.lastStoneImpact or nil
        local stoneSeq = stoneImpact ~= nil and (tonumber(stoneImpact.sequence) or 0) or 0
        local prevStoneSeq = self.implementStoneImpactSequences[implement]
        if prevStoneSeq ~= nil and stoneSeq > prevStoneSeq
            and (stoneImpact.time == nil or stoneImpact.time >= earliestEventTime)
            and (tonumber(stoneImpact.intensity) or 0) > 0 then
            freshStoneImpact = true
        end
        self.implementStoneImpactSequences[implement] = stoneSeq
    end

    for impl in pairs(self.implementEntryShockSequences) do
        if not seen[impl] then
            self.implementEntryShockSequences[impl] = nil
        end
    end
    for impl in pairs(self.implementStoneImpactSequences) do
        if not seen[impl] then
            self.implementStoneImpactSequences[impl] = nil
        end
    end
    return freshPtoShock, freshEntryShock, freshStoneImpact, attachedImplements
end

local function isStarterIdle(vehicle)
    if MotorState == nil or MotorState.OFF == nil or vehicle.getMotorState == nil
        or vehicle:getMotorState() ~= MotorState.OFF
        or ADS_VehiclePerformance == nil or ADS_VehiclePerformance.getEffectRuntime == nil then
        return false
    end
    -- ADS can delay the native start while a replicated effect cranks the
    -- starter. The native OFF state alone would misidentify that delay as idle.
    for _, effectId in ipairs({"ENGINE_HARD_START_MODIFIER", "ENGINE_FAILURE"}) do
        local runtime = ADS_VehiclePerformance.getEffectRuntime(vehicle, effectId)
        if runtime ~= nil and (runtime.status == "CRANKING" or runtime.status == "PASSED") then
            return false
        end
    end
    return true
end

function M:getADSVehicle()
    self.vehicle = nil

    local player = g_localPlayer
    if player == nil or player.getCurrentVehicle == nil then
        return
    end

    local vehicle = player:getCurrentVehicle()
    local isUEYItem = vehicle ~= nil
        and AdvancedDamageSystem ~= nil
        and AdvancedDamageSystem.getUEYItem ~= nil
        and AdvancedDamageSystem.getUEYItem(vehicle) ~= nil

    if vehicle ~= nil
            and vehicle.spec_AdvancedDamageSystem ~= nil
            and vehicle.getIsADSExcluded ~= nil
            and not vehicle:getIsADSExcluded()
            and not isUEYItem then
        self.vehicle = vehicle
    end
end

-- ==========================================================
--                         EQUIPMENT NEARBY
-- ==========================================================

local EQUIPMENT_DISTANCE = 3.0
local STATION_DISTANCE = 5.0

local function isOwnObject(object, player)
    return object.isDeleted ~= true and object.isDeleting ~= true
        and object.rootNode ~= nil and object.rootNode ~= 0
        and player.farmId ~= nil and player.farmId ~= 0
        and object.getOwnerFarmId ~= nil and object:getOwnerFarmId() == player.farmId
        -- Items stored in a tool box or locker stay in the world, hidden.
        and (ADS_Canisters == nil or ADS_Canisters.isParked == nil or not ADS_Canisters.isParked(object))
end

local function isOwnObjectNearby(registry, player, distance, isEligible)
    if registry == nil then return false end
    local x, y, z = getWorldTranslation(player.rootNode)
    for object in pairs(registry) do
        if isOwnObject(object, player) and (isEligible == nil or isEligible(object)) then
            local ox, oy, oz = getWorldTranslation(object.rootNode)
            if (ox - x) ^ 2 + (oy - y) ^ 2 + (oz - z) ^ 2 <= distance ^ 2 then return true end
        end
    end
    return false
end

local function canPlugIn(appliance)
    return ADS_MainsCord.getOutlet(appliance) == nil and ADS_MainsCord.getHolder(appliance) == nil
end

local function isInstalledEquipmentNearby(player)
    if ADS_WallMount == nil then return false end
    for item in pairs(ADS_WallMount.instances) do
        -- Use the control height, including the separate thermostat on the W60.
        local node = ADS_WallMount.getAccessibleMountNode(item, player, EQUIPMENT_DISTANCE)
        if node and ADS_WallMount.canSeeControl(item, player, node) then return true end
    end
    return false
end

local function isEquipmentBoxNearby(player)
    if ADS_WallMount == nil or ADS_WallMount.packages == nil then return false end
    for box in pairs(ADS_WallMount.packages) do
        if box.adsHeaterDelivery ~= nil and ADS_HeaterDelivery.getTutorialControlNode(box, player) then
            return true
        end
        if box.adsInstallationBox ~= nil and ADS_InstallationBox.getTutorialControlNode(box, player) then
            return true
        end
    end
    return false
end

-- The drum registry also lists canisters and parts pallets.
local function holdsDrums(pallet)
    return ADS_BarrelPallet.getDrums(pallet) ~= nil
end

local function isVehicleToolBoxNearby(player)
    local item, _, mode = ADS_VehicleToolBox.getHeldItem(player)
    if item == nil or mode == "tool" or ADS_VehicleToolBox.getItemKind(item, nil, player) == nil then return false end
    local vehicleSystem = g_currentMission.vehicleSystem
    local x, y, z = getWorldTranslation(player.rootNode)
    for _, vehicle in ipairs(vehicleSystem ~= nil and vehicleSystem.vehicles or {}) do
        if ADS_VehicleToolBox.isEligible(vehicle) and isOwnObject(vehicle, player) then
            local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
            if distance ~= nil and distance <= EQUIPMENT_DISTANCE
                and ADS_VehicleToolBox.getItemKind(item, vehicle, player) ~= nil then
                return true
            end
        end
    end
    return false
end

local function getWorkshopStations()
    return ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.getWorkshopStations ~= nil
        and ADS_FieldServiceSkid.getWorkshopStations() or nil
end

local MOBILE_WORKSHOP_MESSAGE = {
    messageId = "MOBILE_WORKSHOP",
    textKey = "ads_tutorial_mobile_workshop",
    isRelevant = function(player)
        return isOwnObjectNearby(getWorkshopStations(), player, STATION_DISTANCE)
    end
}

-- One-time advice about equipment without any vehicle state.
local EQUIPMENT_MESSAGES = {
    {
        messageId = "TOOL_STORAGE",
        textKey = "ads_tutorial_tool_storage",
        isRelevant = function(player)
            return ADS_VehicleToolBox ~= nil and isVehicleToolBoxNearby(player)
        end
    },
    MOBILE_WORKSHOP_MESSAGE,
    {
        messageId = "WASTE_OIL_GENERATOR",
        textKey = "ads_tutorial_wo8",
        isRelevant = function(player)
            return (ADS_WasteOilGenerator and isOwnObjectNearby(ADS_WasteOilGenerator.instances, player, EQUIPMENT_DISTANCE))
                or (ADS_WasteOilDelivery and isOwnObjectNearby(ADS_WasteOilDelivery.packages, player, EQUIPMENT_DISTANCE))
        end
    },
    {
        messageId = "EQUIPMENT_MOUNTING",
        textKey = "ads_tutorial_equipment_mounting",
        isRelevant = function(player)
            return isEquipmentBoxNearby(player) or isInstalledEquipmentNearby(player)
        end
    },
    {
        messageId = "EQUIPMENT_POWER",
        textKey = "ads_tutorial_equipment_power",
        isRelevant = function(player)
            return ADS_MainsCord ~= nil and ADS_MainsCord.isPowerRequired()
                and isOwnObjectNearby(ADS_MainsCord.appliances, player, EQUIPMENT_DISTANCE, canPlugIn)
        end
    },
    {
        messageId = "DRUMS_AND_CANISTERS",
        textKey = "ads_tutorial_drums_and_canisters",
        isRelevant = function(player)
            return ADS_OilBarrels ~= nil and ADS_BarrelPallet ~= nil
                and isOwnObjectNearby(ADS_OilBarrels.pallets, player, EQUIPMENT_DISTANCE, holdsDrums)
        end
    }
}

local function showEquipmentMessage(self, entry)
    local message = g_i18n:getText(entry.textKey .. "_message")
    if entry.messageId == "MOBILE_WORKSHOP" then
        message = string.format(message, ADS_Units.format(ADS_Config.FIELD_SERVICE_SKID.WORKSHOP_RADIUS, "m"))
    elseif entry.messageId == "EQUIPMENT_MOUNTING" then
        message = string.format(message, g_i18n:getText("ads_wallMount_pack"))
    elseif entry.messageId == "EQUIPMENT_POWER" then
        message = string.format(message, ADS_Units.format(ADS_Config.HAND_TOOLS.MAINS_CORD.CABLE_LENGTH_M, "m"))
    elseif entry.messageId == "DRUMS_AND_CANISTERS" then
        message = string.format(message, ADS_Units.format(ADS_Config.HAND_TOOLS.DRUM_HAND.MAX_MASS_KG, "kg"))
    end
    showTutorialNotification(message, 0,
        g_i18n:getText(entry.textKey .. "_title"), true)
    ADS_Config.TUTORIAL.MESSAGES[entry.messageId] = true
    finishTutorialMessage(self)
end

local function updateEquipmentMessages(self)
    local player, messages = g_localPlayer, ADS_Config.TUTORIAL.MESSAGES
    if player.getCurrentVehicle == nil then return end
    local vehicle = player:getCurrentVehicle()
    if vehicle ~= nil then
        -- The Daily is also explained from its seat.
        local stations = messages.MOBILE_WORKSHOP == false and getWorkshopStations() or nil
        if stations ~= nil and stations[vehicle] and isOwnObject(vehicle, player) then
            showEquipmentMessage(self, MOBILE_WORKSHOP_MESSAGE)
        end
        return
    end
    if player.rootNode == nil or player.rootNode == 0 then return end
    for _, entry in ipairs(EQUIPMENT_MESSAGES) do
        if messages[entry.messageId] == false and entry.isRelevant(player) then
            showEquipmentMessage(self, entry)
            return
        end
    end
end

-- ==========================================================
--                         TUTORIAL UPDATE
-- ==========================================================

local function getServicePointsShortcut(binding)
    local axes = binding and binding.axisNames
    if axes == nil or #axes == 0 then return "Shift+R" end
    local keys = {}
    for i, axis in ipairs(axes) do
        if axis:sub(1, 4) ~= "KEY_" then
            return g_i18n:getText("input_ADS_TOGGLE_SERVICE_POINTS")
        end
        local key = Input and Input[axis]
        local name = key and KeyboardHelper and KeyboardHelper.getDisplayKeyName
            and KeyboardHelper.getDisplayKeyName(key)
        keys[i] = name or (axis == "KEY_lshift" and "Shift" or axis:sub(5):upper())
    end
    return table.concat(keys, "+")
end

local function onServicePointsHidden(self, binding)
    local messages = ADS_Config.TUTORIAL.MESSAGES
    if messages.SERVICE_POINTS_HIDDEN ~= false or not canShowTipNow(self) then return end

    local message = string.format(g_i18n:getText("ads_tutorial_service_points_hidden_message"),
        getServicePointsShortcut(binding))
    showTutorialNotification(message, 0, g_i18n:getText("ads_tutorial_service_points_hidden_title"), true)
    messages.SERVICE_POINTS_HIDDEN = true
    finishTutorialMessage(self)
end

function M:onServicePointsHidden(binding)
    return runProtected(self, onServicePointsHidden, binding)
end

local function onDispenserBatteryInteraction(self, trolley)
    local messages = ADS_Config.TUTORIAL.MESSAGES
    if messages.DISPENSER_BATTERY ~= false or not canShowTipNow(self)
        or ADS_MainsCord == nil or not ADS_MainsCord.isPowerRequired()
        or trolley == nil or ADS_OilBarrels == nil then
        return
    end

    local spec = trolley[ADS_OilBarrels.DISPENSER_SPEC]
    if spec == nil or spec.chargeAh == nil then return end

    showTutorialNotification(g_i18n:getText("ads_tutorial_dispenser_battery_message"), 0,
        g_i18n:getText("ads_tutorial_dispenser_battery_title"), true)
    messages.DISPENSER_BATTERY = true
    finishTutorialMessage(self)
end

function M:onDispenserBatteryInteraction(trolley)
    return runProtected(self, onDispenserBatteryInteraction, trolley)
end

local function onDrainCartBatteryInteraction(self, cart)
    local messages = ADS_Config.TUTORIAL.MESSAGES
    if messages.DRAIN_CART_BATTERY ~= false or not canShowTipNow(self)
        or ADS_MainsCord == nil or not ADS_MainsCord.isPowerRequired()
        or cart == nil or ADS_PumpBattery == nil or ADS_PumpBattery.getSpec(cart) == nil then
        return
    end

    showTutorialNotification(g_i18n:getText("ads_tutorial_drain_cart_battery_message"), 0,
        g_i18n:getText("ads_tutorial_drain_cart_battery_title"), true)
    messages.DRAIN_CART_BATTERY = true
    finishTutorialMessage(self)
end

function M:onDrainCartBatteryInteraction(cart)
    return runProtected(self, onDrainCartBatteryInteraction, cart)
end

local function showThrottleTip(self)
    showTutorialNotification(g_i18n:getText("ads_tutorial_throttle_control_message"), 0,
        g_i18n:getText("ads_tutorial_throttle_control_title"), true)
    ADS_Config.TUTORIAL.MESSAGES.THROTTLE_CONTROL = true
    finishTutorialMessage(self)
end

-- A wheel step is a local input edge, not a persistent pedal-limit condition.
local function onThrottleAdjustment(self, vehicle)
    if ADS_Config.TUTORIAL.MESSAGES.THROTTLE_CONTROL ~= false or not canShowTipNow(self)
        or vehicle == nil or g_localPlayer.getCurrentVehicle == nil or g_localPlayer:getCurrentVehicle() ~= vehicle
        or vehicle:getIsADSExcluded() or (AdvancedDamageSystem.getUEYItem ~= nil
            and AdvancedDamageSystem.getUEYItem(vehicle) ~= nil) then
        return
    end
    showThrottleTip(self)
end

function M:onThrottleAdjustment(vehicle)
    return runProtected(self, onThrottleAdjustment, vehicle)
end

local function updateTutorial(self, dt)
    local mission = g_currentMission
    local isLocalClient = mission ~= nil and mission.getIsClient ~= nil and mission:getIsClient()

    -- One setup per new save even if this player already dismissed all tips
    -- on another map. The server has already initialized usable defaults.
    if isLocalClient and (mission.adsInitialSetup ~= nil or mission.adsWelcomeOffer ~= nil) then
        if mission.adsInitialSetup ~= nil and mission.adsInitialSetup.dedicated then return end
        if self.welcomeOpen then return end
        self.timer = self.timer + dt
        if self.timer >= ADS_Config.TUTORIAL.UPDATE_DELAY then
            self.timer = self.timer % ADS_Config.TUTORIAL.UPDATE_DELAY
            if not isPresentationReady() or isMenuOpen() then return end
            -- When loadMap ran before missionInfo, the save path is only
            -- known now. Never recreate a setup cancelled by a restored fleet.
            if mission.adsWelcomeOffer == nil and ADS_Config.isFirstSetup() == false then
                mission.adsInitialSetup = nil
            else
                showWelcome(self, true, 5000)
            end
        end
        return
    end

    if not ADS_Config.TUTORIAL.MODE or not isLocalClient or g_localPlayer == nil then
        clearVehicleTracking(self)
        self.player = nil
        self.timer = 0
        self.byTheWayTimer = 0
        return
    end

    if not isPresentationReady() then
        clearVehicleTracking(self)
        return
    end
    if self.player ~= g_localPlayer then
        clearVehicleTracking(self)
        self.player = g_localPlayer
    end

    local messagedData = ADS_Config.TUTORIAL.MESSAGES
    self.timer = self.timer + dt
    if self.messageDowntime > 0 then
        -- An event can arrive just before the cooldown ends, between two polls.
        local remaining = self.messageDowntime - dt
        if remaining <= 0 then self.windowOpenedAt = (mission.time or g_time or 0) + remaining end
        self.messageDowntime = math.max(remaining, 0)
    end
    self.byTheWayTimer = self.byTheWayTimer + dt

    if self.timer < ADS_Config.TUTORIAL.UPDATE_DELAY then return end
    self.timer = self.timer % ADS_Config.TUTORIAL.UPDATE_DELAY

    local now = mission.time or g_time or 0
    local earliestEventTime = math.max(now - ADS_Config.TUTORIAL.UPDATE_DELAY, self.windowOpenedAt or 0)
    local interval = tonumber(ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL) or 0
    local generalTipDue = interval > 0 and self.byTheWayTimer >= interval
    if generalTipDue then
        self.byTheWayTimer = self.byTheWayTimer % interval
        generalTipDue = now - self.byTheWayTimer >= earliestEventTime
    elseif interval <= 0 then
        self.byTheWayTimer = 0
    end

    if not isNotificationReady(false) then
        clearVehicleTracking(self)
        return
    end
    if not hasUnshownByTheWayTip() then
        self.byTheWayTimer = 0
        generalTipDue = false
    end

    -- Advance baselines even while blocked. Only this tick can use the results.
    local previousVehicle = self.vehicle
    self:getADSVehicle()
    local freshPtoShock, freshEntryShock, freshStoneImpact, observedImplements =
        updateVehicleObservations(self, previousVehicle, earliestEventTime)
    if isMenuOpen() or not isNotificationReady() then return end

    if not messagedData.WELCOME then
        showWelcome(self, false, 5000)
        return
    end

    local spec = self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem or nil

    if self.messageDowntime <= 0 then updateEquipmentMessages(self) end

    if self.messageDowntime <= 0 then

        -- ----------------------------------------------------------
        --                         VEHICLE MESSAGES
        -- ----------------------------------------------------------
        if self.vehicle ~= nil and spec ~= nil
            and self.vehicle.getIsMotorStarted ~= nil and self.vehicle.getLastSpeed ~= nil
            and spec.adsVehicleCapabilities ~= nil and spec.consumables ~= nil then
            local vehicle = self.vehicle
            local hasServerVehicleData = vehicle.isServer == true
            local function canShowMessage(messageId)
                return messagedData[messageId] == false
                    and (hasServerVehicleData or CLIENT_VEHICLE_MESSAGES[messageId] == true)
            end
            local isMotorStarted = vehicle:getIsMotorStarted()
            -- A physical crank can be required before a timed symptom
            -- appears in the workshop's legacy diagnostic scale.
            local manualCrank = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
            local speed = tonumber(vehicle:getLastSpeed()) or 0
            local engineTemperature = tonumber(spec.engineTemperature)
            local transmissionTemperature = tonumber(spec.transmissionTemperature)
            local dynamicMotorLoad = tonumber(spec.dynamicMotorLoad)
            local weather = mission.environment ~= nil and mission.environment.weather or nil
            local weatherType = weather ~= nil and weather.getCurrentWeatherType ~= nil
                and weather:getCurrentWeatherType() or nil
            local forecast = weather ~= nil and weather.forecast or nil
            local currentWeather = forecast ~= nil and forecast.getCurrentWeather ~= nil
                and forecast:getCurrentWeather() or nil
            local temperature = currentWeather ~= nil and tonumber(currentWeather.temperature) or nil
            local fuelLevel = ADS_VehicleState.getFuelLevelRatio(vehicle)
            local coldStartDeficit, isDieselEngine = 0, false
            if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.getColdStartDeficit ~= nil
                and not isMotorStarted then
                coldStartDeficit, isDieselEngine = ADS_VehiclePerformance.getColdStartDeficit(vehicle)
            end
            -- TODO(component tutorial migration):
            --  * Replace these broad system-presence gates with exact component requirements.
            --  * Decide whether fuel tutorials belong to engine components or a separate fuel system.
            --  * Add a component group for work-process implements before restoring those tutorials.
            local function hasComponentSystem(systemId)
                return ADS_Components.getSystemComponentCount(vehicle, systemId) > 0
            end
            local engineSystemEnabled = hasComponentSystem("engine")
            local transmissionSystemEnabled = hasComponentSystem("transmission")
            local hydraulicsSystemEnabled = hasComponentSystem("hydraulics")
            local coolingSystemEnabled = hasComponentSystem("cooling")
            local electricalSystemEnabled = hasComponentSystem("electrical")
            local chassisSystemEnabled = hasComponentSystem("chassis")
            -- Fuel injection components belong to the engine system.
            local fuelSystemEnabled = engineSystemEnabled
            local workprocessSystemEnabled = hasComponentSystem("workprocess")
            local crankingTimer = spec.factorRuntime ~= nil
                and (tonumber(spec.factorRuntime.crankingTimer) or 0)
                or 0
            local engineDepositsConfig = ADS_Config.CONSUMABLES.ENGINE_DEPOSITS
            local engineDepositLevel = spec.consumables ~= nil
                and spec.consumables.engineDeposits ~= nil
                and (tonumber(spec.consumables.engineDeposits.level) or 0)
                or 0
            local maximumEngineDepositLevel = math.max(
                tonumber(engineDepositsConfig.MAXIMUM_LEVEL) or 1.0,
                0.0001
            )
            local depositAccumulationRate = math.max(
                tonumber(engineDepositsConfig.ACCUMULATION_RATE) or 1.0,
                0.0001
            )
            local engineDepositEquivalentIdleSeconds = math.sqrt(math.clamp(
                engineDepositLevel / maximumEngineDepositLevel,
                0,
                1
            )) * (tonumber(engineDepositsConfig.FULL_ACCUMULATION_SECONDS) or 30 * 60)
                / depositAccumulationRate
            local heavyLiftMassRatio = 0
            local heavyLiftExceeded = false
            local ptoAngleDeg, hasConnectedPto = 0, false
            local hasHeavyTrailerForTractor, hasHeavyTrailerForTruck = false, false
            local heavyLiftThreshold = ADS_Config.FACTORS.HEAVY_LIFT.MASS_RATIO_THRESHOLD or 0
            local sharpAngleThreshold = ADS_Config.FACTORS.PTO_SHARP_ANGLE.ANGLE_THRESHOLD_DEGREES or 30
            if sharpAngleThreshold <= (2 * math.pi + 0.001) then
                sharpAngleThreshold = math.deg(sharpAngleThreshold)
            end

            -- Remote peers do not maintain these physics caches. Skip their
            -- calculations as well as the hints that consume them.
            if hasServerVehicleData then
                local vehicleMass = vehicle.getTotalMass ~= nil and (tonumber(vehicle:getTotalMass(true)) or 0) or 0
                heavyLiftMassRatio = vehicleMass > 0 and ((tonumber(spec.liftedMass) or 0) / vehicleMass) or 0
                -- With the simulation: work pressure near the relief; otherwise the mass estimate.
                local pressureRatio = ADS_Hydraulic ~= nil and ADS_Hydraulic.getWorkPressureRatio(vehicle) or nil
                if pressureRatio ~= nil then
                    heavyLiftExceeded = pressureRatio > (ADS_Config.FACTORS.HEAVY_LIFT.PRESSURE_THRESHOLD or 0.85)
                else
                    heavyLiftExceeded = heavyLiftMassRatio > heavyLiftThreshold
                end
                ptoAngleDeg = tonumber(spec.maxConnectedPtoAngleDeg or 0) or 0
                hasConnectedPto = spec.hasConnectedPto == true
                local heavyTrailerConfig = ADS_Config.FACTORS.HEAVY_TRAILER
                local chassisBrakeState = spec.chassisBrakeState or {}
                local isTruck = AdvancedDamageSystem.getVehicleCapability(vehicle, "usesTruckMassModel")
                local heavyTrailerMass = math.max(tonumber(chassisBrakeState.trailerMass or 0) or 0, 0)
                local tractorHeavyTrailerRatio = tonumber(chassisBrakeState.hpTrailerMassRatio or chassisBrakeState.hpMassRatio or 1000) or 1000
                local truckHeavyTrailerRatio = tonumber(chassisBrakeState.hpGrossMassRatio or 1000) or 1000
                local minimumHeavyTrailerMass = tonumber(
                    heavyTrailerConfig.MINIMUM_ATTACHED_MASS_TONNES
                ) or 0.1
                local tractorHeavyTrailerThreshold = (
                    tonumber(heavyTrailerConfig.TRACTOR_HP_PER_TONNE_THRESHOLD) or 10.0
                ) * 0.8
                local truckHeavyTrailerThreshold = (
                    tonumber(heavyTrailerConfig.TRUCK_HP_PER_TONNE_THRESHOLD) or 6.0
                ) * 0.8
                hasHeavyTrailerForTractor = not isTruck
                    and heavyTrailerMass > minimumHeavyTrailerMass
                    and tractorHeavyTrailerRatio <= tractorHeavyTrailerThreshold
                hasHeavyTrailerForTruck = isTruck
                    and heavyTrailerMass > minimumHeavyTrailerMass
                    and truckHeavyTrailerRatio <= truckHeavyTrailerThreshold
            end
            local lowestLubricationLevel, hasLubricationPoint =
                ADS_Consumables.getLowestSupportedLubricationLevel(vehicle)
            local attachedImplements = observedImplements or collectAttachedSupportedImplements(vehicle)
            local implementNeedingLubrication = nil
            if canShowMessage("IMPLEMENT_NEEDS_LUBRICATION") and #attachedImplements > 0 then
                implementNeedingLubrication = findImplementNeedingLubrication(attachedImplements, 0.50)
            end
            local implementWithLooseFasteners = nil
            if canShowMessage("IMPLEMENT_LOOSE_FASTENERS") and #attachedImplements > 0 then
                implementWithLooseFasteners = findImplementWithLooseFasteners(attachedImplements, 0.50)
            end

            -- ----------------------------------------------------------
            --                         STATE AND STATUS
            -- ----------------------------------------------------------
            if canShowMessage("MAINTENANCE_VIOLATION")
                and ADS_Consumables.hasMaintenanceViolation(vehicle) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_maintenance_violation_message"),
                    0,
                    g_i18n:getText("ads_tutorial_maintenance_violation_title"),
                    true
                )
                messagedData.MAINTENANCE_VIOLATION = true
                finishTutorialMessage(self)

            elseif canShowMessage("NEEDS_REPAIR") and isMotorStarted and vehicle:hasBreakdown() then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_needs_repair_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_needs_repair_title"),
                    true
                )
                messagedData.NEEDS_REPAIR = true
                finishTutorialMessage(self)

            elseif canShowMessage("LEASED_VEHICLE")
                and ADS_Leasing.isLeasedVehicle(vehicle) then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_leased_vehicle_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_leased_vehicle_title"),
                    true
                )
                messagedData.LEASED_VEHICLE = true
                finishTutorialMessage(self)

            elseif canShowMessage("HOT_WEATHER")
                and (engineSystemEnabled or coolingSystemEnabled)
                and temperature ~= nil and temperature > 30 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_hot_weather_message"),
                    0,
                    g_i18n:getText("ads_tutorial_hot_weather_title"),
                    true
                )
                messagedData.HOT_WEATHER = true
                finishTutorialMessage(self)

            elseif canShowMessage("WET_WEATHER")
                and (electricalSystemEnabled or workprocessSystemEnabled)
                and WeatherType ~= nil and weatherType ~= nil
                and (
                    weatherType == WeatherType.RAIN
                    or weatherType == WeatherType.SNOW
                    or (WeatherType.HAIL ~= nil and weatherType == WeatherType.HAIL)
                    or (WeatherType.HALL ~= nil and weatherType == WeatherType.HALL)
                ) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_wet_weather_message"),
                    0,
                    g_i18n:getText("ads_tutorial_wet_weather_title"),
                    true
                )
                messagedData.WET_WEATHER = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         FIELD CARE
            -- ----------------------------------------------------------
            elseif canShowMessage("RAD_OR_INTAKE_CLOGGED")
                and (engineSystemEnabled or coolingSystemEnabled)
                and AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut")
                and ((tonumber(spec.radiatorClogging) or 0) >= 0.75
                    or (tonumber(spec.airIntakeClogging) or 0) >= 0.75) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_rad_or_intake_clogged_message"),
                    0,
                    g_i18n:getText("ads_tutorial_rad_or_intake_clogged_title"),
                    true
                )
                messagedData.RAD_OR_INTAKE_CLOGGED = true
                finishTutorialMessage(self)

            elseif canShowMessage("NEEDS_LUBRICATION")
                and hasLubricationPoint
                and lowestLubricationLevel <= 0.50 then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_needs_lubrication_urgent_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_needs_lubrication_urgent_title"),
                    true
                )
                messagedData.NEEDS_LUBRICATION = true
                finishTutorialMessage(self)

            elseif canShowMessage("NEEDS_LUBRICATION")
                and hasLubricationPoint
                and lowestLubricationLevel > 0.50
                and lowestLubricationLevel <= 0.65 then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_needs_lubrication_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_needs_lubrication_title"),
                    true
                )
                messagedData.NEEDS_LUBRICATION = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         ENGINE
            -- ----------------------------------------------------------
            elseif canShowMessage("THROTTLE_CONTROL")
                and engineSystemEnabled and isMotorStarted
                and dynamicMotorLoad ~= nil and dynamicMotorLoad >= 0.99
                and speed >= 10 and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                showThrottleTip(self)

            elseif canShowMessage("ENGINE_OVERHEAT") and engineSystemEnabled and isMotorStarted
                and engineTemperature ~= nil and engineTemperature > 100
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_engine_overheat_message"),
                    0,
                    g_i18n:getText("ads_tutorial_engine_overheat_title"),
                    true
                )
                messagedData.ENGINE_OVERHEAT = true
                messagedData.CVT_OVERHEAT = true
                finishTutorialMessage(self)

            elseif canShowMessage("COLD_ENGINE") and engineSystemEnabled
                and engineTemperature ~= nil and engineTemperature > -99 and engineTemperature < 40
                and isMotorStarted and speed < 1
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_cold_engine_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cold_engine_title"),
                    true
                )
                messagedData.COLD_ENGINE = true
                finishTutorialMessage(self)

            elseif canShowMessage("ENGINE_OVERLOAD") and engineSystemEnabled and isMotorStarted
                and dynamicMotorLoad ~= nil and dynamicMotorLoad >= 1.15
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_engine_overload_message"),
                    0,
                    g_i18n:getText("ads_tutorial_engine_overload_title"),
                    true
                )
                messagedData.ENGINE_OVERLOAD = true
                finishTutorialMessage(self)

            elseif canShowMessage("LUGGING") and transmissionSystemEnabled
                and spec.luggingTutorialTimer ~= nil and spec.luggingTutorialTimer >= 5000
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_lugging_message"),
                    0,
                    g_i18n:getText("ads_tutorial_lugging_title"),
                    true
                )
                messagedData.LUGGING = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         TRANSMISSION
            -- ----------------------------------------------------------
            elseif canShowMessage("CVT_OVERHEAT") and transmissionSystemEnabled and isMotorStarted
                and AdvancedDamageSystem.hasCVTTransmission(vehicle)
                and transmissionTemperature ~= nil and transmissionTemperature > 100
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_cvt_overheat_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cvt_overheat_title"),
                    true
                )
                messagedData.CVT_OVERHEAT = true
                messagedData.ENGINE_OVERHEAT = true
                finishTutorialMessage(self)

            elseif canShowMessage("HEAVY_TRAILER") and transmissionSystemEnabled and isMotorStarted and speed > 5 and (hasHeavyTrailerForTractor or hasHeavyTrailerForTruck) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_heavy_trailer_message"),
                    0,
                    g_i18n:getText("ads_tutorial_heavy_trailer_title"),
                    true
                )
                messagedData.HEAVY_TRAILER = true
                finishTutorialMessage(self)

            elseif canShowMessage("WHEEL_SLIP") and transmissionSystemEnabled and isMotorStarted and spec.wheelSlipIntensity ~= nil and spec.wheelSlipIntensity > 0.9 and spec.wheelSlipTutorialTimer ~= nil and spec.wheelSlipTutorialTimer >= 3000 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_wheel_slip_message"),
                    0,
                    g_i18n:getText("ads_tutorial_wheel_slip_title"),
                    true
                )
                messagedData.WHEEL_SLIP = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         CHASSIS
            -- ----------------------------------------------------------
            elseif canShowMessage("CHASSIS_VIBRATION") and chassisSystemEnabled and isMotorStarted
                and speed > 40 and vehicle.getIsOnField ~= nil and vehicle:getIsOnField() then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_chassis_vibration_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_chassis_vibration_title"),
                    true
                )
                messagedData.CHASSIS_VIBRATION = true
                finishTutorialMessage(self)

            elseif canShowMessage("STEERING")
                and chassisSystemEnabled
                and isMotorStarted
                and speed <= 0.1
                and not (spec.adsVehicleCapabilities ~= nil and spec.adsVehicleCapabilities.hasCrawlerTracks == true)
                and spec.chassisSteerState ~= nil
                and (tonumber(spec.chassisSteerState.groundContact or 0) or 0) > 0
                and spec.chassisSteerState.isMoving == true then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_steering_message"),
                    0,
                    g_i18n:getText("ads_tutorial_steering_title"),
                    true
                )
                messagedData.STEERING = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         ELECTRICAL
            -- ----------------------------------------------------------
            elseif canShowMessage("CRANKING")
                and electricalSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                -- TODO(component tutorial migration): Tune this threshold against the final cranking factor curve.
                and crankingTimer >= 12
                and not manualCrank and not vehicle:hasEffect("ENGINE_HARD_START_MODIFIER") then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_cranking_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cranking_title"),
                    true
                )
                messagedData.CRANKING = true
                finishTutorialMessage(self)

            elseif canShowMessage("ALTERNATOR_LOAD")
                and electricalSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and spec.alternatorLoadTutorialTimer ~= nil
                and spec.alternatorLoadTutorialTimer >= 10000 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_alternator_load_message"),
                    0,
                    g_i18n:getText("ads_tutorial_alternator_load_title"),
                    true
                )
                messagedData.ALTERNATOR_LOAD = true
                finishTutorialMessage(self)

            elseif canShowMessage("BATTERY_LOW")
                and electricalSystemEnabled
                and not isMotorStarted
                and isStarterIdle(vehicle)
                and (vehicle:hasBreakdown('STARTER_UNDERVOLTAGE') or vehicle:hasBreakdown('LOW_STARTING_VOLTAGE')) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_battery_low_message"),
                    0,
                    g_i18n:getText("ads_tutorial_battery_low_title"),
                    true
                )
                messagedData.BATTERY_LOW = true
                messagedData.HARD_START = true
                finishTutorialMessage(self)

            elseif canShowMessage("COLD_START") and engineSystemEnabled
                and isDieselEngine and coldStartDeficit > 0 and isStarterIdle(vehicle) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_cold_start_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cold_start_title"),
                    true
                )
                messagedData.COLD_START = true
                finishTutorialMessage(self)

            -- Cold has its own advice above. This one is about a weak battery, wear or a fault.
            elseif canShowMessage("HARD_START") and coldStartDeficit <= 0
                and (engineSystemEnabled or electricalSystemEnabled or fuelSystemEnabled)
                and not isMotorStarted
                and (manualCrank or vehicle:hasEffect("ENGINE_HARD_START_MODIFIER")) then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_hard_start_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_hard_start_title"),
                    true
                )
                messagedData.HARD_START = true
                finishTutorialMessage(self)

            elseif canShowMessage("CRITICAL_FAILURE")
                and (engineSystemEnabled or coolingSystemEnabled or electricalSystemEnabled or fuelSystemEnabled)
                and vehicle:hasEffect("ENGINE_FAILURE") then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_critical_failure_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_critical_failure_title"),
                    true
                )
                messagedData.CRITICAL_FAILURE = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         CONSUMABLES
            -- ----------------------------------------------------------
            -- ----------------------------------------------------------
            --                         URGENT FLUID CONDITIONS
            -- ----------------------------------------------------------
            -- ----------------------------------------------------------
            --                         MOTOR OIL
            -- ----------------------------------------------------------
            elseif canShowMessage("MOTOR_OIL_LEVEL")
                and engineSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
                and spec.consumables ~= nil
                and spec.consumables.motorOil ~= nil
                and (tonumber(spec.consumables.motorOil.level) or 1) < ADS_Config.CONSUMABLES.MOTOR_OIL_LOW_LEVEL_THRESHOLD then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_motor_oil_level_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_motor_oil_level_urgent_title"),
                    true
                )
                messagedData.MOTOR_OIL_LEVEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("MOTOR_OIL_QUALITY")
                and engineSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
                and spec.consumables ~= nil
                and spec.consumables.motorOil ~= nil
                and (tonumber(spec.consumables.motorOil.quality) or 1) < 0.50 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_motor_oil_quality_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_motor_oil_quality_urgent_title"),
                    true
                )
                messagedData.MOTOR_OIL_QUALITY = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         UTTO OIL
            -- ----------------------------------------------------------
            elseif canShowMessage("TRANSMISSION_HYDRAULIC_OIL_LEVEL")
                and (transmissionSystemEnabled or hydraulicsSystemEnabled)
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
                and spec.consumables ~= nil
                and spec.consumables.transmissionHydraulicOil ~= nil
                and (tonumber(spec.consumables.transmissionHydraulicOil.level) or 1) < 0.80 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_level_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_level_urgent_title"),
                    true
                )
                messagedData.TRANSMISSION_HYDRAULIC_OIL_LEVEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("TRANSMISSION_HYDRAULIC_OIL_QUALITY")
                and (transmissionSystemEnabled or hydraulicsSystemEnabled)
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
                and spec.consumables ~= nil
                and spec.consumables.transmissionHydraulicOil ~= nil
                and (tonumber(spec.consumables.transmissionHydraulicOil.quality) or 1) < 0.50 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_quality_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_quality_urgent_title"),
                    true
                )
                messagedData.TRANSMISSION_HYDRAULIC_OIL_QUALITY = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         HYDRAULIC OIL (HVLP)
            -- ----------------------------------------------------------
            elseif canShowMessage("HYDRAULIC_OIL_LEVEL")
                and hydraulicsSystemEnabled
                and ADS_Consumables.isConsumableApplicable(vehicle, "hydraulicOil")
                and spec.consumables.hydraulicOil ~= nil
                and (tonumber(spec.consumables.hydraulicOil.level) or 1) < 0.80 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_hydraulic_oil_level_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_hydraulic_oil_level_urgent_title"),
                    true
                )
                messagedData.HYDRAULIC_OIL_LEVEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("HYDRAULIC_OIL_QUALITY")
                and hydraulicsSystemEnabled
                and ADS_Consumables.isConsumableApplicable(vehicle, "hydraulicOil")
                and spec.consumables.hydraulicOil ~= nil
                and (tonumber(spec.consumables.hydraulicOil.quality) or 1) < 0.50 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_hydraulic_oil_quality_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_hydraulic_oil_quality_urgent_title"),
                    true
                )
                messagedData.HYDRAULIC_OIL_QUALITY = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         COOLANT
            -- ----------------------------------------------------------
            elseif canShowMessage("COOLANT_LEVEL")
                and coolingSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
                and spec.consumables ~= nil
                and spec.consumables.coolant ~= nil
                and (tonumber(spec.consumables.coolant.level) or 1) < 0.80 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_coolant_level_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_coolant_level_urgent_title"),
                    true
                )
                messagedData.COOLANT_LEVEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("COOLANT_QUALITY")
                and coolingSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
                and spec.consumables ~= nil
                and spec.consumables.coolant ~= nil
                and (tonumber(spec.consumables.coolant.quality) or 1) < 0.50 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_coolant_quality_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_coolant_quality_urgent_title"),
                    true
                )
                messagedData.COOLANT_QUALITY = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         FLUID SERVICE REMINDERS
            -- ----------------------------------------------------------
            -- ----------------------------------------------------------
            --                         MOTOR OIL
            -- ----------------------------------------------------------
            elseif canShowMessage("MOTOR_OIL_LEVEL")
                and engineSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
                and spec.consumables ~= nil
                and spec.consumables.motorOil ~= nil
                and (tonumber(spec.consumables.motorOil.level) or 1) < ADS_Config.CONSUMABLES.MOTOR_OIL_NEAR_MIN_LEVEL then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_motor_oil_level_message"),
                    0,
                    g_i18n:getText("ads_tutorial_motor_oil_level_title"),
                    true
                )
                messagedData.MOTOR_OIL_LEVEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("MOTOR_OIL_QUALITY")
                and engineSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
                and spec.consumables ~= nil
                and spec.consumables.motorOil ~= nil
                and (tonumber(spec.consumables.motorOil.quality) or 1) < 0.65 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_motor_oil_quality_message"),
                    0,
                    g_i18n:getText("ads_tutorial_motor_oil_quality_title"),
                    true
                )
                messagedData.MOTOR_OIL_QUALITY = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         UTTO OIL
            -- ----------------------------------------------------------
            elseif canShowMessage("TRANSMISSION_HYDRAULIC_OIL_LEVEL")
                and (transmissionSystemEnabled or hydraulicsSystemEnabled)
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
                and spec.consumables ~= nil
                and spec.consumables.transmissionHydraulicOil ~= nil
                and (tonumber(spec.consumables.transmissionHydraulicOil.level) or 1) < 0.85 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_level_message"),
                    0,
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_level_title"),
                    true
                )
                messagedData.TRANSMISSION_HYDRAULIC_OIL_LEVEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("TRANSMISSION_HYDRAULIC_OIL_QUALITY")
                and (transmissionSystemEnabled or hydraulicsSystemEnabled)
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
                and spec.consumables ~= nil
                and spec.consumables.transmissionHydraulicOil ~= nil
                and (tonumber(spec.consumables.transmissionHydraulicOil.quality) or 1) < 0.65 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_quality_message"),
                    0,
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_quality_title"),
                    true
                )
                messagedData.TRANSMISSION_HYDRAULIC_OIL_QUALITY = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         HYDRAULIC OIL (HVLP)
            -- ----------------------------------------------------------
            elseif canShowMessage("HYDRAULIC_OIL_LEVEL")
                and hydraulicsSystemEnabled
                and ADS_Consumables.isConsumableApplicable(vehicle, "hydraulicOil")
                and spec.consumables.hydraulicOil ~= nil
                and (tonumber(spec.consumables.hydraulicOil.level) or 1) < 0.85 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_hydraulic_oil_level_message"),
                    0,
                    g_i18n:getText("ads_tutorial_hydraulic_oil_level_title"),
                    true
                )
                messagedData.HYDRAULIC_OIL_LEVEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("HYDRAULIC_OIL_QUALITY")
                and hydraulicsSystemEnabled
                and ADS_Consumables.isConsumableApplicable(vehicle, "hydraulicOil")
                and spec.consumables.hydraulicOil ~= nil
                and (tonumber(spec.consumables.hydraulicOil.quality) or 1) < 0.65 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_hydraulic_oil_quality_message"),
                    0,
                    g_i18n:getText("ads_tutorial_hydraulic_oil_quality_title"),
                    true
                )
                messagedData.HYDRAULIC_OIL_QUALITY = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         COOLANT
            -- ----------------------------------------------------------
            elseif canShowMessage("COOLANT_LEVEL")
                and coolingSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
                and spec.consumables ~= nil
                and spec.consumables.coolant ~= nil
                and (tonumber(spec.consumables.coolant.level) or 1) < 0.85 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_coolant_level_message"),
                    0,
                    g_i18n:getText("ads_tutorial_coolant_level_title"),
                    true
                )
                messagedData.COOLANT_LEVEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("COOLANT_QUALITY")
                and coolingSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
                and spec.consumables ~= nil
                and spec.consumables.coolant ~= nil
                and (tonumber(spec.consumables.coolant.quality) or 1) < 0.65 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_coolant_quality_message"),
                    0,
                    g_i18n:getText("ads_tutorial_coolant_quality_title"),
                    true
                )
                messagedData.COOLANT_QUALITY = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         FUEL
            -- ----------------------------------------------------------
            elseif canShowMessage("LOW_FUEL")
                and fuelSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and fuelLevel ~= nil and fuelLevel
                    < (ADS_Config.FACTORS.LOW_FUEL_STARVATION.FUEL_LEVEL_THRESHOLD or 0.20) then
                local message = g_i18n:getText("ads_tutorial_low_fuel_message")
                if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getEngineFuelType ~= nil
                    and ADS_VehicleProfile.getEngineFuelType(vehicle) == "diesel" then
                    message = message .. "\n\n" .. g_i18n:getText("ads_tutorial_low_fuel_diesel_can")
                end
                showTutorialNotification(
                    message,
                    0,
                    g_i18n:getText("ads_tutorial_low_fuel_title"),
                    true
                )
                messagedData.LOW_FUEL = true
                finishTutorialMessage(self)

            elseif canShowMessage("FUEL_FILTER_RESTRICTION")
                and fuelSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "fuelFilter")
                and spec.consumables ~= nil
                and spec.consumables.fuelFilter ~= nil
                and (tonumber(spec.consumables.fuelFilter.clogging) or 0)
                    > (tonumber(ADS_Config.FACTORS.FUEL_FILTER_RESTRICTION.TUTORIAL_WARNING_CLOGGING_THRESHOLD) or 0.65) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_fuel_filter_restriction_message"),
                    0,
                    g_i18n:getText("ads_tutorial_fuel_filter_restriction_title"),
                    true
                )
                messagedData.FUEL_FILTER_RESTRICTION = true
                finishTutorialMessage(self)

            elseif canShowMessage("IDLE_DEPOSIT")
                and fuelSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and engineDepositEquivalentIdleSeconds
                    >= (tonumber(engineDepositsConfig.TUTORIAL_DEPOSIT_WARNING_SECONDS) or 120) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_idle_deposit_message"),
                    0,
                    g_i18n:getText("ads_tutorial_idle_deposit_title"),
                    true
                )
                messagedData.IDLE_DEPOSIT = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         HYDRAULICS
            -- ----------------------------------------------------------
            elseif canShowMessage("SEPARATE_HYDRAULIC_OIL") and hydraulicsSystemEnabled
                and ADS_Consumables.hasSeparateHydraulicOil(vehicle) then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_separate_hydraulic_oil_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_separate_hydraulic_oil_title"),
                    true
                )
                messagedData.SEPARATE_HYDRAULIC_OIL = true
                finishTutorialMessage(self)

            elseif canShowMessage("HYDRAULIC_OIL_OVERHEAT") and hydraulicsSystemEnabled and isMotorStarted
                and (tonumber(spec.hydraulicOilTemperature) or 0) > 85 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_hydraulic_oil_overheat_message"),
                    0,
                    g_i18n:getText("ads_tutorial_hydraulic_oil_overheat_title"),
                    true
                )
                messagedData.HYDRAULIC_OIL_OVERHEAT = true
                finishTutorialMessage(self)

            -- Host only: the work pressure comes from the hydraulic simulation;
            -- spec.hydraulicOilTemperature exists only with separate work hydraulics.
            elseif canShowMessage("COLD_HYDRAULIC_OIL") and hydraulicsSystemEnabled and isMotorStarted
                and spec.hydraulicOilTemperature ~= nil and spec.hydraulicOilTemperature < 20
                and hasServerVehicleData and ADS_Hydraulic ~= nil
                and (ADS_Hydraulic.getWorkPressureRatio(vehicle) or 0) > 0.3 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_cold_hydraulic_oil_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cold_hydraulic_oil_title"),
                    true
                )
                messagedData.COLD_HYDRAULIC_OIL = true
                finishTutorialMessage(self)

            elseif canShowMessage("HEAVY_LIFT") and hydraulicsSystemEnabled and isMotorStarted and heavyLiftExceeded then
                showTutorialNotification(
                    string.format(g_i18n:getText("ads_tutorial_heavy_lift_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_heavy_lift_title"),
                    true
                )
                messagedData.HEAVY_LIFT = true
                finishTutorialMessage(self)

            elseif canShowMessage("PTO_ENGAGEMENT_SHOCK")
                and freshPtoShock then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_pto_engagement_shock_message"),
                    0,
                    g_i18n:getText("ads_tutorial_pto_engagement_shock_title"),
                    true
                )
                messagedData.PTO_ENGAGEMENT_SHOCK = true
                finishTutorialMessage(self)

            elseif canShowMessage("PTO_LOAD")
                and ADS_Factors.get(vehicle, "ptoLoad") > ADS_Config.FACTORS.PTO_LOAD.TUTORIAL_THRESHOLD then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_pto_load_message"),
                    0,
                    g_i18n:getText("ads_tutorial_pto_load_title"),
                    true
                )
                messagedData.PTO_LOAD = true
                finishTutorialMessage(self)

            elseif canShowMessage("PTO_SHARP_ANGLE")
                and hydraulicsSystemEnabled
                and isMotorStarted
                and spec.isPtoActive
                and hasConnectedPto
                and ptoAngleDeg > sharpAngleThreshold
                and AdvancedDamageSystem.getVehicleCapability(vehicle, "ptoSharpAngleWearEnabled") then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_pto_sharp_angle_message"),
                    0,
                    g_i18n:getText("ads_tutorial_pto_sharp_angle_title"),
                    true
                )
                messagedData.PTO_SHARP_ANGLE = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         TILLAGE IMPLEMENTS
            -- ----------------------------------------------------------
            elseif canShowMessage("IMPLEMENT_STONE_IMPACT")
                and freshStoneImpact then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_implement_stone_impact_message"),
                    0,
                    g_i18n:getText("ads_tutorial_implement_stone_impact_title"),
                    true
                )
                messagedData.IMPLEMENT_STONE_IMPACT = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_ENTRY_SHOCK") and freshEntryShock and speed > 0 then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_implement_entry_shock_message"),
                    0,
                    g_i18n:getText("ads_tutorial_implement_entry_shock_title"),
                    true
                )
                messagedData.IMPLEMENT_ENTRY_SHOCK = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_HARD_SURFACE_DRAG")
                and hasServerVehicleData and speed > 0
                and findImplementWithFactor(attachedImplements, "implementHardSurfaceDrag", 0.45, isMovingInWorkPosition) ~= nil then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_implement_hard_surface_drag_message"),
                    0,
                    g_i18n:getText("ads_tutorial_implement_hard_surface_drag_title"),
                    true
                )
                messagedData.IMPLEMENT_HARD_SURFACE_DRAG = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_TURN_IN_SOIL")
                and hasServerVehicleData
                and findImplementWithFactor(attachedImplements, "implementTurnInSoil", 0.55) ~= nil then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_implement_turn_in_soil_message"),
                    0,
                    g_i18n:getText("ads_tutorial_implement_turn_in_soil_title"),
                    true
                )
                messagedData.IMPLEMENT_TURN_IN_SOIL = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_WORK_OVERSPEED")
                and hasServerVehicleData
                and findImplementWithFactor(attachedImplements, "implementWorkOverspeed", 0.11) ~= nil then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_implement_work_overspeed_message"),
                    0,
                    g_i18n:getText("ads_tutorial_implement_work_overspeed_title"),
                    true
                )
                messagedData.IMPLEMENT_WORK_OVERSPEED = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_WET_SOIL")
                and hasServerVehicleData
                and findImplementWithFactor(attachedImplements, "implementWetSoil", 0.22) ~= nil then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_implement_wet_soil_message"),
                    0,
                    g_i18n:getText("ads_tutorial_implement_wet_soil_title"),
                    true
                )
                messagedData.IMPLEMENT_WET_SOIL = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_FROZEN_SOIL")
                and hasServerVehicleData
                and findImplementWithFactor(attachedImplements, "implementFrozenSoil", 0.05) ~= nil then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_implement_frozen_soil_message"),
                    0,
                    g_i18n:getText("ads_tutorial_implement_frozen_soil_title"),
                    true
                )
                messagedData.IMPLEMENT_FROZEN_SOIL = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_VIBRATION")
                and hasServerVehicleData
                and findImplementWithFactor(attachedImplements, "implementVibration", 0.80) ~= nil then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_implement_vibration_message"),
                    0,
                    g_i18n:getText("ads_tutorial_implement_vibration_title"),
                    true
                )
                messagedData.IMPLEMENT_VIBRATION = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_NEEDS_LUBRICATION")
                and implementNeedingLubrication ~= nil then
                showTutorialNotification(
                    string.format(
                        g_i18n:getText("ads_tutorial_implement_needs_lubrication_message"),
                        implementNeedingLubrication.getFullName ~= nil and implementNeedingLubrication:getFullName() or ""
                    ),
                    0,
                    g_i18n:getText("ads_tutorial_implement_needs_lubrication_title"),
                    true
                )
                messagedData.IMPLEMENT_NEEDS_LUBRICATION = true
                finishTutorialMessage(self)

            elseif canShowMessage("IMPLEMENT_LOOSE_FASTENERS")
                and implementWithLooseFasteners ~= nil then
                showTutorialNotification(
                    string.format(
                        g_i18n:getText("ads_tutorial_implement_loose_fasteners_message"),
                        implementWithLooseFasteners.getFullName ~= nil and implementWithLooseFasteners:getFullName() or ""
                    ),
                    0,
                    g_i18n:getText("ads_tutorial_implement_loose_fasteners_title"),
                    true
                )
                messagedData.IMPLEMENT_LOOSE_FASTENERS = true
                finishTutorialMessage(self)

            elseif canShowMessage("SEEDER_COMPONENTS")
                and findWorkingImplement(attachedImplements, isSowing) ~= nil then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_seeder_components_message"),
                    0,
                    g_i18n:getText("ads_tutorial_seeder_components_title"),
                    true
                )
                messagedData.SEEDER_COMPONENTS = true
                finishTutorialMessage(self)

            elseif canShowMessage("MOWER_COMPONENTS")
                and ((spec and (spec.mowerLoad or 0) > 0)
                    or findWorkingImplement(attachedImplements, isMowing) ~= nil) then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_mower_components_message"), 0,
                    g_i18n:getText("ads_tutorial_mower_components_title"), true
                )
                messagedData.MOWER_COMPONENTS = true
                finishTutorialMessage(self)

            elseif canShowMessage("HEADER_COMPONENTS")
                and findWorkingImplement(attachedImplements, isHarvesting) ~= nil then
                showTutorialNotification(
                    g_i18n:getText("ads_tutorial_header_components_message"),
                    0,
                    g_i18n:getText("ads_tutorial_header_components_title"),
                    true
                )
                messagedData.HEADER_COMPONENTS = true
                finishTutorialMessage(self)

            -- ----------------------------------------------------------
            --                         WORK PROCESS
            -- ----------------------------------------------------------
            -- TODO(work-process tutorial — wetCrop): Add a hint for harvesting wet crops
            -- once work-unit components actually consume the wetCrop wear factor.
            -- TODO(work-process tutorial — workUnitLubricationDeficit): Add a
            -- work-unit-specific hint once components consume this wear factor;
            -- coordinate its trigger with the existing grease warning.
            end
        end
    end

    if generalTipDue and self.messageDowntime <= 0 then
        showByTheWayTip(self)
    end

end

function M:update(dt)
    return runProtected(self, updateTutorial, dt)
end

-- ==========================================================
--                         BOOTSTRAP
-- ==========================================================

initializeState(M, false)
addModEventListener(M)
