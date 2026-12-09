-- Passive measurement, authority, and replication without a running mission.
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
g_currentModName = "FS25_AdvancedDamageSystem"
g_currentModDirectory = ""
AdvancedDamageSystem = {
    isFiniteNumber = function(value)
        return type(value) == "number" and value == value and math.abs(value) < math.huge
    end
}

local player = { rootNode = 1 }
local outsider = { rootNode = 2 }
local allowed = true
g_currentMission = {
    accessHandler = { canPlayerAccess = function() return allowed end },
    connectionsToPlayer = {}
}
local installed = true
ADS_Consumables = {
    isConsumableApplicable = function() return true end,
    isConsumableInstalled = function() return installed end
}
ADS_ConsumablePack = {
    isPack = function(target) return target ~= nil and target.loose == true end,
    getBatteryChargingState = function(target) return target.battery end,
    getChargerSource = function(target) return target.charger end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Electrical.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/items/ADS_BatteryTester.lua")

local tester = ADS_BatteryTester
local specKey = "spec_" .. g_currentModName .. ".adsBatteryTester"
local electrical = {
    batterySoc = 0.781,
    batteryTerminalVoltageV = 12.58
}
local machine = { rootNode = 3, spec_AdvancedDamageSystem = electrical }
local battery = { rootNode = 4, loose = true, battery = { soc = 0.67 } }
local function makeTool(server)
    return {
        [specKey] = {},
        isServer = server,
        isClient = not server,
        getCarryingPlayer = function() return player end,
        getIsHeld = function(self) return self.held ~= false end,
        getIsSynchronized = function() return true end,
        getNextDirtyFlag = function() return 1 end,
        raiseActive = function() end,
        raiseDirtyFlags = function(self, flag)
            assert(flag == 1)
            self.dirty = (self.dirty or 0) + 1
        end,
        i3dMappings = {}
    }
end
local positions = { [1] = {0,0,0}, [2] = {0,0,0}, [3] = {0,0,1}, [4] = {0,0,1} }
function getWorldTranslation(node)
    return unpack(positions[node])
end
function localToWorld(node, x, y, z)
    local px, py, pz = getWorldTranslation(node)
    return px + x, py + y, pz + z
end
local tool = makeTool(true)
tester.onLoad(tool)
local spec = tool[specKey]
local contact = { 0, 0.5, 0, 0, 1, 0 }

tester.requestServer(tool, outsider, machine, contact)
assert(spec.target == nil, "another player cannot connect an owned tester")
allowed = false
tester.requestServer(tool, player, machine, contact)
assert(spec.target == nil, "access restriction applies")
allowed = true
installed = false
tester.requestServer(tool, player, machine, contact)
assert(spec.target == nil, "empty battery bay cannot be measured")
installed = true
tester.requestServer(tool, player, machine, { 0/0, 0, 0, 0, 1, 0 })
assert(spec.target == nil, "non-finite contact is rejected")
tester.requestServer(tool, player, machine, contact)
assert(spec.target == machine and spec.volts == 1258 and spec.charge == 78)
assert(electrical.batterySoc == 0.781 and electrical.batteryTerminalVoltageV == 12.58
    and electrical.externalPowerConnection == nil, "diagnostics do not charge or modify the battery")
local grades = ADS_Config.ELECTRICAL.DISPLAY_VOLTAGE_MULTIPLIER_BY_GRADE
local grade
for candidate, multiplier in pairs(grades) do
    if multiplier == 2 then grade = candidate; break end
end
assert(grade ~= nil)
ADS_VehicleProfile = { getConsumableGrade = function() return grade end }
assert(ADS_Electrical.getBatteryTesterReadout(machine) == 25.16, "24 V vehicles use ADS voltage scaling")
ADS_VehicleProfile = nil

local function push(stream, value)
    stream[#stream + 1] = value
    return value
end
local function pop(stream)
    stream.pos = (stream.pos or 0) + 1
    return stream[stream.pos]
end
streamWriteBool, streamReadBool = push, pop
streamWriteFloat32, streamReadFloat32 = push, pop
streamWriteUIntN, streamReadUIntN = push, pop
local ids = { [tool] = 11, [machine] = 21, [battery] = 22 }
local byId = { [11] = tool, [21] = machine, [22] = battery }
NetworkUtil = {
    writeNodeObject = function(stream, object) push(stream, ids[object]) end,
    readNodeObject = function(stream) return byId[pop(stream)] end,
    readNodeObjectId = pop,
    getObject = function(id) return byId[id] end
}
bitAND = function(mask, flag) return mask % (flag * 2) >= flag and flag or 0 end
local toClient = { getIsServer = function() return false end }
local fromServer = { getIsServer = function() return true end }
local view = makeTool(false)
local viewSpec = view[specKey]
I3DUtil = { indexToObject = function(_, key) return key end }
local visible = {}
setVisibility = function(node, show) visible[node] = show end
local sounds = {}
ADS_Audio = {
    loadToolSamples = function(owner) assert(owner.adsAudioToolKind == "batteryTester") end,
    play = function(owner, id) sounds[#sounds + 1] = id end,
    releaseToolSamples = function() end
}
local created, removed = 0, 0
ADS_ConsumablePack.getBatteryTerminalNode = function() return nil end
function entityExists(node) return node ~= nil and node ~= 0 end
function clone(template) return template .. "Copy" end
function link() end
local clipPositions = {}
function setTranslation(node, x, y, z) clipPositions[node] = { x, y, z } end
function setDirection() end
function delete() end
function getChildAt(node, index)
    assert(index == 1)
    return node .. "End"
end
ADS_Cables = {
    KIND = { ROPE = "rope" },
    getVehicleClipPoint = function(target, cached, cfg)
        assert(target == machine and cfg == ADS_Config.HAND_TOOLS.MOBILE_CHARGER)
        return { x = 0.2, y = 0.1, z = 0.3 }
    end,
    createCable = function(params)
        assert(params.adaptive and params.diameterScale == 0.46)
        created = created + 1
        return params
    end,
    deleteCable = function(cable)
        assert(cable ~= nil)
        removed = removed + 1
    end
}
tester.onLoad(view)
assert(visible.lcd_charge2g and not visible.lcd_decimal, "disconnected meter shows dashes")

local initial = {}
tester.onWriteStream(tool, initial, toClient)
tester.onReadStream(view, initial, fromServer)
assert(initial.pos == #initial and viewSpec.targetId == 21)
assert(viewSpec.volts == 1258 and viewSpec.charge == 78 and viewSpec.contact[5] == 1)
tester.onUpdate(view, 0)
assert(created == 2 and not visible.parkedProbes and visible.lcd_decimal)
local spread = ADS_Config.HAND_TOOLS.MOBILE_CHARGER.CLIP_SPREAD
assert(clipPositions.clipPositiveCopy[1] == 0.2 + spread and clipPositions.clipNegativeCopy[1] == 0.2 - spread)
assert(clipPositions.clipPositiveCopy[2] == 0.1 and clipPositions.clipNegativeCopy[3] == 0.3)
assert(#sounds == 0, "initial synchronization is silent")

electrical.batterySoc, electrical.batteryTerminalVoltageV = 1, 13.24
tester.onUpdate(tool, ADS_Config.HAND_TOOLS.BATTERY_TESTER.UPDATE_MS)
local update = {}
tester.onWriteUpdateStream(tool, update, toClient, 1)
tester.onReadUpdateStream(view, update, 0, fromServer)
assert(update.pos == #update and viewSpec.volts == 1324 and viewSpec.charge == 100)
tester.onUpdate(view, 0)
assert(created == 2 and visible.lcd_bar5, "reading updates reuse the connected cables")
assert(#sounds == 0, "periodic readings are silent")

Class = function(class, base) return { __index = class } end
Event = { new = function(mt) return setmetatable({}, mt) end }
InitEventClass = function() end
dofile("scripts/events/ADS_BatteryTesterEvent.lua")
local event
g_client = { getServerConnection = function()
    return { sendEvent = function(_, value) event = value end }
end }
ADS_BatteryTesterEvent.sendRequest(tool, battery, contact)
local request = {}
event:writeStream(request)
g_currentMission.connectionsToPlayer[toClient] = player
ADS_BatteryTesterEvent.emptyNew():readStream(request, toClient)
assert(request.pos == #request and spec.target == battery and spec.charge == 67)
assert(spec.volts > 1100 and spec.volts < 1300 and battery.battery.soc == 0.67,
    "loose battery reports its open-circuit voltage without simulated charging")
local changedTarget = {}
tester.onWriteUpdateStream(tool, changedTarget, toClient, 1)
tester.onReadUpdateStream(view, changedTarget, 0, fromServer)
assert(sounds[1] == "tool.batteryTester.disconnect" and sounds[2] == "tool.batteryTester.connect")

positions[4] = {0,0,20}
tester.onUpdate(tool, ADS_Config.HAND_TOOLS.BATTERY_TESTER.UPDATE_MS)
assert(spec.target == nil and spec.volts == nil and spec.charge == nil)
local disconnected = {}
tester.onWriteUpdateStream(tool, disconnected, toClient, 1)
tester.onReadUpdateStream(view, disconnected, 0, fromServer)
assert(disconnected.pos == #disconnected and viewSpec.targetId == nil and viewSpec.charge == nil)
tester.onUpdate(view, 0)
assert(removed == 2 and visible.parkedProbes and not visible.lcd_decimal)
assert(#sounds == 3 and sounds[3] == "tool.batteryTester.disconnect")

local host = makeTool(true)
host.isClient = true
tester.onLoad(host)
tester.requestServer(host, player, machine, contact)
tester.requestServer(host, player, nil)
assert(#sounds == 5 and sounds[4] == "tool.batteryTester.connect" and sounds[5] == "tool.batteryTester.disconnect")

-- The bottom action card uses the same timed target scan as the input binding.
g_localPlayer = player
player.targeter = { getLastLookRay = function() return 0, 0, 0, 0, 0, 1 end }
InputAction = { ACTIVATE_HANDTOOL = 11 }
g_i18n = { getText = function(_, key) return key end }
local actionActive, drawn
g_inputBinding = {
    setActionEventText = function() end,
    setActionEventActive = function(_, id, active) actionActive = active end
}
ADS_Hud = { showHandActionContext = function(name, icon, input, text)
    assert(input == InputAction.ACTIVATE_HANDTOOL and icon:find("battery_charge", 1, true))
    drawn = { name, text }
end }
machine.getFullName = function() return "Tractor" end
battery.getFullName = function() return "Battery" end
local aimed
g_currentMission.getNodeObject = function() return aimed end
worldToLocal = function(_, x, y, z) return x, y, z end
worldDirectionToLocal = worldToLocal
local scans = 0
raycastAll = function(x, y, z, dx, dy, dz, distance, callback, probe)
    scans = scans + 1
    probe[callback](probe, 1, x, y, z, 1, 0, 1, 0)
end
viewSpec.actionId = 1
local function drawAction()
    drawn = nil
    tester.onUpdate(view, ADS_Config.HAND_TOOLS.BATTERY_TESTER.UPDATE_MS)
    tester.onDraw(view)
    return drawn
end
aimed = machine
assert(drawAction()[1] == "Tractor" and actionActive and drawn[2] == "ads_battery_tester_connect")
aimed = battery
assert(drawAction()[1] == "Battery" and actionActive)
aimed = nil
assert(drawAction() == nil and not actionActive)
viewSpec.target = machine
viewSpec.contact = contact
assert(drawAction()[2] == "ads_battery_tester_disconnect" and drawn[1] == "Tractor" and actionActive)
assert(scans == 3, "drawing a hint and disconnecting do not cast extra rays")
tester.onHeldEnd(view)
drawn = nil
tester.onDraw(view)
assert(drawn == nil, "stowing the tester clears its action card")

-- A tester from handTools.xml is replaced only after the world item loads.
local pending, loadCount = nil, 0
ADS_Canisters = {deleteProxyDeferred = function(tool) tool:delete() end}
VehicleLoadingState = {OK = 1}
VehiclePropertyState = {OWNED = 1}
VehicleLoadingData = {new = function()
    return {
        setFilename = function(_, path) assert(path == "objects/batteryTester/batteryTesterItem.xml") end,
        setPosition = function(_, x, y, z) assert(x == 0 and y > 0 and z > 0) end,
        setOwnerFarmId = function(_, id) assert(id == 2) end,
        setPropertyState = function(_, state) assert(state == VehiclePropertyState.OWNED) end,
        load = function(_, callback, target)
            loadCount = loadCount + 1
            pending = function(item, state) callback(target, item, state) end
        end
    }
end}
local old = makeTool(true)
old.typeName = g_currentModName .. ".adsBatteryTester"
old.getOwnerFarmId = function() return 2 end
old.delete = function(self) self.isDeleted = true end
tester.onLoad(old)
tester.onUpdate(old, 100)
tester.onUpdate(old, 100)
assert(loadCount == 1 and not old.isDeleted, "conversion waits without spawning duplicates")
pending(nil, 0)
tester.onUpdate(old, 100)
assert(loadCount == 1 and not old.isDeleted, "keep the old tester on a load failure")
tester.onHeldStart(old)
tester.onUpdate(old, 100)
assert(loadCount == 2, "retry when the tester is equipped again")
pending({{}}, VehicleLoadingState.OK)
assert(old.isDeleted, "successful conversion removes the old hand tool")
print("ADS_BatteryTesterTest: PASS")
