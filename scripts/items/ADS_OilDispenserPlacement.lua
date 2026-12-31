-- ==========================================================
--                  OIL DISPENSER PLACEMENT
-- Construction uses the native placeable configuration purchase, then loads
-- the same cart and design as the vehicle shop. The native PlaceableVehicle
-- lifecycle links the preview, transfers farm ownership, and registers the
-- purchased cart. Its temporary placeable is discarded after placement.
-- ==========================================================

ADS_OilDispenserPlacement = ADS_OilDispenserPlacement or {}
local M = ADS_OilDispenserPlacement
local BATTERY_CONFIG = "adsOilDispenserBattery"

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(PlaceablePlacement, specializations)
end

function M.initSpecialization()
    g_placeableConfigurationManager:addConfigurationType(BATTERY_CONFIG, g_i18n:getText("configuration_design"), nil, PlaceableConfigurationItem)
end

M.registerOverwrittenFunctions = PlaceableVehicle.registerOverwrittenFunctions
M.onFinalizePlacement = PlaceableVehicle.onFinalizePlacement

function M.registerEventListeners(placeableType)
    SpecializationUtil.registerEventListener(placeableType, "onLoad", M)
    SpecializationUtil.registerEventListener(placeableType, "onFinalizePlacement", M)
    SpecializationUtil.registerEventListener(placeableType, "onDelete", M)
end

function M:onDelete()
    if self.spec_vehicle ~= nil then
        PlaceableVehicle.onDelete(self)
    end
end

function M:onLoad(savegame)
    local spec = {vehicles = {}, loadedVehicles = {}}
    self.spec_vehicle = spec
    local isPreview = self.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW
    if not self.isServer and not isPreview then return end

    local key = "placeable.placeableVehicle.vehicle(0)"
    local filename = self.xmlFile:getValue(key .. "#xmlFilename", nil, self.baseDirectory)
    local linkNode = self.xmlFile:getValue(key .. "#linkNode", nil, self.components, self.i3dMappings)
    if filename == nil or linkNode == nil then return end

    local vehicleData = {filename = filename, linkNode = linkNode, loadingTask = self:createLoadingTask(self)}
    spec.vehicles[1] = vehicleData
    local data = VehicleLoadingData.new()
    data:setFilename(filename)
    data:setPosition(getWorldTranslation(linkNode))
    data:setRotation(getWorldRotation(linkNode))
    data:setPropertyState(isPreview and VehiclePropertyState.SHOP_CONFIG or VehiclePropertyState.OWNED)
    data:setIsRegistered(false)

    local option = self.configurations[BATTERY_CONFIG]
    if option ~= nil then
        local saveId = ConfigurationUtil.getSaveIdByConfigId(self.configFileName, BATTERY_CONFIG, option)
        if saveId ~= nil then
            data:setConfigurations({design = ConfigurationUtil.getConfigIdBySaveId(filename, "design", saveId)})
        end
    end

    data:load(PlaceableVehicle.onFinishLoadingVehicle, self, vehicleData)
end
