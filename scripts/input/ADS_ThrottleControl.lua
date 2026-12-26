-- Adjustment is independent of pedal input so cruise control stays engaged
-- and the limit can also be set before moving.
-- F1 adds the fixed wheel label only at rendering, independently of input handling.
-- Local input drives the zero-limit warning and offers the adjustment tip immediately.
-- Replication and loading a saved setting must never teach another driver.
-- Only the local driver can adjust the limit. Replicated values bypass local input checks.
ADS_ThrottleControl = {}

ADS_ThrottleControl.STEP = 0.05


function ADS_ThrottleControl.isAdjustmentModeActive(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local drivableSpec = vehicle ~= nil and vehicle.spec_drivable or nil
    if spec == nil or drivableSpec == nil or vehicle:getIsADSExcluded() then
        return false
    end

    if spec.throttleAdjustmentPressed ~= true then
        return false
    end

    if g_gui ~= nil and g_gui:getIsGuiVisible() then
        return false
    end

    return ADS_Utils.isLocalVehicleDriver(vehicle)
end


function ADS_ThrottleControl.onAdjustmentAction(vehicle, actionName, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not ADS_Utils.isLocalVehicleDriver(vehicle) then
        return
    end

    local value = tonumber(inputValue) or 0
    local isPressed = binding ~= nil and binding.isPressed == true
    spec.throttleAdjustmentPressed = isPressed or value > 0.5

    if not spec.throttleAdjustmentPressed then
        spec.throttleAdjustmentModeActive = false
    end
end


function ADS_ThrottleControl.setAcceleratorPedalLimit(vehicle, value, noEventSend)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or (noEventSend ~= true and not ADS_Utils.isLocalVehicleDriver(vehicle)) then
        return
    end

    local clampedValue = math.clamp(tonumber(value) or 1.0, 0.0, 1.0)
    if math.abs(clampedValue - (tonumber(spec.acceleratorPedalLimit) or 1.0)) < 0.0001 then
        return
    end

    spec.acceleratorPedalLimit = clampedValue

    if noEventSend ~= true and ADS_AcceleratorPedalLimitEvent ~= nil then
        ADS_AcceleratorPedalLimitEvent.send(vehicle, clampedValue)
    end
end


-- Match updateVehiclePhysics: only cruise-generated acceleration ignores Ctrl.
local function isCruiseAcceleration(drivable)
    local cruise = drivable.cruiseControl
    return cruise ~= nil and cruise.state ~= nil and cruise.state ~= Drivable.CRUISECONTROL_STATE_OFF
        and drivable.axisForward == 0
end

function ADS_ThrottleControl.isFullThrottleOverrideActive(vehicle)
    return vehicle.spec_AdvancedDamageSystem.fullThrottleOverridePressed == true
        and vehicle.spec_drivable ~= nil and not isCruiseAcceleration(vehicle.spec_drivable)
end

local function warnBlockedThrottle(vehicle, spec)
    local now = g_time or 0
    if now < (spec.nextThrottleWarningTime or 0) or not vehicle:getIsMotorStarted() then return end

    local drivable = vehicle.spec_drivable
    if not isCruiseAcceleration(drivable) then
        if spec.fullThrottleOverridePressed or drivable.idleTurningActive or drivable.brakeToStop then return end
        -- In shuttle mode the positive axis is the accelerator in either gear.
        local pedal = vehicle:getDirectionChangeMode() == 2 and drivable.axisForward or vehicle:getAccelerationAxis()
        if pedal <= 0 then return end
    end
    if not AdvancedDamageSystem.getWarningMessagesEnabled() or vehicle:getIsAIActive()
        or vehicle:isUnderService() or (g_gui ~= nil and g_gui:getIsGuiVisible()) then return end
    spec.nextThrottleWarningTime = now + ADS_Config.HUD.THROTTLE_WARNING_COOLDOWN_MS
    g_currentMission:showBlinkingWarning(g_i18n:getText("ads_throttle_zero_warning"),
        ADS_Config.HUD.THROTTLE_WARNING_DURATION_MS)
end

function ADS_ThrottleControl.update(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isClient or ADS_Utils.isHeadlessServer() then
        return
    end

    local isActive = ADS_ThrottleControl.isAdjustmentModeActive(vehicle)
    spec.throttleAdjustmentModeActive = isActive
    local showHint = vehicle.spec_drivable ~= nil and not vehicle:getIsADSExcluded()
        and ADS_Utils.isLocalVehicleDriver(vehicle)
    if spec.throttleAdjustmentActionEventId ~= nil
            and spec.throttleHelpVisible ~= showHint then
        spec.throttleHelpVisible = showHint
        g_inputBinding:setActionEventTextVisibility(spec.throttleAdjustmentActionEventId,
            showHint)
    end

    local direction = 0
    if isActive and Input.isMouseButtonPressed(Input.MOUSE_BUTTON_WHEEL_UP) then
        direction = 1
    elseif isActive and Input.isMouseButtonPressed(Input.MOUSE_BUTTON_WHEEL_DOWN) then
        direction = -1
    end

    if direction ~= 0 then
        local previous = tonumber(spec.acceleratorPedalLimit) or 1.0
        ADS_ThrottleControl.setAcceleratorPedalLimit(vehicle, previous + direction * ADS_ThrottleControl.STEP)
        if previous >= 0.9999 and direction < 0 and ADS_Tutorial ~= nil then
            ADS_Tutorial:onThrottleAdjustment(vehicle)
        end
    end
    -- Check after adjustment so scrolling away from zero never triggers a stale warning.
    if showHint and (spec.acceleratorPedalLimit or 1) < 0.0001 then
        warnBlockedThrottle(vehicle, spec)
    end
end


local function isCameraControlBlocked(camera)
    local vehicle = camera ~= nil and camera.vehicle or nil
    return ADS_ThrottleControl.isAdjustmentModeActive(vehicle)
end


function ADS_ThrottleControl.installCameraHooks()
    if ADS_ThrottleControl.cameraHooksInstalled or VehicleCamera == nil then
        return
    end

    VehicleCamera.zoomSmoothly = Utils.overwrittenFunction(
        VehicleCamera.zoomSmoothly,
        function(camera, superFunc, ...)
            if isCameraControlBlocked(camera) then
                return
            end
            return superFunc(camera, ...)
        end
    )

    ADS_ThrottleControl.cameraHooksInstalled = true
end


function ADS_ThrottleControl.installInputHelpHooks()
    if ADS_ThrottleControl.inputHelpHooksInstalled or InputHelpDisplay == nil then
        return
    end

    local cachedSource, cachedElement, cachedKeyText
    InputHelpDisplay.drawInputHelpElement = Utils.overwrittenFunction(
        InputHelpDisplay.drawInputHelpElement,
        function(display, superFunc, posX, posY, helpElement, ...)
            if helpElement.actionName ~= InputAction.ADS_ADJUST_THROTTLE
                    or helpElement.keys == nil or #helpElement.keys == 0 then
                return superFunc(display, posX, posY, helpElement, ...)
            end

            local keyText = table.concat(helpElement.keys, " + ")
                .. " + " .. g_i18n:getText("ads_throttle_wheel_input")
            if cachedSource ~= helpElement or cachedKeyText ~= keyText then
                cachedSource, cachedKeyText = helpElement, keyText
                cachedElement = {}
                -- Display-manager elements are shared; decorate a private copy.
                for key, value in pairs(helpElement) do
                    cachedElement[key] = value
                end
                cachedElement.keys = {keyText}
            end

            return superFunc(display, posX, posY, cachedElement, ...)
        end
    )

    ADS_ThrottleControl.inputHelpHooksInstalled = true
end
