-- ==========================================================
--                 CATALOG: BALERS (balers)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- strokeFlowLpm represents intermittent tailgate, pickup, chute and axle cylinders; motorFlowLpm covers
-- tractor-fed wrapper drives while switched on. Whole-machine minimum flow is only a proxy for cylinder demand.
-- Own PTO hydraulic circuits are excluded from tractor motor demand. The self-propelled ZR5 has its own supply.
-- Values marked as estimates are not manufacturer specifications; see each entry for configuration assumptions.
local vehicles = ADS_VehicleCatalog.vehicles

-- Kuhn SB 1290 iD large square baler: bale chamber and knotter fan run on the baler's own PTO-driven hydraulics (Kuhn); the tractor serves cutter, chute and steered axle, ~60 l/min.
vehicles["basegame:data/vehicles/kuhn/sb1290ID/sb1290ID.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 60}
    },
    references = {"Claude estimate: all values (large square baler, tractor circuits only)"}
}

-- Krone BiG Pack 1290 HDP VC large square baler: tractor circuits for cutter, pickup and axle, ~60 l/min.
vehicles["basegame:data/vehicles/krone/bigPack1290HDPVC/bigPack1290HDPVC.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 60}
    },
    references = {"Claude estimate: all values (large square baler, tractor circuits only)"}
}

-- MF 2370 Ultra HD large square baler: ~60 l/min for pickup, chute and axle.
vehicles["basegame:data/vehicles/masseyFerguson/baler2370UHD/baler2370UHD.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 60}
    },
    references = {"Claude estimate: all values (large square baler, analog Krone 1290)"}
}

-- Claas Quadrant 5300 FC square baler: ~60 l/min for pickup, cutter and axle.
vehicles["basegame:data/vehicles/claas/quadrant5300/quadrant5300.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 60}
    },
    references = {"Claude estimate: all values (large square baler, analog Krone 1290)"}
}

-- MF 1840 small square baler: tractor hydraulics lift the pickup; plunger, pickup rotation and knotters are
-- mechanically PTO-driven. Cylinder flow 25 l/min remains estimated.
vehicles["basegame:data/vehicles/masseyFerguson/baler1840/baler1840.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"MF 1840 brochure: hydraulic pickup lift and mechanical baler driveline (https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/balers/mf-1840/A-A-16801-MF1840-Square-Baler_2020_Eng_V2_UB_2020.pdf)", "Claude estimate: strokeFlowLpm (small square baler pickup)"}
}

-- Kuhn VB 3190 variable round baler: tailgate, pickup and net wrap, ~45 l/min.
vehicles["basegame:data/vehicles/kuhn/vb3190/vb3190.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45}
    },
    references = {"Claude estimate: all values (variable-chamber round baler)"}
}

-- Krone VariPack V 190 XC Plus: tailgate, pickup, belts tension and net wrap, ~50 l/min.
vehicles["basegame:data/vehicles/krone/varipackV190XC/varipackV190XC.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: all values (variable-chamber round baler with cutter)"}
}

-- MF RB 4160V Protec: integrated wrapper ring/table drive estimated at 35 l/min, 150 bar, with 45 l/min cylinder
-- demand retained. Chamber belt-tension pressure 140/180 bar is not the wrapper motor pressure.
vehicles["basegame:data/vehicles/masseyFerguson/baler4160V/baler4160V.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45, motorFlowLpm = 35, motorPressureBar = 150}
    },
    references = {"Massey Ferguson RB V Protec: integrated wrapping ring/table and 140/180 bar chamber tension system (https://www.masseyferguson.com/en_us/products/hay-and-forage/round-balers/mf-rb-v-protec.html/)", "Review estimate: tractor-fed wrapper drive 35 l/min at 150 bar; exact oil supply circuit/flow not found; strokeFlowLpm 45 retained"}
}

-- Fendt Rotana 160 V Combi (MF RB 4160V parent): integrated wrapper ring/table drive estimated at 35 l/min, 150 bar,
-- with 45 l/min cylinder demand retained. Chamber belt-tension pressure 140/180 bar is not the wrapper motor pressure.
vehicles["basegame:data/vehicles/fendt/rotana160V/rotana160V.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45, motorFlowLpm = 35, motorPressureBar = 150}
    },
    references = {"Massey Ferguson RB V Protec: integrated wrapping ring/table and 140/180 bar chamber tension system (https://www.masseyferguson.com/en_us/products/hay-and-forage/round-balers/mf-rb-v-protec.html/)", "Review estimate: tractor-fed wrapper drive 35 l/min at 150 bar; exact oil supply circuit/flow not found; strokeFlowLpm 45 retained", "FS25 rotana160V.xml parentFile: MF baler4160V; same hydraulic specification"}
}

-- New Holland Pro-Belt 165: round baler with tailgate, pickup and cutter cylinders; no integrated film wrapper.
-- Cylinder flow 50 l/min remains estimated.
vehicles["basegame:data/vehicles/newHolland/proBelt165/proBelt165.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"FS25 proBelt165.xml: baler without baleWrapper specialization", "Claude estimate: strokeFlowLpm (belt round baler)"}
}

-- Case IH RB 456 HD Pro (Pro-Belt 165 parent): same values as the NH Pro-Belt 165.
vehicles["basegame:data/vehicles/caseIH/rb456/rb456.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50}
    },
    references = {"Claude estimate: all values (clone of NH Pro-Belt 165)"}
}

-- John Deere V452R: minimum tractor hydraulic flow 60 l/min. This is the whole-machine supply requirement, used as a
-- cylinder-cycle demand proxy.
vehicles["basegame:data/vehicles/johnDeere/v452R/v452R.xml"] = {
    features = {
        year = 2025,
        hydraulics = {strokeFlowLpm = 60}
    },
    references = {
        "Year: V452R launch in June 2025. https://www.deere.co.uk/en-gb/our-company/news/next-generation-of-round-balers",
        "John Deere HAY & FORAGE price/specification pages, 5 February 2026: V452R minimum hydraulic flow 60 l/min (https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/HAY_FORAGE_05FEB2026.pdf)", "Review selection: whole-machine minimum flow used for strokeFlowLpm; model-year detail may differ from FS25"
    }
}

-- John Deere C441R is a baler-wrapper; ring/table drive was missing. Retain cylinder flow 35 l/min and estimate
-- wrapper drive at 35 l/min, 150 bar. Density pressure is a closed circuit, not continuous motor flow.
vehicles["basegame:data/vehicles/johnDeere/c441R/c441R.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35, motorFlowLpm = 35, motorPressureBar = 150}
    },
    references = {"John Deere C441R product description: integrated wrapper up to 40 rpm; closed density circuit (https://www.haeuslers.com.au/WP/hay-baling-equipment/c441r/)", "Review estimate: tractor-fed wrapper drive 35 l/min at 150 bar; no manufacturer flow/pressure found; strokeFlowLpm 35 retained"}
}

-- Vermeer ZR5-1200 is a 200 hp self-propelled baler with a hydraulic baler drive, not a tractor-drawn baler-wrapper.
-- Estimated work supply 220 l/min at 250 bar covers baler motor 140 l/min at 180 bar (42 kW), cylinder demand 50 l/min
-- and reserve; traction hydrostat is excluded.
vehicles["basegame:data/vehicles/vermeer/zr5/zr5.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, strokeFlowLpm = 50, pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 250, ratedRpm = 2200, motorFlowLpm = 140, motorPressureBar = 180, autoThrottle = "proportional"}
    },
    references = {
        "Vermeer ZR5-1200: Cummins 4.5 L Tier 4 Final or Stage V diesel and hydrostatic zero-turn drive; service air not documented: https://www.vermeer.com/na/self-propelled-balers/zr5",
        "FS25 zr5.xml: engine maximum 2200 rpm; baler without baleWrapper specialization",
        "Review estimate: load-sensing equivalent work pump 220 l/min, relief 250 bar; baler motor 140 l/min at 180 bar; cylinder flow 50 l/min retained; actual pump specification not found"
    }
}
