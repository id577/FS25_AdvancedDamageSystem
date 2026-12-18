-- ==========================================================
--             CATALOG: HARVESTERS (harvesters)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Combines, forage, beet, pea, vine, olive and sugarcane harvesters.
-- Published specifications are cited per field; unverified figures remain explicitly marked estimates.
-- Multi-pump systems use an equivalent aggregate work supply, excluding traction unless explicitly stated.
-- Flow and relief maxima are not necessarily available simultaneously; ADS does not model pump power limiters.
-- Dedicated machines (cotton pickers, root-crop harvesters) cannot carry other implements, so their pumps are sized
-- generously to cover their own picking units, elevators and cleaners.
-- frontLiftCapacityKg is the header (cutterbar/pickup/topper) lift capacity.
-- For FS25 shop pairings, keep at least the heaviest matching header's mass times DESIGNED_TOOL_MARGIN.
-- Where FS25 has no service-air selector, grain combine profiles represent
-- a documented equipped trim when a factory cleaning system is offered.
local vehicles = ADS_VehicleCatalog.vehicles

-- CLAAS LEXION 6900 class (~450 hp): Claude estimate 140 l/min, 205 bar.
vehicles["basegame:data/vehicles/claas/lexion6900/lexion6900.xml"] = {
    features = {
        servicePoints = {motorOilHose = true, hydraulicOilHose = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 205, frontLiftCapacityKg = 7100,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "CLAAS LEXION 6900-5300 brochure: centrally routed engine and hydraulic oil drain hoses. https://cdn.claas.com/app/2022/lexion/download/lexion_6900_5300_en-int.pdf",
        "FS25 lift capacity: Geringhoff NorthStar 1830 (5647 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Claude estimate: work hydraulics (exact work-pump source not found; analog Lexion 7000/8000 scaled by power)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "CLAAS LEXION 6900-5300 brochure, pp. 60-61: maintenance package with compressor, reservoir and hose reel: https://cdn.claas.com/app/2022/lexion/download/lexion_6900_5300_en-int.pdf",
    }
}

-- CLAAS LEXION 8000 (up to 790 hp): Claude estimate 170 l/min, 210 bar, header lift 7500 kg.
vehicles["basegame:data/vehicles/claas/lexion8900/lexion8900.xml"] = {
    features = {
        servicePoints = {motorOilHose = true, hydraulicOilHose = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 210, frontLiftCapacityKg = 7500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "CLAAS LEXION 8900-7400 brochure: centrally routed engine and hydraulic oil drain hoses. https://cdn.claas.com/app/2022/lexion/download/lexion_8900-7400_en-uk.pdf",
        "Claude estimate: all values (exact work-pump source not found; large-combine class, header lift for 12 m+ headers)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "CLAAS LEXION 8900-7400 brochure, pp. 64-65: compressor, reservoir and hose reel: https://cdn.claas.com/app/2022/lexion/download/lexion_8900-7400_en-uk.pdf",
    }
}

-- CLAAS EVION 450 (258 hp): Claude estimate 100 l/min, 200 bar.
vehicles["basegame:data/vehicles/claas/evion450/evion450.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 100, reliefPressureBar = 200, frontLiftCapacityKg = 3800,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "FS25 lift capacity: Capello Diamant 8 (3030 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Claude estimate: work hydraulics (exact work-pump source not found; small-combine class)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "CLAAS EVION launch: common-rail B6.7 and optional cleaning compressor with three outlets: https://www.claas.com/de-at/presse/pressemitteilungen/2023-07-18-de-de-02-evion",
        "The FS25 model lists a maize header and is treated as the compressor-equipped MAXI trim: https://www.claas-rp.de/blueprint/servlet/resource/blob/2811808/7d8ef0619b29d83765c01d6a38bd589c/505797_23-dataRaw.pdf",
    }
}

-- John Deere S7: catalog lift accounts for the heaviest FS25 shop pairing.
vehicles["basegame:data/vehicles/johnDeere/seriesS7/seriesS7.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 210, frontLiftCapacityKg = 7700,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Deere ether starting aid RE556468 lists the S7 800 and 900: https://shop.deere.com/us/product/RE556468%3A-80%25-Premium-Ether-Starting-Aid%2C-198-gram--7-Oz-/p/RE556468",
        "The 850 is inferred from the shared 13.6 L JD14X engine of all three models: https://lectura.press/en/article/john-deere-introduces-new-s7-combines/62994",
        "FS25 lift capacity: John Deere C16F (6100 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "John Deere S7 manufacturer brochure, feederhouse lift 5200 kg: https://maszyny.agroefekt.pl/wp-content/uploads/2024/06/Broszura-S7.pdf",
        "Review estimate: work pump LS 150 l/min, 210 bar and circuit flags; exact pump specification not found",
        "John Deere MY2025 combine price pages, option 8649: factory-installed service compressor with air tank, hoses and wands: https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/Combines_Less%20PUKs_01Feb2025.pdf",
        "John Deere OEM compressor attachment compatibility includes S7 800, S7 850 and S7 900: https://shop.deere.com/us/product/BXE10700%3A-Engine-Air-Compressor/p/BXE10700",
    }
}

-- John Deere X9 1100: catalog lift accounts for the heaviest FS25 shop pairing.
vehicles["basegame:data/vehicles/johnDeere/seriesX9/seriesX9.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 210, frontLiftCapacityKg = 7700,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Deere ether starting aid applications: https://shop.deere.com/us/product/RE556468%3A-80%25-Premium-Ether-Starting-Aid%2C-198-gram--7-Oz-/p/RE556468",
        "FS25 lift capacity: John Deere C16F (6100 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "John Deere X9 brochure yy2414200, standard lift capacity 6150 kg, pp. 36-37; X9 family specification also published here: https://www.deere.ch/de/m%C3%A4hdrescher/serie-x/x9-1000/",
        "Review estimate: work pump type/flow/pressure and circuit flags; exact pump specification not found",
        "John Deere MY2024 X9 1100 price pages: compressor option and cleaning kit: https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/Combines_Less%20PUKs_01Feb2024.pdf",
    }
}

-- New Holland CR11 (775 hp): Claude estimate 170 l/min, 210 bar, header lift 8500 kg.
vehicles["basegame:data/vehicles/newHolland/cr11/cr11.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 210, frontLiftCapacityKg = 8500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Claude estimate: all values (exact work-pump source not found; largest combine class, 12.5 m headers)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "New Holland CR11 announcement: optional engine-driven compressor, reservoir, hose and air gun: https://agriculture.newholland.com/en-ie/europe/new-holland-world/news/2024/new-flagship-cr11-and-cr10-combines",
    }
}

-- CR11 Gold Edition inherits the CR11 mechanical equipment; the design is cosmetic.
vehicles["basegame:data/vehicles/newHolland/cr11/cr11GoldEdition.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"}
    },
    references = {
        "FS25 cr11GoldEdition.xml inherits cr11.xml; see the CR11 profile for the service-air source"
    }
}

-- New Holland CH7.70 (374 hp): Claude estimate 120 l/min, 200 bar, header lift 4500 kg.
vehicles["basegame:data/vehicles/newHolland/chSeries/chSeries.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, frontLiftCapacityKg = 4500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Claude estimate: all values (exact work-pump source not found; mid-combine class)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "CH7.70 factory compressor, hose and blow gun listed for a dealer machine; the service air package is assumed for ADS: https://www.agritrader.de/landmaschinen/mahdrescher/new-holland/ch7-70-4372831",
    }
}

-- Case IH Axial-Flow 7160 (460 hp): Claude estimate 140 l/min, 210 bar.
vehicles["basegame:data/vehicles/caseIH/axialFlow150/axialFlow150.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 210, frontLiftCapacityKg = 5700,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "FS25 lift capacity: Geringhoff NorthStar 1230 FB (4500 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Claude estimate: work hydraulics (exact work-pump source not found; analog class 450 hp)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "CNH 7160 Stage V parts catalog, compressor option 722525857: https://www.messicks.com/parts/new-holland/5802805921",
        "The matching compressor plumbing and offered 7160 compressed-air equipment support a service-air estimate; exact receiver and outlet layout unverified",
    }
}

-- CLAAS JAGUAR 990 Terra Trac (925 hp): Claude estimate 180 l/min, 210 bar.
vehicles["basegame:data/vehicles/claas/jaguar990TT/jaguar990TT.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 180, reliefPressureBar = 210, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "FS25 lift capacity: CLAAS Orbis 900 and Kemper 390 Plus (4000 kg each) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Work pump and circuit estimates retained for the large forage harvester.",
        "CLAAS JAGUAR 900/900 TERRA TRAC brochure: cleaning hose reel and air gun: https://www.claas.com/caas/v1/media/1339736/data/708a70ee64bce65085fc26867d73ef67",
        "FS25 jaguar990TT.xml also declares an airDoubleRed supply coupling."
    }
}

-- John Deere 9000 forage harvester (770 hp): Claude estimate 150 l/min, 210 bar.
vehicles["basegame:data/vehicles/johnDeere/series9000/series9000.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 210, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "FS25 lift capacity: John Deere 390 Plus (4000 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Work pump and circuit estimates retained for the large forage harvester.",
        "John Deere 9000 brochure: factory air compressor and common-rail engines; ADS models the 9700 with service air: https://www.deere.com.au/assets/pdfs/common/products/hay-forage/jd1458-9000-brochure-web.pdf",
        "John Deere 9700 maintenance guide: 40 L main compressed-air reservoir: https://www.deere.com/assets/pdfs/common/qrg/9700-self-propelled-forage-harvester-sn-619000-619999.pdf"
    }
}

-- New Holland FR 780 (775 hp): Claude estimate 150 l/min, 210 bar.
vehicles["basegame:data/vehicles/newHolland/fr780/fr780.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 210, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "FS25 lift capacity: New Holland 900 SFI (4000 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Work pump and circuit estimates retained by analogy with the John Deere 9000.",
        "New Holland FR780 Stage V brochure: Cursor 16 common rail and optional air compressor; ADS models the equipped trim: https://assets.cnhindustrial.com/nhag/nar/en-us/assets/pdf/forage-equipment/fr-forage-cruiser-brochure-us-en.pdf",
        "New Holland FR launch brochure: two hose outlets for cleaning on machines equipped with the on-board air compressor: https://assets.cnhindustrial.com/nhag/nar/en-us/assets/pdf/forage-equipment/fr-forage-cruiser-sp-launch-document-us-en.pdf"
    }
}

-- Fendt Katana (650 hp): Claude estimate 130 l/min, 200 bar.
vehicles["basegame:data/vehicles/fendt/katana/katana.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 130, reliefPressureBar = 200, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "FS25 lift capacity: Kemper 390 Plus (4000 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Work pump and circuit estimates retained for the 650 hp machine.",
        "Fendt Katana 650/850 brochure, pp. 20-21: standard compressed-air system with three service quick couplings: https://www.fendt.com/int/geneva-assets/article/95936/65901-fendtkatana-2201-gb-web.pdf"
    }
}

-- Ropa Tiger 6S: aggregate equivalent work supply is estimated at 600 l/min at 1600 rpm, 280 bar; the real machine has
-- multiple separately controlled pumps.
vehicles["basegame:data/vehicles/ropa/tiger6S/tiger6S.xml"] = {
    features = {
        servicePoints = {motorOilHose = true, hydraulicOilHose = true, coolantHose = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 600, reliefPressureBar = 280, frontLiftCapacityKg = 5000,
            ratedRpm = 1600,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "ROPA Tiger 6S operator manual, maintenance: supplied screw-on drain hose for engine oil, hydraulic tank and coolant valves. https://de.scribd.com/document/542689098/Ropa-Tiger-6S-Betriebsanleitung",
        "HANSA-FLEX Hydraulikpresse 3/2021: Tiger 6S has 15 hydraulic pumps (11 variable axial piston), 19 oil motors: https://www.hansa-flex.de/fileadmin/hansaflex/News_and_Events/Hydraulikpresse/2021/HP_3-2021_lowres_doppelseitig.pdf",
        "Review estimate: 600 l/min aggregate work capacity at 1600 rpm, 280 bar, 5000 kg lift and circuit flags; approximate continuous work budget 400 l/min at 180 bar (120 kW), 200 l/min reserve; propulsion excluded, no manufacturer aggregate flow found",
        "ROPA Tiger 6S technical data: 796 hp common-rail Volvo Penta TWD1683VE: https://www.ropa-maschinenbau.de/us/products/beet-harvester/tiger-6s/technical-data/",
        "ROPA Tiger 6S operator manual, section 6.23: compressor and reservoir: https://www.ropa-maschinenbau.de/site/assets/files/31544/e901416gb_ausgabe_1_betriebsanleitung_tiger_6s_150dpi.pdf",
        "FS25 tiger6S.xml models hydraulic steering cylinders and a red air supply coupling; ADS treats that coupling as usable with an adapter."
    }
}

-- Holmer Terra Dos 5-40: estimated aggregate work hydraulics 500 l/min at 1300 rpm, 280 bar, excluding traction; supply
-- covers cleaning, elevator and lifter transients.
vehicles["basegame:data/vehicles/holmer/terraDosT540/terraDosT540.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 500, reliefPressureBar = 280, frontLiftCapacityKg = 4500,
            ratedRpm = 1300,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Holmer Terra Dos 5: engine 480 kW and normal harvesting speed 1050-1300 rpm, no aggregate oil flow published: https://holmer-americas.com/en/products/terra-dos/base-machines",
        "Review estimate: 500 l/min equivalent work capacity at 1300 rpm, 280 bar, 4500 kg lift and circuit flags; budget 330 l/min at 180 bar (99 kW) plus 170 l/min reserve, not the sum of traction pumps",
        "HOLMER Terra Dos 5 brochure: OM 473 Stage V with mapped engine control; no service-air system documented: https://holmer-maschinenbau.com/fileadmin/PDF/TD_2024-08-12_Terra_Dos_5_Prospekt_DE.pdf",
        "FS25 terraDosT540.xml models hydraulic steering cylinders and provides no compressed-air supply coupling."
    }
}

-- Oxbo EPD540e: estimated aggregate work supply 300 l/min at 1500 rpm, 240 bar for picking, threshing and conveying;
-- propulsion excluded.
vehicles["basegame:data/vehicles/oxbo/epd540E/epd540E.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 300, reliefPressureBar = 240, frontLiftCapacityKg = 2500,
            ratedRpm = 1500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Oxbo EPD540e data sheet: Scania DC09 with SCR, 291 kW at 1500 rpm, 390 l oil tank and rear-wheel steering; no service-air outlet documented: https://oxbo.com/wp-content/uploads/2022/08/EPD540e_ENG.pdf",
        "FS25 models hydraulic rear steering cylinders",
        "Review estimate: 300 l/min work capacity, 240 bar, 2500 kg header lift and circuit flags; budget 200 l/min at 180 bar (60 kW) with 100 l/min reserve; precise pump flow not found",
    }
}

-- Oxbo BP2140e bean harvester.
vehicles["basegame:data/vehicles/oxbo/bp2140e/bp2140e.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Oxbo BP2140e data sheet: Scania DC09 with SCR and power-assisted steering in field and road modes; no service-air outlet documented: https://oxbo.com/wp-content/uploads/2022/08/BP2140e_ENG.pdf",
    }
}

-- Oxbo MKB-4TR spinach harvester.
vehicles["basegame:data/vehicles/oxbo/mkb4TR/mkb4TR.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "FS25 mkb4TR.xml: 400 hp diesel with DEF (electronic control inferred) and modeled hydraulic steering cylinders; service-air outlet unconfirmed",
    }
}

-- Dewulf ZKIVSE four-row vegetable harvester, subsequently named ZK4.
vehicles["basegame:data/vehicles/dewulf/zkivSe/zkivSe.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Dewulf ZK4: 450 hp Scania and Dewulf Automatic Steering; no service-air outlet documented: https://www.dewulfgroup.com/en/news-and-events/?detail=the-dewulf-zk4-top-lifting-harvester-innovation-quality-and-efficiency-in-equal-measures",
        "FS25 zkivSe.xml models the SCR diesel and rear hydraulic steering cylinders",
    }
}

-- New Holland Braud 9070L: aggregate work supply estimate 180 l/min, 220 bar for shaker, cleaning fans, conveyors and
-- cylinders; propulsion excluded.
vehicles["basegame:data/vehicles/newHolland/braud9070L/braud9070L.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 180, reliefPressureBar = 220,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "New Holland Braud high-capacity brochure: variable multi-function hydraulics, increased pump displacement; exact work flow not stated: https://assets.cnhindustrial.com/nhag/nar/en-us/assets/pdf/grape-harvesters/braud-compact-high-capacity-grape-harvesters-brochure-us-en.pdf",
        "Review estimate: variable work pumps represented by loadSensing; 180 l/min at 220 bar, continuous work budget 120 l/min with transient reserve; circuit flags retained; source for exact oil flow not found",
        "New Holland Braud 9000L: electronic FPT common-rail engine; no service-air outlet documented: https://agriculture.newholland.com/en-us/nar/products/grape-and-olive-harvesters/braud-grape-harvester/braud-9090l",
        "FS25 models a hydraulic steering cylinder; the compressor sound is a brake template",
    }
}

-- New Holland Braud 9090X Olive: aggregate work supply estimate 220 l/min, 220 bar for shaker, cleaning fans, conveyors
-- and cylinders; propulsion excluded.
vehicles["basegame:data/vehicles/newHolland/braud9090X/braud9090X.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 220,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "New Holland Braud high-capacity brochure: variable multi-function hydraulics, increased pump displacement; exact work flow not stated: https://assets.cnhindustrial.com/nhag/nar/en-us/assets/pdf/grape-harvesters/braud-compact-high-capacity-grape-harvesters-brochure-us-en.pdf",
        "Review estimate: variable work pumps represented by loadSensing; 220 l/min at 220 bar, continuous work budget 150 l/min with transient reserve; circuit flags retained; source for exact oil flow not found",
        "New Holland 9090X Olive brochure: FPT NEF with SCR and 90-degree steering; FS25 models a hydraulic steering cylinder. No service-air outlet documented: https://assets.cnhindustrial.com/nhag/nar/en-us/assets/pdf/grape-harvesters/braud-9090x-olive-harvester-brochure-us-en.pdf",
    }
}

-- ERO Grapeliner 7000: the 7175 XV and 7200 XV share these features.
vehicles["basegame:data/vehicles/ero/grapeliner7000/grapeliner7000.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "ERO equipment list: DEUTZ EMR electronic engine management, with no service-air outlet documented: https://www.ero.eu/en/grapeharvester/grapeliner-series-7000/equipment-options",
        "FS25 models hydraulic steering cylinders",
    }
}

-- Case IH Austoft 8800 MR: estimated aggregate work supply 500 l/min, 250 bar for base cutters, chopper, extractors and
-- elevator, excluding hydrostatic travel.
vehicles["basegame:data/vehicles/caseIH/a8800MR/a8800MR.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 500, reliefPressureBar = 250, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Review estimate: equivalent multi-pump work system 500 l/min, 250 bar, 3500 kg lift and circuit flags; budget 330 l/min at 180 bar (99 kW), 170 l/min reserve. Original 150 l/min represented auxiliary functions only; reliable numerical pump source not found",
        "CNH service manual 47485957C: Cursor 9 with EDC7; the contents list an engine air compressor, with no confirmed reservoir or service-air outlet: https://www.slideshare.net/slideshow/case-ih-a8800-mr-cane-harvester-service-repair-manual-from-pin-prcy8800vfpa02199pdf-261044559/261044559",
        "Case IH A8800 service training: joystick and separate hydraulic traction pumps provide powered track steering: https://pdfcoffee.com/service-training-manual-a8800-pdf-free.html",
    }
}

-- John Deere CP690 cotton picker (590 hp): Claude estimate 280 l/min, 240 bar, picker-head lift 6000 kg; pump covers the built-in picking units, basket and module former.
vehicles["basegame:data/vehicles/johnDeere/cp690/cp690.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 280, reliefPressureBar = 240, frontLiftCapacityKg = 6000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Deere ether starting aid applications: https://shop.deere.com/us/product/RE556468%3A-80%25-Premium-Ether-Starting-Aid%2C-198-gram--7-Oz-/p/RE556468",
        "Claude estimate: all values (exact work-pump source not found; fixed-equipment cotton picker, pump sized for its own drives)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Deere CP690 base equipment: electronic engine control and hydraulic power steering; no service-air system listed: https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/A4_20190218.pdf",
    }
}

-- Case IH Module Express 635 cotton picker (415 hp): Claude estimate 250 l/min, 240 bar, picker-head lift 5000 kg.
vehicles["basegame:data/vehicles/caseIH/moduleExpress635/moduleExpress635.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 250, reliefPressureBar = 240, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Claude estimate: all values (exact work-pump source not found; fixed-equipment cotton picker with module builder)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Case IH brochure MAC0253: FPT 8.7 L electronic common-rail injection; no service-air system listed: https://www.icontrol3.com.br/anexos/produto_621.pdf",
        "Case IH parts catalog: hydraulic steering group for the Module Express 635: https://www.messicks.com/catalogs/case/635-module-express-01-08",
    }
}

-- Massey Ferguson Beta 7360 AL4 combine (306 hp): Claude estimate 120 l/min, 200 bar, header lift 4000 kg.
vehicles["basegame:data/vehicles/masseyFerguson/beta7360AL4/beta7360AL4.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, frontLiftCapacityKg = 4000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Claude estimate: all values (exact work-pump source not found; 306 hp combine class)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Massey Ferguson BETA brochure: AGCO Power 7.4 SCR engine and optional air compressor: https://www.scotagri.com/media/3161/mf-beta-brochure.pdf",
        "Service air is inferred from the documented system on the equivalent Fendt 5275 C SL",
    }
}

-- Fendt 5275 C SL combine (MF Beta 7360 AL4 clone): same values as the original.
vehicles["basegame:data/vehicles/fendt/series5275csl/series5275csl.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, frontLiftCapacityKg = 4000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Claude estimate: all values (clone of MF Beta 7360 AL4)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Fendt 5275 C SL brochure: 7.4 L common rail and optional compressed-air cleaning system: https://dam.agcocorp.com/content/dam/multisite/fendt/marketing/multi-region/documents/marketing-material/brochures/combines/c-series-sl/en/FendtC_SL-Serie_EN_web.pdf",
    }
}

-- Massey Ferguson 8570 (250 hp): Claude estimate 110 l/min, 200 bar, header lift 3500 kg.
vehicles["basegame:data/vehicles/masseyFerguson/mf8570/mf8570.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "none"
        }
    },
    references = {
        "Claude estimate: all values (exact work-pump source not found; mid-size harvester class)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "MF 8570 uses the mechanically governed Cummins 6CT/6CTA8.3; Cummins service manual, fuel injection pump and governor: https://www.scribd.com/document/649066629/Cummins-6CTA-8-33-Manual",
        "FS25 mf8570.i3d models rear steering cylinders; a factory service-air system was not identified",
    }
}

-- Case IH Axial-Flow 11 (New Holland CR11 clone): same values as the original (170 l/min, 210 bar, header lift 8500 kg).
vehicles["basegame:data/vehicles/caseIH/af11/af11.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 210, frontLiftCapacityKg = 8500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Claude estimate: all values (clone of New Holland CR11)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "CNH AF11 parts catalog: service compressor kit 88.010.020[011] and compressor hoses shared with the CR family: https://www.messicks.com/parts/new-holland/91791727",
    }
}

-- Grimme Ventor 4150: estimated aggregate work supply 500 l/min, 250 bar for lifting, cleaning webs, separation and
-- elevators, excluding traction.
vehicles["basegame:data/vehicles/grimme/ventor4150/ventor4150.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 500, reliefPressureBar = 250, frontLiftCapacityKg = 6000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Review estimate: equivalent work-pump capacity 500 l/min, 250 bar, lift 6000 kg and circuit flags; budget 330 l/min at 180 bar (99 kW) with 170 l/min reserve for cylinders/reversing; exact pump flow source not found",
        "GRIMME standard equipment: Stage V OM 471 LA, four-wheel steering and a compressor with air dryer; no service-air outlet documented: https://products.grimme.com/en/p/ventor-4150",
    }
}

-- Iseki HJ6130: hydraulic power steering varies the speed of the two tracks.
vehicles["basegame:data/vehicles/iseki/hj6130/hj6130.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Cold start: Deutz TCD 3.6 L4 workshop manual, cylinder head glow plugs and connecting rail: https://www.scribd.com/document/745282773/Deutz-TD3-6-L4-TCD3-6-L4-Engine-Service-Manual-PRIME-A-280-paginas",
        "ISEKI HJ6130 specification: Deutz TCD 3.6 common-rail engine with SCR: https://products.iseki.co.jp/cms/upload/pdf/combine/HJ6130-Z_shogen_2022.9.pdf",
        "ISEKI describes power steering and a planetary system controlling track speeds: https://products.iseki.co.jp/combine/comb-01/operability/",
        "ISEKI equipment list does not document a service-air outlet; FS25 compressor sounds alone do not establish one: https://products.iseki.co.jp/cms/upload/pdf/combine/HJ6130-Z_soubi_2022.9.pdf",
    }
}

-- Ropa Maus 5: estimated aggregate work supply 450 l/min at 1500 rpm, 230 bar. Six separate pump circuits drive
-- rollers/conveyors in addition to the LS cylinder pump.
vehicles["basegame:data/vehicles/ropa/maus5/maus5.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 450, reliefPressureBar = 230, boomLiftCapacityKg = 4000,
            ratedRpm = 1500,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Daimler OM936 cold-start injection strategy without preglow: https://carsite.co.za/the-new-medium-duty-engines-from-mercedes-benz",
        "ROPA Maus 5 brochure: OM 936 diesel with SCR, four variable pumps for roller drives, two for conveyors, one LS cylinder pump and one fan pump: https://www.ropa-maschinenbau.de/site/assets/files/5834/ropa_maus_5_ru_p800007ru.pdf",
        "ROPA Maus 5 operator manual: hydraulic steering, compressor, air reservoirs and a hose coupling for cleaning the cooling package: https://www.manualslib.de/manual/130290/Ropa-Maus-5.html",
        "Review estimate: effective aggregate 450 l/min at 1500 rpm, 230 bar and lift 4000 kg; continuous-drive budget 300 l/min at 160 bar (80 kW), 150 l/min reserve; steering budgeted from work supply, separate gearbox oil; exact aggregate flow not found"
    }
}

-- FS25 uses the Maus 5 chassis and 354 hp SCR diesel for its biomass-loader variant.
vehicles["basegame:data/vehicles/ropa/maus5/nawaRoMaus.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Cold start: Daimler OM936 cold-start injection strategy without preglow: https://carsite.co.za/the-new-medium-duty-engines-from-mercedes-benz",
        "FS25 reuses maus5.i3d with the same 354 hp engine and DEF consumer. Service air is inferred from the shared Maus 5 chassis.",
        "The separate 299 hp production NawaRo-Maus is described in ROPA's brochure: https://www.ropa-maschinenbau.de/site/assets/files/5860/ropa_nawaro-maus_04-2014_gb.pdf",
    }
}
