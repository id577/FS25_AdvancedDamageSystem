-- ==========================================================
--       CATALOG: SPRAYERS, SPREADERS AND SLURRY (applicators)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- motorFlowLpm/motorPressureBar represent tractor-fed motors while switched on; strokeFlowLpm represents
-- intermittent folding, lifting and steering cylinders. Mechanical PTO and own-pump drives are not tractor motors.
-- Published supply requirements, configuration choices and estimated per-function allocations are distinguished
-- in each entry. Spray-liquid delivery rates and oil volumes are not hydraulic flow rates.
local vehicles = ADS_VehicleCatalog.vehicles

-- Amazone ZG-TS 10001: native XML has a PTO input, supporting Hybrid supply with its own auxiliary pump. Hybrid
-- requires max 60 l/min without, 85 with steering; Hydro-only figures 105/130 do not fit this assumption. Keep a 60/25
-- l/min drive/axle model budget, not an OEM per-function split. Required supply pressure is 150 bar;
-- the 210 bar maximum is not the motor working pressure.
vehicles["basegame:data/vehicles/amazone/zgts10001/zgts10001.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, motorPressureBar = 150, strokeFlowLpm = 25}
    },
    references = {"Amazone ZG-TS: Hybrid max tractor oil requirement 60/85 l/min without/with steering; Hydro 105/130 l/min (https://downloadcenter.amazone.de/file/view/255282)", "Amazone ZG-TS operating manual BAG0147.14, section 4.12: required tractor supply at 150 bar; maximum operating pressure 210 bar (https://downloadcenter.amazone.de/file/view/463070)", "FS25 zgts10001.xml: input PTO present; Hybrid configuration inferred", "Review estimate: 60/25 l/min allocation to motor/axle"}
}

-- Amazone ZA-TS 3200 Hydro: required tractor supply 70 l/min at 160 bar. Native XML has hydraulic connections
-- and no input PTO, consistent with Hydro; the 210 bar maximum is not the required working pressure.
vehicles["basegame:data/vehicles/amazone/zats3200/zats3200.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 70, motorPressureBar = 160}
    },
    references = {"Amazone ZA-TS operating manual BAG0088.26, section 4.12: required supply at least 70 l/min at 160 bar; maximum operating pressure 210 bar (https://downloadcenter.amazone.de/file/view/484638)"}
}

-- Bredal K105 single-axle base spreader: PTO-driven discs and landwheel-driven metering belt, not hydraulic disc
-- motors. Native XML has PTO input. Hydraulic disc drive (130 l/min) and RT belt drive are options, not assumed here;
-- 20 l/min estimates cover/jack cylinders.
vehicles["basegame:data/vehicles/bredal/k105/k105.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Bredal K-series brochure: base single-axle landwheel metering, PTO/V-belt disc drive; hydraulic discs optional at 130 l/min (https://bredal.com.pl/wp-content/uploads/2025/02/K_Series_EN.pdf)", "FS25 k105.xml: single axle and input PTO; standard drive configuration assumed", "Review estimate: strokeFlowLpm for cover and support cylinders"}
}

-- Bredal SG2000: manufacturer specifies approximately 30 l/min tractor oil supply. Motor working pressure is
-- estimated at 150 bar, matching the ZG-TS spreader drive proxy without holding a 190 bar system at relief.
vehicles["basegame:data/vehicles/bredal/sg/sg.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 30, motorPressureBar = 150}
    },
    references = {"Bredal SG-series brochure: SG and SGS require approx. 30 l/min (https://ysm.dk/wp-content/uploads/Bredal_SG_Serie_brochure.pdf)", "Review estimate: motorPressureBar 150, spreader-drive proxy as for Amazone ZG-TS; not an OEM pressure specification"}
}

-- Amazone UX 5201 Super: Profi hydraulics 25 l/min plus AutoTrail steering 10 l/min. Base spray-liquid pump is
-- PTO-driven; optional hydraulic pump, flushing and ContourControl demands are not assumed.
vehicles["basegame:data/vehicles/amazone/ux5201Super/ux5201Super.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Amazone UX01 quick-start guide: Profi 25 l/min; AutoTrail +10; ContourControl +10; hydraulic spray pump +50 (https://www.hankkija.fi/Liitetiedostot/Docs/pikaopas-ux01cp.pdf)", "Review selection: 35 l/min for Profi plus AutoTrail, mechanical spray pump as in native PTO configuration"}
}

-- HARDI AEON 5200 Delta Force: retain estimated 65 l/min boom/axle cylinder demand. Native PTO configuration
-- supports a mechanical spray-liquid pump; optional hydraulic pump drive requires another 36 l/min and is
-- not assumed. Exact base boom/axle flow source was not found.
vehicles["basegame:data/vehicles/hardi/aeon5200/aeon5200.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 65}
    },
    references = {"HARDI AEON product guide 08/2023, p.25: Delta Force hydraulic spray-pump drive is optional, requiring 36 l/min (https://www.homburg-holland.com/wp-content/uploads/2024/02/898855_EN_AEON_Product-guide_08-2023_OK.pdf)", "FS25 aeon5200.xml: input PTO present", "Claude estimate: strokeFlowLpm 65 retained for boom/axle circuits; exact manufacturer base flow source not found"}
}

-- Hardi Mega 1200 L mounted sprayer: boom fold and lift, ~25 l/min.
vehicles["basegame:data/vehicles/hardi/mega1200L/mega1200L.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: all values (mounted sprayer class)"}
}

-- HARDI Mercury 4000 L: fan and spray-liquid pump are PTO-driven through the fan gearbox. No tractor-fed fan motor; 20
-- l/min remains an estimate for adjustment cylinders.
vehicles["basegame:data/vehicles/hardi/mercury4000L/mercury4000L.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"HARDI Mercury operator manual: PTO drive and fan gearbox with neutral/slow/fast settings (https://manualzz.com/doc/63845891/hardi-mercury-operator-s-manual)", "FS25 mercury4000L.xml: input PTO present", "Claude estimate: strokeFlowLpm"}
}

-- Samson US 235 Dynamic: hydraulic demand represents the floor-chain feed only; beaters and spreading discs have a
-- mechanical PTO driveline. Flow 60 l/min, pressure 150 bar and cylinders 25 l/min remain estimates. Use the same
-- floor-drive pressure proxy as Brantner TA 12050 and Farmtech Variofex, below the tractor's relief setting.
vehicles["basegame:data/vehicles/samsonAgro/us235/us235.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, motorPressureBar = 150, strokeFlowLpm = 25}
    },
    references = {"Samson US brochure: mechanical beater/spreader transmission and floor-chain system (https://www.samson-agro.com/wp-content/uploads/2024/07/samson-us_fr.pdf)", "Review estimate: motorFlowLpm 60 and motorPressureBar 150 for floor feed only, not PTO beaters; pressure proxy as for Brantner TA 12050 and Farmtech Variofex, not an OEM specification; strokeFlowLpm 25"}
}

-- Samson PG II 28 Genesis slurry tanker: axle, tailgate and boom circuits, ~40 l/min.
vehicles["basegame:data/vehicles/samsonAgro/pgII28Genesis/pgII28Genesis.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: all values"}
}

-- Samson SD 700 slurry tool: ~35 l/min for fold and lift.
vehicles["basegame:data/vehicles/samsonAgro/sd700/sd700.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: all values"}
}

-- Samson SBH4 36 trailing-hose boom: ~45 l/min for fold and lift.
vehicles["basegame:data/vehicles/samsonAgro/sbh4_36/sbh4_36.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45}
    },
    references = {"Claude estimate: all values"}
}

-- Kotte PQ 32.000 slurry tanker: ~40 l/min.
vehicles["basegame:data/vehicles/kotte/pq32000/pq32000.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: all values"}
}

-- Kotte FRC 65 slurry transport: ~30 l/min.
vehicles["basegame:data/vehicles/kotte/frc65/frc65.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: all values"}
}

-- Kotte TSA 30000 slurry transport: ~40 l/min.
vehicles["basegame:data/vehicles/kotte/tsa/tsa.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: all values"}
}

-- Zunhammer ULT 18 slurry transport: ~35 l/min.
vehicles["basegame:data/vehicles/zunhammer/ult18/ult18.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: all values"}
}

-- Zunhammer ULT 24 slurry transport: ~40 l/min.
vehicles["basegame:data/vehicles/zunhammer/ult24/ult24.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: all values"}
}
