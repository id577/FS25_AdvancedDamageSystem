-- The inventory meter uses the menu's existing refresh and does not depend on item rows.
local function noOp() end

g_currentModDirectory = ""
Class = function(class) return { __index = class } end
TabbedMenuFrameElement = {update = noOp, onFrameClose = noOp}
FarmManager = {SPECTATOR_FARM_ID = 0}

ADS_Config = {HUD = {}, ELECTRICITY = {ENABLED = true}}
dofile("gui/pages/ADS_InGameMenuFrame.lua")
dofile("gui/pages/ADS_InventoryPage.lua")

local Page, Menu = ADS_InventoryPage, ADS_InGameMenuFrame
Menu.superClass = function() return TabbedMenuFrameElement end

local strings = {
    ads_inv_wo8_reading = "%s kWh / %s kWh / %s / %s",
    ads_inv_count_items = "Items: %d",
    ads_inv_electricity_reading = "%s кВт · За месяц %s кВт·ч · %s",
    ads_inv_electricity_due = "К оплате ≈ %s",
    ads_inv_electricity_no_charge = "Оплата отключена"
}
g_i18n = {
    getText = function(_, key) return strings[key] or key end,
    formatNumber = function(_, value, precision)
        return (string.format("%." .. precision .. "f", value):gsub("%.", ","))
    end,
    formatMoney = function(self, value, precision, addCurrency)
        assert(addCurrency)
        return self:formatNumber(value, precision) .. " $"
    end
}

local function element()
    return {
        setVisible = function(self, visible) self.visible = visible end,
        setText = function(self, text)
            self.text = text
            self.redraws = (self.redraws or 0) + 1
        end
    }
end

local frame = setmetatable({
    isPageOpen = true,
    subCategoryState = Menu.SUB_CATEGORY.INVENTORY,
    refreshTimerMs = 0,
    invTotals = element(),
    invCategoryTotals = element(),
    invTotalCount = element(),
    invTotalValue = element(),
    invZone = element(),
    invElectricityStatus = element(),
    invElectricityText = element(),
    inventoryEmptyAllText = element(),
    inventoryEmptyTableText = element(),
    reloadRows = function(self)
        self.reloads = (self.reloads or 0) + 1
        Page.applyActiveCategoryView(self)
    end
}, {__index = Menu})
Page.resetState(frame)

local farmId = 2
local reading, reads
g_currentMission = {getFarmId = function() return farmId end}
frame:update(16)
assert(not frame.invElectricityStatus.visible, "A missing module leaves the meter hidden")
assert(frame.inventoryEmptyAllText.visible and not frame.invCategoryTotals.visible)

reads = 0
ADS_Electricity = {getFarmReading = function(id)
    assert(id == 2, "Only request the viewing player's farm")
    reads = reads + 1
    return reading
end}
frame:update(999)
assert(reads == 0 and frame.reloads == 1, "No reads or list reloads before the refresh tick")
frame:update(1)
assert(reads == 1 and frame.reloads == 2)
assert(frame.invTotals.visible and not frame.invElectricityStatus.visible and not frame.invCategoryTotals.visible)
assert(frame.invElectricityText.text == nil, "No placeholder while waiting for the first client reading")

reading = {kw = 0, kWh = 0, cost = 0, lifetimeKWh = 123}
frame:update(1000)
assert(not frame.invElectricityStatus.visible and frame.invElectricityText.text == nil,
    "An idle farm with no usage this month has no electricity line or icon")

reading = {kw = 3.2, kWh = 128.4, cost = 21.60}
frame:update(1000)
local text = "3,2 кВт · За месяц 128,4 кВт·ч · К оплате ≈ 21,60 $"
assert(frame.invElectricityStatus.visible and frame.invElectricityText.text == text)
ADS_Config.ELECTRICITY.ENABLED = false
frame:update(1000)
assert(frame.invElectricityText.text == text and frame.invElectricityText.redraws == 1,
    "Previously accrued charges stay visible and identical readings do not redraw")

reading.cost = 0
frame:update(1000)
assert(frame.invElectricityText.text == "3,2 кВт · За месяц 128,4 кВт·ч · Оплата отключена")

frame.invRows.tools = {{}}
frame.invSummary = {categories = {tools = {count = 1, value = 5}}}
ADS_Config.HUD.HIDE_INVENTORY_DETAILS = true
for _, category in ipairs({"tools", "consumables", "parts"}) do
    frame.invActiveCategory = category
    Page.applyActiveCategoryView(frame)
    assert(frame.invTotals.visible and frame.invElectricityStatus.visible and not frame.invZone.visible)
    assert(frame.invCategoryTotals.visible == (category == "tools"))
end
assert(reads == 5, "Category and layout changes leave the last meter reading in place")

farmId = FarmManager.SPECTATOR_FARM_ID
frame:update(1000)
assert(reads == 5 and not frame.invElectricityStatus.visible)

farmId = 2
reading.kw, reading.kWh = 0.04, 0.12
frame:update(1000)
assert(reads == 6 and frame.invElectricityStatus.visible)
assert(frame.invElectricityText.text:find("0,04 кВт · За месяц 0,12 кВт·ч", 1, true))
reading.kw = 0
frame:update(1000)
assert(frame.invElectricityStatus.visible, "A stopped load does not hide this month's consumption")
reading.kWh, reading.cost = 0, 0.12
frame:update(1000)
assert(frame.invElectricityStatus.visible, "An outstanding charge remains visible")
reading.cost = 0
frame.invActiveCategory = "tools"
frame:update(1000)
assert(not frame.invElectricityStatus.visible and frame.invCategoryTotals.visible,
    "An empty month hides the reading without hiding the tool totals")
reading.kWh = 0.004
frame:update(1000)
assert(not frame.invElectricityStatus.visible, "A trace that rounds to zero does not show a row of zeros")
reading.kw = 0.04
frame:update(1000)
assert(frame.invElectricityStatus.visible, "A live load alone brings the row back")
reading.kw, reading.kWh, reading.generatedKW, reading.generatedKWh, reading.savedCost = 0, 0, 8, 24, 4.8
frame:update(1000)
assert(frame.invElectricityStatus.visible and frame.invElectricityText.text:find("24,00 kWh / 24,00 kWh / 4,80 $", 1, true))
reading.kWh = 6
frame:update(1000)
assert(frame.invElectricityText.text:find("30,00 kWh / 24,00 kWh", 1, true))
local openReads = reads
frame.subCategoryState = Menu.SUB_CATEGORY.ACTIVE
ADS_Config.HUD.HIDE_FLEET_DETAILS = true
frame:update(1000)
assert(reads == openReads, "Other subcategories do not read the farm meter")
frame.subCategoryState = Menu.SUB_CATEGORY.INVENTORY
frame:onFrameClose()
frame:update(1000)
assert(reads == openReads and not frame.invElectricityStatus.visible, "Closing the menu stops reads")

print("ADS_ElectricityInventoryTest: OK")
