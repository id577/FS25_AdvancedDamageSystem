-- Shared part allocation, server substitution and the actual order-row status.
dofile("scripts/ADS_Units.lua")
-- Run: node tmp/lua-check/run-lua.js tests/ADS_PartsSelectionTest.lua
dofile("tests/ADS_RemovedPartsTest.lua")

local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local P, B, M, W = ADS_PlayerWorkshop, ADS_SparePartsBox, ADS_Maintenance, ADS_Workshop
local SPEC = "spec_ADS_TEST.adsSparePartsBox"
local vehicle = {isServer = true, uniqueId = "selectionTractor", configFileName = "tractor.xml",
    rootNode = {x = 0, y = 0, z = 0}, size = {width = 3, length = 6},
    spec_AdvancedDamageSystem = {}, getOwnerFarmId = function() return 1 end}
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end
local procedure = {type = M.PROCEDURE_TYPES.REPLACE_COMPONENT, targetId = "radiator",
    partType = AdvancedDamageSystem.PART_TYPES.OEM, duration = 1000, remainingTime = 1000}
local function box(id, resource, stress, isUsed, tier)
    return {uniqueId = id, isServer = true, rootNode = {x = 4, y = 0, z = 0}, getOwnerFarmId = vehicle.getOwnerFarmId,
        [SPEC] = {state = {componentId = "radiator", tier = tier or "OEM", vehicleModel = "tractor.xml",
            resource = resource, stress = stress, isUsed = isUsed},
            reservation = {vehicleId = "", workOrderId = 0}}}
end
local low = box("low", 0.5, 0, true)
local high = box("high", 0.9, 0.2, true)
local lessStress = box("lessStress", 0.9, 0.1, true)
local pristineUsed = box("pristineUsed", 1, 0, true)
local new = box("new", 1, 0, false)
local premium = box("premium", 1, 0, false, "PREMIUM")
local inventory = {boxes = {low, high, lessStress, pristineUsed, new, premium}}
local allowed, _, allocations = P.checkOrderParts(vehicle,
    {procedure, procedure, procedure, procedure, procedure}, inventory)
equal(allowed, true, "all requests have distinct matching parts")
for index, expected in ipairs({new, pristineUsed, lessStress, high, low}) do
    equal(allocations[index].boxes[1], expected, "new first, then resource, then stress")
    equal(allocations[index].isUsed, index ~= 1, "status follows the allocated box")
end
equal(inventory.boxes[1], low, "allocation does not reorder the cached inventory")
equal(P.reserveOrderParts(vehicle, {id = 4, procedures = {procedure}}, {allocations[1]}), true,
    "server reserves the allocation shown by the dialog")
equal(procedure.partBoxId, new.uniqueId, "the chosen new box is bound to the procedure")
B.release(new)
procedure.partBoxId = nil
equal(select(2, P.checkOrderParts(vehicle, {procedure}, {boxes = {premium}})),
    "playerPartQualityMismatch", "a better tier does not override the requested quality")

-- Missing boxes are substituted using the same ranking on the server.
local order = {id = 5, status = M.WORK_ORDER_STATUS.RUNNING, procedures = {procedure}}
new.getOwnerFarmId = function() return 2 end
equal(P.reserveOrderParts(vehicle, order, {allocations[1]}), false, "owner changed after allocation")
g_currentMission.vehicleSystem = {vehicles = {new, low, high, lessStress}}
procedure.partBoxId = "lost"
equal(P.canBeginProcedure(W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, vehicle), vehicle, order, procedure),
    true, "missing box substituted")
equal(procedure.partBoxId, lessStress.uniqueId, "substitution chooses the best remaining box")
equal(B.isReserved(new), false, "substitution cannot take the other farm's better part")
lessStress.getOwnerFarmId = new.getOwnerFarmId
equal(P.getProcedurePartState(vehicle, order, procedure), nil, "a transferred box cannot be installed")
lessStress.getOwnerFarmId, new.getOwnerFarmId = vehicle.getOwnerFarmId, vehicle.getOwnerFarmId
B.release(lessStress)
B.reserve(high, vehicle.uniqueId, order.id)
B.reserve(lessStress, vehicle.uniqueId, order.id)
procedure.partBoxId = nil
equal(P.getProcedurePartState(vehicle, order, procedure), B.getState(lessStress),
    "legacy orders bind the best compatible reserved box")
B.release(high)
B.release(lessStress)
procedure.partBoxId = nil

-- The timer-driven inventory refresh notices changes to condition/used state.
g_currentMission.vehicleSystem.vehicles = {new}
local signature = P.scanParts(vehicle).signature
new[SPEC].state.isUsed = true
equal(P.scanParts(vehicle).signature ~= signature, true, "used flag invalidates dialog inventory")
new[SPEC].state.isUsed = false

-- Exercise the real order-row population, including recycling a previous row.
Class = function(class) return {__index = class} end
MessageDialog = {}
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")
M.quoteProcedure = function(_, descriptor)
    return {allowed = true, procedure = descriptor, requirements = {parts = M.getProcedurePartRequirement(descriptor)}}
end
local status = {
    setVisible = function(self, value) self.visible = value end,
    setText = function(self, value) self.text = value end,
    setTextColor = function(self, ...) self.color = {...} end
}
local cell = {getAttribute = function(_, name) return name == "orderPartStatus" and status or nil end}
local item = {id = "replacement", procedureType = procedure.type, targetId = procedure.targetId,
    partType = procedure.partType}
local dialog = setmetatable({vehicle = vehicle, workshopType = AdvancedDamageSystem.WORKSHOP.PLAYER,
    orderList = {}, orderListItems = {item}, orderSelection = {}, orderQualityById = {},
    isManageList = function() return false end}, {__index = ADS_WorkshopDialog})
for _, case in ipairs({
    {boxes = {low}, key = "ads_self_repair_part_used", color = ADS_Utils.COLOR_YELLOW},
    {boxes = {low, new}, key = "ads_self_repair_part_available", color = ADS_Utils.COLOR_GREEN},
    {boxes = {}, key = "ads_self_repair_part_missing", color = ADS_Utils.COLOR_ORANGE},
    {boxes = {pristineUsed}, key = "ads_self_repair_part_used", color = ADS_Utils.COLOR_YELLOW}
}) do
    local _, _, results = P.checkOrderParts(vehicle, {procedure}, {boxes = case.boxes})
    dialog.orderPartsById = {[item.id] = results[1]}
    dialog:populateCellForItemInSection(dialog.orderList, 1, 1, cell)
    equal(status.visible, true, "part status is visible")
    equal(status.text, case.key, "part status uses the matching localized message")
    for index = 1, 4 do equal(status.color[index], case.color[index], "part status color") end
end
-- The actual fluid action cards explain a sufficient level, while material
-- shortages retain the intentional option to add work to the order.
local function upvalue(fn, name)
    for index = 1, 100 do
        local key, value = debug.getupvalue(fn, index)
        if key == name then return value end
        if key == nil then break end
    end
    error("Missing tested closure " .. name)
end
local register = upvalue(ADS_WorkshopDialog.buildServiceData, "registerOrderItem")
local canAdd = upvalue(ADS_WorkshopDialog.buildServiceData, "canAddQuotedItem")
local renderDetails = upvalue(ADS_WorkshopDialog.populateCellForItemInSection, "populateServiceDetails")
local configureAction = upvalue(ADS_WorkshopDialog.populateCellForItemInSection, "configureDynamicAction")
local topUpItem = register({id = "fluid_top_up", procedureType = M.PROCEDURE_TYPES.TOP_UP_FLUID,
    targetId = "motorOil", consumableQuality = "ORIGINAL", hours = 0.08, disabled = true})
local replaceItem = register({id = "fluid_replace", procedureType = M.PROCEDURE_TYPES.REPLACE_FLUID,
    targetId = "motorOil", consumableQuality = "ORIGINAL", hours = 0.08})
local quotes = {
    [M.PROCEDURE_TYPES.TOP_UP_FLUID] = {allowed = false, reason = "fluidTopUpNotRequired",
        blockedByWorkshop = false, price = 0, quantity = 0.6},
    [M.PROCEDURE_TYPES.REPLACE_FLUID] = {allowed = false, reason = "stockMaterialMissing",
        blockedByWorkshop = true, price = 0, quantity = 13.5}
}
M.quoteProcedure = function(_, descriptor) return quotes[descriptor.type] end
g_i18n.formatNumber = function(_, value) return tostring(value) end
g_i18n.formatMoney = function(_, value) return tostring(value) end
local function control()
    return {setVisible = function(self, value) self.visible = value end,
        setText = function(self, value) self.text = value end,
        setTextColor = function(self, ...) self.color = {...} end,
        setDisabled = function(self, value) self.disabled = value end,
        setSelected = function() end, setImageFilename = function() end}
end
local elements = {currentConditionTitle = control(), primaryActionDescription = control(),
    secondaryActionDescription = control()}
local detailCell = {getAttribute = function(_, name) return elements[name] end}
local fluidRow = {primaryId = topUpItem.id, primaryActionKind = "topUp",
    secondaryId = replaceItem.id, secondaryActionKind = "replaceFluid"}
renderDetails(dialog, detailCell, fluidRow, false)
equal(elements.primaryActionDescription.text, "There is enough fluid. No top-up is needed.",
    "sufficient fluid replaces the positive top-up description")
for channel = 1, 4 do
    equal(elements.primaryActionDescription.color[channel], ADS_Utils.COLOR_ORANGE[channel],
        "sufficient-fluid explanation is orange")
end
equal(elements.secondaryActionDescription.text, W.formatReason("stockMaterialMissing"),
    "replacement still explains a material shortage")
equal(canAdd(dialog, quotes[M.PROCEDURE_TYPES.REPLACE_FLUID]), true,
    "material shortages still permit adding work to the order")
equal(canAdd(dialog, quotes[M.PROCEDURE_TYPES.TOP_UP_FLUID]), false,
    "a sufficient level does not permit topping up")
local topUpButton, replaceButton, actionIcon = control(), control(), control()
replaceItem.disabled = not canAdd(dialog, quotes[M.PROCEDURE_TYPES.REPLACE_FLUID])
configureAction(dialog, topUpButton, actionIcon, nil, nil, topUpItem.id, "top_up.dds")
configureAction(dialog, replaceButton, actionIcon, nil, nil, replaceItem.id, "replace.dds")
equal(topUpButton.disabled, true, "sufficient fluid keeps top-up disabled")
equal(replaceButton.disabled, false, "material shortage keeps the requested order-planning behavior")
quotes[M.PROCEDURE_TYPES.TOP_UP_FLUID].allowed = true
quotes[M.PROCEDURE_TYPES.TOP_UP_FLUID].reason = nil
renderDetails(dialog, detailCell, fluidRow, false)
equal(elements.primaryActionDescription.text ~= "There is enough fluid. No top-up is needed.", true,
    "a recycled card restores the action description when topping up is available")
for channel = 1, 4 do equal(elements.primaryActionDescription.color[channel], 1,
    "available action description returns to white") end

quotes[M.PROCEDURE_TYPES.REPLACE_FLUID].reason = "workshopConsumableNotOffered"
renderDetails(dialog, detailCell, fluidRow, false)
equal(elements.secondaryActionDescription.text, "Self-service: replace it manually.",
    "self-service explains direct manual replacement")
for channel = 1, 4 do equal(elements.secondaryActionDescription.color[channel], ADS_Utils.COLOR_ORANGE[channel],
    "manual replacement explanation remains orange") end
dialog.workshopType = AdvancedDamageSystem.WORKSHOP.DEALER
renderDetails(dialog, detailCell, fluidRow, false)
equal(elements.secondaryActionDescription.text, W.formatReason("workshopConsumableNotOffered"),
    "another workshop keeps its actual service restriction")

do
    local origQuoteProcedure = M.quoteProcedure
    local origCalcConsumable = M.calculateConsumableProcedure
    local origConsumablePack = ADS_ConsumablePack

    local oilFilterItem = register({id = "consumable_oilFilter_replace",
        procedureType = M.PROCEDURE_TYPES.REPLACE_CONSUMABLE,
        targetId = "oilFilter", consumableQuality = "ORIGINAL", hours = 0.25})
    local batteryItem = register({id = "consumable_battery_replace",
        procedureType = M.PROCEDURE_TYPES.REPLACE_CONSUMABLE,
        targetId = "battery", consumableQuality = "ORIGINAL", hours = 0.25})

    local function boxFilter(id, isUsed, resource)
        return {uniqueId = id, isServer = true, rootNode = {x = 4, y = 0, z = 0},
            [SPEC] = {state = {componentId = "oilFilter", tier = "OEM", vehicleModel = "tractor.xml",
                resource = resource, stress = 0, isUsed = isUsed},
                reservation = {vehicleId = "", workOrderId = 0}}}
    end
    local usedFilterBox = boxFilter("usedFilter", true, 0.7)
    local newFilterBox = boxFilter("newFilter", false, 1.0)

    M.quoteProcedure = function(_, descriptor)
        return {allowed = true, procedure = descriptor, price = 0, workHours = 0.25,
            requirements = {parts = M.getProcedurePartRequirement(descriptor)}}
    end
    M.calculateConsumableProcedure = function(_, _, targetId)
        if targetId == "battery" then
            return {grade = "M", quantity = 1}
        end
        return nil
    end

    local stockDialog = setmetatable({vehicle = vehicle, workshopType = AdvancedDamageSystem.WORKSHOP.OWN,
        orderList = {}, orderListItems = {oilFilterItem, batteryItem}, orderSelection = {},
        orderQualityById = {[oilFilterItem.id] = "ORIGINAL", [batteryItem.id] = "ORIGINAL"},
        isManageList = function() return false end}, {__index = ADS_WorkshopDialog})
    local filterRow = {primaryId = oilFilterItem.id, primaryActionKind = "replaceConsumable"}
    local batteryRow = {primaryId = batteryItem.id, primaryActionKind = "replaceConsumable"}

    -- Boxed filter: only used box in stock -> used consumable description; with new box -> new description.
    stockDialog.partsInventory = {boxes = {usedFilterBox}, stock = {}}
    renderDetails(stockDialog, detailCell, filterRow, false)
    equal(elements.primaryActionDescription.text, "Install a used consumable from stock - current condition",
        "used boxed filter in stock shows used consumable description")

    stockDialog.partsInventory = {boxes = {usedFilterBox, newFilterBox}, stock = {}}
    renderDetails(stockDialog, detailCell, filterRow, false)
    equal(elements.primaryActionDescription.text, "Install a new consumable - 100% condition",
        "new boxed filter in stock shows new consumable description")

    -- Loose graded consumable (battery) in OWN stock: used loose battery vs new battery/pallet.
    local usedBatteryPack = {isPack = true, targetId = "battery", grade = "M", quality = "ORIGINAL",
        condition = 0.75, isUsed = true, isPallet = false, count = 1, rootNode = {x = 4, y = 0, z = 0}}
    local newBatteryPallet = {isPack = true, targetId = "battery", grade = "M", quality = "ORIGINAL",
        condition = 1.0, isUsed = false, isPallet = true, count = 4, rootNode = {x = 4, y = 0, z = 0}}
    ADS_ConsumablePack = {
        isPack = function(obj) return obj ~= nil and obj.isPack == true end,
        getPartState = function(obj) return obj end,
        getSelection = function(obj) return 2, obj.quality, obj.count end,
        isExtractablePallet = function(obj) return obj.isPallet == true end,
        isGrippable = function(obj) return not obj.isPallet end,
        getPartCondition = function(obj) return obj.condition end,
        isUsed = function(obj) return obj.isUsed == true end
    }

    stockDialog.partsInventory = {boxes = {}, stock = {}}
    P.collectStockSources(usedBatteryPack, stockDialog.partsInventory.stock)
    renderDetails(stockDialog, detailCell, batteryRow, false)
    equal(elements.primaryActionDescription.text, "Install a used consumable from stock - current condition",
        "used loose battery in stock shows used consumable description")

    stockDialog.orderListItems = {batteryItem}
    stockDialog:populateCellForItemInSection(stockDialog.orderList, 1, 1, cell)
    equal(status.visible, true, "stock battery order status is visible")
    equal(status.text, "ads_self_repair_part_used", "used stock battery order row shows Used part")
    for index = 1, 4 do equal(status.color[index], ADS_Utils.COLOR_YELLOW[index], "used stock battery status color") end

    P.collectStockSources(newBatteryPallet, stockDialog.partsInventory.stock)
    renderDetails(stockDialog, detailCell, batteryRow, false)
    equal(elements.primaryActionDescription.text, "Install a new consumable - 100% condition",
        "pallet/new battery takes priority and shows new consumable description")

    stockDialog:populateCellForItemInSection(stockDialog.orderList, 1, 1, cell)
    equal(status.text, "ads_self_repair_part_available", "new stock battery order row shows Part available")
    for index = 1, 4 do equal(status.color[index], ADS_Utils.COLOR_GREEN[index], "new stock battery status color") end

    M.quoteProcedure = origQuoteProcedure
    M.calculateConsumableProcedure = origCalcConsumable
    ADS_ConsumablePack = origConsumablePack
end

print("ADS_PartsSelection: allocation, order rows, fluid refusal, self-service copy and material-shortage planning passed")
