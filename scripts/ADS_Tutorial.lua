ADS_Tutorial = ADS_Tutorial or {}

local M = ADS_Tutorial

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.INITIAL_MESSAGE_DOWNTIME = 3000
M.DOWNTIME_AFTER_MESSAGE = 60000

-- ==========================================================
--                         STATE INITIALIZATION
-- ==========================================================

local function initializeState()
    M.modDirectory = g_currentModDirectory
    M.vehicle = nil
    M.timer = 0
    M.messageDowntime = M.INITIAL_MESSAGE_DOWNTIME
end

-- ==========================================================
--                         MESSAGE DISPLAY
-- ==========================================================

function M:showMessage(text, doPause, downtime)
    local mission = g_currentMission
    if mission == nil then
        return
    end

    if doPause then
        if mission.setManualPause ~= nil then
            mission:setManualPause(true)
        elseif mission.pauseGame ~= nil then
            mission:pauseGame()
        end
    end

    ADS_WelcomeDialog.show(text, function(_, disableTutorial)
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
    self.messageDowntime = downtime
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
        return
    end

    self.timer = self.timer + dt
    self.messageDowntime = math.max(self.messageDowntime - dt, 0)

    if self.timer < ADS_Config.TUTORIAL.UPDATE_DELAY then
        return
    end

    self.timer = self.timer % ADS_Config.TUTORIAL.UPDATE_DELAY

    self:getADSVehicle()

    if self.isCurrentVehicleUEYItem then
        return
    end

    local spec = self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem or nil

    local messagedData = ADS_Config.TUTORIAL.MESSAGES

    if self.messageDowntime <= 0 then

        -- ----------------------------------------------------------
        --                         GLOBAL MESSAGES
        -- ----------------------------------------------------------
        if not messagedData.WELCOME then
            self:showMessage(g_i18n:getText("ads_tutorial_welcome_message"), false, 5000)
            messagedData.WELCOME = true
        end

        -- ----------------------------------------------------------
        --                         VEHICLE MESSAGES
        -- ----------------------------------------------------------
        if self.vehicle ~= nil and spec ~= nil then
            local vehicle = self.vehicle
            local isMotorStarted = vehicle:getIsMotorStarted()
            local speed = vehicle:getLastSpeed()
            local systems = spec.systems or {}
            local function isSystemEnabled(systemKey)
                local systemData = systems[systemKey]
                return type(systemData) == "table" and systemData.enabled == true
            end
            local engineSystemEnabled = isSystemEnabled("engine")
            local transmissionSystemEnabled = isSystemEnabled("transmission")
            local hydraulicsSystemEnabled = isSystemEnabled("hydraulics")
            local coolingSystemEnabled = isSystemEnabled("cooling")
            local electricalSystemEnabled = isSystemEnabled("electrical")
            local chassisSystemEnabled = isSystemEnabled("chassis")
            local fuelSystemEnabled = isSystemEnabled("fuel")
            local workprocessSystemEnabled = isSystemEnabled("workprocess")
            local vehicleMass = vehicle.getTotalMass ~= nil and (vehicle:getTotalMass(true) or 0) or 0
            local heavyLiftMassRatio = vehicleMass > 0 and (spec.liftedMass / vehicleMass) or 0
            local heavyLiftThreshold = ADS_Config.WEAR.HYDRAULICS_FACTOR_DATA.HEAVY_LIFT_FACTOR_THRESHOLD or 0
            local ptoAngleDeg = tonumber(spec.maxConnectedPtoAngleDeg or 0) or 0
            local hasConnectedPto = spec.hasConnectedPto == true
            local sharpAngleThreshold = ADS_Config.WEAR.HYDRAULICS_FACTOR_DATA.PTO_SHARP_ANGLE_FACTOR_THRESHOLD or 30
            local transmissionConfig = ADS_Config.WEAR.TRANSMISSION_FACTOR_DATA
            local chassisBrakeState = spec.chassisBrakeState or {}
            local isTruck = AdvancedDamageSystem.getVehicleCapability(vehicle, "usesTruckMassModel")
            local heavyTrailerMass = math.max(tonumber(chassisBrakeState.trailerMass or 0) or 0, 0)
            local tractorHeavyTrailerRatio = tonumber(chassisBrakeState.hpTrailerMassRatio or chassisBrakeState.hpMassRatio or 1000) or 1000
            local truckHeavyTrailerRatio = tonumber(chassisBrakeState.hpGrossMassRatio or 1000) or 1000
            local tractorHeavyTrailerThreshold = (tonumber(transmissionConfig.HEAVY_TRAILER_MASS_RATIO_THRESHOLD) or 10.0) * 0.8
            local truckHeavyTrailerThreshold = (tonumber(transmissionConfig.HEAVY_TRAILER_TRUCK_MASS_RATIO_THRESHOLD) or 6.0) * 0.8
            local hasHeavyTrailerForTractor = not isTruck
                and heavyTrailerMass > 0.1
                and tractorHeavyTrailerRatio <= tractorHeavyTrailerThreshold
            local hasHeavyTrailerForTruck = isTruck
                and heavyTrailerMass > 0.1
                and truckHeavyTrailerRatio <= truckHeavyTrailerThreshold
            local preventiveRiskSystem = nil
            local hasPoorPartsBreakdown = false

            if not messagedData.NEEDS_PREVENTIVE and spec.systems ~= nil then
                for _, systemData in pairs(spec.systems) do
                    if type(systemData) == "table"
                        and systemData.enabled == true
                        and systemData.condition ~= nil
                        and systemData.stress ~= nil then
                        local condition = math.max(tonumber(systemData.condition or 0) or 0, 0.001)
                        local stress = tonumber(systemData.stress or 0) or 0

                        if stress / condition > 0.7 then
                            preventiveRiskSystem = systemData
                            break
                        end
                    end
                end
            end

            if not messagedData.POOR_PARTS and spec.activeBreakdowns ~= nil then
                for breakdownId, breakdown in pairs(spec.activeBreakdowns) do
                    local breakdownDef = ADS_Breakdowns.BreakdownRegistry[breakdownId]

                    if breakdownDef ~= nil
                        and breakdownDef.isSelectable == true
                        and breakdown ~= nil
                        and breakdown.isActive == false
                        and breakdown.source == ADS_Breakdowns.SOURCES.POOR_PARTS then
                        hasPoorPartsBreakdown = true
                        break
                    end
                end
            end

            if sharpAngleThreshold <= (2 * math.pi + 0.001) then
                sharpAngleThreshold = math.deg(sharpAngleThreshold)
            end

            local serviceInterval = vehicle:getHoursSinceLastMaintenance() / vehicle:getMaintenanceInterval()

            -- ----------------------------------------------------------
            --                         STATE AND STATUS
            -- ----------------------------------------------------------
            if not messagedData.AGE_DEGRADATION and vehicle:getConditionLevel() < 0.66 then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_age_degradation_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_age_degradation_title"),
                    true
                )
                messagedData.AGE_DEGRADATION = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            -- ----------------------------------------------------------
            --                         SERVICE
            -- ----------------------------------------------------------
            elseif not messagedData.SERVICE_DUE_SOON and (serviceInterval >= 0.9 and serviceInterval < 1.0) then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_service_due_soon_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_service_due_soon_title"),
                    true
                )
                messagedData.SERVICE_DUE_SOON = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.SERVICE_INTERVAL_EXPIRED and serviceInterval >= 1.01 then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_service_interval_expired_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_service_interval_expired_title"),
                    true
                )
                messagedData.SERVICE_INTERVAL_EXPIRED = true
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

            elseif not messagedData.NEEDS_OVERHAUL and vehicle:getConditionLevel() < 0.19 then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_needs_overhaul_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_needs_overhaul_title"),
                    true
                )
                messagedData.NEEDS_OVERHAUL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.NEEDS_PREVENTIVE
                and isMotorStarted
                and preventiveRiskSystem ~= nil then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_needs_preventive_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_needs_preventive_title"),
                    true
                )
                messagedData.NEEDS_PREVENTIVE = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.POOR_CONSUMABLES and vehicle:hasBreakdown("MAINTENANCE_WITH_POOR_QUALITY_CONSUMABLES") then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_poor_consumables_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_poor_consumables_title"),
                    true
                )
                messagedData.POOR_CONSUMABLES = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.POOR_PARTS and hasPoorPartsBreakdown then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_poor_parts_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_poor_parts_title"),
                    true
                )
                messagedData.POOR_PARTS = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.IDLE_AND_DOWNTIME and isMotorStarted and spec.fuelState.idleTimer > 30 then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_idle_and_downtime_message"),
                    0,
                    g_i18n:getText("ads_tutorial_idle_and_downtime_title"),
                    true
                )
                messagedData.IDLE_AND_DOWNTIME = true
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
                and workprocessSystemEnabled
                and AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresLubrication")
                and spec.lubricationLevel <= 0.8 then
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

            elseif not messagedData.OVERLOAD_INDICATOR and isMotorStarted and vehicle:hasBreakdown('STRESS_OVERLOAD') then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_overload_indicator_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_overload_indicator_title"),
                    true
                )
                messagedData.OVERLOAD_INDICATOR = true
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
                and spec.systems.electrical.crankingTimer ~= nil
                and spec.systems.electrical.crankingTimer >= 9000
                and not vehicle:hasEffect("ENGINE_HARD_START_MODIFIER") then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_cranking_message"),
                    0,
                    g_i18n:getText("ads_tutorial_cranking_title"),
                    true
                )
                messagedData.CRANKING = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.BATTERY_LOW
                and electricalSystemEnabled
                and not isMotorStarted
                and not spec.isCranking
                and vehicle:hasBreakdown('VOLTAGE_SAG') then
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
            --                         FUEL
            -- ----------------------------------------------------------
            elseif not messagedData.LOW_FUEL
                and fuelSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and spec.fuelState ~= nil
                and (tonumber(spec.fuelState.level or 0) or 0) < (ADS_Config.WEAR.FUEL_FACTOR_DATA.LOW_FUEL_THRESHOLD or 0.20) then
                ADS_Hud.showNotification(
                    g_i18n:getText("ads_tutorial_low_fuel_message"),
                    0,
                    g_i18n:getText("ads_tutorial_low_fuel_title"),
                    true
                )
                messagedData.LOW_FUEL = true
                self.messageDowntime = M.DOWNTIME_AFTER_MESSAGE

            elseif not messagedData.IDLE_DEPOSIT
                and fuelSystemEnabled
                and isMotorStarted
                and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
                and spec.fuelState ~= nil
                and (tonumber(spec.fuelState.idleTimer or 0) or 0) >= 120 then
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
            elseif not messagedData.HEAVY_LIFT and hydraulicsSystemEnabled and isMotorStarted and heavyLiftMassRatio > heavyLiftThreshold then
                ADS_Hud.showNotification(
                    string.format(g_i18n:getText("ads_tutorial_heavy_lift_message"), vehicle:getFullName()),
                    0,
                    g_i18n:getText("ads_tutorial_heavy_lift_title"),
                    true
                )
                messagedData.HEAVY_LIFT = true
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
            end
        end
    end

end

-- ==========================================================
--                         BOOTSTRAP
-- ==========================================================

initializeState()
addModEventListener(M)
