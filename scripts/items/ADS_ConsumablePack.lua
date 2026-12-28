-- ==========================================================
--  ADS_ConsumablePack: fixed cargo for parts and service canisters.
--
--  One store item per part with three configurations:
--    * design                     - size grade (1 S, 2 M, 3 L)
--    * design2                    - quality tier (1 Lizard, 2 Original, 3 Premium)
--    * multipleItemPurchaseAmount - number of parts (configuration name = amount)
--  Amount 1 is a single loose part; 2+ parts come stacked on a EUR pallet.
--  Parts can be removed from that pallet one at a time through the same firm
--  grip action used by loose parts. Empty pallets share the barrel-pallet
--  disposal action (G), validated and deleted by the server.
--  The i3d (objects/<part>/<part>_pack.i3d) holds every grade, slot and label;
--  this specialization only shows the configured ones, switches the matching
--  colliders on and sets the component mass (a loose part gets a physical
--  floor of 12 kg, its own size and its centre of mass at half its height).
--  The price is set by ADS_Canisters.
--  Canister pallets use looseItemFilename to extract an existing filled item,
--  with quality selected by fillUnit. Only their count is saved/streamed;
--  the individual canister owns its fluid after extraction. They never become
--  loose parts and cannot supply a vehicle while still attached to the pallet.
--  Pallets use the shared GIANTS euro pallet visual, floor collisions and fork
--  trigger. Loose parts retain their own scaled trigger and no pallet physics.
--  The whole pallet can be hand-carried up to USED_FLUIDS.MAX_CARRY_MASS_KG,
--  including its remaining cargo; firm grip still extracts one item only.
--  Tension belts use the box outlines of grade#beltHulls when present,
--  otherwise cached CPU cargo meshes; cooked physical colliders and labels
--  are excluded from the belt outline. The collider shapes are registered as
--  node objects of the pack, so overlap callbacks can resolve either the
--  component shape or one of its compound colliders to the same vehicle.
--  A single part can be picked up with the hands and taken into a firm grip
--  (R) like a canister: ADS_Canisters parks it and hands out the visual proxy
--  <part>Hand.xml, whose grade and label follow this part (applyHandVisuals).
--  A single part carries its own state (battery: condition and charge, air
--  filter: current and permanent clogging); grade and quality come from the
--  shop configurations and are never stored on the part.
--  Info panels use pre-shift visual condition text, indicate new/used status,
--  and hide battery charge.
--  Cached condition visuals show filter dust or battery dirt and terminal
--  oxidation on both the world model and the hand proxy.
--  Air-filter clogging also drives shader dirt on the box, bare element and
--  their hand proxies. Clean material colors are defined in the shared I3D
--  materials; shader dirt blends over them as clogging increases.
--  A used filter still in a carton gets the hand-taped seal on the single
--  box and its grip proxy. Removed bare elements and pallet stock keep their materials.
--  Visual nodes are cached once; state changes update them without a timer
--  or extra saved/networked state. Labels use a gentler dirt amount.
--  A part dismantled from an inspection dialog or a vehicle service point, or replaced by a
--  part from the hands is spawned as a single part with the vehicle's grade,
--  its quality and state and goes straight into the player's firm grip.
--  New parts come boxed; a removed air filter is the bare element without
--  its box (objects/airFilter/airFilter.xml, same specialization, no pallet).
--  Workshop replacements return that same removed item at the stock source's
--  position; no player grip is needed and its condition is preserved.
--  The air blower cleans a loose, ungripped filter down to permanent clogging;
--  the existing state stream and condition visuals carry each server update.
--  The mobile charger's clamps charge a loose, ungripped battery the same way
--  (ADS_Electrical.chargeLooseBatteryServer raises its charge). While they are
--  connected, the clamps sit on the battery posts (chargerClamps of the grade,
--  shown on every peer from the jumper cable state; nothing extra is saved or
--  streamed) and the battery cannot be taken into the firm grip.
--  Native pallet storage restores this specialization's saved state through
--  ADS_ObjectStorage before counts, condition and visuals are initialized.
--  A loose battery self-discharges in calendar time, including in storage
--  and in the player's hands. Use measured air at its actual position or
--  its carrier's position. The server settles its charge before use or
--  save and periodically synchronizes meaningful changes on the same stream.
--  Workshop issue snapshots ownership and storage exposure before deletion.
--  A loose part awaiting deletion cannot be issued to another bay.
--  Cancelled orders return the original condition and unallocated cost.
--  ADS_ServiceMaterial carries unallocated purchase cost from a pallet to
--  each new part; a part taken out of a vehicle has no new purchase cost.
--  All remaining parts use the shared resale curve, including removed loose
--  parts. The pallet activatable offers dealer delivery or discounted pickup.
-- ==========================================================

ADS_ConsumablePack = {}

local SPEC = "spec_" .. g_currentModName .. ".adsConsumablePack"
local SAVE_KEY = g_currentModName .. ".adsConsumablePack"
local PALLET_MASS_KG = 20
-- Physical floor for a loose part, not its real weight: PhysX bodies under
-- 10 kg wobble, freeze at an angle, slip out of the player's hands and get
-- launched when pushed out of other geometry. 12 kg matches the canister.
local LOOSE_PART_MIN_PHYSICS_MASS_KG = 12
local TIER_SUFFIXES = { LIZARD = "lizard", ORIGINAL = "original", PREMIUM = "premium" }
local CONDITION_SHADER_PARAMETER = "scratches_dirt_snow_wetness"
local HAND_TOOL_SPEC = "spec_" .. g_currentModName .. ".adsCanisterHandTool"
local BATTERY_STORAGE_SOC_SYNC_STEP = 0.001
local storedBatteries = {}
local batteryStorageUpdateMs = 0
local lastBatteryStorageExposure

-- State carried by one part, per part kind. The field order is the savegame
-- and stream order and must stay symmetrical.
local STATE_FIELDS = {
    battery = { "health", "soc" },
    airFilter = { "clogging", "permanentClogging" }
}

function ADS_ConsumablePack.prerequisitesPresent(specializations)
    return true
end

function ADS_ConsumablePack.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "getAirFilterCleaningState", ADS_ConsumablePack.getAirFilterCleaningState)
    SpecializationUtil.registerFunction(vehicleType, "cleanAirFilterServer", ADS_ConsumablePack.cleanAirFilterServer)
    SpecializationUtil.registerFunction(vehicleType, "getBatteryChargingState", ADS_ConsumablePack.getBatteryChargingState)
end

function ADS_ConsumablePack.initSpecialization()
    local schema = Vehicle.xmlSchema
    local key = "vehicle.adsConsumablePack"
    schema:setXMLSpecializationType("ADS_ConsumablePack")
    schema:register(XMLValueType.STRING, key .. "#targetId", "Cargo kind (battery, airFilter or canister fluid)")
    schema:register(XMLValueType.STRING, key .. "#handTool", "Hand tool proxy XML shown while a single part is held")
    schema:register(XMLValueType.STRING, key .. "#looseItemFilename", "Separate loose canister XML extracted from this pallet")
    schema:register(XMLValueType.FLOAT, key .. "#litersPerItem", "Volume of one canister, for pallet information")
    schema:register(XMLValueType.STRING, key .. "#infoTitleKey", "l10n key of the loaded pallet title")
    schema:register(XMLValueType.NODE_INDEX, key .. "#palletNode", "Pallet visual")
    schema:register(XMLValueType.NODE_INDEX, key .. "#palletCollision", "Parent of the pallet colliders")
    schema:register(XMLValueType.NODE_INDEX, key .. "#stacksNode", "Parent of all pallet stacks")
    schema:register(XMLValueType.VECTOR_3, key .. "#mountTriggerSize", "Unscaled mount trigger dimensions [m]")
    schema:register(XMLValueType.NODE_INDEX, key .. "#palletMountTrigger", "Vanilla pallet fork trigger, used for stacked parts")
    schema:register(XMLValueType.STRING, key .. ".grade(?)#name", "Size grade (S, M, L)")
    schema:register(XMLValueType.FLOAT, key .. ".grade(?)#mass", "Mass of one part [kg]", 1)
    schema:register(XMLValueType.VECTOR_3, key .. ".grade(?)#size", "Loose part width, height and length [m]")
    schema:register(XMLValueType.NODE_INDEX, key .. ".grade(?)#single", "Loose part root")
    schema:register(XMLValueType.NODE_INDEX, key .. ".grade(?)#singleLabels", "Parent of the loose part labels")
    schema:register(XMLValueType.NODE_INDEX, key .. ".grade(?)#singleCollision", "Loose part collider")
    schema:register(XMLValueType.NODE_INDEX, key .. ".grade(?)#stack", "Parent of the pallet slots of this grade")
    schema:register(XMLValueType.NODE_INDEX, key .. ".grade(?)#beltHulls",
        "Tension belt outlines: child 0 the loose part, child i pallet slot i")
    schema:register(XMLValueType.NODE_INDEX, key .. ".grade(?).slot(?)#node", "Slot root")
    schema:register(XMLValueType.NODE_INDEX, key .. ".grade(?).slot(?)#labels", "Parent of the slot labels")
    schema:register(XMLValueType.NODE_INDEX, key .. ".grade(?).slot(?)#collision", "Slot collider")
    schema:setXMLSpecializationType()

    local stateKey = "vehicles.vehicle(?)." .. SAVE_KEY
    Vehicle.xmlSchemaSavegame:register(XMLValueType.INT, stateKey .. "#remainingCount", "Parts remaining on this item")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, stateKey .. "#health", "Condition of the single part (battery)")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, stateKey .. "#soc", "Charge of the single part (battery)")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, stateKey .. "#batteryStorageExposure", "Self-discharge exposure at the last loose battery charge update")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, stateKey .. "#clogging", "Clogging of the single part (air filter)")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, stateKey .. "#permanentClogging", "Permanent clogging of the single part (air filter)")
end

function ADS_ConsumablePack.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_ConsumablePack)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadFinished", ADS_ConsumablePack)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", ADS_ConsumablePack)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", ADS_ConsumablePack)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", ADS_ConsumablePack)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteUpdateStream", ADS_ConsumablePack)
    SpecializationUtil.registerEventListener(vehicleType, "onReadUpdateStream", ADS_ConsumablePack)
    SpecializationUtil.registerEventListener(vehicleType, "saveToXMLFile", ADS_ConsumablePack)
end

function ADS_ConsumablePack.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", ADS_ConsumablePack.showInfo)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSellPrice", ADS_ConsumablePack.getSellPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getMeshNodes", ADS_ConsumablePack.getMeshNodes)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getFillUnitCapacity", ADS_ConsumablePack.getFillUnitCapacity)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", ADS_ConsumablePack.getCanBePickedUp)
end

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function newCollisionEntry(node)
    local entry = { collision = node }
    ADS_OilBarrels.initCollision(entry)
    return entry
end

--- Collision entries for a collider shape or for every shape below a group node.
local function collectCollisions(node, entries, excludedNode)
    if node == nil or node == 0 or node == excludedNode then
        return entries
    end
    if getHasClassId(node, ClassIds.SHAPE) then
        table.insert(entries, newCollisionEntry(node))
    end
    for i = 0, getNumOfChildren(node) - 1 do
        collectCollisions(getChildAt(node, i), entries, excludedNode)
    end
    return entries
end

--- Cache cargo geometry once; cooked colliders do not retain CPU mesh data.
local function collectBeltMeshes(node, labelsNode, nodes)
    if node == nil or node == 0 or node == labelsNode then
        return nodes
    end
    if getHasClassId(node, ClassIds.SHAPE) and getShapeIsCPUMesh(node) then
        table.insert(nodes, node)
    end
    for i = 0, getNumOfChildren(node) - 1 do
        collectBeltMeshes(getChildAt(node, i), labelsNode, nodes)
    end
    return nodes
end

--- Simple belt outline (<part>BeltHulls.i3d) replacing the detailed meshes:
--- child 0 serves the loose part, child i pallet slot i.
local function getBeltHull(hullsNode, index)
    if hullsNode == nil or hullsNode == 0 or index >= getNumOfChildren(hullsNode) then
        return nil
    end
    return {getChildAt(hullsNode, index)}
end

--- Physics queries may report individual compound colliders rather than the
--- component shape. Register both paths to the same vehicle, or belt/raycast
--- users cannot resolve a child collider to its cargo owner.
local function registerColliderNodes(vehicle, spec)
    spec.colliderNodeObjects = {}
    local mission = g_currentMission
    if mission == nil or mission.addNodeObject == nil then
        return
    end
    local function add(entries)
        for _, entry in ipairs(entries) do
            local node = entry.collision
            if node ~= nil and node ~= 0 and getHasClassId(node, ClassIds.SHAPE) then
                mission:addNodeObject(node, vehicle)
                table.insert(spec.colliderNodeObjects, node)
            end
        end
    end
    add(spec.palletCollisions)
    for _, grade in ipairs(spec.grades) do
        add(grade.singleCollisions)
        for _, slot in ipairs(grade.slots) do
            add(slot.collisions)
        end
    end
end

--- Compound membership can only change before the body is added to physics;
--- afterwards the engine rejects setIsCompoundChild with a warning, so live
--- bodies rely on the collision mask alone (allowCompoundToggle = false).
local function setCollisions(entries, enabled, allowCompoundToggle)
    for _, entry in ipairs(entries) do
        if allowCompoundToggle and getIsCompoundChild(entry.collision) ~= enabled then
            setIsCompoundChild(entry.collision, enabled)
        end
        ADS_OilBarrels.setCollisionEnabled(entry, enabled)
    end
end

local function setNodeVisibility(node, visible)
    if node ~= nil and node ~= 0 then
        setVisibility(node, visible)
    end
end

--- Among the children of labelsNode shows only "..._label_<tier>".
local function setLabels(labelsNode, tierSuffix, visible)
    if labelsNode == nil or labelsNode == 0 then
        return
    end
    local suffix = "_label_" .. tierSuffix
    for i = 0, getNumOfChildren(labelsNode) - 1 do
        local child = getChildAt(labelsNode, i)
        local name = getName(child)
        setVisibility(child, visible and string.sub(name, -#suffix) == suffix)
    end
end

--- XML VECTOR_n values come back as separate numbers, not as a table.
local function getVector3(xml, path)
    local x, y, z = xml:getValue(path)
    if x == nil or y == nil or z == nil then
        return nil
    end
    return { x, y, z }
end

local function getConfigId(vehicle, name)
    return vehicle.configurations ~= nil and vehicle.configurations[name] or nil
end

--- Amount configurations are named "1".."12"; the name is the amount.
local function getConfiguredAmount(vehicle)
    local configId = getConfigId(vehicle, "multipleItemPurchaseAmount")
    if configId == nil then
        return 1
    end
    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local items = storeItem ~= nil and storeItem.configurations ~= nil
        and storeItem.configurations.multipleItemPurchaseAmount or nil
    local item = items ~= nil and items[configId] or nil
    return math.max(tonumber(item ~= nil and item.name) or configId, 1)
end

local function getSingleAmountConfigIdByFilename(configFileName)
    local storeItem = g_storeManager:getItemByXMLFilename(configFileName)
    local items = storeItem ~= nil and storeItem.configurations ~= nil
        and storeItem.configurations.multipleItemPurchaseAmount or nil
    for configId, item in pairs(items or {}) do
        if tonumber(item.name) == 1 then
            return configId
        end
    end
    return 1
end

local function getMaxCount(spec)
    local maxCount = 1
    for _, grade in ipairs(spec.grades) do
        maxCount = math.max(maxCount, #grade.slots)
    end
    return maxCount
end

--- Field names stored for this part kind (battery: health and soc, air
--- filter: current and permanent clogging).
local function getStateFields(spec)
    return STATE_FIELDS[spec.targetId] or {}
end

--- Value of a new part from the shop. The charge is owned by ADS_Electrical
--- and reused here unchanged (single source).
local function newStateValue(field)
    if field == "soc" then
        return ADS_Electrical.DEFAULTS.BATTERY_SOC
    end
    return field == "health" and 1 or 0
end

--- Clamped 0..1 state value with a safe fallback (old savegames, bad input).
local function sanitizeStateValue(value, fallback)
    if AdvancedDamageSystem ~= nil and AdvancedDamageSystem.sanitizeNumber ~= nil then
        return AdvancedDamageSystem.sanitizeNumber(value, fallback, 0, 1)
    end
    return math.clamp(tonumber(value) or fallback, 0, 1)
end

-- ==========================================================
--                     LOOSE BATTERY STORAGE
-- ==========================================================

local function isStoredBattery(vehicle, spec)
    return vehicle.isServer and spec.targetId == "battery" and not spec.isPallet
        and spec.remainingCount == 1
        and (VehiclePropertyState == nil or vehicle.propertyState ~= VehiclePropertyState.SHOP_CONFIG)
        and not (ADS_ObjectStorage ~= nil and ADS_ObjectStorage.isDisplayCopy ~= nil
            and ADS_ObjectStorage.isDisplayCopy(vehicle))
end

local function getBatteryStorageExposure()
    if ADS_Electrical ~= nil and ADS_Electrical.getStorageExposure ~= nil then
        return ADS_Electrical.getStorageExposure()
    end
end

local function batteryStorageAir(vehicle)
    if not ADS_RoomHeating or not ADS_RoomHeating.active then return end
    -- A parked proxy's physics root stays at its last drop point.
    if ADS_Canisters.isParked(vehicle) then
        vehicle = (ADS_VehicleToolBox and ADS_VehicleToolBox.getStoredContainer(vehicle))
            or ADS_Canisters.getHeldByPlayer(vehicle)
    end
    local node = vehicle and vehicle.rootNode
    if node and node ~= 0 and entityExists(node) then
        return ADS_RoomHeating.getStorageTemperature(getWorldTranslation(node))
    end
end

local function settleBatteryStorage(vehicle, spec, exposure, months)
    if exposure == nil then return end
    -- Charger reads are frequent. The charging interval never counts as
    -- storage, and the disconnect handler samples the new air explicitly.
    if spec.chargerSource ~= nil then
        spec.batteryStorageExposure, spec.batteryStorageMonths = exposure, months
        return
    end
    local delta = ADS_Electrical.sampleBatteryStorage(spec, exposure, months, batteryStorageAir(vehicle))
    local state = spec.state
    if delta <= 0 or state.soc <= 0 then
        return
    end

    local soc = ADS_Electrical.getExposedBatterySoc(state.soc, state.health, delta)
    if soc == state.soc then return end
    local syncedSoc = spec.batteryStorageSyncedSoc or state.soc
    state.soc = soc
    if soc <= 0 or math.abs(syncedSoc - soc) >= BATTERY_STORAGE_SOC_SYNC_STEP then
        spec.batteryStorageSyncedSoc = soc
        vehicle:raiseDirtyFlags(spec.dirtyFlag)
    end
end

local function settleLooseBattery(vehicle, spec)
    if isStoredBattery(vehicle, spec) then
        settleBatteryStorage(vehicle, spec, getBatteryStorageExposure())
    end
end

--- Server update. This registry includes held and parked world items.
function ADS_ConsumablePack.updateStoredBatteries(dt)
    local electrical = ADS_Config ~= nil and ADS_Config.ELECTRICAL or nil
    local intervalMs = electrical ~= nil and electrical.LOOSE_BATTERY_STORAGE_UPDATE_INTERVAL_MS or 5000
    batteryStorageUpdateMs = batteryStorageUpdateMs + dt
    if batteryStorageUpdateMs < intervalMs then return end
    batteryStorageUpdateMs = batteryStorageUpdateMs % intervalMs
    local exposure, months = getBatteryStorageExposure()
    if exposure == nil or exposure == lastBatteryStorageExposure then return end
    lastBatteryStorageExposure = exposure
    for vehicle, spec in pairs(storedBatteries) do
        settleBatteryStorage(vehicle, spec, exposure, months)
    end
    if ADS_ObjectStorage and ADS_ObjectStorage.updateBatteryShelves then
        ADS_ObjectStorage.updateBatteryShelves(exposure, months)
    end
end

-- ==========================================================
--                     CONDITION VISUALS
-- ==========================================================

local function getConditionVisualSettings(spec)
    local config = ADS_Config ~= nil and ADS_Config.CONSUMABLE_PACK or nil
    if config == nil then return nil end
    if spec.targetId == "battery" then return config.BATTERY_VISUALS end
    return spec.targetId == "airFilter" and config.AIR_FILTER_VISUALS or nil
end

local function collectConditionNodes(node, labelsNode, entries, single, isLabel)
    if node == nil or node == 0 then
        return
    end
    isLabel = isLabel or node == labelsNode
    if getHasClassId(node, ClassIds.SHAPE) and getHasShaderParameter(node, CONDITION_SHADER_PARAMETER) then
        table.insert(entries, { node = node, isLabel = isLabel, singleBody = single and not isLabel })
    end
    for i = 0, getNumOfChildren(node) - 1 do
        collectConditionNodes(getChildAt(node, i), labelsNode, entries, single, isLabel)
    end
end

local function applyConditionToNodes(visuals, vehicle, settings)
    local spec = vehicle[SPEC]
    local wear = spec.targetId == "battery" and 1 - sanitizeStateValue(spec.state.health, 1)
        or sanitizeStateValue(spec.state.clogging, 0)
    local amount = settings.ENABLED and math.clamp(wear ^ settings.DIRT_EXPONENT * settings.DIRT_SCALE, 0, 1) or 0
    local oxidation = settings.ENABLED and wear * (settings.OXIDATION_SCALE or 0) or 0
    -- Only the boxed air filter scene has a pallet node, even for amount 1.
    local resealed = settings.ENABLED and spec.targetId == "airFilter" and spec.palletNode ~= nil
        and spec.palletNode ~= 0 and ADS_ConsumablePack.isUsed(vehicle)
    local changeSeal = (visuals.resealed == true) ~= resealed
    if not changeSeal and visuals.amount == amount and visuals.oxidation == oxidation then
        return
    end
    visuals.amount, visuals.oxidation, visuals.resealed = amount, oxidation, resealed
    local color = settings.DIRT_COLOR
    for _, entry in ipairs(visuals.nodes) do
        if changeSeal and entry.singleBody then
            ADS_SparePartsBox.setCartonSeal(entry.node, resealed)
        end
        local dirt = entry.isLabel and amount * settings.LABEL_DIRT_SCALE or amount
        -- Battery materials use the scratch mask for deposits around the posts.
        local deposits = entry.isLabel and 0 or oxidation
        setShaderParameter(entry.node, CONDITION_SHADER_PARAMETER, deposits, dirt, 0, 0, false)
        setShaderParameter(entry.node, "dirtColor", color[1], color[2], color[3], nil, false)
    end
end

local function applyConditionVisuals(vehicle)
    local spec = vehicle[SPEC]
    local settings = getConditionVisualSettings(spec)
    if not vehicle.isClient or settings == nil or ADS_Utils.isHeadlessServer() then
        return
    end
    if spec.conditionVisuals == nil then
        spec.conditionVisuals = { nodes = {} }
        for _, grade in ipairs(spec.grades) do
            collectConditionNodes(grade.single, grade.singleLabels, spec.conditionVisuals.nodes, true)
            for _, slot in ipairs(grade.slots) do
                collectConditionNodes(slot.node, slot.labels, spec.conditionVisuals.nodes)
            end
        end
    end
    applyConditionToNodes(spec.conditionVisuals, vehicle, settings)

    -- A parked item's state can arrive after the proxy on a joining client.
    -- Refresh that proxy on the same state event, without scanning held tools.
    local handTool = spec.conditionHandTool
    local handSpec = handTool ~= nil and handTool[HAND_TOOL_SPEC] or nil
    if handTool ~= nil and not handTool.isDeleted and handSpec ~= nil
        and not handSpec.isReleased and handSpec.vehicle == vehicle then
        ADS_ConsumablePack.applyHandVisuals(handTool, vehicle)
    end
end

-- ==========================================================
--                   PART STATE SERIALIZATION
-- ==========================================================

local function loadPartState(vehicle, xmlFile, key)
    local spec = vehicle[SPEC]
    spec.remainingCount = math.clamp(
        xmlFile:getValue(key .. "#remainingCount", spec.remainingCount), 0, getMaxCount(spec))
    for _, field in ipairs(getStateFields(spec)) do
        local fallback = field == "permanentClogging" and spec.state.clogging or newStateValue(field)
        spec.state[field] = sanitizeStateValue(xmlFile:getValue(key .. "#" .. field), fallback)
    end
    if spec.targetId == "airFilter" then ADS_Consumables.normalizeAirFilterState(spec.state) end
    if isStoredBattery(vehicle, spec) then
        local exposure = xmlFile:getValue(key .. "#batteryStorageExposure")
        if type(exposure) == "number" and exposure >= 0 and exposure < math.huge then
            spec.batteryStorageExposure = exposure
        elseif vehicle.adsObjectStorageSavegame ~= nil then
            -- A pre-upgrade shelf snapshot has been stored since the new
            -- savegame clock began. Do not lose that time on first withdrawal.
            spec.batteryStorageExposure = 0
        end
    end
end

local function savePartState(vehicle, xmlFile, key)
    local spec = vehicle[SPEC]
    settleLooseBattery(vehicle, spec)
    if spec.targetId == "airFilter" then ADS_Consumables.normalizeAirFilterState(spec.state) end
    xmlFile:setValue(key .. "#remainingCount", spec.remainingCount)
    for _, field in ipairs(getStateFields(spec)) do
        xmlFile:setValue(key .. "#" .. field, spec.state[field])
    end
    if spec.batteryStorageExposure ~= nil then
        xmlFile:setValue(key .. "#batteryStorageExposure", spec.batteryStorageExposure)
    end
end

local function writeState(vehicle, streamId)
    local spec = vehicle[SPEC]
    if spec.targetId == "airFilter" then ADS_Consumables.normalizeAirFilterState(spec.state) end
    streamWriteUIntN(streamId, spec.remainingCount, 4)
    for _, field in ipairs(getStateFields(spec)) do
        streamWriteFloat32(streamId, spec.state[field])
    end
end

local function readState(vehicle, streamId)
    local spec = vehicle[SPEC]
    spec.remainingCount = math.clamp(streamReadUIntN(streamId, 4), 0, getMaxCount(spec))
    for _, field in ipairs(getStateFields(spec)) do
        spec.state[field] = sanitizeStateValue(streamReadFloat32(streamId), newStateValue(field))
    end
    if spec.targetId == "airFilter" then ADS_Consumables.normalizeAirFilterState(spec.state) end
end

-- ==========================================================
--                          LOADING
-- ==========================================================

function ADS_ConsumablePack:onLoad(savegame)
    if ADS_ObjectStorage ~= nil then savegame = ADS_ObjectStorage.getSavegame(self, savegame) end
    local spec = self[SPEC]
    local xml, key = self.xmlFile, "vehicle.adsConsumablePack"
    spec.targetId = xml:getValue(key .. "#targetId")
    local looseItem = xml:getValue(key .. "#looseItemFilename")
    spec.looseItemFilename = looseItem ~= nil and Utils.getFilename(looseItem, self.baseDirectory) or nil
    spec.litersPerItem = xml:getValue(key .. "#litersPerItem")
    spec.infoTitleKey = xml:getValue(key .. "#infoTitleKey")
    local handTool = xml:getValue(key .. "#handTool")
    spec.handToolFilename = handTool ~= nil and Utils.getFilename(handTool, self.baseDirectory) or nil
    spec.palletNode = xml:getValue(key .. "#palletNode", nil, self.components, self.i3dMappings)
    spec.stacksNode = xml:getValue(key .. "#stacksNode", nil, self.components, self.i3dMappings)
    spec.mountTriggerSize = getVector3(xml, key .. "#mountTriggerSize")
    spec.mountTrigger = xml:getValue("vehicle.dynamicMount#triggerNode", nil, self.components, self.i3dMappings)
    spec.palletMountTrigger = xml:getValue(key .. "#palletMountTrigger", nil, self.components, self.i3dMappings)
    spec.palletCollisions = collectCollisions(
        xml:getValue(key .. "#palletCollision", nil, self.components, self.i3dMappings), {}, spec.palletMountTrigger)

    spec.grades = {}
    for _, gradeKey in xml:iterator(key .. ".grade") do
        local grade = {
            name = xml:getValue(gradeKey .. "#name"),
            mass = xml:getValue(gradeKey .. "#mass", 1),
            size = getVector3(xml, gradeKey .. "#size"),
            single = xml:getValue(gradeKey .. "#single", nil, self.components, self.i3dMappings),
            singleLabels = xml:getValue(gradeKey .. "#singleLabels", nil, self.components, self.i3dMappings),
            singleCollisions = collectCollisions(
                xml:getValue(gradeKey .. "#singleCollision", nil, self.components, self.i3dMappings), {}),
            stack = xml:getValue(gradeKey .. "#stack", nil, self.components, self.i3dMappings),
            slots = {}
        }
        local beltHulls = xml:getValue(gradeKey .. "#beltHulls", nil, self.components, self.i3dMappings)
        grade.singleMeshNodes = getBeltHull(beltHulls, 0) or collectBeltMeshes(grade.single, grade.singleLabels, {})
        for _, slotKey in xml:iterator(gradeKey .. ".slot") do
            local slot = {
                node = xml:getValue(slotKey .. "#node", nil, self.components, self.i3dMappings),
                labels = xml:getValue(slotKey .. "#labels", nil, self.components, self.i3dMappings),
                collisions = collectCollisions(
                    xml:getValue(slotKey .. "#collision", nil, self.components, self.i3dMappings), {})
            }
            slot.meshNodes = getBeltHull(beltHulls, #grade.slots + 1)
                or collectBeltMeshes(slot.node, slot.labels, {})
            table.insert(grade.slots, slot)
        end
        table.insert(spec.grades, grade)
    end

    registerColliderNodes(self, spec)

    local configuredAmount = getConfiguredAmount(self)
    spec.isPallet = spec.looseItemFilename ~= nil or configuredAmount > 1
    spec.remainingCount = math.min(configuredAmount, getMaxCount(spec))

    if spec.palletMountTrigger ~= nil and spec.palletMountTrigger ~= 0 then
        -- Mountable has already registered the loose-part trigger. Choose the
        -- carrier trigger before physics starts; stock changes keep this choice.
        local unusedTrigger = spec.palletMountTrigger
        if spec.isPallet and self.spec_mountable ~= nil then
            local mountable = self.spec_mountable
            unusedTrigger = mountable.dynamicMountTriggerId
            if self.isServer then
                if unusedTrigger ~= nil then
                    removeTrigger(unusedTrigger)
                end
                addTrigger(spec.palletMountTrigger, "mountableTriggerCallback", self)
            end
            mountable.dynamicMountTriggerId = spec.palletMountTrigger
            spec.mountTrigger = spec.palletMountTrigger
        end
        if unusedTrigger == spec.mountTrigger then
            unusedTrigger = nil
        end
        if unusedTrigger ~= nil and unusedTrigger ~= 0 then
            setCollisionFilterGroup(unusedTrigger, 0)
            setCollisionFilterMask(unusedTrigger, 0)
        end
    end

    -- Carried part state: a new part starts healthy. Old savegames without
    -- the attributes keep these defaults.
    spec.state = {}
    for _, field in ipairs(getStateFields(spec)) do
        spec.state[field] = newStateValue(field)
    end
    spec.dirtyFlag = self:getNextDirtyFlag()
    if savegame ~= nil then
        loadPartState(self, savegame.xmlFile, savegame.key .. "." .. SAVE_KEY)
    end

    ADS_ConsumablePack.applyConfiguration(self)
end

function ADS_ConsumablePack:onLoadFinished(savegame)
    ADS_ConsumablePack.applyConfiguration(self)
    -- From here on the compound body is live in physics.
    self[SPEC].compoundLocked = true
    -- Shop previews and storage shelf display copies are never usable stock.
    if self.propertyState ~= VehiclePropertyState.SHOP_CONFIG
        and not (ADS_ObjectStorage ~= nil and ADS_ObjectStorage.isDisplayCopy ~= nil
            and ADS_ObjectStorage.isDisplayCopy(self)) then
        ADS_OilBarrels.register(ADS_OilBarrels.pallets, self)
    end
    local spec = self[SPEC]
    if isStoredBattery(self, spec) then
        spec.batteryStorageSyncedSoc = spec.state.soc
        -- Mission settings may restore the shared clock after the vehicle.
        -- Preserve an existing stamp until the first normal settlement.
        local exposure, months = getBatteryStorageExposure()
        spec.batteryStorageExposure = spec.batteryStorageExposure or exposure
        if exposure and spec.batteryStorageExposure == exposure then
            spec.batteryStorageMonths, spec.batteryStorageAir = months, batteryStorageAir(self)
        end
        storedBatteries[self] = spec
    end
end

function ADS_ConsumablePack:onDelete()
    storedBatteries[self] = nil
    ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, self)
    local spec = self[SPEC]
    if spec ~= nil and spec.colliderNodeObjects ~= nil and g_currentMission ~= nil then
        for _, node in ipairs(spec.colliderNodeObjects) do
            g_currentMission:removeNodeObject(node)
        end
        spec.colliderNodeObjects = nil
    end
end

-- ==========================================================
--                        CONFIGURATION
-- ==========================================================

--- Selected size grade ("S"/"M"/"L"), quality tier ("LIZARD"/...) and amount.
function ADS_ConsumablePack.getSelection(vehicle)
    local spec = vehicle[SPEC]
    local gradeIndex = math.clamp(getConfigId(vehicle, "design") or 1, 1, math.max(#spec.grades, 1))
    local qualityConfig = spec.looseItemFilename ~= nil and "fillUnit" or "design2"
    local quality = ADS_Canisters.QUALITY_BY_FILL_UNIT_CONFIG[getConfigId(vehicle, qualityConfig) or 2] or "ORIGINAL"
    return gradeIndex, quality, spec.remainingCount
end

--- MultipleItemPurchase sums the capacity of its preview cargo. Fixed canisters
--- have no bulk fill unit; report their total volume without enabling filling.
function ADS_ConsumablePack.getFillUnitCapacity(self, superFunc, fillUnitIndex)
    local spec = self[SPEC]
    if spec ~= nil and spec.looseItemFilename ~= nil and spec.litersPerItem ~= nil
        and fillUnitIndex == 1 then
        return spec.litersPerItem * spec.remainingCount
    end
    return superFunc(self, fillUnitIndex)
end

--- Use the same total-mass limit as waste drums, preserving native access,
--- mounting and pickup checks. Removing cargo immediately lowers this mass.
function ADS_ConsumablePack.getCanBePickedUp(self, superFunc, byPlayer)
    if not superFunc(self, byPlayer) then
        return false
    end
    local spec = self[SPEC]
    if spec ~= nil and spec.isPallet then
        return self:getTotalMass() <= ADS_Config.USED_FLUIDS.MAX_CARRY_MASS_KG / 1000
    end
    return true
end

--- Belts follow the remaining cargo, including a single loose part.
function ADS_ConsumablePack.getMeshNodes(self, superFunc)
    local nodes = {}
    local spec = self[SPEC]
    local baseNodes = superFunc(self)
    if spec == nil or spec.isPallet ~= false then
        for _, node in ipairs(baseNodes) do
            table.insert(nodes, node)
        end
    end
    if spec ~= nil and spec.grades ~= nil and #spec.grades > 0 then
        local gradeIndex, _, amount = ADS_ConsumablePack.getSelection(self)
        local grade = spec.grades[gradeIndex]
        if spec.isPallet then
            for i = 1, math.min(amount, #grade.slots) do
                for _, node in ipairs(grade.slots[i].meshNodes) do
                    table.insert(nodes, node)
                end
            end
        else
            for _, node in ipairs(grade.singleMeshNodes) do
                table.insert(nodes, node)
            end
        end
    end
    return nodes
end

function ADS_ConsumablePack.isPack(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and vehicle[SPEC] ~= nil
end

function ADS_ConsumablePack.isCanisterPallet(vehicle)
    return ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC].looseItemFilename ~= nil
end

--- Filled stock still on the carrier; extracted canisters own their own fill state.
function ADS_ConsumablePack.getCanisterPalletCargo(vehicle)
    if not ADS_ConsumablePack.isCanisterPallet(vehicle)
        or not ADS_ConsumablePack.isExtractablePallet(vehicle) then return nil end
    local spec = vehicle[SPEC]
    local _, quality, count = ADS_ConsumablePack.getSelection(vehicle)
    return spec.looseItemFilename, spec.litersPerItem, quality, count
end

--- Only loose parts use the ADS firm grip; targeting a loaded pallet extracts cargo.
function ADS_ConsumablePack.isGrippable(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    return spec ~= nil and not spec.isPallet and spec.remainingCount == 1 and spec.handToolFilename ~= nil
        and spec.chargerSource == nil
end

function ADS_ConsumablePack.isBattery(vehicle)
    return ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC].targetId == "battery"
end

--- An empty base can be removed only after the last extraction has finished.
function ADS_ConsumablePack.isEmptyPallet(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    return spec ~= nil and spec.isPallet and spec.remainingCount == 0 and not spec.extractionPending
end

function ADS_ConsumablePack.isExtractablePallet(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    return spec ~= nil and spec.isPallet and spec.remainingCount > 0 and not spec.extractionPending
end

function ADS_ConsumablePack.getHandToolFilename(vehicle)
    return ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC].handToolFilename or nil
end

--- Optional node of a hand proxy: a mapping the proxy does not define (the
--- bare air filter has no labels) is nil instead of an "Index not found" error.
local function getHandNode(handTool, mappingId)
    if handTool.i3dMappings == nil or handTool.i3dMappings[mappingId] == nil then
        return nil
    end
    return I3DUtil.indexToObject(handTool.components, mappingId, handTool.i3dMappings)
end

--- Shows the grade and quality label of the gripped part on its hand proxy
--- (i3dMappings "grade_<S|M|L>" and optional "grade_<S|M|L>_labels").
function ADS_ConsumablePack.applyHandVisuals(handTool, vehicle)
    if not ADS_ConsumablePack.isPack(vehicle) or handTool == nil or handTool.components == nil
        or ADS_Utils.isHeadlessServer() then
        return
    end
    local spec = vehicle[SPEC]
    local gradeIndex, quality = ADS_ConsumablePack.getSelection(vehicle)
    local tierSuffix = TIER_SUFFIXES[quality] or "original"
    for i, grade in ipairs(spec.grades) do
        local visible = i == gradeIndex
        local node = getHandNode(handTool, "grade_" .. grade.name)
        setNodeVisibility(node, visible)
        local labels = getHandNode(handTool, "grade_" .. grade.name .. "_labels")
        setLabels(labels, tierSuffix, visible)
    end
    local settings = getConditionVisualSettings(spec)
    local handSpec = handTool[HAND_TOOL_SPEC]
    if handTool.isClient and settings ~= nil and handSpec ~= nil then
        if handSpec.conditionVisuals == nil then
            handSpec.conditionVisuals = { nodes = {} }
            for _, grade in ipairs(spec.grades) do
                local node = getHandNode(handTool, "grade_" .. grade.name)
                local labels = getHandNode(handTool, "grade_" .. grade.name .. "_labels")
                collectConditionNodes(node, labels, handSpec.conditionVisuals.nodes, true)
            end
        end
        spec.conditionHandTool = handTool
        applyConditionToNodes(handSpec.conditionVisuals, vehicle, settings)
    end
end

function ADS_ConsumablePack.applyConfiguration(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil or #spec.grades == 0 then
        return
    end

    local gradeIndex, quality, amount = ADS_ConsumablePack.getSelection(vehicle)
    local tierSuffix = TIER_SUFFIXES[quality] or "original"
    local onPallet = spec.isPallet

    setNodeVisibility(spec.palletNode, onPallet)
    setNodeVisibility(spec.stacksNode, onPallet)
    local allowCompoundToggle = spec.compoundLocked ~= true
    setCollisions(spec.palletCollisions, onPallet, allowCompoundToggle)

    for i, grade in ipairs(spec.grades) do
        local isGrade = i == gradeIndex
        local showSingle = isGrade and not onPallet
        setNodeVisibility(grade.single, showSingle)
        setLabels(grade.singleLabels, tierSuffix, showSingle)
        setCollisions(grade.singleCollisions, showSingle, allowCompoundToggle)

        setNodeVisibility(grade.stack, isGrade and onPallet)
        for s, slot in ipairs(grade.slots) do
            local showSlot = isGrade and onPallet and s <= amount
            setNodeVisibility(slot.node, showSlot)
            setLabels(slot.labels, tierSuffix, showSlot)
            setCollisions(slot.collisions, showSlot, allowCompoundToggle)
        end
    end

    local grade = spec.grades[gradeIndex]
    if not onPallet and not spec.singleMountConfigured and grade.size ~= nil
        and spec.mountTriggerSize ~= nil and spec.mountTrigger ~= nil and spec.mountTrigger ~= 0 then
        -- The shared scene contains a pallet-sized trigger. A loose part must
        -- only engage forks beneath its own footprint.
        local size, original = grade.size, spec.mountTriggerSize
        setScale(spec.mountTrigger, size[1] / original[1], size[2] / original[2], size[3] / original[3])
        setTranslation(spec.mountTrigger, 0, size[2] * 0.5, 0)
        spec.singleMountConfigured = true
    end
    if not onPallet and vehicle.spec_mountable ~= nil then
        -- Match the loose-canister mounting rules instead of the pallet reach.
        local mountable = vehicle.spec_mountable
        mountable.additionalMountDistance = 0.35
        mountable.dynamicMountTriggerForceAcceleration = 4
        mountable.dynamicMountJointLimitToRotY = false
        mountable.dynamicMountJointTransY = grade.size ~= nil and grade.size[2] * 0.5 or 0.1
    end
    local massKg = grade.mass * math.min(amount, math.max(#grade.slots, 1)) + (onPallet and PALLET_MASS_KG or 0)
    if not onPallet then
        massKg = math.max(massKg, LOOSE_PART_MIN_PHYSICS_MASS_KG)
        if grade.size ~= nil and vehicle.size ~= nil then
            -- The shared XML size and centre of mass describe the pallet.
            vehicle.size.width, vehicle.size.height, vehicle.size.length = grade.size[1], grade.size[2], grade.size[3]
        end
    end
    local component = vehicle.components ~= nil and vehicle.components[1] or nil
    if component ~= nil and component.node ~= nil and component.node ~= 0 then
        component.defaultMass = massKg / 1000
        -- MoreRealistic keeps a separate base mass for its updateMass override.
        if component.mrDefaultMass ~= nil then
            component.mrDefaultMass = component.defaultMass
        end
        setMass(component.node, component.defaultMass)
        if not onPallet and grade.size ~= nil and vehicle.isServer then
            -- The XML value (0.1 m, meant for the pallet) sits at 75 % of the
            -- S filter's height: the part rocked and settled at an angle. The
            -- part's origin is its bottom face, so the centre is half its height.
            component.centerOfMass = { 0, grade.size[2] * 0.5, 0 }
            setCenterOfMass(component.node, 0, grade.size[2] * 0.5, 0)
        end
        if vehicle.setMassDirty ~= nil then
            vehicle:setMassDirty()
        end
    end
    applyConditionVisuals(vehicle)
end

--- Removed parts have their own resale value; the source only retains its stock.
function ADS_ConsumablePack.getSellPrice(self, superFunc)
    local spec = self[SPEC]
    if ADS_PartsShop ~= nil and ADS_PartsShop.getResaleInfo ~= nil then
        local info = ADS_PartsShop.getResaleInfo(self)
        return info ~= nil and info.value or 0
    end
    local price = superFunc(self)
    if spec ~= nil and spec.isPallet then
        return price * math.clamp(spec.remainingCount / getConfiguredAmount(self), 0, 1)
    end
    return price
end

-- ==========================================================
--                       PALLET EXTRACTION
-- ==========================================================

local function onExtractedPartLoaded(_, vehicles, loadingState, arguments)
    local pallet = arguments.pallet
    local spec = pallet ~= nil and not pallet.isDeleted and pallet[SPEC] or nil
    if spec ~= nil then
        spec.extractionPending = false
    end

    local part = vehicles ~= nil and vehicles[1] or nil
    if loadingState ~= VehicleLoadingState.OK or part == nil or part.isDeleted then
        if part ~= nil and not part.isDeleted then
            part:delete()
        end
        ADS_Canisters.sendFeedback(arguments.player, arguments.connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        return
    end

    if spec == nil or spec.remainingCount <= 0 then
        part:delete()
        ADS_Canisters.sendFeedback(arguments.player, arguments.connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        return
    end

    local player = arguments.player
    local canAccess = player ~= nil and player.isDeleted ~= true
    local mission = g_currentMission
    if canAccess and mission ~= nil and mission.accessHandler ~= nil then
        canAccess = mission.accessHandler:canPlayerAccess(pallet, player)
    end
    local px, py, pz = nil, nil, nil
    if canAccess and player.getPosition ~= nil then
        px, py, pz = player:getPosition()
    end
    if canAccess and px == nil and player.rootNode ~= nil and player.rootNode ~= 0 then
        px, py, pz = getWorldTranslation(player.rootNode)
    end
    local x, y, z = getWorldTranslation(pallet.rootNode)
    local settings = ADS_Config ~= nil and ADS_Config.HAND_TOOLS or nil
    local maxDistance = tonumber(settings ~= nil and settings.CANISTER_GRIP_MAX_DISTANCE) or 3
    canAccess = canAccess and px ~= nil
        and MathUtil.vector3Length(px - x, py - y, pz - z) <= maxDistance
        and pallet.dynamicMountObject == nil and pallet.tensionMountObject == nil
    if not canAccess then
        part:delete()
        ADS_Canisters.sendFeedback(player, arguments.connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        return
    end

    ADS_ServiceMaterial.setCost(part, 0)
    ADS_ServiceMaterial.transferCost(pallet, part, 1, spec.remainingCount)
    spec.remainingCount = spec.remainingCount - 1
    ADS_ConsumablePack.applyConfiguration(pallet)
    pallet:raiseDirtyFlags(spec.dirtyFlag)

    -- A failed proxy load leaves the registered loose part next to the player,
    -- so the successful extraction is never lost and can be retried.
    ADS_Canisters.gripServer(arguments.player, part, arguments.connection)
end

--- Where a new loose part appears for a player (it is taken into the hands
--- right away, so only the grip distance matters).
local function getPartSpawnPosition(player)
    if player.rootNode ~= nil and player.rootNode ~= 0 then
        return localToWorld(player.rootNode, 0.8, 0.5, 0.6)
    elseif player.getPosition ~= nil then
        local px, py, pz = player:getPosition()
        if px ~= nil then
            return px + 0.8, py + 0.5, pz
        end
    end
    return nil, nil, nil
end

--- Server-authoritative extraction of one new loose part from a pallet.
function ADS_ConsumablePack.extractPartServer(player, pallet, connection)
    if g_server == nil or player == nil or not ADS_ConsumablePack.isExtractablePallet(pallet) then
        return false
    end

    local spec = pallet[SPEC]
    spec.extractionPending = true

    local spawnX, spawnY, spawnZ = getPartSpawnPosition(player)
    if spawnX == nil then
        spec.extractionPending = false
        return false
    end

    local configurations = {
        design = getConfigId(pallet, "design"),
        design2 = getConfigId(pallet, "design2"),
        multipleItemPurchaseAmount = getSingleAmountConfigIdByFilename(pallet.configFileName)
    }
    if spec.looseItemFilename ~= nil then
        configurations = { fillUnit = getConfigId(pallet, "fillUnit") or 2 }
    end
    local data = VehicleLoadingData.new()
    data:setFilename(spec.looseItemFilename or pallet.configFileName)
    data:setConfigurations(configurations)
    data:setPosition(spawnX, spawnY, spawnZ)
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setOwnerFarmId(pallet:getOwnerFarmId())
    data:load(onExtractedPartLoaded, ADS_ConsumablePack, {
        player = player,
        pallet = pallet,
        connection = connection
    })
    return true
end

--- Server: the own workshop staff takes one part from the workshop storage
--- (D1). A pallet loses one part, a single loose part is used up. Returns the
--- part state with its source farm and battery clock, plus the outstanding
--- purchase cost, or nil.
function ADS_ConsumablePack.takePartServer(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    if spec == nil or spec.looseItemFilename ~= nil or not vehicle.isServer
        or (not spec.isPallet and (vehicle.markedForDeletion or vehicle.isDeleting))
        or spec.remainingCount <= 0 or spec.extractionPending then
        return nil
    end
    local state = ADS_ConsumablePack.getPartState(vehicle)
    if state == nil then return nil end
    state.sourceFarmId = vehicle:getOwnerFarmId()
    if spec.targetId == "battery" then
        state.batteryStorageExposure = getBatteryStorageExposure()
    end
    if spec.isPallet then
        local cost = ADS_ServiceMaterial.consumeCost(vehicle, 1, spec.remainingCount)
        spec.remainingCount = spec.remainingCount - 1
        ADS_ConsumablePack.applyConfiguration(vehicle)
        vehicle:raiseDirtyFlags(spec.dirtyFlag)
        return state, cost
    end
    local cost = ADS_ServiceMaterial.consumeCost(vehicle, 1, 1)
    vehicle:delete()
    return state, cost
end

-- ==========================================================
--                  DISMANTLE INTO THE HANDS
-- ==========================================================

-- Part item of each dismantlable part kind (store XML, relative to the mod).
-- New parts are delivered as these items (the air filter in its box).
local MOD_DIRECTORY = g_currentModDirectory
local PART_ITEM_FILENAMES = {
    battery = "objects/battery/battery.xml",
    airFilter = "objects/airFilterBox/airFilterBox.xml"
}
-- A part that comes out of a vehicle has no packaging: the air filter is
-- the bare element. Kinds without an entry reuse PART_ITEM_FILENAMES.
local REMOVED_PART_ITEM_FILENAMES = {
    airFilter = "objects/airFilter/airFilter.xml"
}

-- Removals waiting for their part item to load: [vehicle][consumableKey].
local pendingDismantles = setmetatable({}, { __mode = "k" })

local function indexOf(list, value)
    for index, entry in ipairs(list) do
        if entry == value then
            return index
        end
    end
    return nil
end

local function setDismantlePending(vehicle, consumableKey, isPending)
    local entries = pendingDismantles[vehicle]
    if entries == nil then
        if not isPending then
            return
        end
        entries = {}
        pendingDismantles[vehicle] = entries
    end
    entries[consumableKey] = isPending or nil
end

--- Store configurations of the single part that matches the installed one:
--- the vehicle's grade and the installed quality.
local function getDismantledPartConfigurations(filename, snapshot)
    local grade = snapshot.grade ~= nil and string.upper(tostring(snapshot.grade)) or nil
    local design = indexOf(ADS_Canisters.GRADE_BY_DESIGN_CONFIG, grade)
    if design == nil then
        return nil
    end

    local quality = snapshot.quality ~= nil and string.upper(tostring(snapshot.quality)) or "ORIGINAL"
    return {
        design = design,
        design2 = indexOf(ADS_Canisters.QUALITY_BY_FILL_UNIT_CONFIG, quality) or 2,
        multipleItemPurchaseAmount = getSingleAmountConfigIdByFilename(filename)
    }
end

local function isWithinVehicleReach(player, vehicle)
    local settings = ADS_Config ~= nil and ADS_Config.HAND_TOOLS or nil
    local maxDistance = tonumber(settings ~= nil and settings.CANISTER_POUR_MAX_VEHICLE_DISTANCE) or 6
    return player.rootNode ~= nil and player.rootNode ~= 0
        and vehicle:getDistanceToNode(player.rootNode) <= maxDistance
end

--- Why the player cannot take the installed part out into the hands, as an
--- ADS_Canisters.FEEDBACK code. Point requests use anchor reach instead of dialog/body reach.
function ADS_ConsumablePack.getDismantleBlockFeedback(player, vehicle, consumableKey, atPoint)
    local feedback = ADS_Canisters.FEEDBACK
    if vehicle == nil or vehicle.isDeleted or (PART_ITEM_FILENAMES[consumableKey] == nil
        and (atPoint or not ADS_Consumables.isFieldFilter(consumableKey))) then
        return feedback.INSTALL_BLOCK_BASE + ADS_Consumables.PART_BLOCK_REASONS.NOT_APPLICABLE
    end
    if player == nil or player.isDeleted or (not atPoint and not ADS_Config.isSimplifiedServiceEnabled()) then
        return feedback.PART_UNAVAILABLE
    end

    local reason = ADS_Consumables.getPartRemoveBlockReason(vehicle, consumableKey, player)
    if reason ~= nil then
        return feedback.INSTALL_BLOCK_BASE + reason
    end

    if not ADS_Canisters.canTakeIntoHands(player) then
        return feedback.PART_HANDS_FULL
    end

    if not atPoint and not isWithinVehicleReach(player, vehicle) then
        return feedback.PART_UNAVAILABLE
    end

    return nil
end

-- Point actions share the dialog's removal rules and add hands-on reach.
function ADS_ConsumablePack.getDismantlePointBlockKey(player, vehicle, consumableKey)
    if player == nil or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or not ADS_ServicePoints.canAccess(vehicle, player) then
        return "ads_service_point_unavailable"
    end
    local _, offset = ADS_ServicePoints.getInspectionPointOffset(vehicle, consumableKey)
    if offset == nil or not ADS_ServicePoints.isDrainWithinReach(vehicle, offset, getWorldTranslation(player.rootNode)) then
        return "ads_service_point_unavailable"
    end
    local reason = ADS_Consumables.getPartRemoveBlockReason(vehicle, consumableKey, player)
    if reason ~= nil then return ADS_Consumables.getPartBlockTextKey(reason) end
    if not ADS_Canisters.canTakeIntoHands(player) then return "ads_part_hands_full" end
end

local function onPartItemLoaded(_, vehicles, loadingState, arguments)
    local vehicle, consumableKey = arguments.vehicle, arguments.consumableKey
    local player, connection = arguments.player, arguments.connection
    local partState = arguments.partState
    if partState == nil then
        setDismantlePending(vehicle, consumableKey, false)
    end

    local part = vehicles ~= nil and vehicles[1] or nil
    local playerGone = player == nil or player.isDeleted == true
    if loadingState ~= VehicleLoadingState.OK or part == nil or part.isDeleted
        or (playerGone and arguments.partState == nil) then
        -- A dismantle whose player left keeps the part in the vehicle.
        if part ~= nil and not part.isDeleted then
            part:delete()
        end
        if not playerGone then
            ADS_Canisters.sendFeedback(player, connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        end
        return
    end

    if playerGone then
        -- The replaced part already left the vehicle: it stays on the ground
        -- with its state instead of going into the hands of a gone player.
        ADS_ConsumablePack.setPartState(part, partState)
        return
    end

    -- A dismantle only takes the part out once the item exists; the rules
    -- run again because the world may have changed while it loaded. A
    -- replaced part (partState given) already left the vehicle.
    if partState == nil then
        local feedback = ADS_ConsumablePack.getDismantleBlockFeedback(player, vehicle, consumableKey, arguments.atPoint)
        if feedback == nil and ADS_Consumables.getRemovedPartFarmId(vehicle, player) ~= arguments.farmId then
            feedback = ADS_Canisters.FEEDBACK.PART_UNAVAILABLE
        end
        if feedback == nil and arguments.atPoint
            and ADS_ConsumablePack.getDismantlePointBlockKey(player, vehicle, consumableKey) ~= nil then
            feedback = ADS_Canisters.FEEDBACK.PART_UNAVAILABLE
        end
        if feedback == nil then
            local reason
            partState, reason = ADS_Consumables.removePartToState(vehicle, consumableKey, player)
            if partState == nil then
                feedback = ADS_Canisters.FEEDBACK.INSTALL_BLOCK_BASE
                    + (reason or ADS_Consumables.PART_BLOCK_REASONS.NOT_APPLICABLE)
            end
        end

        if feedback ~= nil then
            part:delete()
            ADS_Canisters.sendFeedback(player, connection, feedback)
            return
        end

        if ADS_ConsumableActionEvent ~= nil then
            ADS_ConsumableActionEvent.broadcastRemoval(vehicle, consumableKey)
            ADS_ConsumableActionEvent.refreshDialogs(vehicle)
        end
    end

    ADS_ConsumablePack.setPartState(part, partState)

    -- A failed grip (hands taken meanwhile) leaves the part next to the
    -- player with its state, so nothing is lost.
    ADS_Canisters.gripServer(player, part, connection)
end

--- Server: loads the single part item matching snapshot (grade, quality)
--- next to the player. partState nil = dismantle (taken out on load),
--- otherwise the state of a part that already left the vehicle.
local function loadPartItem(player, vehicle, consumableKey, snapshot, partState, connection, position, atPoint)
    local feedbackCodes = ADS_Canisters.FEEDBACK
    local itemFilename = REMOVED_PART_ITEM_FILENAMES[consumableKey] or PART_ITEM_FILENAMES[consumableKey]
    local filename = itemFilename ~= nil and Utils.getFilename(itemFilename, MOD_DIRECTORY) or nil
    local configurations = filename ~= nil and snapshot ~= nil
        and getDismantledPartConfigurations(filename, snapshot) or nil
    if configurations == nil then
        return feedbackCodes.INSTALL_BLOCK_BASE + ADS_Consumables.PART_BLOCK_REASONS.NOT_APPLICABLE
    end

    local spawnX, spawnY, spawnZ
    if position ~= nil then
        spawnX, spawnY, spawnZ = position[1], position[2], position[3]
    else
        spawnX, spawnY, spawnZ = getPartSpawnPosition(player)
    end
    if spawnX == nil then
        return feedbackCodes.PART_UNAVAILABLE
    end

    local data = VehicleLoadingData.new()
    data:setFilename(filename)
    data:setConfigurations(configurations)
    data:setPosition(spawnX, spawnY, spawnZ)
    data:setPropertyState(VehiclePropertyState.OWNED)
    local farmId = ADS_Consumables.getRemovedPartFarmId(vehicle, player)
    data:setOwnerFarmId(farmId)
    data:load(onPartItemLoaded, ADS_ConsumablePack, {
        player = player,
        vehicle = vehicle,
        farmId = farmId,
        consumableKey = consumableKey,
        partState = partState,
        connection = connection,
        atPoint = atPoint
    })
    return nil
end

--- Server: returns an already replaced part at the consumed stock item's
--- position (or beside a remaining pallet), without a player grip.
function ADS_ConsumablePack.spawnRemovedPartServer(vehicle, consumableKey, partState, position)
    if g_server == nil or vehicle == nil or not vehicle.isServer or partState == nil or position == nil then
        return false
    end
    return loadPartItem(nil, vehicle, consumableKey, partState, partState, nil, position) == nil
end

--- Server: takes the installed part out into the player's hands.
function ADS_ConsumablePack.dismantleToHandServer(player, vehicle, consumableKey, connection, atPoint)
    if g_server == nil or player == nil then
        return false
    end

    local feedback = ADS_ConsumablePack.getDismantleBlockFeedback(player, vehicle, consumableKey, atPoint)
    if feedback == nil and atPoint
        and ADS_ConsumablePack.getDismantlePointBlockKey(player, vehicle, consumableKey) ~= nil then
        feedback = ADS_Canisters.FEEDBACK.PART_UNAVAILABLE
    end
    if feedback == nil and ADS_Consumables.isFieldFilter(consumableKey) then
        if ADS_FieldFilters.removeToHandsServer(vehicle, consumableKey, player, connection) then return true end
        feedback = ADS_Canisters.FEEDBACK.PART_UNAVAILABLE
    end
    if feedback == nil and pendingDismantles[vehicle] ~= nil
        and pendingDismantles[vehicle][consumableKey] then
        feedback = ADS_Canisters.FEEDBACK.PART_UNAVAILABLE
    end

    if feedback == nil then
        feedback = loadPartItem(player, vehicle, consumableKey,
            ADS_Consumables.extractPartState(vehicle, consumableKey), nil, connection, nil, atPoint)
        if feedback == nil then
            setDismantlePending(vehicle, consumableKey, true)
            return true
        end
    end

    ADS_Canisters.sendFeedback(player, connection, feedback)
    return false
end

--- Server: hands a part that was replaced (already out of the vehicle) to
--- the player. partState: ADS_Consumables.extractPartState taken before the
--- replacement (grade, quality and state).
function ADS_ConsumablePack.spawnPartIntoHandsServer(player, vehicle, consumableKey, partState, connection)
    if g_server == nil or player == nil or vehicle == nil or partState == nil then
        return false
    end

    local feedback = loadPartItem(player, vehicle, consumableKey, partState, partState, connection)
    if feedback ~= nil then
        ADS_Canisters.sendFeedback(player, connection, feedback)
        return false
    end
    return true
end

--- Client: asks for the installed part to be taken out into the hands.
function ADS_ConsumablePack.requestDismantleToHand(vehicle, consumableKey, atPoint)
    if not atPoint and not ADS_Config.isSimplifiedServiceEnabled() then return false end
    if atPoint and ADS_ConsumablePack.getDismantlePointBlockKey(g_localPlayer, vehicle, consumableKey) ~= nil then
        return false
    end
    if ADS_Audio ~= nil then
        -- The removal sound belongs to the vehicle that loses the part (the
        -- drain sound of ADS_ConsumableActionEvent follows the same rule).
        ADS_Audio.play(vehicle, "vehicle.partRemoval")
    end

    if g_server ~= nil then
        return ADS_ConsumablePack.dismantleToHandServer(g_localPlayer, vehicle, consumableKey, nil, atPoint)
    end

    ADS_CanisterEvent.sendDismantleRequest(vehicle, consumableKey, atPoint)
    return true
end

-- ==========================================================
--                      NEW PART DELIVERY
-- ==========================================================

local function onNewPartLoaded(_, vehicles, loadingState, arguments)
    if loadingState ~= VehicleLoadingState.OK or vehicles == nil or vehicles[1] == nil then
        Logging.warning("ADS: Failed to deliver a new %s part (%s)",
            tostring(arguments.consumableKey), tostring(loadingState))
        for _, vehicle in ipairs(vehicles or {}) do
            if not vehicle.isDeleted then
                vehicle:delete()
            end
        end
        if arguments.callback ~= nil then
            arguments.callback(nil)
        end
        return
    end
    if arguments.callback ~= nil then
        arguments.callback(vehicles[1])
    end
end

--- Store XML filename and configurations of one loose graded part, or nil.
function ADS_ConsumablePack.getNewPartSpawnSpec(consumableKey, grade, quality, unboxed)
    local item = unboxed and REMOVED_PART_ITEM_FILENAMES[consumableKey] or PART_ITEM_FILENAMES[consumableKey]
    local filename = item ~= nil and Utils.getFilename(item, MOD_DIRECTORY) or nil
    if filename == nil or indexOf(ADS_Canisters.QUALITY_BY_FILL_UNIT_CONFIG, quality) == nil then
        return nil
    end
    local configurations = getDismantledPartConfigurations(filename, {grade = grade, quality = quality})
    if configurations == nil then
        return nil
    end
    return filename, configurations
end

--- Server only: delivers one loose part (battery, air filter) of a size
--- grade and quality. Options: unboxed (returned filter), farmId, cost
--- (purchase cost carried by the part, ADS_ServiceMaterial), atStore (a free
--- shop delivery place, falling back to position), position {x, y, z[, rotY]},
--- callback(part or nil) once loaded. The caller charges the farm. Returns false
--- for an unknown part, grade or quality, or when there is nowhere to put it.
function ADS_ConsumablePack.spawnNewPartServer(consumableKey, grade, quality, options)
    options = options or {}
    if g_server == nil then
        return false
    end
    local filename, configurations = ADS_ConsumablePack.getNewPartSpawnSpec(consumableKey, grade, quality, options.unboxed)
    if filename == nil then
        return false
    end

    local data = VehicleLoadingData.new()
    data:setFilename(filename)
    data:setConfigurations(configurations)
    if options.cost ~= nil and ADS_ServiceMaterial ~= nil then
        data:setCustomParameter(ADS_ServiceMaterial.LOAD_PARAMETER, math.max(tonumber(options.cost) or 0, 0))
    end
    if not (options.atStore and ADS_Utils.setStoreDeliveryPlace(data)) then
        local position = options.position
        if position == nil then
            return false
        end
        if options.atStore then
            Logging.warning("ADS: No free shop delivery place, part placed beside the vehicle")
        end
        data:setPosition(position[1], position[2], position[3])
        if position[4] ~= nil and data.setRotation ~= nil then
            data:setRotation(0, position[4], 0)
        end
    end
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setOwnerFarmId(options.farmId)
    data:load(onNewPartLoaded, ADS_ConsumablePack, {consumableKey = consumableKey, callback = options.callback})
    return true
end

-- ==========================================================
--                         PART STATE
-- ==========================================================

--- A loose filter exposed to the blower. A gripped part is parked elsewhere
--- behind its proxy and cannot be cleaned at that hidden physical position.
function ADS_ConsumablePack.getAirFilterCleaningState(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    if spec == nil or spec.targetId ~= "airFilter" or spec.isPallet
        or spec.remainingCount ~= 1
        or (ADS_Canisters.isParked ~= nil and ADS_Canisters.isParked(vehicle)) then
        return nil
    end
    return spec.state
end

--- Called only after the blower validates the carrier, access and reach.
--- Preserve purchase cost: cleaning is not a part transfer or replacement.
function ADS_ConsumablePack.cleanAirFilterServer(vehicle, dt)
    local state = ADS_ConsumablePack.getAirFilterCleaningState(vehicle)
    if state == nil or not vehicle.isServer then return false end
    ADS_Consumables.normalizeAirFilterState(state)
    local speed = math.max(tonumber(ADS_Config.CONSUMABLES.AIR_FILTER_CLEANING_SPEED) or 0, 0)
    local clogging = math.max(state.permanentClogging,
        state.clogging - speed * math.max(tonumber(dt) or 0, 0) / 1000)
    if clogging >= state.clogging then return false end
    state.clogging = clogging
    vehicle:raiseDirtyFlags(vehicle[SPEC].dirtyFlag)
    applyConditionVisuals(vehicle)
    return true
end

-- ----------------------------------------------------------
--                     CHARGING A LOOSE BATTERY
-- ----------------------------------------------------------

--- A loose battery the mobile charger can charge: a single part on the
--- ground, not on a pallet and not parked behind a firm-grip proxy.
function ADS_ConsumablePack.getBatteryChargingState(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    if spec == nil or spec.targetId ~= "battery" or spec.isPallet
        or spec.remainingCount ~= 1
        or (ADS_Canisters.isParked ~= nil and ADS_Canisters.isParked(vehicle)) then
        return nil
    end
    settleLooseBattery(vehicle, spec)
    return spec.state
end

--- Server: the charge reached by ADS_Electrical.chargeLooseBatteryServer.
--- Charging keeps the part's purchase cost, like cleaning a filter.
function ADS_ConsumablePack.setBatteryChargeServer(vehicle, soc)
    local state = ADS_ConsumablePack.getBatteryChargingState(vehicle)
    if state == nil or not vehicle.isServer then return false end
    soc = sanitizeStateValue(soc, state.soc)
    if soc == state.soc then return false end
    state.soc = soc
    local spec = vehicle[SPEC]
    spec.batteryStorageSyncedSoc = soc
    vehicle:raiseDirtyFlags(spec.dirtyFlag)
    return true
end

local function findChildByName(node, name)
    if node == nil or node == 0 then return nil end
    if getName(node) == name then return node end
    for i = 0, getNumOfChildren(node) - 1 do
        local found = findChildByName(getChildAt(node, i), name)
        if found ~= nil then return found end
    end
    return nil
end

--- "chargerClamps" of the shown grade (the clamp pair on its posts), or nil.
local function getChargerClampsNode(vehicle)
    local spec = vehicle[SPEC]
    local grade = spec.grades[(ADS_ConsumablePack.getSelection(vehicle))]
    if grade == nil then return nil end
    if grade.chargerClamps == nil then
        grade.chargerClamps = findChildByName(grade.single, "chargerClamps") or false
    end
    return grade.chargerClamps or nil
end

--- Every peer: the mobile charger connected to this battery (nil = none).
--- Shows its clamps on the posts and blocks the firm grip meanwhile.
function ADS_ConsumablePack.setChargerSource(vehicle, source)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    if spec == nil or spec.targetId ~= "battery" then return end
    if spec.chargerSource ~= source then
        settleLooseBattery(vehicle, spec)
        if source == nil and isStoredBattery(vehicle, spec) then spec.batteryStorageAir = batteryStorageAir(vehicle) end
    end
    spec.chargerSource = source
    local gradeIndex = ADS_ConsumablePack.getSelection(vehicle)
    for i, grade in ipairs(spec.grades) do
        if grade.chargerClamps == nil then
            grade.chargerClamps = findChildByName(grade.single, "chargerClamps") or false
        end
        if grade.chargerClamps then
            setVisibility(grade.chargerClamps, source ~= nil and i == gradeIndex)
        end
    end
end

function ADS_ConsumablePack.getChargerSource(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    return spec ~= nil and spec.chargerSource or nil
end

--- Asset node at the centre of the selected loose battery post.
function ADS_ConsumablePack.getBatteryTerminalNode(vehicle, positive)
    if not ADS_ConsumablePack.isPack(vehicle) then return nil end
    return findChildByName(getChargerClampsNode(vehicle), positive and "clampPos" or "clampNeg")
end

--- Where a charger lead enters the clamp on the + or - post ("cableEnd").
function ADS_ConsumablePack.getChargerCableEnd(vehicle, positive)
    local clamp = ADS_ConsumablePack.getBatteryTerminalNode(vehicle, positive)
    return findChildByName(clamp, "cableEnd") or clamp
end

function ADS_ConsumablePack.getPartTargetId(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    if spec ~= nil and spec.looseItemFilename == nil then return spec.targetId end
end

local function isRemovedAirFilterItem(vehicle)
    local filename = vehicle ~= nil and vehicle.configFileName or nil
    return type(filename) == "string"
        and string.find(string.lower(filename), "airfilter[/\\]airfilter%.xml$") ~= nil
end

--- Normalized 0..1 condition of the part carried by this pack (battery health
--- or 1 - effective air-filter clogging). Pallets hold new parts (1.0).
function ADS_ConsumablePack.getPartCondition(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    if spec == nil or spec.looseItemFilename ~= nil then
        return nil
    end
    if spec.isPallet then
        return 1.0
    end
    if spec.targetId == "battery" then
        return sanitizeStateValue(spec.state.health, 1)
    elseif spec.targetId == "airFilter" then
        local clogging = sanitizeStateValue(spec.state.clogging, 0)
        local permanentClogging = sanitizeStateValue(spec.state.permanentClogging, clogging)
        return 1 - math.max(clogging, permanentClogging)
    end
    return 1.0
end

--- Whether a loose part is used rather than new shop stock.
function ADS_ConsumablePack.isUsed(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    if spec == nil or spec.looseItemFilename ~= nil or spec.isPallet then
        return false
    end
    if spec.targetId == "airFilter" then
        if isRemovedAirFilterItem(vehicle) then
            return true
        end
        if ADS_Consumables ~= nil and ADS_Consumables.isUsedAirFilter ~= nil
            and ADS_Consumables.isUsedAirFilter(spec.state) then
            return true
        end
        local clogging = sanitizeStateValue(spec.state.clogging, 0)
        local permanentClogging = sanitizeStateValue(spec.state.permanentClogging, clogging)
        return math.max(clogging, permanentClogging) > 0.0001
    elseif spec.targetId == "battery" then
        return sanitizeStateValue(spec.state.health, 1) < 0.9999
    end
    return false
end

--- State of the part carried by this item. Grade and quality come from the
--- shop configurations; the stored values only cover the part kind itself
--- (battery: health and soc, air filter: current and permanent clogging).
function ADS_ConsumablePack.getPartState(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    if spec == nil or spec.looseItemFilename ~= nil then
        return nil
    end
    settleLooseBattery(vehicle, spec)
    local gradeIndex, quality = ADS_ConsumablePack.getSelection(vehicle)
    return {
        targetId = spec.targetId,
        grade = ADS_Canisters.GRADE_BY_DESIGN_CONFIG[gradeIndex],
        quality = quality,
        condition = ADS_ConsumablePack.getPartCondition(vehicle),
        isUsed = ADS_ConsumablePack.isUsed(vehicle),
        health = spec.state.health,
        soc = spec.state.soc,
        clogging = spec.state.clogging,
        permanentClogging = spec.state.permanentClogging
    }
end

--- Applies a part state and synchronizes it. Only the server changes state.
function ADS_ConsumablePack.setPartState(vehicle, state, remainingCost)
    if vehicle == nil or state == nil or not vehicle.isServer then
        return false
    end
    local spec = vehicle[SPEC]
    if spec == nil then
        return false
    end
    settleLooseBattery(vehicle, spec)
    for _, field in ipairs(getStateFields(spec)) do
        local fallback = field == "permanentClogging" and state.clogging or spec.state[field]
        spec.state[field] = sanitizeStateValue(state[field], fallback)
    end
    if spec.targetId == "airFilter" then ADS_Consumables.normalizeAirFilterState(spec.state) end
    if spec.targetId == "battery" then spec.batteryStorageSyncedSoc = spec.state.soc end
    -- Removed parts have already been expensed. Unfitted stock keeps its cost.
    ADS_ServiceMaterial.setCost(vehicle, remainingCost or 0)
    vehicle:raiseDirtyFlags(spec.dirtyFlag)
    applyConditionVisuals(vehicle)
    return true
end

-- ==========================================================
--                     SAVEGAME AND STREAMS
-- ==========================================================

--- Writes at `key`, which is "vehicles.vehicle(?).<mod>.adsConsumablePack",
--- and reads back through loadPartState at the same key.
function ADS_ConsumablePack:saveToXMLFile(xmlFile, key)
    savePartState(self, xmlFile, key)
end

function ADS_ConsumablePack:onWriteStream(streamId, connection)
    settleLooseBattery(self, self[SPEC])
    writeState(self, streamId)
end

function ADS_ConsumablePack:onReadStream(streamId, connection)
    readState(self, streamId)
    ADS_ConsumablePack.applyConfiguration(self)
end

function ADS_ConsumablePack:onWriteUpdateStream(streamId, connection, dirtyMask)
    local spec = self[SPEC]
    if spec == nil or connection:getIsServer() then
        return
    end
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        writeState(self, streamId)
    end
end

function ADS_ConsumablePack:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then
        return
    end
    if streamReadBool(streamId) then
        readState(self, streamId)
        ADS_ConsumablePack.applyConfiguration(self)
    end
end

-- ==========================================================
--                     INFO PRESENTATION
-- ==========================================================

--- Title/value lines of a loose part for the info box and the hand tool
--- HUD. A loaded pallet holds only new parts, so there is nothing to show.
--- Visual condition matches pre-shift inspection; charge stays diagnostic state.
function ADS_ConsumablePack.getInfoLines(vehicle)
    local state = ADS_ConsumablePack.getPartState(vehicle)
    if state == nil or vehicle[SPEC].isPallet then
        return {}
    end

    local lines = {
        { title = g_i18n:getText("ads_part_info_size"), value = state.grade },
        { title = g_i18n:getText("ads_part_info_quality"),
          value = g_i18n:getText("ads_ws_quality_" .. (TIER_SUFFIXES[state.quality] or "original")) },
        { title = g_i18n:getText("ads_part_info_status"),
          value = g_i18n:getText(ADS_ConsumablePack.isUsed(vehicle) and "ads_wrench_part_used" or "ads_wrench_part_new") }
    }

    local titleKey = state.targetId == "battery" and "ads_part_info_condition" or "ads_part_info_clogging"
    table.insert(lines, {
        title = g_i18n:getText(titleKey),
        value = g_i18n:getText(ADS_Consumables.getVisualConditionKey(state.targetId, state))
    })

    return lines
end

local PALLET_TITLE_KEYS = {
    battery = "ads_infohud_pallet_battery",
    airFilter = "ads_infohud_pallet_airFilter"
}

--- Info box title (replaces the generic "Pallet", see ADS_Canisters):
--- a loaded pallet names what it carries, an emptied one says so, and a
--- loose part falls back to its store name (nil).
function ADS_ConsumablePack.getInfoBoxTitle(vehicle)
    local spec = ADS_ConsumablePack.isPack(vehicle) and vehicle[SPEC] or nil
    if spec == nil or not spec.isPallet then
        return nil
    end
    if spec.remainingCount <= 0 then
        return g_i18n:getText("ads_infohud_pallet_empty")
    end
    if spec.infoTitleKey ~= nil then
        return g_i18n:getText(spec.infoTitleKey)
    end
    local key = PALLET_TITLE_KEYS[spec.targetId]
    return key ~= nil and g_i18n:getText(key) or nil
end

--- Size, quality and part count of a loaded pallet. All parts on a pallet
--- are new and share the shop configuration.
local function getPalletInfoLines(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil or not spec.isPallet or spec.remainingCount <= 0 then
        return {}
    end
    local gradeIndex, quality = ADS_ConsumablePack.getSelection(vehicle)
    local size = ADS_Canisters.GRADE_BY_DESIGN_CONFIG[gradeIndex] or "-"
    if spec.litersPerItem ~= nil then
        local unit = g_i18n:getText("unit_literShort")
        size = ADS_Units.isMetric() and string.format("%g %s", spec.litersPerItem, unit)
            or ADS_Units.format(spec.litersPerItem, "l", unit, 1)
    end
    return {
        { title = g_i18n:getText("ads_part_info_size"), value = size },
        { title = g_i18n:getText("ads_part_info_quality"),
          value = g_i18n:getText("ads_ws_quality_" .. (TIER_SUFFIXES[quality] or "original")) },
        { title = g_i18n:getText("ads_part_info_count"), value = string.format("%d", spec.remainingCount) }
    }
end

--- Adds the carried part state (loose part) or the pallet contents below
--- the standard info box lines.
function ADS_ConsumablePack.showInfo(self, superFunc, box)
    superFunc(self, box)
    for _, line in ipairs(ADS_ConsumablePack.getInfoLines(self)) do
        box:addLine(line.title, line.value)
    end
    for _, line in ipairs(getPalletInfoLines(self)) do
        box:addLine(line.title, line.value)
    end
end
