-- Exercise the dialog's real selection callbacks with lightweight GIANTS controls.
dofile("scripts/ADS_Units.lua")
g_currentModDirectory = ""
function Class(t) return {__index = t} end
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end}
local labels = {
    ads_station_refill_rate = "Price/%s", ads_station_refill_add = "Add, %s",
    ads_ws_liters_unit = "L", ads_unit_gal = "gal"
}
g_i18n = {
    getText = function(_, k) return labels[k] or k end,
    formatMoney = function(_, v) return tostring(v) end,
}
ADS_Utils = {
    getTierBadge = function(kind, tier) assert(kind == "consumable") return tier end,
    centerBadges = function(chips, x, width)
        assert(x == 30 and width == 110)
        chips[1].element.tier = chips[1].badge
    end,
}
local function control(x, y, width, height)
    return {
        position = {tonumber(x), tonumber(y)}, size = {tonumber(width), tonumber(height)},
        setPosition = function(self, _, value) self.position[2] = value end,
        setSize = function(self, _, value) self.size[2] = value end,
        setVisible = function(self, value) self.visible = value end,
        textElement = {setVisible = function(self, value) self.visible = value end},
        getDescendantByName = function(self, name)
            self[name] = self[name] or {}
            return self[name]
        end,
        setImageFilename = function(_, path) assert(io.open(path, "rb")):close() end,
        setTexts = function(self, labels) self.labels = labels end,
        setDisabled = function(self, disabled) self.disabled = disabled end,
        setText = function(self, value) self.value = value end,
        getState = function(self) return self.index end,
        setState = function(self, index) assert(self.labels[index]) self.index = index end,
    }
end
local confirm, submitted, result
g_gui = {
    loadGui = function(_, path, _, dialog)
        local file = assert(io.open(path))
        local xml = file:read("*a")
        file:close()
        for tag in xml:gmatch("<[^>]+>") do
            local id = tag:match('id="(%w+)"')
            if id ~= nil then
                local x, y = tag:match('position="(%d+)px (%d+)px"')
                dialog[id] = control(x, y, tag:match('size="(%d+)px (%d+)px"'))
            end
        end
        dialog.dialogElement.size[2] = tonumber(xml:match('name="adsRefillDialog".-size value="%d+px (%d+)px"'))
        for callback in xml:gmatch('onClick="(%w+)"') do assert(type(dialog[callback]) == "function") end
        dialog.close = function(self) self.station = nil end
    end,
    showDialog = function() end,
}
YesNoDialog = {show = function(callback, target) confirm = function(yes) callback(target, yes) end end}
InfoDialog = {show = function(msg) result = msg end}
FillType = {UNKNOWN = 0}
ADS_Config = {FIELD_SERVICE_SKID = {REFILL_MARKUP = 0.08}}
g_time = 0
local waste, atDealer = nil, false
ADS_UsedFluids = {getStationQuoteLabels = function(q) return q.name, q.rate, q.total end}
local station = {getFullName = function() return "Daily" end}
ADS_FieldServiceSkid = {
    canShopRefill = function(s) return s == station end,
    getWasteRows = function(s)
        assert(s == station)
        return atDealer and {{level = waste and 45 or 0, capacity = 80, quote = waste}, {level = 0, capacity = 80}} or nil
    end,
    getRefillRows = function()
        local a = {fillType = 1, grade = "lizard", price = 3}
        local b = {fillType = 2, grade = "premium", price = 5}
        return {
            {level = 0, capacity = 120, options = {a, b}},
            {level = 279.75, capacity = 280, options = {b}},
            {level = 200, capacity = 200, options = {a}},
            {level = 0, capacity = 200, options = {}},
            {level = 0, capacity = 800, options = {{fillType = 3, price = 3}}},
        }
    end,
}
ADS_StationRefillEvent = {send = function(s, order, cost)
    assert(not submitted and s == station and order[1].fillType == 2 and order[5].liters == 800)
    assert(order[2].liters == 1 and order[3].liters == 0 and order[4].liters == 0)
    submitted = cost
end}
g_fillTypeManager = {getFillTypeTitleByIndex = function() return "Diesel" end}
dofile("gui/dialogs/ADS_StationRefillDialog.lua")
local dialog = ADS_StationRefillDialog
dialog.register()
dialog.show(station)
local d = dialog.INSTANCE
assert(d.grade1.qualityBadge.tier == "lizard" and not d.grade1.textElement.visible)
assert(d.grade5.textElement.visible and d.grade5.labels[1] == "Diesel")
assert(d.buyButton.disabled and d.grade2.disabled and d.quantity3.disabled and d.quantity4.disabled)
d.grade1:setState(2)
d.quantity1:setState(4)
d:onSelectionChanged()
assert(d.quotedTotal == 15 and not d.buyButton.disabled)
assert(d.grade1.qualityBadge.tier == "premium" and d.rate1.value == "5")
d:onClickFillAll()
assert(d.volumeText.value == "920.25 unit_literShort")
assert(d.rateTitle.value == "Price/L" and d.addTitle.value == "Add, L")
d:onClickBuy()
confirm(false)
assert(not submitted)
d:onClickBuy()
confirm(true)
confirm(true)
assert(submitted == 3001.25)
dialog.onResult(true, submitted)
assert(result == "ads_station_refill_done" and not dialog.pending)
dialog.show(station)
assert(d.buyButton.disabled and d.grade1.index == 1 and d.quantity5.index == 1)
-- An own workshop shows the restocking part alone, in a shorter window.
assert(d.wasteSection.visible == false and d.wasteButton1.disabled)
assert(d.dialogElement.size[2] == 536 and d.summarySurface.position[2] == 20 and d.refillSection.position[2] == 134
    and d.hint.position[2] == 93 and d.titleText.position[2] == 401 and d.stationName.position[2] == 381)
atDealer = true
dialog.show(station)
assert(d.wasteSection.visible and d.dialogElement.size[2] == 695 and d.refillSection.position[2] == 293)
assert(d.wasteButton1.disabled and d.wasteContents1.value == "-" and d.wasteLevel2.value == "0.0 / 80 unit_literShort")
waste = {name = "oil", rate = "+0.1", total = "+5"}
dialog.show(station)
assert(d.dialogElement.size[2] == 695, "repeated opening does not grow the window")
assert(not d.wasteButton1.disabled and d.wasteButton2.disabled and d.wasteSettlement1.value == "+5")
assert(d.wasteContents1.value == "oil" and d.wasteLevel1.value == "45.0 / 80 unit_literShort")
atDealer = false
dialog.show(station)
assert(not d.wasteSection.visible and d.dialogElement.size[2] == 536)

-- Each gallon system changes labels and rates while the selected order stays in litres.
ADS_Config.HUD = {UNIT_SYSTEM = 2}
dialog.show(station)
assert(d.rateTitle.value == "Price/gal" and d.wasteRateTitle.value == "Price/gal" and d.addTitle.value == "Add, gal")
assert(d.quantity2.labels[2] == "0.066")
d.grade1:setState(2)
d:onClickFillAll()
assert(math.abs(tonumber(d.rate1.value) - 5 * 3.785411784) < 0.00001)
assert(d.quotedTotal == 3001.25 and d.order[2].liters == 1 and d.order[5].liters == 800)
assert(d.volumeText.value == "243.1 gal")

ADS_Config.HUD.UNIT_SYSTEM = 3
dialog.show(station)
d.grade1:setState(2)
d:onClickFillAll()
assert(math.abs(tonumber(d.rate1.value) - 5 * 4.54609) < 0.00001)
assert(d.quotedTotal == 3001.25 and d.order[2].liters == 1 and d.order[5].liters == 800)
assert(d.volumeText.value == "202.43 gal")
