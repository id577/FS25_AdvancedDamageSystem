-- One case with four physical tools and three persistent grease-gun slots.
g_currentModName, g_currentModDirectory = "ADS_TEST", "mods/ADS_TEST/"
HandToolHands = {onDraw = function(hands) hands.spec_hands.crosshair:render() end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/items/ADS_ToolCase.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")
-- The game clears these globals once mod loading is over.
g_currentModName, g_currentModDirectory = nil, nil
local M = ADS_ToolCase
local hud = ADS_ServicePointHud
local cfg = ADS_Config.HAND_TOOLS.TOOL_CASE
local key = "spec_ADS_TEST.adsToolCase"
local pose = {}
I3DUtil = {indexToObject = function(_, name, mappings) return mappings[name] end}
getWorldTranslation = function() return 0, 0, 0 end
worldToLocal = function() return 0, 0, 0 end
getTranslation = function() return 0, 0, 0 end
setTranslation = function(node, _, _, z) pose[node] = z end
setRotation = function(node, x) pose[node] = x end
ADS_Workshop = {canUseServiceTools = function(_, player) return not player.denied end}
ADS_ObjectStorage = {getSavegame = function(_, savegame) return savegame end}
g_i18n = {getText = function(_, text)
    local labels = {
        ads_tool_case_return = "Return: %s",
        ads_tool_case_gun_slot = "Grease gun %d",
        ads_tool_case_empty_slot = "Empty slot %d",
        ads_activity_source_grams = "%d g",
        ads_grease_type_short_premium = "Bearing"
    }
    return labels[text] or text
end}
g_gui = {getIsGuiVisible = function() return false end}
g_cameraManager = {getActiveCamera = function() return 9 end}
g_screenAspectRatio, g_time = 2, 0
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
local sx, sy, occluded = 0.5, 0.5, false
local takeSounds, returnSounds, lidSounds = 0, 0, {}
local menuSounds = {}
ADS_Audio = {
    loadToolSamples = function(owner) assert(owner.adsAudioToolKind == "toolCase") end,
    releaseToolSamples = function() end,
    play = function(_, id) lidSounds[#lidSounds + 1] = id end,
    play2D = function(id)
        if id:sub(1, 10) == "ui.radial." then
            menuSounds[id] = (menuSounds[id] or 0) + 1
            return
        end
        if id == "ui.toolCase.take" then
            takeSounds = takeSounds + 1
        else
            assert(id == "ui.toolCase.return")
            returnSounds = returnSounds + 1
        end
    end
}
local renderedSector, renderedReturn, lastDraw
local crosshairDraws = 0
Overlay = {new = function(filename)
    return {
        setUVs = function(self, uv) self.uv = uv end,
        setDimension = function(self, _, height) self.height = height end,
        setPosition = function() end,
        setColor = function() end,
        setRotation = function() end,
        render = function(self)
            lastDraw = filename
            if filename:find("servicePointWheel.dds", 1, true) then renderedSector = self.height end
            if filename:find("toolCase.dds", 1, true) and self.uv[1] == 128 and self.uv[2] == 128 then
                renderedReturn = true
            end
        end
    }
end}
GuiUtils = {getUVs = function(uv) return uv end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0}
getTextWidth = function() return 0.1 end
setTextAlignment, setTextColor, renderText = function() end, function() end, function() end
project = function() return sx, sy, 0.5 end
getWorldTranslation = function(node) return node, 0, 0 end
getParent = function() return 0 end
raycastAll = function(_, _, _, _, _, _, _, method, probe)
    if occluded then probe[method](probe, 42) end
end

local player = {
    rootNode = 7,
    isOwner = true,
    isControlled = true,
    camera = {isFirstPerson = true},
    getIsInVehicle = function(self) return self.seated end,
    getAreHandsHoldingObject = function() return false end,
    getHeldHandTool = function(self) return self.held end,
    getCanPickupHandTool = function() return true end,
    setCurrentHandTool = function(self, tool) self.held = tool end
}
player.hands = {
    getCarryingPlayer = function() return player end,
    spec_hands = {crosshair = {render = function()
        lastDraw = "crosshair"
        crosshairDraws = crosshairDraws + 1
    end}}
}
g_localPlayer = player
local case = {
    [key] = {}, components = {}, rootNode = 8, isServer = true, isClient = true, isAddedToPhysics = true,
    i3dMappings = {lidPivot = 1, drawerPivot = 2, latchPivotL = 3, latchPivotR = 4, interactionPoint = 5, lowerDrawerPivot = 6},
    raiseActive = function() end, getNextDirtyFlag = function() return 16 end,
    raiseDirtyFlags = function(self, flag) assert(flag == 16); self.dirty = true end,
    getOwnerFarmId = function() return 1 end,
    xmlFile = {getValue = function(_, _, default) return default end}
}
local aimedNode, lookAction
local otherHands = {spec_hands = {}}
PlayerInputComponent = {}
player.targeter = {getClosestTargetedNodeFromType = function(_, targetType)
    assert(targetType == PlayerInputComponent)
    return aimedNode
end}
entityExists = function(node) return node == case.rootNode end
g_server = {}
g_currentMission = {
    hud = {isVisible = true},
    playerSystem = {getPlayerCount = function() return 1 end,
        getPlayerByIndex = function() return {hands = otherHands} end},
    getNodeObject = function(_, node) return node == case.rootNode and case or nil end,
    activatableObjectsSystem = {
        addActivatable = function(_, action)
            assert(action.activateText ~= nil, "FS25 rejects actions without text at registration")
            lookAction = action
        end,
        removeActivatable = function(_, action)
            assert(lookAction == action)
            lookAction = nil
        end
    }
}
local slots, proxies = {}, {}
for slot, name in ipairs({"adsImpactWrench", "adsRatchet", "adsFilterPliers", "adsBatteryTesterHand"}) do
    local item = {slot = slot, getOwnerFarmId = function() return 1 end}
    slots[slot] = item
    proxies[slot] = {typeName = "ADS_TEST." .. name, getCanisterVehicle = function() return item end}
end
ADS_Canisters = {getCaseToolSlot = function(item) return item.slot end}
ADS_VehicleToolBox = {
    ACTION_STORE = 0,
    BATTERY_TESTER_ICON = "tester.dds",
    getHeldItem = function() end,
    getSlots = function(target) return target == case and slots or {} end,
    requestServer = function(target, owner, action)
        assert(target == case and owner == player)
        if action == 0 then
            if owner.held == nil then return false end
            local item = owner.held:getCanisterVehicle()
            if slots[item.slot] ~= nil then return false end
            slots[item.slot], owner.held = item, nil
        else
            if slots[action] == nil or owner.held ~= nil then return false end
            slots[action], owner.held = nil, proxies[action]
        end
        return true
    end,
    saveState = function() end,
    loadState = function() end,
    onVehicleDelete = function() end
}
M.onLoad(case)
M.onRegistered(case)
HandToolHands.onDraw(player.hands)
assert(crosshairDraws == 1, "the native crosshair still draws when no service overlay is visible")
local function nativePickup(_, byPlayer) return byPlayer == player end
assert(M.getCanBePickedUp(case, nativePickup, player), "closed case uses the native pickup rules")
assert(not M.getCanBePickedUp(case, nativePickup, {}), "the base permission check still applies")
M.onUpdate(case, 5000)
assert(next(pose) == nil, "approaching a closed case leaves it closed")
assert(not M.requestServer(case, player, 1), "closed case refuses take")
player.denied = true
assert(not M.requestServer(case, player, M.ACTION.TOGGLE), "server enforces farm access")
player.denied = false
assert(not lookAction:getIsActivatable(), "looking away hides the action")
aimedNode = case.rootNode
assert(lookAction:getIsActivatable() and lookAction.activateText == "ads_tool_case_open")
otherHands.spec_hands.heldItemNode = case.rootNode
lookAction:run()
assert(not case[key].open, "the server cannot open a case already being carried")
otherHands.spec_hands.heldItemNode = nil
lookAction:run()
assert(case[key].open and case.dirty, "opening through the native action is synchronized")
assert(not M.getCanBePickedUp(case, nativePickup, player), "pickup is blocked before the first animation step")
assert(M.getMarker(case, player) == nil and not M.requestServer(case, player, 1), "tools wait for the lid to open")
M.onUpdate(case, cfg.OPEN_MS * cfg.DRAWER_START)
assert(pose[1] < 0 and pose[2] == 0 and pose[3] > 0, "latch and lid lead the drawer")
M.onUpdate(case, cfg.OPEN_MS)
assert(#lidSounds == 1 and lidSounds[1] == "tool.toolCase.open", "the lid sounds once at the start of opening")
assert(pose[2] == cfg.DRAWER_TRAVEL and pose[6] == cfg.LOWER_DRAWER_TRAVEL, "drawers reach their open stops")
assert(lookAction:getIsActivatable() and lookAction.activateText == "ads_tool_case_close")
assert(M.getMarker(case, player) == case.i3dMappings.interactionPoint)
sx = 0.55
hud.updateCase(player)
assert(hud.getOpenCase(player) == nil, "aiming at the body does not expand the wheel")
sx = 0.5
hud.updateCase(player)
assert(hud.getOpenCase(player) == case and hud.getCaseChoice(player) == nil, "aiming at the marker expands the wheel")
assert(menuSounds["ui.radial.open"] == 1, "expanding the wheel plays one open sound")
hud.updateCase(player)
assert(menuSounds["ui.radial.open"] == 1, "keeping the wheel open does not repeat its sound")
aimedNode, sy = nil, 0.4
hud.updateCase(player)
assert(hud.getCaseChoice(player) == nil, "a sector cannot be selected before it has appeared")
local wheelDuration = ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
g_time = g_time + wheelDuration
hud.updateCase(player)
assert(hud.getCaseChoice(player) == "ads_impact_wrench_name", "the top slot remains selectable off the case collider")
assert(menuSounds["ui.radial.hover"] == 1, "entering a sector plays one hover sound")
hud.updateCase(player)
assert(menuSounds["ui.radial.hover"] == 1, "remaining over a sector does not repeat hover")
local menuOptions = M.getMenuOptions(case, player)
for degrees = 0, 359 do
    local angle = math.rad(degrees + 0.25)
    sx, sy = 0.5 + math.sin(angle) * 0.1 / g_screenAspectRatio, 0.5 - math.cos(angle) * 0.1
    hud.updateCase(player)
    local index = math.floor(((degrees + 0.25) / (360 / #menuOptions) + 0.5) % #menuOptions) + 1
    local expected = menuOptions[index].enabled and menuOptions[index].text or nil
    assert(hud.getCaseChoice(player) == expected,
        "each case option owns an equal share of the circle without angular dead zones")
end
sx, sy = 0.5, 0.4
hud.updateCase(player)
assert(lookAction:getIsActivatable() and lookAction.activateText == "ads_tool_case_close", "R still closes from a wheel slot")
local beforeWheel = crosshairDraws
HandToolHands.onDraw(player.hands)
assert(crosshairDraws == beforeWheel, "the native hands reticle is deferred while the wheel is visible")
hud.draw()
assert(crosshairDraws == beforeWheel + 1 and lastDraw == "crosshair", "the native reticle draws once, over the wheel")
local fullSector = assert(renderedSector)
hud.selectCaseChoice(player)
assert(player.held == proxies[1] and takeSounds == 1)
assert(hud.getCaseChoice(player) == nil, "taking disables the wheel immediately")
sy = 0.5
g_time = g_time + wheelDuration / 2
hud.updateCase(player)
assert(hud.getCaseChoice(player) == nil, "the return point waits for the reverse animation")
local beforeHeldDraw = crosshairDraws
hud.draw()
assert(renderedSector < fullSector and not renderedReturn, "sectors contract before the return icon appears")
assert(crosshairDraws == beforeHeldDraw + 1 and lastDraw == "crosshair", "a held tool keeps the crosshair over the menu")
g_time = g_time + wheelDuration / 2
hud.updateCase(player)
assert(hud.getCaseChoice(player) == "Return: ads_impact_wrench_name")
renderedSector = nil
hud.draw()
assert(renderedSector == nil and renderedReturn, "the return icon replaces the wheel")
hud.selectCaseChoice(player)
assert(player.held == nil and takeSounds == 1 and returnSounds == 1, "the return point plays its own sound")
assert(menuSounds["ui.radial.equip"] == 1 and menuSounds["ui.radial.select"] == nil,
    "taking plays the equip sound, returning only the case's own sound")
aimedNode = case.rootNode
hud.updateCase(player)
assert(lookAction:getIsActivatable() and lookAction.activateText == "ads_tool_case_close")
g_time, sy = g_time + wheelDuration, 0.4
hud.updateCase(player)
local sentAction
ADS_ToolCaseEvent = {sendRequest = function(target, action) assert(target == case); sentAction = action end}
g_server = nil
hud.selectCaseChoice(player)
assert(sentAction == 1 and takeSounds == 1, "sending a client request alone does not play a sound")
g_server = {}
assert(M.requestServer(case, player, sentAction))
sy = 0.5
hud.updateCase(player)
assert(takeSounds == 2, "a delayed transfer plays the sound once the tool is held")
g_time = g_time + wheelDuration
hud.updateCase(player)
hud.selectCaseChoice(player)
assert(player.held == nil and takeSounds == 2 and returnSounds == 2)
hud.updateCase(player)
occluded, g_time = true, g_time + cfg.MENU_REFRESH_MS
hud.updateCase(player)
assert(hud.getOpenCase(player) == nil, "the wheel disappears if a solid object occludes the marker")
occluded, aimedNode, sy = false, case.rootNode, 0.5
hud.updateCase(player)
g_time = g_time + wheelDuration
hud.updateCase(player)
sx = 0.8
hud.updateCase(player)
assert(hud.getCaseChoice(player) == nil)
g_time = g_time + wheelDuration
hud.updateCase(player)
assert(hud.getOpenCase(player) == nil, "the wheel collapses when the player looks away")
for _, name in ipairs({"adsImpactWrench", "adsRatchet", "adsFilterPliers", "adsGreaseGunHand", "adsBatteryTesterHand",
    "adsCanister", "adsPartHand", "adsCompressorAirBlower", "jumperCables", "adsOilGun", "adsChargerJumperCables"}) do
    local before = crosshairDraws
    player.held = {typeName = "ADS_TEST." .. name}
    hud.draw()
    assert(crosshairDraws == before + 1, name .. " keeps the first-person reticle away from service markers")
end
local afterToolDraw = crosshairDraws
player.held = {typeName = "chainsaw"}
hud.draw()
assert(crosshairDraws == afterToolDraw, "unrelated tools keep their own reticle behavior")
player.held = nil
for _, action in ipairs({1, 2, 3, M.ACTION.TAKE_TESTER}) do
    local slot = action == M.ACTION.TAKE_TESTER and 4 or action
    assert(M.requestServer(case, player, action) and player.held == proxies[slot], "selected item goes in hand")
    assert(not M.requestServer(case, player, slot % 3 + 1), "a second tool cannot replace a held tool")
    assert(M.getReturnChoice(case, player) == M.ACTION.STORE_TOOL)
    assert(M.requestServer(case, player, M.ACTION.STORE_TOOL) and player.held == nil and slots[slot] ~= nil,
        "return puts the same item back in its place")
end
assert(menuOptions[7].action == M.ACTION.TAKE_TESTER, "the seventh menu sector takes the tester")
local gun = {
    configFileName = "objects/greaseGun/greaseGunItem.xml", configurations = {baseColor = 8},
    getOwnerFarmId = function() return 1 end, getFillUnitFillLevel = function() return 125.75 end,
    getFillUnitFillType = function() return 91 end
}
g_fillTypeManager = {
    getFillTypeNameByIndex = function(_, index) assert(index == 91); return "ADS_GREASE_PREMIUM" end,
    getFillTypeIndexByName = function(_, name) assert(name == "ADS_GREASE_PREMIUM"); return 91 end
}
local consumed = 0
ADS_Canisters.consumeStoredGreaseGun = function(p, tool, v)
    assert(p == player and p.held == tool and v == gun)
    p.held = nil
    consumed = consumed + 1
    return true
end
local function holdGun()
    player.held = {getCanisterVehicle = function() return gun end}
end
for _ = 1, 3 do
    holdGun()
    assert(M.getReturnChoice(case, player) == M.ACTION.STORE_GUN)
    assert(M.requestServer(case, player, M.ACTION.STORE_GUN), "store gun")
end
holdGun()
assert(M.getReturnChoice(case, player) == nil, "a full case offers no return marker")
assert(not M.requestServer(case, player, M.ACTION.STORE_GUN) and consumed == 3, "full case leaves fourth gun in hand")
player.held = nil
assert(not M.getCanBeSold(case, function() return true end), "stored tools cannot be sold with the case")
assert(not M.getCanBeReset(case, function() return true end), "stored tools cannot be discarded by a reset")

local values = {}
local xml = {
    setValue = function(_, k, v) values[k] = v end,
    hasProperty = function(_, k) return values[k .. "#grams"] ~= nil end,
    getValue = function(_, k, fallback) return values[k] == nil and fallback or values[k] end
}
M.saveToXMLFile(case, xml, "vehicles.vehicle(0).ADS_TEST.adsToolCase")
M.onLoad(case, {key = "vehicles.vehicle(0)", xmlFile = xml})
for i = 1, 3 do
    local item = case[key].guns[i]
    assert(item.grams == 125.75 and item.color == 8 and item.fillType == "ADS_GREASE_PREMIUM" and item.farmId == 1)
end
assert(not case[key].open, "the case loads closed with its tools")
assert(M.requestServer(case, player, M.ACTION.TOGGLE))
M.onUpdate(case, cfg.OPEN_MS)

local payload = {}
streamWriteBool = function(_, value)
    payload[#payload + 1] = value
    return value
end
streamReadBool = function() return table.remove(payload, 1) end
streamWriteFloat32, streamReadFloat32 = streamWriteBool, streamReadBool
streamWriteString, streamReadString = streamWriteBool, streamReadBool
case[key].guns[2].grams = 0
case[key].guns[3] = nil
M.onWriteStream(case, 0)
local receiver = {isClient = true, isAddedToPhysics = true, rootNode = case.rootNode,
    [key] = {guns = {}, latches = {}, point = case[key].point}}
M.onReadStream(receiver, 0)
assert(#payload == 0 and receiver[key].open and receiver[key].guns[1].grams == 125.75,
    "stream has symmetrical open and slot fields")
local options = M.getMenuOptions(receiver, player)
assert(options[4].enabled and options[4].text == "Grease gun 1 (Bearing, 126 g)")
assert(options[5].enabled and options[5].text == "Grease gun 2 (0 g)")
assert(not options[6].enabled and options[6].text == "Empty slot 3")
local beforeJoin = #lidSounds
M.onUpdate(receiver, 0)
assert(#lidSounds == beforeJoin, "a joining client does not play the sound of an already open case")

localToWorld = function(node, x, y, z)
    assert(node == player.rootNode, "spawn near the requesting player")
    return x, y, z
end
VehiclePropertyState = {OWNED = 1}
VehicleLoadingState = {OK = 1}
ToolType = {UNDEFINED = 0}
local pending
VehicleLoadingData = {new = function()
    local loader = {}
    for _, name in ipairs({"setOwnerFarmId", "setPosition", "setPropertyState"}) do
        loader[name] = function() end
    end
    loader.setFilename = function(_, path)
        assert(path == "mods/ADS_TEST/objects/greaseGun/greaseGunItem.xml", "the loader retains the mod path outside initialization")
    end
    loader.setConfigurations = function(_, config) assert(config.baseColor == 8) end
    loader.load = function(_, callback, target, args)
        pending = function(loaded, state) callback(target, loaded, state, args) end
    end
    return loader
end}
ADS_Canisters.gripServer = function(p, item)
    assert(p == player and item == gun)
    holdGun()
end
gun.addFillUnitFillLevel = function(_, farm, index, grams, fill)
    assert(farm == 1 and index == 1 and grams == 125.75 and fill == 91)
end
assert(M.requestServer(case, player, 4))
assert(not M.requestServer(case, player, 4), "duplicate take is blocked during load")
pending(nil, 0)
assert(case[key].guns[1] ~= nil, "failed load keeps the gun in storage")
assert(M.requestServer(case, player, 4))
pending({gun}, VehicleLoadingState.OK)
assert(case[key].guns[1] == nil and player.held ~= nil, "successful load restores and grips the gun")
receiver.raiseActive = function() end
bit32 = {btest = function(mask, flag) return mask == flag end}
M.onWriteUpdateStream(case, 0, {getIsServer = function() return false end}, case[key].dirtyFlag)
M.onReadUpdateStream(receiver, 0, 0, {getIsServer = function() return true end})
assert(#payload == 0 and receiver[key].guns[1] == nil and receiver[key].guns[2].grams == 0,
    "taking a gun clears the corresponding slot on clients")
assert(lookAction:getIsActivatable() and lookAction.activateText == "ads_tool_case_close")
lookAction:run()
assert(not case[key].open and not M.getCanBePickedUp(case, nativePickup, player), "R closes the case and pickup waits for the animation")
local beforeClose = #lidSounds
M.onUpdate(case, cfg.CLOSE_MS)
assert(pose[1] == 0 and pose[2] == 0 and pose[6] == 0, "lid and drawers return to the closed pose")
assert(#lidSounds == beforeClose + 1 and lidSounds[#lidSounds] == "tool.toolCase.close")
assert(M.getCanBePickedUp(case, nativePickup, player), "pickup returns at the closed stop")
case.i3dMappings.batteryTesterNode = 12
local children = {[20] = 21, [21] = 22, [22] = 23}
getChildAt = function(node, index) assert(index == 0); return assert(children[node]) end
link = function(parent, child) assert(parent == 12 and child == 21) end
delete = function(node) assert(node == 20) end
g_i3DManager = {
    loadSharedI3DFile = function(_, path)
        assert(path == "mods/ADS_TEST/objects/batteryTester/batteryTester.i3d")
        return 20, 24
    end,
    releaseSharedI3DFile = function(_, requestId) assert(requestId == 24) end
}
local painted
ADS_Canisters.copyToolItemPaint = function(item, resolveTarget)
    assert(item == slots[4] and resolveTarget("testerBody") == 23)
    painted = true
end
M.updateToolVisuals(case)
assert(painted, "the lower drawer shows the tester's own selected paint")
M.onDelete(case)
assert(lookAction == nil, "deleting the last case removes the native action")

ConfigurationUtil = {getConfigItemByConfigId = function(_, name, index)
    assert(name == "design2", "contents use a separate configuration category")
    return {saveId = index == 2 and "WITH_TOOLS" or "EMPTY"}
end}
case.configurations = {design2 = 1}
M.onLoad(case)
assert(not case[key].spawnToolSet, "an empty purchase has no tools")
case.configurations.design2 = 2
M.onLoad(case)
assert(case[key].spawnToolSet, "an equipped purchase gets the set")
M.onLoad(case, {key = "vehicles.vehicle(0)", xmlFile = xml})
assert(not case[key].spawnToolSet, "loading a saved case restores its slots without generating more tools")
values["vehicles.vehicle(0).ADS_TEST.adsToolCase#contents"] = nil
M.onLoad(case, {key = "vehicles.vehicle(0)", xmlFile = xml})
assert(case[key].spawnToolSet, "the old built-in set migrates once")

print("ADS_ToolCaseTest: passed")
