-- ==========================================================
--             CATALOG: FRONT LOADERS (frontLoaders)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Tractor front loaders: liftCapacityKg uses each source's stated measurement point (pivot or 800 mm).
-- strokeFlowLpm models full-command oil demand or the manufacturer's reference supply, not a universal minimum.
-- Loader lift and speed are also limited by the tractor's pressure, flow, stability and attachment geometry.
local vehicles = ADS_VehicleCatalog.vehicles

-- CLAAS FL 140: 2210 kg at the pivot throughout the lift range; 2100 kg at 800 mm at full height. Cylinder flow 80
-- l/min remains an estimate.
vehicles["basegame:data/vehicles/claas/frontLoader140/frontLoader140.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2210, strokeFlowLpm = 80}
    },
    references = {"CLAAS FL technical data: FL 140 lift throughout range at pivot 2210 kg; full-height pallet load at 800 mm 2100 kg (https://www.claas.com/caas/claas/media/1172160/data/648cdbb159beaeea265b6c30f4c2fe22)", "Claude estimate: strokeFlowLpm (loader class)"}
}

-- John Deere 623R: full-height lift measured 800 mm ahead of the pivot with a reference bucket. Flow 114 l/min
-- represents the reference tractor supply for cycle times, not a minimum oil requirement.
vehicles["basegame:data/vehicles/johnDeere/frontloader600R/frontloader623R.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2388, strokeFlowLpm = 114}
    },
    references = {"John Deere 600R technical specifications: full-height lift with reference bucket at 800 mm (https://www.deere.asia/en/tractors/loaders-for-tractors/)", "Review estimate: 114 l/min full-command flow retained from reference-tractor tests; actual flow depends on tractor and valve settings"}
}

-- John Deere 663R: full-height lift measured 800 mm ahead of the pivot with a reference bucket. Flow 114 l/min
-- represents the reference tractor supply for cycle times, not a minimum oil requirement.
vehicles["basegame:data/vehicles/johnDeere/frontloader600R/frontloader663R.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2343, strokeFlowLpm = 114}
    },
    references = {"John Deere 600R technical specifications: full-height lift with reference bucket at 800 mm (https://www.deere.asia/en/tractors/loaders-for-tractors/)", "Review estimate: 114 l/min full-command flow retained from reference-tractor tests; actual flow depends on tractor and valve settings"}
}

-- John Deere 683R: full-height lift measured 800 mm ahead of the pivot with a reference bucket. Flow 114 l/min
-- represents the reference tractor supply for cycle times, not a minimum oil requirement.
vehicles["basegame:data/vehicles/johnDeere/frontloader600R/frontloader683R.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2495, strokeFlowLpm = 114}
    },
    references = {"John Deere 600R technical specifications: full-height lift with reference bucket at 800 mm (https://www.deere.asia/en/tractors/loaders-for-tractors/)", "Review estimate: 114 l/min full-command flow retained from reference-tractor tests; actual flow depends on tractor and valve settings"}
}

-- John Deere 700M: 3310 kg at the pivot at full height; breakout force is a different rating. Flow 114 l/min remains a
-- class estimate.
vehicles["basegame:data/vehicles/johnDeere/frontloader700M/frontloader700M.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 3310, strokeFlowLpm = 114}
    },
    references = {"John Deere 700M specifications: lift capacity at full height, pivot point, 3310 kg (https://www.deere.ca/en/loaders/front-end-loaders-for-tractors/700m-loader/)", "Claude estimate: strokeFlowLpm (analog JD 600R reference supply)"}
}

-- Case IH L630: 1100 kg retained as a conservative NSL rating; brochure gives 1194 kg NSL versus 1555 kg MSL at 800 mm
-- at full height. The game variant does not establish MSL; flow 60 l/min remains estimated.
vehicles["basegame:data/vehicles/caseIH/frontloaderL630/frontloaderL630.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 1100, strokeFlowLpm = 60}
    },
    references = {"Case IH Farmall utility C / L630 brochure: NSL 1194 kg, MSL 1555 kg at 800 mm at full height (https://online.flippingbook.com/view/1014254465/49/)", "Claude estimate: liftCapacityKg retained within 10% of NSL rating; strokeFlowLpm"}
}

-- Kubota M77 (Quicke Q7M parentFile): 2600 kg at full height, 800 mm from pivot; technical data use 100 l/min at 195
-- bar. Rollback force is not lift capacity.
vehicles["basegame:data/vehicles/kubota/m77/m77.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2600, strokeFlowLpm = 100}
    },
    references = {"Quicke Q7M technical data: full-height lift at 800 mm 2600 kg; specified flow 100 l/min at 195 bar (https://quicke.com/uk/q7m-q7m-base)", "FS25 m77.xml parentFile: $data/vehicles/quicke/q7M/q7M.xml; same hydraulic specification"}
}

-- Quicke Q4M: 2320 kg at full height, 800 mm from pivot; flow 60 l/min is the specified reference supply.
vehicles["basegame:data/vehicles/quicke/q4M/q4M.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2320, strokeFlowLpm = 60}
    },
    references = {"Quicke Q4M technical data: full-height lift at 800 mm 5114.72 lb = 2320 kg (https://quicke.com/us/q4m-q4m-base)", "Quicke Q4M reference hydraulic supply: 60 l/min at 195 bar"}
}

-- Quicke Q6M: lift 2450 kg at full height (800 mm from pivot), 90 l/min, 195 bar.
vehicles["basegame:data/vehicles/quicke/q6M/q6M.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2450, strokeFlowLpm = 90}
    },
    references = {"Quicke Q6M page"}
}

-- Quicke Q7M: 2600 kg at full height, 800 mm from pivot; technical data use 100 l/min at 195 bar. Rollback force is
-- not lift capacity.
vehicles["basegame:data/vehicles/quicke/q7M/q7M.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 2600, strokeFlowLpm = 100}
    },
    references = {"Quicke Q7M technical data: full-height lift at 800 mm 2600 kg; specified flow 100 l/min at 195 bar (https://quicke.com/uk/q7m-q7m-base)"}
}
