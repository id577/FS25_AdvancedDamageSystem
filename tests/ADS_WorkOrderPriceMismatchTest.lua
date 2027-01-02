-- A server and a client run in separate Lua environments and only serialized
-- events cross between them. Their shared prices are made to differ; the order
-- must end in a payment of the price the player confirmed, never in a loop.
local function noop() end
local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)), 2)
    end
end
local function near(actual, expected, message)
    if math.abs(actual - expected) > 0.01 then
        error(string.format("%s: expected %.2f, got %.2f", message, expected, actual), 2)
    end
end
local function write(kind)
    return function(stream, value)
        assert(value ~= nil, "nil written")
        stream[#stream + 1] = {kind, value}
    end
end
local function read(kind)
    return function(stream)
        local token = assert(table.remove(stream, 1), "read past the end")
        equal(token[1], kind, "stream type")
        return token[2]
    end
end

local EVENTS = {"ADS_SettingsSyncEvent", "ADS_WorkOrderRequestEvent", "ADS_WorkOrderResultEvent"}

local function machine(server)
    local e = setmetatable({outbox = {}, logs = {}, infos = {}, charges = {}}, {__index = _G})
    e._G = e
    e.math = setmetatable({clamp = function(v, a, b) return math.min(math.max(v, a), b) end}, {__index = math})
    e.Class = function(t) return {__index = t} end
    e.g_currentModDirectory, e.g_currentModName = "", "ADS_TEST"
    e.InitEventClass, e.addModEventListener = noop, noop
    e.Event = {new = function(mt) return setmetatable({}, mt) end}
    for _, kind in ipairs({"String", "Bool", "UInt8", "UInt16", "Int32", "UIntN", "IntN", "Int8", "Float32"}) do
        e["streamWrite" .. kind], e["streamRead" .. kind] = write(kind), read(kind)
    end
    e.NetworkUtil = {writeNodeObject = noop, readNodeObject = function() return e.vehicle end}
    e.Logging = {info = function(format, ...) table.insert(e.logs, string.format(format, ...)) end}
    e.InfoDialog = {show = function(text) table.insert(e.infos, text) end}
    e.MessageDialog = {}
    e.g_i18n = {getText = function(_, key) return key end, formatMoney = function(_, v) return string.format("%.2f", v) end}
    e.AdvancedDamageSystem = {
        STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
        INSPECTION_TYPES = {VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete"},
        PART_TYPES = {OEM = "oem", USED = "used", AFTERMARKET = "aftermarket", PREMIUM = "premium"},
        TRANSMISSION_TYPES = setmetatable({}, {__index = function(_, key) return key end}),
        sanitizeNumber = function(v, fallback, a, b)
            v = tonumber(v) or fallback or 0
            return math.min(math.max(v, a or v), b or math.huge)
        end,
        getVehicleCapabilities = function()
            return {storeCategories = {"wheelLoaders"}, resolvedVehicleType = "wheelLoader", baseVehicleType = "wheelLoader"}
        end,
        getVehicleCapability = noop,
        getIsElectricVehicle = function() return false end
    }
    e.g_currentMission = {
        environment = {dayTime = 12 * 3600000, currentDay = 5}, missionDynamicInfo = {isMultiplayer = true},
        getIsServer = function() return server end, getIsClient = function() return not server end,
        getFarmId = function() return 1 end,
        userManager = {getUserIdByConnection = function() return 1 end,
            getUserByUserId = function() return {getIsMasterUser = function() return false end} end}
    }
    local farm = {farmId = 1, money = 1e6, getBalance = function(self) return self.money end}
    e.g_farmManager = {getFarmById = function() return farm end, getFarmByUserId = function() return farm end}
    e.FarmManager = {SPECTATOR_FARM_ID = 0}
    e.MoneyType = setmetatable({}, {__index = function(_, key) return key end})
    farm.changeBalance = function(_, amount)
        assert(server, "client changed the farm balance")
        table.insert(e.charges, -amount)
    end
    local function post(_, event)
        for _, name in ipairs(EVENTS) do
            if getmetatable(event).__index == e[name] then
                local stream = {}
                event:writeStream(stream, e.connection)
                table.insert(e.outbox, {name, stream})
                return
            end
        end
        error("unexpected event")
    end
    e.connection = {getIsServer = function() return not server end, sendEvent = post}
    if server then
        e.g_server = {broadcastEvent = noop}
    else
        e.g_client = {getServerConnection = function() return e.connection end}
    end
    e.VehicleMotor = {TRANSMISSION_TYPE = {}}
    e.g_storeManager = {getItemByXMLFilename = function()
        return {price = 351000, specs = {weight = {componentMass = 23, wheelMassDefaultConfig = 0.8}}}
    end}
    e.StoreItemUtil = {getDefaultPrice = function(item) return item.price end}
    function e.load(path) setfenv(assert(loadfile(path)), e)() end
    for _, path in ipairs({"ADS_Config", "ADS_Utils", "core/workshop/ADS_Workshop", "core/workshop/ADS_WorkshopState",
        "core/ADS_VehicleProfile", "core/ADS_Maintenance", "core/workshop/ADS_DealerWorkshop",
        "events/ADS_SettingsSyncEvent", "events/ADS_WorkOrderRequestEvent"}) do
        e.load("scripts/" .. path .. ".lua")
    end
    e.ADS_Config.saveToXMLFile = noop
    e.ADS_SettingsPage = {applyPendingConfigSideEffects = noop, rescaleVehicleBatteryCharge = noop, onSharedConfigChanged = noop}
    e.ADS_Main = {vehicles = {}, forceWorkshopUpdate = noop}
    e.ADS_VehicleProfile.getTransmissionType = function() return "POWERSHIFT" end
    e.ADS_Consumables = {
        getConsumableState = function() return {level = 0.868} end,
        canTopUpFluid = function() return true end, canAcceptFluidQuality = function() return true end,
        isConsumableApplicable = function() return true end,
        FLUID_KEYS = {motorOil = true, coolant = true}, REPLACEABLE_KEYS = {battery = true}
    }
    e.ADS_Hydraulic = {getBoomCoupling = function() return "wheelLoader" end,
        resolveSharedCircuit = function() return true end, hasSeparateCircuit = function() return false end}
    e.ADS_PlayerWorkshop = {isSelfService = function() return false end, usesPhysicalParts = function() return false end,
        isHandWorkProcedure = function() return false end}
    e.mass = 23.8
    e.vehicle = {
        uniqueId = server and "server" or "client", isServer = server, configFileName = "loader.xml", configurations = {},
        isDeleted = false, getOperatingTime = function() return 6 * 3600000 end, getOwnerFarmId = function() return 1 end,
        getFullName = function() return "loader" end, getTotalMass = function() return e.mass end,
        getMotor = function() return {peakMotorPower = 273} end, getIsMotorStarted = function() return false end,
        raiseDirtyFlags = noop, getSellPrice = function() return 300000 end, getPrice = function() return 351000 end,
        spec_AdvancedDamageSystem = {currentState = "ready", maintainability = 1, nextWorkOrderId = 1, serverUniqueId = "server",
            consumableGrades = {battery = "L"}, vehicleProfile = {catalogResolved = true, catalogValues = {},
                catalogSources = {}, featureValues = {}, featureSources = {}}}
    }
    e.vehicle.getIsADSExcluded = function() return false end
    e.vehicle.getIsSynchronized = function() return true end
    e.vehicle.submitWorkOrder = e.ADS_Maintenance.submitWorkOrder
    e.ADS_VehicleProfile.resolveFluidCapacities(e.vehicle)
    return e
end

local server, client
local function setMultiplier(e, price)
    e.ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = price
end
local function getMultiplier(e)
    return e.ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER
end
local function pump()
    while #server.outbox + #client.outbox > 0 do
        for from, to in pairs({[server] = client, [client] = server}) do
            while #from.outbox > 0 do
                local sent = table.remove(from.outbox, 1)
                to[sent[1]].emptyNew():readStream(sent[2], to.connection)
                equal(#sent[2], 0, sent[1] .. " is read completely")
            end
        end
    end
end

local function connect()
    server, client = machine(true), machine(false)
    server.ADS_SettingsSyncEvent.synchronize(server.connection)
    pump()
    client.pages = {}
    client.ADS_WorkOrderConfirmationDialog = {
        show = function(page) table.insert(client.pages, page) end,
        buildOptionPresentations = function() return {} end
    }
end
-- Presses Start on the open confirmation page and delivers all traffic.
local function confirm(page, options)
    page.callback(page.resetServiceInterval, options or {})
    pump()
end
local function price(page)
    return tonumber(page.summary.total)
end

-- The workshop page and its order list, reduced to one oil change.
local function openWorkshop(e)
    e.load("gui/dialogs/workshop/ADS_WorkshopDialog.lua")
    local dialog = setmetatable({}, {__index = e.ADS_WorkshopDialog})
    dialog.vehicle, dialog.workshopType, dialog.isDialogOpen = e.vehicle, e.AdvancedDamageSystem.WORKSHOP.DEALER, true
    dialog.orderSelection, dialog.orderQualityById = {oil = true, battery = true}, {oil = "ORIGINAL", battery = "ORIGINAL"}
    for _, name in ipairs({"buildServiceData", "updateInspectionState", "setupServiceLists", "refreshOrderSummary", "syncOrderControls",
        "clearOrderSelection", "setActivePage", "updateScreen"}) do
        dialog[name] = noop
    end
    dialog.isWorkshopWorking = function() return true end
    dialog.getOrderOptionPresentations = function() return {} end
    local types = e.ADS_Maintenance.PROCEDURE_TYPES
    local items = {
        {id = "oil", name = "oil", procedureType = types.REPLACE_FLUID, targetId = "motorOil", qualityType = "consumable"},
        {id = "battery", name = "battery", procedureType = types.REPLACE_CONSUMABLE, targetId = "battery", qualityType = "consumable"}
    }
    -- The list is private to the dialog and normally built from the game.
    local function setItems(fn, seen)
        for index = 1, 60 do
            local name, value = debug.getupvalue(fn, index)
            if name == nil then return end
            if name == "ORDER_ITEMS" then
                debug.setupvalue(fn, index, items)
            elseif type(value) == "function" and not seen[value] then
                seen[value] = true
                setItems(value, seen)
            end
        end
    end
    setItems(e.ADS_WorkshopDialog.onClickStartWork, {})
    e.ADS_WorkshopDialog.INSTANCE = dialog
    return dialog
end

-- 1. Equal settings: the shown price is charged at once.
connect()
local dialog = openWorkshop(client)
dialog:onClickStartWork()
equal(#client.pages, 1, "one confirmation")
confirm(client.pages[1])
equal(#server.charges, 1, "equal prices are accepted")
near(server.charges[1], price(client.pages[1]), "the shown price is charged")
equal(#client.pages, 1, "no second confirmation")
equal(#server.logs + #client.logs, 0, "no mismatch is logged")

-- 2. The client missed the settings: refusal, server price, then payment.
for _, case in ipairs({{client = 0.1, server = 1}, {client = 1, server = 0.1}}) do
    connect()
    setMultiplier(client, case.client)
    setMultiplier(server, case.server)
    dialog = openWorkshop(client)
    dialog:onClickStartWork()
    confirm(client.pages[1])
    equal(#server.charges, 0, "another price is never charged")
    equal(server.vehicle.spec_AdvancedDamageSystem.workOrder, nil, "no order is left behind")
    equal(#client.infos, 0, "the new page replaces the refusal message")
    equal(#client.pages, 2, "the server price opens a new confirmation")
    equal(client.pages[2].question, "The server calculated a different price. Start the work at the price shown?", "question")
    equal(client.pages[2].requote, nil, "the server price is not requoted locally")
    equal(#client.pages[2].procedures >= 2, true, "every job is listed")
    equal(dialog.workOrderRequestPending, false, "the window is unlocked")
    near(getMultiplier(client), case.server, "the refusal repairs the settings")
    equal(#server.logs, 1, "the server logs the mismatch")
    equal(#client.logs, 1, "the client logs the mismatch")
    equal(client.logs[1]:find("client total=" .. client.pages[1].summary.total, 1, true) ~= nil, true,
        "the client log keeps the price it showed")
    equal(client.logs[1]:find(string.format("priceMultiplier=%.2f", case.client), 1, true) ~= nil, true,
        "the client log keeps the stale multiplier")
    local clientPart = client.logs[1]:match("^(.-) | server total")
    equal(clientPart:find("replaceFluid:motorOil price=", 1, true) ~= nil, true, "the client log lists its jobs")

    confirm(client.pages[2])
    equal(#server.charges, 1, "the confirmed server price is accepted")
    near(server.charges[1], price(client.pages[2]), "the confirmed price is charged")
    equal(#client.pages, 2, "no third confirmation")

    -- The next order starts from the repaired settings.
    server.vehicle.spec_AdvancedDamageSystem.workOrder = nil
    server.vehicle.spec_AdvancedDamageSystem.currentState, server.vehicle.spec_AdvancedDamageSystem.maintenanceTimer = "ready", 0
    dialog.workOrderRequestPending = false -- released by the order snapshot
    dialog:onClickStartWork()
    confirm(client.pages[3])
    equal(#server.charges, 2, "the next order passes at once")
end

-- 3. The price moves again under the second page: again refused, not charged.
connect()
setMultiplier(client, 0.1)
dialog = openWorkshop(client)
dialog:onClickStartWork()
confirm(client.pages[1])
setMultiplier(server, 2)
confirm(client.pages[2])
equal(#server.charges, 0, "a stale server price is refused as well")
equal(#client.pages, 3, "the newer price is offered")
confirm(client.pages[3])
equal(#server.charges, 1, "the newest price is accepted")
near(server.charges[1], price(client.pages[3]), "the newest price is charged")

-- 4. A client cannot name its own price, and a closed window gets the message.
connect()
setMultiplier(client, 0.1)
dialog = openWorkshop(client)
dialog:onClickStartWork()
dialog.isDialogOpen = false
for _ = 1, 3 do confirm(client.pages[1]) end
equal(#server.charges, 0, "repeating a wrong price changes nothing")
equal(#client.pages, 1, "a closed workshop opens no confirmation")
equal(client.infos[1], "priceChanged", "the refusal is still explained")
equal(#server.logs, 1, "a repeated mismatch is logged once")

-- 5. Inspections use their own window, which is closed when the answer arrives.
connect()
setMultiplier(client, 0.1)
dialog = openWorkshop(client)
client.load("gui/dialogs/workshop/ADS_InspectionSetupDialog.lua")
local setup = setmetatable({vehicle = client.vehicle, workshopType = dialog.workshopType, inspectionType = "standard",
    repairFollowupState = 1, maintenanceFollowupState = 1}, {__index = client.ADS_InspectionSetupDialog})
setup.close = function(self) self.vehicle, self.workshopType = nil, nil end
setup:onClickStart()
confirm(client.pages[1])
equal(setup.vehicle, nil, "the setup window closed with the request")
equal(#server.charges, 0, "the stale inspection price is refused")
equal(#client.pages, 2, "the inspection is offered at the server price")
equal(client.pages[2].question, "ads_ws_server_price_question", "inspection question")
confirm(client.pages[2])
equal(#server.charges, 1, "the inspection starts")
near(server.charges[1], price(client.pages[2]), "inspection price")

-- 6. Fuel and cargo on one peer no longer resize its tanks.
connect()
local capacity = client.vehicle.spec_AdvancedDamageSystem.fluidCapacities.motorOilLiters
client.mass = client.mass + 2
client.ADS_VehicleProfile.resolveFluidCapacities(client.vehicle)
equal(client.vehicle.spec_AdvancedDamageSystem.fluidCapacities.motorOilLiters, capacity, "oil capacity follows the live mass")

print("ADS_WorkOrderPriceMismatchTest passed")
