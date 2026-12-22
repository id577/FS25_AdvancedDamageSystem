-- Move only the retired prototypes to the integrated truck at load time.
g_currentModName, g_currentModDirectory = "FS25_AdvancedDamageSystem", "/ads/"
g_modIsLoaded = {}
local spec = "spec_" .. g_currentModName .. ".adsDailyShutters"
local function noop() end
local function no() return false end
Event, Class, InitEventClass, addModEventListener = {}, noop, noop, noop
XMLValueType = {BOOL = 1}
Vehicle = {xmlSchemaSavegame = {register = noop}}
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
local function truck()
    local t = {[spec] = {}, isServer = true, getNextDirtyFlag = noop, setAnimationTime = function(self, name, value)
        self[name] = value
    end}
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
v.getAnimationTime = function(self, name) return self[name] or 0 end
M.onWriteStream(v, stream, {getIsServer = no})
assert(#stream == 10)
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

-- Only the swept zones clear. The return pass must also work across skipped ticks.
ADS_Utils = {isHeadlessServer = no}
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
    accent.visible = true
    function accent:setVisible(value) self.visible = value end
    layout.elements = {accent, guard, style, wheels, paint, cab}
    screen.previewVehicles = {{configurations = {design8 = 2}}}
    M.orderGuardPaint(screen)
    assert(not accent.visible and layout.elements[3] == style and layout.elements[4] == accent)
    for _, id in ipairs({1, 2, 3, 4}) do
        screen.configurations = {design8 = id, designColor2 = 9}
        M.orderGuardPaint(screen)
        local before = updates
        M.orderGuardPaint(screen)
        assert(updates == before and accent.visible == (id ~= 2))
        assert(layout.elements[2] == paint and layout.elements[4] == accent and screen.configurations.designColor2 == 9)
    end
    g_i18n = previous
    utf8ToUpper = previousUpper
end
ADS_Config = {FIELD_SERVICE_SKID = {DAILY_GLASS_RECOVERY = {BASE = 0.25, RAIN = 0.35}}}
I3DUtil.indexToObject = function(_, name) return name end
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
