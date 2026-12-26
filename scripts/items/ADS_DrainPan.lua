-- ==========================================================
--                        DRAIN PAN
-- ==========================================================
-- A carryable drain receiver. The shared intake handles collection and
-- overflow, and FillUnit owns the level, savegame data and multiplayer sync.
-- The surface follows the fill type, and its animation marks where the incoming stream ends.
-- The dealer can empty the pan through the existing waste handover dialog.
-- Taken into a firm grip (ADS_Canisters), it pours its contents into a
-- drum without fresh fluid through the spout (ADS_DrainPanHandTool).

ADS_DrainPan = ADS_DrainPan or {}
local M = ADS_DrainPan
local SPEC = "spec_" .. g_currentModName .. ".adsDrainPan"

function M.isPan(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and not vehicle.isDeleting and vehicle[SPEC] ~= nil
end

function M:onLoad()
    local visual = self.i3dMappings ~= nil and self.i3dMappings.visual ~= nil
        and I3DUtil.indexToObject(self.components, "visual", self.i3dMappings) or nil
    if visual ~= nil and visual ~= 0 then
        setMaterialSlotName(visual, 0, "adsDrainPanPaint")
    end
end

function M:onRegistered()
    local area = I3DUtil.indexToObject(self.components, "oilCatchArea", self.i3dMappings)
    local outlet = I3DUtil.indexToObject(self.components, "streamOutlet", self.i3dMappings)
    local surface = I3DUtil.indexToObject(self.components, "fluidSurface", self.i3dMappings)
    ADS_OilDrainCart.registerStreamReceiver(self, area, outlet, surface)
    ADS_OilBarrels.register(ADS_OilBarrels.pallets, self)
end

function M:onChangedFillType(fillUnitIndex, fillType)
    ADS_OilDrainCart.onChangedFillType(self, fillUnitIndex, fillType)
end

function M:onDelete()
    ADS_OilDrainCart.unregisterStreamReceiver(self)
    ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, self)
end

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function M.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", M)
    SpecializationUtil.registerEventListener(vehicleType, "onRegistered", M)
    SpecializationUtil.registerEventListener(vehicleType, "onChangedFillType", M)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", M)
end
