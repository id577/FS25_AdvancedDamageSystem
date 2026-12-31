-- ==========================================================
--                  ADS WO-8 STATIONARY GENERATOR
-- ==========================================================
-- A manually switched motor and an independently powered suction pump.
-- ADS_Electricity owns interval boundaries and grid billing. The persistent
-- tank here is also the tank dispatched by ADS_FarmGeneration on the host.
-- The HUD can preview the switch, hatch and wand from the opposite side.

ADS_WasteOilGenerator = ADS_WasteOilGenerator or {}
local M = ADS_WasteOilGenerator
M.instances = {}
local nextOrder, elapsed, started = 0, 0, false
local nodes = {"visualNode", "paintNode", "switchNode", "hatchNode", "flapNode", "fanNode", "display",
    "wandNode", "fillingNode", "hoseNode", "exhaustNode", "lampNode", "fillCapNode", "mountNode"}
local icons = "images/icons/service/portableEquipment/"

function M.getState(item)
    return item and item.adsWasteOilGenerator
end

function M.prerequisitesPresent(specializations)
    return true
end

function M.registerXMLPaths(schema, basePath)
    for _, key in ipairs(nodes) do
        schema:register(XMLValueType.NODE_INDEX, basePath .. ".wasteOilGenerator#" .. key, "WO-8 " .. key)
    end
end

function M.registerSavegameXMLPaths(schema, basePath)
    schema:register(XMLValueType.STRING, basePath .. "#liters", "Remaining used oil in liters")
    schema:register(XMLValueType.BOOL, basePath .. "#running", "Manual engine switch", false)
    schema:register(XMLValueType.BOOL, basePath .. "#hatchOpen", "Filling compartment", false)
    schema:register(XMLValueType.INT, basePath .. "#order", "Farm dispatch priority")
end

function M.registerEventListeners(placeableType)
    for _, name in ipairs({"onLoad", "onFinalizePlacement", "onOwnerChanged", "onDelete",
        "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(placeableType, name, M)
    end
end

function M.registerOverwrittenFunctions(placeableType)
    SpecializationUtil.registerOverwrittenFunction(placeableType, "canBeSold", M.canBeSold)
end

local function getRemovalBlock(item, state, allowPacking)
    if state.busy and not allowPacking then return "ads_wo8_pack_active" end
    if state.pumping or state.refillActive then return "ads_wo8_refill_busy" end
    if ADS_WasteOilRefill.isBusy(item) then return "ads_wo8_return_first" end
end

function M:canBeSold(superFunc, ...)
    local state = M.instances[self]
    if not state then return superFunc(self, ...) end
    local reason = getRemovalBlock(self, state)
    if reason then return false, g_i18n:getText(reason) end
    local allowed, warning = superFunc(self, ...)
    if allowed and state.liters > 0 then
        local loss = string.format(g_i18n:getText("ads_wo8_sell_oil"), ADS_Units.volume(state.liters, 1))
        warning = warning and warning ~= "" and (warning .. "\n\n" .. loss) or loss
    end
    return allowed, warning
end

function M:onLoad()
    local state = {liters = 0, outputKW = 0, running = false, hatchOpen = false, flag = self:getNextDirtyFlag(),
        visual = self.isClient and not ADS_Utils.isHeadlessServer()}
    for _, key in ipairs(nodes) do
        local node = self.xmlFile:getValue("placeable.wasteOilGenerator#" .. key, nil, self.components, self.i3dMappings)
        if not node or node == 0 then
            Logging.xmlError(self.xmlFile, "Missing WO-8 node '%s'", key)
            return
        end
        state[key] = node
    end
    self.adsWasteOilGenerator = state
    state.stowedWand = state.wandNode
    if state.visual then
        setMaterialSlotName(state.paintNode, 0, "ads_wo8")
        ADS_WallMount.applyPaint(self, "ads_wo8")
        ADS_WasteOilView.initialize(self, state)
    end
end

local function mark(item, state)
    local level = math.floor(state.liters * 10 + 0.5)
    local watts = math.floor(state.outputKW * 1000 + 0.5)
    if state.sentLevel ~= level or state.sentWatts ~= watts or state.sentRunning ~= state.running
        or state.sentOpen ~= state.hatchOpen or state.sentEmpty ~= (state.liters == 0) then
        state.sentLevel, state.sentWatts, state.sentRunning = level, watts, state.running
        state.sentOpen, state.sentEmpty = state.hatchOpen, state.liters == 0
        item:raiseDirtyFlags(state.flag)
    end
end

function M:onFinalizePlacement()
    local state = self.adsWasteOilGenerator
    if not state or self.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW or M.instances[self] then return end
    M.instances[self] = state
    if self.isServer then
        state.order = state.order or nextOrder + 1
        nextOrder = math.max(nextOrder, state.order)
        ADS_Electricity.connect(self)
        if started and state.running then ADS_Electricity.setGeneratorRunning(self, state, true) end
    end
    if state.visual then ADS_WasteOilView.sync(self, state, true) end
end

function M.startMission()
    started = true
    for item, state in pairs(M.instances) do
        if state.running then ADS_Electricity.restoreGenerator(item, state) end
    end
end

local function release(item, state)
    if item.isServer then
        if state.running then ADS_Electricity.setGeneratorRunning(item, state, false) end
        M.setPumpServer(item, false)
    end
    ADS_WasteOilRefill.release(item)
end

function M:onOwnerChanged()
    local state = M.instances[self]
    if not state then return end
    release(self, state)
    if self.isServer then
        ADS_Electricity.ownerChanged(self)
        mark(self, state)
    end
end

function M:onDelete()
    local state = self.adsWasteOilGenerator
    if not state then return end
    if M.instances[self] then
        release(self, state)
        if self.isServer then ADS_Electricity.disconnect(self) end
        M.instances[self] = nil
    end
    if state.visual then ADS_WasteOilView.release(self, state) end
end

function M.clear()
    for item, state in pairs(M.instances) do
        ADS_WasteOilRefill.release(item)
        if state.visual then ADS_WasteOilView.release(item, state) end
    end
    M.instances, nextOrder, elapsed, started = {}, 0, 0, false
    ADS_WasteOilView.clear()
end

-- ==========================================================
--                   REFUELLING AND CONTROLS
-- ==========================================================

function M.canPack(item, allowBusy)
    local state = M.instances[item]
    if not state then return false end
    if state.running then return false, "ads_wo8_stop_first" end
    local reason = getRemovalBlock(item, state, allowBusy)
    if reason then return false, reason end
    if state.hatchOpen then return false, "ads_wo8_close_first" end
    return true
end

function M.setPumpServer(item, active)
    local state = M.instances[item]
    if not state or not item.isServer or (state.pumping == true) == active then return end
    state.pumping = active
    ADS_Electricity.setLoad(item, active and ADS_Config.WASTE_OIL_GENERATOR.PUMP_KW or 0)
end

function M.addOilServer(item, liters)
    local state = M.instances[item]
    if not state or not item.isServer or state.busy or not state.hatchOpen or item.isDeleting or item.isDeleted
        or not (liters > 0 and liters < math.huge) then return 0 end
    if state.running then ADS_Electricity.flushAll(false, item:getOwnerFarmId()) end
    local accepted = math.min(liters, ADS_Config.WASTE_OIL_GENERATOR.CAPACITY_L - state.liters)
    state.liters = state.liters + accepted
    mark(item, state)
    return accepted
end

local function getControlKey(item, player, action, preview)
    local state = M.instances[item]
    if not state or not player or state.busy or item.isDeleted or item.isDeleting or item.markedForDeletion
        or not item:getIsSynchronized() or player:getAreHandsHoldingObject() then return end
    if action == "wand" then
        if preview then
            return nil, ADS_WasteOilRefill.getWandPreviewNode(item, player)
        end
        local tool, returning = ADS_WasteOilRefill.getWandAction(item, player)
        if tool then
            return returning and "ads_wo8_return" or "ads_wo8_take", state.wandNode, returning,
                icons .. "wasteGun.dds", tool
        end
        return
    end
    local farmId = player.farmId or player:getFarmId()
    if not farmId or farmId <= 0 or farmId == FarmManager.SPECTATOR_FARM_ID or farmId ~= item:getOwnerFarmId() then return end
    local node, key, icon, expected
    if player:getHeldHandTool() ~= nil or ADS_PowerOutlet.getHeldOutlet(player) or ADS_MainsCord.getHeld(player) then
        return
    elseif action == "switch" then
        node, expected, icon = state.switchNode, state.running, "generatorSwitch.dds"
        key = state.running and "ads_generator_stop" or state.liters > 0 and "ads_generator_start" or "ads_generator_empty"
    elseif action == "hatch" then
        if state.hatchOpen and ADS_WasteOilRefill.isBusy(item) then return end
        node, expected = state.hatchNode, state.hatchOpen
        key, icon = expected and "ads_wo8_close" or "ads_wo8_open", expected and "em100Close.dds" or "em100Open.dds"
    else
        return
    end
    if not ADS_PowerOutlet.isInReach(item, player, node, ADS_Config.WASTE_OIL_GENERATOR.REFILL_REACH) then return end
    local _, _, side = worldToLocal(item.rootNode, getWorldTranslation(player.rootNode))
    if preview and side <= 0 then return nil, node end
    if not preview and side > 0 then return key, node, expected == true, icons .. icon end
end

function M.getControlKey(item, player, action)
    return getControlKey(item, player, action, false)
end

function M.getControlPreviewNode(item, player, action)
    local _, node = getControlKey(item, player, action, true)
    return node
end

function M.requestServer(item, player, action, expected)
    if not item or not item.isServer or (action ~= "switch" and action ~= "hatch") then return false end
    local key, node, current = M.getControlKey(item, player, action)
    if not key or current ~= expected or key == "ads_generator_empty"
        or not ADS_WallMount.canSeeControl(item, player, node) then return false end
    local state = M.instances[item]
    if action == "switch" then
        ADS_Electricity.setGeneratorRunning(item, state, not expected)
    else
        state.hatchOpen = not expected
    end
    mark(item, state)
    if state.visual then ADS_WasteOilView.sync(item, state, false) end
    return true
end

function M.update(dt)
    if not next(M.instances) then return end
    elapsed = elapsed + dt
    local interval = ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS
    if elapsed >= interval then
        elapsed = elapsed % interval
        if started and g_server then
            ADS_Electricity.updateGeneration()
            for item, state in pairs(M.instances) do mark(item, state) end
        end
        if not ADS_Utils.isHeadlessServer() then ADS_WasteOilView.refresh(M.instances) end
    end
    if not ADS_Utils.isHeadlessServer() then ADS_WasteOilView.update(dt) end
end

-- ==========================================================
--                      SAVE AND STREAMS
-- ==========================================================

function M:saveToXMLFile(xml, key)
    local state = M.instances[self]
    if not self.isServer or not state then return end
    xml:setValue(key .. "#liters", string.format("%.17g", state.liters))
    xml:setValue(key .. "#running", state.running)
    xml:setValue(key .. "#hatchOpen", state.hatchOpen)
    xml:setValue(key .. "#order", state.order)
end

function M:loadFromXMLFile(xml, key, reset)
    local state = self.adsWasteOilGenerator
    if not self.isServer or reset or not state then return end
    local liters = tonumber(xml:getValue(key .. "#liters", "0")) or 0
    state.liters = liters > 0 and math.min(liters, ADS_Config.WASTE_OIL_GENERATOR.CAPACITY_L) or 0
    state.running = state.liters > 0 and xml:getValue(key .. "#running", false)
    state.hatchOpen = xml:getValue(key .. "#hatchOpen", false)
    state.order = xml:getValue(key .. "#order")
end

local function writeState(stream, state)
    streamWriteBool(stream, state.running)
    streamWriteBool(stream, state.hatchOpen)
    -- Preserve both transfer bits: 00 idle, 10 external fill, 11 suction pump.
    -- The pump never runs outside a transfer, leaving 01 for the packing lock.
    streamWriteBool(stream, state.refillActive == true)
    streamWriteBool(stream, state.pumping == true or state.busy == true)
    streamWriteFloat32(stream, state.liters)
    streamWriteUIntN(stream, math.floor(state.outputKW * 1000 + 0.5), 13)
end

local function readState(stream, item, initial)
    local state = item.adsWasteOilGenerator
    state.running = streamReadBool(stream)
    state.hatchOpen = streamReadBool(stream)
    state.refillActive = streamReadBool(stream)
    local pumpOrPacking = streamReadBool(stream)
    state.pumping = state.refillActive and pumpOrPacking
    state.busy = not state.refillActive and pumpOrPacking
    state.liters = streamReadFloat32(stream)
    state.outputKW = streamReadUIntN(stream, 13) / 1000
    if state.visual then ADS_WasteOilView.sync(item, state, initial) end
end

function M:onWriteStream(stream, connection)
    if not connection:getIsServer() then writeState(stream, self.adsWasteOilGenerator) end
end

function M:onReadStream(stream, connection)
    if connection:getIsServer() then readState(stream, self, true) end
end

function M:onWriteUpdateStream(stream, connection, dirtyMask)
    if not connection:getIsServer() and streamWriteBool(stream, bit32.btest(dirtyMask, self.adsWasteOilGenerator.flag)) then
        writeState(stream, self.adsWasteOilGenerator)
    end
end

function M:onReadUpdateStream(stream, timestamp, connection)
    if connection:getIsServer() and streamReadBool(stream) then readState(stream, self, false) end
end
