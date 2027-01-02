-- Routes player actions to the equipped tool and the aimed service point.
-- Ending a field inspection clears only the temporary feedback, keeping tutorial controls active.
-- A visible wheel owns primary input ahead of world controls. Hidden HUD
-- equipment queries run on demand without changing press/release validation.
-- For appliance cartons the wrench opens the preview, then a separate press
-- confirms the spot. Placement reserves primary input until installation ends.
ADS_PlayerInput = ADS_PlayerInput or {}

local M = ADS_PlayerInput

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.INSPECTION_HOLD_THRESHOLD = 600
-- The vehicle search for self-service work (impact wrench in the hands) runs
-- on this interval instead of every frame.
M.SELF_REPAIR_SCAN_INTERVAL = 250

-- ==========================================================
--                         STATE
-- ==========================================================

local adsInspectionVehicle = nil
local adsInspectionActionId = nil
local adsInspectionHoldVehicle = nil
local adsInspectionHoldActivatable = nil
local adsInspectionHoldKey = nil
local adsInspectionHandTool = nil
local adsInspectionHoldTime = 0
local adsInspectionHoldTriggered = false
local adsInspectionConsumeUntilRelease = false
local adsActiveInspectionVehicle = nil
local adsChargerActionId = nil
local adsChargerTarget = nil
local adsChargerPressTarget = nil
local adsJackTarget, adsJackPressTarget = nil, nil
local adsWorldControlPress
local adsJackNextAimTime = 0
local adsChargerHandTool = nil
-- The grip shortcut shares the LP-200 world control with the primary button.
-- Keep ownership until key-up even when installing changes the held tool.
local adsPumpPoint, adsPumpKey
local adsCanisterActionId = nil
local adsCanisterTarget = nil
local adsCanisterHeldTool = nil
local adsHandoverActionId = nil
local adsCaseActionId = nil
local adsCaseClickTime = nil
local adsSkidPressPoint, adsSkidClickTime
-- Holding R with the impact wrench opens the self-service window instead of
-- starting the pre-shift inspection (ADS_PlayerWorkshop).
local adsSelfRepairWrench = nil
local adsSelfRepairBlockText = nil
local adsSelfRepairScanElapsed = math.huge
local adsSelfRepairPreparation = nil
-- Taking/returning a tool can enable this R action during that same press.
-- Wait for release so the holder cannot be activated a second time.
local adsSelfRepairNeedsRelease = false
-- g_time of the last held-R callback. A window opened by the hold takes the
-- input, so the release may never reach this context; a hold that stopped
-- reporting counts as released.
local adsInspectionLastHeldTime = 0
local RELEASE_TIMEOUT_MS = 200
-- Left click with the wrench starts or stops the work on a running
-- self-service order (ADS_PlayerWorkshop work session); aimed at an inspection
-- point or zone of the wrench inspection (ADS_ServicePointHud) it works that point.
local adsWorkActionId = nil
local adsWorkHandTool = nil
local adsWorkTargetVehicle = nil
local adsWallPlacementInput = false
-- Held tool whose left click could not be registered because another event with
-- the same action and trigger setup already holds it. The tool registers again
-- once that event is gone instead of staying without input.
local adsWorkPendingTool = nil
local adsWorkRetryTime = 0
-- Input controls of the door whose F1 line is hidden while the drain hose is held.
local adsHiddenDoorControls = nil
local WORK_ACTION_RETRY_MS = 250
local adsPointPress = false
-- The native hands pick up on release only and keep no press state of their
-- own. A release is passed on only after the hands saw its press: a press
-- that began on another tool (a part whose install ends mid-click) must not
-- lift the aimed object, a vehicle included under super strength.
local adsHandsPickupPress = false
local adsServicePointsActionId, adsServicePointsTextKey
local adsKeyDownOrder = {}
local adsKeySequence, adsInputFrameSequence = 0, 0
local adsServicePointsConsumedKey, adsServicePointsConsumedPress

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function adsResetInspectionHoldState()
    adsInspectionHoldVehicle = nil
    adsInspectionHoldActivatable = nil
    adsInspectionHoldKey = nil
    adsInspectionHoldTime = 0
    adsInspectionHoldTriggered = false
end


-- Holder transfers can happen before either the next player tick or this
-- action's release callback. Check the actual hand tool in both paths; a
-- newly enabled inspection action must not replay the native return press.
local function adsSyncInspectionHandTool(player)
    local tool = player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool
    if tool == adsInspectionHandTool then return end
    adsInspectionHandTool = tool
    adsSelfRepairNeedsRelease = true
    adsInspectionConsumeUntilRelease = true
    adsInspectionLastHeldTime = g_time or 0
    adsResetInspectionHoldState()
end

local function adsGetCurrentActivatable()
    local system = g_currentMission ~= nil and g_currentMission.activatableObjectsSystem or nil
    if system == nil then return nil end
    if system.getActivatable ~= nil then return system:getActivatable() end
    return system.currentActivatableObject
end

local function adsActivateCurrentObject(expectedActivatable)
    -- A short press belongs to the action under the cursor when it began.
    -- Looking at another holder before release must not take its tool.
    if expectedActivatable == nil or adsGetCurrentActivatable() ~= expectedActivatable
        or (expectedActivatable.getIsActivatable ~= nil and not expectedActivatable:getIsActivatable()) then
        return
    end
    local system = g_currentMission.activatableObjectsSystem
    if system.onActivateObjectInput ~= nil then
        system:onActivateObjectInput(InputAction.ACTIVATE_OBJECT, 1, nil, false)
    elseif expectedActivatable.run ~= nil then
        expectedActivatable:run()
    end
end

function M.getActiveWallPlacement()
    if ADS_HeaterDelivery ~= nil and ADS_HeaterDelivery.isActive() then return ADS_HeaterDelivery end
    if ADS_WasteOilDelivery ~= nil and ADS_WasteOilDelivery.isActive() then return ADS_WasteOilDelivery end
    if ADS_InstallationBox ~= nil and ADS_InstallationBox.isActive() then return ADS_InstallationBox end
end

local function adsActiveDrumPlacement()
    if ADS_DrumPlacement ~= nil and ADS_DrumPlacement.isActive() then return ADS_DrumPlacement end
end

local function adsActivePlacement()
    return M.getActiveWallPlacement() or adsActiveDrumPlacement()
end

local function adsActiveWallInstallation()
    return ADS_WasteOilDelivery ~= nil and ADS_WasteOilDelivery.isBusy()
        or ADS_WallMount ~= nil and ADS_WallMount.getActiveInstallation ~= nil
        and ADS_WallMount.getActiveInstallation()
end

local function adsHasCaseAction(player)
    return ADS_ToolCase ~= nil and ADS_ToolCase.getLookAction(player) ~= nil
end

local function adsHasEquipmentAction(player)
    return (ADS_OilDrainCart ~= nil and ADS_OilDrainCart.getLookAction(player) ~= nil) or adsHasCaseAction(player)
end

local function adsGetCaseChoice(player)
    return ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getCaseChoice(player) or nil
end

local function adsOnInputCaseSelect(inputComponent, _, inputValue)
    if inputValue > 0 and adsGetCaseChoice(inputComponent.player) ~= nil then
        adsCaseClickTime = g_time
        ADS_ServicePointHud.selectCaseChoice(inputComponent.player)
    end
end

local function adsCaseOwnsPrimary(player)
    return player ~= nil and player == g_localPlayer
        and ((adsCaseClickTime ~= nil and adsCaseClickTime == g_time) or adsGetCaseChoice(player) ~= nil)
end

local function adsGetSkidPoint(player, forHint)
    if player ~= nil and player == g_localPlayer and ADS_ServicePointHud ~= nil
        and ADS_ServicePointHud.getSkidHolderPoints ~= nil then
        local _, point = ADS_ServicePointHud.getSkidHolderPoints(player, forHint, forHint)
        return point
    end
end

local function adsOnSkidPrimary(player, inputValue)
    if player == nil or player ~= g_localPlayer then return false end
    if inputValue > 0 then
        local point = adsGetSkidPoint(player)
        adsSkidPressPoint = point ~= nil and not adsCaseOwnsPrimary(player) and point or nil
        return adsSkidPressPoint ~= nil
    end
    local pressed = adsSkidPressPoint
    if pressed == nil then return adsSkidClickTime ~= nil and adsSkidClickTime == g_time end
    adsSkidPressPoint = nil
    adsSkidClickTime = g_time
    local point = adsGetSkidPoint(player)
    if point ~= nil and point.holder == pressed.holder and point.take == pressed.take
        and point.connected == pressed.connected and point.station == pressed.station
        and point.lightOn == pressed.lightOn and point.craneDeployed == pressed.craneDeployed then
        ADS_FieldServiceSkid.activateHolderPoint(player, point)
    end
    return true
end

local function adsUpdateCaseAction(player)
    if ADS_ServicePointHud == nil then return end
    ADS_ServicePointHud.updateCase(player)
    if adsCaseActionId == nil then return end
    local text = adsGetCaseChoice(player)
    g_inputBinding:setActionEventActive(adsCaseActionId, text ~= nil)
    if text ~= nil then g_inputBinding:setActionEventText(adsCaseActionId, text) end
end

local function adsClearCaseAction()
    adsCaseClickTime = nil
    if ADS_ServicePointHud ~= nil then ADS_ServicePointHud.clearCase() end
    if adsCaseActionId ~= nil then g_inputBinding:setActionEventActive(adsCaseActionId, false) end
end

-- ==========================================================
--                         VEHICLE TARGETING
-- ==========================================================

local function adsGetInspectionVehicleFromTargeter(player)
    local object = nil

    if player.targeter ~= nil then
        local node = player.targeter:getClosestTargetedNodeFromType(PlayerInputComponent)

        if node ~= nil then
            object = g_currentMission:getNodeObject(node)
        end
    end

    if object == nil then
        return nil
    end

    if not ADS_ServicePoints.canOpenVehicleMenu(object, player) then return nil end

    return object
end

-- ==========================================================
--                         INSPECTION LIFECYCLE
-- ==========================================================

function M.startInspection(vehicle)
    if adsActiveInspectionVehicle ~= nil or adsSelfRepairPreparation ~= nil then return false end
    if vehicle == nil then return false end
    local start = vehicle.startFieldVisualInspectionProcess
    if start == nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        start = ADS_Consumables.startFieldVisualInspectionProcess
    end
    if start ~= nil and start(vehicle) then
        adsActiveInspectionVehicle = vehicle
        return true
    end
    return false
end

function M.getInspectionProgress(vehicle)
    if vehicle == nil or vehicle ~= adsActiveInspectionVehicle then return nil end
    local inspection = ADS_Consumables.getFieldVisualInspection(vehicle)
    if inspection ~= nil and inspection.isActive then
        return inspection.elapsedTime / math.max(inspection.duration, 1)
    end
end

local function adsUpdateServicePointsAction()
    if adsServicePointsActionId == nil then return end
    local key = ADS_ServicePointHud.getHandsEnabled() and "ads_service_points_hide" or "ads_service_points_show"
    if key ~= adsServicePointsTextKey then
        adsServicePointsTextKey = key
        g_inputBinding:setActionEventText(adsServicePointsActionId, g_i18n:getText(key))
    end
end

local function adsGetKeyboardKey(axis)
    if axis ~= nil and axis:sub(1, 4) == "KEY_" then return Input[axis] end
end

local function adsGetBindingKey(binding)
    local axes = binding ~= nil and binding.axisNames or nil
    return axes ~= nil and adsGetKeyboardKey(axes[#axes]) or nil
end

function M.onKeyEvent(key, isDown)
    if key == nil then return end
    if not isDown then
        adsKeyDownOrder[key] = nil
        if key == adsPumpKey then adsPumpKey = nil end
    elseif adsKeyDownOrder[key] == nil then
        adsKeySequence = adsKeySequence + 1
        adsKeyDownOrder[key] = adsKeySequence
    end
end

local function adsIsServicePointsKeyConsumed(binding, inputValue)
    local key = adsGetBindingKey(binding)
    return key ~= nil and key == adsServicePointsConsumedKey
        and (inputValue <= 0 or adsKeyDownOrder[key] == adsServicePointsConsumedPress)
end

local function adsOnInputServicePoints(inputComponent, _, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    local player = inputComponent.player
    if not player.isControlled or player:getIsInVehicle() or g_gui:getIsGuiVisible() then return end
    if inputValue <= 0 then return end

    local key = adsGetBindingKey(binding)
    if key ~= nil then
        local press = adsKeyDownOrder[key]
        -- A shared inspection/grip key stays consumed even after the modifier is released.
        adsServicePointsConsumedKey, adsServicePointsConsumedPress = key, press
        if adsInspectionHoldKey == key then adsResetInspectionHoldState() end

        local axes = binding.axisNames
        if #axes > 1 then
            -- GIANTS can activate a chord when either key completes it. Only a new
            -- press of the binding's primary key may toggle the points.
            if press == nil or press <= adsInputFrameSequence then return end
            for i = 1, #axes - 1 do
                local modifierPress = adsKeyDownOrder[adsGetKeyboardKey(axes[i])]
                if modifierPress ~= nil and modifierPress > press then return end
            end
        end
    end
    ADS_ServicePointHud.toggleHands()
    if not ADS_ServicePointHud.getHandsEnabled() and ADS_Tutorial ~= nil then
        ADS_Tutorial:onServicePointsHidden(binding)
    end
    adsUpdateServicePointsAction()
end

local function adsCancelActiveInspection(reasonText)
    local vehicle = adsActiveInspectionVehicle
    if vehicle ~= nil then ADS_Consumables.cancelFieldVisualInspection(vehicle) end

    adsActiveInspectionVehicle = nil
    ADS_Hud.clearFieldInspectionActivity()

    if reasonText ~= nil and reasonText ~= "" then
        ADS_Hud.showToolNotice(reasonText, 1500, "stopped")
    else
        ADS_Hud.hideNotification(true)
    end
end

local function adsCompleteActiveInspection()
    local vehicle = adsActiveInspectionVehicle
    if vehicle == nil or vehicle.isDeleted then
        adsCancelActiveInspection()
        return
    end

    ADS_Consumables.completeFieldVisualInspection(vehicle)
    -- The automatic inspection reveals every manual inspection point.
    if ADS_ServicePointHud ~= nil and ADS_ServicePointHud.revealManualPoints ~= nil then
        ADS_ServicePointHud.revealManualPoints(vehicle)
    end

    adsActiveInspectionVehicle = nil
    ADS_Hud.clearFieldInspectionActivity()
    ADS_Hud.hideNotification(true)

    if ADS_InspectionDialog ~= nil then
        ADS_InspectionDialog.show(vehicle)
    end
end

local function adsUpdateActiveInspection(inputComponent, dt)
    local vehicle = adsActiveInspectionVehicle
    if vehicle == nil or vehicle.isDeleted then
        adsCancelActiveInspection()
        return
    end

    local inspection = ADS_Consumables.getFieldVisualInspection(vehicle)
    local player = inputComponent.player

    if inspection == nil or not inspection.isActive then
        adsCancelActiveInspection()
        return
    end

    if player == nil or not player.isControlled then
        adsCancelActiveInspection()
        return
    end

    if player:getIsInVehicle() or player:getAreHandsHoldingObject() or player:getIsHoldingHandTool() then
        adsCancelActiveInspection(g_i18n:getText("ads_field_inspection_cancelled"))
        return
    end

    local currentTargetVehicle = adsGetInspectionVehicleFromTargeter(player)
    if currentTargetVehicle ~= vehicle
        and not (ADS_ServicePointHud ~= nil and ADS_ServicePointHud.isInspectionTarget(vehicle)) then
        adsCancelActiveInspection(g_i18n:getText("ads_field_inspection_cancelled"))
        return
    end

    if player.rootNode == nil then
        adsCancelActiveInspection(g_i18n:getText("ads_field_inspection_cancelled"))
        return
    end

    local px, py, pz = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, px, py, pz)
    -- Use the same body-bounds reach as the visible pre-shift path.
    if distance == nil or distance > ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE then
        adsCancelActiveInspection(g_i18n:getText("ads_field_inspection_cancelled"))
        return
    end

    local elapsedTime, duration, isComplete = ADS_Consumables.advanceFieldVisualInspection(vehicle, dt)
    if elapsedTime == nil then
        adsCancelActiveInspection()
        return
    end

    ADS_Hud.setFieldInspectionActivity(elapsedTime / math.max(duration, 1))

    if isComplete then
        adsCompleteActiveInspection()
    end
end

-- ==========================================================
--                    CONNECTED CHARGER
-- ==========================================================

local function adsOnInputChargerDisconnect(inputComponent, actionName, inputValue)
    if ADS_MobileCharger == nil then return end
    local tool, target = ADS_MobileCharger.getDisconnectTarget(inputComponent.player)
    if inputValue > 0 then
        adsChargerPressTarget = tool ~= nil and target == adsChargerTarget and target or nil
        return
    end
    local pressed = adsChargerPressTarget
    adsChargerPressTarget = nil
    if pressed == nil then return end
    if tool == nil or target ~= pressed then return end
    -- the released clamps go into the player's hands
    adsHandTools.requestParkedChargerAction(tool, "jumperDisconnect", target)
end

local function adsOnWorldControlPrimary(player, inputValue, heldTool)
    if adsWorldControlPress ~= nil then
        local pressed = adsWorldControlPress
        if pressed.heldTool ~= heldTool then
            adsWorldControlPress = nil
        else
            if inputValue <= 0 then
                adsWorldControlPress = nil
                ADS_ServicePointHud.activateWorldControl(player, pressed.point, pressed.label, pressed.tool, pressed.returning, pressed.expected)
            end
            return true
        end
    end
    if inputValue <= 0 or player ~= g_localPlayer or ADS_ServicePointHud == nil
        or ADS_ServicePointHud.getWorldControlFocus == nil then return false end
    local point = ADS_ServicePointHud.getWorldControlFocus(player, true)
    if point ~= nil and ((heldTool == nil and not point.returning) or (point.returning and point.tool == heldTool)) then
        adsWorldControlPress = {point = point, label = point.label, tool = point.tool, heldTool = heldTool,
            returning = point.returning, expected = point.expected}
        return true
    end
    return false
end

-- Route the existing primary action without registering a separate binding.
local function adsOnHandsPrimaryAction(hands, originalCallback, actionName, inputValue, ...)
    local player = hands:getCarryingPlayer()
    local pickupPressed = adsHandsPickupPress
    if inputValue <= 0 then adsHandsPickupPress = false end
    if adsPointPress then
        if inputValue <= 0 then adsPointPress = false end
        return
    end
    -- An active preview owns the press and consumes the matching release.
    local placement = adsActiveDrumPlacement()
    if player == g_localPlayer and placement then
        if inputValue > 0 then
            adsPointPress = true
            placement.confirm()
        end
        return
    end
    if adsJackPressTarget ~= nil then
        if inputValue <= 0 then
            local pressed = adsJackPressTarget
            adsJackPressTarget = nil
            if ADS_TractorJack.getTarget(player) == pressed
                and ADS_TractorJack.getActionKey(pressed, ADS_TractorJack.ACTION.PUMP) ~= nil then
                ADS_TractorJack.request(player, pressed, ADS_TractorJack.ACTION.PUMP)
            end
        end
        return
    end
    if inputValue > 0 and player == g_localPlayer and ADS_ServicePointHud and ADS_ServicePointHud.resolveDeferredControls then
        ADS_ServicePointHud.resolveDeferredControls(player)
    end
    if adsOnWorldControlPrimary(player, inputValue) then return end
    -- A dimmed sector of an open tool case / tool box wheel: the click only says "no".
    if player == g_localPlayer and ADS_ServicePointHud ~= nil and ADS_ServicePointHud.isDeniedCaseChoice ~= nil
        and ADS_ServicePointHud.isDeniedCaseChoice(player) then
        if inputValue > 0 then ADS_ServicePointHud.playDenied() end
        return
    end
    if inputValue > 0 and player == g_localPlayer and ADS_ServicePointHud ~= nil
        and ADS_ServicePointHud.takeAtPickupPoint ~= nil and ADS_ServicePointHud.takeAtPickupPoint(player) then
        adsPointPress = true
        return
    end
    if player == g_localPlayer and ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getFocus() ~= nil then
        if inputValue > 0 then
            adsPointPress = true
            ADS_ServicePointHud.startAction(player)
        end
        return
    end
    if player == g_localPlayer and ADS_ServicePointHud and ADS_ServicePointHud.hasExclusiveWheel
        and ADS_ServicePointHud.hasExclusiveWheel(player) then return end
    local tool = ADS_MobileCharger ~= nil and ADS_MobileCharger.getDisconnectTarget(player) or nil
    if tool ~= nil or adsChargerPressTarget ~= nil then
        adsOnInputChargerDisconnect({player = player}, actionName, inputValue)
        return
    end
    if inputValue > 0 and adsJackTarget ~= nil then
        local key = ADS_TractorJack.getActionKey(adsJackTarget, ADS_TractorJack.ACTION.PUMP)
        if key ~= nil then
            adsJackPressTarget = adsJackTarget
            return
        end
    end
    -- Vanilla hands pick up/drop on release. The additional press callback
    -- only arms ADS interactions and must not pick up ordinary objects.
    if inputValue > 0 then
        adsHandsPickupPress = true
        return
    end
    if pickupPressed then return originalCallback(hands, actionName, inputValue, ...) end
end

local function adsUpdateHandsAction(player)
    adsChargerTarget = nil
    if adsChargerActionId == nil then return end
    if adsChargerHandTool == nil or adsChargerHandTool.isDeleted or not adsChargerHandTool:getIsHeld() then
        adsChargerActionId, adsChargerHandTool, adsChargerPressTarget = nil, nil, nil
        adsJackPressTarget, adsWorldControlPress = nil, nil
        return
    end
    local placement = adsActiveDrumPlacement()
    if placement then
        g_inputBinding:setActionEventActive(adsChargerActionId, true)
        g_inputBinding:setActionEventText(adsChargerActionId, g_i18n:getText(placement.ACTION or "ads_barrel_ground_action"))
        return
    end
    if ADS_ServicePointHud and ADS_ServicePointHud.hasDeferredControls and ADS_ServicePointHud.hasDeferredControls(player) then
        -- No visible hint, but primary must still reach a wall control even
        -- if native hands found no physics shape under the reticle.
        g_inputBinding:setActionEventActive(adsChargerActionId, true)
    end
    local shutterTitle = ADS_DailyShutters ~= nil and ADS_DailyShutters.getFocusTitle(player)
    if shutterTitle then
        g_inputBinding:setActionEventActive(adsChargerActionId, true)
        g_inputBinding:setActionEventText(adsChargerActionId, shutterTitle)
        return
    end
    local skidPoint = adsGetSkidPoint(player, true)
    if skidPoint ~= nil or adsSkidPressPoint ~= nil then
        g_inputBinding:setActionEventActive(adsChargerActionId, true)
        if skidPoint ~= nil then g_inputBinding:setActionEventText(adsChargerActionId, skidPoint.title) end
        return
    end
    local control = ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getWorldControlFocus ~= nil
        and ADS_ServicePointHud.getWorldControlFocus(player) or nil
    if control ~= nil or adsWorldControlPress ~= nil then
        g_inputBinding:setActionEventActive(adsChargerActionId, true)
        if control ~= nil then
            local label = control.text or control.kind == "holder" and control.label or g_i18n:getText(control.label)
            g_inputBinding:setActionEventText(adsChargerActionId, label)
        end
        return
    end
    local pickupTarget, pickupLabel
    if ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getPickupFocus ~= nil then
        pickupTarget, pickupLabel = ADS_ServicePointHud.getPickupFocus(player)
    end
    if pickupTarget ~= nil then
        g_inputBinding:setActionEventActive(adsChargerActionId, true)
        g_inputBinding:setActionEventText(adsChargerActionId, pickupLabel ~= nil and g_i18n:getText(pickupLabel)
            or ADS_Canisters.getTakeInHandText(pickupTarget))
        return
    end
    local tool, target
    if ADS_MobileCharger ~= nil then tool, target = ADS_MobileCharger.getDisconnectTarget(player) end
    if tool == nil then
        if ADS_ServicePointHud ~= nil then
            local pointVehicle, _, label = ADS_ServicePointHud.getFocus()
            if pointVehicle ~= nil then
                g_inputBinding:setActionEventActive(adsChargerActionId, true)
                g_inputBinding:setActionEventText(adsChargerActionId, g_i18n:getText(label))
                return
            end
        end
        local jackKey
        if adsJackTarget ~= nil then
            jackKey = ADS_TractorJack.getActionKey(adsJackTarget, ADS_TractorJack.ACTION.PUMP)
        end
        if adsChargerPressTarget ~= nil or adsJackPressTarget ~= nil or jackKey ~= nil then
            g_inputBinding:setActionEventActive(adsChargerActionId, true)
        end
        if jackKey ~= nil then
            g_inputBinding:setActionEventText(adsChargerActionId, g_i18n:getText(jackKey))
        end
        return
    end
    g_inputBinding:setActionEventActive(adsChargerActionId, true)
    adsChargerTarget = target
    local text = string.format(g_i18n:getText("ads_hint_jumper_disconnect"), target:getFullName())
    g_inputBinding:setActionEventText(adsChargerActionId, text)
    if ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        ADS_Hud.showHandActionContext(target:getFullName(), "images/icons/workshop/workshop_performance_battery_charge.dds",
            InputAction.ACTIVATE_HANDTOOL, g_i18n:getText("ads_action_jumper_disconnect"))
    end
end

-- ==========================================================
--                     CANISTER GRIP AND JACK
-- ==========================================================

-- The nearby trolley registers a separate native ACTIVATE_OBJECT action.
-- It must yield both while aiming and through a grip change on the same press.
function M.ownsDrumPumpInput()
    if adsPumpPoint ~= nil or adsPumpKey ~= nil or adsActivePlacement() or adsActiveWallInstallation() then return true end
    -- Away from a socket the same shortcut puts the held pump down.
    local grip = adsCanisterHeldTool ~= nil and adsCanisterHeldTool[ADS_Canisters.HAND_TOOL_SPEC_NAME] or nil
    return grip ~= nil and (grip.isDrumPump == true or grip.pumpLabel ~= nil)
end

-- R takes or puts down an item of the hands, so a drum transfer must not use
-- the same press.
function M.ownsGripInput()
    return M.ownsDrumPumpInput() or adsCanisterHeldTool ~= nil or adsCanisterTarget ~= nil
end

-- One action toggles the firm grip: take the targeted or hand-carried
-- canister into the hand, or put the held one down.
local function adsUpdateCanisterAction(player)
    adsPumpPoint = nil
    adsCanisterTarget = nil
    adsCanisterHeldTool = nil

    local placement = adsActivePlacement()
    if placement then
        if ADS_ServicePointHud ~= nil and ADS_ServicePointHud.clearPickupPoints ~= nil then ADS_ServicePointHud.clearPickupPoints() end
        if adsCanisterActionId ~= nil then
            g_inputBinding:setActionEventActive(adsCanisterActionId, true)
            g_inputBinding:setActionEventText(adsCanisterActionId, g_i18n:getText(placement.CANCEL or "ads_drum_place_cancel"))
            g_inputBinding:setActionEventTextVisibility(adsCanisterActionId, true)
        end
        return
    end

    local drainCart = ADS_OilDrainCart ~= nil and ADS_OilDrainCart.getLookAction(player)
    local caseAction = adsHasCaseAction(player)
    if adsActiveInspectionVehicle ~= nil or drainCart or caseAction then
        if ADS_ServicePointHud ~= nil then
            if drainCart and adsActiveInspectionVehicle == nil and not caseAction
                and ADS_ServicePointHud.updatePickupPoints ~= nil then
                ADS_ServicePointHud.updatePickupPoints(player, nil, drainCart)
            elseif ADS_ServicePointHud.clearPickupPoints ~= nil then
                ADS_ServicePointHud.clearPickupPoints()
            end
        end
        if adsCanisterActionId ~= nil then g_inputBinding:setActionEventActive(adsCanisterActionId, false) end
        return
    end

    local text = nil
    if ADS_Canisters ~= nil and player.isControlled and not player:getIsInVehicle() then
        local heldHandTool = player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool
        -- R held with the impact wrench opens self-service; the wrench is put
        -- down with its own hand tool action (ACTIVATE_HANDTOOL_SECONDARY).
        local isWrench = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isImpactWrench(heldHandTool)
        if ADS_Canisters.isCanisterHandTool(heldHandTool) and not isWrench then
            adsCanisterHeldTool = heldHandTool
            text = ADS_Canisters.getPutDownText(heldHandTool)
        elseif not player:getIsHoldingHandTool() then
            adsCanisterTarget = ADS_Canisters.getTargetCanister(player)
            if adsCanisterTarget ~= nil then
                text = ADS_Canisters.getTakeInHandText(adsCanisterTarget)
            end
        end
    end
    local pickupTarget
    if ADS_ServicePointHud ~= nil and ADS_ServicePointHud.updatePickupPoints ~= nil then
        ADS_ServicePointHud.updatePickupPoints(player, adsCanisterTarget, nil, adsWorldControlPress ~= nil)
        pickupTarget = ADS_ServicePointHud.getPickupFocus(player)
    end
    if adsCanisterActionId == nil then return end
    local point = ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getWorldControlFocus ~= nil
        and ADS_ServicePointHud.getWorldControlFocus(player) or nil
    if point ~= nil and point.kind == "drumPump" then
        adsPumpPoint = point
        text = g_i18n:getText(point.label)
    end
    if text == nil and adsJackTarget ~= nil then
        local jackKey = ADS_TractorJack.getActionKey(adsJackTarget, ADS_TractorJack.ACTION.ANCHOR_OR_LOWER)
        if jackKey ~= nil then text = g_i18n:getText(jackKey) end
    end

    g_inputBinding:setActionEventActive(adsCanisterActionId, text ~= nil)
    if text ~= nil then
        g_inputBinding:setActionEventText(adsCanisterActionId, text)
    end
    -- A held item already lists "Put down" through its own hand tool action
    -- (ACTIVATE_HANDTOOL_SECONDARY, bound on every device). This action still
    -- releases it, but stays out of the help list to avoid a duplicate entry.
    g_inputBinding:setActionEventTextVisibility(adsCanisterActionId,
        adsPumpPoint ~= nil or (adsCanisterHeldTool == nil and (adsCanisterTarget == nil or adsCanisterTarget ~= pickupTarget)))
end

-- Ctrl + G destroys the held item (ADS_ITEM_DESTROY); Ctrl + R must not
-- put it down when the grip action is bound to R.
local function adsIsCtrlPressed()
    return Input ~= nil and Input.isKeyPressed ~= nil
        and (Input.isKeyPressed(Input.KEY_lctrl) or Input.isKeyPressed(Input.KEY_rctrl))
end

local function adsOnInputCanisterGrip(inputComponent, actionName, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    if adsActiveWallInstallation() or adsIsCtrlPressed() or adsIsServicePointsKeyConsumed(binding, inputValue)
        or (not adsActivePlacement() and adsHasEquipmentAction(inputComponent.player)) then
        return
    end

    if adsPumpKey ~= nil or inputValue <= 0 then return end
    if M.ownsDrumPumpInput() then
        local key = adsGetBindingKey(binding)
        if key ~= nil and adsKeyDownOrder[key] ~= nil then adsPumpKey = key end
        adsResetInspectionHoldState()
    end
    local placement = adsActivePlacement()
    if placement then
        placement.cancel()
    elseif adsPumpPoint ~= nil then
        -- Recheck the exact socket, sight line and hands. Losing focus must
        -- cancel the request, never drop the pump or pick up another item.
        local point = adsPumpPoint
        ADS_ServicePointHud.activateWorldControl(inputComponent.player, point, point.label, point.tool, point.returning)
    elseif adsCanisterHeldTool ~= nil then
        ADS_Canisters.requestRelease(adsCanisterHeldTool)
    elseif adsCanisterTarget ~= nil then
        if ADS_Canisters.getTargetCanister(inputComponent.player) == adsCanisterTarget then
            ADS_Canisters.requestGrip(inputComponent.player, adsCanisterTarget)
        end
    elseif adsJackTarget ~= nil and ADS_TractorJack.getTarget(inputComponent.player) == adsJackTarget then
        ADS_TractorJack.request(inputComponent.player, adsJackTarget, ADS_TractorJack.ACTION.ANCHOR_OR_LOWER)
    end
end

-- ==========================================================
--                    SALE AND DISPOSAL
-- ==========================================================

-- G is independent of R: a loaded part pallet must offer extraction even
-- while its sale is available. The existing pallet scan owns the target.
local function adsGetHandoverText(player)
    if not player.isControlled or player:getIsInVehicle() or adsActiveInspectionVehicle ~= nil
        or adsSelfRepairPreparation ~= nil or ADS_OilBarrels == nil
        or M.getActiveWallPlacement() or adsActiveWallInstallation() then return nil end
    return ADS_OilBarrels.getHandoverActionText(player)
end

local function adsUpdateHandoverAction(player)
    if adsHandoverActionId == nil then return end
    local text = adsGetHandoverText(player)
    g_inputBinding:setActionEventActive(adsHandoverActionId, text ~= nil)
    if text ~= nil then g_inputBinding:setActionEventText(adsHandoverActionId, text) end
end

local function adsOnInputHandover(inputComponent, actionName, inputValue)
    -- Ctrl+G retains the explicit held-item destruction action.
    if inputValue <= 0 or adsIsCtrlPressed() or adsGetHandoverText(inputComponent.player) == nil then return end
    ADS_OilBarrels.requestHandover(inputComponent.player)
end

-- ==========================================================
--                         INPUT CALLBACKS
-- ==========================================================

-- Like the visual inspection, the hold starts a timed activity which
-- continues after R is released. Only its lightweight progress runs per frame.
local function adsCancelSelfRepairPreparation()
    adsSelfRepairPreparation = nil
    ADS_Hud.clearFieldInspectionActivity()
end

local function adsTriggerSelfRepair(vehicle)
    if adsSelfRepairBlockText ~= nil then
        ADS_Hud.showNotification(adsSelfRepairBlockText, 1500)
        return
    end
    if ADS_PlayerWorkshop.hasActiveWork(vehicle, true) then
        return
    end
    adsSelfRepairPreparation = {vehicle = vehicle, wrench = adsSelfRepairWrench, elapsed = 0, checkElapsed = 0}
    ADS_Hud.clearHandActionHint()
    ADS_Hud.setFieldInspectionActivity(0, g_i18n:getText("ads_self_repair_preparing"), "workshop_repair.dds")
end

local function adsUpdateSelfRepairPreparation(inputComponent, dt)
    local activity = adsSelfRepairPreparation
    if activity == nil then
        return
    end
    local player = inputComponent.player
    local held = player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool
    if not player.isControlled or player:getIsInVehicle() or held ~= activity.wrench
        or not player:getIsHoldingHandTool() or activity.vehicle.isDeleted then
        adsCancelSelfRepairPreparation()
        return
    end
    activity.elapsed = activity.elapsed + dt
    activity.checkElapsed = activity.checkElapsed + dt
    local duration = ADS_PlayerWorkshop.getOpenDuration()
    -- Check zone/equipment on the existing targeting cadence, and once more
    -- at completion so a stale target can never open the window.
    if activity.checkElapsed >= M.SELF_REPAIR_SCAN_INTERVAL or activity.elapsed >= duration then
        activity.checkElapsed = activity.checkElapsed % M.SELF_REPAIR_SCAN_INTERVAL
        if not ADS_PlayerWorkshop.canPrepareAtVehicle(player, activity.vehicle, held) then
            adsCancelSelfRepairPreparation()
            return
        end
    end
    ADS_Hud.setFieldInspectionActivity(activity.elapsed / duration,
        g_i18n:getText("ads_self_repair_preparing"), "workshop_repair.dds")
    if activity.elapsed >= duration then
        local vehicle = activity.vehicle
        adsCancelSelfRepairPreparation()
        if ADS_WorkshopDialog ~= nil then
            ADS_WorkshopDialog.show(vehicle, AdvancedDamageSystem.WORKSHOP.PLAYER)
        end
    end
end

-- Client: the vehicle the player can work on with the held wrench, searched
-- on the scan interval; between scans the last result stays valid while
-- the vehicle exists.
local function adsUpdateSelfRepairTarget(player, wrench, dt, previousVehicle)
    adsSelfRepairScanElapsed = adsSelfRepairScanElapsed + (dt or 0)
    if adsSelfRepairWrench ~= wrench or adsSelfRepairScanElapsed >= M.SELF_REPAIR_SCAN_INTERVAL then
        adsSelfRepairScanElapsed = adsSelfRepairScanElapsed < math.huge
            and adsSelfRepairScanElapsed % M.SELF_REPAIR_SCAN_INTERVAL or 0
        adsSelfRepairWrench = wrench
        local vehicle = ADS_PlayerWorkshop.findWorkVehicle(player)
        adsSelfRepairBlockText = nil
        return vehicle
    end
    if previousVehicle ~= nil and previousVehicle.isDeleted then
        return nil
    end
    return previousVehicle
end

local function adsGetHeldWrench(player)
    if ADS_PlayerWorkshop == nil or not player:getIsHoldingHandTool() then
        return nil
    end
    local handTool = player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool
    return ADS_PlayerWorkshop.isImpactWrench(handTool) and handTool or nil
end

local function adsIsPointTool(tool)
    return (ADS_ServicePoints ~= nil and ADS_ServicePoints.isDrainTool(tool))
        or (ADS_FieldFilters ~= nil and ADS_FieldFilters.isServiceTool(tool))
        or (ADS_Canisters ~= nil and ADS_Canisters.isPartHandTool(tool))
end

-- The left click action: stop the local work, or start it on the vehicle
-- in front of the player.
local function adsSetWorkAction(targetVehicle)
    adsWorkTargetVehicle = targetVehicle
    if adsWorkActionId == nil then
        return
    end
    -- The game removes the tool's events when it is put away. Do not keep
    -- updating that old event while a part or another tool owns left click.
    if adsWorkHandTool == nil or adsWorkHandTool.isDeleted or not adsWorkHandTool:getIsHeld() then
        adsWorkActionId = nil
        adsWorkHandTool = nil
        return
    end
    if adsIsPointTool(adsWorkHandTool) then
        local point, blockKey, pointLabel = ADS_ServicePointHud.getFocus()
        local canUsePoint = point ~= nil and blockKey == nil
        local isPart = ADS_Canisters ~= nil and ADS_Canisters.isPartHandTool(adsWorkHandTool)
        local installing = isPart and ADS_Canisters.isInstallInProgress(adsWorkHandTool)
        local tightening = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isFastenerTightening ~= nil
            and ADS_PlayerWorkshop.isFastenerTightening()
        -- A blocked point still takes the click (the "denied" sound), without a prompt.
        g_inputBinding:setActionEventActive(adsWorkActionId, point ~= nil or installing or tightening)
        if not isPart then g_inputBinding:setActionEventTextVisibility(adsWorkActionId, canUsePoint or tightening) end
        if tightening then
            g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText("ads_service_point_tighten_fasteners"))
        elseif canUsePoint then
            g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText(pointLabel))
        end
        return
    end
    -- Placement confirmation belongs to the wrench. While it runs, the same
    -- click cannot interact with another object or start work on a vehicle.
    local placement = M.getActiveWallPlacement()
    if placement or adsActiveWallInstallation() then
        g_inputBinding:setActionEventActive(adsWorkActionId, true)
        g_inputBinding:setActionEventTextVisibility(adsWorkActionId, placement ~= nil)
        if placement then g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText(placement.ACTION)) end
        return
    end
    if ADS_WallMount ~= nil and ADS_WallMount.getActiveDismantle() then
        g_inputBinding:setActionEventActive(adsWorkActionId, false)
        return
    end
    local working = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isLocalWorking()
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isFastenerTightening ~= nil
        and ADS_PlayerWorkshop.isFastenerTightening() then
        g_inputBinding:setActionEventActive(adsWorkActionId, true)
        g_inputBinding:setActionEventTextVisibility(adsWorkActionId, true)
        g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText("ads_service_point_tighten_fasteners"))
        return
    end
    local miniGameActive = working and ADS_PlayerWorkshop.isMiniGameActive ~= nil
        and ADS_PlayerWorkshop.isMiniGameActive()
    if ADS_CanisterHandTool ~= nil and ADS_CanisterHandTool.setPutDownActionText ~= nil then
        local putDownText = miniGameActive and g_i18n:getText("ads_self_repair_stop_work")
            or (ADS_Canisters ~= nil and ADS_Canisters.getPutDownText ~= nil
                and ADS_Canisters.getPutDownText(adsWorkHandTool) or nil)
        ADS_CanisterHandTool.setPutDownActionText(adsWorkHandTool, putDownText)
    end
    -- The wrench at an inspection point or zone (ADS_ServicePointHud): the click is the point's.
    local point, blockKey, pointLabel = nil, nil, nil
    if not working and ADS_ServicePointHud ~= nil then point, blockKey, pointLabel = ADS_ServicePointHud.getFocus() end
    if point ~= nil then
        g_inputBinding:setActionEventActive(adsWorkActionId, true)
        g_inputBinding:setActionEventTextVisibility(adsWorkActionId, blockKey == nil)
        if blockKey == nil then g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText(pointLabel)) end
        return
    end
    g_inputBinding:setActionEventTextVisibility(adsWorkActionId, true)
    g_inputBinding:setActionEventActive(adsWorkActionId, working or targetVehicle ~= nil)
    if miniGameActive then
        local actionKey = ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getMiniGameAction ~= nil
            and ADS_ServicePointHud.getMiniGameAction() or nil
        local view = ADS_PlayerWorkshop.getMiniGameView ~= nil and ADS_PlayerWorkshop.getMiniGameView() or nil
        local isInstall = view ~= nil and view.mode == "install"
        local isRepair = view ~= nil and view.mode == "repair"
        local isSeatActive = view ~= nil and view.phase == "seat" and view.seatState == "active"
        local hasSeatAim = view ~= nil and view.phase == "seat" and view.seatAimed == true
        local aimedNode = isRepair and view.aimedIndex ~= nil and view.bolts ~= nil and view.bolts[view.aimedIndex] or nil
        local hasRepairScanAim = isRepair and aimedNode ~= nil and not aimedNode.inspected
            and not aimedNode.inspecting and (view.penaltyMs or 0) <= 0
        local hasRepairAdjustAim = isRepair and aimedNode ~= nil and aimedNode.inspected
            and aimedNode.faulty == true and aimedNode.status == "pending" and (view.penaltyMs or 0) <= 0
        local hasBoltAim = not isRepair and view ~= nil and view.phase ~= "seat"
            and view.aimedIndex ~= nil and (view.penaltyMs or 0) <= 0
        if actionKey ~= nil then
            g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText(actionKey))
            g_inputBinding:setActionEventTextVisibility(adsWorkActionId, true)
        elseif isSeatActive then
            g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText("ads_minigame_action_seat_stop"))
            g_inputBinding:setActionEventTextVisibility(adsWorkActionId, true)
        elseif hasSeatAim then
            g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText("ads_minigame_action_seat"))
            g_inputBinding:setActionEventTextVisibility(adsWorkActionId, true)
        elseif hasRepairScanAim then
            g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText("ads_minigame_action_scan"))
            g_inputBinding:setActionEventTextVisibility(adsWorkActionId, true)
        elseif hasRepairAdjustAim then
            g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText("ads_minigame_action_adjust"))
            g_inputBinding:setActionEventTextVisibility(adsWorkActionId, true)
        elseif hasBoltAim then
            g_inputBinding:setActionEventText(adsWorkActionId,
                g_i18n:getText(isInstall and "ads_minigame_action_tighten" or "ads_minigame_action_unbolt"))
            g_inputBinding:setActionEventTextVisibility(adsWorkActionId, true)
        else
            g_inputBinding:setActionEventTextVisibility(adsWorkActionId, false)
        end
    elseif working then
        g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText("ads_self_repair_stop_work"))
    elseif targetVehicle ~= nil then
        local order = ADS_PlayerWorkshop.getRunningSelfServiceOrder(targetVehicle)
        g_inputBinding:setActionEventText(adsWorkActionId, g_i18n:getText(
            ADS_PlayerWorkshop.hasWorkProgress(order) and "ads_self_repair_resume_work" or "ads_self_repair_start_work"))
    end
end

-- The native context has one action slot: work on an existing order takes
-- precedence over opening the menu. Restrictions and pause reasons retain
-- the ADS explanation panel, without hardcoded key names.
local function adsShowWorkHint(workTarget)
    local icon = "images/icons/workshop/workshop_repair.dds"
    if adsSelfRepairBlockText ~= nil then
        ADS_Hud.setHandActionHint(adsSelfRepairBlockText, icon)
        return
    end

    -- Without a running order there is no context prompt: holding R still opens the
    -- self-service window, and the wrench wheel offers it too.
    if workTarget == nil then
        ADS_Hud.setHandActionHint(nil, icon)
        return
    end
    local inputAction = InputAction.ACTIVATE_HANDTOOL
    local pauseText = nil
    local order = ADS_PlayerWorkshop.getRunningSelfServiceOrder(workTarget)
    local hasProgress = ADS_PlayerWorkshop.hasWorkProgress(order)
    local actionText = g_i18n:getText(hasProgress and "ads_self_repair_resume_work" or "ads_self_repair_start_work")
    if hasProgress then
        pauseText = order.hold ~= nil and ADS_Workshop.formatHoldStatus(order.hold)
            or g_i18n:getText("ads_ws_hold_player_pause")
    end
    ADS_Hud.setHandActionHint(pauseText, icon)
    local vehicle = workTarget or adsInspectionVehicle
    local targetText = vehicle ~= nil and vehicle.getFullName ~= nil and vehicle:getFullName() or ""
    ADS_Hud.showHandActionContext(targetText, icon, inputAction, actionText)
end

local function adsOnInputSelfRepairWork(inputComponent, actionName, inputValue, callbackState, isAnalog)
    if inputValue <= 0 or ADS_PlayerWorkshop == nil or adsGetHeldWrench(inputComponent.player) == nil then
        return
    end
    if ADS_PlayerWorkshop.isLocalWorking() then
        ADS_PlayerWorkshop.requestSession(ADS_PlayerWorkshop.localSession.vehicle, false,
            ADS_PlayerWorkshop.STOP_REASONS.PLAYER)
    elseif adsWorkTargetVehicle ~= nil then
        ADS_PlayerWorkshop.requestSession(adsWorkTargetVehicle, true)
    end
end

-- Of the active left click events, the first registered captures the click. A door
-- or gate in range registered before the tool would take every click, an aimed
-- service point included. Adding it again registers it after the tool: the tool
-- takes the click while a point is aimed (its event is active only then), the
-- door everywhere else, the same way the native hands share it.
local function adsRegisterActivatableAfterTool()
    local system = g_currentMission ~= nil and g_currentMission.activatableObjectsSystem or nil
    local activatable = adsGetCurrentActivatable()
    if activatable == nil or system.removeActivatable == nil or system.addActivatable == nil then
        return
    end
    system:removeActivatable(activatable)
    system:addActivatable(activatable)
end

-- The held drain hose takes every left click, so a door or gate in range must not
-- offer that button in F1. The door registers its event again with a visible text
-- whenever it comes into range, so the hidden state is set on every update.
local function adsUpdateDoorHint(player)
    local controls = nil
    if ADS_DrainHose ~= nil and ADS_DrainHose.getSpec(player:getHeldHandTool()) ~= nil then
        local activatable = adsGetCurrentActivatable()
        local door = activatable ~= nil and activatable.animatedObject or nil
        controls = door ~= nil and door.controls or nil
        if controls ~= nil and controls.posAction ~= InputAction.ACTIVATE_HANDTOOL then controls = nil end
    end
    local previous = adsHiddenDoorControls
    if previous ~= nil and previous ~= controls and previous.posActionEventId ~= nil then
        g_inputBinding:setActionEventTextVisibility(previous.posActionEventId, true)
    end
    if controls ~= nil and controls.posActionEventId ~= nil then
        g_inputBinding:setActionEventTextVisibility(controls.posActionEventId, false)
    end
    adsHiddenDoorControls = controls
end

-- Register primary work input on the held tool itself, so the native hand-tool
-- lifecycle removes it before another held item's primary action is added.
-- click and release, like the native hands: doors and gates register press only,
-- and the input refuses a second event with the same action and trigger setup.
local function adsOnHandToolRegisterActionEvents(handTool)
    -- The drain hose and the battery tester register their own click. A door or
    -- gate already in range must not take it from them.
    if (ADS_DrainHose ~= nil and ADS_DrainHose.getSpec(handTool) ~= nil)
        or (ADS_BatteryTester ~= nil and ADS_BatteryTester.getSpec(handTool) ~= nil) then
        if handTool:getIsActiveForInput(true) then adsRegisterActivatableAfterTool() end
        return
    end
    local isPointTool = adsIsPointTool(handTool)
    if ADS_PlayerWorkshop == nil or (not isPointTool and not ADS_PlayerWorkshop.isImpactWrench(handTool))
        or not handTool:getIsActiveForInput(true) then
        return
    end

    g_inputBinding:beginActionEventsModification(PlayerInputComponent.INPUT_CONTEXT_NAME)
    local wallPress = false
    local success, eventId = handTool:addActionEvent(
        InputAction.ACTIVATE_HANDTOOL,
        handTool,
        function(tool, actionName, inputValue, callbackState, isAnalog)
            local player = tool:getCarryingPlayer()
            if inputValue == 0 and ADS_PlayerWorkshop.isFastenerTightening ~= nil
                and ADS_PlayerWorkshop.isFastenerTightening() then
                ADS_PlayerWorkshop.stopFastenerTighten()
                return
            end
            if isPointTool then
                if inputValue > 0 and player ~= nil and player:getHeldHandTool() == tool then
                    ADS_ServicePointHud.startAction(player)
                end
            elseif player ~= nil and player.inputComponent ~= nil then
                -- A held press may only start the preview or confirm it.
                -- Wait for release even if the click changed the active mode.
                if wallPress then
                    if inputValue <= 0 then wallPress = false end
                    return
                end
                if adsActiveWallInstallation() then return end
                local placement = M.getActiveWallPlacement()
                if placement then
                    if inputValue > 0 and player == g_localPlayer and player:getHeldHandTool() == tool then
                        wallPress = true
                        placement.confirm()
                    end
                    return
                end
                if ADS_WallMount ~= nil and ADS_WallMount.getActiveDismantle() then return end
                if ADS_PlayerWorkshop.isMiniGameActive ~= nil and ADS_PlayerWorkshop.isMiniGameActive() then
                    -- Moving over a button while holding a bolt must still release the bolt.
                    if inputValue > 0 and ADS_ServicePointHud ~= nil and ADS_ServicePointHud.clickMiniGameAction ~= nil
                        and ADS_ServicePointHud.clickMiniGameAction() then return end
                    ADS_PlayerWorkshop.onMiniGameInput(inputValue > 0)
                    return
                end
                -- An aimed inspection point or zone takes the wrench click before the work session.
                if inputValue > 0 and player:getHeldHandTool() == tool and ADS_ServicePointHud ~= nil
                    and ADS_ServicePointHud.getFocus() ~= nil
                    and not ADS_PlayerWorkshop.isLocalWorking() then
                    wallPress = ADS_ServicePointHud.startAction(player) == true
                else
                    adsOnInputSelfRepairWork(player.inputComponent, actionName, inputValue, callbackState, isAnalog)
                end
            end
        end,
        true,
        true,
        false,
        false,
        nil
    )
    adsWorkPendingTool = nil
    if success == false or eventId == nil or eventId == "" then
        adsWorkActionId, adsWorkHandTool = nil, nil
        adsWorkPendingTool = handTool
        g_inputBinding:endActionEventsModification()
        return
    end
    adsWorkActionId = eventId
    adsWorkHandTool = handTool
    if eventId ~= nil then
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_HIGH)
        if ADS_Canisters ~= nil and ADS_Canisters.isPartHandTool(handTool) then
            g_inputBinding:setActionEventTextVisibility(eventId, false)
        end
    end
    g_inputBinding:endActionEventsModification()
    adsRegisterActivatableAfterTool()
end

-- A held tool whose left click another event with the same trigger setup still
-- holds registers again once that event is gone, instead of staying without input.
local function adsRetryWorkActionRegistration(player)
    local tool = adsWorkPendingTool
    if tool == nil then
        return
    end
    if tool.isDeleted or not tool:getIsHeld() or player:getHeldHandTool() ~= tool then
        adsWorkPendingTool = nil
        return
    end
    local now = g_time or 0
    if now - adsWorkRetryTime < WORK_ACTION_RETRY_MS then
        return
    end
    adsWorkRetryTime = now
    adsOnHandToolRegisterActionEvents(tool)
end

local function adsOnInputFieldInspection(inputComponent, actionName, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    if M.ownsDrumPumpInput() or adsIsServicePointsKeyConsumed(binding, inputValue) then
        adsResetInspectionHoldState()
        return
    end
    if ADS_DrainHose ~= nil and ADS_DrainHose.handleReturnInput(inputComponent.player, inputValue) then
        adsResetInspectionHoldState()
        return
    end
    adsSyncInspectionHandTool(inputComponent.player)
    if adsJackTarget ~= nil or adsHasEquipmentAction(inputComponent.player) then
        adsResetInspectionHoldState()
        return
    end
    if inputValue == 0 then
        local activateObject = not adsInspectionConsumeUntilRelease and not adsSelfRepairNeedsRelease
            and adsGetHeldWrench(inputComponent.player) == adsSelfRepairWrench
            and adsInspectionHoldVehicle ~= nil
            and not adsInspectionHoldTriggered

        local activatable = adsInspectionHoldActivatable
        adsInspectionConsumeUntilRelease = false
        adsSelfRepairNeedsRelease = false
        adsResetInspectionHoldState()

        if activateObject then
            adsActivateCurrentObject(activatable)
        end

        return
    end

    adsInspectionLastHeldTime = g_time or 0

    if adsSelfRepairNeedsRelease or adsActiveInspectionVehicle ~= nil or adsSelfRepairPreparation ~= nil then
        return
    end

    if adsInspectionVehicle == nil then
        adsResetInspectionHoldState()
        return
    end

    if adsInspectionHoldVehicle ~= adsInspectionVehicle then
        adsInspectionHoldVehicle = adsInspectionVehicle
        adsInspectionHoldActivatable = adsGetCurrentActivatable()
        adsInspectionHoldKey = adsGetBindingKey(binding)
        adsInspectionHoldTime = 0
        adsInspectionHoldTriggered = false
    end

    if adsInspectionHoldTriggered then
        return
    end

    adsInspectionHoldTime = adsInspectionHoldTime + g_currentDt

    if adsInspectionHoldTime >= M.INSPECTION_HOLD_THRESHOLD then
        adsInspectionHoldTriggered = true
        adsInspectionConsumeUntilRelease = true

        if adsSelfRepairWrench ~= nil then
            adsTriggerSelfRepair(adsInspectionHoldVehicle)
        elseif ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getHandsEnabled()
            and ADS_ServicePointHud.startPreShiftAutoInspect ~= nil then
            ADS_ServicePointHud.startPreShiftAutoInspect(adsInspectionHoldVehicle, inputComponent.player)
        else
            M.startInspection(adsInspectionHoldVehicle)
        end
    end
end

local function adsOnPlayerInputComponentUpdate(inputComponent, superFunc, dt)
    superFunc(inputComponent, dt)

    if inputComponent.player.isOwner then
        adsInputFrameSequence = adsKeySequence
        local key = adsServicePointsConsumedKey
        if adsPumpKey ~= nil and not Input.isKeyPressed(adsPumpKey) then adsPumpKey = nil end
        if key ~= nil and not Input.isKeyPressed(key) then
            adsServicePointsConsumedKey, adsServicePointsConsumedPress = nil, nil
        end
    end
    if not inputComponent.player.isOwner
        or g_inputBinding:getContextName() ~= PlayerInputComponent.INPUT_CONTEXT_NAME then
        if inputComponent.player.isOwner then
            adsPumpPoint, adsPumpKey, adsCanisterHeldTool = nil, nil, nil
            if ADS_OilDrainCart ~= nil then ADS_OilDrainCart.updateLookInput(nil) end
            adsChargerPressTarget, adsChargerTarget = nil, nil
            adsJackPressTarget, adsWorldControlPress, adsJackTarget, adsJackNextAimTime = nil, nil, nil, 0
            adsPointPress, adsHandsPickupPress = false, false
            adsWallPlacementInput = false
            if ADS_ServicePointHud ~= nil then ADS_ServicePointHud.clear(true) end
            adsClearCaseAction()
        end
        if inputComponent.player.isOwner and adsActiveInspectionVehicle ~= nil then
            adsCancelActiveInspection(g_i18n:getText("ads_field_inspection_cancelled"))
            adsResetInspectionHoldState()
        end
        if inputComponent.player.isOwner and adsSelfRepairPreparation ~= nil then
            adsCancelSelfRepairPreparation()
        end
        return
    end

    local player = inputComponent.player
    adsSyncInspectionHandTool(player)
    adsUpdateServicePointsAction()
    adsUpdateDoorHint(player)
    local placing = M.getActiveWallPlacement()
    if placing or adsActiveWallInstallation() then
        if not adsWallPlacementInput then
            adsWallPlacementInput = true
            adsInspectionVehicle, adsJackTarget, adsJackNextAimTime = nil, nil, 0
            adsSelfRepairScanElapsed = math.huge
            adsSkidPressPoint, adsWorldControlPress = nil, nil
            adsResetInspectionHoldState()
            adsClearCaseAction()
            if ADS_ServicePointHud ~= nil then ADS_ServicePointHud.clear(true) end
            if ADS_OilDrainCart ~= nil then ADS_OilDrainCart.updateLookInput(nil) end
        end
        if placing then
            adsUpdateCanisterAction(player)
        elseif adsCanisterActionId ~= nil then
            g_inputBinding:setActionEventActive(adsCanisterActionId, false)
        end
        if adsInspectionActionId ~= nil then g_inputBinding:setActionEventActive(adsInspectionActionId, false) end
        adsUpdateHandoverAction(player)
        adsRetryWorkActionRegistration(player)
        adsSetWorkAction(nil)
        return
    end
    adsWallPlacementInput = false
    if ADS_OilDrainCart ~= nil then ADS_OilDrainCart.updateLookInput(inputComponent.player) end
    adsUpdateCaseAction(inputComponent.player)
    if ADS_TractorJack ~= nil and g_time >= adsJackNextAimTime then
        adsJackNextAimTime = g_time + ADS_Config.TRACTOR_JACK.AIM_INTERVAL_MS
        adsJackTarget = ADS_TractorJack.getTarget(inputComponent.player)
    end
    adsUpdateCanisterAction(inputComponent.player)
    adsUpdateHandoverAction(inputComponent.player)

    if adsInspectionConsumeUntilRelease and (g_time or 0) - adsInspectionLastHeldTime > RELEASE_TIMEOUT_MS then
        adsInspectionConsumeUntilRelease = false
        adsSelfRepairNeedsRelease = false
        adsResetInspectionHoldState()
    end

    if adsInspectionActionId == nil then
        return
    end

    if adsActiveInspectionVehicle ~= nil then
        if ADS_ServicePointHud ~= nil then
            local player = inputComponent.player
            if player:getHeldHandTool() == nil then
                ADS_ServicePointHud.update(player, nil, true)
            else
                ADS_ServicePointHud.clear()
            end
        end
        g_inputBinding:setActionEventActive(adsInspectionActionId, true)
        g_inputBinding:setActionEventTextVisibility(adsInspectionActionId, true)
        adsUpdateActiveInspection(inputComponent, dt)
        return
    end

    if adsSelfRepairPreparation ~= nil then
        if ADS_ServicePointHud ~= nil then ADS_ServicePointHud.clear() end
        g_inputBinding:setActionEventActive(adsInspectionActionId, false)
        adsSetWorkAction(nil)
        adsUpdateSelfRepairPreparation(inputComponent, dt)
        return
    end

    local previousVehicle = adsInspectionVehicle
    adsInspectionVehicle = nil

    local wrench = nil
    if player.isControlled and not player:getIsInVehicle() then
        wrench = adsGetHeldWrench(player)
    end
    if wrench ~= adsSelfRepairWrench then
        adsSelfRepairNeedsRelease = true
        adsInspectionConsumeUntilRelease = true
        adsInspectionLastHeldTime = g_time or 0
        adsResetInspectionHoldState()
    end
    if wrench ~= nil then
        adsInspectionVehicle = adsUpdateSelfRepairTarget(player, wrench, dt, previousVehicle)
        if adsInspectionVehicle ~= nil and ADS_PlayerWorkshop.hasActiveWork(adsInspectionVehicle, true) then
            adsInspectionVehicle = nil
        end
    else
        adsSelfRepairWrench = nil
        adsSelfRepairBlockText = nil
        adsSelfRepairScanElapsed = math.huge
    end
    if wrench == nil
        and player.isControlled
        and not player:getIsInVehicle()
        and not player:getAreHandsHoldingObject()
        and not player:getIsHoldingHandTool() then
        adsInspectionVehicle = adsGetInspectionVehicleFromTargeter(player)
    end

    if adsInspectionVehicle ~= previousVehicle then
        adsResetInspectionHoldState()
    end

    -- A running self-service order at the vehicle: left click starts the work.
    local workTarget = nil
    if adsSelfRepairWrench ~= nil and adsInspectionVehicle ~= nil and adsSelfRepairBlockText == nil
        and ADS_PlayerWorkshop.getRunningSelfServiceOrder(adsInspectionVehicle) ~= nil then
        workTarget = adsInspectionVehicle
    end
    if ADS_ServicePointHud ~= nil then
        -- nil means native empty hands. Do not replace it with currentHandTool,
        -- which can be the hands object rather than an equipped service tool.
        local held = player:getHeldHandTool()
        -- Grease and pouring tools keep their own held actions.
        local pourKey = ADS_Canisters ~= nil and ADS_Canisters.getHeldPourKey ~= nil
            and ADS_Canisters.getHeldPourKey(held) or nil
        local pointTool = adsIsPointTool(held)
            or (ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isImpactWrench ~= nil
                and ADS_PlayerWorkshop.isImpactWrench(held))
            or (adsHandTools ~= nil and adsHandTools.isGreaseGun ~= nil and adsHandTools.isGreaseGun(held))
            or (adsHandTools ~= nil and adsHandTools.isVehicleAirGun ~= nil and adsHandTools.isVehicleAirGun(held))
        if held == nil or pointTool or pourKey ~= nil or (ADS_DrainHose ~= nil and ADS_DrainHose.getSpec(held) ~= nil) then
            ADS_ServicePointHud.update(player, held, not ADS_PlayerWorkshop.isLocalWorking(), pourKey)
        else
            ADS_ServicePointHud.clear()
        end
    end
    adsRetryWorkActionRegistration(player)
    adsSetWorkAction(workTarget)

    local hasInspectionTarget = adsInspectionVehicle ~= nil and adsCanisterTarget == nil
    local hasDrainHose = ADS_DrainHose ~= nil and ADS_DrainHose.getSpec(player:getHeldHandTool()) ~= nil
    local isActive = hasDrainHose or not M.ownsDrumPumpInput() and adsJackTarget == nil and not adsHasEquipmentAction(player)
        and (hasInspectionTarget or adsInspectionConsumeUntilRelease)
    g_inputBinding:setActionEventActive(adsInspectionActionId, isActive)
    -- The action may be active solely to consume R. F1 needs a target. With the impact wrench the
    -- R hold (self-service window) has no vanilla prompt: the wrench wheel offers the window too.
    g_inputBinding:setActionEventTextVisibility(adsInspectionActionId,
        isActive and (hasDrainHose or hasInspectionTarget and adsSelfRepairWrench == nil))

    if isActive then
        local textKey = hasDrainHose and "ads_drain_hose_return" or adsSelfRepairWrench ~= nil and "ads_self_repair_hold_to_open"
            or "ads_field_inspection_hold_to_start"
        local text = adsSelfRepairBlockText or g_i18n:getText(textKey)
        g_inputBinding:setActionEventText(adsInspectionActionId, text)
        if adsSelfRepairWrench ~= nil and adsInspectionVehicle ~= nil then
            adsShowWorkHint(workTarget)
        end
    else
        adsResetInspectionHoldState()
    end
end

local function adsOnPlayerInputComponentRegisterGlobalActionEvents(inputComponent, contextName)
    if not inputComponent.player.isOwner then
        return
    end

    -- Global actions must be registered in the context supplied by the game.
    -- This callback is invoked both on foot and while seated in a vehicle.
    local currentContextName = g_inputBinding:getContextName()
    local newContextName = contextName or currentContextName
    if currentContextName ~= newContextName then
        g_inputBinding:beginActionEventsModification(newContextName)
    end

    if ADS_FieldServiceSkid ~= nil then
        ADS_FieldServiceSkid.registerDriverAction(inputComponent, newContextName)
    end

    if currentContextName ~= newContextName then
        g_inputBinding:beginActionEventsModification(currentContextName)
    end
end

local function adsOnPlayerEnterVehicle(player)
    if not player.isOwner then
        return
    end
    adsInputFrameSequence = adsKeySequence
    adsPumpPoint, adsPumpKey, adsCanisterHeldTool = nil, nil, nil
    if ADS_HeaterDelivery ~= nil then ADS_HeaterDelivery.cancel() end
    if ADS_WasteOilDelivery ~= nil then ADS_WasteOilDelivery.cancel() end
    if ADS_InstallationBox ~= nil then ADS_InstallationBox.cancel() end
    if ADS_OilDrainCart ~= nil then ADS_OilDrainCart.updateLookInput(nil) end
    adsChargerPressTarget, adsChargerTarget = nil, nil
    adsJackPressTarget, adsWorldControlPress, adsJackTarget, adsJackNextAimTime = nil, nil, nil, 0
    adsPointPress, adsHandsPickupPress = false, false
    if ADS_ServicePointHud ~= nil then ADS_ServicePointHud.clear(true) end
    adsClearCaseAction()

    -- On-foot input stops updating in the cab. Cancel on entry itself so
    -- neither the inspection state nor its HUD waits for the player to exit.
    if adsActiveInspectionVehicle ~= nil then
        adsCancelActiveInspection(g_i18n:getText("ads_field_inspection_cancelled"))
    end
    if adsSelfRepairPreparation ~= nil then
        adsCancelSelfRepairPreparation()
    end
    adsInspectionVehicle = nil
    adsInspectionConsumeUntilRelease = true
    adsSelfRepairNeedsRelease = true
    adsInspectionLastHeldTime = g_time or 0
    adsResetInspectionHoldState()
    adsSetWorkAction(nil)
    ADS_Hud.clearHandActionHint()
end

local function adsOnPlayerInputComponentRegisterActionEvents(inputComponent)
    if not inputComponent.player.isOwner then
        return
    end

    if not inputComponent.adsVehicleEntryRegistered and inputComponent.player.addStateEvent ~= nil then
        inputComponent.player:addStateEvent(adsOnPlayerEnterVehicle, inputComponent.player, "onEnterVehicle")
        inputComponent.adsVehicleEntryRegistered = true
    end

    g_inputBinding:beginActionEventsModification(PlayerInputComponent.INPUT_CONTEXT_NAME)

    if InputAction.ADS_TOGGLE_SERVICE_POINTS ~= nil then
        local registered, eventId = g_inputBinding:registerActionEvent(InputAction.ADS_TOGGLE_SERVICE_POINTS, inputComponent,
            adsOnInputServicePoints, false, true, false, true, nil, true)
        adsServicePointsActionId = registered and eventId or nil
        adsServicePointsTextKey = nil
        if adsServicePointsActionId ~= nil then
            g_inputBinding:setActionEventTextVisibility(adsServicePointsActionId, true)
            g_inputBinding:setActionEventTextPriority(adsServicePointsActionId, GS_PRIO_HIGH)
            adsUpdateServicePointsAction()
        end
    end

    if InputAction.ADS_TOOL_CASE_SELECT ~= nil then
        local registered, caseEventId = g_inputBinding:registerActionEvent(
            InputAction.ADS_TOOL_CASE_SELECT, inputComponent, adsOnInputCaseSelect,
            false, true, false, false, nil)
        adsCaseActionId = registered and caseEventId or nil
        if adsCaseActionId ~= nil then
            g_inputBinding:setActionEventTextPriority(adsCaseActionId, GS_PRIO_HIGH)
        end
    end

    local _, eventId = g_inputBinding:registerActionEvent(
        InputAction.ADS_FIELD_INSPECTION,
        inputComponent,
        adsOnInputFieldInspection,
        true,
        true,
        true,
        true,
        nil,
        true
    )

    adsInspectionActionId = eventId

    if adsInspectionActionId ~= nil then
        g_inputBinding:setActionEventActive(adsInspectionActionId, false)
        g_inputBinding:setActionEventTextPriority(adsInspectionActionId, GS_PRIO_NORMAL)
    end

    local _, canisterEventId = g_inputBinding:registerActionEvent(
        InputAction.ADS_CANISTER_GRIP,
        inputComponent,
        adsOnInputCanisterGrip,
        false,
        true,
        false,
        true,
        nil,
        true
    )

    adsCanisterActionId = canisterEventId

    if adsCanisterActionId ~= nil then
        g_inputBinding:setActionEventActive(adsCanisterActionId, false)
        g_inputBinding:setActionEventTextPriority(adsCanisterActionId, GS_PRIO_HIGH)
    end

    local _, handoverEventId = g_inputBinding:registerActionEvent(
        InputAction.ADS_ITEM_HANDOVER,
        inputComponent,
        adsOnInputHandover,
        false,
        true,
        false,
        false,
        nil,
        true
    )
    adsHandoverActionId = handoverEventId
    if adsHandoverActionId ~= nil then
        g_inputBinding:setActionEventActive(adsHandoverActionId, false)
        g_inputBinding:setActionEventTextPriority(adsHandoverActionId, GS_PRIO_HIGH)
    end

    g_inputBinding:endActionEventsModification()
end

-- ==========================================================
--                         HOOK REGISTRATION
-- ==========================================================

-- Keep the camera and remapped tool cycling from consuming a dispensing
-- detent. Keyboard, controller and ordinary on-foot zoom remain untouched.
local function filterGunWheel(component, superFunc, action, value, state, analog, mouse, ...)
    if mouse and component.player == g_localPlayer and g_localPlayer ~= nil and ADS_OilBarrels ~= nil
        and (Input.isMouseButtonPressed(Input.MOUSE_BUTTON_WHEEL_UP)
            or Input.isMouseButtonPressed(Input.MOUSE_BUTTON_WHEEL_DOWN))
        and ADS_OilBarrels.ownsGunWheel(g_localPlayer:getHeldHandTool()) then
        return
    end
    return superFunc(component, action, value, state, analog, mouse, ...)
end

local function installHooks()
    for _, name in ipairs({"onInputZoomInOut", "onInputCycleHandTool"}) do
        if PlayerInputComponent[name] ~= nil then
            PlayerInputComponent[name] = Utils.overwrittenFunction(PlayerInputComponent[name], filterGunWheel)
        end
    end
    PlayerInputComponent.update = Utils.overwrittenFunction(
        PlayerInputComponent.update,
        adsOnPlayerInputComponentUpdate
    )
    PlayerInputComponent.registerActionEvents = Utils.appendedFunction(
        PlayerInputComponent.registerActionEvents,
        adsOnPlayerInputComponentRegisterActionEvents
    )
    PlayerInputComponent.registerGlobalPlayerActionEvents = Utils.appendedFunction(
        PlayerInputComponent.registerGlobalPlayerActionEvents,
        adsOnPlayerInputComponentRegisterGlobalActionEvents
    )
    -- Run after the native hands update has set pickup activity/text. The
    -- ADS overrides belong to this same lifecycle and cannot affect a
    -- canister, grease gun or other tool that owns primary input instead.
    if HandToolHands ~= nil and HandToolHands.onUpdate ~= nil then
        HandToolHands.onUpdate = Utils.appendedFunction(HandToolHands.onUpdate, function(hands)
            local player = hands:getCarryingPlayer()
            if hands == adsChargerHandTool and player ~= nil and player.isOwner
                and g_inputBinding:getContextName() == PlayerInputComponent.INPUT_CONTEXT_NAME then
                adsUpdateHandsAction(player)
            end
        end)
    end
    if HandTool.addActionEvent ~= nil then
        HandTool.addActionEvent = Utils.overwrittenFunction(HandTool.addActionEvent,
            function(handTool, superFunc, actionName, eventTarget, callback, triggerUp, triggerDown,
                triggerAlways, startActive, callbackState, ...)
                if actionName ~= InputAction.ACTIVATE_HANDTOOL then
                    return superFunc(handTool, actionName, eventTarget, callback, triggerUp, triggerDown,
                        triggerAlways, startActive, callbackState, ...)
                end
                if handTool.spec_hands == nil then
                    local function onToolPrimary(target, name, value, ...)
                        local player = handTool:getCarryingPlayer()
                        if handTool == adsWorkHandTool and (M.getActiveWallPlacement() or adsActiveWallInstallation()) then
                            return callback(target, name, value, ...)
                        end
                        if adsOnSkidPrimary(player, value) or adsOnWorldControlPrimary(player, value, handTool) then return end
                        -- Let release callbacks finish any action started before the case was in focus.
                        if value <= 0 or not adsCaseOwnsPrimary(player) then
                            return callback(target, name, value, ...)
                        end
                    end
                    return superFunc(handTool, actionName, eventTarget, onToolPrimary, triggerUp, triggerDown,
                        triggerAlways, startActive, callbackState, ...)
                end
                local shutterPressed = false
                local function onPrimary(hands, name, value, ...)
                    local player = hands:getCarryingPlayer()
                    if value > 0 then
                        shutterPressed = ADS_DailyShutters ~= nil and ADS_DailyShutters.useFocus(player)
                        if shutterPressed then return end
                    elseif shutterPressed then
                        shutterPressed = false
                        return
                    end
                    if adsOnSkidPrimary(player, value) then return end
                    if adsCaseOwnsPrimary(player) then
                        if value <= 0 then
                            adsPointPress, adsHandsPickupPress = false, false
                            adsJackPressTarget, adsWorldControlPress, adsChargerPressTarget = nil, nil, nil
                        end
                        return
                    end
                    return adsOnHandsPrimaryAction(hands, callback, name, value, ...)
                end
                local success, eventId = superFunc(handTool, actionName, eventTarget, onPrimary,
                    true, true, triggerAlways, startActive, callbackState, ...)
                adsChargerHandTool, adsChargerActionId = handTool, eventId
                adsChargerPressTarget = nil
                adsJackPressTarget, adsWorldControlPress = nil, nil
                adsPointPress, adsHandsPickupPress = false, false
                return success, eventId
            end)
    end
    HandTool.registerActionEvents = Utils.appendedFunction(
        HandTool.registerActionEvents,
        adsOnHandToolRegisterActionEvents
    )
end

installHooks()
