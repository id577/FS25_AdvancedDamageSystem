-- ==========================================================
--                         INVENTORY
-- ==========================================================
-- Collects, classifies, locates, teleports and sells ADS tools, equipment,
-- consumables and spare parts owned by a farm for the in-game menu.
--
-- Categories:
--   * tools       - hand tools, tool case, drain pan, jacks, large equipment
--   * consumables - canisters, barrel pallets, waste drums, grease boxes and
--                   cartridges, chain oil bottles and boxes, batteries and air filters
--   * parts       - spare parts boxes and model-bound filters (oil, fuel,
--                   hydraulic)
--
-- Portable equipment and delivery boxes are vehicles. Once mounted, the
-- equipment is listed from the farm's placeables and managed in construction.
-- Construction previews and the placement wrappers of portable heaters
-- never become separate inventory entries.
--
-- A pump mounted on a drum is connected at the pallet position.
-- Drum pallets are named and grouped by their contents, not by the fluid they
-- were bought with; pallets with different fluids or empty drums stand alone.
-- Stored loose canisters use the warehouse's saved fill type and volume.
-- A canister in an accessible farm container keeps its loose resale value.
-- The confirmed offer is bound to the container and slot until settlement.
-- Single source of truth for classification, location resolution, teleport
-- eligibility and remote sale valuation used by GUI, network events and tests.
-- Filled waste drums use dealer handover rules even from the inventory.
-- The server quotes and rechecks the operation, amount and contents before
-- settlement, including trolley drum provenance and whether a waste
-- handover takes the container. A handover never sells remaining fresh stock.
-- getItemIcon gives every window the same picture of an item.
-- Tools also carry their purpose and what they hold (slots, litres or grams).
-- Equipment does not wear, and only what the shop leases (allowLeasing in its
-- XML) stays leased; settleEquipmentServer applies both to older saves at
-- mission start.
-- buildSummary (values and fluid stock) and getStoredItems read the collected entries only.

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
    PARTS_PALLET = "partsPallet",
    MOUNTED = "mounted",
    INSTALLED = "installed",
    CONNECTED = "connected",
    STORAGE = "storage"
}

local ICON_CONSUMABLES = "images/icons/service/consumables/"

-- Field service station or tri-wall parts pallet (lockers of ADS_VehicleToolBox).
local function isLocker(vehicle)
    if ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.isLocker ~= nil then
        return ADS_VehicleToolBox.isLocker(vehicle)
    end
    return ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation ~= nil
        and ADS_FieldServiceSkid.isStation(vehicle)
end
local ICON_PART_FALLBACK = "images/icons/workshop/workshop_part_replacement.dds"
local ICON_TOOL_FALLBACK = "images/icons/workshop/workshop_repair.dds"
local ICON_TOOL_CASE = "images/icons/service/toolCase.dds"
local ICON_EMPTY_CANISTER = "images/icons/inventory/emptyCanister.dds"
local ICON_EMPTY_DRUM = "images/icons/inventory/emptyDrum.dds"
local ICON_EMPTY_PALLET = "images/icons/inventory/emptyPallet.dds"
local ICON_DRUM_PALLET = "images/icons/inventory/drumPallet.dds"
local ICON_USED_OIL = "images/icons/inventory/usedOil.dds"
local ICON_USED_FLUIDS = "images/icons/inventory/usedFluids.dds"
local ICON_CARTRIDGE = "images/icons/service/radial/greaseCartridge.dds"
local ICON_GREASE_BOX = "images/icons/inventory/greaseCartridgesBox.dds"
local ICON_CHAIN_OIL = ICON_CONSUMABLES .. "chainOil.dds"
local LEVER_OILER = "objects/chainservice/leveroiler.xml"
local CHAIN_OIL_PACKS = {
    ["objects/chainservice/chainoil.xml"] = 1,
    ["objects/chainservice/chainoilbox5.xml"] = 5,
    ["objects/chainservice/chainoilbox10.xml"] = 10
}
local ICON_DIESEL = ICON_CONSUMABLES .. "diesel.dds"
local ICON_CONSUMABLE_FALLBACK = "images/icons/workshop/workshop_consumables.dds"

local TOOL_ICONS = {
    [LEVER_OILER] = "images/icons/service/leverOiler.dds",
    toolbox = ICON_TOOL_CASE,
    greasegun = "images/icons/workshop/workshop_lubrication.dds",
    airgun = "images/icons/service/radial/airBlower.dds",
    batterytester = "images/icons/service/batteryTester.dds",
    jumpercables = "images/icons/service/jumperCables.dds",
    drumpump = "images/icons/inventory/drumPump.dds",
    drainpan = "images/icons/inventory/portableDrainPan.dds",
    tractorjack = "images/icons/inventory/floorJack.dds",
    farmjack = "images/icons/inventory/ramJack.dds",
    aircompressor = "images/icons/inventory/airCompressor.dds",
    dieselgenerator = "images/icons/inventory/dieselGenerator.dds",
    oildispenser = "images/icons/inventory/oilDispenserTrolley.dds",
    drumtrolley = "images/icons/inventory/drumTrolley.dds",
    oildraincart = "images/icons/inventory/fluidDrainCart.dds",
    mobilecharger = "images/icons/inventory/mobileCharger.dds",
    ["objects/mobilecharger/bs140.xml"] = "images/pictures/store/bs140.dds",
    fieldserviceskid = "images/icons/inventory/fieldServiceStation.dds",
    superdutyworkshop = "images/icons/inventory/fieldServiceStation.dds",
    ivecodaily = "images/icons/inventory/ivecoDaily.dds",
    triwallpallet = "images/icons/inventory/partsPallet.dds",
    servicecart = "images/icons/inventory/serviceCart.dds"
}

local TOOL_TYPE_NAMES = {
    adsToolBox = true,
    adsDrainPan = true,
    adsPushableTractorJack = true,
    adsPushableOilDispenser = true,
    adsPushableDrumTrolley = true,
    adsPushableMobileCharger = true,
    adsPortableCharger = true,
    adsPushableAirCompressor = true,
    adsPushableDieselGenerator = true,
    adsWasteOilGeneratorDelivery = true,
    adsPushableOilDrainCart = true,
    adsPushableServiceCart = true,
    adsFieldServiceSkid = true
}

-- A placeable must never pass the vehicle sale or reset checks. Keep the
-- physical shop items separate from their installed counterparts.
local EQUIPMENT = {
    ["objects/roomheaters/m03.xml"] = "portable",
    ["objects/roomheaters/m15.xml"] = "portable",
    ["objects/roomheaters/m60.xml"] = "portable",
    ["objects/roomheaters/w03_delivery.xml"] = "box",
    ["objects/roomheaters/w15_delivery.xml"] = "box",
    ["objects/roomheaters/w60_delivery.xml"] = "box",
    ["objects/thermometers/t10box.xml"] = "box",
    ["objects/thermometers/t20mbox.xml"] = "box",
    ["objects/electricitymeter/em100box.xml"] = "box",
    ["objects/poweroutlets/walloutletbox.xml"] = "box",
    ["objects/poweroutlets/powerpostbox.xml"] = "box",
    ["objects/wo8/wo8_delivery.xml"] = "box",
    ["objects/roomheaters/w03.xml"] = "installed",
    ["objects/roomheaters/w15.xml"] = "installed",
    ["objects/roomheaters/w60.xml"] = "installed",
    ["objects/thermometers/t10.xml"] = "installed",
    ["objects/thermometers/t20m.xml"] = "installed",
    ["objects/electricitymeter/em100.xml"] = "installed",
    ["objects/poweroutlets/walloutlet.xml"] = "installed",
    ["objects/poweroutlets/walloutlet3.xml"] = "installed",
    ["objects/poweroutlets/walloutlet5.xml"] = "installed",
    ["objects/poweroutlets/powerpost.xml"] = "installed",
    ["objects/poweroutlets/powerpost3.xml"] = "installed",
    ["objects/poweroutlets/powerpost5.xml"] = "installed",
    ["objects/wo8/wo8.xml"] = "installed"
}

-- What a tool is for, by its file or its object folder (ads_inv_purpose_*).
local TOOL_PURPOSES = {
    [LEVER_OILER] = "lubrication",
    ["objects/toolbox/impactwrenchitem.xml"] = "repair",
    ["objects/toolbox/ratchetitem.xml"] = "drain",
    ["objects/toolbox/filterpliersitem.xml"] = "filters",
    toolbox = "storage",
    servicecart = "storage",
    triwallpallet = "storage",
    fieldserviceskid = "service",
    superdutyworkshop = "service",
    ivecodaily = "service",
    roomheaters = "heating",
    thermometers = "temperature",
    electricitymeter = "electrics",
    poweroutlets = "electrics",
    greasegun = "lubrication",
    airgun = "cleaning",
    airblower = "cleaning",
    aircompressor = "cleaning",
    dieselgenerator = "electrics",
    wo8 = "electrics",
    batterytester = "electrics",
    jumpercables = "electrics",
    mobilecharger = "electrics",
    drumpump = "fluids",
    drumtrolley = "fluids",
    oildispenser = "fluids",
    drainpan = "drain",
    drainhose = "drain",
    oildraincart = "drain",
    tractorjack = "lifting",
    farmjack = "lifting"
}

local PARTS_PATH_PREFIXES = {
    "objects/sparepartsbox/",
    "objects/engineoilfilter/",
    "objects/fuelfilter/",
    "objects/hydraulicoilfilter/"
}

local FILTER_ICON_IDS = {
    engineoilfilter = "oilFilter",
    fuelfilter = "fuelFilter",
    hydraulicoilfilter = "hydraulicOilFilter"
}

-- Use item-specific symbols in the consumables list regardless of the store thumbnail.
local CONSUMABLE_ICON_OVERRIDES = {
    ["objects/airfilter/airfilter.xml"] = ICON_CONSUMABLES .. "airFilter.dds",
    ["objects/greasecartridge/greasecartridgebox.xml"] = ICON_GREASE_BOX,
    ["objects/greasecartridge/greasecartridgebox5.xml"] = ICON_GREASE_BOX,
    ["objects/oilbarrel/usedoil.xml"] = ICON_USED_OIL,
    ["objects/oilbarrel/usedcoolant.xml"] = ICON_USED_FLUIDS
}

for filename in pairs(CHAIN_OIL_PACKS) do CONSUMABLE_ICON_OVERRIDES[filename] = ICON_CHAIN_OIL end

local CONSUMABLE_PATH_PREFIXES = {
    "objects/canister/",
    "objects/dieselcan20/",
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
    gearOil = "ads_ws_consumable_gear_oil",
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

local function getObjectFolder(subpath)
    return subpath:match("^objects/([^/]+)/")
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

local function getStoreImage(storeItem)
    local filename = storeItem ~= nil and storeItem.imageFilename or nil
    if filename == nil or filename == ""
        or normalizePath(filename):match("images/icons/mod/icon_ads%.dds$")
        or (fileExists ~= nil and not fileExists(filename)) then
        return nil
    end
    return filename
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

    if EQUIPMENT[subpath] == "portable" or EQUIPMENT[subpath] == "box"
        or TOOL_ICONS[subpath] ~= nil or TOOL_ICONS[getObjectFolder(subpath)] ~= nil then
        return M.CATEGORY.TOOLS
    end

    if CHAIN_OIL_PACKS[subpath] ~= nil or matchesAnyPrefix(subpath, CONSUMABLE_PATH_PREFIXES) then
        return M.CATEGORY.CONSUMABLES
    end

    return nil
end

function M.classifyVehicle(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion then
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
    if subpath == nil or EQUIPMENT[subpath] == "installed" then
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
        or isLocker(vehicle)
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

    if ADS_MainsCord ~= nil and ADS_MainsCord.getIsOut(vehicle) then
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
        if ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getPumpSockets ~= nil
            and ADS_BarrelPallet.getPumpSockets(container) ~= nil then
            loc = M.LOCATION.CONNECTED
        elseif ADS_ToolCase ~= nil and ADS_ToolCase.isCase ~= nil and ADS_ToolCase.isCase(container) then
            loc = M.LOCATION.TOOLCASE
        elseif ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation ~= nil
            and ADS_FieldServiceSkid.isStation(container) then
            loc = M.LOCATION.SKID
        elseif ADS_TriWallPallet ~= nil and ADS_TriWallPallet.isPallet ~= nil
            and ADS_TriWallPallet.isPallet(container) then
            loc = M.LOCATION.PARTS_PALLET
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

-- The distance on the ground is left out where it has its own field.
function M.formatLocationText(locInfo, hideDistance)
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
    elseif loc == M.LOCATION.PARTS_PALLET then
        return getTextSafe("ads_ingame_menu_inv_loc_parts_pallet", "In parts pallet")
    elseif loc == M.LOCATION.MOUNTED then
        if locInfo.mountName ~= nil and locInfo.mountName ~= "" then
            return string.format(getTextSafe("ads_ingame_menu_inv_loc_mounted_name", "On: %s"),
                locInfo.mountName)
        end
        return getTextSafe("ads_ingame_menu_inv_loc_mounted", "On trailer / vehicle")
    elseif loc == M.LOCATION.INSTALLED then
        return getTextSafe("ads_ingame_menu_inv_loc_installed", "Installed")
    elseif loc == M.LOCATION.CONNECTED then
        return getTextSafe("ads_ingame_menu_inv_loc_connected", "Connected / in use")
    elseif loc == M.LOCATION.STORAGE then
        return string.format(getTextSafe("ads_ingame_menu_inv_loc_storage", "Storage: %s"),
            locInfo.storageName or "")
    end

    if locInfo.distance ~= nil and not hideDistance then
        return string.format(getTextSafe("ads_ingame_menu_inv_loc_ground_dist", "On ground · %s"),
            ADS_Units.format(locInfo.distance, "m", nil, 0))
    end
    return getTextSafe("ads_ingame_menu_inv_loc_ground", "On ground")
end

-- Items inside a container are listed under its own name.
local function getPlaceText(locInfo)
    if locInfo.location ~= M.LOCATION.CONNECTED and (locInfo.containerName or "") ~= "" then
        return locInfo.containerName
    end
    return M.formatLocationText(locInfo, true)
end

-- ==========================================================
--                     PRICING & RULES
-- ==========================================================

-- Parking also covers hand proxies and temporary reservations. Only a
-- confirmed storage slot permits valuation of a parked canister. Remote
-- inventory sales require access, but not proximity to the locker.
local function checkCanisterStorage(item, player, locInfo)
    local cans, box = ADS_Canisters, ADS_VehicleToolBox
    if cans == nil or cans.isCanister == nil or not cans.isCanister(item) then return true end
    if box ~= nil and box.isPendingItem ~= nil and box.isPendingItem(item) then return false end
    -- On clients locating a stored item scans the replicated containers.
    -- Reuse the location resolved for this row or this request only.
    local container
    if locInfo ~= nil then
        container = locInfo.container
    elseif box ~= nil and box.getStoredContainer ~= nil then
        container = box.getStoredContainer(item)
    end
    if container == nil then return not cans.isParked(item) end
    local farmId = item.getOwnerFarmId ~= nil and item:getOwnerFarmId() or item.ownerFarmId
    if not isVehicleOwnedByFarm(container, farmId) or container.isDeleting or container.markedForDeletion
        or (VehiclePropertyState ~= nil and container.propertyState == VehiclePropertyState.SHOP_CONFIG)
        or box.isContainer == nil or not box.isContainer(container)
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale ~= nil
            and ADS_UsedVehicles.isVehicleForSale(container))
        or (ADS_ObjectStorage ~= nil and ADS_ObjectStorage.isDisplayCopy ~= nil
            and ADS_ObjectStorage.isDisplayCopy(container))
        or (g_server ~= nil and not cans.isStored(item)) or cans.isWasteCanister(item) then
        return false
    end
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    if player ~= nil and access ~= nil and access.canPlayerAccess ~= nil
        and not access:canPlayerAccess(container, player) then
        return false
    end
    local slots, count = box.getSlots(container)
    for slot = 1, count do
        if slots[slot] == item then return true, container, slot end
    end
    return false
end

function M.getSellQuote(object, player, locInfo)
    if object == nil or object.isDeleted or object.isDeleting or object.markedForDeletion then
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
        -- Leased equipment belongs to the dealer: it is returned, not sold.
        local isLeased = VehiclePropertyState ~= nil and object.propertyState == VehiclePropertyState.LEASED
        if not isLeased and (basePrice > 0 or sellPrice > 0) then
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

    local allowed, container, slot = checkCanisterStorage(object, player, locInfo)
    if not allowed then return nil end

    -- Waste fluid pallets (used oil / used coolant / purchased waste drums)
    local isWastePallet = ADS_UsedFluids ~= nil and ADS_UsedFluids.isPallet ~= nil
        and ADS_UsedFluids.isPallet(object)
        and not (ADS_DrainPan ~= nil and ADS_DrainPan.isPan ~= nil and ADS_DrainPan.isPan(object))
    if isWastePallet then
        local action = ADS_UsedFluids.getPalletAction(object)
        if action ~= nil then
            local getQuote = action == ADS_UsedFluids.ACTION_DELIVER
                and ADS_UsedFluids.getDeliveryQuote or ADS_UsedFluids.getPickupQuote
            local quote = getQuote(object, { object })
            -- An unavailable waste container is not an empty pallet for resale.
            if quote == nil then return nil end
            return {payout = quote.total, isDisposal = quote.total < 0, wasteQuote = quote, wasteAction = action}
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
        local info = ADS_PartsShop.getResaleInfo(object, container ~= nil)
        if info ~= nil then
            local payout = math.floor((tonumber(info.value) or 0) * getPickupDiscountMultiplier() + 0.5)
            return {
                payout = math.max(payout, 0),
                resale = info,
                container = container,
                slot = slot,
                isDisposal = false
            }
        end
    end
    -- Never fall back to the parked object's native zero sale price.
    if container ~= nil then return nil end

    local barrelSpec = getSpec(object, "adsBarrelPallet")
    if barrelSpec ~= nil and ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getBarrelCount ~= nil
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

-- The quote checks storage itself. Keep the remaining rules separate so
-- building a row or settling a sale only resolves the storage slot once.
local function canSellObject(vehicle, farmId, locInfo)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion then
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
        or isLocker(vehicle) then
        if ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getUsedCount ~= nil
            and ADS_VehicleToolBox.getUsedCount(vehicle) > 0 then
            return false
        end
    end
    locInfo = locInfo or M.getLocationInfo(vehicle)
    if locInfo.location == M.LOCATION.HANDS or locInfo.location == M.LOCATION.CONNECTED then
        return false
    end
    return true, locInfo
end

function M.canSell(vehicle, farmId, player)
    local allowed, locInfo = canSellObject(vehicle, farmId)
    return allowed and checkCanisterStorage(vehicle, player, locInfo)
end

function M.canLocalPlayerSell(vehicle)
    local mission = g_currentMission
    local farmId = mission ~= nil and mission:getFarmId() or nil
    if not M.canSell(vehicle, farmId, g_localPlayer) then
        return false
    end
    return isUserFarmAuthorized(farmId, mission.playerUserId, mission.isMasterUser)
end

-- ==========================================================
--                     DISPLAY METADATA
-- ==========================================================

-- Unlike TOOL_ICONS, these folders include construction-only entries.
-- Only the specific models listed in EQUIPMENT are inventory items.
local EQUIPMENT_ICONS = {
    roomheaters = "images/icons/service/portableEquipment/roomHeater.dds",
    thermometers = "images/icons/inventory/thermometer.dds",
    electricitymeter = "images/icons/service/portableEquipment/em100Mount.dds",
    poweroutlets = "images/icons/service/powerPlug.dds",
    ["objects/wo8/wo8.xml"] = "images/pictures/store/wo8.dds",
    ["objects/wo8/wo8_delivery.xml"] = "images/pictures/store/wo8_delivery.dds"
}

local function resolveToolIcon(subpath)
    local folder = getObjectFolder(subpath)
    local iconRel = TOOL_ICONS[subpath] or TOOL_ICONS[folder] or EQUIPMENT_ICONS[subpath] or EQUIPMENT_ICONS[folder]
    local iconPath = resolveIconPath(iconRel)
    if iconPath ~= nil and iconRel == ICON_TOOL_CASE then
        for slot, filename in ipairs(ADS_Canisters.CASE_TOOL_ITEMS) do
            if subpath == string.lower(filename) then
                return iconPath, slot
            end
        end
        return iconPath, 0
    end
    return iconPath or resolveIconPath(ICON_TOOL_FALLBACK)
end

local function resolvePartIcon(subpath, componentId)
    if componentId == "" then
        componentId = nil
    end
    componentId = componentId or FILTER_ICON_IDS[getObjectFolder(subpath)] or ""
    return resolveIconPath(ICON_CONSUMABLES .. componentId .. ".dds")
        or resolveIconPath(ADS_Components.getComponentIconPath(componentId))
        or resolveIconPath(ICON_PART_FALLBACK)
end

-- Inventory group of a drum's fluid and, for service fluids, its fluid info.
local function getDrumFluidGroup(fillType)
    if fillType == nil then return nil end
    local info = ADS_Canisters ~= nil and ADS_Canisters.getFluidInfo ~= nil and ADS_Canisters.getFluidInfo(fillType) or nil
    if info ~= nil then return info.consumableKey, info end
    return fillType == ADS_UsedFluids.getFillTypeIndex("oil") and "usedOil" or "usedFluids"
end

local DRUM_WASTE_ICONS = { usedOil = ICON_USED_OIL, usedFluids = ICON_USED_FLUIDS }

local function hasDrums(vehicle)
    return ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getDrums ~= nil and ADS_BarrelPallet.getDrums(vehicle) ~= nil
end

-- The confirmation can arrive before a fill update on the client. Send
-- the same language-independent label used by the inventory row.
local function getDrumLabel(vehicle)
    local fillType, liters, isMixed = ADS_BarrelPallet.getContents(vehicle)
    if isMixed then return "ads_infohud_pallet_barrels", liters, nil, ICON_DRUM_PALLET, "Pallet of Drums" end
    if fillType == nil then
        if ADS_BarrelPallet.getBarrelCount(vehicle) == 0 then
            return "ads_infohud_pallet_empty", 0, nil, ICON_EMPTY_PALLET, "Empty Pallet"
        end
        return "ads_waste_drum_name", 0, nil, ICON_EMPTY_DRUM, "Empty Drum"
    end
    local fluidName = string.lower(g_fillTypeManager:getFillTypeNameByIndex(fillType) or "")
    return "ads_barrel_pallet_" .. string.gsub(fluidName, "^ads_", ""), liters, fillType
end

-- Name, group, fluid info, litres and icon (without a common fluid) of a pallet with independent drums.
local function getDrumPalletContents(vehicle)
    local key, liters, fillType, icon, fallback = getDrumLabel(vehicle)
    if fillType == nil then return getTextSafe(key, fallback), nil, nil, liters, icon end
    local groupKey, info = getDrumFluidGroup(fillType)
    return getTextSafe(key, g_fillTypeManager:getFillTypeTitleByIndex(fillType)), groupKey, info, liters
end

local function isLooseCanisterSubpath(subpath)
    return subpath == "objects/dieselcan20/dieselcan20.xml"
        or subpath:find("^objects/canister/items/") ~= nil
        or subpath:find("^objects/canister/[^/]+canister%.xml$") ~= nil
end

local function inferConsumableGroupFromSubpath(subpath)
    subpath = string.lower(subpath or "")
    if subpath == "objects/dieselcan20/dieselcan20.xml" then return "diesel", 20, nil end
    if CHAIN_OIL_PACKS[subpath] then return "chainOil", nil, CHAIN_OIL_PACKS[subpath] end
    local isCanister = isLooseCanisterSubpath(subpath)
    if subpath == "objects/oilbarrel/usedoil.xml" then
        return "usedOil", nil, nil
    elseif subpath == "objects/oilbarrel/usedcoolant.xml" then
        return "usedFluids", nil, nil
    elseif subpath:find("^objects/greasecartridge/greasecartridgebox5") then
        return "grease", nil, 5
    elseif subpath:find("^objects/greasecartridge/greasecartridgebox") then
        return "grease", nil, 10
    elseif subpath:find("^objects/greasecartridge/") then
        return "grease", nil, 1
    elseif subpath:find("^objects/airfilter") then
        return "airFilter", nil, nil
    elseif subpath:find("^objects/battery/") then
        return "battery", nil, nil
    elseif subpath:find("^objects/canister/pallets/") or isCanister or subpath:find("^objects/oilbarrel/") then
        local litersPerItem = subpath:find("30%.xml") and 30 or (subpath:find("10%.xml") and 10 or nil)
        if isCanister then
            litersPerItem = litersPerItem or 10
        end
        if subpath:find("motoroil") then
            return "motorOil", litersPerItem, nil
        elseif subpath:find("uttooil") or subpath:find("transmission") then
            return "transmissionHydraulicOil", litersPerItem, nil
        elseif subpath:find("hydraulicoil") then
            return "hydraulicOil", litersPerItem, nil
        elseif isCanister and subpath:find("gearoil") then
            return "gearOil", litersPerItem, nil
        elseif subpath:find("coolant") then
            return "coolant", litersPerItem, nil
        elseif subpath:find("diesel") then
            return "diesel", nil, nil
        end
    end
    return nil, nil, nil
end

local function getVehicleIcon(vehicle, category, subpath, storeImage)
    local iconPath = resolveIconPath(CONSUMABLE_ICON_OVERRIDES[subpath])
    if iconPath ~= nil then
        return iconPath
    end
    if category == M.CATEGORY.TOOLS then
        return resolveToolIcon(subpath)
    end

    if category == M.CATEGORY.PARTS then
        local state = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.getState ~= nil
            and ADS_SparePartsBox.getState(vehicle) or nil
        return resolvePartIcon(subpath, state ~= nil and state.componentId or nil) or storeImage
    end

    if category == M.CATEGORY.CONSUMABLES then
        local fallback = storeImage or resolveIconPath(ICON_CONSUMABLE_FALLBACK)
        if ADS_Canisters ~= nil and ADS_Canisters.getCanisterFluid ~= nil then
            local _, _, _, info, isEmpty = ADS_Canisters.getCanisterFluid(vehicle)
            if isEmpty then
                return resolveIconPath(ICON_EMPTY_CANISTER) or fallback
            end
            if info ~= nil and info.consumableKey ~= nil then
                return resolveIconPath(DRUM_WASTE_ICONS[info.consumableKey]
                    or ICON_CONSUMABLES .. info.consumableKey .. ".dds") or fallback
            end
        end
        if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
            local partState = ADS_ConsumablePack.getPartState(vehicle)
            if partState ~= nil and partState.targetId ~= nil then
                local targetKey = partState.targetId == "uttoOil" and "transmissionHydraulicOil" or partState.targetId
                return resolveIconPath(ICON_CONSUMABLES .. targetKey .. ".dds")
                    or resolveIconPath(ICON_CONSUMABLES .. partState.targetId .. ".dds")
                    or fallback
            end
            local groupKey = inferConsumableGroupFromSubpath(subpath)
            return groupKey ~= nil and resolveIconPath(ICON_CONSUMABLES .. groupKey .. ".dds") or fallback
        end
        if hasDrums(vehicle) then
            local _, groupKey, _, _, icon = getDrumPalletContents(vehicle)
            icon = icon or groupKey ~= nil and (DRUM_WASTE_ICONS[groupKey] or ICON_CONSUMABLES .. groupKey .. ".dds") or nil
            return resolveIconPath(icon) or fallback
        end
        if ADS_UsedFluids ~= nil and ADS_UsedFluids.isPallet ~= nil and ADS_UsedFluids.isPallet(vehicle) then
            return resolveIconPath(ICON_USED_FLUIDS) or fallback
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
                return resolveIconPath(ICON_CONSUMABLES .. info.consumableKey .. ".dds") or fallback
            end
        end
        if getSpec(vehicle, "adsGreaseBox") ~= nil then
            return resolveIconPath(ICON_GREASE_BOX) or fallback
        end
        if ADS_Canisters ~= nil and ADS_Canisters.isGreaseCartridgeItem ~= nil
            and ADS_Canisters.isGreaseCartridgeItem(vehicle) then
            return resolveIconPath(ICON_CARTRIDGE) or fallback
        end
        return fallback
    end
end

-- Outlet packages share one XML per housing. The selected socket count
-- determines the model shown on the card, but the box still owns the price.
local function getBoxModel(vehicle)
    local box = vehicle.adsInstallationBox
    if box ~= nil and box.count ~= nil and box.path ~= nil then
        return getStoreItem(box.path .. ".xml")
    end
end

--- Icon of an ADS item as the inventory shows it, and the tile of an atlas icon.
function M.getItemIcon(vehicle)
    local category = M.classifyVehicle(vehicle)
    if category == nil then
        return nil
    end
    local subpath = extractObjectSubpath(vehicle.configFileName) or ""
    local storeImage = category ~= M.CATEGORY.PARTS
        and getStoreImage(getBoxModel(vehicle) or getStoreItem(vehicle.configFileName)) or nil
    return getVehicleIcon(vehicle, category, subpath, storeImage)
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

local CONSUMABLE_GROUP_SPECS = {
    chainOil = { key = "chainOil", nameKey = "ads_filltype_chain_oil", icon = ICON_CHAIN_OIL, unit = "pcs" },
    motorOil = { key = "motorOil", nameKey = "ads_ws_consumable_motor_oil", icon = ICON_CONSUMABLES .. "motorOil.dds", unit = "liters" },
    transmissionHydraulicOil = { key = "transmissionHydraulicOil", nameKey = "ads_ws_consumable_transmission_hydraulic_oil", icon = ICON_CONSUMABLES .. "transmissionHydraulicOil.dds", unit = "liters" },
    hydraulicOil = { key = "hydraulicOil", nameKey = "ads_ws_consumable_hydraulic_oil", icon = ICON_CONSUMABLES .. "hydraulicOil.dds", unit = "liters" },
    gearOil = { key = "gearOil", nameKey = "ads_ws_consumable_gear_oil", icon = ICON_CONSUMABLES .. "gearOil.dds", unit = "liters" },
    coolant = { key = "coolant", nameKey = "ads_ws_consumable_coolant", icon = ICON_CONSUMABLES .. "coolant.dds", unit = "liters" },
    usedOil = { key = "usedOil", nameKey = "ads_filltype_used_oil", icon = ICON_USED_OIL, unit = "liters" },
    usedFluids = { key = "usedFluids", nameKey = "ads_filltype_used_coolant", icon = ICON_USED_FLUIDS, unit = "liters" },
    airFilter = { key = "airFilter", nameKey = "ads_ws_consumable_air_filter", icon = ICON_CONSUMABLES .. "airFilter.dds", unit = "pcs" },
    battery = { key = "battery", nameKey = "ads_ws_consumable_battery", icon = ICON_CONSUMABLES .. "battery.dds", unit = "pcs" },
    grease = { key = "grease", nameKey = "ads_own_storage_grease", icon = ICON_GREASE_BOX, unit = "pcs" }
}

-- Fluids of the stock overview in display order, waste last.
local STOCK_FLUIDS = {
    "motorOil", "gearOil", "hydraulicOil", "transmissionHydraulicOil",
    "coolant", "diesel", "usedOil", "usedFluids"
}

local function normalizeConsumableGroupKey(key)
    if key == "uttoOil" then
        return "transmissionHydraulicOil"
    end
    return key
end

local function getDieselTitle()
    if g_fillTypeManager ~= nil and FillType ~= nil and FillType.DIESEL ~= nil
        and g_fillTypeManager.getFillTypeByIndex ~= nil then
        local ft = g_fillTypeManager:getFillTypeByIndex(FillType.DIESEL)
        if ft ~= nil and ft.title ~= nil and ft.title ~= "" then
            return ft.title
        end
    end
    return "Diesel"
end

local function getConsumableGroupInfo(groupKey, fallbackName, fallbackIcon)
    local key = normalizeConsumableGroupKey(groupKey)
    if key == "diesel" then
        return {
            groupKey = "diesel",
            groupName = getDieselTitle(),
            groupIcon = resolveIconPath(ICON_DIESEL) or fallbackIcon or resolveIconPath(ICON_CONSUMABLE_FALLBACK),
            quantityUnit = "liters"
        }
    end
    local spec = key ~= nil and CONSUMABLE_GROUP_SPECS[key] or nil
    if spec ~= nil then
        return {
            groupKey = spec.key,
            groupName = getTextSafe(spec.nameKey, fallbackName or spec.key),
            groupIcon = resolveIconPath(spec.icon) or fallbackIcon or resolveIconPath(ICON_CONSUMABLE_FALLBACK),
            quantityUnit = spec.unit
        }
    end
    local nameText = fallbackName or ""
    return {
        groupKey = "other:" .. string.lower(nameText),
        groupName = nameText,
        groupIcon = fallbackIcon or resolveIconPath(ICON_CONSUMABLE_FALLBACK),
        quantityUnit = "pcs"
    }
end

-- Pallets with one fill unit per drum; used fluids and diesel share one.
local function isDrumPalletSubpath(subpath)
    return subpath:find("^objects/oilbarrel/") ~= nil and subpath:find("/used") == nil and subpath:find("diesel") == nil
end

local function makeConsumableGroupMeta(groupKey, fallbackName, fallbackIcon, quantityValue)
    local info = getConsumableGroupInfo(groupKey, fallbackName, fallbackIcon)
    info.quantityValue = tonumber(quantityValue) or 0
    return info
end

local function formatLiters(value, decimals)
    return ADS_Units.format(value, "l", getTextSafe("unit_literShort", "l"), decimals)
end

local function buildConsumableMeta(vehicle, subpath, fallbackIcon)
    local name = vehicle.getFullName ~= nil and vehicle:getFullName() or (vehicle.getName ~= nil and vehicle:getName()) or ""
    local classText = "-"
    local classColor = nil
    local qtyText = "1"
    local badgeList = {}

    -- The stock overview counts bottles, including individual bottles taken from a box.
    if CHAIN_OIL_PACKS[subpath] then
        local slots = CHAIN_OIL_PACKS[subpath]
        local count = slots == 1 and 1 or ADS_GreaseBox.getBottleCount(vehicle)
        qtyText = slots == 1 and ADS_Units.format(vehicle:getFillUnitFillLevel(1), "ml", getTextSafe("ads_unit_ml_short", "ml"), 0)
            or string.format("%d / %d", count, slots)
        return name, classText, classColor, qtyText, badgeList, makeConsumableGroupMeta("chainOil", name, fallbackIcon, count)
    end

    -- Canisters, including the reusable FC20.
    if ADS_Canisters ~= nil and ADS_Canisters.getCanisterFluid ~= nil then
        local fillType, level, capacity, info, isEmpty = ADS_Canisters.getCanisterFluid(vehicle)
        if fillType ~= nil then
            name = getTextSafe(ADS_Canisters.TITLE_KEY, "Canister")
            local liters = tonumber(level) or 0
            qtyText = string.format("%s / %s", ADS_Units.number(liters, "l", 1), formatLiters(capacity, 0))
            if isEmpty then
                return name, classText, classColor, qtyText, badgeList,
                    makeConsumableGroupMeta(nil, name, fallbackIcon, 1)
            end
            local key = info ~= nil and CANISTER_NAME_KEYS[info.consumableKey] or nil
            local contentsName = key ~= nil and getTextSafe(key, name) or name
            if info ~= nil and info.isFuel then
                contentsName = getDieselTitle()
            elseif info ~= nil and info.isWaste then
                contentsName = g_fillTypeManager:getFillTypeTitleByIndex(fillType) or name
                classText, classColor = getTextSafe("ads_ingame_menu_inv_waste", "Waste"), { 0.32, 0.32, 0.34, 1 }
                badgeList[#badgeList + 1] = { text = classText, color = classColor }
            end
            if info ~= nil and info.tier ~= nil then
                local tierBadge = makeTierBadge("consumable", info.tier)
                if tierBadge ~= nil then
                    badgeList[#badgeList + 1] = tierBadge
                    classText = tierBadge.text
                    classColor = tierBadge.color
                end
            end
            local groupMeta = makeConsumableGroupMeta(info and info.consumableKey, contentsName, fallbackIcon, liters)
            return name, classText, classColor, qtyText, badgeList, groupMeta
        end
    end

    -- Consumable packs (batteries, air filters, canister pallets)
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        local partState = ADS_ConsumablePack.getPartState ~= nil and ADS_ConsumablePack.getPartState(vehicle) or nil
        local _, _, count = ADS_ConsumablePack.getSelection(vehicle)
        count = count or 1
        local groupKey = nil
        local groupQty = count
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
            groupKey = partState.targetId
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
                local packSpec = vehicle.spec_adsConsumablePack or getSpec(vehicle, "adsConsumablePack")
                local litersPerItem = (packSpec ~= nil and packSpec.litersPerItem) or 10
                qtyText = string.format("%d × %s", count, formatLiters(litersPerItem, 0))
                groupQty = count * litersPerItem
            end
        else
            local inferredKey, inferredLiters = inferConsumableGroupFromSubpath(subpath)
            groupKey = inferredKey
            if inferredLiters ~= nil then
                groupQty = count * inferredLiters
            end
        end
        local groupMeta = makeConsumableGroupMeta(groupKey, name, fallbackIcon, groupQty)
        return name, classText, classColor, qtyText, badgeList, groupMeta
    end

    -- Barrel pallets (fresh and waste)
    local barrelSpec = getSpec(vehicle, "adsBarrelPallet")
    if barrelSpec ~= nil then
        local totalLiters = 0
        local contentsKey, contentsInfo
        if hasDrums(vehicle) then
            local contentsName
            contentsName, contentsKey, contentsInfo, totalLiters = getDrumPalletContents(vehicle)
            name = contentsName or name
        elseif vehicle.getFillUnitFillLevel ~= nil then
            totalLiters = tonumber(vehicle:getFillUnitFillLevel(1)) or 0
        end

        local drumCount = ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getBarrelCount ~= nil
            and ADS_BarrelPallet.getBarrelCount(vehicle) or 0

        local groupKey = nil
        local isWaste = ADS_UsedFluids ~= nil and ADS_UsedFluids.isPallet ~= nil and ADS_UsedFluids.isPallet(vehicle)
        if hasDrums(vehicle) then isWaste = DRUM_WASTE_ICONS[contentsKey or ""] ~= nil end
        if isWaste then
            local wasteText = getTextSafe("ads_ingame_menu_inv_waste", "Waste")
            local wasteColor = { 0.32, 0.32, 0.34, 1 }
            badgeList[#badgeList + 1] = { text = wasteText, color = wasteColor }
            classText = wasteText
            classColor = wasteColor
            groupKey = contentsKey or (subpath == "objects/oilbarrel/usedoil.xml") and "usedOil" or "usedFluids"
        elseif hasDrums(vehicle) then
            local tierBadge = contentsInfo ~= nil and makeTierBadge("consumable", contentsInfo.tier) or nil
            if tierBadge ~= nil then
                badgeList[#badgeList + 1] = tierBadge
                classText = tierBadge.text
                classColor = tierBadge.color
            end
            groupKey = contentsKey
        elseif vehicle.getFillUnitFillType ~= nil then
            local fillType = vehicle:getFillUnitFillType(1)
            if (fillType == nil or (FillType ~= nil and fillType == FillType.UNKNOWN))
                and vehicle.getFillUnitFirstSupportedFillType ~= nil then
                fillType = vehicle:getFillUnitFirstSupportedFillType(1)
            end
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
            groupKey = (info ~= nil and info.consumableKey) or inferConsumableGroupFromSubpath(subpath)
        end
        qtyText = string.format("%s (%d)", formatLiters(totalLiters, 0), drumCount)
        -- Groups without a fluid count pallets, not litres.
        local isCounted = hasDrums(vehicle) and groupKey == nil
        local groupMeta = makeConsumableGroupMeta(groupKey, name, fallbackIcon, isCounted and 1 or totalLiters)
        return name, classText, classColor, qtyText, badgeList, groupMeta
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
        local groupMeta = makeConsumableGroupMeta("grease", name, fallbackIcon, count)
        return name, classText, classColor, qtyText, badgeList, groupMeta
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
        qtyText = ADS_Units.format(grams or 400, "g", getTextSafe("ads_unit_gram_short", "g"), 0)
        local count = ((grams or 400) > 0.001) and 1 or 0
        local groupMeta = makeConsumableGroupMeta("grease", name, fallbackIcon, count)
        return name, classText, classColor, qtyText, badgeList, groupMeta
    end

    local inferredKey = inferConsumableGroupFromSubpath(subpath)
    local groupMeta = makeConsumableGroupMeta(inferredKey, name, fallbackIcon, 1)
    return name, classText, classColor, qtyText, badgeList, groupMeta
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
            and vehicle.configFileName ~= nil then
            ownedModels[normalizePath(vehicle.configFileName)] = true
        end
    end
    return ownedModels
end

-- ----------------------------------------------------------
--                     TOOL PURPOSE AND CONTENTS
-- ----------------------------------------------------------

local function getToolPurposeText(subpath)
    local purpose = TOOL_PURPOSES[subpath] or TOOL_PURPOSES[getObjectFolder(subpath) or ""]
    return purpose ~= nil and getTextSafe("ads_inv_purpose_" .. purpose, purpose) or "-"
end

local function getToolFluid(vehicle)
    local fillType = vehicle.getFillUnitFillType ~= nil and vehicle:getFillUnitFillType(1) or nil
    if fillType == nil or (FillType ~= nil and fillType == FillType.UNKNOWN) then
        return nil, nil
    end
    local info = ADS_Canisters ~= nil and ADS_Canisters.getContentInfo ~= nil
        and ADS_Canisters.getContentInfo(fillType) or nil
    if info ~= nil and info.consumableKey ~= nil then
        local group = getConsumableGroupInfo(info.consumableKey)
        return group.groupKey, group.groupName
    end
    local desc = g_fillTypeManager ~= nil and g_fillTypeManager.getFillTypeByIndex ~= nil
        and g_fillTypeManager:getFillTypeByIndex(fillType) or nil
    return nil, desc ~= nil and desc.title or nil
end

-- What a tool holds: used and capacity in slots, liters or grams and the fluid
-- in it. fluidKey is set for service and used fluids. Nil for plain tools.
local function buildToolContents(vehicle, subpath)
    if ((ADS_ToolCase ~= nil and ADS_ToolCase.isCase ~= nil and ADS_ToolCase.isCase(vehicle)) or isLocker(vehicle))
        and ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getUsedCount ~= nil then
        local used, total = ADS_VehicleToolBox.getUsedCount(vehicle)
        if total ~= nil and total > 0 then
            return {
                unit = "slots",
                used = used or 0,
                capacity = total,
                text = string.format(getTextSafe("ads_ingame_menu_inv_detail_slots", "%d/%d slots"), used or 0, total)
            }
        end
    end

    local isGreaseGun = subpath == "objects/greasegun/greasegunitem.xml"
    local isOiler = subpath == LEVER_OILER
    local isPan = ADS_DrainPan ~= nil and ADS_DrainPan.isPan ~= nil and ADS_DrainPan.isPan(vehicle)
    if vehicle.getFillUnitFillLevel == nil or not (isGreaseGun or isOiler or isPan or getSpec(vehicle, "adsDieselGenerator") ~= nil
        or getSpec(vehicle, "adsOilDrainCart") ~= nil or getSpec(vehicle, "adsOilDispenser") ~= nil) then
        return nil
    end

    local level = math.max(tonumber(vehicle:getFillUnitFillLevel(1)) or 0, 0)
    local capacity = tonumber(vehicle.getFillUnitCapacity ~= nil and vehicle:getFillUnitCapacity(1) or 0) or 0
    local unitText = isOiler and getTextSafe("ads_unit_ml_short", "ml")
        or isGreaseGun and getTextSafe("ads_unit_gram_short", "g") or getTextSafe("unit_literShort", "l")
    local unitKind = isOiler and "ml" or isGreaseGun and "g" or "l"
    local contents = { unit = isOiler and "ml" or isGreaseGun and "grams" or "liters", used = level, capacity = capacity }
    if level > 0.05 and not isGreaseGun and not isOiler then
        contents.fluidKey, contents.fluidName = getToolFluid(vehicle)
    end
    if capacity > 0 and capacity < math.huge then
        contents.text = string.format("%s / %s", ADS_Units.number(level, unitKind, 1, true),
            ADS_Units.format(capacity, unitKind, unitText, 1, true))
    elseif level > 0.05 then
        contents.text = ADS_Units.format(level, unitKind, unitText, 1, true)
    else
        contents.text = getTextSafe("ads_ingame_menu_inv_detail_empty", "Empty")
    end
    return contents
end

-- Fill of a single canister, cartridge or grease box; packs and pallets have none.
local function buildConsumableContents(vehicle, subpath)
    if CHAIN_OIL_PACKS[subpath] == 1 then
        return {unit = "ml", used = vehicle:getFillUnitFillLevel(1), capacity = vehicle:getFillUnitCapacity(1)}
    end
    if ADS_Canisters ~= nil and ADS_Canisters.getCanisterFluid ~= nil then
        local fillType, level, capacity = ADS_Canisters.getCanisterFluid(vehicle)
        if fillType ~= nil then
            return { unit = "liters", used = tonumber(level) or 0, capacity = tonumber(capacity) or 0 }
        end
    end
    local greaseBoxSpec = getSpec(vehicle, "adsGreaseBox")
    if greaseBoxSpec ~= nil and ADS_GreaseBox ~= nil and ADS_GreaseBox.getCartridgeCount ~= nil then
        return {
            unit = "pcs",
            used = CHAIN_OIL_PACKS[subpath] and ADS_GreaseBox.getBottleCount(vehicle) or ADS_GreaseBox.getCartridgeCount(vehicle) or 0,
            capacity = greaseBoxSpec.slotCount or 10
        }
    end
    if ADS_Canisters ~= nil and ADS_Canisters.isGreaseCartridgeItem ~= nil
        and ADS_Canisters.isGreaseCartridgeItem(vehicle) and vehicle.getFillUnitCapacity ~= nil then
        return {
            unit = "grams",
            used = tonumber(vehicle:getFillUnitFillLevel(1)) or 0,
            capacity = tonumber(vehicle:getFillUnitCapacity(1)) or 0
        }
    end
    return nil
end

local function getFunctionText(storeItem)
    local functions = storeItem ~= nil and storeItem.functions or nil
    return type(functions) == "table" and table.concat(functions, " ") or ""
end

-- The machine a part was bought for: its group in the parts table.
local function applyPartVehicle(entry, part, ownedModels)
    local label = part.vehicleName or ""
    local brand = g_brandManager ~= nil and part.brandName ~= nil and part.brandName ~= "" and part.brandName ~= "NONE"
        and g_brandManager:getBrandByName(part.brandName) or nil
    if label ~= "" and brand ~= nil and (brand.title or "") ~= ""
        and not string.find(string.lower(label), string.lower(brand.title), 1, true) then
        label = brand.title .. " " .. label
    end

    local model = normalizePath(part.vehicleModel)
    entry.vehicleLabel = label ~= "" and label or "-"
    entry.hasMatchingVehicle = model == "" or ownedModels[model] == true
    entry.groupKey = "vehicle:" .. (model ~= "" and model or string.lower(label))
    entry.groupName = label ~= "" and label or getTextSafe("ads_inv_part_any", "No specific machine")
    entry.groupIcon = brand ~= nil and brand.image ~= "" and brand.image or nil
    -- Shop pictures of the game and other mods are listed as PNG but shipped as DDS, so
    -- fileExists cannot check them (getStoreImage is for the mod's own objects).
    local storeItem = model ~= "" and getStoreItem(model) or nil
    entry.vehicleImage = storeItem ~= nil and storeItem.imageFilename ~= "" and storeItem.imageFilename or nil
    entry.quantityValue = 1
    entry.quantityUnit = "pcs"
end

local function getToolDetail(subpath, contents)
    if contents ~= nil then return contents.text end
    if EQUIPMENT[subpath] == "box" then
        return getTextSafe("ads_ingame_menu_inv_boxed", "Boxed")
    end
    return "-"
end

local function buildVehicleEntry(vehicle, category, referencePlayer, ownedModels)
    local locInfo = M.getLocationInfo(vehicle, referencePlayer)
    local boxModel = getBoxModel(vehicle)
    local storeItem = boxModel or getStoreItem(vehicle.configFileName)
    local quote = M.getSellQuote(vehicle, referencePlayer, locInfo)
    local sellPrice = quote ~= nil and quote.payout or 0
    local farmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or nil
    local subpath = extractObjectSubpath(vehicle.configFileName) or ""
    local storeImage = category ~= M.CATEGORY.PARTS and getStoreImage(storeItem) or nil
    local iconPath, iconTile = getVehicleIcon(vehicle, category, subpath, storeImage)

    local entry = {
        object = vehicle,
        uniqueId = vehicle.uniqueId,
        category = category,
        isStorage = false,
        storeItem = storeItem,
        imageFilename = storeImage,
        iconFilename = iconPath,
        iconTile = iconTile,
        locationInfo = locInfo,
        location = locInfo.location,
        locationText = M.formatLocationText(locInfo),
        placeText = getPlaceText(locInfo),
        functionText = getFunctionText(storeItem),
        worldX = locInfo.worldX,
        worldZ = locInfo.worldZ,
        distance = locInfo.distance,
        sellPrice = sellPrice,
        isDisposal = quote ~= nil and quote.isDisposal == true,
        canTeleport = M.canTeleport(vehicle, farmId),
        canSell = quote ~= nil and canSellObject(vehicle, farmId, locInfo)
    }

    if category == M.CATEGORY.TOOLS then
        entry.name = (boxModel ~= nil and boxModel.name) or (vehicle.getFullName ~= nil and vehicle:getFullName())
            or (vehicle.getName ~= nil and vehicle:getName()) or ""
        entry.purposeText = getToolPurposeText(subpath)
        entry.contents = buildToolContents(vehicle, subpath)
        entry.detailText = getToolDetail(subpath, entry.contents)
    elseif category == M.CATEGORY.CONSUMABLES then
        local name, classText, classColor, qtyText, badgeList, groupMeta = buildConsumableMeta(vehicle, subpath, iconPath)
        entry.name = name
        entry.classText = classText
        entry.classColor = classColor
        entry.quantityText = qtyText
        entry.contents = buildConsumableContents(vehicle, subpath)
        entry.badges = badgeList
        if groupMeta ~= nil then
            entry.groupKey = groupMeta.groupKey
            entry.groupName = groupMeta.groupName
            entry.groupIcon = groupMeta.groupIcon
            entry.quantityValue = groupMeta.quantityValue
            entry.quantityUnit = groupMeta.quantityUnit
        end
    elseif category == M.CATEGORY.PARTS then
        local state = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.getState ~= nil
            and ADS_SparePartsBox.getState(vehicle) or {}
        local def = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
            and ADS_Components.getComponentDefinition(state.componentId) or nil
        local partName = vehicle.getName ~= nil and vehicle:getName()
            or (def ~= nil and def.name ~= nil and getTextSafe(def.name, state.componentId))
            or (vehicle.getFullName ~= nil and vehicle:getFullName()) or ""
        local isReserved = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isReserved ~= nil
            and ADS_SparePartsBox.isReserved(vehicle)
        local isUsed = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isUsedPart ~= nil
            and ADS_SparePartsBox.isUsedPart(vehicle) or (state.isUsed == true or state.tier == "USED")
        local isLooseFilter = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isLooseFilter ~= nil
            and ADS_SparePartsBox.isLooseFilter(vehicle)
        local badgeList, statusText, statusColor = buildPartBadges(state.tier, isLooseFilter, isReserved, isUsed)
        entry.name = partName
        applyPartVehicle(entry, state, ownedModels)
        entry.badges = badgeList
        entry.statusText = statusText
        entry.statusColor = statusColor
        entry.isReserved = isReserved
    end

    return entry
end

-- Installed devices and warehouse contents share a fixed map position.
-- Neither is a vehicle that can be sold or reset through this page.
local function buildPlaceableEntry(placeable, category, referencePlayer, ownedModels, xmlFilename, storageObject)
    local stored = storageObject ~= nil
    local storeItem = (not stored and placeable.storeItem) or getStoreItem(xmlFilename)
    local placeableName = placeable.getName ~= nil and placeable:getName()
        or (placeable.storeItem ~= nil and placeable.storeItem.name)
    local sx, _, sz = getVehiclePosition(placeable)
    local px, _, pz = getPlayerWorldPosition(referencePlayer)
    local locInfo = {
        location = stored and M.LOCATION.STORAGE or M.LOCATION.INSTALLED,
        storageName = stored and (placeableName or getTextSafe("ads_ingame_menu_inv_storage_default", "Pallet storage")) or nil,
        worldX = sx,
        worldZ = sz,
        distance = getHorizontalDistance(px, pz, sx, sz)
    }

    local baseName = (not stored and placeableName) or (storeItem ~= nil and storeItem.name) or xmlFilename
    local subpath = extractObjectSubpath(xmlFilename) or ""
    local iconOverride = resolveIconPath(CONSUMABLE_ICON_OVERRIDES[subpath])
    local storeImage = category ~= M.CATEGORY.PARTS and getStoreImage(storeItem) or nil

    local entry = {
        object = not stored and placeable or nil,
        uniqueId = locInfo.location .. ":" .. tostring(placeable.uniqueId or placeable) .. ":" .. xmlFilename,
        category = category,
        isStorage = stored,
        storeItem = storeItem,
        imageFilename = storeImage,
        locationInfo = locInfo,
        location = locInfo.location,
        locationText = M.formatLocationText(locInfo),
        placeText = getPlaceText(locInfo),
        functionText = getFunctionText(storeItem),
        worldX = sx,
        worldZ = sz,
        distance = locInfo.distance,
        sellPrice = not stored and placeable.getSellPrice ~= nil and placeable:getSellPrice() or 0,
        isDisposal = false,
        canTeleport = false,
        canSell = false
    }

    if category == M.CATEGORY.TOOLS then
        entry.iconFilename, entry.iconTile = resolveToolIcon(subpath)
        entry.name = baseName
        entry.purposeText = getToolPurposeText(subpath)
        entry.detailText = getToolDetail(subpath)
    elseif category == M.CATEGORY.CONSUMABLES then
        local inferredKey, litersPerItem, defaultCount = inferConsumableGroupFromSubpath(subpath)
        local level, fluid, groupIcon
        if isLooseCanisterSubpath(subpath) then
            baseName = getTextSafe("ads_canister_title", "Canister")
            local attributes = storageObject.palletAttributes
            level = attributes ~= nil and tonumber(attributes.fillLevel) or nil
            if level ~= nil and ADS_Canisters.isEmptyVolume(level) then level = 0 end
            if level ~= nil and level > 0 and ADS_Canisters ~= nil and ADS_Canisters.getContentInfo ~= nil then
                fluid = ADS_Canisters.getContentInfo(attributes.fillType)
            end
        end
        -- Drum pallets: the first fluid and the litres of all drums; the snapshot
        -- tells whether the drums hold different fluids.
        local drumLiters = nil
        local drumAttributes = isDrumPalletSubpath(subpath) and storageObject.palletAttributes or nil
        if drumAttributes ~= nil and drumAttributes.fillLevel ~= nil then
            drumLiters = tonumber(drumAttributes.fillLevel) or 0
            local firstFluid, isMixed
            for fluidName in string.gmatch(storageObject.adsItemState or "", 'fillType="([^"]+)"') do
                isMixed = isMixed or (firstFluid ~= nil and firstFluid ~= fluidName)
                firstFluid = firstFluid or fluidName
            end
            inferredKey = nil
            if isMixed then
                baseName = getTextSafe("ads_infohud_pallet_barrels", "Pallet of Drums")
                groupIcon = ICON_DRUM_PALLET
            elseif drumLiters > 0.05 then
                inferredKey, fluid = getDrumFluidGroup(drumAttributes.fillType)
            else
                baseName = getTextSafe("ads_waste_drum_name", "Empty Drum")
                groupIcon = ICON_EMPTY_DRUM
            end
        end
        local isEmptyCanister = level == 0
        if isEmptyCanister then
            inferredKey = nil
            groupIcon = ICON_EMPTY_CANISTER
        elseif fluid ~= nil then
            inferredKey = fluid.consumableKey
        end
        local groupInfo = getConsumableGroupInfo(inferredKey, baseName,
            resolveIconPath(groupIcon) or iconOverride or storeImage)
        entry.iconFilename = fluid == nil and iconOverride or groupInfo.groupIcon
        entry.name = baseName
        entry.classText = "-"
        entry.badges = {}
        local tierBadge = fluid ~= nil and makeTierBadge("consumable", fluid.tier) or nil
        if tierBadge ~= nil then
            entry.badges[1] = tierBadge
            entry.classText = tierBadge.text
            entry.classColor = tierBadge.color
        end
        local parsed = parseStoredItemStateXml(storageObject.adsItemState)
        local packCount = parsed.pack ~= nil and parsed.pack.remainingCount or nil
        local count = packCount or defaultCount or 1
        if inferredKey == "chainOil" and defaultCount > 1 then
            local ml = storageObject.palletAttributes and tonumber(storageObject.palletAttributes.fillLevel)
            if ml then count = math.clamp(math.ceil(ml / ADS_Config.MAINTENANCE.CONSUMABLE_PRICING.CHAIN_OIL_BOTTLE_ML), 0, defaultCount) end
        end
        local quantityValue = count
        if level ~= nil then
            local capacity = litersPerItem or 10
            entry.contents = { unit = "liters", used = level, capacity = capacity }
            if isEmptyCanister then
                entry.quantityText = string.format("0 / %s", formatLiters(capacity, 0))
            else
                entry.quantityText = string.format("%s / %s", ADS_Units.number(level, "l", 1), formatLiters(capacity, 0))
                quantityValue = level
            end
        elseif drumLiters ~= nil then
            entry.quantityText = formatLiters(drumLiters, 0)
            quantityValue = inferredKey ~= nil and drumLiters or 1
        elseif litersPerItem ~= nil then
            entry.quantityText = string.format("%d × %s", count, formatLiters(litersPerItem, 0))
            quantityValue = count * litersPerItem
        elseif packCount ~= nil then
            entry.quantityText = string.format("%d %s", packCount, getTextSafe("ads_ingame_menu_inv_pcs", "pcs"))
        else
            entry.quantityText = tostring(count)
        end
        entry.groupKey = groupInfo.groupKey
        entry.groupName = groupInfo.groupName
        entry.groupIcon = groupInfo.groupIcon
        entry.quantityValue = quantityValue
        entry.quantityUnit = groupInfo.quantityUnit
    elseif category == M.CATEGORY.PARTS then
        local part = parseStoredItemStateXml(storageObject.adsItemState).part or {}
        local def = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
            and part.componentId ~= nil and ADS_Components.getComponentDefinition(part.componentId) or nil
        local partName = def ~= nil and def.name ~= nil and getTextSafe(def.name, baseName) or baseName
        entry.iconFilename = resolvePartIcon(subpath, part.componentId)
        local isUsed = part.isUsed == true or part.tier == "USED"
        local isLooseFilter = matchesAnyPrefix(extractObjectSubpath(xmlFilename) or "", {
            "objects/engineoilfilter/", "objects/fuelfilter/", "objects/hydraulicoilfilter/"
        })
        local badgeList, statusText, statusColor = buildPartBadges(part.tier, isLooseFilter, false, isUsed)
        entry.name = partName
        applyPartVehicle(entry, part, ownedModels)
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
            if isVehicleOwnedByFarm(placeable, farmId) and not placeable.isDeleting and not placeable.markedForDeletion
                and not (PlaceablePropertyState ~= nil and placeable.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW) then
                local filename = placeable.configFileName
                if EQUIPMENT[extractObjectSubpath(filename)] == "installed"
                    and (access == nil or access.canPlayerAccess == nil or access:canPlayerAccess(placeable, referencePlayer) ~= false) then
                    table.insert(result.tools, buildPlaceableEntry(placeable, M.CATEGORY.TOOLS, referencePlayer, ownedModels, filename))
                end
                local storage = placeable.spec_objectStorage
                if storage ~= nil and storage.storedObjects ~= nil then
                    for _, storedObject in ipairs(storage.storedObjects) do
                        local xmlFilename = storedObject ~= nil and storedObject.getXMLFilename ~= nil
                            and storedObject:getXMLFilename() or nil
                        local category = M.classifyConfigFilename(xmlFilename)
                        if category ~= nil and result[category] ~= nil then
                            table.insert(result[category], buildPlaceableEntry(placeable, category, referencePlayer,
                                ownedModels, xmlFilename, storedObject))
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
--                         SUMMARY
-- ==========================================================

-- Name of an item outside its group: a canister also tells its fluid.
function M.getItemTitle(entry)
    local name, groupName = entry.name or "", entry.groupName or ""
    if entry.quantityUnit == "liters" and groupName ~= ""
        and string.find(string.lower(name), string.lower(groupName), 1, true) == nil then
        return groupName .. " · " .. name
    end
    return name
end

-- Entries of every category by the container that holds them.
function M.getStoredItems(items)
    local stored = {}
    for _, category in ipairs({ M.CATEGORY.TOOLS, M.CATEGORY.PARTS, M.CATEGORY.CONSUMABLES }) do
        for _, entry in ipairs(items[category] or {}) do
            local container = entry.locationInfo ~= nil and entry.locationInfo.container or nil
            if container ~= nil then
                stored[container] = stored[container] or {}
                table.insert(stored[container], entry)
            end
        end
    end
    return stored
end

-- Number and value of the items in total and per category, tools in use, kinds of
-- consumables, reserved parts and the stock of every fluid, empty ones included.
function M.buildSummary(items)
    local summary = {
        count = 0, value = 0,
        inUse = 0, kinds = 0, reserved = 0,
        categories = {}, fluids = {}
    }
    local liters, kinds = {}, {}
    local function addLiters(key, amount)
        if key ~= nil then
            liters[key] = (liters[key] or 0) + (tonumber(amount) or 0)
        end
    end

    for _, category in pairs(M.CATEGORY) do
        local totals = { count = 0, value = 0 }
        summary.categories[category] = totals
        for _, entry in ipairs(items[category] or {}) do
            totals.count = totals.count + 1
            totals.value = totals.value + (tonumber(entry.sellPrice) or 0)
            if category == M.CATEGORY.TOOLS then
                if entry.location == M.LOCATION.CONNECTED or entry.location == M.LOCATION.HANDS then
                    summary.inUse = summary.inUse + 1
                end
                if entry.contents ~= nil then
                    addLiters(entry.contents.fluidKey, entry.contents.used)
                end
            elseif category == M.CATEGORY.CONSUMABLES then
                local key = entry.groupKey or entry.name
                if key ~= nil and not kinds[key] then
                    kinds[key] = true
                    summary.kinds = summary.kinds + 1
                end
                addLiters(entry.groupKey, entry.quantityValue)
            elseif entry.isReserved then
                summary.reserved = summary.reserved + 1
            end
        end
        summary.count = summary.count + totals.count
        summary.value = summary.value + totals.value
    end

    for _, key in ipairs(STOCK_FLUIDS) do
        local info = getConsumableGroupInfo(key)
        table.insert(summary.fluids, {
            key = key,
            name = info.groupName,
            iconFilename = info.groupIcon,
            liters = liters[key] or 0
        })
    end
    return summary
end

-- ==========================================================
--                     SERVER ACTIONS
-- ==========================================================

local function findStoreSpawnPose(vehicle)
    local mission = g_currentMission
    if mission == nil or mission.storeSpawnPlaces == nil
        or PlacementUtil == nil or PlacementUtil.getPlace == nil then
        return nil
    end

    local size = vehicle.size or {
        width = 1.0,
        length = 1.0,
        height = 1.0,
        widthOffset = 0,
        lengthOffset = 0
    }
    local x, y, z, place = PlacementUtil.getPlace(
        mission.storeSpawnPlaces,
        size,
        mission.usedStorePlaces or {},
        true,
        true,
        false,
        true
    )
    if place ~= nil and x ~= nil then
        local rotY = (MathUtil ~= nil and MathUtil.getYRotationFromDirection ~= nil)
            and MathUtil.getYRotationFromDirection(place.dirPerpX, place.dirPerpZ) or 0
        return x, y, z, rotY
    end

    return nil
end

function M.resetToolToStoreServer(vehicle, farmId)
    if g_server == nil or not M.canTeleport(vehicle, farmId) or vehicle.setAbsolutePosition == nil then
        return false
    end

    local x, y, z, rotY = findStoreSpawnPose(vehicle)
    if x == nil then
        return false
    end

    if vehicle.removeFromPhysics ~= nil then
        vehicle:removeFromPhysics()
    end
    vehicle:setAbsolutePosition(x, y, z, 0, rotY or 0, 0)
    if vehicle.addToPhysics ~= nil then
        vehicle:addToPhysics()
    end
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
    if vehicle.raiseDirtyFlags ~= nil and vehicle.vehicleDirtyFlag ~= nil then
        vehicle:raiseDirtyFlags(vehicle.vehicleDirtyFlag)
    end

    return true
end

-- The existing signature travels with the offer on both host and client.
-- Bind the message to the server's decision even before settings or fills sync.
local TAKE_CONTAINER_PREFIX = "take|"
function M.takesWasteContainer(offer)
    return offer.wasteOnly and string.sub(offer.signature, 1, #TAKE_CONTAINER_PREFIX) == TAKE_CONTAINER_PREFIX
end

-- Only build this snapshot for a specific confirmation, never for inventory
-- rows. Both snapshots come from the server so network fill rounding cannot
-- invalidate a quote. Include fresh and empty drums alongside the waste.
local function getSaleSignature(vehicle, quote)
    local fields = {quote.wasteAction or "sell", tostring(quote.payout), tostring(vehicle.propertyState),
        tostring(vehicle.uniqueId)}
    if quote.container ~= nil then
        fields[#fields + 1] = "storage:" .. tostring(quote.container.uniqueId or quote.container) .. ":" .. quote.slot
    end
    if quote.wasteQuote ~= nil then
        fields[#fields + 1] = ADS_UsedFluids.getQuoteSignature(quote.wasteQuote)
        if not ADS_UsedFluids.keepsWasteContainer(quote.wasteQuote, vehicle) then
            fields[1] = TAKE_CONTAINER_PREFIX .. fields[1]
        end
    end
    local info = quote.resale
    if info ~= nil then
        fields[#fields + 1] = table.concat({"part", tostring(info.componentId), tostring(info.tier),
            tostring(info.grade), tostring(info.count), tostring(info.resource)}, ":")
    end
    -- Swapping empty drums need not change the trolley's fill level or price.
    if ADS_OilBarrels ~= nil and ADS_OilBarrels.hasTrolleyDrum ~= nil and ADS_OilBarrels.hasTrolleyDrum(vehicle) then
        local drum = vehicle[ADS_OilBarrels.DISPENSER_SPEC].drum
        fields[#fields + 1] = "trolleyDrum:" .. tostring(drum.origin) .. ":" .. tostring(drum.paint)
    end
    local drums = ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getDrums ~= nil and ADS_BarrelPallet.getDrums(vehicle)
    if vehicle.getFillUnitFillLevel ~= nil then
        local units = vehicle.getFillUnits ~= nil and vehicle:getFillUnits() or nil
        for i = 1, units ~= nil and #units or 1 do
            local drum = drums and drums[i]
            local fillType = vehicle.getFillUnitFillType ~= nil and vehicle:getFillUnitFillType(i) or nil
            fields[#fields + 1] = tostring(fillType) .. ":" .. tostring(vehicle:getFillUnitFillLevel(i))
            if drum and drum.present then
                fields[#fields + 1] = "drum:" .. tostring(drum.origin) .. ":" .. tostring(drum.paint)
            end
        end
    end
    return table.concat(fields, "|")
end

-- An empty request asks for a quote. A stale confirmation gets a replacement
-- quote and requires a new decision, with no change to the item or balance.
function M.sellItemServer(vehicle, farmId, userId, isMasterUser, expectedSignature, player)
    if g_server == nil or farmId == nil then
        return false
    end

    local allowed, locInfo = canSellObject(vehicle, farmId)
    if not allowed or not isUserFarmAuthorized(farmId, userId, isMasterUser) then
        return false
    end

    local quote = M.getSellQuote(vehicle, player, locInfo)
    if quote == nil then
        return false
    end
    if quote.container ~= nil and player == nil and g_currentMission ~= nil
        and g_currentMission.missionDynamicInfo ~= nil and g_currentMission.missionDynamicInfo.isMultiplayer then
        return false
    end
    local signature = getSaleSignature(vehicle, quote)
    if signature ~= expectedSignature then
        local offer = {signature = signature, payout = quote.payout, wasteOnly = quote.wasteQuote ~= nil}
        -- A single filled drum can share the departing pallet with empty ones.
        if M.takesWasteContainer(offer) and ADS_BarrelPallet.getBarrelCount(vehicle) > 1 then
            offer.drumLabel = "ads_infohud_pallet_barrels"
        elseif hasDrums(vehicle) then
            offer.drumLabel, offer.liters = getDrumLabel(vehicle)
        end
        if offer.wasteOnly and offer.drumLabel ~= nil then
            -- On mixed pallets only waste leaves the farm.
            offer.liters = 0
            for _, line in ipairs(quote.wasteQuote.lines) do
                offer.liters = offer.liters + (line.liters or 0)
                for _, drum in ipairs(line.drums or {}) do
                    offer.liters = offer.liters + drum.liters
                end
            end
        end
        return false, offer
    end
    if quote.wasteQuote ~= nil then
        return ADS_UsedFluids.settleInventoryWasteServer(vehicle, quote.wasteQuote)
    end

    local payout = tonumber(quote.payout) or 0
    if quote.container ~= nil then
        if payout ~= 0 and (g_currentMission == nil or g_currentMission.addMoney == nil) then return false end
        if ADS_VehicleToolBox.removeStoredItemServer == nil
            or not ADS_VehicleToolBox.removeStoredItemServer(vehicle, true) then return false end
    end
    if payout ~= 0 and g_currentMission ~= nil and g_currentMission.addMoney ~= nil then
        local moneyType = payout >= 0 and (MoneyType ~= nil and MoneyType.SOLD_VEHICLES or nil)
            or (MoneyType ~= nil and MoneyType.OTHER or nil)
        g_currentMission:addMoney(payout, farmId, moneyType, true, true)
    end

    if quote.container == nil and ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.removeStoredItemServer ~= nil then
        ADS_VehicleToolBox.removeStoredItemServer(vehicle, true)
    end

    if vehicle.delete ~= nil then
        vehicle:delete()
    end

    return true
end

-- ==========================================================
--                     OLDER SAVEGAMES
-- ==========================================================

-- Tools and equipment without the IVECO Daily, which is a real vehicle.
local function isEquipment(vehicle)
    if M.classifyVehicle(vehicle) ~= M.CATEGORY.TOOLS then return false end
    local subpath = extractObjectSubpath(vehicle.configFileName)
    -- Lease and wear migration only concerns the original service equipment.
    return EQUIPMENT[subpath] == nil and getObjectFolder(subpath or "") ~= "ivecodaily"
end

-- The same XML switch that offers the lease in the shop, so a lease the player
-- can take (WB-600, SU-400) is never taken back.
local function canBeLeased(vehicle)
    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    return storeItem ~= nil and storeItem.allowLeasing == true
end

local function clearWear(vehicle)
    if vehicle.getDamageAmount ~= nil and vehicle:getDamageAmount() > 0 then
        vehicle:setDamageAmount(0, true)
    end
    if vehicle.getWearTotalAmount ~= nil and vehicle:getWearTotalAmount() > 0 then
        vehicle:addWearAmount(-1, true) -- every node is clamped to 0
    end
end

--- Server, once at mission start: takes back leased equipment that the shop no
--- longer leases and clears the wear of the rest. Items stored in it are put
--- beside it by the tool box, and a trolley's drum, which belongs to the farm,
--- stays on the ground.
--- Returns the number of repossessed items.
function M.settleEquipmentServer()
    local mission = g_currentMission
    if g_server == nil or mission == nil or mission.vehicleSystem == nil then
        return 0
    end

    local leased = {}
    for _, vehicle in ipairs(mission.vehicleSystem.vehicles) do
        if isEquipment(vehicle) then
            if vehicle.propertyState == VehiclePropertyState.LEASED and not canBeLeased(vehicle) then
                leased[#leased + 1] = vehicle
            else
                clearWear(vehicle)
            end
        end
    end

    -- Deleted after the scan, because it changes the vehicle list.
    for _, vehicle in ipairs(leased) do
        print(string.format("ADS: leased equipment taken back (%s)", tostring(vehicle.configFileName)))
        if ADS_OilBarrels ~= nil and ADS_OilBarrels.isTrolley(vehicle) and ADS_OilBarrels.hasTrolleyDrum(vehicle) then
            ADS_OilBarrels.leaveDrumAndDeleteServer(vehicle)
        else
            vehicle:delete()
        end
    end

    if #leased > 0 and not ADS_Utils.isHeadlessServer() then
        local text = string.format(g_i18n:getText("ads_equipment_lease_ended"), #leased)
        if ADS_Hud == nil or ADS_Hud.showSideNotice == nil
            or not ADS_Hud.showSideNotice(g_i18n:getText("ads_ingame_menu_header_leasing_price"),
                text, "info", "info") then
            mission:addIngameNotification(FSBaseMission.INGAME_NOTIFICATION_INFO, text)
        end
    end
    return #leased
end
