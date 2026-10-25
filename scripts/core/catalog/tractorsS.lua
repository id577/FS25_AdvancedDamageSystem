-- ==========================================================
--               CATALOG: SMALL TRACTORS (tractorsS)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- Landini Rex 4 (70-102 hp). Standard tandem pump: 50 l/min for the lift and
-- valves, a separate 28 l/min steering pump. The brochure states no pressure.
vehicles["basegame:data/vehicles/landini/seriesREX4/seriesREX4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, separateSteeringPump = true,
            ratedRpm = 2200, rearLiftCapacityKg = 2700
        }
    },
    references = {"Landini Rex 4 V brochure 2017 (agromaquinaria.es)"}
}
