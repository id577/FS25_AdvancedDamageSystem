-- ==========================================================
--                  EASY DEVELOPMENT CONTROLS
-- ==========================================================
-- Only Easy Dev's server-side hours command may bypass ADS's native
-- operating-time guard. Keep its validation, replies and client requests;
-- synchronize both counters through the existing ADS vehicle-state stream.
-- The Vehicles page adds a current-vehicle reinitialization button below
-- Remove Vehicles. It uses the existing history initializer and admin request;
-- no Easy Dev files, ADS save fields or network layouts are changed.

ADS_Compat_EasyDevControls = ADS_Compat_EasyDevControls or {}

local M = ADS_Compat_EasyDevControls
local successCode
local easyDevEnvironment

M.modName = "FS25_EasyDevControls"

-- ==========================================================
--                       OPERATING TIME
-- ==========================================================

function M.setVehicleOperatingTime(self, superFunc, vehicle, operatingTime)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if not self.isServer or vehicle == nil or not vehicle.isServer or spec == nil
        or vehicle:getIsADSExcluded() then
        return superFunc(self, vehicle, operatingTime)
    end

    -- Restore the guard even if Easy Dev or another hook raises an error.
    local previousWritePermission = spec._allowAdsOperatingTimeWrite
    spec._allowAdsOperatingTimeWrite = true
    local ok, message, errorCode = pcall(superFunc, self, vehicle, operatingTime)
    spec._allowAdsOperatingTimeWrite = previousWritePermission
    if not ok then
        error(message, 0)
    end

    if errorCode == successCode then
        -- Adopt the value accepted by the native setter, including zero and
        -- decreases. Real hours normally advance independently of time scale.
        spec.realOperatingTime = vehicle:getOperatingTime()
        ADS_VehicleState.raiseDirty(vehicle)
    end

    return message, errorCode
end

-- ==========================================================
--                   VEHICLE REINITIALIZATION
-- ==========================================================

local function canReinitialize(vehicle)
    local mission = g_currentMission
    return mission ~= nil and (not mission.missionDynamicInfo.isMultiplayer or mission.isMasterUser)
        and vehicle ~= nil and vehicle.isDeleted ~= true and vehicle.spec_AdvancedDamageSystem ~= nil
        and vehicle.getIsADSExcluded ~= nil and not vehicle:getIsADSExcluded()
end

function M.onClickReinitializeVehicle(frame)
    -- Capture the object shown by Easy Dev, including its selected implement.
    -- Do not resolve the player's vehicle again after the confirmation closes.
    local vehicle = frame.currentVehicle
    if not frame:getCanShowDialogs() or not canReinitialize(vehicle) then return end

    YesNoDialog.show(function(confirmed)
        if not confirmed or not canReinitialize(vehicle) then return end

        if not g_currentMission:getIsServer() then
            ADS_ConsoleCommandEvent.sendToServer("reinitializeVehicle", nil, nil, vehicle)
            frame:setInfoText(easyDevEnvironment.EasyDevControlsUtils.getText("easyDevControls_serverRequestMessage"))
            return
        end

        local ok, _, reason = AdvancedDamageSystem.reinitializeVehicle(vehicle)
        local message
        if ok or reason == "BUSY" then
            message = string.format(g_i18n:getText("ads_reinitializeVehicles_result"),
                ok and 1 or 0, reason == "BUSY" and 1 or 0, 0)
        else
            message = easyDevEnvironment.EasyDevControlsUtils.getText("easyDevControls_requestFailedMessage")
        end
        frame:setInfoText(message, ok and successCode or easyDevEnvironment.EasyDevControlsErrorCodes.FAILED)
        frame:onUpdateCommands(false)
    end, nil, string.format(g_i18n:getText("ads_reinitializeVehicleConfirm_message"), vehicle:getFullName()),
        g_i18n:getText("ads_reinitializeVehicle_label"))
end

local function addReinitializeButton(frame)
    if frame.adsReinitializeVehicleButton ~= nil then return end
    local template = frame.buttonConfirmRemoveAllVehicles
    local layout = template ~= nil and template.parent or nil
    if layout == nil then return end

    local templateIndex
    for index, element in ipairs(layout.elements) do
        if element == template then templateIndex = index; break end
    end
    if templateIndex == nil then return end

    local button = template:clone(layout)
    button:applyProfile("edc_button")
    button.target = frame
    button.onClickCallback = M.onClickReinitializeVehicle
    button:setText("")
    button.focused = false
    button.highlighted = false
    button.isAlwaysFocusedOnOpen = false
    for _, child in ipairs(button.elements) do
        if child.name == "ignore" and child.setText ~= nil then
            child:setText(g_i18n:getText("ads_reinitializeVehicle_label"))
        end
    end

    -- Spend the existing blank space below Remove Vehicles, keeping the
    -- column's total height and all following controls in their original flow.
    local bottomMargin = template.margin[4]
    template.margin[4] = button.margin[2]
    button.margin[4] = bottomMargin - template.margin[4] - button.size[2] - button.margin[2]
    table.remove(layout.elements, #layout.elements)
    table.insert(layout.elements, templateIndex + 1, button)
    frame.adsReinitializeVehicleButton = button
    button:onGuiSetupFinished()
    layout:invalidateLayout()
end

function M.onUpdateVehicleCommands(frame)
    addReinitializeButton(frame)
    local button = frame.adsReinitializeVehicleButton
    if button ~= nil then
        -- This hook runs on page open, vehicle selection and permission changes.
        local disabled = not canReinitialize(frame.currentVehicle)
        local changed = button.disabled ~= disabled
        button:setDisabled(disabled)
        if changed then button.parent:invalidateLayout() end
    end
end

-- ==========================================================
--                         INSTALLATION
-- ==========================================================

function M.install(env)
    local controls = env.EasyDevControls
    local errorCodes = env.EasyDevControlsErrorCodes
    if type(controls) ~= "table" or type(controls.setVehicleOperatingTime) ~= "function"
        or type(errorCodes) ~= "table" or errorCodes.SUCCESS == nil then
        return false
    end

    easyDevEnvironment = env
    successCode = errorCodes.SUCCESS
    if not controls.adsOperatingTimeCompatInstalled then
        controls.setVehicleOperatingTime = Utils.overwrittenFunction(
            controls.setVehicleOperatingTime, M.setVehicleOperatingTime
        )
        controls.adsOperatingTimeCompatInstalled = true
    end

    local frameClass = env.EasyDevControlsVehiclesFrame
    if type(frameClass) ~= "table" or type(frameClass.onUpdateCommands) ~= "function" then
        return false
    end
    if not frameClass.adsReinitializeCompatInstalled then
        frameClass.onUpdateCommands = Utils.appendedFunction(frameClass.onUpdateCommands, function(frame)
            ADS_Compat.safeCall(M, M.onUpdateVehicleCommands, frame)
        end)
        frameClass.adsReinitializeCompatInstalled = true
    end

    return true
end

ADS_Compat.register(M)
