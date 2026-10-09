ADS_Tutorial = ADS_Tutorial or {}

local M = ADS_Tutorial

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.INITIAL_MESSAGE_DOWNTIME = ADS_Config.TUTORIAL.INITIAL_MESSAGE_DELAY
M.DOWNTIME_AFTER_MESSAGE = 60000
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

local function initializeState()
    M.vehicle = nil
    M.timer = 0
    M.messageDowntime = M.INITIAL_MESSAGE_DOWNTIME
    M.byTheWayTimer = 0
    M.byTheWayPending = false
end

function M:loadMap()
    initializeState()
end

local function isMenuOpen()
    return g_gui ~= nil and g_gui:getIsGuiVisible()
end

-- ==========================================================
--                         MESSAGE DISPLAY
-- ==========================================================

function M:showWelcome(doPause, downtime)
    local mission = g_currentMission
    if mission == nil or isMenuOpen() then
        return
    end

    if doPause then
        if mission.setManualPause ~= nil then
            mission:setManualPause(true)
        elseif mission.pauseGame ~= nil then
            mission:pauseGame()
        end
    end

    ADS_WelcomeDialog.show(function(_, disableTutorial)
        if g_currentMission == nil then
            return
        end

        if disableTutorial then
            ADS_Config.TUTORIAL.MODE = false
        end

        if doPause then
            if g_currentMission.setManualPause ~= nil then
                g_currentMission:setManualPause(false)
            elseif g_currentMission.tryUnpauseGame ~= nil then
                g_currentMission:tryUnpauseGame()
            end
        end
    end, self)
    -- Welcome must not shorten the startup delay for gameplay hints.
    self.messageDowntime = math.max(self.messageDowntime, downtime)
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

function M:showByTheWayTip()
    if isMenuOpen() then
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

    ADS_Hud.showNotification(
        message,
        0,
        g_i18n:getText(selectedTip.titleKey),
        true
    )
    ADS_Config.TUTORIAL.MESSAGES[selectedTip.messageId] = true
    self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE
    return true
end

-- ==========================================================
--                         VEHICLE TRACKING
-- ==========================================================

function M:getADSVehicle()
    self.vehicle = nil
    self.isCurrentVehicleUEYItem = false

    local player = g_localPlayer
    if player == nil or player.getCurrentVehicle == nil then
        return
    end

    local vehicle = player:getCurrentVehicle()
    local isUEYItem = vehicle ~= nil
        and AdvancedDamageSystem ~= nil
        and AdvancedDamageSystem.getUEYItem ~= nil
        and AdvancedDamageSystem.getUEYItem(vehicle) ~= nil
    self.isCurrentVehicleUEYItem = isUEYItem

    if vehicle ~= nil
            and vehicle.spec_AdvancedDamageSystem ~= nil
            and not vehicle:getIsADSExcluded()
            and not isUEYItem then
        self.vehicle = vehicle
    end
end

-- ==========================================================
--                         TUTORIAL UPDATE
-- ==========================================================

function M:update(dt)
    local mission = g_currentMission
    local isSingleplayer = mission ~= nil
        and mission.missionDynamicInfo ~= nil
        and not mission.missionDynamicInfo.isMultiplayer

    if not ADS_Config.TUTORIAL.MODE or not isSingleplayer or g_localPlayer == nil then
        self.vehicle = nil
        self.timer = 0
        self.byTheWayTimer = 0
        self.byTheWayPending = false
        return
    end

    local messagedData = ADS_Config.TUTORIAL.MESSAGES
    if not messagedData.WELCOME and not isMenuOpen() then
        self:showWelcome(false, 5000)
        messagedData.WELCOME = true
        return
    end

    self.timer = self.timer + dt
    self.messageDowntime = math.max(self.messageDowntime - dt, 0)

    local byTheWayInterval = tonumber(ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL) or 0
    if hasUnshownByTheWayTip() and byTheWayInterval > 0 then
        self.byTheWayTimer = self.byTheWayTimer + dt
        if self.byTheWayTimer >= byTheWayInterval then
            self.byTheWayTimer = self.byTheWayTimer % byTheWayInterval
            self.byTheWayPending = true
        end
    else
        self.byTheWayTimer = 0
        self.byTheWayPending = false
    end

    if isMenuOpen() then
        return
    end

    if self.timer < ADS_Config.TUTORIAL.UPDATE_DELAY then
        return
    end

    self.timer = self.timer % ADS_Config.TUTORIAL.UPDATE_DELAY

    self:getADSVehicle()

    if self.isCurrentVehicleUEYItem then
        if self.byTheWayPending and self.messageDowntime <= 0 then
            self:showByTheWayTip()
            self.byTheWayPending = false
        end
        return
    end

    local spec = self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem or nil

    if self.messageDowntime <= 0 then

        -- ----------------------------------------------------------
        --                         VEHICLE MESSAGES
        -- ----------------------------------------------------------
        if self.vehicle ~= nil and spec ~= nil then
            local vehicle = self.vehicle
            local isMotorStarted = vehicle:getIsMotorStarted()
            local speed = vehicle:getLastSpeed()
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
            local vehicleMass = vehicle.getTotalMass ~= nil and (vehicle:getTotalMass(true) or 0) or 0
            local heavyLiftMassRatio = vehicleMass > 0 and (spec.liftedMass / vehicleMass) or 0
            local heavyLiftThreshold = ADS_Config.FACTORS.HEAVY_LIFT.MASS_RATIO_THRESHOLD or 0
            local hydraulicMotionLoadConfig = ADS_Config.FACTORS.HYDRAULIC_MOTION_LOAD or {}
            local operatingMass = tonumber(spec.operatingMass) or 0
            local operatingMassRatio = vehicleMass > 0 and (operatingMass / vehicleMass) or 0
            local hydraulicMotionLoadTimer = spec.factorRuntime ~= nil
                and (tonumber(spec.factorRuntime.hydraulicMotionLoadTimer) or 0)
                or 0
            local ptoAngleDeg = tonumber(spec.maxConnectedPtoAngleDeg or 0) or 0
            local hasConnectedPto = spec.hasConnectedPto == true
            local sharpAngleThreshold = ADS_Config.FACTORS.PTO_SHARP_ANGLE.ANGLE_THRESHOLD_DEGREES or 30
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
            local hasHeavyTrailerForTractor = not isTruck
                and heavyTrailerMass > minimumHeavyTrailerMass
                and tractorHeavyTrailerRatio <= tractorHeavyTrailerThreshold
            local hasHeavyTrailerForTruck = isTruck
                and heavyTrailerMass > minimumHeavyTrailerMass
                and truckHeavyTrailerRatio <= truckHeavyTrailerThreshold
            local lowestLubricationLevel, hasLubricationPoint =
                ADS_Consumables.getLowestSupportedLubricationLevel(vehicle)
            if sharpAngleThreshold <= (2 * math.pi + 0.001) then
                sharpAngleThreshold = math.deg(sharpAngleThreshold)
            end

            -- ----------------------------------------------------------
            --                         STATE AND STATUS
            -- ----------------------------------------------------------
            if not messagedData.MAINTENANCE_VIOLATION
                and ADS_Consumables.hasMaintenanceViolation(vehicle) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_maintenance_violation_message"),
                    0,
                    g_i18n:getText("ads_tutorial_maintenance_violation_title"),
                    true
                )
                messagedData.MAINTENANCE_VIOLATION = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.NEEDS_REPAIR and isMotorStarted and vehicle:hasBreakdown() then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_needs_repair_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_needs_repair_title"),
                    true
                )
                messagedData.NEEDS_REPAIR = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.LEASED_VEHICLE
                and ADS_Leasing.isLeasedVehicle(vehicle) then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_leased_vehicle_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_leased_vehicle_title"),
                    true
                )
                messagedData.LEASED_VEHICLE = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.HOT_WEATHER
                and (engineSystemEnabled or coolingSystemEnabled)
                and g_currentMission ~= nil
                and g_currentMission.environment ~= nil
                and g_currentMission.environment.weather ~= nil
                and g_currentMission.environment.weather.forecast ~= nil
                and g_currentMission.environment.weather.forecast:getCurrentWeather() ~= nil
                and g_currentMission.environment.weather.forecast:getCurrentWeather().temperature ~= nil
                and g_currentMission.environment.weather.forecast:getCurrentWeather().temperature > 30 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_hot_weather_message"),
                    0,
                    g_i18n:getText("ads_tutorial_hot_weather_title"),
                    true
                )
                messagedData.HOT_WEATHER = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.WET_WEATHER
                and (electricalSystemEnabled or workprocessSystemEnabled)
                and (
                    ADS_Main.currentWeather == WeatherType.RAIN
                    or ADS_Main.currentWeather == WeatherType.SNOW
                    or (WeatherType.HAIL ~= nil and ADS_Main.currentWeather == WeatherType.HAIL)
                    or (WeatherType.HALL ~= nil and ADS_Main.currentWeather == WeatherType.HALL)
                ) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_wet_weather_message"),
                    0,
                    g_i18n:getText("ads_tutorial_wet_weather_title"),
                    true
                )
                messagedData.WET_WEATHER = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         FIELD CARE
            -- ----------------------------------------------------------
            elseif not messagedData.RAD_OR_INTAKE_CLOGGED
                and (engineSystemEnabled or coolingSystemEnabled)
                and AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut")
                and (spec.radiatorClogging >= 0.75 or spec.airIntakeClogging >= 0.75) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_rad_or_intake_clogged_message"),
                    0,
                    g_i18n:getText("ads_tutorial_rad_or_intake_clogged_title"),
                    true
                )
                messagedData.RAD_OR_INTAKE_CLOGGED = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.NEEDS_LUBRICATION
                and hasLubricationPoint
                and lowestLubricationLevel <= 0.50 then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_needs_lubrication_urgent_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_needs_lubrication_urgent_title"),
                    true
                )
                messagedData.NEEDS_LUBRICATION = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.NEEDS_LUBRICATION
                and hasLubricationPoint
                and lowestLubricationLevel > 0.50
                and lowestLubricationLevel <= 0.65 then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_needs_lubrication_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_needs_lubrication_title"),
                    true
                )
                messagedData.NEEDS_LUBRICATION = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         ENGINE
            -- ----------------------------------------------------------
            elseif not messagedData.THROTTLE_CONTROL
                and engineSystemEnabled
                and isMotorStarted
                and spec.dynamicMotorLoad >= 0.99
                and speed >= 10
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_throttle_control_message"),
                    0,
                    g_i18n:getText("ads_tutorial_throttle_control_title"),
                    true
                )
                messagedData.THROTTLE_CONTROL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.ENGINE_OVERHEAT and engineSystemEnabled and isMotorStarted
                and spec.engineTemperature > 100
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_engine_overheat_message"),
                    0,
                    g_i18n:getText("ads_tutorial_engine_overheat_title"),
                    true
                )
                messagedData.ENGINE_OVERHEAT = true
                messagedData.CVT_OVERHEAT = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.COLD_ENGINE and engineSystemEnabled and spec.engineTemperature < 40
                and isMotorStarted and speed < 1
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_cold_engine_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cold_engine_title"),
                    true
                )
                messagedData.COLD_ENGINE = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.ENGINE_OVERLOAD and engineSystemEnabled and isMotorStarted
                and spec.dynamicMotorLoad >= 1.15
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_engine_overload_message"),
                    0,
                    g_i18n:getText("ads_tutorial_engine_overload_title"),
                    true
                )
                messagedData.ENGINE_OVERLOAD = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.LUGGING and transmissionSystemEnabled
                and spec.luggingTutorialTimer ~= nil and spec.luggingTutorialTimer >= 5000
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_lugging_message"),
                    0,
                    g_i18n:getText("ads_tutorial_lugging_title"),
                    true
                )
                messagedData.LUGGING = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         TRANSMISSION
            -- ----------------------------------------------------------
            elseif not messagedData.CVT_OVERHEAT and transmissionSystemEnabled and isMotorStarted
                and AdvancedDamageSystem.hasCVTTransmission(vehicle)
                and spec.transmissionTemperature > 100
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_cvt_overheat_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cvt_overheat_title"),
                    true
                )
                messagedData.CVT_OVERHEAT = true
                messagedData.ENGINE_OVERHEAT = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.HEAVY_TRAILER and transmissionSystemEnabled and isMotorStarted and speed > 5 and (hasHeavyTrailerForTractor or hasHeavyTrailerForTruck) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_heavy_trailer_message"),
                    0,
                    g_i18n:getText("ads_tutorial_heavy_trailer_title"),
                    true
                )
                messagedData.HEAVY_TRAILER = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.WHEEL_SLIP and transmissionSystemEnabled and isMotorStarted and spec.wheelSlipIntensity ~= nil and spec.wheelSlipIntensity > 0.9 and spec.wheelSlipTutorialTimer ~= nil and spec.wheelSlipTutorialTimer >= 3000 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_wheel_slip_message"),
                    0,
                    g_i18n:getText("ads_tutorial_wheel_slip_title"),
                    true
                )
                messagedData.WHEEL_SLIP = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         CHASSIS
            -- ----------------------------------------------------------
            elseif not messagedData.CHASSIS_VIBRATION and chassisSystemEnabled and isMotorStarted and speed > 40 and vehicle:getIsOnField() then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_chassis_vibration_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_chassis_vibration_title"),
                    true
                )
                messagedData.CHASSIS_VIBRATION = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.STEERING
                and chassisSystemEnabled
                and isMotorStarted
                and speed <= 0.1
                and not (spec.adsVehicleCapabilities ~= nil and spec.adsVehicleCapabilities.hasCrawlerTracks == true)
                and spec.chassisSteerState ~= nil
                and (tonumber(spec.chassisSteerState.groundContact or 0) or 0) > 0
                and spec.chassisSteerState.isMoving == true then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_steering_message"),
                    0,
                    g_i18n:getText("ads_tutorial_steering_title"),
                    true
                )
                messagedData.STEERING = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         ELECTRICAL
            -- ----------------------------------------------------------
            elseif not messagedData.CRANKING
                and electricalSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                -- TODO(component tutorial migration): Tune this threshold against the final cranking factor curve.
                and crankingTimer >= 12
                and not vehicle:hasEffect("ENGINE_HARD_START_MODIFIER") then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_cranking_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cranking_title"),
                    true
                )
                messagedData.CRANKING = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.ALTERNATOR_LOAD
                and electricalSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and spec.alternatorLoadTutorialTimer ~= nil
                and spec.alternatorLoadTutorialTimer >= 10000 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_alternator_load_message"),
                    0,
                    g_i18n:getText("ads_tutorial_alternator_load_title"),
                    true
                )
                messagedData.ALTERNATOR_LOAD = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.BATTERY_LOW
                and electricalSystemEnabled
                and not isMotorStarted
                and not spec.isCranking
                and vehicle:hasBreakdown('STARTER_UNDERVOLTAGE') then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_battery_low_message"),
                    0,
                    g_i18n:getText("ads_tutorial_battery_low_title"),
                    true
                )
                messagedData.BATTERY_LOW = true
                messagedData.HARD_START = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.HARD_START
                and (engineSystemEnabled or electricalSystemEnabled or fuelSystemEnabled)
                and vehicle:hasEffect("ENGINE_HARD_START_MODIFIER")
                and not isMotorStarted then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_hard_start_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_hard_start_title"),
                    true
                )
                messagedData.HARD_START = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.CRITICAL_FAILURE
                and (engineSystemEnabled or coolingSystemEnabled or electricalSystemEnabled or fuelSystemEnabled)
                and vehicle:hasEffect("ENGINE_FAILURE") then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_critical_failure_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_critical_failure_title"),
                    true
                )
                messagedData.CRITICAL_FAILURE = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         CONSUMABLES
            -- ----------------------------------------------------------
            -- ----------------------------------------------------------
            --                         URGENT FLUID CONDITIONS
            -- ----------------------------------------------------------
            -- ----------------------------------------------------------
            --                         MOTOR OIL
            -- ----------------------------------------------------------
            elseif not messagedData.MOTOR_OIL_LEVEL
                and engineSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
                and spec.consumables ~= nil
                and spec.consumables.motorOil ~= nil
                and (tonumber(spec.consumables.motorOil.level) or 1) < 0.80 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_motor_oil_level_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_motor_oil_level_urgent_title"),
                    true
                )
                messagedData.MOTOR_OIL_LEVEL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.MOTOR_OIL_QUALITY
                and engineSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
                and spec.consumables ~= nil
                and spec.consumables.motorOil ~= nil
                and (tonumber(spec.consumables.motorOil.quality) or 1) < 0.50 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_motor_oil_quality_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_motor_oil_quality_urgent_title"),
                    true
                )
                messagedData.MOTOR_OIL_QUALITY = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         UTTO OIL
            -- ----------------------------------------------------------
            elseif not messagedData.TRANSMISSION_HYDRAULIC_OIL_LEVEL
                and (transmissionSystemEnabled or hydraulicsSystemEnabled)
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
                and spec.consumables ~= nil
                and spec.consumables.transmissionHydraulicOil ~= nil
                and (tonumber(spec.consumables.transmissionHydraulicOil.level) or 1) < 0.80 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_level_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_level_urgent_title"),
                    true
                )
                messagedData.TRANSMISSION_HYDRAULIC_OIL_LEVEL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.TRANSMISSION_HYDRAULIC_OIL_QUALITY
                and (transmissionSystemEnabled or hydraulicsSystemEnabled)
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
                and spec.consumables ~= nil
                and spec.consumables.transmissionHydraulicOil ~= nil
                and (tonumber(spec.consumables.transmissionHydraulicOil.quality) or 1) < 0.50 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_quality_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_quality_urgent_title"),
                    true
                )
                messagedData.TRANSMISSION_HYDRAULIC_OIL_QUALITY = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         COOLANT
            -- ----------------------------------------------------------
            elseif not messagedData.COOLANT_LEVEL
                and coolingSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
                and spec.consumables ~= nil
                and spec.consumables.coolant ~= nil
                and (tonumber(spec.consumables.coolant.level) or 1) < 0.80 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_coolant_level_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_coolant_level_urgent_title"),
                    true
                )
                messagedData.COOLANT_LEVEL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.COOLANT_QUALITY
                and coolingSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
                and spec.consumables ~= nil
                and spec.consumables.coolant ~= nil
                and (tonumber(spec.consumables.coolant.quality) or 1) < 0.50 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_coolant_quality_urgent_message"),
                    0,
                    g_i18n:getText("ads_tutorial_coolant_quality_urgent_title"),
                    true
                )
                messagedData.COOLANT_QUALITY = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         FLUID SERVICE REMINDERS
            -- ----------------------------------------------------------
            -- ----------------------------------------------------------
            --                         MOTOR OIL
            -- ----------------------------------------------------------
            elseif not messagedData.MOTOR_OIL_LEVEL
                and engineSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
                and spec.consumables ~= nil
                and spec.consumables.motorOil ~= nil
                and (tonumber(spec.consumables.motorOil.level) or 1) < 0.85 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_motor_oil_level_message"),
                    0,
                    g_i18n:getText("ads_tutorial_motor_oil_level_title"),
                    true
                )
                messagedData.MOTOR_OIL_LEVEL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.MOTOR_OIL_QUALITY
                and engineSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
                and spec.consumables ~= nil
                and spec.consumables.motorOil ~= nil
                and (tonumber(spec.consumables.motorOil.quality) or 1) < 0.65 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_motor_oil_quality_message"),
                    0,
                    g_i18n:getText("ads_tutorial_motor_oil_quality_title"),
                    true
                )
                messagedData.MOTOR_OIL_QUALITY = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         UTTO OIL
            -- ----------------------------------------------------------
            elseif not messagedData.TRANSMISSION_HYDRAULIC_OIL_LEVEL
                and (transmissionSystemEnabled or hydraulicsSystemEnabled)
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
                and spec.consumables ~= nil
                and spec.consumables.transmissionHydraulicOil ~= nil
                and (tonumber(spec.consumables.transmissionHydraulicOil.level) or 1) < 0.85 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_level_message"),
                    0,
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_level_title"),
                    true
                )
                messagedData.TRANSMISSION_HYDRAULIC_OIL_LEVEL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.TRANSMISSION_HYDRAULIC_OIL_QUALITY
                and (transmissionSystemEnabled or hydraulicsSystemEnabled)
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
                and spec.consumables ~= nil
                and spec.consumables.transmissionHydraulicOil ~= nil
                and (tonumber(spec.consumables.transmissionHydraulicOil.quality) or 1) < 0.65 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_quality_message"),
                    0,
                    g_i18n:getText("ads_tutorial_transmission_hydraulic_oil_quality_title"),
                    true
                )
                messagedData.TRANSMISSION_HYDRAULIC_OIL_QUALITY = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         COOLANT
            -- ----------------------------------------------------------
            elseif not messagedData.COOLANT_LEVEL
                and coolingSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
                and spec.consumables ~= nil
                and spec.consumables.coolant ~= nil
                and (tonumber(spec.consumables.coolant.level) or 1) < 0.85 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_coolant_level_message"),
                    0,
                    g_i18n:getText("ads_tutorial_coolant_level_title"),
                    true
                )
                messagedData.COOLANT_LEVEL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.COOLANT_QUALITY
                and coolingSystemEnabled
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "coolant")
                and spec.consumables ~= nil
                and spec.consumables.coolant ~= nil
                and (tonumber(spec.consumables.coolant.quality) or 1) < 0.65 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_coolant_quality_message"),
                    0,
                    g_i18n:getText("ads_tutorial_coolant_quality_title"),
                    true
                )
                messagedData.COOLANT_QUALITY = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         FUEL
            -- ----------------------------------------------------------
            elseif not messagedData.LOW_FUEL
                and fuelSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and spec.fuelState ~= nil
                and (tonumber(spec.fuelState.level or 0) or 0)
                    < (ADS_Config.FACTORS.LOW_FUEL_STARVATION.FUEL_LEVEL_THRESHOLD or 0.20) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_low_fuel_message"),
                    0,
                    g_i18n:getText("ads_tutorial_low_fuel_title"),
                    true
                )
                messagedData.LOW_FUEL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.FUEL_FILTER_RESTRICTION
                and fuelSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and ADS_Consumables.isConsumableApplicable(vehicle, "fuelFilter")
                and spec.consumables ~= nil
                and spec.consumables.fuelFilter ~= nil
                and (tonumber(spec.consumables.fuelFilter.clogging) or 0)
                    > (tonumber(ADS_Config.FACTORS.FUEL_FILTER_RESTRICTION.TUTORIAL_WARNING_CLOGGING_THRESHOLD) or 0.65) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_fuel_filter_restriction_message"),
                    0,
                    g_i18n:getText("ads_tutorial_fuel_filter_restriction_title"),
                    true
                )
                messagedData.FUEL_FILTER_RESTRICTION = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.IDLE_DEPOSIT
                and fuelSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and engineDepositEquivalentIdleSeconds
                    >= (tonumber(engineDepositsConfig.TUTORIAL_DEPOSIT_WARNING_SECONDS) or 120) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_idle_deposit_message"),
                    0,
                    g_i18n:getText("ads_tutorial_idle_deposit_title"),
                    true
                )
                messagedData.IDLE_DEPOSIT = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         HYDRAULICS
            -- ----------------------------------------------------------
            elseif not messagedData.HYDRAULIC_MOTION_LOAD
                and hydraulicsSystemEnabled
                and isMotorStarted
                and spec.isImplementOperating == true
                and operatingMassRatio
                    > (tonumber(hydraulicMotionLoadConfig.MASS_RATIO_THRESHOLD) or 0.3)
                and hydraulicMotionLoadTimer
                    >= (tonumber(hydraulicMotionLoadConfig.DURATION_FULL_EFFECT_SECONDS) or 10.0) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_hydraulic_motion_load_message"),
                    0,
                    g_i18n:getText("ads_tutorial_hydraulic_motion_load_title"),
                    true
                )
                messagedData.HYDRAULIC_MOTION_LOAD = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.HEAVY_LIFT and hydraulicsSystemEnabled and isMotorStarted and heavyLiftMassRatio > heavyLiftThreshold then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_heavy_lift_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_heavy_lift_title"),
                    true
                )
                messagedData.HEAVY_LIFT = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.PTO_ENGAGEMENT_SHOCK
                and spec.factorRuntime ~= nil
                and spec.factorRuntime.ptoEngagementShockTutorialPending == true then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_pto_engagement_shock_message"),
                    0,
                    g_i18n:getText("ads_tutorial_pto_engagement_shock_title"),
                    true
                )
                messagedData.PTO_ENGAGEMENT_SHOCK = true
                spec.factorRuntime.ptoEngagementShockTutorialPending = nil
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.PTO_LOAD
                and ADS_Factors.get(vehicle, "ptoLoad") > ADS_Config.FACTORS.PTO_LOAD.TUTORIAL_THRESHOLD then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_pto_load_message"),
                    0,
                    g_i18n:getText("ads_tutorial_pto_load_title"),
                    true
                )
                messagedData.PTO_LOAD = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.PTO_SHARP_ANGLE
                and hydraulicsSystemEnabled
                and isMotorStarted
                and spec.isPtoActive
                and hasConnectedPto
                and ptoAngleDeg > sharpAngleThreshold
                and AdvancedDamageSystem.getVehicleCapability(vehicle, "ptoSharpAngleWearEnabled") then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_pto_sharp_angle_message"),
                    0,
                    g_i18n:getText("ads_tutorial_pto_sharp_angle_title"),
                    true
                )
                messagedData.PTO_SHARP_ANGLE = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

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

    if self.byTheWayPending and self.messageDowntime <= 0 then
        self:showByTheWayTip()
        self.byTheWayPending = false
    end

end

-- ==========================================================
--                         BOOTSTRAP
-- ==========================================================

initializeState()
addModEventListener(M)
