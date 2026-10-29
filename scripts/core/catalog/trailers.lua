-- ==========================================================
--             CATALOG: TRAILERS (trailers)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- strokeFlowLpm represents intermittent fold, door, tailgate, ramp, arm and axle cylinders; motorFlowLpm
-- covers tractor-fed motors that operate while switched on. Unloading-only conveyor motors have a different
-- duty cycle and are not added as continuous loading demand. Own PTO drives are excluded from motor demand.
-- The simulation does not read all trailer-body circuits yet. Unverified class estimates are retained explicitly.
local vehicles = ADS_VehicleCatalog.vehicles

-- Elmers HaulMaster grain cart: auger fold + door, tractor hydraulics.
vehicles["basegame:data/vehicles/elmersMfg/haulMaster/haulMaster.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- J&M X-Tended Reach 1112 grain cart: folding unloading auger, hydraulic door.
vehicles["basegame:data/vehicles/jmManufacturing/x1112/x1112.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Demco 850 single-auger grain cart: auger fold + door.
vehicles["basegame:data/vehicles/demco/series850/series850.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Annaburger AW 22.16 auger wagon on changing-system chassis: auger fold, door.
vehicles["basegame:data/vehicles/annaburger/aw2216/aw2216.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Fliegl Büffel forage/auger wagon: unloading auger and door.
vehicles["basegame:data/vehicles/fliegl/bueffel/bueffel.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Schuitemaker Rapide 580 V: PTO pickup/rotor, hydraulic RapidFlow intake roller, scraper floor and side conveyor.
-- Estimate 25 l/min at 150 bar for the intake roller during loading; unloading floor/conveyor motors have a different
-- duty cycle and are not included in this switched-on demand.
vehicles["basegame:data/vehicles/schuitemaker/rapide580V/rapide580V.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50, motorFlowLpm = 25, motorPressureBar = 150}
    },
    references = {"Schuitemaker Rapide 100-series brochure: hydraulic RapidFlow intake roller; V models have side conveyor (https://www.sr-schuitemaker.com/static/default/files/170472-rapide-UK-web.pdf)", "Review estimate: intake motorFlowLpm 25, motorPressureBar 150; cylinder flow 50 retained; unloading-only motor demand not represented"}
}

-- Annaburger AW 22.07 silage trailer on changing-system chassis: tailgate + push-off.
vehicles["basegame:data/vehicles/annaburger/aw2207/aw2207.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Brantner TA 12050 Power-Spread plus+: floor chain is hydraulically driven from the tractor; beaters are PTO-driven.
-- Estimate floor motor 20 l/min at 150 bar; retain 30 l/min intermittent tailgate/cylinder flow.
vehicles["basegame:data/vehicles/brantner/ta12050/ta12050.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30, motorFlowLpm = 20, motorPressureBar = 150}
    },
    references = {"Brantner Power-Spread plus+ brochure: standard tractor-fed hydraulic floor drive, mechanical PTO spreader driveline (https://www.hb-brantner.at/images/downloads/Brantner_Folder_PowerSpread_FINAL_small.pdf)", "Review estimate: motorFlowLpm 20, motorPressureBar 150; strokeFlowLpm 30 retained; optional own-oil supply not assumed"}
}

-- Fliegl PFW 18000 MaxxLine Plus slurry tanker: suction arm, doors, axle.
vehicles["basegame:data/vehicles/fliegl/pfw18000MaxxLinePlus/pfw18000MaxxLinePlus.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Annaburger AW 22.27 slurry tank on changing-system chassis.
vehicles["basegame:data/vehicles/annaburger/aw2227/aw2227.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Elmers Ravage straw blower: chute/blower swing.
vehicles["basegame:data/vehicles/elmersMfg/ravage/ravage.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Fliegl Schmetterling bale loader trailer: arms and tilt.
vehicles["basegame:data/vehicles/fliegl/butterfly/butterfly.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Kroeger PWO 24 bale trailer: hydraulic side restraints/folding frames, not a crane loading arm. Retain 40 l/min
-- estimated cylinder demand.
vehicles["basegame:data/vehicles/kroeger/pwo24/pwo24.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"FS25 pwo24.xml: folding side restraints and moving tools; no bale-loading crane", "Claude estimate: strokeFlowLpm (restraint/folding cylinders)"}
}

-- Fliegl DTS 5.9 low loader: hydraulic ramp/axle.
vehicles["basegame:data/vehicles/fliegl/dts59/dts59.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Schwarzmüller low loader 4A: ramp/axle.
vehicles["basegame:data/vehicles/schwarzmueller/lowloader4A/lowloader4A.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Demco Steel Drop Deck gooseneck trailer: ramps/axle.
vehicles["basegame:data/vehicles/demco/steelDropDeck/steelDropDeck.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Brandt H550 beavertail trailer: tilt/ramps.
vehicles["basegame:data/vehicles/brandt/h550/h550.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Brandt LandRoller 591A roller: wing fold.
vehicles["basegame:data/vehicles/brandt/landRoller591A/landRoller591A.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Farmtech DDK 2400 tipping trailer: tipping cylinders.
vehicles["basegame:data/vehicles/farmtech/ddk2400/ddk2400.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Farmtech EDK 650 tipping trailer.
vehicles["basegame:data/vehicles/farmtech/edk650/edk650.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Farmtech DPW 1800 flatbed: native XML has no movingTool or foldingPart for a loading arm or tipping bed. Legacy 35
-- l/min estimate retained as requested, but no active cylinder use is established; do not treat it as a verified
-- hydraulic requirement.
vehicles["basegame:data/vehicles/farmtech/dpw1800/dpw1800.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"FS25 dpw1800.xml: flatbed, no loading-arm movingTool or foldingPart", "Claude estimate: strokeFlowLpm 35 retained; hydraulic function/source not found, verify before adding runtime consumers"}
}

-- Farmtech Supercis 800 slurry tanker: suction arm, doors, axle.
vehicles["basegame:data/vehicles/farmtech/supercis800/supercis800.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Farmtech Variofex 750: hydraulic floor feed with continuously adjustable speed; mechanical PTO spreading unit.
-- Estimate floor motor 20 l/min at 150 bar; retain cylinder demand 30 l/min.
vehicles["basegame:data/vehicles/farmtech/variofex750/variofex750.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30, motorFlowLpm = 20, motorPressureBar = 150}
    },
    references = {"Farmtech Variofex brochure: continuously adjustable hydraulic scraper-floor feed from tractor (https://www.farmtech.eu/wp-content/uploads/2022/08/variofex_2022-de.pdf)", "Review estimate: motorFlowLpm 20, motorPressureBar 150; strokeFlowLpm 30 retained"}
}

-- Bergmann GTW 330 grain/auger wagon: auger fold + door.
vehicles["basegame:data/vehicles/bergmann/gtw330/gtw330.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Bergmann RRW 500 auger wagon: auger fold + door.
vehicles["basegame:data/vehicles/bergmann/rrw500/rrw500.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Bergmann HTW 65 tipping trailer.
vehicles["basegame:data/vehicles/bergmann/htw65/htw65.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Bergmann Shuttle 490 S loader wagon: pickup, floor, tailgate, axle.
vehicles["basegame:data/vehicles/bergmann/shuttle490S/shuttle490S.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Bergmann TSW 6240 W: hydraulic scraper-floor drive on both sides, mechanically PTO-driven beaters and spreader
-- discs. Estimate floor motors together at 30 l/min, 170 bar; retain cylinder demand 35 l/min.
vehicles["basegame:data/vehicles/bergmann/tsw6240w/tsw6240w.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35, motorFlowLpm = 30, motorPressureBar = 170}
    },
    references = {"Bergmann TSW brochure, TSW 6240 S/W: hydraulic scraper floor; PTO and mechanical spreader transmission (https://www.bergmann-goldenstedt.de/fileadmin/user_upload_en/Universalstreuer/Prospekte/TSW_4190-7340_EN_Prospekt_lr.pdf)", "Review estimate: combined floor motorFlowLpm 30 at motorPressureBar 170; strokeFlowLpm 35 retained"}
}

-- Fliegl Vario Chassis V2 trailer chassis: axle/steering.
vehicles["basegame:data/vehicles/fliegl/varioV2/varioV2.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Annaburger HTS 22B.79 changing-system chassis: lift, tilt, axle.
vehicles["basegame:data/vehicles/annaburger/hts22b79/hts22b79.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}

-- Schwarzmüller timber trailer: bunks and axle.
vehicles["basegame:data/vehicles/schwarzmueller/timberTrailer/timberTrailer.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: strokeFlowLpm (machine class)"}
}
