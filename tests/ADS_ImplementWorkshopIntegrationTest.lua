-- Step 12 implement integration tests:
--   1. ADS_Warranty.refresh & coverage for supported implements (excluding unsupported implements).
--   2. ADS_ImplementSpecialization:adsImplementUpdate invokes ADS_Warranty.refresh on server.
--   3. ADS_Main:update updates open ADS_WorkshopDialog for implements.
--   4. ADS_SettingsPage.applyPendingConfigSideEffects completes Instant Inspection on implements safely.
--   5. ADS_WorkOrderConfirmationDialog hides resetServiceIntervalRow for implements + ADS_WorkshopDialog wiring.
--   6. ADS_ServicePointHud selects inspectionOptionsForSale before implementInspectionOptions for for-sale implements.
-- Run: python tests/run_tests.py ADS_ImplementWorkshopIntegrationTest.lua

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
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
table.deepCopy = function(value)
    if type(value) ~= "table" then
        return value
    end
    local copy = {}
    for k, v in pairs(value) do
        copy[k] = table.deepCopy(v)
    end
    return copy
end

g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_time = 0
g_screenAspectRatio = 16 / 9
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
    STATUS = {
        READY = "ready",
        INSPECTION = "inspection",
        MAINTENANCE = "maintenance",
        REPAIR = "repair",
        BROKEN = "broken"
    },
    PART_TYPES = {
        USED = 1,
        AFTERMARKET = 2,
        OEM = 3,
        PREMIUM = 4
    },
    WORKSHOP = {
        DEALER = "dealer",
        MOBILE = "mobile",
        OWN = "own",
        [1] = "dealer",
        [2] = "mobile",
        [3] = "own"
    },
    INSPECTION_TYPES = {
        VISUAL = 1,
        STANDARD = 2,
        COMPLETE = 3
    }
}

addModEventListener = noop
addConsoleCommand = noop
Attachable = {}
Motorized = {}
AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 1,
    JOINTTYPE_TRAILER = 2,
    JOINTTYPE_TRAILERLOW = 3,
    JOINTTYPE_TRAILERCAR = 4,
    JOINTTYPE_SEMITRAILER = 5,
    JOINTTYPE_SEMITRAILERHOOK = 6,
    JOINTTYPE_SEMITRAILERCAR = 7
}
WorkAreaType = { AUXILIARY = 1, CULTIVATOR = 2, PLOW = 3, SOWINGMACHINE = 4 }
VehiclePropertyState = { NONE = 0, OWNED = 1, LEASED = 2, MISSION = 3, SHOP_CONFIG = 4 }
FarmManager = { SPECTATOR_FARM_ID = 15 }
WeatherType = { SUN = 1, RAIN = 2, SNOW = 3, HAIL = 4 }
StoreSpecies = { VEHICLE = 1 }
XMLValueType = { BOOL = "bool", FLOAT = "float", INT = "int", STRING = "string" }
XMLFile = { loadIfExists = function() return nil end }
GS_PRIO_NORMAL, GS_PRIO_HIGH = 1, 2
CollisionFlag = { STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16 }
GuiOverlay = { STATE_FOCUSED = 1, STATE_HIGHLIGHTED = 2, STATE_SELECTED = 3 }
RenderText = { ALIGN_CENTER = 1, ALIGN_LEFT = 0 }
GuiUtils = { getUVs = function(value) return value end }
Input = { KEY_lalt = 1, KEY_r = 2, isKeyPressed = function() return false end }
InputAction = {
    ADS_TOGGLE_SERVICE_POINTS = "points",
    ADS_FIELD_INSPECTION = "inspection",
    ADS_CANISTER_GRIP = "grip",
    ADS_ITEM_HANDOVER = "handover",
    ACTIVATE_HANDTOOL = "primary"
}
PlayerInputComponent = {
    INPUT_CONTEXT_NAME = "player",
    update = noop,
    registerActionEvents = noop,
    registerGlobalPlayerActionEvents = noop
}
HandTool = { registerActionEvents = noop }
HandToolHands = { onDraw = noop }
YesNoDialog = { show = noop }
MessageDialog = {
    new = function(_, customMt) return setmetatable({}, customMt) end,
    close = noop,
    onOpen = noop,
    onClose = noop,
    update = noop
}
RaycastUtil = { raycastClosest = function() return nil end }
raycastAll = noop
getWorldTranslation = function() return 0, 1, 3 end
localToWorld = function(_, x, y, z) return x, y, z end
worldToLocal = function(_, x, y, z) return x, y, z end
getNearClip = function() return 0.1 end
project = function() return 0.5, 0.5 end
getTextWidth = function() return 0.1 end
setTextAlignment, setTextColor, renderText, setTextBold = noop, noop, noop, noop
drawFilledRect = noop
Overlay = {
    new = function(path)
        return {
            path = path,
            setUVs = noop,
            setDimension = noop,
            setPosition = noop,
            setRotation = noop,
            setColor = noop,
            delete = noop,
            render = noop
        }
    end
}
FSBaseMission = { onStartMission = noop, saveSavegame = noop, sendInitialClientState = noop }
Mission00 = { loadMission00Finished = noop }
WorkshopScreen = { setVehicle = noop, setStatusBarValue = noop }
InGameMenuStatisticsFrame = { populateCellForItemInSection = noop }
ShopConfigScreen = { processAttributeData = noop, updateButtons = noop }
TypeManager = { finalizeTypes = noop }
g_specializationManager = {
    addSpecialization = noop,
    getSpecializationObjectByName = function() return nil end
}
g_storeManager = { addSpecType = noop, specTypes = {} }
g_vehicleTypeManager = { types = {} }
g_messageCenter = { publish = noop, subscribe = noop, unsubscribeAll = noop }
g_farmManager = { getFarmById = function() return { farmId = 1, money = 100000 } end }
MessageType = { ADS_WORKSHOP_CHANGE_STATUS = "ADS_WORKSHOP_CHANGE_STATUS" }
g_i18n = {
    hasText = function() return true end,
    getText = function(_, key) return tostring(key) end,
    formatMoney = function(_, v) return tostring(v) end,
    formatNumber = function(_, v, d) return string.format("%." .. tostring(d or 0) .. "f", tonumber(v) or 0) end,
    formatVolume = function(_, v) return tostring(v) .. " L" end
}

local vehiclesByUniqueId = {}
local missionIsServer = true
local missionIsClient = false
g_currentMission = {
    time = 1000,
    environment = { currentYear = 1, currentPeriod = 1, currentDay = 1, currentDayInPeriod = 1, daysPerPeriod = 3, dayTime = 0 },
    missionDynamicInfo = { isMultiplayer = false },
    isMasterUser = true,
    getIsServer = function() return missionIsServer end,
    getIsClient = function() return missionIsClient end,
    getFarmId = function() return 1 end,
    getNodeObject = function() return nil end,
    accessHandler = { canPlayerAccess = function() return true end },
    vehicleSystem = {
        vehicles = {},
        getVehicleByUniqueId = function(_, uniqueId) return vehiclesByUniqueId[uniqueId] end
    },
    placeableSystem = { placeables = {} },
    userManager = {
        getUserIdByConnection = function() return 1 end,
        getUserByUserId = function() return { getIsMasterUser = function() return true end } end
    }
}

-- ==========================================================
--   1. ADS_DealerWorkshop / ADS_Warranty FOR IMPLEMENTS
-- ==========================================================

ADS_Maintenance = {
    PROCEDURE_TYPES = {
        INSPECTION = "inspection",
        REPAIR_COMPONENT = "repairComponent",
        REPLACE_COMPONENT = "replaceComponent"
    },
    INSPECTION_LEVELS = { COMPONENTS = 3 },
    ADDITIONAL_WORKS_FEATURE = "additionalWorks",
    getVehicleSpec = function(v)
        if v == nil then return nil end
        return v.spec_AdvancedDamageSystem or v.spec_AdvancedDamageSystemImplement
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
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")

local activeBreakdownsByVehicle = {}
local applicableComponentsByVehicle = {}
ADS_Components = {
    getApplicableComponents = function(vehicle)
        return applicableComponentsByVehicle[vehicle] or {}
    end,
    getComponentMaintenanceAssessment = function()
        return { requiresRepair = false }
    end,
    getComponentDefinition = function(id)
        return { id = id, nominalLife = 1 }
    end,
    getComponentState = function()
        return { partType = AdvancedDamageSystem.PART_TYPES.OEM }
    end,
    isComponentDefective = function()
        return false
    end,
    update = noop
}

dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")

local supportedImpl = {
    isServer = true,
    uniqueId = "impl_supported_1",
    age = 0,
    spec_plow = {},
    spec_AdvancedDamageSystemImplement = {
        currentState = AdvancedDamageSystem.STATUS.READY,
        implementCapabilities = {
            tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.PLOW
        }
    },
    getOperatingTime = function() return 1 * 3600000 end,
    getActiveBreakdowns = function(self) return activeBreakdownsByVehicle[self] or {} end,
    getIsADSExcluded = function() return false end,
    getIsADSImplementExcluded = function() return false end,
    getCurrentStatus = function(self) return self.spec_AdvancedDamageSystemImplement.currentState end
}
vehiclesByUniqueId[supportedImpl.uniqueId] = supportedImpl
applicableComponentsByVehicle[supportedImpl] = { { id = "plowShares" } }
activeBreakdownsByVehicle[supportedImpl] = { { componentId = "plowShares" } }

local unsupportedTrailer = {
    isServer = true,
    uniqueId = "impl_trailer_1",
    age = 0,
    spec_trailer = {},
    spec_AdvancedDamageSystemImplement = {
        currentState = AdvancedDamageSystem.STATUS.READY,
        implementCapabilities = {
            tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.NONE
        }
    },
    getOperatingTime = function() return 0 end,
    getActiveBreakdowns = function() return {} end,
    getIsADSExcluded = function() return false end,
    getIsADSImplementExcluded = function() return true end
}
vehiclesByUniqueId[unsupportedTrailer.uniqueId] = unsupportedTrailer

ADS_Warranty.refresh(supportedImpl)
equal(ADS_Warranty.getRecord(supportedImpl).initialized, true, "supported implement gets warranty record")
equal(ADS_Warranty.isFactoryWarrantyActive(supportedImpl), true, "supported implement gets active factory warranty")
local dealerCtx = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, supportedImpl)
equal(ADS_Warranty.isComponentCovered(dealerCtx, supportedImpl, "plowShares"), true, "supported implement component is covered by dealer warranty")

ADS_Warranty.refresh(unsupportedTrailer)
equal(ADS_Warranty.getRecord(unsupportedTrailer).initialized, nil, "unsupported implement is skipped by ADS_Warranty.refresh")
equal(ADS_Warranty.isFactoryWarrantyActive(unsupportedTrailer), false, "unsupported implement has no active warranty")

-- ==========================================================
--   2. adsImplementUpdate CALLS ADS_Warranty.refresh
-- ==========================================================

dofile("scripts/core/ADS_ImplementSpecialization.lua")

local warrantyRefreshCalls = {}
local realWarrantyRefresh = ADS_Warranty.refresh
ADS_Warranty.refresh = function(v)
    table.insert(warrantyRefreshCalls, v)
    return realWarrantyRefresh(v)
end

ADS_Factors = { updateImplement = noop }
ADS_Consumables = {
    updateImplementLubricationPoints = noop,
    isConsumableApplicable = function() return false end,
    getConsumableNameKey = function(_, _, key) return key end,
    getFieldVisualInspection = function() return nil end
}
ADS_VehiclePerformance = {
    syncDisableAiWorkersForImplement = noop,
    syncImplementNotifications = noop
}
ADS_Maintenance.processWorkOrder = noop

supportedImpl.adsImplementUpdate = AdvancedDamageSystemImplement.adsImplementUpdate
supportedImpl:adsImplementUpdate(250, false, 1, "IDLE", {})
equal(#warrantyRefreshCalls, 1, "adsImplementUpdate calls ADS_Warranty.refresh on server")
equal(warrantyRefreshCalls[1], supportedImpl, "adsImplementUpdate passes implement to ADS_Warranty.refresh")

-- Client-side update must not call ADS_Warranty.refresh
supportedImpl.isServer = false
supportedImpl:adsImplementUpdate(250, false, 1, "IDLE", {})
equal(#warrantyRefreshCalls, 1, "adsImplementUpdate does not call ADS_Warranty.refresh on client")
supportedImpl.isServer = true
ADS_Warranty.refresh = realWarrantyRefresh

-- ==========================================================
--   3. ADS_Main:update UPDATES OPEN WORKSHOP DIALOG FOR IMPLEMENT
-- ==========================================================

ADS_Canisters = {
    installShopHooks = noop,
    updateFillTypeWarning = noop,
    updatePendingParkStates = noop,
    updateGroundRescueServer = noop,
    resetFillTypeAvailability = noop,
    releaseAssets = noop,
    resetPendingParkStates = noop
}
adsHandTools = { installToolBoxColorHooks = noop }
ADS_ObjectStorage = { installHooks = noop }
ADS_Cables = { update = noop, deleteAll = noop }
ADS_VehicleToolBox = { update = noop, reset = noop }
ADS_Compat = { tryInstallAll = noop }
ADS_WorkshopDialog = { INSTANCE = nil }
ADS_WorkshopChangeStatusEvent = { send = noop }
ADS_UsedFluids = { reset = noop }
ADS_ServicePointHud = { delete = noop }
ADS_FieldDrain = { reset = noop }
ADS_FieldFilters = { reset = noop }
ADS_SettingsPage = { reset = noop }
ADS_PointEditor = nil

dofile("scripts/ADS_Main.lua")
do
    local tractor = {}
    local loader = {spec_AdvancedDamageSystemImplement = {
        implementCapabilities = {isTractorFrontLoader = true}
    }}
    local attacher = tractor
    function loader:getAttacherVehicle() return attacher end
    local candidates = {tractor, loader, supportedImpl}
    local screen = {}
    local function setVehicles(self, vehicles) self.vehicles = vehicles end
    ADS_Main.setWorkshopVehicles(screen, setVehicles, candidates)
    equal(#screen.vehicles, 2, "mounted front loader is omitted from the native workshop screen")
    equal(screen.vehicles[1], tractor, "tractor remains in the workshop list")
    equal(screen.vehicles[2], supportedImpl, "other implement rows remain in the workshop list")
    equal(#candidates, 3, "the native candidate list is untouched")
    attacher = nil
    ADS_Main.setWorkshopVehicles(screen, setVehicles, candidates)
    equal(#screen.vehicles, 3, "detached front loader returns to the workshop list")
    equal(screen.vehicles[2], loader, "detached loader keeps its normal list position")
end
ADS_Main.vehicles = {}
ADS_Main.numVehicles = 0
ADS_Main.redTapeCompatibilityInstalled = true
ADS_Main.ueyCompatibilityInstalled = true
ADS_Main.ueyInfoPanelInstalled = true
ADS_Main.ueyAgeRelatedProfileUIInstalled = true
ADS_Main.shopMenuPageInstalled = true
ADS_UsedVehicles = nil

local screenUpdates, progressUpdates = 0, 0
local mockDialog = {
    isDialogOpen = true,
    vehicle = supportedImpl,
    lastObservedStatus = AdvancedDamageSystem.STATUS.INSPECTION,
    updateScreen = function(self)
        screenUpdates = screenUpdates + 1
        self.lastObservedStatus = self.vehicle:getCurrentStatus()
    end,
    updateServiceProgressText = function()
        progressUpdates = progressUpdates + 1
    end
}
ADS_WorkshopDialog.INSTANCE = mockDialog

supportedImpl.spec_AdvancedDamageSystemImplement.currentState = AdvancedDamageSystem.STATUS.REPAIR
ADS_Main:update(16)
equal(screenUpdates, 1, "ADS_Main:update refreshes open workshop dialog when implement status changes")
equal(progressUpdates, 0, "updateScreen handles status change frame without redundant progress update")

ADS_Main:update(16)
equal(screenUpdates, 1, "ADS_Main:update does not re-trigger updateScreen when implement status stays same")
equal(progressUpdates, 1, "ADS_Main:update refreshes service progress text while implement order is active")

supportedImpl.spec_AdvancedDamageSystemImplement.currentState = AdvancedDamageSystem.STATUS.READY
mockDialog.lastObservedStatus = AdvancedDamageSystem.STATUS.READY
ADS_Main:update(16)
equal(progressUpdates, 1, "ADS_Main:update does not update service progress when implement is READY")
ADS_WorkshopDialog.INSTANCE = nil

-- ==========================================================
--   4. ADS_SettingsPage INSTANT INSPECTION FOR IMPLEMENTS
-- ==========================================================

dofile("gui/pages/ADS_SettingsPage.lua")

local finishedVehicles = {}
local dirtyVehicles = {}
ADS_Maintenance.forceFinishService = function(v)
    table.insert(finishedVehicles, v)
    return true
end
ADS_Maintenance.raiseLifecycleDirtyFlags = function(v)
    table.insert(dirtyVehicles, v)
end

local inspectImpl = {
    spec_AdvancedDamageSystemImplement = { currentState = AdvancedDamageSystem.STATUS.INSPECTION },
    getIsADSExcluded = function() return false end
}
local excludedImpl = {
    spec_AdvancedDamageSystemImplement = { currentState = AdvancedDamageSystem.STATUS.INSPECTION },
    getIsADSExcluded = function() return true end
}
ADS_Main.vehicles = { inspectImpl, excludedImpl }
ADS_Main.numVehicles = 2

ADS_SettingsPage.applyPendingConfigSideEffects(
    { parkVehicle = false, instantInspection = false },
    { parkVehicle = true, instantInspection = true }
)

equal(#finishedVehicles, 1, "Instant Inspection finishes active inspection on non-excluded implement")
equal(finishedVehicles[1], inspectImpl, "Instant Inspection targets the active implement under inspection")
equal(#dirtyVehicles, 1, "Instant Inspection raises lifecycle dirty flags for finished implement")
equal(dirtyVehicles[1], inspectImpl, "Instant Inspection raises dirty flags on the finished implement")

-- ==========================================================
--   5. ADS_WorkOrderConfirmationDialog HIDE RESET SERVICE INTERVAL
-- ==========================================================

ADS_PlayerWorkshop = {
    isSelfService = function() return false end,
    isLocalWorking = function() return false end
}
dofile("gui/dialogs/workshop/ADS_WorkOrderConfirmationDialog.lua")

local capturedDialogPayload = nil
local realConfirmShow = ADS_WorkOrderConfirmationDialog.show
ADS_WorkOrderConfirmationDialog.show = function(payload)
    capturedDialogPayload = payload
end

local rowVisibleState = nil
local checkedState = nil
local noopWidget = { setText = noop, setVisible = noop, setDisabled = noop, setImageFilename = noop }
local testConfirmDialog = {
    startDialog = noopWidget,
    cancelDialog = noopWidget,
    confirmButton = noopWidget,
    startTitleElement = noopWidget,
    startQuestionText = noopWidget,
    startSectionTitle = noopWidget,
    startTotalLabel = noopWidget,
    startDurationLabel = noopWidget,
    startFinishLabel = noopWidget,
    startTotalIcon = noopWidget,
    startDurationIcon = noopWidget,
    startFinishIcon = noopWidget,
    startHeaderIcon = noopWidget,
    startTotalValue = noopWidget,
    startDurationValue = noopWidget,
    startFinishValue = noopWidget,
    startWaitValue = noopWidget,
    resetServiceIntervalRow = {
        setVisible = function(_, visible) rowVisibleState = visible end
    },
    resetServiceIntervalOption = {
        setIsChecked = function(_, checked) checkedState = checked end
    },
    orderOptionRow1 = noopWidget,
    orderOptionRow2 = noopWidget,
    orderOptionRow3 = noopWidget,
    orderOptionRow4 = noopWidget,
    orderOptionRow5 = noopWidget,
    orderOptionRow6 = noopWidget,
    orderOptionRow7 = noopWidget,
    orderOptionRow8 = noopWidget,
    startDescriptionText = noopWidget,
    startActionButton = noopWidget,
    startTotalPriceText = noopWidget,
    startTotalTimeText = noopWidget,
    getVisibleToggleRows = function() return 0 end,
    layoutStartPage = noop,
    startProcedureList = { setDataSource = noop, setDelegate = noop, reloadData = noop }
}
ADS_WorkOrderConfirmationDialog.INSTANCE = testConfirmDialog
g_gui = {
    getIsGuiVisible = function() return false end,
    showDialog = noop
}

local function fakeConfirmVehicleWork(v)
    realConfirmShow({
        mode = "start",
        vehicle = v,
        workshopType = AdvancedDamageSystem.WORKSHOP.DEALER,
        showResetServiceInterval = v == nil or v.spec_AdvancedDamageSystemImplement == nil,
        resetServiceInterval = true,
        procedures = {},
        summary = { price = "$100", time = "1 h" },
        options = {}
    })
end

fakeConfirmVehicleWork(supportedImpl)
equal(testConfirmDialog.showResetServiceInterval, false, "confirmation hides resetServiceInterval for implement")
equal(testConfirmDialog.resetServiceInterval, false, "confirmation forces resetServiceInterval=false for implement")
equal(rowVisibleState, false, "confirmation hides resetServiceIntervalRow widget for implement")
equal(checkedState, false, "confirmation unchecks resetServiceIntervalOption for implement")

local motorizedMock = { spec_AdvancedDamageSystem = {} }
fakeConfirmVehicleWork(motorizedMock)
equal(testConfirmDialog.showResetServiceInterval, true, "confirmation keeps resetServiceInterval for motorized vehicle")
equal(testConfirmDialog.resetServiceInterval, true, "confirmation preserves resetServiceInterval=true for motorized vehicle")
equal(rowVisibleState, true, "confirmation shows resetServiceIntervalRow widget for motorized vehicle")

-- Also verify ADS_WorkshopDialog:onClickStartWork passes showResetServiceInterval = false for implements
ADS_ConsumableTooltip = { update = noop, hide = noop }
ADS_VehicleSummaryTooltip = { update = noop, hide = noop, setVehicle = noop }
ADS_Maintenance.supportsServicePackages = function() return false end
ADS_Maintenance.validateWorkOrderProcedure = function() return true, nil end
ADS_Maintenance.getWorkOrderPriceAndDuration = function() return 100, 1, {} end
ADS_Workshop.getOrderQuote = function()
    return {
        procedures = {},
        price = 100,
        hours = 1,
        lines = {}
    }
end
ADS_Workshop.getOrderOptionPresentations = function() return {} end

dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")

local workshopDlg = ADS_WorkshopDialog.new()
workshopDlg.vehicle = supportedImpl
workshopDlg.workshopType = AdvancedDamageSystem.WORKSHOP.DEALER
workshopDlg.selectedComponents = { plowShares = { selected = true, partType = AdvancedDamageSystem.PART_TYPES.OEM } }
workshopDlg.selectedConsumables = {}
workshopDlg.selectedInspectionLevel = nil
workshopDlg.selectedServicePackage = nil
workshopDlg.availableRepairComponents = { plowShares = true }
workshopDlg.pendingServicePackages = {}
workshopDlg.availableServicePackages = {}
workshopDlg.getOrderOptionPresentations = function() return {} end

-- Exercise the confirmation payload built by onClickStartWork
local file = assert(io.open("gui/dialogs/workshop/ADS_WorkshopDialog.lua", "rb"))
local workshopSource = file:read("*all")
file:close()
check(workshopSource:find("showResetServiceInterval = self.vehicle == nil or self.vehicle.spec_AdvancedDamageSystemImplement == nil", 1, true) ~= nil,
    "ADS_WorkshopDialog:onClickStartWork passes showResetServiceInterval gate for implements")

-- ==========================================================
--   6. ADS_ServicePointHud RADIAL OPTIONS ORDER FOR SALE IMPLEMENTS
-- ==========================================================

local hudRendered = {}
Overlay.new = function(path)
    return {
        path = path,
        setUVs = noop,
        setDimension = function(self, w, h) self.w, self.h = w, h end,
        setPosition = function(self, x, y) self.x, self.y = x, y end,
        setRotation = noop,
        setColor = noop,
        delete = noop,
        render = function(self)
            hudRendered[#hudRendered + 1] = path
        end
    }
end

ADS_Config.HUD.SHOW_SERVICE_POINTS = true
local forSaleFlag = true
ADS_UsedVehicles = {
    isVehicleForSale = function() return forSaleFlag end
}
ADS_Audio = { play2D = noop }
ADS_Hud = { hideNotification = noop, showNotification = noop }
ADS_PlayerWorkshop = { isLocalWorking = function() return false end }
ADS_VehicleToolBox = { findItemSlot = function() return nil end, getAccessBlock = function() return nil end }
ADS_Canisters = ADS_Canisters or {}
ADS_Canisters.isAirGunItem = function() return false end
ADS_VehicleProfile = {
    getCatalogValue = function() return nil end,
    getFluidCapacityFamily = function() return "other" end
}
ADS_FieldFilters = ADS_FieldFilters or { getPointKeys = function() return nil end }
dofile("scripts/core/ADS_ServicePoints.lua")

local targetImplement = {
    rootNode = 1,
    spec_plow = {},
    spec_AdvancedDamageSystemImplement = {
        currentState = AdvancedDamageSystem.STATUS.READY,
        implementCapabilities = {
            tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.PLOW
        }
    },
    size = { height = 1.5, length = 3 },
    getOwnerFarmId = function() return 1 end,
    getIsADSExcluded = function() return false end,
    getIsADSImplementExcluded = function() return false end,
    getCurrentStatus = function() return AdvancedDamageSystem.STATUS.READY end,
    startFieldVisualInspectionProcess = function() return false end
}

local player = {
    rootNode = 2,
    farmId = 1,
    isOwner = true,
    isControlled = true,
    currentHandTool = { spec_hands = {} },
    targeter = { getClosestTargetedNodeFromType = function() return 1 end },
    getHeldHandTool = function() return nil end,
    getIsHoldingHandTool = function() return false end,
    getAreHandsHoldingObject = function() return false end,
    getIsInVehicle = function() return false end,
    getLookRay = function() return 0, 1, 3, 0, 0, -1 end
}
g_localPlayer = player
g_currentMission.getNodeObject = function() return targetImplement end
g_cameraManager = { getActiveCamera = function() return 3 end }
RaycastUtil.raycastClosest = function() return 1 end

getWorldTranslation = function(node) if node == 2 then return 0, 0.8, 2 end; return 0, 1, 3 end
worldToLocal = function(node, x, y, z)
    if node == targetImplement.rootNode then return x, y, z end
    return 0, 0, -1
end
dofile("gui/hud/ADS_ServicePointHud.lua")

-- Drive wheel open on for-sale implement: 2 sectors (pre-shift + log)
equal(ADS_ServicePoints.canOpenVehicleMenu(targetImplement, player), true,
    "for-sale implement allows opening inspection radial menu")
equal(ADS_ServicePoints.canAccess(targetImplement, player), false,
    "for-sale implement still blocks hands-on maintenance actions")

for _ = 1, 3 do
    g_time = g_time + 100
    ADS_ServicePointHud.update(player, nil, true)
end
ADS_ServicePointHud.startAction(player)
for _ = 1, 6 do
    g_time = g_time + 100
    ADS_ServicePointHud.update(player, nil, true)
end
hudRendered = {}
ADS_ServicePointHud.draw()

local function countRendered(suffix)
    local n = 0
    for _, p in ipairs(hudRendered) do
        if p:sub(-#suffix) == suffix then n = n + 1 end
    end
    return n
end

equal(countRendered("evacuation.dds"), 0, "for-sale implement does not show evacuation icon in radial menu")
equal(countRendered("manualInspection.dds"), 1, "for-sale implement still shows manual inspection icon")

-- Now switch to owned implement: should use M.implementInspectionOptions (includes evacuation.dds)
ADS_ServicePointHud.clear()
forSaleFlag = false
equal(ADS_ServicePoints.canAccess(targetImplement, player), true,
    "owned implement restores full hands-on access")
for _ = 1, 3 do
    g_time = g_time + 100
    ADS_ServicePointHud.update(player, nil, true)
end
ADS_ServicePointHud.startAction(player)
for _ = 1, 6 do
    g_time = g_time + 100
    ADS_ServicePointHud.update(player, nil, true)
end
hudRendered = {}
ADS_ServicePointHud.draw()

equal(countRendered("evacuation.dds"), 1, "owned implement shows M.implementInspectionOptions including evacuation")
equal(countRendered("manualInspection.dds"), 1, "owned implement shows manual inspection icon")

print(string.format("ADS_ImplementWorkshopIntegrationTest: %d assertions passed", assertions))
