-- Exercise the dialog's real selection callbacks with lightweight GIANTS controls.
g_currentModDirectory = ""
function Class(t) return {__index = t} end
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end}
g_i18n = {
    getText = function(_, k) return k end,
    formatMoney = function(_, v) return tostring(v) end,
    formatVolume = function(_, v) return tostring(v) end,
}
ADS_Utils = {
    getTierBadge = function(kind, tier) assert(kind == "consumable") return tier end,
    centerBadges = function(chips, x, width)
        assert(x == 30 and width == 110)
        chips[1].element.tier = chips[1].badge
    end,
}
local function control()
    return {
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
        for id in xml:gmatch('id="(%w+)"') do dialog[id] = control() end
        for callback in xml:gmatch('onClick="(%w+)"') do assert(type(dialog[callback]) == "function") end
        dialog.close = function(self) self.station = nil end
    end,
    showDialog = function() end,
}
YesNoDialog = {show = function(callback, target) confirm = function(yes) callback(target, yes) end end}
InfoDialog = {show = function(msg) result = msg end}
FillType = {UNKNOWN = 0}
ADS_Config = {FIELD_SERVICE_SKID = {REFILL_MARKUP = 0.08}}
local station = {getFullName = function() return "Daily" end}
ADS_FieldServiceSkid = {
    canShopRefill = function(s) return s == station end,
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
assert(tonumber(d.volumeText.value) == 920.25)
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
