local files, failedSave = {}, nil
local root = "servicePoints"
local path = "profile/modSettings/ADS/" .. root .. ".xml"
local function document(values, filename)
    return {
        hasProperty = function(_, prefix)
            for key in pairs(values) do
                if key:sub(1, #prefix + 1) == prefix .. "#" then return true end
            end
            return false
        end,
        getInt = function(_, key) return values[key] end,
        getString = function(_, key) return values[key] end,
        setInt = function(_, key, value) values[key] = value end,
        setString = function(_, key, value) values[key] = value end,
        save = function()
            files[filename] = values
            if failedSave == filename then
                files[filename] = {}
                failedSave = nil
                return false
            end
        end,
        delete = function() end
    }
end
XMLFile = {
    loadIfExists = function(_, filename)
        if files[filename] ~= nil and next(files[filename]) ~= nil then return document(files[filename]) end
    end,
    create = function(_, filename, expectedRoot)
        assert(expectedRoot == root)
        return document({}, filename)
    end
}
function fileExists(filename) return files[filename] ~= nil end
function getUserProfileAppPath() return "profile/" end
function createFolder(folder)
    assert(folder == "profile/modSettings/ADS/" or folder == "profile/modSettings/ADS/exports/")
end
ADS_Config = {sharedSettingsDirectory = "modSettings/ADS/"}
ADS_VehicleProfile = {getCatalogKey = function(vehicle) return vehicle.model end}
local nodes = {[5] = {parent = 3, name = "filler"}, [3] = {parent = 99, name = "rearFrame"}}
function getRootNode() return 99 end
function getName(node) return nodes[node].name end
function getParent(node) return nodes[node].parent end
function getNumOfChildren(node) return node == 3 and 1 or 0 end
function getChildAt(node, index)
    assert(node == 3 and index == 0)
    return 5
end
function localToLocal(_, _, x, y, z) return x, y, z end

local function switchMission(multiplayer)
    g_currentMission = {
        missionDynamicInfo = {isMultiplayer = multiplayer},
        getIsServer = function() return true end
    }
end

g_currentModDirectory = ""
dofile("scripts/core/ADS_ServicePointOverrides.lua")
local overrides = ADS_ServicePointOverrides
local model = "basegame:data/vehicles/example.xml"
local first = {model = model, rootNode = 1, components = {{node = 1}, {node = 3}},
    configurations = {motor = 1, wheel = 2, baseColor = 3}}
local peer = {model = model, rootNode = 2, components = first.components,
    configurations = {wheel = 2, motor = 1, baseColor = 5}}
local variant = {model = model, rootNode = 2, configurations = {wheel = 2, motor = 2}}
local plug = overrides.pointId("drain", "motorOil", "plug")
local fill = overrides.pointId("fluid", "motorOil", "fill")
local published = overrides.pointId("zone", "catalogOnly", "marker")
local originalCatalog = {[root .. "#version"] = 1}
for i, scope in ipairs({"*", "motor=1;wheel=2"}) do
    local entry = string.format("%s.model(%d)", root, i - 1)
    originalCatalog[entry .. "#key"] = model
    originalCatalog[entry .. "#variant"] = scope
    local point = entry .. ".point(0)"
    originalCatalog[point .. "#id"] = published
    originalCatalog[point .. "#anchor"] = "root"
    originalCatalog[point .. "#x"] = tostring(i)
    originalCatalog[point .. "#y"], originalCatalog[point .. "#z"] = "0", "0"
end
files["xml/servicePoints.xml"] = originalCatalog
local plain = {1, 2, 3}
local exterior = {1, 2, 3, node = 5, exteriorSide = 1, exteriorReach = {4, 2, 3, exteriorSide = 1}}
switchMission(false)
local anchor = assert(overrides.getAnchor(first, 5))
assert(overrides.canSave(first) and overrides.sameProfile(first, peer) and not overrides.sameProfile(first, variant))
assert(overrides.save(first, {[plug] = {7, 8, 9, anchor = "root"}, [fill] = {-1, 2, 3, anchor = anchor}}))
assert(files[path][root .. ".model(0)#variant"] == "motor=1;wheel=2")
assert(overrides.resolve(peer, plug, plain)[1] == 7)
assert(overrides.resolve(variant, plug, plain) == plain)
assert(overrides.resolve(first, published, plain)[1] == 2)
assert(overrides.resolve(variant, published, plain)[1] == 1)
local applied = overrides.resolve(first, fill, exterior)
assert(applied[1] == -1 and applied.node == 5 and applied.exteriorSide == -1)
assert(exterior[1] == 1 and exterior.exteriorSide == 1)
assert(applied.exteriorReach == nil and exterior.exteriorReach[1] == 4, "edits replace only the resolved approach")
assert(applied.edited and exterior.edited == nil, "only the resolved copy is marked as placed by the player")

switchMission(false)
assert(overrides.resolve(first, plug, plain)[2] == 8)
nodes[5].name = "replacedFiller"
assert(overrides.resolve(first, fill, exterior) == exterior)
nodes[5].name = "filler"
assert(overrides.save(variant, {[plug] = {4, 5, 6, anchor = "root"}}))
failedSave = path
assert(not overrides.save(first, {[plug] = false}))
assert(overrides.resolve(first, plug, plain)[1] == 7)
switchMission(false)
assert(overrides.resolve(first, plug, plain)[1] == 7)
assert(overrides.resolve(variant, plug, plain)[1] == 4)
assert(overrides.save(first, {[plug] = false}))
assert(overrides.getSaved(first, fill) ~= nil)
assert(overrides.resolve(first, plug, plain) == plain)
assert(overrides.resolve(variant, plug, plain)[2] == 5)

assert(overrides.save(first, {[published] = {23, 24, 25, anchor = "root"}}))
assert(overrides.resolve(first, published, plain)[1] == 23)
assert(overrides.resolve(first, published, plain, true)[1] == 2)
assert(overrides.save(first, {[published] = false}))
assert(overrides.resolve(first, published, plain)[1] == 2)
local singleExport = assert(overrides.export(first))
assert(overrides.export() == nil, "export requires a vehicle")
local variantExport = assert(overrides.export(variant))
assert(singleExport == "profile/modSettings/ADS/exports/servicePointsExport.xml")
assert(variantExport == "profile/modSettings/ADS/exports/servicePointsExport-2.xml")
assert(files[singleExport][root .. ".model(0)#variant"] == "motor=1;wheel=2")
assert(files[singleExport][root .. ".model(0).point(0)#id"] == fill)
assert(files[singleExport][root .. ".model(0).point(1)#id"] == nil)
assert(files[singleExport][root .. ".model(1)#key"] == nil)
assert(files[variantExport][root .. ".model(0)#variant"] == "motor=2;wheel=2")
assert(files[variantExport][root .. ".model(1)#key"] == nil)
assert(files["xml/servicePoints.xml"] == originalCatalog)

switchMission(true)
assert(overrides.canSave(first), "multiplayer hosts have a separate authority file")
assert(overrides.resolve(variant, plug, plain) == plain)
assert(overrides.resolve(first, published, plain)[1] == 2)
assert(overrides.export(first) == nil)
assert(files["profile/modSettings/ADS/servicePointsServer.xml"] == nil)
switchMission(false)
assert(overrides.resolve(variant, plug, plain)[1] == 4)

-- A saved outlet, access point and plug travel through their normal gameplay
-- getters independently, as do the other point families supported by Save.
g_currentModName = "ADS_TEST"
dofile("scripts/ADS_Config.lua")
ADS_Config.sharedSettingsDirectory = "modSettings/ADS/"
AdvancedDamageSystem = {getVehicleCapabilities = function() end, hasStoreCategory = function() return false end}
local catalog = {
    ["servicePoints.motorOilDrain"] = {0, 0.6, 1},
    ["servicePoints.motorOilMarker"] = {0, 0.7, 1},
    ["servicePoints.motorOilFill"] = {0, 0.8, 1}
}
ADS_VehicleProfile.getCatalogValue = function(_, key) return catalog[key] end
ADS_VehicleProfile.getFluidCapacityFamily = function() return "other" end
ADS_Consumables = {isConsumableApplicable = function(_, key) return key == "motorOil" or key == "oilFilter" end}
ADS_Maintenance = {getInspectionZones = function() return {{id = "testZone", definition = {}}} end}
first.spec_AdvancedDamageSystem = {consumables = {}, adsVehicleCapabilities = {}}
first.size = {width = 2, height = 2, length = 3}
dofile("scripts/items/ADS_Cables.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
local points = ADS_ServicePoints
local changes = {}
local function set(family, key, role, x)
    changes[overrides.pointId(family, key, role)] = {x, 0.5, 0, anchor = "root"}
end
set("drain", "motorOil", "plug", 1)
set("drain", "motorOil", "outlet", 2)
set("drain", "motorOil", "marker", 3)
set("drain", "motorOil", "reach", 4)
set("fluid", "motorOil", "check", 5)
set("fluid", "motorOil", "fill", 6)
set("fluid", "motorOil", "opening", 7)
set("filter", "oilFilter", "marker", 8)
set("filter", "oilFilter", "reach", 9)
set("filter", "oilFilter", "body", 10)
set("zone", "testZone", "marker", 11)
assert(overrides.save(first, changes))
assert(points.getDrainOffset(first, "motorOil")[1] == 1)
assert(points.getDrainOutletOffset(first, "motorOil")[1] == 2)
local marker, reach = points.getDrainInteractionOffset(first, "motorOil")
assert(marker[1] == 3 and reach[1] == 4)
assert(points.getInspectionFluidOffset(first, "motorOil", true)[1] == 5)
assert(points.getInspectionFluidOffset(first, "motorOil")[1] == 6)
assert(points.getFluidAccessOffset(first, "motorOil")[1] == 7)
marker, reach = points.getFilterInteractionOffset(first, "oilFilter")
assert(marker[1] == 8 and reach[1] == 9)
assert(points.getFilterOffset(first, "oilFilter")[1] == 10)
assert(points.getInspectionZoneOffset(first, "testZone")[1] == 11)
assert(points.getInspectionFluidOffset(first, "motorOil", true, true)[1] == 0)
assert(points.getInspectionZoneOffset(first, "testZone", true)[1] ~= 11)

assert(overrides.save(first, nil))
assert(overrides.resolve(first, published, plain)[1] == 2)
assert(points.getDrainOutletOffset(first, "motorOil")[1] == 0)
assert(overrides.resolve(variant, plug, plain)[1] == 4)
assert(not overrides.canExport(first) and overrides.canExport(variant))

-- A newer format must survive opening the editor with an older release.
files[path][root .. "#version"] = 2
switchMission(false)
assert(not overrides.canSave(first))
assert(overrides.resolve(first, fill, exterior) == exterior)
assert(files[path][root .. "#version"] == 2)

-- Use the real event serializer and handlers with isolated server/client
-- mission states. The mock transport records stream types and bit widths.
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
local function write(stream, kind, value)
    stream[#stream + 1] = {kind, value}
end
local function read(stream, kind)
    stream.index = (stream.index or 0) + 1
    local token = assert(stream[stream.index], "read past the end of the network stream")
    assert(token[1] == kind, "read and write must use the same stream type")
    return token[2]
end
function streamWriteUIntN(stream, value, bits) write(stream, bits, value) end
function streamReadUIntN(stream, bits) return read(stream, bits) end
function streamWriteInt32(stream, value) write(stream, "integer", value) end
function streamReadInt32(stream) return read(stream, "integer") end
function streamWriteString(stream, value) write(stream, "string", value) end
function streamReadString(stream) return read(stream, "string") end
function streamWriteBool(stream, value) write(stream, "boolean", value) end
function streamReadBool(stream) return read(stream, "boolean") end
NetworkUtil = {
    writeNodeObject = function(stream, vehicle) write(stream, "vehicle", vehicle) end,
    readNodeObject = function(stream) return read(stream, "vehicle") end
}
local requester = {admin = false, getIsServer = function() return false end}
function requester:sendEvent(event) self.reply = event end
local server = {getIsServer = function() return true end}
ADS_Utils = {getConnectionUser = function(connection)
    return {getIsMasterUser = function() return connection.admin end}
end}
function entityExists(node) return node == first.rootNode or node == peer.rootNode or nodes[node] ~= nil end
local active
peer.spec_AdvancedDamageSystem = {adsVehicleCapabilities = {}}
ADS_Main = {vehicles = {primary = first, secondary = peer}}
ADS_FieldDrain = {isActive = function(vehicle) return vehicle == active end}
ADS_FieldFilters = {isActive = function() return false end}
local broadcast
g_server = {broadcastEvent = function(_, event) broadcast = event end}
g_dedicatedServer = {}
dofile("scripts/events/ADS_ServicePointOverridesEvent.lua")
local event = ADS_ServicePointOverridesEvent
local function deliver(message, sender)
    local stream = {}
    message:writeStream(stream, sender)
    event.emptyNew():readStream(stream, sender)
    assert(stream.index == #stream)
end
local serverPath = "profile/modSettings/ADS/servicePointsServer.xml"
switchMission(true)
local scope, revision = overrides.getEditVersion(first)
-- A mixed edit travels through the actual server whitelist, XML, broadcast,
-- late join and reset. The gun and the visual check can have distinct positions.
function localToWorld(_, x, y, z) return x, y, z end
function worldToLocal(_, x, y, z) return x, y, z end
function getWorldTranslation(node) assert(node == 5); return 1, 0.5, 0 end
AdvancedDamageSystem.getVehicleCapability = function(_, key) return key == "requiresLubrication" end
ADS_Consumables.isConsumableApplicable = function(_, key)
    return key == "motorOil" or key == "chassisLubrication" or key == "battery"
end
first.spec_AdvancedDamageSystem.adsVehicleCapabilities.requiresBlowOut = true
catalog["servicePoints.chassisLubricationMarker"] = {0.8, 0.6, 1}
catalog["servicePoints.batteryMarker"] = {0.6, 0.7, 0}
ADS_VehicleProfile.hasServiceAir = function() return true end
ADS_VehicleProfile.hasEngineBlockHeater = function(vehicle) return vehicle.heater end
local socketId = "electrical/blockHeater/socket"
-- This coupling is a live transform outside the vehicle's component hierarchy.
nodes[6] = {parent = 99, name = "coupling"}
first.spec_connectionHoses = {targetNodesByType = {airDoubleRed = {{node = 6}}}}
ADS_VehicleProfile.getRadiatorFanDustEmitters = function()
    return nil, nil, {{node = 3, offset = {0, 0.9, 0.5}}}
end
ADS_FieldServiceSkid = {getDieselTank = function() return 1, 5 end}
points.getVisualFindings = function() return {{componentId = "alternator"}} end
points.resetGeometryCache(first)
local originalRadius = points.getBlowOutZones(first).radiator[2].radius
local remoteChanges = {
    [plug] = {0.12345678912345678, 0.6, 1, anchor = "root"},
    ["manual/inspection/marker"] = {2, 1, 0, anchor = "root"},
    ["manual/battery/marker"] = {3, 1, 0, anchor = "root"},
    ["grease/chassisLubrication/check"] = {4, 1, 0, anchor = "root"},
    ["grease/chassisLubrication/marker"] = {5, 1, 0, anchor = "root"},
    ["air/supply/marker"] = {6, 1, 0, anchor = "root/external"},
    [socketId] = {-1, 1.25, 0.4, anchor = "root"},
    ["fuel/diesel/fill"] = {7, 1, 0, anchor = anchor},
    ["blowOut/radiator/1"] = {0, 1, -8, anchor = "root"},
    ["blowOut/radiator/2"] = {9, 1, 0, anchor = overrides.getAnchor(first, 3)},
    ["blowOut/airIntake/1"] = {10, 1, 0, anchor = "root"},
    ["finding/alternator/marker"] = {11, 1, 0, anchor = "root"}
}
local function verifyMixedEdit()
    assert(points.getInspectionOffset(first)[1] == 2)
    local battery, batteryReach = points.getInspectionPointOffset(first, "battery")
    assert(battery[1] == 3 and batteryReach == battery)
    local check, access = points.getInspectionPointOffset(first, "chassisLubrication", true)
    assert(check[1] == 4 and access[1] == 5)
    assert(points.getLubricationPointOffset(first, "chassisLubrication")[1] == 5)
    assert(points.isLubricationPointWithinReach(first, "chassisLubrication", 5, 1, 0))
    assert(not points.isLubricationPointWithinReach(first, "chassisLubrication", 0.8, 0.6, 1))
    local socket, automatic = points.getHeaterSocketOffset(first)
    assert(not automatic and socket[1] == -1 and socket[2] == 1.25 and socket[3] == 0.4)
    assert(select(2, points.getEditableOffset(first, socketId)), "editor defaults ignore the personal override")
    assert(points.getHeaterSocketOffset(first) == socket)
    local supply = points.getAirSupplyOffset(first)
    assert(supply[1] == 6 and supply.node == first.rootNode and supply.saveAnchor == "root/external")
    assert(points.getEditableOffset(first, "air/supply/marker").node == 6)
    assert(points.getFuelInteractionOffset(first, 5)[1] == 7)
    local zones = points.getBlowOutZones(first)
    assert(zones.sides[1] == "rear" and zones.radiator[2].radius == originalRadius)
    assert(zones.radiator[2].offset.node == 3 and zones.radiator[2].source == "fan")
    assert(points.getBlowOutZoneAt(first, 9, 1, 0) == "radiator")
    assert(points.getBlowOutZoneAt(first, 10, 1, 0) == "airIntake")
    assert(points.getFindingOffset(first, "alternator")[1] == 11)
    assert(points.getEditableOffset(first, "grease/chassisLubrication/marker")[1] == 0.8)
    assert(points.getEditableOffset(first, "blowOut/radiator/2")[1] == 0)
end
for _, id in ipairs({"manual/unknown/marker", "finding/unknown/marker", "grease/battery/marker",
        "blowOut/radiator/3", "blowOut/radiator/01", "fuel/petrol/fill"}) do
    assert(points.getEditableOffset(first, id) == nil, id)
end
deliver(event.newRequest(first, scope, revision, remoteChanges, 1), requester)
assert(requester.reply.result == overrides.RESULT.DENIED and files[serverPath] == nil and broadcast == nil)
requester.admin = true
deliver(event.newRequest(first, scope, revision, remoteChanges, 2), server)
assert(files[serverPath] == nil, "requests from the server direction must be ignored")
deliver(event.newRequest(first, scope .. ";wheel=99", revision, remoteChanges, 3), requester)
assert(requester.reply.result == overrides.RESULT.STALE)
first.configurations.motor = 3
deliver(event.newRequest(first, scope, revision, remoteChanges, 3), requester)
assert(requester.reply.result == overrides.RESULT.STALE, "a stale variant must be rejected even if its table was reused")
first.configurations.motor = 1
deliver(event.newRequest(first, scope, revision, {[plug] = {2, 0, 0, anchor = anchor}}, 4), requester)
assert(requester.reply.result == overrides.RESULT.INVALID, "the server validates the base vehicle anchor")
deliver(event.newRequest(first, scope, revision, {["air/outlet/marker"] = {2, 0, 0, anchor = "root"}}, 5), requester)
assert(requester.reply.result == overrides.RESULT.INVALID, "unsupported points cannot be added remotely")
assert(points.getEditableOffset(first, socketId) == nil)
deliver(event.newRequest(first, scope, revision, {[socketId] = remoteChanges[socketId]}, 5), requester)
assert(requester.reply.result == overrides.RESULT.INVALID, "a heater must be installed to edit its socket")
first.heater = true
assert(select(2, points.getHeaterSocketOffset(first)))
active = peer
deliver(event.newRequest(first, scope, revision, remoteChanges, 6), requester)
assert(requester.reply.result == overrides.RESULT.BUSY and files[serverPath] == nil)
active = nil
deliver(event.newRequest(first, scope, revision, remoteChanges, 7), requester)
assert(requester.reply.result == overrides.RESULT.OK and requester.reply.revision == 1 and files[serverPath] ~= nil)
assert(points.getDrainOffset(first, "motorOil")[1] == remoteChanges[plug][1])
assert(points.getDrainOffset(peer, "motorOil")[1] == remoteChanges[plug][1])
verifyMixedEdit()
local applied, appliedReply = assert(broadcast), requester.reply
deliver(event.newRequest(first, scope, revision, nil, 8), requester)
assert(requester.reply.result == overrides.RESULT.STALE and broadcast == applied)
requester.admin = false
deliver(event.newRequest(first, scope, 1, nil, 9), requester)
assert(requester.reply.result == overrides.RESULT.DENIED)
requester.admin = true
failedSave = serverPath
deliver(event.newRequest(first, scope, 1, nil, 10), requester)
assert(requester.reply.result == overrides.RESULT.FAILED and broadcast == applied)
assert(select(2, overrides.getEditVersion(first)) == 1)

-- Restarting the authority loads its file without borrowing single-player data.
switchMission(true)
assert(points.getDrainOffset(first, "motorOil")[1] == remoteChanges[plug][1])
assert(files[path][root .. "#version"] == 2)
points.resetGeometryCache(first)
verifyMixedEdit()
local initial = {}
overrides.synchronize({sendEvent = function(_, message) initial[#initial + 1] = message end})
assert(#initial == 2)
deliver(event.newRequest(first, scope, 0, nil, 11), requester)
assert(requester.reply.result == overrides.RESULT.OK and requester.reply.revision == 1)
local cleared = assert(broadcast)
local joinedAfterReset = {}
overrides.synchronize({sendEvent = function(_, message) joinedAfterReset[#joinedAfterReset + 1] = message end})
assert(#joinedAfterReset == 2, "late clients need the reset revision even when the profile is empty")

local observed
local function connectClient(admin)
    g_dedicatedServer, g_server = nil, nil
    g_currentMission = {
        isMasterUser = admin, missionDynamicInfo = {isMultiplayer = true},
        getIsServer = function() return false end
    }
    ADS_PointEditor = {
        onChangeResult = function(id, result, newRevision) observed = {id, result, newRevision} end
    }
end
connectClient(false)
deliver(applied, requester)
assert(points.getDrainOffset(first, "motorOil")[1] == 0, "client-originated snapshot is ignored")
deliver(appliedReply, requester)
assert(observed == nil, "client-originated results are ignored")
deliver(applied, server)
assert(points.getDrainOffset(first, "motorOil")[1] == remoteChanges[plug][1])
deliver(appliedReply, server)
assert(observed[1] == 7 and observed[2] == overrides.RESULT.OK and observed[3] == 1)
assert(not overrides.canSave(first) and overrides.export(first) == nil, "ordinary players only consume server positions")
assert(overrides.requestChange(first, scope, 1, nil, 12) == overrides.RESULT.DENIED)
connectClient(true)
deliver(initial[1], server)
assert(not overrides.canSave(first), "an administrator must wait for the initial snapshot")
deliver(initial[2], requester)
assert(not overrides.canSave(first), "a client cannot mark synchronization complete")
deliver(initial[2], server)
assert(overrides.canSave(first) and points.getDrainOffset(first, "motorOil")[1] == remoteChanges[plug][1])
verifyMixedEdit()
assert(not overrides.save(first, nil), "a connected administrator must request the server write")
local outgoing
local beforeRequest = files[serverPath]
g_client = {getServerConnection = function()
    return {sendEvent = function(_, message) outgoing = message end}
end}
assert(overrides.requestChange(first, scope, 0, nil, 13) == nil)
assert(outgoing.vehicle == first and outgoing.points == nil and outgoing.requestId == 13)
assert(files[serverPath] == beforeRequest and points.getDrainOffset(first, "motorOil")[1] == remoteChanges[plug][1])
deliver(cleared, server)
assert(select(2, points.getHeaterSocketOffset(first)), "reset restores automatic attachment on the client")
assert(points.getLubricationPointOffset(first, "chassisLubrication")[1] == 0.8)
assert(points.getBlowOutZones(first).radiator[2].offset[1] == 0)
deliver(initial[1], server)
assert(points.getDrainOffset(first, "motorOil")[1] == 0, "old positions cannot reappear after a reset")
connectClient(true)
for _, message in ipairs(joinedAfterReset) do deliver(message, server) end
assert(overrides.canSave(first) and select(2, overrides.getEditVersion(first)) == 1)
assert(points.getDrainOffset(first, "motorOil")[1] == 0)
