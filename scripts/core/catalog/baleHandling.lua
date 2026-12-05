-- ==========================================================
--             CATALOG: BALE HANDLING (baleHandling)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- strokeFlowLpm represents intermittent cylinder demand; motorFlowLpm covers externally supplied wrapper drives.
-- Published whole-machine flow is not an exact motor/cylinder split; allocations and working pressures are marked
-- as estimates. Independent engine/PTO hydraulic packs are documented, but current catalog fields cannot isolate
-- their cylinder demand from the tractor. liftCapacityKg refers to the bale-loader arm, not trailer payload.
local vehicles = ADS_VehicleCatalog.vehicles

-- Göweil G-1 F125 fixed-chamber round baler: tailgate, pickup, net/film wrapping.
vehicles["basegame:data/vehicles/goeweil/g1F125/g1F125.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: all values (machine class)"}
}

-- Goweil G-1 F125 Kombi: manufacturer minimum supply 80 l/min, optimal 105 l/min. Model allocation: wrapper motor 60
-- and cylinder peak 45 l/min, totalling 105; split and motor pressure 150 bar are estimates. Supply limit 200 bar is
-- not motor working pressure.
vehicles["basegame:data/vehicles/goeweil/g1F125Kombi/g1F125Kombi.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45, motorFlowLpm = 60, motorPressureBar = 150}
    },
    references = {"Goweil G-1 F125 Kombi technical requirements: minimum 80 l/min, optimal 105 l/min, maximum 200 bar (https://www.goeweil.com/de-be/produktwelt/rundballenpressen/g-1-f125-kombi/)", "Review estimate: motor/cylinder allocation 60/45 l/min, motorPressureBar 150; phases are not resolved by catalog data"}
}

-- Goweil VARIO-Master V140 stationary baler-wrapper: chamber, conveyors and wrapper use onboard hydraulics,
-- powered by PTO or an optional electric motor. Retain 40 l/min estimated cylinder demand; own working motors
-- are excluded from tractor demand. Internal folding versus tractor drawbar supply is not isolated by ADS.
vehicles["basegame:data/vehicles/goeweil/varioMaster/varioMaster.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Goweil VARIO-Master V140: onboard hydraulic system with cooler, hydraulically powered chamber/table; optional 90 kW electric drive (https://www.goeweil.com/en/products/industrial-baling-wrapping-technology/vario-master-v140/)", "FS25 varioMaster.xml: stationary baler with integrated wrapper and input PTO", "Claude estimate: strokeFlowLpm 40 retained; published 10 l oil requirement is a volume, not a flow; exact cylinder supply split not found"}
}

-- Anderson BioBaler WB-55 whole-crop baler: pickup, gate.
vehicles["basegame:data/vehicles/andersonGroup/bioBalerWB55/bioBalerWB55.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: all values (machine class)"}
}

-- Goweil G1015: minimum machine supply 20 l/min, maximum supply pressure 190 bar. Use 20 l/min for wrapper rotation
-- and retain 30 l/min for intermittent arm/tilt cylinder peaks; these are separate cycle assumptions, not an OEM 50
-- l/min requirement.
vehicles["basegame:data/vehicles/goeweil/g1015/g1015.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30, motorFlowLpm = 20, motorPressureBar = 150}
    },
    references = {"Goweil G1015 technical requirements: 20 l/min minimum oil supply, 190 bar maximum (https://www.goeweil.com/en/product-world/wrapping-machines/round-bale-wrapper/g1015/)", "Review estimate: motor allocation 20 l/min at 150 bar; cylinder peak 30 l/min retained"}
}

-- Goweil G4010 Q Profi: self-contained hydraulic power unit with 17.5 kW Kubota diesel and 44 l oil tank. Retain 30
-- l/min as an internal cylinder-flow estimate; do not add a tractor-fed wrapper motor. ADS cannot yet isolate attached
-- auxiliary power units.
vehicles["basegame:data/vehicles/goeweil/g4010Q/g4010Q.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Goweil G4010 Q Profi: 17.5 kW Kubota diesel power pack and 44 l hydraulic oil reservoir (https://www.goeweil.com/en/product-world/wrapping-machines/square-bale-wrapper/g4010-q-profi/)", "Claude estimate: internal strokeFlowLpm; tractor-circuit isolation is not represented by current catalog fields"}
}

-- Goweil G5020: base hydraulic supply minimum 25 l/min, maximum 190 bar; LS option calls for 65 l/min. Use base 25
-- l/min wrapper drive with estimated 150 bar; retain 30 l/min intermittent cylinder demand.
vehicles["basegame:data/vehicles/goeweil/g5020/g5020.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30, motorFlowLpm = 25, motorPressureBar = 150}
    },
    references = {"Goweil G5020 technical requirements: base supply 25 l/min, optional LS 65 l/min, maximum 190 bar (https://www.goeweil.com/cs/svet-produktu/ovijeci-stroj/ovijeci-stroj-na-kulate-baliky/g5020/)", "Review estimate: base motor allocation 25 l/min at 150 bar; cylinder peak 30 l/min retained"}
}

-- Kuhn SW 4014: manufacturer whole-machine requirement 40-60 l/min, 180 bar supply. Model allocation: wrapper motor 40
-- plus cylinders 20 l/min, reaching 60 combined; split and motor working pressure 150 bar are estimates.
vehicles["basegame:data/vehicles/kuhn/sw4014/sw4014.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20, motorFlowLpm = 40, motorPressureBar = 150}
    },
    references = {"Kuhn SW 4014 technical data: hydraulic flow 40-60 l/min, pressure requirement 180 bar (https://www.kuhn.de/futterernte/ballenwickler/quader-und-rundballenwickler/sw-4014)", "Review estimate: motor/cylinder allocation 40/20 l/min, motorPressureBar 150; not an OEM per-function specification"}
}

-- Anderson Hybrid X Xtractor inline wrapper: own petrol engine powers wrapping hydraulics. Retain 35 l/min estimated
-- internal arm/tilt demand; no tractor-fed wrapper motor. Current catalog fields do not isolate the auxiliary power
-- unit.
vehicles["basegame:data/vehicles/andersonGroup/hybridX/hybridX.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, strokeFlowLpm = 35, autoThrottle = "none"}
    },
    references = {
        "Anderson Hybrid X: 13 hp Honda or optional 20 hp engine and powered remote steering; FS25 depicts a steering cylinder: https://grpanderson.com/en/wrappers/inline/hybrid-x/",
        "Review assumption: conventional small gasoline engine for the 20 hp option; EFI and service air are not documented.",
        "Claude estimate: internal strokeFlowLpm; auxiliary-circuit isolation not represented"
    }
}

-- Arcusin FSX 63.72 bale stacker, not a film wrapper: independent PTO-powered hydraulic system for pickup and
-- stacking. Retain internal cylinder-flow estimate 40 l/min; current catalog cannot isolate its auxiliary pump.
vehicles["basegame:data/vehicles/arcusin/fsx6372/fsx6372.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Arcusin Autostack FSX: hydraulic system independent from tractor with its own high-capacity variable-flow pump (https://www.arcusin.com/en-usa/autostack-fsx/)", "Claude estimate: internal strokeFlowLpm; auxiliary-circuit isolation not represented"}
}

-- Arcusin Multipack D14 bale bundler/stacker with twine tying, not a plastic-film wrapper. Cylinder-flow estimate 40
-- l/min retained; hydraulic supply specification not found.
vehicles["basegame:data/vehicles/arcusin/multipackD14/multipackD14.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"FS25 multipackD14.xml: small-bale bundler/loader with PTO input, no film-wrapping table", "Claude estimate: strokeFlowLpm (bale bundler); manufacturer flow source not found"}
}

-- Anderson RBM2000 bale mover: minimum tractor supply 38 l/min at 172 bar; arm capacity 2500 kg remains an unverified
-- estimate, not total trailer payload.
vehicles["basegame:data/vehicles/andersonGroup/rbm2000/rbm2000.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 38, liftCapacityKg = 2500}
    },
    references = {"Anderson product brochure: RBM2000 minimum hydraulic flow 38 l/min (10 US gpm), minimum pressure 172 bar (2500 psi) (https://servicesft.ca/wp-content/uploads/2020/10/A_2020-2021_Anderson-Brochure-FR-web.pdf)", "Claude estimate: liftCapacityKg; whole-machine supply minimum used as cylinder-flow proxy"}
}

-- Anderson MergePro 915 windrow merger: pickup/conveyor motors use an onboard PTO-driven hydraulic circuit. Retain 40
-- l/min estimate for tractor folding/lift cylinders; do not double-count pickup drive as tractor motor demand.
vehicles["basegame:data/vehicles/andersonGroup/mergePro915/mergePro915.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Anderson MergePro 915 operator manual: tractor folding/lift controls, PTO drive, onboard hydraulic oil tank/pump (https://www.manualslib.com/manual/3512723/Anderson-Hay-Merger-Mergepro-915.html?page=35)", "Claude estimate: strokeFlowLpm (tractor cylinders only)"}
}
