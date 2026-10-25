-- ==========================================================
--                 CATALOG: PLANTERS (planters)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- Horsch Maestro SV, 24-row class: vacuum fan 55 l/min + seed fan 20 l/min
-- run while working; lifting/folding needs at least 40 l/min.
vehicles["basegame:data/vehicles/horsch/maestro2450SV/maestro2450SV.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 75, strokeFlowLpm = 40}
    },
    references = {"HORSCH Maestro SV L / SX L brochure 2025 (cdn.horsch.com 14684)"}
}

-- Amazone Precea: the pressure fan needs about 28 l/min (maize, 45 mbar).
vehicles["basegame:data/vehicles/amazone/precea4500/precea4500.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 28}
    },
    references = {"top agrar: Amazone Precea test (logisch kombiniert)"}
}
