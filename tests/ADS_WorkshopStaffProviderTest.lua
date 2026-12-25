-- External staff API, synchronization, effects, work execution and management UI.
-- Run: python tests/run_tests.py ADS_WorkshopStaffProviderTest.lua
local assertions = 0
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
    REPAIR = "repair", BROKEN = "broken"}}
local listeners = {}
addModEventListener = function(listener) listeners[#listeners + 1] = listener end
g_modIsLoaded = {FS25_TheContractor = true}
local isServer, isClient = true, true
local farms = {{farmId = 1, money = 100000}, {farmId = 2, money = 100000}}
g_farmManager = {getFarms = function() return farms end,
    getFarmById = function(_, id) return farms[id] end}
g_currentMission = {getIsServer = function() return isServer end,
    getIsClient = function() return isClient end, getFarmId = function() return 1 end,
    environment = {currentMonotonicDay = 1, dayTime = 0, currentYear = 1, currentPeriod = 1},
    missionInfo = {savegameDirectory = "testSavegame"}}
g_i18n = {getText = function(_, key) return key end, formatMoney = function(_, value) return tostring(value) end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
local O, S, W = ADS_OwnWorkshop, ADS_WorkshopState, ADS_Workshop
equal(O.getStaffProviderInfo(1).state, "notConnected", "installed mod is distinct from connected provider")
equal(O.registerStaffProvider("contractor", {version = 99, getAssignments = function() end}), false,
    "unsupported provider version rejected")
equal(O.registerStaffProvider("contractor", {version = 1}), false, "missing reader rejected")
local assignments = {[1] = {mechanic = {id = 7, name = "Alice Worker", level = 2, status = "available"}}, [2] = {}}
local reads = 0
local function reader(farmId) reads = reads + 1; return assignments[farmId] end
equal(O.registerStaffProvider("contractor", {version = 1, getAssignments = reader}), true, "provider registered")
equal(O.registerStaffProvider("other", {version = 1, getAssignments = reader}), false,
    "another provider cannot silently replace it")
local worker, state = O.getExternalStaff(1, "mechanic")
equal(state, "ready", "ready farm snapshot")
equal(worker.id, "7", "numeric worker id normalized")
equal(worker.name, "Alice Worker", "name retained")
equal(worker.available, true, "availability derived from status")
equal(select(2, O.getExternalStaff(2, "mechanic")), "unassigned", "assignments isolated by farm")
worker.name = "Changed by reader"
equal(O.getExternalStaff(1, "mechanic").name, "Alice Worker", "reader gets an independent copy")
local revision = W.getRevision()
equal(O.refreshStaffProvider(1), true, "unchanged roster refreshed")
equal(W.getRevision(), revision, "unchanged poll does not dirty state or invalidate quotes")
assignments[1].mechanic.status = "working"
equal(O.getExternalStaff(1, "mechanic").available, true, "provider table cannot mutate snapshot directly")
O.processServer()
equal(O.getExternalStaff(1, "mechanic").available, false, "owning timer refreshes availability")
equal(O.getExternalStaff(1, "mechanic").status, "working", "absence reason survives polling")
local oldReads = reads
equal(O.refreshStaffProvider(99), false, "unknown farm rejected")
equal(O.refreshStaffProvider(1.5), false, "fractional farm rejected")
equal(reads, oldReads, "invalid farm never reaches provider")
isServer = false
equal(O.refreshStaffProvider(1), false, "client cannot publish staff")
equal(reads, oldReads, "client cannot call provider reader")
isServer = true

-- Invalid or unavailable provider data must never leave yesterday's person active.
local validAssignments = assignments[1]
for _, invalid in ipairs({
    {unknownRole = validAssignments.mechanic},
    {mechanic = {id = 7, name = "A", level = 4, status = "available"}},
    {mechanic = {id = 7, name = "A", level = 1, status = "invented"}},
    {mechanic = {id = 7, name = "Bad\nname", level = 1, status = "available"}},
    {mechanic = validAssignments.mechanic, bodyworker = validAssignments.mechanic}
}) do
    assignments[1] = invalid
    equal(O.refreshStaffProvider(1), false, "invalid complete snapshot rejected")
    equal(O.getStaffProviderInfo(1).state, "notReady", "invalid provider is visibly unavailable")
    equal(O.getExternalStaff(1, "mechanic"), nil, "invalid snapshot clears stale worker")
end
assignments[1] = nil
equal(O.refreshStaffProvider(1), true, "provider can explicitly wait for loading")
equal(O.getStaffProviderInfo(1).state, "notReady", "loading differs from ready empty roster")
O.registerStaffProvider("contractor", {version = 1, getAssignments = function() error("not loaded") end})
equal(O.refreshStaffProvider(1), false, "callback error contained")
assignments[1] = validAssignments
O.registerStaffProvider("contractor", {version = 1, getAssignments = reader})

-- One shared serializer handles joining clients and updates for transient modules.
Class = function(object) return {__index = object} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
for _, kind in ipairs({"String", "UInt8", "Int32"}) do
    _G["streamWrite" .. kind] = function(stream, value) stream[#stream + 1] = value end
    _G["streamRead" .. kind] = function(stream)
        stream.cursor = (stream.cursor or 0) + 1; return stream[stream.cursor]
    end
end
dofile("scripts/events/ADS_WorkshopStateSyncEvent.lua")
local joining = {}
S.synchronize({sendEvent = function(_, event) joining[#joining + 1] = event end})
isServer = false
for _, event in ipairs(joining) do
    local stream = {}
    event:writeStream(stream)
    ADS_WorkshopStateSyncEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
    equal(stream.cursor, #stream, "join stream fully consumed")
end
equal(O.getExternalStaff(1, "mechanic").name, "Alice Worker", "client receives worker name")
equal(O.getExternalStaff(1, "mechanic").status, "working", "client receives worker status")
isServer = true
assignments[1].mechanic.status = "holiday"
O.refreshStaffProvider(1)
local updates = {}
g_server = {broadcastEvent = function(_, event) updates[#updates + 1] = event end}
S.flushPendingSync()
isServer = false
for _, event in ipairs(updates) do
    local stream = {}
    event:writeStream(stream)
    ADS_WorkshopStateSyncEvent.emptyNew():readStream(stream, {getIsServer = function() return true end})
    equal(stream.cursor, #stream, "update stream fully consumed")
end
equal(O.getExternalStaff(1, "mechanic").status, "holiday", "client receives updated absence")
isServer = true
assignments[1].mechanic.status = "working"
O.refreshStaffProvider(1)
S.update(O.STATE_MODULE, 1, function(data) data.staff.mechanic = 3 end)
local savedValues
local function xml(values)
    return {setInt = function(_, key, value) values[key] = value end,
        setString = function(_, key, value) values[key] = value end,
        getInt = function(_, key, fallback) return values[key] or fallback end,
        getString = function(_, key, fallback) return values[key] or fallback end,
        hasProperty = function(_, key)
            for candidate in pairs(values) do if string.sub(candidate, 1, #key) == key then return true end end
            return false
        end,
        save = function() savedValues = values end, delete = function() end}
end
XMLFile = {create = function() return xml({}) end, loadIfExists = function() return xml(savedValues) end}
fileExists = function() return savedValues ~= nil end
equal(S.saveToXMLFile(), true, "workshop state saved")
for key, value in pairs(savedValues) do
    if key:match("#id$") then equal(value ~= O.STAFF_STATE_MODULE, true, "derived roster never saved") end
end
equal(O.getExternalStaff(1, "mechanic").name, "Alice Worker", "saving does not erase live snapshot")
-- A stale transient entry from another version is also ignored on load.
savedValues["adsWorkshops.module(1)#id"] = O.STAFF_STATE_MODULE
local stale = "adsWorkshops.module(1).entry(0)"
savedValues[stale .. "#key"], savedValues[stale .. "#scope"], savedValues[stale .. "#version"] = "1", "farm", 1
savedValues[stale] = S.serializeData(S.get(O.STAFF_STATE_MODULE, 1))
equal(S.loadFromXMLFile(), true, "saved workshop state restored")
equal(O.getStaffProviderInfo(1).state, "notConnected", "old external snapshot cannot revive a worker")
equal(O.getRecord(1).staff.mechanic, 3, "internal roster stays persistent")
O.refreshStaffProvider()
equal(O.getExternalStaff(1, "mechanic").level, 2, "fresh provider rebuilds snapshot")
equal(O.getStaffLevel(O.getRecord(1), "mechanic", 1), 0, "busy specialist has no active qualification")
equal(O.getStaffLevel(O.getRecord(1), "mechanic", 1, true), 2, "busy specialist retains assigned qualification")

-- Existing Contractor navigation needs no change or provider on its side.
local opened, selected, staffOpens, rosterOpens = nil, nil, 0, 0
local contractorMenu = {staffView = "candidates", staffViewSelector = {setState = function(_, value)
    equal(value, 1, "roster selected") end},
    onClickStaff = function() staffOpens = staffOpens + 1 end,
    onClickStaffView = function(self) self.staffView = "roster"; rosterOpens = rosterOpens + 1 end}
g_currentMission.TheContractor = {MenuContractor = contractorMenu}
g_gui = {showGui = function(_, name) opened = name end}
g_inGameMenu = {goToPage = function(_, frame) selected = frame end}
equal(O.openStaffMenu(1, "mechanic"), true, "legacy Contractor staff page opened")
equal(opened, "InGameMenu", "game menu opened")
equal(selected, contractorMenu, "Contractor page selected")
equal(staffOpens, 1, "staff tab selected")
equal(rosterOpens, 1, "candidate view switched to roster")
equal(O.openStaffMenu(2, "mechanic"), false, "menu cannot target another farm")
local menuRequest
O.registerStaffProvider("contractor", {version = 1, getAssignments = reader,
    openStaffMenu = function(farmId, role, workerId) menuRequest = {farmId, role, workerId} end})
local statusTexts = {ads_own_staff_status_working = "On another task", ads_own_staff_status_unassigned = "Not assigned"}
ADS_WorkshopDialog = {helpers = {
    getLocalizedText = function(key, fallback) return statusTexts[key] or fallback end,
    getWorkshopContext = function() return W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1}) end}}
dofile("gui/dialogs/workshop/ADS_WorkshopManagePage.lua")
local page = setmetatable({managementFarmId = 1, planCart = {}, buildStorageSections = function() return {} end,
    close = function(self) self.closed = true; self.managementFarmId = nil end}, {__index = ADS_WorkshopDialog})
page:buildManageData()
local card = page.manageSections[2].cards[1]
equal(card.note, "Alice Worker", "profession card shows worker name")
equal(card.status, "On another task", "profession card shows worker absence")
equal(card.pips, 2, "profession card shows external qualification")
equal(card.actionText, "Manage employee", "assigned staff opens management at every qualification")
equal(card.active, true, "busy employee remains assigned")
equal(card.busy, true, "busy employee uses the warning color")
equal(card.actionEnabled, true, "external staff action enabled")
page:onClickManageCardAction({adsManageItem = card.action})
equal(page.closed, true, "workshop closes before opening staff menu")
equal(menuRequest[1], 1, "menu retains farm after close")
equal(menuRequest[2], "mechanic", "menu receives profession")
equal(menuRequest[3], "7", "menu receives normalized worker id")
equal(#page.planCart, 0, "navigation adds no internal hiring or training")
O.unregisterStaffProvider("contractor")
equal(O.getStaffProviderInfo(1).state, "notConnected", "disconnect clears synchronized provider")
equal(O.canOpenStaffMenu(), true, "menu works even before Ozz connects the API")
O.registerStaffProvider("contractor", {version = 1, getAssignments = reader,
    openStaffMenu = function() error("menu not loaded") end})
equal(O.openStaffMenu(1, "mechanic"), false, "menu callback failure is contained")
O.unregisterStaffProvider("contractor")

-- Console fixtures use that same API and leave Contractor's own roster alone.
addConsoleCommand = function() end
dofile("scripts/ADS_ConsoleCommands.lua")
local C = AdvancedDamageSystem.ConsoleCommands
C:staffProvider("set mechanic 2 available Alice Example")
equal(O.getExternalStaff(1, "mechanic").name, "Alice Example", "console creates test person")
C:staffProvider("set mechanic 3 working")
equal(O.getExternalStaff(1, "mechanic").name, "Alice Example", "status change retains test name")
equal(O.getExternalStaff(1, "mechanic").status, "working", "console changes availability")
C:staffProvider("remove mechanic")
equal(select(2, O.getExternalStaff(1, "mechanic")), "unassigned", "console removes assignment")
C:staffProvider("clear")
C:staffProvider("stop")
equal(O.getStaffProviderInfo(1).state, "notConnected", "console disconnects fixture")
isServer = false
C:staffProvider("set mechanic 1 available")
equal(O.getStaffProviderInfo(1).state, "notConnected", "client cannot create a test worker")
isServer = true
O.registerStaffProvider("contractor", {version = 1, getAssignments = reader})
C:staffProvider("set mechanic 1 available Replacement")
equal(O.getExternalStaff(1, "mechanic").name, "Alice Worker", "console cannot replace a live provider")
O.unregisterStaffProvider("contractor")
equal(g_currentMission.TheContractor.MenuContractor, contractorMenu, "Contractor object is untouched")
-- Every qualification retains the original ADS effects for all professions.
local config = ADS_Config.MAINTENANCE.OWN_WORKSHOP
local function metrics()
    local ctx = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1})
    local record = O.getRecord(1)
    local values = {W.getInstallDefectMultiplier(ctx), W.getPartMultiplier(ctx),
        W.getValue(ctx, "repaintPriceMultiplier"), O.getBayCount(record, 1), O.getPartsSaleBonus(record, 1)}
    for _, trade in ipairs({W.TRADES.MECHANICAL, W.TRADES.ELECTRICAL, W.TRADES.DIAGNOSTICS, W.TRADES.BODY}) do
        values[#values + 1] = W.getTradeDurationMultiplier(ctx, trade)
    end
    for _, trade in ipairs({W.TRADES.MECHANICAL, W.TRADES.ELECTRICAL}) do
        values[#values + 1] = W.getRepairDefectMultiplier(ctx, trade)
        local minimum, maximum = W.getRepairRestore(ctx, trade)
        values[#values + 1], values[#values + 2] = minimum, maximum
    end
    return values
end
for level = 1, 3 do
    S.update(O.STATE_MODULE, 1, function(data)
        for _, role in ipairs(O.getRoles()) do data.staff[role] = level end
        for _, id in pairs(O.EQUIPMENT) do data.equipment[id] = true end
    end)
    config.CONTRACTOR_STAFF_ENABLED = false
    ADS_Config.notifyConfigValuesChanged()
    local expected = metrics()
    assignments[1] = {}
    for _, role in ipairs(O.getRoles()) do
        assignments[1][role] = {id = role, name = role, level = level, status = "available"}
    end
    O.registerStaffProvider("contractor", {version = 1, getAssignments = reader})
    config.CONTRACTOR_STAFF_ENABLED = true
    ADS_Config.notifyConfigValuesChanged()
    O.refreshStaffProvider(1)
    local actual = metrics()
    equal(#actual, #expected, "same effect count")
    for index, value in ipairs(expected) do equal(actual[index], value, "effect parity at level " .. level) end
    equal(O.getMonthlySalary(O.getRecord(1)), 0, "ADS does not pay external staff again")
    equal(O.getRecord(1).staff.mechanic, level, "saved internal qualification remains untouched")
end

local ctx = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1})
local M = ADS_Maintenance
local mechanical = {serviceClass = "component", trade = W.TRADES.MECHANICAL, operation = "repair"}
local electrical = {serviceClass = "component", trade = W.TRADES.ELECTRICAL, operation = "repair"}
local body = {serviceClass = "additionalWork", trade = W.TRADES.BODY}
local inspection = {serviceClass = "inspection", trade = W.TRADES.DIAGNOSTICS,
    operation = "inspection:" .. M.INSPECTION_LEVELS.COMPONENTS}
for _, case in ipairs({{role = "diagnostician", needs = electrical},
    {role = "diagnostician", needs = inspection}, {role = "bodyworker", needs = body}}) do
    local assigned = assignments[1][case.role]
    assignments[1][case.role] = nil
    O.refreshStaffProvider(1)
    local allowed, reason = W.checkProcedure(ctx, nil, {}, case.needs)
    equal(allowed, false, "work still requires " .. case.role)
    equal(reason, "ownNeedsStaff", "original profession requirement retained")
    equal(W.checkProcedure(ctx, nil, {}, mechanical), true, "mechanic keeps independent work")
    assignments[1][case.role] = assigned
end
for _, role in ipairs({"receptionist", "storekeeper"}) do assignments[1][role].status = "working" end
O.refreshStaffProvider(1)
equal(O.getBayCount(O.getRecord(1), 1), 1, "absent receptionist grants no extra bays")
equal(O.getStorekeeperLevel(ctx), 0, "absent storekeeper grants no active qualification")
equal(O.getPartsSaleBonus(O.getRecord(1), 1), 0, "absent storekeeper grants no sales bonus")

-- Real work execution pauses and resumes without losing progress or spending
-- leftover time on the next operation while its own specialist is away.
M.registerProcedureType("staffTestMechanical", {getRequirements = function() return mechanical end,
    apply = function() return true end})
M.registerProcedureType("staffTestElectrical", {getRequirements = function() return electrical end,
    apply = function() return true end})
M.addEntryToMaintenanceLog = function() end
g_currentMission.environment.dayTime = 12 * 3600000
W.invalidateContexts()
local workOrder = {id = 123, status = M.WORK_ORDER_STATUS.RUNNING,
    workshopType = AdvancedDamageSystem.WORKSHOP.OWN, completedProcedures = {}, options = {},
    procedures = {{type = "staffTestMechanical", duration = 100, remainingTime = 100,
        status = M.PROCEDURE_STATUS.RUNNING},
        {type = "staffTestElectrical", duration = 1000, remainingTime = 1000,
        status = M.PROCEDURE_STATUS.PENDING}}}
local spec = {workOrder = workOrder, maintenanceTimer = 1100, pendingProgressTotalTime = 1100,
    pendingProgressElapsedTime = 0, maintenanceLog = {}, currentState = AdvancedDamageSystem.STATUS.REPAIR}
local vehicle = {isServer = true, spec_AdvancedDamageSystem = spec,
    getOwnerFarmId = function() return 1 end, updateConditionLevel = function() end,
    reconcileEffectLifecycle = function() end}
assignments[1].mechanic.status, assignments[1].diagnostician.status = "working", "working"
O.refreshStaffProvider(1)
equal(W.checkProcedure(ctx, vehicle, {}, mechanical), true, "assigned busy mechanic can accept a queue")
equal(M.processWorkOrder(vehicle, 250), true, "busy mechanic holds execution")
equal(workOrder.procedures[1].remainingTime, 100, "pause preserves remaining work")
equal(workOrder.hold.labelKey, "ads_ws_hold_own_mechanic", "hold names the required specialist")
local money = farms[1].money
assignments[1].mechanic.status = "available"
O.refreshStaffProvider(1)
equal(M.processWorkOrder(vehicle, 250), true, "mechanic resumes despite absent support staff")
equal(#workOrder.completedProcedures, 1, "mechanical operation finished")
equal(workOrder.procedures[1].remainingTime, 1000, "same tick cannot bypass absent diagnostician")
equal(workOrder.hold.labelKey, "ads_ws_hold_own_diagnostician", "next operation waits for diagnostician")
assignments[1].diagnostician.status = "available"
O.refreshStaffProvider(1)
equal(M.processWorkOrder(vehicle, 250), true, "diagnostician resumes")
equal(workOrder.procedures[1].remainingTime, 750, "resuming uses current tick without catching up absence")
equal(workOrder.hold, nil, "return clears the hold")
equal(farms[1].money, money, "return does not charge the player again")

-- Reused GUI cells must switch from busy orange back to their normal color.
ADS_WorkshopDialog.helpers.workshopIconDirectory = ""
ADS_WorkshopDialog.helpers.setElementBoundsPx = function() end
GuiOverlay = {STATE_FOCUSED = 1, STATE_HIGHLIGHTED = 2, STATE_SELECTED = 3, STATE_DISABLED = 4}
local elements = {}
local cell = {getAttribute = function(_, id)
    if elements[id] == nil then
        elements[id] = {color = {0.2, 0.3, 0.04, 1}, setText = function() end,
            setImageFilename = function() end, setDisabled = function() end,
            setTextColor = function() end, setTextFocusedColor = function() end,
            setTextHighlightedColor = function() end, setTextSelectedColor = function() end,
            setVisible = function(self, value) self.visible = value end,
            setImageColor = function(self, state, r, g, b, a)
                if state == nil then self.imageColor = {r, g, b, a} end
            end}
    end
    return elements[id]
end}
page.managementFarmId = 1
assignments[1].mechanic.status = "working"
O.refreshStaffProvider(1)
page:buildManageData()
page:populateManageCell({}, 2, 1, cell)
equal(elements.card1Banner.color[1], 0.60, "busy banner is orange")
equal(elements.card1Icon.imageColor[1], 0.95, "busy profession icon is orange")
equal(elements.card1InstalledFrame.color[1], 0.95, "busy employee frame is orange")
equal(elements.card1InstalledFrame.colorFocused[1], 0.95, "focused busy frame stays orange")
equal(elements.card1StatusIcon.visible, true, "busy employee keeps assignment mark")
equal(elements.card1StatusLockedIcon.visible, false, "busy employee is not rendered as unhired")
assignments[1].mechanic.status = "available"
O.refreshStaffProvider(1)
page:buildManageData()
page:populateManageCell({}, 2, 1, cell)
equal(elements.card1Banner.color[1], 0.2, "available employee resets reused banner")
equal(elements.card1Icon.imageColor[1], 0.2, "available employee resets reused icon")
equal(elements.card1InstalledFrame.color[1], 0.2, "available employee restores profile frame color")
equal(page.manageSections[2].cards[1].actionText, "Manage employee", "level three still opens staff management")
O.unregisterStaffProvider("contractor")

-- ==========================================================
--              LIFECYCLE OF STAFF DURING WORK
-- ==========================================================
-- Every profession pauses on dismissal, removal and each absence, resumes
-- with a returning or replacement person and never charges or counts the
-- absence again. Operations of different trades share one order.
local warnings = {}
Logging = {warning = function(message) warnings[#warnings + 1] = message end,
    error = function(message) error(message) end}
local roster = {}
local providerMode = "ready"
local function provider(farmId)
    if providerMode == "error" then error("roster not loaded") end
    if providerMode == "loading" then return nil end
    return roster[farmId] or {}
end
local function person(id, level, status)
    return {id = id, name = "Person " .. id, level = level or 1, status = status or "available"}
end
roster[1] = {mechanic = person("m1", 2), diagnostician = person("d1", 2), bodyworker = person("b1", 2),
    receptionist = person("r1", 3), storekeeper = person("s1", 3)}
roster[2] = {}
equal(O.registerStaffProvider("contractor", {version = 1, getAssignments = provider}), true, "lifecycle provider")
M.registerProcedureType("staffTestBody", {getRequirements = function() return body end,
    apply = function() return true end})
M.registerProcedureType("staffTestInspection", {getRequirements = function() return inspection end,
    apply = function() return true end})
local function newOrder(id, procedureTypes, durations)
    local procedures = {}
    for index, procedureType in ipairs(procedureTypes) do
        local duration = durations ~= nil and durations[index] or 1000
        procedures[index] = {type = procedureType, duration = duration, remainingTime = duration,
            status = index == 1 and M.PROCEDURE_STATUS.RUNNING or M.PROCEDURE_STATUS.PENDING}
    end
    return {id = id, status = M.WORK_ORDER_STATUS.RUNNING, workshopType = AdvancedDamageSystem.WORKSHOP.OWN,
        completedProcedures = {}, options = {}, procedures = procedures}
end
local function newVehicle(uniqueId, order)
    local vehicleSpec = {workOrder = order, maintenanceTimer = 0, pendingProgressTotalTime = 0,
        pendingProgressElapsedTime = 0, maintenanceLog = {}, currentState = AdvancedDamageSystem.STATUS.REPAIR}
    return {isServer = true, uniqueId = uniqueId, spec_AdvancedDamageSystem = vehicleSpec,
        getOwnerFarmId = function() return 1 end, updateConditionLevel = function() end,
        reconcileEffectLifecycle = function() end}
end
local function setRoster(role, worker)
    roster[1][role] = worker
    O.refreshStaffProvider(1)
end
local function tick(target)
    M.processWorkOrder(target, 250)
    local order = target.spec_AdvancedDamageSystem.workOrder
    return order.hold ~= nil and order.hold.labelKey or nil
end
for _, case in ipairs({{role = "diagnostician", procedure = "staffTestInspection"},
    {role = "bodyworker", procedure = "staffTestBody"}}) do
    -- The mechanic needs 900 ms: the fourth tick leaves 100 ms for the next trade.
    local order = newOrder(200, {"staffTestMechanical", case.procedure}, {900, 1000})
    local target = newVehicle(nil, order)
    local before = farms[1].money
    equal(tick(target), nil, case.role .. ": mechanic works")
    equal(tick(target), nil, case.role .. ": mechanic works on")
    equal(tick(target), nil, case.role .. ": mechanic works further")
    setRoster(case.role, nil)
    equal(tick(target), "ads_ws_hold_own_" .. case.role, case.role .. ": dismissal holds the next trade")
    equal(order.procedures[1].type, case.procedure, case.role .. ": leftover tick finished the mechanic")
    equal(order.procedures[1].remainingTime, 1000, case.role .. ": next trade has not begun")
    for _, status in ipairs({"working", "sick", "holiday", "training", "unavailable"}) do
        setRoster(case.role, person("x-" .. case.role, 1, status))
        for _ = 1, 3 do
            equal(tick(target), "ads_ws_hold_own_" .. case.role, case.role .. ": " .. status .. " holds")
        end
        equal(order.procedures[1].remainingTime, 1000, case.role .. ": " .. status .. " counts no time")
    end
    -- A replacement of the same profession continues; its level is not rebilled.
    setRoster(case.role, person("y-" .. case.role, 3))
    equal(tick(target), nil, case.role .. ": replacement resumes")
    equal(order.procedures[1].remainingTime, 750, case.role .. ": resume counts only the current tick")
    equal(order.procedures[1].duration, 1000, case.role .. ": duration is kept")
    setRoster(case.role, person("y-" .. case.role, 1))
    equal(tick(target), nil, case.role .. ": a qualification change keeps working")
    equal(order.procedures[1].remainingTime, 500, case.role .. ": qualification change keeps progress")
    equal(farms[1].money, before, case.role .. ": no charge on pause, swap or resume")
    equal(#order.completedProcedures, 1, case.role .. ": finished work is kept")
end
roster[1].diagnostician, roster[1].bodyworker = person("d1", 2), person("b1", 2)

-- A provider that is not loaded, failing or disconnected makes no one present.
local order = newOrder(300, {"staffTestMechanical"})
local target = newVehicle(nil, order)
for _, mode in ipairs({"loading", "error"}) do
    providerMode = mode
    O.refreshStaffProvider(1)
    equal(tick(target), "ads_ws_hold_own_mechanic", mode .. " provider holds required work")
    equal(order.procedures[1].remainingTime, 1000, mode .. " provider counts no time")
end
equal(#warnings, 1, "provider failure logged once")
O.refreshStaffProvider(1)
equal(#warnings, 1, "repeated failure is not logged again")
providerMode = "ready"
roster[1].mechanic = person("m1", 2)
roster[1].diagnostician = roster[1].mechanic
O.refreshStaffProvider(1)
equal(#warnings, 2, "a rejected roster is logged")
equal(string.find(warnings[2], "duplicateStaffWorker", 1, true) ~= nil, true, "warning names the problem")
roster[1].diagnostician = person("d1", 2)
O.unregisterStaffProvider("contractor")
equal(tick(target), "ads_ws_hold_own_mechanic", "disconnected provider holds required work")
O.registerStaffProvider("contractor", {version = 1, getAssignments = provider})
equal(tick(target), nil, "registered provider resumes the same order")
equal(order.procedures[1].remainingTime, 750, "registration counts only the current tick")

-- Switching back to ADS staff keeps the profession rules: the saved roster
-- without that trade holds the operation instead of skipping the specialist.
S.update(O.STATE_MODULE, 1, function(data) data.staff.diagnostician = nil end)
config.CONTRACTOR_STAFF_ENABLED = false
ADS_Config.notifyConfigValuesChanged()
order = newOrder(301, {"staffTestInspection"})
target = newVehicle(nil, order)
equal(tick(target), "ads_ws_hold_own_diagnostician", "ADS roster without the trade holds its operation")
S.update(O.STATE_MODULE, 1, function(data) data.staff.diagnostician = 2 end)
equal(tick(target), nil, "ADS diagnostician continues the started order")
-- Switching to Contractor before its API connects holds the same order;
-- disabling management altogether (virtual full staff) lets it continue.
O.unregisterStaffProvider("contractor")
config.CONTRACTOR_STAFF_ENABLED = true
ADS_Config.notifyConfigValuesChanged()
equal(tick(target), "ads_ws_hold_own_diagnostician", "unconnected Contractor staff holds started work")
config.MANAGEMENT_ENABLED = false
ADS_Config.notifyConfigValuesChanged()
equal(tick(target), nil, "disabled management keeps virtual staff working")
config.MANAGEMENT_ENABLED = true
ADS_Config.notifyConfigValuesChanged()
O.registerStaffProvider("contractor", {version = 1, getAssignments = provider})
equal(tick(target), nil, "connected Contractor staff continues the order")
equal(target.spec_AdvancedDamageSystem.workOrder.procedures[1].remainingTime, 250,
    "each toggle counts only working ticks")

-- ==========================================================
--               SUPPORT STAFF AND STARTED WORK
-- ==========================================================
-- The storekeeper works with the parts storage only, as for hiring.
S.update(O.STATE_MODULE, 1, function(data) data.equipment.partsStorage = nil end)
equal(O.getStorekeeperLevel(ctx), 0, "assigned storekeeper needs the parts storage")
-- The counter and the card agree: he is employed, the card names the need.
equal(O.getStaffCount(O.getRecord(1), 1), 5, "storekeeper without storage still counts as staff")
page.managementFarmId = 1
page:buildManageData()
local storekeeperCard
for _, staffCard in ipairs(page.manageSections[2].cards) do
    if staffCard.target == "storekeeper" then storekeeperCard = staffCard end
end
equal(storekeeperCard.status, "Required: partsStorage", "storekeeper card names the missing storage")
equal(storekeeperCard.busy, true, "storekeeper without storage uses the warning color")
-- The same holds for every profession whose level names equipment, and the
-- missing equipment takes priority over an absence status.
S.update(O.STATE_MODULE, 1, function(data)
    data.equipment.diagnosticBench, data.equipment.paintBooth = nil, nil
end)
setRoster("bodyworker", person("b1", 2, "holiday"))
page:buildManageData()
local cardsByRole = {}
for _, staffCard in ipairs(page.manageSections[2].cards) do cardsByRole[staffCard.target] = staffCard end
equal(cardsByRole.diagnostician.status, "Required: diagnosticBench", "diagnostician card names the bench")
equal(cardsByRole.diagnostician.busy, true, "diagnostician without bench uses the warning color")
equal(cardsByRole.bodyworker.status, "Required: paintBooth", "missing booth outranks the holiday status")
equal(cardsByRole.mechanic.busy, false, "mechanic needs no equipment")
for _, role in ipairs({"diagnostician", "bodyworker"}) do
    for level = 1, O.MAX_LEVEL do
        equal(cardsByRole[role].levels[level].requirement ~= "", true,
            role .. " level " .. level .. " names its equipment")
    end
end
S.update(O.STATE_MODULE, 1, function(data)
    data.equipment.diagnosticBench, data.equipment.paintBooth = true, true
end)
setRoster("bodyworker", person("b1", 2))
page:buildManageData()
for _, staffCard in ipairs(page.manageSections[2].cards) do cardsByRole[staffCard.target] = staffCard end
equal(cardsByRole.diagnostician.busy, false, "installed bench restores the normal color")
S.update(O.STATE_MODULE, 1, function(data)
    data.equipment.partsStorage = true
    data.settings = {[O.SETTINGS.PARTS_SOURCE] = O.PARTS_SOURCES.BUY}
end)
equal(O.getStorekeeperLevel(ctx), 3, "storekeeper works with the parts storage")

-- A started order keeps the parts source of its start in both directions.
ctx = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1})
local bought = newVehicle("bought", newOrder(400, {"staffTestMechanical"}))
local stocked = newVehicle("stocked", newOrder(401, {"staffTestMechanical"}))
W.emit(W.EVENTS.WORK_ORDER_STARTED, ctx, bought, bought.spec_AdvancedDamageSystem.workOrder)
setRoster("storekeeper", person("s1", 3, "working"))
ctx = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1})
W.emit(W.EVENTS.WORK_ORDER_STARTED, ctx, stocked, stocked.spec_AdvancedDamageSystem.workOrder)
equal(O.needsPhysicalParts(ctx), true, "new orders use the storage while the storekeeper is away")
equal(O.needsPhysicalParts(ctx, bought), false, "started order keeps the parts it already bought")
equal(O.needsPhysicalParts(ctx, stocked), true, "order started without storekeeper keeps its boxes")
setRoster("storekeeper", person("s1", 3))
ctx = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1})
equal(O.needsPhysicalParts(ctx), false, "new orders buy again once the storekeeper returns")
equal(O.needsPhysicalParts(ctx, stocked), true, "returning storekeeper does not consume or skip its boxes")
local nextOrder = newOrder(402, {"staffTestMechanical"})
equal(O.needsPhysicalParts(ctx, newVehicle("bought", nextOrder)), false, "a different order is not matched")

-- The fixed source survives save/load and reaches a joining client.
equal(S.saveToXMLFile(), true, "fixed parts sources saved")
equal(S.loadFromXMLFile(), true, "fixed parts sources restored")
equal(O.getRecord(1).orderParts.bought.storage, false, "loaded bought order")
equal(O.getRecord(1).orderParts.stocked.storage, true, "loaded storage order")
joining = {}
S.synchronize({sendEvent = function(_, event) joining[#joining + 1] = event end})
local ownRecordEvent
for _, event in ipairs(joining) do
    if event.moduleId == O.STATE_MODULE then ownRecordEvent = event end
end
local joinStream = {}
ownRecordEvent:writeStream(joinStream)
isServer = false
ADS_WorkshopStateSyncEvent.emptyNew():readStream(joinStream, {getIsServer = function() return true end})
equal(joinStream.cursor, #joinStream, "own workshop join stream fully consumed")
equal(O.needsPhysicalParts(ctx, stocked), true, "client resolves the same fixed source")
isServer = true
O.refreshStaffProvider(1)
W.emit(W.EVENTS.WORK_ORDER_FINISHED, ctx, bought, bought.spec_AdvancedDamageSystem.workOrder,
    M.WORK_ORDER_STATUS.COMPLETED)
equal(O.getRecord(1).orderParts.bought, nil, "finished order releases its parts source")

-- Started work keeps its bay when the reception shrinks; unstarted work waits.
ADS_Main = {vehicles = {}}
local bayVehicles = {}
for index, id in ipairs({"bayA", "bayB", "bayC"}) do
    bayVehicles[index] = newVehicle(id, newOrder(500 + index, {"staffTestMechanical"}))
    ADS_Main.vehicles[#ADS_Main.vehicles + 1] = bayVehicles[index]
end
S.update(O.STATE_MODULE, 1, function(data) data.bays = {"bayA", "bayB", "bayC"} end)
equal(O.getBayCount(O.getRecord(1), 1), 4, "level three reception has four bays")
tick(bayVehicles[1])
tick(bayVehicles[2])
setRoster("receptionist", person("r1", 3, "working"))
equal(O.getBayCount(O.getRecord(1), 1), 1, "absent receptionist leaves one bay")
equal(tick(bayVehicles[2]), nil, "started vehicle keeps working in its bay")
equal(tick(bayVehicles[3]), O.BAY_HOLD_LABEL, "unstarted vehicle waits for a free bay")
equal(bayVehicles[3].spec_AdvancedDamageSystem.workOrder.procedures[1].remainingTime, 1000,
    "waiting vehicle counts no time")
setRoster("receptionist", person("r1", 3))
equal(tick(bayVehicles[3]), nil, "returning receptionist admits the waiting vehicle")
-- Reconciliation drops sources of orders that no longer run.
bayVehicles[1].spec_AdvancedDamageSystem.workOrder.status = M.WORK_ORDER_STATUS.COMPLETED
S.update(O.STATE_MODULE, 1, function(data) data.orderParts.bayA = {id = 501, storage = true} end)
O.processServer()
equal(O.getRecord(1).orderParts.bayA, nil, "stale parts source pruned with the bays")
equal(O.getRecord(1).bays[1], "bayB", "finished vehicle leaves the bays")

-- A joining client sees the hold of an order waiting for its specialist.
setRoster("mechanic", person("m1", 2, "sick"))
local waiting = newOrder(600, {"staffTestMechanical"})
target = newVehicle(nil, waiting)
equal(tick(target), "ads_ws_hold_own_mechanic", "order waits for the sick mechanic")
local restored = M.deserializeWorkOrder(M.serializeWorkOrder(waiting))
equal(restored.hold.labelKey, "ads_ws_hold_own_mechanic", "work order stream carries the staff hold")
equal(restored.procedures[1].remainingTime, 1000, "work order stream carries the paused progress")

-- Farm isolation: another farm's roster change synchronizes only that farm.
g_server = {broadcastEvent = function(_, event) updates[#updates + 1] = event end}
S.flushPendingSync()
updates = {}
roster[2] = {mechanic = person("f2", 1)}
O.refreshStaffProvider()
S.flushPendingSync()
equal(#updates, 1, "only the changed farm is synchronized")
equal(updates[1].moduleId, O.STAFF_STATE_MODULE, "update carries the staff snapshot")
equal(tostring(updates[1].key), "2", "update addresses farm two")
equal(O.getExternalStaff(1, "mechanic").status, "sick", "farm one keeps its own person")
equal(O.getExternalStaff(2, "mechanic").name, "Person f2", "farm two receives its person")

-- Contractor staff have no working hours: the workshop runs around the clock,
-- the overtime setting disappears and the summary points to Contractor.
local overviewRequest
O.registerStaffProvider("contractor", {version = 1, getAssignments = provider,
    openStaffMenu = function(farmId, role, workerId) overviewRequest = {farmId, role, workerId} end})
W.invalidateContexts()
local ownCtx = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1})
equal(W.isAlwaysAvailable(ownCtx), true, "Contractor workshop works around the clock")
g_currentMission.environment.dayTime = 2 * 3600000
equal(W.isOpen(ownCtx), true, "Contractor workshop is open at night")
page.managementFarmId = 1
page:buildManageData()
local settingKeys = {}
for _, setting in ipairs(page.manageSections[1].rows[2].settings) do settingKeys[#settingKeys + 1] = setting.key end
equal(table.concat(settingKeys, ","), O.SETTINGS.PARTS_SOURCE .. "," .. O.SETTINGS.USED_PARTS .. "," .. O.SETTINGS.REMOVED_PARTS,
    "overtime setting hidden with Contractor staff")
equal(page.manageSections[1].rows[2].template, "settingsBlockTemplate",
    "three settings use the standard block")
equal(table.concat(page.manageInfoSlots, ","), "2,3", "summary keeps only bays and staff")
for id in pairs(elements) do elements[id] = nil end
page:populateManageCell({}, 1, 1, cell)
equal(elements.ownInfoLabel1.visible, true, "first slot shows bays")
equal(elements.ownInfoValue2.visible, true, "second slot shows staff")
equal(elements.ownInfoIcon3.visible, false, "hours, salary and payday slots hidden")
equal(elements.ownInfoValue5.visible, false, "payday slot hidden")
equal(elements.ownInfoPlate.visible, true, "Contractor note keeps its plate")
equal(elements.ownContractorHint.visible, true, "Contractor note shown")
equal(elements.ownContractorButton.visible, true, "Contractor staff button shown")
page.closed = nil
page:onClickManageContractorStaff(elements.ownContractorButton)
equal(page.closed, true, "workshop closes before opening Contractor staff")
equal(overviewRequest[1], 1, "staff overview opens for the farm")
equal(overviewRequest[2], nil, "staff overview opens without a profession")
config.CONTRACTOR_STAFF_ENABLED = false
ADS_Config.notifyConfigValuesChanged()
ownCtx = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, nil, {farmId = 1})
equal(W.isAlwaysAvailable(ownCtx), false, "ADS staff keep the working hours")
page:buildManageData()
equal(#page.manageSections[1].rows[2].settings, 4, "overtime setting back with ADS staff")
equal(page.manageSections[1].rows[2].template, "settingsBlockWideTemplate", "four settings use the wide block")
equal(table.concat(page.manageInfoSlots, ","), "1,2,3,4,5", "full summary back with ADS staff")
page:populateManageCell({}, 1, 1, cell)
equal(elements.ownContractorButton.visible, false, "Contractor button hidden with ADS staff")
config.CONTRACTOR_STAFF_ENABLED = true
ADS_Config.notifyConfigValuesChanged()
g_currentMission.environment.dayTime = 12 * 3600000

-- Leaving the map drops the callbacks; the next mission starts unconnected.
for _, listener in ipairs(listeners) do
    if listener.deleteMap ~= nil then listener:deleteMap() end
end
O.refreshStaffProvider()
equal(O.getStaffProviderInfo(1).state, "notConnected", "no provider survives the mission end")
equal(O.getExternalStaff(1, "mechanic"), nil, "no person survives the mission end")
C:staffProvider("set receptionist 1 available")
equal(select(2, O.getExternalStaff(1, "mechanic")), "unassigned", "fixture starts without old test people")
C:staffProvider("stop")
Logging = nil

print("Workshop staff provider: " .. assertions .. " assertions passed")
