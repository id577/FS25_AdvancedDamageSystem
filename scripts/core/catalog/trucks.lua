-- ==========================================================
--                CATALOG: TRUCKS (trucks)                
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Road trucks: an installed trailer wet kit is assumed for the simulation; chassis type alone does not specify it.
-- Pump figures remain estimates unless a particular installation is documented. PTO drive does not imply shared oil.
-- ratedRpm defaults to game motor maximum; this approximates an unknown PTO ratio or independent electric pump.
local vehicles = ADS_VehicleCatalog.vehicles

-- Mack Anthem: assumed trailer wet kit 80 l/min, 200 bar. PTO availability establishes compatibility, not a
-- factory-fitted pump of this flow.
vehicles["basegame:data/vehicles/mack/anthem/anthem.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 80, reliefPressureBar = 200,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "Cold start: Mack MP7/MP8 engine diagram, optional intake air heater, item 19: https://www.macktrucks.com/media/files/body-builder/2024/mack-section-2-final.pdf#page=5",
        "Mack Trucks, January 2022: Anthem mDRIVE accepts optional dual PTO, no fixed pump flow: https://www.macktrucks.com/mack-news/2022/mack-mdrive-automated-manual-transmission-now-available-with-left-and-right-dual-pto-option",
        "Review estimate: installed gear-pump wet kit 80 l/min at game motor maximum rpm, 200 bar, steering separate and separate work reservoir; PTO ratio and pump fitment unverified",
        "Mack MP7/MP8 body-builder manual identifies the ECM, power steering pump and air compressor; FS25 models the red trailer supply: https://bahamas.macktrucks.com/media/files/parts-and-service/support/body-builders/manuals/maint-1616139-mack-section-2pdfapproved.pdf",
    }
}

-- Mack Super-Liner 6x4 (500 hp, 1979): PTO gear pump 70 l/min, 190 bar.
vehicles["basegame:data/vehicles/mack/superliner1979/superliner1979.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "none"
        }
    },
    references = {
        "Claude estimate: all values (older PTO pump, analog Mack Anthem)",
        "The 1979 Super-Liner configuration predates Mack V-MAC electronic engine control (introduced in 1990): https://www.macktrucks.co.nz/about-mack/mack-history/1990-1999/",
        "Mack front axle and steering service manual documents hydraulic assist and the E9 steering pump; FS25 models the red trailer supply: https://www.scribd.com/document/687231387/101-reparacion",
    }
}

-- Volvo FH16 (600 hp): PTO gear pump 90 l/min, 210 bar.
vehicles["basegame:data/vehicles/volvo/fh16/fh16.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "Claude estimate: all values (Volvo FH PTO hydraulics, class estimate)",
        "Volvo FH16 D17 specifications cover the 600, 700 and 780 hp diesels with SCR and hydraulic steering assist. FS25 models the red trailer supply: https://www.volvotrucks.com/en-en/trucks/models/volvo-fh16-aero.html",
    }
}

-- Volvo FH Electric: estimated hydraulic power pack 60 l/min, 200 bar with its own oil tank. The truck still has a
-- transmission; electrical propulsion does not imply no gearbox.
vehicles["basegame:data/vehicles/volvo/fhElectric/fhElectric.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 200,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "Volvo Trucks, February 2023: electric, electro-mechanical and transmission-mounted PTO options, no universal pump flow: https://www.volvotrucks.com/en-en/news-stories/stories/2023/feb/purpose-built-electric-trucks-for-demanding-jobs.html",
        "Review estimate: gear-type hydraulic power pack 60 l/min, 200 bar, steering separate, work oil separate from transmission; represented at game motor maximum rpm, electric pump speed actually controlled independently",
        "Volvo FH Electric specification documents electric traction and Volvo Dynamic Steering, which uses hydraulic assist: https://stpi.it.volvo.com/STPIFiles/Volvo/ModelRange/fh62rte_che_gerch.pdf",
        "FS25 FH Electric enables the electric motors from the FH16 parent XML and retains its red trailer supply coupling",
    }
}

-- International CV Series (350 hp): PTO gear pump 70 l/min, 190 bar.
vehicles["basegame:data/vehicles/international/cvSeries/cvSeries.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "Cold start: International CV 6.6 L, option 12GAG automatic glow plugs: https://rosenbaueramerica.com/wp-content/uploads/2022/08/ROSENBAUER-14590-01-INTL-CV-4X4-2-DOOR-CAB-84-IN.-CA-CHASSIS-SPECS-2-16-22.pdf#page=2",
        "Claude estimate: all values (medium truck PTO pump)",
        "International CV Series: 350 hp 6.6 L diesel and Bosch S2 8014 Plus hydraulic steering gear; FS25 models no trailer air supply: https://www.international.com/products/trucks/series/cv",
    }
}

-- Volvo VNX 300 (500 hp): PTO gear pump 90 l/min, 210 bar.
vehicles["basegame:data/vehicles/volvo/vnx300/vnx300.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "Cold start: Volvo D13 engine diagram, optional intake air heater, item 19: https://www.volvotrucks.us/media/vtna/files/shared/body-builder/manuals/2025/pc04-volvo-section-2-approved.pdf#page=6",
        "Claude estimate: all values (analog Volvo FH16)",
        "Volvo VNX specifications list the D13 diesel and Volvo Dynamic Steering with hydraulic assist; FS25 models the red trailer supply: https://www.volvotrucks.us/trucks/all-new-vnx/",
    }
}

-- Lizard Multi-Purpose Truck (170 hp): PTO gear pump 50 l/min, 190 bar.
vehicles["basegame:data/vehicles/lizard/multiPurposeTruck/multiPurposeTruck.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        },
        -- Cargo on the bed covers the default marker at the vehicle centre: put it by the cab.
        servicePoints = {inspectionMarker = {0, 1.125, 2.15}}
    },
    references = {
        "Claude estimate: all values (PTO pump of a light truck)",
        "The fictional 170 hp Dragon is modeled here with electronic diesel control and hydraulic steering by analogy with the Isuzu N75.150; FS25 models no trailer air supply: https://isuzu-ireland.com/wp-content/uploads/2024/07/E_VI_N75_150_E.pdf",
    }
}

-- Mack Black Anthem: the game XML inherits the Anthem engines, steering and trailer air supply.
vehicles["basegame:data/vehicles/mack/anthem/anthemBlack.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "stepped"},
    },
    references = {
        "Cold start: Mack MP7/MP8 engine diagram, optional intake air heater, item 19: https://www.macktrucks.com/media/files/body-builder/2024/mack-section-2-final.pdf#page=5",
        "FS25 parentFile: data/vehicles/mack/anthem/anthem.xml"
    }
}

-- International Transtar II Eagle: period mechanical 400 hp diesel and hydraulic steering.
vehicles["basegame:data/vehicles/international/transtarII/transtarIIEagle.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "International Harvester Transtar II CO/COF-4070B specifications: https://www.wisconsinhistory.org/record/multi/W01B3M3",
        "Period 400 hp Cummins PT diesel used as the engine analogue: the NTC-400 manual documents a mechanical flyweight governor: https://www.scribd.com/doc/70010897/Cummins-NTC-400-Svc-Repair-Vol-1",
        "ADS represents a power-steering-equipped 4070B. FS25 models the red trailer supply",
    }
}

-- Riedler FH16 RUL-HKR: forestry body on the Volvo FH16 chassis.
vehicles["basegame:data/vehicles/riedler/timberFrameFH16/timberFrameFH16.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "stepped"},
    },
    references = {
        "Volvo FH16 D17 specifications match the 600, 700 and 780 hp engine choices in FS25: https://www.volvotrucks.com/en-en/trucks/models/volvo-fh16-aero.html",
        "FS25 Riedler FH16 has a red trailer air supply coupling",
    }
}
