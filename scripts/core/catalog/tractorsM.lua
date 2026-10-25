-- ==========================================================
--              CATALOG: MEDIUM TRACTORS (tractorsM)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- Claas Arion 550 (155 hp): load sensing, 110 l/min standard (150 optional),
-- 200 bar, rear hitch 5100 kg at 610 mm.
vehicles["basegame:data/vehicles/claas/arion550/arion550.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            rearLiftCapacityKg = 5100
        }
    },
    references = {"tractordata.com: Claas Arion 550"}
}
