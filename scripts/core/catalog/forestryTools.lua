-- ==========================================================
--             CATALOG: FORESTRY TOOLS (forestryTools)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Wood chippers, tractor winches and timber crane trailers: motorFlowLpm is the chipper infeed drive that runs
-- while the machine is turned on, strokeFlowLpm the crane, slewing and bunk cylinders, liftCapacityKg the
-- crane lift at full reach. Flow, pressure and capacity figures remain model estimates by machine class.
local vehicles = ADS_VehicleCatalog.vehicles

-- Jenz HEM 922 DQ Cobra Hybrid chipper: infeed rollers + knuckle crane. Estimate motor working pressure at
-- 160 bar (24 kW at 90 l/min), leaving room for the LS margin below the fallback 200 bar pump relief.
vehicles["basegame:data/vehicles/jenz/cobraHybrid/cobraHybrid.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, motorFlowLpm = 90, motorPressureBar = 160, strokeFlowLpm = 60, autoThrottle = "proportional"}
    },
    references = {
        "JENZ Cobra: Smart Hydraulic controls infeed; hydraulic material discharge (https://www.jenz.de/en/products/chipper/self-propelled/cobra)",
        "Review estimate: motor working pressure 160 bar, 24 kW at 90 l/min, with LS pressure margin below 200 bar relief; not an OEM pressure specification",
        "Claude estimate: motorFlowLpm 90 and strokeFlowLpm 60 retained",
        "JENZ Cobra Hybrid uses a MAN Euro 6 diesel chassis; MAN documents hydraulic steering. FS25 models the red trailer supply: https://www.man.eu/global/en/truck/assistance-systems/active-steering-system/man-comfortsteering.html",
    }
}

-- Heizomat HM 10-500 KF PTO chipper: infeed + crane.
vehicles["basegame:data/vehicles/heizomat/hm10500KF/hm10500KF.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 50}
    },
    references = {"Claude estimate: machine class"}
}

-- Tajfun EGV 65 AHK SG mounted winch: slewing and rope-guide cylinders.
vehicles["basegame:data/vehicles/tajfun/egv65AHK_SG/egv65AHK_SG.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Pfanzelt DW P 186 double winch.
vehicles["basegame:data/vehicles/pfanzelt/dwp186/dwp186.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Pfanzelt Felix self-propelled forwarder: crane + bunks.
vehicles["basegame:data/vehicles/pfanzelt/felix/felix.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, strokeFlowLpm = 50, liftCapacityKg = 800, autoThrottle = "proportional"}
    },
    references = {
        "Claude estimate: machine class",
        "Pfanzelt Felix: Deutz TCD 6.1 Stage V and articulated steering; FS25 models articulation cylinders and brake air, with no supply coupling: https://www.pfanzelt.com/en/forestry-tractors/felix-4-wheel/",
    }
}

-- Pfanzelt P13 4272 timber crane trailer: crane + bunks.
vehicles["basegame:data/vehicles/pfanzelt/rwgP13/rwgP13.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50, liftCapacityKg = 800}
    },
    references = {"Claude estimate: machine class"}
}

-- Kesla 144ND timber crane trailer: crane + bunks.
vehicles["basegame:data/vehicles/kesla/nd144/nd144.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45, liftCapacityKg = 700}
    },
    references = {"Claude estimate: machine class"}
}
