-- ==========================================================
--             CATALOG: MOWERS AND HAY TOOLS (mowers)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Most mowers, rakes and tedders have PTO working drives; strokeFlowLpm estimates fold/lift cylinder demand.
-- Hydraulically driven tools such as SIP AIR additionally have motorFlowLpm/motorPressureBar. Published supply
-- requirements and estimated working pressures are identified per entry. Krone BiG M 450 is in selfPropelled.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- Service fills combine the working gearboxes and cutterbars. ADS estimates
-- scale with cutting width and the number of drive units, not tractor oil.
-- ELHO Duett 7300: reverse-drive double mower conditioner.
vehicles["basegame:data/vehicles/elho/duett7300/duett7300.xml"] = {
    features = {
        mower = {kind = "disc", hasConditioner = true, gearOilLiters = 12},
        servicePoints = {implementJointLubricationNode = "leftArmJoint", implementBearingLubricationNode = "ptoPipeLeftRef"},
        hydraulics = {hasHydraulicCylinders = true, hasHydraulicLines = true, strokeFlowLpm = 35}
    },
    references = {"https://www.elho.fi/en/products/mower-conditioners", "ADS estimate: strokeFlowLpm and gear oil"}
}

-- Kuhn GMD 3123 F front disc mower 3.1 m: lift/tilt cylinders, no motor.
vehicles["basegame:data/vehicles/kuhn/gmd3123F/gmd3123F.xml"] = {
    features = {
        mower = {kind = "disc", gearOilLiters = 5},
        servicePoints = {implementJointLubricationNode = "mower", implementBearingLubricationNode = "mowerRef"},
        hydraulics = {hasHydraulicCylinders = true, hasHydraulicLines = true, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: strokeFlowLpm", "ADS estimate: gear oil"}
}

-- Kuhn GMD 8730-FF butterfly combination 8.3 m: fold + lift.
vehicles["basegame:data/vehicles/kuhn/gmd8730/gmd8730.xml"] = {
    features = {
        mower = {kind = "disc", gearOilLiters = 10},
        servicePoints = {implementJointLubricationNode = "leftArmRefFrame", implementBearingLubricationNode = "leftMower"},
        hydraulics = {hasHydraulicCylinders = true, hasHydraulicLines = true, strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm", "ADS estimate: gear oil"}
}

-- Samasz KDF 341 S front disc mower 3.4 m.
vehicles["basegame:data/vehicles/samasz/kdf341S/kdf341S.xml"] = {
    features = {
        mower = {kind = "disc", gearOilLiters = 6, hasConditioner = true},
        servicePoints = {implementJointLubricationNode = "mowerMainArmRight", implementBearingLubricationNode = "localPTO01End"},
        hydraulics = {hasHydraulicCylinders = true, hasHydraulicLines = true, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: strokeFlowLpm", "ADS estimate: gear oil"}
}

-- Samasz XT 390 rear disc mower 3.9 m: swing arm + fold.
vehicles["basegame:data/vehicles/samasz/xt390/xt390.xml"] = {
    features = {
        mower = {kind = "disc", gearOilLiters = 6},
        servicePoints = {implementJointLubricationNode = "componentJointMower", implementBearingLubricationNode = "ptoLocalEnd"},
        hydraulics = {hasHydraulicCylinders = true, hasHydraulicLines = true, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: strokeFlowLpm", "ADS estimate: gear oil"}
}

-- Samasz KDD 941 STH butterfly combination 9.4 m.
-- The belts have their own 8.7 US gal HV 46 reservoir and return filter. Tractor oil lifts the decks.
vehicles["basegame:data/vehicles/samasz/kdd941STH/kdd941STH.xml"] = {
    features = {
        mower = {kind = "disc", gearOilLiters = 12, hasConditioner = true, hasMerger = true,
            hydraulicOilLiters = 33, hasHydraulicFilter = true},
        servicePoints = {implementJointLubricationNode = "leftMowerComponentJoint", implementBearingLubricationNode = "ptoLocalIn01"},
        hydraulics = {hasHydraulicCylinders = true, hasHydraulicLines = true, strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm", "ADS estimate: gear oil",
        "SaMASZ KDD 941 S/SL T (H) operator manual, conveyor hydraulic system: https://manualzz.com/doc/61035776/samasz-kdd-861-sl--kdd-941-s--kdd-941-w-operator-s-manual",
        "SaMASZ K0619PLEN008, p.23: https://www.samasz.pl/katalogi/katalogi/K0619PLEN008%20-%202020-04-01%20-%20KDD%20941%20STH%20%28SLTH%29.PDF"}
}

-- Vermeer TM 1410 trailed disc mower 6.3 m: fold + transport.
vehicles["basegame:data/vehicles/vermeer/tm1410/tm1410.xml"] = {
    features = {
        mower = {kind = "disc", gearOilLiters = 10},
        servicePoints = {implementJointLubricationNode = "componentJointMowerLeft", implementBearingLubricationNode = "localPtoMowerCenterEnd"},
        tillage = {hasTransportChassis = true},
        hydraulics = {hasHydraulicCylinders = true, hasHydraulicLines = true, strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm", "ADS estimate: gear oil"}
}

-- Krone Swadro S 350 single-rotor rake 3.5 m: lift only.
vehicles["basegame:data/vehicles/krone/swadroS350Highland/swadroS350Highland.xml"] = {
    features = {
        year = 2020,
        hydraulics = {strokeFlowLpm = 15}
    },
    references = {
        "Year: Swadro S 350 Highland launch in 2020. https://www.landtechnikmagazin.de/gruenland-futterernte/krone-stellt-schwader-swadro-s-350-highland-swadro-s-380-highland-vor-8802",
        "Claude estimate: strokeFlowLpm"
    }
}

-- Krone Swadro TS 970 twin-rotor rake 9.7 m: rotor lift + fold + swath-width.
vehicles["basegame:data/vehicles/krone/swadroTS970/swadroTS970.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Kuhn GA 4731 M single-rotor rake, 4.65 m: PTO rotor and intermittent lift/transport cylinders, estimated 25 l/min.
vehicles["basegame:data/vehicles/kuhn/ga4731/ga4731.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"FS25 ga4731.xml: single-rotor rake, not a twin-rotor machine", "Claude estimate: strokeFlowLpm"}
}

-- Pöttinger Top 1403 C 14 m four-rotor rake: 4 rotor lifts + fold.
vehicles["basegame:data/vehicles/poettinger/top1403/top1403.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 55}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Samasz Z2-840 H twin-rotor rake 8.4 m: rotor lift + fold.
vehicles["basegame:data/vehicles/samasz/z2840/z2840.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Krone Vendro 820 Highland tedder 8.2 m: fold.
vehicles["basegame:data/vehicles/krone/vendroKW820Highland/vendroKW820Highland.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Pöttinger Alpinhit 4.4 H tedder: fold.
vehicles["basegame:data/vehicles/poettinger/alpinHit44/alpinHit44.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Pöttinger Hit 16.18 T 17 m tedder: fold + lift + trailing axle.
vehicles["basegame:data/vehicles/poettinger/hit1618T/hit1618T.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Samasz P8-890 tedder 8.9 m: fold.
vehicles["basegame:data/vehicles/samasz/p8890Tedder/p8890Tedder.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- SIP AIR 300 F ALP belt merger: pickup and conveyor are hydraulically driven, not PTO-driven. Brochure lists oil flow
-- up to 60 l/min; use 60 for the motor group and retain cylinder peak 15 l/min. Motor working pressure 150 bar is
-- estimated.
vehicles["basegame:data/vehicles/sip/air300FAlp/air300FAlp.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 15, motorFlowLpm = 60, motorPressureBar = 150}
    },
    references = {"SIP AIR brochure: AIR 300 F ALP hydraulic pickup/conveyor drive, oil flow up to 60 l/min (https://www.lauksaimnieks.lv/udata/block_files/wynidigicy.pdf)", "Review estimate: motorPressureBar 150; strokeFlowLpm 15 retained; 60 l/min modeled full motor demand, not universally required minimum"}
}

-- SIP Favorit 254 rake.
vehicles["basegame:data/vehicles/sip/favorit254/favorit254.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 15}
    },
    references = {"Claude estimate: strokeFlowLpm"}
}

-- Merger and rotary rake with model years only.

vehicles["FS25_Kuhn_GA_4731:ga4731.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 368653: https://www.farming-simulator.com/mod.php?mod_id=368653&title=fs2025",
        "Year: KUHN introduced the 4.65 m GA 4731 in November 2017. https://www.farmcontractormagazine.com/news/machinery/new-mounted-grass-rake-from-kuhn.html"
    }
}

vehicles["basegame:data/vehicles/oxbo/windrower2340/windrower2340.xml"] = {
    features = {year = 2021},
    references = {
        "Year: Oxbo 2340 merger introduction in January 2021. https://www.youtube.com/watch?v=tjR2u8bvykI"
    }
}
