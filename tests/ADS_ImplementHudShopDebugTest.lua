-- Step 13 tests:
--   1. ADS_Hud SpeedMeterDisplay.draw damage bar & Vehicle.showInfo for supported vs unsupported implements.
--   2. ADS_Main wearable specType, ShopConfigScreen parts button & attributes, WorkshopScreen status bar.
--   3. ADS_ServicePoints.drawDebugPoints for supported implement (inspection, grease, findings, zones) vs unsupported.
--   4. ADS_PointEditor.isUsable & ADS_ServicePointOverrides.handleRequest for supported vs unsupported implement.
--   5. ADS_ConsoleCommands ads_inspectionPoints draw/info discovery for supported vs unsupported implement.
-- Run: python tests/run_tests.py ADS_ImplementHudShopDebugTest.lua

local assertions = 0
local function check(condition, message)
    assertions = assertions + 1
    assert(condition, tostring(message))
end
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, tostring(message) .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function noop() end
unpack = table.unpack or unpack
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
table.deepCopy = function(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = table.deepCopy(v) end
    return copy
end

g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_time = 0
g_screenWidth, g_screenHeight, g_screenAspectRatio = 1920, 1080, 16 / 9
utf8ToUpper = string.upper

Utils = {
    deepCopy = table.deepCopy,
    prependedFunction = function(oldFunc, newFunc)
        if oldFunc == nil then return newFunc end
        return function(...) newFunc(...); return oldFunc(...) end
    end,
    appendedFunction = function(oldFunc, newFunc)
        if oldFunc == nil then return newFunc end
        return function(...) oldFunc(...); return newFunc(...) end
    end,
    overwrittenFunction = function(oldFunc, newFunc)
        return function(self, ...) return newFunc(self, oldFunc, ...) end
    end
}

Class = function(class, parent)
    class.superClass = function() return parent end
    return { __index = class }
end

AdvancedDamageSystem = {
    STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken" },
    STATES = { EXCELLENT = "excellent", GOOD = "good", NORMAL = "normal", BAD = "bad", TERRIBLE = "terrible", UNKNOWN = "unknown" },
    PART_TYPES = { USED = 1, AFTERMARKET = 2, OEM = 3, PREMIUM = 4 },
    WORKSHOP = { DEALER = "dealer", MOBILE = "mobile", OWN = "own", [1] = "dealer", [2] = "mobile", [3] = "own" },
    TRANSMISSION_TYPES = { MANUAL = 1 },
    hasCVTAddon = function() return false end,
    hasCVTTransmission = function() return false end,
    getIsElectricVehicle = function() return false end,
    hasStoreCategory = function() return false end,
    getVehicleCapabilities = function() return {} end,
    getBrandReliability = function(vehicle)
        if vehicle ~= nil and vehicle.brandRel ~= nil then
            return vehicle.brandRel, vehicle.brandMel
        end
        return 0.85, 0.72
    end
}

addModEventListener = noop
local registeredCommands = {}
addConsoleCommand = function(name, _, funcName, target)
    registeredCommands[name] = { funcName = funcName, target = target }
end

local debugGizmos = {}
DebugUtil = {
    drawDebugGizmoAtWorldPos = function(x, y, z, _, _, _, _, _, _, text)
        table.insert(debugGizmos, { x = x, y = y, z = z, text = text })
    end
}
drawDebugLine = noop

Attachable = {}
Motorized = {}
AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_TRAILER = 2, JOINTTYPE_TRAILERLOW = 3,
    JOINTTYPE_TRAILERCAR = 4, JOINTTYPE_SEMITRAILER = 5, JOINTTYPE_SEMITRAILERHOOK = 6, JOINTTYPE_SEMITRAILERCAR = 7
}
WorkAreaType = { AUXILIARY = 1, CULTIVATOR = 2, PLOW = 3, SOWINGMACHINE = 4 }
VehiclePropertyState = { NONE = 0, OWNED = 1, LEASED = 2, MISSION = 3, SHOP_CONFIG = 4 }
FarmManager = { SPECTATOR_FARM_ID = 15 }
WeatherType = { SUN = 1, RAIN = 2, SNOW = 3, HAIL = 4 }
StoreSpecies = { VEHICLE = 1 }
XMLValueType = { BOOL = "bool", FLOAT = "float", INT = "int", STRING = "string" }
local xmlFiles = {}
XMLFile = {
    loadIfExists = function(_, filename)
        if xmlFiles[filename] ~= nil then
            local data = xmlFiles[filename]
            return {
                hasProperty = function(_, prefix)
                    for k in pairs(data) do
                        if k:sub(1, #prefix + 1) == prefix .. "#" then return true end
                    end
                    return false
                end,
                getInt = function(_, k) return data[k] end,
                getString = function(_, k) return data[k] end,
                delete = noop
            }
        end
        return nil
    end,
    create = function(_, filename)
        local data = {}
        return {
            setInt = function(_, k, v) data[k] = v end,
            setString = function(_, k, v) data[k] = v end,
            save = function() xmlFiles[filename] = data; return true end,
            delete = noop
        }
    end
}
function fileExists(filename) return xmlFiles[filename] ~= nil end
function getUserProfileAppPath() return "profile/" end
function createFolder() end
function entityExists(node) return node ~= nil and node ~= 0 end
function getRootNode() return 99 end
function getName() return "node" end
function getParent() return 99 end
function getNumOfChildren() return 0 end
function getChildAt() return 0 end
function localToLocal(_, _, x, y, z) return x, y, z end
function localToWorld(_, x, y, z) return x + 10, y + 1, z + 5 end
function getWorldTranslation(node)
    if node == 101 then return 0, 0, 3 end
    if node == 201 then return 0, 0, 12 end
    return 0, 0, 0
end
MathUtil = {
    vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end
}
function setTextAlignment() end
function setTextVerticalAlignment() end
function setTextBold() end
function setTextColor() end
function getTextWidth() return 0.05 end
function renderText() end
function drawFilledRect() end

HUDDisplay = {}
HUD = { COLOR = { ACTIVE = { 0.5, 0.7, 0, 1 } } }
RenderText = { ALIGN_LEFT = 0, ALIGN_CENTER = 1, ALIGN_RIGHT = 2, VERTICAL_ALIGN_BOTTOM = 0, VERTICAL_ALIGN_TOP = 1, VERTICAL_ALIGN_MIDDLE = 2 }
GuiUtils = { getUVs = function(v) return v end }
local function makeOverlay(name)
    return {
        name = name, width = 0, height = 0, visible = true,
        setUVs = noop, setColor = noop, setVisible = noop,
        setPosition = noop, getPosition = function() return 0, 0 end,
        setDimension = noop, setScale = noop, delete = noop, render = noop
    }
end
Overlay = { new = function(name) return makeOverlay(name) end, render = noop }
g_overlayManager = { addTextureConfigFile = noop, createOverlay = function(_, name) return makeOverlay(name) end }
g_gameSettings = { getValue = function() return 1 end }
GameSettings = { SETTING = { USE_FAHRENHEIT = 1, UI_SCALE = 2 } }
InputHelpDisplay = { drawInputHelpElement = function(fn) return fn end }
Vehicle = { showInfo = noop }
ScreenElement = {}

local observedDamageAmount = nil
local speedMeterDrawCalls = 0
SpeedMeterDisplay = {
    draw = function(self)
        speedMeterDrawCalls = speedMeterDrawCalls + 1
        local target = self.capturedImplement
        if target ~= nil then
            observedDamageAmount = target:getDamageAmount()
        end
    end
}

local wearableSpec = {
    name = "wearable",
    getValueFunc = function(_, v)
        return "VANILLA_WEARABLE:" .. tostring(v.vanillaId or "x")
    end
}
g_storeManager = { addSpecType = noop, specTypes = { wearableSpec } }
g_specializationManager = { addSpecialization = noop, getSpecializationObjectByName = function() return nil end }
g_vehicleTypeManager = { types = {} }
TypeManager = { finalizeTypes = noop }
FSBaseMission = { onStartMission = noop, saveSavegame = noop, sendInitialClientState = noop }
Mission00 = { loadMission00Finished = noop }
WorkshopScreen = { setVehicle = noop, setStatusBarValue = noop }
InGameMenuStatisticsFrame = { populateCellForItemInSection = noop }
ShopConfigScreen = { updateCamera = noop, processAttributeData = noop, updateButtons = noop }
MessageDialog = { new = function(_, mt) return setmetatable({}, mt) end, onOpen = noop, onClose = noop, update = noop }
GuiOverlay = { STATE_FOCUSED = 1, STATE_HIGHLIGHTED = 2, STATE_SELECTED = 3 }
g_messageCenter = { publish = noop, subscribe = noop }
g_farmManager = { getFarmById = function() return { farmId = 1, money = 100000 } end }
g_i18n = {
    languageShort = "en",
    hasText = function() return true end,
    getText = function(_, key) return tostring(key) end,
    formatMoney = function(_, v) return tostring(v) end,
    formatNumber = function(_, v, d) return string.format("%." .. tostring(d or 0) .. "f", tonumber(v) or 0) end
}
g_gui = { currentGuiName = nil, guis = {}, getIsGuiVisible = function() return false end, loadProfiles = noop }
g_currentMission = {
    time = 1000,
    environment = { currentYear = 1, currentPeriod = 1, currentDay = 1, daysPerPeriod = 3, dayTime = 0 },
    missionDynamicInfo = { isMultiplayer = false },
    isMasterUser = true,
    hud = {
        displayComponents = {},
        setControlledVehicle = noop,
        drawControlledEntityHUD = noop
    },
    getIsServer = function() return true end,
    getIsClient = function() return true end,
    getFarmId = function() return 1 end,
    vehicleSystem = { vehicles = {} }
}
g_localPlayer = {
    getCurrentVehicle = function() return nil end,
    getPosition = function() return 0, 0, 0 end
}

ADS_Canisters = {
    validateRequiredFillTypes = noop, preloadAssets = noop,
    installShopHooks = noop, updateFillTypeWarning = noop, updatePendingParkStates = noop,
    updateGroundRescueServer = noop, resetFillTypeAvailability = noop, releaseAssets = noop, resetPendingParkStates = noop
}
adsHandTools = { installToolBoxColorHooks = noop }
ADS_ObjectStorage = { installHooks = noop }
ADS_Cables = { update = noop, deleteAll = noop }
ADS_VehicleToolBox = { update = noop, reset = noop }
ADS_Compat = { tryInstallAll = noop }
ADS_WorkshopDialog = { INSTANCE = nil, register = noop }
ADS_MaintenanceLogDialog = { register = noop }
ADS_SellItemDialog = { register = noop }
ADS_WorkOrderConfirmationDialog = { register = noop }
ADS_ServiceIntervalDialog = { register = noop }
ADS_StationRefillDialog = { register = noop }
ADS_EvacuationDialog = { register = noop }
ADS_RadiatorFanSettingsDialog = { register = noop }
ADS_InspectionSetupDialog = { register = noop }
ADS_WorkshopTypeDialog = { register = noop }
ADS_WelcomeDialog = { register = noop }
ADS_ThrottleControl = { installCameraHooks = noop, installInputHelpHooks = noop }
ADS_AIWorker = { installMissionHooks = noop }
ADS_WorkshopChangeStatusEvent = { send = noop }
ADS_UsedFluids = { reset = noop }
ADS_ServicePointHud = { delete = noop, getPointIconPath = function() return "icon.dds" end, getZoneIconPath = function() return "zone.dds" end, getFindingIconPath = function() return "find.dds" end }
ADS_FieldDrain = { reset = noop, isActive = function() return false end }
ADS_FieldFilters = { reset = noop, isActive = function() return false end, FIELD_FILTER_KEYS = {} }
ADS_SettingsPage = { reset = noop }
ADS_DebugPanel = { initialize = noop, onMouseEvent = noop }
ADS_PlayerInput = { onKeyEvent = noop }
ADS_Workshop = { formatHoldStatus = function(h) return "HOLD:" .. tostring(h) end }
ADS_PlayerWorkshop = { getRemainingWorkText = function() return nil end }
ADS_ConsumableTooltip = {}
ADS_InspectionDialog = { register = noop }
ADS_VehiclePerformance = { COLORS = { DEFAULT = {0.1,0.1,0.1,1}, WARNING = {1,0.7,0,1}, CRITICAL = {1,0,0,1}, COOL = {0,0,1,1} } }
ADS_Components = {
    getComponentDefinition = function(id) return { id = id, name = "name_" .. tostring(id) } end
}
ADS_Consumables = {
    getConsumableNameKey = function(_, _, key) return key end,
    getFieldFilterNameKey = function(key) return key end,
    FIELD_FILTER_KEYS = {}
}
ADS_Maintenance = {
    getVehicleSpec = function(v)
        if v == nil then return nil end
        return v.spec_AdvancedDamageSystem or v.spec_AdvancedDamageSystemImplement
    end,
    getInspectionZones = function(v)
        if v ~= nil and v.spec_AdvancedDamageSystemImplement ~= nil then
            return { { id = "implementChassis", definition = { anchors = {} }, components = { "implementFrame" } } }
        end
        return {}
    end
}

source = function(path)
    if path == "scripts/ADS_Config.lua"
        or path == "scripts/ADS_Utils.lua"
        or path == "scripts/core/ADS_ImplementState.lua" then
        return dofile(path)
    end
end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ImplementState.lua")
ADS_VehicleProfile = {
    getCatalogValue = function() return nil end,
    getCatalogKey = function(v) return v and v.model end,
    getFluidCapacityFamily = function() return "other" end,
    getTransmissionType = function() return 2 end
}
ADS_Hydraulic = { getReadings = function() return nil end, getDemandReading = function() return nil end }

dofile("scripts/core/ADS_ServicePointOverrides.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("gui/dialogs/pointEditor/ADS_PointEditor.lua")
dofile("gui/hud/ADS_Hud.lua")
dofile("scripts/ADS_Main.lua")
dofile("scripts/ADS_ConsoleCommands.lua")

-- Run onStartMission hook to register g_storeManager wearable override
ADS_Config.loadTutorialSettings = noop
ADS_Main.loadGuiProfiles = noop
ADS_Hud.new = function()
    return { setScale = noop, setVehicle = noop, setVisible = noop, draw = noop }
end
ADS_Main:onStartMission()

do
    local daily = {i3dMappings = {dailyServiceStation = {}}, size = {height = 3.2, lengthOffset = -2.259}}
    local screen = {previewVehicles = {daily}, focusY = 0.638, workshopWorldPosition = {0, 0, 7}}
    ADS_Main.onShopPreviewLoaded(screen)
    ADS_Main.onShopPreviewLoaded(screen)
    assert(screen.focusY == 1.6 and screen.workshopWorldPosition[3] == 7)
    local toWorld, getPos, setPos, direction = localToWorld, getWorldTranslation, setWorldTranslation, localDirectionToWorld
    local oldAspect = g_screenAspectRatio
    daily.rootNode, screen.rotateNode = 123, 456
    local moves, x, z = 0, 0, 0
    function getWorldTranslation(node) assert(node == 456) return x, 1.6, z end
    function localToWorld(node, a, b, c) assert(node == 123) return 4 + c, b, 7 - a end
    function setWorldTranslation(node, a, b, c)
        assert(node == 456 and b == 1.6, "only the orbit node may move")
        x, z, moves = a, c, moves + 1
    end
    ADS_Main.onShopPreviewLoaded(screen)
    assert(moves == 0)
    ShopConfigScreen.updateCamera(screen)
    assert(x == 4 - 2.259 and z == 7)
    screen.cameraDistance, screen.cameraMinDistance, screen.previewVehicleSize = 10, 5, 6
    g_screenAspectRatio, ShopConfigScreen.CAMERA_MIN_DISTANCE_TO_X_OFFSET_FACTOR = 2, 0.015
    function localDirectionToWorld(node, shift) assert(node == 456) return 0, 0, -shift end
    for i = 1, 3 do
        ADS_Main.onShopPreviewLoaded(screen)
        ShopConfigScreen.updateCamera(screen)
        assert(x == 4 - 2.259 and math.abs(z - 6.64) < 0.00001)
    end
    assert(screen.workshopWorldPosition[1] == 0 and screen.workshopWorldPosition[3] == 7)
    for _, previews in ipairs({{}, {daily, {}}, {{i3dMappings = {}, size = daily.size}}}) do
        screen.previewVehicles, screen.focusY = previews, 0.8
        ADS_Main.onShopPreviewLoaded(screen)
        ShopConfigScreen.updateCamera(screen)
        assert(screen.focusY == 0.8 and moves == 4)
    end
    localToWorld, getWorldTranslation, setWorldTranslation, localDirectionToWorld = toWorld, getPos, setPos, direction
    g_screenAspectRatio, ShopConfigScreen.CAMERA_MIN_DISTANCE_TO_X_OFFSET_FACTOR = oldAspect, nil
end

local supportedImpl = {
    isDeleted = false,
    rootNode = 101,
    model = "basegame:data/vehicles/plow_test.xml",
    configurations = {},
    configFileName = "plow_test.xml",
    spec_plow = {},
    spec_AdvancedDamageSystemImplement = {
        currentState = AdvancedDamageSystem.STATUS.REPAIR,
        implementCapabilities = { tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.PLOW },
        workOrder = nil
    },
    size = { width = 2, height = 1.5, length = 3 },
    brandRel = 0.91,
    brandMel = 0.78,
    vanillaId = "plow_vanilla",
    getIsSelected = function() return true end,
    getDamageShowOnHud = function() return true end,
    getDamageAmount = function() return 0.99 end,
    getLastInspectedCondition = function() return 0.55, false end, -- non-complete -> customDamageAmount 0.5
    getLastMaintenanceDate = function() return 5 end,
    getServiceFinishTime = function() return 90 end,
    getIsADSExcluded = function() return false end,
    getIsADSImplementExcluded = function() return false end,
    getFullName = function() return "Test Plow 3000" end
}

local unsupportedTrailer = {
    isDeleted = false,
    rootNode = 201,
    model = "basegame:data/vehicles/trailer_test.xml",
    configurations = {},
    configFileName = "trailer_test.xml",
    spec_trailer = {},
    spec_AdvancedDamageSystemImplement = {
        currentState = AdvancedDamageSystem.STATUS.READY,
        implementCapabilities = { tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.NONE }
    },
    size = { width = 2.5, height = 2, length = 5 },
    vanillaId = "trailer_vanilla",
    getIsSelected = function() return true end,
    getDamageShowOnHud = function() return true end,
    getDamageAmount = function() return 0.37 end,
    getLastInspectedCondition = function() return 0.1, true end,
    getLastMaintenanceDate = function() return 99 end,
    getIsADSExcluded = function() return false end,
    getIsADSImplementExcluded = function() return true end,
    getFullName = function() return "Test Trailer 100" end
}

local motorizedTractor = {
    isDeleted = false,
    rootNode = 301,
    spec_AdvancedDamageSystem = {
        currentState = AdvancedDamageSystem.STATUS.READY,
        adsVehicleCapabilities = {}
    },
    getIsADSExcluded = function() return false end,
    getLastInspectedCondition = function() return 0.90, true end,
    getServiceFinishTime = function() return 60 end
}

-- ==========================================================
--   1. ADS_Hud SpeedMeterDisplay.draw & Vehicle.showInfo
-- ==========================================================

-- Excluded tractor pulls supported implement -> falls through to custom damage bar reading selectedTool
local excludedTractor = {
    spec_AdvancedDamageSystem = {},
    getIsADSExcluded = function() return true end,
    getLastInspectedCondition = function() return 0.95, true end,
    rootVehicle = { childVehicles = { supportedImpl } }
}
excludedTractor.rootVehicle = { childVehicles = { supportedImpl } }
local savedMainHud = ADS_Main.hud
ADS_Main.hud = nil

local speedMeterMock = {
    isVehicleDrawSafe = true,
    vehicle = excludedTractor,
    capturedImplement = supportedImpl
}
observedDamageAmount = nil
SpeedMeterDisplay.draw(speedMeterMock)
equal(observedDamageAmount, 0.5, "SpeedMeterDisplay uses selected supported implement ADS condition (not tractor's)")

-- Excluded tractor pulls unsupported trailer -> keeps vanilla getDamageAmount()
excludedTractor.rootVehicle.childVehicles = { unsupportedTrailer }
speedMeterMock.capturedImplement = unsupportedTrailer
observedDamageAmount = nil
SpeedMeterDisplay.draw(speedMeterMock)
equal(observedDamageAmount, 0.37, "SpeedMeterDisplay uses vanilla getDamageAmount for unsupported trailer")
ADS_Main.hud = savedMainHud

-- Vehicle.showInfo
local function captureInfoBox(v)
    local lines = {}
    local box = {
        addLine = function(_, key, val)
            table.insert(lines, { key = key, val = val })
        end
    }
    ADS_Hud.showInfoVehicle(v, box)
    return lines
end

local implLines = captureInfoBox(supportedImpl)
equal(#implLines, 2, "showInfo on supported implement adds condition and active order status (no service interval)")
equal(implLines[1].key, "ads_ws_label_condition", "first line on implement is condition")
check(implLines[2].key ~= "ads_ws_label_service_interval", "implement omits service interval line")

local trailerLines = captureInfoBox(unsupportedTrailer)
equal(#trailerLines, 0, "showInfo on unsupported trailer adds no ADS lines")

ADS_Utils.formatServiceInterval = function() return "12 h" end
local tractorLines = captureInfoBox(motorizedTractor)
equal(#tractorLines, 2, "showInfo on READY motorized tractor adds condition + service interval")
equal(tractorLines[2].key, "ads_ws_label_service_interval", "motorized tractor still keeps service interval line")

-- ==========================================================
--   2. ADS_Main: wearable spec, ShopConfigScreen, WorkshopScreen
-- ==========================================================

-- g_storeManager wearable specType
local implWearText = wearableSpec.getValueFunc(wearableSpec, supportedImpl)
equal(implWearText, ADS_Utils.formatTimeAgo(5), "wearable spec formats lastMaintenanceDate for supported implement")
local trailerWearText = wearableSpec.getValueFunc(wearableSpec, unsupportedTrailer)
equal(trailerWearText, "VANILLA_WEARABLE:trailer_vanilla", "wearable spec falls back to vanilla for unsupported trailer")

-- ShopConfigScreen parts button & brand attributes
local function makeAttrItem(addedList)
    local icons, texts = {}, {}
    return {
        clone = function()
            local item = {
                descendants = {
                    icon = { applyProfile = function(_, p) table.insert(icons, p) end },
                    text = { setText = function(_, t) table.insert(texts, t) end }
                },
                getDescendantByName = function(self, name) return self.descendants[name] end
            }
            table.insert(addedList, item)
            return item
        end
    }, icons, texts
end

local partsVisible, partsDisabled = nil, nil
local shopScreen = {
    storeItem = { xmlFilename = "plow_test.xml" },
    buttonsPanel = { invalidateLayout = noop },
    attributesLayout = { invalidateLayout = noop },
    buyButton = {
        parent = {},
        clone = function()
            return {
                applyProfile = noop,
                setText = noop,
                setVisible = function(_, v) partsVisible = v end,
                setDisabled = function(_, d) partsDisabled = d end
            }
        end
    }
}
local addedAttrs, attrIcons, attrTexts = {}, {}, {}
shopScreen.attributeItem = {
    clone = function()
        local entry = { icons = {}, texts = {} }
        table.insert(addedAttrs, entry)
        return {
            getDescendantByName = function(_, name)
                if name == "icon" then
                    return { applyProfile = function(_, p) entry.profile = p; table.insert(attrIcons, p) end }
                end
                return { setText = function(_, t) entry.text = t; table.insert(attrTexts, t) end }
            end
        }
    end
}

ADS_Main.processAttributeData(shopScreen, shopScreen.storeItem, supportedImpl, nil)
equal(partsVisible, true, "ShopConfigScreen shows Parts button for supported implement")
equal(partsDisabled, false, "ShopConfigScreen enables Parts button for supported implement")
equal(#addedAttrs, 2, "ShopConfigScreen adds reliability and maintainability attributes for supported implement")
equal(attrIcons[1], "shopConfigAttributeIconReliability", "first added attribute icon is reliability")
equal(attrIcons[2], "shopConfigAttributeIconMaintainability", "second added attribute icon is maintainability")

-- Unsupported trailer in ShopConfigScreen
addedAttrs, attrIcons, attrTexts = {}, {}, {}
shopScreen.storeItem = { xmlFilename = "trailer_test.xml" }
ADS_Main.processAttributeData(shopScreen, shopScreen.storeItem, unsupportedTrailer, nil)
ShopConfigScreen.updateButtons(shopScreen)
equal(partsVisible, false, "ShopConfigScreen hides Parts button for unsupported trailer")
equal(partsDisabled, true, "ShopConfigScreen disables Parts button for unsupported trailer")
equal(#addedAttrs, 0, "ShopConfigScreen adds no ADS brand attributes for unsupported trailer")

-- WorkshopScreen.setStatusBarValue
local barReceivedValue = nil
local function fakeSuperStatusBar(_, _, val)
    barReceivedValue = val
end
local wsScreen = { vehicles = { supportedImpl, unsupportedTrailer } }
ADS_Main.setStatusBarValue(wsScreen, fakeSuperStatusBar, {}, 1 - 0.99)
equal(barReceivedValue, 0.5, "WorkshopScreen.setStatusBarValue uses ADS condition bucket (0.5) for supported implement")

ADS_Main.setStatusBarValue(wsScreen, fakeSuperStatusBar, {}, 1 - 0.37)
equal(barReceivedValue, 1 - 0.37, "WorkshopScreen.setStatusBarValue keeps vanilla value for unsupported trailer")

-- ==========================================================
--   3. ADS_ServicePoints.drawDebugPoints
-- ==========================================================

ADS_ServicePoints.getVisualFindings = function(v)
    if v == supportedImpl then
        return { { componentId = "implementFrame" } }
    end
    return {}
end
ADS_ServicePoints.getFindingOffset = function(_, id)
    return { 0.1, 0.2, 0.3, id = id }
end
ADS_ServicePoints.getInspectionZoneOffset = function(_, zoneId)
    return { -0.5, 0.5, 0.5, zoneId = zoneId }
end
ADS_ServicePoints.getLubricationPointOffset = function(v, key)
    if v == supportedImpl then
        return { 0.2, 0.3, 0.4, key = key }
    end
    return nil
end

debugGizmos = {}
ADS_ServicePoints.setDebugDraw(supportedImpl, true)
ADS_ServicePoints.drawDebugPoints()
local sawInspection, sawGrease, sawFinding, sawZone = false, false, false, false
for _, g in ipairs(debugGizmos) do
    if g.text == "inspection" then sawInspection = true end
    if g.text == "implementJointLubrication" or g.text == "implementBearingLubrication" then sawGrease = true end
    if g.text == "finding implementFrame" then sawFinding = true end
    if g.text == "zone implementChassis (1)" then sawZone = true end
end
check(sawInspection, "drawDebugPoints draws inspection marker for supported implement")
check(sawGrease, "drawDebugPoints draws grease markers for supported implement")
check(sawFinding, "drawDebugPoints draws visual finding markers for supported implement")
check(sawZone, "drawDebugPoints draws inspection zone markers for supported implement")

debugGizmos = {}
ADS_ServicePoints.setDebugDraw(unsupportedTrailer, true)
ADS_ServicePoints.drawDebugPoints()
equal(#debugGizmos, 0, "drawDebugPoints draws nothing for unsupported trailer")
ADS_ServicePoints.setDebugDraw(nil, false)

-- ==========================================================
--   4. ADS_PointEditor.isUsable & ADS_ServicePointOverrides
-- ==========================================================

equal(ADS_PointEditor.isUsable(supportedImpl), true, "ADS_PointEditor.isUsable allows supported implement")
equal(ADS_PointEditor.isUsable(unsupportedTrailer), false, "ADS_PointEditor.isUsable rejects unsupported trailer")

local overrideKey, overrideRevision = ADS_ServicePointOverrides.getEditVersion(supportedImpl)
check(overrideKey ~= nil, "ADS_ServicePointOverrides resolves profile key for supported implement")
local zoneId = ADS_ServicePointOverrides.pointId("zone", "implementChassis", "marker")
local saveRes = ADS_ServicePointOverrides.handleRequest(
    supportedImpl,
    overrideKey,
    overrideRevision,
    { [zoneId] = { 0.1, 0.2, 0.3, anchor = "root" } },
    true
)
equal(saveRes, ADS_ServicePointOverrides.RESULT.OK, "ADS_ServicePointOverrides saves zone override on supported implement")
local rejectRes = ADS_ServicePointOverrides.handleRequest(
    unsupportedTrailer,
    "basegame:data/vehicles/trailer_test.xml|",
    0,
    { [zoneId] = { 0.1, 0.2, 0.3, anchor = "root" } },
    true
)
equal(rejectRes, ADS_ServicePointOverrides.RESULT.UNAVAILABLE, "ADS_ServicePointOverrides rejects unsupported trailer")

-- ==========================================================
--   5. ADS_ConsoleCommands ads_inspectionPoints FOR IMPLEMENTS
-- ==========================================================

g_currentMission.vehicleSystem.vehicles = { unsupportedTrailer, supportedImpl }
local setDebugCalls = {}
local realSetDebugDraw = ADS_ServicePoints.setDebugDraw
ADS_ServicePoints.setDebugDraw = function(v, enabled)
    table.insert(setDebugCalls, { vehicle = v, enabled = enabled })
    return realSetDebugDraw(v, enabled)
end

local cmdInfo = registeredCommands["ads_inspectionPoints"]
check(cmdInfo ~= nil, "ads_inspectionPoints console command registered")
cmdInfo.target[cmdInfo.funcName](cmdInfo.target, "draw", "on")
equal(#setDebugCalls, 1, "ads_inspectionPoints selects one nearby target")
equal(setDebugCalls[1].vehicle, supportedImpl, "ads_inspectionPoints selects supported implement and skips unsupported trailer")
equal(setDebugCalls[1].enabled, true, "ads_inspectionPoints enables debug draw on supported implement")

-- Test info output path does not error on supported implement
cmdInfo.target[cmdInfo.funcName](cmdInfo.target, "info")

print(string.format("ADS_ImplementHudShopDebugTest: %d assertions passed", assertions))
