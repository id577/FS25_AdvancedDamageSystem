ADS_PlayerInput = ADS_PlayerInput or {}

local M = ADS_PlayerInput

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.INSPECTION_HOLD_THRESHOLD = 600
M.INSPECTION_MAX_DISTANCE = 6.0

-- ==========================================================
--                         STATE
-- ==========================================================

local adsInspectionVehicle = nil
local adsInspectionActionId = nil
local adsInspectionHoldVehicle = nil
local adsInspectionHoldTime = 0
local adsInspectionHoldTriggered = false
local adsInspectionConsumeUntilRelease = false
local adsActiveInspectionVehicle = nil
local adsCanisterActionId = nil
local adsCanisterTarget = nil
local adsCanisterHeldTool = nil

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function adsResetInspectionHoldState()
    adsInspectionHoldVehicle = nil
    adsInspectionHoldTime = 0
    adsInspectionHoldTriggered = false
end

local function adsActivateCurrentObject()
    if g_currentMission == nil then
        return
    end

    local system = g_currentMission.activatableObjectsSystem
    if system == nil then
        return
    end

    if system.onActivateObjectInput ~= nil then
        system:onActivateObjectInput(InputAction.ACTIVATE_OBJECT, 1, nil, false)
        return
    end

    local activatable = nil
    if system.getActivatable ~= nil then
        activatable = system:getActivatable()
    else
        activatable = system.currentActivatableObject
    end

    if activatable ~= nil
        and activatable.run ~= nil
        and (activatable.getIsActivatable == nil or activatable:getIsActivatable()) then
        activatable:run()
    end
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

    local spec = object.spec_AdvancedDamageSystem
    if spec == nil or object:getIsADSExcluded() then
        return nil
    end

    if g_currentMission ~= nil and g_currentMission.accessHandler ~= nil and not g_currentMission.accessHandler:canPlayerAccess(object, player) then
        return nil
    end

    return object
end

-- ==========================================================
--                         INSPECTION LIFECYCLE
-- ==========================================================

local function adsCancelActiveInspection(reasonText)
    local vehicle = adsActiveInspectionVehicle
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil then
        ADS_Consumables.cancelFieldVisualInspection(vehicle)
    end

    adsActiveInspectionVehicle = nil
    ADS_Hud.clearFieldInspectionActivity()

    if reasonText ~= nil and reasonText ~= "" then
        ADS_Hud.showNotification(reasonText, 1500)
    else
        ADS_Hud.hideNotification()
    end
end

local function adsCompleteActiveInspection()
    local vehicle = adsActiveInspectionVehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        adsCancelActiveInspection()
        return
    end

    ADS_Consumables.completeFieldVisualInspection(vehicle)

    adsActiveInspectionVehicle = nil
    ADS_Hud.clearFieldInspectionActivity()
    ADS_Hud.hideNotification()

    if ADS_InspectionDialog ~= nil then
        ADS_InspectionDialog.show(vehicle)
    end
end

local function adsUpdateActiveInspection(inputComponent, dt)
    local vehicle = adsActiveInspectionVehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local inspection = spec.fieldInspection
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
    if currentTargetVehicle ~= vehicle then
        adsCancelActiveInspection(g_i18n:getText("ads_field_inspection_cancelled"))
        return
    end

    if player.rootNode == nil then
        adsCancelActiveInspection(g_i18n:getText("ads_field_inspection_cancelled"))
        return
    end

    local distance = vehicle:getDistanceToNode(player.rootNode)
    if distance == nil or distance > M.INSPECTION_MAX_DISTANCE then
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
--                         CANISTER GRIP
-- ==========================================================

-- One action toggles the firm grip: take the targeted or hand-carried
-- canister into the hand, or put the held one down.
local function adsUpdateCanisterAction(player)
    adsCanisterTarget = nil
    adsCanisterHeldTool = nil

    if adsCanisterActionId == nil or ADS_Canisters == nil then
        return
    end

    if adsActiveInspectionVehicle ~= nil then
        g_inputBinding:setActionEventActive(adsCanisterActionId, false)
        return
    end

    local text = nil
    if player.isControlled and not player:getIsInVehicle() then
        local heldHandTool = player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool
        if ADS_Canisters.isCanisterHandTool(heldHandTool) then
            adsCanisterHeldTool = heldHandTool
            text = ADS_Canisters.getPutDownText(heldHandTool)
        elseif not player:getIsHoldingHandTool() then
            adsCanisterTarget = ADS_Canisters.getTargetCanister(player)
            if adsCanisterTarget ~= nil then
                text = ADS_Canisters.getTakeInHandText(adsCanisterTarget)
            end
        end
    end

    g_inputBinding:setActionEventActive(adsCanisterActionId, text ~= nil)
    if text ~= nil then
        g_inputBinding:setActionEventText(adsCanisterActionId, text)
    end
    -- A held item already lists "Put down" through its own hand tool action
    -- (ACTIVATE_HANDTOOL_SECONDARY, bound on every device). This action still
    -- releases it, but stays out of the help list to avoid a duplicate entry.
    g_inputBinding:setActionEventTextVisibility(adsCanisterActionId, adsCanisterHeldTool == nil)
end

-- Ctrl + G destroys the held item (ADS_ITEM_DESTROY); Ctrl + R must not
-- put it down when the grip action is bound to R.
local function adsIsCtrlPressed()
    return Input ~= nil and Input.isKeyPressed ~= nil
        and (Input.isKeyPressed(Input.KEY_lctrl) or Input.isKeyPressed(Input.KEY_rctrl))
end

local function adsOnInputCanisterGrip(inputComponent, actionName, inputValue, callbackState, isAnalog)
    if adsIsCtrlPressed() then
        return
    end

    if adsCanisterHeldTool ~= nil then
        ADS_Canisters.requestRelease(adsCanisterHeldTool)
    elseif adsCanisterTarget ~= nil then
        ADS_Canisters.requestGrip(inputComponent.player, adsCanisterTarget)
    end
end

-- ==========================================================
--                         INPUT CALLBACKS
-- ==========================================================

local function adsOnInputFieldInspection(inputComponent, actionName, inputValue, callbackState, isAnalog)
    if inputValue == 0 then
        local activateObject = not adsInspectionConsumeUntilRelease
            and adsInspectionHoldVehicle ~= nil
            and not adsInspectionHoldTriggered

        adsInspectionConsumeUntilRelease = false
        adsResetInspectionHoldState()

        if activateObject then
            adsActivateCurrentObject()
        end

        return
    end

    if adsActiveInspectionVehicle ~= nil then
        return
    end

    if adsInspectionVehicle == nil then
        adsResetInspectionHoldState()
        return
    end

    if adsInspectionHoldVehicle ~= adsInspectionVehicle then
        adsInspectionHoldVehicle = adsInspectionVehicle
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

        if adsInspectionHoldVehicle ~= nil and adsInspectionHoldVehicle.startFieldVisualInspectionProcess ~= nil then
            local started = adsInspectionHoldVehicle:startFieldVisualInspectionProcess()

            if started then
                adsActiveInspectionVehicle = adsInspectionHoldVehicle
            end
        end
    end
end

local function adsOnPlayerInputComponentUpdate(inputComponent, superFunc, dt)
    superFunc(inputComponent, dt)

    if not inputComponent.player.isOwner
        or g_inputBinding:getContextName() ~= PlayerInputComponent.INPUT_CONTEXT_NAME then
        return
    end

    adsUpdateCanisterAction(inputComponent.player)

    if adsInspectionActionId == nil then
        return
    end

    if adsActiveInspectionVehicle ~= nil then
        g_inputBinding:setActionEventActive(adsInspectionActionId, true)
        adsUpdateActiveInspection(inputComponent, dt)
        return
    end

    local previousVehicle = adsInspectionVehicle
    adsInspectionVehicle = nil

    local player = inputComponent.player
    if player.isControlled
        and not player:getIsInVehicle()
        and not player:getAreHandsHoldingObject()
        and not player:getIsHoldingHandTool() then
        adsInspectionVehicle = adsGetInspectionVehicleFromTargeter(player)
    end

    if adsInspectionVehicle ~= previousVehicle then
        adsResetInspectionHoldState()
    end

    local isActive = (adsInspectionVehicle ~= nil and adsCanisterTarget == nil)
        or adsInspectionConsumeUntilRelease
    g_inputBinding:setActionEventActive(adsInspectionActionId, isActive)

    if isActive then
        g_inputBinding:setActionEventText(adsInspectionActionId, g_i18n:getText("ads_field_inspection_hold_to_start"))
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

    if currentContextName ~= newContextName then
        g_inputBinding:beginActionEventsModification(currentContextName)
    end
end

local function adsOnPlayerInputComponentRegisterActionEvents(inputComponent)
    if not inputComponent.player.isOwner then
        return
    end

    g_inputBinding:beginActionEventsModification(PlayerInputComponent.INPUT_CONTEXT_NAME)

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

    g_inputBinding:endActionEventsModification()
end

-- ==========================================================
--                         HOOK REGISTRATION
-- ==========================================================

local function installHooks()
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
end

installHooks()
