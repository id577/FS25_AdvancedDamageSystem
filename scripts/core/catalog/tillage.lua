-- ==========================================================
--             CATALOG: TILLAGE (tillage)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- strokeFlowLpm estimates intermittent folding, depth and packer-cylinder flow from frame size and width.
-- PTO/drawbar soil-working drives do not imply hydraulic motors. PNEUMATICSTAR-PRO 1200 adds a hydraulic
-- seed-air fan; its motor demand is separate from folding. Unverified class estimates are retained explicitly.
-- Standard tine/roller-ring construction verified against the base-game models for inspection wording.
-- Optional seed kits follow the purchased vehicle type. Their outlets use the existing soil tools
-- or spread seed above the ground. Finer carries only the distributor downstream of the front tank.
local vehicles = ADS_VehicleCatalog.vehicles

-- Lemken Koralin 9-840 cultivator.
vehicles["basegame:data/vehicles/lemken/koralin9840/koralin9840.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Lemken Smaragd 9/500K cultivator.
vehicles["basegame:data/vehicles/lemken/smaragd9_500k/smaragd9_500k.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Amazone Cenio 4000 Super cultivator (rigid).
vehicles["basegame:data/vehicles/amazone/cenio4000/cenio4000.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Horsch Finer 6 SL cultivator, 3-section.
vehicles["basegame:data/vehicles/horsch/finer6SL/finer6SL.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 50}
    },
    variants = {
        {configurations = {vehicleType = 2}, features = {
            seeding = {isCombined = true, usesTines = true, delivery = "pneumatic", meterDrive = "none", fanDrive = "none", preparation = "cultivator"},
            servicePoints = {
                seedDistributionMarker = {0.60, 1.20, 0.47}
            }
        }}
    },
    references = {"HORSCH Finer SL seed distribution via tines (https://cdn.horsch.com/celum/8295_original.pdf)", "Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Horsch Tiger 8 MT cultivator.
vehicles["basegame:data/vehicles/horsch/tiger8MT/tiger8MT.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 45}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Horsch Cultro 12 TC stubble mulcher, 3-section.
vehicles["basegame:data/vehicles/horsch/cultro12TC/cultro12TC.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 75}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Knoche EcoCultivator 300: the rear roller arm pivots on the rigid frame.
vehicles["basegame:data/vehicles/knoche/ecoCultivator300/ecoCultivator300.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        servicePoints = {implementJointLubricationNode = "backArm"}
    },
    references = {"GIANTS vehicle XML/I3D: backArm supports the rear roller and its hydraulic cylinder"}
}

-- Väderstad NZ Extreme 1425 cultivator.
vehicles["basegame:data/vehicles/vaderstad/nzExtreme1425/nzExtreme1425.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 70}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Väderstad TopDown 600 cultivator.
vehicles["basegame:data/vehicles/vaderstad/topDown600/topDown600.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 40}
    },
    variants = {
        {configurations = {vehicleType = 2}, features = {
            seeding = {isCombined = true, delivery = "pneumatic", meterDrive = "electric", fanDrive = "hydraulic", preparation = "cultivator"},
            servicePoints = {
                seedMeterMarker = {0.48, 1.40, 4.46},
                seedFanMarker = {-0.90, 1.43, 4.38},
                seedDistributionMarker = {1.30, 1.13, -1.20}
            }
        }}
    },
    references = {"BioDrill 360 (https://www.vaderstad.com/en/drilling/mountable-small-seeders/biodrill)", "Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Väderstad Carrier XL 625 disc harrow.
vehicles["basegame:data/vehicles/vaderstad/carrierXL625/carrierXL625.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Väderstad Rexius 1230 roller.
vehicles["basegame:data/vehicles/vaderstad/rexius1230/rexius1230.xml"] = {
    features = {
        tillage = {workingTool = "rollerRings"},
        hydraulics = {strokeFlowLpm = 65}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Farmet Softer 11 PS disc harrow.
vehicles["basegame:data/vehicles/farmet/softer11/softer11.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 55}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Bednar Swifterdisc XE 18400 Mega disc harrow, 3-section.
vehicles["basegame:data/vehicles/bednar/swifterdiscXEmega/swifterdiscXEmega.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 80}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Bednar Kator KN 8000Q Profi power harrow.
vehicles["basegame:data/vehicles/bednar/katorKNProfi8000/katorKNProfi8000.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Kuhn HR 6040 RCS power harrow.
vehicles["basegame:data/vehicles/kuhn/hr6040RCS/hr6040RCS.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Kuhn Prolander 7500 cultivator.
vehicles["basegame:data/vehicles/kuhn/prolander7500/prolander7500.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 45}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Treffler TGA 560 precision tine cultivator.
vehicles["basegame:data/vehicles/treffler/tga560/tga560.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Agromasz Grizzly X4 cultivator.
vehicles["basegame:data/vehicles/agromasz/grizzlyX4/grizzlyX4.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Einböck Taifun 900 RP58 cultivator.
vehicles["basegame:data/vehicles/einboeck/taifun900/taifun900.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Einböck Aerostar-Classic XXL 2400 weeder.
vehicles["basegame:data/vehicles/einboeck/aerostar2400/aerostar2400.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 80}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Einboeck PNEUMATICSTAR-PRO 1200: hydraulic seed-air fan on the 12 m version, unlike smaller electric-fan versions.
-- Estimate fan 35 l/min at 120 bar below the brochure 50 l/min maximum hydraulic supply; cylinder flow 65 l/min
-- remains a separate intermittent demand.
vehicles["basegame:data/vehicles/einboeck/pneumaticstarPro1200/pneumaticstarPro1200.xml"] = {
    features = {
        seeding = {isCombined = true, delivery = "pneumatic", meterDrive = "electric", fanDrive = "hydraulic", preparation = "cultivator"},
        servicePoints = {
            seedMeterMarker = {-0.53, 1.58, 1.23},
            seedFanMarker = {0.58, 1.68, 0.69},
            seedDistributionMarker = {1.85, 1.18, -0.89}
        },
        hydraulics = {strokeFlowLpm = 65, motorFlowLpm = 35, motorPressureBar = 120}
    },
    references = {"https://www.einboeck.at/en/products/seeding-and-fertilizing/pneumatic-seeding/p-box-sti/", "Einboeck PNEUMATICSTAR-PRO brochure: model 1200 hydraulic fan, maximum oil supply 50 l/min (https://www.einboeck.at/wp-content/uploads/2025/02/einboeck-produktinfo-pneumaticstar-pro-en.pdf)", "Review estimate: fan motorFlowLpm 35 and motorPressureBar 120, not manufacturer required operating values; strokeFlowLpm 65 retained"}
}

-- Unia Ares XL disc harrow.
vehicles["basegame:data/vehicles/unia/aresXL/aresXL.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Pöttinger Terradisc 10001 T disc harrow.
vehicles["basegame:data/vehicles/poettinger/terradisc10001T/terradisc10001T.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 55}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Pöttinger Terria 6040 cultivator, 3-section.
vehicles["basegame:data/vehicles/poettinger/terria6040/terria6040.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- John Deere 980 field cultivator.
vehicles["basegame:data/vehicles/johnDeere/cultivator980/cultivator980.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm (working width and fold sections)"}
}

-- Summers Superchisel CP2050 folding chisel cultivator, 18.28 m.
vehicles["basegame:data/vehicles/summersMfg/superChisel/superChisel.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 80}
    },
    references = {"GIANTS vehicle XML: 18.28 m multi-section folding chisel cultivator"}
}

-- Kinze Mach Till 412 high-speed folding disc harrow, 12.0 m.
vehicles["basegame:data/vehicles/kinze/machTill401/machTill401.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 65}
    },
    references = {"GIANTS vehicle XML: 12 m 16.1 t folding high-speed disc harrow"}
}

-- Knoche Crossmax 300 rigid disc harrow: hydraulic rear roller arm pivots on rollArm.
vehicles["basegame:data/vehicles/knoche/crossmax300/crossmax300.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20},
        servicePoints = {implementJointLubricationNode = "rollArm"}
    },
    references = {"GIANTS vehicle XML/I3D: rollArm rear roller linkage"}
}

-- Horsch Kredo 3 power harrow: hydraulic ridge markers.
vehicles["basegame:data/vehicles/horsch/versa3KR/kredo.xml"] = {
    features = {
        -- Just above the PTO input, clear of the mounted Versa drill.
        servicePoints = {inspectionMarker = {0, 0.90, 0.30}},
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"GIANTS vehicle XML: rigid 3 m power harrow with hydraulic ridge markers"}
}

-- Elmer's Super 7 multi-section folding tine harrow/weeder.
vehicles["basegame:data/vehicles/elmersMfg/super7/super7.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 75}
    },
    references = {"GIANTS vehicle XML: 3-part multi-section folding tine harrow"}
}

-- Gorenc Puler 600 folding tine weeder, 6.0 m.
vehicles["basegame:data/vehicles/gorenc/puler600/puler600.xml"] = {
    features = {
        tillage = {workingTool = "tines"},
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"GIANTS vehicle XML: 6 m folding tine weeder"}
}

-- Pöttinger Rotocare V 12400 folding rotary hoe weeder, 12.4 m.
vehicles["basegame:data/vehicles/poettinger/rotocareV12400/rotocareV12400.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45}
    },
    references = {"GIANTS vehicle XML: 12.4 m folding rotary hoe weeder"}
}

-- Dalbo POWERCHAIN 800 disc harrow.
vehicles["basegame:data/vehicles/dalbo/powerchain800/powerchain800.xml"] = {
    features = {},
    variants = {
        {configurations = {vehicleType = 2}, features = {
            seeding = {isCombined = true, delivery = "pneumatic", meterDrive = "electric", fanDrive = "hydraulic", preparation = "discHarrow"},
            servicePoints = {
                seedMeterMarker = {0.66, 1.53, 0.44},
                seedFanMarker = {-0.57, 1.85, -1.11},
                seedDistributionMarker = {2.50, 1.09, -0.24}
            }
        }}
    },
    references = {"https://www.dalboagro.com/products/stubble-cultivators/powerchain/", "GIANTS vehicle XML: extra hydraulic connections for the seeding configuration"}
}

-- Dalbo MaxiRoll 630 Greenline folding Cambridge roller, 6.3 m.
vehicles["basegame:data/vehicles/dalbo/maxiroll630Greenline/maxiroll630Greenline.xml"] = {
    features = {
        tillage = {workingTool = "rollerRings"},
        hydraulics = {strokeFlowLpm = 45}
    },
    variants = {
        {configurations = {vehicleType = 2}, features = {
            seeding = {isCombined = true, delivery = "pneumatic", meterDrive = "electric", fanDrive = "hydraulic", preparation = "roller"},
            servicePoints = {
                seedMeterMarker = {-0.62, 1.32, -1.78},
                seedFanMarker = {0.60, 1.35, -1.50},
                seedDistributionMarker = {1.23, 0.83, 0.32}
            }
        }}
    },
    references = {"Hydraulic fan option assumed for the in-game seed box (https://www.dalboagro.com/products/rollers/grass-rollers/maxiroll-greenline-3-section/)", "GIANTS vehicle XML: 6.3 m folding Cambridge roller"}
}
