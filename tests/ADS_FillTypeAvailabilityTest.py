"""Check missing-material purchases against the real registered item XMLs."""

from pathlib import Path
import re
import xml.etree.ElementTree as ET

from lupa.lua51 import LuaRuntime


ROOT = Path(__file__).resolve().parents[1]
lua = LuaRuntime(unpack_returned_tuples=True)
documents = {}


def load_xml(filename):
    path = ROOT / filename.replace("\\", "/")[len("/mod/") :]
    if not path.is_file():
        return False
    documents[filename] = ET.parse(path).getroot()
    return True


def find_element(filename, key):
    element = documents[filename]
    parts = key.split(".")
    if parts.pop(0) != element.tag:
        return None
    for part in parts:
        match = re.fullmatch(r"([^()]+)(?:\((\d+)\))?", part)
        children = element.findall(match[1])
        index = int(match[2] or 0)
        if index >= len(children):
            return None
        element = children[index]
    return element


def get_string(filename, key, default=None):
    path, attribute = key.split("#")
    element = find_element(filename, path)
    return element.get(attribute, default) if element is not None else default


def iterator_keys(filename, key):
    path, tag = key.rsplit(".", 1)
    element = find_element(filename, path)
    children = element.findall(tag) if element is not None else []
    return lua.table_from([f"{key}({i})" for i in range(len(children))])


lua.globals().loadXml = load_xml
lua.globals().xmlString = get_string
lua.globals().xmlKeys = iterator_keys
lua.execute("""
g_currentModName = 'ADS'; g_currentModDirectory = '/mod/'
g_i18n = { hasText = function() return false end, getText = function(_, key) return key end }
local xmlLoads = 0
XMLFile = { load = function(_, filename)
    xmlLoads = xmlLoads + 1
    if not loadXml(filename) then return nil end
    return {
        getString = function(_, key, default) return xmlString(filename, key, default) end,
        iterator = function(_, key)
            local keys, index = xmlKeys(filename, key), 0
            return function()
                index = index + 1
                if keys[index] ~= nil then return index, keys[index] end
            end
        end,
        delete = function() end
    }
end }
getXmlLoads = function() return xmlLoads end
FillType = { UNKNOWN = 0 }
registered = {}
g_fillTypeManager = { getFillTypeIndexByName = function(_, name) return registered[name] end }
local warnings, dialogs = {}, {}
Logging = { warning = function(format, ...) warnings[#warnings + 1] = string.format(format, ...) end }
InfoDialog = { INSTANCE = {}, show = function(text) dialogs[#dialogs + 1] = text end }
g_gui = { visible = false, getIsGuiVisible = function(self) return self.visible end }
g_currentMission = { client = true, getIsClient = function(self) return self.client end }
StoreItemUtil = { getDefaultConfigId = function(item, name)
    return item.configurations[name] or 1
end }
Utils = { getFilename = function(filename, directory) return directory .. filename end }
getWarnings = function() return warnings end
getDialogs = function() return dialogs end
dofile('scripts/items/ADS_Canisters.lua')
""")

fill_types = ET.parse(ROOT / "objects/canister/ads_fillTypes.xml").findall("fillTypes/fillType")
assert len({entry.get("name") for entry in fill_types}) == len(fill_types) == 21
for index, fill_type in enumerate(fill_types, 1):
    lua.globals().registered[fill_type.get("name")] = index

items = lua.table()
for entry in ET.parse(ROOT / "modDesc.xml").findall("storeItems/storeItem"):
    filename = entry.get("xmlFilename")
    root = ET.parse(ROOT / filename).getroot()
    default = 1
    fill_configs = root.findall("fillUnit/fillUnitConfigurations/fillUnitConfiguration")
    for index, config in enumerate(fill_configs, 1):
        if config.get("isDefault") == "true":
            default = index
    item = lua.table_from({"xmlFilename": "/mod/" + filename})
    if fill_configs:
        item.configurations = lua.table_from({"fillUnit": default})
    items[filename] = item
lua.globals().items = items

lua.execute("""
local M = ADS_Canisters
local function item(path) return assert(items[path], path) end
local function missing(path, quality)
    return M.getMissingShopFillTypes(item(path), quality ~= nil and {fillUnit = quality} or {})
end
local buy = 'objects/greaseCartridge/buy_greaseCartridge.xml'
local gun = 'objects/greaseGun/greaseGunItem.xml'
local greaseItems = {buy, 'objects/greaseCartridge/greaseCartridge.xml',
    'objects/greaseCartridge/greaseCartridgeBox5.xml', 'objects/greaseCartridge/greaseCartridgeBox.xml'}

assert(#M.validateRequiredFillTypes() == 0 and #getWarnings() == 0)
for path, entry in pairs(items) do
    for quality = 1, 3 do assert(M.getMissingShopFillTypes(entry, {fillUnit = quality}) == nil, path) end
end
local loads = getXmlLoads()
assert(missing(buy, 2) == nil and getXmlLoads() == loads, 'item XML is cached')

local chainOil = assert(registered.ADS_CHAIN_OIL)
registered.ADS_CHAIN_OIL = nil
for _, name in ipairs({'buy_chainOil', 'chainOil', 'chainOilBox5', 'chainOilBox10', 'leverOiler'}) do
    local refused = missing('objects/chainService/' .. name .. '.xml')
    assert(refused and #refused == 1 and refused[1] == 'ADS_CHAIN_OIL', name)
end
assert(missing(buy) == nil and missing(gun) == nil)
registered.ADS_CHAIN_OIL = chainOil

-- This log's exact failure: all grease types refused, twelve fluids available.
registered.ADS_GREASE_LIZARD = nil
registered.ADS_GREASE_ORIGINAL = nil
registered.ADS_GREASE_PREMIUM = nil
assert(#M.validateRequiredFillTypes() == 3 and #getWarnings() == 1)
assert(getWarnings()[1]:find('ADS_GREASE_ORIGINAL', 1, true))
for _, path in ipairs(greaseItems) do
    for quality = 1, 3 do assert(#missing(path, quality) == 1, path) end
end
for amount = 1, 3 do
    for quality = 1, 3 do
        assert(#M.getMissingShopFillTypes(item(buy), {fillUnit=quality, multipleItemPurchaseAmount=amount}) == 1)
    end
end
assert(#missing(gun) == 3, 'empty gun cannot be loaded with any grease')
assert(missing('objects/canister/multipurchase/buy_motorOil.xml', 2) == nil)
assert(missing('objects/oilDispenser/oilDispenser.xml') == nil)
assert(missing('objects/drumTrolley/drumTrolley.xml') == nil)
assert(missing('objects/battery/battery.xml') == nil)
assert(M.getMissingShopFillTypes({xmlFilename='/otherMod/grease.xml'}, {}) == nil)

-- A warning waits for a local client and a clear screen, then appears once.
M.updateFillTypeWarning(); assert(#getDialogs() == 0)
g_localPlayer = {}; g_currentMission.client = false
M.updateFillTypeWarning(); assert(#getDialogs() == 0)
g_currentMission.client = true; g_gui.visible = true
M.updateFillTypeWarning(); assert(#getDialogs() == 0)
g_gui.visible = false; InfoDialog.INSTANCE = nil
M.updateFillTypeWarning(); assert(#getDialogs() == 0)
InfoDialog.INSTANCE = {}
M.updateFillTypeWarning(); M.updateFillTypeWarning()
assert(#getDialogs() == 1 and getDialogs()[1] == 'ads_missing_fill_types_warning')

-- Client requests stop before confirmation; the same rule rejects server validation.
local calls = 0
local function purchase(_, marker) calls = calls + 1; return marker end
local screen = {storeItem=item(buy), configurations={fillUnit=2}}
assert(M.onShopBuy(screen, purchase, 'ok') == nil and calls == 0)
assert(getDialogs()[2] == 'ads_shop_missing_fill_types')
assert(M.isPurchaseValid(screen, function() return true end) == false)
screen.storeItem = item('objects/battery/battery.xml')
assert(M.onShopBuy(screen, purchase, 'ok') == 'ok' and calls == 1)
assert(M.isPurchaseValid(screen, function() return true end))
assert(not M.isPurchaseValid(screen, function() return false end), 'base validation remains authoritative')
screen.storeItem = item('objects/tractorJack/tractorJack.xml')
screen.configurations = {}
assert(screen.storeItem.configurations == nil, 'jack has no shop configurations')
assert(M.onShopBuy(screen, purchase, 'ok') == 'ok' and calls == 2)
assert(M.isPurchaseValid(screen, function() return true end))

-- Partial registration: allow other qualities and tools with a usable material.
registered.ADS_GREASE_LIZARD = 10; registered.ADS_GREASE_PREMIUM = 12
for _, path in ipairs(greaseItems) do
    assert(missing(path, 1) == nil and missing(path, 3) == nil)
    assert(missing(path, 2)[1] == 'ADS_GREASE_ORIGINAL')
end
assert(missing(buy)[1] == 'ADS_GREASE_ORIGINAL', 'the XML shop default is Original')
assert(missing(gun) == nil, 'an empty tool can use any registered supported material')
registered.ADS_GREASE_ORIGINAL = 11
assert(missing(buy, 2) == nil, 'late registrations are read without a cached refusal')

-- The same protection covers both modern fluid entries and hidden legacy items.
registered.ADS_MOTOR_OIL_ORIGINAL = 0
for _, path in ipairs({'objects/canister/items/motorOil.xml',
    'objects/canister/multipurchase/buy_motorOil.xml', 'objects/oilBarrel/buy_motorOil.xml',
    'objects/oilBarrel/motorOilSmall.xml', 'objects/oilBarrel/motorOil.xml'}) do
    local unavailable = missing(path, 2)
    assert(unavailable ~= nil and unavailable[1] == 'ADS_MOTOR_OIL_ORIGINAL', path)
    assert(missing(path, 1) == nil and missing(path, 3) == nil, path)
end
assert(missing('objects/canister/items/motorOil_original.xml')[1] == 'ADS_MOTOR_OIL_ORIGINAL')
assert(missing('objects/canister/items/motorOil_lizard.xml') == nil)
assert(missing('objects/oilBarrel/buy_uttoOil.xml', 2) == nil)
for amount = 1, 4 do
    assert(M.getMissingShopFillTypes(item('objects/oilBarrel/buy_motorOil.xml'),
        {fillUnit=2, multipleItemPurchaseAmount=amount})[1] == 'ADS_MOTOR_OIL_ORIGINAL')
end

-- Pallet wrappers retain the loose canister's exact material requirement,
-- even though a fixed carrier itself has no bulk fill unit.
for _, size in ipairs({10, 30}) do
    local suffix = size == 30 and '30' or ''
    local shop = item('objects/canister/multipurchase/buy_motorOil' .. suffix .. '.xml')
    for amount = 1, (size == 10 and 8 or 4) do
        local refused = M.getMissingShopFillTypes(shop, {fillUnit=2, multipleItemPurchaseAmount=amount})
        assert(refused ~= nil and refused[1] == 'ADS_MOTOR_OIL_ORIGINAL', 'pallet cannot bypass missing fluid validation')
        assert(M.getMissingShopFillTypes(shop, {fillUnit=1, multipleItemPurchaseAmount=amount}) == nil)
    end
end

M.validateRequiredFillTypes(); M.resetFillTypeAvailability()
local gearOriginal = registered.ADS_GEAR_OIL_ORIGINAL
registered.ADS_GEAR_OIL_ORIGINAL = nil
for _, path in ipairs({'objects/canister/items/gearOil.xml', 'objects/canister/items/gearOil30.xml',
    'objects/canister/multipurchase/buy_gearOil.xml', 'objects/canister/multipurchase/buy_gearOil30.xml',
    'objects/canister/pallets/gearOil10.xml', 'objects/canister/pallets/gearOil30.xml',
    'objects/oilBarrel/buy_gearOil.xml', 'objects/oilBarrel/gearOilSmall.xml', 'objects/oilBarrel/gearOil.xml'}) do
    assert(missing(path, 2)[1] == 'ADS_GEAR_OIL_ORIGINAL', path)
    assert(missing(path, 1) == nil and missing(path, 3) == nil, path)
end
assert(missing('objects/oilDispenser/oilDispenser.xml') == nil)
assert(missing('objects/drumTrolley/drumTrolley.xml') == nil)
assert(missing('objects/oilBarrel/buy_uttoOil.xml', 2) == nil)
registered.ADS_GEAR_OIL_ORIGINAL = gearOriginal
local count = #getDialogs()
M.updateFillTypeWarning(); assert(#getDialogs() == count, 'no stale warning after mission teardown')
registered.ADS_MOTOR_OIL_ORIGINAL = 2
assert(#M.validateRequiredFillTypes() == 0)
M.updateFillTypeWarning(); assert(#getDialogs() == count, 'healthy mission has no warning')
registered.ADS_GREASE_ORIGINAL = nil
M.validateRequiredFillTypes()
registered.ADS_GREASE_ORIGINAL = 11
M.updateFillTypeWarning(); assert(#getDialogs() == count, 'late registration clears a pending warning')

-- Install the actual wrappers, rather than testing only the helper functions.
StoreManager = { loadCategoryFromXML = function() end }
Utils.appendedFunction = function(base, after)
    return function(...) base(...); after(...) end
end
Utils.overwrittenFunction = function(base, wrapper)
    return function(self, ...) return wrapper(self, base, ...) end
end
StoreItemUtil.getCosts = function() end
EconomyManager = { getBuyPrice = function() end }
ShopConfigScreen = { onClickOk = purchase, onYesNoBuy = purchase }
BuyVehicleData = { isValid = function() return true end }
M.installShopHooks()
registered.ADS_GREASE_ORIGINAL = nil
screen.storeItem = item(buy)
calls = 0
ShopConfigScreen.onClickOk(screen, 'ok'); ShopConfigScreen.onYesNoBuy(screen, true)
assert(calls == 0 and not BuyVehicleData.isValid(screen), 'installed client/server hooks block purchase')
screen.configurations.fillUnit = 1
assert(ShopConfigScreen.onClickOk(screen, 'ok') == 'ok' and BuyVehicleData.isValid(screen))
""")
print("ADS_FillTypeAvailabilityTest: PASS")
