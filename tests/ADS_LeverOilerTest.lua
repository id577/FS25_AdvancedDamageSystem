dofile("scripts/ADS_Units.lua")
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
AdvancedDamageSystem = {getVehicleCapability = function() return false end,
    sanitizeNumber = function(v, fallback, low) return math.max(tonumber(v) or fallback, low) end}
ADS_Headers = {getCombine = function(header) return header.combine end}
ADS_ServicePoints = {canAccess = function() return true end, isLubricationPointWithinReach = function() return true end}
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
dofile("scripts/core/ADS_ImplementState.lua")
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
local material = ADS_ServiceMaterial
local logged = 0
ADS_Maintenance = {PROCEDURE_TYPES = {LUBRICATE = "lubricate"},
    recordManualService = function(target, procedure, point, tier, price, liters)
        assert(target == vehicle and procedure == "lubricate" and point == chain and liters == nil)
        logged = logged + price
    end}
local function container(name, capacity, amount)
    return {
        capacity = capacity, ml = amount, oil = 11, rootNode = 1, customEnvironment = "ADS",
        isServer = true, raiseDirtyFlags = function() end,
        ["spec_ADS.adsServiceMaterial"] = {remainingCost = name == "chainOil" and 8 or 0},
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
local deniedItem, warning
g_currentMission = {connectionsToPlayer={[connection]=player}, showBlinkingWarning=function(_,text) warning=text end,
    nodeToObject={[1]=bottle}, accessHandler={canPlayerAccess=function(_,object,who)
        assert(who==player)
        return allowed and object~=deniedItem
    end}}
function overlapSphere(_,_,_,_,_,receiver) receiver:onOverlap(1) end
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
poses[8] = nil -- Created only when the refill animation clones the bottle.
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
-- A denied target stays visible with a reason. No animation, charge or
-- transfer starts, even if permission changed since the last HUD refresh.
local function deniedRefill(hand, object, reason)
    warning, deniedItem = nil, object
    hand[key].actionHintTimer=0
    H.onUpdate(hand,0)
    local aimed,_,notice,blocked,progress=H.getGreaseReloadPoint(hand)
    assert(aimed==target and notice==reason and blocked and progress==nil)
    H.onActionCallback(hand,nil,1)
    H.onActionCallback(hand,nil,0)
    assert(warning==reason and select(5,H.getGreaseReloadPoint(hand))==nil)
    local accepted,refusal=H.reloadGreaseServer(hand,target,connection)
    assert(not accepted and refusal==reason)
    deniedItem, warning = nil, nil
end
deniedRefill(tool,bottle,"ads_oiler_no_bottle_access")
assert(poses[7].visible and not poses[8] and poses[9].visible and poses[3].t[2]==0)
near(bottle.ml,500)
near(reservoir.ml,0)
near(material.getCost(bottle),8)
spec.actionHintTimer=0
H.onUpdate(tool,0)
assert(not select(4,H.getGreaseReloadPoint(tool)))
deniedItem=bottle
H.onActionCallback(tool,nil,1)
assert(warning=="ads_oiler_no_bottle_access" and poses[7].visible and not poses[8])
H.onActionCallback(tool,nil,0)
deniedItem,warning=nil,nil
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
do
    local kind, ml, capacity = H.getHeldSupply(tool)
    assert(kind == "oiler" and ml == 300 and capacity == 300)
end
near(material.getCost(bottle),3.2)
near(material.getCost(reservoir),4.8)
near(logged,0)
assert(not H.reloadGreaseServer(tool, bottle, connection))
assert(not H.applyGreaseServer(tool, vehicle, "implementBearingLubrication", connection))
local greaseGun = {isServer=true, [key]={toolKind="greaseGun"}, getCarryingPlayer=tool.getCarryingPlayer,
    getCanisterVehicle=function() return container("greaseGunItem",400,400) end}
assert(not H.applyGreaseServer(greaseGun,vehicle,chain,connection))
assert(not H.reloadGreaseServer(greaseGun,bottle,connection))
assert(C.addGrease(vehicle,{chain},10,"PREMIUM")==0 and state.level==0.75)
target=nil
local denied = 0
ADS_ServicePointHud={getGreaseTarget=function() return vehicle,chain end, playDenied=function() denied=denied+1 end}
-- A stationary cutter with no crop flow still runs. Reject both the local
-- action and a direct remote request before touching the reservoir.
vehicle.combine = {getIsMotorStarted=function() return true end}
vehicle.getIsTurnedOn = function(self) return self.driveOn end
vehicle.driveOn = true
spec.actionHintTimer=math.huge
H.onActionCallback(tool,nil,1)
assert(denied==1 and spec.greaseUse==nil and spec.serverGreaseUse==nil)
assert(not H.setGreaseGunActiveServer(tool,true,vehicle,chain,connection))
assert(not H.applyGreaseServer(tool,vehicle,chain,connection))
near(reservoir.ml,300)
near(logged,0)
near(material.getCost(reservoir),4.8)
near(state.level,0.75)
H.onActionCallback(tool,nil,0)
vehicle.driveOn = false
H.onActionCallback(tool,nil,1)
local cadence=ADS_Config.HAND_TOOLS.GREASE_USE
H.onUpdate(tool,cadence.CONNECT_MS-1)
near(reservoir.ml,300)
H.onUpdate(tool,1)
near(reservoir.ml,296)
near(state.level,0.75+4/pointCapacity)
H.onUpdate(tool,ADS_Config.HAND_TOOLS.GREASE_STROKE_ANIMATION.PRESS_DURATION_MS/2)
assert(poses[4].r[3]>0 and poses[5].t[2]>0.105977)
-- Restarting between strokes ends the session without a second dose.
vehicle.driveOn = true
H.onUpdate(tool,cadence.STROKE_INTERVAL_MS)
assert(spec.serverGreaseUse==nil)
near(logged,4*8/500)
near(material.getCost(reservoir),296*8/500)
near(reservoir.ml,296)
near(state.level,0.75+4/pointCapacity)
H.onActionCallback(tool,nil,0)
vehicle.driveOn = false
H.onActionCallback(tool,nil,1)
H.onUpdate(tool,cadence.CONNECT_MS+4*cadence.STROKE_INTERVAL_MS)
near(state.level,1)
near(reservoir.ml,300-0.25*pointCapacity)
near(logged,0.25*pointCapacity*8/500)
near(material.getCost(reservoir)+material.getCost(bottle)+logged,8)
assert(not H.applyGreaseServer(tool,vehicle,chain,connection))
assert(not C.canAcceptGrease(vehicle,{chain},"LIZARD"))
assert(H.reloadGreaseServer(tool,bottle,connection))
near(reservoir.ml,300)
near(bottle.ml,200-0.25*pointCapacity)
-- Discard the oil in this fixture before draining the last bottle.
material.consumeCost(reservoir,reservoir.ml,reservoir.ml)
reservoir.ml=0
local remaining=bottle.ml
assert(H.reloadGreaseServer(tool,bottle,connection))
assert(bottle.isDeleted and reservoir.ml==remaining)
near(material.getCost(reservoir),remaining*8/500)
near(material.getCost(bottle),0)
local caps = vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities
caps.header=nil
caps.seeding={meterDrive="mechanical"}
local operating = {hasWorkContact=true, sowingAreaActive=true, speedRatio=0.5}
vehicle.spec_AdvancedDamageSystemImplement.operatingState = operating
state.level=0
local oilBefore = reservoir.ml
assert(not H.applyGreaseServer(tool,vehicle,chain,connection))
caps.seeding.isFrontHopper = true
operating.hopperMeterActive = true
assert(not H.applyGreaseServer(tool,vehicle,chain,connection))
near(state.level,0)
near(reservoir.ml,oilBefore)
operating.hopperMeterActive = false
assert(not ADS_ImplementState.isChainDriveActive(vehicle))
caps.seeding.isFrontHopper = false
operating.speedRatio = 0
assert(H.applyGreaseServer(tool,vehicle,chain,connection))
near(state.level,4/pointCapacity)
-- Top off the reservoir with discounted oil. Only the last 1.5 ml
-- accepted at the point carries cost, even though the pump took 4 ml.
local discounted = container("chainOil",500,500)
material.setCost(discounted,7.2)
local mixed = material.getCost(reservoir)+(300-reservoir.ml)*7.2/500
assert(H.reloadGreaseServer(tool,discounted,connection))
near(material.getCost(reservoir),mixed)
local priorCost = logged
state.level=1-1.5/pointCapacity
assert(H.applyGreaseServer(tool,vehicle,chain,connection))
near(state.level,1)
near(reservoir.ml,298.5)
near(logged-priorCost,mixed*1.5/300)
near(material.getCost(reservoir),mixed*298.5/300)
state.level=0
caps.seeding.meterDrive="electric"
local before=reservoir.ml
assert(not H.applyGreaseServer(tool,vehicle,chain,connection))
near(reservoir.ml,before)

-- The other direction uses the same timed pose, with the loose oiler as
-- the ray target. Its held bottle must never behave like a grease gun.
local loose = container("leverOiler", 300, 0)
local held = container("chainOil", 500, 500)
loose.i3dMappings.visual = 10
poses[10], poses[11] = {visible=true}, {visible=true}
local grip = {vehicle=held}
local proxy = {isServer=true, isClient=true, configFileName="/mod/objects/chainService/chainOilHand.xml",
    getCanisterVehicle=function() return held end, getCarryingPlayer=tool.getCarryingPlayer,
    getIsHeld=function() return true end, raiseActive=function() end, getNextDirtyFlag=tool.getNextDirtyFlag,
    [ADS_Canisters.HAND_TOOL_SPEC_NAME]=grip, adsCarryVisual=11, components={}, i3dMappings={carryGrip=1},
    reloadGreaseServer=H.reloadGreaseServer, applyGreaseReloadResult=H.applyGreaseReloadResult,
    getIsSynchronized=function() return true end}
H.onLoad(proxy)
H.onPostLoad(proxy)
H.onHeldStart(proxy)
assert(not H.isGreaseGun(proxy) and not H.isLeverOiler(proxy))
caps.seeding.meterDrive="mechanical"
assert(not H.applyGreaseServer(proxy,vehicle,chain,connection))
assert(not proxy:reloadGreaseServer(held,connection))
assert(not proxy:reloadGreaseServer(container("chainOilBox10",5000,5000),connection))
assert(not proxy:reloadGreaseServer(loose,{}))
allowed=false
assert(not proxy:reloadGreaseServer(loose,connection))
allowed, distance=true,10
assert(not proxy:reloadGreaseServer(loose,connection))
distance=1
grip.isReleased=true
assert(not proxy:reloadGreaseServer(loose,connection))
grip.isReleased=false
held.oil=12
assert(not proxy:reloadGreaseServer(loose,connection))
held.oil=11
target=loose
g_currentMission.nodeToObject[1]=loose
function createTransformGroup() poses[12]={}; return 12 end
function clone(n)
    assert(n==7 or n==10)
    local id = n==7 and 8 or 13
    poses[id]={}
    return id
end
function link(parent, child)
    assert((parent==1 and child==12) or (parent==12 and child==13) or (parent==13 and child==8))
end
function delete(n)
    assert(n==8 or n==12)
    if n==12 then poses[13]=nil end
    poses[n]=nil
end
local function startPour()
    proxy[key].actionHintTimer=0
    H.onUpdate(proxy,0)
    local item,title,detail,blocked,_,_,oil,reading=H.getGreaseReloadPoint(proxy)
    assert(item==loose and title=="ads_oiler_refill" and not blocked and oil)
    assert(detail=="ads_filltype_chain_oil" and reading.gauge and reading.level==loose.ml/loose.capacity,
        "holding a bottle shows the actual level in the target oiler")
    H.onActionCallback(proxy,nil,1)
    H.onActionCallback(proxy,nil,0)
    H.onUpdate(proxy,duration/2)
    assert(not poses[10].visible and not poses[11].visible and poses[13].visible)
    assert(poses[8].visible and poses[3].t[2]>0 and not poses[9].visible)
end
local function restored()
    assert(poses[10].visible and poses[11].visible and not poses[8] and not poses[12] and not poses[13])
end
deniedRefill(proxy,loose,"ads_oiler_no_oiler_access")
deniedRefill(proxy,held,"ads_oiler_no_bottle_access")
restored()
startPour()
deniedItem=held
H.onUpdate(proxy,duration/2)
restored()
assert(warning=="ads_oiler_no_bottle_access")
deniedItem,warning=nil,nil
startPour()
target=nil
H.onUpdate(proxy,duration/2)
restored()
near(held.ml,500)
near(loose.ml,0)
target=loose
startPour()
H.onUpdate(proxy,duration/2)
restored()
near(held.ml,200)
near(loose.ml,300)
near(material.getCost(held),3.2)
near(material.getCost(loose),4.8)
assert(not grip.isReleased and not held.isDeleted)
H.onUpdate(proxy,0)
assert(select(4,H.getGreaseReloadPoint(proxy)) and not proxy:reloadGreaseServer(loose,connection))
g_currentMission.addExtraPrintText=function() error("duplicate native level line") end
H.onDraw(proxy)
local kind, ml, capacity = H.getHeldSupply(proxy)
assert(kind == "chainOil" and ml == 200 and capacity == 500)
g_currentMission.addExtraPrintText = nil

-- The owner sends one existing reload event, the server rechecks the
-- remaining room at completion and only the owner gets the result.
Class=function(class) return {__index=class} end
Event={new=function(mt) return setmetatable({},mt) end}
InitEventClass=function() end
dofile("scripts/events/ADS_HandToolSyncEvent.lua")
local request, reply
connection.getIsServer=function() return false end
connection.sendEvent=function(_,event) assert(not reply); reply=event end
local server={getIsServer=function() return true end,sendEvent=function(_,event) assert(not request); request=event end}
g_client={getServerConnection=function() return server end}

-- A remote owner can have an idle estimate while the server sees the
-- mechanical drive running. One detach also explains the refusal to the owner.
local response
g_server={broadcastEvent=function(_,event) assert(not response); response=event end}
tool.getIsSynchronized=proxy.getIsSynchronized
tool.setGreaseGunActiveServer=H.setGreaseGunActiveServer
tool.applyGreaseUseState=H.applyGreaseUseState
operating.speedRatio=0.5
local levelBefore, mlBefore=state.level, reservoir.ml
ADS_HandToolSyncEvent.new(tool,"greaseStart:"..chain,vehicle):run(connection)
assert(response and response.state=="oilerDriveActive" and spec.serverGreaseUse==nil)
near(state.level,levelBefore)
near(reservoir.ml,mlBefore)
g_server=nil
tool.isServer=false
dofile("scripts/ADS_Utils.lua")
warning=nil
g_localPlayer={}
response:run(server)
assert(warning==nil)
g_localPlayer=player
tool:applyGreaseUseState(true,vehicle)
response:run(server)
assert(warning=="ads_oiler_stop_drive" and spec.greaseUse.phase=="detaching")
operating.speedRatio=0
proxy.isServer=false
loose.ml=25
-- When only the server has seen an access change, the same owner reply
-- carries the refusal and the client restores both objects.
startPour()
H.onUpdate(proxy,duration/2)
proxy.isServer=true
deniedItem,warning=loose,nil
request:run(connection)
assert(reply and not reply.targetVehicle)
proxy.isServer=false
reply:run(server)
restored()
assert(warning=="ads_oiler_no_oiler_access")
near(held.ml,200)
near(loose.ml,25)
request,reply,deniedItem,warning=nil,nil,nil,nil
startPour()
H.onUpdate(proxy,duration/2)
assert(request and request.state=="reload" and request.targetVehicle==loose)
near(held.ml,200)
near(loose.ml,25)
loose.ml=260
proxy.isServer=true
request:run(connection)
assert(reply.state=="reloadAccepted" and not reply.targetVehicle)
near(held.ml,160)
near(loose.ml,300)
proxy.isServer=false
reply:run(server)
H.onUpdate(proxy,1)
restored()

-- Last partial bottle ends its proxy, never the oiler. The owner can
-- lose the grip between receiving the reply and the next update.
request,reply=nil,nil
loose.ml=0
g_server={}
local pending
function g_currentMission:addUpdateable(runner) pending=runner end
function proxy:delete() self.isDeleted=true end
startPour()
H.onUpdate(proxy,duration/2)
proxy.isServer=true
request:run(connection)
assert(held.isDeleted and not proxy.isDeleted and grip.isReleased)
proxy.isServer=false
reply:run(server)
function g_currentMission:showBlinkingWarning(text) assert(text~="ads_oiler_cancelled") end
H.onHeldEnd(proxy)
pending:update(1)
restored()
assert(held.isDeleted and proxy.isDeleted and grip.isReleased)
near(loose.ml,160)
assert(not loose.isDeleted)
