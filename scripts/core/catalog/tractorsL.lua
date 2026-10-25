-- ==========================================================
--              CATALOG: LARGE TRACTORS (tractorsL)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- Fendt 700 Vario Gen6 (718-724): variable pump 109 l/min standard, 152 and
-- 193 l/min optional; 152 is the usual specification. Rear 10360 daN, front
-- 4418 daN, 2100 rpm. Fendt states no pressure here; 200 bar is the default.
vehicles["basegame:data/vehicles/fendt/vario700/vario700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 152, ratedRpm = 2100,
            rearLiftCapacityKg = 10560, frontLiftCapacityKg = 4500
        }
    },
    references = {"api.fendt.com techdata: Fendt 700 Vario Gen6"}
}

-- John Deere 8R 410: closed-centre pressure/flow compensated pump, 227 l/min
-- standard (318 optional), 204 bar, rear hitch 9072 kg at 610 mm.
vehicles["basegame:data/vehicles/johnDeere/series8R/series8R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204,
            ratedRpm = 2100, rearLiftCapacityKg = 9072
        }
    },
    references = {"tractordata.com: John Deere 8R 410"}
}
