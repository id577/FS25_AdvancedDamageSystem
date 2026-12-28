-- On-foot access, farm authorization, site storage and a vehicle-free dialog.
dofile("scripts/ADS_Units.lua")
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
table.deepCopy = function(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = table.deepCopy(item) end
    return copy
end
g_currentModDirectory = ""
AdvancedDamageSystem = {PART_TYPES = {OEM = "OEM"}}
addModEventListener = function() end
utf8ToUpper = string.upper
Utils = {
    deepCopy = table.deepCopy,
    overwrittenFunction = function(original, callback)
        return function(self, ...) return callback(self, original, ...) end
    end,
    appendedFunction = function(original, callback)
        return function(...) original(...); callback(...) end
    end,
    prependedFunction = function(original, callback)
        return function(...) callback(...); original(...) end
    end
}
local vanillaCalls = 0
local vanillaMenuCalls = 0
VehicleSellingPoint = {
    openMenu = function() vanillaMenuCalls = vanillaMenuCalls + 1 end,
    triggerCallback = function() vanillaCalls = vanillaCalls + 1 end,
    delete = function() end
}
ADS_VehicleHubDialog = {closeWithMachine = function() return false end}
MessageDialog = {onOpen = function() end, onClose = function() end, update = function() end}
Class = function(class, parent)
    class.superClass = function() return parent end
    return {__index = class}
end
GuiOverlay = {STATE_FOCUSED = 1, STATE_HIGHLIGHTED = 2, STATE_SELECTED = 3}
ADS_Utils = {deepCopy = table.deepCopy, updateMoneyBoxLayout = function() end,
    formatDuration = tostring}
ADS_Maintenance = {ADDITIONAL_WORKS_FEATURE = "additionalWorks",
    getVehicleSpec = function(vehicle) return vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil end}
g_i18n = {
    getText = function(_, key) return key == "ads_unit_m" and "m" or key end,
    hasText = function() return false end,
    formatMoney = function(_, value) return tostring(value) end
}
getWorldTranslation = function(node) return node, 0, 0 end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
local active = {}
local farmId = 1
local farm = {farmId = 1, name = "Test farm", money = 100000,
    userIdToPlayer = {[7] = {isFarmManager = true}}}
g_farmManager = {getFarmById = function(_, id) return id == 1 and farm or nil end}
g_localPlayer = {rootNode = 99, getIsInVehicle = function() return false end}
g_currentMission = {
    playerUserId = 7, getFarmId = function() return farmId end,
    getMoney = function() return farm.money end,
    getIsServer = function() return true end,
    missionDynamicInfo = {isMultiplayer = true},
    environment = {dayTime = 23 * 3600000, currentDay = 1, currentPeriod = 1, currentYear = 1},
    placeableSystem = {placeables = {}}, vehicleSystem = {vehicles = {}},
    activatableObjectsSystem = {
        addActivatable = function(_, action) active[action] = true end,
        removeActivatable = function(_, action) active[action] = nil end
    }
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
dofile("gui/elements/ADS_VehicleSummaryTooltip.lua")
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")
local O, W = ADS_OwnWorkshop, ADS_Workshop
local workshopVehicles = {}
local point = {ownWorkshop = true, sellTriggerNode = 10, playerTrigger = 11,
    determineCurrentVehicles = function() return workshopVehicles end}
local building = {spec_workshop = {sellingPoint = point},
    getOwnerFarmId = function() return 1 end, getName = function() return "Test workshop" end}
g_currentMission.placeableSystem.placeables = {building}

equal(O.canManageSite(building, point, 1), true, "own site is accessible")
equal(O.canManageSite(building, point, 2), false, "another farm is excluded")
point.isEnabled = false
equal(O.canManageSite(building, point, 1), false, "disabled point is excluded")
point.isEnabled = true
local ctx = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1})
equal(ctx.farmId, 1, "context uses explicit farm without a vehicle")
equal(ctx.vehicle, nil, "context has no synthesized vehicle")
equal(O.getStorage(nil, point).site, point, "storage uses selected building")
equal(O.getStorage(nil).site, nil, "legacy storage without vehicle stays empty")

-- The existing server permission path must work with explicit farm targets.
equal(O.requestSetting(nil, O.SETTINGS.PARTS_SOURCE, O.PARTS_SOURCES.BUY, nil, 1), true,
    "farm manager changes settings without a vehicle")
equal(O.getRecord(1).settings[O.SETTINGS.PARTS_SOURCE], O.PARTS_SOURCES.BUY, "setting reaches farm state")
farm.userIdToPlayer[7].isFarmManager = false
equal(O.requestSetting(nil, O.SETTINGS.PARTS_SOURCE, O.PARTS_SOURCES.STORAGE, nil, 1), false,
    "farm worker cannot change settings")
farm.userIdToPlayer[7].isFarmManager = true
equal(O.requestSetting(nil, O.SETTINGS.PARTS_SOURCE, O.PARTS_SOURCES.STORAGE, nil, 2), false,
    "manager cannot change another farm")

local function element()
    return {
        setVisible = function(self, value) self.visible = value end,
        setText = function(self, value) self.text = value end,
        setTextColor = function() end, setSelected = function() end,
        setImageFilename = function(self, value) self.filename = value end,
        setImageColor = function() end, setDisabled = function() end,
        invalidateLayout = function() end
    }
end
local dialog = setmetatable({activePage = "overview"}, {__index = ADS_WorkshopDialog})
for _, name in ipairs({"vehicleInfoContainer", "managementInfoContainer", "managementNameValue",
    "managementFarmValue", "managementHoursValue", "managementBaysValue", "managementImage",
    "vehicleButton", "actionButtonBox",
    "balanceElement", "overviewNavButton", "maintenanceNavButton", "repairNavButton",
    "additionalWorksNavButton", "manageNavButton", "manageNavSelection", "managePage",
    "overviewNavSelection", "maintenanceNavSelection", "repairNavSelection", "additionalWorksNavSelection",
    "overviewPage", "maintenancePage", "repairPage", "additionalWorksPage", "planContainer", "orderContainer",
    "headerClockText", "headerStatusOverline", "headerStatusState", "headerStatusDetail"}) do
    dialog[name] = element()
end
local refreshes = 0
dialog.refreshManagePage = function() refreshes = refreshes + 1 end
dialog.buildServiceData = function() error("vehicle service path called in management mode") end
dialog.setupServiceLists = dialog.buildServiceData
dialog.updateInspectionState = dialog.buildServiceData
dialog.syncOrderControls = dialog.buildServiceData
ADS_WorkshopDialog.INSTANCE = dialog
g_gui = {showDialog = function(_, name)
    equal(name, "ADS_WorkshopDialog", "management reuses registered dialog")
    dialog:onOpen()
end, closeDialogByName = function() end}
VehicleSellingPoint.triggerCallback(point, 11, 99, true, false)
local action = point.adsManagementActivatable
equal(vanillaCalls, 1, "vanilla trigger callback is preserved")
equal(active[action], true, "player entry registers management action")
equal(action:getIsActivatable(), true, "empty workshop offers management")
-- Reproduce the reported entry: the player activates the vanilla action,
-- rather than explicitly selecting our additional management action.
VehicleSellingPoint.openMenu(point)
equal(vanillaMenuCalls, 0, "ordinary empty workshop entry bypasses vanilla vehicle screen")
equal(dialog.vehicle, nil, "dialog opens without a vehicle")
equal(dialog.activePage, "manage", "management page selected")
equal(dialog.managementNameValue.text, "Test workshop", "building name in header")
equal(dialog.vehicleInfoContainer.visible, false, "vehicle header hidden")
equal(dialog.managementInfoContainer.visible, true, "building header shown")
equal(dialog.overviewNavButton.visible, false, "vehicle navigation hidden")
equal(dialog.vehicleButton.visible, false, "vehicle footer action hidden")
equal(dialog.planContainer.visible, true, "upgrade plan shown")
equal(dialog.orderContainer.visible, false, "vehicle order hidden")
equal(dialog:isManageAvailable(), true, "management remains available at night")
workshopVehicles = {{}}
VehicleSellingPoint.openMenu(point)
equal(vanillaMenuCalls, 1, "workshop with vehicles keeps vanilla selection")
workshopVehicles = {}
farmId = 2
VehicleSellingPoint.openMenu(point)
equal(vanillaMenuCalls, 2, "another farm cannot redirect to management")
farmId = 1
point.ownWorkshop = false
VehicleSellingPoint.openMenu(point)
equal(vanillaMenuCalls, 3, "dealer keeps vanilla empty vehicle screen")
point.ownWorkshop = true
dialog.workshopTypeText, dialog.workshopTypeOverline = element(), element()
dialog:setWorkshopTypePlate(dialog.workshopType)
equal(#dialog.workshopTypeTooltipCell.adsFluidTooltipRow.badges, 3,
    "management rebuilds workshop tooltip badges without a vehicle")
dialog:update(ADS_Config.MAINTENANCE.OWN_WORKSHOP.MANAGEMENT_UPDATE_DELAY)
equal(refreshes, 2, "management refreshes on its timer")
local closes = 0
dialog.close = function() closes = closes + 1 end
farmId = 2
dialog:update(ADS_Config.MAINTENANCE.OWN_WORKSHOP.MANAGEMENT_UPDATE_DELAY)
equal(closes, 1, "changing farm closes stale management")
farmId = 1
dialog:onClose()
equal(dialog.managementOnly, false, "close clears management mode")
equal(dialog.managementFarmId, nil, "close clears farm context")
equal(dialog.workshopContext, nil, "close clears cached context")
VehicleSellingPoint.triggerCallback(point, 11, 99, false, true)
equal(active[action], nil, "player exit unregisters action")
equal(action:getIsActivatable(), false, "stale action cannot open outside trigger")
VehicleSellingPoint.triggerCallback(point, 11, 99, true, false)
VehicleSellingPoint.delete(point)
equal(point.adsManagementActivatable, nil, "point deletion clears action")
equal(next(active), nil, "point deletion unregisters action")

-- Build the real management data using the explicit farm and building.
dofile("gui/dialogs/workshop/ADS_WorkshopManagePage.lua")
dialog.managementOnly, dialog.managementFarmId = true, 1
dialog.workshopSite, dialog.workshopSitePoint = building, point
dialog.planCart = {}
dialog:buildManageData()
equal(dialog.manageInfo[3], "0/5", "management reads the farm's staff record")
equal(dialog.planSummary.canStart, false, "empty plan cannot start")
equal(dialog:buildStorageSections()[1].rows[1].name,
    "Nothing within " .. tostring(math.floor(O.getStorageRadius() + 0.5)) .. " m of the workshop",
    "empty storage belongs to selected site rather than missing vehicle")

-- Running rows keep the same trash action as queued and unsent procedures.
equal(ADS_WorkshopState.update(O.STATE_MODULE, 1, function(data)
    data.plan = {{id = 1, kind = "hire", target = "mechanic", level = 1,
        cost = 0, status = "running", untilHours = O.getPlanAbsoluteHours() + 24}}
end), true, "running hire prepared")
dialog:buildManageData()
dialog.planList = {}
local attributes = {}
local cell = {getAttribute = function(_, name)
    attributes[name] = attributes[name] or element()
    return attributes[name]
end}
dialog:populateManageCell(dialog.planList, 1, 1, cell)
equal(attributes.planSpinner.visible, true, "running row shows activity spinner")
equal(attributes.planRemove.visible, true, "running row keeps trash button")
equal(attributes.planRemove.adsPlanRow.planId, 1, "trash action carries running plan id")
dialog:onClickRemovePlanItem(attributes.planRemove)
equal(#O.getRecord(1).plan, 0, "trash cancels running procedure through farm action")
equal(O.getRecord(1).staff.mechanic, nil, "cancelled hire remains unhired")
dialog.planCart = {{kind = "hire", target = "mechanic"}}
dialog:buildManageData()
dialog:populateManageCell(dialog.planList, 1, 1, cell)
equal(attributes.planSpinner.visible, false, "reused cart row hides spinner")
equal(attributes.planRemove.visible, true, "cart row keeps trash button")
dialog:onClickRemovePlanItem(attributes.planRemove)
equal(#dialog.planCart, 0, "trash still removes unsent cart item")

ADS_Config.MAINTENANCE.OWN_WORKSHOP.MANAGEMENT_ENABLED = false
dialog:buildManageData()
equal(#dialog.manageSections, 2, "disabled management keeps settings and site storage")
equal(#dialog.manageSections[1].rows, 2, "black info block stays above settings")
equal(dialog.manageSections[1].rows[2].settings[1].key, O.SETTINGS.PARTS_SOURCE,
    "parts source remains as the only setting")
equal(dialog.manageSections[2].rows[1].name,
    "Nothing within " .. tostring(math.floor(O.getStorageRadius() + 0.5)) .. " m of the workshop",
    "site storage stays available without management")
ADS_WorkshopDialog.helpers.setElementBoundsPx = function() end
dialog:populateManageCell(dialog.manageList, 1, 1, cell)
equal(attributes.ownManagementWarningIcon.visible, true, "disabled management shows warning icon")
equal(attributes.ownManagementWarningIcon.filename:match("workshop_status_attention.dds$") ~= nil,
    true, "warning uses existing exclamation icon")
equal(attributes.ownManagementWarningTitle.visible, true, "disabled management shows warning title")
equal(attributes.ownManagementWarningHint.text:find("Own Workshop: Staff and Equipment", 1, true) ~= nil,
    true, "warning names the setting that enables management")
for index = 1, 5 do
    equal(attributes["ownInfoIcon" .. index].visible, false, "warning hides old summary icon")
    equal(attributes["ownInfoSurface" .. index].visible, false, "warning hides old summary tile")
    equal(attributes["ownInfoLabel" .. index].visible, false, "warning hides old summary label")
    equal(attributes["ownInfoValue" .. index].visible, false, "warning hides old summary value")
end
ADS_Config.MAINTENANCE.OWN_WORKSHOP.MANAGEMENT_ENABLED = true
dialog:buildManageData()
dialog:populateManageCell(dialog.manageList, 1, 1, cell)
equal(attributes.ownInfoPlate.visible, false, "summary tiles need no common plate")
equal(attributes.ownManagementWarningIcon.visible, false, "reused cell hides warning when enabled")
equal(attributes.ownManagementWarningTitle.visible, false, "reused cell hides warning title")
equal(attributes.ownManagementWarningDescription.visible, false, "reused cell hides warning explanation")
equal(attributes.ownManagementWarningHint.visible, false, "reused cell hides warning hint")
for index = 1, 5 do
    equal(attributes["ownInfoIcon" .. index].visible, true, "reused cell restores summary icon")
    equal(attributes["ownInfoLabel" .. index].visible, true, "reused cell restores summary label")
    equal(attributes["ownInfoValue" .. index].visible, true, "reused cell restores summary value")
end

local vehicle = {spec_AdvancedDamageSystem = {}, getOwnerFarmId = function() return 1 end,
    getCurrentStatus = function() return "ready" end}
dialog.updateScreen = function(self)
    equal(self.managementOnly, false, "vehicle opening resets management mode before refresh")
    equal(self.managementFarmId, nil, "vehicle opening removes explicit farm")
end
g_gui.showDialog = function() end
ADS_WorkshopDialog.show(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER)
equal(dialog.vehicle, vehicle, "vehicle opening retains actual vehicle")
equal(dialog.workshopContext, nil, "vehicle opening discards management context")

-- Client requests preserve the explicit target through the existing event.
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_WorkshopActionEvent.lua")
g_currentMission.getIsServer = function() return false end
local sent
g_client = {getServerConnection = function() return {
    sendEvent = function(_, event) sent = event end
} end}
O.requestPlan(nil, {{kind = O.PLAN_KINDS.HIRE, target = O.ROLES.MECHANIC}}, nil, 1)
equal(sent.farmId, 1, "client plan sends target farm")
equal(sent.vehicle, nil, "client plan sends no vehicle")
equal(sent.actionId, O.ACTION_START_PLAN, "client sends plan action")
O.requestCancelPlanItem(nil, 4, nil, 1)
equal(sent.farmId, 1, "client cancellation sends target farm")
equal(sent.actionId, O.ACTION_CANCEL_PLAN_ITEM, "client sends cancellation action")
O.requestSetting(nil, O.SETTINGS.PARTS_SOURCE, O.PARTS_SOURCES.STORAGE, nil, 1)
equal(sent.farmId, 1, "client setting sends target farm")

local buffer, cursor = {}, 0
local function write(_, value) buffer[#buffer + 1] = {value = value} end
local function read() cursor = cursor + 1; return buffer[cursor].value end
streamWriteBool, streamWriteString, streamWriteInt32 = write, write, write
streamReadBool, streamReadString, streamReadInt32 = read, read, read
NetworkUtil = {writeNodeObject = write, readNodeObject = read}
sent:writeStream(1, nil)
local received = ADS_WorkshopActionEvent.emptyNew()
received.run = function() end
received:readStream(1, nil)
equal(received.farmId, 1, "event roundtrip preserves farm")
equal(received.vehicle, nil, "event roundtrip preserves absent vehicle")
equal(received.payload, sent.payload, "event roundtrip preserves payload")
equal(cursor, #buffer, "event reader consumes exactly what writer produced")

-- Two managers approve the same level before the server sees either order.
-- Exercise the confirmation callback, event codec and both action directions.
local S = ADS_WorkshopState
dofile("scripts/events/ADS_WorkshopStateSyncEvent.lua")
local function asServer(value)
    g_currentMission.getIsServer = function() return value end
end
asServer(true)
S.reset()
farm.changeBalance = function(self, amount) self.money = self.money + amount end
farm.userIdToPlayer[8] = {isFarmManager = true}
g_farmManager.getFarmByUserId = function(_, id) return farm.userIdToPlayer[id] and farm end
g_currentMission.userManager = {getUserIdByConnection = function(_, conn) return conn.id end}
S.update(O.STATE_MODULE, 1, function(data) data.staff.mechanic = 1 end)
S.flushPendingSync()
local updates, errorText, confirmation = {}, nil, nil
g_server = {broadcastEvent = function(_, event) updates[#updates + 1] = event end}
InfoDialog = {show = function(message) errorText = message end}
ADS_WorkOrderConfirmationDialog = {show = function(view) confirmation = view end}
dialog.vehicle, dialog.managementOnly, dialog.managementFarmId = nil, true, 1
dialog.workshopSite, dialog.workshopSitePoint = building, point
dialog.refreshManagePage = dialog.buildManageData
local function quoteTraining(count)
    dialog.planCart = {}
    for i = 1, count or 1 do
        dialog.planCart[i] = {kind = "train", target = "mechanic"}
    end
    confirmation = nil
    dialog:onClickStartPlan()
    return assert(confirmation)
end
local function approve(view)
    sent = nil
    asServer(false)
    view.callback()
    asServer(true)
    return assert(sent)
end
local function deliver(event, connection)
    buffer, cursor = {}, 0
    event:writeStream(1, connection)
    event.emptyNew():readStream(1, connection)
    equal(cursor, #buffer, "workshop event consumed in full")
end
local function submit(request, userId)
    local result
    deliver(request, {id = userId, getIsServer = function() return false end,
        sendEvent = function(_, response) result = response end})
    return assert(result)
end
local first, second = approve(quoteTraining()), quoteTraining()
equal(submit(first, 7).ok, true, "first manager starts level two")
dialog:buildManageData()
equal(dialog.planPriced[1].level, 3, "page refreshed behind the open confirmation")
local duplicate = approve(second)
local result = submit(duplicate, 8)
equal(result.ok, false, "second approval cannot buy a different course")
equal(result.reason, "ownPlanChanged", "manager must confirm a new quote")
equal(farm.money, 97000, "only the agreed 3000 was charged")
equal(#O.getRecord(1).plan, 1, "one course started")
equal(#updates, 1, "changed plan precedes the rejection")
S.flushPendingSync()
equal(#updates, 1, "regular flush does not duplicate the plan update")
local server = {getIsServer = function() return true end}
asServer(false)
deliver(updates[1], server)
deliver(result, server)
equal(errorText, "ads_ws_error_ownPlanChanged", "rejection prompts review")
equal(dialog.planPriced[1].cost, 6000, "retained cart now shows level three cost")
asServer(true)
equal(submit(duplicate, 8).ok, false, "replay on a new connection is refused")
local third = approve(quoteTraining())
equal(submit(third, 8).ok, true, "new approval queues level three")
equal(O.getRecord(1).plan[2].status, "waiting", "training waits for level two")
equal(farm.money, 91000, "both approved courses charged")
equal(O.requestCancelPlanItem(nil, O.getRecord(1).plan[1].id, nil, 1), true, "cancel training chain")
equal(farm.money, 100000, "both levels refunded")
equal(submit(third, 8).ok, false, "stale level three cannot restart level two")

local costs = ADS_Config.MAINTENANCE.OWN_WORKSHOP.STAFF.mechanic.TRAINING_COST
local stale = approve(quoteTraining())
costs[1] = costs[2]
equal(submit(stale, 7).ok, false, "same level with changed price refused")
equal(S.executeServerAction(O.ACTION_START_PLAN, S.deserializeData(stale.payload), {farmId = 1}),
    false, "trusted commands also respect an explicitly supplied quote")
stale.payload = S.serializeData({items = {{kind = "train", target = "mechanic"}}})
equal(submit(stale, 7).ok, false, "remote training without approval refused")
local pair = approve(quoteTraining(2))
local payload = S.deserializeData(pair.payload)
payload.items[2].level = 2
local valid = pair.payload
pair.payload = S.serializeData(payload)
equal(submit(pair, 7).ok, false, "same price does not authorize a different level")
equal(#O.getRecord(1).plan, 0, "invalid second course blocks the entire plan")
equal(farm.money, 100000, "no partial charge")
asServer(false)
O.requestPlan(vehicle, {{kind = "train", target = "mechanic"}})
local consoleItem = S.deserializeData(sent.payload).items[1]
equal(consoleItem.level, 2, "direct command quotes the vehicle owner's next level")
equal(consoleItem.cost, costs[1], "direct command includes the current price")
asServer(true)
pair.payload = valid
equal(submit(pair, 7).ok, true, "fresh approval after cancellation allows both levels")
equal(#O.getRecord(1).plan, 2, "both confirmed courses in one plan")

-- A manager tries to cancel storage just as another adds a storekeeper.
-- The new hire must be visible before the client explains the rejection.
S.reset()
farm.money = 100000
dialog.planCart = {}
equal(O.requestPlan(nil, {{kind = "hire", target = "mechanic"},
    {kind = "buy", target = "partsStorage"}}, nil, 1), true, "prerequisites ordered")
local paid = farm.money
equal(paid < 100000, true, "storage paid")
S.flushPendingSync()
updates = {}
asServer(false)
dialog:buildManageData()
local function trash(index)
    sent, errorText = nil, nil
    dialog:onClickRemovePlanItem({adsPlanRow = dialog.planSections[1].rows[index]})
    return sent
end
local cancelStorage = assert(trash(2))
asServer(true)
equal(O.requestPlan(nil, {{kind = "hire", target = "storekeeper"}}, nil, 1), true, "storekeeper ordered")
local blocked = submit(cancelStorage, 8)
equal(blocked.ok, false, "server rejects stale cancellation")
equal(blocked.reason, "ownPlanDependency", "server reports a dependent hire")
equal(#updates, 1, "new hire synchronized before the rejection")
equal(submit(cancelStorage, 8).ok, false, "replaying a blocked request remains harmless")
S.flushPendingSync()
equal(#updates, 1, "blocked cancellation does not replicate the same plan again")
equal(farm.money, paid, "no refund while the hire requires storage")
asServer(false)
deliver(updates[1], server)
deliver(blocked, server)
equal(errorText:find("storekeeper", 1, true) ~= nil, true, "rejection names the newly added hire")
for index = 1, 2 do
    equal(trash(index), nil, "blocked prerequisite click sends no cancellation")
    equal(errorText:find("storekeeper", 1, true) ~= nil, true, "click names the dependent hire")
end
equal(#O.getRecord(1).plan, 3, "all items remain until the dependent hire is cancelled")
local cancelHire = assert(trash(3))
asServer(true)
equal(submit(cancelHire, 7).ok, true, "dependent hire can be cancelled")
equal(submit(cancelStorage, 8).ok, true, "storage can now be cancelled")
equal(farm.money, 100000, "storage refunded once")
equal(submit(cancelStorage, 8).reason, "ownPlanItemNotFound", "removed item cannot be cancelled twice")
equal(farm.money, 100000, "no refund for a duplicate request")
equal(O.getRecord(1).plan[1].target, "mechanic", "unrelated hire retained")

-- A dismissal is quoted before another manager starts training. The callback
-- must retain the old terms even after the page refreshes behind the dialog.
S.reset()
farm.money = 100000
g_farmManager.getFarms = function() return {farm} end
S.update(O.STATE_MODULE, 1, function(data)
    data.staff.mechanic = 1
    data.equipment.partsStorage = true
end)
local fire = {kind = "fire", target = "mechanic"}
local sell = {kind = "sell", target = "partsStorage"}
dialog.planCart = {sell, fire}
dialog:onClickStartPlan()
local dismissal = confirmation
equal(dialog.planPriced[2].cost, 600, "original severance")
equal(O.requestPlan(nil, {{kind = "train", target = "mechanic"}}, nil, 1), true,
    "another manager starts training")
local function rejectPlan(event, reason, message)
    local money, record = farm.money, S.serializeData(O.getRecord(1))
    local response = submit(event, 8)
    equal(response.ok, false, message)
    equal(response.reason, reason, message .. " reason")
    equal(farm.money, money, message .. " leaves balance intact")
    equal(S.serializeData(O.getRecord(1)), record, message .. " leaves plan and assets intact")
    return response
end
rejectPlan(approve(dismissal), "ownPlanRoleBusy", "cannot dismiss during training")
g_currentMission.environment.currentDay = g_currentMission.environment.currentDay + 2
O.processServer()
dialog:buildManageData()
equal(dialog.planPriced[2].cost, 1000, "training completed at level two")
local outdated = approve(dismissal)
local rejected = rejectPlan(outdated, "ownPlanChanged", "training invalidates the old dismissal")
asServer(false)
deliver(rejected, server)
equal(errorText, "ads_ws_error_ownPlanChanged", "dismissal prompts review")
equal(dialog.planPriced[2].cost, 1000, "retained cart shows new severance")
asServer(true)

dialog:onClickStartPlan()
local revised = approve(confirmation)
local config = ADS_Config.MAINTENANCE.OWN_WORKSHOP
config.SALARY_MULTIPLIER = 2
rejectPlan(revised, "ownPlanChanged", "same level with changed severance")
equal(S.executeServerAction(O.ACTION_START_PLAN, S.deserializeData(revised.payload), {farmId = 1}),
    false, "trusted dismissal respects an explicit quote")
config.SALARY_MULTIPLIER = 1
local function rejectItems(items, reason, message)
    outdated.payload = S.serializeData({items = items})
    rejectPlan(outdated, reason, message)
end
local quoted = S.deserializeData(revised.payload).items[2]
rejectItems({fire}, "ownPlanChanged", "unpriced remote dismissal")
rejectItems({{kind = "fire", target = "mechanic", cost = quoted.cost, level = 1}},
    "ownPlanChanged", "same severance at a different level")
rejectItems({sell, quoted, sell}, "ownPlanNotOwned", "second sale of one installation")
rejectItems({quoted, sell, quoted}, "ownPlanNotHired", "second dismissal of one employee")
rejectItems({sell, {kind = "buy", target = "partsStorage"}, sell}, "ownPlanNotOwned",
    "repurchase is not an installed replacement")
local before = farm.money
equal(submit(revised, 8).ok, true, "confirmed sale and revised dismissal accepted")
equal(farm.money, before + 6000 - 1000, "one refund and one confirmed severance")
equal(O.getRecord(1).staff.mechanic, nil, "mechanic dismissed")
equal(O.getRecord(1).equipment.partsStorage, nil, "storage sold")

S.update(O.STATE_MODULE, 1, function(data)
    data.staff.mechanic, data.staff.storekeeper = 1, 1
    data.equipment.partsStorage = true
end)
rejectItems({sell}, "ownPlanNeedsFire", "storekeeper still needs storage")
asServer(false)
local mixed = {{kind = "fire", target = "storekeeper"},
    {kind = "train", target = "mechanic", level = 2, cost = O.getTrainingCost("mechanic", 2)}}
O.requestPlan(vehicle, mixed)
local priced = S.deserializeData(sent.payload).items
equal(priced[1].cost, 300, "direct command quotes dismissal alongside approved training")
equal(priced[2].cost, mixed[2].cost, "approved training cost preserved")
mixed[2].cost = mixed[2].cost + 10
O.requestPlan(vehicle, mixed)
asServer(true)
rejectPlan(sent, "ownPlanChanged", "quoting a dismissal cannot replace stale training terms")
before = farm.money
equal(O.requestPlan(vehicle, {{kind = "fire", target = "storekeeper"}, sell}), true,
    "direct command quotes the dismissal before the dependent sale")
equal(S.executeServerAction(O.ACTION_START_PLAN, {items = {fire}}, {farmId = 1}), true,
    "trusted server can request an unpriced dismissal")
equal(farm.money, before + 6000 - 300 - 600, "ordered dismissals and sale use current prices")
print("Workshop management: " .. assertions .. " assertions passed")
