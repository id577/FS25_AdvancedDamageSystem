-- Residual prices, shared dealer handover, R actions, free destruction and
-- server validation. Run: node tmp/lua-check/run-lua.js tests/ADS_PartsResaleTest.lua
local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, low, high) return math.min(math.max(value, low), high) end
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
AdvancedDamageSystem = {WORKSHOP = {DEALER = "dealer", OWN = "own", MOBILE = "mobile"},
    PART_TYPES = {OEM = "oem", USED = "used", AFTERMARKET = "aftermarket", PREMIUM = "premium"}}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
MathUtil = {vector2Length = function(x, z) return math.sqrt(x*x + z*z) end,
    vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
function getWorldTranslation(node) return node.x, node.y, node.z end
ADS_Canisters = {isParked = function(object) return object.parked == true end,
    GRADE_BY_DESIGN_CONFIG = {"S", "M", "L"}, QUALITY_BY_FILL_UNIT_CONFIG = {"LIZARD", "ORIGINAL", "PREMIUM"},
    getGradedPartPrice = function(_, _, quality) return quality == "PREMIUM" and 160 or 100 end}
ADS_Components = {getConfiguredVehiclePrice = function() return 100000 end}
ADS_VehicleProfile = {getBrandReliability = function() return 1, 1 end}
ADS_Maintenance = {getPartPrice = function(_, _, tier) return tier == "premium" and 1600 or 1000 end,
    getFilterPrice = function() return 100 end}
ADS_ServiceMaterial = {getCost = function(object) return object.cost or 0 end}
local model = {xmlFilename = "tractor.xml", name = "Tractor"}
g_storeManager = {getItemByXMLFilename = function(_, filename) return filename == "tractor.xml" and model or nil end}
NetworkUtil = {convertFromNetworkFilename = function(filename) return filename end,
    getObjectId = function(object) return object.uniqueId end}
local balanceChanges, paymentAllowed = {}, true
ADS_Workshop = {
    getSiteType = function(site) return site.kind end,
    isSiteAccessibleToFarm = function() return true end,
    isVehicleInSellingPoint = function() return false end,
    changeFarmBalance = function(farmId, amount)
        if not paymentAllowed then return false end
        balanceChanges[#balanceChanges + 1] = {farmId = farmId, amount = amount}
        return true
    end
}
local position = {x = 1, y = 0, z = 0}
g_localPlayer = {farmId = 1, getPosition = function() return position.x, position.y, position.z end,
    getIsInVehicle = function() return false end}
local function site(x, kind)
    return {kind = kind, spec_workshop = {sellingPoint = {sellTriggerNode = {x = x, y = 0, z = 0}}}}
end
g_currentMission = {placeableSystem = {placeables = {site(0, "dealer"), site(100, "dealer"), site(200, "own")}},
    accessHandler = {canPlayerAccess = function(_, object) return object.access ~= false end},
    connectionsToPlayer = {}, activatableObjectsSystem = {addActivatable = function() end, removeActivatable = function() end}}
g_server = {}
FillType = {UNKNOWN = 0}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name) return name == "ADS_USED_OIL" and 1 or 2 end}
g_i18n = {getText = function(_, key)
    if key == "ads_parts_dispose_question" then return "Destroy %s?" end
    if key == "ads_used_fluids_pallet_count" then return "(%d pallets)" end
    return key
end, formatMoney = function(_, amount) return tostring(amount) end}
dofile("scripts/core/ADS_PartsShop.lua")
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
local S, B, F, O = ADS_PartsShop, ADS_SparePartsBox, ADS_UsedFluids, ADS_OilBarrels
local BOX, PACK, PALLET = "spec_ADS_TEST.adsSparePartsBox", "spec_ADS_TEST.adsConsumablePack", "spec_ADS_TEST.adsBarrelPallet"
local function item(id, x, farmId)
    return {uniqueId = id, isServer = true, rootNode = {x = x, y = 0, z = 0},
        getOwnerFarmId = function() return farmId or 1 end,
        getName = function() return id end, getImageFilename = function() return "part.dds" end,
        delete = function(self) self.isDeleted = true end}
end
local function box(id, resource, x, tier, farmId)
    local object = item(id, x or 0, farmId)
    object[BOX] = {state = {componentId = "radiator", vehicleModel = "tractor.xml", resource = resource,
        stress = 0.2, tier = tier or "OEM"}, reservation = {vehicleId = "", workOrderId = 0}}
    return object
end
local function fluid(id, stream, liters, x, farmId)
    local object = item(id, x or 0, farmId)
    object[PALLET], object.customEnvironment, object.liters = {}, "ADS_TEST", liters
    object.getFillUnitFillLevel = function(self) return self.liters end
    object.getFillUnitSupportsFillType = function(_, _, fillType) return fillType == (stream == "oil" and 1 or 2) end
    return object
end
local function quoteSignature(object) return F.getQuoteSignature(F.getDeliveryQuote(object)) end

for _, entry in ipairs({{1, 800}, {0.75, 338}, {0.5, 100}, {0.2, 6}, {0.1, 1}, {0, 0}}) do
    equal(S.getResidualValue(1000, entry[1]), entry[2], "resource curve")
end
equal(S.getResidualValue(1000, -1), 0, "negative resource is worthless")
equal(S.getResidualValue(1000, 2), 800, "resource is capped")
local fresh, worn = box("fresh", 1), box("worn", 0.5)
equal(B.getSellPrice(fresh), 800, "vanilla uses shared valuation")
equal(B.getSellPrice(worn), 100, "removed part is valuable even with no purchase cost")
equal(S.getResaleInfo(box("premium", 0.5, 0, "PREMIUM")).value, 160, "original tier prices the part")
equal(S.getResaleInfo(box("legacyUsed", 0.5, 0, "USED")).value, 100, "legacy USED is valued as OEM")
local battery = item("battery", 0)
battery.configurations = {design = 2, design2 = 2}
battery[PACK] = {targetId = "battery", grades = {{}, {}, {}}, isPallet = false, remainingCount = 1,
    handToolFilename = "batteryHand.xml", state = {health = 0.5, soc = 0.1}}
equal(S.getResaleInfo(battery).value, 10, "battery condition uses the same curve")
equal(ADS_ConsumablePack.getSellPrice(battery, function() return 999 end), 10, "loose part vanilla value agrees")
battery[PACK].state.soc = 1
equal(S.getResaleInfo(battery).value, 10, "battery charge does not change residual value")
battery[PACK].isPallet, battery[PACK].remainingCount, battery[PACK].state.health = true, 3, 1
equal(S.getResaleInfo(battery).value, 240, "only remaining pallet parts are valued")

local oil, coolant = fluid("oil", "oil", 100), fluid("coolant", "coolant", 50)
local foreign, elsewhere = box("foreign", 1, 0, "OEM", 2), box("elsewhere", 1, 100)
local reserved, preview, held = box("reserved", 1), box("preview", 1), box("held", 1)
reserved[BOX].reservation = {vehicleId = "tractor", workOrderId = 1}
preview[BOX].state.isPreview, held.parked = true, true
O.pallets = {[fresh] = true, [worn] = true, [oil] = true, [coolant] = true, [foreign] = true,
    [elsewhere] = true, [reserved] = true, [preview] = true, [held] = true}
local quote = F.getDeliveryQuote(fresh)
equal(#quote.parts, 2, "only eligible own parts at this dealer are included")
equal(#quote.pallets, 2, "both fluid streams share the same quote")
equal(quote.income, 910, "parts and oil income")
equal(quote.expense, -15, "coolant disposal remains charged")
equal(quote.total, 895, "combined dealer total")
equal(F.getDeliveryQuote(oil).total, quote.total, "opening at a fluid pallet shows the same sale")
equal(F.getPartAction(fresh), F.ACTION_DELIVER, "part in dealer zone offers sale")
local dialog
ADS_WorkOrderConfirmationDialog = {show = function(options) dialog = options end}
F.showActionDialog(fresh)
equal(#dialog.procedures, 4, "one confirmation window shows parts and fluid rows")
for _, row in ipairs(dialog.procedures) do
    if row.name:find("fresh", 1, true) or row.name:find("worn", 1, true) then
        equal(row.icon, "images/icons/service/components/radiator.dds", "sale uses the real component icon")
        equal(row.duration, "", "sale does not disclose the part resource")
    end
end
O.pallets[battery] = true
F.showActionDialog(battery)
local batteryRow
for _, row in ipairs(dialog.procedures) do
    if row.name:find("battery", 1, true) then batteryRow = row end
end
equal(batteryRow.icon, "images/icons/service/consumables/battery.dds", "sale uses the actual graded part icon")
equal(batteryRow.duration, "", "graded part condition is hidden as well")
O.pallets[battery] = nil
F.showActionDialog(fresh)
equal(#balanceChanges, 0, "showing the dialog changes no balance")
paymentAllowed = false
equal(F.deliverServer(fresh, nil, quoteSignature(fresh)), false, "failed balance settlement keeps items")
equal(fresh.isDeleted, nil, "no deletion on payment failure")
paymentAllowed = true
local stale = quoteSignature(fresh)
O.pallets[box("arrivedLater", 1)] = true
equal(F.deliverServer(fresh, nil, stale), false, "changed contents require a new confirmation")
for object in pairs(O.pallets) do if object.uniqueId == "arrivedLater" then O.pallets[object] = nil end end
local connection = {getIsServer = function() return false end}
g_currentMission.connectionsToPlayer[connection] = {farmId = 2, getPosition = g_localPlayer.getPosition}
equal(F.deliverServer(fresh, connection, quoteSignature(fresh)), false, "another farm cannot sell the part")
equal(F.deliverServer(oil, connection, quoteSignature(oil)), false, "a fluid anchor cannot bypass the farm check")
g_currentMission.connectionsToPlayer[connection] = g_localPlayer
position.x = 30
equal(F.deliverServer(fresh, connection, quoteSignature(fresh)), false, "remote client cannot sell from far away")
position.x = 1
fresh.access = false
equal(F.deliverServer(fresh, nil, quoteSignature(fresh)), false, "host access restrictions apply")
fresh.access = true
dialog.callback()
equal(#balanceChanges, 1, "one settlement for the confirmed sale")
equal(balanceChanges[1].amount, 895, "server recomputes the same total")
equal(fresh.isDeleted, true, "sold part removed")
equal(worn.isDeleted, true, "sold used part removed")
equal(oil.isDeleted, true, "sold oil removed")
equal(coolant.isDeleted, true, "disposed coolant removed")
equal(foreign.isDeleted, nil, "another farm's property retained")
equal(elsewhere.isDeleted, nil, "another dealer's property retained")
equal(reserved.isDeleted, nil, "reserved part retained")
equal(F.deliverServer(fresh, nil, stale), false, "repeated request cannot pay twice")
equal(#balanceChanges, 1, "duplicate sale changes no balance")

local outside, otherOutside = box("outside", 0.5, 50), box("otherOutside", 1, 51)
position.x = 51
O.pallets = {[outside] = true, [otherOutside] = true}
local confirmation
YesNoDialog = {show = function(callback, target) confirmation = function(yes) callback(yes) end end}
F.showActionDialog(outside)
equal(outside.isDeleted, nil, "free disposal needs confirmation")
confirmation(false)
equal(outside.isDeleted, nil, "cancel keeps the part")
confirmation(true)
equal(outside.isDeleted, true, "confirmed disposal destroys the selected part")
equal(otherOutside.isDeleted, nil, "free disposal affects only one part")
equal(#balanceChanges, 1, "free disposal changes no balance")
equal(F.disposePartServer(otherOutside, connection), true, "owner client can dispose nearby part")
local moved = box("moved", 1, 50)
F.showActionDialog(moved)
moved.rootNode.x = 0
confirmation(true)
equal(moved.isDeleted, nil, "moving into dealer zone invalidates local disposal")
local ownZone = box("ownZone", 1, 200)
equal(F.getPartAction(ownZone), F.ACTION_DISPOSE, "own workshop is not a dealer buyer")

-- R action reuses the existing 250 ms pairing cycle, without another timer.
local promptPart = box("prompt", 1, 50)
O.pallets, O.dispensers = {[promptPart] = true}, {}
local candidate, _, mode = O.findCandidate()
equal(candidate, promptPart, "R scan finds a part")
equal(mode, O.MODE_PART, "part uses the dealer/disposal action")
O:update(250)
equal(O.activatable:getIsActivatable(), true, "R action is active near the part")
equal(O.activatable.activateText, "ads_parts_dispose_action", "R offers free disposal outside dealer")
position.x, promptPart.rootNode.x, O.scanTimer = 1, 0, 0
O:update(250)
equal(O.activatable:getIsActivatable(), true, "R action remains active at dealer")
equal(O.activatable.activateText, "ads_used_fluids_deliver_action", "R offers joint dealer handover")
equal(O.hasPartAction(g_localPlayer, promptPart), true, "input can prioritize the cached R action")
g_localPlayer.getAreHandsHoldingObject = function() return true end
equal(O.activatable:getIsActivatable(), false, "picked-up objects keep R for firm grip")
equal(O.findCandidate(), nil, "held objects do not offer a competing disposal action")
g_localPlayer.getAreHandsHoldingObject = function() return false end
g_localPlayer.getIsHoldingHandTool = function() return true end
equal(O.hasPartAction(g_localPlayer, promptPart), false, "hand tools keep their own input action")
g_localPlayer.getIsHoldingHandTool = function() return false end

-- The delivery flag and confirmed quote signature round-trip together.
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_OilDispenserEvent.lua")
local stream, cursor = {}, 0
local function write(kind, value) stream[#stream + 1] = {kind, value} end
local function read(kind)
    cursor = cursor + 1
    equal(stream[cursor][1], kind, "event read/write type symmetry")
    return stream[cursor][2]
end
streamWriteUIntN = function(_, value) write("uint", value) end
streamReadUIntN = function() return read("uint") end
streamWriteBool = function(_, value) write("bool", value) end
streamReadBool = function() return read("bool") end
streamWriteString = function(_, value) write("string", value) end
streamReadString = function() return read("string") end
NetworkUtil.writeNodeObject = function(_, value) write("object", value) end
NetworkUtil.readNodeObject = function() return read("object") end
local event = ADS_OilDispenserEvent.new(ADS_OilDispenserEvent.ACTION.USED_FLUIDS)
event.pallet, event.isDelivery, event.quoteSignature = promptPart, true, "confirmed quote"
event:writeStream(1)
local received = ADS_OilDispenserEvent.emptyNew()
received:readStream(1, {getIsServer = function() return true end})
equal(received.pallet, promptPart, "event carries the selected part")
equal(received.quoteSignature, "confirmed quote", "event carries the confirmed contents")
equal(cursor, #stream, "event consumes every written field")

-- The existing event's false flag means local disposal for parts, not a
-- collector call. The server still checks the current dealer zone.
local clientPart = box("clientDisposal", 1, 50)
position.x = 51
event.pallet, event.isDelivery = clientPart, false
event:run(connection)
equal(clientPart.isDeleted, true, "client part disposal routes through the server event")
local dealerPart = box("dealerDisposal", 1, 0)
event.pallet, position.x = dealerPart, 1
event:run(connection)
equal(dealerPart.isDeleted, nil, "forged disposal at a dealer is rejected")
equal(#balanceChanges, 1, "disposal requests never change the balance")

-- Excluding a row changes only the deal, never the physical object. The
-- selected list remains explicit if other items arrive before confirmation.
local keep = box("keepAnchor", 1)
local sell = box("sell", 0.5)
local keepCoolant = fluid("keepCoolant", "coolant", 50)
local sellOil = fluid("sellOil", "oil", 13)
local moreOil = fluid("moreOil", "oil", 7)
O.pallets = {[keep] = true, [sell] = true, [keepCoolant] = true, [sellOil] = true, [moreOil] = true}
F.showActionDialog(keep)
local function removeObject(data, rows, object)
    for index, row in ipairs(rows) do
        for _, entry in ipairs(row.items or {}) do
            if entry == object then return data.removeProcedure(index) end
        end
    end
    error("Object not found in handover rows")
end
local changed = removeObject(dialog, dialog.procedures, keep)
equal(changed.summary.total, "+87", "excluding the anchor reprices the deal")
equal(keep.isDeleted, nil, "excluding a part does not destroy it")
changed = removeObject(dialog, changed.procedures, keepCoolant)
equal(changed.summary.total, "+102", "excluding coolant removes its disposal charge")
equal(changed.summary.finish, "0", "excluded expense disappears")
local later = box("later", 1)
O.pallets[later] = true
dialog.callback()
equal(sell.isDeleted, true, "selected part is sold")
equal(sellOil.isDeleted, true, "selected fluid stream is handed over")
equal(moreOil.isDeleted, true, "all pallets represented by the selected stream are handed over")
equal(keep.isDeleted, nil, "excluded anchor remains in the world")
equal(keepCoolant.isDeleted, nil, "excluded coolant remains in the world")
equal(later.isDeleted, nil, "a later arrival is not silently added to the sale")
equal(balanceChanges[#balanceChanges].amount, 102, "only the selected total is credited")
equal(F.getDeliveryQuote(keep, {keep, keep}), nil, "duplicate selected objects are rejected")
equal(F.getDeliveryQuote(keep, {foreign}), nil, "foreign selection is rejected")
equal(F.getDeliveryQuote(keep, {elsewhere}), nil, "another dealer's selection is rejected")
equal(F.getDeliveryQuote(keep, {reserved}), nil, "reserved selection is rejected")
local empty = F.getDeliveryQuote(keep, {})
equal(empty.total, 0, "an empty selection can display zero totals")
equal(F.deliverServer(keep, nil, F.getQuoteSignature(empty), {}), false, "an empty sale cannot be confirmed")

-- Optional item selection has a strictly symmetrical network layout.
stream, cursor = {}, 0
event.pallet, event.isDelivery, event.selection = keep, true, {keepCoolant}
event:writeStream(1)
received = ADS_OilDispenserEvent.emptyNew()
received:readStream(1, {getIsServer = function() return true end})
equal(#received.selection, 1, "network carries only selected items")
equal(received.selection[1], keepCoolant, "selected object is preserved")
equal(cursor, #stream, "selection reader consumes every field")

-- The real confirmation dialog binds the red button to the current recycled
-- row, updates totals/layout, disables empty confirmation and resets for work.
MessageDialog = {}
dofile("gui/dialogs/workshop/ADS_WorkOrderConfirmationDialog.lua")
GuiUtils = {getNormalizedScreenValues = function(value)
    local x, y = value:match("([%d.]+)px ([%d.]+)px")
    return {tonumber(x) / 1920, tonumber(y) / 1080}
end}
local function element()
    return {setText = function(self, value) self.text = value end,
        setVisible = function(self, value) self.visible = value end,
        setDisabled = function(self, value) self.disabled = value end,
        setIsChecked = function() end, setImageFilename = function(self, value) self.image = value end,
        setPosition = function(self, x, y) self.position = {x, y} end,
        setSize = function(self, x, y) self.size = {x, y} end}
end
local actual = setmetatable({layoutStartPage = function(self) self.layoutRows = #self.startProcedureData end,
    getVisibleToggleRows = function() return {} end,
    startProcedureList = {setDataSource = function() end, setDelegate = function() end, reloadData = function() end},
    close = function(self) self.closed = true end}, {__index = ADS_WorkOrderConfirmationDialog})
for _, name in ipairs({"startDialog", "cancelDialog", "confirmButton", "startTitleElement", "startQuestionText",
    "startSectionTitle", "resetServiceIntervalOption", "resetServiceIntervalRow", "startTotalLabel", "startDurationLabel",
    "startFinishLabel", "startTotalIcon", "startDurationIcon", "startFinishIcon", "startHeaderIcon", "startTotalValue",
    "startDurationValue", "startFinishValue", "startWaitValue"}) do actual[name] = element() end
for index = 1, 3 do actual["orderOptionRow" .. index] = element() end
ADS_WorkOrderConfirmationDialog.INSTANCE = actual
g_gui = {showDialog = function() end}
O.pallets = {[keep] = true, [keepCoolant] = true}
F.showActionDialog(keep)
local attributes = {}
for _, name in ipairs({"procedureIcon", "procedureName", "procedureDuration", "procedurePrice",
    "removeProcedure", "removeProcedureIcon"}) do attributes[name] = element() end
local cell = {getAttribute = function(_, name) return attributes[name] end}
actual:populateCellForItemInSection(actual.startProcedureList, 1, 1, cell)
equal(attributes.removeProcedure.visible, true, "handover rows show a remove button")
equal(attributes.removeProcedureIcon.image, "images/icons/workshop/workshop_cart.dds", "button uses the existing trash icon")
equal(attributes.procedurePrice.position[1], 402 / 1920, "price leaves space for the red button")
actual:onClickRemoveProcedure(attributes.removeProcedure)
equal(#actual.startProcedureData, 1, "click removes exactly one row")
equal(actual.layoutRows, 1, "dialog layout follows selection size")
equal(actual.startTotalValue.text, actual.startProcedureData[1].price, "totals match the remaining row")
actual:populateCellForItemInSection(actual.startProcedureList, 1, 1, cell)
actual:onClickRemoveProcedure(attributes.removeProcedure)
equal(actual.confirmButton.disabled, true, "last exclusion disables confirmation")
equal(actual.startTotalValue.text, "0", "empty selection displays zero")
actual:onClickConfirm()
equal(actual.closed, nil, "keyboard confirmation cannot submit an empty selection")
equal(keep.isDeleted, nil, "GUI exclusions preserve the part")
equal(keepCoolant.isDeleted, nil, "GUI exclusions preserve the coolant")
ADS_WorkOrderConfirmationDialog.show({procedures = {{name = "Work", duration = "1 h", price = "100"}}})
actual:populateCellForItemInSection(actual.startProcedureList, 1, 1, cell)
equal(attributes.removeProcedure.visible, false, "ordinary confirmations hide removal")
equal(attributes.removeProcedure.adsProcedureIndex, nil, "recycled row drops its previous sale index")
equal(attributes.procedurePrice.position[1], 450 / 1920, "ordinary work restores full column layout")
equal(actual.confirmButton.disabled, false, "next confirmation resets the empty-sale button state")
equal(actual.startSectionTitle.text, "ads_ws_confirm_selected_work", "next confirmation resets its section title")
print("ADS_PartsResale: " .. checks .. " price, dealer, disposal, input and network checks passed")
