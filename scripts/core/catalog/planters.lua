-- ==========================================================
--                 CATALOG: PLANTERS (planters)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- Horsch Maestro SV, 24-row class: vacuum fan 55 l/min + seed fan 20 l/min
-- run while working; lifting/folding needs at least 40 l/min.
vehicles["basegame:data/vehicles/horsch/maestro2450SV/maestro2450SV.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.75, 0.44, -3.93},
            seedMeterMarker = {-1.48, 1.14, -1.56},
            seedFanMarker = {1.24, 1.05, 2.07},
            seedDistributionMarker = {3, 1.24, -3.22}
        },
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 75, strokeFlowLpm = 40}
    },
    references = {"HORSCH Maestro SV L / SX L brochure 2025 (cdn.horsch.com 14684)"}
}

-- Amazone Precea: the pressure fan needs about 28 l/min (maize, 45 mbar).
vehicles["basegame:data/vehicles/amazone/precea4500/precea4500.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {1.94, 0.39, -0.99},
            seedMeterMarker = {-1.92, 0.87, -0.86},
            seedFanMarker = {0.76, 1.34, 0.12}
        },
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 28}
    },
    references = {"top agrar: Amazone Precea test (logisch kombiniert)"}
}

-- Iseki PRJ8D diesel rice transplanter.
vehicles["basegame:data/vehicles/iseki/prj8d/prj8d.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "Iseki PRJ8 brochure: E3112 diesel and Ackermann power steering; no service-air outlet documented: https://products.iseki.co.jp/cms/upload/pdf/catalog/PRJ8.pdf",
        "Iseki E3112 service manual: centrifugal governor drives the injection-pump rack: https://www.manualslib.com/manual/3791153/Iseki-E3112.html?page=80",
    }
}
