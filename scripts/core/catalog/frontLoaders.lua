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
        year = 2015,
        hydraulics = {liftCapacityKg = 2272 * margin.FULL_HEIGHT + 236, strokeFlowLpm = 114}
    },
    references = {
        "Year: 623R introduced with the R Series loaders in November 2015. https://lectura.press/en/article/new-generation-r-series-front-loaders-from-john-deere/22997",
        "John Deere 623R full height, reference bucket and reference tractor supply: https://www.deere.asia/en/frontloader/r-series/623r/"
    }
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

-- ==========================================================
--                     MODHUB MODEL YEARS
-- ==========================================================

vehicles["FS25_CaseIH_890Loader:890L.xml"] = {
    features = {year = 1997},
    references = {
        "ModHub 347557: https://www.farming-simulator.com/mod.php?mod_id=347557&title=fs2025",
        "Year: CNH lists the 890 loader for the 8900 Magnum from January 1997. https://www.mycnhstore.com/amea/en/caseih/amea/material-handling/loaders/ameaak51loa521fl/case-ih-front-end-loader/cn/D2D66496-EFBE-E111-9FCE-005056875BD6"
    }
}

vehicles["FS25_CaseIH_Farmall_C_Series:frontloaderL630.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 324070: https://www.farming-simulator.com/mod.php?mod_id=324070&title=fs2025",
        "Year: Same L630 as Vehicle Years data/base_data_vehicles_caseIH_frontloaderL630_frontloaderL630.xml."
    }
}

vehicles["FS25_FD_FENDT_700:xml/frontlader/q7M.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 376989: https://www.farming-simulator.com/mod.php?mod_id=376989&title=fs2025",
        "Year: Same Quicke Q7M as Vehicle Years data/base_data_vehicles_quicke_q7M_q7M.xml."
    }
}

vehicles["FS25_FD_johnDeereSeries7010:xml/xb190.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 357189: https://www.farming-simulator.com/mod.php?mod_id=357189&title=fs2025",
        "Year: John Deere edition of the Hauer XB 190 in Vehicle Years data/base_data_vehicles_hauer_xb190_xb190.xml."
    }
}

vehicles["FS25_FendtCargo3X65:cargo3x65.xml"] = {
    features = {year = 2010},
    references = {
        "ModHub 376215: https://www.farming-simulator.com/mod.php?mod_id=376215&title=fs2025",
        "Year: Cargo 3X/65 tested on a Fendt 209 Vario in December 2010. https://www.profi.de/test/aus-dem-heft/passende-lader-fuer-kleine-varios-11630503.html"
    }
}

vehicles["FS25_johnDeere5R:frontloader583/frontloader583.xml"] = {
    features = {year = 2007},
    references = {
        "ModHub 366459: https://www.farming-simulator.com/mod.php?mod_id=366459&title=fs2025",
        "Year: The 583 was part of the 2007 John Deere loader range. https://stackyard.com/news/2006/11/machinery/06_john_deere_loaders.html"
    }
}

vehicles["FS25_JohnDeere_6MSeries:frontloader623R.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 364079: https://www.farming-simulator.com/mod.php?mod_id=364079&title=fs2025",
        "Year: John Deere introduced the 623R in November 2015. https://lectura.press/en/article/new-generation-r-series-front-loaders-from-john-deere/22997"
    }
}

vehicles["FS25_KubotaSeriesM7JT:m77.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 367117: https://www.farming-simulator.com/mod.php?mod_id=367117&title=fs2025",
        "Year: M77 Plus uses the base M77 model family, dated by Vehicle Years in data/base_data_vehicles_kubota_m77_m77.xml."
    }
}

vehicles["FS25_NewHolland_T6110_665TL:newHolland_665tl.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub 354436: https://www.farming-simulator.com/mod.php?mod_id=354436&title=fs2025",
        "Year: CNH dates the original 665TL to September 2011. https://www.mycnhstore.com/ie/en/newhollandag/eu/manutention/chargeuses/eubk51loa034tl/cn/EU_B_K_51_LOA_034_TL"
    }
}

vehicles["FS25_StaraPadSeries:StaraPad1750.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 373089: https://www.farming-simulator.com/mod.php?mod_id=373089&title=fs2025",
        "Year: Representative year from the Stara PAD 1750 manual, revision A, January 2014. https://pt.scribd.com/document/877167473/Pad-1750-Stara-Catalogo"
    }
}

vehicles["FS25_StaraPadSeries:StaraPad2000.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 373089: https://www.farming-simulator.com/mod.php?mod_id=373089&title=fs2025",
        "Year: Representative year from the Stara PAD 2000 manual, revision A, January 2014. https://pt.scribd.com/document/477482837/Catalago-Pad-2000-Diamante"
    }
}

vehicles["FS25_StaraPadSeries:StaraPad450.xml"] = {
    features = {year = 2012},
    references = {
        "ModHub 373089: https://www.farming-simulator.com/mod.php?mod_id=373089&title=fs2025",
        "Year: Documented build year of a Stara PAD 450, municipal inventory item 06. https://armazviplprd.blob.core.windows.net/controle/geral/1/c431f72ef52d44dfa1d0ba8df5f4b95b.pdf#page=8"
    }
}

vehicles["FS25_Steyr_ProfiCVT:frontLoaderS4020T.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 374868: https://www.farming-simulator.com/mod.php?mod_id=374868&title=fs2025",
        "Year: STEYR introduced the S4020T with its new loader range in 2021. https://assets.cnhindustrial.com/steyr/assets/STEYR%20PRESS%20RELEASE/2021/New_Front-Loader/pdf/EN_210901_STEYR%20PRESS%20RELEASE_NEW%20Front%20Loader.pdf#page=2"
    }
}

vehicles["FS25_StollFrontloader_GtaXylon:stollFrontLoaderFZ30.xml"] = {
    features = {year = 2008},
    references = {
        "ModHub 326297: https://www.farming-simulator.com/mod.php?mod_id=326297&title=fs2025",
        "Year: STOLL introduced the mid-range FZ 30 in 2008. https://www.landtechnikmagazin.de/sonstige-landtechnik/stoll-stellt-den-frontlader-robust-fz-30-vor-958"
    }
}

vehicles["FS25_StollFrontloader_GtaXylon:stollFrontLoaderFZ60.xml"] = {
    features = {year = 2007},
    references = {
        "ModHub 326297: https://www.farming-simulator.com/mod.php?mod_id=326297&title=fs2025",
        "Year: STOLL introduced the FZ 60 at Agritechnica 2007. https://www.landtechnikmagazin.de/sonstige-landtechnik/stoll-stellt-den-frontlader-robust-fz-30-vor-958"
    }
}

vehicles["FS25_VenceTudo_PVT3000:xml/PVT3000.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 352444: https://www.farming-simulator.com/mod.php?mod_id=352444&title=fs2025",
        "Year: The June 2016 Vence Tudo parts catalog lists the PVT 3000 on page 7. https://vencetudo.ind.br/storage/produtos/arquivo-1255-202204110318336253c83936ca3.pdf#page=7"
    }
}

vehicles["FS25_Zetor_Crystal_16045:xml/xb150.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 355076: https://www.farming-simulator.com/mod.php?mod_id=355076&title=fs2025",
        "Year: Same Hauer XB 150 as Vehicle Years data/base_data_vehicles_hauer_xb150_xb150.xml."
    }
}

vehicles["FS25_Cyklop214:CyklopT214.xml"] = {
    features = {year = 1975},
    references = {
        "ModHub 373453: https://www.farming-simulator.com/mod.php?mod_id=373453&title=fs2025",
        "Year: Documented T-214 build year from a 1990 inventory, item 7. https://bibliotekacyfrowa.eu/Content/4321/Image00007.pdf#page=8"
    }
}

vehicles["FS25_Lizard_T466:t466.xml"] = {
    features = {year = 2012},
    references = {
        "ModHub 357504: https://www.farming-simulator.com/mod.php?mod_id=357504&title=fs2025",
        "Year: The mod uses mf466.i3d. The corresponding Metal-Fach T466 manual is dated 2012. https://manualzz.com/doc/73518724/metal-fach-t466-original-instructions-manual"
    }
}
