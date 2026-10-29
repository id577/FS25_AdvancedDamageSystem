-- Grease cartridge shop: mod texts the engine reads without the mod
-- environment are copied into the engine i18n table, and the one shop entry
-- prices 1 / 5 / 10 cartridges (ADS_Canisters); the drum pallet shop entry
-- picks the euro or the double pallet by drum count. Run from the mod root.
g_currentModName = "ADS"; g_currentModDirectory = "/"

-- the engine i18n and the mod's own i18n chained to it
local Global = {}; Global.__index = Global
function Global:hasText(k) return self.texts[k] ~= nil end
function Global:getText(k) return self.texts[k] or ("Missing '" .. k .. "'") end
function Global:setText(k, v) self.texts[k] = v end
local engine = setmetatable({ texts = { unit_literShort = "l" } }, Global)
g_i18n = setmetatable({ texts = { ads_unit_gram_short = "г" } }, { __index = engine })
local logged
Logging = { info = function(f, ...) logged = string.format(f, ...) end }
dofile("scripts/items/ADS_Canisters.lua")
assert(engine:getText("ads_unit_gram_short") == "г", "the engine sees the mod unit text")
assert(logged ~= nil)

-- the classic globalI18N link
local engine2 = setmetatable({ texts = {} }, Global)
g_i18n = { texts = { ads_unit_gram_short = "g" }, globalI18N = engine2,
  hasText = function(self, k) return self.texts[k] ~= nil end, getText = function(self, k) return self.texts[k] end }
assert(ADS_Canisters.exposeGlobalTexts() and engine2.texts.ads_unit_gram_short == "g")
-- mod texts not loaded yet: nothing to copy
g_i18n = setmetatable({ texts = {} }, { __index = engine2 }); engine2.texts = {}
assert(ADS_Canisters.exposeGlobalTexts() == false)

-- prices: cartridge price x count, boxes with the box discount
ADS_Config = { MAINTENANCE = { CONSUMABLE_PRICING = {
  GREASE_CARTRIDGES = { LIZARD = 8, ORIGINAL = 14, PREMIUM = 24 }, GREASE_BOX_PRICE_MULTIPLIER = 0.9 } } }
MathUtil = { round = function(v) return math.floor(v + 0.5) end }
local amounts = { { name = "1" }, { name = "5" }, { name = "10" } }
local buy = { xmlFilename = "/objects/greaseCartridge/buy_greaseCartridge.xml",
  configurations = { multipleItemPurchaseAmount = amounts, fillUnit = { {}, {}, {} } } }
local function price(storeItem, amountId, qualityId)
  return ADS_Canisters.getShopPrice(storeItem, { multipleItemPurchaseAmount = amountId, fillUnit = qualityId })
end
assert(price(buy, 1, 2) == 14, "one Original cartridge")
assert(price(buy, 2, 2) == 63, "half box: 5 x 14 x 0.9")
assert(price(buy, 3, 2) == 126, "full box: 10 x 14 x 0.9")
assert(price(buy, 3, 1) == 72 and price(buy, 3, 3) == 216, "box price follows the quality")
-- the spawned items carry the same price as their shop amount
local function item(path) return { xmlFilename = "/objects/greaseCartridge/" .. path } end
assert(ADS_Canisters.getShopPrice(item("greaseCartridge.xml"), { fillUnit = 3 }) == 24)
assert(ADS_Canisters.getShopPrice(item("greaseCartridgeBox5.xml"), { fillUnit = 2 }) == 63)
assert(ADS_Canisters.getShopPrice(item("greaseCartridgeBox.xml"), { fillUnit = 1 }) == 72)

-- one shop entry: the amount configuration picks the spawned item
SpecializationUtil = { hasSpecialization = function() return true end }
dofile("scripts/items/ADS_GreasePurchase.lua")
local items = { "objects/greaseCartridge/greaseCartridge.xml", "objects/greaseCartridge/greaseCartridgeBox5.xml",
  "objects/greaseCartridge/greaseCartridgeBox.xml" }
local xmlFile = {
  iterator = function(_, key)
    local i = 0
    return function() i = i + 1; if items[i] ~= nil then return i, key .. "(" .. (i - 1) .. ")" end end
  end,
  getValue = function(_, key) local i = tonumber(key:match("%((%d+)%)")) + 1; return items[i] end }
Utils = { getFilename = function(name, base) return base .. name end }
for configId, expected in ipairs(items) do
  local purchase = { configurations = { multipleItemPurchaseAmount = configId }, xmlFile = xmlFile, baseDirectory = "/mod/",
    spec_multipleItemPurchase = { itemFilename = "/mod/objects/greaseCartridge/greaseCartridge.xml" } }
  ADS_GreasePurchase.onLoad(purchase)
  assert(purchase.spec_multipleItemPurchase.itemFilename == "/mod/" .. expected, "amount " .. configId)
end

-- drum pallets: buy_<fluid>.xml sells 1-2 drums on the euro pallet and 3-4 on
-- the double pallet; the shop entry and the spawned pallet cost the same
ADS_Canisters.getCanisterPrice = function() return 50 end -- one shop canister
ADS_Config.MAINTENANCE.CONSUMABLE_PRICING.FLUID_CONTAINERS = { DRUM_BULK_PRICE_MULTIPLIER = 1, DRUM_PRICE_STEP = 10 }
local drums = { { name = "1" }, { name = "2" }, { name = "3" }, { name = "4" } }
local barrelItems = { "motorOilSmall.xml", "motorOilSmall.xml", "motorOil.xml", "motorOil.xml" }
for _, fluid in ipairs({ "motorOil", "uttoOil", "coolant" }) do
  local shop = { xmlFilename = "/objects/oilBarrel/buy_" .. fluid .. ".xml", configurations = { multipleItemPurchaseAmount = drums } }
  local small = { xmlFilename = "/objects/oilBarrel/" .. fluid .. "Small.xml",
    configurations = { multipleItemPurchaseAmount = { drums[1], drums[2] } } }
  local double = { xmlFilename = "/objects/oilBarrel/" .. fluid .. ".xml", configurations = { multipleItemPurchaseAmount = drums } }
  for amountId = 1, 4 do
    local configs = { multipleItemPurchaseAmount = amountId, fillUnit = 2 }
    local expected = 1000 * amountId -- 200 l = 20 canisters of 10 l
    assert(ADS_Canisters.getShopPrice(shop, configs) == expected, fluid .. " shop, drums " .. amountId)
    local spawned = amountId <= 2 and small or double
    assert(ADS_Canisters.getShopPrice(spawned, configs) == expected, fluid .. " pallet, drums " .. amountId)
  end
end
items = {}
for i, name in ipairs(barrelItems) do items[i] = "objects/oilBarrel/" .. name end
for configId, expected in ipairs(items) do
  local purchase = { configurations = { multipleItemPurchaseAmount = configId }, xmlFile = xmlFile, baseDirectory = "/mod/",
    spec_multipleItemPurchase = { itemFilename = "/mod/objects/oilBarrel/motorOil.xml" } }
  ADS_GreasePurchase.onLoad(purchase)
  assert(purchase.spec_multipleItemPurchase.itemFilename == "/mod/" .. expected, "drums " .. configId)
end

print("ADS_GreaseShopTest: PASS")
