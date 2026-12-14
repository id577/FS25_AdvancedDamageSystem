-- ==========================================================
--                 CATALOG: SEEDERS (seeders)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Seeding fields describe the installed FS25 configuration. Drive options
-- without a definitive XML indication are model defaults editable in setup.
-- Air blower sound templates are also present on mechanical drills.
-- Seed drills, planters and vegetable planters: motorFlowLpm is the fan/metering drive that runs while the machine
-- is turned on, strokeFlowLpm the fold/lift cylinders. Manufacturers rarely publish these flows, so every value
-- is a Claude estimate from working width and drive type.
local vehicles = ADS_VehicleCatalog.vehicles

-- Horsch Avatar SD 12.25 m: hydraulic fan ~50 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/horsch/avatar1225/avatar1225.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Horsch Maestro RX: vacuum + seed fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/horsch/maestro975RX/maestro975RX.xml"] = {
    features = {
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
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

-- Versa 3 KR is a store bundle. The Kredo power harrow is a separate implement.
vehicles["basegame:data/vehicles/horsch/versa3KR/versa.xml"] = {
    features = {
        seeding = {method = "row", delivery = "gravity", meterDrive = "electric",
            fanDrive = "none", opener = "disc", preparation = "none"},
    },
    references = {"https://www.horsch.com/en/products/seeding-technology/3-point-seeding-technology/versa-kr"}
}

-- Kinze 4905 Blue Drive: electric row drives, vacuum fan ~60 l/min at ~170 bar, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/kinze/planter4900/planter4900.xml"] = {
    features = {
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 40, motorPressureBar = 170}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Great Plains Solid Stand 1500: ground-driven metering, lift ~30 l/min.
vehicles["basegame:data/vehicles/greatPlains/seeder1500/seeder1500.xml"] = {
    features = {
        seeding = {method = "row", delivery = "gravity", meterDrive = "mechanical",
            fanDrive = "none", opener = "disc", preparation = "none"},
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Amazone Citan 15001-C: fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/amazone/citan15001C/citan15001C.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kuhn Maxima 3 TI L: mechanical fan, fold/lift ~30 l/min.
vehicles["basegame:data/vehicles/kuhn/maxima3TIL/maxima3TIL.xml"] = {
    features = {
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "mechanical", opener = "disc", preparation = "none"},
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Kuhn Espro 6000 RC: fan ~40 l/min, fold/lift ~30 l/min.
vehicles["basegame:data/vehicles/kuhn/espro6000RC/espro6000RC.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "discHarrow"},
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kverneland Optima RS 9 m: mechanical fan, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/kverneland/optimaRS9m/optimaRS9m.xml"] = {
    features = {
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "mechanical", opener = "disc", preparation = "none"},
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Pöttinger Aerosem VT 5000 DD: fan ~40 l/min, lift ~30 l/min.
vehicles["basegame:data/vehicles/poettinger/aerosemVT5000DD/aerosemVT5000DD.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "powerHarrow"},
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Lemken Solitair 12 m: fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/lemken/solitair12/solitair12.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Mzuri Pro-Til 4T: fan ~35 l/min, lift ~25 l/min.
vehicles["basegame:data/vehicles/mzuri/proTil4TX/proTil4TX.xml"] = {
    features = {
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "cultivator"},
        hydraulics = {motorFlowLpm = 35, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Agromasz Aquila Drive 400: fan ~25 l/min, lift ~20 l/min.
vehicles["basegame:data/vehicles/agromasz/aquilaDrive400/aquilaDrive400.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "discHarrow"},
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Novag T-Force Plus 9.5 m: fan ~45 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/novag/tForcePlus950/tForcePlus950.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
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
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "discHarrow"},
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Unia Fenix 3000/3 seed drill: fan ~30 l/min, lift ~25 l/min.
vehicles["basegame:data/vehicles/unia/fenix3000/fenix3000.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "discHarrow"},
        hydraulics = {motorFlowLpm = 30, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Ultima 800 with hydraulic metering, seed tines and rear roller. Combined flow estimated from both drives.
vehicles["basegame:data/vehicles/koeckerling/ultima800/ultima800.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "hydraulic",
            fanDrive = "hydraulic", opener = "tine", preparation = "roller"},
    },
    references = {"https://www.koeckerling.de/en/products/seeder/ultima"}
}

-- HR 6040 RCS + BTFR 6030. Meter and fan belong to the separate front hopper.
vehicles["basegame:data/vehicles/kuhn/btfr6030/btfr6030.xml"] = {
    features = {
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "none",
            fanDrive = "none", opener = "disc", preparation = "powerHarrow"},
    },
    references = {"https://www.kuhn.com/en/crop/seed-drills/integrated-seed-drills/integrated-air-seed-drills/btf-btfr"}
}

-- Sola Velox 300/12 precision planter. Flow estimated from the fan drive.
vehicles["basegame:data/vehicles/sola/velox300_12/velox300_12.xml"] = {
    features = {
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
    },
    references = {"FS25 Velox 300/12 XML and model class"}
}
