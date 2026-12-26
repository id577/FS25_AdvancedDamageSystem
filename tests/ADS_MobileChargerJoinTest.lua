-- A remote player joins after the clamps have been parked at the charger.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_MobileCharger.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")
local M, C, key = adsHandTools, ADS_MobileCharger, "spec_ADS_TEST.adsHandTools"
local objects, visible = {}, {}
streamWriteBool = function(stream, value) stream[#stream + 1] = value; return value end
streamReadBool = function(stream) return table.remove(stream, 1) end
NetworkUtil = {
    writeNodeObject = function(stream, object) stream[#stream + 1] = object.id end,
    readNodeObjectId = function(stream) return table.remove(stream, 1) end,
    getObject = function(id) return objects[id] end
}
math.clamp = function(v, low, high) return math.max(low, math.min(v, high)) end
ADS_Canisters = {QUALITY_BY_FILL_UNIT_CONFIG = {}}
setVisibility = function(node, value) visible[node] = value end
entityExists = function() return true end
getWorldTranslation = function() return 0, 0, 0 end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
local function no() return false end
local player = {rootNode = 1, isControlled = true, getIsInVehicle = no,
    getAreHandsHoldingObject = no, getIsHoldingHandTool = no,
    targeter = {getClosestTargetedNodeFromType = function() return 2 end}}
local function wake(self) self.wakes = self.wakes + 1 end

local function join(skid, connected)
    local path = "objects/mobileCharger/" .. (skid and "chargerJumperCablesSkid.xml" or "chargerJumperCables.xml")
    local server = {isServer = true, configFileName = path}
    M.onPostLoad(server)
    if connected then server[key].connectedVehicleA = {id = 42} end
    local stream = {}
    M.onWriteStream(server, stream)
    assert(#stream == (connected and 3 or 2), "grease flag, one charger flag and only the connected target ID")

    local source = {isClient = true, wakes = 0, raiseActive = wake}
    local holder = {parent = source}
    local tool = {isClient = true, configFileName = path, spec_tethered = {attachedHolder = holder},
        wakes = 0, raiseActive = wake}
    holder.getHandTool = function() return tool end
    holder.getSpawnedHandTool = holder.getHandTool
    if skid then
        source["spec_ADS_TEST.adsFieldServiceSkid"] = {toolHolders = {[7] = holder}}
    else
        source["spec_ADS_TEST.adsMobileCharger"] = {}
        source.spec_handToolHolders = {handToolHolders = {holder}}
    end
    M.onPostLoad(tool)
    M.onReadStream(tool, stream)
    assert(#stream == 0 and tool.wakes == (connected and 1 or 0))
    return tool, source
end

for _, skid in ipairs({false, true}) do
    local idle, source = join(skid, false)
    assert(not C.getIsConnected(source) and idle[key].pendingJumperVehicleAId == nil)
    for _, loose in ipairs({false, true}) do
        local target = {rootNode = 2, getDistanceToNode = function() return 1 end,
            getIsSynchronized = function(self) return self.ready == true end}
        if loose then
            target["spec_ADS_TEST.adsConsumablePack"] = {targetId = "battery", grades = {{chargerClamps = 3}}}
        end
        g_currentMission = {getNodeObject = function() return target end}
        objects[42], visible[3] = nil, false
        local tool, charger = join(skid, true)
        M.onUpdate(tool, 16)
        assert(tool.wakes == 2 and not C.getIsConnected(charger) and C.getDisconnectTarget(player) == nil)
        objects[42] = target
        M.onUpdate(tool, 16)
        assert(tool.wakes == 3 and not visible[3] and charger.wakes == 0, "wait for the target's own stream")
        target.ready = true
        M.onUpdate(tool, 16)
        local found, vehicle = C.getDisconnectTarget(player)
        assert(found == tool and vehicle == target and C.getIsConnected(charger))
        assert(visible[3] == loose and (not loose or ADS_ConsumablePack.getChargerSource(target) == charger))
        M.onUpdate(tool, 16)
        assert(charger.wakes == 1 and tool.wakes == 3, "wake the sleeping source once when the target resolves")
        M.applyJumperCablesState(tool, "jumperDisconnected", target, nil, nil)
        assert(not visible[3] and not C.getIsConnected(charger) and C.getDisconnectTarget(player) == nil)
    end

    -- A live disconnect supersedes the initial state even while the target is missing.
    local target = objects[42]
    objects[42] = nil
    local tool, charger = join(skid, true)
    M.onUpdate(tool, 16)
    M.applyJumperCablesState(tool, "jumperAutoDisconnected", nil, nil, nil)
    objects[42] = target
    M.onUpdate(tool, 16)
    assert(not C.getIsConnected(charger) and not visible[3] and C.getDisconnectTarget(player) == nil)
end
print("ADS_MobileChargerJoinTest: PASS")
