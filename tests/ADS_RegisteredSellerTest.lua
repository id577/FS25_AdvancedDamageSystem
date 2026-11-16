-- A mod registered as a seller gets a live UEY listing's rules for its own
-- listings without UEY: any farm may order an inspection of a vehicle it does
-- not own, other work is refused, the ordering farm is the customer, and the
-- access ends as soon as the seller stops listing the vehicle.
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
g_i18n = {getText = function(_, key) return key end}
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end
}
FarmManager = {SPECTATOR_FARM_ID = 0}
g_currentMission = {
    getFarmId = function() return 1 end,
    accessHandler = {canPlayerAccess = function() return true end}
}
-- No UEY: the registered seller is the only source of listings.
g_modIsLoaded = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/ADS_UsedVehicles.lua")

local U, W = ADS_UsedVehicles, ADS_Workshop
local lot = {
    isServer = true, getOwnerFarmId = function() return 0 end,
    getIsADSExcluded = function() return false end,
    spec_AdvancedDamageSystem = {}
}
local other = {
    isServer = true, getOwnerFarmId = function() return 0 end,
    getIsADSExcluded = function() return false end,
    spec_AdvancedDamageSystem = {}
}

-- Registration.
equal(U.registerSeller(nil, function() return true end), false, "a seller needs an id")
equal(U.registerSeller("", function() return true end), false, "a seller needs a non-empty id")
equal(U.registerSeller("auction", nil), false, "a seller needs a listing check")
equal(U.isVehicleForSale(lot), false, "nothing is listed before a seller registers")

local listed = {[lot] = true}
equal(U.registerSeller("auction", function(vehicle) return listed[vehicle] ~= nil end), true, "seller registers")
equal(U.isVehicleForSale(lot), true, "a seller's listing is for sale")
equal(U.isVehicleForSale(other), false, "an unlisted vehicle is not")
equal(U.isVehicleForSale(nil), false, "nil target")

-- A listing answers only a strict true.
equal(U.registerSeller("loose", function() return 1 end), true, "second seller registers")
equal(U.isVehicleForSale(other), false, "a non-boolean answer does not list a vehicle")
equal(U.unregisterSeller("loose"), true, "second seller unregisters")

-- The listing's rules: any real farm may inspect, the ordering farm is the
-- customer and the workshop serves it.
equal(U.canFarmOrderInspection(lot, 3), true, "any farm may order an inspection")
equal(U.canFarmOrderInspection(lot, 0), false, "the spectator farm cannot")
equal(U.canFarmOrderInspection(other, 3), false, "an unlisted vehicle of another farm cannot be inspected")
equal(W.canSubmitAsFarm(lot, AdvancedDamageSystem.WORKSHOP.DEALER, 3), true, "a workshop order is accepted")
equal(W.canSubmitAsFarm(other, AdvancedDamageSystem.WORKSHOP.DEALER, 3), false, "not for an unlisted vehicle")
equal(U.getCustomerFarmId(lot), 1, "the local farm is the customer")
equal(U.runAsCustomer(lot, 3, function() return W.getServiceFarmId(lot) end), 3,
    "a served request names its farm")
equal(W.hasServicePartner(lot, 3), false, "a listing grants no service partnership")

-- Sold: the seller stops listing it and ADS needs no word of the sale.
listed[lot] = nil
equal(U.isVehicleForSale(lot), false, "a sold vehicle is no longer for sale")
equal(U.getCustomerFarmId(lot), nil, "and has no customer")
equal(W.canSubmitAsFarm(lot, AdvancedDamageSystem.WORKSHOP.DEALER, 3), false, "nor inspection access")

-- Replacing and unregistering.
listed[lot] = true
equal(U.registerSeller("auction", function() return false end), true, "a seller can be replaced")
equal(U.isVehicleForSale(lot), false, "the replacement answers")
equal(U.unregisterSeller("auction"), true, "seller unregisters")
equal(U.unregisterSeller("auction"), false, "twice is a no-op")
equal(U.isVehicleForSale(lot), false, "nothing is listed after unregistering")

print("Registered seller: " .. assertions .. " assertions passed")
