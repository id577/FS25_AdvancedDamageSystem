ADS_PlayerWorkshop = ADS_PlayerWorkshop or {}

local M = ADS_PlayerWorkshop

-- ==========================================================
--                    PLAYER WORKSHOP
-- ==========================================================
--
-- Built on the workshop API only (ADS_Config.MAINTENANCE.PLAYER_WORKSHOP).
-- Staff holds carry the matching stock count for the next operation so
-- clients can explain a shortage without scanning the workshop themselves.
-- Chain oil is supplied from loose bottles and boxes and measured in ml.
-- Parts searches resolve the supplying farm and workshop area once per scan.
-- Issued batteries and air filters retain their condition and source farm
-- until installation or return after an unfinished order.
-- Wrench repairs use the workshop's shared component diagnosis rules.
-- Equipment uses the repair wrench pose and sounds with separate completion cues.
-- Confirmed steps and automatic mode belong to each procedure. A resumed
-- session can receive its work order after the local mini-game has opened.
-- Local predictions roll back to the worker's server count on rejection.
-- A paused session resumes with the remaining penalty in server milliseconds.
-- Wrench orders start only on successful submission. Both sides bind a
-- session and its menu pause to the same vehicle and work order ID.
-- Service partners can fit spare parts from either farm, using their own tools.
-- Zone inspections resolve the workshop equipment of the player who scans.
-- Stock belongs to the servicing farm (the provider for paid guest work).
-- Spending always checks the live server inventory and the order's farm.
-- Loose batteries and air filters leave stock as soon as deletion starts.
-- A workshop type with the "selfService" feature is the player doing the
-- work in person (type PLAYER in WORKSHOP.TYPES). Its pricing is plain type
-- data: no labor, no shop supplies, no part price (a component comes from
-- a parts box bought in the parts menu, ADS_PartsShop), materials paid. On
-- top of that this module:
--   - runs the work time in real seconds: one hour of work takes
--     SECONDS_PER_NORM_HOUR (a setting), whatever the game time scale
--     (parameter realSecondsPerWorkHour, read by the workshop window);
--   - names the field kit as the reason a work needs a workshop;
--   - checks free compatible boxes for replacements and boxed filters,
--     excluding boxes pending deletion even from cached selections;
--     within the requested tier, prefers new parts, then greater resource,
--     then lower stress (the same ranking for allocation and substitution);
--   - supplies the actual reserved box's condition at part installation,
--     including a substitute box or a box bound to a loaded older order;
--     manual installation can reclaim only its chosen box if access returns;
--   - returns removed parts at the consumed box or stock item's position,
--     preserving their original tier and condition with no new purchase cost;
--     staff catalog purchases return them beside the vehicle instead; the
--     own workshop can settle their sale before a physical item is spawned;
--   - tells the player where the work happens and who does it on the
--     workshop type plate (badges).
-- What the player services is plain type data as well: no consumables
-- (TYPES.PLAYER.consumables is empty: fluids and filters are changed by hand
-- at the vehicle's points), no service packages, and the quality
-- comes from nearby boxes; missing parts keep a chosen purchasable tier
-- in the wishlist and prefill PARTS (qualitySource = nearbyParts).
-- The player opens the window with the impact wrench in the hands at a
-- vehicle of their farm (WORK_ZONE metres from its body). The independent
-- wrench needs no nearby case. Input lives in ADS_PlayerInput.
-- A listed UEY vehicle opens the window for any farm, for
-- inspections only (ADS_UsedVehicles).
-- The type accepts work orders (submittable = true): the start reserves the
-- boxes (B4) after validation; draft progress checks never take boxes. The
-- order then waits for a work session ("playerWork" progress rule). The
-- server confirms the session; the client watches the worker, shows progress
-- and pauses when needed. The held wrench rises into a work pose and reacts
-- only to the impact wrench sound accents; its pose is transient client state.

M.SELF_SERVICE_FEATURE = "selfService"
M.PROVIDER_ID = "playerWorkshop"

-- Where the player works: in the field (field kit), inside the own
-- workshop of the farm (its equipment, stage C1) or at its own mobile
-- workshop (the van kit).
M.LOCATIONS = {
    FIELD = "field",
    OWN_WORKSHOP = "ownWorkshop",
    MOBILE_WORKSHOP = "mobileWorkshop"
}

local DEFAULT_SECONDS_PER_NORM_HOUR = 60
local DEFAULT_WORK_ZONE = 3

-- Store XML of the impact wrench and the tool box (lower case, both slash
-- styles are matched).
local WRENCH_FILE_PATTERN = "toolbox[/\\]impactwrench%.xml$"
local TOOL_BOX_FILE_PATTERN = "toolbox[/\\]toolbox%.xml$"

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getConfig()
    return ADS_Config.MAINTENANCE.PLAYER_WORKSHOP or {}
end

--- Whether a workshop context is the player working in person.
function M.isSelfService(ctx)
    return ctx ~= nil and ADS_Workshop.hasFeature(ctx, M.SELF_SERVICE_FEATURE)
end

--- Whether the work of this context takes its parts from physical boxes:
--- the player, and the own workshop staff without a storekeeper (C3); a
--- running staff order keeps the source it started with.
function M.usesPhysicalParts(ctx, vehicle)
    if M.isSelfService(ctx) then
        return true
    end
    return ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.needsPhysicalParts ~= nil
        and ADS_OwnWorkshop.needsPhysicalParts(ctx, vehicle) == true
end

function M.canBuyMissingParts(ctx, vehicle)
    if M.isSelfService(ctx) then
        return false
    end
    return ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.canBuyMissingParts ~= nil
        and ADS_OwnWorkshop.canBuyMissingParts(ctx, vehicle) == true
end

function M.getUsedPartsMode(ctx)
    if M.isSelfService(ctx) then
        return ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.USED_PARTS ~= nil
            and ADS_OwnWorkshop.USED_PARTS.ANY or "any"
    end
    if ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getContextUsedPartsMode ~= nil then
        return ADS_OwnWorkshop.getContextUsedPartsMode(ctx)
    end
    return "any"
end

--- Whether this specific procedure takes its part from a reserved physical box.
--- In STORAGE_FIRST mode, procedures whose part was bought have no partBoxId.
function M.procedureUsesPhysicalPart(ctx, vehicle, procedure)
    if not M.usesPhysicalParts(ctx, vehicle) then
        return false
    end
    if M.canBuyMissingParts(ctx, vehicle) and procedure ~= nil
        and (procedure.partBoxId == nil or procedure.partBoxId == "") then
        return false
    end
    return true
end

function M.isBoxAllowed(box, usedPartsMode)
    if box == nil or ADS_SparePartsBox == nil then
        return false
    end
    if ADS_OwnWorkshop == nil or ADS_OwnWorkshop.isUsedPartAllowed == nil then
        return true
    end
    local state = ADS_SparePartsBox.getState(box)
    if state == nil then
        return false
    end
    return ADS_OwnWorkshop.isUsedPartAllowed(
        usedPartsMode,
        ADS_SparePartsBox.isUsed(box),
        state.resource,
        state.stress,
        state.defectRevealed,
        state.breakdowns
    )
end

local function getActiveOrder(vehicle)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local order = spec ~= nil and spec.workOrder or nil
    if order ~= nil and (order.status == ADS_Maintenance.WORK_ORDER_STATUS.DRAFT
        or order.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING) then
        return order
    end
end

-- A partner brings its own equipment. After submission the
-- order carries that farm so dedicated servers and clients agree.
local function getMechanicFarmId(vehicle)
    local order = getActiveOrder(vehicle)
    if order ~= nil then
        return (order.mechanicFarmId or 0) > 0 and order.mechanicFarmId or nil
    end
    local farmId = g_localPlayer ~= nil and g_localPlayer.farmId or nil
    return ADS_Workshop.hasServicePartner ~= nil and ADS_Workshop.hasServicePartner(vehicle, farmId) and farmId or nil
end

--- Where the player works on the vehicle (M.LOCATIONS): at the mechanic's
--- stationary or mobile workshop, or in the field.
function M.getLocation(vehicle, farmId)
    if ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getSite ~= nil then
        local site, siteType = ADS_OwnWorkshop.getSite(vehicle, farmId or getMechanicFarmId(vehicle))
        if site ~= nil then
            return siteType == AdvancedDamageSystem.WORKSHOP.OWN_MOBILE
                and M.LOCATIONS.MOBILE_WORKSHOP or M.LOCATIONS.OWN_WORKSHOP, site
        end
    end
    return M.LOCATIONS.FIELD
end

--- Metres from a point to where the parts of the vehicle's work may lie: the
--- vehicle body in the field, the workshop area inside an own workshop (so
--- parts can wait anywhere in a large workshop, e.g. on a shelf).
function M.getPartsDistance(vehicle, x, y, z, site, scan)
    if site == nil and scan == nil then
        local _, currentSite = M.getLocation(vehicle)
        site = currentSite
    end
    if site ~= nil then
        local distance = ADS_OwnWorkshop.getSiteDistance(site, x, y, z, scan)
        if distance ~= nil then
            return distance
        end
    end
    return ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
end

--- Real seconds one norm hour of work takes the player.
function M.getSecondsPerNormHour()
    return math.max(tonumber(getConfig().SECONDS_PER_NORM_HOUR) or DEFAULT_SECONDS_PER_NORM_HOUR, 1)
end

--- Share of component replacement labor hours allocated to manual dismantling.
function M.getDismantleTimeShare()
    return math.clamp(tonumber(getConfig().DISMANTLE_TIME_SHARE) or 0.45, 0.05, 1.0)
end

--- Share of component replacement labor hours allocated to manual installation.
function M.getInstallTimeShare()
    return math.clamp(tonumber(getConfig().INSTALL_TIME_SHARE) or 0.55, 0.05, 1.0)
end

-- ==========================================================
--                        REAL TIME
-- ==========================================================

ADS_Workshop.registerModifierProvider(M.PROVIDER_ID, function(ctx)
    if not M.isSelfService(ctx) then
        return nil
    end
    return {
        {id = "playerRealTime", source = M.PROVIDER_ID, priority = 10, effects = {
            {param = "realSecondsPerWorkHour", op = "set", value = M.getSecondsPerNormHour()}
        }}
    }
end)

-- ==========================================================
--                          RULES
-- ==========================================================

-- Workshop definition (OWN or OWN_MOBILE) and the site the vehicle stands in.
local function getSiteDefinition(vehicle, farmId)
    if vehicle == nil or ADS_OwnWorkshop == nil or ADS_OwnWorkshop.getSite == nil then
        return nil
    end
    farmId = farmId or getMechanicFarmId(vehicle) or ADS_Workshop.getServiceFarmId(vehicle)
    local site, siteType = ADS_OwnWorkshop.getSite(vehicle, farmId)
    return siteType ~= nil and ADS_Workshop.getType(siteType) or nil, site, farmId
end

-- The zone scan's actor supplies the site and equipment independently of
-- any workshop order on the vehicle.
local function getSiteEquipmentLevel(vehicle, options)
    local definition, site, farmId = getSiteDefinition(vehicle, options ~= nil and options.inspectionFarmId or nil)
    if definition ~= nil then
        local isWorkshopBuilding = site ~= nil and definition.id ~= AdvancedDamageSystem.WORKSHOP.OWN_MOBILE
        return tonumber(definition.equipmentLevel), isWorkshopBuilding, farmId
    end
end

-- At an own site the player works with its tools (C2): the context's field
-- level rises to the level of the site for that vehicle.
ADS_Workshop.registerEquipmentLevelResolver(M.PROVIDER_ID, function(ctx, vehicle, options)
    if M.isSelfService(ctx) then
        local level = getSiteEquipmentLevel(vehicle, options)
        return level
    end
    return nil
end)

-- Inside the own workshop the player also has the tools of its bought
-- equipment (F1), at an own mobile workshop the station's kit and ready
-- cranes; in the field only the PLAYER kit.
ADS_Workshop.registerKitResolver(M.PROVIDER_ID, function(ctx, vehicle, requestedTool)
    if not M.isSelfService(ctx) then
        return nil
    end
    local definition, site, farmId = getSiteDefinition(vehicle)
    if definition == nil then
        return nil
    end
    if definition.features[ADS_OwnWorkshop.BUILDING_FEATURE] ~= true then
        local tools = {}
        for _, tool in ipairs(ADS_Workshop.getKitTools(definition.kit)) do
            tools[tool] = true
        end
        if requestedTool == ADS_Workshop.TOOLS.LIGHT_CRANE and tools[requestedTool] then
            tools[requestedTool] = ADS_Workshop.hasMobileCraneAt(vehicle, site, requestedTool, farmId)
        elseif requestedTool == ADS_Workshop.TOOLS.HEAVY_CRANE and not tools[requestedTool] then
            tools[requestedTool] = ADS_Workshop.hasMobileCraneAt(vehicle, site, requestedTool, farmId)
        end
        return tools
    end
    return ADS_OwnWorkshop.getEquipmentTools(ADS_OwnWorkshop.getRecord(farmId))
end)

-- Before the generic equipment rule. In the field the kit is not enough for
-- workshop work; an own site lifts the level to its own (the own mobile
-- workshop stays below the complete inspection); inside the own workshop
-- that work also needs the bought equipment the staff would need (crane,
-- diagnostic bench, paint booth), but no staff. Field work stays possible
-- anywhere.
ADS_Workshop.registerRule("playerEquipment", {priority = 9, check = function(ctx, vehicle, procedure, requirements, options)
    if not M.isSelfService(ctx) then
        return true
    end
    -- Component work: the generic tools rule names the missing tool (F1).
    if requirements ~= nil and requirements.tools ~= nil then
        return true
    end
    local required = requirements ~= nil and tonumber(requirements.equipmentLevel) or nil
    if required == nil or required <= ADS_Workshop.getEquipmentLevel(ctx) then
        return true
    end
    local siteLevel, isWorkshopBuilding, farmId = getSiteEquipmentLevel(vehicle, options)
    if siteLevel == nil or required > siteLevel then
        return false, "playerWorkshopRequired"
    end
    -- The bought equipment counts in the own workshop building only.
    if not isWorkshopBuilding then
        return true
    end
    if ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getWorkNeed ~= nil then
        local need = ADS_OwnWorkshop.getWorkNeed(vehicle, procedure, requirements)
        if need ~= nil and need.equipment ~= nil
            and not ADS_OwnWorkshop.hasEquipment(ADS_OwnWorkshop.getRecord(farmId), need.equipment) then
            return false, "playerNeedsEquipment", {"$l10n_ads_own_equipment_" .. need.equipment}
        end
    end
    return true
end})

ADS_Workshop.registerRule("playerSparePart", {priority = 30, check = function(ctx, vehicle, procedure, requirements, options)
    if requirements == nil or requirements.parts == nil or not M.usesPhysicalParts(ctx, vehicle) then
        return true
    end
    if M.canBuyMissingParts(ctx, vehicle) and requirements.parts.tier ~= "USED" then
        return true
    end
    local allowed, reason = M.checkOrderParts(vehicle, {procedure},
        options ~= nil and options.partsInventory or nil,
        {ctx = ctx, allowMissing = M.canBuyMissingParts(ctx, vehicle)})
    return allowed, reason
end})

-- ==========================================================
--                       PHYSICAL PARTS
-- ==========================================================

function M.getPartsScanInterval()
    return math.max(tonumber(getConfig().PARTS_SCAN_INTERVAL) or 1000, 1)
end

--- The tri-wall pallet that supplies a stored item to work on the vehicle, or nil.
local function getSupplyPallet(item, vehicle)
    return ADS_TriWallPallet ~= nil and ADS_TriWallPallet.getSupplyPallet ~= nil
        and ADS_TriWallPallet.getSupplyPallet(item, vehicle) or nil
end

-- Server: an item about to be used comes out of its supplying pallet.
local function pullFromSupply(item, vehicle)
    if ADS_TriWallPallet ~= nil and ADS_TriWallPallet.pullToVehicleServer ~= nil then
        ADS_TriWallPallet.pullToVehicleServer(item, vehicle)
    end
end

local function partsRadius(location)
    if location ~= M.LOCATIONS.FIELD then
        return math.max(tonumber(getConfig().PARTS_RADIUS_WORKSHOP) or 30, 0)
    end
    return math.max(tonumber(getConfig().PARTS_RADIUS_FIELD) or 10, 0)
end

function M.getPartsRadius(vehicle)
    return partsRadius(M.getLocation(vehicle))
end

-- A submitted order never borrows the listen host's identity. The local
-- mechanic matters only while previewing work with the impact wrench.
local function getSupplyFarms(vehicle, order, ctx)
    if order ~= nil and (order.guestProviderFarmId or 0) > 0 then
        return order.guestProviderFarmId, nil, true
    elseif order == nil and ctx ~= nil and ctx.guestService then
        return ctx.farmId, nil, true
    end
    local mechanic = order ~= nil and order.mechanicFarmId or nil
    if order == nil and (ctx == nil or M.isSelfService(ctx)) then
        mechanic = getMechanicFarmId(vehicle)
    end
    if (mechanic or 0) > 0 then
        return mechanic, ADS_Workshop.hasServicePartner(vehicle, mechanic) and vehicle:getOwnerFarmId() or nil
    end
    return ADS_Workshop.getServiceFarmId(vehicle, order)
end

-- A sold box can still be in the vehicle list or in a dialog snapshot.
local function isDepartingPartsBox(object)
    return (object.markedForDeletion or object.isDeleting)
        and ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(object)
end

-- Only spare parts boxes are shared under an ADS partner grant.
function M.canUseSupply(object, farmId, sharedOwnerId)
    if farmId == nil or farmId <= 0 or object.isDeleted or isDepartingPartsBox(object) then return false end
    local owner = object.getOwnerFarmId ~= nil and object:getOwnerFarmId() or nil
    if owner ~= farmId then
        return sharedOwnerId ~= nil and owner == sharedOwnerId
            and ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(object)
    end
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    return access == nil or access.canFarmAccess == nil or access:canFarmAccess(farmId, object, true)
end

local function getSupplyArea(vehicle, order, ctx)
    local farmId, sharedOwnerId, guestService = getSupplyFarms(vehicle, order, ctx)
    if farmId == nil or farmId <= 0 then return nil end
    local location, site
    if guestService then
        site = ADS_OwnWorkshop.getGuestSite(vehicle, order)
        if site == nil then return nil end
        location = M.LOCATIONS.OWN_WORKSHOP
    else
        location, site = M.getLocation(vehicle, farmId)
    end
    return {site = site, partsRadius = partsRadius(location), farmId = farmId, sharedOwnerId = sharedOwnerId}
end

--- A local, transient snapshot. The dialog refreshes it once per second;
--- server callers omit it to scan the authoritative world afresh.
function M.scanParts(vehicle, ctx)
    local inventory = {boxes = {}, stock = {}}
    local area = getSupplyArea(vehicle, getActiveOrder(vehicle), ctx)
    if area == nil then return inventory end
    local radius = area.partsRadius
    local mission = g_currentMission
    local vehicles = mission ~= nil and mission.vehicleSystem ~= nil
        and mission.vehicleSystem.vehicles or {}
    local seen = {}
    for _, box in pairs(vehicles) do
        if not seen[box] and type(box) == "table" and not box.isDeleted and box ~= vehicle
            and box.rootNode ~= nil and box.rootNode ~= 0
            and M.canUseSupply(box, area.farmId, area.sharedOwnerId) then
            seen[box] = true
            local isBox = ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(box)
            -- A box kept in a vehicle tool box (parked) must be taken out first,
            -- unless a tri-wall pallet near the vehicle supplies it.
            local isParked = ADS_Canisters ~= nil and ADS_Canisters.isParked ~= nil and ADS_Canisters.isParked(box)
            if isParked and getSupplyPallet(box, vehicle) ~= nil then
                if not isBox then
                    M.collectStockSources(box, inventory.stock, true)
                elseif not ADS_SparePartsBox.isReserved(box) then
                    inventory.boxes[#inventory.boxes + 1] = box
                end
            elseif not isBox or (not ADS_SparePartsBox.isReserved(box) and not isParked) then
                local x, y, z = getWorldTranslation(box.rootNode)
                local distance = M.getPartsDistance(vehicle, x, y, z, area.site, area)
                if distance ~= nil and distance <= radius then
                    if isBox then
                        inventory.boxes[#inventory.boxes + 1] = box
                    else
                        M.collectStockSources(box, inventory.stock)
                    end
                end
            end
        end
    end
    local signature = {tostring(radius)}
    for _, box in ipairs(inventory.boxes) do
        local state = ADS_SparePartsBox.getState(box)
        signature[#signature + 1] = table.concat({tostring(box), state.componentId, state.tier, state.vehicleModel,
            tostring(state.resource), tostring(state.stress), tostring(ADS_SparePartsBox.isUsed(box))}, ":")
    end
    for _, source in ipairs(inventory.stock) do
        signature[#signature + 1] = table.concat({tostring(source.object), source.kind, source.key,
            tostring(source.tier), string.format("%.1f", source.amount),
            tostring(source.isUsed == true), string.format("%.3f", tonumber(source.condition) or 1)}, ":")
    end
    table.sort(signature)
    inventory.signature = table.concat(signature, "|")
    return inventory
end

local TIER_RANK = {
    PREMIUM = 4,
    OEM = 3,
    AFTERMARKET = 2,
    USED = 1
}

local function matchesPart(box, vehicle, componentId, tier, usedPartsMode)
    return not box.isDeleted and not isDepartingPartsBox(box) and not ADS_SparePartsBox.isReserved(box)
        and ADS_SparePartsBox.isCompatible(box, vehicle, componentId, tier)
        and M.isBoxAllowed(box, usedPartsMode)
end

-- Quality is chosen by the order. Rank the actual boxes within that quality
-- consistently for the dialog, reservation and replacement of a lost box.
local function isBetterPartsBox(a, b)
    local aUsed, bUsed = ADS_SparePartsBox.isUsed(a), ADS_SparePartsBox.isUsed(b)
    if aUsed ~= bUsed then return not aUsed end
    local aState, bState = ADS_SparePartsBox.getState(a), ADS_SparePartsBox.getState(b)
    local aResource, bResource = tonumber(aState.resource) or -1, tonumber(bState.resource) or -1
    if aResource ~= bResource then return aResource > bResource end
    local aStress, bStress = tonumber(aState.stress) or math.huge, tonumber(bState.stress) or math.huge
    if aStress ~= bStress then return aStress < bStress end
    if (aState.defectRevealed == true) ~= (bState.defectRevealed == true) then
        return aState.defectRevealed ~= true
    end
    return tostring(a.uniqueId or a) < tostring(b.uniqueId or b)
end

local function getPartVehicle(vehicle, procedure)
    if procedure.attachmentId == nil then return vehicle end
    return ADS_Maintenance.getComponentProcedureTarget(vehicle, procedure)
end

--- Quality values in the procedure's own domain (part types or filter
--- qualities), with counts of free compatible boxes. GUI only formats them.
function M.getAvailableQualities(vehicle, procedure, inventory, ctx)
    local requirement = ADS_Maintenance.getProcedurePartRequirement(procedure)
    if requirement == nil then
        return M.getStockQualities(vehicle, procedure, inventory, ctx)
    end
    local partVehicle = getPartVehicle(vehicle, procedure)
    if partVehicle == nil then return {} end
    inventory = inventory or M.scanParts(vehicle, ctx)
    local usedPartsMode = M.getUsedPartsMode(ctx)
    local counts = {}
    for _, box in ipairs(inventory.boxes) do
        if matchesPart(box, partVehicle, requirement.componentId, nil, usedPartsMode) then
            local tier = ADS_SparePartsBox.getState(box).tier
            counts[tier] = (counts[tier] or 0) + 1
        end
    end
    local types = ADS_Maintenance.PROCEDURE_TYPES
    local values = (procedure.type == types.REPLACE_COMPONENT or procedure.type == types.INSTALL_COMPONENT)
        and AdvancedDamageSystem.PART_TYPES or ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PART_QUALITIES
    local options = {}
    for _, tier in ipairs({"USED", "AFTERMARKET", "OEM", "PREMIUM"}) do
        if counts[tier] ~= nil and values[tier] ~= nil then
            options[#options + 1] = {value = values[tier], tier = tier, count = counts[tier]}
        end
    end
    return options
end

-- ==========================================================
--              STOCK MATERIALS OF THE STAFF (D1)
-- ==========================================================
-- The own workshop staff without a storekeeper takes fluids, grease, chain oil and the
-- fixed-size parts (battery, air filter) from the workshop storage instead
-- of buying them: the material of a procedure is taken when the procedure
-- begins (litres from barrels, the trolley and canisters, grams from grease
-- boxes, millilitres from chain oil bottles and boxes, one part from a pallet
-- or a loose part). Its purchase cost moves
-- with it into the maintenance log; the quote bills no material. Empty
-- canisters remain for refilling, empty grease and oil boxes are removed, and drum
-- pallets keep their empty bases. The player serves these by hand.
-- Detachable loader grease is taken only after the lubrication succeeds.

M.STOCK_KINDS = {FLUID = "fluid", GREASE = "grease", CHAIN_OIL = "chainOil", PACK = "pack"}
M.STOCK_NAME_KEYS = {
    motorOil = "ads_ws_consumable_motor_oil",
    transmissionHydraulicOil = "ads_ws_consumable_transmission_hydraulic_oil",
    hydraulicOil = "ads_ws_consumable_hydraulic_oil",
    gearOil = "ads_ws_consumable_gear_oil",
    coolant = "ads_ws_consumable_coolant",
    grease = "ads_own_storage_grease",
    chainOil = "ads_filltype_chain_oil"
}
local STOCK_EPSILON = 0.01
local DRUM_LITERS = 200
local GREASE_KEY = "grease"

--- Whether the staff of this context takes its materials from the storage.
function M.usesStockMaterials(ctx, vehicle)
    return not M.isSelfService(ctx) and M.usesPhysicalParts(ctx, vehicle)
end

--- Whether a procedure takes its material from the storage (fluids,
--- lubrication, battery and air filter; boxed filters are parts boxes).
function M.isStockProcedure(procedure)
    if procedure == nil or ADS_Maintenance == nil then
        return false
    end
    local types = ADS_Maintenance.PROCEDURE_TYPES
    local procedureType = procedure.type
    if procedureType == types.TOP_UP_FLUID or procedureType == types.REPLACE_FLUID
        or procedureType == types.LUBRICATE then
        return true
    end
    return procedureType == types.REPLACE_CONSUMABLE
        and ADS_Maintenance.getProcedurePartRequirement(procedure) == nil
end

--- What a procedure takes from the storage: {kind, key, tier, amount
--- [, grade]} or nil (nothing, or not a stock procedure).
function M.getStockNeed(vehicle, procedure, ctx)
    if not M.isStockProcedure(procedure) then
        return nil
    end
    local types = ADS_Maintenance.PROCEDURE_TYPES
    if procedure.type == types.LUBRICATE and procedure.targetId == "implementChainLubrication" then
        local target = ADS_Maintenance.getLubricationTarget(vehicle, procedure.targetId, procedure.attachmentId)
        local volume = ADS_Maintenance.getChainOilTopUpMl(target)
        return volume > STOCK_EPSILON
            and {kind = M.STOCK_KINDS.CHAIN_OIL, key = "chainOil", tier = "PREMIUM", amount = volume} or nil
    end
    local quality = ADS_Maintenance.normalizeConsumableQuality(procedure.consumableQuality)
    if quality == nil then
        return nil
    end
    if procedure.type == types.LUBRICATE then
        local target = ADS_Maintenance.getLubricationTarget(vehicle, procedure.targetId, procedure.attachmentId)
        local grams = target ~= nil and ADS_Consumables ~= nil and ADS_Consumables.getLubricationPointGrams ~= nil
            and tonumber(ADS_Consumables.getLubricationPointGrams(target, procedure.targetId)) or 0
        return grams > STOCK_EPSILON
            and {kind = M.STOCK_KINDS.GREASE, key = GREASE_KEY, tier = quality, amount = grams} or nil
    end
    local target = ADS_Maintenance.getComponentProcedureTarget(vehicle, procedure)
    if target == nil then return nil end
    local quote = ADS_Maintenance.calculateConsumableProcedure(target, procedure.type,
        procedure.targetId, quality, ctx)
    if quote == nil then
        return nil
    end
    if procedure.type == types.REPLACE_CONSUMABLE then
        if quote.grade == nil then
            return nil
        end
        return {kind = M.STOCK_KINDS.PACK, key = procedure.targetId, tier = quality,
            grade = string.upper(tostring(quote.grade)), amount = 1}
    end
    local liters = tonumber(quote.quantity) or 0
    local materialKey = ADS_Consumables.getFluidMaterialKey ~= nil
        and ADS_Consumables.getFluidMaterialKey(target, procedure.targetId) or procedure.targetId
    return liters > STOCK_EPSILON
        and {kind = M.STOCK_KINDS.FLUID, key = materialKey, tier = quality, amount = liters} or nil
end

local STOCK_TIERS = {"LIZARD", "ORIGINAL", "PREMIUM"}
local CHAIN_OIL_STOCK_TIERS = {"PREMIUM"}

local function getStockTiers(procedure)
    return procedure.targetId == "implementChainLubrication" and CHAIN_OIL_STOCK_TIERS or STOCK_TIERS
end

--- Qualities of a stock procedure the storage holds enough of, with the
--- amount on the shelves.
function M.getStockQualities(vehicle, procedure, inventory, ctx)
    if not M.isStockProcedure(procedure) then
        return {}
    end
    inventory = inventory or M.scanParts(vehicle, ctx)
    local usedPartsMode = M.getUsedPartsMode(ctx)
    local options = {}
    for _, tier in ipairs(getStockTiers(procedure)) do
        local need = M.getStockNeed(vehicle, {type = procedure.type, targetId = procedure.targetId,
            attachmentId = procedure.attachmentId, consumableQuality = tier}, ctx)
        if need ~= nil then
            local amount = M.getStockAmount(need, inventory, usedPartsMode)
            if amount >= need.amount - STOCK_EPSILON then
                options[#options + 1] = {value = tier, tier = tier, count = amount}
            end
        end
    end
    return options
end

--- Chain oil stock excludes the oil already loaded in a hand oiler.
function M.isChainOilStock(object, fillTypeIndex)
    if g_fillTypeManager == nil or FillType == nil then return false end
    local index = g_fillTypeManager:getFillTypeIndexByName("ADS_CHAIN_OIL")
    if index == nil or index == FillType.UNKNOWN or index ~= fillTypeIndex then return false end
    local isBox = ADS_GreaseBox ~= nil and ADS_GreaseBox.isBottleBox ~= nil
        and ADS_GreaseBox.isBottleBox(object) or false
    local isBottle = ADS_Canisters ~= nil and ADS_Canisters.isChainOilBottle ~= nil
        and ADS_Canisters.isChainOilBottle(object)
    return isBox or isBottle == true
end

-- Multiple bays can request the same loose part before FS removes it.
local function isDepartingLoosePart(object, isPallet)
    return not isPallet and (object.markedForDeletion or object.isDeleting)
end

--- Adds the material sources of one storage object to the list. allowStored:
--- also an item kept in a supplying tri-wall pallet (scanParts checks that).
function M.collectStockSources(object, list, allowStored)
    if not allowStored and ADS_Canisters ~= nil and ADS_Canisters.isParked ~= nil and ADS_Canisters.isParked(object) then
        return
    end
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(object) then
        local pallet = ADS_ConsumablePack.isExtractablePallet(object)
        if isDepartingLoosePart(object, pallet) then return end
        local state = ADS_ConsumablePack.getPartState(object)
        local _, _, count = ADS_ConsumablePack.getSelection(object)
        count = math.floor(tonumber(count) or 0)
        if state ~= nil and state.targetId ~= nil and count > 0
            and (pallet or ADS_ConsumablePack.isGrippable(object)) then
            local condition = tonumber(state.condition)
            if condition == nil and ADS_ConsumablePack.getPartCondition ~= nil then
                condition = tonumber(ADS_ConsumablePack.getPartCondition(object))
            end
            if condition == nil then
                if state.targetId == "battery" and state.health ~= nil then
                    condition = tonumber(state.health)
                elseif state.targetId == "airFilter" and (state.clogging ~= nil or state.permanentClogging ~= nil) then
                    local clogging = tonumber(state.clogging) or 0
                    local permanent = tonumber(state.permanentClogging) or clogging
                    condition = 1 - math.max(clogging, permanent)
                end
            end
            if condition == nil or condition < 0 then condition = 1.0 end
            local isUsed = not pallet and (state.isUsed == true
                or (ADS_ConsumablePack.isUsed ~= nil and ADS_ConsumablePack.isUsed(object) == true)
                or condition < 0.9999)
            list[#list + 1] = {object = object, kind = M.STOCK_KINDS.PACK, key = state.targetId,
                tier = state.quality, grade = string.upper(tostring(state.grade)), amount = count,
                isPallet = pallet, condition = condition, isUsed = isUsed}
        end
        return
    end
    if ADS_Canisters ~= nil and ADS_Canisters.isToolItem ~= nil and ADS_Canisters.isToolItem(object) then
        return
    end
    local fillUnits = object.spec_fillUnit ~= nil and object.spec_fillUnit.fillUnits or nil
    if fillUnits == nil or object.getFillUnitFillLevel == nil or object.getFillUnitFillType == nil
        or ADS_Canisters == nil then
        return
    end
    local isCanister = ADS_Canisters.getCanisterFluid(object) ~= nil
    for index = 1, #fillUnits do
        local level = tonumber(object:getFillUnitFillLevel(index)) or 0
        if level > STOCK_EPSILON or (isCanister and not ADS_Canisters.isEmptyVolume(level)) then
            local fillTypeIndex = object:getFillUnitFillType(index)
            local fluid = ADS_Canisters.getFluidInfo(fillTypeIndex)
            local greaseTier = fluid == nil and ADS_Consumables ~= nil
                and ADS_Consumables.getGreaseTierByFillType ~= nil
                and ADS_Consumables.getGreaseTierByFillType(fillTypeIndex) or nil
            local capacity = object.getFillUnitCapacity ~= nil
                and tonumber(object:getFillUnitCapacity(index)) or level
            if fluid ~= nil then
                local function add(amount, opened, drumIndex)
                    if isCanister or amount > STOCK_EPSILON then
                        list[#list + 1] = {object = object, kind = M.STOCK_KINDS.FLUID, key = fluid.consumableKey,
                            tier = fluid.tier, amount = amount, fillUnitIndex = index,
                            fillTypeIndex = fillTypeIndex, isCanister = isCanister, opened = opened,
                            drumIndex = drumIndex}
                    end
                end
                local isDrum = ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getDrums(object) ~= nil
                if isCanister or isDrum then
                    -- Each drum of a pallet has its own fill unit.
                    add(level, level < capacity - STOCK_EPSILON, isDrum and index or nil)
                else
                    -- Bulk tanks only expose aggregate litres.
                    local rest = level % DRUM_LITERS
                    if rest < STOCK_EPSILON or rest > DRUM_LITERS - STOCK_EPSILON then
                        rest = 0
                    end
                    add(rest, true)
                    add(level - rest, false)
                end
            elseif greaseTier ~= nil then
                list[#list + 1] = {object = object, kind = M.STOCK_KINDS.GREASE, key = GREASE_KEY,
                    tier = greaseTier, amount = level, fillUnitIndex = index, fillTypeIndex = fillTypeIndex,
                    isGreaseBox = string.find(string.lower(tostring(object.configFileName)),
                        "greasecartridgebox", 1, true) ~= nil}
            else
                if M.isChainOilStock(object, fillTypeIndex) then
                    list[#list + 1] = {object = object, kind = M.STOCK_KINDS.CHAIN_OIL, key = "chainOil",
                        tier = "PREMIUM", amount = level, fillUnitIndex = index, fillTypeIndex = fillTypeIndex}
                end
            end
        end
    end
end

local function matchesStock(source, need, usedPartsMode)
    if source.object.isDeleted or source.kind ~= need.kind or source.key ~= need.key
        or (source.kind == M.STOCK_KINDS.PACK and isDepartingLoosePart(source.object, source.isPallet))
        or string.upper(tostring(source.tier)) ~= string.upper(tostring(need.tier))
        or (need.grade ~= nil and source.grade ~= need.grade) then
        return false
    end
    if source.kind == M.STOCK_KINDS.PACK and ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.isUsedPartAllowed ~= nil then
        return ADS_OwnWorkshop.isUsedPartAllowed(usedPartsMode, source.isUsed == true, source.condition, 0, false, "")
    end
    return true
end

-- Order of use: opened drums, opened canisters, full drums, full canisters
-- (user decision); fixed-size parts from pallets before loose ones; grease
-- from the emptiest box. The emptiest source of a rank goes first.
local function getStockRank(source)
    if source.kind == M.STOCK_KINDS.FLUID then
        if source.isCanister then
            return source.opened and 2 or 4
        end
        return source.opened and 1 or 3
    elseif source.kind == M.STOCK_KINDS.PACK then
        if source.isPallet then
            return 1
        end
        return source.isUsed == true and 3 or 2
    end
    return 1
end

--- The matching sources of a need in the order of use.
function M.getStockSources(need, inventory, usedPartsMode)
    local sources = {}
    for _, source in ipairs(inventory ~= nil and inventory.stock or {}) do
        if matchesStock(source, need, usedPartsMode) then
            sources[#sources + 1] = source
        end
    end
    table.sort(sources, function(a, b)
        local rankA, rankB = getStockRank(a), getStockRank(b)
        if rankA ~= rankB then
            return rankA < rankB
        end
        if a.kind == M.STOCK_KINDS.PACK and b.kind == M.STOCK_KINDS.PACK then
            local condA = tonumber(a.condition) or 1
            local condB = tonumber(b.condition) or 1
            if math.abs(condA - condB) > 0.0001 then
                return condA > condB
            end
        end
        return a.amount < b.amount
    end)
    return sources
end

-- A compact, language-independent snapshot doubles as the change key for
-- partially replenished orders. Only compatible, usable stock counts.
local function stockShortage(need, available)
    return string.format("%s:%s:%s:%s:%.2f:%.2f", need.kind, need.key, need.tier,
        need.grade or "", need.amount, available)
end

local function formatStockQuantity(kind, amount)
    if kind == M.STOCK_KINDS.PACK then
        return string.format(g_i18n:getText("ads_own_storage_pieces"), amount)
    end
    if kind == M.STOCK_KINDS.GREASE then
        return ADS_Units.format(amount, "g", g_i18n:getText("ads_unit_gram_short"), 2, true)
    elseif kind == M.STOCK_KINDS.CHAIN_OIL then
        return ADS_Units.format(amount, "ml", g_i18n:getText("ads_unit_ml_short"), 2, true)
    end
    return ADS_Units.format(amount, "l", g_i18n:getText("ads_ws_liters_unit"), 2, true)
end

function M.formatStockShortage(snapshot)
    local kind, key, tier, grade, required, available = snapshot:match(
        "^([^:]+):([^:]+):([^:]+):([^:]*):([%d.]+):([%d.]+)$")
    required, available = tonumber(required), tonumber(available)
    if required == nil or available == nil or required <= available then return nil end
    local nameKey = M.STOCK_NAME_KEYS[key]
    if kind == M.STOCK_KINDS.PACK then
        local part = ADS_PartsShop.getGradedPart(key) or ADS_PartsShop.getConsumablePart(key)
        nameKey = part ~= nil and part.nameKey or nil
    end
    if nameKey == nil then return nil end
    local name = g_i18n:getText(nameKey)
    if kind == M.STOCK_KINDS.CHAIN_OIL then
        return string.format(g_i18n:getText("ads_ws_stock_waiting"), name),
            string.format(g_i18n:getText("ads_ws_stock_shortage_ungraded"), name,
                formatStockQuantity(kind, required), formatStockQuantity(kind, available),
                formatStockQuantity(kind, required - available))
    end
    local quality = g_i18n:getText("ads_ws_quality_" .. string.lower(tier))
    if kind == M.STOCK_KINDS.GREASE then
        name = g_i18n:getText("ads_grease_type_" .. string.lower(tier))
    end
    if grade ~= "" then name = name .. " " .. grade end
    local short = string.format(g_i18n:getText("ads_ws_stock_waiting"), name)
    local detail = string.format(g_i18n:getText("ads_ws_stock_shortage"), name, quality,
        formatStockQuantity(kind, required), formatStockQuantity(kind, available),
        formatStockQuantity(kind, required - available))
    return short, detail
end

--- How much of a need the storage holds.
function M.getStockAmount(need, inventory, usedPartsMode)
    local total = 0
    for _, source in ipairs(M.getStockSources(need, inventory, usedPartsMode)) do
        total = total + source.amount
    end
    return total
end

--- Whether the storage holds the material of every stock procedure of an
--- order at once (the procedures share the sources). With options.allowMissing
--- (STORAGE_FIRST), returns true, nil, plan where plan[i] is true when
--- procedure i is covered by storage and false when the storekeeper must buy.
function M.checkOrderStock(vehicle, procedures, inventory, ctx, options)
    inventory = inventory or M.scanParts(vehicle, ctx)
    local usedPartsMode = M.getUsedPartsMode(ctx)
    local allowMissing = options ~= nil and options.allowMissing == true
    if allowMissing then
        local remaining, plan = {}, {}
        for index, procedure in ipairs(procedures or {}) do
            if procedure.stockCost == nil then
                local need = M.getStockNeed(vehicle, procedure, ctx)
                if need ~= nil then
                    local key = table.concat({need.kind, need.key, tostring(need.tier), tostring(need.grade)}, "|")
                    if remaining[key] == nil then
                        remaining[key] = M.getStockAmount(need, inventory, usedPartsMode)
                    end
                    if remaining[key] >= need.amount - STOCK_EPSILON then
                        remaining[key] = remaining[key] - need.amount
                        plan[index] = true
                    else
                        plan[index] = false
                    end
                end
            end
        end
        return true, nil, plan
    end
    local demand, needs = {}, {}
    for _, procedure in ipairs(procedures or {}) do
        if procedure.stockCost == nil then
            local need = M.getStockNeed(vehicle, procedure, ctx)
            if need ~= nil then
                local key = table.concat({need.kind, need.key, tostring(need.tier), tostring(need.grade)}, "|")
                if demand[key] == nil then
                    demand[key] = 0
                    needs[key] = need
                end
                demand[key] = demand[key] + need.amount
            end
        end
    end
    for key, amount in pairs(demand) do
        if M.getStockAmount(needs[key], inventory, usedPartsMode) < amount - STOCK_EPSILON then
            return false, "stockMaterialMissing"
        end
    end
    return true
end

--- Whether a procedure takes its part from nearby storage (new vs used),
--- buys new, or is missing a part. Covers both boxed parts and loose packs.
function M.getProcedureStoragePartStatus(vehicle, procedure, inventory, ctx, options)
    if vehicle == nil or procedure == nil then
        return nil
    end
    local canBuyMissing
    if options ~= nil and options.allowMissing ~= nil then
        canBuyMissing = options.allowMissing == true
    else
        canBuyMissing = M.canBuyMissingParts(ctx, vehicle)
    end
    local requirement = ADS_Maintenance.getProcedurePartRequirement(procedure)
    if requirement ~= nil then
        local allocation = options ~= nil and options.allocation or nil
        if allocation == nil then
            local _, _, results = M.checkOrderParts(vehicle, {procedure}, inventory,
                {ctx = ctx, allowMissing = canBuyMissing})
            allocation = results ~= nil and results[1] or nil
        end
        if allocation == nil then
            return nil
        end
        return {
            fromStorage = allocation.fromStorage == true,
            isUsed = allocation.fromStorage == true and allocation.isUsed == true,
            allowed = allocation.allowed == true,
            canBuyMissing = canBuyMissing
        }
    end
    if M.usesStockMaterials(ctx, vehicle) and M.isStockProcedure(procedure) then
        local need = M.getStockNeed(vehicle, procedure, ctx)
        if need == nil or need.kind ~= M.STOCK_KINDS.PACK then
            return nil
        end
        if options ~= nil and options.stockFromStorage == false then
            return {
                fromStorage = false,
                isUsed = false,
                allowed = canBuyMissing,
                canBuyMissing = canBuyMissing
            }
        end
        local stockInventory = inventory or M.scanParts(vehicle, ctx)
        local sources = M.getStockSources(need, stockInventory, M.getUsedPartsMode(ctx))
        if sources[1] ~= nil then
            return {
                fromStorage = true,
                isUsed = sources[1].isUsed == true,
                allowed = true,
                canBuyMissing = canBuyMissing
            }
        end
        return {
            fromStorage = false,
            isUsed = false,
            allowed = canBuyMissing,
            canBuyMissing = canBuyMissing
        }
    end
    return nil
end

--- Server: takes the material of a need out of the storage. Returns true,
--- the purchase cost and, for a fixed-size part, its state; false when the
--- storage holds too little (nothing is taken then). A fixed-size part also
--- returns its source position for the removed item at completion.
--- For bulk material, apply runs once after checking stock and before deducting it.
function M.takeStock(vehicle, need, _, usedPartsMode, apply, ctx)
    if vehicle == nil or not vehicle.isServer or need == nil then
        return false
    end
    -- Keep the old snapshot argument for callers, but never spend against
    -- a quote. Items may have moved, changed owner or been emptied since.
    ctx = ctx or {}
    local farmId = getSupplyFarms(vehicle, getActiveOrder(vehicle), ctx)
    local inventory = M.scanParts(vehicle, ctx)
    local sources = M.getStockSources(need, inventory, usedPartsMode)
    local available = 0
    for _, source in ipairs(sources) do
        if not M.canUseSupply(source.object, farmId) then return false end
        available = available + source.amount
    end
    if available < need.amount - STOCK_EPSILON then
        return false
    end
    if need.kind == M.STOCK_KINDS.PACK then
        for _, source in ipairs(sources) do
            pullFromSupply(source.object, vehicle)
            local position
            if source.object.rootNode ~= nil and source.object.rootNode ~= 0 then
                -- A pallet remains in place: leave the removed part beside
                -- it, clear of the parts still standing on the pallet.
                if source.isPallet then
                    position = {ADS_Utils.getDropPositionBesideVehicle(source.object)}
                else
                    position = {getWorldTranslation(source.object.rootNode)}
                end
            end
            local state, cost = ADS_ConsumablePack.takePartServer(source.object)
            if state ~= nil then
                return true, tonumber(cost) or 0, state, position
            end
        end
        return false
    end
    if apply ~= nil and not apply() then return false end
    local remaining, cost = need.amount, 0
    for _, source in ipairs(sources) do
        local object = source.object
        local level = tonumber(object:getFillUnitFillLevel(source.fillUnitIndex)) or 0
        local taken = math.min(remaining, source.amount, level)
        if taken > 0 then
            pullFromSupply(object, vehicle)
            -- Empty the canister when the remainder falls below its refill threshold.
            local withdrawal = source.isCanister and ADS_Canisters.isEmptyVolume(level - taken) and level or taken
            if ADS_ServiceMaterial ~= nil then
                cost = cost + (tonumber(ADS_ServiceMaterial.consumeCost(object, withdrawal, level, source.drumIndex)) or 0)
            end
            object:addFillUnitFillLevel(farmId, source.fillUnitIndex, -withdrawal,
                source.fillTypeIndex, ToolType.UNDEFINED, nil)
            remaining = remaining - taken
            if (source.isGreaseBox or source.kind == M.STOCK_KINDS.CHAIN_OIL)
                and (tonumber(object:getFillUnitFillLevel(source.fillUnitIndex)) or 0) <= STOCK_EPSILON then
                object:delete()
            end
        end
        if remaining <= STOCK_EPSILON then
            break
        end
    end
    return true, cost
end

--- Server: takes material once. A saved stockCost also covers material paid
--- for upfront. For loader grease, apply must succeed before stock is deducted.
function M.takeProcedureStock(ctx, vehicle, procedure, apply)
    if procedure == nil or procedure.stockCost ~= nil or not M.usesStockMaterials(ctx, vehicle) then
        return apply == nil or apply()
    end
    local need = M.getStockNeed(vehicle, procedure, ctx)
    if need == nil then
        if apply ~= nil and not apply() then return false end
        if M.isStockProcedure(procedure) then
            procedure.stockCost = 0
        end
        return true
    end
    local taken, cost, partState, partPosition = M.takeStock(vehicle, need, nil, M.getUsedPartsMode(ctx), apply, ctx)
    if not taken then
        return false
    end
    procedure.stockCost = cost or 0
    procedure.stockPartState = partState
    procedure.stockPartPosition = partPosition
    return true
end

-- ----------------------------------------------------------
--                  UNFITTED STOCK RETURNS
-- ----------------------------------------------------------
-- A cancelled order may be replaced or its vehicle sold while FS loads the
-- item. Keep the claim in the mission until the physical part is ready.
local STOCK_RETURNS = "unfittedStockReturns"
local loadingReturns = setmetatable({}, {__mode = "k"})
if ADS_WorkshopState ~= nil and ADS_WorkshopState.registerModule ~= nil then
    ADS_WorkshopState.registerModule(STOCK_RETURNS, {
        serverOnly = true,
        shouldKeep = function(_, queue) return queue == nil or #queue > 0 end
    })
end

local function removeStockReturn(item)
    local removed = false
    local updated = ADS_WorkshopState.update(STOCK_RETURNS, nil, function(queue)
        for i, entry in ipairs(queue) do
            if entry == item then
                table.remove(queue, i)
                removed = true
                return
            end
        end
    end)
    return updated and removed
end

local function dispatchStockReturn(item)
    if loadingReturns[item] then return end
    local request = {}
    loadingReturns[item] = request
    local mission = g_currentMission
    local state = item.state
    local started = ADS_ConsumablePack.spawnNewPartServer(item.key, state.grade, state.quality, {
        farmId = item.farmId, position = item.position, cost = item.cost,
        unboxed = item.key == "airFilter" and (state.isUsed or ADS_Consumables.isUsedAirFilter(state)),
        callback = function(part)
            if loadingReturns[item] ~= request then return end
            loadingReturns[item] = nil
            if part == nil or part.isDeleted then return end
            if mission ~= g_currentMission then
                part:delete()
                return
            end
            local restored = ADS_Utils.deepCopy(state)
            if item.key == "battery" then ADS_Electrical.settleStockBattery(restored) end
            if not ADS_ConsumablePack.setPartState(part, restored, item.cost) or not removeStockReturn(item) then
                part:delete()
            end
        end
    })
    if not started then loadingReturns[item] = nil end
end

-- Reserve the return before refunding. A rejected refund leaves the part
-- with the running order. Only unfinished procedures can still own stock.
function M.prepareStockReturns(vehicle, order)
    local returns
    for _, procedure in ipairs(order.procedures or {}) do
        local state = procedure.stockPartState
        local key = state ~= nil and state.targetId or procedure.targetId
        if state ~= nil and procedure.status ~= ADS_Maintenance.PROCEDURE_STATUS.COMPLETED
            and procedure.type == ADS_Maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE
            and (key == "battery" or key == "airFilter") then
            local farmId = state.sourceFarmId or ((order.guestProviderFarmId or 0) > 0 and order.guestProviderFarmId)
                or ((order.mechanicFarmId or 0) > 0 and order.mechanicFarmId) or vehicle:getOwnerFarmId()
            local position = procedure.stockPartPosition or {ADS_Utils.getDropPositionBesideVehicle(vehicle)}
            returns = returns or {}
            returns[#returns + 1] = {
                key = key, state = ADS_Utils.deepCopy(state), farmId = farmId,
                position = position, cost = procedure.stockCost or 0
            }
        end
    end
    if returns == nil then return nil end
    if not ADS_WorkshopState.update(STOCK_RETURNS, nil, function(queue)
        for _, item in ipairs(returns) do queue[#queue + 1] = item end
    end) then return false end
    return function(cancelled)
        for _, item in ipairs(returns) do
            if cancelled then dispatchStockReturn(item) else removeStockReturn(item) end
        end
    end
end

ADS_Workshop.registerRule("staffStockMaterial", {priority = 31, check = function(ctx, vehicle, procedure, requirements, options)
    if procedure == nil or procedure.stockCost ~= nil or not M.isStockProcedure(procedure)
        or not M.usesStockMaterials(ctx, vehicle) or M.canBuyMissingParts(ctx, vehicle) then
        return true
    end
    local need = M.getStockNeed(vehicle, procedure, ctx)
    if need == nil then
        return true
    end
    local inventory = options ~= nil and options.partsInventory or nil
    if M.getStockAmount(need, inventory or M.scanParts(vehicle, ctx), M.getUsedPartsMode(ctx)) < need.amount - STOCK_EPSILON then
        if need.kind == M.STOCK_KINDS.GREASE then
            local target = ADS_Maintenance.getLubricationTarget(vehicle, procedure.targetId, procedure.attachmentId)
            local recommended = ADS_Consumables.getRecommendedGreaseType(procedure.targetId, target)
            return false, "stockMaterialMissing", {stockKind = need.kind,
                "$l10n_ads_grease_type_" .. string.lower(recommended)}
        end
        return false, "stockMaterialMissing"
    end
    return true
end})

--- Stock errors block execution, but allow planning and buying the part.
function M.isPartShortageReason(reason)
    return reason == "playerPartRequired" or reason == "playerPartQualityMismatch"
        or reason == "stockMaterialMissing"
end

--- Available qualities normally constrain the switch. A missing requested
--- tier (or exhausted order allocation, or STORAGE_FIRST) opens the new-part
--- catalog instead, so a wishlist keeps its quality until obtained.
function M.getSelectableQualities(vehicle, procedure, inventory, missingAllocation, ctx)
    local available = M.getAvailableQualities(vehicle, procedure, inventory, ctx)
    local canBuy = M.canBuyMissingParts(ctx, vehicle)
    local requirement = ADS_Maintenance.getProcedurePartRequirement(procedure)
    if requirement == nil then
        -- Stock materials: in STORAGE_FIRST all catalog tiers stay selectable;
        -- otherwise only the qualities on the shelves (or all for planning when empty).
        if not canBuy and (#available > 0 or not M.isStockProcedure(procedure)) then
            return available
        end
        if not M.isStockProcedure(procedure) then
            return available
        end
        local options = {}
        for _, tier in ipairs(getStockTiers(procedure)) do
            options[#options + 1] = {value = tier, tier = tier}
        end
        return options
    end
    if not canBuy then
        for _, option in ipairs(available) do
            if option.tier == requirement.tier and not missingAllocation then
                return available
            end
        end
    end
    local types = ADS_Maintenance.PROCEDURE_TYPES
    local values = (procedure.type == types.REPLACE_COMPONENT or procedure.type == types.INSTALL_COMPONENT)
        and AdvancedDamageSystem.PART_TYPES or ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PART_QUALITIES
    local options = {}
    -- Used parts cannot be ordered from PARTS; they remain selectable only
    -- when their physical box is present and allowed by the workshop policy.
    for _, option in ipairs(available) do
        if option.tier == "USED" then options[#options + 1] = option end
    end
    for _, tier in ipairs({"AFTERMARKET", "OEM", "PREMIUM"}) do
        options[#options + 1] = {value = values[tier], tier = tier}
    end
    return options
end

--- Allocates without reserving or changing any box. One physical box can
--- satisfy only one demand in the entire order. Results follow input order.
function M.checkOrderParts(vehicle, procedures, inventory, options)
    local ctx = options ~= nil and options.ctx or nil
    inventory = inventory or M.scanParts(vehicle, ctx)
    local allowMissing = options ~= nil and options.allowMissing == true
    local usedPartsMode = options ~= nil and options.usedPartsMode or M.getUsedPartsMode(ctx)
    local used, results = {}, {}
    local allowed, firstReason = true, nil
    for index, procedure in ipairs(procedures or {}) do
        local requirement = ADS_Maintenance.getProcedurePartRequirement(procedure)
        local result = {allowed = true, fromStorage = false, requirement = requirement, boxes = {}, procedure = procedure, isUsed = false}
        results[index] = result
        local partVehicle = requirement ~= nil and getPartVehicle(vehicle, procedure) or nil
        if requirement ~= nil and procedure.attachmentId ~= nil and partVehicle == nil then
            result.allowed, result.reason = false, "componentNotFound"
            allowed, firstReason = false, firstReason or result.reason
        elseif requirement ~= nil then
            local otherQuality, candidates = false, {}
            if requirement.partBoxId ~= nil and requirement.partBoxId ~= "" then
                for _, box in ipairs(inventory.boxes) do
                    if not used[box] and box.uniqueId == requirement.partBoxId
                        and matchesPart(box, partVehicle, requirement.componentId, nil, usedPartsMode) then
                        candidates[#candidates + 1] = box
                        break
                    end
                end
                if #candidates > 0 then
                    local box = candidates[1]
                    result.boxes[#result.boxes + 1] = box
                    result.fromStorage = true
                    result.isUsed = ADS_SparePartsBox.isUsed(box)
                    used[box] = true
                    local boxTier = ADS_SparePartsBox.getState(box).tier
                    if procedure ~= nil and AdvancedDamageSystem.PART_TYPES ~= nil
                        and AdvancedDamageSystem.PART_TYPES[boxTier] ~= nil then
                        procedure.partType = AdvancedDamageSystem.PART_TYPES[boxTier]
                    end
                else
                    result.allowed = false
                    result.reason = "playerPartRequired"
                    allowed, firstReason = false, firstReason or result.reason
                end
            else
                for _, box in ipairs(inventory.boxes) do
                    if not used[box] and matchesPart(box, partVehicle, requirement.componentId, nil, usedPartsMode) then
                        if requirement.tier ~= nil and ADS_SparePartsBox.isCompatible(
                            box, partVehicle, requirement.componentId, requirement.tier) then
                            candidates[#candidates + 1] = box
                        else
                            otherQuality = true
                        end
                    end
                end
                table.sort(candidates, isBetterPartsBox)
                for idx = 1, math.min(#candidates, requirement.quantity) do
                    local box = candidates[idx]
                    result.boxes[#result.boxes + 1] = box
                    result.isUsed = result.isUsed or ADS_SparePartsBox.isUsed(box)
                    used[box] = true
                end
                if #result.boxes >= requirement.quantity then
                    result.fromStorage = true
                elseif allowMissing and requirement.tier ~= "USED" then
                    result.allowed = true
                    result.fromStorage = false
                else
                    result.allowed = false
                    result.reason = otherQuality and "playerPartQualityMismatch"
                        or "playerPartRequired"
                    allowed, firstReason = false, firstReason or result.reason
                end
            end
        end
    end
    return allowed, firstReason, results
end

--- Everything a farm owns that can supply a work, wherever it lies. Same
--- shape as scanParts, for overviews that are not tied to one work place.
function M.scanFarmParts(farmId)
    local inventory = {boxes = {}, stock = {}}
    local vehicleSystem = g_currentMission ~= nil and g_currentMission.vehicleSystem or nil
    for _, object in pairs(vehicleSystem ~= nil and vehicleSystem.vehicles or {}) do
        if not object.isDeleted and object.getOwnerFarmId ~= nil and object:getOwnerFarmId() == farmId then
            if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(object) then
                if not isDepartingPartsBox(object) and not ADS_SparePartsBox.isReserved(object) then
                    inventory.boxes[#inventory.boxes + 1] = object
                end
            else
                M.collectStockSources(object, inventory.stock, true)
            end
        end
    end
    return inventory
end

--- Whether the inventory covers a procedure in any quality; nil when the
--- procedure takes no parts or materials.
function M.isProcedureSupplied(vehicle, procedure, inventory)
    if ADS_Maintenance.getProcedurePartRequirement(procedure) ~= nil then
        local isComponent = procedure.type == ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT
        for _, quality in pairs(isComponent and AdvancedDamageSystem.PART_TYPES
            or ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PART_QUALITIES) do
            if M.checkOrderParts(vehicle, {{type = procedure.type, targetId = procedure.targetId,
                partType = quality, consumableQuality = quality}}, inventory) then
                return true
            end
        end
        return false
    end
    if not M.isStockProcedure(procedure) then return nil end
    return #M.getStockQualities(vehicle, procedure, inventory) > 0
end

--- Purchase requests for the shortage of the whole order, preserving
--- requested tiers. Both the cart and PARTS use the same box allocation.
function M.getMissingParts(vehicle, procedures, inventory, partVehicle)
    local _, _, results = M.checkOrderParts(vehicle, procedures, inventory)
    local items, byKey = {}, {}
    for _, result in ipairs(results) do
        local requirement = result.requirement
        if requirement ~= nil and not result.allowed
            and getPartVehicle(vehicle, result.procedure) == (partVehicle or vehicle) then
            local key = tostring(requirement.componentId) .. ":" .. tostring(requirement.tier)
            local item = byKey[key]
            if item == nil then
                item = {componentId = requirement.componentId, tier = requirement.tier, count = 0}
                byKey[key] = item
                items[#items + 1] = item
            end
            item.count = item.count + requirement.quantity - #result.boxes
        end
    end
    return items
end

-- ==========================================================
--                       RESERVATION (B4)
-- ==========================================================

local function findPartsBoxes(vehicle, workOrder)
    local found = {}
    local mission = g_currentMission
    local vehicles = mission ~= nil and mission.vehicleSystem ~= nil
        and mission.vehicleSystem.vehicles or {}
    for _, box in pairs(vehicles) do
        if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(box) and not box.isDeleted then
            local vehicleId, orderId = ADS_SparePartsBox.getReservation(box)
            if vehicleId ~= nil and vehicleId == vehicle.uniqueId and orderId == workOrder.id then
                found[#found + 1] = box
            end
        end
    end
    return found
end

--- Server: reserves the boxes of an allocation (ADS_Maintenance.startWorkOrder
--- calls it before any money moves). allocation[i].boxes belongs to
--- workOrder.procedures[i]. On a failure the boxes already taken are freed.
function M.reserveOrderParts(vehicle, workOrder, allocation)
    if vehicle == nil or vehicle.uniqueId == nil or workOrder == nil then
        return false, "invalidReservation"
    end
    local farmId, sharedOwnerId = getSupplyFarms(vehicle, workOrder)
    local taken = {}
    for _, result in ipairs(allocation or {}) do
        for _, box in ipairs(result.boxes or {}) do
            local ok, reason = false, "playerPartRequired"
            if M.canUseSupply(box, farmId, sharedOwnerId) then
                pullFromSupply(box, vehicle)
                ok, reason = ADS_SparePartsBox.reserve(box, vehicle.uniqueId, workOrder.id)
            end
            if not ok then
                for _, done in ipairs(taken) do
                    ADS_SparePartsBox.release(done)
                end
                return false, reason or "partsBoxReserved"
            end
            taken[#taken + 1] = box
            -- One box per procedure: the procedure remembers it (saved with
            -- the order) and consumes it when it completes.
            if result.procedure ~= nil and box.uniqueId ~= nil then
                result.procedure.partBoxId = box.uniqueId
            end
        end
    end
    return true
end

--- Server: frees every box that this work order holds. Safe without boxes.
function M.releaseOrderParts(vehicle, workOrder)
    if vehicle == nil or vehicle.uniqueId == nil or workOrder == nil or ADS_SparePartsBox == nil then
        return
    end
    for _, box in ipairs(findPartsBoxes(vehicle, workOrder)) do
        ADS_SparePartsBox.release(box)
    end
end

-- Server: the player working on each self-service order (vehicle -> session,
-- see WORK SESSION below) and why the work last stopped (vehicle -> reason).
-- Weak keys: a deleted vehicle drops both.
local sessions = setmetatable({}, {__mode = "k"})
local pauseReasons = setmetatable({}, {__mode = "k"})

-- The hold label of a paused self-service order, by stop reason.
local PAUSE_LABEL_KEYS = {
    player = "ads_ws_hold_player_pause",
    zone = "ads_ws_hold_player_pause_zone",
    wrench = "ads_ws_hold_player_pause_wrench",
    vehicle = "ads_ws_hold_player_pause_vehicle",
    part = "ads_ws_hold_player_pause_part",
    lost = "ads_ws_hold_player_pause_lost",
    outside = "ads_ws_hold_player_pause_outside",
    menu = "ads_ws_hold_player_pause_menu",
    left = "ads_ws_hold_player_pause_left"
}

--- Whether any work of the order has been done (both sides).
function M.hasWorkProgress(workOrder)
    if workOrder == nil then
        return false
    end
    if #(workOrder.completedProcedures or {}) > 0 then
        return true
    end
    local procedure = workOrder.procedures ~= nil and workOrder.procedures[1] or nil
    if procedure == nil then
        return false
    end
    local duration = tonumber(procedure.duration) or 0
    return (tonumber(procedure.remainingTime) or duration) < duration
end

-- Waiting for the first start, paused for a known reason, or paused by a
-- load (progress, but no reason known in this session).
local function getHoldLabelKey(vehicle, workOrder)
    local reason = vehicle ~= nil and pauseReasons[vehicle] or nil
    if reason ~= nil and PAUSE_LABEL_KEYS[reason] ~= nil then
        return PAUSE_LABEL_KEYS[reason]
    end
    if M.hasWorkProgress(workOrder) then
        return "ads_ws_hold_player_pause_loaded"
    end
    return "ads_ws_hold_player_work"
end

--- With the instant inspection setting an inspection of the player's order
--- is done at once when the order starts: no wrench work needed.
function M.isInstantProcedure(procedure)
    return procedure ~= nil and ADS_Config.MAINTENANCE.INSTANT_INSPECTION == true
        and ADS_Maintenance ~= nil
        and procedure.type == ADS_Maintenance.PROCEDURE_TYPES.INSPECTION
end

--- A self-service order progresses only while a player works on it (a work
--- session on the server); otherwise it holds with a label. Instant
--- inspections at the head of the order go through without a session.
ADS_Workshop.registerProgressRule("playerWork", {priority = 20, check = function(ctx, vehicle, workOrder, options)
    if not M.isSelfService(ctx) then
        return true
    end
    if type(options) == "table" and options.ignoreSchedule == true then
        return true
    end
    if vehicle ~= nil and sessions[vehicle] ~= nil then
        return true
    end
    local first = workOrder ~= nil and workOrder.procedures ~= nil and workOrder.procedures[1] or nil
    if M.isInstantProcedure(first) then
        return true
    end
    return false, "playerWorkWaiting", {labelKey = getHoldLabelKey(vehicle, workOrder)}
end})

-- ==========================================================
--                          BADGES
-- ==========================================================

ADS_Workshop.registerBadge("playerLocation", {
    priority = 4,
    getBadge = function(ctx, vehicle)
        if not M.isSelfService(ctx) then
            return nil
        end
        local location = M.getLocation(vehicle)
        local textKey = "ads_ws_badge_player_location_field"
        if location == M.LOCATIONS.OWN_WORKSHOP then
            textKey = "ads_ws_badge_player_location_workshop"
        elseif location == M.LOCATIONS.MOBILE_WORKSHOP then
            textKey = "ads_ws_badge_player_location_mobile"
        end
        return {
            textKey = textKey,
            tone = ADS_Workshop.BADGE_TONES.NEUTRAL
        }
    end
})

ADS_Workshop.registerBadge("playerWorker", {
    priority = 5,
    getBadge = function(ctx, vehicle)
        if not M.isSelfService(ctx) then
            return nil
        end
        return {textKey = "ads_ws_badge_player_worker", tone = ADS_Workshop.BADGE_TONES.POSITIVE}
    end
})

-- ==========================================================
--                     WORK AT A VEHICLE
-- ==========================================================

local function matchesFile(object, pattern)
    local filename = object ~= nil and object.isDeleted ~= true and object.configFileName or nil
    return type(filename) == "string" and string.find(string.lower(filename), pattern) ~= nil
end

--- Whether a hand tool is the impact wrench of the tool box.
function M.isImpactWrench(handTool)
    return matchesFile(handTool, WRENCH_FILE_PATTERN)
end

--- Whether an object is the tool box of the impact wrench.
function M.isToolBox(object)
    return matchesFile(object, TOOL_BOX_FILE_PATTERN)
end


function M.getOpenDuration()
    return math.max(tonumber(getConfig().OPEN_DURATION) or 1000, 1)
end

--- A running order (including a hold) or a visual/workshop inspection owns
--- the vehicle. Completed orders and unstarted drafts do not block the hint.
--- A self-service order (type PLAYER) on the vehicle, running or not.
function M.isSelfServiceOrder(vehicle, order)
    if order == nil or order.workshopType == nil then
        return false
    end
    return M.isSelfService(ADS_Workshop.resolveContext(order.workshopType, vehicle))
end

--- ignoreSelfService: a running self-service order does not count as busy
--- for the wrench (the window stays reachable to cancel the work, and the
--- vehicle stays selectable with Tab while the player works on it).
function M.hasActiveWork(vehicle, ignoreSelfService)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    if spec == nil then
        return false
    end
    local order = vehicle.getWorkOrder ~= nil and vehicle:getWorkOrder() or spec.workOrder
    local running = order ~= nil and order.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
    if running and ignoreSelfService == true and M.isSelfServiceOrder(vehicle, order) then
        -- The player's own order, an inspection included (its vehicle
        -- state is INSPECTION), keeps the vehicle at hand for the wrench.
        return spec.fieldInspection ~= nil and spec.fieldInspection.isActive == true
    end
    return running
        or (ADS_Maintenance.getHeaderWorkOrder ~= nil and ADS_Maintenance.getHeaderWorkOrder(vehicle) ~= nil)
        or (spec.fieldInspection ~= nil and spec.fieldInspection.isActive == true)
        or (AdvancedDamageSystem.STATUS ~= nil and spec.currentState ~= nil
            and spec.currentState == AdvancedDamageSystem.STATUS.INSPECTION)
end

--- Metres from the vehicle body within which the player works on it.
function M.getWorkZone()
    return math.max(tonumber(getConfig().WORK_ZONE) or DEFAULT_WORK_ZONE, 0)
end


local function getPlayerPosition(player)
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

local function canWorkOn(player, vehicle)
    if vehicle == nil or vehicle.isDeleted or ADS_Maintenance.getVehicleSpec(vehicle) == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded())
        or (ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader ~= nil
            and ADS_ImplementState.isTractorFrontLoader(vehicle)) then
        return false
    end
    local shopConfig = VehiclePropertyState ~= nil and VehiclePropertyState.SHOP_CONFIG or nil
    if shopConfig ~= nil and vehicle.propertyState == shopConfig then
        return false
    end
    local mission = g_currentMission
    if mission == nil then
        return false
    end
    -- A listed UEY vehicle belongs to the yard: any farm may inspect it, and
    -- its window offers nothing but inspections (ADS_UsedVehicles).
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
        return ADS_UsedVehicles.canFarmOrderInspection(vehicle, mission:getFarmId())
    end
    if ADS_Workshop.hasServicePartner(vehicle, mission:getFarmId()) then
        return true
    end
    if vehicle:getOwnerFarmId() ~= mission:getFarmId() then
        return false
    end
    return mission.accessHandler == nil or mission.accessHandler:canPlayerAccess(vehicle, player)
end

--- Client: the vehicle of the player's farm (or a listed UEY vehicle to
--- inspect) closest to the player within the work zone, or nil.
function M.findWorkVehicle(player)
    if player == nil then
        return nil
    end
    local x, y, z = getPlayerPosition(player)
    if x == nil then
        return nil
    end
    local best, bestDistance = nil, M.getWorkZone()
    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        if canWorkOn(player, vehicle) then
            local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
            if distance ~= nil and distance <= bestDistance then
                best, bestDistance = vehicle, distance
            end
        end
    end
    return best
end


--- Recheck the exact vehicle during preparation without scanning the fleet.
function M.canPrepareAtVehicle(player, vehicle, wrench)
    if player == nil or not canWorkOn(player, vehicle) or M.hasActiveWork(vehicle, true)
        or not M.isImpactWrench(wrench) then
        return false
    end
    local x, y, z = getPlayerPosition(player)
    if x == nil then
        return false
    end
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
    return distance ~= nil and distance <= M.getWorkZone()
end

-- ==========================================================
--                     WORK SESSION (B5)
-- ==========================================================
--
-- One player works on a self-service order at a time. The session lives on
-- the server and is not saved: after a load the order waits until the
-- player starts again (left click with the wrench at the vehicle). While it
-- runs, the order progresses in real time (realSecondsPerWorkHour). The
-- worker's client watches what only it knows for sure (hands, seat,
-- distance) and stops the session; the server checks the parts
-- box before each procedure starts, uses the box up when the procedure
-- completes, and ends the session with the order or when the player leaves.

M.STOP_REASONS = {
    PLAYER = "player",   -- the player stopped the work
    ZONE = "zone",
    WRENCH = "wrench",
    VEHICLE = "vehicle",
    PART = "part",
    LOST = "lost",       -- the box of the procedure is gone
    OUTSIDE = "outside", -- workshop work, the vehicle left the workshop
    MENU = "menu",       -- a window opened (resumes when it closes)
    BUSY = "busy",
    ORDER = "order",     -- no running self-service order any more
    LEFT = "left",       -- the worker left the game
    DONE = "done",
    FOR_SALE = "vehicleForSale"
}

local STOP_REASON_TEXT_KEYS = {
    zone = "ads_self_repair_stop_zone",
    wrench = "ads_self_repair_stop_wrench",
    vehicle = "ads_self_repair_stop_vehicle",
    part = "ads_self_repair_stop_part",
    lost = "ads_self_repair_stop_lost",
    outside = "ads_self_repair_stop_outside",
    busy = "ads_self_repair_stop_busy",
    vehicleForSale = "ads_ws_error_vehicleForSale"
}

local CLIENT_CHECK_INTERVAL = 250
local WORK_ICON = "workshop_repair.dds"

-- Client: the local player's session, which can start before its order is
-- synchronized, and the session paused by opening a window.
M.localSession = nil
local menuPausedSession = nil
local localCheckElapsed = 0
local localStopRequested = false
local miniGame = nil
local nextMiniGameStepId = 0
local updateMiniGame

local function getAllVehicles()
    local mission = g_currentMission
    return mission ~= nil and mission.vehicleSystem ~= nil and mission.vehicleSystem.vehicles or {}
end

local function findBoxByUniqueId(uniqueId)
    if uniqueId == nil or uniqueId == "" or ADS_SparePartsBox == nil then
        return nil
    end
    for _, box in pairs(getAllVehicles()) do
        if box.uniqueId == uniqueId and not box.isDeleted and ADS_SparePartsBox.isBox(box) then
            return box
        end
    end
    return nil
end

--- Server: the parts box of a procedure, or nil. Orders started before the
--- box was remembered per procedure bind one of the boxes they hold.
--- A free original box is returned separately for resumption, never for use.
local function resolveProcedureBox(vehicle, workOrder, procedure)
    local partVehicle = getPartVehicle(vehicle, procedure)
    if partVehicle == nil then return nil end
    local farmId, sharedOwnerId = getSupplyFarms(vehicle, workOrder)
    local box = findBoxByUniqueId(procedure.partBoxId)
    if box ~= nil then
        local vehicleId, orderId = ADS_SparePartsBox.getReservation(box)
        if vehicleId == nil then return nil, box end
        if vehicleId ~= vehicle.uniqueId or orderId ~= workOrder.id then return nil end
        if M.canUseSupply(box, farmId, sharedOwnerId) then return box end
        -- Ownership or partner access changed. The order is still running,
        -- so the stale-order sweep would otherwise keep the old box locked.
        ADS_SparePartsBox.release(box)
        return nil
    end
    if procedure.type == ADS_Maintenance.PROCEDURE_TYPES.INSTALL_COMPONENT
        and procedure.partBoxId ~= nil and procedure.partBoxId ~= "" then
        return nil
    end
    local requirement = ADS_Maintenance.getProcedurePartRequirement(procedure)
    if requirement == nil then
        return nil
    end
    local taken = {}
    for _, other in ipairs(workOrder.procedures or {}) do
        if other ~= procedure and other.partBoxId ~= nil then
            taken[other.partBoxId] = true
        end
    end
    local best, inaccessible
    for _, candidate in ipairs(findPartsBoxes(vehicle, workOrder)) do
        if not taken[candidate.uniqueId]
            and ADS_SparePartsBox.isCompatible(candidate, partVehicle, requirement.componentId, requirement.tier) then
            if M.canUseSupply(candidate, farmId, sharedOwnerId) then
                if best == nil or isBetterPartsBox(candidate, best) then best = candidate end
            elseif inaccessible == nil or isBetterPartsBox(candidate, inaccessible) then
                inaccessible = candidate
            end
        end
    end
    if best ~= nil then
        procedure.partBoxId = best.uniqueId
    elseif inaccessible ~= nil then
        -- Remember the legacy order's part before releasing its stale claim.
        procedure.partBoxId = inaccessible.uniqueId
        ADS_SparePartsBox.release(inaccessible)
    end
    return best
end

--- Server: immutable state of the compatible box held by this procedure.
--- Resolve at installation so a substitute supplies its own condition.
function M.getProcedurePartState(vehicle, workOrder, procedure)
    if vehicle == nil or not vehicle.isServer or vehicle.uniqueId == nil
        or workOrder == nil or procedure == nil or ADS_SparePartsBox == nil then
        return nil
    end
    local requirement = ADS_Maintenance.getProcedurePartRequirement(procedure)
    if requirement == nil then
        return nil
    end
    local partVehicle = getPartVehicle(vehicle, procedure)
    if partVehicle == nil then return nil end
    local box = resolveProcedureBox(vehicle, workOrder, procedure)
    local tierFilter = requirement.partBoxId ~= nil and nil or requirement.tier
    if box == nil or not ADS_SparePartsBox.isCompatible(
        box, partVehicle, requirement.componentId, tierFilter) then
        return nil
    end
    local state = ADS_SparePartsBox.getState(box)
    local partCost = 0
    if state ~= nil and not ADS_SparePartsBox.isUsed(box)
        and (tonumber(state.resource) or 1) >= 0.9999 then
        if ADS_ServiceMaterial ~= nil and ADS_ServiceMaterial.getCost ~= nil then
            partCost = math.max(tonumber(ADS_ServiceMaterial.getCost(box)) or 0, 0)
        end
        if partCost <= 0 and ADS_PartsShop ~= nil and ADS_PartsShop.getUnitPrice ~= nil then
            partCost = math.max(tonumber(ADS_PartsShop.getUnitPrice(partVehicle, state.componentId, state.tier)) or 0, 0)
        end
    end
    return state, state ~= nil and state.tier or nil, partCost
end

--- Snapshot immediately before a replacement, while the installed state
--- still belongs to the old part. A failed replacement produces no item.
function M.getRemovedProcedurePart(ctx, vehicle, workOrder, procedure)
    local ownStaff = ctx ~= nil and ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.isStaffType(ctx.type)
    if vehicle == nil or not vehicle.isServer
        or (not M.usesPhysicalParts(ctx, vehicle) and not ownStaff) then
        return nil
    end
    local types = ADS_Maintenance.PROCEDURE_TYPES
    if procedure.type ~= types.REPLACE_COMPONENT and procedure.type ~= types.REPLACE_CONSUMABLE then
        return nil
    end
    local requirement = ADS_Maintenance.getProcedurePartRequirement(procedure)
    if requirement ~= nil then
        local partVehicle = getPartVehicle(vehicle, procedure)
        if partVehicle == nil then return nil end
        local box = resolveProcedureBox(vehicle, workOrder, procedure)
        if not ownStaff and (box == nil or box.isDeleted or box.rootNode == nil or box.rootNode == 0) then
            return nil
        end
        local state, tier
        if procedure.type == types.REPLACE_COMPONENT then
            state = ADS_Components.getInstalledPartSnapshot(partVehicle, procedure.targetId)
            if state ~= nil then
                tier = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, state.partType) or "OEM"
                -- Legacy USED state denotes an OEM part, not a quality of
                -- every removed part. Its wear stays in resource/stress.
                if tier == "USED" then tier = "OEM" end
            end
        else
            local installed = ADS_Consumables.getConsumableState(vehicle, procedure.targetId)
            if installed ~= nil then
                state = {resource = 1 - math.clamp(tonumber(installed.clogging) or 0, 0, 1), stress = 0}
                tier = ADS_Utils.getNameByValue(ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PART_QUALITIES,
                    ADS_Consumables.getStateTier(installed)) or "OEM"
            end
        end
        if state ~= nil then
            local position = box ~= nil and not box.isDeleted and box.rootNode ~= nil and box.rootNode ~= 0
                and {getWorldTranslation(box.rootNode)} or {ADS_Utils.getDropPositionBesideVehicle(vehicle)}
            return {state = state, tier = tier, position = position, boxed = true}
        end
    elseif procedure.stockCost ~= nil or ownStaff then
        local state = ADS_Consumables.extractPartState(vehicle, procedure.targetId)
        if state ~= nil then
            -- Older orders remember the consumed cost but not its source.
            return {state = state, position = procedure.stockPartPosition
                or {ADS_Utils.getDropPositionBesideVehicle(vehicle)}}
        end
    end
    return nil
end

--- Server: return the snapshot only after the replacement succeeded. The
--- completion listener consumes the reserved new box in the same tick.
function M.returnRemovedProcedurePart(vehicle, procedure, removed)
    if vehicle == nil or not vehicle.isServer or removed == nil then
        return
    end
    if removed.boxed then
        ADS_SparePartsBox.spawnBox(vehicle, procedure.targetId, removed.tier, {
            position = removed.position, partState = removed.state, isUsed = true, cost = 0
        })
    else
        ADS_ConsumablePack.spawnRemovedPartServer(vehicle, procedure.targetId, removed.state, removed.position)
    end
end

local function isProcedureStarted(procedure)
    local duration = tonumber(procedure.duration) or 0
    local remaining = tonumber(procedure.remainingTime) or duration
    return remaining < duration
end

local function isBoxInRadius(vehicle, box, area)
    if box == nil or box.isDeleted or box.rootNode == nil or box.rootNode == 0 then
        return false
    end
    local x, y, z = getWorldTranslation(box.rootNode)
    local distance = M.getPartsDistance(vehicle, x, y, z, area.site, area)
    return distance ~= nil and distance <= area.partsRadius
end

-- A parked box only from a supplying tri-wall pallet, any other within the radius.
local function isBoxInReach(vehicle, box, area)
    if ADS_Canisters ~= nil and ADS_Canisters.isParked ~= nil and ADS_Canisters.isParked(box) then
        return getSupplyPallet(box, vehicle) ~= nil
    end
    return isBoxInRadius(vehicle, box, area)
end

--- Server: a free box of the same part within the parts radius takes over
--- the procedure (B7): it is reserved, the old box (if any) is freed.
local function substituteProcedureBox(vehicle, workOrder, procedure, oldBox, ctx, area)
    local requirement = ADS_Maintenance.getProcedurePartRequirement(procedure)
    local partVehicle = getPartVehicle(vehicle, procedure)
    if requirement == nil or partVehicle == nil or vehicle.uniqueId == nil or ADS_SparePartsBox == nil then
        return nil
    end
    local usedPartsMode = M.getUsedPartsMode(ctx)
    local candidates = {}
    for _, candidate in pairs(getAllVehicles()) do
        if candidate ~= oldBox and not candidate.isDeleted and ADS_SparePartsBox.isBox(candidate)
            and not ADS_SparePartsBox.isReserved(candidate)
            and M.canUseSupply(candidate, area.farmId, area.sharedOwnerId)
            and ADS_SparePartsBox.isCompatible(candidate, partVehicle, requirement.componentId, requirement.tier)
            and M.isBoxAllowed(candidate, usedPartsMode)
            and isBoxInReach(vehicle, candidate, area) then
            candidates[#candidates + 1] = candidate
        end
    end
    table.sort(candidates, isBetterPartsBox)
    for _, candidate in ipairs(candidates) do
        pullFromSupply(candidate, vehicle)
        if ADS_SparePartsBox.reserve(candidate, vehicle.uniqueId, workOrder.id) then
            if oldBox ~= nil and not oldBox.isDeleted then
                ADS_SparePartsBox.release(oldBox)
            end
            procedure.partBoxId = candidate.uniqueId
            return candidate
        end
    end
    return nil
end

--- Server: whether the part of a procedure is at hand. Before the procedure
--- starts its box must lie within the parts radius; a started procedure only
--- needs its box to exist. A missing or distant box gives way to a free box
--- of the same part within the radius. Returns ok and the stop reason
--- (part: too far, lost: no box any more).
local function isPartAtHand(vehicle, workOrder, procedure, ctx)
    local requirement = procedure ~= nil and ADS_Maintenance.getProcedurePartRequirement(procedure) or nil
    if requirement == nil then return true end
    local box, freeOriginal = resolveProcedureBox(vehicle, workOrder, procedure)
    if box ~= nil and isProcedureStarted(procedure) then return true end
    local area = getSupplyArea(vehicle, workOrder, ctx)
    if area == nil then return false, M.STOP_REASONS.PART end
    if box ~= nil and isBoxInRadius(vehicle, box, area) then
        return true
    end
    if procedure.type == ADS_Maintenance.PROCEDURE_TYPES.INSTALL_COMPONENT then
        -- A released box must be in reach again, even for an interrupted job.
        if freeOriginal ~= nil and vehicle.isServer and vehicle.uniqueId ~= nil
            and workOrder.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
            and M.canUseSupply(freeOriginal, area.farmId, area.sharedOwnerId)
            and matchesPart(freeOriginal, getPartVehicle(vehicle, procedure),
                requirement.componentId, requirement.tier, M.getUsedPartsMode(ctx))
            and isBoxInReach(vehicle, freeOriginal, area) then
            pullFromSupply(freeOriginal, vehicle)
            if ADS_SparePartsBox.reserve(freeOriginal, vehicle.uniqueId, workOrder.id) then return true end
        end
    elseif substituteProcedureBox(vehicle, workOrder, procedure, box, ctx, area) ~= nil then
        return true
    end
    return false, box == nil and M.STOP_REASONS.LOST or M.STOP_REASONS.PART
end

--- The running self-service order of the vehicle, or nil (both sides).
function M.getRunningSelfServiceOrder(vehicle)
    local spec = vehicle ~= nil and not vehicle.isDeleted and ADS_Maintenance.getVehicleSpec(vehicle) or nil
    local order = spec ~= nil and spec.workOrder or nil
    if order ~= nil and order.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
        and M.isSelfServiceOrder(vehicle, order) then
        return order
    end
    return nil
end

--- Server: whether a player works on the vehicle.
function M.hasSession(vehicle)
    return vehicle ~= nil and sessions[vehicle] ~= nil
end

local function miniGameProgress(order, procedure, stepId)
    return {
        orderId = order.id, procedureId = procedure.id, stepId = stepId,
        hits = procedure.miniGameHits or 0,
        pendingExtract = procedure.miniGamePendingExtract == true,
        penaltyMs = math.max(math.ceil((procedure.miniGamePenaltyUntil or 0) - (g_time or 0)), 0)
    }
end

-- connection nil: the player of this machine (single player or host).
local function notifyWorker(connection, vehicle, active, reason, orderId)
    local progress
    if active then
        local order = M.getRunningSelfServiceOrder(vehicle)
        local procedure = order and order.procedures[1]
        if procedure and (procedure.miniGamePendingExtract or (procedure.miniGamePenaltyUntil or 0) > (g_time or 0)) then
            progress = miniGameProgress(order, procedure)
        end
    end
    if connection == nil then
        M.onSessionState(vehicle, active, reason, progress, orderId)
    elseif ADS_PlayerWorkEvent ~= nil then
        connection:sendEvent(ADS_PlayerWorkEvent.new(vehicle, active, reason, progress, orderId))
    end
end

-- Server: what a procedure needs beyond the field kit: {needed, level,
-- tools} (its equipment level is above the field kit, or a tool is missing
-- from it). Quoted once per procedure.
local workshopNeeds = setmetatable({}, {__mode = "k"})

local function getWorkshopNeed(ctx, vehicle, procedure)
    if procedure == nil then
        return nil
    end
    local cached = workshopNeeds[procedure]
    if cached == nil then
        local ok, quote = pcall(ADS_Maintenance.quoteProcedure, vehicle, procedure, ctx)
        local requirements = ok and type(quote) == "table" and quote.requirements or nil
        local level = requirements ~= nil and tonumber(requirements.equipmentLevel) or nil
        cached = {needed = level ~= nil and level > ADS_Workshop.getEquipmentLevel(ctx),
            level = level, tools = requirements ~= nil and requirements.tools or {}}
        -- A tool beyond the field kit is a tool of the workshop (F1).
        for _, tool in ipairs(cached.tools) do
            if ADS_Workshop.getValue(ctx, "tool", tool) ~= true and tool ~= ADS_Workshop.TOOLS.HAND then
                cached.needed = true
            end
        end
        workshopNeeds[procedure] = cached
    end
    return cached
end

-- Workshop work runs only inside the own workshop, or at the own mobile
-- workshop when its van covers the work.
local function isOutsideForWork(ctx, vehicle, workOrder)
    local procedure = workOrder ~= nil and workOrder.procedures ~= nil and workOrder.procedures[1] or nil
    local need = getWorkshopNeed(ctx, vehicle, procedure)
    if need == nil or not need.needed then
        return false
    end
    local location = M.getLocation(vehicle)
    if location == M.LOCATIONS.OWN_WORKSHOP then
        return false
    elseif location == M.LOCATIONS.MOBILE_WORKSHOP then
        return (need.level ~= nil and need.level > ADS_Workshop.getEquipmentLevelAt(ctx, vehicle))
            or #ADS_Workshop.getMissingTools(ctx, vehicle, need.tools) > 0
    end
    return true
end

--- Server: ends the session on the vehicle and tells its worker why.
function M.stopSession(vehicle, reason)
    local session = vehicle ~= nil and sessions[vehicle] or nil
    if session == nil then
        return false
    end
    sessions[vehicle] = nil
    pauseReasons[vehicle] = reason
    if reason ~= M.STOP_REASONS.LEFT then
        notifyWorker(session.connection, vehicle, false, reason, session.orderId)
    end
    return true
end

--- Server: starts the work of userId on the vehicle.
function M.startSession(vehicle, userId, connection)
    local order = M.getRunningSelfServiceOrder(vehicle)
    if order == nil then
        return false, M.STOP_REASONS.ORDER
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)
        and not ADS_UsedVehicles.isWorkOrderAllowed(vehicle, order) then
        return false, M.STOP_REASONS.FOR_SALE
    end
    local current = sessions[vehicle]
    if current ~= nil and current.userId ~= userId then
        return false, M.STOP_REASONS.BUSY
    end
    if isOutsideForWork(ADS_Workshop.resolveContext(order.workshopType, vehicle), vehicle, order) then
        return false, M.STOP_REASONS.OUTSIDE
    end
    local partOk, partReason = isPartAtHand(vehicle, order, order.procedures[1])
    if not partOk then
        return false, partReason
    end
    -- One player works on one order at a time.
    for otherVehicle, other in pairs(sessions) do
        if otherVehicle ~= vehicle and other.userId == userId then
            M.stopSession(otherVehicle, M.STOP_REASONS.PLAYER)
        end
    end
    sessions[vehicle] = {userId = userId, connection = connection, orderId = order.id}
    pauseReasons[vehicle] = nil
    return true
end

local function canOperateSession(vehicle, order, farmId)
    local mechanic = order ~= nil and order.mechanicFarmId or 0
    return farmId ~= nil
        and (mechanic == 0 or ADS_Workshop.hasServicePartner(vehicle, mechanic))
        and (farmId == ADS_Workshop.getServiceFarmId(vehicle, order) or ADS_Workshop.hasServicePartner(vehicle, farmId))
end

--- Server: a start or stop request of a player (ADS_PlayerWorkEvent, or the
--- player of this machine with connection nil).
function M.onSessionRequest(vehicle, start, reason, connection, orderId)
    local spec = vehicle ~= nil and not vehicle.isDeleted and ADS_Maintenance.getVehicleSpec(vehicle) or nil
    if spec == nil or orderId == nil then
        return
    end
    local order = spec.workOrder
    if order == nil or order.id ~= orderId then
        notifyWorker(connection, vehicle, false, M.STOP_REASONS.ORDER, orderId)
        return
    end
    local mission = g_currentMission
    local userId = mission.playerUserId or 0
    if connection ~= nil then
        userId = mission.userManager:getUserIdByConnection(connection)
    end
    local farm = connection ~= nil and g_farmManager:getFarmByUserId(userId) or nil
    local farmId = connection == nil and mission:getFarmId() or (farm ~= nil and farm.farmId or nil)
    if not canOperateSession(vehicle, order, farmId) then
        notifyWorker(connection, vehicle, false, M.STOP_REASONS.PLAYER, orderId)
        return
    end
    if start then
        local ok, failReason = M.startSession(vehicle, userId, connection)
        notifyWorker(connection, vehicle, ok, ok and "" or failReason, orderId)
        return
    end
    local session = sessions[vehicle]
    if session ~= nil and session.userId == userId then
        M.stopSession(vehicle, (reason ~= nil and reason ~= "") and reason or M.STOP_REASONS.PLAYER)
    else
        -- A paused order learns the newer reason (a window closed while the
        -- player was no longer at the vehicle).
        if session == nil and reason ~= nil and PAUSE_LABEL_KEYS[reason] ~= nil
            and M.getRunningSelfServiceOrder(vehicle) ~= nil then
            pauseReasons[vehicle] = reason
        end
        notifyWorker(connection, vehicle, false, "", orderId)
    end
end

--- Server, ADS_Maintenance.processWorkOrder: ends a session whose worker
--- left the game, or whose workshop work left the workshop.
function M.updateServerSession(ctx, vehicle)
    local session = sessions[vehicle]
    if session == nil or not M.isSelfService(ctx) then
        return
    end
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)
        and not ADS_UsedVehicles.isWorkOrderAllowed(vehicle, spec ~= nil and spec.workOrder or nil) then
        M.stopSession(vehicle, M.STOP_REASONS.FOR_SALE)
        return
    end
    if session.connection ~= nil then
        local userManager = g_currentMission ~= nil and g_currentMission.userManager or nil
        if userManager ~= nil and userManager.getUserIdByConnection ~= nil
            and userManager:getUserIdByConnection(session.connection) == nil then
            M.stopSession(vehicle, M.STOP_REASONS.LEFT)
            return
        end
    end
    local farm = session.connection ~= nil and g_farmManager:getFarmByUserId(session.userId) or nil
    local farmId = session.connection == nil and g_currentMission:getFarmId()
        or (farm ~= nil and farm.farmId or nil)
    if not canOperateSession(vehicle, spec.workOrder, farmId) then
        M.stopSession(vehicle, M.STOP_REASONS.PLAYER)
        return
    end
    if ADS_Maintenance.isServiceTargetRunning(vehicle) then
        M.stopSession(vehicle, M.STOP_REASONS.VEHICLE)
        return
    end
    if isOutsideForWork(ctx, vehicle, spec ~= nil and spec.workOrder or nil) then
        M.stopSession(vehicle, M.STOP_REASONS.OUTSIDE)
    end
end

--- Server, ADS_Maintenance.processWorkOrder: whether the procedure may begin.
--- A procedure that has not started needs its parts box within the parts
--- radius; otherwise the work stops with the reason.
function M.canBeginProcedure(ctx, vehicle, workOrder, procedure, options)
    if type(options) == "table" and options.ignoreSchedule == true then
        return true
    end
    -- Without a session only an instant inspection runs (the progress rule
    -- lets it through): the time left in the tick must not flow into the
    -- next work of the player.
    if ADS_Config.MAINTENANCE.INSTANT_INSPECTION == true and M.isSelfService(ctx)
        and sessions[vehicle] == nil and not M.isInstantProcedure(procedure) then
        return false
    end
    if not M.usesPhysicalParts(ctx, vehicle) then
        return true
    end
    local partOk, partReason = true, nil
    if M.procedureUsesPhysicalPart(ctx, vehicle, procedure) then
        partOk, partReason = isPartAtHand(vehicle, workOrder, procedure, ctx)
    end
    if partOk then
        if ADS_Maintenance.isFrontLoaderLubrication(vehicle, procedure) then return true end
        -- The staff takes the material of the procedure off the shelves (D1).
        return M.takeProcedureStock(ctx, vehicle, procedure)
    end
    if M.isSelfService(ctx) then
        M.stopSession(vehicle, partReason)
        if sessions[vehicle] == nil then
            pauseReasons[vehicle] = partReason
        end
    end
    return false
end

-- The own workshop staff using storage waits while the box of the
-- next procedure is not in the workshop storage (or is lost). The player's
-- work is paused by its session instead (canBeginProcedure). Drafts are
-- validated and allocated by startWorkOrder before any box is reserved;
-- substitution here belongs only to an already running order.
ADS_Workshop.registerProgressRule("physicalParts", {priority = 21, check = function(ctx, vehicle, workOrder, options)
    if vehicle == nil or not vehicle.isServer or workOrder == nil
        or workOrder.status ~= ADS_Maintenance.WORK_ORDER_STATUS.RUNNING or M.isSelfService(ctx)
        or not M.usesPhysicalParts(ctx, vehicle) then
        return true
    end
    local procedure = workOrder ~= nil and workOrder.procedures ~= nil and workOrder.procedures[1] or nil
    if type(options) == "table" and options.ignoreSchedule == true
        and not ADS_Maintenance.isFrontLoaderLubrication(vehicle, procedure) then
        return true
    end
    local partOk, partReason = true, nil
    if M.procedureUsesPhysicalPart(ctx, vehicle, procedure) then
        partOk, partReason = isPartAtHand(vehicle, workOrder, procedure, ctx)
    end
    if partOk then
        -- The material of the next procedure must be on the shelves (D1).
        if procedure ~= nil and procedure.stockCost == nil and M.usesStockMaterials(ctx, vehicle) then
            local need = M.getStockNeed(vehicle, procedure, ctx)
            if need ~= nil then
                local available = M.getStockAmount(need, M.scanParts(vehicle, ctx), M.getUsedPartsMode(ctx))
                if available < need.amount - STOCK_EPSILON then
                    return false, "stockNotInStorage", {labelKey = "ads_ws_hold_stock_storage",
                        shortage = stockShortage(need, available)}
                end
            end
        end
        return true
    end
    local lost = partReason == M.STOP_REASONS.LOST
    local hold = {labelKey = lost and "ads_ws_hold_part_lost" or "ads_ws_hold_part_storage"}
    -- A boxed filter needs one compatible box. Both the reservation and
    -- substitution have already failed, so none is available for this job.
    if procedure.type == ADS_Maintenance.PROCEDURE_TYPES.REPLACE_CONSUMABLE then
        hold.shortage = stockShortage({kind = M.STOCK_KINDS.PACK, key = procedure.targetId,
            tier = procedure.consumableQuality or "ORIGINAL", amount = 1}, 0)
    end
    return false, lost and "partLost" or "partNotInStorage", hold
end})

-- The box of a completed procedure is used up.
ADS_Workshop.addListener(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, function(ctx, vehicle, workOrder, procedure)
    if vehicle == nil or not vehicle.isServer or procedure == nil or not M.procedureUsesPhysicalPart(ctx, vehicle, procedure)
        or ADS_Maintenance.getProcedurePartRequirement(procedure) == nil then
        return
    end
    local box = resolveProcedureBox(vehicle, workOrder, procedure)
    if box ~= nil and not box.isDeleted then
        if ADS_ServiceMaterial ~= nil and ADS_ServiceMaterial.consumeCost ~= nil then
            ADS_ServiceMaterial.consumeCost(box, 1, 1)
        end
        box:delete()
    end
end)

-- The session ends with its order (completed or cancelled).
ADS_Workshop.addListener(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED, function(ctx, vehicle, workOrder, status)
    if vehicle ~= nil then
        pauseReasons[vehicle] = nil
    end
    if vehicle ~= nil and sessions[vehicle] ~= nil then
        M.stopSession(vehicle, status == ADS_Maintenance.WORK_ORDER_STATUS.COMPLETED
            and M.STOP_REASONS.DONE or M.STOP_REASONS.ORDER)
    end
end)

-- ----------------------------------------------------------
--                        CLIENT SIDE
-- ----------------------------------------------------------

local updateImpactWrenchAnimation
local updateDrainRatchet, poseDrainRatchet
local updateFastenerSessionsServer, updateLocalFastenerTighten
local stopMiniGameWrenchSound, stopMiniGameExtractSound

local function getLocalPlayer()
    if g_localPlayer ~= nil then
        return g_localPlayer
    end
    local mission = g_currentMission
    local playerSystem = mission ~= nil and mission.playerSystem or nil
    return playerSystem ~= nil and playerSystem.getLocalPlayer ~= nil and playerSystem:getLocalPlayer() or nil
end

local function getHeldHandTool(player)
    if player.getHeldHandTool ~= nil then
        return player:getHeldHandTool()
    end
    return player.currentHandTool
end

--- Why the player cannot go on working on the vehicle (M.STOP_REASONS), or nil.
function M.getStopReason(player, vehicle)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)
        and not ADS_UsedVehicles.isWorkOrderAllowed(vehicle, M.getRunningSelfServiceOrder(vehicle)) then
        return M.STOP_REASONS.FOR_SALE
    end
    if player == nil then
        return M.STOP_REASONS.PLAYER
    end
    if player.getIsInVehicle ~= nil and player:getIsInVehicle() then
        return M.STOP_REASONS.VEHICLE
    end
    if vehicle ~= nil and ADS_Maintenance.isServiceTargetRunning(vehicle) then
        return M.STOP_REASONS.VEHICLE
    end
    local held = getHeldHandTool(player)
    if not M.isImpactWrench(held)
        or (player.getIsHoldingHandTool ~= nil and not player:getIsHoldingHandTool()) then
        return M.STOP_REASONS.WRENCH
    end
    local x, y, z = getPlayerPosition(player)
    local distance = x ~= nil and ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z) or nil
    if distance == nil or distance > M.getWorkZone() then
        return M.STOP_REASONS.ZONE
    end
    return nil
end

--- The player-facing text of a stop reason, or nil when it needs none.
function M.getStopReasonText(reason, vehicle)
    local key = STOP_REASON_TEXT_KEYS[reason]
    if key == nil then
        return nil
    end
    local text = g_i18n:getText(key)
    if reason == M.STOP_REASONS.PART then
        text = string.format(text, ADS_Units.format(M.getPartsRadius(vehicle), "m", nil, 0))
    end
    return text
end

--- Client: the vehicle the local player inspects with the impact wrench
--- (ADS_ServicePointHud: a zone or a filter point), or nil. While set, the held
--- wrench works as in a work session, with its pose and the work sounds of the
--- vehicle, on this client only; no order, session or saved state is involved.
M.localInspectionWork = nil

function M.setLocalInspectionWork(vehicle)
    M.localInspectionWork = vehicle
end

--- Client: whether the local player works on the vehicle (any vehicle when nil).
function M.isLocalWorking(vehicle)
    local session = M.localSession
    return session ~= nil and (vehicle == nil or session.vehicle == vehicle)
end

--- Client: asks the server to start or stop the local player's work.
function M.requestSession(vehicle, start, reason)
    if vehicle == nil then
        return
    end
    local orderId
    if not start and M.isLocalWorking(vehicle) then
        -- Stop the local presentation immediately while the authoritative
        -- session acknowledgement is still in transit. The local order
        -- snapshot may already have changed or may not have arrived yet.
        orderId = M.localSession.orderId
        localStopRequested = true
    else
        local order = M.getRunningSelfServiceOrder(vehicle)
        orderId = order and order.id
    end
    if g_server ~= nil then
        M.onSessionRequest(vehicle, start, reason or "", nil, orderId)
    elseif ADS_PlayerWorkEvent ~= nil then
        ADS_PlayerWorkEvent.sendToServer(vehicle, start, reason or "", orderId)
    end
end

local function getLocalSessionOrder(session)
    local order = M.getRunningSelfServiceOrder(session.vehicle)
    -- Older local callers could confirm a session before its first snapshot.
    -- Network requests always supply an ID, even during synchronization.
    if order ~= nil and session.orderId == nil then session.orderId = order.id end
    if order ~= nil and order.id == session.orderId then
        return order
    end
    return nil
end

--- Client: the server started or ended the local player's work.
function M.onSessionState(vehicle, active, reason, progress, orderId)
    if active then
        -- The order may still be on hold until its next update arrives.
        local order = M.getRunningSelfServiceOrder(vehicle)
        orderId = orderId or (progress and progress.orderId) or (order and order.id)
        -- IDs increase per vehicle. Ignore a delayed start even if the
        -- current session has beaten its own vehicle snapshot to the client.
        local current = M.localSession or menuPausedSession
        if orderId ~= nil and ((order ~= nil and order.id > orderId)
            or (current and current.vehicle == vehicle and current.orderId and current.orderId > orderId)) then
            return
        end
        if progress then progress.receivedAt = g_time or 0 end
        M.localSession = {
            vehicle = vehicle,
            orderId = orderId,
            resumeProgress = progress,
            orderSyncElapsed = not vehicle.isServer and (order == nil or order.id ~= orderId) and 0 or nil
        }
        menuPausedSession = nil
        localCheckElapsed = 0
        localStopRequested = false
        return
    end
    if menuPausedSession ~= nil and menuPausedSession.vehicle == vehicle
        and menuPausedSession.orderId == orderId and reason ~= M.STOP_REASONS.MENU then
        menuPausedSession = nil
    end
    if M.localSession ~= nil and M.localSession.vehicle == vehicle then
        if orderId ~= nil and M.localSession.orderId ~= orderId then return end
        stopMiniGameWrenchSound()
        stopMiniGameExtractSound()
        M.localSession = nil
        miniGame = nil
        if ADS_Hud ~= nil then
            ADS_Hud.clearHandActivity()
        end
    end
    local text = M.getStopReasonText(reason, vehicle)
    if text ~= nil and ADS_Hud ~= nil then
        ADS_Hud.showNotification(string.format(g_i18n:getText("ads_self_repair_stopped"), text), 3000, nil, nil, "stopped")
    end
end

local function capitalizeFirst(text)
    if type(text) ~= "string" or text == "" then
        return text
    end
    if utf8Substr ~= nil and utf8Strlen ~= nil and utf8ToUpper ~= nil then
        local length = utf8Strlen(text)
        if length > 0 then
            return utf8ToUpper(utf8Substr(text, 0, 1)) .. utf8Substr(text, 1, length - 1)
        end
    end
    return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

local function getProcedureTitle(procedure)
    local helpers = ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.helpers or nil
    if helpers ~= nil and helpers.getProcedureOperationText ~= nil then
        return capitalizeFirst(helpers.getProcedureOperationText(procedure))
    end
    return capitalizeFirst(tostring(procedure.targetId or procedure.type or ""))
end

local function isGuiOpen()
    if g_gui == nil then
        return false
    end
    return (g_gui.getIsGuiVisible ~= nil and g_gui:getIsGuiVisible())
        or (g_gui.getIsDialogVisible ~= nil and g_gui:getIsDialogVisible()) or false
end

-- A window paused the work: when it closes, the work goes on by itself if
-- the player still may work; otherwise the order learns the real reason.
local function updateMenuPause(dt)
    local session = menuPausedSession
    if session == nil or isGuiOpen() then
        return
    end
    local vehicle = session.vehicle
    -- Both acknowledgements can precede the first vehicle update. Keep the
    -- remaining sync budget only while the snapshot is missing or older.
    -- Until the stop is acknowledged the active session owns this timer.
    if session.orderSyncElapsed ~= nil and session.orderId ~= nil and not vehicle.isDeleted then
        local snapshot = ADS_Maintenance.getWorkOrder(vehicle)
        if snapshot == nil or snapshot.id < session.orderId then
            if session ~= M.localSession then
                session.orderSyncElapsed = session.orderSyncElapsed + (dt or 0)
            end
            if session.orderSyncElapsed < ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.ORDER_SYNC_TIMEOUT_MS then
                return
            end
        end
    end
    menuPausedSession = nil
    if session.orderId == nil or getLocalSessionOrder(session) == nil then
        return
    end
    local reason = M.getStopReason(getLocalPlayer(), vehicle)
    if reason == nil then
        M.requestSession(vehicle, true)
    else
        M.requestSession(vehicle, false, reason)
    end
end

local function checkLocalStopReason(vehicle, dt)
    if localStopRequested then
        return
    end
    localCheckElapsed = localCheckElapsed + (dt or 0)
    if localCheckElapsed < CLIENT_CHECK_INTERVAL then
        return
    end
    localCheckElapsed = localCheckElapsed % CLIENT_CHECK_INTERVAL
    local reason = M.getStopReason(getLocalPlayer(), vehicle)
    if reason ~= nil then
        M.requestSession(vehicle, false, reason)
    end
end

--- Client, every frame (ADS_Main:update): watches the local player's work
--- and shows its progress.
function M.updateClient(dt)
    M.updateWorkSounds(dt)
    updateLocalFastenerTighten(dt)
    updateImpactWrenchAnimation(dt)
    updateDrainRatchet(dt)
    updateMenuPause(dt)
    local session = M.localSession
    if session == nil then
        stopMiniGameExtractSound()
        miniGame = nil
        return
    end
    -- Any open window (the self-service window, the map, the menu) pauses.
    if not localStopRequested and isGuiOpen() then
        localStopRequested = true
        menuPausedSession = session
        M.requestSession(session.vehicle, false, M.STOP_REASONS.MENU)
        return
    end
    local vehicle = session.vehicle
    local order = getLocalSessionOrder(session)
    if order == nil then
        -- The session acknowledgement can arrive before the first dirty update.
        if session.orderSyncElapsed ~= nil and not vehicle.isDeleted then
            session.orderSyncElapsed = session.orderSyncElapsed + (dt or 0)
            if session.orderSyncElapsed < ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.ORDER_SYNC_TIMEOUT_MS then
                checkLocalStopReason(vehicle, dt)
                return
            end
            if not localStopRequested then
                M.requestSession(vehicle, false, M.STOP_REASONS.ORDER)
            end
        end
        stopMiniGameExtractSound()
        M.localSession = nil
        miniGame = nil
        if ADS_Hud ~= nil then
            ADS_Hud.clearHandActivity()
        end
        return
    end
    session.orderSyncElapsed = nil
    local procedure = order.procedures[1]
    if procedure ~= nil and ADS_Hud ~= nil then
        local duration = math.max(tonumber(procedure.duration) or 0, 1)
        local remaining = math.max(tonumber(procedure.remainingTime) or duration, 0)
        ADS_Hud.setHandActivity(
            getProcedureTitle(procedure),
            math.min(math.max(1 - remaining / duration, 0), 1),
            WORK_ICON
        )
    end
    if not localStopRequested and order.hold == nil and M.isMiniGameProcedure(procedure)
        and procedure.autoDismantle ~= true then
        updateMiniGame(vehicle, order, procedure, dt)
    else
        stopMiniGameExtractSound()
        miniGame = nil
    end
    checkLocalStopReason(vehicle, dt)
end

-- ----------------------------------------------------------
--                   IN-WORLD BOLT DISMANTLE
-- ----------------------------------------------------------

M.MINIGAME_QUALITY = {
    PERFECT = 1,
    DROPPED = 2,
    EXTRACTED = 3
}

local DEFAULT_MINIGAME_CONFIG = {
    ENABLED = true,
    MIN_BOLTS = 6,
    MAX_BOLTS = 12,
    MIN_HIT_INTERVAL_MS = 200,
    UNBOLT_FILL_MS = 1270,
    UNBOLT_DECAY_MS = 280,
    GREEN_ZONE_MIN = 0.65,
    GREEN_ZONE_MAX = 0.85,
    GREEN_ZONE_MIN_SCALE = 1 / 3,
    SEAT_RING_DURATION_MS = 2500,
    SEAT_START_DIAM = 0.322,
    SEAT_END_DIAM = 0.064,
    SEAT_TARGET_INNER_DIAM = 0.121,
    SEAT_TARGET_OUTER_DIAM = 0.147,
    SEAT_MISS_GROWTH = 1.20,
    SEAT_MAX_MISS_STEPS = 7,
    INSTALL_GREEN_START_CENTER = 0.62,
    INSTALL_GREEN_END_CENTER = 0.86,
    DROP_PENALTY_MS = 5000,
    REPAIR_TOTAL_NODES = 6,
    REPAIR_MIN_FAULTS = 2,
    REPAIR_MAX_FAULTS = 4,
    REPAIR_INSPECT_MS = 380,
    REPAIR_HOLD_TARGET_MS = 1800,
    REPAIR_HOLD_DECAY_RATE = 0.25,
    REPAIR_RISE_SPEED = 0.88,
    REPAIR_FALL_SPEED = 0.62,
    REPAIR_ZONE_WIDTH = 0.25,
    REPAIR_ZONE_FINAL_WIDTH = 0.10,
    REPAIR_ZONE_DRIFT_AMP = 0.07,
    REPAIR_ZONE_DRIFT_HZ = 0.42,
    REPAIR_RED_THRESHOLD = 0.84,
    REPAIR_RED_LIMIT_MS = 0,
    REPAIR_OVERHEAT_MS = 2600
}

function M.getMiniGameConfig()
    local cfg = ADS_Config ~= nil and ADS_Config.MAINTENANCE ~= nil
        and ADS_Config.MAINTENANCE.PLAYER_WORKSHOP ~= nil
        and ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.MINIGAME or nil
    return cfg or DEFAULT_MINIGAME_CONFIG
end

function M.isHandWorkProcedure(procedure)
    if procedure == nil or ADS_Maintenance == nil or ADS_Maintenance.PROCEDURE_TYPES == nil then
        return false
    end
    local types = ADS_Maintenance.PROCEDURE_TYPES
    return procedure.type == types.DISMANTLE_COMPONENT
        or procedure.type == types.INSTALL_COMPONENT
        or procedure.type == types.REPAIR_COMPONENT
end

function M.isMiniGameProcedure(procedure)
    return M.isHandWorkProcedure(procedure) and M.getMiniGameConfig().ENABLED ~= false
end

function M.isManualDismantleLocked(ctx, procedure, options)
    if type(options) == "table" and options.ignoreSchedule == true then
        return false
    end
    if not M.isSelfService(ctx) or not M.isMiniGameProcedure(procedure) then
        return false
    end
    return procedure.autoDismantle ~= true
end

function M.getMiniGameBoltCount(procedure)
    local cfg = M.getMiniGameConfig()
    local isRepair = procedure ~= nil and ADS_Maintenance ~= nil and ADS_Maintenance.PROCEDURE_TYPES ~= nil
        and procedure.type == ADS_Maintenance.PROCEDURE_TYPES.REPAIR_COMPONENT
    local definition = procedure ~= nil and ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
        and ADS_Components.getComponentDefinition(procedure.targetId) or nil
    if isRepair then
        local minFaults = math.max(tonumber(cfg.REPAIR_MIN_FAULTS) or 2, 1)
        local totalNodes = math.max(tonumber(cfg.REPAIR_TOTAL_NODES) or 6, minFaults)
        local maxFaults = math.clamp(tonumber(cfg.REPAIR_MAX_FAULTS) or 4, minFaults, totalNodes)
        local lhTable = definition ~= nil and definition.workshop ~= nil and definition.workshop.laborHours or nil
        local laborHours = lhTable ~= nil and (tonumber(lhTable.repair) or tonumber(lhTable.replacement)) or 1.0
        local faults
        if laborHours <= 0.6 then
            faults = 2
        elseif laborHours <= 1.2 then
            faults = 3
        else
            faults = 4
        end
        return math.clamp(faults, minFaults, maxFaults)
    end
    local minBolts = math.max(tonumber(cfg.MIN_BOLTS) or 6, 1)
    local maxBolts = math.max(tonumber(cfg.MAX_BOLTS) or 12, minBolts)
    local laborHours = definition ~= nil and definition.workshop ~= nil
        and definition.workshop.laborHours ~= nil and tonumber(definition.workshop.laborHours.replacement) or 1.0
    local count
    if laborHours <= 0.6 then
        count = 6
    elseif laborHours <= 1.2 then
        count = 8
    elseif laborHours <= 2.2 then
        count = 10
    else
        count = 12
    end
    return math.clamp(count, minBolts, maxBolts)
end

local function playMiniGameSound(soundId)
    if ADS_Audio ~= nil and ADS_Audio.play ~= nil then
        ADS_Audio.play(nil, soundId)
    end
end

local function circularBoltDistance(a, b, count)
    local d = math.abs(a - b)
    return math.min(d, count - d)
end

local function buildCrossOrder(count)
    if count <= 1 then return {1} end
    local order = {1}
    local used = {[1] = true}
    while #order < count do
        local last = order[#order]
        local opp = ((last - 1 + math.floor(count / 2)) % count) + 1
        local pick = nil
        if not used[opp] then
            pick = opp
        else
            local bestMin, bestLast = -1, -1
            for cand = 1, count do
                if not used[cand] then
                    local minD = count
                    for _, prev in ipairs(order) do
                        minD = math.min(minD, circularBoltDistance(cand, prev, count))
                    end
                    local lastD = circularBoltDistance(cand, last, count)
                    if minD > bestMin or (minD == bestMin and lastD > bestLast) then
                        bestMin, bestLast, pick = minD, lastD, cand
                    end
                end
            end
        end
        used[pick] = true
        order[#order + 1] = pick
    end
    return order
end

local function resolveNextCrossBolt(bolts, crossOrder)
    if bolts == nil or crossOrder == nil then return nil end
    for _, idx in ipairs(crossOrder) do
        local b = bolts[idx]
        if b ~= nil and b.status == "pending" then
            return idx
        end
    end
    return nil
end

local function applyBoltGreenZones(state)
    if state == nil or state.bolts == nil or state.mode == "repair" then return end
    local cfg = M.getMiniGameConfig()
    local totalCount = #state.bolts
    local minScale = math.clamp(tonumber(cfg.GREEN_ZONE_MIN_SCALE) or (1 / 3), 0.1, 1.0)
    local t = totalCount > 1 and math.clamp(state.doneCount / (totalCount - 1), 0, 1) or 0
    local scale = 1 - (1 - minScale) * t
    if state.mode == "install" then
        local startCenter = math.clamp(tonumber(cfg.INSTALL_GREEN_START_CENTER) or 0.62, 0.35, 0.80)
        local endCenter = math.clamp(tonumber(cfg.INSTALL_GREEN_END_CENTER) or 0.86, startCenter, 0.92)
        local targetCenter = startCenter + (endCenter - startCenter) * t
        for _, b in ipairs(state.bolts) do
            local baseWidth = math.max(b.baseGreenMax - b.baseGreenMin, 0.04)
            local halfW = baseWidth * scale * 0.5
            b.greenMin = math.clamp(targetCenter - halfW, 0.25, 0.90)
            b.greenMax = math.clamp(targetCenter + halfW, b.greenMin + 0.02, 0.95)
        end
        return
    end
    for _, b in ipairs(state.bolts) do
        local baseCenter = (b.baseGreenMin + b.baseGreenMax) * 0.5
        local baseWidth = math.max(b.baseGreenMax - b.baseGreenMin, 0.04)
        local halfW = baseWidth * scale * 0.5
        b.greenMin = math.clamp(baseCenter - halfW, 0.20, 0.90)
        b.greenMax = math.clamp(baseCenter + halfW, b.greenMin + 0.02, 0.96)
    end
end

local function createMiniGameState(vehicle, order, procedure, confirmedHits)
    local cfg = M.getMiniGameConfig()
    local boltCount = M.getMiniGameBoltCount(procedure)
    local alreadyDone = math.min(math.max(math.floor(tonumber(procedure.miniGameHits) or 0), confirmedHits or 0), boltCount)
    local types = ADS_Maintenance ~= nil and ADS_Maintenance.PROCEDURE_TYPES or nil
    local isInstall = types ~= nil and procedure.type == types.INSTALL_COMPONENT
    local isRepair = types ~= nil and procedure.type == types.REPAIR_COMPONENT
    local mode = isRepair and "repair" or (isInstall and "install" or "dismantle")
    if isRepair then
        local totalNodes = math.max(tonumber(cfg.REPAIR_TOTAL_NODES) or 6, boltCount)
        local orderIdx = {}
        for i = 1, totalNodes do orderIdx[i] = i end
        for i = totalNodes, 2, -1 do
            local j = math.random(i)
            orderIdx[i], orderIdx[j] = orderIdx[j], orderIdx[i]
        end
        local faultySet = {}
        local doneFaultSet = {}
        for k = 1, boltCount do
            local idx = orderIdx[k]
            faultySet[idx] = true
            if k <= alreadyDone then
                doneFaultSet[idx] = true
            end
        end
        local nodes = {}
        for i = 1, totalNodes do
            local isFaulty = faultySet[i] == true
            local isDone = doneFaultSet[i] == true
            nodes[i] = {
                index = i,
                faulty = isFaulty,
                inspected = isDone,
                inspecting = false,
                inspectProgress = isDone and 1 or 0,
                holdProgress = isDone and 1 or 0,
                status = isDone and "removed" or (isFaulty and "pending" or "ok"),
                failed = false,
                angle = 0,
                baseCenter = 0.46 + ((i % 3) - 1) * 0.06,
                driftPhase = (i - 1) * 1.1
            }
        end
        return {
            vehicle = vehicle,
            orderId = order.id,
            procedureId = procedure.id,
            componentId = procedure.targetId,
            mode = mode,
            phase = "repair",
            seatState = "done",
            seatElapsedMs = 0,
            seatRingDiam = 0,
            seatMissCount = 0,
            seatAimed = false,
            crossOrder = nil,
            nextBoltIndex = nil,
            bolts = nodes,
            aimedIndex = nil,
            adjustIndex = nil,
            holdingIndex = nil,
            holding = false,
            gauge = 0,
            repairElapsedMs = 0,
            repairRedMs = 0,
            doneCount = alreadyDone,
            totalCount = boltCount,
            repairRedThreshold = math.clamp(tonumber(cfg.REPAIR_RED_THRESHOLD) or 0.84, 0.65, 0.98),
            penaltyMs = 0,
            extractingBoltIndex = nil,
            feedbackKey = nil,
            feedbackKind = nil,
            feedbackBoltIndex = nil,
            feedbackMs = 0
        }
    end
    local crossOrder = isInstall and buildCrossOrder(boltCount) or nil
    local removedSet = {}
    if crossOrder ~= nil then
        for k = 1, alreadyDone do
            removedSet[crossOrder[k]] = true
        end
    else
        for k = 1, alreadyDone do
            removedSet[k] = true
        end
    end
    local greenMin = math.clamp(tonumber(cfg.GREEN_ZONE_MIN) or 0.65, 0.30, 0.85)
    local greenMax = math.clamp(tonumber(cfg.GREEN_ZONE_MAX) or 0.85, greenMin + 0.08, 0.95)
    local bolts = {}
    for i = 1, boltCount do
        local shift = ((i % 3) - 1) * 0.02
        local bMin = math.clamp(greenMin + shift, 0.30, 0.85)
        local bMax = math.clamp(greenMax + shift, bMin + 0.08, 0.96)
        bolts[i] = {
            index = i,
            status = removedSet[i] and "removed" or "pending",
            failed = false,
            angle = 0,
            baseGreenMin = bMin,
            baseGreenMax = bMax,
            greenMin = bMin,
            greenMax = bMax,
            speedScale = i % 2 == 0 and 1.05 or 0.95
        }
    end
    local phase = (isInstall and alreadyDone == 0) and "seat" or "bolts"
    local seatStartD = tonumber(cfg.SEAT_START_DIAM) or 0.322
    local state = {
        vehicle = vehicle,
        orderId = order.id,
        procedureId = procedure.id,
        componentId = procedure.targetId,
        mode = mode,
        phase = phase,
        seatState = phase == "seat" and "ready" or "done",
        seatElapsedMs = 0,
        seatRingDiam = seatStartD,
        seatMissCount = 0,
        seatAimed = false,
        crossOrder = crossOrder,
        nextBoltIndex = crossOrder ~= nil and resolveNextCrossBolt(bolts, crossOrder) or nil,
        doneCount = alreadyDone,
        totalCount = boltCount,
        bolts = bolts,
        aimedIndex = nil,
        holdingIndex = nil,
        holding = false,
        gauge = 0,
        penaltyMs = 0,
        extractingBoltIndex = nil,
        feedbackKey = nil,
        feedbackKind = nil,
        feedbackBoltIndex = nil,
        feedbackMs = 0
    }
    applyBoltGreenZones(state)
    return state
end

local function restoreMiniGamePenalty(state, progress)
    if state.doneCount > progress.hits then return end
    local elapsed = progress.receivedAt and math.max((g_time or 0) - progress.receivedAt, 0) or 0
    state.penaltyMs = math.max(progress.penaltyMs - elapsed, 0)
    if state.mode == "install" and progress.penaltyMs > 0 then
        -- Over-torque is only possible after seating the part.
        state.phase, state.seatState = "bolts", "done"
    elseif state.mode == "dismantle" and progress.pendingExtract then
        -- A fresh session reconstructs the layout from the count. During
        -- the same session keep the exact bolt whose extraction was early.
        local index = state.droppedIndex
        if index == nil or state.bolts[index].status ~= "pending" then
            index = nil
            for i, bolt in ipairs(state.bolts) do
                if bolt.status == "pending" then index = i break end
            end
        end
        if index ~= nil then
            state.extractingBoltIndex = index
            state.bolts[index].failed = true
        end
    end
end

local function ensureMiniGameState(vehicle, order, procedure)
    -- A session acknowledgement can beat the current order snapshot. Catch
    -- up when it arrives, but keep local attempts awaiting confirmation.
    if miniGame == nil or miniGame.vehicle ~= vehicle or miniGame.orderId ~= order.id
        or miniGame.procedureId ~= procedure.id
        or (miniGame.doneCount < miniGame.totalCount and (procedure.miniGameHits or 0) > miniGame.doneCount) then
        local resume = M.localSession and M.localSession.resumeProgress
        if resume and resume.orderId == order.id and resume.procedureId == procedure.id then
            miniGame = createMiniGameState(vehicle, order, procedure, resume.hits)
            restoreMiniGamePenalty(miniGame, resume)
            M.localSession.resumeProgress = nil
        else
            miniGame = createMiniGameState(vehicle, order, procedure)
        end
    end
end

local function setMiniGameFeedback(state, key, kind, boltIndex)
    if state == nil then return end
    state.feedbackKey = key
    state.feedbackKind = kind
    state.feedbackBoltIndex = boltIndex
    state.feedbackMs = 1200
end

local SOUND_MINIGAME_FAIL = "player.repairGame.boltFail"
local SOUND_MINIGAME_SUCCESS = "player.repairGame.boltUnscrewSuccess"
local SOUND_MINIGAME_TIGHTENED = "player.repairGame.boltTightenSuccess"
local SOUND_MINIGAME_INSTALL_FAIL = "player.repairGame.partSeatFail"
local SOUND_MINIGAME_INSTALL_SUCCESS = "player.repairGame.partSeatSuccess"

local function computeRepairZone(cfg, node, elapsedMs, doneCount, faultCount)
    local initialWidth = math.clamp(tonumber(cfg.REPAIR_ZONE_WIDTH)
        or DEFAULT_MINIGAME_CONFIG.REPAIR_ZONE_WIDTH, 0.10, 0.45)
    local finalWidth = math.clamp(tonumber(cfg.REPAIR_ZONE_FINAL_WIDTH)
        or DEFAULT_MINIGAME_CONFIG.REPAIR_ZONE_FINAL_WIDTH, 0.10, initialWidth)
    local progress = doneCount / math.max(faultCount - 1, 1)
    local width = initialWidth * (finalWidth / initialWidth) ^ progress
    local amp = tonumber(cfg.REPAIR_ZONE_DRIFT_AMP) or 0.07
    local hz = tonumber(cfg.REPAIR_ZONE_DRIFT_HZ) or 0.42
    local center = (node.baseCenter or 0.46) + math.sin((elapsedMs or 0) / 1000 * 2 * math.pi * hz + (node.driftPhase or 0)) * amp
    local redThreshold = math.clamp(tonumber(cfg.REPAIR_RED_THRESHOLD) or 0.84, 0.65, 0.98)
    local zMin = math.clamp(center - width * 0.5, 0.14, redThreshold - width - 0.04)
    local zMax = math.min(zMin + width, redThreshold - 0.02)
    return zMin, zMax, redThreshold
end

local function triggerRepairSlip(state, nodeIdx)
    local cfg = M.getMiniGameConfig()
    stopMiniGameWrenchSound()
    playMiniGameSound(SOUND_MINIGAME_FAIL)
    local node = nodeIdx ~= nil and state.bolts[nodeIdx] or nil
    if node ~= nil then
        node.failed = true
        node.holdProgress = 0
    end
    state.extractingBoltIndex = nil
    state.holding = false
    state.holdingIndex = nil
    state.adjustIndex = nil
    state.gauge = 0
    state.repairRedMs = 0
    state.penaltyMs = math.max(tonumber(cfg.REPAIR_OVERHEAT_MS) or 2600, 500)
    setMiniGameFeedback(state, "ads_minigame_feedback_repair_slip", "bad", nodeIdx)
    M.sendMiniGameStep(state.vehicle, M.MINIGAME_QUALITY.DROPPED)
end

local function triggerDroppedBolt(state, boltIndex)
    local cfg = M.getMiniGameConfig()
    stopMiniGameWrenchSound()
    playMiniGameSound(SOUND_MINIGAME_FAIL)
    local failedIdx = boltIndex or state.holdingIndex
    local failedBolt = failedIdx ~= nil and state.bolts[failedIdx] or nil
    if failedBolt ~= nil then
        failedBolt.failed = true
    end
    state.extractingBoltIndex = failedIdx
    state.droppedIndex = failedIdx
    state.holding = false
    state.holdingIndex = nil
    state.gauge = 0
    state.penaltyMs = math.max(tonumber(cfg.DROP_PENALTY_MS) or 5000, 500)
    local fbKey = state.mode == "install" and "ads_minigame_feedback_overtorque" or "ads_minigame_feedback_dropped"
    setMiniGameFeedback(state, fbKey, "bad", failedIdx)
    M.sendMiniGameStep(state.vehicle, M.MINIGAME_QUALITY.DROPPED)
end

local function resolveSessionWorkerUserId(connection)
    local mission = g_currentMission
    local userId = mission ~= nil and mission.playerUserId or 0
    if connection ~= nil and mission ~= nil and mission.userManager ~= nil
        and mission.userManager.getUserIdByConnection ~= nil then
        userId = mission.userManager:getUserIdByConnection(connection)
    end
    return userId
end

function M.onAutoDismantleState(vehicle, enabled)
    if enabled and M.localSession ~= nil and M.localSession.vehicle == vehicle then
        stopMiniGameWrenchSound()
        stopMiniGameExtractSound()
        miniGame = nil
    end
end

function M.onAutoDismantleRequest(vehicle, enabled, connection)
    if vehicle == nil or not vehicle.isServer or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return false, "invalidVehicle"
    end
    local order = M.getRunningSelfServiceOrder(vehicle)
    local procedure = order ~= nil and order.procedures ~= nil and order.procedures[1] or nil
    if order == nil or procedure == nil or not M.isMiniGameProcedure(procedure) then
        return false, "noActiveMiniGame"
    end
    local session = sessions[vehicle]
    if session == nil or session.userId ~= resolveSessionWorkerUserId(connection) then
        return false, "wrongWorker"
    end
    procedure.autoDismantle = enabled == true
    procedure.miniGamePenaltyUntil = nil
    procedure.miniGamePendingExtract = nil
    if procedure.autoDismantle then
        local duration = math.max(tonumber(procedure.duration) or 0, 1)
        local currentRemaining = math.max(tonumber(procedure.remainingTime) or duration, 0)
        local refunded = math.max(duration - currentRemaining, 0)
        procedure.remainingTime = duration
        procedure.miniGameHits = 0
        procedure.miniGameLastHitAt = nil
        if refunded > 0 then
            local spec = ADS_Maintenance.getVehicleSpec(vehicle)
            spec.maintenanceTimer = (tonumber(spec.maintenanceTimer) or 0) + refunded
            spec.pendingProgressElapsedTime = math.max(
                (tonumber(spec.pendingProgressElapsedTime) or 0) - refunded,
                0
            )
        end
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.raiseDirty ~= nil then
        ADS_Maintenance.raiseDirty(vehicle)
    end
    -- Remote workers get the mode with the procedure in the maintenance
    -- update. A separate vehicle-wide acknowledgement can outlive that step.
    if connection == nil then
        M.onAutoDismantleState(vehicle, procedure.autoDismantle)
    end
    return true
end

function M.requestAutoDismantle(vehicle, enabled)
    if vehicle == nil then return end
    if g_server ~= nil then
        M.onAutoDismantleRequest(vehicle, enabled == true, nil)
    elseif ADS_PlayerWorkEvent ~= nil and ADS_PlayerWorkEvent.sendAutoDismantle ~= nil then
        ADS_PlayerWorkEvent.sendAutoDismantle(vehicle, enabled == true)
    end
end

function M.onMiniGameStep(vehicle, quality, connection, request)
    if vehicle == nil or not vehicle.isServer or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return false, "invalidVehicle"
    end
    local order = M.getRunningSelfServiceOrder(vehicle)
    local procedure = order ~= nil and order.procedures ~= nil and order.procedures[1] or nil
    if order == nil or procedure == nil or not M.isMiniGameProcedure(procedure)
        or procedure.autoDismantle == true then
        return false, "noActiveMiniGame"
    end
    local session = sessions[vehicle]
    if session == nil or session.userId ~= resolveSessionWorkerUserId(connection) then
        return false, "wrongWorker"
    end

    if request ~= nil then
        if request.orderId ~= order.id or request.procedureId ~= procedure.id then
            return false, "staleProcedure"
        end
        -- Later predictions made on top of a refused hit cannot advance
        -- the next bolt while the correction is in flight.
        if request.hits ~= (procedure.miniGameHits or 0) then
            return false, "staleProgress"
        end
    end

    local cfg = M.getMiniGameConfig()
    local now = g_time or 0
    if quality == M.MINIGAME_QUALITY.DROPPED then
        if procedure.miniGamePenaltyUntil ~= nil and now < procedure.miniGamePenaltyUntil then
            return false, "penaltyActive"
        end
        local types = ADS_Maintenance ~= nil and ADS_Maintenance.PROCEDURE_TYPES or nil
        local isInstall = types ~= nil and procedure.type == types.INSTALL_COMPONENT
        local isRepair = types ~= nil and procedure.type == types.REPAIR_COMPONENT
        local penaltyDur = isRepair and (tonumber(cfg.REPAIR_OVERHEAT_MS) or 2600) or (tonumber(cfg.DROP_PENALTY_MS) or 5000)
        procedure.miniGamePenaltyUntil = now + math.max(penaltyDur, 500)
        procedure.miniGamePendingExtract = not (isInstall or isRepair)
        return true, 0
    elseif quality == M.MINIGAME_QUALITY.EXTRACTED then
        if procedure.miniGamePendingExtract ~= true then
            return false, "noPendingExtract"
        end
        if now < (procedure.miniGamePenaltyUntil or 0) - 200 then
            return false, "penaltyActive"
        end
        procedure.miniGamePendingExtract = false
        procedure.miniGamePenaltyUntil = nil
    else
        if procedure.miniGamePenaltyUntil ~= nil and now < procedure.miniGamePenaltyUntil then
            return false, "penaltyActive"
        end
        if quality ~= M.MINIGAME_QUALITY.PERFECT then
            return false, "invalidQuality"
        end
    end

    local boltCount = M.getMiniGameBoltCount(procedure)
    local hits = math.floor(tonumber(procedure.miniGameHits) or 0)
    if hits >= boltCount then
        return false, "limitReached"
    end
    if quality == M.MINIGAME_QUALITY.PERFECT then
        local minInterval = math.max(tonumber(cfg.MIN_HIT_INTERVAL_MS) or 200, 0)
        if procedure.miniGameLastHitAt ~= nil and (now - procedure.miniGameLastHitAt) < minInterval then
            return false, "rateLimited"
        end
    end
    procedure.miniGameHits = hits + 1
    procedure.miniGameLastHitAt = now

    local duration = math.max(tonumber(procedure.duration) or 0, 1)
    local remaining = math.max(tonumber(procedure.remainingTime) or 0, 0)
    local stepTime = (hits + 1 >= boltCount) and remaining or math.min(duration / boltCount, remaining)
    if stepTime > 0 then
        procedure.remainingTime = math.max(remaining - stepTime, 0)
        local spec = ADS_Maintenance.getVehicleSpec(vehicle)
        spec.maintenanceTimer = math.max((tonumber(spec.maintenanceTimer) or 0) - stepTime, 0)
        spec.pendingProgressElapsedTime = math.min(
            (tonumber(spec.pendingProgressElapsedTime) or 0) + stepTime,
            tonumber(spec.pendingProgressTotalTime) or 0
        )
    end
    if ADS_Maintenance.raiseDirty ~= nil then
        ADS_Maintenance.raiseDirty(vehicle)
    end
    return true, stepTime
end

-- Keep the existing layout, inspections and seat. The server counts work
-- units, so remember the local completion order even for unordered bolts.
function M.onMiniGameRejection(vehicle, progress)
    local state = miniGame
    if state == nil or state.vehicle ~= vehicle or state.orderId ~= progress.orderId
        or state.procedureId ~= progress.procedureId or state.firstStepId == nil
        or progress.stepId < state.firstStepId or progress.stepId > state.lastStepId then
        return
    end
    local order = M.getRunningSelfServiceOrder(vehicle)
    local procedure = order and order.procedures[1]
    if not procedure or order.id ~= state.orderId or procedure.id ~= state.procedureId
        or procedure.autoDismantle or localStopRequested then return end

    -- Invalidate replies to the whole speculative chain, including ones
    -- arriving after a retry. A newer order snapshot wins over this reply.
    state.firstStepId = nil
    local hits = math.max(progress.hits, procedure.miniGameHits or 0)
    stopMiniGameWrenchSound()
    stopMiniGameExtractSound()
    if hits > state.doneCount then
        miniGame = createMiniGameState(vehicle, order, procedure, hits)
        restoreMiniGamePenalty(miniGame, progress)
        return
    end
    for _, bolt in ipairs(state.bolts) do
        if bolt.completedAt ~= nil and bolt.completedAt > hits then
            bolt.completedAt, bolt.status, bolt.angle = nil, "pending", 0
            if state.mode == "repair" then bolt.holdProgress = 0 end
        end
        bolt.failed = false
    end
    state.doneCount = hits
    state.holding, state.holdingIndex, state.adjustIndex = false, nil, nil
    state.gauge, state.repairRedMs, state.extractingBoltIndex = 0, 0, nil
    state.feedbackKey, state.feedbackKind, state.feedbackBoltIndex, state.feedbackMs = nil, nil, nil, 0
    state.penaltyMs = 0
    restoreMiniGamePenalty(state, progress)
    applyBoltGreenZones(state)
    state.nextBoltIndex = resolveNextCrossBolt(state.bolts, state.crossOrder)
end

function M.receiveMiniGameStep(vehicle, quality, request, connection)
    if request == nil or request.stepId <= 0 then return end
    local accepted, reason = M.onMiniGameStep(vehicle, quality, connection, request)
    if accepted or reason == "wrongWorker" or reason == "invalidVehicle"
        or reason == "noActiveMiniGame" or reason == "staleProcedure" then return end

    local order = M.getRunningSelfServiceOrder(vehicle)
    local progress = miniGameProgress(order, order.procedures[1], request.stepId)
    if connection == nil then
        M.onMiniGameRejection(vehicle, progress)
    else
        connection:sendEvent(ADS_PlayerWorkEvent.newMiniGameRejection(vehicle, progress))
    end
end

function M.sendMiniGameStep(vehicle, quality, completedIndex)
    local state = miniGame
    if state == nil or state.vehicle ~= vehicle then return end
    nextMiniGameStepId = nextMiniGameStepId + 1
    state.firstStepId = state.firstStepId or nextMiniGameStepId
    state.lastStepId = nextMiniGameStepId
    if completedIndex ~= nil then
        state.bolts[completedIndex].completedAt = state.doneCount
    end
    local request = {
        orderId = state.orderId, procedureId = state.procedureId, stepId = nextMiniGameStepId,
        hits = state.doneCount - (completedIndex ~= nil and 1 or 0)
    }
    if g_server ~= nil then
        M.receiveMiniGameStep(vehicle, quality, request, nil)
    elseif ADS_PlayerWorkEvent ~= nil and ADS_PlayerWorkEvent.sendMiniGameStep ~= nil then
        ADS_PlayerWorkEvent.sendMiniGameStep(vehicle, quality, request)
    end
end

local function getActiveMiniGameOrder()
    local session = M.localSession
    if session == nil or localStopRequested or isGuiOpen() then
        return nil
    end
    local order = getLocalSessionOrder(session)
    if order == nil or order.hold ~= nil then
        return nil
    end
    local procedure = order.procedures ~= nil and order.procedures[1] or nil
    if M.isMiniGameProcedure(procedure) and procedure.autoDismantle ~= true then
        return order
    end
    return nil
end

function M.isMiniGameActive()
    return getActiveMiniGameOrder() ~= nil
end

local function getSeatTargetBounds(cfg, missCount)
    local baseInner = tonumber(cfg.SEAT_TARGET_INNER_DIAM) or 0.121
    local baseOuter = tonumber(cfg.SEAT_TARGET_OUTER_DIAM) or 0.147
    local baseWidth = math.max(baseOuter - baseInner, 0.005)
    local center = (baseInner + baseOuter) * 0.5
    local growth = tonumber(cfg.SEAT_MISS_GROWTH) or 1.20
    local maxSteps = math.max(0, math.floor(tonumber(cfg.SEAT_MAX_MISS_STEPS) or 7))
    local step = math.clamp(math.floor(tonumber(missCount) or 0), 0, maxSteps)
    local width = baseWidth * (growth ^ step)
    return center - width * 0.5, center + width * 0.5, step
end

local function computeSeatRingDiam(cfg, elapsedMs)
    local duration = math.max(tonumber(cfg.SEAT_RING_DURATION_MS) or 2500, 300)
    local u = math.clamp((elapsedMs or 0) / duration, 0, 1)
    local travel = 0.10 * u + 0.90 * (u ^ 2.5)
    local startD = tonumber(cfg.SEAT_START_DIAM) or 0.322
    local endD = tonumber(cfg.SEAT_END_DIAM) or 0.064
    return startD - (startD - endD) * travel, u
end

local function triggerSeatMiss(state)
    local cfg = M.getMiniGameConfig()
    state.seatState = "ready"
    state.seatElapsedMs = 0
    state.seatRingDiam = tonumber(cfg.SEAT_START_DIAM) or 0.322
    state.seatMissCount = (tonumber(state.seatMissCount) or 0) + 1
    playMiniGameSound(SOUND_MINIGAME_INSTALL_FAIL)
    setMiniGameFeedback(state, "ads_minigame_feedback_seat_miss", "bad", nil)
end

function M.setMiniGameSeatAimed(aimed)
    if miniGame == nil then
        return
    end
    miniGame.seatAimed = aimed == true
end

function M.setMiniGameAimedBolt(index)
    if miniGame == nil then
        return
    end
    if miniGame.phase == "seat" or miniGame.penaltyMs > 0 then
        miniGame.aimedIndex = nil
        return
    end
    if miniGame.mode == "repair" then
        if index ~= nil then
            local node = miniGame.bolts[index]
            if node == nil or (node.inspected and (not node.faulty or node.status ~= "pending")) then
                index = nil
            end
        end
        miniGame.aimedIndex = index
        if miniGame.holding and miniGame.holdingIndex ~= index then
            miniGame.holding = false
            miniGame.holdingIndex = nil
            miniGame.repairRedMs = 0
            stopMiniGameWrenchSound()
        end
        return
    end
    if miniGame.mode == "install" and index ~= nil and index ~= miniGame.nextBoltIndex then
        index = nil
    end
    miniGame.aimedIndex = index
    if miniGame.holding and miniGame.holdingIndex ~= index then
        miniGame.holding = false
        miniGame.holdingIndex = nil
        stopMiniGameWrenchSound()
    end
end

function M.onMiniGameInput(pressed)
    local order = getActiveMiniGameOrder()
    if order == nil then
        return false
    end
    ensureMiniGameState(M.localSession.vehicle, order, order.procedures[1])
    if miniGame.phase == "seat" then
        if not pressed then
            return true
        end
        if miniGame.seatState == "ready" then
            if miniGame.seatAimed then
                local cfg = M.getMiniGameConfig()
                miniGame.seatState = "active"
                miniGame.seatElapsedMs = 0
                miniGame.seatRingDiam = tonumber(cfg.SEAT_START_DIAM) or 0.322
                playMiniGameSound("ui.radial.select")
            end
        elseif miniGame.seatState == "active" then
            local cfg = M.getMiniGameConfig()
            local diam = tonumber(miniGame.seatRingDiam) or 0
            local innerD, outerD = getSeatTargetBounds(cfg, miniGame.seatMissCount)
            if diam >= innerD and diam <= outerD then
                miniGame.seatState = "done"
                miniGame.seatAimed = false
                miniGame.phase = "bolts"
                playMiniGameSound(SOUND_MINIGAME_INSTALL_SUCCESS)
                setMiniGameFeedback(miniGame, "ads_minigame_feedback_seated", "perfect", nil)
            else
                triggerSeatMiss(miniGame)
            end
        end
        return true
    end
    if miniGame.penaltyMs > 0 or miniGame.extractingBoltIndex ~= nil then
        return true
    end
    if miniGame.mode == "repair" then
        if pressed then
            local idx = miniGame.aimedIndex
            local node = idx ~= nil and miniGame.bolts[idx] or nil
            if node ~= nil and not node.inspected then
                if not node.inspecting then
                    node.inspecting = true
                    playMiniGameSound("ui.radial.select")
                end
            elseif node ~= nil and node.inspected and node.faulty == true and node.status == "pending" then
                miniGame.holding = true
                miniGame.holdingIndex = idx
                miniGame.adjustIndex = idx
            end
        else
            miniGame.holding = false
            miniGame.holdingIndex = nil
            stopMiniGameWrenchSound()
        end
        return true
    end
    if pressed then
        local idx = miniGame.aimedIndex
        if miniGame.mode == "install" and idx ~= miniGame.nextBoltIndex then
            idx = nil
        end
        local bolt = idx ~= nil and miniGame.bolts[idx] or nil
        if bolt ~= nil and bolt.status == "pending" then
            miniGame.holding = true
            miniGame.holdingIndex = idx
            miniGame.gauge = 0
        end
        return true
    end
    if not miniGame.holding then
        return true
    end
    local idx = miniGame.holdingIndex
    local bolt = idx ~= nil and miniGame.bolts[idx] or nil
    miniGame.holding = false
    miniGame.holdingIndex = nil
    stopMiniGameWrenchSound()
    if bolt == nil or bolt.status ~= "pending" then
        miniGame.gauge = 0
        return true
    end
    local g = miniGame.gauge
    if g >= bolt.greenMin and g <= bolt.greenMax then
        bolt.status = "removed"
        miniGame.doneCount = miniGame.doneCount + 1
        bolt.failed = false
        miniGame.gauge = 0
        applyBoltGreenZones(miniGame)
        if miniGame.crossOrder ~= nil then
            miniGame.nextBoltIndex = resolveNextCrossBolt(miniGame.bolts, miniGame.crossOrder)
        end
        playMiniGameSound(miniGame.mode == "install" and SOUND_MINIGAME_TIGHTENED or SOUND_MINIGAME_SUCCESS)
        local fbKey = miniGame.mode == "install" and "ads_minigame_feedback_perfect" or "ads_minigame_feedback_loose"
        setMiniGameFeedback(miniGame, fbKey, "perfect", idx)
        M.sendMiniGameStep(miniGame.vehicle, M.MINIGAME_QUALITY.PERFECT, idx)
    elseif g > bolt.greenMax then
        triggerDroppedBolt(miniGame, idx)
    end
    return true
end

updateMiniGame = function(vehicle, order, procedure, dt)
    ensureMiniGameState(vehicle, order, procedure)
    dt = math.max(tonumber(dt) or 0, 0)
    local cfg = M.getMiniGameConfig()
    if miniGame.feedbackMs > 0 then
        miniGame.feedbackMs = math.max(miniGame.feedbackMs - dt, 0)
        if miniGame.feedbackMs <= 0 then
            miniGame.feedbackKey, miniGame.feedbackKind, miniGame.feedbackBoltIndex = nil, nil, nil
        end
    end

    if miniGame.phase == "seat" then
        if miniGame.seatState == "active" then
            miniGame.seatElapsedMs = (miniGame.seatElapsedMs or 0) + dt
            local diam, u = computeSeatRingDiam(cfg, miniGame.seatElapsedMs)
            miniGame.seatRingDiam = diam
            if u >= 1.0 then
                triggerSeatMiss(miniGame)
            end
        end
        return
    end

    if miniGame.mode == "repair" then
        if miniGame.penaltyMs > 0 then
            miniGame.penaltyMs = math.max(miniGame.penaltyMs - dt, 0)
            if miniGame.penaltyMs <= 0 then
                for _, n in ipairs(miniGame.bolts) do
                    n.failed = false
                end
            end
            return
        end
        miniGame.repairElapsedMs = (miniGame.repairElapsedMs or 0) + dt
        local inspectDur = math.max(tonumber(cfg.REPAIR_INSPECT_MS) or 380, 50)
        for i, n in ipairs(miniGame.bolts) do
            if n.inspecting and not n.inspected then
                n.inspectProgress = math.min((n.inspectProgress or 0) + dt / inspectDur, 1)
                if n.inspectProgress >= 1 then
                    n.inspected = true
                    n.inspecting = false
                    if n.faulty then
                        playMiniGameSound("ui.radial.scanStep")
                        setMiniGameFeedback(miniGame, "ads_minigame_feedback_fault_found", "warn", i)
                    else
                        playMiniGameSound("ui.radial.hover")
                    end
                end
            end
        end
        local activeIdx = miniGame.holdingIndex or miniGame.aimedIndex
        local activeNode = activeIdx ~= nil and miniGame.bolts[activeIdx] or nil
        if activeNode ~= nil and activeNode.inspected and activeNode.faulty == true and activeNode.status == "pending" then
            miniGame.adjustIndex = activeIdx
            local zMin, zMax, redThr = computeRepairZone(cfg, activeNode, miniGame.repairElapsedMs,
                miniGame.doneCount, miniGame.totalCount)
            miniGame.repairZoneMin, miniGame.repairZoneMax, miniGame.repairRedThreshold = zMin, zMax, redThr
            local rise = tonumber(cfg.REPAIR_RISE_SPEED) or 0.88
            local fall = tonumber(cfg.REPAIR_FALL_SPEED) or 0.62
            if miniGame.holding then
                miniGame.gauge = math.min(miniGame.gauge + (dt / 1000) * rise, 1)
            else
                miniGame.gauge = math.max(miniGame.gauge - (dt / 1000) * fall, 0)
            end
            if miniGame.gauge >= redThr then
                local redLimit = math.max(tonumber(cfg.REPAIR_RED_LIMIT_MS) or 0, 0)
                miniGame.repairRedMs = (miniGame.repairRedMs or 0) + dt
                if redLimit <= 0 or miniGame.repairRedMs >= redLimit then
                    triggerRepairSlip(miniGame, activeIdx)
                end
            else
                miniGame.repairRedMs = 0
                if miniGame.gauge >= zMin and miniGame.gauge <= zMax then
                    local holdTarget = math.max(tonumber(cfg.REPAIR_HOLD_TARGET_MS) or 1800, 200)
                    activeNode.holdProgress = math.min((activeNode.holdProgress or 0) + dt / holdTarget, 1)
                    if activeNode.holdProgress >= 1 then
                        activeNode.status = "removed"
                        miniGame.doneCount = miniGame.doneCount + 1
                        activeNode.failed = false
                        miniGame.holding = false
                        miniGame.holdingIndex = nil
                        miniGame.adjustIndex = nil
                        miniGame.gauge = 0
                        stopMiniGameWrenchSound()
                        playMiniGameSound(SOUND_MINIGAME_TIGHTENED)
                        setMiniGameFeedback(miniGame, "ads_minigame_feedback_repaired", "perfect", activeIdx)
                        M.sendMiniGameStep(miniGame.vehicle, M.MINIGAME_QUALITY.PERFECT, activeIdx)
                    end
                else
                    local decay = tonumber(cfg.REPAIR_HOLD_DECAY_RATE) or 0.25
                    activeNode.holdProgress = math.max((activeNode.holdProgress or 0) - (dt / 1000) * decay, 0)
                end
            end
        else
            miniGame.adjustIndex = nil
            miniGame.repairRedMs = 0
            if miniGame.gauge > 0 then
                local fall = tonumber(cfg.REPAIR_FALL_SPEED) or 0.62
                miniGame.gauge = math.max(miniGame.gauge - (dt / 1000) * fall, 0)
            end
        end
        return
    end

    if miniGame.penaltyMs > 0 or miniGame.extractingBoltIndex ~= nil then
        miniGame.penaltyMs = math.max(miniGame.penaltyMs - dt, 0)
        if miniGame.penaltyMs <= 0 and miniGame.extractingBoltIndex ~= nil then
            local extractedIdx = miniGame.extractingBoltIndex
            miniGame.extractingBoltIndex = nil
            stopMiniGameExtractSound()
            local extractedBolt = miniGame.bolts[extractedIdx]
            if extractedBolt ~= nil and extractedBolt.status == "pending" then
                extractedBolt.failed = false
                if miniGame.mode == "install" then
                    extractedBolt.angle = 0
                else
                    extractedBolt.status = "removed"
                    miniGame.doneCount = miniGame.doneCount + 1
                    applyBoltGreenZones(miniGame)
                    if miniGame.crossOrder ~= nil then
                        miniGame.nextBoltIndex = resolveNextCrossBolt(miniGame.bolts, miniGame.crossOrder)
                    end
                    playMiniGameSound(SOUND_MINIGAME_SUCCESS)
                    setMiniGameFeedback(miniGame, "ads_minigame_feedback_loose", "perfect", extractedIdx)
                    M.sendMiniGameStep(miniGame.vehicle, M.MINIGAME_QUALITY.EXTRACTED, extractedIdx)
                end
            end
        end
    end

    local bolt = miniGame.holdingIndex ~= nil and miniGame.bolts[miniGame.holdingIndex] or nil
    if miniGame.holding and miniGame.penaltyMs <= 0 and bolt ~= nil and bolt.status == "pending" then
        local rotDir = miniGame.mode == "install" and -1 or 1
        bolt.angle = (bolt.angle or 0) + rotDir * (dt / 1000) * 14.0
        local fillMs = (tonumber(cfg.UNBOLT_FILL_MS) or 1270) / (bolt.speedScale or 1.0)
        miniGame.gauge = math.min(miniGame.gauge + dt / math.max(fillMs, 1), 1.0)
        if miniGame.gauge >= 1.0 then
            triggerDroppedBolt(miniGame, miniGame.holdingIndex)
        end
    elseif not miniGame.holding and miniGame.gauge > 0 then
        local decayMs = math.max(tonumber(cfg.UNBOLT_DECAY_MS) or 280, 1)
        miniGame.gauge = math.max(miniGame.gauge - dt / decayMs, 0)
    end
end

function M.getMiniGameView()
    local order = getActiveMiniGameOrder()
    if order == nil then return nil end
    ensureMiniGameState(M.localSession.vehicle, order, order.procedures[1])
    local cfg = M.getMiniGameConfig()
    local doneCount, totalCount = miniGame.doneCount, miniGame.totalCount
    local seatInnerD, seatOuterD, seatZoneStep = getSeatTargetBounds(cfg, miniGame.seatMissCount)
    local seatRingD = tonumber(miniGame.seatRingDiam) or (tonumber(cfg.SEAT_START_DIAM) or 0.322)
    local penDuration = miniGame.mode == "repair"
        and math.max(tonumber(cfg.REPAIR_OVERHEAT_MS) or 2600, 500)
        or math.max(tonumber(cfg.DROP_PENALTY_MS) or 5000, 500)
    return {
        vehicle = miniGame.vehicle,
        componentId = miniGame.componentId,
        mode = miniGame.mode,
        phase = miniGame.phase,
        seatState = miniGame.seatState,
        seatAimed = miniGame.seatAimed,
        seatRingDiam = seatRingD,
        seatInnerDiam = seatInnerD,
        seatOuterDiam = seatOuterD,
        seatMissCount = tonumber(miniGame.seatMissCount) or 0,
        seatZoneStep = seatZoneStep,
        seatInZone = miniGame.seatState == "active" and seatRingD >= seatInnerD and seatRingD <= seatOuterD,
        nextBoltIndex = miniGame.nextBoltIndex,
        adjustIndex = miniGame.adjustIndex,
        repairZoneMin = miniGame.repairZoneMin,
        repairZoneMax = miniGame.repairZoneMax,
        repairRedThreshold = tonumber(miniGame.repairRedThreshold) or (tonumber(cfg.REPAIR_RED_THRESHOLD) or 0.84),
        bolts = miniGame.bolts,
        aimedIndex = miniGame.aimedIndex,
        holdingIndex = miniGame.holdingIndex,
        holding = miniGame.holding,
        gauge = miniGame.gauge,
        penaltyMs = miniGame.penaltyMs,
        penaltyDurationMs = penDuration,
        doneCount = doneCount,
        totalCount = totalCount,
        feedbackKey = miniGame.feedbackKey,
        feedbackKind = miniGame.feedbackKind,
        feedbackBoltIndex = miniGame.feedbackBoltIndex,
        feedbackAlpha = miniGame.feedbackMs > 0 and math.min(miniGame.feedbackMs / 350, 1) or 0,
        allDone = doneCount >= totalCount
    }
end

-- ----------------------------------------------------------
--                     REMAINING TIME
-- ----------------------------------------------------------

-- The work runs in real time and only while the player works, so a finish
-- clock time means nothing: the panels show the real time of work left.

--- Real seconds of work left on the vehicle's running self-service order,
--- or nil without one (both sides).
function M.getRemainingRealSeconds(vehicle)
    local order = M.getRunningSelfServiceOrder(vehicle)
    if order == nil then
        return nil
    end
    local gameMs = 0
    for _, procedure in ipairs(order.procedures or {}) do
        gameMs = gameMs + math.max(tonumber(procedure.remainingTime) or tonumber(procedure.duration) or 0, 0)
    end
    return gameMs / 3600000 * M.getSecondsPerNormHour()
end

--- Real duration as m:ss (h:mm:ss from an hour).
function M.formatRealDuration(seconds)
    seconds = math.max(math.ceil(tonumber(seconds) or 0), 0)
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if hours > 0 then
        return string.format("%d:%02d:%02d", hours, minutes, seconds % 60)
    end
    return string.format("%d:%02d", minutes, seconds % 60)
end

--- "Self-repair: m:ss left" for a vehicle under a self-service order, or nil.
function M.getRemainingWorkText(vehicle)
    local seconds = M.getRemainingRealSeconds(vehicle)
    if seconds == nil then
        return nil
    end
    return string.format(g_i18n:getText("ads_self_repair_remaining"), M.formatRealDuration(seconds))
end

-- ----------------------------------------------------------
--                       WORK SOUNDS
-- ----------------------------------------------------------

-- Every client hears the work at the vehicle while a player works on it (a
-- running self-service order without a hold): a quiet background loop and
-- short accents (impact wrench, ratchet, bolts) at random moments. Each
-- accent is picked at random (wrench weight is configured under HAND_TOOLS),
-- never one of the last few, with its own
-- volume and pitch; the XML adds a random muffling. Gaps between accents
-- vary, and now and then a few accents follow each other quickly, the way
-- real work comes in bursts.

local SOUND_BACKGROUND = "vehicle.repair.background"
local SOUND_ACCENT = "vehicle.repair.accent"
local ACCENT_FIRST_DELAY = {500, 2000}      -- ms after the work starts
local ACCENT_GAP = {1800, 6500}             -- ms of quiet after an accent
local ACCENT_BURST_GAP = {150, 900}         -- ms inside a burst
local ACCENT_BURST_CHANCE = 0.35
local ACCENT_BURST_MAX = 2                  -- accents added to one burst
local ACCENT_NO_REPEAT = 5                  -- the last N accents are not repeated
local ACCENT_VOLUME_OFFSET = {-0.30, 0.05}
local ACCENT_PITCH_OFFSET = {-0.07, 0.07}
local ACCENT_MIN_PLAY_MS = 150              -- before asking whether it still plays

local soundStates = setmetatable({}, {__mode = "k"})
local MINIGAME_WRENCH_VARIANTS = {1, 2, 8, 9, 21, 22, 23, 24, 25}
local MINIGAME_EXTRACT_VARIANTS = {11, 12, 13, 14, 15, 16, 17, 18, 19, 20}
local MOUNT_WRENCH_VARIANTS = {1, 2, 3, 4, 5, 6, 7, 8, 9}
local SOUND_MOUNT_WRENCH = "player.servicePoint.impactWrench"
local miniGameSound, miniGameExtractSound = nil, nil

local function randomIn(range)
    return range[1] + math.random() * (range[2] - range[1])
end

local function stopMiniGameAccent(soundState)
    if soundState ~= nil and soundState.variant ~= nil then
        if ADS_Audio ~= nil and ADS_Audio.stop ~= nil then
            ADS_Audio.stop(soundState.owner, soundState.soundId, {variant = soundState.variant})
        end
        soundState.variant = nil
        soundState.elapsed = 0
    end
end

stopMiniGameWrenchSound = function()
    stopMiniGameAccent(miniGameSound)
end

stopMiniGameExtractSound = function()
    stopMiniGameAccent(miniGameExtractSound)
end

local function updateMiniGameAccentLoop(soundState, owner, pool, dt, soundId)
    if soundState ~= nil and soundState.owner ~= owner then
        stopMiniGameAccent(soundState)
    end
    soundState = soundState or {soundId = soundId or SOUND_ACCENT, elapsed = 0}
    soundState.owner = owner
    if soundState.variant ~= nil then
        soundState.elapsed = soundState.elapsed + math.max(dt or 0, 0)
        if soundState.elapsed >= ACCENT_MIN_PLAY_MS
            and (ADS_Audio.isPlaying == nil
                or not ADS_Audio.isPlaying(owner, soundState.soundId, {variant = soundState.variant})) then
            soundState.variant = nil
        end
    end
    if soundState.variant == nil then
        local choices = {}
        for _, v in ipairs(pool) do
            if v ~= soundState.lastVariant then
                choices[#choices + 1] = v
            end
        end
        local variant = #choices > 0 and choices[math.random(#choices)] or pool[1]
        if ADS_Audio.play(owner, soundState.soundId, {
            variant = variant,
            volume = 0,
            pitch = randomIn(ACCENT_PITCH_OFFSET)
        }) then
            soundState.variant = variant
            soundState.lastVariant = variant
            soundState.elapsed = 0
        end
    end
    return soundState
end

local function updateMiniGameWrenchSound(dt)
    if not (M.isMiniGameActive() and miniGame ~= nil and miniGame.holding == true and (miniGame.penaltyMs or 0) <= 0) then
        stopMiniGameWrenchSound()
        return
    end
    local pool = miniGame.mode == "repair" and MINIGAME_EXTRACT_VARIANTS or MINIGAME_WRENCH_VARIANTS
    miniGameSound = updateMiniGameAccentLoop(miniGameSound, miniGame.vehicle, pool, dt)
end

local function updateMiniGameExtractSound(dt)
    local extracting = (miniGame ~= nil and (miniGame.penaltyMs or 0) > 0 and miniGame.extractingBoltIndex ~= nil)
    if not (M.isMiniGameActive() and extracting) then
        stopMiniGameExtractSound()
        return
    end
    miniGameExtractSound = updateMiniGameAccentLoop(miniGameExtractSound, miniGame.vehicle, MINIGAME_EXTRACT_VARIANTS, dt)
end

-- Repair sounds belong to a running self-service order. The pre-shift
-- inspection plays its own sample through ADS_Consumables.
local function isBeingWorked(vehicle)
    if M.localInspectionWork ~= nil and M.localInspectionWork == vehicle then
        return true
    end
    local order = M.getRunningSelfServiceOrder(vehicle)
    if order == nil or order.hold ~= nil then
        return false
    end
    local procedure = order.procedures ~= nil and order.procedures[1] or nil
    if M.isMiniGameProcedure(procedure) and procedure.autoDismantle ~= true then
        return false
    end
    return true
end

local function pickAccent(state, definition)
    local count = #definition.variants
    local wrenchConfig = ADS_Config.HAND_TOOLS.IMPACT_WRENCH_ANIMATION
    local blocked = {}
    for _, index in ipairs(state.recent) do
        blocked[index] = true
    end
    local candidates = {}
    for index = 1, count do
        if not blocked[index] then
            local weight = wrenchConfig.SOUND_TEMPLATES[definition.variants[index]]
                and wrenchConfig.SOUND_SELECTION_WEIGHT or 1
            for _ = 1, weight do
                candidates[#candidates + 1] = index
            end
        end
    end
    if #candidates == 0 then
        return math.random(count)
    end
    local pick = candidates[math.random(#candidates)]
    table.insert(state.recent, pick)
    while #state.recent > math.min(ACCENT_NO_REPEAT, count - 1) do
        table.remove(state.recent, 1)
    end
    return pick
end

local function scheduleNextAccent(state)
    if state.burst < ACCENT_BURST_MAX and math.random() < ACCENT_BURST_CHANCE then
        state.burst = state.burst + 1
        state.timer = randomIn(ACCENT_BURST_GAP)
    else
        state.burst = 0
        state.timer = randomIn(ACCENT_GAP)
    end
end

--- Client, every frame: the sounds of the work on every vehicle.
function M.updateWorkSounds(dt)
    if ADS_Audio == nil or ADS_Main == nil then
        return
    end
    updateMiniGameWrenchSound(dt)
    updateMiniGameExtractSound(dt)
    local definition = ADS_Audio.getDefinition(SOUND_ACCENT)
    local count = definition ~= nil and definition.variants ~= nil and #definition.variants or 0
    local wrenchSounds = ADS_Config.HAND_TOOLS.IMPACT_WRENCH_ANIMATION.SOUND_TEMPLATES
    for _, vehicle in pairs(ADS_Main.vehicles or {}) do
        local state = soundStates[vehicle]
        if isBeingWorked(vehicle) then
            if state == nil then
                state = {timer = randomIn(ACCENT_FIRST_DELAY), recent = {}, burst = 0}
                soundStates[vehicle] = state
            end
            ADS_Audio.updateLoop(vehicle, SOUND_BACKGROUND, {active = true, loops = 0})
            if state.playing ~= nil then
                state.playElapsed = state.playElapsed + (dt or 0)
                if state.playElapsed >= ACCENT_MIN_PLAY_MS
                    and not ADS_Audio.isPlaying(vehicle, SOUND_ACCENT, {variant = state.playing}) then
                    state.playing = nil
                    scheduleNextAccent(state)
                end
            elseif count > 0 then
                state.timer = state.timer - (dt or 0)
                if state.timer <= 0 then
                    local variant = pickAccent(state, definition)
                    if ADS_Audio.play(vehicle, SOUND_ACCENT, {
                        variant = variant,
                        volume = randomIn(ACCENT_VOLUME_OFFSET),
                        pitch = randomIn(ACCENT_PITCH_OFFSET)
                    }) then
                        state.playing = variant
                        state.playElapsed = 0
                        state.isWrenchAccent = wrenchSounds[definition.variants[variant]] == true
                    else
                        scheduleNextAccent(state)
                    end
                end
            end
        elseif state ~= nil then
            ADS_Audio.updateLoop(vehicle, SOUND_BACKGROUND, {active = false})
            soundStates[vehicle] = nil
        end
    end
end

-- ----------------------------------------------------------
--                    IMPACT WRENCH POSE
-- ----------------------------------------------------------

-- Only the local worker has a confirmed session/held-tool association.
-- Keep this presentation in the owning client cycle, without changing the
-- work order, parked tool box, sound schedule or saved/networked state.
local wrenchAnimation = nil
local mountWork = nil
local drainRatchet
local SOUND_DRAIN_RATCHET = "player.servicePoint.ratchet"

local function captureToolNode(handTool, mappingKey)
    if handTool.components == nil or handTool.i3dMappings == nil or handTool.i3dMappings[mappingKey] == nil then
        return nil
    end
    local node = I3DUtil.indexToObject(handTool.components, mappingKey, handTool.i3dMappings)
    if node == nil or node == 0 then
        return nil
    end
    local rx, ry, rz = getRotation(node)
    local x, y, z = getTranslation(node)
    return { node = node, rx = rx, ry = ry, rz = rz, x = x, y = y, z = z }
end

local function resetImpactWrenchAnimation()
    local animation = wrenchAnimation
    if animation ~= nil and not animation.handTool.isDeleted then
        setRotation(animation.node, animation.rx, animation.ry, animation.rz)
        setTranslation(animation.node, animation.x, animation.y, animation.z)
        local trigger, socket = animation.trigger, animation.socket
        if trigger ~= nil then
            setTranslation(trigger.node, trigger.x, trigger.y, trigger.z)
        end
        if socket ~= nil then
            setRotation(socket.node, socket.rx, socket.ry, socket.rz)
        end
    end
    wrenchAnimation = nil
end

--- durationMs: a shorter turn (screwing an open plug back in) plays the first
--- strokes of the clip at normal speed and returns; nil is the full unscrewing.
function M.startDrainRatchet(vehicle, handTool, onComplete, durationMs)
    if vehicle == nil or vehicle.isDeleted or drainRatchet ~= nil
        or M.isLocalWorking() or not ADS_ServicePoints.isDrainTool(handTool) then return false end
    local graphics = captureToolNode(handTool, "graphics")
    local pivot = captureToolNode(handTool, "drainPivot")
    if graphics == nil or pivot == nil then return false end
    drainRatchet = {vehicle = vehicle, handTool = handTool, elapsed = 0, graphics = graphics,
        pivot = pivot, onComplete = onComplete, stroke = 1, durationMs = durationMs}
    return true
end

function M.getDrainRatchetProgress()
    if drainRatchet ~= nil then
        return drainRatchet.elapsed / (drainRatchet.durationMs or ADS_Config.SERVICE_POINTS.RATCHET.DURATION_MS)
    end
end

function M.stopDrainRatchet()
    local animation = drainRatchet
    if animation == nil then return end
    if animation.playing then ADS_Audio.stop(nil, SOUND_DRAIN_RATCHET) end
    if not animation.handTool.isDeleted then
        local graphics, pivot = animation.graphics, animation.pivot
        setTranslation(graphics.node, graphics.x, graphics.y, graphics.z)
        setRotation(pivot.node, pivot.rx, pivot.ry, pivot.rz)
    end
    drainRatchet = nil
end

local function easeRatchet(progress)
    progress = math.max(0, math.min(progress, 1))
    return progress * progress * (3 - 2 * progress)
end

updateDrainRatchet = function(dt)
    local animation = drainRatchet
    if animation == nil then return end
    local player = getLocalPlayer()
    if player == nil or player:getIsInVehicle() or getHeldHandTool(player) ~= animation.handTool
        or animation.handTool.isDeleted or animation.vehicle.isDeleted or isGuiOpen() or M.isLocalWorking() then
        M.stopDrainRatchet()
        return
    end
    local config = ADS_Config.SERVICE_POINTS.RATCHET
    local duration = animation.durationMs or config.DURATION_MS
    if animation.durationMs ~= nil and animation.playing and animation.elapsed >= duration - config.RETURN_MS then
        -- The short turn's strokes are done: cut the clip before its next stroke.
        ADS_Audio.stop(nil, SOUND_DRAIN_RATCHET)
        animation.playing = false
    end
    local clipEnd = duration - config.RETURN_MS
    local elapsed = animation.elapsed + math.max(dt or 0, 0)
    if animation.elapsed < config.RAISE_MS and elapsed >= config.RAISE_MS then
        -- The stroke cues start at the frame that starts the recording.
        elapsed = config.RAISE_MS
        animation.playing = ADS_Audio ~= nil and ADS_Audio.play2D(SOUND_DRAIN_RATCHET)
    elseif animation.playing and animation.elapsed < clipEnd then
        local playbackElapsed = ADS_Audio.getPlaybackElapsed(nil, SOUND_DRAIN_RATCHET)
        if playbackElapsed ~= nil then
            elapsed = math.max(animation.elapsed, math.min(config.RAISE_MS + playbackElapsed, clipEnd))
        end
    end
    animation.elapsed = elapsed
    if elapsed >= duration then
        M.stopDrainRatchet()
        if animation.onComplete ~= nil then animation.onComplete() end
        return
    end
    poseDrainRatchet(animation, config, elapsed, duration)
end

-- Ratchet pose at a time of the recorded clip: reach in, stroke, return.
poseDrainRatchet = function(animation, config, elapsed, duration)
    local clipTime = elapsed - config.RAISE_MS
    local strokes = config.STROKES_MS
    while strokes[animation.stroke + 1] ~= nil and clipTime >= strokes[animation.stroke][3] do
        animation.stroke = animation.stroke + 1
    end
    local stroke = strokes[animation.stroke]
    local swing
    if clipTime < stroke[2] then
        swing = easeRatchet((clipTime - stroke[1]) / (stroke[2] - stroke[1]))
    else
        swing = easeRatchet((stroke[3] - clipTime) / (stroke[3] - stroke[2]))
    end
    local reach = easeRatchet(math.min(elapsed / config.RAISE_MS, (duration - elapsed) / config.RETURN_MS))
    local graphics, pivot = animation.graphics, animation.pivot
    setTranslation(graphics.node, graphics.x - config.REACH_METERS * reach, graphics.y + config.LIFT_METERS * reach, graphics.z)
    setRotation(pivot.node, pivot.rx, pivot.ry + math.rad(config.SWING_DEGREES) * swing, pivot.rz)
end

local function createImpactWrenchAnimation(handTool)
    if handTool.components == nil or handTool.i3dMappings == nil
        or handTool.i3dMappings.workPivot == nil then
        return nil
    end

    local node = I3DUtil.indexToObject(handTool.components, "workPivot", handTool.i3dMappings)
    if node == nil or node == 0 then
        return nil
    end

    local config = ADS_Config.HAND_TOOLS.IMPACT_WRENCH_ANIMATION
    local rx, ry, rz = getRotation(node)
    local x, y, z = getTranslation(node)
    return {
        handTool = handTool, node = node,
        rx = rx, ry = ry, rz = rz,
        x = x, y = y, z = z,
        progress = 0, hadImpact = false,
        raiseDuration = math.max(config.RAISE_DURATION_MS, 1),
        returnDuration = math.max(config.RETURN_DURATION_MS, 1),
        workTilt = math.rad(config.WORK_TILT_DEGREES),
        workYaw = math.rad(config.WORK_YAW_DEGREES),
        lift = config.LIFT_METERS, reach = config.REACH_METERS,
        frequency = config.VIBRATION_FREQUENCY_HZ,
        vibration = math.rad(config.VIBRATION_DEGREES),
        recoil = config.RECOIL_METERS,
        -- Moving parts of the wrench model: the trigger slides into the grip
        -- and the socket turns while an impact accent plays.
        trigger = captureToolNode(handTool, "triggerNode"),
        socket = captureToolNode(handTool, "socketNode"),
        triggerPress = 0, socketAngle = 0,
        triggerTravel = config.TRIGGER_TRAVEL_METERS or 0,
        triggerDuration = math.max(config.TRIGGER_DURATION_MS or 1, 1),
        socketSpeed = math.rad(360 * (config.SOCKET_TURNS_PER_SECOND or 0)) / 1000
    }
end

local function isHoldingImpactWrench(player, handTool)
    return M.isImpactWrench(handTool)
        and (player.getIsHoldingHandTool == nil or player:getIsHoldingHandTool())
        and (handTool.getIsHeld == nil or handTool:getIsHeld())
        and (player.getIsInVehicle == nil or not player:getIsInVehicle())
end

local function canPresentMountWork(item)
    return item ~= nil and not item.markedForDeletion and not item.isDeleted
        and not M.isLocalWorking() and M.localInspectionWork == nil
        and not M.isFastenerTightening() and not isGuiOpen()
end

--- Client presentation for timed installation and removal of equipment.
function M.startMountWork(item)
    if ADS_Utils.isHeadlessServer() or not canPresentMountWork(item) then return false end
    local player = getLocalPlayer()
    local handTool = player ~= nil and getHeldHandTool(player) or nil
    if not isHoldingImpactWrench(player, handTool) then return false end
    if mountWork ~= nil and mountWork.item == item and mountWork.handTool == handTool then
        return true
    end
    M.stopMountWork()
    mountWork = {item = item, handTool = handTool}
    return true
end

function M.stopMountWork()
    if mountWork == nil then return end
    stopMiniGameAccent(mountWork.sound)
    mountWork = nil
end

--- Client: play the matching equipment cue only after a successful exchange.
function M.playMountCompleted(installing)
    if not ADS_Utils.isHeadlessServer() and getLocalPlayer() ~= nil then
        playMiniGameSound(installing and "player.servicePoint.equipmentInstallation" or "player.servicePoint.equipmentRemoval")
    end
end

updateImpactWrenchAnimation = function(dt)
    local player = getLocalPlayer()
    local handTool = player ~= nil and getHeldHandTool(player) or nil
    local held = isHoldingImpactWrench(player, handTool)
    if wrenchAnimation ~= nil and (not held or wrenchAnimation.handTool ~= handTool) then
        -- The native holder can show the tool on the box immediately; do not
        -- leave a work offset on it when the player puts it away or switches tools.
        resetImpactWrenchAnimation()
    end

    local session = M.localSession
    local vehicle = session ~= nil and session.vehicle or nil
    local order = session ~= nil and getLocalSessionOrder(session) or nil
    local miniGameActive = M.isMiniGameActive()
    local working = held and order ~= nil and order.hold == nil
        and not localStopRequested and not isGuiOpen()
    local miniGameHolding = working and miniGameActive and miniGame ~= nil
        and miniGame.phase == "bolts"
        and miniGame.holding == true and (miniGame.penaltyMs or 0) <= 0
    if working and miniGameActive then
        working = miniGameHolding
    end
    -- A wrench inspection works the wrench the same way (M.setLocalInspectionWork).
    local inspected = M.localInspectionWork
    if not working and held and inspected ~= nil and not inspected.isDeleted and not isGuiOpen() then
        vehicle, working = inspected, true
    end
    local fastenerHolding = not working and held and localFastenerTighten ~= nil
        and not localFastenerTighten.isRatchet and localFastenerTighten.handTool == handTool
        and not localFastenerTighten.vehicle.isDeleted and not isGuiOpen()
    if fastenerHolding then
        vehicle, working = localFastenerTighten.vehicle, true
    end
    local mountHolding = false
    if mountWork ~= nil then
        if held and mountWork.handTool == handTool and canPresentMountWork(mountWork.item) then
            working, mountHolding = true, true
            if ADS_Audio ~= nil then
                mountWork.sound = updateMiniGameAccentLoop(mountWork.sound, nil, MOUNT_WRENCH_VARIANTS,
                    dt, SOUND_MOUNT_WRENCH)
            end
        else
            M.stopMountWork()
        end
    end
    if wrenchAnimation == nil then
        if not working then
            return
        end
        wrenchAnimation = createImpactWrenchAnimation(handTool)
        if wrenchAnimation == nil then
            return
        end
    end

    local animation = wrenchAnimation
    local progress = animation.progress
    local duration = working and animation.raiseDuration or animation.returnDuration
    local step = math.max(dt or 0, 0) / duration
    local nextProgress = working and math.min(progress + step, 1) or math.max(progress - step, 0)
    local sound = working and soundStates[vehicle] or nil
    local continuousImpact = miniGameHolding or fastenerHolding or mountHolding
    local impact = continuousImpact
        or (sound ~= nil and sound.playing ~= nil and sound.isWrenchAccent == true)
    local impactElapsed = 0
    if continuousImpact then
        animation.miniGameImpactElapsed = (animation.miniGameImpactElapsed or 0) + math.max(dt or 0, 0)
        impactElapsed = animation.miniGameImpactElapsed
    else
        animation.miniGameImpactElapsed = 0
        if impact then
            impactElapsed = sound.playElapsed or 0
        end
    end
    if nextProgress == progress and not impact and not animation.hadImpact and animation.triggerPress == 0 then
        return
    end
    animation.progress = nextProgress
    animation.hadImpact = impact

    -- These small transforms need each frame for smooth presentation. The
    -- sound accent clock supplies the burst/pause rhythm; no world scan or
    -- extra gameplay timer is introduced into the frame path.
    local blend = nextProgress * nextProgress * (3 - 2 * nextProgress)
    local vibration, recoil = 0, 0
    if impact then
        local phase = (impactElapsed or 0) * 0.001 * animation.frequency * 2 * math.pi
        vibration = math.sin(phase) * animation.vibration * blend
        recoil = (0.5 + 0.5 * math.cos(phase)) ^ 6 * animation.recoil * blend
    end
    setRotation(animation.node, animation.rx + animation.workTilt * blend,
        animation.ry + animation.workYaw * blend, animation.rz + vibration)
    setTranslation(animation.node, animation.x, animation.y + animation.lift * blend,
        animation.z + animation.reach * blend - recoil)

    local pressStep = math.max(dt or 0, 0) / animation.triggerDuration
    animation.triggerPress = impact and math.min(animation.triggerPress + pressStep, 1)
        or math.max(animation.triggerPress - pressStep, 0)
    local trigger = animation.trigger
    if trigger ~= nil then
        setTranslation(trigger.node, trigger.x, trigger.y, trigger.z - animation.triggerTravel * animation.triggerPress)
    end
    local socket = animation.socket
    if socket ~= nil and impact then
        -- The socket turns with the trigger pulled; it keeps its angle in between.
        animation.socketAngle = (animation.socketAngle + animation.socketSpeed * animation.triggerPress
            * math.max(dt or 0, 0)) % (2 * math.pi)
        setRotation(socket.node, socket.rx, socket.ry, socket.rz + animation.socketAngle)
    end
end

-- ----------------------------------------------------------
--                   STALE RESERVATIONS (B7)
-- ----------------------------------------------------------

-- A box reserved by an order that no longer runs (the vehicle was sold or
-- removed, the order vanished) could never be used or sold again: the
-- server frees such boxes every RESERVATION_SWEEP_INTERVAL. The first check
-- waits until the savegame has surely finished loading.

local RESERVATION_SWEEP_INTERVAL = 10000
local RESERVATION_SWEEP_FIRST = 30000
local sweepElapsed = RESERVATION_SWEEP_INTERVAL - RESERVATION_SWEEP_FIRST

--- Server: frees the boxes whose reserving order does not run; returns their count.
function M.releaseStaleReservations()
    if ADS_SparePartsBox == nil then
        return 0
    end
    local vehiclesById, boxes = {}, {}
    for _, object in pairs(getAllVehicles()) do
        if not object.isDeleted then
            if object.uniqueId ~= nil then
                vehiclesById[object.uniqueId] = object
            end
            if ADS_SparePartsBox.isBox(object) then
                boxes[#boxes + 1] = object
            end
        end
    end
    local released = 0
    for _, box in ipairs(boxes) do
        local vehicleId, orderId = ADS_SparePartsBox.getReservation(box)
        if vehicleId ~= nil then
            local owner = vehiclesById[vehicleId]
            local spec = ADS_Maintenance.getVehicleSpec(owner)
            local order = spec ~= nil and spec.workOrder or nil
            if order == nil or order.id ~= orderId
                or order.status ~= ADS_Maintenance.WORK_ORDER_STATUS.RUNNING then
                if ADS_SparePartsBox.release(box) ~= false then
                    released = released + 1
                end
            end
        end
    end
    return released
end

--- Server, every frame (ADS_Main:update).
function M.updateServer(dt)
    updateFastenerSessionsServer(dt)
    sweepElapsed = sweepElapsed + (dt or 0)
    if sweepElapsed < RESERVATION_SWEEP_INTERVAL then
        return
    end
    sweepElapsed = 0
    M.releaseStaleReservations()
    -- Retry failed loads and resume pending returns after a savegame reload.
    -- A synchronous callback may remove the current item during iteration.
    local queue = ADS_WorkshopState.get(STOCK_RETURNS)
    for i = #queue, 1, -1 do dispatchStockReturn(queue[i]) end
end

-- ==========================================================
--               IMPLEMENT FASTENER TIGHTENING
-- ==========================================================

local FASTENER_SYNC_INTERVAL_MS = 150
local fastenerSessions = {}
local localFastenerTighten = nil

local function getFastenerFullDurationMs(handTool)
    local cfg = ADS_Config ~= nil and ADS_Config.SERVICE_POINTS ~= nil
        and ADS_Config.SERVICE_POINTS.FASTENERS or nil
    if ADS_ServicePoints ~= nil and ADS_ServicePoints.isDrainTool ~= nil
        and ADS_ServicePoints.isDrainTool(handTool) then
        return math.max(tonumber(cfg ~= nil and cfg.RATCHET_FULL_DURATION_MS) or 8000, 100)
    end
    if M.isImpactWrench(handTool) then
        return math.max(tonumber(cfg ~= nil and cfg.WRENCH_FULL_DURATION_MS) or 4000, 100)
    end
    return nil
end

local function isFastenerSessionValid(vehicle, player, handTool, checkFullLevel)
    if vehicle == nil or vehicle.isDeleted or player == nil or player.isDeleted
        or player.rootNode == nil or player.rootNode == 0 or player:getIsInVehicle() then
        return false
    end
    if getHeldHandTool(player) ~= handTool or getFastenerFullDurationMs(handTool) == nil then
        return false
    end
    if ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked ~= nil
        and ADS_RepairContracts.isWorkLocked(vehicle) then
        return false
    end
    if ADS_ServicePoints == nil or not ADS_ServicePoints.canAccess(vehicle, player) then
        return false
    end
    if vehicle.getCurrentStatus ~= nil and vehicle:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then
        return false
    end
    local cfg = ADS_Config.SERVICE_POINTS.FASTENERS or {}
    local maxSpeed = tonumber(cfg.MAX_SPEED_KMH) or 1.0
    local speedKmh = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
    if speedKmh >= maxSpeed then
        return false
    end
    local px, py, pz = getWorldTranslation(player.rootNode)
    local tolerance = ADS_Config.HAND_TOOLS ~= nil and ADS_Config.HAND_TOOLS.GREASE_POINT_SERVER_TOLERANCE or 1.0
    if not ADS_ServicePoints.isFastenersPointWithinReach(vehicle, px, py, pz, tolerance) then
        return false
    end
    local state = ADS_Consumables ~= nil and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, ADS_Consumables.IMPLEMENT_FASTENERS_KEY) or nil
    if state == nil then
        return false
    end
    local level = tonumber(state.level) or 1.0
    if checkFullLevel and level >= (tonumber(cfg.FULL_LEVEL) or 0.99) then
        return false
    end
    return level < 1.0
end

local function stopFastenerSessionServer(player)
    local session = fastenerSessions[player]
    if session == nil then
        return false
    end
    fastenerSessions[player] = nil
    local vehicle = session.vehicle
    if vehicle ~= nil and not vehicle.isDeleted and (session.appliedDelta or 0) > 0 then
        ADS_Consumables.raiseDirty(vehicle)
        if ADS_Maintenance ~= nil and ADS_Maintenance.recordManualService ~= nil then
            ADS_Maintenance.recordManualService(
                vehicle,
                ADS_Maintenance.PROCEDURE_TYPES.TIGHTEN_FASTENERS,
                ADS_Consumables.IMPLEMENT_FASTENERS_KEY,
                nil,
                0,
                nil,
                true
            )
        end
        if ADS_ConsumableActionEvent ~= nil and ADS_ConsumableActionEvent.refreshDialogs ~= nil then
            ADS_ConsumableActionEvent.refreshDialogs(vehicle)
        end
    end
    return true
end

function M.setFastenerTightenServer(vehicle, player, active)
    if player == nil or (g_server == nil and (vehicle == nil or not vehicle.isServer)) then
        return false
    end
    if not active then
        return stopFastenerSessionServer(player)
    end
    stopFastenerSessionServer(player)
    local tool = getHeldHandTool(player)
    local fullDurationMs = getFastenerFullDurationMs(tool)
    if fullDurationMs == nil or not isFastenerSessionValid(vehicle, player, tool, true) then
        return false
    end
    fastenerSessions[player] = {
        vehicle = vehicle,
        tool = tool,
        fullDurationMs = fullDurationMs,
        appliedDelta = 0,
        syncElapsed = 0
    }
    return true
end

function M.isFastenerSessionActiveServer(player)
    return player ~= nil and fastenerSessions[player] ~= nil
end

updateFastenerSessionsServer = function(dt)
    local toStop = nil
    for player, session in pairs(fastenerSessions) do
        local vehicle = session.vehicle
        if not isFastenerSessionValid(vehicle, player, session.tool, false) then
            toStop = toStop or {}
            toStop[#toStop + 1] = player
        else
            local stepMs = math.max(dt or 0, 0)
            if stepMs > 0 then
                local delta = stepMs / session.fullDurationMs
                local applied = ADS_Consumables.tightenFasteners(
                    vehicle,
                    ADS_Consumables.IMPLEMENT_FASTENERS_KEY,
                    delta,
                    {skipFlush = true, deferDirty = true}
                )
                if applied then
                    session.appliedDelta = (session.appliedDelta or 0) + delta
                    local state = ADS_Consumables.getConsumableState(vehicle, ADS_Consumables.IMPLEMENT_FASTENERS_KEY)
                    if state == nil or (tonumber(state.level) or 1.0) >= 1.0 then
                        toStop = toStop or {}
                        toStop[#toStop + 1] = player
                    else
                        session.syncElapsed = (session.syncElapsed or 0) + stepMs
                        if session.syncElapsed >= FASTENER_SYNC_INTERVAL_MS then
                            session.syncElapsed = 0
                            ADS_Consumables.raiseDirty(vehicle)
                        end
                    end
                else
                    toStop = toStop or {}
                    toStop[#toStop + 1] = player
                end
            end
        end
    end
    if toStop ~= nil then
        for _, player in ipairs(toStop) do
            stopFastenerSessionServer(player)
        end
    end
end

function M.isFastenerTightening()
    return localFastenerTighten ~= nil
end

function M.getFastenerTightenProgress()
    if localFastenerTighten == nil then
        return nil
    end
    return math.clamp(
        localFastenerTighten.startLevel + localFastenerTighten.elapsed / localFastenerTighten.fullDurationMs,
        0,
        1
    )
end

function M.stopFastenerTighten(skipEvent)
    local state = localFastenerTighten
    if state == nil then
        return false
    end
    localFastenerTighten = nil
    if state.ratchetPlaying and ADS_Audio ~= nil and ADS_Audio.stop ~= nil then
        ADS_Audio.stop(nil, SOUND_DRAIN_RATCHET)
    end
    if state.ratchetAnim ~= nil and state.handTool ~= nil and not state.handTool.isDeleted then
        local graphics, pivot = state.ratchetAnim.graphics, state.ratchetAnim.pivot
        setTranslation(graphics.node, graphics.x, graphics.y, graphics.z)
        setRotation(pivot.node, pivot.rx, pivot.ry, pivot.rz)
    end
    if state.wrenchSound ~= nil then
        stopMiniGameAccent(state.wrenchSound)
    end
    if not skipEvent and state.vehicle ~= nil and not state.vehicle.isDeleted
        and ADS_ConsumableActionRequestEvent ~= nil then
        ADS_ConsumableActionRequestEvent.send(
            state.vehicle,
            ADS_Consumables.IMPLEMENT_FASTENERS_KEY,
            ADS_ConsumableActionRequestEvent.STOP_TIGHTEN
        )
    end
    return true
end

function M.startFastenerTighten(vehicle, handTool)
    local player = getLocalPlayer()
    local fullDurationMs = getFastenerFullDurationMs(handTool)
    if vehicle == nil or vehicle.isDeleted or player == nil or fullDurationMs == nil
        or localFastenerTighten ~= nil or M.isLocalWorking() or drainRatchet ~= nil then
        return false
    end
    if ADS_ServicePoints == nil
        or ADS_ServicePoints.getFastenersBlockKey(vehicle, player, handTool) ~= nil then
        return false
    end
    local state = ADS_Consumables ~= nil and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, ADS_Consumables.IMPLEMENT_FASTENERS_KEY) or nil
    if state == nil then
        return false
    end

    local isRatchet = ADS_ServicePoints.isDrainTool(handTool)
    local ratchetAnim = nil
    if isRatchet then
        local graphics = captureToolNode(handTool, "graphics")
        local pivot = captureToolNode(handTool, "drainPivot")
        if graphics ~= nil and pivot ~= nil then
            ratchetAnim = {
                graphics = graphics,
                pivot = pivot,
                stroke = 1,
                elapsed = 0
            }
        end
    end

    local startLevel = math.clamp(tonumber(state.level) or 0, 0, 1)
    localFastenerTighten = {
        vehicle = vehicle,
        handTool = handTool,
        isRatchet = isRatchet,
        fullDurationMs = fullDurationMs,
        startLevel = startLevel,
        elapsed = 0,
        ratchetAnim = ratchetAnim,
        ratchetPlaying = false,
        wrenchSound = nil
    }
    if ADS_ConsumableActionRequestEvent ~= nil
        and not ADS_ConsumableActionRequestEvent.send(
            vehicle,
            ADS_Consumables.IMPLEMENT_FASTENERS_KEY,
            ADS_ConsumableActionRequestEvent.START_TIGHTEN
        ) then
        M.stopFastenerTighten(true)
        return false
    end
    return true
end

updateLocalFastenerTighten = function(dt)
    local state = localFastenerTighten
    if state == nil then
        return
    end
    local player = getLocalPlayer()
    local vehicle = state.vehicle
    if player == nil or player:getIsInVehicle() or getHeldHandTool(player) ~= state.handTool
        or state.handTool.isDeleted or vehicle == nil or vehicle.isDeleted
        or isGuiOpen() or M.isLocalWorking() then
        M.stopFastenerTighten()
        return
    end
    if vehicle.getCurrentStatus ~= nil and vehicle:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then
        M.stopFastenerTighten()
        return
    end
    local cfg = ADS_Config.SERVICE_POINTS.FASTENERS or {}
    local maxSpeed = tonumber(cfg.MAX_SPEED_KMH) or 1.0
    local speedKmh = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
    if speedKmh >= maxSpeed then
        M.stopFastenerTighten()
        return
    end
    local px, py, pz = getWorldTranslation(player.rootNode)
    if not ADS_ServicePoints.isFastenersPointWithinReach(vehicle, px, py, pz) then
        M.stopFastenerTighten()
        return
    end

    local stepMs = math.max(dt or 0, 0)
    state.elapsed = state.elapsed + stepMs

    if state.isRatchet then
        local anim = state.ratchetAnim
        if anim ~= nil then
            local config = ADS_Config.SERVICE_POINTS.RATCHET
            local lastStroke = config.STROKES_MS[#config.STROKES_MS]
            local cycleDuration = config.RAISE_MS + lastStroke[3]
            local prevElapsed = anim.elapsed
            local nextElapsed = prevElapsed + stepMs
            if nextElapsed >= cycleDuration then
                if state.ratchetPlaying and ADS_Audio ~= nil and ADS_Audio.stop ~= nil then
                    ADS_Audio.stop(nil, SOUND_DRAIN_RATCHET)
                end
                state.ratchetPlaying = ADS_Audio ~= nil and ADS_Audio.play2D ~= nil
                    and ADS_Audio.play2D(SOUND_DRAIN_RATCHET) or false
                nextElapsed = config.RAISE_MS + ((nextElapsed - cycleDuration) % math.max(lastStroke[3], 1))
                anim.stroke = 1
            elseif prevElapsed < config.RAISE_MS and nextElapsed >= config.RAISE_MS then
                nextElapsed = config.RAISE_MS
                state.ratchetPlaying = ADS_Audio ~= nil and ADS_Audio.play2D ~= nil
                    and ADS_Audio.play2D(SOUND_DRAIN_RATCHET) or false
            end
            anim.elapsed = nextElapsed
            poseDrainRatchet(anim, config, nextElapsed, cycleDuration + config.RETURN_MS)
        end
    else
        if ADS_Audio ~= nil then
            state.wrenchSound = updateMiniGameAccentLoop(state.wrenchSound, vehicle, MINIGAME_WRENCH_VARIANTS, stepMs)
        end
    end

    local predicted = state.startLevel + state.elapsed / state.fullDurationMs
    local live = ADS_Consumables ~= nil and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, ADS_Consumables.IMPLEMENT_FASTENERS_KEY) or nil
    if predicted >= 1.0 or (live ~= nil and (tonumber(live.level) or 0) >= 1.0) then
        M.stopFastenerTighten()
    end
end

-- ==========================================================
--              HAND WORK WITH THE IMPACT WRENCH
-- ==========================================================
-- Component repair and replacement are ordered at the vehicle with the
-- impact wrench (ADS_ServicePointHud, repair mode), not in the self-service
-- window: the window refuses them (ads_ws_detail_self_service_use_wrench).
-- An option is the window's own self-service order item: the same quote,
-- the same repair target rule, the nearby boxes and the same validation;
-- the server checks everything again when the order starts.

local function findSessionPlayer(vehicle)
    local session = vehicle ~= nil and sessions[vehicle] or nil
    if session == nil then
        return nil
    end
    if session.connection == nil then
        return getLocalPlayer()
    end
    local players = g_currentMission ~= nil and g_currentMission.playerSystem or nil
    if players ~= nil and players.getPlayerCount ~= nil then
        for i = 1, players:getPlayerCount() do
            local player = players:getPlayerByIndex(i)
            if player ~= nil and not player.isDeleted and player.userId == session.userId then
                return player
            end
        end
    end
    return nil
end

local function getDismantledDropPosition(vehicle, player)
    if player ~= nil and not player.isDeleted then
        local px, py, pz = getPlayerPosition(player)
        if px ~= nil then
            local cfg = getConfig()
            local back = tonumber(cfg.DISMANTLED_DROP_BACK_METERS) or 0.85
            local side = tonumber(cfg.DISMANTLED_DROP_SIDE_METERS) or 0.55
            local height = tonumber(cfg.DISMANTLED_DROP_HEIGHT_METERS) or 0.15
            local dx, dz = 0, 1
            if vehicle.rootNode ~= nil and vehicle.rootNode ~= 0 then
                local vx, _, vz = getWorldTranslation(vehicle.rootNode)
                local length = math.sqrt((px - vx)^2 + (pz - vz)^2)
                if length > 0.01 then
                    dx, dz = (px - vx) / length, (pz - vz) / length
                end
            end
            local x, z = px + dx * back + dz * side, pz + dz * back - dx * side
            local y = py + height
            if g_terrainNode ~= nil then
                y = math.max(y, getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z) + height)
            end
            return {x, y, z}
        end
    end
    return {ADS_Utils.getDropPositionBesideVehicle(vehicle)}
end

--- Server: spawns a dismantled component beside the working player as a used
--- spare parts box retaining its original tier and condition.
function M.spawnDismantledComponentBox(vehicle, componentId, removedSnapshot)
    if vehicle == nil or not vehicle.isServer or removedSnapshot == nil or ADS_SparePartsBox == nil then
        return false
    end
    local tier = ADS_Utils.getNameByValue(AdvancedDamageSystem.PART_TYPES, removedSnapshot.partType) or "OEM"
    if tier == "USED" then
        tier = "OEM"
    end
    local player = findSessionPlayer(vehicle)
    local position = getDismantledDropPosition(vehicle, player)
    return ADS_SparePartsBox.spawnBox(vehicle, componentId, tier, {
        position = position,
        partState = removedSnapshot,
        isUsed = true,
        cost = 0
    })
end

local function isInstallCandidate(box, vehicle, componentId)
    return not box.isDeleted and not isDepartingPartsBox(box) and not ADS_SparePartsBox.isReserved(box)
        and ADS_SparePartsBox.isCompatible(box, vehicle, componentId, nil)
end

--- One pass for all wrench badges, without sorting or measuring picker distances.
function M.getAvailableInstallParts(vehicle, inventory)
    local available = {}
    for _, box in ipairs(inventory.boxes or {}) do
        local state = ADS_SparePartsBox.getState(box)
        local id = state ~= nil and state.componentId or nil
        if id ~= nil and not available[id] and isInstallCandidate(box, vehicle, id) then
            available[id] = true
        end
    end
    return available
end

--- Returns compatible free boxes for component installation sorted for the radial
--- picker: new parts first (by tier, then distance), then used parts by condition
--- (higher resource, lower stress, higher tier, closer distance).
function M.getInstallCandidates(vehicle, componentId, inventory, player)
    inventory = inventory or M.scanParts(vehicle)
    local candidates = {}
    local px, py, pz
    if player ~= nil and not player.isDeleted then
        px, py, pz = getPlayerPosition(player)
    end
    for _, box in ipairs(inventory.boxes or {}) do
        if isInstallCandidate(box, vehicle, componentId) then
            local isUsed = ADS_SparePartsBox.isUsed(box)
            local state = ADS_SparePartsBox.getState(box)
            local distance = nil
            if box.rootNode ~= nil and box.rootNode ~= 0 then
                local bx, by, bz = getWorldTranslation(box.rootNode)
                if px ~= nil then
                    distance = math.sqrt((bx - px)^2 + (by - py)^2 + (bz - pz)^2)
                else
                    distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, bx, by, bz)
                end
            end
            candidates[#candidates + 1] = {
                box = box,
                boxId = box.uniqueId,
                state = state,
                tier = state.tier,
                isUsed = isUsed,
                resource = math.clamp(tonumber(state.resource) or 1, 0, 1),
                stress = math.clamp(tonumber(state.stress) or 0, 0, 1),
                distance = distance or 0
            }
        end
    end
    table.sort(candidates, function(a, b)
        if a.isUsed ~= b.isUsed then
            return not a.isUsed
        end
        if not a.isUsed then
            local ra, rb = TIER_RANK[a.tier] or 0, TIER_RANK[b.tier] or 0
            if ra ~= rb then
                return ra > rb
            end
            if math.abs(a.distance - b.distance) > 0.05 then
                return a.distance < b.distance
            end
            return tostring(a.boxId or a.box) < tostring(b.boxId or b.box)
        end
        if math.abs(a.resource - b.resource) > 0.0001 then
            return a.resource > b.resource
        end
        if math.abs(a.stress - b.stress) > 0.0001 then
            return a.stress < b.stress
        end
        if (a.state.defectRevealed == true) ~= (b.state.defectRevealed == true) then
            return a.state.defectRevealed ~= true
        end
        local ra, rb = TIER_RANK[a.tier] or 0, TIER_RANK[b.tier] or 0
        if ra ~= rb then
            return ra > rb
        end
        if math.abs(a.distance - b.distance) > 0.05 then
            return a.distance < b.distance
        end
        return tostring(a.boxId or a.box) < tostring(b.boxId or b.box)
    end)
    return candidates
end

--- Client: the hand work of one component. procedureType is a
--- PROCEDURE_TYPES value; report is ADS_Maintenance.getConfirmedData;
--- inventory a scanParts result; extraDescriptor optional {partBoxId, partType}.
--- Returns {allowed, reason (text), descriptor, price, hours, candidates}.
function M.getHandWorkOption(vehicle, componentId, procedureType, report, inventory, extraDescriptor)
    local types = ADS_Maintenance.PROCEDURE_TYPES
    local workshopType = AdvancedDamageSystem.WORKSHOP.PLAYER
    local descriptor = {type = procedureType, targetId = componentId}
    local option = {allowed = false, descriptor = descriptor, price = 0, hours = 0}
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    if spec == nil then
        option.reason = g_i18n:getText("ads_service_point_unavailable")
        return option
    end
    if procedureType == types.REPLACE_COMPONENT then
        option.reason = ADS_Workshop.formatReason("selfServiceUseDismantleInstall")
        return option
    end
    local order = spec.workOrder
    if order ~= nil and (order.status == ADS_Maintenance.WORK_ORDER_STATUS.DRAFT
        or order.status == ADS_Maintenance.WORK_ORDER_STATUS.RUNNING) then
        option.reason = g_i18n:getText("ads_ws_work_status_active")
        return option
    end
    local ctx = ADS_Workshop.getContext(workshopType, vehicle)
    inventory = inventory or M.scanParts(vehicle, ctx)
    if procedureType == types.INSTALL_COMPONENT then
        local candidates = M.getInstallCandidates(vehicle, componentId, inventory, getLocalPlayer())
        option.candidates = candidates
        if extraDescriptor ~= nil and extraDescriptor.partBoxId ~= nil then
            descriptor.partBoxId = extraDescriptor.partBoxId
            descriptor.partType = extraDescriptor.partType or AdvancedDamageSystem.PART_TYPES.OEM
        elseif candidates[1] ~= nil then
            descriptor.partBoxId = candidates[1].boxId
            descriptor.partType = AdvancedDamageSystem.PART_TYPES[candidates[1].tier] or AdvancedDamageSystem.PART_TYPES.OEM
        else
            option.reason = ADS_Workshop.formatReason("playerPartRequired")
            return option
        end
    end
    local quote = ADS_Maintenance.quoteProcedure(vehicle, descriptor, ctx, {partsInventory = inventory})
    option.price, option.hours = tonumber(quote.price) or 0, tonumber(quote.workHours) or 0
    -- Real seconds, as the remaining time of the running order (getRemainingRealSeconds).
    option.realSeconds = option.hours * M.getSecondsPerNormHour()
    if procedureType == types.REPAIR_COMPONENT then
        if not quote.allowed and (quote.reason == "vehicleForSale" or quote.reason == "contractNotAuthorized") then
            option.reason = ADS_Workshop.formatReason(quote.reason, quote.reasonArgs)
            return option
        end
        if ADS_Components ~= nil and ADS_Components.isComponentInstalled ~= nil
            and not ADS_Components.isComponentInstalled(vehicle, componentId) then
            option.reason = ADS_Workshop.formatReason("componentDismantled")
            return option
        end
        local repairRestriction = not quote.allowed
            and quote.reason == "repairNotAllowed"
            and type(quote.reasonArgs) == "table"
            and quote.reasonArgs.repairRestriction or nil
        -- Component non-repairability is a static registry property and reveals no hidden condition.
        if repairRestriction == "componentNotRepairable" then
            option.reason = ADS_Workshop.formatReason(quote.reason, quote.reasonArgs)
            return option
        end
        -- As the window: a confirmed fault still active on the vehicle, or a revealed load.
        local statusId, _, confirmedResource = ADS_Maintenance.getConfirmedComponentStatus(report, componentId)
        local hasRepairTarget = ADS_Maintenance.hasComponentRepairTarget(vehicle, componentId, report)
        if not hasRepairTarget then
            -- Show low-resource refusal only once inspection already revealed the low resource.
            local minimumRepairResource = tonumber(
                ADS_Config ~= nil and ADS_Config.MAINTENANCE ~= nil
                and ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE
            ) or 0.40
            if repairRestriction == "componentTooWorn"
                and (statusId == ADS_Maintenance.COMPONENT_STATUS.REPLACEMENT
                    or (confirmedResource ~= nil and confirmedResource < minimumRepairResource)) then
                option.reason = ADS_Workshop.formatReason(quote.reason, quote.reasonArgs)
                return option
            end
            option.reason = g_i18n:getText("ads_ws_detail_no_faults")
            return option
        end
    end
    if not quote.allowed then
        option.reason = ADS_Workshop.formatReason(quote.reason, quote.reasonArgs)
        return option
    end
    if procedureType == types.INSTALL_COMPONENT then
        local partsOk, partsReason, allocation = M.checkOrderParts(vehicle, {descriptor}, inventory)
        if not partsOk then
            option.reason = ADS_Workshop.formatReason(partsReason)
            return option
        end
        descriptor.partBox = allocation[1].boxes[1]
    end
    local valid, errorCode = ADS_Maintenance.validateWorkOrderProcedure(vehicle, descriptor, workshopType)
    if not valid then
        option.reason = ADS_Workshop.formatReason(errorCode)
        return option
    end
    local farm = g_farmManager ~= nil and g_farmManager:getFarmById(ADS_Workshop.getServiceFarmId(vehicle)) or nil
    local balance = farm ~= nil and (farm.getBalance ~= nil and farm:getBalance() or farm.money) or 0
    if option.price > 0 and (tonumber(balance) or 0) < option.price then
        option.reason = g_i18n:getText("shop_messageNotEnoughMoneyToBuy")
        return option
    end
    option.allowed = true
    return option
end

--- Client: orders the hand work (a self-service order of this one job) and
--- starts the work at once. Only the server starts a session, and only for
--- the order returned by a successful submission of this particular job.
function M.startHandWork(vehicle, option)
    if vehicle == nil or option == nil or not option.allowed or not M.isHandWorkProcedure(option.descriptor) then
        return false
    end
    if g_server ~= nil then
        local ok, result = vehicle:submitWorkOrder(AdvancedDamageSystem.WORKSHOP.PLAYER, {option.descriptor},
            false, nil, nil, nil, {}, g_currentMission:getFarmId())
        if not ok then
            return false, ADS_Workshop.formatReason(result)
        end
        M.onSessionRequest(vehicle, true, "", nil, result.id)
    else
        ADS_WorkOrderRequestEvent.sendHandWork(vehicle, option.descriptor)
    end
    return true
end
