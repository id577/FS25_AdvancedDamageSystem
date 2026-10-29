-- ==========================================================
--              CATALOG: LARGE TRACTORS (tractorsL)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- John Deere 8R 410: closed-centre pressure/flow compensated pump, 227 l/min
-- standard (318 optional), 204 bar, rear hitch 9072 kg at 610 mm.
vehicles["basegame:data/vehicles/johnDeere/series8R/series8R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204,
            ratedRpm = 2100, rearLiftCapacityKg = 9072,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: John Deere 8R 410", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Case IH Magnum (T4B, 374 hp class, Magnum 380): pressure/flow compensated 166 l/min standard (223 / 284 optional),
-- 210 bar, rear lift 9026 kg, front 4275 kg.
vehicles["basegame:data/vehicles/caseIH/magnumT4B/magnumT4B.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210, rearLiftCapacityKg = 9026,
            frontLiftCapacityKg = 4275,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: Case IH Magnum 380", "Claude estimate (pump type)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Case IH Steiger 715 Quadtrac (778 hp): 216 l/min standard (428 optional), rear lift 10092 kg at 610 mm.
-- The source lists no pressure.
vehicles["basegame:data/vehicles/caseIH/quadtrac715/quadtrac715.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 216, rearLiftCapacityKg = 10092,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: Case IH Steiger 715 Quadtrac", "Claude estimate (pump type)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Claas Xerion 12.590/12.650: standard LS pump 220 l/min (445/537 optional), 200 bar,
-- maximum rear lift 13600 kg (10000 kg continuous). The Xerion 5000 front-lift analogy is removed;
-- the game XML has no front three-point implement joint.
vehicles["basegame:data/vehicles/claas/xerion12/xerion12.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, rearLiftCapacityKg = 13600,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"CLAAS Xerion 12 brochure, pp. 26-27 (220/445/537 l/min, 200 bar, rear lift 13600 kg maximum / 10000 continuous): https://www.claas.com/caas/v1/media/1328946/data/738cb304d52f63b9be6f3d4eb853b7c9", "FS25 claas/xerion12/xerion12.xml (front trailer joint only)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Fendt 1100 Vario MT (511-673 hp): variable pump 220 l/min (440 optional), 200 bar,
-- rear three-point high-lift option 9072 kg. Transmission and hydraulic oil supplies are separate.
-- Steering is represented as separate from implement hydraulics because turning is part of the tracked drivetrain.
vehicles["basegame:data/vehicles/fendt/mt1100/mt1100.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, rearLiftCapacityKg = 9072,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Fendt 1100 MT brochure, hydraulics and three-point attachment (9072 kg): https://myagcoafrica.com/crm_assets/brochures/fendt-1100-mt-vario-en.pdf", "Review model approximation: tracked drivetrain steering does not consume the simulated implement steering flow"}
}

-- Fendt 1000 Vario (1038-1050 in the game): variable pump 165 l/min (220/430 optional),
-- 200 bar, front lift 5697 kg. Rear lift 12500 kg remains an estimate; hydraulic oil is separate from transmission oil.
vehicles["basegame:data/vehicles/fendt/vario1000/vario1000.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, rearLiftCapacityKg = 12500,
            frontLiftCapacityKg = 5697,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"TractorData: Fendt 1050 Vario (pump flow, pressure and front lift)", "Fendt 1000 Vario brochure (separate oil supplies): https://www.fendt.com/int/geneva-assets/widget/14290/699834-fendt1000variogen3-2101-pl796-en-web.pdf", "Claude estimate: rearLiftCapacityKg, separateSteeringPump"}
}

-- Fendt 900 Vario Gen7: variable pump 165 l/min (220/430 optional), rear lift about 12650 kg,
-- front about 5690 kg. Hydraulic and transmission oils are separate; 200 bar remains an analogy.
vehicles["basegame:data/vehicles/fendt/vario900/vario900.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, rearLiftCapacityKg = 12650,
            frontLiftCapacityKg = 5690,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Fendt 900 Vario Gen7 API technical data (lift values converted from daN)", "Fendt 900 Vario Gen7 brochure (separate oil supplies): https://dam.agcocorp.com/content/dam/multisite/fendt/marketing/multi-region/documents/marketing-material/brochures/tractors/900-vario-gen7/en/Fendt900VarioGen7_EN_web.pdf", "Claude estimate: reliefPressureBar, separateSteeringPump"}
}

-- John Deere 7R (7R 350 class, 305 hp in the game): 163 l/min standard (223 optional), 204 bar, rear lift 6894 kg
-- at 610 mm (7847 kg optional), front 3488 kg at the ends.
vehicles["basegame:data/vehicles/johnDeere/series7R/series7R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 163, reliefPressureBar = 204, rearLiftCapacityKg = 6894,
            frontLiftCapacityKg = 3488,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: John Deere 7R 350", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- John Deere 8RT: PFC implement pump 227 l/min, 204 bar, rear lift 9072 kg at 610 mm.
-- The hydrostatic tracked steering drive is represented as independent of the implement pump.
vehicles["basegame:data/vehicles/johnDeere/series8RT/series8RT.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204, rearLiftCapacityKg = 9072,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"John Deere 8RT 370 (implement pump and tracked steering): https://www.deere.ca/en/tractors/row-crop-tractors/row-crop-8-family/8rt-370-tractor/", "TractorData: John Deere 8RT 370 (pressure and rear lift)", "Review model approximation: hydrostatic tracked steering does not consume simulated implement steering flow", "Claude estimate: sharedTransmissionCircuit"}
}

-- John Deere 8RX: PFC pump 227 l/min (318 optional), 204 bar, rear lift 9072 kg at 610 mm.
-- The game has a rear three-point hitch; this is not a drawbar-only machine.
vehicles["basegame:data/vehicles/johnDeere/series8RX/series8RX.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 9072,
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"John Deere 8RX 370 factory price pages, code 4032 (9072 kg, base equipment): https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/Tractors_7000-8000_Jan2022.pdf", "TractorData: John Deere 8RX 370: https://www.tractordata.com/farm-tractors/010/6/4/10647-john-deere-8rx-370.html", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- John Deere 9R (440-640 hp, wheeled): 208 l/min standard (416 optional), 200 bar, rear lift 6804 kg at 610 mm.
vehicles["basegame:data/vehicles/johnDeere/series9R/series9R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 208, reliefPressureBar = 200, rearLiftCapacityKg = 6804,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: John Deere 9R 540", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- John Deere 9RX 490-640: PFC pump 208 l/min (416 optional), 200 bar.
-- The game inherits the 9R rear-hitch options; use the smaller published 6804 kg hitch (9072 kg also offered).
vehicles["basegame:data/vehicles/johnDeere/series9RX/series9RX.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 6804,
            pumpType = "loadSensing", pumpFlowLpm = 208, reliefPressureBar = 200,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"John Deere 9RX 540 (208/416 l/min; rear hitch 6804/9072 kg): https://www.deere.ca/en/tractors/4wd-track-tractors/9rx-540/", "FS25 johnDeere/series9RX/series9RX.xml: parentFile series9R/series9R.xml", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- John Deere 9RX 830 (781 hp): closed-centre pressure/flow compensated 212 l/min single pump (424 with dual pumps),
-- 200 bar; drawbar only.
vehicles["basegame:data/vehicles/johnDeere/series9RX830/series9RX830.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 212, reliefPressureBar = 200,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: John Deere 9RX 830", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- New Holland T8 GENESIS: LS pump 166 l/min (282 MegaFlow), 224 bar, rear lift 10927 kg.
-- Dedicated steering supply is estimated from the large-frame CNH tractor architecture; exact game transmission unverified.
vehicles["basegame:data/vehicles/newHolland/t8/t8.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 224, rearLiftCapacityKg = 10927,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Konedata: New Holland T8.320-T8.435", "Review estimate: separateSteeringPump true, dedicated supply by large-frame CNH tractor analogy; exact transmission circuit diagram not found", "Claude estimate: pumpType, sharedTransmissionCircuit"}
}

-- Valtra S286-S416 (sixth generation): load-sensing hydraulics 200 l/min (dual pump optional),
-- 200 bar, rear lift 12000 kg. Transmission and hydraulic oil supplies are separate.
vehicles["basegame:data/vehicles/valtra/sSeries/sSeries.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 200, reliefPressureBar = 200, rearLiftCapacityKg = 12000,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Konedata: Valtra S286-S416 (2023), hydraulic flow, pressure and rear lift", "Valtra S sixth-generation separate oil supplies: https://www.valtra.co.uk/blog/Tractors/new-s-is-the-first-sixth-generation-valtra.html", "Claude estimate: separateSteeringPump"}
}

-- Massey Ferguson 9S: standard ECO hydraulics 205 l/min at 1650 rpm or 270 l/min at 1850 rpm, 200 bar.
-- The 340/400 l/min dual-pump system is an option. Rear lift 12000 kg, front 5000 kg; oil supplies are separate.
-- The solver uses a single flow/rpm pair and does not reproduce both points of the ECO hydraulic curve.
vehicles["basegame:data/vehicles/masseyFerguson/series9S/series9S.xml"] = {
    features = {
        hydraulics = {
            ratedRpm = 1850,
            pumpType = "loadSensing", pumpFlowLpm = 270, reliefPressureBar = 200,
            rearLiftCapacityKg = 12000, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Massey Ferguson 9S launch specification (standard 205/270 l/min, separate oils, front lift 5000 kg): https://www.masseyferguson.com/en_mea/discover-mf/news/news/Massey-Ferguson-introduces-the-new-MF-9S.html", "MF 9S technical table (CCLS, 200 bar, rear lift 12000 kg): https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-9s/2024/A-A-17930_MF_9S_Broch_Eng_V12_UB.pdf", "Claude estimate: separateSteeringPump"}
}
