dofile("scripts/ADS_Units.lua")
-- Shared case slots, the radial interaction and saved grease guns from older versions.
g_currentModName, g_currentModDirectory = "ADS_TEST", "mods/ADS_TEST/"
HandToolHands = {onDraw = function(hands) hands.spec_hands.crosshair:render() end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("scripts/items/ADS_ToolCase.lua")
dofile("gui/hud/ADS_ServicePointHud.lua")
-- The game clears these globals once mod loading is over.
g_currentModName, g_currentModDirectory = nil, nil
local M = ADS_ToolCase
local isPhysicalTool = ADS_Canisters.isToolItem
local getToolItemIcon = ADS_Canisters.getToolItemIcon
local getHandToolFilenameFor = ADS_Canisters.getHandToolFilenameFor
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
        ads_tool_case_return = "Put into the case (%d/%d)",
        ads_tool_case_gun_slot = "Grease gun %d",
        ads_canister_title = "Canister",
        ads_vehicle_toolbox_take = "Take: %s",
        ads_vehicle_toolbox_empty_slot = "Empty slot %d of %d",
        ads_activity_source_grams = "%s %s", ads_unit_gram_short = "g", unit_literShort = "l",
        ads_grease_type_short_premium = "Bearing"
    }
    return labels[text] or text
end}
g_gui = {getIsGuiVisible = function() return false end}
g_cameraManager = {getActiveCamera = function() return 9 end}
g_screenAspectRatio, g_time = 2, 0
CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
RaycastUtil = {raycastClosest = function() end}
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
drawFilledRect = function() end -- the return button is a pill
setTextAlignment, setTextColor, renderText = function() end, function() end, function() end
project = function() return sx, sy, 0.5 end
getWorldTranslation = function(node) return node, 0, 0 end
getWorldRotation = function() return 0, 0, 0 end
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
    getLookRay = function() return 0, 0, 0, 0, 0, 1 end,
    getAreHandsHoldingObject = function(self) return self.hands.spec_hands.heldItemNode ~= nil end,
    getHeldHandTool = function(self) return self.held end,
    getCanPickupHandTool = function() return true end,
    setCurrentHandTool = function(self, tool) self.held = tool end
}
player.hands = {
    getCarryingPlayer = function() return player end,
    dropHeldItem = function(self) self.spec_hands.heldItemNode = nil end,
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
    getFullName = function() return "Field Service 620" end,
    getOwnerFarmId = function() return 1 end,
    xmlFile = {getValue = function(_, _, default) return default end}
}
local aimedNode, lookAction
local items, proxies = {}, {}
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
    showBlinkingWarning = function() end,
    playerSystem = {getPlayerCount = function() return 1 end,
        getPlayerByIndex = function() return {hands = otherHands} end},
    getNodeObject = function(_, node) return node == case.rootNode and case or items[node - 100] end,
    vehicleSystem = {vehicles = items},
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
local names = {"ads_impact_wrench_name", "Ratchet", "Filter pliers", "Battery tester",
    "Grease gun", "Oil canister", "Spare parts", "Battery", "Jumper cables"}
for index, name in ipairs(names) do
    local item = {uniqueId = tostring(index), rootNode = 100 + index, getFullName = function() return name end,
        getOwnerFarmId = function() return 1 end}
    items[index] = item
    item.proxy = {typeName = "ADS_TEST.adsCanister", getCanisterVehicle = function() return item end}
    proxies[index] = item.proxy
end
local gun, canister, box, battery, cables = items[5], items[6], items[7], items[8], items[9]
items[4].customEnvironment = "ADS_TEST"
items[4].configFileName = "mods/ADS_TEST/objects/batteryTester/batteryTesterItem.xml"
cables.customEnvironment = "ADS_TEST"
cables.configFileName = "mods\\ADS_TEST\\objects\\jumperCables\\jumperCablesItem.xml"
assert(isPhysicalTool(cables), "standalone cables are a physical tool")
assert(getHandToolFilenameFor(cables) == "mods/ADS_TEST/objects/jumperCables/jumperCablesHand.xml")
assert(not isPhysicalTool({customEnvironment = "ADS_TEST",
    configFileName = "mods/ADS_TEST/objects/mobileCharger/chargerJumperCables.xml"}))
gun.configFileName = "objects/greaseGun/greaseGunItem.xml"
gun.getFillUnitFillLevel = function() return 125.75 end
gun.getFillUnitFillType = function() return 91 end
box.part = ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES.S
ADS_SparePartsBox = {
    isBox = function(item) return item == box end, isReserved = function() return false end,
    isLooseFilter = function() return false end, getState = function(item) return item.part end
}
ADS_ConsumablePack = {
    isGrippable = function(item) return item == battery end, isPack = function(item) return item == battery end,
    getPartTargetId = function() return "battery" end,
    getPartState = function() return {targetId = "battery"} end
}
g_fillTypeManager = {
    getFillTypeNameByIndex = function(_, index) assert(index == 91); return "ADS_GREASE_PREMIUM" end,
    getFillTypeIndexByName = function(_, name) assert(name == "ADS_GREASE_PREMIUM"); return 91 end,
    getFillTypeByIndex = function(_, index) return {title = index == 2 and "Diesel" or "Oil"} end
}
g_i18n.formatVolume = function(_, liters) return tostring(liters) .. " L" end
fileExists = function() return true end
ADS_Canisters = {
    CASE_TOOL_ITEMS = {"impact", "ratchet", "pliers"},
    CANISTER_CAPACITY_LITERS = 10,
    TITLE_KEY = "ads_canister_title",
    isDieselCanister = function(item) return item.dieselLiters ~= nil end,
    getCanisterFluid = function(item)
        if item.dieselLiters then return 2, item.dieselLiters, 20, {consumableKey = "diesel", isFuel = true} end
        if item == canister then return 1, 5, 10, {consumableKey = "oil"} end
    end,
    getCaseToolSlot = function(item)
        local index = tonumber(item.uniqueId)
        if index <= 4 then return index end
    end,
    getToolItemIcon = getToolItemIcon,
    isCanisterHandTool = function(tool) return tool.getCanisterVehicle ~= nil end,
    isToolItem = function(item) return item == gun or tonumber(item.uniqueId) <= 4 or isPhysicalTool(item) end,
    isGrippable = function(item) return item ~= box end,
    isParked = function(item) return item.stored end,
    isStored = function(item) return item.stored end,
    parkStoredServer = function(item) item.stored = true; return true end,
    unparkStoredServer = function(item) item.stored = false; return true end,
    storeHeldServer = function(owner, tool, item)
        assert(owner.held == tool and tool == item.proxy)
        item.stored, owner.held = true, nil
        return true
    end,
    canTakeIntoHands = function() return true end,
    gripStoredServer = function(owner, item)
        item.stored, owner.held = false, item.proxy
        return true
    end
}
local storage = ADS_VehicleToolBox
NetworkUtil = {
    getObjectId = function(item) return item.rootNode end,
    getObject = function(id) return g_currentMission:getNodeObject(id) end
}
M.onLoad(case)
for slot = 1, 4 do assert(storage.storeItemServer(case, slot, items[slot])) end
M.onRegistered(case)
HandToolHands.onDraw(player.hands)
assert(crosshairDraws == 1, "the native crosshair still draws when no service overlay is visible")
local function nativePickup(_, byPlayer) return byPlayer == player end
assert(M.getCanBePickedUp(case, nativePickup, player), "closed case uses the native pickup rules")
assert(not M.getCanBePickedUp(case, nativePickup, {}), "the base permission check still applies")
M.onUpdate(case, 5000)
assert(next(pose) == nil, "approaching a closed case leaves it closed")
assert(not M.requestServer(case, player, 1, nil, items[1]), "closed case refuses take")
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
assert(M.getMarker(case, player) == nil and not M.requestServer(case, player, 1, nil, items[1]), "tools wait for the lid to open")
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
assert(hud.getCaseChoice(player) == "Take: ads_impact_wrench_name", "the top slot remains selectable off the case collider")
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
-- The host still sees the first tool, even though the next contents are already on the server.
local function replaceFirst(old, replacement)
    assert(storage.removeStoredItemServer(old, false, {0, 0, 0, 0}))
    assert(storage.storeItemServer(case, 1, replacement))
end
replaceFirst(items[1], cables)
hud.selectCaseChoice(player)
assert(player.held == nil and takeSounds == 0 and storage.getSlotItem(case, 1) == cables,
    "clicking the old sector does not take its new occupant")
hud.updateCase(player)
assert(hud.getCaseChoice(player) == M.getMenuOptions(case, player)[1].text, "refusal refreshes the open wheel immediately")
replaceFirst(cables, items[1])
g_time = g_time + cfg.MENU_REFRESH_MS
hud.updateCase(player)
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
assert(string.find(hud.getCaseChoice(player), "^Put into the case %(%d+/%d+%)$"),
    "the return button names the case slot, not the item")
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
local sentAction, sentItem
ADS_ToolCaseEvent = {sendRequest = function(target, action, item)
    assert(target == case)
    sentAction, sentItem = action, item
end}
local count, ids = storage.getNetworkState(case)
storage.applyNetworkState(case.rootNode, count, ids)
g_server = nil
hud.selectCaseChoice(player)
assert(sentAction == 1 and takeSounds == 1, "sending a client request alone does not play a sound")
g_server = {}
assert(sentItem == items[1] and M.requestServer(case, player, sentAction, nil, sentItem))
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
    "adsCanister", "adsPartHand", "adsCompressorAirBlower", "adsJumperCablesHand", "adsOilGun", "adsChargerJumperCables"}) do
    local before = crosshairDraws
    player.held = {typeName = "ADS_TEST." .. name}
    hud.draw()
    assert(crosshairDraws == before + 1, name .. " keeps the first-person reticle away from service markers")
end
local afterToolDraw = crosshairDraws
player.held = {typeName = "chainsaw"}
hud.draw()
assert(crosshairDraws == afterToolDraw, "unrelated tools keep their own reticle behavior")
local getHeldPourKey = ADS_Canisters.getHeldPourKey
ADS_Canisters.getHeldPourKey = function(tool) return tool.typeName == "OTHER_MOD.oilCan" and "motorOil" or nil end
player.held = {typeName = "OTHER_MOD.oilCan"}
hud.draw()
assert(crosshairDraws == afterToolDraw + 1, "another mod's pouring tool gets the reticle")
ADS_Canisters.getHeldPourKey = getHeldPourKey
player.held = nil
for slot = 1, 4 do
    assert(M.requestServer(case, player, slot, nil, items[slot]) and player.held == proxies[slot], "selected item goes in hand")
    assert(not M.requestServer(case, player, slot % 3 + 1, nil, items[slot % 3 + 1]), "a second tool cannot replace a held tool")
    assert(M.getReturnChoice(case, player) == M.ACTION.STORE)
    assert(M.requestServer(case, player, M.ACTION.STORE) and player.held == nil and storage.getSlots(case)[slot] == items[slot],
        "return puts the original item in the first free slot")
end
assert(#menuOptions == 8 and menuOptions[8].empty, "the case has eight slots")
for slot = 5, 8 do
    local item = items[slot]
    if item == box then
        player.hands.spec_hands.heldItemNode = item.rootNode
        aimedNode, sx, sy = case.rootNode, 0.5, 0.5
        hud.updateCase(player)
        assert(string.find(hud.getCaseChoice(player) or "", "^Put into the case %(%d+/%d+%)$"),
            "a box in the hands activates the case marker")
        hud.selectCaseChoice(player)
    else
        player.held = item.proxy
        assert(M.getReturnChoice(case, player) == M.ACTION.STORE)
        assert(M.requestServer(case, player, M.ACTION.STORE))
    end
    assert(storage.getSlots(case)[slot] == item,
        "the same slots accept guns, canisters, boxes held in the hands and batteries")
end
player.held = proxies[9]
assert(M.getReturnChoice(case, player) == nil, "a full case offers no return marker")
assert(not M.requestServer(case, player, M.ACTION.STORE) and player.held == proxies[9],
    "a full case leaves the ninth item in hand")
player.held = nil
localToWorld = function(node, x, y, z)
    assert(node == player.rootNode, "place the item near the requesting player")
    return x, y, z
end
player.hands.pickUpTarget = function(self, target) self.spec_hands.heldItemNode = target.node end
assert(M.requestServer(case, player, 7, nil, box) and player.hands.spec_hands.heldItemNode == box.rootNode,
    "taking a parts box passes it to the bare hands")
assert(M.requestServer(case, player, M.ACTION.STORE))
count, ids = storage.getNetworkState(case)
storage.applyNetworkState(case.rootNode, count, ids)
g_server = nil
assert(M.getMenuOptions(case, player)[8].label == "Battery", "a client sees the item in slot eight")
g_server = {}
assert(not M.getCanBeSold(case, function() return true end), "stored tools cannot be sold with the case")
assert(not M.getCanBeReset(case, function() return true end), "stored tools cannot be discarded by a reset")

local values = {}
local xml = {
    setValue = function(_, k, v) values[k] = v end,
    hasProperty = function(_, k) return values[k] ~= nil or values[k .. "#slot"] ~= nil end,
    getValue = function(_, k, fallback) return values[k] == nil and fallback or values[k] end
}
local saveKey = "vehicles.vehicle(0).ADS_TEST.adsToolCase"
local savegame = {key = "vehicles.vehicle(0)", xmlFile = xml}
M.saveToXMLFile(case, xml, saveKey)
storage.reset()
M.onLoad(case, savegame)
assert(storage.getFirstEmptySlot(case) == nil, "pending items keep their slots before resolution")
storage.update(0)
for slot = 1, 8 do assert(storage.getSlots(case)[slot] == items[slot]) end
assert(not case[key].open, "the case loads closed with its items")

-- Old saves use four object references and up to three separate gun records.
for index = 4, 7 do
    local path = string.format("%s.toolBox.item(%d)", saveKey, index)
    values[path .. "#slot"], values[path .. "#uniqueId"] = nil, nil
end
for index = 0, 2 do
    local path = string.format("%s.gun(%d)", saveKey, index)
    values[path .. "#grams"], values[path .. "#fillType"] = 125.75, "ADS_GREASE_PREMIUM"
    values[path .. "#color"], values[path .. "#farmId"] = 8, 1
end
storage.reset()
M.onLoad(case, savegame)
storage.update(0)
for i = 1, 3 do
    local item = case[key].guns[i]
    assert(item.grams == 125.75 and item.color == 8 and item.fillType == "ADS_GREASE_PREMIUM" and item.farmId == 1)
end
assert(storage.getFirstEmptySlot(case) == 8, "legacy guns reserve slots 5 to 7")
assert(not storage.storeItemServer(case, 5, items[9]), "no item may overwrite a legacy gun")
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
streamWriteUIntN = function(id, color, bits)
    assert(bits == 16 and color == 8)
    streamWriteBool(id, color)
end
streamReadUIntN = function(id, bits)
    assert(bits == 16)
    return streamReadBool(id)
end
case[key].guns[2].grams = 0
case[key].guns[3] = nil
M.onWriteStream(case, 0)
local receiver = {isClient = true, isAddedToPhysics = true, rootNode = case.rootNode,
    [key] = {guns = {}, latches = {}, point = case[key].point}}
M.onReadStream(receiver, 0)
assert(#payload == 0 and receiver[key].open and receiver[key].guns[1].grams == 125.75,
    "stream has symmetrical open and slot fields")
local legacyPaint = {0.178, 0.059, 0.061}
g_storeManager = {getItemByXMLFilename = function(_, filename)
    assert(filename:find("objects/greaseGun/greaseGunItem.xml", 1, true))
    return {configurations = {baseColor = {[8] = {color = legacyPaint}}}}
end}
local options = M.getMenuOptions(receiver, player)
g_storeManager = nil
assert(options[5].paintColor == legacyPaint and options[6].paintColor == legacyPaint)
assert(options[5].tagText == "BRG" and options[5].tagLevel == 125.75 / 400)
assert(options[6].tagText == "—" and options[6].tagLevel == nil)
assert(options[5].enabled and options[5].text == "Take: Grease gun 1 (Bearing, 126 g)")
assert(options[6].enabled and options[6].text == "Take: Grease gun 2 (0 g)")
assert(not options[7].enabled and options[7].text == "Empty slot 7 of 8")
local beforeJoin = #lidSounds
M.onUpdate(receiver, 0)
assert(#lidSounds == beforeJoin, "a joining client does not play the sound of an already open case")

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
    p.held = item.proxy
end
gun.addFillUnitFillLevel = function(_, farm, index, grams, fill)
    assert(farm == 1 and index == 1 and grams == 125.75 and fill == 91)
end
assert(M.requestServer(case, player, 5))
assert(not M.requestServer(case, player, 5), "duplicate take is blocked during load")
pending(nil, 0)
assert(case[key].guns[1] ~= nil, "failed load keeps the gun in storage")
assert(M.requestServer(case, player, 5))
pending({gun}, VehicleLoadingState.OK)
assert(case[key].guns[1] == nil and player.held ~= nil, "successful load restores and grips the gun")
receiver.raiseActive = function() end
bit32 = {btest = function(mask, flag) return mask == flag end}
M.onWriteUpdateStream(case, 0, {getIsServer = function() return false end}, case[key].dirtyFlag)
M.onReadUpdateStream(receiver, 0, 0, {getIsServer = function() return true end})
assert(#payload == 0 and receiver[key].guns[1] == nil and receiver[key].guns[2].grams == 0,
    "taking a gun clears the corresponding slot on clients")
assert(receiver[key].guns[2].color == 8, "remaining legacy gun retains its paint on updates")
assert(M.requestServer(case, player, M.ACTION.STORE) and storage.getSlots(case)[5] == gun,
    "putting a restored gun back stores the physical item in a universal slot")
assert(not M.requestServer(case, player, 5) and storage.getSlotItem(case, 5) == gun,
    "a delayed legacy gun request cannot take a physical item")
assert(M.requestServer(case, player, 4, nil, items[4]) and player.held == items[4].proxy)
player.held = nil
assert(storage.storeItemServer(case, 8, items[4]))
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
getNumOfChildren = function(node) return children[node] ~= nil and 1 or 0 end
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
    assert(item == items[4] and resolveTarget("testerBody") == 23)
    painted = true
end
M.updateToolVisuals(case)
assert(painted, "the lower drawer shows the tester's own selected paint")
-- An unloaded case (spec table created before onLoad) must not crash on update.
M.updateToolVisuals({isClient = true, [key] = {}})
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

storage.reset()
M.onLoad(case)
assert(M.requestServer(case, player, M.ACTION.TOGGLE))
M.onUpdate(case, cfg.OPEN_MS)
player.held = cables.proxy
assert(M.requestServer(case, player, M.ACTION.STORE) and storage.getSlots(case)[1] == cables)
local cableIcon = "images/icons/service/jumperCables.dds"
assert(M.getMenuOptions(case, player)[1].icon == cableIcon, "the case identifies the jumper cables")
assert(storage.getItemIcon(items[4]).icon == "images/icons/service/batteryTester.dds",
    "the tester has its own icon")
assert(M.requestServer(case, player, 1, nil, cables) and player.held == cables.proxy)

local tractor = {
    rootNode = 9, isServer = true, spec_AdvancedDamageSystem = {}, spec_motorized = {},
    getOwnerFarmId = case.getOwnerFarmId, getFullName = function() return "Tractor" end,
    getIsADSExcluded = function() return false end
}
player.farmId = 1
ADS_Utils = {getDistanceToVehicleBounds = function() return 0 end}
assert(storage.requestServer(tractor, player, storage.ACTION_STORE) and storage.getSlots(tractor)[1] == cables)
assert(storage.getMenuOptions(tractor, player)[1].icon == cableIcon, "the vehicle toolbox uses the same icon")
local tractorKey = "vehicles.vehicle(1).ADS_TEST"
storage.saveState(tractor, xml, tractorKey)
storage.reset()
cables.stored = false
storage.loadState(tractor, xml, tractorKey)
assert(storage.isPendingItem(cables), "saved cables protected before parking")
storage.update(0)
assert(storage.getSlots(tractor)[1] == cables, "the saved slot resolves to the original cables")
assert(cables.stored and not storage.isPendingItem(cables), "parking replaces the temporary claim")
assert(storage.requestServer(tractor, player, 1, nil, cables) and player.held == cables.proxy)

do
    local previousLogging = Logging
    local missingId
    Logging = {warning = function(_, _, id) missingId = id end}
    storage.reset()
    cables.isDeleted = true
    storage.loadState(tractor, xml, tractorKey)
    storage.update(ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.RESOLVE_TIMEOUT_MS - 1)
    assert(storage.isPendingItem(cables), "a late item remains protected until timeout")
    storage.update(1)
    assert(missingId == cables.uniqueId and not storage.isPendingItem(cables), "missing item claim expires")
    cables.isDeleted = nil
    Logging = previousLogging
end

do
    local fc20 = {uniqueId = "11", rootNode = 111, getOwnerFarmId = case.getOwnerFarmId, dieselLiters = 12.5}
    fc20.proxy = {typeName = "ADS_TEST.adsCanister", getCanisterVehicle = function() return fc20 end}
    player.held = fc20.proxy
    assert(storage.getStoreChoice(tractor, player), "the tractor offers to stow a partial FC20")
    assert(storage.requestServer(tractor, player, storage.ACTION_STORE) and player.held == nil)
    local option = storage.getMenuOptions(tractor, player)[1]
    assert(option.item == fc20 and option.icon == "images/icons/service/consumables/diesel.dds")
    assert(storage.requestServer(tractor, player, 1, nil, fc20) and player.held == fc20.proxy)
    assert(M.getReturnChoice(case, player) == M.ACTION.STORE)
    assert(M.requestServer(case, player, M.ACTION.STORE) and player.held == nil)
    assert(M.requestServer(case, player, 1, nil, fc20) and player.held == fc20.proxy and fc20.dieselLiters == 12.5)
end

-- A single grease cartridge fits both tool boxes and comes back into the firm grip.
local cartridge = {uniqueId = "10", rootNode = 110, getFullName = function() return "Grease cartridge" end,
    getOwnerFarmId = function() return 1 end, getFillUnitFillLevel = function() return 400 end,
    getFillUnitFillType = function() return 91 end}
cartridge.proxy = {typeName = "ADS_TEST.adsPartHand", getCanisterVehicle = function() return cartridge end}
items[10] = cartridge
ADS_Canisters.isGreaseCartridgeItem = function(item) return item == cartridge end
assert(storage.getItemKind(cartridge) == storage.KIND.CARTRIDGE, "a single cartridge is a tool box item")
player.held = cartridge.proxy
assert(storage.requestServer(tractor, player, storage.ACTION_STORE) and storage.getSlots(tractor)[1] == cartridge,
    "the vehicle tool box takes a cartridge")
assert(storage.getMenuOptions(tractor, player)[1].icon == "images/icons/service/radial/greaseCartridge.dds",
    "the cartridge has its own icon")
assert(storage.requestServer(tractor, player, 1, nil, cartridge) and player.held == cartridge.proxy, "the cartridge returns to the grip")
assert(M.getReturnChoice(case, player) == M.ACTION.STORE, "the case offers to take the cartridge")
assert(M.requestServer(case, player, M.ACTION.STORE) and player.held == nil, "the case takes a cartridge")

-- Custom RGB color data propagates to the three spawned set tools on a newly purchased case.
local customLoaded = {}
VehicleLoadingData = {
    new = function()
        local entry = {}
        entry.setFilename = function(_, f) entry.filename = f end
        entry.setConfigurations = function(_, c) entry.configurations = c end
        entry.setConfigurationData = function(_, d) entry.configurationData = d end
        entry.setPosition = function() end
        entry.setOwnerFarmId = function() end
        entry.setPropertyState = function() end
        entry.load = function(_, cb, target, args)
            customLoaded[#customLoaded + 1] = entry
            cb(target, {{isDeleted = false}}, VehicleLoadingState.OK, args)
        end
        return entry
    end
}
VehicleLoadingState = {OK = 1}
ADS_Canisters.CASE_TOOL_ITEMS = {
    "objects/toolBox/impactWrenchItem.xml",
    "objects/toolBox/ratchetItem.xml",
    "objects/toolBox/filterPliersItem.xml"
}
ConfigurationUtil = {
    getConfigItemByConfigId = function(_, name, index)
        if name == "design2" then return {saveId = index == 2 and "WITH_TOOLS" or "EMPTY"} end
        assert(name == "baseColor" and index == 18)
        return {saveId = "CUSTOM_COLOR"}
    end,
    getConfigIdBySaveId = function(_, name, saveId)
        assert(name == "baseColor" and saveId == "CUSTOM_COLOR")
        return 18
    end
}
local customCase = {
    configFileName = "objects/toolBox/toolBox.xml",
    rootNode = 1,
    isServer = true,
    isClient = false,
    isDeleted = false,
    [key] = {},
    configurations = {baseColor = 18, design2 = 2},
    configurationData = {baseColor = {[18] = {color = {0.25, 0.5, 0.75}, materialTemplateName = "calibratedPaint"}}},
    i3dMappings = {lidPivot = 1, drawerPivot = 2, lowerDrawerPivot = 6, interactionPoint = 3},
    getNextDirtyFlag = function() return 1 end,
    getOwnerFarmId = function() return 1 end
}
storage.reset()
M.onLoad(customCase)
assert(customCase[key].spawnToolSet, "custom-colored case marks tool set spawn")
M.onRegistered(customCase)
assert(#customLoaded == 3, "custom-colored case spawns all three set tools")
for _, entry in ipairs(customLoaded) do
    assert(entry.configurations.baseColor == 18, "spawned tool receives CUSTOM_COLOR configId")
    assert(entry.configurationData ~= nil and entry.configurationData.baseColor ~= nil
        and entry.configurationData.baseColor[18] ~= nil, "spawned tool receives custom configurationData")
    assert(entry.configurationData.baseColor[18].color[1] == 0.25
        and entry.configurationData.baseColor[18].color[2] == 0.5
        and entry.configurationData.baseColor[18].color[3] == 0.75,
        "spawned tool receives exact custom RGB color")
    assert(entry.configurationData.baseColor[18].materialTemplateName == "calibratedPaint",
        "spawned tool receives materialTemplateName")
end

-- The service cart's drawer, like the case, is offered only with the cursor on
-- the cart: being near it (its storage in reach) is not enough.
do
    local cart = {rootNode = 900}
    local skid, near, exists, nodeObject, hud = ADS_FieldServiceSkid, ADS_VehicleToolBox.getNearLocker, entityExists,
        g_currentMission.getNodeObject, ADS_ServicePointHud
    ADS_FieldServiceSkid = {getDrawerTextKey = function(object) return object == cart and "ads_service_cart_drawer_open" or nil end}
    ADS_VehicleToolBox.getNearLocker = function() return cart end
    ADS_ServicePointHud = nil
    entityExists = function(node) return node == 900 or node == 901 end
    g_currentMission.getNodeObject = function(_, node) return node == 900 and cart or nil end
    getParent = getParent or function() return 0 end
    local parent = getParent
    getParent = function(node) return node == 901 and 900 or 0 end
    aimedNode = nil
    assert(ADS_ToolCase.getLookAction(player) == nil, "near the cart without aiming: no drawer action")
    aimedNode = 901 -- a child shape of the cart
    local target, key = ADS_ToolCase.getLookAction(player)
    assert(target == cart and key == "ads_service_cart_drawer_open", "aimed at the cart: drawer action")
    ADS_FieldServiceSkid, ADS_VehicleToolBox.getNearLocker, entityExists = skid, near, exists
    g_currentMission.getNodeObject, ADS_ServicePointHud, getParent = nodeObject, hud, parent
    aimedNode = nil
end

print("ADS_ToolCaseTest: passed")
