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

-- ==========================================================
--             HARVESTERS WITH MODEL YEARS ONLY
-- ==========================================================

vehicles["FS25_ClaasLexion700US:lexion701us.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub 379125: https://www.farming-simulator.com/mod.php?mod_id=379125&title=fs2025",
        "Year: C48 identifies the first North American Lexion 740 generation, corresponding to the Lexion 700 model year 2011 debut: https://agripartsitaly.com/en/brands/claas/combine/claas-n-a-lexion-700-series/lexion-740-n-a-gen-1-2 and https://www.profi.co.uk/test-centre/claas-lexion-700-series-combines/"
    }
}

vehicles["FS25_ClaasLexion700US:lexion702us.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 379125: https://www.farming-simulator.com/mod.php?mod_id=379125&title=fs2025",
        "Year: The C68 740-760 family introduced the Caterpillar Tier 4 Final engines for 2016: https://catalog.profilters.com/app/claas/lexion-serie"
    }
}

vehicles["FS25_valtraBC8800:bc8800.xml"] = {
    features = {year = 2014},
    variants = {
        {configurations = {design2 = 2}, features = {year = 2007}},
        {configurations = {design2 = 3}, features = {year = 2012}}
    },
    references = {
        "ModHub 377299: https://www.farming-simulator.com/mod.php?mod_id=377299&title=fs2025",
        "Year: Valtra introduced the BC 8800 at Agrishow 2014. https://revistacultivar.com.br/noticias/especial-agrishow-valtra-amplia-familia-de-colheitadeiras-axiais-",
        "MF 9895 introduction in Europe: https://www.koneviesti.fi/en/konedata/puimurit/massey-ferguson/massey-ferguson-9695-9895-fortia",
        "Challenger 560C introduction: https://www.farmprogress.com/farming-equipment/agco-announces-new-challenger-massey-ferguson-gleaner-combine-updates-for-this-year"
    }
}

vehicles["FS25_CLAAS_EVION_Pack:evion450.xml"] = {
    features = {year = 2023},
    references = {
        "ModHub 376436: https://www.farming-simulator.com/mod.php?mod_id=376436&title=fs2025",
        "Year: Matches the base EVION 450 in Vehicle Years data/base_data_vehicles_claas_evion450_evion450.xml"
    }
}

vehicles["FS25_CaseIH_160_series:axialFlow6160.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub 354307: https://www.farming-simulator.com/mod.php?mod_id=354307&title=fs2025",
        "Year: Axial-Flow 160 full release in 2024 per Case IH: https://media.cnh.com/EMEA/case-ih/case-ih-proves-that-2024-is-the--year-of-the-combine--with-the-full-release-of-the-axial-flow-160-an/s/f524b400-8be2-4cdc-8dd7-5fc398d0b6a6"
    }
}

vehicles["FS25_CaseIH_160_series:axialFlow7160.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub 354307: https://www.farming-simulator.com/mod.php?mod_id=354307&title=fs2025",
        "Year: Axial-Flow 160 full release in 2024 per Case IH: https://media.cnh.com/EMEA/case-ih/case-ih-proves-that-2024-is-the--year-of-the-combine--with-the-full-release-of-the-axial-flow-160-an/s/f524b400-8be2-4cdc-8dd7-5fc398d0b6a6"
    }
}

vehicles["FS25_CaseIH_160_series:axialFlow150.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 354307: https://www.farming-simulator.com/mod.php?mod_id=354307&title=fs2025",
        "Year: Case IH documented the 5150, 6150 and 7150 for model year 2019. https://www.centralilag.com/wp-content/uploads/2024/07/Axial-Flow-50-Series-Combine-Brochure.pdf#page=5"
    }
}

vehicles["FS25_CaseIH_160_series:axialFlow6160EU.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub 354307: https://www.farming-simulator.com/mod.php?mod_id=354307&title=fs2025",
        "Year: Axial-Flow 160 full release in 2024 per Case IH: https://media.cnh.com/EMEA/case-ih/case-ih-proves-that-2024-is-the--year-of-the-combine--with-the-full-release-of-the-axial-flow-160-an/s/f524b400-8be2-4cdc-8dd7-5fc398d0b6a6"
    }
}

vehicles["FS25_CaseIH_160_series:axialFlow7160EU.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub 354307: https://www.farming-simulator.com/mod.php?mod_id=354307&title=fs2025",
        "Year: Axial-Flow 160 full release in 2024 per Case IH: https://media.cnh.com/EMEA/case-ih/case-ih-proves-that-2024-is-the--year-of-the-combine--with-the-full-release-of-the-axial-flow-160-an/s/f524b400-8be2-4cdc-8dd7-5fc398d0b6a6"
    }
}

vehicles["FS25_CaseIH_160_series:axialFlow150EU.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 354307: https://www.farming-simulator.com/mod.php?mod_id=354307&title=fs2025",
        "Year: Case IH documented the 5150, 6150 and 7150 for model year 2019. https://www.centralilag.com/wp-content/uploads/2024/07/Axial-Flow-50-Series-Combine-Brochure.pdf#page=5"
    }
}

vehicles["FS25_JactoKTR3000:JactoKTR3000.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 371460: https://www.farming-simulator.com/mod.php?mod_id=371460&title=fs2025",
        "Year: Jacto presented the K 3000 and KTR 3000 coffee harvesters at Agrishow 2022. https://jacto.com/brasil/company/linha-do-tempo"
    }
}

vehicles["FS25_JactoKTR3000:JactoKTR3000_BeansAlpacas.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 371460: https://www.farming-simulator.com/mod.php?mod_id=371460&title=fs2025",
        "Year: Jacto presented the K 3000 and KTR 3000 coffee harvesters at Agrishow 2022. https://jacto.com/brasil/company/linha-do-tempo"
    }
}

vehicles["FS25_JactoK3000:JactoK3000.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 371462: https://www.farming-simulator.com/mod.php?mod_id=371462&title=fs2025",
        "Year: Jacto presented the K 3000 and KTR 3000 coffee harvesters at Agrishow 2022. https://jacto.com/brasil/company/linha-do-tempo"
    }
}

vehicles["FS25_JactoK3000:JactoK3000_BeansAlpacas.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 371462: https://www.farming-simulator.com/mod.php?mod_id=371462&title=fs2025",
        "Year: Jacto presented the K 3000 and KTR 3000 coffee harvesters at Agrishow 2022. https://jacto.com/brasil/company/linha-do-tempo"
    }
}

vehicles["FS25_Jacto_K3500:xml/Jacto_K3500.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 371461: https://www.farming-simulator.com/mod.php?mod_id=371461&title=fs2025",
        "Year: Jacto launched the K 3500 at Agrishow 2015. https://revistacafeicultura.com.br/jacto-lanca-na-agrishow-2015-um-novo-conceito-em-mecanizacao-para-cafeicultura/"
    }
}

vehicles["FS25_Jacto_K3500:xml/Jacto_K3500_BeansAlpacas.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 371461: https://www.farming-simulator.com/mod.php?mod_id=371461&title=fs2025",
        "Year: Jacto launched the K 3500 at Agrishow 2015. https://revistacafeicultura.com.br/jacto-lanca-na-agrishow-2015-um-novo-conceito-em-mecanizacao-para-cafeicultura/"
    }
}

vehicles["FS25_Colombo_TwinMasterPeanut:Twin Master Peanut Combine.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 371803: https://www.farming-simulator.com/mod.php?mod_id=371803&title=fs2025",
        "Year: The mod represents the Twin Master S, launched in Argentina in 2020. https://maquinac.com/2020/07/colombo-lanzo-en-argentina-la-cosechadora-de-mani-twin-master-s/"
    }
}

vehicles["FS25_Colombo_AvantiC410:AvantiC410.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 371984: https://www.farming-simulator.com/mod.php?mod_id=371984&title=fs2025",
        "Year: Colombo launched the Avanti C410 in South America in 2017. https://www.deere.com/international/en/stories/power-connect/propelling-into-new-markets/"
    }
}

vehicles["FS25_claasTrion700:trion700Montana.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 325712: https://www.farming-simulator.com/mod.php?mod_id=325712&title=fs2025",
        "Year: Matches the standard version of the same pack in Vehicle Years data/FS25_claasTrion700_trion700.xml"
    }
}

vehicles["FS25_JohnDeere_S7_Pack:seriesS7.xml"] = {
    features = {year = 2025},
    references = {
        "ModHub 374142: https://www.farming-simulator.com/mod.php?mod_id=374142&title=fs2025",
        "Year: S7 800, S7 850 and S7 900 were introduced for the 2025 harvest, with the same model names and horsepower as the mod: https://www.profi.co.uk/news/john-deere-updates-s7-combines-for-2025/"
    }
}

vehicles["FS25_lexionSeries8000DBL:lexion.xml"] = {
    features = {year = 2023},
    references = {
        "Year: ModHub and XML identify both regional options as model year 2023: https://www.farming-simulator.com/mod.php?mod_id=366585&title=fs2025"
    }
}

vehicles["FS25_lexionSeries8000:lexion.xml"] = {
    features = {year = 2023},
    references = {
        "Year: ModHub and XML identify both regional options as model year 2023: https://www.farming-simulator.com/mod.php?mod_id=367299&title=fs2025"
    }
}

vehicles["FS25_ClaasLexion600700gen2:lexion602.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 373750: https://www.farming-simulator.com/mod.php?mod_id=373750&title=fs2025",
        "Year: The C64 Lexion 670 with the Caterpillar C9.3 entered production in January 2014: https://catalog.hifi-filter.com/pl-PL/aplikacja/claas/lexion-670"
    }
}

vehicles["FS25_ClaasLexion600700gen2:lexion702.xml"] = {
    features = {year = 2014},
    variants = {
        {configurations = {motor = 2}, features = {year = 2016}},
        {configurations = {motor = 4}, features = {year = 2016}},
        {configurations = {motor = 6}, features = {year = 2016}}
    },
    references = {
        "ModHub 373750: https://www.farming-simulator.com/mod.php?mod_id=373750&title=fs2025",
        "Year: The CLAAS 2014/2015 wear-parts catalog lists the C65 and C66 types. The C75 and C76 motors represent the Tier 4 Final update for 2016: https://agromarek.pl/agrotechnika24/CLAAS-pasy-%C5%82a%C5%84cuchy-filtry-2015.pdf#page=12 and https://www.koneviesti.fi/en/konedata/puimurit/claas/claas-lexion-740-780-2016"
    }
}

vehicles["FS25_mfBeta7360AL4:mfBeta7360.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 376397: https://www.farming-simulator.com/mod.php?mod_id=376397&title=fs2025",
        "Year: Massey Ferguson presented its Stage V 7360 AL4 in October 2020: https://www.masseyferguson.com/fr_fr/discover-mf/news/news/mf-expands-combines-range-mf-beta-al4.html"
    }
}

vehicles["FS25_caseIH1660:caseIH1660.xml"] = {
    features = {year = 1989},
    references = {
        "ModHub 373932: https://www.farming-simulator.com/mod.php?mod_id=373932&title=fs2025",
        "Year: Case IH identifies the 190 hp 1660 represented by the XML as the 1989 engine update: https://www.hoober.com/images/CurrentAds/AxialFlowTimeline.pdf#page=13"
    }
}

vehicles["FS25_Titan_Harvesterpack:xml/bp2140e.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 338705: https://www.farming-simulator.com/mod.php?mod_id=338705&title=fs2025",
        "Year: Matches the base machine in Vehicle Years data/base_data_vehicles_oxbo_bp2140e_bp2140e.xml"
    }
}

vehicles["FS25_Titan_Harvesterpack:xml/mkb4TR.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 338705: https://www.farming-simulator.com/mod.php?mod_id=338705&title=fs2025",
        "Year: Matches the base machine in Vehicle Years data/base_data_vehicles_oxbo_mkb4TR_mkb4TR.xml"
    }
}

vehicles["FS25_Titan_Harvesterpack:xml/epd540E.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 338705: https://www.farming-simulator.com/mod.php?mod_id=338705&title=fs2025",
        "Year: Matches the base machine in Vehicle Years data/base_data_vehicles_oxbo_epd540E_epd540E.xml"
    }
}

vehicles["FS25_Titan_Harvesterpack:xml/cp690.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 338705: https://www.farming-simulator.com/mod.php?mod_id=338705&title=fs2025",
        "Year: Matches the base machine in Vehicle Years data/base_data_vehicles_johnDeere_cp690_cp690.xml"
    }
}

vehicles["FS25_Titan_Harvesterpack:xml/lexion8900.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 338705: https://www.farming-simulator.com/mod.php?mod_id=338705&title=fs2025",
        "Year: Matches the base machine in Vehicle Years data/base_data_vehicles_claas_lexion8900_lexion8900.xml"
    }
}

vehicles["FS25_Titan_Harvesterpack:xml/tiger6S.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 338705: https://www.farming-simulator.com/mod.php?mod_id=338705&title=fs2025",
        "Year: ROPA unveiled the Tiger 6S at Agritechnica 2019. https://www.ropa-maschinenbau.de/en/news/ropa-presents-the-new-tiger-6s/"
    }
}

vehicles["FS25_Titan_Harvesterpack:xml/katana.xml"] = {
    features = {year = 2020},
    variants = {
        {configurations = {motor = 2}, features = {year = 2023}}
    },
    references = {
        "ModHub 338705: https://www.farming-simulator.com/mod.php?mod_id=338705&title=fs2025",
        "Year: The Katana 650 matches Vehicle Years data/base_data_vehicles_fendt_katana_katana.xml (MY2020); Fendt introduced the 847 hp Katana 850 in 2022 and specifies first deliveries for the 2023 season. https://www.fendt.com/de/neuvorstellung-des-fendt-katana-850-pressekonferenz-22"
    }
}

vehicles["FS25_ClaasLexion600700:lexion601.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub 355345: https://www.farming-simulator.com/mod.php?mod_id=355345&title=fs2025",
        "Year: First Lexion 600 generation launched for the 2011 season: https://www.koneviesti.fi/en/konedata/puimurit/claas/claas-lexion-620-670-2010"
    }
}

vehicles["FS25_ClaasLexion600700:lexion701.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub 355345: https://www.farming-simulator.com/mod.php?mod_id=355345&title=fs2025",
        "Year: First Lexion 700 generation launched for the 2011 season: https://www.profi.co.uk/test-centre/claas-lexion-700-series-combines/"
    }
}

vehicles["FS25_JohnDeereW5x0:wSeries2014.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 370866: https://www.farming-simulator.com/mod.php?mod_id=370866&title=fs2025",
        "Year: The mod names its vehicle files wSeries2014; WIX identifies both W540 and W550 as model year 2014: https://www.wixfilters.com/pl-pl/catalog/results/product.html/57755_wix.html"
    }
}

vehicles["FS25_fendtSeries5275csl:series5275csl.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 372928: https://www.farming-simulator.com/mod.php?mod_id=372928&title=fs2025",
        "Year: Matches the base 5275 C SL in Vehicle Years data/base_data_vehicles_fendt_series5275csl_series5275csl.xml"
    }
}

vehicles["FS25_NewHollandCR990:newHollandCR990.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 367150: https://www.farming-simulator.com/mod.php?mod_id=367150&title=fs2025",
        "Year: New Holland introduced the CR9.90 with the matching 571 hp rating in August 2014: https://media.cnh.com/north-america/new-holland-agriculture/new-holland-raises-harvesting-stakes-with-new-cr-combine-series-and-new-16-row-corn-head/s/4e79f1e6-8d4a-49aa-aad4-9da92ff6c5c9"
    }
}

vehicles["FS25_AxialFlow_Series:axialFlow.xml"] = {
    features = {year = 2019},
    variants = {
        {configurations = {design2 = 1}, features = {year = 2026}},
        {configurations = {design2 = 2}, features = {year = 2025}},
        {configurations = {design2 = 3}, features = {year = 2024}},
        {configurations = {design2 = 4}, features = {year = 2023}},
        {configurations = {design2 = 5}, features = {year = 2022}},
        {configurations = {design2 = 6}, features = {year = 2021}},
        {configurations = {design2 = 7}, features = {year = 2020}}
    },
    references = {
        "Year: ModHub identifies the selectable 2019-2026 model years; XML lists them in descending order under design2: https://www.farming-simulator.com/mod.php?mod_id=369476&title=fs2025"
    }
}

vehicles["FS25_ClaasTucano550_580:tucano550.xml"] = {
    features = {year = 2019},
    references = {
        "Year: ModHub identifies the series as model years 2019-2023 and explicitly dates the used 580 to 2019: https://www.farming-simulator.com/mod.php?mod_id=367559&title=fs2025"
    }
}

vehicles["FS25_New_HollandCX580:cxSeries.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 366489: https://www.farming-simulator.com/mod.php?mod_id=366489&title=fs2025",
        "Year: The CX5.80-CX6.90 generation replaced the earlier CX5080-6090 at the end of 2017: https://www.koneviesti.fi/en/konedata/puimurit/new-holland/new-holland-cx5-80-cx6-90-2017"
    }
}

vehicles["FS25_BizonZ056:xml/z056.xml"] = {
    features = {year = 1976},
    references = {
        "ModHub 364388: https://www.farming-simulator.com/mod.php?mod_id=364388&title=fs2025",
        "Year: Polish archival reporting dates series production of the Super Z056 to 1976-1994: https://bc.wbp.lodz.pl/Content/79950/NL_32_09-08-2012a.pdf#page=5"
    }
}

vehicles["FS25_CaseIH_AxialFlow_Series:caseIH23884WD.xml"] = {
    features = {year = 1999},
    variants = {
        {configurations = {motor = 2}, features = {year = 2003}},
        {configurations = {motor = 3}, features = {year = 2003}},
        {configurations = {motor = 4}, features = {year = 2006}},
        {configurations = {motor = 5}, features = {year = 2006}},
        {configurations = {motor = 6}, features = {year = 2006}},
        {configurations = {motor = 7}, features = {year = 2008}},
        {configurations = {motor = 8}, features = {year = 2008}}
    },
    references = {
        "Year: The eight motor configuration names explicitly specify four model years, from the 1999 2388 to the 2008 2588: https://www.farming-simulator.com/mod.php?mod_id=363318&title=fs2025"
    }
}

vehicles["FS25_Fortschritt_E516:E516.xml"] = {
    features = {year = 1977},
    references = {
        "ModHub 364509: https://www.farming-simulator.com/mod.php?mod_id=364509&title=fs2025",
        "Year: The 228 hp E 516 was introduced in 1977: https://www.koneviesti.fi/de/konedata/puimurit/fortschritt/fortschritt-e-512-e-516"
    }
}

vehicles["FS25_claasLexionSeries:lexionMontana.xml"] = {
    features = {year = 2023},
    references = {
        "ModHub 340753: https://www.farming-simulator.com/mod.php?mod_id=340753&title=fs2025",
        "Year: The XML preset list names the 5500 and 7700 Montana, both introduced for model year 2023: https://presse.danishagro.dk/pressreleases/claas-lexion-with-a-new-cab-more-power-and-new-cemos-automatic-functions-3196840"
    }
}

vehicles["FS25_JohnDeereTSeriesPack:tSeriesHillMaster.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 310283: https://www.farming-simulator.com/mod.php?mod_id=310283&title=fs2025",
        "Year: Matches the standard T-Series version of the same pack in Vehicle Years data/FS25_JohnDeereTSeriesPack_tSeries.xml"
    }
}

vehicles["FS25_New_Holland_CX580:cx6Series.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 356321: https://www.farming-simulator.com/mod.php?mod_id=356321&title=fs2025",
        "Year: The CX5.80-CX6.90 generation replaced the earlier CX5080-6090 at the end of 2017: https://www.koneviesti.fi/en/konedata/puimurit/new-holland/new-holland-cx5-80-cx6-90-2017"
    }
}

vehicles["FS25_New_Holland_CX580:cxSeries.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 356321: https://www.farming-simulator.com/mod.php?mod_id=356321&title=fs2025",
        "Year: The CX5.80-CX6.90 generation replaced the earlier CX5080-6090 at the end of 2017: https://www.koneviesti.fi/en/konedata/puimurit/new-holland/new-holland-cx5-80-cx6-90-2017"
    }
}

vehicles["FS25_SlcJohnDeere1175:slc1175Mec.xml"] = {
    features = {year = 1998},
    references = {
        "ModHub 356175: https://www.farming-simulator.com/mod.php?mod_id=356175&title=fs2025",
        "Year: A Granja documented the SLC 1175 with optional cab in February 1998. https://zebu.org.br/PortalUploads/Revistas/A_Granja/1998_Fevereiro/revista.pdf#page=16"
    }
}

vehicles["FS25_SlcJohnDeere1175:slc1175Hydro.xml"] = {
    features = {year = 2001},
    references = {
        "ModHub 356175: https://www.farming-simulator.com/mod.php?mod_id=356175&title=fs2025",
        "Year: Documented build year of a Brazilian SLC John Deere 1175 Hydro with factory cab. https://www.youtube.com/watch?v=G_ncARaD_5w"
    }
}

vehicles["FS25_newHollandCR_The_Collector_Edition:vehicles/newHolland/crSeries/crSeries.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 352459: https://www.farming-simulator.com/mod.php?mod_id=352459&title=fs2025",
        "Year: ModHub models the CR10.90 Revelation; the dealer identification chart dates the Revelation generation to model year 2018: https://johnsontractorknowledge.document360.io/help/identification-and-models"
    }
}

vehicles["FS25_ValtraBc4500:BC4500.xml"] = {
    features = {year = 2007},
    references = {
        "ModHub 346500: https://www.farming-simulator.com/mod.php?mod_id=346500&title=fs2025",
        "Year: Brazilian production of the Valtra BC 4500 began in October 2007. https://lexicarbrasil.com.br/valmet/"
    }
}

vehicles["FS25_ValtraBc4500:BC45004X4.xml"] = {
    features = {year = 2007},
    references = {
        "ModHub 346500: https://www.farming-simulator.com/mod.php?mod_id=346500&title=fs2025",
        "Year: Brazilian production of the Valtra BC 4500 began in October 2007. https://lexicarbrasil.com.br/valmet/"
    }
}

vehicles["FS25_claasJaguarSeries:jaguarSeries.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 377124: https://www.farming-simulator.com/mod.php?mod_id=377124&title=fs2025",
        "Year: The 462–925 hp seven-model range matches the Jaguar 900 MY2020 launch lineup with the new 990 flagship. https://www.farmmachinerylocator.co.uk/blog/ag-equipment-news/2019/10/claas-adds-new-flagship-jaguar-990-model-to-forage-harvester-lineup-numerous-other-jaguar-updates-announced"
    }
}

vehicles["FS25_JD_9000Series:series9000.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 374342: https://www.farming-simulator.com/mod.php?mod_id=374342&title=fs2025",
        "Year: The 770/870/970 hp 9700/9800/9900 configurations match Vehicle Years data/base_data_vehicles_johnDeere_series9000_series9000.xml and the original 2018 9000-series launch. https://www.producer.com/crops/new-deere-forage-harvester-touches-1000-horsepower/"
    }
}

vehicles["FS25_multiForagePack:xml/lhIIEvo.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 375006: https://www.farming-simulator.com/mod.php?mod_id=375006&title=fs2025",
        "Year: The XML uses the vanilla Lacotec LH II i3d with modified crop handling, matching Vehicle Years data/base_data_vehicles_lacotec_lhII_lhII.xml."
    }
}

vehicles["FS25_ClaasJaguar900:jaguar900.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 346152: https://www.farming-simulator.com/mod.php?mod_id=346152&title=fs2025",
        "Year: The late Jaguar 900 model range includes the 925 hp Jaguar 990 introduced for MY2020. https://www.farmmachinerylocator.co.uk/blog/ag-equipment-news/2019/10/claas-adds-new-flagship-jaguar-990-model-to-forage-harvester-lineup-numerous-other-jaguar-updates-announced"
    }
}

vehicles["FS25_ClaasPack:jaguar930_990/jaguar980.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 327465: https://www.farming-simulator.com/mod.php?mod_id=327465&title=fs2025",
        "Year: The wheeled 930–990 range matches the generation recorded by Vehicle Years in data/FS25_claasJaguarPack_jaguar980.xml; the Jaguar 990 debuted for MY2020. https://www.farmmachinerylocator.co.uk/blog/ag-equipment-news/2019/10/claas-adds-new-flagship-jaguar-990-model-to-forage-harvester-lineup-numerous-other-jaguar-updates-announced"
    }
}

vehicles["FS25_NH_FX:FX300.xml"] = {
    features = {year = 1995},
    references = {
        "ModHub 368962: https://www.farming-simulator.com/mod.php?mod_id=368962&title=fs2025",
        "Year: The FX 300, FX 375 and FX 450 configurations all entered production in 1995. https://www.tractorbook.de/erntemaschinen/feldh%C3%A4cksler/new-holland/"
    }
}

vehicles["FS25_JohnDeere9000_ContainerCarrier:series9000.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 371051: https://www.farming-simulator.com/mod.php?mod_id=371051&title=fs2025",
        "Year: The container-carrier conversion retains the 770/870/970 hp 9700/9800/9900 configurations from Vehicle Years data/base_data_vehicles_johnDeere_series9000_series9000.xml. https://www.producer.com/crops/new-deere-forage-harvester-touches-1000-horsepower/"
    }
}

vehicles["FS25_Bizon_z056:z056.xml"] = {
    features = {year = 1976},
    references = {
        "ModHub 366781: https://www.farming-simulator.com/mod.php?mod_id=366781&title=fs2025",
        "Year: Polish archival reporting dates series production of the Super Z056 to 1976-1994: https://bc.wbp.lodz.pl/Content/79950/NL_32_09-08-2012a.pdf#page=5"
    }
}

vehicles["FS25_NH_FR:fr780.xml"] = {
    features = {year = 2025},
    variants = {
        {configurations = {motor = 6}, features = {year = 2018}},
        {configurations = {motor = 7}, features = {year = 2018}},
        {configurations = {motor = 8}, features = {year = 2018}},
        {configurations = {motor = 9}, features = {year = 2018}},
        {configurations = {motor = 10}, features = {year = 2018}}
    },
    references = {
        "ModHub 344578: https://www.farming-simulator.com/mod.php?mod_id=344578&title=fs2025",
        "Year: The XML explicitly names configurations 1–5 MY2025 and 6–10 MY2018; New Holland confirms the revised MY2025 FR Forage Cruiser lineup and showed the flagship FR920 for the 2018 season. https://media.cnh.com/north-america/nha-latest-news/enhanced-in-cab-operation--new-crop-blockage-prevention-tech--customizable-steering-and-more-on-mode/s/1f633857-f63f-43c4-a51e-53f8b967f082"
    }
}

vehicles["FS25_Krone_BiGX_480_630:biGX580.xml"] = {
    features = {year = 2014},
    variants = {
        {configurations = {motor = 2}, features = {year = 2015}},
        {configurations = {motor = 4}, features = {year = 2015}}
    },
    references = {
        "ModHub 352729: https://www.farming-simulator.com/mod.php?mod_id=352729&title=fs2025",
        "Year: The original compact BiG X 480/580 generation debuted in late 2013, represented as 2014 in Vehicle Years data/FS25_Krone_BiGX_580_xml_BIGX_580.xml. KRONE presented the 530 and 630 in 2015. https://old.krone-agriculture.com/en/bigx25 and https://lectura.press/en/article/big-x-continues-to-grow/22037"
    }
}

vehicles["FS25_NewHolland900ChopperPack:NewHolland900Chopper.xml"] = {
    features = {year = 1984},
    references = {
        "ModHub 353998: https://www.farming-simulator.com/mod.php?mod_id=353998&title=fs2025",
        "Year: The New Holland parts catalog dates this 900 pull-type forage harvester to July 1984 through September 1999. https://www.messicks.com/catalogs/new-holland/900-nh-pull-type-forage-harvester-07-84-09-99"
    }
}

vehicles["FS25_ForageCruiserPack:foragecruiser.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 342271: https://www.farming-simulator.com/mod.php?mod_id=342271&title=fs2025",
        "Year: The XML references the vanilla FR780's store image and sound set and matches Vehicle Years data/base_data_vehicles_newHolland_fr780_fr780.xml. New Holland introduced the represented FR920 flagship in 2017. https://media.cnh.com/EMEA/new-holland/nha-latest-news/new-holland-extends-forage-harvester-range-with-new-flagship-fr920-forage-cruiser-and-introduces-new/s/fd4fa73c-eae0-4f9e-8809-653967af1eff"
    }
}

vehicles["FS25_agrifacHarvester:lightOptitraxx.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub 356177: https://www.farming-simulator.com/mod.php?mod_id=356177&title=fs2025",
        "Year: The LightTraxx and OptiTraxx premiered in Agrifac's Exxact range at SIMA 2013. https://www.landtechnikmagazin.de/erntemaschinen/neue-agrifac-zuckerruebenroder-baureihe-exxact-4026"
    }
}

vehicles["FS25_specialHarvestersPack:xml/lightOptitraxxMF.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub 342169: https://www.farming-simulator.com/mod.php?mod_id=342169&title=fs2025",
        "Year: The multifruit variant uses the Agrifac LightTraxx model introduced in 2013. https://www.landtechnikmagazin.de/erntemaschinen/neue-agrifac-zuckerruebenroder-baureihe-exxact-4026"
    }
}

vehicles["FS25_specialHarvestersPack:xml/epd540MF.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 342169: https://www.farming-simulator.com/mod.php?mod_id=342169&title=fs2025",
        "Year: Matches the base machine in Vehicle Years data/base_data_vehicles_oxbo_epd540E_epd540E.xml"
    }
}

vehicles["FS25_Case_A8800MR:a8800MR.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 379115: https://www.farming-simulator.com/mod.php?mod_id=379115&title=fs2025",
        "Year: Matches the base machine in Vehicle Years data/base_data_vehicles_caseIH_a8800MR_a8800MR.xml"
    }
}

vehicles["FS25_Jacto_Hover_500:Jacto_Hover_500.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 349718: https://www.farming-simulator.com/mod.php?mod_id=349718&title=fs2025",
        "Year: Jacto presented the two-row Hover 500 in August 2020. https://www.revistacanavieiros.com.br/conheca-os-detalhes-da-colhedora-de-duas-linhas-simples-lancada-pela-jacto"
    }
}

vehicles["FS25_PloegerEPD540:epd540.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 363824: https://www.farming-simulator.com/mod.php?mod_id=363824&title=fs2025",
        "Year: Farmers Weekly documented the 396 hp Ploeger EPD540 in July 2014. https://www.fwi.co.uk/machinery/pea-viner-s-bigger-drive-wheels-helps-steadiness"
    }
}

vehicles["FS25_DewulfVegetableHarvesterExtra:DewulfHarvester.xml"] = {
    features = {year = 2023},
    references = {
        "ModHub 365622: https://www.farming-simulator.com/mod.php?mod_id=365622&title=fs2025",
        "Year: Dewulf unveiled this second-generation ZKIV(SE) in May 2023. https://www.dewulfgroup.com/nl/nieuws/?detail=tweede-generatie-zkiv-van-dewulf-ziet-het-daglicht"
    }
}

vehicles["FS25_dewulfVegetableHarvester:zkivSe.xml"] = {
    features = {year = 2023},
    references = {
        "ModHub 350933: https://www.farming-simulator.com/mod.php?mod_id=350933&title=fs2025",
        "Year: Dewulf unveiled this second-generation ZKIV(SE) in May 2023. https://www.dewulfgroup.com/nl/nieuws/?detail=tweede-generatie-zkiv-van-dewulf-ziet-het-daglicht"
    }
}

vehicles["FS25_harvestgiant:xml/harvestGIANT.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 344751: https://www.farming-simulator.com/mod.php?mod_id=344751&title=fs2025",
        "Year: The XML retains Tiger 6S sound and ROPA Tiger chassis nodes. ROPA unveiled the Tiger 6S donor at Agritechnica 2019. https://www.ropa-maschinenbau.de/en/news/ropa-presents-the-new-tiger-6s/"
    }
}

vehicles["FS25_GET_GrimmePack:xml/ventor4150.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 344962: https://www.farming-simulator.com/mod.php?mod_id=344962&title=fs2025",
        "Year: Grimme debuted the Ventor 4150 at Agritechnica 2017. https://ausveg.com.au/app/uploads/publications/Potatoes-Australia_December-January-2018_Web.pdf#page=17"
    }
}

vehicles["FS25_ClaasJaguar695:jaguar695_mower.xml"] = {
    features = {year = 1992},
    references = {
        "ModHub 328366: https://www.farming-simulator.com/mod.php?mod_id=328366&title=fs2025",
        "Year: Matching model in Vehicle Years 1.0.0.6 data/FS25_ClaasJaguar695_jaguar695.xml"
    }
}

vehicles["FS25_E303_Pack:E303.xml"] = {
    features = {year = 1985},
    references = {
        "ModHub 331429: https://www.farming-simulator.com/mod.php?mod_id=331429&title=fs2025",
        "Year: Fortschritt E 303 complete swather system, DDR equipment register. https://www.ddr-landmaschinen.de/fahrzeugseiten/geraeteliste89.htm"
    }
}

vehicles["FS25_RopaMausPack:maus5.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 349780: https://www.farming-simulator.com/mod.php?mod_id=349780&title=fs2025",
        "Year: ROPA Maus 5 counterpart in Vehicle Years 1.0.0.6 data/base_data_vehicles_ropa_maus5_maus5.xml"
    }
}

vehicles["FS25_RopaMausPack:nawaRoMaus.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 349780: https://www.farming-simulator.com/mod.php?mod_id=349780&title=fs2025",
        "Year: ROPA NawaRo-Maus counterpart in Vehicle Years 1.0.0.6 data/base_data_vehicles_ropa_maus5_nawaRoMaus.xml"
    }
}

vehicles["FS25_ropaMaus5:maus5.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 349747: https://www.farming-simulator.com/mod.php?mod_id=349747&title=fs2025",
        "Year: ROPA Maus 5 counterpart in Vehicle Years 1.0.0.6 data/base_data_vehicles_ropa_maus5_maus5.xml"
    }
}

vehicles["FS25_oliveHarvestTrailer:oliveHarvestTrailer.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 363076: https://www.farming-simulator.com/mod.php?mod_id=363076&title=fs2025",
        "Year: The olive conversion retains all 86 node mappings of the Salek ANS 1900. Donor year from Vehicle Years 1.0.0.6 data/base_data_vehicles_salek_ans1900_ans1900.xml"
    }
}
