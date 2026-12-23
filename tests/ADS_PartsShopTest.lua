-- Catalog, order validation and server purchase of scripts/core/ADS_PartsShop.lua.
-- The part price formula itself is covered by tests/ADS_PartTierTest.lua.
-- Run with: node tmp/lua-check/run-lua.js tests/ADS_PartsShopTest.lua

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

ADS_Config = {SPARE_PARTS_BOX = {
    MAX_ORDER_UNITS = 5,
    CONSUMABLE_PARTS = {
        {id = "oilFilter", nameKey = "ads_ws_consumable_oil_filter"},
        {id = "fuelFilter", nameKey = "ads_ws_consumable_fuel_filter"}
    },
    GRADED_PARTS = {
        {id = "battery", nameKey = "ads_ws_consumable_battery"},
        {id = "airFilter", nameKey = "ads_ws_consumable_air_filter"}
    },
    CONSUMABLE_PART_QUALITIES = {OEM = "ORIGINAL", AFTERMARKET = "LIZARD", PREMIUM = "PREMIUM"}
}}
local inapplicable = {fuelFilter = true}
ADS_Consumables = {isConsumableApplicable = function(_, id) return not inapplicable[id] end}
ADS_VehicleProfile = {
    getConsumableGrade = function(_, id) return id == "battery" and "L" or "S" end,
    normalizeConsumableGrade = function(grade)
        grade = grade ~= nil and string.upper(tostring(grade)) or nil
        return (grade == "S" or grade == "M" or grade == "L") and grade or nil
    end,
    getBrandReliability = function(vehicle, storeItem) return 1, storeItem.maintainability end
}
local GRADED_PRICES = {battery = {L = {LIZARD = 140, ORIGINAL = 250, PREMIUM = 380}, M = {ORIGINAL = 200}}, airFilter = {S = {LIZARD = 25, ORIGINAL = 45, PREMIUM = 70}}}
ADS_Canisters = {getGradedPartPrice = function(id, grade, quality)
    return GRADED_PRICES[id] ~= nil and GRADED_PRICES[id][grade] ~= nil and GRADED_PRICES[id][grade][quality] or nil
end}
local delivered = {}
local newPartSpecs = {
    battery = "objects/battery/battery.xml",
    airFilter = "objects/airFilterBox/airFilterBox.xml"
}
ADS_ConsumablePack = {
    getNewPartSpawnSpec = function(id, grade, quality)
        local filename = newPartSpecs[id]
        if filename == nil or grade == nil or quality == nil then
            return nil
        end
        return filename, {grade = grade, quality = quality}
    end,
    spawnNewPartServer = function(id, grade, quality, options)
        delivered[#delivered + 1] = {id = id, grade = grade, quality = quality, options = options}
        return true
    end
}
local storeSpaceFull = false
local lastReservedSpecs = nil
local reserveCalls = 0
ADS_Utils = {
    getDropPositionBesideVehicle = function() return 1, 2, 3 end,
    reserveStoreDeliveryPlaces = function(specs, deferCommit)
        reserveCalls = reserveCalls + 1
        lastReservedSpecs = specs
        if storeSpaceFull then
            return nil
        end
        local spots = {}
        for i = 1, #specs do
            spots[i] = {10 + i, 20, 30 + i, 1.5}
        end
        if deferCommit == true then
            return spots, function() end
        end
        return spots
    end
}
AdvancedDamageSystem = {PART_TYPES = {
    OEM = "oem", USED = "used", AFTERMARKET = "aftermarket", PREMIUM = "premium"
}}
local PRICE_MULTIPLIERS = {oem = 1, used = 0.35, aftermarket = 0.55, premium = 1.6}
local definitions = {
    {id = "alternator", name = "ads_component_alternator", workshop = {priceRatio = 0.009, usedPartAllowed = true}},
    {id = "engineControlUnit", name = "ads_component_engine_control_unit", workshop = {priceRatio = 0.015}},
    {id = "noWorkshopData", name = "x"},
    {id = "freePart", name = "y", workshop = {priceRatio = 0}}
}
ADS_Components = {
    getApplicableComponents = function() return definitions end,
    getComponentDefinition = function(id)
        for _, definition in ipairs(definitions) do
            if definition.id == id then return definition end
        end
    end,
    -- Configured price of the model: the base price plus the chosen engine.
    getConfiguredVehiclePrice = function(target)
        return 100000 + (target.configurations.motor == 2 and 100000 or 0)
    end
}
local FILTER_PRICES = {LIZARD = 31.4, ORIGINAL = 70.2, PREMIUM = 112.6}
ADS_Maintenance = {getFilterPrice = function(vehicle, id, quality)
    return id == "oilFilter" and FILTER_PRICES[quality] or nil
end, getPartPrice = function(vehicle, componentId, partType)
    for _, definition in ipairs(definitions) do
        if definition.id == componentId then
            local price = vehicle.vehiclePrice or 100000
            return price * definition.workshop.priceRatio * PRICE_MULTIPLIERS[partType] / (vehicle.maintainability or 1) + 0.4
        end
    end
end}
local spawned = {}
local BOX_FILENAMES = {
    oilFilter = "objects/engineOilFilter/engineOilFilter.xml"
}
ADS_SparePartsBox = {
    getSpawnFilename = function(componentId)
        return BOX_FILENAMES[componentId] or "objects/sparePartsBox/sparePartsBox.xml"
    end,
    spawnBox = function(vehicle, componentId, tier, options)
        spawned[#spawned + 1] = {vehicle = vehicle, componentId = componentId, tier = tier, options = options}
        return true
    end
}
local charges = {}
ADS_Workshop = {changeFarmBalance = function(farmId, amount)
    charges[#charges + 1] = {farmId = farmId, amount = amount}
    return true
end}
local farm = {money = 3000}
function farm:getBalance() return self.money end
g_farmManager = {getFarmById = function(_, farmId) return farmId == 1 and farm or nil end}

-- Store items: the model's base configuration has the standard engine,
-- the shop model below the big one.
local storeItems = {
    ["tractor.xml"] = {xmlFilename = "tractor.xml", name = "Tractor", maintainability = 1,
        defaultConfigurationIds = {motor = 1}},
    ["big.xml"] = {xmlFilename = "big.xml", name = "Big", maintainability = 2,
        defaultConfigurationIds = {motor = 2}}
}
g_storeManager = {getItemByXMLFilename = function(_, filename) return storeItems[filename] end}

dofile("scripts/core/ADS_PartsShop.lua")
local M = ADS_PartsShop
local vehicle = {spec_AdvancedDamageSystem = {}, configFileName = "tractor.xml", configurations = {motor = 2}}

-- ==========================================================
--                          CATALOG
-- ==========================================================

local catalog = M.getCatalog(vehicle)
equal(#catalog, 5, "parts without workshop price and unused filters are not sold")
equal(catalog[1].componentId, "battery", "fixed-size parts come first")
equal(catalog[1].grade, "L", "battery in the vehicle's size grade")
equal(catalog[1].prices.OEM, 250, "OEM battery is the Original quality of that grade")
equal(catalog[1].prices.AFTERMARKET, 140, "aftermarket battery is the Lizard quality")
equal(catalog[1].prices.USED, nil, "no used batteries")
equal(catalog[2].componentId, "airFilter", "air filter")
equal(catalog[2].grade, "S", "air filter grade")
equal(catalog[2].prices.PREMIUM, 70, "premium air filter")
equal(catalog[3].componentId, "oilFilter", "boxed filters next")
equal(catalog[3].isConsumable, true, "filter marked as consumable")
equal(catalog[3].grade, nil, "boxed filters have no size grade")
equal(catalog[3].prices.OEM, 70, "OEM filter is the Original quality")
equal(catalog[3].prices.AFTERMARKET, 31, "aftermarket filter is the Lizard quality")
equal(catalog[3].prices.PREMIUM, 113, "premium filter")
equal(catalog[3].prices.USED, nil, "no used filters")
equal(catalog[4].componentId, "alternator", "registry order kept")
equal(catalog[4].grade, nil, "components have no size grade")
equal(catalog[4].prices.OEM, 900, "list price rounded to whole money")
equal(catalog[4].prices.PREMIUM, 1440, "premium price")
equal(catalog[4].prices.USED, nil, "used parts are not sold")
equal(catalog[4].prices.OEM, 900, "priced by the base configuration, not the vehicle's options")
equal(catalog[5].prices.USED, nil, "no used part where not allowed")
inapplicable.airFilter = true
equal(#M.getCatalog(vehicle), 4, "no air filter for a vehicle without one")
inapplicable.airFilter = nil
equal(M.getConsumableQuality("AFTERMARKET"), "LIZARD", "tier to consumable quality")
equal(#M.getCatalog({}), 0, "non-ADS vehicle has no catalog")
equal(#M.getCatalog({spec_AdvancedDamageSystem = {}}), 0, "no catalog without a store item")

-- ==========================================================
--                           ORDER
-- ==========================================================

local total, lines, units = M.quoteOrder(vehicle, {
    {componentId = "alternator", tier = "oem", count = 1},
    {componentId = "engineControlUnit", tier = "AFTERMARKET", count = 2},
    {componentId = "alternator", tier = "OEM", count = 1}
})
equal(total, 900 * 2 + 825 * 2, "order total")
equal(#lines, 2, "same part and tier merged")
equal(lines[1].count, 2, "merged count")
equal(units, 4, "parts count")
equal(select(2, M.quoteOrder(vehicle, {})), M.ERRORS.EMPTY, "empty order rejected")
equal(M.quoteOrder(vehicle, {{componentId = "oilFilter", tier = "AFTERMARKET", count = 3}}), 93, "filters ordered like parts")
equal(select(2, M.quoteOrder(vehicle, {{componentId = "oilFilter", tier = "USED", count = 1}})),
    M.ERRORS.INVALID, "used filter rejected")
equal(select(2, M.quoteOrder(vehicle, {{componentId = "fuelFilter", tier = "OEM", count = 1}})),
    M.ERRORS.INVALID, "filter the vehicle does not use rejected")
equal(select(2, M.quoteOrder(vehicle, {{componentId = "engineControlUnit", tier = "USED", count = 1}})),
    M.ERRORS.INVALID, "unavailable tier rejected")
equal(select(2, M.quoteOrder(vehicle, {{componentId = "noWorkshopData", tier = "OEM", count = 1}})),
    M.ERRORS.INVALID, "part not in catalog rejected")
equal(select(2, M.quoteOrder(vehicle, {{componentId = "alternator", tier = "OEM", count = 0}})),
    M.ERRORS.INVALID, "zero count rejected")
equal(select(2, M.quoteOrder(vehicle, {{componentId = "alternator", tier = "OEM", count = 6}})),
    M.ERRORS.TOO_LARGE, "order limit")

-- ==========================================================
--                          PURCHASE
-- ==========================================================

local order = {{componentId = "alternator", tier = "OEM", count = 2}, {componentId = "engineControlUnit", tier = "PREMIUM", count = 1}}
equal(M.quoteOrder(vehicle, {{componentId = "battery", tier = "PREMIUM", count = 2}}), 760, "batteries ordered like parts")
g_server = nil
equal(select(2, M.purchase(vehicle, order, 1, 4200)), M.ERRORS.SERVER_ONLY, "client cannot buy")
g_server = {}
equal(select(2, M.purchase(vehicle, order, 1, 4000)), M.ERRORS.PRICE_CHANGED, "drifted total refused")
equal(select(2, M.purchase(vehicle, order, 1, 900 * 2 + 2400)), M.ERRORS.INSUFFICIENT_FUNDS, "balance checked")
equal(#charges, 0, "refused orders charge nothing")
equal(#spawned, 0, "refused orders deliver nothing")
farm.money = 10000
local success, count = M.purchase(vehicle, order, 1, 900 * 2 + 2400)
equal(success, true, "order bought")
equal(count, 3, "parts count returned")
equal(#charges, 1, "farm charged once")
equal(charges[1].amount, -(900 * 2 + 2400), "charged the order total")
equal(#spawned, 3, "one box per part")
equal(spawned[1].options.cost, 900, "box carries its unit price")
equal(spawned[3].options.cost, 2400, "premium box carries its price")
equal(spawned[3].tier, "PREMIUM", "box tier")
equal(spawned[1].options.atStore, false, "shop pickup uses pre-reserved coordinates")
equal(spawned[1].options.position[1], 11, "first reserved shop spot x")
equal(spawned[1].options.position[4], 1.5, "reserved shop spot carries rotY")
equal(spawned[1].options.farmId, 1, "boxes belong to the buyer")
equal(#delivered, 0, "parts boxes only for components and filters")
farm.money = 10000
equal(M.purchase(vehicle, {{componentId = "battery", tier = "AFTERMARKET", count = 1}, {componentId = "airFilter", tier = "OEM", count = 1}}, 1, 185), true, "fixed-size parts bought")
equal(#delivered, 2, "one item per fixed-size part")
equal(#spawned, 3, "no parts box for fixed-size parts")
equal(delivered[1].id, "battery", "battery delivered")
equal(delivered[1].grade, "L", "in the vehicle's grade")
equal(delivered[1].quality, "LIZARD", "in the chosen quality")
equal(delivered[1].options.cost, 140, "item carries its unit price")
equal(delivered[1].options.atStore, false, "graded part uses pre-reserved shop coordinates")
equal(delivered[1].options.position[1], 11, "graded part reserved shop spot x")
equal(delivered[2].quality, "ORIGINAL", "OEM air filter is Original")
equal(select(2, M.purchase(vehicle, order, 2, 4200)), M.ERRORS.PAYMENT_FAILED, "unknown farm refused")

do
    local originalManager, originalOwner = g_farmManager, vehicle.getOwnerFarmId
    local originalCharges, originalSpawned = charges, spawned
    charges, spawned = {}, {}
    vehicle.getOwnerFarmId = function() return 1 end
    g_farmManager = {getFarmById = function(_, id)
        equal(id, 2, "check only the partner's funds")
        return {money = 4200}
    end}
    equal(M.purchase(vehicle, order, 2, 4200), true, "partner buys for another farm's vehicle")
    equal(#charges, 1, "one partner payment")
    equal(charges[1].farmId, 2, "partner pays")
    equal(charges[1].amount, -4200, "partner pays full order price")
    equal(#spawned, 3, "all partner parts delivered")
    for _, box in ipairs(spawned) do
        equal(box.options.farmId, 2, "partner owns the delivered box")
    end
    charges, spawned = originalCharges, originalSpawned
    g_farmManager, vehicle.getOwnerFarmId = originalManager, originalOwner
end

-- Pickup at the shop (packaged): the parts arrive in a tri-wall pallet for
-- PACKAGED_FEE per pallet. Like a plain pickup, one shop place per pallet is
-- reserved before charging and a full shop refuses the order; a pallet or
-- part that fails to load is refunded instead of placed elsewhere.
do
    local packed
    local packResult = true
    local reservedPallets
    ADS_TriWallPallet = {getStorageSlotCount = function() return 24 end,
        reserveDeliveryPlaces = function(count)
            reservedPallets = count
            if storeSpaceFull then return nil end
            local spots = {}
            for i = 1, count do spots[i] = {40 + i, 20, 50 + i, 0.5} end
            return spots, function() end
        end,
        deliverPartsServer = function(farmId, parts, spots, onPallet)
            packed = {farmId = farmId, parts = parts, spots = spots, onPallet = onPallet}
            return packResult
        end}
    local reports = {}
    local function onPackaged(units, failedUnits, refund, unpackedUnits)
        reports[#reports + 1] = {units = units, failedUnits = failedUnits, refund = refund,
            unpackedUnits = unpackedUnits}
    end
    local packagedDelivery = {kind = M.DELIVERY.STORE, packaged = true}
    equal(M.getDeliveryFee(packagedDelivery, vehicle, 1, 3), 0, "pickup remains free")
    equal(select(2, M.getOrderFees(packagedDelivery, vehicle, 1, 3)), 10, "packaging fee")
    equal(M.getPackagedFee(24), 10, "one pallet holds 24 parts")
    equal(M.getPackagedFee(25), 20, "fee per pallet")
    farm.money = 10000
    packed = nil
    equal(M.purchase(vehicle, order, 1, 900 * 2 + 2400), true, "pickup order bought")
    equal(packed, nil, "plain pickup is not packed")
    farm.money = 10000
    local before = #spawned
    equal(select(2, M.purchase(vehicle, order, 1, 900 * 2 + 2400, nil, packagedDelivery)), M.ERRORS.PRICE_CHANGED,
        "the packaging fee is part of the total")
    -- Shop full: refused before charging, nothing spawned.
    storeSpaceFull = true
    local chargeCount = #charges
    equal(select(2, M.purchase(vehicle, order, 1, 900 * 2 + 2400 + 10, nil, packagedDelivery, onPackaged)),
        M.ERRORS.STORE_NO_SPACE, "full shop refuses a packaged pickup")
    equal(#charges, chargeCount, "not charged when the shop is full")
    equal(#reports, 0, "no packaged result when refused")
    storeSpaceFull = false
    local bought, boughtUnits, deferred = M.purchase(vehicle, order, 1, 900 * 2 + 2400 + 10, nil,
        packagedDelivery, onPackaged)
    equal(bought, true, "packed order bought")
    equal(boughtUnits, 3, "parts count")
    equal(deferred, true, "the result waits for the pallets")
    equal(reservedPallets, 1, "one shop place reserved for one pallet")
    equal(charges[#charges].amount, -4210, "parts and packaging charged")
    equal(#packed.parts, 3, "one part entry per part")
    equal(packed.farmId, 1, "pallet for the buyer")
    equal(#packed.spots, 1, "one reserved spot per pallet")
    equal(packed.spots[1][1], 41, "the pallet goes on its reserved shop place")
    equal(#reports, 0, "no result before the pallets load")
    chargeCount = #charges
    packed.onPallet(true)
    equal(#reports, 0, "no result before the parts load")
    local stored
    for _, part in ipairs(packed.parts) do
        part.spawn({1, 2, 3}, function(item) stored = item end)
    end
    equal(#spawned, before + 3, "every part spawned at the pallet")
    equal(spawned[#spawned].tier, "PREMIUM", "the right part")
    equal(spawned[#spawned].options.atStore, false, "spawned at the pallet, not a shop place")
    equal(spawned[#spawned].options.position[2], 2, "at the given position")
    for i = before + 1, #spawned do spawned[i].options.callback({id = i}) end
    equal(stored ~= nil, true, "a loaded part is handed to the pallet")
    equal(#charges, chargeCount, "nothing refunded when packed")
    equal(reports[1].failedUnits, 0, "reported packed")
    equal(reports[1].refund, 0, "no refund")
    -- Two pallets; one fails to load: its fee is refunded and its parts are
    -- unpacked onto shop places of their own.
    local bigOrder = {{componentId = "alternator", tier = "OEM", count = 30}}
    local savedMaxUnits = M.getMaxOrderUnits
    M.getMaxOrderUnits = function() return 100 end
    local function buyTwoPallets()
        farm.money = 100000
        reports = {}
        equal(M.purchase(vehicle, bigOrder, 1, 900 * 30 + 20, nil, packagedDelivery, onPackaged), true,
            "two pallets bought")
        equal(reservedPallets, 2, "two shop places reserved")
        equal(#packed.spots, 2, "two spots for two pallets")
        chargeCount = #charges
        before = #spawned
        for i = 1, 24 do packed.parts[i].spawn({0, 0, 0}) end
        for i = before + 1, #spawned do spawned[i].options.callback({id = i}) end
        packed.onPallet(true)
        before = #spawned
    end
    buyTwoPallets()
    for i = 25, 30 do packed.parts[i].unpack() end
    packed.onPallet(false)
    equal(#spawned - before, 6, "the failed pallet's parts are unpacked")
    equal(spawned[before + 1].options.atStore, false, "on a reserved shop place")
    equal(spawned[before + 1].options.position[1], 11, "the place reserveStoreDeliveryPlaces gave")
    equal(#reports, 0, "no result before the unpacked parts load")
    for i = before + 1, #spawned do spawned[i].options.callback({id = i}) end
    equal(#reports, 1, "reported once")
    equal(reports[1].units, 30, "all parts reported")
    equal(reports[1].failedUnits, 0, "every part delivered")
    equal(reports[1].unpackedUnits, 6, "six parts unpacked")
    equal(reports[1].refund, 10, "only the failed pallet's fee refunded")
    -- Same, with the shop full: the unpacked parts are refunded too.
    buyTwoPallets()
    storeSpaceFull = true
    for i = 25, 30 do packed.parts[i].unpack() end
    storeSpaceFull = false
    packed.onPallet(false)
    equal(#spawned, before, "nothing unpacked without a shop place")
    equal(reports[1].failedUnits, 6, "failed parts reported")
    equal(reports[1].refund, 10 + 6 * 900, "pallet fee and its parts refunded")
    equal(#charges - chargeCount, 7, "one refund per failed part and the pallet fee")
    M.getMaxOrderUnits = savedMaxUnits
    -- A part that fails inside a loaded pallet is refunded on its own.
    farm.money = 10000
    reports = {}
    equal(M.purchase(vehicle, order, 1, 900 * 2 + 2400 + 10, nil, packagedDelivery, onPackaged), true, "bought")
    packed.onPallet(true)
    before = #spawned
    for _, part in ipairs(packed.parts) do part.spawn({0, 0, 0}) end
    spawned[before + 1].options.callback(nil)
    spawned[before + 2].options.callback({})
    spawned[before + 3].options.callback({})
    equal(reports[1].failedUnits, 1, "one part failed")
    equal(reports[1].refund, 900, "only that part refunded")
    -- Nothing delivered: everything, packaging fee included, is refunded.
    farm.money = 10000
    packResult = false
    local savedReserve = ADS_Utils.reserveStoreDeliveryPlaces
    ADS_Utils.reserveStoreDeliveryPlaces = function() return nil end
    reports = {}
    chargeCount = #charges
    equal(M.purchase(vehicle, {{componentId = "alternator", tier = "OEM", count = 1}}, 1, 910, nil, packagedDelivery,
        onPackaged), true, "bought, then nothing loads")
    equal(reports[1].failedUnits, 1, "reported failed")
    equal(reports[1].refund, 910, "parts and packaging refunded")
    local refunded = 0
    for i = chargeCount + 2, #charges do refunded = refunded + charges[i].amount end
    equal(refunded, 910, "the whole charge came back")
    ADS_Utils.reserveStoreDeliveryPlaces = savedReserve
    ADS_TriWallPallet = nil
    print("ADS_PartsShop: tri-wall pallet delivery passed")
end

-- ==========================================================
--                        VEHICLE SHOP
-- ==========================================================

local storeItem = storeItems["big.xml"]
local target = M.createModelTarget(storeItem)
equal(target.vehiclePrice, 200000, "model target priced in the base configuration")
equal(target.maintainability, 2, "brand maintainability of the model")
equal(target.configFileName, storeItem.xmlFilename, "boxes name the model")
equal(M.createModelTarget(nil), nil, "no target without a store item")

local preview = {spec_AdvancedDamageSystem = {}}
local shopCatalog = M.getCatalog(preview, target)
equal(#shopCatalog, 5, "the preview lists the parts")
equal(shopCatalog[1].grade, "L", "grades from the preview")
equal(shopCatalog[4].componentId, "alternator", "components after the consumables")
equal(shopCatalog[4].prices.OEM, 900, "the shop target prices the parts")
equal(#M.getCatalog(nil, target), 0, "no list without a preview")

local shopOrder = {
    {componentId = "alternator", tier = "OEM", count = 1},
    {componentId = "battery", tier = "OEM", count = 1, grade = "L"}
}
equal(M.quoteOrder(preview, shopOrder, target), 1150, "client total")
equal(M.quoteOrder(nil, shopOrder, target), 1150, "server total without the preview")
equal(M.quoteOrder(nil, {{componentId = "battery", tier = "OEM", count = 1, grade = "M"}}, target), 200,
    "server takes the size the order names")
equal(select(2, M.quoteOrder(nil, {{componentId = "battery", tier = "OEM", count = 1, grade = "XL"}}, target)),
    M.ERRORS.INVALID, "unknown size refused")
equal(select(2, M.quoteOrder(nil, {{componentId = "battery", tier = "OEM", count = 1}}, target)),
    M.ERRORS.INVALID, "fixed-size part without a size refused")
equal(select(2, M.quoteOrder(nil, {{componentId = "noWorkshopData", tier = "OEM", count = 1}}, target)),
    M.ERRORS.INVALID, "parts without a workshop price are not sold in the shop either")
equal(select(2, M.quoteOrder(nil, {{componentId = "engineControlUnit", tier = "USED", count = 1}}, target)),
    M.ERRORS.INVALID, "tier rules hold in the shop")
equal(select(2, M.quoteOrder(nil, shopOrder)), M.ERRORS.INVALID, "neither vehicle nor shop target")

spawned, delivered, charges = {}, {}, {}
farm.money = 10000
equal(M.purchase(nil, shopOrder, 1, 1150, target), true, "bought from the shop")
equal(charges[1].amount, -1150, "charged the shop total")
equal(spawned[1].vehicle, target, "box for the shop model")
equal(spawned[1].options.position[1], 11, "reserved shop spot for boxed part")
equal(delivered[1].grade, "L", "battery in the ordered size")
equal(delivered[1].options.position[1], 12, "reserved shop spot for second item")
equal(lastReservedSpecs[1].filename, "objects/sparePartsBox/sparePartsBox.xml", "first spec is box XML")
equal(lastReservedSpecs[2].filename, "objects/battery/battery.xml", "second spec is battery XML")
equal(lastReservedSpecs[2].configurations.grade, "L", "graded part spec preserves configuration")

-- Full shop refuses before charging, for both vehicle and shop-target orders.
-- Balance and farm checks precede store reservation, and missing spawn specs report INVALID.
storeSpaceFull = true
farm.money = 100
reserveCalls = 0
spawned, delivered, charges = {}, {}, {}
equal(select(2, M.purchase(vehicle, order, 1, 4200)), M.ERRORS.INSUFFICIENT_FUNDS,
    "insufficient funds takes precedence over full shop")
equal(select(2, M.purchase(vehicle, order, 2, 4200)), M.ERRORS.PAYMENT_FAILED,
    "unknown farm fails before reserving shop spots")
equal(reserveCalls, 0, "balance/farm failures do not reserve shop spots")
farm.money = 10000
equal(select(2, M.purchase(vehicle, order, 1, 4200)), M.ERRORS.STORE_NO_SPACE,
    "full shop refuses vehicle order before charging")
equal(select(2, M.purchase(nil, shopOrder, 1, 1150, target)), M.ERRORS.STORE_NO_SPACE,
    "full shop refuses shop model order before charging")
equal(#charges, 0, "no charge when shop delivery area is full")
equal(#spawned + #delivered, 0, "nothing spawned when shop delivery area is full")
storeSpaceFull = false

do
    local origGetSpawnFilename = ADS_SparePartsBox.getSpawnFilename
    ADS_SparePartsBox.getSpawnFilename = function() return nil end
    reserveCalls = 0
    equal(select(2, M.purchase(vehicle, order, 1, 4200)), M.ERRORS.INVALID,
        "missing spawn spec returns INVALID instead of STORE_NO_SPACE")
    equal(reserveCalls, 0, "invalid spawn spec skips store reservation")
    ADS_SparePartsBox.getSpawnFilename = origGetSpawnFilename
end

-- Partial and complete load failure refunds (including fee when all fail).
do
    spawned, delivered, charges = {}, {}, {}
    farm.money = 10000
    local ok, unitsBought = M.purchase(vehicle, order, 1, 4200)
    equal(ok, true, "order accepted when shop has room")
    equal(unitsBought, 3, "three items started")
    equal(#charges, 1, "initial charge recorded")
    spawned[1].options.callback({})
    spawned[2].options.callback(nil)
    spawned[3].options.callback({})
    equal(#charges, 2, "only the failed part triggers a refund")
    equal(charges[2].amount, 900, "exact unit price refunded for failed part")

    -- Duplicate callback invocation must not double-refund.
    spawned[2].options.callback(nil)
    equal(#charges, 2, "duplicate callback ignored")

    -- Synchronous deliverPart failure refunds immediately and ignores late callback.
    local origSpawnBox = ADS_SparePartsBox.spawnBox
    local syncCount = 0
    ADS_SparePartsBox.spawnBox = function(veh, compId, tier, options)
        syncCount = syncCount + 1
        if syncCount == 1 then
            if options.callback ~= nil then options.callback(nil) end
            return false
        end
        spawned[#spawned + 1] = {vehicle = veh, componentId = compId, tier = tier, options = options}
        return true
    end
    spawned, charges = {}, {}
    local syncOk, syncStarted = M.purchase(vehicle, {{componentId = "alternator", tier = "OEM", count = 2}}, 1, 1800)
    equal(syncOk, true, "purchase starts remaining items")
    equal(syncStarted, 1, "returned count reflects started items after synchronous failure")
    equal(#charges, 2, "synchronous failure refunded once")
    equal(charges[2].amount, 900, "synchronous failure refunds exact unit price")
    spawned[1].options.callback({})
    equal(#charges, 2, "remaining delivered item is not refunded")

    -- Total synchronous failure returns false, INVALID and refunds everything.
    ADS_SparePartsBox.spawnBox = function(veh, compId, tier, options)
        return false
    end
    spawned, charges = {}, {}
    local allFailOk, allFailCode = M.purchase(vehicle, {{componentId = "alternator", tier = "OEM", count = 2}}, 1, 1800)
    equal(allFailOk, false, "all-sync-failed purchase returns false")
    equal(allFailCode, M.ERRORS.INVALID, "all-sync-failed purchase returns INVALID")
    equal(charges[1].amount, -1800, "initial charge recorded before spawns")
    equal(charges[2].amount + charges[3].amount, 1800, "all unit prices refunded on total sync failure")
    ADS_SparePartsBox.spawnBox = origSpawnBox
end

print("ADS_PartsShop: catalog, order and purchase passed")

-- ==========================================================
--                          DELIVERY
-- ==========================================================

;(function()
    CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, ROAD = 8, VEHICLE = 16, DYNAMIC_OBJECT = 32}
    g_terrainNode = "terrain"
    function getTerrainHeightAtWorldPos() return 0 end
    function getWorldTranslation(node) return node.x, node.y, node.z end
    function getWorldRotation() return 0, 0, 0 end
    function localToWorld(node, x, y, z) return node.x + x, node.y + y, node.z + z end
    -- A raised floor (1 m), optionally under a roof. Ray hits may arrive in
    -- any order, and one building collider's AABB spans the empty interior.
    local surfaceHits = {{node = "floor", y = 1, ny = 1}}
    local function reportSurfaceHit(hit, x, y, z, callback, target)
        return target[callback](target, hit.node, x, hit.y, z, y - hit.y,
            0, hit.ny, 0, 0, hit.shapeId)
    end
    function raycastClosest(x, y, z, dx, dy, dz, distance, callback, target)
        local closest = nil
        for _, hit in ipairs(surfaceHits) do
            if hit.y <= y and y - hit.y <= distance and (closest == nil or hit.y > closest.y) then
                closest = hit
            end
        end
        if closest ~= nil then
            reportSurfaceHit(closest, x, y, z, callback, target)
        end
    end
    function raycastAll(x, y, z, dx, dy, dz, distance, callback, target)
        for _, hit in ipairs(surfaceHits) do
            if hit.y <= y and y - hit.y <= distance then
                if reportSurfaceHit(hit, x, y, z, callback, target) == false then
                    break
                end
            end
        end
    end
    local blockedAll = false
    local solidObstacle = nil
    local ceilingY = nil
    local hasTrigger = false
    local savedGetHasTrigger = getHasTrigger
    function getHasTrigger(node) return node == "trigger" end
    function overlapBox(x, y, z, rx, ry, rz, ex, ey, ez, callback, target,
        mask, dynamics, kinematics, statics, exact)
        if hasTrigger and target[callback](target, "trigger") == false then
            return
        end
        if exact ~= true then
            target[callback](target, "building")
        elseif solidObstacle ~= nil then
            target[callback](target, solidObstacle)
        elseif blockedAll or x < 0 then
            target[callback](target, "wall")
        elseif ceilingY ~= nil and y + ey >= ceilingY then
            target[callback](target, "ceiling")
        end
    end
    local workshopNode = {x = 0, y = 1, z = 0}
    local workshopPlaceable = {}
    ADS_OwnWorkshop = {getFarmWorkshops = function(farmId)
        if farmId ~= 1 then return {} end
        return {{placeable = workshopPlaceable, point = {sellTriggerNode = workshopNode}, name = "Barn"}}
    end}
    local options = M.getDeliveryOptions(vehicle, 1)
    equal(#options, 1 + (vehicle.components ~= nil and 1 or 0) + 1, "shop, vehicle when loaded, workshops")
    equal(options[#options].name, "Barn", "workshop named")
    equal(#M.getDeliveryOptions(nil, 2), 1, "shop model of another farm: pickup only")
    ADS_TriWallPallet = {deliverPartsServer = function() return true end}
    local packagedOptions = M.getDeliveryOptions(vehicle, 1)
    equal(#packagedOptions, #options, "packing is independent of the destination")
    equal(#M.getDeliveryOptions(nil, 1), 2, "preview model offers shop and workshop")
    ADS_TriWallPallet = nil

    local delivery = {kind = M.DELIVERY.WORKSHOP, placeable = workshopPlaceable}
    local spots = M.findDeliverySpots(delivery, vehicle, 1, 4)
    equal(#spots, 4, "four free spots")
    equal(spots[1][2], 1.15, "spot on the raised floor")
    for i = 1, #spots do
        equal(spots[i][1] >= 0, true, "blocked spots skipped")
        for j = i + 1, #spots do
            local dx, dz = spots[i][1] - spots[j][1], spots[i][3] - spots[j][3]
            equal(math.sqrt(dx * dx + dz * dz) >= 1.39, true, "spots apart")
        end
    end
    equal(select(2, M.findDeliverySpots(delivery, vehicle, 2, 1)), M.ERRORS.DELIVERY_INVALID,
        "workshop of another farm refused")
    equal(select(2, M.findDeliverySpots(delivery, vehicle, 1, M.DELIVERY_MAX_UNITS + 1)),
        M.ERRORS.DELIVERY_TOO_LARGE, "delivery limit")

    spawned, delivered, charges = {}, {}, {}
    farm.money = 10000
    local deliveryOrder = {{componentId = "alternator", tier = "OEM", count = 2},
        {componentId = "battery", tier = "AFTERMARKET", count = 1}}
    local partsTotal = M.quoteOrder(vehicle, deliveryOrder)
    equal(M.getDeliveryFee({kind = M.DELIVERY.STORE}, vehicle, 1, 3), 0, "pickup is free")
    local fee = M.getDeliveryFee(delivery, vehicle, 1, 3)
    equal(fee, 70, "call-out and handling without a known shop place")
    g_currentMission = {storeSpawnPlaces = {{startX = 2000, startZ = 0}}}
    equal(M.getDeliveryFee(delivery, vehicle, 1, 3), 160, "distance from the shop adds to the fee")
    g_currentMission = nil
    equal(M.getDeliveryFee(delivery, vehicle, 2, 3), nil, "no fee for a workshop of another farm")
    local total = partsTotal + fee
    equal(select(2, M.purchase(vehicle, deliveryOrder, 1, partsTotal, nil, delivery)), M.ERRORS.PRICE_CHANGED,
        "the fee is part of the total")
    equal(M.purchase(vehicle, deliveryOrder, 1, total, nil, delivery), true, "delivered to the workshop")
    equal(charges[1].amount, -total, "parts and delivery charged together")
    equal(spawned[1].options.atStore, false, "not to the shop")
    equal(spawned[1].options.position ~= spawned[2].options.position, true, "each box its own spot")
    equal(delivered[1].options.position[2], 1.15, "battery on the floor")

    -- If every item in a paid delivery fails asynchronously, refund all parts plus fee once.
    spawned[1].options.callback(nil)
    spawned[2].options.callback(nil)
    delivered[1].options.callback(nil)
    local refundSum = 0
    for i = 2, #charges do
        refundSum = refundSum + charges[i].amount
    end
    equal(refundSum, total, "complete courier failure refunds all parts and delivery fee")

    -- Partial courier failure refunds only failed parts, never the courier fee.
    spawned, delivered, charges = {}, {}, {}
    equal(M.purchase(vehicle, deliveryOrder, 1, total, nil, delivery), true, "partial failure order started")
    spawned[1].options.callback({})
    spawned[2].options.callback(nil)
    delivered[1].options.callback(nil)
    local partialRefund = 0
    for i = 2, #charges do
        partialRefund = partialRefund + charges[i].amount
    end
    equal(partialRefund, partsTotal - 900, "partial courier failure refunds failed items only, keeping fee")

    -- Total synchronous courier failure returns false, INVALID and refunds parts plus fee.
    local origSpawnBox = ADS_SparePartsBox.spawnBox
    local origSpawnNew = ADS_ConsumablePack.spawnNewPartServer
    ADS_SparePartsBox.spawnBox = function() return false end
    ADS_ConsumablePack.spawnNewPartServer = function() return false end
    spawned, delivered, charges = {}, {}, {}
    local syncCourierOk, syncCourierErr = M.purchase(vehicle, deliveryOrder, 1, total, nil, delivery)
    equal(syncCourierOk, false, "total synchronous courier failure returns false")
    equal(syncCourierErr, M.ERRORS.INVALID, "total synchronous courier failure returns INVALID")
    local syncCourierRefund = 0
    for i = 2, #charges do
        syncCourierRefund = syncCourierRefund + charges[i].amount
    end
    equal(syncCourierRefund, total, "total synchronous courier failure refunds parts and fee")
    ADS_SparePartsBox.spawnBox = origSpawnBox
    ADS_ConsumablePack.spawnNewPartServer = origSpawnNew

    blockedAll = true
    spawned, delivered, charges = {}, {}, {}
    equal(select(2, M.purchase(vehicle, deliveryOrder, 1, total, nil, delivery)), M.ERRORS.DELIVERY_NO_SPACE,
        "no space refused")
    equal(#charges, 0, "no charge without space")
    equal(#spawned + #delivered, 0, "nothing spawned without space")
    blockedAll = false

    local savedComponents = vehicle.components
    vehicle.components = {{node = {x = 10, y = 0.5, z = 0}}}
    vehicle.size = {width = 3, length = 6}
    spots = M.findDeliverySpots({kind = M.DELIVERY.VEHICLE}, vehicle, 1, 3)
    equal(spots[1][1], 10 + 1.5 + 1.2, "beside the vehicle")

    -- The roof is below the old elevated ray origin, but above the floor.
    -- Empty interior remains usable for both vehicle and workshop delivery.
    surfaceHits = {{node = "roof", y = 3, ny = 1},
        {node = "floor", y = 1, ny = 1}, {node = g_terrainNode, y = 0, ny = 1}}
    ceilingY = 3
    local vehicleDelivery = {kind = M.DELIVERY.VEHICLE}
    spots = M.findDeliverySpots(vehicleDelivery, vehicle, 1, M.DELIVERY_MAX_UNITS)
    equal(#spots, M.DELIVERY_MAX_UNITS, "full delivery fits inside the building")
    for _, spot in ipairs(spots) do
        equal(spot[2], 1.15, "vehicle delivery on the raised floor, not the roof")
    end
    spots = M.findDeliverySpots(delivery, vehicle, 1, 3)
    equal(#spots, 3, "workshop delivery under the roof")
    equal(spots[1][2], 1.15, "workshop delivery on the raised floor")

    local packedSpots, failPallet
    ADS_TriWallPallet = {deliverPartsServer = function(_, parts, places, onPallet)
        packedSpots = places
        if failPallet then return false end
        onPallet(true)
        for _, part in ipairs(parts) do part.spawn(places[1]) end
        return true
    end}
    for _, destination in ipairs({vehicleDelivery, delivery}) do
        local packed = {kind = destination.kind, placeable = destination.placeable, packaged = true}
        local cost = partsTotal + M.getDeliveryFee(destination, vehicle, 1, 3) + 10
        local result
        local function report(_, failed, refund) result = {failed, refund} end
        spawned, delivered, charges = {}, {}, {}
        farm.money = 10000
        equal(select(2, M.purchase(vehicle, deliveryOrder, 1, cost - 10, nil, packed)), M.ERRORS.PRICE_CHANGED,
            "courier order must include packaging")
        equal(M.purchase(vehicle, deliveryOrder, 1, cost, nil, packed, report), true, "packed courier order")
        equal(#packedSpots, 1, "one spot for three packed parts")
        equal(packedSpots[1].courier, true, "courier loading under roof")
        equal(packedSpots[1][2], 1.15, "pallet on raised floor")
        equal(charges[1].amount, -cost, "both fees charged once")
        spawned[1].options.callback({})
        spawned[2].options.callback({})
        delivered[1].options.callback({})
        equal(result[1], 0, "all parts delivered")
        failPallet = true
        equal(M.purchase(vehicle, deliveryOrder, 1, cost, nil, packed, report), true, "failed pallet reported")
        equal(result[1], 3, "no rerouting to shop")
        equal(result[2], cost, "failed courier pallet refunds parts and both fees")
        failPallet = false
        ceilingY = 2.2
        equal(select(2, M.purchase(vehicle, deliveryOrder, 1, cost, nil, packed)), M.ERRORS.DELIVERY_NO_SPACE,
            "ceiling too low for a pallet")
        ceilingY = 3
    end
    local config = ADS_Config.SPARE_PARTS_BOX
    local previousMax = config.MAX_ORDER_UNITS
    config.MAX_ORDER_UNITS = 24
    local bulk = {{componentId = "alternator", tier = "OEM", count = 24}}
    farm.money = 100000
    for _, destination in ipairs({vehicleDelivery, delivery}) do
        bulk[1].count = 7
        equal(select(2, M.purchase(vehicle, bulk, 1, nil, nil, destination)), M.ERRORS.DELIVERY_TOO_LARGE,
            "seven loose parts refused")
        bulk[1].count = 24
        local packed = {kind = destination.kind, placeable = destination.placeable, packaged = true}
        local price = 24 * 900 + M.getDeliveryFee(destination, vehicle, 1, 24) + 10
        spawned = {}
        equal(M.purchase(vehicle, bulk, 1, price, nil, packed), true, "full pallet accepted")
        equal(#packedSpots, 1, "24 parts take one spot")
        equal(#spawned, 24, "all parts loaded")
        for _, part in ipairs(spawned) do part.options.callback({}) end
        bulk[1].count = 25
        equal(select(2, M.purchase(vehicle, bulk, 1, nil, nil, packed)), M.ERRORS.TOO_LARGE,
            "cart cap still applies")
    end
    bulk[1].count = 21
    equal(select(2, M.purchase(vehicle, bulk, 1)), M.ERRORS.DELIVERY_TOO_LARGE, "loose pickup keeps its cap")
    config.MAX_ORDER_UNITS = previousMax
    ADS_TriWallPallet = nil

    -- Triggers, downward-facing ceilings and vertical wall faces cannot
    -- replace the floor. A later terrain hit must not overwrite that floor.
    surfaceHits = {{node = "trigger", y = 1.4, ny = 1},
        {node = "building", shapeId = "trigger", y = 1.35, ny = 1},
        {node = "ceiling", y = 1.3, ny = -1}, {node = "wall", y = 1.2, ny = 0},
        {node = "floor", y = 1, ny = 1}, {node = g_terrainNode, y = 0, ny = 1}}
    hasTrigger = true
    spots = M.findDeliverySpots(delivery, vehicle, 1, 1)
    equal(spots[1][2], 1.15, "non-solid and non-support hits skipped")
    surfaceHits[5], surfaceHits[6] = surfaceHits[6], surfaceHits[5]
    spots = M.findDeliverySpots(delivery, vehicle, 1, 1)
    equal(spots[1][2], 1.15, "floor selection independent of hit order")

    for _, obstacle in ipairs({"wall", "vehicle", "part"}) do
        solidObstacle = obstacle
        spawned, delivered, charges = {}, {}, {}
        equal(select(2, M.purchase(vehicle, deliveryOrder, 1, total, nil, delivery)),
            M.ERRORS.DELIVERY_NO_SPACE, obstacle .. " still blocks delivery")
        equal(#charges, 0, "no charge when blocked by " .. obstacle)
        equal(#spawned + #delivered, 0, "no items spawned when blocked by " .. obstacle)
    end
    solidObstacle = nil
    ceilingY = 1.6
    equal(select(2, M.findDeliverySpots(delivery, vehicle, 1, 1)), M.ERRORS.DELIVERY_NO_SPACE,
        "ceiling too low for the item still blocks delivery")

    hasTrigger, ceilingY = false, nil
    surfaceHits = {{node = "roof", y = 3, ny = 1}}
    spots = M.findDeliverySpots(vehicleDelivery, vehicle, 1, 1)
    equal(spots[1][2], 0.15, "terrain fallback without a supporting surface")
    surfaceHits = {{node = "floor", y = 1, ny = 1}}
    raycastAll = nil
    spots = M.findDeliverySpots(vehicleDelivery, vehicle, 1, 1)
    equal(spots[1][2], 1.15, "closest-ray fallback still uses the nearby floor")
    blockedAll = false
    vehicle.components = savedComponents
    getHasTrigger = savedGetHasTrigger
    ADS_OwnWorkshop, raycastClosest, overlapBox = nil, nil, nil
    print("ADS_PartsShop: delivery passed")
end)()

-- An implement lists and prices its applicable components through the same
-- server catalog. A submitted engine filter can never enter that order.
dofile("scripts/core/ADS_ImplementState.lua")
local implement = {configFileName = "tractor.xml",
    spec_AdvancedDamageSystemImplement = {implementCapabilities = {tillageProfile = "cultivator"}}}
local tine = {id = "cultivatorTines", name = "ads_component_cultivator_tines", workshop = {priceRatio = 0.01}}
definitions[#definitions + 1] = tine
ADS_Components.getApplicableComponents = function(subject)
    assert(subject == implement)
    return {tine}
end
local implementCatalog = M.getCatalog(implement)
equal(#implementCatalog, 1, "an implement only lists its own component")
equal(implementCatalog[1].componentId, "cultivatorTines", "wear part visible in the parts menu")
local order = {{componentId = "cultivatorTines", tier = "OEM", count = 1}}
local total = M.quoteOrder(implement, order)
equal(total, implementCatalog[1].prices.OEM, "server re-quotes the implement part")
equal(M.purchase(implement, order, 1, total), true, "implement part can be purchased")
equal(spawned[#spawned].vehicle, implement, "box belongs to the implement model")
local price, reason = M.quoteOrder(implement, {{componentId = "oilFilter", tier = "OEM", count = 1}})
equal(price, nil, "engine consumable cannot be ordered for the implement")
equal(reason, M.ERRORS.INVALID, "invalid engine part rejected")

-- Every supported implement can order parts, not only tillage tools.
do
    local savedIsSupported = ADS_ImplementState.isSupportedImplement
    local seeder = {configFileName = "drill.xml"}
    ADS_ImplementState.isSupportedImplement = function(v) return v == seeder end
    equal(M.supportsVehicle(seeder), true, "a supported seeder can order parts")
    ADS_ImplementState.isSupportedImplement = savedIsSupported
end

do
    storeItems["mx.xml"] = {xmlFilename = "mx.xml", name = "MX U410", maintainability = 1}
    local loader = {configFileName = "mx.xml",
        spec_AdvancedDamageSystemImplement = {implementCapabilities = {isTractorFrontLoader = true}}}
    local cylinder = {id = "workEquipmentHydraulicCylinders", workshop = {priceRatio = 0.01}}
    local pins = {id = "workEquipmentPinsBushings", workshop = {priceRatio = 0.01}}
    definitions[#definitions + 1], definitions[#definitions + 2] = cylinder, pins
    ADS_Components.getApplicableComponents = function(subject)
        assert(subject == loader)
        return {cylinder, pins}
    end
    local parts = M.getCatalog(loader)
    equal(#parts, 2, "loader catalog lists only its two component types")
    equal(parts[1].componentId, cylinder.id, "loader cylinder is present")
    equal(parts[2].componentId, pins.id, "loader pins and bushings are present")
    local selection = {{componentId = pins.id, tier = "OEM", count = 1}}
    local loaderPrice = M.quoteOrder(loader, selection)
    equal(M.purchase(loader, selection, 1, loaderPrice), true, "loader part can be bought separately")
    equal(spawned[#spawned].vehicle.configFileName, "mx.xml", "box is specific to the loader model")
    loader.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = true
    equal(#M.getCatalog(loader), 0, "an excluded loader has no ADS parts catalog")
    local excludedPrice = M.quoteOrder(loader, selection)
    equal(excludedPrice, nil, "an excluded loader cannot place a vehicle-specific ADS parts order")
end

-- Real ADS_Utils store delivery helpers: validLocation recovery on fallback and
-- atomic reservation of store places without polluting usedStorePlaces on failure.
do
    dofile("scripts/ADS_Utils.lua")
    local placeA = {startX = 100, startY = 0, startZ = 200, width = 3}
    g_currentMission = {
        storeSpawnPlaces = {placeA},
        usedStorePlaces = {[placeA] = 1}
    }
    VehicleLoadingData = {
        new = function()
            local data = {
                isValid = true,
                validLocation = true,
                position = {0, 0, 0},
                rotation = {0, 0, 0},
                configurations = {}
            }
            function data:setFilename(filename)
                self.filename = filename
                self.isValid = filename ~= "bad.xml"
            end
            function data:setConfigurations(configs)
                self.configurations = configs
            end
            function data:setPosition(x, y, z)
                self.position[1], self.position[2], self.position[3] = x, y, z
            end
            function data:setLoadingPlace(places, usedPlaces)
                local used = usedPlaces[places[1]] or 0
                local width = self.filename == "wide.xml" and 1.5 or 1.0
                if used + width > places[1].width then
                    self.validLocation = false
                    return false
                end
                usedPlaces[places[1]] = used + width
                self.position[1] = places[1].startX + used
                self.position[2] = places[1].startY
                self.position[3] = places[1].startZ
                self.rotation[2] = 0.75
                return true
            end
            return data
        end
    }

    -- setStoreDeliveryPlace must restore validLocation = true when setLoadingPlace fails.
    local fallbackProbe = VehicleLoadingData.new()
    fallbackProbe:setFilename("wide.xml")
    fallbackProbe:setLoadingPlace(g_currentMission.storeSpawnPlaces, g_currentMission.usedStorePlaces)
    equal(fallbackProbe.validLocation, true, "first wide item fits")
    local secondWide = VehicleLoadingData.new()
    secondWide:setFilename("wide.xml")
    equal(ADS_Utils.setStoreDeliveryPlace(secondWide), false, "second wide item overflows placeA")
    equal(secondWide.validLocation, true, "setStoreDeliveryPlace restores validLocation for fallback")

    -- Reset usedStorePlaces to 1 used out of 3: 2 small items fit (1+1+1 = 3), 3rd overflows.
    g_currentMission.usedStorePlaces = {[placeA] = 1}
    local failedSpots = ADS_Utils.reserveStoreDeliveryPlaces({
        {filename = "small.xml"},
        {filename = "small.xml"},
        {filename = "small.xml"}
    })
    equal(failedSpots, nil, "overflowing order fails reservation")
    equal(g_currentMission.usedStorePlaces[placeA], 1, "failed reservation leaves existing usedStorePlaces intact")

    local reservedSpots = ADS_Utils.reserveStoreDeliveryPlaces({
        {filename = "small.xml", configurations = {design = 2}},
        {filename = "small.xml"}
    })
    equal(#reservedSpots, 2, "fitting order reserves every spot")
    equal(reservedSpots[1][1], 101, "first spot starts after existing usage")
    equal(reservedSpots[2][1], 102, "second spot advances by first item width")
    equal(reservedSpots[1][4], 0.75, "spot records rotY")
    equal(g_currentMission.usedStorePlaces[placeA], 3, "successful reservation commits usedStorePlaces")

    -- Deferred commit inside M.purchase: if changeFarmBalance returns false, usedStorePlaces stays untouched.
    g_currentMission.usedStorePlaces = {[placeA] = 1}
    local origChangeBalance = ADS_Workshop.changeFarmBalance
    local origGetSpawnFilename = ADS_SparePartsBox.getSpawnFilename
    ADS_Workshop.changeFarmBalance = function() return false end
    ADS_SparePartsBox.getSpawnFilename = function() return "small.xml" end
    farm.money = 10000
    local payOk, payErr = M.purchase(nil, {{componentId = "alternator", tier = "OEM", count = 2}}, 1, 1800, target)
    equal(payOk, false, "failed balance charge refuses purchase")
    equal(payErr, M.ERRORS.PAYMENT_FAILED, "failed balance charge returns PAYMENT_FAILED")
    equal(g_currentMission.usedStorePlaces[placeA], 1, "failed balance charge does not commit store places")
    ADS_Workshop.changeFarmBalance = origChangeBalance
    ADS_SparePartsBox.getSpawnFilename = origGetSpawnFilename
end

