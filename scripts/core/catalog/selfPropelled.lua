-- ==========================================================
--CATALOG: SELF-PROPELLED (selfPropelled)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Self-propelled sprayers, harvesters, mowers, feed mixers, road and utility equipment.
-- Published specifications are cited where available; all other values remain explicit estimates.
-- Work-pump capacity excludes traction. Spray-liquid flow must not be mistaken for hydraulic oil flow.
local vehicles = ADS_VehicleCatalog.vehicles

-- The workshop blower is independent of the chassis. This truck has no
-- pneumatic brake supply. The seven dispensing/return tanks are cargo.
vehicles["FS25_AdvancedDamageSystem:objects/ivecoDaily/daily.xml"] = {
    features = {
        year = 2024, -- also available without Vehicle Years
        engine = {fuelType = "diesel", turbocharger = true, electronicControl = true},
        transmission = {type = "automatic"},
        cooling = {fanDrive = "electronic"},
        equipment = {hasFrontDrivenAxle = true, hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
        -- F1C sump plus filter and heat exchanger. ZF total fill, not a partial oil change.
        fluidCapacities = {motorOilLiters = 7.7, transmissionHydraulicOilLiters = 9.5}
    },
    references = {
        "Daily 4x4, July 2024, 180 hp and Hi-Matic: https://www.iveco.com/au/-/media/IVECOdotcom/Australia/Products/Daily/July-24/Daily-4x4-Spec-Sheet---Web-Version.pdf?rev=1add957e98ed4b84b89376713d864d92",
        "IVECO Daily 4x4 F1C Euro VI 180 hp: https://www.iveco.com/slovakia/collections/catalogues/Documents/nove-daily/New_Daily_4x4_IVECO_SK.pdf",
        "70 S 18HA8 WX chassis, EDC, fan, brakes and ZF 8HP70L: https://tgp.iveco.de/tgp-23/fahrzeuge-light-tgp/70S18HWX.pdf",
        "Daily owner manual pp. 637-640, F1C and 8HP 70L family volumes: https://www.scribd.com/document/1043598069/Instrukcja-naprawy-i-obslugi-Iveco-EN"
    }
}

-- Agrifac Condor Endurance II sprayer (400 hp): boom lift/fold circuit, 110 l/min, 210 bar.
vehicles["basegame:data/vehicles/agrifac/condorEndurance2/condorEndurance2.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Claude estimate: all values (boom fold and height circuit, analog Patriot 4450)",
        "Agrifac Condor Endurance II operator manual: Cummins L9 common rail; FS25 models steering cylinders, with no service-air outlet confirmed: https://www.manualslib.com/manual/2523429/Agrifac-Endurance.html",
    }
}

-- Case IH Patriot 4450: estimated 100 l/min, 210 bar auxiliary work circuit. Steering, boom and axle adjustment share a
-- variable pump; liquid-product pump has its own gear-pump drive.
vehicles["basegame:data/vehicles/caseIH/patriot50/patriot50.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 100, reliefPressureBar = 210,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Case IH Patriot 4450 operator manual, hydraulic pumps section: variable auxiliary pump supplies steering/boom/axles; separate gear pump drives liquid-product motor: https://www.scribd.com/document/1069527741/Patriot-4450-ingle-s",
        "Review estimate: loadSensing approximates pressure-compensated variable pump, 100 l/min and 210 bar; work pump excludes separate liquid-product and traction pumps; transmission oil separation unverified",
        "Case IH documents an SCR diesel and hydraulic steering. The parts catalog lists an air compressor and the manual describes boom air purge; no service outlet for a blow gun confirmed: https://www.messicks.com/parts/new-holland/504308489",
    }
}

-- Agrio DINO II self-propelled sprayer.
vehicles["basegame:data/vehicles/agrio/dinoII/dinoII.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Agrio DINO: 285 hp Stage V FPT diesel; FS25 models hydraulic steering: https://www.agriohungary.com/permetezogepek/dino",
        "Agrio DINO parts index lists onboard pneumatics; a service-air outlet was not confirmed: https://www.agrio.cz/dily",
    }
}

-- Agrifac LightTraxx: estimated aggregate work supply 400 l/min at 1600 rpm, 250 bar for beet lifting, cleaning and
-- conveying; excludes propulsion.
vehicles["basegame:data/vehicles/agrifac/lightOptitraxx/lightOptitraxx.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 400, reliefPressureBar = 250, frontLiftCapacityKg = 3500,
            ratedRpm = 1600,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Review estimate: equivalent work hydraulics 400 l/min at 1600 rpm, 250 bar, 3500 kg header lift and circuit flags; scaled below larger Tiger/Holmer work systems, budget 260 l/min at 180 bar (78 kW) plus 140 l/min reserve; exact source not found",
        "HOLMER exxact LightTraxx brochure: 469 hp engine and electronic operating controls; no service-air system documented: https://www.holmer-maschinenbau.eu/fileadmin/user_upload/HOLMER_Welt/Downloadcenter/LightTraxx/1711_LightTraxx_EN_lores_1_.pdf",
        "FS25 models a diesel engine with DEF and hydraulic steering on the LightTraxx and OptiTraxx under this identity; no compressed-air supply coupling is declared."
    }
}

-- Krone BiG X 1180 forage harvester (1156 hp): 220 l/min, 210 bar.
vehicles["basegame:data/vehicles/krone/bigX1180/bigX1180.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 210, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "FS25 lift capacity: Kemper 390 Plus (4000 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Work pump and circuit estimates retained by analogy with the CLAAS JAGUAR 990 TERRA TRAC.",
        "KRONE BiG X 1180 specification: Liebherr V12 common rail: https://www.krone-agriculture.com/en/products/forage-harvesters/big-x-680-780-880-1180",
        "KRONE BiG X 1180 operating instructions, sections 20.3 and 23.1: cleaning gun, hose connections and air reservoir: https://manualzz.com/doc/62480070/krone-big-x-1180-operating-instructions"
    }
}

-- Krone BiG M 450: retain estimated 140 l/min, 210 bar for suspension, folding and height/pressure control. Cutting
-- units are mechanically driven, so mower engine power does not imply huge oil flow.
vehicles["basegame:data/vehicles/krone/bigM450/bigM450.xml"] = {
    features = {
        servicePoints = {hydraulicOilHose = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 210, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "KRONE BiG M 450 CV operator manual, hydraulic oil tank: stored drain hose opens the tank valve when connected. https://manualzz.com/doc/81518268/krone-ba-big-m-450-cv--bm105-14--operating-instructions",
        "KRONE BiG M 450 brochure: mower units driven through belts and driveshafts, hydraulic height/ground-pressure control: https://www.kroneamerica.com/siteart/pdf/BiG_M_450_US_web.pdf",
        "KRONE BiG M 450 product data: 449 hp Stage V Liebherr diesel: https://www.krone-agriculture.com/en/products/mower-conditioner/big-m-450",
        "KRONE operating instructions: hydraulic steering cylinder; air-conditioning and SCR compressors are documented, but no service-air outlet was found: https://manualzz.com/doc/62479286/krone-big-m-450-cr--bm105-17--operating-instructions",
        "Review estimate: work circuit 140 l/min, 210 bar, lift 3500 kg and circuit flags; no numerical pump specification found"
    }
}

-- Kuhn SPW Intense self-propelled mixer.
vehicles["basegame:data/vehicles/kuhn/spwIntense/spwIntense.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Kuhn SPW INTENSE product information: 250 hp Volvo diesel with SCR and multiple steering modes; no service-air outlet documented: https://www.kuhn.com.pl/sites/default/files/media-files/A72819EN_SPW_ProductInformation.pdf",
    }
}

-- Faresin Leader PF 2.26 Plus self-propelled mixer.
vehicles["basegame:data/vehicles/faresin/pf226/pf226.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Faresin Leader PF Plus brochure: 205 hp FPT diesel and steerable axles; no service-air outlet documented: https://fs.hubspotusercontent00.net/hubfs/4411355/Verkkosivut/Faresin/EN%20Faresin%20Mixer%20Wagon%202021.pdf",
        "Faresin mixer workshop manual: steering commands actuate hydraulic valves: https://www.scribd.com/document/1058327719/FARESIN-WORKSHOP-MANUAL-MIXER-WAGON",
    }
}

-- Oxbo AT5105 self-propelled applicator.
vehicles["basegame:data/vehicles/oxbo/at5105/at5105.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Oxbo AT5105 technical specifications: Scania DC13 diesel, hydraulic steering, compressor, approximately 40 L air reservoir and air hose coupling: https://oxbo.com/wp-content/uploads/2023/09/AT5105_23_EN_US_LETTER.pdf",
    }
}

-- ==========================================================
--                  ROAD AND UTILITY VEHICLES
-- ==========================================================

-- Kubota RTV-X1140: retain estimated dump-bed pump 20 l/min, 150 bar. Long cargo-bed capacity is 1102 lb (500 kg); the
-- short four-seat bed has a lower limit.
vehicles["basegame:data/vehicles/kubota/rtvx1140/rtvx1140.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 20, reliefPressureBar = 150, boomLiftCapacityKg = 500,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: Kubota RTV-X1140 WSM 9Y111-09960, nozzle holder and glow plug in the cylinder head: https://www.kubotabooks.com/AutoIndex/index.php?dir=Utility+Vehicles%2F&file=RTV-X1140+Workshop+Manual.pdf#page=135",
        "Kubota RTV-X1140 manufacturer brochure: long/short bed 1102/661 lb (500/300 kg), hydraulic bed lift standard: https://www.kubotausa.com/docs/default-source/brochure-sheets/construction-full-product-line-2024.pdf?sfvrsn=92feb8f7_4",
        "Review estimate: pump 20 l/min, 150 bar and circuit flags; 500 kg uses the two-seat long-bed configuration",
        "Kubota RTV-X1140 workshop manual 9Y111-09960: mechanical flyweight governor and hydrostatic power steering: https://www.kubotabooks.com/AutoIndex/index.php?dir=Utility+Vehicles%2F&file=RTV-X1140+Workshop+Manual.pdf",
    }
}

-- Kubota RTV-XG850 Sidekick: optional electro-hydraulic dump power pack represented by 12 l/min at 130 bar; actual
-- cargo rating 454 kg. Electric power steering is outside this circuit.
vehicles["basegame:data/vehicles/kubota/rtvxG850/rtvxG850.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = false,
            pumpType = "gear", pumpFlowLpm = 12, reliefPressureBar = 130, boomLiftCapacityKg = 454,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "none"
        }
    },
    references = {
        "Kubota Sidekick specification: cargo load 454 kg, manual dump standard, optional electric-hydraulic power lift: https://www.kubotausa.com/docs/default-source/spec-sheets/kubota-sidekick-rtv-xg850-specs.pdf",
        "Review estimate: optional power pack 12 l/min, 130 bar represented by gear; 130 bar is plausible for a small dump cylinder, not an agricultural 200 bar outlet; engine-rpm dependence is an ADS approximation, circuit flags",
        "Cold start: the Sidekick has a petrol engine despite the FS25 diesel consumer: https://www.kubotausa.com/docs/default-source/spec-sheets/kubota-sidekick-rtv-xg850-specs.pdf#page=1",
        "Kubota RTV-XG850 operator manual: electronic fuel injection and electric power steering: https://media.kubota.io/uploads/RTV-XG850-Utility-Vehicle-Manual.pdf",
    }
}

-- Skoda Enyaq Coupe RS iV: electric traction and electromechanical steering.
vehicles["basegame:data/vehicles/skoda/enyaq/enyaq.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Skoda Enyaq Coupe RS iV technical data: https://cdn.skoda-storyboard.com/2023/01/Technical_data_Enyaq_Coupe_RS_iV_12fc180a.pdf",
    }
}

-- Skoda Fabia IV: both TSI engines use electronic injection; steering assist is electromechanical.
vehicles["basegame:data/vehicles/skoda/fabia/fabia.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Skoda Fabia IV TSI engine lineup: https://www.skoda-storyboard.com/en/press-kits/the-new-skoda-fabia-media-launch-press-kit/engines-wide-range-of-power-outputs-and-lower-fuel-consumption/",
        "Skoda Fabia MQB-A0 chassis diagram: https://cdn.skoda-storyboard.com/2021/08/SKODA_FABIA_MQB_A0_platform.pdf",
    }
}

-- Skoda Kodiaq: standard and 239 PS RS variants both use electromechanical steering.
vehicles["basegame:data/vehicles/skoda/kodiaq/kodiaq.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    variants = {
        {configurations = {motor = 2}, features = {components = {glowPlugSet = true}}},
    },
    references = {
        "Cold start: Kodiaq RS 239 PS BiTDI CUAA glow plug fitment. The 190 PS rating alone does not distinguish TDI from TSI: https://www.autodoc.co.uk/car-parts/glow-plug-10252/skoda/kodiaq/kodiaq-ns7/134287-2-0-rs-bi-tdi-4x4",
        "Skoda first-generation Kodiaq technical data: https://cdn.skoda-storyboard.com/2018/02/TD-KODIAQ_en.pdf",
        "Skoda Kodiaq RS 176 kW TDI technical data: https://cdn.skoda-storyboard.com/2020/03/TD-KODIAQ-RS-diesel-en.pdf",
    }
}

-- Piaggio Ape 50: carbureted two-stroke and direct steering.
vehicles["basegame:data/vehicles/piaggio/ape50/ape50.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Piaggio Ape 50 factory service manual: carburetor, electronic ignition and mechanical steering: https://scootergrisen.org/scooterhjemmeside/download/piaggio_ape_servicemanual.pdf",
    }
}

-- Lizard Pickup 2017: fictional truck. Use a comparable 2017 mid-size pickup for the engine and steering.
vehicles["basegame:data/vehicles/lizard/pickup2017/pickup2017.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Review analogue: 2017 Chevrolet Colorado V6, 308 hp, direct injection and electric power steering: https://media.gm.com/dld/content/dam/Media/images/GMI/Releases/2016/0913-colorado/Colorado-Fact-Sheets.pdf",
    }
}

-- International Series 200: carbureted V8; ADS represents the power-steering-equipped trim.
vehicles["basegame:data/vehicles/international/series200/series200.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "International 1975 pickup brochure: Comanche V8 with electronic ignition and carburetion: https://www.auto-brochures.com/makes/International/International_US%20Pickup_1975.pdf",
        "Series 200 hydraulic power-steering pump fitment: https://www.napaonline.com/en/auto-parts/international/200_-_pickup/1975",
    }
}

-- Aprilia RX 125: engine ECU and direct handlebar steering.
vehicles["basegame:data/vehicles/aprilia/rx125/rx125.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Aprilia RX 125 Euro 5 technical data: Magneti Marelli MIUG4 ECU: https://wlassets.aprilia.com/wlassets/aprilia/master/tech_spec/E5/sx-rx-125-eu5/original/sx-rx-125-eu5.pdf",
    }
}

-- Antonio Carraro Tigrecar 3200 GST: compact transporter with a mechanical diesel.
vehicles["basegame:data/vehicles/antonioCarraro/tigrecar3200/tigrecar3200.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "Antonio Carraro Tigrecar 3200 technical data: Yanmar indirect-injection diesel: https://eski2.antoniocarraro.com.tr/frontend/files/AC-TractorPeople-Groundcare.pdf",
        "FS25 models a front steering cylinder and no air supply coupling",
    }
}

-- ==========================================================
--                HAND TOOLS AND RAIL VEHICLES
-- ==========================================================

vehicles["basegame:data/vehicles/brielmaier/motorMower29EFI/motorMower29EFI.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "Brielmaier 29 EFI brochure: fuel-injected Kohler twin and hydraulically driven wheel hubs; the handlebar control steers by varying wheel drive: https://brielmaier.com/Downloads_Brielmaier/Prospekte/Brielmaier_Brosch%C3%BCre_DE_2022_web.pdf",
    }
}

vehicles["basegame:data/vehicles/kaercher/hds9184M/hds9184M.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Kaercher HDS 9/18-4 M data sheet: the three-phase electric motor drives a water pump and a separate burner heats the water: https://s1.kaercher-media.com/documents/datasheets/machines/en_AE/1.077-810.0_PI_en_AE.pdf",
    }
}

-- FS25 rail vehicles follow the track and define no combustion fuel system or service-air connector.
vehicles["basegame:data/vehicles/train/locomotiveAS/locomotiveAS.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    }
}

vehicles["basegame:data/vehicles/train/locomotiveEU/locomotiveEU.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    }
}

vehicles["basegame:data/vehicles/train/locomotiveUS/forestryLocomotive.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    }
}
