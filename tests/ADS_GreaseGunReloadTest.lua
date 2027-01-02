dofile("scripts/ADS_Units.lua")
-- Reload presentation follows the existing timed request, without moving
-- resources early; all cancellation paths restore the gun and hide the prop.
-- Run: python tests/run_tests.py ADS_GreaseGunReloadTest.lua
g_currentModName, g_currentModDirectory = "ADS", "/mod/"
g_i18n = { getText = function(_, key) return key end }
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
local key = "spec_ADS.adsHandTools"
local cfg = ADS_Config.HAND_TOOLS.GREASE_RELOAD_ANIMATION
local duration = ADS_Config.HAND_TOOLS.GREASE_RELOAD_DURATION_MS
local poses, rest, requests, sounds = {}, {}, {}, {}
local player = { targeter = { getLastLookRay = function() return 0,0,0,0,0,1 end } }
g_localPlayer = player
g_currentMission = {
    showBlinkingWarning = function() end,
    nodeToObject = {},
    getNodeObject = function() return nil end
}
local activity, bottomHint, bottomContext
ADS_Hud = {
    setHandActivity = function(title, progress) activity = {title=title, progress=progress} end,
    clearHandActivity = function() activity = nil end,
    setHandActionHint = function(text) bottomHint = text end,
    showHandActionContext = function(text) bottomContext = text end
}
ADS_Audio = {
    loadToolSamples = function() return {} end,
    play = function(_, name) sounds[#sounds+1] = name end,
    stop = function() end
}
ADS_HandToolSyncEvent = { send = function(tool, state, target)
    requests[#requests+1] = { tool=tool, state=state, target=target }
end }
ADS_Consumables = { getGreaseTierByFillType = function(index)
    return ({"LIZARD", "ORIGINAL", "PREMIUM"})[index]
end }
I3DUtil = { indexToObject = function(_, name, mappings) return mappings[name] end }
function getRotation(node) return unpack(poses[node].r) end
function getTranslation(node) return unpack(poses[node].t) end
function setRotation(node, x,y,z) poses[node].r = {x,y,z} end
function setTranslation(node, x,y,z) poses[node].t = {x,y,z} end
function setVisibility(node, visible) poses[node].visible = visible end
function getVisibility(node) return poses[node].visible end
local function greaseItem(tier, grams)
    return {
        grams = grams,
        getFillUnitFillLevel = function(self) return self.grams end,
        getFillUnitCapacity = function() return 400 end,
        getFillUnitFillType = function() return tier end
    }
end
local cartridge = greaseItem(3,400)
local looseCartridge = cartridge
local sourceNode = 10000
poses[sourceNode] = {visible=true}
cartridge.components, cartridge.i3dMappings = {}, {visual=sourceNode}
cartridge.rootNode = sourceNode
cartridge.customEnvironment = "ADS"
cartridge.configFileName = "/mod/objects/greaseCartridge/greaseCartridge.xml"
local target = cartridge
local obstructed = false
local nearbySource
CollisionFlag = {DYNAMIC_OBJECT=1, VEHICLE=2, STATIC_OBJECT=4, BUILDING=8, TERRAIN=16, TREE=32}
function getParent() return 0 end
function overlapSphere(_,_,_,radius,callback,receiver,mask)
    assert(radius == 1.5 and mask == 3)
    if nearbySource ~= nil then
        g_currentMission.nodeToObject[3] = nearbySource
        receiver[callback](receiver,3)
        receiver[callback](receiver,3)
    end
end
function raycastAll(_,_,_,_,_,_,_,_, receiver, mask)
    assert(mask == 63)
    if obstructed then receiver:onRaycast(2,0,0,0,0.5) end
    if target ~= nil then
        g_currentMission.nodeToObject[1] = target
        receiver:onRaycast(1,0,0,0,1)
    end
end
dofile("scripts/items/ADS_HandTools.lua")
local M = adsHandTools
local nextNode = 1
local function newTool(oldModel)
    local mappings = {}
    for _, name in ipairs({"pumpPivot", "leverPivot", "followerNode", "reloadCylinder", "reloadCartridge",
        "reloadCartridgeLizard", "reloadCartridgeOriginal", "reloadCartridgePremium"}) do
        if not oldModel or name == "pumpPivot" then
            local node = nextNode; nextNode = nextNode+1
            mappings[name] = node
            local t = name == "reloadCylinder" and {0,0.247,0}
                or name == "followerNode" and {0,0.019,0} or {0,0,0}
            poses[node] = { t={unpack(t)}, r={0,0,0}, visible=false }
            rest[node] = { t={unpack(t)}, r={0,0,0} }
        end
    end
    local gun = greaseItem(2,80)
    local tool = {
        isClient=true, isServer=false, held=true, components={}, i3dMappings=mappings,
        configFileName="/mod/objects/greaseGun/greaseGunHand.xml",
        getNextDirtyFlag=function() return 1 end, raiseActive=function() end,
        getCanisterVehicle=function() return gun end,
        getCarryingPlayer=function() return player end,
        getIsHeld=function(self) return self.held end
    }
    M.onLoad(tool); M.onPostLoad(tool)
    tool[key].isActive, tool[key].actionHintTimer = true, math.huge
    return tool, tool[key], mappings
end
local function near(a,b,why) assert(math.abs(a-b)<1e-8,why) end
local function restored(nodes)
    for _,name in ipairs({"pumpPivot", "leverPivot", "reloadCylinder", "reloadCartridge", "followerNode"}) do
        local n = nodes[name]
        if n ~= nil then
            for i=1,3 do
                near(poses[n].t[i],rest[n].t[i],name.." translation restored")
                near(poses[n].r[i],rest[n].r[i],name.." rotation restored")
            end
        end
    end
    assert(nodes.reloadCartridge == nil or not poses[nodes.reloadCartridge].visible)
    assert(activity == nil)
end
local function begin(tool)
    target = cartridge
    M.onActionCallback(tool,"primary",1)
    M.onActionCallback(tool,"primary",0)
end

local tool,spec,nodes = newTool()
local rendered, labels, colors = {}, 0, {}
Overlay = { new = function(path)
    return {
        setPosition = function() end, setDimension = function() end,
        setColor = function(_, r, g, b) colors[path] = {r, g, b} end,
        setUVs = function() end, render = function() rendered[path] = (rendered[path] or 0) + 1 end
    }
end }
GuiUtils = { getUVs = function(uvs) return uvs end }
g_gui = { getIsGuiVisible = function() return false end }
g_screenAspectRatio = 16 / 9
RenderText = { ALIGN_CENTER=1, ALIGN_LEFT=0 }
InputAction = { ACTIVATE_HANDTOOL=1 }
function getTextWidth() return 0.2 end
function setTextAlignment() end
function setTextColor() end
function renderText() labels = labels + 1 end
local sourceDistance = 1
function getWorldTranslation(node) assert(node == sourceNode); return 0,0,sourceDistance end
function project() return 0.5,0.5,0.5 end
function player:getPosition() return 0,0,0 end
function player:getIsInVehicle() return false end
function player:getHeldHandTool() return tool end
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")
local iconPath = "/mod/images/icons/service/consumables/greaseReload.dds"
local ringPath = "/mod/images/textures/ui/servicePointProgress.dds"
local wavePath = "/mod/images/textures/ui/servicePointRing.dds"
local function drawReload()
    g_time = (g_time or 0) + 201
    rendered, labels = {}, 0
    ADS_ServicePointHud.draw()
    M.onDraw(tool)
    assert(bottomHint == nil and bottomContext == nil and activity == nil, "reload uses only the world marker")
end
spec.actionHintTimer = 0
M.onUpdate(tool,0)
drawReload()
assert(rendered[iconPath] == 1 and rendered[ringPath] == nil, "aim draws the icon before the reload starts")
assert(colors[iconPath][1] < 0.05 and not rendered[wavePath], "focus stops the idle wave and uses dark ink")
nearbySource = cartridge
M.onUpdate(tool,201)
drawReload()
assert(rendered[iconPath] == 1 and labels > 0, "aim takes priority over the proximity marker")
target = nil
sourceDistance = 1.49
M.onUpdate(tool,201)
g_time = 1650 - 201
drawReload()
assert(rendered[iconPath] == 1 and labels == 0 and rendered[ringPath] == nil,
    "a visible cartridge under 1.5 m shows one icon without aim")
assert(rendered[wavePath] == 1 and colors[iconPath][1] > 0.8, "one available cartridge emits a soft wave")
sourceDistance = 1.5
M.onUpdate(tool,201)
drawReload()
assert(rendered[iconPath] == nil, "the proximity distance is strictly less than 1.5 m")
sourceDistance = 1
target = cartridge
obstructed = true
M.onUpdate(tool,201)
drawReload()
assert(rendered[iconPath] == nil, "a solid hit in front of the cartridge hides both marker states")
obstructed = false
nearbySource = nil
do
    local gun = tool:getCanisterVehicle()
    local oldType = gun.getFillUnitFillType
    gun.grams, gun.getFillUnitFillType = 400, cartridge.getFillUnitFillType
    M.onUpdate(tool,201)
    drawReload()
    assert(select(4, M.getGreaseReloadPoint(tool)) and colors[iconPath][2] == 0.46
        and not rendered[wavePath] and not rendered[ringPath], "a full gun shows a quiet blocked marker")
    gun.grams, gun.getFillUnitFillType = 80, oldType
    M.onUpdate(tool,201)
end
begin(tool)
assert(not poses[sourceNode].visible and cartridge.grams==400,"loose source disappears at the start without early consumption")
assert(sounds[#sounds] == "tool.greaseGun.reload")
assert(poses[nodes.reloadCartridgePremium].visible and not poses[nodes.reloadCartridgeLizard].visible
    and not poses[nodes.reloadCartridgeOriginal].visible, "source quality selects the matching label")
M.onUpdate(tool,duration*.10)
assert(poses[nodes.followerNode].t[2]<rest[nodes.followerNode].t[2], "rod retracts first")
near(poses[nodes.reloadCylinder].t[1],0,"barrel stays seated while the rod retracts")
assert(poses[nodes.leverPivot].r[3]>0,"lever swings outward before the barrel starts moving")
M.onUpdate(tool,duration*.25)
assert(poses[nodes.reloadCartridge].visible and #requests==0, "opened barrel exposes a cosmetic cartridge only")
near(poses[nodes.reloadCylinder].t[1],cfg.CYLINDER_OFFSET[1],"barrel clears the head")
near(poses[nodes.leverPivot].r[3],math.rad(cfg.LEVER_OPEN_DEGREES),"lever remains clear while the barrel is open")
M.onUpdate(tool,duration*.09)
near(poses[nodes.reloadCartridge].t[1],0,"cartridge is aligned before insertion")
local above = poses[nodes.reloadCartridge].t[2]
assert(above>.195,"cartridge's lower end initially clears the mouth")
M.onUpdate(tool,duration*.15)
assert(poses[nodes.reloadCartridge].t[2]<above and poses[nodes.reloadCartridge].t[2]>0,
    "cartridge slides along the open barrel axis")
local point, _, _, _, progress = M.getGreaseReloadPoint(tool)
assert(point == cartridge)
near(progress,.59,"reload progress still uses the configured duration")
drawReload()
assert(rendered[iconPath] == 1 and rendered[ringPath] == 3, "reload draws the track, arc and tip around the icon")
M.onUpdate(tool,duration*.20)
assert(not poses[nodes.reloadCartridge].visible and #requests==0, "inserted prop disappears inside the closing tube")
M.onUpdate(tool,duration*.21)
assert(#requests==1 and requests[1].state=="reload" and requests[1].target==cartridge,
    "only completion sends the existing server request")
restored(nodes)
drawReload()
assert(rendered[iconPath] == nil, "completion hides the reload marker while waiting for the server")
M.onUpdate(tool,duration)
assert(#requests==1,"completion cannot send duplicate requests")
assert(not poses[sourceNode].visible,"source stays hidden while waiting for the server")
M.onActionCallback(tool,"primary",1)
assert(not poses[sourceNode].visible,"an already-sent request cannot be cancelled with another click")
M.applyGreaseReloadResult(tool,true)
M.onUpdate(tool,100)
assert(not poses[sourceNode].visible,"acceptance alone cannot flash the unchanged source back into view")
cartridge.isDeleted=true
M.onUpdate(tool,100)
cartridge.isDeleted=nil
poses[sourceNode].visible=true -- replace the consumed fixture for subsequent cases

-- Clicking again, looking away, unequipping, source deletion and deleting
-- the proxy all restore a partially disassembled gun without a reload request.
for _,reason in ipairs({"click", "lookAway", "heldEnd", "sourceDeleted", "delete"}) do
    local t,s,n = newTool()
    begin(t); M.onUpdate(t,duration*.5)
    if reason=="click" then M.onActionCallback(t,"primary",1)
    elseif reason=="lookAway" then target=nil; M.onUpdate(t,201)
    elseif reason=="heldEnd" then M.onHeldEnd(t)
    elseif reason=="sourceDeleted" then cartridge.isDeleted=true; M.onUpdate(t,1); cartridge.isDeleted=nil
    else M.onDelete(t) end
    restored(n)
    assert(#requests==1,reason.." must not consume a cartridge")
    if reason~="sourceDeleted" then assert(poses[sourceNode].visible,reason.." restores the loose source") end
    poses[sourceNode].visible=true -- a deleted fixture has no real node to restore
end

local refused,_,refusedNodes = newTool(); begin(refused); M.onUpdate(refused,duration)
assert(not poses[sourceNode].visible)
M.applyGreaseReloadResult(refused,false)
assert(poses[sourceNode].visible and cartridge.grams==400,"server refusal restores the source without altering fill")
restored(refusedNodes)
requests = {requests[1]}

-- Pose sampling depends on elapsed time, not the frame count.
local slow,_,slowNodes = newTool(); begin(slow); M.onUpdate(slow,duration*.55)
local expected = poses[slowNodes.reloadCartridge].t[2]
M.onActionCallback(slow,"primary",1)
local fast,_,fastNodes = newTool(); begin(fast)
for i=1,55 do M.onUpdate(fast,duration*.01) end
near(poses[fastNodes.reloadCartridge].t[2],expected,"reload is independent of FPS")
M.onActionCallback(fast,"primary",1)

-- Host completion still calls the authoritative handler; a refusal also
-- leaves the visual gun fully assembled. Old models retain timed reloads.
local host,_,hostNodes = newTool(); host.isServer=true
local hostRequests=0
host.reloadGreaseServer=function(_,source) assert(source==cartridge); hostRequests=hostRequests+1; return false end
begin(host); M.onUpdate(host,duration*2)
assert(hostRequests==1 and #requests==1)
restored(hostNodes)
local old,_,oldNodes = newTool(true); begin(old); M.onUpdate(old,duration)
assert(#requests==2)
M.applyGreaseReloadResult(old,false)
restored(oldNodes)

-- Use the actual box renderer: only the reserved tube and its caps vanish.
math.clamp=function(v,a,b) return math.max(a,math.min(v,b)) end
VehiclePropertyState={SHOP_CONFIG=1}
dofile("scripts/items/ADS_GreaseBox.lua")
local box=greaseItem(3,1200)
box.customEnvironment = "ADS"
box.configFileName = "/mod/objects/greaseCartridge/greaseCartridgeBox.xml"
box.rootNode = sourceNode
local boxSpec={gramsPerCartridge=400,slotCount=3,groups={},caps={}}
box["spec_ADS.adsGreaseBox"],box.spec_fillUnit=boxSpec,{fillUnits={{}}}
local function visualNode()
    nextNode=nextNode+1; poses[nextNode]={visible=true}; return nextNode
end
for _,tier in ipairs({"LIZARD","ORIGINAL","PREMIUM"}) do
    boxSpec.groups[#boxSpec.groups+1]={tier=tier,node=visualNode(),slots={visualNode(),visualNode(),visualNode()}}
end
boxSpec.caps={visualNode(),visualNode(),visualNode()}
local slots=boxSpec.groups[3].slots
ADS_GreaseBox.updateCartridges(box)
cartridge=box
local boxed,boxedSpec,boxedNodes=newTool()
target = box
boxedSpec.actionHintTimer = 0
M.onUpdate(boxed,0)
local aimedBox, _, _, _, _, _, _, reading = M.getGreaseReloadPoint(boxed)
assert(aimedBox == box and reading.summary == "ads_reload_cartridge_stock" and reading.greaseTier == "PREMIUM"
    and reading.amount == "400 ads_unit_gram_short",
    "a box supplies the same reload point and shows how many cartridges remain")
begin(boxed)
assert(poses[slots[2]].visible and not poses[slots[3]].visible and not poses[boxSpec.caps[3]].visible)
assert(ADS_GreaseBox.getCartridgeCount(box)==3 and box.grams==1200,"preview never alters the authoritative count")
ADS_GreaseBox.updateCartridges(box)
assert(not poses[slots[3]].visible,"an intervening fill refresh preserves the preview")
M.onActionCallback(boxed,"primary",1)
assert(poses[slots[3]].visible and poses[boxSpec.caps[3]].visible,"cancelling restores the slot and both caps")
begin(boxed); M.onUpdate(boxed,duration)
box.grams=800
ADS_GreaseBox.updateCartridges(box)
assert(poses[slots[2]].visible and not poses[slots[3]].visible,"fill update arriving first must not hide a second cartridge")
M.applyGreaseReloadResult(boxed,true); M.onUpdate(boxed,1)
assert(poses[slots[2]].visible and not poses[slots[3]].visible and boxSpec.reloadPreviewSlot==nil)
restored(boxedNodes)
begin(boxed); M.onUpdate(boxed,duration)
M.applyGreaseReloadResult(boxed,false)
assert(poses[slots[2]].visible and poses[boxSpec.caps[2]].visible,"refused box reload restores the reserved slot")
cartridge=looseCartridge

-- The physical gun's shop color follows the split barrel without painting
-- over the replacement cartridge or its unpainted inner sleeve.
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_CanisterHandTool.lua")
local H = adsCanisterHandTool
local body = {material="default",children={
    {material="default",children={}},
    {material="metal",children={}},
    {children={{material="premiumLabel",children={}}}}
}}
getMaterial = function(n) return n.material end
setMaterial = function(n,m) n.material=m end
ClassIds = {SHAPE=1}
getHasClassId = function(n) return n.material~=nil end
getNumOfChildren = function(n) return #n.children end
getChildAt = function(n,i) return n.children[i+1] end
local proxy = {
    isClient=true,components={},i3dMappings={body=body},
    specializationNames={"ADS.adsHandTools"},getNextDirtyFlag=function() return 1 end
}
H.onLoad(proxy)
local physical = {components={},i3dMappings={body={material="red"}}}
H.setCanisterVehicle(proxy,physical)
assert(body.material=="red" and body.children[1].material=="red")
assert(body.children[2].material=="metal" and body.children[3].children[1].material=="premiumLabel")
physical.i3dMappings.body.material="blue"
H.setCanisterVehicle(proxy,physical)
assert(body.material=="blue" and body.children[1].material=="blue", "repeated color updates preserve split parts")
assert(body.children[2].material=="metal" and body.children[3].children[1].material=="premiumLabel")

-- Feedback keeps the existing object/string/object wire format and is sent
-- only to the owner after the authoritative handler accepts or refuses.
Class=function(class) return {__index=class} end
Event={new=function(mt) return setmetatable({},mt) end}
InitEventClass=function() end
dofile("scripts/events/ADS_HandToolSyncEvent.lua")
local replies,serverCalls={},0
local ownerConnection={getIsServer=function() return false end,
    sendEvent=function(_,event) replies[#replies+1]=event end}
local strangerConnection={getIsServer=function() return false end}
g_currentMission.connectionsToPlayer={[ownerConnection]=player,[strangerConnection]={}}
local accepted=true
local networkTool={
    [key]={toolKind="greaseGun"},getIsSynchronized=function() return true end,
    getCarryingPlayer=function() return player end,
    reloadGreaseServer=function(_,source,connection)
        assert(source==cartridge and connection==ownerConnection); serverCalls=serverCalls+1; return accepted
    end
}
ADS_HandToolSyncEvent.new(networkTool,"reload",cartridge):run(strangerConnection)
assert(serverCalls==0 and #replies==0,"another player's request cannot reserve or consume a cartridge")
for _,result in ipairs({true,false}) do
    accepted=result
    ADS_HandToolSyncEvent.new(networkTool,"reload",cartridge):run(ownerConnection)
    local reply=replies[#replies]
    assert(reply.state==(result and "reloadAccepted" or "reloadRejected") and reply.targetVehicle==nil,
        "feedback must not refer to a cartridge that the server may have deleted")
    local tokens,cursor={},0
    NetworkUtil={
        writeNodeObject=function(_,value) tokens[#tokens+1]={"object",value} end,
        readNodeObject=function() cursor=cursor+1; assert(tokens[cursor][1]=="object"); return tokens[cursor][2] end
    }
    streamWriteString=function(_,value) tokens[#tokens+1]={"string",value} end
    streamReadString=function() cursor=cursor+1; assert(tokens[cursor][1]=="string"); return tokens[cursor][2] end
    local delivered
    networkTool.applyGreaseReloadResult=function(_,value) delivered=value end
    reply:writeStream(1,nil)
    ADS_HandToolSyncEvent.emptyNew():readStream(1,{getIsServer=function() return true end})
    assert(cursor==3 and cursor==#tokens and delivered==result,"reload feedback stream stays symmetrical")
    ADS_HandToolSyncEvent.new(networkTool,reply.state):run(ownerConnection)
    assert(#replies==serverCalls,"clients cannot submit server feedback as another reload request")
end
print("ADS_GreaseGunReloadTest: PASS")
