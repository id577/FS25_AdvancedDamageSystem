-- The EM-100 is a read-only view of its owner's grid account. Only the door
-- and selected page belong to the cabinet. Buying, selling and pressing
-- RESET never change a farm's energy, tariff breakdown or bill.
-- Joiners get the final pose. Each accepted press travels once as an
-- ordered event, including repeated presses that leave the same page.
-- Confirmed actions start their spatial sound and animation together.
ADS_ElectricityMeter = ADS_ElectricityMeter or {}
local M = ADS_ElectricityMeter
M.instances = {}

local animations, elapsed = {}, 0
local controls = {"doorPivot", "latchPivot", "menuButton", "resetButton", "display"}
local icons = "images/icons/service/portableEquipment/em100"
local OPEN, CLOSE = icons .. "Open.dds", icons .. "Close.dds"
local MENU, RESET = icons .. "Menu.dds", icons .. "Reset.dds"

-- ==========================================================
--                       INSTRUMENT FACE
-- ==========================================================

-- Eight seven-segment slots per row. Keep the zero before the decimal
-- point and sacrifice fractional places before saturating the counter.
local DIGITS = {[0]=63, 6, 91, 79, 102, 109, 125, 7, 127, 111}
local slots = {}

local function number(value, decimals)
    local n = math.floor(value * 10^decimals + 0.5)
    while n > 99999999 and decimals > 0 do
        decimals = decimals - 1
        n = math.floor(value * 10^decimals + 0.5)
    end
    return math.min(99999999, math.max(0, n)), decimals
end

local function writeRow(node, left, right, value, decimals)
    for i = 8, 1, -1 do
        slots[i] = (value > 0 or i >= 8 - decimals) and DIGITS[value % 10] or 0
        value = math.floor(value / 10)
    end
    setShaderParameter(node, left, slots[1], slots[2], slots[3], slots[4], false)
    setShaderParameter(node, right, slots[5], slots[6], slots[7], slots[8], false)
end

local function showReading(state, reading, tariff)
    if reading == nil then
        if state.visible then setVisibility(state.display, false) end
        state.visible = false
        return
    end
    local page = state.page
    local top, bottom
    if page == 0 then
        top, bottom = reading.kWh, reading.lifetimeKWh
    elseif page == 1 then
        top, bottom = reading.dayKWh, reading.nightKWh
    else
        top, bottom = reading.kw, reading.cost
        -- The atlas only has a euro sign. Keep COST unitless for other currencies.
        local euro = g_i18n.getCurrencySymbol ~= nil and g_i18n:getCurrencySymbol(true) == "€"
        if euro ~= state.euro then
            setShaderParameter(state.display, "showEuro", euro and 1 or 0, 0, 0, 0, false)
            state.euro = euro
        end
    end
    local a, ad = number(top, (page == 2 or top < 1) and 2 or 1)
    local b, bd = number(bottom, (page == 2 or bottom < 1) and 2 or 1)
    if a ~= state.top or ad ~= state.ad then
        writeRow(state.display, "upperDigitsA", "upperDigitsB", a, ad)
    end
    if b ~= state.bottom or bd ~= state.bd then
        writeRow(state.display, "lowerDigitsA", "lowerDigitsB", b, bd)
    end
    if page ~= state.shownPage or tariff ~= state.tariff or ad ~= state.ad or bd ~= state.bd then
        setShaderParameter(state.display, "lcdState", page, tariff, ad, bd, false)
    end
    state.top, state.bottom, state.ad, state.bd = a, b, ad, bd
    state.shownPage, state.tariff = page, tariff
    if not state.visible then setVisibility(state.display, true) end
    state.visible = true
end

local function refreshDisplays()
    local root = g_localPlayer and g_localPlayer.rootNode
    local farmId = g_currentMission and g_currentMission:getFarmId()
    local x, y, z
    if root and root ~= 0 then x, y, z = getWorldTranslation(root) end
    local limit = ADS_Config.ELECTRICITY.METER.DISPLAY_DISTANCE_M ^ 2
    local reading, tariff
    for item in pairs(M.instances) do
        local state = item.adsElectricityMeter
        if state.visual then
            local nearby = x and farmId and item:getOwnerFarmId() == farmId
                and (state.x - x)^2 + (state.y - y)^2 + (state.z - z)^2 <= limit
            if nearby and tariff == nil then
                reading = ADS_Electricity.getFarmReading(farmId)
                tariff = ADS_Electricity.getActiveTariff()
            end
            showReading(state, nearby and reading or nil, tariff)
        end
    end
end

-- ==========================================================
--                       CABINET MOTION
-- ==========================================================

local function setDoor(state, door, latch)
    setRotation(state.doorPivot, 0, math.rad(-120) * door, 0)
    setRotation(state.latchPivot, 0, 0, math.rad(-90) * latch)
end

local function smooth(t)
    t = math.max(0, math.min(1, t))
    return t * t * (3 - 2 * t)
end

local function animate(state, remaining)
    local cfg = ADS_Config.ELECTRICITY.METER
    if state.action == "door" then
        -- Unlock before swinging the door. Closing retraces the same path.
        local t = state.open and cfg.LATCH_MS + cfg.DOOR_MS - remaining or remaining
        setDoor(state, smooth((t - cfg.LATCH_MS) / cfg.DOOR_MS), smooth(t / cfg.LATCH_MS))
    else
        local stroke = state.action == "menu" and 0.00145 or 0.00091
        local depth = smooth(1 - math.abs(2 * remaining / cfg.BUTTON_MS - 1)) * stroke
        setTranslation(state.button, state.bx, state.by, state.bz - depth)
    end
    if remaining <= 0 then animations[state] = nil end
end

local function setState(state, open, page, action)
    local cfg = ADS_Config.ELECTRICITY.METER
    local duration = action == "door" and cfg.LATCH_MS + cfg.DOOR_MS or cfg.BUTTON_MS
    if animations[state] then
        if action == "door" and state.action == "door" and open ~= state.open then
            -- Two confirmations can arrive in one frame. Reverse from the
            -- current hinge position instead of jumping to the far stop.
            duration = duration - math.max(0, state.busyUntil - g_time)
        else
            animate(state, 0)
        end
    end
    local snapDoor = action == nil or not state.visual or (action ~= "door" and open ~= state.open)
    state.open, state.page, state.action = open, page, action
    if snapDoor then
        -- The server needs the latch at its authoritative world position
        -- for reach checks, even when it never draws an animation.
        setDoor(state, open and 1 or 0, open and 1 or 0)
    end
    if action == nil then
        state.busyUntil = 0
    else
        state.busyUntil = g_time + duration
        if state.visual then
            if action == "door" then
                -- The closing sample hits the frame at DOOR_MS, before the latch turns.
                ADS_Audio.playAt(open and "world.meter.open" or "world.meter.close", state.doorPivot)
            else
                state.button = action == "menu" and state.menuButton or state.resetButton
                state.bx, state.by, state.bz = getTranslation(state.button)
                ADS_Audio.playAt("world.button.press", state.button)
            end
            animations[state] = true
        end
    end
    if state.visual and state.shownPage ~= page then elapsed = ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS end
end

function M.update(dt)
    if not next(M.instances) or ADS_Utils.isHeadlessServer() then return end
    for state in pairs(animations) do animate(state, math.max(0, state.busyUntil - g_time)) end
    elapsed = elapsed + dt
    local interval = ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS
    if elapsed < interval then return end
    elapsed = elapsed % interval
    refreshDisplays()
end

-- ==========================================================
--                      PLAYER CONTROLS
-- ==========================================================

function M.getControlKey(item, player, action, includePreview)
    if not M.instances[item] or not player or item.isDeleted or item.isDeleting or item.markedForDeletion
        or not item.rootNode or item.rootNode == 0 or not item:getIsSynchronized() then return end
    local state = item.adsElectricityMeter
    if g_time < state.busyUntil then return end
    local node, key, expected, icon
    if action == "door" then
        node, key = state.latchPivot, state.open and "ads_em100_close" or "ads_em100_open"
        expected, icon = state.open and 1 or 0, state.open and CLOSE or OPEN
    elseif state.open and action == "menu" then
        node, key, expected, icon = state.menuButton, "ads_em100_menu", state.page, MENU
    elseif state.open and action == "reset" then
        node, key, expected, icon = state.resetButton, "ads_em100_reset", state.page, RESET
    else
        return
    end
    local farmId = player.farmId or (player.getFarmId and player:getFarmId())
    if not farmId or farmId <= 0 or farmId == FarmManager.SPECTATOR_FARM_ID or farmId ~= item:getOwnerFarmId()
        or not ADS_PowerOutlet.isInReach(item, player, node, ADS_Config.ROOM_PROBE.HEAT.REACH_M)
        or player:getHeldHandTool() ~= nil or player:getAreHandsHoldingObject()
        or ADS_PowerOutlet.getHeldOutlet(player) ~= nil
        or (ADS_MainsCord ~= nil and ADS_MainsCord.getHeld(player) ~= nil) then return end
    local _, _, side = worldToLocal(item.rootNode, getWorldTranslation(player.rootNode))
    if side > 0 then return key, node, expected, icon end
    if includePreview then return nil, node end
end

function M.requestServer(item, player, action, expected)
    if not item or not item.isServer then return false end
    local key, node, current = M.getControlKey(item, player, action)
    if not key or expected ~= current or not ADS_WallMount.canSeeControl(item, player, node) then return false end
    local state = item.adsElectricityMeter
    local open, page = state.open, state.page
    if action == "door" then open = not open
    elseif action == "menu" then page = (page + 1) % 3
    else page = 0 end
    setState(state, open, page, action)
    ADS_ElectricityMeterEvent.confirm(item, action, open, page)
    return true
end

function M.applyConfirmation(item, action, open, page)
    if not item or item.isServer or not M.instances[item] or item.isDeleted or item.isDeleting
        or item.markedForDeletion or page > 2 then return end
    local state = item.adsElectricityMeter
    if action == "door" and state.open == open then action = nil end
    setState(state, open, page, action)
end

-- ==========================================================
--                       PLACEABLE LIFECYCLE
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(ADS_WallMount, specializations)
end

function M.registerXMLPaths(schema, basePath)
    for _, key in ipairs(controls) do
        schema:register(XMLValueType.NODE_INDEX, basePath .. ".electricityMeter#" .. key, "EM-100 " .. key)
    end
end

function M.registerSavegameXMLPaths(schema, basePath)
    schema:register(XMLValueType.BOOL, basePath .. "#open", "Cabinet door open", false)
    schema:register(XMLValueType.INT, basePath .. "#page", "Selected LCD page", 0)
end

function M.registerEventListeners(placeableType)
    for _, name in ipairs({"onLoad", "onFinalizePlacement", "onDelete", "onWriteStream", "onReadStream"}) do
        SpecializationUtil.registerEventListener(placeableType, name, M)
    end
end

function M:onLoad()
    local state = {open = false, page = 0, busyUntil = 0,
        visual = self.isClient and not ADS_Utils.isHeadlessServer()}
    for _, key in ipairs(controls) do
        local node = self.xmlFile:getValue("placeable.electricityMeter#" .. key, nil, self.components, self.i3dMappings)
        if not node or node == 0 then return end
        state[key] = node
    end
    self.adsElectricityMeter = state
    if state.visual then setVisibility(state.display, false) end
end

function M:onFinalizePlacement()
    local state = self.adsElectricityMeter
    if not state or self.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW then return end
    M.instances[self] = true
    if state.visual then
        state.x, state.y, state.z = getWorldTranslation(self.rootNode)
        elapsed = ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS
    end
end

function M:onDelete()
    M.instances[self] = nil
    if self.adsElectricityMeter then animations[self.adsElectricityMeter] = nil end
end

function M.clear()
    M.instances, animations, elapsed = {}, {}, 0
end

-- ==========================================================
--                    SAVEGAME AND REPLICATION
-- ==========================================================

function M:saveToXMLFile(xmlFile, key)
    local state = self.adsElectricityMeter
    if not self.isServer or not state then return end
    xmlFile:setValue(key .. "#open", state.open)
    xmlFile:setValue(key .. "#page", state.page)
end

function M:loadFromXMLFile(xmlFile, key, reset)
    if not self.isServer or not self.adsElectricityMeter or reset then return end
    local page = xmlFile:getValue(key .. "#page", 0)
    setState(self.adsElectricityMeter, xmlFile:getValue(key .. "#open", false), (page == 1 or page == 2) and page or 0)
end

function M:onWriteStream(streamId)
    local state = self.adsElectricityMeter
    streamWriteBool(streamId, state and state.open or false)
    streamWriteUIntN(streamId, state and state.page or 0, 2)
end

function M:onReadStream(streamId)
    local open, page = streamReadBool(streamId), streamReadUIntN(streamId, 2)
    if self.adsElectricityMeter and page <= 2 then setState(self.adsElectricityMeter, open, page) end
end
