-- ==========================================================
--              CATALOG: MEDIUM TRACTORS (tractorsM)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Rear lift is given at the 610 mm reference point (OECD) where the source states it, otherwise as published.
local vehicles = ADS_VehicleCatalog.vehicles

-- Case IH Puma 185-260 CVXDrive: base large-frame CVX pump 150 l/min (170 optional), 215 bar,
-- rear lift 10463 kg at the ends. The largest model can have the higher-flow pump as standard.
vehicles["basegame:data/vehicles/caseIH/puma/puma.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        -- Under the engine, below and behind componentJointAxle in puma.i3d.
        servicePoints = {motorOilDrain = {0, 0.54, 0.85}},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 215, rearLiftCapacityKg = 10463,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {"Case IH Puma brochure, large-frame CVX specifications (150/170 l/min, 10463 kg): https://assets.cnhindustrial.com/caseih/emea/EMEAASSETS/Brochures/GB/17c0033cominb_puma_bro_final_low1.pdf", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Challenger MT635-MT665, original powershift family, not MT600C. MT655 has PFC hydraulics,
-- 200 bar and rear lift 8935 kg at 610 mm. Published total flow is 109.8 l/min (147.6 optional);
-- model aggregate flow is rounded to 110 l/min including steering; estimated front lift is 4000 kg.
vehicles["basegame:data/vehicles/challenger/mt655/mt655.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 8935,
            frontLiftCapacityKg = 4000,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"TractorData: Challenger MT655, 2002-2003 (PFC, 200 bar, total flow 109.8/147.6 l/min, rear lift 8935 kg): https://www.tractordata.com/farm-tractors/003/8/3/3831-challenger-mt655.html", "Review estimate: aggregate supply 110 l/min from published standard total 109.8, steering shares this budget; front lift 4000 kg for the original medium-heavy tractor, not a borrowed MT655C specification", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit", "Sisu 634DS workshop manual, fuel system (Bosch in-line pump and mechanical governor): https://manualzz.com/doc/73500234/sisu-diesel-620d--634--634ds-workshop-manual", "Engine-control estimate for the original MT600: mechanical Sisu 634DS and analogous 645DS; exact 645DS governor for MT655/MT665 not confirmed"}
}

-- Deutz-Fahr AgroStar 8.31 (230 hp): 87 l/min, 180 bar, rear lift about 10500 kg.
-- The actual system is closed-centre constant-pressure with an axial-piston variable pump.
-- ADS loadSensing is only a variable-pump approximation; the Agrotron 230 specification is not applicable.
-- Oil sharing is estimated as common for the original powershift tractor; a reservoir diagram is still needed.
vehicles["basegame:data/vehicles/deutzFahr/agroStar831/agroStar831.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 87, reliefPressureBar = 180, rearLiftCapacityKg = 10500,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"profi original AgroStar 8.31 driving report: 87 l/min, 180 bar, lift 10300 daN: https://www.profi.de/panorama/profi-damals/profi-damals-fahrbericht-deutz-fahr-agrostar-831-agrostar-aus-usa-mit-230-ps-32247.html", "Review model approximation: constant-pressure variable pump represented by loadSensing", "Review estimate: sharedTransmissionCircuit true by original powershift architecture; oil reservoir separation unverified", "Claude estimate: separateSteeringPump", "Deutz B/FL 513 workshop manual, mechanical injection pump and governor: https://de.scribd.com/document/464266196/432112481-Deutz-513-Workshop-Manual-pdf"}
}

-- Deutz-Fahr 7250 TTV HD: LS pump 120 l/min (160/210 optional), separate 58 l/min steering pump.
-- The Clean Oil system separates transmission oil from working hydraulics; retained hitch values are regional specifications.
vehicles["basegame:data/vehicles/deutzFahr/series7/series7.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, rearLiftCapacityKg = 11000,
            frontLiftCapacityKg = 5500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Deutz-Fahr 7250 TTV HD TCD 6.1: https://www.deutz-fahr.com/media/308.8556.10.4-2_Serie_7_TR.pdf#page=38",
        "Cold start: Deutz TCD 6.1 L6 workshop manual, intake heating flange: https://www.scribd.com/document/816814628/FENDT-700-VarioSCR-WSM-DEUTZ-TCD-6-1-L6",
        "Deutz-Fahr model brochure (separate steering pump and Clean Oil): https://deutz-fahramerica.com/wp-content/uploads/7250-Spec-pages.pdf",
        "Konedata: model hydraulic flow, pressure and hitch values"
    }
}

-- Deutz-Fahr 8280 TTV: LS pump 120 l/min (160/210 optional), separate 58 l/min steering pump.
-- The Clean Oil system separates transmission oil from working hydraulics; retained hitch values are regional specifications.
vehicles["basegame:data/vehicles/deutzFahr/series8/series8.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, rearLiftCapacityKg = 11100,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {"Deutz-Fahr model brochure (separate steering pump and Clean Oil): https://www.deutz-fahr.com/media/308.8517.3.4-1_Serie_8_Stage_V_EN.pdf", "Konedata: model hydraulic flow, pressure and hitch values"}
}

-- John Deere 6R 145/155/165/185 (mid frame in manufacturer terminology): PFC pump 114 l/min,
-- 155 optional (retained). Rear lift 4200 kg through the full OECD 610 mm range; front about 3300 kg through range.
vehicles["basegame:data/vehicles/johnDeere/series6R/series6RLarge.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 155, rearLiftCapacityKg = 4200, frontLiftCapacityKg = 3299,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://www.deere.com/assets/pdfs/common/qrg/6r145--6r155-6r165-6r175-6r195-6r215.pdf#page=1",
        "Cold start: John Deere 6R engine assignments, TM415019: https://best-manuals.com/attachment?id_attachment=9676#page=14",
        "Cold start: Deere PVS 6068 Stage V glow plugs: https://www.deere.com.au/en/industrial-engines/final-tier-4-stage-v/6068hi550/",
        "John Deere 6R brochure, mid-frame 6R 145-185 table (114/155 l/min, rear 4200 kg at 610 mm, front 3300 kg through range): https://www.deere.com/assets/pdfs/common/products/tractors/jd1448-6r-brochure-2021.pdf",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 6R extra large (6R 250, 281 hp boosted): 160 l/min standard (195 optional), 205 bar,
-- rear lift 6999 kg at 610 mm, front 4399 kg.
vehicles["basegame:data/vehicles/johnDeere/series6R/series6RExtraLarge.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 160, reliefPressureBar = 205, rearLiftCapacityKg = 6999,
            frontLiftCapacityKg = 4399,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://www.deere.com/en-us/products-and-solutions/tractors/row-crop-4wd-tractors/6r-230-tractor-mdhrnew",
        "Cold start: John Deere 6R engine assignments, TM415019: https://best-manuals.com/attachment?id_attachment=9676#page=14",
        "Cold start: Deere PSS 6068 Stage V glow plugs: https://www.deere.com.au/en/industrial-engines/final-tier-4-stage-v/6068ci550/",
        "tractordata.com: John Deere 6R 250",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Kubota M8: CCLS implement pump 120 l/min (160 optional); steering/operating supply 42 l/min.
-- Rear lift 5660 kg at 610 mm is retained from early M8 specifications; later brochures list a different hitch rating.
vehicles["basegame:data/vehicles/kubota/seriesM8/seriesM8.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 120, rearLiftCapacityKg = 5660, frontLiftCapacityKg = 3999,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {"Kubota M8 brochure, steering/operating flow 42 l/min and implement pump 120/160 l/min: https://www.kubotausa.com/docs/default-source/brochure-sheets/m8-brochureupdate.pdf?sfvrsn=1c788cad_3", "TractorData: Kubota M8-181 (early rear/front hitch ratings)", "Review inference: separateSteeringPump from separate steering/operating and implement flow specifications", "Claude estimate: sharedTransmissionCircuit"}
}

-- Massey Ferguson 7S Dyna-VT (the game uses CVT): LS pump 110 l/min, 200 bar, rear lift 9600 kg.
-- Dyna-VT has separate transmission/hydraulic oil; Dyna-6 specifications must not determine this flag.
vehicles["basegame:data/vehicles/masseyFerguson/series7S/series7S.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 9600,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: MF 7S Stage V AGCO Power 6.6 L: https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-7s/A-A-17317_MF_7S_210_Eng_V14_UB.pdf#page=26",
        "Cold start: AGCO Power 66 Stage V tractor engine, intake air heater: https://www.scribd.com/document/966958656/855-emm-stage5",
        "Konedata: Massey Ferguson 7S.155-7S.210 (hydraulics and lift)",
        "MF product specialist interview, Dyna-VT separate reservoirs: https://www.agriculture.com/machinery/tractors/exclusive-first-look-massey-ferguson-introduces-6s-and-7s-series-tractors",
        "Claude estimate: separateSteeringPump"
    }
}

-- McCormick X8 VT-Drive: LS implement pump 157 l/min (212 optional), separate steering pump 115 l/min.
-- Rear lift 12000 kg, front 5000 kg; transmission and working hydraulic reservoirs are separate.
vehicles["basegame:data/vehicles/mcCormick/x8VTDrive/x8VTDrive.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 157, reliefPressureBar = 206, rearLiftCapacityKg = 12000,
            frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {"McCormick X8 specification (157/212 l/min, steering pump 115 l/min, lift 12000/5000 kg): https://www.mccormick.it/wp-content/uploads/2018/11/McCormick_X8_SpecSheet_2019.pdf", "McCormick X8 independent hydraulic reservoir: https://www.mccormick.it/za/product-za/x8-series/", "Konedata: McCormick X8 (retained pressure 206 bar)"}
}

-- New Holland T7 LWB PLM Intelligence (T7.220-T7.260 class): 120 or 150 l/min, 215 bar, lift 8647 kg
-- (10463 kg for the upper models). 150 l/min and 10463 kg are used as the typical upper-range specification.
vehicles["basegame:data/vehicles/newHolland/t7/t7.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 215, rearLiftCapacityKg = 10463,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: New Holland T7 LWB intake grid heater: https://www.scribd.com/document/862971050/New-Holland-Us-t7-Swb-lwb-10-2-21",
        "Cold start: T7.300 Stage V intake heater cover 90.150.BQ: https://messicks.com/parts/new-holland/90412053",
        "Cold start: New Holland records a factory grid heater configuration on T7.300: https://www.usedequipment.newholland.com/inventory/?%2Flisting%2Ffor-sale%2F255991853%2F2024-new-holland-t7-dot-300-175-hp-to-299-hp-tractors%3Fdlr=1",
        "Konedata: New Holland T7.170-T7.260",
        "Claude estimate (choice within the range)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Steyr Absolut CVT 6200-6280: standard LS pump 150 l/min (170 optional).
-- Retained 205 bar and 9902 kg lift differ by less than 10% from the current 215 bar / 10464 kg specification.
vehicles["basegame:data/vehicles/steyr/absolut/absolut.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 205, rearLiftCapacityKg = 9902,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {"STEYR Absolut CVT specification (150/170 l/min, 215 bar, 10464 kg): https://assets.cnhindustrial.com/steyr/assets/Agriculture/Products/Tractors/Absolut%20Series/NEUE%206280%20ABSOLUT%20CVT/Brochures/2023/23s0001-cominb_absolut_p32_low.pdf", "TractorData: Steyr 6190 CVT (retained pressure/lift analogy)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Valtra T195-T255 Active/Versu/Direct: LS pump 115 l/min (160/200 optional), 210 bar,
-- rear lift 8100 kg (9500 optional). These variants have separate transmission and hydraulic oil.
vehicles["basegame:data/vehicles/valtra/tSeries/tSeries.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 115, reliefPressureBar = 210, rearLiftCapacityKg = 8100,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Valtra T Series, AGCO 74 LFTN-D5: https://www.agrowest.cz/file/sdff-get?id=555#page=23",
        "Cold start: AGCO Power Stage V manual covering 74 LFTN-D5, intake air heater: https://www.scribd.com/document/966958656/855-emm-stage5",
        "Konedata: Valtra T145-T235 (2021), hydraulic ratings",
        "Valtra 2025 model range, Active/Versu/Direct oil separation: https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2025/Valtra_Modelrange_brochure_2025_UK_screen-0201.pdf",
        "Claude estimate: separateSteeringPump"
    }
}

-- Zetor Crystal HD (170 HD, 171 hp): open-centre 85 l/min, rear lift 7953 kg. The source lists no pressure.
vehicles["basegame:data/vehicles/zetor/crystal/crystal.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 85, rearLiftCapacityKg = 7953,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: Zetor Crystal HD 170 TCD 6.1 L6: https://www.zetor.com/zetor-crystal-technical-parameters",
        "Cold start: Deutz TCD 6.1 L6 workshop manual, intake heating flange: https://www.scribd.com/document/816814628/FENDT-700-VarioSCR-WSM-DEUTZ-TCD-6-1-L6",
        "tractordata.com: Zetor Crystal 170 HD",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Fendt 700 Vario Gen7 (720-728 in the game): variable pump 165 l/min standard (220 optional), 1700 rpm.
-- Rear lift 11050 daN (11268 kgf), front 5300 daN (5404 kgf). Transmission/hydraulic oil supplies are separate.
-- Lift ratings are maximum forces converted from daN, not permissible transported implement masses.
vehicles["basegame:data/vehicles/fendt/vario700/vario700.xml"] = {
    features = {
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700,
            rearLiftCapacityKg = 11268, frontLiftCapacityKg = 5404,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://api.fendt.com/techdata/GB/en/1152593/Fendt-700-Vario-Gen7",
        "Fendt 700 Vario Gen7 technical data (165/220 l/min, 11050/5300 daN), converted with g=9.80665: https://www.fendt.com/uk/geneva-assets/article/150812/905890-fendt700variogen7-2201-td-en-web-v4.pdf", "Fendt Gen7 brochure (1700 rpm, separate oil supplies): https://www.fendt.com/int/geneva-assets/article/154383/904139-fendt700variogen7-2201-en-web-v4.pdf", "Claude estimate: separateSteeringPump"}
}

-- AGCO White 8510-8810: Cummins 6CT/6CTA engine family and hydraulic steering.
vehicles["basegame:data/vehicles/agco/series8000/series8000.xml"] = {
    features = {
        engine = {electronicControl = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
        equipment = {hasAirCompressor = true}
    },
    references = {
        "Engine-control estimate based on the agricultural 6CT/6CTA8.3 and its mechanical governor; exact White pump calibration not confirmed",
        "Cummins C-series engine architecture: https://www.cummins.com/rs-eu/mp-resource/en-na/engines/products/6ct6cta83",
        "FS25 series8000.xml inherits the Challenger MT600 red air supply coupling"
    }
}

-- Fiat 160-90 DT and 180-90 DT: mechanical governor and hydrostatic steering.
vehicles["basegame:data/vehicles/fiat/series90/series90.xml"] = {
    features = {
        engine = {electronicControl = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
        equipment = {hasAirCompressor = true}
    },
    references = {
        "DLG/OECD Fiat 180-90 test, fuel system and steering: https://pruefberichte.dlg.org/filestorage/FIAT_180-90_Nr995_1985-englisch.pdf",
        "FS25 series90.xml declares the red air supply coupling"
    }
}

-- ==========================================================
--                    MODHUB MEDIUM TRACTOR SECTION
-- ==========================================================

-- Verified ZIP/XML identities from the ModHub medium-tractor listing.
-- Packs are filed by each vehicle XML shop category. Unknown fields retain
-- ADS fallback. Explicitly marked estimates use generation/architecture peers;
-- engine tuning alone does not imply a different hydraulic pump.

-- Valtra/Valmet 8050-8750: original Mega gear hydraulics; 73 l/min, 190 bar. Tuned engines retain the pump.
vehicles["FS25_valtraSeries8x50:series8x50.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 73, reliefPressureBar = 190, rearLiftCapacityKg = 7000
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {hydraulics = {
            rearLiftCapacityKg = 5600
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            rearLiftCapacityKg = 5600
        }}},
    },
    references = {
        "ModHub 317282 v1.0.0.9; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317282&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: gear pump architecture for this mechanical Mega family; 8950 tuning uses the same chassis pump, not a horsepower-scaled LS upgrade.",
        "Model analogy: earlier Valmet 8300-8800 retains the later Mega family pump budget; exact earlier build pump/lift unconfirmed."
    }
}

-- Valtra/Valmet 8050-8750: original Mega gear hydraulics; 73 l/min, 190 bar. Tuned engines retain the pump.
vehicles["FS25_valtraSeries8750:series8750.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 73, reliefPressureBar = 190, rearLiftCapacityKg = 7000
        }
    },
    references = {
        "ModHub 314105 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314105&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: gear pump architecture for this mechanical Mega family; 8950 tuning uses the same chassis pump, not a horsepower-scaled LS upgrade.",
        "Model analogy: earlier Valmet 8300-8800 retains the later Mega family pump budget; exact earlier build pump/lift unconfirmed."
    }
}

-- Valtra/Valmet 8050-8750: original Mega gear hydraulics; 73 l/min, 190 bar. Tuned engines retain the pump.
vehicles["FS25_valmet8300_8800:valmetMEGA.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 73, reliefPressureBar = 190, rearLiftCapacityKg = 7000
        }
    },
    references = {
        "ModHub 317460 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317460&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: gear pump architecture for this mechanical Mega family; 8950 tuning uses the same chassis pump, not a horsepower-scaled LS upgrade.",
        "Model analogy: earlier Valmet 8300-8800 retains the later Mega family pump budget; exact earlier build pump/lift unconfirmed."
    }
}

-- Puma CVX large frame: standard 150 l/min; 170 l/min is optional except on the newest 260. No automatic
-- high-flow upgrade for tuning.
vehicles["FS25_CasePuma:puma.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 215, sharedTransmissionCircuit = true, pumpFlowLpm = 150,
            separateSteeringPump = true, pumpType = "loadSensing", rearLiftCapacityKg = 10463
        }
    },
    variants = {
        {configurations = {motor = 5}, features = {hydraulics = {
            pumpFlowLpm = 170
        }}},
    },
    references = {
        "ModHub 326644 v1.0.0.6; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=326644&title=fs2025",
        "Case IH Puma brochure, large-frame CVX specifications (150/170 l/min, 10463 kg): https://assets.cnhindustrial.com/caseih/emea/EMEAASSETS/Brochures/GB/17c0033cominb_puma_bro_final_low1.pdf",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Puma CVX large frame: standard 150 l/min; 170 l/min is optional except on the newest 260. No automatic
-- high-flow upgrade for tuning.
vehicles["FS25_caseIH_pumaCVX_2wd:puma.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            reliefPressureBar = 215, sharedTransmissionCircuit = true, pumpFlowLpm = 150,
            separateSteeringPump = true, pumpType = "loadSensing", rearLiftCapacityKg = 10463
        }
    },
    references = {
        "Year: Case IH: Stage IV Puma CVX 185/200/240 generation introduced in 2015: https://media.cnh.com/emea/case-ih/new-case-ih-puma-series---stage-iv-for-demanding-arable--livestock-and-contracting-operations/s/8eeb08d2-35c3-43df-ad7c-ca8d66b2063f",
        "ModHub 374500 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=374500&title=fs2025",
        "Case IH Puma brochure, large-frame CVX specifications (150/170 l/min, 10463 kg): https://assets.cnhindustrial.com/caseih/emea/EMEAASSETS/Brochures/GB/17c0033cominb_puma_bro_final_low1.pdf",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Puma CVX large frame: standard 150 l/min; 170 l/min is optional except on the newest 260. No automatic
-- high-flow upgrade for tuning.
vehicles["FS25_caseIH_pumaCVX:puma.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            reliefPressureBar = 215, sharedTransmissionCircuit = true, pumpFlowLpm = 150,
            separateSteeringPump = true, pumpType = "loadSensing", rearLiftCapacityKg = 10463
        }
    },
    references = {
        "Year: Case IH: Stage IV Puma CVX 185/200/240 generation introduced in 2015: https://media.cnh.com/emea/case-ih/new-case-ih-puma-series---stage-iv-for-demanding-arable--livestock-and-contracting-operations/s/8eeb08d2-35c3-43df-ad7c-ca8d66b2063f",
        "ModHub 353430 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=353430&title=fs2025",
        "Case IH Puma brochure, large-frame CVX specifications (150/170 l/min, 10463 kg): https://assets.cnhindustrial.com/caseih/emea/EMEAASSETS/Brochures/GB/17c0033cominb_puma_bro_final_low1.pdf",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Puma EP European specification: PowerShift standard 113 l/min on 170, 120 on 185-215; CVX 150 l/min.
-- Pressure 215 bar.
vehicles["FS25_FD_Puma_CVX_EP:xml/puma_oldTop.xml"] = {
    features = {
        year = 2011,
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 215
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {hydraulics = {
            pumpFlowLpm = 113
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            pumpFlowLpm = 113
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            pumpFlowLpm = 113
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 5}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 6}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 7}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 8}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 9}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 10}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 11}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 12}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 13}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 14}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 15}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 16}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 17}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 18}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 19}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 20}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 21}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 22}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
    },
    references = {
        "Year: ModHub: represented Puma CVX EP LWB model years start in 2011: https://www.farming-simulator.com/mod.php?mod_id=357190&title=fs2025",
        "ModHub 357190 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=357190&title=fs2025",
        "https://cdn.agroklub.com/upload/documents/puma-cvx-ep.pdf",
        "https://s3.us-east-2.amazonaws.com/content.yellowadvisor.com/uploads/b9ad396e-3db1-405b-96b7-654082c62671/Case_IH_Puma_215_MC_Basis_EHR_Specifications_for_Europe_%28EN%29-1.pdf",
        "European standard packages; optional high-flow pumps are not inferred from engine selection."
    }
}

-- New Holland T7 first-generation short wheelbase: standard 120 l/min CCLS, not the optional 150 l/min pump.
vehicles["FS25_newHollandT72011:newHollandT7.xml"] = {
    features = {
        year = 2011,
        hydraulics = {
            reliefPressureBar = 215, sharedTransmissionCircuit = true, pumpFlowLpm = 150,
            separateSteeringPump = false, pumpType = "loadSensing", rearLiftCapacityKg = 10463
        }
    },
    references = {
        "Year: ModHub: represented 2011 T7.170-210 series: https://www.farming-simulator.com/mod.php?mod_id=350026&title=fs2025",
        "ModHub 350026 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=350026&title=fs2025",
        "Konedata: New Holland T7.170-T7.260",
        "Claude estimate (choice within the range)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- New Holland T7: transmission-specific standard CCLS packages; 120 l/min Power Command and 150 l/min Auto
-- Command.
vehicles["FS25_NH_T7_LWB_PLMI:puma.xml"] = {
    features = {
        year = 2022,
        hydraulics = {
            pumpType = "loadSensing"
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {year = 2023, hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 3}, features = {year = 2023, hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 5}, features = {year = 2023, hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 6}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 7}, features = {year = 2023, hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 8}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 9}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
    },
    references = {
        "Year: Power Command joined the PLM range in 2023 up to T7.260. The mod also pairs it with the T7.270: https://media.cnh.com/emea/global/new-holland-introduces-t7-long-wheelbase-with-power-command-transmission-and-plm-intelligence/s/171b70ba-f0f6-4b6d-88ef-1ea41f595137",
        "Year: New Holland: T7.300 introduced the T7 LWB PLM Intelligence generation in 2022: https://media.cnh.com/emea/new-holland/new-flagship-model-in-new-holland-t7-long-wheelbase-range-delivers-ultimate-performance-density/s/01d83302-d60c-495e-aa40-0cda70ce121c",
        "ModHub 345974 v1.2.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=345974&title=fs2025",
        "https://agriculture.newholland.com/en-gb/europe/products/agricultural-tractors/t7-long-wheelbase",
        "Estimate: 120/150 l/min standard transmission packages; 170 l/min optional high-flow package not assumed without a hydraulic selector. Pressure and lift remain fallback where model-specific ratings are not confirmed."
    }
}

-- New Holland T7: transmission-specific standard CCLS packages; 120 l/min Power Command and 150 l/min Auto
-- Command.
vehicles["FS25_NH_T7_LWB_IV:T7LWB.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing"
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {year = 2017, hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 2}, features = {year = 2017, hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 5}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 6}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 7}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 8}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 9}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
    },
    references = {
        "Year: T7.195S and T7.215S joined the range in 2017: https://www.koneviesti.fi/en/konedata/traktorit/new-holland/new-holland-t7-165s-t7-215s-2017",
        "Year: New Holland: Stage IV T7 LWB generation launched in 2015: https://media.cnh.com/emea/new-holland/new-holland-launches-new-tier-4b-compliant-t7-tractor-range--new-styling--more-performance--greater-/s/2d9ef1b0-77f7-453b-a954-88b1e6e3fec2",
        "ModHub 372613 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=372613&title=fs2025",
        "https://agriculture.newholland.com/en-gb/europe/products/agricultural-tractors/t7-long-wheelbase",
        "Estimate: 120/150 l/min standard transmission packages; 170 l/min optional high-flow package not assumed without a hydraulic selector. Pressure and lift remain fallback where model-specific ratings are not confirmed."
    }
}

-- New Holland T7: transmission-specific standard CCLS packages; 120 l/min Power Command and 150 l/min Auto
-- Command.
vehicles["FS25_NH_T7_SWB:T7SWB.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing"
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {year = 2017, hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 5}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 6}, features = {hydraulics = {
            pumpFlowLpm = 120
        }}},
        {configurations = {motor = 7}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
        {configurations = {motor = 8}, features = {hydraulics = {
            pumpFlowLpm = 150
        }}},
    },
    references = {
        "Year: standard Stage IV T7 models from 2015: https://media.cnh.com/emea/new-holland/new-holland-launches-new-tier-4b-compliant-t7-tractor-range--new-styling--more-performance--greater-/s/2d9ef1b0-77f7-453b-a954-88b1e6e3fec2",
        "Year: Konedata: T7.165S Range Command, the store entry base model, introduced in 2017: https://www.koneviesti.fi/en/konedata/traktorit/new-holland/new-holland-t7-165s-t7-215s-2017",
        "ModHub 350604 v1.3.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=350604&title=fs2025",
        "https://agriculture.newholland.com/en-gb/europe/products/agricultural-tractors/t7-long-wheelbase",
        "Estimate: 120/150 l/min standard transmission packages; 170 l/min optional high-flow package not assumed without a hydraulic selector. Pressure and lift remain fallback where model-specific ratings are not confirmed."
    }
}

-- New Holland T7 Heavy Duty: standard CCLS 165 l/min; optional 220 l/min is not inferred from the engine
-- model.
vehicles["FS25_NH_T7_HD_IV:T7.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {year = 2017}},
    },
    references = {
        "Year: T7.275 HD joined the original pair at Agritechnica 2017: https://agriavis.com/news-9705-nouveaux%2Bnew%2Bholland%2Bt7%2Bhd.html",
        "Year: New Holland: first Stage IV T7 HD generation introduced in 2015: https://www.landtechnikmagazin.de/traktoren/neue-modelle-t7-290-t7-315-new-holland-traktoren-serie-t7-5777",
        "ModHub 370599 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=370599&title=fs2025",
        "https://agriculture.newholland.com/en-gb/europe/products/agricultural-tractors/t7-heavy-duty"
    }
}

-- New Holland T7 Heavy Duty: standard CCLS 165 l/min; optional 220 l/min is not inferred from the engine
-- model.
vehicles["FS25_NewHolland_t7HD_edition:newHolland_t7.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165
        }
    },
    references = {
        "ModHub 314291 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314291&title=fs2025",
        "https://agriculture.newholland.com/en-gb/europe/products/agricultural-tractors/t7-heavy-duty"
    }
}

-- Brazilian Puma PowerShift: retain a plausible PFC fallback pending the regional hydraulic package
-- specification.
vehicles["FS25_CaseIH_Puma_Serie:PumaSerie.xml"] = {
    features = {
        year = 2014,
        hydraulics = {
            pumpType = "loadSensing"
        }
    },
    variants = {
        {configurations = {design3 = 2}, features = {year = 2018}},
        {configurations = {design3 = 3}, features = {year = 2026}},
    },
    references = {
        "Year: ModHub and store XML: Model Year design3 options 2014, 2018 and 2026: https://www.farming-simulator.com/mod.php?mod_id=366849&title=fs2025",
        "ModHub 366849 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=366849&title=fs2025",
        "Estimate: pumpType only, by the Puma PowerShift pressure/flow-compensated family; flow, pressure and lift remain ADS estimates."
    }
}

-- Fendt 700 SCR/S4/Gen6 European standard 109 l/min; 152/193 l/min are options. Separate work-oil reservoir.
vehicles["FS25_Fendt700VarioGen6:vario714_716.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 109, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 317548 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317548&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/95598/592455-fendt700vario-2002-en.pdf",
        "Equipment assumption: European baseline pump retained where the mod has no hydraulic-package selector; power tuning does not install the optional pump."
    }
}

-- Fendt 700 SCR/S4/Gen6 European standard 109 l/min; 152/193 l/min are options. Separate work-oil reservoir.
vehicles["FS25_Fendt700VarioGen6:vario718_724.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 109, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 317548 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317548&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/95598/592455-fendt700vario-2002-en.pdf",
        "Equipment assumption: European baseline pump retained where the mod has no hydraulic-package selector; power tuning does not install the optional pump."
    }
}

-- Fendt 700 SCR/S4/Gen6 European standard 109 l/min; 152/193 l/min are options. Separate work-oil reservoir.
vehicles["FS25_Fendt700Vario_Gen6:vario700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 109, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 304987 v1.4.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=304987&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/95598/592455-fendt700vario-2002-en.pdf",
        "Equipment assumption: European baseline pump retained where the mod has no hydraulic-package selector; power tuning does not install the optional pump."
    }
}

-- Fendt 700 SCR/S4/Gen6 European standard 109 l/min; 152/193 l/min are options. Separate work-oil reservoir.
vehicles["FS25_FendtVario_700Series:data/vario700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 109, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 309760 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309760&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/95598/592455-fendt700vario-2002-en.pdf",
        "Equipment assumption: European baseline pump retained where the mod has no hydraulic-package selector; power tuning does not install the optional pump."
    }
}

-- Fendt 700 SCR/S4/Gen6 European standard 109 l/min; 152/193 l/min are options. Separate work-oil reservoir.
vehicles["FS25_FendtVario_700Series:data/vario700s4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 109, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 309760 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309760&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/95598/592455-fendt700vario-2002-en.pdf",
        "Equipment assumption: European baseline pump retained where the mod has no hydraulic-package selector; power tuning does not install the optional pump."
    }
}

-- Fendt 700 SCR/S4/Gen6 European standard 109 l/min; 152/193 l/min are options. Separate work-oil reservoir.
vehicles["FS25_FendtVario_700Series:data/vario700SCR.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 109, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 309760 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309760&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/95598/592455-fendt700vario-2002-en.pdf",
        "Equipment assumption: European baseline pump retained where the mod has no hydraulic-package selector; power tuning does not install the optional pump."
    }
}

-- Fendt 700 SCR/S4/Gen6 European standard 109 l/min; 152/193 l/min are options. Separate work-oil reservoir.
vehicles["FS25_Fendt700VarioSeries:i3d/vario700S4.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 109, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    variants = {
        {configurations = {beaconLight = 2}, features = {year = 2019}},
    },
    references = {
        "Year: ModHub vario700S4.xml uses beaconLight for the MY15 and MY19 model years.",
        "ModHub 306765 v1.5.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=306765&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/95598/592455-fendt700vario-2002-en.pdf",
        "Equipment assumption: European baseline pump retained where the mod has no hydraulic-package selector; power tuning does not install the optional pump."
    }
}

-- Fendt 700 SCR/S4/Gen6 European standard 109 l/min; 152/193 l/min are options. Separate work-oil reservoir.
vehicles["FS25_Fendt700VarioSeries:i3d/vario700Gen6.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 109, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 306765 v1.5.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=306765&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/95598/592455-fendt700vario-2002-en.pdf",
        "Equipment assumption: European baseline pump retained where the mod has no hydraulic-package selector; power tuning does not install the optional pump."
    }
}

-- Fendt 700 Gen7: verified model-generation pump and low-speed engine operating point, independent of
-- tuning.
vehicles["FS25_Fendt700VarioGen7:vario700.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 11268, sharedTransmissionCircuit = false, pumpFlowLpm = 165,
            separateSteeringPump = false, ratedRpm = 1700, pumpType = "loadSensing",
            frontLiftCapacityKg = 5404
        }
    },
    references = {
        "ModHub 317550 v1.1.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317550&title=fs2025",
        "Fendt 700 Vario Gen7 technical data (165/220 l/min, 11050/5300 daN), converted with g=9.80665: https://www.fendt.com/uk/geneva-assets/article/150812/905890-fendt700variogen7-2201-td-en-web-v4.pdf",
        "Fendt Gen7 brochure (1700 rpm, separate oil supplies): https://www.fendt.com/int/geneva-assets/article/154383/904139-fendt700variogen7-2201-en-web-v4.pdf",
        "Claude estimate: separateSteeringPump",
        "Gen7.1 mod uses the same 165 l/min standard hydraulic package; no 220 l/min optional pump inferred from updated engine labels."
    }
}

-- Fendt 700 Gen7: verified model-generation pump and low-speed engine operating point, independent of
-- tuning.
vehicles["FS25_Fendt700VarioSeries:i3d/vario700Gen7.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 11268, sharedTransmissionCircuit = false, pumpFlowLpm = 165,
            separateSteeringPump = false, ratedRpm = 1700, pumpType = "loadSensing",
            frontLiftCapacityKg = 5404
        }
    },
    references = {
        "ModHub 306765 v1.5.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=306765&title=fs2025",
        "Fendt 700 Vario Gen7 technical data (165/220 l/min, 11050/5300 daN), converted with g=9.80665: https://www.fendt.com/uk/geneva-assets/article/150812/905890-fendt700variogen7-2201-td-en-web-v4.pdf",
        "Fendt Gen7 brochure (1700 rpm, separate oil supplies): https://www.fendt.com/int/geneva-assets/article/154383/904139-fendt700variogen7-2201-en-web-v4.pdf",
        "Claude estimate: separateSteeringPump",
        "Gen7.1 mod uses the same 165 l/min standard hydraulic package; no 220 l/min optional pump inferred from updated engine labels."
    }
}

-- Fendt 700 Gen7: verified model-generation pump and low-speed engine operating point, independent of
-- tuning.
vehicles["FS25_Fendt700VarioSeries:i3d/vario700Gen7_1.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 11268, sharedTransmissionCircuit = false, pumpFlowLpm = 165,
            separateSteeringPump = false, ratedRpm = 1700, pumpType = "loadSensing",
            frontLiftCapacityKg = 5404
        }
    },
    references = {
        "ModHub 306765 v1.5.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=306765&title=fs2025",
        "Fendt 700 Vario Gen7 technical data (165/220 l/min, 11050/5300 daN), converted with g=9.80665: https://www.fendt.com/uk/geneva-assets/article/150812/905890-fendt700variogen7-2201-td-en-web-v4.pdf",
        "Fendt Gen7 brochure (1700 rpm, separate oil supplies): https://www.fendt.com/int/geneva-assets/article/154383/904139-fendt700variogen7-2201-en-web-v4.pdf",
        "Claude estimate: separateSteeringPump",
        "Gen7.1 mod uses the same 165 l/min standard hydraulic package; no 220 l/min optional pump inferred from updated engine labels."
    }
}

-- Fendt 700 Gen7: verified model-generation pump and low-speed engine operating point, independent of
-- tuning.
vehicles["FS25_FendtVarioEvolution:xml/vario700_DS.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 11268, sharedTransmissionCircuit = false, pumpFlowLpm = 165,
            separateSteeringPump = false, ratedRpm = 1700, pumpType = "loadSensing",
            frontLiftCapacityKg = 5404
        }
    },
    references = {
        "ModHub 310148 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310148&title=fs2025",
        "Fendt 700 Vario Gen7 technical data (165/220 l/min, 11050/5300 daN), converted with g=9.80665: https://www.fendt.com/uk/geneva-assets/article/150812/905890-fendt700variogen7-2201-td-en-web-v4.pdf",
        "Fendt Gen7 brochure (1700 rpm, separate oil supplies): https://www.fendt.com/int/geneva-assets/article/154383/904139-fendt700variogen7-2201-en-web-v4.pdf",
        "Claude estimate: separateSteeringPump",
        "Gen7.1 mod uses the same 165 l/min standard hydraulic package; no 220 l/min optional pump inferred from updated engine labels."
    }
}

-- Fendt 700 Gen7: verified model-generation pump and low-speed engine operating point, independent of
-- tuning.
vehicles["FS25_FendtVarioEvolution:xml/vario700_2_DS.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 11268, sharedTransmissionCircuit = false, pumpFlowLpm = 165,
            separateSteeringPump = false, ratedRpm = 1700, pumpType = "loadSensing",
            frontLiftCapacityKg = 5404
        }
    },
    references = {
        "ModHub 310148 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310148&title=fs2025",
        "Fendt 700 Vario Gen7 technical data (165/220 l/min, 11050/5300 daN), converted with g=9.80665: https://www.fendt.com/uk/geneva-assets/article/150812/905890-fendt700variogen7-2201-td-en-web-v4.pdf",
        "Fendt Gen7 brochure (1700 rpm, separate oil supplies): https://www.fendt.com/int/geneva-assets/article/154383/904139-fendt700variogen7-2201-en-web-v4.pdf",
        "Claude estimate: separateSteeringPump",
        "Gen7.1 mod uses the same 165 l/min standard hydraulic package; no 220 l/min optional pump inferred from updated engine labels."
    }
}

-- Fendt 700 Gen7: verified model-generation pump and low-speed engine operating point, independent of
-- tuning.
vehicles["FS25_varioForestEdition:xml/vario700.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 11268, sharedTransmissionCircuit = false, pumpFlowLpm = 165,
            separateSteeringPump = false, ratedRpm = 1700, pumpType = "loadSensing",
            frontLiftCapacityKg = 5404
        }
    },
    references = {
        "ModHub 317744 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317744&title=fs2025",
        "Fendt 700 Vario Gen7 technical data (165/220 l/min, 11050/5300 daN), converted with g=9.80665: https://www.fendt.com/uk/geneva-assets/article/150812/905890-fendt700variogen7-2201-td-en-web-v4.pdf",
        "Fendt Gen7 brochure (1700 rpm, separate oil supplies): https://www.fendt.com/int/geneva-assets/article/154383/904139-fendt700variogen7-2201-en-web-v4.pdf",
        "Claude estimate: separateSteeringPump",
        "Gen7.1 mod uses the same 165 l/min standard hydraulic package; no 220 l/min optional pump inferred from updated engine labels."
    }
}

-- Fendt 822-828 Vario S4: representative model year 2016, standard 152 l/min pump (205 optional).
vehicles["FS25_Fendt800VarioS4:i3d/vario800S4.xml"] = {
    features = {
        year = 2016,
        equipment = {hasFrontDrivenAxle = true},
        fluidCapacities = {motorOilLiters = 16.5, coolantLiters = 32},
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 152, reliefPressureBar = 200,
            sharedTransmissionCircuit = false, ratedRpm = 2100,
            frontLiftCapacityKg = 5139, rearLiftCapacityKg = 11329
        }
    },
    variants = {
        {configurations = {design10 = 1}, features = {year = 2014}},
        {configurations = {design10 = 2}, features = {year = 2018}},
    },
    references = {
        "Year: ModHub vario800S4.xml offers MY14 and MY18 through design10. Keep 2016 without a selection.",
        "ModHub 375823 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=375823&title=fs2025",
        "Fendt 800 Vario (2016): 4WD, 2100 rpm, front/rear lifts 5040/11110 daN converted to kgf: https://agrorecta.pt/images/produtos/Tratores/Fendt/800/155583_800Vario_08-2016_WEB_EN.pdf",
        "Fendt 822-828: engine oil 4.36 US gal, cooling system 8.45 US gal: https://schmidtinc.com/wp-content/uploads/2025/01/Fendt-800-Machine-Specific-Quick-Reference-Guide.pdf",
        "https://agcosuomi.fi/wp-content/uploads/2023/03/AGCO_Kevatkatalogi_2023_LowRes.pdf",
        "https://korbanek.pl/producent/fendt/ciagniki/800-vario-s4"
    }
}

-- Fendt 600 Vario: standard LS 152 l/min (205 optional), separate working hydraulics. Do not apply the old
-- Favorit 600 pump.
vehicles["FS25_Fendt600Vario:data/vario600Gen1.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 152, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 326838 v1.2.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=326838&title=fs2025",
        "https://dam.agcocorp.com/content/dam/multisite/fendt/marketing/multi-region/documents/marketing-material/brochures/tractors/600-vario/en/Fendt600Vario_EN_web.pdf"
    }
}

-- Both store items use motor 6 for the 145 hp 612 LSA Turbomatik E.
-- The 26 l/min auxiliary stage adds to working flow, independently of steering.
local favorit600 = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 72, reliefPressureBar = 180, sharedTransmissionCircuit = true
        }
    },
    variants = {
        {configurations = {motor = 6}, features = {
            year = 1993,
            engine = {electronicControl = false},
            components = {engineControlUnit = false, highPressureFuelPump = true},
            cooling = {thermostatType = "mechanical"},
            equipment = {hasFrontDrivenAxle = true, hasAirCompressor = true},
            fluidCapacities = {motorOilLiters = 17, transmissionHydraulicOilLiters = 45},
            hydraulics = {
                separateSteeringPump = true, steeringFlowLpm = 21,
                frontLiftCapacityKg = 3490, rearLiftCapacityKg = 7560
            }
        }}
    },
    references = {
        "ModHub 314612 v1.0.0.1, both motor lists and refillable air tanks verified: https://www.farming-simulator.com/mod.php?mod_id=314612&title=fs2025",
        "Pack estimate for other motors: DLG 615 LSA open-centre tandem gear pump and shared sump: https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "612 LSA type 383: 17 L engine, 45 L shared transmission (standard gearbox), 21 l/min steering: https://www.yumpu.com/de/document/view/22562855/favorit-612-lsa-383-pdf-gvs-agrar",
        "612 LSA series B: 46+26 l/min at 180 bar, optional front and rear lift 3420/7410 daN converted to kgf: https://www.terre-net.fr/guide-machinisme/fiche-technique-tracteurs-fendt-favorit-612-lsa-serie-b-1991/f1067t0",
        "612 LSA: representative final year (1988-1993), driven front axle, inline injection pump with governor. Mechanical thermostat and control inferred: https://de.wikibooks.org/wiki/Traktorenlexikon:Fendt_Favorit_612_LSA"
    }
}
vehicles["FS25_Fendt_Favorit600_LS_LSA:xml/FendtFavorit600.xml"] = favorit600
vehicles["FS25_Fendt_Favorit600_LS_LSA:xml/FendtFavorit600_real.xml"] = {
    features = {year = 1979, hydraulics = favorit600.features.hydraulics},
    variants = {
        {configurations = {motor = 5}, features = {year = 1987}},
        {configurations = {motor = 7}, features = {year = 1987}},
        {configurations = {motor = 8}, features = {year = 1987}},
        {configurations = {motor = 9}, features = {year = 1987}},
        unpack(favorit600.variants)
    },
    references = {
        "Year: Konedata dates the first Favorit 611-615 LS generation from 1979: https://www.koneviesti.fi/en/konedata/traktorit/fendt/fendt-favorit-600-ls-615-ls-1979-84",
        "Year: the 125-185 hp LSA generation arrived in late 1987. Motor 6 retains its specific 1993 profile: https://www.tractorbook.de/traktoren/fendt/favorit-611lsa-612lsa-614lsa-615lsa-1987-1993/technische-daten/",
        unpack(favorit600.references)
    }
}

-- Favorit Turboshift / early 900 Vario: variable-displacement working pump, not a modern 165/220 l/min Vario
-- package.
vehicles["FS25_FendtFavorit800_900Series:favorit800old.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 319082 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=319082&title=fs2025",
        "https://www.scribd.com/document/415699633/basic-service-training-fendt-900-vario-11-03-en-pdf",
        "Estimate: standard 110 l/min, 200 bar by the contemporary Fendt variable-pump family; exact early 800/900 build specifications not independently confirmed. Separate working oil is an architecture analogy, not a factory-confirmed specification for every build."
    }
}

-- Favorit Turboshift / early 900 Vario: variable-displacement working pump, not a modern 165/220 l/min Vario
-- package.
vehicles["FS25_FendtFavorit800_900Series:favorit800.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 319082 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=319082&title=fs2025",
        "https://www.scribd.com/document/415699633/basic-service-training-fendt-900-vario-11-03-en-pdf",
        "Estimate: standard 110 l/min, 200 bar by the contemporary Fendt variable-pump family; exact early 800/900 build specifications not independently confirmed. Separate working oil is an architecture analogy, not a factory-confirmed specification for every build."
    }
}

-- Favorit Turboshift / early 900 Vario: variable-displacement working pump, not a modern 165/220 l/min Vario
-- package.
vehicles["FS25_FendtFavorit800_900Series:favorit900.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 319082 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=319082&title=fs2025",
        "https://www.scribd.com/document/415699633/basic-service-training-fendt-900-vario-11-03-en-pdf",
        "Estimate: standard 110 l/min, 200 bar by the contemporary Fendt variable-pump family; exact early 800/900 build specifications not independently confirmed. Separate working oil is an architecture analogy, not a factory-confirmed specification for every build."
    }
}

-- John Deere 4755/4955: closed-centre constant-pressure variable pump. ADS loadSensing approximates the
-- variable pump, not its real control law.
vehicles["FS25_johnDeereSeries4755JT:series4755.xml"] = {
    features = {
        year = 1989,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 174
        }
    },
    references = {
        "Year: TractorData: 4755 production from 1989: https://www.tractordata.com/farm-tractors/000/1/4/145-john-deere-4755.html",
        "ModHub 376392 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=376392&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4755",
        "https://ihsg.acepumps.com/johnDeere/4955",
        "Model estimate: 114 l/min rounded from ACE maximum tractor supply 30 US gpm, 174 bar from 2530 psi; external supply used as effective pump budget, not verified theoretical displacement flow."
    }
}

-- John Deere 4755/4955: closed-centre constant-pressure variable pump. ADS loadSensing approximates the
-- variable pump, not its real control law.
vehicles["FS25_JohnDeere_Series4X55:xml/series4X55.xml"] = {
    features = {
        year = 1989,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 174
        }
    },
    references = {
        "Year: TractorData: 4755 production from 1989: https://www.tractordata.com/farm-tractors/000/1/4/145-john-deere-4755.html",
        "ModHub 344799 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=344799&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4755",
        "https://ihsg.acepumps.com/johnDeere/4955",
        "Model estimate: 114 l/min rounded from ACE maximum tractor supply 30 US gpm, 174 bar from 2530 psi; external supply used as effective pump budget, not verified theoretical displacement flow."
    }
}

-- John Deere 4755/4955: closed-centre constant-pressure variable pump. ADS loadSensing approximates the
-- variable pump, not its real control law.
vehicles["FS25_johnDeereSeries4755:series4755.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 174
        }
    },
    references = {
        "ModHub 304713 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=304713&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4755",
        "https://ihsg.acepumps.com/johnDeere/4955",
        "Model estimate: 114 l/min rounded from ACE maximum tractor supply 30 US gpm, 174 bar from 2530 psi; external supply used as effective pump budget, not verified theoretical displacement flow."
    }
}

-- John Deere 4755/4955: closed-centre constant-pressure variable pump. ADS loadSensing approximates the
-- variable pump, not its real control law.
vehicles["FS25_JD4755:JD_4755.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 174
        }
    },
    references = {
        "ModHub 334352 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334352&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4755",
        "https://ihsg.acepumps.com/johnDeere/4955",
        "Model estimate: 114 l/min rounded from ACE maximum tractor supply 30 US gpm, 174 bar from 2530 psi; external supply used as effective pump budget, not verified theoretical displacement flow."
    }
}

-- John Deere 4755/4955: closed-centre constant-pressure variable pump. ADS loadSensing approximates the
-- variable pump, not its real control law.
vehicles["FS25_JD4755:JD_4755_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 174
        }
    },
    references = {
        "ModHub 334352 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334352&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4755",
        "https://ihsg.acepumps.com/johnDeere/4955",
        "Model estimate: 114 l/min rounded from ACE maximum tractor supply 30 US gpm, 174 bar from 2530 psi; external supply used as effective pump budget, not verified theoretical displacement flow."
    }
}

-- John Deere 40 Series: constant-pressure closed centre; ADS loadSensing is the available variable-pump
-- approximation.
vehicles["FS25_John_Deere_40_Series:JD_4640.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 76, reliefPressureBar = 152
        }
    },
    references = {
        "ModHub 334178 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334178&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4640",
        "https://ihsg.acepumps.com/johnDeere/4840",
        "Model estimate: effective 76 l/min from ACE maximum tractor supply 20 US gpm, 152 bar from 2200 psi. Smaller 4040/4240/4440 use this same conservative family approximation; exact pump options unconfirmed."
    }
}

-- John Deere 40 Series: constant-pressure closed centre; ADS loadSensing is the available variable-pump
-- approximation.
vehicles["FS25_John_Deere_40_Series:JD_4640_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 76, reliefPressureBar = 152
        }
    },
    references = {
        "ModHub 334178 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334178&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4640",
        "https://ihsg.acepumps.com/johnDeere/4840",
        "Model estimate: effective 76 l/min from ACE maximum tractor supply 20 US gpm, 152 bar from 2200 psi. Smaller 4040/4240/4440 use this same conservative family approximation; exact pump options unconfirmed."
    }
}

-- John Deere 7710/7810: PFC variable pump. AutoPowr DLG measured 110.8 l/min, 207 bar and a common
-- transmission/hydraulic reservoir.
vehicles["FS25_johnDeereSeries7810JT:series7810.xml"] = {
    features = {
        year = 1997,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 207,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "Year: Profi: 7710 and 7810 on sale in 1997: https://www.profi.co.uk/test-centre/john-deere-7010/",
        "ModHub 374898 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=374898&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John_Deere_7810_AutoPowr_e.pdf",
        "Model estimate: 110 l/min effective family budget based on the DLG AutoPowr test; exact pump options on PowerQuad builds not confirmed. Chip/row-crop edits do not automatically enlarge hydraulics."
    }
}

-- John Deere 7710/7810: PFC variable pump. AutoPowr DLG measured 110.8 l/min, 207 bar and a common
-- transmission/hydraulic reservoir.
vehicles["FS25_johnDeereSeries7010_SLM:series7010.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 207,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 330796 v1.4.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=330796&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John_Deere_7810_AutoPowr_e.pdf",
        "Model estimate: 110 l/min effective family budget based on the DLG AutoPowr test; exact pump options on PowerQuad builds not confirmed. Chip/row-crop edits do not automatically enlarge hydraulics."
    }
}

-- John Deere 7710/7810: PFC variable pump. AutoPowr DLG measured 110.8 l/min, 207 bar and a common
-- transmission/hydraulic reservoir.
vehicles["FS25_FD_johnDeereSeries7010:xml/series7810.xml"] = {
    features = {
        year = 1997,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 207,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "Year: Profi: 7710 and 7810 on sale in 1997: https://www.profi.co.uk/test-centre/john-deere-7010/",
        "ModHub 357189 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=357189&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John_Deere_7810_AutoPowr_e.pdf",
        "Model estimate: 110 l/min effective family budget based on the DLG AutoPowr test; exact pump options on PowerQuad builds not confirmed. Chip/row-crop edits do not automatically enlarge hydraulics."
    }
}

-- John Deere 7710/7810: PFC variable pump. AutoPowr DLG measured 110.8 l/min, 207 bar and a common
-- transmission/hydraulic reservoir.
vehicles["FS25_johnDeereSeries7810:series7810.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 207,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 302230 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=302230&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John_Deere_7810_AutoPowr_e.pdf",
        "Model estimate: 110 l/min effective family budget based on the DLG AutoPowr test; exact pump options on PowerQuad builds not confirmed. Chip/row-crop edits do not automatically enlarge hydraulics."
    }
}

-- John Deere 7710/7810: PFC variable pump. AutoPowr DLG measured 110.8 l/min, 207 bar and a common
-- transmission/hydraulic reservoir.
vehicles["FS25_JD_7810_RowCrop:series7810.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 207,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 336506 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336506&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John_Deere_7810_AutoPowr_e.pdf",
        "Model estimate: 110 l/min effective family budget based on the DLG AutoPowr test; exact pump options on PowerQuad builds not confirmed. Chip/row-crop edits do not automatically enlarge hydraulics."
    }
}

-- John Deere 7710/7810: PFC variable pump. AutoPowr DLG measured 110.8 l/min, 207 bar and a common
-- transmission/hydraulic reservoir.
vehicles["FS25_JohnDeereSeries7010:series7010.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 207,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 313513 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=313513&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John_Deere_7810_AutoPowr_e.pdf",
        "Model estimate: 110 l/min effective family budget based on the DLG AutoPowr test; exact pump options on PowerQuad builds not confirmed. Chip/row-crop edits do not automatically enlarge hydraulics."
    }
}

-- John Deere 7020/7030 large frame: load sensing; 121 l/min effective standard supply. 170 l/min is a
-- separate pump option.
vehicles["FS25_JohnDeere7xx0:johnDeere7020.xml"] = {
    features = {
        year = 2003,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 121, reliefPressureBar = 200
        }
    },
    references = {
        "Year: John Deere: 7720/7820/7920 series introduced in 2003: https://www.tractordata.com/news/2003/08/john-deere-7020-series-tractors.html",
        "ModHub 365635 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=365635&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/7820",
        "https://ihsg.acepumps.com/johnDeere/7920",
        "Model estimate: 121 l/min from ACE tractor maximum 32 US gpm, 200 bar from 2900 psi; family standard effective supply used for 7720/7730/7830/7930, not an exact theoretical pump specification."
    }
}

-- John Deere 7020/7030 large frame: load sensing; 121 l/min effective standard supply. 170 l/min is a
-- separate pump option.
vehicles["FS25_JohnDeere7xx0:johnDeere7030.xml"] = {
    features = {
        year = 2006,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 121, reliefPressureBar = 200
        }
    },
    references = {
        "Year: John Deere: 7730/7830/7930 large-frame series introduced in 2006: https://www.tractordata.com/news/2006/08/7030-series-tractors.html",
        "ModHub 365635 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=365635&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/7820",
        "https://ihsg.acepumps.com/johnDeere/7920",
        "Model estimate: 121 l/min from ACE tractor maximum 32 US gpm, 200 bar from 2900 psi; family standard effective supply used for 7720/7730/7830/7930, not an exact theoretical pump specification."
    }
}

-- Brazilian John Deere 7J and imported 7030: PFC. Pump capacity follows the model family, not tuned
-- horsepower.
vehicles["FS25_JohnDeere_7J_7030:John_Deere_7J.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    variants = {
        {configurations = {motor = 8}, features = {hydraulics = {
            pumpFlowLpm = 121
        }}},
        {configurations = {motor = 9}, features = {hydraulics = {
            pumpFlowLpm = 121
        }}},
        {configurations = {motor = 10}, features = {hydraulics = {
            pumpFlowLpm = 121
        }}},
        {configurations = {motor = 11}, features = {hydraulics = {
            pumpFlowLpm = 121
        }}},
        {configurations = {motor = 12}, features = {hydraulics = {
            pumpFlowLpm = 121
        }}},
    },
    references = {
        "ModHub 310545 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310545&title=fs2025",
        "https://www.deere.com.br/pt/tratores/serie-7j/",
        "https://ihsg.acepumps.com/johnDeere/7830",
        "Estimate: 110 l/min for 7J and 121 l/min for 7030, 200 bar, using contemporary 7J/7030 effective standard packages; exact regional pump options unconfirmed."
    }
}

-- John Deere 6R 145-185: standard 45 cc PFC pump 114 l/min; 155 l/min is optional.
vehicles["FS25_JohnDeere6R_MediumSeries:series6RMedium.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 200
        }
    },
    references = {
        "Year: John Deere: 6R 145 listed in the December 2021 new-generation price pages: https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/6000%20Series%20Tractors_Dec2021.pdf#page=289",
        "ModHub 365563 v1.1.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=365563&title=fs2025",
        "https://www.deere.ca/en/tractors/utility-tractors/6-family-utility-tractors/6r-series-overview/",
        "https://ihsg.acepumps.com/johnDeere/6r145"
    }
}

-- John Deere 6R 145-185: standard 45 cc PFC pump 114 l/min; 155 l/min is optional.
vehicles["FS25_John_Deere_6R_Medium:series6RMedium.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 339898 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=339898&title=fs2025",
        "https://www.deere.ca/en/tractors/utility-tractors/6-family-utility-tractors/6r-series-overview/",
        "https://ihsg.acepumps.com/johnDeere/6r145"
    }
}

-- John Deere 6R 145-185: standard 45 cc PFC pump 114 l/min; 155 l/min is optional.
vehicles["FS25_JohnDeere_6R_Series:xml/series6RLarge.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 336559 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336559&title=fs2025",
        "https://www.deere.ca/en/tractors/utility-tractors/6-family-utility-tractors/6r-series-overview/",
        "https://ihsg.acepumps.com/johnDeere/6r145"
    }
}

-- John Deere 6R 175-215: standard PFC family pump; optional 155 l/min not assumed.
vehicles["FS25_JohnDeere6R_LargeSeries:series6RLarge.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 339263 v1.2.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=339263&title=fs2025",
        "https://www.deere.com/assets/pdfs/common/products/tractors/jd1448-6r-brochure-2021.pdf",
        "Estimate: 114 l/min standard 45 cc family pump, 200 bar. Exact regional equipment packages not distinguishable in this XML; no high-flow option inferred from horsepower."
    }
}

-- John Deere 6R 175-215: standard PFC family pump; optional 155 l/min not assumed.
vehicles["FS25_JohnDeere_6R_Series:xml/series6RLarge175_215.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 336559 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336559&title=fs2025",
        "https://www.deere.com/assets/pdfs/common/products/tractors/jd1448-6r-brochure-2021.pdf",
        "Estimate: 114 l/min standard 45 cc family pump, 200 bar. Exact regional equipment packages not distinguishable in this XML; no high-flow option inferred from horsepower."
    }
}

-- John Deere 6230R/6250R and 6R230/250: standard 160 l/min, not the optional 195 l/min pump.
vehicles["FS25_johnDeereSeries6R:series6R.xml"] = {
    features = {
        year = 2017,
        hydraulics = {
            reliefPressureBar = 205, sharedTransmissionCircuit = true, pumpFlowLpm = 160,
            separateSteeringPump = false, rearLiftCapacityKg = 6999, pumpType = "loadSensing",
            frontLiftCapacityKg = 4399
        }
    },
    references = {
        "Year: 6230R and 6250R added to the 6R range for 2017: https://ecomercioagrario.com/en/john-deere-innovates-in-its-series-of-tractors-6r/",
        "ModHub 346902 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=346902&title=fs2025",
        "tractordata.com: John Deere 6R 250",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 6230R/6250R and 6R230/250: standard 160 l/min, not the optional 195 l/min pump.
vehicles["FS25_John_Deere_6r_Series:xml/series6R.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 205, sharedTransmissionCircuit = true, pumpFlowLpm = 160,
            separateSteeringPump = false, rearLiftCapacityKg = 6999, pumpType = "loadSensing",
            frontLiftCapacityKg = 4399
        }
    },
    references = {
        "ModHub 333982 v2.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=333982&title=fs2025",
        "tractordata.com: John Deere 6R 250",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 6230R/6250R and 6R230/250: standard 160 l/min, not the optional 195 l/min pump.
vehicles["FS25_JohnDeere6R250:series6RExtraLarge.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 205, sharedTransmissionCircuit = true, pumpFlowLpm = 160,
            separateSteeringPump = false, rearLiftCapacityKg = 6999, pumpType = "loadSensing",
            frontLiftCapacityKg = 4399
        }
    },
    references = {
        "ModHub 323622 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323622&title=fs2025",
        "tractordata.com: John Deere 6R 250",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 6230R/6250R and 6R230/250: standard 160 l/min, not the optional 195 l/min pump.
vehicles["FS25_JohnDeere_6R_Series:xml/series6RExtraLarge.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 205, sharedTransmissionCircuit = true, pumpFlowLpm = 160,
            separateSteeringPump = false, rearLiftCapacityKg = 6999, pumpType = "loadSensing",
            frontLiftCapacityKg = 4399
        }
    },
    references = {
        "ModHub 336559 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336559&title=fs2025",
        "tractordata.com: John Deere 6R 250",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 6135-6195M: standard PFC 80 l/min, optional 114 l/min not inferred from the engine selection.
vehicles["FS25_JohnDeere6135_6155M_2wd:series6M.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 80
        }
    },
    references = {
        "Year: TractorData: 6155M generation dated from 2015: https://www.tractordata.com/farm-tractors/010/6/5/10654-john-deere-6155m.html",
        "ModHub 374423 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=374423&title=fs2025",
        "https://www.deere.com/assets/pdfs/common/products/tractors/4p-tractor-6m-eng.pdf",
        "Equipment estimate: 80 l/min standard PFC package for the 6135/6145/6155M medium-frame family; large 6175/6195M uses the 114 l/min family pump. Pressure retains the normal ADS estimate."
    }
}

-- John Deere 6135-6195M: standard PFC 80 l/min, optional 114 l/min not inferred from the engine selection.
vehicles["FS25_JohnDeere6135_6155M:series6M.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 80
        }
    },
    references = {
        "Year: TractorData: 6155M generation dated from 2015: https://www.tractordata.com/farm-tractors/010/6/5/10654-john-deere-6155m.html",
        "ModHub 364838 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=364838&title=fs2025",
        "https://www.deere.com/assets/pdfs/common/products/tractors/4p-tractor-6m-eng.pdf",
        "Equipment estimate: 80 l/min standard PFC package for the 6135/6145/6155M medium-frame family; large 6175/6195M uses the 114 l/min family pump. Pressure retains the normal ADS estimate."
    }
}

-- John Deere 6135-6195M: standard PFC 80 l/min, optional 114 l/min not inferred from the engine selection.
vehicles["FS25_JohnDeere6140MX:series6Mx.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 80
        }
    },
    references = {
        "Year: TractorData: 6155M generation dated from 2015; MX edition retains the 6135/6145/6155M family: https://www.tractordata.com/farm-tractors/010/6/5/10654-john-deere-6155m.html",
        "ModHub 371108 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=371108&title=fs2025",
        "https://www.deere.com/assets/pdfs/common/products/tractors/4p-tractor-6m-eng.pdf",
        "Equipment estimate: 80 l/min standard PFC package for the 6135/6145/6155M medium-frame family; large 6175/6195M uses the 114 l/min family pump. Pressure retains the normal ADS estimate."
    }
}

-- John Deere 6175/6195M large frame: PFC 114 l/min standard family package.
vehicles["FS25_JohnDeere6MLargeSeries:johndeere6MLarge.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114
        }
    },
    references = {
        "ModHub 319510 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=319510&title=fs2025",
        "https://www.deere.com/assets/pdfs/common/products/tractors/4p-tractor-6m-eng.pdf",
        "Equipment estimate: standard 114 l/min large-frame PFC pump; ACE lists about 100 l/min at an individual remote, which is not substituted for total pump flow."
    }
}

-- John Deere 6M 145-185 (2024): standard 114 l/min; 155 l/min is optional.
vehicles["FS25_JohnDeere_6M_MediumFrame_2024:JohnDeere_6M_MF_2024.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114
        }
    },
    references = {
        "ModHub 340315 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=340315&title=fs2025",
        "https://www.deere.ca/en/tractors/utility-tractors/6-family-utility-tractors/6m-series-overview/"
    }
}

-- John Deere 6010: pressure/flow compensated variable hydraulics, including sub-120 hp models; no switch to
-- gear at the horsepower threshold.
vehicles["FS25_JohnDeere6010:johndeere6010.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 60, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 329269 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329269&title=fs2025",
        "https://qualityservicemanual.com/sites/default/files/PC4962%20-%20John%20Deere%206000%2C%206010%2C%206020%20Series%20Tractors%20Maintenance%20Parts%20Catalog%20%28p2-p13%29.pdf",
        "Estimate: 60 l/min standard variable-pump package, 200 bar; the 96 l/min option is not inferred from tuning. Parts catalogue identifies alternative 25/41 cc pumps but does not establish the fitted option."
    }
}

-- John Deere 6020: variable pump family; conservative 80 l/min standard package rather than horsepower-
-- scaled delivery.
vehicles["FS25_JohnDeere6020series:johndeere6020.xml"] = {
    features = {
        year = 2001,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 80
        }
    },
    references = {
        "Year: Farmers Weekly: six-cylinder 6520-6920 series introduced in 2001: https://www.fwi.co.uk/news/some-subtle-changes-and-a-few-surprises-for-new-6020-series",
        "ModHub 348103 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=348103&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/6920",
        "Estimate: 80 l/min standard package for the 6520-6920 family; pressure retains ADS fallback and optional pump capacity is not inferred from chiptuning."
    }
}

-- John Deere 6030 Comfort/Standard: fixed-flow 65/80 l/min pressure-compensated hydraulics, not the Premium
-- variable PFC pump.
vehicles["FS25_JohnDeere6030comfort:johndeere6030comfort.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 65, reliefPressureBar = 200
        }
    },
    variants = {
        {configurations = {motor = 5}, features = {hydraulics = {
            pumpFlowLpm = 80
        }}},
        {configurations = {motor = 6}, features = {hydraulics = {
            pumpFlowLpm = 80
        }}},
        {configurations = {motor = 7}, features = {hydraulics = {
            pumpFlowLpm = 80
        }}},
        {configurations = {motor = 8}, features = {hydraulics = {
            pumpFlowLpm = 80
        }}},
        {configurations = {motor = 9}, features = {hydraulics = {
            pumpFlowLpm = 80
        }}},
        {configurations = {motor = 10}, features = {hydraulics = {
            pumpFlowLpm = 80
        }}},
    },
    references = {
        "ModHub 325097 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=325097&title=fs2025",
        "https://www.jt-liftutleie.no/getfile.php/45/johndeerebrosjyre.pdf",
        "https://ihsg.acepumps.com/johnDeere/6930",
        "Model approximation: factory constant-flow pump with PC valving represented by ADS gear; 6830/6930 standard 80 l/min, smaller standard package 65 l/min. Optional PFC not inferred from horsepower."
    }
}

-- John Deere 6030/7030 Premium: factory pressure-and-flow compensated 110 l/min, 200 bar, including 100 hp
-- models.
vehicles["FS25_JohnDeere6030premium4cyl:johndeere6030Premium6cyl.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 327999 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=327999&title=fs2025",
        "https://www.jt-liftutleie.no/getfile.php/45/johndeerebrosjyre.pdf",
        "https://jcsaramago.com/media/catalogs/jd_serie_30_gama_completa.pdf"
    }
}

-- John Deere 6030/7030 Premium: factory pressure-and-flow compensated 110 l/min, 200 bar, including 100 hp
-- models.
vehicles["FS25_JohnDeere7030premium:johndeere7030premium.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 326564 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=326564&title=fs2025",
        "https://www.jt-liftutleie.no/getfile.php/45/johndeerebrosjyre.pdf",
        "https://jcsaramago.com/media/catalogs/jd_serie_30_gama_completa.pdf"
    }
}

-- Deutz-Fahr 6 TTV: standard 120 l/min LS (160 optional); independent steering and separate working oil.
vehicles["FS25_Series_6_TTV:series_6_TTV.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, separateSteeringPump = true,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 341389 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=341389&title=fs2025",
        "https://www.deutz-fahr.com/media/308.8913.3.4-0_Serie_6_6155.4-6185_TTV_EN.pdf",
        "https://jimpoweragri.ie/wp-content/uploads/2018/04/5166_308.8513.3.4-6_Serie6_Stage4_EN.pdf"
    }
}

-- Deutz-Fahr 6 TTV: standard 120 l/min LS (160 optional); independent steering and separate working oil.
vehicles["FS25_deutzFahrSeries6185TTV:deutzFahrSeries6185TTV.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, separateSteeringPump = true,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 308708 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308708&title=fs2025",
        "https://www.deutz-fahr.com/media/308.8913.3.4-0_Serie_6_6155.4-6185_TTV_EN.pdf",
        "https://jimpoweragri.ie/wp-content/uploads/2018/04/5166_308.8513.3.4-6_Serie6_Stage4_EN.pdf"
    }
}

-- Deutz-Fahr 6 TTV: standard 120 l/min LS (160 optional); independent steering and separate working oil.
vehicles["FS25_DeutzFahrSeries6TTV:series6TTV.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, separateSteeringPump = true,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 310444 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310444&title=fs2025",
        "https://www.deutz-fahr.com/media/308.8913.3.4-0_Serie_6_6155.4-6185_TTV_EN.pdf",
        "https://jimpoweragri.ie/wp-content/uploads/2018/04/5166_308.8513.3.4-6_Serie6_Stage4_EN.pdf"
    }
}

-- Deutz-Fahr 8280 TTV: model-specific standard pump, independent steering and separate working oil.
vehicles["FS25_deutz_fahr_series8:series8.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = false, pumpFlowLpm = 120,
            separateSteeringPump = true, pumpType = "loadSensing", rearLiftCapacityKg = 11100
        }
    },
    references = {
        "ModHub 337035 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=337035&title=fs2025",
        "Deutz-Fahr model brochure (separate steering pump and Clean Oil): https://www.deutz-fahr.com/media/308.8517.3.4-1_Serie_8_Stage_V_EN.pdf",
        "Konedata: model hydraulic flow, pressure and hitch values"
    }
}

-- Deutz-Fahr 7250 TTV HD: model-specific standard pump and separate working oil.
vehicles["FS25_Series_7_TTV_HD:series7.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = false, pumpFlowLpm = 120,
            separateSteeringPump = true, rearLiftCapacityKg = 11000, pumpType = "loadSensing",
            frontLiftCapacityKg = 5500
        }
    },
    references = {
        "ModHub 338987 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=338987&title=fs2025",
        "Deutz-Fahr model brochure (separate steering pump and Clean Oil): https://deutz-fahramerica.com/wp-content/uploads/7250-Spec-pages.pdf",
        "Konedata: model hydraulic flow, pressure and hitch values"
    }
}

-- Deutz-Fahr 7210-7250 TTV / Lamborghini Mach VRT: SDF variable-pump family, 120 l/min standard, separate
-- steering and work oil.
vehicles["FS25_lamborghiniMachVRT:Mach230VRT.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, separateSteeringPump = true,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 333901 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=333901&title=fs2025",
        "https://jimpoweragri.ie/wp-content/uploads/2018/04/5166_308.8513.3.4-6_Serie6_Stage4_EN.pdf",
        "Estimate: 120 l/min LS, 200 bar and separate work oil applied by contemporary SDF TTV/VRT architecture; exact 7-Series/Mach build pump package not independently confirmed."
    }
}

-- Deutz-Fahr 7210-7250 TTV / Lamborghini Mach VRT: SDF variable-pump family, 120 l/min standard, separate
-- steering and work oil.
vehicles["FS25_DeutzFahrPack:deutzFahrSeries7.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, separateSteeringPump = true,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 335594 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335594&title=fs2025",
        "https://jimpoweragri.ie/wp-content/uploads/2018/04/5166_308.8513.3.4-6_Serie6_Stage4_EN.pdf",
        "Estimate: 120 l/min LS, 200 bar and separate work oil applied by contemporary SDF TTV/VRT architecture; exact 7-Series/Mach build pump package not independently confirmed."
    }
}

-- Lamborghini Spark / Same Fortis mechanical PowerShift: baseline gear pump rather than the TTV/VRT LS
-- package.
vehicles["FS25_lamborghiniSpark160:lamborghiniSpark.xml"] = {
    features = {
        year = 2014,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 84
        }
    },
    references = {
        "Year: SDF: original Spark 160/190 belongs to the new 2014 Lamborghini range: https://www.sdfgroup.com/en-us/news/new-lamborghini-range",
        "ModHub 350474 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=350474&title=fs2025",
        "https://www.lamborghini-tractors.com/en-fe/tractors/open-field/2599-spark",
        "Estimate: 84 l/min fixed-pump standard by contemporary Spark 155-215 architecture; applied to this older 160/190 mechanical family and Same Fortis sibling. Precise older-build pump and pressure unconfirmed."
    }
}

-- Lamborghini Spark / Same Fortis mechanical PowerShift: baseline gear pump rather than the TTV/VRT LS
-- package.
vehicles["FS25_sameFortisVirtus:sameFortis.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 84
        }
    },
    references = {
        "ModHub 329609 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329609&title=fs2025",
        "https://www.lamborghini-tractors.com/en-fe/tractors/open-field/2599-spark",
        "Estimate: 84 l/min fixed-pump standard by contemporary Spark 155-215 architecture; applied to this older 160/190 mechanical family and Same Fortis sibling. Precise older-build pump and pressure unconfirmed."
    }
}

-- CLAAS AXION 800 modern family: standard load-sensing 110 l/min, 150/205 l/min optional; no option inferred
-- from tuning.
vehicles["FS25_claasAxion800_870:axion800.xml"] = {
    features = {
        year = 2020,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "Year: Konedata: AXION 800/810/830/850/870 Stage V range from 2020: https://www.koneviesti.fi/en/konedata/traktorit/claas/claas-axion-800-870-2020",
        "ModHub 372803 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=372803&title=fs2025",
        "https://www.claas.com/caas/v1/media/1126766/data/f29865d3add68dca7bbca869468b07f4"
    }
}

-- CLAAS AXION 800 modern family: standard load-sensing 110 l/min, 150/205 l/min optional; no option inferred
-- from tuning.
vehicles["FS25_claasAxion800_870:axion800P.xml"] = {
    features = {
        year = 2020,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "Year: Konedata: AXION 800/810/830/850/870 Stage V range from 2020: https://www.koneviesti.fi/en/konedata/traktorit/claas/claas-axion-800-870-2020",
        "ModHub 372803 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=372803&title=fs2025",
        "https://www.claas.com/caas/v1/media/1126766/data/f29865d3add68dca7bbca869468b07f4"
    }
}

-- CLAAS AXION 800 modern family: standard load-sensing 110 l/min, 150/205 l/min optional; no option inferred
-- from tuning.
vehicles["FS25_claasAxion800_EU:axion800.xml"] = {
    features = {
        year = 2020,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "Year: Konedata: AXION 800/810/830/850/870 Stage V range from 2020: https://www.koneviesti.fi/en/konedata/traktorit/claas/claas-axion-800-870-2020",
        "ModHub 344746 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=344746&title=fs2025",
        "https://www.claas.com/caas/v1/media/1126766/data/f29865d3add68dca7bbca869468b07f4"
    }
}

-- CLAAS AXION 800 modern family: standard load-sensing 110 l/min, 150/205 l/min optional; no option inferred
-- from tuning.
vehicles["FS25_claasAxion800:axion800.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "ModHub 312233 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=312233&title=fs2025",
        "https://www.claas.com/caas/v1/media/1126766/data/f29865d3add68dca7bbca869468b07f4"
    }
}

-- CLAAS AXION 800 modern family: standard load-sensing 110 l/min, 150/205 l/min optional; no option inferred
-- from tuning.
vehicles["FS25_Claas_Axion_800:axion800.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "ModHub 317278 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317278&title=fs2025",
        "https://www.claas.com/caas/v1/media/1126766/data/f29865d3add68dca7bbca869468b07f4"
    }
}

-- CLAAS AXION 820-850 first generation: retain a separate generation record; standard 110 l/min LS family
-- package.
vehicles["FS25_CLAAS_Axion_800_G1:claas.xml"] = {
    features = {
        year = 2006,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "Year: First-generation AXION 800 unveiled in 2006: https://www.fwi.co.uk/machinery/claas-unveils-new-163hp-225hp-axion-tractor-range-pictures",
        "ModHub 351059 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=351059&title=fs2025",
        "https://www.claas.com/caas/v1/media/1126766/data/f29865d3add68dca7bbca869468b07f4",
        "Estimate: 110 l/min by the AXION 800 baseline hydraulic family; modern 205 l/min option not projected back onto this first-generation chassis."
    }
}

-- MF 8200: closed-centre flow/pressure regulated 110 l/min standard, 150 optional on Full Powershift. The
-- booster pump is not added to working flow.
vehicles["FS25_MF8200:MF8210-60.xml"] = {
    features = {
        year = 1999,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, ratedRpm = 2200,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    variants = {
        {configurations = {motor = 2}, features = {year = 2002}},
        {configurations = {motor = 4}, features = {year = 2002}},
        {configurations = {motor = 6}, features = {year = 2002}},
        {configurations = {motor = 8}, features = {year = 2002}},
    },
    references = {
        "Year: MF 8210-8260 Xtra from 2002: https://www.tractorbook.de/traktoren/massey-ferguson/xtra-8210-8220-8240-8250-8260/technische-daten/",
        "Year: Konedata: original MF 8200 introduced in 1999: https://www.koneviesti.fi/en/konedata/traktorit/massey-ferguson/massey-ferguson-8210-8250",
        "ModHub 355326 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=355326&title=fs2025",
        "https://manualplace.com/lib/massey-ferguson-8200-workshop-manual-sample.pdf"
    }
}

-- MF 8200: closed-centre flow/pressure regulated 110 l/min standard, 150 optional on Full Powershift. The
-- booster pump is not added to working flow.
vehicles["FS25_MF8200:MF8260-80.xml"] = {
    features = {
        year = 1999,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, ratedRpm = 2200,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {year = 2002}},
        {configurations = {motor = 3}, features = {year = 2002}},
        {configurations = {motor = 5}, features = {year = 2002}},
    },
    references = {
        "Year: Xtra update in 2002: https://www.fwi.co.uk/news/mf-8200s-to-be-upgraded",
        "Year: TractorData: original MF 8280 production from 1999: https://www.tractordata.com/farm-tractors/000/9/1/913-massey-ferguson-8280.html",
        "ModHub 355326 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=355326&title=fs2025",
        "https://manualplace.com/lib/massey-ferguson-8200-workshop-manual-sample.pdf"
    }
}

-- MF 7400 Dyna-VT: CCLS effective standard working supply 110 l/min, 200 bar; engine tuning does not imply
-- the optional pump.
vehicles["FS25_MF7400:MF7400.xml"] = {
    features = {
        year = 2003,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    variants = {
        {configurations = {motor = 2}, features = {year = 2007}},
        {configurations = {motor = 4}, features = {year = 2007}},
        {configurations = {motor = 6}, features = {year = 2007}},
        {configurations = {motor = 8}, features = {year = 2006}},
        {configurations = {motor = 10}, features = {year = 2006}},
        {configurations = {motor = 12}, features = {year = 2006}},
        {configurations = {motor = 13}, features = {year = 2009}},
        {configurations = {motor = 14}, features = {year = 2009}},
    },
    references = {
        "Year: original European MF 7400 Dyna-VT models: https://www.koneviesti.fi/en/konedata/traktorit/massey-ferguson/massey-ferguson-7465-7495-2003-06",
        "Year: Tier 3 introductions by model, including 7497/7499 in 2009: https://www.koneviesti.fi/en/konedata/traktorit/massey-ferguson/massey-ferguson-7465-7499-2006-12",
        "ModHub 359095 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=359095&title=fs2025",
        "https://ihsg.acepumps.com/masseyFerguson/7465",
        "https://ihsg.acepumps.com/masseyFerguson/7495",
        "Model estimate: 110 l/min effective supply rounded from ACE tractor maximum 29 US gpm; pump theoretical flow and exact reservoir separation remain unconfirmed."
    }
}

-- MF 8400: CCLS 148 l/min effective supply, 200 bar.
vehicles["FS25_MF8400:MF8400.xml"] = {
    features = {
        year = 2004,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 148, reliefPressureBar = 200
        }
    },
    references = {
        "Year: AGCO: MF 8400 range introduced in 2004: https://www.tractordata.com/news/2004/11/massey-8400-series-tractors.html",
        "ModHub 364602 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=364602&title=fs2025",
        "https://ihsg.acepumps.com/masseyFerguson/8450",
        "https://ihsg.acepumps.com/masseyFerguson/8480",
        "Model estimate: 148 l/min effective pump budget rounded from ACE tractor maximum 39 US gpm, not a verified displacement rating."
    }
}

-- MF 7700/7700S: standard 110 l/min CCLS, 200 bar; 150/190 l/min optional. The 100 l/min per-spool figure is
-- not total pump capacity.
vehicles["FS25_MasseyFerguson_7700:series7700.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    references = {
        "Year: Massey Ferguson: European MF 7700 range launched at SIMA 2015: https://www.masseyferguson.com/en/discover-mf/news/news/mf7700-tractor.html",
        "ModHub 348865 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=348865&title=fs2025",
        "https://agrilink.ca/wp-content/uploads/2021/08/MasseyFerguson-7700.pdf",
        "https://www.dms.myflorida.com/content/download/118776/651861/file/Massey%20Ferg%20%20Gr%20%2013%20Sub%20Gr%20%2023.pdf"
    }
}

-- MF 7700/7700S: standard 110 l/min CCLS, 200 bar; 150/190 l/min optional. The 100 l/min per-spool figure is
-- not total pump capacity.
vehicles["FS25_Massey_Ferguson_7700_South_America_Series:xml/mf7700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 336660 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336660&title=fs2025",
        "https://agrilink.ca/wp-content/uploads/2021/08/MasseyFerguson-7700.pdf",
        "https://www.dms.myflorida.com/content/download/118776/651861/file/Massey%20Ferg%20%20Gr%20%2013%20Sub%20Gr%20%2023.pdf"
    }
}

-- MF 7700/7700S: standard 110 l/min CCLS, 200 bar; 150/190 l/min optional. The 100 l/min per-spool figure is
-- not total pump capacity.
vehicles["FS25_MasseyFerguson_7700S:series7720S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 307053 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=307053&title=fs2025",
        "https://agrilink.ca/wp-content/uploads/2021/08/MasseyFerguson-7700.pdf",
        "https://www.dms.myflorida.com/content/download/118776/651861/file/Massey%20Ferg%20%20Gr%20%2013%20Sub%20Gr%20%2023.pdf"
    }
}

-- MF 7700/7700S: standard 110 l/min CCLS, 200 bar; 150/190 l/min optional. The 100 l/min per-spool figure is
-- not total pump capacity.
vehicles["FS25_Massey_Ferguson_Series_7710S:xml/series7710S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 339167 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=339167&title=fs2025",
        "https://agrilink.ca/wp-content/uploads/2021/08/MasseyFerguson-7700.pdf",
        "https://www.dms.myflorida.com/content/download/118776/651861/file/Massey%20Ferg%20%20Gr%20%2013%20Sub%20Gr%20%2023.pdf"
    }
}

-- MF 6700S Dyna-VT: standard 110 l/min CCLS, 200 bar and 9600 kg rear linkage; 190 l/min is optional.
vehicles["FS25_Massey_Ferguson_Series_6700S:xml/series6700S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 9600
        }
    },
    references = {
        "ModHub 335385 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335385&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en_au/assets/product-brochures/tractors/mf-6700-s/Massey_Ferguson_6700S_Brochure.pdf"
    }
}

-- MF 8S Dyna-VT: standard 205 l/min CCLS, 200 bar and 10000 kg rear linkage; 150 l/min base specification
-- does not apply to Dyna-VT.
vehicles["FS25_masseyFergusonSeries8S:series8S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 205, reliefPressureBar = 200, rearLiftCapacityKg = 10000
        }
    },
    references = {
        "ModHub 312232 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=312232&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en_gb/assets/product-brochures/tractors/mf-8s/A-A-17256_MF_8S_Range_2024_V4_UB.pdf",
        "https://www.masseyferguson.com/en_afr/product/tractors/mf-8s-dyna-vt.html"
    }
}

-- MF 8S Dyna-VT: standard 205 l/min CCLS, 200 bar and 10000 kg rear linkage; 150 l/min base specification
-- does not apply to Dyna-VT.
vehicles["FS25_masseyFergusonSeries8SXtra:series8SXtra.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 205, reliefPressureBar = 200, rearLiftCapacityKg = 10000
        }
    },
    references = {
        "ModHub 333208 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=333208&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en_gb/assets/product-brochures/tractors/mf-8s/A-A-17256_MF_8S_Range_2024_V4_UB.pdf",
        "https://www.masseyferguson.com/en_afr/product/tractors/mf-8s-dyna-vt.html"
    }
}

-- MF 3670: open-centre hydraulics despite 170 hp. ACE tractor supply 14.4 US gpm, 2538 psi.
vehicles["FS25_Massey_Ferguson_3670:xml/series3670.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 54.5, reliefPressureBar = 175
        }
    },
    references = {
        "ModHub 329646 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329646&title=fs2025",
        "https://ihsg.acepumps.com/masseyFerguson/3670",
        "Model estimate: effective working budget 54.5 l/min from ACE supply, pressure rounded to 175 bar; theoretical pump rating unconfirmed."
    }
}

-- Kubota M7-132/152/172 with KVT in the verified XML: Premium 110 l/min CCLS, 200 bar; standard gear 80
-- l/min does not describe KVT.
vehicles["FS25_KubotaSeriesM7JT:seriesM7.xml"] = {
    features = {
        year = 2018,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 9400
        }
    },
    references = {
        "Year: M7-132/152/172 production started in 2018: https://www.profi.co.uk/news/kubota-builds-10000th-m7/",
        "ModHub 367117 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=367117&title=fs2025",
        "https://www.kubotausa.com/docs/default-source/spec-sheets/m7-gen-2-spec-page.pdf",
        "https://data.powerequipmentdata.com/assets/EQASSID_117_Kubota_M7-2_Operating_Manual.pdf"
    }
}

-- Valtra T CVT Brazil: piston-pump closed-centre 190 l/min, 200 kgf/cm2 = 196.1 bar; not the European T5
-- standard package.
vehicles["FS25_Valtra_T_Series_CVT:xml/valtraT_Series_CVT.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 190, reliefPressureBar = 196.1, frontLiftCapacityKg = 4000
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {hydraulics = {
            rearLiftCapacityKg = 9600
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            rearLiftCapacityKg = 9600
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            rearLiftCapacityKg = 9950
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            rearLiftCapacityKg = 9950
        }}},
        {configurations = {motor = 5}, features = {hydraulics = {
            rearLiftCapacityKg = 9950
        }}},
        {configurations = {motor = 6}, features = {hydraulics = {
            rearLiftCapacityKg = 9950
        }}},
    },
    references = {
        "ModHub 328982 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328982&title=fs2025",
        "https://www.valtra.com.br/content/dam/public/valtra/pt-br/produtos/tratores/tcvt/Trator_T_CVT_web.pdf",
        "Tuning labels above T250 retain T250 hydraulics; unknown lift variants keep the fallback."
    }
}

-- Valtra T CVT Brazil: piston-pump closed-centre 190 l/min, 200 kgf/cm2 = 196.1 bar; not the European T5
-- standard package.
vehicles["FS25_ValtraT_CVT:ValtraTCVT.xml"] = {
    features = {
        year = 2017,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 190, reliefPressureBar = 196.1, frontLiftCapacityKg = 4000
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {hydraulics = {
            rearLiftCapacityKg = 9600
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            rearLiftCapacityKg = 9600
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            rearLiftCapacityKg = 9950
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            rearLiftCapacityKg = 9950
        }}},
    },
    references = {
        "Year: Brazilian T195-T250 CVT range launched at Agrishow in 2017: https://lexicarbrasil.com.br/valmet/",
        "ModHub 336652 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336652&title=fs2025",
        "https://www.valtra.com.br/content/dam/public/valtra/pt-br/produtos/tratores/tcvt/Trator_T_CVT_web.pdf",
        "Tuning labels above T250 retain T250 hydraulics; unknown lift variants keep the fallback."
    }
}

-- Valtra European T5 Active/Versu/Direct: 115 l/min standard LS; 160/200 l/min optional and separate working
-- oil.
vehicles["FS25_ValtraT5Series:tSeries.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 210, sharedTransmissionCircuit = false, pumpFlowLpm = 115,
            separateSteeringPump = false, pumpType = "loadSensing", rearLiftCapacityKg = 8100
        }
    },
    references = {
        "ModHub 319802 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=319802&title=fs2025",
        "Konedata: Valtra T145-T235 (2021), hydraulic ratings",
        "Valtra 2025 model range, Active/Versu/Direct oil separation: https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2025/Valtra_Modelrange_brochure_2025_UK_screen-0201.pdf",
        "Claude estimate: separateSteeringPump"
    }
}

-- Valtra European T5 Active/Versu/Direct: 115 l/min standard LS; 160/200 l/min optional and separate working
-- oil.
vehicles["FS25_ValtraPackage:vehicles/tSeries/tSeries.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            reliefPressureBar = 210, sharedTransmissionCircuit = false, pumpFlowLpm = 115,
            separateSteeringPump = false, pumpType = "loadSensing", rearLiftCapacityKg = 8100
        }
    },
    variants = {
        {configurations = {beaconLight = 2}, features = {year = 2025}},
    },
    references = {
        "Year: Valtra: fifth-generation T Series launched in 2021: https://www.valtra.co.uk/news-and-events/5th-generation-N-and-T-Series-are-here.html",
        "ModHub and store XML: Model Year beaconLight option 2 selects MY25: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "ModHub 362847 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "Konedata: Valtra T145-T235 (2021), hydraulic ratings",
        "Valtra 2025 model range, Active/Versu/Direct oil separation: https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2025/Valtra_Modelrange_brochure_2025_UK_screen-0201.pdf",
        "Claude estimate: separateSteeringPump"
    }
}

-- Valtra Q: standard 200 l/min LS at 1950 rpm; no ECO pump operating point inferred without the ECO package.
vehicles["FS25_valtraQSeries:qSeries.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 200, ratedRpm = 1950, sharedTransmissionCircuit = false,
            rearLiftCapacityKg = 10000, frontLiftCapacityKg = 4800
        }
    },
    references = {
        "ModHub 315395 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=315395&title=fs2025",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2022/Valtra-q5-series-brochure-en.pdf"
    }
}

-- Valtra Q: standard 200 l/min LS at 1950 rpm; no ECO pump operating point inferred without the ECO package.
vehicles["FS25_ValtraPackage:vehicles/qSeries/qSeries.xml"] = {
    features = {
        year = 2022,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 200, ratedRpm = 1950, sharedTransmissionCircuit = false,
            rearLiftCapacityKg = 10000, frontLiftCapacityKg = 4800
        }
    },
    variants = {
        {configurations = {design10 = 2}, features = {year = 2025}},
    },
    references = {
        "Year: Valtra: Q Series production started in September 2022: https://brandhub.agcocorp.com/content/valtra/en/news-and-events/thinks-like-a-pro-works-like-a-beast-valtra-q-series-is-here.html",
        "ModHub and store XML: Model Year design10 option 2 selects MY25: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "ModHub 362847 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2022/Valtra-q5-series-brochure-en.pdf"
    }
}

-- JCB Fastrac 4000: standard 148 l/min LS at 2100 rpm, 210 bar; independent steering supply, rear lift 8000
-- kg, front 3500 kg.
vehicles["FS25_Fastrac_4000_ICON:fastrac4000.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 148, reliefPressureBar = 210, ratedRpm = 2100,
            separateSteeringPump = true, rearLiftCapacityKg = 8000, frontLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 306884 v1.2.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=306884&title=fs2025",
        "https://www.traktornord.se/wp-content/uploads/2023/06/JCB_Fastrac_4220_Broschyr-4000-Series-Fastrac.pdf"
    }
}

-- JCB Fastrac 3000 Xtra: effective working supply 124 l/min, 210 bar from Agroscope 3230 test; not a scaled
-- 4000 pump.
vehicles["FS25_Fastrac_3000:fastrac3000.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 124, reliefPressureBar = 210
        }
    },
    references = {
        "ModHub 338526 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=338526&title=fs2025",
        "https://www.agroscope.admin.ch/agroscope/de/home/publikationen/suchen/traktorentest/_jcr_content/par/columncontrols/items/0/column/externalcontent.bitexternalcontent.exturl.pdf/aHR0cHM6Ly9pcmEuYWdyb3Njb3BlLmNoL2VuLVVTL0FqYXgvRW/luemVscHVibGlrYXRpb24vRG93bmxvYWQ_ZWluemVscHVibGlr/YXRpb25JZD0zMjI0Nw%3D%3D.pdf",
        "Model estimate: measured 3230 Xtra effective flow rounded to 124 l/min, applied to 3200/3230 pack; older non-Xtra pump equipment not independently confirmed."
    }
}

-- Landini 7 Robo-Six / McCormick X7 VT-Drive: standard CCLS 123 l/min (160 optional); independent 44 l/min
-- steering is not added to implement flow.
vehicles["FS25_landiniSerie7RoboSix:serie7RoboSix.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 123, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 312227 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=312227&title=fs2025",
        "https://www.landini.it/wp-content/uploads/2020/02/6637013A1_4pp_serie7_robo-six_RPE8_ING_FRA_SPA_LR.pdf",
        "https://www.mccormick.it/wp-content/uploads/2017/12/Gamma-McC_2018_ING-OK.pdf"
    }
}

-- Landini 7 Robo-Six / McCormick X7 VT-Drive: standard CCLS 123 l/min (160 optional); independent 44 l/min
-- steering is not added to implement flow.
vehicles["FS25_mcCormickX7VTDrive:x7VTDrive.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 123, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 317640 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317640&title=fs2025",
        "https://www.landini.it/wp-content/uploads/2020/02/6637013A1_4pp_serie7_robo-six_RPE8_ING_FRA_SPA_LR.pdf",
        "https://www.mccormick.it/wp-content/uploads/2017/12/Gamma-McC_2018_ING-OK.pdf"
    }
}

-- Magnum 7100/7200: PFC, standard working supply 83 l/min at about 159 bar. Do not add transmission/steering
-- flow to the working pump.
vehicles["FS25_caseIH_Magnum7240Pro:magnum7240Pro.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 83, reliefPressureBar = 159
        }
    },
    references = {
        "ModHub 324136 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=324136&title=fs2025",
        "https://ihsg.acepumps.com/caseIh/7210",
        "https://ihsg.acepumps.com/caseIh/7250",
        "Model estimate: 83 l/min effective supply from ACE tractor maximum 22 US gpm, 159 bar from 2300 psi. Pro labels retain family baseline pending exact regional package confirmation."
    }
}

-- Magnum 7100/7200: PFC, standard working supply 83 l/min at about 159 bar. Do not add transmission/steering
-- flow to the working pump.
vehicles["FS25_casemagnum7200Series:magnum7200Series.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 83, reliefPressureBar = 159
        }
    },
    references = {
        "ModHub 318320 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318320&title=fs2025",
        "https://ihsg.acepumps.com/caseIh/7210",
        "https://ihsg.acepumps.com/caseIh/7250",
        "Model estimate: 83 l/min effective supply from ACE tractor maximum 22 US gpm, 159 bar from 2300 psi. Pro labels retain family baseline pending exact regional package confirmation."
    }
}

-- Magnum 7100/7200: PFC, standard working supply 83 l/min at about 159 bar. Do not add transmission/steering
-- flow to the working pump.
vehicles["FS25_caseIHMagnum7240ProDF:magnum7240Pro.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 83, reliefPressureBar = 159
        }
    },
    references = {
        "ModHub 311695 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=311695&title=fs2025",
        "https://ihsg.acepumps.com/caseIh/7210",
        "https://ihsg.acepumps.com/caseIh/7250",
        "Model estimate: 83 l/min effective supply from ACE tractor maximum 22 US gpm, 159 bar from 2300 psi. Pro labels retain family baseline pending exact regional package confirmation."
    }
}

-- Magnum 8900: load-sensing working supply about 110 l/min, 193 bar.
vehicles["FS25_CaseIH_8900Series:8900Series.xml"] = {
    features = {
        year = 1997,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 193
        }
    },
    references = {
        "Year: TractorData: 8950 Magnum production from 1997: https://www.tractordata.com/farm-tractors/001/2/0/1205-caseih-8950.html",
        "ModHub 347950 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=347950&title=fs2025",
        "https://ihsg.acepumps.com/caseIh/8910",
        "https://ihsg.acepumps.com/caseIh/8950",
        "Model estimate: effective 110 l/min from ACE 29 US gpm and 193 bar from 2800 psi."
    }
}

-- International 2+2 3x88/6x88: PFC, effective 68 l/min supply at 183 bar; later Super 70 uses a larger pump.
vehicles["FS25_International_2Plus2Series:IH_EYM_7x88.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 98, reliefPressureBar = 183
        }
    },
    references = {
        "ModHub 335746 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335746&title=fs2025",
        "https://ihsg.acepumps.com/internationalHarvester/3388",
        "https://ihsg.acepumps.com/internationalHarvester/6388",
        "https://ihsg.acepumps.com/internationalHarvester/7488",
        "Model estimate: effective 68/98 l/min from ACE 18/26 US gpm, 183 bar from 2650 psi; nominal displacement flow is not independently confirmed."
    }
}

-- Case Traction King: model-specific gear versus PFC circuits; old 2470/2670/2870 are not LS just because of
-- engine power.
vehicles["FS25_Case_IH_Traction_King_Series:TractionKing.xml"] = {
    features = {
        hydraulics = {
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 91, reliefPressureBar = 155
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            pumpType = "gear", pumpFlowLpm = 64, reliefPressureBar = 141
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            pumpType = "gear", pumpFlowLpm = 64, reliefPressureBar = 141
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            pumpType = "gear", pumpFlowLpm = 83, reliefPressureBar = 141
        }}},
    },
    references = {
        "ModHub 309819 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309819&title=fs2025",
        "https://ihsg.acepumps.com/case/2470",
        "https://ihsg.acepumps.com/case/2670",
        "https://ihsg.acepumps.com/case/2870",
        "https://ihsg.acepumps.com/case/4490",
        "Model estimate: effective supplies rounded from ACE 17/22/24 US gpm, pressures from 2050/2250 psi; no common pump assumed when the model selector is absent."
    }
}

-- New Holland TM175/190: CCLS effective supply 120 l/min, 190 bar; separate from the smaller TM family.
vehicles["FS25_NewHollandTM:TM.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 190
        }
    },
    references = {
        "ModHub 333624 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=333624&title=fs2025",
        "https://ihsg.acepumps.com/newHolland/tm175",
        "https://ihsg.acepumps.com/newHolland/tm190",
        "Model estimate: 120 l/min from ACE 31.8 US gpm, 190 bar from 2750 psi."
    }
}

-- New Holland TM175/190: CCLS effective supply 120 l/min, 190 bar; separate from the smaller TM family.
vehicles["FS25_NewHollandTM:TMSS.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 190
        }
    },
    references = {
        "ModHub 333624 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=333624&title=fs2025",
        "https://ihsg.acepumps.com/newHolland/tm175",
        "https://ihsg.acepumps.com/newHolland/tm190",
        "Model estimate: 120 l/min from ACE 31.8 US gpm, 190 bar from 2750 psi."
    }
}

-- Original Challenger MT635-665 / AGCO 9700 rebrand: keep original powershift hydraulics, not MT600B/C/E
-- data or tuning-scaled flow.
vehicles["FS25_Challenger_Plus:mt655.xml"] = {
    features = {
        year = 2002,
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = true, pumpFlowLpm = 110,
            separateSteeringPump = false, rearLiftCapacityKg = 8935, pumpType = "loadSensing",
            frontLiftCapacityKg = 4000
        }
    },
    references = {
        "Year: TractorData: original Challenger MT655 production from 2002: https://www.tractordata.com/farm-tractors/003/8/3/3831-challenger-mt655.html",
        "ModHub 343695 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=343695&title=fs2025",
        "TractorData: Challenger MT655, 2002-2003 (PFC, 200 bar, total flow 109.8/147.6 l/min, rear lift 8935 kg): https://www.tractordata.com/farm-tractors/003/8/3/3831-challenger-mt655.html",
        "Review estimate: aggregate supply 110 l/min from published standard total 109.8, steering shares this budget; front lift 4000 kg for the original medium-heavy tractor, not a borrowed MT655C specification",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Original Challenger MT635-665 / AGCO 9700 rebrand: keep original powershift hydraulics, not MT600B/C/E
-- data or tuning-scaled flow.
vehicles["FS25_agcoSeries9700:series9700.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = true, pumpFlowLpm = 110,
            separateSteeringPump = false, rearLiftCapacityKg = 8935, pumpType = "loadSensing",
            frontLiftCapacityKg = 4000
        }
    },
    references = {
        "ModHub 297743 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=297743&title=fs2025",
        "TractorData: Challenger MT655, 2002-2003 (PFC, 200 bar, total flow 109.8/147.6 l/min, rear lift 8935 kg): https://www.tractordata.com/farm-tractors/003/8/3/3831-challenger-mt655.html",
        "Review estimate: aggregate supply 110 l/min from published standard total 109.8, steering shares this budget; front lift 4000 kg for the original medium-heavy tractor, not a borrowed MT655C specification",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Caterpillar Challenger 35/45/55: load-sensing architecture confirmed by ACE; uncertain flow retains the
-- ADS estimate.
vehicles["FS25_Challenger35E_55E:challenger35E-55E.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing"
        }
    },
    references = {
        "ModHub 320247 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=320247&title=fs2025",
        "https://ihsg.acepumps.com/caterpillar/35",
        "https://ihsg.acepumps.com/caterpillar/45",
        "https://ihsg.acepumps.com/caterpillar/55"
    }
}

-- Caterpillar Challenger 35/45/55: load-sensing architecture confirmed by ACE; uncertain flow retains the
-- ADS estimate.
vehicles["FS25_Claas_Caterpillar_Challenger35E_55E:challenger35E-55E.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing"
        }
    },
    references = {
        "ModHub 320244 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=320244&title=fs2025",
        "https://ihsg.acepumps.com/caterpillar/35",
        "https://ihsg.acepumps.com/caterpillar/45",
        "https://ihsg.acepumps.com/caterpillar/55"
    }
}

-- Zetor Crystal HD170: gear working pump remains unchanged by the fictional 200 hp/CVT tuning configuration.
vehicles["FS25_Crystal:crystal.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 7953, sharedTransmissionCircuit = true, pumpFlowLpm = 85,
            separateSteeringPump = true, pumpType = "gear"
        }
    },
    references = {
        "ModHub 331810 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=331810&title=fs2025",
        "tractordata.com: Zetor Crystal 170 HD",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Fiat/Hesston 80/90 Series: 1980s mechanical tractor. Fixed-displacement working pump; horsepower tuning
-- must not produce modern LS hydraulics.
vehicles["FS25_fiatSeries180_90JT:series90.xml"] = {
    features = {
        year = 1984,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "Year: TractorData: Fiat 180-90 production from 1984: https://www.tractordata.com/farm-tractors/002/0/2/2021-fiat-180-90.html",
        "ModHub 374429 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=374429&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min and 180 bar for the 115-180 hp 1980s Fiat family, bounded by contemporary mechanical tractors (Valmet 73 l/min, Fendt tandem 72 l/min). Exact Fiat build pump is unconfirmed; no steering/charge flows added."
    }
}

-- Fiat/Hesston 80/90 Series: 1980s mechanical tractor. Fixed-displacement working pump; horsepower tuning
-- must not produce modern LS hydraulics.
vehicles["FS25_New_Holland_90:New_Holland_90.xml"] = {
    features = {
        year = 1992,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    variants = {
        {configurations = {motor = 2}, features = {year = 1993}},
        {configurations = {motor = 3}, features = {year = 1993}},
    },
    references = {
        "Year: New Holland badging on the 110-90 in 1992 and 160/180-90 in 1993: https://www.tractorbook.de/traktoren/new-holland/100-90-110-90-140-90-160-90-180-90/technische-daten/",
        "ModHub 366221 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=366221&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min and 180 bar for the 115-180 hp 1980s Fiat family, bounded by contemporary mechanical tractors (Valmet 73 l/min, Fendt tandem 72 l/min). Exact Fiat build pump is unconfirmed; no steering/charge flows added."
    }
}

-- Fiat/Hesston 80/90 Series: 1980s mechanical tractor. Fixed-displacement working pump; horsepower tuning
-- must not produce modern LS hydraulics.
vehicles["FS25_fiatagriSeriesPack:vehicles/fiat/series80/mediumSeries80.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 323219 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323219&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min and 180 bar for the 115-180 hp 1980s Fiat family, bounded by contemporary mechanical tractors (Valmet 73 l/min, Fendt tandem 72 l/min). Exact Fiat build pump is unconfirmed; no steering/charge flows added."
    }
}

-- Fiat/Hesston 80/90 Series: 1980s mechanical tractor. Fixed-displacement working pump; horsepower tuning
-- must not produce modern LS hydraulics.
vehicles["FS25_fiatagriSeriesPack:vehicles/fiat/series80/series80.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 323219 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323219&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min and 180 bar for the 115-180 hp 1980s Fiat family, bounded by contemporary mechanical tractors (Valmet 73 l/min, Fendt tandem 72 l/min). Exact Fiat build pump is unconfirmed; no steering/charge flows added."
    }
}

-- Fiat/Hesston 80/90 Series: 1980s mechanical tractor. Fixed-displacement working pump; horsepower tuning
-- must not produce modern LS hydraulics.
vehicles["FS25_fiatagriSeriesPack:vehicles/fiat/series90/mediumSeries90.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 323219 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323219&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min and 180 bar for the 115-180 hp 1980s Fiat family, bounded by contemporary mechanical tractors (Valmet 73 l/min, Fendt tandem 72 l/min). Exact Fiat build pump is unconfirmed; no steering/charge flows added."
    }
}

-- Fiat/Hesston 80/90 Series: 1980s mechanical tractor. Fixed-displacement working pump; horsepower tuning
-- must not produce modern LS hydraulics.
vehicles["FS25_fiatagriSeriesPack:vehicles/fiat/series90/series90.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 323219 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323219&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min and 180 bar for the 115-180 hp 1980s Fiat family, bounded by contemporary mechanical tractors (Valmet 73 l/min, Fendt tandem 72 l/min). Exact Fiat build pump is unconfirmed; no steering/charge flows added."
    }
}

-- Fiat/Hesston 80/90 Series: 1980s mechanical tractor. Fixed-displacement working pump; horsepower tuning
-- must not produce modern LS hydraulics.
vehicles["FS25_Fiat1X0_90_DT:series90_dt.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 325544 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=325544&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min and 180 bar for the 115-180 hp 1980s Fiat family, bounded by contemporary mechanical tractors (Valmet 73 l/min, Fendt tandem 72 l/min). Exact Fiat build pump is unconfirmed; no steering/charge flows added."
    }
}

-- Fiat/Hesston 80/90 Series: 1980s mechanical tractor. Fixed-displacement working pump; horsepower tuning
-- must not produce modern LS hydraulics.
vehicles["FS25_Fiatagri_160180_90:Fiatagri160_180.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 312804 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=312804&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min and 180 bar for the 115-180 hp 1980s Fiat family, bounded by contemporary mechanical tractors (Valmet 73 l/min, Fendt tandem 72 l/min). Exact Fiat build pump is unconfirmed; no steering/charge flows added."
    }
}

-- Schlueter 2500 VL / Super Trac: 1980s 240 hp mechanical tractor, not modern high-flow LS; tuning and 3000
-- prototype labels retain the family pump.
vehicles["FS25_Schlueter_2500_VL:schlueter2500VL.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 308184 v1.3.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308184&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min, 180 bar by comparable 1980s mechanical tractor circuits; lower than the contemporary Fendt 72 l/min tandem system. Exact Schlueter factory pump rating unconfirmed."
    }
}

-- Schlueter 2500 VL / Super Trac: 1980s 240 hp mechanical tractor, not modern high-flow LS; tuning and 3000
-- prototype labels retain the family pump.
vehicles["FS25_Schlueter_SuperTrac_2500_VL:schlueter2500VL.xml"] = {
    features = {
        year = 1984,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    references = {
        "Year: Tractorbook: Super Trac 2500 VL from 1984, 3000 TVL prototype from 1988: https://www.tractorbook.de/traktoren/schlueter/supertrac-2500vl-3000tvl/technische-daten/",
        "ModHub 358392 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=358392&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min, 180 bar by comparable 1980s mechanical tractor circuits; lower than the contemporary Fendt 72 l/min tandem system. Exact Schlueter factory pump rating unconfirmed."
    }
}

-- Schlueter 2500 VL / Super Trac: 1980s 240 hp mechanical tractor, not modern high-flow LS; tuning and 3000
-- prototype labels retain the family pump.
vehicles["FS25_schlueter_2500:schlueter2500VL.xml"] = {
    features = {
        year = 1984,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180
        }
    },
    variants = {
        {configurations = {motor = 2}, features = {year = 1988}},
    },
    references = {
        "Year: Tractorbook: Super Trac 2500 VL from 1984, 3000 TVL prototype from 1988: https://www.tractorbook.de/traktoren/schlueter/supertrac-2500vl-3000tvl/technische-daten/",
        "ModHub 354414 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354414&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear, 60 l/min, 180 bar by comparable 1980s mechanical tractor circuits; lower than the contemporary Fendt 72 l/min tandem system. Exact Schlueter factory pump rating unconfirmed."
    }
}

-- Deutz D16006: 1970s articulated mechanical tractor; the engine rating is not evidence of modern LS
-- hydraulics.
vehicles["FS25_deutzFahrD16006:d16006.xml"] = {
    features = {
        year = 1970,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180, rearLiftCapacityKg = 5000
        }
    },
    references = {
        "Year: TractorData: D 16006 production from 1970, after the 1969 presentation: https://www.tractordata.com/farm-tractors/tractor-brands/deutz/deutz-tractors.html",
        "ModHub 351617 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=351617&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear 50 l/min, 180 bar for the earlier 160 hp mechanical tractor, below the later Fendt 72 l/min tandem system. Rear lift 5000 kg for an early 1970s heavy mechanical tractor, not 90% of its articulated chassis mass. Exact D16006 factory specifications unconfirmed."
    }
}

-- Deutz-Fahr AgroStar 6.71/6.81: early 1990s mechanical hydraulic family, not the US-built AgroStar 8.31
-- closed-centre circuit.
vehicles["FS25_deutzAgroStar681:deutzAgroStar681.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 65, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 331163 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=331163&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: gear 65 l/min, 180 bar from contemporary European 150-185 hp mechanical systems (Fendt 72, Valmet 73 l/min); exact AgroStar 6 factory pump unconfirmed."
    }
}

-- Brazilian Valtra BM110/125i: conventional mechanical tractor; engine option must not switch the pump to LS
-- at 120 hp.
vehicles["FS25_Valtra_BM_Seris:seriesBM.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 310670 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310670&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: gear 50 l/min, 180 bar for the 110-125 hp conventional BM family; below the heavier 8050-8750 Mega 73 l/min pump. Exact BM hydraulic package unconfirmed."
    }
}

-- Brazilian MF 275/283/290: conventional gear hydraulics; turbo options retain the original hydraulic
-- hardware.
vehicles["FS25_Massey_ferguson_200:SeriesMF.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 42, reliefPressureBar = 175, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 312290 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=312290&title=fs2025",
        "https://ihsg.acepumps.com/masseyFerguson/3670",
        "Estimate: gear 42 l/min, 175 bar for this older 75-120 hp utility family, below the larger 170 hp MF3670 effective 54.5 l/min open-centre supply. Rear lift 2500 kg for the original 75-100 hp utility chassis; turbo engines do not upgrade its hitch. The XML body mass alone would produce an implausible 5400 kg lift. Exact regional specifications unconfirmed."
    }
}

-- New Holland/Fiat 180-55 crawler: older mechanical field crawler, not modern high-flow LS.
-- Crawler steered by steering clutches and brakes: no hydrostatic steering, no steering oil from the work pump.
vehicles["FS25_NewHolland180_55:newHolland180.xml"] = {
    features = {
        year = 1986,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180,
            powerSteering = false
        }
    },
    references = {
        "Year: ModHub: mod represents the 1986 FiatAgri 180-55 crawler: https://www.farming-simulator.com/mod.php?mod_id=348396&title=fs2025",
        "ModHub 348396 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=348396&title=fs2025",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear 60 l/min, 180 bar by same-era 160-180 hp mechanical agricultural tractors; exact crawler pump specification unconfirmed.",
        "Steering: Fiat/New Holland 55-series field crawler with clutch-and-brake steering; Claude estimate, factory steering data unconfirmed."
    }
}

-- Steyr 9155-9190 original 32-speed family: baseline constant-flow hydraulics. DLG 9170 test measured 52.8
-- l/min and 190 bar, shared transmission oil.
vehicles["FS25_steyr9155_9190:steyr_91XX.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 53, reliefPressureBar = 190, ratedRpm = 2200,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 324428 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=324428&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/steyr-9170.pdf",
        "Model estimate: measured 9170 working supply used as 53 l/min family budget; optional closed-centre 110 l/min package is not inferred without a hydraulic selector."
    }
}

-- Stara ST MAX 150: manufacturer describes demand-controlled hydraulics. Exact pump capacity remains the ADS
-- estimate, including tuned engines.
vehicles["FS25_StaraMax105_150:xml/stMax150.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing"
        }
    },
    references = {
        "ModHub 322696 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=322696&title=fs2025",
        "https://www.stara.com.br/noticias/noticias/st-max-180-e-hercules-15000-a-dupla-eficiente-na-distribuicao",
        "Architecture interpretation: demand-controlled working flow represented by ADS loadSensing. No verified nominal flow/pressure found."
    }
}

-- Landini 6 T4i Roboshift: baseline Active open-centre 88 l/min plus a separate 44 l/min steering pump.
-- Dynamic 123 l/min CCLS is an equipment option.
vehicles["FS25_Landini6_Series:Landini_6Series.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 88, separateSteeringPump = true, rearLiftCapacityKg = 9300,
            frontLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 314458 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314458&title=fs2025",
        "https://www.landini.it/wp-content/uploads/2017/11/brochure-serie-6-7-2016-ing-cpy-2.pdf",
        "Equipment assumption: baseline Active package because no hydraulic-package selector establishes Dynamic; steering supply is not added to implement flow."
    }
}

-- ==========================================================
--                     MODHUB SMALL TRACTOR SECTION
-- ==========================================================

-- Verified ZIP/XML identities from the ModHub small-tractor listing.
-- Packs follow each XML shop category. Unknown fields retain ADS fallback.
-- Explicit estimates distinguish effective flow, model analogies and retrofits
-- from confirmed specifications; tuning alone does not change pump hardware.

-- AgroStar 8.31: original US-built constant-pressure variable pump approximation; not the European AgroStar
-- 6 gear circuit.
vehicles["FS25_AgroStar_831:vehicles/agroStar831/agroStar831.xml"] = {
    features = {
        year = 1993,
        hydraulics = {
            reliefPressureBar = 180, sharedTransmissionCircuit = true, pumpFlowLpm = 87,
            separateSteeringPump = false, pumpType = "loadSensing", rearLiftCapacityKg = 10500
        }
    },
    references = {
        "Year: TractorData: AgroStar 8.31 production from 1993: https://www.tractordata.com/farm-tractors/002/1/2/2122-deutz-fahr-831.html",
        "ModHub 352979 v1.1.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=352979&title=fs2025",
        "profi original AgroStar 8.31 driving report: 87 l/min, 180 bar, lift 10300 daN: https://www.profi.de/panorama/profi-damals/profi-damals-fahrbericht-deutz-fahr-agrostar-831-agrostar-aus-usa-mit-230-ps-32247.html",
        "Review model approximation: constant-pressure variable pump represented by loadSensing",
        "Review estimate: sharedTransmissionCircuit true by original powershift architecture; oil reservoir separation unverified",
        "Claude estimate: separateSteeringPump"
    }
}

-- New Holland T6 Auto Command: original standard 125 l/min CCLS; not a generic gear pump below 120 hp.
vehicles["FS25_newHollandT6:t6_6cyl.xml"] = {
    features = {
        year = 2026,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    variants = {
        {configurations = {design = 1}, features = {year = 2021}},
    },
    references = {
        "Year: ModHub store XML: updated 2026 model is default, inherited design option 1 selects 2021: https://www.farming-simulator.com/mod.php?mod_id=366621&title=fs2025",
        "ModHub 366621 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=366621&title=fs2025",
        "https://media.cnh.com/emea/new-holland/new-holland-launches-t6-auto-command---enhanced-efficiency-and-productivity-in-a-compact-format/s/d98b7b4d-eec3-4f1c-bc07-482c73bcd06c",
        "Equipment assumption: Auto Command family package where the mod represents a CVT; Electro Command base gear packages are not inferred to be CVT hydraulics."
    }
}

-- ==========================================================
--              MODHUB TRACTORS WITH MODEL YEARS ONLY
-- ==========================================================

vehicles["FS25_CaseIHPumaCustom:puma.xml"] = {
    features = {year = 2023},
    references = {
        "ModHub 384060: https://www.farming-simulator.com/mod.php?mod_id=384060&title=fs2025",
        "Year: Case IH: AFS Connect Puma series including the 260 CVXDrive launched in 2023: https://media.cnh.com/north-america/cih-p-products/case-ih-launches-afs-connect-puma-tractor--upgrades-to-existing-models/s/4069b4bc-0ec5-4451-a9db-bbe775ad9aae"
    }
}

vehicles["FS25_SLHSCA:SLH150_190.xml"] = {
    features = {year = 1991},
    variants = {
        {configurations = {motor = 1}, features = {year = 1995}},
        {configurations = {motor = 4}, features = {year = 1992}},
        {configurations = {motor = 1, design = 1}, features = {year = 1998}},
        {configurations = {motor = 1, design = 2}, features = {year = 1998}},
        {configurations = {motor = 3, design = 1}, features = {year = 1998}},
        {configurations = {motor = 3, design = 2}, features = {year = 1998}},
    },
    references = {
        "Year: Lamborghini Racing and Hurlimann Master model years differ from the Same Titan 150/165: https://www.koneviesti.fi/en/konedata/traktorit/lamborghini/lamborghini-150-190-racing-hurlimann-h-61656190-master",
        "ModHub 374837: https://www.farming-simulator.com/mod.php?mod_id=374837&title=fs2025",
        "Year: Konedata: the shared Titan generation began with the 160 in 1991: https://www.koneviesti.fi/en/konedata/traktorit/same/same-titan"
    }
}

vehicles["FS25_fendtVario700JT:vario700.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 377380: https://www.farming-simulator.com/mod.php?mod_id=377380&title=fs2025",
        "Year: Fendt: 714-724 Gen6 with the FendtONE operating system dates from 2020: https://www.fendt.com/int/consultation-purchase/the-100000th-fendt-700-vario"
    }
}

vehicles["FS25_johnDeereSeries7810_2WD:series7810.xml"] = {
    features = {year = 1997},
    references = {
        "ModHub 378494: https://www.farming-simulator.com/mod.php?mod_id=378494&title=fs2025",
        "Year: Profi: 7810 on sale in 1997: https://www.profi.co.uk/test-centre/john-deere-7010/"
    }
}

vehicles["FS25_Steyr_TerrusCVT:terrusCVT.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 377582: https://www.farming-simulator.com/mod.php?mod_id=377582&title=fs2025",
        "Year: Steyr: original 6270/6300 Terrus CVT with S-Tech 700 introduced in 2015: https://media.cnh.com/emea/steyr/terrus-cvt--stunning-new-steyr-flagship-tractor/s/fdaf9a0b-eccb-41c5-922b-cd6d73195f72"
    }
}

vehicles["FS25_FD_FENDT_700:xml/tractor/fendt720_724.xml"] = {
    features = {year = 2025},
    references = {
        "ModHub 376989: https://www.farming-simulator.com/mod.php?mod_id=376989&title=fs2025",
        "Year: Fendt: Gen7.1 expanded DynamicPerformance to the 720-726 in 2025: https://www.fendt.com/int/even-better-more-power-for-fendt-720-726-vario-generation-71"
    }
}

vehicles["FS25_FD_FENDT_700:xml/tractor/fendt720_728.xml"] = {
    features = {year = 2025},
    references = {
        "ModHub 376989: https://www.farming-simulator.com/mod.php?mod_id=376989&title=fs2025",
        "Year: Fendt: Gen7.1 expanded DynamicPerformance to the 720-726 in 2025: https://www.fendt.com/int/even-better-more-power-for-fendt-720-726-vario-generation-71"
    }
}

vehicles["FS25_fendt_700_vario_frontloader:vario700.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 377644: https://www.farming-simulator.com/mod.php?mod_id=377644&title=fs2025",
        "Year: Fendt: 720-728 Vario Gen7 introduced in 2022: https://www.fendt.com/int/the-new-generation-of-the-fendt-700-vario-press-conference-22"
    }
}
