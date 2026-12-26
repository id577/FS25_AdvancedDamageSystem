-- Fleet menu tests: the service plan and weak spots come from confirmed data
-- only, and the lower zone shows, sorts and selects them.
-- Run from the mod root with a Lua 5.1+ host.

local function equal(actual, expected, message)
    assert(actual == expected, string.format("%s: expected %s, got %s",
        message, tostring(expected), tostring(actual)))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
g_currentModName, g_currentModDirectory = "ADS", ""
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value) or fallback or 0
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end,
    getVehicleCapability = function() return false end
}
ADS_Components = {
    hasComponentSystem = function() return true end,
    getComponentSystemResource = function() return 1 end,
    createComponentSnapshot = function() return {} end,
    getComponentDefinition = function() return nil end
}
ADS_VehicleProfile = {
    getFluidCapacity = function() return 10 end,
    getConsumableGrade = function() return "S" end,
    getFluidCapacityFamily = function() return "other" end,
    getCatalogValue = function() return nil end
}
AdvancedDamageSystem.getVehicleCapabilities = function() return {} end
AdvancedDamageSystem.hasStoreCategory = function() return false end
ADS_VehiclePerformance = {createEffectSnapshot = function() return {} end}
g_currentMission = {
    environment = {currentDayInPeriod = 1, currentPeriod = 2, currentYear = 3},
    accessHandler = {canPlayerAccess = function() return true end}
}
g_i18n = {
    getText = function(_, key) return key end,
    formatMoney = function(_, price) return tostring(price) end
}
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
MessageDialog = {}
Vehicle = {xmlSchemaSavegame = {register = function() end}}
VehiclePropertyState = {SHOP_CONFIG = 0}
SpecializationUtil = {}
XMLValueType = {FLOAT = "float"}
StoreItemUtil = {}
ToolType = {UNDEFINED = 0}
local sent = {}
g_server = {broadcastEvent = function(_, event) sent[#sent + 1] = event end}
g_fillTypeManager = {getFillTypeNameByIndex = function() return "ADS_MOTOR_OIL_PREMIUM" end}
FillType = {UNKNOWN = 0}
MathUtil = {
    round = function(value) return math.floor(value + 0.5) end,
    vector2Length = function(x, z) return math.sqrt(x * x + z * z) end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
dofile("scripts/events/ADS_LogEntrySyncEvent.lua")
dofile("gui/dialogs/ADS_MaintenanceLogDialog.lua")


unpack = unpack or table.unpack
AdvancedDamageSystem.PART_TYPES = {USED = "used", AFTERMARKET = "aftermarket", OEM = "oem", PREMIUM = "premium"}
AdvancedDamageSystem.WORKSHOP = {DEALER = "dealer", MOBILE = "mobile", PLAYER = "player", OWN = "own"}
AdvancedDamageSystem.INSPECTION_TYPES = {STANDARD = "standard", VISUAL = "visual", COMPLETE = "complete"}
TabbedMenuFrameElement = {}
InventoryAction = {}
GuiOverlay = {STATE_NORMAL = 1}
GuiUtils = {getNormalizedScreenValues = function() return {1, 1} end}
dofile("gui/pages/ADS_InGameMenuFrame.lua")

local M, Frame = ADS_Maintenance, ADS_InGameMenuFrame
local urgency, kinds = M.PLAN_URGENCY, M.PLAN_KINDS
local definitions = {{id = "coolantPump", name = "ads_test_pump"}, {id = "radiator", name = "ads_test_radiator"},
    {id = "starterMotor", name = "ads_test_starter"}}
ADS_Components.getApplicableComponents = function() return definitions end
ADS_Components.getComponentState = function(vehicle, id) return vehicle.live[id] end
ADS_Components.getComponentStressRatio = function(fields) return fields ~= nil and fields.stressRatio or nil end
ADS_Components.getComponentDefinition = function(id)
    for _, definition in ipairs(definitions) do if definition.id == id then return definition end end
end
ADS_Consumables.isConsumableApplicable = function() return true end
ADS_Consumables.canTopUpFluid = function() return true end
local quoted = {}
M.quoteProcedure = function(_, descriptor)
    quoted[#quoted + 1] = descriptor
    local isRefused = descriptor.type == M.PROCEDURE_TYPES.REPAIR_COMPONENT and descriptor.targetId == "starterMotor"
    return {allowed = not isRefused, price = 104, workHours = 0.5, partPrice = 40, materialPrice = 10}
end

local reports = {}
M.getConfirmedData = function(vehicle) return reports[vehicle] end
local function source() return {level = 3, kind = "inspection"} end
local function component(fields)
    return {fields = fields, sources = {resource = source(), stress = source()}, lastSource = source()}
end
local function makeVehicle(name, options)
    options = options or {}
    local vehicle = {
        live = {}, name = name, uniqueId = name, configFileName = name,
        spec_AdvancedDamageSystem = {maintenanceLog = {{id = 1, type = "inspection", isCompleted = true,
            date = {day = 1, month = 2, year = 2}, conditionData = {operatingHours = 10}}},
            consumables = options.consumables or {}, serviceIntervalHours = 5,
            realOperatingTime = (options.hours or 10) * 3600000, currentState = options.state or "ready"},
        getFullName = function(self) return self.name end,
        getOwnerFarmId = function() return 1 end, getIsADSExcluded = function() return false end,
        getLastInspectionDate = function(self) return M.getLastInspectionDate(self) end
    }
    reports[vehicle] = {hasData = true, currentOperatingHours = options.hours or 10,
        items = {breakdowns = options.breakdowns or {}, consumables = options.confirmed or {},
            components = options.components or {}}}
    return vehicle
end
local elapsedHours = 0
M.getServiceIntervalElapsedHours = function() return elapsedHours end
M.getLastInspectionOperatingHours = function() return 10 end

local function find(plan, targetId)
    for index, entry in ipairs(plan) do
        if entry.targetId == targetId or entry.kind == targetId then return entry, index end
    end
end

-- ==========================================================
--                    CONFIRMED DATA ONLY
-- ==========================================================

local healthy = makeVehicle("healthy", {consumables = {motorOil = {level = 0.1, quality = 0.1}}})
healthy.live.coolantPump = {installed = true, resource = 0.05}
equal(#M.getServicePlan(healthy), 0, "hidden wear and low oil never reach the plan")
equal(#M.getWeakSpots(healthy), 0, "hidden wear never becomes a weak spot")

local worn = makeVehicle("worn", {
    consumables = {motorOil = {}, airFilter = {}, coolant = {}, battery = {}},
    components = {coolantPump = component({resource = 0.15}), radiator = component({resource = 0.9, stressRatio = 0.7})},
    breakdowns = {STARTER = {present = true, breakdown = {componentId = "starterMotor"}}},
    confirmed = {
        motorOil = {fields = {level = 0.7, quality = 0.9}, sources = {level = source(), quality = source()}},
        airFilter = {fields = {clogging = 0.4}, sources = {clogging = source()}},
        coolant = {fields = {level = 0.95, quality = "ads_inspection_status_coolant_inhibitors_low"}, sources = {}},
        battery = {fields = {health = 0.95}, sources = {health = source()}}
    }
})
local plan = M.getServicePlan(worn)
local function findWork(entries, targetId)
    for _, entry in ipairs(entries) do
        for _, work in ipairs(entry.works or {entry}) do
            if work.targetId == targetId then return work, entry end
        end
    end
end
local starter, position = find(plan, "starterMotor")
equal(position, 1, "a known fault comes first")
equal(starter.urgency, urgency.NOW, "a known fault is urgent")
equal(starter.procedure.type, M.PROCEDURE_TYPES.REPLACE_COMPONENT, "a part beyond repair is replaced")
equal(find(plan, "coolantPump").urgency, urgency.ATTENTION, "a worn-out part needs attention")
equal(find(plan, "radiator"), nil, "a part to monitor brings no work")
equal(findWork(plan, "motorOil").procedure.type, M.PROCEDURE_TYPES.TOP_UP_FLUID, "good but low oil is topped up")
local _, visit = findWork(plan, "airFilter")
equal(visit.kind, kinds.SERVICE, "consumables that are due together make one visit")
equal(visit.urgency, urgency.ATTENTION, "its most urgent work decides")
equal(#visit.works, 3, "only what is due joins it")
equal(visit.price, 312, "and its price covers all works")
equal(visit.hours, nil, "the service counter did not ask for it")
equal(findWork(plan, "coolant").procedure.type, M.PROCEDURE_TYPES.REPLACE_FLUID, "a coarse quality warning asks for new fluid")
equal(findWork(plan, "battery"), nil, "a good battery needs nothing")
equal(find(plan, kinds.INSPECTION), nil, "a fresh inspection is not repeated")

worn.live.radiator = {installed = false}
equal(find(M.getServicePlan(worn), "radiator").urgency, urgency.NOW, "a dismounted part is urgent")
worn.live.radiator = nil

-- ==========================================================
--              SERVICE, INSPECTION AND WARRANTY
-- ==========================================================

elapsedHours = 4.4
equal(find(M.getServicePlan(worn), kinds.SERVICE).hours, nil, "the service is planned near the end of its interval only")
elapsedHours = 4.6
quoted = {}
local service = find(M.getServicePlan(worn), kinds.SERVICE)
equal(service.urgency, urgency.ATTENTION, "low oil is more urgent than a near service")
equal(service.hours, nil, "so the row does not show the counter")
equal(findWork({service}, "oilFilter") ~= nil, true, "the regular works join the visit")
local oilQuotes = 0
for _, descriptor in ipairs(quoted) do
    if descriptor.targetId == "motorOil" then oilQuotes = oilQuotes + 1 end
end
equal(oilQuotes, 1, "a work is priced once")
local due = find(M.getServicePlan(makeVehicle("due")), kinds.SERVICE)
equal(due.urgency, urgency.SOON, "a near service can wait")
equal(math.abs(due.hours - 0.4) < 0.001, true, "and shows its hours")
elapsedHours = 5.5
equal(find(M.getServicePlan(worn), kinds.SERVICE).urgency, urgency.NOW, "an overdue service is urgent")
elapsedHours = 0

-- Everything due within half of the interval (5 h) after the first work joins
-- its visit: by the last exact reading, or by the counter of the replacement.
local function exact(field, value, hours)
    return {fields = {[field] = value}, sources = {[field] = {level = 3, kind = "inspection", operatingHours = hours}}}
end
local grouped = makeVehicle("grouped", {
    consumables = {motorOil = {}, airFilter = {}, oilFilter = {lastReplacementOperatingHours = 7},
        hydraulicOil = {lastReplacementOperatingHours = 9}},
    confirmed = {motorOil = exact("quality", 0.45, 10), airFilter = exact("clogging", 0.26, 10)}
})
local visits = M.getServiceVisits(grouped, reports[grouped])
equal(#visits, 1, "one visit")
equal(#visits[1].items, 3, "the due oil takes along both filters but not the new hydraulic oil")
reports[grouped].items.consumables.airFilter = exact("clogging", 0.1, 10)
equal(#M.getServiceVisits(grouped, reports[grouped])[1].items, 2, "a filter that lasts longer waits")
reports[grouped].items.consumables.motorOil = exact("quality", 0.9, 10)
equal(#M.getServiceVisits(grouped, reports[grouped]), 0, "nothing starts a visit before a work is needed")
reports[grouped].items.consumables.motorOil = {fields = {quality = 0.45}, sources = {quality = {level = 1, kind = "inspection", operatingHours = 10}}}
equal(M.getConsumableServiceHours(grouped, "motorOil", reports[grouped].items.consumables.motorOil, 10), nil,
    "a rough reading gives no forecast")

local old = makeVehicle("old", {hours = 13})
equal(find(M.getServicePlan(old), kinds.INSPECTION).neverInspected, false, "an old inspection is repeated")
reports[old].hasData = false
equal(find(M.getServicePlan(old), kinds.INSPECTION).neverInspected, true, "an unknown machine is inspected first")
ADS_Warranty = {isFactoryWarrantyActive = function() return true end,
    getFactoryWarrantyRemaining = function() return {months = 0.5, operatingHours = 20} end}
equal(find(M.getServicePlan(healthy), kinds.WARRANTY).months, 0.5, "the end of the warranty is announced")
ADS_Warranty = nil

-- The warranty pays for a known fault and never gives away a hidden one.
local confirmedFault, savedQuote, savedConfirmed = true, M.quoteProcedure, M.hasConfirmedComponentFault
ADS_Warranty = {PRICE_LINE_ID = "warranty", isDefectRevealed = function() return false end,
    getFactoryWarrantyRemaining = function() return nil end,
    isQuoteCovered = function(quote) return quote.lines ~= nil end}
M.quoteProcedure = function(_, descriptor)
    return {allowed = true, price = 0, workHours = 0.5, partPrice = 0, materialPrice = 0,
        lines = descriptor.targetId == "coolantPump" and {{id = "warranty", amount = -104}} or nil}
end
M.hasConfirmedComponentFault = function() return confirmedFault, true end
local covered = find(M.getServicePlan(worn), "coolantPump")
equal(covered.isCovered, true, "a known fault is covered")
equal(covered.price, 0, "and costs nothing")
confirmedFault = false
covered = find(M.getServicePlan(worn), "coolantPump")
equal(covered.isCovered, false, "an unknown fault is not announced by its warranty")
equal(covered.price, 104, "the part keeps its price")
ADS_Warranty, M.quoteProcedure, M.hasConfirmedComponentFault = nil, savedQuote, savedConfirmed

-- ==========================================================
--                        WEAK SPOTS
-- ==========================================================

local spots = M.getWeakSpots(worn, nil, 3)
equal(#spots, 3, "weak spots are limited")
equal(spots[1].targetId, "starterMotor", "a fault is the weakest spot")
equal(spots[2].targetId, "coolantPump", "then the lowest confirmed value")
equal(spots[3].targetId, "radiator", "the accumulated load counts too")
equal(spots[3].isLoad, true, "and says so")
for _, spot in ipairs(M.getWeakSpots(worn)) do
    if spot.targetId == "motorOil" then
        equal(spot.levelKey, "ads_inspection_status_below_minimum", "low oil is named by its dipstick band")
    elseif spot.targetId == "coolant" then
        equal(spot.levelKey, nil, "bad coolant is not a low level")
    end
end

-- ==========================================================
--                       LOWER ZONE
-- ==========================================================

local function element()
    local result = {visible = true, position = {0, 0}, size = {1, 1}, attributes = {}}
    return setmetatable(result, {__index = {
        setText = function(self, text) self.text = text end,
        setTextColor = function(self, ...) self.textColor = {...} end,
        setTextSelectedColor = function(self, ...) self.textSelectedColor = {...} end,
        setVisible = function(self, visible) self.visible = visible end,
        setDisabled = function(self, disabled) self.disabled = disabled end,
        setImageFilename = function(self, filename) self.filename = filename end,
        setImageColor = function(self, _, ...) self.imageColor = {...} end,
        setImageUVs = function() end,
        setPosition = function(self, x, y) self.position = {x, y or self.position[2]} end,
        setSize = function(self, x, y) self.size = {x or self.size[1], y or self.size[2]} end,
        getTextWidth = function(self) return 7 * #(self.text or "") end,
        getAttribute = function(self, name)
            self.attributes[name] = self.attributes[name] or element()
            return self.attributes[name]
        end,
        getDescendantByName = function(self, name) return self:getAttribute(name) end,
        reloadData = function(self) self.reloads = (self.reloads or 0) + 1 end,
        setSelectedItem = function(self, _, index) self.selected = index end
    }})
end
ADS_Utils.applyValueBadge = function(badge, text, label)
    badge:setVisible(true)
    text:setVisible(true)
    text:setText(label)
    return true, 60
end
ADS_PlayerWorkshop = {scanFarmParts = function() return {boxes = {}, stock = {}} end,
    isProcedureSupplied = function(_, procedure) return procedure.targetId == "airFilter" end}
g_currentMission.getFarmId = function() return 1 end
g_storeManager = {getItemByXMLFilename = function() return {imageFilename = "photo.dds"} end}
g_i18n.formatPeriod = function(_, period) return tostring(period) end
ADS_VehiclePerformance.COLORS = {WARNING = {1, 0.4, 0, 1}, CRITICAL = {0.8, 0, 0, 1}}
Frame.MOD_DIR = ""

local inService = makeVehicle("workshop", {state = "repair"})
ADS_VehicleExclusionRequestEvent = {canLocalPlayerSetExcluded = function() return true end}
local frame = setmetatable({
    rows = {{vehicle = healthy}, {vehicle = worn}, {vehicle = inService}}, otherRows = {}, fleetGroups = {}, selectedSection = 1, planByVehicle = {}, planQueue = {}, planRows = {},
    planTimerMs = 0, elementCache = {}, subCategoryState = Frame.SUB_CATEGORY.ACTIVE, selectedRowIndex = 1,
    updateActionButtons = function() end
}, {__index = function(self, key)
    if Frame[key] ~= nil then return Frame[key] end
    if string.match(key, "^fleet") ~= nil or key == "vehicleList" then
        rawset(self, key, element())
        return rawget(self, key)
    end
end})

frame:updateFleetGroups()
frame:updateServicePlans(16)
equal(#frame.planRows, 0, "one vehicle is calculated per frame")
frame:updateServicePlans(16)
frame:updateServicePlans(16)
equal(#frame.planRows, #plan, "the finished fleet fills the plan")
equal(frame.planRows[1].work, "starterMotor", "the most urgent work is on top")
equal(frame.planRows[1].price, "~100", "prices are rounded estimates")
equal(frame.fleetPlanSliderBox.visible, #frame.planRows > 6, "a long plan shows its scroll bar")
local parts, visitRow = {}, nil
for _, row in ipairs(frame.planRows) do
    parts[row.work] = row.isMissingParts
    if row.parts == "1 / 3" then visitRow = row end
end
equal(visitRow ~= nil, true, "a visit counts the parts in stock")
equal(string.find(visitRow.work, "airFilter", 1, true) ~= nil, true, "and names its works")
equal(parts["coolantPump"], true, "a missing part is marked")
frame:updateServicePlans(16)
equal(#frame.planQueue, 0, "the next pass waits for its interval")

frame:onClickFleetPlanList(nil, 1, 1)
equal(frame.selectedRowIndex, 2, "a work leads to its machine")
equal(frame.vehicleList.selected, 2, "and selects it in the table")
equal(frame.planSelectedVehicle, worn, "its works are highlighted")
equal(frame.fleetWeakName2.text, "coolantPump", "the card lists the weak spots")
local red = {ADS_MaintenanceLogDialog.getBarColor(0, false)}
equal(frame.fleetWeakValue1.textColor[1], red[1], "a fault is red")
equal(frame.fleetWeakValue2.textColor[1], red[1], "and so is a worn part")
equal(frame.fleetWeakPrice1.text, "~100", "a part beyond repair is only replaced")
equal(string.match(frame.fleetWeakWorkIcon1.filename, "[%w_]+%.dds$"), "workshop_work_replace.dds", "with the drawing of the work")
local pump = frame.planByVehicle[worn].weakSpots[2]
equal(pump.offers[1].procedureType, M.PROCEDURE_TYPES.REPAIR_COMPONENT, "a repair is offered first")
equal(pump.plannedWork ~= nil, true, "the plan knows the pump")
frame:updateWeakSpotPrice(2, {offers = pump.offers, plannedWork = {price = 300, procedure = {type = M.PROCEDURE_TYPES.REPLACE_COMPONENT}}})
equal(frame.fleetWeakPrice2.text, "~300", "a planned work names the price")
local plannedColor = frame.fleetWeakPrice2.textColor[1]
frame:updateWeakSpotPrice(2, {offers = pump.offers})
equal(frame.fleetWeakPrice2.text, "~100", "without a plan the repair does")
equal(frame.fleetWeakPrice2.textColor[1] < plannedColor, true, "in a muted color")
frame:updateWeakSpotPrice(2, {offers = {{procedureType = M.PROCEDURE_TYPES.REPAIR_COMPONENT, price = 0, isCovered = true}}})
equal(frame.fleetWeakWarranty2.visible, true, "the warranty has a badge")
equal(frame.fleetWeakPrice2.visible, false, "in the place of the price")
local price = 0
for _, entry in ipairs(plan) do price = price + entry.price end
equal(frame.fleetInvestValue.text, "~" .. math.floor(price / 10 + 0.5) * 10, "the card sums up the planned works")
equal(string.find(frame.fleetPlanTotal.text, "~", 1, true), 1, "the plan shows its total")
equal(find(plan, "starterMotor").suppliesPrice, 40, "a component costs its part")
equal(findWork(plan, "coolant").suppliesPrice, 50, "a fluid costs its material")
equal(frame.fleetCardEmptyText.visible, false, "the card replaces the hint")
local selectedId = frame.selectedVehicleId
frame.selectedVehicleId = nil
frame:updateDetailBoxVisibility()
equal(frame.fleetVehiclePanel.visible, false, "no card without a machine")
equal(frame.fleetCardEmptyText.visible, true, "a hint says that no machine is selected")
frame.selectedVehicleId = selectedId
frame:updateDetailBoxVisibility()
local cell = element()
frame:populateCellForItemInSection(frame.fleetPlanList, 1, 1, cell)
equal(cell.attributes.ownSurface.visible, true, "works of the selected machine stand out")
equal(cell.attributes.planWhenText.textSelectedColor[1], red[1], "urgency keeps its color on the list cursor")

-- The zone must end above the button bar of the menu (y 1040 of 1080) and
-- start below the tables. The parent of both starts at y 170 and 250 - 16.
local function readProfile(name)
    local file = assert(io.open("gui/profiles/guiProfiles.xml", "rb"))
    local text = file:read("*a")
    file:close()
    local block = string.match(text, '<Profile name="' .. name .. '".-</Profile>')
    local height = tonumber(string.match(block, '<size value="[%d%.]+px ([%d%.]+)px"/>'))
    return height, tonumber(string.match(block, '<position value="[%-%d%.]+px (%-?[%d%.]+)px"/>'))
end
local zoneHeight, zoneY = readProfile("ads_menuFleetZone")
local frameHeight, frameY = readProfile("ads_menuFleetTableFrame")
local tableHeight = readProfile("ads_menuFleetTableContainer")
equal(170 - zoneY + zoneHeight <= 1032, true, "the zone ends above the button bar")
equal(234 + tableHeight - frameY <= 170 - zoneY - 6, true, "the tables end above the zone")
equal(frameHeight, tableHeight - frameY, "and their frame starts at the header")

local requestedParts
ADS_PlayerWorkshop.getMissingParts = function(_, procedures)
    local parts = {}
    for _, procedure in ipairs(procedures) do
        parts[#parts + 1] = {componentId = procedure.targetId, tier = "OEM", count = 1}
    end
    return parts
end
ADS_PartsDialog = {show = function(_, items) requestedParts = items end}
frame:onClickFleetParts()
local requested = {}
for _, item in ipairs(requestedParts) do requested[item.componentId] = true end
equal(requested.coolantPump, true, "the order starts with the missing parts of the plan")
equal(requested.airFilter, nil, "but not with those in stock")
do
    local machine = {getOwnerFarmId = function() return 1 end, getIsEnterableFromMenu = function() return true end}
    local actions = Frame.getVehicleActionStates(machine)
    equal(actions.canSell and actions.canEnter, true, "an own machine can be sold and entered")
    equal(Frame.getVehicleActionStates(healthy).exclusionTextKey, "ads_fleet_exclude", "and taken out of ADS")
    equal(Frame.getVehicleActionStates(inService).canSell, false, "but not sold while it is being serviced")
    equal(actions.exclusionTextKey, "ads_fleet_include", "a machine outside ADS can be taken in")
    machine.getOwnerFarmId = function() return 2 end
    actions = Frame.getVehicleActionStates(machine)
    equal(actions.canSell or actions.canEnter, false, "the hub of a customer's machine offers neither")
end
frame:updateFleetCard({configFileName = "other", getFullName = function() return "Other" end,
    getOwnerFarmId = function() return 1 end})
equal(frame.fleetWeakEmptyText.text, "ads_fleet_weak_not_managed", "a machine outside ADS says so")
equal(frame.fleetInvestValue.text, "-", "and has no figures")
equal(frame.fleetWeakTitle.visible, false, "without a heading over an empty block")

-- The state of a rough inspection stays a word in a color of its level.
AdvancedDamageSystem.STATES = {TERRIBLE = "terrible", BAD = "bad", NORMAL = "normal", GOOD = "good", EXCELLENT = "excellent"}
local function weakState(value)
    frame:updateWeakSpots(worn, {hasData = true, weakSpots = {{targetId = "coolantPump",
        procedureType = M.PROCEDURE_TYPES.REPLACE_COMPONENT, value = value, isExact = false}}})
    return frame.fleetWeakValue1.text .. " " .. table.concat(frame.fleetWeakValue1.textColor, " ")
end
equal(weakState(0.21), weakState(0.39), "a rough reading does not reveal the exact wear")

local rowCell = element()
frame.rows[1] = {vehicle = healthy, serviceInterval = "4.7 / 5.0", serviceIntervalValue = 0.94,
    serviceIntervalColor = red, condition = "Good", conditionValue = 0.63, conditionShare = 0.8}
frame:updateFleetGroups()
frame:populateCellForItemInSection(frame.vehicleList, 1, 1, rowCell)
equal(rowCell.attributes.serviceIntervalButton.adsVehicle, healthy, "the whole interval opens the hub")
do
    local shown
    ADS_VehicleHubDialog = {show = function(vehicle) shown = vehicle end}
    frame:onClickServiceIntervalEdit(rowCell.attributes.serviceIntervalButton)
    equal(shown, healthy, "of its own row, not of the selected one")
end
equal(rowCell.attributes.serviceIntervalButton.visible, true, "and is shown with an interval")
equal(rowCell.attributes.conditionBar.visible, true, "the condition has its meter")
frame.rows[1] = {vehicle = healthy, condition = "Unknown", conditionValue = -1}
frame:updateFleetGroups()
frame:populateCellForItemInSection(frame.vehicleList, 1, 1, rowCell)
equal(rowCell.attributes.serviceIntervalButton.visible, false, "no button without an interval")
equal(rowCell.attributes.conditionBarFill.visible, false, "no meter for an unknown condition")

-- The band below the table: averages of the state, totals of the money.
local savedRows, savedScale = frame.rows, ADS_Utils.getServiceIntervalDisplayHours
ADS_Utils.getServiceIntervalDisplayHours = function(vehicle) return vehicle.elapsed, 5 end
frame.rows = {
    {vehicle = {elapsed = 1}, ageValue = 2, workingHoursValue = 10, serviceInterval = "1", conditionShare = 0.5,
        conditionValue = 0.5, isConditionExact = true, costValue = 100, leasingPriceValue = 0, priceValue = 1000},
    {vehicle = {elapsed = 4}, ageValue = 5, workingHoursValue = 5, serviceInterval = "4", conditionShare = 0.8,
        conditionValue = 0.61, isConditionExact = false, costValue = 50, leasingPriceValue = 0, priceValue = 500},
    {vehicle = {}, ageValue = 2, workingHoursValue = 0, conditionValue = -1, costValue = 0, leasingPriceValue = 0, priceValue = 0}
}
frame.activeTableFooter = element()
frame.otherRows = {}
frame:updateFleetGroups()
frame:updateFleetTotals()
equal(frame.fleetTotalsTitle.text, "ads_fleet_totals: 3", "the size of the fleet")
equal(frame.fleetTotalAge.text, "3 ads_ws_age_unit", "the average age")
equal(frame.fleetTotalHours.text, "5.0 ads_ws_hours_unit", "the average hours")
equal(frame.fleetTotalInterval.text, "2.5 / 5.0 ads_spec_op_hours_short", "implements have no interval to average")
equal(frame.fleetTotalCondition.text, "~60%", "a rough reading counts with the middle of its level")
equal(frame.fleetTotalCost.text, "150", "the upkeep is a total")
equal(frame.fleetTotalLeasing.text, "-", "no leasing, no total")
equal(frame.fleetTotalPrice.text, "1500", "the value is a total")
frame.otherRows = {{vehicle = {uniqueId = "other"}, ageValue = 7, workingHoursValue = 25, conditionShare = 0.9, conditionValue = 0.9,
    isConditionExact = true, costValue = -1, leasingPriceValue = 8, priceValue = 0}}
frame:updateFleetGroups()
frame:updateFleetTotals()
equal(frame.fleetTotalsTitle.text, "ads_fleet_totals: 4", "other vehicles belong to the fleet")
equal(frame.fleetTotalAge.text, "4 ads_ws_age_unit", "and to its averages")
equal(frame.fleetTotalHours.text, "10.0 ads_ws_hours_unit", "hours included")
equal(frame.fleetTotalInterval.text, "2.5 / 5.0 ads_spec_op_hours_short", "but have no interval")
equal(frame.fleetTotalCondition.text, "~70%", "their condition counts")
equal(frame.fleetTotalCost.text, "150", "their missing upkeep does not")
equal(frame.fleetTotalLeasing.text, "8", "their leasing does")

-- One list, two groups: only the other vehicles have a heading.
local list = frame.vehicleList
equal(frame:getNumberOfSections(list), 2, "the table has two groups")
equal(frame:getNumberOfItemsInSection(list, 1), 3, "ADS machines first")
equal(frame:getNumberOfItemsInSection(list, 2), 1, "then the others")
equal(frame:getTitleForSectionHeader(list, 1), nil, "ADS machines need no heading")
equal(frame:getTitleForSectionHeader(list, 2), "ads_ingame_menu_section_other: 1", "the others have one")
frame.selectedSection, frame.selectedRowIndex = 2, 1
equal(frame:getSelectedVehicle(), frame.otherRows[1].vehicle, "the second group can be selected")
local adsRows = frame.rows
frame.rows = {}
frame:updateFleetGroups()
equal(frame:getNumberOfSections(list), 1, "without ADS machines one group is left")
equal(frame:getFleetRow(1, 1), frame.otherRows[1], "that of the others")
equal(frame:getTitleForSectionHeader(list, 1), "ads_ingame_menu_section_other: 1", "with its heading")
frame.otherRows = {}
frame:updateFleetGroups()
equal(frame:getTitleForSectionHeader(list, 1), nil, "an empty table has none")
frame.rows = adsRows
frame:updateFleetGroups()
equal(frame:getNumberOfSections(list), 1, "without others there is no second group")

-- Machines in service stand on top with their order.
frame.rows[2].isInService = true
frame.rows[2].progress, frame.rows[2].remainingTime, frame.rows[2].serviceIntervalValue = 0.45, "3 h", 0.8
frame:updateFleetGroups()
equal(frame:getTitleForSectionHeader(list, 1), "ads_ingame_menu_section_service: 1", "machines in service come first")
equal(frame:getTitleForSectionHeader(list, 2), "ads_ingame_menu_section_operating: 2", "then the others get a heading")
equal(frame:getCellTypeForItemInSection(list, 1, 1), "serviceVehicleTemplate", "orders have their own row")
equal(frame:getCellTypeForItemInSection(list, 2, 1), "vehicleTemplate", "other machines the common one")
local headerCell, serviceCell = element(), element()
frame:populateSectionHeader(list, 1, headerCell)
equal(headerCell.attributes.serviceTitle.visible, true, "the service heading has its color")
equal(headerCell.attributes.finishTimeTitle.visible, true, "and the columns of the orders")
frame:populateSectionHeader(list, 2, headerCell)
equal(headerCell.attributes.sectionTitle.visible, true, "a recycled heading turns back")
equal(headerCell.attributes.finishTimeTitle.visible, false, "without those columns")
frame:populateCellForItemInSection(list, 1, 1, serviceCell)
equal(serviceCell.attributes.progressBarFill.size[1], 45, "the meter shows the finished share")
frame.rows[2].isInService = nil
frame:updateFleetGroups()
equal(frame.fleetTotalsDivider.visible, true, "a short table has a line above its totals")
for index = 4, 10 do frame.rows[index] = frame.rows[1] end
frame:updateFleetGroups()
frame:updateFleetTotals()
equal(frame.fleetTotalsDivider.visible, false, "a full table needs none")
frame.rows, ADS_Utils.getServiceIntervalDisplayHours = savedRows, savedScale

-- The time left covers the queue as well as the works after it.
local savedFinish, savedHours = M.getServiceFinishTime, ADS_Workshop.getAbsoluteHours
ADS_Workshop.getAbsoluteHours = function() return 5 * 24 + 8 end
M.getServiceFinishTime = function() return 10, 0 end
equal(M.getServiceRemainingHours(worn), 2, "queue and works together")
M.getServiceFinishTime = function() return 1, 1 end
equal(M.getServiceRemainingHours(worn), 17, "over midnight too")
M.getServiceFinishTime, ADS_Workshop.getAbsoluteHours = savedFinish, savedHours

ADS_Evacuation = {canOffer = function() return true end, canCancel = function() return false end}
frame:updateFleetCard(inService)
equal(frame.fleetEvacuateButton.disabled, true, "a machine in service cannot be evacuated")
frame:updateFleetCard(worn)
equal(frame.fleetEvacuateButton.disabled, false, "others can")
ADS_Evacuation = nil

frame:updateWeakSpots(worn, {hasData = true, weakSpots = {}})
equal(frame.fleetNoProblemsBox.visible, true, "a machine without problems has a check mark")
equal(frame.fleetWeakEmptyText.visible, false, "instead of the plain line")
frame:updateWeakSpots(worn, {hasData = false, weakSpots = {}})
equal(frame.fleetNoProblemsBox.visible, false, "but not before its first inspection")
equal(frame.fleetWeakEmptyText.text, "ads_fleet_weak_unknown", "which the card asks for")

-- The player hides the lower zone and the table takes its place.
local saves = 0
ADS_Config.saveHudSettings = function() saves = saves + 1 end
for _, id in ipairs({"activeTableContainer", "activeTableFrame", "activeTableSurface"}) do frame[id] = element() end
frame.reloadRows = function(self) self:updateFleetTotals() self:updateDetailBoxVisibility() end
frame:updateFleetDetailsLayout()
local listHeight, tableHeight = frame.vehicleList.size[2], frame.activeTableContainer.size[2]
equal(frame.fleetDetailsText.text, "ads_fleet_details_hide", "the zone is shown at first")
frame:onClickFleetDetails()
equal(frame.fleetZone.visible, false, "a click hides it")
equal(frame.fleetDetailsText.text, "ads_fleet_details_show", "the button brings it back")
local rowStep = listHeight / 399 * 40
equal(math.abs(frame.vehicleList.size[2] - listHeight - 7 * rowStep) < 1e-6, true, "the table gets whole rows")
equal(math.abs(frame.activeTableContainer.size[2] - tableHeight - 7 * rowStep) < 1e-6, true, "with its frame")
equal(frame.fleetTotalsDivider.visible, true, "ten rows no longer fill it")
frame:onClickFleetDetails()
equal(frame.fleetZone.visible, true, "a second click shows the zone")
equal(frame.vehicleList.size[2], listHeight, "and the table shrinks back")
equal(saves, 2, "the choice is kept for the next session")

-- The inventory hides its own zone, with the same button.
for _, id in ipairs({"inventoryTableContainer", "invTableArea", "invTableFrame", "invTableSurface", "invToolsList",
    "invConsumablesList", "invPartsList", "invDetailsText", "invDetailsIcon"}) do frame[id] = element() end
frame:updateFleetDetailsLayout()
local invHeight, fleetHeight = frame.invToolsList.size[2], frame.vehicleList.size[2]
frame:onClickInventoryDetails()
equal(frame.invDetailsText.text, "ads_fleet_details_show", "the button of the inventory changes")
equal(math.abs(frame.invToolsList.size[2] - invHeight - 7 * rowStep) < 1e-6, true, "its table grows")
equal(frame.vehicleList.size[2], fleetHeight, "the vehicle table keeps its zone")
equal(frame.fleetDetailsText.text, "ads_fleet_details_hide", "and its button")
frame:onClickInventoryDetails()
equal(frame.invToolsList.size[2], invHeight, "and shrinks back")

-- The gap below a headerless group belongs to the next group, even when the list
-- rebuilds its sections and updates the view in one call.
Utils = {prependedFunction = function(original, added)
    return function(...) added(...) return original(...) end
end}
SmoothListElement = {CHECK_OFFSET_EPSILON = 0.01}
local gapList = {sections = {}, viewOffset = 0, getLengthOfItemFast = function() return 37 end}
function gapList:buildSectionInfo()
    self.sections = {{numItems = 2, itemOffsets = {0, 40}, endOffset = 80},
        {numItems = 1, itemOffsets = {[0] = 80, 120}, endOffset = 157}}
    self:updateView()
end
-- SmoothList's search for the first visible row.
function gapList:updateView()
    self.firstOffset = nil
    for _, section in ipairs(self.sections) do
        if self.viewOffset < section.endOffset then
            local first = 0
            for i = 0, section.numItems do
                local offset = section.itemOffsets[i]
                if offset ~= nil and self.viewOffset + SmoothListElement.CHECK_OFFSET_EPSILON < offset + 37 then
                    first = i
                    break
                end
            end
            self.firstOffset = section.itemOffsets[first]
            return
        end
    end
end
ADS_Utils.trimHeaderlessListSections(gapList)
for viewOffset, expected in pairs({[0] = 0, [76.9] = 40, [76.995] = 80, [77] = 80, [78.5] = 80, [79.99] = 80, [80] = 80}) do
    gapList.viewOffset = viewOffset
    gapList:buildSectionInfo()
    equal(gapList.firstOffset, expected, "the first visible row at offset " .. viewOffset)
end

print("ADS_FleetMenuTest: PASS")
