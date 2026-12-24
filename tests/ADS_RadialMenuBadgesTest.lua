-- Radial menu badges for stored parts/consumables (tool case, vehicle toolbox,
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
            ads_canister_title = "Canister",
            ads_vehicle_toolbox_canister = "%s, %s of %s",
            ads_activity_source_grams = "%d g",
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
            ads_parts_button = "Parts",
            ads_wrench_order_cart = "In cart",
            ads_wrench_order_bought = "Bought",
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
    getFillUnitFillLevel = function() return 250 end,
    getFillUnitFillType = function() return 92 end
})
local emptyGun = makeItem(8, "Grease Gun", {
    configFileName = "objects/greaseGun/greaseGunItem.xml",
    getFillUnitFillLevel = function() return 0 end,
    getFillUnitFillType = function() return 92 end
})
local wrenchTool = makeItem(9, "Impact Wrench")

ADS_ConsumablePack = {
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

local options = storage.getMenuOptions(tractor, player)
assert(options[1].text == "Take: Air filter" and options[1].wheelText == nil)
assert(#options[1].badges == 2 and options[1].badges[1].text == "S" and options[1].badges[2].text == "Original",
    "air filter shows size grade S then Original quality badge")

assert(options[2].text == "Take: Battery" and options[2].wheelText == nil)
assert(#options[2].badges == 2 and options[2].badges[1].text == "L" and options[2].badges[2].text == "Premium",
    "battery shows size grade L then Premium quality badge")

assert(options[3].text == "Take: Oil filter" and options[3].wheelText == nil)
assert(#options[3].badges == 1 and options[3].badges[1].text == "Lizard",
    "loose filter maps AFTERMARKET to consumable Lizard badge")

assert(options[4].text == "Take: Fuel Injectors (Fendt 728)" and options[4].wheelText == nil)
assert(#options[4].badges == 1 and options[4].badges[1].text == "OEM",
    "spare parts box shows component OEM badge without size")

assert(options[5].text == "Take: Canister — ADS Motor Oil Original, 10 L of 10 L",
    "canister F1 help text stays intact")
assert(options[5].wheelText == "Take: Canister — Engine oil, 10 L of 10 L",
    "canister radial menu text uses clean localized fluid name")
assert(#options[5].badges == 1 and options[5].badges[1].text == "Original",
    "canister shows Original quality badge")

assert(options[6].text == "Take: Grease Cartridge (Bearing, 400 g)",
    "cartridge F1 help text keeps grease type")
assert(options[6].wheelText == "Take: Grease Cartridge (400 g)",
    "cartridge radial menu text drops duplicate grease type")
assert(#options[6].badges == 1 and options[6].badges[1].text == "Bearing",
    "cartridge shows grease Bearing badge")

assert(options[7].wheelText == "Take: Grease Gun (250 g)")
assert(#options[7].badges == 1 and options[7].badges[1].text == "Universal",
    "loaded grease gun shows grease Universal badge")

assert(options[8].badges == nil and options[8].wheelText == nil,
    "empty grease gun shows no badge")
assert(storage.getItemBadges(wrenchTool) == nil,
    "hand tools show no quality or size badges")

-- 3. Tool Case radial menu rendering draws uppercase badge chips with badge colors
local renderedTexts, filledRects, renderedIcons = {}, {}, {}
local boldState = false
Overlay = {new = function(path)
    return {
        setUVs = function() end,
        setDimension = function(self, width) self.width = width end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        setColor = function() end, setRotation = function() end,
        render = function(self) renderedIcons[path:match("[^/]+$")] = self end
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
local function hasRectColor(color)
    for _, rect in ipairs(filledRects) do
        if math.abs(rect.r - color[1]) < 0.001 and math.abs(rect.g - color[2]) < 0.001
            and math.abs(rect.b - color[3]) < 0.001 then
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
assert(renderedTexts["Take: Air filter"] ~= nil and renderedTexts["Take: Air filter"].bold == false,
    "tool case radial menu renders the item label")
assert(renderedTexts["S"] ~= nil and renderedTexts["S"].bold == true,
    "tool case radial menu renders bold S size badge")
assert(renderedTexts["ORIGINAL"] ~= nil and renderedTexts["ORIGINAL"].bold == true,
    "tool case radial menu renders bold uppercase ORIGINAL quality badge")
assert(hasRectColor(ADS_Utils.CONSUMABLE_SIZE_BADGES.S.color),
    "S size badge draws with the size badge color")
assert(hasRectColor(ADS_Utils.TIER_BADGES.consumable.ORIGINAL.color),
    "ORIGINAL quality badge draws with the consumable Original color")
assert(hasRectColor({0.24, 0.23, 0.18}) and hasRectColor({0.016, 0.015, 0.011}),
    "radial menu caption uses the rounded-rectangle inspection card border and fill")

-- Hover slot 2 (canister): clean wheelText + ORIGINAL badge
local angle2 = 2 * math.pi / ADS_ToolCase.getSlotCount()
sx, sy = 0.5 + math.sin(angle2) * 0.092 / g_screenAspectRatio, 0.5 - math.cos(angle2) * 0.092
hud.updateCase(player)
renderedTexts, filledRects = {}, {}
hud.draw()
assert(renderedTexts["Take: Canister — Engine oil, 10 L of 10 L"] ~= nil,
    "canister uses clean wheelText without duplicate tier in radial menu")
assert(renderedTexts["ORIGINAL"] ~= nil and renderedTexts["ORIGINAL"].bold == true,
    "canister draws ORIGINAL badge chip in radial menu")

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
    getOpenZoneInspectionScope = function() return nil end
}
ADS_WorkshopDialog = {
    getComponentStatusView = function()
        return {statusId = "normal", text = "Normal", color = {0.3, 0.8, 0.3}, metrics = {}}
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

-- Unscanned component hides its tier badge
knownLevel = 0
g_time = g_time + 1200
hud.update(player, impactWrench, true)
renderedTexts, filledRects = {}, {}
hud.draw()
assert(renderedTexts["PREMIUM"] == nil,
    "unscanned component in wrench zone radial menu does not reveal its tier badge")

-- Repair-wheel purchase uses the selected component and the same cart below
-- the vehicle marker, even when there is no physical toolbox on the vehicle.
do
    hud.clear()
    hud.clearCase()
    AdvancedDamageSystem.WORKSHOP = {PLAYER = "player"}
    ADS_Workshop.getContext = function() return {} end
    ADS_PlayerWorkshop.isLocalWorking = function() return false end
    ADS_PlayerWorkshop.getRunningSelfServiceOrder = function() return nil end
    ADS_PlayerWorkshop.scanParts = function() return {} end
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
    assert(renderedTexts["Premium"] and not renderedTexts["OEM"] and not renderedTexts["Aftermarket"]
        and not renderedTexts["Used"], "only the aimed quality is named below the wheel")
    hud.startAction(player)
    renderedTexts = {}
    hud.draw()
    assert(renderedTexts["Order limit"] and not renderedTexts["Added to cart. Open Parts to order."],
        "a rejected choice shows its reason without a success notice")
    allowAddition = true
    local soundCount = #sounds
    hud.startAction(player)
    assert(units == 1 and opened == 0, "choosing a quality adds to the draft")
    assert(#sounds == soundCount + 1 and sounds[#sounds] == "ui.toolCase.return",
        "a successful addition plays only the storage sound")

    local pulseColor = {1, 0.97, 0.50}
    mainX = 1.1
    update()
    hud.updateCase(player)
    renderedTexts, filledRects, renderedIcons = {}, {}, {}
    hud.draw()
    assert(renderedTexts["Starter  ·  Premium"] and renderedTexts["Added to cart. Open Parts to order."],
        "the selection notice names the part, quality and Parts destination")
    local action, notice = renderedTexts["Choose work"], renderedTexts["Starter  ·  Premium"]
    assert(action and math.abs(action.x - notice.x) < 0.001
        and math.abs(action.y - notice.y - 0.046) <= 1 / g_screenHeight,
        "the notice is centered beneath Choose work with the same gap as above it")
    assert(not renderedTexts["Normal"], "the notice replaces the condition card")
    assert(renderedIcons["parts.dds"], "the ordered component and its zone carry the parts badge at once")
    assert(not hasRectColor(pulseColor), "Parts does not pulse while its marker is offscreen")
    update(ADS_Config.SERVICE_POINTS.REPAIR_CART_NOTICE_MS)
    hud.updateCase(player)
    renderedTexts, filledRects = {}, {}
    hud.draw()
    assert(not renderedTexts["Added to cart. Open Parts to order."], "the selection notice expires")
    assert(renderedTexts["Normal"], "the condition card returns after the notice")
    assert(renderedTexts["IN CART"] and not renderedTexts["BOUGHT"], "the card says the part is in the cart")
    orderState = "bought"
    update(1000)
    renderedTexts, renderedIcons = {}, {}
    hud.draw()
    assert(renderedTexts["BOUGHT"] and not renderedTexts["IN CART"] and renderedIcons["parts.dds"],
        "a bought part keeps the badge and changes the chip")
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
    update(ADS_Config.SERVICE_POINTS.REPAIR_CART_PULSE_MS * 0.5)
    hud.updateCase(player)
    filledRects = {}
    hud.draw()
    assert(hasRectColor(pulseColor), "Parts pulses when first visible even after the notice expires")
    update(ADS_Config.SERVICE_POINTS.REPAIR_CART_PULSE_MS)
    hud.updateCase(player)
    filledRects = {}
    hud.draw()
    assert(not hasRectColor(pulseColor), "Parts does not keep pulsing")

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
    assert(renderedTexts["Starter  ·  OEM"] and renderedTexts["Quality changed. Open Parts to order."]
        and not renderedTexts["Added to cart. Open Parts to order."], "a tier change has its own notice")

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
    assert(not renderedTexts["Quality changed. Open Parts to order."] and not hasRectColor(pulseColor),
        "opening the Parts dialog dismisses its feedback")
    ADS_Audio = audioBefore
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
-- Select sector 2 ("toolBox") of the bare-hand inspection wheel (7 options)
local boxAngle = 2 * math.pi / 7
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
assert(renderedTexts["Take: Fuel Injectors (Fendt 728)"] ~= nil,
    "vehicle toolbox radial menu renders spare parts box label")
assert(renderedTexts["OEM"] ~= nil and renderedTexts["OEM"].bold == true,
    "vehicle toolbox radial menu renders bold OEM quality badge")
assert(hasRectColor(ADS_Utils.TIER_BADGES.component.OEM.color),
    "vehicle toolbox OEM badge draws with component OEM color")

-- 6. Vehicle setup submenu wheel, including the fan settings warning.
do
    ADS_VehicleProfile.hasServiceAir = function(target) return target == tractor end
    local isAdmin, blockReason = false, nil
    local openedInterval, openedSetup, openedFan = 0, 0, 0
    ADS_ServiceIntervalDialog = {show = function(target) assert(target == tractor); openedInterval = openedInterval + 1 end}
    ADS_VehicleSetupDialog = {
        isLocalAdmin = function() return isAdmin end,
        getBlockReason = function() return blockReason end,
        open = function(target) assert(target == tractor); openedSetup = openedSetup + 1 end
    }
    local fanReason, lastSound = "notInstalled", nil
    ADS_Audio = {play2D = function(name) lastSound = name end}
    ADS_RadiatorFanSettingsEvent = {getLocalBlockReason = function() return fanReason end}
    ADS_RadiatorFanSettingsDialog = {show = function(target) assert(target == tractor); openedFan = openedFan + 1 end}
    hud.clear()
    boxX, boxY = 0.5, 0.5
    g_time = g_time + 1000
    hud.update(player, nil, true)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    -- Sector 5 of 8 on the main wheel is "ads_vs_radial" (vehicleSetupMenu)
    local setupAngle = 4 * (2 * math.pi / 8)
    boxX = 0.5 + math.sin(setupAngle) * 0.092 / g_screenAspectRatio
    boxY = 0.5 - math.cos(setupAngle) * 0.092
    hud.update(player, nil, true)
    assert(select(3, hud.getFocus()) == "ads_vs_radial", "main wheel exposes Vehicle setup submenu to all players")
    hud.startAction(player)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * 2
    -- Non-admin: Service interval at the top, fan settings at the bottom.
    boxX, boxY = 0.5, 0.408
    hud.update(player, nil, true)
    assert(select(3, hud.getFocus()) == "ads_service_interval_button", "non-admin setup submenu offers Service interval")
    assert(#hud.getSetupWheelOptions() == 2, "non-admin setup submenu hides admin-only Vehicle setup")
    -- Hub is Back
    boxX, boxY = 0.5, 0.5
    hud.update(player, nil, true)
    assert(select(3, hud.getFocus()) == "button_back", "setup submenu hub is Back")
    hud.startAction(player)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * 2
    hud.update(player, nil, true)
    assert(not hud.isSetupWheelShown(), "Back folds the setup submenu")

    -- Admin: Vehicle setup is the second of three sectors.
    isAdmin = true
    hud.update(player, nil, true) -- main wheel starts unfolding at (0.5, 0.5)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    boxX = 0.5 + math.sin(setupAngle) * 0.092 / g_screenAspectRatio
    boxY = 0.5 - math.cos(setupAngle) * 0.092
    hud.update(player, nil, true)
    hud.startAction(player)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * 2
    assert(#hud.getSetupWheelOptions() == 3, "admin setup submenu also shows Vehicle setup")
    -- Vehicle setup respects getBlockReason.
    blockReason = "engine_running"
    local adminAngle = 2 * math.pi / 3
    boxX = 0.5 + math.sin(adminAngle) * 0.092 / g_screenAspectRatio
    boxY = 0.5 - math.cos(adminAngle) * 0.092
    hud.update(player, nil, true)
    local _, blockKey, label = hud.getFocus()
    assert(label == "ads_vs_radial" and blockKey == "ads_vs_result_engine_running",
        "Vehicle setup sector surfaces its block reason")
    hud.startAction(player)
    assert(openedSetup == 0, "blocked Vehicle setup does not open dialog")
    -- Unblocked Vehicle setup opens dialog
    blockReason = nil
    g_time = g_time + 1000
    hud.update(player, nil, true)
    hud.startAction(player)
    assert(openedSetup == 1, "unblocked Vehicle setup opens ADS_VehicleSetupDialog")

    -- Re-open and choose Service interval
    boxX, boxY = 0.5, 0.5
    g_time = g_time + 1000
    hud.update(player, nil, true)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    boxX = 0.5 + math.sin(setupAngle) * 0.092 / g_screenAspectRatio
    boxY = 0.5 - math.cos(setupAngle) * 0.092
    hud.update(player, nil, true)
    hud.startAction(player)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * 2
    boxX, boxY = 0.5, 0.408
    hud.update(player, nil, true)
    hud.startAction(player)
    assert(openedInterval == 1, "Service interval sector opens ADS_ServiceIntervalDialog")

    -- Missing fan blocks the same radial action that shows its warning.
    isAdmin = false
    boxX, boxY = 0.5, 0.5
    g_time = g_time + 1000
    hud.update(player, nil, true)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    boxX = 0.5 + math.sin(setupAngle) * 0.092 / g_screenAspectRatio
    boxY = 0.5 - math.cos(setupAngle) * 0.092
    hud.update(player, nil, true)
    hud.startAction(player)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * 2
    boxX, boxY = 0.5, 0.592
    hud.update(player, nil, true)
    renderedTexts = {}
    hud.draw()
    assert(renderedTexts["ads_fan_reversal_notInstalled"] ~= nil, "fan sector shows the missing upgrade reason")
    hud.startAction(player)
    assert(openedFan == 0 and hud.isSetupWheelShown(), "missing fan leaves the setup wheel open")
    assert(lastSound == "ui.radial.denied", "blocked fan settings play the radial refusal sound")

    fanReason = nil
    hud.startAction(player)
    assert(openedFan == 1, "installed fan opens its settings dialog")
    assert(lastSound == "ui.radial.select", "available fan settings play the radial selection sound")

    -- The Point Editor is appended for usable vehicles without moving the other actions.
    local openedEditor = 0
    ADS_PointEditor = {
        isUsable = function(target) return target == tractor end,
        open = function(target) assert(target == tractor); openedEditor = openedEditor + 1; return true end
    }
    ADS_ServicePointOverrides = {isLocalAdmin = function() return isAdmin end}
    assert(#hud.getSetupWheelOptions() == 2)
    assert(#hud.getSetupWheelOptions(tractor) == 2, "ordinary players do not see the editor")
    isAdmin = true
    local options = hud.getSetupWheelOptions(tractor)
    assert(#options == 4 and options[4].icon == "images/icons/service/radial/servicePointEditor.dds")
    boxX, boxY = 0.5, 0.5
    g_time = g_time + 1000
    hud.update(player, nil, true)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    boxX = 0.5 + math.sin(setupAngle) * 0.092 / g_screenAspectRatio
    boxY = 0.5 - math.cos(setupAngle) * 0.092
    hud.update(player, nil, true)
    hud.startAction(player)
    g_time = g_time + ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * 2
    local editorAngle = 3 * math.pi / 2
    boxX = 0.5 + math.sin(editorAngle) * 0.092 / g_screenAspectRatio
    boxY = 0.5 - math.cos(editorAngle) * 0.092
    hud.update(player, nil, true)
    assert(select(3, hud.getFocus()) == "ads_pointEditor_title")
    hud.startAction(player)
    assert(openedEditor == 1 and not hud.isSetupWheelShown())
    ADS_PointEditor, ADS_ServicePointOverrides = nil, nil
end

print("ADS_RadialMenuBadgesTest: passed")
