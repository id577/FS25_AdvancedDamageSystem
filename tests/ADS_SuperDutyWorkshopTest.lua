-- Removable body uses the Daily's empty-hands request channel. Exercise
-- shop combinations, control prerequisites, hitch clearance and remote changes.
local function noop() end
local function no() return false end
local function yes() return true end
g_currentModDirectory, g_currentModName = "/ads/", "FS25_AdvancedDamageSystem"
local spec = "spec_" .. g_currentModName .. ".adsDailyShutters"
local bodyType = g_currentModName .. ".adsSuperDutyWorkshop"
local bodyPath = "objects/superDutyWorkshop/superDutyWorkshop.xml"
local drawListener
Event, Class, InitEventClass = {}, noop, noop
function addModEventListener(listener) drawListener = drawListener or listener end
StoreManager = {addItem = yes, loadMapData = yes}
StoreItemUtil = {getVRamUsageFromXML = function() return 7, 3, false end}
Utils = {getFilename = function(file, dir) return dir .. file end, overwrittenFunction = function(original, new)
    return function(self, ...) return new(self, original, ...) end
end,
-- Like the engine, drop the original's return values.
prependedFunction = function(original, before)
    return function(...) before(...) original(...) end
end}
I3DUtil = {indexToObject = function(_, name, mappings) return mappings and mappings[name] or name end}
ADS_PowerOutlet = {mountOnDaily = function(body, anchor, dir, exterior)
    assert(anchor == "workshopPowerOutlet" and dir == g_currentModDirectory and exterior == true)
    body.hasOutletMount = true
end}
bit32 = {btest = function(a,b) return a == b end}
g_i18n = {getText = function(_, key) return key end}
dofile("scripts/items/ADS_DailyShutters.lua")
local M = ADS_DailyShutters
-- Store fixture: joints[config] lists joint types, config 0 is the shared block.
local bedXml = g_currentModDirectory .. bodyPath
local function vehicleXml(filename, joints)
    local xml = {filename = filename}
    function xml:iterator(path)
        local config = path:match("attacherJointConfiguration%((%d+)%)%.attacherJoint$")
        local count
        if path == "vehicle.attacherJoints.attacherJointConfigurations.attacherJointConfiguration" then
            count = #joints
        elseif config ~= nil then
            count = #joints[tonumber(config) + 1]
        else
            assert(path == "vehicle.attacherJoints.attacherJoint", path)
            count = #(joints[0] or {})
        end
        local i = -1
        return function()
            i = i + 1
            if i < count then return i + 1, path .. "(" .. i .. ")" end
        end
    end
    function xml:getString(path)
        local config, joint = path:match("attacherJointConfiguration%((%d+)%)%.attacherJoint%((%d+)%)#jointType$")
        if config ~= nil then return joints[config + 1][joint + 1] end
        return joints[0][path:match("%((%d+)%)#jointType$") + 1]
    end
    return xml
end
local items, stock = {}, {}
function StoreManager:getItemByXMLFilename(filename)
    return filename ~= nil and items[filename:lower()] or nil
end
-- Load through the hooked engine entry points in native order.
local function loadStore(...)
    items = {}
    g_storeManager = setmetatable({modStoreItems = {...}}, {__index = StoreManager})
    assert(g_storeManager:loadMapData() == true)
    for _, entry in ipairs(g_storeManager.modStoreItems) do
        local filename = Utils.getFilename(entry.xmlFilename, entry.baseDir)
        local usage = {StoreItemUtil.getVRamUsageFromXML(vehicleXml(filename, entry.joints or {}), "vehicle.storeData")}
        assert(#usage == 3 and usage[1] == 7, "native memory figures survive the probe")
        local item = {xmlFilename = filename, showInStore = true}
        assert(g_storeManager:addItem(item) == true)
        items[filename:lower()] = item
    end
    M.registerBodyCombinations()
    return g_storeManager:getItemByXMLFilename(bedXml)
end
local function entry(dir, file, joints) return {baseDir = dir, xmlFilename = file, joints = joints} end
local bodyEntry = entry(g_currentModDirectory, bodyPath)
local daily = entry(g_currentModDirectory, "objects/ivecoDaily/daily.xml", {[0] = {"trailer"}})
function StoreItemUtil.loadSpecsFromXML(item)
    assert(item.specs == nil)
    item.specs = {power = 350, combinations = stock[item.xmlFilename]}
end

do
    local tractor = entry("/mods/other/", "tractor.xml", {{"implement"}, {"trailer", "RMCBed2"}})
    local body = loadStore(bodyEntry, daily, tractor)
    assert(body ~= nil and not body.showInStore, "saved bodies stay addressable but are not sold without a pickup")
    assert(items["/ads/objects/ivecodaily/daily.xml"].showInStore)
    assert(items["/mods/other/tractor.xml"].specs == nil, "other joint types are not carriers")

    local bed = {xmlFilename = "beds/bed.xml", customXMLFilename = "/mods/Superduty/beds/bed.xml"}
    stock["/mods/Superduty/superduty.xml"] = {bed}
    body = loadStore(bodyEntry, daily, tractor,
        entry("/mods/Superduty/", "superduty.xml", {{"RMCBed", "trailer"}, {"RMCBed"}}),
        entry("/mods/cvSeries/", "cvSeries.xml", {[0] = {"implement"}, {"trailer"}, {}, {"semitrailer"}, {"trailer", "RMCBed"}}),
        entry("/mods/plain/", "plain.xml", {[0] = {"trailer", "RMCBed"}}),
        entry("/mods/ford/", "Ford.xml", {[0] = {"trailer", "ArFrameP"}}),
        entry("/mods/silver/", "silver.xml", {{"Curto"}, {"Normal"}}),
        entry("/mods/f1000/", "f1000.xml", {{"Picape01SemLuz_CabSimples_VincoMods"}}))
    assert(body.showInStore, "pickups that load after ADS still put the body on sale")
    assert(g_storeManager.modStoreItems[9] == bodyEntry and g_storeManager.modStoreItems[1] == daily)
    assert(items["/mods/other/tractor.xml"].specs == nil)
    M.registerBodyCombinations()
    for filename, count in pairs({["/mods/superduty/superduty.xml"] = 2, ["/mods/cvseries/cvseries.xml"] = 1,
        ["/mods/plain/plain.xml"] = 1, ["/mods/ford/ford.xml"] = 1,
        ["/mods/silver/silver.xml"] = 1, ["/mods/f1000/f1000.xml"] = 1}) do
        local specs = items[filename].specs
        assert(specs.power == 350 and #specs.combinations == count, filename)
        assert(g_storeManager:getItemByXMLFilename(specs.combinations[count].customXMLFilename) == body)
    end
    local combinations = items["/mods/superduty/superduty.xml"].specs.combinations
    assert(combinations[1] == bed, "stock bed stays listed first")
    combinations[2] = {xmlFilename = body.xmlFilename:upper(), customXMLFilename = "unresolved.xml"}
    M.registerBodyCombinations()
    assert(#combinations == 2, "native fallback and case-insensitive paths also prevent duplicates")

    items["/mods/plain/plain.xml"].specs = nil
    body.showInStore = false
    M.registerBodyCombinations()
    assert(items["/mods/plain/plain.xml"].specs == nil, "hidden service body is not advertised")
end

local bayLights = {"skidBayLightAir", "skidBayLightTools", "skidBayLightCargo", "skidBayLightRear"}
local function newBody(server, client, configurations)
    local v = {isServer = server, isClient = client, typeName = bodyType, [spec] = {}, rootNode = "root",
        dirty = 0, speed = 0, playing = {}, time = {}, getIsSynchronized = yes, raiseActive = noop}
    v.i3dMappings = {}
    if client then
        v.i3dMappings.skidWorkLights = tostring(v) .. "/skidWorkLights"
        for _, name in ipairs(bayLights) do v.i3dMappings[name] = tostring(v) .. "/" .. name end
    end
    function v:getNextDirtyFlag() return 4 end
    function v:raiseDirtyFlags(flag) assert(flag == 4) self.dirty = self.dirty + 1 end
    function v:getLastSpeed(root) return root and self.speed or 0 end
    function v:getAnimationTime(name) return self.time[name] or 0 end
    function v:getIsAnimationPlaying(name) return self.playing[name] ~= nil end
    function v:playAnimation(name, direction, time, localOnly)
        assert(localOnly)
        self.time[name], self.playing[name] = time, direction
    end
    function v:stopAnimation(name)
        if self.playing[name] == nil then return end
        self.playing[name] = nil
        M.onFinishAnimation(self, name)
    end
    function v:setAnimationTime(name,time) self.time[name] = time end
    function v:finish(name)
        assert(self.playing[name], name)
        self.time[name] = self.playing[name] == 1 and 1 or 0
        self:stopAnimation(name)
    end
    v.configurations = configurations
    M.onLoad(v)
    assert(v.hasOutletMount and #v[spec].points == 8 and not v[spec].points[7])
    return v
end
local v, client = newBody(true), newBody(false)
local remote, server = {getIsServer = no}, {getIsServer = yes}
local px, pz, access = 1.6, 0, true
local player = {rootNode = "player", getIsInVehicle = no, getIsHoldingHandTool = no, getAreHandsHoldingObject = no}
g_currentMission = {connectionsToPlayer = {[remote] = player},
    accessHandler = {canPlayerAccess = function() return access end}}
RaycastUtil = {raycastClosest = noop}
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
function getWorldTranslation(node)
    if node == "camera" then return px,1.45,pz end
    if node == "player" then return px,0,pz end
    if node == "root" then return 0,0,0 end
    if node == "workshopAirShutterPoint" then return 1.11,1.29,.7385 end
    if node == "workshopToolShutterPoint" then return 1.12,1.4,-.2225 end
    if node == "workshopToolDrawerPoint" then return .978,1.396,-.2725 end
    if node == "airMount" then return .989,1.547,1.084 end
    if node == "chargerMount" then return .979,1.439,.3805 end
    if node == "workshopDrawerLocker" then return 1.148,1.357,-.2725 end
    if node == "skidLightSwitch" then return -.145,1.041,-1.183 end
    if node:find("Cargo") then return -1,1.4,0 end
    if node:find("Tool") then return 1,1.4,0 end
    return 0,1.2,-1.15
end
function worldToLocal(node,x,y,z)
    if node == "camera" then return 0,0,-1 end
    local a,b,c = getWorldTranslation(node)
    return x-a,y-b,z-c
end
function streamWriteBool(s,v) table.insert(s,v) return v end
function streamReadBool(s) return table.remove(s,1) end
function streamWriteUIntN(s,v,n)
    assert(v >= 0 and v < 2^n)
    table.insert(s,v)
end
streamReadUIntN = streamReadBool
NetworkUtil = {readNodeObject=streamReadBool, writeNodeObject=streamWriteBool}
local function request(i, open, ok, body)
    body = body or v
    local n, s = body.dirty, {}
    ADS_DailyShutterRequestEvent.writeStream({truck=body,index=i,open=open},s)
    ADS_DailyShutterRequestEvent.readStream({},s,remote)
    assert(body.dirty == n + (ok and 1 or 0) and #s == 0, "control " .. i)
end
local function delta(body, peer)
    local s = {}
    M.onWriteUpdateStream(body or v,s,remote,4)
    assert(#s == 9 and s[8] == false)
    M.onReadUpdateStream(peer or client,s,0,server)
    assert(#s == 0)
end

request(3,true,false) -- wrong side
px = -1.6
access = false
request(3,true,false)
access, v.speed = true, 10
request(3,true,false)
v.speed = 0
v.playing.workshopLandingLegs = 1
request(3,true,false)
v:finish("workshopLandingLegs")
request(6,true,false)
request(3,true,true)
request(6,true,false)
v:finish("workshopCargoShutter")
request(6,true,true)
request(3,false,false)
assert(not M.checkBedClearance(v,yes))
v.time.workshopCargoTray = .4
local stream = {}
M.onWriteStream(v,stream,remote)
M.onReadStream(client,stream,server)
assert(#stream == 0 and client.playing.workshopCargoTray == 1)
assert(math.abs(client.time.workshopCargoTray-.4)<.005)
v:finish("workshopCargoTray")
assert(M.getIsPlayerInTensionBeltsRange(v,yes))
request(6,false,true)
v:finish("workshopCargoTray")
request(3,false,true)
delta()
assert(client.time.workshopCargoTray == 0 and client.playing.workshopCargoShutter == -1)
v:finish("workshopCargoShutter")
assert(M.checkBedClearance(v,yes) and not M.checkBedClearance(v,no))

px = 1.6
request(7,true,false)
request(2,true,true)
assert(v.playing.workshopToolShutter == 1 and not M.adsGetIsDailyServiceBayOpen(v,7))
request(2,false,false)
delta()
assert(client.playing.workshopToolShutter == 1 and not M.adsGetIsDailyServiceBayOpen(client,7))
v.time.workshopToolShutter = .9995
assert(not M.adsGetIsDailyServiceBayOpen(v,7))
local joining = newBody(false)
M.onWriteStream(v,stream,remote)
assert(#stream == 16 and stream[13] == false and stream[14] == 0)
M.onReadStream(joining,stream,server)
assert(#stream == 0 and joining.playing.workshopToolShutter == 1)
assert(not M.adsGetIsDailyServiceBayOpen(joining,7))
joining:finish("workshopToolShutter")
assert(M.adsGetIsDailyServiceBayOpen(joining,7))
v:finish("workshopToolShutter")
assert(M.adsGetIsDailyServiceBayOpen(v,7) and not M.checkBedClearance(v,yes))
request(7,true,false)
request(7,false,false)
local xml = {}
function xml:setValue(k,value) self[k] = value end
function xml:getValue(k,default) if self[k] == nil then return default end return self[k] end
local key = "vehicles.vehicle(0)." .. g_currentModName .. ".adsDailyShutters"
M.saveToXMLFile(v,xml,key)
local function reload()
    local body = newBody(true)
    M.onPostLoad(body,{xmlFile=xml,key="vehicles.vehicle(0)"})
    return body
end
assert(xml[key .. "#workshopToolShutter"] and xml[key .. "#workshopToolDrawer"] == nil)
assert(M.adsGetIsDailyServiceBayOpen(reload(),7))
xml[key .. "#workshopToolDrawer"] = false -- Legacy shutter open, drawer still stowed.
assert(M.adsGetIsDailyServiceBayOpen(reload(),7))
xml[key .. "#workshopToolShutter"] = false
xml[key .. "#workshopToolDrawer"] = true -- Legacy save with a stale drawer flag.
assert(not M.adsGetIsDailyServiceBayOpen(reload(),7))
request(2,false,true)
assert(v.playing.workshopToolShutter == -1 and not M.adsGetIsDailyServiceBayOpen(v,7))
assert(not M.checkBedClearance(v,yes))
client.time.workshopToolShutter = .8
delta()
assert(client.playing.workshopToolShutter == -1 and client.time.workshopToolShutter == .8)
v.time.workshopToolShutter = .0005
joining = newBody(false)
M.onWriteStream(v,stream,remote)
M.onReadStream(joining,stream,server)
assert(#stream == 0 and joining.playing.workshopToolShutter == -1)
assert(not M.adsGetIsDailyServiceBayOpen(joining,7))
v:finish("workshopToolShutter")
assert(M.checkBedClearance(v,yes))

px,pz = 0,-1.8
do
    -- Saves predating design9 keep the crane, including its deployed pose.
    local saved = {[key .. "#workshopCrane"] = true, [key .. "#workshopCraneWinch"] = true,
        getValue = xml.getValue}
    local save = {xmlFile = saved, key = "vehicles.vehicle(0)"}
    local old = newBody(true, false, {tensionBelts = 1})
    M.onPostLoad(old, save)
    assert(M.adsGetIsServiceCraneReady(old) and old.time.workshopCraneWinch == 1)
    local bare = newBody(true, false, {design9 = 2, tensionBelts = 2})
    M.onPostLoad(bare, save)
    assert(not bare[spec].points[4] and not bare[spec].points[8])
    assert(not M.adsGetIsServiceCraneReady(bare) and M.checkBedClearance(bare, yes))
    request(4,true,false,bare)
    request(8,true,false,bare)
    bare.speed = 3
    M.onUpdateTick(bare,16)
    assert(not bare.time.workshopCrane and not bare.time.workshopCraneWinch)
    local peer = newBody(false, false, {design9 = 2})
    M.onWriteStream(bare,stream,remote)
    assert(#stream == 16)
    M.onReadStream(peer,stream,server)
    assert(#stream == 0 and not peer.time.workshopCrane)
    bare[spec].points[2].open = true
    local allowed, reason = M.checkBedClearance(bare, yes)
    assert(not allowed and reason == "ads_sd_stow_no_crane")
    delta(bare, peer)
    assert(peer[spec].points[2].open)
end
request(8,true,false)
request(4,true,true)
assert(not M.adsGetIsServiceCraneReady(v))
v:finish("workshopCrane")
assert(M.adsGetIsServiceCraneReady(v))
request(8,true,true)
v:finish("workshopCraneWinch")
request(4,false,false)
v.speed = 3
M.onUpdateTick(v,16)
assert(v.playing.workshopCraneWinch == -1 and not v.playing.workshopCrane)
v.speed = 0
assert(not M.adsGetIsServiceCraneReady(v))
M.saveToXMLFile(v,xml,key)
assert(not reload()[spec].points[4].open)
v:finish("workshopCraneWinch")
M.onUpdateTick(v,16)
assert(v.playing.workshopCrane == -1)
v:finish("workshopCrane")
assert(M.checkBedClearance(v,yes) and not M.adsGetIsServiceCraneReady(v))

-- Use the real station specialization with native holders and the existing
-- shutter request, including the dedicated-host and late-join visuals.
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_MobileCharger.lua")
dofile("scripts/items/ADS_OilGunHandTool.lua")
local Skid, Fluids, Gun = ADS_FieldServiceSkid, ADS_ServiceFluids, ADS_OilGunHandTool
local fluidSpec = "spec_" .. g_currentModName .. ".adsServiceFluids"
local stationSpec = "spec_" .. g_currentModName .. ".adsFieldServiceSkid"
local handSpec = "spec_" .. g_currentModName .. ".adsHandTools"
ADS_VehicleToolBox = {MAX_SLOTS = 16, FEEDBACK = {UNAVAILABLE = "unavailable"}}
ADS_UsedFluids = {getFillTypeIndex = function(stream) return stream == "oil" and 3 or 4 end}
local gunSpec = "spec_" .. g_currentModName .. ".adsOilGunHandTool"
local shown, collected = {}, 0
FillType = {UNKNOWN = 0, DIESEL = 1}
ADS_Canisters = {QUALITY_BY_FILL_UNIT_CONFIG = {"ORIGINAL"}}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name)
    assert(name == "ADS_MOTOR_OIL_ORIGINAL")
    return 2
end}
ADS_OilBarrels = {
    collectMeter = function(node, wholeLiters)
        assert(wholeLiters)
        collected = collected + 1
        return node
    end,
    showMeter = function(node, liters)
        if node ~= nil then shown[node] = liters end
    end,
    getGunTrolley = noop,
    getGunFluid = function() return nil, 0 end
}
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}
ADS_Cables = {KIND = {HOSE = "hose"}, createCable = function(cable) return cable end, deleteCable = noop}
function setVisibility(node, value) shown[node] = value end
function entityExists(node) return node ~= nil end
function localDirectionToWorld(node, x, y, z)
    assert(x == 0 and y == 0 and z == 1)
    return 0, 0, -1
end

function player:getHeldHandTool() return self.gun end
function player:getCanPickupHandTool() return true end
function player:setCurrentHandTool(tool) self.gun = tool end
g_localPlayer = player
adsHandTools = {setTetheredToolHolder = function(tool, native, holder) return native(tool, holder) end}

local values = {
    ["vehicle.adsServiceFluids#accessPlane"] = "bodyRearPlane",
    ["vehicle.adsServiceFluids.motorOil#fillUnitIndex"] = 1,
    ["vehicle.adsServiceFluids.motorOil#bayIndex"] = 5,
    ["vehicle.adsServiceFluids.motorOil#outlet"] = "motorOilOutlet",
    ["vehicle.adsServiceFluids.motorOil#filler"] = "motorOilFiller",
    ["vehicle.adsServiceFluids.motorOil#display"] = "motorOilDisplay",
    ["vehicle.adsServiceFluids.motorOil#stowedHose"] = "motorOilParkedHose",
    ["vehicle.adsServiceFluids.motorOil#hoseLeadLength"] = 0.08,
    ["vehicle.adsServiceFluids.diesel#fillUnitIndex"] = 2,
    ["vehicle.adsServiceFluids.diesel#outlet"] = "dieselOutlet",
    ["vehicle.adsServiceFluids.diesel#display"] = "dieselDisplay",
    ["vehicle.adsServiceFluids.usedOil#fillUnitIndex"] = 3,
    ["vehicle.adsServiceFluids.usedOil#outlet"] = "skidWasteOilPort",
    ["vehicle.adsServiceFluids.usedCoolant#fillUnitIndex"] = 4,
    ["vehicle.adsServiceFluids.usedCoolant#outlet"] = "skidWasteCoolantPort"
}

local function setUpFluids(body, oilInHolder)
    local function newHolder(holderType)
        local holder = {holderType = holderType, parent = body, holderNode = "gunGrip",
            activatable = {takeText = "take %s", storeText = "return %s"}}
        function holder:setStoreCallback(fn) self.storeCallback = fn end
        function holder:setPickupCallback(fn) self.pickupCallback = fn end
        local tool = {[gunSpec] = {hoseEndNode = "hoseEnd"}, isClient = true, typeDesc = holderType,
            spec_tethered = {attachedHolder = holder}, raiseActive = noop}
        holder.spawned, holder.tool = tool, tool
        function holder:getSpawnsHandTool() return true end
        function holder:getSpawnedHandTool() return self.spawned end
        function holder:getHandTool() return self.tool end
        function holder:getCanPickupHandTool() return true end
        function tool:getIsHeld() return self.held end
        function tool:getCarryingPlayer() return self.holder end
        function tool:setHolder(target)
            Gun.setHolder(self, function(self, receiver)
                self.held = receiver == player
                self.holder = self.held and player or nil
                holder.tool = not self.held and self or nil
                if not self.held then player.gun = nil end
                local callback = self.held and holder.pickupCallback or holder.storeCallback
                if callback ~= nil then callback(self) end
            end, target)
        end
        return holder, tool
    end

    local motorOil, oilGun = newHolder("ADSSKIDGUN_MOTOROIL")
    local diesel, dieselGun = newHolder("ADSSKIDGUN_DIESEL")
    if not oilInHolder then motorOil.tool = nil end
    body.isClient, body[fluidSpec] = true, {}
    body.adsGetIsDailyServiceBayOpen = M.adsGetIsDailyServiceBayOpen
    body.adsGetIsServiceCraneReady = M.adsGetIsServiceCraneReady
    local air, airTool = newHolder("ADSAIRGUN")
    local jump, jumpTool = newHolder("ADSCHARGERCABLES")
    local usedOil, oilHose = newHolder("ADSSKIDWASTE_OIL")
    local usedCoolant, coolantHose = newHolder("ADSSKIDWASTE_COOLANT")
    air.holderNode, jump.holderNode = "airMount", "chargerMount"
    jumpTool[handSpec] = {}
    body.spec_handToolHolders = {handToolHolders = {motorOil, diesel, air, jump, usedOil, usedCoolant}}
    body[stationSpec] = {}
    for _, name in ipairs({"skidHoseAirGun", "skidCablesStart", "skidCablesStartNegative", "skidParkedAirGun",
        "skidParkedCharger", "workshopDrawerLocker", "skidLightSwitch", "skidWorkLights",
        "workshopAnimSkidcranehoist", "workshopAnimSkidcranehook"}) do
        body.i3dMappings[name] = body.i3dMappings[name] or name
    end
    body.adsCanCloseDailyServiceBay = Skid.canCloseServiceBay
    body.xmlFile = {getValue = function(_, name) return values[name] end}
    body.fillLevels = {75, 120, 0, 0}
    function body:getFillUnits() return self.fillLevels end
    function body:getFillUnitFillLevel(index) return self.fillLevels[index] end
    function body:getFillUnitSupportsFillType(index, fillType)
        return (index == 1 and fillType == 2) or (index == 2 and fillType == FillType.DIESEL)
            or (index > 2 and index == fillType)
    end
    function body:getFillUnitExactFillRootNode() return "dieselFiller" end
    function body:getOwnerFarmId() return 1 end
    Skid.onLoad(body)
    Fluids.onLoad(body)
    Skid.onRegistered(body)
    Fluids.onRegistered(body)
    return oilGun, dieselGun, airTool, jumpTool, oilHose, coolantHose
end

player.farmId = 1
-- Loading a sound resolves its XML linkNode immediately. The SU-400 has a
-- light switch and air gun, but the skid's crane switch is not mapped here.
dofile("scripts/core/ADS_Audio.lua")
AudioGroup = {VEHICLE = 1}
loadXMLFile = yes
g_soundManager = {loadSampleFromXML = function(_, _, _, name)
    assert(name ~= "fieldServiceCraneDrive", "invalid skidCraneSwitch reference on SU-400")
    return {}
end}
local oilGun, dieselGun, air, jump, oilHose, coolantHose = setUpFluids(v, true)
do
    local oldManager, oldTranslation = g_animationManager, getTranslation
    local y, writes = -0.272, {}
    getTranslation = function(node)
        assert(node == "workshopAnimSkidcranehook")
        return 0, y, 0
    end
    g_animationManager = {setPrevShaderParameter = function(_, node, param, travel, _, _, _, _, prev)
        assert(node == "workshopAnimSkidcranehoist" and param == "handChainTravel" and prev == "prevHandChainTravel")
        table.insert(writes, travel)
    end}
    Skid.onAnimationPartChanged(v, "workshopToolShutter")
    assert(#writes == 0)
    for _, height in ipairs({-0.272, -0.528, -0.784, -0.528, -0.272}) do
        y = height
        Skid.onAnimationPartChanged(v, "workshopAnimSkidcranehook")
    end
    assert(#writes == 5 and writes[1] == 0 and math.abs(writes[2] - 0.320) < 1e-6)
    assert(math.abs(writes[3] - 0.640) < 1e-6 and writes[4] == writes[2] and writes[5] == writes[1])
    g_animationManager, getTranslation = oldManager, oldTranslation
end
assert(v.adsAudio.samples.fieldServiceSkidSwitchOn and v.adsAudio.samples.fieldServiceSkidSwitchOff)
assert(v.adsAudio.samples.airCompressorMotorTool)
ADS_Audio, g_soundManager, loadXMLFile, AudioGroup = nil, nil, nil, nil
assert(Skid.isFluidStation(v) and Skid.isStation(v) and Skid.isServiceBody(v) and not Skid.isCart(v))
assert(select(3, Skid.getWasteToolSupply(oilHose)) == 3 and select(3, Skid.getWasteToolSupply(coolantHose)) == 4)
assert(select(2, Skid.getToolSupply(air)) == "skidHoseAirGun" and select(3, Skid.getToolSupply(air)) == nil)
assert(select(2, Skid.getChargerMount(v)).outlets.neg == "skidCablesStartNegative")
assert(shown.skidParkedAirGun and shown.skidParkedCharger and shown.airMount == false and shown.chargerMount == false)
assert(shown.motorOilDisplay == 75 and shown.dieselDisplay == 120 and collected == 2)
assert(shown.motorOilParkedHose == true)
assert(not Skid.canUseToolSupply(oilGun, player) and Skid.canUseToolSupply(dieselGun, player))
assert(not Skid.transferHolderTool(v, player, 1, true))
request(5, true, true)
assert(not Skid.canUseToolSupply(oilGun, player) and not Skid.canReachSlot(v, 1, player))
v:finish("workshopFluidShutter")
assert(Skid.canReachSlot(v, 1, player))
pz = -0.5
assert(not Skid.transferHolderTool(v, player, 1, true) and not Skid.canReachSlot(v, 1, player))
pz, v.speed = -1.8, 2
assert(not Skid.transferHolderTool(v, player, 1, true), "attached body follows towing speed")
v.speed = 0
assert(Skid.transferHolderTool(v, player, 1, true) and shown.motorOilParkedHose == false)
g_localPlayer = nil -- inspect rendered cable without simulating the trigger input
Gun.onUpdate(oilGun, 16)
local hose = oilGun[gunSpec].hose
local _, _, tangent = hose.getStartDirection()
assert(hose.retractable and hose.startLeadLength == 0.08 and tangent == -1)
assert(hose.diameterScale == ADS_Config.FIELD_SERVICE_SKID.ROLLER_HOSE_DIAMETER_SCALE)
assert(hose.color == ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.COLOR)
g_localPlayer = player
player.gun = nil -- a second player with empty hands may try to shut the bay
request(5, false, false)
player.gun = oilGun
assert(Skid.transferHolderTool(v, player, 1, false) and shown.motorOilParkedHose == true)
Gun.onUpdate(oilGun, 16)
assert(oilGun[gunSpec].hose == nil)
assert(Skid.transferHolderTool(v, player, 5, true))
player.gun = nil
request(5, false, true) -- the diesel gun has its own exterior port
v:finish("workshopFluidShutter")
v.fillLevels[1] = 62
Skid.onFillUnitFillLevelChanged(v, 1)
assert(shown.motorOilDisplay == 62 and shown.dieselDisplay == 120)

-- External sockets and lights remain available with the rear shutter down.
player.gun = dieselGun
assert(Skid.transferHolderTool(v, player, 5, false))
assert(#Skid.getHolderPoints(player, v) == 4)
assert(Skid.transferHolderTool(v, player, 8, true) and Skid.transferHolderTool(v, player, 8, false))
assert(Skid.transferHolderTool(v, player, 9, true) and Skid.transferHolderTool(v, player, 9, false))
assert(Skid.setWorkLightsServer(v, player, true) and shown.skidWorkLights)
assert(not Skid.transferHolderTool(v, player, 6, true))
px, pz = 1.6, .6
assert(#Skid.getHolderPoints(player, v) == 0)
assert(not Skid.setWorkLightsServer(v, player, false))
request(1, true, true)
assert(not Skid.transferHolderTool(v, player, 6, true))
v:finish("workshopAirShutter")
assert(#Skid.getHolderPoints(player, v) == 2)
assert(not Skid.transferHolderTool(v, player, 5, true))
assert(Skid.transferHolderTool(v, player, 6, true) and not shown.skidParkedAirGun)
request(1, false, false)
assert(Skid.transferHolderTool(v, player, 6, false) and shown.skidParkedAirGun)
assert(Skid.transferHolderTool(v, player, 7, true))
request(1, false, false)
assert(Skid.transferHolderTool(v, player, 7, false))
jump[handSpec].connectedVehicleA = {}
assert(Skid.canDisconnectChargerAtHolder(jump.spec_tethered.attachedHolder, player))
request(1, false, false)
px = -.5
assert(not Skid.canDisconnectChargerAtHolder(jump.spec_tethered.attachedHolder, player))
jump[handSpec].connectedVehicleA = nil
assert(not Skid.transferHolderTool(v, player, 7, true))
px, pz = 1.65, -.28
request(1, false, true)
v:finish("workshopAirShutter")
request(2, true, true)
assert(Skid.getStorageDisplayMarker(v, player) == nil)
assert(Skid.getStorageMarker(v, player) == nil)
v:finish("workshopToolShutter")
assert(Skid.getStorageMarker(v, player) == "workshopDrawerLocker")
do
    local oldPX = px
    px = .9
    local marker, _, previewOnly = Skid.getStorageDisplayMarker(v, player, true)
    assert(marker == "workshopDrawerLocker" and previewOnly)
    assert(Skid.getStorageMarker(v, player) == nil and Skid.getStorageDisplayMarker(v, player) == nil)
    px = oldPX
end
assert(Skid.acceptsKind(v, "tool", player) and Skid.acceptsKind(v, "battery", player))
assert(Skid.acceptsKind(v, "partsBox", player))
assert(Skid.getStorageSlotCount(v) == ADS_Config.FIELD_SERVICE_SKID.CART_TOOL_SLOTS)
v.speed = 3
assert(Skid.getStorageMarker(v, player) == nil)
v.speed = 0
request(2, false, true)
assert(Skid.getStorageDisplayMarker(v, player) == nil)
v:finish("workshopToolShutter")
px, pz = 0, -1.8
request(4, true, true)
assert(not Skid.isWorkshopCraneReady(v))
v:finish("workshopCrane")
assert(Skid.isWorkshopCraneReady(v))

setUpFluids(client, false)
assert(shown.motorOilParkedHose == false, "a client sees the hose already out")
-- Only the work lights need a second stream. The shutter specialization
-- already replicated both the crane and the tool bay above.
local lights = {}
Skid.onWriteStream(v, lights, remote)
assert(#lights == 1)
Skid.onReadStream(client, lights, server)
assert(#lights == 0 and client[stationSpec].workLightsOn and shown.skidWorkLights)
assert(Skid.setWorkLightsServer(v, player, false))
Skid.onWriteUpdateStream(v, lights, remote, 4)
assert(#lights == 2)
Skid.onReadUpdateStream(client, lights, 0, server)
assert(#lights == 0 and not client[stationSpec].workLightsOn and not shown.skidWorkLights)

-- The work switch gates the parent. The four shutter poses gate its children.
do
    local host, peer = newBody(true, true), newBody(false, true)
    setUpFluids(host, true)
    setUpFluids(peer, true)
    local function isLit(body, lamp)
        return shown[body.i3dMappings.skidWorkLights] and shown[body.i3dMappings[lamp]] == true
    end
    local function readLights(body, initial)
        local wire = {}
        if initial then
            Skid.onWriteStream(host, wire, remote)
            assert(#wire == 1)
            Skid.onReadStream(body, wire, server)
        else
            Skid.onWriteUpdateStream(host, wire, remote, 4)
            Skid.onReadUpdateStream(body, wire, 0, server)
        end
        assert(#wire == 0)
    end
    local function readShutters(body)
        local wire = {}
        M.onWriteStream(host, wire, remote)
        assert(#wire == 16)
        M.onReadStream(body, wire, server)
        assert(#wire == 0)
    end

    px, pz = 0, -1.8
    assert(Skid.setWorkLightsServer(host, player, true))
    readLights(peer, false)
    local bays = {
        {1, "workshopAirShutter", 1.6, .6}, {2, "workshopToolShutter", 1.65, -.28},
        {3, "workshopCargoShutter", -1.6, 0}, {5, "workshopFluidShutter", 0, -1.8}
    }
    for i, bay in ipairs(bays) do
        local index, animation = bay[1], bay[2]
        px, pz = bay[3], bay[4]
        request(index, true, true, host)
        delta(host, peer)
        for j, lamp in ipairs(bayLights) do
            assert(isLit(host, lamp) == (j < i) and isLit(peer, lamp) == (j < i))
        end
        if index == 2 then
            host.time[animation] = .9995
            local moving = newBody(false, true)
            setUpFluids(moving, true)
            readLights(moving, true)
            readShutters(moving)
            assert(isLit(moving, bayLights[1]) and not isLit(moving, bayLights[2]))
            moving:finish(animation)
            assert(isLit(moving, bayLights[2]))
        end
        host:finish(animation)
        peer:finish(animation)
        assert(isLit(host, bayLights[i]) and isLit(peer, bayLights[i]))
    end

    local joining = newBody(false, true)
    setUpFluids(joining, true)
    readShutters(joining)
    for _, lamp in ipairs(bayLights) do assert(not isLit(joining, lamp)) end
    readLights(joining, true)
    for _, lamp in ipairs(bayLights) do assert(isLit(joining, lamp)) end

    request(5, false, true, host)
    delta(host, peer)
    assert(not isLit(host, bayLights[4]) and not isLit(peer, bayLights[4]))
    assert(isLit(host, bayLights[3]) and isLit(peer, bayLights[3]))
    host.time.workshopFluidShutter = .85
    local closing = newBody(false, true)
    setUpFluids(closing, true)
    readLights(closing, true)
    readShutters(closing)
    assert(closing.playing.workshopFluidShutter == -1 and not isLit(closing, bayLights[4]))
    closing:finish("workshopFluidShutter")
    assert(not isLit(closing, bayLights[4]))
    assert(Skid.setWorkLightsServer(host, player, false))
    readLights(peer, false)
    for _, lamp in ipairs(bayLights) do assert(not isLit(host, lamp) and not isLit(peer, lamp)) end

    M.saveToXMLFile(host, xml, key)
    local restored = newBody(true, true)
    M.onPostLoad(restored, {xmlFile = xml, key = "vehicles.vehicle(0)"})
    setUpFluids(restored, true)
    assert(not isLit(restored, bayLights[1]))
    assert(Skid.setWorkLightsServer(restored, player, true))
    assert(isLit(restored, bayLights[1]) and not isLit(restored, bayLights[4]))

    g_isDedicatedServer = true
    local dedicated = newBody(true, true)
    M.onPostLoad(dedicated, {xmlFile = xml, key = "vehicles.vehicle(0)"})
    assert(shown[dedicated.i3dMappings[bayLights[1]]] == nil)
    g_isDedicatedServer = nil
end

-- The shutter listener uses the small station badge for both drawing and
-- targeting. A tool wheel must retain the primary action while it is open.
local offset, selected, openWheel, label = .021, false, nil, nil
local previewSeen = false
local markerZ, expectedTitle = .7385, "ads_daily_shutter_open"
px, pz, g_time, g_screenAspectRatio = 1.6, .6, 1000, 1
player.isControlled, player.hands = true, {spec_hands = {pickUpActionEventId = 42}}
g_currentMission.hud = {isVisible = true}
PlayerInputComponent = {INPUT_CONTEXT_NAME = "player"}
g_gui = {getIsGuiVisible = no}
g_inputBinding = {getContextName = function() return "player" end, setActionEventActive = noop,
    setActionEventText = function(_, id, title) assert(id == 42) label = title end}
g_cameraManager = {getActiveCamera = function() return "camera" end}
function getNearClip() return .1 end
function project(_, _, z) return z == markerZ and .5 + offset or .75, .5, .5 end
GuiUtils = {getUVs = noop}
Overlay = {new = function()
    return {setUVs = noop, delete = noop, render = noop, setColor = noop, setPosition = noop,
        setDimension = function(self, width, height) self.width, self.height = width, height end}
end}
dofile("gui/hud/ADS_ServicePointHud.lua")
local hud = ADS_ServicePointHud
local sharedShutters = hud.collectsShutters
hud.collectsShutters = false -- Exercise the independent listener where the shared HUD is unavailable.
hud.getHandsEnabled = yes
hud.getOpenCase = function() return openWheel end
local draw = hud.drawStationMarker
function hud.drawStationMarker(x, y, focused, icon, title, grouped, point)
    if point.previewOnly then
        assert(not focused and icon == nil and title == nil and point.motion == nil and not point.guided)
        previewSeen = previewSeen or x == .5 + offset
    end
    if type(icon) == "table" then icon.height = nil end
    draw(x, y, focused, icon, nil, grouped, point) -- text rendering belongs to the game
    if type(icon) == "table" then
        if x == .75 and not point.motion then
            assert(icon.height == nil, "peripheral shutter controls draw dots without their glyphs")
        else
            local size = .039 * ((focused or point.motion) and 1.12 or 1) * .59
            assert(math.abs(icon.height - size) < 1e-6 and icon.width == icon.height)
        end
    end
    if focused then
        assert(x == .5 + offset and title == expectedTitle)
        assert(type(icon) == "table" and icon.setUVs)
        selected = true
    end
end
-- The two shared plate housings and their glass get private gloss maps.
-- Another linked light must keep its original material.
do
    local changed = {}
    v.spec_lights = {sharedLights = {
        {linkNode = "licensePlateLampLeft", node = 101},
        {linkNode = "licensePlateLampRight", node = 103},
        {linkNode = "other", node = 105},
    }}
    ClassIds = {SHAPE = 1}
    getHasClassId, getHasShaderParameter = yes, yes
    function getNumOfChildren(n) return n % 2 end
    function getChildAt(n, i) assert(i == 0) return n + 1 end
    function getNumOfMaterials(n) return n % 2 == 1 and 3 or 1 end
    function getMaterial(n, i) return n * 10 + i end
    function setMaterialGlossMapFromFile(material, path, shared, srgb)
        assert(path == "/ads/objects/superDutyWorkshop/textures/plateLamp_vmask.dds")
        assert(shared == false and srgb == false)
        return material + 10000
    end
    function setMaterial(n, material, i)
        assert(material == getMaterial(n, i) + 10000)
        changed[n] = (changed[n] or 0) + 1
    end
    M.onRegistered(v)
    assert(changed[101] == 3 and changed[102] == 1 and changed[103] == 3 and changed[104] == 1)
    assert(changed[105] == nil)
end
drawListener:draw()
assert(not selected and M.getFocusTitle(player) == nil)
offset = .018
drawListener:draw()
assert(selected and label == "ads_daily_shutter_open" and M.getFocusTitle(player) == label)
px, selected, label, offset = .9, false, nil, 0
drawListener:draw()
assert(previewSeen and not selected and not label and not M.getFocusTitle(player) and not M.useFocus(player))
px, offset = 1.6, .018
markerZ, selected = -.2725, false
drawListener:draw()
assert(not selected and M.getFocusTitle(player) == nil and not M.useFocus(player))
markerZ = -.2225
drawListener:draw()
assert(selected and label == expectedTitle and M.getFocusTitle(player) == label)
assert(M.useFocus(player))
v:finish("workshopToolShutter")
selected = false
expectedTitle = "ads_daily_shutter_close"
drawListener:draw()
assert(selected and label == expectedTitle and M.getFocusTitle(player) == label)
markerZ, selected = -.2725, false
drawListener:draw()
assert(not selected and M.getFocusTitle(player) == nil and not M.useFocus(player))
markerZ = -.2225
openWheel, selected = v, false
drawListener:draw()
assert(not selected and not M.useFocus(player))
do
    openWheel, label, selected = nil, nil, false
    hud.collectsShutters = sharedShutters
    assert(hud.collectsShutters)
    drawListener:draw()
    assert(not selected and label == nil, "the shared HUD owns shutter drawing")
    local points, focused, moving = M.collectHudPoints(player)
    assert(#points > 1 and focused.index == 2 and not moving and label == expectedTitle)
    assert(M.getFocusTitle(player) == expectedTitle)

    local exclusive = hud.hasExclusiveWheel
    hud.hasExclusiveWheel = yes
    assert(not M.getFocusTitle(player) and not M.useFocus(player), "an exclusive wheel takes input immediately")
    assert(not M.collectHudPoints(player) and #points == 0)
    hud.hasExclusiveWheel = exclusive

    local _, refreshed = M.collectHudPoints(player)
    assert(refreshed == focused)
    local raycast, nodeObject = RaycastUtil.raycastClosest, g_currentMission.getNodeObject
    RaycastUtil.raycastClosest = function() return "wall" end
    g_currentMission.getNodeObject = noop
    assert(not M.useFocus(player), "a new occluder blocks the click before the next draw")
    assert(not M.collectHudPoints(player) and #points == 0 and not M.getFocusTitle(player))
    RaycastUtil.raycastClosest, g_currentMission.getNodeObject = raycast, nodeObject

    local world, distant, rootReads = getWorldTranslation, true, 0
    function getWorldTranslation(node)
        if node == "root" then
            rootReads = rootReads + 1
            if distant then return 100, 0, 0 end
        end
        return world(node)
    end
    g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
    assert(not M.collectHudPoints(player) and rootReads == 1)
    for i = 1, 5 do
        g_time = g_time + 1
        assert(not M.collectHudPoints(player))
    end
    assert(rootReads == 1, "distant trucks are scanned on the discovery interval")
    g_time = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
    distant = false
    assert(M.collectHudPoints(player) == points and #points > 1)
    g_time = g_time + 201
    assert(not M.getFocusTitle(player) and not M.useFocus(player), "undrawn focus expires")
    getWorldTranslation = world
    M.clearHudFocus()
    assert(#points == 0)
    hud.collectsShutters = false
end
do
    -- Move the camera across the cargo side. A moving control remains visible
    -- without ever taking the primary action, including on the return stroke.
    openWheel, px, pz, markerZ = nil, -1.6, 0, 0
    local oldWorld = getWorldTranslation
    function getWorldTranslation(node)
        if node == "workshopCargoTrayPoint" then return -1.1, 1.4, .4 end
        if node == "workshopCranePoint" then return 0, 1.4, -1.3 end
        if node == "workshopCraneWinchPoint" then return 0, 1.4, -1.4 end
        return oldWorld(node)
    end
    local seen = {}
    function hud.drawStationMarker(x, y, focused, icon, title, grouped, point)
        seen[point.index] = {active = focused, title = title, progress = point.motion,
            guided = point.guided, reason = point.blockText, icon = icon}
    end
    local function look(z)
        markerZ, seen = z, {}
        drawListener:draw()
    end
    look(0)
    assert(seen[3].active and not seen[6] and M.useFocus(player))
    v.time.workshopCargoShutter = .25
    look(0)
    assert(seen[3].progress == .25 and seen[3].title == "ads_daily_shutter_opening" and not seen[6])
    assert(not seen[3].active and not M.getFocusTitle(player) and not M.useFocus(player))
    v:finish("workshopCargoShutter")
    look(.4)
    assert(seen[6].title == "ads_daily_cargo_extend" and M.useFocus(player))
    local extendIcon = seen[6].icon
    v:finish("workshopCargoTray")
    look(0)
    assert(seen[3].title == "ads_daily_shutter_close" and seen[3].reason == "ads_daily_cargo_stow_first")
    assert(seen[6].guided and seen[6].icon ~= extendIcon and label == seen[3].reason)
    assert(M.useFocus(player) and not v:getIsAnimationPlaying("workshopCargoShutter"))
    look(.4)
    assert(not seen[6].guided and M.useFocus(player))
    v.time.workshopCargoTray = .25
    look(.4)
    assert(seen[6].progress == .75 and seen[6].title == "ads_daily_cargo_retracting" and not M.useFocus(player))
    v:finish("workshopCargoTray")
    look(0)
    assert(not seen[3].reason and not seen[6].guided and M.useFocus(player))
    v:finish("workshopCargoShutter")
    px, pz = 0, -1.8
    look(-1.4)
    assert(seen[8].title == "ads_sd_hook_lower" and M.useFocus(player))
    v:finish("workshopCraneWinch")
    look(-1.3)
    assert(seen[4].reason == "ads_sd_hook_raise_first" and seen[8].guided)
    assert(M.useFocus(player) and not v:getIsAnimationPlaying("workshopCrane"))
    look(-1.4)
    assert(seen[8].title == "ads_sd_hook_raise" and M.useFocus(player))
    v.time.workshopCraneWinch = .6
    look(-1.4)
    assert(seen[8].title == "ads_sd_hook_raising" and seen[8].progress == .4 and not seen[8].guided)
    v:finish("workshopCraneWinch")
    look(-1.3)
    assert(not seen[4].reason and seen[4].title == "ads_skid_crane_fold")
    getWorldTranslation = oldWorld
end
drawListener:deleteMap()

g_dedicatedServer = {}
local previouslyCollected = collected
setUpFluids(newBody(true), true)
assert(collected == previouslyCollected, "dedicated hosts do not load display geometry")
