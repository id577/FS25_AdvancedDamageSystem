-- Authoritative pre-shift measurements, field precedence, and maintenance I/O.
-- Run: python tests/run_tests.py ADS_InspectionKnowledgeTest.lua
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        return math.clamp(tonumber(value) or fallback or 0, minimum or -math.huge, maximum or math.huge)
    end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
local M, P = ADS_Maintenance, ADS_ServicePoints
local function makeVehicle(server)
    local vehicle = {isServer = server, rootNode = 1, hours = 10,
        spec_AdvancedDamageSystem = {adsDirtyFlag_maintenance = 8},
        getIsSynchronized = function() return true end,
        getIsADSExcluded = function(self) return self.excluded end,
        getIsMotorStarted = function(self) return self.running end,
        getCurrentStatus = function(self) return self.status or AdvancedDamageSystem.STATUS.READY end,
        getOperatingTime = function(self) return self.hours * 3600000 end,
        getActiveBreakdowns = function(self) return self.faults end,
        raiseDirtyFlags = function(self, flag) self.dirty = flag end}
    M.initializeState(vehicle)
    vehicle.spec_AdvancedDamageSystem.consumables = {motorOil = {level = 0.82, quality = 0.6}}
    vehicle.faults = {hidden = {isVisible = false, componentId = "motor"}}
    return vehicle
end
local player = {rootNode = 2, farmId = 2, getHeldHandTool = function(self) return self.tool end}
local clientConnection = {getIsServer = function() return false end}
local farm, distance, accessible = 2, 1.5, true
FarmManager = {SPECTATOR_FARM_ID = 0}
g_farmManager = {getFarmByUserId = function() return {farmId = farm} end}
g_server, g_localPlayer = {}, player
local environment = {currentDay = 4, currentDayInPeriod = 4, currentPeriod = 5, currentYear = 1, dayTime = 0}
g_currentMission = {environment = environment, getIsServer = function() return true end, connectionsToPlayer = {[clientConnection] = player},
    accessHandler = {canPlayerAccess = function() return accessible end}, getFarmId = function() return farm end,
    userManager = {getUserIdByConnection = function() return 1 end}}
getWorldTranslation = function() return 0, 0, 0 end
ADS_Utils.getDistanceToVehicleBounds = function() return distance end
P.getInspectionFluidOffset = function(_, key) return key == "motorOil" and {} or nil end
P.getInspectionPointOffset = function() return nil end
ADS_Evacuation = {getPending = function(vehicle) return vehicle.evacuating and {} or nil end}
ADS_UsedVehicles = {isVehicleForSale = function(vehicle) return vehicle.listed end}
Class = function(members) return {__index = members} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_PreShiftInspectionEvent.lua")
local E, vehicle = ADS_PreShiftInspectionEvent, makeVehicle(true)
do
    dofile("scripts/core/ADS_ImplementState.lua")
    local implement = {
        uniqueId = "testPlow", isServer = true, rootNode = 7,
        spec_AdvancedDamageSystemImplement = {implementCapabilities = {tillageProfile = "plow"}},
        getIsSynchronized = function() return true end,
        getOwnerFarmId = function() return 2 end
    }
    local token = E.IMPLEMENT_REPORT
    equal(M.getLastInspectionDate(implement), nil, "new implement has no inspection date")
    equal(E.send(vehicle, token), false, "compact inspection token does not apply to a tractor")
    equal(E.send(implement, ""), false, "implement does not accept a motorized inspection sweep")
    distance = 100
    equal(E.send(implement, token), false, "distant player cannot inspect an implement")
    distance = 1.5
    implement.evacuating = true
    equal(E.send(implement, token), false, "implement scheduled for evacuation is unavailable")
    implement.evacuating = false
    assert(E.send(implement, token), "implement can be inspected without motorized specialization functions")
    local date = M.getLastInspectionDate(implement)
    equal(date.day, environment.currentDayInPeriod, "server records the game day")
    equal(date.month, environment.currentPeriod, "server records the game period")
    equal(date.year, environment.currentYear, "server records the game year")
    local revision = ADS_Workshop.getRevision()
    assert(E.send(implement, token), "reopening the report is allowed on the same day")
    equal(ADS_Workshop.getRevision(), revision, "reopening the report on the same day sends no state update")
    environment.currentDayInPeriod = environment.currentDayInPeriod + 1
    assert(E.new(implement, token):run(clientConnection), "connected player can inspect through the same event")
    equal(M.getLastInspectionDate(implement).day, date.day + 1, "new inspection replaces the previous date")
    environment.currentDayInPeriod = date.day
end
local spec = vehicle.spec_AdvancedDamageSystem
local function request(key) return E.new(vehicle, key or "motorOil"):run(clientConnection) end
do
    local key = "implementJointLubrication"
    local loader = makeVehicle(true)
    loader.rootNode = 9
    loader.spec_AdvancedDamageSystemImplement = loader.spec_AdvancedDamageSystem
    loader.spec_AdvancedDamageSystem = nil
    local loaderSpec = loader.spec_AdvancedDamageSystemImplement
    loaderSpec.implementCapabilities = {isTractorFrontLoader = true}
    loaderSpec.consumables = {[key] = {level = 0.1}}
    local joint = {object = loader, jointDescIndex = 1}
    AttacherJoints = {JOINTTYPE_ATTACHABLEFRONTLOADER = 5}
    vehicle.spec_attacherJoints = {attacherJoints = {{jointType = 5}}, attachedImplements = {joint}}
    function loader:getAttacherVehicle() return vehicle end
    local oldPoint, oldGrease, oldConsumables = P.getInspectionPointOffset, P.getLubricationPointOffset, ADS_Consumables
    P.getInspectionPointOffset = function(target, id) if target == loader and id == key then return {} end end
    P.getLubricationPointOffset = P.getInspectionPointOffset
    ADS_Consumables = {getLubricationLevel = function(target) return target.spec_AdvancedDamageSystemImplement.consumables[key].level end}
    vehicle.running = true
    equal(E.new(loader, key):run(clientConnection), false, "a running carrier blocks inspection of its loader")
    vehicle.running = false
    joint.object = nil
    equal(E.new(loader, key):run(clientConnection), false, "server verifies the loader is still on the tractor")
    joint.object = loader
    assert(E.new(loader, key):run(clientConnection), "the server accepts the equipped loader's physical point")
    equal(M.getLastInspectionReport(loader).items.consumables[key].fields.level,
        P.getLubricationCondition(0.1), "the observed grease is stored on the loader")
    equal(M.getLastInspectionReport(vehicle).items.consumables[key], nil, "the tractor does not own the observation")
    loaderSpec.consumables[key].level = 1
    assert(request(""), "the hidden-marker sweep also observes the mounted loader")
    equal(M.getLastInspectionReport(loader).items.consumables[key].fields.level,
        P.getLubricationCondition(1), "the loader receives the latest full sweep reading")
    equal(E.new(loader, E.IMPLEMENT_REPORT):run(clientConnection), false,
        "a mounted loader cannot submit a standalone inspection")
    joint.object = nil
    loader.getAttacherVehicle = function() return nil end
    loader.getOwnerFarmId = function() return 2 end
    loader.uniqueId = "testFrontLoader"
    loaderSpec.consumables[key].level = 0.1
    assert(E.new(loader, key):run(clientConnection), "the detached loader submits its one point")
    assert(E.new(loader, E.IMPLEMENT_REPORT):run(clientConnection), "the detached loader can finish its report")
    equal(M.getLastInspectionDate(loader).day, environment.currentDayInPeriod, "report date belongs to the loader")
    M.initializeState(vehicle)
    vehicle.spec_attacherJoints = nil
    AttacherJoints = nil
    P.getInspectionPointOffset, P.getLubricationPointOffset, ADS_Consumables = oldPoint, oldGrease, oldConsumables
end
farm = 0; request(); farm = 2
distance = 3; request(); distance = 1.5
vehicle.running = true; request(); vehicle.running = false
vehicle.status = AdvancedDamageSystem.STATUS.REPAIR; request(); vehicle.status = nil
vehicle.excluded = true; request(); vehicle.excluded = false
vehicle.evacuating = true; request(); vehicle.evacuating = false
player.tool = {}; request(); player.tool = nil
accessible = false; request()
request("oilFilter")
equal(next(spec.inspectionKnowledge), nil, "invalid requests disclose nothing")
vehicle.listed = true
assert(request(), "sale vehicle uses the ordinary pre-shift policy")
accessible, vehicle.listed = true, false
equal(#spec.maintenanceLog, 0, "no pre-shift history row")
equal(vehicle.faults.hidden.isVisible, false, "no hidden fault visibility change")
equal(vehicle.dirty, 8, "server marks knowledge dirty")
local function motorReport(v) return M.getLastInspectionReport(v).items.consumables.motorOil end
local report = motorReport(vehicle)
equal(report.fields.level, 0.82, "server records the dipstick level as a reading")
equal(report.fields.quality, 0.6, "server records the visible quality as a reading")
equal(report.sources.level.precision, "dipstick", "dipstick precision round trip contract")
equal(M.isConfirmedFieldExact(report, "quality"), false, "no exact quality")
local work = M.recordManualService(vehicle, M.PROCEDURE_TYPES.TOP_UP_FLUID, "motorOil", "STANDARD", 0, 1, true, true)
assert(work ~= nil)
assert(E.send(vehicle, "motorOil") == false or motorReport(vehicle).fields.level == 0.82)
equal(motorReport(vehicle).fields.level, 0.82, "an equally recent dipstick reading does not replace exact work")
equal(motorReport(vehicle).sources.quality.origin, "preShift", "top up does not confirm quality")
environment.dayTime = 60000
assert(E.send(vehicle, ""), "hidden-marker sweep uses the local server path")
equal(motorReport(vehicle).sources.level.origin, "preShift", "newer visual reading wins")
vehicle.hours = 10.101
equal(motorReport(vehicle).stale, true, "field ages by operating hours")
vehicle.hours = 10

local values = {}
local xml = {setValue = function(_, key, value) values[key] = value end,
    getValue = function(_, key, default) if values[key] == nil then return default end return values[key] end}
M.saveState(vehicle, xml, "vehicle")
local restored = makeVehicle(false)
M.loadState(restored, xml, "vehicle")
equal(motorReport(restored).fields.level, motorReport(vehicle).fields.level, "XML restores level without log")
equal(motorReport(restored).sources.quality.time, motorReport(vehicle).sources.quality.time, "XML restores timestamp")
values["vehicle#inspectionKnowledge"] = nil
M.loadState(restored, xml, "vehicle")
equal(next(restored.spec_AdvancedDamageSystem.inspectionKnowledge), nil, "old save has an empty record")

local wire, readIndex = {}, 0
local function write(kind, value) wire[#wire + 1] = {kind, value}; return value end
local function read(kind)
    readIndex = readIndex + 1
    equal(wire[readIndex][1], kind, "symmetric stream type")
    return wire[readIndex][2]
end
for _, kind in ipairs({"String", "Bool", "Float32", "Int32", "UInt8", "UInt16"}) do
    _G["streamWrite" .. kind] = function(_, value) return write(kind, value) end
    _G["streamRead" .. kind] = function() return read(kind) end
end
bitAND = function(mask, flag) return mask == flag and flag or 0 end
NetworkUtil = {writeNodeObject = function(_, object) write("node", object) end,
    readNodeObject = function() return read("node") end}
for _, update in ipairs({false, true}) do
    wire, readIndex = {}, 0
    if update then M.writeUpdateStream(vehicle, 1, 8); M.readUpdateStream(restored, 1)
    else M.writeStream(vehicle, 1); M.readStream(restored, 1) end
    equal(readIndex, #wire, "whole state packet consumed")
    equal(motorReport(restored).fields.quality, motorReport(vehicle).fields.quality, "remote farm sees the observation")
    restored = makeVehicle(false)
end
wire, readIndex = {}, 0
local requestEvent = E.new(vehicle, "motorOil")
requestEvent:writeStream(1, clientConnection)
local readEvent = E.emptyNew()
readEvent:readStream(1, clientConnection)
equal(#wire, 2, "clients send no consumable data")
equal(readIndex, #wire, "whole request consumed")
equal(readEvent.vehicle, vehicle, "event vehicle")
equal(readEvent.pointId, "motorOil", "event point")

-- Implement pre-shift observations: individual points, visual findings,
-- completed sweep + date, XML persistence, MP stream sync, and unsupported rejection.
do
    local savedGetInspectionPointOffset = P.getInspectionPointOffset
    local savedGetLubricationPointOffset = P.getLubricationPointOffset
    local savedGetVisualFindings = P.getVisualFindings
    local savedConsumables = ADS_Consumables

    local function makeImplement(server)
        local impl = {
            uniqueId = "testPlowObs",
            isServer = server,
            rootNode = 7,
            hours = 14,
            spec_AdvancedDamageSystemImplement = {
                adsDirtyFlag_maintenance = 8,
                implementCapabilities = {tillageProfile = "plow"},
                consumables = {
                    implementJointLubrication = {level = 0.72},
                    implementBearingLubrication = {level = 0.28}
                }
            },
            getIsSynchronized = function() return true end,
            getOwnerFarmId = function() return 2 end,
            getIsADSExcluded = function(self) return self.excluded == true end,
            getOperatingTime = function(self) return self.hours * 3600000 end,
            getActiveBreakdowns = function(self) return self.faults or {} end,
            raiseDirtyFlags = function(self, flag) self.dirty = flag end
        }
        M.initializeState(impl)
        return impl
    end

    local impl = makeImplement(true)
    impl.faults = {PLOW_SHARES_FAILURE = {isVisible = true, breakdownProgress = 0.35}}

    P.getInspectionPointOffset = function(target, key)
        if target ~= nil and target.spec_AdvancedDamageSystemImplement ~= nil then
            return P.getLubricationPointOffset(target, key)
        end
        return savedGetInspectionPointOffset(target, key)
    end
    P.getLubricationPointOffset = function(target, key)
        if target ~= nil and target.spec_AdvancedDamageSystemImplement ~= nil
            and (key == "implementJointLubrication" or key == "implementBearingLubrication") then
            return {0.5, 0.8, 0}
        end
        return nil
    end
    P.getVisualFindings = function(target)
        if target == impl then
            return {{componentId = "plowShares", textKey = "ads_inspection_finding_plow_shares_chipped"}}
        end
        return {}
    end
    ADS_Consumables = {
        getLubricationLevel = function(target, keys)
            local consumables = target.spec_AdvancedDamageSystemImplement.consumables or {}
            local state = consumables[keys[1]]
            return state ~= nil and state.level or 1.0
        end
    }

    -- 1. Individual grease observation records knowledge & raises dirty flag without setting completion date.
    equal(E.new(impl, "implementJointLubrication"):run(clientConnection), true,
        "client submits individual implement grease observation")
    equal(impl.dirty, 8, "server marks implement maintenance dirty on individual observation")
    equal(M.getLastInspectionDate(impl), nil, "individual observation does not prematurely set inspection date")
    local implReport = M.getLastInspectionReport(impl)
    equal(implReport.items.consumables.implementJointLubrication.fields.level,
        P.getLubricationCondition(0.72), "server records implement joint lubrication condition")

    -- 2. Individual visual finding observation records finding in inspectionKnowledge.
    impl.dirty = nil
    equal(E.new(impl, "finding:plowShares"):run(clientConnection), true,
        "client submits individual implement visual finding")
    equal(impl.dirty, 8, "server marks implement maintenance dirty on visual finding")
    implReport = M.getLastInspectionReport(impl)
    equal(implReport.items.components.plowShares.fields.visualFinding,
        "ads_inspection_finding_plow_shares_chipped",
        "server records implement visual finding in inspectionKnowledge")

    -- 3. Completed inspection sweeps remaining points & sets completion date.
    environment.currentDayInPeriod = environment.currentDayInPeriod + 2
    assert(E.send(impl, E.IMPLEMENT_REPORT), "implement report sweeps remaining points and stores date")
    implReport = M.getLastInspectionReport(impl)
    equal(implReport.items.consumables.implementBearingLubrication.fields.level,
        P.getLubricationCondition(0.28), "completed sweep records remaining bearing lubrication condition")
    equal(M.getLastInspectionDate(impl).day, environment.currentDayInPeriod,
        "completed sweep sets implement inspection calendar date")

    -- 4. Savegame XML persistence round-trip for implement inspectionKnowledge.
    local implValues = {}
    local implXml = {
        setValue = function(_, key, value) implValues[key] = value end,
        getValue = function(_, key, default) if implValues[key] == nil then return default end return implValues[key] end
    }
    M.saveState(impl, implXml, "vehicle.ADSImplement")
    local implXmlRestored = makeImplement(false)
    M.loadState(implXmlRestored, implXml, "vehicle.ADSImplement")
    local restoredReport = M.getLastInspectionReport(implXmlRestored)
    equal(restoredReport.items.consumables.implementJointLubrication.fields.level,
        P.getLubricationCondition(0.72), "XML restores implement joint lubrication observation")
    equal(restoredReport.items.components.plowShares.fields.visualFinding,
        "ads_inspection_finding_plow_shares_chipped", "XML restores implement visual finding")

    -- 5. Initial & update MP stream round-trip for implement inspectionKnowledge.
    local remoteImpl = makeImplement(false)
    for _, update in ipairs({false, true}) do
        wire, readIndex = {}, 0
        if update then
            M.writeUpdateStream(impl, 1, 8)
            M.readUpdateStream(remoteImpl, 1)
        else
            M.writeStream(impl, 1)
            M.readStream(remoteImpl, 1)
        end
        equal(readIndex, #wire, "implement knowledge stream packet consumed")
        local remoteReport = M.getLastInspectionReport(remoteImpl)
        equal(remoteReport.items.consumables.implementBearingLubrication.fields.level,
            P.getLubricationCondition(0.28), "remote client receives implement lubrication observation")
        equal(remoteReport.items.components.plowShares.fields.visualFinding,
            "ads_inspection_finding_plow_shares_chipped", "remote client receives implement visual finding")
        remoteImpl = makeImplement(false)
    end

    -- 6. Unsupported trailer (tillageProfile == "none") is rejected for both point & report events.
    local unsupportedTrailer = {
        uniqueId = "testTrailerObs",
        isServer = true,
        rootNode = 9,
        spec_AdvancedDamageSystemImplement = {implementCapabilities = {tillageProfile = "none"}},
        getIsSynchronized = function() return true end,
        getOwnerFarmId = function() return 2 end
    }
    equal(E.new(unsupportedTrailer, "implementJointLubrication"):run(clientConnection), false,
        "unsupported trailer rejects individual implement inspection event")
    equal(E.new(unsupportedTrailer, E.IMPLEMENT_REPORT):run(clientConnection), false,
        "unsupported trailer rejects IMPLEMENT_REPORT event")

    P.getInspectionPointOffset = savedGetInspectionPointOffset
    P.getLubricationPointOffset = savedGetLubricationPointOffset
    P.getVisualFindings = savedGetVisualFindings
    ADS_Consumables = savedConsumables
end

