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
local vehicles = ADS_VehicleCatalog.vehicles

-- CLAAS LEXION 6900 class (~450 hp): Claude estimate 140 l/min, 205 bar, header lift 5500 kg.
vehicles["basegame:data/vehicles/claas/lexion6900/lexion6900.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 205, frontLiftCapacityKg = 5500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; analog Lexion 7000/8000 scaled by power)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- CLAAS LEXION 8000 (up to 790 hp): Claude estimate 170 l/min, 210 bar, header lift 7500 kg.
vehicles["basegame:data/vehicles/claas/lexion8900/lexion8900.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 210, frontLiftCapacityKg = 7500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; large-combine class, header lift for 12 m+ headers)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- CLAAS EVION 450 (258 hp): Claude estimate 100 l/min, 200 bar, header lift 3500 kg.
vehicles["basegame:data/vehicles/claas/evion450/evion450.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 100, reliefPressureBar = 200, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; small-combine class)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- John Deere S7: published feederhouse lift 5200 kg; work flow 150 l/min and 210 bar remain class estimates,
-- independent of mechanical threshing power.
vehicles["basegame:data/vehicles/johnDeere/seriesS7/seriesS7.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 210, frontLiftCapacityKg = 5200,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"John Deere S7 manufacturer brochure, feederhouse lift 5200 kg: https://maszyny.agroefekt.pl/wp-content/uploads/2024/06/Broszura-S7.pdf", "Review estimate: work pump LS 150 l/min, 210 bar and circuit flags; exact pump specification not found"}
}

-- John Deere X9 1100: standard feederhouse lift 6150 kg. Work pump flow 170 l/min and 210 bar remain estimates.
vehicles["basegame:data/vehicles/johnDeere/seriesX9/seriesX9.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 210, frontLiftCapacityKg = 6150,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"John Deere X9 brochure yy2414200, standard lift capacity 6150 kg, pp. 36-37; X9 family specification also published here: https://www.deere.ch/de/m%C3%A4hdrescher/serie-x/x9-1000/", "Review estimate: work pump type/flow/pressure and circuit flags; exact pump specification not found"}
}

-- New Holland CR11 (775 hp): Claude estimate 170 l/min, 210 bar, header lift 8500 kg.
vehicles["basegame:data/vehicles/newHolland/cr11/cr11.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 210, frontLiftCapacityKg = 8500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; largest combine class, 12.5 m headers)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- New Holland CH7.70 (374 hp): Claude estimate 120 l/min, 200 bar, header lift 4500 kg.
vehicles["basegame:data/vehicles/newHolland/chSeries/chSeries.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, frontLiftCapacityKg = 4500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; mid-combine class)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Case IH Axial-Flow 7160 (460 hp): Claude estimate 140 l/min, 210 bar, header lift 5500 kg.
vehicles["basegame:data/vehicles/caseIH/axialFlow150/axialFlow150.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 210, frontLiftCapacityKg = 5500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; analog class 450 hp)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- CLAAS JAGUAR 990 Terra Trac (925 hp): Claude estimate 180 l/min, 210 bar, header lift 3800 kg.
vehicles["basegame:data/vehicles/claas/jaguar990TT/jaguar990TT.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 180, reliefPressureBar = 210, frontLiftCapacityKg = 3800,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; large forage harvester, pickup/header lift)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- John Deere 9000 forage harvester (770 hp): Claude estimate 150 l/min, 210 bar, header lift 3500 kg.
vehicles["basegame:data/vehicles/johnDeere/series9000/series9000.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 210, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; large forage harvester)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- New Holland FR 780 (775 hp): Claude estimate 150 l/min, 210 bar, header lift 3500 kg.
vehicles["basegame:data/vehicles/newHolland/fr780/fr780.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 210, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; large forage harvester, analog JD 9000)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Fendt Katana (650 hp): Claude estimate 130 l/min, 200 bar, header lift 3200 kg.
vehicles["basegame:data/vehicles/fendt/katana/katana.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 130, reliefPressureBar = 200, frontLiftCapacityKg = 3200,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; forage harvester 650 hp)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Ropa Tiger 6S: aggregate equivalent work supply is estimated at 600 l/min at 1600 rpm, 280 bar; the real machine has
-- multiple separately controlled pumps.
vehicles["basegame:data/vehicles/ropa/tiger6S/tiger6S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 600, reliefPressureBar = 280, frontLiftCapacityKg = 5000,
            ratedRpm = 1600,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"HANSA-FLEX Hydraulikpresse 3/2021: Tiger 6S has 15 hydraulic pumps (11 variable axial piston), 19 oil motors: https://www.hansa-flex.de/fileadmin/hansaflex/News_and_Events/Hydraulikpresse/2021/HP_3-2021_lowres_doppelseitig.pdf", "Review estimate: 600 l/min aggregate work capacity at 1600 rpm, 280 bar, 5000 kg lift and circuit flags; approximate continuous work budget 400 l/min at 180 bar (120 kW), 200 l/min reserve; propulsion excluded, no manufacturer aggregate flow found"}
}

-- Holmer Terra Dos 5-40: estimated aggregate work hydraulics 500 l/min at 1300 rpm, 280 bar, excluding traction; supply
-- covers cleaning, elevator and lifter transients.
vehicles["basegame:data/vehicles/holmer/terraDosT540/terraDosT540.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 500, reliefPressureBar = 280, frontLiftCapacityKg = 4500,
            ratedRpm = 1300,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Holmer Terra Dos 5: engine 480 kW and normal harvesting speed 1050-1300 rpm, no aggregate oil flow published: https://holmer-americas.com/en/products/terra-dos/base-machines", "Review estimate: 500 l/min equivalent work capacity at 1300 rpm, 280 bar, 4500 kg lift and circuit flags; budget 330 l/min at 180 bar (99 kW) plus 170 l/min reserve, not the sum of traction pumps"}
}

-- Oxbo EPD540e: estimated aggregate work supply 300 l/min at 1500 rpm, 240 bar for picking, threshing and conveying;
-- propulsion excluded.
vehicles["basegame:data/vehicles/oxbo/epd540E/epd540E.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 300, reliefPressureBar = 240, frontLiftCapacityKg = 2500,
            ratedRpm = 1500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Oxbo EPD540e manufacturer sheet: 291 kW at 1500 rpm, hydraulic oil tank 390 l (tank volume is not pump flow): https://www.oxbo.com/app/uploads/2022/08/EPD540e_DE.pdf", "Review estimate: 300 l/min work capacity, 240 bar, 2500 kg header lift and circuit flags; budget 200 l/min at 180 bar (60 kW) with 100 l/min reserve; precise pump flow not found"}
}

-- New Holland Braud 9070L: aggregate work supply estimate 180 l/min, 220 bar for shaker, cleaning fans, conveyors and
-- cylinders; propulsion excluded.
vehicles["basegame:data/vehicles/newHolland/braud9070L/braud9070L.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 180, reliefPressureBar = 220,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"New Holland Braud high-capacity brochure: variable multi-function hydraulics, increased pump displacement; exact work flow not stated: https://assets.cnhindustrial.com/nhag/nar/en-us/assets/pdf/grape-harvesters/braud-compact-high-capacity-grape-harvesters-brochure-us-en.pdf", "Review estimate: variable work pumps represented by loadSensing; 180 l/min at 220 bar, continuous work budget 120 l/min with transient reserve; circuit flags retained; source for exact oil flow not found"}
}

-- New Holland Braud 9090X Olive: aggregate work supply estimate 220 l/min, 220 bar for shaker, cleaning fans, conveyors
-- and cylinders; propulsion excluded.
vehicles["basegame:data/vehicles/newHolland/braud9090X/braud9090X.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 220,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"New Holland Braud high-capacity brochure: variable multi-function hydraulics, increased pump displacement; exact work flow not stated: https://assets.cnhindustrial.com/nhag/nar/en-us/assets/pdf/grape-harvesters/braud-compact-high-capacity-grape-harvesters-brochure-us-en.pdf", "Review estimate: variable work pumps represented by loadSensing; 220 l/min at 220 bar, continuous work budget 150 l/min with transient reserve; circuit flags retained; source for exact oil flow not found"}
}

-- Case IH Austoft 8800 MR: estimated aggregate work supply 500 l/min, 250 bar for base cutters, chopper, extractors and
-- elevator, excluding hydrostatic travel.
vehicles["basegame:data/vehicles/caseIH/a8800MR/a8800MR.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 500, reliefPressureBar = 250, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Review estimate: equivalent multi-pump work system 500 l/min, 250 bar, 3500 kg lift and circuit flags; budget 330 l/min at 180 bar (99 kW), 170 l/min reserve. Original 150 l/min represented auxiliary functions only; reliable numerical pump source not found"}
}

-- John Deere CP690 cotton picker (590 hp): Claude estimate 280 l/min, 240 bar, picker-head lift 6000 kg; pump covers the built-in picking units, basket and module former.
vehicles["basegame:data/vehicles/johnDeere/cp690/cp690.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 280, reliefPressureBar = 240, frontLiftCapacityKg = 6000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; fixed-equipment cotton picker, pump sized for its own drives)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Case IH Module Express 635 cotton picker (415 hp): Claude estimate 250 l/min, 240 bar, picker-head lift 5000 kg.
vehicles["basegame:data/vehicles/caseIH/moduleExpress635/moduleExpress635.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 250, reliefPressureBar = 240, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; fixed-equipment cotton picker with module builder)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Massey Ferguson Beta 7360 AL4 combine (306 hp): Claude estimate 120 l/min, 200 bar, header lift 4000 kg.
vehicles["basegame:data/vehicles/masseyFerguson/beta7360AL4/beta7360AL4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, frontLiftCapacityKg = 4000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; 306 hp combine class)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Fendt 5275 C SL combine (MF Beta 7360 AL4 clone): same values as the original.
vehicles["basegame:data/vehicles/fendt/series5275csl/series5275csl.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120, reliefPressureBar = 200, frontLiftCapacityKg = 4000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (clone of MF Beta 7360 AL4)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Massey Ferguson 8570 (250 hp): Claude estimate 110 l/min, 200 bar, header lift 3500 kg.
vehicles["basegame:data/vehicles/masseyFerguson/mf8570/mf8570.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (exact work-pump source not found; mid-size harvester class)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Case IH Axial-Flow 11 (New Holland CR11 clone): same values as the original (170 l/min, 210 bar, header lift 8500 kg).
vehicles["basegame:data/vehicles/caseIH/af11/af11.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 210, frontLiftCapacityKg = 8500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (clone of New Holland CR11)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Grimme Ventor 4150: estimated aggregate work supply 500 l/min, 250 bar for lifting, cleaning webs, separation and
-- elevators, excluding traction.
vehicles["basegame:data/vehicles/grimme/ventor4150/ventor4150.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 500, reliefPressureBar = 250, frontLiftCapacityKg = 6000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Review estimate: equivalent work-pump capacity 500 l/min, 250 bar, lift 6000 kg and circuit flags; budget 330 l/min at 180 bar (99 kW) with 170 l/min reserve for cylinders/reversing; exact pump flow source not found"}
}

-- Ropa Maus 5: estimated aggregate work supply 450 l/min at 1500 rpm, 230 bar. Six separate pump circuits drive
-- rollers/conveyors in addition to the LS cylinder pump.
vehicles["basegame:data/vehicles/ropa/maus5/maus5.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 450, reliefPressureBar = 230, boomLiftCapacityKg = 4000,
            ratedRpm = 1500,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"ROPA Maus 5 manufacturer brochure: four variable pumps for roller drives, two for conveyors, one LS cylinder pump and one fan pump: https://www.ropa-maschinenbau.de/site/assets/files/5834/ropa_maus_5_ru_p800007ru.pdf", "Review estimate: effective aggregate 450 l/min at 1500 rpm, 230 bar and lift 4000 kg; continuous-drive budget 300 l/min at 160 bar (80 kW), 150 l/min reserve; steering budgeted from work supply, separate gearbox oil; exact aggregate flow not found"}
}
