-- Header and mower field service through the actual request and server handlers. Only
-- engine objects, loose item spawning and the stream transport are simulated.
dofile("scripts/ADS_Units.lua")
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
source, addModEventListener, addConsoleCommand = dofile, function() end, function() end
g_currentModDirectory, g_currentModName, g_time = "", "ADS", 0
g_modsDirectory, g_baseDirectory = "C:/Mods/", "C:/Game/"
g_currentMission = {time = 1000, connectionsToPlayer = {}}
AttacherJoints = {JOINTTYPE_CUTTER = 3, JOINTTYPE_CUTTERHARVESTER = 4}
Logging = {warning = function() end}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_FieldDrain.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/core/ADS_FieldFilters.lua")
Class = function(t) return {__index = t} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_ConsumableActionEvent.lua")
local C, P, E = ADS_Consumables, ADS_ServicePoints, ADS_ConsumableActionRequestEvent
local function owner() return 1 end
local function workingUnit(path, isMower)
    local v = {
        configFileName = "data/vehicles/" .. path .. ".xml", uniqueId = path, rootNode = 1, isServer = true,
        operatingTime = 0, getOperatingTime = function(self) return self.operatingTime end,
        spec_AdvancedDamageSystemImplement = {adsDirtyFlag_consumables = 1},
        spec_attachable = {inputAttacherJoints = {{jointType = isMower and 1 or 3}}},
        getName = function(self) return self.configFileName end, getBrand = owner,
        getOwnerFarmId = owner, getIsSynchronized = function(self) return not self.stale end,
        getAttacherVehicle = function(self) return self.host end,
        getRootVehicle = function(self) return self.host or self end,
        getLastSpeed = function() return 0 end, raiseDirtyFlags = function(self) self.dirty = true end
    }
    if isMower then
        local area = {index = 1, functionName = "processMowerArea", workWidth = 3}
        v.spec_mower = {workAreas = {area}}
        v.spec_workArea = {workAreas = {area}}
    else
        v.spec_cutter = {}
    end
    ADS_ImplementState.initializeState(v)
    ADS_VehicleProfile.resolveImplementProfile(v)
    ADS_ImplementState.detectCapabilities(v)
    C.initializeImplementState(v)
    return v
end
local function header(path) return workingUnit(path, false) end
local v = header("macDon/fd250/fd250")
local plain = header("caseIH/terraFlex3020/terraFlex3020")
local combine = {spec_combine = {attachedCutters = {[v] = true}}, spec_AdvancedDamageSystem = {},
    rootNode = 2, getOwnerFarmId = owner, getIsADSExcluded = function() return false end,
    getIsMotorStarted = function(self) return self.running end}
local oil, filter = C.getHydraulicOilKey(v)
local gear = C.getConsumableState(v, "gearOil")
local tank, slot = C.getConsumableState(v, oil), C.getConsumableState(v, filter)
local function peer(farm)
    local conn = {farm = farm, getIsServer = function() return false end}
    local p = {farmId = farm, rootNode = 3, getIsInVehicle = function() return false end,
        getHeldHandTool = function(self) return self.tool end,
        getIsHoldingHandTool = function(self) return self.tool ~= nil end}
    g_currentMission.connectionsToPlayer[conn] = p
    return conn, p
end
local own, player = peer(1)
local partner, helper = peer(2)
local foreign = peer(3)
g_currentMission.userManager = {getUserIdByConnection = function(_, c) return c.farm end}
g_farmManager = {getFarmByUserId = function(_, id) return {farmId = id} end}
local grant = true
ADS_Workshop.hasServicePartner = function(target, farm) return target == v and farm == 2 and grant end
local position = {0, 0, 0}
getWorldTranslation = function() return unpack(position) end
worldToLocal = function(node, x, y, z) return x - (node == 2 and 12 or 0), y, z end
localToWorld = function(_, x, y, z) return x, y, z end
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, ROAD = 8}
raycastAll = function() end
getTerrainHeightAtWorldPos = function() return 0 end
-- FD250 stock size and main-arm support from the vehicle XML and I3D.
do
    local h = header("macDon/fd250/fd250")
    h.size = {width = 16.6, length = 4, height = 2.5, lengthOffset = 0.7}
    h.components = {{node = 1}, {node = 4}}
    h.i3dMappings = {attacherMainArmRightRef = {nodeId = 46}}
    local oldRay, oldParent, oldDirection, oldLocal = raycastAll, getParent, localDirectionToWorld, localToLocal
    local oldTrigger, oldFlag = getHasTrigger, CollisionFlag.VEHICLE
    CollisionFlag.VEHICLE = 16
    getParent = function() return 0 end
    getHasTrigger = function(node) return node == 7 end
    localDirectionToWorld = localToWorld
    localToLocal = function(node, root)
        if node == 45 then return 1.332568, 0.354983, -0.277383 end
        if node == 42 then return -0.000186, 1.582497, -0.322845 end
        assert(node == 46 and root == 1)
        return -1.3326, 0.355002, -0.277386
    end
    local rays, miss = 0, false
    raycastAll = function(x, y, z, dx, dy, dz, length, callback, probe)
        rays = rays + 1
        assert(dx == 0 and dy == 0 and dz == 1 and z < -1.3 and z + length <= 0.71)
        probe[callback](probe, 2, x, y, z + 0.1, 0.1) -- combine
        probe[callback](probe, 4, x, y, z + 0.2, 0.2, nil, nil, nil, nil, 7) -- trigger
        if not miss and y < 1 then probe[callback](probe, 4, x, y, -0.68, -0.68 - z) end
    end
    local marker, reach = P.getInspectionFluidOffset(h, "gearOil")
    assert(marker.headerReach == reach and marker[1] == -1.3326 and math.abs(marker[3] + 0.63) < 1e-6)
    assert(reach ~= marker and reach[3] == -1.25 and reach[2] == 1.25)
    assert(P.getInspectionFluidOffset(h, "gearOil", true) == marker and P.getFluidAccessOffset(h, "gearOil") == marker)
    assert(rays == 2, "one lower retry, no repeated probes")
    position = {-1.5, 0, -2.85}
    assert(P.isFluidAccessWithinReach(h, "gearOil", player), "the original rear approach remains reachable")
    position = {-1.5, 0, -3.1}
    assert(not P.isFluidAccessWithinReach(h, "gearOil", player))
    position = {0, 0, 0}
    h.i3dMappings.attacherMainArmLeftRef = {nodeId = 45}
    h.i3dMappings.attacherHydraulicRef = {nodeId = 42}
    for _, key in ipairs({"gearOil", "hydraulicOil"}) do
        local plug, access = P.getDrainInteractionOffset(h, key)
        assert(plug[1] * (key == "gearOil" and -1 or 1) > 0 and math.abs(plug[3] + 0.63) < 1e-6)
        assert(plug ~= access and P.isDrainWithinReach(h, access, access[1], 0, -3.55))
        local count = rays
        assert(P.getDrainOffset(h, key) == plug and P.getDrainOutletOffset(h, key) == plug)
        assert(P.getDrainInteractionOffset(h, key) == plug and rays == count, "physical outlet reuses the panel")
    end
    local seat, access = P.getFilterInteractionOffset(h, "hydraulicOilFilter")
    assert(seat ~= access and math.abs(seat[3] + 0.63) < 1e-6 and access[3] == -1.25)
    local count = rays
    assert(P.getFilterOffset(h, "hydraulicOilFilter") == seat and rays == count)
    assert(P.isDrainWithinReach(h, access, access[1], 0, -3.45), "pliers reach from behind")
    local hinge, stand = P.getLubricationPointOffset(h, "implementJointLubrication")
    assert(hinge[1] == 1.332568 and hinge[2] == 0.354983 and hinge[3] == -0.277383 and stand ~= hinge)
    local chainHeader = header("masseyFerguson/freeFlow25FT/freeFlow25FT")
    chainHeader.size, chainHeader.components = h.size, h.components
    local chain, chainAccess = P.getLubricationPointOffset(chainHeader, "implementChainLubrication")
    local bearing = P.getLubricationPointOffset(chainHeader, "implementBearingLubrication")
    assert(chain[1] > 0 and bearing[1] < 0 and chain ~= chainAccess)
    assert(math.abs(chain[3] + 0.63) < 1e-6 and math.abs(bearing[3] + 0.63) < 1e-6)
    assert(P.isLubricationPointWithinReach(chainHeader, "implementChainLubrication", chain[1], 0, -3.3))
    count = rays
    assert(P.getInspectionPointOffset(chainHeader, "implementChainLubrication", true) == chain and rays == count)
    chainHeader.i3dMappings = {adsGreaseFrameJoints = {nodeId = 56}, adsImplementChainLubricationGrease = {nodeId = 57},
        adsGreaseToolBearings = {nodeId = 58}}
    P.resetGeometryCache(chainHeader)
    assert(P.getLubricationPointOffset(chainHeader, "implementJointLubrication").node == 56)
    assert(P.getLubricationPointOffset(chainHeader, "implementChainLubrication").node == 57 and rays == count)
    h.i3dMappings.attacherMainArmLeftRef = nil
    miss = true
    P.resetGeometryCache(h)
    marker = P.getInspectionFluidOffset(h, "gearOil")
    assert(marker[2] == 0.355002 and marker[3] == -0.277386, "miss uses the actual arm support")
    local hydraulic = P.getInspectionFluidOffset(h, "hydraulicOil")
    assert(hydraulic[1] > 0 and hydraulic[3] > reach[3], "unmapped side stays inside the frame estimate")
    local fallbackSeat = P.getFilterInteractionOffset(h, "hydraulicOilFilter")
    assert(fallbackSeat[3] == -0.322845 and fallbackSeat[2] == 1.582497)
    h.i3dMappings.adsGearOilDrain = {nodeId = 53}
    h.i3dMappings.adsHydraulicOilFilterBody = {nodeId = 54}
    h.i3dMappings.adsGearOilFill = {nodeId = 55}
    P.resetGeometryCache(h)
    local before = rays
    marker, reach = P.getInspectionFluidOffset(h, "gearOil")
    assert(marker.node == 55 and marker == reach and rays == before, "explicit filler wins")
    assert(P.getDrainInteractionOffset(h, "gearOil").node == 53)
    assert(P.getFilterInteractionOffset(h, "hydraulicOilFilter").node == 54 and rays == before)
    raycastAll, getParent, localDirectionToWorld, localToLocal = oldRay, oldParent, oldDirection, oldLocal
    getHasTrigger, CollisionFlag.VEHICLE = oldTrigger, oldFlag
end

local function push(s, value) s[#s + 1] = value; return value end
local function pop(s) return table.remove(s, 1) end
NetworkUtil = {writeNodeObject = push, readNodeObject = pop}
streamWriteString, streamWriteFloat32, streamReadString, streamReadFloat32 = push, push, pop, pop
streamWriteBool, streamWriteUInt8, streamReadBool, streamReadUInt8 = push, push, pop, pop
bitAND = function(mask, flag) assert(flag == 1); return mask end
local client = header("macDon/fd250/fd250")
client.isServer = false
local function syncState()
    local s = {}
    assert(v.dirty, "implement state must be marked for replication")
    C.writeImplementUpdateStream(v, s, 1)
    C.readImplementUpdateStream(client, s)
    v.dirty = false
    assert(#s == 0)
    assert(C.getConsumableState(client, "gearOil").level == gear.level)
    assert(C.getConsumableState(client, oil).level == tank.level)
    assert(C.getConsumableState(client, filter).installed == slot.installed)
end
local broadcasts, flows = {}, {}
g_server = {broadcastEvent = function(_, event) table.insert(broadcasts, event) end}
ADS_EffectSyncEvent = {send = function(target, _, key, _, token)
    assert(target == v and key == oil)
    table.insert(flows, token)
end}
local function request(conn, key, op, target)
    local s = {}
    E.new(target or v, key, op, 1):writeStream(s)
    E.emptyNew():readStream(s, conn)
    assert(#s == 0)
end

-- Simplified service can use either body of the working pair, without a ratchet.
v.host = combine
position = {12, 0, 0}
request(own, "gearOil", "drain")
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
request(foreign, "gearOil", "drain")
request(own, "gearOil", "drain", plain)
request(own, "implementBearingLubrication", "drain")
request(own, filter, "drain")
request(own, "transmissionHydraulicOil", "drain")
v.stale = true
request(own, oil, "drain")
v.stale = false
v.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = true
request(own, oil, "drain")
v.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = false
combine.spec_AdvancedDamageSystem.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING}
request(own, oil, "drain")
combine.spec_AdvancedDamageSystem.workOrder = nil
combine.running = true
request(own, oil, "drain")
combine.running = false
v.host = nil
request(own, "gearOil", "drain")
assert(#broadcasts == 0 and gear.level == 1 and tank.level == 1)
v.host = combine
request(own, "gearOil", "drain")
assert(#broadcasts == 1 and broadcasts[1].vehicle == v and broadcasts[1].value == gear.level)
assert(math.abs(gear.level - 5 / 6) < 1e-6 and tank.level == 1)
syncState()
v.host = nil
local ratchet = {typeName = "ADS.adsRatchet"}
position = {P.getDrainPosition(v, oil)}
request(partner, oil, E.FIELD_DRAIN)
assert(#broadcasts == 1, "point drain requires a ratchet")
helper.tool = ratchet
position = {50, 0, 0}
request(partner, oil, E.FIELD_DRAIN)
assert(#broadcasts == 1, "ratchet must reach the actual plug")
position = {P.getDrainPosition(v, oil)}
request(partner, oil, E.FIELD_DRAIN)
assert(#broadcasts == 2 and math.abs(tank.level - 94 / 95) < 1e-6)

-- A pending turn belongs to one player, mount and plug. An early finish
-- waits for the server clock. A repeated finish cannot reopen the plug.
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
player.tool = ratchet
request(own, oil, E.BEGIN_SPILL_DRAIN)
v.host = combine
g_time = g_time + ADS_Config.SERVICE_POINTS.RATCHET.DURATION_MS
request(own, oil, E.SPILL_DRAIN)
assert(#flows == 0, "coupling changed during the turn")
local adapter = {spec_attachable = {}, spec_AdvancedDamageSystemImplement = {},
    spec_combine = {attachedCutters = {[v] = true}}, getAttacherVehicle = function(self) return self.tractor end}
local tractor = {spec_motorized = {}, spec_AdvancedDamageSystem = {}, getOwnerFarmId = owner,
    rootNode = 2, getIsADSExcluded = function() return false end, getIsMotorStarted = function() return false end}
tractor.spec_attacherJoints = {attachedImplements = {{object = adapter}}}
v.host, adapter.tractor = adapter, tractor
assert(ADS_Headers.getCombine(v) == tractor)
request(own, oil, E.BEGIN_SPILL_DRAIN)
adapter.tractor = nil
g_time = g_time + ADS_Config.SERVICE_POINTS.RATCHET.DURATION_MS
request(own, oil, E.SPILL_DRAIN)
assert(#flows == 0, "dropping the receiver cancels a pending drain")
v.host = combine
request(own, oil, E.BEGIN_SPILL_DRAIN)
request(partner, oil, E.BEGIN_SPILL_DRAIN)
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
request(partner, oil, E.FIELD_DRAIN)
assert(#broadcasts == 2, "immediate drain cannot bypass a pending turn")
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
request(own, oil, E.SPILL_DRAIN)
assert(#flows == 0)
g_time = g_time + ADS_Config.SERVICE_POINTS.RATCHET.DURATION_MS
request(partner, oil, E.SPILL_DRAIN)
assert(#flows == 0, "second player cannot take the plug")
ADS_FieldDrain.updateServer(1)
request(own, oil, E.SPILL_DRAIN)
assert(#flows == 1 and flows[1] > 0)
ADS_FieldDrain.updateServer(500)
assert(tank.level < 94 / 95 and tank.level > 0)
request(own, oil, E.BEGIN_SPILL_DRAIN)
g_time = g_time + ADS_Config.getRatchetCloseDurationMs()
request(own, oil, E.SPILL_DRAIN)
assert(flows[#flows] == -flows[1] and not ADS_FieldDrain.isActive(v, oil))
syncState()

-- Remove a fitted filter, then reinstall the same physical part in the empty slot.
local cfg, hand = ADS_Config.SERVICE_POINTS.FIELD_FILTER, ADS_Canisters.HAND_TOOL_SPEC_NAME
local loading, item, receipts = nil, nil, 0
ADS_SparePartsBox = {
    spawnBox = function(target, key, tier, options)
        assert(target == v and key == filter and loading == nil)
        loading = options.callback
        item = {state = {vehicleModel = v.configFileName, componentId = key, tier = tier,
            resource = options.partState.resource, isUsed = true}, delete = function(self) self.isDeleted = true end}
        return true
    end,
    getVehicleModelKey = function(target) return target.configFileName end,
    getState = function(part) return part.state end,
    isLooseFilter = function(part) return not part.isDeleted end,
    isReserved = function() return false end
}
ADS_ServiceMaterial = {consumeCost = function() return 0 end}
ADS_Maintenance.recordManualService = function(target, _, key)
    assert(target == v and key == filter)
    receipts = receipts + 1
end
ADS_Canisters.deleteProxyDeferred = function() end
ADS_CanisterEvent = {sendFeedback = function(conn, feedback)
    assert(conn == own and feedback == ADS_Canisters.FEEDBACK.INSTALL_SUCCESS)
end}
local pliers = {typeName = "ADS.adsFilterPliers", [hand] = {}}
player.tool, helper.tool = pliers, pliers
position = {P.getOffsetPosition(v, P.getFilterOffset(v, filter))}
slot.clogging = 0.3
request(foreign, filter, E.BEGIN_FILTER)
request(own, filter, E.BEGIN_FILTER, plain)
assert(not ADS_FieldFilters.isActive(v) and not ADS_FieldFilters.isActive(plain))
v.host, adapter.tractor = adapter, tractor
request(own, filter, E.BEGIN_FILTER)
assert(ADS_FieldFilters.isActive(v), "mounted header filter work starts")
adapter.tractor = nil
g_time = g_time + cfg.REMOVE_MS
request(own, filter, E.FINISH_FILTER)
assert(loading == nil and not ADS_FieldFilters.isActive(v), "dropping the receiver cancels filter work")
v.host = combine
request(partner, filter, E.BEGIN_FILTER)
grant = false
g_time = g_time + cfg.REMOVE_MS
ADS_FieldFilters.updateServer()
assert(not ADS_FieldFilters.isActive(v), "grant revoked while removing the filter")
grant = true
request(partner, filter, E.BEGIN_FILTER)
request(own, filter, E.BEGIN_FILTER)
g_time = g_time + cfg.REMOVE_MS
request(own, filter, E.FINISH_FILTER)
assert(loading == nil, "second player cannot take the filter")
request(partner, filter, E.FINISH_FILTER)
assert(loading and slot.installed)
v.host = nil
loading(item)
loading = nil
assert(item.isDeleted and slot.installed, "detach during spawn keeps installed part")
request(own, filter, E.BEGIN_FILTER)
g_time = g_time + cfg.REMOVE_MS
request(own, filter, E.FINISH_FILTER)
loading(item)
loading = nil
request(own, filter, E.FINISH_FILTER)
assert(not slot.installed and not item.isDeleted and not loading and #broadcasts == 3)
syncState()
player.tool = {[hand] = {vehicle = item, filterGripNode = 5}, getCarryingPlayer = function() return player end}
request(own, filter, E.BEGIN_FILTER)
g_time = g_time + cfg.INSTALL_MS
request(own, filter, E.FINISH_FILTER)
request(own, filter, E.FINISH_FILTER)
assert(slot.installed and item.isDeleted and receipts == 1 and math.abs(slot.clogging - 0.3) < 1e-6)
syncState()

-- The client can receive a receipt, a one-shot action and a vehicle update in
-- different frames. Keep the actual inspection rows open across those deliveries.
do
    g_i18n = {getText = function(_, key) return key end}
    dofile("gui/elements/ADS_ConsumableTooltip.lua")
    ADS_VehicleHubDialog = {closeWithMachine = function() return false end}
    dofile("gui/dialogs/ADS_InspectionDialog.lua")
    dofile("scripts/events/ADS_LogEntrySyncEvent.lua")
    ADS_InspectionDialog.superClass = function() return {update = function() end, onClose = function() end} end
    ADS_VehicleSummaryTooltip = {update = function() end, hide = function() end}
    local function list()
        return {changes = 0, updateView = function(self, slider, populate)
            assert(not slider and populate)
            self.changes = self.changes + 1
        end}
    end
    local screen = setmetatable({
        isDialogOpen = true, vehicle = combine, isImplement = false, builds = 0, summaries = 0,
        technicalFluidsList = list(), filtersList = list(), lubricationList = list(),
        updateFluidConditionTooltip = function() end
    }, {__index = ADS_InspectionDialog})
    ADS_InspectionDialog.INSTANCE = screen
    local function find(rows, key)
        for _, row in ipairs(rows) do if row.consumableKey == key then return row end end
        error(key)
    end
    function screen:updateScreen()
        self.builds = self.builds + 1
        if self.isImplement then
            self.headerOwner = self.vehicle
            self.inspectionStateRevision = ADS_Workshop.getRevision()
            self:updateImplementRows()
        else
            self.headerOwner = ADS_Maintenance.getWorkshopHeader(self.vehicle)
            self.technicalFluidsData, self.filtersData, self.lubricationData, self.findingsData = {}, {}, {}, {}
        end
        if self.headerOwner then self:appendHeaderRows(self.headerOwner) end
    end
    function screen:updateInspectionSummary(readingsOnly)
        assert(readingsOnly)
        self.summaries = self.summaries + 1
        self.summary = self:getInspectionSummary()
    end
    local server = {getIsServer = function() return true end}
    local function action(target, key, op, value)
        ADS_ConsumableActionSyncEvent.new(target, key, op, value):run(server)
    end
    local function receipt(target)
        local entry = ADS_Utils.serializeMaintenanceLogEntry({id = 1, targetId = target or "gearOil"})
        ADS_LogEntrySyncEvent.new(client, entry, false, true):run(server)
    end
    client.host, combine.spec_combine.attachedCutters = combine, {[client] = true}
    client.getFullName = function(self) return "MacDon " .. self:getName() end
    client.spec_AdvancedDamageSystemImplement.maintenanceLog = {}
    screen:updateScreen()
    local fluid = find(screen.technicalFluidsData, "gearOil")
    local headerHydraulics = find(screen.technicalFluidsData, oil)
    assert(fluid.sizeBadge.text == client:getName() and headerHydraulics.sizeBadge.text == client:getName())
    assert(ADS_Utils.getVehicleNameBadge(client).text == client:getFullName())
    local element = find(screen.filtersData, filter)
    local tightness = find(screen.lubricationData, "implementFasteners")
    local unit = " ads_ws_hours_unit"
    assert(fluid.replacement == "0.0" .. unit and headerHydraulics.replacement == "0.0" .. unit)
    assert(element.replacement == "0.0" .. unit)
    local initialVolume = fluid.capacity
    screen.hoveredFluidConditionRow = fluid
    action(client, "gearOil", "drain", 0.25)
    receipt()
    ADS_ConsumableActionEvent.refreshDialogs(client)
    screen:update(16)
    assert(fluid.value == 0.25 and fluid.capacity ~= initialVolume and screen.hoveredFluidConditionRow == nil)
    assert(screen.technicalFluidsList.changes == 1 and screen.summaries == 1 and screen.builds == 1)
    assert(screen.summary == "critical")
    action(client, filter, "remove")
    screen:update(16)
    assert(not element.installed and element.conditionStatusKey == "ads_inspection_status_dismantled")
    assert(element.replacement == "-")
    receipt()
    assert(screen.headerRefreshPending, "a receipt requests a fresh reading on the current header")
    screen:update(16)
    assert(screen.summaries == 2, "a log entry cannot substitute for the live state")
    gear.level = 0.25
    assert(C.addFluidVolume(v, "gearOil", 4.5, "PREMIUM") > 0)
    v.operatingTime = 2 * 3600000
    assert(C.replaceConsumable(v, filter, "PREMIUM"))
    client.operatingTime = 2.5 * 3600000
    v.spec_AdvancedDamageSystemImplement.consumables.implementFasteners.level = 0.45
    C.raiseDirty(v)
    syncState()
    screen:update(250)
    assert(fluid.value == 1 and fluid.capacity ~= initialVolume and element.installed)
    assert(element.conditionStatusKey == "ads_inspection_status_requires_disassembly" and element.replacement == "0.5" .. unit)
    assert(element.tierBadge.text == ADS_Utils.getTierBadge("consumable", "PREMIUM", filter).text)
    assert(tightness.conditionStatusKey == P.getFastenersCondition(0.45))
    assert(screen.summaries == 3 and screen.filtersList.changes == 2 and screen.technicalFluidsList.changes == 2)
    receipt()
    for _ = 1, 20 do screen:update(250) end
    assert(screen.summaries == 3 and screen.builds == 1, "late and repeated receipts preserve the rows")
    action(client, "gearOil", "drain", 0.2)
    client.host, plain.host, combine.spec_combine.attachedCutters = nil, combine, {[plain] = true}
    screen:update(16)
    assert(screen.headerOwner == plain and screen.builds == 2 and fluid.value == 1)
    action(client, "gearOil", "drain", 0.1)
    receipt()
    assert(not screen.headerRefreshPending, "late messages from the old header must be ignored")
    screen:update(250)
    assert(screen.headerOwner == plain and screen.builds == 2 and screen.summaries == 3)
    screen.vehicle, screen.isImplement = client, true
    screen:updateScreen()
    local compactFilter = find(screen.lubricationData, filter)
    local compactBolts = find(screen.lubricationData, "implementFasteners")
    action(client, filter, "remove")
    assert(C.tightenFasteners(v, "implementFasteners"))
    slot.installed = false
    syncState()
    screen:update(16)
    assert(not compactFilter.installed and compactBolts.conditionStatusKey == P.getFastenersCondition(1))
    assert(compactBolts.replacement ~= "-")
    assert(screen.builds == 3 and screen.summaries == 4)
    receipt(filter)
    screen:update(16)
    assert(screen.builds == 3 and screen.summaries == 4)
    receipt("headerKnife")
    assert(screen.builds == 4, "component work still refreshes detached inspection findings")
    -- On a listen host there is no incoming stream for the local vehicle.
    screen.vehicle = v
    screen:updateScreen()
    local hydraulic = find(screen.technicalFluidsData, oil)
    tank.level, tank.quality = 1, 0.35
    ADS_ConsumableActionEvent.refreshDialogs(v)
    screen:update(16)
    assert(hydraulic.value == 1 and hydraulic.conditionStatusKey == "ads_inspection_status_hydraulic_fluid_contaminated")
    tank.quality = 1
    screen:update(250)
    assert(hydraulic.conditionStatusKey == "ads_inspection_status_serviceable")
    assert(screen.builds == 5 and screen.summaries == 6)
    ADS_ConsumableActionEvent.refreshDialogs(v)
    assert(screen.headerRefreshPending)
    screen:onClose()
    assert(not screen.headerOwner and not screen.headerRefreshPending)
end

-- A configured header uses the same hose tool as powered vehicles, and its
-- gearbox selector does not change the separate hydraulic point.
do
    dofile("scripts/items/ADS_DrainHose.lua")
    local headerVehicle = header("macDon/fd250/fd250")
    local profile, setup, hose = ADS_VehicleProfile, ADS_VehicleSetup, ADS_DrainHose
    local key = profile.getCatalogKey(headerVehicle)
    assert(not hose.hasHoses(headerVehicle), "header defaults to plugs")
    setup.applyModelValues(key, {["servicePoints.gearOilHose"] = true})
    profile.resolveImplementProfile(headerVehicle)
    assert(hose.hasHoses(headerVehicle) and hose.getOffset(headerVehicle, "gearOil") ~= nil)
    assert(not hose.hasHose(headerVehicle, "hydraulicOil"), "gearbox method is independent of hydraulics")
    assert(P.getDrainBlockKey(headerVehicle, player, "gearOil") == "ads_service_point_unavailable",
        "the ratchet cannot open a hose-equipped point")
    setup.applyModelValues(key, {})
    profile.resolveImplementProfile(headerVehicle)
    assert(not hose.hasHoses(headerVehicle), "clearing the setting restores the plug")
end

-- Reuse the request, loose filter and replication fixtures with a KDD and
-- its own client replica. Only the mower's inspection reach grants access.
do
    local path = "samasz/kdd941STH/kdd941STH"
    v, client = workingUnit(path, true), workingUnit(path, true)
    client.isServer = false
    v.size = {width = 3.05, length = 4.5, height = 3}
    oil, filter = C.getHydraulicOilKey(v)
    gear, tank, slot = C.getConsumableState(v, "gearOil"), C.getConsumableState(v, oil), C.getConsumableState(v, filter)
    assert(gear and tank and slot and ADS_Mowers.getProfile(v) and not ADS_Headers.getProfile(v))
    local simple = workingUnit("kuhn/gmd3123F/gmd3123F", true)
    local tow = {spec_motorized = {}, spec_AdvancedDamageSystem = {}, rootNode = 2,
        getIsMotorStarted = function(self) return self.running end}
    v.host, player.tool, g_localPlayer = tow, nil, player
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
    position = {12, 0, 0}
    assert(not E.send(v, "gearOil", "drain", 1), "standing at the tractor is insufficient")
    position = {0, 0, 0}
    assert(not E.send(simple, oil, "drain", 1) and not E.send(simple, filter, E.BEGIN_FILTER))
    assert(not E.send(v, "motorOil", "drain", 1) and not E.send(v, "oilFilter", E.BEGIN_FILTER))
    request(foreign, "gearOil", "drain")
    tow.running = true
    request(own, "gearOil", "drain")
    tow.running = false
    local spec = v.spec_AdvancedDamageSystemImplement
    spec.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING}
    request(own, "gearOil", "drain")
    spec.workOrder = nil
    assert(gear.level == 1 and tank.level == 1)
    dofile("gui/dialogs/ADS_DrainFluidDialog.lua")
    local dialog = {close = function() end, updateContent = function(self) self.selectedLiters = 1 end}
    ADS_DrainFluidDialog.INSTANCE = dialog
    g_gui = {showDialog = function() end}
    ADS_DrainFluidDialog.show(v, "gearOil", "Gear oil")
    v.host = nil
    ADS_DrainFluidDialog.onClickDrain(dialog)
    assert(gear.level == 1, "stale report confirmation after detachment")
    v.host = tow
    assert(E.send(v, "gearOil", "drain", 1), "host inspection drain")
    assert(math.abs(gear.level - 11 / 12) < 1e-6 and tank.level == 1 and broadcasts[#broadcasts].vehicle == v)
    syncState()

    player.tool = ratchet
    position = {P.getDrainPosition(v, oil)}
    request(own, oil, E.FIELD_DRAIN)
    assert(math.abs(tank.level - 32 / 33) < 1e-6, "simplified ratchet drain on mower tank")
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
    assert(E.send(v, oil, E.BEGIN_SPILL_DRAIN))
    v.host = nil
    g_time = g_time + ADS_Config.SERVICE_POINTS.RATCHET.DURATION_MS
    assert(not E.send(v, oil, E.SPILL_DRAIN), "detaching cancels pending plug")
    assert(not ADS_FieldDrain.isActive(v, oil))
    request(own, oil, E.BEGIN_SPILL_DRAIN)
    g_time = g_time + ADS_Config.SERVICE_POINTS.RATCHET.DURATION_MS
    request(own, oil, E.SPILL_DRAIN)
    assert(ADS_FieldDrain.isActive(v, oil))
    ADS_FieldDrain.updateServer(500)
    request(own, oil, E.BEGIN_SPILL_DRAIN)
    g_time = g_time + ADS_Config.getRatchetCloseDurationMs()
    request(own, oil, E.SPILL_DRAIN)
    assert(not ADS_FieldDrain.isActive(v, oil) and tank.level < 32 / 33 and tank.level > 0)
    syncState()

    v.host, player.tool = tow, pliers
    position = {P.getOffsetPosition(v, P.getFilterOffset(v, filter))}
    tow.running = true
    request(own, filter, E.BEGIN_FILTER)
    assert(C.getPartRemoveBlockReason(v, filter, player) == C.PART_BLOCK_REASONS.ENGINE_RUNNING,
        "inspection removal also checks the carrier")
    tow.running = false
    assert(not ADS_FieldFilters.isActive(v))
    request(own, filter, E.BEGIN_FILTER)
    assert(ADS_FieldFilters.isActive(v), "mounted KDD accepts pliers")
    g_time = g_time + cfg.REMOVE_MS
    request(own, filter, E.FINISH_FILTER)
    assert(loading and slot.installed)
    loading(item)
    loading = nil
    assert(not slot.installed and not item.isDeleted)
    syncState()
    local order = {{componentId = filter, tier = "OEM", count = 1}}
    local storeItem = {xmlFilename = v.configFileName, price = 70500}
    g_storeManager = {getItemByXMLFilename = function(_, filename)
        if filename == v.configFileName then return storeItem end
    end}
    local target = ADS_PartsShop.getModelTarget(v)
    local total = ADS_PartsShop.quoteOrder(v, order, target)
    assert(total and total > 0 and total == ADS_PartsShop.quoteOrder(nil, order, target),
        "a matching replacement filter is sold for the KDD")
    assert(not ADS_PartsShop.quoteOrder(simple, order, target), "no filter on the simple mower")
    local removed = item
    item = {state = {vehicleModel = simple.configFileName, componentId = filter, tier = "OEM"}, delete = removed.delete}
    player.tool = {[hand] = {vehicle = item, filterGripNode = 5}, getCarryingPlayer = function() return player end}
    request(own, filter, E.BEGIN_FILTER)
    assert(not ADS_FieldFilters.isActive(v), "a filter for a different model cannot be installed")
    item.state.vehicleModel = v.configFileName
    local server, sent = g_server, nil
    g_server = nil
    g_client = {getServerConnection = function() return {sendEvent = function(_, event) sent = event end} end}
    assert(E.send(v, filter, E.BEGIN_FILTER) and sent and sent.vehicle == v)
    g_server, g_client = server, nil
    sent:run(own)
    g_time = g_time + cfg.INSTALL_MS
    request(own, filter, E.FINISH_FILTER)
    assert(slot.installed and item.isDeleted and not removed.isDeleted and receipts == 2)
    syncState()
end
