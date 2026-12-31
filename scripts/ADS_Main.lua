ADS_Main = ADS_Main or {}

local M = ADS_Main
local workshopUpdateElapsed
local modDirectory = g_currentModDirectory
local modName = g_currentModName

-- ==========================================================
--                         SOURCE LOADING
-- ==========================================================

-- ----------------------------------------------------------
--                         SHARED
-- ----------------------------------------------------------

source(modDirectory .. "scripts/ADS_Config.lua")
source(modDirectory .. "scripts/ADS_Utils.lua")
source(modDirectory .. "scripts/ADS_Units.lua")
source(modDirectory .. "scripts/core/ADS_Audio.lua")
source(modDirectory .. "scripts/ADS_RoomProbe.lua")
source(modDirectory .. "scripts/core/ADS_FarmGeneration.lua")
source(modDirectory .. "scripts/core/ADS_Electricity.lua")
source(modDirectory .. "scripts/core/ADS_RoomHeating.lua")

-- ----------------------------------------------------------
--                         GAMEPLAY AND INTEGRATIONS
-- ----------------------------------------------------------

source(modDirectory .. "scripts/ADS_Leasing.lua")
source(modDirectory .. "scripts/ADS_Tutorial.lua")
source(modDirectory .. "scripts/items/ADS_Canisters.lua")
source(modDirectory .. "scripts/items/ADS_DrumPump.lua")
source(modDirectory .. "scripts/items/ADS_DrumPlacement.lua")
source(modDirectory .. "scripts/items/ADS_DrumBung.lua")
source(modDirectory .. "scripts/items/ADS_VehicleToolBox.lua")
source(modDirectory .. "scripts/items/ADS_UsedFluids.lua")
source(modDirectory .. "scripts/items/ADS_PumpBattery.lua")
source(modDirectory .. "scripts/items/ADS_WasteOilRefill.lua")
source(modDirectory .. "scripts/core/ADS_ServicePointOverrides.lua")
source(modDirectory .. "scripts/core/ADS_ServicePoints.lua")
source(modDirectory .. "scripts/core/ADS_Puddles.lua")
source(modDirectory .. "scripts/core/ADS_FieldDrain.lua")
source(modDirectory .. "scripts/core/ADS_FieldFilters.lua")
source(modDirectory .. "scripts/items/ADS_ObjectStorage.lua")
source(modDirectory .. "scripts/items/ADS_Cables.lua")
source(modDirectory .. "scripts/items/ADS_PowerOutletView.lua")
source(modDirectory .. "scripts/items/ADS_WasteOilView.lua")
source(modDirectory .. "scripts/items/ADS_DrainHose.lua")
source(modDirectory .. "scripts/core/ADS_Inventory.lua")

-- ----------------------------------------------------------
--                         GUI
-- ----------------------------------------------------------

source(modDirectory .. "gui/elements/ADS_SegmentedOptionElement.lua")
source(modDirectory .. "gui/elements/ADS_VehicleSummaryTooltip.lua")
source(modDirectory .. "gui/elements/ADS_ConsumableTooltip.lua")
source(modDirectory .. "gui/dialogs/ADS_MaintenanceLogDialog.lua")
source(modDirectory .. "gui/dialogs/workshop/ADS_WorkshopDialog.lua")
source(modDirectory .. "gui/dialogs/workshop/ADS_WorkshopManagePage.lua")
source(modDirectory .. "gui/dialogs/ADS_InspectionDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_SellItemDialog.lua")
source(modDirectory .. "gui/pages/ADS_InventoryPage.lua")
source(modDirectory .. "gui/pages/ADS_InGameMenuFrame.lua")
source(modDirectory .. "gui/dialogs/workshop/ADS_WorkOrderConfirmationDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_StationRefillDialog.lua")
source(modDirectory .. "gui/dialogs/workshop/ADS_EvacuationDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_DrainFluidDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_ReplacementHoursDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_SmokeSettingsDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_VehicleSetupDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_VehicleHubDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_TestLabCatalog.lua")
source(modDirectory .. "gui/dialogs/ADS_TestLabDialog.lua")
if g_dedicatedServer == nil then
    source(modDirectory .. "gui/dialogs/pointEditor/ADS_PointEditorScene.lua")
    source(modDirectory .. "gui/dialogs/pointEditor/ADS_PointEditor.lua")
end
source(modDirectory .. "gui/dialogs/ADS_PartsDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_DisposalDialog.lua")
source(modDirectory .. "gui/dialogs/workshop/ADS_InspectionSetupDialog.lua")
source(modDirectory .. "gui/dialogs/workshop/ADS_WorkshopTypeDialog.lua")
source(modDirectory .. "gui/dialogs/workshop/ADS_ServicePartnersDialog.lua")
source(modDirectory .. "gui/dialogs/ADS_WelcomeDialog.lua")
source(modDirectory .. "gui/pages/ADS_SettingsPage.lua")

-- ----------------------------------------------------------
--                         INPUT AND HUD
-- ----------------------------------------------------------

source(modDirectory .. "scripts/input/ADS_ThrottleControl.lua")
source(modDirectory .. "gui/hud/ADS_DebugPanel.lua")
source(modDirectory .. "gui/hud/ADS_Hud.lua")
source(modDirectory .. "gui/hud/ADS_SpeedMeter.lua")
source(modDirectory .. "gui/hud/ADS_ServicePointHud.lua")
source(modDirectory .. "scripts/input/ADS_PlayerInput.lua")

-- ----------------------------------------------------------
--                         THIRD-PARTY MOD COMPATIBILITY
-- ----------------------------------------------------------

source(modDirectory .. "scripts/compat/ADS_Compat.lua")
source(modDirectory .. "scripts/compat/ADS_Compat_DefModPack.lua")
source(modDirectory .. "scripts/compat/ADS_Compat_EnhancedVehicle.lua")
source(modDirectory .. "scripts/compat/ADS_Compat_VariableTirePressure.lua")
source(modDirectory .. "scripts/compat/ADS_Compat_EasyDevControls.lua")
source(modDirectory .. "scripts/compat/ADS_Compat_ManualMachineHydraulicsControl.lua")
source(modDirectory .. "scripts/compat/ADS_Compat_VariableTipControl.lua")

-- ----------------------------------------------------------
--                         NETWORK EVENTS
-- ----------------------------------------------------------

source(modDirectory .. "scripts/events/ADS_VehicleChangeStatusEvent.lua")
source(modDirectory .. "scripts/events/ADS_WorkshopChangeStatusEvent.lua")
source(modDirectory .. "scripts/events/ADS_WorkOrderRequestEvent.lua")
source(modDirectory .. "scripts/events/ADS_WorkOrderCancelEvent.lua")
source(modDirectory .. "scripts/events/ADS_PlayerWorkEvent.lua")
source(modDirectory .. "scripts/events/ADS_ServiceIntervalEvent.lua")
source(modDirectory .. "scripts/events/ADS_EvacuationEvent.lua")
source(modDirectory .. "scripts/events/ADS_BatteryTerminalsEvent.lua")
source(modDirectory .. "scripts/events/ADS_OperationSoundEvent.lua")
source(modDirectory .. "scripts/events/ADS_ConsumableActionEvent.lua")
source(modDirectory .. "scripts/events/ADS_PartsPurchaseEvent.lua")
source(modDirectory .. "scripts/events/ADS_SettingsSyncEvent.lua")
source(modDirectory .. "scripts/events/ADS_InitialSetupEvent.lua")
source(modDirectory .. "scripts/events/ADS_ElectricitySyncEvent.lua")
source(modDirectory .. "scripts/events/ADS_VehicleSetupEvent.lua")
source(modDirectory .. "scripts/events/ADS_ServicePointOverridesEvent.lua")
source(modDirectory .. "scripts/events/ADS_EffectSyncEvent.lua")
source(modDirectory .. "scripts/events/ADS_PuddleEvent.lua")
source(modDirectory .. "scripts/events/ADS_LogEntrySyncEvent.lua")
source(modDirectory .. "scripts/events/ADS_InspectionZoneEvent.lua")
source(modDirectory .. "scripts/events/ADS_PreShiftInspectionEvent.lua")
source(modDirectory .. "scripts/events/ADS_WorkshopStateSyncEvent.lua")
source(modDirectory .. "scripts/events/ADS_WorkshopActionEvent.lua")
source(modDirectory .. "scripts/events/ADS_ConsoleCommandEvent.lua")
source(modDirectory .. "scripts/core/ADS_TestLabTools.lua")
source(modDirectory .. "scripts/events/ADS_TestLabEvent.lua")
source(modDirectory .. "scripts/events/ADS_ReinitializeVehiclesEvent.lua")
source(modDirectory .. "scripts/events/ADS_VehicleExclusionEvent.lua")
source(modDirectory .. "scripts/events/ADS_UEYItemSyncEvent.lua")
source(modDirectory .. "scripts/events/ADS_StartButtonEvent.lua")
source(modDirectory .. "scripts/events/ADS_GlowPlugEvent.lua")
source(modDirectory .. "scripts/events/ADS_FullThrottleEvent.lua")
source(modDirectory .. "scripts/events/ADS_RadiatorFanReversalEvent.lua")
source(modDirectory .. "scripts/events/ADS_AcceleratorPedalLimitEvent.lua")
source(modDirectory .. "scripts/events/ADS_HandToolSyncEvent.lua")
source(modDirectory .. "scripts/events/ADS_JumperCablesEvent.lua")
source(modDirectory .. "scripts/events/ADS_PowerOutletEvent.lua")
source(modDirectory .. "scripts/events/ADS_WallHeaterEvent.lua")
source(modDirectory .. "scripts/events/ADS_HeaterDeliveryEvent.lua")
source(modDirectory .. "scripts/events/ADS_WasteOilGeneratorEvent.lua")
source(modDirectory .. "scripts/events/ADS_WasteOilDeliveryEvent.lua")
source(modDirectory .. "scripts/events/ADS_ThermometerResetEvent.lua")
source(modDirectory .. "scripts/events/ADS_ElectricityMeterEvent.lua")
source(modDirectory .. "scripts/events/ADS_InstallationBoxEvent.lua")
source(modDirectory .. "scripts/events/ADS_DismantleEvent.lua")
source(modDirectory .. "scripts/events/ADS_DieselGeneratorEvent.lua")
source(modDirectory .. "scripts/events/ADS_MobileChargerEvent.lua")
source(modDirectory .. "scripts/events/ADS_BatteryTesterEvent.lua")
source(modDirectory .. "scripts/events/ADS_TractorJackEvent.lua")
source(modDirectory .. "scripts/events/ADS_FieldServiceSkidEvent.lua")
source(modDirectory .. "scripts/events/ADS_OilDrainCartEvent.lua")
source(modDirectory .. "scripts/events/ADS_DrainHoseEvent.lua")
source(modDirectory .. "scripts/events/ADS_ToolCaseEvent.lua")
source(modDirectory .. "scripts/events/ADS_VehicleToolBoxEvent.lua")
source(modDirectory .. "scripts/events/ADS_CanisterEvent.lua")
source(modDirectory .. "scripts/events/ADS_OilDispenserEvent.lua")
source(modDirectory .. "scripts/events/ADS_InventoryActionEvent.lua")
source(modDirectory .. "scripts/events/ADS_RoomDiagnosticEvent.lua")

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function log_dbg(...)
    if ADS_Config.DEBUG then
        local args = { ... }
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_MAIN] " .. table.concat(args, " "))
    end
end

-- ==========================================================
--                 BASE GAME COMPATIBILITY
-- ==========================================================

-- FS25 may set the automatic-steering dirty flag after its field course has
-- already been cleared. The base callback dereferences that nil course while
-- serializing the update stream, which breaks dedicated-server synchronization.
local function onWriteAIAutomaticSteeringUpdateStream(self, superFunc, streamId, connection, dirtyMask)
    if not connection:getIsServer() then
        local spec = self.spec_aiAutomaticSteering
        if spec ~= nil and spec.steeringFieldCourse ~= nil then
            superFunc(self, streamId, connection, dirtyMask)
        else
            streamWriteBool(streamId, false)

            if spec ~= nil and bit32.band(dirtyMask, spec.dirtyFlag) ~= 0 then
                log_dbg("AIAutomaticSteering update skipped: missing steering field course")
            end
        end
    end
end

if AIAutomaticSteering ~= nil and AIAutomaticSteering.onWriteUpdateStream ~= nil then
    AIAutomaticSteering.onWriteUpdateStream = Utils.overwrittenFunction(
        AIAutomaticSteering.onWriteUpdateStream,
        onWriteAIAutomaticSteeringUpdateStream
    )
end

local function getReliability(storeItem)
    if storeItem.specs.power ~= nil then
        local reliability = AdvancedDamageSystem.getBrandReliability(nil, storeItem)
        return ADS_Utils.formatReliability(reliability)
    end
end

local function getMaintainability(storeItem)
    if storeItem.specs.power ~= nil then
        local _, maintainability = AdvancedDamageSystem.getBrandReliability(nil, storeItem)
        return ADS_Utils.formatMaintainability(maintainability)
    end
end

local function getIsSupportedVehicleType(vehicleType, vehicle)
    if vehicle == nil then
        return false
    end

    local lowerVehicleType = string.lower(vehicleType)
    return not string.find(lowerVehicleType, "handtool")
        and not string.find(lowerVehicleType, "pushable")
        and not string.find(lowerVehicleType, "portable")
        and not string.find(lowerVehicleType, "taczka")
        and not string.find(vehicleType, "FS25_lsfmFarmEquipmentPack")
        and not string.find(vehicleType, "FS25_FillablePallet")
        and not string.find(vehicleType, "FS25_ASM_FarmyardTrailerDolly")
        and vehicleType ~= "motorbike"
        and vehicleType ~= "inlineWrapper"
        and not string.find(lowerVehicleType, "locomotive", 1, true)
        and vehicleType ~= "conveyorBelt"
        and vehicleType ~= "pickupConveyorBelt"
        and vehicleType ~= "woodCrusherTrailermotorized"
        and vehicleType ~= "baleWrapper"
        and vehicleType ~= "craneTrailer"
        and vehicleType ~= "highPressureWasher"
        and vehicleType ~= modName .. ".adsWallHeaterDelivery"
        and vehicleType ~= modName .. ".adsWasteOilGeneratorDelivery"
        and vehicleType ~= "pdlc_highlandsFishingPack.cargoBoat"
        and vehicleType ~= "pdlc_highlandsFishingPack.boat"
end

local function getIsSupportedImplementVehicleType(vehicleType, vehicle)
    if not getIsSupportedVehicleType(vehicleType, vehicle) then
        return false
    end

    local specs = vehicle.specializationsByName
    if specs == nil then
        return false
    end

    return specs.pallet == nil
        and specs.splineVehicle == nil
        and vehicleType ~= modName .. ".adsSuperDutyWorkshop"
        and vehicleType ~= "conveyorBeltUnpowered"
end

local function updateOpenWorkshopDialog()
    local dialog = ADS_WorkshopDialog.INSTANCE
    if dialog == nil
            or not dialog.isDialogOpen
            or dialog.vehicle == nil
            or (dialog.vehicle.spec_AdvancedDamageSystem == nil
                and dialog.vehicle.spec_AdvancedDamageSystemImplement == nil)
            or dialog.vehicle.getCurrentStatus == nil then
        return
    end

    local currentStatus = dialog.vehicle:getCurrentStatus()
    if dialog.lastObservedStatus ~= currentStatus then
        dialog:updateScreen()
    elseif currentStatus ~= AdvancedDamageSystem.STATUS.READY then
        dialog:updateServiceProgressText()
    end
end

local function isADSMaintainedVehicle(vehicle)
    if vehicle == nil or vehicle.isDeleted == true then
        return false
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded()
    end
    return ADS_ImplementState ~= nil
        and ADS_ImplementState.isSupportedImplement ~= nil
        and ADS_ImplementState.isSupportedImplement(vehicle)
end

-- ==========================================================
--                         STATE INITIALIZATION
-- ==========================================================

local function initializeState()
    M.vehicles = {}
    M.numVehicles = 0
    M.previousKey = nil
    M.updateAlphaTimer = 0
    workshopUpdateElapsed = nil
    M.isWorkshopOpen = true
    M.currentWeather = WeatherType.SUN
    M.currentWeatherFactor = 1.0
    M.UEY_AGE_RELATED_QUALITY = "AGE_RELATED_ADS"

    if ADS_Audio ~= nil and ADS_Audio.loadGlobalSamples ~= nil then
        local loadedSamples = ADS_Audio.loadGlobalSamples()
        if loadedSamples ~= nil then
            M.samples = loadedSamples
        end
    end
    M.samples = M.samples or {}
end

function M.registerTrackedVehicle(vehicle)
    if vehicle == nil or vehicle.uniqueId == nil or M.vehicles == nil then
        return false
    end

    local key = vehicle.uniqueId
    if M.vehicles[key] == vehicle then
        return false
    end

    if M.vehicles[key] == nil then
        M.numVehicles = (M.numVehicles or 0) + 1
    end
    M.vehicles[key] = vehicle
    return true
end

function M.unregisterTrackedVehicle(vehicle, registeredKey)
    if vehicle == nil or M.vehicles == nil then
        return false
    end

    local key = nil
    if registeredKey ~= nil and M.vehicles[registeredKey] == vehicle then
        key = registeredKey
    elseif vehicle.uniqueId ~= nil and M.vehicles[vehicle.uniqueId] == vehicle then
        key = vehicle.uniqueId
    else
        return false
    end

    if M.previousKey == key then
        M.previousKey = nil
    end
    M.vehicles[key] = nil
    M.numVehicles = math.max((M.numVehicles or 0) - 1, 0)
    return true
end

-- ==========================================================
--                         GUI RESOURCES
-- ==========================================================

function M.loadGuiProfiles()
    if M.guiProfilesLoaded or g_gui == nil then
        return
    end

    if g_overlayManager ~= nil
        and (g_overlayManager.textureConfigs == nil
            or g_overlayManager.textureConfigs.ads_WorkshopVehicleAttributes == nil) then
        g_overlayManager:addTextureConfigFile(
            modDirectory .. "images/icons/workshop/workshop_vehicle_attributes.xml",
            "ads_WorkshopVehicleAttributes"
        )
    end

    g_gui:loadProfiles(modDirectory .. "gui/profiles/guiProfiles.xml")

    if g_overlayManager ~= nil
        and (g_overlayManager.textureConfigs == nil or g_overlayManager.textureConfigs.ads_MenuIcon == nil) then
        g_overlayManager:addTextureConfigFile(modDirectory .. "images/icons/menu/menuIcon.xml", "ads_MenuIcon")
    end

    M.guiProfilesLoaded = true
end

-- ==========================================================
--                         SPECIALIZATION REGISTRATION
-- ==========================================================

function M.initSpec()
    g_specializationManager:addSpecialization(
        "AdvancedDamageSystem",
        "AdvancedDamageSystem",
        modDirectory .. "scripts/core/ADS_Specialization.lua",
        ""
    )
    g_specializationManager:addSpecialization(
        "AdvancedDamageSystemImplement",
        "AdvancedDamageSystemImplement",
        modDirectory .. "scripts/core/ADS_ImplementSpecialization.lua",
        ""
    )
    TypeManager.finalizeTypes = Utils.appendedFunction(TypeManager.finalizeTypes, M.registerSpecializationToVehicles)
end

function M.registerSpecializationToVehicles()
    local specName = "AdvancedDamageSystem"
    local implementSpecName = "AdvancedDamageSystemImplement"
    for vehicleType, vehicle in pairs(g_vehicleTypeManager.types) do
        if getIsSupportedVehicleType(vehicleType, vehicle) then
            local isMotorized = false
            local hasNotADS = true
            local isPushHandTool = false
            for name in pairs(vehicle.specializationsByName) do
                if name == "motorized" then
                    isMotorized = true
                elseif name == "AdvancedDamageSystem" then
                    hasNotADS = false
                elseif string.find(string.lower(name), "pushhandtool", 1, true) ~= nil then
                    isPushHandTool = true
                end
            end

            if hasNotADS and isMotorized and not isPushHandTool then
                local specObject = g_specializationManager:getSpecializationObjectByName(specName)
                if specObject then
                    vehicle.specializationsByName[specName] = specObject
                    table.insert(vehicle.specializationNames, specName)
                    table.insert(vehicle.specializations, specObject)
                end
            elseif not isMotorized and not isPushHandTool
                and getIsSupportedImplementVehicleType(vehicleType, vehicle)
                and vehicle.specializationsByName.attachable ~= nil
                and vehicle.specializationsByName[implementSpecName] == nil then
                local specObject = g_specializationManager:getSpecializationObjectByName(implementSpecName)
                if specObject ~= nil then
                    vehicle.specializationsByName[implementSpecName] = specObject
                    table.insert(vehicle.specializationNames, implementSpecName)
                    table.insert(vehicle.specializations, specObject)
                end
            end
        end
    end
    log_dbg("Specialization applied!")

    M:tryInstallUEYCompatibility()
    M:tryInstallUEYAgeRelatedProfileUI()
end

-- ==========================================================
--                         HAND TOOL REGISTRATION
-- ==========================================================

function M.registerHandTools()
    local handToolsPath = modDirectory .. "xml/handTools.xml"
    local xmlFile = XMLFile.loadIfExists("adsHandTools", handToolsPath)
    if xmlFile == nil then
        return
    end

    xmlFile:iterate("handTools.specializations.specialization", function(_, key)
        local name = xmlFile:getString(key .. "#name")
        local className = xmlFile:getString(key .. "#className")
        local filename = xmlFile:getString(key .. "#filename")

        g_handToolSpecializationManager:addSpecialization(name, className, modDirectory .. filename)
    end)

    xmlFile:iterate("handTools.types.type", function(_, key)
        g_handToolTypeManager:loadTypeFromXML(xmlFile.handle, key, false, nil, modName)
    end)

    xmlFile:delete()
end

-- ==========================================================
--                         MISSION AND HUD
-- ==========================================================

function M:onStartMission()
    if g_server ~= nil then
        if ADS_Electricity then ADS_Electricity.startMission() end
        if ADS_WasteOilGenerator then ADS_WasteOilGenerator.startMission() end
        ADS_Electrical.updateStorageWeather()
        ADS_Inventory.settleEquipmentServer()
    end
    if ADS_DailyShutters ~= nil then
        ADS_DailyShutters.registerStoreYear()
        ADS_DailyShutters.registerBodyCombinations()
    end
    ADS_Canisters.validateRequiredFillTypes()
    ADS_Config.loadTutorialSettings()
    M.loadGuiProfiles()
    ADS_ThrottleControl.installCameraHooks()
    ADS_ThrottleControl.installInputHelpHooks()
    ADS_AIWorker.installMissionHooks()
    self.shopMenuPageInstalled = false
    self.shopMenuFrame = nil

    ADS_WorkshopDialog.register()
    -- Item-trade profiles inherit the workshop surfaces and cells.
    g_gui:loadProfiles(modDirectory .. "gui/profiles/adsItemTradeProfiles.xml")
    ADS_MaintenanceLogDialog.register()
    ADS_InspectionDialog.register()
    ADS_VehicleHubDialog.register()
    ADS_SellItemDialog.register()
    ADS_WorkOrderConfirmationDialog.register()
    ADS_StationRefillDialog.register()
    ADS_EvacuationDialog.register()
    ADS_InspectionSetupDialog.register()
    ADS_WorkshopTypeDialog.register()
    if not ADS_Utils.isHeadlessServer() then ADS_WelcomeDialog.register() end
    ADS_Canisters.preloadAssets()

    local mission = g_currentMission
    M.hud = ADS_Hud:new()
    M.hud:setScale(g_gameSettings:getValue(GameSettings.SETTING.UI_SCALE))
    M.hud:setVehicle(nil)

    table.insert(mission.hud.displayComponents, M.hud)

    mission.hud.setControlledVehicle = Utils.appendedFunction(mission.hud.setControlledVehicle, function(self, vehicle)
        M.hud:setVehicle(vehicle)
        M.hud:setVisible(vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded(), true)
    end)

    mission.hud.drawControlledEntityHUD = Utils.appendedFunction(mission.hud.drawControlledEntityHUD, function(self)
        M.hud:draw()
    end)

    for _, spec in ipairs(g_storeManager.specTypes) do
        if spec.name == 'wearable' then
            local origFunc = spec.getValueFunc
            spec.getValueFunc = function(s, v)
                if isADSMaintainedVehicle(v) and v.getLastMaintenanceDate ~= nil then
                    return ADS_Utils.formatTimeAgo(v:getLastMaintenanceDate())
                else
                    return origFunc(s, v)
                end
            end
        end
    end
end

function M:keyEvent(_, sym, _, isDown)
    ADS_PlayerInput.onKeyEvent(sym, isDown)
end

function M:mouseEvent(posX, posY, isDown, isUp, button)
    local hud = M.hud

    if hud ~= nil then
        if button == Input.MOUSE_BUTTON_RIGHT and (isDown or isUp) then
            ADS_ServicePointHud.onHeaterRightClick(isDown, isUp)
        end
        local panel = hud.notificationPanel
        if panel and panel.isPersistent then panel.mouseX, panel.mouseY = posX, posY end
        ADS_DebugPanel.onMouseEvent(hud, posX, posY, isDown, isUp, button)
    end
end

-- ==========================================================
--                         SHOP INTEGRATION
-- ==========================================================

function M.onCustomRepairClick(screenInstance)
    ADS_WorkshopDialog.show(screenInstance.vehicle, nil, screenInstance.owner)
end

-- The native selling point already filters by area and ownership. Hide a
-- loader or header row only when ADS services it through the carrier.
function M.setWorkshopVehicles(screenInstance, superFunc, vehicles)
    local visible = {}
    for _, vehicle in ipairs(vehicles or {}) do
        local servicedThroughTractor = ADS_ImplementState.isSupportedFrontLoader(vehicle)
            and vehicle.getAttacherVehicle ~= nil
            and ADS_Maintenance.getWorkshopFrontLoader(vehicle:getAttacherVehicle()) == vehicle
        local carrier = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil
        local servicedThroughCombine = carrier ~= nil and ADS_Maintenance.getWorkshopHeader(carrier) == vehicle
        if not servicedThroughTractor and not servicedThroughCombine then
            visible[#visible + 1] = vehicle
        end
    end
    return superFunc(screenInstance, visible)
end

local function hasAttachedWorkOrder(object)
    return ADS_Maintenance.getFrontLoaderWorkOrder(object) ~= nil
        or (ADS_Maintenance.getHeaderWorkOrder ~= nil and ADS_Maintenance.getHeaderWorkOrder(object) ~= nil)
end

-- Attach requests reach this function directly on the server, without running
-- the client's isAttachAllowed check. Savegame restoration uses attachImplement.
function M.attachImplementFromInfo(vehicle, superFunc, info)
    if vehicle.isServer and info ~= nil then
        local object = info.attachable
        if hasAttachedWorkOrder(object) or (object ~= nil and object.adsCanLiftSkid ~= nil and not object:adsCanLiftSkid()) then
            return false
        end
    end
    return superFunc(vehicle, info)
end

-- Reject a stale detach request before the native event starts or relays the animation.
function M.onStartDetachEvent(event, superFunc, connection)
    if not connection:getIsServer() and hasAttachedWorkOrder(event.vehicle) then
        return
    end
    return superFunc(event, connection)
end

function M.detachImplementByObject(vehicle, superFunc, object, noEventSend)
    -- Replication and native deletion use noEventSend and must release the joint.
    if vehicle.isServer and not noEventSend and hasAttachedWorkOrder(object) then
        return false
    end
    return superFunc(vehicle, object, noEventSend)
end

function M.hookRepairButton(screenInstance, vehicle)
    if screenInstance.ads_originalRepairCallback == nil and screenInstance.repairButton.onClickCallback ~= nil then
        screenInstance.ads_originalRepairCallback = screenInstance.repairButton.onClickCallback
    end
    if ADS_Maintenance.isWorkshopVehicle(vehicle) then
        screenInstance.repairButton.onClickCallback = function()
            M.onCustomRepairClick(screenInstance)
        end
        screenInstance.repairButton:setDisabled(false)
    else
        screenInstance.repairButton.onClickCallback = screenInstance.ads_originalRepairCallback
    end
end

function M.addShopMenuPage(frame, pageName, uvs, predicateFunc, insertAfter)
    local targetPosition = 0

    g_shopMenu.controlIDs[pageName] = nil

    for i = 1, #g_shopMenu.pagingElement.elements do
        local child = g_shopMenu.pagingElement.elements[i]
        if child == g_shopMenu[insertAfter] then
            targetPosition = i + 1
            break
        end
    end

    if targetPosition == 0 then
        targetPosition = #g_shopMenu.pagingElement.elements + 1
    end

    g_shopMenu[pageName] = frame
    g_shopMenu.pagingElement:addElement(g_shopMenu[pageName])
    g_shopMenu:exposeControlsAsFields(pageName)

    for i = 1, #g_shopMenu.pagingElement.elements do
        local child = g_shopMenu.pagingElement.elements[i]
        if child == g_shopMenu[pageName] then
            table.remove(g_shopMenu.pagingElement.elements, i)
            table.insert(g_shopMenu.pagingElement.elements, targetPosition, child)
            break
        end
    end

    for i = 1, #g_shopMenu.pagingElement.pages do
        local child = g_shopMenu.pagingElement.pages[i]
        if child.element == g_shopMenu[pageName] then
            table.remove(g_shopMenu.pagingElement.pages, i)
            table.insert(g_shopMenu.pagingElement.pages, targetPosition, child)
            break
        end
    end

    g_shopMenu.pagingElement:updateAbsolutePosition()
    g_shopMenu.pagingElement:updatePageMapping()
    g_shopMenu:registerPage(g_shopMenu[pageName], nil, predicateFunc)
    g_shopMenu:addPageTab(g_shopMenu[pageName], Utils.getFilename("images/icons/menu/menuIcon.dds", modDirectory), GuiUtils.getUVs(uvs))

    for i = 1, #g_shopMenu.pageFrames do
        local child = g_shopMenu.pageFrames[i]
        if child == g_shopMenu[pageName] then
            table.remove(g_shopMenu.pageFrames, i)
            table.insert(g_shopMenu.pageFrames, targetPosition, child)
            break
        end
    end

    g_shopMenu:rebuildTabList()
end

function M:tryRegisterShopMenuPage()
    if self.shopMenuPageInstalled then
        return true
    end

    if ADS_InGameMenuFrame == nil or g_shopMenu == nil then
        return false
    end

    if g_shopMenu[ADS_InGameMenuFrame.PAGE_NAME] ~= nil then
        self.shopMenuPageInstalled = true
        return true
    end

    local frame = ADS_InGameMenuFrame.register()
    M.addShopMenuPage(frame, ADS_InGameMenuFrame.PAGE_NAME, {0, 0, 1024, 1024}, function()
        return true
    end, "pageUsedSale")
    frame:initialize()

    self.shopMenuFrame = frame
    self.shopMenuPageInstalled = true
    return true
end

-- ----------------------------------------------------------
--                    SHOP PARTS BUTTON
-- ----------------------------------------------------------

-- The vehicle shop (ShopConfigScreen) gets a Parts button next to Buy: the
-- parts menu of the model on display (ADS_PartsDialog.showForShop), or of
-- the owned vehicle being reconfigured. The shop loads its preview vehicle
-- asynchronously and hands it to processAttributeData; that preview lists
-- the parts, so the button shows once it is there.
local SHOP_PARTS_BUTTON_PROFILE = "buttonExtra1"

local function isADSVehicle(vehicle)
    return isADSMaintainedVehicle(vehicle)
end

-- The shop's ADS preview of the store item on display, or nil.
local function getShopPreviewVehicle(screen)
    local vehicle = screen.adsPartsPreviewVehicle
    local storeItem = screen.storeItem
    if not isADSVehicle(vehicle) or storeItem == nil or vehicle.configFileName == nil
        or string.lower(vehicle.configFileName) ~= string.lower(storeItem.xmlFilename or "") then
        return nil
    end
    return vehicle
end

local function onClickShopParts(screen)
    if isADSVehicle(screen.vehicle) then
        ADS_PartsDialog.show(screen.vehicle)
        return
    end
    local preview = getShopPreviewVehicle(screen)
    if preview ~= nil then
        ADS_PartsDialog.showForShop(preview, ADS_PartsShop.createModelTarget(screen.storeItem))
    end
end

local function ensureShopPartsButton(screen)
    if screen.adsPartsButton ~= nil or screen.buyButton == nil or screen.buyButton.parent == nil then
        return screen.adsPartsButton
    end
    local button = screen.buyButton:clone(screen.buyButton.parent)
    button:applyProfile(SHOP_PARTS_BUTTON_PROFILE)
    button:setText(g_i18n:getText("ads_parts_button"))
    button.name = "adsPartsButton"
    screen.onClickAdsParts = function()
        onClickShopParts(screen)
    end
    button.onClickCallback = screen.onClickAdsParts
    screen.adsPartsButton = button
    return button
end

function M.updateShopPartsButton(screen)
    local button = ensureShopPartsButton(screen)
    if button == nil then
        return
    end
    local available = isADSVehicle(screen.vehicle) or getShopPreviewVehicle(screen) ~= nil
    button:setVisible(available)
    button:setDisabled(not available)
    if screen.buttonsPanel ~= nil then
        screen.buttonsPanel:invalidateLayout()
    end
end

local function getDailyPreview(screen)
    local previews = screen.previewVehicles
    if type(previews) ~= "table" or #previews ~= 1 then return end
    local vehicle = previews[1]
    if vehicle.i3dMappings and vehicle.i3dMappings.dailyServiceStation ~= nil and vehicle.size then
        return vehicle
    end
end

function M.onShopPreviewLoaded(screen)
    if ADS_DailyShutters ~= nil then ADS_DailyShutters.orderGuardPaint(screen) end
    local vehicle = getDailyPreview(screen)
    if vehicle and type(screen.focusY) == "number" and (vehicle.size.height or 0) > 0 then
        screen.focusY = vehicle.size.height * 0.5
    end
end

-- The shop rebuilds its orbit every frame. Keep the native framing offset
-- in camera space, but orbit the box centre instead of moving the front axle
-- after each reload (which produces a one-frame motion trail).
local function centerDailyShopCamera(screen)
    local vehicle = getDailyPreview(screen)
    local orbit = screen.rotateNode
    if not vehicle or not orbit or orbit == 0 or not vehicle.rootNode then return end
    local size = vehicle.size
    local x, _, z = localToWorld(vehicle.rootNode, size.widthOffset or 0, 0, size.lengthOffset or 0)
    local _, y = getWorldTranslation(orbit)
    local factor = ShopConfigScreen.CAMERA_MIN_DISTANCE_TO_X_OFFSET_FACTOR
    if factor and screen.previewVehicleSize and screen.cameraDistance and (screen.cameraMinDistance or 0) > 0 then
        local shift = screen.previewVehicleSize * factor * g_screenAspectRatio * screen.cameraDistance / screen.cameraMinDistance
        local dx, _, dz = localDirectionToWorld(orbit, shift, 0, 0)
        x, z = x + dx, z + dz
    end
    setWorldTranslation(orbit, x, y, z)
end

function M.processAttributeData(self, storeItem, vehicle, saleItem)
    if vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem ~= nil or isADSMaintainedVehicle(vehicle)) then
        self.adsPartsPreviewVehicle = vehicle
        M.updateShopPartsButton(self)
    end
    if isADSMaintainedVehicle(vehicle) then
        local reliabilityItemElement = self.attributeItem:clone(self.attributesLayout)
        local reliabilityIconElement = reliabilityItemElement:getDescendantByName("icon")
        local reliabilityTextElement = reliabilityItemElement:getDescendantByName("text")

        local rel, mel = AdvancedDamageSystem.getBrandReliability(vehicle, nil)
        reliabilityIconElement:applyProfile("shopConfigAttributeIconReliability")
        reliabilityTextElement:setText(ADS_Utils.formatReliability(rel))
        self.attributesLayout:invalidateLayout()

        local maintainabilityItemElement = self.attributeItem:clone(self.attributesLayout)
        local maintainabilityIconElement = maintainabilityItemElement:getDescendantByName("icon")
        local maintainabilityTextElement = maintainabilityItemElement:getDescendantByName("text")

        maintainabilityIconElement:applyProfile("shopConfigAttributeIconMaintainability")
        maintainabilityTextElement:setText(ADS_Utils.formatMaintainability(mel))
        self.attributesLayout:invalidateLayout()
    end
end

function M.setStatusBarValue(screenInstance, superFunc, bar, value)
    -- Other mods (e.g. Shared Market) call WorkshopScreen.setStatusBarValue with their
    -- own screen as self, which has no vehicle list: keep the vanilla bar there.
    if type(screenInstance) ~= "table" or type(screenInstance.vehicles) ~= "table" then
        return superFunc(screenInstance, bar, value)
    end
    local vehicle = nil

    for _, v in pairs(screenInstance.vehicles) do
        if v ~= nil and v.getDamageAmount ~= nil and v:getDamageAmount() == 1 - value then
            vehicle = v
        end
    end

    if isADSMaintainedVehicle(vehicle) and vehicle.getLastInspectedCondition ~= nil then
        local condition, isCompleteInspection = vehicle:getLastInspectedCondition()
        if isCompleteInspection then
            value = math.clamp(condition or 0, 0, 1)
        elseif condition == nil or condition > 0.8 then
            value = 1.0
        elseif condition > 0.6 then
            value = 0.75
        elseif condition > 0.4 then
            value = 0.5
        elseif condition > 0.2 then
            value = 0.25
        else
            value = 0.0
        end
    end
    superFunc(screenInstance, bar, value)
end

function M.populateCellForItemInSection(self, superFunc, list, section, index, cell)
    if list.id == 'vehiclesList' then
        local vehicle = self.vehicles[index].vehicle
        if ADS_Maintenance.getVehicleSpec(vehicle) ~= nil and not vehicle:getIsADSExcluded() then
            superFunc(self, list, section, index, cell)
            local condition, isCompleteInspection = vehicle:getLastInspectedCondition()
            cell:getAttribute("damage"):setText(ADS_Utils.formatCondition(condition, isCompleteInspection))
            if condition ~= nil then
                cell:getAttribute("damage"):setTextColor(ADS_Utils.getValueColor(condition, 0.8, 0.6, 0.4, 0.2, false))
            else
                cell:getAttribute("damage"):setTextColor(0.65, 0.65, 0.65, 1)
            end
        else
            superFunc(self, list, section, index, cell)
        end
    else
        superFunc(self, list, section, index, cell)
    end
end

-- ==========================================================
--                         USED EQUIPMENT YARDS INTEGRATION
-- ==========================================================

function M:onUEYRollItem(superFunc, ...)
    local item = superFunc(self, ...)
    if item == nil then
        return nil
    end

    item.adsNewListing = true
    if self.config ~= nil
            and self.config.quality == M.UEY_AGE_RELATED_QUALITY
            and AdvancedDamageSystem.applyUEYAgeRelatedProfile ~= nil then
        AdvancedDamageSystem.applyUEYAgeRelatedProfile(self, item)
    end
    return item
end

function M:onUEYPopulateOptions()
    local ueyEnvironment = type(FS25_UsedEquipmentYards) == "table" and FS25_UsedEquipmentYards or nil
    local dialogClass = ueyEnvironment ~= nil and ueyEnvironment.YardConfigDialog or nil
    local ueyI18n = ueyEnvironment ~= nil and ueyEnvironment.g_i18n or nil
    if dialogClass == nil or ueyI18n == nil or self.qualityOption == nil then
        return
    end

    local qualityTexts = {}
    for _, qualityId in ipairs(dialogClass.QUALITY_OPTIONS or {}) do
        if qualityId == M.UEY_AGE_RELATED_QUALITY then
            qualityTexts[#qualityTexts + 1] = g_i18n:getText("ads_uey_quality_age_related")
        else
            qualityTexts[#qualityTexts + 1] = ueyI18n:getText("uey_config_quality_" .. qualityId)
        end
    end
    self.qualityOption:setTexts(qualityTexts)

    local qualityState = 1
    for index, qualityId in ipairs(dialogClass.QUALITY_OPTIONS or {}) do
        if self.config ~= nil and qualityId == self.config.quality then
            qualityState = index
            break
        end
    end
    self.qualityOption:setState(qualityState)
end

function M:tryInstallUEYAgeRelatedProfileUI()
    if self.ueyAgeRelatedProfileUIInstalled then
        return true
    end

    if g_modIsLoaded == nil or g_modIsLoaded["FS25_UsedEquipmentYards"] ~= true then
        return false
    end

    local ueyEnvironment = type(FS25_UsedEquipmentYards) == "table" and FS25_UsedEquipmentYards or nil
    local dialogClass = ueyEnvironment ~= nil and ueyEnvironment.YardConfigDialog or nil
    if type(dialogClass) ~= "table"
            or type(dialogClass.QUALITY_OPTIONS) ~= "table"
            or type(dialogClass.populateOptions) ~= "function" then
        return false
    end

    local optionExists = false
    for _, qualityId in ipairs(dialogClass.QUALITY_OPTIONS) do
        if qualityId == M.UEY_AGE_RELATED_QUALITY then
            optionExists = true
            break
        end
    end
    if not optionExists then
        dialogClass.QUALITY_OPTIONS[#dialogClass.QUALITY_OPTIONS + 1] = M.UEY_AGE_RELATED_QUALITY
    end

    dialogClass.populateOptions = Utils.appendedFunction(
        dialogClass.populateOptions,
        M.onUEYPopulateOptions
    )
    self.ueyAgeRelatedProfileUIInstalled = true
    log_dbg("UEY age-related quality option installed")
    return true
end

function M:onUEYVehicleLoaded(loadedVehicles, loadState, args)
    local item = args ~= nil and args.item or nil
    local vehicle = item ~= nil and item.vehicle or nil
    if vehicle ~= nil and AdvancedDamageSystem.initializeUEYItem ~= nil then
        AdvancedDamageSystem.initializeUEYItem(vehicle, item)
    end
end

function M:onUEYInventorySpawned()
    if self.items == nil or AdvancedDamageSystem.initializeUEYItem == nil then
        return
    end

    for _, item in ipairs(self.items) do
        if item.vehicle ~= nil then
            AdvancedDamageSystem.initializeUEYItem(item.vehicle, item)
        end
    end
end

function M:onUEYPlayerHUDUpdate(dt)
    if Platform == nil
            or Platform.playerInfo == nil
            or not Platform.playerInfo.showVehicleInfo
            or not self.isVehicle
            or self.object == nil then
        return
    end

    local vehicle = self.object
    local spec = isADSMaintainedVehicle(vehicle)
        and ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec ~= nil
        and ADS_Maintenance.getVehicleSpec(vehicle) or nil
    local item = AdvancedDamageSystem.getUEYItem(vehicle)
    if spec == nil or item == nil then
        return
    end

    local box = self.objectBox
    if box == nil then
        return
    end

    local ueyEnvironment = type(FS25_UsedEquipmentYards) == "table" and FS25_UsedEquipmentYards or nil
    local ueyI18n = ueyEnvironment ~= nil and ueyEnvironment.g_i18n or nil
    if ueyI18n == nil then
        return
    end

    local conditionLevel = vehicle.getConditionLevel ~= nil
        and vehicle:getConditionLevel()
        or spec.conditionLevel
    local conditionText = ADS_Utils.formatCondition(
        math.clamp(tonumber(conditionLevel) or 1, 0.0, 1),
        false
    )

    box:clear()
    box:setTitle(vehicle:getFullName())
    box:addLine(ueyI18n:getText("uey_hud_forSale"), ueyI18n:formatMoney(item.price))

    local storeItem = g_storeManager:getItemByXMLFilename(item.xmlFilename)
    local productionYear = nil
    if storeItem ~= nil then
        pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
        productionYear = storeItem.specs ~= nil and tonumber(storeItem.specs.year) or nil
    end
    if storeItem ~= nil and storeItem.categoryNames ~= nil and storeItem.categoryNames[1] ~= nil then
        local category = g_storeManager.categoryByName[storeItem.categoryNames[1]]
        if category ~= nil then
            box:addLine(ueyI18n:getText("uey_hud_category"), category.title)
        end
    end

    local wearPercent = (tonumber(item.wear) or 0) * 100
    local hours = (tonumber(item.operatingTime) or 0) / 3600000
    if productionYear ~= nil and productionYear == productionYear then
        box:addLine(g_i18n:getText("ads_uey_year"), tostring(math.floor(productionYear + 0.5)))
    end
    box:addLine(g_i18n:getText("ads_ws_label_condition"), conditionText)
    box:addLine(ueyI18n:getText("uey_hud_wear"), ("%.2f %%"):format(wearPercent))
    box:addLine(ueyI18n:getText("uey_hud_hours"), ("%.2f"):format(hours))
    box:showNextFrame()
end

function M:tryInstallUEYInfoPanelCompatibility()
    if self.ueyInfoPanelInstalled then
        return true
    end

    if g_modIsLoaded == nil or g_modIsLoaded["FS25_UsedEquipmentYards"] ~= true then
        return false
    end

    if type(PlayerHUDUpdater) ~= "table" or type(PlayerHUDUpdater.update) ~= "function" then
        return false
    end

    PlayerHUDUpdater.update = Utils.appendedFunction(
        PlayerHUDUpdater.update,
        M.onUEYPlayerHUDUpdate
    )
    self.ueyInfoPanelInstalled = true
    log_dbg("UEY info-panel hook installed")
    return true
end

function M:tryInstallUEYCompatibility()
    if self.ueyCompatibilityInstalled then
        return true
    end

    if g_modIsLoaded == nil or g_modIsLoaded["FS25_UsedEquipmentYards"] ~= true then
        return false
    end

    local ueyEnvironment = type(FS25_UsedEquipmentYards) == "table" and FS25_UsedEquipmentYards or nil
    local yardInventoryClass = ueyEnvironment ~= nil and ueyEnvironment.YardInventory or nil
    local failureReason = nil
    if ueyEnvironment == nil then
        failureReason = "mod environment is unavailable"
    elseif type(yardInventoryClass) ~= "table" then
        failureReason = "YardInventory is unavailable in the UEY environment"
    elseif type(yardInventoryClass.onVehicleLoaded) ~= "function" then
        failureReason = "YardInventory.onVehicleLoaded is unavailable"
    elseif type(yardInventoryClass.spawn) ~= "function" then
        failureReason = "YardInventory.spawn is unavailable"
    elseif type(yardInventoryClass.rollItem) ~= "function" then
        failureReason = "YardInventory.rollItem is unavailable"
    end

    if failureReason ~= nil then
        if self.ueyCompatibilityLastFailure ~= failureReason then
            self.ueyCompatibilityLastFailure = failureReason
            log_dbg("UEY compatibility hooks not installed:", failureReason)
        end
        return false
    end

    yardInventoryClass.onVehicleLoaded = Utils.appendedFunction(
        yardInventoryClass.onVehicleLoaded,
        M.onUEYVehicleLoaded
    )
    yardInventoryClass.spawn = Utils.appendedFunction(
        yardInventoryClass.spawn,
        M.onUEYInventorySpawned
    )
    yardInventoryClass.rollItem = Utils.overwrittenFunction(
        yardInventoryClass.rollItem,
        M.onUEYRollItem
    )
    if ADS_UsedVehicles ~= nil and not ADS_UsedVehicles.installUEYPlayerSalePricing(ueyEnvironment) then
        log_dbg("UEY player sale appraisal hooks are unavailable")
    end
    self.ueyCompatibilityInstalled = true
    self.ueyCompatibilityLastFailure = nil
    log_dbg("UEY compatibility hooks installed")
    return true
end

-- ==========================================================
--                         REDTAPE INTEGRATION
-- ==========================================================

function M.onRedTapeVehicleLoaded(scheme, vehicles, vehicleLoadState, loadingInfo)
    if vehicleLoadState ~= VehicleLoadingState.OK
            or vehicles == nil
            or AdvancedDamageSystem.initializeRedTapeVehicle == nil
            or g_currentMission == nil
            or not g_currentMission:getIsServer() then
        return
    end

    for _, vehicle in pairs(vehicles) do
        if vehicle ~= nil
                and isADSMaintainedVehicle(vehicle) then
            AdvancedDamageSystem.initializeRedTapeVehicle(vehicle, scheme, false)
        end
    end
end

function M:tryInstallRedTapeCompatibility()
    if self.redTapeCompatibilityInstalled then
        return true
    end

    if g_modIsLoaded == nil or g_modIsLoaded["FS25_RedTape"] ~= true then
        return false
    end

    local redTapeEnvironment = type(FS25_RedTape) == "table" and FS25_RedTape or nil
    local schemeClass = redTapeEnvironment ~= nil and redTapeEnvironment.RTScheme or nil
    local failureReason = nil
    if redTapeEnvironment == nil then
        failureReason = "mod environment is unavailable"
    elseif type(schemeClass) ~= "table" then
        failureReason = "RTScheme is unavailable in the RedTape environment"
    elseif type(schemeClass.onSpawnedVehicle) ~= "function" then
        failureReason = "RTScheme.onSpawnedVehicle is unavailable"
    end

    if failureReason ~= nil then
        if self.redTapeCompatibilityLastFailure ~= failureReason then
            self.redTapeCompatibilityLastFailure = failureReason
            log_dbg("RedTape compatibility hook not installed:", failureReason)
        end
        return false
    end

    schemeClass.onSpawnedVehicle = Utils.appendedFunction(
        schemeClass.onSpawnedVehicle,
        M.onRedTapeVehicleLoaded
    )
    self.redTapeCompatibilityInstalled = true
    self.redTapeCompatibilityLastFailure = nil
    log_dbg("RedTape compatibility hook installed")
    return true
end

function M:syncActiveRedTapeVehicles(dt)
    if g_currentMission == nil
            or not g_currentMission:getIsServer()
            or type(g_currentMission.RedTape) ~= "table"
            or AdvancedDamageSystem.initializeRedTapeVehicle == nil then
        return
    end

    self.redTapeCompatibilityTimer = (tonumber(self.redTapeCompatibilityTimer) or 0) + (tonumber(dt) or 0)
    if self.redTapeCompatibilityTimer < 1000 then
        return
    end
    self.redTapeCompatibilityTimer = self.redTapeCompatibilityTimer % 1000

    local schemeSystem = g_currentMission.RedTape.SchemeSystem
    if type(schemeSystem) ~= "table" or type(schemeSystem.activeSchemesByFarm) ~= "table" then
        return
    end

    for _, schemes in pairs(schemeSystem.activeSchemesByFarm) do
        for _, scheme in pairs(schemes or {}) do
            for _, vehicle in pairs(scheme.vehicles or {}) do
                local spec = isADSMaintainedVehicle(vehicle)
                    and ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec ~= nil
                    and ADS_Maintenance.getVehicleSpec(vehicle) or nil
                if spec ~= nil and spec.redTapeInitialized ~= true then
                    AdvancedDamageSystem.initializeRedTapeVehicle(vehicle, scheme, true)
                end
            end
        end
    end
end

-- ==========================================================
--                         WORKSHOP AVAILABILITY
-- ==========================================================

function M:evaluateWorkshopState()
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment == nil then
        return self.isWorkshopOpen
    end
    -- The notification state follows the dealer working hours only; the 24/7
    -- settings of a type are honored by ADS_Workshop.isOpen instead. The hours
    -- come from the resolved DEALER context, so schedule modifiers apply.
    return ADS_Workshop.isInWorkingHours(AdvancedDamageSystem.WORKSHOP.DEALER)
end

function M:isWorkshopTypeOpen(workshopType, vehicle)
    -- Thin compatibility delegate; the synchronized ADS_Main.isWorkshopOpen
    -- flag only drives the dealer hours notification.
    return ADS_Workshop.isOpen(ADS_Workshop.resolveContext(workshopType, vehicle))
end

function M:applyWorkshopState(isWorkshopOpen, forceNotify, synchronize)
    if not forceNotify and isWorkshopOpen == self.isWorkshopOpen then
        return false
    end

    self.isWorkshopOpen = isWorkshopOpen
    if synchronize and g_currentMission:getIsServer() then
        ADS_WorkshopChangeStatusEvent.send(self.isWorkshopOpen)
    end
    g_messageCenter:publish(MessageType.ADS_WORKSHOP_CHANGE_STATUS, self.isWorkshopOpen)
    return true
end

function M:forceWorkshopUpdate(forceNotify)
    self:applyWorkshopState(self:evaluateWorkshopState(), forceNotify, true)
end

local function updateWorkshopAvailability(dt)
    local needsInitialCheck = workshopUpdateElapsed == nil
    local elapsed = (workshopUpdateElapsed or 0) + dt
    local interval = ADS_Config.MAIN.UPDATE_DELAY
    if not needsInitialCheck and elapsed < interval then
        workshopUpdateElapsed = elapsed
        return
    end

    -- One check per frame; carry the remainder instead of catching up repeatedly.
    if elapsed >= interval then
        elapsed = elapsed % interval
    end
    workshopUpdateElapsed = elapsed
    M:forceWorkshopUpdate()
    if ADS_Evacuation ~= nil then ADS_Evacuation.processServer() end
end

-- ==========================================================
--                         CORE UPDATE
-- ==========================================================

function M:update(dt)
    local setup = g_currentMission ~= nil and g_currentMission.adsInitialSetup or nil
    if setup ~= nil and setup.dedicated then ADS_InitialSetupEvent.updateServer(setup, dt) end
    ADS_Canisters.updateFillTypeWarning()
    if g_client ~= nil and ADS_FieldServiceSkid ~= nil then
        ADS_FieldServiceSkid.updateDriverAction()
        ADS_FieldServiceSkid.updateHolderEquip()
    end
    if ADS_DieselGenerator ~= nil then
        if g_server ~= nil then ADS_DieselGenerator.updateServer(dt) end
        if g_client ~= nil then ADS_DieselGenerator.updateClient(dt) end
    end
    if ADS_PowerOutlet ~= nil then
        ADS_PowerOutlet.update(dt)
        if g_client ~= nil and not ADS_Utils.isHeadlessServer() then ADS_PowerOutletView.update(dt) end
    end
    if ADS_MainsCord ~= nil and ADS_PowerOutlet ~= nil then ADS_MainsCord.update(dt) end
    ADS_Cables.update(dt)
    ADS_Canisters.updatePendingParkStates(dt)
    ADS_VehicleToolBox.update(dt)
    ADS_DrumPump.update(dt)
    ADS_DrumPlacement.update()
    if ADS_HeaterDelivery ~= nil then ADS_HeaterDelivery.update() end
    if ADS_WasteOilDelivery ~= nil then ADS_WasteOilDelivery.update() end
    if ADS_WasteOilGenerator ~= nil then ADS_WasteOilGenerator.update(dt) end
    if ADS_WallMount ~= nil then ADS_WallMount.update(dt) end
    if ADS_InstallationBox ~= nil then ADS_InstallationBox.updatePlacement() end
    if ADS_ElectricityMeter ~= nil then ADS_ElectricityMeter.update(dt) end
    ADS_DrumBung.update(dt)
    -- Workshop state changes of the previous frame travel as one batch.
    if ADS_WorkshopState ~= nil then
        ADS_WorkshopState.flushPendingSync()
    end

    if not self.redTapeCompatibilityInstalled then
        self:tryInstallRedTapeCompatibility()
    end
    if self.redTapeCompatibilityInstalled then
        self:syncActiveRedTapeVehicles(dt)
    end
    if not self.ueyCompatibilityInstalled then
        self:tryInstallUEYCompatibility()
    end
    if not self.ueyInfoPanelInstalled then
        self:tryInstallUEYInfoPanelCompatibility()
    end
    if not self.ueyAgeRelatedProfileUIInstalled then
        self:tryInstallUEYAgeRelatedProfileUI()
    end
    ADS_Compat.tryInstallAll()

    if g_currentMission ~= nil and g_currentMission.getIsClient ~= nil and g_currentMission:getIsClient() then
        if not self.shopMenuPageInstalled then
            self:tryRegisterShopMenuPage()
        end
    end

    updateWorkshopAvailability(dt)

    -- Self-service work of the local player: conditions and progress.
    if g_client ~= nil and ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.updateClient ~= nil then
        ADS_PlayerWorkshop.updateClient(dt)
    end
    if g_server ~= nil and ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.updateServer ~= nil then
        ADS_PlayerWorkshop.updateServer(dt)
    end
    if g_server ~= nil then ADS_FieldDrain.updateServer(dt) end
    if g_client ~= nil then
        ADS_FieldDrain.updateClient(dt)
        ADS_FieldFilters.updateClient()
    end
    if g_server ~= nil then ADS_FieldFilters.updateServer() end
    if g_server ~= nil then ADS_Canisters.updateGroundRescueServer(dt) end
    if g_server ~= nil then
        -- Sample air temperature even if every battery is on a native shelf.
        ADS_Electrical.updateStorageWeather(dt)
        ADS_ConsumablePack.updateStoredBatteries(dt)
    end

    if not g_currentMission:getIsServer() or self.numVehicles == 0 then
        self.previousKey = nil
        updateOpenWorkshopDialog()
        return
    end

    self.updateAlphaTimer = self.updateAlphaTimer + dt

    local timePerVehicle = ADS_Config.MAIN.UPDATE_DELAY / self.numVehicles
    local vehiclesToUpdate = math.floor(self.updateAlphaTimer / timePerVehicle)

    if vehiclesToUpdate < 1 then
        updateOpenWorkshopDialog()
        return
    end

    local minVehicles = tonumber(ADS_Config.MAIN.MIN_VEHICLES_PER_FRAME) or 4
    local divisor = math.max(tonumber(ADS_Config.MAIN.FRAME_VEHICLE_DIVISOR) or 8, 1)
    local maxVehiclesPerFrame = math.max(minVehicles, math.ceil(self.numVehicles / divisor))
    if vehiclesToUpdate > maxVehiclesPerFrame then
        vehiclesToUpdate = maxVehiclesPerFrame
    end

    for i = 1, vehiclesToUpdate do
        local vehicle = nil
        self.previousKey, vehicle = next(self.vehicles, self.previousKey)

        if self.previousKey == nil and self.numVehicles > 0 then
            self.previousKey, vehicle = next(self.vehicles)
        end

        -- Excluded implements skip simulation, but a client may have missed
        -- the exclusion itself or the last sound stop.
        local implementSpec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
        if implementSpec ~= nil and implementSpec.adsNextRepeatAt ~= nil and vehicle.isServer then
            ADS_Utils.raiseDueRepeats(vehicle, implementSpec)
        end
        if implementSpec ~= nil
                and (ADS_ImplementState.isTractorFrontLoader(vehicle)
                    or not (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()
                        or vehicle:getIsADSImplementExcluded())) then
            AdvancedDamageSystemImplement.updateScheduledSimulation(vehicle, ADS_Config.MAIN.UPDATE_DELAY)
        elseif vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded() then
            local spec = vehicle.spec_AdvancedDamageSystem
            if ADS_RoomHeating and (ADS_RoomHeating.active or spec.pendingRoomLoad
                    or (not spec.adsUpdateSchedule and ADS_WallHeater and next(ADS_WallHeater.restoring))) then
                ADS_RoomHeating.updateVehicle(vehicle)
            end
            AdvancedDamageSystem.updateScheduledSimulation(vehicle, ADS_Config.MAIN.UPDATE_DELAY)

            local now = g_currentMission ~= nil and g_currentMission.time or nil
            local metaElapsed = ADS_Config.MAIN.UPDATE_DELAY
            if now ~= nil and spec.lastMetaSampleTime ~= nil and now >= spec.lastMetaSampleTime then
                metaElapsed = now - spec.lastMetaSampleTime
            end
            spec.lastMetaSampleTime = now
            spec.metaUpdateTimer = spec.metaUpdateTimer + metaElapsed
            local metaDelay = math.max(tonumber(ADS_Config.MAIN.META_UPDATE_DELAY) or 1, 1)
            if spec.metaUpdateTimer > metaDelay then

                if g_currentMission ~= nil and g_currentMission.environment ~= nil and g_currentMission.environment.weather ~= nil then
                    M.currentWeather = g_currentMission.environment.weather:getCurrentWeatherType()
                    if M.currentWeather == WeatherType.RAIN then
                        M.currentWeatherFactor = ADS_Config.MAIN.RAIN_FACTOR or 1.0
                    elseif M.currentWeather == WeatherType.SNOW then
                        M.currentWeatherFactor = ADS_Config.MAIN.SNOW_FACTOR or 1.0
                    elseif M.currentWeather == WeatherType.HAIL then
                        M.currentWeatherFactor = ADS_Config.MAIN.HALL_FACTOR or 1.0
                    else
                        M.currentWeatherFactor = 1.0
                    end
                end

                spec.isUnderRoof = vehicle:isUnderRoof()

                spec.metaUpdateTimer = spec.metaUpdateTimer % metaDelay
            end
        end
    end
    self.updateAlphaTimer = math.min(
        self.updateAlphaTimer - vehiclesToUpdate * timePerVehicle,
        ADS_Config.MAIN.UPDATE_DELAY
    )
    updateOpenWorkshopDialog()
end

-- ==========================================================
--                         MAP LIFECYCLE
-- ==========================================================

function M:loadMap()
    workshopUpdateElapsed = nil
    if not ADS_ObjectStorage.installHooks() then
        Logging.error("[ADS] Native item storage integration is unavailable")
    end
    log_dbg("loadMap() called")
    self:tryInstallUEYCompatibility()
    ADS_Compat.tryInstallAll()
    M.loadGuiProfiles()
    ADS_SettingsPage.reset()
    self.shopMenuPageInstalled = false
    self.shopMenuFrame = nil
    ADS_Config.loadFromXMLFile()
    ADS_Config.loadHudSettings()
    ADS_Config.loadTutorialSettings()
    ADS_UsedVehicles.beginInitialSetup()
    if ADS_Workshop ~= nil and ADS_Workshop.attachMessageCenter ~= nil then
        ADS_Workshop.attachMessageCenter()
    end
    if ADS_Electricity ~= nil then
        ADS_Electricity.loadMap()
        if g_server ~= nil then
            g_messageCenter:subscribe(MessageType.DAY_CHANGED, ADS_Electricity.onCalendarChanged, ADS_Electricity)
            g_messageCenter:subscribe(MessageType.PERIOD_CHANGED, ADS_Electricity.onCalendarChanged, ADS_Electricity)
            if MessageType.FARM_DELETED ~= nil then
                g_messageCenter:subscribe(MessageType.FARM_DELETED, ADS_Electricity.onFarmDeleted, ADS_Electricity)
            end
        elseif ADS_ElectricitySyncEvent ~= nil then
            g_messageCenter:subscribe(MessageType.PLAYER_FARM_CHANGED, ADS_ElectricitySyncEvent.onPlayerFarmChanged, ADS_ElectricitySyncEvent)
            g_messageCenter:subscribe(MessageType.PERIOD_CHANGED, ADS_ElectricitySyncEvent.invalidateReading, ADS_ElectricitySyncEvent)
        end
    end
    self:tryRegisterShopMenuPage()
    if ADS_Canisters ~= nil and ADS_Canisters.exposeGlobalTexts ~= nil then
        ADS_Canisters.exposeGlobalTexts()
    end
end

function M:deleteMap()
    if ADS_InitialSetupEvent ~= nil then ADS_InitialSetupEvent.detach() end
    if g_currentMission ~= nil then
        g_currentMission.adsInitialSetup, g_currentMission.adsWelcomeOffer, g_currentMission.adsSetupWasPending = nil, nil, nil
        g_currentMission.adsSetupAwaitingSave, g_currentMission.adsSetupReplayRequired = nil, nil
    end
    if ADS_PointEditor ~= nil then ADS_PointEditor.close() end
    M.vehicles = {}
    M.numVehicles = 0
    M.previousKey = nil
    M.updateAlphaTimer = 0
    ADS_Canisters.resetFillTypeAvailability()
    if ADS_Evacuation ~= nil then ADS_Evacuation.reset() end
    ADS_UsedFluids.reset()
    if ADS_WallMount ~= nil then ADS_WallMount.reset() end
    ADS_ServicePointHud.delete()
    ADS_FieldDrain.reset()
    ADS_FieldFilters.reset()
    ADS_Config.unloadTutorialSettings()
    if M.hud ~= nil then
        M.hud:releasePreheatLamp()
        M.hud:releaseDashboardInstruments()
        M.hud:releaseGunControls()
    end
    M.hud = nil
    workshopUpdateElapsed = nil
    if ADS_Workshop ~= nil and ADS_Workshop.detachMessageCenter ~= nil then
        ADS_Workshop.detachMessageCenter()
    end
    if ADS_ServicePartnersDialog ~= nil then ADS_ServicePartnersDialog.reset() end
    if ADS_WorkshopState ~= nil then ADS_WorkshopState.reset() end
    if ADS_Electricity ~= nil then
        if g_messageCenter ~= nil and g_server ~= nil then
            g_messageCenter:unsubscribe(MessageType.DAY_CHANGED, ADS_Electricity)
            g_messageCenter:unsubscribe(MessageType.PERIOD_CHANGED, ADS_Electricity)
            if MessageType.FARM_DELETED ~= nil then
                g_messageCenter:unsubscribe(MessageType.FARM_DELETED, ADS_Electricity)
            end
        elseif g_messageCenter ~= nil and ADS_ElectricitySyncEvent ~= nil then
            g_messageCenter:unsubscribe(MessageType.PLAYER_FARM_CHANGED, ADS_ElectricitySyncEvent)
            g_messageCenter:unsubscribe(MessageType.PERIOD_CHANGED, ADS_ElectricitySyncEvent)
        end
        ADS_Electricity.reset()
    end
    if ADS_Audio ~= nil and ADS_Audio.releaseGlobalSamples ~= nil then
        ADS_Audio.releaseGlobalSamples()
        M.samples = nil
    end
    self.shopMenuPageInstalled = false
    self.shopMenuFrame = nil
    M.guiProfilesLoaded = nil
    ADS_Config._loaded = nil
    ADS_SettingsPage.reset()
    ADS_Canisters.releaseAssets()
    ADS_Canisters.resetPendingParkStates()
    if ADS_PowerOutletView ~= nil then ADS_PowerOutletView.clear() end
    if ADS_ElectricityMeter ~= nil then ADS_ElectricityMeter.clear() end
    ADS_Cables.deleteAll()
    ADS_DrumPump.reset()
    ADS_DrumPlacement.reset()
    if ADS_HeaterDelivery ~= nil then ADS_HeaterDelivery.reset() end
    if ADS_WasteOilDelivery ~= nil then ADS_WasteOilDelivery.reset() end
    if ADS_WasteOilGenerator ~= nil then ADS_WasteOilGenerator.clear() end
    if ADS_InstallationBox ~= nil then ADS_InstallationBox.cancel() end
    ADS_DrumBung.reset()
    ADS_VehicleToolBox.reset()
end

-- ==========================================================
--                         BOOTSTRAP
-- ==========================================================

local function registerShopSpecTypes()
    g_storeManager:addSpecType(
        "reliability",
        "shopListAttributeIconReliability",
        nil,
        getReliability,
        StoreSpecies.VEHICLE
    )
    g_storeManager:addSpecType(
        "maintainability",
        "shopListAttributeIconMaintainability",
        nil,
        getMaintainability,
        StoreSpecies.VEHICLE
    )
end

local function installHooks()
    if ADS_Electricity then
        ADS_Electricity.registerFinanceStat()
        -- Charge before the native farm finances move into history. Calendar
        -- events cover game versions with a different archive entry point.
        if FarmStats and FarmStats.archiveFinances then
            FarmStats.archiveFinances = Utils.prependedFunction(FarmStats.archiveFinances, ADS_Electricity.onCalendarChanged)
        elseif Farm and Farm.periodChanged then
            Farm.periodChanged = Utils.prependedFunction(Farm.periodChanged, ADS_Electricity.onCalendarChanged)
        end
        FSBaseMission.saveSavegame = Utils.prependedFunction(FSBaseMission.saveSavegame, ADS_Electricity.prepareSave)
    end
    FSBaseMission.onStartMission = Utils.prependedFunction(
        FSBaseMission.onStartMission,
        M.onStartMission
    )
    FSBaseMission.saveSavegame = Utils.appendedFunction(
        FSBaseMission.saveSavegame,
        function()
            ADS_Config.saveToXMLFile(true)
            if ADS_Electricity then ADS_Electricity.saveToXMLFile() end
            if ADS_WorkshopState ~= nil then
                ADS_WorkshopState.saveToXMLFile()
            end
            ADS_VehicleSetup.saveToXMLFile()
            ADS_ServicePointOverrides.savePendingMigrations()
            ADS_Puddles.saveToXMLFile()
            ADS_RoomHeating.saveResidual()
        end
    )
    Mission00.loadMission00Finished = Utils.appendedFunction(
        Mission00.loadMission00Finished,
        function()
            log_dbg("Mission00.loadMission00Finished hook fired")
            ADS_Config.loadFromXMLFile()
            -- The save directory may not have been available in loadMap.
            local setup = g_currentMission.adsInitialSetup
            if setup ~= nil and setup.waitForPath then
                setup.waitForPath = nil
                if ADS_Config.isFirstSetup() == false or (setup.restoredFleet and not g_currentMission.adsSetupWasPending) then
                    g_currentMission.adsInitialSetup = nil
                end
            end
            if ADS_Electricity then ADS_Electricity.loadFromXMLFile() end
            ADS_VehicleSetup.loadPersistentState()
            -- The workshop state loads with the settings, before the first
            -- update tick can resolve a workshop context.
            if ADS_WorkshopState ~= nil then
                ADS_WorkshopState.loadFromXMLFile()
            end
            ADS_Puddles.loadFromXMLFile()
            ADS_RoomHeating.loadResidual()
        end
    )
    FSBaseMission.sendInitialClientState = Utils.appendedFunction(
        FSBaseMission.sendInitialClientState,
        function(_, connection)
            if g_server ~= nil then
                ADS_SettingsSyncEvent.synchronize(connection)
                ADS_InitialSetupEvent.onClientReady(connection)
                if ADS_WorkshopState ~= nil then
                    ADS_WorkshopState.synchronize(connection)
                end
                ADS_VehicleToolBox.synchronize(connection)
                ADS_VehicleSetup.synchronize(connection)
                ADS_ServicePointOverrides.synchronize(connection)
                ADS_Puddles.synchronize(connection)
            end
        end
    )
    WorkshopScreen.setVehicle = Utils.appendedFunction(
        WorkshopScreen.setVehicle,
        M.hookRepairButton
    )
    WorkshopScreen.setVehicles = Utils.overwrittenFunction(
        WorkshopScreen.setVehicles,
        M.setWorkshopVehicles
    )
    if WorkshopScreen.onClickSell ~= nil then
        WorkshopScreen.onClickSell = Utils.overwrittenFunction(WorkshopScreen.onClickSell, ADS_Leasing.onWorkshopSell)
    end
    if AttacherJoints ~= nil and AttacherJoints.attachImplementFromInfo ~= nil then
        AttacherJoints.attachImplementFromInfo = Utils.overwrittenFunction(
            AttacherJoints.attachImplementFromInfo, M.attachImplementFromInfo)
    end
    if AttacherJoints ~= nil and AttacherJoints.detachImplementByObject ~= nil then
        AttacherJoints.detachImplementByObject = Utils.overwrittenFunction(
            AttacherJoints.detachImplementByObject, M.detachImplementByObject)
    end
    if AttachableStartDetachEvent ~= nil and AttachableStartDetachEvent.run ~= nil then
        AttachableStartDetachEvent.run = Utils.overwrittenFunction(
            AttachableStartDetachEvent.run, M.onStartDetachEvent)
    end
    WorkshopScreen.setStatusBarValue = Utils.overwrittenFunction(
        WorkshopScreen.setStatusBarValue,
        M.setStatusBarValue
    )
    InGameMenuStatisticsFrame.populateCellForItemInSection = Utils.overwrittenFunction(
        InGameMenuStatisticsFrame.populateCellForItemInSection,
        M.populateCellForItemInSection
    )
    ShopConfigScreen.processAttributeData = Utils.appendedFunction(
        ShopConfigScreen.processAttributeData,
        M.processAttributeData
    )
    if type(ShopConfigScreen.updateConfigOptionsDisplay) == "function" then
        ShopConfigScreen.updateConfigOptionsDisplay = Utils.appendedFunction(
            ShopConfigScreen.updateConfigOptionsDisplay, function(screen, storeItem)
                if ADS_DailyShutters ~= nil then ADS_DailyShutters.orderGuardPaint(screen, storeItem) end
            end
        )
    end
    if type(ShopConfigScreen.onFinishedLoading) == "function" then
        ShopConfigScreen.onFinishedLoading = Utils.appendedFunction(
            ShopConfigScreen.onFinishedLoading, M.onShopPreviewLoaded
        )
    end
    if type(ShopConfigScreen.updateCamera) == "function" then
        ShopConfigScreen.updateCamera = Utils.appendedFunction(ShopConfigScreen.updateCamera, centerDailyShopCamera)
    elseif type(ShopConfigScreen.update) == "function" then
        ShopConfigScreen.update = Utils.appendedFunction(ShopConfigScreen.update, centerDailyShopCamera)
    end
    if ShopConfigScreen.updateButtons ~= nil then
        ShopConfigScreen.updateButtons = Utils.appendedFunction(
            ShopConfigScreen.updateButtons,
            M.updateShopPartsButton
        )
    end
    ADS_Canisters.installShopHooks()
    adsHandTools.installToolBoxColorHooks()
    ADS_ObjectStorage.installHooks()
end

M.registerHandTools()
registerShopSpecTypes()
installHooks()
M.initSpec()
initializeState()
addModEventListener(M)
