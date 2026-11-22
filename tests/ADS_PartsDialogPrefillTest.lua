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
    getMaxOrderUnits = function() return 5 end,
    DELIVERY = {STORE = 1, VEHICLE = 2, WORKSHOP = 3}, DELIVERY_MAX_UNITS = 6,
    ERRORS = {DELIVERY_TOO_LARGE = "deliveryTooLarge"},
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
local closes, messages = 0, 0
g_i18n = {getText = function(_, key)
    if key == "ads_parts_delivered" then return "Delivered %d" end
    return key
end}
InfoDialog = {show = function() messages = messages + 1 end}
dialog.close = function(self) closes = closes + 1; self.vehicle = nil end
dialog.order.radiator = {tier = "OEM", count = 1}
dialog.requestPending = true
local refreshBeforeReply = refreshed
ADS_PartsDialog.onPurchaseResult(false, "insufficientFunds", 0)
equal(closes, 0, "failed purchase keeps parts menu open")
equal(dialog.order.radiator.count, 1, "failed purchase keeps selected order")
equal(dialog.requestPending, false, "failed reply unlocks controls")
equal(refreshed, refreshBeforeReply + 1, "failed reply refreshes menu")
dialog.requestPending = true
ADS_PartsDialog.onPurchaseResult(true, nil, 1)
equal(closes, 1, "successful purchase closes parts menu")
equal(dialog:getOrderUnits(), 0, "successful reply clears purchased order")
equal(dialog.requestPending, false, "successful reply ends pending state")
equal(messages, 2, "result notifications preserved")
ADS_PartsDialog.onPurchaseResult(true, nil, 1)
equal(closes, 1, "late reply cannot close another dialog")
print("ADS_PartsDialog: successful reply closes; failed reply preserves menu passed")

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
    for _, name in ipairs({"optionsSection", "orderSection", "orderSurface", "orderTitle", "orderDivider",
        "orderList", "orderSliderBox", "orderSlider", "catalogSection", "catalogSliderBox",
        "summarySurface", "totalRow", "unitsRow", "deliveryFeeRow",
        "headerIcon", "titleText", "vehicleNameText", "dialogElement"}) do
        d[name] = element()
    end
    d.orderLines = {}
    d:layoutSections()
    equal(d.optionsSection.visible, false, "no options without an order")
    equal(d.orderSection.visible, false, "no order block without an order")
    equal(d.catalogSliderBox.visible, false, "no catalog scrollbar for five or fewer parts")
    equal(d.catalogSection.y, 102, "catalog right above the summary")
    equal(d.dialogElement.h, 102 + 272 + 13 + 54 + 110, "window as high as its content")
    d.catalog = {1, 2, 3, 4, 5, 6}
    d.orderLines = {1, 2, 3}
    d:layoutSections()
    equal(d.catalogSliderBox.visible, true, "catalog scrollbar shown above five parts")
    equal(d.orderSection.visible, true, "order block shown")
    equal(d.orderList.h, 3 * 40 + 2 * 4, "order list fits three lines")
    equal(d.orderSliderBox.visible, false, "no order scrollbar for five or fewer lines")
    equal(d.catalogSection.y, d.orderSection.y + d.orderSection.h + 10, "catalog above the order")
    equal(d.deliveryFeeRow.visible, false, "no fee row for pickup")
    d.deliveryIndex = 2
    d.orderLines = {1, 2, 3, 4, 5, 6, 7}
    d:layoutSections()
    equal(d.deliveryFeeRow.visible, true, "fee row with a delivery")
    equal(d.summarySurface.h, 3 * 31 + 8, "summary grows by the fee row")
    equal(d.orderList.h, 5 * 40 + 4 * 4, "at most five rows, then it scrolls")
    equal(d.orderSliderBox.visible, true, "order scrollbar shown above five lines")
    equal(d.orderSliderBox.h, d.orderList.h - 8, "order scrollbar stays within list bounds")
    equal(d.headerIcon.y, d.catalogSection.y + 272 + 13, "header above the catalog")
    print("ADS_PartsDialog: dynamic layout passed")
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
    print("ADS_PartsDialog: delivery-specific confirmation text passed")
end)()
