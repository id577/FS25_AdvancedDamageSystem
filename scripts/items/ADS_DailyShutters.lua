-- Daily workshop roller shutters. Pull rail markers follow the shared Shift+R toggle.
-- Only this vehicle type owns the state. Native AnimatedVehicle handles
-- interpolation and positional sounds, including when the truck is parked.
-- Native Wipers drives the blades. The client clears rain from the swept
-- glass in travel order without changing replicated Washable state.
-- The electrical bay carries the ADS heater outlet and its replicated lead.
-- The shop and Vehicle Years share the Daily's ADS catalog year. The shop
-- groups paint selectors with the front guard and livery they customize.
ADS_DailyShutters = ADS_DailyShutters or {}
local M = ADS_DailyShutters
local MOD, DIR = g_currentModName, g_currentModDirectory
local SPEC = "spec_" .. MOD .. ".adsDailyShutters"
local NAMES = {"ShutterAir", "ShutterCharge", "ShutterTools", "ShutterWeld", "ShutterFluids"}
local REACH, DIAMETER = 2.2, 0.055
local trucks, visible = {}, {}
local focus, focusedAt, background, outline, glyph

-- The workshop owns deployment state. This code only poses the existing crane
-- at the progress received from the workshop, including during a reversal.
local CRANE_POSE_NODES = {
    turntable = "craneTurntable",
    boom = "craneBoom",
    extension = "craneExtension",
    hook = "craneHook",
    line = "craneLine",
    stowedLine = "craneStowedLine",
    cableStart = "craneCableStart",
    cableExit = "craneCableExit",
    feedLine = "craneFeedLine",
    innerLine = "craneInnerLine",
    feedGuide = "craneFeedGuide",
    dropPoint = "craneDropPoint",
    limitLine = "craneLimitLine",
    ram = "craneRam",
    ramRod = "craneRamRod",
    ramTarget = "craneRamTarget"
}

local function loadCranePose(vehicle)
    local pose = {}
    for property, mapping in pairs(CRANE_POSE_NODES) do
        local node = I3DUtil.indexToObject(vehicle.components, mapping, vehicle.i3dMappings)
        if node == nil or node == 0 then return nil end
        pose[property] = node
    end
    pose.hookX, pose.hookY, pose.hookZ = getTranslation(pose.hook)
    pose.extensionX, pose.extensionY, pose.extensionZ = getTranslation(pose.extension)
    pose.feedX, pose.feedY, pose.feedZ = getTranslation(pose.feedLine)
    pose.ramY, pose.ramZ = select(2, getTranslation(pose.ram))
    pose.ramBasePitch = math.atan2(0.06337, 0.71444)
    pose.ramBaseLength = math.sqrt(0.06337 ^ 2 + 0.71444 ^ 2)
    return pose
end

local function cranePhase(progress, start, finish)
    local phase = math.max(0, math.min(1, (progress - start) / (finish - start)))
    return phase * phase * (3 - 2 * phase)
end

local function setCraneProgress(pose, progress)
    if pose == nil then return end
    local stowed = progress <= 0
    if pose.stowed ~= stowed then
        setVisibility(pose.stowedLine, stowed)
        setVisibility(pose.line, not stowed)
        setVisibility(pose.innerLine, not stowed)
        pose.stowed = stowed
    end

    -- Pull the hook clear of its parking bar before slewing. Move the sliding
    -- section after the boom starts swinging out, then let the wire down.
    local lift = cranePhase(progress, 0, 0.27)
    local slew = cranePhase(progress, 0.24, 0.70)
    local telescope = 0.88 * cranePhase(progress, 0.47, 0.85)
    local payout = 1.95 * cranePhase(progress, 0.73, 1)
    local pitch = math.rad(18 * lift - 4.5 * cranePhase(progress, 0.56, 0.88))
    setRotation(pose.turntable, 0, math.rad(-76 * slew), 0)
    setRotation(pose.boom, pitch, 0, 0)
    setTranslation(pose.extension, pose.extensionX, pose.extensionY, pose.extensionZ - telescope)
    setScale(pose.limitLine, 1, 1, 1 + telescope / 1.693)

    if stowed then
        setTranslation(pose.feedLine, pose.feedX, pose.feedY, pose.feedZ)
        setRotation(pose.feedLine, 0, 0, 0)
        setScale(pose.feedLine, 1, 1, 1)
        setRotation(pose.ram, 0, 0, 0)
        setScale(pose.ramRod, 1, 1, 1)
        setRotation(pose.hook, 0, 0, 0)
        setTranslation(pose.hook, pose.hookX, pose.hookY, pose.hookZ)
        return
    end

    -- Route the payout line through the original guides as the boom pivots.
    -- The short lead moves between the winch and the first guide. Beyond that
    -- guide the wire follows the boom and the sliding section to the sheave.
    local gx, gy, gz = localToLocal(pose.feedGuide, pose.turntable, 0, 0, 0)
    local _, ly, lz = localToLocal(pose.feedGuide, pose.cableStart, 0, 0, 0)
    setRotation(pose.innerLine, math.atan2(-lz, -ly), 0, 0)
    setScale(pose.innerLine, 1, math.sqrt(ly * ly + lz * lz), 1)
    local _, fy, fz = localToLocal(pose.cableExit, pose.turntable, 0, 0, 0)
    fy, fz = fy - gy, fz - gz
    setTranslation(pose.feedLine, gx, gy, gz)
    setRotation(pose.feedLine, math.atan2(fy, -fz) - math.atan2(-0.0006, 2.5494), 0, 0)
    setScale(pose.feedLine, 1, 1, math.sqrt(fy * fy + fz * fz) / 2.54940007)

    local _, ry, rz = localToLocal(pose.ramTarget, pose.turntable, 0, 0, 0)
    ry, rz = ry - pose.ramY, rz - pose.ramZ
    setRotation(pose.ram, math.atan2(ry, -rz) - pose.ramBasePitch, 0, 0)
    local stroke = math.sqrt(ry * ry + rz * rz) - pose.ramBaseLength
    setScale(pose.ramRod, 1, 1, 1 + stroke / 0.191155)

    local x, y, z = localToLocal(pose.dropPoint, pose.turntable, 0, 0, 0)
    local weight = cranePhase(progress, 0.11, 0.44)
    local ux, uy, uz = worldDirectionToLocal(pose.turntable, 0, 1, 0)
    ux, uy, uz = ux * weight, 1 + (uy - 1) * weight, uz * weight
    local upLength = math.sqrt(ux * ux + uy * uy + uz * uz)
    ux, uy, uz = ux / upLength, uy / upLength, uz / upLength
    -- Project the turntable's forward direction onto the wire's upright plane
    -- so the hook swivels with the boom while hanging vertically on slopes.
    local dx, dy, dz = -ux * uz, -uy * uz, 1 - uz * uz
    setDirection(pose.hook, dx, dy, dz, ux, uy, uz)
    setDirection(pose.line, dx, dy, dz, ux, uy, uz)
    local drop = 0.1576 + payout
    local stowOffset = -0.0015 * (1 - lift)
    setTranslation(pose.hook, x - ux * drop, y - uy * drop, z - uz * drop + stowOffset)
    setTranslation(pose.line, x + ux * 0.015, y + uy * 0.015, z + uz * 0.015)
    setScale(pose.line, 1, drop + 0.015, 1)
end

-- The ADS station specialization owns the nine tools, both locker banks,
-- service fluids, workshop state and multiplayer requests. Only animation
-- and presentation of this particular vehicle belong to the truck.
function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "adsGetIsDailyServiceBayOpen", M.adsGetIsDailyServiceBayOpen)
    SpecializationUtil.registerFunction(vehicleType, "adsApplyDailyServiceCraneProgress", M.adsApplyDailyServiceCraneProgress)
end

function M:adsGetIsDailyServiceBayOpen(index)
    local spec = self[SPEC]
    local point = spec.points and spec.points[index]
    return point ~= nil and point.open and self:getAnimationTime(point.name) >= 0.999
end

function M:adsApplyDailyServiceCraneProgress(progress)
    local spec = self[SPEC]
    if spec.crane == nil then spec.crane = loadCranePose(self) end
    setCraneProgress(spec.crane, progress)
end

local function canMoveShutter(point)
    return not point.open or point.truck.adsCanCloseDailyServiceBay == nil
        or point.truck:adsCanCloseDailyServiceBay(point.index)
end


function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(AnimatedVehicle, specializations)
end

-- Only the two retired test packages used these exact store paths. Redirect
-- the in-memory save record before FS resolves the store item. The original
-- ID, lease, configurations and ADS history then follow the native loader.
local LEGACY = {
    ["$moddir$FS25_IVECO_Daily_4x4/daily.xml"] = "FS25_IVECO_Daily_4x4",
    ["$moddir$FS25_ADSDailyTest/daily.xml"] = "FS25_ADSDailyTest"
}
local DAILY_XML = "objects/ivecoDaily/daily.xml"
local DAILY_PATH = string.lower(DIR .. DAILY_XML)

-- A shop skin can wrap the title or rename the layout. Only move siblings in
-- the same layout, never detach a color button from its own row.
local function findPaintRows(element, option, paint)
    if type(element.sourceText) == "string" then
        local title = utf8ToUpper(element.sourceText)
        if title == option or title == paint then return title end
    end
    if not element.elements then return end
    local optionIndex, paintIndex
    for i, child in ipairs(element.elements) do
        local match, first, second = findPaintRows(child, option, paint)
        if first then return match, first, second end
        if match == option then optionIndex = i end
        if match == paint then paintIndex = i end
    end
    if optionIndex and paintIndex then
        if element.invalidateLayout then return element, optionIndex, paintIndex end
    elseif optionIndex then
        return option
    elseif paintIndex then
        return paint
    end
end

-- Keep native configuration indices and callbacks intact. Hidden rows retain
-- their paint selection when switching back from the unmarked body.
local function groupPaint(root, optionKey, paintKey, visible)
    local option, paint = g_i18n:getText(optionKey), g_i18n:getText(paintKey)
    if not option or not paint then return end
    local layout, index, paintIndex = findPaintRows(root, utf8ToUpper(option), utf8ToUpper(paint))
    if not index or not paintIndex then return end
    local row = layout.elements[paintIndex]
    local moved = paintIndex ~= index + 1
    if moved then
        table.remove(layout.elements, paintIndex)
        if paintIndex < index then index = index - 1 end
        table.insert(layout.elements, index + 1, row)
    end
    local changed = visible ~= nil and row.visible ~= visible
    if changed then row:setVisible(visible) end
    if moved or changed then layout:invalidateLayout() end
end

function M.orderGuardPaint(screen, storeItem)
    if ADS_Utils.isHeadlessServer() then return end
    if type(storeItem) ~= "table" or not storeItem.xmlFilename then storeItem = screen.storeItem end
    if not storeItem or string.lower(storeItem.xmlFilename or "") ~= DAILY_PATH then return end
    local layout = screen.configurationLayout or screen.configurationsLayout or screen
    groupPaint(layout, "ads_daily_guard", "ads_daily_guard_paint")
    local preview = screen.previewVehicles and screen.previewVehicles[1]
    local livery = (screen.configurations and screen.configurations.design8)
        or (preview and preview.configurations and preview.configurations.design8)
    groupPaint(layout, "ads_daily_livery", "ads_daily_stripe_paint", livery ~= 2)
end

-- Vehicle Years skips both lookup and decade registration for an already
-- populated spec. Keep its optional pack in sync without extending vehicle.xsd.
function M.registerStoreYear()
    local item = g_storeManager:getItemByXMLFilename(DIR .. DAILY_XML)
    if item == nil then return end
    if item.specs == nil then StoreItemUtil.loadSpecsFromXML(item) end
    if item.specs == nil then return end
    local entry = ADS_VehicleCatalog.vehicles[MOD .. ":" .. DAILY_XML]
    local year = entry and entry.features.year
    if year == nil then return end
    item.specs.year = year

    local pack = "VY_PACK_" .. tostring(math.floor(year / 10) * 10) .. "S"
    local items = g_storeManager:getPackItems(pack)
    if items == nil then return end
    for _, filename in ipairs(items) do
        if filename == item.xmlFilename then return end
    end
    g_storeManager:addPackItem(pack, item.xmlFilename)
end

local function redirectDaily(_, xml, key)
    local legacyMod = LEGACY[xml:getValue(key .. "#filename")]
    if legacyMod == nil or (g_modIsLoaded ~= nil and g_modIsLoaded[legacyMod]) then return end
    if g_storeManager:getItemByXMLFilename(DIR .. DAILY_XML) == nil then return end
    xml:setValue(key .. "#filename", "$moddir$" .. MOD .. "/" .. DAILY_XML)
    xml:setValue(key .. "#modName", MOD)
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)." .. MOD .. ".adsDailyShutters"
    Vehicle.xmlSchemaSavegame:register(XMLValueType.STRING, key .. "#vehicleUniqueId", "Vehicle using the heater lead")
    for _, name in ipairs(NAMES) do
        Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#" .. name, "Shutter open", false)
        if not (g_modIsLoaded and g_modIsLoaded.FS25_IVECO_Daily_4x4) then
            Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL,
                "vehicles.vehicle(?).FS25_IVECO_Daily_4x4.dailyShutters#" .. name, "Legacy shutter open", false)
        end
    end
    VehicleSystem.loadVehicleFromXML = Utils.prependedFunction(VehicleSystem.loadVehicleFromXML, redirectDaily)
end

function M.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onPostLoad", "onRegistered", "onDelete", "saveToXMLFile",
        "onUpdateTick", "onLeaveVehicle", "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
end

function M:onLoad()
    local spec = self[SPEC]
    spec.flag = self:getNextDirtyFlag()
    spec.points = {}
    for i, name in ipairs(NAMES) do
        local node = I3DUtil.indexToObject(self.components, name .. "Point", self.i3dMappings)
        spec.points[i] = {node=node, name=name, truck=self, index=i, open=false}
    end
    local anchor = I3DUtil.indexToObject(self.components, "dailyPowerOutlet", self.i3dMappings)
    if anchor ~= nil and anchor ~= 0 then ADS_PowerOutlet.mountOnDaily(self, anchor, DIR) end
end

local GLASS_PARAM = "scratches_dirt_snow_wetness"
local SECTORS = 6

function M:onRegistered()
    if self.adsPowerOutlet ~= nil and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
        ADS_PowerOutlet.onFinalizePlacement(self)
    end
    if not self.isClient or ADS_Utils.isHeadlessServer() then return end
    trucks[self] = true
    if self.spec_wipers == nil or not self.spec_wipers.hasWipers then return end
    local glass = {reference = I3DUtil.indexToObject(self.components, "CabExterior_glass", self.i3dMappings),
        cleared = {}, previous = 0}
    for i = 1, SECTORS do
        glass[i] = I3DUtil.indexToObject(self.components, "wipeGlass" .. i, self.i3dMappings)
    end
    self[SPEC].glass = glass
end

local function restoreGlass(glass)
    local _, _, _, wet = getShaderParameter(glass.reference, GLASS_PARAM, 0)
    for i = 1, SECTORS do
        if glass.cleared[i] then
            setShaderParameter(glass[i], GLASS_PARAM, nil, nil, nil, wet, false)
            glass.cleared[i] = nil
        end
    end
    glass.previous, glass.active = 0, false
end

function M:onLeaveVehicle()
    local glass = self[SPEC].glass
    if glass and glass.active then restoreGlass(glass) end
end

function M:onUpdateTick(dt)
    local glass = self[SPEC].glass
    if glass == nil then return end
    if not self:getIsControlled() then
        if glass.active then restoreGlass(glass) end
        return
    end
    local moving = self:getIsAnimationPlaying("wipers")
    if not moving and not glass.active then return end

    -- Both blades share normalized travel. Include sectors crossed between
    -- ticks and let droplets build back up during intermittent pauses.
    local position = moving and self:getAnimationTime("wipers") or 0
    local first = math.min(glass.previous, position) * SECTORS
    local last = math.max(glass.previous, position) * SECTORS
    local _, _, _, wet = getShaderParameter(glass.reference, GLASS_PARAM, 0)
    local rate = ADS_Config.FIELD_SERVICE_SKID.DAILY_GLASS_RECOVERY
    local recovery = dt * (rate.BASE + rate.RAIN * self.spec_wipers.lastRainScale) / 1000
    glass.active = moving
    for i = 1, SECTORS do
        local amount = glass.cleared[i]
        if first < last and first < i and last > i - 1 then
            amount = 1
        elseif amount then
            amount = math.max(0, amount - recovery)
        end
        if amount then
            setShaderParameter(glass[i], GLASS_PARAM, nil, nil, nil, wet * (1 - amount), false)
            glass.cleared[i] = amount > 0 and amount or nil
            if amount > 0 then glass.active = true end
        end
    end
    glass.previous = position
end

function M:onDelete()
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onDelete(self) end
    trucks[self] = nil
    if focus ~= nil and focus.truck == self then focus = nil end
    for i = #visible, 1, -1 do
        if visible[i].truck == self then table.remove(visible, i) end
    end
end

function M:onPostLoad(savegame)
    if not self.isServer or savegame == nil or savegame.resetVehicles then return end
    local key = savegame.key .. "." .. MOD .. ".adsDailyShutters"
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.loadFromXMLFile(self, savegame.xmlFile, key, false) end
    if not savegame.xmlFile:hasProperty(key) then
        key = savegame.key .. ".FS25_IVECO_Daily_4x4.dailyShutters"
    end
    for _, p in ipairs(self[SPEC].points) do
        p.open = savegame.xmlFile:getValue(key .. "#" .. p.name, false)
        if p.open then self:setAnimationTime(p.name, 1, true, false) end
    end
end

function M:saveToXMLFile(xml, key)
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.saveToXMLFile(self, xml, key) end
    for _, p in ipairs(self[SPEC].points) do xml:setValue(key .. "#" .. p.name, p.open) end
end

-- Replicate target state once per change. A joining client also gets the
-- current pose, so it can finish an in-flight movement without a new click.
local function move(p, open, start)
    p.open = open
    p.truck:playAnimation(p.name, open and 1 or -1, start, true)
end

function M:onWriteStream(streamId, connection)
    for _, p in ipairs(self[SPEC].points) do
        streamWriteBool(streamId, p.open)
        streamWriteUIntN(streamId, math.floor(self:getAnimationTime(p.name) * 255 + 0.5), 8)
    end
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onWriteStream(self, streamId) end
end

function M:onReadStream(streamId, connection)
    for _, p in ipairs(self[SPEC].points) do
        p.open = streamReadBool(streamId)
        local pos = streamReadUIntN(streamId, 8) / 255
        self:setAnimationTime(p.name, pos, true, false)
        if pos ~= (p.open and 1 or 0) then move(p, p.open, pos) end
    end
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onReadStream(self, streamId) end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.flag)) then
        for _, p in ipairs(spec.points) do streamWriteBool(streamId, p.open) end
    end
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onWriteUpdateStream(self, streamId, connection, dirtyMask) end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then return end
    if streamReadBool(streamId) then
        for _, p in ipairs(self[SPEC].points) do
            local open = streamReadBool(streamId)
            if open ~= p.open then move(p, open, self:getAnimationTime(p.name)) end
        end
    end
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onReadUpdateStream(self, streamId, timestamp, connection) end
end

local function freeHands(player)
    return player ~= nil and player.rootNode ~= nil and player.rootNode ~= 0 and not player:getIsInVehicle()
        and not player:getAreHandsHoldingObject() and not player:getIsHoldingHandTool()
end

local function canUse(truck, player)
    return math.abs(truck:getLastSpeed()) <= 0.5 and g_currentMission.accessHandler:canPlayerAccess(truck, player)
end

-- Measure reach from the player's body, not the camera. The open grip is
-- 2.36 m above ground; a sphere centred on the player's feet would lock it open.
local function reachable(p, px, py, pz)
    local x,y,z = worldToLocal(p.node, px, py, pz)
    if p.index == 5 then
        if z >= 0 then return false end
    elseif (p.index == 1 or p.index == 3) and x <= 0 or (p.index == 2 or p.index == 4) and x >= 0 then
        return false
    end
    return x*x + z*z <= REACH*REACH and y > -3.2 and y < 1.6
end

local function unobstructed(p, cx, cy, cz, x, y, z)
    local dx, dy, dz = x-cx, y-cy, z-cz
    local length = math.sqrt(dx*dx+dy*dy+dz*dz)
    if length <= 0.09 then return true end
    local mask = CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.TERRAIN
        + CollisionFlag.TREE + CollisionFlag.VEHICLE
    local node = RaycastUtil.raycastClosest(cx, cy, cz, dx/length, dy/length, dz/length, length-0.07, mask)
    return node == nil or node == 0 or node == p.truck.rootNode or g_currentMission:getNodeObject(node) == p.truck
end

local function requestServer(truck, player, index, open)
    local spec = truck ~= nil and truck[SPEC]
    local p = spec and spec.points and spec.points[index]
    if not p or not truck.isServer or not canMoveShutter(p) or open == p.open or not freeHands(player)
        or not canUse(truck, player) or truck:getIsAnimationPlaying(p.name) then return end
    local x,y,z = getWorldTranslation(player.rootNode)
    if not reachable(p, x,y,z) or not unobstructed(p, x,y+1.45,z, getWorldTranslation(p.node)) then
        return
    end
    move(p, open, open and 0 or 1)
    truck:raiseDirtyFlags(spec.flag)
    truck:raiseActive()
end

ADS_DailyShutterRequestEvent = {}
local Request = ADS_DailyShutterRequestEvent
local mt = Class(Request, Event)
InitEventClass(Request, "ADS_DailyShutterRequestEvent")

function Request.emptyNew()
    return Event.new(mt)
end

function Request:writeStream(streamId)
    NetworkUtil.writeNodeObject(streamId, self.truck)
    streamWriteUIntN(streamId, self.index-1, 3)
    streamWriteBool(streamId, self.open)
end

function Request:readStream(streamId, connection)
    local truck = NetworkUtil.readNodeObject(streamId)
    local index = streamReadUIntN(streamId, 3)+1
    local open = streamReadBool(streamId)
    if not connection:getIsServer() and truck ~= nil and truck.getIsSynchronized ~= nil and truck:getIsSynchronized() then
        requestServer(truck, g_currentMission.connectionsToPlayer[connection], index, open)
    end
end

local function usableContext(player)
    return (ADS_ServicePointHud == nil or ADS_ServicePointHud.getHandsEnabled())
        and player ~= nil and player.isControlled and player.hands ~= nil and player.hands.spec_hands ~= nil
        and player.hands.spec_hands.pickUpActionEventId ~= nil and freeHands(player)
        and not g_gui:getIsGuiVisible() and g_inputBinding:getContextName() == PlayerInputComponent.INPUT_CONTEXT_NAME
        and g_currentMission.hud ~= nil and g_currentMission.hud.isVisible
end

local function aim(p, camera, cx, cy, cz)
    local x,y,z = getWorldTranslation(p.node)
    local _,_,depth = worldToLocal(camera, x,y,z)
    if depth >= -getNearClip(camera) then return end
    local u,v,d = project(x,y,z)
    if u <= 0 or u >= 1 or v <= 0 or v >= 1 or (d and (d < 0 or d > 1)) then return end
    if not unobstructed(p, cx,cy,cz, x,y,z) then return end
    p.x, p.y = u, v
    return ((u-0.5)*g_screenAspectRatio)^2 + (v-0.5)^2
end

local function interact(p, player)
    if not usableContext(player) or not trucks[p.truck] then return false end
    -- The camera projection is valid during HUD drawing. Reusing the last
    -- visible focus avoids projecting with a different render pass on input.
    if focusedAt == nil or g_time - focusedAt > 200 or p.truck:getIsAnimationPlaying(p.name)
        or not reachable(p, getWorldTranslation(player.rootNode)) then return false end
    if not canMoveShutter(p) then return true end
    if p.truck.isServer then
        requestServer(p.truck, player, p.index, not p.open)
    else
        local event = Request.emptyNew()
        event.truck, event.index, event.open = p.truck, p.index, not p.open
        g_client:getServerConnection():sendEvent(event)
    end
    return true
end

-- ADS_PlayerInput already owns the native empty-hands primary action.
-- Consume both edges of a shutter click even if the player turns away.
local listener = {}

function M.useFocus(player)
    if focus == nil or player == nil or player ~= g_localPlayer or not interact(focus, player) then return false end
    focus = nil
    return true
end

function M.getFocusTitle(player)
    if focus == nil or player ~= g_localPlayer or g_time - focusedAt > 200 or not usableContext(player) then return nil end
    if not canMoveShutter(focus) then return g_i18n:getText("ads_daily_shutter_busy") end
    return g_i18n:getText(focus.open and "ads_daily_shutter_close" or "ads_daily_shutter_open")
end

local function tile(file, column, row)
    local overlay = Overlay.new(DIR .. "images/textures/ui/" .. file .. ".dds", 0,0,0,0)
    overlay:setUVs(GuiUtils.getUVs({column*256,row*256,256,256},{512,512}))
    return overlay
end

local function drawLayer(layer, x,y,h,r,g,b,a)
    local w = h / g_screenAspectRatio
    layer:setPosition(x-w*0.5,y-h*0.5)
    layer:setDimension(w,h)
    layer:setColor(r,g,b,a)
    layer:render()
end

local function drawPoint(p, selected)
    if not background then
        background = tile("servicePointMarker",0,0)
        outline = tile("servicePointMarker",1,0)
        glyph = {tile("dailyShutters",0,0),tile("dailyShutters",1,0)}
    end
    local x,y = p.x,p.y
    if selected then
        drawLayer(background,x,y,DIAMETER,0.037,0.041,0.012,0.98)
        drawLayer(outline,x,y,DIAMETER,0.61,0.67,0.043,1)
    else
        drawLayer(background,x,y,DIAMETER,0.016,0.015,0.011,0.98)
        drawLayer(outline,x,y,DIAMETER,0.35,0.40,0.028,1)
    end
    drawLayer(glyph[p.open and 2 or 1],x,y,DIAMETER*0.68,1,0.89,0.6,1)
end

function listener:draw()
    focus = nil
    local player = g_localPlayer
    if next(trucks) == nil or not usableContext(player) then return end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil then return end
    local px,py,pz = getWorldTranslation(player.rootNode)
    local cx,cy,cz = getWorldTranslation(camera)
    local best, count = (DIAMETER*0.5)^2, 0
    for truck in pairs(trucks) do
        local tx,ty,tz = getWorldTranslation(truck.rootNode)
        if (tx-px)^2+(ty-py)^2+(tz-pz)^2 < 72 and canUse(truck,player) then
            for _, p in ipairs(truck[SPEC].points) do
                if reachable(p,px,py,pz) and not truck:getIsAnimationPlaying(p.name) then
                    local distance = aim(p,camera,cx,cy,cz)
                    if distance then
                        count = count+1
                        visible[count] = p
                        if distance <= best then best,focus = distance,p end
                    end
                end
            end
        end
    end
    for i=1,count do drawPoint(visible[i], visible[i]==focus) end
    if not focus then return end
    focusedAt = g_time
    local title = M.getFocusTitle(player)
    local id = player.hands.spec_hands.pickUpActionEventId
    g_inputBinding:setActionEventActive(id, true)
    g_inputBinding:setActionEventText(id, title)
    local x,y = focus.x, focus.y + (focus.y < 0.1 and 0.04 or -0.057)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(0,0,0,1)
    renderText(x+0.001,y-0.001,0.017,title)
    setTextColor(1,0.95,0.8,1)
    renderText(x,y,0.017,title)
    setTextColor(1,1,1,1)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

function listener:deleteMap()
    if background then
        background:delete()
        outline:delete()
        for _, icon in ipairs(glyph) do icon:delete() end
    end
    background, outline, glyph, focus = nil,nil,nil,nil
    trucks, visible = {}, {}
end

-- Only client trucks enter the draw registry in onRegistered.
addModEventListener(listener)
