-- ==========================================================
--             CATALOG: ROOT CROPS (rootCrops)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Trailed potato and beet harvesters, potato and vegetable planters, conveyors and grain handling equipment.
-- For the implement hydraulics below, motorFlowLpm is the
-- elevator, topper, belt or fan drive that runs while the machine is turned on, strokeFlowLpm the lift, fold
-- and axle cylinders. Manufacturers publish no flows, so every value is a Claude estimate by machine class.
local vehicles = ADS_VehicleCatalog.vehicles

-- Grimme Evo 290 trailed potato harvester: elevator/cleaning drives, lift and steering.
vehicles["basegame:data/vehicles/grimme/evo290/evo290.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 50}
    },
    references = {"Claude estimate: machine class"}
}

-- Ropa Keiler 2 RK22 trailed potato harvester.
vehicles["basegame:data/vehicles/ropa/keiler2/keiler2.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 70, strokeFlowLpm = 50}
    },
    references = {"Claude estimate: machine class"}
}

-- Ropa RR-XL 9x45 beet topper/lifter header: topper and share drives.
vehicles["basegame:data/vehicles/ropa/rrXL9/rrXL9.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: machine class"}
}

-- Ropa RR-XL transport frame/trailer: lift and axle.
vehicles["basegame:data/vehicles/ropa/rrXLTrailer/rrXLTrailer.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme GL 420 potato planter 4-row: belt drive, fold/lift.
vehicles["basegame:data/vehicles/grimme/gl420/gl420.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 20, strokeFlowLpm = 35}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme GL 860 potato planter 8-row: belt drive, fold/lift.
vehicles["basegame:data/vehicles/grimme/gl860/gl860.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 45}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme Prios 440 potato planter 4-row (cup type).
vehicles["basegame:data/vehicles/grimme/prios440/prios440.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 20, strokeFlowLpm = 35}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme GF 400 vegetable/bed planter 4-row.
vehicles["basegame:data/vehicles/grimme/gf400/gf400.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme GF 800 vegetable/bed planter 8-row.
vehicles["basegame:data/vehicles/grimme/gf800/gf800.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 35, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme Matrix 1800: mechanical singulation, electric row drives.
vehicles["basegame:data/vehicles/grimme/matrix1800/matrix1800.xml"] = {
    features = {
        servicePoints = {
            seedOpenersMarker = {2.46, 0.35, -1.16},
            seedMeterMarker = {-2.46, 0.63, -1.09}
        },
        seeding = {method = "precision", delivery = "gravity", meterDrive = "electric",
            fanDrive = "none", opener = "tine", preparation = "none"},
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"https://products.grimme.com/en/p/matrix-1800"}
}

-- Grimme RH 2460 belt/loading conveyor.
vehicles["basegame:data/vehicles/grimme/rh2460/rh2460.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme SL 8022 belt/loading conveyor.
vehicles["basegame:data/vehicles/grimme/sl8022/sl8022.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, motorFlowLpm = 40, strokeFlowLpm = 25, autoThrottle = "none"}
    },
    references = {
        "Grimme SL 80-22 Quantum brochure: electric input power and hydraulic wheel positioning; FS25 models a steering cylinder: https://www.grimme.dk/assets/files/pdf/produkter/lagring/GB_Prodcut-range-storage-technology.pdf",
        "Claude estimate: machine class"
    }
}

-- Grimme TC 816 belt/transfer conveyor.
vehicles["basegame:data/vehicles/grimme/tc816/tc816.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, motorFlowLpm = 40, strokeFlowLpm = 25, autoThrottle = "none"}
    },
    references = {
        "Grimme TC 816 standard equipment: electro-hydraulic belt drive and lockable swivelling rollers; FS25 does not depict a powered steering mechanism: https://products.grimme.com/en/p/tc-800",
        "Claude estimate: machine class"
    }
}

-- Lizard S710 belt conveyor.
vehicles["basegame:data/vehicles/lizard/s710/s710.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, motorFlowLpm = 40, strokeFlowLpm = 25, autoThrottle = "none"}
    },
    references = {
        "FS25 fictional pickup conveyor: no fuel system, steering actuator or service-air connection is depicted.",
        "Claude estimate: machine class"
    }
}

-- Convey-All 1690 mobile bin-fill conveyor.
vehicles["basegame:data/vehicles/meridian/conveyAll1690/conveyAll1690.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "Convey-All 1600-SP operator manual: diesel-powered hydraulic system, with the hydraulic valve bank controlling travel and steering. Engine ECU and service air are not documented for the game configuration: https://www.convey-all.com/wp-content/uploads/2020/01/Convey-All-1600-SP-OperatorManual-65050864-REV4.pdf",
    }
}

-- Meridian TL 12-39 auger with a powered mover.
vehicles["basegame:data/vehicles/meridian/tl1239/tl1239.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "Meridian TL12-39: both listed gasoline engines use EFI; the frame-mount mover includes hydraulic steering. ADS uses the gasoline mover configuration because FS25 does not identify the engine: https://meridianmfg.com/product/truck-load-augers/",
    }
}

-- AGI Batco BCX3 grain conveyor.
vehicles["basegame:data/vehicles/agi/bcx3/bcx3.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "AGI BCX3 operator manual: FS25's 32 hp rating matches the Kohler option; AGI lists the 33 hp Vanguard EFI separately: https://www.aggrowth.com/globalassets/brands-section/field-loader-manuals/8210-00019_033121.pdf",
        "AGI BCX3 mover kit assembly manual: hydraulic wheel mover; FS25 depicts a cylinder at the steerable wheel: https://www.aggrowth.com/globalassets/brands-section/batco/support-literature/8210-00020_r1.pdf",
    }
}

-- AGI STORM FX mobile seed treater.
vehicles["basegame:data/vehicles/agi/stormFX/stormFX.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "AGI STORM FX brochure: 33 hp EFI gasoline engine and hydraulic four-wheel steering; no service-air outlet documented: https://www.aggrowth.com/globalassets/brands-section/storm/support-resources/storm_fx_2019.pdf",
    }
}

-- AGI Westfield STX2 truck auger.
vehicles["basegame:data/vehicles/agi/stx2/stx2.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "AGI STX2 operator manual: 38 hp Kohler EFI and a hydraulic steering cylinder on the mover, matching FS25's power rating and steering cylinder: https://manualzz.com/doc/84686421/westfield-stx2-and-xta-10-61-owner-s-manual",
    }
}

-- AGI UTX 44 U-trough auger.
vehicles["basegame:data/vehicles/agi/utx44/utx44.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "FS25's 40 hp rating matches the 40 hp Vanguard EFI option listed for the UTX 44; FS25 models a hydraulic steering cylinder on the mover: https://www.flaman.com/pdfs/2024FlamanProductGuide.pdf",
        "Vanguard BIG BLOCK data: 40 hp option uses electronic fuel injection: https://www.vanguardpower.com/content/dam/vanguardengines/na/en_us/files/product-literature/2023/VAN_Big_Block_Brochure_2023.pdf",
    }
}

-- ==========================================================
--         TRAILED HARVESTERS WITH MODEL YEARS ONLY
-- ==========================================================

vehicles["basegame:data/vehicles/dewulf/gcci/gcciGii.xml"] = {
    features = {year = 2010},
    references = {
        "Year: A November 2010 trade advertisement documents the GCCI with the same single-row lift and 4 or 8 box conveyor. https://www.eppenberger-media.ch/wp-content/uploads/2010/12/GEMUE42692D_ZGB_610_L.pdf#page=14"
    }
}

vehicles["FS25_specialHarvestersPack:xml/2720MF.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 342169: https://www.farming-simulator.com/mod.php?mod_id=342169&title=fs2025",
        "Year: The XML offers Amity branding for the 2720 donor model, which Amity launched in 2020. https://www.farmprogress.com/farming-equipment/new-amity-sugarbeet-harvester-has-more-capacity-flotation"
    }
}

vehicles["FS25_grimmeGT170pack:vehicles/grimme/gt170/grimmeGT170.xml"] = {
    features = {year = 2005},
    references = {
        "ModHub 350287: https://www.farming-simulator.com/mod.php?mod_id=350287&title=fs2025",
        "Year: Farmers Weekly covered the launch of the Grimme GT170 range in August 2005. https://www.fwi.co.uk/machinery/grimme-replaces-gz-range"
    }
}

vehicles["FS25_grimmeGT170pack:vehicles/grimme/gt170/grimmeGT170V.xml"] = {
    features = {year = 2005},
    references = {
        "ModHub 350287: https://www.farming-simulator.com/mod.php?mod_id=350287&title=fs2025",
        "Year: The vegetable variant uses the GT170 chassis introduced in 2005. https://www.fwi.co.uk/machinery/grimme-replaces-gz-range"
    }
}

vehicles["FS25_Lizard_Z609:Z609.xml"] = {
    features = {year = 1967},
    references = {
        "ModHub 370413: https://www.farming-simulator.com/mod.php?mod_id=370413&title=fs2025",
        "Year: Rebadged Agromet Z-609 double-row digger. The 1988 Nowiny auction register records a Z-609/02 manufactured in 1967. https://sbc.org.pl/Content/574194/PDF/Nowiny_1988_46.pdf#page=7"
    }
}

vehicles["FS25_Agromet_Z609:Z609.xml"] = {
    features = {year = 1967},
    references = {
        "ModHub 370412: https://www.farming-simulator.com/mod.php?mod_id=370412&title=fs2025",
        "Year: The 1988 Nowiny auction register records a Z-609/02 manufactured in 1967. https://sbc.org.pl/Content/574194/PDF/Nowiny_1988_46.pdf#page=7"
    }
}

vehicles["FS25_Z644_Crossplay:z644.xml"] = {
    features = {year = 1973},
    references = {
        "ModHub 352214: https://www.farming-simulator.com/mod.php?mod_id=352214&title=fs2025",
        "Year: Anna Z-644 first production in 1973 is corroborated by a 1973 machine documented in a state farm auction register. https://www.bibliotekacyfrowa.eu/Content/4490/Image001.pdf#page=6"
    }
}

vehicles["FS25_GET_GrimmePack:xml/evo290.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 344962: https://www.farming-simulator.com/mod.php?mod_id=344962&title=fs2025",
        "Year: Grimme unveiled the EVO 290 at Agritechnica 2017. https://www.profi.co.uk/test-centre/grimme-evo-290-potato-harvester-space-ship/"
    }
}

vehicles["FS25_GrimmeEvo290:evo290.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 350906: https://www.farming-simulator.com/mod.php?mod_id=350906&title=fs2025",
        "Year: Grimme unveiled the EVO 290 at Agritechnica 2017. https://www.profi.co.uk/test-centre/grimme-evo-290-potato-harvester-space-ship/"
    }
}

local stormBeetHeads = {
    features = {year = 2017},
    references = {
        "ModHub 338705: https://www.farming-simulator.com/mod.php?mod_id=338705&title=fs2025",
        "Year: ROPA RR-XL 9 crop variants share the base model from Vehicle Years 1.0.0.6 data/base_data_vehicles_ropa_rrXL9_rrXL9.xml"
    }
}
vehicles["FS25_Titan_Harvesterpack:xml/rrXL9special.xml"] = stormBeetHeads
vehicles["FS25_Titan_Harvesterpack:xml/rrXL9special1.xml"] = stormBeetHeads
vehicles["FS25_Titan_Harvesterpack:xml/rrXL9special2.xml"] = stormBeetHeads

vehicles["FS25_grimmeGT170pack:vehicles/grimme/ks752/ks752.xml"] = {
    features = {year = 2004},
    references = {
        "ModHub 350287: https://www.farming-simulator.com/mod.php?mod_id=350287&title=fs2025",
        "Year: Grimme KS 75-2 exact model documented in the 2004 parts catalogue: https://agricolatrivino.com/recambios-por-maquina/grimme/"
    }
}

vehicles["FS25_grimmeGT170pack:vehicles/grimme/ks754/ks754.xml"] = {
    features = {year = 2000},
    references = {
        "ModHub 350287: https://www.farming-simulator.com/mod.php?mod_id=350287&title=fs2025",
        "Year: Grimme KS 75-4 exact model with documented 2000 build year: https://www.duijndam-machines.com/de/automaten/12792/grimme-ks-75-4-krautschl%C3%A4ger/"
    }
}

local harvestGiantHeads = {
    features = {year = 2017},
    references = {
        "ModHub 344751: https://www.farming-simulator.com/mod.php?mod_id=344751&title=fs2025",
        "Year: Node mappings match the ROPA RR-XL 9 in Vehicle Years 1.0.0.6 data/base_data_vehicles_ropa_rrXL9_rrXL9.xml"
    }
}
vehicles["FS25_harvestgiant:xml/rmf9R.xml"] = harvestGiantHeads
vehicles["FS25_harvestgiant:xml/rmf9RP.xml"] = harvestGiantHeads
vehicles["FS25_harvestgiant:xml/rmf9RS.xml"] = harvestGiantHeads
vehicles["FS25_harvestgiant:xml/rmf9RV.xml"] = harvestGiantHeads
vehicles["FS25_harvestgiant:xml/rmf9RZ.xml"] = harvestGiantHeads

vehicles["FS25_harvestgiant:xml/rmfTrailer.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 344751: https://www.farming-simulator.com/mod.php?mod_id=344751&title=fs2025",
        "Year: Node mappings match the ROPA RR-XL trailer in Vehicle Years 1.0.0.6 data/base_data_vehicles_ropa_rrXLTrailer_rrXLTrailer.xml"
    }
}

vehicles["FS25_specialHarvestersPack:xml/3750ProTop.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 342169: https://www.farming-simulator.com/mod.php?mod_id=342169&title=fs2025",
        "Year: Rebranded Amity 3750 Defoliator with additional crops. See Vehicle Years 1.0.0.6 data/base_data_vehicles_amityTechnology_defoliator3750_defoliator3750.xml"
    }
}
