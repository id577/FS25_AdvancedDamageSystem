-- Exercises the actual main workshop coordinator without booting the game.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local server = true
local evaluations = 0
local sent, published = {}, {}
ADS_Config = {
    MAIN = { UPDATE_DELAY = 500 },
    MAINTENANCE = { WORKSHOP = { OPEN_HOUR = 8, CLOSE_HOUR = 18 } },
    loadFromXMLFile = function() end, loadHudSettings = function() end, loadTutorialSettings = function() end
}
AdvancedDamageSystem = { WORKSHOP = { DEALER = "dealer" } }
g_currentMission = {
    environment = { dayTime = 7 * 3600000 },
    getIsServer = function() return server end,
    getIsClient = function() return true end
}
ADS_Workshop = {
    isInWorkingHours = function(workshopType)
        equal(workshopType, "dealer", "dealer notification schedule")
        local hour = g_currentMission.environment.dayTime / 3600000
        return hour >= ADS_Config.MAINTENANCE.WORKSHOP.OPEN_HOUR
            and hour < ADS_Config.MAINTENANCE.WORKSHOP.CLOSE_HOUR
    end,
    attachMessageCenter = function() end, detachMessageCenter = function() end
}
ADS_WorkshopState = { flushPendingSync = function() end, reset = function() end }
ADS_ObjectStorage = {installHooks = function() return true end}
ADS_Compat = { tryInstallAll = function() end }
ADS_SettingsPage = { reset = function() end }
ADS_Audio = nil
local function noop() end
ADS_UsedVehicles = {beginInitialSetup = noop}
ADS_Canisters = {releaseAssets = noop, updateFillTypeWarning = noop,
    updatePendingParkStates = noop, resetPendingParkStates = noop, resetFillTypeAvailability = noop}
ADS_Cables = {update = noop, deleteAll = noop}
dofile("scripts/items/ADS_DrumPump.lua")
ADS_DrumPlacement = {update = function() end, reset = function() end}
ADS_DrumBung = {update = function() end, reset = function() end}
ADS_VehicleToolBox = {update = noop, reset = noop}
ADS_UsedFluids = {reset = noop}
ADS_ServicePointHud = {delete = noop}
ADS_FieldDrain = {reset = noop}
ADS_FieldFilters = {reset = noop}
ADS_Config.unloadTutorialSettings = noop
MessageType = { ADS_WORKSHOP_CHANGE_STATUS = 1 }
g_messageCenter = { publish = function(_, message, state)
    equal(message, 1, "workshop message type")
    published[#published + 1] = state
end }
ADS_WorkshopChangeStatusEvent = { send = function(state)
    equal(ADS_Main.isWorkshopOpen, state, "state is applied before send")
    sent[#sent + 1] = state
end }
ADS_Main = {
    numVehicles = 0, isWorkshopOpen = true,
    redTapeCompatibilityInstalled = true, ueyCompatibilityInstalled = true,
    ueyInfoPanelInstalled = true, ueyAgeRelatedProfileUIInstalled = true,
    syncActiveRedTapeVehicles = function() end,
    tryInstallUEYCompatibility = function() end, loadGuiProfiles = function() end,
    tryRegisterShopMenuPage = function(self) self.shopMenuPageInstalled = true end
}

local file = assert(io.open("scripts/ADS_Main.lua", "r"))
local source = file:read("*a"):gsub("\r\n", "\n")
file:close()
local start = assert(source:find("function M:evaluateWorkshopState()", 1, true))
local finish = assert(source:find("--                         MAP LIFECYCLE", start, true))
local lifecycleStart = assert(source:find("function M:loadMap()", finish, true))
local lifecycleEnd = assert(source:find("--                         BOOTSTRAP", lifecycleStart, true))
local chunk = "local M = ADS_Main\nlocal workshopUpdateElapsed\n"
    .. "local function updateOpenWorkshopDialog() end\nlocal function log_dbg() end\n"
    .. source:sub(start, finish - 1) .. "\n" .. source:sub(lifecycleStart, lifecycleEnd - 1)
assert(loadstring(chunk, "ADS_Main workshop coordinator"))()
local M = ADS_Main
local evaluate = M.evaluateWorkshopState
M.evaluateWorkshopState = function(self)
    evaluations = evaluations + 1
    return evaluate(self)
end

M:loadMap()
M:update(100)
equal(evaluations, 1, "first frame evaluates without waiting")
equal(M.isWorkshopOpen, false, "before opening")
equal(#sent, 1, "server sends changed state")
M:update(399)
equal(evaluations, 1, "below interval does not evaluate")
M:update(1)
equal(evaluations, 2, "interval boundary evaluates")
equal(#published, 1, "unchanged state is not published again")
g_currentMission.environment.dayTime = 8 * 3600000
M:update(500)
equal(M.isWorkshopOpen, true, "opening boundary")
M:update(1250)
equal(evaluations, 4, "large frame evaluates once")
M:update(249)
equal(evaluations, 4, "large-frame remainder retained")
M:update(1)
equal(evaluations, 5, "remainder reaches next interval")
g_currentMission.environment.dayTime = 18 * 3600000
M:update(500)
equal(M.isWorkshopOpen, false, "closing boundary")
equal(#sent, 3, "only state changes are sent")
M:forceWorkshopUpdate(true)
equal(evaluations, 7, "settings force immediate evaluation")
equal(#sent, 4, "forced update is sent even when unchanged")
M:update(499)
equal(evaluations, 7, "forced update preserves periodic phase")
M:update(1)
equal(evaluations, 8, "periodic check after forced update")
server = false
g_currentMission.environment.dayTime = 8 * 3600000
M:update(500)
equal(evaluations, 9, "client retains local schedule evaluation")
equal(#sent, 4, "client never broadcasts")
equal(#published, 5, "client publishes local state change")

-- A new map always gets a fresh first check, even in the same Lua session.
M:update(123)
M:deleteMap()
M:loadMap()
g_currentMission.environment.dayTime = 7 * 3600000
M:update(1)
equal(evaluations, 10, "new map evaluates on first frame")
equal(M.isWorkshopOpen, false, "new map applies its own clock")
M:update(499)
equal(evaluations, 11, "new map starts a fresh periodic phase")
print("ADS workshop update schedule tests passed")
