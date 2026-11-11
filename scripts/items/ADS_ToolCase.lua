-- ==========================================================
--                      FIELD SERVICE CASE
-- ==========================================================
-- The server owns the open state and three grease-gun slots. The impact
-- wrench, ratchet, filter pliers and battery tester are physical items.
-- ADS_VehicleToolBox parks them in fixed slots until the player takes them
-- into a firm grip. Outside the case they live independently.
-- Stored tools are shown in their foam pockets by a visual copy of the hand
-- model in neutral gray. The separately sold battery tester displays its
-- selected trim color in the lower drawer. The shop configuration adds the three
-- main tools; cases from before physical tools get them once (no #contents).
-- Grease guns keep their color and fill when stored, and return through the
-- same grip path as a gun on the ground.

ADS_ToolCase = ADS_ToolCase or {}

local M = ADS_ToolCase
local modDirectory = g_currentModDirectory
local modName = g_currentModName
local SPEC = "spec_" .. modName .. ".adsToolCase"
local GREASE_GUN_XML = "objects/greaseGun/greaseGunItem.xml"
local GUN_SLOTS = 3
local SET_TOOL_COUNT = 3
local TESTER_SLOT = 4
local TOOL_NAMES = {"ads_impact_wrench_name", "ads_tool_case_ratchet", "ads_tool_case_filter_pliers",
    "ads_battery_tester_name"}
local GREASE_TYPES = {ADS_GREASE_LIZARD = true, ADS_GREASE_ORIGINAL = true, ADS_GREASE_PREMIUM = true}
local SAVE_PATH = "vehicles.vehicle(?)." .. modName .. ".adsToolCase.gun(?)"
local SAVE_BASE = "vehicles.vehicle(?)." .. modName .. ".adsToolCase"
-- Contents format: 2 = tools are physical items kept as parked items.
local CONTENTS_VERSION = 2
local TOOL_VISUALS = {
    {i3d = "objects/toolBox/impactWrench.i3d", node = "wrenchNode", holder = 3},
    {i3d = "objects/toolBox/ratchet.i3d", node = "ratchetNode", holder = 3},
    {i3d = "objects/toolBox/filterPliers.i3d", node = "filterPliersNode", holder = 3},
    {i3d = "objects/batteryTester/batteryTester.i3d", node = "batteryTesterNode", copyPaint = true}
}
local clients = {}
local lookActivatable = {activateText = ""}

M.ACTION = { TOGGLE = 0, STORE_GUN = 7, STORE_TOOL = 8, TAKE_TESTER = 9 }
M.TOOL_COUNT = #TOOL_NAMES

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

local function getHeldGreaseGun(player)
    local tool = player:getHeldHandTool()
    local gun = tool ~= nil and tool.getCanisterVehicle ~= nil and tool:getCanisterVehicle() or nil
    if gun ~= nil and not gun.isDeleted and gun.configFileName ~= nil
        and gun.configFileName:gsub("\\", "/"):lower():sub(-#GREASE_GUN_XML) == GREASE_GUN_XML:lower() then
        return gun, tool
    end
end

local function canUse(case, player)
    if getSpec(case) == nil or player == nil or player.isDeleted or player.rootNode == nil
        or player:getIsInVehicle() or player:getAreHandsHoldingObject()
        or not case.isAddedToPhysics or case.dynamicMountObject ~= nil or case.tensionMountObject ~= nil then
        return false
    end
    local x, y, z = getWorldTranslation(player.rootNode)
    local dx, dy, dz = worldToLocal(case.rootNode, x, y, z)
    return dx * dx + dy * dy + dz * dz <= config().USE_DISTANCE ^ 2
        and ADS_Workshop.canUseServiceTools(case, player)
end

local function getEmptyGunSlot(spec)
    for i = 1, GUN_SLOTS do
        if spec.guns[i] == nil then return i end
    end
end

local function hasStoredGuns(spec)
    return next(spec.guns) ~= nil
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

--- Case tools in their places ({[slot] = item}), kept by ADS_VehicleToolBox.
local function getCaseTools(case)
    if ADS_VehicleToolBox == nil then return {} end
    return (ADS_VehicleToolBox.getSlots(case))
end

local function hasStoredTools(case)
    return next(getCaseTools(case)) ~= nil
end

--- The case tool in a firm grip: item, proxy and its place in the case.
local function getHeldCaseTool(player)
    local tool = player:getHeldHandTool()
    local item = tool ~= nil and tool.getCanisterVehicle ~= nil and tool:getCanisterVehicle() or nil
    local slot = item ~= nil and not item.isDeleted and ADS_Canisters.getCaseToolSlot(item) or nil
    if slot ~= nil then return item, tool, slot end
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
        if canUse(case, args.player) and spec.open and args.player:getHeldHandTool() == nil then
            ADS_Canisters.gripServer(args.player, gun, args.connection)
        end
    end
    if spec ~= nil then spec.loadingGun = nil end
end

local function takeGreaseGun(case, spec, slot, player, connection)
    local item = spec.guns[slot]
    if item == nil or spec.loadingGun ~= nil or player:getHeldHandTool() ~= nil then return false end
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

local function storeGreaseGun(case, spec, player)
    local slot = getEmptyGunSlot(spec)
    local gun, tool = getHeldGreaseGun(player)
    if slot == nil or gun == nil or spec.loadingGun ~= nil or gun:getOwnerFarmId() ~= case:getOwnerFarmId() then
        return false
    end
    local grams = gun:getFillUnitFillLevel(1)
    local fillType = g_fillTypeManager:getFillTypeNameByIndex(gun:getFillUnitFillType(1))
    if grams > 0 and not GREASE_TYPES[fillType] then return false end
    local color = gun.configurations ~= nil and gun.configurations.baseColor or 1
    local farmId = gun:getOwnerFarmId()
    if not ADS_Canisters.consumeStoredGreaseGun(player, tool, gun) then return false end
    spec.guns[slot] = {grams = grams, fillType = fillType or "", color = color, farmId = farmId}
    markChanged(case, spec)
    return true
end

function M.requestServer(case, player, action, connection)
    if not canUse(case, player) or not case.isServer then return false end
    local spec = case[SPEC]
    if action == M.ACTION.TOGGLE then
        if not spec.open and isCarried(case) then return false end
        spec.open = not spec.open
        markChanged(case, spec)
        return true
    end
    if not spec.open or spec.progress < 1 then return false end
    if action == M.ACTION.STORE_GUN then
        return storeGreaseGun(case, spec, player)
    elseif action == M.ACTION.STORE_TOOL then
        return ADS_VehicleToolBox.requestServer(case, player, ADS_VehicleToolBox.ACTION_STORE, connection)
    elseif action == M.ACTION.TAKE_TESTER then
        return ADS_VehicleToolBox.requestServer(case, player, TESTER_SLOT, connection)
    elseif action > SET_TOOL_COUNT and action <= SET_TOOL_COUNT + GUN_SLOTS then
        return takeGreaseGun(case, spec, action - SET_TOOL_COUNT, player, connection)
    elseif action >= 1 and action <= SET_TOOL_COUNT then
        -- Straight into a firm grip (ADS_Canisters.gripStoredServer).
        return ADS_VehicleToolBox.requestServer(case, player, action, connection)
    end
    return false
end

-- ==========================================================
--                   INPUT AND MENU STATE
-- ==========================================================

function M.request(case, action)
    if g_server ~= nil then
        return M.requestServer(case, g_localPlayer, action)
    end
    ADS_ToolCaseEvent.sendRequest(case, action)
    return true
end

function M.getAimedCase(player)
    if player == nil or not player.isControlled or player.targeter == nil or g_currentMission == nil then return nil end
    local node = player.targeter:getClosestTargetedNodeFromType(PlayerInputComponent)
    while node ~= nil and node ~= 0 and entityExists(node) do
        local object = g_currentMission:getNodeObject(node)
        if object ~= nil then
            return canUse(object, player) and object or nil
        end
        local parent = getParent(node)
        if parent == node then break end
        node = parent
    end
end

function M.getLookAction(player)
    -- The wheel may extend beyond the collision shape of the case.
    local case = ADS_ServicePointHud ~= nil and ADS_ServicePointHud.getOpenCase(player) or M.getAimedCase(player)
    if case ~= nil then
        return case, case[SPEC].open and "ads_tool_case_close" or "ads_tool_case_open"
    end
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
    if case ~= nil then M.request(case, M.ACTION.TOGGLE) end
end

function M.getMarker(case, player)
    local spec = getSpec(case)
    if spec ~= nil and spec.open and spec.progress == 1 and canUse(case, player) then
        return spec.point
    end
end

function M.getReturnChoice(case, player)
    if M.getMarker(case, player) == nil or player:getHeldHandTool() == nil then return nil end
    local tool, _, toolSlot = getHeldCaseTool(player)
    if tool ~= nil then
        if getCaseTools(case)[toolSlot] == nil and tool:getOwnerFarmId() == case:getOwnerFarmId() then
            return M.ACTION.STORE_TOOL,
                string.format(g_i18n:getText("ads_tool_case_return"), g_i18n:getText(TOOL_NAMES[toolSlot])), toolSlot
        end
        return nil
    end
    local gun = getHeldGreaseGun(player)
    local spec = case[SPEC]
    if gun ~= nil and spec.loadingGun == nil and gun:getOwnerFarmId() == case:getOwnerFarmId() then
        local slot = getEmptyGunSlot(spec)
        if slot ~= nil then return M.ACTION.STORE_GUN, string.format(g_i18n:getText("ads_tool_case_store_gun"), slot), slot end
    end
end

function M.hasTakenTool(case, player, action)
    local spec = getSpec(case)
    if spec == nil then return false end
    if action <= SET_TOOL_COUNT or action == M.ACTION.TAKE_TESTER then
        local expectedSlot = action == M.ACTION.TAKE_TESTER and TESTER_SLOT or action
        local _, _, slot = getHeldCaseTool(player)
        return slot == expectedSlot and getCaseTools(case)[expectedSlot] == nil
    end
    return spec.guns[action - SET_TOOL_COUNT] == nil and getHeldGreaseGun(player) ~= nil
end

function M.hasReturnedTool(case, player, action, greaseSlot)
    local spec = getSpec(case)
    if spec == nil or player:getHeldHandTool() ~= nil then return false end
    if action == M.ACTION.STORE_GUN then return spec.guns[greaseSlot] ~= nil end
    return action == M.ACTION.STORE_TOOL and greaseSlot ~= nil and getCaseTools(case)[greaseSlot] ~= nil
end

function M.getMenuOptions(case, player)
    if M.getMarker(case, player) == nil or player:getHeldHandTool() ~= nil then return nil end
    local spec = case[SPEC]
    local options = {}
    local tools = getCaseTools(case)
    for i = 1, SET_TOOL_COUNT do
        local present = tools[i] ~= nil
        local text = g_i18n:getText(TOOL_NAMES[i])
        if not present then text = string.format(g_i18n:getText("ads_tool_case_tool_missing"), text) end
        options[i] = {enabled = present, text = text, empty = not present}
    end
    for i = 1, GUN_SLOTS do
        local item = spec.guns[i]
        local key = item ~= nil and "ads_tool_case_gun_slot" or "ads_tool_case_empty_slot"
        local text = string.format(g_i18n:getText(key), i)
        if item ~= nil then
            local amount = string.format(g_i18n:getText("ads_activity_source_grams"), math.floor(item.grams + 0.5))
            local tier = item.grams > 0 and ADS_Consumables.GREASE_FILL_TYPES[item.fillType] or nil
            local contents = amount
            if tier ~= nil then
                contents = g_i18n:getText("ads_grease_type_short_" .. string.lower(tier)) .. ", " .. amount
            end
            text = string.format("%s (%s)", text, contents)
        end
        options[i + SET_TOOL_COUNT] = {enabled = item ~= nil and spec.loadingGun == nil, text = text, empty = item == nil}
    end
    local hasTester = tools[TESTER_SLOT] ~= nil
    local testerName = g_i18n:getText(TOOL_NAMES[TESTER_SLOT])
    options[#options + 1] = {
        action = M.ACTION.TAKE_TESTER,
        enabled = hasTester,
        text = hasTester and testerName or string.format(g_i18n:getText("ads_tool_case_tool_missing"), testerName),
        empty = not hasTester,
        icon = ADS_VehicleToolBox.BATTERY_TESTER_ICON
    }
    return options
end

function M.blocksHolderAction(activatable)
    local holder = activatable ~= nil and activatable.handToolHolder or nil
    return holder ~= nil and getSpec(holder.parent) ~= nil
end

-- ==========================================================
--                  CASE TOOLS: VISUALS AND SET
-- ==========================================================

local function deleteToolVisual(spec, slot)
    local visual = spec.toolVisuals[slot]
    if visual == nil then return end
    if visual.node ~= nil and entityExists(visual.node) then delete(visual.node) end
    if visual.requestId ~= nil then g_i3DManager:releaseSharedI3DFile(visual.requestId) end
    spec.toolVisuals[slot] = nil
end

--- Client: display each stored tool in its place.
--- Called by ADS_VehicleToolBox whenever it refreshes the stored items.
function M.updateToolVisuals(case)
    local spec = getSpec(case)
    if spec == nil or not case.isClient then return end
    local tools = getCaseTools(case)
    for slot, definition in ipairs(TOOL_VISUALS) do
        local item = tools[slot]
        local visual = spec.toolVisuals[slot]
        if visual ~= nil and visual.item ~= item then
            deleteToolVisual(spec, slot)
            visual = nil
        end
        local parent = item ~= nil and visual == nil and resolve(case, definition.node) or nil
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
                if definition.copyPaint then
                    ADS_Canisters.copyToolItemPaint(item, function()
                        return getChildAt(getChildAt(root, 0), 0)
                    end)
                end
                delete(i3dNode)
                spec.toolVisuals[slot] = {node = root, requestId = requestId, item = item}
            elseif requestId ~= nil then
                g_i3DManager:releaseSharedI3DFile(requestId)
            end
        end
    end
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
--- painted like the case, spawn and go straight into their places.
local function spawnToolSet(case)
    local configId = case.configurations ~= nil and case.configurations.baseColor or 1
    local configItem = ConfigurationUtil.getConfigItemByConfigId(case.configFileName, "baseColor", configId)
    local saveId = configItem ~= nil and configItem.saveId or nil
    local x, y, z = getWorldTranslation(case.rootNode)
    local tools = getCaseTools(case)
    for slot, path in ipairs(ADS_Canisters.CASE_TOOL_ITEMS) do
        if tools[slot] == nil then
            local filename = modDirectory .. path
            local colorId = saveId ~= nil and ConfigurationUtil.getConfigIdBySaveId(filename, "baseColor", saveId) or nil
            local loading = VehicleLoadingData.new()
            loading:setFilename(filename)
            loading:setConfigurations({baseColor = colorId or 1})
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
            for i = 1, GUN_SLOTS do
                local key = string.format("%s.%s.adsToolCase.gun(%d)", savegame.key, modName, i - 1)
                if xml:hasProperty(key) then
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
        spawnToolSet(self)
    end
    if not self.isClient or g_currentMission.activatableObjectsSystem == nil then return end
    if next(clients) == nil then
        g_currentMission.activatableObjectsSystem:addActivatable(lookActivatable)
    end
    clients[self] = true
end

function M:onDelete()
    local spec = self[SPEC]
    if spec ~= nil and spec.toolVisuals ~= nil then
        for slot in pairs(spec.toolVisuals) do deleteToolVisual(spec, slot) end
    end
    -- Stored tools are put beside the case (sold, reset or removed).
    if ADS_VehicleToolBox ~= nil then ADS_VehicleToolBox.onVehicleDelete(self) end
    if self.isClient and ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(self) end
    if not clients[self] then return end
    clients[self] = nil
    if next(clients) == nil and g_currentMission ~= nil and g_currentMission.activatableObjectsSystem ~= nil then
        g_currentMission.activatableObjectsSystem:removeActivatable(lookActivatable)
    end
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
    for i = 1, GUN_SLOTS do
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
    for i = 1, GUN_SLOTS do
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
    return not hasStoredGuns(self[SPEC]) and not hasStoredTools(self) and superFunc(self, ...)
end

function M:getCanBeReset(superFunc, ...)
    return not hasStoredGuns(self[SPEC]) and not hasStoredTools(self) and superFunc(self, ...)
end

function M:getCanBePickedUp(superFunc, player)
    local spec = getSpec(self)
    if spec ~= nil and (spec.open or (spec.progress or 0) > 0) then return false end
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
