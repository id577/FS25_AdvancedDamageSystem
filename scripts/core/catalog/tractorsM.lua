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
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 215, rearLiftCapacityKg = 10463,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Case IH Puma brochure, large-frame CVX specifications (150/170 l/min, 10463 kg): https://assets.cnhindustrial.com/caseih/emea/EMEAASSETS/Brochures/GB/17c0033cominb_puma_bro_final_low1.pdf", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Challenger MT635-MT665, original powershift family, not MT600C. MT655 has PFC hydraulics,
-- 200 bar and rear lift 8935 kg at 610 mm. Published total flow is 109.8 l/min (147.6 optional);
-- model aggregate flow is rounded to 110 l/min including steering; estimated front lift is 4000 kg.
vehicles["basegame:data/vehicles/challenger/mt655/mt655.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 8935,
            frontLiftCapacityKg = 4000,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"TractorData: Challenger MT655, 2002-2003 (PFC, 200 bar, total flow 109.8/147.6 l/min, rear lift 8935 kg): https://www.tractordata.com/farm-tractors/003/8/3/3831-challenger-mt655.html", "Review estimate: aggregate supply 110 l/min from published standard total 109.8, steering shares this budget; front lift 4000 kg for the original medium-heavy tractor, not a borrowed MT655C specification", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Deutz-Fahr AgroStar 8.31 (230 hp): 87 l/min, 180 bar, rear lift about 10500 kg.
-- The actual system is closed-centre constant-pressure with an axial-piston variable pump.
-- ADS loadSensing is only a variable-pump approximation; the Agrotron 230 specification is not applicable.
-- Oil sharing is estimated as common for the original powershift tractor; a reservoir diagram is still needed.
vehicles["basegame:data/vehicles/deutzFahr/agroStar831/agroStar831.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 87, reliefPressureBar = 180, rearLiftCapacityKg = 10500,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"profi original AgroStar 8.31 driving report: 87 l/min, 180 bar, lift 10300 daN: https://www.profi.de/panorama/profi-damals/profi-damals-fahrbericht-deutz-fahr-agrostar-831-agrostar-aus-usa-mit-230-ps-32247.html", "Review model approximation: constant-pressure variable pump represented by loadSensing", "Review estimate: sharedTransmissionCircuit true by original powershift architecture; oil reservoir separation unverified", "Claude estimate: separateSteeringPump"}
}

-- Deutz-Fahr 7250 TTV HD: LS pump 120 l/min (160/210 optional), separate 58 l/min steering pump.
-- The Clean Oil system separates transmission oil from working hydraulics; retained hitch values are regional specifications.
vehicles["basegame:data/vehicles/deutzFahr/series7/series7.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, rearLiftCapacityKg = 11000,
            frontLiftCapacityKg = 5500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Deutz-Fahr model brochure (separate steering pump and Clean Oil): https://deutz-fahramerica.com/wp-content/uploads/7250-Spec-pages.pdf", "Konedata: model hydraulic flow, pressure and hitch values"}
}

-- Deutz-Fahr 8280 TTV: LS pump 120 l/min (160/210 optional), separate 58 l/min steering pump.
-- The Clean Oil system separates transmission oil from working hydraulics; retained hitch values are regional specifications.
vehicles["basegame:data/vehicles/deutzFahr/series8/series8.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, rearLiftCapacityKg = 11100,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Deutz-Fahr model brochure (separate steering pump and Clean Oil): https://www.deutz-fahr.com/media/308.8517.3.4-1_Serie_8_Stage_V_EN.pdf", "Konedata: model hydraulic flow, pressure and hitch values"}
}

-- John Deere 6R 145/155/165/185 (mid frame in manufacturer terminology): PFC pump 114 l/min,
-- 155 optional (retained). Rear lift 4200 kg through the full OECD 610 mm range; front about 3300 kg through range.
vehicles["basegame:data/vehicles/johnDeere/series6R/series6RLarge.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 155, rearLiftCapacityKg = 4200, frontLiftCapacityKg = 3299,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"John Deere 6R brochure, mid-frame 6R 145-185 table (114/155 l/min, rear 4200 kg at 610 mm, front 3300 kg through range): https://www.deere.com/assets/pdfs/common/products/tractors/jd1448-6r-brochure-2021.pdf", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- John Deere 6R extra large (6R 250, 281 hp boosted): 160 l/min standard (195 optional), 205 bar,
-- rear lift 6999 kg at 610 mm, front 4399 kg.
vehicles["basegame:data/vehicles/johnDeere/series6R/series6RExtraLarge.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 160, reliefPressureBar = 205, rearLiftCapacityKg = 6999,
            frontLiftCapacityKg = 4399,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: John Deere 6R 250", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Kubota M8: CCLS implement pump 120 l/min (160 optional); steering/operating supply 42 l/min.
-- Rear lift 5660 kg at 610 mm is retained from early M8 specifications; later brochures list a different hitch rating.
vehicles["basegame:data/vehicles/kubota/seriesM8/seriesM8.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, rearLiftCapacityKg = 5660, frontLiftCapacityKg = 3999,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Kubota M8 brochure, steering/operating flow 42 l/min and implement pump 120/160 l/min: https://www.kubotausa.com/docs/default-source/brochure-sheets/m8-brochureupdate.pdf?sfvrsn=1c788cad_3", "TractorData: Kubota M8-181 (early rear/front hitch ratings)", "Review inference: separateSteeringPump from separate steering/operating and implement flow specifications", "Claude estimate: sharedTransmissionCircuit"}
}

-- Massey Ferguson 7S Dyna-VT (the game uses CVT): LS pump 110 l/min, 200 bar, rear lift 9600 kg.
-- Dyna-VT has separate transmission/hydraulic oil; Dyna-6 specifications must not determine this flag.
vehicles["basegame:data/vehicles/masseyFerguson/series7S/series7S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 9600,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Konedata: Massey Ferguson 7S.155-7S.210 (hydraulics and lift)", "MF product specialist interview, Dyna-VT separate reservoirs: https://www.agriculture.com/machinery/tractors/exclusive-first-look-massey-ferguson-introduces-6s-and-7s-series-tractors", "Claude estimate: separateSteeringPump"}
}

-- McCormick X8 VT-Drive: LS implement pump 157 l/min (212 optional), separate steering pump 115 l/min.
-- Rear lift 12000 kg, front 5000 kg; transmission and working hydraulic reservoirs are separate.
vehicles["basegame:data/vehicles/mcCormick/x8VTDrive/x8VTDrive.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 157, reliefPressureBar = 206, rearLiftCapacityKg = 12000,
            frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"McCormick X8 specification (157/212 l/min, steering pump 115 l/min, lift 12000/5000 kg): https://www.mccormick.it/wp-content/uploads/2018/11/McCormick_X8_SpecSheet_2019.pdf", "McCormick X8 independent hydraulic reservoir: https://www.mccormick.it/za/product-za/x8-series/", "Konedata: McCormick X8 (retained pressure 206 bar)"}
}

-- New Holland T7 LWB PLM Intelligence (T7.220-T7.260 class): 120 or 150 l/min, 215 bar, lift 8647 kg
-- (10463 kg for the upper models). 150 l/min and 10463 kg are used as the typical upper-range specification.
vehicles["basegame:data/vehicles/newHolland/t7/t7.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 215, rearLiftCapacityKg = 10463,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"Konedata: New Holland T7.170-T7.260", "Claude estimate (choice within the range)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Steyr Absolut CVT 6200-6280: standard LS pump 150 l/min (170 optional).
-- Retained 205 bar and 9902 kg lift differ by less than 10% from the current 215 bar / 10464 kg specification.
vehicles["basegame:data/vehicles/steyr/absolut/absolut.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 205, rearLiftCapacityKg = 9902,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"STEYR Absolut CVT specification (150/170 l/min, 215 bar, 10464 kg): https://assets.cnhindustrial.com/steyr/assets/Agriculture/Products/Tractors/Absolut%20Series/NEUE%206280%20ABSOLUT%20CVT/Brochures/2023/23s0001-cominb_absolut_p32_low.pdf", "TractorData: Steyr 6190 CVT (retained pressure/lift analogy)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Valtra T195-T255 Active/Versu/Direct: LS pump 115 l/min (160/200 optional), 210 bar,
-- rear lift 8100 kg (9500 optional). These variants have separate transmission and hydraulic oil.
vehicles["basegame:data/vehicles/valtra/tSeries/tSeries.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 115, reliefPressureBar = 210, rearLiftCapacityKg = 8100,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Konedata: Valtra T145-T235 (2021), hydraulic ratings", "Valtra 2025 model range, Active/Versu/Direct oil separation: https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2025/Valtra_Modelrange_brochure_2025_UK_screen-0201.pdf", "Claude estimate: separateSteeringPump"}
}

-- Zetor Crystal HD (170 HD, 171 hp): open-centre 85 l/min, rear lift 7953 kg. The source lists no pressure.
vehicles["basegame:data/vehicles/zetor/crystal/crystal.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 85, rearLiftCapacityKg = 7953,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: Zetor Crystal 170 HD", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Fendt 700 Vario Gen7 (720-728 in the game): variable pump 165 l/min standard (220 optional), 1700 rpm.
-- Rear lift 11050 daN (11268 kgf), front 5300 daN (5404 kgf). Transmission/hydraulic oil supplies are separate.
-- Lift ratings are maximum forces converted from daN, not permissible transported implement masses.
vehicles["basegame:data/vehicles/fendt/vario700/vario700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700,
            rearLiftCapacityKg = 11268, frontLiftCapacityKg = 5404,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Fendt 700 Vario Gen7 technical data (165/220 l/min, 11050/5300 daN), converted with g=9.80665: https://www.fendt.com/uk/geneva-assets/article/150812/905890-fendt700variogen7-2201-td-en-web-v4.pdf", "Fendt Gen7 brochure (1700 rpm, separate oil supplies): https://www.fendt.com/int/geneva-assets/article/154383/904139-fendt700variogen7-2201-en-web-v4.pdf", "Claude estimate: separateSteeringPump"}
}
