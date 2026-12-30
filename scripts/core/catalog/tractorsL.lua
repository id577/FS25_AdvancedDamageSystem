-- ==========================================================
--              CATALOG: LARGE TRACTORS (tractorsL)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- John Deere 8R 410: closed-centre pressure/flow compensated pump, 227 l/min
-- standard (318 optional), 204 bar, rear hitch 9072 kg at 610 mm.
vehicles["basegame:data/vehicles/johnDeere/series8R/series8R.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204,
            ratedRpm = 2100, rearLiftCapacityKg = 9072,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://www-cm-us.deere.com/en-us/products-solutions/tractors/row-crop-4wd-tractors/8-series-tractors",
        "Cold start: Deere 8R family, ether kit BRE10598 or intake grid heater: https://shop.deere.com/us/product/BRE10598%3A-Cold-Weather-Starting-Solenoid-Kit/p/BRE10598",
        "tractordata.com: John Deere 8R 410",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Case IH Magnum (T4B, 374 hp class, Magnum 380): pressure/flow compensated 166 l/min standard (223 / 284 optional),
-- 210 bar, rear lift 9026 kg, front 4275 kg.
vehicles["basegame:data/vehicles/caseIH/magnumT4B/magnumT4B.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true, dieselParticulateFilter = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210, rearLiftCapacityKg = 9026,
            frontLiftCapacityKg = 4275,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Stage IV SCR without DPF: https://www.caseih.com/en/africamiddleeast/our-innovations/engine-technology/about-performance-efficiency",
        "Cold start: Case IH Magnum AFS Connect operator manual, intake grid heater: https://www.scribd.com/document/845671351/Operator-s-Manual-Case380",
        "tractordata.com: Case IH Magnum 380",
        "Claude estimate (pump type)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Case IH Steiger 715 Quadtrac (778 hp): 216 l/min standard (428 optional), rear lift 10092 kg at 610 mm.
-- The source lists no pressure.
vehicles["basegame:data/vehicles/caseIH/quadtrac715/quadtrac715.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 216, rearLiftCapacityKg = 10092,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {"tractordata.com: Case IH Steiger 715 Quadtrac", "Claude estimate (pump type)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Claas Xerion 12.590/12.650: standard LS pump 220 l/min (445/537 optional), 200 bar,
-- maximum rear lift 13600 kg (10000 kg continuous). The Xerion 5000 front-lift analogy is removed;
-- the game XML has no front three-point implement joint.
vehicles["basegame:data/vehicles/claas/xerion12/xerion12.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, rearLiftCapacityKg = 13600,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {"CLAAS Xerion 12 brochure, pp. 26-27 (220/445/537 l/min, 200 bar, rear lift 13600 kg maximum / 10000 continuous): https://www.claas.com/caas/v1/media/1328946/data/738cb304d52f63b9be6f3d4eb853b7c9", "FS25 claas/xerion12/xerion12.xml (front trailer joint only)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Fendt 1100 Vario MT (511-673 hp): variable pump 220 l/min (440 optional), 200 bar,
-- rear three-point high-lift option 9072 kg. Transmission and hydraulic oil supplies are separate.
-- Steering is represented as separate from implement hydraulics because turning is part of the tracked drivetrain.
vehicles["basegame:data/vehicles/fendt/mt1100/mt1100.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, rearLiftCapacityKg = 9072,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {"Fendt 1100 MT brochure, hydraulics and three-point attachment (9072 kg): https://myagcoafrica.com/crm_assets/brochures/fendt-1100-mt-vario-en.pdf", "Review model approximation: tracked drivetrain steering does not consume the simulated implement steering flow"}
}

-- Fendt 1000 Vario (1038-1050 in the game): variable pump 165 l/min (220/430 optional),
-- 200 bar, front lift 5697 kg. Rear lift 12500 kg remains an estimate; hydraulic oil is separate from transmission oil.
vehicles["basegame:data/vehicles/fendt/vario1000/vario1000.xml"] = {
    features = {
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, rearLiftCapacityKg = 12500,
            frontLiftCapacityKg = 5697,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://api.fendt.com/techdata/GB/en/1152748/Fendt-1000-Vario",
        "TractorData: Fendt 1050 Vario (pump flow, pressure and front lift)", "Fendt 1000 Vario brochure (separate oil supplies): https://www.fendt.com/int/geneva-assets/widget/14290/699834-fendt1000variogen3-2101-pl796-en-web.pdf", "Claude estimate: rearLiftCapacityKg, separateSteeringPump"}
}

-- Fendt 900 Vario Gen7: variable pump 165 l/min (220/430 optional), rear lift about 12650 kg,
-- front about 5690 kg. Hydraulic and transmission oils are separate; 200 bar remains an analogy.
vehicles["basegame:data/vehicles/fendt/vario900/vario900.xml"] = {
    features = {
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, rearLiftCapacityKg = 12650,
            frontLiftCapacityKg = 5690,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://api.fendt.com/techdata/GB/en/1153774",
        "Fendt 900 Vario Gen7 API technical data (lift values converted from daN)", "Fendt 900 Vario Gen7 brochure (separate oil supplies): https://dam.agcocorp.com/content/dam/multisite/fendt/marketing/multi-region/documents/marketing-material/brochures/tractors/900-vario-gen7/en/Fendt900VarioGen7_EN_web.pdf", "Claude estimate: reliefPressureBar, separateSteeringPump"}
}

-- John Deere 7R (7R 350 class, 305 hp in the game): 163 l/min standard (223 optional), 204 bar, rear lift 6894 kg
-- at 610 mm (7847 kg optional), front 3488 kg at the ends.
vehicles["basegame:data/vehicles/johnDeere/series7R/series7R.xml"] = {
    features = {
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 163, reliefPressureBar = 204, rearLiftCapacityKg = 6894,
            frontLiftCapacityKg = 3488,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {components = {glowPlugSet = true}}},
        {configurations = {motor = 2}, features = {components = {glowPlugSet = false}}},
        {configurations = {motor = 3}, features = {components = {glowPlugSet = false}}},
        {configurations = {motor = 4}, features = {components = {glowPlugSet = false}}},
        {configurations = {motor = 5}, features = {components = {glowPlugSet = false}}},
    },
    references = {
        "DPF: https://www.deere.com/assets/pdfs/region-1/products/tractors/7R_Brochure.pdf#page=40",
        "Cold start: Deere 7R 270 uses the 6.8 L PSS. The 290-350 use the 9.0 L PVS with ether starting aid: https://www.deere.ca/assets/pdfs/common/products/tractors/7r-tractor-brochure.pdf#page=19",
        "Cold start: Deere PSS 6068 Stage V glow plugs: https://www.deere.com.au/en/industrial-engines/final-tier-4-stage-v/6068ci550/",
        "Cold start: Deere ether starting aid applications: https://shop.deere.com/us/product/RE556468%3A-80%25-Premium-Ether-Starting-Aid%2C-198-gram--7-Oz-/p/RE556468",
        "tractordata.com: John Deere 7R 350",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 8RT: PFC implement pump 227 l/min, 204 bar, rear lift 9072 kg at 610 mm.
-- The hydrostatic tracked steering drive is represented as independent of the implement pump.
vehicles["basegame:data/vehicles/johnDeere/series8RT/series8RT.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204, rearLiftCapacityKg = 9072,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://www-cm-us.deere.com/en-us/products-solutions/tractors/row-crop-4wd-tractors/8-series-tractors",
        "Cold start: Deere 8R family, ether kit BRE10598 or intake grid heater: https://shop.deere.com/us/product/BRE10598%3A-Cold-Weather-Starting-Solenoid-Kit/p/BRE10598",
        "John Deere 8RT 370 (implement pump and tracked steering): https://www.deere.ca/en/tractors/row-crop-tractors/row-crop-8-family/8rt-370-tractor/",
        "TractorData: John Deere 8RT 370 (pressure and rear lift)",
        "Review model approximation: hydrostatic tracked steering does not consume simulated implement steering flow",
        "Claude estimate: sharedTransmissionCircuit"
    }
}

-- John Deere 8RX: PFC pump 227 l/min (318 optional), 204 bar, rear lift 9072 kg at 610 mm.
-- The game has a rear three-point hitch; this is not a drawbar-only machine.
vehicles["basegame:data/vehicles/johnDeere/series8RX/series8RX.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            rearLiftCapacityKg = 9072,
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://www-cm-us.deere.com/en-us/products-solutions/tractors/row-crop-4wd-tractors/8-series-tractors",
        "Cold start: Deere 8R family, ether kit BRE10598 or intake grid heater: https://shop.deere.com/us/product/BRE10598%3A-Cold-Weather-Starting-Solenoid-Kit/p/BRE10598",
        "John Deere 8RX 370 factory price pages, code 4032 (9072 kg, base equipment): https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/Tractors_7000-8000_Jan2022.pdf",
        "TractorData: John Deere 8RX 370: https://www.tractordata.com/farm-tractors/010/6/4/10647-john-deere-8rx-370.html",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 9R (440-640 hp, wheeled): 208 l/min standard (416 optional), 200 bar, rear lift 6804 kg at 610 mm.
vehicles["basegame:data/vehicles/johnDeere/series9R/series9R.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 208, reliefPressureBar = 200, rearLiftCapacityKg = 6804,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://shop.deere.com/us/product/TA17727%3A-DPF-Sensor-Heat-Shield/p/TA17727",
        "Cold start: Deere ether starting aid applications: https://shop.deere.com/us/product/RE556468%3A-80%25-Premium-Ether-Starting-Aid%2C-198-gram--7-Oz-/p/RE556468",
        "tractordata.com: John Deere 9R 540",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 9RX 490-640: PFC pump 208 l/min (416 optional), 200 bar.
-- The game inherits the 9R rear-hitch options; use the smaller published 6804 kg hitch (9072 kg also offered).
vehicles["basegame:data/vehicles/johnDeere/series9RX/series9RX.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            rearLiftCapacityKg = 6804,
            pumpType = "loadSensing", pumpFlowLpm = 208, reliefPressureBar = 200,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://shop.deere.com/us/product/TA17727%3A-DPF-Sensor-Heat-Shield/p/TA17727",
        "Cold start: Deere ether starting aid applications: https://shop.deere.com/us/product/RE556468%3A-80%25-Premium-Ether-Starting-Aid%2C-198-gram--7-Oz-/p/RE556468",
        "John Deere 9RX 540 (208/416 l/min; rear hitch 6804/9072 kg): https://www.deere.ca/en/tractors/4wd-track-tractors/9rx-540/",
        "FS25 johnDeere/series9RX/series9RX.xml: parentFile series9R/series9R.xml",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 9RX 830 (781 hp): closed-centre pressure/flow compensated 212 l/min single pump (424 with dual pumps),
-- 200 bar; drawbar only.
vehicles["basegame:data/vehicles/johnDeere/series9RX830/series9RX830.xml"] = {
    features = {
        year = 2025,
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 212, reliefPressureBar = 200,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Year: Deere introduced the 9RX 710/770/830 for model year 2025: https://www.prnewswire.com/news-releases/john-deere-announces-major-product-launch-at-commodity-classic-302074221.html",
        "Cold start: Deere 9RX 710, 770 and 830 automatic ether starting system, pp. 3588, 3616 and 3645: https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/Tractors_6000s-9000s_Less%20PUKS_01Nov2024.pdf#page=3588",
        "tractordata.com: John Deere 9RX 830",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- New Holland T8 GENESIS: LS pump 166 l/min (282 MegaFlow), 224 bar, rear lift 10927 kg.
-- Dedicated steering supply is estimated from the large-frame CNH tractor architecture; exact game transmission unverified.
vehicles["basegame:data/vehicles/newHolland/t8/t8.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 224, rearLiftCapacityKg = 10927,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: New Holland Genesis T8 factory equipment, intake grid heater: https://www.kanequip.com/assets/StateContracts/New%20Holland%20US%20Genesis%20T8%20Series%20Price%20Pages%2010-01-16.pdf#page=2",
        "Konedata: New Holland T8.320-T8.435",
        "Review estimate: separateSteeringPump true, dedicated supply by large-frame CNH tractor analogy; exact transmission circuit diagram not found",
        "Claude estimate: pumpType, sharedTransmissionCircuit"
    }
}

-- Valtra S286-S416 (sixth generation): load-sensing hydraulics 200 l/min (dual pump optional),
-- 200 bar, rear lift 12000 kg. Transmission and hydraulic oil supplies are separate.
vehicles["basegame:data/vehicles/valtra/sSeries/sSeries.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 200, reliefPressureBar = 200, rearLiftCapacityKg = 12000,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Valtra S286-S416 Stage V 84 LXTN-D5: https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2023/Valtra-S6-brochure-en-2023-screen.pdf#page=31",
        "Cold start: AGCO Power Stage V tractor engine manual, 84 series inlet air heater: https://www.scribd.com/document/966958656/855-emm-stage5",
        "Konedata: Valtra S286-S416 (2023), hydraulic flow, pressure and rear lift",
        "Valtra S sixth-generation separate oil supplies: https://www.valtra.co.uk/blog/Tractors/new-s-is-the-first-sixth-generation-valtra.html",
        "Claude estimate: separateSteeringPump"
    }
}

-- Massey Ferguson 9S: standard ECO hydraulics 205 l/min at 1650 rpm or 270 l/min at 1850 rpm, 200 bar.
-- The 340/400 l/min dual-pump system is an option. Rear lift 12000 kg, front 5000 kg; oil supplies are separate.
-- The solver uses a single flow/rpm pair and does not reproduce both points of the ECO hydraulic curve.
vehicles["basegame:data/vehicles/masseyFerguson/series9S/series9S.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            ratedRpm = 1850,
            pumpType = "loadSensing", pumpFlowLpm = 270, reliefPressureBar = 200,
            rearLiftCapacityKg = 12000, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: MF 9S Stage V AGCO Power 8.4 L: https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-9s/A-A-17930_MF_9S_Broch_Eng_V3_2024_UB1.pdf#page=4",
        "Cold start: AGCO Power Stage V tractor engine manual, 84 series inlet air heater: https://www.scribd.com/document/966958656/855-emm-stage5",
        "Massey Ferguson 9S launch specification (standard 205/270 l/min, separate oils, front lift 5000 kg): https://www.masseyferguson.com/en_mea/discover-mf/news/news/Massey-Ferguson-introduces-the-new-MF-9S.html",
        "MF 9S technical table (CCLS, 200 bar, rear lift 12000 kg): https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-9s/2024/A-A-17930_MF_9S_Broch_Eng_V12_UB.pdf",
        "Claude estimate: separateSteeringPump"
    }
}

-- ==========================================================
--                  MODHUB LARGE TRACTORS
-- ==========================================================

-- Model years fill gaps in Vehicle Years 1.0.0.6 by exact store XML.
-- Year-only entries leave construction fields to the usual XML/estimate fallback.
-- Oil volume available to implements is not tank capacity.
-- Standard pumps are used unless a verified in-mod selector identifies an upgrade.
-- Engine tuning, colours and tyre choices alone do not imply a larger hydraulic pump.

-- New Holland T7 XD (ModHub 355140, ZIP v1.1.0.2).
-- T7 XD: standard CCLS 220 l/min, not the optional 360 l/min MegaFlow system; pressure unconfirmed.
vehicles["FS25_NH_T7_XD:t7xd.xml"] = {
    features = {
        year = 2025,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, ratedRpm = 2000, rearLiftCapacityKg = 11760,
            frontLiftCapacityKg = 5800
        }
    },
    references = {
        "Year: New Holland introduced the T7 XD series at Agritechnica 2025: https://media.cnh.com/EMEA/agritechnica-2025/new-holland-enters-new-tractor-category-with-powerful-t7-xd--designed-with-versatility-that-answers-/s/fea50b58-5d2b-42dd-8b87-d3c9b449375a",
        "ModHub 355140 v1.1.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=355140&title=fs2025",
        "https://www.tractor-verschueren.be/sites/default/files/2025-11/Brochure-NH-T7_XD_eng.pdf"
    }
}

-- CLAAS AXION 960-920 (ModHub 375241, ZIP v1.0.0.1).
-- AXION 900: standard 150 l/min LS circuit (220 optional). Model-dependent lift ratings remain unknown.
vehicles["FS25_claasAxion960:axion900.xml"] = {
    features = {
        year = 2018,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 200
        }
    },
    references = {
        "Year: AXION 920-960 refresh with the 445 hp AXION 960, introduced for 2018: https://www.terre-net.fr/2017/article/128779/claas-arion-510-arion-610-et-660-axion-960-les-nouveaux-modeles-pour-2018",
        "ModHub 375241 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=375241&title=fs2025",
        "https://www.farminguk.com/images/brochures/901_1.pdf",
        "https://www.claas.com/en-ae/agricultural-machinery/tractors/axion-900-lrc"
    }
}

-- CLAAS AXION 960-920 (ModHub 375241, ZIP v1.0.0.1).
-- AXION 900: standard 150 l/min LS circuit (220 optional). Model-dependent lift ratings remain unknown.
vehicles["FS25_claasAxion960:axion900P.xml"] = {
    features = {
        year = 2018,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 200
        }
    },
    references = {
        "Year: AXION 920-960 refresh with the 445 hp AXION 960, introduced for 2018: https://www.terre-net.fr/2017/article/128779/claas-arion-510-arion-610-et-660-axion-960-les-nouveaux-modeles-pour-2018",
        "ModHub 375241 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=375241&title=fs2025",
        "https://www.farminguk.com/images/brochures/901_1.pdf",
        "https://www.claas.com/en-ae/agricultural-machinery/tractors/axion-900-lrc"
    }
}

-- Massey Ferguson 9S (ModHub 376251, ZIP v1.0.0.0).
-- MF 9S: standard single-pump ECO curve represented at 270 l/min / 1850 rpm; separate oils; no dual-pump upgrade inferred.
vehicles["FS25_masseyFergusonSeries9S:series9S.xml"] = {
    features = {
        year = 2024,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 270, ratedRpm = 1850, reliefPressureBar = 200,
            rearLiftCapacityKg = 12000, frontLiftCapacityKg = 5000, sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: MF 9S series launched at Agritechnica 2023 for delivery in 2024: https://candotractors.com/wp-content/uploads/2023/12/Issue-3-web.pdf#page=3",
        "ModHub 376251 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=376251&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-9s/2024/A-A-17930_MF_9S_Broch_Eng_V12_UB.pdf",
        "https://www.masseyferguson.com/en_mea/discover-mf/news/news/Massey-Ferguson-introduces-the-new-MF-9S.html"
    }
}

-- CLAAS AXION 920-960 (ModHub 313740, ZIP v1.0.0.2).
-- AXION 900: standard 150 l/min LS circuit (220 optional). Model-dependent lift ratings remain unknown.
vehicles["FS25_Claas_Axion_900:axion900.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 313740 v1.0.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=313740&title=fs2025",
        "https://www.farminguk.com/images/brochures/901_1.pdf",
        "https://www.claas.com/en-ae/agricultural-machinery/tractors/axion-900-lrc"
    }
}

-- John Deere 7R (ModHub 343773, ZIP v1.2.0.0).
-- 7R MY2020/2021: standard 63 cc pump, 162 l/min (85 cc / 223 l/min optional).
vehicles["FS25_JohnDeere7R_SLM:series7R.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 162, reliefPressureBar = 204, ratedRpm = 2100,
            frontLiftCapacityKg = 3488
        }
    },
    references = {
        "Year: Deere model year 2021 lineup introduced the 7R 350: https://www.tractordata.com/news/2020/07/deere-7r-8r-tractor-updates-2021.html",
        "ModHub 343773 v1.2.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=343773&title=fs2025",
        "https://www.deere.com.au/assets/pdfs/common/products/tractors/7r-tractor-brochure.pdf"
    }
}

-- Fendt 900 Vario Gen6/7 (ModHub 336140, ZIP v1.2.0.0).
-- 900 Vario Gen6/7: standard LS 165 l/min at the 1700 rpm rated engine speed; separate transmission/work oils.
vehicles["FS25_Fendt900VarioSeries:i3d/vario900Gen6.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, ratedRpm = 1700,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 336140 v1.2.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=336140&title=fs2025",
        "https://www.fendt.com/us/geneva-assets/widget/14292/745917-ft900-vario-brochure-2022.pdf",
        "https://sengs.com.au/wp-content/uploads/2021/10/2101-B2B_Vorstellung_900_Vario_Gen7-EN_FINAL.pdf"
    }
}

-- Fendt 900 Vario Gen6/7 (ModHub 336140, ZIP v1.2.0.0).
-- 900 Vario Gen6/7: standard LS 165 l/min at the 1700 rpm rated engine speed; separate transmission/work oils.
vehicles["FS25_Fendt900VarioSeries:i3d/vario900Gen7.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, ratedRpm = 1700,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 336140 v1.2.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=336140&title=fs2025",
        "https://www.fendt.com/us/geneva-assets/widget/14292/745917-ft900-vario-brochure-2022.pdf",
        "https://sengs.com.au/wp-content/uploads/2021/10/2101-B2B_Vorstellung_900_Vario_Gen7-EN_FINAL.pdf"
    }
}

-- Fendt 900 Vario Gen6/7 (ModHub 336140, ZIP v1.2.0.0).
-- 900 Vario Gen6/7: standard LS 165 l/min at the 1700 rpm rated engine speed; separate transmission/work oils.
vehicles["FS25_Fendt900VarioSeries:i3d/vario900Gen7_50000.xml"] = {
    features = {
        year = 2026,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, ratedRpm = 1700,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: Fendt launched the 50,000th-unit special edition in 2026: https://www.fendt.com/int/fendt-celebrates-its-50000th-fendt-900-vario-with-a-limited-edition-special-model",
        "ModHub 336140 v1.2.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=336140&title=fs2025",
        "https://www.fendt.com/us/geneva-assets/widget/14292/745917-ft900-vario-brochure-2022.pdf",
        "https://sengs.com.au/wp-content/uploads/2021/10/2101-B2B_Vorstellung_900_Vario_Gen7-EN_FINAL.pdf"
    }
}

-- Case IH Magnum CVX Series (ModHub 368952, ZIP v1.0.0.1).
-- Magnum 340/380/400: standard PFC 166 l/min, 210 bar. Factory brochure; optional high-flow pumps and hitch capacities not inferred.
vehicles["FS25_magnumCVX:magnum.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210
        }
    },
    references = {
        "Year: Case IH introduced the European Stage IV Magnum 340/380 CVX for model year 2015: https://media.cnh.com/emea/case-ih/case-ih-presents-the-new-magnum-cvx/s/0c7c48b3-c71d-4713-9207-7e82b952db3a",
        "ModHub 368952 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=368952&title=fs2025",
        "https://fliphtml5.com/csdp/zeqx/Magnum_NZ_1394E1D3/",
        "https://fliphtml5.com/csdp/ttgu/Magnum_AP5103C_INB/"
    }
}

-- Fendt 800 Vario Gen5 (ModHub 338088, ZIP v1.1.0.1).
-- 800 Vario Gen5: standard variable pump 165 l/min, 11682/5300 kg lifts; unconfirmed pressure and oil circuit omitted.
vehicles["FS25_Fendt800VarioGen5:i3d/vario800Gen5.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700, rearLiftCapacityKg = 11682,
            frontLiftCapacityKg = 5300
        }
    },
    references = {
        "ModHub 338088 v1.1.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=338088&title=fs2025",
        "https://api.fendt.com/techdata/GB/en/1519888/Fendt-800-Vario-Gen5",
        "https://www.fendt.com/uk/agricultural-machinery/tractors/fendt-800-vario"
    }
}

-- CLAAS Xerion 3000 Series (ModHub 337834, ZIP v1.1.0.0).
-- XERION 3300/3800: work pump 190 l/min at 200 bar, second pump for steering/brakes; lifts converted from 117/80 kN.
vehicles["FS25_CLAAS_Xerion_3000_series:xerion_tracvc.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 190, reliefPressureBar = 200, rearLiftCapacityKg = 11931,
            frontLiftCapacityKg = 8158, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 337834 v1.1.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=337834&title=fs2025",
        "https://www.farminguk.com/images/brochures/153_1.pdf"
    }
}

-- Fendt 900 Vario (ModHub 335716, ZIP v1.0.1.0).
-- 900 Vario Gen6/7: standard LS 165 l/min at the 1700 rpm rated engine speed; separate transmission/work oils.
vehicles["FS25_Fendt900:vario900/vario900.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, ratedRpm = 1700,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: Fendt 900 Vario Gen7 introduced in 2021, identified by the FendtONE cab: https://www.fendt.com/int/fendtone-fendt-500-900-1000-vario-2021",
        "ModHub 335716 v1.0.1.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=335716&title=fs2025",
        "https://www.fendt.com/us/geneva-assets/widget/14292/745917-ft900-vario-brochure-2022.pdf",
        "https://sengs.com.au/wp-content/uploads/2021/10/2101-B2B_Vorstellung_900_Vario_Gen7-EN_FINAL.pdf"
    }
}

-- Fendt 900 Vario S4 (ModHub 324895, ZIP v1.1.0.1).
-- 900 Vario S4: standard LS 152 l/min (205 optional), 200 bar working pressure; 10 bar control margin is not added twice.
vehicles["FS25_Fendt900VarioS4:i3d/vario900S4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 152, reliefPressureBar = 200, ratedRpm = 2100
        }
    },
    references = {
        "ModHub 324895 v1.1.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=324895&title=fs2025",
        "https://www.interempresas.net/FeriaVirtual/Catalogos_y_documentos/160065/Tractores-900-Vario.pdf",
        "https://fendtnl.nl/machines/tractoren/fendt-900/aanbouwmogelijkheden/"
    }
}

-- Fendt 1000 Vario Series (ModHub 317856, ZIP v1.2.0.1).
-- 1000 Vario S4/Gen2/Gen3: standard variable pump 165 l/min; lifts converted from 12920/5584 daN using g=9.80665.
vehicles["FS25_Fendt1000VarioSeries:i3d/vario1000S4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700, sharedTransmissionCircuit = false,
            rearLiftCapacityKg = 13175, frontLiftCapacityKg = 5694
        }
    },
    references = {
        "ModHub 317856 v1.2.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=317856&title=fs2025",
        "https://api.fendt.com/techdata/IT/it/1152748/Fendt-1000-Vario",
        "https://www.fendt.com/int/geneva-assets/widget/14290/699834-fendt1000variogen3-2101-pl796-en-web.pdf"
    }
}

-- Fendt 1000 Vario Series (ModHub 317856, ZIP v1.2.0.1).
-- 1000 Vario S4/Gen2/Gen3: standard variable pump 165 l/min; lifts converted from 12920/5584 daN using g=9.80665.
vehicles["FS25_Fendt1000VarioSeries:i3d/vario1000Gen2.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700, sharedTransmissionCircuit = false,
            rearLiftCapacityKg = 13175, frontLiftCapacityKg = 5694
        }
    },
    references = {
        "ModHub 317856 v1.2.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=317856&title=fs2025",
        "https://api.fendt.com/techdata/IT/it/1152748/Fendt-1000-Vario",
        "https://www.fendt.com/int/geneva-assets/widget/14290/699834-fendt1000variogen3-2101-pl796-en-web.pdf"
    }
}

-- Fendt 1000 Vario Series (ModHub 317856, ZIP v1.2.0.1).
-- 1000 Vario S4/Gen2/Gen3: standard variable pump 165 l/min; lifts converted from 12920/5584 daN using g=9.80665.
vehicles["FS25_Fendt1000VarioSeries:i3d/vario1000Gen3.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700, sharedTransmissionCircuit = false,
            rearLiftCapacityKg = 13175, frontLiftCapacityKg = 5694
        }
    },
    references = {
        "ModHub 317856 v1.2.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=317856&title=fs2025",
        "https://api.fendt.com/techdata/IT/it/1152748/Fendt-1000-Vario",
        "https://www.fendt.com/int/geneva-assets/widget/14290/699834-fendt1000variogen3-2101-pl796-en-web.pdf"
    }
}

-- Fendt 1000 Vario Series (ModHub 317856, ZIP v1.2.0.1).
-- 1000 Vario Gen4: standard LS 220 l/min, 200 bar, 13180/5688 kg lifts and separate oil reservoirs.
vehicles["FS25_Fendt1000VarioSeries:i3d/vario1000Gen4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, ratedRpm = 1700,
            rearLiftCapacityKg = 13180, frontLiftCapacityKg = 5688, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 317856 v1.2.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=317856&title=fs2025",
        "https://globaldealer.agcodirect.com/wp-content/uploads/2024/07/FT25BRC014RBv02fendt1000gen4seriesbrochure11x85LR-1.pdf"
    }
}

-- John Deere 7R Pack (ModHub 350407, ZIP v1.0.0.1).
-- 7R MY2020/2021: standard 63 cc pump, 162 l/min (85 cc / 223 l/min optional).
vehicles["FS25_JohnDeere7RPack:series7R.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 162, reliefPressureBar = 204, ratedRpm = 2100,
            frontLiftCapacityKg = 3488
        }
    },
    references = {
        "Year: Deere model year 2021 lineup introduced the 7R 350: https://www.tractordata.com/news/2020/07/deere-7r-8r-tractor-updates-2021.html",
        "ModHub 350407 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=350407&title=fs2025",
        "https://www.deere.com.au/assets/pdfs/common/products/tractors/7r-tractor-brochure.pdf"
    }
}

-- John Deere 7R Pack (ModHub 350407, ZIP v1.0.0.1).
-- 7R MY2014: base pump 162 l/min (121.1 and 223.3 optional); current-generation hitch ratings not reused.
vehicles["FS25_JohnDeere7RPack:series7Rgen1.xml"] = {
    features = {
        year = 2014,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 162
        }
    },
    references = {
        "Year: Deere introduced this 7R generation for model year 2014: https://www.crossimplement.com/news/article/2013/09/introducing-the-2014-john-deere-7r-series-tractors-",
        "ModHub 350407 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=350407&title=fs2025",
        "https://crossimplement.com/news/article/2013/09/introducing-the-2014-john-deere-7r-series-tractors-"
    }
}

-- John Deere 8R Pack (ModHub 319545, ZIP v1.0.0.4).
-- 8R/8RX MY2020+: standard 227 l/min PFC pump (318 optional); common transmission oil. Hitch option not inferred.
vehicles["FS25_JohnDeere_8R_Pack:series8RX.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204, ratedRpm = 2100,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 319545 v1.0.0.4; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=319545&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John-Deere-8R410_EN.pdf"
    }
}

-- John Deere 8R Pack (ModHub 319545, ZIP v1.0.0.4).
-- 8R MY2014-2019: Deere standard 227 l/min; not the 166.6 l/min standard pump of smaller MY2010 models.
vehicles["FS25_JohnDeere_8R_Pack:series8R2019.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227
        }
    },
    references = {
        "ModHub 319545 v1.0.0.4; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=319545&title=fs2025",
        "https://crossimplement.com/news/article/2013/09/introducing-the-2014-john-deere-8-family-of-tractors-",
        "https://shop.deere.com/us/product/BXX11244%3A-Hydraulic-Pump/p/BXX11244"
    }
}

-- John Deere 8R Pack (ModHub 319545, ZIP v1.0.0.4).
-- 8R/8RX MY2020+: standard 227 l/min PFC pump (318 optional); common transmission oil. Hitch option not inferred.
vehicles["FS25_JohnDeere_8R_Pack:series8R2022.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204, ratedRpm = 2100,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 319545 v1.0.0.4; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=319545&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John-Deere-8R410_EN.pdf"
    }
}

-- John Deere 8R High Horsepower (ModHub 361900, ZIP v1.1.1.1).
-- 8R/8RX 440-540 high horsepower: standard 209 l/min at 1900 rpm, 204 bar, separate steering pump; distinct from 8R 410.
vehicles["FS25_John_Deere_8R540HighHorsepower:johnDeere_8R540.xml"] = {
    features = {
        year = 2026,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 209, reliefPressureBar = 204, ratedRpm = 1900,
            separateSteeringPump = true
        }
    },
    references = {
        "Year: Deere introduced the 440/490/540 hp versions in February 2026: https://www-cm-ue.deere.com/en-ie/our-company/news/8r-and-8rx-tractor",
        "ModHub 361900 v1.1.1.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=361900&title=fs2025",
        "John Deere 8R/8RX brochure YY2614114 (2026), pp. 58, 74-75, 82-83: 209/320/418 l/min, separate steering/brake pumps, 204 bar",
        "https://www.deere.ca/en/tractors/row-crop-tractors/high-horsepower-8r-8rx-tractors/8r-540-tractor/"
    }
}

-- Massey Ferguson 9S Patriotic (ModHub 352148, ZIP v2.2.0.0).
-- MF 9S: standard single-pump ECO curve represented at 270 l/min / 1850 rpm; separate oils; no dual-pump upgrade inferred.
vehicles["FS25_MF9S_Patriotic:series9S.xml"] = {
    features = {
        year = 2024,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 270, ratedRpm = 1850, reliefPressureBar = 200,
            rearLiftCapacityKg = 12000, frontLiftCapacityKg = 5000, sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: MF 9S series launched at Agritechnica 2023 for delivery in 2024: https://candotractors.com/wp-content/uploads/2023/12/Issue-3-web.pdf#page=3",
        "ModHub 352148 v2.2.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=352148&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-9s/2024/A-A-17930_MF_9S_Broch_Eng_V12_UB.pdf",
        "https://www.masseyferguson.com/en_mea/discover-mf/news/news/Massey-Ferguson-introduces-the-new-MF-9S.html"
    }
}

-- John Deere 8RX540 High Horsepower And Side Tanks (ModHub 368786, ZIP v1.0.0.0).
-- 8R/8RX 440-540 high horsepower: standard 209 l/min at 1900 rpm, 204 bar, separate steering pump; distinct from 8R 410.
vehicles["FS25_John_Deere_8RX540HighHorsepower:johnDeere8RX540.xml"] = {
    features = {
        year = 2026,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 209, reliefPressureBar = 204, ratedRpm = 1900,
            separateSteeringPump = true
        }
    },
    references = {
        "Year: Deere introduced the 440/490/540 hp versions in February 2026: https://www-cm-ue.deere.com/en-ie/our-company/news/8r-and-8rx-tractor",
        "ModHub 368786 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=368786&title=fs2025",
        "John Deere 8R/8RX brochure YY2614114 (2026), pp. 58, 74-75, 82-83: 209/320/418 l/min, separate steering/brake pumps, 204 bar",
        "https://www.deere.ca/en/tractors/row-crop-tractors/high-horsepower-8r-8rx-tractors/8r-540-tractor/"
    }
}

-- Versatile 4WD Series (ModHub 364537, ZIP v1.0.0.0).
-- Versatile 530/580/620: 2022 standard CCLS 201 l/min (401 optional). Source pressure units disagree (2900 psi / 197 bar), so pressure is omitted.
vehicles["FS25_4WD_Series:4WD.xml"] = {
    features = {
        year = 2022,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 201
        }
    },
    variants = {
        {configurations = {design = 2}, features = {year = 2023}},
        {configurations = {design = 3}, features = {year = 2024}},
        {configurations = {design = 4}, features = {year = 2025}},
        {configurations = {design = 5}, features = {year = 2026}},
    },
    references = {
        "Year: Versatile introduced the 530/580/620 for model year 2022. ModHub and 4WD.xml list selectable model years 2022-2026: https://www.farm-equipment.com/articles/19466-versatile-introduces-new-deltatrack-and-4wd-models-for-2022",
        "ModHub 364537 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=364537&title=fs2025",
        "https://www.versatile-ag.com/NA/downloads/specs/2022/Versatile_Specs_4WD.pdf"
    }
}

-- John Deere 7R Series 2020 (ModHub 364422, ZIP v1.0.0.0).
-- 7R MY2020/2021: standard 63 cc pump, 162 l/min (85 cc / 223 l/min optional).
vehicles["FS25_JohnDeere_7R_2020:JohnDeere_7R_2020.xml"] = {
    features = {
        year = 2020,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 162, reliefPressureBar = 204, ratedRpm = 2100,
            frontLiftCapacityKg = 3488
        }
    },
    references = {
        "Year: Deere introduced this generation of 7R tractors for model year 2020: https://www.dtnpf.com/agriculture/web/ag/blogs/machinerylink/blog-post/2019/10/28/deere-launches-new-updated-lines-7r",
        "ModHub 364422 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=364422&title=fs2025",
        "https://www.deere.com.au/assets/pdfs/common/products/tractors/7r-tractor-brochure.pdf"
    }
}

-- John Deere 7R Series 2020 (ModHub 364422, ZIP v1.0.0.0).
-- 7R MY2020/2021: standard 63 cc pump, 162 l/min (85 cc / 223 l/min optional).
vehicles["FS25_JohnDeere_7R_2020:JohnDeere_7R_2020_US.xml"] = {
    features = {
        year = 2020,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 162, reliefPressureBar = 204, ratedRpm = 2100,
            frontLiftCapacityKg = 3488
        }
    },
    references = {
        "Year: Deere introduced this generation of 7R tractors for model year 2020: https://www.dtnpf.com/agriculture/web/ag/blogs/machinerylink/blog-post/2019/10/28/deere-launches-new-updated-lines-7r",
        "ModHub 364422 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=364422&title=fs2025",
        "https://www.deere.com.au/assets/pdfs/common/products/tractors/7r-tractor-brochure.pdf"
    }
}

-- John Deere 4213 Pack (ModHub 340440, ZIP v1.3.0.0).
-- 9R/9RX MY2022+: standard 208 l/min PFC supply (416 optional); older 9R generations are separate records.
vehicles["FS25_johnDeere4213Pack:series9R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 208
        }
    },
    references = {
        "ModHub 340440 v1.3.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=340440&title=fs2025",
        "https://www.deere.co.uk/en-gb/products-and-solutions/tractors/large-tractors/9r-490-tractor-otmymfjx"
    }
}

-- John Deere 4213 Pack (ModHub 340440, ZIP v1.3.0.0).
-- 9R/9RX MY2022+: standard 208 l/min PFC supply (416 optional); older 9R generations are separate records.
vehicles["FS25_johnDeere4213Pack:series9RX.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 208
        }
    },
    references = {
        "ModHub 340440 v1.3.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=340440&title=fs2025",
        "https://www.deere.co.uk/en-gb/products-and-solutions/tractors/large-tractors/9r-490-tractor-otmymfjx"
    }
}

-- Case IH AFS Connect Magnum 2020-2025 US/EU (ModHub 331898, ZIP v2.0.1.0).
-- Magnum MY2025: factory 166/221/282 l/min PFC options, standard 166 l/min at 210 bar; selected hitch option unknown.
vehicles["FS25_CaseIH_Magnum_2025:magnumT4B.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210
        }
    },
    references = {
        "ModHub 331898 v2.0.1.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=331898&title=fs2025",
        "https://www.ernestdoe.com/app/uploads/2026/01/Case-IH-Magnum-Range-Brochure.pdf"
    }
}

-- Case IH AFS Connect Magnum 2020-2025 US/EU (ModHub 331898, ZIP v2.0.1.0).
-- Magnum MY2025: factory 166/221/282 l/min PFC options, standard 166 l/min at 210 bar; selected hitch option unknown.
vehicles["FS25_CaseIH_Magnum_2025:magnumRowtrac.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210
        }
    },
    references = {
        "ModHub 331898 v2.0.1.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=331898&title=fs2025",
        "https://www.ernestdoe.com/app/uploads/2026/01/Case-IH-Magnum-Range-Brochure.pdf"
    }
}

-- Case IH AFS Connect Magnum 2020-2025 US/EU (ModHub 331898, ZIP v2.0.1.0).
-- Magnum 340/380/400: standard PFC 166 l/min, 210 bar. Factory brochure; optional high-flow pumps and hitch capacities not inferred.
vehicles["FS25_CaseIH_Magnum_2025:magnum2020.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210
        }
    },
    references = {
        "ModHub 331898 v2.0.1.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=331898&title=fs2025",
        "https://fliphtml5.com/csdp/zeqx/Magnum_NZ_1394E1D3/",
        "https://fliphtml5.com/csdp/ttgu/Magnum_AP5103C_INB/"
    }
}

-- Case IH AFS Connect Magnum 2020-2025 US/EU (ModHub 331898, ZIP v2.0.1.0).
-- Magnum 340/380/400: standard PFC 166 l/min, 210 bar. Factory brochure; optional high-flow pumps and hitch capacities not inferred.
vehicles["FS25_CaseIH_Magnum_2025:magnumRowtrac2020.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210
        }
    },
    references = {
        "ModHub 331898 v2.0.1.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=331898&title=fs2025",
        "https://fliphtml5.com/csdp/zeqx/Magnum_NZ_1394E1D3/",
        "https://fliphtml5.com/csdp/ttgu/Magnum_AP5103C_INB/"
    }
}

-- John Deere 9R Series (2015-2021) (ModHub 354319, ZIP v1.0.0.0).
-- 9R/9RX MY2015-2021: Deere launch specification 220 l/min standard (435 optional), not the later 208 l/min system.
vehicles["FS25_series9R:series9R.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220
        }
    },
    variants = {
        {configurations = {design2 = 2}, features = {year = 2016}},
        {configurations = {design2 = 3}, features = {year = 2017}},
        {configurations = {design2 = 4}, features = {year = 2018}},
        {configurations = {design2 = 5}, features = {year = 2019}},
        {configurations = {design2 = 6}, features = {year = 2020}},
        {configurations = {design2 = 7}, features = {year = 2021}},
    },
    references = {
        "Year: Deere model year 2015 generation. ModHub and series9R.xml list model years 2015-2021: https://crossimplement.com/news/article/2014/07/introducing-model-year-2015-john-deere-9-family-of-tractors-",
        "ModHub 354319 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=354319&title=fs2025",
        "https://crossimplement.com/news/article/2014/07/introducing-model-year-2015-john-deere-9-family-of-tractors-"
    }
}

-- CLAAS Xerion 12 CMATIC (ModHub 350882, ZIP v1.0.0.1).
-- XERION 12: standard 220 l/min LS circuit, 200 bar, maximum rear lift 13600 kg; no front three-point hitch inferred.
vehicles["FS25_Xerion12CMATIC:xerion12.xml"] = {
    features = {
        year = 2023,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, rearLiftCapacityKg = 13600,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: CLAAS launched the XERION 12.590 and 12.650 in summer 2023: https://www.claas.com/en-ae/press/press-releases/2023-12-20-xerion-ae50",
        "ModHub 350882 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=350882&title=fs2025",
        "https://www.claas.com/caas/v1/media/1328946/data/738cb304d52f63b9be6f3d4eb853b7c9"
    }
}

-- CLAAS Xerion 3000 Saddle Trac (ModHub 362375, ZIP v1.0.0.0).
-- XERION 3300/3800: work pump 190 l/min at 200 bar, second pump for steering/brakes; lifts converted from 117/80 kN.
vehicles["FS25_CLAAS_Xerion_3000_SaddleTrac_series:xerion_saddletrac.xml"] = {
    features = {
        year = 2007,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 190, reliefPressureBar = 200, rearLiftCapacityKg = 11931,
            frontLiftCapacityKg = 8158, separateSteeringPump = true
        }
    },
    references = {
        "Year: ModHub identifies the 2007-2013 Saddle Trac range. The 3800 Saddle Trac debuted in 2007: https://www.mapa.gob.es/ministerio/pags/biblioteca/revistas/pdf_Agrotec%2FAgrotec_2007_10_68_74.pdf#page=5",
        "ModHub 362375 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=362375&title=fs2025",
        "https://www.farminguk.com/images/brochures/153_1.pdf"
    }
}

-- Valtra Package (ModHub 362847, ZIP v1.0.0.0).
-- S sixth generation: European ECO 200 l/min at 1650 rpm; dual 200+200 option is not inferred. Regional front-lift specifications differ.
vehicles["FS25_ValtraPackage:vehicles/sSeries/sSeries.xml"] = {
    features = {
        year = 2024,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 200, ratedRpm = 1650, rearLiftCapacityKg = 12000,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: Valtra announced the sixth-generation S Series in 2023 for serial production in 2024: https://www.valtra.co.uk/news-and-events/News/the-biggest-and-the-best-from-finland.html",
        "ModHub 362847 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "https://www.valtra.pl/blog/ciagniki/Najlepsze-ciagniki-do-400-KM-dostepne-w-2024-roku.html",
        "https://www.valtra.africa/content/dam/public/valtra/en-africa/brochures/tractors/sseries/Valtra-s6-series-brochure-en-2025-Africa.pdf"
    }
}

-- Valtra S Series (ModHub 356639, ZIP v1.0.0.0).
-- S324/S374 MY2019: CCLS 205 l/min and separate oils; not the sixth-generation S series.
vehicles["FS25_valtraS2019:Sseries.xml"] = {
    features = {
        year = 2019,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 205, rearLiftCapacityKg = 12000, frontLiftCapacityKg = 5000,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: Valtra introduced the Stage V refresh of the S4 series in 2019: https://www.landwirt.com/types/s-serie-stufe-v-1224",
        "ModHub 356639 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=356639&title=fs2025",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2019/Valtra_S4_brochure_EN_2019_Lowres_v10.pdf"
    }
}

-- Deutz Fahr Series 9 (ModHub 357689, ZIP v1.0.0.0).
-- Series 9 TTV: standard LS 160 l/min (210 optional), independent steering pump and CleanOil separate oil system.
vehicles["FS25_deutz_fahr_series9:series9.xml"] = {
    features = {
        year = 2019,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 160, rearLiftCapacityKg = 12000, frontLiftCapacityKg = 6000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: Deutz-Fahr Series 9 9290/9310/9340 TTV Stage V range from 2019: https://www.tema-agriculture-terroirs.fr/grostracteurspassion/materiel/la-serie-9-passe-au-stage-v-869945.php",
        "ModHub 357689 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=357689&title=fs2025",
        "https://www.deutz-fahr.com/media/308.9026.3.4-0_Serie_9_EN_bQfm06R.pdf"
    }
}

-- Valtra S Serie (ModHub 328511, ZIP v1.0.0.3).
-- S sixth generation: European ECO 200 l/min at 1650 rpm; dual 200+200 option is not inferred. Regional front-lift specifications differ.
vehicles["FS25_Valtra_S_Series:sSeries.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 200, ratedRpm = 1650, rearLiftCapacityKg = 12000,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 328511 v1.0.0.3; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=328511&title=fs2025",
        "https://www.valtra.pl/blog/ciagniki/Najlepsze-ciagniki-do-400-KM-dostepne-w-2024-roku.html",
        "https://www.valtra.africa/content/dam/public/valtra/en-africa/brochures/tractors/sseries/Valtra-s6-series-brochure-en-2025-Africa.pdf"
    }
}

-- Case IH Steiger Series 2025 (ModHub 334666, ZIP v1.0.0.3).
-- Steiger MY2025: model/transmission-specific standard pump resolved by the verified motor selector; 159/216 l/min, not flow per remote valve.
vehicles["FS25_CaseIH_Steiger_Series_2025:steigerSmall.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 210
        }
    },
    variants = {
        -- Steiger 425
        {configurations = {motor = 1}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Steiger 425 CVT
        {configurations = {motor = 2}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Steiger 475
        {configurations = {motor = 3}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Steiger 475 CVT
        {configurations = {motor = 4}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Steiger 525
        {configurations = {motor = 5}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Steiger 525 CVT
        {configurations = {motor = 6}, features = {hydraulics = {pumpFlowLpm = 216}}},
    },
    references = {
        "ModHub 334666 v1.0.0.3; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=334666&title=fs2025",
        "https://redmac.com.au/wp-content/uploads/2025/02/Case-IH-Steiger-Specifications.pdf",
        "https://jgfm.co.uk/wp-content/uploads/2024/07/24c0002inb_caseih_quadtracsteiger_afsconnect_bro_fin_new_low1.pdf"
    }
}

-- Case IH Steiger Series 2025 (ModHub 334666, ZIP v1.0.0.3).
-- Steiger MY2025: model/transmission-specific standard pump resolved by the verified motor selector; 159/216 l/min, not flow per remote valve.
vehicles["FS25_CaseIH_Steiger_Series_2025:rowtrac.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 210
        }
    },
    variants = {
        -- Rowtrac 425
        {configurations = {motor = 1}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Rowtrac 425 CVT
        {configurations = {motor = 2}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Rowtrac 475
        {configurations = {motor = 3}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Rowtrac 475 CVT
        {configurations = {motor = 4}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Rowtrac 525
        {configurations = {motor = 5}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Rowtrac 525 CVT
        {configurations = {motor = 6}, features = {hydraulics = {pumpFlowLpm = 216}}},
    },
    references = {
        "ModHub 334666 v1.0.0.3; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=334666&title=fs2025",
        "https://redmac.com.au/wp-content/uploads/2025/02/Case-IH-Steiger-Specifications.pdf",
        "https://jgfm.co.uk/wp-content/uploads/2024/07/24c0002inb_caseih_quadtracsteiger_afsconnect_bro_fin_new_low1.pdf"
    }
}

-- Case IH Steiger Series 2025 (ModHub 334666, ZIP v1.0.0.3).
-- Steiger MY2025: model/transmission-specific standard pump resolved by the verified motor selector; 159/216 l/min, not flow per remote valve.
vehicles["FS25_CaseIH_Steiger_Series_2025:quadtrac.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 210
        }
    },
    variants = {
        -- Quadtrac 475
        {configurations = {motor = 1}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Quadtrac 475 CVT
        {configurations = {motor = 2}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Quadtrac 525
        {configurations = {motor = 3}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Quadtrac 525 CVT
        {configurations = {motor = 4}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Quadtrac 555
        {configurations = {motor = 5}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Quadtrac 555 CVT
        {configurations = {motor = 6}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Quadtrac 595
        {configurations = {motor = 7}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Quadtrac 645
        {configurations = {motor = 8}, features = {hydraulics = {pumpFlowLpm = 216}}},
    },
    references = {
        "ModHub 334666 v1.0.0.3; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=334666&title=fs2025",
        "https://redmac.com.au/wp-content/uploads/2025/02/Case-IH-Steiger-Specifications.pdf",
        "https://jgfm.co.uk/wp-content/uploads/2024/07/24c0002inb_caseih_quadtracsteiger_afsconnect_bro_fin_new_low1.pdf"
    }
}

-- Case IH Steiger Series 2025 (ModHub 334666, ZIP v1.0.0.3).
-- Steiger MY2025: model/transmission-specific standard pump resolved by the verified motor selector; 159/216 l/min, not flow per remote valve.
vehicles["FS25_CaseIH_Steiger_Series_2025:steigerLarge.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 210
        }
    },
    variants = {
        -- Steiger 555
        {configurations = {motor = 1}, features = {hydraulics = {pumpFlowLpm = 159}}},
        -- Steiger 555 CVT
        {configurations = {motor = 2}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Steiger 595
        {configurations = {motor = 3}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Steiger 645
        {configurations = {motor = 4}, features = {hydraulics = {pumpFlowLpm = 216}}},
    },
    references = {
        "ModHub 334666 v1.0.0.3; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=334666&title=fs2025",
        "https://redmac.com.au/wp-content/uploads/2025/02/Case-IH-Steiger-Specifications.pdf",
        "https://jgfm.co.uk/wp-content/uploads/2024/07/24c0002inb_caseih_quadtracsteiger_afsconnect_bro_fin_new_low1.pdf"
    }
}

-- Case IH Steiger Series 2025 (ModHub 334666, ZIP v1.0.0.3).
-- Steiger MY2025: model/transmission-specific standard pump resolved by the verified motor selector; 159/216 l/min, not flow per remote valve.
vehicles["FS25_CaseIH_Steiger_Series_2025:quadtracLarge.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 210
        }
    },
    variants = {
        -- Quadtrac 715
        {configurations = {motor = 1}, features = {hydraulics = {pumpFlowLpm = 216}}},
    },
    references = {
        "ModHub 334666 v1.0.0.3; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=334666&title=fs2025",
        "https://redmac.com.au/wp-content/uploads/2025/02/Case-IH-Steiger-Specifications.pdf",
        "https://jgfm.co.uk/wp-content/uploads/2024/07/24c0002inb_caseih_quadtracsteiger_afsconnect_bro_fin_new_low1.pdf"
    }
}

-- Fendt 900 Vario Forest (ModHub 348807, ZIP v1.0.0.0).
-- 900 Vario Gen6/7: standard LS 165 l/min at the 1700 rpm rated engine speed; separate transmission/work oils.
vehicles["FS25_Fendt900_Forest:vario900/vario900.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, ratedRpm = 1700,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "Year: Fendt 900 Vario Gen7 introduced in 2021, identified by the FendtONE cab: https://www.fendt.com/int/fendtone-fendt-500-900-1000-vario-2021",
        "ModHub 348807 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=348807&title=fs2025",
        "https://www.fendt.com/us/geneva-assets/widget/14292/745917-ft900-vario-brochure-2022.pdf",
        "https://sengs.com.au/wp-content/uploads/2021/10/2101-B2B_Vorstellung_900_Vario_Gen7-EN_FINAL.pdf"
    }
}

-- John Deere 9RX High-Horsepower Series (ModHub 352430, ZIP v1.0.0.0).
-- 9RX 710/770/830: single pump 212 l/min and 200 bar; dual/triple options not inferred from engine power.
vehicles["FS25_JohnDeere_9RX_High_Horsepower:JohnDeere_9RX_HH.xml"] = {
    features = {
        year = 2025,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 212, reliefPressureBar = 200
        }
    },
    references = {
        "Year: Deere introduced the 9RX 710/770/830 for model year 2025: https://www.prnewswire.com/news-releases/john-deere-announces-major-product-launch-at-commodity-classic-302074221.html",
        "ModHub 352430 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=352430&title=fs2025",
        "https://www.deere.com/assets/pdfs/region-4/products/4-wd-and-track-tractors/4843464-9rx-tractors.pdf"
    }
}

-- John Deere 9R South America Series (ModHub 352151, ZIP v1.0.0.0).
-- 9R/9RX MY2015-2021: Deere launch specification 220 l/min standard (435 optional), not the later 208 l/min system.
vehicles["FS25_John_Deere_9R_S_A_Series:xml/johnDeere9R_SouthAmericanSeries.xml"] = {
    features = {
        year = 2015,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220
        }
    },
    references = {
        "Year: Deere introduced the 9370R-9620R generation for model year 2015: https://crossimplement.com/news/article/2014/07/introducing-model-year-2015-john-deere-9-family-of-tractors-",
        "ModHub 352151 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=352151&title=fs2025",
        "https://crossimplement.com/news/article/2014/07/introducing-model-year-2015-john-deere-9-family-of-tractors-"
    }
}

-- JohnDeere 8R Agritechnica (ModHub 347987, ZIP v1.0.0.0).
-- 8R/8RX MY2020+: standard 227 l/min PFC pump (318 optional); common transmission oil. Hitch option not inferred.
vehicles["FS25_JohnDeere_8R:series8R.xml"] = {
    features = {
        year = 2020,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204, ratedRpm = 2100,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "Year: Deere introduced the 8R 280-410 generation for model year 2020: https://www.landtechnikmagazin.de/traktoren/rad-raupe-doppel-raupe-john-deere-praesentiert-8r-8rt-8rx-traktoren-8497",
        "ModHub 347987 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=347987&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John-Deere-8R410_EN.pdf"
    }
}

-- John Deere Series 9RT (ModHub 335930, ZIP v2.0.0.0).
-- 9RT MY2015-2021: standard 220 l/min. Model approximation: hydrostatic tracked-drive steering is independent of work pump.
vehicles["FS25_John_Deere_Series_9RT:xml/series9RT.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 335930 v2.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=335930&title=fs2025",
        "https://crossimplement.com/news/article/2014/07/introducing-model-year-2015-john-deere-9-family-of-tractors-"
    }
}

-- New Holland T9 Series (ModHub 333676, ZIP v2.0.0.0).
-- T9.480-700: standard PowerShift main pump 159 l/min (216 high-flow / CVT option); remote-valve flow is not pump capacity.
vehicles["FS25_New_Holland_T9_Series:xml/t9.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 159
        }
    },
    references = {
        "ModHub 333676 v2.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=333676&title=fs2025",
        "https://www.hmequipment.com/assets/Uploads/t9-series-w-plm-intelligence.pdf"
    }
}

-- New Holland T9 Series (ModHub 333676, ZIP v2.0.0.0).
-- T9.480-700: standard PowerShift main pump 159 l/min (216 high-flow / CVT option); remote-valve flow is not pump capacity.
vehicles["FS25_New_Holland_T9_Series:xml/t9Tracks.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 159
        }
    },
    references = {
        "ModHub 333676 v2.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=333676&title=fs2025",
        "https://www.hmequipment.com/assets/Uploads/t9-series-w-plm-intelligence.pdf"
    }
}

-- 2019 Deutz Series 9 (ModHub 319927, ZIP v1.0.0.2).
-- Series 9 TTV: standard LS 160 l/min (210 optional), independent steering pump and CleanOil separate oil system.
vehicles["FS25_Deutz_Series_9_2019:series9.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 160, rearLiftCapacityKg = 12000, frontLiftCapacityKg = 6000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 319927 v1.0.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=319927&title=fs2025",
        "https://www.deutz-fahr.com/media/308.9026.3.4-0_Serie_9_EN_bQfm06R.pdf"
    }
}

-- Fendt 900 Vario S4 (ModHub 306682, ZIP v1.3.0.0).
-- 900 Vario S4: standard LS 152 l/min (205 optional), 200 bar working pressure; 10 bar control margin is not added twice.
vehicles["FS25_Fendt900Vario_S4:fendt900.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 152, reliefPressureBar = 200, ratedRpm = 2100
        }
    },
    references = {
        "ModHub 306682 v1.3.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=306682&title=fs2025",
        "https://www.interempresas.net/FeriaVirtual/Catalogos_y_documentos/160065/Tractores-900-Vario.pdf",
        "https://fendtnl.nl/machines/tractoren/fendt-900/aanbouwmogelijkheden/"
    }
}

-- Case IH Magnum 340 - 400 Series Special Edition FL (ModHub 310911, ZIP v1.1.0.4).
-- Magnum 340/380/400: standard PFC 166 l/min, 210 bar. Factory brochure; optional high-flow pumps and hitch capacities not inferred.
vehicles["FS25_CaseIH_340_400TSE_FL:magnumSpecialEdition_FL.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210
        }
    },
    references = {
        "ModHub 310911 v1.1.0.4; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=310911&title=fs2025",
        "https://fliphtml5.com/csdp/zeqx/Magnum_NZ_1394E1D3/",
        "https://fliphtml5.com/csdp/ttgu/Magnum_AP5103C_INB/"
    }
}

-- CLAAS Xerion 4200 - 5000 (ModHub 313219, ZIP v1.1.0.2).
-- XERION 4200/4500/5000: main work circuit 195 l/min, 200 bar; optional power-hydraulics circuit is not aggregated.
vehicles["FS25_Claas_Xerion:xerionXX00.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 195, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 313219 v1.1.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=313219&title=fs2025",
        "https://www.tractorworld.co.za/wp-content/uploads/2021/07/xerion.pdf"
    }
}

-- CLAAS Xerion 4200 - 5000 (ModHub 313219, ZIP v1.1.0.2).
-- XERION 4200/4500/5000: main work circuit 195 l/min, 200 bar; optional power-hydraulics circuit is not aggregated.
vehicles["FS25_Claas_Xerion:xerion5000TS.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 195, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 313219 v1.1.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=313219&title=fs2025",
        "https://www.tractorworld.co.za/wp-content/uploads/2021/07/xerion.pdf"
    }
}

-- SYN TRAC (ModHub 339143, ZIP v1.0.0.0).
-- SYN TRAC ST420: factory LS 180 l/min. Website quotes 210 and 250 bar for different functions; pressure left unresolved.
vehicles["FS25_ITS_SynTrac:vehicles/SynTrac_ST420.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 180
        }
    },
    references = {
        "ModHub 339143 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=339143&title=fs2025",
        "https://syn-trac.at/fr"
    }
}

-- SYN TRAC - Pro Edition (ModHub 339144, ZIP v1.0.0.0).
-- SYN TRAC ST420: factory LS 180 l/min. Website quotes 210 and 250 bar for different functions; pressure left unresolved.
vehicles["FS25_ITS_SynTracPro:vehicles/SynTrac_ST420pro.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 180
        }
    },
    references = {
        "ModHub 339144 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=339144&title=fs2025",
        "https://syn-trac.at/fr"
    }
}

-- JCB Fastrac 8280-8310 Series (ModHub 339293, ZIP v1.0.0.0).
-- Fastrac 8280/8310: factory 3045 psi = 210 bar, 22046/7716 lb lifts; standard pump flow requires separate confirmation.
vehicles["FS25_Fastrac_8310:fastrac8310.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 210, rearLiftCapacityKg = 10000, frontLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 339293 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=339293&title=fs2025",
        "https://s3.amazonaws.com/cws-cdn-east/JCB/8280/2016/NV502362_1.pdf"
    }
}

-- JCB Fastrac 8000 ICON (ModHub 310028, ZIP v1.1.0.3).
-- Fastrac 8000 iCON: published 178 l/min and 10000/3500 kg lifts; pre-iCON standard pump is not reused.
vehicles["FS25_Fastrac_8000_ICON:fastrac8000.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 178, rearLiftCapacityKg = 10000, frontLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 310028 v1.1.0.3; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=310028&title=fs2025",
        "https://www.jcb.com/en-US/products/machines/agricultural-tractors/8000-series/",
        "https://www.reparacionesmaser.com/assets/docs/202003271022_jcb_fastrac_8000_series_brochure_set7059135.pdf"
    }
}

-- Massey Ferguson Series 9S (ModHub 335654, ZIP v1.0.0.1).
-- MF 9S: standard single-pump ECO curve represented at 270 l/min / 1850 rpm; separate oils; no dual-pump upgrade inferred.
vehicles["FS25_MF_9S:series9S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 270, ratedRpm = 1850, reliefPressureBar = 200,
            rearLiftCapacityKg = 12000, frontLiftCapacityKg = 5000, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 335654 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=335654&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-9s/2024/A-A-17930_MF_9S_Broch_Eng_V12_UB.pdf",
        "https://www.masseyferguson.com/en_mea/discover-mf/news/news/Massey-Ferguson-introduces-the-new-MF-9S.html"
    }
}

-- Fendt Vario Evolution (ModHub 310148, ZIP v1.1.0.0).
-- 1000 Vario S4/Gen2/Gen3: standard variable pump 165 l/min; lifts converted from 12920/5584 daN using g=9.80665.
vehicles["FS25_FendtVarioEvolution:xml/vario1000_DS.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700, sharedTransmissionCircuit = false,
            rearLiftCapacityKg = 13175, frontLiftCapacityKg = 5694
        }
    },
    references = {
        "ModHub 310148 v1.1.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=310148&title=fs2025",
        "https://api.fendt.com/techdata/IT/it/1152748/Fendt-1000-Vario",
        "https://www.fendt.com/int/geneva-assets/widget/14290/699834-fendt1000variogen3-2101-pl796-en-web.pdf"
    }
}

-- Fendt Vario Evolution (ModHub 310148, ZIP v1.1.0.0).
-- 1000 Vario S4/Gen2/Gen3: standard variable pump 165 l/min; lifts converted from 12920/5584 daN using g=9.80665.
vehicles["FS25_FendtVarioEvolution:xml/vario1000_2_DS.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700, sharedTransmissionCircuit = false,
            rearLiftCapacityKg = 13175, frontLiftCapacityKg = 5694
        }
    },
    references = {
        "ModHub 310148 v1.1.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=310148&title=fs2025",
        "https://api.fendt.com/techdata/IT/it/1152748/Fendt-1000-Vario",
        "https://www.fendt.com/int/geneva-assets/widget/14290/699834-fendt1000variogen3-2101-pl796-en-web.pdf"
    }
}

-- Fendt 900 Vario Series (ModHub 308875, ZIP v1.1.0.2).
-- 900 Vario Gen6/7: standard LS 165 l/min at the 1700 rpm rated engine speed; separate transmission/work oils.
vehicles["FS25_FendtVario_900Gen7:vario900Gen7.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, ratedRpm = 1700,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 308875 v1.1.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=308875&title=fs2025",
        "https://www.fendt.com/us/geneva-assets/widget/14292/745917-ft900-vario-brochure-2022.pdf",
        "https://sengs.com.au/wp-content/uploads/2021/10/2101-B2B_Vorstellung_900_Vario_Gen7-EN_FINAL.pdf"
    }
}

-- Fendt 900 Vario Series (ModHub 308875, ZIP v1.1.0.2).
-- 900 Vario Gen6/7: standard LS 165 l/min at the 1700 rpm rated engine speed; separate transmission/work oils.
vehicles["FS25_FendtVario_900Gen7:vario900Gen6.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, reliefPressureBar = 200, ratedRpm = 1700,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 308875 v1.1.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=308875&title=fs2025",
        "https://www.fendt.com/us/geneva-assets/widget/14292/745917-ft900-vario-brochure-2022.pdf",
        "https://sengs.com.au/wp-content/uploads/2021/10/2101-B2B_Vorstellung_900_Vario_Gen7-EN_FINAL.pdf"
    }
}

-- Rostselmash RSM 2375 (ModHub 336119, ZIP v1.0.0.0).
-- RSM 2375: factory HydraFlow CCLS, nominal 170 l/min at 200 bar.
vehicles["FS25_Rostselmash_RSM_2375:xml/rsm2375.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 336119 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=336119&title=fs2025",
        "https://rostselmash.com/media/news/traktor-rsm-2375-stal-blizhe/"
    }
}

-- John Deere 8R (2022-2025) US Series (ModHub 335255, ZIP v1.0.0.0).
-- 8R/8RX MY2020+: standard 227 l/min PFC pump (318 optional); common transmission oil. Hitch option not inferred.
vehicles["FS25_JD_8R_2022:series8R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204, ratedRpm = 2100,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 335255 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=335255&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John-Deere-8R410_EN.pdf"
    }
}

-- Massey Ferguson 8700 S (ModHub 330843, ZIP v1.1.0.0).
-- MF 8700 S: 205 l/min CCLS, 200 bar, separate transmission and work-hydraulic oil.
vehicles["FS25_MasseyFerguson_8700S:series8700S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 205, reliefPressureBar = 200, rearLiftCapacityKg = 12000,
            frontLiftCapacityKg = 5000, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 330843 v1.1.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=330843&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-8700-s/A-A-16680_MF_8700_S_Spec-Brochure_2019_English_DV4_UB.pdf",
        "https://www.agco-rm.ru/products/massey-ferguson/mf-tracktors/mf-8700s/mf-8700s/"
    }
}

-- CLAAS AXION 930-960 TERRA TRAC 20 Years (ModHub 337115, ZIP v1.0.0.0).
-- AXION 900: standard 150 l/min LS circuit (220 optional). Model-dependent lift ratings remain unknown.
vehicles["FS25_ClaasAxion900TT_20years:axion960TT.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 337115 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=337115&title=fs2025",
        "https://www.farminguk.com/images/brochures/901_1.pdf",
        "https://www.claas.com/en-ae/agricultural-machinery/tractors/axion-900-lrc"
    }
}

-- Versatile 4WD (ModHub 335035, ZIP v1.0.0.0).
-- Versatile 530/580/620: 2022 standard CCLS 201 l/min (401 optional). Source pressure units disagree (2900 psi / 197 bar), so pressure is omitted.
vehicles["FS25_Versatile_4WD:xml/4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 201
        }
    },
    references = {
        "ModHub 335035 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=335035&title=fs2025",
        "https://www.versatile-ag.com/NA/downloads/specs/2022/Versatile_Specs_4WD.pdf"
    }
}

-- CLAAS Tractor Pack (ModHub 333978, ZIP v1.0.0.0).
-- AXION 900: standard 150 l/min LS circuit (220 optional). Model-dependent lift ratings remain unknown.
vehicles["FS25_claasTractorPack:xmls/axion900SE.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 333978 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=333978&title=fs2025",
        "https://www.farminguk.com/images/brochures/901_1.pdf",
        "https://www.claas.com/en-ae/agricultural-machinery/tractors/axion-900-lrc"
    }
}

-- CLAAS Tractor Pack (ModHub 333978, ZIP v1.0.0.0).
-- AXION 900: standard 150 l/min LS circuit (220 optional). Model-dependent lift ratings remain unknown.
vehicles["FS25_claasTractorPack:xmls/axion960TTSE.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 333978 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=333978&title=fs2025",
        "https://www.farminguk.com/images/brochures/901_1.pdf",
        "https://www.claas.com/en-ae/agricultural-machinery/tractors/axion-900-lrc"
    }
}

-- CLAAS Tractor Pack (ModHub 333978, ZIP v1.0.0.0).
-- XERION 12: standard 220 l/min LS circuit, 200 bar, maximum rear lift 13600 kg; no front three-point hitch inferred.
vehicles["FS25_claasTractorPack:xmls/xerion12SE.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, rearLiftCapacityKg = 13600,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 333978 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=333978&title=fs2025",
        "https://www.claas.com/caas/v1/media/1328946/data/738cb304d52f63b9be6f3d4eb853b7c9"
    }
}

-- CaseIH Steiger 4WD (ModHub 335578, ZIP v1.0.0.0).
-- Steiger/Quadtrac 470-620: standard PowerDrive PFC 159 l/min at 210 bar; CVXDrive pump follows the motor selector where present.
vehicles["FS25_CaseIH_Steiger_4WD:xml/steiger4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 159, reliefPressureBar = 210
        }
    },
    references = {
        "ModHub 335578 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=335578&title=fs2025",
        "https://bidcondocs.delaware.gov/GSS/GSS_14721_PL.pdf",
        "https://fliphtml5.com/sgngroup/fzty/"
    }
}

-- New Holland T8 Frontloader (ModHub 334629, ZIP v1.0.0.0).
-- T8 GENESIS: factory standard 44 gpm / 166 l/min at remotes; 59 gpm / 224 l/min optional flow is not a pressure rating.
vehicles["FS25_NewHollandT8_Frontloader:t8.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166
        }
    },
    references = {
        "ModHub 334629 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=334629&title=fs2025",
        "https://www.kanequip.com/assets/StateContracts/New%20Holland%20US%20Genesis%20T8%20Series%20Price%20Pages%2010-01-16.pdf"
    }
}

-- John Deere 8R (2016-2018) US Series (ModHub 311994, ZIP v1.0.0.1).
-- 8R MY2014-2019: Deere standard 227 l/min; not the 166.6 l/min standard pump of smaller MY2010 models.
vehicles["FS25_JD_8R_2018_crossplay:series8R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227
        }
    },
    references = {
        "ModHub 311994 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=311994&title=fs2025",
        "https://crossimplement.com/news/article/2013/09/introducing-the-2014-john-deere-8-family-of-tractors-",
        "https://shop.deere.com/us/product/BXX11244%3A-Hydraulic-Pump/p/BXX11244"
    }
}

-- John Deere 8R (2009-2011) Series (ModHub 323212, ZIP v1.0.0.2).
-- 8R MY2009-2011: standard pump and rear hitch depend on model (motor selector); 63 cc = 166.6, 85 cc = 227.1 l/min.
vehicles["FS25_JD_8R_2010_crossplay:series8R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 200, ratedRpm = 2100, separateSteeringPump = false
        }
    },
    variants = {
        -- 8225R AutoPower™
        {configurations = {motor = 1}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8225R PowerShift™
        {configurations = {motor = 2}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8225R IVT™
        {configurations = {motor = 3}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8245R AutoPower™
        {configurations = {motor = 4}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8245R PowerShift™
        {configurations = {motor = 5}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8245R IVT™
        {configurations = {motor = 6}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8270R AutoPower™
        {configurations = {motor = 7}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 6260}}},
        -- 8270R PowerShift™
        {configurations = {motor = 8}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 6260}}},
        -- 8270R IVT™
        {configurations = {motor = 9}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 6260}}},
        -- 8295R AutoPower™
        {configurations = {motor = 10}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 6895}}},
        -- 8295R PowerShift™
        {configurations = {motor = 11}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 6895}}},
        -- 8295R IVT™
        {configurations = {motor = 12}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 6895}}},
        -- 8320R AutoPower™
        {configurations = {motor = 13}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8320R PowerShift™
        {configurations = {motor = 14}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8320R IVT™
        {configurations = {motor = 15}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8345R AutoPower™
        {configurations = {motor = 16}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8345R PowerShift™
        {configurations = {motor = 17}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8345R IVT™
        {configurations = {motor = 18}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
    },
    references = {
        "ModHub 323212 v1.0.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=323212&title=fs2025",
        "https://www.toytractortimes.com/files/10V89-John%20Deere%208R_Series.pdf"
    }
}

-- John Deere 8R (2009-2011) Series (ModHub 323212, ZIP v1.0.0.2).
-- 8R MY2009-2011: standard pump and rear hitch depend on model (motor selector); 63 cc = 166.6, 85 cc = 227.1 l/min.
vehicles["FS25_JD_8R_2010_crossplay:series8Reu.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", reliefPressureBar = 200, ratedRpm = 2100, separateSteeringPump = false
        }
    },
    variants = {
        -- 8225R AutoPower™
        {configurations = {motor = 1}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8225R PowerShift™
        {configurations = {motor = 2}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8225R IVT™
        {configurations = {motor = 3}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8245R AutoPower™
        {configurations = {motor = 4}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8245R PowerShift™
        {configurations = {motor = 5}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8245R IVT™
        {configurations = {motor = 6}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 5625}}},
        -- 8270R AutoPower™
        {configurations = {motor = 7}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 6260}}},
        -- 8270R PowerShift™
        {configurations = {motor = 8}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 6260}}},
        -- 8270R IVT™
        {configurations = {motor = 9}, features = {hydraulics = {pumpFlowLpm = 166.6, rearLiftCapacityKg = 6260}}},
        -- 8295R AutoPower™
        {configurations = {motor = 10}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 6895}}},
        -- 8295R PowerShift™
        {configurations = {motor = 11}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 6895}}},
        -- 8295R IVT™
        {configurations = {motor = 12}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 6895}}},
        -- 8320R AutoPower™
        {configurations = {motor = 13}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8320R PowerShift™
        {configurations = {motor = 14}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8320R IVT™
        {configurations = {motor = 15}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8345R AutoPower™
        {configurations = {motor = 16}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8345R PowerShift™
        {configurations = {motor = 17}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
        -- 8345R IVT™
        {configurations = {motor = 18}, features = {hydraulics = {pumpFlowLpm = 227.1, rearLiftCapacityKg = 8301}}},
    },
    references = {
        "ModHub 323212 v1.0.0.2; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=323212&title=fs2025",
        "https://www.toytractortimes.com/files/10V89-John%20Deere%208R_Series.pdf"
    }
}

-- Fendt Vario Forestry Edition Pack (ModHub 317744, ZIP v1.1.0.0).
-- 1000 Vario S4/Gen2/Gen3: standard variable pump 165 l/min; lifts converted from 12920/5584 daN using g=9.80665.
vehicles["FS25_varioForestEdition:xml/vario1000.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 165, ratedRpm = 1700, sharedTransmissionCircuit = false,
            rearLiftCapacityKg = 13175, frontLiftCapacityKg = 5694
        }
    },
    references = {
        "ModHub 317744 v1.1.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=317744&title=fs2025",
        "https://api.fendt.com/techdata/IT/it/1152748/Fendt-1000-Vario",
        "https://www.fendt.com/int/geneva-assets/widget/14290/699834-fendt1000variogen3-2101-pl796-en-web.pdf"
    }
}

-- CLAAS AXION 960-920 (ModHub 308476, ZIP v1.0.0.1).
-- AXION 900: standard 150 l/min LS circuit (220 optional). Model-dependent lift ratings remain unknown.
vehicles["FS25_claasAxion900:axion900.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 308476 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=308476&title=fs2025",
        "https://www.farminguk.com/images/brochures/901_1.pdf",
        "https://www.claas.com/en-ae/agricultural-machinery/tractors/axion-900-lrc"
    }
}

-- John Deere Series 9R/9RX (ModHub 329997, ZIP v1.0.0.0).
-- 9R/9RX MY2015-2021: Deere launch specification 220 l/min standard (435 optional), not the later 208 l/min system.
vehicles["FS25_John_Deere_Series_9R_9RX:xml/series9R.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220
        }
    },
    references = {
        "ModHub 329997 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=329997&title=fs2025",
        "https://crossimplement.com/news/article/2014/07/introducing-model-year-2015-john-deere-9-family-of-tractors-"
    }
}

-- John Deere Series 9R/9RX (ModHub 329997, ZIP v1.0.0.0).
-- 9R/9RX MY2015-2021: Deere launch specification 220 l/min standard (435 optional), not the later 208 l/min system.
vehicles["FS25_John_Deere_Series_9R_9RX:xml/series9RX.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220
        }
    },
    references = {
        "ModHub 329997 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=329997&title=fs2025",
        "https://crossimplement.com/news/article/2014/07/introducing-model-year-2015-john-deere-9-family-of-tractors-"
    }
}

-- John Deere 8R Series 2020 (ModHub 330134, ZIP v1.0.0.0).
-- 8R/8RX MY2020+: standard 227 l/min PFC pump (318 optional); common transmission oil. Hitch option not inferred.
vehicles["FS25_JohnDeere_8R_2020:JohnDeere_8R_2020.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 227, reliefPressureBar = 204, ratedRpm = 2100,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 330134 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=330134&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/John-Deere-8R410_EN.pdf"
    }
}

-- Fendt MT900 / Challenger MT700 (ModHub 331342, ZIP v1.0.0.0).
-- 900 Vario MT / rebadged MT700 in this pack: LS 220 l/min, 200 bar, lift converted from 11500 daN. Model approximation: tracked drive steering independent of work pump.
vehicles["FS25_Fendt_MT900_Challenger_MT700:xml/mt900.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, ratedRpm = 1700,
            rearLiftCapacityKg = 11727, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 331342 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=331342&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/67703/484397-fendt900mt-1901-td-en.pdf"
    }
}

-- Fendt MT900 / Challenger MT700 (ModHub 331342, ZIP v1.0.0.0).
-- 900 Vario MT / rebadged MT700 in this pack: LS 220 l/min, 200 bar, lift converted from 11500 daN. Model approximation: tracked drive steering independent of work pump.
vehicles["FS25_Fendt_MT900_Challenger_MT700:xml/mt700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 200, ratedRpm = 1700,
            rearLiftCapacityKg = 11727, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 331342 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=331342&title=fs2025",
        "https://www.fendt.com/int/geneva-assets/article/67703/484397-fendt900mt-1901-td-en.pdf"
    }
}

-- Lizard Ruslan (ModHub 322516, ZIP v1.0.0.0).
-- AGROMASH Ruslan: confirmed 7000 kg rear hitch; pump flow/pressure unknown. Model approximation: tracked transmission steering is independent of work hydraulics.
vehicles["FS25_LizardRuslan:Ruslan.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 7000, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 322516 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=322516&title=fs2025",
        "https://agromh.com/catalog/gusenichnye-traktory/agromash-ruslan"
    }
}

-- Valtra S Series (ModHub 314934, ZIP v1.0.0.0).
-- S sixth generation: European ECO 200 l/min at 1650 rpm; dual 200+200 option is not inferred. Regional front-lift specifications differ.
vehicles["FS25_S_Series:sSeries.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 200, ratedRpm = 1650, rearLiftCapacityKg = 12000,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 314934 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=314934&title=fs2025",
        "https://www.valtra.pl/blog/ciagniki/Najlepsze-ciagniki-do-400-KM-dostepne-w-2024-roku.html",
        "https://www.valtra.africa/content/dam/public/valtra/en-africa/brochures/tractors/sseries/Valtra-s6-series-brochure-en-2025-Africa.pdf"
    }
}

-- Agromash Ruslan (ModHub 322517, ZIP v1.0.0.0).
-- AGROMASH Ruslan: confirmed 7000 kg rear hitch; pump flow/pressure unknown. Model approximation: tracked transmission steering is independent of work hydraulics.
vehicles["FS25_Ruslan:Ruslan.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 7000, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 322517 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=322517&title=fs2025",
        "https://agromh.com/catalog/gusenichnye-traktory/agromash-ruslan"
    }
}

-- Case Quadtrac AFS Connect (ModHub 314049, ZIP v1.0.0.1).
-- Steiger/Quadtrac 470-620: standard PowerDrive PFC 159 l/min at 210 bar; CVXDrive pump follows the motor selector where present.
vehicles["FS25_CaseIH_QuadtracAFS:steigerQuadtrac.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 159, reliefPressureBar = 210
        }
    },
    variants = {
        -- Quadtrac 470 CVXDrive
        {configurations = {motor = 6}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Quadtrac 500 CVXDrive
        {configurations = {motor = 7}, features = {hydraulics = {pumpFlowLpm = 216}}},
        -- Quadtrac 540 CVXDrive
        {configurations = {motor = 8}, features = {hydraulics = {pumpFlowLpm = 216}}},
    },
    references = {
        "ModHub 314049 v1.0.0.1; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=314049&title=fs2025",
        "https://bidcondocs.delaware.gov/GSS/GSS_14721_PL.pdf",
        "https://fliphtml5.com/sgngroup/fzty/"
    }
}

-- JCB Fastrac 8330 (ModHub 306084, ZIP v1.0.0.0).
-- Fastrac 8330, pre-iCON: standard 137 l/min (178 optional), 210 bar, rear/front lift 10000/3500 kg.
vehicles["FS25_JCB_Fastrac8330:fastrac8330.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 137, reliefPressureBar = 210, ratedRpm = 2100,
            rearLiftCapacityKg = 10000, frontLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 306084 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=306084&title=fs2025",
        "https://www.reparacionesmaser.com/assets/docs/202003271022_jcb_fastrac_8000_series_brochure_set7059135.pdf"
    }
}

-- CLAAS XERION 5000-4500 (ModHub 314098, ZIP v1.0.0.0).
-- XERION 4200/4500/5000: main work circuit 195 l/min, 200 bar; optional power-hydraulics circuit is not aggregated.
vehicles["FS25_claasXerion5000:xerion5000.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 195, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 314098 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=314098&title=fs2025",
        "https://www.tractorworld.co.za/wp-content/uploads/2021/07/xerion.pdf"
    }
}

-- CLAAS AXION 960-930 TERRA TRAC (ModHub 308477, ZIP v1.0.0.0).
-- AXION 900: standard 150 l/min LS circuit (220 optional). Model-dependent lift ratings remain unknown.
vehicles["FS25_claasAxion960TT:axion960TT.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 308477 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=308477&title=fs2025",
        "https://www.farminguk.com/images/brochures/901_1.pdf",
        "https://www.claas.com/en-ae/agricultural-machinery/tractors/axion-900-lrc"
    }
}

-- Case IH AFS Connect Magnum Series (ModHub 303921, ZIP v1.0.0.0).
-- Magnum 340/380/400: standard PFC 166 l/min, 210 bar. Factory brochure; optional high-flow pumps and hitch capacities not inferred.
vehicles["FS25_CaseIH_AFS_Magnum:magnumT4B.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 166, reliefPressureBar = 210
        }
    },
    references = {
        "ModHub 303921 v1.0.0.0; modDesc storeItem and XML checked: https://www.farming-simulator.com/mod.php?mod_id=303921&title=fs2025",
        "https://fliphtml5.com/csdp/zeqx/Magnum_NZ_1394E1D3/",
        "https://fliphtml5.com/csdp/ttgu/Magnum_AP5103C_INB/"
    }
}

-- ==========================================================
--              MODHUB TRACTORS WITH MODEL YEARS ONLY
-- ==========================================================

vehicles["FS25_JohnDeere7RPack:series7RX.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 350407 v1.0.0.1: https://www.farming-simulator.com/mod.php?mod_id=350407&title=fs2025",
        "Year estimate: the tracked 7RX uses the same Gen2 270-350 lineup as series7R.xml in this pack. Deere added the 7R 350 for MY2021: https://www.tractordata.com/news/2020/07/deere-7r-8r-tractor-updates-2021.html"
    }
}

vehicles["FS25_FiatserieSerie44:xml/serie44.xml"] = {
    features = {year = 1978},
    references = {
        "Year: ModHub 384141 specifies 1978-1982 for this Fiat Serie 44: https://www.farming-simulator.com/mod.php?mod_id=384141&title=fs2025",
        "Tractorbook dates the market introduction to late 1979. The mod author's production range is used here: https://www.tractorbook.de/traktoren/fiat-fiatagri/44-23-44-28-44-33-44-35/technische-daten/"
    }
}

vehicles["FS25_fendtVario900JT:fendt900.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub 378444: https://www.farming-simulator.com/mod.php?mod_id=378444&title=fs2025",
        "Year: Fendt introduced the fifth-generation 900 Vario (S4) in 2013: https://www.fendt.com/int/fendt-celebrates-its-50000th-fendt-900-vario-with-a-limited-edition-special-model",
    }
}

vehicles["FS25_JD_8R_2018_EU:series8R_eu.xml"] = {
    features = {year = 2016},
    variants = {
        {configurations = {motor = 19}, features = {year = 2017}},
        {configurations = {motor = 20}, features = {year = 2017}},
        {configurations = {motor = 21}, features = {year = 2017}},
    },
    references = {
        "ModHub 373511: https://www.farming-simulator.com/mod.php?mod_id=373511&title=fs2025",
        "Year: ModHub identifies the 2016-2018 EU range. Deere added the 8400R for model year 2017: https://lectura.press/en/article/john-deere-adds-new-flagship-model-to-8r-series-tractors/32444",
    }
}

vehicles["FS25_STX_QuadTrac_Series:STXquadTrac.xml"] = {
    features = {year = 2002},
    variants = {
        {configurations = {motor = 2}, features = {year = 2006}},
        {configurations = {motor = 3}, features = {year = 2008}},
        {configurations = {motor = 5}, features = {year = 2006}},
        {configurations = {motor = 6}, features = {year = 2008}},
        {configurations = {motor = 7}, features = {year = 2001}},
        {configurations = {motor = 9}, features = {year = 2004}},
        {configurations = {motor = 10}, features = {year = 2006}},
        {configurations = {motor = 11}, features = {year = 2008}},
        {configurations = {motor = 12}, features = {year = 2006}},
        {configurations = {motor = 13}, features = {year = 2008}},
        {configurations = {motor = 14}, features = {year = 2008}},
    },
    references = {
        "ModHub 374679: https://www.farming-simulator.com/mod.php?mod_id=374679&title=fs2025",
        "Year: STX 440 Quadtrac from 2001, 375/425/450 Quadtrac from 2002 and 500 Quadtrac from 2004: https://www.tractordata.com/farm-tractors/tractor-brands/caseih/caseih-tractors.html",
        "Year: Case IH introduced the STX 380/430/480/530 generation in 2006: https://www.tractordata.com/news/2006/02/case-ih-new-stx-steiger-tractors.html",
        "Year: Steiger 385/435/485/535 for model year 2008: https://stackyard.com/news/2007/07/machinery/06_case_steiger.html",
        "Year: Case IH announced the Steiger 535 Gold Signature Edition for model year 2008: https://www.cnh.com/media/press_releases/cnh_global_archive/2007/july/20070730---Steiger-and-Magnum-Reach-Landmark-Anniversaries",
    }
}

vehicles["FS25_9RHHP830:series9RX830.xml"] = {
    features = {year = 2025},
    references = {
        "ModHub 358701: https://www.farming-simulator.com/mod.php?mod_id=358701&title=fs2025",
        "Year: ModHub's fictional wheeled conversion uses Deere's model year 2025 9RX 710/770/830 as the donor: https://www.prnewswire.com/news-releases/john-deere-announces-major-product-launch-at-commodity-classic-302074221.html",
    }
}

vehicles["FS25_WelkersBigBudKTTA700:BigBudKtta700.xml"] = {
    features = {year = 2025},
    references = {
        "ModHub 359867: https://www.farming-simulator.com/mod.php?mod_id=359867&title=fs2025",
        "Year: Welker Farms rebuilt the 1977 Big Bud 450 as the KTTA 700 and unveiled it in 2025: https://trekkeronline.nl/2026/02/fonkelnieuwe-big-bud-ktta-700-steelt-de-show/",
    }
}

vehicles["FS25_ClaasXerion2500:xerion.xml"] = {
    features = {year = 1997},
    variants = {
        {configurations = {motor = 3}, features = {year = 1999}},
        {configurations = {motor = 4}, features = {year = 1999}},
    },
    references = {
        "ModHub 360374: https://www.farming-simulator.com/mod.php?mod_id=360374&title=fs2025",
        "Year: CLAAS began selling the original XERION in 1997: https://www.claas.com/en-za/discover/stories/the-history-of-the-xerion-in-12-transformations/old-vs-new-the-history-of-the-xerion",
        "Year: The 2500/3000 received the uprated Perkins engine in 1999: https://www.koneviesti.fi/konedata/traktorit/claas/claas-xerion-2500-3000",
    }
}

vehicles["FS25_NewHolland_TJ_Series:tj.xml"] = {
    features = {year = 2002},
    variants = {
        {configurations = {motor = 3}, features = {year = 2006}},
        {configurations = {motor = 4}, features = {year = 2007}},
        {configurations = {motor = 7}, features = {year = 2006}},
        {configurations = {motor = 8}, features = {year = 2007}},
        {configurations = {motor = 11}, features = {year = 2004}},
        {configurations = {motor = 12}, features = {year = 2006}},
        {configurations = {motor = 13}, features = {year = 2007}},
        {configurations = {motor = 14}, features = {year = 2006}},
        {configurations = {motor = 15}, features = {year = 2007}},
    },
    references = {
        "ModHub 348390: https://www.farming-simulator.com/mod.php?mod_id=348390&title=fs2025",
        "Year: First TJ generation from 2002 (TJ 500 from 2004), TJ Series II from 2006 and T9000 from 2007: https://www.tractordata.com/farm-tractors/tractor-brands/newholland/newholland-tractors.html",
        "Year: New Holland identifies the TJ 380/430/480/530 as the 2006 TJ Series II: https://agriculture.newholland.com/en-us/nar/services-and-solutions/prior-model-resources",
    }
}

vehicles["FS25_VersatileNH_crossplay:NH9x8x.xml"] = {
    features = {year = 1994},
    variants = {
        {configurations = {motor = 4}, features = {year = 1996}},
        {configurations = {motor = 5}, features = {year = 1996}},
        {configurations = {motor = 6}, features = {year = 1996}},
        {configurations = {motor = 7}, features = {year = 2000}},
        {configurations = {motor = 8}, features = {year = 2000}},
        {configurations = {motor = 9}, features = {year = 2000}},
        {configurations = {motor = 10}, features = {year = 2000}},
    },
    references = {
        "ModHub 351672: https://www.farming-simulator.com/mod.php?mod_id=351672&title=fs2025",
        "Year: Ford/New Holland Versatile 9x80 launched in 1994, 9x82 in 1996 and 9x84 in 2000: https://www.tractordata.com/farm-tractors/tractor-brands/newholland/newholland-tractors.html",
    }
}

vehicles["FS25_VersatileNH_crossplay:V2xxx.xml"] = {
    features = {year = 2002},
    variants = {
        {configurations = {motor = 3}, features = {year = 2015}},
        {configurations = {motor = 4}, features = {year = 2003}},
    },
    references = {
        "ModHub 351672: https://www.farming-simulator.com/mod.php?mod_id=351672&title=fs2025",
        "Year: Buhler Versatile 2310/2360/2425 were available in 2002: https://www.mapa.gob.es/ministerio/pags/Biblioteca/Revistas/pdf_Agrotec%2FAgrotec_2002_4_92_93.pdf#page=2",
        "Year: Original 2375 from 2003: https://www.tractordata.com/farm-tractors/tractor-brands/buhlerversatile/buhlerversatile-tractors-year-sorted.html",
        "Year: The later 2375 model represents the 2015 Classic described on ModHub.",
    }
}

vehicles["FS25_VersatileNH:NH9x8x.xml"] = {
    features = {year = 1994},
    variants = {
        {configurations = {motor = 4}, features = {year = 1996}},
        {configurations = {motor = 5}, features = {year = 1996}},
        {configurations = {motor = 6}, features = {year = 1996}},
        {configurations = {motor = 7}, features = {year = 2000}},
        {configurations = {motor = 8}, features = {year = 2000}},
        {configurations = {motor = 9}, features = {year = 2000}},
        {configurations = {motor = 10}, features = {year = 2000}},
    },
    references = {
        "ModHub 348897: https://www.farming-simulator.com/mod.php?mod_id=348897&title=fs2025",
        "Year: Ford/New Holland Versatile 9x80 launched in 1994, 9x82 in 1996 and 9x84 in 2000: https://www.tractordata.com/farm-tractors/tractor-brands/newholland/newholland-tractors.html",
    }
}

vehicles["FS25_VersatileNH:V2xxx.xml"] = {
    features = {year = 2002},
    variants = {
        {configurations = {motor = 3}, features = {year = 2015}},
        {configurations = {motor = 4}, features = {year = 2003}},
    },
    references = {
        "ModHub 348897: https://www.farming-simulator.com/mod.php?mod_id=348897&title=fs2025",
        "Year: Buhler Versatile 2310/2360/2425 were available in 2002: https://www.mapa.gob.es/ministerio/pags/Biblioteca/Revistas/pdf_Agrotec%2FAgrotec_2002_4_92_93.pdf#page=2",
        "Year: Original 2375 from 2003: https://www.tractordata.com/farm-tractors/tractor-brands/buhlerversatile/buhlerversatile-tractors-year-sorted.html",
        "Year: The later 2375 model represents the 2015 Classic described on ModHub.",
    }
}
