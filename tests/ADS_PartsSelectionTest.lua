-- Shared part allocation, server substitution and the actual order-row status.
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
    return {uniqueId = id, isServer = true, rootNode = {x = 4, y = 0, z = 0},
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
equal(select(2, P.checkOrderParts(vehicle, {procedure}, {boxes = {premium}})),
    "playerPartQualityMismatch", "a better tier does not override the requested quality")

-- Missing boxes are substituted using the same ranking on the server.
local order = {id = 5, status = M.WORK_ORDER_STATUS.RUNNING, procedures = {procedure}}
g_currentMission.vehicleSystem = {vehicles = {low, high, lessStress}}
procedure.partBoxId = "lost"
equal(P.canBeginProcedure(W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, vehicle), vehicle, order, procedure),
    true, "missing box substituted")
equal(procedure.partBoxId, lessStress.uniqueId, "substitution chooses the best remaining box")
B.release(lessStress)
B.reserve(high, vehicle.uniqueId, order.id)
B.reserve(lessStress, vehicle.uniqueId, order.id)
procedure.partBoxId = nil
equal(P.getProcedurePartState(vehicle, order, procedure), B.getState(lessStress),
    "legacy orders bind the best compatible reserved box")
B.release(high)
B.release(lessStress)

-- The timer-driven inventory refresh notices changes to condition/used state.
g_currentMission.vehicleSystem.vehicles = {new}
local signature = P.scanParts(vehicle).signature
new[SPEC].state.isUsed = true
equal(P.scanParts(vehicle).signature ~= signature, true, "used flag invalidates dialog inventory")
new[SPEC].state.isUsed = false

-- Exercise the real order-row population, including recycling a previous row.
Class = function(class) return {__index = class} end
MessageDialog = {}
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
print("ADS_PartsSelection: allocation, substitutions, cached inventory and green/yellow/orange order rows passed")
