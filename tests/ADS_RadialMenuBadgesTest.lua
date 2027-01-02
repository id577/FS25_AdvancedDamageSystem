dofile("scripts/ADS_Units.lua")
-- Ground captions and radial menu badges for parts/consumables (tool case, vehicle toolbox,
-- service station locker) and impact wrench component zones.
g_currentModName, g_currentModDirectory = "ADS_TEST", "mods/ADS_TEST/"
math.clamp = function(value, minVal, maxVal)
    return math.max(minVal, math.min(maxVal, value))
end
HandToolHands = {onDraw = function() end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("scripts/items/ADS_ToolCase.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")
g_currentModName, g_currentModDirectory = nil, nil

local storage = ADS_VehicleToolBox
local hud = ADS_ServicePointHud

AdvancedDamageSystem = {
    STATES = {EXCELLENT = "Excellent"},
    PART_TYPES = {
        USED = "ads_spec_part_types_used",
        AFTERMARKET = "ads_spec_part_types_aftermarket",
        OEM = "ads_spec_part_types_oem",
        PREMIUM = "ads_spec_part_types_premium"
    },
    STATUS = {READY = 0}
}

g_i18n = {
    hasText = function(_, key) return key ~= nil end,
    getText = function(_, key)
        local labels = {
            ads_vehicle_toolbox_take = "Take: %s",
            ads_vehicle_toolbox_title = "Tool box: %d / %d",
            ads_vehicle_toolbox_empty_slot = "Empty slot %d of %d",
            ads_inv_note_free = "Free: %d",
            ads_canister_title = "Canister",
            ads_ingame_menu_inv_detail_empty = "Empty",
            ads_ws_consumable_battery = "Battery",
            ads_ws_consumable_air_filter = "Air filter",
            ads_ws_component_status_defect = "Defect",
            ads_wrench_part_used = "Used",
            ads_test_good = "Good",
            ads_vehicle_toolbox_canister = "%s, %s of %s",
            ads_activity_amount_liters = "%s / %s %s", ads_vs_unit_l = "L", ads_unit_ml_short = "ml",
            ads_unit_gal = "gal", ads_unit_fl_oz = "fl oz", ads_unit_oz = "oz",
            ads_storage_grease_cartridge = "Grease Cartridge", ads_storage_chain_oil_bottle = "Chain Oil Bottle",
            ads_storage_no_grease = "No grease", ads_grease_type_lizard = "Universal grease",
            ads_grease_type_original = "Heavy-duty grease (MoS2)", ads_grease_type_premium = "Bearing grease",
            ads_activity_source_grams = "%s %s", ads_unit_gram_short = "g", unit_literShort = "l",
            ads_ws_consumable_motor_oil = "Engine oil",
            ads_ws_quality_lizard = "Lizard",
            ads_ws_quality_original = "Original",
            ads_ws_quality_premium = "Premium",
            ads_grease_badge_lizard = "Universal",
            ads_grease_badge_original = "Heavy-duty",
            ads_grease_badge_premium = "Bearing",
            ads_grease_type_short_lizard = "Univ.",
            ads_grease_type_short_premium = "Bearing",
            ads_spec_part_types_used = "Used",
            ads_spec_part_types_aftermarket = "Aftermarket",
            ads_spec_part_types_oem = "OEM",
            ads_spec_part_types_premium = "Premium",
            ads_tool_case_gun_slot = "Grease gun %d",
            ads_comp_fuel_injectors = "Fuel Injectors",
            ads_comp_starter = "Starter",
            ads_inspection_zone_engine = "Engine",
            ads_wrench_buy_component = "Buy %s",
            ads_wrench_choose_work = "Choose work",
            ads_wrench_tag_premium = "PREM",
            ads_unit_m = "m",
            ads_wrench_tag_aftermarket = "ALT",
            ads_wrench_tag_oem = "OEM",
            ads_wrench_part_new = "New",
            ads_wrench_install_part = "Install",
            ads_wrench_choose_part = "Choose from %d",
            ads_wrench_next_page = "Next page",
            ads_wrench_prev_page = "Previous page",
            ads_parts_button = "Parts",
            ads_wrench_order_cart = "In cart",
            ads_wrench_order_bought = "Bought",
            ads_wrench_order_available = "Available",
            ads_wrench_cart_added = "Added to cart. Open %s to order.",
            ads_wrench_cart_quality_changed = "Quality changed. Open %s to order.",
            button_back = "Back"
        }
        return labels[key] or key
    end,
    formatVolume = function(_, liters) return tostring(liters) .. " L" end,
    formatMoney = function(_, amount) return "$" .. tostring(amount) end
}

-- 1. ADS_Utils.getSizeBadge
local sizeS = ADS_Utils.getSizeBadge("s")
assert(sizeS ~= nil and sizeS.text == "S" and sizeS.color == ADS_Utils.CONSUMABLE_SIZE_BADGES.S.color,
    "getSizeBadge normalizes size grade letter and returns its chip color")
assert(ADS_Utils.getSizeBadge("XL") == nil and ADS_Utils.getSizeBadge(nil) == nil,
    "unknown or nil size grade returns nil")

-- 2. Storage menu options (shared by tool case, vehicle toolbox and service station locker)
fileExists = function() return true end
g_server = {}
g_time = 1000
g_screenWidth, g_screenHeight, g_screenAspectRatio = 1920, 1080, 16 / 9
g_gui = {getIsGuiVisible = function() return false end}
g_cameraManager = {getActiveCamera = function() return 9 end}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
RaycastUtil = {raycastClosest = function() end}
getWorldTranslation = function() return 0, 0, 0 end
getWorldRotation = function() return 0, 0, 0 end
worldToLocal = function() return 0, 0, -2 end
getNearClip = function() return 0.1 end
getParent = function() return 0 end
raycastAll = function() end
entityExists = function() return true end
I3DUtil = {indexToObject = function(_, name, mappings) return mappings[name] end}
ADS_Workshop = {canUseServiceTools = function() return true end}
ADS_ObjectStorage = {getSavegame = function(_, savegame) return savegame end}
ADS_Utils.getDistanceToVehicleBounds = function() return 1.0 end
ADS_Utils.getDropPositionBesideVehicle = function() return 0, 0, 0 end

local function makeItem(id, name, extra)
    local item = {
        uniqueId = tostring(id),
        rootNode = 100 + id,
        getFullName = function() return name end,
        getOwnerFarmId = function() return 1 end
    }
    for k, v in pairs(extra or {}) do item[k] = v end
    return item
end

local airFilter = makeItem(1, "Air filter")
local battery = makeItem(2, "Battery")
local looseFilter = makeItem(3, "Oil filter", {part = {componentId = "oilFilter", tier = "AFTERMARKET"}})
local partsBox = makeItem(4, "Spare parts", {
    part = {componentId = "fuelInjectors", tier = "OEM", vehicleName = "Fendt 728",
        width = 0.3, height = 0.2, length = 0.2}
})
local canister = makeItem(5, "Motor Oil Canister")
local cartridge = makeItem(6, "Grease Cartridge", {
    getFillUnitFillLevel = function() return 400 end,
    getFillUnitFillType = function() return 91 end
})
local loadedGun = makeItem(7, "Grease Gun", {
    configFileName = "objects/greaseGun/greaseGunItem.xml",
    configurations = {baseColor = 2},
    getFillUnitCapacity = function() return 400 end,
    getFillUnitFillLevel = function() return 250 end,
    getFillUnitFillType = function() return 92 end
})
local emptyGun = makeItem(8, "Grease Gun", {
    configFileName = "objects/greaseGun/greaseGunItem.xml",
    configurations = {baseColor = 3},
    getFillUnitCapacity = function() return 400 end,
    getFillUnitFillLevel = function() return 0 end,
    getFillUnitFillType = function() return 92 end
})
local wrenchTool = makeItem(9, "Impact Wrench")

ADS_ConsumablePack = {
    getPartTargetId = function(item) return item == airFilter and "airFilter" or "battery" end,
    isPack = function(item) return item == airFilter or item == battery end,
    isGrippable = function(item) return item == airFilter or item == battery end,
    getPartState = function(item)
        if item == airFilter then return {targetId = "airFilter", grade = "S", quality = "ORIGINAL"} end
        if item == battery then return {targetId = "battery", grade = "L", quality = "PREMIUM"} end
    end
}
ADS_SparePartsBox = {
    isBox = function(item) return item == looseFilter or item == partsBox end,
    isReserved = function() return false end,
    isLooseFilter = function(item) return item == looseFilter end,
    isUsed = function(item) return item.part.isUsed end,
    getState = function(item) return item.part end
}
ADS_Components = {
    getComponentDefinition = function(id)
        if id == "fuelInjectors" then return {id = id, name = "ads_comp_fuel_injectors"} end
        if id == "starterMotor" then return {id = id, name = "ads_comp_starter"} end
    end,
    getComponentState = function(_, id)
        if id == "starterMotor" then return {partType = AdvancedDamageSystem.PART_TYPES.PREMIUM} end
    end
}
g_fillTypeManager = {
    getFillTypeByIndex = function(_, idx)
        if idx == 1 then return {title = "ADS Motor Oil Original"} end
    end,
    getFillTypeNameByIndex = function(_, idx)
        if idx == 91 then return "ADS_GREASE_PREMIUM" end
        if idx == 92 then return "ADS_GREASE_LIZARD" end
        if idx == 93 then return "ADS_GREASE_ORIGINAL" end
    end
}
ADS_Canisters = {
    TITLE_KEY = "ads_canister_title",
    CASE_TOOL_ITEMS = {"impact"},
    CANISTER_CAPACITY_LITERS = 10,
    isCanisterHandTool = function() return false end,
    getCanisterFluid = function(item)
        if item == canister then return 1, 10, 10, {consumableKey = "motorOil", tier = "ORIGINAL"} end
    end,
    isGreaseCartridgeItem = function(item) return item == cartridge end,
    isToolItem = function(item) return item == loadedGun or item == emptyGun or item == wrenchTool end,
    getCaseToolSlot = function(item) return item == wrenchTool and 1 or nil end,
    getToolItemIcon = function() return nil end,
    isParked = function(item) return item.stored == true end,
    isStored = function(item) return item.stored == true end,
    parkStoredServer = function(item) item.stored = true; return true end,
    unparkStoredServer = function(item) item.stored = false; return true end
}
ADS_VehicleProfile = {
    getConsumableGrade = function() return "L" end
}

local tractor = {
    rootNode = 9, isServer = true, spec_AdvancedDamageSystem = {}, spec_motorized = {},
    getOwnerFarmId = function() return 1 end,
    getFullName = function() return "Tractor" end,
    getIsADSExcluded = function() return false end
}
local player = {
    rootNode = 7, farmId = 1, isOwner = true, isControlled = true,
    camera = {isFirstPerson = true},
    getIsInVehicle = function() return false end,
    getLookRay = function() return 0, 1.7, 0, 0, 0, 1 end,
    getAreHandsHoldingObject = function() return false end,
    getHeldHandTool = function() return nil end
}
g_localPlayer = player

-- Test all item badges via ADS_VehicleToolBox.getItemBadges / getMenuOptions
assert(storage.storeItemServer(tractor, 1, airFilter))
assert(storage.storeItemServer(tractor, 2, battery))
assert(storage.storeItemServer(tractor, 3, looseFilter))
assert(storage.storeItemServer(tractor, 4, partsBox))
assert(storage.storeItemServer(tractor, 5, canister))
assert(storage.storeItemServer(tractor, 6, cartridge))
assert(storage.storeItemServer(tractor, 7, loadedGun))
assert(storage.storeItemServer(tractor, 8, emptyGun))

local red, blue = {0.448, 0.007, 0.005}, {0.007, 0.055, 0.342}
local gunStore = {configurations = {baseColor = {
    [2] = {color = red}, [3] = {color = blue},
    [18] = {getColorAndMaterialFromVehicle = function(_, item) return item.configurationData.baseColor[18].color end}
}}}
g_storeManager = {getItemByXMLFilename = function(_, filename)
    if filename == loadedGun.configFileName then return gunStore end
end}
local options = storage.getMenuOptions(tractor, player)
assert(options[1].tagText == "S" and options[2].tagText == "L", "pack tags display the size, not the quality")
assert(options[1].text == "Take: Air filter" and options[1].wheelText == nil)
assert(#options[1].badges == 2 and options[1].badges[1].text == "S" and options[1].badges[2].text == "Original",
    "air filter shows size grade S then Original quality badge")

assert(options[2].text == "Take: Battery" and options[2].wheelText == nil)
assert(#options[2].badges == 2 and options[2].badges[1].text == "L" and options[2].badges[2].text == "Premium",
    "battery shows size grade L then Premium quality badge")

assert(options[3].text == "Take: Oil filter" and options[3].wheelText == nil)
assert(#options[3].badges == 1 and options[3].badges[1].text == "Lizard",
    "loose filter maps AFTERMARKET to consumable Lizard badge")

-- Loose filters carry the same fitment as boxed components, even when
-- stored in another vehicle. Keep unassigned items free of empty brackets.
do
    local original = looseFilter.part
    for _, id in ipairs({"fuelFilter", "oilFilter", "hydraulicOilFilter", "transmissionHydraulicOilFilter"}) do
        looseFilter.part = {componentId = id, vehicleName = "Fendt 720 Vario", tier = "OEM"}
        local option = storage.getMenuOptions(tractor, player)[3]
        assert((option.wheelText or option.text):find("(Fendt 720 Vario)", 1, true), id)
        assert(option.text == "Take: " .. storage.getItemLabel(looseFilter) and #option.badges == 1)
    end
    for _, missing in ipairs({"", "-"}) do
        looseFilter.part.vehicleName = missing
        assert(storage.getMenuOptions(tractor, player)[3].text == "Take: Oil filter")
    end
    looseFilter.part = original
end

assert(options[4].text == "Take: Fuel Injectors (Fendt 728)" and options[4].wheelText == nil)
assert(#options[4].badges == 1 and options[4].badges[1].text == "OEM",
    "spare parts box shows component OEM badge without size")

-- A part belongs to its original target, even in another brand's storage.
do
    local original, probes = looseFilter.part, {}
    local brands = {
        FENDT = {title = "Fendt", image = "data/store/brands/brand_fendt.png"},
        MOD_JD = {title = "John Deere", image = "mods/tractor/brand.dds"},
        MISSING = {title = "John Deere", image = "mods/tractor/missing.dds"},
        LIZARD = {title = "Lizard", image = "data/store/brands/brand_lizard.png"}
    }
    g_brandManager = {getBrandByName = function(_, key) return brands[key] end}
    textureFileExists = function(path)
        probes[path] = (probes[path] or 0) + 1
        return path ~= brands.MISSING.image
    end
    partsBox.part.brandName = "FENDT"
    looseFilter.part = {componentId = "oilFilter", brandName = "MOD_JD", vehicleName = "JOHN DEERE 6R 250", tier = "OEM"}
    local mixed = storage.getMenuOptions(tractor, player)
    assert(mixed[3].brandIcon == brands.MOD_JD.image and mixed[3].modelName == "6R 250"
        and mixed[3].wheelText == "Take: Oil filter" and mixed[3].badges[1].text == "Original")
    assert(mixed[3].text == "Take: Oil filter (JOHN DEERE 6R 250)", "full help label keeps the make")
    assert(mixed[4].brandIcon == brands.FENDT.image and mixed[4].modelName == "728")
    local ground = storage.getGroundCaption(looseFilter)
    assert(ground.title == "Take: Oil filter" and ground.brandIcon == brands.MOD_JD.image
        and ground.detail == "6R 250" and ground.badges[1].text == "Original")
    local states = AdvancedDamageSystem.STATES
    AdvancedDamageSystem.STATES = {GOOD = "ads_test_good"}
    partsBox.part.isUsed, partsBox.part.resource, partsBox.part.defect = true, 0.72, true
    ground = storage.getGroundCaption(partsBox)
    assert(ground.title == "Take: Fuel Injectors" and ground.badges[1].text == "Used"
        and ground.detail == "728 · Good", "unrevealed faults and exact wear stay hidden")
    partsBox.part.defectRevealed = true
    assert(storage.getGroundCaption(partsBox).detail == "728 · Defect")
    partsBox.part.isUsed, partsBox.part.resource, partsBox.part.defect, partsBox.part.defectRevealed = nil, nil, nil, nil
    AdvancedDamageSystem.STATES = states
    for _, i in ipairs({1, 2, 5, 6, 7, 8}) do assert(not mixed[i].brandIcon) end
    for _, key in ipairs({"MISSING", "MISSING", "UNKNOWN", "LIZARD"}) do
        looseFilter.part.brandName = key
        local fallback = storage.getMenuOptions(tractor, player)[3]
        assert(storage.getGroundCaption(looseFilter).detail == "JOHN DEERE 6R 250")
        assert(not fallback.brandIcon and not fallback.modelName and not fallback.wheelText
            and fallback.text == mixed[3].text, "unresolved make preserves the full caption")
    end
    looseFilter.part.brandName, looseFilter.part.vehicleName = "FENDT", "FendtX 720"
    local same = storage.getMenuOptions(tractor, player)
    assert(same[3].modelName == "FendtX 720" and same[3].brandIcon == same[4].brandIcon,
        "same-brand tags remain visible and only whole brand names are removed")
    assert(probes[brands.FENDT.image] == 1 and probes[brands.MISSING.image] == 1)
    looseFilter.part, partsBox.part.brandName = original, nil
    g_brandManager, textureFileExists = nil, nil
end

assert(options[5].text == "Take: Canister — ADS Motor Oil Original, 10 L of 10 L",
    "canister F1 help text stays intact")
assert(options[5].wheelText == "Take: Canister" and options[5].detail == "Engine oil · 10 / 10 L")
assert(options[5].tagText == "10 L" and options[5].tagColor == options[5].badges[1].color)
do
    local gun = storage.getGroundCaption(loadedGun)
    assert(gun.title == "Take: Grease Gun" and gun.paintColor == red and gun.badges[1].text == "UNI")
    assert(gun.detail == "Universal grease · 250 g" and gun.gauge and gun.level == 0.625)
    local empty = storage.getGroundCaption(emptyGun)
    assert(empty.paintColor == blue and not empty.badges and empty.level == 0 and empty.detail == "No grease · 0 g")
    local tube = storage.getGroundCaption(cartridge)
    assert(not tube.paintColor and not tube.gauge and tube.badges[1].text == "BRG")
    local can = storage.getGroundCaption(canister)
    assert(can.title == "Take: Engine oil" and can.detail == "Canister · 10 / 10 L"
        and can.gauge and can.level == 1 and can.badges[1].text == "Original")
    local fluid = ADS_Canisters.getCanisterFluid
    ADS_Canisters.getCanisterFluid = function() return 1, 0, 10, {consumableKey = "motorOil", tier = "ORIGINAL"}, true end
    local zero = storage.getGroundCaption(canister)
    assert(zero.title == "Take: Canister" and zero.detail == "Empty · 0 / 10 L" and not zero.badges and zero.level == 0)
    ADS_Canisters.getCanisterFluid = fluid
end
assert(#options[5].badges == 1 and options[5].badges[1].text == "Original",
    "canister shows Original quality badge")

assert(options[6].text == "Take: Grease Cartridge (Bearing, 400 g)",
    "cartridge F1 help text keeps grease type")
assert(options[6].wheelText == "Take: Grease Cartridge" and options[6].amount == "400 g")
assert(options[6].tagText == "BRG" and options[6].detail == "Bearing grease"
    and not options[6].paintColor and not options[6].tagLevel, "no gun markings on cartridges")
assert(#options[6].badges == 1 and options[6].badges[1].text == "Bearing",
    "cartridge shows grease Bearing badge")

assert(options[7].wheelText == "Take: Grease Gun" and options[7].amount == "250 g")
assert(options[7].tagText == "UNI" and options[7].tagLevel == 0.625 and options[7].paintColor == red)
assert(#options[7].badges == 1 and options[7].badges[1].text == "Universal",
    "loaded grease gun shows grease Universal badge")

assert(not options[8].badges and options[8].tagText == "—" and options[8].paintColor == blue
    and options[8].detail == "No grease" and not options[8].tagLevel, "empty gun keeps only its paint and empty mark")
do
    local oldFill = loadedGun.getFillUnitFillType
    local custom = {0.95, 0.25, 0.75}
    loadedGun.getFillUnitFillType = function() return 93 end
    loadedGun.configurations.baseColor = 18
    loadedGun.configurationData = {baseColor = {[18] = {color = custom}}}
    local heavy = storage.getMenuOptions(tractor, player)[7]
    assert(heavy.paintColor == custom and heavy.tagText == "HD" and heavy.detail == "Heavy-duty grease (MoS2)")
    loadedGun.configurations.baseColor, loadedGun.configurationData, loadedGun.getFillUnitFillType = 2, nil, oldFill

    local slots = storage.getSlots(tractor)
    local bottle = makeItem(10, "Chain Oil Bottle, 500 ml", {
        getFillUnitFillLevel = function() return 200 end, getFillUnitCapacity = function() return 500 end})
    local oiler = makeItem(11, "Lever Oiler", {
        getFillUnitFillLevel = function() return 0 end, getFillUnitCapacity = function() return 300 end})
    ADS_Canisters.isChainOilBottle = function(item) return item == bottle end
    ADS_Canisters.isLeverOilerItem = function(item) return item == oiler end
    slots[1], slots[2] = bottle, oiler
    local getSlots = storage.getSlots
    storage.getSlots = function() return slots, 8 end
    local oil = storage.getMenuOptions(tractor, player)
    assert(oil[1].tagText == "200 ml" and oil[1].detail == "200 / 500 ml" and oil[1].wheelText == "Take: Chain Oil Bottle")
    assert(oil[2].tagText == "0 ml" and oil[2].detail == "0 / 300 ml" and not oil[2].paintColor)
    local system = ADS_Config.HUD.UNIT_SYSTEM
    ADS_Config.HUD.UNIT_SYSTEM = 2
    oil = storage.getMenuOptions(tractor, player)
    assert(oil[1].tagText == "6.76 fl oz" and oil[5].tagText == "2.64 gal" and oil[7].amount == "8.82 oz")
    ADS_Config.HUD.UNIT_SYSTEM = system
    local fluid, probes = ADS_Canisters.getCanisterFluid, 0
    ADS_Canisters.getCanisterFluid = function(item)
        if item == canister then
            probes = probes + 1
            return 1, 0, 10, {consumableKey = "motorOil", tier = "ORIGINAL"}, true
        end
    end
    local empty = storage.getMenuOptions(tractor, player)[5]
    assert(probes == 1 and empty.tagText == "0 L" and not empty.tagColor and not empty.badges
        and empty.detail == "0 / 10 L", "empty canister never advertises the factory fill or quality")
    ADS_Canisters.getCanisterFluid = fluid
    storage.getSlots = getSlots
end
assert(storage.getItemBadges(wrenchTool) == nil,
    "hand tools show no quality or size badges")

-- 3. Tool Case radial menu rendering draws uppercase badge chips with badge colors
local renderedTexts, filledRects, renderedIcons = {}, {}, {}
local metricLayers, brandLayers, swatches = {}, {}, {}
local function hasWarningRim()
    local rim = renderedIcons["servicePointWheelArc.dds"]
    return rim ~= nil and rim.r == 1 and rim.g == 0.46 and rim.b == 0.38
end
-- A localized caption may wrap at any word boundary. Check the complete text in reading order.
local function hasCaption(text)
    if renderedTexts[text] then return true end
    for first, last in text:gmatch("()%s+()") do
        local a, b = renderedTexts[text:sub(1, first - 1)], renderedTexts[text:sub(last)]
        if a and b and a.y > b.y then return true end
    end
    return false
end
local boldState = false
Overlay = {new = function(path)
    return {
        setUVs = function(self, uv) self.uv = uv end,
        setDimension = function(self, width, height) self.width, self.height = width, height end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        setColor = function(self, r, g, b, alpha) self.r, self.g, self.b, self.alpha = r, g, b, alpha end,
        setRotation = function() end,
        render = function(self)
            local name = path:match("[^/]+$")
            renderedIcons[name] = self
            if self.r == red[1] and self.g == red[2] and self.b == red[3] then
                swatches[#swatches + 1] = {x = self.x + self.width / 2, y = self.y + self.height / 2}
            end
            if name == "servicePointMetrics.dds" then
                metricLayers[#metricLayers + 1] = {uv = self.uv, width = self.width, y = self.y, g = self.g}
            elseif name == "brand_fendt.png" then
                assert(path == "data/store/brands/brand_fendt.png", "resolved paths must not get the ADS directory prefix")
                assert(math.abs(self.width * g_screenAspectRatio - 2 * self.height) < 0.00001)
                assert(self.r == 1 and self.g == 1 and self.b == 1, "preserve logo colours")
                brandLayers[#brandLayers + 1] = {x = self.x, y = self.y, width = self.width, height = self.height}
            end
        end
    }
end}
GuiUtils = {getUVs = function(uv) return uv end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0, ALIGN_RIGHT = 2}
getTextWidth = function(size, text) return #tostring(text) * size * 0.5 end
setTextAlignment = function() end
setTextColor = function() end
setTextBold = function(b) boldState = b end
renderText = function(x, y, size, text)
    local previous = renderedTexts[text]
    renderedTexts[text] = {bold = boldState, x = x, y = y, size = size, count = previous and previous.count + 1 or 1}
end
drawFilledRect = function(_, _, _, _, r, g, b, a)
    filledRects[#filledRects + 1] = {r = r, g = g, b = b, a = a}
end
local function hasRectColor(color, opacity)
    for _, rect in ipairs(filledRects) do
        if math.abs(rect.r - color[1]) < 0.001 and math.abs(rect.g - color[2]) < 0.001
            and math.abs(rect.b - color[3]) < 0.001 and (opacity == nil or math.abs(rect.a - opacity) < 0.001) then
            return true
        end
    end
    return false
end

local caseKey = "spec_ADS_TEST.adsToolCase"
local case = {
    [caseKey] = {open = true, progress = 1, guns = {}, latches = {}, point = 5},
    components = {}, rootNode = 8, isServer = true, isClient = true, isAddedToPhysics = true,
    getOwnerFarmId = function() return 1 end
}
storage.reset()
airFilter.stored, canister.stored = false, false
assert(storage.storeItemServer(case, 1, airFilter))
assert(storage.storeItemServer(case, 2, canister))
PlayerInputComponent = {}
player.targeter = {getClosestTargetedNodeFromType = function() return case.rootNode end}
g_currentMission = {getNodeObject = function(_, node) return node == case.rootNode and case or nil end}

local sx, sy = 0.5, 0.5
project = function() return sx, sy, 0.5 end
hud.updateCase(player)
g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
sy = 0.408 -- top sector (slot 1: air filter)
hud.updateCase(player)
renderedTexts, filledRects = {}, {}
hud.draw()
assert(renderedTexts["Take: Air filter"] ~= nil and renderedTexts["Take: Air filter"].bold and not boldState,
    "tool case radial menu renders the item label")
assert(renderedTexts["S"] ~= nil and renderedTexts["S"].bold == true,
    "tool case radial menu renders bold S size badge")
assert(renderedTexts["ORIGINAL"] ~= nil and renderedTexts["ORIGINAL"].bold == true,
    "tool case radial menu renders bold uppercase ORIGINAL quality badge")
assert(hasRectColor(ADS_Utils.CONSUMABLE_SIZE_BADGES.S.color),
    "S size badge draws with the size badge color")
assert(hasRectColor(ADS_Utils.TIER_BADGES.consumable.ORIGINAL.color),
    "ORIGINAL quality badge draws with the consumable Original color")
assert(hasRectColor({0.64, 0.77, 0.074}) and hasRectColor({0.012, 0.015, 0.014}),
    "radial caption uses a lime accent on graphite")

-- Hover slot 2 (canister): clean wheelText + ORIGINAL badge
local angle2 = 2 * math.pi / ADS_ToolCase.getSlotCount()
sx, sy = 0.5 + math.sin(angle2) * 0.092 / g_screenAspectRatio, 0.5 - math.cos(angle2) * 0.092
hud.updateCase(player)
renderedTexts, filledRects = {}, {}
hud.draw()
assert(hasCaption("Take: Canister") and hasCaption("Engine oil · 10 / 10 L") and renderedTexts["10 L"],
    "canister shows the amount on the sector and localized contents below the action")
assert(renderedTexts["ORIGINAL"] ~= nil and renderedTexts["ORIGINAL"].bold == true,
    "canister draws ORIGINAL badge chip in radial menu")
do
    local badge = renderedTexts.ORIGINAL
    assert(renderedTexts["Take: Canister"].bold and renderedTexts["Take: Canister"].size == 0.016)
    assert(renderedTexts["Engine oil · 10 / 10 L"].y < badge.y, "fluid details have a separate line")
    assert(renderedTexts["2/8"] and renderedTexts["2/8"].bold, "case hub counts occupied slots")
    local measure, calls = getTextWidth, 0
    getTextWidth = function(...)
        calls = calls + 1
        return measure(...)
    end
    hud.draw()
    assert(calls == 0, "stationary caption reuses measured lines and badge widths")
    getTextWidth = measure
    sx, sy = 0.5, 0.592
    hud.updateCase(player)
    renderedTexts = {}
    hud.draw()
    assert(hasCaption("Empty slot 5 of 8") and hasCaption("Free: 6"), "vacant slot reports remaining room")
end

-- Paint remains at the inner edge and in the caption, while the code and
-- remaining fill stay on the outer edge even without focus.
do
    loadedGun.stored, cartridge.stored = false, false
    assert(storage.storeItemServer(case, 3, loadedGun))
    assert(storage.storeItemServer(case, 4, cartridge))
    sx, sy = 0.5 + 0.092 / g_screenAspectRatio, 0.5
    g_time = g_time + 1000
    hud.updateCase(player)
    renderedTexts, swatches = {}, {}
    hud.draw()
    assert(renderedTexts.UNI.count == 2 and renderedTexts.BRG.count == 1)
    assert(hasCaption("Universal grease") and renderedTexts["250 g"] and hasCaption("Take: Grease Gun"))
    assert(#swatches == 2 and swatches[1].x > 0.5 and swatches[1].x < sx and swatches[2].y < 0.4,
        "the same red paint appears between icon and hub and beside the caption")
    sx, sy = 0.5 + math.sin(3 * angle2) * 0.092 / g_screenAspectRatio, 0.5 - math.cos(3 * angle2) * 0.092
    hud.updateCase(player)
    renderedTexts, swatches = {}, {}
    hud.draw()
    assert(renderedTexts.UNI.count == 1 and renderedTexts.BRG.count == 2)
    assert(hasCaption("Bearing grease") and renderedTexts["400 g"] and #swatches == 1,
        "cartridge caption never inherits the previous gun's paint")
    g_storeManager = nil
end

-- 4. Impact wrench zone wheel shows component tier badge when known, hides when unscanned
hud.clearCase()
local impactWrench = {}
local knownLevel = 1
ADS_PlayerWorkshop = {
    isImpactWrench = function(tool) return tool == impactWrench end,
    setLocalInspectionWork = function() end
}
ADS_ServicePoints = {
    HAND_KEYS = {"inspection"},
    canInspect = function() return true end,
    canOpenVehicleMenu = function() return true end,
    getInspectionOffset = function() return {0, 1, 0} end,
    getInspectionZoneOffset = function() return {0, 1, 0.5} end,
    getInspectionPointOffset = function() return nil end,
    getInspectionFluidOffset = function() return nil end,
    getFilterOffset = function() return nil end,
    getFilterInteractionOffset = function() return nil end,
    getOffsetPosition = function(_, offset) return offset[1], offset[2], offset[3] end
}
ADS_Maintenance = {
    INSPECTION_LEVELS = {CONSUMABLES = 2, COMPONENTS = 3},
    isServiceTargetRunning = function() return false end,
    getInspectionZones = function()
        return {{id = "engine", definition = {}, components = {{id = "starterMotor", name = "ads_comp_starter"}}}}
    end,
    getInspectionZoneBlock = function() end,
    getWorkOrder = function() return nil end,
    getConfirmedData = function() return {} end,
    getConfirmedComponentCoverage = function() return knownLevel > 0 and {level = knownLevel} or nil end,
    getOpenZoneInspectionScope = function() return {starterMotor = knownLevel >= 2} end
}
ADS_WorkshopDialog = {
    getComponentStatusView = function()
        local color = {0.3, 0.8, 0.3}
        -- The first UTF-8 character contains 0xA0, a space in some Windows locales.
        return {statusId = "normal", text = "Normal", description = "Ресурс", color = color, metrics = {
            {label = "Resource", displayValue = 0.71, value = "71%", color = color},
            {label = "Efficiency", displayValue = 0, value = "0%", color = color},
            {label = "Load", displayValue = 0.23, value = "23%", color = color}
        }}
    end
}
ADS_InspectionDialog = {
    getVisualFindings = function() return {} end
}
ADS_Consumables.FIELD_FILTER_KEYS = {}
tractor.getCurrentStatus = function() return AdvancedDamageSystem.STATUS.READY end
RaycastUtil.raycastClosest = function() return tractor.rootNode end
g_currentMission.getNodeObject = function(_, node) return node == tractor.rootNode and tractor or nil end

local projX, projY = 0.5, 0.5
project = function(_, _, z)
    if z == 0 then return projX, projY end
    return 0.5, 0.5
end
player.getHeldHandTool = function() return impactWrench end
g_time = g_time + 1000
hud.update(player, impactWrench, true)
g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
projY = 0.408 -- top sector of wrench wheel: visual inspection
hud.update(player, impactWrench, true)
hud.startAction(player)

-- Now in wrench zone mode; focus engine zone hub first, then aim at sector 1 (starterMotor)
local zoneY = 0.5
project = function(_, _, z)
    if z == 0.5 then return 0.5, zoneY end
    return 0.9, 0.9
end
g_time = g_time + 1200
hud.update(player, impactWrench, true)
zoneY = 0.408 -- move aim onto sector 1 of the open engine zone wheel
g_time = g_time + 100
hud.update(player, impactWrench, true)
renderedTexts, filledRects = {}, {}
hud.draw()
assert(renderedTexts["PREMIUM"] ~= nil and renderedTexts["PREMIUM"].bold == true,
    "scanned component in wrench zone radial menu shows its PREMIUM tier badge")
assert(hasRectColor(ADS_Utils.TIER_BADGES.component.PREMIUM.color),
    "component tier badge draws with component Premium color")
assert(renderedTexts["Ресурс"], "wrapping a card note preserves complete UTF-8 characters")
assert(renderedIcons["servicePointWheelArc.dds"].r == renderedIcons["servicePointWheelArc.dds"].g,
    "a previous result awaiting a recheck stays neutral")

-- Card readings never exceed the last inspection's coverage.
for level = 1, 3 do
    knownLevel = level
    g_time = g_time + 1200
    hud.update(player, impactWrench, true)
    renderedTexts, renderedIcons, metricLayers = {}, {}, {}
    hud.draw()
    assert(renderedTexts.Resource and renderedTexts.Efficiency and renderedTexts.Load)
    if level >= 2 then
        assert(renderedIcons["servicePointWheelArc.dds"].g == 0.8, "a fresh condition colours the selected sector rim")
    end
    assert((renderedTexts["71%"] ~= nil) == (level >= 2) and (renderedTexts["0%"] ~= nil) == (level >= 2))
    assert((renderedTexts["23%"] ~= nil) == (level == 3), "only full coverage reveals accumulated load")
    local frames, stripes, fills = 0, {}, {}
    for _, layer in ipairs(metricLayers) do
        if layer.uv[2] == 34 then frames = frames + 1
        elseif layer.uv[2] == 66 then stripes[layer.y] = (stripes[layer.y] or 0) + 1
        elseif layer.g == 0.8 then fills[#fills + 1] = layer end
    end
    assert(frames == 15 and stripes[renderedTexts.Resource.y] == (level < 2 and 5 or nil)
        and stripes[renderedTexts.Efficiency.y] == (level < 2 and 5 or nil)
        and stripes[renderedTexts.Load.y] == (level < 3 and 5 or nil),
        "only unavailable readings are striped, a measured zero stays visible")
    if level >= 2 then
        assert(math.abs(fills[4].width / fills[1].width - 0.55) < 1e-9
            and math.abs(fills[4].uv[3] / fills[1].uv[3] - 0.55) < 1e-9,
            "71% crops the fourth segment to 55% without stretching the corners")
    end
end
-- Unscanned component hides its tier badge
knownLevel = 0
g_time = g_time + 1200
hud.update(player, impactWrench, true)
renderedTexts, filledRects = {}, {}
hud.draw()
assert(renderedTexts["PREMIUM"] == nil,
    "unscanned component in wrench zone radial menu does not reveal its tier badge")
do
    local arc = renderedIcons["servicePointWheelArc.dds"]
    assert(arc.r == arc.g and arc.uv[2] < 128, "unscanned rims hide the component condition")
    ADS_Components.isComponentInstalled = function() return false end
    g_time = g_time + 1200
    hud.update(player, impactWrench, true)
    hud.draw()
    assert(renderedIcons["servicePointWheelArc.dds"].uv[2] >= 128, "removed components use a dashed rim")
    ADS_Components.isComponentInstalled = nil
end

local function checkZoneMotion(aimY)
    local duration = ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    local function draw(y, elapsed)
        aimY(y)
        g_time = g_time + elapsed
        hud.update(player, impactWrench, true)
        renderedIcons = {}
        hud.draw()
        local arc = renderedIcons["servicePointWheelArc.dds"]
        if arc ~= nil then return arc.width, arc.alpha end
    end

    draw(0.67, 0)
    assert(draw(0.67, duration) == nil, "the zone wheel is absent after folding")
    assert(draw(0.5, 0) == nil, "the zone wheel opens from the hub")
    local width, alpha = draw(0.5, duration / 2)
    assert(width ~= nil and alpha > 0 and alpha < 0.95, "the opening wheel is partly faded in")
    local reversedWidth, reversedAlpha = draw(0.67, 0)
    assert(reversedWidth == width and reversedAlpha == alpha, "losing focus reverses opening at its current size and alpha")
    local closingWidth, closingAlpha = draw(0.67, duration / 4)
    assert(closingWidth < width and closingAlpha < alpha, "the wheel folds back toward the hub")
    reversedWidth, reversedAlpha = draw(0.5, 0)
    assert(reversedWidth == closingWidth and reversedAlpha == closingAlpha, "reacquiring focus reverses the partial fold")
    local openWidth, openAlpha = draw(0.5, duration)
    assert(openWidth > width and openAlpha == 0.95, "the zone wheel settles at its full radius and opacity")
    assert(draw(0.67, 0) == openWidth, "losing focus starts folding at the full radius")
    assert(draw(0.67, duration) == nil, "the wheel finishes folding within the menu duration")
end

checkZoneMotion(function(y) zoneY = y end)

-- Repair-wheel purchase uses the selected component and the same cart below
-- the vehicle marker, even when there is no physical toolbox on the vehicle.
do
    hud.clear()
    hud.clearCase()
    AdvancedDamageSystem.WORKSHOP = {PLAYER = "player"}
    ADS_Workshop.getContext = function() return {} end
    ADS_PlayerWorkshop.isLocalWorking = function() return false end
    ADS_PlayerWorkshop.getRunningSelfServiceOrder = function() return nil end
    local nearby, scans = false, 0
    ADS_PlayerWorkshop.scanParts = function()
        scans = scans + 1
        return {nearby = nearby}
    end
    ADS_PlayerWorkshop.getAvailableInstallParts = function(target, inventory)
        assert(target == tractor)
        return {starterMotor = inventory.nearby}
    end
    ADS_PlayerWorkshop.getHandWorkOption = function() return {allowed = false, reason = "Missing part"} end
    ADS_Maintenance.PROCEDURE_TYPES = {REPAIR_COMPONENT = "repair", REPLACE_COMPONENT = "replace"}

    local units, opened, guiVisible = 0, 0, false
    local allowAddition, orderState = false, nil
    local audioBefore, sounds = ADS_Audio, {}
    ADS_Audio = {play2D = function(name) sounds[#sounds + 1] = name end}
    local saleOptions = {
        {tier = "OEM", text = "OEM", price = 100},
        {tier = "AFTERMARKET", text = "Aftermarket", price = 123456789},
        {tier = "PREMIUM", text = "Premium", price = 150}
    }
    ADS_PartsDialog = {
        getRepairPurchaseOptions = function(target, id)
            assert(target == tractor and id == "starterMotor")
            return {saleOptions[1], saleOptions[2], saleOptions[3]}
        end,
        addToRepairCart = function(target, id, tier)
            assert(target == tractor and id == "starterMotor")
            if not allowAddition then return false, "Order limit" end
            if tier == "OEM" then return true, nil, true end
            assert(tier == "PREMIUM")
            units = units + 1
            orderState = "cart"
            return true, nil, false
        end,
        getPartOrderState = function(target, id)
            assert(target == tractor and id == "starterMotor")
            return orderState
        end,
        showRepairCart = function(target)
            assert(target == tractor)
            opened, guiVisible = opened + 1, true
            return true
        end
    }
    g_gui.getIsGuiVisible = function() return guiVisible end
    local mainX, mainY, zoneX, zoneY = 0.5, 0.5, 0.8, 0.5
    project = function(_, _, z)
        if z == 0 then return mainX, mainY end
        return zoneX, zoneY
    end
    local function aimAtSector(index, count)
        local angle = (index - 1) * 2 * math.pi / count
        return 0.5 + math.sin(angle) * 0.092 / g_screenAspectRatio, 0.5 - math.cos(angle) * 0.092
    end
    local function update(dt)
        g_time = g_time + (dt or 50)
        hud.update(player, impactWrench, true)
    end

    update(1000)
    mainX, mainY = aimAtSector(4, 6)
    update(ADS_Config.SERVICE_POINTS.MENU_OPEN_MS)
    hud.startAction(player)

    mainX, mainY, zoneX, zoneY = 0.8, 0.5, 0.5, 0.5
    update(1200)
    checkZoneMotion(function(y) zoneY = y end)
    zoneY = 0.5
    update()
    zoneX, zoneY = aimAtSector(1, 1)
    update()
    hud.startAction(player)
    zoneX, zoneY = aimAtSector(3, 4)
    update()
    renderedTexts, filledRects, renderedIcons = {}, {}, {}
    hud.draw()
    assert(renderedTexts["Buy Starter"] ~= nil, "Buy action names the selected component")
    assert(renderedIcons["buyPart.dds"] and not renderedIcons["workshop_cart.dds"],
        "Buy action draws the price tag")
    hud.startAction(player)
    zoneX, zoneY = aimAtSector(4, 4)
    update()
    hud.startAction(player)
    assert(units == 0, "Back from the quality wheel does not add a unit")
    zoneX, zoneY = aimAtSector(3, 4)
    update()
    hud.startAction(player)
    update()
    renderedTexts, filledRects, renderedIcons = {}, {}, {}
    hud.draw()
    for iconName, priceText in pairs({
        ["partQualityOEM.dds"] = "$100",
        ["partQualityAftermarket.dds"] = "$123456789",
        ["partQualityPremium.dds"] = "$150"
    }) do
        local icon, price = renderedIcons[iconName], renderedTexts[priceText]
        assert(icon and price and price.count == 1, "each quality shows its icon and one copy of its price")
        assert(price.y < icon.y and math.abs(price.x - (icon.x + icon.width * 0.5)) < 0.001,
            "each price is centered directly under its icon")
        assert(getTextWidth(price.size, priceText) <= 0.056 / g_screenAspectRatio + 0.0001,
            "long amounts fit the sector")
    end
    local active, idle = renderedIcons["partQualityPremium.dds"], renderedIcons["partQualityOEM.dds"]
    assert(active.r < 0.05 and idle.r > 0.85 and not boldState, "only the selected quality uses dark ink")
    local initialWidth = active.width
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    hud.draw()
    assert(active.width > initialWidth and active.width < initialWidth * 1.1, "focused icon grows gently")
    assert(renderedTexts["Premium"] and not renderedTexts["OEM"] and not renderedTexts["Aftermarket"]
        and not renderedTexts["Used"], "only the aimed quality is named below the wheel")
    hud.startAction(player)
    renderedTexts = {}
    hud.draw()
    assert(renderedTexts["Order limit"] and not hasCaption("Added to cart. Open Parts to order."),
        "a rejected choice shows its reason without a success notice")
    allowAddition = true
    local soundCount = #sounds
    hud.startAction(player)
    assert(units == 1 and opened == 0, "choosing a quality adds to the draft")
    assert(#sounds == soundCount + 1 and sounds[#sounds] == "ui.toolCase.return",
        "a successful addition plays only the storage sound")

    -- The focus fill is opaque. Only the single expanding halo peaks at 65%.
    local pulseColor = {0.64, 0.77, 0.074}
    mainX = 1.1
    update()
    hud.updateCase(player)
    renderedTexts, filledRects, renderedIcons = {}, {}, {}
    hud.draw()
    assert(renderedTexts["Starter  ·  Premium"] and hasCaption("Added to cart. Open Parts to order."),
        "the selection notice names the part, quality and Parts destination")
    local action, notice = renderedTexts["Choose work"], renderedTexts["Starter  ·  Premium"]
    assert(action and math.abs(action.x - notice.x) < 0.001
        and math.abs(action.y - notice.y - 0.046) <= 1 / g_screenHeight,
        "the notice is centered beneath Choose work with the same gap as above it")
    assert(not renderedTexts["Normal"], "the notice replaces the condition card")
    assert(renderedIcons["orderCart.dds"] and not renderedIcons["parts.dds"],
        "an item still in the cart gets the cart icon instead of the purchased box")
    assert(not hasRectColor(pulseColor, 0.65), "Parts does not pulse while its marker is offscreen")
    update(ADS_Config.SERVICE_POINTS.REPAIR_CART_NOTICE_MS)
    hud.updateCase(player)
    renderedTexts, filledRects = {}, {}
    hud.draw()
    assert(not hasCaption("Added to cart. Open Parts to order."), "the selection notice expires")
    assert(renderedTexts["Normal"], "the condition card returns after the notice")
    assert(renderedTexts["IN CART"] and not renderedTexts["BOUGHT"], "the card says the part is in the cart")
    orderState = "bought"
    update(1000)
    renderedTexts, renderedIcons = {}, {}
    hud.draw()
    assert(renderedTexts["BOUGHT"] and not renderedTexts["IN CART"] and renderedIcons["parts.dds"] and not renderedIcons["orderCart.dds"],
        "a bought part keeps the badge and changes the chip")
    nearby = true
    local before = scans
    for _, state in ipairs({"bought", "cart", false}) do
        orderState = state or nil
        update(1000)
        renderedTexts, renderedIcons = {}, {}
        hud.draw()
        assert(renderedTexts["AVAILABLE"] and renderedIcons["repairNodeCheck.dds"]
            and not renderedIcons["parts.dds"] and not renderedIcons["orderCart.dds"], "nearby stock overrides any order badge")
    end
    assert(scans == before + 3, "one scan per refresh across all badges")
    nearby, orderState = false, "bought"
    update(1000)
    renderedTexts, renderedIcons = {}, {}
    hud.draw()
    assert(renderedTexts["BOUGHT"] and not renderedIcons["repairNodeCheck.dds"], "moving away restores purchase")
    orderState = nil
    update(1000)
    renderedTexts, renderedIcons = {}, {}
    hud.draw()
    assert(not renderedTexts["BOUGHT"] and not renderedIcons["parts.dds"], "a fitted part loses its mark")

    mainX, mainY, zoneX, zoneY = 0.5, 0.586, 0.8, 0.5
    update(300)
    hud.updateCase(player)
    assert(hud.getCaseChoice(player) == "Parts", "Parts pill is actionable under the marker")
    renderedIcons = {}
    hud.draw()
    assert(renderedIcons["parts.dds"], "Parts pill draws the parts box")
    local initialSize = renderedTexts["Parts"].size
    assert(renderedTexts["Parts"].bold and not boldState and renderedIcons["parts.dds"].r < 0.05,
        "focused Parts uses a bold title and dark icon without leaking bold state")
    update(ADS_Config.SERVICE_POINTS.REPAIR_CART_PULSE_MS * 0.5)
    hud.updateCase(player)
    filledRects = {}
    hud.draw()
    assert(hasRectColor(pulseColor, 0.65), "Parts pulses when first visible even after the notice expires")
    assert(renderedTexts["Parts"].size > initialSize, "Parts grows on focus")
    update(ADS_Config.SERVICE_POINTS.REPAIR_CART_PULSE_MS)
    hud.updateCase(player)
    filledRects = {}
    hud.draw()
    assert(not hasRectColor(pulseColor, 0.65), "Parts does not keep pulsing")

    mainX, zoneX, zoneY = 1.1, 0.5, 0.5
    update()
    zoneX, zoneY = aimAtSector(1, 1)
    update()
    hud.startAction(player)
    zoneX, zoneY = aimAtSector(3, 4)
    update()
    hud.startAction(player)
    zoneX, zoneY = aimAtSector(1, 4)
    update()
    hud.startAction(player)
    renderedTexts = {}
    hud.draw()
    assert(renderedTexts["Starter  ·  OEM"] and hasCaption("Quality changed. Open Parts to order.")
        and not hasCaption("Added to cart. Open Parts to order."), "a tier change has its own notice")

    mainX, mainY, zoneX, zoneY = 0.5, 0.586, 0.8, 0.5
    update()
    hud.updateCase(player)
    hud.selectCaseChoice(player)
    assert(opened == 1, "cart pill opens the parts dialog")
    update()
    hud.updateCase(player)
    guiVisible = false
    update()
    hud.updateCase(player)
    assert(hud.getCaseChoice(player) == "Parts", "closing the cart resumes repair mode")
    renderedTexts, filledRects = {}, {}
    hud.draw()
    assert(not hasCaption("Quality changed. Open Parts to order.") and not hasRectColor(pulseColor, 0.65),
        "opening the Parts dialog dismisses its feedback")

    -- Drive the actual repair wheel with more boxes than fit the old 15-part limit.
    ADS_Components.isComponentInstalled = function() return false end
    ADS_Maintenance.PROCEDURE_TYPES.INSTALL_COMPONENT = "install"
    local boxes, started, checked = {}, nil, 0
    for i = 1, 18 do
        boxes[i] = {boxId = "box" .. i, tier = i == 1 and "PREMIUM" or i == 18 and "AFTERMARKET" or "OEM",
            resource = 1, distance = i * 0.1, isUsed = i > 15, state = {defectRevealed = i == 18}}
    end
    local durationCalls, priceCalls, seconds, price = 0, 0, 25, 50
    local formatMoney = g_i18n.formatMoney
    g_i18n.formatMoney = function(self, amount, ...)
        if amount == price then priceCalls = priceCalls + 1 end
        return formatMoney(self, amount, ...)
    end
    ADS_PlayerWorkshop.formatRealDuration = function(value)
        durationCalls = durationCalls + 1
        return "0:" .. value
    end
    ADS_PlayerWorkshop.getHandWorkOption = function(target, id, action, report, inventory, descriptor)
        assert(target == tractor and id == "starterMotor" and action == "install")
        checked = checked + 1
        return {allowed = #boxes > 0, realSeconds = seconds, price = price, candidates = boxes,
            descriptor = descriptor or {partBoxId = boxes[1] and boxes[1].boxId}}
    end
    ADS_PlayerWorkshop.startHandWork = function(_, state)
        started = state.descriptor
        return true
    end
    local function aim(index, count, dt)
        zoneX, zoneY = aimAtSector(index, count)
        update(dt or 30)
        renderedTexts, renderedIcons = {}, {}
        hud.draw()
    end
    mainX, zoneX, zoneY = 1.1, 0.5, 0.5
    update(1200)
    aim(1, 1)
    hud.startAction(player)
    aim(1, 3, 150)
    local firstDurationCalls, firstPriceCalls = durationCalls, priceCalls
    assert(hasCaption("Install: 0:25 · $50 · Choose from 18"))
    aim(1, 3)
    assert(durationCalls == firstDurationCalls and priceCalls == firstPriceCalls,
        "stationary work card reuses duration and price formatting")
    hud.startAction(player)
    aim(1, 8, 150)
    assert(renderedTexts["1 / 4"] and renderedTexts["PREM"] and renderedTexts["OEM"]
        and renderedTexts["0.1 m"] and renderedTexts["NEW"] and not renderedTexts["Premium"],
        "first page has short grades, distance and no duplicate quality plaque")
    local pageScans, pageChecks = scans, checked
    aim(4, 8)
    hud.startAction(player)
    for page = 1, 3 do
        aim(6, 8)
        assert(renderedTexts[page .. " / 4"] and renderedTexts["Next page"])
        hud.startAction(player)
    end
    aim(6, 8, ADS_Config.SERVICE_POINTS.MENU_OPEN_MS)
    assert(renderedTexts["Next page"] and hasWarningRim(), "last page marks forward navigation as blocked")
    hud.startAction(player)
    assert(sounds[#sounds] == "ui.radial.denied", "disabled navigation refuses the click")
    aim(3, 8)
    local soundCount = #sounds
    hud.startAction(player)
    assert(#sounds == soundCount and not hasWarningRim(), "a blank sector has no click feedback or warning rim")
    aim(8, 8)
    assert(renderedTexts["4 / 4"] and renderedTexts["ALT"] and renderedTexts["Used"].count == 3
        and renderedTexts["Defect"] and renderedTexts["1.8 m"] and renderedTexts["Install · 0:25"],
        "last partial page keeps used markers and shows the selected box's revealed defect in its card")
    assert(not started and scans == pageScans and checked == pageChecks, "navigation reuses the parts snapshot")
    aim(4, 8)
    hud.startAction(player)
    aim(6, 8)
    assert(renderedTexts["3 / 4"])
    hud.startAction(player)
    aim(1, 8)
    local stock = boxes
    boxes = {stock[1], stock[2], stock[3], stock[4], stock[5]}
    update(1100)
    hud.startAction(player)
    assert(not started, "cannot install a different box before seeing a refreshed layout")
    aim(1, 6)
    assert(not renderedTexts["4 / 4"] and renderedTexts["PREM"], "five boxes fit without paging")
    aim(6, 6)
    hud.startAction(player)
    boxes = {}
    aim(1, 3, 1100)
    hud.startAction(player)
    assert(not started, "no install with empty stock")
    boxes = {stock[1]}
    aim(1, 3, 1100)
    assert(renderedTexts["PREMIUM"] and renderedTexts["0.1 m"] and hasCaption("Install · 0:25 · $50")
        and not renderedTexts["Install"], "single candidate gets the same card directly on the jobs wheel")
    seconds, price = 28, 74
    local priorDurations, priorPrices = durationCalls, priceCalls
    aim(1, 3, 1100)
    assert(hasCaption("Install · 0:28 · $74") and durationCalls == priorDurations + 1 and priceCalls == priorPrices + 1,
        "changed duration and price refresh the stationary install card")
    aim(3, 3)
    hud.startAction(player)
    aim(1, 3)
    hud.startAction(player)
    assert(not started and not renderedTexts["Install"], "closing wheel ignores further clicks")
    boxes = stock
    zoneX, zoneY = 0.5, 0.5
    update(1200)
    aim(1, 1)
    hud.startAction(player)
    aim(1, 3, 150)
    hud.startAction(player)
    for page = 1, 3 do
        aim(6, 8, 150)
        hud.startAction(player)
    end
    aim(8, 8)
    update(1100)
    hud.startAction(player)
    assert(started and started.partBoxId == "box18" and started.partType == AdvancedDamageSystem.PART_TYPES.AFTERMARKET,
        "the exact box and grade from the fourth page reach hand work")
    ADS_Components.isComponentInstalled = nil
    ADS_Audio = audioBefore
    g_i18n.formatMoney = formatMoney
end

-- 5. Vehicle tool box radial menu (drawBoxWheel) renders stored part badges
hud.clear()
player.getHeldHandTool = function() return nil end
ADS_Config.HUD.SHOW_SERVICE_POINTS = true
storage.reset()
partsBox.stored = false
assert(storage.storeItemServer(tractor, 1, partsBox))
local boxX, boxY = 0.5, 0.5
project = function(_, _, z)
    if z == 0 then return boxX, boxY end
    return 0.9, 0.9
end
g_time = g_time + 1000
hud.update(player, nil, true)
g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
-- Select sector 2 ("toolBox") of the bare-hand inspection wheel (6 options)
local boxAngle = 2 * math.pi / 6
boxX = 0.5 + math.sin(boxAngle) * 0.092 / g_screenAspectRatio
boxY = 0.5 - math.cos(boxAngle) * 0.092
hud.update(player, nil, true)
hud.startAction(player)
-- Wait for inspection wheel to fold and box wheel to unfold, then aim at slot 1 (partsBox)
g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * 2
boxX, boxY = 0.5, 0.408
hud.update(player, nil, true)
renderedTexts, filledRects = {}, {}
hud.draw()
assert(hasCaption("Take: Fuel Injectors (Fendt 728)"),
    "vehicle toolbox radial menu renders spare parts box label")
assert(renderedTexts["1/" .. #storage.getMenuOptions(tractor, player)], "vehicle hub counts its own slots")
assert(renderedTexts["OEM"] ~= nil and renderedTexts["OEM"].bold == true,
    "vehicle toolbox radial menu renders bold OEM quality badge")
assert(hasRectColor(ADS_Utils.TIER_BADGES.component.OEM.color),
    "vehicle toolbox OEM badge draws with component OEM color")

-- Refresh the same slot in place, including the transition back to a plain caption.
do
    local brand = {title = "Fendt", image = "data/store/brands/brand_fendt.png"}
    g_brandManager = {getBrandByName = function(_, key) return key == "FENDT" and brand or nil end}
    textureFileExists = function(path) return path == brand.image end
    local function refresh(key)
        partsBox.part.brandName = key
        g_time = g_time + 1000
        hud.update(player, nil, true)
        renderedTexts, brandLayers = {}, {}
        hud.draw()
    end
    refresh("FENDT")
    assert(#brandLayers == 2, "one brand tag and one caption logo")
    local tag, logo = brandLayers[1], brandLayers[2]
    local part = renderedIcons["fuelInjectors.dds"]
    assert(math.abs(tag.x + tag.width * 0.5 - (part.x + part.width * 0.5)) < 0.00001
        and tag.y > part.y + part.height * 0.5, "top tag lies outward along the spoke")
    assert(hasCaption("Take: Fuel Injectors") and renderedTexts.OEM and renderedTexts["728"])
    assert(logo.x + logo.width < renderedTexts["728"].x and renderedTexts["728"].y < renderedTexts.OEM.y)
    local longModel = "728 Vario Profi Plus Special Edition Wide Track"
    partsBox.part.vehicleName = "Fendt " .. longModel
    refresh("FENDT")
    assert(hasCaption(longModel) and not renderedTexts[longModel], "long model wraps beside the brand logo")
    partsBox.part.vehicleName = "Fendt 728"
    refresh(nil)
    assert(#brandLayers == 0 and hasCaption("Take: Fuel Injectors (Fendt 728)"))
    g_brandManager, textureFileExists = nil, nil
end

-- 6. Vehicle and the battery terminals on the main wheel.
do
    ADS_VehicleProfile.hasServiceAir = function(target) return target == tractor end
    local openedHub, blockKey, disconnected, requests = 0, nil, false, 0
    ADS_VehicleHubDialog = {show = function(target) assert(target == tractor); openedHub = openedHub + 1 end}
    ADS_Electrical = {
        hasBatteryTerminals = function(target) return target == tractor end,
        areBatteryTerminalsDisconnected = function() return disconnected end,
        getBatteryTerminalsBlockKey = function() return blockKey end
    }
    ADS_BatteryTerminalsEvent = {send = function(target, value)
        assert(target == tractor and value ~= disconnected)
        disconnected, requests = value, requests + 1
        return true
    end}
    local lastSound
    ADS_Audio = {play2D = function(name) lastSound = name end}
    local function step()
        g_time = g_time + 1000
        hud.update(player, nil, true)
    end
    local function openWheel()
        boxX, boxY = 0.5, 0.5
        step(); step()
    end
    -- Pre-shift, tool box, air gun, mobile service, vehicle info, parts, dismantle, terminals.
    local function aim(index)
        local angle = (index - 1) * 2 * math.pi / 8
        boxX = 0.5 + math.sin(angle) * 0.092 / g_screenAspectRatio
        boxY = 0.5 - math.cos(angle) * 0.092
        step()
    end
    hud.clear()
    openWheel()
    aim(8)
    assert(select(3, hud.getFocus()) == "ads_battery_terminals_disconnect", "the main wheel offers the terminals")
    blockKey = "ads_battery_terminals_remove_external_power"
    step()
    hud.startAction(player)
    assert(requests == 0 and lastSound == "ui.radial.denied", "blocked terminals refuse the click")
    renderedTexts = {}
    hud.draw()
    assert(hasCaption(blockKey), "and show why")
    assert(renderedIcons["batteryTerminalsConnect.dds"].r == 0.62 and hasWarningRim(),
        "the blocked action keeps a muted icon and warning rim on graphite")
    blockKey = nil
    step()
    hud.draw()
    local normalWidth = renderedIcons["batteryTerminalsConnect.dds"].width
    hud.startAction(player)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS / 2
    hud.draw()
    assert(renderedIcons["batteryTerminalsDisconnect.dds"].width < normalWidth, "terminal toggle gives press feedback")
    step()
    assert(requests == 1 and select(3, hud.getFocus()) == "ads_battery_terminals_connect",
        "the wheel stays open and offers to connect them again")
    renderedTexts = {}
    hud.draw()
    assert(hasCaption("ads_battery_terminals_status_disconnected"), "with the new state under the label")
    assert(renderedIcons["batteryTerminalsDisconnect.dds"].width == normalWidth, "press animation settles")

    aim(5)
    assert(select(3, hud.getFocus()) == "ads_ingame_menu_header_vehicle", "all players get Vehicle")
    hud.startAction(player)
    assert(openedHub == 1, "it opens the hub of the machine")
    ADS_Electrical, ADS_BatteryTerminalsEvent = nil, nil
end

print("ADS_RadialMenuBadgesTest: passed")
