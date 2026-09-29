ADS_OwnWorkshop = ADS_OwnWorkshop or {}

local M = ADS_OwnWorkshop

-- ==========================================================
--                       OWN WORKSHOP
-- ==========================================================
--
-- The own workshop does the work itself: its type pricing bills no labor
-- (ADS_Config WORKSHOP.TYPES.OWN.pricing), so the farm pays parts,
-- materials and shop supplies only. This module tells the player on the
-- workshop type plate. The workshop upgrades will live here as well.

M.FREE_LABOR_FEATURE = "freeLabor"

ADS_Workshop.registerBadge("ownFreeLabor", {
    priority = 10,
    getBadge = function(ctx, vehicle)
        if not ADS_Workshop.hasFeature(ctx, M.FREE_LABOR_FEATURE) then
            return nil
        end
        return {
            textKey = "ads_ws_badge_own_free_labor",
            tone = ADS_Workshop.BADGE_TONES.POSITIVE
        }
    end
})
