-- ==========================================================
--                      FIELD SERVICE CASE
-- ==========================================================
-- The server owns the open state. ADS_VehicleToolBox stores small service
-- items in eight shared slots and retains the original world objects.
-- Stored tools are shown in their foam pockets by a visual copy of the hand
-- model in the stored tool's own colors (the battery tester in the lower
-- drawer). The same pockets serve the drawer of the service cart
-- and the Super Duty service body (updatePocketVisuals). The case shop
-- configuration adds the three main tools; cases from before physical tools
-- get them once (no #contents).
-- Guns from older saves occupy slots 5–7 until taken for the first time.
-- The same wheel serves the lockers (ADS_VehicleToolBox.isLocker: the field
-- service station and the tri-wall parts pallet): the functions used by the
-- wheel pass a locker on to its storage rules and show the slots of the
-- compartment on the player's side. Takes carry the item shown in the wheel.
-- Only a gun from an old save has no physical object until its first take.

ADS_ToolCase = ADS_ToolCase or {}

local M = ADS_ToolCase
local modDirectory = g_currentModDirectory
local modName = g_currentModName
local SPEC = "spec_" .. modName .. ".adsToolCase"
local GREASE_GUN_XML = "objects/greaseGun/greaseGunItem.xml"
local LEGACY_GUN_SLOTS = 3
local LEGACY_GUN_SLOT_OFFSET = 4
local GREASE_TYPES = {ADS_GREASE_LIZARD = true, ADS_GREASE_ORIGINAL = true, ADS_GREASE_PREMIUM = true}
local SAVE_PATH = "vehicles.vehicle(?)." .. modName .. ".adsToolCase.gun(?)"
local SAVE_BASE = "vehicles.vehicle(?)." .. modName .. ".adsToolCase"
-- Contents format: 2 = tools are physical items kept as parked items.
local CONTENTS_VERSION = 2
-- Pocket of each case tool (caseSlot order). paint: child path, from the hand
-- model's root, of each painted mesh named in the tool's paintNodes (its
-- hand XML i3dMappings without the leading component). Every pocket copy
-- takes the colors of the stored tool.
local TOOL_VISUALS = {
    {i3d = "objects/toolBox/impactWrench.i3d", node = "wrenchNode", holder = 3,
        paint = {body = {1, 0, 0, 0}}},
    {i3d = "objects/toolBox/ratchet.i3d", node = "ratchetNode", holder = 3,
        paint = {accentUpper = {0, 0, 0, 3}}},
    {i3d = "objects/toolBox/filterPliers.i3d", node = "filterPliersNode", holder = 3,
        paint = {accentLower = {0, 0, 0, 1}, accentUpper = {0, 0, 0, 8}}},
    {i3d = "objects/batteryTester/batteryTester.i3d", node = "batteryTesterNode",
        paint = {testerBody = {0, 0}}}
}
M.TOOL_VISUALS = TOOL_VISUALS
local clients = {}
local lookActivatable = {activateText = ""}

-- Take actions are the slot indices. Store uses a separate 4-bit action.
M.ACTION = { TOGGLE = 0, STORE = 10 }

local function getSpec(case)
    return case ~= nil and not case.isDeleted and case[SPEC] or nil
end

local function config()
    return ADS_Config.HAND_TOOLS.TOOL_CASE
end

local function resolve(case, key)
    if case.i3dMappings == nil or case.i3dMappings[key] == nil then return nil end
    local node = I3DUtil.indexToObject(case.components, key, case.i3dMappings)
    return node ~= 0 and node or nil
end

function M.getSlotCount()
    return config().SLOTS
end

local function isLocker(object)
    return ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.isLocker(object)
end

local function hasFreeHands(player)
    return player:getHeldHandTool() == nil and not player:getAreHandsHoldingObject()
end

local function canUse(case, player)
    if getSpec(case) == nil or player == nil or player.isDeleted or player.rootNode == nil
        or player:getIsInVehicle()
        or not case.isAddedToPhysics or case.dynamicMountObject ~= nil or case.tensionMountObject ~= nil then
        return false
    end
    local hands = player.hands ~= nil and player.hands.spec_hands or nil
    if hands ~= nil and hands.heldItemNode == case.rootNode then return false end
    local x, y, z = getWorldTranslation(player.rootNode)
    local dx, dy, dz = worldToLocal(case.rootNode, x, y, z)
    return dx * dx + dy * dy + dz * dz <= config().USE_DISTANCE ^ 2
        and ADS_Workshop.canUseServiceTools(case, player)
end

function M.hasLegacyGun(case, slot)
    local spec = getSpec(case)
    return spec ~= nil and spec.guns[slot - LEGACY_GUN_SLOT_OFFSET] ~= nil
end

local function isCarried(case)
    local players = g_currentMission.playerSystem
    if players == nil then return false end
    for i = 1, players:getPlayerCount() do
        local hands = players:getPlayerByIndex(i).hands
        if hands ~= nil and hands.spec_hands ~= nil and hands.spec_hands.heldItemNode == case.rootNode then
            return true
        end
    end
    return false
end

local function hasStoredItems(case)
    local items = ADS_VehicleToolBox.getSlots(case)
    return next(case[SPEC].guns) ~= nil or next(items) ~= nil
end

function M.isCase(vehicle)
    return getSpec(vehicle) ~= nil
end

--- ADS_VehicleToolBox access rule for the case: open, within reach, usable.
function M.getStorageBlock(case, player)
    local spec = getSpec(case)
    if spec == nil or not canUse(case, player) or not spec.open or spec.progress < 1 then
        return ADS_VehicleToolBox.FEEDBACK.UNAVAILABLE
    end
    return nil
end

-- ==========================================================
--                        VISUAL POSE
-- ==========================================================

local function smooth(value)
    value = math.max(0, math.min(value, 1))
    return value * value * (3 - 2 * value)
end

local function applyPose(spec)
    local cfg = config()
    local progress = spec.progress
    local latch = smooth(progress / cfg.LATCH_SHARE)
    local lid = smooth((progress - cfg.LATCH_SHARE * 0.6) / (cfg.DRAWER_START - cfg.LATCH_SHARE * 0.6))
    local drawer = smooth((progress - cfg.DRAWER_START) / (1 - cfg.DRAWER_START))
    if spec.lid ~= nil then setRotation(spec.lid, -math.rad(cfg.OPEN_DEGREES) * lid, 0, 0) end
    for _, node in ipairs(spec.latches) do
        setRotation(node, math.rad(cfg.LATCH_DEGREES) * latch, 0, 0)
    end
    if spec.drawer ~= nil then
        setTranslation(spec.drawer, spec.drawerX, spec.drawerY, spec.drawerZ + cfg.DRAWER_TRAVEL * drawer)
    end
    if spec.lowerDrawer ~= nil then
        setTranslation(spec.lowerDrawer, spec.lowerDrawerX, spec.lowerDrawerY,
            spec.lowerDrawerZ + cfg.LOWER_DRAWER_TRAVEL * drawer)
    end
end

function M:onUpdate(dt)
    local spec = self[SPEC]
    if self.isClient and spec.soundOpen ~= spec.open then
        spec.soundOpen = spec.open
        if ADS_Audio ~= nil then
            ADS_Audio.play(self, spec.open and "tool.toolCase.open" or "tool.toolCase.close")
        end
    end
    local target = spec.open and 1 or 0
    if spec.progress == target then return end
    local cfg = config()
    local duration = spec.open and cfg.OPEN_MS or cfg.CLOSE_MS
    local delta = math.max(dt, 0) / duration
    spec.progress = spec.open and math.min(target, spec.progress + delta) or math.max(target, spec.progress - delta)
    applyPose(spec)
    if spec.progress ~= target then self:raiseActive() end
end

-- ==========================================================
--                    SERVER INTERACTIONS
-- ==========================================================

local function markChanged(case, spec)
    case:raiseDirtyFlags(spec.dirtyFlag)
    case:raiseActive()
end

-- Like the tractor jack: the open case is a kinematic body, so neither the
-- player nor a dropped item can shove it; closing makes it dynamic again.
local function setAnchored(case, anchored)
    if not case.isServer then return end
    local spec = case[SPEC]
    local component = case.components ~= nil and case.components[1] or nil
    if spec.anchored == anchored or component == nil or component.node == nil then return end
    spec.anchored = anchored
    local inPhysics = case.isAddedToPhysics
    if inPhysics then case:removeFromPhysics() end
    setRigidBodyType(component.node, anchored and RigidBodyType.KINEMATIC or RigidBodyType.DYNAMIC)
    component.isKinematic = anchored
    component.isDynamic = not anchored
    if inPhysics then case:addToPhysics() end
end

--- Open, opening or closing: the case cannot be lifted (also with super strength).
function M.blocksPickup(case)
    local spec = getSpec(case)
    return spec ~= nil and (spec.open or (spec.progress or 0) > 0)
end

local function onGreaseGunLoaded(case, vehicles, loadingState, args)
    local spec = getSpec(case)
    local gun = vehicles ~= nil and vehicles[1] or nil
    local item = args.item
    if gun ~= nil and not gun.isDeleted and loadingState == VehicleLoadingState.OK then
        local fillType = g_fillTypeManager:getFillTypeIndexByName(item.fillType)
        if fillType ~= nil and item.grams > 0 then
            gun:addFillUnitFillLevel(item.farmId, 1, item.grams, fillType, ToolType.UNDEFINED, nil)
        end
        if spec ~= nil and spec.guns[args.slot] == item then
            spec.guns[args.slot] = nil
            markChanged(case, spec)
        end
        if canUse(case, args.player) and spec.open and hasFreeHands(args.player) then
            ADS_Canisters.gripServer(args.player, gun, args.connection)
        end
    end
    if spec ~= nil then spec.loadingGun = nil end
end

local function takeGreaseGun(case, spec, slot, player, connection)
    local item = spec.guns[slot]
    if item == nil or spec.loadingGun ~= nil or not hasFreeHands(player) then return false end
    -- The player can open the case from either side. Spawn within grip range
    -- even when they are standing on the opposite side of the case.
    local x, y, z = localToWorld(player.rootNode, 0.8, 0.5, 0.6)
    local loading = VehicleLoadingData.new()
    loading:setFilename(modDirectory .. GREASE_GUN_XML)
    loading:setConfigurations({baseColor = item.color})
    loading:setPosition(x, y, z)
    loading:setOwnerFarmId(item.farmId)
    loading:setPropertyState(VehiclePropertyState.OWNED)
    spec.loadingGun = slot
    loading:load(onGreaseGunLoaded, case, {slot = slot, item = item, player = player, connection = connection})
    return true
end

function M.requestServer(case, player, action, connection, requestItem)
    if not canUse(case, player) or not case.isServer then return false end
    local spec = case[SPEC]
    if action == M.ACTION.TOGGLE then
        if not spec.open and isCarried(case) then return false end
        spec.open = not spec.open
        setAnchored(case, spec.open)
        markChanged(case, spec)
        return true
    end
    if not spec.open or spec.progress < 1 then return false end
    if action == M.ACTION.STORE then
        return ADS_VehicleToolBox.requestServer(case, player, ADS_VehicleToolBox.ACTION_STORE, connection, requestItem)
    elseif action >= 1 and action <= M.getSlotCount() then
        if M.hasLegacyGun(case, action) then
            return requestItem == nil and takeGreaseGun(case, spec, action - LEGACY_GUN_SLOT_OFFSET, player, connection)
        end
        return ADS_VehicleToolBox.requestServer(case, player, action, connection, requestItem)
    end
    return false
end

-- ==========================================================
--                   INPUT AND MENU STATE
-- ==========================================================

function M.request(case, action, selectedItem)
    if isLocker(case) then return ADS_VehicleToolBox.request(case, action, selectedItem) end
    if action == M.ACTION.STORE then
        selectedItem = g_server == nil and ADS_VehicleToolBox.releaseHandsForStore(g_localPlayer) or nil
    elseif selectedItem ~= nil and selectedItem.isDeleted then
        ADS_VehicleToolBox.onSlotChanged(case)
        return false
    end
    if g_server ~= nil then
        return M.requestServer(case, g_localPlayer, action, nil, selectedItem)
    end
    ADS_ToolCaseEvent.sendRequest(case, action, selectedItem)
    return true
end

--- The object under the player's cursor (the targeter's closest node or its parents).
local function getTargetedObject(player)
    if player == nil or player.targeter == nil or g_currentMission == nil then return nil end
    local node = player.targeter:getClosestTargetedNodeFromType(PlayerInputComponent)
    while node ~= nil and node ~= 0 and entityExists(node) do
        local object = g_currentMission:getNodeObject(node)
        if object ~= nil then return object end
        local parent = getParent(node)
        if parent == node then break end
        node = parent
    end
end

local function getTargetedCase(player)
    local object = getTargetedObject(player)
    return object ~= nil and getSpec(object) ~= nil and canUse(object, player) and object or nil
end

--- The case the player aims at, else a locker whose marker is within reach
--- (the HUD then checks the aim at that marker).
function M.getAimedCase(player, skipStation)
    if player == nil or not player.isControlled or player.targeter == nil or g_currentMission == nil then return nil end
    local case = getTargetedCase(player)
    if case == nil and not skipStation then
        case = ADS_VehicleToolBox.getNearLocker(player)
    end
    return case
end

function M.getLookAction(player)
    -- The wheel may extend beyond the collision shape of the case.
    local case = ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getOpenCase(player) or M.getAimedCase(player)
    -- The case opens and closes, and the service cart's drawer; the field
    -- service station's locker has no lid.
    if case ~= nil and getSpec(case) ~= nil then
        return case, case[SPEC].open and "ads_tool_case_close" or "ads_tool_case_open"
    end
    -- Like the case, the service cart's drawer is offered only with the
    -- cursor on the cart (and within reach of its pull).
    local cart = ADS_FieldServiceSkid ~= nil and getTargetedObject(player) or nil
    local key = cart ~= nil and ADS_FieldServiceSkid.getDrawerTextKey(cart, player) or nil
    if key ~= nil then return cart, key end
end

function lookActivatable:getIsActivatable()
    local _, key = M.getLookAction(g_localPlayer)
    if key == nil then return false end
    self.activateText = g_i18n:getText(key)
    return true
end

function lookActivatable:getDistance()
    return 0
end

function lookActivatable:run()
    local case = M.getLookAction(g_localPlayer)
    if case == nil then return end
    if getSpec(case) ~= nil then
        M.request(case, M.ACTION.TOGGLE)
    else
        ADS_FieldServiceSkid.toggleDrawer(case, g_localPlayer)
    end
end

--- Client: the open action is offered while a case or another owner of a
--- look action (the service cart's drawer) exists.
function M.addLookClient(vehicle)
    if not vehicle.isClient or g_currentMission == nil or g_currentMission.activatableObjectsSystem == nil then return end
    if next(clients) == nil then
        g_currentMission.activatableObjectsSystem:addActivatable(lookActivatable)
    end
    clients[vehicle] = true
end

function M.removeLookClient(vehicle)
    if not clients[vehicle] then return end
    clients[vehicle] = nil
    if next(clients) == nil and g_currentMission ~= nil and g_currentMission.activatableObjectsSystem ~= nil then
        g_currentMission.activatableObjectsSystem:removeActivatable(lookActivatable)
    end
end

function M.getMarker(case, player)
    if isLocker(case) then return ADS_VehicleToolBox.getLockerMarker(case, player) end
    local spec = getSpec(case)
    if spec ~= nil and spec.open and spec.progress == 1 and canUse(case, player) then
        return spec.point
    end
end

function M.getReturnChoice(case, player)
    if M.getMarker(case, player) == nil then return nil end
    local item = ADS_VehicleToolBox.getHeldItem(player)
    if ADS_VehicleToolBox.getItemKind(item, case, player) == nil or item:getOwnerFarmId() ~= case:getOwnerFarmId()
        or ADS_VehicleToolBox.getFirstEmptySlot(case, player) == nil then return nil end
    -- Same short button text as the vehicle tool box: the slot it goes to, not the item's name.
    local items = ADS_VehicleToolBox.getSlots(case)
    local first, count = ADS_VehicleToolBox.getSlotRange(case, player)
    local used = 0
    for slot = first, first + count - 1 do
        if items[slot] ~= nil or M.hasLegacyGun(case, slot) then used = used + 1 end
    end
    -- A locker is stored through ADS_VehicleToolBox directly (its action 0).
    local lockerTextKey = ADS_VehicleToolBox.getLockerStoreTextKey(case, player)
    return lockerTextKey ~= nil and ADS_VehicleToolBox.ACTION_STORE or M.ACTION.STORE,
        string.format(g_i18n:getText(lockerTextKey or "ads_tool_case_return"),
            math.min(used + 1, count), count), item
end

--- slot: the wheel entry the player took.
function M.hasTakenItem(case, player, slot, selectedItem)
    if selectedItem ~= nil then
        return ADS_VehicleToolBox.getHeldItem(player) == selectedItem
    end
    local first = ADS_VehicleToolBox.getSlotRange(case, player)
    return (getSpec(case) ~= nil or isLocker(case)) and not hasFreeHands(player) and not M.hasLegacyGun(case, slot)
        and ADS_VehicleToolBox.getSlots(case)[first + slot - 1] == nil
end

function M.hasReturnedItem(case, player, item)
    if (getSpec(case) == nil and not isLocker(case)) or not hasFreeHands(player) then return false end
    for _, stored in pairs(ADS_VehicleToolBox.getSlots(case)) do
        if stored == item then return true end
    end
    return false
end

function M.getMenuOptions(case, player)
    if M.getMarker(case, player) == nil or not hasFreeHands(player) then return nil end
    local spec = case[SPEC]
    local options = ADS_VehicleToolBox.getMenuOptions(case, player)
    for i, item in pairs(spec ~= nil and spec.guns or {}) do
        local amountText = ADS_Units.isMetric() and tostring(math.floor(item.grams + 0.5)) or ADS_Units.number(item.grams, "g", 0)
        local rawAmount = string.format(g_i18n:getText("ads_activity_source_grams"),
            amountText, ADS_Units.label("g", g_i18n:getText("ads_unit_gram_short")))
        local tier = item.grams > 0 and ADS_Consumables.GREASE_FILL_TYPES[item.fillType] or nil
        local amount = rawAmount
        if tier ~= nil then
            amount = g_i18n:getText("ads_grease_type_short_" .. string.lower(tier)) .. ", " .. rawAmount
        end
        local badge = tier ~= nil and ADS_Utils ~= nil and ADS_Utils.getTierBadge ~= nil
            and ADS_Utils.getTierBadge("grease", tier) or nil
        local name = string.format(g_i18n:getText("ads_tool_case_gun_slot"), i)
        local takeFormat = g_i18n:getText("ads_vehicle_toolbox_take")
        options[LEGACY_GUN_SLOT_OFFSET + i] = {
            enabled = spec.loadingGun == nil,
            text = string.format(takeFormat, string.format("%s (%s)", name, amount)),
            wheelText = badge ~= nil and string.format(takeFormat, string.format("%s (%s)", name, rawAmount)) or nil,
            badges = badge ~= nil and { badge } or nil,
            caseTile = 4
        }
    end
    return options
end

function M.blocksHolderAction(activatable)
    local holder = activatable ~= nil and activatable.handToolHolder or nil
    return holder ~= nil and getSpec(holder.parent) ~= nil
end

-- ==========================================================
--                  CASE TOOLS: VISUALS AND SET
-- ==========================================================

local function deleteToolVisual(visuals, slot)
    local visual = visuals[slot]
    if visual == nil then return end
    if visual.node ~= nil and entityExists(visual.node) then delete(visual.node) end
    if visual.requestId ~= nil then g_i3DManager:releaseSharedI3DFile(visual.requestId) end
    visuals[slot] = nil
end

--- Client: remove every pocket visual of a visuals table.
function M.clearPocketVisuals(visuals)
    for slot in pairs(visuals or {}) do deleteToolVisual(visuals, slot) end
end

local function getChildByPath(root, path)
    local node = root
    for _, index in ipairs(path) do
        if node == nil or node == 0 or getNumOfChildren(node) <= index then return nil end
        node = getChildAt(node, index)
    end
    return node
end

--- Client: display each case tool stored in slots first .. first + count - 1
--- of owner in its pocket (the owner's i3d mappings of TOOL_VISUALS nodes);
--- visuals is the owner's table of shown copies; every tool shows its own color.
--- Callers can pass a storage snapshot and limit the displayed pocket types.
function M.updatePocketVisuals(owner, visuals, first, count, items, lastPocket)
    local tools = {}
    items = items or ADS_VehicleToolBox.getSlots(owner)
    lastPocket = lastPocket or #TOOL_VISUALS
    local ready = true
    for slot = first, first + count - 1 do
        local item = items[slot]
        local pocket = item ~= nil and ADS_Canisters.getCaseToolSlot(item) or nil
        if pocket ~= nil and tools[pocket] == nil then tools[pocket] = item end
    end
    for slot, definition in ipairs(TOOL_VISUALS) do
        local item = slot <= lastPocket and tools[slot] or nil
        local visual = visuals[slot]
        if visual ~= nil and visual.item ~= item then
            deleteToolVisual(visuals, slot)
            visual = nil
        end
        local parent = item ~= nil and visual == nil and resolve(owner, definition.node) or nil
        if parent ~= nil then
            local i3dNode, requestId = g_i3DManager:loadSharedI3DFile(modDirectory .. definition.i3d, false, false)
            if i3dNode ~= nil and i3dNode ~= 0 then
                local root = getChildAt(i3dNode, 0)
                if definition.holder ~= nil then
                    local holder = getChildAt(root, definition.holder)
                    HandToolUtil.linkAndTransformRelativeToParent(root, holder, parent)
                else
                    link(parent, root)
                end
                ADS_Canisters.copyToolItemPaint(item, function(mapping)
                    local path = definition.paint[mapping]
                    return path ~= nil and getChildByPath(root, path) or nil
                end)
                delete(i3dNode)
                visuals[slot] = {node = root, requestId = requestId, item = item}
            else
                if requestId ~= nil then g_i3DManager:releaseSharedI3DFile(requestId) end
                ready = false
            end
        end
    end
    return ready
end

--- Client: display each stored tool in its place.
--- Called by ADS_VehicleToolBox whenever it refreshes the stored items.
function M.updateToolVisuals(case)
    local spec = getSpec(case)
    if spec == nil or spec.toolVisuals == nil or not case.isClient then return end
    local _, count = ADS_VehicleToolBox.getSlots(case)
    M.updatePocketVisuals(case, spec.toolVisuals, 1, count)
end

local function onSetToolLoaded(case, vehicles, loadingState, args)
    local tool = vehicles ~= nil and vehicles[1] or nil
    if tool == nil or tool.isDeleted or loadingState ~= VehicleLoadingState.OK then return end
    -- Gone case or taken place: the tool simply stays in the world.
    if not case.isDeleted then
        ADS_VehicleToolBox.storeItemServer(case, args.slot, tool)
    end
end

--- Server: the three tools of a new set (or of a case from an older save),
--- spawn in slots 1 to 3. Match the case or cart base paint, or the service
--- body's upper paint, by saveId since palette positions can differ.
function M.spawnToolSet(case, paintConfig)
    paintConfig = paintConfig or "baseColor"
    local configId = case.configurations ~= nil and case.configurations[paintConfig] or 1
    local configItem = ConfigurationUtil.getConfigItemByConfigId(case.configFileName, paintConfig, configId)
    local saveId = configItem ~= nil and configItem.saveId or nil
    local paintData = case.configurationData ~= nil and case.configurationData[paintConfig] or nil
    local customColorData = paintData ~= nil and paintData[configId] or nil
    local x, y, z = getWorldTranslation(case.rootNode)
    local tools = ADS_VehicleToolBox.getSlots(case)
    for slot, path in ipairs(ADS_Canisters.CASE_TOOL_ITEMS) do
        if tools[slot] == nil then
            local filename = modDirectory .. path
            local colorId = saveId ~= nil and ConfigurationUtil.getConfigIdBySaveId(filename, "baseColor", saveId) or nil
            local loading = VehicleLoadingData.new()
            loading:setFilename(filename)
            -- The native custom color save and stream require configuration data.
            if saveId == "CUSTOM_COLOR" and (customColorData == nil or loading.setConfigurationData == nil) then
                colorId = nil
            end
            loading:setConfigurations({baseColor = colorId or 1})
            if colorId ~= nil and customColorData ~= nil and loading.setConfigurationData ~= nil then
                local copied = {}
                if customColorData.color ~= nil then
                    copied.color = {customColorData.color[1], customColorData.color[2], customColorData.color[3]}
                end
                copied.materialTemplateName = customColorData.materialTemplateName
                loading:setConfigurationData({baseColor = {[colorId] = copied}})
            end
            loading:setPosition(x, y + 0.6 + 0.35 * slot, z)
            loading:setOwnerFarmId(case:getOwnerFarmId())
            loading:setPropertyState(VehiclePropertyState.OWNED)
            loading:load(onSetToolLoaded, case, {slot = slot})
        end
    end
end

-- ==========================================================
--                    STATE AND LIFECYCLE
-- ==========================================================

function M.initSpecialization()
    local schema = Vehicle.xmlSchemaSavegame
    schema:register(XMLValueType.FLOAT, SAVE_PATH .. "#grams", "Stored grease quantity")
    schema:register(XMLValueType.STRING, SAVE_PATH .. "#fillType", "Stored grease fill type")
    schema:register(XMLValueType.INT, SAVE_PATH .. "#color", "Stored grease gun color")
    schema:register(XMLValueType.INT, SAVE_PATH .. "#farmId", "Stored grease gun owner")
    schema:register(XMLValueType.INT, SAVE_BASE .. "#contents", "Contents format (2: case tools are items)")
    ADS_VehicleToolBox.registerSavegameSchema(schema, SAVE_BASE)
    Vehicle.xmlSchema:register(XMLValueType.BOOL, "vehicle.adsToolCase#withTools",
        "Bought with the impact wrench, ratchet and filter pliers in their places", false)
end

function M:onLoad(savegame)
    local spec = self[SPEC]
    spec.lid = resolve(self, "lidPivot")
    spec.drawer = resolve(self, "drawerPivot")
    spec.lowerDrawer = resolve(self, "lowerDrawerPivot")
    spec.point = resolve(self, "interactionPoint")
    spec.latches = {}
    for _, key in ipairs({"latchPivotL", "latchPivotR"}) do
        local node = resolve(self, key)
        if node ~= nil then table.insert(spec.latches, node) end
    end
    if spec.drawer ~= nil then
        spec.drawerX, spec.drawerY, spec.drawerZ = getTranslation(spec.drawer)
    end
    if spec.lowerDrawer ~= nil then
        spec.lowerDrawerX, spec.lowerDrawerY, spec.lowerDrawerZ = getTranslation(spec.lowerDrawer)
    end
    spec.open, spec.progress, spec.guns = false, 0, {}
    spec.soundOpen = false
    spec.toolVisuals = {}
    spec.spawnToolSet = false
    spec.dirtyFlag = self:getNextDirtyFlag()
    if self.isClient and ADS_Audio ~= nil then
        self.adsAudioToolKind = "toolCase"
        ADS_Audio.loadToolSamples(self)
    end
    if self.isServer then
        savegame = ADS_ObjectStorage.getSavegame(self, savegame)
        if savegame == nil then
            -- The contents choice is only applied on purchase.
            local selection = self.configurations ~= nil and self.configurations.design2 or nil
            local option = selection ~= nil and ConfigurationUtil.getConfigItemByConfigId(
                self.configFileName, "design2", selection) or nil
            spec.spawnToolSet = (option ~= nil and option.saveId == "WITH_TOOLS")
                or self.xmlFile:getValue("vehicle.adsToolCase#withTools", false)
        elseif not savegame.resetVehicles then
            local caseKey = string.format("%s.%s.adsToolCase", savegame.key, modName)
            if savegame.xmlFile:getValue(caseKey .. "#contents") == nil then
                -- Saved before the tools became items: the built-in tools come as a set.
                spec.spawnToolSet = true
            else
                ADS_VehicleToolBox.loadState(self, savegame.xmlFile, caseKey)
            end
        end
        if savegame ~= nil and not savegame.resetVehicles then
            local xml = savegame.xmlFile
            for i = 1, LEGACY_GUN_SLOTS do
                local key = string.format("%s.%s.adsToolCase.gun(%d)", savegame.key, modName, i - 1)
                if xml:hasProperty(key .. "#grams") then
                    local fillType = xml:getValue(key .. "#fillType", "")
                    spec.guns[i] = {
                        grams = GREASE_TYPES[fillType] and math.max(0, xml:getValue(key .. "#grams", 0)) or 0,
                        fillType = fillType,
                        color = xml:getValue(key .. "#color", 1),
                        farmId = xml:getValue(key .. "#farmId", self:getOwnerFarmId())
                    }
                end
            end
        end
    end
end

function M:onRegistered()
    if self.isServer and self[SPEC].spawnToolSet then
        self[SPEC].spawnToolSet = false
        M.spawnToolSet(self)
    end
    M.addLookClient(self)
end

function M:onDelete()
    local spec = self[SPEC]
    if spec ~= nil and spec.toolVisuals ~= nil then
        M.clearPocketVisuals(spec.toolVisuals)
    end
    -- Stored tools are put beside the case (sold, reset or removed).
    if ADS_VehicleToolBox ~= nil then ADS_VehicleToolBox.onVehicleDelete(self) end
    if self.isClient and ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(self) end
    M.removeLookClient(self)
end

function M:saveToXMLFile(xml, key)
    xml:setValue(key .. "#contents", CONTENTS_VERSION)
    ADS_VehicleToolBox.saveState(self, xml, key)
    for i, item in pairs(self[SPEC].guns) do
        local gunKey = string.format("%s.gun(%d)", key, i - 1)
        xml:setValue(gunKey .. "#grams", item.grams)
        xml:setValue(gunKey .. "#fillType", item.fillType)
        xml:setValue(gunKey .. "#color", item.color)
        xml:setValue(gunKey .. "#farmId", item.farmId)
    end
end

local function writeState(spec, streamId)
    streamWriteBool(streamId, spec.open)
    for i = 1, LEGACY_GUN_SLOTS do
        local item = spec.guns[i]
        if streamWriteBool(streamId, item ~= nil) then
            streamWriteFloat32(streamId, item.grams)
            streamWriteString(streamId, item.fillType)
        end
    end
end

local function readState(case, streamId, initial)
    local spec = case[SPEC]
    spec.open = streamReadBool(streamId)
    for i = 1, LEGACY_GUN_SLOTS do
        local item
        if streamReadBool(streamId) then
            local grams = streamReadFloat32(streamId)
            local fillType = streamReadString(streamId)
            item = {grams = grams, fillType = fillType}
        end
        spec.guns[i] = item
    end
    if initial then
        spec.progress = spec.open and 1 or 0
        spec.soundOpen = spec.open
        applyPose(spec)
    else
        case:raiseActive()
    end
end

function M:onWriteStream(streamId)
    writeState(self[SPEC], streamId)
end

function M:onReadStream(streamId)
    readState(self, streamId, true)
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    local spec = self[SPEC]
    if not connection:getIsServer() and streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        writeState(spec, streamId)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then readState(self, streamId, false) end
end

function M:getCanBeSold(superFunc, ...)
    return not hasStoredItems(self) and superFunc(self, ...)
end

function M:getCanBeReset(superFunc, ...)
    return not hasStoredItems(self) and superFunc(self, ...)
end

function M:getCanBePickedUp(superFunc, player)
    if M.blocksPickup(self) then return false end
    return superFunc(self, player)
end

function M.prerequisitesPresent()
    return true
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", M.getCanBePickedUp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeSold", M.getCanBeSold)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeReset", M.getCanBeReset)
end

function M.registerEventListeners(vehicleType)
    for _, name in ipairs({"onLoad", "onRegistered", "onDelete", "onUpdate", "onReadStream", "onWriteStream",
        "onReadUpdateStream", "onWriteUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, name, M)
    end
end
