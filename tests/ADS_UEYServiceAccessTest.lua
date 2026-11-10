-- Seller access must cover UI and server mutations, and end on purchase. Like
-- an unapproved repair contract, a listed vehicle allows inspections only: the
-- pre-shift inspection and an inspection order paid by the customer farm.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
g_i18n = {getText = function(_, key) return key end}
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end,
    getVehicleCapability = function(vehicle, key) return vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities[key] == true end
}
ADS_Components = {hasComponentSystem = function() return true end}
ADS_VehicleProfile = {getFluidCapacity = function() return 10 end, getConsumableGrade = function() return "S" end}
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end}
SpecializationUtil, Vehicle, XMLValueType, StoreItemUtil = {}, {xmlSchemaSavegame = {}}, {}, {}
local warnings, broadcasts = {}, 0
InfoDialog = {show = function(text) warnings[#warnings + 1] = text end}
g_currentMission = {
    getFarmId = function() return 1 end,
    accessHandler = {canPlayerAccess = function() return true end},
    environment = {dayTime = 12 * 3600000, currentDay = 1, currentPeriod = 1, currentYear = 2026},
    userManager = {getUserIdByConnection = function() return 1 end},
    getFarmForUserId = function() return {farmId = 1} end
}
g_server = {broadcastEvent = function() broadcasts = broadcasts + 1 end}
g_farmManager = {getFarmByUserId = function() return {farmId = 1} end}
local listings = {}
g_modIsLoaded = {FS25_UsedEquipmentYards = true}
FS25_UsedEquipmentYards = {UsedEquipmentYards = {findItemForVehicle = function(vehicle) return listings[vehicle] end}}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/ADS_UsedVehicles.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/events/ADS_ConsumableActionEvent.lua")
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/ADS_InspectionDialog.lua")
dofile("gui/dialogs/ADS_DrainFluidDialog.lua")
dofile("gui/dialogs/ADS_ReplacementHoursDialog.lua")
dofile("gui/dialogs/ADS_ServiceIntervalDialog.lua")
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")

local vehicle = {
    isServer = true, getOwnerFarmId = function() return 1 end,
    getIsADSExcluded = function() return false end, getIsMotorStarted = function() return false end,
    getCurrentStatus = function() return "ready" end, getIsSynchronized = function() return true end,
    raiseDirtyFlags = function() end,
    spec_AdvancedDamageSystem = {
        UEYItem = true, currentState = "ready", dirtyFlag = 1,
        adsVehicleCapabilities = {requiresLubrication = true},
        radiatorClogging = 0.5, airIntakeClogging = 0.6,
        fieldInspection = {}, consumables = {
            motorOil = {level = 0.5, quality = 0.7, lastReplacementOperatingHours = 4},
            airFilter = {installed = true, quality = "ORIGINAL", clogging = 0.3},
            battery = {installed = true, quality = "ORIGINAL", health = 0.7},
            chassisLubrication = {level = 0.4}
        }
    }
}
listings[vehicle] = {}
local U, C, M, W, P = ADS_UsedVehicles, ADS_Consumables, ADS_Maintenance, ADS_Workshop, ADS_PlayerWorkshop
local refusal = "ads_ws_error_vehicleForSale"
equal(U.isVehicleForSale(vehicle), true, "live listing is protected")
equal(U.isVehicleForSale(nil), false, "nil target")
equal(U.showServiceRefusal(vehicle), true, "feedback reports refusal")
equal(warnings[#warnings], refusal, "owner message")

-- Inspections stay available: the pre-shift one and a workshop inspection.
equal(C.startFieldVisualInspectionProcess(vehicle), true, "pre-shift inspection is allowed")
equal(C.completeFieldVisualInspection(vehicle), true, "inspection can finish")
vehicle.getActiveBreakdowns = function() return {} end
vehicle.getPrice = function() return 50000 end
vehicle.spec_AdvancedDamageSystem.maintainability = 1
vehicle.spec_AdvancedDamageSystem.nextWorkOrderId = 1
AdvancedDamageSystem.INSPECTION_TYPES = {VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete"}
ADS_Components.getComponentDefinition = function() return {workshop = {}} end
for _, procedureType in pairs(M.PROCEDURE_TYPES) do
    -- The quick fix type is registered by the mobile workshop module.
    if procedureType ~= M.PROCEDURE_TYPES.INSPECTION and procedureType ~= M.PROCEDURE_TYPES.QUICK_FIX_COMPONENT then
        local quote = M.quoteProcedure(vehicle, {type = procedureType, targetId = "motorOil"},
            AdvancedDamageSystem.WORKSHOP.DEALER)
        equal(quote.allowed, false, "procedure is refused: " .. procedureType)
        equal(quote.reason, "vehicleForSale", "procedure refusal reason: " .. procedureType)
    end
end
local inspectionQuote = M.quoteProcedure(vehicle, {type = M.PROCEDURE_TYPES.INSPECTION,
    inspectionLevel = M.INSPECTION_LEVELS.BREAKDOWNS}, AdvancedDamageSystem.WORKSHOP.DEALER)
equal(inspectionQuote.reason ~= "vehicleForSale", true, "workshop inspection is not refused by the listing")
equal(inspectionQuote.price ~= nil, true, "workshop inspection is priced")

-- The yard owns the listing (farm 0): the farm that inspects is the customer.
vehicle.getOwnerFarmId = function() return 0 end
FarmManager = {SPECTATOR_FARM_ID = 0}
equal(U.getCustomerFarmId(vehicle), 1, "the local farm is the customer")
equal(W.getServiceFarmId(vehicle), 1, "the workshop serves the customer")
equal(U.runAsCustomer(vehicle, 3, function() return W.getServiceFarmId(vehicle) end), 3,
    "a served request names its farm")
equal(U.getCustomerFarmId(vehicle), 1, "the request scope ends with the request")
local scopeOk = pcall(U.runAsCustomer, vehicle, 3, function() error("refused") end)
equal(scopeOk, false, "a failing request still raises")
equal(U.getCustomerFarmId(vehicle), 1, "a failing request also ends its scope")
equal(U.canFarmOrderInspection(vehicle, 3), true, "any farm may order an inspection")
equal(U.canFarmOrderInspection(vehicle, 0), false, "the spectator farm cannot")
FS25_UsedEquipmentYards.UsedEquipmentYards.findItemForVehicle = function(target)
    local item = listings[target]
    if item ~= nil then item.testDrive = {farmId = 2} end
    return item
end
g_currentMission.getFarmId = function() return 0 end
equal(U.getCustomerFarmId(vehicle), 2, "the test-driving farm is the customer on a dedicated server")
FS25_UsedEquipmentYards.UsedEquipmentYards.findItemForVehicle = function(target) return listings[target] end
listings[vehicle] = {}
equal(U.getCustomerFarmId(vehicle), nil, "no customer without a farm")
g_currentMission.getFarmId = function() return 1 end

-- An order stores its customer, plans no follow-up work and takes nothing but
-- inspections; the customer stays in the save and network format.
local order, reason = U.runAsCustomer(vehicle, 3, M.createWorkOrder, vehicle,
    AdvancedDamageSystem.WORKSHOP.DEALER, M.FOLLOW_UP.REPAIR.MAX, M.FOLLOW_UP.MAINTENANCE.MAX)
equal(order ~= nil, true, "inspection order can be drafted: " .. tostring(reason))
equal(order.customerFarmId, 3, "order stores its customer")
equal(order.followUpRepair, M.FOLLOW_UP.REPAIR.NONE, "no follow-up repair")
equal(order.followUpMaintenance, M.FOLLOW_UP.MAINTENANCE.NONE, "no follow-up maintenance")
equal(W.getServiceFarmId(vehicle), 3, "the drafted order keeps serving its customer")
local added
added, reason = M.addWorkOrderProcedure(vehicle, {type = M.PROCEDURE_TYPES.REPLACE_FLUID, targetId = "motorOil"})
equal(added, nil, "no other work joins the order")
equal(reason, "vehicleForSale", "other work reason")
local restored = M.deserializeWorkOrder(M.serializeWorkOrder(order))
equal(restored.customerFarmId, 3, "customer survives save and stream")
local legacy = M.serializeWorkOrder({version = 5, procedures = {}, completedProcedures = {}})
equal(select(2, legacy:gsub("|", "")) + 1, 17, "version 5 layout is unchanged")
equal(M.deserializeWorkOrder(legacy).customerFarmId, 0, "older orders serve the owner")
local ok
ok, reason = W.canProgressWorkOrder({}, vehicle, {procedures = {{type = M.PROCEDURE_TYPES.REPLACE_FLUID}}},
    {ignoreSchedule = true})
equal(ok, false, "forced progress cannot bypass seller")
equal(reason, "vehicleForSale", "progress reason")
ok, reason = W.canProgressWorkOrder({}, vehicle, {procedures = {{type = M.PROCEDURE_TYPES.INSPECTION}}},
    {ignoreSchedule = true})
equal(reason ~= "vehicleForSale", true, "an inspection order progresses")
equal(M.forceFinishService(vehicle), false, "a draft cannot be force-completed")
vehicle.spec_AdvancedDamageSystem.workOrder = nil
equal(M.updateServiceInterval(vehicle, 50, true, true), false, "interval cannot be edited")
equal(vehicle.spec_AdvancedDamageSystem.serviceIntervalHours, nil, "interval unchanged")

equal(C.drainFluid(vehicle, "motorOil"), false, "server drain denied")
equal(C.addFluidVolume(vehicle, "motorOil", 2, "ORIGINAL"), 0, "server refill denied")
equal(vehicle.spec_AdvancedDamageSystem.consumables.motorOil.level, 0.5, "fluid untouched")
equal(C.getPartRemoveBlockReason(vehicle, "airFilter"), C.PART_BLOCK_REASONS.FOR_SALE, "filter removal denied")
equal(C.getPartInstallBlockReason(vehicle, "battery", {grade = "S"}), C.PART_BLOCK_REASONS.FOR_SALE, "battery install denied")
local removed, removeReason = C.removePartToState(vehicle, "airFilter")
equal(removed, nil, "no part extracted")
equal(removeReason, C.PART_BLOCK_REASONS.FOR_SALE, "server dismantle reason")
equal(vehicle.spec_AdvancedDamageSystem.consumables.airFilter.installed, true, "filter remains installed")
local grams = C.addGrease(vehicle, {"chassisLubrication"}, 8, "STANDARD")
equal(grams, 0, "grease cannot be pumped")
C.cleanRadiatorAndAirIntake(vehicle, 1000)
equal(vehicle.spec_AdvancedDamageSystem.radiatorClogging, 0.5, "radiator remains untouched")
equal(ADS_Canisters.getPourBlockReason(1, 5, vehicle), ADS_Canisters.FEEDBACK.FOR_SALE, "pour feedback")
equal(ADS_Canisters.getFeedbackText(ADS_Canisters.FEEDBACK.INSTALL_BLOCK_BASE + C.PART_BLOCK_REASONS.FOR_SALE), refusal, "dismantle feedback fits existing wire code")
equal(ADS_Canisters.FEEDBACK.INSTALL_BLOCK_BASE + C.PART_BLOCK_REASONS.FOR_SALE <= 31, true, "five bits still suffice")
equal(ADS_Electrical.isValidMobileChargerTarget(vehicle), false, "charger cannot connect")
local other = {spec_AdvancedDamageSystem = {}}
ok, reason = ADS_Electrical.isValidPowerPair(vehicle, other)
equal(ok, false, "power donor cannot be listed")
equal(reason, "FOR_SALE", "power pair reason")

-- A legitimate same-farm remote request also cannot change seller state.
local connection = {getIsServer = function() return false end}
ADS_ConsumableActionRequestEvent.new(vehicle, "motorOil", "drain", -1):run(connection)
ADS_ConsumableActionRequestEvent.new(vehicle, "motorOil", "setReplacementHours", 90):run(connection)
equal(vehicle.spec_AdvancedDamageSystem.consumables.motorOil.level, 0.5, "remote drain denied")
equal(vehicle.spec_AdvancedDamageSystem.consumables.motorOil.lastReplacementOperatingHours, 4, "remote counter edit denied")
equal(broadcasts, 0, "no state broadcast from rejected requests")

local stoppedPour
local stopPour = ADS_Canisters.stopPourServer
ADS_Canisters.stopPourServer = function(_, feedback) stoppedPour = feedback end
ADS_Canisters.updatePourServer({[ADS_Canisters.HAND_TOOL_SPEC_NAME] = {isPouring = true, pourVehicle = vehicle}}, 1000)
equal(stoppedPour, ADS_Canisters.FEEDBACK.FOR_SALE, "listing stops an ongoing pour before using fluid")
ADS_Canisters.stopPourServer = stopPour
local carryingPlayer = {}
local tool = {isServer = true, getCarryingPlayer = function() return carryingPlayer end,
    ["spec_ADS_TEST.adsHandTools"] = {toolKind = "greaseGun"}}
equal(adsHandTools.applyGreaseServer(tool, vehicle, "front"), false, "direct server stroke refused")
tool["spec_ADS_TEST.adsHandTools"].toolKind = "airBlower"
equal(adsHandTools.setAirBlowerTargetServer(tool, vehicle), false, "server blower target refused")
equal(tool["spec_ADS_TEST.adsHandTools"].serverTargetVehicle, nil, "no blower target stored")
tool["spec_ADS_TEST.adsHandTools"].toolKind = "jumperCables"
local jumperFeedback
ADS_JumperCablesEvent = {broadcastState = function(_, state) jumperFeedback = state end}
equal(adsHandTools.handleJumperCablesActionServer(tool, "jumperInteract", vehicle), false, "server cable request refused")
equal(jumperFeedback, "vehicleForSale", "server cable refusal reaches player")

-- Every entry point rechecks a live listing, even if invoked without a button.
local dialog = {vehicle = vehicle}
for _, method in ipairs({"onClickDrain", "onClickRemove", "onClickReplacementHours", "onClickServiceInterval",
        "onClickParts"}) do
    ADS_InspectionDialog[method](dialog, {adsConsumableKey = "motorOil"})
    equal(warnings[#warnings], refusal, method .. " refuses action")
end
ADS_DrainFluidDialog.show(vehicle, "motorOil")
ADS_ReplacementHoursDialog.show(vehicle, "motorOil")
ADS_ServiceIntervalDialog.show(vehicle)
local panelVisible
local screen = {vehicle = vehicle, inspectionActions = {setVisible = function(_, visible) panelVisible = visible end},
    updateVehicleSummary = function() error("summary reached") end}
local buttonNames = {"inspectionIntervalButton", "inspectionPartsButton"}
local workshopButtonNames = {"inspectionMobileButton", "inspectionRepairButton"}
for _, name in ipairs(workshopButtonNames) do
    screen[name] = {setVisible = function(self, visible) self.visible = visible end}
end
for _, name in ipairs(buttonNames) do
    screen[name] = {setVisible = function(self, visible) self.visible = visible end}
end
screen.inspectionBackButton = {setVisible = function(self, visible) self.visible = visible end}
-- Stop after the panel update: rendering the report is covered by GUI tests.
local rendered, renderReason = pcall(ADS_InspectionDialog.updateScreen, screen)
equal(rendered, false, "report renderer reached")
equal(renderReason:find("summary reached", 1, true) ~= nil, true, "expected render boundary")
equal(panelVisible, true, "bottom panel remains available for Back")
equal(screen.inspectionBackButton.visible, true, "Back stays visible for a sale vehicle")
for _, name in ipairs(buttonNames) do
    equal(screen[name].visible, false, "service button hidden: " .. name)
end
for _, name in ipairs(workshopButtonNames) do
    equal(screen[name].visible, true, "workshop call stays for an inspection: " .. name)
end
local closed = false
ADS_InspectionDialog.onClickBack({close = function() closed = true end})
equal(closed, true, "Back closes sale vehicle report")

local player = {getPosition = function() return 0, 0, 0 end}
local distance = ADS_Utils.getDistanceToVehicleBounds
ADS_Utils.getDistanceToVehicleBounds = function() return 1 end
ADS_Main = {vehicles = {vehicle}}
vehicle.getOwnerFarmId = function() return 0 end
-- The wrench opens the self-service window at a foreign listed vehicle too:
-- it offers inspections only, so the usual tool box rule applies.
local toolBoxText = "ads_self_repair_tool_box_needed"
equal(P.findWorkVehicle(player), vehicle, "wrench targets a foreign listed vehicle for an inspection")
equal(P.getWorkBlockText(vehicle, nil), toolBoxText, "only the missing tool box blocks the window")
equal(P.canPrepareAtVehicle(player, vehicle, nil), false, "preparation needs the wrench")
ok, reason = P.startSession(vehicle, 1)
equal(ok, false, "no session without a self-service order")
equal(reason, P.STOP_REASONS.ORDER, "session reason")
equal(P.getStopReason(player, vehicle) ~= P.STOP_REASONS.FOR_SALE, true, "no owner stop without other work")
equal(U.isWorkOrderAllowed(vehicle, {procedures = {{type = M.PROCEDURE_TYPES.INSPECTION}}}), true,
    "an inspection order may run")
equal(U.isWorkOrderAllowed(vehicle, {procedures = {{type = M.PROCEDURE_TYPES.INSPECTION},
    {type = M.PROCEDURE_TYPES.LUBRICATE}}}), false, "an order with other work waits for the purchase")

-- A remote farm orders the inspection as the customer; a spectator cannot.
dofile("scripts/events/ADS_WorkOrderRequestEvent.lua")
local submittedFor
vehicle.submitWorkOrder = function(target)
    submittedFor = W.getServiceFarmId(target)
    return false, "probe"
end
local client = {getIsServer = function() return false end, sendEvent = function() end}
local requestFarm = {farmId = 3}
g_farmManager.getFarmByUserId = function() return requestFarm end
local request = ADS_WorkOrderRequestEvent.new(vehicle, AdvancedDamageSystem.WORKSHOP.MOBILE,
    {{type = M.PROCEDURE_TYPES.INSPECTION, inspectionLevel = M.INSPECTION_LEVELS.BREAKDOWNS}}, false, 0, 0, 0, {})
request:run(client)
equal(submittedFor, 3, "the requesting farm is the customer of the order")
equal(W.getServiceFarmId(vehicle), 1, "the customer scope ends with the request")
requestFarm, submittedFor = {farmId = 0}, nil
request:run(client)
equal(submittedFor, nil, "a spectator cannot order an inspection")
g_farmManager.getFarmByUserId = function() return {farmId = 1} end
vehicle.submitWorkOrder = nil

-- Exercise the actual wrench input hooks, including left click without any
-- pending work order. The target is a foreign seller, not the player's farm.
local callbacks, active = {}, {}
local inputContext = "player"
g_inputBinding = {
    getContextName = function() return inputContext end,
    beginActionEventsModification = function() end, endActionEventsModification = function() end,
    registerActionEvent = function(_, name, target, callback)
        callbacks[name] = function(value) callback(target, name, value) end
        return true, name
    end,
    setActionEventActive = function(_, id, enabled) active[id] = enabled end,
    setActionEventText = function() end, setActionEventTextPriority = function() end,
    setActionEventTextVisibility = function() end
}
InputAction = {ADS_FIELD_INSPECTION = "inspection", ADS_CANISTER_GRIP = "grip", ADS_ITEM_HANDOVER = "handover", ACTIVATE_HANDTOOL = "activate"}
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player", update = function() end,
    registerActionEvents = function() end, registerGlobalPlayerActionEvents = function() end}
HandTool = {registerActionEvents = function() end}
Utils = {}
Utils.overwrittenFunction = function(original, wrapper)
    return function(self, ...) return wrapper(self, original, ...) end
end
Utils.appendedFunction = function(original, appended)
    return function(self, ...) original(self, ...); return appended(self, ...) end
end
local notification, hint, inspectionProgress
ADS_Hud = {showNotification = function(text) notification = text end,
    clearHandActionHint = function() end, setHandActionHint = function(text) hint = text end,
    clearFieldInspectionActivity = function() inspectionProgress = nil end,
    setFieldInspectionActivity = function(value) inspectionProgress = value end}
local wrench = {configFileName = "objects/toolBox/impactWrench.xml",
    getIsHeld = function() return true end, getIsActiveForInput = function() return true end}
player.isOwner, player.isControlled, player.currentHandTool = true, true, wrench
player.getIsInVehicle = function() return false end
player.getAreHandsHoldingObject = function() return false end
player.getIsHoldingHandTool = function(self) return self.currentHandTool ~= nil end
player.getHeldHandTool = function(self) return self.currentHandTool end
player.inputComponent = {player = player}
local stateEvents, entryRegistrations = {}, 0
player.addStateEvent = function(_, callback, target, name)
    entryRegistrations = entryRegistrations + 1
    stateEvents[name] = function() callback(target) end
end
wrench.getCarryingPlayer = function() return player end
wrench.addActionEvent = function(self, name, target, callback)
    callbacks[name] = function(value) callback(target, name, value) end
    return true, name
end
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/input/ADS_PlayerInput.lua")
PlayerInputComponent.registerActionEvents(player.inputComponent)
PlayerInputComponent.registerActionEvents(player.inputComponent)
equal(entryRegistrations, 1, "vehicle entry handler registered once despite input rebinding")
HandTool.registerActionEvents(wrench)
g_time, g_currentDt = 1000, 250
PlayerInputComponent.update(player.inputComponent, 250)
equal(active.activate ~= true, true, "no self-service order: left click has nothing to start")
equal(hint, toolBoxText, "wrench names the missing tool box, not the owner")
notification = nil
callbacks.inspection(0)
for _ = 1, 7 do
    g_time, g_currentDt = g_time + 100, 100
    PlayerInputComponent.update(player.inputComponent, 100)
    callbacks.inspection(1)
end
equal(notification, toolBoxText, "holding the key asks for the tool box")
equal(ADS_WorkshopDialog.INSTANCE, nil, "no window without the tool box")
-- Bare hands may inspect a sale vehicle even when normal farm access refuses.
player.currentHandTool = nil
player.targeter = {getClosestTargetedNodeFromType = function() return 7 end}
g_currentMission.getNodeObject = function() return vehicle end
g_currentMission.accessHandler.canPlayerAccess = function() return false end
g_time = g_time + 1000
PlayerInputComponent.update(player.inputComponent, 250)
callbacks.inspection(0)
equal(active.inspection, true, "foreign sale vehicle can be inspected with bare hands")
g_currentMission.accessHandler.canPlayerAccess = function() return true end

-- Entering the cab stops on-foot updates entirely. The native state event
-- must cancel the actual inspection and clear its HUD without another tick.
vehicle.startFieldVisualInspectionProcess = C.startFieldVisualInspectionProcess
vehicle.getDistanceToNode = function() return 1 end
player.rootNode = 17
local function beginInspection()
    g_time = g_time + 1000
    PlayerInputComponent.update(player.inputComponent, 100)
    callbacks.inspection(0)
    vehicle.spec_AdvancedDamageSystem.fieldInspection.cacheValid = false
    g_currentDt = 100
    for _ = 1, 6 do callbacks.inspection(1) end
    equal(vehicle.spec_AdvancedDamageSystem.fieldInspection.isActive, true, "inspection started through input")
end
beginInspection()
C.advanceFieldVisualInspection(vehicle, 500)
ADS_Hud.setFieldInspectionActivity(0.43)
stateEvents.onEnterVehicle()
equal(vehicle.spec_AdvancedDamageSystem.fieldInspection.isActive, false, "entry event cancels without on-foot update")
equal(vehicle.spec_AdvancedDamageSystem.fieldInspection.elapsedTime, 0, "entry resets inspection progress")
equal(inspectionProgress, nil, "entry immediately hides progress bar")
equal(notification, "ads_field_inspection_cancelled", "entry explains cancellation")
equal(ADS_InspectionDialog.INSTANCE, nil, "cancelled inspection does not open report")
beginInspection()
equal(vehicle.spec_AdvancedDamageSystem.fieldInspection.elapsedTime, 0, "fresh inspection starts from zero after exit")
inputContext = "vehicle"
PlayerInputComponent.update(player.inputComponent, 100)
equal(vehicle.spec_AdvancedDamageSystem.fieldInspection.isActive, false, "context change also cancels when input still updates")
equal(inspectionProgress, nil, "context cancellation clears HUD")
inputContext = "player"
ADS_Utils.getDistanceToVehicleBounds = distance

-- Purchase removes only the live listing: the provenance flag remains true.
listings[vehicle] = nil
equal(U.isVehicleForSale(vehicle), false, "purchase releases access immediately")
equal(vehicle.spec_AdvancedDamageSystem.UEYItem, true, "provenance need not be cleared")
equal(U.showServiceRefusal(vehicle), false, "no owner refusal after purchase")
pcall(ADS_InspectionDialog.updateScreen, screen)
equal(panelVisible, true, "reused report restores bottom buttons")
for _, name in ipairs(buttonNames) do
    equal(screen[name].visible, true, "service button restored after purchase: " .. name)
end
equal(C.getPartRemoveBlockReason(vehicle, "airFilter"), nil, "removal available after purchase")
equal(C.addFluidVolume(vehicle, "motorOil", 2, "ORIGINAL"), 2, "manual refill unlocked")
equal(C.drainFluid(vehicle, "motorOil"), true, "manual drain unlocked")
equal(ADS_Electrical.isValidMobileChargerTarget(vehicle), true, "charging unlocked")
g_modIsLoaded.FS25_UsedEquipmentYards = false
listings[vehicle] = {}
equal(U.isVehicleForSale(vehicle), false, "unloaded UEY cannot block normal vehicles")
print("UEY service access: " .. assertions .. " assertions passed")
