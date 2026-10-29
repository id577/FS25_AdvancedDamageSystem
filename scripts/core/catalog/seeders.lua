-- ==========================================================
--                 CATALOG: SEEDERS (seeders)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Seed drills, planters and vegetable planters: motorFlowLpm is the fan/metering drive that runs while the machine
-- is turned on, strokeFlowLpm the fold/lift cylinders. Manufacturers rarely publish these flows, so every value
-- is a Claude estimate from working width and drive type.
local vehicles = ADS_VehicleCatalog.vehicles

-- Horsch Avatar SD 12.25 m: hydraulic fan ~50 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/horsch/avatar1225/avatar1225.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Horsch Maestro RX: vacuum + seed fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/horsch/maestro975RX/maestro975RX.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Horsch Partner FT tank cart: metering fan ~45 l/min, hitch/fold ~30 l/min.
vehicles["basegame:data/vehicles/horsch/partner1600FT/partner1600FT.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Horsch Versa KR 3 m: fan ~35 l/min, fold/lift ~25 l/min.
vehicles["basegame:data/vehicles/horsch/versa3KR/versa3KR.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 35, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kinze 4905 Blue Drive: hydraulic row drives + vacuum fan ~60 l/min at ~170 bar, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/kinze/planter4900/planter4900.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 40, motorPressureBar = 170}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Great Plains Solid Stand 1500: drive/fan ~25 l/min, lift ~30 l/min.
vehicles["basegame:data/vehicles/greatPlains/seeder1500/seeder1500.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Amazone Citan 15001-C: fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/amazone/citan15001C/citan15001C.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kuhn Maxima 3 TI L: fan ~40 l/min, fold/lift ~30 l/min.
vehicles["basegame:data/vehicles/kuhn/maxima3TIL/maxima3TIL.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kuhn Espro 6000 RC: fan ~40 l/min, fold/lift ~30 l/min.
vehicles["basegame:data/vehicles/kuhn/espro6000RC/espro6000RC.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kverneland Optima RS 9 m: fan ~50 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/kverneland/optimaRS9m/optimaRS9m.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Pöttinger Aerosem VT 5000 DD: fan ~40 l/min, lift ~30 l/min.
vehicles["basegame:data/vehicles/poettinger/aerosemVT5000DD/aerosemVT5000DD.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Lemken Solitair 12 m: fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/lemken/solitair12/solitair12.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Mzuri Pro-Til 4T: fan ~35 l/min, lift ~25 l/min.
vehicles["basegame:data/vehicles/mzuri/proTil4TX/proTil4TX.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 35, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Agromasz Aquila Drive 400: fan ~25 l/min, lift ~20 l/min.
vehicles["basegame:data/vehicles/agromasz/aquilaDrive400/aquilaDrive400.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Novag T-Force Plus 9.5 m: fan ~45 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/novag/tForcePlus950/tForcePlus950.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kverneland Miniair Nova 3 m: fan ~20 l/min, lift ~20 l/min.
vehicles["basegame:data/vehicles/kverneland/miniairNova3m/miniairNova3m.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 20, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kverneland Miniair Nova 6 m: fan ~28 l/min, fold/lift ~35 l/min.
vehicles["basegame:data/vehicles/kverneland/miniairNova6m/miniairNova6m.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 28, strokeFlowLpm = 35}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Gessner two-row billet planter: conveyor/drive ~25 l/min, lift ~30 l/min.
vehicles["basegame:data/vehicles/gessner/twoRow/twoRow.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Bednar Omega OO 6000 FL trailed seeder, 3-section fold: fan ~45 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/bednar/omega6000FL/omega6000FL.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Unia Fenix 3000/3 seed drill: fan ~30 l/min, lift ~25 l/min.
vehicles["basegame:data/vehicles/unia/fenix3000/fenix3000.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 30, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}
