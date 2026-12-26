-- On-foot access, farm authorization, site storage and a vehicle-free dialog.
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
    getText = function(_, key) return key end,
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
print("Workshop management: " .. assertions .. " assertions passed")
