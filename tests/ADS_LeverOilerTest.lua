-- Physical chain service: actual reload callbacks, server checks, chain
-- state and the animation driven by confirmed doses on a listen client.
g_currentModName, g_currentModDirectory = "ADS", "/mod/"
math.clamp = math.clamp or function(v, a, b) return math.max(a, math.min(b, v)) end
g_i18n = {getText = function(_, key) return key end}
ToolType, FillType = {UNDEFINED = 0}, {UNKNOWN = 0}
g_fillTypeManager = {
    getFillTypeIndexByName = function(_, name) assert(name == "ADS_CHAIN_OIL"); return 11 end,
    getFillTypeNameByIndex = function(_, id) return id == 12 and "ADS_GREASE_PREMIUM" or "ADS_CHAIN_OIL" end
}
AdvancedDamageSystem = {getVehicleCapability = function() return false end}
ADS_ImplementState = {isTractorFrontLoader = function() return false end, isFrontHopperModel = function() return false end,
    hasMechanicalSeedMeterDrive = function(caps) return caps.mechanical end}
ADS_ServicePoints = {canAccess = function() return true end, isLubricationPointWithinReach = function() return true end}
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_HandTools.lua")
local H, C = adsHandTools, ADS_Consumables
local key, chain = "spec_ADS.adsHandTools", "implementChainLubrication"
local vehicle = {isServer = true, spec_AdvancedDamageSystemImplement = {
    implementCapabilities = {header = {hasChains = true}}, adsDirtyFlag_consumables = 1
}, raiseDirtyFlags = function(self) self.changed = true end}
C.initializeImplementState(vehicle)
local state = vehicle.spec_AdvancedDamageSystemImplement.consumables[chain]
state.level = 0.75
local pointCapacity = C.getChainOilCapacityMl(vehicle)
local function near(a,b) assert(math.abs(a-b)<0.00001, tostring(a) .. " vs " .. tostring(b)) end
local function container(name, capacity, amount)
    return {
        capacity = capacity, ml = amount, oil = 11, rootNode = 1, customEnvironment = "ADS",
        configFileName = "/mod/objects/chainService/" .. name .. ".xml",
        components = {}, i3dMappings = {visual=7},
        getFillUnitFillLevel = function(self) return self.ml end,
        getFillUnitCapacity = function(self) return self.capacity end,
        getFillUnitFillType = function(self) return self.ml > 0 and self.oil or 0 end,
        getOwnerFarmId = function() return 1 end,
        addFillUnitFillLevel = function(self, farm, index, delta, oil)
            assert(farm==1 and index==1 and oil==self.oil)
            local before = self.ml
            self.ml = math.clamp(before + delta, 0, self.capacity)
            return self.ml - before
        end,
        delete = function(self) self.isDeleted = true end
    }
end
local bottle, reservoir = container("chainOil", 500, 500), container("leverOiler", 300, 0)
local target, allowed, distance = bottle, true, 1
local player = {rootNode=1, getPosition=function() return 0,0,0 end,
    targeter={getLastLookRay=function() return 0,0,0,0,0,1 end}}
local connection = {}
g_localPlayer = player
g_currentMission = {connectionsToPlayer={[connection]=player}, showBlinkingWarning=function() end,
    nodeToObject={[1]=bottle}, accessHandler={canPlayerAccess=function() return allowed end}}
function getWorldTranslation() return 0,0,distance end
MathUtil = {vector3Length=function(_,_,z) return z end}
CollisionFlag = {DYNAMIC_OBJECT=1, VEHICLE=2, STATIC_OBJECT=4, BUILDING=8, TERRAIN=16, TREE=32}
function raycastAll(_,_,_,_,_,_,_,_, receiver)
    if target then receiver:onRaycast(1,0,0,0,1) end
end
I3DUtil = {indexToObject=function(_, name, mappings) return mappings[name] end}
local nodes = {pumpHead=3, lever=4, plunger=5, cap=9}
local poses = {}
for i=1,9 do poses[i]={t={0,0,0}, r={0,0,0}, visible=true} end
poses[5].t[2] = 0.105977
function getChild(_, name) return assert(nodes[name]) end
function getTranslation(n) return unpack(poses[n].t) end
function getRotation(n) return unpack(poses[n].r) end
function setTranslation(n,x,y,z) poses[n].t={x,y,z} end
function setRotation(n,x,y,z) poses[n].r={x,y,z} end
function setVisibility(n,v) poses[n].visible=v end
function getVisibility(n) return poses[n].visible end
function entityExists(n) return poses[n] ~= nil end
function clone(n) assert(n==7); poses[8]={}; return 8 end
function link(parent, child) assert(parent==2 and child==8) end
function delete(n) assert(n==8); poses[n]=nil end
local tool = {isServer=true, isClient=true, configFileName="/mod/objects/chainService/leverOilerHand.xml",
    getCanisterVehicle=function() return reservoir end, getCarryingPlayer=function() return player end,
    getIsHeld=function() return true end, raiseDirtyFlags=function() end, getNextDirtyFlag=function() return 1 end,
    raiseActive=function() end, reloadGreaseServer=H.reloadGreaseServer}
H.onLoad(tool)
H.onPostLoad(tool)
assert(H.isLeverOiler(tool) and H.isGreaseGun(tool))
H.bindOilerVisual(tool,1,2)
local spec = tool[key]
spec.isActive, spec.actionHintTimer = true, math.huge
assert(not H.reloadGreaseServer(tool, bottle, {}))
allowed = false
assert(not H.reloadGreaseServer(tool, bottle, connection))
allowed, distance = true, 10
assert(not H.reloadGreaseServer(tool, bottle, connection))
distance = 1
assert(not H.reloadGreaseServer(tool, container("chainOilBox5",2500,2500), connection))
bottle.oil = 12
assert(not H.reloadGreaseServer(tool, bottle, connection))
bottle.oil = 11
local duration = ADS_Config.HAND_TOOLS.GREASE_RELOAD_DURATION_MS
H.onActionCallback(tool, nil, 1)
H.onUpdate(tool, duration/2)
assert(not poses[7].visible and poses[8].visible and not poses[9].visible and poses[3].t[2]>0)
assert(bottle.ml==500 and reservoir.ml==0)
H.onActionCallback(tool, nil, 1)
assert(poses[7].visible and not poses[8] and poses[3].t[2]==0 and reservoir.ml==0)
spec.actionHintTimer=math.huge
H.onActionCallback(tool, nil, 1)
H.onUpdate(tool, duration)
assert(bottle.ml==200 and reservoir.ml==300 and poses[7].visible and not poses[8])
assert(not H.reloadGreaseServer(tool, bottle, connection))
assert(not H.applyGreaseServer(tool, vehicle, "implementBearingLubrication", connection))
local greaseGun = {isServer=true, [key]={toolKind="greaseGun"}, getCarryingPlayer=tool.getCarryingPlayer,
    getCanisterVehicle=function() return container("greaseGunItem",400,400) end}
assert(not H.applyGreaseServer(greaseGun,vehicle,chain,connection))
assert(not H.reloadGreaseServer(greaseGun,bottle,connection))
assert(C.addGrease(vehicle,{chain},10,"PREMIUM")==0 and state.level==0.75)
target=nil
ADS_ServicePointHud={getGreaseTarget=function() return vehicle,chain end}
spec.actionHintTimer=math.huge
H.onActionCallback(tool,nil,1)
local cadence=ADS_Config.HAND_TOOLS.GREASE_USE
H.onUpdate(tool,cadence.CONNECT_MS-1)
near(reservoir.ml,300)
H.onUpdate(tool,1)
near(reservoir.ml,296)
near(state.level,0.75+4/pointCapacity)
H.onUpdate(tool,ADS_Config.HAND_TOOLS.GREASE_STROKE_ANIMATION.PRESS_DURATION_MS/2)
assert(poses[4].r[3]>0 and poses[5].t[2]>0.105977)
H.onUpdate(tool,4*cadence.STROKE_INTERVAL_MS)
near(state.level,1)
near(reservoir.ml,300-0.25*pointCapacity)
assert(not H.applyGreaseServer(tool,vehicle,chain,connection))
assert(not C.canAcceptGrease(vehicle,{chain},"LIZARD"))
assert(H.reloadGreaseServer(tool,bottle,connection))
near(reservoir.ml,300)
near(bottle.ml,200-0.25*pointCapacity)
reservoir.ml=0
local remaining=bottle.ml
assert(H.reloadGreaseServer(tool,bottle,connection))
assert(bottle.isDeleted and reservoir.ml==remaining)
local caps = vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities
caps.header=nil
caps.mechanical=true
state.level=0
assert(H.applyGreaseServer(tool,vehicle,chain,connection))
near(state.level,4/pointCapacity)
caps.mechanical=false
local before=reservoir.ml
assert(not H.applyGreaseServer(tool,vehicle,chain,connection))
near(reservoir.ml,before)
