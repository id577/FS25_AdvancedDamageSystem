-- Tests for ADS_Inventory classification, location resolution, ObjectStorage
-- collection, ground-only tool teleportation, discounted remote sale and
-- ADS_InventoryActionEvent read/write stream symmetry.

dofile("scripts/ADS_Units.lua")
g_currentModName = "ADS_TEST"
g_currentModDirectory = "/mod/"

math.clamp = function(v, lo, hi)
    return math.min(math.max(v, lo), hi)
end

MathUtil = {
    round = function(v) return math.floor(v + 0.5) end,
    vector2Length = function(x, z) return math.sqrt(x * x + z * z) end,
    vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end,
    getYRotationFromDirection = function(dx, dz) return math.atan2(dx or 0, dz or 0) end
}

local blockStoreSpawns = false
PlacementUtil = {
    getPlace = function(places)
        if blockStoreSpawns or places == nil or places[1] == nil then
            return nil
        end
        return 510, 10.0, 520, places[1]
    end
}

bit32 = {
    btest = function(a, b) return (a % (2 * b)) >= b end
}

Class = function(members, base)
    local mt = { __index = members }
    members.superClass = function() return base end
    return mt
end

Event = {
    new = function(mt)
        return setmetatable({}, mt)
    end
}

InitEventClass = function() end

VehiclePropertyState = {
    NONE = 0,
    OWNED = 1,
    LEASED = 2,
    SHOP_CONFIG = 3,
    MISSION = 4
}

FarmManager = { SPECTATOR_FARM_ID = 0 }
FillType = { UNKNOWN = 0 }
MoneyType = { SOLD_VEHICLES = "soldVehicles", OTHER = "other" }
g_terrainNode = 1

function getWorldTranslation(node)
    if node == nil then return 0, 0, 0 end
    return node.x or 0, node.y or 0, node.z or 0
end

function getWorldRotation(node)
    if node == nil then return 0, 0, 0 end
    return 0, node.rotY or 0, 0
end

function localToWorld(node, lx, ly, lz)
    local x, y, z = getWorldTranslation(node)
    local rotY = (node and node.rotY) or 0
    return x + math.sin(rotY) * lz + math.cos(rotY) * lx,
           y + ly,
           z + math.cos(rotY) * lz - math.sin(rotY) * lx
end

function getTerrainHeightAtWorldPos(_, x, _, z)
    return 10
end

local zeroedNodes = {}
function setLinearVelocity(node, vx, vy, vz)
    zeroedNodes[node] = zeroedNodes[node] or {}
    zeroedNodes[node].lin = { vx, vy, vz }
end

function setAngularVelocity(node, ax, ay, az)
    zeroedNodes[node] = zeroedNodes[node] or {}
    zeroedNodes[node].ang = { ax, ay, az }
end

function fileExists(filename)
    if filename:match("^/mod/images/icons/") then
        local handle = io.open(filename:sub(6), "rb")
        if handle == nil then return false end
        handle:close()
    end
    return true
end

g_i18n = {
    hasText = function() return false end,
    getText = function(_, key) return key end,
    formatMoney = function(_, v) return string.format("$%d", v) end
}

g_storeManager = {
    getItemByXMLFilename = function(_, filename)
        return { xmlFilename = filename, name = "Store:" .. tostring(filename), imageFilename = tostring(filename) .. ".dds",
            allowLeasing = tostring(filename):find("superDutyWorkshop", 1, true) ~= nil }
    end
}

g_fillTypeManager = {
    getFillTypeNameByIndex = function(_, idx)
        local map = { [1] = "ADS_MOTOR_OIL_ORIGINAL", [2] = "ADS_GREASE_PREMIUM", [3] = "ADS_USED_COOLANT" }
        return map[idx]
    end
}

local farmBalances = { [1] = 1000, [2] = 1000 }
g_farmManager = {
    farms = {
        [1] = { farmId = 1, userIdToPlayer = { [101] = { isFarmManager = true }, [102] = { isFarmManager = false } } }
    },
    getFarmById = function(self, farmId) return self.farms[farmId] end,
    getFarmByUserId = function(self, userId)
        if userId == 101 or userId == 102 then return self.farms[1] end
        return nil
    end
}

ADS_Utils = {
    getConnectionUser = function(connection)
        local userId = connection and connection.userId
        if userId == nil then return nil, nil end
        return { getIsMasterUser = function() return connection.isMaster == true end }, userId
    end,
    getDropPositionBesideVehicle = function(vehicle, offset)
        local x, _, z = getWorldTranslation(vehicle.rootNode)
        return x + 3, 10.15, z + (offset or 0)
    end,
    VALUE_BADGE_COLORS = {
        ideal = { 0.06, 0.20, 0.06, 1 },
        red = { 0.24, 0.05, 0.04, 1 }
    },
    getTierBadge = function(kind, tier)
        return { text = tostring(kind) .. ":" .. tostring(tier), color = { 0.5, 0.5, 0.5, 1 } }
    end,
    getSizeBadge = function(grade)
        return { text = "size:" .. tostring(grade), color = { 0.3, 0.3, 0.3, 1 } }
    end
}

dofile("scripts/ADS_Config.lua")

-- Stub subsystems queried by ADS_Inventory
local heldByMap = {}
local parkedSet = {}
ADS_Canisters = {
    isEmptyVolume = function(level) return level <= 0.001 end,
    CASE_TOOL_ITEMS = {
        "objects/toolBox/impactWrenchItem.xml",
        "objects/toolBox/ratchetItem.xml",
        "objects/toolBox/filterPliersItem.xml"
    },
    isToolItem = function(v) return v.flags and v.flags.isToolItem == true end,
    isCanister = function(v) return v.flags and v.flags.isCanister == true end,
    isGreaseCartridgeItem = function(v) return v.flags and v.flags.isGreaseCartridge == true end,
    isParked = function(v) return parkedSet[v] == true end,
    getHeldByPlayer = function(v) return heldByMap[v] end,
    getCanisterFluid = function(v)
        if v.flags and v.flags.isCanister then
            return 1, v.fillLevel or 5, v.capacity or 10, { consumableKey = "motorOil", tier = "ORIGINAL" }
        end
        return nil
    end,
    getFluidInfo = function(fillTypeIndex)
        local fluids = {
            [1] = { consumableKey = "motorOil", tier = "ORIGINAL" },
            [4] = { consumableKey = "coolant", tier = "PREMIUM" },
            [5] = { consumableKey = "gearOil", tier = "LIZARD" }
        }
        return fluids[fillTypeIndex]
    end,
    getContentInfo = function(fillTypeIndex)
        if fillTypeIndex == 9 then return { consumableKey = "usedOil", isWaste = true } end
        return ADS_Canisters.getFluidInfo(fillTypeIndex)
    end
}

local containerMap = {}
local removedStoredItems = {}
local usedCounts = {}
ADS_VehicleToolBox = {
    getStoredContainer = function(v) return containerMap[v] end,
    getUsedCount = function(v) return usedCounts[v] or 0, 8 end,
    removeStoredItemServer = function(v, skipUnpark)
        if containerMap[v] ~= nil then
            removedStoredItems[#removedStoredItems + 1] = { item = v, skipUnpark = skipUnpark }
            containerMap[v] = nil
            parkedSet[v] = nil
            return true
        end
        return false
    end
}

ADS_ToolCase = {
    isCase = function(v) return v.flags and v.flags.isCase == true end
}

ADS_FieldServiceSkid = {
    isStation = function(v) return v.flags and v.flags.isSkid == true end
}

ADS_DrainPan = {
    isPan = function(v) return v.flags and v.flags.isDrainPan == true end
}

ADS_MobileCharger = {
    getIsConnected = function(v) return v.flags and v.flags.isChargerConnected == true end
}

ADS_Consumables = {
    GREASE_FILL_TYPES = { ADS_GREASE_PREMIUM = "PREMIUM" }
}

ADS_ConsumablePack = {
    isPack = function(v) return v.flags and v.flags.isPack == true end,
    getPartState = function(v) return v.packState end,
    getSelection = function(v) return 1, 1, (v.packCount or 1) end
}

ADS_BarrelPallet = {
    getBarrelCount = function(v) return v.barrelCount ~= nil and v.barrelCount or 2 end
}

ADS_GreaseBox = {
    getCartridgeCount = function(v) return v.cartridgeCount or 6 end
}

ADS_SparePartsBox = {
    isBox = function(v) return v.flags and v.flags.isBox == true end,
    isLooseFilter = function(v) return v.flags and v.flags.isLooseFilter == true end,
    getState = function(v) return v.partState or {} end,
    isReserved = function(v) return v.flags and v.flags.isReserved == true end,
    isUsedPart = function(v) return v.flags and v.flags.isUsed == true end
}

ADS_Components = {
    getComponentIconPath = function(id)
        return "images/icons/service/components/" .. (id == "headerDrive" and "harvestDrive" or id) .. ".dds"
    end,
    getComponentDefinition = function(id)
        return { id = id, name = "ads_comp_" .. tostring(id) }
    end
}

ADS_ObjectStorage = {
    isDisplayCopy = function(v) return v.flags and v.flags.isDisplayCopy == true end
}

ADS_UsedVehicles = {
    isVehicleForSale = function(v) return v.flags and v.flags.isForSale == true end
}

ADS_PartsShop = {
    getResaleInfo = function(v)
        if v.resaleValue ~= nil then
            return { value = v.resaleValue }
        end
        return nil
    end
}

ADS_UsedFluids = {
    isPallet = function(v) return v.flags and (v.flags.isWastePallet == true or v.flags.isDrainPan == true) end,
    isPurchasedPallet = function(v) return v.flags and v.flags.isPurchasedWaste == true end,
    getPalletAction = function(v) return (v.flags and v.flags.hasWaste) and "pickup" or nil end,
    getQuoteSignature = function(quote) return tostring(quote.total) end,
    keepsWasteContainer = function(_, v) return not v.takeContainer end,
    getPickupQuote = function(v, selection)
        assert(type(selection) == "table" and #selection == 1 and selection[1] == v,
            "getPickupQuote must be called with explicit single-item selection")
        return {total = v.wasteQuoteTotal or -45, lines = {{liters = 100}}}
    end
}

dofile("scripts/core/ADS_Inventory.lua")
dofile("scripts/events/ADS_InventoryActionEvent.lua")
dofile("gui/pages/ADS_InventoryPage.lua")

local SPEC_PREFIX = "spec_ADS_TEST."
local nextVehicleId = 0

local function makeVehicle(opts)
    nextVehicleId = nextVehicleId + 1
    local v = {
        uniqueId = "veh_" .. nextVehicleId,
        configFileName = opts.xml or "/mod/objects/toolBox/impactWrenchItem.xml",
        typeName = opts.typeName or "pallet",
        propertyState = opts.propertyState or VehiclePropertyState.OWNED,
        rootNode = { x = opts.x or 100, y = opts.y or 10, z = opts.z or 100, rotY = 0 },
        components = { { node = nextVehicleId * 10 } },
        flags = opts.flags or {},
        partState = opts.partState,
        packState = opts.packState,
        packCount = opts.packCount,
        barrelCount = opts.barrelCount,
        cartridgeCount = opts.cartridgeCount,
        fillLevel = opts.fillLevel,
        capacity = opts.capacity,
        resaleValue = opts.resaleValue,
        wasteQuoteTotal = opts.wasteQuoteTotal,
        dynamicMountObject = opts.dynamicMountObject,
        tensionMountObject = opts.tensionMountObject,
        spec_handToolHolders = opts.spec_handToolHolders,
        getOwnerFarmId = function() return opts.farmId or 1 end,
        getFullName = function() return opts.name or "Item " .. nextVehicleId end,
        getName = function() return opts.name or "Item " .. nextVehicleId end,
        getPrice = function() return opts.price or 0 end,
        getSellPrice = function() return opts.sellPrice or 0 end,
        getIsEntered = function() return opts.entered == true end,
        getIsInUse = function() return opts.inUse == true end,
        getIsSynchronized = function() return true end,
        getFillUnitFillLevel = function() return opts.fillLevel or 0 end,
        getFillUnitFillType = function() return opts.fillType or 1 end,
        getFillUnitCapacity = function() return opts.capacity or 0 end,
        setAbsolutePosition = function(self, x, y, z, rx, ry, rz)
            self.movedTo = { x = x, y = y, z = z, rx = rx, ry = ry, rz = rz }
            self.rootNode.x, self.rootNode.y, self.rootNode.z = x, y, z
        end,
        vehicleDirtyFlag = 7,
        removeFromPhysics = function(self) self.removedFromPhysics = true end,
        addToPhysics = function(self) self.addedToPhysics = true end,
        raiseActive = function(self) self.raised = true end,
        raiseDirtyFlags = function(self, flag) self.dirtyFlagsRaised = flag end,
        delete = function(self) self.isDeleted = true end
    }
    if opts.specs then
        for k, val in pairs(opts.specs) do
            v[SPEC_PREFIX .. k] = val
        end
    end
    return v
end

-- ==========================================================
-- 1. CLASSIFICATION TESTS
-- ==========================================================
local wrench = makeVehicle({ xml = "/mod/objects/toolBox/impactWrenchItem.xml", flags = { isToolItem = true }, price = 500, sellPrice = 250 })
local compressor = makeVehicle({ xml = "/mod/objects/airCompressor/airCompressor.xml", typeName = "ADS_TEST.adsPushableAirCompressor", price = 2000, sellPrice = 1000 })
local dispenser = makeVehicle({ xml = "/mod/objects/oilDispenser/oilDispenser.xml", typeName = "ADS_TEST.adsPushableOilDispenser", price = 2200, sellPrice = 1100 })
local drainCart = makeVehicle({ xml = "/mod/objects/oilDrainCart/oilDrainCart.xml", typeName = "ADS_TEST.adsPushableOilDrainCart", price = 900, sellPrice = 450 })
local charger = makeVehicle({ xml = "/mod/objects/mobileCharger/mobileCharger.xml", typeName = "ADS_TEST.adsPushableMobileCharger", price = 1500, sellPrice = 750 })
local skid = makeVehicle({ xml = "/mod/objects/fieldServiceSkid/fieldServiceSkid.xml", flags = { isSkid = true }, price = 5000, sellPrice = 2500 })
local jack = makeVehicle({ xml = "/mod/objects/tractorJack/tractorJack.xml", specs = { adsTractorJack = { anchored = false, stroke = 0 } }, price = 800, sellPrice = 400 })
local toolCase = makeVehicle({ xml = "/mod/objects/toolBox/toolBox.xml", flags = { isCase = true }, price = 1200, sellPrice = 600 })
local drainPan = makeVehicle({ xml = "/mod/objects/drainPan/drainPan.xml", flags = { isDrainPan = true }, price = 150, sellPrice = 80 })

for _, tool in ipairs({ wrench, compressor, dispenser, drainCart, charger, skid, jack, toolCase, drainPan }) do
    assert(ADS_Inventory.classifyVehicle(tool) == ADS_Inventory.CATEGORY.TOOLS, "Expected TOOLS for " .. tool.configFileName)
end

local canister = makeVehicle({ xml = "/mod/objects/canister/items/motorOil.xml", flags = { isCanister = true }, resaleValue = 80, fillLevel = 10, capacity = 10 })
local barrelPallet = makeVehicle({ xml = "/mod/objects/oilBarrel/motorOil.xml", specs = { adsBarrelPallet = { independentWasteDrums = false } }, barrelCount = 2, sellPrice = 800 })
local emptyBarrelPallet = makeVehicle({ xml = "/mod/objects/oilBarrel/motorOil.xml", specs = { adsBarrelPallet = { independentWasteDrums = false } }, barrelCount = 0, sellPrice = 800 })
local wastePallet = makeVehicle({ xml = "/mod/objects/oilBarrel/usedCoolant.xml", specs = { adsBarrelPallet = { independentWasteDrums = false } }, flags = { isWastePallet = true, hasWaste = true }, wasteQuoteTotal = -45 })
local greaseBox = makeVehicle({ xml = "/mod/objects/greaseCartridge/greaseCartridgeBox.xml", specs = { adsGreaseBox = { slotCount = 10 } }, cartridgeCount = 7, sellPrice = 100 })
local airFilterPack = makeVehicle({ xml = "/mod/objects/airFilterBox/airFilterBox.xml", flags = { isPack = true }, packState = { targetId = "airFilter", grade = "M", quality = "ORIGINAL" }, resaleValue = 120 })

for _, cons in ipairs({ canister, barrelPallet, wastePallet, greaseBox, airFilterPack }) do
    assert(ADS_Inventory.classifyVehicle(cons) == ADS_Inventory.CATEGORY.CONSUMABLES, "Expected CONSUMABLES for " .. cons.configFileName)
end

local oilFilter = makeVehicle({ xml = "/mod/objects/engineOilFilter/engineOilFilter.xml", flags = { isBox = true, isLooseFilter = true }, partState = { componentId = "oilFilter", vehicleName = "Fendt 724", brandName = "FENDT", tier = "OEM", vehicleModel = "/mod/vehicles/fendt724.xml" }, resaleValue = 60 })
local engineBox = makeVehicle({ xml = "/mod/objects/sparePartsBox/sparePartsBox.xml", flags = { isBox = true }, partState = { componentId = "engine", vehicleName = "John Deere 8R", brandName = "JOHNDEERE", tier = "PREMIUM", vehicleModel = "/mod/vehicles/jd8r.xml" }, resaleValue = 2000 })
local previewBox = makeVehicle({ xml = "/mod/objects/sparePartsBox/sparePartsBox.xml", flags = { isBox = true }, partState = { componentId = "engine", isPreview = true } })
local displayBox = makeVehicle({ xml = "/mod/objects/sparePartsBox/sparePartsBox.xml", flags = { isBox = true, isDisplayCopy = true }, partState = { componentId = "engine" } })

assert(ADS_Inventory.classifyVehicle(oilFilter) == ADS_Inventory.CATEGORY.PARTS, "Model-bound oilFilter belongs in PARTS")
assert(ADS_Inventory.classifyVehicle(engineBox) == ADS_Inventory.CATEGORY.PARTS, "Spare parts box belongs in PARTS")
assert(ADS_Inventory.classifyVehicle(previewBox) == nil, "Preview box excluded")
assert(ADS_Inventory.classifyVehicle(displayBox) == nil, "Storage display copy excluded")
assert(ADS_Inventory.classifyConfigFilename("/mod/objects/drainHose/drainHose.xml") == nil, "Transient captive drainHose excluded")

-- ==========================================================
-- 2. LOCATION & COLLECTION (INCLUDING OBJECT STORAGE)
-- ==========================================================
local tractor = makeVehicle({ xml = "/mod/vehicles/fendt724.xml", typeName = "tractor", name = "Fendt 724", x = 200, z = 200 })
local heldTool = makeVehicle({ xml = "/mod/objects/toolBox/ratchetItem.xml", flags = { isToolItem = true }, price = 200, sellPrice = 100 })
local boxedTool = makeVehicle({ xml = "/mod/objects/toolBox/filterPliersItem.xml", flags = { isToolItem = true }, price = 200, sellPrice = 100 })
local casedTool = makeVehicle({ xml = "/mod/objects/batteryTester/batteryTesterItem.xml", flags = { isToolItem = true }, price = 120, sellPrice = 60 })
local anchoredJack = makeVehicle({ xml = "/mod/objects/farmJack/farmJack.xml", specs = { adsTractorJack = { anchored = true, stroke = 3 } }, price = 600, sellPrice = 300 })
local mountedCanister = makeVehicle({ xml = "/mod/objects/canister/items/coolant.xml", flags = { isCanister = true }, dynamicMountObject = tractor, resaleValue = 50 })

local player1 = { farmId = 1, rootNode = { x = 10, y = 10, z = 10, rotY = 0 }, getPosition = function() return 10, 10, 10 end, getNickname = function() return "Alex" end }
heldByMap[heldTool] = player1
parkedSet[heldTool] = true
containerMap[boxedTool] = tractor
parkedSet[boxedTool] = true
containerMap[casedTool] = toolCase
parkedSet[casedTool] = true
usedCounts[toolCase] = 1

assert(ADS_Inventory.getLocationInfo(heldTool, player1).location == ADS_Inventory.LOCATION.HANDS)
assert(ADS_Inventory.getLocationInfo(boxedTool, player1).location == ADS_Inventory.LOCATION.TOOLBOX)
assert(ADS_Inventory.getLocationInfo(casedTool, player1).location == ADS_Inventory.LOCATION.TOOLCASE)
assert(ADS_Inventory.getLocationInfo(anchoredJack, player1).location == ADS_Inventory.LOCATION.CONNECTED)
assert(ADS_Inventory.getLocationInfo(mountedCanister, player1).location == ADS_Inventory.LOCATION.MOUNTED)
assert(ADS_Inventory.getLocationInfo(wrench, player1).location == ADS_Inventory.LOCATION.GROUND)

local storagePlaceable = {
    uniqueId = "shed_1",
    rootNode = { x = 300, y = 10, z = 300 },
    getOwnerFarmId = function() return 1 end,
    getName = function() return "Main Shed" end,
    spec_objectStorage = {
        storedObjects = {
            {
                getXMLFilename = function() return "/mod/objects/sparePartsBox/sparePartsBox.xml" end,
                adsItemState = '<vehicles><vehicle><ADS_TEST><adsSparePartsBox componentId="alternator" vehicleName="Fendt 724" brandName="FENDT" tier="OEM" vehicleModel="/mod/vehicles/fendt724.xml" resource="1" isUsed="false"/></ADS_TEST></vehicle></vehicles>'
            },
            {
                getXMLFilename = function() return "/mod/objects/canister/pallets/motorOil10.xml" end,
                palletAttributes = { fillLevel = 0 },
                adsItemState = '<vehicles><vehicle><ADS_TEST><adsConsumablePack remainingCount="4"/></ADS_TEST></vehicle></vehicles>'
            }
        }
    }
}

g_currentMission = {
    farmId = 1,
    playerUserId = 101,
    isMasterUser = false,
    missionDynamicInfo = { isMultiplayer = true },
    getFarmId = function() return 1 end,
    addMoney = function(_, amount, farmId)
        farmBalances[farmId] = (farmBalances[farmId] or 0) + amount
    end,
    vehicleSystem = {
        vehicles = { tractor, wrench, compressor, skid, heldTool, boxedTool, casedTool, anchoredJack, mountedCanister, canister, barrelPallet, emptyBarrelPallet, wastePallet, greaseBox, airFilterPack, oilFilter, engineBox, toolCase, drainPan }
    },
    placeableSystem = {
        placeables = { storagePlaceable }
    },
    storeSpawnPlaces = {
        { startX = 500, startY = 10, startZ = 500, width = 20, length = 20, dirPerpX = 1, dirPerpZ = 0 }
    },
    usedStorePlaces = {},
    connectionsToPlayer = {},
    accessHandler = { canPlayerAccess = function() return true end }
}
g_localPlayer = player1
g_server = {}

-- A shop purchase and the mounted device live in different mission systems.
-- Only the box / portable heater may use the inventory's vehicle actions.
do
    local mission, inv = g_currentMission, ADS_Inventory
    local oldVehicles, oldPlaceables = mission.vehicleSystem.vehicles, mission.placeableSystem.placeables
    local oldAccess, oldStates = mission.accessHandler, PlaceablePropertyState
    local vehicles, placeables = {}, {}
    mission.vehicleSystem.vehicles, mission.placeableSystem.placeables = vehicles, placeables
    mission.accessHandler = { canPlayerAccess = function(_, object) return not object.denied end }
    PlaceablePropertyState = { CONSTRUCTION_PREVIEW = 42 }
    local root = "/mod/objects/"
    for _, model in ipairs({
        "roomHeaters/m03", "roomHeaters/m15", "roomHeaters/m60",
        "roomHeaters/w03_delivery", "roomHeaters/w15_delivery", "roomHeaters/w60_delivery",
        "thermometers/t10Box", "thermometers/t20mBox", "electricityMeter/em100Box",
        "powerOutlets/wallOutletBox", "powerOutlets/powerPostBox"
    }) do
        table.insert(vehicles, makeVehicle({ xml = root .. model .. ".xml", name = model, sellPrice = 100 }))
    end
    vehicles[10].adsInstallationBox = { count = 5, path = root .. "powerOutlets/wallOutlet5" }
    vehicles[11].adsInstallationBox = { count = 3, path = root .. "powerOutlets/powerPost3" }
    local function install(model)
        local device = {
            configFileName = root .. model .. ".xml", ownerFarmId = 1, uniqueId = "device_" .. (#placeables + 1),
            rootNode = {x = 13, z = 14}, getName = function() return model end,
            getSellPrice = function() return 75, false end
        }
        table.insert(placeables, device)
        return device
    end
    for _, model in ipairs({
        "roomHeaters/w03", "roomHeaters/w15", "roomHeaters/w60",
        "thermometers/t10", "thermometers/t20m", "electricityMeter/em100",
        "powerOutlets/wallOutlet", "powerOutlets/wallOutlet3", "powerOutlets/wallOutlet5",
        "powerOutlets/powerPost", "powerOutlets/powerPost3", "powerOutlets/powerPost5"
    }) do
        install(model)
    end
    install("roomHeaters/m03_placeable")
    install("thermometers/t10").ownerFarmId = 2
    install("thermometers/t10").denied = true
    install("thermometers/t10").isDeleted = true
    install("thermometers/t10").propertyState = PlaceablePropertyState.CONSTRUCTION_PREVIEW
    install("thermometers/t10").configFileName = "/other/objects/thermometers/t10.xml"
    local function collect()
        local result = inv.collectItems(1, player1)
        assert(#result.consumables == 0 and #result.parts == 0)
        local byObject = {}
        local displayed = ADS_InventoryPage.buildToolRows(result, {}, "name", true)
        assert(#displayed == #result.tools and inv.buildSummary(result).count == #displayed)
        for _, row in ipairs(displayed) do
            assert(row.purposeText ~= "-" and row.imageFilename ~= nil)
            assert(row.iconFilename:find("/images/icons/") and not row.iconFilename:find("workshop_repair"))
            assert(not byObject[row.object], "Duplicate equipment row")
            byObject[row.object] = row
        end
        return byObject, #result.tools
    end
    local rows, count = collect()
    assert(count == 23)
    for index, object in ipairs(vehicles) do
        local row = rows[object]
        assert(row.canTeleport and row.canSell and row.location == inv.LOCATION.GROUND)
        assert(row.detailText == (index <= 3 and "-" or "Boxed"))
        if object.adsInstallationBox then
            local path = object.adsInstallationBox.path .. ".xml"
            assert(row.name == "Store:" .. path and row.imageFilename == path .. ".dds")
        end
    end
    for index = 1, 12 do
        local object = placeables[index]
        local row = rows[object]
        assert(row.placeText == "Installed" and row.location == inv.LOCATION.INSTALLED and not row.isStorage)
        assert(row.distance == 5 and row.sellPrice == 75 and row.name == object:getName())
        assert(not row.canSell and not row.canTeleport and not inv.canSell(object, 1, player1) and not inv.canTeleport(object, 1))
        assert(not inv.sellItemServer(object, 1, 101, true) and not inv.resetToolToStoreServer(object, 1))
    end
    local portablePrice = inv.getSellQuote(vehicles[1], player1).payout
    assert(inv.buildSummary(inv.collectItems(1, player1)).value == 11 * portablePrice + 12 * 75)
    vehicles[9].markedForDeletion = true
    local meter = install("electricityMeter/em100")
    rows, count = collect()
    assert(count == 23 and rows[meter] and not rows[vehicles[9]])
    local warehouse = install("shed")
    warehouse.spec_objectStorage = { storedObjects = {
        { getXMLFilename = function() return vehicles[9].configFileName end }
    } }
    local inStorage = false
    for _, row in ipairs(inv.collectItems(1, player1).tools) do
        if row.isStorage then
            inStorage = row.detailText == "Boxed" and not row.canSell and not row.canTeleport
                and row.iconFilename == rows[meter].iconFilename
        end
    end
    assert(inStorage, "A stored meter box retains its icon and storage restrictions")
    mission.vehicleSystem.vehicles, mission.placeableSystem.placeables = oldVehicles, oldPlaceables
    mission.accessHandler, PlaceablePropertyState = oldAccess, oldStates
end

-- WO-8 moves between the vehicle and placeable lists without carrying over the
-- selected row's vehicle actions. A busy pallet cannot be reset or sold.
do
    local mission, inv, page = g_currentMission, ADS_Inventory, ADS_InventoryPage
    local oldVehicles, oldPlaceables = mission.vehicleSystem.vehicles, mission.placeableSystem.placeables
    local path = "/mod/objects/wo8/"
    local pallet = makeVehicle({xml = path .. "wo8_delivery.xml", typeName = "ADS_TEST.adsWasteOilGeneratorDelivery",
        name = "WO-8 delivery", sellPrice = 100, x = 10, z = 16})
    local station = {configFileName = path .. "wo8.xml", ownerFarmId = 1, uniqueId = "wo8_station",
        rootNode = {x = 13, z = 14}, getName = function() return "WO-8" end}
    pallet.adsWasteOilDelivery = {liters = 18.5}
    local busy = false
    pallet.getIsInUse = function() return busy end
    mission.vehicleSystem.vehicles = {pallet}
    mission.placeableSystem.placeables = {}

    local function collectTool(object, icon)
        local items = inv.collectItems(1, player1)
        local rows = page.buildToolRows(items, {}, "name", true)
        assert(#rows == 1 and #items.parts == 0 and #items.consumables == 0)
        local row = rows[1]
        assert(row.object == object and row.purposeText == "electrics")
        assert(row.iconFilename == "/mod/images/pictures/store/" .. icon .. ".dds")
        return row
    end

    local packed = collectTool(pallet, "wo8_delivery")
    assert(packed.location == inv.LOCATION.GROUND and packed.distance == 6 and packed.detailText == "Boxed")
    assert(packed.canSell and packed.canTeleport and #inv.collectItems(2, player1).tools == 0)
    assert(not inv.canSell(pallet, 2, player1) and not inv.canTeleport(pallet, 2))
    assert(inv.classifyConfigFilename(path .. "wo8Wand.xml") == nil)
    local _, offer = inv.sellItemServer(pallet, 1, 101, false, nil, player1)
    assert(offer ~= nil)
    busy = true
    local unavailable = collectTool(pallet, "wo8_delivery")
    assert(not unavailable.canSell and not unavailable.canTeleport)
    assert(not inv.sellItemServer(pallet, 1, 101, false, offer.signature, player1) and not pallet.isDeleted)
    assert(not inv.resetToolToStoreServer(pallet, 1) and pallet.movedTo == nil)
    busy = false

    local oldDialog, oldText, oldVolume = YesNoDialog, g_i18n.getText, g_i18n.formatVolume
    local message, confirm
    YesNoDialog = {show = function(callback, _, text) confirm, message = callback, text end}
    g_i18n.getText = function(self, key)
        if key == "ads_ingame_menu_inv_sell_confirm" then return "Sell %s for %s?" end
        if key == "ads_wo8_sell_oil" then return "%s of used oil will be lost." end
        return oldText(self, key)
    end
    g_i18n.formatVolume = function(_, liters, decimals)
        assert(decimals == 1)
        return string.format("%.1f L", liters)
    end
    local frame = {}
    page.onClickSell(frame, {adsInvRow = packed})
    assert(message == "Sell WO-8 delivery for $70?\n\n18.5 L of used oil will be lost.")
    confirm(frame, false)
    pallet.adsWasteOilDelivery.liters = 0
    page.onClickSell(frame, {adsInvRow = packed})
    assert(message == "Sell WO-8 delivery for $70?")
    confirm(frame, false)
    YesNoDialog, g_i18n.getText, g_i18n.formatVolume = oldDialog, oldText, oldVolume

    pallet.markedForDeletion = true
    mission.placeableSystem.placeables = {station}
    local installed = collectTool(station, "wo8")
    assert(installed.uniqueId ~= packed.uniqueId and installed.location == inv.LOCATION.INSTALLED and installed.distance == 5)
    assert(not installed.canSell and not installed.canTeleport and #inv.collectItems(2, player1).tools == 0)
    assert(not inv.sellItemServer(station, 1, 101, false) and not inv.resetToolToStoreServer(station, 1))

    station.markedForDeletion = true
    local repacked = makeVehicle({xml = path .. "wo8_delivery.xml", name = "Repacked WO-8"})
    mission.vehicleSystem.vehicles = {pallet, repacked}
    assert(collectTool(repacked, "wo8_delivery").uniqueId ~= installed.uniqueId)
    mission.vehicleSystem.vehicles, mission.placeableSystem.placeables = oldVehicles, oldPlaceables
end

local collected = ADS_Inventory.collectItems(1, player1)
assert(#collected.tools == 9, "Expected 9 tools/equipment, got " .. #collected.tools)
assert(#collected.consumables == 8, "Expected 8 consumables (7 world + 1 storage), got " .. #collected.consumables)
assert(#collected.parts == 3, "Expected 3 parts (2 world + 1 storage), got " .. #collected.parts)

-- An appliance with its plug out of the cup counts as in use.
do
    local target
    for _, row in ipairs(collected.tools) do
        if row.location ~= ADS_Inventory.LOCATION.CONNECTED and row.location ~= ADS_Inventory.LOCATION.HANDS
            and row.object ~= nil then target = row.object end
    end
    ADS_MainsCord = {getIsOut = function(vehicle) return vehicle == target end}
    local isConnected = false
    for _, row in ipairs(ADS_Inventory.collectItems(1, player1).tools) do
        if row.object == target then isConnected = row.location == ADS_Inventory.LOCATION.CONNECTED end
    end
    ADS_MainsCord = nil
    assert(target ~= nil and isConnected, "a plugged-in appliance is connected")
end

local checkedToolIcons = {}
for _, t in ipairs(collected.tools) do
    assert(t.iconFilename ~= nil and not t.iconFilename:find("%.xml%.dds$"),
        "Tools must use menu/radial icons instead of store thumbnails: " .. tostring(t.iconFilename))
    checkedToolIcons[t.object] = t
end
assert(checkedToolIcons[toolCase].iconFilename == "/mod/images/icons/service/toolCase.dds"
    and checkedToolIcons[toolCase].iconTile == 0, "Tool case uses its atlas tile")
assert(checkedToolIcons[wrench].iconFilename == "/mod/images/icons/service/toolCase.dds"
    and checkedToolIcons[wrench].iconTile == 1, "Impact wrench uses its atlas tile")
assert(checkedToolIcons[wrench].imageFilename == wrench.configFileName .. ".dds",
    "Impact wrench keeps its store thumbnail for the detail panel")
assert(checkedToolIcons[skid].iconFilename == "/mod/images/icons/inventory/fieldServiceStation.dds"
    and checkedToolIcons[skid].iconTile == nil, "Field service skid uses its own full texture")

local equipmentIcons = {
    ["greaseGun/greaseGunItem.xml"] = "workshop/workshop_lubrication.dds",
    ["drainPan/drainPan.xml"] = "inventory/portableDrainPan.dds",
    ["tractorJack/tractorJack.xml"] = "inventory/floorJack.dds",
    ["farmJack/farmJack.xml"] = "inventory/ramJack.dds",
    ["drumPump/drumPumpItem.xml"] = "inventory/drumPump.dds",
    ["serviceCart/serviceCart.xml"] = "inventory/serviceCart.dds",
    ["ivecoDaily/daily.xml"] = "inventory/ivecoDaily.dds",
    ["triWallPallet/triWallPallet.xml"] = "inventory/partsPallet.dds",
    ["airCompressor/airCompressor.xml"] = "inventory/airCompressor.dds",
    ["dieselGenerator/dieselGenerator.xml"] = "inventory/dieselGenerator.dds",
    ["mobileCharger/mobileCharger.xml"] = "inventory/mobileCharger.dds",
    ["oilDrainCart/oilDrainCart.xml"] = "inventory/fluidDrainCart.dds",
    ["oilDispenser/oilDispenser.xml"] = "inventory/oilDispenserTrolley.dds",
    ["drumTrolley/drumTrolley.xml"] = "inventory/drumTrolley.dds",
    ["fieldServiceSkid/fieldServiceSkid.xml"] = "inventory/fieldServiceStation.dds",
    ["airGun/airGunItem.xml"] = "service/radial/airBlower.dds",
    ["batteryTester/batteryTesterItem.xml"] = "service/batteryTester.dds",
    ["jumperCables/jumperCablesItem.xml"] = "service/jumperCables.dds"
}
local missionVehicles = g_currentMission.vehicleSystem.vehicles
local equipmentVehicles = {}
local expectedEquipmentIcons = {}
for filename, icon in pairs(equipmentIcons) do
    local vehicle = makeVehicle({ xml = "/mod/objects/" .. filename })
    table.insert(equipmentVehicles, vehicle)
    expectedEquipmentIcons[vehicle] = "/mod/images/icons/" .. icon
end
g_currentMission.vehicleSystem.vehicles = equipmentVehicles
local equipmentRows = ADS_Inventory.collectItems(1, player1).tools
g_currentMission.vehicleSystem.vehicles = missionVehicles
assert(#equipmentRows == #equipmentVehicles)
for _, row in ipairs(equipmentRows) do
    assert(row.iconFilename == expectedEquipmentIcons[row.object] and row.iconTile == nil, row.object.configFileName)
end

local foundPackBadges, foundWasteBadges = false, false
for _, c in ipairs(collected.consumables) do
    if c.object == airFilterPack then
        foundPackBadges = true
        assert(type(c.badges) == "table" and #c.badges == 2, "Consumable pack emits size + quality badges")
        assert(c.badges[1].text == "size:M" and c.badges[2].text == "consumable:ORIGINAL")
    elseif c.object == wastePallet then
        foundWasteBadges = true
        assert(type(c.badges) == "table" and #c.badges == 1, "Waste pallet emits waste badge")
        assert(c.imageFilename == wastePallet.configFileName .. ".dds"
            and c.iconFilename == "/mod/images/icons/inventory/usedFluids.dds")
    elseif c.object == greaseBox then
        assert(c.imageFilename == greaseBox.configFileName .. ".dds"
            and c.iconFilename == "/mod/images/icons/inventory/greaseCartridgesBox.dds")
    end
end
assert(foundPackBadges and foundWasteBadges, "Consumable badges verified")
do
    local oldFileExists = fileExists
    fileExists = function(filename) return not filename:find("fendt724", 1, true) and oldFileExists(filename) end
    local found = false
    for _, part in ipairs(ADS_Inventory.collectItems(1, nil).parts) do
        found = found or part.vehicleImage == "/mod/vehicles/fendt724.xml.dds"
    end
    fileExists = oldFileExists
    assert(found, "The machine keeps its shop picture although the listed file is not on disk")
end

local usedOil = makeVehicle({ xml = "/mod/objects/oilBarrel/usedOil.xml", flags = { isWastePallet = true } })
local wasteDrums = makeVehicle({ xml = "/mod/objects/oilBarrel/wasteDrums.xml", flags = { isWastePallet = true } })
g_currentMission.vehicleSystem.vehicles = {usedOil, wasteDrums}
local wasteRows = ADS_Inventory.collectItems(1, player1).consumables
g_currentMission.vehicleSystem.vehicles = missionVehicles
local wasteIcons = {}
for _, row in ipairs(wasteRows) do
    if row.object ~= nil then wasteIcons[row.object] = row.iconFilename end
end
assert(wasteIcons[usedOil] == "/mod/images/icons/inventory/usedOil.dds")
assert(wasteIcons[wasteDrums] == "/mod/images/icons/inventory/usedFluids.dds")

local headerDriveBox = makeVehicle({ xml = engineBox.configFileName, flags = { isBox = true }, partState = { componentId = "headerDrive" } })
assert(ADS_Inventory.getItemIcon(headerDriveBox) == "/mod/images/icons/service/components/harvestDrive.dds",
    "boxed parts use the component registry's shared icon")

local foundStoragePart, foundOwnedFilter, foundOrphanPart = false, false, false
for _, p in ipairs(collected.parts) do
    if p.isStorage then
        foundStoragePart = true
        assert(p.location == ADS_Inventory.LOCATION.STORAGE)
        assert(p.canTeleport == false and p.canSell == false)
        assert(p.hasMatchingVehicle == true, "Storage part for owned tractor should match")
        assert(p.iconFilename == "/mod/images/icons/service/components/alternator.dds")
        assert(type(p.badges) == "table" and #p.badges == 2 and p.badges[1].text == "component:OEM")
    elseif p.object == oilFilter then
        foundOwnedFilter = true
        assert(p.hasMatchingVehicle == true, "Oil filter for owned Fendt 724 should match")
        assert(type(p.badges) == "table" and #p.badges == 2
            and p.badges[1].text == "consumable:ORIGINAL"
            and p.badges[2].text == "new",
            "Loose filter resolves tier badge via consumable qualities")
    elseif p.object == engineBox then
        foundOrphanPart = true
        assert(p.hasMatchingVehicle == false, "Engine box for unowned JD 8R flagged as unmatched")
        assert(type(p.badges) == "table" and #p.badges == 2
            and p.badges[1].text == "component:PREMIUM"
            and p.badges[2].text == "new")
    end
end
assert(foundStoragePart and foundOwnedFilter and foundOrphanPart, "All 3 part cases verified")

-- ==========================================================
-- 3. TELEPORT ELIGIBILITY & EXECUTION
-- ==========================================================
assert(ADS_Inventory.canTeleport(wrench, 1) == true, "Ground tool can teleport")
assert(ADS_Inventory.canTeleport(compressor, 1) == true, "Ground large equipment can teleport")
assert(ADS_Inventory.canTeleport(heldTool, 1) == false, "Held tool cannot teleport")
assert(ADS_Inventory.canTeleport(boxedTool, 1) == false, "Toolbox-stored tool cannot teleport")
assert(ADS_Inventory.canTeleport(anchoredJack, 1) == false, "Anchored jack cannot teleport")
assert(ADS_Inventory.canTeleport(canister, 1) == false, "Consumables cannot teleport")
assert(ADS_Inventory.canTeleport(oilFilter, 1) == false, "Parts cannot teleport")
assert(ADS_Inventory.canTeleport(wrench, 2) == false, "Other farm cannot teleport")

local okTp = ADS_Inventory.resetToolToStoreServer(wrench, 1)
assert(okTp == true and wrench.movedTo ~= nil, "Reset moved ground tool")
assert(math.abs(wrench.movedTo.x - 510) < 0.01 and math.abs(wrench.movedTo.y - 10) < 0.01 and math.abs(wrench.movedTo.z - 520) < 0.01,
    "Placed at store spawn slot")
assert(math.abs(wrench.movedTo.ry - math.pi / 2) < 0.01, "Oriented to store spawn direction")
assert(wrench.removedFromPhysics == true and wrench.addedToPhysics == true, "Physics cycled cleanly")
assert(wrench.dirtyFlagsRaised == 7, "Vehicle dirty flags raised")
assert(zeroedNodes[wrench.components[1].node] ~= nil, "Velocities zeroed on shop reset")

blockStoreSpawns = true
assert(ADS_Inventory.resetToolToStoreServer(drainPan, 1) == false and drainPan.movedTo == nil,
    "Returns false and leaves tool untouched when no shop spawn slot is free")
blockStoreSpawns = false

-- ==========================================================
-- 4. SELL QUOTES, BLOCKS & SETTLEMENT
-- ==========================================================
local toolQuote = ADS_Inventory.getSellQuote(wrench)
assert(toolQuote ~= nil and toolQuote.payout == 250, "Tool payout respects >= 50% of purchase price (500 * 0.5 = 250)")

local compQuote = ADS_Inventory.getSellQuote(compressor)
assert(compQuote ~= nil and compQuote.payout == 1000, "Equipment payout respects >= 50% floor (2000 * 0.5 = 1000)")

local drainPanWithWaste = makeVehicle({ xml = "/mod/objects/drainPan/drainPan.xml", flags = { isDrainPan = true, hasWaste = true }, price = 200, sellPrice = 100, wasteQuoteTotal = -20 })
local panQuote = ADS_Inventory.getSellQuote(drainPanWithWaste)
assert(panQuote ~= nil and panQuote.payout == 80, "Drain pan combines tool payout (100) + waste quote (-20)")

local wasteQuote = ADS_Inventory.getSellQuote(wastePallet)
assert(wasteQuote ~= nil and wasteQuote.payout == -45 and wasteQuote.isDisposal == true, "Waste coolant pallet quotes disposal fee")

local partQuote = ADS_Inventory.getSellQuote(engineBox)
assert(partQuote ~= nil and partQuote.payout == 1000, "Parts apply 50% remote pickup penalty (2000 * 0.5)")

local barrelQuote = ADS_Inventory.getSellQuote(barrelPallet)
assert(barrelQuote ~= nil and barrelQuote.payout == 400, "Fresh barrel pallet applies 50% remote pickup penalty (800 * 0.5)")
assert(ADS_Inventory.getSellQuote(emptyBarrelPallet).payout == 0, "Empty fresh barrel pallet pays 0")

assert(ADS_Inventory.canSell(heldTool, 1) == false, "Held tool cannot be sold")
assert(ADS_Inventory.canSell(anchoredJack, 1) == false, "Anchored jack cannot be sold")
assert(ADS_Inventory.canSell(toolCase, 1) == false, "Non-empty toolCase cannot be sold")
local reservedPart = makeVehicle({ xml = "/mod/objects/sparePartsBox/sparePartsBox.xml", flags = { isBox = true, isReserved = true }, partState = { componentId = "engine" } })
assert(ADS_Inventory.canSell(reservedPart, 1) == false, "Reserved spare part cannot be sold")
assert(ADS_Inventory.canSell(boxedTool, 1) == true, "Stored tool inside vehicle toolbox can be sold")

-- MP authorization: user 102 is not farm manager
local function getOffer(item)
    local sold, offer = ADS_Inventory.sellItemServer(item, 1, 101, false)
    assert(not sold and offer ~= nil and not item.isDeleted)
    return offer
end
do
    local oldBarrels = ADS_OilBarrels
    local trolley = makeVehicle({xml = "/mod/objects/drumTrolley/drumTrolley.xml",
        typeName = "adsPushableDrumTrolley", price = 1200, fillLevel = 0})
    ADS_OilBarrels = {DISPENSER_SPEC = "dispenser", hasTrolleyDrum = function(item) return item.dispenser ~= nil end}
    local empty = getOffer(trolley)
    trolley.dispenser = {drum = {origin = 1}}
    local sold, revised = ADS_Inventory.sellItemServer(trolley, 1, 101, false, empty.signature)
    assert(not sold and revised.payout == empty.payout and not trolley.isDeleted, "An empty drum is also cargo")
    for _, replacement in ipairs({{origin = 2}, {paint = 1}, {paint = 3}}) do
        trolley.dispenser.drum = replacement
        sold, revised = ADS_Inventory.sellItemServer(trolley, 1, 101, false, revised.signature)
        assert(not sold and revised.payout == empty.payout and not trolley.isDeleted,
            "Changing an empty drum's origin or paint requires new approval")
    end
    ADS_OilBarrels = oldBarrels
end
assert(ADS_Inventory.sellItemServer(engineBox, 1, 102, false, getOffer(engineBox).signature) == false,
    "Non-manager MP client blocked from selling")
assert(not engineBox.isDeleted)

local startBalance = farmBalances[1]
assert(ADS_Inventory.sellItemServer(boxedTool, 1, 101, false, getOffer(boxedTool).signature) == true,
    "Farm manager can sell stored tool")
assert(boxedTool.isDeleted == true, "Sold item deleted")
assert(#removedStoredItems == 1 and removedStoredItems[1].item == boxedTool and removedStoredItems[1].skipUnpark == true,
    "Stored item removed cleanly from toolbox before delete")
assert(farmBalances[1] == startBalance + 100, "Balance credited with tool payout")

-- ==========================================================
-- 5. NETWORK EVENT STREAM SYMMETRY & DISPATCH
-- ==========================================================
local objRegistry = { [55] = compressor, [56] = canister, [57] = wastePallet }
NetworkUtil = {
    writeNodeObject = function(stream, obj)
        stream[#stream + 1] = { kind = "nodeObj", value = obj == compressor and 55 or obj == wastePallet and 57 or 56 }
    end,
    readNodeObject = function(stream)
        stream.idx = (stream.idx or 0) + 1
        assert(stream[stream.idx].kind == "nodeObj", "Expected nodeObj in stream")
        return objRegistry[stream[stream.idx].value]
    end
}

function streamWriteUIntN(stream, v, bits)
    stream[#stream + 1] = { kind = "uint" .. bits, value = v }
end

function streamReadUIntN(stream, bits)
    stream.idx = (stream.idx or 0) + 1
    assert(stream[stream.idx].kind == "uint" .. bits, "Expected uint" .. bits .. " in stream")
    return stream[stream.idx].value
end

for _, kind in ipairs({"String", "Int32", "Bool", "Float32"}) do
    _G["streamWrite" .. kind] = function(stream, value)
        stream[#stream + 1] = {kind = kind, value = value}
    end
    _G["streamRead" .. kind] = function(stream)
        stream.idx = stream.idx + 1
        assert(stream[stream.idx].kind == kind)
        return stream[stream.idx].value
    end
end

local stream = {}
local sentTp = ADS_InventoryActionEvent.new(ADS_InventoryActionEvent.ACTION.TELEPORT, compressor)
sentTp:writeStream(stream, {})

local serverConn = {
    userId = 102,
    isMaster = false,
    getIsServer = function() return false end
}
g_currentMission.connectionsToPlayer[serverConn] = player1

local recvTp = ADS_InventoryActionEvent.emptyNew()
recvTp:readStream(stream, serverConn)
assert(compressor.movedTo ~= nil and math.abs(compressor.movedTo.x - 510) < 0.01 and math.abs(compressor.movedTo.z - 520) < 0.01,
    "Client->server TELEPORT event resets tool to shop spawn")

local sellStream = {}
local toServer = {getIsServer = function() return true end}
local sentSell = ADS_InventoryActionEvent.new(ADS_InventoryActionEvent.ACTION.QUOTED_SALE, canister,
    1, getOffer(canister).signature)
sentSell:writeStream(sellStream, toServer)

local recvSellDenied = ADS_InventoryActionEvent.emptyNew()
recvSellDenied:readStream(sellStream, serverConn)
assert(not canister.isDeleted, "Non-manager SELL event rejected on server")

sellStream.idx = 0
local managerConn = {
    userId = 101,
    isMaster = false,
    getIsServer = function() return false end
}
g_currentMission.connectionsToPlayer[managerConn] = player1
do
    local item = makeVehicle({xml = canister.configFileName, flags = {isCanister = true}, resaleValue = 90})
    local first, second = getOffer(item), getOffer(item)
    local before, deletions = farmBalances[1], 0
    function item:delete()
        self.markedForDeletion = true
        deletions = deletions + 1
    end
    local event = ADS_InventoryActionEvent
    event.new(event.ACTION.QUOTED_SALE, item, 1, first.signature):run(managerConn)
    assert(item.markedForDeletion and item:getIsSynchronized() and not item.isDeleted)
    event.new(event.ACTION.QUOTED_SALE, item, 2, second.signature):run(managerConn)
    assert(deletions == 1 and farmBalances[1] == before + 45 and ADS_Inventory.getSellQuote(item) == nil,
        "Two confirmed quotes before deferred removal pay only once")
end
do
    local remote = {farmId = 1}
    local item = makeVehicle({xml = canister.configFileName, flags = {isCanister = true}, resaleValue = 80})
    local box = ADS_VehicleToolBox
    box.isContainer = function(v) return v == tractor end
    box.getSlots = function() return {[2] = item}, 4 end
    ADS_Canisters.isStored = function(v) return containerMap[v] ~= nil end
    ADS_Canisters.isWasteCanister = function() return false end
    containerMap[item], parkedSet[item] = tractor, true
    local oldAccess = g_currentMission.accessHandler.canPlayerAccess
    local allowed, offer = true, nil
    g_currentMission.accessHandler.canPlayerAccess = function(_, v, player)
        return v ~= tractor or (player == remote and allowed)
    end
    g_currentMission.connectionsToPlayer[managerConn] = remote
    managerConn.sendEvent = function(_, event) offer = event.offer end
    local function request(signature)
        ADS_InventoryActionEvent.new(ADS_InventoryActionEvent.ACTION.QUOTED_SALE, item, 2, signature):run(managerConn)
    end
    local before = farmBalances[1]
    request()
    assert(offer and not ADS_Inventory.canLocalPlayerSell(item), "Only the requesting player has container access")
    assert(not ADS_Inventory.sellItemServer(item, 1, 101, false, offer.signature), "Missing remote player denied")
    allowed = false
    request(offer.signature)
    assert(not item.isDeleted and containerMap[item] == tractor and farmBalances[1] == before,
        "Revoking container access before confirmation prevents an inventory sale")
    allowed = true
    request(offer.signature)
    assert(item.isDeleted and containerMap[item] == nil and farmBalances[1] == before + offer.payout)
    g_currentMission.connectionsToPlayer[managerConn] = player1
    g_currentMission.accessHandler.canPlayerAccess = oldAccess
    managerConn.sendEvent = nil
    box.isContainer, box.getSlots = nil, nil
    ADS_Canisters.isStored, ADS_Canisters.isWasteCanister = nil, nil
end
for _, legacy in ipairs({2, 3}) do
    local old = {}
    ADS_InventoryActionEvent.new(legacy, canister):writeStream(old, toServer)
    ADS_InventoryActionEvent.emptyNew():readStream(old, managerConn)
    assert(old.idx == 2 and #old == 2 and not canister.isDeleted, "No sale without a quote")
end
local oldLevel = canister.getFillUnitFillLevel
canister.getFillUnitFillLevel = function() return 9 end
local before = farmBalances[1]
local revised
managerConn.sendEvent = function(_, event) revised = event.offer end
ADS_InventoryActionEvent.emptyNew():readStream(sellStream, managerConn)
assert(revised.payout == getOffer(canister).payout and revised.signature ~= sentSell.signature
    and not canister.isDeleted and farmBalances[1] == before, "Same-price contents change requires confirmation")
canister.getFillUnitFillLevel = oldLevel
sellStream.idx = 0
local recvSellOk = ADS_InventoryActionEvent.emptyNew()
recvSellOk:readStream(sellStream, managerConn)
assert(canister.isDeleted == true, "Farm manager SELL event executed on server")

-- ==========================================================
-- 6. INVENTORY COLUMN SORTING
-- ==========================================================

-- Deliver both legs of a real quote exchange separately. Change the price
-- after the player accepts but before the server receives the message.
do
    local events, page = ADS_InventoryActionEvent, ADS_InventoryPage
    local oldDialog, oldClient, oldServer, oldReload = YesNoDialog, g_client, g_server, page.reload
    local oldText, oldHasText = g_i18n.getText, g_i18n.hasText
    local frame = {updateBalanceDisplay = function() end, updateActionButtons = function() end}
    local row = {adsInvRow = {object = wastePallet, name = "Drums"}}
    local request, response, confirm, message
    local settled, prompts = 0, 0
    local function write(connection, event)
        local data = {}
        event:writeStream(data, connection)
        return data
    end
    local function read(data, connection)
        data.idx = 0
        events.emptyNew():readStream(data, connection)
        assert(data.idx == #data, "Inventory stream read and write must agree")
    end
    local function deliver(data, connection)
        g_server, response = oldServer, nil
        read(data, connection)
        g_server = nil
    end
    toServer.sendEvent = function(conn, event) request = write(conn, event) end
    managerConn.sendEvent = function(conn, event) response = write(conn, event) end
    g_server, g_client = nil, {getServerConnection = function() return toServer end}
    g_i18n.getText = function(self, key)
        if key == "ads_ingame_menu_inv_waste_confirm" then return "%s: %s" end
        if key == "ads_ingame_menu_inv_waste_take_confirm" then return "Take %s: %s" end
        if key == "ads_infohud_pallet_barrels" then return "Pallet of Drums" end
        if key == "ads_barrel_pallet_used_coolant" then return "Used Fluids Drum" end
        return oldText(self, key)
    end
    g_i18n.hasText = function(_, key) return key == "ads_barrel_pallet_used_coolant" or key == "ads_infohud_pallet_barrels" end
    YesNoDialog = {show = function(callback, target, text, title)
        assert(target == frame and title == "ads_disposal_confirm")
        prompts, confirm, message = prompts + 1, callback, text
    end}
    page.reload = function() end
    ADS_UsedFluids.settleInventoryWasteServer = function(item, quote)
        assert(item == wastePallet and quote.total == -55)
        settled = settled + 1
        item.flags.hasWaste = false
        return true
    end

    page.onClickSell(frame, row)
    local id = request[3].value
    local offer = {drumLabel = "ads_barrel_pallet_used_coolant", liters = 18, wasteOnly = true, payout = -8}
    read(write(managerConn, events.new(events.ACTION.QUOTED_SALE, wastePallet, id, "server", offer)), toServer)
    assert(message == "Used Fluids Drum (18 l): $-8", "Use the server label even on the first confirmation")
    confirm(frame, false)
    page.onClickSell(frame, row)
    wastePallet.takeContainer = true
    deliver(request, managerConn)
    wastePallet.takeContainer = false
    read(response, toServer)
    assert(message == "Take Pallet of Drums (100 l): $-45", "The server's decision about the container survives the round trip")
    confirm(frame, false)
    prompts = 0
    page.onClickSell(frame, row)
    assert(#request == 4 and request[1].kind == "uint2" and request[1].value == events.ACTION.QUOTED_SALE)
    deliver(request, managerConn)
    assert(prompts == 0 and settled == 0)
    local delayed = response
    page.onClickSell(frame, row)
    read(delayed, toServer)
    assert(prompts == 0, "A superseded quote cannot open a dialog")
    deliver(request, managerConn)
    read(response, toServer)
    assert(prompts == 1 and message == "Drums: $-45")
    confirm(frame, true)
    wastePallet.wasteQuoteTotal = -55
    deliver(request, managerConn)
    assert(settled == 0 and not wastePallet.isDeleted)
    read(response, toServer)
    assert(prompts == 2 and message == "ads_ingame_menu_inv_quote_changed\n\nDrums: $-55")
    confirm(frame, true)
    deliver(request, serverConn)
    assert(settled == 0 and response == nil, "Recheck farm manager rights at settlement")
    deliver(request, managerConn)
    assert(settled == 1 and response == nil)
    deliver(request, managerConn)
    assert(settled == 1 and not wastePallet.isDeleted, "Replaying a handover cannot sell the pallet")
    page.onFrameClose(frame)
    read(response, toServer)
    assert(prompts == 2 and frame.pendingSale == nil, "Ignore late quotes after leaving the menu")

    -- A host uses the same approval path without a network round trip.
    g_client, g_server = oldClient, oldServer
    wastePallet.flags.hasWaste = true
    page.onClickSell(frame, row)
    wastePallet.wasteQuoteTotal = -45
    confirm(frame, true)
    assert(prompts == 4 and message:find("$-45", 1, true) and settled == 1)
    confirm(frame, false)
    assert(frame.pendingSale == nil and settled == 1 and not wastePallet.isDeleted)
    ADS_UsedFluids.settleInventoryWasteServer = nil
    YesNoDialog, page.reload, g_i18n.getText, g_i18n.hasText = oldDialog, oldReload, oldText, oldHasText
end

local toolRows = {
    { uniqueId = "t1", name = "Wrench", detailText = "-", location = "ground", distance = 250, locationText = "On ground - 250 m", sellPrice = 100 },
    { uniqueId = "t2", name = "Compressor", detailText = "-", location = "ground", distance = 12, locationText = "On ground - 12 m", sellPrice = 800 },
    { uniqueId = "t3", name = "Case", detailText = "3/8 slots", location = "toolbox", locationText = "Toolbox: Fendt", sellPrice = 450 }
}
ADS_InventoryPage.sortRows(toolRows, "price", true)
assert(toolRows[1].uniqueId == "t1" and toolRows[2].uniqueId == "t3" and toolRows[3].uniqueId == "t2", "Tools price asc")
ADS_InventoryPage.sortRows(toolRows, "price", false)
assert(toolRows[1].uniqueId == "t2" and toolRows[2].uniqueId == "t3" and toolRows[3].uniqueId == "t1", "Tools price desc")
ADS_InventoryPage.sortRows(toolRows, "location", true)
assert(toolRows[1].uniqueId == "t2" and toolRows[2].uniqueId == "t1" and toolRows[3].uniqueId == "t3", "Tools location numeric ground distance")
ADS_InventoryPage.sortRows(toolRows, "name", true)
assert(toolRows[1].uniqueId == "t3" and toolRows[2].uniqueId == "t2" and toolRows[3].uniqueId == "t1", "Tools name asc")

local consRows = {
    { uniqueId = "c1", name = "Battery", badges = { { text = "S" }, { text = "Original" } }, quantityText = "3 pcs" },
    { uniqueId = "c2", name = "Oil", badges = { { text = "Premium" } }, quantityText = "10.0 / 30 l" },
    { uniqueId = "c3", name = "Drum", badges = { { text = "Lizard" } }, quantityText = "800 l (4)" }
}
ADS_InventoryPage.sortRows(consRows, "quantity", true)
assert(consRows[1].uniqueId == "c1" and consRows[2].uniqueId == "c2" and consRows[3].uniqueId == "c3", "Consumables quantity numeric asc (3 < 10 < 800)")
ADS_InventoryPage.sortRows(consRows, "class", true)
assert(consRows[1].uniqueId == "c3" and consRows[2].uniqueId == "c2" and consRows[3].uniqueId == "c1", "Consumables class badge text asc")

local partRows = {
    { uniqueId = "p1", name = "Filter B", badges = { { text = "OEM" }, { text = "new" } }, vehicleLabel = "JOHNDEERE 8R", isStorage = false, sellPrice = 90 },
    { uniqueId = "p2", name = "Filter A", badges = { { text = "Aftermarket" }, { text = "new" } }, vehicleLabel = "CASE IH", isStorage = false, sellPrice = 45 },
    { uniqueId = "p3", name = "Alternator", badges = { { text = "OEM" }, { text = "used" } }, vehicleLabel = "FENDT 724", isStorage = true, sellPrice = 0 }
}
ADS_InventoryPage.sortRows(partRows, "name", true)
assert(partRows[1].uniqueId == "p3" and partRows[2].uniqueId == "p2" and partRows[3].uniqueId == "p1", "Parts name asc")
ADS_InventoryPage.sortRows(partRows, "status", true)
assert(partRows[1].uniqueId == "p2" and partRows[2].uniqueId == "p1" and partRows[3].uniqueId == "p3", "Parts status asc")
ADS_InventoryPage.sortRows(partRows, "price", true)
assert(partRows[1].uniqueId == "p3" and partRows[2].uniqueId == "p2" and partRows[3].uniqueId == "p1", "Parts storage sorted before priced world items asc")

-- ==========================================================
-- 7. CONSUMABLE GROUPING & EXPAND/COLLAPSE
-- ==========================================================
local consByObj = {}
local storageConsEntry = nil
for _, c in ipairs(collected.consumables) do
    if c.isStorage then
        storageConsEntry = c
    else
        consByObj[c.object] = c
    end
end
assert(consByObj[canister].groupKey == "motorOil" and consByObj[canister].quantityValue == 10 and consByObj[canister].quantityUnit == "liters")
assert(consByObj[barrelPallet].groupKey == "motorOil" and consByObj[barrelPallet].quantityUnit == "liters")
assert(consByObj[wastePallet].groupKey == "usedFluids" and consByObj[wastePallet].quantityUnit == "liters")
assert(consByObj[greaseBox].groupKey == "grease" and consByObj[greaseBox].quantityValue == 7 and consByObj[greaseBox].quantityUnit == "pcs")
assert(consByObj[airFilterPack].groupKey == "airFilter" and consByObj[airFilterPack].quantityValue == 1 and consByObj[airFilterPack].quantityUnit == "pcs")
assert(storageConsEntry ~= nil and storageConsEntry.groupKey == "motorOil" and storageConsEntry.quantityValue == 40 and storageConsEntry.quantityUnit == "liters",
    "Storage canister pallet computes total liters in group metadata")

local looseCanisterCases = {
    { path = "items/motorOil30.xml", fill = { fillType = 4, fillLevel = 4 },
        key = "coolant", tier = "PREMIUM", liters = 4, text = "4.0 / 30 l" },
    { path = "items/coolant_premium.xml", fill = { fillType = 5, fillLevel = 2.5 },
        key = "gearOil", tier = "LIZARD", liters = 2.5, text = "2.5 / 10 l" },
    { path = "items/hydraulicOil.xml", fill = { fillType = 4, fillLevel = 0.0005 },
        key = "other:canister", text = "0 / 10 l" },
    { path = "items/gearOil30.xml", fill = { fillType = 5, fillLevel = 0 },
        key = "other:canister", text = "0 / 30 l" },
    { path = "items/hydraulicOil30.xml", fill = { fillType = 9, fillLevel = 12 },
        key = "usedOil", liters = 12, text = "12.0 / 30 l" },
    { path = "items/uttoOil30.xml", fill = { fillLevel = 7 },
        key = "transmissionHydraulicOil", liters = 7, text = "7.0 / 30 l" },
    { path = "items/gearOil.xml", key = "gearOil", liters = 10, text = "1 × 10 l" },
    { path = "coolantCanister.xml", key = "coolant", liters = 10, text = "1 × 10 l" }
}
local storedObjects = storagePlaceable.spec_objectStorage.storedObjects
for _, case in ipairs(looseCanisterCases) do
    storedObjects[#storedObjects + 1] = {
        getXMLFilename = function() return "/mod/objects/canister/" .. case.path end,
        palletAttributes = case.fill
    }
end
local warehoused = {}
for _, row in ipairs(ADS_Inventory.collectItems(1, player1).consumables) do
    if row.isStorage then
        warehoused[row.storeItem.xmlFilename] = row
    end
end
for _, case in ipairs(looseCanisterCases) do
    local row = warehoused["/mod/objects/canister/" .. case.path]
    assert(row ~= nil and row.name == "Canister", "Missing stored canister " .. case.path)
    assert(row.groupKey == case.key and row.quantityText == case.text, "Unexpected contents for " .. case.path)
    assert(row.quantityValue == (case.liters or 1) and row.quantityUnit == (case.liters and "liters" or "pcs"),
        "Storage group totals use actual liters or count empty canisters as pieces")
    if case.tier ~= nil then
        assert(#row.badges == 1 and row.badges[1].text == "consumable:" .. case.tier)
        assert(row.iconFilename == row.groupIcon and row.iconFilename:find(case.key .. ".dds", 1, true))
    else
        assert(#row.badges == 0)
    end
    assert(not row.iconFilename:find("%.xml%.dds$"), "Stored consumables must not use the store thumbnail")
    if case.key == "other:canister" then
        assert(row.iconFilename == "/mod/images/icons/inventory/emptyCanister.dds" and row.groupIcon == row.iconFilename)
    end
end

local sampleConsumables = {
    { uniqueId = "oil_can1", category = "consumables", groupKey = "motorOil", groupName = "Engine oil", iconFilename = "motorOil.dds", name = "Engine oil", quantityValue = 10.5, quantityUnit = "liters", quantityText = "10.5 / 30 l", isStorage = false, sellPrice = 60 },
    { uniqueId = "oil_pal1", category = "consumables", groupKey = "motorOil", groupName = "Engine oil", iconFilename = "motorOil.dds", name = "Engine oil Drum", quantityValue = 200, quantityUnit = "liters", quantityText = "200 l (1)", isStorage = false, sellPrice = 400 },
    { uniqueId = "oil_stor", category = "consumables", groupKey = "motorOil", groupName = "Engine oil", iconFilename = "motorOil.dds", name = "Engine oil 10L", quantityValue = 40, quantityUnit = "liters", quantityText = "4 × 10 l", isStorage = true, sellPrice = 0 },
    { uniqueId = "af_1", category = "consumables", groupKey = "airFilter", groupName = "Air filter", iconFilename = "airFilter.dds", name = "Air filter", quantityValue = 3, quantityUnit = "pcs", quantityText = "3 pcs", isStorage = false, sellPrice = 90 },
    { uniqueId = "grease_1", category = "consumables", groupKey = "grease", groupName = "Grease", iconFilename = "grease.dds", name = "Grease Box", quantityValue = 7, quantityUnit = "pcs", quantityText = "7 / 10", isStorage = false, sellPrice = 50 },
    { uniqueId = "stor_only", category = "consumables", groupKey = "coolant", groupName = "Coolant", iconFilename = "coolant.dds", name = "Coolant 10L", quantityValue = 20, quantityUnit = "liters", quantityText = "2 × 10 l", isStorage = true, sellPrice = 0 }
}

local collapsedRows = ADS_InventoryPage.buildDisplayRows("consumables", sampleConsumables, {}, "name", true)
assert(#collapsedRows == 4, "Expected 4 collapsed consumable groups, got " .. #collapsedRows)
assert(collapsedRows[1].isGroup and collapsedRows[1].groupKey == "airFilter" and collapsedRows[1].quantityText == "3 pcs")
assert(collapsedRows[2].isGroup and collapsedRows[2].groupKey == "coolant" and collapsedRows[2].quantityText == "20 l" and collapsedRows[2].hasPricedItem == false)
assert(collapsedRows[3].isGroup and collapsedRows[3].groupKey == "motorOil" and collapsedRows[3].quantityText == "250.5 l" and collapsedRows[3].sellPrice == 460 and collapsedRows[3].itemCount == 3)
assert(collapsedRows[4].isGroup and collapsedRows[4].groupKey == "grease" and collapsedRows[4].quantityText == "7 pcs" and collapsedRows[4].sellPrice == 50)

local expandedRows = ADS_InventoryPage.buildDisplayRows("consumables", sampleConsumables, { motorOil = true }, "quantity", false)
assert(#expandedRows == 7, "Expanded motorOil inserts 3 children (4 groups + 3 items)")
assert(expandedRows[1].isGroup and expandedRows[1].groupKey == "motorOil" and expandedRows[1].expanded == true, "Quantity desc sorts motorOil (250.5) first")
assert(not expandedRows[2].isGroup and expandedRows[2].uniqueId == "oil_pal1", "Children sorted by quantity desc (200 -> 40 -> 10.5)")
assert(not expandedRows[3].isGroup and expandedRows[3].uniqueId == "oil_stor")
assert(not expandedRows[4].isGroup and expandedRows[4].uniqueId == "oil_can1")
assert(expandedRows[5].isGroup and expandedRows[5].groupKey == "coolant")

local mockConsList = {}
local mockFrame = {
    invConsumablesList = mockConsList,
    invDisplayRows = { consumables = expandedRows },
    invRows = { tools = {}, consumables = sampleConsumables, parts = {} },
    invSelectedIndex = { consumables = 1 },
    invSelectedCategory = "consumables"
}
assert(ADS_InventoryPage.getCellTypeForItemInSection(mockFrame, mockConsList, 1) == "invConsumablesGroupTemplate")
assert(ADS_InventoryPage.getCellTypeForItemInSection(mockFrame, mockConsList, 2) == "invConsumablesItemTemplate")
assert(ADS_InventoryPage.getSelectedRow(mockFrame) == nil,
    "Group row selection hides item details panel")
mockFrame.invSelectedIndex.consumables = 2
assert(ADS_InventoryPage.getSelectedRow(mockFrame).uniqueId == "oil_pal1",
    "Expanded child item selection populates item details panel")

-- ==========================================================
-- 8. PURPOSE, CONTENTS AND SUMMARY
-- ==========================================================
local caseRow = checkedToolIcons[toolCase]
assert(caseRow.purposeText == "ads_inv_purpose_storage" or caseRow.purposeText == "storage", "Tool case purpose")
assert(caseRow.contents.unit == "slots" and caseRow.contents.capacity > 0
    and caseRow.detailText == caseRow.contents.text, "Tool case reports its slots")
assert(checkedToolIcons[wrench].contents == nil and checkedToolIcons[wrench].detailText == "-",
    "Hand tools hold nothing")

local case = {}
local summaryItems = {
    tools = {
        { name = "Case", location = "ground", sellPrice = 230, contents = { unit = "slots", used = 3, capacity = 8, text = "3/8" }, object = case },
        { name = "Van", location = "ground", sellPrice = 1000, contents = { unit = "slots", used = 11, capacity = 24, text = "11/24" } },
        { name = "Dispenser", location = "connected", sellPrice = 300,
            contents = { unit = "liters", used = 190, capacity = 200, fluidKey = "motorOil", fluidName = "Engine oil" } },
        { name = "Drain cart", location = "ground", sellPrice = 100,
            contents = { unit = "liters", used = 20, capacity = 65, text = "20 / 65 l", fluidKey = "usedOil" } },
        { name = "Ratchet", location = "toolcase", sellPrice = 20, locationInfo = { container = case } }
    },
    consumables = {
        { name = "Canister", groupKey = "motorOil", groupName = "Engine oil", quantityValue = 4.2, sellPrice = 13 },
        { name = "Drum", groupKey = "gearOil", groupName = "Gearbox oil", quantityValue = 225.1, sellPrice = 1977 },
        { name = "Used oil", groupKey = "usedOil", groupName = "Used oil", quantityValue = 100, sellPrice = -20 },
        { name = "Cartridge", groupKey = "grease", quantityValue = 1, sellPrice = 6, locationInfo = { container = case } },
        { name = "Cartridge", groupKey = "grease", quantityValue = 1, sellPrice = 6, locationInfo = { container = case } }
    },
    parts = { { name = "Fan", isReserved = true, sellPrice = 50 } }
}
local summary = ADS_Inventory.buildSummary(summaryItems)
assert(summary.categories.tools.count == 5 and summary.categories.tools.value == 1650)
assert(summary.count == 11 and summary.value == 3682)
assert(summary.inUse == 1 and summary.kinds == 4 and summary.reserved == 1)
local liters = {}
for _, fluid in ipairs(summary.fluids) do
    assert(fluid.name ~= nil and fluid.iconFilename ~= nil, fluid.key)
    liters[fluid.key] = fluid.liters
end
assert(#summary.fluids == 8 and liters.coolant == 0, "Fluids out of stock are listed too")
assert(math.abs(liters.motorOil - 194.2) < 0.001 and liters.usedOil == 120, "Tanks and canisters add up")

local storedRows = ADS_Inventory.getStoredItems(summaryItems)[case]
assert(#storedRows == 3 and storedRows[1].name == "Ratchet", "The case holds a tool and two consumables")
local closedTools = ADS_InventoryPage.buildToolRows(summaryItems, {}, "name", true)
assert(#closedTools == 4 and closedTools[1].name == "Case" and closedTools[1].expandKey ~= nil
    and closedTools[4].expandKey == nil, "A stored tool has its row in its container only")
local openTools = ADS_InventoryPage.buildToolRows(summaryItems, { [closedTools[1].expandKey] = true }, "name", true)
assert(#openTools == 7 and openTools[2].isNested and openTools[4].isNested and not openTools[5].isNested)

-- The card and the summary are filled for every kind of item.
local function makeStub()
    return setmetatable({ position = { 0, 0 } }, { __index = function(_, key)
        if key == "setText" then return function(self, text)
            assert(type(text) == "string", "setText expects a string")
            self.text = text
        end end
        if key == "setVisible" then return function(self, value) self.visible = value == true end end
        if key == "setDisabled" then return function(self, value) self.disabled = value == true end end
        if type(key) == "string" and key:find("^set") or key == "reloadData" then return function() end end
        return nil
    end })
end
local cardFrame = setmetatable({}, { __index = function(self, key)
    if type(key) == "string" and (key:find("^inv") or key == "itemDetailsMap") then
        local stub = makeStub()
        rawset(self, key, stub)
        return stub
    end
    return nil
end })
GuiUtils = GuiUtils or {}
GuiUtils.getNormalizedScreenValues = GuiUtils.getNormalizedScreenValues or function() return { 1, 1 } end
GuiUtils.getUVs = GuiUtils.getUVs or function() return { 0, 0, 0, 1, 1, 0, 1, 1 } end
GuiOverlay = GuiOverlay or { STATE_NORMAL = 1 }
Overlay = Overlay or { DEFAULT_UVS = { 0, 0, 0, 1, 1, 0, 1, 1 } }
ADS_Utils = ADS_Utils or {}
ADS_Utils.COLOR_WORKSHOP_POSITIVE = ADS_Utils.COLOR_WORKSHOP_POSITIVE or { 0, 1, 0, 1 }
cardFrame.invRows = collected
cardFrame.invDisplayRows = { consumables = collected.consumables, parts = collected.parts, tools = collected.tools }
cardFrame.invSummary = ADS_Inventory.buildSummary(collected)
ADS_InventoryPage.updateSummary(cardFrame)
assert(cardFrame.invToolsTileCount.text == "9" and cardFrame.invToolsTileValue.text ~= nil)
assert(cardFrame.invNavToolsCount.text == "9" and cardFrame.invNavToolsNote.text:find(" · ", 1, true),
    "The card of a category repeats its value")
-- The slider must end up at the screen edge after the section is laid out, in the same frame.
local layoutCalls = {}
cardFrame.invToolsSection.updateAbsolutePosition = function() table.insert(layoutCalls, "section") end
cardFrame.updateScreenEdgeSliders = function() table.insert(layoutCalls, "slider") end
ADS_InventoryPage.applyActiveCategoryView(cardFrame)
assert(layoutCalls[#layoutCalls] == "slider" and layoutCalls[1] == "section", "Slider returns to the screen edge")
assert(cardFrame.invTotals.visible and cardFrame.invTotalValue.text ~= nil, "The band under the table sums it up")
assert(cardFrame.invNavToolsSelection.visible and not cardFrame.invNavPartsSelection.visible and cardFrame.invZone.visible)
ADS_InGameMenuFrame = ADS_InGameMenuFrame or {}
ADS_InGameMenuFrame.TABLE_EXTRA_ROWS = ADS_InGameMenuFrame.TABLE_EXTRA_ROWS or 7
ADS_Config.HUD.HIDE_INVENTORY_DETAILS = true
ADS_InventoryPage.applyActiveCategoryView(cardFrame)
assert(not cardFrame.invZone.visible, "The player can hide the zone below the table")
ADS_Config.HUD.HIDE_INVENTORY_DETAILS = false
assert(cardFrame.invFluidValue8.text:find(" l$") and cardFrame.invFluidName1.text ~= nil)
for _, category in ipairs({ "tools", "consumables", "parts" }) do
    for index, row in ipairs(collected[category]) do
        cardFrame.invSelectedCategory = category
        cardFrame.invSelectedIndex = { [category] = index }
        ADS_InventoryPage.updateDetailsPanel(cardFrame)
        assert(cardFrame.invItemPanel.visible and cardFrame.invItemName.text == row.name)
        assert(cardFrame.invTeleportButton.adsInvRow == row
            and cardFrame.invTeleportButton.disabled == not row.canTeleport)
        assert(not row.isStorage or cardFrame.invSellButton.disabled, "Stored items cannot be sold from the menu")
    end
end

-- A click opens a container, its items have cards of their own.
local canisterRow = { uniqueId = "can", category = "consumables", name = "Canister", groupKey = "motorOil",
    groupName = "Engine oil", quantityUnit = "liters", quantityValue = 4, quantityText = "4 / 10 l", sellPrice = 13,
    placeText = "Case", distance = 5, worldX = 1, worldZ = 1,
    contents = { unit = "liters", used = 4, capacity = 10 }, locationInfo = { container = case, location = "toolcase" } }
assert(ADS_Inventory.getItemTitle(canisterRow) == "Engine oil · Canister", "A canister names its fluid")
local clickFrame = setmetatable({}, getmetatable(cardFrame))
ADS_InventoryPage.resetState(clickFrame)
clickFrame.updateActionButtons, clickFrame.playSample = function() end, function() end
GuiSoundPlayer = GuiSoundPlayer or { SOUND_SAMPLES = { CLICK = 1 } }
clickFrame.invToolsList, clickFrame.invConsumablesList = makeStub(), makeStub()
clickFrame.invRows = { consumables = { canisterRow }, parts = {},
    tools = { { uniqueId = "case", category = "tools", name = "Case", object = case, sellPrice = 230,
        contents = { unit = "slots", used = 1, capacity = 8, text = "1/8" } } } }
clickFrame.invSummary = ADS_Inventory.buildSummary(clickFrame.invRows)
clickFrame.invSelectedCategory = "tools"
clickFrame.invDisplayRows.tools = ADS_InventoryPage.buildToolRows(clickFrame.invRows, {}, "name", true)
ADS_InventoryPage.onClickRow(clickFrame, clickFrame.invToolsList, 1)
assert(#clickFrame.invDisplayRows.tools == 2 and clickFrame.invFactValue3.text == "1 / 8")
assert(ADS_InventoryPage.getCellTypeForItemInSection(clickFrame, clickFrame.invToolsList, 2) == "invToolsNestedTemplate")
clickFrame.invSelectedIndex.tools = 2
assert(ADS_InventoryPage.getSelectedRow(clickFrame) == canisterRow)
local cell, attributes = {}, {}
function cell:getAttribute(name)
    attributes[name] = attributes[name] or makeStub()
    return attributes[name]
end
for index, isShown in ipairs({ true, false }) do
    ADS_InventoryPage.populateCellForItemInSection(clickFrame, clickFrame.invToolsList, index, cell)
    assert(attributes.expandButton.visible == isShown, "Only a tool with contents opens")
end
assert(attributes.itemNameText.text == "Engine oil · Canister" and attributes.itemContentsText.text == "4 / 10 l")

clickFrame.invDisplayRows.consumables =
    ADS_InventoryPage.buildDisplayRows("consumables", clickFrame.invRows.consumables, {}, "name", true)
clickFrame.invSelectedCategory = "consumables"
ADS_InventoryPage.updateDetailsPanel(clickFrame)
assert(clickFrame.invItemName.text == "Engine oil" and clickFrame.invFactValue2.text == "4 l"
    and clickFrame.invSellButton.disabled, "A group card sums up its stock")

-- Parts are grouped by machine, identical ones share a row.
local function part(id, name, model, distance)
    return { uniqueId = id, category = "parts", name = name, statusText = "OEM · new", sellPrice = 100,
        groupKey = "vehicle:" .. model, groupName = model, vehicleLabel = model, hasMatchingVehicle = model == "JD",
        quantityValue = 1, quantityUnit = "pcs", placeText = "On ground", distance = distance, worldX = 1, worldZ = 1 }
end
local farClutch, nearClutch = part("c1", "Clutch", "JD", 45), part("c2", "Clutch", "JD", 41)
clickFrame.invRows = { tools = {}, consumables = {},
    parts = { farClutch, part("p", "Pump", "JD", 5), nearClutch, part("i", "Clutch", "IVECO", 9) } }
local partGroups = ADS_InventoryPage.buildDisplayRows("parts", clickFrame.invRows.parts, { ["vehicle:JD"] = true }, "name", true)
assert(#partGroups == 4 and partGroups[1].groupTitle == "IVECO" and partGroups[2].quantityText:find("^3 ")
    and partGroups[3].quantityValue == 2 and partGroups[3].sellPrice == 200 and partGroups[3].distance == 41,
    "Identical parts of one machine share a row")
clickFrame.invDisplayRows.parts, clickFrame.invSelectedCategory = partGroups, "parts"
clickFrame.invSelectedIndex.parts = 3
ADS_InventoryPage.updateDetailsPanel(clickFrame)
assert(ADS_InventoryPage.getSelectedRow(clickFrame) == nearClutch and clickFrame.invFactValue4.text:find("^2 "),
    "The nearest of identical parts acts")
clickFrame.invSelectedIndex.parts = 1
ADS_InventoryPage.updateDetailsPanel(clickFrame)
assert(clickFrame.invItemName.text == "IVECO" and clickFrame.invSellButton.disabled, "A machine has a card of its own")

-- ==========================================================
-- OLDER SAVEGAMES: LEASED AND WORN EQUIPMENT
-- ==========================================================
do
    local function worn(opts)
        local v = makeVehicle(opts)
        v.damage, v.wear = 0.4, 0.3
        v.getDamageAmount = function(self) return self.damage end
        v.setDamageAmount = function(self, amount) self.damage = amount end
        v.getWearTotalAmount = function(self) return self.wear end
        v.addWearAmount = function(self, amount) self.wear = math.clamp(self.wear + amount, 0, 1) end
        return v
    end
    local LEASED = VehiclePropertyState.LEASED
    local cartXml = "/mod/objects/oilDispenser/oilDispenser.xml"
    local owned = worn({xml = cartXml, typeName = "ADS_TEST.adsPushableOilDispenser"})
    local leasedCompressor = worn({xml = "/mod/objects/airCompressor/airCompressor.xml",
        typeName = "ADS_TEST.adsPushableAirCompressor", propertyState = LEASED})
    local leasedTrolley = worn({xml = cartXml, typeName = "ADS_TEST.adsPushableOilDispenser", propertyState = LEASED})
    local daily = worn({xml = "/mod/objects/ivecoDaily/daily.xml", typeName = "ADS_TEST.adsDailyService", propertyState = LEASED})
    local leasedBody = worn({xml = "/mod/objects/superDutyWorkshop/superDutyWorkshop.xml",
        typeName = "ADS_TEST.adsSuperDutyWorkshop", propertyState = LEASED, flags = {isSkid = true}})
    assert(ADS_Inventory.classifyVehicle(leasedBody) == ADS_Inventory.CATEGORY.TOOLS)
    local tractor = worn({xml = "/game/data/vehicles/fendt/tractor.xml", typeName = "tractor", propertyState = LEASED})
    local savedVehicles, savedBarrels, savedHeadless = g_currentMission.vehicleSystem.vehicles, ADS_OilBarrels, ADS_Utils.isHeadlessServer
    local savedServer, savedBase = g_server, FSBaseMission
    local handedOver, notes = {}, 0
    ADS_OilBarrels = {isTrolley = function(v) return v == leasedTrolley end, hasTrolleyDrum = function() return true end,
        leaveDrumAndDeleteServer = function(v) handedOver[#handedOver + 1] = v end}
    ADS_Utils.isHeadlessServer = function() return false end
    FSBaseMission = {INGAME_NOTIFICATION_INFO = 1}
    g_currentMission.addIngameNotification = function() notes = notes + 1 end
    g_currentMission.vehicleSystem.vehicles = {owned, leasedCompressor, leasedTrolley, leasedBody, daily, tractor}

    g_server = nil
    assert(ADS_Inventory.settleEquipmentServer() == 0 and owned.damage == 0.4, "Clients change nothing")
    g_server = savedServer or {}
    assert(ADS_Inventory.settleEquipmentServer() == 2 and notes == 1)
    assert(leasedCompressor.isDeleted and #handedOver == 1 and handedOver[1] == leasedTrolley, "Leased equipment is taken back")
    assert(not owned.isDeleted and owned.damage == 0 and owned.wear == 0, "Owned equipment stays, without wear")
    assert(not leasedBody.isDeleted and leasedBody.propertyState == LEASED, "A lease the shop offers is kept")
    leasedBody.price, owned.price = 1000, 1000
    leasedBody.getPrice, owned.getPrice = function() return 1000 end, function() return 1000 end
    assert(ADS_Inventory.getSellQuote(leasedBody).payout == 0 and ADS_Inventory.getSellQuote(owned).payout > 0,
        "Leased equipment is returned without a payout")
    for _, vehicle in ipairs({daily, tractor}) do
        assert(not vehicle.isDeleted and vehicle.damage == 0.4 and vehicle.wear == 0.3, "Real vehicles are untouched")
    end
    g_currentMission.vehicleSystem.vehicles, ADS_OilBarrels, ADS_Utils.isHeadlessServer = savedVehicles, savedBarrels, savedHeadless
    g_server, FSBaseMission = savedServer, savedBase
end

-- Both packages use the grease-box specialization, but a bottle stays in
-- the chain-oil group after extraction. Hand proxies are not extra stock.
do
    local dir = "/mod/objects/chainService/"
    local savedVehicles, savedPlaces = g_currentMission.vehicleSystem.vehicles, g_currentMission.placeableSystem.placeables
    local box = makeVehicle({xml = dir .. "chainOilBox10.xml", specs = {adsGreaseBox = {slotCount = 10}}, fillLevel = 3500})
    local bottle = makeVehicle({xml = dir .. "chainOil.xml", fillLevel = 500, capacity = 500})
    local oiler = makeVehicle({xml = dir .. "leverOiler.xml", fillLevel = 0, capacity = 300})
    ADS_GreaseBox.getBottleCount = function(v) assert(v == box) return 7 end
    g_currentMission.vehicleSystem.vehicles = {box, bottle, oiler}
    g_currentMission.placeableSystem.placeables = {}
    local stock = ADS_Inventory.collectItems(1, player1)
    assert(#stock.tools == 1 and stock.tools[1].contents.capacity == 300 and stock.tools[1].contents.unit == "ml")
    assert(#stock.consumables == 2)
    for _, row in ipairs(stock.consumables) do
        assert(row.groupKey == "chainOil" and row.quantityUnit == "pcs")
        assert(row.quantityValue == (row.object == box and 7 or 1))
        assert(row.contents.used == (row.object == box and 7 or 500))
    end
    assert(ADS_Inventory.classifyConfigFilename(dir .. "chainOilHand.xml") == nil)
    assert(ADS_Inventory.classifyConfigFilename(dir .. "leverOilerHand.xml") == nil)
    g_currentMission.vehicleSystem.vehicles, g_currentMission.placeableSystem.placeables = savedVehicles, savedPlaces
end

print("ADS_InventoryTest: PASS")
