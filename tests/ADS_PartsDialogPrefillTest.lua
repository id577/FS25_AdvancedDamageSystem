-- Self-service purchase requests must seed the actual PARTS order, with
-- catalog validation, quantities and the existing order cap.
local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end
Class = function() return {} end
MessageDialog = {}
g_currentModDirectory = ""
local catalog = {
    {componentId = "radiator", prices = {OEM = 100, AFTERMARKET = 80, PREMIUM = 150}},
    {componentId = "oilFilter", prices = {OEM = 20, AFTERMARKET = 10, PREMIUM = 30}}
}
ADS_PartsShop = {TIERS = {"AFTERMARKET", "OEM", "PREMIUM"},
    supportsVehicle = function(vehicle) return vehicle.spec_AdvancedDamageSystem ~= nil end,
    getMaxOrderUnits = function() return 5 end,
    getLooseOrderLimit = function(delivery)
        if not delivery.packaged then return delivery.kind == 1 and 20 or 6 end
    end,
    DELIVERY = {STORE = 1, VEHICLE = 2, WORKSHOP = 3}, DELIVERY_MAX_UNITS = 6,
    ERRORS = {DELIVERY_TOO_LARGE = "deliveryTooLarge", STORE_NO_SPACE = "storeNoSpace"},
    getOrderFees = function(delivery) return 0, delivery.packaged and 10 or 0 end,
    getDeliveryOptions = function() return {{kind = 1}} end,
    getCatalog = function() return catalog end}
g_gui = {showDialog = function(_, name) equal(name, "ADS_PartsDialog", "opens parts menu") end}
dofile("gui/dialogs/ADS_PartsDialog.lua")
local list = {setDataSource = function() end, setDelegate = function() end}
local refreshed = 0
local dialog = setmetatable({catalog = catalog, order = {}, selectedTier = {},
    catalogList = list, orderList = list,
    vehicleNameText = {setText = function() end},
    refresh = function() refreshed = refreshed + 1 end}, {__index = ADS_PartsDialog})
rawset(ADS_PartsDialog, "INSTANCE", dialog)
local vehicle = {spec_AdvancedDamageSystem = {}, getFullName = function() return "Tractor" end}
ADS_PartsDialog.show(vehicle, {
    {componentId = "radiator", tier = "PREMIUM", count = 2},
    {componentId = "oilFilter", tier = "AFTERMARKET", count = 1},
    {componentId = "unknown", tier = "OEM", count = 1},
    {componentId = "radiator", tier = "USED", count = 1}
})
equal(refreshed, 1, "prefill happens before initial refresh")
equal(dialog.order.radiator.tier, "PREMIUM", "component requested quality")
equal(dialog.order.radiator.count, 2, "component requested count")
equal(dialog.order.oilFilter.tier, "AFTERMARKET", "filter box tier retained")
equal(dialog.selectedTier.oilFilter, "AFTERMARKET", "catalog selection matches order")
equal(#dialog:getOrderItems(), 2, "only valid requested parts are ordered")
dialog:prefillOrder({{componentId = "oilFilter", tier = "AFTERMARKET", count = 20}})
equal(dialog:getOrderUnits(), 5, "prefill respects the purchase cap")
equal(dialog.order.oilFilter.count, 3, "same-tier requests accumulate within cap")
ADS_PartsDialog.show(vehicle)
equal(dialog:getOrderUnits(), 0, "ordinary parts opening starts empty")
equal(dialog.requestPending, false, "prefill never sends a purchase")
print("ADS_PartsDialog: prefill, quality, counts and cap passed")

-- Server replies, rather than sending a request, determine when to close.
local closes, messages, lastInfoText = 0, 0, nil
g_i18n = {getText = function(_, key)
    if key == "ads_parts_delivered" then return "Delivered %d" end
    if key == "ads_parts_error_storeNoSpace" then return "No room at shop." end
    return key
end}
InfoDialog = {show = function(text) messages = messages + 1; lastInfoText = text end}
dialog.close = function(self) closes = closes + 1; self.vehicle = nil end
dialog.order.radiator = {tier = "OEM", count = 1}
dialog.repairCart = {order = {radiator = {tier = "OEM", count = 1}}}
dialog.pendingRepairCart = dialog.repairCart
dialog.requestPending = true
local refreshBeforeReply = refreshed
ADS_PartsDialog.onPurchaseResult(false, "insufficientFunds", 0)
equal(closes, 0, "failed purchase keeps parts menu open")
equal(dialog.order.radiator.count, 1, "failed purchase keeps selected order")
equal(dialog.requestPending, false, "failed reply unlocks controls")
equal(refreshed, refreshBeforeReply + 1, "failed reply refreshes menu")
dialog.pendingRepairCart = dialog.repairCart
dialog.requestPending = true
ADS_PartsDialog.onPurchaseResult(false, ADS_PartsShop.ERRORS.STORE_NO_SPACE, 0)
equal(closes, 0, "storeNoSpace keeps parts menu open")
equal(dialog.requestPending, false, "storeNoSpace unlocks controls")
equal(dialog.order.radiator.count, 1, "storeNoSpace keeps selected order")
equal(dialog.repairCart.order.radiator.count, 1, "storeNoSpace keeps repair cart order")
equal(lastInfoText, "No room at shop.", "storeNoSpace formats error text cleanly")
dialog.pendingRepairCart = dialog.repairCart
dialog.requestPending = true
ADS_PartsDialog.onPurchaseResult(true, nil, 1)
equal(closes, 1, "successful purchase closes parts menu")
equal(dialog:getOrderUnits(), 0, "successful reply clears purchased order")
equal(dialog.requestPending, false, "successful reply ends pending state")
equal(messages, 3, "result notifications preserved")
ADS_PartsDialog.onPurchaseResult(true, nil, 1)
equal(closes, 1, "late reply cannot close another dialog")
print("ADS_PartsDialog: successful reply closes; failed reply preserves menu passed")

-- A packaged pickup names what was delivered: packed, partly or fully
-- unpacked with the refunded packaging fee, or parts that could not be
-- delivered with the refund.
do
    local shown
    InfoDialog = {show = function(text) shown = text end}
    local formats = {ads_parts_delivered_packaged = " %d", ads_parts_delivered_packaged_loose = " %d|%s",
        ads_parts_delivered_packaged_partial = " %d|%d|%d|%s", ads_parts_delivered_packaged_failed = " %d|%d|%s",
        ads_parts_error_storeNoSpacePackaged = " packaged", ads_parts_error_storeNoSpace = " plain"}
    g_i18n = {getText = function(_, key) return key .. (formats[key] or "") end,
        formatMoney = function(_, value) return "$" .. tostring(value) end}
    local function reply(units, failedUnits, refund, unpackedUnits)
        dialog.pendingDelivery = {kind = 1, packaged = true}
        ADS_PartsDialog.onPurchaseResult(true, nil, units, failedUnits, refund, unpackedUnits)
        return shown
    end
    equal(reply(3, 0, 0, 0):find("ads_parts_delivered_packaged ", 1, true) ~= nil, true, "all packed")
    equal(reply(3, nil, nil, nil):find("ads_parts_delivered_packaged ", 1, true) ~= nil, true, "no counts: packed")
    local loose = reply(3, 0, 50, 3)
    equal(loose:find("ads_parts_delivered_packaged_loose", 1, true) ~= nil, true, "all unpacked")
    equal(loose:find("$50", 1, true) ~= nil, true, "names the refund")
    local partial = reply(30, 0, 50, 6)
    equal(partial:find("ads_parts_delivered_packaged_partial 30|24|6|$50", 1, true) ~= nil, true,
        "partly unpacked names packed, unpacked and refund")
    local failed = reply(30, 6, 5450, 0)
    equal(failed:find("ads_parts_delivered_packaged_failed 6|30|$5450", 1, true) ~= nil, true,
        "failed parts name the refund")
    -- A full shop refuses a packaged pickup with its own wording.
    dialog.pendingDelivery = {kind = 1, packaged = true}
    ADS_PartsDialog.onPurchaseResult(false, ADS_PartsShop.ERRORS.STORE_NO_SPACE, 0)
    equal(shown, "ads_parts_error_storeNoSpacePackaged packaged", "packaged pickup names its own no-space text")
    dialog.pendingDelivery = {kind = ADS_PartsShop.DELIVERY.STORE}
    ADS_PartsDialog.onPurchaseResult(false, ADS_PartsShop.ERRORS.STORE_NO_SPACE, 0)
    equal(shown, "ads_parts_error_storeNoSpace plain", "plain pickup keeps id577's text")
    print("ADS_PartsDialog: packaged result message passed")
end

-- Layout: the catalog keeps five rows; the options and order blocks only
-- with a part in the order, the order block grows up to five rows; the
-- summary takes a delivery fee row; the window follows its content.
;(function()
    GuiUtils = {getNormalizedScreenValues = function(text)
        local a, b = text:match("(-?%d+)px (-?%d+)px")
        return {tonumber(a), tonumber(b)}
    end}
    local function element()
        local e = {visible = true, size = {900, 745}}
        function e:setPosition(x, y) self.x, self.y = x, y end
        function e:setSize(w, h) self.w, self.h = w, h; self.size = {w, h} end
        function e:setVisible(v) self.visible = v end
        return e
    end
    local d = setmetatable({deliveryOptions = {{kind = 1}, {kind = 2}}, deliveryIndex = 1, catalog = {1, 2, 3, 4, 5}},
        {__index = ADS_PartsDialog})
    for _, name in ipairs({"optionsSection", "orderSection", "orderSurface", "orderTitle", "catalogList",
        "orderList", "orderSliderBox", "orderSlider", "catalogSection", "catalogSliderBox",
        "summarySurface", "totalRow", "unitsRow", "deliveryFeeRow", "packagingFeeRow",
        "titleText", "vehicleNameText", "dialogElement"}) do
        d[name] = element()
    end
    d.orderLines = {}
    d:layoutSections()
    equal(d.optionsSection.visible, false, "no options without an order")
    equal(d.orderSection.visible, false, "no order block without an order")
    equal(d.catalogSliderBox.visible, false, "no catalog scrollbar for five or fewer parts")
    equal(d.catalogSection.y, 100, "catalog right above the summary")
    equal(d.dialogElement.h, 100 + 239 + 8 + 20 + 34 + 101, "window as high as its content")
    d.catalog = {1, 2, 3, 4, 5, 6}
    d.orderLines = {1, 2, 3}
    d:layoutSections()
    equal(d.catalogSliderBox.visible, true, "catalog scrollbar shown above five parts")
    equal(d.orderSection.visible, true, "order block shown")
    equal(d.orderList.h, 3 * 37 + 2 * 3, "order list fits three lines")
    equal(d.orderSliderBox.visible, false, "no order scrollbar for five or fewer lines")
    equal(d.orderList.w, 826, "rows fill the panel without a scrollbar")
    equal(d.catalogSection.y, d.orderSection.y + d.orderSection.h + 10, "catalog above the order")
    equal(d.deliveryFeeRow.visible, false, "no fee row for pickup")
    d.deliveryIndex = 2
    d.orderLines = {1, 2, 3, 4, 5, 6, 7}
    d:layoutSections()
    equal(d.deliveryFeeRow.visible, true, "fee row with a delivery")
    equal(d.summarySurface.h, 3 * 31 + 8, "summary grows by the fee row")
    equal(d.orderList.h, 5 * 37 + 4 * 3, "at most five rows, then it scrolls")
    equal(d.orderSliderBox.visible, true, "order scrollbar shown above five lines")
    equal(d.orderSliderBox.h, d.orderList.h, "order scrollbar is as high as the list")
    equal(d.orderList.w, 812, "rows give way to the scrollbar")
    equal(d.vehicleNameText.y, d.catalogSection.y + 239 + 8, "vehicle name above the catalog")
    equal(d.titleText.y, d.vehicleNameText.y + 20, "title above the vehicle name")
    d.packaged = true
    d:layoutSections()
    equal(d.packagingFeeRow.visible, true, "packing shown with courier")
    equal(d.summarySurface.h, 4 * 31 + 8, "four summary rows")
    d.deliveryIndex = 1
    d:layoutSections()
    equal(d.deliveryFeeRow.visible, false, "packing does not charge delivery")
    equal(d.packagingFeeRow.visible, true, "packing retained for pickup")
    print("ADS_PartsDialog: dynamic layout passed")
end)()

-- The repair wheel builds a vehicle-specific draft. The normal order can
-- edit it, and a purchase result may arrive after the player closes it.
;(function()
    local otherVehicle = {spec_AdvancedDamageSystem = {}}
    local confirmed, requests = true, 0
    local messages = 0
    g_i18n = {
        getText = function(_, key)
            if key == "ads_parts_confirm" then return "Buy %d parts for %s" end
            if key == "ads_parts_delivered" then return "Delivered %d" end
            return key
        end,
        formatMoney = function(_, value) return "$" .. tostring(value) end
    }
    ADS_PartsDialog.superClass = function() return {onClose = function() end} end
    dialog.close = ADS_PartsDialog.onClose
    dialog.updateSummary = function() end
    YesNoDialog = {show = function(callback, target) callback(target, confirmed) end}
    InfoDialog = {show = function() messages = messages + 1 end}
    ADS_PartsShop.quoteOrder = function() return 250, nil, 4 end
    ADS_PartsPurchaseEvent = {send = function(target, items, total)
        equal(target, vehicle, "checkout uses the repair vehicle")
        equal(total, 250, "checkout uses the usual quote")
        equal(items[1].tier, "AFTERMARKET", "checkout retains quality")
        equal(items[1].count, 3, "checkout retains edited quantity")
        equal(items[2].tier, "PREMIUM", "checkout retains second component")
        requests = requests + 1
    end}

    local options = ADS_PartsDialog.getRepairPurchaseOptions(vehicle, "radiator")
    equal(#options, 3, "repair wheel exposes the sold qualities")
    equal(options[1].tier, "AFTERMARKET", "repair wheel follows shop order")
    equal(options[1].price, 80, "repair wheel uses shop price")
    equal(#ADS_PartsDialog.getRepairPurchaseOptions(vehicle, "unknown"), 0, "unlisted parts have no qualities")
    assert(not ADS_PartsDialog.addToRepairCart(vehicle, "radiator", "USED"))
    local added, _, changed = ADS_PartsDialog.addToRepairCart(vehicle, "radiator", "OEM")
    assert(added and changed == false, "adding a new line reports an addition")
    assert(ADS_PartsDialog.addToRepairCart(vehicle, "oilFilter", "PREMIUM"))
    added, _, changed = ADS_PartsDialog.addToRepairCart(vehicle, "radiator", "OEM")
    assert(added and changed == false, "adding a unit of the same tier reports an addition")
    added, _, changed = ADS_PartsDialog.addToRepairCart(vehicle, "radiator", "AFTERMARKET")
    assert(added and changed == true, "changing the tier reports the change")
    equal(requests, 0, "radial selection never charges the farm")

    assert(ADS_PartsDialog.showRepairCart(otherVehicle))
    equal(dialog:getOrderUnits(), 0, "draft belongs to the repair vehicle")
    dialog:close()
    assert(ADS_PartsDialog.showRepairCart(vehicle))
    equal(dialog:getOrderUnits(), 3, "reselecting the same tier adds one, changing tier retains quantity")
    equal(dialog.order.radiator.tier, "AFTERMARKET", "cart prefills the chosen tier")
    equal(dialog.order.oilFilter.tier, "PREMIUM", "cart prefills the second component")
    dialog:onClickCount(3, {adsPartId = "radiator"})
    dialog:close()
    ADS_PartsDialog.show(vehicle)
    equal(dialog.order.radiator.count, 3, "quantity edit survives closing and reopening")
    confirmed = false
    dialog:onClickBuy()
    equal(requests, 0, "declining confirmation keeps the draft")
    confirmed = true
    dialog:onClickBuy()
    equal(requests, 1, "confirmation sends one request")
    ADS_PartsDialog.onPurchaseResult(false, "insufficientFunds", 0)
    equal(dialog.order.radiator.count, 3, "failed purchase retains the draft")
    dialog:onClickBuy()
    dialog:close()
    assert(not ADS_PartsDialog.showRepairCart(vehicle), "a pending order cannot be reopened and sent again")
    assert(not ADS_PartsDialog.addToRepairCart(vehicle, "radiator", "OEM"), "sent cart cannot be edited")
    ADS_PartsDialog.onPurchaseResult(true, nil, 4)
    assert(ADS_PartsDialog.showRepairCart(vehicle))
    equal(dialog:getOrderUnits(), 0, "success clears the draft even while the dialog is closed")
    dialog:close()
    equal(requests, 2, "retry sends one additional request")
    equal(messages, 2, "purchase results retain the shop messages")

    for _ = 1, 5 do assert(ADS_PartsDialog.addToRepairCart(vehicle, "radiator", "OEM")) end
    assert(not ADS_PartsDialog.addToRepairCart(vehicle, "oilFilter", "PREMIUM"), "draft respects shop limit")
    ADS_PartsDialog.show(vehicle, {{componentId = "oilFilter", tier = "OEM", count = 1}})
    equal(dialog:getOrderUnits(), 1, "explicit workshop request opens its own order")
    equal(dialog.order.oilFilter.count, 1, "workshop request is prefilled")
    dialog:close()
    ADS_PartsDialog.show(vehicle)
    equal(dialog.order.radiator.count, 5, "normal parts menu opens the same repair draft")
    dialog:onClickClear()
    dialog:close()
    assert(ADS_PartsDialog.showRepairCart(vehicle))
    equal(dialog:getOrderUnits(), 0, "clearing the shop order clears the repair draft")
    dialog:close()

    -- The marker state follows a part from the cart through the purchase to
    -- its installation, which the synchronized service log reports.
    local log = {{id = 1, procedureType = "replace", targetId = "radiator"}}
    ADS_Maintenance = {PROCEDURE_TYPES = {REPLACE_COMPONENT = "replace", INSTALL_COMPONENT = "install"},
        getVehicleSpec = function(target) return {maintenanceLog = target == vehicle and log or {}} end}
    ADS_PartsPurchaseEvent.send = function() end
    local state = ADS_PartsDialog.getPartOrderState
    local function buy(failedUnits)
        assert(ADS_PartsDialog.addToRepairCart(vehicle, "radiator", "OEM"))
        assert(ADS_PartsDialog.showRepairCart(vehicle))
        dialog:onClickBuy()
        dialog:close()
        equal(state(vehicle, "radiator"), "cart", "an unanswered order is still in the cart")
        ADS_PartsDialog.onPurchaseResult(true, nil, 1, failedUnits)
    end
    -- An earlier purchase in this test predates the log above.
    log[2] = {id = 2, procedureType = "install", targetId = "radiator"}
    equal(state(vehicle, "radiator"), nil, "a fitted part has no order state")
    buy(1)
    equal(state(vehicle, "radiator"), nil, "an undelivered part is not marked as bought")
    buy(0)
    equal(state(vehicle, "radiator"), "bought", "work before the purchase does not end the mark")
    equal(state(otherVehicle, "radiator"), nil, "another vehicle is not marked")
    log[3] = {id = 3, procedureType = "install", targetId = "oilFilter"}
    log[4] = {id = 4, procedureType = "install", targetId = "radiator", attachmentId = "loader"}
    log[5] = {id = 5, procedureType = "repair", targetId = "radiator"}
    equal(state(vehicle, "radiator"), "bought", "other work does not end the mark")
    log[6] = {id = 6, procedureType = "install", targetId = "radiator"}
    log[7] = {id = 7, procedureType = "repair", targetId = "radiator"}
    equal(state(vehicle, "radiator"), nil, "fitting the part ends the mark")
    ADS_Maintenance = nil
    print("ADS_PartsDialog: repair cart isolation, edits, cap and purchase results passed")
end)()

-- Purchase confirmation text follows the selected delivery destination.
;(function()
    local shownText = nil
    YesNoDialog = {show = function(_, _, text) shownText = text end}
    g_i18n = {
        getText = function(_, key)
            local map = {
                ads_parts_title = "Spare parts",
                ads_parts_confirm = "Shop %d %s",
                ads_parts_confirm_vehicle = "Vehicle %d %s",
                ads_parts_confirm_workshop = "Workshop %d %s %s"
            }
            return map[key] or key
        end,
        formatMoney = function(_, value) return "$" .. tostring(value) end
    }
    ADS_PartsShop.quoteOrder = function() return 100, nil, 1 end
    local d = setmetatable({
        vehicle = vehicle,
        catalog = catalog,
        order = {radiator = {tier = "OEM", count = 1}},
        deliveryOptions = {
            {kind = ADS_PartsShop.DELIVERY.STORE},
            {kind = ADS_PartsShop.DELIVERY.VEHICLE},
            {kind = ADS_PartsShop.DELIVERY.WORKSHOP, name = "Main Yard"}
        },
        deliveryIndex = 1,
        requestPending = false
    }, {__index = ADS_PartsDialog})
    d:onClickBuy()
    equal(shownText, "Shop 1 $100", "store confirmation names shop")
    d.deliveryIndex = 2
    d:onClickBuy()
    equal(shownText, "Vehicle 1 $100", "vehicle confirmation names vehicle")
    d.deliveryIndex = 3
    d:onClickBuy()
    equal(shownText, "Workshop 1 $100 Main Yard", "workshop confirmation names workshop")
    d.packaged = true
    d:onClickBuy()
    equal(shownText, "Workshop 1 $110 Main Yard\nads_parts_packaging +$10", "packing included in total")
    print("ADS_PartsDialog: delivery-specific confirmation text passed")
end)()

-- Changing packaging clears the warning and restores purchase without
-- losing the quantity, including when switching back to loose delivery.
do
    local function field()
        return {setText = function(self, text) self.text = text end, setTextColor = function() end,
            setDisabled = function(self, disabled) self.disabled = disabled end}
    end
    g_i18n.getText = function(_, key) return key .. " %d" end
    local d = setmetatable({order = {radiator = {count = 7}}, deliveryOptions = {{kind = 2}, {kind = 1}},
        deliveryIndex = 1, unitsText = field(), deliveryHintText = field(), totalText = field(),
        buyButton = field(), requestPending = false, layoutSections = function() end,
        getOrderTotal = function() return 100 end}, {__index = ADS_PartsDialog})
    equal(d:isOverDeliveryLimit(6), false, "six loose parts allowed")
    d:onClickPackaging(1)
    equal(d.deliveryHintText.text, "ads_parts_delivery_limit 6", "warning names loose limit")
    equal(d.buyButton.disabled, true, "loose courier blocked")
    d:onClickPackaging(2)
    equal(d.deliveryHintText.text, "", "packing removes warning")
    equal(d.buyButton.disabled, false, "packing restores purchase")
    d:onClickPackaging(1)
    equal(d:getOrderUnits(), 7, "quantity preserved")
    equal(d.buyButton.disabled, true, "limit reapplied")
    d:onClickDelivery(2)
    equal(d.deliveryHintText.text, "", "pickup has no six-part warning")

    local ownerFarm, partnerFarm = {money = 1000}, {money = 80}
    vehicle.getOwnerFarmId = function() return 1 end
    g_currentMission = {getFarmId = function() return 2 end}
    g_farmManager = {getFarmById = function(_, id) return id == 2 and partnerFarm or ownerFarm end}
    local partnerWorkshop = {kind = ADS_PartsShop.DELIVERY.WORKSHOP}
    ADS_PartsShop.getDeliveryOptions = function(target, farmId)
        equal(target, vehicle, "delivery list retains the serviced vehicle")
        equal(farmId, 2, "delivery list uses buyer farm's workshops")
        return {partnerWorkshop}
    end
    ADS_PartsShop.getOrderFees = function(delivery, target, farmId)
        equal(delivery.kind, partnerWorkshop.kind, "quote uses selected workshop")
        equal(target, vehicle, "quote retains the serviced vehicle")
        equal(farmId, 2, "courier quote uses buyer farm")
        return 10, 0
    end
    dialog.buyButton, dialog.unitsText, dialog.totalText = field(), field(), field()
    dialog.updateSummary = nil
    ADS_PartsDialog.show(vehicle, {{componentId = "radiator", tier = "OEM", count = 1}})
    equal(dialog.deliveryOptions[1], partnerWorkshop, "parts window offers buyer workshop")
    equal(dialog:getOrderTotal(), 110, "workshop delivery included in the quote")
    dialog:updateSummary()
    equal(dialog.buyButton.disabled, true, "owner's balance cannot pay for partner order")
    partnerFarm.money = 110
    dialog:updateSummary()
    equal(dialog.buyButton.disabled, false, "partner's balance funds the order")
end

-- The original one-byte delivery field carries both choices. Only a
-- workshop destination is followed by a placeable reference.
;(function()
    Class = function(class) return {__index = class} end
    Event = {new = function(mt) return setmetatable({}, mt) end}
    InitEventClass = function() end
    local function write(stream, value) table.insert(stream, value) end
    local function read(stream) return table.remove(stream, 1) end
    streamWriteBool, streamWriteString, streamWriteUInt8, streamWriteUInt16, streamWriteFloat32 =
        write, write, write, write, write
    streamReadBool, streamReadString, streamReadUInt8, streamReadUInt16, streamReadFloat32 =
        read, read, read, read, read
    NetworkUtil = {writeNodeObject = write, readNodeObject = read}
    dofile("scripts/events/ADS_PartsPurchaseEvent.lua")
    local workshop = {}
    for kind = 1, 3 do
        for _, packed in ipairs({false, true}) do
            local dest = {kind = kind, packaged = packed, placeable = kind == 3 and workshop or nil}
            local request = ADS_PartsPurchaseEvent.new(vehicle, {{componentId = "radiator", count = 1}}, 110, nil, dest)
            local stream = {}
            request:writeStream(stream)
            equal(stream[9], kind + (packed and 3 or 0), "delivery byte")
            local received = ADS_PartsPurchaseEvent.emptyNew()
            received.run = function() end
            received:readStream(stream)
            equal(received.deliveryKind, kind, "destination round trip")
            equal(received.packaged, packed, "packing round trip")
            equal(received.deliveryPlaceable, dest.placeable, "workshop round trip")
            equal(#stream, 0, "complete stream consumed")
        end
    end

    local partnerGranted, canBuy, isServer = true, true, false
    local requestFarm, authorizedFarm, purchaseFarm, result = 2
    FarmManager = {SPECTATOR_FARM_ID = 0}
    Farm = {PERMISSION = {BUY_VEHICLE = "buyVehicle"}}
    local connection = {
        getIsServer = function() return isServer end,
        sendEvent = function(_, event) result = event end
    }
    g_currentMission.userManager = {getUserIdByConnection = function(_, con)
        equal(con, connection, "buyer resolved from the requester connection")
        return "requester"
    end}
    g_currentMission.getHasPlayerPermission = function(_, permission, con, farmId)
        equal(permission, Farm.PERMISSION.BUY_VEHICLE, "normal purchase permission still required")
        equal(con, connection, "permission belongs to requester")
        authorizedFarm = farmId
        return canBuy
    end
    g_farmManager.getFarmByUserId = function(_, userId)
        equal(userId, "requester", "buyer uses server user identity")
        return {farmId = requestFarm}
    end
    ADS_Workshop = {hasServicePartner = function(target, farmId)
        equal(target, vehicle, "grant checked on ordered vehicle")
        return farmId == 2 and partnerGranted
    end}
    ADS_PartsShop.ERRORS.NO_PERMISSION = "noPermission"
    ADS_PartsShop.purchase = function(target, items, farmId, total, model, delivery)
        equal(target, vehicle, "original target used to price and deliver parts")
        equal(delivery.placeable, workshop, "buyer destination is validated by shop")
        purchaseFarm = farmId
        return true, 1
    end
    local order = ADS_PartsPurchaseEvent.new(vehicle, {{componentId = "radiator", count = 1}}, 110, nil,
        {kind = ADS_PartsShop.DELIVERY.WORKSHOP, placeable = workshop})
    order:run(connection)
    equal(result.success, true, "granted partner can order parts for the serviced vehicle")
    equal(authorizedFarm, 2, "permission checked for partner farm")
    equal(purchaseFarm, 2, "shop receives partner as payer and owner of parts")

    local function expectDenied(message)
        purchaseFarm = nil
        order:run(connection)
        equal(result.errorCode, ADS_PartsShop.ERRORS.NO_PERMISSION, message)
        equal(purchaseFarm, nil, "denied order never reaches purchase")
    end
    canBuy = false
    expectDenied("partner employee without purchase rights denied")
    canBuy, partnerGranted = true, false
    expectDenied("revoked partner denied")
    requestFarm, partnerGranted = 3, true
    expectDenied("unrelated farm denied")
    requestFarm = FarmManager.SPECTATOR_FARM_ID
    expectDenied("spectator denied")
    requestFarm = 1
    order:run(connection)
    equal(result.success, true, "owner can still buy parts")
    equal(purchaseFarm, 1, "owner pays own order")
    isServer = true
    expectDenied("requests from server connections denied")
end)()
