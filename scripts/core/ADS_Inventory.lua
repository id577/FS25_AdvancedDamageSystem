-- ==========================================================
--                         INVENTORY
-- ==========================================================
-- Collects, classifies, locates, teleports and sells ADS tools, equipment,
-- consumables and spare parts owned by a farm for the in-game menu.
--
-- Categories:
--   * tools       - hand tools, tool case, drain pan, jacks, large equipment
--   * consumables - canisters, barrel pallets, waste drums, grease boxes and
--                   cartridges, batteries and air filters
--   * parts       - spare parts boxes and model-bound filters (oil, fuel,
--                   hydraulic)
--
-- Single source of truth for classification, location resolution, teleport
-- eligibility and remote sale valuation used by GUI, network events and tests.

ADS_Inventory = ADS_Inventory or {}

local M = ADS_Inventory
local MOD_NAME = g_currentModName
local MOD_DIRECTORY = g_currentModDirectory

M.CATEGORY = {
    TOOLS = "tools",
    CONSUMABLES = "consumables",
    PARTS = "parts"
}

M.LOCATION = {
    GROUND = "ground",
    HANDS = "hands",
    TOOLBOX = "toolbox",
    TOOLCASE = "toolcase",
    SKID = "skid",
    MOUNTED = "mounted",
    CONNECTED = "connected",
    STORAGE = "storage"
}

local ICON_CONSUMABLES = "images/icons/service/consumables/"
local ICON_COMPONENTS = "images/icons/service/components/"
local ICON_PART_FALLBACK = "images/icons/workshop/workshop_part_replacement.dds"
local ICON_TOOL_FALLBACK = "images/icons/workshop/workshop_repair.dds"
local ICON_TOOL_CASE = "images/icons/service/toolCase.dds"
local ICON_BATTERY_TESTER = "images/icons/service/batteryTester.dds"
local ICON_JUMPER_CABLES = "images/icons/service/jumperCables.dds"
local ICON_GREASE_GUN = "images/icons/workshop/workshop_lubrication.dds"
local ICON_DRAIN_PAN = "images/icons/workshop/badge_drain_fluid.dds"
local ICON_USED_FLUIDS = "images/icons/workshop/badge_used_fluids.dds"
local ICON_CARTRIDGE = "images/icons/service/radial/greaseCartridge.dds"
local ICON_GREASE_BOX = "images/icons/service/consumables/greaseReload.dds"
local ICON_JACK = "images/icons/workshop/workshop_symbol_jack.dds"
local ICON_MOBILE_CHARGER = "images/icons/workshop/workshop_performance_battery_charge.dds"
local ICON_AIR_BLOWER = "images/icons/service/radial/airBlower.dds"
local ICON_OIL_DRAIN = "images/icons/service/radial/oilDrainHose.dds"
local ICON_OIL_DISPENSER = "images/icons/service/fieldServiceSkid/motorOilGun.dds"
local ICON_FIELD_SERVICE_SKID = "images/icons/service/radial/mobileService.dds"

local TOOL_PATH_PREFIXES = {
    "objects/toolbox/",
    "objects/greasegun/",
    "objects/airgun/",
    "objects/batterytester/",
    "objects/jumpercables/",
    "objects/drainpan/",
    "objects/tractorjack/",
    "objects/farmjack/",
    "objects/aircompressor/",
    "objects/oildispenser/",
    "objects/oildraincart/",
    "objects/mobilecharger/",
    "objects/fieldserviceskid/"
}

local TOOL_TYPE_NAMES = {
    adsToolBox = true,
    adsDrainPan = true,
    adsPushableTractorJack = true,
    adsPushableOilDispenser = true,
    adsPushableMobileCharger = true,
    adsPushableAirCompressor = true,
    adsPushableOilDrainCart = true,
    adsFieldServiceSkid = true
}

local PARTS_PATH_PREFIXES = {
    "objects/sparepartsbox/",
    "objects/engineoilfilter/",
    "objects/fuelfilter/",
    "objects/hydraulicoilfilter/"
}

local CONSUMABLE_PATH_PREFIXES = {
    "objects/canister/",
    "objects/oilbarrel/",
    "objects/battery/",
    "objects/airfilter/",
    "objects/airfilterbox/",
    "objects/greasecartridge/"
}

local CANISTER_NAME_KEYS = {
    motorOil = "ads_ws_consumable_motor_oil",
    transmissionHydraulicOil = "ads_ws_consumable_transmission_hydraulic_oil",
    hydraulicOil = "ads_ws_consumable_hydraulic_oil",
    coolant = "ads_ws_consumable_coolant"
}

local iconExistsCache = {}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function normalizePath(filename)
    if type(filename) ~= "string" then
        return ""
    end
    if NetworkUtil ~= nil and NetworkUtil.convertFromNetworkFilename ~= nil then
        filename = NetworkUtil.convertFromNetworkFilename(filename)
    end
    return string.lower(filename):gsub("\\", "/")
end

local function extractObjectSubpath(filename)
    local norm = normalizePath(filename)
    if norm == "" then
        return nil
    end

    local modRoot = normalizePath(MOD_DIRECTORY or "")
    if modRoot ~= "" and norm:sub(1, #modRoot) == modRoot then
        local rel = norm:sub(#modRoot + 1)
        if rel:sub(1, 8) == "objects/" then
            return rel
        end
        return nil
    end

    if norm:sub(1, 8) == "objects/" then
        return norm
    end

    local idx = norm:find("/objects/", 1, true)
    if idx ~= nil and modRoot == "" then
        return norm:sub(idx + 1)
    end

    return nil
end

local function matchesAnyPrefix(subpath, prefixes)
    for _, prefix in ipairs(prefixes) do
        if subpath:sub(1, #prefix) == prefix then
            return true
        end
    end
    return false
end

local function getTextSafe(key, fallback)
    if g_i18n ~= nil and key ~= nil then
        if g_i18n.hasText == nil or g_i18n:hasText(key) then
            local text = g_i18n:getText(key)
            if text ~= nil and text ~= "" and text ~= key then
                return text
            end
        end
    end
    return fallback or key or ""
end

local function resolveIconPath(relPath)
    if relPath == nil or relPath == "" then
        return nil
    end
    if iconExistsCache[relPath] == nil then
        if fileExists ~= nil then
            iconExistsCache[relPath] = fileExists((MOD_DIRECTORY or "") .. relPath) == true
        else
            iconExistsCache[relPath] = true
        end
    end
    if iconExistsCache[relPath] then
        return (MOD_DIRECTORY or "") .. relPath
    end
    return nil
end

local function getStoreItem(filename)
    if filename == nil or filename == "" or g_storeManager == nil or g_storeManager.getItemByXMLFilename == nil then
        return nil
    end
    return g_storeManager:getItemByXMLFilename(filename)
end

local function getVehiclePosition(vehicle)
    if vehicle == nil or vehicle.isDeleted then
        return nil, nil, nil
    end
    if vehicle.rootNode ~= nil and vehicle.rootNode ~= 0 and getWorldTranslation ~= nil then
        return getWorldTranslation(vehicle.rootNode)
    end
    if vehicle.components ~= nil and vehicle.components[1] ~= nil and vehicle.components[1].node ~= nil
        and vehicle.components[1].node ~= 0 and getWorldTranslation ~= nil then
        return getWorldTranslation(vehicle.components[1].node)
    end
    return nil, nil, nil
end

local function getPlayerWorldPosition(player)
    if player == nil or player.isDeleted then
        return nil, nil, nil
    end
    if player.getIsInVehicle ~= nil and player:getIsInVehicle() and player.getCurrentVehicle ~= nil then
        local currentVehicle = player:getCurrentVehicle()
        if currentVehicle ~= nil then
            return getVehiclePosition(currentVehicle)
        end
    end
    if player.getPosition ~= nil then
        local x, y, z = player:getPosition()
        if x ~= nil then
            return x, y, z
        end
    end
    if player.rootNode ~= nil and player.rootNode ~= 0 and getWorldTranslation ~= nil then
        return getWorldTranslation(player.rootNode)
    end
    return nil, nil, nil
end

local function getHorizontalDistance(x1, z1, x2, z2)
    if x1 == nil or z1 == nil or x2 == nil or z2 == nil then
        return nil
    end
    local dx = x1 - x2
    local dz = z1 - z2
    return math.sqrt(dx * dx + dz * dz)
end

local function getPlayerDisplayName(player)
    if player == nil then
        return nil
    end
    if player.getNickname ~= nil then
        local nick = player:getNickname()
        if nick ~= nil and nick ~= "" then
            return nick
        end
    end
    if g_currentMission ~= nil and g_currentMission.userManager ~= nil and player.uniqueUserId ~= nil then
        local user = g_currentMission.userManager:getUserByUniqueId(player.uniqueUserId)
        if user ~= nil and user.getNickname ~= nil then
            local nick = user:getNickname()
            if nick ~= nil and nick ~= "" then
                return nick
            end
        end
    end
    return nil
end

local function getMountTargetName(vehicle)
    local mount = vehicle.dynamicMountObject or vehicle.tensionMountObject
    if mount == nil then
        return nil
    end
    if mount.getFullName ~= nil then
        return mount:getFullName()
    end
    if mount.getName ~= nil then
        return mount:getName()
    end
    return nil
end

local function isUserFarmAuthorized(farmId, userId, isMasterUser)
    local mission = g_currentMission
    if mission == nil or mission.missionDynamicInfo == nil or not mission.missionDynamicInfo.isMultiplayer then
        return true
    end
    if isMasterUser == true then
        return true
    end
    if userId == nil or g_farmManager == nil then
        return false
    end
    local farm = g_farmManager:getFarmById(farmId)
    local player = farm ~= nil and type(farm.userIdToPlayer) == "table" and farm.userIdToPlayer[userId] or nil
    return player ~= nil and player.isFarmManager == true
end

local function isVehicleOwnedByFarm(vehicle, farmId)
    if vehicle == nil or vehicle.isDeleted or farmId == nil or farmId == 0 then
        return false
    end
    local ownerFarmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or vehicle.ownerFarmId
    return ownerFarmId == farmId
end

local function getSpec(vehicle, suffix)
    if vehicle == nil or MOD_NAME == nil then
        return nil
    end
    return vehicle["spec_" .. MOD_NAME .. "." .. suffix]
end

local function getBareTypeName(vehicle)
    local typeName = vehicle ~= nil and vehicle.typeName or nil
    if type(typeName) ~= "string" then
        return ""
    end
    local dot = typeName:find(".", 1, true)
    return dot ~= nil and typeName:sub(dot + 1) or typeName
end

local function getPickupDiscountMultiplier()
    local usedFluids = ADS_Config ~= nil and ADS_Config.USED_FLUIDS or nil
    local prices = usedFluids ~= nil and usedFluids.PRICES or nil
    local penalty = prices ~= nil and tonumber(prices.PICKUP_PRICE_PENALTY) or 0.5
    return 1 - math.clamp(penalty, 0, 1)
end

local function getObjectXmlAttribute(xmlString, tagName, attrName)
    if type(xmlString) ~= "string" then
        return nil
    end
    local tagPattern = "<" .. tagName .. "([^>]*)"
    local attrs = xmlString:match(tagPattern)
    if attrs == nil then
        return nil
    end
    return attrs:match(attrName .. '="([^"]*)"')
end

local function parseStoredItemStateXml(stateXml)
    if type(stateXml) ~= "string" or stateXml == "" then
        return {}
    end

    local data = {}
    if loadXMLFileFromMemory ~= nil and XMLFile ~= nil and Vehicle ~= nil and Vehicle.xmlSchemaSavegame ~= nil then
        local handle = loadXMLFileFromMemory("adsInvStoredItem", stateXml)
        if handle ~= nil and handle ~= 0 then
            local xmlFile = XMLFile.new("adsInvStoredItem", "", handle, Vehicle.xmlSchemaSavegame)
            local ok = pcall(function()
                local base = "vehicles.vehicle(0)." .. (MOD_NAME or "")
                local partKey = base .. ".adsSparePartsBox"
                local compId = xmlFile:getValue(partKey .. "#componentId")
                if compId ~= nil and compId ~= "" then
                    data.part = {
                        componentId = compId,
                        vehicleName = xmlFile:getValue(partKey .. "#vehicleName") or "",
                        brandName = xmlFile:getValue(partKey .. "#brandName") or "",
                        tier = string.upper(xmlFile:getValue(partKey .. "#tier") or "OEM"),
                        vehicleModel = xmlFile:getValue(partKey .. "#vehicleModel") or "",
                        resource = tonumber(xmlFile:getValue(partKey .. "#resource")),
                        isUsed = xmlFile:getValue(partKey .. "#isUsed") == true
                    }
                end

                local packKey = base .. ".adsConsumablePack"
                local remainingCount = xmlFile:getValue(packKey .. "#remainingCount")
                if remainingCount ~= nil then
                    data.pack = {
                        remainingCount = tonumber(remainingCount),
                        health = tonumber(xmlFile:getValue(packKey .. "#health")),
                        clogging = tonumber(xmlFile:getValue(packKey .. "#clogging"))
                    }
                end
            end)
            xmlFile:delete()
            if ok and (data.part ~= nil or data.pack ~= nil) then
                return data
            end
        end
    end

    -- Fallback parser for stripped test environments without FS25 XML C++ bindings.
    local compId = getObjectXmlAttribute(stateXml, "adsSparePartsBox", "componentId")
    if compId ~= nil and compId ~= "" then
        data.part = {
            componentId = compId,
            vehicleName = getObjectXmlAttribute(stateXml, "adsSparePartsBox", "vehicleName") or "",
            brandName = getObjectXmlAttribute(stateXml, "adsSparePartsBox", "brandName") or "",
            tier = string.upper(getObjectXmlAttribute(stateXml, "adsSparePartsBox", "tier") or "OEM"),
            vehicleModel = getObjectXmlAttribute(stateXml, "adsSparePartsBox", "vehicleModel") or "",
            resource = tonumber(getObjectXmlAttribute(stateXml, "adsSparePartsBox", "resource")),
            isUsed = getObjectXmlAttribute(stateXml, "adsSparePartsBox", "isUsed") == "true"
        }
    end
    local remainingCount = getObjectXmlAttribute(stateXml, "adsConsumablePack", "remainingCount")
    if remainingCount ~= nil then
        data.pack = {
            remainingCount = tonumber(remainingCount),
            health = tonumber(getObjectXmlAttribute(stateXml, "adsConsumablePack", "health")),
            clogging = tonumber(getObjectXmlAttribute(stateXml, "adsConsumablePack", "clogging"))
        }
    end
    return data
end

-- ==========================================================
--                     CLASSIFICATION
-- ==========================================================

function M.classifyConfigFilename(filename)
    local subpath = extractObjectSubpath(filename)
    if subpath == nil then
        return nil
    end

    -- Legacy hand-tool proxies or non-physical files are never listed.
    if subpath == "objects/drainhose/drainhose.xml" then
        return nil
    end

    if matchesAnyPrefix(subpath, PARTS_PATH_PREFIXES) then
        return M.CATEGORY.PARTS
    end

    if matchesAnyPrefix(subpath, TOOL_PATH_PREFIXES) then
        return M.CATEGORY.TOOLS
    end

    if matchesAnyPrefix(subpath, CONSUMABLE_PATH_PREFIXES) then
        return M.CATEGORY.CONSUMABLES
    end

    return nil
end

function M.classifyVehicle(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting then
        return nil
    end
    if VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG then
        return nil
    end
    if ADS_ObjectStorage ~= nil and ADS_ObjectStorage.isDisplayCopy ~= nil
        and ADS_ObjectStorage.isDisplayCopy(vehicle) then
        return nil
    end

    local subpath = extractObjectSubpath(vehicle.configFileName)
    if subpath == nil then
        return nil
    end

    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox ~= nil and ADS_SparePartsBox.isBox(vehicle) then
        local state = ADS_SparePartsBox.getState ~= nil and ADS_SparePartsBox.getState(vehicle) or nil
        if state ~= nil and state.isPreview then
            return nil
        end
        return M.CATEGORY.PARTS
    end

    if (ADS_Canisters ~= nil and ADS_Canisters.isToolItem ~= nil and ADS_Canisters.isToolItem(vehicle))
        or (ADS_ToolCase ~= nil and ADS_ToolCase.isCase ~= nil and ADS_ToolCase.isCase(vehicle))
        or (ADS_DrainPan ~= nil and ADS_DrainPan.isPan ~= nil and ADS_DrainPan.isPan(vehicle))
        or (ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation ~= nil and ADS_FieldServiceSkid.isStation(vehicle))
        or getSpec(vehicle, "adsTractorJack") ~= nil
        or TOOL_TYPE_NAMES[getBareTypeName(vehicle)] == true then
        return M.CATEGORY.TOOLS
    end

    if (ADS_Canisters ~= nil and ADS_Canisters.isCanister ~= nil and ADS_Canisters.isCanister(vehicle))
        or (ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack ~= nil and ADS_ConsumablePack.isPack(vehicle))
        or getSpec(vehicle, "adsBarrelPallet") ~= nil
        or getSpec(vehicle, "adsGreaseBox") ~= nil
        or (ADS_Canisters ~= nil and ADS_Canisters.isGreaseCartridgeItem ~= nil
            and ADS_Canisters.isGreaseCartridgeItem(vehicle)) then
        return M.CATEGORY.CONSUMABLES
    end

    return M.classifyConfigFilename(vehicle.configFileName)
end

-- ==========================================================
--                     LOCATION & STATE
-- ==========================================================

local function hasDetachedHolderTool(vehicle)
    local holdersSpec = vehicle ~= nil and vehicle.spec_handToolHolders or nil
    local holders = holdersSpec ~= nil and holdersSpec.handToolHolders or nil
    if holders == nil then
        return false
    end
    for _, holder in ipairs(holders) do
        if holder ~= nil and holder.getHandTool ~= nil and holder:getHandTool() == nil then
            return true
        end
    end
    return false
end

local function isToolConnectedOrInUse(vehicle)
    if vehicle == nil or vehicle.isDeleted then
        return false
    end

    if vehicle.getIsEntered ~= nil and vehicle:getIsEntered() then
        return true
    end

    if ADS_MobileCharger ~= nil and ADS_MobileCharger.getIsConnected ~= nil
        and ADS_MobileCharger.getIsConnected(vehicle) then
        return true
    end

    local jackSpec = getSpec(vehicle, "adsTractorJack")
    if jackSpec ~= nil and (jackSpec.anchored == true or (tonumber(jackSpec.stroke) or 0) > 0) then
        return true
    end

    if hasDetachedHolderTool(vehicle) then
        return true
    end

    -- Reserved spare parts should report their physical location, not "connected".
    local isSparePart = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox ~= nil and ADS_SparePartsBox.isBox(vehicle)
    if not isSparePart and vehicle.getIsInUse ~= nil and vehicle:getIsInUse() then
        return true
    end

    return false
end

function M.getLocationInfo(vehicle, referencePlayer)
    local px, _, pz = getPlayerWorldPosition(referencePlayer)

    if vehicle == nil or vehicle.isDeleted then
        return { location = M.LOCATION.GROUND }
    end

    local heldByPlayer = ADS_Canisters ~= nil and ADS_Canisters.getHeldByPlayer ~= nil
        and ADS_Canisters.getHeldByPlayer(vehicle) or nil
    if heldByPlayer ~= nil then
        local hx, _, hz = getPlayerWorldPosition(heldByPlayer)
        return {
            location = M.LOCATION.HANDS,
            holderName = getPlayerDisplayName(heldByPlayer),
            worldX = hx,
            worldZ = hz,
            distance = getHorizontalDistance(px, pz, hx, hz)
        }
    end

    local container = ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getStoredContainer ~= nil
        and ADS_VehicleToolBox.getStoredContainer(vehicle) or nil
    if container ~= nil then
        local cx, _, cz = getVehiclePosition(container)
        local loc = M.LOCATION.TOOLBOX
        if ADS_ToolCase ~= nil and ADS_ToolCase.isCase ~= nil and ADS_ToolCase.isCase(container) then
            loc = M.LOCATION.TOOLCASE
        elseif ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation ~= nil
            and ADS_FieldServiceSkid.isStation(container) then
            loc = M.LOCATION.SKID
        end
        local containerName = container.getFullName ~= nil and container:getFullName()
            or (container.getName ~= nil and container:getName()) or ""
        return {
            location = loc,
            container = container,
            containerName = containerName,
            worldX = cx,
            worldZ = cz,
            distance = getHorizontalDistance(px, pz, cx, cz)
        }
    end

    local vx, _, vz = getVehiclePosition(vehicle)
    local dist = getHorizontalDistance(px, pz, vx, vz)

    if isToolConnectedOrInUse(vehicle) then
        return {
            location = M.LOCATION.CONNECTED,
            worldX = vx,
            worldZ = vz,
            distance = dist
        }
    end

    if vehicle.dynamicMountObject ~= nil or vehicle.tensionMountObject ~= nil then
        return {
            location = M.LOCATION.MOUNTED,
            mountName = getMountTargetName(vehicle),
            worldX = vx,
            worldZ = vz,
            distance = dist
        }
    end

    return {
        location = M.LOCATION.GROUND,
        worldX = vx,
        worldZ = vz,
        distance = dist
    }
end

function M.formatLocationText(locInfo)
    if locInfo == nil then
        return ""
    end

    local loc = locInfo.location
    if loc == M.LOCATION.HANDS then
        if locInfo.holderName ~= nil and locInfo.holderName ~= "" then
            return string.format(getTextSafe("ads_ingame_menu_inv_loc_hands_player", "In hands (%s)"),
                locInfo.holderName)
        end
        return getTextSafe("ads_ingame_menu_inv_loc_hands", "In hands")
    elseif loc == M.LOCATION.TOOLBOX then
        return string.format(getTextSafe("ads_ingame_menu_inv_loc_toolbox", "Toolbox: %s"),
            locInfo.containerName or "")
    elseif loc == M.LOCATION.TOOLCASE then
        return getTextSafe("ads_ingame_menu_inv_loc_toolcase", "In tool case")
    elseif loc == M.LOCATION.SKID then
        return getTextSafe("ads_ingame_menu_inv_loc_skid", "In field station")
    elseif loc == M.LOCATION.MOUNTED then
        if locInfo.mountName ~= nil and locInfo.mountName ~= "" then
            return string.format(getTextSafe("ads_ingame_menu_inv_loc_mounted_name", "On: %s"),
                locInfo.mountName)
        end
        return getTextSafe("ads_ingame_menu_inv_loc_mounted", "On trailer / vehicle")
    elseif loc == M.LOCATION.CONNECTED then
        return getTextSafe("ads_ingame_menu_inv_loc_connected", "Connected / in use")
    elseif loc == M.LOCATION.STORAGE then
        return string.format(getTextSafe("ads_ingame_menu_inv_loc_storage", "Storage: %s"),
            locInfo.storageName or "")
    end

    if locInfo.distance ~= nil then
        return string.format(getTextSafe("ads_ingame_menu_inv_loc_ground_dist", "On ground · %d m"),
            math.floor(locInfo.distance + 0.5))
    end
    return getTextSafe("ads_ingame_menu_inv_loc_ground", "On ground")
end

-- ==========================================================
--                     PRICING & RULES
-- ==========================================================

function M.getSellQuote(object)
    if object == nil or object.isDeleted then
        return nil
    end

    local category = M.classifyVehicle(object)
    if category == nil then
        return nil
    end

    local cfg = ADS_Config ~= nil and ADS_Config.INVENTORY_MENU or {}
    local minRatio = math.clamp(tonumber(cfg.TOOL_SELL_MIN_RATIO) or 0.50, 0, 1)
    local discountFactor = math.clamp(tonumber(cfg.TOOL_SELL_DISCOUNT_FACTOR) or 0.70, 0, 1)

    if category == M.CATEGORY.TOOLS then
        local basePrice = tonumber(object.getPrice ~= nil and object:getPrice() or object.price or 0) or 0
        local sellPrice = tonumber(object.getSellPrice ~= nil and object:getSellPrice() or 0) or 0
        local payout = 0
        if basePrice > 0 or sellPrice > 0 then
            payout = math.floor(math.max(sellPrice * discountFactor, basePrice * minRatio))
            if basePrice > 0 then
                payout = math.min(payout, math.floor(basePrice))
            end
            payout = math.max(payout, 0)
        end

        if ADS_DrainPan ~= nil and ADS_DrainPan.isPan ~= nil and ADS_DrainPan.isPan(object)
            and ADS_UsedFluids ~= nil and ADS_UsedFluids.getPalletAction ~= nil
            and ADS_UsedFluids.getPalletAction(object) ~= nil
            and ADS_UsedFluids.getPickupQuote ~= nil then
            local wasteQuote = ADS_UsedFluids.getPickupQuote(object, { object })
            if wasteQuote ~= nil then
                payout = payout + (tonumber(wasteQuote.total) or 0)
            end
        end

        return {
            payout = payout,
            isDisposal = payout < 0
        }
    end

    -- Waste fluid pallets (used oil / used coolant / purchased waste drums)
    local isWastePallet = ADS_UsedFluids ~= nil and ADS_UsedFluids.isPallet ~= nil
        and ADS_UsedFluids.isPallet(object)
        and not (ADS_DrainPan ~= nil and ADS_DrainPan.isPan ~= nil and ADS_DrainPan.isPan(object))
    if isWastePallet then
        if ADS_UsedFluids.getPalletAction ~= nil and ADS_UsedFluids.getPalletAction(object) ~= nil
            and ADS_UsedFluids.getPickupQuote ~= nil then
            local quote = ADS_UsedFluids.getPickupQuote(object, { object })
            if quote ~= nil then
                local total = tonumber(quote.total) or 0
                return {
                    payout = total,
                    isDisposal = total < 0
                }
            end
        end
        if ADS_UsedFluids.isPurchasedPallet ~= nil and ADS_UsedFluids.isPurchasedPallet(object) then
            local sellPrice = tonumber(object.getSellPrice ~= nil and object:getSellPrice() or 0) or 0
            return {
                payout = math.floor(sellPrice * getPickupDiscountMultiplier() + 0.5),
                isDisposal = false
            }
        end
        return { payout = 0, isDisposal = false }
    end

    if ADS_PartsShop ~= nil and ADS_PartsShop.getResaleInfo ~= nil then
        local info = ADS_PartsShop.getResaleInfo(object)
        if info ~= nil then
            local payout = math.floor((tonumber(info.value) or 0) * getPickupDiscountMultiplier() + 0.5)
            return {
                payout = math.max(payout, 0),
                isDisposal = false
            }
        end
    end

    local barrelSpec = getSpec(object, "adsBarrelPallet")
    if barrelSpec ~= nil and not barrelSpec.independentWasteDrums
        and ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getBarrelCount ~= nil
        and ADS_BarrelPallet.getBarrelCount(object) <= 0 then
        return { payout = 0, isDisposal = false }
    end

    local sellPrice = tonumber(object.getSellPrice ~= nil and object:getSellPrice() or 0) or 0
    local payout = math.floor(sellPrice * getPickupDiscountMultiplier() + 0.5)
    return {
        payout = math.max(payout, 0),
        isDisposal = false
    }
end

function M.canTeleport(vehicle, farmId)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting then
        return false
    end
    if M.classifyVehicle(vehicle) ~= M.CATEGORY.TOOLS then
        return false
    end
    if farmId ~= nil and not isVehicleOwnedByFarm(vehicle, farmId) then
        return false
    end
    if ADS_Canisters ~= nil and ADS_Canisters.isParked ~= nil and ADS_Canisters.isParked(vehicle) then
        return false
    end
    local locInfo = M.getLocationInfo(vehicle)
    return locInfo.location == M.LOCATION.GROUND
end

function M.canSell(vehicle, farmId)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting then
        return false
    end
    if M.classifyVehicle(vehicle) == nil then
        return false
    end
    if farmId ~= nil and not isVehicleOwnedByFarm(vehicle, farmId) then
        return false
    end
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isReserved ~= nil
        and ADS_SparePartsBox.isReserved(vehicle) then
        return false
    end
    if (ADS_ToolCase ~= nil and ADS_ToolCase.isCase ~= nil and ADS_ToolCase.isCase(vehicle))
        or (ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation ~= nil
            and ADS_FieldServiceSkid.isStation(vehicle)) then
        if ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getUsedCount ~= nil
            and ADS_VehicleToolBox.getUsedCount(vehicle) > 0 then
            return false
        end
    end
    local locInfo = M.getLocationInfo(vehicle)
    if locInfo.location == M.LOCATION.HANDS or locInfo.location == M.LOCATION.CONNECTED then
        return false
    end
    return true
end

function M.canLocalPlayerSell(vehicle)
    local mission = g_currentMission
    local farmId = mission ~= nil and mission:getFarmId() or nil
    if not M.canSell(vehicle, farmId) then
        return false
    end
    return isUserFarmAuthorized(farmId, mission.playerUserId, mission.isMasterUser)
end

-- ==========================================================
--                     DISPLAY METADATA
-- ==========================================================

local function resolveToolIconPath(subpath)
    subpath = subpath or ""
    local iconRel = ICON_TOOL_FALLBACK
    if subpath == "objects/toolbox/toolbox.xml" then
        iconRel = ICON_TOOL_CASE
    elseif subpath == "objects/batterytester/batterytesteritem.xml" then
        iconRel = ICON_BATTERY_TESTER
    elseif subpath == "objects/jumpercables/jumpercablesitem.xml" then
        iconRel = ICON_JUMPER_CABLES
    elseif subpath == "objects/airgun/airgunitem.xml" or subpath:sub(1, 22) == "objects/aircompressor/" then
        iconRel = ICON_AIR_BLOWER
    elseif subpath:sub(1, 18) == "objects/greasegun/" then
        iconRel = ICON_GREASE_GUN
    elseif subpath:sub(1, 17) == "objects/drainpan/" then
        iconRel = ICON_DRAIN_PAN
    elseif subpath:sub(1, 20) == "objects/tractorjack/" or subpath:sub(1, 17) == "objects/farmjack/" then
        iconRel = ICON_JACK
    elseif subpath:sub(1, 22) == "objects/mobilecharger/" then
        iconRel = ICON_MOBILE_CHARGER
    elseif subpath:sub(1, 21) == "objects/oildraincart/" then
        iconRel = ICON_OIL_DRAIN
    elseif subpath:sub(1, 21) == "objects/oildispenser/" then
        iconRel = ICON_OIL_DISPENSER
    elseif subpath:sub(1, 25) == "objects/fieldserviceskid/" then
        iconRel = ICON_FIELD_SERVICE_SKID
    end
    return resolveIconPath(iconRel) or resolveIconPath(ICON_TOOL_FALLBACK)
end

local function getVehicleIconPath(vehicle, category)
    local subpath = extractObjectSubpath(vehicle.configFileName) or ""
    local storeItem = getStoreItem(vehicle.configFileName)
    local storeImage = storeItem ~= nil and storeItem.imageFilename or nil

    if category == M.CATEGORY.PARTS then
        if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox ~= nil and ADS_SparePartsBox.isBox(vehicle) then
            local state = ADS_SparePartsBox.getState(vehicle)
            local componentId = state ~= nil and state.componentId or ""
            return resolveIconPath(ICON_CONSUMABLES .. componentId .. ".dds")
                or resolveIconPath(ICON_COMPONENTS .. componentId .. ".dds")
                or resolveIconPath(ICON_PART_FALLBACK)
                or storeImage
        end
        return resolveIconPath(ICON_PART_FALLBACK) or storeImage
    end

    if category == M.CATEGORY.CONSUMABLES then
        if ADS_Canisters ~= nil and ADS_Canisters.getCanisterFluid ~= nil then
            local _, _, _, info = ADS_Canisters.getCanisterFluid(vehicle)
            if info ~= nil and info.consumableKey ~= nil then
                return resolveIconPath(ICON_CONSUMABLES .. info.consumableKey .. ".dds") or storeImage
            end
        end
        if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
            local partState = ADS_ConsumablePack.getPartState(vehicle)
            if partState ~= nil and partState.targetId ~= nil then
                return resolveIconPath(ICON_CONSUMABLES .. partState.targetId .. ".dds") or storeImage
            end
        end
        if ADS_UsedFluids ~= nil and ADS_UsedFluids.isPallet ~= nil and ADS_UsedFluids.isPallet(vehicle) then
            return resolveIconPath(ICON_USED_FLUIDS) or storeImage
        end
        if getSpec(vehicle, "adsBarrelPallet") ~= nil and vehicle.getFillUnitFillType ~= nil then
            local fillType = vehicle:getFillUnitFillType(1)
            if (fillType == nil or (FillType ~= nil and fillType == FillType.UNKNOWN))
                and vehicle.getFillUnitFirstSupportedFillType ~= nil then
                fillType = vehicle:getFillUnitFirstSupportedFillType(1)
            end
            local info = ADS_Canisters ~= nil and ADS_Canisters.getFluidInfo ~= nil
                and ADS_Canisters.getFluidInfo(fillType) or nil
            if info ~= nil and info.consumableKey ~= nil then
                return resolveIconPath(ICON_CONSUMABLES .. info.consumableKey .. ".dds") or storeImage
            end
        end
        if getSpec(vehicle, "adsGreaseBox") ~= nil then
            return resolveIconPath(ICON_GREASE_BOX) or storeImage
        end
        if ADS_Canisters ~= nil and ADS_Canisters.isGreaseCartridgeItem ~= nil
            and ADS_Canisters.isGreaseCartridgeItem(vehicle) then
            return resolveIconPath(ICON_CARTRIDGE) or storeImage
        end
        return storeImage or resolveIconPath(ICON_PART_FALLBACK)
    end

    -- Tools & equipment: always use menu/radial icons rather than store thumbnails.
    return resolveToolIconPath(subpath)
end

local function makeTierBadge(tierKind, tierKey)
    if tierKey == nil or tierKey == "" then
        return nil
    end
    if ADS_Utils ~= nil and ADS_Utils.getTierBadge ~= nil then
        local badge = ADS_Utils.getTierBadge(tierKind, tierKey)
        if badge ~= nil then
            return { text = badge.text, color = badge.color }
        end
    end
    return { text = tostring(tierKey), color = { 0.32, 0.32, 0.34, 1 } }
end

local function makeSizeBadge(grade)
    if grade == nil or grade == "" then
        return nil
    end
    if ADS_Utils ~= nil and ADS_Utils.getSizeBadge ~= nil then
        local badge = ADS_Utils.getSizeBadge(grade)
        if badge ~= nil then
            return { text = badge.text, color = badge.color }
        end
    end
    return { text = string.upper(tostring(grade)), color = { 0.28, 0.30, 0.34, 1 } }
end

local function buildPartBadges(tier, isLooseFilter, isReserved, isUsed)
    local badges = {}
    local tierBadge = nil
    if isLooseFilter then
        local qualities = ADS_Config ~= nil and ADS_Config.SPARE_PARTS_BOX ~= nil
            and ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PART_QUALITIES or nil
        local quality = qualities ~= nil and tier ~= nil and qualities[tier] or nil
        tierBadge = quality ~= nil and makeTierBadge("consumable", quality) or makeTierBadge("component", tier)
    else
        tierBadge = makeTierBadge("component", tier)
    end
    if tierBadge ~= nil then
        badges[#badges + 1] = tierBadge
    end

    local statusText
    local statusColor
    if isReserved then
        statusText = getTextSafe("ads_ingame_menu_inv_reserved", "Reserved")
        statusColor = { 0.72, 0.44, 0.08, 1 }
    elseif isUsed then
        statusText = getTextSafe("ads_ingame_menu_inv_used_short", "used")
        statusColor = { 0.32, 0.32, 0.34, 1 }
    else
        statusText = getTextSafe("ads_ingame_menu_inv_new_short", "new")
        statusColor = (ADS_Utils ~= nil and ADS_Utils.VALUE_BADGE_COLORS ~= nil
            and ADS_Utils.VALUE_BADGE_COLORS.ideal) or { 0.10, 0.45, 0.16, 1 }
    end

    if isReserved or string.upper(tostring(tier or "")) ~= "USED" then
        badges[#badges + 1] = { text = statusText, color = statusColor }
    end

    local parts = {}
    for _, b in ipairs(badges) do
        parts[#parts + 1] = b.text
    end
    local fallbackText = #parts > 0 and table.concat(parts, " · ") or statusText
    local fallbackColor = tierBadge ~= nil and tierBadge.color or statusColor
    return badges, fallbackText, fallbackColor
end

local function buildToolDetails(vehicle)
    if ADS_ToolCase ~= nil and ADS_ToolCase.isCase ~= nil and ADS_ToolCase.isCase(vehicle)
        and ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getUsedCount ~= nil then
        local used, total = ADS_VehicleToolBox.getUsedCount(vehicle)
        if total ~= nil and total > 0 then
            return string.format(getTextSafe("ads_ingame_menu_inv_detail_slots", "%d/%d slots"), used or 0, total)
        end
    end

    if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation ~= nil
        and ADS_FieldServiceSkid.isStation(vehicle)
        and ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getUsedCount ~= nil then
        local used, total = ADS_VehicleToolBox.getUsedCount(vehicle)
        if total ~= nil and total > 0 then
            return string.format(getTextSafe("ads_ingame_menu_inv_detail_slots", "%d/%d slots"), used or 0, total)
        end
    end

    local subpath = extractObjectSubpath(vehicle.configFileName) or ""
    if subpath == "objects/greasegun/greasegunitem.xml" and vehicle.getFillUnitFillLevel ~= nil then
        local grams = math.floor((tonumber(vehicle:getFillUnitFillLevel(1)) or 0) + 0.5)
        if grams > 0 then
            local unit = getTextSafe("ads_unit_gram_short", "g")
            return string.format("%d %s", grams, unit)
        end
        return getTextSafe("ads_ingame_menu_inv_detail_empty", "Empty")
    end

    if ADS_DrainPan ~= nil and ADS_DrainPan.isPan ~= nil and ADS_DrainPan.isPan(vehicle)
        and vehicle.getFillUnitFillLevel ~= nil then
        local liters = tonumber(vehicle:getFillUnitFillLevel(1)) or 0
        if liters > 0.05 then
            return string.format("%.1f %s", liters, getTextSafe("unit_literShort", "l"))
        end
        return getTextSafe("ads_ingame_menu_inv_detail_empty", "Empty")
    end

    if getSpec(vehicle, "adsOilDrainCart") ~= nil and vehicle.getFillUnitFillLevel ~= nil then
        local liters = tonumber(vehicle:getFillUnitFillLevel(1)) or 0
        local cap = tonumber(vehicle.getFillUnitCapacity ~= nil and vehicle:getFillUnitCapacity(1) or 0) or 0
        if cap > 0 then
            return string.format("%.0f / %.0f %s", liters, cap, getTextSafe("unit_literShort", "l"))
        end
    end

    if getSpec(vehicle, "adsOilDispenser") ~= nil and vehicle.getFillUnitFillLevel ~= nil then
        local liters = tonumber(vehicle:getFillUnitFillLevel(1)) or 0
        if liters > 0.05 then
            return string.format("%.0f %s", liters, getTextSafe("unit_literShort", "l"))
        end
        return getTextSafe("ads_ingame_menu_inv_detail_empty", "Empty")
    end

    return "-"
end

local function buildConsumableMeta(vehicle)
    local name = vehicle.getFullName ~= nil and vehicle:getFullName() or (vehicle.getName ~= nil and vehicle:getName()) or ""
    local classText = "-"
    local classColor = nil
    local qtyText = "1"
    local badgeList = {}
    local litersUnit = getTextSafe("unit_literShort", "l")

    -- Canisters (10 l / 30 l)
    if ADS_Canisters ~= nil and ADS_Canisters.getCanisterFluid ~= nil then
        local fillType, level, capacity, info = ADS_Canisters.getCanisterFluid(vehicle)
        if fillType ~= nil then
            local key = info ~= nil and CANISTER_NAME_KEYS[info.consumableKey] or nil
            if key ~= nil then
                name = getTextSafe(key, name)
            end
            if info ~= nil and info.tier ~= nil then
                local tierBadge = makeTierBadge("consumable", info.tier)
                if tierBadge ~= nil then
                    badgeList[#badgeList + 1] = tierBadge
                    classText = tierBadge.text
                    classColor = tierBadge.color
                end
            end
            qtyText = string.format("%.1f / %.0f %s", tonumber(level) or 0, tonumber(capacity) or 0, litersUnit)
            return name, classText, classColor, qtyText, badgeList
        end
    end

    -- Consumable packs (batteries, air filters, canister pallets)
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        local partState = ADS_ConsumablePack.getPartState ~= nil and ADS_ConsumablePack.getPartState(vehicle) or nil
        local _, _, count = ADS_ConsumablePack.getSelection(vehicle)
        count = count or 1
        if partState ~= nil then
            local labels = {}
            local sizeBadge = makeSizeBadge(partState.grade)
            if sizeBadge ~= nil then
                badgeList[#badgeList + 1] = sizeBadge
                labels[#labels + 1] = sizeBadge.text
            end
            local tierBadge = makeTierBadge("consumable", partState.quality)
            if tierBadge ~= nil then
                badgeList[#badgeList + 1] = tierBadge
                labels[#labels + 1] = tierBadge.text
                classColor = tierBadge.color
            end
            if #labels > 0 then
                classText = table.concat(labels, " · ")
            end
            if partState.targetId == "battery" or partState.targetId == "airFilter" then
                local isUsed = (partState.health ~= nil and partState.health < 0.999)
                    or (partState.permanentClogging ~= nil and partState.permanentClogging > 0.001)
                    or (partState.clogging ~= nil and partState.clogging > 0.001)
                if count > 1 then
                    qtyText = string.format("%d %s", count, getTextSafe("ads_ingame_menu_inv_pcs", "pcs"))
                elseif isUsed then
                    qtyText = string.format("1 (%s)", getTextSafe("ads_ingame_menu_inv_used_short", "used"))
                else
                    qtyText = string.format("1 %s", getTextSafe("ads_ingame_menu_inv_pcs", "pcs"))
                end
            else
                -- Canister pallet
                local litersPerItem = vehicle.spec_adsConsumablePack ~= nil
                    and vehicle.spec_adsConsumablePack.litersPerItem
                    or (getSpec(vehicle, "adsConsumablePack") and getSpec(vehicle, "adsConsumablePack").litersPerItem)
                    or 10
                qtyText = string.format("%d × %.0f %s", count, litersPerItem, litersUnit)
            end
        end
        return name, classText, classColor, qtyText, badgeList
    end

    -- Barrel pallets (fresh and waste)
    local barrelSpec = getSpec(vehicle, "adsBarrelPallet")
    if barrelSpec ~= nil then
        local totalLiters = 0
        if barrelSpec.independentWasteDrums and vehicle.getFillUnits ~= nil then
            for index in ipairs(vehicle:getFillUnits()) do
                totalLiters = totalLiters + (tonumber(vehicle:getFillUnitFillLevel(index)) or 0)
            end
        elseif vehicle.getFillUnitFillLevel ~= nil then
            totalLiters = tonumber(vehicle:getFillUnitFillLevel(1)) or 0
        end

        local drumCount = ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getBarrelCount ~= nil
            and ADS_BarrelPallet.getBarrelCount(vehicle) or 0

        if ADS_UsedFluids ~= nil and ADS_UsedFluids.isPallet ~= nil and ADS_UsedFluids.isPallet(vehicle) then
            local wasteText = getTextSafe("ads_ingame_menu_inv_waste", "Waste")
            local wasteColor = { 0.32, 0.32, 0.34, 1 }
            badgeList[#badgeList + 1] = { text = wasteText, color = wasteColor }
            classText = wasteText
            classColor = wasteColor
        elseif vehicle.getFillUnitFillType ~= nil then
            local fillType = vehicle:getFillUnitFillType(1)
            local info = ADS_Canisters ~= nil and ADS_Canisters.getFluidInfo ~= nil
                and ADS_Canisters.getFluidInfo(fillType) or nil
            if info ~= nil and info.tier ~= nil then
                local tierBadge = makeTierBadge("consumable", info.tier)
                if tierBadge ~= nil then
                    badgeList[#badgeList + 1] = tierBadge
                    classText = tierBadge.text
                    classColor = tierBadge.color
                end
            end
        end
        qtyText = string.format("%.0f %s (%d)", totalLiters, litersUnit, drumCount)
        return name, classText, classColor, qtyText, badgeList
    end

    -- Grease box
    local greaseBoxSpec = getSpec(vehicle, "adsGreaseBox")
    if greaseBoxSpec ~= nil then
        local count = ADS_GreaseBox ~= nil and ADS_GreaseBox.getCartridgeCount ~= nil
            and ADS_GreaseBox.getCartridgeCount(vehicle) or 0
        local maxCount = greaseBoxSpec.slotCount or 10
        if vehicle.getFillUnitFillType ~= nil and ADS_Consumables ~= nil and ADS_Consumables.GREASE_FILL_TYPES ~= nil
            and g_fillTypeManager ~= nil then
            local fillName = g_fillTypeManager:getFillTypeNameByIndex(vehicle:getFillUnitFillType(1))
            local tier = fillName ~= nil and ADS_Consumables.GREASE_FILL_TYPES[fillName] or nil
            if tier ~= nil then
                local tierBadge = makeTierBadge("grease", tier)
                if tierBadge ~= nil then
                    badgeList[#badgeList + 1] = tierBadge
                    classText = tierBadge.text
                    classColor = tierBadge.color
                end
            end
        end
        qtyText = string.format("%d / %d", count, maxCount)
        return name, classText, classColor, qtyText, badgeList
    end

    -- Single grease cartridge
    if ADS_Canisters ~= nil and ADS_Canisters.isGreaseCartridgeItem ~= nil
        and ADS_Canisters.isGreaseCartridgeItem(vehicle) then
        if vehicle.getFillUnitFillType ~= nil and ADS_Consumables ~= nil and ADS_Consumables.GREASE_FILL_TYPES ~= nil
            and g_fillTypeManager ~= nil then
            local fillName = g_fillTypeManager:getFillTypeNameByIndex(vehicle:getFillUnitFillType(1))
            local tier = fillName ~= nil and ADS_Consumables.GREASE_FILL_TYPES[fillName] or nil
            if tier ~= nil then
                local tierBadge = makeTierBadge("grease", tier)
                if tierBadge ~= nil then
                    badgeList[#badgeList + 1] = tierBadge
                    classText = tierBadge.text
                    classColor = tierBadge.color
                end
            end
        end
        local grams = vehicle.getFillUnitFillLevel ~= nil and tonumber(vehicle:getFillUnitFillLevel(1)) or 400
        qtyText = string.format("%.0f %s", grams or 400, getTextSafe("ads_unit_gram_short", "g"))
        return name, classText, classColor, qtyText, badgeList
    end

    return name, classText, classColor, qtyText, badgeList
end

local function buildOwnedModelSet(farmId)
    local ownedModels = {}
    local vehicles = g_currentMission ~= nil and g_currentMission.vehicleSystem ~= nil
        and g_currentMission.vehicleSystem.vehicles or nil
    if vehicles == nil then
        return ownedModels
    end
    for _, vehicle in pairs(vehicles) do
        if vehicle ~= nil and not vehicle.isDeleted and isVehicleOwnedByFarm(vehicle, farmId)
            and vehicle.configFileName ~= nil and M.classifyVehicle(vehicle) == nil then
            ownedModels[normalizePath(vehicle.configFileName)] = true
        end
    end
    return ownedModels
end

local function buildVehicleEntry(vehicle, category, referencePlayer, ownedModels)
    local locInfo = M.getLocationInfo(vehicle, referencePlayer)
    local storeItem = getStoreItem(vehicle.configFileName)
    local quote = M.getSellQuote(vehicle)
    local sellPrice = quote ~= nil and quote.payout or 0
    local farmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or nil

    local entry = {
        object = vehicle,
        uniqueId = vehicle.uniqueId,
        category = category,
        isStorage = false,
        storeItem = storeItem,
        imageFilename = storeItem ~= nil and storeItem.imageFilename or nil,
        iconFilename = getVehicleIconPath(vehicle, category),
        locationInfo = locInfo,
        location = locInfo.location,
        locationText = M.formatLocationText(locInfo),
        worldX = locInfo.worldX,
        worldZ = locInfo.worldZ,
        distance = locInfo.distance,
        sellPrice = sellPrice,
        isDisposal = quote ~= nil and quote.isDisposal == true,
        canTeleport = M.canTeleport(vehicle, farmId),
        canSell = M.canSell(vehicle, farmId)
    }

    if category == M.CATEGORY.TOOLS then
        entry.name = vehicle.getFullName ~= nil and vehicle:getFullName()
            or (vehicle.getName ~= nil and vehicle:getName()) or ""
        entry.detailText = buildToolDetails(vehicle)
    elseif category == M.CATEGORY.CONSUMABLES then
        local name, classText, classColor, qtyText, badgeList = buildConsumableMeta(vehicle)
        entry.name = name
        entry.classText = classText
        entry.classColor = classColor
        entry.quantityText = qtyText
        entry.badges = badgeList
    elseif category == M.CATEGORY.PARTS then
        local state = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.getState ~= nil
            and ADS_SparePartsBox.getState(vehicle) or {}
        local def = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
            and ADS_Components.getComponentDefinition(state.componentId) or nil
        local partName = vehicle.getName ~= nil and vehicle:getName()
            or (def ~= nil and def.name ~= nil and getTextSafe(def.name, state.componentId))
            or (vehicle.getFullName ~= nil and vehicle:getFullName()) or ""
        local vehicleLabel = state.vehicleName or ""
        if state.brandName ~= nil and state.brandName ~= "" and state.brandName ~= "NONE"
            and vehicleLabel ~= "" and not vehicleLabel:find(state.brandName, 1, true) then
            vehicleLabel = state.brandName .. " " .. vehicleLabel
        end
        local isReserved = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isReserved ~= nil
            and ADS_SparePartsBox.isReserved(vehicle)
        local isUsed = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isUsedPart ~= nil
            and ADS_SparePartsBox.isUsedPart(vehicle) or (state.isUsed == true or state.tier == "USED")
        local isLooseFilter = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isLooseFilter ~= nil
            and ADS_SparePartsBox.isLooseFilter(vehicle)
        local badgeList, statusText, statusColor = buildPartBadges(state.tier, isLooseFilter, isReserved, isUsed)
        local normModel = normalizePath(state.vehicleModel)
        entry.name = partName
        entry.vehicleLabel = vehicleLabel ~= "" and vehicleLabel or "-"
        entry.hasMatchingVehicle = normModel == "" or ownedModels[normModel] == true
        entry.badges = badgeList
        entry.statusText = statusText
        entry.statusColor = statusColor
        entry.isReserved = isReserved
    end

    return entry
end

local function buildStorageEntry(storageObject, placeable, category, referencePlayer, ownedModels)
    local xmlFilename = storageObject.getXMLFilename ~= nil and storageObject:getXMLFilename() or nil
    if xmlFilename == nil then
        return nil
    end

    local storeItem = getStoreItem(xmlFilename)
    local parsed = parseStoredItemStateXml(storageObject.adsItemState)
    local placeableName = placeable.getName ~= nil and placeable:getName()
        or (placeable.storeItem ~= nil and placeable.storeItem.name)
        or getTextSafe("ads_ingame_menu_inv_storage_default", "Pallet storage")
    local sx, _, sz = getVehiclePosition(placeable)
    local px, _, pz = getPlayerWorldPosition(referencePlayer)
    local locInfo = {
        location = M.LOCATION.STORAGE,
        storageName = placeableName,
        worldX = sx,
        worldZ = sz,
        distance = getHorizontalDistance(px, pz, sx, sz)
    }

    local baseName = storeItem ~= nil and storeItem.name or xmlFilename
    local subpath = extractObjectSubpath(xmlFilename) or ""
    local iconPath = category == M.CATEGORY.TOOLS and resolveToolIconPath(subpath)
        or (storeItem ~= nil and storeItem.imageFilename)
        or resolveIconPath(ICON_PART_FALLBACK)

    local entry = {
        object = nil,
        uniqueId = "storage:" .. tostring(placeable.uniqueId or placeable) .. ":" .. tostring(xmlFilename),
        category = category,
        isStorage = true,
        storeItem = storeItem,
        imageFilename = storeItem ~= nil and storeItem.imageFilename or nil,
        iconFilename = iconPath,
        locationInfo = locInfo,
        location = M.LOCATION.STORAGE,
        locationText = M.formatLocationText(locInfo),
        worldX = sx,
        worldZ = sz,
        distance = locInfo.distance,
        sellPrice = 0,
        isDisposal = false,
        canTeleport = false,
        canSell = false
    }

    if category == M.CATEGORY.TOOLS then
        entry.name = baseName
        entry.detailText = "-"
    elseif category == M.CATEGORY.CONSUMABLES then
        entry.name = baseName
        entry.classText = "-"
        entry.badges = {}
        local packCount = parsed.pack ~= nil and parsed.pack.remainingCount or nil
        if packCount ~= nil then
            entry.quantityText = string.format("%d %s", packCount, getTextSafe("ads_ingame_menu_inv_pcs", "pcs"))
        else
            entry.quantityText = "1"
        end
    elseif category == M.CATEGORY.PARTS then
        local part = parsed.part or {}
        local def = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
            and part.componentId ~= nil and ADS_Components.getComponentDefinition(part.componentId) or nil
        local partName = def ~= nil and def.name ~= nil and getTextSafe(def.name, baseName) or baseName
        if part.componentId ~= nil then
            entry.iconFilename = resolveIconPath(ICON_CONSUMABLES .. part.componentId .. ".dds")
                or resolveIconPath(ICON_COMPONENTS .. part.componentId .. ".dds")
                or iconPath
        end
        local vehicleLabel = part.vehicleName or ""
        if part.brandName ~= nil and part.brandName ~= "" and part.brandName ~= "NONE"
            and vehicleLabel ~= "" and not vehicleLabel:find(part.brandName, 1, true) then
            vehicleLabel = part.brandName .. " " .. vehicleLabel
        end
        local isUsed = part.isUsed == true or part.tier == "USED"
        local isLooseFilter = matchesAnyPrefix(extractObjectSubpath(xmlFilename) or "", {
            "objects/engineoilfilter/", "objects/fuelfilter/", "objects/hydraulicoilfilter/"
        })
        local badgeList, statusText, statusColor = buildPartBadges(part.tier, isLooseFilter, false, isUsed)
        local normModel = normalizePath(part.vehicleModel)
        entry.name = partName
        entry.vehicleLabel = vehicleLabel ~= "" and vehicleLabel or "-"
        entry.hasMatchingVehicle = normModel == "" or ownedModels[normModel] == true
        entry.badges = badgeList
        entry.statusText = statusText
        entry.statusColor = statusColor
    end

    return entry
end

-- ==========================================================
--                        COLLECTION
-- ==========================================================

function M.collectItems(farmId, referencePlayer)
    local result = {
        tools = {},
        consumables = {},
        parts = {}
    }

    local mission = g_currentMission
    if mission == nil or farmId == nil or farmId == 0 then
        return result
    end

    local ownedModels = buildOwnedModelSet(farmId)
    local access = mission.accessHandler

    local vehicles = mission.vehicleSystem ~= nil and mission.vehicleSystem.vehicles or nil
    if vehicles ~= nil then
        for _, vehicle in pairs(vehicles) do
            if isVehicleOwnedByFarm(vehicle, farmId)
                and (access == nil or access.canPlayerAccess == nil or access:canPlayerAccess(vehicle, referencePlayer) ~= false)
                and not (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale ~= nil
                    and ADS_UsedVehicles.isVehicleForSale(vehicle)) then
                local category = M.classifyVehicle(vehicle)
                if category ~= nil and result[category] ~= nil then
                    table.insert(result[category], buildVehicleEntry(vehicle, category, referencePlayer, ownedModels))
                end
            end
        end
    end

    local placeables = mission.placeableSystem ~= nil and mission.placeableSystem.placeables or nil
    if placeables ~= nil then
        for _, placeable in pairs(placeables) do
            if placeable ~= nil and not placeable.isDeleted and isVehicleOwnedByFarm(placeable, farmId)
                and placeable.spec_objectStorage ~= nil and placeable.spec_objectStorage.storedObjects ~= nil then
                for _, storedObject in ipairs(placeable.spec_objectStorage.storedObjects) do
                    local xmlFilename = storedObject ~= nil and storedObject.getXMLFilename ~= nil
                        and storedObject:getXMLFilename() or nil
                    local category = M.classifyConfigFilename(xmlFilename)
                    if category ~= nil and result[category] ~= nil then
                        local entry = buildStorageEntry(storedObject, placeable, category, referencePlayer, ownedModels)
                        if entry ~= nil then
                            table.insert(result[category], entry)
                        end
                    end
                end
            end
        end
    end

    local function sortEntries(a, b)
        local na = string.lower(tostring(a.name or ""))
        local nb = string.lower(tostring(b.name or ""))
        if na ~= nb then
            return na < nb
        end
        return tostring(a.uniqueId or "") < tostring(b.uniqueId or "")
    end

    table.sort(result.tools, sortEntries)
    table.sort(result.consumables, sortEntries)
    table.sort(result.parts, sortEntries)

    return result
end

-- ==========================================================
--                     SERVER ACTIONS
-- ==========================================================

local function computeTeleportPose(player)
    local cfg = ADS_Config ~= nil and ADS_Config.INVENTORY_MENU or {}
    local forwardDist = tonumber(cfg.TELEPORT_FORWARD_DISTANCE) or 2.0
    local heightOffset = tonumber(cfg.TELEPORT_HEIGHT_OFFSET) or 0.15

    if player.getIsInVehicle ~= nil and player:getIsInVehicle() and player.getCurrentVehicle ~= nil then
        local currentVehicle = player:getCurrentVehicle()
        if currentVehicle ~= nil and not currentVehicle.isDeleted then
            local x, y, z = ADS_Utils.getDropPositionBesideVehicle(currentVehicle, 0)
            local _, rotY = 0, 0
            if currentVehicle.rootNode ~= nil and currentVehicle.rootNode ~= 0 and getWorldRotation ~= nil then
                _, rotY = getWorldRotation(currentVehicle.rootNode)
            end
            return x, y, z, rotY or 0
        end
    end

    local x, y, z
    local rotY = 0
    if player.rootNode ~= nil and player.rootNode ~= 0 and localToWorld ~= nil then
        x, y, z = localToWorld(player.rootNode, 0, 0, forwardDist)
        if getWorldRotation ~= nil then
            _, rotY = getWorldRotation(player.rootNode)
        end
    elseif player.getPosition ~= nil then
        local px, py, pz = player:getPosition()
        local yaw = player.getYaw ~= nil and player:getYaw() or 0
        rotY = yaw or 0
        if px ~= nil then
            x = px - math.sin(rotY) * forwardDist
            y = py
            z = pz - math.cos(rotY) * forwardDist
        end
    end

    if x == nil then
        return nil
    end

    if g_terrainNode ~= nil and getTerrainHeightAtWorldPos ~= nil then
        local terrainY = getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z)
        y = math.max(y or terrainY, terrainY) + heightOffset
    else
        y = (y or 0) + heightOffset
    end

    return x, y, z, rotY or 0
end

function M.teleportToPlayerServer(vehicle, player)
    if g_server == nil or player == nil or player.isDeleted then
        return false
    end

    local farmId = player.farmId or (player.getFarmId ~= nil and player:getFarmId() or nil)
    if not M.canTeleport(vehicle, farmId) then
        return false
    end

    local x, y, z, rotY = computeTeleportPose(player)
    if x == nil or vehicle.setAbsolutePosition == nil then
        return false
    end

    vehicle:setAbsolutePosition(x, y, z, 0, rotY, 0)
    for _, component in ipairs(vehicle.components or {}) do
        if component.node ~= nil and component.node ~= 0 then
            if setLinearVelocity ~= nil then
                setLinearVelocity(component.node, 0, 0, 0)
            end
            if setAngularVelocity ~= nil then
                setAngularVelocity(component.node, 0, 0, 0)
            end
        end
    end
    if vehicle.raiseActive ~= nil then
        vehicle:raiseActive()
    end

    return true
end

function M.sellItemServer(vehicle, farmId, userId, isMasterUser)
    if g_server == nil or not M.canSell(vehicle, farmId) then
        return false
    end

    if not isUserFarmAuthorized(farmId, userId, isMasterUser) then
        return false
    end

    local quote = M.getSellQuote(vehicle)
    if quote == nil then
        return false
    end

    local payout = tonumber(quote.payout) or 0
    if payout ~= 0 and g_currentMission ~= nil and g_currentMission.addMoney ~= nil then
        local moneyType = payout >= 0 and (MoneyType ~= nil and MoneyType.SOLD_VEHICLES or nil)
            or (MoneyType ~= nil and MoneyType.OTHER or nil)
        g_currentMission:addMoney(payout, farmId, moneyType, true, true)
    end

    if ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.removeStoredItemServer ~= nil then
        ADS_VehicleToolBox.removeStoredItemServer(vehicle, true)
    end

    if vehicle.delete ~= nil then
        vehicle:delete()
    end

    return true
end
