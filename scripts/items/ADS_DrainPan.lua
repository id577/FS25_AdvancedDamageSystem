-- ==========================================================
--                        DRAIN PAN
-- ==========================================================
-- A carryable drain receiver. The shared intake handles collection and
-- overflow, and FillUnit owns the level, savegame data and multiplayer sync.
-- The dealer can empty the pan through the existing waste handover dialog.

ADS_DrainPan = ADS_DrainPan or {}
local M = ADS_DrainPan
local SPEC = "spec_" .. g_currentModName .. ".adsDrainPan"

function M.isPan(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and not vehicle.isDeleting and vehicle[SPEC] ~= nil
end

function M:onRegistered()
    local area = I3DUtil.indexToObject(self.components, "oilCatchArea", self.i3dMappings)
    local outlet = I3DUtil.indexToObject(self.components, "streamOutlet", self.i3dMappings)
    ADS_OilDrainCart.registerStreamReceiver(self, area, outlet)
    ADS_OilBarrels.register(ADS_OilBarrels.pallets, self)
end

function M:onDelete()
    ADS_OilDrainCart.unregisterStreamReceiver(self)
    ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, self)
end

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function M.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onRegistered", M)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", M)
end
