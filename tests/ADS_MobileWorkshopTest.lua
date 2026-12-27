-- Inspection call-out routing, arrival forecasts, saved holds and requests.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_MobileWorkshopTest.lua")
local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    INSPECTION_TYPES = {VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete"},
    PART_TYPES = {OEM = "oem", USED = "used", AFTERMARKET = "aftermarket", PREMIUM = "premium"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end
}
g_currentMission = {
    environment = {dayTime = 12 * 3600000, currentDay = 5},
    getIsServer = function() return true end
}
local scanner
addModEventListener = function(listener) scanner = listener end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_MobileWorkshop.lua")

local mobileType = AdvancedDamageSystem.WORKSHOP.MOBILE
local legacyCallOutType = "ads_spec_workshop_mobile_call_out"
local mobile = ADS_Workshop.getContext(mobileType)
assertEqual(ADS_Workshop.getPriceLineIcon({id = "mobileCallOut"}), "workshop_type_mobile.dds",
    "the call-out fee uses the mobile workshop icon")
-- The inspection call-out merged into MOBILE: one hired mobile workshop with
-- every rule (call-out fee, off-hours rate, arrival, quick fix). Its former
-- id from saves and older clients resolves to MOBILE.
local otherMobile = {}
for name, value in pairs(ADS_Workshop.getType(mobileType)) do
    otherMobile[name] = value
end
otherMobile.id = "test_other_mobile"
ADS_Workshop.registerType("OTHER_MOBILE", otherMobile)
assertEqual(AdvancedDamageSystem.WORKSHOP.MOBILE_CALL_OUT, nil, "no separate call-out type")
assertEqual(ADS_Workshop.getType(legacyCallOutType), ADS_Workshop.getType(mobileType),
    "the former call-out id is the mobile workshop")
assertEqual(ADS_Workshop.resolveRequestedType(nil, legacyCallOutType), mobileType,
    "server maps a former call-out request to the mobile workshop")
assertEqual(ADS_Workshop.getContext(legacyCallOutType).type, mobileType, "former call-out orders run as mobile")
assertEqual(ADS_Workshop.detectWorkshopType({isOwnWorkshop = true, isMobileWorkshop = true}), mobileType,
    "physical mobile workshops retain their ordinary type")
assertEqual(ADS_MobileWorkshop.isQuickFixOffered(mobile), true, "the mobile workshop offers the quick fix")

local arrival = ADS_MobileWorkshop.getArrivalHours(mobile)
assertEqual(arrival > 0, true, "the mobile workshop waits for its mechanic")
assertEqual(ADS_Workshop.collectStartDelay(mobile, nil, {}), arrival,
    "order start and forecast use the same arrival delay")
for _, definition in ipairs(ADS_Workshop.getTypes()) do
    if not ADS_Workshop.getContext(definition.id).features[ADS_MobileWorkshop.FIELD_SERVICE_FEATURE] then
        assertEqual(ADS_MobileWorkshop.getArrivalHours(ADS_Workshop.getContext(definition.id)), 0,
            "other workshops never wait for the mobile mechanic")
    end
end
local function hasArrivalBadge(ctx)
    for _, badge in ipairs(ADS_Workshop.collectBadges(ctx)) do
        if badge.id == ADS_MobileWorkshop.ARRIVAL_ID then return true end
    end
    return false
end
assertEqual(hasArrivalBadge(mobile), true, "the mobile workshop displays its arrival forecast")
g_currentMission.environment.dayTime = 23 * 3600000
assertEqual(ADS_MobileWorkshop.getArrivalHours(ADS_Workshop.getContext(mobileType)) > 0, true,
    "the mobile workshop waits at night as well")

local dirtyCount = 0
local vehicle = {
    uniqueId = "mobile-test",
    isServer = true,
    spec_AdvancedDamageSystem = {adsDirtyFlag_maintenance = 1},
    getOperatingTime = function() return 0 end,
    raiseDirtyFlags = function() dirtyCount = dirtyCount + 1 end
}
local order = {
    id = 1, workshopType = legacyCallOutType, status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING,
    hold = {labelKey = ADS_MobileWorkshop.HOLD_LABEL, untilHours = ADS_Workshop.getAbsoluteHours() + 1, explicit = true},
    procedures = {}, completedProcedures = {}
}
local restored = ADS_Maintenance.deserializeWorkOrder(ADS_Maintenance.serializeWorkOrder(order))
assertEqual(restored.hold.labelKey, ADS_MobileWorkshop.HOLD_LABEL, "save serializer preserves arrival status")
assertEqual(restored.hold.untilHours, order.hold.untilHours, "save serializer preserves arrival deadline")
assertEqual(ADS_Workshop.canProgressWorkOrder(ADS_Workshop.getContext(restored.workshopType), vehicle, restored),
    false, "a saved call-out order keeps waiting for the mechanic")
vehicle.spec_AdvancedDamageSystem.workOrder = restored
ADS_Main = {vehicles = {vehicle}}
restored.workshopType = mobileType
scanner:update(2000)
assertEqual(restored.hold ~= nil, true, "server scan keeps the arrival hold of a mobile order")
restored.hold = {labelKey = "otherHold", explicit = true}
scanner:update(2000)
assertEqual(restored.hold.labelKey, "otherHold", "server scan preserves unrelated holds")
vehicle.isServer = false
restored.hold = order.hold
scanner:update(2000)
assertEqual(restored.hold, order.hold, "clients cannot clear synchronized arrival holds")
vehicle.isServer = true
ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, mobile, vehicle, order, {})
assertEqual(ADS_MobileWorkshop.getArrivalHours(mobile, vehicle), 0,
    "a second order starts immediately while the mechanic remains on site")
-- A multiplayer client sees the operating time as a rounded Float32: a
-- counter slightly below the stored visit hour still means "on site", so
-- the client's total matches the server's (no call-out fee on either side).
local serverOperatingTime = 75.8 * 3600000
vehicle.getOperatingTime = function() return serverOperatingTime end
ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, mobile, vehicle, order, {})
assertEqual(ADS_MobileWorkshop.isMechanicOnSite(vehicle), true,
    "server keeps the mechanic on site right after the work")
vehicle.getOperatingTime = function() return serverOperatingTime - 16 end
assertEqual(ADS_MobileWorkshop.isMechanicOnSite(vehicle), true,
    "a client counter rounded below the visit hour keeps the mechanic on site")
local mobileCallOutLines = ADS_Workshop.collectOrderChargeLines(mobile, vehicle, {quotes = {{price = 1}}})
assertEqual(#mobileCallOutLines, 0, "the client charges no call-out fee while the mechanic is on site")
vehicle.getOperatingTime = function() return serverOperatingTime + 0.2 * 3600000 end
assertEqual(ADS_MobileWorkshop.isMechanicOnSite(vehicle), false,
    "the mechanic leaves once the vehicle ran past the on-site limit")
vehicle.getOperatingTime = function() return serverOperatingTime - 0.05 * 3600000 end
assertEqual(ADS_MobileWorkshop.isMechanicOnSite(vehicle), false,
    "a counter clearly before the visit is not treated as rounding")
-- FS25 gives every multiplayer client its own local Vehicle.uniqueId; the
-- server id arrives in the ADS stream. Vehicle scoped state must be found by
-- the server id, or the client quotes the call-out fee the server skips.
local clientVehicle = {
    uniqueId = "client-local-id",
    isServer = false,
    spec_AdvancedDamageSystem = {serverUniqueId = vehicle.uniqueId},
    getOperatingTime = function() return serverOperatingTime end
}
assertEqual(ADS_WorkshopState.getVehicleKey(clientVehicle), vehicle.uniqueId,
    "a client keys vehicle state by the server uniqueId")
assertEqual(ADS_WorkshopState.getVehicleKey(vehicle), vehicle.uniqueId,
    "the server keys vehicle state by its own uniqueId")
assertEqual(ADS_MobileWorkshop.isMechanicOnSite(clientVehicle), true,
    "a client with a local uniqueId still sees the mechanic on site")
assertEqual(#ADS_Workshop.collectOrderChargeLines(mobile, clientVehicle, {quotes = {{price = 1}}}), 0,
    "a client quotes no call-out fee while the server skips it")
clientVehicle.spec_AdvancedDamageSystem.serverUniqueId = nil
assertEqual(ADS_MobileWorkshop.isMechanicOnSite(clientVehicle), false,
    "without the server id the local id finds no record (the reported bug)")

-- A shorter month can repeat an old calendar day. The old visit must not
-- waive the next call-out fee, including after loading or joining the farm.
do
    local S, module = ADS_WorkshopState, ADS_MobileWorkshop.VISIT_STATE_MODULE
    local env = g_currentMission.environment
    local day = env.currentDay
    clientVehicle.spec_AdvancedDamageSystem.serverUniqueId = vehicle.uniqueId
    env.currentDay, env.currentMonotonicDay, env.daysPerPeriod = 13, 29, 2
    vehicle.getOperatingTime = function() return serverOperatingTime end
    ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, mobile, vehicle, order, {})
    assertEqual(S.get(module, vehicle.uniqueId).day, 29, "new visit records the monotonic day")
    env.currentDay, env.currentMonotonicDay = 24, 40
    assertEqual(ADS_MobileWorkshop.isMechanicOnSite(vehicle), false, "past visit expired")
    env.currentDay, env.currentMonotonicDay, env.daysPerPeriod = 13, 41, 1
    assertEqual(#ADS_Workshop.collectOrderChargeLines(mobile, vehicle, {quotes = {{price = 1}}}), 1,
        "a repeated calendar day still charges a new visit")

    local entry = "adsWorkshops.module(0).entry(0)"
    local values = {["adsWorkshops.module(0)#id"] = module,
        [entry .. "#scope"] = "vehicle", [entry .. "#key"] = vehicle.uniqueId, [entry .. "#version"] = 1,
        [entry] = S.serializeData({day = 13, opHours = serverOperatingTime / 3600000})}
    local document = {}
    function document:hasProperty(key) return values[key .. "#id"] ~= nil or values[key .. "#key"] ~= nil end
    function document:getString(key, default) return values[key] or default end
    function document:setString(key, value) values[key] = value end
    document.getInt, document.setInt = document.getString, document.setString
    function document:save() end
    function document:delete() end
    XMLFile = {create = function() return document end, loadIfExists = function() return document end}
    fileExists = function() return true end
    g_currentMission.missionInfo = {savegameDirectory = "test"}
    assert(S.loadFromXMLFile())
    assertEqual(ADS_MobileWorkshop.isMechanicOnSite(vehicle), true, "same-day legacy visit retained")
    assert(S.saveToXMLFile())
    assertEqual(values[entry .. "#version"], 2, "visit migration persisted")
    assert(S.loadFromXMLFile())
    assertEqual(S.get(module, vehicle.uniqueId).day, 41, "visit migrated only once")
    assert(S.applySync(module, "vehicle", vehicle.uniqueId, 2, values[entry]))
    assertEqual(ADS_MobileWorkshop.isMechanicOnSite(clientVehicle), true, "join preserves the fee waiver")
    env.currentDay, env.currentMonotonicDay = 15, 43
    ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, mobile, vehicle, order, {})
    env.currentDay, env.currentMonotonicDay, env.daysPerPeriod = 31, 44, 2
    assertEqual(ADS_MobileWorkshop.isMechanicOnSite(clientVehicle), false, "longer month ends yesterday's visit")
    env.currentDay, env.currentMonotonicDay, env.daysPerPeriod = 73, 62, 3
    assert(S.applySync(module, "vehicle", vehicle.uniqueId, 1,
        S.serializeData({day = 62, opHours = serverOperatingTime / 3600000})))
    assertEqual(ADS_MobileWorkshop.isMechanicOnSite(clientVehicle), false,
        "a legacy calendar day equal to today's monotonic day cannot restore an expired visit")
    env.currentDay, env.currentMonotonicDay, env.daysPerPeriod = day, nil, nil
    XMLFile, fileExists, g_currentMission.missionInfo = nil, nil, nil
end
vehicle.getOperatingTime = function() return 0 end

-- The existing request stream carries the type id without extra fields.
Class = function() return {} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
local values, readIndex = {}, 0
local function writeValue(_, value) values[#values + 1] = value end
local function readValue()
    readIndex = readIndex + 1
    return values[readIndex]
end
streamWriteString, streamWriteBool = writeValue, writeValue
streamWriteUInt8, streamWriteUInt16, streamWriteFloat32 = writeValue, writeValue, writeValue
streamReadString, streamReadBool = readValue, readValue
streamReadUInt8, streamReadUInt16, streamReadFloat32 = readValue, readValue, readValue
NetworkUtil = {writeNodeObject = writeValue, readNodeObject = readValue}
dofile("scripts/events/ADS_WorkOrderRequestEvent.lua")
local request = ADS_WorkOrderRequestEvent.new(vehicle, mobileType, {}, false)
ADS_WorkOrderRequestEvent.writeStream(request)
local received = {run = function() end}
ADS_WorkOrderRequestEvent.readStream(received)
assertEqual(received.workshopType, mobileType, "network request carries the mobile type")
assertEqual(readIndex, #values, "request consumes exactly the fields it writes")

-- An explicit field call-out overrides stale vanilla workshop flags.
g_currentModDirectory = ""
MessageDialog = {}
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")
local openedDialog
g_gui = {showDialog = function(_, name) openedDialog = name end}
ADS_WorkshopDialog.INSTANCE = {updateScreen = function() end}
vehicle.getCurrentStatus = function() return "ready" end
g_workshopScreen = {isOwnWorkshop = true}
ADS_WorkshopDialog.show(vehicle, mobileType, nil, {callOut = true})
assertEqual(openedDialog, "ADS_WorkshopDialog", "field call-out opens the full workshop menu")
assertEqual(ADS_WorkshopDialog.INSTANCE.vehicle, vehicle, "field call-out keeps the selected vehicle")
assertEqual(ADS_WorkshopDialog.INSTANCE.workshopType, mobileType,
    "field call-out opens the mobile workshop, ignoring stale vanilla flags")
assertEqual(ADS_WorkshopDialog.INSTANCE.callOut, true, "as an emergency call")
g_workshopScreen = {isMobileWorkshop = true}
ADS_WorkshopDialog.show(vehicle)
assertEqual(ADS_WorkshopDialog.INSTANCE.workshopType, mobileType,
    "ordinary workshop opening")
assertEqual(ADS_WorkshopDialog.INSTANCE.callOut, false, "ordinary opening is no emergency call")

-- The quote keeps its public refusal code while distinguishing a component
-- that cannot be patched from a fault that has already become terminal.
local originalComponents = ADS_Components
local patchAllowed, faultProgress, hasFault = true, 0.5, true
ADS_Components = {
    getComponentDefinition = function() return {workshop = {quickFixAllowed = patchAllowed}} end,
    getComponentState = function() return {resource = 0.8} end
}
local quickFixVehicle = {uniqueId = "quick-fix-restrictions", isServer = true,
    spec_AdvancedDamageSystem = {}, getActiveBreakdowns = function()
        return hasFault and {testFault = {componentId = "radiator", breakdownProgress = faultProgress, isVisible = true}} or {}
    end}
local quickFixHandler = ADS_Maintenance.getProcedureTypeHandler(ADS_Maintenance.PROCEDURE_TYPES.QUICK_FIX_COMPONENT)
local procedure = {targetId = "radiator"}
local allowed, reason, args = quickFixHandler.validate(quickFixVehicle, procedure, mobile)
assertEqual(allowed, true, "a supported nonterminal fault remains eligible for a quick fix")
patchAllowed = false
allowed, reason, args = quickFixHandler.validate(quickFixVehicle, procedure, mobile)
assertEqual(allowed, false, "an unsuitable component still blocks a quick fix")
assertEqual(reason, "quickFixNotAllowed", "unsuitable component retains its public refusal code")
assertEqual(args, nil, "unsuitable component uses the ordinary field-repair refusal")
patchAllowed, faultProgress = true, 1.0
allowed, reason, args = quickFixHandler.validate(quickFixVehicle, procedure, mobile)
assertEqual(allowed, false, "terminal faults still block a quick fix")
assertEqual(reason, "quickFixNotAllowed", "terminal fault retains its public refusal code")
assertEqual(args.quickFixRestriction, "quickFixTerminalDamage", "terminal damage has its own corrective explanation")
hasFault = false
allowed, reason = quickFixHandler.validate(quickFixVehicle, procedure, mobile)
assertEqual(reason, "quickFixNoFault", "missing faults retain their own inspection instruction")
ADS_Components = originalComponents

-- A header is its own quote and record target, including when a combine orders
-- the work. The networked attachment id prevents the work moving to a swap.
dofile("scripts/core/ADS_Headers.lua")
dofile("scripts/core/ADS_Consumables.lua")
ADS_ImplementState = {isSupportedImplementProfile = function(profile) return profile.header ~= nil end}
local checkType = AdvancedDamageSystem.WORKSHOP.DEALER
local orderTypes = ADS_Maintenance.PROCEDURE_TYPES
local headerSpec = {
    serverUniqueId = "header-a",
    maintainability = 1,
    implementCapabilities = {header = {kind = "draper", hydraulicOilLiters = 40,
        hydraulicOilType = "utto", gearOilLiters = 8}},
    consumables = {hydraulicOil = {level = 0.6}, gearOil = {level = 0.5}}
}
local header = {spec_AdvancedDamageSystemImplement = headerSpec,
    getOwnerFarmId = function() return 1 end,
    getActiveBreakdowns = function() return {} end}
local host = {
    spec_AdvancedDamageSystem = {maintainability = 1, consumables = {hydraulicOil = {level = 0.7}}},
    spec_combine = {attachedCutters = {}},
    getOwnerFarmId = function() return 1 end,
    getActiveBreakdowns = function() return {} end
}
ADS_Hydraulic = {hasSeparateCircuit = function(target) return target == host end}
ADS_VehicleProfile = {getFluidCapacity = function() return 250 end}
local hydraulicService = {type = orderTypes.REPLACE_FLUID, targetId = "hydraulicOil"}
assertEqual(ADS_Maintenance.quoteProcedure(host, hydraulicService, checkType).quantity, 250,
    "unqualified oil replacement uses the carrier tank")
local standaloneQuote = ADS_Maintenance.quoteProcedure(header, hydraulicService, checkType)
assertEqual(standaloneQuote.allowed, true, "detached header can get a fluid replacement")
header.getAttacherVehicle = function() return host end
host.spec_combine.attachedCutters[header] = true
assertEqual(ADS_Maintenance.isWorkshopVehicle(header), false, "working cutter uses the combine workshop")
hydraulicService.attachmentId = "header-a"
local combinedQuote = ADS_Maintenance.quoteProcedure(host, hydraulicService, checkType)
assertEqual(combinedQuote.allowed, true, "combined order can change the header's hydraulic oil")
assertEqual(combinedQuote.quantity, 40, "combined order uses the header tank capacity")
assertEqual(combinedQuote.price, standaloneQuote.price, "combined order uses header pricing")
assertEqual(combinedQuote.unitPrice, ADS_Maintenance.getFluidPricePerLiter("transmissionHydraulicOil", "ORIGINAL"),
    "a separate UTTO system takes UTTO prices")

local stillRunning = {
    id = 2, status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING,
    workshopType = checkType,
    completedProcedures = {combinedQuote.procedure},
    procedures = {{type = orderTypes.REPLACE_FLUID, targetId = "hydraulicOil"}}
}
host.spec_AdvancedDamageSystem.workOrder = ADS_Maintenance.deserializeWorkOrder(
    ADS_Maintenance.serializeWorkOrder(stillRunning))
assertEqual(host.spec_AdvancedDamageSystem.workOrder.completedProcedures[1].attachmentId, "header-a",
    "save format retains the serviced header identity after completion")
assertEqual(ADS_Maintenance.getHeaderWorkOrder(header), host.spec_AdvancedDamageSystem.workOrder,
    "header remains occupied while the final combine procedure runs")
headerSpec.serverUniqueId = "header-b"
local staleQuote = ADS_Maintenance.quoteProcedure(host, hydraulicService, checkType)
assertEqual(staleQuote.allowed, false, "re-quoting a stale selection refuses to service a different header")
assertEqual(staleQuote.reason, "componentNotFound", "stale selection has a recoverable refusal")
host.spec_combine.attachedCutters[header] = nil
assertEqual(ADS_Maintenance.getHeaderWorkOrder(header), nil, "a transported header does not inherit the combine order")

print("ADS_MobileWorkshopTest: PASS")
