-- Move only the retired prototypes to the integrated truck at load time.
g_currentModName, g_currentModDirectory = "FS25_AdvancedDamageSystem", "/ads/"
g_modIsLoaded = {}
local spec = "spec_" .. g_currentModName .. ".adsDailyShutters"
local function noop() end
local function no() return false end
Event, Class, InitEventClass, addModEventListener = {}, noop, noop, noop
XMLValueType = {BOOL = 1, FLOAT = 2}
local saveTypes = {}
Vehicle = {xmlSchemaSavegame = {register = function(_, valueType, field) saveTypes[field] = valueType end}}
VehicleSystem = {loadVehicleFromXML = function(_, xml, key, reset)
    return xml:getValue(key .. "#filename"), reset
end}
Utils = {prependedFunction = function(original, before)
    return function(...)
        before(...)
        return original(...)
    end
end}
local available = true
g_storeManager = {getItemByXMLFilename = function(_, file)
    assert(file == "/ads/objects/ivecoDaily/daily.xml")
    if available then return {} end
end}
dofile("scripts/items/ADS_DailyShutters.lua")
local M = ADS_DailyShutters
M.initSpecialization()
assert(saveTypes["vehicles.vehicle(?)." .. g_currentModName .. ".adsDailyShutters#dailyCargoSlideTime"] == XMLValueType.FLOAT)

-- Each tray carries the joint frame while the load reacts against the
-- vehicle's own dynamic root. The two trays extend in opposite directions.
local function checkCargoJoints(typeName, tray, stroke)
    local registered = {}
    SpecializationUtil = {registerOverwrittenFunction = function(_, name, fn) registered[name] = fn end}
    M.registerOverwrittenFunctions({name = g_currentModName .. "." .. typeName})
    SpecializationUtil = nil
    local lock = assert(registered.lockTensionBeltObject, typeName)
    local root, closed, extended = {}, tray.x, tray.x + stroke
    local vehicle = {[spec]={}, isServer=true, spec_tensionBelts={linkNode=tray}}
    local calls, links = 0, 0
    local function native(self, id, joints, dynamic, node, obj)
        assert(dynamic and node == root and obj.id == id)
        calls = calls + 1
        if self.isServer and not joints[id] then
            joints[id] = {jointTransform={parent=node, x=tray.x+obj.offset, y=tray.y+0.21, z=tray.z-0.15}}
        end
    end
    getParent = function(f) return f.parent end
    localToLocal = function(f, t) return f.x-t.x, f.y-t.y, f.z-t.z end
    localRotationToLocal = function() return 0, 0, 0 end
    link = function(t, f) f.parent = t; links = links + 1 end
    setTranslation = function(f, x, y, z) f.x, f.y, f.z = x, y, z end
    setRotation = function(_, x, y, z) assert(x == 0 and y == 0 and z == 0) end
    for i, initial in ipairs({closed, extended}) do
        local joints, box = {}, {id=i, offset=-0.16}
        tray.x = initial
        lock(vehicle, native, i, joints, true, root, box)
        local frame = joints[i].jointTransform
        assert(frame.parent == tray and math.abs(frame.x-box.offset) < 1e-6)
        assert(math.abs(frame.y-0.21) < 1e-6 and math.abs(frame.z+0.15) < 1e-6)
        tray.x = i == 1 and extended or closed
        lock(vehicle, native, i, joints, true, root, box)
        assert(links == i and joints[i].jointTransform == frame)
    end
    vehicle.isServer = false
    lock(vehicle, native, 3, {}, true, root, {id=3})
    assert(calls == 5 and links == 2)
    if registered.setTensionBeltsActive ~= nil then
        local toggle = registered.setTensionBeltsActive
        local belts = vehicle.spec_tensionBelts
        belts.sortedBelts = {[4] = {}, [5] = {linkNode = {}}}
        vehicle.isServer = true
        local joints = {}
        local function nativeToggle(self, active, beltId, noEvent, playSound)
            assert(active and noEvent and not playSound)
            lock(self, native, beltId, joints, true, root, {id=beltId, offset=0.1})
        end
        toggle(vehicle, nativeToggle, true, 5, true, false)
        assert(joints[5].jointTransform.parent == root)
        toggle(vehicle, nativeToggle, true, 4, true, false)
        assert(joints[4].jointTransform.parent == tray and links == 3)
        toggle(vehicle, nativeToggle, true, 6, true, false)
        assert(joints[6] == nil)
    end
    getParent, localToLocal, localRotationToLocal, link, setTranslation, setRotation = nil,nil,nil,nil,nil,nil
end
checkCargoJoints("adsDailyService", {x=0.425, y=1.34, z=-3.55}, 1.10)
checkCargoJoints("adsSuperDutyWorkshop", {x=-0.518, y=1.38, z=0.338}, -0.98)

do
    ADS_VehicleCatalog = {vehicles = {}}
    dofile("scripts/core/catalog/selfPropelled.lua")
    local shop = g_storeManager
    local daily = {xmlFilename = "/ads/objects/ivecoDaily/daily.xml"}
    StoreItemUtil = {loadSpecsFromXML = function(item) item.specs = {power = 180} end}
    local items
    g_storeManager = {
        getItemByXMLFilename = function(_, file) assert(file == daily.xmlFilename) return daily end,
        getPackItems = function(_, name) assert(name == "VY_PACK_2020S") return items end,
        addPackItem = function(_, name, file) assert(name == "VY_PACK_2020S") table.insert(items, file) end
    }
    M.registerStoreYear()
    assert(daily.specs.year == 2024 and daily.specs.power == 180)
    items, daily.specs.year = {}, 2000
    M.registerStoreYear()
    M.registerStoreYear()
    assert(daily.specs.year == 2024 and #items == 1 and items[1] == daily.xmlFilename)
    g_storeManager = shop
end

local key = "vehicles.vehicle(0)"
local xml = {
    getValue = function(self, field, fallback)
        if self[field] == nil then return fallback end
        return self[field]
    end,
    setValue = function(self, field, value) self[field] = value end,
    hasProperty = function(self, path) return self[path .. "#ShutterAir"] ~= nil end
}
local function load(name, file)
    xml[key .. "#modName"] = name
    xml[key .. "#filename"] = "$moddir$" .. name .. "/" .. file
    local path, reset = VehicleSystem:loadVehicleFromXML(xml, key, true)
    assert(reset and path == xml[key .. "#filename"])
    return path
end
for _, old in ipairs({"FS25_IVECO_Daily_4x4", "FS25_ADSDailyTest"}) do
    g_modIsLoaded[old] = true
    assert(load(old, "daily.xml") == "$moddir$" .. old .. "/daily.xml")
    g_modIsLoaded[old] = false
    available = false
    assert(load(old, "daily.xml") == "$moddir$" .. old .. "/daily.xml")
    available = true
    assert(load(old, "other.xml") == "$moddir$" .. old .. "/other.xml")
    assert(load(old, "daily.xml") == "$moddir$FS25_AdvancedDamageSystem/objects/ivecoDaily/daily.xml")
    assert(xml[key .. "#modName"] == g_currentModName)
end
assert(load("AnotherMod", "daily.xml") == "$moddir$AnotherMod/daily.xml")

I3DUtil = {indexToObject = noop}
local function truck(typeName, belts)
    local t = {[spec] = {}, isServer = true, playing = {}, raiseActive = noop, getNextDirtyFlag = noop,
        typeName = typeName, spec_tensionBelts = belts}
    function t:setAnimationTime(name, value) self[name] = value end
    function t:getAnimationTime(name) return self[name] or 0 end
    function t:getIsAnimationPlaying(name) return self.playing[name] ~= nil end
    function t:playAnimation(name, direction, position, noEventSend)
        assert(noEventSend and (direction == 1 or direction == -1))
        self[name], self.playing[name] = position, direction
    end
    function t:stopAnimation(name, noEventSend)
        assert(noEventSend)
        self.playing[name] = nil
    end
    M.onLoad(t)
    return t
end
local v = truck()
local legacy = key .. ".FS25_IVECO_Daily_4x4.dailyShutters"
xml[legacy .. "#ShutterAir"] = true
M.onPostLoad(v, {key = key, xmlFile = xml})
assert(v.ShutterAir == 1 and v.ShutterTools == nil)
M.saveToXMLFile(v, xml, key .. "." .. g_currentModName .. ".adsDailyShutters")
xml[legacy .. "#ShutterAir"] = false
local reload = truck()
M.onPostLoad(reload, {key = key, xmlFile = xml})
assert(reload.ShutterAir == 1 and reload.ShutterTools == nil)

local stream = {}
function streamWriteBool(s, v) table.insert(s, v) return v end
function streamReadBool(s) return table.remove(s, 1) end
streamWriteUIntN, streamReadUIntN = streamWriteBool, streamReadBool
M.onWriteStream(v, stream, {getIsServer = no})
assert(#stream == 12)
local client = truck()
client.isServer = false
M.onReadStream(client, stream, {getIsServer = function() return true end})
assert(#stream == 0 and client.ShutterAir == 1 and client.ShutterCharge == 0)

-- An outlet-only delta must survive an unchanged shutter mask.
dofile("scripts/items/ADS_PowerOutlet.lua")
local remote, server = {getIsServer = no}, {getIsServer = function() return true end}
local target = {rootNode = 15}
NetworkUtil = {writeNodeObject = function(s, obj) table.insert(s, obj.rootNode) end,
    readNodeObjectId = streamReadBool, getObject = function(id) if id == 15 then return target end end}
bit32 = {btest = function(mask, flag) return mask == flag end}
v[spec].flag = 1
v.adsPowerOutlet, client.adsPowerOutlet = {dirtyFlag = 2, vehicle = target}, {}
M.onWriteStream(v, stream, remote)
M.onReadStream(client, stream, server)
assert(#stream == 0 and client.adsPowerOutlet.vehicle == target)
v.adsPowerOutlet.vehicle = nil
M.onWriteUpdateStream(v, stream, remote, 2)
M.onReadUpdateStream(client, stream, 0, server)
assert(#stream == 0 and client.adsPowerOutlet.vehicle == nil)
v.adsPowerOutlet, client.adsPowerOutlet = nil, nil

-- The Tools shutter and its cargo tray share a request channel, with
-- the server enforcing the interlock even for simultaneous player clicks.
do
    local originalMapping = I3DUtil.indexToObject
    I3DUtil.indexToObject = function(_, name)
        if name ~= "dailyPowerOutlet" then return name end
    end
    local daily = truck()
    local joining = truck()
    local lagging = truck()
    I3DUtil.indexToObject = originalMapping
    daily.speed, daily.dirty = 0, 0
    daily.getLastSpeed = function(self) return self.speed end
    daily.raiseDirtyFlags = function(self) self.dirty = self.dirty + 1 end
    daily.getIsSynchronized = function() return true end
    daily[spec].flag = 1
    local player = {rootNode = "player", getIsInVehicle = no, getIsHoldingHandTool = no,
        getAreHandsHoldingObject = no}
    g_currentMission = {connectionsToPlayer = {[remote] = player}, accessHandler = {canPlayerAccess = function() return true end}}
    CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
    RaycastUtil = {raycastClosest = noop}
    local playerX = 1.7
    getWorldTranslation = function(node)
        if node == "player" then return playerX, 0, -3.55 end
        if node == "dailyCargoHandle" then return 1.06 + daily:getAnimationTime("dailyCargoSlide") * 1.1, 1.3, -3.55 end
        assert(node == "ShutterToolsPoint")
        return 1.10, 1.3 + daily:getAnimationTime("ShutterTools"), -3.55
    end
    worldToLocal = function(node, x, y, z)
        local nx, ny, nz = getWorldTranslation(node)
        return x - nx, y - ny, z - nz
    end
    NetworkUtil.readNodeObject = streamReadBool
    local function click(index, open)
        local request = {daily, index - 1, open}
        ADS_DailyShutterRequestEvent:readStream(request, remote)
        assert(#request == 0)
    end
    click(6, true)
    assert(daily.dirty == 0)
    local function beltPreview()
        return M.getIsPlayerInTensionBeltsRange(daily, function() return true, "belt1" end)
    end
    assert(not beltPreview())
    click(3, true)
    assert(daily.dirty == 1 and daily.playing.ShutterTools == 1)
    daily.ShutterTools = 0.999
    click(6, true)
    assert(daily.dirty == 1)
    daily.ShutterTools, daily.playing.ShutterTools = 1, nil
    assert(M.adsGetIsDailyServiceBayOpen(daily, 3))
    local inRange, belt = beltPreview()
    assert(inRange and belt == "belt1")
    daily.speed = 2
    click(6, true)
    daily.speed, playerX = 0, 0.8
    click(6, true)
    assert(daily.dirty == 1)
    playerX = 1.7
    click(6, true)
    assert(daily.dirty == 2 and daily.playing.dailyCargoSlide == 1)
    assert(not beltPreview())
    click(3, false)
    assert(daily.dirty == 2 and M.adsGetIsDailyServiceBayOpen(daily, 3))

    -- If both targets arrive together, the shutter clears the opening on
    -- this client before the tray animation begins.
    M.onWriteUpdateStream(daily, stream, remote, 1)
    M.onReadUpdateStream(lagging, stream, 0, server)
    assert(#stream == 0 and lagging.ShutterTools == 1 and not lagging.playing.ShutterTools
        and lagging.playing.dailyCargoSlide == 1)
    daily.dailyCargoSlide = 0.5
    M.onWriteStream(daily, stream, remote)
    M.onReadStream(joining, stream, server)
    assert(#stream == 0 and joining.ShutterTools == 1 and joining.dailyCargoSlide == 128 / 255
        and joining.playing.dailyCargoSlide == 1)

    local saveKey = key .. "." .. g_currentModName .. ".adsDailyShutters"
    local savegame = {key = key, xmlFile = xml}
    local function verifyMovingReload(position, direction)
        daily.dailyCargoSlide = position
        M.saveToXMLFile(daily, xml, saveKey)
        assert(xml[saveKey .. "#dailyCargoSlideTime"] == position)
        assert(xml[saveKey .. "#dailyCargoSlide"] == (direction == 1))

        local restored = truck()
        restored.spec_tensionBelts = {beltsToLoad = {1, 2}}
        M.onPostLoad(restored, savegame)
        assert(restored.ShutterTools == 1 and restored.dailyCargoSlide == position)
        assert(not restored.playing.dailyCargoSlide)
        assert(not M.getIsPlayerInTensionBeltsRange(restored, function() return true end))

        local wakeups = 0
        restored.raiseActive = function() wakeups = wakeups + 1 end
        M.onRegistered(restored)
        assert(wakeups == 1)
        local queue = restored.spec_tensionBelts.beltsToLoad
        for _ = 1, 2 do
            M.onUpdateTick(restored, 16)
            assert(restored.dailyCargoSlide == position and not restored.playing.dailyCargoSlide)
            table.remove(queue)
        end
        M.onUpdateTick(restored, 16)
        assert(restored.dailyCargoSlide == position and not restored.playing.dailyCargoSlide and wakeups == 4)
        restored.spec_tensionBelts.beltsToLoad = nil
        M.onUpdateTick(restored, 16)
        assert(restored.dailyCargoSlide == position and restored.playing.dailyCargoSlide == direction)
    end
    verifyMovingReload(0.5, 1)

    -- Boolean-only saves still restore their endpoint, and the prerequisite
    -- rejects an extended saved tray when the shutter is closed.
    xml[saveKey .. "#dailyCargoSlideTime"] = nil
    local restored = truck()
    M.onPostLoad(restored, savegame)
    M.onUpdateTick(restored, 16)
    assert(restored.ShutterTools == 1 and restored.dailyCargoSlide == 1 and not restored.playing.dailyCargoSlide)
    xml[saveKey .. "#dailyCargoSlideTime"] = 0.5
    xml[saveKey .. "#ShutterTools"] = false
    restored = truck()
    M.onPostLoad(restored, savegame)
    M.onUpdateTick(restored, 16)
    assert(restored.ShutterTools == nil and restored.dailyCargoSlide == nil)

    daily.dailyCargoSlide, daily.playing.dailyCargoSlide = 1, nil
    playerX = 2.4
    click(6, false)
    assert(daily.dirty == 3 and daily.playing.dailyCargoSlide == -1)
    M.onWriteUpdateStream(daily, stream, remote, 1)
    M.onReadUpdateStream(joining, stream, 0, server)
    assert(#stream == 0 and joining.playing.dailyCargoSlide == -1)
    click(3, false)
    assert(daily.dirty == 3)
    verifyMovingReload(0.37, -1)
    daily.dailyCargoSlide, daily.playing.dailyCargoSlide = 0.001, nil
    click(3, false)
    assert(daily.dirty == 3)
    daily.dailyCargoSlide = 0
    click(3, false)
    assert(daily.dirty == 4 and daily.playing.ShutterTools == -1)
    M.onWriteUpdateStream(daily, stream, remote, 1)
    M.onReadUpdateStream(joining, stream, 0, server)
    assert(#stream == 0 and joining.dailyCargoSlide == 0 and not joining.playing.dailyCargoSlide
        and joining.playing.ShutterTools == -1)
    click(6, true)
    assert(daily.dirty == 4)
end

ADS_Utils = {isHeadlessServer = no}

-- Roof belts stay accessible with the cargo tray shut or moving. Opening
-- the tray shutter exposes the original set to native selection again.
do
    local tray, roof = {}, {linkNode = {}}
    local all = {[tray] = tray, [roof] = roof}
    local belts = {singleBelts = all, sortedBelts = {tray, roof}}
    local bedType = g_currentModName .. ".adsSuperDutyWorkshop"
    local bed = truck(bedType, belts)
    local function preview(self)
        local eligible = self.spec_tensionBelts.singleBelts
        assert(eligible[roof] == roof)
        return true, eligible[tray] or eligible[roof]
    end
    local function selected()
        local near, belt = M.getIsPlayerInTensionBeltsRange(bed, preview)
        assert(near and belts.singleBelts == all)
        return belt
    end
    assert(selected() == roof)
    bed[spec].points[3].open, bed.workshopCargoShutter = true, 1
    assert(selected() == tray)
    bed.playing.workshopCargoTray = 1
    assert(selected() == roof)

    local plainBelts = {sortedBelts = {tray}, beltsToLoad = {1, 5, 7}}
    local plain = truck(bedType, plainBelts)
    assert(not M.getIsPlayerInTensionBeltsRange(plain, function() error("closed tray") end))
    M.onPostLoad(plain, {resetVehicles = true})
    assert(#plainBelts.beltsToLoad == 1 and plainBelts.beltsToLoad[1] == 1)
end

-- FS25 streams the light mask before the Daily's own initial state. No
-- extra bytes or switch events are needed to resume a signal on join.
do
    local registered = {}
    SpecializationUtil = {registerEventListener = function(kind, event, owner)
        if event == "onLightsTypesMaskChanged" then registered[kind.name] = owner end
    end}
    M.registerEventListeners({name = g_currentModName .. ".adsDailyService"})
    M.registerEventListeners({name = g_currentModName .. ".adsSuperDutyWorkshop"})
    assert(registered[g_currentModName .. ".adsDailyService"] == M)
    assert(registered[g_currentModName .. ".adsSuperDutyWorkshop"] == nil)
    SpecializationUtil = nil

    local oldLights, oldBand = Lights, bit32.band
    Lights = {TURNLIGHT_OFF = 0, TURNLIGHT_LEFT = 1, TURNLIGHT_RIGHT = 2, TURNLIGHT_HAZARD = 3}
    bit32.band = function(mask, bits)
        if bits == 15 then return mask % 16 end
        return math.floor(mask / bits) % 2 * bits
    end
    local power, writes, switches = nil, 0, 0
    local rear = {setState = function(_, active, scale)
        assert(active)
        power, writes = scale, writes + 1
    end}
    local lights = {
        additionalLightTypes = {brakeLight = 6, turnLightLeft = 7, turnLightRight = 8, turnLightAny = 9},
        maxLightStateMask = 15, staticLights = {brakeLights = {rear}}, realLights = {low = {}, high = {}}
    }
    local daily = {
        [spec] = {points = {}}, isClient = true, isServer = false, spec_lights = lights,
        getUseHighProfile = function(self) return self.high end,
        getIsLightActive = function(_, lamp) return lamp == rear end,
        setTurnLightState = function(_, state, force, silent)
            assert(force and silent)
            lights.turnLightState, switches = state, switches + 1
        end
    }
    for i, mask in ipairs({0, 128, 256, 512}) do
        lights.lightsTypesMask, lights.turnLightState = mask + 64 + 1024 + 1, Lights.TURNLIGHT_OFF
        M.onReadStream(daily, {}, server)
        assert(lights.turnLightState == i - 1 and switches == i - 1)
    end
    for _, high in ipairs({true, false}) do
        daily.high = high
        for marker = 1, 15 do
            M.onLightsTypesMaskChanged(daily, marker + 512 + 1024)
            assert(power > 0 and power < 0.25)
            M.onLightsTypesMaskChanged(daily, marker + 64 + 512 + 1024)
            assert(power == 1 and lights.activeTurnLightSetup == (high and lights.realLights.high or lights.realLights.low))
        end
    end
    M.onLightsTypesMaskChanged(daily, 64)
    M.onLightsTypesMaskChanged(daily, 0)
    ADS_Utils.isHeadlessServer = function() return true end
    M.onLightsTypesMaskChanged(daily, 1)
    assert(writes == 60 and switches == 3)
    ADS_Utils.isHeadlessServer = no
    Lights, bit32.band = oldLights, oldBand
end

do
    local previous = g_i18n
    local previousUpper = utf8ToUpper
    local translations = {ads_daily_guard = "Передняя защитная дуга", ads_daily_guard_paint = "Цвет дуги"}
    local uppercase = { [translations.ads_daily_guard] = "ПЕРЕДНЯЯ ЗАЩИТНАЯ ДУГА",
        [translations.ads_daily_guard_paint] = "ЦВЕТ ДУГИ" }
    g_i18n = {getText = function(_, key) return translations[key] end}
    utf8ToUpper = function(text) return uppercase[text] or text end
    local function row(name)
        return {elements = {{name = "title", sourceText = name}}}
    end
    local guard, paint = row("ПЕРЕДНЯЯ ЗАЩИТНАЯ ДУГА"), row("ЦВЕТ ДУГИ")
    local wheels, cab = row("wheels"), row("cab")
    local rows, updates = {guard, wheels, cab}, 0
    local screen = {
        storeItem = {xmlFilename = "/ads/objects/ivecoDaily/daily.xml"},
        configurationLayout = {elements = rows, invalidateLayout = function() updates = updates + 1 end}
    }
    M.orderGuardPaint(screen)
    assert(updates == 0 and #rows == 3)
    rows[4] = paint
    M.orderGuardPaint(screen, {xmlFilename = "other.xml"})
    assert(updates == 0 and rows[4] == paint)
    M.orderGuardPaint(screen)
    M.orderGuardPaint(screen)
    assert(updates == 1 and rows[1] == guard and rows[2] == paint and rows[3] == wheels and rows[4] == cab)
    -- Returning to Stock rebuilds the native list without the paint picker.
    screen.configurationLayout.elements = {guard, wheels, cab}
    M.orderGuardPaint(screen)
    assert(updates == 1 and #screen.configurationLayout.elements == 3)
    -- Alternate shop layouts can wrap the controls and use different element names.
    local wrapped = {elements = {{sourceText = translations.ads_daily_guard_paint}}}
    local layout = screen.configurationLayout
    screen.configurationLayout = nil
    screen.elements = {{elements = {layout}}}
    layout.elements = {wrapped, wheels, guard, cab}
    M.orderGuardPaint(screen)
    assert(updates == 2 and layout.elements[2] == guard and layout.elements[3] == wrapped)
    translations.ads_daily_livery, translations.ads_daily_stripe_paint = "Livery", "Accent"
    local style, accent = row("Livery"), row("Accent")
    accent.visible = false
    function accent:setVisible(value) self.visible = value end
    layout.elements = {accent, guard, style, wheels, paint, cab}
    screen.previewVehicles = {{configurations = {design8 = 2}}}
    M.orderGuardPaint(screen)
    assert(accent.visible and layout.elements[3] == style and layout.elements[4] == accent)
    for _, id in ipairs({1, 2, 3, 4}) do
        screen.configurations = {design8 = id, designColor2 = 9}
        M.orderGuardPaint(screen)
        local before = updates
        M.orderGuardPaint(screen)
        assert(updates == before and accent.visible)
        assert(layout.elements[2] == paint and layout.elements[4] == accent and screen.configurations.designColor2 == 9)
    end

    translations.ads_daily_crane, translations.ads_daily_crane_paint = "Crane", "Crane paint"
    local crane, cranePaint = row("Crane"), row("Crane paint")
    cranePaint.visible = true
    function cranePaint:setVisible(value) self.visible = value end
    layout.elements = {cranePaint, guard, paint, style, accent, wheels, crane, cab}
    screen.previewVehicles[1].configurations.design9 = 2
    M.orderGuardPaint(screen)
    assert(not cranePaint.visible and layout.elements[6] == crane and layout.elements[7] == cranePaint)

    for _, id in ipairs({1, 2, 3}) do
        screen.configurations.design9 = id
        screen.configurations.designColor3 = 9
        M.orderGuardPaint(screen)
        local before = updates
        M.orderGuardPaint(screen)
        assert(updates == before and cranePaint.visible == (id ~= 2))
        assert(layout.elements[7] == cranePaint and screen.configurations.designColor3 == 9)
    end

    -- Older configurations use the standard crane when neither source specifies a variant.
    screen.configurations.design9 = nil
    screen.previewVehicles[1].configurations.design9 = nil
    cranePaint.visible = false
    M.orderGuardPaint(screen, {xmlFilename = "other.xml"})
    assert(not cranePaint.visible)
    M.orderGuardPaint(screen)
    assert(cranePaint.visible)
    g_i18n = previous
    utf8ToUpper = previousUpper
end
ADS_Config = {FIELD_SERVICE_SKID = {DAILY_GLASS_RECOVERY = {BASE = 0.25, RAIN = 0.35}}}
I3DUtil.indexToObject = function(_, name) return name end
ADS_FieldServiceSkid = {getStorageSlotCount = function() return 24 end}
function getNumOfChildren(node) return node == "dailyShelving" and 4 or 0 end
local wet, reads = {}, 0
function getShaderParameter(node, param)
    assert(node == "CabExterior_glass" and param == "scratches_dirt_snow_wetness")
    reads = reads + 1
    return 0, 0, 0, 0.8
end
function setShaderParameter(node, param, x, y, z, w)
    assert(x == nil and y == nil and z == nil and node:match("^wipeGlass[1-6]$"))
    wet[node] = w
end
M.onUpdateTick(v, 50)
client.isClient = true
client.spec_wipers = {hasWipers = true, lastRainScale = 1}
client.getIsControlled = function() return true end
client.getIsAnimationPlaying = function(self, name) return self[name] ~= nil end
client.getAnimationTime = v.getAnimationTime
M.onRegistered(client)
-- The two visual banks follow the synchronized slot numbers, including
-- holes and late item registration. Closing the shutter frees copies.
do
    local created, removed, distance = 0, 0, 2
    local silenced = 0
    local a, b = {rootNode="canister"}, {rootNode="sparePartsBox", size={width=0.8, length=0.5, height=0.6}}
    local state, door = client[spec], client[spec].points[4]
    local ids, byId = {[1]=11, [24]=12}, {[11]=a}
    NetworkUtil.getObject = function(id) return byId[id] end
    g_cameraManager = {getActiveCamera = function() return "camera" end}
    getWorldTranslation = function() return -distance, 1.77, -3.55 end
    worldToLocal = function(_, ...) return ... end
    getChildAt = function(parent, index)
        assert(parent == "dailyShelving" and index >= 0 and index < 2)
        return index + 1
    end
    RigidBodyType = {NONE=0}
    getName = function(name) return name end
    entityExists = function(node) return node ~= nil end
    clone = function(source)
        created = created + 1
        return {source=source}
    end
    ADS_Utils.removeClonedAudio = function(node)
        assert(node.source and not node.parent, "sounds go before the copy joins the scene")
        node.silent = true
        silenced = silenced + 1
    end
    setRigidBodyType = function(node, value) node.physics = value end
    link = function(parent, node) assert(node.physics == 0 and node.silent) node.parent = parent end
    local placements = 0
    setVisibility = noop
    setRotation = function(node, _, yaw) node.yaw = yaw end
    setTranslation = function(node, x, y, z)
        node.x, node.z = x, z
        placements = placements + 1
    end
    setScale = function(node, x, y, z) assert(x == 1 and y == 1 and z == 1) end
    delete = function(node) assert(not node.removed) node.removed = true removed = removed + 1 end
    M.adsUpdateDailyShelves(client, nil, ids)
    assert(created == 0)
    door.open = true
    M.adsUpdateDailyShelves(client, nil, ids)
    assert(created == 1 and state.shelfCopies[1].node.parent == 1 and not state.shelfCopies[24])
    byId[12] = b
    for _ = 1, 25 do M.adsUpdateDailyShelves(client, nil, ids) end
    assert(created == 2 and removed == 0 and state.shelfCopies[24].node.parent == 1)
    assert(placements == 3 and state.shelfCopies[1].node.yaw == math.pi)
    assert(state.shelfCopies[24].node.z > 0.74 and state.shelfCopies[24].node.x == 0.25)
    local slots = {[24]=b, [13]=a}
    M.adsUpdateDailyShelves(client, slots)
    assert(created == 3 and removed == 1 and state.shelfCopies[13].node.parent == 1)
    b.isDeleted = true
    M.adsUpdateDailyShelves(client, slots)
    assert(removed == 2 and not state.shelfCopies[24])
    distance = 40
    M.adsUpdateDailyShelves(client, slots)
    assert(removed == 3 and not state.shelfCopies)
    distance = 2
    M.adsUpdateDailyShelves(client, slots)
    door.open = false
    client.ShutterWeld = 0.4
    M.adsUpdateDailyShelves(client, slots)
    assert(created == 4 and removed == 3)
    client.ShutterWeld = 0
    M.adsUpdateDailyShelves(client, slots)
    assert(created == removed and not state.shelfCopies)

    -- Objects skipped for lack of room stay in storage. Removing one
    -- makes the next one visible without polling or cloning it every tick.
    door.open = true
    local stock = {}
    for i = 1, 24 do stock[i] = {rootNode="canister30"} end
    M.adsUpdateDailyShelves(client, stock)
    assert(state.shelfCopies[4] and not state.shelfCopies[5])
    local before = placements
    for _ = 1, 25 do M.adsUpdateDailyShelves(client, stock) end
    assert(placements == before)
    stock[1] = nil
    M.adsUpdateDailyShelves(client, stock)
    assert(state.shelfCopies[5] and not state.shelfCopies[6] and stock[24])
    for i = 1, 24 do stock[i] = {rootNode="canister"} end
    M.adsUpdateDailyShelves(client, stock)
    assert(state.shelfCopies[5].node.x < 0.1 and state.shelfCopies[6].node.x > 0.4)
    assert(state.shelfCopies[10] and not state.shelfCopies[11])
    stock[24] = {rootNode="fuelFilter"}
    M.adsUpdateDailyShelves(client, stock)
    assert(state.shelfCopies[24].node.parent == 2)
    M.adsUpdateDailyShelves(client, {})
    assert(created == removed and next(state.shelfCopies) == nil)
    assert(silenced == created, "every copy drops its sounds exactly once")
    door.open = false
end
-- Only the swept zones clear. The return pass must also work across skipped ticks.
M.onUpdateTick(client, 50)
assert(reads == 0)
client.wipers = 0.45
M.onUpdateTick(client, 50)
assert(wet.wipeGlass1 == 0 and wet.wipeGlass3 == 0 and wet.wipeGlass4 == nil)
client.wipers = 1
M.onUpdateTick(client, 100)
assert(wet.wipeGlass1 > 0 and wet.wipeGlass6 == 0)
client.wipers = 0.2
M.onUpdateTick(client, 100)
assert(wet.wipeGlass2 == 0 and wet.wipeGlass6 == 0)
client.wipers = nil
M.onUpdateTick(client, 100)
assert(wet.wipeGlass1 == 0 and wet.wipeGlass6 > 0)
M.onUpdateTick(client, 5000)
local idleReads = reads
M.onUpdateTick(client, 50)
assert(reads == idleReads and wet.wipeGlass1 == 0.8)
client.wipers = 1
M.onUpdateTick(client, 100)
M.onLeaveVehicle(client)
for i = 1, 6 do assert(wet["wipeGlass" .. i] == 0.8) end

-- The running gear only follows visual wheel changes on nearby clients.
dofile("scripts/items/ADS_DailyChassis.lua")
local chassis = ADS_DailyChassis
local rig = {}
local daily = {isClient = true, currentUpdateDistance = 1, ["spec_" .. g_currentModName .. ".adsDailyChassis"] = rig}
ADS_Utils.isHeadlessServer = function() return true end
chassis.onLoad(daily)
chassis.onPostUpdate(daily)
assert(rig.root == nil)
ADS_Utils.isHeadlessServer = no

local reads, writes = 0, 0
local function part(x, y, z)
    return {x = x or 0, y = y or 0, z = z or 0, yaw = 0}
end
function getChild(parent, name)
    parent[name] = parent[name] or part()
    return parent[name]
end
function getTranslation(node)
    reads = reads + 1
    return node.x, node.y, node.z
end
function getRotation(node) return 0, node.yaw, 0 end
function localDirectionToLocal(_, _, x, y, z) return x, y, z end
function localToLocal(a, b, x, y, z)
    return x + a.x - b.x, y + a.y - b.y, z + a.z - b.z
end
function setTranslation(node, x, y, z)
    writes = writes + 1
    node.x, node.y, node.z = x, y, z
end
function setRotation(node, x, y, z)
    writes = writes + 1
    node.yaw, node.roll = y, z
end
function setDirection(_, x, y, z)
    writes = writes + 1
    assert(math.abs(x*x + y*y + z*z - 1) < 1e-6)
end
function setScale(_, _, _, z)
    writes = writes + 1
    assert(z > 0 and z < math.huge)
end
local refs = {chassisMotion = part(), wheelFLRepr = part(0.7825, 0.43315), wheelFRRepr = part(-0.7825, 0.43315),
    wheelRL = part(), wheelRR = part()}
I3DUtil.indexToObject = function(_, name) return assert(refs[name]) end
chassis.onLoad(daily)
chassis.onPostUpdate(daily)
writes = 0
for i = 1, 100 do chassis.onPostUpdate(daily) end
assert(writes == 0)
daily.currentUpdateDistance, reads = 200, 0
refs.wheelRL.y, refs.wheelRR.y, refs.wheelFLRepr.yaw = 0.08, -0.02, 0.45
chassis.onPostUpdate(daily)
assert(reads == 0 and writes == 0)
daily.currentUpdateDistance = 5
chassis.onPostUpdate(daily)
assert(math.abs(rig.axle.y - 0.46315) < 1e-6 and rig.axle.roll > 0)
assert(rig.left.knuckle.yaw == 0.45 and rig.right.knuckle.yaw == 0)
