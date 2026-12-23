-- ==========================================================
--  ADS_BatteryTester: two passive probes and a live V / SOC meter.
--  The server owns the transient connection and rechecks service access
--  while sampling the target.
-- ==========================================================

ADS_BatteryTester = ADS_BatteryTester or {}
local M = ADS_BatteryTester
local SPEC = "spec_" .. g_currentModName .. ".adsBatteryTester"
local SEGMENTS = { "a", "b", "c", "d", "e", "f", "g" }
local DIGITS = { [0] = "abcdef", "bc", "abdeg", "abcdg", "bcfg", "acdfg", "acdefg", "abc", "abcdefg", "abcdfg" }
local POLARITIES = { "Positive", "Negative" }
local BATTERY_ICON = "images/icons/workshop/workshop_performance_battery_charge.dds"
local LEGACY_TYPE = g_currentModName .. ".adsBatteryTester"
local ITEM_XML = g_currentModDirectory .. "objects/batteryTester/batteryTesterItem.xml"

local function config()
    return ADS_Config.HAND_TOOLS.BATTERY_TESTER
end

local function playConnectionChange(self, before, after)
    if self.isClient and ADS_Audio ~= nil and before ~= after then
        if before ~= nil then ADS_Audio.play(self, "tool.batteryTester.disconnect") end
        if after ~= nil then ADS_Audio.play(self, "tool.batteryTester.connect") end
    end
end

local function rootOf(target)
    if target ~= nil and target.getRootVehicle ~= nil then
        return target:getRootVehicle()
    end
    return target
end

local function canMeasure(target, player)
    if player == nil or player.isDeleted or target == nil or target.isDeleted or target.rootNode == nil or target.rootNode == 0
        or not ADS_Electrical.isValidBatteryTesterTarget(target) then
        return false
    end
    return ADS_Workshop.canUseServiceTools(target, player)
end

local function inRange(target, contact, player)
    if player == nil or player.rootNode == nil or player.rootNode == 0 or not canMeasure(target, player) then
        return false
    end
    local x, y, z = localToWorld(target.rootNode, contact[1], contact[2], contact[3])
    local px, py, pz = getWorldTranslation(player.rootNode)
    local dx, dy, dz = x - px, y - py, z - pz
    return dx * dx + dy * dy + dz * dz <= config().MAX_CABLE_DISTANCE ^ 2
end

-- ----------------------------------------------------------
--                    TARGET AND CONNECTION
-- ----------------------------------------------------------

local function onProbeRaycast(probe, actor, x, y, z, distance, nx, ny, nz, subShape, shapeId)
    if distance >= probe.distance or nx == nil or ny == nil or nz == nil then
        return true
    end
    local node = shapeId
    local mission = g_currentMission
    local target = mission:getNodeObject(actor)
    while target == nil and node ~= nil and node ~= 0 do
        target = mission:getNodeObject(node)
        node = getParent(node)
    end
    target = rootOf(target)
    if canMeasure(target, probe.player) then
        local px, py, pz = worldToLocal(target.rootNode, x, y, z)
        local dx, dy, dz = worldDirectionToLocal(target.rootNode, nx, ny, nz)
        probe.target, probe.distance = target, distance
        probe.contact = { px, py, pz, dx, dy, dz }
    end
    return true
end

local function aimAtBattery(player)
    if player == nil or player.targeter == nil then
        return nil
    end
    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil or dx == nil then
        return nil
    end
    local probe = { player = player, distance = math.huge, onProbeRaycast = onProbeRaycast }
    raycastAll(x, y, z, dx, dy, dz, config().AIM_DISTANCE, "onProbeRaycast", probe, nil, false, true)
    return probe.target, probe.contact
end

local function clearConnection(self, spec)
    if spec.target ~= nil then
        local previous = spec.target
        spec.target, spec.contact, spec.volts, spec.charge = nil, nil, nil, nil
        playConnectionChange(self, previous, nil)
        self:raiseDirtyFlags(spec.dirtyFlag)
    end
end

local function sample(self, spec, player)
    if not inRange(spec.target, spec.contact, player) then
        clearConnection(self, spec)
        return
    end
    local voltage, soc = ADS_Electrical.getBatteryTesterReadout(spec.target)
    if voltage == nil or soc == nil then
        clearConnection(self, spec)
        return
    end
    local volts = math.floor(math.clamp(voltage, 0, 99.99) * 100 + 0.5)
    local charge = math.floor(math.clamp(soc, 0, 1) * 100 + 0.5)
    if volts ~= spec.volts or charge ~= spec.charge then
        spec.volts, spec.charge = volts, charge
        self:raiseDirtyFlags(spec.dirtyFlag)
    end
end

function M.requestServer(self, player, target, contact)
    local spec = self[SPEC]
    if spec == nil or not self.isServer or self:getCarryingPlayer() ~= player or not self:getIsHeld() then
        return
    end
    if target == nil then
        clearConnection(self, spec)
        return
    end
    target = rootOf(target)
    if contact == nil or not canMeasure(target, player) then
        return
    end
    for i = 1, 6 do
        if not AdvancedDamageSystem.isFiniteNumber(contact[i]) then
            return
        end
    end
    local size = target.size or {}
    local function inside(value, offset, span)
        return math.abs(value - (offset or 0)) <= (span or 2) / 2 + 0.9
    end
    local nx, ny, nz = contact[4], contact[5], contact[6]
    local length = math.sqrt(nx * nx + ny * ny + nz * nz)
    if length < 0.5 or length > 1.5 or not inside(contact[1], size.widthOffset, size.width)
        or not inside(contact[2], (size.heightOffset or 0) + (size.height or 2) / 2, size.height)
        or not inside(contact[3], size.lengthOffset, size.length) or not inRange(target, contact, player) then
        return
    end
    local voltage = ADS_Electrical.getBatteryTesterReadout(target)
    if voltage == nil then
        return
    end
    local previous = spec.target
    spec.target = target
    spec.contact = { contact[1], contact[2], contact[3], nx / length, ny / length, nz / length }
    spec.elapsed = 0
    sample(self, spec, player)
    if spec.target ~= nil then playConnectionChange(self, previous, spec.target) end
    self:raiseDirtyFlags(spec.dirtyFlag)
    self:raiseActive()
end

-- ----------------------------------------------------------
--                        DISPLAY AND LEADS
-- ----------------------------------------------------------

local function setNode(node, visible)
    if node ~= nil and node ~= 0 then
        setVisibility(node, visible)
    end
end

local function drawDisplay(spec)
    if spec.lastVolts == spec.volts and spec.lastCharge == spec.charge and spec.displayReady then
        return
    end
    spec.displayReady = true
    spec.lastVolts, spec.lastCharge = spec.volts, spec.charge
    local function row(nodes, value)
        for i, digitNodes in ipairs(nodes) do
            local character = value:sub(i, i)
            local pattern = DIGITS[tonumber(character)] or (character == "-" and "g" or "")
            for j, segment in ipairs(SEGMENTS) do
                setNode(digitNodes[j], pattern:find(segment, 1, true) ~= nil)
            end
        end
    end
    local volts, charge = " -- ", " --"
    if spec.volts ~= nil and spec.charge ~= nil then
        volts = string.format("%04d", spec.volts)
        if spec.volts < 1000 then volts = " " .. volts:sub(2) end
        charge = string.format("%3d", spec.charge)
    end
    row(spec.voltageNodes, volts)
    row(spec.chargeNodes, charge)
    setNode(spec.decimal, spec.volts ~= nil)
    for i, node in ipairs(spec.bars) do
        setNode(node, spec.charge ~= nil and spec.charge >= i * 20)
    end
end

local function deleteLeads(spec)
    if spec.clips ~= nil then
        for _, clip in ipairs(spec.clips) do
            ADS_Cables.deleteCable(clip.cable)
            if entityExists(clip.node) then delete(clip.node) end
        end
    end
    spec.clips, spec.drawTarget, spec.drawContact = nil, nil, nil
    setNode(spec.parkedProbes, true)
end

local function mountProbe(node, target, contact, clipPoint, positive)
    local terminal = ADS_ConsumablePack.getBatteryTerminalNode(target, positive)
    if terminal ~= nil and terminal ~= 0 then
        local x, y, z = worldToLocal(target.rootNode, getWorldTranslation(terminal))
        setTranslation(node, x, y + 0.003, z)
        setDirection(node, 0, 0, -1, 0, 1, 0)
        return
    end
    if clipPoint ~= nil then
        local spread = ADS_Config.HAND_TOOLS.MOBILE_CHARGER.CLIP_SPREAD
        setTranslation(node, clipPoint.x + (positive and spread or -spread), clipPoint.y, clipPoint.z)
        setDirection(node, 0, 1, 0, positive and 1 or -1, 0, 0)
        return
    end
    -- A loose battery without a terminal marker uses the aimed surface.
    local nx, ny, nz = contact[4], contact[5], contact[6]
    local ax, az = nz, -nx
    local length = math.sqrt(ax * ax + az * az)
    if length < 0.01 then
        ax, az = 1, 0
    else
        ax, az = ax / length, az / length
    end
    local offset = positive and 0.047 or -0.047
    setTranslation(node, contact[1] + ax * offset + nx * 0.004,
        contact[2] + ny * 0.004, contact[3] + az * offset + nz * 0.004)
    setDirection(node, -az * ny, az * nx - ax * nz, ax * ny, nx, ny, nz)
end

local function updateLeads(self, spec)
    local target = spec.target
    if not self:getIsHeld() or target == nil or target.isDeleted
        or target.rootNode == nil or not entityExists(target.rootNode) then
        if spec.clips ~= nil then deleteLeads(spec) end
        return
    end
    if target == spec.drawTarget and spec.contact == spec.drawContact then
        return
    end
    deleteLeads(spec)
    spec.clips = {}
    local colors = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
    local clipPoint
    if not ADS_ConsumablePack.isPack(target) then
        clipPoint = ADS_Cables.getVehicleClipPoint(target, nil, colors)
        if clipPoint == nil then
            deleteLeads(spec)
            return
        end
    end
    for i, polarity in ipairs(POLARITIES) do
        local template, outlet = spec.templates[i], spec.outlets[i]
        if template == nil or template == 0 or outlet == nil or outlet == 0 then
            deleteLeads(spec)
            return
        end
        local node = clone(template, true, false, false)
        if node == nil or node == 0 then
            deleteLeads(spec)
            return
        end
        link(target.rootNode, node)
        mountProbe(node, target, spec.contact, clipPoint, i == 1)
        setVisibility(node, true)
        local endpoint = getChildAt(node, 1)
        local cable = ADS_Cables.createCable({
            kind = ADS_Cables.KIND.ROPE,
            adaptive = true,
            color = i == 1 and colors.COLOR_POS or colors.COLOR_NEG,
            diameterScale = 0.46,
            startLeadLength = 0.015,
            endLeadLength = 0.015,
            getStart = function()
                if entityExists(outlet) then return getWorldTranslation(outlet) end
            end,
            getEnd = function()
                if entityExists(endpoint) then return getWorldTranslation(endpoint) end
            end,
            getStartDirection = function()
                if entityExists(outlet) then return localDirectionToWorld(outlet, 0, 0, -1) end
            end,
            getEndDirection = function()
                if entityExists(endpoint) then return localDirectionToWorld(endpoint, 0, 0, -1) end
            end,
            getFloorIgnoreObjects = function() return target end
        })
        spec.clips[i] = { node = node, cable = cable }
        if cable == nil then
            deleteLeads(spec)
            return
        end
    end
    spec.drawTarget, spec.drawContact = target, spec.contact
    setNode(spec.parkedProbes, false)
end

-- ----------------------------------------------------------
--                      STREAM AND LIFECYCLE
-- ----------------------------------------------------------

function M:onWriteStream(streamId, connection)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(streamId, spec.target ~= nil) then
        NetworkUtil.writeNodeObject(streamId, spec.target)
        for i = 1, 6 do streamWriteFloat32(streamId, spec.contact[i]) end
        streamWriteUIntN(streamId, spec.volts, 14)
        streamWriteUIntN(streamId, spec.charge, 7)
    end
end

function M:onReadStream(streamId, connection)
    if not connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamReadBool(streamId) then
        local id = NetworkUtil.readNodeObjectId(streamId)
        local oldContact = spec.contact
        local contact, changed = {}, oldContact == nil
        for i = 1, 6 do
            contact[i] = streamReadFloat32(streamId)
            changed = changed or contact[i] ~= oldContact[i]
        end
        if id ~= spec.targetId then
            spec.target = nil
            spec.targetId = id
        end
        if changed then spec.contact = contact end
        spec.volts = streamReadUIntN(streamId, 14)
        spec.charge = streamReadUIntN(streamId, 7)
    else
        spec.target, spec.targetId, spec.contact, spec.volts, spec.charge = nil, nil, nil, nil, nil
    end
    spec.elapsed = config().UPDATE_MS
    self:raiseActive()
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if not connection:getIsServer() and streamWriteBool(streamId, bitAND(dirtyMask, self[SPEC].dirtyFlag) ~= 0) then
        M.onWriteStream(self, streamId, connection)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        local spec = self[SPEC]
        local previous = spec.targetId
        M.onReadStream(self, streamId, connection)
        playConnectionChange(self, previous, spec.targetId)
    end
end

function M:onLoad()
    local spec = self[SPEC]
    spec.dirtyFlag = self:getNextDirtyFlag()
    spec.elapsed = config().UPDATE_MS
    if not self.isClient then return end
    if ADS_Audio ~= nil then
        self.adsAudioToolKind = "batteryTester"
        ADS_Audio.loadToolSamples(self)
    end
    local function node(key)
        return I3DUtil.indexToObject(self.components, key, self.i3dMappings)
    end
    local function row(prefix, count)
        local result = {}
        for i = 1, count do
            result[i] = {}
            for j, segment in ipairs(SEGMENTS) do result[i][j] = node("lcd_" .. prefix .. i .. segment) end
        end
        return result
    end
    spec.voltageNodes, spec.chargeNodes = row("volts", 4), row("charge", 3)
    spec.decimal = node("lcd_decimal")
    spec.bars, spec.templates, spec.outlets = {}, {}, {}
    for i = 1, 5 do spec.bars[i] = node("lcd_bar" .. i) end
    for i, polarity in ipairs(POLARITIES) do
        spec.templates[i], spec.outlets[i] = node("clip" .. polarity), node("outlet" .. polarity)
    end
    spec.parkedProbes = node("parkedProbes")
    drawDisplay(spec)
end

function M:onDelete()
    if self.isClient then
        deleteLeads(self[SPEC])
        if ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(self) end
    end
end

function M:onHeldStart()
    local spec = self[SPEC]
    spec.elapsed = config().UPDATE_MS
    spec.conversionFailed = false
    self:raiseActive()
end

function M:onHeldEnd()
    local spec = self[SPEC]
    spec.actionTargetName, spec.actionText = nil, nil
    if self.isServer then clearConnection(self, spec) end
    if self.isClient then deleteLeads(spec) end
end

local function onLegacyItemLoaded(tool, vehicles, loadingState)
    if tool.isDeleted then return end
    local spec = tool[SPEC]
    spec.conversionStarted = false
    local item = vehicles ~= nil and vehicles[1] or nil
    if item ~= nil and loadingState == VehicleLoadingState.OK then
        -- Loading can finish synchronously while the hand-tool system is updating.
        spec.conversionStarted = true
        ADS_Canisters.deleteProxyDeferred(tool)
    else
        spec.conversionFailed = true
    end
end

local function convertLegacyTester(tool, spec, player)
    if not tool.isServer or tool.typeName ~= LEGACY_TYPE or spec.conversionStarted or spec.conversionFailed
        or player == nil or player.rootNode == nil or not tool:getIsHeld() then
        return false
    end
    -- A saved hand tool has no world pose of its own. Place its replacement
    -- within reach when the owner first equips the old tester.
    local x, y, z = localToWorld(player.rootNode, 0, 0.55, 0.65)
    local loading = VehicleLoadingData.new()
    loading:setFilename(ITEM_XML)
    loading:setPosition(x, y, z)
    loading:setOwnerFarmId(tool:getOwnerFarmId())
    loading:setPropertyState(VehiclePropertyState.OWNED)
    spec.conversionStarted = true
    loading:load(onLegacyItemLoaded, tool)
    return true
end

function M:onUpdate(dt)
    local spec = self[SPEC]
    local player = self:getCarryingPlayer()
    if convertLegacyTester(self, spec, player) then return end
    if self:getIsHeld() or spec.target ~= nil or spec.targetId ~= nil then self:raiseActive() end
    spec.elapsed = spec.elapsed + dt
    if spec.elapsed < config().UPDATE_MS then return end
    spec.elapsed = spec.elapsed % config().UPDATE_MS
    if self.isServer and spec.target ~= nil then
        if self:getIsHeld() then
            sample(self, spec, player)
        else
            clearConnection(self, spec)
        end
    end
    if self.isClient then
        if spec.targetId ~= nil then spec.target = NetworkUtil.getObject(spec.targetId) end
        drawDisplay(spec)
        updateLeads(self, spec)
        if spec.actionId ~= nil and player ~= nil and player == g_localPlayer and self:getIsHeld() then
            local connected = spec.target ~= nil or spec.targetId ~= nil
            local target = spec.target
            if not connected then target = aimAtBattery(player) end
            spec.actionTargetName = target ~= nil and not target.isDeleted and target:getFullName() or nil
            spec.actionText = g_i18n:getText(connected and "ads_battery_tester_disconnect" or "ads_battery_tester_connect")
            g_inputBinding:setActionEventText(spec.actionId, spec.actionText)
            g_inputBinding:setActionEventActive(spec.actionId, connected or target ~= nil)
        end
    end
end

function M:onProbeAction(actionName, inputValue)
    local spec = self[SPEC]
    local player = self:getCarryingPlayer()
    if inputValue <= 0 or player == nil or player ~= g_localPlayer or not self:getIsHeld() then return end
    local target, contact
    if spec.target == nil and spec.targetId == nil then
        target, contact = aimAtBattery(player)
        if target == nil then return end
    end
    if self.isServer then
        M.requestServer(self, player, target, contact)
    else
        ADS_BatteryTesterEvent.sendRequest(self, target, contact)
    end
end

function M:onDraw()
    local spec = self[SPEC]
    if self:getIsHeld() and g_localPlayer ~= nil and self:getCarryingPlayer() == g_localPlayer
        and spec.actionTargetName ~= nil and ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        ADS_Hud.showHandActionContext(spec.actionTargetName, BATTERY_ICON, InputAction.ACTIVATE_HANDTOOL, spec.actionText)
    end
end

function M.getSpec(tool)
    return tool ~= nil and not tool.isDeleted and tool[SPEC] or nil
end

function M:onRegisterActionEvents()
    local spec = self[SPEC]
    spec.actionId = nil
    spec.actionTargetName, spec.actionText = nil, nil
    if not self:getIsActiveForInput(true) then return end
    -- Press and release: a nearby door or gate holds the press-only setup, and the
    -- input refuses a second one.
    local _, id = self:addActionEvent(InputAction.ACTIVATE_HANDTOOL, self, M.onProbeAction,
        true, true, false, true, nil)
    spec.actionId = id
    if id ~= nil then
        g_inputBinding:setActionEventTextPriority(id, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventActive(id, false)
    end
end

function M.prerequisitesPresent()
    return true
end

function M.registerEventListeners(handToolType)
    for _, name in ipairs({ "onLoad", "onDelete", "onHeldStart", "onHeldEnd", "onUpdate", "onDraw",
        "onRegisterActionEvents", "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream" }) do
        SpecializationUtil.registerEventListener(handToolType, name, M)
    end
end
