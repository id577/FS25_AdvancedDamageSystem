-- Residual prices, shared dealer/outside handover, G actions, discounted pickup and
-- server validation. Run: node tmp/lua-check/run-lua.js tests/ADS_PartsResaleTest.lua
dofile("scripts/ADS_Units.lua")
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
    isWasteCanister = function() return false end,
    GRADE_BY_DESIGN_CONFIG = {"S", "M", "L"}, QUALITY_BY_FILL_UNIT_CONFIG = {"LIZARD", "ORIGINAL", "PREMIUM"},
    getGradedPartPrice = function(_, _, quality) return quality == "PREMIUM" and 160 or 100 end}
ADS_Components = {
    getConfiguredVehiclePrice = function() return 100000 end,
    getComponentIconPath = function(id) return "images/icons/service/components/" .. id .. ".dds" end
}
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
    canUseServiceTools = function(_, player) return player ~= nil end,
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
    connectionsToPlayer = {}, activatableObjectsSystem = {addActivatable = function() end, removeActivatable = function() end},
    showBlinkingWarning = function() end}
g_server = {}
FillType = {UNKNOWN = 0}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name) return name == "ADS_USED_OIL" and 1 or 2 end}
g_i18n = {getText = function(_, key)
    if key == "ads_used_fluids_pickup_question" then return "Collection prices are %.0f%% less favorable." end
    if key == "ads_used_fluids_pallet_count" then return "(%d pallets)" end
    return key
end, formatMoney = function(_, amount) return tostring(amount) end}
dofile("scripts/core/ADS_PartsShop.lua")
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
function fileExists(path)
    local file = io.open(path, "rb")
    if file ~= nil then file:close() end
    return file ~= nil
end
dofile("scripts/core/ADS_Inventory.lua")
local S, B, F, O = ADS_PartsShop, ADS_SparePartsBox, ADS_UsedFluids, ADS_OilBarrels
local BOX, PACK, PALLET = "spec_ADS_TEST.adsSparePartsBox", "spec_ADS_TEST.adsConsumablePack", "spec_ADS_TEST.adsBarrelPallet"
local function item(id, x, farmId)
    return {uniqueId = id, isServer = true, rootNode = {x = x, y = 0, z = 0}, configFileName = "objects/test/item.xml",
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
-- Exercise the actual disposal dialog with lightweight engine elements.
Class = function(class) return {__index = class} end
MessageDialog = {}
dofile("gui/dialogs/ADS_DisposalDialog.lua")
GuiUtils = {getNormalizedScreenValues = function(value)
    local x, y = value:match("([%d.]+)px ([%d.]+)px")
    return {tonumber(x) / 1920, tonumber(y) / 1080}
end}
local function element()
    return {size = {0.5, 0.5}, position = {0, 0},
        setText = function(self, value) self.text = value end,
        setVisible = function(self, value) self.visible = value end,
        setDisabled = function(self, value) self.disabled = value end,
        setImageFilename = function(self, value) self.image = value end,
        setPosition = function(self, x, y) self.position = {x, y} end,
        setSize = function(self, x, y) self.size = {x, y} end,
        setDataSource = function(self, value) self.dataSource = value end,
        setDelegate = function() end, reloadData = function(self) self.reloads = (self.reloads or 0) + 1 end}
end
local dialog = setmetatable({close = function(self) self.closed = true end}, {__index = ADS_DisposalDialog})
for _, name in ipairs({"titleText", "contextText", "catalogList", "confirmButton",
    "totalText", "incomeText", "expenseText", "lossText", "addFluidsButton", "addPartsButton", "addAllButton",
    "totalRow", "incomeRow", "expenseRow", "lossRow", "warningSurface", "summarySurface", "bulkSection", "catalogSection", "catalogSurface",
    "catalogTitle", "catalogSliderBox", "dialogElement"}) do dialog[name] = element() end
ADS_DisposalDialog.INSTANCE = dialog
local dialogOpenCount, infoCount = 0, 0
g_gui = {showDialog = function(_, name)
    equal(name, "ADS_DisposalDialog", "both locations use the disposal catalog")
    dialogOpenCount = dialogOpenCount + 1
end}
InfoDialog = {show = function() infoCount = infoCount + 1 end}
F.showActionDialog(fresh)
equal(dialog.warningSurface.visible, false, "dealer delivery hides the collection warning")
equal(dialog.lossRow.visible, false, "dealer delivery hides the collection loss")
equal(#dialog.catalog, 4, "one catalog shows all nearby parts and fluid pallets")
equal(#dialog.orderLines, 1, "only the opening part starts in the cart")
equal(dialog.orderLines[1].object, fresh, "opening item is selected")
for _, row in ipairs(dialog.catalog) do
    if row.name:find("fresh", 1, true) or row.name:find("worn", 1, true) then
        equal(row.icon, "images/icons/service/components/radiator.dds", "sale uses the real component icon")
        equal(row.detail, "", "sale does not disclose the part resource")
    end
end
O.pallets[battery] = true
F.showActionDialog(battery)
local batteryRow
for _, row in ipairs(dialog.catalog) do
    if row.name:find("battery", 1, true) then batteryRow = row end
end
equal(batteryRow.icon, "images/icons/service/consumables/battery.dds", "sale uses the actual graded part icon")
equal(batteryRow.detail, "", "graded part condition is hidden as well")
O.pallets[battery] = nil
F.showActionDialog(fresh)
dialog:onClickAddAll()
equal(#balanceChanges, 0, "showing the dialog changes no balance")
paymentAllowed = false
equal(F.deliverServer(fresh, nil, quoteSignature(fresh)), false, "failed balance settlement keeps items")
equal(fresh.isDeleted, nil, "no deletion on payment failure")
paymentAllowed = true
local stale = quoteSignature(fresh)
O.pallets[box("arrivedLater", 1)] = true
equal(F.deliverServer(fresh, nil, stale), false, "changed contents require a new confirmation")
for object in pairs(O.pallets) do if object.uniqueId == "arrivedLater" then O.pallets[object] = nil end end
local connection = {getIsServer = function() return false end, sendEvent = function() end}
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
dialog:onClickConfirm()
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
F.showActionDialog(outside)
equal(outside.isDeleted, nil, "discounted pickup needs confirmation")
equal(#dialog.catalog, 2, "outside collection lists nearby parts")
equal(#dialog.orderLines, 1, "only the opening outside part is selected")
equal(dialog.quote.summary.total, "+50", "pickup pays half the condition-based dealer value")
equal(dialog.quote.summary.loss, "-50", "pickup displays forgone dealer income")
equal(dialog.contextText.text, "Collection prices are 50% less favorable.", "dialog explains pickup pricing")
equal(dialog.warningSurface.visible, true, "pickup shows the bottom warning")
equal(dialog.lossRow.visible, true, "pickup shows the informational loss row")
dialog:onClickRemove({adsObject = otherOutside})
equal(otherOutside.isDeleted, nil, "excluding a part keeps it in the world")
dialog:onClickConfirm()
equal(outside.isDeleted, true, "confirmed pickup removes the sold part")
equal(otherOutside.isDeleted, nil, "excluded nearby part remains")
equal(#balanceChanges, 2, "parts-only pickup credits the farm once")
equal(balanceChanges[2].amount, 50, "server credits the discounted value without charging the loss again")
equal(F.disposePartServer(otherOutside, connection), false, "legacy destruction cannot bypass the buy-back quote")
local moved = box("moved", 1, 50)
O.pallets = {[moved] = true}
F.showActionDialog(moved)
moved.rootNode.x = 0
dialog:onClickConfirm()
equal(moved.isDeleted, nil, "moving into dealer zone invalidates the pickup price")
local ownZone = box("ownZone", 1, 200)
equal(F.getPartAction(ownZone), F.ACTION_PICKUP, "own workshop still requires dealer collection")

-- G action reuses the existing 250 ms pairing cycle, leaving R for interaction.
local promptPart = box("prompt", 1, 50)
local lookTarget = promptPart
PlayerInputComponent = {}
g_localPlayer.targeter = {getClosestTargetedNodeFromType = function(_, targetType)
    assert(targetType == PlayerInputComponent, "handover uses weight-independent vehicle/object targeting")
    return lookTarget ~= nil and lookTarget.rootNode or nil
end}
g_currentMission.getNodeObject = function(_, node)
    return lookTarget ~= nil and node == lookTarget.rootNode and lookTarget or nil
end
O.pallets, O.dispensers = {[promptPart] = true}, {}
local candidate, _, mode = O.findCandidate()
equal(candidate, promptPart, "handover scan finds a part")
equal(mode, O.MODE_PART, "part uses the dealer/disposal action")
O:update(250)
equal(O.activatable:getIsActivatable(), false, "part sale never reserves the vanilla R action")
equal(O.activatableAdded == true, false, "sale is absent from the vanilla activatable list")
equal(O.getHandoverActionText(g_localPlayer), "ads_used_fluids_pickup_action", "G offers dealer collection outside dealer")
local beforeR = dialogOpenCount
O.activatable:run()
equal(dialogOpenCount, beforeR, "R cannot open a sale even with a cached part target")
O.requestHandover(g_localPlayer)
equal(dialogOpenCount, beforeR + 1, "G opens the handover dialog")
local beforeLookAway = dialogOpenCount
lookTarget = nil
equal(O.activatable:getIsActivatable(), false, "looking away immediately hides part disposal")
equal(O.getHandoverActionText(g_localPlayer), nil, "looking away hides G immediately")
O.requestHandover(g_localPlayer)
equal(dialogOpenCount, beforeLookAway, "stale part activation does not open a dialog")
equal(O.findCandidate(), nil, "standing beside a part without looking does not offer disposal")
lookTarget = item("unrelated", 50)
equal(O.findCandidate(), nil, "looking at another object does not target nearby parts")
lookTarget = promptPart
local closerPart = box("closerPrompt", 1, 50.5)
O.pallets[closerPart] = true
equal(O.findCandidate(), promptPart, "the looked-at part wins over a closer part")
lookTarget = closerPart
equal(O.activatable:getIsActivatable(), false, "switching the looked-at part invalidates the cached action")
equal(O.findCandidate(), closerPart, "scan selects the newly looked-at part")
O.pallets[closerPart], lookTarget = nil, promptPart
position.x, promptPart.rootNode.x, O.scanTimer = 1, 0, 0
O:update(250)
equal(O.activatable:getIsActivatable(), false, "R remains free at dealer")
equal(O.getHandoverActionText(g_localPlayer), "ads_used_fluids_deliver_action", "G offers joint dealer handover")
g_localPlayer.getAreHandsHoldingObject = function() return true end
equal(O.activatable:getIsActivatable(), false, "picked-up objects keep R for firm grip")
equal(O.getHandoverActionText(g_localPlayer), nil, "picked-up objects hide the sale action")
equal(O.findCandidate(), nil, "held objects do not offer a competing disposal action")
g_localPlayer.getAreHandsHoldingObject = function() return false end
g_localPlayer.getIsHoldingHandTool = function() return true end
equal(O.getHandoverActionText(g_localPlayer), nil, "hand tools hide the sale action")
g_localPlayer.getIsHoldingHandTool = function() return false end

-- Heavy waste pallets use the same look gate, including immediate dismissal
-- and stale-key rejection; the shared disposal list still opens at one item.
local promptOil, promptCoolant = fluid("promptOil", "oil", 20, 2), fluid("promptCoolant", "coolant", 10, 1.5)
O.pallets, lookTarget = {[promptOil] = true, [promptCoolant] = true, [promptPart] = true}, promptOil
candidate, _, mode = O.findCandidate()
equal(candidate, promptOil, "looked-at waste pallet wins over closer parts and waste")
equal(mode, O.MODE_USED_FLUIDS, "looked-at waste pallet uses the normal handover action")
O.scanTimer = 0
O:update(250)
equal(O.activatable:getIsActivatable(), false, "waste handover never reserves R")
equal(O.getHandoverActionText(g_localPlayer), "ads_used_fluids_deliver_action", "G handles waste too")
beforeLookAway, lookTarget = dialogOpenCount, nil
equal(O.activatable:getIsActivatable(), false, "looking away immediately hides waste handover")
O.requestHandover(g_localPlayer)
equal(dialogOpenCount, beforeLookAway, "stale waste activation does not open a dialog")
equal(O.findCandidate(), nil, "nearby waste does not offer handover without a look target")
local savedTargeter = g_localPlayer.targeter
g_localPlayer.targeter = nil
equal(O.findCandidate(), nil, "missing look targeting never falls back to proximity")
g_localPlayer.targeter, lookTarget = savedTargeter, promptOil
promptOil.rootNode.x = 10
equal(O.findCandidate(), nil, "looking at waste beyond interaction range does not enable handover")
promptOil.rootNode.x = 2

-- R still transfers drums; G must never perform that interaction.
local transferCall
local originalTransfer = O.transferBarrelServer
O.transferBarrelServer = function(pallet, trolley, isUnload)
    transferCall = {pallet = pallet, trolley = trolley, isUnload = isUnload}
end
local promptTrolley = item("promptTrolley", 0)
for _, transferMode in ipairs({O.MODE_LOAD, O.MODE_UNLOAD}) do
    O.setCandidate(promptOil, promptTrolley, transferMode)
    equal(O.activatableAdded, true, "drum transfer remains in the R activatable list")
    equal(O.activatable:getIsActivatable(), true, "drum transfer remains available on R")
    equal(O.getHandoverActionText(g_localPlayer), nil, "G is inactive for a drum transfer")
    transferCall = nil
    O.requestHandover(g_localPlayer)
    equal(transferCall, nil, "G cannot transfer a drum")
    O.activatable:run()
    equal(transferCall.pallet, promptOil, "R transfers the selected pallet")
    equal(transferCall.trolley, promptTrolley, "R transfers with the selected trolley")
    equal(transferCall.isUnload, transferMode == O.MODE_UNLOAD, "R preserves the transfer direction")
end
O.transferBarrelServer = originalTransfer
O.setCandidate(nil, nil, nil)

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

-- Legacy unsigned part destruction must not bypass the confirmed pickup.
local clientPart = box("clientDisposal", 1, 50)
position.x = 51
event.pallet, event.isDelivery = clientPart, false
event.quoteSignature, event.selection = "", nil
event:run(connection)
equal(clientPart.isDeleted, nil, "unsigned client part disposal is rejected")
local dealerPart = box("dealerDisposal", 1, 0)
event.pallet, position.x = dealerPart, 1
event:run(connection)
equal(dealerPart.isDeleted, nil, "forged disposal at a dealer is rejected")
equal(#balanceChanges, 2, "unsigned disposal requests never change the balance")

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
    data:onClickRemove({adsObject = object})
    return {orderLines = data.orderLines, summary = data.quote.summary}
end
dialog:onClickAddAll()
local changed = removeObject(dialog, dialog.orderLines, keep)
equal(changed.summary.total, "+87", "excluding the anchor reprices the deal")
equal(keep.isDeleted, nil, "excluding a part does not destroy it")
changed = removeObject(dialog, changed.orderLines, keepCoolant)
equal(changed.summary.total, "+102", "excluding coolant removes its disposal charge")
equal(changed.summary.expense, "0", "excluded expense disappears")
do
    local selection = {moreOil, sell, sellOil}
    local readLevel = keepCoolant.getFillUnitFillLevel
    keepCoolant.getFillUnitFillLevel = function() error("unselected fluid was read") end
    local confirmed = F.getQuoteSignature(F.getDeliveryQuote(keep, selection))
    local before = #balanceChanges
    for _, pending in ipairs({keep, sell, sellOil}) do
        pending.markedForDeletion = true
        equal(F.deliverServer(keep, nil, confirmed, selection), false, "an unavailable anchor or item cancels settlement")
        pending.markedForDeletion = nil
    end
    equal(#balanceChanges, before, "no partial payout for a stale selection")
    keepCoolant.getFillUnitFillLevel = readLevel
end
local later = box("later", 1)
O.pallets[later] = true
dialog:onClickConfirm()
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

-- Outside a dealer, the same selection combines discounted part buy-back and
-- nearby waste collection. The loss compares exactly the same selected items.
local localPart, localKeep = box("localPart", 0.5, 50), box("localKeep", 1, 51)
local localOil, localMoreOil = fluid("localOil", "oil", 100, 50), fluid("localMoreOil", "oil", 50, 52)
local localCoolant = fluid("localCoolant", "coolant", 20, 51)
local distant, localForeign = box("distant", 1, 63), box("localForeign", 1, 50, "OEM", 2)
local dealerNeighbor, localReserved = box("dealerNeighbor", 1, 10), box("localReserved", 1, 50)
local localHeld, localPreview = box("localHeld", 1, 50), box("localPreview", 1, 50)
localReserved[BOX].reservation = {vehicleId = "tractor", workOrderId = 1}
localHeld.parked, localPreview[BOX].state.isPreview = true, true
local emptyDrums = fluid("emptyDrums", "oil", 0, 50)
O.pallets = {[localPart] = true, [localKeep] = true, [localOil] = true, [localMoreOil] = true,
    [localCoolant] = true, [distant] = true, [localForeign] = true, [dealerNeighbor] = true,
    [localReserved] = true, [localHeld] = true, [localPreview] = true, [emptyDrums] = true}
position.x = 51
quote = F.getPickupQuote(localPart)
equal(#quote.parts, 2, "outside collection excludes foreign, distant, held, preview and reserved parts")
equal(#quote.pallets, 3, "outside collection combines both streams and excludes empty drums")
equal(quote.fee, nil, "collection has no call-out fee")
equal(quote.total, 449, "all pickup prices are 50 percent less favorable")
equal(quote.dealerTotal, 909, "dealer comparison uses the same parts and fluid volumes")
equal(quote.pickupLoss, 460, "loss combines forgone income and extra disposal expense")
equal(F.getPickupQuote(localOil).total, quote.total, "part and fluid anchors show the same nearby selection")
for _, invalid in ipairs({distant, localForeign, localReserved, localHeld, localPreview, emptyDrums}) do
    equal(F.getPickupQuote(localPart, {invalid}), nil, "outside selection rejects ineligible objects")
end
dealerNeighbor.rootNode.x = 39
g_currentMission.placeableSystem.placeables[#g_currentMission.placeableSystem.placeables + 1] = site(30, "dealer")
equal(F.getPickupQuote(localPart, {dealerNeighbor}), nil, "nearby items in a dealer zone cannot join local disposal")
table.remove(g_currentMission.placeableSystem.placeables)
dealerNeighbor.rootNode.x = 10
equal(F.getPickupQuote(localPart, {localPart, localPart}), nil, "outside selection rejects duplicates")
local emptyAnchorQuote = F.getPickupQuote(emptyDrums, {localPart})
equal(F.pickupServer(emptyDrums, nil, F.getQuoteSignature(emptyAnchorQuote), {localPart}), false,
    "an empty drum cannot authorize nearby collection")
equal(F.pickupServer(localPart, nil, nil), false, "batch pickup requires a confirmed quote")
local emptyPickup = F.getPickupQuote(localPart, {})
equal(emptyPickup.pickupLoss, 0, "empty pickup has no loss")
equal(F.pickupServer(localPart, nil, F.getQuoteSignature(emptyPickup), {}), false, "empty pickup cannot settle")
local batchSignature = F.getQuoteSignature(quote)
localOil.liters = 110
equal(F.pickupServer(localPart, nil, batchSignature), false, "changed fluid quantity invalidates outside confirmation")
localOil.liters = 100
position.x = 80
equal(F.pickupServer(localPart, connection, batchSignature), false, "outside collection rejects remote requests")
position.x = 51
g_currentMission.connectionsToPlayer[connection] = {farmId = 2, getPosition = g_localPlayer.getPosition}
equal(F.pickupServer(localPart, connection, batchSignature), false, "outside collection rejects another farm")
g_currentMission.connectionsToPlayer[connection] = g_localPlayer
paymentAllowed = false
equal(F.pickupServer(localPart, nil, batchSignature), false, "failed collection payment keeps all selected items")
equal(localOil.isDeleted, nil, "failed collection leaves drums")
equal(localPart.isDeleted, nil, "failed collection leaves parts")
paymentAllowed = true
F.showActionDialog(localPart)
equal(#dialog.catalog, 5, "outside catalog shows each physical fluid pallet and part")
equal(#dialog.orderLines, 1, "outside cart starts with only the anchor")
equal(dialog.quote.pickupLoss, 50, "part anchor shows its forgone income")
dialog:onClickAddAll()
equal(dialog.quote.pickupLoss, 460, "adding drums includes their price difference in the loss")
equal(dialog.quote.summary.expense, "-9", "disposal expense contains only the actual coolant charge")
changed = removeObject(dialog, dialog.orderLines, localPart)
changed = removeObject(dialog, changed.orderLines, localCoolant)
equal(changed.summary.total, "+408", "excluding coolant leaves part and oil income without an extra fee")
equal(changed.summary.loss, "-407", "loss follows the remaining selected items")
local localArrival = box("localArrival", 1, 51)
O.pallets[localArrival] = true
dialog:onClickConfirm()
equal(localKeep.isDeleted, true, "confirmed nearby part is bought")
equal(localOil.isDeleted, true, "confirmed oil is collected")
equal(localMoreOil.isDeleted, true, "all drums of the selected stream are collected")
equal(localPart.isDeleted, nil, "excluded outside anchor remains")
equal(localCoolant.isDeleted, nil, "excluded coolant remains")
equal(localArrival.isDeleted, nil, "later arrival is excluded from outside handover")
equal(balanceChanges[#balanceChanges].amount, 408, "one net payment for the confirmed outside collection")

F.showActionDialog(localPart)
dialog:onClickAddAll()
changed = removeObject(dialog, dialog.orderLines, localCoolant)
equal(changed.summary.total, "+450", "removing the last fluid leaves only discounted part income")
equal(changed.summary.loss, "-450", "parts-only collection keeps its informational loss")
equal(#changed.orderLines, 2, "parts-only collection contains both selected parts")
local beforePartsPickup = #balanceChanges
event.pallet, event.isDelivery, event.selection = localPart, false, {localArrival}
event.quoteSignature = F.getQuoteSignature(F.getPickupQuote(localPart, event.selection))
stream, cursor = {}, 0
event:writeStream(1)
received = ADS_OilDispenserEvent.emptyNew()
received:readStream(1, {getIsServer = function() return true end})
equal(received.isDelivery, false, "outside batch keeps the existing event flag")
equal(received.selection[1], localArrival, "outside batch selection round-trips")
equal(cursor, #stream, "outside batch stream is symmetrical")
received:run(connection)
equal(localArrival.isDeleted, true, "part anchor routes discounted collection through server event")
equal(localPart.isDeleted, nil, "server event preserves excluded anchor")
equal(#balanceChanges, beforePartsPickup + 1, "parts-only batch credits once")
equal(balanceChanges[#balanceChanges].amount, 400, "remote pickup credits the authoritative discounted price")
equal(F.pickupServer(localPart, nil, received.quoteSignature, received.selection), false, "repeated outside request is rejected")
localCoolant.liters = 21
event.pallet, event.selection = localCoolant, {localCoolant}
event.quoteSignature = F.getQuoteSignature(F.getPickupQuote(localCoolant, event.selection))
localCoolant.rootNode.x = 70
equal(F.pickupServer(localPart, nil, event.quoteSignature, event.selection), false, "selected object leaving the radius invalidates pickup")
localCoolant.rootNode.x = 51
event:run(connection)
equal(localCoolant.isDeleted, true, "fluid anchor routes batch collection through server event")
equal(balanceChanges[#balanceChanges].amount, -9, "fluid collection event charges only the rounded coolant price")

-- Catalog cells are recycled. Selection, button payloads and colors
-- must reset in both directions, and bulk actions never duplicate objects.
O.pallets = {[keep] = true, [keepCoolant] = true}
F.showActionDialog(keep)
local attributes = {}
for _, name in ipairs({"rowSurface", "itemIcon", "itemName", "itemDetail", "itemPrice", "addButton",
    "removeButton", "removeIcon"}) do attributes[name] = element() end
local cell = {size = {576 / 1920, 40 / 1080}, getAttribute = function(_, name) return attributes[name] end}
local function catalogIndex(object)
    for index, row in ipairs(dialog.catalog) do if row.object == object then return index end end
    error("missing catalog object")
end
dialog:populateCellForItemInSection(dialog.catalogList, 1, catalogIndex(keep), cell)
equal(attributes.addButton.visible, false, "selected catalog item hides Add")
equal(attributes.addButton.adsObject, nil, "hidden Add drops recycled payload")
equal(attributes.removeButton.visible, true, "selected catalog item shows cart button")
equal(attributes.removeButton.adsObject, keep, "cart button addresses physical object")
equal(attributes.removeIcon.image, "images/icons/workshop/workshop_cart.dds", "uses the purchase cart icon")
-- The scrollbar can narrow recycled rows. Keep both action edges aligned
-- and the gap before Add instead of letting the cart spill over the edge.
for _, width in ipairs({576, 560, 576}) do
    cell.size[1] = width / 1920
    dialog:populateCellForItemInSection(dialog.catalogList, 1, catalogIndex(keep), cell)
    local addRight = (attributes.addButton.position[1] + 84 / 1920) * 1920
    local removeRight = (attributes.removeButton.position[1] + 44 / 1920) * 1920
    local priceRight = (attributes.itemPrice.position[1] + 104 / 1920) * 1920
    equal(math.abs(width - addRight - 16) < 0.001, true, "Add keeps purchase-menu right inset")
    equal(math.abs(width - removeRight - 16) < 0.001, true, "cart shares Add's right inset")
    equal(math.abs(attributes.addButton.position[1] * 1920 - priceRight - 16) < 0.001, true,
        "price stays clear of Add when row width changes")
end
local selectedColor = attributes.rowSurface.color[2]
dialog:populateCellForItemInSection(dialog.catalogList, 1, catalogIndex(keepCoolant), cell)
equal(attributes.addButton.visible, true, "unselected catalog item shows Add")
equal(attributes.removeButton.visible, false, "unselected catalog item hides cart")
equal(attributes.removeButton.adsObject, nil, "recycled remove button drops old object")
equal(attributes.rowSurface.color[2] < selectedColor, true, "unselected row restores normal background")
dialog:onClickAdd(attributes.addButton)
equal(#dialog.orderLines, 2, "Add selects the item in the main list")
dialog:onClickAddFluids()
equal(#dialog.orderLines, 2, "bulk adding existing fluids never duplicates them")
dialog:populateCellForItemInSection(dialog.catalogList, 1, catalogIndex(keep), cell)
local removedObject = attributes.removeButton.adsObject
dialog:onClickRemove(attributes.removeButton)
equal(dialog.selected[removedObject], nil, "remove deselects the catalog item")
equal(#dialog.catalog, 2, "removing a cart line keeps the full catalog")
equal(removedObject.isDeleted, nil, "cart removal never deletes the physical object")
dialog:onClickClear()
equal(#dialog.orderLines, 0, "clear empties the cart")
equal(dialog:getNumberOfItemsInSection(dialog.catalogList, 1), 2, "clearing selection keeps the only visible list")
equal(dialog.confirmButton.disabled, true, "empty cart cannot be confirmed")
equal(dialog.quote.summary.total, "0", "empty cart total is zero")
local beforeEmptyConfirm = #balanceChanges
dialog:onClickConfirm()
equal(#balanceChanges, beforeEmptyConfirm, "keyboard confirmation of empty cart does nothing")
dialog:onClickAddFluids()
equal(#dialog.orderLines, 1, "fluid bulk action adds only fluids")
equal(dialog.orderLines[1].object, keepCoolant, "fluid bulk action picks coolant")
dialog:onClickAddParts()
equal(#dialog.orderLines, 2, "parts bulk action preserves selected fluids")
equal(dialog.addAllButton.disabled, true, "fully selected catalog disables add-all")
dialog:onClickAddAll()
equal(#dialog.orderLines, 2, "add-all is idempotent")
local beforeBack = #balanceChanges
dialog:onClickBack()
equal(#balanceChanges, beforeBack, "back closes the cart without settling it")
equal(keep.isDeleted, nil, "back keeps selected parts")
equal(keepCoolant.isDeleted, nil, "back keeps selected fluids")

local guiOil = fluid("guiOil", "oil", 10, 50)
local guiMoreOil = fluid("guiMoreOil", "oil", 5, 51)
O.pallets = {[localPart] = true, [guiOil] = true, [guiMoreOil] = true}
F.showActionDialog(guiOil)
equal(#dialog.catalog, 3, "each drum pallet has its own catalog row")
equal(#dialog.orderLines, 1, "opening a fluid does not select other pallets of its stream")
equal(dialog.orderLines[1].object, guiOil, "fluid anchor alone is preselected")
equal(dialog.quote.pickupLoss, 0, "tiny oil pickup can round to the same whole-money dealer value")
dialog:onClickAddParts()
equal(#dialog.orderLines, 2, "parts bulk action preserves the fluid anchor")
dialog:onClickAddFluids()
equal(#dialog.orderLines, 3, "fluids bulk action adds the other pallet")
equal(dialog.quote.pickupLoss, 51, "bulk fluid selection recalculates the combined loss")
dialog:onClickClear()
equal(dialog.quote.pickupLoss, 0, "clearing the cart resets the loss")
equal(dialog.lossRow.visible, true, "pickup loss row remains visible with a zero value")
dialog:onClickAddParts()
equal(dialog.quote.summary.total, "+50", "parts-only selection shows discounted income")
equal(#dialog.orderLines, 1, "parts-only bulk selection contains no fluids")

-- Prices may change while the window is open. Confirmation first shows the
-- new quote and requires another deliberate click instead of silently paying.
dialog:onClickAdd({adsObject = guiOil})
guiOil.liters = 20
local beforeStaleConfirm = #balanceChanges
local beforeStaleInfo = infoCount
-- Oil pickup has a zero rate, but its quantity is still signed in the quote.
dialog:onClickConfirm()
equal(infoCount, beforeStaleInfo + 1, "changed contents explain why a fresh confirmation is needed")
equal(#balanceChanges, beforeStaleConfirm, "changed contents cannot settle on the first click")
equal(guiOil.isDeleted, nil, "stale confirmation keeps the physical item")
equal(dialog.orderLines[1].name:find("20.0", 1, true) ~= nil, true, "changed quantity is visible in the refreshed cart")
dialog:onClickConfirm()
equal(guiOil.isDeleted, true, "reviewed updated quote can be confirmed")
equal(localPart.isDeleted, true, "confirmed selected part is bought together")
equal(guiMoreOil.isDeleted, nil, "unselected same-stream pallet remains")

-- Lists scroll after their visible-row cap; the dialog remains within the
-- compact width of the service interval window.
local many = {}
for index = 1, 20 do many[box("layout" .. index, 0.5, 50)] = true end
O.pallets = many
local first = next(many)
F.showActionDialog(first)
dialog:onClickAddAll()
equal(#dialog.orderLines, 20, "large cart retains every selected object")
equal(dialog.layoutHeight < 1000, true, "large lists keep dialog below 1000 layout pixels")
equal(dialog.catalogSliderBox.visible, true, "large catalog shows its scrollbar")
equal(dialog:getNumberOfItemsInSection(dialog.catalogList, 1), 20, "catalog exposes all items for scrolling")
equal(dialog.orderList, nil, "selection is not duplicated into another list")
local previousTop = 0
for _, name in ipairs({"warningSurface", "summarySurface", "bulkSection", "catalogSection"}) do
    local section = dialog[name]
    equal(section.position[2] > previousTop, true, "stacked sections do not overlap: " .. name)
    previousTop = section.position[2] + section.size[2]
end
-- Both waste streams must use the vanilla full-level packet, including when
-- existing saved pallets receive a second drain after clients have joined.
for _, name in ipairs({"usedOil", "usedCoolant"}) do
    local file = assert(io.open("objects/oilBarrel/" .. name .. ".xml", "r"))
    local contents = file:read("*a")
    file:close()
    equal(contents:find('synchronizeFullFillLevel="true"', 1, true) ~= nil, true,
        name .. " transmits full fill levels instead of compressed percentages")
end

-- Actual IEEE-754 float32 representations, including money and signature
-- rounding boundaries and halfway values (round to even). The client must
-- produce the server's quote from exactly what the vanilla packet delivers.
for _, values in ipairs({
    {100.1235, 100.12349700927734}, {123.456789, 123.456787109375},
    {199.999999, 200}, {200.00001, 200.00001525878906}, {399.99999, 400},
    {4.9999999, 5}, {5.0000001, 5}, {99.9999999, 100}, {100.0000001, 100},
    {100.00000381469727, 100}, {100.0000114440918, 100.00001525878906}
}) do
    for _, streamName in ipairs({"oil", "coolant"}) do
        for _, x in ipairs({0, 50}) do
            local serverPallet = fluid("networkWaste", streamName, values[1], x)
            local clientPallet = fluid("networkWaste", streamName, values[2], x)
            local getQuote = x == 0 and F.getDeliveryQuote or F.getPickupQuote
            O.pallets = {[serverPallet] = true}
            local serverQuote = getQuote(serverPallet, {serverPallet})
            O.pallets = {[clientPallet] = true}
            local clientQuote = getQuote(clientPallet, {clientPallet})
            equal(clientQuote.total, serverQuote.total, "float32 client/server prices agree")
            equal(F.getQuoteSignature(clientQuote), F.getQuoteSignature(serverQuote),
                "float32 client/server signatures agree")
            equal(clientQuote.lines[1].liters, serverQuote.lines[1].liters, "both sides quote the transmitted litres")
        end
    end
end

-- A remote client's confirmed combined-oil quote settles through the existing
-- event, while another drain after confirmation must still invalidate it.
local mixedOil = fluid("mixedOil", "oil", 123.456789, 50)
O.pallets, position.x = {[mixedOil] = true}, 51
mixedOil.liters = 123.456787109375
event.pallet, event.isDelivery, event.selection = mixedOil, false, {mixedOil}
event.quoteSignature = F.getQuoteSignature(F.getPickupQuote(mixedOil, event.selection))
mixedOil.liters = 123.456789
stream, cursor = {}, 0
event:writeStream(1)
received = ADS_OilDispenserEvent.emptyNew()
received:readStream(1, {getIsServer = function() return true end})
equal(cursor, #stream, "mixed-oil request retains the existing network layout")
received:run(connection)
equal(mixedOil.isDeleted, true, "remote mixed-oil collection succeeds with float32 level")
equal(balanceChanges[#balanceChanges].amount, 6, "remote oil collection pays half the dealer rate without a call-out fee")
local changedOil = fluid("changedOil", "oil", 123.456789, 50)
O.pallets = {[changedOil] = true}
local signature = F.getQuoteSignature(F.getPickupQuote(changedOil, {changedOil}))
changedOil.liters = changedOil.liters + 0.25
equal(F.pickupServer(changedOil, connection, signature, {changedOil}), false, "another drain invalidates confirmed litres")
equal(changedOil.isDeleted, nil, "stale quote retains the oil")

-- Collection applies the same discount to every physical part kind, using
-- its existing condition/tier value rather than purchase cost or charge.
local pickupComponent, pickupFilter = box("pickupComponent", 0.5, 50), box("pickupFilter", 0.5, 50)
pickupFilter[BOX].state.componentId = "oilFilter"
local pickupBroken = box("pickupBroken", 0, 50)
local pickupItems = {pickupComponent, pickupFilter, pickupBroken}
local pickupValues = {50, 5, 0}
for _, entry in ipairs({
    {id = "pickupBattery", kind = "battery", quality = 3, count = 1,
        state = {health = 0.5, soc = 0.1}, value = 8},
    {id = "pickupAirFilter", kind = "airFilter", quality = 2, count = 1,
        state = {clogging = 0.25, permanentClogging = 0.1}, value = 17},
    {id = "pickupBatteryPallet", kind = "battery", quality = 2, count = 3,
        state = {health = 1, soc = 1}, value = 120}
}) do
    local object = item(entry.id, 50)
    object.configurations = {design = 2, design2 = entry.quality}
    object[PACK] = {targetId = entry.kind, grades = {{}, {}, {}}, isPallet = entry.count > 1,
        remainingCount = entry.count, handToolFilename = entry.kind .. "Hand.xml", state = entry.state}
    table.insert(pickupItems, object)
    table.insert(pickupValues, entry.value)
end
O.pallets, position.x = {}, 51
for _, object in ipairs(pickupItems) do O.pallets[object] = true end
for index, object in ipairs(pickupItems) do
    equal(F.getPartAction(object), F.ACTION_PICKUP, "every part kind offers collection")
    equal(F.getPickupQuote(object, {object}).total, pickupValues[index], "pickup value for " .. object.uniqueId)
end
local pickupSelection = F.getPickupQuote(pickupComponent, pickupItems)
equal(pickupSelection.total, 200, "mixed parts-only pickup pays per-item rounded values")
equal(pickupSelection.pickupLoss, 200, "mixed parts-only pickup shows the forgone income")
local pickupSignature = F.getQuoteSignature(pickupSelection)
ADS_Config.USED_FLUIDS.PRICES.PICKUP_PRICE_PENALTY = 0.25
equal(F.getPickupQuote(pickupComponent, {pickupComponent}).total, 75, "pickup penalty is configurable")
equal(F.pickupServer(pickupComponent, connection, pickupSignature, pickupItems), false,
    "a changed pickup ratio invalidates the confirmed price")
ADS_Config.USED_FLUIDS.PRICES.PICKUP_PRICE_PENALTY = 2
equal(F.getPickupQuote(pickupComponent, {pickupComponent}).total, 0, "pickup penalty cannot charge for parts")
ADS_Config.USED_FLUIDS.PRICES.PICKUP_PRICE_PENALTY = -1
equal(F.getPickupQuote(pickupComponent, {pickupComponent}).total, 100, "pickup never exceeds dealer value")
ADS_Config.USED_FLUIDS.PRICES.PICKUP_PRICE_PENALTY = nil
equal(F.getPickupQuote(pickupComponent, {pickupComponent}).total, 50, "missing pickup penalty uses the default")
ADS_Config.USED_FLUIDS.PRICES.PICKUP_PRICE_PENALTY = 0.5

-- The comparison must use the exact cart, including both fluid streams.
-- The informational loss is already in the worse rates, never another fee.
local pricingOil, pricingCoolant = fluid("pricingOil", "oil", 100, 50), fluid("pricingCoolant", "coolant", 100, 50)
O.pallets[pricingOil], O.pallets[pricingCoolant] = true, true
local pricingSelection = {pickupComponent, pricingOil, pricingCoolant}
local pricingQuote = F.getPickupQuote(pickupComponent, pricingSelection)
equal(F.getPickupQuote(pricingOil, {pricingOil}).total, 5, "oil collection pays 0.05 per litre")
equal(F.getPickupQuote(pricingOil, {pricingOil}).pickupLoss, 5, "oil loss is forgone dealer income")
equal(F.getPickupQuote(pricingCoolant, {pricingCoolant}).total, -45, "coolant collection costs 0.45 per litre")
equal(F.getPickupQuote(pricingCoolant, {pricingCoolant}).pickupLoss, 15, "coolant loss is extra disposal expense")
equal(pricingQuote.total, 10, "mixed cart nets income and actual expenses")
equal(pricingQuote.dealerTotal, 80, "mixed cart dealer comparison uses identical contents")
equal(pricingQuote.pickupLoss, 70, "mixed cart combines both kinds of loss")
F.showActionDialog(pickupComponent)
dialog:onClickAddFluids()
equal(dialog.quote.summary.total, "+10", "GUI total excludes a second loss deduction")
equal(dialog.quote.summary.income, "+55", "GUI income includes parts and oil")
equal(dialog.quote.summary.expense, "-45", "GUI expense includes only coolant disposal")
equal(dialog.quote.summary.loss, "-70", "GUI loss compares the same selected items")
local pricingSignature = F.getQuoteSignature(pricingQuote)
ADS_Config.USED_FLUIDS.PRICES.DELIVERY.oil = 0.109
equal(F.getPickupQuote(pickupComponent, pricingSelection).total, 10, "rounding can preserve the actual pickup total")
equal(F.pickupServer(pickupComponent, connection, pricingSignature, pricingSelection), false,
    "changed dealer comparison still invalidates the displayed loss")
ADS_Config.USED_FLUIDS.PRICES.DELIVERY.oil = 0.10
for _, object in ipairs(pricingSelection) do object.rootNode.x = 0 end
position.x = 1
local directQuote = F.getDeliveryQuote(pickupComponent, pricingSelection)
equal(directQuote.total, 80, "actual direct delivery agrees with the pickup comparison")
equal(directQuote.pickupLoss, 0, "direct delivery has no loss")
F.showActionDialog(pickupComponent)
equal(dialog.warningSurface.visible, false, "reopening at dealer hides the old pickup warning")
equal(dialog.lossRow.visible, false, "reopening at dealer hides the old loss row")
for _, object in ipairs(pricingSelection) do object.rootNode.x = 50 end
position.x = 51
O.pallets[pricingOil], O.pallets[pricingCoolant] = nil, nil
local beforePickup = #balanceChanges
paymentAllowed = false
equal(F.pickupServer(pickupComponent, connection, pickupSignature, pickupItems), false,
    "failed parts-only credit keeps all selected items")
for _, object in ipairs(pickupItems) do equal(object.isDeleted, nil, "failed pickup keeps " .. object.uniqueId) end
paymentAllowed = true
equal(F.pickupServer(pickupComponent, connection, pickupSignature, pickupItems), true, "remote mixed-part pickup settles")
equal(#balanceChanges, beforePickup + 1, "mixed-part pickup makes one payment")
equal(balanceChanges[#balanceChanges].amount, 200, "mixed-part pickup credits the confirmed amount")
for _, object in ipairs(pickupItems) do equal(object.isDeleted, true, "confirmed pickup removes " .. object.uniqueId) end
equal(F.pickupServer(pickupComponent, connection, pickupSignature, pickupItems), false, "repeated pickup cannot pay twice")
equal(#balanceChanges, beforePickup + 1, "duplicate mixed-part pickup makes no payment")
-- Tri-wall parts pallet: G at the pallet sells the parts stored inside (both
-- compartments, all in the cart), at dealer prices in a dealer zone. Loose
-- parts nearby are not part of that sale; the pallet itself goes with its
-- parts when it has a sell price and nothing else inside.
do
    position.x = 1
    local triwall = item("triwall", 0)
    local inA, inB, loose = box("inA", 1), box("inB", 0.5), box("loose", 1)
    inA.parked, inB.parked = true, true
    local slots = {[1] = inA, [13] = inB}
    local removed = {}
    ADS_TriWallPallet = {isPallet = function(object) return object == triwall end}
    ADS_VehicleToolBox = {
        getSlots = function(object) if object == triwall then return slots, 24 end return {}, 0 end,
        getStoredContainer = function(object) return (object == inA or object == inB) and triwall or nil end,
        removeStoredItemServer = function(object, skipUnpark)
            removed[#removed + 1] = object
            equal(skipUnpark, true, "sold parts leave the pallet without being put down")
            return true
        end,
    }
    O.pallets = {[triwall] = true, [loose] = true}
    equal(F.getPartAction(triwall), F.ACTION_DELIVER, "a filled pallet in a dealer zone offers the sale")
    local contents = F.getDeliveryQuote(triwall)
    equal(#contents.parts, 2, "both stored parts, from either compartment")
    equal(#contents.pallets, 0, "no fluids in a pallet sale")
    for _, part in ipairs(contents.parts) do equal(part ~= loose, true, "a loose part nearby is not included") end
    equal(contents.total, 900, "dealer prices of the stored parts")
    equal(F.getDeliveryQuote(triwall, {loose}), nil, "a part outside the pallet cannot join")
    F.showActionDialog(triwall)
    equal(#dialog.orderLines, 2, "every part inside starts in the cart")
    local signature = F.getQuoteSignature(contents)
    equal(F.deliverServer(triwall, nil, signature, {inA, inB}), true, "the pallet's parts are sold")
    equal(#removed, 2, "both parts left their slots")
    equal(inA.isDeleted and inB.isDeleted, true, "sold parts are gone")
    equal(triwall.isDeleted, nil, "the pallet stays (no sell price)")
    slots = {}
    equal(F.getPartAction(triwall), nil, "an empty pallet offers no sale")
    -- Outside a dealer zone: collection prices.
    triwall.rootNode.x, position.x = 50, 51
    local inC = box("inC", 1, 50)
    inC.parked = true
    slots = {[2] = inC}
    equal(F.getPartAction(triwall), F.ACTION_PICKUP, "outside a dealer zone the parts are collected")
    equal(F.getPickupQuote(triwall).total, 400, "collection prices")
    -- A sellable pallet (sell price, only parts inside) goes with its parts.
    triwall.getSellPrice = function() return 100 end
    ADS_VehicleToolBox.getUsedCount = function(object)
        local used = 0
        if object == triwall then for _, stored in pairs(slots) do if not stored.isDeleted then used = used + 1 end end end
        return used, 24
    end
    local withPallet = F.getPickupQuote(triwall)
    equal(withPallet.triWall, triwall, "the pallet is part of the sale")
    equal(withPallet.total, 500, "collection prices of the parts plus the pallet at full price")
    equal(F.getPickupQuote(triwall, {triwall}), nil, "the pallet cannot go without its parts")
    equal(F.getPickupQuote(triwall, {inC}).triWall, nil, "the parts can go without the pallet")
    F.showActionDialog(triwall)
    equal(#dialog.orderLines, 2, "the part and the pallet start in the cart")
    equal(F.pickupServer(triwall, nil, F.getQuoteSignature(withPallet), {inC, triwall}), true, "parts and pallet sold")
    equal(inC.isDeleted and triwall.isDeleted, true, "the pallet is sold with its parts")
    -- An empty pallet sells on its own; one holding a tool does not.
    local empty = item("emptyTriwall", 50)
    empty.getSellPrice = function() return 50 end
    ADS_TriWallPallet.isPallet = function(object) return object == empty end
    slots = {}
    ADS_VehicleToolBox.getUsedCount = function() return #slots, 24 end
    equal(F.getPartAction(empty), F.ACTION_PICKUP, "an empty pallet can be sold")
    equal(F.getPickupQuote(empty).total, 50, "for its sell price, no collection discount")
    ADS_VehicleToolBox.getUsedCount = function() return 1, 24 end
    equal(F.getPartAction(empty), nil, "a pallet holding a tool is not sold")
    ADS_TriWallPallet, ADS_VehicleToolBox = nil, nil
    O.pallets = {}
end
print("ADS_PartsResale: " .. checks .. " price, catalog, cart, input and network checks passed")
