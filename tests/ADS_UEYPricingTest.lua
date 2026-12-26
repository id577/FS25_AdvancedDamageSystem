dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_UsedVehicles.lua")

local function noop() end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
log_dbg = noop
AdvancedDamageSystem = {}
g_storeManager = {getItemByXMLFilename = function() return {} end}
StoreItemUtil = {loadSpecsFromXML = noop, getDefaultPrice = function() return 100000 end}
ADS_VehicleProfile = {refresh = noop}
ADS_Components = {getApplicableComponents = function() return {"engine"} end}
ADS_VehicleState = {setTrackedOperatingTime = noop}
ADS_Electrical = {setFullyCharged = function() return false end}
ADS_Maintenance = {resetLogWithBaseline = noop, raiseLifecycleDirtyFlags = noop}
ADS_UsedVehicles.initializeVehicleFromHistory = function() return true, 1 end

local syncedPrice, syncedMinimum
ADS_UEYItemSyncEvent = {sendToClients = function(_, item)
    syncedPrice, syncedMinimum = item.price, item.minPrice
end}

local renderer = {tags = {}}
function renderer.removeTag(vehicle) renderer.tags[vehicle] = nil end
function renderer.addTag(vehicle, item) renderer.tags[vehicle] = item.price end
FS25_UsedEquipmentYards = {PriceTagRenderer = renderer}

local function checkListing(label, isNew, rolls, expectedPrice, expectedMinimum)
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = {},
        getFullName = function() return label end,
        getPrice = function() return 100000 end,
        getSellPrice = function() return 100000 end
    }
    local item = {price = 100000, minPrice = 90000, adsNewListing = isNew}
    renderer.tags[vehicle] = item.price
    local originalRandom = math.random
    math.random = function()
        return assert(table.remove(rolls, 1), label .. " drew an unexpected random number")
    end

    assert(ADS_UsedVehicles.initializeUEYItem(vehicle, item), label .. " did not initialize")
    assert(item.price == expectedPrice and item.minPrice == expectedMinimum, label .. " has incorrect prices")
    assert(syncedPrice == expectedPrice and syncedMinimum == expectedMinimum, label .. " synced incorrect prices")
    assert(renderer.tags[vehicle] == expectedPrice, label .. " has an outdated price plate")
    assert(item.adsNewListing == nil and #rolls == 0, label .. " did not consume its generation state")
    assert(not ADS_UsedVehicles.initializeUEYItem(vehicle, item), label .. " repriced on its next load")
    assert(item.price == expectedPrice and item.minPrice == expectedMinimum, label .. " did not keep its prices")
    math.random = originalRandom
end

checkListing("deal with a minimum price floor", true, {0, 0}, 80000, 80000)
checkListing("deal with room for bargaining", true, {0.039, 0.5}, 87500, 84875)
checkListing("overpriced listing", true, {0.04, 0.5}, 112500, 106875)
checkListing("ordinary generated listing", true, {0.06}, 100000, 90000)
checkListing("existing listing", nil, {}, 100000, 90000)

Event = {}
Class = function(class) return {__index = class} end
InitEventClass = noop
dofile("scripts/events/ADS_UEYItemSyncEvent.lua")

local remoteVehicle = {}
local remoteItem = {price = 100000, minPrice = 90000}
renderer.tags[remoteVehicle] = remoteItem.price
AdvancedDamageSystem.getUEYItem = function(vehicle)
    assert(vehicle == remoteVehicle)
    return remoteItem
end
ADS_UEYItemSyncEvent.run(
    {vehicle = remoteVehicle, price = 87500, minPrice = 84875, age = 0},
    {getIsServer = function() return true end}
)
assert(remoteItem.price == 87500 and remoteItem.minPrice == 84875 and renderer.tags[remoteVehicle] == 87500,
    "remote price plate and bargaining must use the server prices")

local storeItem = {}
local otherStoreItem = {}
g_storeManager.getItemByXMLFilename = function() return storeItem end

-- A used listing exists before the vehicle does. One store item may offer
-- a diesel and an electric motor with different consumer configurations.
storeItem.specs = {year = 2018, fuel = {}}
FillType = {ELECTRICCHARGE = 1}
Motorized = {getSpecValueFuel = function(store, real, configurations, filter, raw)
    assert(store == storeItem and real == nil and filter == FillType.ELECTRICCHARGE and raw)
    if configurations.motor == 2 then return 280 end
end}
local yard = {config = {quality = "AGE_RELATED_ADS"}}
local offer = {
    xmlFilename = "loader.xml", configurations = {motor = 2},
    age = 3, operatingTime = 5000, damage = 0.21, wear = 0.15, price = 86000, minPrice = 79000
}
assert(not ADS_UsedVehicles.applyUEYAgeRelatedProfile(yard, offer))
assert(not offer.adsAgeRelatedProfile and offer.price == 86000 and offer.minPrice == 79000)
assert(offer.age == 3 and offer.operatingTime == 5000 and offer.damage == 0.21 and offer.wear == 0.15)
offer.configurations.motor = 1
assert(ADS_UsedVehicles.applyUEYAgeRelatedProfile(yard, offer) and offer.adsAgeRelatedProfile)
storeItem.specs = nil

local vanillaPrice = function() return 60000 end
Vehicle = {calculateSellPrice = vanillaPrice}
local sellerVehicle = {
    spec_AdvancedDamageSystem = {},
    getIsADSExcluded = function(self) return self.excluded end
}
ADS_Components.getSellPrice = function(vehicle, fallback)
    assert(vehicle == sellerVehicle)
    if vehicle:getIsADSExcluded() then return fallback(vehicle) end
    return 100000
end
NetworkUtil = {getObject = function() return sellerVehicle end}

local yardInventory = {createItemFromVehicle = function(_, _, purchasePrice)
    return {price = math.max(Vehicle.calculateSellPrice(storeItem), math.floor(purchasePrice * 1.01))}
end}
local uey = {
    YardInventory = yardInventory,
    SellBarterDialog = {getBaseValue = function()
        assert(Vehicle.calculateSellPrice(otherStoreItem) == 60000, "unrelated valuations stay vanilla")
        return Vehicle.calculateSellPrice(storeItem)
    end},
    VehicleSoldEvent = {run = function(self, connection)
        if connection:getIsServer() then
            return Vehicle.calculateSellPrice(storeItem)
        end
        if self.cashAmount <= Vehicle.calculateSellPrice(storeItem) * 1.10 then
            return yardInventory:createItemFromVehicle(sellerVehicle, self.cashAmount)
        end
    end}
}
assert(ADS_UsedVehicles.installUEYPlayerSalePricing(uey))
assert(uey.SellBarterDialog.getBaseValue(sellerVehicle) == 100000, "trade-in quote uses ADS")
assert(yardInventory:createItemFromVehicle(sellerVehicle, 95000).price == 100000, "resale uses ADS")
local fromClient = {getIsServer = function() return false end}
assert(uey.VehicleSoldEvent.run({cashAmount = 105000}, fromClient).price == 106050,
    "server accepts an ADS quote and UEY applies its markup")
assert(uey.VehicleSoldEvent.run({cashAmount = 111000}, fromClient) == nil, "server still enforces the price cap")
assert(uey.VehicleSoldEvent.run({}, {getIsServer = function() return true end}) == 60000,
    "received broadcasts do not reprice vehicles")
sellerVehicle.excluded = true
assert(uey.SellBarterDialog.getBaseValue(sellerVehicle) == 60000, "excluded vehicles use vanilla prices")
sellerVehicle.excluded = false

ADS_Components.getSellPrice = function() error("appraisal failed") end
assert(not pcall(uey.SellBarterDialog.getBaseValue, sellerVehicle), "valuation errors propagate")
assert(Vehicle.calculateSellPrice == vanillaPrice, "game formula is restored even after an error")

print("UEY generated and player-sale pricing passed")
