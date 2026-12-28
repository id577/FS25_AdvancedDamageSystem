-- Count the arguments to FS25 stream primitives, not UDP packets. Strings
-- contribute their encoded bytes only. Node IDs are counted separately since
-- the engine owns their encoding, string framing, compression and scheduling.
local F = {}
math.randomseed(375)
local function noop() end
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
source, addModEventListener, addConsoleCommand = dofile, noop, noop
g_currentModDirectory, g_currentModName, g_time = "", "ADS", 0
g_modsDirectory, g_baseDirectory = "C:/Mods/", "C:/Game/"
g_currentMission = {
    environment = {currentDay = 1, currentYear = 1, currentPeriod = 6, currentMonotonicDay = 1,
        dayTime = 1, daysPerPeriod = 1},
    getIsServer = function() return true end
}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_TRAILER = 2, JOINTTYPE_TRAILERLOW = 3}
FillType = {ELECTRICCHARGE = 1, DIESEL = 2}
Event = {new = function(mt) return setmetatable({}, mt) end}
Class, InitEventClass = function(t) return {__index = t} end, noop
Logging = {warning = noop}

function F.connection()
    return {getIsServer = function() return false end}
end
F.server = {getIsServer = function() return true end}

function F.stream()
    return {bits = 0, ids = 0, index = 0}
end

local function primitive(kind, width)
    _G["streamWrite" .. kind] = function(s, value, bits)
        if kind == "String" then
            bits = #value * 8
        elseif kind == "UIntN" then
            assert(bits > 0 and bits <= 32 and value >= 0 and value < 2^bits and value == math.floor(value))
        elseif kind == "Node" then
            s.ids = s.ids + 1
        end
        s.bits = s.bits + (width or bits)
        s[#s + 1] = {kind, value, bits}
        return value
    end
    _G["streamRead" .. kind] = function(s, bits)
        s.index = s.index + 1
        local field = assert(s[s.index], "read past end of stream")
        assert(field[1] == kind and (kind ~= "UIntN" or bits == field[3]), "wrong field at " .. s.index)
        return field[2]
    end
end

for kind, width in pairs({Bool = 1, UInt8 = 8, UInt16 = 16, Int32 = 32, UInt32 = 32,
        Float32 = 32, String = false, UIntN = false, Node = 0}) do
    primitive(kind, width)
end
NetworkUtil = {writeNodeObject = streamWriteNode, readNodeObject = streamReadNode}

-- ADS queries a single power-of-two flag in the object's aggregate mask.
function bitAND(mask, flag)
    if flag == 0 then return 0 end
    return mask % (2 * flag) >= flag and flag or 0
end
bit32 = {btest = function(mask, flag) return bitAND(mask, flag) ~= 0 end}

function F.report(label, bits, count)
    print(string.format("%-52s %12.3f B  %6d writes", label, bits / 8, count))
end

function F.inspectionBytes(stream, spec)
    local bytes = 0
    for _, field in ipairs(stream) do
        if field[1] == "String" and (field[2] == spec.lastInspectionSnapshot
            or field[2] == spec.inspectionKnowledgePayload) then
            bytes = bytes + #field[2]
        end
    end
    return bytes
end

-- Keep open optimization targets visible without freezing waste into a baseline.
function F.target(ok, label)
    if not ok then print("KNOWN " .. label) end
end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/events/ADS_VehicleExclusionEvent.lua")
dofile("scripts/events/ADS_LogEntrySyncEvent.lua")
ADS_UsedVehicles.installCompatibilityAliases()

local function collectFlag(self, flag)
    self.raises = self.raises + 1
    if bitAND(self.mask, flag) == 0 then self.mask = self.mask + flag end
end

function F.tractor(server, flagLimit)
    local flag = 0.5
    local vehicle = setmetatable({
        isServer = server, isClient = not server, uniqueId = server and "server" or "local",
        type = {name = "tractor"}, configFileName = "sample.xml", mask = 0, raises = 0,
        spec_AdvancedDamageSystem = {}, spec_motorized = {consumers = {{fillType = FillType.DIESEL}}},
        getNextDirtyFlag = function() flag = math.min(flag * 2, flagLimit or 2^30) return flag end,
        raiseDirtyFlags = collectFlag, clock = 3600000,
        getOperatingTime = function(self) return self.clock end, setOperatingTime = noop,
        getTotalMass = function() return 6 end, getName = function() return "Tractor" end,
        getBrand = function() return 1 end, getPrice = function() return 50000 end,
        getFullName = function() return "Tractor" end,
        getIsMotorStarted = function() return false end, isUnderRoof = function() return false end,
        getActiveBreakdowns = ADS_VehiclePerformance.getActiveBreakdowns,
        getConditionLevel = ADS_Components.getConditionLevel, updateConditionLevel = noop,
        reconcileEffectLifecycle = noop
    }, {__index = AdvancedDamageSystem})
    vehicle:onLoad(nil)
    vehicle:onPostLoad(nil)
    vehicle.mask, vehicle.raises = 0, 0
    return vehicle, vehicle.spec_AdvancedDamageSystem
end

-- Keep the real adsUpdate dispatch, dirty decisions and any retry scheduling.
-- The test supplies deterministic physics inputs directly before each step.
function F.isolateSimulation(v)
    ADS_VehicleState.updateOperatingTime = noop
    ADS_Leasing = ADS_Leasing or {}
    ADS_Leasing.refreshService = noop
    ADS_AIWorker.updateShift = noop
    ADS_Warranty.refresh = noop
    ADS_ParkedLeaks.updateServer = noop
    v.updateThermalSystems, v.updateBatterySystems, v.updateLubricationPoints = noop, noop, noop
    v.updateBreakdownSystems, v.updateConsumableSystems = noop, noop
    v.updateFactors, v.updateComponents, v.isUnderService = noop, noop, noop
end

function F.transfer(vehicle, connection, client, mask)
    local s = F.stream()
    if mask == nil then
        vehicle:onWriteStream(s, connection)
        if client then client:onReadStream(s, F.server) end
    else
        vehicle:onWriteUpdateStream(s, connection, mask)
        if client then client:onReadUpdateStream(s, 0, F.server) end
    end
    if client then assert(s.index == #s, "unread fields after stream decode") end
    return s
end

-- Fixed inventory so the workload is independent of installed mods and saves.
function F.populate(spec)
    local ids = [[alternator brakeMechanisms coolantPump coolingFanDrive cylinderHeadValveTrain
        cylinderPistonCranktrain differentialFinalDrive engineOilPump engineWiringHarness
        finalReductionSet frontDriveAxle glowPlugSet highPressureFuelPump hitchLiftCylinders
        hydraulicHoses hydraulicValveBlock injectorSet mainHydraulicPump powershiftClutchPack
        powershiftGearSet ptoClutch ptoDriveShaft radiator starterMotor steeringMechanism
        thermostat threePointHitch transmissionHydraulicControl turbocharger]]
    for id in ids:gmatch("%S+") do
        spec.components[id] = {resource = 0.9, partType = "OEM"}
    end
end

-- Use the real inspection, knowledge and history builders. Only bypass the
-- workshop's availability and pricing, which depend on the local game.
function F.inspect(vehicle)
    local M = ADS_Maintenance
    local context, quote, totals = ADS_Workshop.resolveContext, M.quoteProcedure, M.calculateOrderTotals
    ADS_Workshop.resolveContext = function() return {} end
    M.quoteProcedure = function(_, d) return {allowed = true, procedure = d, price = 100} end
    M.calculateOrderTotals = function() return {orderLines = {}} end
    local inspection = {type = M.PROCEDURE_TYPES.INSPECTION, inspectionLevel = M.INSPECTION_LEVELS.COMPONENTS}
    assert(M.recordPastWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER, {inspection}) == 1)
    ADS_Workshop.resolveContext, M.quoteProcedure, M.calculateOrderTotals = context, quote, totals
end

return F
