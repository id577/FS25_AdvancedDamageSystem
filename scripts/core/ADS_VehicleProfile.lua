ADS_VehicleProfile = ADS_VehicleProfile or {}

local M = ADS_VehicleProfile

-- Resolves construction once at load: catalog variant -> catalog vehicle ->
-- existing ADS XML/game evidence/heuristics -> existing defaults. Runtime
-- consumers reuse the profile; hardware references are always derived locally.
-- The bundled catalog is identical on every peer, not persistent vehicle state.
-- Nominal bus voltage is a model feature independent of battery size and capacity.
-- Diesel starter size uses the machine class before any replacement part overrides.
-- Dashboard XML supplies cab terminal evidence on both clients and servers.
-- Model HUD choices are resolved separately from the machine's actual year.
-- Workshop changes to the service outlet leave the model's compressor intact.
-- Reversible-fan outlets use XML/model hints, then a bounded cooling-node scan,
-- then size/type estimates. Only local placement is cached, never GPU geometry.
-- Rear linkage grease requires rear lift arms. Shaft grease requires a physical implement PTO outlet.
-- Grease point capacities use configured components and wheels, independent of payload.
-- On modded combines, factory couplings and the main crop outlet can rule out
-- a stale grain or forage category even when the map's crop is unknown.
-- A cotton module press must receive the main crop in its chamber or buffer.
-- A confirmed main crop conveyor does not require a known processor.
-- Automatic dust references exclude hitch/tool branches and hidden designs;
-- visible grille geometry takes precedence over rotating fan pivots.
-- Exhaust fuel classification uses catalog declarations before native engine
-- consumers. Native DIESEL is provisional and can also represent petrol.
-- RED_DIESEL is reported by the Red Diesel mod for converted farm machinery.
-- Diesel injection architecture uses model declarations and a dated engine-control
-- estimate when the native fuel consumer supplies only the fuel type.
-- Only explicit declarations identify a powered-open mechanical stop valve.
-- Startup soot filtration requires a DPF declaration. FS25 exposes neither
-- a stock DPF flag nor a reliable equivalent in the exhaust effect.
-- Front hopper packers follow the purchased wheel configuration on every peer.
-- Implements without the ADS specialization resolve the same catalog (with
-- variants) into a transient cache on the object; ADS_Hydraulic reads them.
-- Player setup (ADS_VehicleSetup) is the topmost layer: per-model values an
-- admin entered in game, source PLAYER_SOURCE. It is a declaration like the
-- catalog ("catalog:" prefix), so hardware constraints apply to it as well.

M.PLAYER_SOURCE = "catalog:player"

M.MOWER_XML_KEY = "vehicle.advancedDamageSystem.mower"
M.HEADER_XML_KEY = "vehicle.advancedDamageSystem.header"
M.FLUID_CAPACITY_XML_KEY = "vehicle.advancedDamageSystem.fluidCapacities"
M.TURBOCHARGER_XML_KEY = "vehicle.advancedDamageSystem.turbocharger#value"
M.DPF_XML_KEY = "vehicle.advancedDamageSystem.dieselParticulateFilter#value"
M.DIESEL_INJECTION_TYPE_XML_KEY = "vehicle.advancedDamageSystem.dieselInjectionType#value"
M.FUEL_SHUTOFF_XML_KEY = "vehicle.advancedDamageSystem.fuelShutoffSolenoid#value"
M.CONSUMABLE_GRADE_XML_KEY = "vehicle.advancedDamageSystem.consumableGrades"
M.HARVEST_XML_KEY = "vehicle.advancedDamageSystem.harvest"
M.COTTON_SPINDLE_XML_KEY = "vehicle.advancedDamageSystem.harvest#spindlePicker"
M.HARVEST_CONVEYOR_XML_KEY = "vehicle.advancedDamageSystem.harvest#unloadingConveyor"
M.HARVEST_INSPECTION_XML_KEY = "vehicle.advancedDamageSystem.harvestInspectionAccess"
M.RADIATOR_FAN_DUST_XML_KEY = "vehicle.advancedDamageSystem.radiatorFan.dustEmitter"

local HARVEST_INSPECTION_COMPONENTS = {
    "unloadingAuger", "forageChoppingUnit", "forageDischargeUnit", "rootCropCleaningUnit", "unloadingConveyor",
    "sugarcaneChoppingUnit", "vineShakingUnit", "cottonPickingUnit"
}

-- Consumables sold as fixed-size parts; see ADS_Config.VEHICLE_PROFILE.CONSUMABLE_GRADES.
-- Harvest profiles describe this machine's drive, processing, discharge and
-- routine inspection access, never attached tools or current hopper contents.
-- Derived at post-load on every peer.
-- Selected crop-hopper tip animations and confirmed stoppage monitors are derived
-- here as well; no extra persistent or networked fields describe this hardware.
M.GRADED_CONSUMABLES = {"airFilter", "battery"}

-- Calibrated against manufacturer service/refill data across compact and row-crop
-- tractors, articulated/track tractors, combines, trucks, telehandlers and wheel
-- loaders. The formulas intentionally estimate service-fill quantities, not the
-- geometrical volume of every hose and cooler in a hydraulic circuit.
M.FLUID_CAPACITY_LIMITS = {
    light = {
        motorOil = {3.5, 15}, transmissionHydraulicOil = {4, 25}, coolant = {6, 25}
    },
    truck = {
        motorOil = {18, 60}, transmissionHydraulicOil = {12, 65}, coolant = {25, 90}
    },
    tractor = {
        motorOil = {5, 40}, transmissionHydraulicOil = {20, 150}, coolant = {7, 60}
    },
    heavyTractor = {
        motorOil = {25, 90}, transmissionHydraulicOil = {150, 450}, coolant = {35, 150}
    },
    harvester = {
        motorOil = {12, 65}, transmissionHydraulicOil = {50, 200}, coolant = {25, 110}
    },
    compactLoader = {
        motorOil = {6, 20}, transmissionHydraulicOil = {20, 85}, coolant = {10, 40}
    },
    skidSteer = {
        motorOil = {6, 18}, transmissionHydraulicOil = {18, 55}, coolant = {9, 35}
    },
    telehandler = {
        motorOil = {7, 25}, transmissionHydraulicOil = {50, 160}, coolant = {12, 55}
    },
    loader = {
        motorOil = {8, 140}, transmissionHydraulicOil = {35, 900}, coolant = {12, 260}
    },
    agricultural = {
        motorOil = {7, 60}, transmissionHydraulicOil = {30, 220}, coolant = {15, 110}
    }
}

-- Separate work hydraulics (ADS_Hydraulic.hasSeparateCircuit): share of the
-- combined transmission/hydraulic estimate that is the hydraulic tank. Trucks
-- estimate their tipping hydraulics on their own (TRUCK_HYDRAULIC_OIL), since
-- their transmission estimate never contained it. Catalog and vehicle XML
-- values (hydraulicOilLiters) win.
M.HYDRAULIC_OIL_SHARES = {
    loader = 0.65,
    compactLoader = 0.60,
    skidSteer = 0.60,
    telehandler = 0.60,
    harvester = 0.55,
    agricultural = 0.55,
    tractor = 0.45,
    heavyTractor = 0.45,
    light = 0.45
}
M.TRUCK_HYDRAULIC_OIL = {BASE = 30, PER_TON = 2.0, MIN = 40, MAX = 150}
M.HYDRAULIC_OIL_LIMITS = {10, 900}

M.TRANSMISSION_CAPACITY_FACTORS = {
    manual = 0.92,
    manual_powershift = 1.00,
    automatic = 1.05,
    powershift = 1.02,
    variable = 1.10,
    unknown = 1.00
}

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getProfile(vehicle)
    local spec = vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement) or nil
    if spec == nil then
        return nil
    end

    spec.vehicleProfile = spec.vehicleProfile or {}
    return spec.vehicleProfile
end

-- ==========================================================
--                   CATALOG RESOLUTION
-- ==========================================================

local function enum(...)
    local values = {}
    for index = 1, select("#", ...) do
        values[select(index, ...)] = true
    end
    return values
end

local ENGINE_FUEL_TYPES = {DIESEL = "diesel", RED_DIESEL = "diesel", PETROL = "petrol", GASOLINE = "petrol",
    METHANE = "methane", ELECTRICCHARGE = "electric"}

local FEATURE_RULES = {
    dashboard = {values = enum(unpack(ADS_Config.MODEL_DASHBOARDS))},
    speedMeter = {values = enum(unpack(ADS_Config.MODEL_SPEED_METERS))},
    lightSymbols = {values = enum(unpack(ADS_Config.MODEL_LIGHT_SYMBOLS))},
    year = {kind = "number", minimum = 1900, maximum = 2200, integer = true},
    reliability = {kind = "number", minimum = 0, exclusiveMinimum = true},
    maintainability = {kind = "number", minimum = 0, exclusiveMinimum = true},
    ["engine.turbocharger"] = {kind = "boolean"},
    ["engine.electronicControl"] = {kind = "boolean"},
    ["engine.dieselParticulateFilter"] = {kind = "boolean"},
    ["engine.fuelType"] = {values = enum("diesel", "petrol", "methane", "electric", "unknown")},
    ["engine.hasFuelShutoffSolenoid"] = {kind = "boolean"},
    ["engine.injectionType"] = {values = enum("mechanical", "electronic", "commonRail")},
    ["engine.cylinders"] = {kind = "number", minimum = 1, maximum = 16, integer = true},
    ["electrical.nominalVoltage"] = {values = enum(12, 24)},
    ["servicePoints.motorOilHose"] = {kind = "boolean"},
    ["servicePoints.coolantHose"] = {kind = "boolean"},
    ["servicePoints.hydraulicOilHose"] = {kind = "boolean"},
    ["servicePoints.transmissionHydraulicOilHose"] = {kind = "boolean"},
    ["servicePoints.gearOilHose"] = {kind = "boolean"},
    ["servicePoints.motorOilDrain"] = {kind = "vector3"},
    ["servicePoints.coolantDrain"] = {kind = "vector3"},
    ["servicePoints.transmissionHydraulicOilDrain"] = {kind = "vector3"},
    ["servicePoints.hydraulicOilDrain"] = {kind = "vector3"},
    ["servicePoints.inspectionMarker"] = {kind = "vector3"},
    ["servicePoints.motorOilMarker"] = {kind = "vector3"},
    ["servicePoints.coolantMarker"] = {kind = "vector3"},
    ["servicePoints.transmissionHydraulicOilMarker"] = {kind = "vector3"},
    ["servicePoints.hydraulicOilMarker"] = {kind = "vector3"},
    ["servicePoints.motorOilFill"] = {kind = "vector3"},
    ["servicePoints.coolantFill"] = {kind = "vector3"},
    ["servicePoints.transmissionHydraulicOilFill"] = {kind = "vector3"},
    ["servicePoints.hydraulicOilFill"] = {kind = "vector3"},
    ["servicePoints.airFilterMarker"] = {kind = "vector3"},
    ["servicePoints.batteryMarker"] = {kind = "vector3"},
    ["servicePoints.radiatorMarker"] = {kind = "vector3"},
    ["servicePoints.airIntakeMarker"] = {kind = "vector3"},
    ["servicePoints.chassisLubricationMarker"] = {kind = "vector3"},
    ["servicePoints.hitchLubricationMarker"] = {kind = "vector3"},
    ["servicePoints.ptoLubricationMarker"] = {kind = "vector3"},
    ["servicePoints.loaderLubricationMarker"] = {kind = "vector3"},
    ["servicePoints.workUnitLubricationMarker"] = {kind = "vector3"},
    ["servicePoints.harvestDriveLubricationMarker"] = {kind = "vector3"},
    ["servicePoints.harvestProcessingLubricationMarker"] = {kind = "vector3"},
    ["servicePoints.harvestUnloadingLubricationMarker"] = {kind = "vector3"},
    ["servicePoints.implementJointLubricationNode"] = {kind = "string"},
    ["servicePoints.implementBearingLubricationNode"] = {kind = "string"},
    ["servicePoints.seedOpenersMarker"] = {kind = "vector3"},
    ["servicePoints.seedMeterMarker"] = {kind = "vector3"},
    ["servicePoints.seedFanMarker"] = {kind = "vector3"},
    ["servicePoints.seedDistributionMarker"] = {kind = "vector3"},
    ["servicePoints.seedMeterDriveMarker"] = {kind = "vector3"},
    ["servicePoints.implementBearingLubricationMarker"] = {kind = "vector3"},
    ["seeding.usesTines"] = {kind = "boolean"},
    ["seeding.isCombined"] = {kind = "boolean"},
    ["seeding.isFrontHopper"] = {kind = "boolean"},
    ["seeding.method"] = {values = enum("row", "precision")},
    ["seeding.delivery"] = {values = enum("gravity", "pneumatic")},
    ["seeding.meterDrive"] = {values = enum("none", "mechanical", "electric", "hydraulic")},
    ["seeding.fanDrive"] = {values = enum("none", "mechanical", "hydraulic")},
    ["seeding.opener"] = {values = enum("disc", "tine")},
    ["seeding.preparation"] = {values = enum("none", "discHarrow", "cultivator", "powerHarrow", "roller")},
    ["mower.kind"] = {values = enum("disc", "sickle")},
    ["mower.gearOilLiters"] = {kind = "number", minimum = 0, maximum = 300},
    ["mower.hasConditioner"] = {kind = "boolean"},
    ["mower.hydraulicOilLiters"] = {kind = "number", minimum = 0, maximum = 500},
    ["mower.hasHydraulicFilter"] = {kind = "boolean"},
    ["mower.hasMerger"] = {kind = "boolean"},
    ["mower.hasChains"] = {kind = "boolean"},
    ["mower.hasJoints"] = {kind = "boolean"},
    ["header.kind"] = {values = enum("none", "auger", "draper", "corn", "sunflower", "sorghum", "rotary", "pickup", "disc", "poplar")},
    ["header.rows"] = {kind = "number", minimum = 0, maximum = 64, integer = true},
    ["header.gearOilLiters"] = {kind = "number", minimum = 0, maximum = 300},
    ["header.hydraulicOilLiters"] = {kind = "number", minimum = 0, maximum = 500},
    ["header.hydraulicOilType"] = {values = enum("utto", "hvlp")},
    ["tillage.profile"] = {values = enum("plow", "subsoiler", "cultivator", "discHarrow", "roller")},
    ["tillage.hasRotatingSoilBearings"] = {kind = "boolean"},
    ["tillage.hasJointLubrication"] = {kind = "boolean"},
    ["tillage.hasTransportChassis"] = {kind = "boolean"},
    ["tillage.workingTool"] = {values = enum("tines", "rollerRings")},
    ["transmission.type"] = {values = enum("manual", "manual_powershift", "powershift", "automatic", "variable", "unknown")},
    ["cooling.thermostatType"] = {values = enum("mechanical", "electronic")},
    ["cooling.fanDrive"] = {values = enum("direct", "thermostatic", "electronic")},
    ["harvest.id"] = {values = enum("grain", "rice", "forage", "rootCrop", "vegetable", "sugarcane", "vine", "cotton", "generic")},
    ["harvest.unloading"] = {values = enum("auger", "blower", "conveyor", "tipper", "module", "none", "unknown")}
}
for _, key in ipairs({"motorOilLiters", "transmissionHydraulicOilLiters", "hydraulicOilLiters", "coolantLiters"}) do
    FEATURE_RULES["fluidCapacities." .. key] = {kind = "number", minimum = 0, maximum = 2000, exclusiveMinimum = true}
end
for _, key in ipairs({"hasHydraulicDrive", "hasOwnHydraulicDrive", "hasHydraulicFilter", "hasChains",
    "chainDrive", "hasJoints", "flex", "beltMonitor", "hydraulicCylindersUseOwnCircuit",
    "hydraulicLinesUseOwnCircuit", "highCut"}) do
    FEATURE_RULES["header." .. key] = {kind = "boolean"}
end
for _, key in ipairs(M.GRADED_CONSUMABLES) do
    FEATURE_RULES["consumableGrades." .. key] = {values = enum("S", "M", "L")}
end
for _, key in ipairs({"hasThreePointHitch", "hasWorkEquipment", "hasFrontDrivenAxle", "hasAirCompressor", "hasCabTerminal"}) do
    FEATURE_RULES["equipment." .. key] = {kind = "boolean"}
end
for _, key in ipairs({"requiresBlowOut", "hydraulicsEnabled", "workProcessEnabled", "ptoSharpAngleWearEnabled",
    "workUnitLubricationEnabled", "frontAxleSteeringLubricationEnabled", "loaderEquipmentLubricationEnabled", "hitchLubricationEnabled", "ptoLubricationEnabled"}) do
    FEATURE_RULES["capabilities." .. key] = {kind = "boolean"}
end
for _, key in ipairs({"hasHarvestDrive", "isSpindlePicker", "hasCottonFeedMonitor", "hasStoppageMonitor"}) do
    FEATURE_RULES["harvest." .. key] = {kind = "boolean"}
end
for _, componentId in ipairs(HARVEST_INSPECTION_COMPONENTS) do
    FEATURE_RULES["harvest.inspectionAccess." .. componentId] = {kind = "boolean"}
end
-- Hydraulic simulation data (ADS_Hydraulic). Machine fields describe the pump
-- and its lifting gear; implement fields describe that implement's consumers.
FEATURE_RULES["hydraulics.pumpType"] = {values = enum("gear", "loadSensing")}
FEATURE_RULES["hydraulics.autoThrottle"] = {values = enum("none", "proportional", "stepped")}
FEATURE_RULES["hydraulics.separateSteeringPump"] = {kind = "boolean"}
FEATURE_RULES["hydraulics.powerSteering"] = {kind = "boolean"}
FEATURE_RULES["hydraulics.sharedTransmissionCircuit"] = {kind = "boolean"}
FEATURE_RULES["hydraulics.hasHydraulicLines"] = {kind = "boolean"}
FEATURE_RULES["hydraulics.hasHydraulicCylinders"] = {kind = "boolean"}
for _, key in ipairs({"pumpFlowLpm", "reliefPressureBar", "ratedRpm", "rearLiftCapacityKg", "frontLiftCapacityKg",
    "boomLiftCapacityKg", "liftCapacityKg", "strokeFlowLpm", "motorFlowLpm", "motorPressureBar", "steeringFlowLpm"}) do
    FEATURE_RULES["hydraulics." .. key] = {kind = "number", minimum = 0, maximum = 100000, exclusiveMinimum = true}
end
-- Share of the mass on the hitch, unfolded (or not foldable) and folded.
for _, key in ipairs({"hitchLoadShare", "hitchLoadShareFolded"}) do
    FEATURE_RULES["hydraulics." .. key] = {kind = "number", minimum = 0, maximum = 1, exclusiveMinimum = true}
end
M.HYDRAULIC_FIELDS = {
    pumpType = "string", autoThrottle = "string", separateSteeringPump = "boolean", powerSteering = "boolean",
    sharedTransmissionCircuit = "boolean", pumpFlowLpm = "number", reliefPressureBar = "number",
    ratedRpm = "number", rearLiftCapacityKg = "number", frontLiftCapacityKg = "number",
    boomLiftCapacityKg = "number", liftCapacityKg = "number", strokeFlowLpm = "number",
    motorFlowLpm = "number", motorPressureBar = "number", steeringFlowLpm = "number",
    hitchLoadShare = "number", hitchLoadShareFolded = "number"
}

local function normalizePath(path)
    return tostring(path or ""):gsub("\\", "/"):gsub("/+", "/"):lower()
end

local function relativePath(path, root)
    local normalizedRoot = normalizePath(root):gsub("/$", "")
    if normalizedRoot ~= "" and path:sub(1, #normalizedRoot + 1) == normalizedRoot .. "/" then
        return path:sub(#normalizedRoot + 2)
    end
    return nil
end

-- Never match by display name or by basename: unrelated mods may use both.
function M.getCatalogKey(vehicle)
    local path = normalizePath(vehicle ~= nil and vehicle.configFileName)
    if path == "" or path:find("/../", 1, true) ~= nil then
        return nil
    end
    local modPath = relativePath(path, g_modsDirectory)
    if modPath ~= nil then
        local modName, filename = modPath:match("^([^/]+)/(.+)$")
        if modName ~= nil then
            return modName:gsub("%.zip$", "") .. ":" .. filename
        end
    end
    local environment = vehicle ~= nil and vehicle.customEnvironment or nil
    if type(environment) == "string" and environment ~= "" then
        local filename = relativePath(path, vehicle.baseDirectory)
        if filename == nil and not path:match("^%a:/") and path:sub(1, 1) ~= "/" then
            filename = path
        end
        if filename ~= nil then
            return environment:lower() .. ":" .. filename
        end
        return nil
    end
    path = path:gsub("^%$data/", "data/")
    if path:sub(1, 5) == "data/" then
        return "basegame:" .. path
    end
    local gamePath = relativePath(path, g_baseDirectory)
    if gamePath ~= nil and gamePath:sub(1, 5) == "data/" then
        return "basegame:" .. gamePath
    end
    -- Absolute base-game XML filenames include the game data root. Mod roots
    -- have already been resolved above; an unknown mod environment is rejected.
    local dataPath = path:match("/(data/vehicles/.+)$")
    return dataPath ~= nil and "basegame:" .. dataPath or nil
end

function M.addProfileWarning(vehicle, message)
    local profile = getProfile(vehicle) or (vehicle ~= nil and vehicle.adsCatalogProfile) or nil
    if profile == nil then return end
    profile.warnings = profile.warnings or {}
    profile.warningSet = profile.warningSet or {}
    if profile.warningSet[message] then return end
    profile.warningSet[message] = true
    profile.warnings[#profile.warnings + 1] = message
    -- Runtime re-resolution (ADS_VehicleSetup) repeats the same checks: log each once.
    profile.printedWarnings = profile.printedWarnings or {}
    if profile.printedWarnings[message] then return end
    profile.printedWarnings[message] = true
    local text = string.format("[ADS VehicleProfile] %s: %s", tostring(profile.catalogKey or vehicle.configFileName), message)
    if Logging ~= nil and Logging.warning ~= nil then
        Logging.warning("%s", text)
    else
        print(text)
    end
end

-- ==========================================================
--                  RADIATOR DUST EMITTERS
-- ==========================================================

local function fanVector(value, fallback)
    local result = {}
    for index = 1, 3 do
        local number = type(value) == "table" and tonumber(value[index]) or nil
        if number == nil or number ~= number or math.abs(number) == math.huge then number = fallback[index] end
        result[index] = number
    end
    return result
end

local function getFanDustGeometry(vehicle, profile)
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST.AUTO
    local size = vehicle.size or {}
    local width = math.max(tonumber(size.width) or config.DEFAULT_WIDTH, 0.5)
    local height = math.max(tonumber(size.height) or config.DEFAULT_HEIGHT, 0.5)
    local length = math.max(tonumber(size.length) or config.DEFAULT_LENGTH, 0.5)
    local capabilities = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities or {}
    local family = profile.fluidCapacityCalculation ~= nil and profile.fluidCapacityCalculation.family or ""
    local kind = tostring(capabilities.resolvedVehicleType or vehicle.typeName or ""):lower()
    local layout = "front"
    if family == "harvester" or capabilities.hasHarvestProcessingSystem or vehicle.spec_combine ~= nil
        or kind:find("combine", 1, true) or kind:find("harvest", 1, true)
        or family == "telehandler" or kind:find("telehandler", 1, true) then
        layout = "side"
    elseif family == "loader" or family == "compactLoader" or family == "skidSteer"
        or kind:find("loader", 1, true) or kind:find("skidsteer", 1, true) then
        layout = "rear"
    end
    local fallback = config[layout]
    return {width = width, height = height, length = length, layout = layout,
        offset = {fallback.offset[1] * width, fallback.offset[2] * height, fallback.offset[3] * length},
        direction = fanVector(fallback.direction, {0, 0, 1})}
end

local function getFanReferencePosition(node, root)
    -- A mesh pivot may sit on the chassis or hitch, far from the actual grille.
    -- The native bounding sphere supplies its geometry center in node space.
    if getShapeBoundingSphere ~= nil and ClassIds ~= nil and getHasClassId(node, ClassIds.SHAPE) then
        local x, y, z, radius = getShapeBoundingSphere(node)
        if radius ~= nil and radius > 0 then return localToLocal(node, root, x, y, z) end
    end
    return localToLocal(node, root, 0, 0, 0)
end

local function isFanSurfaceReference(node)
    local name = tostring(getName(node) or ""):lower()
    return name:find("grill", 1, true) ~= nil or name:find("grid", 1, true) ~= nil
end

local function getFrontCoolingReferencePosition(vehicle, node, root)
    local x, y, z = getFanReferencePosition(node, root)
    if isFanSurfaceReference(node) and getShapeBoundingSphere ~= nil
        and ClassIds ~= nil and getHasClassId(node, ClassIds.SHAPE) then
        local _, _, _, radius = getShapeBoundingSphere(node)
        local config = ADS_Config.SERVICE_POINTS.TRACTOR_GEOMETRY.COOLANT
        if radius ~= nil and radius >= config.BROAD_MESH_RADIUS then
            local size = vehicle.size or {}
            local bodyFront = (size.length or 6) * 0.5 + (size.lengthOffset or 0) - config.BODY_FRONT_INSET
            z = math.min(z + math.min(radius * config.FRONT_EXTENT_RADIUS_RATIO, config.MAX_FRONT_EXTENT_METERS), bodyFront)
        end
    end
    return x, y, z
end

local function getFanReferenceComponent(vehicle, node, fallback)
    local components = {}
    for _, component in ipairs(vehicle.components or {}) do components[component.node] = true end
    while node ~= nil and node ~= 0 do
        if components[node] then return node end
        node = getParent(node)
    end
    return fallback
end

local function getAutomaticFanReference(vehicle, root, geometry, service)
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST.AUTO
    local stack, seen = {}, {}
    if service == true or geometry.componentOnly then
        stack[1] = {node = root, context = ""}
    else
        for _, component in ipairs(vehicle.components or {}) do
            if component.node ~= nil then stack[#stack + 1] = {node = component.node, context = ""} end
        end
        if #stack == 0 then stack[1] = {node = root, context = ""} end
    end
    local best, bestScore, bestSurfaceDistance, count = nil, config.MIN_MATCH_SCORE - 1, -math.huge, 0
    while #stack > 0 and count < config.MAX_SCAN_NODES do
        local entry = table.remove(stack)
        local node = entry.node
        if node ~= nil and node ~= 0 and entityExists(node) and not seen[node] then
            seen[node], count = true, count + 1
            local name = tostring(getName(node) or ""):lower()
            local context = entry.context .. "/" .. name
            local excluded = context:find("interior", 1, true) or context:find("cabin", 1, true)
                or context:find("/cab/", 1, true) or context:find("cockpit", 1, true)
                or context:find("thresh", 1, true) or context:find("separator", 1, true)
                or context:find("cleaning", 1, true) or context:find("ads_", 1, true)
                or context:find("attacher", 1, true) or context:find("trailer", 1, true)
                or context:find("implement", 1, true) or context:find("/wheels", 1, true)
                or (getVisibility ~= nil and not getVisibility(node))
            if geometry.excludeBoom and (context:find("boom", 1, true) or context:find("arm", 1, true)
                or context:find("telescop", 1, true)) then excluded = true end
            local score = 0
            if not excluded then
                if service == "engine" then
                    if (name:find("engine", 1, true) or name:find("motor", 1, true))
                        and not (name:find("fan", 1, true) or name:find("start", 1, true)
                            or name:find("exhaust", 1, true) or name:find("sound", 1, true) or name:find("light", 1, true)
                            or name:find("belt", 1, true) or name:find("pulley", 1, true)
                            or name:find("decal", 1, true) or name:find("cover", 1, true)
                            or name:find("hood", 1, true) or name:find("animation", 1, true)) then score = 100 end
                elseif service == "transmission" then
                    if (name:find("transmission", 1, true) or name:find("gearbox", 1, true)
                        or name:find("getriebe", 1, true))
                        and not (name:find("belt", 1, true) or name:find("pulley", 1, true)
                            or name:find("decal", 1, true) or name:find("lever", 1, true)) then score = 100 end
                elseif service == "hydraulic" then
                    if (name:find("hydraulic", 1, true) or name:find("hydraulik", 1, true))
                        and (name:find("tank", 1, true) or name:find("reservoir", 1, true)) then score = 100 end
                -- Manual-inspection point hints: they only choose side and length, like the aggregates above.
                elseif service == "battery" then
                    if (name:find("battery", 1, true) or name:find("batterie", 1, true)
                        or name:find("akku", 1, true) or name:find("accu", 1, true))
                        and not (name:find("light", 1, true) or name:find("decal", 1, true)
                            or name:find("charge", 1, true)) then score = 100 end
                elseif service == "airFilter" then
                    if (name:find("airfilter", 1, true) or name:find("air_filter", 1, true)
                        or name:find("airbox", 1, true) or name:find("luftfilter", 1, true))
                        and not name:find("cleaner", 1, true) then score = 100 end
                elseif service == "airIntake" then
                    if name:find("airfiltercleaner", 1, true) or name:find("precleaner", 1, true)
                        or name:find("snorkel", 1, true) or name:find("intake", 1, true)
                        or name:find("ansaug", 1, true) or name:find("rotaryscreen", 1, true)
                        or (name:find("screen", 1, true)
                            and (name:find("rotary", 1, true) or name:find("engine", 1, true))) then score = 100 end
                elseif name:find("grill", 1, true) or name:find("grid", 1, true) then score = 110
                elseif name:find("radiator", 1, true) then score = 100
                elseif name:find("cooling", 1, true) or name:find("cooler", 1, true) then score = 95
                elseif service and (name:find("hood", 1, true) or name:find("bonnet", 1, true)) then score = 80
                elseif not service and name:find("airfiltercleaner", 1, true) then score = 90
                elseif not service and (name:find("fanengine", 1, true) or name:find("enginefan", 1, true)) then score = 85 end
            end
            local surfaceDistance = -math.huge
            if score >= config.MIN_MATCH_SCORE then
                local x, y, z
                if service == true then
                    x, y, z = getFrontCoolingReferencePosition(vehicle, node, root)
                else
                    x, y, z = getFanReferencePosition(node, root)
                end
                surfaceDistance = geometry.layout == "side" and math.abs(x)
                    or (geometry.layout == "rear" and -z or z)
                if y < geometry.height * (geometry.minHeightRatio or config.MIN_REFERENCE_HEIGHT_RATIO) or y > geometry.height * 1.3 or math.abs(x) > geometry.width
                    or math.abs(z) > geometry.length then score = 0 end
                -- A front-engine machine must not borrow a rear coupling's
                -- cooling-like name, even if its pivot passes the height check.
                if geometry.layout == "front" and z < -geometry.length * 0.05 then score = 0 end
                if service and (z < geometry.minZ or z > geometry.maxZ) then score = 0 end
            end
            if score > bestScore or (score == bestScore and surfaceDistance > bestSurfaceDistance) then
                best, bestScore, bestSurfaceDistance = node, score, surfaceDistance
            end
            -- Prune the whole branch: a hidden design's visible child flags
            -- and an attached implement's radiator are not vehicle cooling.
            if not excluded then
                for index = getNumOfChildren(node) - 1, 0, -1 do
                    stack[#stack + 1] = {node = getChildAt(node, index), context = context:sub(-200)}
                end
            end
        end
    end
    return best
end

-- Front service work reuses the cooling scan, not the outward dust placement.
-- Return a bounded front estimate for broad grille meshes, not their hood centre.
function M.getFrontCoolingPosition(vehicle, root, axleZ, wheelbase, radius)
    local config = ADS_Config.SERVICE_POINTS.TRACTOR_GEOMETRY.COOLANT
    local size = vehicle.size or {}
    local geometry = {layout = "front", width = size.width or 3, height = size.height or 3,
        length = size.length or 6, minZ = axleZ - wheelbase * config.REAR_SEARCH_RATIO,
        maxZ = axleZ + wheelbase * config.FRONT_SEARCH_RATIO + radius}
    local reference = getAutomaticFanReference(vehicle, root, geometry, true)
    if reference ~= nil then return getFrontCoolingReferencePosition(vehicle, reference, root) end
end

-- Tractor manual-inspection hints (battery, airFilter, airIntake) select side and
-- length only. root is both the scanned frame and the frame of the result;
-- componentOnly keeps an articulated tractor's scan on that half-frame.
function M.getTractorServicePosition(vehicle, root, service, minZ, maxZ, componentOnly, minHeightRatio)
    local size = vehicle.size or {}
    local geometry = {layout = "side", componentOnly = componentOnly, width = size.width or 3,
        height = size.height or 3, length = size.length or 6, minZ = minZ, maxZ = maxZ,
        minHeightRatio = minHeightRatio}
    local reference = getAutomaticFanReference(vehicle, root, geometry, service)
    if reference ~= nil then return getFanReferencePosition(reference, root) end
end

-- Aggregate hints share the bounded visibility-aware scan; service height and
-- lower-body bounds are chosen by the caller, independently of upper mesh width.
function M.getHarvesterServicePosition(vehicle, aggregate)
    local config = ADS_Config.SERVICE_POINTS.HARVESTER_GEOMETRY
    local size = vehicle.size or {}
    local geometry = {layout = "side", width = size.width or config.DEFAULT_WIDTH,
        height = size.height or config.DEFAULT_HEIGHT, length = size.length or config.DEFAULT_LENGTH}
    geometry.minZ = geometry.length * config.REAR_SEARCH_LENGTH_RATIO
    local drive = aggregate == "transmission" or aggregate == "hydraulic"
    geometry.maxZ = geometry.length * (drive and config.DRIVE_FRONT_SEARCH_LENGTH_RATIO or config.FRONT_SEARCH_LENGTH_RATIO)
    if drive then geometry.minHeightRatio = config.MIN_DRIVE_REFERENCE_HEIGHT_RATIO end
    -- The battery box sits low at the ladder platform, possibly ahead of the engine bay.
    if aggregate == "battery" then
        geometry.minHeightRatio = 0
        geometry.maxZ = geometry.length * config.DRIVE_FRONT_SEARCH_LENGTH_RATIO
    end
    local reference = getAutomaticFanReference(vehicle, vehicle.rootNode, geometry, aggregate)
    if reference == nil then return nil end
    local node = getFanReferenceComponent(vehicle, reference, vehicle.rootNode)
    local x, y, z = getFanReferencePosition(reference, vehicle.rootNode)
    return x, y, z, node
end

-- Road aggregate hints use explicit chassis-space bounds, never moving cab pivots.
function M.getRoadServicePosition(vehicle, aggregate, minZ, maxZ, config)
    local size = vehicle.size or {}
    local geometry = {layout = "side", width = size.width or config.DEFAULT_WIDTH,
        height = size.height or config.DEFAULT_HEIGHT, length = size.length or config.DEFAULT_LENGTH,
        minHeightRatio = config.MIN_REFERENCE_HEIGHT_RATIO, minZ = minZ, maxZ = maxZ}
    local reference = getAutomaticFanReference(vehicle, vehicle.rootNode, geometry, aggregate)
    if reference ~= nil then return getFanReferencePosition(reference, vehicle.rootNode) end
end

-- Loader service hints stay within a frame component, excluding the boom/frame
-- on the other side of an articulation. Coordinates are local to that component.
function M.getLoaderServicePosition(vehicle, root, aggregate, minZ, maxZ, config)
    config = config or ADS_Config.SERVICE_POINTS.LOADER_GEOMETRY
    local size = vehicle.size or {}
    local geometry = {layout = config.LAYOUT or "rear", componentOnly = true, excludeBoom = config.EXCLUDE_BOOM,
        width = size.width or config.DEFAULT_WIDTH, height = size.height or config.DEFAULT_HEIGHT,
        length = size.length or config.DEFAULT_LENGTH, minZ = minZ, maxZ = maxZ,
        minHeightRatio = config.MIN_REFERENCE_HEIGHT_RATIO}
    local reference = getAutomaticFanReference(vehicle, root, geometry, aggregate)
    if reference ~= nil then
        local x, y, z = getFanReferencePosition(reference, root)
        return x, y, z, reference
    end
end

local function getInferredFanPlacement(reference, root, geometry)
    local offset = fanVector(geometry.offset, {0, 1, 2})
    local direction = fanVector(geometry.direction, {0, 0, 1})
    if reference ~= nil then
        local x, y, z = getFanReferencePosition(reference, root)
        local clearance = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST.AUTO.SURFACE_CLEARANCE
        if y >= 0.25 and y <= geometry.height * 1.3 then offset[2] = y end
        if geometry.layout == "side" then
            local side = x > geometry.width * 0.15 and 1 or -1
            offset[1] = side * math.max(math.abs(x) + clearance, geometry.width * 0.48)
            offset[3] = math.abs(z) < geometry.length * 0.5 and z or offset[3]
            direction = fanVector(ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST.AUTO.side.direction, {-1, 0, 0})
            direction[1] = side * math.abs(direction[1])
        else
            local side = geometry.layout == "rear" and -1 or 1
            offset[1] = math.abs(x) < geometry.width * 0.5 and x or 0
            if isFanSurfaceReference(reference) and side * z > 0 then
                offset[3] = z + side * clearance
            else
                offset[3] = side * math.max(side * z + clearance, geometry.length * 0.42)
            end
            local layout = side > 0 and "front" or "rear"
            direction = fanVector(ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST.AUTO[layout].direction, {0, 0, side})
        end
    end
    return {node = root, offset = offset, direction = direction,
        scale = fanVector(ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST.EMITTER_SCALE, {0.70, 0.50, 1})}
end

-- First result preserves the reference-node API. Independent puffs are born
-- at the placements returned as the third result. Ordinary meshes are location
-- hints only: they need not carry CPU/emitter geometry flags.
function M.getRadiatorFanDustEmitters(vehicle)
    local profile = getProfile(vehicle)
    if profile == nil then return {}, "unsupported" end
    if profile.radiatorFanDust ~= nil then
        return profile.radiatorFanDust.emitters, profile.radiatorFanDust.source, profile.radiatorFanDust.placements
    end
    local root = vehicle.components ~= nil and vehicle.components[1] ~= nil and vehicle.components[1].node or vehicle.rootNode
    if root == nil or root == 0 or not entityExists(root) then return {}, "no vehicle root", {} end
    local geometry = getFanDustGeometry(vehicle, profile)
    local emitters, placements, seen = {}, {}, {}
    local function add(node, settings)
        if node == nil or node == 0 or not entityExists(node) or seen[node] then return end
        seen[node] = true
        emitters[#emitters + 1] = node
        local placement = getInferredFanPlacement(node, getFanReferenceComponent(vehicle, node, root), geometry)
        if settings ~= nil then
            if settings.offset ~= nil then placement.node, placement.offset = node, fanVector(settings.offset, {0, 0, 0}) end
            placement.direction = fanVector(settings.direction, placement.direction)
            local direction = placement.direction
            if direction[1]^2 + direction[2]^2 + direction[3]^2 < 0.000001 then placement.direction = {0, 0, 1} end
            placement.scale = fanVector(settings.scale, placement.scale)
        end
        for index = 1, 3 do placement.scale[index] = math.clamp(placement.scale[index], 0.01, 10) end
        placements[#placements + 1] = placement
    end
    local xmlFile = vehicle.xmlFile
    local key = M.RADIATOR_FAN_DUST_XML_KEY
    local source = "no cooling grille mapping"
    if xmlFile ~= nil and xmlFile.hasProperty ~= nil and xmlFile:hasProperty(key .. "(0)") then
        source = "vehicle XML"
        xmlFile:iterate(key, function(_, emitterKey)
            add(xmlFile:getValue(emitterKey .. "#node", nil, vehicle.components, vehicle.i3dMappings), {
                offset = xmlFile:getValue(emitterKey .. "#offset"),
                direction = xmlFile:getValue(emitterKey .. "#direction"),
                scale = xmlFile:getValue(emitterKey .. "#scale")
            })
        end)
    else
        local identity = M.getCatalogKey(vehicle)
        local mappings = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.DUST.EMITTERS
        -- Catalog identities are normalized to lower case, including brands.
        for model, paths in pairs(mappings) do
            if model:lower() == identity then
                source = identity
                for _, entry in ipairs(paths) do
                    local settings = type(entry) == "table" and entry or nil
                    local path = settings ~= nil and settings.node or entry
                    if type(path) == "string" then
                        add(I3DUtil.indexToObject(vehicle.components, path, vehicle.i3dMappings), settings)
                    end
                end
                break
            end
        end
    end
    if #emitters == 0 then
        local reference = getAutomaticFanReference(vehicle, root, geometry)
        source = reference ~= nil and ("automatic cooling node: " .. getName(reference))
            or ("automatic layout: " .. geometry.layout)
        emitters[1] = reference or root
        local component = getFanReferenceComponent(vehicle, reference, root)
        placements[1] = getInferredFanPlacement(reference, component, geometry)
    end
    profile.radiatorFanDust = {emitters = emitters, source = source, placements = placements}
    return emitters, source, placements
end

-- ==========================================================
--                    CATALOG RESOLUTION
-- ==========================================================

local catalogTable, catalogIndex
local function getCatalogEntry(vehicle, key)
    local vehicles = ADS_VehicleCatalog ~= nil and ADS_VehicleCatalog.vehicles or nil
    if type(vehicles) ~= "table" then return nil end
    if catalogTable ~= vehicles then
        catalogTable, catalogIndex = vehicles, {}
        for identity, entry in pairs(vehicles) do
            if type(identity) == "string" then
                local normalized = normalizePath(identity)
                if catalogIndex[normalized] ~= nil then
                    catalogIndex[normalized] = false
                else
                    catalogIndex[normalized] = entry
                end
            end
        end
    end
    local entry = catalogIndex[key]
    if entry == false then
        M.addProfileWarning(vehicle, "duplicate normalized catalog key")
        return nil
    end
    if entry ~= nil and type(entry) ~= "table" then
        M.addProfileWarning(vehicle, "catalog entry must be a table")
        return nil
    end
    return entry
end

local function getFeatureRule(path)
    local componentId = path:match("^components%.([^%.]+)$")
    if componentId ~= nil and ADS_Components ~= nil and ADS_Components.COMPONENTS_BY_ID ~= nil
        and ADS_Components.COMPONENTS_BY_ID[componentId] ~= nil then
        return {kind = "boolean"}
    end
    return FEATURE_RULES[path]
end

local function validFeature(value, rule)
    if rule.values ~= nil then return rule.values[value] == true end
    if rule.kind == "vector3" then
        if type(value) ~= "table" or #value ~= 3 then return false end
        for index = 1, 3 do
            local coordinate = value[index]
            if type(coordinate) ~= "number" or coordinate ~= coordinate or math.abs(coordinate) == math.huge then
                return false
            end
        end
        return true
    end
    if type(value) ~= rule.kind then return false end
    if rule.kind ~= "number" then return true end
    if value ~= value or value == math.huge or value == -math.huge then return false end
    if rule.minimum ~= nil and (value < rule.minimum or rule.exclusiveMinimum and value == rule.minimum) then return false end
    if rule.maximum ~= nil and value > rule.maximum then return false end
    return not rule.integer or value == math.floor(value)
end

local function sameFeatureValue(a, b)
    if a == b then return true end
    return type(a) == "table" and type(b) == "table" and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

local function collectFeatures(vehicle, features, prefix, result)
    if type(features) ~= "table" then
        M.addProfileWarning(vehicle, "features must be a table")
        return
    end
    for key, value in pairs(features) do
        local path = prefix == "" and tostring(key) or prefix .. "." .. tostring(key)
        local rule = getFeatureRule(path)
        if rule ~= nil and validFeature(value, rule) then
            result[path] = value
        elseif rule == nil and type(value) == "table" then
            local knownGroup = path == "components"
            for field in pairs(FEATURE_RULES) do
                if field:sub(1, #path + 1) == path .. "." then knownGroup = true; break end
            end
            if knownGroup then
                collectFeatures(vehicle, value, path, result)
            else
                M.addProfileWarning(vehicle, "unknown feature group " .. path)
            end
        else
            M.addProfileWarning(vehicle, "invalid or unknown feature " .. path)
        end
    end
end

local function matchVariant(vehicle, variant)
    if type(variant) ~= "table" or type(variant.configurations) ~= "table" then
        M.addProfileWarning(vehicle, "variant needs configurations and features tables")
        return nil
    end
    local specificity, matches = 0, true
    for key, index in pairs(variant.configurations) do
        if type(key) ~= "string" or type(index) ~= "number" or index < 1 or index ~= math.floor(index) or index == math.huge then
            M.addProfileWarning(vehicle, "invalid configuration selector")
            return nil
        end
        specificity = specificity + 1
        if vehicle.configurations == nil or vehicle.configurations[key] ~= index then matches = false end
    end
    if specificity == 0 then
        M.addProfileWarning(vehicle, "empty variant selector; use vehicle features instead")
        return nil
    end
    return matches and specificity or nil
end

--- Whether a value satisfies the declaration rules of a feature path (catalog
--- and player setup share them). Unknown paths are invalid.
function M.validateFeature(path, value)
    local rule = type(path) == "string" and getFeatureRule(path) or nil
    return rule ~= nil and validFeature(value, rule)
end

-- Player setup values of the model replace the catalog per field. Suppressed
-- (true for all fields, or one path string) while ADS_VehicleSetup resolves
-- defaults and per-field baselines for its window.
local function applyPlayerLayer(profile)
    if profile.playerLayerSuppressed == true or profile.catalogKey == nil
        or ADS_VehicleSetup == nil or ADS_VehicleSetup.getOverrides == nil then
        return
    end
    local skippedPath = type(profile.playerLayerSuppressed) == "string" and profile.playerLayerSuppressed or nil
    for path, value in pairs(ADS_VehicleSetup.getOverrides(profile.catalogKey) or {}) do
        if path ~= skippedPath then
            profile.catalogValues[path], profile.catalogSources[path] = value, M.PLAYER_SOURCE
        end
    end
end

local function resolveCatalogEntryInto(vehicle, profile)
    if profile.catalogKey == nil then return end
    local entry = getCatalogEntry(vehicle, profile.catalogKey)
    if entry == nil then return end
    profile.catalogMatched = true
    local layers = {[0] = {}}
    if entry.features ~= nil then collectFeatures(vehicle, entry.features, "", layers[0]) end
    for index, variant in ipairs(type(entry.variants) == "table" and entry.variants or {}) do
        local specificity = matchVariant(vehicle, variant)
        if specificity ~= nil then
            local values = {}
            collectFeatures(vehicle, variant.features, "", values)
            profile.catalogVariants[#profile.catalogVariants + 1] = index
            layers[specificity] = layers[specificity] or {}
            for path, value in pairs(values) do
                local previous = layers[specificity][path]
                if previous ~= nil and not sameFeatureValue(previous, value) then
                    layers[specificity][path] = "__conflict"
                    M.addProfileWarning(vehicle, "conflicting variants for " .. path .. " at specificity " .. specificity)
                else
                    layers[specificity][path] = value
                end
            end
        end
    end
    if entry.variants ~= nil and type(entry.variants) ~= "table" then
        M.addProfileWarning(vehicle, "variants must be a table")
    end
    local order = {}
    for specificity in pairs(layers) do order[#order + 1] = specificity end
    table.sort(order)
    for _, specificity in ipairs(order) do
        for path, value in pairs(layers[specificity]) do
            if value ~= "__conflict" then
                profile.catalogValues[path] = value
                profile.catalogSources[path] = specificity == 0 and "catalog:vehicle" or "catalog:variant(" .. specificity .. ")"
            end
        end
    end
end

-- Fills catalogValues/catalogSources/catalogVariants of a profile-like table.
local function getEquipmentXmlKey(path, mower)
    if mower then
        local field = path:match("^mower%.(.+)$")
        if field ~= nil then return M.MOWER_XML_KEY .. "#" .. field end
        if path == "hydraulics.hasHydraulicCylinders" or path == "hydraulics.hasHydraulicLines"
            or path == "tillage.hasTransportChassis" then
            return M.MOWER_XML_KEY .. "#" .. path:match("%.([^%.]+)$")
        end
        return nil
    end
    local headerField = path:match("^header%.(.+)$")
    if headerField ~= nil then return M.HEADER_XML_KEY .. "#" .. headerField end
    if path == "hydraulics.hasHydraulicCylinders" or path == "hydraulics.hasHydraulicLines" then
        return M.HEADER_XML_KEY .. "#" .. path:match("%.([^%.]+)$")
    end
    return nil
end

local function applyEquipmentXml(vehicle, profile)
    local mower = vehicle.spec_mower ~= nil
    local xmlFile = (mower or vehicle.spec_cutter ~= nil and vehicle.spec_motorized == nil) and vehicle.xmlFile or nil
    if xmlFile == nil or xmlFile.getValue == nil then return end
    for path, rule in pairs(FEATURE_RULES) do
        local key = getEquipmentXmlKey(path, mower)
        if key ~= nil then
            local value = xmlFile:getValue(key)
            if value ~= nil then
                if validFeature(value, rule) then
                    profile.catalogValues[path], profile.catalogSources[path] = value, "xml"
                else
                    M.addProfileWarning(vehicle, "invalid equipment XML value for " .. path)
                end
            end
        end
    end
end

local function resolveCatalogInto(vehicle, profile)
    profile.catalogValues, profile.catalogSources, profile.catalogVariants = {}, {}, {}
    profile.catalogResolved, profile.catalogMatched = true, false
    resolveCatalogEntryInto(vehicle, profile)
    applyEquipmentXml(vehicle, profile)
    local xml = vehicle.spec_motorized and vehicle.xmlFile
    if xml and xml.hasProperty and xml:hasProperty(M.DPF_XML_KEY) then
        local fitted = xml:getValue(M.DPF_XML_KEY)
        if type(fitted) == "boolean" then
            profile.catalogValues["engine.dieselParticulateFilter"] = fitted
            profile.catalogSources["engine.dieselParticulateFilter"] = "xml"
        end
    end
    if xml and xml.getValue and (xml.hasProperty == nil or xml:hasProperty(M.DIESEL_INJECTION_TYPE_XML_KEY)) then
        local path = "engine.injectionType"
        local injectionType = xml:getValue(M.DIESEL_INJECTION_TYPE_XML_KEY)
        if validFeature(injectionType, FEATURE_RULES[path]) then
            profile.catalogValues[path], profile.catalogSources[path] = injectionType, "xml"
        elseif injectionType ~= nil then
            M.addProfileWarning(vehicle, "invalid vehicle XML value for " .. path)
        end
    end
    if xml and xml.getValue and (xml.hasProperty == nil or xml:hasProperty(M.FUEL_SHUTOFF_XML_KEY)) then
        local fitted = xml:getValue(M.FUEL_SHUTOFF_XML_KEY)
        if type(fitted) == "boolean" then
            profile.catalogValues["engine.hasFuelShutoffSolenoid"] = fitted
            profile.catalogSources["engine.hasFuelShutoffSolenoid"] = "xml"
        end
    end
    applyPlayerLayer(profile)
end

function M.refreshCatalog(vehicle)
    local profile = getProfile(vehicle)
    if profile == nil then return end
    profile.catalogKey = M.getCatalogKey(vehicle)
    profile.featureValues, profile.featureSources = {}, {}
    profile.warnings, profile.warningSet = {}, {}
    profile.transmissionType, profile.transmissionName, profile.thermostatType = nil, nil, nil
    profile.coolingFanDrive = nil
    profile.greaseMassTons = nil
    profile.isTransmissionNameResolved, profile.electronicEngineControl = false, nil
    profile.hasCabTerminal = nil
    resolveCatalogInto(vehicle, profile)
end

-- Implements and other objects without the ADS specialization keep a small
-- catalog cache of their own; vehicles with ADS reuse their profile.
function M.getObjectCatalogValue(object, path)
    if object == nil then return nil end
    if object.spec_AdvancedDamageSystem ~= nil or object.spec_AdvancedDamageSystemImplement ~= nil then
        return M.getCatalogValue(object, path)
    end
    local cache = object.adsCatalogProfile
    if cache == nil then
        cache = {catalogKey = M.getCatalogKey(object)}
        object.adsCatalogProfile = cache
        resolveCatalogInto(object, cache)
    end
    return cache.catalogValues[path], cache.catalogSources[path]
end

function M.getCatalogValue(vehicle, path)
    local profile = getProfile(vehicle)
    if profile == nil then return nil end
    if profile.catalogResolved ~= true then M.refreshCatalog(vehicle) end
    return profile.catalogValues[path], profile.catalogSources[path]
end

function M.resolveFeature(vehicle, path, fallback, fallbackSource)
    local value, source = M.getCatalogValue(vehicle, path)
    if value == nil then value, source = fallback, fallbackSource or "default" end
    local profile = getProfile(vehicle)
    if profile ~= nil then
        profile.featureValues[path], profile.featureSources[path] = value, source
    end
    return value, source
end

local function resolveHardwareFeature(vehicle, path, fallback, source, available)
    local value, resolvedSource = M.resolveFeature(vehicle, path, fallback, source)
    if value == true and available ~= true and resolvedSource:sub(1, 8) == "catalog:" then
        M.addProfileWarning(vehicle, "declaration requires unavailable hardware: " .. path)
        value, resolvedSource = false, "constraint:hardware"
        local profile = getProfile(vehicle)
        profile.featureValues[path], profile.featureSources[path] = value, resolvedSource
    end
    return value, resolvedSource
end

function M.resolveComponentPresence(vehicle, componentId, applicable)
    local path = "components." .. componentId
    if applicable and (componentId == "glowPlugSet" or componentId == "intakeAirHeater") then
        local glow, glowSource = M.getCatalogValue(vehicle, "components.glowPlugSet")
        local heater, heaterSource = M.getCatalogValue(vehicle, "components.intakeAirHeater")
        -- Explicit choices at the player layer take precedence over the factory
        -- starting aid. If the same layer enables both, select the intake heater.
        local hasHeater = heater == true
            and (glow ~= true or glowSource ~= M.PLAYER_SOURCE or heaterSource == M.PLAYER_SOURCE)
        local present, source
        if componentId == "intakeAirHeater" then
            present = hasHeater
            source = heater == true and not hasHeater and glowSource or heaterSource
        else
            present = not hasHeater and glow ~= false
            source = hasHeater and glow ~= false and heaterSource or glowSource
        end
        source = source or "construction"
        local profile = getProfile(vehicle)
        if profile ~= nil then
            profile.featureValues[path], profile.featureSources[path] = present, source
        end
        return present, source
    end
    if M.getCatalogValue(vehicle, path) == nil then return applicable end
    return resolveHardwareFeature(vehicle, path, applicable, "construction", applicable)
end

-- Native consumer data can arrive after ADS restores an effect. Reuse cached
-- catalog resolution, but read the small consumer list on the smoke control
-- timer so late initialization and motor configuration changes remain visible.
function M.getEngineFuelType(vehicle)
    local motorized = vehicle ~= nil and vehicle.spec_motorized or nil
    local fallback, source = "unknown", "default"
    for _, consumer in pairs(motorized ~= nil and motorized.consumers or {}) do
        for name, fuelType in pairs(ENGINE_FUEL_TYPES) do
            local index = FillType ~= nil and FillType[name] or nil
            if index ~= nil and consumer.fillType == index then
                if fallback ~= "unknown" and fallback ~= fuelType then
                    return M.resolveFeature(vehicle, "engine.fuelType", "unknown", "game:mixedFuelConsumers")
                end
                fallback, source = fuelType, "game:consumers"
            end
        end
    end
    return M.resolveFeature(vehicle, "engine.fuelType", fallback, source)
end

local function cacheTransmissionType(vehicle, transmissionType, source)
    local profile = getProfile(vehicle)
    if profile ~= nil then
        profile.transmissionType = transmissionType
        profile.featureValues["transmission.type"] = transmissionType
        profile.featureSources["transmission.type"] = source or "heuristic:transmission"
    end

    return transmissionType
end

-- Store item of the vehicle with its specs (year, power, transmission...).
-- The game loads store specs lazily, normally when the shop shows the item,
-- so after a savegame load they are still missing and must be loaded here.
local function getVehicleStoreItem(vehicle)
    if g_storeManager == nil or vehicle == nil or vehicle.configFileName == nil then
        return nil
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem ~= nil and storeItem.specs == nil
        and StoreItemUtil ~= nil and StoreItemUtil.loadSpecsFromXML ~= nil then
        pcall(StoreItemUtil.loadSpecsFromXML, storeItem)
    end

    return storeItem
end

-- Production year of a store item, or nil. The "year" spec comes from the
-- FS25_Vehicle_Years mod as a value getter only: it fills specs.year when the
-- shop shows the item or after the mission finished loading, i.e. after the
-- savegame vehicles were loaded. Ask the getter directly when it is missing.
local function getStoreItemYear(storeItem)
    if storeItem == nil or storeItem.specs == nil then
        return nil
    end

    if storeItem.specs.year == nil and g_storeManager ~= nil and g_storeManager.getSpecTypeByName ~= nil then
        local yearSpec = g_storeManager:getSpecTypeByName("year")
        if yearSpec ~= nil and yearSpec.getValueFunc ~= nil then
            pcall(yearSpec.getValueFunc, storeItem, nil)
        end
    end

    return tonumber(storeItem.specs.year)
end

local function resolveVehicleYear(vehicle)
    local year = 2000
    local storeYear = getStoreItemYear(getVehicleStoreItem(vehicle))
    if storeYear ~= nil then
        year = storeYear
    end

    return M.resolveFeature(vehicle, "year", year, storeYear ~= nil and "store:year" or "default")
end

local function sanitizePositiveNumber(value)
    local number = tonumber(value)
    if type(number) ~= "number" or number ~= number
        or number == math.huge or number == -math.huge or number <= 0 then
        return nil
    end
    return number
end

local function getSelectedConfigurationValue(value, configurationIndex)
    if type(value) ~= "table" then
        return sanitizePositiveNumber(value)
    end

    local selectedValue = value[configurationIndex] or value[1]
    if type(selectedValue) == "table" then
        selectedValue = selectedValue.value or selectedValue.power or selectedValue[1]
    end
    return sanitizePositiveNumber(selectedValue)
end

local function resolveHorsepower(vehicle)
    local motor = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local motorPowerKw = sanitizePositiveNumber(motor ~= nil and motor.peakMotorPower or nil)
    if motorPowerKw ~= nil then
        return motorPowerKw * 1.36, "motor"
    end

    local motorConfigIndex = math.max(
        tonumber(vehicle ~= nil and vehicle.configurations ~= nil and vehicle.configurations.motor) or 1,
        1
    )
    local storeItem = getVehicleStoreItem(vehicle)
    local storePower = getSelectedConfigurationValue(
        storeItem ~= nil and storeItem.specs ~= nil and storeItem.specs.power or nil,
        motorConfigIndex
    )
    if storePower ~= nil then
        return storePower, "store"
    end

    return nil, "massFallback"
end

local function getNumericStoreMassTons(weight)
    local storeWeight = getSelectedConfigurationValue(weight, 1)
    if storeWeight ~= nil then
        return storeWeight > 100 and storeWeight / 1000 or storeWeight
    end
end

local function resolveOwnMassTons(vehicle)
    local storeItem = getVehicleStoreItem(vehicle)
    local storeMass = getNumericStoreMassTons(storeItem ~= nil and storeItem.specs ~= nil and storeItem.specs.weight or nil)
    if storeMass ~= nil then return storeMass end

    local massTons = sanitizePositiveNumber(
        vehicle ~= nil and vehicle.getTotalMass ~= nil and vehicle:getTotalMass(true) or nil
    )
    return massTons or 1.0
end

local function containsAny(value, fragments)
    local normalized = string.lower(tostring(value or ""))
    for _, fragment in ipairs(fragments) do
        if string.find(normalized, fragment, 1, true) ~= nil then
            return true
        end
    end
    return false
end

local function hasStoreCategory(capabilities, fragments)
    for _, categoryName in ipairs(capabilities ~= nil and capabilities.storeCategories or {}) do
        if containsAny(categoryName, fragments) then
            return true
        end
    end
    return false
end

-- Returns the family and why it was chosen (shown in the debug panel).
local function resolveFluidCapacityFamily(vehicle, horsepower, massTons)
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle) or {}
    local vehicleType = capabilities.resolvedVehicleType or capabilities.baseVehicleType or ""
    local family, reason = M.resolveFamilyWithReason(vehicle, capabilities, vehicleType, horsepower, massTons)
    return family, reason
end

-- The own tool coupling (wheel loader, telehandler, skid steer) wins over the
-- XML vehicle type: mod loaders are often declared as "tractor".
function M.resolveFamilyWithReason(vehicle, capabilities, vehicleType, horsepower, massTons)
    if vehicleType == "truck" or containsAny(vehicleType, {"truck", "lorry"})
        or hasStoreCategory(capabilities, {"trucks"}) then
        return "truck", "vehicle type or store category"
    end
    if containsAny(vehicleType, {"car", "pickup", "motorbike", "motorcycle"}) then
        return "light", "vehicle type"
    end
    local coupling = ADS_Hydraulic ~= nil and ADS_Hydraulic.getBoomCoupling ~= nil
        and ADS_Hydraulic.getBoomCoupling(vehicle) or false
    if coupling == "telehandler" then return "telehandler", "tool coupling telehandler" end
    if coupling == "skidSteer" then return "skidSteer", "tool coupling skidSteer" end
    if coupling == "wheelLoader" then
        return massTons < 8 and "compactLoader" or "loader", "tool coupling wheelLoader"
    end
    local family = M.resolveFamilyByType(capabilities, vehicleType, horsepower, massTons)
    return family, family == "agricultural" and "default (no matching type)" or "vehicle type or store category"
end

function M.resolveFamilyByType(capabilities, vehicleType, horsepower, massTons)

    if vehicleType == "truck" or containsAny(vehicleType, {"truck", "lorry"})
        or hasStoreCategory(capabilities, {"trucks"}) then
        return "truck"
    end
    if containsAny(vehicleType, {"car", "pickup", "motorbike", "motorcycle"}) then
        return "light"
    end
    if containsAny(vehicleType, {"telehandler", "tele_handler", "teleloader"})
        or hasStoreCategory(capabilities, {"teleload", "telehandler"}) then
        return "telehandler"
    end
    if containsAny(vehicleType, {"skidsteer", "skid_steer"})
        or hasStoreCategory(capabilities, {"skidsteer"}) then
        return "skidSteer"
    end
    if containsAny(vehicleType, {"loader", "excavator", "forwarder", "feller", "woodharvester"})
        or hasStoreCategory(capabilities, {"wheelloader", "frontloadervehicle", "forestryforwarder", "forestryexcavator"}) then
        return massTons < 8 and "compactLoader" or "loader"
    end
    if containsAny(vehicleType, {"combine", "harvester", "balerdrivable", "selfpropelledmower", "woodcrusher"})
        or capabilities.harvestProfile ~= nil or capabilities.hasHarvestProcessingSystem == true
        or hasStoreCategory(capabilities, {"harvester", "combine", "forageharvester", "cottonharvester"}) then
        return "harvester"
    end
    if containsAny(vehicleType, {"tractor"}) then
        local isHeavy = horsepower >= 350 or massTons >= 14
            or (capabilities.hasCrawlerTracks == true and (horsepower >= 250 or massTons >= 10))
        return isHeavy and "heavyTractor" or "tractor"
    end

    return "agricultural"
end

local function resolveFallbackHorsepower(family, massTons)
    local hpPerTon = {
        light = 70,
        truck = 35,
        tractor = 22,
        heavyTractor = 22,
        harvester = 22,
        compactLoader = 18,
        skidSteer = 24,
        telehandler = 15,
        loader = 14,
        agricultural = 20
    }
    return math.max(massTons * (hpPerTon[family] or 20), 20)
end

local function adaptiveRoundCapacity(value)
    local step = 10
    if value < 50 then
        step = 0.5
    elseif value < 150 then
        step = 1
    elseif value < 300 then
        step = 5
    end
    return math.floor(value / step + 0.5) * step
end

local function finalizeCalculatedCapacity(value, limits)
    return adaptiveRoundCapacity(math.clamp(value, limits[1], limits[2]))
end

local function finalizeOverrideCapacity(value)
    local capacity = sanitizePositiveNumber(value)
    if capacity == nil then
        return nil
    end
    return math.floor(math.clamp(capacity, 0.1, 2000) * 10 + 0.5) / 10
end

local function getFluidCapacityOverrides(vehicle)
    local xmlFile = vehicle ~= nil and vehicle.xmlFile or nil
    if xmlFile == nil or xmlFile.getValue == nil then
        return {}
    end

    local key = M.FLUID_CAPACITY_XML_KEY
    return {
        motorOilLiters = finalizeOverrideCapacity(xmlFile:getValue(key .. "#motorOil")),
        transmissionHydraulicOilLiters = finalizeOverrideCapacity(
            xmlFile:getValue(key .. "#transmissionHydraulicOil")
        ),
        hydraulicOilLiters = finalizeOverrideCapacity(xmlFile:getValue(key .. "#hydraulicOil")),
        coolantLiters = finalizeOverrideCapacity(xmlFile:getValue(key .. "#coolant"))
    }
end

-- Tank of separate work hydraulics; 0 for a shared circuit or no hydraulics.
-- The circuit rule of ADS_Hydraulic.hasSeparateCircuit, with the family passed
-- in because the profile is still resolving it; the pump component is checked
-- there at runtime, as components may not be resolved yet.
local function calculateHydraulicOilCapacity(vehicle, family, massTons, combinedCapacity)
    if ADS_Hydraulic == nil or ADS_Hydraulic.resolveSharedCircuit == nil
        or AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") ~= true then
        return 0
    end
    if ADS_Hydraulic.resolveSharedCircuit(vehicle, family) == true then
        return 0
    end
    local liters
    if family == "truck" then
        local truck = M.TRUCK_HYDRAULIC_OIL
        liters = math.clamp(truck.BASE + truck.PER_TON * massTons, truck.MIN, truck.MAX)
    else
        liters = combinedCapacity * (M.HYDRAULIC_OIL_SHARES[family] or M.HYDRAULIC_OIL_SHARES.agricultural)
    end
    return finalizeCalculatedCapacity(liters, M.HYDRAULIC_OIL_LIMITS)
end

local function calculateRawFluidCapacities(family, horsepower, massTons, transmissionType)
    local motorOil = 0
    local transmissionHydraulicOil = 0
    local coolant = 0
    local transmissionFactor = M.TRANSMISSION_CAPACITY_FACTORS[transmissionType]
        or M.TRANSMISSION_CAPACITY_FACTORS.unknown

    if family == "light" then
        motorOil = 2.5 + horsepower * 0.012 + massTons * 0.15
        transmissionHydraulicOil = (4 + horsepower * 0.018 + massTons * 0.20) * transmissionFactor
        coolant = 5 + horsepower * 0.020 + massTons * 0.20
    elseif family == "truck" then
        motorOil = 12 + horsepower * 0.050 + massTons * 0.10
        transmissionHydraulicOil = (8 + horsepower * 0.035 + massTons * 0.25) * transmissionFactor
        coolant = 18 + horsepower * 0.040 + massTons * 0.15
            + math.max(horsepower - 550, 0) * 0.080
    elseif family == "tractor" then
        motorOil = 2 + horsepower * 0.090 + massTons * 0.10
            + math.max(horsepower - 130, 0) * 0.045
            - math.max(80 - horsepower, 0) * 0.035
        transmissionHydraulicOil = (16 + horsepower * 0.160 + massTons * 3.0) * transmissionFactor
        coolant = 3 + horsepower * 0.110 + massTons * 0.20
            + math.max(math.min(horsepower - 100, 30), 0) * 0.060
            - math.max(70 - horsepower, 0) * 0.050
    elseif family == "heavyTractor" then
        motorOil = 8 + horsepower * 0.045 + massTons * 0.10
            + math.max(horsepower - 550, 0) * 0.100
        transmissionHydraulicOil = (50 + horsepower * 0.210 + massTons * 2.8) * transmissionFactor
        coolant = 6 + horsepower * 0.070 + massTons * 0.45
            + math.max(horsepower - 650, 0) * 0.180
    elseif family == "harvester" then
        motorOil = 5 + horsepower * 0.060 + massTons * 0.10
            + math.max(horsepower - 400, 0) * 0.040
        transmissionHydraulicOil = (15 + horsepower * 0.090 + massTons * 1.8) * transmissionFactor
        coolant = 12 + horsepower * 0.110 + massTons * 0.15
    elseif family == "compactLoader" then
        motorOil = 4 + horsepower * 0.040 + massTons * 0.25
        transmissionHydraulicOil = 18 + horsepower * 0.080 + massTons * 4.0
        coolant = 4 + horsepower * 0.050 + massTons * 0.70
    elseif family == "skidSteer" then
        motorOil = 4 + horsepower * 0.040 + massTons * 0.25
        transmissionHydraulicOil = 12 + horsepower * 0.080 + massTons * 2.0
        coolant = 5 + horsepower * 0.060 + massTons * 0.80
    elseif family == "telehandler" then
        motorOil = 4 + horsepower * 0.045 + massTons * 0.25
        transmissionHydraulicOil = 30 + horsepower * 0.100 + massTons * 8.5
        coolant = 6 + horsepower * 0.070 + massTons * 0.70
    elseif family == "loader" then
        motorOil = 4 + horsepower * 0.040 + massTons * 0.25
            + math.max(massTons - 20, 0) * 0.45
            - math.max(massTons - 50, 0) * 0.30
        transmissionHydraulicOil = 25 + horsepower * 0.100 + massTons * 5.5
            - math.max(massTons - 50, 0) * 1.20
        coolant = 35 + horsepower * 0.040 + massTons * 0.30
            + math.max(massTons - 50, 0) * 3.5
    else
        motorOil = 4 + horsepower * 0.080 + massTons * 0.15
        transmissionHydraulicOil = (18 + horsepower * 0.130 + massTons * 3.5) * transmissionFactor
        coolant = 7 + horsepower * 0.090 + massTons * 0.30
    end

    return motorOil, transmissionHydraulicOil, coolant
end

-- ==========================================================
--                    RELIABILITY PROFILE
-- ==========================================================

local function resolveBrandReliability(vehicle, storeItem, context)
    local year = 2005
    local brandName = 'LIZARD'
    local name = 'LIZARD'

    if vehicle ~= nil then
        name = vehicle:getName()
        local brand = g_brandManager:getBrandByIndex(vehicle:getBrand())
        if not brand then
            return 1.0, 1.0, "default"
        end

        local newYear = getStoreItemYear(getVehicleStoreItem(vehicle))
        if newYear ~= nil then
            year = newYear
        end
        brandName = brand.name

    elseif storeItem ~= nil then
        name = storeItem.name
        brandName = storeItem.brandNameRaw
        local newYear = getStoreItemYear(storeItem)
        if newYear ~= nil then
            year = newYear
        end
    end

    local declaredYear = M.getCatalogValue(context or vehicle, "year")
    if declaredYear ~= nil then year = declaredYear end
    local yearFactor = 0
    if year < ADS_Config.VEHICLE_PROFILE.RELIABILITY_YEAR_FACTOR_THRESHOLD then
        yearFactor = math.max(ADS_Config.VEHICLE_PROFILE.RELIABILITY_YEAR_FACTOR_THRESHOLD - year, 0)
            * ADS_Config.VEHICLE_PROFILE.RELIABILITY_YEAR_FACTOR
    end

    local modelData = ADS_Config.VEHICLE_PROFILE.BRANDS[name]

    if modelData ~= nil then
        return modelData[1], modelData[2], "config:model"
    end

    local brandData = ADS_Config.VEHICLE_PROFILE.BRANDS[brandName]

    if brandData ~= nil then
        return brandData[1], brandData[2] + yearFactor, "config:brand"
    else
        return 1.0, 1.0, "default"
    end
end

function M.getBrandReliability(vehicle, storeItem)
    local context = vehicle
    if context == nil and storeItem ~= nil then
        context = {configFileName = storeItem.xmlFilename, spec_AdvancedDamageSystem = {}}
    end
    local reliability = M.getCatalogValue(context, "reliability")
    local maintainability = M.getCatalogValue(context, "maintainability")
    local fallbackReliability, fallbackMaintainability, fallbackSource
    if reliability == nil or maintainability == nil then
        fallbackReliability, fallbackMaintainability, fallbackSource = resolveBrandReliability(vehicle, storeItem, context)
    end
    reliability = M.resolveFeature(context, "reliability", fallbackReliability, fallbackSource)
    maintainability = M.resolveFeature(context, "maintainability", fallbackMaintainability, fallbackSource)
    return reliability, maintainability
end

-- ==========================================================
--                       TRANSMISSION
-- ==========================================================

function M.getTransmissionNameFromXML(vehicle)
    if vehicle == nil then
        return nil
    end

    local profile = getProfile(vehicle)
    if profile ~= nil and profile.isTransmissionNameResolved then
        return profile.transmissionName
    end

    local motorConfigIndex = 1
    if vehicle.configurations ~= nil and vehicle.configurations.motor ~= nil then
        motorConfigIndex = math.max(tonumber(vehicle.configurations.motor) or 1, 1)
    end

    local name = nil
    local storeItem = getVehicleStoreItem(vehicle)
    if storeItem ~= nil and storeItem.specs ~= nil and type(storeItem.specs.transmission) == "table" then
        name = storeItem.specs.transmission[motorConfigIndex] or storeItem.specs.transmission[1]
    end

    if name == nil and vehicle.xmlFile ~= nil and vehicle.xmlFile.getValue ~= nil and vehicle.xmlFile.hasProperty ~= nil then
        local key = string.format("vehicle.motorized.motorConfigurations.motorConfiguration(%d).transmission#name", motorConfigIndex - 1)
        if vehicle.xmlFile:hasProperty(key) then
            name = vehicle.xmlFile:getValue(key)
        end
    end

    if name ~= nil then
        name = tostring(name)
    end

    if profile ~= nil then
        profile.transmissionName = name
        profile.isTransmissionNameResolved = true
    end

    return name
end

-- Returns the untranslated "$l10n_..." reference, or nil for a literal name.
local function getTransmissionNameKey(vehicle)
    local xmlFile = vehicle.xmlFile
    if xmlFile == nil or xmlFile.getString == nil then
        return nil
    end

    local path = "vehicle.motorized.motorConfigurations.motorConfiguration(%d).transmission#name"
    local motorConfigIndex = math.max(tonumber(vehicle.configurations ~= nil and vehicle.configurations.motor) or 1, 1)
    local name = xmlFile:getString(string.format(path, motorConfigIndex - 1)) or xmlFile:getString(string.format(path, 0))
    return name ~= nil and string.sub(name, 1, 6) == "$l10n_" and name or nil
end

local function classifyTransmission(name)
    if name == nil then
        return nil
    end

    local function has(word)
        return string.find(name, word, 1, true) ~= nil
    end
    name = string.lower(tostring(name))
    if has("powershift") or has("power shift") then
        return has("manual") and "MANUAL_POWERSHIFT" or "POWERSHIFT"
    elseif has("variable") or has("cvt") then
        return "VARIABLE"
    elseif has("auto") then
        return "AUTOMATIC"
    elseif has("manual") then
        return "MANUAL"
    end
    return nil
end

function M.getTransmissionType(vehicle)
    local transmissionTypes = AdvancedDamageSystem.TRANSMISSION_TYPES
    if vehicle == nil or vehicle.getMotor == nil then
        return transmissionTypes.UNKNOWN
    end

    local profile = getProfile(vehicle)
    if profile ~= nil and profile.transmissionType ~= nil then
        return profile.transmissionType
    end

    local declared, declaredSource = M.getCatalogValue(vehicle, "transmission.type")
    local motor = vehicle:getMotor()
    if motor == nil then
        return cacheTransmissionType(vehicle, transmissionTypes.UNKNOWN, "constraint:noMotor")
    end
    if declared ~= nil then
        return cacheTransmissionType(vehicle, declared, declaredSource)
    end

    -- Shop names are translated, their l10n keys are not. The key also keeps
    -- the type identical on a server and clients using different languages.
    local source = "heuristic:transmissionKey"
    local kind = classifyTransmission(getTransmissionNameKey(vehicle))
    if kind == nil then
        source = "heuristic:transmissionName"
        kind = classifyTransmission(M.getTransmissionNameFromXML(vehicle))
    end
    if kind ~= nil then
        return cacheTransmissionType(vehicle, transmissionTypes[kind], source)
    end

    if motor.gearType == VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT
        or motor.groupType == VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT then
        if motor.forwardGears ~= nil or motor.backwardGears ~= nil then
            return cacheTransmissionType(vehicle, transmissionTypes.MANUAL_POWERSHIFT, "game:gearType")
        end

        return cacheTransmissionType(vehicle, transmissionTypes.POWERSHIFT, "game:gearType")
    end

    if AdvancedDamageSystem.hasCVTTransmission(vehicle) then
        return cacheTransmissionType(vehicle, transmissionTypes.VARIABLE, "game:gearRatio")
    end

    if motor.forwardGears ~= nil or motor.backwardGears ~= nil then
        return cacheTransmissionType(vehicle, transmissionTypes.MANUAL, "game:gears")
    end

    return cacheTransmissionType(vehicle, transmissionTypes.UNKNOWN, "default")
end

function M.getThermostatType(vehicle)
    local profile = getProfile(vehicle)
    if profile ~= nil and profile.thermostatType ~= nil then return profile.thermostatType end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local year = tonumber(spec ~= nil and spec.year) or 2000
    year = math.clamp(year, 1900, 2200)
    local fallback = year < ADS_Config.THERMAL.ENGINE.THERMOSTAT_TYPE_YEAR_DIVIDER and "mechanical" or "electronic"
    local value = M.resolveFeature(vehicle, "cooling.thermostatType", fallback, "heuristic:year")
    if profile ~= nil then profile.thermostatType = value end
    return value
end

-- Cooling fan drive: "direct" (always engaged), "thermostatic" (bimetallic
-- viscous clutch) or "electronic" (ECU-controlled viscous clutch).
function M.getCoolingFanDrive(vehicle)
    local profile = getProfile(vehicle)
    if profile ~= nil and profile.coolingFanDrive ~= nil then return profile.coolingFanDrive end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local year = math.clamp(tonumber(spec ~= nil and spec.year) or 2000, 1900, 2200)
    local fallback = "electronic"
    if year < ADS_Config.THERMAL.FAN.THERMOSTATIC_MIN_YEAR then
        fallback = "direct"
    elseif year < ADS_Config.THERMAL.ENGINE.THERMOSTAT_TYPE_YEAR_DIVIDER then
        fallback = "thermostatic"
    end
    local value = M.resolveFeature(vehicle, "cooling.fanDrive", fallback, "heuristic:year")
    if profile ~= nil then profile.coolingFanDrive = value end
    return value
end

function M.resolveElectronicEngineControl(vehicle, fallback, source)
    local profile = getProfile(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capabilities = spec ~= nil and spec.adsVehicleCapabilities or nil
    local available = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() ~= nil
        and (capabilities == nil or capabilities.isElectricVehicle ~= true)
    local value = resolveHardwareFeature(vehicle, "engine.electronicControl", fallback, source, available)
    if profile ~= nil then profile.electronicEngineControl = value end
    return value
end

-- The default leaves filtration off. Only a documented model, its XML or
-- a player setting can enable it, regardless of model year and DEF usage.
function M.getHasDieselParticulateFilter(vehicle)
    return M.resolveFeature(vehicle, "engine.dieselParticulateFilter", false, "default")
end

function M.getHasElectronicEngineControl(vehicle)
    -- The component owner keeps its existing year/legacy-override rule. Resolve
    -- through that rule so there is one fallback and live overrides stay live.
    if ADS_Components ~= nil and ADS_Components.isApplicable ~= nil then
        return ADS_Components.isApplicable(vehicle, ADS_Components.APPLICABILITY.ELECTRONIC_ENGINE_CONTROL)
    end
    return nil
end

-- Resolve at the start of an attempt so late-loaded fuel consumers and model
-- setup changes are visible. Rail inference also requires a known model year.
function M.getDieselInjectionType(vehicle)
    local profile = getProfile(vehicle)
    local features = profile and profile.featureValues
    local fuelType = features and features["engine.fuelType"]
    if fuelType == nil or fuelType == "unknown" then
        fuelType = M.getEngineFuelType(vehicle)
    end
    if fuelType ~= "diesel" then return nil end

    if profile ~= nil and (profile.catalogResolved or vehicle.configFileName ~= nil or vehicle.xmlFile ~= nil) then
        local injectionType, source = M.getCatalogValue(vehicle, "engine.injectionType")
        if injectionType ~= nil then return injectionType, source, false end
    end

    local electronicControl = profile and profile.electronicEngineControl
    if electronicControl == nil then electronicControl = M.getHasElectronicEngineControl(vehicle) end
    if electronicControl ~= true then
        return "mechanical", "heuristic:engineControl", true
    end

    local year = profile ~= nil and profile.isYearKnown == true and tonumber(profile.year) or nil
    if year ~= nil and year >= ADS_Config.COMPONENTS.HARD_START.FUEL.COMMON_RAIL_INFERENCE_MIN_YEAR then
        return "commonRail", "heuristic:yearAndEngineControl", true
    end
    return "electronic", "heuristic:engineControl", true
end

-- Only used to space compression strokes during a held start. No dependency
-- on the audio profile, which is absent on dedicated servers.
function M.getCrankingCylinderCount(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local profile = spec.vehicleProfile
    local declared = profile and profile.catalogValues and profile.catalogValues["engine.cylinders"]
    if declared then return declared end
    local cfg = ADS_Config.COMPONENTS.HARD_START.COMBUSTION
    local caps = spec.adsVehicleCapabilities
    local heavy = (profile and profile.machineSize == "L") or (caps and caps.resolvedVehicleType == "truck")
    return heavy and cfg.HEAVY_CYLINDERS or cfg.CYLINDERS
end

-- Dedicated servers load the dashboard declarations, but never instantiate
-- the visual instruments. Count one supply for a set of screens, not one
-- per digit or shared display. Re-evaluate only on profile rebuild.
function M.isCabScreenNode(node)
    local name = string.lower(node or "")
    return name:find("display", 1, true) ~= nil or name:find("screen", 1, true) ~= nil
        or name:find("terminal", 1, true) ~= nil or name:find("monitor", 1, true) ~= nil
end

local function usesDisplayCompound(vehicle, xml, key)
    -- Same selection as Dashboard:loadDashboardCompoundFromXML. Optional
    -- content inside a fitted screen does not add another electrical load.
    for _, dependency in xml:iterator(key .. ".configurationDependency") do
        if xml:getValue(dependency .. "#useCompound", false) then
            local name = xml:getValue(dependency .. "#configName")
            local index = xml:getValue(dependency .. "#configIndex")
            if name ~= nil and index ~= nil and (vehicle.configurations or {})[name] ~= index then return false end
        end
    end
    return true
end

local function hasCabScreenDeclaration(vehicle)
    local xml = vehicle.xmlFile
    if vehicle.spec_dashboard == nil or xml == nil or xml.iterator == nil then return false end
    for _, key in xml:iterator("vehicle.dashboard.compounds.compound") do
        if (M.isCabScreenNode(xml:getString(key .. "#linkNode")) or M.isCabScreenNode(xml:getString(key .. "#filename")))
            and usesDisplayCompound(vehicle, xml, key) then
            return true
        end
    end
    for _, key in xml:iterator("vehicle.dashboard.default.dashboard") do
        local kind = xml:getString(key .. "#displayType")
        if (kind == "VISIBILITY" or kind == "EMITTER" or kind == "TEXT") and M.isCabScreenNode(xml:getString(key .. "#node")) then
            return true
        end
    end
    return false
end

function M.getHasCabTerminal(vehicle)
    local profile = getProfile(vehicle)
    if profile == nil then return false end
    if profile.hasCabTerminal == nil then
        local detected = hasCabScreenDeclaration(vehicle)
        profile.hasCabTerminal = M.resolveFeature(vehicle, "equipment.hasCabTerminal", detected,
            detected and "xml:dashboard" or "default")
    end
    return profile.hasCabTerminal
end

function M.getHasAirCompressor(vehicle)
    local hoses = vehicle ~= nil and vehicle.spec_connectionHoses or nil
    local targets = hoses ~= nil and hoses.targetNodesByType or nil
    local supply = targets ~= nil and targets.airDoubleRed or nil
    local estimated = supply ~= nil and #supply > 0
        and vehicle.getMotor ~= nil and vehicle:getMotor() ~= nil
    return M.resolveFeature(vehicle, "equipment.hasAirCompressor", estimated,
        estimated and "heuristic:airDoubleRed" or "default")
end

-- Large self-propelled harvesting machines share a service-hose workflow.
-- Per-fluid catalog and model setup declarations override the class default.
function M.getHasDrainHose(vehicle, key)
    if key ~= "motorOil" and key ~= "coolant" and key ~= "hydraulicOil"
        and key ~= "transmissionHydraulicOil" and key ~= "gearOil" then return false end
    if vehicle == nil or vehicle.isDeleted then return false end
    local header = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil
    local profile = vehicle.spec_mower and ADS_Mowers and ADS_Mowers.getProfile(vehicle)
    if profile and (key == "gearOil" or (key == "hydraulicOil" and profile.hasOwnHydraulicDrive)) then
        return M.getCatalogValue(vehicle, "servicePoints." .. key .. "Hose") == true
    end
    if header then
        if key ~= "gearOil" and key ~= "hydraulicOil" then return false end
    elseif key == "gearOil" or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end
    local declared = M.getCatalogValue(vehicle, "servicePoints." .. key .. "Hose")
    if declared ~= nil then return declared == true end
    if header or vehicle.spec_motorized == nil then return false end
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle) or {}
    local harvest = capabilities.harvestProfile
    local mower = capabilities.resolvedVehicleType == "selfPropelledMower"
        or capabilities.baseVehicleType == "selfPropelledMower"
        or (vehicle.spec_mower ~= nil and vehicle.spec_enterable ~= nil
            and AdvancedDamageSystem.hasStoreCategory(capabilities, "mowers"))
    if not ((harvest ~= nil and harvest.id ~= "vine") or mower) then return false end
    -- A separate transmission keeps its own drain. Shared UTTO services the
    -- hydraulic reservoir through the same hose as the common oil circuit.
    return key ~= "transmissionHydraulicOil" or ADS_Hydraulic.resolveSharedCircuit(vehicle) == true
end

M.SERVICE_AIR_KIT_STATE_ID = "SERVICE_AIR_KIT"

--- Compressed air the shop blow gun can connect to: factory onboard air
--- (getHasAirCompressor) or the workshop's service air kit (SERVICE_AIR_KIT).
function M.hasServiceAir(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.spec_AdvancedDamageSystem == nil then return false end
    if vehicle.hasBreakdown ~= nil and vehicle:hasBreakdown(M.SERVICE_AIR_KIT_STATE_ID) == true then return true end
    if vehicle.hasBreakdown ~= nil and vehicle:hasBreakdown("SERVICE_AIR_OUTLET_DISABLED") then return false end
    return M.getHasAirCompressor(vehicle) == true
end

M.ENGINE_BLOCK_HEATER_STATE_ID = "ENGINE_BLOCK_HEATER"

--- Installed workshop equipment, independent of mains connection and feature availability.
function M.hasEngineBlockHeater(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and vehicle.spec_AdvancedDamageSystem ~= nil
        and vehicle.hasBreakdown ~= nil and vehicle:hasBreakdown(M.ENGINE_BLOCK_HEATER_STATE_ID) == true
end

-- ==========================================================
--                    FLUID CAPACITY PROFILE
-- ==========================================================

function M.registerXMLPaths(schema)
    for path, rule in pairs(FEATURE_RULES) do
        local key = getEquipmentXmlKey(path, false)
        local mowerKey = getEquipmentXmlKey(path, true)
        if key ~= nil or mowerKey ~= nil then
            local valueType = rule.kind == "boolean" and XMLValueType.BOOL
                or rule.kind == "number" and (rule.integer and XMLValueType.INT or XMLValueType.FLOAT)
                or XMLValueType.STRING
            if key then schema:register(valueType, key, "ADS header construction override for " .. path) end
            if mowerKey then schema:register(valueType, mowerKey, "ADS mower construction override for " .. path) end
        end
    end
    schema:register(XMLValueType.NODE_INDEX, M.RADIATOR_FAN_DUST_XML_KEY .. "(?)#node",
        "Cooling reference node; a prepared particle emitter is placed nearby")
    schema:register(XMLValueType.VECTOR_3, M.RADIATOR_FAN_DUST_XML_KEY .. "(?)#offset", "Exact outlet position relative to the reference node [m]")
    schema:register(XMLValueType.VECTOR_3, M.RADIATOR_FAN_DUST_XML_KEY .. "(?)#direction", "Outward flow direction in the outlet parent's space")
    schema:register(XMLValueType.VECTOR_3, M.RADIATOR_FAN_DUST_XML_KEY .. "(?)#scale", "Prepared emitter dimensions")
    local key = M.FLUID_CAPACITY_XML_KEY
    schema:register(XMLValueType.FLOAT, key .. "#motorOil", "Motor oil service-fill capacity in litres")
    schema:register(
        XMLValueType.FLOAT,
        key .. "#transmissionHydraulicOil",
        "Transmission service-fill capacity in litres, including shared work hydraulics"
    )
    schema:register(XMLValueType.FLOAT, key .. "#hydraulicOil",
        "Separate work hydraulics tank service-fill capacity in litres")
    schema:register(XMLValueType.FLOAT, key .. "#coolant", "Cooling-system capacity in litres")
    schema:register(
        XMLValueType.BOOL,
        M.TURBOCHARGER_XML_KEY,
        "Force turbocharger applicability: true installs the component, false removes it"
    )
    schema:register(XMLValueType.BOOL, M.DPF_XML_KEY, "Diesel particulate filter fitted to the exhaust")
    schema:register(XMLValueType.BOOL, M.FUEL_SHUTOFF_XML_KEY,
        "Mechanical diesel pump requires an energized fuel shutoff solenoid to inject")
    schema:register(XMLValueType.STRING, M.DIESEL_INJECTION_TYPE_XML_KEY,
        "Diesel injection system: mechanical, electronic or commonRail")
    schema:register(XMLValueType.BOOL, M.COTTON_SPINDLE_XML_KEY,
        "Confirm spindle picking apparatus on a custom cotton harvester")
    schema:register(XMLValueType.BOOL, M.HARVEST_CONVEYOR_XML_KEY,
        "Confirm the main crop unloading conveyor without the ConveyorBelt specialization")
    schema:register(XMLValueType.STRING, M.HARVEST_XML_KEY .. "#id", "Declare harvester purpose")
    schema:register(XMLValueType.STRING, M.HARVEST_XML_KEY .. "#unloading", "Declare the main crop unloading mechanism")
    schema:register(XMLValueType.BOOL, M.HARVEST_XML_KEY .. "#hasHarvestDrive", "Declare the switched harvesting drive")
    for _, componentId in ipairs(HARVEST_INSPECTION_COMPONENTS) do
        schema:register(
            XMLValueType.BOOL,
            M.HARVEST_INSPECTION_XML_KEY .. "#" .. componentId,
            "Visible through routine service access without dismantling; false suppresses the pre-shift finding"
        )
    end
    for _, consumableKey in ipairs(M.GRADED_CONSUMABLES) do
        schema:register(
            XMLValueType.STRING,
            M.CONSUMABLE_GRADE_XML_KEY .. "#" .. consumableKey,
            "Size grade (S, M or L) of the " .. consumableKey .. " part"
        )
    end
end

-- Capacities are sized from the mass at load, which every peer shares. The
-- live mass follows fuel and cargo, so a later re-resolution on one peer
-- (the Vehicle Setup window) would change its tanks and workshop prices.
local function resolveCapacityMassTons(vehicle, spec)
    if spec.capacityMassTons == nil then
        spec.capacityMassTons = resolveOwnMassTons(vehicle)
    end
    return spec.capacityMassTons
end

function M.resolveFluidCapacities(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local profile = getProfile(vehicle)
    if spec == nil or profile == nil then
        return nil
    end

    local massTons = math.clamp(resolveCapacityMassTons(vehicle, spec), 0.1, 250)
    local horsepower, horsepowerSource = resolveHorsepower(vehicle)
    local provisionalHorsepower = horsepower or math.max(massTons * 20, 20)
    local family = resolveFluidCapacityFamily(vehicle, provisionalHorsepower, massTons)
    if horsepower == nil then
        horsepower = resolveFallbackHorsepower(family, massTons)
    end
    horsepower = math.clamp(horsepower, 1, 2500)

    -- Re-evaluate after the family-specific power fallback; this matters for a
    -- malformed heavy vehicle whose motor does not expose peakMotorPower.
    local familyReason
    family, familyReason = resolveFluidCapacityFamily(vehicle, horsepower, massTons)
    local transmissionType = M.getTransmissionType(vehicle)
    local motorOil, transmissionHydraulicOil, coolant = calculateRawFluidCapacities(
        family,
        horsepower,
        massTons,
        transmissionType
    )
    local limits = M.FLUID_CAPACITY_LIMITS[family] or M.FLUID_CAPACITY_LIMITS.agricultural
    local overrides = getFluidCapacityOverrides(vehicle)
    local isElectric = AdvancedDamageSystem.getIsElectricVehicle(vehicle)

    local calculatedCapacities = {
        motorOilLiters = isElectric and 0
            or finalizeCalculatedCapacity(motorOil, limits.motorOil),
        transmissionHydraulicOilLiters = finalizeCalculatedCapacity(
            transmissionHydraulicOil,
            limits.transmissionHydraulicOil
        ),
        coolantLiters = isElectric and 0
            or finalizeCalculatedCapacity(coolant, limits.coolant)
    }
    calculatedCapacities.hydraulicOilLiters = calculateHydraulicOilCapacity(
        vehicle, family, massTons, calculatedCapacities.transmissionHydraulicOilLiters)
    -- With separate hydraulics the combined estimate splits: the rest is the
    -- transmission UTTO. Truck estimates never contained the tipping hydraulics.
    if calculatedCapacities.hydraulicOilLiters > 0 and family ~= "truck" then
        calculatedCapacities.transmissionHydraulicOilLiters = finalizeCalculatedCapacity(
            calculatedCapacities.transmissionHydraulicOilLiters - calculatedCapacities.hydraulicOilLiters,
            {1, 2000}
        )
    end

    spec.fluidCapacities = {
        motorOilLiters = overrides.motorOilLiters or calculatedCapacities.motorOilLiters,
        transmissionHydraulicOilLiters = overrides.transmissionHydraulicOilLiters
            or calculatedCapacities.transmissionHydraulicOilLiters,
        hydraulicOilLiters = overrides.hydraulicOilLiters or calculatedCapacities.hydraulicOilLiters,
        coolantLiters = overrides.coolantLiters or calculatedCapacities.coolantLiters
    }
    local capacitySources = {}
    for _, key in ipairs({"motorOilLiters", "transmissionHydraulicOilLiters", "hydraulicOilLiters", "coolantLiters"}) do
        local value, source = M.resolveFeature(vehicle, "fluidCapacities." .. key,
            spec.fluidCapacities[key], overrides[key] ~= nil and "xml" or "calculated")
        if isElectric and (key == "motorOilLiters" or key == "coolantLiters") and source:sub(1, 8) == "catalog:" then
            M.addProfileWarning(vehicle, "combustion fluid capacity ignored on electric vehicle: " .. key)
            value, source = calculatedCapacities[key], "constraint:electric"
            profile.featureValues["fluidCapacities." .. key], profile.featureSources["fluidCapacities." .. key] = value, source
        end
        spec.fluidCapacities[key], capacitySources[key] = value, source
    end
    profile.fluidCapacities = spec.fluidCapacities
    profile.fluidCapacityCalculation = {
        family = family,
        familyReason = familyReason,
        horsepower = horsepower,
        horsepowerSource = horsepowerSource,
        ownMassTons = massTons,
        transmissionType = transmissionType,
        motorOilSource = capacitySources.motorOilLiters,
        transmissionHydraulicOilSource = capacitySources.transmissionHydraulicOilLiters,
        hydraulicOilSource = capacitySources.hydraulicOilLiters,
        coolantSource = capacitySources.coolantLiters
    }

    return spec.fluidCapacities
end

--- Size measure used by fluid capacities and load calculations. May include live fill.
function M.getOwnMassTons(vehicle)
    return resolveOwnMassTons(vehicle)
end

-- FS25 adds wheels to the defaultMass field only on the server.
-- getDefaultMass() sums configured bodies on both peers, including ballast.
local function resolveGreaseMassTons(vehicle)
    local mass = sanitizePositiveNumber(vehicle.getDefaultMass and vehicle:getDefaultMass())
    local defaultWheels
    if not mass then
        local item = getVehicleStoreItem(vehicle)
        local weight = item and item.specs and item.specs.weight
        if type(weight) ~= "table" then return getNumericStoreMassTons(weight) end

        -- Native component and wheel weights are in tonnes. Display weights
        -- describe the entire machine and must never have wheels added again.
        local configs = vehicle.configurations
        local index = configs and configs.component or 1
        mass = sanitizePositiveNumber(weight.configurations and weight.configurations[index])
            or sanitizePositiveNumber(weight.componentMass)
        if not mass then
            for _, entry in ipairs(weight.storeDataConfigs or {}) do
                if configs and configs[entry.name] == entry.index then
                    local total = sanitizePositiveNumber(entry.value)
                    if total then return total end
                end
            end
            local kg = sanitizePositiveNumber(weight.storeDataMin)
            return kg and kg / 1000 or getNumericStoreMassTons(weight)
        end
        defaultWheels = sanitizePositiveNumber(weight.wheelMassDefaultConfig)
    end

    local wheels = vehicle.spec_wheels and vehicle.spec_wheels.wheels
    if not wheels then return mass + (defaultWheels or 0) end
    for _, wheel in pairs(wheels) do
        mass = mass + (sanitizePositiveNumber(wheel.getMass and wheel:getMass()) or 0)
    end
    return mass
end

--- Stable sizing for grease only. Never sample live fill, even on first use.
function M.getGreaseMassTons(vehicle)
    if vehicle == nil then return nil end
    local profile = getProfile(vehicle)
    if profile and profile.greaseMassTons then return profile.greaseMassTons end

    local mass = resolveGreaseMassTons(vehicle)
    -- Configuration changes rebuild the profile. Native post-load changes
    -- can still add ballast after ADS onPostLoad, so defer caching until then.
    if profile and vehicle.finishedLoading ~= false then profile.greaseMassTons = mass end
    return mass or 1.0
end


-- Fluid capacity family (light, truck, tractor, heavyTractor, harvester,
-- compactLoader, skidSteer, telehandler, loader, agricultural); nil until
-- the capacities are resolved.
function M.getFluidCapacityFamily(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local profile = spec ~= nil and spec.vehicleProfile or nil
    local calculation = profile ~= nil and profile.fluidCapacityCalculation or nil
    return calculation ~= nil and calculation.family or nil
end

function M.getFluidCapacity(vehicle, fluidKey)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capacities = spec ~= nil and spec.fluidCapacities or nil
    if capacities == nil then
        return 0
    end

    local aliases = {
        motorOil = "motorOilLiters",
        transmissionHydraulicOil = "transmissionHydraulicOilLiters",
        hydraulicOil = "hydraulicOilLiters",
        coolant = "coolantLiters"
    }
    local capacityKey = aliases[fluidKey] or fluidKey
    return math.max(tonumber(capacities[capacityKey]) or 0, 0)
end

-- ==========================================================
--                  CONSUMABLE GRADE PROFILE
-- ==========================================================

-- The air filter and the battery are bought as fixed-size parts, so every
-- vehicle takes one size grade (S/M/L). The grade is derived only from static
-- vehicle data (XML, store item, vehicle type, engine power), so server and
-- clients resolve the same value and it needs no save or network state.

local function getConsumableGradeConfig()
    return ADS_Config.VEHICLE_PROFILE.CONSUMABLE_GRADES or {}
end

local function isGradedConsumable(consumableKey)
    for _, gradedKey in ipairs(M.GRADED_CONSUMABLES) do
        if gradedKey == consumableKey then
            return true
        end
    end
    return false
end

function M.normalizeConsumableGrade(grade)
    if grade == nil then
        return nil
    end
    local normalized = string.upper(tostring(grade))
    for _, knownGrade in ipairs(getConsumableGradeConfig().GRADES or {}) do
        if knownGrade == normalized then
            return normalized
        end
    end
    return nil
end

local function getDefaultConsumableGrade()
    return M.normalizeConsumableGrade(getConsumableGradeConfig().DEFAULT_GRADE) or "S"
end

local function getConsumableGradeOverride(vehicle, consumableKey)
    local xmlFile = vehicle ~= nil and vehicle.xmlFile or nil
    if xmlFile == nil or xmlFile.getValue == nil then
        return nil
    end
    return M.normalizeConsumableGrade(
        xmlFile:getValue(M.CONSUMABLE_GRADE_XML_KEY .. "#" .. consumableKey)
    )
end

local function resolveGradeFromStoreCategories(capabilities, config)
    local gradeByCategory = {}
    for categoryName, grade in pairs(config.STORE_CATEGORIES or {}) do
        gradeByCategory[string.upper(categoryName)] = grade
    end
    for _, categoryName in ipairs(capabilities.storeCategories or {}) do
        local grade = M.normalizeConsumableGrade(gradeByCategory[string.upper(categoryName)])
        if grade ~= nil then
            return grade
        end
    end
    return nil
end

local function resolveTractorGradeByPower(vehicle, config)
    local horsepower = resolveHorsepower(vehicle)
    if horsepower == nil then
        return nil
    end
    if horsepower >= (tonumber(config.TRACTOR_L_MIN_HP) or math.huge) then
        return "L"
    elseif horsepower >= (tonumber(config.TRACTOR_M_MIN_HP) or math.huge) then
        return "M"
    end
    return "S"
end

---Resolves the size grade shared by the vehicle's graded consumables.
-- @return string grade
-- @return string detection source, reported by diagnostics
local function resolveVehicleConsumableGrade(vehicle)
    local config = getConsumableGradeConfig()
    local capabilities = AdvancedDamageSystem.getVehicleCapabilities(vehicle) or {}

    local grade = resolveGradeFromStoreCategories(capabilities, config)
    if grade ~= nil then
        return grade, "storeCategory"
    end

    local resolvedType = capabilities.resolvedVehicleType
    local baseType = capabilities.baseVehicleType
    local vehicleTypes = config.VEHICLE_TYPES or {}
    grade = M.normalizeConsumableGrade(vehicleTypes[resolvedType] or vehicleTypes[baseType])
    if grade ~= nil then
        return grade, "vehicleType"
    end

    local tractorTypes = config.TRACTOR_TYPES or {}
    if tractorTypes[resolvedType] == true or tractorTypes[baseType] == true then
        grade = resolveTractorGradeByPower(vehicle, config)
        if grade ~= nil then
            return grade, "tractorPower"
        end
    end

    return getDefaultConsumableGrade(), "default"
end

function M.getBatteryGradeCapacityAh(grade)
    local electricalConfig = ADS_Config.ELECTRICAL or {}
    local capacities = electricalConfig.BATTERY_GRADE_CAPACITY_AH or {}
    return sanitizePositiveNumber(capacities[M.normalizeConsumableGrade(grade) or ""])
        or sanitizePositiveNumber(electricalConfig.BATTERY_NOMINAL_CAPACITY)
        or 1
end

function M.resolveConsumableGrades(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local profile = getProfile(vehicle)
    if spec == nil or profile == nil then
        return nil
    end

    local vehicleGrade, gradeSource = resolveVehicleConsumableGrade(vehicle)
    profile.machineSize = gradeSource ~= "default" and vehicleGrade or nil
    local grades = {}
    local sources = {}
    for _, consumableKey in ipairs(M.GRADED_CONSUMABLES) do
        local override = getConsumableGradeOverride(vehicle, consumableKey)
        grades[consumableKey], sources[consumableKey] = M.resolveFeature(vehicle, "consumableGrades." .. consumableKey,
            override or vehicleGrade, override ~= nil and "xml" or gradeSource)
    end

    spec.consumableGrades = grades
    -- The electrical model owns the battery state; the profile only supplies
    -- the nominal capacity of the grade the vehicle is built for.
    spec.batteryCapacityAh = M.getBatteryGradeCapacityAh(grades.battery)
    profile.consumableGrades = grades
    profile.consumableGradeSources = sources

    return grades
end

-- Called when loading audio or applying a model change. Store categories
-- already resolve custom road vehicle types and tractors with a mod category.
function M.getStarterSoundProfile(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local caps, profile = spec.adsVehicleCapabilities, spec.vehicleProfile
    if not caps or not profile or caps.isElectricVehicle or M.getEngineFuelType(vehicle) ~= "diesel" then return nil, 0 end
    local voices = ADS_Config.COMPONENTS.HARD_START.SOUND.PROFILES
    local kind = caps.resolvedVehicleType
    local voice = voices.MECHANICAL
    if profile.electronicEngineControl then
        if kind == "truck" then return voices.TRUCK, 0 end
        if kind == "car" or kind == "carFillable" then return voices.CAR, 0 end
        voice = voices.ELECTRONIC
    end
    local size = profile.machineSize
    -- Grain and forage harvesters share a store category across power
    -- classes. Keep the heavy default when there is no engine power data.
    if caps.harvestProfile or kind == "combineDrivable" then
        size = resolveTractorGradeByPower(vehicle, getConsumableGradeConfig()) or size
    end
    return voice, voice.PITCH[size or "M"]
end

---Returns the size grade of a graded consumable, or nil for any other consumable.
function M.getConsumableGrade(vehicle, consumableKey)
    if not isGradedConsumable(consumableKey) then
        return nil
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local grades = spec ~= nil and spec.consumableGrades or nil
    return M.normalizeConsumableGrade(grades ~= nil and grades[consumableKey])
        or getDefaultConsumableGrade()
end

function M.isGradedConsumable(consumableKey)
    return isGradedConsumable(consumableKey)
end

-- ==========================================================
--                  TURBOCHARGER PROFILE
-- ==========================================================

-- FS25 stores no engine aspiration data: the game simulates a turbocharger for
-- every combustion engine and only plays a blow-off valve sample when an author
-- provided one. The component is therefore installed from vehicle type, peak
-- engine power and explicit declarations instead of from engine internals.

local function getDeclaredTurbocharger(vehicle)
    local xmlFile = vehicle ~= nil and vehicle.xmlFile or nil
    if xmlFile == nil or xmlFile.hasProperty == nil or xmlFile.getValue == nil then
        return nil
    end
    if not xmlFile:hasProperty(M.TURBOCHARGER_XML_KEY) then
        return nil
    end

    local value = xmlFile:getValue(M.TURBOCHARGER_XML_KEY)
    if type(value) == "boolean" then
        return value
    end
    if type(value) == "string" then
        return string.lower(value) == "true"
    end

    return nil
end

---Resolves whether the vehicle carries a turbocharger.
-- @param table vehicle vehicle instance
-- @param table capabilities capabilities table currently being initialized
-- @return boolean isTurbocharged
-- @return string detection source, reported by diagnostics
function M.detectHasTurbocharger(vehicle, capabilities)
    local config = ADS_Config.COMPONENTS.TURBOCHARGER
    if config == nil or config.ENABLED ~= true then
        resolveHardwareFeature(vehicle, "engine.turbocharger", false, "disabled", false)
        return false, "disabled"
    end

    local catalogValue = M.getCatalogValue(vehicle, "engine.turbocharger")
    if catalogValue ~= nil then
        local available = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() ~= nil
            and (capabilities == nil or capabilities.isElectricVehicle ~= true)
        return resolveHardwareFeature(vehicle, "engine.turbocharger", false, "default", available)
    end
    local declared = getDeclaredTurbocharger(vehicle)
    if declared ~= nil then
        return M.resolveFeature(vehicle, "engine.turbocharger", declared, "declared")
    end

    if vehicle == nil or vehicle.getMotor == nil or vehicle:getMotor() == nil then
        return M.resolveFeature(vehicle, "engine.turbocharger", false, "noCombustionEngine")
    end
    if capabilities ~= nil and capabilities.isElectricVehicle == true then
        return M.resolveFeature(vehicle, "engine.turbocharger", false, "electric")
    end

    -- An authored blow-off valve sample is positive evidence; the game never
    -- defines one for a naturally aspirated engine.
    local motorizedSpec = vehicle.spec_motorized
    if motorizedSpec ~= nil and motorizedSpec.samples ~= nil
            and motorizedSpec.samples.blowOffValve ~= nil then
        return M.resolveFeature(vehicle, "engine.turbocharger", true, "blowOffValveSample")
    end

    local vehicleType = capabilities ~= nil
        and (capabilities.resolvedVehicleType or capabilities.baseVehicleType) or ""
    local allowedTypes = config.VEHICLE_TYPES or {}
    if allowedTypes[vehicleType] ~= true then
        return M.resolveFeature(vehicle, "engine.turbocharger", false, "vehicleType")
    end

    local horsepower = resolveHorsepower(vehicle)
    if horsepower == nil or horsepower < (tonumber(config.MIN_ENGINE_POWER_HP) or 0) then
        return M.resolveFeature(vehicle, "engine.turbocharger", false, "power")
    end

    return M.resolveFeature(vehicle, "engine.turbocharger", true, "typeAndPower")
end

-- ==========================================================
--                     HARVEST PROFILE
-- ==========================================================

local HARVEST_PROFILES = {
    {id = "cotton", categories = {"cottonHarvesters"}, processing = "cottonPicking", unloading = "module"},
    {id = "vine", categories = {"grapeHarvesters", "oliveHarvesters"}, processing = "vineShaking", unloading = "unknown"},
    {id = "rice", categories = {"riceHarvesters"}, processing = "threshingSeparation", unloading = "auger"},
    {id = "forage", categories = {"forageHarvesters"}, processing = "forageChopping", unloading = "blower"},
    {id = "rootCrop", categories = {"beetHarvesters", "potatoHarvesting"}, processing = "rootCropCleaning", unloading = "conveyor"},
    {id = "vegetable", categories = {"greenBeanHarvesters", "peaHarvesters", "spinachHarvesters", "vegetableHarvesters"},
        processing = "vegetableHarvesting", unloading = "conveyor"},
    {id = "sugarcane", categories = {"sugarcaneHarvesters"}, processing = "sugarcaneChopping", unloading = "conveyor"},
    {id = "grain", categories = {"harvesters"}, processing = "threshingSeparation", unloading = "auger"}
}

local HARVEST_PRODUCT_PURPOSE = {
    WHEAT = "grain", BARLEY = "grain", OAT = "grain", CANOLA = "grain", SORGHUM = "grain",
    MAIZE = "grain", SUNFLOWER = "grain", SOYBEAN = "grain",
    RICE = "rice", RICELONGGRAIN = "rice",
    CHAFF = "forage", GRASS_WINDROW = "forage", DRYGRASS_WINDROW = "forage",
    POTATO = "rootCrop", SUGARBEET = "rootCrop", CARROT = "rootCrop", PARSNIP = "rootCrop", BEETROOT = "rootCrop",
    GREENBEAN = "vegetable", PEA = "vegetable", SPINACH = "vegetable",
    SUGARCANE = "sugarcane", GRAPE = "vine", OLIVE = "vine", COTTON = "cotton"
}

local function getHarvestDefinition(profileId)
    for _, definition in ipairs(HARVEST_PROFILES) do
        if definition.id == profileId then return definition end
    end
    return nil
end

local function resolveHarvestFeature(vehicle, field, fallback, source)
    local path = "harvest." .. field
    local xmlFile = vehicle.xmlFile
    local key = M.HARVEST_XML_KEY .. "#" .. field
    if xmlFile ~= nil and xmlFile.getValue ~= nil and (xmlFile.hasProperty == nil or xmlFile:hasProperty(key)) then
        local value = xmlFile:getValue(key)
        if value ~= nil then
            if validFeature(value, FEATURE_RULES[path]) then
                fallback, source = value, "xml"
            else
                M.addProfileWarning(vehicle, "invalid harvest XML value for " .. path)
            end
        end
    end
    return M.resolveFeature(vehicle, path, fallback, source)
end

local function hasCropDischargeNode(nodes, fillUnitIndex, dischargeNodeIndex, allowUnspecified)
    if dischargeNodeIndex ~= nil then
        local node = nodes[dischargeNodeIndex]
        return node ~= nil and fillUnitIndex ~= nil and node.fillUnitIndex == fillUnitIndex
    end
    for _, node in pairs(nodes) do
        if fillUnitIndex ~= nil and node.fillUnitIndex == fillUnitIndex
            or allowUnspecified and fillUnitIndex == nil then return true end
    end
    return false
end

local function getHarvestProductPurpose(vehicle, fillUnitIndex)
    if fillUnitIndex == nil or g_fillTypeManager == nil or g_fillTypeManager.getFillTypeNameByIndex == nil
        or vehicle.getFillUnitSupportedFillTypes == nil then return nil end

    local supported = vehicle:getFillUnitSupportedFillTypes(fillUnitIndex) or {}
    local kinds, hasChoppedConverter = {}, false
    for fillTypeIndex, enabled in pairs(supported) do
        local name = enabled and g_fillTypeManager:getFillTypeNameByIndex(fillTypeIndex) or nil
        local purpose = HARVEST_PRODUCT_PURPOSE[name]
        if purpose ~= nil then kinds[purpose] = true end
    end
    local cutter = vehicle.spec_cutter
    if cutter ~= nil and g_fruitTypeManager ~= nil and g_fruitTypeManager.getFruitTypeNameByIndex ~= nil then
        for _, fruitTypeIndex in ipairs(cutter.fruitTypeIndices or {}) do
            local converter = (cutter.fruitTypeConverters or {})[fruitTypeIndex]
            if converter ~= nil and supported[converter.fillTypeIndex] then
                local name = g_fruitTypeManager:getFruitTypeNameByIndex(fruitTypeIndex)
                local purpose = HARVEST_PRODUCT_PURPOSE[name]
                local output = g_fillTypeManager:getFillTypeNameByIndex(converter.fillTypeIndex)
                -- Chopping a grain crop into chaff identifies the output
                -- and retains the native conversion as positive evidence.
                if HARVEST_PRODUCT_PURPOSE[output] == "forage" and purpose ~= nil and purpose ~= "forage" then
                    hasChoppedConverter = true
                elseif purpose ~= nil then
                    kinds[purpose] = true
                end
            end
        end
    end
    if kinds.grain then kinds.rice = nil end
    local purpose = next(kinds)
    if purpose ~= nil and next(kinds, purpose) ~= nil then return nil, true end
    return purpose, false, hasChoppedConverter
end

-- Read the vehicle's factory couplings. An attached tool would make the result
-- depend on which header happened to be mounted when the save loaded.
local function getHarvestPipeLayout(vehicle, hasFiniteHopper, isDirectDischarge, hasChoppedConverter)
    local grainHeader, forageHeader = false, false
    if AttacherJoints ~= nil and vehicle.spec_attacherJoints ~= nil then
        for _, joint in ipairs(vehicle.spec_attacherJoints.attacherJoints or {}) do
            if joint.jointType ~= nil then
                grainHeader = grainHeader or joint.jointType == AttacherJoints.JOINTTYPE_CUTTER
                forageHeader = forageHeader or joint.jointType == AttacherJoints.JOINTTYPE_CUTTERHARVESTER
            end
        end
    end
    if grainHeader and not forageHeader and hasFiniteHopper then return "grain" end
    if (forageHeader or hasChoppedConverter) and not grainHeader and isDirectDischarge then return "forage" end
    return nil
end

local function harvestPurposeFamily(purpose)
    return purpose == "rice" and "grain" or purpose
end

-- Purpose profiles assume conventional service openings for these mechanisms.
-- Their covers need not have a playable animation. Authors can explicitly disable
-- access when a specific machine requires dismantling; generic machines default off.
local function resolveHarvestInspectionAccess(vehicle, processing, unloading, spindlePicker)
    local access = {
        unloadingAuger = unloading == "auger",
        forageChoppingUnit = processing == "forageChopping",
        forageDischargeUnit = processing == "forageChopping" and unloading == "blower",
        rootCropCleaningUnit = processing == "rootCropCleaning",
        sugarcaneChoppingUnit = processing == "sugarcaneChopping",
        vineShakingUnit = processing == "vineShaking",
        cottonPickingUnit = processing == "cottonPicking" and spindlePicker == true,
        unloadingConveyor = unloading == "conveyor"
            and (processing == "rootCropCleaning" or processing == "vegetableHarvesting" or processing == "sugarcaneChopping" or processing == "vineShaking")
    }
    local installed = {}
    for componentId, available in pairs(access) do installed[componentId] = available end
    local xmlFile = vehicle.xmlFile
    if xmlFile ~= nil and xmlFile.hasProperty ~= nil and xmlFile.getValue ~= nil then
        for _, componentId in ipairs(HARVEST_INSPECTION_COMPONENTS) do
            local key = M.HARVEST_INSPECTION_XML_KEY .. "#" .. componentId
            if xmlFile:hasProperty(key) then
                local value = xmlFile:getValue(key)
                if type(value) == "string" then
                    local lowered = string.lower(value)
                    if lowered == "true" then value = true
                    elseif lowered == "false" then value = false end
                end
                if type(value) == "boolean" then
                    access[componentId] = access[componentId] and value
                end
            end
        end
    end
    for _, componentId in ipairs(HARVEST_INSPECTION_COMPONENTS) do
        access[componentId] = resolveHardwareFeature(vehicle, "harvest.inspectionAccess." .. componentId,
            access[componentId], "xmlOrConstruction", installed[componentId])
    end
    return access
end

-- Selected Trailer tip sides describe real hopper motion; doors alone do not.
-- Cache only animations whose discharge node belongs to the main crop hopper.
local function resolveHarvestTipperAnimations(vehicle)
    local animations = {}
    local trailer, dischargeable = vehicle.spec_trailer, vehicle.spec_dischargeable
    local fillUnitIndex = vehicle.spec_combine.fillUnitIndex
    for _, side in ipairs(trailer ~= nil and trailer.tipSides or {}) do
        local node = dischargeable ~= nil and (dischargeable.dischargeNodes or {})[side.dischargeNodeIndex] or nil
        local name = side.animation ~= nil and side.animation.name or nil
        if name ~= nil and node ~= nil and fillUnitIndex ~= nil and node.fillUnitIndex == fillUnitIndex then
            animations[name] = true
        end
    end
    return animations
end

local function resolveCottonModuleProfile(vehicle)
    local baler = vehicle.spec_baler
    local profile = {unloadingAnimations = {}, formingAnimations = {}}
    if baler == nil then return profile end
    for _, baleType in ipairs(baler.baleTypes or {}) do
        local name = baleType.animations ~= nil and baleType.animations.unloading or nil
        if name ~= nil then profile.unloadingAnimations[name] = true end
    end
    for _, name in pairs({baler.baleCloseAnimationName, baler.platformAnimation}) do
        profile.unloadingAnimations[name] = true
    end
    for _, name in pairs({baler.compactingAnimation, baler.buffer ~= nil and baler.buffer.overloadAnimation or nil}) do
        profile.formingAnimations[name] = true
    end
    return profile
end

-- Inspect the loaded configuration. A windrower conversion can retain mower
-- XML and store metadata without a single active mowing area.
function M.detectMowerProfile(vehicle)
    if vehicle.spec_mower == nil or vehicle.spec_pushHandTool ~= nil then return nil end
    local areas = vehicle.spec_workArea and vehicle.spec_workArea.workAreas
    local found = false
    for _, area in ipairs(areas or {}) do
        if (WorkAreaType ~= nil and WorkAreaType.MOWER ~= nil and area.type == WorkAreaType.MOWER)
            or area.functionName == "processMowerArea" then
            found = true
            break
        end
    end
    if not found then return nil end
    local function feature(name, fallback)
        return M.resolveFeature(vehicle, "mower." .. name, fallback, "construction")
    end
    local item = getVehicleStoreItem(vehicle)
    local width = item and item.specs and item.specs.workingWidth
    local kind = feature("kind", "disc")
    local merger = feature("hasMerger", false)
    -- Resolve even inactive options so model setup has concrete defaults.
    local capacity = vehicle.spec_motorized == nil and feature("hydraulicOilLiters", 0) or 0
    local hasFilter = vehicle.spec_motorized == nil and feature("hasHydraulicFilter", false)
    if not merger then capacity = 0 end
    return {
        width = tonumber(type(width) == "table" and width.width or width),
        hydraulicOilLiters = capacity, hasOwnHydraulicDrive = capacity > 0, hydraulicOilType = "hvlp",
        hasHydraulicFilter = capacity > 0 and hasFilter,
        kind = kind, workComponentId = kind == "sickle" and "mowerKnife" or "mowerBar",
        hasJoints = feature("hasJoints", true), hasChains = feature("hasChains", false),
        hasConditioner = feature("hasConditioner", false), hasMerger = merger,
        gearOilLiters = feature("gearOilLiters", 0)
    }
end

-- Combine alone also describes forage and root-crop machines. Only positive
-- purpose evidence selects a specific mechanism; unknown modded combines keep
-- a generic profile rather than receiving a fictional drum or unloading auger.
function M.detectHarvestProfile(vehicle, capabilities)
    if vehicle == nil or vehicle.spec_motorized == nil or vehicle.spec_combine == nil then
        return nil
    end

    capabilities = capabilities or {}
    local definition, source
    if vehicle.spec_vineCutter ~= nil then
        definition, source = getHarvestDefinition("vine"), "vineCutter"
    else
        for _, candidate in ipairs(HARVEST_PROFILES) do
            for _, category in ipairs(candidate.categories) do
                if AdvancedDamageSystem.hasStoreCategory(capabilities, category) then
                    definition, source = candidate, "storeCategory"
                    break
                end
            end
            if definition ~= nil then break end
        end
    end

    if definition == nil then
        local vehicleType = capabilities.resolvedVehicleType or capabilities.baseVehicleType
        local profileId = ({riceHarvester = "rice", cottonHarvester = "cotton", vineHarvester = "vine"})[vehicleType]
        definition = getHarvestDefinition(profileId)
        source = definition ~= nil and "vehicleType" or "combine"
    end

    -- Native capacity is available after all onLoad handlers. Use the main crop
    -- fill unit, not auxiliary processing/fuel units; buffer combines use infinity.
    local combine = vehicle.spec_combine
    local capacity = vehicle.getFillUnitCapacity ~= nil and combine.fillUnitIndex ~= nil
        and vehicle:getFillUnitCapacity(combine.fillUnitIndex) or nil
    local isDirectDischarge = capacity == math.huge
        or (capacity == nil and combine.isBufferCombine == true)
    local hasFiniteHopper = type(capacity) == "number" and capacity > 0 and capacity < math.huge
        or (capacity == nil and combine.isBufferCombine == false)

    local storeItem = g_storeManager ~= nil and g_storeManager.getItemByXMLFilename ~= nil
        and vehicle.configFileName ~= nil and g_storeManager:getItemByXMLFilename(vehicle.configFileName) or nil
    local isMod = storeItem ~= nil and storeItem.isMod == true
    if storeItem == nil or storeItem.isMod == nil then
        isMod = vehicle.customEnvironment ~= nil and vehicle.customEnvironment ~= ""
    end
    -- CP690 feeds the baler's buffer, Module Express feeds the chamber directly.
    -- A separate straw baler is not evidence of cotton harvesting.
    local baler = vehicle.spec_baler
    local hasCropBaler = baler ~= nil and (combine.fillUnitIndex == nil and not isMod
        or combine.fillUnitIndex ~= nil and (baler.fillUnitIndex == combine.fillUnitIndex
            or baler.buffer ~= nil and baler.buffer.fillUnitIndex == combine.fillUnitIndex))
    local productPurpose, conflictingProducts, hasChoppedConverter
    if definition == nil or isMod then
        productPurpose, conflictingProducts, hasChoppedConverter = getHarvestProductPurpose(vehicle, combine.fillUnitIndex)
    end
    if hasCropBaler and vehicle.spec_cutter ~= nil and vehicle.spec_vineCutter == nil
        and (not isMod or productPurpose == "cotton") then
        definition, source = getHarvestDefinition("cotton"), "cutterAndBaler"
    end
    local establishedDefinition = definition
    local dischargeable = vehicle.spec_dischargeable
    local outlets = dischargeable ~= nil and dischargeable.dischargeNodes or {}
    local pipe = vehicle.spec_pipe
    local hasCropPipe = pipe ~= nil and pipe.dischargeNodeIndex ~= nil
        and hasCropDischargeNode(outlets, combine.fillUnitIndex, pipe.dischargeNodeIndex)
    if definition == nil or isMod then
        local productFamily = harvestPurposeFamily(productPurpose)
        local family = definition and harvestPurposeFamily(definition.id)
        local checkCategory = source == "storeCategory" and (family == "grain" or family == "forage")
        local layout
        if hasCropPipe and (definition == nil or checkCategory) then
            layout = getHarvestPipeLayout(vehicle, hasFiniteHopper, isDirectDischarge, hasChoppedConverter)
        end
        -- Opposing hardware can disprove a shop category. Selecting a replacement
        -- processor also requires a matching main product or an explicit override.
        local opposingLayout = checkCategory and layout ~= nil and layout ~= family
        local confirmedPipe = layout ~= nil and layout == productFamily and (definition == nil or opposingLayout)
        local confirmedCutter = definition == nil and vehicle.spec_cutter ~= nil
            and (productPurpose == "rootCrop" or productPurpose == "vegetable" or productPurpose == "sugarcane")
        if confirmedPipe or confirmedCutter then
            definition, source = getHarvestDefinition(productPurpose), "construction"
        elseif definition ~= nil and (opposingLayout or conflictingProducts
            or (productFamily ~= nil and productFamily ~= family)) then
            definition, source = nil, "conflictingConstruction"
        end
    end
    local purpose, purposeSource = resolveHarvestFeature(vehicle, "id",
        definition ~= nil and definition.id or "generic", source)
    definition, source = getHarvestDefinition(purpose), purposeSource

    -- Work state and its failure effects are driven by the switched harvesting
    -- mechanism. Combine requires TurnOnVehicle in the native specialization.
    local hasDriveControl = vehicle.getIsTurnedOn ~= nil
    local hasHarvestDrive = resolveHarvestFeature(vehicle, "hasHarvestDrive",
        definition ~= nil or vehicle.spec_turnOnVehicle ~= nil and hasDriveControl,
        definition ~= nil and "purpose" or "turnOnVehicle")
    if hasHarvestDrive == true and definition == nil and not hasDriveControl then
        M.addProfileWarning(vehicle, "harvest drive declaration requires a switched work mechanism")
        local profile = getProfile(vehicle)
        if profile ~= nil then
            profile.featureValues["harvest.hasHarvestDrive"], profile.featureSources["harvest.hasHarvestDrive"] = false, "constraint:hardware"
        end
        hasHarvestDrive = false
    end

    local xmlFile = vehicle.xmlFile
    local conveyorDeclaration = xmlFile ~= nil and xmlFile.getValue ~= nil
        and (xmlFile.hasProperty == nil or xmlFile:hasProperty(M.HARVEST_CONVEYOR_XML_KEY))
        and xmlFile:getValue(M.HARVEST_CONVEYOR_XML_KEY)
    local hasMainOutlet = hasCropDischargeNode(outlets, combine.fillUnitIndex, nil, not isMod)
    local conveyor = vehicle.spec_conveyorBelt
    local linkedConveyor = conveyor ~= nil and conveyor.dischargeNodeIndex ~= nil
        and hasCropDischargeNode(outlets, combine.fillUnitIndex, conveyor.dischargeNodeIndex)
    -- On an unidentified machine a bare outlet cannot establish the mechanism.
    -- Custom belts without a native specialization can still be declared in XML.
    local declaredConveyor = (conveyorDeclaration == true or conveyorDeclaration == "true")
        and (definition ~= nil or conveyor == nil)
    local stockConveyor = definition ~= nil and not isMod and conveyor ~= nil and conveyor.dischargeNodeIndex == nil
    local hasConveyor = hasMainOutlet and (linkedConveyor or declaredConveyor or stockConveyor)
    local tipperAnimations = definition ~= nil and resolveHarvestTipperAnimations(vehicle) or {}
    local hasTipper = next(tipperAnimations) ~= nil
    local hasCottonModule = purpose == "cotton" and hasCropBaler
    local unloading = hasMainOutlet and "unknown" or "none"
    if hasCottonModule then
        unloading = "module"
    elseif hasTipper then
        unloading = "tipper"
    elseif hasConveyor and purpose ~= "cotton" then
        unloading = "conveyor"
    elseif definition ~= nil then
        if hasCropPipe and hasFiniteHopper and (purpose == "grain" or purpose == "rice") then
            unloading = "auger"
        elseif hasCropPipe and isDirectDischarge and purpose == "forage" then
            unloading = "blower"
        elseif hasMainOutlet and not isMod and definition == establishedDefinition and definition.unloading ~= "module" then
            -- Preserve the base-game and official pack mechanisms already
            -- identified by their purpose profiles.
            unloading = definition.unloading
        end
    end

    local declaredUnloading = resolveHarvestFeature(vehicle, "unloading", unloading, "construction")
    local availableUnloading = declaredUnloading == "none" or declaredUnloading == "unknown"
        or declaredUnloading == "module" and hasCottonModule
        or declaredUnloading == "tipper" and hasTipper
        or declaredUnloading == "conveyor" and purpose ~= "cotton" and (hasConveyor or definition ~= nil and hasMainOutlet)
        or hasMainOutlet and (declaredUnloading == "auger" and (purpose == "grain" or purpose == "rice")
            or declaredUnloading == "blower" and purpose == "forage")
    if availableUnloading then
        unloading = declaredUnloading
    else
        M.addProfileWarning(vehicle, "unloading declaration incompatible with purpose or hardware")
        local profile = getProfile(vehicle)
        if profile ~= nil then
            profile.featureValues["harvest.unloading"], profile.featureSources["harvest.unloading"] = unloading, "constraint:hardware"
        end
    end

    local path = string.lower(tostring(vehicle.configFileName or "")):gsub("\\", "/")
    local isCotton = definition ~= nil and definition.id == "cotton"
    local isCP690 = isCotton and path:match("/johndeere/cp690/cp690%.xml$") ~= nil
    local declaredSpindle = vehicle.xmlFile ~= nil and vehicle.xmlFile.getValue ~= nil
        and vehicle.xmlFile:getValue(M.COTTON_SPINDLE_XML_KEY) or false
    local spindlePicker = isCotton and (isCP690
        or path:match("/caseih/moduleexpress635/moduleexpress635%.xml$") ~= nil
        or declaredSpindle == true or declaredSpindle == "true")
    spindlePicker = resolveHardwareFeature(vehicle, "harvest.isSpindlePicker", spindlePicker, "xmlOrModel", isCotton)
    local cottonFeedMonitor = resolveHardwareFeature(vehicle, "harvest.hasCottonFeedMonitor", isCP690, "model", isCotton)
    local stoppageMonitor = definition ~= nil and definition.id == "vine"
        and path:match("/ero/grapeliner7000/grapeliner7000%.xml$") ~= nil
    stoppageMonitor = resolveHardwareFeature(vehicle, "harvest.hasStoppageMonitor", stoppageMonitor, "model",
        definition ~= nil and definition.id == "vine")
    return {
        id = definition ~= nil and definition.id or "generic",
        source = source,
        processing = definition ~= nil and definition.processing or "unknown",
        hasHarvestDrive = hasHarvestDrive,
        unloading = unloading,
        hasCropPipe = hasCropPipe,
        isDirectDischarge = isDirectDischarge,
        hasFiniteHopper = hasFiniteHopper,
        tipperAnimations = tipperAnimations,
        cottonModule = hasCottonModule and resolveCottonModuleProfile(vehicle) or nil,
        hasCottonFeedMonitor = cottonFeedMonitor,
        isSpindlePicker = spindlePicker,
        -- Only confirmed factory picking-unit monitoring enables this warning.
        hasStoppageMonitor = stoppageMonitor,
        hasIntegratedHeader = vehicle.spec_cutter ~= nil or vehicle.spec_vineCutter ~= nil,
        inspectionAccess = resolveHarvestInspectionAccess(vehicle,
            definition ~= nil and definition.processing or "unknown", unloading, spindlePicker)
    }
end

-- ==========================================================
--                  THREE-POINT HITCH PROFILE
-- ==========================================================

-- Resolve at onPostLoad from the live output joints: the game has already
-- added joints from selected configurations and normalized omitted XML
-- jointType values to JOINTTYPE_IMPLEMENT. Input joints and attached tools
-- do not describe a hitch installed on this machine.
function M.isRearHitchJoint(vehicle, joint)
    local root = vehicle.rootNode
    if not root or not joint.jointTransform or localToLocal == nil then return true end
    local _, _, z = localToLocal(joint.jointTransform, root, 0, 0, 0)
    return z <= 0
end

function M.detectHasThreePointHitch(vehicle)
    local attacherSpec = vehicle ~= nil and vehicle.spec_attacherJoints or nil
    local joints = attacherSpec ~= nil and attacherSpec.attacherJoints or nil
    local implementType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT or nil
    if type(joints) ~= "table" or implementType == nil then
        return resolveHardwareFeature(vehicle, "equipment.hasThreePointHitch", false, "noOutputJoints", false)
    end

    for _, joint in ipairs(joints) do
        if joint.jointType == implementType and M.isRearHitchJoint(vehicle, joint) then
            return resolveHardwareFeature(vehicle, "equipment.hasThreePointHitch", true, "outputJoint", true)
        end
    end
    return resolveHardwareFeature(vehicle, "equipment.hasThreePointHitch", false, "noImplementJoint", false)
end

-- ==========================================================
--                  WORK EQUIPMENT PROFILE
-- ==========================================================

-- Optional built-in tractor loaders are identified from live joints after the
-- selected configuration has loaded. Hidden tools can remain in every trim;
-- only a FRONTLOADER tool coupling on this tractor proves its own loader exists.
-- ATTACHABLEFRONTLOADER is just a bracket for a separately attached loader.
local BUILT_IN_LOADER_AXIS_ICONS = {
    AXIS_FRONTLOADER_ARM = "CRANE_ARM1_ROTATE_X",
    AXIS_FRONTLOADER_TOOL = "CRANE_ARM2_ROTATE_TOOL"
}

local function getBuiltInLoaderToolIcons(vehicle, capabilities)
    local icons = {}
    local vehicleType = capabilities ~= nil and (capabilities.resolvedVehicleType or capabilities.baseVehicleType)
    if vehicle == nil or vehicle.spec_motorized == nil
        or (vehicleType ~= "tractor" and vehicleType ~= "tractorReverseDriving") then return icons end
    local loaderType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_FRONTLOADER or nil
    if loaderType == nil then return icons end
    local joints = (vehicle.spec_attacherJoints or {}).attacherJoints or {}
    local loaderJoints = {}
    for _, joint in ipairs(joints) do
        if joint.jointType == loaderType then loaderJoints[joint] = true end
    end
    if next(loaderJoints) == nil then return icons end
    local controlIcons = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_CONTROL_ICONS or {}
    for _, tool in ipairs((vehicle.spec_cylindered or {}).movingTools or {}) do
        local icon = BUILT_IN_LOADER_AXIS_ICONS[tool.axis] or tool.axisActionIcon
        if controlIcons[icon] == true and (tool.rotSpeed ~= nil or tool.transSpeed ~= nil or tool.animSpeed ~= nil) then
            for _, joint in ipairs(tool.attacherJoints or {}) do
                if loaderJoints[joint] then
                    icons[tool] = icon
                    break
                end
            end
        end
    end
    return icons
end

-- A derived profile, not saved state: both peers use the same type/category
-- rules and configured hardware. Attached implements never install these parts.
function M.detectHasWorkEquipment(vehicle, capabilities)
    if vehicle == nil or vehicle.spec_motorized == nil then
        return resolveHardwareFeature(vehicle, "equipment.hasWorkEquipment", false, "notMotorized", false)
    end
    local cylindered = vehicle.spec_cylindered
    if cylindered == nil or next(cylindered.movingTools or {}) == nil then
        return resolveHardwareFeature(vehicle, "equipment.hasWorkEquipment", false, "noMovingTools", false)
    end

    capabilities = capabilities or {}
    local catalogValue = M.getCatalogValue(vehicle, "equipment.hasWorkEquipment")
    if catalogValue ~= nil then
        return resolveHardwareFeature(vehicle, "equipment.hasWorkEquipment", false, "default", true)
    end
    if AdvancedDamageSystem.hasStoreCategory(capabilities, "forklifts") then
        return M.resolveFeature(vehicle, "equipment.hasWorkEquipment", false, "forkliftMast")
    end

    if next(getBuiltInLoaderToolIcons(vehicle, capabilities)) ~= nil then
        return M.resolveFeature(vehicle, "equipment.hasWorkEquipment", true, "builtInLoader")
    end
    local config = ADS_Config.COMPONENTS.WORK_EQUIPMENT
    local vehicleType = capabilities.resolvedVehicleType or capabilities.baseVehicleType or ""
    if config.VEHICLE_TYPES[vehicleType] == true then
        return M.resolveFeature(vehicle, "equipment.hasWorkEquipment", true, "vehicleType")
    end
    for _, category in ipairs(config.VEHICLE_TYPE_CATEGORIES[vehicleType] or {}) do
        if AdvancedDamageSystem.hasStoreCategory(capabilities, category) then
            return M.resolveFeature(vehicle, "equipment.hasWorkEquipment", true, "typeAndCategory")
        end
    end
    return M.resolveFeature(vehicle, "equipment.hasWorkEquipment", false, "outsideScope")
end

-- Exclude local drives, pass-through adapters and dedicated header couplings.
-- A tractor can power a trailed baler even without rear lift arms.
local function isExternalPtoOutput(vehicle, output)
    if not output.outputNode or output.outputNode == 0 then return false end
    local joints = vehicle.spec_attacherJoints and vehicle.spec_attacherJoints.attacherJoints
    if not output.attacherJointIndices or not joints or not AttacherJoints then return true end
    for index in pairs(output.attacherJointIndices) do
        local kind = joints[index] and joints[index].jointType
        if kind ~= nil and (kind == AttacherJoints.JOINTTYPE_IMPLEMENT or kind == AttacherJoints.JOINTTYPE_TRAILER
            or kind == AttacherJoints.JOINTTYPE_TRAILERLOW or kind == AttacherJoints.JOINTTYPE_TRAILERCAR) then
            return true
        end
    end
    return false
end

-- Rebuilt with the construction profile on load and configuration changes.
-- Use output identity because a pass-through adapter can return its parent's
-- output, whereas an adapter with a second shaft owns a distinct output.
local function getExternalPtoOutputs(vehicle)
    local outputs = vehicle.spec_powerTakeOffs and vehicle.spec_powerTakeOffs.outputPowerTakeOffs
    if outputs == nil or M.getCatalogValue(vehicle, "components.ptoDriveShaft") == false then return nil end
    local result
    for _, output in ipairs(outputs) do
        if isExternalPtoOutput(vehicle, output) then
            result = result or {}
            result[output] = true
        end
    end
    return result
end

-- Resolve declarative service roles after ordinary capabilities, before derived
-- aggregates. Never invent a hitch, moving tool, steered axle or work unit.
function M.resolveCapabilityFeatures(vehicle, capabilities)
    if capabilities.hasWorkEquipment ~= true and M.getCatalogValue(vehicle, "equipment.hasWorkEquipment") == false then
        capabilities.loaderEquipmentLubricationEnabled = false
    end
    local outputs = getExternalPtoOutputs(vehicle)
    vehicle.spec_AdvancedDamageSystem.externalPtoOutputs = outputs
    capabilities.ptoLubricationEnabled = outputs ~= nil
    local hasWorkUnit = capabilities.hasHarvestProcessingSystem == true or capabilities.workProcessEnabled == true
        or capabilities.workUnitLubricationEnabled == true
    local available = {
        requiresBlowOut = true,
        hydraulicsEnabled = true,
        workProcessEnabled = hasWorkUnit,
        ptoSharpAngleWearEnabled = true,
        workUnitLubricationEnabled = hasWorkUnit,
        frontAxleSteeringLubricationEnabled = capabilities.hasWheels == true and capabilities.hasCrawlerTracks ~= true,
        loaderEquipmentLubricationEnabled = capabilities.hasWorkEquipment == true,
        hitchLubricationEnabled = capabilities.hasThreePointHitch == true,
        ptoLubricationEnabled = capabilities.ptoLubricationEnabled
    }
    for key, hardware in pairs(available) do
        capabilities[key] = resolveHardwareFeature(vehicle, "capabilities." .. key,
            capabilities[key], "typeAndConstruction", hardware)
    end
    local frontAxle = M.getCatalogValue(vehicle, "equipment.hasFrontDrivenAxle")
    if frontAxle ~= nil then
        capabilities.hasFrontDrivenAxle = resolveHardwareFeature(vehicle, "equipment.hasFrontDrivenAxle", false, "default",
            capabilities.hasWheels == true)
    end
end

-- Derived tool roles for local hydraulic effects. Actual IMPLEMENT hitch nodes
-- take precedence over control icons (PmTrac uses crane icons for hitch shifts).
-- Dependency links also cover unbound telescopic stages such as Merlo's arm03.
local EMPTY_HYDRAULIC_JOINTS = {}

function M.getHydraulicToolScopes(vehicle)
    local cylindered = vehicle ~= nil and vehicle.spec_cylindered or nil
    if cylindered == nil then
        return {}
    end
    local tools = cylindered.movingTools or {}
    local joints = vehicle.spec_attacherJoints ~= nil
        and vehicle.spec_attacherJoints.attacherJoints or EMPTY_HYDRAULIC_JOINTS
    local ads = vehicle.spec_AdvancedDamageSystem
    local capabilities = ads ~= nil and ads.adsVehicleCapabilities or nil
    local hasWorkEquipment = capabilities ~= nil and capabilities.hasWorkEquipment == true
    local builtInLoader = capabilities ~= nil and capabilities.hasWorkEquipmentSource == "builtInLoader"
    local implement = vehicle.spec_AdvancedDamageSystemImplement
    local loaderTools = implement ~= nil and implement.frontLoaderTools or nil
    local loaderPivot = loaderTools ~= nil and implement.frontLoaderPivotTool or nil
    local cache = cylindered.adsHydraulicToolScopes
    if cache ~= nil and cache.movingTools == tools and cache.attacherJoints == joints
        and cache.toolCount == #tools and cache.jointCount == #joints
        and cache.hasWorkEquipment == hasWorkEquipment and cache.builtInLoader == builtInLoader
        and cache.loaderTools == loaderTools and cache.loaderPivot == loaderPivot then
        return cache.scopes
    end

    local scopes, hitchNodes, excluded, icons = {}, {}, {}, {}
    local builtInIcons = hasWorkEquipment and getBuiltInLoaderToolIcons(vehicle, capabilities) or {}
    local implementType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT or nil
    local function addHitchNode(node)
        if node ~= nil and node ~= 0 then
            hitchNodes[node] = true
        end
    end
    for _, joint in ipairs(joints) do
        if implementType ~= nil and joint.jointType == implementType then
            addHitchNode(joint.rotationNode)
            addHitchNode(joint.rotationNode2)
            addHitchNode(joint.transNode)
            addHitchNode(joint.jointTransform)
            if joint.bottomArm ~= nil then
                addHitchNode(joint.bottomArm.rotationNode)
                addHitchNode(joint.bottomArm.translationNode)
                addHitchNode(joint.bottomArm.jointPositionNode)
            end
        end
    end

    local config = ADS_Config.HYDRAULICS
    for _, tool in ipairs(tools) do
        if loaderTools ~= nil and loaderTools[tool] then
            scopes[tool] = "workEquipment"
        elseif hitchNodes[tool.node] then
            scopes[tool] = "hitch"
        elseif hasWorkEquipment then
            local icon, nodeName, groupName = tool.axisActionIcon, nil, nil
            if vehicle.xmlFile ~= nil and tool.key ~= nil then
                -- Read authored strings: getValue resolves NODE_INDEX/L10N_STRING
                -- through the schema, losing the node name or raw group key.
                local readString = vehicle.xmlFile.getString or vehicle.xmlFile.getValue
                icon = readString(vehicle.xmlFile, tool.key .. ".controls#iconName", icon)
                nodeName = readString(vehicle.xmlFile, tool.key .. "#node")
                local groupIndex = tonumber(tool.controlGroupIndex) or 0
                local baseKey = string.match(tool.key, "^(.*)%.movingTool%(%d+%)$")
                if groupIndex > 0 and baseKey ~= nil then
                    groupName = readString(vehicle.xmlFile, string.format(
                        "%s.controlGroups.controlGroup(%d)#name", baseKey, groupIndex - 1))
                end
            end
            excluded[tool] = (config.WORK_EQUIPMENT_EXCLUDED_TOOL_NODES or {})[nodeName] == true
                or (groupName ~= nil and (config.WORK_EQUIPMENT_CONTROL_GROUPS or {})[groupName] ~= true)
            icon = builtInIcons[tool] or icon
            icons[tool] = icon
            -- A newly detected tractor loader does not turn unrelated tractor
            -- controls into work equipment just because they reuse a crane icon.
            if not excluded[tool] and (config.WORK_EQUIPMENT_CONTROL_ICONS or {})[icon] == true
                and (not builtInLoader or builtInIcons[tool] ~= nil) then
                scopes[tool] = "workEquipment"
            end
        end
    end

    -- Only speed-driven children inherit a role; limit-only links can connect
    -- otherwise independent controls and must not expand the affected equipment.
    local changed = true
    while changed do
        changed = false
        for _, tool in ipairs(tools) do
            if scopes[tool] ~= nil then
                for _, dependent in pairs(tool.dependentMovingTools or {}) do
                    local child = dependent.movingTool
                    if dependent.speedScale ~= nil and child ~= nil
                        and scopes[child] == nil and not excluded[child] then
                        scopes[child] = scopes[tool]
                        changed = true
                    end
                end
            end
        end
    end
    local liftTools, contactTools = {}, {}
    local liftIcons = (config.WORK_EQUIPMENT_HOLD_DRIFT or {}).LIFT_CONTROL_ICONS or {}
    local contactIcons = (config.WORK_EQUIPMENT_HOLD_DRIFT or {}).GROUND_CONTROL_ICONS or {}
    for _, tool in ipairs(tools) do
        if scopes[tool] == "workEquipment" and (tool == loaderPivot or liftIcons[icons[tool]] == true)
            and tool.rotSpeed ~= nil and tool.isEasyControlTarget ~= true then
            table.insert(liftTools, tool)
        end
        if scopes[tool] == "workEquipment" and contactIcons[icons[tool]] == true then
            table.insert(contactTools, tool)
        end
    end
    cylindered.adsHydraulicToolScopes = {
        movingTools = tools, attacherJoints = joints,
        toolCount = #tools, jointCount = #joints,
        hasWorkEquipment = hasWorkEquipment, builtInLoader = builtInLoader, scopes = scopes,
        loaderTools = loaderTools, loaderPivot = loaderPivot,
        liftTools = liftTools, contactTools = contactTools
    }
    return scopes
end

function M.getWorkEquipmentLiftTools(vehicle)
    M.getHydraulicToolScopes(vehicle)
    local cylindered = vehicle ~= nil and vehicle.spec_cylindered or nil
    local cache = cylindered ~= nil and cylindered.adsHydraulicToolScopes or nil
    return cache ~= nil and cache.liftTools or {}
end

function M.getWorkEquipmentContactTools(vehicle)
    M.getHydraulicToolScopes(vehicle)
    local cylindered = vehicle ~= nil and vehicle.spec_cylindered or nil
    local cache = cylindered ~= nil and cylindered.adsHydraulicToolScopes or nil
    return cache ~= nil and cache.contactTools or {}
end

-- ==========================================================
--                     STATE INITIALIZATION
-- ==========================================================

function M.refresh(vehicle, resolveTransmission)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local profile = getProfile(vehicle)
    if spec == nil or profile == nil then
        return
    end

    if profile.catalogResolved ~= true then M.refreshCatalog(vehicle) end
    local yearSource
    profile.year, yearSource = resolveVehicleYear(vehicle)
    -- Without a store or catalog year the 2000 fallback is a placeholder,
    -- not a fact: year-dependent instrument thresholds must not apply to it.
    profile.isYearKnown = yearSource ~= "default"
    -- Cache only the model override. The HUD preference can change while driving.
    local dashboard = M.resolveFeature(vehicle, "dashboard", "hud")
    local speedMeter = M.resolveFeature(vehicle, "speedMeter", "hud")
    local lightSymbols = M.resolveFeature(vehicle, "lightSymbols", "hud")
    ADS_Config.setModelHudStyles(spec, dashboard, speedMeter, lightSymbols)
    profile.reliability, profile.maintainability = M.getBrandReliability(vehicle)
    profile.transmissionName = nil
    profile.transmissionType = nil
    profile.thermostatType = nil
    profile.coolingFanDrive = nil
    profile.electronicEngineControl, profile.hasCabTerminal = nil, nil
    profile.isTransmissionNameResolved = false

    spec.year = profile.year
    spec.isYearKnown = profile.isYearKnown
    spec.reliability = profile.reliability
    spec.maintainability = profile.maintainability
    if resolveTransmission == true then
        M.getTransmissionType(vehicle)
        M.getThermostatType(vehicle)
        M.getCoolingFanDrive(vehicle)
        M.getHasElectronicEngineControl(vehicle)
        M.getHasCabTerminal(vehicle)
    end
end

function M.initializeState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec ~= nil then
        spec.fluidCapacities = {
            motorOilLiters = 0,
            transmissionHydraulicOilLiters = 0,
            hydraulicOilLiters = 0,
            coolantLiters = 0
        }
        spec.consumableGrades = {}
        for _, consumableKey in ipairs(M.GRADED_CONSUMABLES) do
            spec.consumableGrades[consumableKey] = getDefaultConsumableGrade()
        end
    end
    M.refresh(vehicle, false)
end

-- Requires the vehicle capabilities (store categories, vehicle type).
function M.finalizeLoadedState(vehicle)
    M.refresh(vehicle, true)
    M.resolveFluidCapacities(vehicle)
    M.resolveConsumableGrades(vehicle)
    -- Validate explicitly requested parts even when their parent is skipped by
    -- the ordinary registry traversal. This happens once, not in simulation.
    local profile = getProfile(vehicle)
    if profile ~= nil and ADS_Components ~= nil then
        for path in pairs(profile.catalogValues) do
            local componentId = path:match("^components%.(.+)$")
            local definition = componentId ~= nil and ADS_Components.COMPONENTS_BY_ID[componentId] or nil
            if definition ~= nil then
                local system = ADS_Components.SYSTEMS_BY_ID[definition.systemId]
                local assembly = ADS_Components.ASSEMBLIES_BY_ID[definition.assemblyId]
                local applicable = ADS_Components.isApplicable(vehicle, system.applicability)
                    and ADS_Components.isApplicable(vehicle, assembly.applicability)
                    and ADS_Components.isApplicable(vehicle, definition.applicability)
                M.resolveComponentPresence(vehicle, componentId, applicable)
            end
        end
    end
end

function M.resolveImplementProfile(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil then return end

    M.refreshCatalog(vehicle)
    local profile = getProfile(vehicle)
    local yearSource
    profile.year, yearSource = resolveVehicleYear(vehicle)
    profile.isYearKnown = yearSource ~= "default"
    profile.reliability, profile.maintainability = M.getBrandReliability(vehicle)

    spec.year = profile.year
    spec.isYearKnown = profile.isYearKnown
    spec.reliability = tonumber(profile.reliability) or 1.0
    spec.maintainability = tonumber(profile.maintainability) or 1.0
    vehicle.adsCatalogProfile = nil
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "getTransmissionType", M.getTransmissionType)
    SpecializationUtil.registerFunction(vehicleType, "getADSFluidCapacity", M.getFluidCapacity)
    SpecializationUtil.registerFunction(vehicleType, "getADSConsumableGrade", M.getConsumableGrade)
end

-- Peak engine power in hp. Shared by the turbocharger detector and diagnostics.
M.resolveHorsepower = resolveHorsepower

function M.installCompatibilityAliases()
    AdvancedDamageSystem.getBrandReliability = M.getBrandReliability
    AdvancedDamageSystem.getTransmissionType = M.getTransmissionType
    AdvancedDamageSystem.getTransmissionNameFromXML = M.getTransmissionNameFromXML
    AdvancedDamageSystem.initializeVehicleProfile = M.initializeState
    AdvancedDamageSystem.refreshVehicleProfile = M.refresh
    AdvancedDamageSystem.resolveFluidCapacities = M.resolveFluidCapacities
    AdvancedDamageSystem.getFluidCapacity = M.getFluidCapacity
    AdvancedDamageSystem.getConsumableGrade = M.getConsumableGrade
end
