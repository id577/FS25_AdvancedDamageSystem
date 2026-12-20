-- ==========================================================
--             CATALOG: FRONT LOADERS (frontLoaders)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- liftCapacityKg is the modeled total at relief (attachment + contents).
-- Use full-height data with a small allowance for stronger mid-stroke lift.
-- Add a fixed tool only for payload ratings. The actual held mass still comes
-- from FS25, so fitting a heavier tool reduces the remaining capacity.
-- strokeFlowLpm is full-command demand or reference supply, not a minimum.
local vehicles = ADS_VehicleCatalog.vehicles
local margin = ADS_Config.HYDRAULICS.SIMULATION.LOADER_LIFT_MARGIN

-- CLAAS FL 140: full-height pallet payload plus the FS25 Albutt pallet fork (250 kg).
vehicles["basegame:data/vehicles/claas/frontLoader140/frontLoader140.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2100 * margin.FULL_HEIGHT + 250, strokeFlowLpm = 80}
    },
    references = {"CLAAS FL technical data: FL 140 lift throughout range at pivot 2210 kg; full-height pallet load at 800 mm 2100 kg (https://www.claas.com/caas/claas/media/1172160/data/648cdbb159beaeea265b6c30f4c2fe22)", "Claude estimate: strokeFlowLpm (loader class)"}
}

-- Hauer XB Bionic: F4 pallet loads at full height, plus the 250 kg Albutt
-- fork. The FS25 arm masses (810/855 kg) match this generation. Keep the
-- existing mass-based cylinder demand in the absence of a rated flow.
vehicles["basegame:data/vehicles/hauer/xb150/xb150.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2430 * margin.FULL_HEIGHT + 250}
    },
    references = {"Hauer XB 150, F4 at 210 bar: https://hfl.co.at/site/assets/files/2624/hauer_prospekt_xb_bionic_04-17.pdf#page=15"}
}

vehicles["basegame:data/vehicles/hauer/xb190/xb190.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2370 * margin.FULL_HEIGHT + 250}
    },
    references = {"Hauer XB 190, F4 at 210 bar: https://hfl.co.at/site/assets/files/2624/hauer_prospekt_xb_bionic_04-17.pdf#page=15"}
}

-- John Deere 623R MSL: 800 mm load plus the specified bucket. The pivot rating is 2388 kg.
vehicles["basegame:data/vehicles/johnDeere/frontloader600R/frontloader623R.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2272 * margin.FULL_HEIGHT + 236, strokeFlowLpm = 114}
    },
    references = {"John Deere 623R full height, reference bucket and reference tractor supply: https://www.deere.asia/en/frontloader/r-series/623r/"}
}

-- John Deere 663R MSL: 800 mm load plus the specified bucket. The pivot rating is 2343 kg.
vehicles["basegame:data/vehicles/johnDeere/frontloader600R/frontloader663R.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2390 * margin.FULL_HEIGHT + 355, strokeFlowLpm = 114}
    },
    references = {"John Deere 663R full height, reference bucket and reference tractor supply: https://www.deere.asia/en/frontloader/r-series/663r/"}
}

-- John Deere 683R MSL: 800 mm load plus the specified bucket. The pivot rating is 2495 kg.
vehicles["basegame:data/vehicles/johnDeere/frontloader600R/frontloader683R.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2506 * margin.FULL_HEIGHT + 355, strokeFlowLpm = 114}
    },
    references = {"John Deere 683R full height, reference bucket and reference tractor supply: https://www.deere.asia/en/frontloader/r-series/683r/"}
}

-- John Deere 700M: 3310 kg at the pivot at full height; breakout force is a different rating. Flow 114 l/min remains a
-- class estimate.
vehicles["basegame:data/vehicles/johnDeere/frontloader700M/frontloader700M.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 3310, strokeFlowLpm = 114}
    },
    references = {"John Deere 700M specifications: lift capacity at full height, pivot point, 3310 kg (https://www.deere.ca/en/loaders/front-end-loaders-for-tractors/700m-loader/)", "Claude estimate: strokeFlowLpm (analog JD 600R reference supply)"}
}

-- Case IH L630: use NSL at 800 mm (MSL is unconfirmed in FS25) and
-- estimate a 200 kg bucket from the 72/84 inch options.
vehicles["basegame:data/vehicles/caseIH/frontloaderL630/frontloaderL630.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 1194 * margin.FULL_HEIGHT + 200, strokeFlowLpm = 60}
    },
    references = {"Case IH Farmall utility C / L630 brochure: NSL 1194 kg, MSL 1555 kg at 800 mm at full height (https://online.flippingbook.com/view/1014254465/49/)", "Estimated reference tool from 185/205 kg buckets: https://tractorgearbox.com/case_l630_front_end_loader.html", "Estimated strokeFlowLpm"}
}

-- Kubota M77 and Quicke: the 800 mm figures do not specify a separate
-- reference tool mass. Use the full-height allowance alone.
-- Kubota gives 2490 kg at full height and 2810 kg at 1.5 m.
vehicles["basegame:data/vehicles/kubota/m77/m77.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2490 * margin.FULL_HEIGHT, strokeFlowLpm = 100}
    },
    references = {"Kubota M77 lift at 800 mm: https://www.kubota.ca/products/M77", "Flow estimate from the FS25 parent Quicke Q7M: https://quicke.com/uk/q7m-q7m-base"}
}

-- Quicke Q4M: 2320 kg at full height, 800 mm from pivot; flow 60 l/min is the specified reference supply.
vehicles["basegame:data/vehicles/quicke/q4M/q4M.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2320 * margin.FULL_HEIGHT, strokeFlowLpm = 60}
    },
    references = {"Quicke Q4M technical data: full-height lift at 800 mm 5114.72 lb = 2320 kg (https://quicke.com/us/q4m-q4m-base)", "Quicke Q4M reference hydraulic supply: 60 l/min at 195 bar"}
}

-- Quicke Q6M: lift 2450 kg at full height (800 mm from pivot), 90 l/min, 195 bar.
vehicles["basegame:data/vehicles/quicke/q6M/q6M.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2450 * margin.FULL_HEIGHT, strokeFlowLpm = 90}
    },
    references = {"Quicke Q6M: full height 2450 kg, 1.5 m 2750 kg at 800 mm: https://quicke.com/pl/q6m-q6m-base"}
}

-- Quicke Q7M: 2600 kg at full height, 800 mm from pivot; technical data use 100 l/min at 195 bar. Rollback force is
-- not lift capacity.
vehicles["basegame:data/vehicles/quicke/q7M/q7M.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2600 * margin.FULL_HEIGHT, strokeFlowLpm = 100}
    },
    references = {"Quicke Q7M technical data: full-height lift at 800 mm 2600 kg; specified flow 100 l/min at 195 bar (https://quicke.com/uk/q7m-q7m-base)"}
}
