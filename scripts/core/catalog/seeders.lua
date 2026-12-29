-- ==========================================================
--                 CATALOG: SEEDERS (seeders)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Seeding fields describe the installed FS25 configuration. Drive options
-- without a definitive XML indication are model defaults editable in setup.
-- Service markers are root-local access positions in working configuration.
-- Use accessible coulters, seed tank outlet or row meter, and the accessible
-- side of the fan bay. Merged meshes use approximate service positions.
-- Air blower sound templates are also present on mechanical drills.
-- Seed drills, planters and vegetable planters: motorFlowLpm is the fan/metering drive that runs while the machine
-- is turned on, strokeFlowLpm the fold/lift cylinders. Manufacturers rarely publish these flows, so every value
-- is a Claude estimate from working width and drive type.
local vehicles = ADS_VehicleCatalog.vehicles

-- Horsch Avatar SD 12.25 m: hydraulic fan ~50 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/horsch/avatar1225/avatar1225.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.98, 0.48, -2.79},
            seedMeterMarker = {-1.35, 1.12, 2.84},
            seedFanMarker = {1.3, 1.22, 3.83},
            seedDistributionMarker = {3.05, 1.52, -1.68}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Horsch Maestro RX: vacuum + seed fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/horsch/maestro975RX/maestro975RX.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {3.05, 0.4, -0.78},
            seedMeterMarker = {-3, 0.93, -0.7},
            seedFanMarker = {0.64, 1.55, 0.13}
        },
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Front hoppers have one native seed/fertilizer chamber. The outlet feeds
-- a separate implement. Only the installed packer adds ground-contact parts.
-- TF 1512 has a fixed four-tyre packer and steerable wheel arms.
vehicles["basegame:data/vehicles/kuhn/tf1512/tf1512.xml"] = {
    features = {
        seeding = {isFrontHopper = true, meterDrive = "electric", fanDrive = "hydraulic", preparation = "roller"},
        servicePoints = {
            seedMeterMarker = {1.02, 0.88, -0.15},
            seedFanMarker = {-1.04, 1.24, -0.78},
            implementJointLubricationNode = "wheelArm01",
            implementBearingLubricationMarker = {-0.77, 0.55, -0.98}
        }
    },
    references = {"https://www.kuhn.com/en/crop/seed-drills/seed-hoppers/tf-1512"}
}

-- Partner: bare frame, tyre roller or RollPack. Retain the existing flow estimates.
vehicles["basegame:data/vehicles/horsch/partner1600FT/partner1600FT.xml"] = {
    features = {
        seeding = {isFrontHopper = true, meterDrive = "electric", fanDrive = "hydraulic"},
        servicePoints = {
            seedMeterMarker = {-1.04, 0.85, -0.07},
            seedFanMarker = {0.99, 1.18, 0},
            implementBearingLubricationMarker = {0.78, 0.4, -0.58}
        },
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 30}
    },
    variants = {
        {configurations = {wheel = 2}, features = {seeding = {preparation = "roller"}}},
        {configurations = {wheel = 3}, features = {seeding = {preparation = "roller"}}}
    },
    references = {"https://www.horsch.com/en-ca/products/partner-ft", "Estimated motorFlowLpm, strokeFlowLpm"}
}

-- AURA: the base-game model has hydraulic lines and no PTO input shaft.
vehicles["basegame:data/vehicles/sola/aura/aura.xml"] = {
    features = {
        year = 2015,
        seeding = {isFrontHopper = true, meterDrive = "electric", fanDrive = "hydraulic"},
        servicePoints = {seedMeterMarker = {-0.96, 0.82, 0.08}, seedFanMarker = {0.78, 0.83, 0.44}},
        hydraulics = {motorFlowLpm = 15}
    },
    variants = {
        {configurations = {wheel = 2}, features = {
            seeding = {preparation = "roller"},
            servicePoints = {
                implementJointLubricationNode = "packerWheelSteeringBar",
                implementBearingLubricationMarker = {-0.76, 0.39, -0.37}
            }
        }}
    },
    references = {
        "Year: Sola introduced the AURA front hopper in 2015. https://solagrupo.com/es/c/historia-58",
        "https://solagrupo.com/es/p/tolva-frontal/aura-18-37"
    }
}

-- Versa 3 KR is a store bundle. The Kredo power harrow is a separate implement.
vehicles["basegame:data/vehicles/horsch/versa3KR/versa.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {1.41, 0.4, -0.96},
            seedMeterMarker = {-1.34, 1.05, 0.22}
        },
        seeding = {method = "row", delivery = "gravity", meterDrive = "electric",
            fanDrive = "none", opener = "disc", preparation = "none"},
    },
    references = {"https://www.horsch.com/en/products/seeding-technology/3-point-seeding-technology/versa-kr"}
}

-- Kinze 4905 Blue Drive: electric row drives, vacuum fan ~60 l/min at ~170 bar, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/kinze/planter4900/planter4900.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.67, 0.46, -2.44},
            seedMeterMarker = {-1.72, 1.25, -2.1},
            seedFanMarker = {1.66, 1.32, -1.18}
        },
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 40, motorPressureBar = 170}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Great Plains Solid Stand 1500: ground-driven metering, lift ~30 l/min.
vehicles["basegame:data/vehicles/greatPlains/seeder1500/seeder1500.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.09, 0.43, -1.95},
            seedMeterMarker = {-2.04, 1.14, -1.62},
            seedMeterDriveMarker = {1.89, 1.16, -1.34}
        },
        seeding = {method = "row", delivery = "gravity", meterDrive = "mechanical",
            fanDrive = "none", opener = "disc", preparation = "none"},
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Amazone Citan 15001-C: fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/amazone/citan15001C/citan15001C.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.82, 0.42, -5.04},
            seedMeterMarker = {-1.33, 1.07, 1.85},
            seedFanMarker = {1.33, 1.17, 2.88}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kuhn Maxima 3 TI L: mechanical fan, fold/lift ~30 l/min.
vehicles["basegame:data/vehicles/kuhn/maxima3TIL/maxima3TIL.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.78, 0.43, -0.82},
            seedMeterMarker = {-2.66, 0.92, -0.97},
            seedFanMarker = {0.58, 1.22, 0.66}
        },
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "mechanical", opener = "disc", preparation = "none"},
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Kuhn Espro 6000 RC: fan ~40 l/min, fold/lift ~30 l/min.
vehicles["basegame:data/vehicles/kuhn/espro6000RC/espro6000RC.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.88, 0.43, -3.84},
            seedMeterMarker = {-1.37, 1.24, 0.44},
            seedFanMarker = {1.37, 1.24, 1.39}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "discHarrow"},
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Kverneland Optima RS 9 m: mechanical fan, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/kverneland/optimaRS9m/optimaRS9m.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {4.15, 0.42, -0.45},
            seedMeterMarker = {-4.11, 0.96, -0.57},
            seedFanMarker = {0.58, 1.28, 0.81}
        },
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "mechanical", opener = "disc", preparation = "none"},
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Pöttinger Aerosem VT 5000 DD: fan ~40 l/min, lift ~30 l/min.
vehicles["basegame:data/vehicles/poettinger/aerosemVT5000DD/aerosemVT5000DD.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.24, 0.43, -2.66},
            seedMeterMarker = {-1.34, 0.98, 1.74},
            seedFanMarker = {1.33, 1.13, 2.33}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "powerHarrow"},
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Lemken Solitair 12 m: fan ~55 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/lemken/solitair12/solitair12.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.94, 0.41, -3.08},
            seedMeterMarker = {-1.33, 1.04, 0.03},
            seedFanMarker = {1.14, 1.17, 1.55}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Mzuri Pro-Til 4T: fan ~35 l/min, lift ~25 l/min.
vehicles["basegame:data/vehicles/mzuri/proTil4TX/proTil4TX.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {1.85, 0.44, -2.94},
            seedMeterMarker = {-1.81, 0.92, -2.66},
            seedFanMarker = {1.38, 1.25, 0.78}
        },
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "cultivator"},
        hydraulics = {motorFlowLpm = 35, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Agromasz Aquila Drive 400: fan ~25 l/min, lift ~20 l/min.
vehicles["basegame:data/vehicles/agromasz/aquilaDrive400/aquilaDrive400.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {1.95, 0.43, -3.09},
            seedMeterMarker = {-1.32, 1.04, 0.12},
            seedFanMarker = {1.34, 1.16, 1.02}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "discHarrow"},
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Novag T-Force Plus 9.5 m: fan ~45 l/min, fold/lift ~40 l/min.
vehicles["basegame:data/vehicles/novag/tForcePlus950/tForcePlus950.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.87, 0.47, -4.05},
            seedMeterMarker = {-1.33, 0.89, 0.67},
            seedFanMarker = {1.31, 1.18, 1.46}
        },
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
        servicePoints = {
            seedOpenersMarker = {2.79, 0.42, -3.08},
            seedMeterMarker = {-1.5, 1.16, 1.53},
            seedFanMarker = {1.5, 1.22, 2.34}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "discHarrow"},
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Unia Fenix 3000/3 seed drill: fan ~30 l/min, lift ~25 l/min.
vehicles["basegame:data/vehicles/unia/fenix3000/fenix3000.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {1.36, 0.44, -3.03},
            seedMeterMarker = {-1.27, 1.06, 0.42},
            seedFanMarker = {1.25, 1.28, 1.21}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "discHarrow"},
        hydraulics = {motorFlowLpm = 30, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm"}
}

-- Ultima 800 with hydraulic metering, seed tines and rear roller. Combined flow estimated from both drives.
vehicles["basegame:data/vehicles/koeckerling/ultima800/ultima800.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.7, 0.46, -2.27},
            seedMeterMarker = {-1.48, 1.04, 2.55},
            seedFanMarker = {1.41, 1.08, 3.78}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "hydraulic",
            fanDrive = "hydraulic", opener = "tine", preparation = "roller"},
    },
    references = {"https://www.koeckerling.de/en/products/seeder/ultima"}
}

-- HR 6040 RCS + BTFR 6030. Meter and fan belong to the separate front hopper.
vehicles["basegame:data/vehicles/kuhn/btfr6030/btfr6030.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.86, 0.42, -1.28},
            seedDistributionMarker = {1.99, 1.22, -0.86}
        },
        seeding = {method = "row", delivery = "pneumatic", meterDrive = "none",
            fanDrive = "none", opener = "disc", preparation = "powerHarrow"},
    },
    references = {"https://www.kuhn.com/en/crop/seed-drills/integrated-seed-drills/integrated-air-seed-drills/btf-btfr"}
}

-- Sola Velox 300/12 precision planter. Flow estimated from the fan drive.
vehicles["basegame:data/vehicles/sola/velox300_12/velox300_12.xml"] = {
    features = {
        year = 2023,
        servicePoints = {
            seedOpenersMarker = {2.79, 0.4, -0.81},
            seedMeterMarker = {-2.74, 0.94, -0.77},
            seedFanMarker = {0.67, 1.14, 0.33}
        },
        seeding = {method = "precision", delivery = "pneumatic", meterDrive = "electric",
            fanDrive = "hydraulic", opener = "disc", preparation = "none"},
    },
    references = {
        "Year: Sola unveiled the VELOX range at Agritechnica 2023. https://solagrupo.com/es/c/historia-58",
        "FS25 Velox 300/12 XML and model class"
    }
}
