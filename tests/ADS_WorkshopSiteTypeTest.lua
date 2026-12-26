-- Building overrides: server permissions, location, save/load, join and update
-- streams, own-workshop consumers and stale work-order requests.
-- Run: node tmp/lua-check/run-lua.js tests/ADS_WorkshopSiteTypeTest.lua
local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum then value = math.max(value, minimum) end
        if maximum then value = math.min(value, maximum) end
        return value
    end
}
addModEventListener = function() end
g_i18n = {getText = function(_, key) return key end}
local isServer = true
local farm = {farmId = 1, userIdToPlayer = {host = {isFarmManager = true}, worker = {isFarmManager = false}}}
local farms = {[1] = farm, [2] = {farmId = 2}, [3] = {farmId = 3}}
g_farmManager = {getFarmById = function(_, id) return farms[id] end}
g_currentMission = {
    getIsServer = function() return isServer end,
    getFarmId = function() return 1 end,
    playerUserId = "host",
    missionDynamicInfo = {isMultiplayer = true},
    missionInfo = {savegameDirectory = "testSavegame"},
    nodeToObject = {}
}
g_time = 0
getWorldTranslation = function(node) return node.x, node.y, node.z end
worldToLocal = function(node, x, y, z) return x - node.x, y - node.y, z - node.z end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
local W, S, O = ADS_Workshop, ADS_WorkshopState, ADS_OwnWorkshop
local T = AdvancedDamageSystem.WORKSHOP
local tractor = {spec_AdvancedDamageSystem = {}, uniqueId = "tractor",
    getOwnerFarmId = function() return 1 end}
local attached = {rootVehicle = tractor}
g_currentMission.nodeToObject.shape = attached
local point = {mobileWorkshop = true, ownWorkshop = true,
    sellTriggerNode = {x = 0, y = 0, z = 0}, vehicleShapesInRange = {shape = true}}
local owner = 1
local building = {spec_workshop = {sellingPoint = point}, configFileName = "C:/mods/workshop.xml",
    rootNode = {x = 10.123, y = 2.123, z = -10.123},
    getOwnerFarmId = function() return owner end}
g_currentMission.placeableSystem = {placeables = {building}}
local key = W.getSiteKey(building)
local otherPoint = {sellTriggerNode = {x = 100, y = 0, z = 0}, vehicleShapesInRange = {}}
local otherBuilding = {spec_workshop = {sellingPoint = otherPoint}, configFileName = building.configFileName,
    rootNode = {x = 100, y = 0, z = 0}, getOwnerFarmId = function() return 1 end}
g_currentMission.placeableSystem.placeables[2] = otherBuilding
equal(W.getSiteKey(otherBuilding) ~= key, true, "identical buildings have separate identities")
local preplaced = {isPreplaced = true, preplacedIndex = 42}
equal(W.getSiteKey(preplaced), "preplaced:42", "map building does not require runtime ids")
equal(W.getSiteType(building, point), T.OWN_MOBILE, "an owned mobile workshop is the own mobile workshop")
equal(W.detectWorkshopType({owner = point, isMobileWorkshop = true}), T.OWN_MOBILE, "vanilla screen detection")
equal(O.getSite(tractor), point, "the own mobile workshop is a site of the farm workshop")
owner = 0
equal(W.getSiteType(building, point), T.MOBILE, "a public mobile workshop is the hired one")
equal(W.getSiteType(otherBuilding, otherPoint), T.DEALER, "a plain building stays the dealer")
equal(W.isSiteTypeAllowed(otherPoint, T.OWN_MOBILE), false, "a non-mobile building cannot be the own mobile workshop")
equal(#W.getSiteTypes(otherPoint), 3, "the type dialog offers it only for mobile workshops")
equal(#W.getSiteTypes(point), 4, "a mobile workshop offers all four")
owner = 1
g_time = g_time + 2000
local function change(typeId, siteKey)
    return S.requestAction("setWorkshopSiteType", {siteKey = siteKey or key, type = typeId}, {vehicle = tractor})
end
-- The server refuses the own mobile type for a building that is no
-- vanilla mobile workshop.
point.mobileWorkshop = false
local refused, refusal = change(T.OWN_MOBILE)
equal(refused, false, "own mobile refused for a non-mobile building")
equal(refusal, "workshopTypeNotAllowed", "refusal reason")
point.mobileWorkshop = true
equal(change(T.OWN), true, "manager changes building")
equal(W.getSiteType(otherBuilding, otherPoint), T.DEALER, "override affects only selected building")
equal(W.detectWorkshopType({owner = point, isMobileWorkshop = true}), T.OWN, "override beats vanilla flags")
equal(O.getSite(tractor), point, "own site cache invalidates immediately")
equal(#O.getFarmWorkshops(1), 1, "parts delivery follows override")
equal(point.mobileWorkshop, true, "vanilla point flags preserved")
equal(W.resolveRequestedType(tractor, T.OWN), T.OWN, "own staff order accepted at overridden site")
equal(W.resolveRequestedType(tractor, nil), T.OWN, "legacy request cannot bypass override")
local ok, reason = W.resolveRequestedType(tractor, T.DEALER)
equal(ok, nil, "stale dealer order rejected")
equal(reason, "workshopTypeChanged", "stale order reason")
equal(W.resolveRequestedType(tractor, T.PLAYER), T.PLAYER, "self-service remains an executor")
equal(change(T.PLAYER), false, "self-service cannot be a building type")
equal(change("invalid"), false, "unknown type rejected")
equal(change(T.DEALER, "other-site"), false, "remote site cannot be changed")
g_currentMission.playerUserId = "worker"
equal(change(T.DEALER), false, "worker lacks manager role")
g_currentMission.playerUserId = "host"
owner = 2
equal(change(T.DEALER), false, "foreign building rejected")
owner = 0
equal(change(T.OWN), true, "public building can be classified as own")
equal(O.getSite(tractor), point, "own rules also work for classified public buildings")
equal(change(T.DEALER), true, "unowned map workshop can be classified")
equal(O.getSite(tractor), nil, "changing away from own clears cached storage")
equal(#O.getFarmWorkshops(1), 0, "delivery removes former own workshop")
owner = 1
point.vehicleShapesInRange = {}
equal(change(T.OWN), false, "vehicle must remain at captured building")
point.vehicleShapesInRange = {shape = true}
equal(change(T.MOBILE), true, "mobile override accepted")
tractor.spec_AdvancedDamageSystem.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING, workshopType = T.MOBILE}
local changed, busyReason = change(T.DEALER)
equal(changed, false, "running order blocks reclassification for the entire site")
equal(busyReason, "workshopSiteBusy", "busy site reason")
equal(tractor.spec_AdvancedDamageSystem.workOrder.workshopType, T.MOBILE, "running order keeps its type")
tractor.spec_AdvancedDamageSystem.workOrder = nil

-- Shared events retain their existing field order, including the new scope.
Class = function(class, base) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
NetworkUtil = {
    writeNodeObject = function(stream, object) stream[#stream + 1] = object or false end,
    readNodeObject = function(stream)
        stream.cursor = (stream.cursor or 0) + 1
        return stream[stream.cursor] ~= false and stream[stream.cursor] or nil
    end
}
for _, kind in ipairs({"Bool", "String", "Int32"}) do
    _G["streamWrite" .. kind] = function(stream, value) stream[#stream + 1] = value end
    _G["streamRead" .. kind] = function(stream)
        stream.cursor = (stream.cursor or 0) + 1
        return stream[stream.cursor]
    end
end
dofile("scripts/events/ADS_WorkshopStateSyncEvent.lua")
dofile("scripts/events/ADS_WorkshopActionEvent.lua")
local received = {}
g_server = {broadcastEvent = function(_, event) received[#received + 1] = event end}
S.flushPendingSync()
equal(#received, 1, "changes to same site are batched")
equal(received[1].scope, S.SCOPES.SITE, "site scope travels in existing event")
local sync = received[1]
local stream = {}
sync:writeStream(stream)
isServer = false
local serverConnection = {getIsServer = function() return true end}
local copy = ADS_WorkshopStateSyncEvent.emptyNew()
copy:readStream(stream, serverConnection)
equal(stream.cursor, #stream, "sync stream fully read")
equal(W.getSiteType(building, point), T.MOBILE, "client applies override")
equal(change(T.DEALER), false, "client cannot mutate without connection")
local sent
g_client = {getServerConnection = function() return {sendEvent = function(_, event) sent = event end} end}
local callbackResult
equal(S.requestAction("setWorkshopSiteType", {siteKey = key, type = T.DEALER}, {vehicle = tractor},
    function(result) callbackResult = result end), true, "client action sends request")
stream = {}
sent:writeStream(stream)
isServer = true
g_currentMission.userManager = {getUserIdByConnection = function() return "host" end}
g_farmManager.getFarmByUserId = function() return farm end
local resultEvent
local clientConnection = {getIsServer = function() return false end,
    sendEvent = function(_, event) resultEvent = event end}
local requestCopy = ADS_WorkshopActionEvent.emptyNew()
requestCopy:readStream(stream, clientConnection)
equal(stream.cursor, #stream, "request stream fully read")
equal(resultEvent.ok, true, "server validates network request")
equal(W.getSiteType(building, point), T.DEALER, "network request changes server type")
stream = {}
resultEvent:writeStream(stream)
ADS_WorkshopActionEvent.emptyNew():readStream(stream, serverConnection)
equal(callbackResult, true, "request result reaches callback")
equal(stream.cursor, #stream, "result stream fully read")
local joining = {}
S.synchronize({sendEvent = function(_, event) joining[#joining + 1] = event end})
equal(#joining, 1, "late join receives building override")
equal(S.deserializeData(joining[1].payload).type, T.DEALER, "late join receives latest type")

-- Persistence mock exercises actual save/load paths and pruning, not a copy of their codec.
local savedValues
local function newXML(values)
    return {
        setInt = function(_, name, value) values[name] = value end,
        setString = function(_, name, value) values[name] = value end,
        getInt = function(_, name, fallback) return values[name] or fallback end,
        getString = function(_, name, fallback) return values[name] or fallback end,
        hasProperty = function(_, name)
            for candidate in pairs(values) do
                if string.sub(candidate, 1, #name) == name then return true end
            end
            return false
        end,
        save = function() savedValues = values end,
        delete = function() end
    }
end
XMLFile = {
    create = function() return newXML({}) end,
    loadIfExists = function() return newXML(savedValues) end
}
fileExists = function() return savedValues ~= nil end
equal(S.saveToXMLFile(), true, "state save succeeds")
point.isEnabled = false
equal(S.saveToXMLFile(), true, "temporarily disabled building retains override")
point.isEnabled = true
equal(change(T.OWN), true, "temporary change after save")
equal(S.loadFromXMLFile(), true, "state reload succeeds")
equal(W.getSiteType(building, point), T.DEALER, "saved type restored")
building.rootNode = {x = 10.1230001, y = 2.1229999, z = -10.1230001}
building.configFileName = "D:/client/mods/workshop.xml"
equal(W.getSiteKey(building), key, "client paths and float precision do not affect identity")
building.isDeleted = true
equal(S.saveToXMLFile(), true, "save after building removal")
equal(S.loadFromXMLFile(), true, "reload after pruning")
building.isDeleted = false
equal(W.getSiteType(building, point), T.OWN_MOBILE, "removed building record does not survive save")
savedValues = nil
equal(S.loadFromXMLFile(), false, "old savegame has no state file")
equal(W.getSiteType(building, point), T.OWN_MOBILE, "old savegame uses automatic detection")
print("ADS_WorkshopSiteType: permissions, own consumers, stream symmetry, late join and persistence passed")

-- Exercise the real dialog entry points and cart reset with lightweight GUI controls.
g_currentModDirectory = ""
Class = function(class, base)
    class.superClass = function() return base end
    return {__index = class}
end
MessageDialog = {
    new = function(_, mt) return setmetatable({}, mt) end,
    onOpen = function() end,
    onClose = function() end
}
local function element()
    return {
        setImageFilename = function(self, value) self.filename = value end,
        setText = function(self, value) self.text = value end,
        setTexts = function(self, value) self.texts = value end,
        setState = function(self, value) self.state = value end,
        getState = function(self) return self.state end,
        setVisible = function(self, value) self.visible = value end,
        setTextColor = function() end,
        setDisabled = function(self, value) self.disabled = value end
    }
end
g_gui = {
    showDialog = function(_, name) equal(type(name), "string", "dialog name") end,
    loadGui = function(_, filename, name, dialog)
        dialog.siteNameText = element()
        dialog.typeOption = element()
        dialog.applyButton = element()
        dialog.close = function(self) self:onClose() end
    end
}
ADS_PlayerWorkshop = {
    usesPhysicalParts = function(ctx) return ctx.type == T.PLAYER end,
    scanParts = function() return {signature = "parts"} end
}
dofile("gui/elements/ADS_ConsumableTooltip.lua")
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")
local workshop = setmetatable({isDialogOpen = true}, {__index = ADS_WorkshopDialog})
for _, name in ipairs({"updateScreen", "buildServiceData", "setupServiceLists", "setupQualityControls",
    "updateInspectionState", "syncOrderControls", "refreshOrderSummary", "updateHeaderTime"}) do
    workshop[name] = function() end
end
ADS_WorkshopDialog.INSTANCE = workshop
tractor.getCurrentStatus = function() return "ready" end
tractor.getWorkOrder = function() return tractor.spec_AdvancedDamageSystem.workOrder end
-- A public mobile workshop: the hired mobile workshop by default.
owner = 0
g_time = g_time + 2000
g_workshopScreen = {owner = point, isMobileWorkshop = true, isOwnWorkshop = true}
ADS_WorkshopDialog.show(tractor)
equal(workshop.workshopSiteKey, key, "vanilla menu captures exact physical building")
equal(workshop.workshopType, T.MOBILE, "initial menu type")
equal(g_workshopScreen.sellingPoint, nil, "vanilla screen has no sellingPoint field")
-- Include the real repair-button bridge, which must forward owner rather
-- than relying on a different global screen or an invented sellingPoint field.
local mainFile = assert(io.open("scripts/ADS_Main.lua", "r"))
local mainSource = mainFile:read("*a")
mainFile:close()
local bridgeSource = assert(mainSource:match("function M%.onCustomRepairClick%(screenInstance%)%s.-\nend"))
local compile = loadstring or load
local repairClick = assert(compile("local M = {}\n" .. bridgeSource .. "\nreturn M.onCustomRepairClick"))()
local globalScreen = g_workshopScreen
g_workshopScreen = {isDealer = true}
repairClick({vehicle = tractor, owner = point, isMobileWorkshop = true})
equal(workshop.workshopSiteKey, key, "repair button forwards the exact owner's building")
equal(workshop.workshopType, T.MOBILE, "repair button uses building type instead of unrelated global screen")
g_workshopScreen = globalScreen
workshop.workshopTypeEditButton = element()
workshop.workshopTypeText = element()
workshop.workshopTypeOverline = element()
workshop.updateWorkshopBadges = function() end
utf8ToUpper = function(value) return value end
workshop:setWorkshopTypePlate(T.MOBILE)
equal(workshop.workshopTypeEditButton.visible, true, "building edit button is visible with vanilla owner field")
equal(workshop.workshopTypeEditButton.disabled, false, "building edit button is enabled at idle site")
workshop.orderSelection = {oldQuote = true}
equal(change(T.DEALER), true, "another player reclassifies building")
workshop:refreshWorkshopSiteType()
equal(workshop.workshopType, T.DEALER, "open menu refreshes type")
equal(next(workshop.orderSelection), nil, "type change clears stale cart")
equal(change(T.OWN), true, "convert building to own")
workshop:refreshWorkshopSiteType()
equal(workshop.executorSwitch, true, "own type exposes executor choice")
equal(workshop.workshopType, T.PLAYER, "own building without staff chooses player")
equal(workshop.staffWorkshopType, T.OWN, "own building staff type")
-- The own mobile workshop offers the same choice with its own staff type.
equal(change(T.OWN_MOBILE), true, "convert building to own mobile")
g_time = (g_time or 0) + 2000
workshop:refreshWorkshopSiteType()
equal(workshop.executorSwitch, true, "own mobile type exposes executor choice")
equal(workshop.staffWorkshopType, T.OWN_MOBILE, "own mobile staff type")
equal(workshop.workshopType, T.PLAYER, "own mobile without staff chooses player")
workshop:onClickExecutor(2)
equal(workshop.workshopType, T.OWN_MOBILE, "staff executor at the own mobile workshop")
workshop:onClickExecutor(1)
equal(workshop.workshopType, T.PLAYER, "player executor at the own mobile workshop")
equal(workshop:isManageAvailable(), false, "no management page at the own mobile workshop")
equal(change(T.OWN), true, "convert building back to own")
g_time = g_time + 2000
workshop:refreshWorkshopSiteType()
equal(workshop.staffWorkshopType, T.OWN, "back to the own building staff type")
equal(workshop:isManageAvailable(), true, "the building keeps its management page")
point.vehicleShapesInRange = {}
g_time = 2000
ADS_WorkshopDialog.show(tractor, T.PLAYER)
equal(workshop.workshopSite, nil, "field self-service ignores stale vanilla selling point")
workshop:setWorkshopTypePlate(T.PLAYER)
equal(workshop.workshopTypeEditButton.visible, false, "field self-service hides building-only edit button")
do
    local active = true
    local station = {rootNode = {x = 0, y = 0, z = 0}, getOwnerFarmId = function() return 1 end}
    local stations = {[station] = true}
    ADS_FieldServiceSkid = {
        getWorkshopStations = function() return stations end,
        isWorkshopActive = function() return active end
    }
    tractor.rootNode = {x = 5, y = 0, z = 0}
    W.invalidateFieldServiceSkidSites()
    workshop:refreshWorkshopSiteType()
    equal(workshop.workshopSite, station, "an open field dialog discovers a stopped station")
    equal(workshop.staffWorkshopType, T.OWN_MOBILE, "mobile staff are available beside the station")
    workshop:onClickExecutor(2)
    equal(workshop.workshopType, T.OWN_MOBILE, "the station supports the staff executor")
    active = false
    W.invalidateFieldServiceSkidSites()
    workshop:refreshWorkshopSiteType()
    equal(workshop.workshopType, T.PLAYER, "movement removes mobile staff in the open dialog")
    equal(workshop.executorSwitch, false, "the stale executor cannot be selected again")
    equal(workshop.workshopSite, nil, "the moving station is released")
    ADS_FieldServiceSkid, tractor.rootNode = nil, nil
end
point.vehicleShapesInRange = {shape = true}
g_time = 4000
ADS_WorkshopDialog.show(tractor)
dofile("gui/dialogs/workshop/ADS_WorkshopTypeDialog.lua")
ADS_WorkshopTypeDialog.show(tractor, key)
local typeDialog = ADS_WorkshopTypeDialog.INSTANCE
equal(typeDialog.typeOption:getState(), 3, "type selector starts on own building type")
equal(#typeDialog.typeOption.texts, 4, "four physical workshop choices")
equal(typeDialog.typeOption.texts[1], "ads_spec_workshop_dealer", "dealer uses a localization key rather than registry name")
equal(typeDialog.typeOption.texts[2], "ads_spec_workshop_mobile", "mobile uses a localization key rather than registry name")
equal(typeDialog.typeOption.texts[3], "ads_spec_workshop_own", "own uses a localization key rather than registry name")
equal(typeDialog.typeOption.texts[4], "ads_spec_workshop_own_mobile", "own mobile uses a localization key")
typeDialog.typeOption:setState(1)
typeDialog:onClickApply()
equal(W.getSiteType(building, point), T.DEALER, "apply action changes type")
equal(typeDialog.vehicle, nil, "successful apply closes dialog")
equal(workshop.workshopType, T.DEALER, "parent refreshes after local apply")
local originalRequest, delayedResult = S.requestAction
S.requestAction = function(_, _, _, callback) delayedResult = callback return true end
ADS_WorkshopTypeDialog.show(tractor, key)
typeDialog:onClickApply()
equal(typeDialog.applyButton.disabled, true, "pending request disables repeated apply")
typeDialog:onClickBack()
ADS_WorkshopTypeDialog.show(tractor, key)
delayedResult(true)
equal(typeDialog.vehicle, tractor, "old request result cannot close a new opening")
S.requestAction = originalRequest
-- The call-out from the pre-shift inspection changes nothing but the order.
ADS_WorkshopDialog.show(tractor, T.MOBILE, nil, {callOut = true})
equal(workshop.workshopType, T.MOBILE, "call-out window is the mobile workshop")
equal(workshop.workshopSiteKey, nil, "no building in the call-out")
equal(workshop.executorSwitch, false, "no executor choice in the call-out")
workshop.workshopSiteKey = key
workshop:setWorkshopTypePlate(T.MOBILE)
equal(workshop.workshopTypeEditButton.visible, false, "no type change in the call-out")
-- Away from every workshop the window opens at dealer prices, but only to be read.
do
    local bounds, texts = GuiUtils, g_i18n
    g_i18n = {hasText = function() return true end, getText = function(_, key) return "[" .. key .. "]" end}
    GuiUtils = {getNormalizedScreenValues = function() return {0, 0} end}
    workshop.workshopTypeText.setPosition, workshop.workshopTypeText.setSize = function() end, function() end
    workshop.workshopEquipmentRow = element()
    g_workshopScreen = nil
    ADS_WorkshopDialog.show(tractor, T.DEALER, nil, {viewOnly = true})
    workshop:setWorkshopTypePlate(workshop.workshopType)
    equal(workshop.workshopTypeText.text, "[ads_ws_workshop_type_away]", "the plate names no workshop")
    equal(workshop.workshopEquipmentRow.visible, false, "a place that is not there has no equipment")
    equal(workshop.workshopTypeEditButton.visible, false, "and no type to change")
    workshop.defaultConsumableQuality = "kept"
    workshop:onClickGlobalConsumableQuality(1)
    equal(workshop.defaultConsumableQuality, "kept", "orders stay closed whatever the working hours")
    local spec = tractor.spec_AdvancedDamageSystem
    local order = spec.workOrder
    spec.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING, workshopType = T.MOBILE}
    equal(workshop:isAwayFromWorkshop(), false, "a running order names its own workshop")
    spec.workOrder = order
    ADS_WorkshopDialog.show(tractor, T.DEALER)
    workshop:setWorkshopTypePlate(workshop.workshopType)
    equal(workshop.workshopEquipmentRow.visible, true, "the next opening at a workshop is an ordinary one")
    GuiUtils, g_i18n = bounds, texts
end
print("ADS_WorkshopSiteType: menu binding, executor, cart reset and dialog callbacks passed")

-- A guest building is scoped to its owner; a service partner is scoped to
-- the vehicle owner's grant. Neither permission implies the other.
isServer = true
g_currentMission.playerUserId = "host"
owner = 1
equal(change(T.OWN), true, "restore stationary workshop")
local function guest(enabled, target)
    return S.requestAction("setGuestWorkshopAccess", {siteKey = key, enabled = enabled}, {farmId = target or 1})
end
local function partner(enabled, target)
    return S.requestAction("setServicePartner", {partnerFarmId = 2, enabled = enabled}, {farmId = target or 1})
end
equal(partner(true), true, "manager grants service permission")
equal(W.hasServicePartner(tractor, 2), true, "trusted farm may work")
equal(W.hasServicePartner(tractor, 3), false, "unrelated farm has no grant")
equal(W.canSubmitAsFarm(tractor, T.PLAYER, 2), true, "trusted farm can submit a manual order")
equal(W.canSubmitAsFarm(tractor, T.OWN, 2), false, "trusted farm cannot spend the owner's money")
equal(partner(true, 2), false, "manager cannot grant access from another farm")
S:clearServicePartners(2)
equal(W.hasServicePartner(tractor, 2), false, "a reused farm ID has no grant")
equal(partner(true), true, "manager can grant access again")
equal(partner(false), true, "manager revokes permission")
equal(W.hasServicePartner(tractor, 2), false, "revocation applies immediately")
equal(guest(true), true, "manager opens their workshop to guests")
equal(W.isGuestWorkshopOpen(otherBuilding, otherPoint), false, "other workshop remains private")
local visitor = {spec_AdvancedDamageSystem = {}, uniqueId = "visitor", getOwnerFarmId = function() return 2 end}
g_currentMission.nodeToObject.shape = visitor
equal(O.getGuestProvider(visitor), 1, "guest work resolves the owner's staff")
equal(W.getContext(T.OWN, visitor).farmId, 1, "quote resolves against the provider farm")
equal(W.getContext(T.OWN, visitor).guestService, true, "guest pricing applies")
equal(W.getLaborRate(W.getContext(T.OWN, visitor)) > 0, true, "guest labor is charged")
equal(W.getLaborRate(W.getContext(T.OWN, tractor)), 0, "own labor stays free")
visitor.spec_AdvancedDamageSystem.workOrder = {
    guestCustomerFarmId = 2, guestProviderFarmId = 1, guestSiteKey = key,
    status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING, workshopType = T.OWN
}
equal(guest(false), true, "manager closes workshop to new guests")
equal(O.getGuestProvider(visitor), 1, "accepted order retains the original provider")
equal(O.getGuestSite(visitor, visitor.spec_AdvancedDamageSystem.workOrder), point, "accepted order retains its site")
visitor.spec_AdvancedDamageSystem.workOrder = nil
equal(O.getGuestProvider(visitor), nil, "closed workshop refuses new guests")
owner = 2
equal(guest(true), false, "former owner cannot reopen a transferred building")

-- A dedicated server and a remote menu must have separate state stores.
g_dedicatedServer, g_gui = {}, nil
local client = setmetatable({
    ADS_Workshop = {},
    ADS_WorkshopState = {},
    g_currentMission = {
        getIsServer = function() return false end,
        getFarmId = function() return 1 end,
        playerUserId = "host",
        missionDynamicInfo = {isMultiplayer = true},
        accessHandler = {canPlayerAccess = function() return false end}
    },
    g_client = {getServerConnection = function() return serverConnection end}
}, {__index = _G})
for _, path in ipairs({
    "scripts/core/workshop/ADS_Workshop.lua",
    "scripts/core/workshop/ADS_WorkshopState.lua",
    "scripts/events/ADS_WorkshopStateSyncEvent.lua",
    "scripts/events/ADS_WorkshopActionEvent.lua",
    "gui/dialogs/workshop/ADS_ServicePartnersDialog.lua"
}) do
    setfenv(assert(loadfile(path)), client)()
end
for id, entry in pairs(farms) do entry.name = "Farm " .. id end
g_farmManager.getFarms = function() return farms end
local D = client.ADS_ServicePartnersDialog
local partnersDialog = D.new()
D.INSTANCE = partnersDialog
for _, name in ipairs({"farmNameText", "farmOption", "toggleButton", "partnerCountText", "hintText"}) do
    partnersDialog[name] = element()
end
local reloads = 0
partnersDialog.accessList = {reloadData = function() reloads = reloads + 1 end}
client.g_gui = {showDialog = function() partnersDialog:onOpen() end}
client.g_currentMission.missionDynamicInfo.isMultiplayer = false
equal(D.isAvailable(), false, "no service partners in single player")
client.g_currentMission.missionDynamicInfo.isMultiplayer = true
g_farmManager.getFarms = function() return {farm} end
equal(D.isAvailable(), false, "no preview farms in a multiplayer session with one farm")
g_farmManager.getFarms = function() return farms end

local function transferEvent(event, eventClass, connection)
    local eventStream = {}
    event:writeStream(eventStream)
    eventClass.emptyNew():readStream(eventStream, connection)
    equal(eventStream.cursor, #eventStream, "whole partner event is read")
end
serverConnection.sendEvent = function(_, event) sent = event end
local outgoing = {}
g_server.broadcastEvent = function(_, event) outgoing[#outgoing + 1] = event end
clientConnection.sendEvent = function(_, event)
    outgoing[#outgoing + 1] = event
    resultEvent = event
end
local function deliverPartnerChange()
    local event = table.remove(outgoing, 1)
    equal(event.moduleId, W.SERVICE_PARTNERS_MODULE, "service partner record precedes action result")
    equal(event.key, "1", "only the acting farm's record is sent ahead of the result")
    transferEvent(event, client.ADS_WorkshopStateSyncEvent, serverConnection)
end
local function deliverPartnerResult()
    equal(table.remove(outgoing, 1), resultEvent, "last queued event is the action result")
    transferEvent(resultEvent, client.ADS_WorkshopActionEvent, serverConnection)
end

D.show()
equal(partnersDialog.selectedFarmId, 2, "the owner can select a real partner")
equal(partnersDialog.rows[1].allowed, false, "remote client starts without a grant")
client.g_currentMission.playerUserId = "worker"
partnersDialog:updateContent()
equal(partnersDialog.toggleButton.disabled, true, "ordinary employee cannot change partners")
client.g_currentMission.playerUserId = "host"
partnersDialog:updateContent()
partnersDialog:onClickToggle()
equal(partnersDialog.toggleButton.disabled, true, "request in flight disables the button")
local getUserIdByConnection = g_currentMission.userManager.getUserIdByConnection
g_currentMission.userManager.getUserIdByConnection = function() return "worker" end
transferEvent(sent, ADS_WorkshopActionEvent, clientConnection)
equal(resultEvent.reason, "permissionDenied", "server enforces the sender's current role")
equal(W.hasServicePartner(tractor, 2), false, "rejected request leaves the grant unchanged")
client.InfoDialog = {show = function() end}
deliverPartnerResult()
g_currentMission.userManager.getUserIdByConnection = getUserIdByConnection
partnersDialog:onClickToggle()
transferEvent(sent, ADS_WorkshopActionEvent, clientConnection)
equal(resultEvent.ok, true, "dedicated server accepts the remote manager's grant")
equal(W.hasServicePartner(tractor, 2), true, "server authorizes service for the partner")
equal(partnersDialog.rows[1].allowed, false, "the menu is unchanged while the state is in transit")
deliverPartnerChange()
equal(partnersDialog.rows[1].allowed, true, "synchronization updates the open menu")
equal(partnersDialog.toggleButton.disabled, true, "button waits for the corresponding result")
deliverPartnerResult()
equal(partnersDialog.toggleButton.text, "ads_service_partners_revoke", "button follows synchronized grant")
equal(client.ADS_Workshop.canUseServiceTools(tractor, {farmId = 2}), true, "partner can target the owned vehicle")
equal(client.ADS_Workshop.canUseServiceTools(tractor, {farmId = 3}), false, "unrelated farm cannot use the grant")
equal(client.ADS_Workshop.hasServicePartner(visitor, 1), false, "the grant has no reverse direction")

equal(S.saveToXMLFile(), true, "partner grant is saved")
equal(S.loadFromXMLFile(), true, "server reloads the grant")
equal(W.hasServicePartner(tractor, 2), true, "server still authorizes partner after reload")
local joinedWithGrant = false
S.synchronize({sendEvent = function(_, event)
    if event.moduleId == W.SERVICE_PARTNERS_MODULE and event.key == "1" then
        joinedWithGrant = S.deserializeData(event.payload)["2"] == true
    end
end})
equal(joinedWithGrant, true, "joining clients receive the saved grant")

partnersDialog:onClickToggle()
transferEvent(sent, ADS_WorkshopActionEvent, clientConnection)
deliverPartnerChange()
equal(partnersDialog.rows[1].allowed, false, "revocation sync updates the menu even before its result")
equal(partnersDialog.toggleButton.disabled, true, "revocation result is still pending")
deliverPartnerResult()
equal(partnersDialog.toggleButton.disabled, false, "revocation result releases the button")
equal(client.ADS_Workshop.canUseServiceTools(tractor, {farmId = 2}), false, "revocation removes access")

partnersDialog:onClickToggle()
transferEvent(sent, ADS_WorkshopActionEvent, clientConnection)
partnersDialog:onClose()
local previousReloads = reloads
deliverPartnerChange()
equal(reloads, previousReloads, "a closed menu ignores sync notifications")
D.show()
equal(partnersDialog.rows[1].allowed, true, "reopened menu uses the latest server record")
equal(partnersDialog.toggleButton.disabled, true, "reopening cannot bypass the pending request")
deliverPartnerResult()
equal(partnersDialog.toggleButton.disabled, false, "the result releases the button after reopening")
partnersDialog:onClose()
