-- Physical service containers, material pricing and shop availability.
-- Required fill types and per-item dependencies come from their XML files;
-- failed registrations block only purchases that need the missing material.
-- Container-specific hand proxies keep the same server-owned grip/pour state.
-- Empty canisters can accept any ADS service fluid. Tape over the factory
-- label shows their current contents after the first time they are emptied.
-- The held FC20 refuels vehicles at the service nozzle's fuel point and
-- fills generators and service stations. A standing FC20 can take diesel
-- at a fuel station on foot. The native LoadTrigger owns payment and transfer.
-- Station guns share slot validation and material accounting with canisters.
-- Service top-ups use only fluid released by the source fill unit.
-- Red diesel stays confined to compatible station tanks.
-- The LP-200 shares physical tool pickup and parking. ADS_BarrelPallet
-- owns its sockets and ADS_VehicleToolBox retains the mounted item. Refills
-- move the selected drum's fluid and proportional purchase cost by FillUnit.
-- Other mods fill canisters from their own stock through fillCanister.
-- Spare parts boxes, single grease cartridges, chain-oil bottles and lever
-- oilers use the same firm grip. Their carry proxies copy the held visual.
-- Loose supply markers describe the native hands target without routing clicks
-- through the separate pallet extraction action.
-- Loose canisters join the shared dealer handover registry through their
-- service-material lifecycle; retail/resale volume and quality share one price rule.
-- The mod's store category inherits the native pallets category type once it
-- loads, keeping physical supplies and hand tools together under maintenance.
-- UTTO serves the transmission (and work hydraulics on a shared circuit), HVLP 46
-- serves separate work hydraulics. A header may specify UTTO for its own tank,
-- which then accepts the UTTO canister at its hydraulic service point.
ADS_Canisters = ADS_Canisters or {}

local M = ADS_Canisters

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

local MOD_NAME = g_currentModName
local MOD_DIRECTORY = g_currentModDirectory
local MATERIAL_SPEC = "spec_" .. MOD_NAME .. ".adsServiceMaterial"
local CANISTER_TYPE = MOD_NAME .. ".adsCanister"

M.HAND_TOOL_FILENAME = MOD_DIRECTORY .. "objects/canister/canisterHand.xml"
M.HAND_TOOL_SPEC_NAME = "spec_" .. MOD_NAME .. ".adsCanisterHandTool"
M.FILL_UNIT_INDEX = 1
M.TITLE_KEY = "ads_canister_title"
M.STORE_CATEGORY_NAME = "adsVehicleMaintenance"

-- Texts the engine resolves without our mod environment (FillUnit
-- #unitTextOverride: the shop reads it with the engine's g_i18n:getText, the
-- vehicle HUD through g_i18n:convertText without customEnv), so they must also
-- exist in the global text table. Inside a mod, g_i18n is the mod's own i18n
-- chained to the engine's one; its setText stays in the mod table.
-- The fill type titles of the grease, oil and coolant types are read by the engine as well.
M.GLOBAL_TEXT_KEYS = {
    "ads_unit_gram_short",
    "ads_unit_ml_short",
    "ads_filltype_chain_oil",
    "ads_lever_oiler_name",
    "ads_chain_oil_bottle_name",
    "ads_chain_oil_box5_name",
    "ads_chain_oil_box10_name",
    "ads_grease_type_lizard",
    "ads_grease_type_original",
    "ads_grease_type_premium",
    "ads_fillType_motor_oil_lizard",
    "ads_fillType_motor_oil_original",
    "ads_fillType_motor_oil_premium",
    "ads_fillType_coolant_lizard",
    "ads_fillType_coolant_original",
    "ads_fillType_coolant_premium",
    "ads_fillType_utto_oil_lizard",
    "ads_fillType_utto_oil_original",
    "ads_fillType_utto_oil_premium",
    "ads_fillType_hydraulic_oil_lizard",
    "ads_fillType_hydraulic_oil_original",
    "ads_fillType_hydraulic_oil_premium",
    "ads_fillType_gear_oil_lizard",
    "ads_fillType_gear_oil_original",
    "ads_fillType_gear_oil_premium",
    -- Native finance screens and money notifications also read the global table.
    "finance_adsElectricityCosts",
    "ads_electricityExpense"
}

--- Every i18n object reachable from the mod's g_i18n: the mod table itself,
--- its globalI18N link, the __index chain and the root environment's g_i18n.
local function collectI18nObjects()
    local objects, seen = {}, {}
    local function add(object)
        if type(object) == "table" and not seen[object] then
            seen[object] = true
            objects[#objects + 1] = object
        end
    end

    add(g_i18n)
    add(rawget(g_i18n, "globalI18N"))
    local current = g_i18n
    for _ = 1, 4 do
        local meta = getmetatable(current)
        local parent = type(meta) == "table" and meta.__index or nil
        if type(parent) ~= "table" then
            break
        end
        add(parent)
        add(rawget(parent, "globalI18N"))
        current = parent
    end
    if getfenv ~= nil then
        local ok, rootEnv = pcall(getfenv, 0)
        if ok and type(rootEnv) == "table" then
            add(rawget(rootEnv, "g_i18n"))
        end
    end
    return objects
end

function M.exposeGlobalTexts()
    if g_i18n == nil or (g_i18n.hasText ~= nil and not g_i18n:hasText(M.GLOBAL_TEXT_KEYS[1])) then
        return false
    end

    local objects = collectI18nObjects()
    local written = 0
    for _, key in ipairs(M.GLOBAL_TEXT_KEYS) do
        local text = g_i18n:getText(key)
        for _, object in ipairs(objects) do
            local texts = rawget(object, "texts")
            if type(texts) == "table" then
                texts[key] = text
                written = written + 1
            elseif object ~= g_i18n and type(rawget(object, "setText")) ~= "function"
                and type(object.setText) == "function" and pcall(object.setText, object, key, text) then
                -- an i18n instance without a plain texts table (class tables
                -- in the chain carry setText themselves and are skipped)
                written = written + 1
            end
        end
    end
    if Logging ~= nil and Logging.info ~= nil then
        Logging.info("[ADS] Global texts exposed: %d key(s) into %d of %d i18n table(s)",
            #M.GLOBAL_TEXT_KEYS, written, #objects)
    end
    return written > 0
end

M.exposeGlobalTexts()

-- Server feedback shown to the requesting player when a grip is refused.
M.FEEDBACK = {
    -- Keep the existing 5-bit wire values and install block base.
    POUR_WO8_BUSY = 0,
    UNAVAILABLE = 1,
    HANDS_FULL = 2,
    POUR_CANISTER_EMPTY = 3,
    POUR_NO_VEHICLE = 4,
    POUR_NOT_APPLICABLE = 5,
    POUR_ALREADY_MAX = 6,
    POUR_REACHED_MAX = 7,
    POUR_CANISTER_EMPTIED = 8,
    POUR_ENGINE_RUNNING = 9,
    -- Part install results.
    INSTALL_SUCCESS = 10,
    INSTALL_FAILED = 11,
    -- Grip refusals of a loose part (must not speak about a canister).
    PART_UNAVAILABLE = 12,
    PART_HANDS_FULL = 13,
    -- Grip refusals of a tool item (grease gun).
    TOOL_UNAVAILABLE = 14,
    TOOL_HANDS_FULL = 15,
    FOR_SALE = 16,
    -- A repair contract the customer has not approved yet.
    CONTRACT_LOCKED = 17,
    -- HVLP hydraulic oil at a machine whose work hydraulics run on the UTTO.
    POUR_SHARED_HYDRAULIC = 18,
    -- The system is at the overfill ceiling: the pour goes on, the rest spills.
    POUR_OVERFLOW = 19,
    POUR_DRUM_FULL = 20,
    POUR_DRUM_MISMATCH = 21,
    -- The install block reasons travel as INSTALL_BLOCK_BASE +
    -- ADS_Consumables.PART_BLOCK_REASONS (22..31 with 5 feedback bits). The
    -- range stays above every plain code, so a new block reason never lands
    -- on another message.
    INSTALL_BLOCK_BASE = 21
}

local FEEDBACK_TEXT_KEYS = {
    [M.FEEDBACK.POUR_WO8_BUSY] = "ads_wo8_refill_busy",
    [M.FEEDBACK.UNAVAILABLE] = "ads_canister_unavailable",
    [M.FEEDBACK.HANDS_FULL] = "ads_canister_hands_full",
    [M.FEEDBACK.POUR_CANISTER_EMPTY] = "ads_canister_pour_empty",
    [M.FEEDBACK.POUR_NO_VEHICLE] = "ads_canister_pour_no_vehicle",
    [M.FEEDBACK.POUR_NOT_APPLICABLE] = "ads_canister_pour_not_applicable",
    [M.FEEDBACK.POUR_ALREADY_MAX] = "ads_canister_pour_already_max",
    [M.FEEDBACK.POUR_REACHED_MAX] = "ads_canister_pour_reached_max",
    [M.FEEDBACK.POUR_CANISTER_EMPTIED] = "ads_canister_pour_emptied",
    [M.FEEDBACK.POUR_ENGINE_RUNNING] = "ads_canister_pour_engine_running",
    [M.FEEDBACK.INSTALL_SUCCESS] = "ads_part_install_success",
    [M.FEEDBACK.INSTALL_FAILED] = "ads_part_install_failed",
    [M.FEEDBACK.PART_UNAVAILABLE] = "ads_part_unavailable",
    [M.FEEDBACK.PART_HANDS_FULL] = "ads_part_hands_full",
    [M.FEEDBACK.TOOL_UNAVAILABLE] = "ads_tool_unavailable",
    [M.FEEDBACK.TOOL_HANDS_FULL] = "ads_tool_hands_full",
    [M.FEEDBACK.FOR_SALE] = "ads_ws_error_vehicleForSale",
    [M.FEEDBACK.CONTRACT_LOCKED] = "ads_ws_error_contractNotAuthorized",
    [M.FEEDBACK.POUR_SHARED_HYDRAULIC] = "ads_canister_pour_shared_hydraulic",
    [M.FEEDBACK.POUR_OVERFLOW] = "ads_canister_pour_overflow",
    [M.FEEDBACK.POUR_DRUM_FULL] = "ads_waste_pump_full",
    [M.FEEDBACK.POUR_DRUM_MISMATCH] = "ads_drum_pump_mismatch"
}

-- Below this many liters a canister counts as empty and a system as full.
local LITERS_EPSILON = 0.001

function M.isEmptyVolume(liters)
    return liters <= LITERS_EPSILON
end

-- Single source of truth for canister fluids: which consumable a fill type
-- serves, its quality tier, and which body/label the hand proxy shows.
-- Node names are i3dMapping ids of objects/canister/canisterHand.xml.
M.FLUIDS = {
    ADS_MOTOR_OIL_LIZARD = { consumableKey = "motorOil", tier = "LIZARD", bodyNode = "bodyMotor", labelNode = "labelMotorLizard" },
    ADS_MOTOR_OIL_ORIGINAL = { consumableKey = "motorOil", tier = "ORIGINAL", bodyNode = "bodyMotor", labelNode = "labelMotorOriginal" },
    ADS_MOTOR_OIL_PREMIUM = { consumableKey = "motorOil", tier = "PREMIUM", bodyNode = "bodyMotor", labelNode = "labelMotorPremium" },

    ADS_UTTO_OIL_LIZARD = { consumableKey = "transmissionHydraulicOil", tier = "LIZARD", bodyNode = "bodyUtto", labelNode = "labelUttoLizard" },
    ADS_UTTO_OIL_ORIGINAL = { consumableKey = "transmissionHydraulicOil", tier = "ORIGINAL", bodyNode = "bodyUtto", labelNode = "labelUttoOriginal" },
    ADS_UTTO_OIL_PREMIUM = { consumableKey = "transmissionHydraulicOil", tier = "PREMIUM", bodyNode = "bodyUtto", labelNode = "labelUttoPremium" },

    ADS_HYDRAULIC_OIL_LIZARD = { consumableKey = "hydraulicOil", tier = "LIZARD", bodyNode = "bodyHydraulic", labelNode = "labelHydraulicLizard" },
    ADS_HYDRAULIC_OIL_ORIGINAL = { consumableKey = "hydraulicOil", tier = "ORIGINAL", bodyNode = "bodyHydraulic", labelNode = "labelHydraulicOriginal" },
    ADS_HYDRAULIC_OIL_PREMIUM = { consumableKey = "hydraulicOil", tier = "PREMIUM", bodyNode = "bodyHydraulic", labelNode = "labelHydraulicPremium" },

    ADS_GEAR_OIL_LIZARD = { consumableKey = "gearOil", tier = "LIZARD", bodyNode = "bodyHydraulic", labelNode = "labelHydraulicLizard" },
    ADS_GEAR_OIL_ORIGINAL = { consumableKey = "gearOil", tier = "ORIGINAL", bodyNode = "bodyHydraulic", labelNode = "labelHydraulicOriginal" },
    ADS_GEAR_OIL_PREMIUM = { consumableKey = "gearOil", tier = "PREMIUM", bodyNode = "bodyHydraulic", labelNode = "labelHydraulicPremium" },

    ADS_COOLANT_LIZARD = { consumableKey = "coolant", tier = "LIZARD", bodyNode = "bodyCoolant", labelNode = "labelCoolantLizard" },
    ADS_COOLANT_ORIGINAL = { consumableKey = "coolant", tier = "ORIGINAL", bodyNode = "bodyCoolant", labelNode = "labelCoolantOriginal" },
    ADS_COOLANT_PREMIUM = { consumableKey = "coolant", tier = "PREMIUM", bodyNode = "bodyCoolant", labelNode = "labelCoolantPremium" }
}

-- Used fluids an emptied canister can hold as well. They are no service fluid:
-- everything that refills, sells or counts stock asks getFluidInfo and does not
-- see them. consumableKey is the inventory group, visualKey the stream and sound.
M.WASTE_FLUIDS = {
    ADS_USED_OIL = { consumableKey = "usedOil", visualKey = "motorOil", isWaste = true, icon = "images/icons/inventory/usedOil.dds" },
    ADS_USED_COOLANT = { consumableKey = "usedFluids", visualKey = "coolant", isWaste = true, icon = "images/icons/inventory/usedFluids.dds" }
}

local DIESEL_CONTENT = { consumableKey = "diesel", isFuel = true }

-- Shop canisters select quality by fillUnit configuration index. The standard
-- size below matches the 10 l item/multi-purchase XMLs; larger retail items
-- override capacity in SHOP_ITEMS and carry their own hand proxy.
M.CANISTER_CAPACITY_LITERS = 10
M.QUALITY_BY_FILL_UNIT_CONFIG = { "LIZARD", "ORIGINAL", "PREMIUM" }

-- Fixed-size parts (ADS_ConsumablePack): size grade = "design" configuration
-- index, quality = "design2" configuration index (same order as above).
M.GRADE_BY_DESIGN_CONFIG = { "S", "M", "L" }

-- Store items whose price follows the workshop price per litre. Paths are
-- relative to the mod directory. Capacity overrides keep retail pricing;
-- liters marks drums, which use the bulk discount instead.
local SHOP_ITEMS = {
    ["objects/dieselCan20/dieselCan20.xml"] = {
        nativeDiesel = true, handTool = "objects/dieselCan20/dieselCan20Hand.xml",
        materialSlotName = "dieselCan20Paint", paintNodes = {"bodyDiesel"}
    },
    ["objects/canister/items/motorOil.xml"] = { consumableKey = "motorOil" },
    ["objects/canister/items/motorOil30.xml"] = {
        consumableKey = "motorOil", capacity = 30,
        handTool = "objects/canister/canister30Hand.xml"
    },
    ["objects/canister/items/uttoOil30.xml"] = {
        consumableKey = "transmissionHydraulicOil", capacity = 30,
        handTool = "objects/canister/canister30UttoHand.xml"
    },
    ["objects/canister/items/hydraulicOil30.xml"] = {
        consumableKey = "hydraulicOil", capacity = 30,
        handTool = "objects/canister/canister30HydraulicHand.xml"
    },
    ["objects/canister/items/coolant30.xml"] = {
        consumableKey = "coolant", capacity = 30,
        handTool = "objects/canister/canister30CoolantHand.xml"
    },
    ["objects/canister/items/uttoOil.xml"] = { consumableKey = "transmissionHydraulicOil" },
    ["objects/canister/items/hydraulicOil.xml"] = { consumableKey = "hydraulicOil" },
    ["objects/canister/items/coolant.xml"] = { consumableKey = "coolant" },
    ["objects/canister/multipurchase/buy_motorOil.xml"] = { consumableKey = "motorOil", isMultiPurchase = true },
    ["objects/canister/multipurchase/buy_uttoOil.xml"] = { consumableKey = "transmissionHydraulicOil", isMultiPurchase = true },
    ["objects/canister/multipurchase/buy_hydraulicOil.xml"] = { consumableKey = "hydraulicOil", isMultiPurchase = true },
    ["objects/canister/multipurchase/buy_coolant.xml"] = { consumableKey = "coolant", isMultiPurchase = true },
    ["objects/canister/multipurchase/buy_motorOil30.xml"] = { consumableKey = "motorOil", capacity = 30, isMultiPurchase = true },
    ["objects/canister/multipurchase/buy_uttoOil30.xml"] = { consumableKey = "transmissionHydraulicOil", capacity = 30, isMultiPurchase = true },
    ["objects/canister/multipurchase/buy_hydraulicOil30.xml"] = { consumableKey = "hydraulicOil", capacity = 30, isMultiPurchase = true },
    ["objects/canister/multipurchase/buy_coolant30.xml"] = { consumableKey = "coolant", capacity = 30, isMultiPurchase = true },
    ["objects/canister/pallets/motorOil10.xml"] = { consumableKey = "motorOil", capacity = 10, isMultiPurchase = true },
    ["objects/canister/pallets/uttoOil10.xml"] = { consumableKey = "transmissionHydraulicOil", capacity = 10, isMultiPurchase = true },
    ["objects/canister/pallets/hydraulicOil10.xml"] = { consumableKey = "hydraulicOil", capacity = 10, isMultiPurchase = true },
    ["objects/canister/pallets/coolant10.xml"] = { consumableKey = "coolant", capacity = 10, isMultiPurchase = true },
    ["objects/canister/pallets/motorOil30.xml"] = { consumableKey = "motorOil", capacity = 30, isMultiPurchase = true },
    ["objects/canister/pallets/uttoOil30.xml"] = { consumableKey = "transmissionHydraulicOil", capacity = 30, isMultiPurchase = true },
    ["objects/canister/pallets/hydraulicOil30.xml"] = { consumableKey = "hydraulicOil", capacity = 30, isMultiPurchase = true },
    ["objects/canister/pallets/coolant30.xml"] = { consumableKey = "coolant", capacity = 30, isMultiPurchase = true },
    -- Barrel pallets (ADS_BarrelPallet): 200 l per drum, drum count = multipleItemPurchaseAmount.
    -- The shop entry is buy_<fluid>.xml (ADS_GreasePurchase): 1-2 drums spawn the euro pallet
    -- <fluid>Small.xml, 3-4 drums the double pallet <fluid>.xml; the item files price the spawned items.
    ["objects/oilBarrel/buy_motorOil.xml"] = { consumableKey = "motorOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/buy_uttoOil.xml"] = { consumableKey = "transmissionHydraulicOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/buy_hydraulicOil.xml"] = { consumableKey = "hydraulicOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/buy_coolant.xml"] = { consumableKey = "coolant", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/motorOilSmall.xml"] = { consumableKey = "motorOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/uttoOilSmall.xml"] = { consumableKey = "transmissionHydraulicOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/hydraulicOilSmall.xml"] = { consumableKey = "hydraulicOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/coolantSmall.xml"] = { consumableKey = "coolant", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/motorOil.xml"] = { consumableKey = "motorOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/uttoOil.xml"] = { consumableKey = "transmissionHydraulicOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/hydraulicOil.xml"] = { consumableKey = "hydraulicOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/coolant.xml"] = { consumableKey = "coolant", isMultiPurchase = true, liters = 200 },
    ["objects/canister/items/gearOil30.xml"] = {
        consumableKey = "gearOil", capacity = 30,
        handTool = "objects/canister/canister30GearHand.xml"
    },
    ["objects/canister/items/gearOil.xml"] = { consumableKey = "gearOil", handTool = "objects/canister/canister10GearHand.xml" },
    ["objects/canister/multipurchase/buy_gearOil.xml"] = { consumableKey = "gearOil", isMultiPurchase = true },
    ["objects/canister/multipurchase/buy_gearOil30.xml"] = { consumableKey = "gearOil", capacity = 30, isMultiPurchase = true },
    ["objects/canister/pallets/gearOil10.xml"] = { consumableKey = "gearOil", capacity = 10, isMultiPurchase = true },
    ["objects/canister/pallets/gearOil30.xml"] = { consumableKey = "gearOil", capacity = 30, isMultiPurchase = true },
    ["objects/oilBarrel/buy_gearOil.xml"] = { consumableKey = "gearOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/gearOilSmall.xml"] = { consumableKey = "gearOil", isMultiPurchase = true, liters = 200 },
    ["objects/oilBarrel/gearOil.xml"] = { consumableKey = "gearOil", isMultiPurchase = true, liters = 200 },
    -- Fixed-size parts: price per grade x quality from ADS_Maintenance.getGradedConsumablePrice.
    ["objects/battery/battery.xml"] = { gradedTargetId = "battery", isMultiPurchase = true },
    ["objects/airFilterBox/airFilterBox.xml"] = { gradedTargetId = "airFilter", isMultiPurchase = true },
    -- Bare filter element taken out of a vehicle (not sold in the shop).
    ["objects/airFilter/airFilter.xml"] = { gradedTargetId = "airFilter", isMultiPurchase = true },
    -- Grease cartridges: fixed price per quality tier (CONSUMABLE_PRICING.GREASE_CARTRIDGES) x
    -- cartridge count; boxes (more than one cartridge) get the GREASE_BOX_PRICE_MULTIPLIER
    -- discount. The shop entry is buy_greaseCartridge.xml (amount 1 / 5 / 10 = name of the
    -- amount configuration); the item files price the spawned items.
    ["objects/greaseCartridge/greaseCartridge.xml"] = {
        greaseCartridge = true, cartridgeCount = 1, carryPose = "GREASE_CARTRIDGE_HAND"
    },
    ["objects/greaseCartridge/greaseCartridgeBox5.xml"] = { greaseCartridge = true, cartridgeCount = 5 },
    ["objects/greaseCartridge/greaseCartridgeBox.xml"] = { greaseCartridge = true, cartridgeCount = 10 },
    ["objects/greaseCartridge/buy_greaseCartridge.xml"] = { greaseCartridge = true, isMultiPurchase = true },
    ["objects/chainService/chainOil.xml"] = {
        bottleCount = 1, handTool = "objects/chainService/chainOilHand.xml", carryPose = "CHAIN_OIL_BOTTLE_HAND",
        mlTitle = "ads_filltype_chain_oil"
    },
    ["objects/chainService/chainOilBox5.xml"] = { bottleCount = 5 },
    ["objects/chainService/chainOilBox10.xml"] = { bottleCount = 10 },
    ["objects/chainService/buy_chainOil.xml"] = { chainOilPurchase = true }
}

-- Tools that exist as physical objects (a plain pallet vehicle) and work
-- from a firm grip: the store item XML maps to the hand proxy that is handed
-- out instead. The proxy carries the tool function itself (adsHandTools);
-- here the item is only parked like a canister. Paths are relative to the
-- mod directory.
-- paintNodes: i3d mappings of the painted meshes on both models.
-- materialIndex: painted subset (defaults to 0); caseSlot: place in the case.
-- groundRescue: return this loose tool to the surface if it sinks through terrain.
local TOOL_ITEMS = {
    ["objects/chainService/leverOiler.xml"] = {
        handTool = "objects/chainService/leverOilerHand.xml",
        icon = "images/icons/service/leverOiler.dds",
        carryPose = "LEVER_OILER_HAND", mlTitle = "ads_lever_oiler_name"
    },
    ["objects/drumPump/drumPumpItem.xml"] = {
        handTool = "objects/drumPump/drumPumpHand.xml",
        icon = "images/icons/service/jack/pump.dds",
        materialSlotName = "adsDrumPumpPaint",
        materialIndex = 1,
        paintNodes = { "pumpBody", "leverVisual" },
        drumPump = true,
        groundRescue = true
    },
    ["objects/jumperCables/jumperCablesItem.xml"] = {
        handTool = "objects/jumperCables/jumperCablesHand.xml",
        icon = "images/icons/service/jumperCables.dds"
    },
    ["objects/airGun/airGunItem.xml"] = {
        handTool = "objects/airGun/vehicleAirBlowerHand.xml",
        icon = "images/icons/service/radial/airBlower.dds",
        -- Housing color from the item's baseColor (tinted in ADS_HandTools), copied to the proxy.
        materialIndex = 1,
        paintNodes = { "gunVisual" }
    },
    ["objects/greaseGun/greaseGunItem.xml"] = {
        handTool = "objects/greaseGun/greaseGunHand.xml",
        materialSlotName = "adsGreaseGun_mat",
        paintNodes = { "body" }
    },
    ["objects/toolBox/impactWrenchItem.xml"] = {
        handTool = "objects/toolBox/impactWrench.xml",
        materialSlotName = "adsImpactWrench_mat",
        paintNodes = { "body" },
        caseSlot = 1
    },
    ["objects/toolBox/ratchetItem.xml"] = {
        handTool = "objects/toolBox/ratchet.xml",
        materialSlotName = "adsToolAccent_mat",
        paintNodes = { "accentUpper" },
        caseSlot = 2,
        groundRescue = true
    },
    ["objects/toolBox/filterPliersItem.xml"] = {
        handTool = "objects/toolBox/filterPliers.xml",
        materialSlotName = "adsToolAccent_mat",
        paintNodes = { "accentLower", "accentUpper" },
        caseSlot = 3,
        groundRescue = true
    },
    ["objects/batteryTester/batteryTesterItem.xml"] = {
        handTool = "objects/batteryTester/batteryTesterHand.xml",
        icon = "images/icons/service/batteryTester.dds",
        materialSlotName = "adsBatteryTesterTrim",
        materialIndex = 1,
        paintNodes = { "testerBody" },
        caseSlot = 4
    }
}
-- Field service case places: item XML of each case tool (ADS_ToolCase).
M.CASE_TOOL_ITEMS = {
    "objects/toolBox/impactWrenchItem.xml",
    "objects/toolBox/ratchetItem.xml",
    "objects/toolBox/filterPliersItem.xml"
}
local caseToolHands = nil

local shopItemsByFilename = nil

local function getShopItemDefinition(filename)
    if filename == nil then
        return nil
    end

    if shopItemsByFilename == nil then
        shopItemsByFilename = {}
        for path, definition in pairs(SHOP_ITEMS) do
            shopItemsByFilename[string.lower(string.gsub(MOD_DIRECTORY .. path, "\\", "/"))] = definition
        end
    end

    return shopItemsByFilename[string.lower(string.gsub(filename, "\\", "/"))]
end

local function getShopVehicleDefinition(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.customEnvironment ~= MOD_NAME then return nil end
    return getShopItemDefinition(vehicle.configFileName)
end

local function getShopCarryPose(vehicle)
    local definition = getShopVehicleDefinition(vehicle)
    return definition ~= nil and definition.carryPose or nil
end

-- ==========================================================
--                           STATE
-- ==========================================================

-- Canisters currently removed from the world while a player holds their
-- proxy. Server: { player, handTool, isPending }. Clients: true.
-- Weak keys so deleted vehicles never keep entries alive across missions.
local serverParked = setmetatable({}, { __mode = "k" })
local localParked = setmetatable({}, { __mode = "k" })
local pendingParkStates = setmetatable({}, { __mode = "k" })
local pendingParkElapsed = 0

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function log_dbg(...)
    if ADS_Config ~= nil and ADS_Config.DEBUG then
        local args = { ... }
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_CANISTERS] " .. table.concat(args, " "))
    end
end

local function getSetting(name, default)
    local handTools = ADS_Config ~= nil and ADS_Config.HAND_TOOLS or nil
    local value = handTools ~= nil and tonumber(handTools[name]) or nil
    return value or default
end

local function getPlayerPosition(player)
    if player == nil then
        return nil
    end

    if player.getPosition ~= nil then
        local x, y, z = player:getPosition()
        if x ~= nil then
            return x, y, z
        end
    end

    if player.rootNode ~= nil and player.rootNode ~= 0 then
        return getWorldTranslation(player.rootNode)
    end

    return nil
end

local function getDistanceToPlayer(player, x, y, z)
    local px, py, pz = getPlayerPosition(player)
    if px == nil then
        return math.huge
    end

    return MathUtil.vector3Length(px - x, py - y, pz - z)
end

local function getFillTypeName(fillTypeIndex)
    if fillTypeIndex == nil or g_fillTypeManager == nil then
        return nil
    end

    return g_fillTypeManager:getFillTypeNameByIndex(fillTypeIndex)
end

function M.getFactoryFillType(vehicle)
    local fillUnitIndex = M.FILL_UNIT_INDEX
    local fillUnits = vehicle.spec_fillUnit ~= nil and vehicle.spec_fillUnit.fillUnits or nil
    local unit = fillUnits ~= nil and fillUnits[fillUnitIndex] or nil
    if unit ~= nil and unit.startFillTypeIndex ~= nil then
        return unit.startFillTypeIndex
    end
    if vehicle.getFillUnitFirstSupportedFillType ~= nil and (vehicle.spec_fillUnit == nil or unit ~= nil) then
        return vehicle:getFillUnitFirstSupportedFillType(fillUnitIndex)
    end
end

-- ==========================================================
--                        CLASSIFICATION
-- ==========================================================

function M.getFluidInfo(fillTypeIndex)
    return M.FLUIDS[getFillTypeName(fillTypeIndex) or ""]
end

--- Info of any supported content, for code that only moves liquid.
function M.getContentInfo(fillTypeIndex)
    local name = getFillTypeName(fillTypeIndex) or ""
    if name == "DIESEL" then return DIESEL_CONTENT end
    return M.FLUIDS[name] or M.WASTE_FLUIDS[name]
end

function M.isDieselCanister(vehicle)
    local spec = vehicle ~= nil and vehicle[MATERIAL_SPEC] or nil
    if spec ~= nil and spec.isDieselCanister ~= nil then return spec.isDieselCanister end
    local item = vehicle ~= nil and vehicle.customEnvironment == MOD_NAME and getShopItemDefinition(vehicle.configFileName)
    return item and item.nativeDiesel == true or false
end

local function getFactoryFluidInfo(vehicle, fillType)
    local info = M.getFluidInfo(fillType)
    if info ~= nil then return info end
    if M.isDieselCanister(vehicle) and M.getContentInfo(fillType) == DIESEL_CONTENT then return DIESEL_CONTENT end
end

--- Returns fillTypeIndex, fillLevel, capacity, fluidInfo for an ADS canister
--- vehicle, or nil for anything else. With a used fluid in it, fluidInfo.isWaste
--- is set and there is no tier.
function M.getCanisterFluid(vehicle)
    if vehicle == nil or vehicle.isDeleted
        or vehicle.customEnvironment ~= MOD_NAME
        or (ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle))
        or vehicle.getFillUnitFillType == nil then
        return nil
    end

    local fillTypeIndex = vehicle:getFillUnitFillType(M.FILL_UNIT_INDEX)
    local info = M.getFluidInfo(fillTypeIndex)
    local fillLevel = vehicle:getFillUnitFillLevel(M.FILL_UNIT_INDEX) or 0
    if info == nil then
        -- The factory fill type identifies the empty canister and containers
        -- that hold waste or native diesel.
        local factoryFillType = M.getFactoryFillType(vehicle)
        info = getFactoryFluidInfo(vehicle, factoryFillType)
        local contents = info ~= nil and not M.isEmptyVolume(fillLevel) and M.getContentInfo(fillTypeIndex) or nil
        if contents ~= nil and (contents ~= DIESEL_CONTENT or info == DIESEL_CONTENT) then
            info = contents
        else
            fillTypeIndex = factoryFillType
        end
    end
    if info == nil then
        return nil
    end

    local capacity = vehicle:getFillUnitCapacity(M.FILL_UNIT_INDEX) or 0

    -- Barrel pallets and the oil dispenser trolley use the same fill types but are not canisters.
    if capacity > M.CANISTER_CAPACITY_LITERS * 5 then
        return nil
    end

    return fillTypeIndex, fillLevel, capacity, info, M.isEmptyVolume(fillLevel)
end

function M.isCanister(vehicle)
    return M.getCanisterFluid(vehicle) ~= nil
end

function M.isWasteCanister(vehicle)
    local _, _, _, info = M.getCanisterFluid(vehicle)
    return info ~= nil and info.isWaste == true
end

local toolItemsByFilename = nil

local function getToolItemDefinition(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.customEnvironment ~= MOD_NAME
        or vehicle.configFileName == nil then
        return nil
    end

    if toolItemsByFilename == nil then
        toolItemsByFilename = {}
        for path, definition in pairs(TOOL_ITEMS) do
            toolItemsByFilename[string.lower(MOD_DIRECTORY .. path):gsub("\\", "/")] = definition
        end
    end

    return toolItemsByFilename[string.lower(vehicle.configFileName):gsub("\\", "/")]
end

function M.isDrumPump(vehicle)
    local definition = getToolItemDefinition(vehicle)
    return definition ~= nil and definition.drumPump == true
end

--- Physical tool items used from a firm grip (grease gun, case tools).
function M.isToolItem(vehicle)
    return getToolItemDefinition(vehicle) ~= nil
end

local AIR_GUN_ITEM_FILENAME = string.lower(MOD_DIRECTORY .. "objects/airGun/airGunItem.xml"):gsub("\\", "/")

--- The shop blow gun for a machine's own compressed air (objects/airGun/airGunItem.xml).
function M.isAirGunItem(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and vehicle.configFileName ~= nil
        and string.lower(vehicle.configFileName):gsub("\\", "/") == AIR_GUN_ITEM_FILENAME
end

--- A single grease cartridge of this mod (greaseCartridge.xml); boxes of cartridges are not.
function M.isGreaseCartridgeItem(vehicle)
    local definition = getShopVehicleDefinition(vehicle)
    return definition ~= nil and definition.greaseCartridge == true and definition.cartridgeCount == 1
end

function M.isLeverOilerItem(vehicle)
    local definition = getToolItemDefinition(vehicle)
    return definition ~= nil and definition.carryPose == "LEVER_OILER_HAND"
end

function M.isChainOilBottle(vehicle)
    local definition = getShopVehicleDefinition(vehicle)
    return definition ~= nil and definition.bottleCount == 1
end

M.CARTRIDGE_HAND_FILENAME = MOD_DIRECTORY .. "objects/greaseCartridge/greaseCartridgeHand.xml"
-- The drain pan pours its waste through its own hand specialization (ADS_DrainPanHandTool).
M.DRAIN_PAN_HAND_FILENAME = MOD_DIRECTORY .. "objects/drainPan/drainPanHand.xml"

--- Standalone icon for the physical tool in the storage menus.
function M.getToolItemIcon(vehicle)
    local definition = getToolItemDefinition(vehicle)
    return definition ~= nil and definition.icon or nil
end

--- Copy instance paint from a configured item to a hand or storage model.
function M.copyToolItemPaint(item, resolveTarget)
    if item == nil or item.isDeleted or item.components == nil or item.i3dMappings == nil then return end
    local definition = getToolItemDefinition(item) or getShopItemDefinition(item.configFileName)
    local index = definition and definition.materialIndex or 0
    for _, mapping in ipairs(definition and definition.paintNodes or { "body" }) do
        local source = item.i3dMappings[mapping] ~= nil
            and I3DUtil.indexToObject(item.components, mapping, item.i3dMappings) or nil
        local target = resolveTarget(mapping)
        if source ~= nil and source ~= 0 and target ~= nil and target ~= 0 then
            local material = getMaterial(source, index)
            local defaultMaterial = getMaterial(target, index)
            local r, g, b, a
            if getHasShaderParameter ~= nil and getHasShaderParameter(source, "colorScale", index) then
                r, g, b, a = getShaderParameter(source, "colorScale", index)
            end
            -- Some tools have moving parts under the body that share its atlas.
            local function apply(node)
                if getHasClassId(node, ClassIds.SHAPE) and getMaterial(node, index) == defaultMaterial then
                    setMaterial(node, material, index)
                    if r ~= nil and getHasShaderParameter(node, "colorScale", index) then
                        setShaderParameter(node, "colorScale", r, g, b, a, false, index)
                    end
                end
                for i = 0, getNumOfChildren(node) - 1 do
                    apply(getChildAt(node, i))
                end
            end
            apply(target)
        end
    end
end

--- Place of a case tool item in the field service case, or nil.
function M.getCaseToolSlot(vehicle)
    local definition = getToolItemDefinition(vehicle)
    return definition ~= nil and definition.caseSlot or nil
end

--- Whether a hand tool is the firm-grip proxy of a case tool.
function M.isCaseToolHandTool(handTool)
    local filename = handTool ~= nil and handTool.configFileName or nil
    if type(filename) ~= "string" then return false end
    if caseToolHands == nil then
        caseToolHands = {}
        for _, definition in pairs(TOOL_ITEMS) do
            if definition.caseSlot ~= nil then
                caseToolHands[string.lower(MOD_DIRECTORY .. definition.handTool):gsub("\\", "/")] = true
            end
        end
    end
    return caseToolHands[string.lower(filename):gsub("\\", "/")] == true
end

--- Objects that can be taken into a firm grip: ADS canisters, single
--- consumable parts, filters and parts boxes, cartridges and bottles, tool
--- items, the portable drain pan and an empty loose drum.
function M.isGrippable(vehicle)
    return M.isCanister(vehicle)
        or M.isToolItem(vehicle)
        or (ADS_DrainPan ~= nil and ADS_DrainPan.isPan(vehicle))
        or getShopCarryPose(vehicle) ~= nil
        or (ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isGrippable(vehicle))
        or (ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isGrippable(vehicle))
        or (ADS_BarrelPallet ~= nil and ADS_BarrelPallet.isCarryable(vehicle))
end

local function isGripTarget(vehicle)
    return M.isGrippable(vehicle)
        or (ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isExtractablePallet(vehicle))
end

--- Hand proxy XML for a grippable object.
function M.getHandToolFilenameFor(vehicle)
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle) then
        return ADS_ConsumablePack.getHandToolFilename(vehicle)
    end
    local boxHand = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.getHandToolFilename(vehicle) or nil
    if boxHand ~= nil then
        return boxHand
    end
    if M.isGreaseCartridgeItem(vehicle) then
        return M.CARTRIDGE_HAND_FILENAME
    end
    if ADS_BarrelPallet ~= nil and ADS_BarrelPallet.isLooseDrum(vehicle) then
        return ADS_BarrelPallet.HAND_TOOL_FILENAME
    end
    if ADS_DrainPan ~= nil and ADS_DrainPan.isPan(vehicle) then
        return M.DRAIN_PAN_HAND_FILENAME
    end
    local toolItem = getToolItemDefinition(vehicle)
    if toolItem ~= nil then
        return MOD_DIRECTORY .. toolItem.handTool
    end
    local canisterItem = getShopVehicleDefinition(vehicle)
    if canisterItem ~= nil and canisterItem.handTool ~= nil then
        return MOD_DIRECTORY .. canisterItem.handTool
    end
    return M.HAND_TOOL_FILENAME
end

--- Client: show the held item under a carry proxy's grip node.
--- The proxy has no model of its own; the copy follows the item's current look.
function M.applyCarryVisuals(item, handTool, gripNode)
    if handTool == nil or not handTool.isClient or item == nil or item.isDeleted
        or (ADS_Utils ~= nil and ADS_Utils.isHeadlessServer ~= nil and ADS_Utils.isHeadlessServer()) then return end
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(item) then
        ADS_SparePartsBox.applyCarryVisuals(item, handTool, gripNode)
        return
    end
    if ADS_BarrelPallet ~= nil and ADS_BarrelPallet.isLooseDrum(item) then
        ADS_BarrelPallet.applyCarryVisuals(item, handTool, gripNode)
        return
    end
    if handTool.adsCarryVisual ~= nil
        or item.i3dMappings == nil or item.i3dMappings.visual == nil then return end
    local definition = getToolItemDefinition(item) or getShopVehicleDefinition(item)
    if definition == nil or definition.carryPose == nil then return end
    local visual = I3DUtil.indexToObject(item.components, "visual", item.i3dMappings)
    if visual == nil or visual == 0 then return end
    local pose = ADS_Config.HAND_TOOLS[definition.carryPose] or {}
    handTool.adsCarryMlTitle = definition.mlTitle
    local offset, rotation = pose.OFFSET or {0, 0, 0}, pose.ROTATION or {0, 0, 0}
    local root = createTransformGroup("heldItem")
    link(gripNode, root)
    setTranslation(root, offset[1], offset[2], offset[3])
    setRotation(root, math.rad(rotation[1]), math.rad(rotation[2]), math.rad(rotation[3]))
    -- Cloning the current visual keeps a cartridge's configured label visible.
    local copy = clone(visual, false, false, false)
    if copy ~= nil and copy ~= 0 then
        link(root, copy)
        setTranslation(copy, 0, 0, 0)
        setVisibility(copy, true)
        if definition.carryPose == "LEVER_OILER_HAND" and adsHandTools ~= nil then
            adsHandTools.bindOilerVisual(handTool, gripNode, copy)
        end
    end
    handTool.adsCarryVisual = root
end

function M.clearCarryVisuals(item, handTool)
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(item) then
        ADS_SparePartsBox.clearCarryVisuals(item, handTool)
    end
    if handTool ~= nil and handTool.adsCarryVisual ~= nil then
        if adsHandTools ~= nil and adsHandTools.unbindOilerVisual ~= nil then adsHandTools.unbindOilerVisual(handTool) end
        if entityExists(handTool.adsCarryVisual) then delete(handTool.adsCarryVisual) end
        handTool.adsCarryVisual = nil
        handTool.adsCarryMlTitle = nil
    end
end

--- Input texts: canisters keep their own wording, parts and tools use a neutral one.
function M.getTakeInHandText(vehicle)
    if ADS_GreaseBox ~= nil and ADS_GreaseBox.hasCartridge(vehicle) then
        return string.format(g_i18n:getText("ads_vehicle_toolbox_take"), g_i18n:getText("ads_grease_cartridge_name"))
    end
    if ADS_GreaseBox ~= nil and ADS_GreaseBox.hasBottle(vehicle) then
        return string.format(g_i18n:getText("ads_vehicle_toolbox_take"), g_i18n:getText("ads_chain_oil_bottle_name"))
    end
    local canister = M.isCanister(vehicle)
        or (ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isCanisterPallet(vehicle))
    return g_i18n:getText(canister and "ads_canister_take_in_hand" or "ads_part_take_in_hand")
end

function M.getPutDownText(handTool)
    local spec = handTool ~= nil and handTool[M.HAND_TOOL_SPEC_NAME] or nil
    return g_i18n:getText((spec == nil or spec.canPour) and "ads_canister_put_down" or "ads_part_put_down")
end

function M.isCanisterHandTool(handTool)
    return handTool ~= nil and handTool[M.HAND_TOOL_SPEC_NAME] ~= nil
end

local function getCarriedCanisterHandTool(player)
    if player == nil or player.carriedHandTools == nil then
        return nil
    end

    for _, handTool in ipairs(player.carriedHandTools) do
        -- A released proxy only waits for its deferred deletion.
        if M.isCanisterHandTool(handTool) and not handTool.isDeleted
            and not handTool[M.HAND_TOOL_SPEC_NAME].isReleased then
            return handTool
        end
    end

    return nil
end

--- Whether the player's hands are free for a canister or part proxy: on
--- foot, no proxy carried and (server) no grip in flight.
--- exceptHandTool: a proxy the caller releases first (the filter pliers
--- put down before the removed filter is taken).
function M.canTakeIntoHands(player, exceptHandTool)
    if player == nil or player.isDeleted == true then
        return false
    end
    if player.getIsInVehicle ~= nil and player:getIsInVehicle() then
        return false
    end
    local carried = getCarriedCanisterHandTool(player)
    if carried ~= nil and carried ~= exceptHandTool then
        return false
    end
    for parkedVehicle, entry in pairs(serverParked) do
        if not parkedVehicle.isDeleted and entry.player == player
            and (exceptHandTool == nil or entry.handTool ~= exceptHandTool) then
            return false
        end
    end
    return true
end

local function getHandsHeldNode(player)
    local hands = player ~= nil and player.hands or nil
    local handsSpec = hands ~= nil and hands.spec_hands or nil
    return handsSpec ~= nil and handsSpec.heldItemNode or nil
end

--- A boxed item can be extracted only on foot and with both kinds of grip free.
local function canTakeFromBox(player, box)
    if player == nil or player.isDeleted or M.isParked(box)
        or box.dynamicMountObject ~= nil or box.tensionMountObject ~= nil
        or getHandsHeldNode(player) ~= nil
        or (player.getIsHoldingHandTool ~= nil and player:getIsHoldingHandTool())
        or (player.getIsInVehicle ~= nil and player:getIsInVehicle()) then
        return false
    end
    local x, y, z = getWorldTranslation(box.rootNode)
    if getDistanceToPlayer(player, x, y, z) > getSetting("CANISTER_GRIP_MAX_DISTANCE", 3.0) then
        return false
    end
    local accessHandler = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    return accessHandler == nil or accessHandler:canPlayerAccess(box, player)
end

function M.canTakeCartridgeFromBox(player, box)
    return ADS_GreaseBox ~= nil and ADS_GreaseBox.hasCartridge(box) and canTakeFromBox(player, box)
end

function M.canTakeBottleFromBox(player, box)
    return ADS_GreaseBox ~= nil and ADS_GreaseBox.hasBottle(box) and canTakeFromBox(player, box)
end

--- Client: the canister the local player can take into a firm grip, either
--- the one currently carried with the hands or the one under the crosshair.
function M.getTargetCanister(player)
    if player == nil or g_currentMission == nil then
        return nil
    end

    local heldNode = getHandsHeldNode(player)
    if heldNode ~= nil then
        local heldObject = g_currentMission:getNodeObject(heldNode)
        if isGripTarget(heldObject) and not M.isParked(heldObject) then
            return heldObject
        end
        return nil
    end

    if player.targeter == nil or HandToolHands == nil then
        return nil
    end

    local targetNode = player.targeter:getClosestTargetedNodeFromType(HandToolHands)
    if targetNode == nil or targetNode == 0 then
        return nil
    end

    local object = g_currentMission:getNodeObject(targetNode)
    if M.canTakeCartridgeFromBox(player, object) or M.canTakeBottleFromBox(player, object) then
        return object
    end
    if not isGripTarget(object) or M.isParked(object) then
        return nil
    end

    if object.dynamicMountObject ~= nil or object.tensionMountObject ~= nil then
        return nil
    end

    return object
end

-- ==========================================================
--                        SHOP PRICING
-- ==========================================================

-- Vanilla adds configuration prices independently, so a quality surcharge on
-- a multi-purchase would be charged once instead of per canister. The shop
-- price is therefore recalculated as litres x workshop price per litre x
-- amount; the static XML prices are only a fallback.

local function getSelectedConfigId(storeItem, configurations, configName)
    local configId = configurations ~= nil and configurations[configName] or nil
    if configId == nil and storeItem.configurations ~= nil and StoreItemUtil.getDefaultConfigId ~= nil then
        configId = StoreItemUtil.getDefaultConfigId(storeItem, configName)
    end
    return configId
end

local function getPurchaseAmount(storeItem, configurations)
    local configId = getSelectedConfigId(storeItem, configurations, "multipleItemPurchaseAmount")
    if configId == nil then
        return 1
    end

    -- Amount configurations are named "1".."8"; the name is the amount.
    local configItems = storeItem.configurations ~= nil
        and storeItem.configurations.multipleItemPurchaseAmount
        or nil
    local configItem = configItems ~= nil and configItems[configId] or nil
    return math.max(tonumber(configItem ~= nil and configItem.name) or configId, 1)
end

--- Price of one full shop canister of a fluid in the given quality tier.
function M.getCanisterPrice(consumableKey, quality)
    if ADS_Maintenance == nil or ADS_Maintenance.getFluidPricePerLiter == nil then
        return nil
    end

    local pricePerLiter = ADS_Maintenance.getFluidPricePerLiter(consumableKey, quality)
    if pricePerLiter == nil then
        return nil
    end

    return pricePerLiter * M.CANISTER_CAPACITY_LITERS
end

local function roundToStep(price, step)
    step = tonumber(step) or 1
    if step <= 0 then
        return price
    end
    return math.max(step, math.floor(price / step + 0.5) * step)
end

local function getContainerPricing()
    local pricing = ADS_Config ~= nil and ADS_Config.MAINTENANCE ~= nil
        and ADS_Config.MAINTENANCE.CONSUMABLE_PRICING or nil
    return pricing ~= nil and pricing.FLUID_CONTAINERS or {}
end

local function getRetailPriceForCapacity(unitPrice, capacity)
    return roundToStep(unitPrice / M.CANISTER_CAPACITY_LITERS * capacity,
        getContainerPricing().CANISTER_PRICE_STEP)
end

--- Shop price of one fixed-size part (battery, air filter) of a size grade
--- and quality, rounded like every shop container; nil when unknown. The
--- shop store item and the parts menu both sell at this price.
function M.getGradedPartPrice(targetId, grade, quality)
    if ADS_Maintenance == nil or ADS_Maintenance.getGradedConsumablePrice == nil then
        return nil
    end
    local partPrice = ADS_Maintenance.getGradedConsumablePrice(targetId, grade, quality)
    if partPrice == nil then
        return nil
    end
    return roundToStep(partPrice, getContainerPricing().CANISTER_PRICE_STEP)
end

--- Full shop price of an ADS canister store item for the given
--- configurations, or nil when the store item is not an ADS canister.
--- Canisters are the retail reference; drums (definition.liters) are sold
--- wholesale with a bulk discount. Unit prices are rounded to tidy steps.
function M.getShopPrice(storeItem, configurations)
    local definition = getShopItemDefinition(storeItem ~= nil and storeItem.xmlFilename or nil)
    if definition == nil or definition.nativeDiesel then
        return nil
    end

    if definition.bottleCount ~= nil or definition.chainOilPurchase then
        local count = definition.bottleCount or getPurchaseAmount(storeItem, configurations)
        local consumablePricing = ADS_Config ~= nil and ADS_Config.MAINTENANCE ~= nil
            and ADS_Config.MAINTENANCE.CONSUMABLE_PRICING or nil
        local prices = consumablePricing ~= nil and consumablePricing.CHAIN_OIL_BOTTLES or nil
        return prices ~= nil and prices[count] or nil
    end

    local pricing = getContainerPricing()
    if definition.greaseCartridge then
        local quality = M.QUALITY_BY_FILL_UNIT_CONFIG[getSelectedConfigId(storeItem, configurations, "fillUnit") or 2]
        local consumablePricing = ADS_Config ~= nil and ADS_Config.MAINTENANCE ~= nil
            and ADS_Config.MAINTENANCE.CONSUMABLE_PRICING or nil
        local prices = consumablePricing ~= nil and consumablePricing.GREASE_CARTRIDGES or nil
        local unitPrice = prices ~= nil and tonumber(prices[quality or "ORIGINAL"]) or nil
        if unitPrice == nil then
            return nil
        end
        local count = definition.cartridgeCount
            or (definition.isMultiPurchase and getPurchaseAmount(storeItem, configurations))
            or 1
        local multiplier = count > 1 and (tonumber(consumablePricing.GREASE_BOX_PRICE_MULTIPLIER) or 1) or 1
        return MathUtil.round(unitPrice * count * multiplier)
    end

    if definition.gradedTargetId ~= nil then
        local grade = M.GRADE_BY_DESIGN_CONFIG[getSelectedConfigId(storeItem, configurations, "design") or 1]
        local quality = M.QUALITY_BY_FILL_UNIT_CONFIG[getSelectedConfigId(storeItem, configurations, "design2") or 2]
        local partPrice = M.getGradedPartPrice(definition.gradedTargetId, grade, quality)
        if partPrice == nil then
            return nil
        end
        return MathUtil.round(partPrice * getPurchaseAmount(storeItem, configurations))
    end

    local fillUnitConfigId = getSelectedConfigId(storeItem, configurations, "fillUnit") or 1
    local quality = M.QUALITY_BY_FILL_UNIT_CONFIG[fillUnitConfigId]
    local unitPrice = M.getCanisterPrice(definition.consumableKey, quality)
    if unitPrice == nil then
        return nil
    end

    if definition.liters ~= nil then
        local bulkMultiplier = tonumber(pricing.DRUM_BULK_PRICE_MULTIPLIER) or 1
        unitPrice = unitPrice / M.CANISTER_CAPACITY_LITERS * definition.liters * bulkMultiplier
        unitPrice = roundToStep(unitPrice, pricing.DRUM_PRICE_STEP)
    else
        unitPrice = getRetailPriceForCapacity(unitPrice, definition.capacity or M.CANISTER_CAPACITY_LITERS)
    end

    local amount = definition.isMultiPurchase and getPurchaseAmount(storeItem, configurations) or 1
    return MathUtil.round(unitPrice * amount)
end

--- Dealer valuation input: one loose canister's actual fluid, or the untouched
--- canisters still fixed to a pallet. Fluid value scales linearly with litres.
--- A parked canister (in a player's hands) has no sale state; allowStored
--- values one anyway, for a caller that knows it is kept in a container
--- (the tri-wall pallet sells its contents).
function M.getCanisterSaleState(vehicle, allowStored)
    if vehicle == nil or vehicle.isDeleted or (not allowStored and M.isParked(vehicle))
        or (VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG) then
        return nil
    end
    local consumableKey, quality, capacity, liters, count
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isCanisterPallet(vehicle) then
        local filename
        filename, capacity, quality, count = ADS_ConsumablePack.getCanisterPalletCargo(vehicle)
        local definition = getShopItemDefinition(filename)
        if definition == nil or capacity == nil or count == nil then return nil end
        consumableKey, liters = definition.consumableKey, capacity * count
    else
        local _, info
        _, liters, capacity, info = M.getCanisterFluid(vehicle)
        if info == nil or info.isWaste then return nil end
        consumableKey, quality, count = info.consumableKey, info.tier, 1
    end
    if capacity <= 0 or count <= 0 then return nil end
    liters = ADS_Utils.toFloat32(liters)
    local newPrice
    if consumableKey == DIESEL_CONTENT.consumableKey then
        local storeItem = g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(vehicle.configFileName) or nil
        newPrice = storeItem ~= nil and storeItem.price or nil
    else
        local unitPrice = M.getCanisterPrice(consumableKey, quality)
        newPrice = unitPrice ~= nil and getRetailPriceForCapacity(unitPrice, capacity) or nil
    end
    if newPrice == nil then return nil end
    return {componentId = consumableKey, quality = quality, count = count, isCanister = true,
        liters = liters, capacity = capacity * count,
        newPrice = newPrice,
        resource = math.clamp(liters / (capacity * count), 0, 1)}
end

--- StoreItemUtil.getCosts: config screen, default vehicle price.
function M.getCosts(storeItem, superFunc, configurations, costType, ...)
    if costType == "price" then
        local price = M.getShopPrice(storeItem, configurations or {})
        if price ~= nil then
            return price
        end
    end

    return superFunc(storeItem, configurations, costType, ...)
end

--- EconomyManager:getBuyPrice: the amount actually charged on purchase.
function M.getBuyPrice(economyManager, superFunc, storeItem, configurations, saleItem, ...)
    local price, upgradePrice = superFunc(economyManager, storeItem, configurations, saleItem, ...)
    if saleItem ~= nil then
        return price, upgradePrice
    end

    local shopPrice = M.getShopPrice(storeItem, configurations or {})
    if shopPrice == nil then
        return price, upgradePrice
    end

    return shopPrice, math.max(shopPrice - (storeItem.price or 0), 0)
end

local function prepareToolMaterialSlots(vehicle, configItem)
    local definition = getToolItemDefinition(vehicle) or getShopItemDefinition(vehicle and vehicle.configFileName)
    if definition == nil or definition.materialSlotName == nil or configItem.configName ~= "baseColor"
        or vehicle.components == nil or vehicle.i3dMappings == nil then
        return
    end

    -- Material slot names belong to mesh subsets, not the i3d material name.
    -- The older gun mesh has no configured slot; assign it before the native
    -- configuration loader applies the XML texture on this vehicle instance.
    -- The lever gun keeps its moving parts (hose, link, lever, plunger,
    -- follower) under the body; they share its texture atlas.
    local function assignSlot(node)
        if getHasClassId(node, ClassIds.SHAPE) then
            setMaterialSlotName(node, definition.materialIndex or 0, definition.materialSlotName)
        end
        for i = 0, getNumOfChildren(node) - 1 do
            assignSlot(getChildAt(node, i))
        end
    end
    -- Case tools paint only their accent meshes (ratchet, pliers) or the
    -- whole body (wrench); each listed mapping is assigned with its children.
    for _, mapping in ipairs(definition.paintNodes or { "body" }) do
        if vehicle.i3dMappings[mapping] ~= nil then
            local node = I3DUtil.indexToObject(vehicle.components, mapping, vehicle.i3dMappings)
            if node ~= nil and node ~= 0 then
                assignSlot(node)
            end
        end
    end
end

-- ==========================================================
--                     SHOP AVAILABILITY
-- ==========================================================

local shopFillRequirements = {}
local pendingFillTypeWarning = false

local function isFillTypeRegistered(name)
    local index = g_fillTypeManager:getFillTypeIndexByName(name)
    return index ~= nil and index ~= FillType.UNKNOWN
end

--- Called after mission loading, when the map and all mods registered types.
function M.validateRequiredFillTypes()
    shopFillRequirements = {}
    pendingFillTypeWarning = false
    local missing = {}
    local xmlFile = XMLFile.load("adsRequiredFillTypes", MOD_DIRECTORY .. "objects/canister/ads_fillTypes.xml")
    if xmlFile ~= nil then
        for _, key in xmlFile:iterator("map.fillTypes.fillType") do
            local name = xmlFile:getString(key .. "#name")
            if name ~= nil and not isFillTypeRegistered(name) then
                missing[#missing + 1] = name
            end
        end
        xmlFile:delete()
    end
    if #missing > 0 then
        pendingFillTypeWarning = missing
        Logging.warning("[ADS] Required fill types were not registered: %s. Purchases requiring these materials are blocked. Check the fill type limit and mods adding fill types.",
            table.concat(missing, ", "))
    end
    return missing
end

--- Wait for gameplay so loading screens or another dialog cannot hide it.
function M.updateFillTypeWarning()
    if not pendingFillTypeWarning or g_localPlayer == nil or g_currentMission == nil
        or not g_currentMission:getIsClient() or g_gui == nil or g_gui:getIsGuiVisible()
        or InfoDialog.INSTANCE == nil then
        return
    end
    local unavailable = false
    for _, name in ipairs(pendingFillTypeWarning) do
        unavailable = unavailable or not isFillTypeRegistered(name)
    end
    pendingFillTypeWarning = false
    if unavailable then
        InfoDialog.show(g_i18n:getText("ads_missing_fill_types_warning"))
    end
end

function M.resetFillTypeAvailability()
    shopFillRequirements = {}
    pendingFillTypeWarning = false
end

local function getShopFillRequirements(storeItem)
    if storeItem == nil or storeItem.xmlFilename == nil then
        return nil
    end
    local filename = string.lower(string.gsub(storeItem.xmlFilename, "\\", "/"))
    local directory = string.lower(string.gsub(MOD_DIRECTORY, "\\", "/"))
    if string.sub(filename, 1, #directory) ~= directory then
        return nil
    end
    if shopFillRequirements[filename] ~= nil then
        return shopFillRequirements[filename]
    end

    local configurations = {}
    local xmlFile = XMLFile.load("adsShopFillTypes", storeItem.xmlFilename)
    if xmlFile ~= nil then
        configurations.itemFilename = xmlFile:getString("vehicle.multipleItemPurchase#filename")
            or xmlFile:getString("vehicle.adsConsumablePack#looseItemFilename")
        configurations.itemFilenames = {}
        for index, key in xmlFile:iterator("vehicle.adsGreasePurchase.item") do
            configurations.itemFilenames[index] = xmlFile:getString(key .. "#filename")
        end
        for index, key in xmlFile:iterator("vehicle.fillUnit.fillUnitConfigurations.fillUnitConfiguration") do
            local units = {}
            for _, unitKey in xmlFile:iterator(key .. ".fillUnits.fillUnit") do
                local startType = xmlFile:getString(unitKey .. "#startFillType")
                local names = startType or xmlFile:getString(unitKey .. "#fillTypes", "")
                local alternatives = {}
                for name in string.gmatch(names, "%S+") do
                    -- An empty tool needs any supported material; a filled
                    -- container must have its particular starting material.
                    if string.sub(name, 1, 4) == "ADS_" then
                        alternatives[#alternatives + 1] = name
                    end
                end
                if #alternatives > 0 then
                    units[#units + 1] = alternatives
                end
            end
            configurations[index] = units
        end
        xmlFile:delete()
    end
    shopFillRequirements[filename] = configurations
    return configurations
end

--- Nil when purchasable; otherwise the unavailable materials of this choice.
-- Keep the XML requirements cached, but read the live registry on each check
-- so a compatible fill type extender can register materials later as well.
function M.getMissingShopFillTypes(storeItem, configurations)
    local requirements = getShopFillRequirements(storeItem)
    if requirements == nil then
        return nil
    end
    local configId = getSelectedConfigId(storeItem, configurations, "fillUnit") or 1
    local amountId = getSelectedConfigId(storeItem, configurations, "multipleItemPurchaseAmount") or 1
    local itemFilename = requirements.itemFilenames ~= nil and requirements.itemFilenames[amountId]
        or requirements.itemFilename
    if itemFilename ~= nil then
        -- A multipurchase preview can accept every fluid even though the
        -- spawned pallet starts with one particular material and quality.
        return M.getMissingShopFillTypes({xmlFilename = Utils.getFilename(itemFilename, MOD_DIRECTORY)},
            {fillUnit = configId, multipleItemPurchaseAmount = amountId})
    end
    local missing, seen = {}, {}
    for _, alternatives in ipairs(requirements[configId] or requirements[1] or {}) do
        local available = false
        for _, name in ipairs(alternatives) do
            available = available or isFillTypeRegistered(name)
        end
        if not available then
            for _, name in ipairs(alternatives) do
                if not seen[name] then
                    seen[name] = true
                    missing[#missing + 1] = name
                end
            end
        end
    end
    return #missing > 0 and missing or nil
end

function M.onShopBuy(screen, superFunc, ...)
    if screen.vehicle == nil and M.getMissingShopFillTypes(screen.storeItem, screen.configurations) ~= nil then
        InfoDialog.show(g_i18n:getText("ads_shop_missing_fill_types"))
        return
    end
    return superFunc(screen, ...)
end

--- Shared purchase validation also runs on the server before buying/loading.
function M.isPurchaseValid(data, superFunc, ...)
    return superFunc(data, ...) and M.getMissingShopFillTypes(data.storeItem, data.configurations) == nil
end

--- Register after native categories load and before any store items are read.
--- The category type comes from PALLETS rather than an assumed engine type name.
function M.registerStoreCategory(manager)
    manager = manager or g_storeManager
    if manager == nil then return false end
    local name = string.upper(M.STORE_CATEGORY_NAME)
    if manager:getCategoryByName(name) ~= nil then return true end
    local pallets = manager:getCategoryByName("PALLETS")
    if pallets == nil then return false end
    local xmlFile = XMLFile.load("adsStoreCategory", MOD_DIRECTORY .. "modDesc.xml")
    if xmlFile == nil then
        Logging.warning("[ADS] Could not load the vehicle maintenance store category")
        return false
    end
    local key = "modDesc.storeCategories.storeCategory(0)"
    local registered = manager:addCategory(M.STORE_CATEGORY_NAME,
        g_i18n:convertText(xmlFile:getString(key .. "#title"), MOD_NAME),
        xmlFile:getString(key .. "#image"), pallets.type, MOD_DIRECTORY,
        xmlFile:getString(key .. "#insertAfter"))
    xmlFile:delete()
    return registered
end

function M.installShopHooks()
    StoreManager.loadCategoryFromXML = Utils.appendedFunction(
        StoreManager.loadCategoryFromXML, M.registerStoreCategory)
    M.registerStoreCategory()
    StoreItemUtil.getCosts = Utils.overwrittenFunction(StoreItemUtil.getCosts, M.getCosts)
    EconomyManager.getBuyPrice = Utils.overwrittenFunction(EconomyManager.getBuyPrice, M.getBuyPrice)
    ShopConfigScreen.onClickOk = Utils.overwrittenFunction(ShopConfigScreen.onClickOk, M.onShopBuy)
    ShopConfigScreen.onYesNoBuy = Utils.overwrittenFunction(ShopConfigScreen.onYesNoBuy, M.onShopBuy)
    BuyVehicleData.isValid = Utils.overwrittenFunction(BuyVehicleData.isValid, M.isPurchaseValid)
    if VehicleConfigurationItemColor ~= nil then
        VehicleConfigurationItemColor.onPostLoad = Utils.prependedFunction(
            VehicleConfigurationItemColor.onPostLoad,
            function(configItem, vehicle)
                prepareToolMaterialSlots(vehicle, configItem)
            end
        )
    end
    if VehicleConfigurationDataMaterial ~= nil then
        VehicleConfigurationDataMaterial.onLoadFinished = Utils.prependedFunction(
            VehicleConfigurationDataMaterial.onLoadFinished, prepareToolMaterialSlots)
    end
end

-- ----------------------------------------------------------
--                    MANUAL FLUID HISTORY
-- ----------------------------------------------------------

-- Shared by canisters and the drum gun. Costs move with the physical source;
-- the history allocates that already-paid material without charging again. The
-- same completed receipt updates the shared observation of the serviced fluid.
function M.recordPourUse(spec, source, addedLiters, sourceLiters)
    local cost = ADS_ServiceMaterial.consumeCost(source, addedLiters, sourceLiters)
    local types = ADS_Maintenance.PROCEDURE_TYPES
    local procedureType = spec.pourIsReplacement and types.REPLACE_FLUID or types.TOP_UP_FLUID
    local state = ADS_Consumables.getConsumableState(spec.pourVehicle, spec.pourConsumableKey)
    local entry = ADS_Maintenance.recordManualService(spec.pourVehicle, procedureType,
        spec.pourConsumableKey, spec.pourTier, cost, addedLiters,
        not spec.pourIsReplacement or state.manualReplacementPending ~= true, true)
    if spec.pourLogEntry ~= nil and spec.pourLogEntry ~= entry then
        ADS_Maintenance.syncManualServiceEntry(spec.pourVehicle, spec.pourLogEntry)
    end
    spec.pourLogEntry = entry
end

--- Server: one pour step from a source fill unit (canister, oil gun drum)
--- into the vehicle. What no longer fits above the overfill ceiling spills:
--- it leaves the source with its share of the material cost, makes a stain
--- under the filler, and the player is told once per pour. Returns the liters
--- added to the vehicle and the total removed from the source, including spills.
function M.pourIntoVehicle(spec, source, fillUnitIndex, fillTypeIndex, target, liters, sourceLiters)
    local delta = source:addFillUnitFillLevel(source:getOwnerFarmId(), fillUnitIndex, -liters, fillTypeIndex, ToolType.UNDEFINED, nil)
    local drained = math.max(-(delta or 0), 0)
    if drained == 0 then return 0, 0 end

    local added = ADS_Consumables.addFluidVolume(target, spec.pourConsumableKey, drained, spec.pourTier, true)
    if added > 0 then
        M.recordPourUse(spec, source, added, sourceLiters)
    end
    local spilled = math.max(drained - added, 0)
    if spilled > 0 then
        ADS_ServiceMaterial.consumeCost(source, spilled, math.max(sourceLiters - added, spilled))
        if ADS_FieldDrain ~= nil and ADS_FieldDrain.addOverflowSpillServer ~= nil then
            ADS_FieldDrain.addOverflowSpillServer(target, spec.pourConsumableKey, spilled)
        end
        if not spec.pourOverflowNotified and spilled > LITERS_EPSILON then
            spec.pourOverflowNotified = true
            M.sendPourOverflowFeedback(spec)
        end
    end
    return added, drained
end

--- Overridable per pour source: the oil gun shows the same text through its
--- own feedback event.
function M.sendPourOverflowFeedback(spec)
    if spec.sendOverflowFeedback ~= nil then
        spec.sendOverflowFeedback(spec)
        return
    end
    M.sendFeedback(spec.pourPlayer, spec.pourConnection, M.FEEDBACK.POUR_OVERFLOW)
end

function M.syncPourLog(spec)
    if spec.pourVehicle ~= nil and not spec.pourVehicle.isDeleted and spec.pourLogEntry ~= nil then
        ADS_Maintenance.syncManualServiceEntry(spec.pourVehicle, spec.pourLogEntry)
    end
    spec.pourLogEntry = nil
end

-- ==========================================================
--                     WORLD PRESENCE (PARKING)
-- ==========================================================

function M.isParked(vehicle)
    return vehicle ~= nil and (serverParked[vehicle] ~= nil or localParked[vehicle] == true)
end

--- Player currently holding this item (firm-grip proxy or bare hands), or nil.
function M.getHeldByPlayer(vehicle)
    if vehicle == nil or vehicle.isDeleted then
        return nil
    end

    local serverEntry = serverParked[vehicle]
    if serverEntry ~= nil and serverEntry.player ~= nil and not serverEntry.player.isDeleted then
        return serverEntry.player
    end

    local players = g_currentMission ~= nil and g_currentMission.playerSystem or nil
    if players == nil or players.getPlayerCount == nil then
        return nil
    end

    for i = 1, players:getPlayerCount() do
        local player = players:getPlayerByIndex(i)
        if player ~= nil and not player.isDeleted then
            local heldTool = player.getHeldHandTool ~= nil and player:getHeldHandTool() or nil
            if heldTool ~= nil and not heldTool.isDeleted
                and heldTool.getCanisterVehicle ~= nil and heldTool:getCanisterVehicle() == vehicle then
                return player
            end

            for _, tool in ipairs(player.carriedHandTools or {}) do
                if tool ~= nil and not tool.isDeleted and tool.getCanisterVehicle ~= nil
                    and tool:getCanisterVehicle() == vehicle then
                    local spec = tool[M.HAND_TOOL_SPEC_NAME]
                    if spec == nil or not spec.isReleased then
                        return player
                    end
                end
            end

            local hands = player.hands
            local heldNode = hands ~= nil and hands.spec_hands ~= nil and hands.spec_hands.heldItemNode or nil
            if heldNode ~= nil and (heldNode == vehicle.rootNode
                or (g_currentMission.getNodeObject ~= nil and g_currentMission:getNodeObject(heldNode) == vehicle)) then
                return player
            end
        end
    end

    return nil
end

local function canApplyParkState(vehicle)
    -- The client restores the vehicle's visibility, physics and pose in
    -- postReadStream, even if components have already finished loading.
    return vehicle.components ~= nil
        and (vehicle.getIsSynchronized == nil or vehicle:getIsSynchronized())
end

--- Client: an item went from the world into the hands or was set down. Tool items
--- have no sound of their own.
local function playHandlingSound(vehicle, isTaken)
    if ADS_Audio == nil or not vehicle.isClient then return end
    if ADS_BarrelPallet ~= nil and ADS_BarrelPallet.isLooseDrum(vehicle) then
        ADS_BarrelPallet.onDrumParked(vehicle, isTaken)
        return
    end
    local kind
    if M.isCanister(vehicle) or M.isChainOilBottle(vehicle) or (ADS_DrainPan ~= nil and ADS_DrainPan.isPan(vehicle))
        or (ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isBattery(vehicle)) then
        kind = "canister"
    elseif M.isGreaseCartridgeItem(vehicle)
        or (ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(vehicle))
        or (ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(vehicle)) then
        kind = "box"
    end
    if kind ~= nil then
        ADS_Audio.playAt("world." .. kind .. (isTaken and ".take" or ".put"), vehicle.rootNode)
    end
end

--- Hide a held or stored world item, or restore it at the release pose. isSilent:
--- the state comes from a savegame, a storage or a late join, not from the hands.
function M.applyParkLocal(vehicle, isParked, x, y, z, rotY, isSilent)
    if vehicle == nil or vehicle.isDeleted then
        return
    end

    if not canApplyParkState(vehicle) then
        pendingParkStates[vehicle] = { isParked = isParked, x = x, y = y, z = z, rotY = rotY }
        return
    end

    local previousPending = pendingParkStates[vehicle]
    pendingParkStates[vehicle] = nil
    if isParked then
        if localParked[vehicle] then
            return
        end
        if vehicle.isAddedToPhysics then
            vehicle:removeFromPhysics()
        end
        vehicle:setVisibility(false)
        localParked[vehicle] = true
        if not isSilent then playHandlingSound(vehicle, true) end
        log_dbg("Parked canister", vehicle.rootNode)
        return
    end

    -- A release can supersede a deferred park before the item was ever hidden.
    if x ~= nil and (localParked[vehicle] or previousPending ~= nil) then
        vehicle:setAbsolutePosition(x, y, z, 0, rotY or 0, 0)
    end
    if not localParked[vehicle] then
        return
    end

    vehicle:setVisibility(true)
    vehicle:addToPhysics()
    localParked[vehicle] = nil
    if not isSilent then playHandlingSound(vehicle, false) end
    if vehicle.raiseActive ~= nil then
        vehicle:raiseActive()
    end
    log_dbg("Unparked canister", vehicle.rootNode)
end

--- A storage or hand-tool snapshot must not replace a deferred park event.
function M.parkFromClientSnapshot(vehicle)
    if pendingParkStates[vehicle] == nil then
        M.applyParkLocal(vehicle, true, nil, nil, nil, nil, true)
    end
end

function M.updatePendingParkStates(dt)
    if next(pendingParkStates) == nil then
        pendingParkElapsed = 0
        return
    end

    local interval = ADS_Config.MAIN.UPDATE_DELAY
    pendingParkElapsed = pendingParkElapsed + dt
    if pendingParkElapsed < interval then
        return
    end
    pendingParkElapsed = pendingParkElapsed % interval

    for vehicle, state in pairs(pendingParkStates) do
        if vehicle.isDeleted then
            pendingParkStates[vehicle] = nil
        elseif canApplyParkState(vehicle) then
            M.applyParkLocal(vehicle, state.isParked, state.x, state.y, state.z, state.rotY, true)
        end
    end
end

function M.resetPendingParkStates()
    pendingParkStates = setmetatable({}, { __mode = "k" })
    pendingParkElapsed = 0
end

--- Client: hide a stored item again if the game has shown it or put it back
--- into physics. Called from the tool box client poll for stored items only.
function M.enforceParkedLocal(vehicle)
    if vehicle == nil or vehicle.isDeleted or not localParked[vehicle] then
        return false
    end

    local isVisible = false
    for _, component in ipairs(vehicle.components or {}) do
        if component.node ~= nil and getVisibility(component.node) then
            isVisible = true
            break
        end
    end
    if not isVisible and not vehicle.isAddedToPhysics then
        return false
    end

    if vehicle.isAddedToPhysics then
        vehicle:removeFromPhysics()
    end
    vehicle:setVisibility(false)
    log_dbg("Re-hid parked canister", vehicle.rootNode)
    return true
end

local function unparkServer(vehicle, x, y, z, rotY)
    serverParked[vehicle] = nil
    M.applyParkLocal(vehicle, false, x, y, z, rotY)
    ADS_CanisterEvent.broadcastParkState(vehicle, false, x, y, z, rotY)
end

-- Reserving blocks other grips at once; the canister is only hidden when
-- its hand proxy exists, so it never vanishes before it appears in the hand.
local function reserveServer(vehicle, player)
    serverParked[vehicle] = { player = player, handTool = nil, isPending = true }
end

local function parkServer(vehicle, isSilent)
    M.applyParkLocal(vehicle, true, nil, nil, nil, nil, isSilent)
    ADS_CanisterEvent.broadcastParkState(vehicle, true)
end

-- ==========================================================
--                       ASSET PRELOAD
-- ==========================================================

-- The hand proxy models are kept loaded for the whole mission: the first grip
-- after loading a savegame otherwise waits for the i3d to stream in.
local PRELOAD_I3D_FILES = {
    "objects/canister/canisterHand.i3d",
    "objects/canister/canister30Hand.i3d",
    "objects/canister/canister30UttoHand.i3d",
    "objects/canister/canister30HydraulicHand.i3d",
    "objects/canister/canister30CoolantHand.i3d",
    "objects/canister/canister10GearHand.i3d",
    "objects/canister/canister30GearHand.i3d",
    "objects/dieselCan20/dieselCan20Hand.i3d",
    "effects/canister/pourStream.i3d",
    "objects/greaseGun/greaseGun.i3d"
}
local preloadRequestIds = nil
local tapeMaterialRoot, tapeMaterialRequest
local drumTapeRoot, drumTapeRequest
local tapeMaterials = {}
local heldTapeViews = setmetatable({}, { __mode = "kv" })

local function getTapeMaterial(textureName)
    local material = tapeMaterials[textureName]
    if material ~= nil then return material end
    if tapeMaterialRoot == nil then
        local root, request = g_i3DManager:loadSharedI3DFile(MOD_DIRECTORY .. "objects/canister/canisterTape.i3d", false, false)
        if root == nil or root == 0 then return nil end
        tapeMaterialRoot, tapeMaterialRequest = root, request
    end

    local template = getChildAt(tapeMaterialRoot, 0)
    material = setMaterialDiffuseMapFromFile(getMaterial(template, 0),
        MOD_DIRECTORY .. "images/textures/canister/tape/" .. textureName .. ".dds", true, true, false)
    if material ~= nil and material ~= 0 then
        -- Keep a reference even when no active canister displays this material.
        local holder = clone(template, false, false, false)
        link(tapeMaterialRoot, holder)
        setVisibility(holder, false)
        setMaterial(holder, material, 0)
        tapeMaterials[textureName] = material
        return material
    end
    return nil
end

local function applyCanisterTape(view, labelNode, capacity, contents)
    if contents == nil or labelNode == nil or labelNode == 0 then return end
    -- FC20 has DIESEL stencilled on its body. Reveal it on a diesel refill.
    if contents == "diesel" then
        if view.tapeNode ~= nil then setVisibility(view.tapeNode, false) end
        view.tapeTexture = nil
        return
    end
    local large = capacity == 30
    local textureName = (large and "30_" or "10_") .. contents
    if view.tapeTexture == textureName then return end
    local material = getTapeMaterial(textureName)
    if material == nil then return end

    if view.tapeNode == nil then
        local parent = getParent(labelNode)
        local node = clone(labelNode, false, false, false)
        link(parent, node)
        setRotation(node, getRotation(labelNode))
        local sx, sy, sz = getScale(labelNode)
        if large then
            -- The two 30 L labels face opposite ways along local X. Expand
            -- both faces by 0.5 mm using their unscaled X extent of 0.1008 m.
            setTranslation(node, getTranslation(labelNode))
            setScale(node, sx + 0.0005 / 0.1008, sy, sz)
        else
            -- The 10 L label is single-sided and faces local +Z.
            setTranslation(node, localToLocal(labelNode, parent, 0, 0, 0.0005))
            setScale(node, sx, sy, sz)
        end
        setShapeCastShadowmap(node, false)
        view.tapeNode = node
    end
    setMaterial(view.tapeNode, material, 0)
    setVisibility(view.tapeNode, true)
    view.tapeTexture = textureName
end

-- Tape strips of objects/canister/drumTape.i3d, modelled in the labels space of
-- the pallet drums and of the oil dispenser drum.
M.DRUM_TAPE_PALLET = 0
M.DRUM_TAPE_TROLLEY = 1

--- Masking tape over the printed label of a 200 l drum, with the texture of
--- the 10 l canisters. The strip has its own mesh: the transparent rest of the
--- texture on a full label shape still reflects light and shows on dark paint.
function M.applyDrumTape(view, labelsNode, visible, fillType, meshIndex)
    if view.tapeNode == nil and not visible or labelsNode == nil or labelsNode == 0 then return end
    if visible then
        local typeName = getFillTypeName(fillType)
        local textureName = "10_" .. (typeName ~= nil and string.lower(typeName) or "empty")
        local material = view.tapeTexture ~= textureName and getTapeMaterial(textureName) or nil
        if view.tapeNode == nil then
            if material == nil then return end
            if drumTapeRoot == nil then
                local root, request = g_i3DManager:loadSharedI3DFile(MOD_DIRECTORY .. "objects/canister/drumTape.i3d", false, false)
                if root == nil or root == 0 then return end
                drumTapeRoot, drumTapeRequest = root, request
            end
            view.tapeNode = clone(getChildAt(drumTapeRoot, meshIndex), false, false, false)
            setName(view.tapeNode, "adsDrumTape")
            link(labelsNode, view.tapeNode)
        end
        if material ~= nil then
            setMaterial(view.tapeNode, material, 0)
            view.tapeTexture = textureName
        end
    end
    setVisibility(view.tapeNode, visible)
end

function M.bindHandTape(vehicle, view, labelNode)
    heldTapeViews[vehicle] = view
    view.tapeLabel = labelNode
    local spec = vehicle[MATERIAL_SPEC]
    if spec ~= nil then
        applyCanisterTape(view, labelNode, view.capacity, spec.tapeContents)
    end
end

function M.unbindHandTape(vehicle, view)
    if vehicle ~= nil and heldTapeViews[vehicle] == view then
        heldTapeViews[vehicle] = nil
    end
end

function M.onPreloadFinished(_, i3dNode, failedReason, arguments)
    if i3dNode ~= nil and i3dNode ~= 0 then
        delete(i3dNode)
    end
end

function M.preloadAssets()
    if preloadRequestIds ~= nil or g_i3DManager == nil then
        return
    end

    preloadRequestIds = {}
    for _, path in ipairs(PRELOAD_I3D_FILES) do
        local requestId = g_i3DManager:loadSharedI3DFileAsync(MOD_DIRECTORY .. path, false, false, M.onPreloadFinished, M, nil)
        table.insert(preloadRequestIds, requestId)
    end
end

function M.releaseAssets()
    if tapeMaterialRoot ~= nil then
        delete(tapeMaterialRoot)
        g_i3DManager:releaseSharedI3DFile(tapeMaterialRequest)
        tapeMaterialRoot, tapeMaterialRequest = nil, nil
        tapeMaterials = {}
    end
    if drumTapeRoot ~= nil then
        delete(drumTapeRoot)
        g_i3DManager:releaseSharedI3DFile(drumTapeRequest)
        drumTapeRoot, drumTapeRequest = nil, nil
    end
    if preloadRequestIds ~= nil and g_i3DManager ~= nil then
        for _, requestId in ipairs(preloadRequestIds) do
            g_i3DManager:releaseSharedI3DFile(requestId)
        end
    end
    preloadRequestIds = nil
end

-- ==========================================================
--                       SERVER: GRIP
-- ==========================================================

function M.sendFeedback(player, connection, feedback)
    if connection ~= nil then
        ADS_CanisterEvent.sendFeedback(connection, feedback)
    elseif player ~= nil and player == g_localPlayer then
        M.showFeedback(feedback)
    end
end

local sendFeedback = M.sendFeedback

--- Grip refusals of a loose part (battery, air filter) or a tool item use
--- their own texts; the canister wording does not fit them.
local function gripFeedback(vehicle, canisterFeedback)
    if vehicle == nil or M.isCanister(vehicle) then
        return canisterFeedback
    end
    local isTool = M.isToolItem(vehicle)
    if canisterFeedback == M.FEEDBACK.UNAVAILABLE then
        return isTool and M.FEEDBACK.TOOL_UNAVAILABLE or M.FEEDBACK.PART_UNAVAILABLE
    end
    if canisterFeedback == M.FEEDBACK.HANDS_FULL then
        return isTool and M.FEEDBACK.TOOL_HANDS_FULL or M.FEEDBACK.PART_HANDS_FULL
    end
    return canisterFeedback
end

local function validateGrip(player, vehicle)
    if player == nil or vehicle == nil or not isGripTarget(vehicle) then
        return false
    end

    if M.isParked(vehicle) or getCarriedCanisterHandTool(player) ~= nil then
        return false
    end

    for parkedVehicle, entry in pairs(serverParked) do
        if parkedVehicle.isDeleted then
            -- A canister removed while held (emptied, sold) must not keep
            -- blocking its former holder.
            serverParked[parkedVehicle] = nil
        elseif entry.player == player then
            return false
        end
    end

    if player.getIsInVehicle ~= nil and player:getIsInVehicle() then
        return false
    end

    if vehicle.dynamicMountObject ~= nil or vehicle.tensionMountObject ~= nil then
        return false
    end

    if not ADS_Workshop.canUseServiceTools(vehicle, player) then
        return false
    end

    local vx, vy, vz = getWorldTranslation(vehicle.rootNode)
    if getDistanceToPlayer(player, vx, vy, vz) > getSetting("CANISTER_GRIP_MAX_DISTANCE", 3.0) then
        return false
    end

    return true
end

--- Loose items keep their normal hands input. Check reach and access on the
--- nearby scan and when the native target changes, never during rendering.
function M.canShowLoosePickup(player, vehicle)
    if not vehicle or vehicle.isDeleted or vehicle.markedForDeletion
        or not vehicle.rootNode or vehicle.rootNode == 0
        or (VehiclePropertyState and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG) then
        return false
    end
    local pack = ADS_ConsumablePack and ADS_ConsumablePack.isPack(vehicle)
    if pack and not ADS_ConsumablePack.isGrippable(vehicle) then return false end
    if not pack and not (ADS_SparePartsBox and ADS_SparePartsBox.isBox(vehicle))
        and vehicle.customEnvironment ~= MOD_NAME then return false end
    return validateGrip(player, vehicle) and ADS_VehicleToolBox.isLooseItem(vehicle)
end

--- Pickup points extract one item from a stocked pallet or box using the firm-grip rules.
function M.canUsePickupPoint(player, vehicle)
    if player == nil or player.isDeleted or getHandsHeldNode(player) ~= nil
        or (player.getIsHoldingHandTool ~= nil and player:getIsHoldingHandTool())
        or vehicle == nil or vehicle.isDeleted or vehicle.markedForDeletion
        or vehicle.rootNode == nil or vehicle.rootNode == 0
        or (VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG) then
        return false
    end
    if ADS_GreaseBox ~= nil and ADS_GreaseBox.getGramsPerCartridge(vehicle) ~= nil then
        return M.canTakeCartridgeFromBox(player, vehicle) and M.canTakeIntoHands(player)
    end
    if ADS_GreaseBox ~= nil and ADS_GreaseBox.isBottleBox(vehicle) then
        return M.canTakeBottleFromBox(player, vehicle) and M.canTakeIntoHands(player)
    end
    return ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isExtractablePallet(vehicle)
        and validateGrip(player, vehicle)
end

local function restoreFailedGrip(vehicle, onFailed)
    if onFailed ~= nil then
        serverParked[vehicle] = nil
        onFailed(vehicle)
    elseif not vehicle.isDeleted then
        unparkServer(vehicle)
    end
end

local function onHandToolLoaded(_, handTool, loadingState, arguments)
    local player = arguments.player
    local vehicle = arguments.vehicle
    local connection = arguments.connection
    local entry = serverParked[vehicle]

    local isLoaded = handTool ~= nil and loadingState == HandToolLoadingState.OK
    local isStillValid = entry ~= nil and entry.player == player
        and not vehicle.isDeleted and player.isDeleted ~= true

    if not isLoaded or not isStillValid then
        if handTool ~= nil then
            handTool:delete()
        end
        if entry ~= nil or arguments.beforeGrip ~= nil then
            restoreFailedGrip(vehicle, arguments.onFailed)
        end
        sendFeedback(player, connection, gripFeedback(vehicle, M.FEEDBACK.UNAVAILABLE))
        return
    end

    handTool:setCanisterVehicle(vehicle)

    if not player:getCanPickupHandTool(handTool) then
        handTool:delete()
        restoreFailedGrip(vehicle, arguments.onFailed)
        sendFeedback(player, connection, gripFeedback(vehicle, M.FEEDBACK.HANDS_FULL))
        return
    end

    if arguments.beforeGrip ~= nil and not arguments.beforeGrip(vehicle) then
        handTool:delete()
        restoreFailedGrip(vehicle, arguments.onFailed)
        sendFeedback(player, connection, gripFeedback(vehicle, M.FEEDBACK.UNAVAILABLE))
        return
    end

    -- The holder is assigned before registering so the creation stream sent
    -- to clients already carries it (HandTool:postWriteStream). The owning
    -- client then equips the proxy itself, like any tool switch.
    handTool:setHolder(player, true)
    handTool:register()
    parkServer(vehicle)

    entry.handTool = handTool
    entry.isPending = false

    -- The holder was set while the tool was not registered yet, so the
    -- activation it raised may be lost and the owner-side equip would wait for
    -- an unrelated update. Wake the tool, and equip directly for a local
    -- player (single player or host).
    handTool:raiseActive()
    if player == g_localPlayer and player.setCurrentHandTool ~= nil then
        handTool[M.HAND_TOOL_SPEC_NAME].equipPending = false
        player:setCurrentHandTool(handTool)
    end

    log_dbg("Canister proxy spawned for player", player.uniqueUserId)
end

function M.gripServer(player, vehicle, connection, options)
    if g_server == nil then
        return false
    end

    if ADS_GreaseBox ~= nil and ADS_GreaseBox.getGramsPerCartridge(vehicle) ~= nil then
        return ADS_GreaseBox.takeCartridgeServer(vehicle, player, connection)
    end
    if ADS_GreaseBox ~= nil and ADS_GreaseBox.isBottleBox(vehicle) then
        return ADS_GreaseBox.takeBottleServer(vehicle, player, connection)
    end

    if not validateGrip(player, vehicle) then
        sendFeedback(player, connection, gripFeedback(vehicle, M.FEEDBACK.UNAVAILABLE))
        return false
    end

    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isExtractablePallet(vehicle) then
        return ADS_ConsumablePack.extractPartServer(player, vehicle, connection)
    end

    -- Normally the owning client already dropped it; this covers ordering
    -- differences and keeps the joint from outliving the physics body.
    local hands = player.hands
    if hands ~= nil and getHandsHeldNode(player) == vehicle.rootNode then
        hands:dropHeldItem()
    end

    local handToolFilename = M.getHandToolFilenameFor(vehicle)
    if handToolFilename == nil then
        sendFeedback(player, connection, gripFeedback(vehicle, M.FEEDBACK.UNAVAILABLE))
        return false
    end

    reserveServer(vehicle, player)

    local data = HandToolLoadingData.new()
    data:setFilename(handToolFilename)
    data:setOwnerFarmId(player.farmId or vehicle:getOwnerFarmId())
    data:setIsSaved(false)
    data:setCanBeDropped(false)
    data:setIsRegistered(false)
    data:load(onHandToolLoaded, M, {
        player = player, vehicle = vehicle, connection = connection,
        beforeGrip = options ~= nil and options.beforeGrip or nil,
        onFailed = options ~= nil and options.onFailed or nil
    })

    return true
end

-- ==========================================================
--                      SERVER: RELEASE
-- ==========================================================

local function resolveReleasePosition(player, vehicle, x, y, z)
    local maxDistance = getSetting("CANISTER_RELEASE_MAX_DISTANCE", 2.5)

    if x == nil or getDistanceToPlayer(player, x, y, z) > maxDistance then
        -- Seated in a vehicle there is no sensible spot next to the player:
        -- the canister goes back to where it was taken.
        if player ~= nil and player.getIsInVehicle ~= nil and player:getIsInVehicle() then
            return nil
        end

        local px, py, pz = getPlayerPosition(player)
        if px == nil then
            return nil
        end
        x, y, z = px, py + 0.5, pz
    end

    if g_terrainNode ~= nil then
        local terrainY = getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z)
        y = math.max(y, terrainY + 0.05)
    end

    return x, y, z
end

-- ----------------------------------------------------------
--                   DEFERRED PROXY DELETION
-- ----------------------------------------------------------

-- A proxy is never deleted inside the call that ends it: that call is often
-- running inside the game's own hand tool loops (entering a vehicle iterates
-- the carried tools, holding changes run inside setCurrentHandTool). Deleting
-- the tool there corrupts the player state, so deletion waits one frame.
local pendingProxyDeletes = {}
local deleteRunner = {}
local deleteRunnerMission = nil

function deleteRunner:update(dt)
    if #pendingProxyDeletes == 0 then
        return
    end

    local handTools = pendingProxyDeletes
    pendingProxyDeletes = {}
    for _, handTool in ipairs(handTools) do
        if not handTool.isDeleted then
            handTool:delete()
        end
    end
end

function M.deleteProxyDeferred(handTool)
    if handTool == nil or handTool.isDeleted then
        return
    end

    local mission = g_currentMission
    if mission == nil or mission.addUpdateable == nil then
        handTool:delete()
        return
    end

    if deleteRunnerMission ~= mission then
        mission:addUpdateable(deleteRunner)
        deleteRunnerMission = mission
    end

    table.insert(pendingProxyDeletes, handTool)
end

local function finishProxy(handTool)
    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec ~= nil then
        spec.isReleased = true
    end

    M.deleteProxyDeferred(handTool)
end

-- ----------------------------------------------------------
--                 VEHICLE TOOL BOX STORAGE
-- ----------------------------------------------------------
-- An item kept in a vehicle tool box (ADS_VehicleToolBox) stays a world
-- object, parked like a held one: hidden, out of physics and excluded from
-- every scan that skips parked items. Its entry carries no player.

function M.isStored(vehicle)
    local entry = vehicle ~= nil and serverParked[vehicle] or nil
    return entry ~= nil and entry.stored == true
end

--- Move a firmly held item into storage: its proxy ends, the item stays parked.
function M.storeHeldServer(player, handTool, vehicle)
    local entry = serverParked[vehicle]
    if g_server == nil or entry == nil or entry.player ~= player or entry.handTool ~= handTool
        or vehicle.isDeleted or handTool == nil or handTool.isDeleted
        or handTool:getCarryingPlayer() ~= player then
        return false
    end
    M.stopPourServer(handTool, nil)
    finishProxy(handTool)
    serverParked[vehicle] = { stored = true }
    return true
end

--- Park a world item as stored (dropped from the hands, or restored from a savegame).
function M.parkStoredServer(vehicle)
    if g_server == nil or vehicle == nil or vehicle.isDeleted then
        return false
    end
    serverParked[vehicle] = { stored = true }
    parkServer(vehicle, true)
    return true
end

--- Put a stored item back into the world at the given pose.
function M.unparkStoredServer(vehicle, x, y, z, rotY)
    if g_server == nil or vehicle == nil or vehicle.isDeleted or not M.isStored(vehicle) then
        return false
    end
    unparkServer(vehicle, x, y, z, rotY)
    return true
end

--- Clear server/local stored tracking right before deleting a stored item.
function M.clearStoredServer(vehicle)
    if g_server == nil or vehicle == nil then
        return false
    end
    serverParked[vehicle] = nil
    localParked[vehicle] = nil
    pendingParkStates[vehicle] = nil
    return true
end

--- Hand a stored item straight into a firm grip. onFailed(vehicle) runs when
--- the proxy cannot be handed out; it must store or place the item again.
function M.gripStoredServer(player, vehicle, connection, onFailed)
    if g_server == nil or player == nil or player.isDeleted == true or vehicle == nil or vehicle.isDeleted
        or not M.isStored(vehicle) or not M.isGrippable(vehicle) or not M.canTakeIntoHands(player) then
        return false
    end
    local handToolFilename = M.getHandToolFilenameFor(vehicle)
    if handToolFilename == nil then
        return false
    end

    reserveServer(vehicle, player)

    local data = HandToolLoadingData.new()
    data:setFilename(handToolFilename)
    data:setOwnerFarmId(player.farmId or vehicle:getOwnerFarmId())
    data:setIsSaved(false)
    data:setCanBeDropped(false)
    data:setIsRegistered(false)
    data:load(onHandToolLoaded, M, { player = player, vehicle = vehicle, connection = connection, onFailed = onFailed })
    return true
end

function M.releaseServer(player, handTool, x, y, z, rotY)
    if g_server == nil or not M.isCanisterHandTool(handTool) or handTool.isDeleted then
        return false
    end

    if player ~= nil and handTool:getCarryingPlayer() ~= player then
        return false
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec.isReleased then
        return false
    end

    M.stopPourServer(handTool, nil)

    local vehicle = spec.vehicle
    if vehicle ~= nil and not vehicle.isDeleted then
        local rx, ry, rz = resolveReleasePosition(player or handTool:getCarryingPlayer(), vehicle, x, y, z)
        unparkServer(vehicle, rx, ry, rz, rotY)
    end

    finishProxy(handTool)
    return true
end

--- Server fallback when the proxy loses its player (disconnect, deletion)
--- without a regular release: the canister returns to where it was taken.
function M.onProxyLostServer(handTool)
    if g_server == nil or not M.isCanisterHandTool(handTool) then
        return
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec.isReleased then
        return
    end

    M.stopPourServer(handTool, nil)
    spec.isReleased = true

    local vehicle = spec.vehicle
    if vehicle ~= nil and not vehicle.isDeleted and serverParked[vehicle] ~= nil then
        unparkServer(vehicle)
    end
end

-- ==========================================================
--                     CLIENT: REQUESTS
-- ==========================================================

function M.getFeedbackText(feedback)
    local textKey = FEEDBACK_TEXT_KEYS[feedback]
    if textKey == nil and feedback ~= nil and feedback > M.FEEDBACK.INSTALL_BLOCK_BASE
        and ADS_Consumables ~= nil and ADS_Consumables.getPartBlockTextKey ~= nil then
        textKey = ADS_Consumables.getPartBlockTextKey(feedback - M.FEEDBACK.INSTALL_BLOCK_BASE)
    end
    if textKey == nil then
        textKey = FEEDBACK_TEXT_KEYS[M.FEEDBACK.UNAVAILABLE]
    end
    return g_i18n:getText(textKey)
end

function M.showFeedback(feedback)
    if g_currentMission ~= nil then
        ADS_Utils.showWarning(M.getFeedbackText(feedback), 2000)
    end
end

function M.requestGrip(player, vehicle)
    if player == nil or vehicle == nil then
        return
    end

    -- Release the physical hand joint first so the server never parks a body
    -- that is still attached to the hands helper.
    local hands = player.hands
    if hands ~= nil and getHandsHeldNode(player) == vehicle.rootNode then
        hands:dropHeldItem()
    end

    if g_server ~= nil then
        M.gripServer(player, vehicle, nil)
    else
        ADS_CanisterEvent.sendGripRequest(vehicle)
    end
end

-- ----------------------------------------------------------
--                   RELEASE PLACEMENT PROBES
-- ----------------------------------------------------------

-- Two raycasts per release (not per frame). The rays start inside the
-- player's capsule: hits on the player and start overlaps are skipped.
local RELEASE_PROBE_MIN_DISTANCE = 0.01
local RELEASE_DEFAULT_RADIUS = 0.2
local releaseProbe = { distance = math.huge, ignoreNode = nil }

local function isNodeInside(node, ancestor)
    while node ~= nil and node ~= 0 do
        if node == ancestor then
            return true
        end
        node = getParent(node)
    end
    return false
end

function M.onReleaseProbeRaycast(_, hitActorId, x, y, z, distance, nx, ny, nz, subShapeIndex, hitShapeId)
    if distance < RELEASE_PROBE_MIN_DISTANCE then
        return true
    end

    local ignore = releaseProbe.ignoreNode
    if ignore ~= nil and (isNodeInside(hitActorId, ignore) or isNodeInside(hitShapeId, ignore)) then
        return true
    end

    if distance < releaseProbe.distance then
        releaseProbe.distance = distance
    end
    return true
end

--- Distance to the closest solid hit along the ray, or nil.
local function probeRelease(x, y, z, dx, dy, dz, maxDistance, ignoreNode)
    releaseProbe.distance = math.huge
    releaseProbe.ignoreNode = ignoreNode
    raycastAll(x, y, z, dx, dy, dz, maxDistance, "onReleaseProbeRaycast", M, nil, false, true)
    releaseProbe.ignoreNode = nil
    if releaseProbe.distance == math.huge then
        return nil
    end
    return releaseProbe.distance
end

--- Horizontal half-extent of the released item, so it does not end up in a wall.
local function getReleaseRadius(vehicle)
    local size = vehicle ~= nil and vehicle.size or nil
    if size == nil or size.width == nil or size.length == nil then
        return RELEASE_DEFAULT_RADIUS
    end
    return math.max(size.width, size.length) * 0.5
end

--- Client: release position in front of the player's view. The item is set
--- down on the first surface below that point (floor, shelf, trailer bed)
--- instead of being dropped from chest height, and is pulled back from a
--- wall or shelf in front of the player: a light body spawned inside other
--- geometry is pushed out by PhysX at high speed and flies away.
--- vehicle (optional): the released item, for its footprint.
function M.getReleasePose(player, vehicle)
    local forward = getSetting("CANISTER_RELEASE_FORWARD_OFFSET", 0.7)
    local dropHeight = getSetting("CANISTER_RELEASE_DROP_HEIGHT", 0.3)
    local minForward = getSetting("CANISTER_RELEASE_MIN_FORWARD", 0.15)
    local wallClearance = getSetting("CANISTER_RELEASE_WALL_CLEARANCE", 0.05)
    local surfaceSearch = getSetting("CANISTER_RELEASE_SURFACE_SEARCH", 3.0)
    local surfaceGap = getSetting("CANISTER_RELEASE_SURFACE_GAP", 0.02)

    if player.targeter == nil then return nil end
    local x, y, z, dx, _, dz = player.targeter:getLastLookRay()

    if x == nil then
        return nil
    end

    local hx, hz = MathUtil.vector2Normalize(dx, dz)
    local rotY = MathUtil.getYRotationFromDirection(hx, hz)
    local playerNode = player.rootNode
    local radius = getReleaseRadius(vehicle)
    local carryY = y - dropHeight

    local wallDistance = probeRelease(x, carryY, z, hx, 0, hz, forward + radius + wallClearance, playerNode)
    if wallDistance ~= nil then
        forward = math.max(wallDistance - radius - wallClearance, minForward)
    end

    local rx, rz = x + hx * forward, z + hz * forward
    -- Start a little above the carry height so a shelf board at that height is found.
    local searchY = carryY + 0.1
    local ry = carryY
    local surfaceDistance = probeRelease(rx, searchY, rz, 0, -1, 0, surfaceSearch, playerNode)
    if surfaceDistance ~= nil then
        ry = searchY - surfaceDistance + surfaceGap
    end

    return rx, ry, rz, rotY
end

--- pose (optional): { x, y, z, rotY } captured earlier, e.g. at the moment
--- the player stopped holding the canister before entering a vehicle.
function M.requestRelease(handTool, pose)
    if not M.isCanisterHandTool(handTool) or handTool.isDeleted then
        return
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec.releaseRequested then
        return
    end
    spec.releaseRequested = true

    local player = handTool:getCarryingPlayer()
    local x, y, z, rotY = nil, nil, nil, nil
    if pose ~= nil then
        x, y, z, rotY = pose[1], pose[2], pose[3], pose[4]
    elseif player ~= nil then
        x, y, z, rotY = M.getReleasePose(player, spec.vehicle)
    end

    if g_server ~= nil then
        M.releaseServer(player, handTool, x, y, z, rotY)
    else
        ADS_CanisterEvent.sendReleaseRequest(handTool, x, y, z, rotY)
    end
end

-- ==========================================================
--                      CANISTER REFILL
-- ==========================================================

local function isRefillable(item)
    local material = item ~= nil and item[MATERIAL_SPEC] or nil
    if material == nil or not material.isRefillableCanister or item.isDeleted or item.isDeleting
        or item.markedForDeletion or item.typeName ~= CANISTER_TYPE
        or item.propertyState == VehiclePropertyState.SHOP_CONFIG then
        return false
    end
    local capacity = item:getFillUnitCapacity(M.FILL_UNIT_INDEX)
    return capacity == 10 or capacity == 30 or (capacity == 20 and M.isDieselCanister(item))
end

--- Refusal text key or nil, room, and the trace of another fluid that the
--- refill replaces with its type. The item has passed isRefillable.
local function getRefillState(item, fillType)
    local fillLevel = item:getFillUnitFillLevel(M.FILL_UNIT_INDEX)
    local previousType = fillLevel > 0 and item:getFillUnitFillType(M.FILL_UNIT_INDEX) or nil
    local replacing = previousType ~= nil and previousType ~= fillType
    if M.getContentInfo(fillType) == nil or not item:getFillUnitSupportsFillType(M.FILL_UNIT_INDEX, fillType)
        or (replacing and not M.isEmptyVolume(fillLevel)) then
        return "ads_drum_pump_mismatch"
    end

    local room = item:getFillUnitCapacity(M.FILL_UNIT_INDEX) - fillLevel
    if room <= LITERS_EPSILON then return "ads_drum_pump_full" end
    -- Native FillUnit replaces traces below its change threshold. Preserve
    -- the previous trace for rollback if the donor refuses the debit.
    local trace = replacing and fillLevel or 0
    return nil, room + trace, trace, replacing and previousType or nil
end

-- Public API: other mods (racks, tanks) fill ADS canisters from their own stock
-- with the two functions below (DEVELOPMENT.md). Keep both signatures.

--- Litres of the fill type the canister takes now; 0 and a text key when it
--- takes none. Works on clients too.
function M.getCanisterRoom(canister, fillType)
    if not isRefillable(canister) then return 0, "ads_drum_pump_mismatch" end
    local blockKey, room = getRefillState(canister, fillType)
    return room or 0, blockKey
end

--- Server: adds up to the given litres. cost is the purchase value of the
--- offered litres; the canister takes the share of what fits. Returns the
--- accepted litres and their cost, which the caller removes from its stock.
function M.fillCanister(canister, fillType, liters, cost)
    if type(liters) ~= "number" or not (liters > 0 and liters < math.huge)
        or canister == nil or not canister.isServer then return 0, 0 end
    local room = M.getCanisterRoom(canister, fillType)
    if room <= 0 then return 0, 0 end
    local accepted = canister:addFillUnitFillLevel(canister:getOwnerFarmId(), M.FILL_UNIT_INDEX,
        math.min(liters, room), fillType, ToolType.UNDEFINED, nil) or 0
    if accepted <= 0 then return 0, 0 end
    local acceptedCost = AdvancedDamageSystem.sanitizeNumber(cost, 0, 0) * math.min(accepted / liters, 1)
    if acceptedCost > 0 then
        ADS_ServiceMaterial.setCost(canister, ADS_ServiceMaterial.getCost(canister) + acceptedCost)
    end
    return accepted, acceptedCost
end

-- ----------------------------------------------------------
--                       STANDING CANISTER
-- ----------------------------------------------------------
-- A canister that stands in the world is filled through its neck by a held
-- canister or a dispensing gun. For the pouring code it is a "drum pallet"
-- with one place: spec.pourVehicle is the canister, spec.pourDrumIndex is 1.

-- Middle of the open neck in the item's frame, the same point as pourSpout in
-- canisterHand.i3d and canister30Hand.i3d (the 30 l model is turned there).
local NECK_POSITION = {[10] = {0, 0.4390, 0.1000}, [30] = {0, 0.5923, -0.1398}}
-- Share of the item's up axis that points up; a canister lying down takes nothing.
local MIN_UPRIGHT = 0.8
-- Filler node of a service station -> its socket for ADS_DrumBung.
local fillerSockets = setmetatable({}, {__mode = "v"})

--- The neck a tool can pour into now ({index, node}, as a pump socket of
--- ADS_BarrelPallet; pose and hasCap are for ADS_DrumBung), or nil while the
--- canister is carried, stored or lying.
function M.getPourNeck(canister)
    if not isRefillable(canister) or M.isParked(canister) or M.getHeldByPlayer(canister) ~= nil
        or canister.rootNode == nil or canister.rootNode == 0
        or ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getStoredContainer(canister) ~= nil then return nil end
    local _, up = localDirectionToWorld(canister.rootNode, 0, 1, 0)
    if up < MIN_UPRIGHT then return nil end
    local spec = canister[MATERIAL_SPEC]
    if spec.pourNeck == nil then
        local mappings = canister.i3dMappings
        local node = mappings ~= nil and mappings.pourSpout ~= nil
            and I3DUtil.indexToObject(canister.components, "pourSpout", mappings) or nil
        if node == nil or node == 0 then
            local offset = NECK_POSITION[canister:getFillUnitCapacity(M.FILL_UNIT_INDEX)]
            if offset == nil then return nil end
            -- Deleted with the vehicle's own nodes.
            node = createTransformGroup("adsPourNeck")
            link(canister.rootNode, node)
            setTranslation(node, unpack(offset))
        end
        spec.pourNeck = {index = 1, node = node, pose = "NECK", hasCap = true}
    end
    return spec.pourNeck
end

local function canReachNeck(canister, player, tolerance)
    local neck = M.getPourNeck(canister)
    if neck == nil or player == nil or player.isDeleted or player.rootNode == nil or player:getIsInVehicle()
        or player.farmId == nil or player.farmId == 0 or player.farmId ~= canister:getOwnerFarmId() then return false end
    local x, y, z = localToWorld(player.rootNode, 0, 1, 0)
    local nx, ny, nz = getWorldTranslation(neck.node)
    local reach = ADS_Config.HAND_TOOLS.GRIP_MARKER_DISTANCE + (tolerance or 0)
    return (x - nx) ^ 2 + (y - ny) ^ 2 + (z - nz) ^ 2 <= reach ^ 2
end

-- ----------------------------------------------------------
--                       DRUM PUMP REFILL
-- ----------------------------------------------------------

local function getPumpFillState(pallet, index, item)
    if not isRefillable(item) or pallet == nil or pallet.isDeleted
        or pallet.isDeleting or pallet.markedForDeletion then
        return "ads_drum_pump_mismatch"
    end
    local drumLiters = ADS_BarrelPallet.getDrumLiters(pallet, index)
    if drumLiters == nil then return "ads_drum_pump_mismatch" end
    if drumLiters <= 0.000001 then return "ads_drum_pump_empty" end

    local fillType = pallet:getFillUnitFillType(index)
    local blockKey, room, trace, previousType = getRefillState(item, fillType)
    if blockKey ~= nil then return blockKey end
    return nil, fillType, room, drumLiters, trace, previousType
end

function M.getPumpFillBlockKey(pallet, index, item)
    local key = getPumpFillState(pallet, index, item)
    return key
end

function M.transferPumpLiters(pallet, index, item, liters)
    if pallet == nil or not pallet.isServer or item == nil or not item.isServer
        or type(liters) ~= "number" or not (liters > 0 and liters < math.huge) then return 0 end
    local blockKey, fillType, room, drumLiters, trace, previousType = getPumpFillState(pallet, index, item)
    if blockKey ~= nil then return 0 end

    local requested = math.min(liters, room, drumLiters)
    if requested <= 0 then return 0 end

    local itemFarmId = item:getOwnerFarmId()
    local toolType = ToolType.UNDEFINED
    local accepted = item:addFillUnitFillLevel(itemFarmId, M.FILL_UNIT_INDEX, requested, fillType, toolType, nil)
    if accepted == nil or accepted <= 0 then return 0 end

    local sourceDelta = pallet:addFillUnitFillLevel(pallet:getOwnerFarmId(), index, -accepted, fillType, toolType, nil)
    local transferred = math.clamp(-(sourceDelta or 0), 0, accepted)

    -- Native FillUnit can reject removal, for example on a dynamically mounted pallet.
    if transferred < accepted then
        item:addFillUnitFillLevel(itemFarmId, M.FILL_UNIT_INDEX, transferred - accepted, fillType, toolType, nil)
        if transferred == 0 and previousType ~= nil then
            item:addFillUnitFillLevel(itemFarmId, M.FILL_UNIT_INDEX, trace, previousType, toolType, nil)
        end
    end
    if transferred > 0 then
        ADS_ServiceMaterial.transferCost(pallet, item, transferred, drumLiters, index)
    end
    return transferred
end

-- ==========================================================
--                        POURING RULES
-- ==========================================================

local DEFAULT_POUR_LITERS_PER_SECOND = 0.4

-- Thin fluids (UTTO, coolant) pour faster than engine oil.
local function getPourRate(consumableKey)
    local handTools = ADS_Config ~= nil and ADS_Config.HAND_TOOLS or nil
    local rates = handTools ~= nil and handTools.CANISTER_POUR_LITERS_PER_SECOND or nil
    if type(rates) == "table" then
        return tonumber(rates[consumableKey]) or DEFAULT_POUR_LITERS_PER_SECOND
    end
    return tonumber(rates) or DEFAULT_POUR_LITERS_PER_SECOND
end

-- Fluids are only added with the engine stopped: a running engine keeps oil
-- in circulation and a hot cooling system is under pressure.
local function isEngineRunning(vehicle)
    if ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) ~= nil then
        return ADS_Maintenance.isServiceTargetRunning(vehicle)
    end
    vehicle = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or vehicle
    return vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
end

M.isPourTargetEngineRunning = isEngineRunning

local function isPourableVehicle(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted
        and (vehicle.spec_AdvancedDamageSystem ~= nil
            or vehicle.spec_AdvancedDamageSystemImplement ~= nil)
        and (vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded())
end

--- HVLP at a machine with work hydraulics on the transmission UTTO (shared
--- circuit) is the right idea with the wrong oil: name the oil to use. UTTO at a
--- separate circuit needs no rule, it simply tops up the transmission.
local function getNotApplicableReason(info, vehicle)
    if info ~= nil and info.consumableKey == "hydraulicOil" and vehicle.spec_AdvancedDamageSystem ~= nil
        and AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") == true
        and ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil") then
        return M.FEEDBACK.POUR_SHARED_HYDRAULIC
    end
    return M.FEEDBACK.POUR_NOT_APPLICABLE
end

--- Single rule set for client pre-checks and server validation. Returns a
--- FEEDBACK code when pouring is not possible, otherwise nil.
function M.getPourBlockReason(fillTypeIndex, canisterLiters, vehicle)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return M.FEEDBACK.FOR_SALE
    end
    if ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle) then
        return M.FEEDBACK.CONTRACT_LOCKED
    end
    if (tonumber(canisterLiters) or 0) <= LITERS_EPSILON then
        return M.FEEDBACK.POUR_CANISTER_EMPTY
    end

    if not isPourableVehicle(vehicle) then
        return M.FEEDBACK.POUR_NO_VEHICLE
    end

    local info = M.getFluidInfo(fillTypeIndex)
    local key = info ~= nil and ADS_Consumables.getFluidServiceKey(vehicle, info.consumableKey) or nil
    if key == nil then return getNotApplicableReason(info, vehicle) end

    -- MAX does not stop a refill: the system can be overfilled and, past the
    -- overfill ceiling, the fluid spills (see ADS_Consumables.addFluidVolume).
    local _, capacity = ADS_Consumables.getFluidRoomLiters(vehicle, key)
    if capacity <= 0 then
        return M.FEEDBACK.POUR_NOT_APPLICABLE
    end

    if isEngineRunning(vehicle) then
        return M.FEEDBACK.POUR_ENGINE_RUNNING
    end

    return nil
end

-- ----------------------------------------------------------
--                     CLIENT: TARGETING
-- ----------------------------------------------------------

local pourRaycast = { vehicle = nil, distance = math.huge }

function M.onPourRaycast(_, hitActorId, x, y, z, distance, nx, ny, nz, subShapeIndex, hitShapeId)
    local mission = g_currentMission
    local object = mission.nodeToObject[hitActorId] or mission:getNodeObject(hitActorId)

    if object == nil and hitShapeId ~= nil and hitShapeId ~= 0 then
        local parentId = hitShapeId
        while parentId ~= 0 do
            object = mission.nodeToObject[parentId] or mission:getNodeObject(parentId)
            if object ~= nil then
                break
            end
            parentId = getParent(parentId)
        end
    end

    if object ~= nil and object.getRootVehicle ~= nil then
        object = object:getRootVehicle()
    end

    if isPourableVehicle(object) and distance < pourRaycast.distance then
        pourRaycast.vehicle = object
        pourRaycast.distance = distance
        return false
    end

    return true
end

-- Keep the shared-circuit explanation available when HVLP has no filler to aim at.
local function findVehicleForPourNotice(player)
    if player == nil or player.targeter == nil then
        return nil
    end

    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil then
        return nil
    end

    pourRaycast.vehicle = nil
    pourRaycast.distance = math.huge
    raycastAll(x, y, z, dx, dy, dz, ADS_Config.SERVICE_POINTS.USE_DISTANCE, "onPourRaycast", M, nil, false, true)

    return pourRaycast.vehicle
end

--- Fill type and litres the held tool can pour, or nil. Other mods wrap this
--- function for their own pouring tools: keep its argument and return values.
function M.getHeldPourFluid(handTool)
    if M.isCanisterHandTool(handTool) then
        local spec = handTool[M.HAND_TOOL_SPEC_NAME]
        if spec.canPour and not spec.isReleased and not spec.releaseRequested then
            -- The physical canister also streams its fill unit. Read it when
            -- idle so a refill is visible without releasing and taking it again.
            local canister = spec.vehicle
            if canister ~= nil and not canister.isDeleted and canister.getFillUnitFillType ~= nil
                and canister.spec_fillUnit ~= nil and canister.spec_fillUnit.fillUnits ~= nil then
                local fillType = canister:getFillUnitFillType(M.FILL_UNIT_INDEX)
                if fillType == nil or fillType == FillType.UNKNOWN then
                    fillType = spec.fillTypeIndex
                end
                if not spec.isPouring then
                    local level = canister:getFillUnitFillLevel(M.FILL_UNIT_INDEX) or 0
                    return fillType, level > LITERS_EPSILON and level or 0
                end
                return fillType, spec.fillLevel
            end
            return spec.fillTypeIndex, spec.fillLevel
        end
    elseif ADS_OilBarrels ~= nil and ADS_OilBarrels.isGun ~= nil and ADS_OilBarrels.isGun(handTool) then
        return ADS_OilBarrels.getGunFluid(handTool)
    end
end

function M.getHeldPourKey(handTool)
    local fillTypeIndex, liters = M.getHeldPourFluid(handTool)
    local info = liters ~= nil and liters > LITERS_EPSILON and M.getFluidInfo(fillTypeIndex) or nil
    return info ~= nil and info.consumableKey or nil
end

--- Like getHeldPourKey, but also for a canister or a dispenser drum with a used
--- fluid, which goes into drums and other canisters only.
function M.getHeldContentKey(handTool)
    local key = M.getHeldPourKey(handTool)
    if key ~= nil or not M.isCanisterHandTool(handTool)
        and not (ADS_OilBarrels ~= nil and ADS_OilBarrels.isGun ~= nil and ADS_OilBarrels.isGun(handTool)) then return key end
    local fillTypeIndex, liters = M.getHeldPourFluid(handTool)
    local info = liters ~= nil and liters > LITERS_EPSILON and M.getContentInfo(fillTypeIndex) or nil
    return info ~= nil and info.consumableKey or nil
end

function M.findPourTarget(handTool)
    if ADS_WasteOilRefill ~= nil and M.isCanisterHandTool(handTool)
        and (g_gui == nil or not g_gui:getIsGuiVisible()) then
        local spec = handTool[M.HAND_TOOL_SPEC_NAME]
        local selected = spec.pourRequestVehicle
        if not spec.pourRequested or ADS_WasteOilRefill.isFiller(selected, spec.pourRequestDrumIndex) then
            local target, slot = ADS_WasteOilRefill.findFillerTarget(handTool:getCarryingPlayer(), selected)
            if target ~= nil then return target, slot end
        end
    end
    if ADS_ServicePointHud ~= nil then return ADS_ServicePointHud.getPourTarget(handTool) end
end

function M.getMissingPourTargetReason(handTool)
    if M.getHeldPourKey(handTool) == "hydraulicOil" then
        local vehicle = findVehicleForPourNotice(handTool:getCarryingPlayer())
        if vehicle ~= nil and not ADS_Consumables.isConsumableApplicable(vehicle, "hydraulicOil") then
            return getNotApplicableReason(M.getFluidInfo(M.getHeldPourFluid(handTool)), vehicle)
        end
    end
    return M.FEEDBACK.POUR_NO_VEHICLE
end

function M.getPourPointBlockReason(fillTypeIndex, liters, vehicle, player)
    local reason = M.getPourBlockReason(fillTypeIndex, liters, vehicle)
    if reason ~= nil then return reason end
    return M.getPourAccessBlockReason(vehicle, ADS_Consumables.getFluidServiceKey(vehicle, M.getFluidInfo(fillTypeIndex).consumableKey), player)
end

function M.getPourAccessBlockReason(vehicle, key, player)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return M.FEEDBACK.FOR_SALE
    end
    if ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle) then
        return M.FEEDBACK.CONTRACT_LOCKED
    end
    local carrier = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or nil
    if carrier ~= nil and ADS_Maintenance.isUnderService(carrier) then return M.FEEDBACK.POUR_NOT_APPLICABLE end
    if not ADS_ServicePoints.isFluidAccessWithinReach(vehicle, key, player) then
        return M.FEEDBACK.POUR_NO_VEHICLE
    end
    if not ADS_Workshop.canUseServiceTools(vehicle, player) then return M.FEEDBACK.POUR_NOT_APPLICABLE end
end

function M.getPourPointBlockKey(handTool, vehicle, player)
    local fillTypeIndex, liters = M.getHeldPourFluid(handTool)
    return FEEDBACK_TEXT_KEYS[M.getPourPointBlockReason(fillTypeIndex, liters, vehicle, player)]
end

-- ----------------------------------------------------------
--                     POURING INTO A DRUM
-- ----------------------------------------------------------
-- A canister and the dispensing gun can also refill a 200 l drum on a pallet
-- through its large bung (ADS_BarrelPallet). The pallet is then the pour target
-- and spec.pourDrumIndex the drum; nothing spills and no service is recorded.
-- The same functions take a standing canister or a generator (index 1),
-- and a service station tank (ADS_FieldServiceSkid, index is the tank's slot).

local function isStationTank(target, index)
    local skid = ADS_FieldServiceSkid
    return skid ~= nil and skid.getSlotTank ~= nil and skid.getSlotTank(target, index) ~= nil
end

local function getGeneratorFiller(target, index)
    local generator = ADS_DieselGenerator
    if index == 1 and generator ~= nil and generator.getFuelFiller ~= nil then
        return generator.getFuelFiller(target)
    end
end

local function isWasteOilFiller(target, index)
    return ADS_WasteOilRefill ~= nil and ADS_WasteOilRefill.isFiller(target, index)
end

--- Fill unit behind the index of a pour target.
function M.getPourUnit(target, index)
    return isStationTank(target, index) and ADS_FieldServiceSkid.getSlotTank(target, index) or index
end

--- Client: where the held tool goes at a canister neck or tank filler, or nil.
function M.getPourSocket(target, index)
    if target == nil or index == nil then return nil end
    if isWasteOilFiller(target, index) then return ADS_WasteOilRefill.getFillerSocket(target) end
    if isRefillable(target) then return index == 1 and M.getPourNeck(target) or nil end
    local node = getGeneratorFiller(target, index)
    if node == nil and isStationTank(target, index) then node = ADS_FieldServiceSkid.getSlotFiller(target, index) end
    if node == nil or node == 0 then return nil end
    local socket = fillerSockets[node] or {node = node, pose = "FILLER"}
    fillerSockets[node], socket.index = socket, index
    return socket
end

--- Client and server: the player stands at this drum, neck or filler and it is open.
function M.canReachPourTarget(target, index, player, tolerance)
    if isWasteOilFiller(target, index) then return ADS_WasteOilRefill.canReachFiller(target, player, tolerance) end
    if isRefillable(target) then return index == 1 and canReachNeck(target, player, tolerance) end
    if getGeneratorFiller(target, index) ~= nil then
        return ADS_DieselGenerator.canReachFuelFiller(target, player, tolerance)
    end
    if isStationTank(target, index) then return player ~= nil and ADS_FieldServiceSkid.canReachSlot(target, index, player) end
    return ADS_BarrelPallet ~= nil and ADS_BarrelPallet.canReachPump(target, index, player, tolerance)
        and not ADS_BarrelPallet.hasPump(target, index)
end

--- Litres of this fluid the target still takes, and whether another fluid is in it.
function M.getPourRoom(target, index, fillType)
    if isWasteOilFiller(target, index) then return ADS_WasteOilRefill.getRoom(target, fillType) end
    if isRefillable(target) then
        local room, key = M.getCanisterRoom(target, fillType)
        return room, key == "ads_drum_pump_mismatch"
    end
    if getGeneratorFiller(target, index) ~= nil then return ADS_DieselGenerator.getFuelRoom(target, fillType) end
    if isStationTank(target, index) then return ADS_FieldServiceSkid.getSlotRoom(target, index, fillType) end
    return ADS_BarrelPallet.getDrumRoom(target, index, fillType)
end

--- Client: name of the action at this target.
function M.getDrumPourTextKey(target, index)
    if isWasteOilFiller(target, index) then return "ads_wo8_refill_action" end
    if getGeneratorFiller(target, index) ~= nil then return "ads_canister_fill_generator" end
    if isStationTank(target, index) then return "ads_ws_detail_top_up" end
    return isRefillable(target) and "ads_drum_pump_fill" or "ads_drain_pan_pour"
end

-- Red diesel is available to compatible station tanks only. Keep the
-- ordinary canister and generator content registry unchanged.
function M.getPourContentInfo(fillType, target, index)
    if fillType ~= nil and fillType == FillType.RED_DIESEL and isStationTank(target, index) then
        return DIESEL_CONTENT
    end
    return M.getContentInfo(fillType)
end

--- Text key of the reason why this fluid cannot go into the drum, or nil.
function M.getDrumPourBlockKey(fillType, pallet, index, player, tolerance)
    if isWasteOilFiller(pallet, index) then
        local tool = player ~= nil and player:getHeldHandTool() or nil
        if not ADS_WasteOilRefill.canReachFiller(pallet, player, tolerance) then return FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_NO_VEHICLE] end
        if not ADS_WasteOilRefill.isOil(fillType) then return "ads_wo8_refill_oil_only" end
        if ADS_WasteOilRefill.isCanisterTransferBusy(pallet, tool) then return FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_WO8_BUSY] end
        if ADS_WasteOilRefill.getRoom(pallet, fillType) <= LITERS_EPSILON then return FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_ALREADY_MAX] end
        return nil
    end
    if not M.canReachPourTarget(pallet, index, player, tolerance) or M.getPourContentInfo(fillType, pallet, index) == nil then
        return FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_NO_VEHICLE]
    end
    local room, isOtherFluid = M.getPourRoom(pallet, index, fillType)
    if isOtherFluid then return "ads_drum_pump_mismatch" end
    if room > LITERS_EPSILON then return nil end
    if isStationTank(pallet, index) or getGeneratorFiller(pallet, index) ~= nil then
        return FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_ALREADY_MAX]
    end
    if not pallet:getFillUnitSupportsFillType(index, fillType) then return "ads_drum_pump_mismatch" end
    return isRefillable(pallet) and "ads_drum_pump_full" or FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_DRUM_FULL]
end

--- Server: checks the pour step or start. Returns the matching feedback of
--- the given table (M.FEEDBACK or ADS_OilBarrels.GUN_FEEDBACK), or nil.
function M.getDrumPourFeedback(fillType, pallet, index, player, feedback)
    local key = M.getDrumPourBlockKey(fillType, pallet, index, player,
        ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE)
    if key == nil then return nil end
    if key == FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_WO8_BUSY] and feedback.POUR_WO8_BUSY ~= nil then
        return feedback.POUR_WO8_BUSY
    end
    if key == FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_DRUM_FULL] then return feedback.POUR_DRUM_FULL or feedback.DRUM_FULL end
    if key == FEEDBACK_TEXT_KEYS[M.FEEDBACK.POUR_ALREADY_MAX] then return feedback.POUR_ALREADY_MAX or feedback.ALREADY_MAX end
    if key == "ads_drum_pump_mismatch" or key == "ads_wo8_refill_oil_only" then
        return feedback.POUR_DRUM_MISMATCH or feedback.DRUM_MISMATCH
    end
    return feedback.POUR_NO_VEHICLE or feedback.NO_VEHICLE
end

--- Server: moves litres from a fill unit into the drum with their share of the
--- purchase cost. sourceLiters is the amount that cost belongs to.
function M.pourIntoDrum(source, sourceUnit, fillType, pallet, index, liters, sourceLiters)
    liters = math.min(liters, (M.getPourRoom(pallet, index, fillType)))
    if liters <= 0 then return 0 end
    local palletFarmId, sourceFarmId, unit = pallet:getOwnerFarmId(), source:getOwnerFarmId(), M.getPourUnit(pallet, index)
    local added = pallet:addFillUnitFillLevel(palletFarmId, unit, liters, fillType, ToolType.UNDEFINED, nil) or 0
    if added <= 0 then return 0 end
    local delta = source:addFillUnitFillLevel(sourceFarmId, sourceUnit, -added, fillType, ToolType.UNDEFINED, nil)
    local moved = math.clamp(-(delta or 0), 0, added)
    if moved < added then
        pallet:addFillUnitFillLevel(palletFarmId, unit, moved - added, fillType, ToolType.UNDEFINED, nil)
    end
    if moved > 0 then
        -- Service stations exclude diesel from their workshop material balance.
        if getGeneratorFiller(pallet, index) ~= nil or (fillType == FillType.DIESEL and isStationTank(pallet, index)) then
            ADS_ServiceMaterial.consumeCost(source, moved, sourceLiters)
        else
            ADS_ServiceMaterial.transferCost(source, pallet, moved, sourceLiters, nil, index)
        end
    end
    return moved
end

--- Feedback for a target that got full, or nil: like the drum pump, a full
--- canister ends the pour without a message.
function M.getPourFullFeedback(target, feedback, index)
    if isRefillable(target) then return nil end
    if isStationTank(target, index) or getGeneratorFiller(target, index) ~= nil or isWasteOilFiller(target, index) then
        return feedback.POUR_REACHED_MAX or feedback.REACHED_MAX
    end
    return feedback.POUR_DRUM_FULL or feedback.DRUM_FULL
end

--- Level of the poured drum, canister or tank for the activity panel.
function M.refreshDrumPourDisplay(spec)
    local target = spec.pourVehicle
    if isWasteOilFiller(target, spec.pourDrumIndex) then
        spec.pourCapacity = ADS_WasteOilRefill.getCapacity()
        spec.pourLevel = ADS_WasteOilRefill.getLiters(target) / spec.pourCapacity
        return
    end
    if isRefillable(target) or isStationTank(target, spec.pourDrumIndex)
        or getGeneratorFiller(target, spec.pourDrumIndex) ~= nil then
        local unit = M.getPourUnit(target, spec.pourDrumIndex)
        spec.pourCapacity = target:getFillUnitCapacity(unit)
        spec.pourLevel = target:getFillUnitFillLevel(unit) / spec.pourCapacity
        return
    end
    spec.pourCapacity = ADS_BarrelPallet.getDrumCapacity(spec.pourVehicle)
    spec.pourLevel = (ADS_BarrelPallet.getDrumLiters(spec.pourVehicle, spec.pourDrumIndex) or 0) / spec.pourCapacity
end

-- ----------------------------------------------------------
--                       SERVER: POURING
-- ----------------------------------------------------------

-- A zero slot on the wire already means a vehicle. The server resolves
-- its engine tank independently, using the service station nozzle rules.
local DIESEL_FEEDBACK = {
    NO_VEHICLE = M.FEEDBACK.POUR_NO_VEHICLE,
    NOT_APPLICABLE = M.FEEDBACK.POUR_NOT_APPLICABLE,
    ENGINE_RUNNING = M.FEEDBACK.POUR_ENGINE_RUNNING,
    CONTRACT_LOCKED = M.FEEDBACK.CONTRACT_LOCKED,
    ALREADY_MAX = M.FEEDBACK.POUR_ALREADY_MAX
}

local function getDieselTarget(vehicle, player, fillType, liters)
    if fillType ~= FillType.DIESEL then return nil, M.FEEDBACK.POUR_NOT_APPLICABLE end
    if M.isEmptyVolume(liters or 0) then return nil, M.FEEDBACK.POUR_CANISTER_EMPTY end
    return ADS_FieldServiceSkid.getDieselFillInfo(vehicle, player, fillType, DIESEL_FEEDBACK)
end

local function refreshPourDisplay(spec)
    if spec.pourDieselTank ~= nil then
        spec.pourCapacity = spec.pourVehicle:getFillUnitCapacity(spec.pourDieselTank)
        spec.pourLevel = spec.pourVehicle:getFillUnitFillLevelPercentage(spec.pourDieselTank)
        return
    end
    if spec.pourDrumIndex ~= nil then
        M.refreshDrumPourDisplay(spec)
        return
    end
    local info = spec.pourConsumableKey
    if spec.pourVehicle ~= nil and info ~= nil then
        local _, capacity, level = ADS_Consumables.getFluidRoomLiters(spec.pourVehicle, info)
        spec.pourLevel = level
        spec.pourCapacity = capacity
    end
end

local function canPourWasteOil(handTool, source, player)
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    return handTool[M.HAND_TOOL_SPEC_NAME].canPour and player ~= nil and not player.isDeleted and player:getHeldHandTool() == handTool
        and source ~= nil and not source.isDeleted and not source.isDeleting and not source.markedForDeletion
        and M.isParked(source) and access ~= nil and access:canPlayerAccess(source, player)
end

--- A slot selects a drum or equipment filler. Engine tanks have no slot.
function M.startPourServer(player, handTool, vehicle, connection, drumIndex)
    if g_server == nil or not M.isCanisterHandTool(handTool) or handTool.isDeleted then
        return false
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec.isReleased or spec.isPouring or spec.pumping then
        return false
    end

    if player ~= nil and handTool:getCarryingPlayer() ~= player then
        return false
    end
    player = player or handTool:getCarryingPlayer()

    local isWasteOil = isWasteOilFiller(vehicle, drumIndex)
    if isWasteOil and not canPourWasteOil(handTool, spec.vehicle, player) then return false end
    local fillTypeIndex, canisterLiters, _, info = M.getCanisterFluid(spec.vehicle)
    local reason, dieselTank
    if drumIndex ~= nil then
        reason = (info == nil or canisterLiters <= LITERS_EPSILON) and M.FEEDBACK.POUR_CANISTER_EMPTY
            or M.getDrumPourFeedback(fillTypeIndex, vehicle, drumIndex, player, M.FEEDBACK)
    elseif info == DIESEL_CONTENT then
        dieselTank, reason = getDieselTarget(vehicle, player, fillTypeIndex, canisterLiters)
    else
        reason = M.getPourPointBlockReason(fillTypeIndex, canisterLiters, vehicle, player)
    end

    if reason ~= nil then
        sendFeedback(player, connection, reason)
        return false
    end
    if isWasteOil and not ADS_WasteOilRefill.begin(vehicle, handTool, spec.vehicle, M.FILL_UNIT_INDEX, false) then
        local feedback = ADS_WasteOilRefill.isTransferBusy(vehicle, handTool) and M.FEEDBACK.POUR_WO8_BUSY
            or M.FEEDBACK.POUR_NO_VEHICLE
        sendFeedback(player, connection, feedback)
        return false
    end

    spec.isPouring = true
    spec.pourVehicle = vehicle
    spec.pourPlayer = player
    spec.pourConnection = connection
    spec.pourDrumIndex = drumIndex
    spec.pourDieselTank = dieselTank
    spec.pourGenerator = getGeneratorFiller(vehicle, drumIndex) ~= nil
    spec.pourWasteOilMs = isWasteOil and 0 or nil
    local isTank = drumIndex ~= nil or dieselTank ~= nil
    spec.pourConsumableKey = isTank and info.consumableKey
        or ADS_Consumables.getFluidServiceKey(vehicle, info.consumableKey)
    spec.pourTier = info.tier
    local state = not isTank and ADS_Consumables.getConsumableState(vehicle, spec.pourConsumableKey) or nil
    spec.pourIsReplacement = state ~= nil and state.manualReplacementPending == true
    spec.pourLogEntry = nil
    spec.pourSyncTimer = 0
    spec.pourOverflowNotified = false
    refreshPourDisplay(spec)
    if spec.pourGenerator then ADS_DieselGenerator.setFuelCapOpenServer(vehicle, true) end

    handTool:raiseDirtyFlags(spec.dirtyFlag)
    handTool:raiseActive()
    log_dbg("Pour started into", vehicle.getFullName ~= nil and vehicle:getFullName() or vehicle:getName(), info.consumableKey)
    return true
end

function M.stopPourServer(handTool, feedback)
    local spec = handTool ~= nil and handTool[M.HAND_TOOL_SPEC_NAME] or nil
    if spec == nil or not spec.isPouring then
        return
    end

    if spec.pourWasteOilMs ~= nil then
        ADS_WasteOilRefill.finish(handTool)
    elseif spec.pourGenerator then
        ADS_DieselGenerator.setFuelCapOpenServer(spec.pourVehicle, false)
    elseif spec.pourDrumIndex == nil and spec.pourDieselTank == nil then
        M.syncPourLog(spec)
        local vehicle = spec.pourVehicle
        if vehicle ~= nil and not vehicle.isDeleted then
            ADS_Consumables.raiseDirty(vehicle)
        end
    end

    if feedback ~= nil then
        sendFeedback(spec.pourPlayer, spec.pourConnection, feedback)
    end

    spec.isPouring = false
    spec.pourVehicle, spec.pourDrumIndex, spec.pourDieselTank = nil, nil, nil
    spec.pourGenerator = nil
    spec.pourWasteOilMs = nil
    spec.pourPlayer = nil
    spec.pourConnection = nil
    spec.pourConsumableKey = nil
    spec.pourTier = nil
    spec.pourIsReplacement = nil

    if not handTool.isDeleted then
        handTool:raiseDirtyFlags(spec.dirtyFlag)
    end
end

local function updateTankPour(handTool, spec, dt)
    local canister, target, index = spec.vehicle, spec.pourVehicle, spec.pourDrumIndex
    local fillType, canisterLiters, _, fluid = M.getCanisterFluid(canister)
    local isWasteOil = spec.pourWasteOilMs ~= nil
    local tank, block
    if handTool:getCarryingPlayer() ~= spec.pourPlayer or fluid == nil
        or (isWasteOil and not canPourWasteOil(handTool, canister, spec.pourPlayer)) then
        block = M.FEEDBACK.POUR_NO_VEHICLE
    elseif spec.pourDieselTank ~= nil then
        tank, block = getDieselTarget(target, spec.pourPlayer, fillType, canisterLiters)
        if tank ~= spec.pourDieselTank then block = block or M.FEEDBACK.POUR_NOT_APPLICABLE end
    else
        block = M.getDrumPourFeedback(fillType, target, index, spec.pourPlayer, M.FEEDBACK)
    end
    if block ~= nil then
        M.stopPourServer(handTool, block)
        return
    end
    local liters = getPourRate(spec.pourConsumableKey) * dt * 0.001
    if canisterLiters - liters <= LITERS_EPSILON then liters = canisterLiters end
    local moved
    if isWasteOil then
        moved = ADS_WasteOilRefill.transfer(target, canister, M.FILL_UNIT_INDEX, fillType, liters, handTool)
    elseif tank ~= nil then
        liters = math.min(liters, target:getFillUnitFreeCapacity(tank, fillType))
        moved = ADS_FieldServiceSkid.pourDiesel(canister, M.FILL_UNIT_INDEX, target, tank, liters)
        if moved > 0 then ADS_ServiceMaterial.consumeCost(canister, moved, canisterLiters) end
    else
        moved = M.pourIntoDrum(canister, M.FILL_UNIT_INDEX, fillType, target, index, liters, canisterLiters)
    end

    local _, remainingLiters = M.getCanisterFluid(canister)
    spec.fillLevel = remainingLiters or 0
    refreshPourDisplay(spec)
    handTool:raiseDirtyFlags(spec.dirtyFlag)
    if spec.fillLevel <= LITERS_EPSILON then
        M.stopPourServer(handTool, M.FEEDBACK.POUR_CANISTER_EMPTIED)
    elseif tank ~= nil and target:getFillUnitFreeCapacity(tank, fillType) <= LITERS_EPSILON then
        M.stopPourServer(handTool, M.FEEDBACK.POUR_REACHED_MAX)
    elseif tank == nil and M.getPourRoom(target, index, fillType) <= LITERS_EPSILON then
        M.stopPourServer(handTool, M.getPourFullFeedback(target, M.FEEDBACK, index))
    elseif moved <= 0 and liters > 0 then
        M.stopPourServer(handTool, nil)
    else
        handTool:raiseActive()
    end
end

--- Server, every frame while pouring. Tanks stop at capacity. Only service
--- fluids in vehicle systems can exceed MAX and spill.
function M.updatePourServer(handTool, dt)
    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if not spec.isPouring then
        return
    end

    local canister = spec.vehicle
    local target = spec.pourVehicle
    local player = spec.pourPlayer
    if spec.pourDrumIndex ~= nil or spec.pourDieselTank ~= nil then
        if canister == nil or canister.isDeleted or target == nil or target.isDeleted then
            M.stopPourServer(handTool, nil)
            return
        end
        if spec.pourWasteOilMs ~= nil then
            spec.pourWasteOilMs = spec.pourWasteOilMs + dt
            if spec.pourWasteOilMs < ADS_Config.OIL_DRAIN_CART.PUMP_STEP_MS then handTool:raiseActive(); return end
            dt, spec.pourWasteOilMs = spec.pourWasteOilMs, 0
        end
        updateTankPour(handTool, spec, dt)
        return
    end
    if canister == nil or canister.isDeleted or not isPourableVehicle(target) then
        M.stopPourServer(handTool, nil)
        return
    end

    local rate = getPourRate(spec.pourConsumableKey)
    local block = handTool:getCarryingPlayer() ~= player and M.FEEDBACK.POUR_NO_VEHICLE
        or M.getPourAccessBlockReason(target, spec.pourConsumableKey, player)
    if block ~= nil then
        M.stopPourServer(handTool, block)
        return
    end

    if isEngineRunning(target) then
        M.stopPourServer(handTool, M.FEEDBACK.POUR_ENGINE_RUNNING)
        return
    end

    local fillTypeIndex, canisterLiters, _, fluid = M.getCanisterFluid(canister)
    if fluid == nil or ADS_Consumables.getFluidServiceKey(target, fluid.consumableKey) ~= spec.pourConsumableKey or fluid.tier ~= spec.pourTier then
        M.stopPourServer(handTool, M.FEEDBACK.POUR_NOT_APPLICABLE)
        return
    end
    local liters = math.min(rate * dt * 0.001, canisterLiters)
    if canisterLiters - liters <= LITERS_EPSILON then
        liters = canisterLiters
    end

    if liters > 0 then
        local _, drained = M.pourIntoVehicle(spec, canister, M.FILL_UNIT_INDEX, fillTypeIndex, target, liters, canisterLiters)
        if drained == 0 then
            M.stopPourServer(handTool, nil)
            return
        end
    end

    local _, remainingLiters = M.getCanisterFluid(canister)
    spec.fillLevel = remainingLiters or 0
    refreshPourDisplay(spec)
    handTool:raiseDirtyFlags(spec.dirtyFlag)
    handTool:raiseActive()

    -- The full consumables block is batched; the proxy streams the live values.
    spec.pourSyncTimer = (spec.pourSyncTimer or 0) + dt
    if spec.pourSyncTimer >= 1000 then
        spec.pourSyncTimer = 0
        M.syncPourLog(spec)
        ADS_Consumables.raiseDirty(target)
    end

    if spec.fillLevel <= LITERS_EPSILON then
        M.stopPourServer(handTool, M.FEEDBACK.POUR_CANISTER_EMPTIED)
    end
end

-- ----------------------------------------------------------
--                      CLIENT: REQUESTS
-- ----------------------------------------------------------

--- Client: warn about a drum that cannot take the held fluid. Shared by
--- canisters and the oil dispenser gun.
function M.showDrumPourBlock(fillType, pallet, index, player)
    local key = M.getDrumPourBlockKey(fillType, pallet, index, player)
    if key == nil then return false end
    if g_currentMission ~= nil then ADS_Utils.showWarningKey(key, 2000) end
    return true
end

function M.requestPourStart(handTool)
    if not M.isCanisterHandTool(handTool) or handTool.isDeleted then
        return
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec.pourRequested or spec.isReleased or spec.releaseRequested then
        return
    end

    local player = handTool:getCarryingPlayer()
    local vehicle, drumIndex = M.findPourTarget(handTool)
    local fillType, liters = M.getHeldPourFluid(handTool)
    if drumIndex ~= nil then
        if M.isEmptyVolume(liters or 0) then
            M.showFeedback(M.FEEDBACK.POUR_CANISTER_EMPTY)
            return
        end
        if M.showDrumPourBlock(fillType, vehicle, drumIndex, player) then return end
    elseif fillType ~= nil and fillType == FillType.DIESEL then
        local _, reason = getDieselTarget(vehicle, player, fillType, liters)
        if reason ~= nil then
            M.showFeedback(reason)
            return
        end
    else
        local reason = M.getPourBlockReason(fillType, liters, vehicle)
        if reason == M.FEEDBACK.POUR_NO_VEHICLE then reason = M.getMissingPourTargetReason(handTool) end
        if reason ~= nil then
            M.showFeedback(reason)
            return
        end
    end

    spec.pourRequested = true
    spec.pourRequestVehicle, spec.pourRequestDrumIndex = vehicle, drumIndex
    spec.pourHudTargetIsTank = drumIndex ~= nil or (fillType ~= nil and fillType == FillType.DIESEL)
    spec.pourAcknowledged = false
    handTool:raiseActive()

    if g_server ~= nil then
        M.startPourServer(player, handTool, vehicle, nil, drumIndex)
    else
        ADS_CanisterEvent.sendPourRequest(handTool, vehicle, true, drumIndex)
    end
end

function M.requestPourStop(handTool)
    if not M.isCanisterHandTool(handTool) then
        return
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if not spec.pourRequested then
        return
    end

    spec.pourRequested = false
    spec.pourRequestVehicle, spec.pourRequestDrumIndex = nil, nil

    if handTool.isDeleted then
        return
    end

    if g_server ~= nil then
        M.stopPourServer(handTool, nil)
    else
        ADS_CanisterEvent.sendPourRequest(handTool, nil, false)
    end
end

--- Client, every frame while the pour button is held: stop when the player
--- looks away, and forget the request once the server ended the pour.
function M.updatePourClient(handTool)
    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if not spec.pourRequested then
        return
    end

    if spec.isPouring and not spec.pourAcknowledged then
        spec.pourAcknowledged = true
        if ADS_ServicePointHud ~= nil and not spec.pourHudTargetIsTank then
            local key = ADS_Consumables.getFluidServiceKey(spec.pourRequestVehicle, M.getHeldPourKey(handTool))
            ADS_ServicePointHud.invalidateFluidInspection(spec.pourRequestVehicle, key)
        end
    elseif not spec.isPouring and spec.pourAcknowledged then
        spec.pourRequested = false
        spec.pourRequestVehicle, spec.pourRequestDrumIndex = nil, nil
        return
    end

    local target, drumIndex = M.findPourTarget(handTool)
    if target ~= spec.pourRequestVehicle or drumIndex ~= spec.pourRequestDrumIndex then
        M.requestPourStop(handTool)
        return
    end

    handTool:raiseActive()
end

--- Client HUD data for the local player's active pour, or nil.
function M.getLocalPourDisplay()
    local player = g_localPlayer
    if player == nil then
        return nil
    end

    local handTool = player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool
    if not M.isCanisterHandTool(handTool) then
        return nil
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if not spec.isPouring or (spec.pourCapacity or 0) <= 0 then
        return nil
    end

    -- The proxy streams the canister's litres while pouring.
    return {
        consumableKey = spec.pourConsumableKey or spec.pourHudTargetIsTank and M.getHeldContentKey(handTool)
            or ADS_Consumables.getFluidServiceKey(spec.pourRequestVehicle, M.getHeldPourKey(handTool)),
        targetIsTank = spec.pourHudTargetIsTank,
        level = spec.pourLevel or 0,
        capacity = spec.pourCapacity,
        liters = (spec.pourLevel or 0) * spec.pourCapacity,
        sourceKind = "canister",
        sourceLiters = spec.fillLevel or 0,
        sourceCapacity = spec.capacity or 0
    }
end


-- ==========================================================
--                      PART INSTALL
-- ==========================================================

-- A carried fixed-size part (battery, air filter) behind its hand proxy.

local function getCarriedPartState(handTool)
    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec == nil or spec.canPour or spec.isToolProxy or ADS_ConsumablePack == nil then
        return nil
    end
    return ADS_ConsumablePack.getPartState(spec.vehicle)
end

local partPointKeys = {battery = {"battery"}, airFilter = {"airFilter"}}

function M.getPartPointKeys(handTool)
    local spec = handTool ~= nil and not handTool.isDeleted and handTool[M.HAND_TOOL_SPEC_NAME] or nil
    if spec == nil or spec.isReleased or spec.releaseRequested or spec.canPour or spec.isToolProxy
        or ADS_ConsumablePack == nil then return nil end
    local targetId = ADS_ConsumablePack.getPartTargetId(spec.vehicle)
    return partPointKeys[targetId]
end

function M.isPartHandTool(handTool)
    return M.getPartPointKeys(handTool) ~= nil
end

function M.getInstallPointOffset(vehicle, key, handTool)
    local keys = M.getPartPointKeys(handTool)
    if keys ~= nil and keys[1] == key then return ADS_ServicePoints.getInspectionPointOffset(vehicle, key) end
end

function M.getInstallPointBlockKey(vehicle, player, key, handTool)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or player:getHeldHandTool() ~= handTool
        or handTool:getCarryingPlayer() ~= player or not ADS_ServicePoints.canAccess(vehicle, player) then
        return "ads_service_point_unavailable"
    end
    local _, offset = M.getInstallPointOffset(vehicle, key, handTool)
    if offset == nil or not ADS_ServicePoints.isDrainWithinReach(vehicle, offset, getWorldTranslation(player.rootNode)) then
        return "ads_service_point_unavailable"
    end
    local reason = ADS_Consumables.getPartInstallBlockReason(vehicle, key, getCarriedPartState(handTool), player)
    if reason ~= nil then return ADS_Consumables.getPartBlockTextKey(reason) end
end

-- Running work rechecks the projected point on the existing target interval.
local INSTALL_TARGET_CHECK_MS = 200
-- The sample is as long as PART_INSTALL_DURATION_MS, so one playback covers
-- the whole process.
local INSTALL_SOUND_ID = "vehicle.partInstallation"

local function blockFeedback(reason)
    return M.FEEDBACK.INSTALL_BLOCK_BASE + (reason or ADS_Consumables.PART_BLOCK_REASONS.NOT_APPLICABLE)
end

-- ----------------------------------------------------------
--                      CLIENT: REQUEST
-- ----------------------------------------------------------

--- Client: only the aimed, reachable service point can receive a carried part.
function M.findInstallTarget(handTool)
    if not M.isPartHandTool(handTool) or ADS_ServicePointHud == nil then return nil end
    return ADS_ServicePointHud.getPartInstallTarget(handTool)
end

-- The point HUD owns selection and progress; the existing timed swap owns the item.
local activeInstall = nil

-- The install sound follows the client-side process of the acting player.
local function setInstallSoundState(vehicle, shouldPlay)
    if ADS_Audio == nil then
        return
    end

    if shouldPlay then
        ADS_Audio.play(vehicle, INSTALL_SOUND_ID)
    else
        ADS_Audio.stop(vehicle, INSTALL_SOUND_ID)
    end
end

local function clearInstallActivity()
    if activeInstall ~= nil then
        -- The install sound belongs to the target vehicle and runs for the
        -- whole process; it is cut with the activity it belongs to.
        setInstallSoundState(activeInstall.vehicle, false)
    end
    activeInstall = nil
end


local function sendInstall(handTool, vehicle)
    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if handTool.isDeleted or spec == nil or spec.isReleased then
        return
    end
    if g_server ~= nil then
        M.installServer(handTool:getCarryingPlayer(), handTool, vehicle, nil)
    else
        ADS_CanisterEvent.sendInstallRequest(handTool, vehicle)
    end
end

local function startInstall(handTool, vehicle, targetId)
    activeInstall = {
        handTool = handTool,
        vehicle = vehicle,
        targetId = targetId,
        elapsed = 0,
        duration = math.max(getSetting("PART_INSTALL_DURATION_MS", 6000), 0),
        checkTimer = INSTALL_TARGET_CHECK_MS
    }
    setInstallSoundState(vehicle, true)
    handTool:raiseActive()
end

function M.isInstallInProgress(handTool)
    return activeInstall ~= nil and (handTool == nil or activeInstall.handTool == handTool)
end

function M.getInstallProgress(handTool)
    if M.isInstallInProgress(handTool) then
        return activeInstall.duration > 0 and math.min(activeInstall.elapsed / activeInstall.duration, 1) or 1
    end
end

--- Client: stops a running install of this proxy (nil: any).
function M.cancelInstall(handTool, showMessage)
    if activeInstall == nil or (handTool ~= nil and activeInstall.handTool ~= handTool) then
        return
    end
    clearInstallActivity()
    if showMessage and g_currentMission ~= nil then
        ADS_Utils.showWarningKey("ads_part_install_cancelled", 2000)
    end
end

--- Client: advances the running install. Looking away, walking off, dropping
--- the part or a rule change (engine started) cancels it.
function M.updateInstallClient(handTool, dt)
    local install = activeInstall
    if install == nil or install.handTool ~= handTool then
        return
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if handTool.isDeleted or spec == nil or spec.isReleased or spec.releaseRequested
        or not handTool:getIsHeld() then
        M.cancelInstall(handTool, true)
        return
    end

    install.checkTimer = install.checkTimer - dt
    if install.checkTimer <= 0 then
        install.checkTimer = INSTALL_TARGET_CHECK_MS
        if M.findInstallTarget(handTool) ~= install.vehicle then
            M.cancelInstall(handTool, true)
            return
        end
        local blockKey = M.getInstallPointBlockKey(install.vehicle, handTool:getCarryingPlayer(), install.targetId, handTool)
        if blockKey ~= nil then
            clearInstallActivity()
            if g_currentMission ~= nil then ADS_Utils.showWarningKey(blockKey, 2000) end
            return
        end
    end

    install.elapsed = install.elapsed + dt
    local progress = install.duration > 0 and math.min(install.elapsed / install.duration, 1) or 1
    -- Progress is rendered on the selected service point, not the bottom context.

    if progress >= 1 then
        clearInstallActivity()
        sendInstall(handTool, install.vehicle)
    else
        handTool:raiseActive()
    end
end

function M.requestInstall(handTool)
    if not M.isCanisterHandTool(handTool) or handTool.isDeleted then
        return
    end

    -- The primary action again stops a running install.
    if M.isInstallInProgress(handTool) then
        M.cancelInstall(handTool, true)
        return
    end

    local partState = getCarriedPartState(handTool)
    local vehicle = M.findInstallTarget(handTool)
    if partState == nil or vehicle == nil then
        M.showFeedback(blockFeedback(ADS_Consumables.PART_BLOCK_REASONS.NOT_APPLICABLE))
        return
    end

    local blockKey = M.getInstallPointBlockKey(vehicle, handTool:getCarryingPlayer(), partState.targetId, handTool)
    if blockKey ~= nil then
        if g_currentMission ~= nil then ADS_Utils.showWarningKey(blockKey, 2000) end
        return
    end

    -- An occupied slot is a replacement without a confirmation: the removed
    -- part ends up in the hands (installServer).
    startInstall(handTool, vehicle, partState.targetId)
end

-- ----------------------------------------------------------
--                       SERVER: INSTALL
-- ----------------------------------------------------------

function M.isFieldFilterHandTool(handTool)
    local spec = handTool ~= nil and not handTool.isDeleted and handTool[M.HAND_TOOL_SPEC_NAME] or nil
    return spec ~= nil and not spec.isReleased and spec.filterGripNode ~= nil
end

function M.getHeldFieldFilter(handTool)
    if not M.isFieldFilterHandTool(handTool) then return nil end
    local filter = handTool[M.HAND_TOOL_SPEC_NAME].vehicle
    if ADS_SparePartsBox == nil or not ADS_SparePartsBox.isLooseFilter(filter) or ADS_SparePartsBox.isReserved(filter) then
        return nil
    end
    local state = ADS_SparePartsBox.getState(filter)
    if not state.isPreview and ADS_Consumables.getFieldFilterNameKey(state.componentId) ~= nil then
        return filter, state
    end
end

local function finishPartInstall(player, handTool, vehicle, detail, partState, connection)
    -- The part is in the vehicle now: the parked item goes for good and the
    -- hand proxy ends without a regular release (nothing to put back).
    local materialCost = ADS_ServiceMaterial.consumeCost(detail, 1, 1)
    ADS_Maintenance.recordManualService(vehicle, ADS_Maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE,
        partState.targetId, partState.quality, materialCost)
    serverParked[detail] = nil
    detail:delete()
    finishProxy(handTool)

    if ADS_ConsumableActionEvent ~= nil and ADS_ConsumableActionEvent.refreshDialogs ~= nil then
        ADS_ConsumableActionEvent.refreshDialogs(vehicle)
    end

    sendFeedback(player, connection, M.FEEDBACK.INSTALL_SUCCESS)
end

function M.installFieldFilterServer(player, handTool, vehicle, key, connection)
    if g_server == nil or ADS_FieldFilters.getPointBlockKey(vehicle, player, key, handTool) ~= nil then return false end

    local filter, state = M.getHeldFieldFilter(handTool)
    if filter == nil or handTool:getCarryingPlayer() ~= player then return false end
    local partState = ADS_FieldFilters.getInstallState(state)
    local installed, reason = ADS_Consumables.installPart(vehicle, key, partState, player)
    if not installed then
        sendFeedback(player, connection, blockFeedback(reason))
        return false
    end
    finishPartInstall(player, handTool, vehicle, filter, partState, connection)
    return true
end

--- Server: installs the part carried by the hand proxy into the vehicle. The
--- parked part and its hand proxy end without returning anything.
function M.installServer(player, handTool, vehicle, connection)
    if g_server == nil or not M.isCanisterHandTool(handTool) or handTool.isDeleted then
        return false
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec == nil or spec.isReleased
        or (player ~= nil and handTool:getCarryingPlayer() ~= player) then
        return false
    end

    local detail = spec.vehicle
    local partState = getCarriedPartState(handTool)
    if partState == nil or detail == nil or detail.isDeleted
        or vehicle == nil or vehicle.isDeleted or not isPourableVehicle(vehicle) then
        sendFeedback(player, connection, M.FEEDBACK.INSTALL_FAILED)
        return false
    end

    if M.getInstallPointBlockKey(vehicle, player, partState.targetId, handTool) ~= nil then
        sendFeedback(player, connection, M.FEEDBACK.INSTALL_FAILED)
        return false
    end

    -- A replacement hands the removed part to the player: its state is taken
    -- before the new part overwrites the slot.
    local previousState = nil
    if ADS_Consumables.isConsumableInstalled(vehicle, partState.targetId) then
        previousState = ADS_Consumables.extractPartState(vehicle, partState.targetId)
    end

    -- installPart repeats the install rules (size, engine, ignition) and
    -- checks the access of the requesting player.
    local installed, reason = ADS_Consumables.installPart(vehicle, partState.targetId, partState, player)
    if not installed then
        sendFeedback(player, connection, blockFeedback(reason))
        return false
    end

    finishPartInstall(player, handTool, vehicle, detail, partState, connection)

    if previousState ~= nil and ADS_ConsumablePack ~= nil then
        ADS_ConsumablePack.spawnPartIntoHandsServer(player, vehicle, partState.targetId, previousState, connection)
    end
    return true
end


-- ==========================================================
--                     HAND ACTION HINTS
-- ==========================================================

-- Client texts of the bottom action card (ADS_Hud.showHandActionContext): what the
-- held item's primary action will do to the targeted vehicle. They use the
-- same rules as the requests, so a hint only shows when the action can start.

-- Icons are paths relative to the mod directory (ADS_Hud.getModIcon).
local POUR_HINTS = {
    gearOil = { textKey = "ads_hint_top_up_gear_oil", icon = "images/icons/service/consumables/gearOil.dds" },
    motorOil = { textKey = "ads_hint_top_up_motor_oil", icon = "images/icons/service/consumables/motorOil.dds" },
    -- separateTextKey: the UTTO only serves the transmission next to separate work hydraulics.
    transmissionHydraulicOil = { textKey = "ads_hint_top_up_transmission_hydraulic_oil", separateTextKey = "ads_hint_top_up_transmission_oil",
        icon = "images/icons/service/consumables/transmissionHydraulicOil.dds" },
    hydraulicOil = { textKey = "ads_hint_top_up_hydraulic_oil", icon = "images/icons/service/consumables/hydraulicOil.dds" },
    coolant = { textKey = "ads_hint_top_up_coolant", icon = "images/icons/service/consumables/coolant.dds" }
}


local function getVehicleName(vehicle)
    return vehicle.getFullName ~= nil and vehicle:getFullName() or ""
end

local function canLocalPlayerAccess(vehicle)
    local mission = g_currentMission
    if mission == nil or mission.accessHandler == nil or g_localPlayer == nil then
        return true
    end
    return ADS_Workshop.canUseServiceTools(vehicle, g_localPlayer)
end

--- Client: "Top up <fluid> in <vehicle>" and its icon for a pourable
--- consumable, or nil. Shared by canisters and the oil dispenser gun.
function M.getPourHintText(consumableKey, vehicle)
    if vehicle == nil or not canLocalPlayerAccess(vehicle) then return nil end
    local key = ADS_Consumables.getFluidServiceKey(vehicle, consumableKey)
    local hint = POUR_HINTS[key or consumableKey or ""]
    if hint == nil then
        return nil
    end
    local textKey, icon = hint.textKey, hint.icon
    if key == "hydraulicOil" and ADS_Consumables.getFluidMaterialKey(vehicle, key) == "transmissionHydraulicOil" then
        textKey = "ads_hint_top_up_header_hydraulic_utto"
        icon = POUR_HINTS.transmissionHydraulicOil.icon
    elseif hint.separateTextKey ~= nil and ADS_Consumables.hasSeparateHydraulicOil(vehicle) then
        textKey = hint.separateTextKey
    end
    local name = getVehicleName(vehicle)
    local actionKey = textKey:gsub("^ads_hint_", "ads_action_")
    return string.format(g_i18n:getText(textKey), name), icon, nil, nil, g_i18n:getText(actionKey), name
end

--- Client: hint line and icon for a drum under the crosshair, or nil; its
--- marker names the reason when the drum refuses the fluid.
function M.getDrumPourHint(fillType, pallet, index, player)
    if M.getDrumPourBlockKey(fillType, pallet, index, player) ~= nil then return nil end
    local title = g_i18n:getText(M.getDrumPourTextKey(pallet, index))
    return title, "images/icons/workshop/workshop_fluid_top_up.dds", nil, nil, title
end

--- Client: warning line and icon for HVLP aimed at a shared circuit, or nil.
--- Shared by canisters and the oil dispenser gun.
function M.getPourBlockNotice(reason)
    if reason ~= M.FEEDBACK.POUR_SHARED_HYDRAULIC then
        return nil
    end
    return g_i18n:getText(FEEDBACK_TEXT_KEYS[reason]), POUR_HINTS.hydraulicOil.icon
end

--- Client: hint text and icon of a held canister, or nil when it cannot
--- pour right now. The third result is a warning, the fourth overrides the input
--- label. Optional fifth and sixth results supply the card title and target.
function M.getPourHint(handTool)
    local spec = M.isCanisterHandTool(handTool) and handTool[M.HAND_TOOL_SPEC_NAME] or nil
    if spec == nil or not spec.canPour or spec.isReleased then
        return nil
    end

    local vehicle, drumIndex = M.findPourTarget(handTool)
    local fillType, liters = M.getHeldPourFluid(handTool)
    if drumIndex ~= nil then
        if isWasteOilFiller(vehicle, drumIndex) then
            local key = M.getDrumPourBlockKey(fillType, vehicle, drumIndex, handTool:getCarryingPlayer())
            if key ~= nil then return nil, nil, g_i18n:getText(key) end
            return g_i18n:getText("ads_wo8_refill_action"), "images/icons/workshop/workshop_fluid_top_up.dds", nil,
                "ads_wo8_refill_action"
        end
        return M.getDrumPourHint(fillType, vehicle, drumIndex, handTool:getCarryingPlayer())
    end
    if fillType ~= nil and fillType == FillType.DIESEL then
        if getDieselTarget(vehicle, handTool:getCarryingPlayer(), fillType, liters) == nil then return nil end
        local title = g_i18n:getText("ads_skid_gun_refuel")
        return title, "images/icons/hud/hud_fuel_level.dds", nil, "ads_skid_gun_refuel", title, getVehicleName(vehicle)
    end
    local reason = M.getPourBlockReason(fillType, liters, vehicle)
    if reason == M.FEEDBACK.POUR_NO_VEHICLE then reason = M.getMissingPourTargetReason(handTool) end
    if reason ~= nil then
        local notice, icon = M.getPourBlockNotice(reason)
        return nil, icon, notice
    end

    local info = M.getFluidInfo(fillType)
    return M.getPourHintText(info ~= nil and info.consumableKey or nil, vehicle)
end


-- ==========================================================
--                     DESTROY HELD ITEM
-- ==========================================================

--- Client: destroys the item held in a firm grip (canister or part) after a
--- confirmation. The item is gone for good.
function M.requestDestroy(handTool)
    if not M.isCanisterHandTool(handTool) or handTool.isDeleted then
        return
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec.isReleased or spec.releaseRequested then
        return
    end

    local item = spec.vehicle
    local name = item ~= nil and item.getName ~= nil and item:getName() or g_i18n:getText("ads_part_hand_name")
    YesNoDialog.show(function(_, yes)
        if not yes or handTool.isDeleted or spec.isReleased or spec.releaseRequested then
            return
        end
        M.cancelInstall(handTool, false)
        M.requestPourStop(handTool)
        if g_server ~= nil then
            M.destroyServer(handTool:getCarryingPlayer(), handTool)
        else
            ADS_CanisterEvent.sendDestroyRequest(handTool)
        end
    end, handTool, string.format(g_i18n:getText("ads_item_destroy_confirm_message"), name),
        g_i18n:getText("ads_item_destroy_confirm_title"))
end

--- Server: deletes the parked item behind the proxy and ends the proxy.
function M.destroyServer(player, handTool)
    if g_server == nil or not M.isCanisterHandTool(handTool) or handTool.isDeleted then
        return false
    end

    local spec = handTool[M.HAND_TOOL_SPEC_NAME]
    if spec.isReleased or (player ~= nil and handTool:getCarryingPlayer() ~= player) then
        return false
    end

    M.stopPourServer(handTool, nil)

    local item = spec.vehicle
    if item ~= nil then
        serverParked[item] = nil
        if not item.isDeleted then
            item:delete()
        end
    end

    finishProxy(handTool)
    return true
end


-- ==========================================================
--                      INFO BOX TITLE
-- ==========================================================
-- The base Pallet specialization titles the info box of every pallet-type
-- vehicle "Pallet" - loose canisters, cartridges and parts included. ADS
-- items name themselves instead: a loaded pallet says what it carries
-- (ADS_ConsumablePack, ADS_BarrelPallet), anything else shows its store
-- name. Other mods' pallets keep the base title.
-- Pallet.registerFunctions picks this function up in TypeManager:finalizeTypes,
-- which runs after the mod scripts are sourced.

function M.getInfoBoxTitle(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.customEnvironment ~= MOD_NAME then
        return nil
    end
    local title = nil
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.getInfoBoxTitle ~= nil then
        title = ADS_ConsumablePack.getInfoBoxTitle(vehicle)
    end
    if title == nil and ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getInfoBoxTitle ~= nil then
        title = ADS_BarrelPallet.getInfoBoxTitle(vehicle)
    end
    if title == nil and vehicle.getName ~= nil then
        local name = vehicle:getName()
        if name ~= nil and name ~= "" and name ~= "Unknown" then
            title = name
        end
    end
    return title
end

if Pallet ~= nil and Pallet.getInfoBoxTitle ~= nil then
    -- Keep the base function across savegame reloads (scripts are sourced again).
    Pallet.adsBaseGetInfoBoxTitle = Pallet.adsBaseGetInfoBoxTitle or Pallet.getInfoBoxTitle
    Pallet.getInfoBoxTitle = function(self, ...)
        local title = ADS_Canisters ~= nil and ADS_Canisters.getInfoBoxTitle ~= nil
            and ADS_Canisters.getInfoBoxTitle(self) or nil
        return title or Pallet.adsBaseGetInfoBoxTitle(self, ...)
    end
end

-- ==========================================================
--                  FALL-THROUGH RESCUE (SERVER)
-- ==========================================================

-- Tracks the loose tools marked groundRescue in TOOL_ITEMS. Shop previews are
-- left out: the shop hall lies below the terrain, so a rescue would take the
-- item out of the preview.
-- Rebuilt every GROUND_RESCUE_SCAN_MS; checked every GROUND_RESCUE_CHECK_MS.
local rescueObjects = setmetatable({}, { __mode = "k" })
local rescueScanElapsed, rescueCheckElapsed = math.huge, 0

local function isShopPreview(vehicle)
    return VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG
end

local function isLooseInWorld(vehicle)
    return not vehicle.isDeleted and not vehicle.isDeleting and vehicle.rootNode ~= nil
        and vehicle.isAddedToPhysics and not M.isParked(vehicle)
        and vehicle.dynamicMountObject == nil and vehicle.tensionMountObject == nil
end

local function rescueObject(vehicle, entry, config, terrainY, x, z)
    local _, rotY = getWorldRotation(vehicle.rootNode)
    local tx, ty, tz = x, terrainY, z
    if entry.x ~= nil then
        tx, tz = entry.x, entry.z
        ty = math.max(entry.y, getTerrainHeightAtWorldPos(g_terrainNode, tx, 0, tz))
    end
    ty = ty + config.GROUND_RESCUE_LIFT
    -- A body in physics would write its own (underground) pose back over a
    -- plain node move, so it leaves physics for the move, like a parked item.
    -- Re-adding it also starts it at rest.
    vehicle:removeFromPhysics()
    vehicle:setAbsolutePosition(tx, ty, tz, 0, rotY or 0, 0)
    vehicle:addToPhysics()
    if vehicle.raiseActive ~= nil then vehicle:raiseActive() end
    log_dbg("Rescued object from below the terrain", vehicle.rootNode)
end

function M.updateGroundRescueServer(dt)
    if g_terrainNode == nil or g_currentMission == nil or g_currentMission.vehicleSystem == nil then return end
    local config = ADS_Config.HAND_TOOLS
    rescueScanElapsed = rescueScanElapsed + dt
    if rescueScanElapsed >= config.GROUND_RESCUE_SCAN_MS then
        rescueScanElapsed = 0
        for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
            if rescueObjects[vehicle] == nil and not isShopPreview(vehicle) then
                local definition = getToolItemDefinition(vehicle)
                if definition ~= nil and definition.groundRescue then
                    rescueObjects[vehicle] = {}
                end
            end
        end
    end
    rescueCheckElapsed = rescueCheckElapsed + dt
    if rescueCheckElapsed < config.GROUND_RESCUE_CHECK_MS then return end
    rescueCheckElapsed = 0
    for vehicle, entry in pairs(rescueObjects) do
        if vehicle.isDeleted then
            rescueObjects[vehicle] = nil
        elseif isLooseInWorld(vehicle) then
            local x, y, z = getWorldTranslation(vehicle.rootNode)
            local terrainY = getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z)
            if y < terrainY - config.GROUND_RESCUE_DEPTH then
                rescueObject(vehicle, entry, config, terrainY, x, z)
            elseif y >= terrainY - config.GROUND_RESCUE_SAFE_DEPTH then
                entry.x, entry.y, entry.z = x, y, z
            end
        else
            -- Held, stored or mounted: the next free position starts afresh.
            entry.x, entry.y, entry.z = nil, nil, nil
        end
    end
end

-- ==========================================================
--                    ADS_SERVICE_MATERIAL
-- ==========================================================
-- The unallocated purchase cost belongs to a physical consumable, not its
-- hand proxy. Chain oil carries its cost from box to bottle to lever oiler.
-- Parts split it when extracted; fluids carry it between the
-- pallet and trolley. Using a material allocates its proportional cost once.
-- A material bought outside the shop (a parts box from the parts menu) hands
-- its purchase cost in through the loading parameter M.LOAD_PARAMETER.
-- Native pallet storage restores the same saved cost through ADS_ObjectStorage
-- before initialization, so withdrawals cannot allocate a new purchase cost.

ADS_ServiceMaterial = ADS_ServiceMaterial or {}
local M = ADS_ServiceMaterial
local MATERIAL_SAVE_KEY = g_currentModName .. ".adsServiceMaterial"
M.LOAD_PARAMETER = "adsServiceMaterialCost"

local function sanitizeCost(value)
    return AdvancedDamageSystem.sanitizeNumber(value, 0, 0)
end

function M.prerequisitesPresent(specializations)
    return true
end

function M.initSpecialization()
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT,
        "vehicles.vehicle(?)." .. MATERIAL_SAVE_KEY .. "#remainingCost", "Unallocated material purchase cost")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL,
        "vehicles.vehicle(?)." .. MATERIAL_SAVE_KEY .. "#hasCanisterTape", "Canister has a handwritten contents label")
end

function M.registerEventListeners(vehicleType)
    for _, name in ipairs({"onLoad", "onLoadFinished", "onDelete", "onFillUnitFillLevelChanged", "saveToXMLFile", "onWriteStream",
        "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, name, M)
    end
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSellPrice", M.getSellPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeSold", M.getCanBeSold)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getName", M.getName)
    if vehicleType.name == CANISTER_TYPE then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getAllowLoadTriggerActivation", M.getAllowLoadTriggerActivation)
    end
end

-- A loose canister has no driver. Reuse the same ownership, upright and
-- reach checks as a hand refill, only while a station detects the FC20.
function M:getAllowLoadTriggerActivation(superFunc, rootVehicle)
    if not self[MATERIAL_SPEC].isDieselCanister then return superFunc(self, rootVehicle) end
    return not ADS_Utils.isHeadlessServer() and g_localPlayer ~= nil and not g_localPlayer:getIsInVehicle()
        and self:getFillUnitAllowsFillType(ADS_Canisters.FILL_UNIT_INDEX, FillType.DIESEL)
        and canReachNeck(self, g_localPlayer)
end

function M.getName(self, superFunc)
    local spec = self[MATERIAL_SPEC]
    if spec ~= nil and spec.isRefillableCanister and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
        return g_i18n:getText(ADS_Canisters.TITLE_KEY)
    end
    return superFunc(self)
end

--- Waste goes through the dealer's waste rates, not away with its canister.
function M.getCanBeSold(self, superFunc)
    return not ADS_Canisters.isWasteCanister(self) and superFunc(self)
end

function M.getSellPrice(self, superFunc)
    if ADS_Canisters.isCanister(self) and ADS_PartsShop ~= nil then
        local info = ADS_PartsShop.getResaleInfo(self)
        return info ~= nil and info.value or 0
    end
    return superFunc(self)
end

function M:onLoad(savegame)
    if ADS_ObjectStorage ~= nil then savegame = ADS_ObjectStorage.getSavegame(self, savegame) end
    local spec = self[MATERIAL_SPEC]
    spec.remainingCost = 0
    spec.isNewMaterial = savegame == nil
    spec.legacyCanisterPrice = nil
    spec.dirtyFlag = self:getNextDirtyFlag()
    if self.typeName == CANISTER_TYPE then
        -- FillUnit loads its save and initial network state after onLoad. Keep
        -- startFillTypeIndex as the factory label while widening the fill unit.
        local unit = self:getFillUnitByIndex(ADS_Canisters.FILL_UNIT_INDEX)
        if unit ~= nil and getFactoryFluidInfo(self, unit.startFillTypeIndex) ~= nil then
            spec.isRefillableCanister = true
            spec.isDieselCanister = unit.startFillTypeIndex == FillType.DIESEL
            -- The native default can replace up to 5% of a different liquid.
            self.spec_fillUnit.fillTypeChangeThreshold = LITERS_EPSILON / unit.capacity
            for _, fluids in ipairs({ADS_Canisters.FLUIDS, ADS_Canisters.WASTE_FLUIDS}) do
                for name in pairs(fluids) do
                    local fillType = g_fillTypeManager:getFillTypeIndexByName(name)
                    if fillType ~= nil and fillType ~= FillType.UNKNOWN then
                        unit.supportedFillTypes[fillType] = true
                    end
                end
            end
        end
    end
    if savegame ~= nil then
        if spec.isRefillableCanister then
            spec.hasCanisterTape = savegame.xmlFile:getValue(
                savegame.key .. "." .. MATERIAL_SAVE_KEY .. "#hasCanisterTape", false) == true
        end
        local savedCost = savegame.xmlFile:getValue(
            savegame.key .. "." .. MATERIAL_SAVE_KEY .. "#remainingCost")
        spec.remainingCost = sanitizeCost(savedCost)
        if savedCost == nil then
            spec.legacyCanisterPrice = sanitizeCost(savegame.xmlFile:getValue(savegame.key .. "#price", 0))
        end
    end
end

local function getWorldTapeLabel(vehicle)
    local mappings = vehicle.i3dMappings
    if mappings == nil then return nil end
    if mappings.tapeLabel ~= nil then
        return I3DUtil.indexToObject(vehicle.components, "tapeLabel", mappings)
    end
    -- All tiers share the label geometry. Legacy canisters use different
    -- mapping names but still have a labels group under canisterVisual.
    if mappings.labelOriginal ~= nil then
        return I3DUtil.indexToObject(vehicle.components, "labelOriginal", mappings)
    end
    local visual = I3DUtil.indexToObject(vehicle.components, "canisterVisual", mappings)
    if visual == nil or visual == 0 then return nil end
    local labels = getChild(visual, "labels")
    if labels ~= nil and labels ~= 0 and getNumOfChildren(labels) > 0 then
        return getChildAt(labels, 0)
    end
end

local function refreshTape(vehicle, spec)
    if not spec.isRefillableCanister or not spec.canisterTapeReady
        or vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG then return end

    local fillUnitIndex = ADS_Canisters.FILL_UNIT_INDEX
    local fillType = vehicle:getFillUnitFillType(fillUnitIndex)
    local isEmpty = ADS_Canisters.isEmptyVolume(vehicle:getFillUnitFillLevel(fillUnitIndex))
    if vehicle.isServer and not spec.hasCanisterTape
        and (isEmpty or fillType ~= ADS_Canisters.getFactoryFillType(vehicle)) then
        spec.hasCanisterTape = true
        vehicle:raiseDirtyFlags(spec.dirtyFlag)
    end
    if not spec.hasCanisterTape or not vehicle.isClient or ADS_Utils.isHeadlessServer() then return end

    local displayedFillType = isEmpty and FillType.UNKNOWN or fillType
    if spec.tapeFillType == displayedFillType then return end
    spec.tapeFillType = displayedFillType
    local typeName = not isEmpty and getFillTypeName(fillType) or nil
    spec.tapeContents = typeName ~= nil and string.lower(typeName) or "empty"

    local capacity = vehicle:getFillUnitCapacity(fillUnitIndex)
    spec.tapeLabel = spec.tapeLabel or getWorldTapeLabel(vehicle)
    applyCanisterTape(spec, spec.tapeLabel, capacity, spec.tapeContents)
    local heldView = heldTapeViews[vehicle]
    if heldView ~= nil then
        applyCanisterTape(heldView, heldView.tapeLabel, capacity, spec.tapeContents)
    end
end

function M:onFillUnitFillLevelChanged(fillUnitIndex)
    if fillUnitIndex == ADS_Canisters.FILL_UNIT_INDEX then
        refreshTape(self, self[MATERIAL_SPEC])
    end
end

function M:onLoadFinished(savegame)
    local spec = self[MATERIAL_SPEC]
    spec.canisterTapeReady = spec.isRefillableCanister
    refreshTape(self, spec)
    if ADS_OilBarrels ~= nil and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG
        and not (ADS_ObjectStorage ~= nil and ADS_ObjectStorage.isDisplayCopy ~= nil
            and ADS_ObjectStorage.isDisplayCopy(self))
        and ADS_Canisters.isCanister(self) then
        ADS_OilBarrels.register(ADS_OilBarrels.pallets, self)
    end
    if not self.isServer then return end
    if spec.legacyCanisterPrice ~= nil then
        -- Older saves lack chain oil costs. Estimate only the remaining oil,
        -- using the pack size where known and retail for loose or mixed oil.
        local definition = getShopVehicleDefinition(self)
        local count = definition ~= nil and definition.bottleCount or nil
        if count ~= nil or ADS_Canisters.isLeverOilerItem(self) then
            local pricing = ADS_Config.MAINTENANCE.CONSUMABLE_PRICING
            local bottles = count or 1
            local unitPrice = pricing.CHAIN_OIL_BOTTLES[bottles] / (bottles * pricing.CHAIN_OIL_BOTTLE_ML)
            M.setCost(self, self:getFillUnitFillLevel(1) * unitPrice)
            spec.legacyCanisterPrice = nil
            return
        end
        -- Legacy canisters could not be refilled: their saved purchase price
        -- and volume identify the unspent cost. Old parts and transferred drums
        -- have no reliable provenance and keep zero rather than being rebilled.
        local _, liters, capacity = ADS_Canisters.getCanisterFluid(self)
        if capacity ~= nil and capacity > 0 then
            M.setCost(self, spec.legacyCanisterPrice * math.clamp(liters / capacity, 0, 1))
        end
        spec.legacyCanisterPrice = nil
    end
    if not spec.isNewMaterial then return end
    local loadedCost = self.vehicleLoadingData ~= nil
        and self.vehicleLoadingData:getCustomParameter(M.LOAD_PARAMETER) or nil
    if loadedCost ~= nil then
        M.setCost(self, loadedCost)
        spec.isNewMaterial = false
        return
    end
    local storeItem = g_storeManager:getItemByXMLFilename(self.configFileName)
    local price = ADS_Canisters.getShopPrice(storeItem, self.configurations or {})
    -- Hidden legacy canister XMLs retain their original shop pricing.
    if price == nil and storeItem ~= nil and ADS_Canisters.isCanister(self) then
        price = StoreItemUtil.getCosts(storeItem, self.configurations or {}, "price")
    end
    M.setCost(self, price or 0)
    spec.isNewMaterial = false
end

function M:onDelete()
    if ADS_OilBarrels ~= nil then ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, self) end
end

-- Drums of one pallet have their own purchase cost (ADS_BarrelPallet drum.cost);
-- remainingCost stays the total of the pallet.
local function getCostDrum(vehicle, drumIndex)
    local drums = drumIndex ~= nil and ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getDrums(vehicle) or nil
    return drums ~= nil and drums[drumIndex] or nil
end

function M.getCost(vehicle, drumIndex)
    local drum = getCostDrum(vehicle, drumIndex)
    if drum ~= nil then return sanitizeCost(drum.cost) end
    local spec = vehicle ~= nil and vehicle[MATERIAL_SPEC] or nil
    return spec ~= nil and sanitizeCost(spec.remainingCost) or 0
end

function M.setCost(vehicle, cost, drumIndex)
    local spec = vehicle ~= nil and vehicle[MATERIAL_SPEC] or nil
    if spec == nil or not vehicle.isServer then return end
    cost = sanitizeCost(cost)
    local drum = getCostDrum(vehicle, drumIndex)
    if drum ~= nil then
        drum.cost, cost = cost, M.getCost(vehicle) + cost - sanitizeCost(drum.cost)
    elseif ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getDrums(vehicle) ~= nil then
        ADS_BarrelPallet.distributeCost(vehicle, cost)
    end
    spec.remainingCost = sanitizeCost(cost)
    vehicle:raiseDirtyFlags(spec.dirtyFlag)
end

function M.consumeCost(vehicle, amount, totalAmount, drumIndex)
    if vehicle == nil or not vehicle.isServer or (tonumber(totalAmount) or 0) <= 0 then return 0 end
    local remainingCost = M.getCost(vehicle, drumIndex)
    local cost = remainingCost * math.clamp((tonumber(amount) or 0) / totalAmount, 0, 1)
    M.setCost(vehicle, remainingCost - cost, drumIndex)
    return cost
end

function M.transferCost(source, target, amount, totalAmount, sourceDrumIndex, targetDrumIndex)
    if target == nil or not target.isServer or target[MATERIAL_SPEC] == nil then return end
    local cost = M.consumeCost(source, amount, totalAmount, sourceDrumIndex)
    M.setCost(target, M.getCost(target, targetDrumIndex) + cost, targetDrumIndex)
end

function M:saveToXMLFile(xmlFile, key)
    xmlFile:setValue(key .. "#remainingCost", M.getCost(self))
    if self[MATERIAL_SPEC].hasCanisterTape then
        xmlFile:setValue(key .. "#hasCanisterTape", true)
    end
end

function M:onWriteStream(streamId, connection)
    streamWriteFloat32(streamId, M.getCost(self))
    if self.typeName == CANISTER_TYPE then
        streamWriteBool(streamId, self[MATERIAL_SPEC].hasCanisterTape == true)
    end
end

function M:onReadStream(streamId, connection)
    local spec = self[MATERIAL_SPEC]
    spec.remainingCost = sanitizeCost(streamReadFloat32(streamId))
    if self.typeName == CANISTER_TYPE then
        spec.hasCanisterTape = streamReadBool(streamId)
        refreshTape(self, spec)
    end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    if streamWriteBool(streamId, bit32.btest(dirtyMask, self[MATERIAL_SPEC].dirtyFlag)) then
        M.onWriteStream(self, streamId, connection)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then return end
    if streamReadBool(streamId) then M.onReadStream(self, streamId, connection) end
end
